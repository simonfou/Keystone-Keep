local addonName, ns = ...

-- The tower's 3D model, drawn through Compat/Model.lua. While shown() is
-- true the board leaves the tower's square out; otherwise the square is
-- the tower's look.
--
-- One scene and one actor, made on the first skin to show and reused.
-- The scene sits between the board's low frame and its canvas, so the
-- enemies and the ultimate's ring draw under the model, the keep's allies
-- and the tower's overlay over it, and the window's overlay over
-- everything; it never takes the mouse. The skin's state is resolved
-- once per new tick, from a buff that is up, a card the run owns or the
-- ward that holds an element slot, and the model is loaded and framed
-- only when the display changes. state() tells which of the class's
-- states the model shows, so the tower's badge leaves out what the model
-- already shows.
-- A display that fails to load, loads too slowly or has no box leaves
-- the square showing until the next change.
--
-- A skin with attack or cast animations plays one when the tower fires
-- anything but a buff, at most one start per ANIM_GAP, and stands again
-- STAND_AFTER after the last start.

local Skin = {}
ns.Skin = Skin

local UNIT = 256
-- The scene's side and how far it stands above the tower's centre, in
-- arena units.
local SIZE_UNITS = 28
local RAISE_UNITS = 4
local LOAD_SECONDS = 2
-- The longest gap between two polls a load's wait counts: renders stop
-- while the window is hidden.
local POLL_GAP = 0.25
local ANIM_GAP = 0.5
local STAND_AFTER = 1.5
local STAND = 0
local PENDING_MAX = 16

local min = math.min

local board, canvas
local scene, actor
local shown = false
local loading = false
local waited, polledAt = 0, 0

-- The class's states for the current world: buff, card or ward index
-- (false when the state is not of that kind), the element slot that ward
-- holds (0 for the other kinds), display and zoom.
local stateN = 0
local stateBuff, stateCard, stateDisplay, stateZoom = {}, {}, {}, {}
local stateWard, stateElem = {}, {}
local baseDisplay, baseZoom
-- The state the display wanted stands for (0: the skin's own display).
local wantState = 0

local lastWorld, lastTick
-- The display wanted, and the one the actor holds framed.
local want, wantZoom
local framed
-- What the scene was last given.
local sceneVisible, sceneAlpha, sceneScale, scenePaused

-- The skin's animations, the shots fired since the last render (source
-- entity id and ability content id, oldest first), when the last
-- animation started and whether it still plays.
local animAttack, animCast
local pendSrc, pendAbility, pendN = {}, {}, 0
local animAt, animating = 0, false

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
	animAttack, animCast = nil, nil
	local header = world.header
	local skins = ns.Content and ns.Content.skins
	local skin = header and skins and skins[header.class]
	if not skin then
		return
	end
	animAttack, animCast = skin.attack, skin.cast
	local Api = ns.Api
	local faction = Api and Api.playerFaction()
	local race = Api and Api.playerRace()
	baseDisplay, baseZoom = displayOf(skin, faction, race), skin.zoom or 1
	local states, spec = skin.states, world.spec
	if not states or not spec then
		return
	end
	local wardIndex, wards = spec.wardIndex, spec.wards
	for i = 1, #states do
		local s = states[i]
		local b = s.buff and spec.buffIndex and spec.buffIndex[s.buff]
		local c = s.card and spec.cardIndex and spec.cardIndex[s.card]
		-- A ward counts only where it holds an element slot.
		local w = s.ward and wardIndex and wardIndex[s.ward]
		local e = w and wards[w].elem or 0
		if e == 0 then
			w = nil
		end
		if b or c or w then
			stateN = stateN + 1
			stateBuff[stateN], stateCard[stateN] = b or false, c or false
			stateWard[stateN], stateElem[stateN] = w or false, e
			stateDisplay[stateN] = displayOf(s, faction, race)
			stateZoom[stateN] = s.zoom or skin.zoom or 1
		end
	end
end

