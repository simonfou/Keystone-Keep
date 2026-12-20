local addonName, ns = ...

-- Health bars over the elites, the lesser bosses and the end bosses, and
-- an end boss's strip along the board's top edge. Board.render calls
-- entity() for each drawn entity whose flags are above 0, with its canvas
-- offsets and size, then finish() once after its entity loop.
--
-- A bar follows its entity by id, so a death elsewhere does not move the
-- others. Anchors, widths and texts change only when what they show does.
-- The strip names its boss by the locale key ENEMY_<kind> when one is
-- set, and shows its health alone otherwise. Bars.stripBottom tells how
-- far down it reaches, so the run's title (UI/RunTitle.lua) steps under
-- it.

local Bars = {}
ns.Bars = Bars

-- Defs.FLAG_BOSS.
local FLAG_BOSS = 2
local POOL_MAX = 16
local BAR_H = 3
local BAR_MIN_W = 8
local BAR_GAP = 1
local STRIP_H = 6
local STRIP_PAD = 4
-- The strip's name line, NAME_GAP under its bar: its font and that
-- font's size in px (FontStyles.xml: GameFontHighlightSmall, 10).
local NAME_FONT, NAME_PX = "GameFontHighlightSmall", 10
local NAME_GAP = 1
local BACK = { 0.08, 0.04, 0.04, 0.85 }
local FILL = { 0.9, 0.25, 0.15, 1 }
local BOSS_FILL = { 0.75, 0.2, 0.85, 1 }
local DEFAULT_HP_FMT = "%.0f / %.0f"
local DEFAULT_NAME_FMT = "%s   %s"

local max, min = math.max, math.min

local canvas
local bars = {}
local made = 0
-- The bar each id holds, the free bars, and the frame each bar was last
-- used on.
local barOf = {}
local free, freeN = {}, 0
local frame = 0
local strip
-- The boss this frame reported, if any.
local bossHp, bossMax, bossKind

local function color(t, c)
	t:SetColorTexture(c[1], c[2], c[3], c[4])
end

-- Unsnapped like the squares the bars follow, so a bar glides with its
-- entity and a small hit still moves its fill.
local function newTexture(sublevel)
	local t = canvas:CreateTexture(nil, "OVERLAY", nil, sublevel)
	t:SetSnapToPixelGrid(false)
	t:SetTexelSnappingBias(0)
	return t
end

local function newBar()
	local back = newTexture(0)
	color(back, BACK)
	back:SetHeight(BAR_H)
	local fill = newTexture(1)
	color(fill, FILL)
	fill:SetPoint("TOPLEFT", back, "TOPLEFT", 0, 0)
	fill:SetPoint("BOTTOMLEFT", back, "BOTTOMLEFT", 0, 0)
	back:Hide()
	fill:Hide()
	return { back = back, fill = fill }
end

local function takeBar()
	if freeN > 0 then
		local bar = free[freeN]
		free[freeN] = nil
		freeN = freeN - 1
		return bar
	end
	if made >= POOL_MAX then
		return nil
	end
	made = made + 1
	local bar = newBar()
	bars[made] = bar
	return bar
end

-- Forgets what a bar showed, so its next entity sets it in full.
local function dropBar(bar)
	bar.back:Hide()
	bar.fill:Hide()
	bar.id, bar.x, bar.y, bar.w, bar.fw = nil, nil, nil, nil, nil
	freeN = freeN + 1
	free[freeN] = bar
end

local function share(hp, maxHp)
	if not maxHp or maxHp <= 0 or not hp then
		return 0
	end
	return max(0, min(1, hp / maxHp))
end

-- A fill width that stays above zero, which the client may not draw as
-- intended.
local function fillWidth(w, hp, maxHp)
	return max(0.01, w * share(hp, maxHp))
end

local function newStrip()
	local back = newTexture(0)
	color(back, BACK)
	back:SetPoint("TOPLEFT", canvas, "TOPLEFT", STRIP_PAD, -STRIP_PAD)
	back:SetPoint("TOPRIGHT", canvas, "TOPRIGHT", -STRIP_PAD, -STRIP_PAD)
	back:SetHeight(STRIP_H)
	local fill = newTexture(1)
	color(fill, BOSS_FILL)
	fill:SetPoint("TOPLEFT", back, "TOPLEFT", 0, 0)
	fill:SetPoint("BOTTOMLEFT", back, "BOTTOMLEFT", 0, 0)
	local text = canvas:CreateFontString(nil, "OVERLAY", NAME_FONT)
	text:SetPoint("TOP", back, "BOTTOM", 0, -NAME_GAP)
	back:Hide()
	fill:Hide()
	text:Hide()
	return { back = back, fill = fill, text = text }
