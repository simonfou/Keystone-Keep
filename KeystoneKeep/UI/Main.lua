local addonName, ns = ...

-- Wiring between the saved data, the simulation and the window. Loaded last:
-- it registers the events, so every handler finds its modules defined.

local Main = {}
ns.Main = Main

local MAX_STACK = 2000
local CLASS = "SHAMAN"

Main.unranked = false
Main.restoreFailed = false
-- Points the current run has claimed, and the level its win unlocked; kept
-- in the saved data with the run, so a reload keeps them.
Main.runPaid = 0
Main.runUnlocked = 0

local function saveRunPoints()
	ns.db.runPoints = { paid = Main.runPaid, unlocked = Main.runUnlocked }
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

-- The classes a run can play, in Content.classes order: a class with no
-- set, or whose set does not compile, is left out.
function Main.classes()
	local out = {}
	local classes = ns.Content and ns.Content.classes or {}
	for _, class in ipairs(classes) do
		if Main.spec(class) then
			out[#out + 1] = class
		end
	end
	return out
end

-- The class the next run plays: the Shaman while it can, otherwise the
-- first class that can.
function Main.class()
	if Main.spec(CLASS) then
		return CLASS
	end
	return Main.classes()[1] or CLASS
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

-- The profile, fitted to each class's content once per profile loaded.
local repaired = {}

function Main.profile()
	local p = ns.db and ns.db.profile
	local class = Main.class()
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

-- The keystone level the next run of the class starts at: the one last
-- chosen, within the levels the class has unlocked.
function Main.level(class)
	class = class or Main.class()
	local profile = Main.profile()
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
	local profile = Main.profile()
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
	local spec, profile = Main.spec(class), Main.profile()
	if not spec or not profile then
		return nil
	end
	return ns.Sim.Progress.header(spec, profile, class, level, ns.Api.freshSeed())
end

local function startRun(header)
	local L = ns.L
	if not Main.simReady() then
		ns.Api.print(L.NO_SIM)
		return
	end
	if ns.state.inCombat then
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
	Main.restoreFailed = false
	Main.unranked = false
	Main.runPaid = 0
	Main.runUnlocked = 0
	saveRunPoints()
	ns.db.fault = nil
	ns.Window.mainMenu = false
	ns.Window.screen = nil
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
	if not header or not Main.spec(header.class) then
		Main.newRun()
		return
	end
	startRun(headerFor(header.class, header.keystone))
end

-- Whether the ended run's win opened the next level.
function Main.canAdvance(world)
	local profile = Main.profile()
	if world.status ~= "won" or not profile or not Main.spec(world.header.class) then
		return false
	end
	return ns.Sim.Progress.class(profile, world.header.class).unlocked > world.header.keystone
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

-- Claims the milestones the run has reached. Called when its wave, draft
-- or status changes; a claim pays once per class and level.
function Main.onProgress(world)
	local profile = Main.profile()
	local h = world.header
	if not profile or world.status == "faulted" or not Main.spec(h.class) then
		return
	end
	local P = ns.Sim.Progress
	local c = P.class(profile, h.class)
	local unlocked = c.unlocked
	local won = world.status == "won"
	local paid = P.claim(profile, h.class, h.keystone, P.waveOf(world), won)
	if paid > 0 then
		Main.runPaid = Main.runPaid + paid
		saveRunPoints()
		ns.Api.print(string.format(ns.L.MILESTONE_FMT, paid, ns.L["CLASS_" .. h.class]))
	end
	if c.unlocked > unlocked then
		Main.runUnlocked = c.unlocked
		saveRunPoints()
		levels()[h.class] = c.unlocked
		ns.Api.print(string.format(ns.L.UNLOCKED_FMT, c.unlocked))
	end
end

-- The end screen's line: what the run earned.
function Main.endHint(world)
	local L = ns.L
	local parts = {}
	if Main.runPaid > 0 then
		parts[#parts + 1] = string.format(L.END_POINTS_FMT, Main.runPaid)
	end
	if Main.runUnlocked > 0 then
		parts[#parts + 1] = string.format(L.END_UNLOCKED_FMT, Main.runUnlocked)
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

function Main.toggle()
	if ns.state.inCombat then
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

local function restoreRun()
	local saved = ns.db.run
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
	local points = ns.db.runPoints
	if points then
		Main.runPaid, Main.runUnlocked = points.paid, points.unlocked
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
	ns.Window.create()
	ns.Api.hookGameMenu(onGameMenuShow, onGameMenuHide)
	restoreRun()
end

-- The snapshot is taken here and nowhere else in normal play: the client
-- writes saved variables only at logout, /reload, disconnect and quit.
function Main.onLogout()
	local db = ns.db
	if not db then
		return
	end
	local Driver = ns.Driver
	local world = Driver.getWorld()
	if not world then
		if not Main.restoreFailed then
			db.run = nil
		end
		return
	end
	local fault = Driver.fault
	if fault then
		db.run = Driver.lastGood
		db.fault = {
			message = fault.message,
			tick = fault.tick,
			stack = fault.stack and string.sub(fault.stack, 1, MAX_STACK),
			version = fault.version,
		}
		return
	end
	if world.status == "running" then
		local ok, snap = pcall(ns.Sim.snapshot, world)
		if ok and type(snap) == "string" then
			db.run = snap
		else
			db.run = Driver.lastGood
		end
		if not Main.unranked then
			db.fault = nil
		end
	else
		db.run = nil
		db.fault = nil
	end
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
