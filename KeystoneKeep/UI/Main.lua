local addonName, ns = ...

-- Wiring between the saved data, the simulation and the window. Loaded last:
-- it registers the events, so every handler finds its modules defined.

local Main = {}
ns.Main = Main

local MAX_STACK = 2000
local DEFAULT_CLASS = "SHAMAN"

Main.unranked = false
Main.restoreFailed = false
-- Points the current run has claimed, and the level its win unlocked; kept
-- in the saved data with the run, so a reload keeps them.
Main.runPaid = 0
Main.runUnlocked = 0
-- The best keystone the current run's win raised its class to, for the
-- end screen's line on the tower's hero; 0 when it raised none. Kept with
-- the two above.
Main.runReward = 0
-- The ended world whose run the records noted, so a run is noted once,
-- and the world whose Endless run they noted, so that is noted once too.
local noted, notedEndless
-- Whether the current run's Endless became its class's best Endless, for
-- the end screen. Not saved: an Endless run that ended is not resumed.
Main.runEndlessBest = false

-- The ended Rush's time in seconds, whether it is its class's new fastest,
-- and the achievement steps reached during the Rush on screen.
Main.rushTime = nil
Main.rushRecord = false
Main.rushNews = {}

-- The achievement steps the run earned (UI/Achievements.lua), each
-- { row, from, to }, for the end screen; empty when it earned none. Kept
-- with the points.
Main.runAchievements = {}

local function saveEarned()
	ns.db.runPoints = {
		paid = Main.runPaid,
		unlocked = Main.runUnlocked,
		reward = Main.runReward,
		news = ns.Achievements and ns.Achievements.saveNews(Main.runAchievements),
	}
end

local specs = {}

function Main.simReady()
	local Sim = ns.Sim
	return type(Sim) == "table"
		and type(Sim.newRun) == "function"
		and type(Sim.step) == "function"
		and type(Sim.snapshot) == "function"
		and type(Sim.restore) == "function"
		and type(Sim.drainEvents) == "function"
end

