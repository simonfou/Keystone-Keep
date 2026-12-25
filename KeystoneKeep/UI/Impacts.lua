local addonName, ns = ...

-- Impacts: what an ability's hit looks like on the enemy it lands on, as
-- flat animated pictures from the client's own spell art (LOOKS), on
-- Forever only: the textures were checked on that client's build alone,
-- as the hero's spell visual kits were (UI/Skin.lua). Another client
-- draws none and keeps the board's sparks. They play no sound, so the
-- spell-sound mute has nothing to leave out here.
--
-- Which look an ability takes is Content.impactOf's, impactMelee's and
-- impactSchool's to say (Content/SpellKits.lua). A buff, a drop, a ward,
-- a summon and an enemy's attack have none. A look on the target follows
-- the enemy as the board draws it and stays where it died; a look on the
-- ground (ground) lies where the ability's area is centred, sized by the
-- area's width.
--
-- A hit event names no ability. The shot or arc pushed right before it
-- does, by its target, and an area event names the hits that follow it, up
-- to the next shot or arc or the step's end, one per enemy that stands
-- inside its radius; any other hit (a burn's tick, the tower's own cost)
-- draws nothing. A shot whose ability deals no damage pushes no hit: its
-- look lands on the target at the next render.
--
-- SLOTS impacts show at once. When all are taken, a new one replaces the
-- commonest (rankOf, then the oldest) if its own ability is rarer, or as
-- rare and from a later render: an area that hits a crowd keeps the first
-- enemies it hit. The same look on the same enemy starts over in its own
-- slot. One impact stands for all the enemies an area hits within NEAR of
-- each other: added up, their lights would be a white blot.
--
-- A look is up to LAYERS pictures. Frames are texture coordinates stepped
-- at each render, and a turn is texture coordinates too: both clients have
-- them, they follow the board's clock, and they allocate nothing.
-- A pause, a run that is over, a reset and a new world hide every impact.
-- The pictures sit on the canvas over the sparks and the death discs, so
-- that a killing blow shows too, and under the health bars, the tower's
-- counters and the ability rows. A look centred on the tower (under) sits
-- on the board's low frame instead, over the enemies and under the
-- tower's model.

local Impacts = {}
ns.Impacts = Impacts

local UNIT = 256
local SLOTS, LAYERS = 6, 4
-- A look's unit is its target's drawn width, within these two at the
-- default board (px, grown with it), so an impact on a boss does not
-- cover the board; a ground look's is its area's width, at least GROUND_PX.
local TARGET_MIN_PX, TARGET_MAX_PX = 20, 44
local GROUND_PX = 28
-- Half a token's width at the default board, in 1/256 units.
local NEAR = 7 * UNIT

-- The least rank, in ticks, of an ability something else than its cooldown
-- paces: over every base attack's cooldown (at most 50).
local UNTIMED = 60

local cos, sin, floor, max, min, rad = math.cos, math.sin, math.floor, math.max, math.min, math.rad

-- The client's textures, by FileDataID; the comment is the file's name
-- under Spells\. Those on black (no alpha) only draw with ADD.
local SLASH = 241079 -- t_vfx_slash2, on black
local BLOOD = 165732 -- bloodred_alphasplat01
local SPLAT = 615219 -- bloodsplat_red
local FLASH = 166974 -- starflash_grey
local RING = 167208 -- whiteringthin128, on black
local FINE_RING = 167074 -- t_vfx_ring_ff, on black
local GLOW = 166283 -- greyglowball64, on black
local FIRE_BOOK = 1624470 -- flipbook_fire_style_a, 4 by 4
local FIRE_RING = 8533106 -- moltenblast_impact_chest, on black
local LAVA = 166445 -- lavaground
local COLUMN = 166722 -- ribbonblur1d, lying: its foot at the left
local FLAME_JET = 166715 -- ribbonblur1bea, on black
local FLAME_BOOK = 4620760 -- flamelicksmall, 4 by 4
local SHADOW_BOOK = 166183 -- flamelick_purple, 4 by 4
local SHADOW_RING = 166825 -- shadowring, on black
local SMOKE_BOOK = 1929238 -- toonsmoke16_2, 8 by 8
local CYAN_STAR = 165860 -- cyanstarflash, on black
local SNOWFLAKE = 166915 -- snowflake3
local MIST = 7974019 -- iceprison_base, on black
local SHOCKWAVE = 166848 -- shockwave10, on black
local SPIKES = 166855 -- shockwave10d, on black
local RUNE = 165634 -- aurarune7
local STAR = 166963 -- star5a, on black
local GOLD_STAR = 166976 -- starflashyellow, on black
local GREEN_STAR = 166975 -- starflashgrnyellow, on black
local GREEN_GLOW = 1089748 -- green_glow3, on black
local BLUE_GLOW = 999633 -- blue_glow2
local BOLTS = 608874 -- lightning_burst_quad, 2 by 2, on black
local BEAM = 241050 -- t_vfx_beam_up2, on black, fading out at its top only

