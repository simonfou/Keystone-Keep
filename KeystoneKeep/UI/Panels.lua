local addonName, ns = ...

-- The overlay's panels: run setup, the class tree, The Keep and the draft.
-- Each is a fixed-size frame scaled down to fit the arena; the window shows
-- one at a time. Progress changes go through Sim.Progress, picks through a
-- queued input.
--
-- A card in a list (a draft offer, a Keep row) shows each of its texts on
-- one line of a fixed width, which the client cuts short where the text
-- is longer; hovering the card shows every text in full in its tooltip,
-- whose lines wrap.

local Panels = {}
ns.Panels = Panels

local min, max = math.min, math.max

local W, H = 280, 320
local CLASS_W = 120
local MIN_SCALE = 0.7
local ICON = 26
local ROW = 32
local COLUMN = 90
local ROMAN = { "I", "II", "III", "IV" }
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
local GOOD = { 0.2, 1, 0.2 }
local BAD = { 1, 0.4, 0.4 }
local GOLD = { 1, 0.82, 0 }
local GREY = { 0.75, 0.75, 0.75 }
local WHITE = { 1, 1, 1 }

-- The panels by name: setup, tree, keep and draft.
local frames = {}
Panels.frames = frames
local shown
local tipOwner

local function label(parent, font)
	return parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
end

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

local function hideTooltip(self)
	ns.Api.hideTooltip(self)
	tipOwner = nil
end

local function showTooltip(owner, title, lines)
	tipOwner = owner
	ns.Api.showTooltip(owner, title, lines)
end

local function panel(parent, name)
	local p = CreateFrame("Frame", nil, parent)
	p:SetSize(W, H)
	p:SetPoint("CENTER", parent, "CENTER", 0, 0)
	p:Hide()
	p:SetScript("OnHide", function()
		if tipOwner then
			hideTooltip(tipOwner)
		end
	end)
	frames[name] = p
	return p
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

local function buildSetup(parent)
	local p = panel(parent, "setup")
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

	p.level = label(p, "GameFontHighlightLarge")
	p.level:SetPoint("TOP", p.class, "BOTTOM", 0, -14)
	p.down = button(p, 26, function()
		ns.Main.setLevel(ns.Main.level() - 1)
	end)
	p.down:SetText("<")
	p.down:SetPoint("RIGHT", p.level, "LEFT", -10, 0)
	p.up = button(p, 26, function()
		ns.Main.setLevel(ns.Main.level() + 1)
	end)
	p.up:SetText(">")
	p.up:SetPoint("LEFT", p.level, "RIGHT", 10, 0)

	p.best = label(p)
	p.best:SetPoint("TOP", p.level, "BOTTOM", 0, -10)
	p.ult = label(p)
	p.ult:SetPoint("TOP", p.best, "BOTTOM", 0, -8)
	p.ult:SetWidth(W - 24)
	p.points = label(p)
	p.points:SetPoint("TOP", p.ult, "BOTTOM", 0, -4)
	p.points:SetWidth(W - 24)
	p.keep = label(p)
	p.keep:SetPoint("TOP", p.points, "BOTTOM", 0, -4)
	p.keep:SetWidth(W - 24)

	p.start = button(p, 150, function()
		ns.Window.confirmLoss(ns.L.START_RUN, ns.Main.newRun)
	end)
	p.start:SetPoint("TOP", p.keep, "BOTTOM", 0, -12)
	p.tree = button(p, 150, function()
		Panels.open("tree")
	end)
	p.tree:SetPoint("TOP", p.start, "BOTTOM", 0, -4)
	p.keepButton = button(p, 150, function()
		Panels.open("keep")
	end)
	p.keepButton:SetPoint("TOP", p.tree, "BOTTOM", 0, -4)
	p.back = button(p, 150, function()
		ns.Window.back()
	end)
	p.back:SetPoint("TOP", p.keepButton, "BOTTOM", 0, -4)
	p.hint = label(p)
	p.hint:SetPoint("TOP", p.back, "BOTTOM", 0, -8)
	p.hint:SetWidth(W - 24)
end

