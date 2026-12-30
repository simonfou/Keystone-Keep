-- A run stopped by an error, through a /reload (README, Releasing, and
-- design.md section 10): it stays stopped at its last good state until the
-- addon's version changes; the new version plays it on from there, but the
-- run no longer ranks: no leaderboard record and no chat post.

local T = ...
local test, eq, check, fp, deepCopy = T.test, T.eq, T.check, T.fp, T.deepCopy

local STEP = 0.05

-- A Forever client in a guild, on version of the addon, logged in on
-- saved with the window open.
local function session(version, saved)
  local c = T.client({ settings = true, saved = saved })
  c.env.GetBuildInfo = function() return "1.60.1", "71542", "Dec 17 2026", 16001 end
  c.env.issecretvalue = function() return false end
  c.inGuild, c.tocVersion = true, version
  c.seedRandom(5)
  local ns = c.start()
  c.slash("/kk")
  return c, ns
end

local function reload(c, version)
  c.fire("PLAYER_LOGOUT")
  return session(version, deepCopy(c.env.KeystoneKeepDB))
end

local function click(c, ns, key) c.click(c.button(ns.L[key])) end

local function play(c, frames)
  for _ = 1, frames do c.frame(STEP) end
end

-- The menu's title, and its buttons joined.
local function menu(c, ns)
  local _, m = ns.Window.overlayFrames()
  local title, labels = nil, {}
  for _, r in ipairs(c.regions) do
    if r.kind == "FontString" and r.parent == m and r:IsVisible() and r.font == "GameFontNormalLarge" then title = r:GetText() end
  end
  for i, b in ipairs(T.enabledButtons(c, m)) do labels[i] = b.text end
  return tostring(title) .. ": " .. table.concat(labels, " | ")
end

-- A run on version 0.1.0 whose step raises some ticks after a pause and a
-- Resume, which keep its last good state. The client, its addon and the
-- ticks of that state and of the error.
local function stopped()
  local c, ns = session("0.1.0")
  c.click(ns.Panels.frames.setup.start)
  c.click(ns.Panels.frames.draft.offers[1])
  play(c, 100)
  click(c, ns, "PAUSE")
  local good = ns.Driver.getWorld().tick
  click(c, ns, "RESUME")
  play(c, 20)
  local at = ns.Driver.getWorld().tick
  check(good > 0 and at > good, "the run played on after its last good state")
  c.takePrinted()
  ns.Sim.step = function() error("KK-BROKEN step", 0) end
  play(c, 5)
  return c, ns, good, at
end

test("error stop: a run whose step raises stops on its own screen, and a /reload brings it back stopped at its last good state", function()
  local c, ns, good, at = stopped()
  local STOPPED = "Run stopped: Restart | Main menu"
  eq(menu(c, ns), STOPPED, "the screen")
  eq(table.concat(c.takePrinted(), " | "), ("|cff66bbffKeystone Keep|r: Error at tick %d: KK-BROKEN step"):format(at),
    "the error told once")
  for _, when in ipairs({ "the reload", "a second reload" }) do
    c, ns = reload(c, "0.1.0")
    eq(menu(c, ns), STOPPED, when .. ": the screen")
    play(c, 5)
    eq(ns.Driver.getWorld().tick, good, when .. ": at the last good state, and still")
  end
  click(c, ns, "RESTART")
  c, ns = reload(c, "0.1.0")
  eq(menu(c, ns), "Paused: Resume | Restart | Main menu | Rush | Abandon run", "a run restarted from it comes back playable")
end)

test("error stop: a new version plays the stopped run on from its last good state, and its win neither ranks nor posts", function()
  local c, ns, good, at = stopped()
  c, ns = reload(c, "0.1.1")
  eq(ns.Driver.getWorld().tick, good, "back at the last good state")
  click(c, ns, "RESUME")
  play(c, 30)
  check(ns.Driver.getWorld().tick > at, "past the tick that raised")
  c, ns = reload(c, "0.1.1")
  click(c, ns, "RESUME")
  T.winNow(c, ns)
  eq(ns.Main.best(ns.Main.class()), 1, "the win counts for its class")
  eq(fp(ns.db.records), fp(ns.Sim.Records.load(nil)), "no record")
  for _, m in ipairs(c.sent) do eq(m.api, "C_ChatInfo.SendAddonMessage", "no chat post: " .. m.text) end
end)
