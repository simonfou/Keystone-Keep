local addonName, ns = ...

-- Bolts in flight and chain arcs, drawn from the shot and arc events to
-- the hit that follows them. A shot with a target, or an arc, notes where
-- the next hit on that target comes from; the hit then sends a tracer from
-- there to the target. Hits land at once in the simulation, so the tracer
-- trails the hit's spark rather than leading it. A note no hit used is
-- dropped at the next render, which follows every drain.
--
-- An enemy's shot carries no ability (v is 0). Its tracer takes a colour
-- of its own, so a bolt flying at the tower does not read as one of the
-- tower's.
--
-- A melee ability sends no tracer, neither for its shot nor for an arc:
-- nothing flies from a strike made at arm's length, and its hit shows on
-- the target.

local Bolts = {}
ns.Bolts = Bolts

local UNIT = 256
local MIN_PX = 2
local POOL_MAX = 48
local BOLT_SECONDS = 0.12
-- The tracer's side in arena units, and how much it fades on its way.
local BOLT_UNITS = 1.5
local FADE = 0.5
-- The tracer's colour by what sent it. ENEMY set to false draws no bolt
-- for an enemy's shot.
local SHOT = { 1, 0.9, 0.45 }
local ARC = { 0.6, 0.8, 1 }
local ENEMY = { 1, 0.35, 0.3 }

local max = math.max

local canvas
local tex = {}
local made, liveN = 0, 0
local nextSlot = 1
-- Per pool slot: the start (false until the first render after its hit),
-- the source and target in arena units, and whether it is live.
local startAt, fromX, fromY, toX, toY, live = {}, {}, {}, {}, {}, {}

-- The pending sources by target id, their colours, and the list of ids
-- noted.
local pendX, pendY, pendCol = {}, {}, {}
local pendList, pendN = {}, 0

local function clearPending()
	for i = 1, pendN do
		local id = pendList[i]
		pendX[id], pendY[id], pendCol[id] = nil, nil, nil
		pendList[i] = nil
	end
	pendN = 0
end

local function note(id, x, y, col)
	if pendX[id] == nil then
		pendN = pendN + 1
		pendList[pendN] = id
	end
	pendX[id], pendY[id], pendCol[id] = x, y, col
end

-- Whether ability id of the run under way is a melee one.
local function melee(id)
	local Driver, Sim = ns.Driver, ns.Sim
	local world = Driver and Sim and Driver.getWorld()
	local spec = world and world.spec
	local index = spec and spec.abilityIndex and spec.abilityIndex[id]
	return index ~= nil and Sim.Int.hasBit(spec.abilities[index].tags, Sim.Defs.TAG_MELEE)
end

local function spawn(x0, y0, x1, y1, col)
	local i = nextSlot
	local t = tex[i]
	if not t then
		t = canvas:CreateTexture(nil, "ARTWORK", nil, 3)
		t:SetSnapToPixelGrid(false)
		t:SetTexelSnappingBias(0)
		t:Hide()
		tex[i] = t
		made = i
	end
	t:SetColorTexture(col[1], col[2], col[3], 1)
	if not live[i] then
		live[i] = true
		liveN = liveN + 1
	end
	startAt[i] = false
	fromX[i], fromY[i], toX[i], toY[i] = x0, y0, x1, y1
	nextSlot = i % POOL_MAX + 1
end

function Bolts.create(c)
	canvas = c
end

function Bolts.reset()
	for i = 1, made do
		live[i] = false
		tex[i]:Hide()
	end
	liveN = 0
	nextSlot = 1
	clearPending()
end

-- shot: a is the source id, b the target id (0: none), x and y the
-- source's position, v the ability id (0: an enemy's attack). arc: a and
-- b are the ids it jumps from and to, x and y the position it jumps from,
-- v the ability id.
-- hit: b is the target id, x and y its position.
function Bolts.onEvent(kind, a, b, x, y, v)
	if kind == "hit" then
		local x0 = b and pendX[b]
		if x0 and x and y then
			spawn(x0, pendY[b], x, y, pendCol[b])
			-- Only the first hit after the note: a burn's tick is no bolt.
			pendX[b], pendY[b], pendCol[b] = false, false, false
		end
	elseif kind == "shot" or kind == "arc" then
		if b and b > 0 and x and y then
			local col = SHOT
			if kind == "arc" then
				col = ARC
			elseif v == 0 then
				col = ENEMY
			end
			if col and v and v > 0 and melee(v) then
				col = false
			end
			if col then
				note(b, x, y, col)
			elseif pendX[b] then
				-- No tracer: a note left on this target is not this hit's.
				pendX[b], pendY[b], pendCol[b] = false, false, false
			end
		end
	end
end

-- The number of bolts in flight, for the tests.
function Bolts.live()
	return liveN
end

function Bolts.render(scale, now)
	if pendN > 0 then
		clearPending()
	end
	if liveN == 0 then
		return
	end
	local px
	for i = 1, made do
		if live[i] then
			local t = tex[i]
			local start = startAt[i]
			if not start then
				start = now
				startAt[i] = now
				t:Show()
			end
			local p = (now - start) / BOLT_SECONDS
			if p >= 1 then
				live[i] = false
				liveN = liveN - 1
				t:Hide()
			else
				px = px or max(MIN_PX, BOLT_UNITS * UNIT * scale)
				if t.kkPx ~= px then
					t:SetSize(px, px)
					t.kkPx = px
				end
				local x0, y0 = fromX[i], fromY[i]
				t:SetPoint("CENTER", canvas, "CENTER", (x0 + (toX[i] - x0) * p) * scale, (y0 + (toY[i] - y0) * p) * scale)
				t:SetAlpha(1 - FADE * p)
			end
		end
	end
end