-- The classes on offer, in Content.classes order: a class with no set, or
-- whose set failed to compile, is left out. A set compiles when its class
-- is first chosen, shown or played, one class at a time: compiling every
-- set at once takes a frame of about 200 ms in the client. Until then a
-- set that does not compile is listed, so the arrows can show with one
-- class that runs, and the choice skips it.
function Main.classes()
	local out = {}
	local classes = ns.Content and ns.Content.classes or {}
	local sets = ns.Content and ns.Content.sets
	for _, class in ipairs(classes) do
		if sets and sets[class] ~= nil and specs[class] ~= false then
			out[#out + 1] = class
		end
	end
	return out
end

-- Whether a run can play class: Content.classes lists it and its set
-- compiles.
local function offered(class)
	local classes = ns.Content and ns.Content.classes or {}
	for i = 1, #classes do
		if classes[i] == class then
			return Main.spec(class) ~= nil
		end
	end
	return false
end

-- The class the next run plays: the one last chosen while a run can play
-- it, otherwise the Shaman while it can run, otherwise the first class
-- that can.
function Main.class()
	local settings = ns.db and ns.db.settings
	local chosen = settings and settings.class
	if type(chosen) == "string" and offered(chosen) then
		return chosen
	end
	if offered(DEFAULT_CLASS) then
		return DEFAULT_CLASS
	end
	local list = Main.classes()
	for i = 1, #list do
		if offered(list[i]) then
			return list[i]
		end
	end
	return DEFAULT_CLASS
end

-- Whether a run is being played: one that has ended or stopped on an
-- error is not.
function Main.runInProgress()
	local world = ns.Driver and ns.Driver.getWorld()
	return world ~= nil and world.status == "running"
end

-- Puts snap, the ranked run on screen as a snapshot or nil, into the saved
-- data. An invincible run has a key of its own: a released copy drops it
-- there, and one from before the key does not know it, so neither goes on
-- with it as a run that counts.
local function saveRun(snap)
	local db, world = ns.db, ns.Driver.getWorld()
	db.run, db.invincibleRun = nil, nil
	if world and world.invincible then
		db.invincibleRun = snap
	else
		db.run = snap
	end
end

-- Drops the world and what its run left in the saved data. The run's
-- milestones were claimed as it reached them, so nothing else goes.
local function dropRun()
	Main.unranked = false
	Main.runPaid = 0
	Main.runUnlocked = 0
	Main.runReward = 0
	Main.runAchievements = {}
	ns.db.runPoints = nil
	saveRun(nil)
	ns.db.fault = nil
	ns.Window.mainMenu = false
	ns.Window.screen = nil
	ns.Driver.setWorld(nil)
end

-- Chooses the class the next run plays. Refused for a class no run can
-- play, and while a run is in progress: that run keeps its own class.
-- A run of another class that has ended goes with its end screen, so
-- every screen left reads the class chosen.
function Main.setClass(class)
	if Main.runInProgress() or not offered(class) or not ns.db then
		return false
	end
	ns.db.settings.class = class
	local world = ns.Driver and ns.Driver.getWorld()
	if world and world.header.class ~= class then
		dropRun()
	end
	if ns.Window then
		ns.Window.refresh()
	end
	return true
end

-- Steps the chosen class through Main.classes() by step, wrapping around,
-- past any class whose set fails to compile.
function Main.cycleClass(step)
	if Main.runInProgress() then
		return false
	end
	local list = Main.classes()
	local n = #list
	if n == 0 then
		return false
	end
	local current, at = Main.class(), 1
	for i = 1, n do
		if list[i] == current then
			at = i
		end
	end
	for k = 1, n do
		if Main.setClass(list[(at - 1 + step * k) % n + 1]) then
			return true
		end
	end
	return false
end

-- The class in Main.classes() a name stands for, its key or its name in
-- any case, without compiling its set; nil for none.
local function named(name)
	local L = ns.L
	name = string.lower(string.match(name or "", "^%s*(.-)%s*$"))
	if name == "" then
		return nil
	end
	local list = Main.classes()
	for i = 1, #list do
		local class = list[i]
		if string.lower(class) == name or string.lower(L["CLASS_" .. class]) == name then
			return class
		end
	end
	return nil
end

-- The class a name stands for, its key or its name in any case, among
-- the classes a run can play; nil for none.
function Main.findClass(name)
	local class = named(name)
	return class and offered(class) and class or nil
end

-- The test command: the class named plays the next runs. A name not on
-- offer prints the list, which compiles nothing: a set not compiled yet
-- is listed even if it would fail.
function Main.chooseClass(name)
	local L = ns.L
	local class = named(name)
	if class then
		Main.leaveRush()
	end
	if class and Main.runInProgress() then
		ns.Api.print(L.CLASS_IN_RUN)
	elseif class and Main.setClass(class) then
		ns.Api.print(string.format(L.CLASS_CHOSEN_FMT, L["CLASS_" .. class]))
	else
		local names = {}
		local list = Main.classes()
		for i = 1, #list do
			names[i] = L["CLASS_" .. list[i]]
		end
		ns.Api.print(string.format(L.CLASS_LIST_FMT, table.concat(names, ", ")))
	end
end

local rushSpecs = {}

-- The class's compiled Rush content (Content/Rush.lua), marked rush, or
-- nil when it does not compile.
function Main.rushSpec(class)
	local spec = rushSpecs[class]
	if spec == nil then
		local Rush = ns.Content and ns.Content.rush
		local ok, compiled = false, nil
		if Rush and Main.spec(class) then
			ok, compiled = pcall(function()
				return ns.Sim.compile(Rush.set(class))
			end)
		end
		spec = ok and compiled or false
		if spec then
			spec.rush = true
		end
		rushSpecs[class] = spec
	end
	return spec or nil
end

-- Whether world, the one on screen by default, is a Rush.
function Main.isRush(world)
	world = world or ns.Driver.getWorld()
	return world ~= nil and world.spec ~= nil and world.spec.rush == true
end

-- Whether this session can read and play a Rush. One it cannot is kept, not
-- taken for one that no longer loads.
function Main.rushReady()
	return Main.simReady() and ns.Content ~= nil and ns.Content.rush ~= nil
end

-- Whether a Rush is saved away from the screen.
function Main.rushWaiting()
	return ns.db ~= nil and ns.db.rush ~= nil and not Main.isRush()
end

-- The class's compiled content, or nil when it does not compile.
function Main.spec(class)
	class = class or Main.class()
	local spec = specs[class]
	if spec == nil then
		local sets = ns.Content and ns.Content.sets
		local ok, compiled = false, nil
		if sets and sets[class] and ns.Sim and ns.Sim.compile then
			ok, compiled = pcall(ns.Sim.compile, sets[class])
		end
		spec = ok and compiled or false
		specs[class] = spec
	end
	return spec or nil
end

-- The profile, fitted to the class's content once per profile loaded;
-- class defaults to Main.class().
local repaired = {}

function Main.profile(class)
	local p = ns.db and ns.db.profile
	class = class or Main.class()
	if p and repaired[class] ~= p then
		repaired[class] = p
		local spec = Main.spec(class)
		if spec then
			ns.Sim.Progress.repair(spec, p, class)
		end
	end
	return p
end

local function levels()
	local settings = ns.db.settings
	if type(settings.levels) ~= "table" then
		settings.levels = {}
	end
	return settings.levels
end

-- The highest keystone the class has won, which the tower's hero dresses
-- for; 0 without a profile.
function Main.best(class)
	local profile = Main.profile(class)
	local classes = profile and profile.classes
	local c = type(classes) == "table" and classes[class]
	local best = type(c) == "table" and c.best
	return type(best) == "number" and best or 0
end

-- The keystone level the next run of the class starts at: the one last
-- chosen, within the levels the class has unlocked.
function Main.level(class)
	class = class or Main.class()
	local profile = Main.profile(class)
	if not profile then
		return 1
	end
	local unlocked = ns.Sim.Progress.class(profile, class).unlocked
	local level = levels()[class]
	if type(level) ~= "number" or level < 1 or level ~= math.floor(level) then
		level = 1
	end
	return math.min(level, unlocked)
end

function Main.setLevel(level, class)
	class = class or Main.class()
	local profile = Main.profile(class)
	if not profile then
		return
	end
	local unlocked = ns.Sim.Progress.class(profile, class).unlocked
	levels()[class] = math.max(1, math.min(unlocked, level))
	if ns.Panels then
		ns.Panels.refresh()
	end
end

local function headerFor(class, level)
	local spec, profile = Main.spec(class), Main.profile(class)
	if not spec or not profile then
		return nil
	end
	return ns.Sim.Progress.header(spec, profile, class, level, ns.Api.freshSeed())
end

local function faultOf(fault)
	return {
		message = fault.message,
		tick = fault.tick,
		stack = fault.stack and string.sub(fault.stack, 1, MAX_STACK),
		version = fault.version,
	}
end

-- A snapshot of the world on screen, or the last good one.
local function snapshotOf(world)
	local ok, snap = pcall(ns.Sim.snapshot, world)
	if ok and type(snap) == "string" then
		return snap
	end
	return ns.Driver.lastGood
end

-- Puts the ranked run on screen, or the lack of one, into the saved data:
-- at logout, and as a Rush takes the screen.
local function writeRanked()
	local db = ns.db
	local Driver = ns.Driver
	local world = Driver.getWorld()
	if not world then
		if not Main.restoreFailed then
			saveRun(nil)
		end
		return
	end
	local fault = Driver.fault
	if fault then
		saveRun(Driver.lastGood)
		db.fault = faultOf(fault)
		return
	end
	-- A won run is kept for the Endless its victory screen offers. A lost
	-- one, an Endless run that ended included, has nothing left to resume.
	if world.status == "running" or world.status == "won" then
		saveRun(snapshotOf(world))
		if not Main.unranked then
			db.fault = nil
		end
	else
		saveRun(nil)
		db.fault = nil
	end
end

local function forgetRush()
	local db = ns.db
	db.rush, db.rushFault, db.rushDraft, db.rushActive = nil, nil, nil, nil
end

-- The same for the Rush on screen, in its own place. One that ended is not
-- kept.
local function writeRush()
	local Driver = ns.Driver
	local world = Driver.getWorld()
	forgetRush()
	if Driver.fault then
		ns.db.rush = Driver.lastGood
		ns.db.rushFault = faultOf(Driver.fault)
	elseif world.status == "running" then
		ns.db.rush = snapshotOf(world)
	end
	if ns.db.rush then
		ns.db.rushDraft = Driver.waited
	end
end

local restoreRun

-- Saves the Rush on screen and puts the ranked run back, paused. Every
-- action on the ranked run goes through here first.
function Main.leaveRush()
	if not Main.isRush() then
		return
	end
	writeRush()
	ns.Driver.setWorld(nil)
	restoreRun()
	ns.Window.refresh()
end

-- Puts the saved Rush back on screen, paused. Returns whether it did: one
-- that no longer loads is dropped, since it would block every later Rush.
function Main.resumeRush()
	local db = ns.db
	local saved = db.rush
	if not saved or Main.isRush() or not Main.rushReady() then
		return false
	end
	local ok, world, err = pcall(ns.Sim.restore, saved, Main.rushSpec)
	if not ok or type(world) ~= "table" then
		forgetRush()
		ns.Api.print(string.format(ns.L.RUSH_RESTORE_FAILED, tostring(ok and err or world)))
		return false
	end
	local fault, waited = db.rushFault, db.rushDraft
	writeRanked()
	forgetRush()
	Main.rushNews = {}
	ns.Driver.pause("user")
	ns.Driver.setWorld(world, saved)
	ns.Driver.waited = waited or 0
	if fault and fault.version == ns.version then
		ns.Driver.markFaulted(fault.message, fault.tick, fault.stack)
	end
	return true
end

-- A new Rush of class with the ultimate of tree node ult. The ranked run
-- on screen is saved first and stays as it is.
function Main.startRush(class, ult)
	local L = ns.L
	if ns.state.inCombat and not ns.state.playsOn then
		ns.Api.print(L.IN_COMBAT)
		return
	end
	local spec = Main.simReady() and Main.rushSpec(class)
	if not spec then
		ns.Api.print(L.NO_SIM)
		return
	end
	local header = ns.Content.rush.header(spec, class, ult, ns.Api.freshSeed())
	local ok, world = pcall(ns.Sim.newRun, header, spec)
	if not ok or type(world) ~= "table" then
		ns.Api.print(string.format(L.RUN_START_FAILED, tostring(world)))
		return
	end
	if not Main.isRush() then
		writeRanked()
	end
	forgetRush()
	Main.rushNews = {}
	Main.rushTime, Main.rushRecord = nil, false
	ns.Window.mainMenu = false
	ns.Window.screen = nil
	ns.Window.options = false
	ns.Driver.setWorld(world)
	ns.Window.show()
	ns.Driver.unpause("user")
end

local function startRun(header, invincible)
	local L = ns.L
	if not Main.simReady() then
		ns.Api.print(L.NO_SIM)
		return
	end
	if ns.state.inCombat and not ns.state.playsOn then
		ns.Api.print(L.IN_COMBAT)
		return
	end
	if not header then
		ns.Api.print(L.NO_SIM)
		return
	end
	local ok, world = pcall(ns.Sim.newRun, header)
	if not ok or type(world) ~= "table" then
		ns.Api.print(string.format(L.RUN_START_FAILED, tostring(world)))
		return
	end
	if invincible then
		ns.Sim.makeInvincible(world)
	end
	Main.leaveRush()
	Main.restoreFailed = false
	Main.unranked = false
	Main.runPaid = 0
	Main.runUnlocked = 0
	Main.runReward = 0
	Main.runAchievements = {}
	Main.runEndlessBest = false
	saveEarned()
	ns.db.fault = nil
	ns.db.settings.class = header.class
	ns.Window.mainMenu = false
	ns.Window.screen = nil
	ns.Window.options = false
	ns.Driver.setWorld(world)
	ns.Window.show()
	-- Starting a run is the player's action, so it starts running.
	ns.Driver.unpause("user")
end

-- A run of the class at the chosen level, with the tree and Keep ranks it
-- can afford.
function Main.newRun()
	startRun(headerFor(Main.class(), Main.level()))
end

-- Same class and keystone level, fresh seed, the loadout as it is now.
function Main.restart()
	local world = ns.Driver.getWorld()
	local header = world and world.header
	if Main.isRush() then
		Main.startRush(header.class, header.ult)
		return
	end
	if not header or not Main.spec(header.class) then
		Main.newRun()
		return
	end
	startRun(headerFor(header.class, header.keystone))
end

-- Drops the run in progress.
function Main.abandon()
	if not Main.runInProgress() then
		return
	end
	if Main.isRush() then
		forgetRush()
		ns.Window.mainMenu = false
		ns.Window.screen = nil
		ns.Driver.setWorld(nil)
		restoreRun()
		ns.Window.refresh()
		return
	end
	dropRun()
end

-- The highest keystone the class had won before any reset: the profile's
-- best now or an earlier reset's, whichever is higher. The brag posts only
-- above it (Brag.floor).
local function bragFloor(class)
	local profile, kept = ns.db.profile, ns.db.resetBest
	local c = profile and type(profile.classes) == "table" and profile.classes[class]
	local best = type(c) == "table" and type(c.best) == "number" and c.best or 0
	local before = type(kept) == "table" and type(kept[class]) == "number" and kept[class] or 0
	return math.max(best, before)
end

-- Erases the account's progress: the run in progress, the Rush in progress
-- and the fastest Rush times, the profile, the records (Endless bests
-- included), the achievements with the Endless waves they are weighed from,
-- and the codex. The waves must go with the
-- achievements: left, the next weighing gives the Endless ones back. The settings, the window, the
-- version notice's memory and the schema stay. The resetBest floor is
-- taken first, from the profile about to go. Returns false without saved
-- data that loaded: data this session does not read is not erased here.
function Main.resetProgress()
	local db = ns.db
	if not db or ns.state.savedUnread ~= false or ns.state.dbNewer then
		return false
	end
	local floors, classes = {}, {}
	for class in pairs(type(db.profile) == "table" and type(db.profile.classes) == "table" and db.profile.classes or {}) do
		classes[class] = true
	end
	for class in pairs(type(db.resetBest) == "table" and db.resetBest or {}) do
		classes[class] = true
	end
	for class in pairs(classes) do
		local f = bragFloor(class)
		if f > 0 then
			floors[class] = f
		end
	end
	dropRun()
	forgetRush()
	db.rushBest = nil
	db.resetBest = floors
	db.profile = ns.Sim.Progress.load(nil)
	db.records = ns.Sim.Records.load(nil)
	db.profileBroken, db.recordsBroken = nil, nil
	db.settings.levels = nil
	if ns.Codex then
		db.codex = ns.Codex.load(nil)
	end
	if ns.Achievements then
		db.achievements = ns.Achievements.load(nil)
		db.endlessWaves = ns.Achievements.loadWaves(nil)
		ns.Achievements.update()
	end
	ns.Window.options = false
	ns.Api.print(ns.L.RESET_DONE)
	ns.Window.refresh()
	return true
end

-- Whether the ended run's win opened the next level: a win, or an
-- Endless run, which only a win opens.
function Main.canAdvance(world)
	local profile = Main.profile(world.header.class)
	if (world.status ~= "won" and not world.endless) or not profile or not Main.spec(world.header.class) then
		return false
	end
	return ns.Sim.Progress.class(profile, world.header.class).unlocked > world.header.keystone
end

-- Whether the ended run can go on into Endless: any win can, where its
-- content allows (Sim.Endless.canStart).
function Main.canEndless(world)
	return ns.Sim.Endless.canStart(world)
end

-- The Endless button's tooltip, with its numbers from the rules.
function Main.endlessTip(world)
	local E = ns.Sim.Endless
	return string.format(ns.L.ENDLESS_TIP_FMT, world.spec.waveN, E.WAVE_BP / 100, E.CYCLE, E.enrageWave(world.spec))
end

function Main.nextLevel()
	local world = ns.Driver.getWorld()
	if not world then
		return
	end
	local h = world.header
	Main.setLevel(h.keystone + 1, h.class)
	startRun(headerFor(h.class, h.keystone + 1))
end

-- Adds to news the achievement steps the saved progress, codex and Endless
-- waves reach now, each named once in the chat. Returns whether it added any.
local function weighAchievements(news)
	local Achievements = ns.Achievements
	if not Achievements then
		return false
	end
	local first = #news + 1
	Achievements.update(news)
	for i = first, #news do
		ns.Api.print(Achievements.newsLine(news[i], true))
	end
	return #news >= first
end

-- A Keep purchase can reach a goal outside any run, with no end screen to
-- name its reward: the chat names both.
function Main.weighPurchase()
	local news = {}
	if not weighAchievements(news) then
		return
	end
	local faction = ns.Api.playerFaction()
	for _, n in ipairs(news) do
		for k = n.from + 1, n.to do
			local reward = ns.Achievements.rewardLine(n.row, k, faction)
			if reward then
				ns.Api.print(reward)
			end
		end
	end
end

-- The fastest Rush won with class, in seconds, or nil.
function Main.rushBest(class)
	local best = ns.db and ns.db.rushBest
	return best and best[class]
end

-- Seconds as minutes and seconds, "3:07".
function Main.clock(seconds)
	return string.format("%.0f:%02.0f", math.floor(seconds / 60), seconds % 60)
end

-- A Rush pays nothing, posts nothing and enters no record. Its end keeps
-- the time taken, card picks included and pauses not, and the class's
-- fastest. The codex counts it as any run, and so do the achievements the
-- codex gives, listed apart from the ranked run's.
local function rushProgress(world)
	if world.status == "faulted" then
		return
	end
	weighAchievements(Main.rushNews)
	if world.status == "running" then
		return
	end
	Main.rushTime = math.floor(world.tick / ns.Sim.TICK_RATE + ns.Driver.waited)
	Main.rushRecord = false
	if world.status == "won" then
		local class = world.header.class
		local best = Main.rushBest(class)
		if not best or Main.rushTime < best then
			ns.db.rushBest = ns.db.rushBest or {}
			ns.db.rushBest[class] = Main.rushTime
			Main.rushRecord = true
		end
	end
end

-- Claims the milestones the run has reached. Called when its wave, draft
-- or status changes; a claim pays once per class and level. Endless
-- claims nothing (design.md section 5: only official runs earn points),
-- but its waves count for the achievements; its end goes to the records.
-- An invincible run claims and keeps nothing, its Endless included: its win
-- only posts the brag, where a real one would be a new best.
function Main.onProgress(world)
	if Main.isRush(world) then
		rushProgress(world)
		return
	end
	local h = world.header
	local profile = Main.profile(h.class)
	if not profile or world.status == "faulted" or not Main.spec(h.class) then
		return
	end
	if world.invincible then
		if world.status == "won" and noted ~= world then
			noted = world
			if ns.Brag and h.keystone > Main.best(h.class) then
				ns.Brag.onNewBest(world, h.class, h.keystone)
			end
		end
		return
	end
	if world.endless then
		if ns.Achievements then
			ns.Achievements.noteEndless(world)
		end
		if weighAchievements(Main.runAchievements) then
			saveEarned()
		end
		if world.status == "lost" and notedEndless ~= world and not Main.unranked then
			notedEndless = world
			if ns.Leaderboard then
				Main.runEndlessBest = ns.Leaderboard.onRunEnd(world)
			end
		end
		return
	end
	local P = ns.Sim.Progress
	local c = P.class(profile, h.class)
	local unlocked = c.unlocked
	local best = c.best
	local won = world.status == "won"
	local paid = P.claim(profile, h.class, h.keystone, P.waveOf(world), won)
	if paid > 0 then
		Main.runPaid = Main.runPaid + paid
		saveEarned()
		ns.Api.print(string.format(ns.L.MILESTONE_FMT, paid, ns.L["CLASS_" .. h.class]))
	end
	if c.unlocked > unlocked then
		Main.runUnlocked = c.unlocked
		saveEarned()
		levels()[h.class] = c.unlocked
		ns.Api.print(string.format(ns.L.UNLOCKED_FMT, c.unlocked))
	end
	-- A new personal best, after the claim so the profile holds it
	-- whatever the brag does.
	if won and c.best > best then
		Main.runReward = c.best
		saveEarned()
		if ns.Brag then
			ns.Brag.onNewBest(world, h.class, c.best)
		end
	end
	-- After the claim; the codex was noted just before.
	if weighAchievements(Main.runAchievements) then
		saveEarned()
	end
	-- An ended run goes to the records, once; an unranked one does not.
	if (won or world.status == "lost") and noted ~= world and not Main.unranked then
		noted = world
		if ns.Leaderboard then
			ns.Leaderboard.onRunEnd(world)
		end
	end
end

-- The names of the affixes active at keystone level k of spec, joined, or
-- nil when none is.
function Main.affixNames(spec, k)
	local L = ns.L
	local list, n = ns.Sim.affixesAt(spec, k)
	if n == 0 then
		return nil
	end
	local names = {}
	for i = 1, n do
		names[i] = L["AFFIX_" .. list[i].id]
	end
	return table.concat(names, ", ")
end

-- The numbers a rule's tooltip string formats, in the string's order; sizes
-- are in percent, times in seconds at 20 ticks each.
local function affixNumbers(rules, a)
	if a.kind == ns.Sim.Defs.AFFIX_SCALE then
		return a.hpBp / 100
	elseif a.kind == ns.Sim.Defs.AFFIX_WOUND then
		return a.stepBp / 100, a.ticks / 20, a.stacks
	elseif a.kind == ns.Sim.Defs.AFFIX_BOLSTER then
		return a.bp / 100, a.radius, a.stacks
	end
	return rules.lowHpBp / 100, a.bp / 100
end

-- Affix row a's rule in words, with its numbers. rules are the roster's and
-- a is one of their rows: a compiled spec holds the radius in 1/256 units.
function Main.affixRule(rules, a)
	return string.format(ns.L["AFFIX_" .. a.id .. "_TIP_FMT"], affixNumbers(rules, a))
end

-- One line a tooltip shows for each affix active at level k: its name and
-- its rule's numbers.
function Main.affixTipLines(spec, k)
	local L = ns.L
	local rules, row = ns.Content.roster.rules, {}
	for _, a in ipairs(rules.affixes) do
		row[a.id] = a
	end
	local list, n = ns.Sim.affixesAt(spec, k)
	local out = {}
	for i = 1, n do
		local id = list[i].id
		out[i] = L["AFFIX_" .. id] .. ": " .. Main.affixRule(rules, row[id])
	end
	return out
end

-- The names of the affixes that start at level k, joined, or nil.
function Main.affixesNewAt(spec, k)
	local L = ns.L
	local names = {}
	for i = 1, spec.affixN do
		local a = spec.affixes[i]
		if a.from == k then
			names[#names + 1] = L["AFFIX_" .. a.id]
		end
	end
	return #names > 0 and table.concat(names, ", ") or nil
end

-- The setup panel's affix line for level k: the names, or at the level
-- before the first affix where it starts.
function Main.affixSetupText(spec, k)
	local L = ns.L
	local names = Main.affixNames(spec, k)
	if names then
		return names
	end
	local first
	for i = 1, spec.affixN do
		local from = spec.affixes[i].from
		if not first or from < first then
			first = from
		end
	end
	if first and k == first - 1 then
		return string.format(L.AFFIX_FROM_FMT, first)
	end
	return ""
end

-- Appends to parts each achievement step the run earned, then what each
-- step unlocked: an outfit by its name for the player's faction, a tier 1
-- piece by the client's name for it once its data is in.
local function newsLines(parts, news)
	local Achievements = ns.Achievements
	news = news or Main.runAchievements
	if #news > 0 then
		local faction = ns.Api.playerFaction()
		local function rewards(n)
			for k = n.from + 1, n.to do
				parts[#parts + 1] = Achievements.rewardLine(n.row, k, faction)
			end
		end
		-- The easy goals come several to a run: they share one line, then
		-- what they unlocked.
		local easy, names = {}, {}
		for i = 1, #news do
			local n = news[i]
			if n.row.tab == "start" then
				easy[#easy + 1] = n
				names[#names + 1] = Achievements.name(n.row)
			else
				parts[#parts + 1] = Achievements.newsLine(n)
				rewards(n)
			end
		end
		if #easy == 1 then
			parts[#parts + 1] = Achievements.newsLine(easy[1])
		elseif #easy > 1 then
			parts[#parts + 1] = string.format(ns.L.END_ACHS_FMT, table.concat(names, ns.L.LIST_SEP))
		end
		for i = 1, #easy do
			rewards(easy[i])
		end
	end
end

-- The end screen's line: what the run earned; for an Endless run, how it
-- ended, whether it is its class's new best Endless and the achievement
-- steps the run earned, its win's included.
function Main.endHint(world)
	local L = ns.L
	local parts = {}
	if Main.isRush(world) then
		local class = world.header.class
		local name, best = L["CLASS_" .. class], Main.rushBest(class)
		if world.status == "won" then
			parts[1] = string.format(L.RUSH_TIME_FMT, Main.clock(Main.rushTime))
		else
			parts[1] = string.format(L.RUSH_FELL_FMT, world.wave, world.spec.waveN, Main.clock(Main.rushTime))
		end
		if Main.rushRecord then
			parts[2] = string.format(L.RUSH_RECORD_FMT, name)
		elseif best then
			parts[2] = string.format(L.RUSH_BEST_FMT, name, Main.clock(best))
		else
			parts[2] = string.format(L.RUSH_NO_BEST_FMT, name)
		end
		newsLines(parts, Main.rushNews)
		return table.concat(parts, "\n")
	end
	if world.endless then
		if world.wave >= ns.Sim.Endless.enrageWave(world.spec) then
			parts[1] = string.format(L.ENDLESS_ENRAGED_FMT, world.wave)
		else
			parts[1] = string.format(L.ENDLESS_FELL_FMT, world.wave)
		end
		if Main.runEndlessBest then
			parts[2] = string.format(L.ENDLESS_BEST_FMT, world.header.keystone, world.wave)
		end
		newsLines(parts)
		return table.concat(parts, "\n")
	end
	if world.invincible then
		parts[1] = L.END_INVINCIBLE
	end
	if Main.runPaid > 0 then
		parts[#parts + 1] = string.format(L.END_POINTS_FMT, Main.runPaid)
	end
	if Main.runUnlocked > 0 then
		parts[#parts + 1] = string.format(L.END_UNLOCKED_FMT, Main.runUnlocked)
	end
	-- The piece of the class's outfit the win earned, by the client's name
	-- for it once its data is in.
	local Skin = ns.Skin
	local item = Main.runReward > 0 and Skin and Skin.rewardItem(world.header.class, Main.runReward)
	if item then
		local name = ns.Api.itemName(item)
		parts[#parts + 1] = name and string.format(L.END_HERO_FMT, name) or L.END_HERO
	end
	newsLines(parts)
	-- A win that opens the next level names the affixes it brings.
	if world.status == "won" and Main.runUnlocked > 0 then
		local k = world.header.keystone + 1
		local added = Main.affixesNewAt(world.spec, k)
		if added then
			parts[#parts + 1] = string.format(L.AFFIX_NEXT_FMT, k, added)
		end
	end
	if #parts == 0 then
		return world.status == "won" and L.END_WON or L.END_NOTHING
	end
	return table.concat(parts, "\n")
end

-- Points and levels granted outside runs, for testing.
function Main.grant(n)
	local profile = Main.profile()
	if not profile or not Main.spec() then
		ns.Api.print(ns.L.NO_SIM)
		return
	end
	ns.Sim.Progress.grant(profile, Main.class(), n)
	ns.Api.print(string.format(ns.L.GRANTED_FMT, n))
	ns.Window.refresh()
end

function Main.unlock(level)
	local profile = Main.profile()
	if not profile or not Main.spec() then
		ns.Api.print(ns.L.NO_SIM)
		return
	end
	local P = ns.Sim.Progress
	local class = Main.class()
	P.unlock(profile, class, level)
	ns.Api.print(string.format(ns.L.UNLOCKED_FMT, P.class(profile, class).unlocked))
	ns.Window.refresh()
end

-- The tower takes no damage for the rest of the ranked run in progress, or
-- for a new run of the class and level chosen when there is none. What the
-- run earned before stays; from here on it keeps nothing.
function Main.invincible()
	local L = ns.L
	if Main.isRush() then
		ns.Api.print(L.INVINCIBLE_RUSH)
		return
	end
	if Main.runInProgress() then
		ns.Sim.makeInvincible(ns.Driver.getWorld())
		ns.Window.refresh()
	else
		startRun(headerFor(Main.class(), Main.level()), true)
		if not Main.runInProgress() then
			return
		end
	end
	local h = ns.Driver.getWorld().header
	local class, best = L["CLASS_" .. h.class], bragFloor(h.class)
	local post
	if h.keystone <= best then
		post = string.format(L.INVINCIBLE_NO_BEST_FMT, h.keystone, class, best)
	elseif ns.Brag.muted() then
		post = L.INVINCIBLE_MUTED
	else
		post = string.format(L.INVINCIBLE_POSTS_FMT, ns.Brag.channelLabel(ns.Brag.channel()), h.keystone, class)
	end
	ns.Api.print(L.INVINCIBLE_ON .. " " .. post)
end

function Main.toggle()
	if ns.state.inCombat and not ns.state.playsOn then
		-- Up in such a fight, the window is faded and takes no click: this is
		-- the one way to close it.
		if ns.Window.isShown() then
			ns.state.reopenAfterCombat = false
			ns.Window.hide()
			return
		end
		ns.state.reopenAfterCombat = not ns.state.reopenAfterCombat
		if ns.state.reopenAfterCombat then
			ns.Api.print(ns.L.IN_COMBAT)
		end
		return
	end
	ns.Window.toggle()
end

local function onGameMenuShow()
	if ns.Window.isShown() then
		ns.Driver.pause("menu")
		ns.Driver.pause("user")
	end
end

local function onGameMenuHide()
	ns.Driver.unpause("menu")
end

function restoreRun()
	local saved = ns.db.run or ns.db.invincibleRun
	if not saved then
		return
	end
	if not Main.simReady() then
		Main.restoreFailed = true
		return
	end
	local ok, world, err = pcall(ns.Sim.restore, saved, Main.spec)
	if not ok or type(world) ~= "table" then
		Main.restoreFailed = true
		ns.Api.print(string.format(ns.L.RESTORE_FAILED, tostring(ok and err or world)))
		return
	end
	if not ns.db.run then
		ns.Sim.makeInvincible(world)
	end
	local points = ns.db.runPoints
	if points then
		Main.runPaid, Main.runUnlocked = points.paid, points.unlocked
		Main.runReward = type(points.reward) == "number" and points.reward or 0
		if ns.Achievements then
			Main.runAchievements = ns.Achievements.loadNews(points.news)
		end
	end
	-- The run plays the class its snapshot names, whatever was chosen
	-- since; the panels follow it while it is in progress.
	if offered(world.header.class) then
		ns.db.settings.class = world.header.class
	end
	-- A restored run is always paused: resuming is the player's action.
	ns.Driver.pause("user")
	ns.Driver.setWorld(world, saved)
	local fault = ns.db.fault
	if fault then
		if fault.version == ns.version then
			-- Same code, same deterministic error: the run stays stopped.
			ns.Driver.markFaulted(fault.message, fault.tick, fault.stack)
		else
			Main.unranked = true
		end
	end
end

function Main.onLogin()
	-- The minimap button stands apart from the window: one that fails to
	-- build is handed on, and /kk still opens the window.
	local ok, err = pcall(ns.MinimapButton.create)
	if not ok then
		ns.Window.reportError(tostring(err))
	end
	-- A window that fails to build can play no run: the saved one is not
	-- restored, and stays in the saved data at logout.
	ok, err = pcall(ns.Window.create)
	if not ok then
		Main.restoreFailed = true
		ns.Window.createFailed(err)
		return
	end
	-- The game menu's hooks only pause the run; an error there is handed
	-- on and the saved run is still restored.
	ok, err = pcall(ns.Api.hookGameMenu, onGameMenuShow, onGameMenuHide)
	if not ok then
		ns.Window.reportError(tostring(err))
	end
	restoreRun()
	if ns.db.rushActive then
		Main.resumeRush()
	end
end

-- The snapshot is taken here and nowhere else in normal play: the client
-- writes saved variables only at logout, /reload, disconnect and quit.
function Main.onLogout()
	local db = ns.db
	if not db then
		return
	end
	if Main.isRush() then
		writeRush()
		db.rushActive = db.rush ~= nil or nil
		return
	end
	db.rushActive = nil
	writeRanked()
end

local function formatMetric(value, pattern)
	if type(value) == "number" then
		return string.format(pattern or "%.2f", value)
	end
	return ns.L.NOT_AVAILABLE
end

function Main.printPerf()
	local Api = ns.Api
	ns.Api.print(string.format(ns.L.PERF_FMT,
		ns.Driver.lastCostMs or 0,
		formatMetric(Api.addonMetric("RecentAverageTime")),
		formatMetric(Api.addonMetric("PeakTime")),
		formatMetric(Api.addonMetric("CountTimeOver5Ms"), "%.0f")))
end

ns.Api.registerEvents(ns.events, ns.dispatch)
