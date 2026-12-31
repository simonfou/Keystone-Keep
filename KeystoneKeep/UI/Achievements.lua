local addonName, ns = ...

-- The achievements (Content/Achievements.lua, design.md section 6): the
-- steps each one has earned, saved for the profile as
--
-- db.achievements = { [id] = steps earned }
--
-- and what those steps unlock: the hero's outfits (UI/Outfit.lua), its
-- tier 1 pieces and its starter shoulders (UI/Skin.lua) unlock here and
-- nowhere else. Steps only
-- rise, except by the player's reset (Main.resetProgress). They are weighed against the saved progress, codex and Endless
-- waves silently at login, so a profile keeps whatever its bests and
-- codex already reach, after each step of the live run (Main.onProgress),
-- which names the steps it earned in the chat and on its end screen, and
-- after a Keep purchase. A saved step stays earned whatever the content later
-- counts: a codex that grows takes no achievement back.
--
-- The Endless rows count the furthest wave the live run reached in
-- Endless, saved here as
--
-- db.endlessWaves = { [class] = { [keystone] = furthest wave } }
--
-- The Leaderboard's best Endless cannot stand in: it ranks by keystone
-- first, so it may hold a shorter run than one played at a lower one.

local Achievements = {}
ns.Achievements = Achievements

local floor, max, min = math.floor, math.max, math.min

local EMPTY = {}
-- The most steps a saved entry keeps: a whole number the saved file
-- writes back as one.
local STEPS_MAX = 2147483647

-- The panel, in units: a summary and a tab row under the title, then the
-- tab's rows, each an icon beside its name, state, goal and, on Forever,
-- reward. The class tab puts the class's arrows over its two rows and the
-- Champion's step cells under them.
local W, H = 320, 360
-- achievement_general: the tile's.
local ICON = 236544
local TABS = { "start", "class", "armour", "codex", "endless" }
local TAB_W, TAB_H, TAB_GAP, TAB_TOP = 56, 18, 4, -42
local ARROW_TOP = -68
local CLASS_TOP, LIST_TOP = -100, -70
local ROW_ICON, ROW_X, TEXT_X, RIGHT_X = 26, 14, 48, -14
local STATE_W = 72
local GOAL_Y, REWARD_Y = -15, -28
-- A row's height with a reward line and without one: the codex tab's
-- eight short rows end clear of Back.
local ROW_STEP, ROW_STEP_SHORT = 44, 32
local CELL_W, CELL_H, CELL_STEP = 38, 20, 42

local BORDER_NONE = { 0.22, 0.22, 0.22 }
local BORDER_PART = { 0.5, 0.5, 0.5 }
local BORDER_DONE = { 1, 0.82, 0 }
local GOLD = { 1, 0.82, 0 }
local GREY = { 0.6, 0.6, 0.6 }
local WHITE = { 1, 1, 1 }
local GOOD = { 0.2, 1, 0.2 }

local function rows()
	local Content = ns.Content
	return Content and Content.achievements or EMPTY
end

-- What unlocks each reward, read from the content once: outfit[key] and
-- tier1[class][slot], each { row = row, step = k }.
local index

local function indexOf()
	if not index then
		index = { outfit = {}, tier1 = {} }
		local list = rows()
		for i = 1, #list do
			local row = list[i]
			local rewards = row.rewards or EMPTY
			for k = 1, #rewards do
				local r = rewards[k]
				if r.outfit then
					index.outfit[r.outfit] = { row = row, step = k }
				elseif r.tier1 and row.class then
					local t = index.tier1[row.class] or {}
					index.tier1[row.class] = t
					t[r.tier1] = { row = row, step = k }
				end
			end
		end
	end
	return index
end

local function onForever()
	local Client = ns.Client
	return Client ~= nil and Client.key == "forever"
end

---------------------------------------------------------------------------
-- The saved steps

local function whole(n)
	return type(n) == "number" and n >= 1 and n <= STEPS_MAX and n == floor(n)
