local addonName, ns = ...

-- The overlay on the tower: its state badge, the ring of a running
-- ultimate and the counters' pips and bars. Board.render reports each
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
-- A counter shows as a row of pips, or as a bar: the tower's width, thin,
-- filled by the counter's share of its cap in the entry's colour. A bar
-- whose value changes costs one SetWidth.
--
-- The rows stand inside the tower's square, stacked up from its bottom
-- edge, and the badge takes its top left quarter, beside the pole of a
-- standard whose cloth hangs on the right: the board keeps every enemy
-- token out of the tower's disc, so none draws where they are. The rows
-- draw over the badge's sublevel and an enemy's health bar.

local Tower = {}
ns.Tower = Tower

-- The share of an icon's side its border takes, trimmed on each edge.
local ICON_TRIM = 0.08
-- The ring: a round mask drawn as a disc, its side a multiple of the
-- tower's, at this alpha while the buff is fresh.
local RING_FILE = 130924
local RING_SCALE = 1.6
local RING_ALPHA = 0.5
-- A pip's side as a share of the tower's, and the gap between pips as a
-- share of a pip.
local PIP_SHARE = 0.16
local PIP_GAP = 0.3
local PIP_MAX = 5
local PIP_ON_R, PIP_ON_G, PIP_ON_B = 1, 0.82, 0.25
local PIP_OFF_R, PIP_OFF_G, PIP_OFF_B = 0.15, 0.15, 0.15
-- A bar's height as a share of the tower's side.
local BAR_SHARE = 0.12
-- The rows' sublevel on the OVERLAY layer (a bar's fill one above): over
-- the badge and the health bars of UI/Bars.lua.
local ROW_SUB = 2

local floor = math.floor

local canvas
local badge, ring
local pipTex = {}
-- A bar row's textures: its back and its fill, anchored to the back's
-- left edge.
local barBack, barFill = {}, {}

-- What the current world's class shows, resolved against its spec:
-- states[i] = { buff = index, card = index, kind = kind, icon, alpha },
-- one of buff, card and kind set; rings[i] = { buff = index, r, g, b };
-- pipRows[i] = { ctr = index, n, per } for pips, or { ctr = index, bar =
-- true, cap, r, g, b } for a bar.
local builtFor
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
local ringOn, ringLen, ringAlpha
local rowShown, rowLit, rowPos = {}, {}, {}
-- A bar's fill as drawn: its width, which the fill keeps while hidden.
local rowFill = {}

local function newTexture(layer, sub, on)
	local t = (on or canvas):CreateTexture(nil, layer, nil, sub)
	t:SetSnapToPixelGrid(false)
	t:SetTexelSnappingBias(0)
	t:Hide()
	return t
end

function Tower.create(parent, board)
	canvas = parent
	badge = newTexture("OVERLAY", 1)
	badge:SetTexCoord(ICON_TRIM, 1 - ICON_TRIM, ICON_TRIM, 1 - ICON_TRIM)
	-- On the board over its background, so under the canvas and the
	-- tower's model alike: a frame level above draws over any layer.
	ring = newTexture("BORDER", 0, board)
	ring:SetTexture(RING_FILE)
end

local function hideRow(j)
	if rowShown[j] then
		local row = pipTex[j]
		if row then
			for k = 1, #row do
				row[k]:Hide()
			end
		end
		if barBack[j] then
			barBack[j]:Hide()
			barFill[j]:Hide()
		end
	end
	rowShown[j] = false
	rowLit[j] = nil
	rowPos[j] = nil
end

local function hideAll()
	if badge and badgeIcon then
		badge:Hide()
	end
	badgeIcon = nil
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
	builtFor = nil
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
	if not class or not content then
		return
	end
	local buffIndex, cardIndex, counterIndex = spec.buffIndex or {}, spec.cardIndex or {}, spec.counterIndex or {}
	local list = content.towerState and content.towerState[class]
	for i = 1, list and #list or 0 do
		local e = list[i]
		local s = { buff = 0, card = 0, kind = 0, icon = e.icon, alpha = (e.alpha or 100) / 100 }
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
		if c then
			pipRowN = pipRowN + 1
			if e.bar then
				pipRows[pipRowN] = { ctr = c, bar = true, cap = spec.counters[c].cap,
					r = (e.r or 255) / 255, g = (e.g or 255) / 255, b = (e.b or 255) / 255 }
			else
				local n = e.n or 1
				if n > PIP_MAX then
					n = PIP_MAX
				end
				pipRows[pipRowN] = { ctr = c, n = n, per = e.per or 1 }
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