-- A layer:
--   file          the texture; mix draws it with BLEND rather than ADD
--   ms            its time, from the impact's start
--   w, h, w2, h2  its sides at its start and at its end, in the look's
--                 unit (h is w, w2 is w and h2 is h unless given)
--   x, y          its offset from the target's centre, in the same unit;
--                 foot: y is its bottom edge's, not its centre's
--   r, g, b, a    its colour and its strongest alpha
--   hold          the share of its time before it fades (0 unless given)
--   side, frames  the sheet's frames a side and how many it plays, from
--                 `from`; passes plays them that many times over
--   mirror        the file doubled down its height, mirrored: a beam that
--                 fades out at both its ends
--   turn, spin    degrees it is turned at its start, and turns by its end;
--                 tilt adds the impact's own turn, so blows differ
local LOOKS = {
	-- Physical.
	slash = {
		{ file = SLASH, ms = 230, w = 2.2, w2 = 2.7, r = 1, g = 0.96, b = 0.88, hold = 0.35, turn = 10, spin = 55, tilt = true },
		{ file = BLOOD, ms = 330, w = 0.7, w2 = 1.5, mix = true, a = 0.9, hold = 0.3, tilt = true },
	},
	heavy = {
		{ file = SLASH, ms = 300, w = 2.7, w2 = 3.4, r = 1, g = 0.72, b = 0.6, hold = 0.35, turn = 10, spin = 75, tilt = true },
		{ file = RING, ms = 320, w = 0.6, w2 = 2.9, r = 0.85, g = 0.22, b = 0.3 },
		{ file = BLOOD, ms = 420, w = 0.9, w2 = 2.1, mix = true, hold = 0.35, tilt = true },
	},
	claw = {
		{ file = SLASH, ms = 260, w = 2, w2 = 2.4, x = -0.3, y = 0.3, r = 1, g = 0.75, b = 0.65, hold = 0.4, turn = 40, spin = 30 },
		{ file = SLASH, ms = 300, w = 2.2, w2 = 2.6, r = 1, g = 0.75, b = 0.65, hold = 0.4, turn = 40, spin = 30 },
		{ file = SLASH, ms = 340, w = 2, w2 = 2.4, x = 0.3, y = -0.3, r = 1, g = 0.75, b = 0.65, hold = 0.4, turn = 40, spin = 30 },
	},
	bleed = {
		{ file = SPLAT, ms = 520, w = 0.8, w2 = 2.1, mix = true, hold = 0.35, tilt = true },
		{ file = BLOOD, ms = 420, w = 1, w2 = 2.6, mix = true, hold = 0.3, tilt = true },
		{ file = SLASH, ms = 220, w = 2.2, w2 = 2.6, r = 1, g = 0.3, b = 0.25, hold = 0.3, turn = 10, spin = 50, tilt = true },
	},
	bash = {
		{ file = FLASH, ms = 240, w = 1.4, w2 = 2.6, r = 1, g = 0.92, b = 0.65, hold = 0.2, tilt = true },
		{ file = RING, ms = 320, w = 0.6, w2 = 2.5, r = 1, g = 0.85, b = 0.55, a = 0.9 },
	},
	shot = {
		{ file = FLASH, ms = 220, w = 1.2, w2 = 2.2, r = 1, g = 0.88, b = 0.55, hold = 0.2, tilt = true },
	},
	-- Nature.
	nature = {
		{ file = SMOKE_BOOK, ms = 520, w = 1.7, w2 = 2.3, side = 8, frames = 32, mix = true, r = 0.45, g = 0.85, b = 0.3, a = 0.7, hold = 0.3 },
		{ file = GREEN_STAR, ms = 300, w = 1.4, w2 = 2.6, r = 0.6, hold = 0.2, tilt = true },
	},
	poison = {
		{ file = SMOKE_BOOK, ms = 560, w = 1.5, w2 = 2.1, side = 8, frames = 32, mix = true, r = 0.4, g = 0.9, b = 0.2, a = 0.8, hold = 0.35 },
		{ file = GREEN_GLOW, ms = 420, w = 1.6, w2 = 2.3 },
	},
	lightning = {
		{ file = BOLTS, ms = 360, w = 2.6, w2 = 3, side = 2, frames = 4, passes = 2, hold = 0.55 },
		{ file = BLUE_GLOW, ms = 320, w = 1.7, w2 = 2.6, hold = 0.2 },
		{ file = CYAN_STAR, ms = 200, w = 1.6, w2 = 2.4, hold = 0.2, tilt = true },
	},
	-- Fire.
	fire = {
		{ file = FIRE_BOOK, ms = 440, w = 2.3, w2 = 2.6, side = 4, frames = 15, r = 1, g = 0.5, b = 0.12, hold = 0.6 },
		{ file = GLOW, ms = 320, w = 1.4, w2 = 2.6, r = 1, g = 0.45, b = 0.1, a = 0.8 },
	},
	fireburst = {
		{ file = FIRE_BOOK, ms = 520, w = 2.9, w2 = 3.3, side = 4, frames = 15, r = 1, g = 0.55, b = 0.15, hold = 0.6 },
		{ file = FIRE_RING, ms = 460, w = 0.9, w2 = 3.6, r = 1, g = 0.5, b = 0.1, hold = 0.2, spin = 25 },
		{ file = GLOW, ms = 300, w = 1.8, w2 = 3.2, r = 1, g = 0.6, b = 0.2 },
	},
	-- Frost.
	frost = {
		{ file = CYAN_STAR, ms = 280, w = 1.5, w2 = 2.7, hold = 0.2, tilt = true },
		{ file = SNOWFLAKE, ms = 520, w = 0.9, w2 = 1.9, r = 0.62, g = 0.88, b = 1, a = 0.9, hold = 0.3, spin = 60 },
		{ file = MIST, ms = 480, w = 1.5, w2 = 2.6, r = 0.3, g = 0.6, b = 1, a = 0.6 },
	},
	-- Holy.
	holy = {
		{ file = GOLD_STAR, ms = 340, w = 1.4, w2 = 2.8, hold = 0.25, tilt = true },
		{ file = GLOW, ms = 420, w = 1.3, w2 = 2.2, r = 1, g = 0.8, b = 0.3, a = 0.7 },
	},
	holylow = {
		{ file = GOLD_STAR, ms = 260, w = 1, w2 = 1.8, a = 0.85, hold = 0.2, tilt = true },
	},
	holystrike = {
		{ file = SLASH, ms = 260, w = 2.3, w2 = 2.8, r = 1, g = 0.82, b = 0.3, hold = 0.35, turn = 10, spin = 55, tilt = true },
		{ file = GOLD_STAR, ms = 260, w = 0.9, w2 = 1.9, hold = 0.2, tilt = true },
	},
	smite = {
		{ file = BEAM, mirror = true, ms = 480, w = 2, h = 5.2, w2 = 1, y = -0.7, foot = true, r = 1, g = 0.8, b = 0.3, hold = 0.35 },
		{ file = GOLD_STAR, ms = 400, w = 1.5, w2 = 3, hold = 0.3, tilt = true },
		{ file = FINE_RING, ms = 440, w = 0.8, h = 0.35, w2 = 3, h2 = 1.3, y = -0.4, r = 1, g = 0.85, b = 0.4 },
	},
	-- Shadow.
	shadow = {
		{ file = SHADOW_BOOK, ms = 540, w = 3.4, w2 = 3.8, y = 0.45, side = 4, frames = 16, r = 0.6, g = 0.5, b = 1, hold = 0.5 },
		{ file = SHADOW_RING, ms = 420, w = 0.8, w2 = 2.8, r = 0.6, g = 0.25, b = 1, a = 0.9, hold = 0.2 },
		{ file = SMOKE_BOOK, ms = 480, w = 1.5, w2 = 2.2, side = 8, frames = 32, mix = true, r = 0.3, g = 0.08, b = 0.45, a = 0.75, hold = 0.3 },
	},
	-- Arcane.
	arcane = {
		{ file = RUNE, ms = 460, w = 1, w2 = 2.2, a = 0.9, hold = 0.3, spin = 70 },
		{ file = SPIKES, ms = 360, w = 0.9, w2 = 2.7, r = 0.6, g = 0.35, b = 1 },
		{ file = STAR, ms = 260, w = 1.3, w2 = 2, r = 0.8, g = 0.6, b = 1, hold = 0.2, tilt = true },
	},
	star = {
		{ file = BEAM, mirror = true, ms = 420, w = 1.3, h = 4.6, w2 = 0.6, y = -0.5, foot = true, r = 0.7, g = 0.65, b = 1, hold = 0.35 },
		{ file = CYAN_STAR, ms = 380, w = 1.4, w2 = 2.9, r = 0.95, g = 0.85, b = 1, hold = 0.3, tilt = true },
		{ file = SPIKES, ms = 360, w = 0.8, w2 = 2.4, r = 0.45, g = 0.4, b = 1 },
	},
	moonbeam = {
		{ file = BEAM, mirror = true, ms = 760, w = 2.4, h = 6.8, w2 = 1.4, y = -0.8, foot = true, r = 0.72, g = 0.85, b = 1, hold = 0.5 },
		{ file = FINE_RING, ms = 620, w = 0.9, h = 0.4, w2 = 3.6, h2 = 1.6, y = -0.45, r = 0.6, g = 0.8, b = 1, hold = 0.2 },
		{ file = CYAN_STAR, ms = 460, w = 1.4, w2 = 2.8, r = 0.85, g = 0.9, b = 1, hold = 0.3, tilt = true },
	},
	sunbeam = {
		{ file = BEAM, mirror = true, ms = 700, w = 2.8, h = 6.8, w2 = 1.6, y = -0.8, foot = true, r = 1, g = 0.74, b = 0.24, hold = 0.45 },
		{ file = FINE_RING, ms = 560, w = 0.9, h = 0.4, w2 = 3.4, h2 = 1.5, y = -0.45, r = 1, g = 0.7, b = 0.25, hold = 0.2 },
		{ file = GOLD_STAR, ms = 440, w = 1.4, w2 = 2.8, hold = 0.3, tilt = true },
	},
	-- On the ground: the unit is the area's width.
	-- After the model both spells play on the ground, flamestrike_impact_base:
	-- a column of fire with ragged tips over cracked lava that outlasts it.
	-- The column's file ends in a bright straight edge at its foot, which
	-- the cloud, drawn over it and lasting longer, hides until it thins. The
	-- cloud skips the sheet's first four frames, too thin to hide it, and
	-- its last ones, which drift off to a side.
	blast = {
		ground = true,
		{ file = LAVA, ms = 2100, w = 2.1, hold = 0.5 },
		{ file = COLUMN, ms = 1060, w = 0.49, h = 0.7, w2 = 0.98, h2 = 2.8, y = -0.28, foot = true, r = 0.9, g = 0.55, b = 0.25,
			hold = 0.4, turn = 90 },
		{ file = SMOKE_BOOK, ms = 1400, w = 1.68, h = 1.19, w2 = 2.24, h2 = 1.68, y = -0.17, side = 8, frames = 20, from = 4, mix = true,
			r = 1, g = 0.42, b = 0.05, hold = 0.65 },
		{ file = FLAME_JET, ms = 1260, w = 0.84, h = 0.77, w2 = 1.68, h2 = 2.24, y = -0.7, foot = true, r = 1, g = 0.6, b = 0.25,
			hold = 0.45 },
	},
	flames = {
		ground = true,
		{ file = FLAME_BOOK, ms = 900, w = 1.1, x = -0.32, y = 0.1, side = 4, frames = 16, hold = 0.6 },
		{ file = FLAME_BOOK, ms = 900, w = 1.1, x = 0.32, y = 0.1, side = 4, frames = 16, from = 7, hold = 0.6 },
		{ file = FIRE_RING, ms = 600, w = 0.5, w2 = 1.5, r = 1, g = 0.45, b = 0.1, hold = 0.2, spin = 30 },
	},
	icetrap = {
		ground = true,
		{ file = MIST, ms = 900, w = 0.8, w2 = 1.6, r = 0.35, g = 0.65, b = 1, hold = 0.4 },
		{ file = SNOWFLAKE, ms = 900, w = 0.5, w2 = 1.1, r = 0.65, g = 0.9, b = 1, hold = 0.5, spin = 45 },
		{ file = SHOCKWAVE, ms = 460, w = 0.4, w2 = 1.6, r = 0.45, g = 0.8, b = 1 },
	},
	frostnova = {
		ground = true, under = true,
		{ file = SHOCKWAVE, ms = 560, w = 0.25, w2 = 1.1, r = 0.45, g = 0.8, b = 1, hold = 0.35 },
		{ file = MIST, ms = 640, w = 0.5, w2 = 1.05, r = 0.3, g = 0.6, b = 1, a = 0.8, hold = 0.2 },
		{ file = SNOWFLAKE, ms = 640, w = 0.25, w2 = 0.6, r = 0.65, g = 0.9, b = 1, hold = 0.4, spin = 60 },
	},
}
-- blast without its ground: the board draws that one itself for as long as
-- it burns (Impacts.cracks), and twice over it would be twice as bright.
LOOKS.pillar = { ground = true, LOOKS.blast[2], LOOKS.blast[3], LOOKS.blast[4] }
Impacts.LOOKS = LOOKS

