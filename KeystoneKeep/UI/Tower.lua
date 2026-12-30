local addonName, ns = ...

-- The overlay on the tower: its state badge, the ring of a running
-- ultimate and the counters' icons and bars. Board.render reports each
-- live entity whose look is hidden (a slot ward that stands for a state)
-- through noteHidden(), then calls render() once after its entity loop
-- with the tower's texture and drawn size.
--
-- The looks come from Content.towerState, ultRing and pips
-- (Content/Looks.lua), keyed by the run's class and resolved against its
-- compiled content once per world. The badge and the ring are anchored to
-- the tower's texture, so they follow it without a call per frame; every
-- widget call below runs only when what it shows changes.
--
-- The badge shows the first state that holds, unless the tower's model
-- (UI/Skin.lua) shows that state's own display: a Druid's Cat model needs
-- no Cat Form icon. A tower drawn without a model, or whose model shows
-- something else (a Warrior's standard), keeps its badge.
--
-- A counter shows as an icon with its count, or as a bar. The icon is
-- that of the card (or, where no one card fills it, the ability) that
-- fills the counter, so that it says which counter it is; the count, in
-- outlined type at its bottom right, is the whole units held; a gold edge
-- in place of the black one marks it full. A counter whose entry names
-- cards shows only while one is owned. The icons stand side by side in one
-- row centred under the tower, and a bar, wider than the tower and filled
-- by the counter's share of its cap in the entry's colour, stands there
-- too. A bar whose value changes costs one SetWidth. The badge has a black
-- edge and a thin gold line, which tell it from a counter.
--
-- Hovering the tower or the counters shows a GameTooltip: the state's
-- name, then each shown counter's name, value over cap and what it does.
-- The tooltip reads what the last render drew, and redraws when that
-- changes.
--
-- The counters stand under the tower's square, their top far enough below
-- its bottom edge to clear a model's boots, and draw over the badge's
-- sublevel and an enemy's health bar: an enemy behind one is partly
-- hidden. The badge takes the square's top left quarter, beside the pole
-- of a standard whose cloth hangs on the right: the board keeps every
-- enemy token out of the tower's disc, so none draws where it is. While
-- the hero shows, whose legs fill that quarter, the badge stands over its
-- head instead, right under the ability rows, and the hover area reaches
-- up to it.

local Tower = {}
ns.Tower = Tower

-- The share of an icon's side its border takes, trimmed on each edge.
local ICON_TRIM = 0.08
-- The ring: a round mask drawn as a disc, its side a multiple of the
-- tower's, at this alpha while the buff is fresh.
local RING_FILE = 130924
local RING_SCALE = 1.6
local RING_ALPHA = 0.5
-- A counter's icon side, the gap between icons and the width of an icon's
-- edge, as shares of the tower's side.
local ICON_SHARE = 0.516
local ICON_GAP = 0.12
local ICON_EDGE = 0.04
-- How far the counters' top stands under the tower's bottom edge.
local ROW_TOP = 0.46
-- A count's font size as a share of the tower's side, and its file's font.
local COUNT_SHARE = 12 / 34
local COUNT_FONT = "GameFontHighlight"
-- The badge's black edge and the gold line outside it, as shares of the
-- tower's side.
local EDGE_BLACK = 0.02
local EDGE_GOLD = 0.012
local GOLD_R, GOLD_G, GOLD_B = 1, 0.82, 0.25
local BAR_OFF = 0.15
-- A bar's width and height as shares of the tower's side.
local BAR_WIDE = 2.5
local BAR_SHARE = 0.2
-- The counters' lowest sublevel on the OVERLAY layer (an icon's edge or a
-- bar's back; the icon or the fill one above, the count two): over the
-- badge and the health bars of UI/Bars.lua.
local ROW_SUB = 2

local floor = math.floor

local canvas
local badge, ring, badgeGold, badgeBlack
-- The mouse areas: the tower's, and the one under it over the counters.
local hover, rowHover
-- A counter's icon, its edge and its count, by row.
local iconTex, iconFile, edgeTex, countText = {}, {}, {}, {}
-- A bar row's textures: its back and its fill, anchored to the back's
-- left edge.
local barBack, barFill = {}, {}

-- What the current world's class shows, resolved against its spec:
-- states[i] = { buff = index, card = index, kind = kind, icon, alpha },
-- one of buff, card and kind set; rings[i] = { buff = index, r, g, b };
-- pipRows[i] = { ctr = index, id, cap, n, per, icon, cards } for an icon,
-- which shows at most n counts of per points each, or
-- { ctr = index, id, cap, bar = true, r, g, b } for a bar; cards is the
-- indexes of the cards that show the row, or nil. id is the counter's
-- content id, the tooltip's key.
local builtFor, builtClass
local states, stateN = {}, 0
local rings, ringN = {}, 0
local pipRows, pipRowN = {}, 0

-- The kinds noteHidden saw, by the number of the render they were seen in.
local kindSeen = {}
local frame = 1

-- What is drawn, so that only a change makes a call.
local towerAlpha = 1
local badgeIcon
local anchoredTo, anchoredPx
-- How far the badge stands above its quarter of the square, as placed.
local badgeUp
local ringOn, ringLen, ringAlpha
-- rowLit is an icon's count as written, rowPos its left or a bar's top.
local rowShown, rowLit, rowPos, rowFull = {}, {}, {}, {}
-- The counters' mouse area as sized, 0 by 0 while hidden.
local areaW, areaH = 0, 0
-- What the last render showed, for the tooltip: the state, and each row's
-- value, 0 for a row not shown.
local shownState, shownValue = nil, {}
local worldNow
-- The mouse area under the pointer, or nil.
local hovering
local tipState, tipValue = nil, {}
-- A bar's fill as drawn: its width, which the fill keeps while hidden.
local rowFill = {}

local function newTexture(layer, sub, on)
	local t = (on or canvas):CreateTexture(nil, layer, nil, sub)
	t:SetSnapToPixelGrid(false)
	t:SetTexelSnappingBias(0)
	t:Hide()
	return t
end

-- A counter's value or cap in the row's own unit, one count being
-- per points: the Warlock's shards count tenths, the tooltip says shards.
local function unit(x, per)
	x = x / per
	return x == floor(x) and ("%.0f"):format(x) or ("%.1f"):format(x)
end

local function showTip()
	local Api, L = ns.Api, ns.L
	if not (Api and L and worldNow) then
		return
	end
	local lines = {}
	if shownState then
		local key = "HEROSTATE_" .. builtClass .. "_" .. shownState.key
		lines[#lines + 1] = { text = L[key], r = GOLD_R, g = GOLD_G, b = GOLD_B }
	end
	tipState = shownState
	for j = 1, pipRowN do
		local v = shownValue[j] or 0
		tipValue[j] = v
		if v > 0 then
			local p = pipRows[j]
			local key = "PIP_" .. builtClass .. "_" .. p.id
			lines[#lines + 1] = { text = L.PIP_VALUE_FMT:format(L[key], unit(v, p.per or 1), unit(p.cap, p.per or 1)), r = GOLD_R, g = GOLD_G, b = GOLD_B }
			lines[#lines + 1] = { text = L[key .. "_TIP"], r = 0.8, g = 0.8, b = 0.8 }
		end
	end
	if #lines > 0 then
		Api.showTooltip(hover, L.HERO_TIP, lines)
	else
		Api.hideTooltip(hover)
	end
end

local function stopHover(area)
	if hovering and hovering == area then
		hovering = nil
		if ns.Api then
			ns.Api.hideTooltip(hover)
		end
	end
end

local function mouseArea(parent, board)
	local f = CreateFrame("Frame", nil, parent)
	f:EnableMouse(true)
	f:Hide()
	f:SetScript("OnEnter", function(self)
		hovering = self
		showTip()
	end)
	f:SetScript("OnLeave", stopHover)
	-- The frame takes the mouse where the board's click (placing the
	-- placeable) used to receive it: pass it on.
	f:SetScript("OnMouseDown", function(_, button)
		local click = board:GetScript("OnMouseDown")
		if click then
			click(board, button)
		end
	end)
	return f
end

function Tower.create(parent, board)
	canvas = parent
	badge = newTexture("OVERLAY", 1)
	badge:SetTexCoord(ICON_TRIM, 1 - ICON_TRIM, ICON_TRIM, 1 - ICON_TRIM)
	badgeBlack = newTexture("OVERLAY", 0)
	badgeBlack:SetColorTexture(0, 0, 0, 1)
	badgeGold = newTexture("OVERLAY", -1)
	badgeGold:SetColorTexture(GOLD_R, GOLD_G, GOLD_B, 1)
	hover = mouseArea(parent, board)
	rowHover = mouseArea(parent, board)
	-- On the board over its background, so under the canvas and the
	-- tower's model alike: a frame level above draws over any layer.
	ring = newTexture("BORDER", 0, board)
	ring:SetTexture(RING_FILE)
end

local function hideRow(j)
	if rowShown[j] then
		if iconTex[j] then
			iconTex[j]:Hide()
			edgeTex[j]:Hide()
			countText[j]:Hide()
		end
		if barBack[j] then
			barBack[j]:Hide()
			barFill[j]:Hide()
		end
	end
	rowShown[j] = false
	rowLit[j] = nil
	rowPos[j] = nil
	rowFull[j] = nil
	shownValue[j] = 0
end

local function hideAll()
	if badge and badgeIcon then
		badge:Hide()
		badgeBlack:Hide()
		badgeGold:Hide()
	end
	badgeIcon = nil
	shownState = nil
	if hover and hover:IsShown() then
		stopHover(hover)
		hover:Hide()
	end
	if areaW > 0 then
		stopHover(rowHover)
		rowHover:Hide()
		areaW, areaH = 0, 0
	end
	if ring and ringOn then
		ring:Hide()
	end
	ringOn, ringLen, ringAlpha = nil, nil, nil
	for j = 1, pipRowN do
		hideRow(j)
	end
	anchoredTo, anchoredPx = nil, nil
	towerAlpha = 1
end

function Tower.reset()
	hideAll()
	builtFor, builtClass, worldNow = nil, nil, nil
	stateN, ringN, pipRowN = 0, 0, 0
	frame = frame + 1
end

function Tower.onEvent(kind, a, b, x, y, v) end

-- Every kind is kept: the first render of a world notes its wards before
-- the class's looks are resolved.
function Tower.noteHidden(kind, id)
	kindSeen[kind] = frame
end

-- The icon of the card that places a ward of kind, or nil.
local function wardCardIcon(spec, kind)
	local cards, wards = spec.cards, spec.wards
	for c = 1, spec.cardN or 0 do
		local w = cards[c].ward
		if w and w > 0 and wards[w].kind == kind and cards[c].icon and cards[c].icon > 0 then
			return cards[c].icon
		end
	end
	return nil
end

-- Resolves the class's looks against spec. Entries naming what the spec
-- lacks are left out.
local function build(world)
	local spec = world.spec
	builtFor = spec
	stateN, ringN, pipRowN = 0, 0, 0
	local header, content = world.header, ns.Content
	local class = header and header.class
	builtClass = class
	if not class or not content then
		return
	end
	local buffIndex, cardIndex, counterIndex = spec.buffIndex or {}, spec.cardIndex or {}, spec.counterIndex or {}
	local list = content.towerState and content.towerState[class]
	for i = 1, list and #list or 0 do
		local e = list[i]
		local s = { buff = 0, card = 0, kind = 0, icon = e.icon, alpha = (e.alpha or 100) / 100,
			key = e.buff or e.card or e.kind }
		local ok = false
		if e.buff then
			s.buff = buffIndex[e.buff] or 0
			ok = s.buff > 0
		elseif e.card then
			s.card = cardIndex[e.card] or 0
			ok = s.card > 0
		elseif e.kind then
			s.kind = e.kind
			s.icon = s.icon or wardCardIcon(spec, e.kind)
			ok = true
		end
		if ok then
			stateN = stateN + 1
			states[stateN] = s
		end
	end
	list = content.ultRing and content.ultRing[class]
	for i = 1, list and #list or 0 do
		local e = list[i]
		local b = buffIndex[e.buff]
		if b then
			ringN = ringN + 1
			rings[ringN] = { buff = b, r = (e.r or 255) / 255, g = (e.g or 255) / 255, b = (e.b or 255) / 255 }
		end
	end
	list = content.pips and content.pips[class]
	for i = 1, list and #list or 0 do
		local e = list[i]
		local c = counterIndex[e.ctr]
		local cards
		if c and e.cards then
			cards = {}
			for k = 1, #e.cards do
				cards[#cards + 1] = cardIndex[e.cards[k]]
			end
			-- Cards the spec lacks leave the row out.
			if #cards == 0 then
				c = nil
			end
		end
		if c then
			pipRowN = pipRowN + 1
			local r, g, b = (e.r or 255) / 255, (e.g or 255) / 255, (e.b or 255) / 255
			local cap = spec.counters[c].cap
			if e.bar then
				pipRows[pipRowN] = { ctr = c, id = e.ctr, bar = true, cap = cap, r = r, g = g, b = b, cards = cards }
			else
				pipRows[pipRowN] = { ctr = c, id = e.ctr, cap = cap, n = e.n or 1, per = e.per or 1, icon = e.icon,
					cards = cards }
			end
		end
	end
end

-- The first state that holds, or nil.
local function currentState(world)
	local Buff = ns.Sim and ns.Sim.Buff
	local hasBuf = Buff and world.buf
	local picks = world.card and world.card.picks
	for i = 1, stateN do
		local s = states[i]
		if s.buff > 0 then
			if hasBuf and Buff.left(world, s.buff) > 0 then
				return s
			end
		elseif s.card > 0 then
			if picks and (picks[s.card] or 0) > 0 then
				return s
			end
		elseif kindSeen[s.kind] == frame then
			return s
		end
	end
	return nil
end

-- How far the badge stands above its quarter of the square: 0, or while
-- the hero shows, what brings its gold line up to Skin.top, where the
-- ability rows start. In game a bare head ended 10 to 11 arena units
-- under Skin.top, and the badge with its edges is 9 high.
local function badgeLift(scale, px)
	local Skin = ns.Skin
	if not Skin or not Skin.shown() or Skin.state() ~= nil or Skin.heroStatus() ~= "shown" then
		return 0
	end
	return Skin.top(scale) - px * (0.5 + EDGE_BLACK + EDGE_GOLD)
end

local function placeRing(towerTex, px)
	local d = px * (RING_SCALE - 1) / 2
	ring:ClearAllPoints()
	ring:SetPoint("TOPLEFT", towerTex, "TOPLEFT", -d, d)
	ring:SetPoint("BOTTOMRIGHT", towerTex, "BOTTOMRIGHT", d, -d)
end

local function renderRing(world)
	local Buff = ns.Sim and ns.Sim.Buff
	local on, left
	if Buff and world.buf then
		for i = 1, ringN do
			local l = Buff.left(world, rings[i].buff)
			if l > 0 then
				on, left = rings[i], l
				break
			end
		end
	end
	if not on then
		if ringOn then
			ring:Hide()
			ringOn, ringLen, ringAlpha = nil, nil, nil
		end
		return
	end
	if ringOn ~= on then
		ring:SetVertexColor(on.r, on.g, on.b)
		ring:Show()
		ringOn, ringLen, ringAlpha = on, left, nil
	end
	-- A refresh lengthens what the ring drains from.
	if left > ringLen then
		ringLen = left
	end
	local a = RING_ALPHA * left / ringLen
	if ringAlpha ~= a then
		ring:SetAlpha(a)
		ringAlpha = a
	end
end

-- Row j's icon, with its edge and its count, made on first use. The
-- textures outlive a world and its class, so the file is set again
-- whenever it differs.
local function rowIcon(j, file)
	local t = iconTex[j]
	if not t then
		t = newTexture("OVERLAY", ROW_SUB + 1)
		t:SetTexCoord(ICON_TRIM, 1 - ICON_TRIM, ICON_TRIM, 1 - ICON_TRIM)
		iconTex[j] = t
		edgeTex[j] = newTexture("OVERLAY", ROW_SUB)
		local text = canvas:CreateFontString(nil, "OVERLAY", COUNT_FONT)
		text:SetDrawLayer("OVERLAY", ROW_SUB + 2)
		text:Hide()
		countText[j] = text
	end
	if iconFile[j] ~= file then
		t:SetTexture(file)
		iconFile[j] = file
	end
	return t, edgeTex[j], countText[j]
end

-- Whether one of the cards that show a row is owned.
local function cardsOwned(world, cards)
	local picks = world.card and world.card.picks
	for k = 1, #cards do
		if picks and (picks[cards[k]] or 0) > 0 then
			return true
		end
	end
	return false
end

-- Bar row j's textures, made on first use.
local function barRow(j)
	local back = barBack[j]
	if not back then
		back = newTexture("OVERLAY", ROW_SUB)
		back:SetColorTexture(BAR_OFF, BAR_OFF, BAR_OFF, 1)
		local fill = newTexture("OVERLAY", ROW_SUB + 1)
		fill:SetPoint("TOPLEFT", back, "TOPLEFT", 0, 0)
		fill:SetPoint("BOTTOMLEFT", back, "BOTTOMLEFT", 0, 0)
		barBack[j], barFill[j] = back, fill
	end
	return back, barFill[j]
end

-- Bar row j for value v, its top at y from the tower's bottom edge: the
-- back set on a relayout, the fill's colour when it first shows, its width
-- when it changes.
local function renderBar(j, p, v, towerTex, px, y, relayout)
	local back, fill = barRow(j)
	if relayout or rowPos[j] ~= y then
		back:SetSize(px * BAR_WIDE, px * BAR_SHARE)
		back:SetPoint("TOP", towerTex, "BOTTOM", 0, y)
		rowPos[j] = y
	end
	if not rowShown[j] then
		fill:SetColorTexture(p.r, p.g, p.b, 1)
		back:Show()
		fill:Show()
		rowShown[j] = true
	end
	local share = p.cap > 0 and v / p.cap or 1
	if share > 1 then
		share = 1
	end
	local width = px * BAR_WIDE * share
	if rowFill[j] ~= width then
		fill:SetWidth(width)
		rowFill[j] = width
	end
end

-- Sizes the counters' mouse area, from the tower's bottom edge down to
-- what they reach, so that no gap parts it from the tower's.
local function placeArea(towerTex, w, h)
	if areaW == w and areaH == h then
		return
	end
	if w == 0 then
		stopHover(rowHover)
		rowHover:Hide()
	else
		rowHover:SetSize(w, h)
		rowHover:SetPoint("TOP", towerTex, "BOTTOM", 0, 0)
		if areaW == 0 then
			rowHover:Show()
		end
	end
	areaW, areaH = w, h
end

-- One icon or bar a counter above 0 (and, where the entry names cards,
-- with one owned), in the entries' order with no place kept for the others:
-- the icons side by side in one row, the bars under it, all centred under
-- the tower.
local function renderCounters(world, towerTex, px, relayout)
	local values = world.ctr and world.ctr.value
	local icons = 0
	for j = 1, pipRowN do
		local p = pipRows[j]
		local v = values and values[p.ctr] or 0
		if v > 0 and p.cards and not cardsOwned(world, p.cards) then
			v = 0
		end
		shownValue[j] = v
		if v > 0 and not p.bar then
			icons = icons + 1
		end
	end
	local side, gap, edge = px * ICON_SHARE, px * ICON_GAP, px * ICON_EDGE
	local top = -px * ROW_TOP
	local rowW = icons > 0 and icons * side + (icons - 1) * gap or 0
	local x, y = -rowW / 2, top
	local areaWide, bottom = 0, top
	if icons > 0 then
		areaWide, bottom = rowW + 2 * edge, top - side - edge
		y = top - side - gap
	end
	for j = 1, pipRowN do
		local p = pipRows[j]
		local v = shownValue[j]
		if v > 0 and p.bar then
			renderBar(j, p, v, towerTex, px, y, relayout)
			bottom = y - px * BAR_SHARE
			if areaWide < px * BAR_WIDE then
				areaWide = px * BAR_WIDE
			end
			y = bottom - gap
		elseif v > 0 then
			local icon, back, text = rowIcon(j, p.icon)
			if relayout or rowPos[j] ~= x then
				icon:SetSize(side, side)
				back:SetPoint("TOPLEFT", icon, "TOPLEFT", -edge, edge)
				back:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", edge, -edge)
				text:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 0, edge)
				local file = text:GetFont()
				text:SetFont(file, px * COUNT_SHARE, "OUTLINE")
				icon:SetPoint("TOPLEFT", towerTex, "BOTTOM", x, top)
				rowPos[j] = x
			end
			if not rowShown[j] then
				back:Show()
				icon:Show()
				text:Show()
				rowShown[j] = true
			end
			local count = floor(v / p.per)
			if count > p.n then
				count = p.n
			end
			if rowLit[j] ~= count then
				text:SetText(("%.0f"):format(count))
				rowLit[j] = count
			end
			local full = count == p.n
			if rowFull[j] ~= full then
				if full then
					back:SetColorTexture(GOLD_R, GOLD_G, GOLD_B, 1)
				else
					back:SetColorTexture(0, 0, 0, 1)
				end
				rowFull[j] = full
			end
			x = x + side + gap
		elseif rowShown[j] then
			hideRow(j)
		end
	end
	placeArea(towerTex, areaWide, areaWide > 0 and -bottom or 0)
end

-- towerTex is nil while the tower is not on the board.
function Tower.render(world, scale, now, towerTex, towerPx)
	if not badge then
		return
	end
	if not towerTex or not towerPx or not world.spec then
		hideAll()
		frame = frame + 1
		return
	end
	if world.spec ~= builtFor then
		hideAll()
		build(world)
	end
	local relayout = anchoredTo ~= towerTex or anchoredPx ~= towerPx
	if relayout then
		if anchoredTo ~= towerTex then
			badge:ClearAllPoints()
			hover:ClearAllPoints()
			hover:SetAllPoints(towerTex)
		end
		local black, gold = towerPx * EDGE_BLACK, towerPx * (EDGE_BLACK + EDGE_GOLD)
		badgeBlack:SetPoint("TOPLEFT", badge, "TOPLEFT", -black, black)
		badgeBlack:SetPoint("BOTTOMRIGHT", badge, "BOTTOMRIGHT", black, -black)
		badgeGold:SetPoint("TOPLEFT", badge, "TOPLEFT", -gold, gold)
		badgeGold:SetPoint("BOTTOMRIGHT", badge, "BOTTOMRIGHT", gold, -gold)
		placeRing(towerTex, towerPx)
		anchoredTo, anchoredPx = towerTex, towerPx
	end
	local up = badgeLift(scale, towerPx)
	if relayout or badgeUp ~= up then
		-- Over the head it is centred on the tower.
		local x = up > 0 and towerPx / 4 or 0
		badge:SetPoint("BOTTOMRIGHT", towerTex, "CENTER", x, up)
		badge:SetPoint("TOPLEFT", towerTex, "TOPLEFT", x, up)
		hover:SetPoint("TOPLEFT", towerTex, "TOPLEFT", 0, up)
		badgeUp = up
	end

	local s = currentState(world)
	local alpha = s and s.alpha or 1
	if towerTex.kkAlpha ~= alpha then
		towerTex:SetAlpha(alpha)
		towerTex.kkAlpha = alpha
	end
	towerAlpha = alpha
	local icon = s and s.icon
	local Skin = ns.Skin
	if icon and Skin and Skin.shown() then
		local b, c = Skin.state()
		if b ~= nil and ((s.buff > 0 and s.buff == b) or (s.card > 0 and s.card == c)) then
			icon = nil
		end
	end
	if badgeIcon ~= icon then
		if icon then
			badge:SetTexture(icon)
			if not badgeIcon then
				badge:Show()
				badgeBlack:Show()
				badgeGold:Show()
			end
		else
			badge:Hide()
			badgeBlack:Hide()
			badgeGold:Hide()
		end
		badgeIcon = icon
	end

	renderRing(world)
	renderCounters(world, towerTex, towerPx, relayout)
	worldNow, shownState = world, s
	if not hover:IsShown() then
		hover:Show()
	end
	if hovering then
		local changed = tipState ~= s
		for j = 1, pipRowN do
			if tipValue[j] ~= shownValue[j] then
				changed = true
			end
		end
		if changed then
			showTip()
		end
	end
	frame = frame + 1
end

-- The tower's opacity for its current state.
function Tower.alpha()
	return towerAlpha
end
