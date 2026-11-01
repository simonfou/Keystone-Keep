local addonName, ns = ...

-- Wiring between the saved data, the simulation and the window. Loaded last:
-- it registers the events, so every handler finds its modules defined.

local Main = {}
ns.Main = Main

local MAX_STACK = 2000

Main.unranked = false
Main.restoreFailed = false

function Main.simReady()
	local Sim = ns.Sim
	return type(Sim) == "table"
		and type(Sim.newRun) == "function"
		and type(Sim.step) == "function"
		and type(Sim.snapshot) == "function"
		and type(Sim.restore) == "function"
		and type(Sim.drainEvents) == "function"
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
	local ok, world = pcall(ns.Sim.newRun, header)
	if not ok or type(world) ~= "table" then
		ns.Api.print(string.format(L.RUN_START_FAILED, tostring(world)))
		return
	end
	Main.restoreFailed = false
	Main.unranked = false
	ns.db.fault = nil
	ns.Window.mainMenu = false
	ns.Driver.setWorld(world)
	ns.Window.show()
	-- Starting a run is the player's action, so it starts running.
	ns.Driver.unpause("user")
end

function Main.newRun()
	startRun({ seed = ns.Api.freshSeed(), keystone = 1, class = "TEST" })
end

-- Same class and keystone level, fresh seed.
function Main.restart()
	local world = ns.Driver.getWorld()
	local header = world and world.header
	startRun({
		seed = ns.Api.freshSeed(),
		keystone = header and header.keystone or 1,
		class = header and header.class or "TEST",
	})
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
	local ok, world, err = pcall(ns.Sim.restore, saved)
	if not ok or type(world) ~= "table" then
		Main.restoreFailed = true
		ns.Api.print(string.format(ns.L.RESTORE_FAILED, tostring(ok and err or world)))
		return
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
