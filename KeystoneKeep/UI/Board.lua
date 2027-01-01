local addonName, ns = ...

-- The arena: one clipped board frame, entities drawn as pooled textures.
-- Interpolation is keyed by entity id, so a slot reused by a new entity jumps
-- to its position instead of sliding from the previous one. Totems stand on
-- the tower in the simulation; a kind's visual fan offset spreads them
-- around its base. A kind whose visual is hidden (a slot ward that stands
-- for a state, such as a seal or an aspect) is not drawn.
--
-- Enemies whose look has no display (the fixture's) draw as
-- squares and the keep's allies without one, other than the tower, as
-- discs, so the teams read apart where their colours are close. A ground
-- look (visual.ground, a large ward lying under the enemies) is a
-- see-through disc beneath them, and area flashes are discs too, as the
-- simulation's areas are circles. One that burns (visual.cracks) is the
-- cracked, glowing ground of Explosive Trap's burst instead, where the
-- client draws impacts (UI/Impacts.lua).
--
-- The board's textures sit on two frames. The low one, under the tower's
-- model, holds the enemies with the ground looks, area flashes and splits
-- beneath them, and over them the keep's creatures, then the impacts
-- centred on the tower (Frost Nova's, UI/Impacts.lua); the canvas, over
-- the model, holds the tower, the keep's other allies, the hit sparks,
-- deaths and explosions, the other impacts, and the other overlay
-- modules. So the tower, its model and its overlay draw over every
-- enemy's and creature's own textures; what the canvas draws for one (its
-- health bar from UI/Bars.lua, a bolt, a spark, a death, an explosion or
-- an impact) can still cross them.
--
-- Control states tint an enemy for as long as its columns hold them; a
-- mine is dim while it waits and blinks while its fuse burns. Under them
-- an enemy that Wild Rage (Raging) drives at the low mark is red, and
-- under that one rallied to three stacks of Battle Shout (Bolstering) is
-- green: both read from the world every frame, so a restored world shows
-- them, and repainted only when the tint changes.
--
-- A look with a display draws as a token: the creature's round portrait
-- (the client's portrait of that display, a face on a black disc) on a
-- disc in the look's colour that shows around it as a ring. The ring is
-- the entity's own texture, the one moved and painted as a square is:
-- it takes the flash, the cast and the control tints in place of its
-- colour. The portrait takes the cast and the control tints as a vertex
-- colour but not the flash, so a state also reads on the face. A token's
-- stun is paler than a square's, so it stays apart from the gold of an
-- elite's ring. A look's px is the portrait's smallest side at
-- the default window, grown with the board (no px: no floor). A look's
-- frame ("elite" or "boss") puts the client's elite dragon frame of the
-- target frame around the portrait, which dims while the flash lasts;
-- without that atlas the ring alone shows. Under a frame the ring is
-- fully transparent, so the frame is the token's border; the ring keeps
-- its size, which places the token. An end boss's ring is always
-- thicker than the others'. Without the portrait call (or Compat) a
-- token is the ring's disc alone. End bosses draw over lesser bosses
-- over regular tokens, all under the keep's; ground looks and area
-- flashes lie under them on the BORDER layer. A token's death leaves a
-- fading disc of its drawn size.
--
-- The creatures that fight for the keep are tokens too, all in the one
-- ring colour of Content.summonLook, which no enemy role has. The one
-- that stays with the hero (visual.pet) draws over the others. An ally
-- stands where its enemy does, or where its fellows do, so its token
-- draws beside its place (PET_ASIDE).
--
-- An enemy's token is never drawn over the tower: where its ring's disc
-- would overlap the disc of the tower's square (its look's size, whether
-- the square or the model shows), the token is drawn pushed out along the
-- ray from the tower's centre through its position until the two discs
-- touch (straight down from a token on the tower's centre). Only the
-- drawing moves; the simulation's positions do not. A hit on a token, its
-- shot, its death, its explosion and its split are pushed out the same
-- way, the token's width from the event's position, so its death disc
-- touches the tower as the token did. An ally crosses the tower, where a
-- push would throw its token to the far side: it passes under the tower's
-- model instead (ASIDE_FULL). A hit's spark is pale gold, a critical hit's
-- a larger rose red.
--
-- A fuse enemy's explosion is a burst at its position: a scarlet disc
-- that grows from the size of its death disc to 2.5 times it while it
-- fades, over a pale gold core of that size that fades sooner, both over
-- the entities and the death disc, so it reads apart from a death (a
-- still disc or square) and from an area flash (a still see-through disc
-- under the entities). A split is a see-through disc in its adds' colour
-- that grows under the entities while they appear around it; a split
-- that spawned no add shows nothing. Bursts come from a pool of their
-- own, apart from the sparks, so a storm of hits never hides one. A new
-- burst takes a texture whose burst is over; in a full pool, an
-- explosion takes the oldest split's texture, or with none the oldest
-- burst's, and a split takes the oldest split's or shows nothing, so
-- splits never hide an explosion.
--
-- The overlay modules (Bars, Tower, Labels, Bolts, Impacts, Skin and
-- Announce) hang off the board's create, reset, onEvent and render. The
-- run's title (RunTitle) and its threat's line under it (RunThreat) hang
-- off its create, reset and render, and draw on the board's own frame,
-- under both frames, so every entity draws over them.
-- Each is optional: a module that is not loaded is skipped, and so is a
-- column a world lacks.

local Board = {}
ns.Board = Board

local UNIT = 256
local MIN_PX = 2
local FLASH_SECONDS = 0.12
local SHOT_SECONDS = 0.12
-- A hit's spark and a critical hit's, as r, g, b in 0-1 and a width in
-- arena units. The crit's red stays apart from the death disc's and the
-- explosion's.
local HIT_RGB = { 1, 1, 0.75 }
local CRIT_RGB = { 1, 60 / 255, 110 / 255 }
local HIT_SIZE, CRIT_SIZE = 1.5, 2.5
local DEATH_SECONDS = 0.3
local HIT_SECONDS = 0.1
local AREA_SECONDS = 0.35
local AREA_ALPHA = 0.35
local FIELD_SECONDS = 0.4
local FIELD_ALPHA = 0.3
-- The effect rings: sparks and deaths on the canvas, area flashes on the
-- low frame.
local FX_MAX = 96
local AREA_MAX = 32
local DEFAULT_VISUAL = { r = 170, g = 170, b = 170 }
local DEFAULT_AREA = { r = 255, g = 150, b = 60 }
-- Interface\CharacterFrame\TempPortraitAlphaMask: a white disc.
local DISC_FILE = 130924
-- Bursts. An explosion's blast in the sapper's scarlet grows from its
-- death disc's size to EXPLODE_GROW times it; its core keeps that size.
-- A split's disc grows from SPLIT_FROM to SPLIT_TO arena units across (or
-- the px floors grown with the board). Sizes are widths, alphas the
-- starting opacity.
local BURST_MAX = 12
local EXPLODE_RGB = { 255, 30, 30 }
local EXPLODE_SECONDS = 0.5
local EXPLODE_ALPHA = 0.85
local EXPLODE_GROW = 2.5
local CORE_RGB = { 255, 225, 140 }
local CORE_SECONDS = 0.2
local SPLIT_SECONDS = 0.4
local SPLIT_ALPHA = 0.6
local SPLIT_FROM, SPLIT_FROM_PX = 6, 12
local SPLIT_TO, SPLIT_TO_PX = 20, 40
-- A square's death and its explosion's start, in arena units across.
local SQUARE_DEATH = 4
local GROUND_ALPHA = 0.35
-- The cracked ground keeps its file's own colours.
local CRACKS_RGB = { r = 255, g = 255, b = 255 }
local MINE_WAIT_ALPHA = 0.45
local MINE_BLINK_TICKS = 5
-- A burning mine blinks while at most this many ticks of its fuse are left;
-- math.huge blinks for the whole fuse.
local MINE_BLINK_LEFT = math.huge
-- Whether the keep's allies other than the tower draw as discs.
local ROUND_ALLIES = true
local TEAM_KEEP = 1
-- Defs.CTL_FROZEN, the frozen bit of an enemy's ctlBits.
local CTL_FROZEN = 2

-- Tokens. The ring's side as a multiple of the portrait's, thicker for an
-- end boss.
local RING_SCALE = 1.25
local BOSS_RING_SCALE = 1.4
-- The board's side at a window 40% as tall as a 768-unit UIParent, which
-- the looks' sizes call the default window: a look's px floor holds at
-- this side and grows in proportion.
local REF_SIDE = 251
-- The ARTWORK sublevels of a token's ring, portrait and frame, by rank:
-- each rank over the one before. summon and pet are the keep's, over a
-- square enemy (1) too.
local TOKEN_LAYERS = {
	regular = { -7, -6 },
	elite = { -5, -4, -3 },
	boss = { -2, -1, 0 },
	summon = { 2, 3 },
	pet = { 4, 5 },
}
-- The elite frames of the client's target frame, by rank, as its UI
-- places them around its 58-unit portrait: the frame's width and height
-- and its centre's offset from the portrait's centre, in portrait sides.
-- In the target frame, the portrait's top right corner sits at (-26, -19)
-- from the frame container's top right corner; the elite frame, a 100 by
-- 100 atlas, at (0, 1); the boss frame, 110 by 90, at (11, -4).
local PORTRAIT_REF = 58
local FRAMES = {
	elite = {
		atlas = "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold",
		w = 100 / PORTRAIT_REF, h = 100 / PORTRAIT_REF,
		dx = 5 / PORTRAIT_REF, dy = -1 / PORTRAIT_REF,
	},
	boss = {
		atlas = "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold-Winged",
		w = 110 / PORTRAIT_REF, h = 90 / PORTRAIT_REF,
		dx = 11 / PORTRAIT_REF, dy = -1 / PORTRAIT_REF,
	},
}
-- The frame's vertex colour while its token flashes.
local FRAME_FLASH = 0.45

-- A pet bites from 3 arena units, so on its place its token would hide the
-- enemy's, and summons called together share one place and one walk. Each
-- draws beside its place instead, this many arena units to the left of the
-- line from the tower's centre through it: the pet on one side, a summon
-- on the first of its own that no live summon holds, the nearest first.
local PET_ASIDE = 10
local SUMMON_ASIDE = { -10, 24, -24 }
-- The line turns fastest near the tower's centre, and has no direction on
-- it. So nearer than this many arena units, the distance aside shrinks
-- with the distance from the centre, to none there: a walk through the
-- tower draws as a straight line under it, at 1.2 times the walk's pace 10
-- units aside and 1.8 times at 24. A smaller value draws an ally farther
-- out from under the hero, but faster through it.
local ASIDE_FULL = 16
-- An ally called onto the tower's centre would wait under the hero: its
-- token starts beside the tower's disc, touching it, at START_ANGLE turned
-- by START_TURN radians for each unit its place aside is from the pet's.
-- That start fades over the first START_WALK arena units it walks, never
-- with time, so a token moves only while its ally does.
local START_ANGLE, START_TURN = -math.pi / 6, 0.1
local START_WALK = 40

local TINT_NONE, TINT_FLASH, TINT_CAST = 0, 1, 2
local TINT_STUN, TINT_FROZEN, TINT_ROOT, TINT_SLOW, TINT_BOLSTER, TINT_RAGE = 3, 4, 5, 6, 7, 8
-- The stacks of Bolstering (Battle Shout) from which an enemy shows its tint.
local BOLSTER_TINT_AT = 3
-- What each tint paints over a look, as r, g, b in 0-1, by name. The
-- control states stay apart from the flash, the cast and every enemy look
-- they paint: tokenStun is a token's stun, paler than a square's so it
-- stays apart from the elites' gold.
local TINTS = {
	flash = { 1, 1, 1 },
	cast = { 0.7, 0.35, 1 },
	stun = { 1, 0.92, 0.3 },
	tokenStun = { 1, 0.98, 0.43 },
	frozen = { 0.6, 0.9, 1 },
	root = { 0.43, 0.55, 0.16 },
	slow = { 0.27, 0.43, 1 },
	bolster = { 0.61, 1, 0 },
	-- A deep red: the sapper's ring is the bright one.
	rage = { 0.75, 0, 0 },
}
Board.TINTS = TINTS
local TINT_RGB = {
	[TINT_FLASH] = TINTS.flash,
	[TINT_CAST] = TINTS.cast,
	[TINT_STUN] = TINTS.stun,
	[TINT_FROZEN] = TINTS.frozen,
	[TINT_ROOT] = TINTS.root,
	[TINT_SLOW] = TINTS.slow,
	[TINT_BOLSTER] = TINTS.bolster,
	[TINT_RAGE] = TINTS.rage,
}
-- A token's tints: a square's, but for the stun.
local TOKEN_RGB = {}
for tint, rgb in pairs(TINT_RGB) do
	TOKEN_RGB[tint] = rgb
end
TOKEN_RGB[TINT_STUN] = TINTS.tokenStun

local max, floor, sqrt = math.max, math.floor, math.sqrt
local cos, sin = math.cos, math.sin

-- The modules created and reset with the board, in call order.
local HOOKED = { "Bars", "Tower", "Labels", "Bolts", "Impacts", "Skin", "Announce", "RunTitle", "RunThreat" }

local board, canvas, low
-- The free entity textures of each frame: the canvas's and the low one's.
local free, freeCount = {}, 0
local freeLow, freeLowCount = {}, 0
local slotTex = {}
-- The texture of each token drawn, by entity id, and the tower's disc as
-- the last frame drew it: centre and radius in px from the canvas's
-- centre (nil: no tower), at that frame's scale.
local tokenTex = {}
local lastTowerX, lastTowerY, lastTowerR, lastScale = 0, 0, nil, 1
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

-- The kinds of the wards that wait to trip (mines), for the compiled
-- content they were read from.
local mineSpec, mineKind = nil, {}
-- True until the first render after a reset: a mine that render finds
-- tripped was not seen tripping, so it does not flash.
local fresh = true

-- An effect ring: its textures, made as needed up to max, each with its
-- end, duration, centre, starting alpha and px floor. Sparks take the
-- ring's textures in turn; an area takes one whose flash is over, else a
-- new one, else the next in turn, so the areas' ring grows no larger than
-- the flashes shown at once.
local function newRing(max)
	return { max = max, n = 0, next = 1, tex = {}, ends = {}, dur = {}, x = {}, y = {}, a = {}, floor = {} }
end
local sparks, areas = newRing(FX_MAX), newRing(AREA_MAX)
local RINGS = { sparks, areas }
local fieldEnd, fieldDur = 0, 1

-- The bursts: texture, end, duration, centre, starting alpha, and width
-- at the start and at the end, in arena units and as px floors. Each slot
-- holds a texture on the canvas (an explosion's) and one on the low frame
-- (a split's); bTex is the one in use.
local bTex, bEnd, bDur, bX, bY, bA = {}, {}, {}, {}, {}, {}
local bHigh, bLow = {}, {}
local bFrom, bTo, bFromPx, bToPx = {}, {}, {}, {}
-- Whether each burst is a split's, and the order the bursts came in.
local bSplit, bSeq = {}, {}
local burstCount, burstSeq = 0, 0

-- A texture on the canvas, or on the low frame when on is low.
local function newTexture(on)
	local t = (on or canvas):CreateTexture(nil, "ARTWORK")
	t:SetSnapToPixelGrid(false)
	t:SetTexelSnappingBias(0)
	t.kkLow = on == low
	return t
end

-- The portraits and the frames no token wears: a token takes its parts
-- here and hands them back when its ring goes to another look, so the
-- board holds as many of each as the tokens it has shown at once. A
-- portrait never becomes a frame, nor a frame a portrait. Every token,
-- and so every part, is on the low frame.
local freeFaces, faceCount = {}, 0
local freeFrames, frameCount = {}, 0

local function newPart(list, n)
	if n > 0 then
		local p = list[n]
		list[n] = nil
		return p, n - 1
	end
	local p = newTexture(low)
	p:Hide()
	return p, 0
end

-- An entity texture from the low frame's free list when onLow, else the
-- canvas's.
local function acquire(onLow)
	local t
	if onLow and freeLowCount > 0 then
		t = freeLow[freeLowCount]
		freeLow[freeLowCount] = nil
		freeLowCount = freeLowCount - 1
	elseif not onLow and freeCount > 0 then
		t = free[freeCount]
		free[freeCount] = nil
		freeCount = freeCount - 1
	else
		t = newTexture(onLow and low or canvas)
	end
	t:Show()
	return t
end

-- Hides what a token showed beside its ring, its portrait and its frame,
-- and hands both back for the next token.
local function undress(t)
	local p = t.kkPortrait
	if p then
		if t.kkFace then
			p:Hide()
			t.kkFace = nil
		end
		faceCount = faceCount + 1
		freeFaces[faceCount] = p
		t.kkPortrait = nil
	end
	local f = t.kkFrame
	if f then
		if t.kkFrameOn then
			f:Hide()
			t.kkFrameOn = nil
		end
		frameCount = frameCount + 1
		freeFrames[frameCount] = f
		t.kkFrame = nil
	end
	t.kkTop = nil
	t.kkAside, t.kkStart = nil, nil
	t.kkToken = false
end

local function release(t)
	t:Hide()
	if t.kkToken then
		undress(t)
	end
	local id = t.kkId
	if id and tokenTex[id] == t then
		tokenTex[id] = nil
	end
	t.kkId = nil
	t.kkTint = nil
	t.kkPx = nil
	t.kkX = nil
	t.kkY = nil
	t.kkAlpha = nil
	t.kkSkin = nil
	if t.kkLow then
		freeLowCount = freeLowCount + 1
		freeLow[freeLowCount] = t
	else
		freeCount = freeCount + 1
		free[freeCount] = t
	end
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

local function minesOf(world)
	local spec = world.spec
	if spec ~= mineSpec then
		for kind in pairs(mineKind) do
			mineKind[kind] = nil
		end
		local wards = spec and spec.wards
		if wards then
			for w = 1, spec.wardN or 0 do
				if wards[w].trip > 0 then
					mineKind[wards[w].kind] = true
				end
			end
		end
		mineSpec = spec
	end
	return mineKind
end

-- A disc (t.kkTex) takes its colour as a vertex colour over the disc
-- texture, a square as a colour texture.
local function paint(t, r, g, b)
	if t.kkTex then
		t:SetVertexColor(r, g, b, 1)
	else
		t:SetColorTexture(r, g, b, 1)
	end
end

local function setAlpha(t, a)
	if t.kkAlpha ~= a then
		t:SetAlpha(a)
		t.kkAlpha = a
	end
end

-- Makes t a disc or a square; light, a texture file, shows in the disc's
-- place and adds its light to what is under it.
local function shape(t, disc, light)
	if t.kkLight ~= light then
		t:SetBlendMode(light and "ADD" or "BLEND")
		t:SetTexture(light or DISC_FILE)
		t.kkLight, t.kkTex = light, true
	end
	if disc then
		if not t.kkTex then
			t:SetTexture(DISC_FILE)
			t.kkTex = true
		end
	elseif t.kkTex then
		t:SetVertexColor(1, 1, 1, 1)
		t.kkTex = false
	end
end

-- The sublevels of look v's token for team.
local function layersOf(v, team)
	if team == TEAM_KEEP then
		return v.pet and TOKEN_LAYERS.pet or TOKEN_LAYERS.summon
	end
	return TOKEN_LAYERS[v.frame] or TOKEN_LAYERS.regular
end

local function ringScale(v)
	return v.frame == "boss" and BOSS_RING_SCALE or RING_SCALE
end

-- Gives ring t the portrait of look v on layers, and its frame where v
-- has an enemy rank and the client the atlas. Each part comes from the
-- free parts and is set in full here; placeToken anchors it to the ring.
local function dress(t, v, layers)
	local Api = ns.Api
	local p = t.kkPortrait
	if Api and Api.hasPortrait() then
		if not p then
			p, faceCount = newPart(freeFaces, faceCount)
			t.kkPortrait = p
		end
		if Api.setPortrait(p, v.display) then
			p:SetVertexColor(1, 1, 1, 1)
			p:SetDrawLayer("ARTWORK", layers[2])
			p:Show()
			t.kkFace = p
		end
	end
	local spec = FRAMES[v.frame]
	if t.kkFace and spec and Api.hasAtlas(spec.atlas) then
		local f = t.kkFrame
		if not f then
			f, frameCount = newPart(freeFrames, frameCount)
			t.kkFrame = f
		end
		if Api.setAtlas(f, spec.atlas) then
			f:SetVertexColor(1, 1, 1, 1)
			f:SetDrawLayer("ARTWORK", layers[3])
			f:Show()
			t.kkFrameOn = spec
		end
	end
	t.kkUnder, t.kkFlash = TINT_NONE, false
	t.kkToken = true
end

-- A token px wide centred at x, y, drawn out of the tower's disc (centre
-- tx, ty, radius tr): pushed out along the ray from the tower's centre
-- until the discs touch, straight down from the centre itself. All in px.
local function pushOut(x, y, px, tx, ty, tr)
	local dx, dy = x - tx, y - ty
	local need = tr + px / 2
	local d2 = dx * dx + dy * dy
	if d2 >= need * need then
		return x, y
	elseif d2 > 0 then
		local k = need / sqrt(d2)
		return tx + dx * k, ty + dy * k
	end
	return tx, ty - need
end

-- Where token t, px wide, draws for its place x, y: an enemy's out of the
-- tower's disc, as pushOut has it, an ally's beside its place (PET_ASIDE).
-- All in px.
local function place(t, x, y, px, tx, ty, tr)
	local aside = t.kkAside
	if not aside then
		return pushOut(x, y, px, tx, ty, tr)
	end
	local unit = UNIT * lastScale
	local dx, dy = (x - tx) / unit, (y - ty) / unit
	local d = sqrt(dx * dx + dy * dy)
	local side = aside / max(d, ASIDE_FULL) * unit
	x, y = x - dy * side, y + dx * side
	-- The share of its start the token still holds, nil until it is drawn.
	local start = t.kkStart
	if not start then
		start = d == 0 and 1 or 0
	elseif start > 0 then
		local wx, wy = dx - t.kkWalkX, dy - t.kkWalkY
		start = max(0, start - sqrt(wx * wx + wy * wy) / START_WALK)
	end
	t.kkStart = start
	if start > 0 then
		t.kkWalkX, t.kkWalkY = dx, dy
		local angle, out = START_ANGLE + (aside - PET_ASIDE) * START_TURN, (tr + px / 2) * start
		x, y = x + cos(angle) * out, y + sin(angle) * out
	end
	return x, y
end

-- How far aside a new summon of id draws: the first of SUMMON_ASIDE that
-- no live summon holds, else one by its id.
local function summonAside(ent, id)
	local alive, ids = ent.alive, ent.id
	local n = #SUMMON_ASIDE
	for k = 1, n do
		local aside, held = SUMMON_ASIDE[k], false
		for i = 1, ent.count do
			local t = slotTex[i]
			-- A slot whose summon has left keeps its texture until the render
			-- reaches it.
			held = held or t and t.kkAside == aside and alive[i] and t.kkId == ids[i]
		end
		if not held then
			return aside
		end
	end
	return SUMMON_ASIDE[id % n + 1]
end

-- Anchors a token's portrait and frame to its ring of side px: they
-- follow the ring with no call of their own. Sets t.kkTop, the height of
-- the token's top over its centre where its frame rises over the ring.
local function placeToken(t, px)
	local side = px / t.kkRing
	t.kkTop = nil
	local p = t.kkFace
	if p then
		local d = (px - side) / 2
		p:SetPoint("TOPLEFT", t, "TOPLEFT", d, -d)
		p:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT", -d, d)
	end
	local spec = t.kkFrameOn
	if spec then
		local f = t.kkFrame
		local w, h = side * spec.w, side * spec.h
		local x, y = side * spec.dx, side * spec.dy
		f:SetPoint("TOPLEFT", t, "CENTER", x - w / 2, y + h / 2)
		f:SetPoint("BOTTOMRIGHT", t, "CENTER", x + w / 2, y - h / 2)
		if y + h / 2 > px / 2 then
			t.kkTop = y + h / 2
		end
	end
end

-- color, when given, replaces the kind's colour; round draws the look as
-- a disc; mine marks a ward that waits to trip; ent is the world's
-- entities. A pooled texture keeps what its last entity left on it, so
-- every property is set here.
local function style(t, kind, team, color, round, mine, ent)
	local v = visualFor(kind)
	local cracks = v.cracks and ns.Impacts and ns.Impacts.cracks()
	local c = cracks and CRACKS_RGB or color or v
	t.kkR, t.kkG, t.kkB = (c.r or 170) / 255, (c.g or 170) / 255, (c.b or 170) / 255
	t.kkSize = cracks and v.size * cracks.w or v.size
	t.kkFanX = (v.fanX or 0) * UNIT
	t.kkFanY = (v.fanY or 0) * UNIT
	t.kkMine = mine
	t.kkWait = nil
	local token = v.display ~= nil and not v.ground
	if t.kkToken then
		undress(t)
	end
	local layers = token and layersOf(v, team)
	shape(t, v.ground or round or token, cracks and cracks.file)
	paint(t, t.kkR, t.kkG, t.kkB)
	if v.ground then
		t:SetDrawLayer("BORDER", 0)
	elseif token then
		t:SetDrawLayer("ARTWORK", layers[1])
	else
		t:SetDrawLayer("ARTWORK", team == TEAM_KEEP and 2 or 1)
	end
	if token then
		t.kkFloor, t.kkRing = v.px or 0, ringScale(v)
		dress(t, v, layers)
		if team == TEAM_KEEP then
			t.kkAside = v.pet and PET_ASIDE or summonAside(ent, t.kkId)
		end
	else
		t.kkFloor, t.kkRing = nil, nil
	end
	-- A framed token's ring shows nothing: the frame is its border.
	local alpha = v.ground and not cracks and GROUND_ALPHA or t.kkFrameOn and 0 or 1
	t:SetAlpha(alpha)
	t.kkAlpha = alpha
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
	-- The low frame right over the board, the canvas two levels up: the
	-- tower's model takes the level between them.
	low = CreateFrame("Frame", nil, board)
	low:SetAllPoints(board)
	low:SetFrameLevel(board:GetFrameLevel() + 1)
	canvas:SetFrameLevel(board:GetFrameLevel() + 3)
	Board.frame = board
	for i = 1, #HOOKED do
		local M = ns[HOOKED[i]]
		if M then
			M.create(canvas, board, low)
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
	for id in pairs(tokenTex) do
		tokenTex[id] = nil
	end
	lastTowerR = nil
	for r = 1, #RINGS do
		local ring = RINGS[r]
		for i = 1, ring.n do
			ring.ends[i] = 0
			ring.tex[i]:Hide()
		end
		-- A replay of the same run takes the same textures in turn.
		ring.next = 1
	end
	fieldEnd = 0
	if field then
		field:Hide()
	end
	for i = 1, burstCount do
		bEnd[i] = 0
		bTex[i]:Hide()
	end
	lastTowerId = nil
	for i = 1, hiddenN do
		hiddenSet[hiddenList[i]] = nil
	end
	hiddenN = 0
	fresh = true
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
-- opacity; it fades out over seconds. round draws an effect that is not
-- an area as a disc, floorPx is its smallest width at the default window
-- (as a look's px).
local function addFx(x, y, seconds, r, g, b, sizeUnits, alpha, round, floorPx)
	local ring = alpha and areas or sparks
	local i = ring.next
	if alpha then
		local free = ring.n < ring.max and ring.n + 1 or i
		for k = ring.n, 1, -1 do
			if ring.ends[k] <= now then
				free = k
			end
		end
		i = free
	end
	local t = ring.tex[i]
	if not t then
		-- A new slot joins the ring as an effect already over, so a widget
		-- call that raises below leaves it one that render hides.
		t = newTexture(alpha and low or canvas)
		ring.tex[i] = t
		ring.ends[i], ring.dur[i], ring.floor[i] = 0, 1, 0
		ring.x[i], ring.y[i], ring.a[i] = 0, 0, 1
		ring.n = i
	end
	-- Areas draw round, under the entities; sparks square, over them.
	if alpha then
		t:SetDrawLayer("BORDER", 0)
	else
		t:SetDrawLayer("ARTWORK", 3)
	end
	shape(t, alpha ~= nil or round == true)
	paint(t, r, g, b)
	t.kkSize = sizeUnits
	t.kkPx = nil
	ring.floor[i] = floorPx or 0
	ring.ends[i] = now + seconds
	ring.dur[i] = seconds
	ring.x[i] = x
	ring.y[i] = y
	ring.a[i] = alpha or 1
	ring.next = i % ring.max + 1
end

-- The slot a new burst takes: one whose burst is over, else a new one
-- up to BURST_MAX, else the oldest split's, else for an explosion the
-- oldest burst's; nil when a split finds none.
local function burstSlot(split)
	for i = 1, burstCount do
		if bEnd[i] <= now then
			return i
		end
	end
	if burstCount < BURST_MAX then
		return burstCount + 1
	end
	local pick
	for pass = 1, split and 1 or 2 do
		for i = 1, burstCount do
			if (bSplit[i] or pass == 2) and (not pick or bSeq[i] < bSeq[pick]) then
				pick = i
			end
		end
		if pick then
			return pick
		end
	end
end

-- A burst at (x, y) in rgb (0-255) on layer and sublevel, growing from
-- width from (floor fromPx) to width to (floor toPx); split tells a
-- split's burst from an explosion's.
local function addBurst(split, x, y, seconds, rgb, alpha, layer, sub, from, to, fromPx, toPx)
	local i = burstSlot(split)
	if not i then
		return
	end
	if not bHigh[i] then
		-- A new slot's texture for this burst shows as created; the other
		-- waits hidden. The slot joins as a burst already over, so a
		-- widget call that raises below leaves it one that render hides.
		bHigh[i], bLow[i] = newTexture(canvas), newTexture(low)
		bTex[i], bEnd[i], bDur[i] = split and bLow[i] or bHigh[i], 0, 1
		burstCount = i
		shape(bHigh[i], true)
		shape(bLow[i], true)
		if split then
			bHigh[i]:Hide()
		else
			bLow[i]:Hide()
		end
	end
	local t = split and bLow[i] or bHigh[i]
	local old = bTex[i]
	if old ~= t then
		if old and old:IsShown() then
			old:Hide()
		end
		bTex[i] = t
	end
	burstSeq = burstSeq + 1
	bSplit[i], bSeq[i] = split, burstSeq
	t:SetDrawLayer(layer, sub)
	paint(t, rgb[1] / 255, rgb[2] / 255, rgb[3] / 255)
	t.kkPx, t.kkX, t.kkY, t.kkAlpha = nil, nil, nil, nil
	bEnd[i] = now + seconds
	bDur[i] = seconds
	bX[i], bY[i], bA[i] = x, y, alpha
	bFrom[i], bTo[i], bFromPx[i], bToPx[i] = from, to, fromPx, toPx
end

-- The width the death of an entity of kind leaves, in arena units, and
-- its px floor at the default window.
local function deathSize(kind)
	local look = kind and visualFor(kind)
	if look and look.display and not look.ground then
		local ring = ringScale(look)
		return 2 * (look.size or 1) * ring, (look.px or 0) * ring
	end
	return SQUARE_DEATH, 0
end

local function areaColor(ability)
	local areas = ns.Content and ns.Content.areaVisual
	return areas and areas[ability] or DEFAULT_AREA
end

-- Where the last render drew the token of enemy id: its centre in px from
-- the board's centre, and its width. Nil without a token of that id.
function Board.tokenAt(id)
	local t = tokenTex[id]
	if t and t.kkId == id and t.kkPx then
		return t.kkX, t.kkY, t.kkPx
	end
end

-- Where an effect at x, y (arena units) on entity id draws: where the
-- token of that id would be drawn there, pushed out from the tower as the
-- last frame drew it, else x, y. An ally's draws where that frame drew it.
local function drawnAt(id, x, y)
	local t = id and tokenTex[id]
	if t and t.kkAside and t.kkId == id and t.kkPx then
		return t.kkX / lastScale, t.kkY / lastScale
	end
	if not (t and lastTowerR and t.kkId == id and t.kkPx) then
		return x, y
	end
	local px, py = (x + t.kkFanX) * lastScale, (y + t.kkFanY) * lastScale
	local qx, qy = pushOut(px, py, t.kkPx, lastTowerX, lastTowerY, lastTowerR)
	if qx == px and qy == py then
		return x, y
	end
	return qx / lastScale, qy / lastScale
end

-- The events to come are a new step's of the simulation. Several steps'
-- can come before one render: a slow frame runs up to three, and the
-- driver skips the render after a slow one.
function Board.newStep()
	local Bolts = ns.Bolts
	if Bolts then
		Bolts.newStep()
	end
	local Impacts = ns.Impacts
	if Impacts then
		Impacts.newStep()
	end
end

-- Presentation events only: nothing here feeds back into the simulation.
function Board.onEvent(kind, a, b, x, y, v)
	-- Where the simulation has it, before a token's push out of the tower.
	local simX, simY = x, y
	if kind == "hit" then
		if b then
			flashEnd[b] = now + FLASH_SECONDS
		end
		-- v is the damage taken times 2, plus 1 on a critical hit.
		if x and y then
			x, y = drawnAt(b, x, y)
			if v and v % 2 == 1 then
				addFx(x, y, HIT_SECONDS, CRIT_RGB[1], CRIT_RGB[2], CRIT_RGB[3], CRIT_SIZE)
			else
				addFx(x, y, HIT_SECONDS, HIT_RGB[1], HIT_RGB[2], HIT_RGB[3], HIT_SIZE)
			end
		end
	elseif kind == "shot" then
		-- v is the ability id, 0 for an enemy's attack. A missile shows
		-- where it leaves from: a flash there would lie over the hero.
		local missile = v and v > 0 and ns.Bolts and ns.Bolts.missiles()
		if x and y then
			x, y = drawnAt(a, x, y)
			if not missile then
				addFx(x, y, SHOT_SECONDS, 1, 0.9, 0.45, 1)
			end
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
		if x and y then
			x, y = drawnAt(a, x, y)
		end
		if a then
			flashEnd[a] = nil
			castEnd[a] = nil
		end
		if x and y then
			local look = b and visualFor(b)
			if look and look.display and not look.ground then
				-- A token leaves a disc of its own drawn size.
				local ring = ringScale(look)
				addFx(x, y, DEATH_SECONDS, 0.85, 0.25, 0.2, 2 * (look.size or 1) * ring, nil, true,
					(look.px or 0) * ring)
			else
				addFx(x, y, DEATH_SECONDS, 0.85, 0.25, 0.2, SQUARE_DEATH)
			end
		end
	elseif kind == "explode" then
		-- a is the id, b the content kind; its death event follows.
		if x and y then
			x, y = drawnAt(a, x, y)
			local w, px = deathSize(b)
			addBurst(false, x, y, EXPLODE_SECONDS, EXPLODE_RGB, EXPLODE_ALPHA, "ARTWORK", 4, w, w * EXPLODE_GROW, px,
				px * EXPLODE_GROW)
			addBurst(false, x, y, CORE_SECONDS, CORE_RGB, 1, "ARTWORK", 5, w, w, px, px)
		end
	elseif kind == "split" then
		-- b is the number of adds spawned, v their content kind.
		if x and y and b and b > 0 then
			x, y = drawnAt(a, x, y)
			local c = visualFor(v)
			addBurst(true, x, y, SPLIT_SECONDS, { c.r or 170, c.g or 170, c.b or 170 }, SPLIT_ALPHA, "BORDER", 1,
				SPLIT_FROM, SPLIT_TO, SPLIT_FROM_PX, SPLIT_TO_PX)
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
		-- A missile flies to the token, and an area's reach is measured to
		-- where the simulation has its enemies.
		M.onEvent(kind, a, b, x, y, v, simX, simY)
	end
	M = ns.Impacts
	if M then
		-- An area takes its enemies by where they stand, and an impact
		-- finds its enemy's token by itself (Board.tokenAt).
		M.onEvent(kind, a, b, simX, simY, v)
	end
	M = ns.Skin
	if M and M.onEvent then
		M.onEvent(kind, a, b, x, y, v)
	end
	M = ns.Announce
	if M then
		M.onEvent(kind, a, b, x, y, v)
	end
end

-- grow is the board's side over REF_SIDE.
local function renderFx(scale, grow)
	for r = 1, #RINGS do
		local ring = RINGS[r]
		local fxEnd, fxDur, fxFloor, fxA = ring.ends, ring.dur, ring.floor, ring.a
		for i = 1, ring.n do
			local t = ring.tex[i]
			local remaining = fxEnd[i] - now
			if remaining > 0 then
				local px = max(MIN_PX, t.kkSize * UNIT * scale)
				local least = fxFloor[i] * grow
				if px < least then
					px = least
				end
				if t.kkPx ~= px then
					t:SetSize(px, px)
					t.kkPx = px
				end
				t:SetPoint("CENTER", canvas, "CENTER", ring.x[i] * scale, ring.y[i] * scale)
				t:SetAlpha(fxA[i] * remaining / fxDur[i])
				t:Show()
			elseif t:IsShown() then
				t:Hide()
			end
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

-- A live burst sets its width and alpha each frame, and its anchor when
-- the board's scale moved it.
local function renderBursts(scale, grow)
	for i = 1, burstCount do
		local t = bTex[i]
		local remaining = bEnd[i] - now
		if remaining > 0 then
			local f = 1 - remaining / bDur[i]
			local px = max(MIN_PX, (bFrom[i] + (bTo[i] - bFrom[i]) * f) * UNIT * scale)
			local least = (bFromPx[i] + (bToPx[i] - bFromPx[i]) * f) * grow
			if px < least then
				px = least
			end
			if t.kkPx ~= px then
				t:SetSize(px, px)
				t.kkPx = px
			end
			local x, y = bX[i] * scale, bY[i] * scale
			if t.kkX ~= x or t.kkY ~= y then
				t:SetPoint("CENTER", canvas, "CENTER", x, y)
				t.kkX, t.kkY = x, y
			end
			setAlpha(t, bA[i] * remaining / bDur[i])
			if not t:IsShown() then
				t:Show()
			end
		elseif t:IsShown() then
			t:Hide()
		end
	end
end

-- Flashes and casts on entities that left without a death event expire
-- here, every SWEEP_FRAMES renders. Apart from Board.render, which holds
-- Lua 5.1's most upvalues a function may have (60).
local function sweep()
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

function Board.render(world, alpha)
	if not board then
		return
	end
	local width = board:GetWidth()
	if not width or width <= 0 then
		return
	end
	local scale = width / (2 * world.arenaHalf)
	local grow = width / REF_SIDE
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
	-- Each nil on a hand-built world that lacks the column.
	local stunU, rootU, slowU, ctlBits = ent.stunUntil, ent.rootUntil, ent.slowUntil, ent.ctlBits
	local states = stunU and rootU and slowU
	local bolsterU = ent.bolster
	-- Sim.raging, while the run's affixes hold Wild Rage; nil on a world
	-- without them, or a hand-built one that lacks what it reads.
	local cache, Sim = world.cache, ns.Sim
	local raging = Sim and cache and cache.rageBp and cache.rageBp > 0 and world.spec and hps and maxHps and ent.flags
		and Sim.raging
	local waits, lifeEnds = ent.wait, ent.lifeEnd
	local mines = waits and minesOf(world)
	local blink = floor(tick / MINE_BLINK_TICKS) % 2 == 1
	-- Without a tower slot the tower cannot be told apart, so allies stay
	-- square.
	local roundAllies = ROUND_ALLIES and towerSlot ~= nil
	for i = 1, hiddenN do
		hiddenSet[hiddenList[i]] = nil
	end
	hiddenN = 0
	-- The tower's disc as drawn, its centre and radius in pixels from the
	-- canvas's centre, which tokens stay out of. A tower that falls keeps
	-- it, so the run's last frame moves no token.
	local towerX, towerY, towerR
	if towerSlot then
		local v = visualFor(kinds[towerSlot])
		if not v.hidden then
			local side = (v.size and v.size * UNIT or radii[towerSlot] or UNIT) * 2 * scale
			towerR = (side < MIN_PX and MIN_PX or side) / 2
			local x, y = xs[towerSlot], ys[towerSlot]
			if prevId[towerSlot] == ids[towerSlot] then
				local x0, y0 = prevX[towerSlot], prevY[towerSlot]
				x = x0 + (x - x0) * alpha
				y = y0 + (y - y0) * alpha
			end
			towerX, towerY = (x + (v.fanX or 0) * UNIT) * scale, (y + (v.fanY or 0) * UNIT) * scale
		end
	end
	lastTowerX, lastTowerY, lastTowerR, lastScale = towerX, towerY, towerR, scale

	for i = 1, count do
		local t = slotTex[i]
		local look = alive[i] and visualFor(kinds[i])
		if look and not look.hidden then
			local id = ids[i]
			-- Enemies, tokens and ground looks draw on the low frame: a new
			-- entity in the slot whose frame differs takes a texture of its
			-- frame.
			local onLow = teams[i] ~= TEAM_KEEP or look.display ~= nil or look.ground == true
			if t and t.kkId ~= id and t.kkLow ~= onLow then
				release(t)
				t = nil
			end
			if not t then
				t = acquire(onLow)
				slotTex[i] = t
			end
			if t.kkId ~= id then
				local old = t.kkId
				if old and tokenTex[old] == t then
					tokenTex[old] = nil
				end
				t.kkId = id
				t.kkTint = nil
				t.kkPx = nil
				local kind, team = kinds[i], teams[i]
				style(t, kind, team, i == towerSlot and towerColor,
					roundAllies and team == TEAM_KEEP and i ~= towerSlot, mines and mines[kind] or false, ent)
				if t.kkToken then
					tokenTex[id] = t
				end
			end
			-- visual.size is a radius in arena units, like the simulation's
			-- radius. A token's is its portrait's, at least its look's px
			-- grown with the board, and its ring is wider.
			local size = t.kkSize
			local px = (size and size * UNIT or radii[i] or UNIT) * 2 * scale
			local least = t.kkFloor
			if least and px < least * grow then
				px = least * grow
			end
			if px < MIN_PX then
				px = MIN_PX
			end
			local ring = t.kkRing
			if ring then
				px = px * ring
			end
			if t.kkPx ~= px then
				t:SetSize(px, px)
				t.kkPx = px
				if ring then
					placeToken(t, px)
				end
			end
			local x, y = xs[i], ys[i]
			if prevId[i] == id then
				local x0, y0 = prevX[i], prevY[i]
				x = x0 + (x - x0) * alpha
				y = y0 + (y - y0) * alpha
			end
			x, y = (x + t.kkFanX) * scale, (y + t.kkFanY) * scale
			local token = t.kkToken
			if token and towerR then
				x, y = place(t, x, y, px, towerX, towerY, towerR)
			end
			if t.kkX ~= x or t.kkY ~= y then
				t:SetPoint("CENTER", canvas, "CENTER", x, y)
				t.kkX, t.kkY = x, y
			end
			if flags and flags[i] > 0 then
				Bars.entity(id, flags[i], hps[i], maxHps[i], x, y, px, kinds[i], t.kkTop)
			end
			local mine = t.kkMine
			if mine then
				local wait = waits[i]
				if t.kkWait ~= wait then
					-- The frame it trips flashes, and so does a new mine that
					-- tripped before it was first drawn; a restored world's
					-- tripped mines do not.
					if wait == 0 and (t.kkWait == 1 or (t.kkWait == nil and not fresh)) then
						flashEnd[id] = now + FLASH_SECONDS
					end
					setAlpha(t, wait == 1 and MINE_WAIT_ALPHA or 1)
					t.kkWait = wait
				end
			end
			local flashing = false
			local flashUntil = flashEnd[id]
			if flashUntil and flashUntil > now then
				flashing = true
			elseif flashUntil then
				flashEnd[id] = nil
			end
			-- What holds under the flash: the cast, then the states. A
			-- square shows it once the flash is over, a token's portrait
			-- through it.
			local under = TINT_NONE
			local castUntil = castEnd[id]
			if castUntil then
				if castUntil <= tick then
					castEnd[id] = nil
				else
					under = TINT_CAST
				end
			end
			-- Read from the columns every frame, so a restored world shows the
			-- same states.
			if under == TINT_NONE and (token or not flashing) then
				if states then
					if stunU[i] > tick then
						under = ctlBits and floor(ctlBits[i] / CTL_FROZEN) % 2 == 1 and TINT_FROZEN or TINT_STUN
					elseif rootU[i] > tick then
						under = TINT_ROOT
					elseif slowU[i] > tick then
						under = TINT_SLOW
					end
				end
				if mine and blink and under == TINT_NONE and waits[i] == 0
					and (not lifeEnds or lifeEnds[i] - tick <= MINE_BLINK_LEFT) then
					under = TINT_FLASH
				end
				-- Under the control states: an enemy Wild Rage drives at the low
				-- mark; under that, a body rallied to the tint's stacks.
				if under == TINT_NONE and raging and teams[i] ~= TEAM_KEEP and raging(world, i) then
					under = TINT_RAGE
				end
				if under == TINT_NONE and bolsterU and bolsterU[i] >= BOLSTER_TINT_AT then
					under = TINT_BOLSTER
				end
			end
			local tint = flashing and TINT_FLASH or under
			if t.kkTint ~= tint then
				local rgb = (token and TOKEN_RGB or TINT_RGB)[tint]
				if rgb then
					paint(t, rgb[1], rgb[2], rgb[3])
				else
					paint(t, t.kkR, t.kkG, t.kkB)
				end
				t.kkTint = tint
			end
			if token then
				local face = t.kkFace
				if face and t.kkUnder ~= under then
					local rgb = under ~= TINT_FLASH and TOKEN_RGB[under]
					if rgb then
						face:SetVertexColor(rgb[1], rgb[2], rgb[3], 1)
					else
						face:SetVertexColor(1, 1, 1, 1)
					end
					t.kkUnder = under
				end
				if t.kkFrameOn and t.kkFlash ~= flashing then
					local k = flashing and FRAME_FLASH or 1
					t.kkFrame:SetVertexColor(k, k, k, 1)
					t.kkFlash = flashing
				end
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
	fresh = false
	renderFx(scale, grow)
	if burstCount > 0 then
		renderBursts(scale, grow)
	end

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
	local Impacts = ns.Impacts
	if Impacts then
		Impacts.render(world, scale, now, grow)
	end
	if Skin then
		Skin.render(world, scale, towerPx)
	end
	local Announce = ns.Announce
	if Announce then
		Announce.render(world, now, width)
	end
	local RunTitle = ns.RunTitle
	if RunTitle then
		RunTitle.render(world, width, grow)
	end
	-- After the title: it hangs under the title as the title stands now.
	local RunThreat = ns.RunThreat
	if RunThreat then
		RunThreat.render(world, width, grow)
	end

	sweep()
end