-- The turns blows take in turn (tilt), in degrees.
local TILTS = { 0, 135, 250, 45, 200, 310, 90 }

-- The two frames: the canvas (nil on a client that draws no impact) and
-- the low one.
local high, low
-- A slot's pictures on either frame, made at its first impact there:
-- LAYERS in a row; and the row it shows.
local highTex, lowTex, tex = {}, {}, {}
-- Per slot: its look (nil: free), its target's id (0: none), its place in
-- arena units, its unit in px at the default board (nil on the ground) or
-- its area's width in arena units, its ability's rank (rankOf), its start
-- (false until its first render), the render it came in, its turn and its
-- end in ms.
local look, target, atX, atY, unitPx, wide = {}, {}, {}, {}, {}, {}
local rarity, startAt, bornAt, tilt, lasts = {}, {}, {}, {}, {}
local liveN = 0
local renders, blows = 0, 0
local lastWorld, lastScale, lastGrow

-- The shots no hit has answered yet: ability by target id, and the ids.
local pend, pendList, pendN = {}, {}, 0
-- The area whose hits are coming: its ability's look (nil: none) and rank,
-- the id it comes from, its centre and squared radius (false: the whole
-- field), and the enemies it has already hit.
local areaLook, areaRank, areaBy, areaX, areaY, areaReach
local areaHit = {}

