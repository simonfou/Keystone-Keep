local addonName, ns = ...

-- The codex (design.md section 6): one entry per card, enemy, boss and
-- affix of the content, each unseen, seen, then done: a card picked, an
-- enemy or boss killed, an affix beaten by a won run. The window's live
-- run feeds it (UI/Driver.lua); the leaderboard's replays and the balance
-- tools step worlds the window never holds, so they add nothing. States
-- only rise, except by the player's reset (Main.resetProgress), and the
-- saved data keeps them for the account:
--
-- db.codex = {
--   cards = { [card id] = state },      -- class and neutral cards
--   enemies = { [kind] = state },       -- enemies and bosses, by kind
--   affixes = { [affix id] = state },
--   counts = {
--     since = server time,                  -- see Codex.load
--     met = { [kind] = n }, killed = { [kind] = n },
--     cardRuns = { [card id] = n }, cardWins = { [card id] = n },
--     affixRuns = { [affix id] = n }, affixWins = { [affix id] = n },
--   },
-- }
--
-- with state SEEN (1) or DONE (2); an entry without one is unseen. A card
-- is seen when a draft offers it and done once the run owns it, so a kit
-- card is done from its class's first run. An enemy is seen when it
-- spawns or stands in a world the window takes, done when it dies, except
-- by its own explosion: a sapper that bursts on the tower was not killed.
-- An affix is seen when a run is played at a keystone it is active at,
-- done when such a run is won.
--
-- The counts are the player's history: enemies met and killed in every run
-- the window plays, and the runs that ended, won or lost, by the cards they
-- owned and the affixes they were played under. The schema number stays:
-- an older version reads the states and drops the counts.

local Codex = {}
ns.Codex = Codex

local UNSEEN, SEEN, DONE = 0, 1, 2

local SECTIONS = { "cards", "enemies", "affixes" }
local COUNTS = { "met", "killed", "cardRuns", "cardWins", "affixRuns", "affixWins" }
local floor = math.floor

-- The panel, in units: a tab row under the title, a line of counts, then
-- the tab's grid of SIZE-unit icons, and a legend over Back. A family's
-- row holds FOE_COLUMNS icons a line, so the Defias' ten enemies take two.
local W, H = 320, 360
local SIZE = 24
-- The width of a cell's border. At 1 unit, a window small enough to shrink
-- the panel rounds some of its sides to no pixel at all.
local EDGE = 1.5
-- File ids: the question mark an unseen entry shows, and the tile's book.
local QUESTION = 134400
local ICON = 133743
local TABS = { "cards", "enemies", "bosses", "affixes" }
local TAB_W, TAB_H, TAB_GAP, TAB_TOP = 70, 18, 4, -42
local CARD_COLUMNS, CARD_STEP, CARD_LEFT = 10, 30, 13
local ARROW_TOP, COUNT_TOP_CARDS, GRID_TOP_CARDS = -68, -96, -114
local COUNT_TOP, GRID_TOP = -68, -88
local ROW_STEP, ROW_LABEL_X, ROW_LABEL_W, ROW_CELLS_X = 32, 16, 74, 96
local FOE_COLUMNS = 7
local AFFIX_LEVEL_X, AFFIX_ICON_X, AFFIX_TEXT_X = 16, 50, 84
-- An affix's state line under its name's small font.
local AFFIX_LINE = 13
-- The legend's line, from the top: 50 units over the bottom, Back under it.
local LEGEND_TOP = 50 - H

local BORDER_UNSEEN = { 0.22, 0.22, 0.22 }
local BORDER_SEEN = { 0.5, 0.5, 0.5 }
local BORDER_DONE = { 1, 0.82, 0 }
local GOLD = { 1, 0.82, 0 }
local GREY = { 0.6, 0.6, 0.6 }
local WHITE = { 1, 1, 1 }
local GOOD = { 0.2, 1, 0.2 }

---------------------------------------------------------------------------
-- The entries, read from the content once

-- cards: the class groups in Content.classes order, then the neutral
-- cards, each { key = class or "NEUTRAL", ids = { card id, ... } }; card:
-- by id, { icon, class, family }. foes: by tab, the families' rows, each
-- { name = locale key, kinds = { ... } }; foe: by kind, { display, look,
-- family, rank } with rank "elite", "boss" or nil. affixes: the roster's
-- rows in order, and their ids; affix: by id, its row.
local lists