local function pipRow(j, n)
	local row = pipTex[j]
	if not row then
		row = {}
		pipTex[j] = row
	end
	for k = #row + 1, n do
		row[k] = newTexture("OVERLAY", ROW_SUB)
	end
	return row
end

-- Bar row j's textures, made on first use.
local function barRow(j)
	local back = barBack[j]
	if not back then
		back = newTexture("OVERLAY", ROW_SUB)
		back:SetColorTexture(PIP_OFF_R, PIP_OFF_G, PIP_OFF_B, 1)
		local fill = newTexture("OVERLAY", ROW_SUB + 1)
		fill:SetPoint("TOPLEFT", back, "TOPLEFT", 0, 0)
		fill:SetPoint("BOTTOMLEFT", back, "BOTTOMLEFT", 0, 0)
		barBack[j], barFill[j] = back, fill
	end
	return back, barFill[j]
end

-- Bar row j for value v at y over the tower's bottom edge: the back set
-- on a relayout, the fill's colour when it first shows, its width when it
-- changes.
local function renderBar(j, p, v, towerTex, px, y, relayout)
	local back, fill = barRow(j)
	if relayout or rowPos[j] ~= y then
		back:SetSize(px, px * BAR_SHARE)
		back:SetPoint("BOTTOM", towerTex, "BOTTOM", 0, y)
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
	local width = px * share
	if rowFill[j] ~= width then
		fill:SetWidth(width)
		rowFill[j] = width
	end
end

-- Rows of pips and bars inside the tower's square, one per counter above
-- 0, stacked up from its bottom edge in order with no gap for the rows
-- that do not show.
local function renderPips(world, towerTex, px, relayout)
	local values = world.ctr and world.ctr.value
	local side = px * PIP_SHARE
	local gap = side * PIP_GAP
	local y = gap
	for j = 1, pipRowN do
		local p = pipRows[j]
		local v = values and values[p.ctr] or 0
		if v > 0 and p.bar then
			renderBar(j, p, v, towerTex, px, y, relayout)
			y = y + px * BAR_SHARE + gap
		elseif v > 0 then
			local row = pipRow(j, p.n)
			if relayout or rowPos[j] ~= y then
				for k = 1, p.n do
					local t = row[k]
					t:SetSize(side, side)
					t:SetPoint("BOTTOM", towerTex, "BOTTOM", (k - (p.n + 1) / 2) * (side + gap), y)
				end
				rowPos[j] = y
			end
			if not rowShown[j] then
				for k = 1, p.n do
					row[k]:Show()
				end
				rowShown[j] = true
			end
			local lit = floor(v / p.per)
			if lit > p.n then
				lit = p.n
			end
			if rowLit[j] ~= lit then
				for k = 1, p.n do
					if k <= lit then
						row[k]:SetColorTexture(PIP_ON_R, PIP_ON_G, PIP_ON_B, 1)
					else
						row[k]:SetColorTexture(PIP_OFF_R, PIP_OFF_G, PIP_OFF_B, 1)
					end
				end
				rowLit[j] = lit
			end
			y = y + side + gap
		elseif rowShown[j] then
			hideRow(j)
		end
	end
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
			badge:SetPoint("BOTTOMRIGHT", towerTex, "CENTER", 0, 0)
			badge:SetPoint("TOPLEFT", towerTex, "TOPLEFT", 0, 0)
		end
		placeRing(towerTex, towerPx)
		anchoredTo, anchoredPx = towerTex, towerPx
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
			end
		else
			badge:Hide()
		end
		badgeIcon = icon
	end

	renderRing(world)
	renderPips(world, towerTex, towerPx, relayout)
	frame = frame + 1
end

-- The tower's opacity for its current state.
function Tower.alpha()
	return towerAlpha
end
