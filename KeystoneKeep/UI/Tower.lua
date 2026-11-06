local addonName, ns = ...

-- The overlay on the tower: its state badge, the ring of a running
-- ultimate and the counter pips. Board.render reports each live entity
-- whose look is hidden (a slot ward that stands for a state) through
-- noteHidden(), then calls render() once after its entity loop with the
-- tower's texture and drawn size.
--
-- The looks come from Content.towerState, ultRing and pips (Content/Looks.lua),
-- keyed by the run's class and resolved against its compiled content once
-- per world. The badge and the ring are anchored to the tower's texture, so
-- they follow it without a call per frame; every widget call below runs
-- only when what it shows changes.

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

local floor = math.floor

local canvas
local badge, ring
local pipTex = {}

-- What the current world's class shows, resolved against its spec:
-- states[i] = { buff = index, card = index, kind = kind, icon, alpha },
-- one of buff, card and kind set; rings[i] = { buff = index, r, g, b };
-- pipRows[i] = { ctr = index, n, per }.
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
	local row = pipTex[j]
	if row and rowShown[j] then
		for k = 1, #row do
			row[k]:Hide()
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
	for j = 1, #pipTex do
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
			local n = e.n or 1
			if n > PIP_MAX then
				n = PIP_MAX
			end
			pipRows[pipRowN] = { ctr = c, n = n, per = e.per or 1 }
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
		row[k] = newTexture("OVERLAY", 0)
	end
	return row
end

-- Rows of pips under the tower, one per counter above 0, stacked in
-- order with no gap for the rows that do not show.
local function renderPips(world, towerTex, px, relayout)
	local values = world.ctr and world.ctr.value
	local side = px * PIP_SHARE
	local gap = side * PIP_GAP
	local pos = 0
	for j = 1, pipRowN do
		local p = pipRows[j]
		local v = values and values[p.ctr] or 0
		if v > 0 then
			pos = pos + 1
			local row = pipRow(j, p.n)
			if relayout or rowPos[j] ~= pos then
				local y = -(gap + (pos - 1) * (side + gap))
				for k = 1, p.n do
					local t = row[k]
					t:SetSize(side, side)
					t:SetPoint("TOP", towerTex, "BOTTOM", (k - (p.n + 1) / 2) * (side + gap), y)
				end
				rowPos[j] = pos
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
			badge:SetPoint("TOPLEFT", towerTex, "CENTER", 0, 0)
			badge:SetPoint("BOTTOMRIGHT", towerTex, "BOTTOMRIGHT", 0, 0)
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