local function readLists()
	local Content, D = ns.Content, ns.Sim.Defs
	local hasBit = ns.Sim.Int.hasBit
	local out = { cards = {}, card = {}, foes = { enemies = {}, bosses = {} }, foe = {}, affixes = {}, affixIds = {},
		affix = {} }
	local neutral = {}
	local shared = Content.shared.cards
	for i = 1, #shared do
		neutral[shared[i].id] = true
	end
	for _, class in ipairs(Content.classes) do
		local set = Content.sets and Content.sets[class]
		if set then
			local ids = {}
			for _, c in ipairs(set.cards) do
				if not neutral[c.id] then
					ids[#ids + 1] = c.id
					out.card[c.id] = { icon = c.icon, class = class, family = c.family }
				end
			end
			out.cards[#out.cards + 1] = { key = class, ids = ids }
		end
	end
	local ids = {}
	for i = 1, #shared do
		ids[i] = shared[i].id
		out.card[shared[i].id] = { icon = shared[i].icon }
	end
	out.cards[#out.cards + 1] = { key = "NEUTRAL", ids = ids }

	local roster = Content.roster
	local row = {}
	for _, e in ipairs(roster.enemies) do
		row[e.kind] = e
	end
	for _, family in ipairs(Content.families) do
		local enemies, bosses = {}, {}
		for _, kind in ipairs(family.kinds) do
			local flags = row[kind].flags or 0
			local rank = hasBit(flags, D.FLAG_BOSS) and "boss" or hasBit(flags, D.FLAG_ELITE) and "elite" or nil
			local look = Content.visual[kind]
			out.foe[kind] = { display = look and look.display, look = look, family = family.name, rank = rank }
			local into = rank and bosses or enemies
			into[#into + 1] = kind
		end
		out.foes.enemies[#out.foes.enemies + 1] = { name = family.name, kinds = enemies }
		out.foes.bosses[#out.foes.bosses + 1] = { name = family.name, kinds = bosses }
	end
	for i, a in ipairs(roster.rules.affixes) do
		out.affixes[i] = a
		out.affixIds[i] = a.id
		out.affix[a.id] = a
	end
	return out
end

local function entries()
	if not lists then
		lists = readLists()
	end
	return lists
end

---------------------------------------------------------------------------
-- The saved states

-- The codex the saved data holds, as this version reads it: each section
-- a table whose keys are whole numbers and whose values are SEEN or DONE;
-- anything else is dropped. So is a count, or its day, that is not a whole
-- number from 1.
local function whole(v)
	return type(v) == "number" and v == floor(v) and v >= 1 and v < 1e12
end

function Codex.load(saved)
	local out = { cards = {}, enemies = {}, affixes = {}, counts = {} }
	for _, name in ipairs(COUNTS) do
		out.counts[name] = {}
	end
	if type(saved) ~= "table" then
		return out
	end
	local counts = saved.counts
	if type(counts) == "table" then
		out.counts.since = whole(counts.since) and counts.since or nil
		for _, name in ipairs(COUNTS) do
			if type(counts[name]) == "table" then
				for k, v in pairs(counts[name]) do
					if type(k) == "number" and k == floor(k) and whole(v) then
						out.counts[name][k] = v
					end
				end
			end
		end
	else
		-- A codex saved before the counts: what its entries did until now is
		-- not known, so each count says from which day it counts.
		for _, section in ipairs(SECTIONS) do
			if type(saved[section]) == "table" and next(saved[section]) then
				out.counts.since = ns.Api.serverTime()
			end
		end
	end
	for _, section in ipairs(SECTIONS) do
		local t = saved[section]
		if type(t) == "table" then
			local into = out[section]
			for k, v in pairs(t) do
				if type(k) == "number" and k == floor(k) and (v == SEEN or v == DONE) then
					into[k] = v
				end
			end
		end
	end
	return out
end

local function store()
	return ns.db and ns.db.codex
end

local function raise(section, key, state)
	local t = store()
	t = t and t[section]
	if t and (t[key] or UNSEEN) < state then
		t[key] = state
	end
end

local function add(name, key)
	local t = store()
	t = t and t.counts and t.counts[name]
	if t then
		t[key] = (t[key] or 0) + 1
	end
end

local function tally(name, key)
	local t = store()
	t = t and t.counts and t.counts[name]
	return t and t[key] or 0
end

-- The state of an entry: section "cards", "enemies" (bosses included) or
-- "affixes", key its id or kind.
function Codex.state(section, key)
	local t = store()
	t = t and t[section]
	return t and t[key] or UNSEEN
end

---------------------------------------------------------------------------
-- What the live run shows

-- The id of the enemy whose explode event came last: its death event
-- follows at once (Sim/Effect.lua, Effect.explode).
local exploded

-- One event of the live run, as UI/Driver.lua drains it.
function Codex.onEvent(kind, a, b)
	if kind == "death" then
		local blown = a == exploded
		exploded = nil
		if entries().foe[b] then
			raise("enemies", b, blown and SEEN or DONE)
			if not blown then
				add("killed", b)
			end
		end
	elseif kind == "spawn" then
		if entries().foe[b] then
			raise("enemies", b, SEEN)
			add("met", b)
		end
	elseif kind == "explode" then
		exploded = a
	end
end

-- Notes what world shows now: the cards its run owns, its draft's
-- offers, the enemies standing, the affixes of its keystone, and those
-- beaten when it is won. The window calls it when it takes a world, whose
-- earlier events it never drains, and whenever the run moves on.
function Codex.noteWorld(world)
	if not store() then
		return
	end
	local known = entries()
	local spec = world.spec
	local picks = world.card.picks
	for c = 1, spec.cardN do
		local id = spec.cards[c].id
		if picks[c] > 0 and known.card[id] then
			raise("cards", id, DONE)
		end
	end
	local d = world.draft
	if d.open == 1 then
		for i = 1, d.offerN do
			local id = spec.cards[d.card[i]].id
			if known.card[id] then
				raise("cards", id, SEEN)
			end
		end
	end
	local ent, enemy = world.ent, ns.Sim.World.TEAM_ENEMY
	for i = 1, ent.orderN do
		local s = ent.order[i]
		if ent.alive[s] and ent.team[s] == enemy and known.foe[ent.kind[s]] then
			raise("enemies", ent.kind[s], SEEN)
		end
	end
	local k = world.header.keystone
	local state = world.status == "won" and DONE or SEEN
	for i = 1, spec.affixN do
		local a = spec.affixes[i]
		if a.from <= k and known.affix[a.id] then
			raise("affixes", a.id, state)
		end
	end
end

-- Counts world's run as ended. The driver calls it once, as the run on
-- screen stops running; the end of an Endless run is left out, its win
-- having been counted before Endless.
function Codex.noteEnd(world)
	local won = world.status == "won"
	if world.endless or not (won or world.status == "lost") then
		return
	end
	local known, spec = entries(), world.spec
	for c = 1, spec.cardN do
		local id = spec.cards[c].id
		if world.card.picks[c] > 0 and known.card[id] then
			add("cardRuns", id)
			if won then
				add("cardWins", id)
			end
		end
	end
	for i = 1, spec.affixN do
		local a = spec.affixes[i]
		if a.from <= world.header.keystone and known.affix[a.id] then
			add("affixRuns", a.id)
			if won then
				add("affixWins", a.id)
			end
		end
	end
end

---------------------------------------------------------------------------
-- Counts

local function countIds(section, ids)
	local seen, done = 0, 0
	for i = 1, #ids do
		local s = Codex.state(section, ids[i])
		if s >= SEEN then
			seen = seen + 1
		end
		if s == DONE then
			done = done + 1
		end
	end
	return seen, done, #ids
end

-- Seen (done included), done and total entries of tab ("cards",
-- "enemies", "bosses" or "affixes"); for cards, of group g alone when
-- given (an index of Codex.cardGroups()).
function Codex.count(tab, g)
	local known = entries()
	local seen, done, total = 0, 0, 0
	if tab == "cards" then
		for i, group in ipairs(known.cards) do
			if not g or g == i then
				local s, d, n = countIds("cards", group.ids)
				seen, done, total = seen + s, done + d, total + n
			end
		end
	elseif tab == "affixes" then
		seen, done, total = countIds("affixes", known.affixIds)
	else
		for _, row in ipairs(known.foes[tab]) do
			local s, d, n = countIds("enemies", row.kinds)
			seen, done, total = seen + s, done + d, total + n
		end
	end
	return seen, done, total
end

-- The whole codex's seen, done and total.
function Codex.totals()
	local seen, done, total = 0, 0, 0
	for _, tab in ipairs(TABS) do
		local s, d, n = Codex.count(tab)
		seen, done, total = seen + s, done + d, total + n
	end
	return seen, done, total
end

-- The card groups, each { key = class or "NEUTRAL", ids = { ... } }.
function Codex.cardGroups()
	return entries().cards
end

-- The families' rows of tab "enemies" or "bosses".
function Codex.foeRows(tab)
	return entries().foes[tab]
end

-- The affix rows, in the roster's order.
function Codex.affixes()
	return entries().affixes
end

---------------------------------------------------------------------------
-- The panel

local function line(text, c)
	return { text = text, r = c[1], g = c[2], b = c[3] }
end

local function setBorder(b, c)
	b.border:SetColorTexture(c[1], c[2], c[3], 1)
end

local function groupName(key)
	return key == "NEUTRAL" and ns.L.CODEX_NEUTRAL or ns.L["CLASS_" .. key]
end

-- By kind, its roster row, the waves it comes in (by its group, a summon or
-- a death spawn) and the least and most of those waves' scales.
local foeInfo
local function foe(kind)
	if not foeInfo then
		foeInfo = {}
		local roster = ns.Content.roster
		for _, e in ipairs(roster.enemies) do
			foeInfo[e.kind] = { row = e, waves = {} }
		end
		local function at(k, scale, n)
			local f = foeInfo[k]
			f.low = math.min(f.low or scale, scale)
			f.high = math.max(f.high or scale, scale)
			if f.waves[#f.waves] ~= n then
				f.waves[#f.waves + 1] = n
			end
			if f.row.castEnemy then
				at(f.row.castEnemy, scale, n)
			end
			if f.row.deathEnemy then
				at(f.row.deathEnemy, scale, n)
			end
		end
		for n, wave in ipairs(roster.waves) do
			for _, alt in ipairs(wave.alts) do
				for _, group in ipairs(alt.groups) do
					for _, k in ipairs(group.enemies) do
						at(k, wave.scale, n)
					end
				end
			end
		end
	end
	return foeInfo[kind]
end

-- A whole number with a comma between its thousands.
local function number(n)
	local out = string.format("%.0f", n):reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

local function span(a, b)
	if a == b then
		return number(a)
	end
	return string.format(ns.L.CODEX_SPAN_FMT, number(a), number(b))
end

-- Ticks as seconds, to a tenth.
local function seconds(ticks)
	local v = floor(ticks * 10 / ns.Sim.TICK_RATE + 0.5) / 10
	return string.format(v == floor(v) and "%.0f" or "%.1f", v)
end

-- The name of a CreatureType id of the roster's.
local function creatureName(id)
	local L, D = ns.L, ns.Sim.Defs
	local names = {
		[D.CREATURE_BEAST] = L.CREATURE_BEAST,
		[D.CREATURE_DEMON] = L.CREATURE_DEMON,
		[D.CREATURE_UNDEAD] = L.CREATURE_UNDEAD,
		[D.CREATURE_HUMANOID] = L.CREATURE_HUMANOID,
		[D.CREATURE_MECHANICAL] = L.CREATURE_MECHANICAL,
	}
	return names[id]
end

-- How kind fights in a 20-wave run at the keystone of the ranked run on
-- screen, or else at the one the class's next run starts at. The health and
-- hit ranges run over the waves it comes in, before the tower's Armor,
-- blocks and dodges.
local function fightLines(lines, kind, rank)
	local L, Sim = ns.L, ns.Sim
	local w = ns.Driver.getWorld()
	local running = w and w.status == "running" and not ns.Main.isRush(w)
	local level = running and w.header.keystone or ns.Main.level()
	local spec = running and w.spec or ns.Main.spec()
	if not spec then
		return
	end
	local rules, f = ns.Content.roster.rules, foe(kind)
	local e, bp = f.row, Sim.Int.bp
	local hp, dmg = Sim.scalesAt(spec, level, rank ~= nil)
	local function health(scale)
		return bp(e.hp, bp(hp, scale))
	end
	local function hit(scale)
		return bp(bp(e.damage, scale), dmg)
	end
	lines[#lines + 1] = line(string.format(L.CODEX_AT_FMT, level), GREY)
	local text = string.format(L.CODEX_HEALTH_FMT, span(health(f.low), health(f.high)))
	if e.armor > 0 then
		text = text .. string.format(L.CODEX_ARMOR_FMT, e.armor, floor(100 * e.armor / (e.armor + rules.armorK) + 0.5))
	end
	lines[#lines + 1] = line(text, WHITE)
	if e.fuse then
		text = string.format(L.CODEX_FUSE_FMT, span(hit(f.low), hit(f.high)))
	else
		text = string.format(L.CODEX_HIT_FMT, span(hit(f.low), hit(f.high)), seconds(e.cooldown))
	end
	lines[#lines + 1] = line(text, WHITE)
	if e.castKind then
		local every = seconds(e.castTicks + e.castEvery)
		if e.castKind == Sim.Defs.CAST_SUMMON then
			text = string.format(L.CODEX_SUMMON_FMT, L["ENEMY_" .. e.castEnemy], e.castCount, every)
		else
			local fmt = e.castKind == Sim.Defs.CAST_BOLT and L.CODEX_BOLT_FMT or L.CODEX_HEAL_FMT
			text = string.format(fmt, number(bp(e.castPower, dmg)), every)
		end
		lines[#lines + 1] = line(text, WHITE)
	end
	if e.deathEnemy then
		lines[#lines + 1] = line(string.format(L.CODEX_SPLIT_FMT, L["ENEMY_" .. e.deathEnemy], e.deathCount), WHITE)
	end
	-- From the spawn ring to contact, in the compiled spec's distance units.
	local walk = spec.spawnDist - spec.tower.radius - e.radius * Sim.World.SUB
	lines[#lines + 1] = line(string.format(L.CODEX_WALK_FMT, seconds(walk / e.speed)), WHITE)
end

-- A count's line, with the day it counts from where the codex is older.
local function counted(text)
	local t = store()
	local since = t and t.counts and t.counts.since
	local day = since and ns.Api.formatDate(since)
	if day then
		text = text .. string.format(ns.L.CODEX_SINCE_FMT, day)
	end
	return line(text, GOOD)
end

-- The tooltip of a cell or an affix row: the entry's name, what it does,
-- then its state or the player's history with it. A card or an affix says
-- what it does once seen, an enemy how it fights once killed.
local function entryTooltip(self)
	local L = ns.L
	local section, key = self.kkSection, self.kkKey
	if not section then
		return
	end
	local state = Codex.state(section, key)
	local known = entries()
	local title
	local lines = {}
	if section == "cards" then
		if state == UNSEEN then
			title = L.CODEX_UNKNOWN
		else
			local id = "CARD_" .. key
			title = rawget(L, id .. "_TIP") or L[id]
			lines[#lines + 1] = line(L[id .. "_FACE"], WHITE)
			local note = rawget(L, id .. "_NOTE")
			if note then
				lines[#lines + 1] = line(note, GREY)
			end
			local card = known.card[key]
			local branch = card.class and card.family and rawget(L, "BRANCH_" .. card.class .. "_" .. card.family)
			if branch then
				lines[#lines + 1] = line(branch, GREY)
			end
			local class = card.class or ns.Main.class()
			local spec = ns.Main.spec(class)
			for _, text in ipairs(spec and ns.Ranks.ladder(spec, class, key) or {}) do
				lines[#lines + 1] = line(text, WHITE)
			end
		end
		local runs = tally("cardRuns", key)
		if state == DONE and runs > 0 then
			local fmt = runs == 1 and L.CODEX_CARD_RUN_FMT or L.CODEX_CARD_RUNS_FMT
			lines[#lines + 1] = counted(string.format(fmt, number(runs), number(tally("cardWins", key))))
		else
			lines[#lines + 1] = state == DONE and line(L.CODEX_CARD_DONE, GOOD)
				or line(state == SEEN and L.CODEX_CARD_SEEN or L.CODEX_UNSEEN, GREY)
		end
	elseif section == "enemies" then
		local entry = known.foe[key]
		title = state == UNSEEN and L.CODEX_UNKNOWN or L["ENEMY_" .. key]
		local family = L[entry.family]
		if entry.rank == "boss" then
			family = family .. ", " .. L.CODEX_END_BOSS
		elseif entry.rank == "elite" then
			family = family .. ", " .. L.CODEX_LESSER_BOSS
		end
		if state == DONE then
			local f = foe(key)
			family = family .. ", " .. creatureName(f.row.creature)
			if entry.rank then
				local fmt = #f.waves == 1 and L.CODEX_WAVE_FMT or L.CODEX_WAVES_FMT
				family = family .. ", " .. string.format(fmt, table.concat(f.waves, ", "))
			end
		end
		lines[#lines + 1] = line(family, GREY)
		if state == DONE then
			fightLines(lines, key, entry.rank)
		end
		local killed = state == DONE and tally("killed", key) or 0
		if killed > 0 then
			local text
			if entry.rank then
				-- A boss standing as the counts began was never counted met.
				text = string.format(L.CODEX_BOSS_KILLS_FMT, number(killed), number(math.max(killed, tally("met", key))))
			else
				text = string.format(killed == 1 and L.CODEX_KILL_FMT or L.CODEX_KILLS_FMT, number(killed))
			end
			lines[#lines + 1] = counted(text)
		else
			lines[#lines + 1] = state == DONE and line(L.CODEX_FOE_DONE, GOOD)
				or line(state == SEEN and L.CODEX_FOE_SEEN or L.CODEX_UNSEEN, GREY)
		end
	else
		local a = known.affix[key]
		title = state == UNSEEN and L.CODEX_UNKNOWN or L["AFFIX_" .. key]
		if state ~= UNSEEN then
			lines[#lines + 1] = line(ns.Main.affixRule(ns.Content.roster.rules, a), WHITE)
		end
		lines[#lines + 1] = line(string.format(L.CODEX_AFFIX_FROM_FMT, a.from), GREY)
		local runs = tally("affixRuns", key)
		if state == DONE and runs > 0 then
			local fmt = runs == 1 and L.CODEX_AFFIX_RUN_FMT or L.CODEX_AFFIX_RUNS_FMT
			lines[#lines + 1] = counted(string.format(fmt, number(tally("affixWins", key)), number(runs)))
		else
			lines[#lines + 1] = state == DONE and line(L.CODEX_AFFIX_DONE, GOOD)
				or line(state == SEEN and L.CODEX_AFFIX_SEEN or L.CODEX_AFFIX_UNSEEN, GREY)
		end
	end
	ns.Panels.showTooltip(self, title, lines)
end

-- Draws an entry's picture on cell b: a question mark while unseen, then
-- its icon or portrait, grey while only seen.
local function drawCell(b, section, key, state)
	b.kkSection, b.kkKey = section, key
	local icon = b.icon
	icon:SetVertexColor(1, 1, 1, 1)
	if state == UNSEEN then
		icon:SetTexture(QUESTION)
		icon:SetDesaturated(true)
		icon:SetVertexColor(0.6, 0.6, 0.6, 1)
		setBorder(b, BORDER_UNSEEN)
		return
	end
	local Api = ns.Api
	local foe = section == "enemies" and entries().foe[key]
	if foe then
		if not (foe.display and Api.hasPortrait() and Api.setPortrait(icon, foe.display)) then
			-- No portrait: the token's ring colour stands in.
			local look = foe.look
			icon:SetColorTexture(look.r / 255, look.g / 255, look.b / 255, 1)
		end
	elseif section == "affixes" then
		icon:SetTexture(ns.Content.affixIcon[key])
	else
		icon:SetTexture(entries().card[key].icon)
	end
	icon:SetDesaturated(state == SEEN)
	setBorder(b, state == DONE and BORDER_DONE or BORDER_SEEN)
end

local function cell(p, i)
	local b = p.cells[i]
	if not b then
		b = ns.Panels.iconButton(p, SIZE)
		b.border:SetPoint("TOPLEFT", b, "TOPLEFT", -EDGE, EDGE)
		b.border:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", EDGE, -EDGE)
		-- A portrait is round: without this square under it the border's
		-- colour fills the cell's corners and reads as a thick frame.
		b.back = b:CreateTexture(nil, "BORDER")
		b.back:SetAllPoints(b)
		b.back:SetColorTexture(0, 0, 0, 1)
		b:SetScript("OnEnter", entryTooltip)
		p.cells[i] = b
	end
	return b
end

local function rowLabel(p, i)
	local f = p.rowLabels[i]
	if not f then
		f = ns.Panels.label(p, "GameFontNormalSmall")
		f:SetWidth(ROW_LABEL_W)
		f:SetJustifyH("LEFT")
		f:SetWordWrap(false)
		p.rowLabels[i] = f
	end
	return f
end

local function affixRow(p, i)
	local r = p.affixRows[i]
	if not r then
		local Panels = ns.Panels
		r = {}
		r.level = Panels.label(p, "GameFontNormal")
		r.name = Panels.label(p, "GameFontNormalSmall")
		r.name:SetJustifyH("LEFT")
		r.state = Panels.label(p, "GameFontHighlightSmall")
		r.state:SetJustifyH("LEFT")
		p.affixRows[i] = r
	end
	return r
end

local function selectTab(p, tab)
	p.kkTab = tab
	ns.Panels.refresh()
end

local function stepGroup(p, step)
	local n = #entries().cards
	p.kkGroup = (p.kkGroup - 1 + step) % n + 1
	ns.Panels.refresh()
end

-- The group of the class the next run plays, or the first.
local function classGroup()
	local class = ns.Main.class()
	for i, group in ipairs(entries().cards) do
		if group.key == class then
			return i
		end
	end
	return 1
end

local function build(p)
	local Panels, L = ns.Panels, ns.L
	local names = { cards = L.CODEX_CARDS, enemies = L.CODEX_ENEMIES, bosses = L.CODEX_BOSSES, affixes = L.AFFIXES }
	p.summary = Panels.label(p, "GameFontDisableSmall")
	p.summary:SetPoint("TOP", p, "TOP", 0, -30)
	p.summary:SetWidth(W - 24)
	p.tabs = {}
	local left = -(#TABS * TAB_W + (#TABS - 1) * TAB_GAP) / 2
	for i, tab in ipairs(TABS) do
		local t = CreateFrame("Button", nil, p)
		t:SetSize(TAB_W, TAB_H)
		t:SetPoint("TOPLEFT", p, "TOP", left + (i - 1) * (TAB_W + TAB_GAP), TAB_TOP)
		t.back = t:CreateTexture(nil, "BACKGROUND")
		t.back:SetAllPoints(t)
		t.back:SetColorTexture(0.1, 0.1, 0.1, 0.8)
		t.line = t:CreateTexture(nil, "ARTWORK")
		t.line:SetPoint("BOTTOMLEFT", t, "BOTTOMLEFT", 0, 0)
		t.line:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT", 0, 0)
		t.line:SetHeight(2)
		t.line:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
		t.text = Panels.label(t, "GameFontNormalSmall")
		t.text:SetPoint("CENTER", t, "CENTER", 0, 1)
		t.text:SetText(names[tab])
		t:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
		t:SetScript("OnClick", function()
			selectTab(p, tab)
		end)
		t.kkTab = tab
		p.tabs[i] = t
	end
	p.group = Panels.label(p, "GameFontNormal")
	p.group:SetPoint("TOP", p, "TOP", 0, ARROW_TOP - 4)
	p.group:SetWidth(120)
	p.prevGroup = Panels.button(p, 26, function()
		stepGroup(p, -1)
	end)
	p.prevGroup:SetText("<")
	p.prevGroup:SetPoint("RIGHT", p.group, "LEFT", -10, 0)
	p.nextGroup = Panels.button(p, 26, function()
		stepGroup(p, 1)
	end)
	p.nextGroup:SetText(">")
	p.nextGroup:SetPoint("LEFT", p.group, "RIGHT", 10, 0)
	p.count = Panels.label(p)
	p.count:SetWidth(W - 24)
	p.legend = Panels.label(p, "GameFontDisableSmall")
	p.legend:SetPoint("TOP", p, "TOP", 0, LEGEND_TOP)
	p.legend:SetWidth(W - 24)
	p.cells, p.rowLabels, p.affixRows = {}, {}, {}
	p.kkTab = "cards"
	p.kkGroup = classGroup()
end

local function drawCards(p)
	local group = entries().cards[p.kkGroup]
	p.group:SetText(groupName(group.key))
	local seen, done, total = Codex.count("cards", p.kkGroup)
	p.count:SetText(string.format(ns.L.CODEX_CARDS_COUNT_FMT, seen, total, done))
	p.count:ClearAllPoints()
	p.count:SetPoint("TOP", p, "TOP", 0, COUNT_TOP_CARDS)
	for i, id in ipairs(group.ids) do
		local b = cell(p, i)
		local col, row = (i - 1) % CARD_COLUMNS, floor((i - 1) / CARD_COLUMNS)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", p, "TOPLEFT", CARD_LEFT + col * CARD_STEP, GRID_TOP_CARDS - row * CARD_STEP)
		drawCell(b, "cards", id, Codex.state("cards", id))
		b:Show()
	end
	return #group.ids
end

local function drawFoes(p, tab)
	local L = ns.L
	local seen, done, total = Codex.count(tab)
	p.count:SetText(string.format(L.CODEX_FOES_COUNT_FMT, seen, total, done))
	p.count:ClearAllPoints()
	p.count:SetPoint("TOP", p, "TOP", 0, COUNT_TOP)
	local n, y = 0, GRID_TOP
	for r, row in ipairs(Codex.foeRows(tab)) do
		local f = rowLabel(p, r)
		f:ClearAllPoints()
		f:SetPoint("TOPLEFT", p, "TOPLEFT", ROW_LABEL_X, y - (SIZE - 10) / 2)
		f:SetText(L[row.name])
		f:Show()
		for i, kind in ipairs(row.kinds) do
			n = n + 1
			local b = cell(p, n)
			local col, line = (i - 1) % FOE_COLUMNS, floor((i - 1) / FOE_COLUMNS)
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", p, "TOPLEFT", ROW_CELLS_X + col * CARD_STEP, y - line * CARD_STEP)
			drawCell(b, "enemies", kind, Codex.state("enemies", kind))
			b:Show()
		end
		y = y - ROW_STEP - floor((#row.kinds - 1) / FOE_COLUMNS) * CARD_STEP
	end
	return n, #Codex.foeRows(tab)
end

local function drawAffixes(p)
	local L = ns.L
	local seen, done, total = Codex.count("affixes")
	p.count:SetText(string.format(L.CODEX_AFFIXES_COUNT_FMT, seen, total, done))
	p.count:ClearAllPoints()
	p.count:SetPoint("TOP", p, "TOP", 0, COUNT_TOP)
	for i, a in ipairs(Codex.affixes()) do
		local y = GRID_TOP - (i - 1) * ROW_STEP
		local state = Codex.state("affixes", a.id)
		local r = affixRow(p, i)
		r.level:ClearAllPoints()
		r.level:SetPoint("TOPLEFT", p, "TOPLEFT", AFFIX_LEVEL_X, y - 6)
		r.level:SetText(string.format(L.RECORD_KEY_FMT, a.from))
		local b = cell(p, i)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", p, "TOPLEFT", AFFIX_ICON_X, y)
		drawCell(b, "affixes", a.id, state)
		b:Show()
		r.name:ClearAllPoints()
		r.name:SetPoint("TOPLEFT", p, "TOPLEFT", AFFIX_TEXT_X, y)
		r.name:SetWidth(W - AFFIX_TEXT_X - 12)
		r.name:SetText(state == UNSEEN and L.CODEX_UNKNOWN or L["AFFIX_" .. a.id])
		r.state:ClearAllPoints()
		r.state:SetPoint("TOPLEFT", p, "TOPLEFT", AFFIX_TEXT_X, y - AFFIX_LINE)
		r.state:SetWidth(W - AFFIX_TEXT_X - 12)
		local c = state == DONE and GOOD or GREY
		r.state:SetText(state == DONE and L.CODEX_AFFIX_DONE or state == SEEN and L.CODEX_AFFIX_SEEN
			or L.CODEX_AFFIX_UNSEEN)
		r.state:SetTextColor(c[1], c[2], c[3])
		r.level:Show()
		r.name:Show()
		r.state:Show()
	end
	return #Codex.affixes()
end

local function refresh(p)
	local L = ns.L
	local seen, done, total = Codex.totals()
	p.summary:SetText(string.format(L.CODEX_SUMMARY_FMT, seen, total, done))
	for _, t in ipairs(p.tabs) do
		local on = t.kkTab == p.kkTab
		if on then
			t.text:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
			t.line:Show()
		else
			t.text:SetTextColor(GREY[1], GREY[2], GREY[3])
			t.line:Hide()
		end
	end
	local cards = p.kkTab == "cards"
	for _, f in ipairs({ p.group, p.prevGroup, p.nextGroup }) do
		if cards then
			f:Show()
		else
			f:Hide()
		end
	end
	local cells, rows, affixes = 0, 0, 0
	if cards then
		cells = drawCards(p)
		p.legend:SetText(L.CODEX_CARDS_LEGEND)
	elseif p.kkTab == "affixes" then
		cells = drawAffixes(p)
		affixes = cells
		p.legend:SetText(L.CODEX_AFFIXES_LEGEND)
	else
		cells, rows = drawFoes(p, p.kkTab)
		p.legend:SetText(L.CODEX_FOES_LEGEND)
	end
	for i = cells + 1, #p.cells do
		p.cells[i]:Hide()
		p.cells[i].kkSection = nil
	end
	for i = rows + 1, #p.rowLabels do
		p.rowLabels[i]:Hide()
	end
	for i = affixes + 1, #p.affixRows do
		local r = p.affixRows[i]
		r.level:Hide()
		r.name:Hide()
		r.state:Hide()
	end
end

-- As the Talents and Leaderboard tiles: shut while no class content is
-- loaded, the codex's entries being read from it.
local function contentLoaded()
	return ns.Main.spec() ~= nil
end

-- The tile: done over total; its tooltip adds how many are seen.
local function status()
	if not contentLoaded() then
		return nil
	end
	local _, done, total = Codex.totals()
	return string.format(ns.L.CODEX_STATUS_FMT, done, total)
end

local function tip()
	local L = ns.L
	if not contentLoaded() then
		return { L.CODEX_TIP }
	end
	local seen, done, total = Codex.totals()
	return { L.CODEX_TIP, string.format(L.CODEX_SEEN_FMT, seen, total), string.format(L.CODEX_DONE_FMT, done) }
end

ns.Menu.register({
	id = "codex",
	order = 30,
	label = "CODEX",
	tip = tip,
	icon = ICON,
	width = W,
	height = H,
	build = build,
	refresh = refresh,
	status = status,
	enabled = contentLoaded,
})
