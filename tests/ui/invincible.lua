-- /kk invincible, a test command of development copies: the tower takes no
-- damage for a run, whose win posts the brag. Asked for by the owner on
-- 2026-12-30, to be invincible and so test the brag in chat. Its run must
-- leave no false best and no record a friend could be sent, so it keeps
-- nothing. tests/ui/brag.lua owns what its win posts, tests/ui/release.lua
-- that a released copy has none of it.

local T = ...
local test, eq, check, fp = T.test, T.eq, T.check, T.fp

local STEP = 0.05

local function session(saved)
  local c = T.client({ settings = true, saved = saved })
  c.env.GetBuildInfo = function() return "1.60.1", "71542", "Dec 17 2026", 16001 end
  c.env.issecretvalue = function() return false end
  c.inGuild = true
  c.seedRandom(5)
  local ns = c.start()
  c.takePrinted()
  return c, ns
end

local function play(c, frames)
  for _ = 1, frames do c.frame(STEP) end
end

-- Types line, takes the first draft's first card and plays some seconds.
local function begin(c, ns, line)
  c.slash(line)
  T.showDraft(c, ns)
  c.click(ns.Panels.frames.draft.offers[1])
  play(c, 200)
  return ns.Driver.getWorld()
end

-- Whether a hit of 100 takes health from world's tower.
local function struck(ns, world)
  local hp, t = world.ent.hp, world.towerSlot
  local before = hp[t]
  ns.Sim.Effect.damage(world, t, t, 100, 0)
  return hp[t] < before and "hurt" or "unhurt"
end

-- Whether a text that holds words is on screen.
local function shows(c, words)
  for _, r in ipairs(c.regions) do
    if r.kind == "FontString" and r.text and r.text:find(words, 1, true) and r:IsVisible() then return true end
  end
  return false
end

test("invincible: a run the tower loses is won when it is invincible, with all its health", function()
  eq(T.legacyRun("loss").status, "lost", "the legacy run that loses")
  local run = T.LEGACY_RUNS.loss
  local w = T.Balance.play(T.Sim, T.LEGACY, run.picker, run.keystone, run.seed, nil,
    { place = true, spend = true, start = T.Sim.makeInvincible }).world
  eq(w.status, "won", "the same run, invincible")
  eq(w.ent.hp[w.towerSlot], w.ent.maxHp[w.towerSlot], "the tower's health at the end")
end, nil, 2)

test("invincible: its win and the Endless after it keep no points, best, record, achievement or codex entry, and the end screen says so", function()
  local KEPT = { "profile", "records", "achievements", "endlessWaves", "codex" }
  -- What a win of the run line starts changes of them, at +5, the first
  -- keystone whose win earns an achievement.
  local function changed(line)
    local c, ns = session()
    ns.Sim.Progress.unlock(ns.db.profile, ns.Main.class(), 5)
    ns.Main.setLevel(5)
    local before = {}
    for _, key in ipairs(KEPT) do before[key] = fp(ns.db[key]) end
    begin(c, ns, line)
    T.winNow(c, ns)
    local said = shows(c, "nothing of it is saved")
    c.click(c.button(ns.L.ENDLESS))
    local world = ns.Driver.getWorld()
    eq(world.status .. " " .. tostring(world.endless), "running true", line .. ": on into Endless")
    c.click(ns.Panels.frames.draft.offers[1])
    play(c, 40)
    world.status = "lost"
    play(c, 2)
    c.fire("PLAYER_LOGOUT")
    local out = {}
    for _, key in ipairs(KEPT) do
      if fp(c.env.KeystoneKeepDB[key]) ~= before[key] then out[#out + 1] = key end
    end
    return table.concat(out, " "), said
  end
  local real, realSaid = changed("/kk new")
  eq(real, "profile records achievements endlessWaves codex", "a real run's win, for contrast")
  eq(realSaid, false, "whose end screen says nothing of the kind")
  local got, said = changed("/kk invincible")
  eq(got, "", "an invincible run's")
  eq(said, true, "its end screen says that nothing is saved")
end, nil, 2)

test("invincible: the run comes back from a reload still invincible, under a key no counting run is read from; Restart plays a real one", function()
  local c, ns = session()
  begin(c, ns, "/kk invincible")
  c.fire("PLAYER_LOGOUT")
  local saved = c.env.KeystoneKeepDB
  eq(type(saved.run) .. " " .. type(saved.invincibleRun), "nil string", "where the run is saved")
  c, ns = session(saved)
  c.slash("/kk")
  local world = ns.Driver.getWorld()
  eq(world and world.status, "running", "the run is back")
  eq(struck(ns, world), "unhurt", "after a hit")
  check(shows(c, "Paused   invincible"), "the status line says that it is invincible")
  c.click(c.button(ns.L.RESTART))
  -- The confirmation's own Restart.
  c.click(c.button(ns.L.RESTART))
  world = ns.Driver.getWorld()
  eq(struck(ns, world), "hurt", "a restarted run, after a hit")
  c.fire("PLAYER_LOGOUT")
  saved = c.env.KeystoneKeepDB
  eq(type(saved.run) .. " " .. type(saved.invincibleRun), "string nil", "where that one is saved")
end, nil, 1)

test("invincible: it takes over the ranked run in progress, which a Rush leaves as it was; a Rush takes no such command", function()
  local c, ns = session()
  local world = begin(c, ns, "/kk new")
  eq(struck(ns, world), "hurt", "a real run, after a hit")
  c.slash("/kk invincible")
  check(ns.Driver.getWorld() == world, "the same run goes on")
  eq(struck(ns, world), "unhurt", "now, after a hit")
  local class = ns.Main.class()
  ns.Main.startRush(class, ns.Content.rush.ultimates(ns.Main.rushSpec(class))[1])
  check(ns.Main.isRush(), "a Rush on screen")
  c.takePrinted()
  c.slash("/kk invincible")
  eq(table.concat(c.takePrinted(), " | "),
    "|cff66bbffKeystone Keep|r: Test command: /kk invincible is for a ranked run, and this one is a Rush.", "said in a Rush")
  eq(struck(ns, ns.Driver.getWorld()), "hurt", "the Rush's tower, after a hit")
  ns.Main.leaveRush()
  check(not ns.Main.isRush(), "the ranked run is back")
  eq(struck(ns, ns.Driver.getWorld()), "unhurt", "still invincible")
end, nil, 1)
