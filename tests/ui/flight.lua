-- Starting a flight opens the window (asked for on 2026-12-22: starting a
-- flight path shows the game), on the mock client: whatever order the
-- client reads the take-off in, once a flight, on the pause menu of a
-- run in progress (design.md section 3), never for a fear or a refused
-- flight, and after combat when the flight starts in it. The first flight
-- after login draws the saved run's pause menu (asked for on 2026-12-22:
-- that window opened with a dark board and no menu until it was moved),
-- on a client that lays regions out as the game does.

local T = ...
local test, eq, check, deepCopy = T.test, T.eq, T.check, T.deepCopy

local STEP = 0.05

-- The pause menu's and the setup panel's buttons shown, in this order.
local function menuLabels(c, ns)
  local L, out = ns.L, {}
  for _, key in ipairs({ "RESUME", "RESTART", "MAIN_MENU", "ABANDON", "START_RUN" }) do
    for _ = 1, #c.buttons(L[key]) do out[#out + 1] = key end
  end
  return table.concat(out, " ")
end

-- The ways a take-off reaches the addon. Blizzard's own
-- PLAYER_CONTROL_LOST handler expects the player on the flight already
-- when it fires; the others cover a client that reads the flight later,
-- or that fires no event, and a flight no flight map started.
local TAKE_OFFS = {
  { name = "on the flight when control is lost", act = function(c)
      c.takeTaxi(3)
      c.advance(0.4, STEP)
      c.onTaxi = true
      c.fire("PLAYER_CONTROL_LOST")
    end },
  { name = "on the flight a moment after control is lost", act = function(c)
      c.fire("PLAYER_CONTROL_LOST")
      c.advance(0.6, STEP)
      c.onTaxi = true
      c.advance(0.3, STEP)
    end },
  { name = "a destination picked, no event", act = function(c)
      c.takeTaxi(3)
      c.advance(1.5, STEP)
      c.onTaxi = true
      c.advance(0.3, STEP)
    end },
  { name = "a flight no flight map started", act = function(c)
      c.onTaxi = true
      c.fire("PLAYER_CONTROL_LOST")
    end },
}

test("flight: a take-off opens the window on the setup panel, whatever order the client reads it in", function()
  for _, take in ipairs(TAKE_OFFS) do
    local c = T.client()
    local ns = c.start()
    check(not ns.Window.isShown(), take.name .. ": hidden at login")
    take.act(c)
    check(ns.Window.isShown(), take.name .. ": the window opens")
    eq(ns.Panels.current(), "setup", take.name .. ": on the setup panel, no run in progress")
    eq(menuLabels(c, ns), "START_RUN", take.name .. ": Start run offered")
  end
end, nil, 1.0)

test("flight: a run in progress opens paused on its pause menu, and one click resumes", function()
  local c = T.client()
  local ns = c.start()
  local L, Driver = ns.L, ns.Driver
  c.seedRandom(5)
  c.slash("/kk new")
  c.click(ns.Panels.frames.draft.offers[1])
  for _ = 1, 20 do c.frame(STEP) end
  c.slash("/kk")
  check(not ns.Window.isShown() and Driver.isPaused(), "the window closed pauses the run")
  local world = Driver.getWorld()
  local tick = world.tick
  c.takeTaxi(3)
  c.onTaxi = true
  c.fire("PLAYER_CONTROL_LOST")
  check(ns.Window.isShown(), "the window opens")
  eq(menuLabels(c, ns), "RESUME RESTART MAIN_MENU ABANDON", "on the pause menu")
  for _ = 1, 20 do c.frame(STEP) end
  eq(world.tick, tick, "the run stays paused")
  check(Driver.getWorld() == world, "the same run")
  c.click(c.button(L.RESUME))
  for _ = 1, 20 do c.frame(STEP) end
  check(world.tick > tick, "Resume plays it on")
end, nil, 0.6)

