local addonName, ns = ...

-- Loaded first: everything here that touches another module does so inside
-- a handler, which runs after every file of the addon has loaded.

ns.name = addonName
ns.SCHEMA = 1
ns.state = {
	inCombat = false,
	reopenAfterCombat = false,
}

local migrations = {
	-- [2] = function(db) end,
}

function ns.initDB(saved)
	local db = saved
	if type(db) ~= "table" then
		db = {}
	end
	if type(db.schema) ~= "number" then
		db.schema = ns.SCHEMA
	end
	-- A schema that is no whole number from 1 up reads as the first, so
	-- the migrations run once each from there.
	local s = db.schema
	if s ~= s or s < 1 or s ~= math.floor(s) then
		db.schema = 1
	end
	if db.schema > ns.SCHEMA then
		ns.state.dbNewer = true
	else
		for v = db.schema + 1, ns.SCHEMA do
			local migrate = migrations[v]
			if migrate then
				migrate(db)
			end
			db.schema = v
		end
	end
	if type(db.settings) ~= "table" then
		db.settings = {}
	end
	-- The class last chosen; read against the content, which may lack it.
	if type(db.settings.class) ~= "string" then
		db.settings.class = nil
	end
	if type(db.window) ~= "table" then
		db.window = nil
	end
	if type(db.run) ~= "string" then
		db.run = nil
	end
	if type(db.fault) ~= "table" then
		db.fault = nil
	end
	local points = db.runPoints
	if type(points) ~= "table" or type(points.paid) ~= "number" or type(points.unlocked) ~= "number" then
		db.runPoints = nil
	end
	-- Progress between runs: repaired in place, or started over when the
	-- simulation that reads it did not load.
	local Progress = ns.Sim and ns.Sim.Progress
	if Progress then
		local ok, profile = pcall(Progress.load, db.profile)
		if ok then
			db.profile = profile
		else
			db.profileBroken = db.profile
			db.profile = Progress.load(nil)
		end
	end
	return db
end

local function enterCombat()
	ns.state.inCombat = true
	ns.Driver.pause("combat")
	ns.Driver.pause("user")
	if ns.Window.isShown() then
		ns.state.reopenAfterCombat = true
		ns.Window.hide()
	end
end

local handlers = {}
ns.events = handlers

handlers.ADDON_LOADED = function(name)
	if name ~= addonName then
		return
	end
	ns.db = ns.initDB(ns.Api.getSaved("KeystoneKeepDB"))
	ns.Api.setSaved("KeystoneKeepDB", ns.db)
	ns.version = ns.Api.addonMetadata("Version") or "unknown"
	ns.Api.selfCheck()
	ns.Api.registerSlash("KEYSTONEKEEP", { "/kk", "/keystonekeep" }, ns.onSlash)
	ns.Api.setGlobal("KeystoneKeep_OnAddonCompartmentClick", function()
		ns.Main.toggle()
	end)
end

handlers.PLAYER_LOGIN = function()
	ns.Client.reportWarnings()
	if ns.state.dbNewer then
		ns.Api.print(ns.L.DB_NEWER)
	end
	ns.Main.onLogin()
end

handlers.PLAYER_LOGOUT = function()
	ns.Main.onLogout()
end

handlers.PLAYER_REGEN_DISABLED = enterCombat

handlers.PLAYER_REGEN_ENABLED = function()
	ns.state.inCombat = false
	ns.Driver.unpause("combat")
	if ns.state.reopenAfterCombat then
		ns.state.reopenAfterCombat = false
		ns.Window.show()
	end
end

-- PLAYER_REGEN_DISABLED does not fire after a /reload or reconnect in combat.
handlers.PLAYER_ENTERING_WORLD = function()
	if ns.Api.inCombat() then
		enterCombat()
	end
end

function ns.dispatch(event, ...)
	local handler = handlers[event]
	if handler then
		handler(...)
	end
end

-- A whole number from -1000 to 1000, or nil.
local function smallInt(arg)
	local n = tonumber(arg)
	if n and n == math.floor(n) and n >= -1000 and n <= 1000 then
		return n
	end
	return nil
end

function ns.onSlash(msg)
	local cmd, arg = string.match(msg or "", "^%s*(%S*)%s*(.-)%s*$")
	cmd = string.lower(cmd or "")
	if cmd == "" then
		ns.Main.toggle()
	elseif cmd == "new" then
		ns.Main.newRun()
	elseif cmd == "reset" then
		ns.Window.resetGeometry()
	elseif cmd == "perf" then
		ns.Main.printPerf()
	elseif cmd == "state" then
		if ns.Window and ns.Window.printState then
			ns.Window.printState()
		end
	elseif cmd == "grant" and smallInt(arg) then
		ns.Main.grant(smallInt(arg))
	elseif cmd == "unlock" and smallInt(arg) then
		ns.Main.unlock(smallInt(arg))
	elseif cmd == "class" then
		ns.Main.chooseClass(arg)
	else
		ns.Api.print(ns.L.SLASH_USAGE)
	end
end
