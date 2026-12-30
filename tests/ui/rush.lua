-- The Rush (design.md section 5), an unranked short run beside the ranked
-- one, on the mock client. Asked for on 2026-12-29: a Rush button on the
-- setup screen and on a ranked run's pause menu; ten waves 15 s apart,
-- rare cards from the fourth draft, the placeable and one of the three
-- ultimates; no points, unlocks, chat line or Leaderboard; the end screen
-- shows the time and the class's fastest; the codex counts it; a paused
-- ranked run is never dropped.

local T = ...
local test, eq, check, fp, deepCopy = T.test, T.eq, T.check, T.fp, T.deepCopy

local STEP = 0.05

local function session(saved)
  local c = T.client({ settings = true, saved = saved })
  c.env.GetBuildInfo = function() return "1.60.1", "71542", "Dec 17 2026", 16001 end
  c.env.issecretvalue = function() return false end
  c.inGuild = true
  c.seedRandom(5)
  return c, c.start()
end

local function reload(c)
  c.fire("PLAYER_LOGOUT")
  return session(deepCopy(c.env.KeystoneKeepDB))
end

local function press(c, ns, key) c.click(c.button(ns.L[key])) end

local function play(c, frames)
  for _ = 1, frames do c.frame(STEP) end
end

local function takeOff(c)
  c.takeTaxi(3)
  c.onTaxi = true
  c.fire("PLAYER_CONTROL_LOST")
end

