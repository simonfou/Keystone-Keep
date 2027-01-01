local addonName, ns = ...

-- Loaded first: everything here that touches another module does so inside
-- a handler, which runs after every file of the addon has loaded.

ns.name = addonName
-- A development copy takes the test commands. git archive, which builds a
-- released copy, rewrites this placeholder to the commit's hash
-- (export-subst in .gitattributes); a checkout keeps it as written.
ns.dev = string.sub("$Format:%H$", 1, 1) == "$"
ns.SCHEMA = 1
ns.state = {
	inCombat = false,
	-- Set for a fight the run goes on in: the choice as that fight started.
	playsOn = false,
	reopenAfterCombat = false,
	-- Set when the saved data did not load as this version reads it (too
	-- large to load, damaged, or from a newer version); nothing clears it
	-- for the session, and the brag stays muted while it is set. Fresh
	-- data that replaces data too large or damaged holds the mute too, so
	-- the next session reads it muted.
	savedUnread = false,
}

local migrations = {
	-- [2] = function(db) end,
}

-- v with each number that is not finite as its text. C prints such a
-- number as a word ("inf", "-nan(ind)"), and a saved file that holds one
-- as a key or a call would fail to load whole.
local function writable(v)
	if type(v) == "number" and (v ~= v or v == math.huge or v == -math.huge) then
		return tostring(v)
	elseif type(v) ~= "table" then
		return v
	end
	local out = {}
	for k, e in pairs(v) do
		out[writable(k)] = writable(e)
	end
	return out
end