-- Each ability's look (false: none) and rank, for the compiled content and
-- class they were read from.
local looks, ranks = {}, {}
local readSpec, readClass

local function clearPending()
	for i = 1, pendN do
		pend[pendList[i]] = nil
		pendList[i] = nil
	end
	pendN = 0
end

local function clearArea()
	areaLook = nil
	for id in pairs(areaHit) do
		areaHit[id] = nil
	end
end

local function free(i)
	look[i] = nil
	liveN = liveN - 1
	for k = 1, LAYERS do
		local t = tex[i][k]
		if t.kkOn then
			t:Hide()
			t.kkOn = false
		end
	end
end

local function clear()
	for i = 1, SLOTS do
		if look[i] then
			free(i)
		end
	end
	clearPending()
	clearArea()
end

local function worldNow()
	local Driver = ns.Driver
	return lastWorld or Driver and Driver.getWorld()
end

-- How rare ability as is, for the pool and for the hero's gesture and cast
-- visual (UI/Skin.lua): an ultimate over all others, then by cooldown. The
-- cooldown does not tell how often a triggered ability comes, nor one that
-- spends points or waits for a buff (stealth, a form): the content gives
-- most of them 1.
local function rankOf(as)
	if ns.Sim.Int.hasBit(as.tags, ns.Sim.Defs.TAG_ULT) then
		return math.huge
	elseif as.passive == 1 or as.cost > 0 or as.needBuff > 0 then
		return max(as.cd, UNTIMED)
	end
	return as.cd
