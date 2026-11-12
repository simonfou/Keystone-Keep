local addonName, ns = ...

-- The name and icon of each ability the tower fires, stacked above it for
-- a moment. Board.onEvent passes every drained event on, and Board.isTowerId
-- tells the tower's own events from the others.
--
-- An ability is named after what puts it on the tower: a card (its card
-- name and icon), a tree node (the node's name and its icon) or the
-- placeable. An ability that Content.towerAbility lists takes its own
-- name and icon from there instead: a kit ability no card lists, or a
-- spell a card lists beside the one the card is named for. What fires in
-- an ability's place, or as a buff it starts ends, takes its name. The
-- base attack and what fires in its place get no row. A card that
-- Content.cardLook gives a look reads by that look while the look's card
-- is owned (Labels.cardKey), here and in the draft. The shot, area and
-- interrupt events name the ability; a buff ability pushes its shot
-- before the buff starts, so buff events need no row of their own, and
-- they carry no source to tell the tower's buffs from those a trigger
-- starts.
--
-- Rows keep their place while they show: a refire refreshes its row, a
-- new ability takes a free row or replaces the one closest to its end.

local Labels = {}
ns.Labels = Labels

local ROWS = 4
local SHOW_SECONDS = 1
local FADE_SECONDS = 0.3
local ICON = 12
local ICON_GAP = 2
local ROW_HEIGHT = 12
-- Above the tower's top edge, or the model's while it shows, and drawn
-- over the entities and the model. The rows stay inside the board, over
-- the model's top if they must.
local ROW_LIFT = 1
-- Levels over the canvas: the rows draw under the announcement band
-- (UI/Announce.lua, one level higher) and the window's overlay.
local LEVEL_LIFT = 3
local ICON_TRIM = 0.08
local PENDING_MAX = 64

local canvas
local rowFrame, rowIcon, rowText = {}, {}, {}
-- The ability content id a row shows (nil: free), when it hides, its
-- alpha and its icon, as last set.
local rowAbility, rowEnd, rowAlpha, rowFile = {}, {}, {}, {}
local placedX, placedY

-- The abilities the tower fired since the last render, oldest first.
local pending, pendingN = {}, 0

-- The current world's names: ability content id -> locale key and icon;
-- and by card id, whether each of the class's looks was on.
local builtFor, builtClass
local keyOf, iconOf = {}, {}
local builtLook = {}
local rowKey = {}

-- The class's looks (Content.cardLook), or nil.
local function looksOf(class)
	local Content = ns.Content
	return class and Content and Content.cardLook and Content.cardLook[class]
end

-- Whether look (a Content.cardLook entry) is on in a run of spec whose
-- card picks are picks: its card is owned.
local function lookOn(spec, look, picks)
	local c = picks and spec.cardIndex and spec.cardIndex[look.card]
	return c ~= nil and (picks[c] or 0) > 0
end

-- The locale key and icon card index c of spec reads by in a run of class
-- whose card picks are picks (nil: no run): LOOK_<class>_<id> and the
-- look's icon while the card's look is on, else CARD_<id> and the card's
-- own icon. The key's _FACE, _NOTE and _TIP follow it.
function Labels.cardKey(spec, class, picks, c)
	local card = spec.cards[c]
	local looks = looksOf(class)
	local look = looks and looks[card.id]
	if look and lookOn(spec, look, picks) then
		return "LOOK_" .. tostring(class) .. "_" .. card.id, look.icon
	end
	return "CARD_" .. card.id, card.icon
end

-- Whether a look of the class turned on or off since the names were
-- built.
local function looksMoved(spec, class, picks)
	local looks = looksOf(class)
	if not looks then
		return false
	end
	for id, look in pairs(looks) do
		if (builtLook[id] or false) ~= lookOn(spec, look, picks) then
			return true
		end
	end
	return false
end

function Labels.create(parent, board)
	canvas = parent
	local level = parent:GetFrameLevel() + LEVEL_LIFT
	for k = 1, ROWS do
		local f = CreateFrame("Frame", nil, parent)
		f:SetFrameLevel(level)
		f:SetSize(1, ROW_HEIGHT)
		local text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		text:SetPoint("BOTTOM", f, "BOTTOM", (ICON + ICON_GAP) / 2, 0)
		local icon = f:CreateTexture(nil, "OVERLAY")
		icon:SetSize(ICON, ICON)
		icon:SetPoint("RIGHT", text, "LEFT", -ICON_GAP, 0)
		icon:SetTexCoord(ICON_TRIM, 1 - ICON_TRIM, ICON_TRIM, 1 - ICON_TRIM)
		f:Hide()
		rowFrame[k], rowIcon[k], rowText[k] = f, icon, text
	end
end

local function freeRow(k)
	if rowAbility[k] then
		rowFrame[k]:Hide()
	end
	rowAbility[k], rowEnd[k], rowKey[k] = nil, nil, nil
end

function Labels.reset()
	for k = 1, #rowFrame do
		freeRow(k)
	end
	pendingN = 0
	placedX, placedY = nil, nil
	builtFor, builtClass = nil, nil
	for id in pairs(builtLook) do
		builtLook[id] = nil
	end
end

function Labels.onEvent(kind, a, b, x, y, v)
	local id
	if kind == "shot" or kind == "interrupt" then
		id = v
	elseif kind == "area" then
		id = b
	else
		return
	end
	local Board = ns.Board
	if not id or id <= 0 or not (Board and Board.isTowerId and Board.isTowerId(a)) then
		return
	end
	if pendingN < PENDING_MAX then
		pendingN = pendingN + 1
		pending[pendingN] = id
	end
end

-- Names ability index a (and nothing that already has a name, or that
-- gets no row) after key and icon.
local function claim(spec, a, key, icon)
	if a and a > 0 then
		local id = spec.abilities[a].id
		if keyOf[id] == nil then
			keyOf[id], iconOf[id] = key, icon
		end
	end
end

-- A card's abilities, and its ward's abilities and burst. A trigger fires
-- only an ability that a list puts on the tower or a ward, so the lists
-- name all that triggers fire.
local function claimCard(spec, card, key, icon)
	for k = 1, card.abilityN or 0 do
		claim(spec, card.abilities[k], key, icon)
	end
	if (card.ward or 0) > 0 then
		local w = spec.wards[card.ward]
		for k = 1, w.abilityN or 0 do
			claim(spec, w.abilities[k], key, icon)
		end
		claim(spec, w.burst, key, icon)
	end
end

-- Names what fires in the place of each named ability, or when a buff
-- it starts ends, after that ability, two links deep.
local function follow(spec)
	local abilities, buffs = spec.abilities, spec.buffs
	for _ = 1, 2 do
		for a = 1, spec.abilityN or 0 do
			local as = abilities[a]
			local key = keyOf[as.id]
			if key then
				claim(spec, as.orElse, key, iconOf[as.id])
				if (as.buff or 0) > 0 and buffs then
					claim(spec, buffs[as.buff].endAbility, key, iconOf[as.id])
				end
			end
		end
	end
end

-- The names, first claim wins. The base attack and what fires in its
-- place get no row. The names of Content.towerAbility come next, with
-- what fires after them, then the ultimates, so that no card that also
-- lists one takes its name. A card reads by its look while that is on.
local function build(spec, class, picks)
	builtFor, builtClass = spec, class
	for id in pairs(keyOf) do
		keyOf[id], iconOf[id] = nil, nil
	end
	for id in pairs(builtLook) do
		builtLook[id] = nil
	end
	local looks = looksOf(class)
	if looks then
		for id, look in pairs(looks) do
			builtLook[id] = lookOn(spec, look, picks)
		end
	end
	local cards, abilities = spec.cards, spec.abilities
	if not cards or not abilities then
		return
	end
	local tower = spec.tower
	if tower and (tower.abilityN or 0) > 0 then
		local a = tower.abilities[1]
		while a and a > 0 and keyOf[abilities[a].id] == nil do
			keyOf[abilities[a].id] = false
			a = abilities[a].orElse
		end
	end
	local Content = ns.Content
	local own = Content and Content.towerAbility and Content.towerAbility[class]
	local index = spec.abilityIndex
	if own and index then
		for id, icon in pairs(own) do
			if index[id] and keyOf[id] == nil then
				keyOf[id], iconOf[id] = "ABILITY_" .. tostring(class) .. "_" .. id, icon
			end
		end
		follow(spec)
	end
	local nodes = spec.nodes
	for i = 1, spec.nodeN or 0 do
		local node = nodes[i]
		local card = cards[node.card]
		claim(spec, node.ultimate, "NODE_" .. tostring(class) .. "_" .. node.id, card and card.icon)
	end
	for c = 1, spec.cardN or 0 do
		local card = cards[c]
		if (card.treeNode or 0) == 0 and card.id > 0 then
			local key, icon = Labels.cardKey(spec, class, picks, c)
			claimCard(spec, card, key, icon)
		end
	end
	for i = 1, spec.nodeN or 0 do
		local node = nodes[i]
		local card = cards[node.card]
		local icon = card and card.icon
		if card then
			claimCard(spec, card, "NODE_" .. tostring(class) .. "_" .. node.id, icon)
		end
		if node.placeable > 0 and tower then
			claim(spec, tower.placeable, "PLACE_" .. tostring(class), icon)
		end
	end
	follow(spec)
	for id, key in pairs(keyOf) do
		if not key then
			keyOf[id] = nil
		end
	end
end

-- The locale key and icon a row of ability content id shows in a world
-- of spec and class whose card picks are picks (nil: no run), or nil when
-- it gets no row.
function Labels.describe(spec, class, id, picks)
	if spec ~= builtFor or class ~= builtClass or looksMoved(spec, class, picks) then
		build(spec, class, picks)
	end
	return keyOf[id], iconOf[id]
end

local function show(k, id, now)
	local L = ns.L
	local key = keyOf[id]
	if rowAbility[k] ~= id or rowKey[k] ~= key then
		rowText[k]:SetText(L and L[key] or key)
		rowKey[k] = key
		local icon = iconOf[id]
		if rowFile[k] ~= icon then
			if icon and icon > 0 then
				rowIcon[k]:SetTexture(icon)
				rowIcon[k]:Show()
			else
				rowIcon[k]:Hide()
			end
			rowFile[k] = icon
		end
		if not rowAbility[k] then
			rowFrame[k]:Show()
		end
		rowAbility[k] = id
	end
	rowEnd[k] = now + SHOW_SECONDS
	if rowAlpha[k] ~= 1 then
		rowFrame[k]:SetAlpha(1)
		rowAlpha[k] = 1
	end
end

local function fire(id, now)
	if not keyOf[id] then
		return
	end
	local pick
	for k = 1, ROWS do
		if rowAbility[k] == id then
			show(k, id, now)
			return
		end
		if not pick and not rowAbility[k] then
			pick = k
		end
	end
	if not pick then
		pick = 1
		for k = 2, ROWS do
			if rowEnd[k] < rowEnd[pick] then
				pick = k
			end
		end
	end
	show(pick, id, now)
end

function Labels.render(world, scale, now, towerPx)
	if not canvas then
		return
	end
	local slot = world.towerSlot
	local ent = world.ent
	-- Nothing fires while the run waits, so its last rows leave with the
	-- pause menu, a draft or the run's end.
	local Driver = ns.Driver
	local idle = (world.status and world.status ~= "running") or (world.draft and world.draft.open == 1)
		or (Driver and Driver.isPaused and Driver.isPaused())
	if idle or not towerPx or not slot or not world.spec then
		pendingN = 0
		for k = 1, ROWS do
			freeRow(k)
		end
		return
	end
	local header = world.header
	local class = header and header.class
	local picks = world.card and world.card.picks
	if world.spec ~= builtFor or class ~= builtClass or looksMoved(world.spec, class, picks) then
		build(world.spec, class, picks)
	end
	for i = 1, pendingN do
		fire(pending[i], now)
	end
	pendingN = 0

	local x, y = ent.x[slot] * scale, ent.y[slot] * scale
	local top = towerPx / 2
	local Skin = ns.Skin
	if Skin and Skin.shown() then
		local modelTop = Skin.top(scale)
		local half = world.arenaHalf
		if half and y + modelTop + ROW_LIFT + ROWS * ROW_HEIGHT > half * scale then
			modelTop = half * scale - ROWS * ROW_HEIGHT - ROW_LIFT - y
		end
		if modelTop > top then
			top = modelTop
		end
	end
	y = y + top + ROW_LIFT
	local moved = x ~= placedX or y ~= placedY
	if moved then
		placedX, placedY = x, y
	end
	for k = 1, ROWS do
		if moved then
			rowFrame[k]:SetPoint("BOTTOM", canvas, "CENTER", x, y + (k - 1) * ROW_HEIGHT)
		end
		if rowAbility[k] then
			local left = rowEnd[k] - now
			if left <= 0 then
				freeRow(k)
			elseif left < FADE_SECONDS then
				local a = left / FADE_SECONDS
				if rowAlpha[k] ~= a then
					rowFrame[k]:SetAlpha(a)
					rowAlpha[k] = a
				end
			end
		end
	end
end
