local addonName, ns = ...

-- The overlay's panels: run setup, which is also the main menu's home
-- (UI/Menu.lua adds a tile for each section), the draft, and the sections
-- registered with Menu: talents (the class tree and The Keep), the
-- leaderboard (the player's own records, and their friends') and the
-- options here. Each is a fixed-size frame scaled down to fit the arena;
-- the window shows one at a time. Progress changes go through
-- Sim.Progress, picks, Refreshes and Banishes through queued inputs.
--
-- A card in a list (a draft offer) shows each of its texts on one line of
-- a fixed width, which the client cuts short where the text is longer;
-- hovering the card shows every text in full in its tooltip, whose lines
-- wrap.

local Panels = {}
ns.Panels = Panels

local floor, min, max = math.floor, math.min, math.max

local W, H = 280, 320
-- The draft panel is wider: an offer's line is one line, cut where it ends,
-- and the longest rank up line needs 247 units at the card's font.
local DRAFT_W = 324
local CLASS_W = 120
-- The draft's offers, from the panel's top: the first's top OFFER_TOP
-- down, one every OFFER_STEP. A starter draft that names its run's threat
-- stacks one line more above them (title, threat, answer, affixes), so
-- its offers start STARTER_TOP down; it deals three offers and no Skip,
-- which still end inside the panel.
local OFFER_TOP, OFFER_STEP = 58, 56
local STARTER_TOP = 74
local MIN_SCALE = 0.7
local ROMAN = { "I", "II", "III", "IV" }
-- The setup screen: Start run and Rush side by side, each BESIDE_W wide,
-- or with Back after them while a run is in progress, each THIRD_W wide,
-- START_GAP under the ultimate's line; the
-- hint takes HINT_ROOM under them, then come the section tiles. The tiles
-- start GRID_TOP units from the panel's top when the ultimate's line
-- takes two lines, the most it does; the panel is as high as they need,
-- never below H. On Forever the outfit line pushes all of it down by
-- p.kkExtra, which both the grid's top and the floor include.
local BESIDE_W, BESIDE_GAP = 120, 8
local THIRD_W = 84
local START_GAP, BUTTON_H = 12, 22
local HINT_ROOM = 26
local GRID_TOP = 200
local GRID_BOTTOM = 10
-- The Talents screen, in units from its top centre: the class tree left
-- of a divider at DIVIDER_X, The Keep in a column centred on KEEP_X right
-- of it, and a strip of buttons under both.
local TALENTS_W, TALENTS_H = 328, 320
local ICON = 24
local ROW = 30
local FIRST_ROW = -74
local TREE_X = -38
local TREE_LEFT, TREE_RIGHT = -160, 84
local BRANCH_STEP = 84
local HEAD_HALF = 42
local DIVIDER_X = 90
local DIVIDER_TOP, DIVIDER_BOTTOM = -28, -286
local KEEP_X = 127
local KEEP_LEFT, KEEP_RIGHT = 94, 160
-- Up to KEEP_COLUMN Keep nodes sit in one column; more sit two to a row,
-- KEEP_PAIR either side of KEEP_X.
local KEEP_COLUMN = 7
local KEEP_PAIR = 18
local RARITY = {
	{ 1, 1, 1 },
	{ 0.12, 1, 0 },
	{ 0.25, 0.6, 1 },
	{ 0.78, 0.4, 1 },
}
local BORDER_OWNED = { 1, 0.82, 0 }
local BORDER_IDLE = { 0.5, 0.42, 0.2 }
local BORDER_CHOSEN = { 1, 0.4, 0.05 }
local BORDER_OPEN = { 0.2, 0.8, 0.25 }
local BORDER_SHUT = { 0.22, 0.22, 0.22 }
-- A draft offer's frame, by the kind of card it offers.
local BORDER_SPELL = { 1, 0.82, 0 }
local BORDER_RANK = { 1, 0.45, 0.1 }
local BORDER_TALENT = { 0.3, 0.6, 1 }
local BORDER_STAT = { 0.35, 0.8, 0.35 }
-- An offer's frame, and Banish's, while Banish waits for a card.
local BORDER_BANISH = { 0.85, 0.05, 0.05 }
-- Refresh and Banish: icons of USE_ICON units, USE_GAP out from Skip's
-- sides. After either is queued, or a click disarms Banish, clicks on the
-- draft queue nothing for BUSY_SECONDS, so the second click of a double
-- click never takes a card of the draft it dealt, nor skips or refreshes
-- after a Cancel.
local USE_ICON = 26
local USE_GAP = 16
local BUSY_SECONDS = 0.4
local GOOD = { 0.2, 1, 0.2 }
local BAD = { 1, 0.4, 0.4 }
local GOLD = { 1, 0.82, 0 }
local GREY = { 0.75, 0.75, 0.75 }
local WHITE = { 1, 1, 1 }

-- The panels by name: setup and draft, then each section once opened.
local frames = {}
Panels.frames = frames
local shown
local tipOwner
-- The overlay the panels sit in, and the area Panels.layout last fitted
-- them to.
local host
local fitW, fitH

local function label(parent, font)
	return parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
end
Panels.label = label

-- A card's line, left-aligned and never wrapped: anchored at both ends,
-- the client cuts it short where its text is longer.
local function cardLine(parent, font)
	local f = label(parent, font)
	f:SetJustifyH("LEFT")
	f:SetWordWrap(false)
	return f
end

local function button(parent, width, onClick)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(width, 22)
	b:SetScript("OnClick", onClick)
	return b
end
Panels.button = button

local function hideTooltip(self)
	ns.Api.hideTooltip(self)
	tipOwner = nil
end
Panels.hideTooltip = hideTooltip

local function showTooltip(owner, title, lines)
	tipOwner = owner
	ns.Api.showTooltip(owner, title, lines)
end
Panels.showTooltip = showTooltip

-- The scale that fits p in the area Panels.layout last saw, never below
-- MIN_SCALE: a smaller window lets it overflow rather than shrink past
-- legibility.
local function fit(p)
	if fitW then
		p:SetScale(max(MIN_SCALE, min(1, fitW / p.kkW, fitH / p.kkH)))
	end
end

-- A panel of w by h units (W by H when nil), which Panels.layout scales by
-- its own size.
local function panel(parent, name, w, h)
	local p = CreateFrame("Frame", nil, parent)
	p.kkW, p.kkH = w or W, h or H
	p:SetSize(p.kkW, p.kkH)
	p:SetPoint("CENTER", parent, "CENTER", 0, 0)
	p:Hide()
	p:SetScript("OnHide", function()
		if tipOwner then
			hideTooltip(tipOwner)
		end
	end)
	frames[name] = p
	fit(p)
	return p
end

-- Makes p extra units higher than its section declared: for a section whose
-- height is known only once every file has loaded.
local function growPanel(p, extra)
	p.kkH = p.kkH + extra
	p:SetSize(p.kkW, p.kkH)
	fit(p)
end

local function setShown(region, on)
	if on then
		region:Show()
	else
		region:Hide()
	end
end

-- A tab button of a section, w by h at x, y from the panel's top centre;
-- Panels.selectTab shows which one is open.
function Panels.tab(p, w, h, x, y, text, onClick)
	local t = CreateFrame("Button", nil, p)
	t:SetSize(w, h)
	t:SetPoint("TOPLEFT", p, "TOP", x, y)
	t.back = t:CreateTexture(nil, "BACKGROUND")
	t.back:SetAllPoints(t)
	t.back:SetColorTexture(0.1, 0.1, 0.1, 0.8)
	t.line = t:CreateTexture(nil, "ARTWORK")
	t.line:SetPoint("BOTTOMLEFT", t, "BOTTOMLEFT", 0, 0)
	t.line:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT", 0, 0)
	t.line:SetHeight(2)
	t.line:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
	t.text = label(t, "GameFontNormalSmall")
	t.text:SetPoint("CENTER", t, "CENTER", 0, 1)
	t.text:SetText(text)
	t:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	t:SetScript("OnClick", onClick)
	return t
end

-- Darker than GREY: the open tab must stand out beside the others.
local TAB_GREY = { 0.6, 0.6, 0.6 }
function Panels.selectTab(t, on)
	local c = on and GOLD or TAB_GREY
	t.text:SetTextColor(c[1], c[2], c[3])
	setShown(t.line, on)
end

-- A section's panel, built by Menu on the section's first open.
function Panels.newPanel(name, w, h)
	return panel(host, name, w, h)
end

-- A square icon with a coloured border and a corner number.
local function iconButton(parent, size)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(size, size)
	b.border = b:CreateTexture(nil, "BACKGROUND")
	b.border:SetPoint("TOPLEFT", b, "TOPLEFT", -2, 2)
	b.border:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 2, -2)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetAllPoints(b)
	b.corner = label(b, "NumberFontNormalSmall")
	b.corner:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 1, 0)
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	b:SetScript("OnLeave", hideTooltip)
	return b
end
Panels.iconButton = iconButton

local function setBorder(b, c)
	b.border:SetColorTexture(c[1], c[2], c[3], 1)
end

local function line(text, c)
	return { text = text, r = c[1], g = c[2], b = c[3] }
end

local function nodeKey(class, node)
	return "NODE_" .. class .. "_" .. node.id
end

---------------------------------------------------------------------------
-- Run setup

-- The outfit line's width: the longest outfit name and its label, its
-- arrows still inside the panel. The panel grows by the line's gap and
-- its small font's 10 units, so the lines under it keep the room they had.
local OUTFIT_W = 200
local OUTFIT_GAP = 14
local OUTFIT_ROW = OUTFIT_GAP + 10

local function cycleOutfit(step)
	if ns.Outfit.cycle(ns.Main.class(), step) then
		ns.Window.refresh()
	end
end

-- The outfit line's tooltip: the keystone's outfit, then each outfit the
-- class may wear, unlocked in green, else how to unlock it, in grey.
local outfitFit = {}
local function outfitTooltip(self)
	local L, Outfit = ns.L, ns.Outfit
	local class, faction = ns.Main.class(), ns.Api.playerFaction()
	local lines = { line(L.OUTFIT_TIP, WHITE),
		line(string.format(L.OUTFIT_LINE_FMT, L.OUTFIT_KEYSTONE, L.OUTFIT_KEYSTONE_HOW), WHITE) }
	for i = 1, Outfit.list(class, outfitFit) do
		local o = outfitFit[i]
		local open = Outfit.unlocked(o)
		lines[#lines + 1] = line(string.format(L.OUTFIT_LINE_FMT, Outfit.name(o, faction),
			open and L.OUTFIT_UNLOCKED or Outfit.howTo(o)), open and GOOD or GREY)
	end
	showTooltip(self, L.OUTFIT, lines)
end

