-- What stops a run in progress besides combat, the hidden window and the
-- game menu (design.md section 3: "the run pauses on landing, [...] on a
-- loading screen, a group invite, a ready check, AFK and death", and "a
-- paused run never resumes on its own"), on the mock client.

local T = ...
local test, eq, check, deepCopy = T.test, T.eq, T.check, T.deepCopy

local STEP = 0.05

-- The client logged in with a run that plays, its starter picked.
local function playing(prepare)
  local c = T.client()
  if prepare then prepare(c) end
  local ns = c.start()
  c.seedRandom(5)
  c.slash("/kk new")
  c.click(ns.Panels.frames.draft.offers[1])
  return c, ns, ns.Driver.getWorld()
end

-- The run plays, and still does half a second later: a pause that comes
-- late, at the next read of the flight, is one too.
local function goesOn(c, world, name)
  c.advance(0.5, STEP)
  local tick = world.tick
  c.advance(0.1, STEP)
  check(world.tick > tick, name)
end

-- The run waits on its pause menu: no tick over a second, Resume shown.
local function waits(c, ns, world, name)
  local tick = world.tick
  c.advance(1, STEP)
  eq(world.tick - tick, 0, name .. ": ticks played while the run should wait")
  eq(#c.buttons(ns.L.RESUME), 1, name .. ": Resume on the pause menu")
  eq(T.overlayProblem(c, ns), nil, name .. ": the pause menu drawn")
end

-- What each interruption fires, and what follows when it is over.
local INTERRUPTIONS = {
  { name = "a loading screen", start = function(c) c.fire("LOADING_SCREEN_ENABLED") end,
    over = function(c) c.fire("PLAYER_ENTERING_WORLD") end },
  { name = "a group invite", start = function(c)
      c.fire("PARTY_INVITE_REQUEST", "Other Member", false, false, true, true, false, "Player-1-00000001", false)
    end },
  { name = "a ready check", start = function(c) c.fire("READY_CHECK", "Other Member", 30) end },
  { name = "going AFK", start = function(c)
      c.afk = true
      c.fire("PLAYER_FLAGS_CHANGED", "player")
    end, over = function(c)
      c.afk = false
      c.fire("PLAYER_FLAGS_CHANGED", "player")
    end },
  { name = "death", start = function(c) c.fire("PLAYER_DEAD") end },
}

test("pauses: a loading screen, a group invite, a ready check, AFK and death each stop the run on its pause menu until Resume", function()
  local c, ns, world = playing()
  for _, it in ipairs(INTERRUPTIONS) do
    goesOn(c, world, "before " .. it.name)
    it.start(c)
    waits(c, ns, world, it.name)
    if it.over then
      it.over(c)
      waits(c, ns, world, it.name .. ", once over")
    end
    c.click(c.button(ns.L.RESUME))
    goesOn(c, world, "Resume after " .. it.name)
  end
end, nil, 0.6)

-- The ways a landing can reach the addon. Whether the client already
-- reads the player off the flight when it gives control back was never
-- seen in game.
local LANDINGS = {
  { name = "off the flight when control comes back", act = function(c)
      c.onTaxi = false
      c.fire("PLAYER_CONTROL_GAINED")
    end },
  { name = "off the flight a moment after control comes back", act = function(c)
      c.fire("PLAYER_CONTROL_GAINED")
      c.advance(0.6, STEP)
      c.onTaxi = false
    end },
  { name = "no event", act = function(c) c.onTaxi = false end },
}

-- The time the run may still play after a landing: one read of the flight.
local READ = 0.25

test("pauses: a landing stops the run on its pause menu, whatever order the client reads it in, and after a /reload on the flight", function()
  local c, ns, world = playing()
  for _, landing in ipairs(LANDINGS) do
    c.onTaxi = true
    c.fire("PLAYER_CONTROL_LOST")
    goesOn(c, world, landing.name .. ": the run plays on the flight")
    landing.act(c)
    c.advance(READ, STEP)
    waits(c, ns, world, landing.name)
    c.click(c.button(ns.L.RESUME))
    goesOn(c, world, landing.name .. ": Resume plays it on, on the ground")
  end

  c.onTaxi = true
  c.fire("PLAYER_LOGOUT")
  local c2 = T.client({ saved = deepCopy(c.env.KeystoneKeepDB) })
  c2.onTaxi = true
  local ns2 = c2.start()
  c2.slash("/kk")
  c2.click(c2.button(ns2.L.RESUME))
  local world2 = ns2.Driver.getWorld()
  goesOn(c2, world2, "resumed after a /reload on the flight")
  c2.onTaxi = false
  c2.advance(READ, STEP)
  waits(c2, ns2, world2, "landing after the /reload")
end, nil, 0.9)

test("pauses: a fear, a landing while the run waits, and staying AFK after Resume stop nothing", function()
  local c, ns, world = playing()
  local resume = ns.L.RESUME
  goesOn(c, world, "at first")
  c.fire("PLAYER_CONTROL_LOST")
  goesOn(c, world, "feared")
  c.fire("PLAYER_CONTROL_GAINED")
  goesOn(c, world, "a fear over")

  c.onTaxi = true
  goesOn(c, world, "on a flight")
  c.click(c.button(ns.L.PAUSE))
  c.frame(STEP)
  c.onTaxi = false
  c.frame(STEP)
  c.click(c.button(resume))
  goesOn(c, world, "resumed on the ground")

  -- The click on Resume leaves the player AFK; then a flag of another
  -- player changes.
  c.afk = true
  c.fire("PLAYER_FLAGS_CHANGED", "player")
  c.click(c.button(resume))
  c.fire("PLAYER_FLAGS_CHANGED", "party1")
  goesOn(c, world, "still AFK after Resume")
  -- Back, then AFK again: that stops it.
  c.afk = false
  c.fire("PLAYER_FLAGS_CHANGED", "player")
  c.afk = true
  c.fire("PLAYER_FLAGS_CHANGED", "player")
  waits(c, ns, world, "AFK a second time")
end, nil, 0.6)

test("pauses: an AFK answer the client keeps secret leaves the run as it is, without an error", function()
  local secret = false
  local c, _, world = playing(function(c)
    c.env.issecretvalue = function(v) return secret and type(v) == "boolean" end
  end)
  c.recordErrors()
  secret, c.afk = true, true
  c.fire("PLAYER_FLAGS_CHANGED", "player")
  goesOn(c, world, "AFK kept secret")
  eq(#c.errors, 0, "errors handed")
end, nil, 0.3)