local function resolve(world)
	local Sim = ns.Sim
	local Buff = world.buf and Sim and Sim.Buff
	local picks = world.card and world.card.picks
	-- The ward holding each element slot: it stays while the slot's totem
	-- or pet falls and comes back.
	local held = world.elem and world.elem.spec
	for i = 1, stateN do
		local b, c, w = stateBuff[i], stateCard[i], stateWard[i]
		if (b and Buff and Buff.left(world, b) > 0) or (c and picks and picks[c] > 0)
			or (w and held and held[stateElem[i]] == w) then
			return stateDisplay[i], stateZoom[i], i
		end
	end
	return baseDisplay, baseZoom, 0
end

-- A new display wanted: shown at once if the actor holds it, else loaded.
local function change()
	loading = false
	animating = false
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
		scene:SetFrameLevel(board:GetFrameLevel() + 2)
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

-- The tower's latest shot since the last render starts its animation: an
-- attack for a melee ability, a cast otherwise. Without a new shot, the
-- model stands again once the last animation has had its time.
local function animate(world, n)
	local t = now()
	if n > 0 and t - animAt >= ANIM_GAP then
		local slot, ent, spec = world.towerSlot, world.ent, world.spec
		local tower = slot and ent and ent.id and ent.id[slot]
		-- The tower's latest shot that is no buff: a buff is neither a strike
		-- nor a cast at anything, so the model keeps what it plays.
		local Sim = ns.Sim
		local index
		for i = n, 1, -1 do
			if pendSrc[i] == tower then
				index = spec and spec.abilityIndex and spec.abilityIndex[pendAbility[i]]
				if not index or spec.abilities[index].act ~= Sim.Defs.ACT_BUFF then
					break
				end
				index = nil
			end
		end
		if index then
			local melee = Sim.Int.hasBit(spec.abilities[index].tags, Sim.Defs.TAG_MELEE)
			local anim = melee and animAttack or animCast
			if anim then
				ns.Model.animate(actor, anim)
				animAt, animating = t, true
				return
			end
		end
	end
	if animating and t - animAt >= STAND_AFTER then
		ns.Model.animate(actor, STAND)
		animating = false
	end
end

-- The board puts its low frame one level over it and the canvas three:
-- the scene takes the level between.
function Skin.create(c, b)
	canvas, board = c, b
end

-- Keeps the shots and areas fired, to animate the model at the next
-- render; the tower's are told apart there.
function Skin.onEvent(kind, a, b, x, y, v)
	local id
	if kind == "shot" or kind == "interrupt" then
		id = v
	elseif kind == "area" then
		id = b
	else
		return
	end
	if id and id > 0 and pendN < PENDING_MAX then
		pendN = pendN + 1
		pendSrc[pendN], pendAbility[pendN] = a, id
	end
end

function Skin.reset()
	lastWorld, lastTick = nil, nil
	want, wantZoom, wantState = nil, nil, 0
	stateN, baseDisplay = 0, nil
	animAttack, animCast = nil, nil
	pendN, animAt, animating = 0, 0, false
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
		local display, zoom, state
		if towerPx then
			display, zoom, state = resolve(world)
		end
		wantState = state or 0
		if display ~= want then
			want, wantZoom = display, zoom
			change()
		end
	end
	local n = pendN
	pendN = 0
	if not scene then
		return
	end
	if loading then
		poll()
	end
	sync(world, scale)
	if shown and not scenePaused and (animAttack or animCast) then
		animate(world, n)
	end
end

function Skin.shown()
	return shown
end

-- Whether a model load is under way: it needs renders to finish, the run
-- paused or not.
function Skin.loading()
	return loading
end

-- The buff, card and ward indices (false where the state is not of that
-- kind) of the class's state whose display the model shows, or nil while
-- it shows the skin's own display, loads another or does not show.
function Skin.state()
	if not shown or framed ~= want or wantState == 0 then
		return nil
	end
	return stateBuff[wantState], stateCard[wantState], stateWard[wantState]
end

-- How far the scene's top stands above the tower's centre, at scale.
function Skin.top(scale)
	return (RAISE_UNITS + SIZE_UNITS / 2) * UNIT * scale
end
