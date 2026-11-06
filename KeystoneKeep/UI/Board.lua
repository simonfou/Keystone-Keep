local addonName, ns = ...

-- The arena: one clipped board frame, entities drawn as pooled textures.
-- Interpolation is keyed by entity id, so a slot reused by a new entity jumps
-- to its position instead of sliding from the previous one. Totems stand on
-- the tower in the simulation; a kind's visual fan offset spreads them
-- around its base. A kind whose visual is hidden (a slot ward that stands
-- for a state, such as a seal or a stance) is not drawn.
--
-- The overlay modules (Bars, Tower, Labels, Bolts and Skin) hang off the
-- board's create, reset, onEvent and render. Each is optional: a module
-- that is not loaded is skipped, and so is a column a world lacks.

local Board = {}
ns.Board = Board

local UNIT = 256
local MIN_PX = 2
local FLASH_SECONDS = 0.12
local SHOT_SECONDS = 0.12
local DEATH_SECONDS = 0.3
local HIT_SECONDS = 0.1
local AREA_SECONDS = 0.35
local AREA_ALPHA = 0.35
local FIELD_SECONDS = 0.4
local FIELD_ALPHA = 0.3
local FX_MAX = 96
local DEFAULT_VISUAL = { r = 170, g = 170, b = 170 }
local DEFAULT_AREA = { r = 255, g = 150, b = 60 }
local CAST_R, CAST_G, CAST_B = 0.7, 0.35, 1
local TINT_NONE, TINT_FLASH, TINT_CAST = 0, 1, 2

local max, floor = math.max, math.floor

-- The modules created and reset with the board, in call order.
local HOOKED = { "Bars", "Tower", "Labels", "Bolts", "Skin" }

local board, canvas
local free, freeCount = {}, 0
local slotTex = {}
local prevX, prevY, prevId = {}, {}, {}
local drawnMax = 0
local flashEnd = {}
local castEnd = {}
local now = 0
local lastTick = 0
local field
local SWEEP_FRAMES = 300
local sweepCounter = 0

-- The tower's id and the ids of the live entities whose look is hidden,
-- as of the last render.
local lastTowerId
local hiddenSet, hiddenList, hiddenN = {}, {}, 0

local fxTex, fxEnd, fxDur, fxX, fxY, fxA = {}, {}, {}, {}, {}, {}
local fieldEnd, fieldDur = 0, 1
local fxCount, fxNext = 0, 1

local function newTexture()
	local t = canvas:CreateTexture(nil, "ARTWORK")
	t:SetSnapToPixelGrid(false)
	t:SetTexelSnappingBias(0)
	return t
end

local function acquire()
	local t
	if freeCount > 0 then
		t = free[freeCount]
		free[freeCount] = nil
		freeCount = freeCount - 1
	else
		t = newTexture()
	end
	t:Show()
	return t
end

local function release(t)
	t:Hide()
	t.kkId = nil
	t.kkTint = nil
	t.kkPx = nil
	t.kkX = nil
	t.kkY = nil
	t.kkAlpha = nil
	t.kkSkin = nil
	freeCount = freeCount + 1
	free[freeCount] = t
end

local function visualFor(kind)
	local content = ns.Content
	local visual = content and content.visual
	return visual and visual[kind] or DEFAULT_VISUAL
end

-- The class's own tower colour, where classes share a tower kind.
local function towerColorFor(world)
	local header = world.header
	local colors = ns.Content and ns.Content.towerColor
	return header and colors and colors[header.class] or nil
end

-- color, when given, replaces the kind's colour. A pooled texture keeps
-- what its last entity left on it, so every property is set here.
local function style(t, kind, team, color)
	local v = visualFor(kind)
	local c = color or v
	t.kkR, t.kkG, t.kkB = (c.r or 170) / 255, (c.g or 170) / 255, (c.b or 170) / 255
	t.kkSize = v.size
	t.kkFanX = (v.fanX or 0) * UNIT
	t.kkFanY = (v.fanY or 0) * UNIT
	t:SetColorTexture(t.kkR, t.kkG, t.kkB, 1)
	t:SetAlpha(1)
	t.kkAlpha = 1
	t:SetDrawLayer("ARTWORK", team == 1 and 2 or 1)