end
Impacts.rankOf = rankOf

-- What ability id shows: its look's name in LOOKS, or nil, and its rank.
local function read(spec, class, id)
	local Content, Sim = ns.Content, ns.Sim
	local index = spec.abilityIndex and spec.abilityIndex[id]
	local as = index and spec.abilities[index]
	if not as or not Content or not Content.impactSchool then
		return nil, 0
	end
	local Defs = Sim.Defs
	local act = as.act
	if act == Defs.ACT_BUFF or act == Defs.ACT_PLACE or act == Defs.ACT_SUMMON or act == Defs.ACT_DROP then
		return nil, 0
	end
	local own = Content.impactOf and Content.impactOf[class]
	local name = own and own[id]
	if name == nil and not Sim.Int.hasBit(as.tags, Defs.TAG_PET) then
		if Sim.Int.hasBit(as.tags, Defs.TAG_MELEE) then
			name = Content.impactMelee
		else
			name = Content.impactSchool[as.school]
		end
	end
	return name or nil, rankOf(as)
end

-- Ability id's look and rank in the run under way; false for none.
local function resolve(id)
	local world = worldNow()
	local spec = world and world.spec
	if not spec then
		return false, 0
	end
	local class = world.header and world.header.class
	if spec ~= readSpec or class ~= readClass then
		readSpec, readClass = spec, class
		for k in pairs(looks) do
			looks[k], ranks[k] = nil, nil
		end
	end
	local l = looks[id]
	if l == nil then
		local name, rank = read(spec, class, id)
		l = name and LOOKS[name] or false
		looks[id], ranks[id] = l, rank
	end
	return l, ranks[id]
