local addonName, ns = ...

-- The leaderboard's rows and its replay verifier, over the saved records
-- (Sim.Records). Own records only: the exchange of best runs with friends
-- (design.md section 9) stays off until a test between two clients passes
-- in game, so nothing here sends or reads a message.
--
-- The verifier plays each class's best record, then its best Endless
-- run, again, headless: a few ticks a frame within BUDGET_MS, and never
-- more than MAX_TICKS (a client without its profiling clock reads no
-- time passing), from the leaderboard panel's OnUpdate, so only while
-- that panel shows, and never in combat. A record waits its turn in the
-- classes' order; starting one takes a frame of its own. The verdict is
-- kept in the saved record, so each record plays once.

local Leaderboard = {}
ns.Leaderboard = Leaderboard

local BUDGET_MS = 2
local MAX_TICKS = 50

-- The replay under way: { class, kind, entry, r, rp }. entry is the saved
-- best it plays, from the store's map kind ("best" or "endless"); a new
-- best there for the class replaces the entry and drops it.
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
	return current and s[current.kind][current.class] == current.entry
end

-- Called by Main.onProgress once per ended run that counts (a win that
-- goes on into Endless counts at the win, then once its Endless ends):
-- notes it, and drops the replay of a best it replaced. Returns true when
-- it became its class's best (or best Endless).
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
	return ok and res == true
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
	if r.sim ~= ns.Sim.SIM_VERSION or older[entry] then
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

-- The class's best Endless run as its row's Endless cell shows it:
-- { keystone, wave, state, percent (while checking), sim }, or nil for
-- none (or one that no longer decodes).
local function endlessCell(s, class)
	local entry = s and s.endless[class]
	local r = entry and recordOf(entry)
	if not r then
		return nil
	end
	local cell = { keystone = r.keystone, wave = r.wave, state = recordState(entry, r), sim = r.sim }
	if cell.state == Leaderboard.CHECKING then
		cell.percent = percent()
	end
	return cell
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
		local row = { class = class, order = i, keystone = best, endless = endlessCell(s, class) }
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
	table.sort(rows, function(a, b)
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
	end)
	return rows
end

-- The last runs played, newest first, as saved.
function Leaderboard.recent()
	local s = store()
	return s and s.recent or {}
end

local KINDS = { "best", "endless" }

-- The next record to play again, started; nil when none waits. A record
-- under other rules is marked older on the way.
local function startNext()
	local s = store()
	if not s then
		return nil
	end
	local Records = ns.Sim.Records
	local classes = ns.Main.classes()
	for i = 1, #classes do
		local class = classes[i]
		for k = 1, #KINDS do
			local kind = KINDS[k]
			local entry = s[kind][class]
			local r = entry and not entry.verdict and not older[entry] and recordOf(entry)
			if r and r.sim == ns.Sim.SIM_VERSION then
				local spec = ns.Main.spec(class)
				local rp, why
				if r.class ~= class or (kind == "endless" and not Records.isEndless(r))
					or (kind == "best" and r.status ~= "won") then
					-- Records.note files a record under its own class, only
					-- an Endless run's as a best Endless, and only a win as
					-- a best. A replay checks that the run ends as recorded,
					-- so an honest loss would otherwise play to verified.
					why = Records.DIFFERS
				elseif spec then
					rp, why = Records.replay(r, spec)
				end
				if rp then
					return { class = class, kind = kind, entry = entry, r = r, rp = rp }
				elseif why == Records.DIFFERS then
					entry.verdict = why
				else
					older[entry] = true
				end
				-- One start, or one compile, a frame.
				return false
			end
		end
	end
	return nil
end

-- One frame of the verifier. Returns true when a row changed: a replay
-- started or ended, or its percent moved.
function Leaderboard.update()
	if ns.state.inCombat then
		return false
	end
	local s = store()
	if not s then
		return false
	end
	if current and not currentStands(s) then
		current = nil
	end
	if not current then
		local started = startNext()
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
			ns.Window.reportError(tostring(verdict))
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