-- The Rush picker's ultimate buttons, in the class tree's order.
local function ultimateButtons(c, ns)
  local out = {}
  for _, id in ipairs(ns.Content.rush.ultimates(ns.Main.rushSpec(ns.Main.class()))) do
    out[#out + 1] = c.button(ns.L["NODE_" .. ns.Main.class() .. "_" .. id])
  end
  return out
end

-- From the setup panel or the ranked pause menu into a new Rush.
local function startRush(c, ns)
  press(c, ns, "RUSH")
  c.click(ultimateButtons(c, ns)[1])
  check(ns.Main.isRush(), "a Rush is on screen")
  return ns.Driver.getWorld()
end

local function pick(c, ns)
  T.showDraft(c, ns)
  c.click(ns.Panels.frames.draft.offers[1])
end

-- A ranked run some seconds in, on its pause menu.
local function rankedPaused(c, ns)
  c.click(ns.Panels.frames.setup.start)
  pick(c, ns)
  play(c, 120)
  press(c, ns, "PAUSE")
  return ns.Driver.getWorld()
end

-- Loses the run on screen at its next tick.
local function loseNow(c, ns)
  local step = ns.Sim.step
  ns.Sim.step = function(w)
    step(w)
    w.status = "lost"
  end
  play(c, 2)
  ns.Sim.step = step
end

-- Every text drawn on the menu.
local function menuText(c, ns)
  local _, m = ns.Window.overlayFrames()
  local out = {}
  for _, r in ipairs(c.regions) do
    if r.kind == "FontString" and r.parent == m and r:IsVisible() then out[#out + 1] = r:GetText() end
  end
  return table.concat(out, "\n")
end

local function buttons(c, ns)
  local _, m = ns.Window.overlayFrames()
  local out = {}
  for i, b in ipairs(T.enabledButtons(c, m)) do out[i] = b.text end
  return table.concat(out, " | ")
end

test("rush: from take-off to the end screen, ten waves 15 s apart, rare cards at the fourth draft", function()
  local c, ns = session()
  takeOff(c)
  eq(ns.Panels.current(), "setup", "the take-off opens the setup panel")
  local world = startRush(c, ns)
  eq(world.spec.waveN, 10, "ten waves")
  for i = 1, 10 do eq(world.spec.waveAt[i], (i - 1) * 300, "wave " .. i .. " is due 15 s after the one before") end
  -- How hard a Rush is belongs to tools/rush.lua: the tower is kept alive,
  -- so the Rush ends by clearing its last wave.
  local rare
  for _ = 1, 20000 do
    if world.status ~= "running" then break end
    world.ent.hp[world.towerSlot] = world.ent.maxHp[world.towerSlot]
    if world.draft.open == 1 then
      T.showDraft(c, ns)
      if world.draft.n == 4 then rare = world.spec.cards[world.draft.card[1]].rarity end
      c.click(ns.Panels.frames.draft.offers[1])
    end
    c.frame(STEP)
  end
  check(rare and rare >= ns.Sim.Defs.RARE, "the fourth draft's first card is Rare or better")
  eq(world.status, "won", "the Rush ends by itself")
  eq(world.wave, 10, "on its tenth wave")
  play(c, 40)
  check(menuText(c, ns):find("Time: %d:%d%d"), "the time taken")
  check(menuText(c, ns):find("New fastest " .. ns.L["CLASS_" .. ns.Main.class()] .. " Rush", 1, true), "the fastest")
  eq(buttons(c, ns), "Rush again | Main menu", "the end screen's buttons")
  press(c, ns, "RUSH_AGAIN")
  check(ns.Main.isRush() and ns.Driver.getWorld() ~= world and ns.Driver.getWorld().tick == 0, "Rush again starts another")
end, nil, 20)

test("rush: the time counts the card picks and not the pauses, and the class's fastest is kept", function()
  local c, ns = session()
  c.slash("/kk")
  local function run(picking, paused)
    startRush(c, ns)
    T.showDraft(c, ns)
    c.advance(picking, 0.1)
    c.click(ns.Panels.frames.draft.offers[1])
    play(c, 2)
    press(c, ns, "PAUSE")
    c.advance(paused, 0.1)
    press(c, ns, "RESUME")
    T.winNow(c, ns)
    return menuText(c, ns)
  end
  local class = ns.L["CLASS_" .. ns.Main.class()]
  local first = run(100, 0)
  check(first:find("Time: 1:40", 1, true), "100 s of picking: " .. first)
  check(first:find("New fastest " .. class .. " Rush", 1, true), "the first win is the fastest")
  press(c, ns, "MAIN_MENU")
  local second = run(130, 60)
  check(second:find("Time: 2:10", 1, true), "a minute's pause is not counted: " .. second)
  check(second:find("Fastest " .. class .. " Rush: 1:40", 1, true), "a slower win shows the fastest")
  c, ns = reload(c)
  eq(ns.Main.rushBest(ns.Main.class()), 100, "the fastest is kept through a reload")
end)

test("rush: a paused ranked run stays as it was through a Rush, a reload and the Rush's end", function()
  local c, ns = session()
  c.slash("/kk")
  local world = rankedPaused(c, ns)
  local hash, snap, profile = ns.Sim.hash(world), ns.Sim.snapshot(world), fp(ns.db.profile)

  startRush(c, ns)
  pick(c, ns)
  play(c, 100)
  eq(ns.db.run, snap, "during the Rush the ranked run is saved as it was")

  c, ns = reload(c)
  check(ns.Main.isRush(), "the reload comes back to the Rush")
  check(ns.Driver.isPaused(), "paused")
  eq(ns.db.run, snap, "the ranked run is still saved")
  c.slash("/kk")
  press(c, ns, "MAIN_MENU")
  check(not ns.Main.isRush(), "Main menu leaves the Rush for the ranked run")
  eq(ns.Sim.hash(ns.Driver.getWorld()), hash, "the ranked run as it was")
  eq(ns.Sim.snapshot(ns.Driver.getWorld()), snap, "its inputs too")

  press(c, ns, "RUSH_RESUME")
  press(c, ns, "RESUME")
  T.winNow(c, ns)
  press(c, ns, "MAIN_MENU")
  eq(ns.Sim.snapshot(ns.Driver.getWorld()), snap, "after the Rush is won")
  eq(fp(ns.db.profile), profile, "and no point claimed or lost")
  eq(ns.db.rush, nil, "an ended Rush is not kept")

  startRush(c, ns)
  press(c, ns, "PAUSE")
  press(c, ns, "ABANDON")
  check(menuText(c, ns):find(ns.L.RUSH_CONFIRM_LOSE, 1, true), "it asks about the Rush")
  press(c, ns, "ABANDON")
  check(not ns.Main.isRush(), "an abandoned Rush is gone")
  eq(ns.db.rush, nil, "and not saved")
  eq(ns.Sim.snapshot(ns.Driver.getWorld()), snap, "after a Rush is abandoned")
end)

test("rush: landing pauses a Rush, and a reload keeps it where it was", function()
  local c, ns = session()
  takeOff(c)
  local world = startRush(c, ns)
  pick(c, ns)
  play(c, 100)
  c.onTaxi = false
  c.fire("PLAYER_CONTROL_GAINED")
  play(c, 20)
  check(ns.Driver.isPaused(), "landing pauses it")
  local tick = world.tick
  play(c, 40)
  eq(world.tick, tick, "and it stays still")
  local hash = ns.Sim.hash(world)
  c, ns = reload(c)
  check(ns.Main.isRush() and ns.Driver.isPaused(), "back in the Rush, paused")
  eq(ns.Sim.hash(ns.Driver.getWorld()), hash, "where it was")
end)

test("rush: combat pauses a Rush and /kk state prints it, and the same Rush resumes", function()
  local c, ns = session()
  c.slash("/kk")
  local world = startRush(c, ns)
  pick(c, ns)
  play(c, 100)
  c.inCombat = true
  c.fire("PLAYER_REGEN_DISABLED")
  local tick, hash = world.tick, ns.Sim.hash(world)
  play(c, 40)
  eq(world.tick, tick, "still in combat")
  c.takePrinted()
  c.slash("/kk state")
  local lines = table.concat(c.takePrinted(), "\n")
  check(lines:find("Run " .. ns.Main.class() .. " +1 tick " .. tick .. " wave 1 running", 1, true), "the Rush: " .. lines)
  eq(ns.Sim.hash(world), hash, "untouched")
  c.inCombat = false
  c.fire("PLAYER_REGEN_ENABLED")
  check(ns.Window.isShown() and ns.Driver.isPaused(), "back after combat, paused")
  press(c, ns, "RESUME")
  play(c, 20)
  eq(ns.Driver.getWorld(), world, "the same Rush")
  check(world.tick > tick, "and it plays on")
end)

test("rush: a win pays nothing, posts nothing and ranks nowhere, and only the class's object and ultimate are given", function()
  local c, ns = session()
  c.slash("/kk")
  local class = ns.Main.class()
  local P, spec, profile = ns.Sim.Progress, ns.Main.spec(class), ns.db.profile
  P.grant(profile, class, 60)
  for i = 1, spec.nodeN do P.buy(spec, profile, class, i) end
  local bought = 0
  for i = 1, spec.nodeN do
    if P.class(profile, class).nodes % (spec.nodes[i].bit * 2) >= spec.nodes[i].bit then bought = bought + 1 end
  end
  check(bought > 2, "talents are bought: " .. bought)
  local before, records = fp(profile), fp(ns.db.records)
  c.takePrinted()
  local sent, codex = #c.sent, fp(ns.db.codex)

  local world = startRush(c, ns)
  local owned = 0
  for i = 1, world.spec.nodeN do
    if ns.Sim.ownsNode(world.spec, world.header, i) then owned = owned + 1 end
  end
  eq(owned, 2, "the object's node and the ultimate's, not the talents")
  for i = 1, world.spec.keepN do eq(world.header.keep[i], 0, "nothing from The Keep") end
  pick(c, ns)
  T.winNow(c, ns)
  eq(fp(ns.db.profile), before, "no point, level or best")
  eq(fp(ns.db.records), records, "no record")
  check(fp(ns.db.codex) ~= codex, "the codex counts it")
  for i = sent + 1, #c.sent do eq(c.sent[i].api, "C_ChatInfo.SendAddonMessage", "no chat post: " .. c.sent[i].text) end
  for _, line in ipairs(c.takePrinted()) do
    check(not line:find("point", 1, true) and not line:find("unlocked", 1, true), "nothing paid: " .. line)
  end
  eq(ns.Main.best(class), 0, "no ranked best")
end)

test("rush: a lost Rush says where it fell and records no time", function()
  local c, ns = session()
  c.slash("/kk")
  startRush(c, ns)
  pick(c, ns)
  loseNow(c, ns)
  local name = ns.L["CLASS_" .. ns.Main.class()]
  local text = menuText(c, ns)
  check(text:find("Fell on wave 1 of 10 after 0:00", 1, true), "where it fell: " .. text)
  check(text:find("No " .. name .. " Rush won yet", 1, true), "no fastest yet: " .. text)
  eq(ns.Main.rushBest(ns.Main.class()), nil, "a loss is no fastest")
  eq(buttons(c, ns), "Rush again | Main menu", "the end screen's buttons")
end)

T.eachClass("rush: each of its three ultimates starts a Rush, and none pays", function(class)
  local c, ns = session()
  check(ns.Main.setClass(class), "the class chosen")
  c.slash("/kk")
  local profile, records = fp(ns.db.profile), fp(ns.db.records)
  local ids = ns.Content.rush.ultimates(ns.Main.rushSpec(class))
  eq(#ids, 3, "three ultimates")
  for i = 1, 3 do
    press(c, ns, "RUSH")
    c.click(ultimateButtons(c, ns)[i])
    check(ns.Main.isRush(), "ultimate " .. i .. ": a Rush is on screen")
    eq(ns.Driver.getWorld().header.ult, ids[i], "ultimate " .. i .. ": with it")
    pick(c, ns)
    play(c, 20)
    eq(ns.Driver.fault, nil, "ultimate " .. i .. ": it plays")
    if i == 1 then
      T.winNow(c, ns)
      press(c, ns, "MAIN_MENU")
    elseif i == 2 then
      loseNow(c, ns)
      press(c, ns, "MAIN_MENU")
    else
      press(c, ns, "PAUSE")
      press(c, ns, "ABANDON")
      press(c, ns, "ABANDON")
    end
  end
  eq(fp(ns.db.profile), profile, "no point, level or best")
  eq(fp(ns.db.records), records, "no record")
end)

test("rush: a won ranked run waiting for Endless is still there after a Rush", function()
  local c, ns = session()
  c.slash("/kk")
  c.click(ns.Panels.frames.setup.start)
  pick(c, ns)
  T.winNow(c, ns)
  local world = ns.Driver.getWorld()
  local snap, screen, labels = ns.Sim.snapshot(world), menuText(c, ns), buttons(c, ns)
  check(labels:find(ns.L.ENDLESS, 1, true), "Endless is offered: " .. labels)
  press(c, ns, "MAIN_MENU")
  startRush(c, ns)
  pick(c, ns)
  eq(ns.db.run, snap, "saved as it was during the Rush")
  press(c, ns, "PAUSE")
  press(c, ns, "MAIN_MENU")
  press(c, ns, "BACK")
  eq(ns.Sim.snapshot(ns.Driver.getWorld()), snap, "the won run as it was")
  eq(menuText(c, ns), screen, "its victory screen")
  eq(buttons(c, ns), labels, "and its buttons")
end)

test("rush: Reset progress erases the Rush in progress and the fastest times", function()
  local c, ns = session()
  c.slash("/kk")
  startRush(c, ns)
  pick(c, ns)
  T.winNow(c, ns)
  press(c, ns, "RUSH_AGAIN")
  press(c, ns, "PAUSE")
  press(c, ns, "MAIN_MENU")
  check(ns.db.rush and ns.Main.rushBest(ns.Main.class()), "a Rush is saved and a time kept")
  check(ns.Main.resetProgress(), "reset")
  c, ns = reload(c)
  c.slash("/kk")
  eq(ns.db.rush, nil, "no Rush left")
  eq(ns.Main.rushBest(ns.Main.class()), nil, "no time left")
  eq(#c.buttons(ns.L.RUSH_RESUME), 0, "nothing to resume")
end)

test("rush: a saved Rush is kept when the simulation did not load", function()
  local c, ns = session()
  c.slash("/kk")
  startRush(c, ns)
  pick(c, ns)
  press(c, ns, "PAUSE")
  c.fire("PLAYER_LOGOUT")
  local saved = deepCopy(c.env.KeystoneKeepDB)
  local rush = saved.rush
  check(rush and saved.rushActive, "a Rush is saved, on screen at logout")
  local broken = T.client({ settings = true, saved = saved })
  -- Logs in with a simulation function missing, as after a file that
  -- failed to load.
  local bns = broken.loadAddon()
  bns.Sim.restore = nil
  broken.fire("ADDON_LOADED", "KeystoneKeep")
  broken.fire("PLAYER_LOGIN")
  broken.fire("PLAYER_ENTERING_WORLD")
  check(not bns.Main.simReady(), "the simulation is not there")
  eq(bns.db.rush, rush, "the Rush is kept at login")
  broken.fire("PLAYER_LOGOUT")
  eq(broken.env.KeystoneKeepDB.rush, rush, "and at logout")
end)