end

-- The slot a new impact of that rank takes, or nil: the one that shows the
-- same look on the same enemy, a free one, or the commonest one's.
local function slotFor(l, id, rank)
	local pick
	for i = 1, SLOTS do
		if look[i] == nil then
			pick = pick or i
		elseif id ~= 0 and look[i] == l and target[i] == id then
			return i
		end
	end
	if pick then
		return pick
	end
	for i = 1, SLOTS do
		if not pick or rarity[i] < rarity[pick] or (rarity[i] == rarity[pick] and bornAt[i] < bornAt[pick]) then
			pick = i
		end
	end
	if rarity[pick] < rank or (rarity[pick] == rank and bornAt[pick] < renders) then
		return pick
	end
end

local function pictures(i, under)
	local rows = under and lowTex or highTex
	local row = rows[i]
	if not row then
		row = {}
		for k = 1, LAYERS do
			-- Under the OVERLAY sublevels, from -1 up, of UI/Bars.lua's
			-- bars and UI/Tower.lua's badge and rows.
			local t = (under and low or high):CreateTexture(nil, "OVERLAY", nil, k - LAYERS - 2)
			t:SetSnapToPixelGrid(false)
			t:SetTexelSnappingBias(0)
			t:Hide()
			t.kkOn = false
			row[k] = t
		end
		rows[i] = row
	end
	return row
end

