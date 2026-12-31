local addonName, ns = ...

-- The leaderboard's rows and its replay verifier, over the saved records
-- (Sim.Records), the runs friends sent (UI/Friends.lua) and the scores guild
-- members sent (UI/Guild.lua). Those two files send and read every message.
--
-- The verifier plays each class's best record, then its best Endless
-- run, again, then each friend's two, headless: a few ticks a frame
-- within BUDGET_MS, and never more than MAX_TICKS (a client without its
-- profiling clock reads no time passing), from the leaderboard panel's
-- OnUpdate, and never in combat. A record
-- waits its turn in the classes' order, then the friends'; starting one
-- takes a frame of its own. The verdict is kept in the saved record, so
-- each record plays once.
-- The player's two runs the guild waits for go first. They alone also play
-- with the panel closed (UI/Guild.lua drives them).

local Leaderboard = {}
ns.Leaderboard = Leaderboard

local BUDGET_MS = 2
local MAX_TICKS = 50

-- The replay under way: { class, kind, friend, shared, entry, r, rp }. entry is
-- the saved best it plays, from the store's map kind ("best" or
-- "endless"), or the one kept for friend (a key of Friends.kept); a new
-- best there replaces the entry and drops the replay. shared marks a run the
-- guild waits for.
local current
-- Records whose content no longer matches the class's, or whose class no
-- longer compiles, found this session: they show as played under older
-- rules.
local older = setmetatable({}, { __mode = "k" })
-- Each saved best's decoded record, false when it does not decode.
local decoded = setmetatable({}, { __mode = "k" })

-- Row states, in the order the leaderboard ranks their groups.
Leaderboard.VERIFIED = "verified"
Leaderboard.CHECKING = "checking"
Leaderboard.WAITING = "waiting"
Leaderboard.DIFFERS = "differs"
Leaderboard.OLDER = "older"
Leaderboard.UNKEPT = "unkept"
Leaderboard.NO_WIN = "nowin"

local GROUP = { verified = 1, checking = 1, waiting = 1, differs = 2, older = 2, unkept = 2, nowin = 3 }

local function store()
	return ns.db and ns.db.records
end

local function recordOf(entry)
	local r = decoded[entry]
	if r == nil then
		r = ns.Sim.Records.decode(entry.s) or false
		decoded[entry] = r
	end
	return r or nil
end

-- Whether the replay under way still plays the saved entry it started on.
local function currentStands(s)
	if current.friend then
		return ns.Friends.entry(current.friend, current.kind) == current.entry
	end
	return s[current.kind][current.class] == current.entry
end

-- Whether a record was played under other rules than this copy's.
local function isOlder(entry, r)
	return r.sim ~= ns.Sim.SIM_VERSION or older[entry] == true
end

-- The saved entry of the player's best run of a kind ("best" or
-- "endless") over every class, and its record, or nil: under the current
-- rules before older ones, then by keystone, then by wave, then in the
-- classes' order. One found to differ is no best.
function Leaderboard.best(kind)
	local s = store()
	local entry, r, filed
	for _, class in ipairs(s and ns.Main.classes() or {}) do
		local e = s[kind][class]
		local other = e and e.verdict ~= ns.Sim.Records.DIFFERS and recordOf(e)
		if other then
			local better = not r
			if r then
				local oldA, oldB = isOlder(e, other), isOlder(entry, r)
				if oldA ~= oldB then
					better = oldB
				elseif other.keystone ~= r.keystone then
					better = other.keystone > r.keystone
				else
					better = kind == "endless" and other.wave > r.wave
				end
			end
			if better then
				entry, r, filed = e, other, class
			end
		end
	end
	return entry, r, filed
end

-- The player's best win or best Endless run that still has to play again
-- before the guild can be told of it: its entry, kind and class, or nil.
function Leaderboard.unchecked()
	for _, kind in ipairs({ "best", "endless" }) do
		local entry, r, class = Leaderboard.best(kind)
		if entry and not entry.verdict and not isOlder(entry, r) then
			return entry, kind, class
		end
	end
	return nil
end

-- Called by Main.onProgress once per ended run that counts (a win that
-- goes on into Endless counts at the win, then once its Endless ends):
-- notes it, drops the replay of a best it replaced, and tells the friends
-- and the guild when it is the player's best over every class. Returns true
-- when it became its class's best (or best Endless).
function Leaderboard.onRunEnd(world)
	local s = store()
	if not s then
		return false
	end
	local ok, res = pcall(ns.Sim.Records.note, s, world)
	if not ok then
		ns.Window.reportError(tostring(res))
	end
	if current and not currentStands(s) then
		current = nil
	end
	if not ok or res ~= true then
		return false
	end
	local kind = world.endless and "endless" or "best"
	if Leaderboard.best(kind) == s[kind][world.header.class] then
		ns.Friends.onNewBest(kind)
		ns.Guild.onNewBest()
	end
	return true
end

-- The class's highest win as the profile holds it (the setup panel's
-- "Best win"), read without compiling its content.
local function profileBest(class)
	local profile = ns.db and ns.db.profile
	local c = profile and type(profile.classes) == "table" and profile.classes[class]
	local best = type(c) == "table" and c.best
	return type(best) == "number" and best or 0
