local addonName, ns = ...

-- The tower's 3D model, drawn through Compat/Model.lua. While shown() is
-- true the board leaves the tower's square out; otherwise the square is
-- the tower's look.
--
-- One scene and one actor, made on the first skin to show and reused.
-- The scene sits between the board and its canvas, so the entities and
-- the tower's overlay draw over the model, the ultimate's ring under it,
-- and the window's overlay over everything; it never takes the mouse. The skin's state is resolved
-- once per new tick, and the model is loaded and framed only when the
-- display changes. A display that fails to load, loads too slowly or has
-- no box leaves the square showing until the next change.

local Skin = {}
ns.Skin = Skin

local UNIT = 256
-- The scene's side and how far it stands above the tower's centre, in
-- arena units.
local SIZE_UNITS = 28
local RAISE_UNITS = 4
local LOAD_SECONDS = 2
-- The longest gap between two polls a load's wait counts: renders stop
-- while the run is paused or the window hidden.
local POLL_GAP = 0.25

local min = math.min

local board, canvas
local scene, actor
local shown = false
local loading = false
local waited, polledAt = 0, 0

-- The class's states for the current world: buff or card index (false
-- when the state is not of that kind), display and zoom.
local stateN = 0
local stateBuff, stateCard, stateDisplay, stateZoom = {}, {}, {}, {}
local baseDisplay, baseZoom

local lastWorld, lastTick
-- The display wanted, and the one the actor holds framed.
local want, wantZoom
local framed
-- What the scene was last given.
local sceneVisible, sceneAlpha, sceneScale, scenePaused

local function now()
	local Api = ns.Api
	return Api and Api.time() or 0
end

-- A skin or state's display for the player's faction and race.
local function displayOf(entry, faction, race)
	local byFaction, byRace = entry.faction, entry.race
	return byRace and race and byRace[race] or byFaction and faction and byFaction[faction] or entry.display
end

-- Reads the class's skin for world into the state lists.
local function compile(world)
	stateN = 0
	baseDisplay, baseZoom = nil, 1
	local header = world.header
	local skins = ns.Content and ns.Content.skins
	local skin = header and skins and skins[header.class]
	if not skin then
		return
	end
	local Api = ns.Api
	local faction = Api and Api.playerFaction()
	local race = Api and Api.playerRace()
	baseDisplay, baseZoom = displayOf(skin, faction, race), skin.zoom or 1
	local states, spec = skin.states, world.spec
	if not states or not spec then
		return
	end
	for i = 1, #states do
		local s = states[i]
		local b = s.buff and spec.buffIndex and spec.buffIndex[s.buff]
		local c = s.card and spec.cardIndex and spec.cardIndex[s.card]
		if b or c then
			stateN = stateN + 1
			stateBuff[stateN], stateCard[stateN] = b or false, c or false
			stateDisplay[stateN] = displayOf(s, faction, race)
			stateZoom[stateN] = s.zoom or skin.zoom or 1
		end
	end
end

local function resolve(world)
	local Sim = ns.Sim
	local Buff = world.buf and Sim and Sim.Buff
	local picks = world.card and world.card.picks
	for i = 1, stateN do
		local b, c = stateBuff[i], stateCard[i]
		if (b and Buff and Buff.left(world, b) > 0) or (c and picks and picks[c] > 0) then
			return stateDisplay[i], stateZoom[i]
		end
	end
	return baseDisplay, baseZoom
end

-- A new display wanted: shown at once if the actor holds it, else loaded.
local function change()
	loading = false
	if not want then
		shown = false
		return
	end
	if want == framed then
		shown = true
		return
	end
	if not scene then
		local Model = ns.Model
		if Model then
			scene, actor = Model.newScene(board)
		end
		if not scene then
			shown = false
			return
		end
		scene:SetFrameLevel(board:GetFrameLevel() + 1)
		scene:Hide()
		sceneVisible = false
	end
	framed = nil
	if not ns.Model.load(actor, want) then
		shown = false
		return
	end
	loading = true
	waited, polledAt = 0, now()
end

-- While a load runs: frame the model once it is in, or give up after
-- LOAD_SECONDS of renders.
local function poll()
	local Model = ns.Model
	if Model.loaded(actor) then
		loading = false
		local box = Model.box(actor)
		if box and Model.frame(scene, actor, box, wantZoom) then
			framed = want
			shown = true
		else
			shown = false
		end
		return
	end
	local t = now()
	waited = waited + min(t - polledAt, POLL_GAP)
	polledAt = t
	if waited >= LOAD_SECONDS then
		loading = false
		shown = false
	end
end

-- Centred on the tower, raised so the model stands on it.
local function anchor(world, scale)
	sceneScale = scale
	local px = SIZE_UNITS * UNIT * scale
	scene:SetSize(px, px)
	local slot, ent = world.towerSlot, world.ent
	local x = slot and ent.x and ent.x[slot] or 0
	local y = slot and ent.y and ent.y[slot] or 0
	scene:SetPoint("CENTER", board, "CENTER", x * scale, (y + RAISE_UNITS * UNIT) * scale)
end

-- The scene shows while the model does, and while it loads at alpha 0:
-- a hidden scene may not load its model.
local function sync(world, scale)
	local visible = shown or loading
	if visible ~= sceneVisible then
		sceneVisible = visible
		if visible then
			scene:Show()
		else
			scene:Hide()
		end
	end
	if not visible then
		return
	end
	local alpha = 0
	if shown then
		local Tower = ns.Tower
		alpha = Tower and Tower.alpha() or 1
	end
	if alpha ~= sceneAlpha then
		scene:SetAlpha(alpha)
		sceneAlpha = alpha
	end
	if scale ~= sceneScale then
		anchor(world, scale)
	end
	local Driver = ns.Driver
	local paused = Driver and Driver.isPaused() or false
	if paused ~= scenePaused then
		ns.Model.pause(scene, paused)
		scenePaused = paused
	end
end

function Skin.create(c, b)
	canvas, board = c, b
	canvas:SetFrameLevel(board:GetFrameLevel() + 2)
end

function Skin.reset()
	lastWorld, lastTick = nil, nil
	want, wantZoom = nil, nil
	stateN, baseDisplay = 0, nil
	shown, loading = false, false
	if scene then
		sceneVisible = false
		sceneScale = nil
		scene:Hide()
	end
end

-- towerPx is nil while the tower is not on the board.
function Skin.render(world, scale, towerPx)
	if not board then
		return
	end
	if world ~= lastWorld then
		lastWorld, lastTick = world, nil
		compile(world)
	end
	local tick = world.tick
	if tick ~= lastTick then
		lastTick = tick
		local display, zoom
		if towerPx then
			display, zoom = resolve(world)
		end
		if display ~= want then
			want, wantZoom = display, zoom
			change()
		end
	end
	if not scene then
		return
	end
	if loading then
		poll()
	end
	sync(world, scale)
end

function Skin.shown()
	return shown
end

-- How far the scene's top stands above the tower's centre, at scale.
function Skin.top(scale)
	return (RAISE_UNITS + SIZE_UNITS / 2) * UNIT * scale
end