end

function Board.create(parent)
	board = CreateFrame("Frame", nil, parent)
	board:SetClipsChildren(true)
	local bg = board:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints(board)
	bg:SetColorTexture(0.11, 0.13, 0.10, 1)
	canvas = CreateFrame("Frame", nil, board)
	canvas:SetAllPoints(board)
	field = canvas:CreateTexture(nil, "ARTWORK", nil, 4)
	field:SetAllPoints(canvas)
	field:Hide()
	Board.frame = board
	for i = 1, #HOOKED do
		local M = ns[HOOKED[i]]
		if M then
			M.create(canvas, board)
		end
	end
	return board
end

-- The arena point under the cursor, in 1/256 arena units, or nil.
function Board.cursorToArena(world)
	if not board then
		return nil
	end
	local cx, cy = ns.Api.cursor(board)
	local bx, by = board:GetCenter()
	local width = board:GetWidth()
	if not cx or not bx or not width or width <= 0 then
		return nil
	end
	local scale = width / (2 * world.arenaHalf)
	return floor((cx - bx) / scale + 0.5), floor((cy - by) / scale + 0.5)
end

function Board.reset()
	for i = 1, drawnMax do
		local t = slotTex[i]
		if t then
			release(t)
			slotTex[i] = nil
		end
	end
	-- Ids restart with each world, so no previous position may carry over.
	for i = 1, #prevId do
		prevId[i] = false
	end
	drawnMax = 0
	for id in pairs(flashEnd) do
		flashEnd[id] = nil
	end
	for id in pairs(castEnd) do
		castEnd[id] = nil
	end
	for i = 1, fxCount do
		fxEnd[i] = 0
		fxTex[i]:Hide()
	end
	fieldEnd = 0
	if field then
		field:Hide()
	end
	lastTowerId = nil
	for i = 1, hiddenN do
		hiddenSet[hiddenList[i]] = nil
	end
	hiddenN = 0
	for i = 1, #HOOKED do
		local M = ns[HOOKED[i]]
		if M then
			M.reset()
		end
	end
end

-- Whether id is the tower or a live slot ward whose look is hidden, as of
-- the last render: the abilities of seals and stances fire as the tower's.
function Board.isTowerId(id)
	return id ~= nil and (id == lastTowerId or hiddenSet[id] == true)
end

-- Called before every tick: the positions the next frame interpolates from.
function Board.capture(world)
	local ent = world.ent
	local alive, ids, xs, ys = ent.alive, ent.id, ent.x, ent.y
	for i = 1, ent.count do
		prevX[i] = xs[i]
		prevY[i] = ys[i]
		prevId[i] = alive[i] and ids[i] or false
	end
end

function Board.setTime(t)
	now = t
end

-- sizeUnits is the effect's width in arena units, alpha its starting
-- opacity; it fades out over seconds.
local function addFx(x, y, seconds, r, g, b, sizeUnits, alpha)
	local i = fxNext
	local t = fxTex[i]
	if not t then
		t = newTexture()
		fxTex[i] = t
		fxCount = i
	end
	-- Areas draw under the entities, sparks over them.
	t:SetDrawLayer("ARTWORK", alpha and 0 or 3)
	t:SetColorTexture(r, g, b, 1)
	t.kkSize = sizeUnits
	t.kkPx = nil
	fxEnd[i] = now + seconds
	fxDur[i] = seconds
	fxX[i] = x
	fxY[i] = y
	fxA[i] = alpha or 1
	fxNext = i % FX_MAX + 1
end

local function areaColor(ability)
	local areas = ns.Content and ns.Content.areaVisual
	return areas and areas[ability] or DEFAULT_AREA
end