local function buildSetup(parent)
	local outfits = ns.Outfit and ns.Outfit.enabled()
	local p = panel(parent, "setup", W, outfits and H + OUTFIT_ROW or H)
	-- Over the overlay by enough to leave the hero's figure a level between
	-- the two, under the panel's text.
	p:SetFrameLevel(p:GetFrameLevel() + 2)
	-- The outfit line pushes everything under the class down by this much.
	p.kkExtra = outfits and OUTFIT_ROW or 0
	p.title = label(p, "GameFontNormalLarge")
	p.title:SetPoint("TOP", p, "TOP", 0, -14)
	-- The class line keeps one width, so its arrows stay put as names change.
	p.class = label(p, "GameFontNormal")
	p.class:SetPoint("TOP", p.title, "BOTTOM", 0, -4)
	p.class:SetWidth(CLASS_W)
	p.prevClass = button(p, 26, function()
		ns.Main.cycleClass(-1)
	end)
	p.prevClass:SetText("<")
	p.prevClass:SetPoint("RIGHT", p.class, "LEFT", -10, 0)
	p.nextClass = button(p, 26, function()
		ns.Main.cycleClass(1)
	end)
	p.nextClass:SetText(">")
	p.nextClass:SetPoint("LEFT", p.class, "RIGHT", 10, 0)

	-- The hero's outfit, on Forever only: a line of its own under the
	-- class, its arrows outside a width that holds the longest name, and
	-- a tooltip naming each outfit the class may wear and how it unlocks.
	local above = p.class
	if outfits then
		p.outfit = label(p)
		p.outfit:SetPoint("TOP", p.class, "BOTTOM", 0, -OUTFIT_GAP)
		p.outfit:SetWidth(OUTFIT_W)
		p.prevOutfit = button(p, 26, function()
			cycleOutfit(-1)
		end)
		p.prevOutfit:SetText("<")
		p.prevOutfit:SetPoint("RIGHT", p.outfit, "LEFT", -10, 0)
		p.nextOutfit = button(p, 26, function()
			cycleOutfit(1)
		end)
		p.nextOutfit:SetText(">")
		p.nextOutfit:SetPoint("LEFT", p.outfit, "RIGHT", 10, 0)
		p.outfitHover = CreateFrame("Button", nil, p)
		p.outfitHover:SetAllPoints(p.outfit)
		p.outfitHover:SetScript("OnEnter", outfitTooltip)
		p.outfitHover:SetScript("OnLeave", hideTooltip)
		above = p.outfit
		p.figure = ns.MenuHero.create(p, p.class)
	end

	p.levelText = label(p, "GameFontHighlightLarge")
	p.levelText:SetPoint("TOP", above, "BOTTOM", 0, -14)
	p.down = button(p, 26, function()
		ns.Main.setLevel(ns.Main.level() - 1)
	end)
	p.down:SetText("<")
	p.down:SetPoint("RIGHT", p.levelText, "LEFT", -10, 0)
	p.up = button(p, 26, function()
		ns.Main.setLevel(ns.Main.level() + 1)
	end)
	p.up:SetText(">")
	p.up:SetPoint("LEFT", p.levelText, "RIGHT", 10, 0)

	p.affixes = label(p, "GameFontNormalSmall")
	p.affixes:SetPoint("TOP", p.levelText, "BOTTOM", 0, -4)
	p.affixes:SetWidth(W - 24)
	-- The affix line's tooltip: each affix's name and rule, in its numbers.
	p.affixHover = CreateFrame("Button", nil, p)
	p.affixHover:SetAllPoints(p.affixes)
	p.affixHover:SetScript("OnEnter", function(self)
		local lines = {}
		for i, text in ipairs(ns.Main.affixTipLines(ns.Main.spec(), ns.Main.level())) do
			lines[i] = line(text, WHITE)
		end
		if #lines > 0 then
			showTooltip(self, ns.L.AFFIXES, lines)
		end
	end)
	p.affixHover:SetScript("OnLeave", hideTooltip)
	p.best = label(p)
	p.best:SetPoint("TOP", p.affixes, "BOTTOM", 0, -6)
	p.ult = label(p)
	p.ult:SetPoint("TOP", p.best, "BOTTOM", 0, -8)
	p.ult:SetWidth(W - 24)

	-- Start run, with Back beside it while a run is in progress; the
	-- hint under them, then the section tiles.
	p.start = button(p, 150, function()
		ns.Window.confirmLoss(ns.L.START_RUN, ns.Main.newRun)
	end)
	p.back = button(p, BESIDE_W, function()
		ns.Window.back()
	end)
	p.rush = button(p, BESIDE_W, function()
		ns.Window.openRush()
	end)
	p.hint = label(p)
	p.hint:SetPoint("TOP", p.ult, "BOTTOM", 0, -(START_GAP + BUTTON_H + 6))
	p.hint:SetWidth(W - 24)
	p.grid = CreateFrame("Frame", nil, p)
	p.grid:SetSize(ns.Menu.gridWidth(), 1)
	p.grid:SetPoint("TOP", p.ult, "BOTTOM", 0, -(START_GAP + BUTTON_H + 6 + HINT_ROOM))
end

-- Gives the hero's figure the height the area leaves it over the rest of
-- the menu, p.kkBase units, and hangs the outfit line, and with it all
-- below, under its place.
local function placeFigure(p)
	local high = 0
	if p.figure and fitW then
		high = ns.MenuHero.height(fitW, fitH, p.kkBase, W, MIN_SCALE)
		ns.MenuHero.resize(high)
		p.outfit:SetPoint("TOP", p.class, "BOTTOM", 0, -(OUTFIT_GAP + high))
	end
	p.kkH = p.kkBase + high
	p:SetSize(p.kkW, p.kkH)
	fit(p)
end

local function refreshSetup(p)
	local L, Main, P = ns.L, ns.Main, ns.Sim.Progress
	local spec, profile, class = Main.spec(), Main.profile(), Main.class()
	p.title:SetText(L.TITLE)
	p.start:SetText(L.START_RUN)
	p.back:SetText(L.BACK)
	p.rush:SetText(Main.rushWaiting() and L.RUSH_RESUME or L.RUSH)
	p.rush:SetEnabled(Main.rushReady())
	p.start:ClearAllPoints()
	p.rush:ClearAllPoints()
	p.back:ClearAllPoints()
	local world = ns.Driver.getWorld()
	if world then
		p.start:SetWidth(THIRD_W)
		p.rush:SetWidth(THIRD_W)
		p.back:SetWidth(THIRD_W)
		p.start:SetPoint("TOP", p.ult, "BOTTOM", -(THIRD_W + BESIDE_GAP), -START_GAP)
		p.rush:SetPoint("TOP", p.ult, "BOTTOM", 0, -START_GAP)
		p.back:SetPoint("TOP", p.ult, "BOTTOM", THIRD_W + BESIDE_GAP, -START_GAP)
		p.back:Show()
	else
		p.start:SetWidth(BESIDE_W)
		p.rush:SetWidth(BESIDE_W)
		p.start:SetPoint("TOP", p.ult, "BOTTOM", -(BESIDE_W + BESIDE_GAP) / 2, -START_GAP)
		p.rush:SetPoint("TOP", p.ult, "BOTTOM", (BESIDE_W + BESIDE_GAP) / 2, -START_GAP)
		p.back:Hide()
	end
	local tiles = ns.Menu.drawGrid(p.grid)
	p.kkBase = max(H + p.kkExtra, GRID_TOP + p.kkExtra + ns.Menu.gridHeight(tiles) + GRID_BOTTOM)
	placeFigure(p)
	-- A run in progress keeps its class, so no other is offered meanwhile.
	if spec and profile and not Main.runInProgress() and #Main.classes() > 1 then
		p.prevClass:Show()
		p.nextClass:Show()
	else
		p.prevClass:Hide()
		p.nextClass:Hide()
	end
	if not spec or not profile then
		p.class:SetText("")
		p.levelText:SetText("")
		p.affixes:SetText("")
		p.best:SetText("")
		p.ult:SetText("")
		p.hint:SetText(L.NO_SIM)
		if p.outfit then
			p.outfit:SetText("")
			p.prevOutfit:Disable()
			p.nextOutfit:Disable()
		end
		p.down:Disable()
		p.up:Disable()
		p.start:Disable()
		return
	end
	local c = P.class(profile, class)
	local level = Main.level()
	p.class:SetText(L["CLASS_" .. class])
	if p.figure then
		ns.MenuHero.show(class)
	end
	if p.outfit then
		local Outfit = ns.Outfit
		p.outfit:SetText(string.format(L.OUTFIT_FMT, Outfit.name(Outfit.chosen(class), ns.Api.playerFaction())))
		local open = 0
		for i = 1, Outfit.list(class, outfitFit) do
			if Outfit.unlocked(outfitFit[i]) then
				open = open + 1
			end
		end
		p.prevOutfit:SetEnabled(open > 0)
		p.nextOutfit:SetEnabled(open > 0)
	end
	p.levelText:SetText(string.format(L.LEVEL_FMT, level))
	p.down:SetEnabled(level > 1)
	p.up:SetEnabled(level < c.unlocked)
	p.affixes:SetText(Main.affixSetupText(spec, level))
	if c.best > 0 then
		p.best:SetText(string.format(L.BEST_FMT, c.best))
	else
		p.best:SetText(L.NO_BEST)
	end
	local h = P.header(spec, profile, class, level, 1)
	if h.ult > 0 then
		p.ult:SetText(string.format(L.ULTIMATE_FMT, L["NODE_" .. class .. "_" .. h.ult]))
	elseif c.ult > 0 then
		p.ult:SetText(string.format(L.ULTIMATE_CAPPED_FMT, L["NODE_" .. class .. "_" .. c.ult]))
	else
		p.ult:SetText(L.NO_ULTIMATE)
	end
	p.start:SetEnabled(Main.simReady())
	if Main.restoreFailed then
		p.hint:SetText(L.RESTORE_KEPT)
	elseif world then
		p.hint:SetText(Main.canEndless(world) and L.WON_RUN_HINT or L.NEW_RUN_HINT)
	else
		p.hint:SetText("")
	end
end

---------------------------------------------------------------------------
-- Talents: the class tree and The Keep on one screen. The tree sits left
-- of a divider and The Keep in a column right of it, each with its own
-- head, points line and Respec; Back sits in a strip under both. Buying
-- and respec during a run change the profile only: the run keeps its
-- header, and every tooltip here says so.