local function refreshSetup(p)
	local L, Main, P = ns.L, ns.Main, ns.Sim.Progress
	local spec, profile, class = Main.spec(), Main.profile(), Main.class()
	p.title:SetText(L.TITLE)
	p.start:SetText(L.START_RUN)
	p.tree:SetText(L.TALENTS)
	p.keepButton:SetText(L.THE_KEEP)
	p.back:SetText(L.BACK)
	if ns.Driver.getWorld() then
		p.back:Show()
	else
		p.back:Hide()
	end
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
		p.level:SetText("")
		p.best:SetText("")
		p.ult:SetText("")
		p.points:SetText("")
		p.keep:SetText("")
		p.hint:SetText(L.NO_SIM)
		p.down:Disable()
		p.up:Disable()
		p.start:Disable()
		p.tree:Disable()
		p.keepButton:Disable()
		return
	end
	local c = P.class(profile, class)
	local level = Main.level()
	p.class:SetText(L["CLASS_" .. class])
	p.level:SetText(string.format(L.LEVEL_FMT, level))
	p.down:SetEnabled(level > 1)
	p.up:SetEnabled(level < c.unlocked)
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
	local earned, spent = P.points(spec, profile, class)
	p.points:SetText(string.format(L.CLASS_POINTS_FMT, earned - spent, spec.pointsPerLevel * level))
	local kEarned, kSpent = P.keepPoints(spec, profile)
	p.keep:SetText(string.format(L.KEEP_POINTS_FMT, kEarned - kSpent))
	p.start:SetEnabled(Main.simReady())
	p.tree:Enable()
	p.keepButton:Enable()
	if Main.restoreFailed then
		p.hint:SetText(L.RESTORE_KEPT)
	elseif ns.Driver.getWorld() then
		p.hint:SetText(L.NEW_RUN_HINT)
	else
		p.hint:SetText("")
	end
end

---------------------------------------------------------------------------
-- The class tree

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
	showTooltip(b, L[key], lines)
end

local function buildTree(parent)
	local p = panel(parent, "tree")
	p.title = label(p, "GameFontNormalLarge")
	p.title:SetPoint("TOP", p, "TOP", 0, -10)
	p.points = label(p)
	p.points:SetPoint("TOP", p.title, "BOTTOM", 0, -4)
	p.points:SetWidth(W - 16)
	p.heads = {}
	p.nodes = {}
	for b = 1, 3 do
		local head = label(p, "GameFontNormalSmall")
		head:SetPoint("TOP", p, "TOP", (b - 2) * COLUMN, -48)
		p.heads[b] = head
	end
	p.respec = button(p, 110, function()
		ns.Sim.Progress.respec(ns.Main.profile(), ns.Main.class())
		Panels.refresh()
	end)
	p.respec:SetPoint("BOTTOMRIGHT", p, "BOTTOM", -4, 6)
	p.back = button(p, 110, function()
		Panels.open("setup")
	end)
	p.back:SetPoint("BOTTOMLEFT", p, "BOTTOM", 4, 6)
end

local function onNodeClick(self)
	Panels.clickNode(self.kkNode)
	nodeTooltip(self)
end

-- Lays the nodes out once per spec: a column per branch in tree order, and
-- the nodes of no branch in a row under the deepest column.
local function layoutTree(p, spec)
	if p.kkSpec == spec then
		return
	end
	p.kkSpec = spec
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
			b:SetPoint("TOP", p, "TOP", (branch - 2) * COLUMN, -64 - (count[branch] - 1) * ROW)
		else
			local x = (count[0] - 1 - (loose - 1) / 2) * (ICON + 14)
			b:SetPoint("TOP", p, "TOP", x, -68 - deepest * ROW)
		end
		b.kkNode = i
		b:Show()
	end
	for i = spec.nodeN + 1, #p.nodes do
		p.nodes[i]:Hide()
	end
end

local function refreshTree(p)
	local L, Main, P = ns.L, ns.Main, ns.Sim.Progress
	local spec, profile, class = Main.spec(), Main.profile(), Main.class()
	p.title:SetText(L.TALENTS)
	p.respec:SetText(L.RESPEC)
	p.back:SetText(L.BACK)
	if not spec or not profile then
		return
	end
	layoutTree(p, spec)
	local c = P.class(profile, class)
	local level = Main.level()
	local active = P.header(spec, profile, class, level, 1).nodes
	local earned, spent = P.points(spec, profile, class)
	p.points:SetText(string.format(L.TREE_POINTS_FMT, earned - spent, level, spec.pointsPerLevel * level))
	for b = 1, 3 do
		p.heads[b]:SetText(L["BRANCH_" .. class .. "_" .. b])
	end
	local hasBit = ns.Sim.Int.hasBit
	for i = 1, spec.nodeN do
		local b, node = p.nodes[i], spec.nodes[i]
		b.icon:SetTexture(spec.cards[node.card].icon)
		b.corner:SetText(tostring(node.cost))
		b.kkActive = hasBit(active, node.bit)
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
	p.respec:SetEnabled(c.nodes > 0)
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