end

-- The steps the saved data holds, as this version reads them: string ids
-- to whole numbers from 1 to STEPS_MAX; anything else is dropped. An id no
-- row has stays, so a version without the row loses nothing of it.
function Achievements.load(saved)
	local out = {}
	if type(saved) ~= "table" then
		return out
	end
	for id, n in pairs(saved) do
		if type(id) == "string" and whole(n) then
			out[id] = n
		end
	end
	return out
end

local function store()
	local db = ns.db
	local t = db and db.achievements
	return type(t) == "table" and t or nil
end

-- The Endless waves the saved data holds, as this version reads them:
-- class names to keystones to waves, each a whole number from 1 to
-- STEPS_MAX; anything else is dropped.
function Achievements.loadWaves(saved)
	local out = {}
	if type(saved) ~= "table" then
		return out
	end
	for class, byKey in pairs(saved) do
		if type(class) == "string" and type(byKey) == "table" then
			local t
			for k, wave in pairs(byKey) do
				if whole(k) and whole(wave) then
					t = t or {}
					t[k] = wave
				end
			end
			out[class] = t
		end
	end
	return out
end

local function waves()
	local db = ns.db
	local t = db and db.endlessWaves
	return type(t) == "table" and t or nil
end

-- Raises the furthest Endless wave saved for world's class and keystone
-- to the wave world is on, when it is in Endless.
function Achievements.noteEndless(world)
	local t = waves()
	if not t or not world.endless then
		return
	end
	local h = world.header
	local byKey = t[h.class] or {}
	t[h.class] = byKey
	if world.wave > (byKey[h.keystone] or 0) then
		byKey[h.keystone] = world.wave
	end
end

local function stepCount(row)
	return row.steps and #row.steps or 1
end

-- The steps row has earned, from 0 to all of them.
function Achievements.earned(row)
	local t = store()
	local n = t and t[row.id] or 0
	local most = stepCount(row)
	return n > most and most or n
end

---------------------------------------------------------------------------
-- What the profile and the codex reach

-- The class's best win as the saved profile holds it, read raw:
-- Main.best compiles the class's content to repair the profile first,
-- which a number Progress.load has already checked does not need, and
-- the login's weighing would compile every class.
local function bestOf(class)
	local db = ns.db
	local profile = db and db.profile
	local classes = type(profile) == "table" and profile.classes
	local c = type(classes) == "table" and classes[class]
	local best = type(c) == "table" and c.best
	return type(best) == "number" and best or 0
end

local function bestCount(row)
	if row.class then
		return bestOf(row.class)
	end
	local n = 0
	for class, a in pairs(ns.Content.classArmour) do
		if a == row.armour then
			n = max(n, bestOf(class))
		end
	end
	return n
end

-- Done and total of a codex part; for "class", of the class with the
-- fewest cards left, the one with more done on a tie. 0, 0 without the
-- codex.
local function codexCount(part)
	local Codex = ns.Codex
	if not Codex then
		return 0, 0
	end
	if part == "all" then
		local _, done, total = Codex.totals()
		return done, total
	end
	if part == "enemies" or part == "bosses" or part == "affixes" then
		local _, done, total = Codex.count(part)
		return done, total
	end
	local bestDone, bestTotal
	for g, group in ipairs(Codex.cardGroups()) do
		if (group.key == "NEUTRAL") == (part == "neutral") then
			local _, done, total = Codex.count("cards", g)
			if total > 0 and (not bestTotal or total - done < bestTotal - bestDone
				or (total - done == bestTotal - bestDone and done > bestDone)) then
				bestDone, bestTotal = done, total
			end
		end
	end
	return bestDone or 0, bestTotal or 0
end

-- The furthest Endless wave row counts: with its class or any, at its
-- keystone or higher.
local function endlessCount(row)
	local n, lowest = 0, row.keystone or 0
	for class, byKey in pairs(waves() or EMPTY) do
		if not row.class or class == row.class then
			for k, wave in pairs(byKey) do
				if k >= lowest then
					n = max(n, wave)
				end
			end
		end
	end
	return n