end

local function hideStrip()
	if strip.shown then
		strip.back:Hide()
		strip.fill:Hide()
		strip.text:Hide()
		strip.shown = false
	end
	strip.hp, strip.maxHp, strip.fw, strip.kind = nil, nil, nil, nil
end

function Bars.create(c)
	canvas = c
	strip = newStrip()
end

function Bars.reset()
	for i = 1, made do
		local bar = bars[i]
		if bar.id then
			barOf[bar.id] = nil
			dropBar(bar)
		end
	end
	bossHp, bossMax, bossKind = nil, nil, nil
	if strip then
		hideStrip()
	end
end

-- flags sums Defs.FLAG_*; x and y are offsets from the canvas centre, px
-- the entity's drawn size, kind its content kind, top (px / 2 when nil)
-- the height of its top over its centre, where a token's frame rises
-- over its ring.
function Bars.entity(id, flags, hp, maxHp, x, y, px, kind, top)
	if flags % (2 * FLAG_BOSS) >= FLAG_BOSS and not bossHp then
		bossHp, bossMax, bossKind = hp, maxHp, kind
	end
	local bar = barOf[id]
	if not bar then
		bar = takeBar()
		if not bar then
			return
		end
		bar.id = id
		barOf[id] = bar
		bar.back:Show()
		bar.fill:Show()
	end
	bar.frame = frame
	local w = max(BAR_MIN_W, px)
	if bar.w ~= w then
		bar.back:SetWidth(w)
		bar.w = w
		bar.x = nil
		bar.hp = nil
	end
	if bar.hp ~= hp or bar.maxHp ~= maxHp then
		local fw = fillWidth(w, hp, maxHp)
		if bar.fw ~= fw then
			bar.fill:SetWidth(fw)
			bar.fw = fw
		end
		bar.hp, bar.maxHp = hp, maxHp
	end
	local bx, by = x - w / 2, y + (top or px / 2) + BAR_GAP
	if bar.x ~= bx or bar.y ~= by then
		bar.back:SetPoint("BOTTOMLEFT", canvas, "CENTER", bx, by)
		bar.x, bar.y = bx, by
	end
end

-- How far down from the board's top edge the end boss's strip reaches,
-- its name line included, while it shows; nil while it does not. As of
-- the last Bars.finish.
function Bars.stripBottom()
	if strip and strip.shown then
		return STRIP_PAD + STRIP_H + NAME_GAP + NAME_PX
	end
	return nil
end

-- The number of entity bars shown, for the tests.
function Bars.shown()
	return made - freeN
end

-- Hides the bars this frame did not use.
function Bars.finish(world, scale)
	for i = 1, made do
		local bar = bars[i]
		if bar.id and bar.frame ~= frame then
			barOf[bar.id] = nil
			dropBar(bar)
		end
	end
	frame = frame + 1

	local hp, maxHp, kind = bossHp, bossMax, bossKind
	bossHp, bossMax, bossKind = nil, nil, nil
	if not strip then
		return
	end
	if not hp then
		hideStrip()
		return
	end
	if not strip.shown then
		strip.back:Show()
		strip.fill:Show()
		strip.text:Show()
		strip.shown = true
	end
	local w = 2 * world.arenaHalf * scale - 2 * STRIP_PAD
	if strip.hp ~= hp or strip.maxHp ~= maxHp or strip.kind ~= kind then
		local L = ns.L
		local fmt = L and L.TOWER_HP_FMT or DEFAULT_HP_FMT
		local text = string.format(fmt, max(0, hp), maxHp or 0)
		-- Read raw: a key the locale lacks is no name.
		local name = L and kind and rawget(L, "ENEMY_" .. kind)
		if type(name) == "string" then
			text = string.format(L.BOSS_NAME_FMT or DEFAULT_NAME_FMT, name, text)
		end
		strip.text:SetText(text)
		strip.hp, strip.maxHp, strip.kind = hp, maxHp, kind
		strip.w = nil
	end
	if strip.w ~= w then
		local fw = fillWidth(max(0, w), hp, maxHp)
		if strip.fw ~= fw then
			strip.fill:SetWidth(fw)
			strip.fw = fw
		end
		strip.w = w
	end
end
