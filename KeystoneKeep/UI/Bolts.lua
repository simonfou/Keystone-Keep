local addonName, ns = ...

-- Bolts in flight and chain arcs, drawn from the shot and arc events to
-- the hit that follows them. A shot with a target, or an arc, notes where
-- the next hit on that target comes from; the hit then sends a tracer from
-- there to the target. Hits land at once in the simulation, so the tracer
-- trails the hit's spark rather than leading it. A tracer's note that no
-- hit used is dropped at the next render, which follows every drain.
--
-- An enemy's shot carries no ability (v is 0). Its tracer takes a colour
-- of its own, so a bolt flying at the tower does not read as one of the
-- tower's.
--
-- A melee ability sends no tracer, neither for its shot nor for an arc:
-- nothing flies from a strike made at arm's length, and its hit shows on
-- the target.
--
-- On Forever, the tower's side sends a missile in place of the tracer: a
-- few pictures of the client's own spell art (LOOKS), turned to fly nose
-- first along the tracer's path. It is the ability's own, a melee one's
-- too (Content.missileOf in Content/SpellKits.lua), else its school's
-- (Content.missileSchool). A pet's bite and a strike at arm's length that
-- lacks the melee tag (Content.missileOf's false) send nothing there, nor
-- does a drop (a trap, a rain of fire): it lands on the ground, and acts
-- later. The textures were checked on that client's build alone, as the
-- impacts' were (UI/Impacts.lua); another client keeps the tracer. A
-- missile plays no sound.
--
-- A shot that deals no damage (Serpent Sting, a curse) pushes no hit. Its
-- missile flies all the same, to where its target is drawn (settle).
--
-- An area pushes no shot, so it takes an entry of its own to send one. One
-- around the tower (Multi-Shot) sends a missile to each enemy it hits; a
-- ward's (Volley's pulse) one from the tower to its centre; a strike's
-- splash around its target (Righteous Hammer) none of its own.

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

-- The farthest a pet's bite reaches, in simulation units. Its reach alone
-- tells a bite from a pet's bolt: the Hunter's and the Warlock's pets bite
-- without the melee tag, and the tags are hashed content.
local PET_CONTACT = 8 * UNIT

local MISSILES, LAYERS = 12, 3
-- How far ahead of what sends it a missile starts, in arena units: the
-- canvas lies over the hero, and a tail would stick out behind.
local LEAD = 10

local abs, floor, max, min, sqrt = math.abs, math.floor, math.max, math.min, math.sqrt
local cos, sin, rad = math.cos, math.sin, math.rad

-- The client's textures, by FileDataID; the comment is the file's name
-- under Spells\ unless it has a folder. Those on black (no alpha) only
-- draw with ADD. The ones with a nose point it at their left edge.
local ARROW = 240791 -- arrow2
local THROWING_STAR = 1271563 -- shurikenstorm
local HAMMER = 133061 -- Interface\Icons\inv_hammer_24, on black
local BLUE_COMET = 166716 -- ribbonblur1bea_blue, on black
local PURPLE_COMET = 166719 -- ribbonblur1bea_purple, on black
local GOLD_COMET = 166717 -- ribbonblur1bea_gold, on black
local LONG_COMET = 1616364 -- ribbon_artifact_bluelight_gammadown
local STREAK = 166260 -- grad2db, on black
local LAVA_LUMP = 166449 -- lavalump2, on black
local CLOUD_BOOK = 165805 -- clouds8x8, 8 by 8
local FLAME_BOOK = 131962 -- Interface\GLUES\MODELS\UI_MainMenu\flamelick, 4 by 4
local BLUE_BALL = 166494 -- lightningball, on black
local GREEN_BALL = 166495 -- lightningball_green, on black
local ZAP = 167226 -- zap1, on black
local GREEN_ZAP = 200783 -- lightning_green, on black
local SHADOW_BALL = 8533006 -- deathcoil_missile_8533006, on black
local BLUE_GLOW = 999633 -- blue_glow2
local GREEN_GLOW = 165426 -- Particles\green_glow3, on black
local PURPLE_GLOW = 166668 -- purple_glow
local FLARE = 948001 -- flare
local STAR = 949743 -- star5tga, on black
local GOLD_STAR = 166977 -- starflashyellowa, on black
local SNOWFLAKE = 166914 -- snowflake2
local ICE = 166365 -- ice3b_b
local TWIRL = 1616365 -- tripletwirl_gold_blue

