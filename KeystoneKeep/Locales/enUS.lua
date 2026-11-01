local addonName, ns = ...

-- Every player-facing string. A missing key shows as the key itself.

local L = setmetatable({}, {
	__index = function(_, key)
		return key
	end,
})
ns.L = L

L.TITLE = "Keystone Keep"
L.PAUSE = "Pause"
L.PAUSED = "Paused"
L.RESUME = "Resume"
L.RESTART = "Restart"
L.MAIN_MENU = "Main menu"
L.NEW_RUN = "New run"
L.BACK = "Back"
L.VICTORY = "Victory"
L.DEFEAT = "Defeat"
L.FAULTED = "Run stopped"
L.NO_RUN = "No run in progress."
L.PAUSED_HINT = "The run waits for you."
L.COMBAT_HINT = "Resume after combat."
L.FAULT_HINT = "An error stopped the run. It was kept at its last good state."
L.UNRANKED = "unranked"

L.STATUS_FMT = "Tick %.0f   %s"
L.STATUS_running = "Running"
L.STATUS_paused = "Paused"
L.STATUS_lost = "Defeat"
L.STATUS_won = "Victory"
L.STATUS_faulted = "Stopped"
L.TOWER_HP_FMT = "%.0f / %.0f"

L.SLASH_USAGE = "/kk toggles the window, /kk new starts a new run, /kk reset restores the window's size and position, /kk perf prints the addon's frame cost."
L.IN_COMBAT = "The window opens when combat ends."
L.NO_SIM = "The simulation did not load; no run can start."
L.RUN_START_FAILED = "The run could not start: %s"
L.RESTORE_FAILED = "The saved run could not be restored (%s). It stays saved unchanged."
L.FAULT_REPORT = "Error at tick %.0f: %s"
L.DB_NEWER = "Saved data comes from a newer version of the addon."
L.UNKNOWN_CLIENT = "Unrecognised client (interface %s): running on feature detection only."
L.MISSING_API = "%s is missing on this client; %s is disabled."
L.MISSING_EVENT = "The event %s is unknown on this client."
L.PERF_FMT = "Lua per frame: last %.2f ms. Profiler: recent average %s ms, peak %s ms, frames over 5 ms %s."
L.NOT_AVAILABLE = "n/a"