---------------------------------------------------------------------------
-- The Keep

local function keepTooltip(b)
	local L, Main, P = ns.L, ns.Main, ns.Sim.Progress
	local spec, profile = Main.spec(), Main.profile()
	local i = b.kkNode
	local k = spec.keep[i]
	local key = "KEEP_" .. k.id
	local lines = {
		line(b.kkFace or L[key .. "_FACE"], WHITE),
		line(string.format(L.KEEP_COST_FMT, k.cost), GREY),
	}
	local why = P.whyNotKeep(spec, profile, i)
	if why == "max" then
		lines[3] = line(L.KEEP_MAX, GOLD)
	elseif why == "points" then
		lines[3] = line(L.NODE_POINTS, BAD)
	else
		lines[3] = line(L.KEEP_BUY, GOOD)
	end
	showTooltip(b, L[key], lines)
end

local function onKeepClick(self)
	Panels.clickKeep(self.kkNode)
	keepTooltip(self)
end

local function buildKeep(parent)
	local p = panel(parent, "keep")
	p.title = label(p, "GameFontNormalLarge")
	p.title:SetPoint("TOP", p, "TOP", 0, -10)
	p.sub = label(p)
	p.sub:SetPoint("TOP", p.title, "BOTTOM", 0, -4)
	p.sub:SetWidth(W - 16)
	p.points = label(p)
	p.points:SetPoint("TOP", p.sub, "BOTTOM", 0, -6)
	p.points:SetWidth(W - 16)
	p.rows = {}
	p.respec = button(p, 110, function()
		ns.Sim.Progress.respecKeep(ns.Main.profile())
		Panels.refresh()
	end)
	p.respec:SetPoint("BOTTOMRIGHT", p, "BOTTOM", -4, 6)
	p.back = button(p, 110, function()
		Panels.open("setup")
	end)
	p.back:SetPoint("BOTTOMLEFT", p, "BOTTOM", 4, 6)
end

local function refreshKeep(p)
	local L, Main, P = ns.L, ns.Main, ns.Sim.Progress
	local spec, profile, class = Main.spec(), Main.profile(), Main.class()
	p.title:SetText(L.THE_KEEP)
	p.sub:SetText(L.KEEP_HINT)
	p.respec:SetText(L.RESPEC)
	p.back:SetText(L.BACK)
	if not spec or not profile then
		return
	end
	local level = Main.level()
	local earned, spent, top = P.keepPoints(spec, profile)
	p.points:SetText(string.format(L.KEEP_CAP_FMT, earned - spent, spec.pointsPerLevel * max(top, level)))
	local used = P.header(spec, profile, class, level, 1).keep
	for i = 1, spec.keepN do
		local row = p.rows[i]
		if not row then
			row = iconButton(p, 30)
			row:SetPoint("TOPLEFT", p, "TOPLEFT", 28, -84 - (i - 1) * 46)
			row:SetScript("OnClick", onKeepClick)
			row:SetScript("OnEnter", keepTooltip)
			row.name = cardLine(row, "GameFontNormal")
			row.name:SetPoint("TOPLEFT", row, "TOPRIGHT", 10, 0)
			row.name:SetPoint("RIGHT", p, "RIGHT", -22, 0)
			row.face = cardLine(row)
			row.face:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
			row.face:SetPoint("RIGHT", p, "RIGHT", -22, 0)
			p.rows[i] = row
		end
		local k = spec.keep[i]
		local rank = P.keepRank(spec, profile, i)
		row.kkNode = i
		row.icon:SetTexture(spec.cards[k.card].icon)
		row.icon:SetDesaturated(rank == 0)
		row.corner:SetText(tostring(rank))
		row.name:SetText(string.format(L.KEEP_RANK_FMT, L["KEEP_" .. k.id], rank, k.ranks))
		if used[i] < rank then
			row.kkFace = string.format(L.KEEP_IDLE_FMT, L["KEEP_" .. k.id .. "_FACE"], used[i])
		else
			row.kkFace = L["KEEP_" .. k.id .. "_FACE"]
		end
		row.face:SetText(row.kkFace)
		local why = P.whyNotKeep(spec, profile, i)
		if why == "max" then
			setBorder(row, BORDER_OWNED)
		elseif why == nil then
			setBorder(row, BORDER_OPEN)
		else
			setBorder(row, BORDER_SHUT)
		end
	end
	p.respec:SetEnabled(spent > 0)
end