end

-- Each class's kit cards: every run of the class holds them, so the codex's
-- counts of one are the class's finished and won runs.
local kits

local function kitsOf()
	if not kits then
		kits = {}
		for _, class in ipairs(ns.Content.classes) do
			local ids = {}
			for _, card in ipairs(ns.Content.sets[class].cards) do
				if card.kit == 1 then
					ids[#ids + 1] = card.id
				end
			end
			kits[class] = ids
		end
	end
	return kits
end

-- The win's bit of a claimed milestone (Sim/Progress.lua).
local WIN_BIT = 8

-- Runs finished and won, and the classes that finished one. A save from
-- before the codex counted runs still proves a won run for each level of
-- a class it claimed the win of, so the larger of the two is taken.
local function runsPlayed()
	local db = ns.db
	local counts = db.codex and db.codex.counts or EMPTY
	local cardRuns, cardWins = counts.cardRuns or EMPTY, counts.cardWins or EMPTY
	local classes = db.profile and db.profile.classes or EMPTY
	local ran, won, played = 0, 0, 0
	for class, ids in pairs(kitsOf()) do
		local runs, wins, levels = 0, 0, 0
		for i = 1, #ids do
			runs = max(runs, cardRuns[ids[i]] or 0)
			wins = max(wins, cardWins[ids[i]] or 0)
		end
		local c = classes[class]
		for _, bits in pairs(c and c.claimed or EMPTY) do
			if ns.Sim.Int.hasBit(bits, WIN_BIT) then
				levels = levels + 1
			end
		end
		runs, wins = max(runs, levels), max(wins, levels)
		ran, won = ran + runs, won + wins
		if runs > 0 then
			played = played + 1
		end
	end
	return ran, won, played
end

-- No start row is earned before this many finished runs.
local START_AFTER = 3

local function startOpen(row)
	return row.kind ~= "start" or (runsPlayed()) >= START_AFTER
end

local function startCount(what)
	local db, n = ns.db, 0
	if what == "runs" or what == "wins" or what == "classes" then
		local ran, won, played = runsPlayed()
		return what == "runs" and ran or what == "wins" and won or played
	end
	if what == "codex" then
		return (codexCount("all"))
	end
	if what == "starts" then
		local list = rows()
		for i = 1, #list do
			local row = list[i]
			if row.kind == "start" and row.count ~= "starts" and Achievements.earned(row) == 1 then
				n = n + 1
			end
		end
		return n
	end
	if what == "keep" then
		local ranks = db.profile and db.profile.keep and db.profile.keep.ranks or EMPTY
		for _, node in ipairs(ns.Content.keepNodes) do
			n = n + (ranks[node.id] or 0) * node.cost
		end
		return n
	end
	local killed = db.codex and db.codex.counts and db.codex.counts.killed or EMPTY
	for _, e in ipairs(ns.Content.roster.enemies) do
		-- Only a lesser or end boss has flags.
		if what == "kills" or (e.flags or 0) ~= 0 then
			n = n + (killed[e.kind] or 0)
		end
	end
	return n
end

-- The count row stands at, and the count its last step needs.
function Achievements.progress(row)
	local count, total
	if row.kind == "best" then
		count = bestCount(row)
	elseif row.kind == "endless" then
		count = endlessCount(row)
	elseif row.kind == "start" then
		count = startCount(row.count)
	else
		count, total = codexCount(row.part)
	end
	local steps = row.steps
	return count, steps and steps[#steps] or total
end

-- The steps a count reaches, total being the count of a row without
-- steps; none of an empty part.
local function reached(row, count, total)
	local steps = row.steps
	if not steps then
		return (total > 0 and count >= total) and 1 or 0
	end
	local n = 0
	for k = 1, #steps do
		if count >= steps[k] then
			n = k
		end
	end
	return n
end

-- Raises each row's saved steps to those it reaches now. Appends to news,
-- when given, { row = row, from = steps before, to = steps now } for each
-- row raised, in the content's order; returns how many rose.
function Achievements.update(news)
	local t = store()
	if not t then
		return 0
	end
	local list, n = rows(), 0
	for i = 1, #list do
		local row = list[i]
		local was = Achievements.earned(row)
		local now = startOpen(row) and reached(row, Achievements.progress(row)) or 0
		if now > was then
			t[row.id] = now
			n = n + 1
			if news then
				news[#news + 1] = { row = row, from = was, to = now }
			end
		end
	end
	return n
end

-- The news of Achievements.update as the saved data keeps it, a row by its
-- id: { id = id, from = from, to = to }.
function Achievements.saveNews(news)
	local out = {}
	for i = 1, #news do
		local n = news[i]
		out[i] = { id = n.row.id, from = n.from, to = n.to }
	end
	return out
end

-- The news saveNews kept, as this version reads it: an entry whose row or
-- steps the content does not have is dropped.
function Achievements.loadNews(saved)
	local out = {}
	if type(saved) ~= "table" then
		return out
	end
	local byId, list = {}, rows()
	for i = 1, #list do
		byId[list[i].id] = list[i]
	end
	for i = 1, #saved do
		local n = saved[i]
		local row = type(n) == "table" and n.id ~= nil and byId[n.id]
		if row and whole(n.to) and n.to <= stepCount(row) and (n.from == 0 or whole(n.from)) and n.from < n.to then
			out[#out + 1] = { row = row, from = n.from, to = n.to }
		end
	end
	return out
end

-- How many achievements have every step earned, and how many there are.
function Achievements.totals()
	local list, n = rows(), 0
	for i = 1, #list do
		if Achievements.earned(list[i]) == stepCount(list[i]) then
			n = n + 1
		end
	end
	return n, #list
end

---------------------------------------------------------------------------
-- The rewards

-- The row and step that unlock outfit key, or nil.
function Achievements.outfitStep(key)
	local at = indexOf().outfit[key]
	if at then
		return at.row, at.step
	end
	return nil
end

function Achievements.outfitUnlocked(key)
	local row, step = Achievements.outfitStep(key)
	return row ~= nil and Achievements.earned(row) >= step
end

local function clear(t)
	for k in pairs(t) do
		t[k] = nil
	end
	return t
end

-- Fills out, emptied first, with class's tier 1 slots unlocked:
-- out[slot] = true. Returns out.
function Achievements.tier1(class, out)
	clear(out)
	for slot, at in pairs(indexOf().tier1[class] or EMPTY) do
		if Achievements.earned(at.row) >= at.step then
			out[slot] = true
		end
	end
	return out
end

-- Fills out, emptied first, with class's tier 1 slots still locked that a
-- win of keystone would unlock. Returns out.
function Achievements.tier1By(class, keystone, out)
	clear(out)
	if type(keystone) ~= "number" then
		return out
	end
	local count = max(bestOf(class), keystone)
	for slot, at in pairs(indexOf().tier1[class] or EMPTY) do
		local row = at.row
		if row.kind == "best" and Achievements.earned(row) < at.step and reached(row, count) >= at.step then
			out[slot] = true
		end
	end
	return out
end

-- Whether a row that gives gift is earned.
function Achievements.gift(gift)
	local list = rows()
	for i = 1, #list do
		local reward = list[i].rewards and list[i].rewards[1]
		if reward and reward.gift == gift then
			return Achievements.earned(list[i]) == 1
		end
	end
	return false
end

---------------------------------------------------------------------------
-- In words

-- A phrase as the start of a line: its first letter, a single byte in
-- every locale this version has, in capitals.
local function capital(s)
	return s:sub(1, 1):upper() .. s:sub(2)
end

function Achievements.name(row)
	local L = ns.L
	if row.class then
		return string.format(L[row.name], L["CLASS_" .. row.class])
	end
	return L[row.name]
end

-- The classes of armour type a, in Content.classes order, as a list:
-- "Warrior or Paladin".
local function classList(a)
	local L, names = ns.L, {}
	local classes = ns.Content.classes
	for i = 1, #classes do
		if ns.Content.classArmour[classes[i]] == a then
			names[#names + 1] = L["CLASS_" .. classes[i]]
		end
	end
	local n = #names
	if n < 2 then
		return names[1] or ""
	end
	return table.concat(names, L.LIST_SEP, 1, n - 1) .. L.LIST_LAST .. names[n]
end

-- What row asks, as a phrase: "win keystone +5 with the Warrior"; of its
-- step k alone when given.
function Achievements.goal(row, k)
	local L = ns.L
	local steps = row.steps
	if row.kind == "best" then
		local first, last = steps[k or 1], steps[k or #steps]
		if row.armour then
			return string.format(L.ACH_WIN_ANY_FMT, first, classList(row.armour))
		end
		local class = L["CLASS_" .. row.class]
		if first ~= last then
			return string.format(L.ACH_WINS_FMT, first, last, class)
		end
		return string.format(L.ACH_WIN_FMT, first, class)
	end
	if row.kind == "endless" and row.class then
		return string.format(L.ACH_REACH_FMT, steps[k or #steps], L["CLASS_" .. row.class])
	end
	if row.giftDesc and onForever() then
		return L[row.giftDesc]
	end
	if steps then
		return string.format(L[row.desc], steps[k or #steps], row.keystone)
	end
	return L[row.desc]
end

-- The item of class's tier 1 piece of slot, nil off Forever.
local function tier1Item(class, slot)
	local Skin = ns.Skin
	return Skin and Skin.tier1Item and Skin.tier1Item(class, slot)
end

-- The reward of row's step k, for a player of faction, as the end screen
-- names it: the outfit unlocked, or the tier 1 piece by the client's name
-- once its data is in. nil when the step has none, and off Forever.
function Achievements.rewardLine(row, k, faction)
	local L = ns.L
	local r = row.rewards and row.rewards[k]
	if not r or not onForever() then
		return nil
	end
	if r.outfit then
		local Outfit = ns.Outfit
		local o = Outfit and Outfit.find(r.outfit)
		return o and string.format(L.END_OUTFIT_FMT, Outfit.name(o, faction)) or nil
	end
	if r.gift then
		return L.END_SHOULDER
	end
	local item = tier1Item(row.class, r.tier1)
	if not item then
		return nil
	end
	local name = ns.Api.itemName(item)
	return name and string.format(L.END_HERO_FMT, name) or L.END_HERO
end

-- What a run earned, as its chat line (period ended) and end screen line:
-- the achievement whole, or how many of its steps.
function Achievements.newsLine(n, chat)
	local L = ns.L
	local name, all = Achievements.name(n.row), stepCount(n.row)
	if n.to == all then
		return string.format(chat and L.ACH_EARNED_FMT or L.END_ACH_FMT, name)
	end
	return string.format(chat and L.ACH_STEP_FMT or L.END_ACH_STEP_FMT, name, n.to, all)
end

---------------------------------------------------------------------------
-- The panel

local function line(text, c)
	return { text = text, r = c[1], g = c[2], b = c[3] }
end

local function setColor(f, c)
	f:SetTextColor(c[1], c[2], c[3])
end

local function setBorder(b, c)
	b.border:SetColorTexture(c[1], c[2], c[3], 1)
end

-- The reward row's line names: its outfit for the player's faction, or
-- its tier 1 pieces; nil without a reward or off Forever.
local function rewardText(row)
	local r = row.rewards and row.rewards[1]
	-- A gift is named in the row's goal: a reward line under it would run
	-- the Start tab's last row into Back.
	if not r or r.gift or not onForever() then
		return nil
	end
	local L = ns.L
	if r.outfit then
		local Outfit = ns.Outfit
		local o = Outfit and Outfit.find(r.outfit)
		return o and string.format(L.ACH_REWARD_OUTFIT_FMT, Outfit.name(o, ns.Api.playerFaction())) or nil
	end
	return L.ACH_REWARD_TIER1
end

local function stateLine(row)
	local L = ns.L
	local earned, all = Achievements.earned(row), stepCount(row)
	if earned == all then
		return line(L.ACH_EARNED, GOOD)
	elseif earned > 0 then
		return line(string.format(L.ACH_STEPS_FMT, earned, all), GREY)
	end
	return line(L.ACH_NOT_EARNED, GREY)
end

-- A row's tooltip: its name, goal, reward on Forever and state.
local function rowTooltip(self)
	local row = self.kkRow
	if not row then
		return
	end
	local lines = { line(capital(Achievements.goal(row)), WHITE) }
	local reward = rewardText(row)
	if reward then
		lines[#lines + 1] = line(reward, GREY)
	end
	lines[#lines + 1] = stateLine(row)
	ns.Panels.showTooltip(self, Achievements.name(row), lines)
end

-- A step cell's tooltip: on Forever its tier 1 piece, by name once the
-- client has its data, else the achievement; the step's goal; its state.
local function stepTooltip(self)
	local row, k = self.kkRow, self.kkStep
	if not row then
		return
	end
	local L = ns.L
	local title = Achievements.name(row)
	local r = row.rewards and row.rewards[k]
	local item = r and r.tier1 and onForever() and tier1Item(row.class, r.tier1)
	if item then
		ns.Api.requestItem(item)
		title = ns.Api.itemName(item) or L.ACH_TIER1_PIECE
	end
	local done = Achievements.earned(row) >= k
	ns.Panels.showTooltip(self, title, {
		line(capital(Achievements.goal(row, k)), WHITE),
		done and line(L.ACH_EARNED, GOOD) or line(L.ACH_NOT_EARNED, GREY),
	})
end

local function rowWidgets(p, i)
	local r = p.rows[i]
	if not r then
		local Panels = ns.Panels
		r = {}
		r.icon = Panels.iconButton(p, ROW_ICON)
		r.icon:SetScript("OnEnter", rowTooltip)
		r.name = Panels.label(p, "GameFontNormal")
		r.name:SetJustifyH("LEFT")
		r.name:SetWordWrap(false)
		r.state = Panels.label(p, "GameFontHighlightSmall")
		r.state:SetJustifyH("RIGHT")
		r.state:SetWordWrap(false)
		r.goal = Panels.label(p, "GameFontHighlightSmall")
		r.goal:SetJustifyH("LEFT")
		r.goal:SetWordWrap(false)
		r.reward = Panels.label(p, "GameFontHighlightSmall")
		r.reward:SetJustifyH("LEFT")
		r.reward:SetWordWrap(false)
		p.rows[i] = r
	end
	return r
end

local function stepCell(p, i)
	local b = p.cells[i]
	if not b then
		b = CreateFrame("Button", nil, p)
		b:SetSize(CELL_W, CELL_H)
		b.border = b:CreateTexture(nil, "BACKGROUND")
		b.border:SetPoint("TOPLEFT", b, "TOPLEFT", -1, 1)
		b.border:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 1, -1)
		b.back = b:CreateTexture(nil, "BORDER")
		b.back:SetAllPoints(b)
		b.back:SetColorTexture(0.08, 0.08, 0.08, 1)
		b.text = ns.Panels.label(b, "GameFontHighlightSmall")
		b.text:SetPoint("CENTER", b, "CENTER", 0, 0)
		b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
		b:SetScript("OnEnter", stepTooltip)
		b:SetScript("OnLeave", ns.Panels.hideTooltip)
		p.cells[i] = b
	end
	return b
end

-- Draws row on the panel's i-th row at y; returns the y of the next.
local function drawRow(p, i, row, y)
	local L = ns.L
	local r = rowWidgets(p, i)
	local earned, all = Achievements.earned(row), stepCount(row)
	local icon = r.icon
	icon.kkRow = row
	icon.icon:SetTexture(row.icon)
	icon.icon:SetDesaturated(earned == 0)
	setBorder(icon, earned == all and BORDER_DONE or earned > 0 and BORDER_PART or BORDER_NONE)
	icon:ClearAllPoints()
	icon:SetPoint("TOPLEFT", p, "TOPLEFT", ROW_X, y)
	r.name:ClearAllPoints()
	r.name:SetPoint("TOPLEFT", p, "TOPLEFT", TEXT_X, y)
	r.name:SetPoint("TOPRIGHT", p, "TOPRIGHT", RIGHT_X - STATE_W, y)
	r.name:SetText(Achievements.name(row))
	r.state:ClearAllPoints()
	r.state:SetPoint("TOPRIGHT", p, "TOPRIGHT", RIGHT_X, y - 1)
	r.state:SetWidth(STATE_W)
	if earned == all then
		r.state:SetText(L.ACH_EARNED)
		setColor(r.state, GOOD)
	else
		local count, need = Achievements.progress(row)
		local fmt = row.kind == "best" and L.ACH_BEST_FMT or row.kind == "endless" and L.ACH_WAVE_FMT or L.ACH_COUNT_FMT
		if row.kind ~= "start" then
			r.state:SetText(string.format(fmt, count, need))
		elseif count >= need and not startOpen(row) then
			r.state:SetText(string.format(L.ACH_AFTER_RUNS_FMT, START_AFTER))
		else
			r.state:SetText(string.format(fmt, min(count, need), need))
		end
		setColor(r.state, GREY)
	end
	r.goal:ClearAllPoints()
	r.goal:SetPoint("TOPLEFT", p, "TOPLEFT", TEXT_X, y + GOAL_Y)
	r.goal:SetPoint("TOPRIGHT", p, "TOPRIGHT", RIGHT_X, y + GOAL_Y)
	r.goal:SetText(capital(Achievements.goal(row)))
	local reward = rewardText(row)
	r.reward:ClearAllPoints()
	r.reward:SetPoint("TOPLEFT", p, "TOPLEFT", TEXT_X, y + REWARD_Y)
	r.reward:SetPoint("TOPRIGHT", p, "TOPRIGHT", RIGHT_X, y + REWARD_Y)
	r.reward:SetText(reward or "")
	setColor(r.reward, earned == all and GOOD or GREY)
	icon:Show()
	r.name:Show()
	r.state:Show()
	r.goal:Show()
	if reward then
		r.reward:Show()
		return y - ROW_STEP
	end
	r.reward:Hide()
	return y - ROW_STEP_SHORT
end

-- Draws a cell for each of row's steps from y; returns how many.
local function drawSteps(p, row, y)
	local earned = Achievements.earned(row)
	for k, need in ipairs(row.steps) do
		local b = stepCell(p, k)
		b.kkRow, b.kkStep = row, k
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", p, "TOPLEFT", TEXT_X + (k - 1) * CELL_STEP, y)
		b.text:SetText(string.format(ns.L.RECORD_KEY_FMT, need))
		local done = earned >= k
		setBorder(b, done and BORDER_DONE or BORDER_NONE)
		setColor(b.text, done and GOLD or GREY)
		b:Show()
	end
	return #row.steps
end

-- The tab the panel is on until the player picks one: Start while a goal
-- of it is left, then Classes.
local function defaultTab()
	local list = rows()
	for i = 1, #list do
		if list[i].tab == "start" and Achievements.earned(list[i]) == 0 then
			return "start"
		end
	end
	return "class"
end

local function selectTab(p, tab)
	p.kkTab = tab
	ns.Panels.refresh()
end

local function stepClass(p, step)
	local n = #ns.Content.classes
	p.kkClass = (p.kkClass - 1 + step) % n + 1
	ns.Panels.refresh()
end

-- The class the next run plays, as an index of Content.classes, or the
-- first.
local function classIndex()
	local class = ns.Main.class()
	for i, c in ipairs(ns.Content.classes) do
		if c == class then
			return i
		end
	end
	return 1
end

local function build(p)
	local Panels, L = ns.Panels, ns.L
	local names = { start = L.ACH_TAB_START, class = L.ACH_TAB_CLASSES, armour = L.ACH_TAB_ARMOUR,
		codex = L.CODEX, endless = L.ACH_TAB_ENDLESS }
	p.summary = Panels.label(p, "GameFontDisableSmall")
	p.summary:SetPoint("TOP", p, "TOP", 0, -30)
	p.summary:SetWidth(W - 24)
	p.tabs = {}
	local left = -(#TABS * TAB_W + (#TABS - 1) * TAB_GAP) / 2
	for i, tab in ipairs(TABS) do
		local t = Panels.tab(p, TAB_W, TAB_H, left + (i - 1) * (TAB_W + TAB_GAP), TAB_TOP, names[tab], function()
			selectTab(p, tab)
		end)
		t.kkTab = tab
		p.tabs[i] = t
	end
	p.class = Panels.label(p, "GameFontNormal")
	p.class:SetPoint("TOP", p, "TOP", 0, ARROW_TOP - 4)
	p.class:SetWidth(120)
	p.prevClass = Panels.button(p, 26, function()
		stepClass(p, -1)
	end)
	p.prevClass:SetText("<")
	p.prevClass:SetPoint("RIGHT", p.class, "LEFT", -10, 0)
	p.nextClass = Panels.button(p, 26, function()
		stepClass(p, 1)
	end)
	p.nextClass:SetText(">")
	p.nextClass:SetPoint("LEFT", p.class, "RIGHT", 10, 0)
	p.rows, p.cells = {}, {}
	p.kkClass = classIndex()
end

local function refresh(p)
	local L = ns.L
	p.summary:SetText(string.format(L.ACH_SUMMARY_FMT, Achievements.totals()))
	local tab = p.kkTab or defaultTab()
	for _, t in ipairs(p.tabs) do
		ns.Panels.selectTab(t, t.kkTab == tab)
	end
	local onClass = tab == "class"
	local class = ns.Content.classes[p.kkClass]
	for _, f in ipairs({ p.class, p.prevClass, p.nextClass }) do
		if onClass then
			f:Show()
		else
			f:Hide()
		end
	end
	p.class:SetText(L["CLASS_" .. class])
	local n, cells = 0, 0
	local y = onClass and CLASS_TOP or LIST_TOP
	for _, row in ipairs(rows()) do
		if row.tab == tab and (not onClass or row.class == class) then
			n = n + 1
			y = drawRow(p, n, row, y)
			if onClass and row.steps and #row.steps > 1 then
				cells = drawSteps(p, row, y + 2)
				y = y - CELL_H - 4
			end
		end
	end
	for i = n + 1, #p.rows do
		local r = p.rows[i]
		r.icon:Hide()
		r.icon.kkRow = nil
		r.name:Hide()
		r.state:Hide()
		r.goal:Hide()
		r.reward:Hide()
	end
	for i = cells + 1, #p.cells do
		p.cells[i]:Hide()
		p.cells[i].kkRow = nil
	end
end

-- The tile: achievements earned over all of them.
local function status()
	return string.format(ns.L.ACH_STATUS_FMT, Achievements.totals())
end

local function tip()
	local L = ns.L
	local out = { L.ACHIEVEMENTS_TIP }
	if onForever() then
		out[#out + 1] = L.ACH_TIP_REWARDS
	end
	local earned, total = Achievements.totals()
	out[#out + 1] = string.format(L.ACH_EARNED_COUNT_FMT, earned, total)
	return out
end

ns.Menu.register({
	id = "achievements",
	order = 20,
	label = "ACHIEVEMENTS",
	tip = tip,
	icon = ICON,
	width = W,
	height = H,
	build = build,
	refresh = refresh,
	status = status,
})