test("flight: the first flight after login draws the saved run's pause menu, and one click resumes", function()
  local first = T.client()
  local fns = first.start()
  first.seedRandom(5)
  first.slash("/kk new")
  first.click(fns.Panels.frames.draft.offers[1])
  for _ = 1, 20 do first.frame(STEP) end
  first.fire("PLAYER_LOGOUT")
  local saved = deepCopy(first.env.KeystoneKeepDB)
  check(type(saved.run) == "string", "the run saved at logout")

  local c = T.client({ saved = saved, lazyRects = true })
  local ns = c.start()
  local L, Driver = ns.L, ns.Driver
  c.advance(1, STEP)
  check(not ns.Window.isShown(), "hidden at login")
  c.takeTaxi(3)
  c.advance(0.4, STEP)
  c.onTaxi = true
  c.fire("PLAYER_CONTROL_LOST")
  check(ns.Window.isShown(), "the flight opens the window")
  c.frame(STEP)
  eq(menuLabels(c, ns), "RESUME RESTART MAIN_MENU ABANDON", "on the saved run's pause menu")
  eq(T.overlayProblem(c, ns), nil, "the pause menu drawn")
  local world = Driver.getWorld()
  local tick = world.tick
  c.click(c.button(L.RESUME))
  for _ = 1, 20 do c.frame(STEP) end
  check(world.tick > tick, "Resume plays it on")
end, nil, 0.6)

test("flight: the window opens once a flight, and again on the next one", function()
  local c = T.client()
  local ns = c.start()
  -- The flight map's watch finds the flight before the event arrives.
  c.takeTaxi(3)
  c.onTaxi = true
  c.advance(0.3, 0.1)
  check(ns.Window.isShown(), "the first flight opens it")
  c.slash("/kk")
  c.fire("PLAYER_CONTROL_LOST")
  c.advance(8, 0.1)
  check(not ns.Window.isShown(), "closed during the flight, it stays closed")
  -- Landing, then a flight a quest giver starts: no flight map call.
  c.onTaxi = false
  c.fire("PLAYER_CONTROL_GAINED")
  c.advance(2, 0.1)
  check(not ns.Window.isShown(), "landing opens nothing")
  c.onTaxi = true
  c.fire("PLAYER_CONTROL_LOST")
  check(ns.Window.isShown(), "the next flight opens it again")
  c.slash("/kk")
  c.onTaxi = false
  c.fire("PLAYER_CONTROL_GAINED")
  -- A third flight from a flight map.
  c.takeTaxi(7)
  c.advance(0.5, 0.1)
  c.onTaxi = true
  c.advance(0.3, 0.1)
  check(ns.Window.isShown(), "and the one after")
end, nil, 0.5)

test("flight: a fear or a refused flight opens nothing", function()
  local c = T.client()
  local ns = c.start()
  -- A fear: control lost and given back, never on a flight.
  c.fire("PLAYER_CONTROL_LOST")
  c.advance(8, 0.1)
  c.fire("PLAYER_CONTROL_GAINED")
  check(not ns.Window.isShown(), "a fear")
  -- A destination the server refuses: no take-off follows.
  c.takeTaxi(3)
  c.advance(8, 0.1)
  check(not ns.Window.isShown(), "a refused flight")
  eq(#c.taxiTaken, 1, "the flight map's call still reached the client")
end, nil, 0.5)

test("flight: a take-off in combat opens the window once combat ends", function()
  local c = T.client()
  local ns = c.start()
  c.inCombat = true
  c.fire("PLAYER_REGEN_DISABLED")
  c.takeTaxi(3)
  c.onTaxi = true
  c.fire("PLAYER_CONTROL_LOST")
  check(not ns.Window.isShown(), "no window in combat")
  c.inCombat = false
  c.fire("PLAYER_REGEN_ENABLED")
  check(ns.Window.isShown(), "it opens when combat ends")
end, nil, 0.5)