-- Presentation events only: nothing here feeds back into the simulation.
function Board.onEvent(kind, a, b, x, y, v)
	if kind == "hit" then
		if b then
			flashEnd[b] = now + FLASH_SECONDS
		end
		-- v is the damage taken times 2, plus 1 on a critical hit.
		if x and y then
			local crit = v and v % 2 == 1
			addFx(x, y, HIT_SECONDS, 1, 1, 0.75, crit and 2.5 or 1.5)
		end
	elseif kind == "shot" then
		if x and y then
			addFx(x, y, SHOT_SECONDS, 1, 0.9, 0.45, 1)
		end
	elseif kind == "area" then
		-- b is the ability id, v the radius in 1/256 units (0: the field).
		local c = areaColor(b)
		if v and v > 0 then
			addFx(x, y, AREA_SECONDS, c.r / 255, c.g / 255, c.b / 255, 2 * v / UNIT, AREA_ALPHA)
		elseif field then
			field:SetColorTexture(c.r / 255, c.g / 255, c.b / 255, 1)
			fieldEnd = now + FIELD_SECONDS
			fieldDur = FIELD_SECONDS
		end
	elseif kind == "castStart" then
		-- v is the tick the cast ends on.
		if a and v then
			castEnd[a] = v
		end
	elseif kind == "castStop" then
		if a then
			castEnd[a] = nil
		end
	elseif kind == "death" then
		-- death carries the entity id in a and its content kind in b.
		if a then
			flashEnd[a] = nil
			castEnd[a] = nil
		end
		if x and y then
			addFx(x, y, DEATH_SECONDS, 0.85, 0.25, 0.2, 4)
		end
	end
	local M = ns.Tower
	if M then
		M.onEvent(kind, a, b, x, y, v)
	end
	M = ns.Labels
	if M then
		M.onEvent(kind, a, b, x, y, v)
	end
	M = ns.Bolts
	if M then
		M.onEvent(kind, a, b, x, y, v)
	end
end

-- visual.size is a radius in arena units, like the simulation's radius.
local function sizePx(t, radius, scale)
	if t.kkSize then
		return max(MIN_PX, t.kkSize * 2 * UNIT * scale)
	end
	return max(MIN_PX, (radius or UNIT) * 2 * scale)
end

local function renderFx(scale)
	for i = 1, fxCount do
		local t = fxTex[i]
		local remaining = fxEnd[i] - now
		if remaining > 0 then
			local px = max(MIN_PX, t.kkSize * UNIT * scale)
			if t.kkPx ~= px then
				t:SetSize(px, px)
				t.kkPx = px
			end
			t:SetPoint("CENTER", canvas, "CENTER", fxX[i] * scale, fxY[i] * scale)
			t:SetAlpha(fxA[i] * remaining / fxDur[i])
			t:Show()
		elseif t:IsShown() then
			t:Hide()
		end
	end
	local remaining = fieldEnd - now
	if remaining > 0 then
		field:SetAlpha(FIELD_ALPHA * remaining / fieldDur)
		field:Show()
	elseif field:IsShown() then
		field:Hide()
	end
end