function Panels.clickKeep(i)
	local Main = ns.Main
	local spec, profile = Main.spec(), Main.profile()
	if not spec or not profile then
		return
	end
	ns.Sim.Progress.buyKeep(spec, profile, i)
	Panels.refresh()
end

---------------------------------------------------------------------------
-- The draft

local function onOfferClick(self)
	Panels.pick(self.kkOffer)
end

-- The card's full name where its name shortens it, then its face and note,
-- each in full.
local function onOfferEnter(self)
	if not self.kkTitle then
		return
	end
	local lines = { line(self.kkFace, WHITE) }
	if self.kkNote then
		lines[2] = line(self.kkNote, GREY)
	end
	showTooltip(self, self.kkTitle, lines)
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

local function buildDraft(parent)
	local p = panel(parent, "draft")
	p.title = label(p, "GameFontNormalLarge")
	p.title:SetPoint("TOP", p, "TOP", 0, -12)
	p.sub = label(p)
	p.sub:SetPoint("TOP", p.title, "BOTTOM", 0, -3)
	p.offers = {}
	for i = 1, 4 do
		local b = CreateFrame("Button", nil, p)
		b:SetSize(W - 16, 50)
		b:SetPoint("TOP", p, "TOP", 0, -50 - (i - 1) * 56)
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
		b:SetScript("OnClick", onOfferClick)
		b:SetScript("OnEnter", onOfferEnter)
		b:SetScript("OnLeave", hideTooltip)
		p.offers[i] = b
	end
	p.skip = button(p, 170, function()
		Panels.pick(0)
	end)
end

local function refreshDraft(p)
	local L = ns.L
	local world = ns.Driver.getWorld()
	if not world then
		return
	end
	local d, spec = world.draft, world.spec
	if d.n == 0 then
		p.title:SetText(L.DRAFT_STARTER)
		p.sub:SetText(L.DRAFT_STARTER_HINT)
	else
		p.title:SetText(d.n == spec.rareDraft and L.DRAFT_RARE or L.DRAFT_TITLE)
		p.sub:SetText(string.format(L.DRAFT_AFTER_FMT, d.n, spec.waveN))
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
			local color, face = RARITY[1], nil
			if rank > 0 then
				b.name:SetText(name .. " " .. ROMAN[rank])
				face = string.format(L.RANK_FACE_FMT, name, ROMAN[rank])
				title = title .. " " .. ROMAN[rank]
			else
				b.name:SetText(name)
				face = L[key .. "_FACE"]
				color = RARITY[card.rarity] or color
			end
			b.face:SetText(face)
			b.name:SetTextColor(color[1], color[2], color[3])
			setBorder(b, offerBorder(card, rank, ns.Sim.Defs))
			local note = Panels.cardNote(card.id, key)
			b.kkTitle, b.kkFace, b.kkNote = title, face, note
			if note then
				b.note:SetText(note)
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
		p.skip:SetText(string.format(L.SKIP_FMT, spec.skipHealBp / 100))
		p.skip:SetEnabled(not waiting)
		p.skip:Show()
	else
		p.skip:Hide()
	end
end

-- Offer i, or 0 for Skip. The next tick applies it and closes the draft;
-- until then the offers stay disabled.
function Panels.pick(i)
	local world = ns.Driver.getWorld()
	local p = frames.draft
	if not world or (p.kkWorld == world and p.kkPicked == world.draft.n) then
		return
	end
	if ns.Sim.queueInput(world, "pick", i) then
		p.kkWorld = world
		p.kkPicked = world.draft.n
		refreshDraft(p)
	end
end

---------------------------------------------------------------------------

local REFRESH = {
	setup = refreshSetup,
	tree = refreshTree,
	keep = refreshKeep,
	draft = refreshDraft,
}

function Panels.create(parent)
	buildSetup(parent)
	buildTree(parent)
	buildKeep(parent)
	buildDraft(parent)
end

-- Fits the panels in an area of w by h pixels, never below MIN_SCALE: a
-- smaller window lets them overflow rather than shrink past legibility.
function Panels.layout(w, h)
	local scale = max(MIN_SCALE, min(1, w / W, h / H))
	for _, p in pairs(frames) do
		p:SetScale(scale)
	end
end

function Panels.current()
	return shown
end

function Panels.show(name)
	for key, p in pairs(frames) do
		if key ~= name and p:IsShown() then
			p:Hide()
		end
	end
	shown = name
	local p = frames[name]
	p:Show()
	REFRESH[name](p)
end

function Panels.hide()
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
		REFRESH[shown](frames[shown])
	end
end
