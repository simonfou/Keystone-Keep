local addonName, ns = ...

-- What a draft card says about ranks. Every number comes from the compiled
-- spec, raised as Effect.ranked raises it; the card's own face text only
-- chooses the unit a number is given in (a total, per second, a tick, a
-- combo point), so that a Rank card reads as its Spell card does.
--
-- CARD_<id>_RANKS (LOOK_<CLASS>_<id>_RANKS) words a line that names a part
-- or has to be shorter: {n} stands for number n as "old to new", {n>} for
-- "old>new" without percent signs.

local Ranks = {}
ns.Ranks = Ranks

local BP = 10000
local TICKS_A_SECOND = 20
local GREEN, END = "|cff1eff00", "|r"

-- Per spec: what each card (and look) raises.
local cache = setmetatable({}, { __mode = "k" })

local function round(v)
	return math.floor(v + 0.5)
end

-- The number item shows at rank, in whole percent of the class unit.
local function percent(item, rank)
	if rank == 1 and item.shown then
		return item.shown
	end
	return round(item.bp * (BP + item.rankBp * (rank - 1)) / BP / 100)
end

-- The face's number within 1 of bp, in whole percent: written plain
-- ("200%") or, with perSecond, a second ("30%/s", "40% Nature/s").
local function onFace(face, bp, perSecond)
	for digits, tail in face:gmatch("%f[%d](%d+)%%()") do
		local rate = face:find("^/s", tail) ~= nil or face:find("^ %a+/s", tail) ~= nil
		if rate == perSecond and math.abs(tonumber(digits) - bp / 100) < 1 then
			return tonumber(digits)
		end
	end
end

local function schoolWord(school)
	return ns.L["SCHOOL_" .. school]
end

-- The damage a whole application of status s does, in power.
local function statusTotal(s)
	local total = 0
	for i = 1, math.floor(s.duration / s.period) do
		local stacks = 1
		if s.growStacks > 0 then
			stacks = math.min(1 + (i - 1) * s.growStacks, s.stackCap)
		end
		total = total + s.power * stacks
	end
	return total
end

local function hitItem(as, face)
	local item = { bp = as.power, rankBp = as.rankBp, unit = "", word = schoolWord(as.school), school = as.school, after = "", hit = true }
	item.shown = onFace(face, as.power, false)
	if not item.shown then
		local rate = as.power * TICKS_A_SECOND / as.cd
		item.shown = onFace(face, rate, true)
		if item.shown then
			item.bp, item.unit = rate, "/s"
		end
	end
	return item
end

local function statusItem(as, s, face)
	local L = ns.L
	local word = L.RANK_OVER_TIME
	if s.school == ns.Sim.Defs.FIRE then
		word = L.RANK_BURN
	elseif s.school == ns.Sim.Defs.PHYSICAL then
		word = L.RANK_BLEED
	end
	local item = { bp = statusTotal(s), rankBp = s.rankBp, unit = "", word = word, school = s.school, after = "" }
	item.shown = onFace(face, item.bp, false)
	if item.shown then
		return item
	end
	-- A status that also raises the damage over time its carrier takes is
	-- written with that share.
	if s.takenBp > 0 then
		local raised = item.bp * (BP + s.takenBp) / BP
		item.shown = onFace(face, raised, false)
		if item.shown then
			item.bp = raised
			return item
		end
	end
	local rates = { { as.statusPerPoint, L.RANK_A_POINT }, { s.power, "" } }
	for i = 1, #rates do
		local rate = rates[i][1] * TICKS_A_SECOND / s.period
		local shown = rate > 0 and onFace(face, rate, true)
		if shown then
			item.bp, item.shown, item.unit, item.after = rate, shown, "/s", rates[i][2]
			if word == L.RANK_OVER_TIME then
				item.word = schoolWord(s.school)
			end
			if s.stackCap > 1 and s.growStacks == 0 then
				item.after = item.after .. L.RANK_A_DOSE
			end
			return item
		end
	end
	local seconds = s.period / TICKS_A_SECOND
	local shown = onFace(face, s.power, false)
	if shown and face:find(string.format(L.RANK_EVERY_FMT, seconds), 1, true) then
		item.bp, item.shown, item.word = s.power, shown, schoolWord(s.school)
		item.after = " " .. string.format(L.RANK_EVERY_FMT, seconds)
	end
	return item
end