end

-- What the row of a record shows.
local function recordState(entry, r)
	if isOlder(entry, r) then
		return Leaderboard.OLDER
	elseif entry.verdict == ns.Sim.Records.VERIFIED then
		return Leaderboard.VERIFIED
	elseif entry.verdict == ns.Sim.Records.DIFFERS then
		return Leaderboard.DIFFERS
	elseif current and current.entry == entry then
		return Leaderboard.CHECKING
	end
	return Leaderboard.WAITING
end

local function percent()
	local at, of = ns.Sim.Records.progress(current.rp)
	return math.floor(100 * at / math.max(1, of))
end

-- A best Endless run as its row's Endless cell shows it: { class,
-- keystone, wave, state, percent (while checking), sim }, or nil for none
-- (or one that no longer decodes).
local function endlessCell(entry)
	local r = entry and recordOf(entry)
	if not r then
		return nil
	end
	local cell = { class = r.class, keystone = r.keystone, wave = r.wave, state = recordState(entry, r), sim = r.sim }
	if cell.state == Leaderboard.CHECKING then
		cell.percent = percent()
	end
	return cell
end

-- Orders two rows: by their states' group, then the higher keystone, the
-- better Endless run (keystone, then wave), then their order.
local function rowBefore(a, b)
	local ga, gb = GROUP[a.state], GROUP[b.state]
	if ga ~= gb then
		return ga < gb
	elseif a.keystone ~= b.keystone then
		return a.keystone > b.keystone
	end
	local ea, eb = a.endless, b.endless
	local ka, kb = ea and ea.keystone or 0, eb and eb.keystone or 0
	if ka ~= kb then
		return ka > kb
	end
	local wa, wb = ea and ea.wave or 0, eb and eb.wave or 0
	if wa ~= wb then
		return wa > wb
	end
	return a.order < b.order
end