function Board.render(world, alpha)
	if not board then
		return
	end
	local width = board:GetWidth()
	if not width or width <= 0 then
		return
	end
	local scale = width / (2 * world.arenaHalf)
	local tick = world.tick
	lastTick = tick
	local ent = world.ent
	local count = ent.count
	local alive, ids, kinds, teams = ent.alive, ent.id, ent.kind, ent.team
	local xs, ys, radii = ent.x, ent.y, ent.radius
	local towerSlot = world.towerSlot
	local towerColor = towerColorFor(world)
	local Bars, Tower, Skin = ns.Bars, ns.Tower, ns.Skin
	-- nil without Bars or without the columns a hand-built world may lack.
	local flags = Bars and ent.hp and ent.maxHp and ent.flags
	local hps, maxHps = ent.hp, ent.maxHp
	for i = 1, hiddenN do
		hiddenSet[hiddenList[i]] = nil
	end
	hiddenN = 0

	for i = 1, count do
		local t = slotTex[i]
		local look = alive[i] and visualFor(kinds[i])
		if look and not look.hidden then
			local id = ids[i]
			if not t then
				t = acquire()
				slotTex[i] = t
			end
			if t.kkId ~= id then
				t.kkId = id
				t.kkTint = nil
				t.kkPx = nil
				style(t, kinds[i], teams[i], i == towerSlot and towerColor)
			end
			local px = sizePx(t, radii[i], scale)
			if t.kkPx ~= px then
				t:SetSize(px, px)
				t.kkPx = px
			end
			local x, y = xs[i], ys[i]
			if prevId[i] == id then
				local x0, y0 = prevX[i], prevY[i]
				x = x0 + (x - x0) * alpha
				y = y0 + (y - y0) * alpha
			end
			x, y = (x + t.kkFanX) * scale, (y + t.kkFanY) * scale
			if t.kkX ~= x or t.kkY ~= y then
				t:SetPoint("CENTER", canvas, "CENTER", x, y)
				t.kkX, t.kkY = x, y
			end
			if flags and flags[i] > 0 then
				Bars.entity(id, flags[i], hps[i], maxHps[i], x, y, px)
			end
			local tint = TINT_NONE
			local flashUntil = flashEnd[id]
			if flashUntil and flashUntil > now then
				tint = TINT_FLASH
			elseif flashUntil then
				flashEnd[id] = nil
			end
			local castUntil = castEnd[id]
			if castUntil then
				if castUntil <= tick then
					castEnd[id] = nil
				elseif tint == TINT_NONE then
					tint = TINT_CAST
				end
			end
			if t.kkTint ~= tint then
				if tint == TINT_FLASH then
					t:SetColorTexture(1, 1, 1, 1)
				elseif tint == TINT_CAST then
					t:SetColorTexture(CAST_R, CAST_G, CAST_B, 1)
				else
					t:SetColorTexture(t.kkR, t.kkG, t.kkB, 1)
				end
				t.kkTint = tint
			end
		else
			if look then
				local id = ids[i]
				hiddenN = hiddenN + 1
				hiddenList[hiddenN] = id
				hiddenSet[id] = true
				if Tower then
					Tower.noteHidden(kinds[i], id)
				end
			end
			if t then
				release(t)
				slotTex[i] = nil
			end
		end
	end
	for i = count + 1, drawnMax do
		local t = slotTex[i]
		if t then
			release(t)
			slotTex[i] = nil
		end
	end
	drawnMax = count
	renderFx(scale)

	local towerTex = towerSlot and slotTex[towerSlot]
	local towerPx
	lastTowerId = nil
	if towerTex then
		lastTowerId, towerPx = towerTex.kkId, towerTex.kkPx
		-- The model stands in for the square while it shows.
		local skinShown = Skin and Skin.shown() or false
		if towerTex.kkSkin ~= skinShown then
			if skinShown then
				towerTex:Hide()
			else
				towerTex:Show()
			end
			towerTex.kkSkin = skinShown
		end
	end

	if Bars then
		Bars.finish(world, scale)
	end
	if Tower then
		Tower.render(world, scale, now, towerTex, towerPx)
	end
	local Labels = ns.Labels
	if Labels then
		Labels.render(world, scale, now, towerPx)
	end
	local Bolts = ns.Bolts
	if Bolts then
		Bolts.render(scale, now)
	end
	if Skin then
		Skin.render(world, scale, towerPx)
	end

	-- Flashes and casts on entities that left without a death event expire here.
	sweepCounter = sweepCounter + 1
	if sweepCounter >= SWEEP_FRAMES then
		sweepCounter = 0
		for id, t in pairs(flashEnd) do
			if t <= now then
				flashEnd[id] = nil
			end
		end
		for id, t in pairs(castEnd) do
			if t <= lastTick then
				castEnd[id] = nil
			end
		end
	end
end