-- The numbers ability a's rank raises, appended to items: its hit, then
-- its status's damage. A hit and a status the face gives as one sum are
-- one number. What the hit gains per point its counter pays above the
-- cost is ranked too and goes to spent, apart, so that a card's template
-- numbers only its hits and statuses.
local function addItems(spec, class, a, face, items, spent)
	local as = spec.abilities[a]
	if as.fixedRank > 0 then
		return
	end
	if as.perPoint > 0 then
		spent[#spent + 1] = { bp = as.perPoint, rankBp = as.rankBp, unit = "", after = "", ability = a,
			word = class == "WARRIOR" and ns.L.RANK_A_RAGE or ns.L.RANK_A_COMBO }
	end
	local hit = as.power > 0 and hitItem(as, face) or nil
	local s = as.status > 0 and spec.statuses[as.status] or nil
	local dot = s and s.power > 0 and s.period > 0 and statusItem(as, s, face) or nil
	if hit and dot and not hit.shown and not dot.shown and hit.school == dot.school then
		local sum = onFace(face, hit.bp + dot.bp, false)
		if sum then
			hit.bp, hit.shown = hit.bp + dot.bp, sum
			dot = nil
		end
	end
	if hit then
		items[#items + 1] = hit
	end
	if dot then
		items[#items + 1] = dot
	end
end

-- Keeps the first of numbers that would read the same.
local function unique(items)
	local out, seen = {}, {}
	for i = 1, #items do
		local item = items[i]
		local key = table.concat({ percent(item, 1), percent(item, 4), item.unit, item.word, item.after }, " ")
		if not seen[key] then
			seen[key] = true
			out[#out + 1] = item
		end
	end
	return out
end

-- What card c's rank reaches: order, its own abilities in the order their
-- numbers are given (a ward's, its pets', then the tower's, each followed
-- by the ward and pets it drops or summons); linked, the abilities that
-- only read its rank; mine, the set of both.
local function reach(spec, c)
	local card = spec.cards[c]
	local order, linked, mine = {}, {}, {}
	local function add(a)
		if a == 0 or mine[a] then
			return
		end
		local as = spec.abilities[a]
		if as.rankOf > 0 and not mine[as.rankOf] then
			return
		end
		mine[a] = true
		order[#order + 1] = a
		if as.ward > 0 then
			local ward = spec.wards[as.ward]
			for k = 1, ward.abilityN do
				add(ward.abilities[k])
			end
		end
		if as.pet > 0 then
			local pet = spec.pets[as.pet]
			for k = 1, pet.abilityN do
				add(pet.abilities[k])
			end
		end
	end
	if card.ward > 0 then
		local ward = spec.wards[card.ward]
		for k = 1, ward.abilityN do
			add(ward.abilities[k])
		end
		for k = 1, ward.petN or 0 do
			local pet = spec.pets[ward.pets[k]]
			for j = 1, pet.abilityN do
				add(pet.abilities[j])
			end
		end
	end
	for k = 1, card.abilityN do
		add(card.abilities[k])
	end
	for a = 1, spec.abilityN do
		local as = spec.abilities[a]
		if not mine[a] and as.rankOf > 0 and mine[as.rankOf] then
			linked[#linked + 1] = a
		end
	end
	-- What talents add to the card's ward or pets acts at its rank.
	for k = 1, spec.cardN do
		local talent = spec.cards[k]
		local joins = card.ward > 0 and talent.onWard == card.ward
		if talent.onPets > 0 then
			for i = 1, #order do
				local pet = spec.abilities[order[i]].pet
				if pet > 0 and ns.Sim.Int.hasBit(spec.pets[pet].tags, talent.onPets) then
					joins = true
				end
			end
		end
		if joins then
			for i = 1, talent.abilityN do
				local a = talent.abilities[i]
				if not mine[a] then
					linked[#linked + 1] = a
				end
			end
		end
	end
	for i = 1, #linked do
		mine[linked[i]] = true
	end
	return order, linked, mine
end

-- The look of card c while key names one, else nil.
local function lookOf(spec, class, c, key)
	if key:find("^LOOK_") then
		return ns.Content.cardLook[class][spec.cards[c].id]
	end
end

local function raised(world, c, key)
	local spec = world.spec
	local byKey = cache[spec]
	if not byKey then
		byKey = {}
		cache[spec] = byKey
	end
	local id = key .. " " .. c
	local r = byKey[id]
	if r then
		return r
	end
	local order, linked, mine = reach(spec, c)
	local face = ns.L[key .. "_FACE"]
	local look = lookOf(spec, world.header.class, c, key)
	local class = world.header.class
	local items, spent, splashes = {}, {}, {}
	for i = 1, #order + #linked do
		local a = order[i] or linked[i - #order]
		local as = spec.abilities[a]
		local counts = i <= #order
		if look then
			counts = as.id == look.shows
		end
		if counts then
			addItems(spec, class, a, face, items, spent)
			if as.splash > 0 and as.fixedRank == 0 then
				splashes[#splashes + 1] = { bp = as.power * as.splashBp / BP, rankBp = as.rankBp }
			end
		end
	end
	local statuses = {}
	for a in pairs(mine) do
		local p = spec.abilities[a].status
		if p > 0 then
			statuses[p] = true
		end
	end
	r = { items = unique(items), spent = spent, splashes = splashes, linked = linked, abilities = mine,
		statuses = statuses, look = look }
	byKey[id] = r
	return r
end

local function new(text)
	return GREEN .. text .. END
end

local function change(item, rank)
	local sign = "%" .. item.unit
	return string.format(ns.L.RANK_CHANGE_FMT, percent(item, rank - 1) .. sign, new(percent(item, rank) .. sign))
end

local function compact(item, rank)
	return percent(item, rank - 1) .. ">" .. new(percent(item, rank))
end

local function list(items, rank)
	local parts = {}
	for i = 1, #items do
		local item = items[i]
		parts[i] = change(item, rank) .. " " .. item.word .. item.after
	end
	return table.concat(parts, ", ")
end

local function joined(a, b)
	local out = {}
	for i = 1, #a do
		out[i] = a[i]
	end
	for i = 1, #b do
		out[#out + 1] = b[i]
	end
	return out
end

local function worded(key, items, spent, rank)
	local template = rawget(ns.L, key .. "_RANKS")
	if not template then
		return list(joined(items, spent), rank)
	end
	return (template:gsub("{(%d+)(>?)}", function(n, short)
		local item = items[tonumber(n)]
		return short == ">" and compact(item, rank) or change(item, rank)
	end))
end

-- The line of the Rank card that raises card c to rank, or nil when it
-- raises no number.
function Ranks.line(world, c, rank, key)
	local r = raised(world, c, key)
	if #r.items == 0 then
		return nil
	end
	return worded(key, r.items, r.spent, rank)
end

-- For a card whose line is a template, which has no room for them: one
-- line for each per-point number the rank raises.
function Ranks.spent(world, c, rank, key)
	local r = raised(world, c, key)
	local out = {}
	if not rawget(ns.L, key .. "_RANKS") then
		return out
	end
	local spec, class = world.spec, world.header.class
	for i = 1, #r.spent do
		local item = r.spent[i]
		local name = ns.Labels.describe(spec, class, spec.abilities[item.ability].id, world.card.picks)
		out[i] = string.format(ns.L.RANK_SPENT_FMT, ns.L[name], change(item, rank) .. " " .. item.word)
	end
	return out
end

-- The same change in damage before bonuses, or nil.
function Ranks.damage(world, c, rank, key)
	local r = raised(world, c, key)
	if #r.items == 0 then
		return nil
	end
	local unit = world.spec.unit
	local items = joined(r.items, r.spent)
	local parts = {}
	for i = 1, #items do
		local item = items[i]
		local function at(k)
			return unit * item.bp * (BP + item.rankBp * (k - 1)) / BP / BP
		end
		local old, gained = round(at(rank - 1)), round(at(rank))
		-- A small number can grow and still round to the same whole.
		if old == gained then
			old, gained = string.format("%.1f", at(rank - 1)), string.format("%.1f", at(rank))
		end
		local each = item.unit == "/s" and ns.L.RANK_A_SECOND or ""
		local amounts = string.format(ns.L.RANK_CHANGE_FMT, old, new(gained)) .. each
		-- A lone hit needs no school to tell it apart.
		if #items == 1 and item.hit and item.unit == "" then
			parts[i] = amounts .. ns.L.RANK_A_HIT
		else
			parts[i] = amounts .. " " .. item.word .. item.after
		end
	end
	return string.format(ns.L.RANK_DAMAGE_FMT, table.concat(parts, ", "))
end

-- Whether the run has a row of ability spec a.
local function owned(world, a)
	local abl = world.abl
	for r = 1, abl.n do
		if abl.state[r] ~= 0 and abl.spec[r] == a then
			return true
		end
	end
	return false
end

-- One line for each other spell the run owns that the rank raises too.
function Ranks.others(world, c, rank, key)
	local r = raised(world, c, key)
	local spec, class = world.spec, world.header.class
	local out, seen = {}, {}
	for i = 1, #r.linked do
		local a = r.linked[i]
		local id = spec.abilities[a].id
		local name = ns.Labels.describe(spec, class, id, world.card.picks)
		if name and owned(world, a) and not (r.look and r.look.shows == id) then
			local items, spent = {}, {}
			addItems(spec, class, a, "", items, spent)
			if #items > 0 then
				local text = string.format(ns.L.RANK_ALSO_FMT, ns.L[name], list(joined(unique(items), spent), rank))
				if not seen[text] then
					seen[text] = true
					out[#out + 1] = text
				end
			end
		end
	end
	return out
end

-- text with each percentage that is one of items at rank I given at rank
-- instead, in green. first(item) is the item's number at rank I, or nil.
local function atRank(text, items, rank, first)
	return (text:gsub("%f[%d.](%d[%d.]*)%%()", function(number, tail)
		local rate = text:find("^/s", tail) ~= nil or text:find("^ %a+/s", tail) ~= nil
		for i = 1, #items do
			local item = items[i]
			if first(item) == tonumber(number) and (item.unit == "/s") == rate then
				return new(percent(item, rank) .. "%")
			end
		end
	end))
end

-- The card's face with the numbers it names given at rank.
function Ranks.faceAt(world, c, rank, key)
	local face = ns.L[key .. "_FACE"]
	if rank <= 1 then
		return face
	end
	return atRank(face, raised(world, c, key).items, rank, function(item)
		return item.shown
	end)
end

-- The card's note, written for rank I, with the numbers the rank raises
-- given at rank. A note names what the face has no room for, so it is
-- matched against every number the rank raises: hits, what they gain per
-- point spent, and the share of a hit that splashes.
function Ranks.noteAt(world, c, rank, key, note)
	if rank <= 1 then
		return note
	end
	local r = raised(world, c, key)
	return atRank(note, joined(joined(r.items, r.spent), r.splashes), rank, function(item)
		return percent(item, 1)
	end)
end

-- For the codex: two lines for each number a rank raises on the card with
-- id, at every one of its ranks, in the class's unit and in damage before
-- bonuses. None for a card of one rank.
function Ranks.ladder(spec, class, id)
	local c
	for i = 1, spec.cardN do
		if spec.cards[i].id == id then
			c = i
		end
	end
	local out = {}
	if not c or spec.cards[c].maxRank < 2 then
		return out
	end
	local r = raised({ spec = spec, header = { class = class } }, c, "CARD_" .. id)
	local items = joined(r.items, r.spent)
	for i = 1, #items do
		local item = items[i]
		local shares, amounts, exact = {}, {}, false
		for k = 1, spec.cards[c].maxRank do
			shares[k] = percent(item, k) .. "%" .. item.unit
			amounts[k] = spec.unit * item.bp * (BP + item.rankBp * (k - 1)) / BP / BP
			-- A small number can grow and still round to the same whole.
			exact = exact or (k > 1 and amounts[k] ~= amounts[k - 1] and round(amounts[k]) == round(amounts[k - 1]))
		end
		for k = 1, #amounts do
			amounts[k] = exact and string.format("%.1f", amounts[k]) or round(amounts[k])
		end
		local word = item.word .. item.after
		if i > #r.items then
			word = string.format(ns.L.CODEX_SPENT_FMT, item.word)
		end
		word = word:sub(1, 1):upper() .. word:sub(2)
		out[#out + 1] = string.format(ns.L.CODEX_RANKS_FMT, word, table.concat(shares, " / "))
		local each = item.unit == "/s" and ns.L.RANK_A_SECOND or ""
		out[#out + 1] = string.format(ns.L.RANK_DAMAGE_FMT, table.concat(amounts, " / ") .. each)
	end
	return out
end

-- "n% of your damage, last 3 waves" for card c's spell, or nil while no
-- wave of this draft's last ones was counted.
function Ranks.share(world, c, key)
	local r = raised(world, c, key)
	local share, waves = ns.Sim.Tally.share(world, r.abilities, r.statuses, world.wave)
	if not share then
		return nil
	end
	if waves == 1 then
		return string.format(ns.L.RANK_SHARE_ONE_FMT, share)
	end
	return string.format(ns.L.RANK_SHARE_FMT, share, waves)
end

local ROMAN = { "I", "II", "III", "IV" }

-- For a Spell card whose slot is taken: what it replaces and the rank the
-- slot keeps, or that it starts at rank I where the replacement lowers it,
-- then that rank; nil for any other card.
function Ranks.replaces(world, c)
	local spec, L = world.spec, ns.L
	local card = spec.cards[c]
	if card.ward == 0 then
		return nil
	end
	local old = world.elem.spec[card.elem]
	if old == 0 or old == card.ward then
		return nil
	end
	local from = spec.wardCard[old]
	if from <= 0 then
		return nil
	end
	local name = L[ns.Labels.cardKey(spec, world.header.class, world.card.picks, from)]
	if spec.wards[card.ward].rankReset == 1 then
		return string.format(L.REPLACES_RESET_FMT, name), 1
	end
	local rank = math.max(1, math.min(world.elem.rank[card.elem], card.maxRank))
	if card.maxRank == 1 then
		-- Draft.take lowers the slot to the card's last rank.
		if world.elem.rank[card.elem] > 1 then
			return string.format(L.REPLACES_RESET_FMT, name), rank
		end
		return string.format(L.REPLACES_FMT, name), rank
	end
	return string.format(L.REPLACES_KEEPS_FMT, name, ROMAN[rank]), rank
end