-- Turns t's picture by degrees about its centre. What the turn brings in
-- from outside the picture is empty (the texture's wrap mode).
local function turnTo(t, degrees)
	local a = rad(degrees)
	local c, s = cos(a) / 2, sin(a) / 2
	t:SetTexCoord(0.5 - c + s, 0.5 - s - c, 0.5 - c - s, 0.5 - s + c, 0.5 + c + s, 0.5 + s - c, 0.5 + c - s, 0.5 + s + c)
end

-- Sets up layer l on t for an impact turned by own degrees: everything
-- but the place, the size, the alpha and what an animation steps.
local function dress(t, l, own)
	t:SetTexture(l.file, "CLAMPTOBLACKADDITIVE", l.mirror and "MIRROR" or "CLAMPTOBLACKADDITIVE")
	t:SetBlendMode(l.mix and "BLEND" or "ADD")
	t:SetVertexColor(l.r or 1, l.g or 1, l.b or 1, 1)
	t:ClearAllPoints()
	t.kkFrame, t.kkW, t.kkH, t.kkX, t.kkY = nil, nil, nil, nil, nil
	t.kkTurn = (l.turn or 0) + (l.tilt and own or 0)
	if not l.side then
		if t.kkTurn == 0 then
			t:SetTexCoord(0, 1, 0, l.mirror and 2 or 1)
		else
			turnTo(t, t.kkTurn)
		end
	end
end

-- Whether look l already came, since the last render, on another enemy
-- within NEAR of x, y.
local function crowded(l, id, x, y)
	for i = 1, SLOTS do
		if look[i] == l and bornAt[i] == renders and target[i] ~= id then
			local dx, dy = x - atX[i], y - atY[i]
			if dx * dx + dy * dy < NEAR * NEAR then
				return true
			end
		end
	end
	return false
end

-- Shows look l of that rank at x, y (arena units) on enemy id (0: on the
-- ground, width across in arena units).
local function spawn(l, rank, id, x, y, width)
	local px
	if not width and lastGrow then
		local tx, ty
		tx, ty, px = ns.Board.tokenAt(id)
		if tx then
			x, y = tx / lastScale, ty / lastScale
		end
		if crowded(l, id, x, y) then
			return
		end
	end
	local i = slotFor(l, id, rank)
	if not i then
		return
	end
	if look[i] then
		free(i)
	end
	liveN = liveN + 1
	local row = pictures(i, l.under)
	tex[i] = row
	blows = blows % #TILTS + 1
	look[i], target[i], atX[i], atY[i] = l, id, x, y
	rarity[i], startAt[i], bornAt[i], tilt[i] = rank, false, renders, TILTS[blows]
	wide[i], unitPx[i] = width, nil
	if not width then
		unitPx[i] = max(TARGET_MIN_PX, min(TARGET_MAX_PX, px and px / lastGrow or 0))
	end
	local last = 0
	for k = 1, LAYERS do
		local layer = l[k]
		if layer then
			dress(row[k], layer, tilt[i])
			last = max(last, layer.ms)
		end
	end
	lasts[i] = last
end

-- c is the board's canvas, b its frame and lowFrame the one that holds
-- the enemies, under the tower's model.
function Impacts.create(c, b, lowFrame)
	local Client = ns.Client
	high, low = Client and Client.key == "forever" and c or nil, lowFrame or c
end

function Impacts.reset()
	clear()
	renders, blows = 0, 0
	lastWorld, lastScale, lastGrow = nil, nil, nil
	readSpec, readClass = nil, nil
end

-- An area's hits all come in its own step. A burn's tick in the next one
-- comes from the tower too, and would pass for one more.
function Impacts.newStep()
	clearArea()
end

-- a is the source's id. shot and arc: b is the target id (0: none), v the
-- ability id (0: an enemy's attack). area: b is the ability id, x and y its
-- centre, v its radius in 1/256 units (0: the whole field). hit: b is the
-- target id, x and y where it stands, which the board may draw farther out.
function Impacts.onEvent(kind, a, b, x, y, v)
	if not high then
		return
	end
	if kind == "hit" then
		if not (b and x and y) or a == b or ns.Board.isTowerId(b) then
			return
		end
		local id = pend[b]
		if id then
			-- Only the first hit after the shot: a burn's tick is no impact.
			pend[b] = false
			local l, rank = resolve(id)
			if l then
				spawn(l, rank, b, x, y)
			end
		-- An area around a totem or a pet has the tower's hits. An enemy's
		-- blow on a pet can come with no shot before it, to end the area.
		elseif areaLook and not areaHit[b] and (a == areaBy or ns.Board.isTowerId(a)) then
			if areaReach then
				local dx, dy = x - areaX, y - areaY
				if dx * dx + dy * dy > areaReach then
					return
				end
			end
			areaHit[b] = true
			spawn(areaLook, areaRank, b, x, y)
		end
	elseif kind == "shot" or kind == "arc" then
		-- The simulation lands all of an area's hits before anything else
		-- fires, so the hit to come is not one of them, even if its own
		-- ability has no look (a pet's bite).
		clearArea()
		if b and b > 0 and v then
			local l = v > 0 and resolve(v)
			if l and not l.ground then
				if pend[b] == nil then
					pendN = pendN + 1
					pendList[pendN] = b
				end
				pend[b] = v
			elseif pend[b] then
				pend[b] = false
			end
		end
	elseif kind == "area" then
		clearArea()
		local l, rank
		if b and b > 0 then
			l, rank = resolve(b)
		end
		if l and l.ground then
			if x and y and v and v > 0 then
				spawn(l, rank, 0, x, y, 2 * v)
			end
		elseif l then
			areaLook, areaRank, areaBy, areaX, areaY = l, rank, a, x, y
			areaReach = v and v > 0 and x and y and v * v or false
		end
	end
end

-- blast's cracked ground as a layer, for a ground look of the board that
-- keeps burning (visual.cracks); nil on a client that draws no impact.
function Impacts.cracks()
	return high and LOOKS.blast[1]
end

-- The number of impacts showing, for the tests.
function Impacts.live()
	return liveN
end

-- Places layer l on t, p of its way through (0 to 1): the look's unit is
-- u px and its centre x, y px from the board's.
local function draw(t, l, p, u, x, y)
	-- Growth slows down toward its end.
	local e = p * (2 - p)
	local w1 = l.w
	local h1 = l.h or w1
	local w = u * (w1 + ((l.w2 or w1) - w1) * e)
	local h = u * (h1 + ((l.h2 or l.h or l.w2 or h1) - h1) * e)
	if t.kkW ~= w or t.kkH ~= h then
		t:SetSize(w, h)
		t.kkW, t.kkH = w, h
	end
	x, y = x + (l.x or 0) * u, y + (l.y or 0) * u
	if t.kkX ~= x or t.kkY ~= y then
		t:SetPoint(l.foot and "BOTTOM" or "CENTER", high, "CENTER", x, y)
		t.kkX, t.kkY = x, y
	end
	local hold = l.hold or 0
	t:SetAlpha((l.a or 1) * (p > hold and (1 - p) / (1 - hold) or 1))
	local side = l.side
	if side then
		local frame = ((l.from or 0) + floor(p * l.frames * (l.passes or 1)) % l.frames) % (side * side)
		if t.kkFrame ~= frame then
			t.kkFrame = frame
			local col, row = frame % side, floor(frame / side)
			t:SetTexCoord(col / side, (col + 1) / side, row / side, (row + 1) / side)
		end
	elseif l.spin then
		turnTo(t, t.kkTurn + l.spin * e)
	end
	if not t.kkOn then
		t:Show()
		t.kkOn = true
	end
end

-- grow is the board's side over the default window's.
function Impacts.render(world, scale, now, grow)
	if not high then
		return
	end
	lastWorld, lastScale, lastGrow = world, scale, grow
	local Driver = ns.Driver
	if (Driver and Driver.isPaused and Driver.isPaused()) or (world.status and world.status ~= "running") then
		clear()
		return
	end
	local tokenAt = ns.Board.tokenAt
	-- A shot whose ability dealt no damage lands where its target stands.
	for i = 1, pendN do
		local id = pendList[i]
		local ability = pend[id]
		if ability then
			local x, y = tokenAt(id)
			local l, rank = resolve(ability)
			if x and l then
				spawn(l, rank, id, x / scale, y / scale)
			end
		end
	end
	clearPending()
	clearArea()
	renders = renders + 1
	if liveN == 0 then
		return
	end
	for i = 1, SLOTS do
		local l = look[i]
		if l then
			local start = startAt[i]
			if not start then
				start = now
				startAt[i] = now
			end
			local ms = (now - start) * 1000
			if ms >= lasts[i] then
				free(i)
			else
				local id = target[i]
				local x, y
				if id ~= 0 then
					x, y = tokenAt(id)
				end
				if x then
					atX[i], atY[i] = x / scale, y / scale
				else
					x, y = atX[i] * scale, atY[i] * scale
				end
				local across = wide[i]
				local u = across and max(across * scale, GROUND_PX * grow) or unitPx[i] * grow
				local row = tex[i]
				for k = 1, LAYERS do
					local layer = l[k]
					if layer then
						local t = row[k]
						if ms < layer.ms then
							draw(t, layer, ms / layer.ms, u, x, y)
						elseif t.kkOn then
							t:Hide()
							t.kkOn = false
						end
					end
				end
			end
		end
	end
end
