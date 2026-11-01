local addonName, ns = ...

-- The arena: one clipped board frame, entities drawn as pooled textures.
-- Interpolation is keyed by entity id, so a slot reused by a new entity jumps
-- to its position instead of sliding from the previous one.

local Board = {}
ns.Board = Board

local UNIT = 256
local MIN_PX = 2
local FLASH_SECONDS = 0.12
local SHOT_SECONDS = 0.12
local DEATH_SECONDS = 0.3
local FX_MAX = 64
local DEFAULT_VISUAL = { r = 170, g = 170, b = 170 }

local max = math.max

local board, canvas
local free, freeCount = {}, 0
local slotTex = {}
local prevX, prevY, prevId = {}, {}, {}
local drawnMax = 0
local flashEnd = {}
local now = 0
local SWEEP_FRAMES = 300
local sweepCounter = 0

local fxTex, fxEnd, fxDur, fxX, fxY = {}, {}, {}, {}, {}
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
	t.kkFlash = nil
	t.kkPx = nil
	t.kkX = nil
	t.kkY = nil
	freeCount = freeCount + 1
	free[freeCount] = t
end

local function visualFor(kind)
	local content = ns.Content
	local visual = content and content.visual
	return visual and visual[kind] or DEFAULT_VISUAL
end

local function style(t, kind, team)
	local v = visualFor(kind)
	t.kkR, t.kkG, t.kkB = (v.r or 170) / 255, (v.g or 170) / 255, (v.b or 170) / 255
	t.kkSize = v.size
	t:SetColorTexture(t.kkR, t.kkG, t.kkB, 1)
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
	Board.frame = board
	return board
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
	for i = 1, fxCount do
		fxEnd[i] = 0
		fxTex[i]:Hide()
	end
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

local function addFx(x, y, seconds, r, g, b, sizeUnits)
	local i = fxNext
	local t = fxTex[i]
	if not t then
		t = newTexture()
		t:SetDrawLayer("ARTWORK", 3)
		fxTex[i] = t
		fxCount = i
	end
	t:SetColorTexture(r, g, b, 1)
	t.kkSize = sizeUnits
	t.kkPx = nil
	fxEnd[i] = now + seconds
	fxDur[i] = seconds
	fxX[i] = x
	fxY[i] = y
	fxNext = i % FX_MAX + 1
end

-- Presentation events only: nothing here feeds back into the simulation.
function Board.onEvent(kind, a, b, x, y)
	if kind == "hit" then
		if b then
			flashEnd[b] = now + FLASH_SECONDS
		end
	elseif kind == "shot" then
		if x and y then
			addFx(x, y, SHOT_SECONDS, 1, 0.9, 0.45, 1)
		end
	elseif kind == "death" then
		-- death carries the entity id in a and its content kind in b.
		if a then
			flashEnd[a] = nil
		end
		if x and y then
			addFx(x, y, DEATH_SECONDS, 0.85, 0.25, 0.2, 4)
		end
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
			t:SetAlpha(remaining / fxDur[i])
			t:Show()
		elseif t:IsShown() then
			t:Hide()
		end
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
	local ent = world.ent
	local count = ent.count
	local alive, ids, kinds, teams = ent.alive, ent.id, ent.kind, ent.team
	local xs, ys, radii = ent.x, ent.y, ent.radius

	for i = 1, count do
		local t = slotTex[i]
		if alive[i] then
			local id = ids[i]
			if not t then
				t = acquire()
				slotTex[i] = t
			end
			if t.kkId ~= id then
				t.kkId = id
				t.kkFlash = nil
				t.kkPx = nil
				style(t, kinds[i], teams[i])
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
			x, y = x * scale, y * scale
			if t.kkX ~= x or t.kkY ~= y then
				t:SetPoint("CENTER", canvas, "CENTER", x, y)
				t.kkX, t.kkY = x, y
			end
			local flashUntil = flashEnd[id]
			if flashUntil and flashUntil > now then
				if not t.kkFlash then
					t:SetColorTexture(1, 1, 1, 1)
					t.kkFlash = true
				end
			else
				if flashUntil then
					flashEnd[id] = nil
				end
				if t.kkFlash then
					t:SetColorTexture(t.kkR, t.kkG, t.kkB, 1)
					t.kkFlash = nil
				end
			end
		elseif t then
			release(t)
			slotTex[i] = nil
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

	-- Flashes on entities that left without a death event expire here.
	sweepCounter = sweepCounter + 1
	if sweepCounter >= SWEEP_FRAMES then
		sweepCounter = 0
		for id, t in pairs(flashEnd) do
			if t <= now then
				flashEnd[id] = nil
			end
		end
	end
end