-- Adds what a load dropped to db[key], a list with an entry for each load
-- that dropped anything. Nothing reads it: it is there to be put back by
-- hand, until the player resets their progress.
local function setAside(db, key, dropped)
	if dropped == nil then
		return
	end
	local list = db[key]
	if type(list) ~= "table" then
		list = { list }
	end
	list[#list + 1] = writable(dropped)
	db[key] = list
end

function ns.initDB(saved)
	local db = saved
	-- Whether the saved data or its settings are replaced by fresh ones:
	-- too large to load, or damaged.
	local replaced = ns.state.savedUnread == true
	if type(db) ~= "table" then
		if db ~= nil then
			ns.state.savedUnread = true
			replaced = true
		end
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
		ns.state.savedUnread = true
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
		if db.settings ~= nil then
			ns.state.savedUnread = true
			replaced = true
		end
		db.settings = {}
	end
	-- The class last chosen; read against the content, which may lack it.
	if type(db.settings.class) ~= "string" then
		db.settings.class = nil
	end
	-- The hero's outfit chosen for each class, by key; UI/Outfit.lua reads
	-- each against the content and the unlocks.
	if type(db.settings.outfits) ~= "table" then
		db.settings.outfits = nil
	end
	-- The minimap button's angle, in whole degrees from 0 to 359; anything
	-- else puts the button back at its default.
	local angle = db.settings.minimapAngle
	if type(angle) ~= "number" or angle ~= math.floor(angle) or angle < 0 or angle >= 360 then
		db.settings.minimapAngle = nil
	end
	-- The brag: on at install; a value that is not a boolean, or fresh
	-- settings that replace saved ones, read as muted.
	if db.settings.bragMuted == nil then
		db.settings.bragMuted = false
	elseif type(db.settings.bragMuted) ~= "boolean" then
		db.settings.bragMuted = true
	end
	if replaced then
		db.settings.bragMuted = true
	end
	-- No saved channel reads as Guild. A saved channel this version does
	-- not know is no channel the player chose here: it mutes the brag,
	-- and the dropdown shows Guild.
	local channel = db.settings.bragChannel
	if channel ~= "GUILD" and channel ~= "PARTY" and channel ~= "SAY" then
		if channel ~= nil then
			db.settings.bragMuted = true
		end
		db.settings.bragChannel = "GUILD"
	end
	-- The spell-sound mute: off at install; a value that is not a boolean,
	-- or fresh settings that replace saved ones, read as muted.
	if db.settings.spellSoundMuted == nil then
		db.settings.spellSoundMuted = false
	elseif type(db.settings.spellSoundMuted) ~= "boolean" then
		db.settings.spellSoundMuted = true
	end
	if replaced then
		db.settings.spellSoundMuted = true
	end
	-- The version notice: on at install; a value that is not a boolean, or
	-- fresh settings that replace saved ones, read as off.
	if db.settings.versionNotice == nil then
		db.settings.versionNotice = true
	elseif type(db.settings.versionNotice) ~= "boolean" then
		db.settings.versionNotice = false
	end
	if replaced then
		db.settings.versionNotice = false
	end
	-- The friends' scores: off until the player turns them on; anything but
	-- a saved true, or fresh settings that replace saved ones, reads as off.
	db.settings.friendScores = db.settings.friendScores == true and not replaced
	-- The guild's scores: on at install, and for saved data from before the
	-- setting; a value that is not a boolean, or fresh settings that replace
	-- saved ones, read as off.
	if db.settings.guildScores == nil then
		db.settings.guildScores = true
	end
	db.settings.guildScores = db.settings.guildScores == true and not replaced
	-- What combat does: "hide" at install and for a damaged value. A saved
	-- combatFade of true, the checkbox this choice replaced, reads as "fade".
	if db.settings.combat == nil and db.settings.combatFade == true then
		db.settings.combat = "fade"
	elseif db.settings.combat ~= "fade" and db.settings.combat ~= "play" then
		db.settings.combat = "hide"
	end
	db.settings.combatFade = nil
	-- The newest version heard, and when; its text and age are read at the
	-- first loading screen.
	local seen = db.versionSeen
	if type(seen) ~= "table" or type(seen.version) ~= "string" or type(seen.at) ~= "number" then
		db.versionSeen = nil
	end
	if type(db.window) ~= "table" then
		db.window = nil
	end
	if type(db.run) ~= "string" then
		db.run = nil
	end
	-- The invincible run a development copy saved (UI/Main.lua): a released
	-- copy drops it, so it never goes on as a run that counts.
	if not ns.dev or type(db.invincibleRun) ~= "string" then
		db.invincibleRun = nil
	end
	if type(db.fault) ~= "table" then
		db.fault = nil
	end
	-- The Rush's own saved run, and the fastest Rush of each class, in
	-- whole seconds.
	if type(db.rush) ~= "string" then
		db.rush = nil
	end
	if type(db.rushFault) ~= "table" then
		db.rushFault = nil
	end
	local draft = db.rushDraft
	if type(draft) ~= "number" or not (draft >= 0 and draft < math.huge) then
		db.rushDraft = nil
	end
	db.rushActive = db.rushActive == true or nil
	if type(db.rushBest) == "table" then
		local kept = {}
		for class, n in pairs(db.rushBest) do
			if type(class) == "string" and type(n) == "number" and n >= 0 and n < math.huge and n == math.floor(n) then
				kept[class] = n
			end
		end
		db.rushBest = kept
	else
		db.rushBest = nil
	end
	local points = db.runPoints
	if type(points) ~= "table" or type(points.paid) ~= "number" or type(points.unlocked) ~= "number" then
		db.runPoints = nil
	end
	-- The best keystone of each class before a reset (UI/Brag.lua): class
	-- names to whole numbers from 1 up; anything else is dropped.
	if type(db.resetBest) == "table" then
		local kept = {}
		for class, n in pairs(db.resetBest) do
			if type(class) == "string" and type(n) == "number" and n >= 1 and n == math.floor(n) then
				kept[class] = n
			end
		end
		db.resetBest = kept
	else
		db.resetBest = nil
	end
	-- Progress between runs: repaired in place, what is malformed set
	-- aside, or all of it set aside and started over when its load fails.
	local Progress = ns.Sim and ns.Sim.Progress
	if Progress then
		local ok, profile, dropped = pcall(Progress.load, db.profile)
		if not ok then
			profile, dropped = Progress.load(nil), db.profile
		end
		db.profile = profile
		setAside(db, "profileBroken", dropped)
	end
	-- The leaderboard's records, the same way.
	local Records = ns.Sim and ns.Sim.Records
	if Records then
		local ok, records, dropped = pcall(Records.load, db.records)
		if not ok then
			records, dropped = Records.load(nil), db.records
		end
		db.records = records
		setAside(db, "recordsBroken", dropped)
	end
	if ns.Friends then
		db.friends = ns.Friends.load(db.friends)
	end
	if ns.Guild then
		db.guild = ns.Guild.load(db.guild)
	end
	-- The codex's states: what this version reads of them, the rest dropped.
	if ns.Codex then
		db.codex = ns.Codex.load(db.codex)
	end
	-- The achievement steps earned, and the Endless waves reached, the
	-- same way.
	if ns.Achievements then
		db.achievements = ns.Achievements.load(db.achievements)
		db.endlessWaves = ns.Achievements.loadWaves(db.endlessWaves)
	end
	return db
end

local function enterCombat()
	-- A loading screen in a fight comes here again: the fight keeps the
	-- choice it started with.
	if not ns.state.inCombat then
		ns.state.playsOn = ns.Fade.combatChoice() == "play"
	end
	ns.state.inCombat = true
	if ns.state.playsOn then
		ns.Fade.playCombat()
		return
	end
	ns.Driver.pause("combat")
	ns.Driver.pause("user")
	if ns.Window.isShown() and not ns.Window.stayForCombat() then
		ns.state.reopenAfterCombat = true
		ns.Window.hide()
	end
end

-- A flight's take-off opens the window, once a flight. No event names the
-- take-off: UnitOnTaxi turns true then, and Blizzard's own
-- PLAYER_CONTROL_LOST handler expects it true already, an order never
-- seen in game. So a watch reads it every FLIGHT_STEP seconds, at most
-- FLIGHT_READS times, from two starts: PLAYER_CONTROL_LOST, for a flight
-- no flight map started, and a flight map's TakeTaxiNode, for a client
-- that fires no PLAYER_CONTROL_LOST at take-off.
local FLIGHT_READS = 20
local FLIGHT_STEP = 0.25
-- on: the last read found the player on a flight. watch: the newest
-- watch; an older one stops at its next read.
local flight = { on = false, watch = 0 }

local function flightStarted()
	if ns.state.inCombat and not ns.state.playsOn then
		ns.state.reopenAfterCombat = true
	else
		ns.Window.show()
	end
end

local function readFlight(watch, left)
	if watch ~= flight.watch then
		return
	end
	if ns.Api.onTaxi() then
		if not flight.on then
			flight.on = true
			flightStarted()
		end
	else
		flight.on = false
		if left > 1 then
			ns.Api.delay(FLIGHT_STEP, function()
				readFlight(watch, left - 1)
			end)
		end
	end
end

local function watchFlight()
	flight.watch = flight.watch + 1
	readFlight(flight.watch, FLIGHT_READS)
end

local handlers = {}
ns.events = handlers

handlers.ADDON_LOADED = function(name)
	if name ~= addonName then
		return
	end
	-- A second event for the addon keeps the data the session runs on: reading
	-- the saved global again after another addon wrote nil to it would build
	-- fresh settings, with the brag unmuted. The global is put back so logout
	-- saves what the session holds.
	if type(ns.db) == "table" then
		ns.Api.setSaved("KeystoneKeepDB", ns.db)
		return
	end
	ns.db = ns.initDB(ns.Api.getSaved("KeystoneKeepDB"))
	ns.Api.setSaved("KeystoneKeepDB", ns.db)
	-- What the saved bests, codex and Endless waves already reach, earned
	-- without a word: a profile from before the achievements keeps what it
	-- had unlocked, and the first run's lines name only what that run
	-- earns.
	if ns.Achievements then
		ns.Achievements.update()
	end
	ns.version = ns.Api.addonMetadata("Version") or "unknown"
	ns.Api.selfCheck()
	if ns.VersionCheck then
		ns.VersionCheck.init()
	end
	if ns.Friends then
		ns.Friends.init()
	end
	if ns.Guild then
		ns.Guild.init()
	end
	if ns.Brag then
		ns.Brag.registerSettings()
	end
	ns.Api.registerSlash("KEYSTONEKEEP", { "/kk", "/keystonekeep" }, ns.onSlash)
	ns.Api.setGlobal("KeystoneKeep_OnAddonCompartmentClick", function()
		ns.Main.toggle()
	end)
	-- For Bindings.xml. The client lists the bindings once the player is in
	-- the world, so the entry's name is there in time.
	ns.Api.setGlobal("KeystoneKeep_Toggle", function()
		ns.Main.toggle()
	end)
	ns.Api.setGlobal("BINDING_NAME_KEYSTONEKEEP_TOGGLE", ns.L.BINDING_TOGGLE)
	ns.Api.hookTaxiTaken(watchFlight)
end

-- Saved data too large to load: the addon runs on fresh data this
-- session, the brag stays muted, the version notice and the friends' and
-- guild's scores off whatever that data says. The fresh data holds them all,
-- whether it was built before or after this event.
handlers.SAVED_VARIABLES_TOO_LARGE = function(name)
	if name == addonName then
		ns.state.savedUnread = true
		local s = type(ns.db) == "table" and ns.db.settings
		if type(s) == "table" then
			s.bragMuted = true
			s.spellSoundMuted = true
			s.versionNotice = false
			s.friendScores = false
			s.guildScores = false
		end
	end
end

-- A protected call of this addon's refused, during the brag's send: the
-- line did not leave. The event names the addon blocked, and another
-- addon's block says nothing of the line.
handlers.ADDON_ACTION_FORBIDDEN = function(name)
	if name == addonName and ns.Brag then
		ns.Brag.onRefused()
	end
end
handlers.ADDON_ACTION_BLOCKED = handlers.ADDON_ACTION_FORBIDDEN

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
	ns.state.playsOn = false
	ns.Driver.unpause("combat")
	ns.Fade.leaveCombat()
	if ns.state.reopenAfterCombat then
		ns.state.reopenAfterCombat = false
		ns.Window.show()
	end
end

handlers.PLAYER_CONTROL_LOST = watchFlight

-- Fear and mind control also end on PLAYER_CONTROL_GAINED: only a read
-- off the flight is a landing. It lets the next flight open the window
-- when that flight's first read already finds the player on it.
handlers.PLAYER_CONTROL_GAINED = function()
	if not ns.Api.onTaxi() then
		flight.on = false
	end
end

-- Stops a run that plays on its pause menu, as the Pause button does.
local function pauseRun()
	if ns.Main.runInProgress() and not ns.Driver.pauses.user then
		ns.Driver.pause("user")
	end
end

handlers.LOADING_SCREEN_ENABLED = pauseRun
handlers.PARTY_INVITE_REQUEST = pauseRun
handlers.PLAYER_DEAD = pauseRun
-- Its payload can be secret on Forever: it is never read.
handlers.READY_CHECK = pauseRun

-- Only going AFK pauses. The event also fires for other flags and other
-- players, and a click on Resume may leave the player AFK: pausing on
-- each read would stop the run again. An unknown answer changes nothing.
local afk = false
handlers.PLAYER_FLAGS_CHANGED = function()
	local now = ns.Api.isAfk()
	if now == nil then
		return
	end
	if now and not afk then
		pauseRun()
	end
	afk = now
end

-- PLAYER_REGEN_DISABLED does not fire after a /reload or reconnect in combat.
handlers.PLAYER_ENTERING_WORLD = function()
	if ns.Api.inCombat() then
		enterCombat()
	end
	if ns.VersionCheck then
		ns.VersionCheck.onEnteringWorld()
	end
	if ns.Guild then
		ns.Guild.onEnteringWorld()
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
	elseif cmd == "grant" and ns.dev and smallInt(arg) then
		ns.Main.grant(smallInt(arg))
	elseif cmd == "unlock" and ns.dev and smallInt(arg) then
		ns.Main.unlock(smallInt(arg))
	elseif cmd == "invincible" and ns.dev then
		ns.Main.invincible()
	elseif cmd == "class" then
		ns.Main.chooseClass(arg)
	elseif cmd == "settings" and ns.Brag then
		ns.Brag.openSettings()
	elseif cmd == "mute" and ns.Brag then
		ns.Brag.setMuted(true, true)
	elseif cmd == "unmute" and ns.Brag then
		ns.Brag.setMuted(false, true)
	else
		ns.Api.print(ns.L.SLASH_USAGE .. (ns.dev and " " .. ns.L.SLASH_USAGE_DEV or ""))
	end
end