-- One row a class on offer: { class, keystone (0: no win), state,
-- percent (while checking), sim (the record's rules version), endless
-- (the class's best Endless run, endlessCell) }. A win the profile holds
-- above the class's record, or with none, is a win whose run was not kept
-- (won before records kept runs). Ranked: records under the current rules
-- not found to differ, then those that cannot be verified (found to
-- differ, under older rules, or not kept), then classes with no win;
-- within each, the higher keystone first, then the better Endless run
-- (keystone, then wave), then the classes' order.
function Leaderboard.rows()
	local s = store()
	local rows = {}
	local classes = ns.Main.classes()
	for i = 1, #classes do
		local class = classes[i]
		local entry = s and s.best[class]
		local r = entry and recordOf(entry)
		local best = profileBest(class)
		local row = { class = class, order = i, keystone = best, endless = endlessCell(s and s.endless[class]) }
		if r and r.keystone >= best then
			row.keystone = r.keystone
			row.state = recordState(entry, r)
			row.sim = r.sim
			if row.state == Leaderboard.CHECKING then
				row.percent = percent()
			end
		elseif best > 0 then
			row.state = Leaderboard.UNKEPT
		else
			row.state = Leaderboard.NO_WIN
		end
		rows[#rows + 1] = row
	end
	table.sort(rows, rowBefore)
	return rows
end

-- The Friends page's rows, ranked as the player's own are: the player's
-- best over every class, then one a friend heard from: { name (nil: the
-- player), class (nil: no kept win), keystone, state, percent, sim,
-- endless }.
function Leaderboard.friendRows()
	local rows = {}
	local function add(name, entry, endless)
		local r = entry and recordOf(entry)
		local row = { name = name, order = #rows, keystone = 0, state = Leaderboard.NO_WIN, endless = endlessCell(endless) }
		if r then
			row.class, row.keystone, row.state, row.sim = r.class, r.keystone, recordState(entry, r), r.sim
			if row.state == Leaderboard.CHECKING then
				row.percent = percent()
			end
		end
		rows[#rows + 1] = row
		return row
	end
	local mine = add(nil, (Leaderboard.best("best")), (Leaderboard.best("endless")))
	for _, class in ipairs(mine.class and {} or ns.Main.classes()) do
		local best = profileBest(class)
		if best > mine.keystone then
			mine.keystone, mine.state = best, Leaderboard.UNKEPT
		end
	end
	for _, f in ipairs(ns.Friends.kept()) do
		add(f.name, f.best, f.endless)
	end
	table.sort(rows, rowBefore)
	return rows
end

-- Orders two rows of the Guild page: a win before none, this copy's rules
-- before others', then the higher keystone, the better Endless run, the name.
local function guildBefore(a, b)
	if (a.keystone > 0) ~= (b.keystone > 0) then
		return a.keystone > 0
	elseif a.older ~= b.older then
		return b.older
	elseif a.keystone ~= b.keystone then
		return a.keystone > b.keystone
	end
	local ka, kb = a.endless and a.endless.keystone or 0, b.endless and b.endless.keystone or 0
	if ka ~= kb then
		return ka > kb
	end
	local wa, wb = a.endless and a.endless.wave or 0, b.endless and b.endless.wave or 0
	if wa ~= wb then
		return wa > wb
	end
	return (a.name or "") < (b.name or "")
end

-- The Guild page's rows, ranked: the player's best over every class, then
-- one a member heard: { name (nil: the player), class (nil: no win),
-- keystone, sim, older, endless = { class, keystone, wave, sim, older } }. A
-- row's sim and older are its win's, its Endless run's when it has no win.
function Leaderboard.guildRows()
	local rows = {}
	local function add(name, win, run)
		local sim = ns.Sim.SIM_VERSION
		local of = win or run
		rows[#rows + 1] = { name = name, class = win and win.class, keystone = win and win.keystone or 0,
			sim = of and of.sim, older = of ~= nil and of.sim ~= sim,
			endless = run and { class = run.class, keystone = run.keystone, wave = run.wave, sim = run.sim,
				older = run.sim ~= sim } }
	end
	local _, win = Leaderboard.best("best")
	local _, run = Leaderboard.best("endless")
	add(nil, win, run)
	for _, m in ipairs(ns.Guild.members()) do
		add(m.name, m.best, m.endless)
	end
	table.sort(rows, guildBefore)
	return rows
end

-- The last runs played, newest first, as saved.
function Leaderboard.recent()
	local s = store()
	return s and s.recent or {}
end

local KINDS = { "best", "endless" }

-- Starts playing a saved entry of a kind again: the replay to run, false
-- when a look settled it (one start, or one compile, takes a frame), nil
-- when there is nothing to play. class is the one the entry is filed
-- under, nil for a friend's, which stands for the record's own.
local function start(entry, kind, class, friend)
	local Records = ns.Sim.Records
	local r = entry and not entry.verdict and not older[entry] and recordOf(entry)
	if not r or r.sim ~= ns.Sim.SIM_VERSION then
		return nil
	end
	class = class or r.class
	local spec = ns.Main.spec(class)
	local rp, why
	if r.class ~= class or (kind == "endless" and not Records.isEndless(r))
		or (kind == "best" and r.status ~= "won") then
		-- Records.note files a record under its own class, only an
		-- Endless run's as a best Endless, and only a win as a best. A
		-- replay checks that the run ends as recorded, so an honest loss
		-- would otherwise play to verified.
		why = Records.DIFFERS
	elseif spec then
		rp, why = Records.replay(r, spec)
	end
	if rp then
		return { class = class, kind = kind, friend = friend, entry = entry, r = r, rp = rp }
	elseif why == Records.DIFFERS then
		entry.verdict = why
	else
		older[entry] = true
	end
	return false
end

-- The next record to play again, started: the player's own by class, then
-- the friends'. false when a look settled one, nil when none waits.
local function startNext(s)
	for _, class in ipairs(ns.Main.classes()) do
		for _, kind in ipairs(KINDS) do
			local started = start(s[kind][class], kind, class)
			if started ~= nil then
				return started
			end
		end
	end
	for _, f in ipairs(ns.Friends.kept()) do
		for _, kind in ipairs(KINDS) do
			local started = start(f[kind], kind, nil, f.key)
			if started ~= nil then
				return started
			end
		end
	end
	return nil
end

-- The player's two runs the guild waits for, ahead of every other record:
-- what start answers, or nil when none waits.
local function startShared()
	if not ns.Guild.checking() then
		return nil
	end
	local entry, kind, class = Leaderboard.unchecked()
	if not entry then
		return nil
	end
	local started = start(entry, kind, class)
	if started then
		started.shared = true
	end
	return started
end

-- One frame of the verifier. Returns true when a row changed: a replay
-- started or ended, or its percent moved. With sharedOnly (the guild's
-- check, the Leaderboard closed) only the runs the guild waits for play.
function Leaderboard.update(sharedOnly)
	if ns.state.inCombat then
		return false
	end
	local s = store()
	if not s then
		return false
	end
	if current and (not currentStands(s) or (sharedOnly and not current.shared)) then
		current = nil
	end
	if not current then
		local started = startShared()
		if started == nil and not sharedOnly then
			started = startNext(s)
		end
		if started then
			current = started
		end
		return started ~= nil
	end
	local Records = ns.Sim.Records
	local at, of = Records.progress(current.rp)
	local before = math.floor(100 * at / math.max(1, of))
	local t0 = ns.Api.profileMs()
	local ticks = 0
	repeat
		local ok, verdict = pcall(Records.advance, current.rp)
		if not ok then
			-- A friend can send a record made to raise: their error is no
			-- fault of this copy's to report.
			if not current.friend then
				ns.Window.reportError(tostring(verdict))
			end
			verdict = Records.DIFFERS
		end
		if verdict then
			current.entry.verdict = verdict
			current = nil
			return true
		end
		ticks = ticks + 1
	until ticks >= MAX_TICKS or ns.Api.profileMs() - t0 >= BUDGET_MS
	at, of = Records.progress(current.rp)
	return math.floor(100 * at / math.max(1, of)) ~= before
end

-- The class whose record plays again now, or nil.
function Leaderboard.checking()
	return current and current.class
end