-- A look: ms, how long it flies, and up to LAYERS layers, the first the
-- lowest:
--   file        the texture; mix draws it with BLEND rather than ADD
--   w, h        its length along the flight and its breadth, in arena
--               units (h is w unless given)
--   x           its centre's place along the flight, in the same unit:
--               0 is the point that reaches the target, less is behind it
--   r, g, b, a  its colour and its alpha
--   spin        degrees it turns by on its way
--   side        the sheet's frames a side: it plays them all on its way,
--               upright
--   crop        the share of each edge left out, its frame's: it turns by
--               quarters only, since a finer turn would show the frame
-- Each follows the missile model of its spells on Forever 1.60.1.71619 (its
-- textures, its particles' colours), with a flat picture of an arrow, a
-- hammer and a throwing star for those the models build from a mesh. The
-- schools' own, last, follow none: they are smaller, so that a spell's
-- missile stands out among them.
local LOOKS = {
	-- Shots.
	arrow = {
		ms = 190,
		{ file = STREAK, w = 18, h = 4, x = -10, r = 1, g = 0.8, b = 0.35, a = 0.7 },
		{ file = FLARE, w = 7, x = -3, r = 1, g = 0.8, b = 0.3 },
		{ file = ARROW, mix = true, w = 14, x = -7 },
	},
	arcanearrow = {
		ms = 190,
		{ file = PURPLE_COMET, w = 19, h = 9, x = -8 },
		{ file = PURPLE_GLOW, w = 10, x = -3 },
		{ file = ARROW, mix = true, w = 14, x = -7 },
	},
	poisonarrow = {
		ms = 190,
		{ file = STREAK, w = 18, h = 5, x = -10, r = 0.5, g = 1, b = 0.25, a = 0.9 },
		{ file = GREEN_GLOW, w = 10, x = -3 },
		{ file = ARROW, mix = true, w = 14, x = -7 },
	},
	snipe = {
		ms = 190,
		{ file = LONG_COMET, w = 34, h = 14, x = -14 },
		{ file = TWIRL, w = 10, x = -3, spin = 300 },
		{ file = ARROW, mix = true, w = 14, x = -7 },
	},
	volley = {
		ms = 220,
		{ file = PURPLE_COMET, w = 20, h = 8, x = -8 },
		{ file = PURPLE_GLOW, w = 12 },
		{ file = FLARE, w = 8, r = 0.7, g = 0.6, b = 1 },
	},
	bullet = {
		ms = 150,
		{ file = STREAK, w = 20, h = 4, x = -9, r = 1, g = 0.65, b = 0.2 },
		{ file = FLARE, w = 8, r = 1, g = 0.75, b = 0.3 },
	},
	shuriken = {
		ms = 190,
		{ file = THROWING_STAR, mix = true, w = 28, h = 7, x = -12 },
	},
	-- Nature.
	wrath = {
		ms = 230,
		{ file = GREEN_ZAP, w = 20, h = 6, x = -9 },
		{ file = GREEN_GLOW, w = 14 },
		{ file = GREEN_BALL, w = 12, spin = 200 },
	},
	lightning = {
		ms = 230,
		{ file = ZAP, w = 22, h = 10, x = -9 },
		{ file = BLUE_GLOW, w = 12 },
		{ file = BLUE_BALL, w = 13, spin = 200 },
	},
	-- Fire.
	fireball = {
		ms = 230,
		{ file = GOLD_COMET, w = 25, h = 13, x = -8, r = 1, g = 0.55, b = 0.3 },
		{ file = CLOUD_BOOK, w = 14, x = -4, side = 8, r = 1, g = 0.45, b = 0.05 },
		{ file = LAVA_LUMP, w = 11 },
	},
	pyroblast = {
		ms = 260,
		{ file = GOLD_COMET, w = 37, h = 20, x = -11, r = 1, g = 0.55, b = 0.3 },
		{ file = CLOUD_BOOK, w = 22, x = -5, side = 8, r = 1, g = 0.45, b = 0.05 },
		{ file = LAVA_LUMP, w = 17 },
	},
	lavaburst = {
		ms = 230,
		{ file = GOLD_COMET, w = 27, h = 15, x = -9, r = 1, g = 0.35, b = 0.15 },
		{ file = FLAME_BOOK, w = 17, side = 4, r = 1, g = 0.55, b = 0.2 },
		{ file = LAVA_LUMP, w = 14 },
	},
	incinerate = {
		ms = 230,
		{ file = GOLD_COMET, w = 21, h = 9, x = -9, r = 1, g = 0.4, b = 0.15 },
		{ file = CLOUD_BOOK, w = 13, x = -4, side = 8, r = 0.9, g = 0.35, b = 0.08 },
		{ file = FLAME_BOOK, w = 18, side = 4 },
	},
	-- Frost.
	frostbolt = {
		ms = 220,
		{ file = BLUE_COMET, w = 24, h = 12, x = -8 },
		{ file = BLUE_GLOW, w = 12 },
		{ file = SNOWFLAKE, w = 9, spin = 180, r = 0.75, g = 0.92, b = 1 },
	},
	frostblast = {
		ms = 200,
		{ file = BLUE_COMET, w = 16, h = 8, x = -5 },
		{ file = BLUE_GLOW, w = 8 },
		{ file = SNOWFLAKE, w = 6, spin = 180, r = 0.75, g = 0.92, b = 1 },
	},
	icelance = {
		ms = 180,
		{ file = BLUE_COMET, w = 24, h = 7, x = -8 },
		{ file = BLUE_GLOW, w = 8, x = -3 },
		{ file = ICE, mix = true, w = 11, h = 1.8, x = -5, r = 0.85, g = 1, b = 1 },
	},
	frostfire = {
		ms = 230,
		{ file = BLUE_COMET, w = 25, h = 13, x = -8 },
		{ file = CLOUD_BOOK, w = 13, x = -3, side = 8, r = 0.4, g = 0.75, b = 1 },
		{ file = LAVA_LUMP, w = 12 },
	},
	-- Arcane.
	arcane = {
		ms = 230,
		{ file = PURPLE_COMET, w = 22, h = 11, x = -8 },
		{ file = PURPLE_GLOW, w = 14 },
		{ file = STAR, w = 11, spin = 180 },
	},
	arcanewrath = {
		ms = 240,
		{ file = PURPLE_COMET, w = 31, h = 17, x = -10 },
		{ file = PURPLE_GLOW, w = 21 },
		{ file = STAR, w = 16, spin = 180 },
	},
	barrage = {
		ms = 220,
		{ file = PURPLE_COMET, w = 27, h = 9, x = -10, r = 0.75, g = 0.8, b = 1 },
		{ file = BLUE_GLOW, w = 13 },
		{ file = STAR, w = 9, r = 0.8, g = 0.9, b = 1, spin = 90 },
	},
	-- Holy.
	hammer = {
		ms = 250,
		{ file = GOLD_COMET, w = 24, h = 13, x = -14, a = 0.8 },
		{ file = HAMMER, w = 15, crop = 0.09, spin = 540 },
	},
	holywrath = {
		ms = 250,
		{ file = ZAP, w = 22, h = 11, x = -13 },
		{ file = BLUE_BALL, w = 17, a = 0.45, spin = 120 },
		{ file = HAMMER, w = 15, crop = 0.09, spin = 540 },
	},
	mending = {
		ms = 230,
		{ file = GOLD_COMET, w = 22, h = 10, x = -8 },
		{ file = GOLD_STAR, w = 13, spin = 120 },
	},
	-- Shadow.
	shadowbolt = {
		ms = 230,
		{ file = PURPLE_COMET, w = 24, h = 13, x = -8, r = 0.65, g = 0.5, b = 1 },
		{ file = PURPLE_GLOW, w = 15 },
		{ file = SHADOW_BALL, w = 13, spin = 180 },
	},
	-- The schools'.
	dart = {
		ms = 180,
		{ file = STREAK, w = 17, h = 3.5, x = -8, r = 0.85, g = 0.9, b = 1, a = 0.8 },
		{ file = FLARE, w = 7, r = 0.85, g = 0.9, b = 1 },
	},
	naturebolt = {
		ms = 200,
		{ file = GREEN_ZAP, w = 15, h = 5, x = -7 },
		{ file = GREEN_GLOW, w = 10 },
	},
	firebolt = {
		ms = 200,
		{ file = GOLD_COMET, w = 18, h = 9, x = -6, r = 1, g = 0.5, b = 0.25 },
		{ file = LAVA_LUMP, w = 8 },
	},
	holybolt = {
		ms = 200,
		{ file = GOLD_COMET, w = 18, h = 8, x = -6 },
		{ file = GOLD_STAR, w = 9, spin = 90 },
	},
	darkbolt = {
		ms = 200,
		{ file = PURPLE_COMET, w = 18, h = 9, x = -6, r = 0.65, g = 0.5, b = 1 },
		{ file = SHADOW_BALL, w = 9, spin = 180 },
	},
	arcanebolt = {
		ms = 200,
		{ file = PURPLE_COMET, w = 17, h = 8, x = -6 },
		{ file = STAR, w = 8, spin = 180 },
	},
}
Bolts.LOOKS = LOOKS

local canvas
local tex = {}
local made, liveN = 0, 0
local nextSlot = 1
-- Per pool slot: the start (false until the first render after its hit),
-- the source and target in arena units, and whether it is live.
local startAt, fromX, fromY, toX, toY, live = {}, {}, {}, {}, {}, {}

-- The pending sources by target id, what flies from each (a tracer's
-- colour or a missile's look), and the list of ids noted.
local pendX, pendY, pendHow = {}, {}, {}
local pendList, pendN = {}, 0
-- The target id of the last shot or arc, while its missile waits for its
-- hit (nil: none does), and the last render's scale, the tokens'.
local waiting, drawnScale
-- The missiles with no hit whose enemy was not drawn yet: their enemy, look
-- and source.
local lateId, lateHow, lateX, lateY, lateN = {}, {}, {}, {}, 0

-- The missiles: LAYERS textures per slot, and per slot its look (nil:
-- free), its start (false until the first render after its hit), its way
-- in simulation units, and the cosine and sine of its heading.
local mTex, mLook, mStart = {}, {}, {}
local mFromX, mFromY, mToX, mToY, mCos, mSin = {}, {}, {}, {}, {}, {}
local flying = 0
local nextMissile = 1
-- Whether the client shows missiles.
local missiles = false

-- The area around the tower whose hits are coming: its missile (nil:
-- none), its source, its centre, its radius squared (false: the whole
-- field), and the enemies it has already hit.
local areaLook, areaBy, areaX, areaY, areaReach
local areaHit = {}

local function clearArea()
	if areaLook then
		areaLook = nil
		for id in pairs(areaHit) do
			areaHit[id] = nil
		end
	end
end

local function clearPending()
	for i = 1, pendN do
		local id = pendList[i]
		pendX[id], pendY[id], pendHow[id] = nil, nil, nil
		pendList[i] = nil
	end
	pendN = 0
	waiting = nil
	lateN = 0
end

local function note(id, x, y, how)
	if pendX[id] == nil then
		pendN = pendN + 1
		pendList[pendN] = id
	end
	pendX[id], pendY[id], pendHow[id] = x, y, how
end

local function worldNow()
	local Driver = ns.Driver
	return Driver and Driver.getWorld()
end

-- The look of ability id's own missile in the run under way, false when it
-- sends none, or nil when it has no entry.
local function missileOf(id)
	if not missiles then
		return nil
	end
	local world = worldNow()
	local own = world and ns.Content.missileOf[world.header.class]
	local name = own and own[id]
	return name and LOOKS[name]
end

-- What ability id's shot or arc sends in the run under way: a missile's
-- look, the tracer's colour col, or nil or false for nothing.
local function sent(id, col)
	local own = missileOf(id)
	if own ~= nil then
		return own
	end
	local Sim, world = ns.Sim, worldNow()
	local spec = Sim and world and world.spec
	local index = spec and spec.abilityIndex and spec.abilityIndex[id]
	if not index then
		return col
	end
	local as = spec.abilities[index]
	local hasBit, Defs = Sim.Int.hasBit, Sim.Defs
	if hasBit(as.tags, Defs.TAG_MELEE) then
		return nil
	end
	if not missiles then
		return col
	end
	if as.act == Defs.ACT_DROP or hasBit(as.tags, Defs.TAG_PET) and as.range <= PET_CONTACT then
		return nil
	end
	return LOOKS[ns.Content.missileSchool[as.school]] or col
end

-- Whether the run is held or over: the driver then stops drawing, and what
-- is in flight would hang on the board.
local function stopped()
	local Driver, world = ns.Driver, worldNow()
	return Driver and Driver.isPaused and Driver.isPaused() or world and world.status ~= "running"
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

local function land(i)
	mLook[i] = nil
	flying = flying - 1
	for k = 1, LAYERS do
		mTex[i][k]:Hide()
	end
end

-- Sends a missile of look l from x0, y0 to x1, y1, in simulation units. In
-- a full pool it takes the oldest one's place.
local function launch(l, x0, y0, x1, y1)
	local i = nextMissile
	nextMissile = i % MISSILES + 1
	local row = mTex[i]
	if not row then
		row = {}
		for k = 1, LAYERS do
			-- Over the sparks and the deaths, under the impacts, whose
			-- lowest OVERLAY sublevel is -5 (UI/Impacts.lua).
			local t = canvas:CreateTexture(nil, "OVERLAY", nil, k - LAYERS - 6)
			t:SetSnapToPixelGrid(false)
			t:SetTexelSnappingBias(0)
			t:Hide()
			row[k] = t
		end
		mTex[i] = row
	elseif mLook[i] then
		land(i)
	end
	flying = flying + 1
	local dx, dy = x1 - x0, y1 - y0
	local far = sqrt(dx * dx + dy * dy)
	local c, s = far > 0 and dx / far or 1, far > 0 and dy / far or 0
	local lead = min(LEAD * UNIT, far / 3)
	mLook[i], mStart[i] = l, false
	mFromX[i], mFromY[i], mToX[i], mToY[i] = x0 + c * lead, y0 + s * lead, x1, y1
	mCos[i], mSin[i] = c, s
	for k = 1, #l do
		local layer, t = l[k], row[k]
		t:SetTexture(layer.file, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		t:SetBlendMode(layer.mix and "BLEND" or "ADD")
		t:SetVertexColor(layer.r or 1, layer.g or 1, layer.b or 1, 1)
		-- After the colour, whose alpha is the texture's own.
		t:SetAlpha(layer.a or 1)
		t.kkStep = nil
	end
end

-- Sends l from x0, y0 to where enemy id was last drawn; false if it was not.
local function sendTo(id, l, x0, y0)
	local x, y = ns.Board.tokenAt(id)
	if not x then
		return false
	end
	launch(l, x0, y0, x / drawnScale, y / drawnScale)
	return true
end

-- Sends the missile that still waits for its hit. The simulation lands a
-- shot's or an arc's own hit before anything else fires, so by the next
-- shot, arc or area, the step's end or the render, it is known to have none.
-- An enemy that dies before the render is not drawn by it, so the missile
-- leaves at once; one that came since the last render is drawn by the next
-- alone, so its missile leaves there (sendLate).
local function settle()
	local id = waiting
	if not id then
		return
	end
	waiting = nil
	local l, x0, y0 = pendHow[id], pendX[id], pendY[id]
	pendX[id], pendY[id], pendHow[id] = false, false, false
	if not sendTo(id, l, x0, y0) then
		lateN = lateN + 1
		lateId[lateN], lateHow[lateN], lateX[lateN], lateY[lateN] = id, l, x0, y0
	end
end

local function sendLate()
	for i = 1, lateN do
		sendTo(lateId[i], lateHow[i], lateX[i], lateY[i])
	end
	lateN = 0
end

-- Turns the picture of t, w by h, to fly along c, s (a heading's cosine
-- and sine) in a box bw by bh: its left edge leads. What the turn brings in
-- from outside the picture is empty (the texture's wrap mode). part is the
-- share of the picture the box shows.
local function turnTo(t, w, h, c, s, bw, bh, part)
	bw, bh = bw * part / 2, bh * part / 2
	local uc, us, vs, vc = c * bw / w, s * bh / w, s * bw / h, c * bh / h
	t:SetTexCoord(0.5 + uc - us, 0.5 + vs + vc, 0.5 + uc + us, 0.5 + vs - vc, 0.5 - uc - us, 0.5 - vs + vc, 0.5 - uc + us,
		0.5 - vs - vc)
end

-- Sizes the pictures of missile i for px to an arena unit, each in a box
-- that holds it on its heading, or at any turn if it spins.
local function size(i, l, px)
	local c, s = mCos[i], mSin[i]
	for k = 1, #l do
		local layer, t = l[k], mTex[i][k]
		local w = layer.w * px
		local h = (layer.h or layer.w) * px
		if layer.side or layer.crop then
			t:SetSize(w, h)
		elseif layer.spin then
			local across = sqrt(w * w + h * h)
			t:SetSize(across, across)
		else
			local bw, bh = w * abs(c) + h * abs(s), w * abs(s) + h * abs(c)
			t:SetSize(bw, bh)
			turnTo(t, w, h, c, s, bw, bh, 1)
		end
	end
end

-- Steps layer l of a missile on heading c, s that is p of its way through
-- (0 to 1): its sheet's frame or its turn.
local function animate(t, l, p, c, s)
	local side = l.side
	if side then
		local frame = floor(p * side * side)
		if t.kkStep ~= frame then
			t.kkStep = frame
			local col, row = frame % side, floor(frame / side)
			t:SetTexCoord(col / side, (col + 1) / side, row / side, (row + 1) / side)
		end
	elseif l.crop then
		local quarter = floor(p * l.spin / 90) % 4
		if t.kkStep ~= quarter then
			t.kkStep = quarter
			local a = rad(90 * quarter)
			turnTo(t, 1, 1, cos(a), sin(a), 1, 1, 1 - 2 * l.crop)
		end
	elseif l.spin then
		local a = rad(p * l.spin)
		local ca, sa = cos(a), sin(a)
		local w, h = l.w, l.h or l.w
		local across = sqrt(w * w + h * h)
		turnTo(t, w, h, c * ca - s * sa, s * ca + c * sa, across, across, 1)
	end
end

-- Draws the missiles in flight, px to an arena unit.
local function fly(px, now)
	for i = 1, MISSILES do
		local l = mLook[i]
		if l then
			local start, row = mStart[i], mTex[i]
			local first = not start
			if first then
				start = now
				mStart[i] = now
				size(i, l, px)
			end
			local p = (now - start) * 1000 / l.ms
			if p >= 1 then
				land(i)
			else
				local c, s = mCos[i], mSin[i]
				local x = (mFromX[i] + (mToX[i] - mFromX[i]) * p) / UNIT * px
				local y = (mFromY[i] + (mToY[i] - mFromY[i]) * p) / UNIT * px
				for k = 1, #l do
					local layer, t = l[k], row[k]
					local ahead = (layer.x or 0) * px
					animate(t, layer, p, c, s)
					t:SetPoint("CENTER", canvas, "CENTER", x + c * ahead, y + s * ahead)
					if first then
						t:Show()
					end
				end
			end
		end
	end
end

function Bolts.create(c)
	canvas = c
	missiles = ns.Client ~= nil and ns.Client.key == "forever"
end

function Bolts.reset()
	for i = 1, made do
		live[i] = false
		tex[i]:Hide()
	end
	liveN = 0
	nextSlot = 1
	for i = 1, MISSILES do
		if mLook[i] then
			land(i)
		end
	end
	nextMissile = 1
	clearPending()
	clearArea()
end

-- An area's hits all come in its own step. A burn's tick in the next one
-- comes from the tower too, and would pass for one more.
function Bolts.newStep()
	settle()
	clearArea()
end

-- shot: a is the source id, b the target id (0: none), x and y where the
-- source is drawn, v the ability id (0: an enemy's attack). arc: a and
-- b are the ids it jumps from and to, x and y the position it jumps from,
-- v the ability id. area: a is the source id, b the ability id, x and y its
-- centre, v its radius (0: the whole field). hit: a is the source id, b the
-- target id, x and y where its token is drawn, simX and simY where the
-- simulation has it, which the board may draw farther out.
function Bolts.onEvent(kind, a, b, x, y, v, simX, simY)
	if kind == "hit" then
		if not (b and x and y) then
			return
		end
		local x0, how = pendX[b], pendHow[b]
		if x0 then
			if how.ms then
				launch(how, x0, pendY[b], x, y)
			else
				spawn(x0, pendY[b], x, y, how)
			end
			-- Only the first hit after the note: a burn's tick is no bolt.
			pendX[b], pendY[b], pendHow[b] = false, false, false
			if waiting == b then
				waiting = nil
			end
		-- An area's hits follow it before any shot, and its step's burns come
		-- before it.
		elseif areaLook and a == areaBy and a ~= b and not areaHit[b] then
			local dx, dy = simX - areaX, simY - areaY
			if not areaReach or dx * dx + dy * dy <= areaReach then
				areaHit[b] = true
				launch(areaLook, areaX, areaY, x, y)
			end
		end
	elseif kind == "shot" or kind == "arc" then
		settle()
		clearArea()
		if b and b > 0 and x and y then
			local how = SHOT
			if kind == "arc" then
				how = ARC
			elseif v == 0 then
				how = ENEMY
			end
			if how and v and v > 0 then
				how = sent(v, how)
			end
			if how then
				note(b, x, y, how)
				-- A tracer (a colour, with no ms) flies on a hit alone.
				waiting = how.ms and b or nil
			elseif pendX[b] then
				-- No tracer: a note left on this target is not this hit's.
				pendX[b], pendY[b], pendHow[b] = false, false, false
			end
		end
	elseif kind == "area" then
		settle()
		clearArea()
		local l = b and b > 0 and x and y and missileOf(b)
		if l then
			local world = worldNow()
			local ent, tower = world.ent, world.towerSlot
			local tx, ty = ent.x[tower], ent.y[tower]
			if a ~= ent.id[tower] then
				launch(l, tx, ty, x, y)
			elseif x == tx and y == ty then
				areaLook, areaBy, areaX, areaY = l, a, x, y
				areaReach = v and v > 0 and v * v or false
			end
		end
	end
end

-- Whether the tower's side sends missiles in place of the tracer.
function Bolts.missiles()
	return missiles
end

-- The numbers of tracers and of missiles in flight, for the tests.
function Bolts.live()
	return liveN
end

function Bolts.flying()
	return flying
end

function Bolts.render(scale, now)
	drawnScale = scale
	settle()
	sendLate()
	if pendN > 0 then
		clearPending()
	end
	clearArea()
	if (flying > 0 or liveN > 0) and stopped() then
		Bolts.reset()
	end
	if flying > 0 then
		fly(UNIT * scale, now)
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