-- Adds the next-run line to lines while a run is in progress.
local function nextRun(lines)
	if ns.Main.runInProgress() then
		lines[#lines + 1] = line(ns.L.NEXT_RUN, BAD)
	end
	return lines
end

-- A centred line of fixed width from x left to x right, its top at y.
local function boxLine(p, font, left, right, y)
	local f = cardLine(p, font)
	f:SetJustifyH("CENTER")
	f:SetPoint("TOPLEFT", p, "TOP", left, y)
	f:SetPoint("TOPRIGHT", p, "TOP", right, y)
	return f
end

local function nodeTooltip(b)
	local L, Main, P = ns.L, ns.Main, ns.Sim.Progress
	local spec, profile, class = Main.spec(), Main.profile(), Main.class()
	local i = b.kkNode
	local node = spec.nodes[i]
	local key = nodeKey(class, node)
	local c = P.class(profile, class)
	local lines = { line(L[key .. "_FACE"], WHITE), line(string.format(L.NODE_COST_FMT, node.cost), GREY) }
	local why = P.whyNot(spec, profile, class, i)
	if why == "owned" then
		if node.ultimate > 0 then
			lines[3] = c.ult == node.id and line(L.NODE_CHOSEN, BORDER_CHOSEN) or line(L.NODE_CHOOSE, GOOD)
		else
			lines[3] = line(L.NODE_OWNED, GOLD)
		end
		if not b.kkActive then
			lines[4] = line(string.format(L.NODE_IDLE_FMT, Main.level()), BAD)
		end
	elseif why == "after" then
		lines[3] = line(L.NODE_AFTER, BAD)
	elseif why == "points" then
		lines[3] = line(L.NODE_POINTS, BAD)
	else
		lines[3] = line(L.NODE_BUY, GOOD)
	end
	showTooltip(b, L[key], nextRun(lines))
end

local function onNodeClick(self)
	Panels.clickNode(self.kkNode)
	nodeTooltip(self)
end

-- The ranks of Keep node i that a run at the selected level takes, and
-- that level.
local function keepUsed(spec, profile, i)
	local Main = ns.Main
	local level = Main.level()
	return ns.Sim.Progress.header(spec, profile, Main.class(), level, 1).keep[i], level
end

local function keepTooltip(b)
	local L, Main, P = ns.L, ns.Main, ns.Sim.Progress
	local spec, profile = Main.spec(), Main.profile()
	local i = b.kkNode
	local k = spec.keep[i]
	local key = "KEEP_" .. k.id
	local rank = P.keepRank(spec, profile, i)
	local used, level = keepUsed(spec, profile, i)
	local lines = {
		line(L[key .. "_FACE"], WHITE),
		line(string.format(L.KEEP_COST_FMT, k.cost), GREY),
		line(string.format(L.KEEP_RANK_TIP_FMT, rank, k.ranks), GOLD),
	}
	local why = P.whyNotKeep(spec, profile, i)
	if why == "max" then
		lines[4] = line(L.KEEP_MAX, GOLD)
	elseif why == "points" then
		lines[4] = line(L.NODE_POINTS, BAD)
	else
		lines[4] = line(L.KEEP_BUY, GOOD)
	end
	if used < rank then
		lines[#lines + 1] = line(string.format(L.KEEP_IDLE_TIP_FMT, used), BAD)
	end
	local _, _, top = P.keepPoints(spec, profile)
	lines[#lines + 1] = line(string.format(L.KEEP_CAP_TIP_FMT, level, spec.pointsPerLevel * max(top, level)), GREY)
	showTooltip(b, L[key], nextRun(lines))
end

local function onKeepClick(self)
	Panels.clickKeep(self.kkNode)
	keepTooltip(self)
end

local function respecTreeTooltip(b)
	local L = ns.L
	local lines = { line(string.format(L.RESPEC_TREE_TIP_FMT, L["CLASS_" .. ns.Main.class()]), WHITE) }
	showTooltip(b, L.RESPEC_TREE, nextRun(lines))
end

local function respecKeepTooltip(b)
	local L = ns.L
	showTooltip(b, L.RESPEC_KEEP, nextRun({ line(L.RESPEC_KEEP_TIP, BAD) }))
end

-- A Respec button of width w at the strip's corner point (BOTTOMLEFT or
-- BOTTOMRIGHT, x in from the side): refund runs the refund, tooltip shows
-- what it refunds.
local function respecButton(p, w, point, x, refund, tooltip)
	local b = button(p, w, function(self)
		local profile = ns.Main.profile()
		if profile then
			refund(profile)
		end
		Panels.refresh()
		tooltip(self)
	end)
	b:SetPoint(point, p, point, x, 6)
	b:SetScript("OnEnter", tooltip)
	b:SetScript("OnLeave", hideTooltip)
	return b
end

local function buildTalents(p)
	p.className = label(p, "GameFontNormal")
	p.className:SetPoint("TOP", p, "TOP", TREE_X, -30)
	p.treePoints = boxLine(p, "GameFontHighlightSmall", TREE_LEFT, TREE_RIGHT, -44)
	p.heads = {}
	for b = 1, 3 do
		local x = TREE_X + (b - 2) * BRANCH_STEP
		p.heads[b] = boxLine(p, "GameFontNormalSmall", x - HEAD_HALF, x + HEAD_HALF, -60)
	end
	p.nodes = {}
	p.divider = p:CreateTexture(nil, "ARTWORK")
	p.divider:SetPoint("TOPLEFT", p, "TOP", DIVIDER_X, DIVIDER_TOP)
	p.divider:SetPoint("BOTTOMRIGHT", p, "TOP", DIVIDER_X + 1, DIVIDER_BOTTOM)
	p.divider:SetColorTexture(0.5, 0.5, 0.5, 0.5)
	p.keepTitle = label(p, "GameFontNormal")
	p.keepTitle:SetPoint("TOP", p, "TOP", KEEP_X, -30)
	p.keepFree = boxLine(p, "GameFontHighlightSmall", KEEP_LEFT, KEEP_RIGHT, -44)
	p.keepHint = boxLine(p, "GameFontDisableSmall", KEEP_LEFT, KEEP_RIGHT, -56)
	p.keepIcons = {}
	p.respecTree = respecButton(p, 100, "BOTTOMLEFT", 4, function(profile)
		ns.Sim.Progress.respec(profile, ns.Main.class())
	end, respecTreeTooltip)
	p.respecKeep = respecButton(p, 90, "BOTTOMRIGHT", -4, function(profile)
		ns.Sim.Progress.respecKeep(profile)
	end, respecKeepTooltip)
end

-- Lays the icons out once per spec, the spec kept once they are all laid
-- out. The tree: a column per branch in tree order, and the nodes of no
-- branch in a row under the deepest column. The Keep: one column of up to
-- KEEP_COLUMN nodes, two to a row beyond.
local function layoutTalents(p, spec)
	if p.kkSpec == spec then
		return
	end
	local count = { [0] = 0, 0, 0, 0 }
	local deepest = 0
	for i = 1, spec.nodeN do
		local branch = spec.nodes[i].branch
		count[branch] = count[branch] + 1
		if branch > 0 and count[branch] > deepest then
			deepest = count[branch]
		end
	end
	local loose = count[0]
	count = { [0] = 0, 0, 0, 0 }
	for i = 1, spec.nodeN do
		local b = p.nodes[i]
		if not b then
			b = iconButton(p, ICON)
			b:SetScript("OnClick", onNodeClick)
			b:SetScript("OnEnter", nodeTooltip)
			p.nodes[i] = b
		end
		local branch = spec.nodes[i].branch
		count[branch] = count[branch] + 1
		b:ClearAllPoints()
		if branch > 0 then
			b:SetPoint("TOP", p, "TOP", TREE_X + (branch - 2) * BRANCH_STEP, FIRST_ROW - (count[branch] - 1) * ROW)
		else
			local x = TREE_X + (count[0] - 1 - (loose - 1) / 2) * (ICON + 14)
			b:SetPoint("TOP", p, "TOP", x, FIRST_ROW - deepest * ROW - 4)
		end
		b.kkNode = i
		b:Show()
	end
	for i = spec.nodeN + 1, #p.nodes do
		p.nodes[i]:Hide()
	end
	local n = spec.keepN
	for j = 1, n do
		local b = p.keepIcons[j]
		if not b then
			b = iconButton(p, ICON)
			b:SetScript("OnClick", onKeepClick)
			b:SetScript("OnEnter", keepTooltip)
			p.keepIcons[j] = b
		end
		b:ClearAllPoints()
		if n <= KEEP_COLUMN then
			b:SetPoint("TOP", p, "TOP", KEEP_X, FIRST_ROW - (j - 1) * ROW)
		else
			local x = j % 2 == 1 and KEEP_X - KEEP_PAIR or KEEP_X + KEEP_PAIR
			b:SetPoint("TOP", p, "TOP", x, FIRST_ROW - floor((j - 1) / 2) * ROW)
		end
		b.kkNode = j
		b:Show()
	end
	for j = n + 1, #p.keepIcons do
		p.keepIcons[j]:Hide()
	end
	p.kkSpec = spec
end

-- A Keep icon's border: idle when the selected level takes fewer ranks
-- than are bought, then owned at full ranks, open while a rank can be
-- bought, shut otherwise.
local function keepBorder(why, rank, used)
	if used < rank then
		return BORDER_IDLE
	elseif why == "max" then
		return BORDER_OWNED
	elseif why == nil then
		return BORDER_OPEN
	end
	return BORDER_SHUT
end

local function refreshTalents(p)
	local L, Main, P = ns.L, ns.Main, ns.Sim.Progress
	local spec, profile, class = Main.spec(), Main.profile(), Main.class()
	p.keepTitle:SetText(L.THE_KEEP)
	p.keepHint:SetText(L.KEEP_HINT)
	p.respecTree:SetText(L.RESPEC_TREE)
	p.respecKeep:SetText(L.RESPEC_KEEP)
	if not spec or not profile then
		p.respecTree:Disable()
		p.respecKeep:Disable()
		return
	end
	layoutTalents(p, spec)
	local c = P.class(profile, class)
	local level = Main.level()
	local h = P.header(spec, profile, class, level, 1)
	p.className:SetText(L["CLASS_" .. class])
	local earned, spent = P.points(spec, profile, class)
	p.treePoints:SetText(string.format(L.TALENT_POINTS_FMT, earned - spent, spec.pointsPerLevel * level, level))
	for b = 1, 3 do
		p.heads[b]:SetText(L["BRANCH_" .. class .. "_" .. b])
	end
	local hasBit = ns.Sim.Int.hasBit
	for i = 1, spec.nodeN do
		local b, node = p.nodes[i], spec.nodes[i]
		b.icon:SetTexture(spec.cards[node.card].icon)
		b.corner:SetText(tostring(node.cost))
		b.kkActive = hasBit(h.nodes, node.bit)
		local why = P.whyNot(spec, profile, class, i)
		if why == "owned" then
			b.icon:SetDesaturated(false)
			if node.ultimate > 0 and c.ult == node.id then
				setBorder(b, BORDER_CHOSEN)
			elseif b.kkActive then
				setBorder(b, BORDER_OWNED)
			else
				setBorder(b, BORDER_IDLE)
			end
		else
			b.icon:SetDesaturated(true)
			setBorder(b, why == nil and BORDER_OPEN or BORDER_SHUT)
		end
	end
	p.respecTree:SetEnabled(c.nodes > 0)
	local kEarned, kSpent = P.keepPoints(spec, profile)
	p.keepFree:SetText(string.format(L.KEEP_FREE_FMT, kEarned - kSpent))
	for i = 1, spec.keepN do
		local b, k = p.keepIcons[i], spec.keep[i]
		local rank = P.keepRank(spec, profile, i)
		b.icon:SetTexture(spec.cards[k.card].icon)
		b.icon:SetDesaturated(rank == 0)
		b.corner:SetText(string.format("%.0f/%.0f", rank, k.ranks))
		setBorder(b, keepBorder(P.whyNotKeep(spec, profile, i), rank, h.keep[i]))
	end
	p.respecKeep:SetEnabled(kSpent > 0)
end

-- Buys node i, or chooses it when it is an owned ultimate.
function Panels.clickNode(i)
	local Main, P = ns.Main, ns.Sim.Progress
	local spec, profile, class = Main.spec(), Main.profile(), Main.class()
	if not spec or not profile then
		return
	end
	local why = P.whyNot(spec, profile, class, i)
	if why == "owned" then
		P.chooseUltimate(spec, profile, class, spec.nodes[i].id)
	elseif why == nil then
		P.buy(spec, profile, class, i)
	end
	Panels.refresh()
end

-- Buys a rank of Keep node i.
function Panels.clickKeep(i)
	local Main = ns.Main
	local spec, profile = Main.spec(), Main.profile()
	if not spec or not profile then
		return
	end
	ns.Sim.Progress.buyKeep(spec, profile, i)
	Main.weighPurchase()
	Panels.refresh()
end

---------------------------------------------------------------------------
-- The draft. Refresh and Banish sit either side of Skip in a wave draft.
-- Refresh queues its input at once; Banish arms first, and the next offer
-- clicked is banished. Banish, Cancel (Skip's label while armed), Refresh,
-- a right click, the panels hiding or a redraw that finds the draft moved
-- on disarms it. An input queueInput refuses changes nothing.

local refreshDraft
-- The armed Banish: { world, draft number, Banishes left } when armed.
local armed
-- Until when clicks on the draft queue nothing, in Api.time seconds.
local busyUntil = 0

local function redraw()
	refreshDraft(frames.draft)
end

-- Whether clicks on the draft queue nothing now: an input waits for the
-- next step, or a Refresh or a Banish was queued, or a click disarmed
-- Banish, under BUSY_SECONDS ago.
local function busy(world)
	return world.queue.n > 0 or ns.Api.time() < busyUntil
end

local function lockClicks()
	busyUntil = ns.Api.time() + BUSY_SECONDS
end

local function disarmClick()
	armed = nil
	lockClicks()
end

-- The first Keep node of spec that gives uses of kind ("refresh" or
-- "banish"), or nil.
local function useNode(spec, kind)
	for i = 1, spec.keepN do
		if spec.keep[i][kind] > 0 then
			return spec.keep[i]
		end
	end
end

-- Whether the profile owns a rank of a Keep node that gives uses of kind.
local function ownsUses(spec, kind)
	local profile = ns.Main.profile()
	if not profile then
		return false
	end
	for i = 1, spec.keepN do
		if spec.keep[i][kind] > 0 and ns.Sim.Progress.keepRank(spec, profile, i) > 0 then
			return true
		end
	end
	return false
end

-- How the button of kind shows in world's draft, and why it is greyed:
-- "hidden"; "grey" with the reason (none for Refresh while Banish is
-- armed); or "use". While Banish is armed, a click on Refresh disarms it
-- whatever Refresh shows.
local function useState(world, kind)
	local L, d, spec = ns.L, world.draft, world.spec
	if d.open ~= 1 or d.n == 0 then
		return "hidden"
	end
	local refresh, banish = ns.Sim.draftUses(spec, world.header)
	local uses = refresh
	if kind == "banish" then
		uses = banish
	end
	if uses == 0 then
		if ownsUses(spec, kind) then
			return "grey", L.USES_IDLE
		end
		return "hidden"
	end
	if d[kind] <= 0 then
		return "grey", L.USES_NONE
	end
	if kind == "refresh" then
		if not ns.Sim.Draft.canRefresh(world) then
			return "grey", L.REFRESH_SHORT
		end
		if armed then
			return "grey"
		end
	elseif d.offerN == 0 then
		return "grey", L.BANISH_NONE
	end
	return "use"
end

-- What a use does, then the uses left or why none can be spent, and how
-- to stop an armed Banish.
local function useTooltip(b)
	local L = ns.L
	local world = ns.Driver.getWorld()
	if not world or not b.kkKey then
		return
	end
	local lines = {}
	if b.kkKind == "refresh" then
		lines[1] = line(L.REFRESH_TIP, WHITE)
	else
		lines[1] = line(L.BANISH_TIP, WHITE)
		lines[2] = line(L.BANISH_HOW, GREY)
	end
	if b.kkReason then
		lines[#lines + 1] = line(b.kkReason, BAD)
	else
		lines[#lines + 1] = line(string.format(L.USES_LEFT_FMT, world.draft[b.kkKind]), GOLD)
	end
	if b.kkKind == "banish" and armed then
		lines[#lines + 1] = line(L.BANISH_CANCEL, BAD)
	end
	showTooltip(b, L[b.kkKey], lines)
end

local function onRefreshClick()
	local world = ns.Driver.getWorld()
	if not world or busy(world) then
		return
	end
	if armed then
		disarmClick()
	elseif useState(world, "refresh") == "use" then
		if ns.Sim.queueInput(world, "refresh") then
			lockClicks()
		end
	else
		return
	end
	redraw()
end

local function onBanishClick(_, mouse)
	local world = ns.Driver.getWorld()
	if not world or busy(world) then
		return
	end
	if armed then
		disarmClick()
	elseif mouse ~= "RightButton" and useState(world, "banish") == "use" then
		local d = world.draft
		armed = { world = world, draft = d.n, left = d.banish }
	else
		return
	end
	redraw()
end

-- A left click picks the offer, or banishes it while Banish is armed; a
-- right click disarms and never picks.
local function onOfferClick(self, mouse)
	local world = ns.Driver.getWorld()
	if not world or busy(world) then
		return
	end
	if mouse == "RightButton" then
		if armed then
			disarmClick()
			redraw()
		end
	elseif armed then
		if ns.Sim.queueInput(world, "banish", self.kkOffer) then
			armed = nil
			lockClicks()
		end
		redraw()
	else
		Panels.pick(self.kkOffer)
	end
end

local function onSkipClick()
	local world = ns.Driver.getWorld()
	if not armed then
		Panels.pick(0)
	elseif world and not busy(world) then
		disarmClick()
		redraw()
	end
end

-- The card's full name where its name shortens it, then its face and note,
-- each in full, and what a Banish would do to it while Banish is armed.
local function onOfferEnter(self)
	if not self.kkTitle then
		return
	end
	local lines = {}
	for i = 1, #self.kkLines do
		lines[i] = line(self.kkLines[i], i == self.kkNoteLine and GREY or WHITE)
	end
	if armed then
		if self.kkRank > 0 then
			lines[#lines + 1] = line(ns.L.BANISH_RANK, BAD)
		else
			lines[#lines + 1] = line(ns.L.BANISH_OFFER, BAD)
		end
	end
	showTooltip(self, self.kkTitle, lines)
end

local function useButton(p, kind, onClick)
	local b = iconButton(p, USE_ICON)
	b.kkKind = kind
	b:SetScript("OnClick", onClick)
	b:SetScript("OnEnter", useTooltip)
	b:Hide()
	return b
end

-- Shows the button of kind as useState says, with the uses left in its
-- corner.
local function showUse(b, world, kind)
	local state, reason = useState(world, kind)
	b.kkReason = reason
	if state == "hidden" then
		b.kkKey = nil
		b:Hide()
		return
	end
	local spec = world.spec
	local k = useNode(spec, kind)
	b.kkKey = "KEEP_" .. k.id
	b.icon:SetTexture(spec.cards[k.card].icon)
	b.icon:SetDesaturated(state ~= "use")
	b.corner:SetText(string.format("%.0f", world.draft[kind]))
	if state ~= "use" then
		setBorder(b, BORDER_SHUT)
	elseif kind == "banish" and armed then
		setBorder(b, BORDER_BANISH)
	else
		setBorder(b, BORDER_SPELL)
	end
	b:Show()
end

local function offerBorder(card, rank, D)
	if rank > 0 then
		return BORDER_RANK
	elseif card.kind == D.CARD_TALENT then
		return BORDER_TALENT
	elseif card.kind == D.CARD_STAT then
		return BORDER_STAT
	end
	return BORDER_SPELL
end

-- A card's note, a line under its face (the race of a racial card), or
-- nil for a card without one. key: the locale key the card reads by
-- (Labels.cardKey; CARD_<id> when nil).
function Panels.cardNote(id, key)
	return rawget(ns.L, (key or "CARD_" .. id) .. "_NOTE")
end

-- What an offer of card c shows and its tooltip says: its second line, its
-- third line (nil: none), the tooltip's lines and which of them is the
-- note. A card for a taken slot gives its numbers, the note's too, at the
-- rank the slot keeps and says what it replaces.
local function cardText(world, c, key, id)
	local note = Panels.cardNote(id, key)
	local replaced, rank = ns.Ranks.replaces(world, c)
	local face = ns.L[key .. "_FACE"]
	if replaced then
		face = ns.Ranks.faceAt(world, c, rank, key)
		note = note and ns.Ranks.noteAt(world, c, rank, key, note)
	end
	local tip = { face }
	local noteLine
	if note then
		noteLine = 2
		tip[2] = note
	end
	if replaced then
		tip[#tip + 1] = replaced
	end
	return face, replaced or note, tip, noteLine
end

-- The same for the Rank card that raises card c to rank: what grows, then
-- the spell's share of the run's damage, or its note, with its numbers at
-- rank, while there is none.
local function rankText(world, c, rank, key, id)
	local L, Ranks = ns.L, ns.Ranks
	local note = Panels.cardNote(id, key)
	note = note and Ranks.noteAt(world, c, rank, key, note)
	local face = Ranks.line(world, c, rank, key) or L[key .. "_FACE"]
	local tip = { face }
	for _, spent in ipairs(Ranks.spent(world, c, rank, key)) do
		tip[#tip + 1] = spent
	end
	tip[#tip + 1] = Ranks.damage(world, c, rank, key)
	for _, other in ipairs(Ranks.others(world, c, rank, key)) do
		tip[#tip + 1] = other
	end
	tip[#tip + 1] = L.RANK_NOTHING_ELSE
	local noteLine
	if note then
		noteLine = #tip + 1
		tip[noteLine] = note
	end
	return face, Ranks.share(world, c, key) or note, tip, noteLine
end

local function buildDraft(parent)
	local p = panel(parent, "draft", DRAFT_W)
	p.title = label(p, "GameFontNormalLarge")
	p.title:SetPoint("TOP", p, "TOP", 0, -12)
	-- The run's threat, on the starter draft only, between the title and
	-- the second line, which then holds the threat's answer
	-- (stackDraft).
	p.threat = label(p, "GameFontNormalOutline")
	p.threat:SetPoint("TOP", p.title, "BOTTOM", 0, -3)
	local rgb = ns.RunThreat.RGB
	p.threat:SetTextColor(rgb[1], rgb[2], rgb[3])
	p.threat:Hide()
	p.sub = label(p)
	p.sub:SetPoint("TOP", p.title, "BOTTOM", 0, -3)
	-- The run's affixes, on the starter draft only.
	p.affixes = label(p, "GameFontNormalSmall")
	p.affixes:SetPoint("TOP", p.sub, "BOTTOM", 0, -2)
	p.kkThreat = false
	p.offers = {}
	for i = 1, 4 do
		local b = CreateFrame("Button", nil, p)
		b:SetSize(DRAFT_W - 16, 50)
		b:SetPoint("TOP", p, "TOP", 0, -OFFER_TOP - (i - 1) * OFFER_STEP)
		b.border = b:CreateTexture(nil, "BACKGROUND", nil, -1)
		b.border:SetPoint("TOPLEFT", b, "TOPLEFT", -2, 2)
		b.border:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 2, -2)
		local bg = b:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints(b)
		bg:SetColorTexture(0.16, 0.14, 0.11, 0.95)
		b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetSize(40, 40)
		b.icon:SetPoint("LEFT", b, "LEFT", 5, 0)
		b.name = cardLine(b, "GameFontNormal")
		b.name:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 8, -2)
		b.name:SetPoint("RIGHT", b, "RIGHT", -6, 0)
		b.face = cardLine(b)
		b.face:SetPoint("TOPLEFT", b.name, "BOTTOMLEFT", 0, -4)
		b.face:SetPoint("RIGHT", b, "RIGHT", -6, 0)
		b.note = cardLine(b, "GameFontDisableSmall")
		b.note:SetPoint("TOPLEFT", b.face, "BOTTOMLEFT", 0, -1)
		b.note:SetPoint("RIGHT", b, "RIGHT", -6, 0)
		b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		b:SetScript("OnClick", onOfferClick)
		b:SetScript("OnEnter", onOfferEnter)
		b:SetScript("OnLeave", hideTooltip)
		p.offers[i] = b
	end
	p.skip = button(p, 170, onSkipClick)
	p.refresh = useButton(p, "refresh", onRefreshClick)
	p.refresh:SetPoint("RIGHT", p.skip, "LEFT", -USE_GAP, 0)
	p.banish = useButton(p, "banish", onBanishClick)
	p.banish:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	p.banish:SetPoint("LEFT", p.skip, "RIGHT", USE_GAP, 0)
end

-- Whether b is one of the draft panel p's offers or use buttons.
local function draftOwner(p, b)
	if b == p.refresh or b == p.banish then
		return true
	end
	for i = 1, #p.offers do
		if b == p.offers[i] then
			return true
		end
	end
	return false
end

-- The Skip button's label for a Skip that restores bp basis points of
-- the tower's health: plain Skip with no heal, else the heal in whole
-- percent, rounded half up and at least 1%, so that a small heal never
-- reads 0%.
function Panels.skipLabel(bp)
	local L = ns.L
	if bp <= 0 then
		return L.SKIP
	end
	return string.format(L.SKIP_FMT, math.max(1, math.floor((bp + 50) / 100)))
end

-- Lays draft panel p out with the threat's line above the second line,
-- or the second line under the title, and the offers below either; only
-- when that changes.
local function stackDraft(p, threat)
	if p.kkThreat == threat then
		return
	end
	p.kkThreat = threat
	p.sub:ClearAllPoints()
	if threat then
		p.threat:Show()
		p.sub:SetPoint("TOP", p.threat, "BOTTOM", 0, -2)
	else
		p.threat:Hide()
		p.sub:SetPoint("TOP", p.title, "BOTTOM", 0, -3)
	end
	local top = threat and STARTER_TOP or OFFER_TOP
	for i = 1, #p.offers do
		p.offers[i]:SetPoint("TOP", p, "TOP", 0, -top - (i - 1) * OFFER_STEP)
	end
end

function refreshDraft(p)
	local L = ns.L
	local world = ns.Driver.getWorld()
	if not world then
		return
	end
	local d, spec = world.draft, world.spec
	if armed and (armed.world ~= world or armed.draft ~= d.n or armed.left ~= d.banish or d.open ~= 1) then
		armed = nil
	end
	if d.n == 0 then
		-- A run of content that draws family pairs names its pair as the
		-- title (Content.pairLines); a run with a threat names it under
		-- the title and its answer on the second line, in its pair's own
		-- words where the pair has them.
		local lines = spec.pairN > 1 and ns.Content.pairLines and ns.Content.pairLines[world.pair] or nil
		p.title:SetText(lines and L[lines.title] or L.DRAFT_STARTER)
		local Threat = ns.RunThreat
		local id = Threat.idOf(world)
		stackDraft(p, id ~= nil)
		if id then
			p.threat:SetText(Threat.line(id))
			p.sub:SetText(L["THREAT_ANSWER_" .. id])
		else
			p.sub:SetText(L.DRAFT_STARTER_HINT)
		end
		local names = ns.Main.affixNames(spec, world.header.keystone)
		p.affixes:SetText(names and string.format(L.AFFIX_LINE_FMT, world.header.keystone, names) or "")
	else
		stackDraft(p, false)
		p.affixes:SetText("")
		p.title:SetText(d.n == spec.rareDraft and L.DRAFT_RARE or L.DRAFT_TITLE)
		if world.endless then
			p.sub:SetText(string.format(L.DRAFT_ENDLESS_FMT, d.n))
		else
			p.sub:SetText(string.format(L.DRAFT_AFTER_FMT, d.n, spec.waveN))
		end
	end
	if armed then
		p.sub:SetText(L.BANISH_PICK)
		p.sub:SetTextColor(BAD[1], BAD[2], BAD[3])
	else
		p.sub:SetTextColor(WHITE[1], WHITE[2], WHITE[3])
	end
	local waiting = p.kkWorld == world and p.kkPicked == d.n
	local last
	for i = 1, #p.offers do
		local b = p.offers[i]
		if i <= d.offerN then
			local card, rank = spec.cards[d.card[i]], d.rank[i]
			-- The card's own strings and icon, or its look's while that is on.
			local key, icon = ns.Labels.cardKey(spec, world.header.class, world.card.picks, d.card[i])
			local name = L[key]
			local title = rawget(L, key .. "_TIP") or name
			b.kkOffer = i
			b.icon:SetTexture(icon)
			local color, face, third, tip, noteLine = RARITY[1], nil, nil, nil, nil
			if rank > 0 then
				b.name:SetText(name .. " " .. ROMAN[rank])
				title = title .. " " .. ROMAN[rank]
				face, third, tip, noteLine = rankText(world, d.card[i], rank, key, card.id)
			else
				b.name:SetText(name)
				color = RARITY[card.rarity] or color
				face, third, tip, noteLine = cardText(world, d.card[i], key, card.id)
			end
			b.face:SetText(face)
			b.name:SetTextColor(color[1], color[2], color[3])
			setBorder(b, armed and BORDER_BANISH or offerBorder(card, rank, ns.Sim.Defs))
			b.kkTitle, b.kkLines, b.kkNoteLine, b.kkRank = title, tip, noteLine, rank
			if third then
				b.note:SetText(third)
				b.note:Show()
			else
				b.note:Hide()
			end
			b:SetEnabled(not waiting)
			b:Show()
			last = b
		else
			b:Hide()
		end
	end
	p.skip:ClearAllPoints()
	if last then
		p.skip:SetPoint("TOP", last, "BOTTOM", 0, -8)
	else
		p.skip:SetPoint("TOP", p.sub, "BOTTOM", 0, -24)
	end
	if ns.Sim.Draft.canPick(world, 0) then
		p.skip:SetText(armed and L.CANCEL or Panels.skipLabel(spec.skipHealBp))
		p.skip:SetEnabled(not waiting)
		p.skip:Show()
	else
		p.skip:Hide()
	end
	showUse(p.refresh, world, "refresh")
	showUse(p.banish, world, "banish")
	-- The tooltip under the pointer follows what its owner shows now.
	if tipOwner and draftOwner(p, tipOwner) then
		if not tipOwner:IsShown() then
			hideTooltip(tipOwner)
		elseif tipOwner == p.refresh or tipOwner == p.banish then
			useTooltip(tipOwner)
		else
			onOfferEnter(tipOwner)
		end
	end
end

-- Offer i, or 0 for Skip. The next tick applies it and closes the draft;
-- until then the offers stay disabled. Clicks wait while the draft is
-- busy.
function Panels.pick(i)
	local world = ns.Driver.getWorld()
	local p = frames.draft
	if not world or busy(world) or (p.kkWorld == world and p.kkPicked == world.draft.n) then
		return
	end
	if ns.Sim.queueInput(world, "pick", i) then
		p.kkWorld = world
		p.kkPicked = world.draft.n
		refreshDraft(p)
	end
end

---------------------------------------------------------------------------
-- Leaderboard: the player's own records, one row a class (its best win
-- and what playing that run again found, then its best Endless run in
-- the colour of what playing that one again found), ranked as
-- Leaderboard.rows ranks them, then the last runs played. Where the
-- shared scores exist (Friends.available), three tabs over the rows turn
-- to the player's best and each friend's, in the same columns, or to the
-- guild's (Leaderboard.guildRows), a page at a time with each member's
-- class in the replay's column. While the panel shows, its OnUpdate runs
-- the verifier (UI/Leaderboard.lua) and the friends' exchange
-- (UI/Friends.lua), and refreshes the rows when a verdict, a percent or a
-- shared score changed. Hovering a row explains its states.

-- In units from the panel's top left: the columns' left edges, the rows'
-- tops and steps. Each column is as wide as its longest text at the
-- cards' 10 px (the test client's measure): a class's name up to 12
-- characters, "+1000", "Not checked yet" and "+1000 w50". Up to ten
-- classes' rows end above the recent runs' head, and the fifth recent
-- run ends above Back.
local RECORD_LEFT, RECORD_RIGHT = 16, 264
local RECORD_KEY_X, RECORD_STATE_X, RECORD_ENDLESS_X = 80, 112, 196
local HEAD_Y, RECORD_TOP, RECORD_STEP = -52, -66, 14
local RECENT_HEAD_Y, RECENT_TOP, RECENT_STEP = -212, -226, 12
-- The tabs take TABS_ROOM under the title, which the panel grows by. The
-- Friends page has the recent runs' room too: FRIEND_ROWS rows, then its
-- line, which also stands alone where the rows would when there is none.
-- The Guild page has Guildpage.ROWS rows, then the player's rank and the page
-- arrows on one line at Guildpage.FOOT_Y.
local TABS_ROOM, RECORD_TAB_W, RECORD_TAB_H, RECORD_TAB_GAP, RECORD_TAB_Y = 20, 70, 18, 4, -32
local FRIEND_ROWS, FRIEND_LINE_GAP = 13, 8
-- One table: the file is at Lua 5.1's limit of 200 locals.
local Guildpage = { ROWS = 12, FOOT_Y = -240, ARROW_W = 22, COUNT_W = 40, SHARE_Y = -116, SHARE_W = 160 }
local RECORD_COLOUR = {
	verified = GOOD, checking = GOLD, waiting = GREY, differs = BAD, older = GREY, unkept = GREY, nowin = GREY,
}
local RECORD_TEXT = {
	verified = "RECORD_VERIFIED", waiting = "RECORD_WAITING", differs = "RECORD_DIFFERS", older = "RECORD_OLDER",
	unkept = "RECORD_UNKEPT", nowin = "RECORD_NO_WIN",
}
local RECORD_TIP = {
	verified = "RECORD_VERIFIED_TIP", checking = "RECORD_CHECKING_TIP", waiting = "RECORD_WAITING_TIP",
	differs = "RECORD_DIFFERS_TIP", unkept = "RECORD_UNKEPT_TIP", nowin = "RECORD_NOWIN_TIP",
}

-- The same states, of a run a friend sent.
local FRIEND_TIP = {
	verified = "FRIENDS_VERIFIED_TIP", checking = "FRIENDS_CHECKING_TIP", waiting = "FRIENDS_WAITING_TIP",
	differs = "FRIENDS_DIFFERS_TIP", nowin = "FRIENDS_NOWIN_TIP",
}

local function className(class)
	return ns.L["CLASS_" .. class] or class
end

local function recordStateText(row)
	local L = ns.L
	if row.state == "checking" then
		return string.format(L.RECORD_CHECKING_FMT, row.percent or 0)
	end
	return L[RECORD_TEXT[row.state]]
end

-- The hovered row of the Guild page: its runs with their classes, and who
-- checked them.
function Guildpage.tooltip(b, row)
	local L = ns.L
	local lines = {}
	if row.class then
		lines[1] = line(string.format(L.FRIENDS_BEST_TIP_FMT, row.keystone, className(row.class)), WHITE)
	end
	if row.older and row.class then
		lines[#lines + 1] = line(string.format(L.GUILD_OLDER_TIP_FMT, row.sim), GREY)
	end
	local e = row.endless
	if e then
		lines[#lines + 1] = line(string.format(L.GUILD_ENDLESS_TIP_FMT, e.keystone, e.wave, className(e.class)), WHITE)
		if e.older then
			lines[#lines + 1] = line(string.format(L.GUILD_OLDER_TIP_FMT, e.sim), GREY)
		end
	end
	lines[#lines + 1] = line(row.name and L.GUILD_SENT_TIP or L.GUILD_YOU_TIP, WHITE)
	showTooltip(b, row.name or L.FRIENDS_YOU, lines)
end

-- The hovered row's state, explained, then its best Endless run's.
local function recordTooltip(b)
	local row = b.kkRow
	if not row then
		return
	end
	if row.page == "guild" then
		Guildpage.tooltip(b, row)
		return
	end
	local L = ns.L
	local lines = {}
	-- A row of the Friends page is a player's, so it names each run's class.
	if row.page and row.class then
		lines[1] = line(string.format(L.FRIENDS_BEST_TIP_FMT, row.keystone, className(row.class)), WHITE)
	end
	if row.state == "older" then
		lines[#lines + 1] = line(string.format(row.name and L.FRIENDS_OLDER_TIP_FMT or L.RECORD_OLDER_TIP_FMT, row.sim or 0),
			WHITE)
	elseif row.page and not row.name and row.state == "nowin" then
		lines[#lines + 1] = line(L.FRIENDS_YOU_NOWIN_TIP, WHITE)
	else
		lines[#lines + 1] = line(L[(row.name and FRIEND_TIP or RECORD_TIP)[row.state]], WHITE)
	end
	local e = row.endless
	if e then
		local text
		if row.page then
			text = string.format(L.FRIENDS_ENDLESS_TIP_FMT, e.keystone, e.wave, className(e.class), recordStateText(e))
		else
			text = string.format(L.RECORD_ENDLESS_TIP_FMT, e.keystone, e.wave, recordStateText(e))
		end
		lines[#lines + 1] = line(text, RECORD_COLOUR[e.state])
	end
	showTooltip(b, row.page and (row.name or L.FRIENDS_YOU) or className(row.class), lines)
end

-- Row i of any page, made on first use: the class, friend or member, the
-- best keystone, its state or class and the best Endless run across one line the
-- pointer can hover.
local function recordRow(p, i)
	local b = p.rows[i]
	if b then
		return b
	end
	local y = RECORD_TOP - p.kkExtra - (i - 1) * RECORD_STEP
	b = CreateFrame("Button", nil, p)
	b:SetPoint("TOPLEFT", p, "TOPLEFT", RECORD_LEFT, y)
	b:SetSize(RECORD_RIGHT - RECORD_LEFT, RECORD_STEP)
	b.name = cardLine(b)
	b.name:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -2)
	b.name:SetWidth(RECORD_KEY_X - RECORD_LEFT - 4)
	b.key = cardLine(b)
	b.key:SetPoint("TOPLEFT", b, "TOPLEFT", RECORD_KEY_X - RECORD_LEFT, -2)
	b.key:SetWidth(RECORD_STATE_X - RECORD_KEY_X - 4)
	b.state = cardLine(b)
	b.state:SetPoint("TOPLEFT", b, "TOPLEFT", RECORD_STATE_X - RECORD_LEFT, -2)
	b.state:SetWidth(RECORD_ENDLESS_X - RECORD_STATE_X - 4)
	b.endless = cardLine(b)
	b.endless:SetPoint("TOPLEFT", b, "TOPLEFT", RECORD_ENDLESS_X - RECORD_LEFT, -2)
	b.endless:SetWidth(RECORD_RIGHT - RECORD_ENDLESS_X)
	b:SetScript("OnEnter", recordTooltip)
	b:SetScript("OnLeave", hideTooltip)
	p.rows[i] = b
	return b
end

-- Shows rows, those past the first shown hidden, each under the name
-- nameOf gives it.
local function showRows(p, rows, shown, nameOf)
	local L = ns.L
	for i = 1, shown do
		local row = rows[i]
		local b = recordRow(p, i)
		b.kkRow = row
		b.name:SetText(nameOf(row))
		b.name:SetTextColor(WHITE[1], WHITE[2], WHITE[3])
		b.key:SetTextColor(WHITE[1], WHITE[2], WHITE[3])
		b.key:SetText(row.keystone > 0 and string.format(L.RECORD_KEY_FMT, row.keystone) or "")
		local c = RECORD_COLOUR[row.state]
		b.state:SetText(recordStateText(row))
		b.state:SetTextColor(c[1], c[2], c[3])
		local e = row.endless
		if e then
			local ec = RECORD_COLOUR[e.state]
			b.endless:SetText(string.format(L.RECORD_ENDLESS_FMT, e.keystone, e.wave))
			b.endless:SetTextColor(ec[1], ec[2], ec[3])
		else
			b.endless:SetText("")
		end
		b:Show()
	end
	for i = shown + 1, #p.rows do
		p.rows[i]:Hide()
	end
end

local function refreshRecent(p)
	local L = ns.L
	p.recentHead:SetText(L.RECENT_RUNS)
	local recent = ns.Leaderboard.recent()
	for i = 1, #p.recent do
		local e = recent[i]
		local text = ""
		if e then
			local name = className(e.class)
			if e.endless then
				text = string.format(L.RECENT_ENDLESS_FMT, name, e.keystone, e.wave)
			elseif e.status == "won" then
				text = string.format(L.RECENT_WON_FMT, name, e.keystone)
			else
				text = string.format(L.RECENT_LOST_FMT, name, e.keystone, e.wave)
			end
		elseif i == 1 then
			text = L.RECENT_NONE
		end
		p.recent[i]:SetText(text)
	end
end

local function rowClass(row)
	return className(row.class)
end

local function rowPlayer(row)
	return row.name or ns.L.FRIENDS_YOU
end

-- The Friends page: the player's row and their friends', then a line for
-- what is missing: the option off, or no friend heard from yet, or the
-- rows past FRIEND_ROWS.
local function refreshFriends(p)
	local L = ns.L
	local on = ns.Friends.isOn()
	local rows = on and ns.Leaderboard.friendRows() or {}
	for _, row in ipairs(rows) do
		row.page = true
	end
	local shown = min(#rows, FRIEND_ROWS)
	showRows(p, rows, shown, rowPlayer)
	local text = ""
	if not on then
		text = L.FRIENDS_OFF
	elseif #rows == 1 then
		text = L.FRIENDS_NONE
	elseif #rows > shown then
		text = string.format(L.FRIENDS_MORE_FMT, #rows - shown)
	end
	p.friendsLine:SetText(text)
	p.friendsLine:SetPoint("TOPLEFT", p, "TOPLEFT", RECORD_LEFT,
		RECORD_TOP - p.kkExtra - shown * RECORD_STEP - (shown > 0 and FRIEND_LINE_GAP or 0))
	return on
end

function Guildpage.ordinal(n)
	local L, last = ns.L, n % 10
	local teen = n % 100 >= 11 and n % 100 <= 13
	local fmt = not teen and (last == 1 and L.GUILD_ORDINAL_1 or last == 2 and L.GUILD_ORDINAL_2
		or last == 3 and L.GUILD_ORDINAL_3) or L.GUILD_ORDINAL_N
	return string.format(fmt, n)
end

function Guildpage.showRow(b, row)
	local L = ns.L
	b.kkRow = row
	b.name:SetText(rowPlayer(row))
	b.key:SetText(row.keystone > 0 and string.format(L.RECORD_KEY_FMT, row.keystone) or "")
	b.state:SetText(row.class and className(row.class) or "")
	local e = row.endless
	b.endless:SetText(e and string.format(L.RECORD_ENDLESS_FMT, e.keystone, e.wave) or "")
	local c = row.older and GREY or WHITE
	for _, f in ipairs({ b.name, b.key, b.state }) do
		f:SetTextColor(c[1], c[2], c[3])
	end
	c = e and e.older and GREY or WHITE
	b.endless:SetTextColor(c[1], c[2], c[3])
	b:Show()
end

-- The Guild page: a page of the ranked members, then the player's rank and
-- the page arrows; or what stands in the way: sharing off, with the button
-- that turns it on, no guild, or nobody heard yet.
function Guildpage.refresh(p)
	local L = ns.L
	local on = ns.Guild.isOn()
	local guilded = on and ns.Api.inGuild()
	local rows = guilded and ns.Leaderboard.guildRows() or {}
	local pages = math.max(1, math.ceil(#rows / Guildpage.ROWS))
	p.kkPage = min(p.kkPage, pages)
	local first = (p.kkPage - 1) * Guildpage.ROWS
	local shown = min(#rows - first, Guildpage.ROWS)
	local rank
	for i, row in ipairs(rows) do
		row.page = "guild"
		if not row.name and row.class then
			rank = i
		end
	end
	for i = 1, shown do
		Guildpage.showRow(recordRow(p, i), rows[first + i])
	end
	for i = shown + 1, #p.rows do
		p.rows[i]:Hide()
	end
	local text = ""
	if not on then
		text = L.GUILD_OFF
	elseif not guilded then
		text = L.GUILD_NONE
	elseif #rows == 1 then
		text = L.GUILD_ALONE
	end
	p.guildLine:SetText(text)
	p.guildLine:SetPoint("TOPLEFT", p, "TOPLEFT", RECORD_LEFT,
		RECORD_TOP - p.kkExtra - shown * RECORD_STEP - (shown > 0 and FRIEND_LINE_GAP or 0))
	p.share:SetText(L.GUILD_SHARE)
	setShown(p.share, not on)
	p.share:SetEnabled(not ns.Brag.unreadSaved())
	p.guildRank:SetText(rank and #rows > 1 and string.format(L.GUILD_RANK_FMT, Guildpage.ordinal(rank), #rows) or "")
	p.guildRank:Show()
	p.guildPage:SetText(string.format(L.GUILD_PAGE_FMT, p.kkPage, pages))
	setShown(p.guildPage, pages > 1)
	for i, arrow in ipairs(p.arrows) do
		setShown(arrow, pages > 1)
		arrow:SetEnabled(i == 1 and p.kkPage > 1 or i == 2 and p.kkPage < pages)
	end
	return guilded
end

local function refreshRecords(p)
	local L = ns.L
	local onFriends = p.tabs ~= nil and p.kkTab == "friends"
	local onGuild = p.tabs ~= nil and p.kkTab == "guild"
	local rules = onGuild and L.GUILD_RULES_FMT or onFriends and L.FRIENDS_RULES_FMT or L.LEADERBOARD_RULES_FMT
	p.rules:SetText(string.format(rules, ns.Sim.SIM_VERSION))
	p.headClass:SetText(onGuild and L.GUILD_NAME or onFriends and L.FRIENDS_NAME or L.RECORD_CLASS)
	p.headKey:SetText(L.RECORD_BEST)
	p.headState:SetText(onGuild and L.GUILD_CLASS or L.RECORD_REPLAY)
	p.headEndless:SetText(L.RECORD_ENDLESS)
	local heads = true
	if onGuild then
		heads = Guildpage.refresh(p)
	elseif onFriends then
		heads = refreshFriends(p)
	else
		local rows = ns.Leaderboard.rows()
		showRows(p, rows, #rows, rowClass)
		refreshRecent(p)
	end
	for _, f in ipairs({ p.headClass, p.headKey, p.headState, p.headEndless }) do
		setShown(f, heads)
	end
	local mine = not onFriends and not onGuild
	setShown(p.recentHead, mine)
	for _, f in ipairs(p.recent) do
		setShown(f, mine)
	end
	if p.tabs then
		if not onGuild then
			for _, region in ipairs({ p.share, p.guildRank, p.guildPage, p.arrows[1], p.arrows[2] }) do
				region:Hide()
			end
		end
		setShown(p.guildLine, onGuild)
		setShown(p.friendsLine, onFriends)
		for _, t in ipairs(p.tabs) do
			Panels.selectTab(t, t.kkTab == p.kkTab)
		end
	end
	-- The tooltip under the pointer follows its row.
	if tipOwner and tipOwner.kkRow and tipOwner:IsShown() then
		recordTooltip(tipOwner)
	end
end

function Guildpage.build(p, refresh)
	p.guildLine = label(p, "GameFontDisableSmall")
	p.guildLine:SetWidth(RECORD_RIGHT - RECORD_LEFT)
	p.guildLine:SetJustifyH("LEFT")
	local footY = Guildpage.FOOT_Y - p.kkExtra
	p.guildRank = cardLine(p)
	p.guildRank:SetPoint("TOPLEFT", p, "TOPLEFT", RECORD_LEFT, footY - 5)
	p.guildRank:SetWidth(RECORD_ENDLESS_X - RECORD_LEFT - 4)
	p.arrows = {}
	for i, text in ipairs({ "<", ">" }) do
		local arrow = button(p, Guildpage.ARROW_W, function()
			p.kkPage = p.kkPage + (i == 1 and -1 or 1)
			refresh(p)
		end)
		arrow:SetText(text)
		arrow:SetPoint("TOPLEFT", p, "TOPLEFT",
			RECORD_RIGHT - (i == 1 and 2 * Guildpage.ARROW_W + Guildpage.COUNT_W or Guildpage.ARROW_W), footY)
		p.arrows[i] = arrow
	end
	p.guildPage = label(p)
	p.guildPage:SetWidth(Guildpage.COUNT_W)
	p.guildPage:SetPoint("TOPLEFT", p, "TOPLEFT", RECORD_RIGHT - Guildpage.ARROW_W - Guildpage.COUNT_W, footY - 5)
	p.share = button(p, Guildpage.SHARE_W, function()
		ns.Guild.setOn(true)
		refresh(p)
	end)
	p.share:SetPoint("TOP", p, "TOP", 0, Guildpage.SHARE_Y - p.kkExtra)
end

local function buildRecordTabs(p)
	local L = ns.L
	local names = { { "mine", L.RECORD_TAB_MINE }, { "friends", L.RECORD_TAB_FRIENDS }, { "guild", L.RECORD_TAB_GUILD } }
	p.tabs, p.kkTab = {}, "mine"
	local left = -(#names * RECORD_TAB_W + (#names - 1) * RECORD_TAB_GAP) / 2
	for i, tab in ipairs(names) do
		local t = Panels.tab(p, RECORD_TAB_W, RECORD_TAB_H, left + (i - 1) * (RECORD_TAB_W + RECORD_TAB_GAP),
			RECORD_TAB_Y, tab[2], function(self)
				p.kkTab, p.kkPage = self.kkTab, 1
				if p.kkTab == "guild" then
					ns.Guild.opened()
				end
				refreshRecords(p)
			end)
		t.kkTab = tab[1]
		p.tabs[i] = t
	end
	p.friendsLine = label(p, "GameFontDisableSmall")
	p.friendsLine:SetWidth(RECORD_RIGHT - RECORD_LEFT)
	p.friendsLine:SetJustifyH("LEFT")
end

local function buildRecords(p)
	p.kkExtra = 0
	if ns.Friends.available() then
		p.kkExtra = TABS_ROOM
		growPanel(p, TABS_ROOM)
		buildRecordTabs(p)
		Guildpage.build(p, refreshRecords)
		p.kkPage = 1
		p:HookScript("OnShow", function()
			ns.Friends.opened()
			if p.kkTab == "guild" then
				ns.Guild.opened()
			end
		end)
	end
	local headY = HEAD_Y - p.kkExtra
	p.rules = label(p, "GameFontDisableSmall")
	p.rules:SetPoint("TOP", p, "TOP", 0, -32 - p.kkExtra)
	p.headClass = cardLine(p, "GameFontNormalSmall")
	p.headClass:SetPoint("TOPLEFT", p, "TOPLEFT", RECORD_LEFT, headY)
	p.headClass:SetWidth(RECORD_KEY_X - RECORD_LEFT - 4)
	p.headKey = cardLine(p, "GameFontNormalSmall")
	p.headKey:SetPoint("TOPLEFT", p, "TOPLEFT", RECORD_KEY_X, headY)
	p.headKey:SetWidth(RECORD_STATE_X - RECORD_KEY_X - 4)
	p.headState = cardLine(p, "GameFontNormalSmall")
	p.headState:SetPoint("TOPLEFT", p, "TOPLEFT", RECORD_STATE_X, headY)
	p.headState:SetWidth(RECORD_ENDLESS_X - RECORD_STATE_X - 4)
	p.headEndless = cardLine(p, "GameFontNormalSmall")
	p.headEndless:SetPoint("TOPLEFT", p, "TOPLEFT", RECORD_ENDLESS_X, headY)
	p.headEndless:SetWidth(RECORD_RIGHT - RECORD_ENDLESS_X)
	p.rows = {}
	p.recentHead = cardLine(p, "GameFontNormalSmall")
	p.recentHead:SetPoint("TOPLEFT", p, "TOPLEFT", RECORD_LEFT, RECENT_HEAD_Y - p.kkExtra)
	p.recentHead:SetWidth(RECORD_RIGHT - RECORD_LEFT)
	p.recent = {}
	for i = 1, ns.Sim.Records.RECENT_MAX do
		local f = cardLine(p)
		f:SetPoint("TOPLEFT", p, "TOPLEFT", RECORD_LEFT, RECENT_TOP - p.kkExtra - (i - 1) * RECENT_STEP)
		f:SetWidth(RECORD_RIGHT - RECORD_LEFT)
		p.recent[i] = f
	end
	p:SetScript("OnUpdate", function(self)
		local ran, heard, guild = ns.Leaderboard.update(), ns.Friends.update(), ns.Guild.changed()
		if ran or heard or guild then
			refreshRecords(self)
		end
	end)
end

---------------------------------------------------------------------------
-- Options: the brag's mute and channel, the spell-sound mute, the
-- choice of what combat does, the friends' and guild's scores where they
-- exist (Friends.available) and the version notice's switch, opened by the
-- title bar's gear. Each control writes through Brag, Skin, Fade, Friends,
-- Guild or VersionCheck, the same calls the game's settings panel makes, and every
-- refresh reads the setting back: a change they refuse shows as refused,
-- and one made elsewhere shows here.

local OPTION_LEFT = 16
local OPTION_CHECK = 24
local OPTION_GAP = 2
local OPTION_LABEL_W = W - 2 * OPTION_LEFT - OPTION_CHECK - OPTION_GAP
local OPTION_RADIO = 16
local RADIO_STEP = 80
local RADIO_LABEL_W = RADIO_STEP - OPTION_RADIO - 8
local MUTE_Y, SOUND_Y, CHANNEL_Y, RADIO_Y = -42, -68, -100, -118
local COMBAT_Y, COMBAT_RADIO_Y, VERSION_Y, OPTION_HINT_Y = -144, -162, -188, -218
-- The friends' box takes the version notice's place and the guild's the one
-- under it. Each moves the notice and the hint under it down by this, and
-- grows the panel by as much.
local FRIENDS_ROOM = 26

-- A check button of template at x, y from the panel's top left, its label
-- right of it over width units; clicks on the label count as on the box.
local function optionButton(p, template, size, x, y, width, onClick)
	local b = CreateFrame("CheckButton", nil, p, template)
	b:SetSize(size, size)
	b:SetPoint("TOPLEFT", p, "TOPLEFT", x, y)
	b.labelText = cardLine(p)
	b.labelText:SetPoint("LEFT", b, "RIGHT", OPTION_GAP, 0)
	b.labelText:SetWidth(width)
	b:SetHitRectInsets(0, -(OPTION_GAP + width), 0, 0)
	b:SetScript("OnClick", onClick)
	b:SetScript("OnLeave", hideTooltip)
	return b
end

-- Why a change here may not take, or "": the settings exist on Forever
-- only, saved data that did not load keeps the brag muted, and nothing is
-- posted without the game's settings panel that holds the switch too.
local function optionsHint()
	local L, Brag = ns.L, ns.Brag
	if not Brag.enabled() then
		return L.BRAG_FOREVER_ONLY
	elseif Brag.unreadSaved() then
		return L.BRAG_SAVED_UNREAD
	elseif not Brag.panel then
		return L.SETTINGS_MISSING
	end
	return ""
end

local function setOptionEnabled(b, on)
	b:SetEnabled(on)
	local c = on and WHITE or GREY
	b.labelText:SetTextColor(c[1], c[2], c[3])
end

-- The seconds Reset everything stays shut after the question shows, so a
-- double click on Reset progress cannot answer it.
local RESET_DELAY = 3
local RESET_LINES = 6
local RESET_BUTTON_W, RESET_BUTTON_BOTTOM = 130, 34

local function resetWait(p)
	return p.askedAt + RESET_DELAY - ns.Api.time()
end

-- The lines of what the reset erases, with the counts the saved data holds.
local function resetItems()
	local L, db = ns.L, ns.db
	local classes, highest, wins, recent, entries = 0, 0, 0, 0, 0
	local profile = db and db.profile
	for _, c in pairs(profile and type(profile.classes) == "table" and profile.classes or {}) do
		if type(c) == "table" and ((c.best or 0) > 0 or (c.unlocked or 1) > 1 or (c.nodes or 0) > 0 or next(c.claimed or {})) then
			classes = classes + 1
			highest = math.max(highest, c.best or 0)
		end
	end
	local records = db and db.records
	if records then
		for _ in pairs(records.best) do
			wins = wins + 1
		end
		recent = #records.recent
	end
	if ns.Codex then
		entries = ns.Codex.totals()
	end
	local earned, total = ns.Achievements.totals()
	local items = {}
	if ns.Main.isRush() or ns.Main.rushWaiting() or ns.db.rushBest then
		items[1] = L.RESET_ITEM_RUSH
	elseif ns.Main.runInProgress() then
		items[1] = L.RESET_ITEM_RUN
	end
	if highest > 0 then
		items[#items + 1] = string.format(L.RESET_ITEM_BEST_FMT, highest)
	end
	items[#items + 1] = string.format(L.RESET_ITEM_CLASSES_FMT, classes)
	items[#items + 1] = string.format(L.RESET_ITEM_RECORDS_FMT, wins, recent)
	items[#items + 1] = string.format(L.RESET_ITEM_ACHIEVEMENTS_FMT, earned, total)
	items[#items + 1] = string.format(L.RESET_ITEM_CODEX_FMT, entries)
	return items
end

local function refreshReset(p)
	local L = ns.L
	p.askTitle:SetText(L.RESET_TITLE)
	local items = resetItems()
	for i = 1, RESET_LINES do
		p.askItems[i]:SetText(items[i] and ("- " .. items[i]) or "")
	end
	p.askWarning:SetText(L.RESET_WARNING)
	p.askConfirm:SetText(L.RESET_CONFIRM)
	p.askCancel:SetText(L.CANCEL)
	local wait = resetWait(p)
	p.askConfirm:SetEnabled(wait <= 0)
	p.askedLeft = math.max(0, math.ceil(wait))
	p.askWait:SetText(wait > 0 and string.format(L.RESET_WAIT_FMT, p.askedLeft) or "")
end

local function refreshOptions(p)
	local L, Brag, VersionCheck = ns.L, ns.Brag, ns.VersionCheck
	-- The question replaces the settings while it shows.
	for _, w in ipairs(p.settingsWidgets) do
		if p.asking then
			w:Hide()
		else
			w:Show()
		end
	end
	for _, w in ipairs(p.askWidgets) do
		if p.asking then
			w:Show()
		else
			w:Hide()
		end
	end
	if p.asking then
		refreshReset(p)
		return
	end
	p.versionLine:SetText(string.format(ns.dev and L.OPTIONS_VERSION_DEV_FMT or L.OPTIONS_VERSION_FMT, ns.version))
	p.reset:SetText(L.RESET_BUTTON)
	p.reset:SetEnabled(not Brag.unreadSaved())
	-- Saved data that did not load takes no unmute, no notice and no friends' or
	-- guild's scores turned on, so their boxes cannot change while it holds.
	local open = Brag.enabled() and not Brag.unreadSaved()
	p.mute.labelText:SetText(L.SETTING_MUTE)
	p.mute:SetChecked(Brag.muted())
	setOptionEnabled(p.mute, open)
	p.spellSound.labelText:SetText(L.SETTING_SPELL_SOUND)
	p.spellSound:SetChecked(ns.Skin.soundMuted())
	setOptionEnabled(p.spellSound, open)
	p.channel:SetText(L.SETTING_CHANNEL)
	local chosen = Brag.channel()
	for _, r in ipairs(p.channels) do
		r.labelText:SetText(Brag.channelLabel(r.kkChannel))
		r:SetChecked(r.kkChannel == chosen)
		setOptionEnabled(r, Brag.enabled())
	end
	p.combat:SetText(L.SETTING_COMBAT)
	local combat = ns.Fade.combatChoice()
	for _, r in ipairs(p.combats) do
		r.labelText:SetText(ns.Fade.combatLabel(r.kkChoice))
		r:SetChecked(r.kkChoice == combat)
		setOptionEnabled(r, Brag.enabled())
	end
	if p.friends then
		p.friends.labelText:SetText(L.SETTING_FRIENDS)
		p.friends:SetChecked(ns.Friends.isOn())
		setOptionEnabled(p.friends, open)
		p.guild.labelText:SetText(L.SETTING_GUILD)
		p.guild:SetChecked(ns.Guild.isOn())
		setOptionEnabled(p.guild, open)
	end
	p.version.labelText:SetText(L.SETTING_VERSION)
	p.version:SetChecked(VersionCheck.isOn())
	setOptionEnabled(p.version, open)
	p.hint:SetText(optionsHint())
end

local function buildOptions(p)
	p.versionLine = label(p, "GameFontDisableSmall")
	p.versionLine:SetPoint("TOP", p, "TOP", 0, -30)

	p.mute = optionButton(p, "UICheckButtonTemplate", OPTION_CHECK, OPTION_LEFT, MUTE_Y, OPTION_LABEL_W, function(self)
		ns.Brag.setMuted(self:GetChecked() and true or false)
		refreshOptions(p)
	end)
	p.mute:SetScript("OnEnter", function(self)
		showTooltip(self, ns.L.SETTING_MUTE, { line(ns.L.OPTION_MUTE_TIP, WHITE) })
	end)

	p.spellSound = optionButton(p, "UICheckButtonTemplate", OPTION_CHECK, OPTION_LEFT, SOUND_Y, OPTION_LABEL_W, function(self)
		ns.Skin.setSoundMuted(self:GetChecked() and true or false)
		refreshOptions(p)
	end)
	p.spellSound:SetScript("OnEnter", function(self)
		showTooltip(self, ns.L.SETTING_SPELL_SOUND, { line(ns.L.OPTION_SPELL_SOUND_TIP, WHITE) })
	end)

	p.channel = cardLine(p, "GameFontNormalSmall")
	p.channel:SetPoint("TOPLEFT", p, "TOPLEFT", OPTION_LEFT + 4, CHANNEL_Y)
	p.channel:SetWidth(W - 2 * OPTION_LEFT)
	p.channels = {}
	local function onChannel(self)
		ns.Brag.setChannel(self.kkChannel)
		refreshOptions(p)
	end
	local function channelTip(self)
		showTooltip(self, ns.L.SETTING_CHANNEL, { line(ns.L.SETTING_CHANNEL_TIP, WHITE) })
	end
	for i, ch in ipairs(ns.Brag.CHANNELS) do
		local r = optionButton(p, "UIRadioButtonTemplate", OPTION_RADIO, OPTION_LEFT + 8 + (i - 1) * RADIO_STEP, RADIO_Y,
			RADIO_LABEL_W, onChannel)
		r.kkChannel = ch
		r:SetScript("OnEnter", channelTip)
		p.channels[i] = r
	end

	p.combat = cardLine(p, "GameFontNormalSmall")
	p.combat:SetPoint("TOPLEFT", p, "TOPLEFT", OPTION_LEFT + 4, COMBAT_Y)
	p.combat:SetWidth(W - 2 * OPTION_LEFT)
	p.combats = {}
	local function onCombat(self)
		ns.Fade.setCombatChoice(self.kkChoice)
		refreshOptions(p)
	end
	local function combatTip(self)
		showTooltip(self, ns.L.SETTING_COMBAT, { line(ns.L.OPTION_COMBAT_TIP, WHITE) })
	end
	for i, choice in ipairs(ns.Fade.COMBAT_CHOICES) do
		local r = optionButton(p, "UIRadioButtonTemplate", OPTION_RADIO, OPTION_LEFT + 8 + (i - 1) * RADIO_STEP,
			COMBAT_RADIO_Y, RADIO_LABEL_W, onCombat)
		r.kkChoice = choice
		r:SetScript("OnEnter", combatTip)
		p.combats[i] = r
	end

	local extra = 0
	if ns.Friends.available() then
		extra = FRIENDS_ROOM
		growPanel(p, extra)
		p.friends = optionButton(p, "UICheckButtonTemplate", OPTION_CHECK, OPTION_LEFT, VERSION_Y, OPTION_LABEL_W, function(self)
			ns.Friends.setOn(self:GetChecked() and true or false)
			refreshOptions(p)
		end)
		p.friends:SetScript("OnEnter", function(self)
			showTooltip(self, ns.L.SETTING_FRIENDS, { line(ns.L.SETTING_FRIENDS_TIP, WHITE) })
		end)
		p.guild = optionButton(p, "UICheckButtonTemplate", OPTION_CHECK, OPTION_LEFT, VERSION_Y - extra, OPTION_LABEL_W,
			function(self)
				ns.Guild.setOn(self:GetChecked() and true or false)
				refreshOptions(p)
			end)
		p.guild:SetScript("OnEnter", function(self)
			showTooltip(self, ns.L.SETTING_GUILD, { line(ns.L.SETTING_GUILD_TIP, WHITE) })
		end)
		growPanel(p, FRIENDS_ROOM)
		extra = extra + FRIENDS_ROOM
	end

	p.version = optionButton(p, "UICheckButtonTemplate", OPTION_CHECK, OPTION_LEFT, VERSION_Y - extra, OPTION_LABEL_W, function(self)
		ns.VersionCheck.setOn(self:GetChecked() and true or false)
		refreshOptions(p)
	end)
	p.version:SetScript("OnEnter", function(self)
		showTooltip(self, ns.L.SETTING_VERSION, { line(ns.L.SETTING_VERSION_TIP, WHITE) })
	end)

	p.hint = label(p)
	p.hint:SetPoint("TOP", p, "TOP", 0, OPTION_HINT_Y - extra)
	p.hint:SetWidth(W - 2 * OPTION_LEFT)

	p.reset = button(p, RESET_BUTTON_W, function()
		p.asking, p.askedAt = true, ns.Api.time()
		refreshOptions(p)
	end)
	p.reset:SetPoint("BOTTOM", p, "BOTTOM", 0, RESET_BUTTON_BOTTOM)
	p.reset:SetScript("OnEnter", function(self)
		showTooltip(self, ns.L.RESET_BUTTON, { line(ns.L.RESET_BUTTON_TIP, WHITE) })
	end)
	p.reset:SetScript("OnLeave", hideTooltip)

	-- A box's label is the panel's own text, not the box's child, so it
	-- hides on its own.
	p.settingsWidgets = { p.mute, p.mute.labelText, p.spellSound, p.spellSound.labelText, p.channel, p.combat,
		p.version, p.version.labelText, p.versionLine, p.hint, p.reset }
	if p.friends then
		p.settingsWidgets[#p.settingsWidgets + 1] = p.friends
		p.settingsWidgets[#p.settingsWidgets + 1] = p.friends.labelText
		p.settingsWidgets[#p.settingsWidgets + 1] = p.guild
		p.settingsWidgets[#p.settingsWidgets + 1] = p.guild.labelText
	end
	for _, radios in ipairs({ p.channels, p.combats }) do
		for _, r in ipairs(radios) do
			p.settingsWidgets[#p.settingsWidgets + 1] = r
			p.settingsWidgets[#p.settingsWidgets + 1] = r.labelText
		end
	end

	p.askTitle = label(p, "GameFontNormal")
	p.askTitle:SetPoint("TOP", p, "TOP", 0, -48)
	p.askItems = {}
	for i = 1, RESET_LINES do
		local f = cardLine(p)
		f:SetPoint("TOPLEFT", p, "TOPLEFT", OPTION_LEFT, -76 - (i - 1) * 16)
		f:SetPoint("TOPRIGHT", p, "TOPRIGHT", -OPTION_LEFT, -76 - (i - 1) * 16)
		p.askItems[i] = f
	end
	p.askWarning = label(p)
	p.askWarning:SetPoint("TOP", p, "TOP", 0, -184)
	p.askWarning:SetWidth(W - 2 * OPTION_LEFT)
	p.askWait = label(p)
	p.askWait:SetPoint("BOTTOM", p, "BOTTOM", 0, RESET_BUTTON_BOTTOM + 28)
	-- The click checks the time itself: the button's own state is only
	-- redrawn a frame later.
	p.askConfirm = button(p, RESET_BUTTON_W, function()
		if resetWait(p) > 0 then
			return
		end
		p.asking = false
		ns.Main.resetProgress()
	end)
	p.askConfirm:SetPoint("BOTTOMRIGHT", p, "BOTTOM", -4, RESET_BUTTON_BOTTOM)
	p.askCancel = button(p, RESET_BUTTON_W, function()
		p.asking = false
		refreshOptions(p)
	end)
	p.askCancel:SetPoint("BOTTOMLEFT", p, "BOTTOM", 4, RESET_BUTTON_BOTTOM)
	p.askWidgets = { p.askTitle, p.askWarning, p.askWait, p.askConfirm, p.askCancel }
	for _, f in ipairs(p.askItems) do
		p.askWidgets[#p.askWidgets + 1] = f
	end
	-- The countdown ends on its own; leaving the panel drops the question.
	p:SetScript("OnUpdate", function(self)
		if self.asking and self.askedLeft ~= math.max(0, math.ceil(resetWait(self))) then
			refreshOptions(self)
		end
	end)
	p:HookScript("OnHide", function(self)
		self.asking = false
	end)
end

---------------------------------------------------------------------------

local REFRESH = {
	setup = refreshSetup,
	draft = refreshDraft,
}

-- The lines of the Talents tile's tooltip: what the screen is, then the
-- free points of the class tree and The Keep.
local function talentsTip()
	local L, Main, P = ns.L, ns.Main, ns.Sim.Progress
	local lines = { L.TALENTS_TIP }
	local spec, profile = Main.spec(), Main.profile()
	if spec and profile then
		local earned, spent = P.points(spec, profile, Main.class())
		local kEarned, kSpent = P.keepPoints(spec, profile)
		lines[2] = string.format(L.CLASS_POINTS_FMT, earned - spent, spec.pointsPerLevel * Main.level())
		lines[3] = string.format(L.KEEP_POINTS_FMT, kEarned - kSpent)
	end
	return lines
end

local function talentsStatus()
	local Main, P = ns.Main, ns.Sim.Progress
	local spec, profile = Main.spec(), Main.profile()
	if not spec or not profile then
		return nil
	end
	local earned, spent = P.points(spec, profile, Main.class())
	local kEarned, kSpent = P.keepPoints(spec, profile)
	return string.format(ns.L.TALENTS_STATUS_FMT, earned - spent, kEarned - kSpent)
end

-- As the setup screen's Talents and Leaderboard buttons were: shut while
-- no class content or profile is loaded.
local function contentLoaded()
	return ns.Main.spec() ~= nil and ns.Main.profile() ~= nil
end

ns.Menu.register({
	id = "talents",
	order = 10,
	label = "TALENTS",
	tip = talentsTip,
	icon = "Interface\\Icons\\INV_Misc_Book_09",
	width = TALENTS_W,
	height = TALENTS_H,
	build = buildTalents,
	refresh = refreshTalents,
	status = talentsStatus,
	enabled = contentLoaded,
})

ns.Menu.register({
	id = "records",
	order = 50,
	label = "LEADERBOARD",
	tip = "LEADERBOARD_TIP",
	icon = "Interface\\Icons\\INV_Misc_Note_06",
	build = buildRecords,
	refresh = refreshRecords,
	enabled = contentLoaded,
})

---------------------------------------------------------------------------
-- The Rush: the screen that picks its ultimate, a section with no tile,
-- opened by the Rush buttons. A click on an ultimate starts the Rush.

local RUSH_ULT_W, RUSH_ULT_GAP = 200, 8

local function rushUltTooltip(self)
	local key = nodeKey(ns.Main.class(), { id = self.kkUlt })
	showTooltip(self, ns.L[key], { line(ns.L[key .. "_FACE"], WHITE) })
end

local function buildRush(p)
	p.class = label(p, "GameFontNormal")
	p.class:SetPoint("TOP", p.title, "BOTTOM", 0, -6)
	p.rules = label(p)
	p.rules:SetPoint("TOP", p.class, "BOTTOM", 0, -8)
	p.rules:SetWidth(W - 40)
	p.pick = label(p, "GameFontHighlightLarge")
	p.pick:SetPoint("TOP", p.rules, "BOTTOM", 0, -18)
	p.ults = {}
	for i = 1, 3 do
		local b = button(p, RUSH_ULT_W, function(self)
			ns.Main.startRush(ns.Main.class(), self.kkUlt)
		end)
		b:SetPoint("TOP", p.pick, "BOTTOM", 0, -12 - (i - 1) * (BUTTON_H + RUSH_ULT_GAP))
		b:SetScript("OnEnter", rushUltTooltip)
		b:SetScript("OnLeave", hideTooltip)
		p.ults[i] = b
	end
	p.best = label(p)
	p.best:SetPoint("TOP", p.ults[3], "BOTTOM", 0, -16)
	p.back:SetScript("OnClick", function()
		if ns.Window.rushFromRun then
			ns.Window.screen = nil
			ns.Window.back()
		else
			ns.Menu.back()
		end
	end)
end

local function refreshRush(p)
	local L, Main = ns.L, ns.Main
	local class = Main.class()
	local spec = Main.rushSpec(class)
	local name = L["CLASS_" .. class]
	p.class:SetText(name)
	p.rules:SetText(string.format(L.RUSH_RULES_FMT, ns.Content.rush.WAVES, ns.Content.rush.WAVE_TICKS / ns.Sim.TICK_RATE))
	p.pick:SetText(L.RUSH_PICK)
	local ults = spec and ns.Content.rush.ultimates(spec) or {}
	for i = 1, #p.ults do
		local b = p.ults[i]
		if ults[i] then
			b.kkUlt = ults[i]
			b:SetText(L[nodeKey(class, { id = ults[i] })])
			b:Show()
		else
			b:Hide()
		end
	end
	local best = Main.rushBest(class)
	p.best:SetText(best and string.format(L.RUSH_BEST_FMT, name, Main.clock(best)) or string.format(L.RUSH_NO_BEST_FMT, name))
end

ns.Menu.register({
	id = "rush",
	order = 60,
	label = "RUSH_TITLE",
	icon = "Interface\\Icons\\Spell_Nature_BloodLust",
	build = buildRush,
	refresh = refreshRush,
	shown = function()
		return false
	end,
})

-- The options are on Forever only, where the brag's settings exist; the
-- title bar's gear opens the same panel.
ns.Menu.register({
	id = "options",
	order = 90,
	label = "OPTIONS",
	tip = function()
		return { ns.Friends.available() and ns.L.OPTIONS_FRIENDS_TIP or ns.L.OPTIONS_TIP }
	end,
	icon = 134063,
	width = W,
	height = H,
	build = buildOptions,
	refresh = refreshOptions,
	shown = function()
		return ns.Window.hasOptions()
	end,
})

-- Fills panel name: a section by Menu, the others by their own refresh.
local function refreshPanel(name)
	local refresh = REFRESH[name]
	if refresh then
		refresh(frames[name])
	else
		ns.Menu.refreshPanel(name)
	end
end

function Panels.create(parent)
	host = parent
	buildSetup(parent)
	buildDraft(parent)
end

-- Fits each panel in an area of w by h pixels by its own size, never below
-- MIN_SCALE: a smaller window lets it overflow rather than shrink past
-- legibility.
function Panels.layout(w, h)
	fitW, fitH = w, h
	for _, p in pairs(frames) do
		fit(p)
	end
	local setup = frames.setup
	if setup and setup.kkBase then
		placeFigure(setup)
		-- A window grown large enough for the figure dresses it at once.
		if shown == "setup" and setup.figure then
			ns.MenuHero.show(ns.Main.class())
		end
	end
end

function Panels.current()
	return shown
end

-- Showing another panel or hiding them all disarms Banish here rather than
-- in the draft panel's OnHide: closing the window hides the panels while
-- the window is already hidden, and a frame hidden that way runs no OnHide.
-- Hiding them all hides the tooltip for the same reason. The panel shows
-- and fills before the others hide.
function Panels.show(name)
	if name ~= "draft" then
		armed = nil
	end
	shown = name
	local p = frames[name] or ns.Menu.panel(name)
	p:Show()
	refreshPanel(name)
	for key, other in pairs(frames) do
		if key ~= name and other:IsShown() then
			other:Hide()
		end
	end
end

function Panels.hide()
	armed = nil
	if tipOwner then
		hideTooltip(tipOwner)
	end
	for _, p in pairs(frames) do
		if p:IsShown() then
			p:Hide()
		end
	end
	shown = nil
end

-- Opens a menu screen; it stays open across refreshes.
function Panels.open(name)
	ns.Window.screen = name
	ns.Window.refresh()
end

function Panels.refresh()
	if shown then
		refreshPanel(shown)
	end
end
