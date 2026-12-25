-- UI/Main.lua on a stub addon table: the classes it offers and the class
-- choice. Then, in the window, the victory screen's next keystone button.

local T = ...
local Loader, ns = T.Loader, T.ns
local test, eq, check, deepCopy = T.test, T.eq, T.check, T.deepCopy

-- Main on content, with saved settings and a run as given; the stub
-- counts the window's refreshes.
local function mainOn(content, settings, world)
  local L = setmetatable({}, { __index = function(_, key) return key end })
  for _, class in ipairs(content.classes or {}) do L["CLASS_" .. class] = class:sub(1, 1) .. class:sub(2):lower() end
  -- One name unlike its key, so a name is told from a key.
  if rawget(L, "CLASS_MAGE") then L.CLASS_MAGE = "Arcanist" end
  local printed, refreshed = {}, { n = 0 }
  local uns = {
    Content = content, Sim = ns.Sim, events = {}, dispatch = function() end, L = L,
    db = settings and { settings = settings } or nil,
    Api = { registerEvents = function() end, print = function(msg) printed[#printed + 1] = msg end },
    Driver = { getWorld = function() return world end, setWorld = function(w) world = w end },
    Window = { refresh = function() refreshed.n = refreshed.n + 1 end },
  }
  assert(loadfile(T.root .. "/KeystoneKeep/UI/Main.lua"))(Loader.ADDON, uns)
  return uns.Main, uns, printed, refreshed
end

test("classes: the game offers only the classes whose set compiles", function()
  local broken = deepCopy(ns.Content.fixture)
  broken.tower.abilities = { 99 }
  local Main = mainOn({ classes = { "WARRIOR", "PALADIN", "SHAMAN", "MAGE" },
    sets = { PALADIN = broken, MAGE = ns.Content.fixture } })
  eq(table.concat(Main.classes(), " "), "PALADIN MAGE", "no set is left out; a set not compiled yet is listed")
  eq(Main.class(), "MAGE", "the first class that can run")
  eq(table.concat(Main.classes(), " "), "MAGE", "a set that failed to compile is left out")
  check(Main.spec("WARRIOR") == nil and Main.spec("PALADIN") == nil, "no spec for either")
  Main = mainOn({ classes = ns.Content.classes, sets = ns.Content.sets })
  local live = {}
  for _, class in ipairs(ns.Content.classes) do
    if ns.Content.sets[class] then live[#live + 1] = class end
  end
  eq(table.concat(Main.classes(), " "), table.concat(live, " "), "the classes with a set, in class order")
  eq(Main.class(), "SHAMAN", "the Shaman while it can run")
end)

test("classes: the class chosen is kept while it can run; the arrows wrap; a run in progress keeps its class", function()
  local fixture = ns.Content.fixture
  local broken = deepCopy(fixture)
  broken.tower.abilities = { 99 }
  local content = { classes = { "WARRIOR", "PALADIN", "SHAMAN", "MAGE", "DRUID" },
    sets = { WARRIOR = fixture, PALADIN = broken, SHAMAN = fixture, MAGE = fixture, TEST = fixture } }
  local settings = {}
  local Main, _, printed, refreshed = mainOn(content, settings)
  eq(table.concat(Main.classes(), " "), "WARRIOR PALADIN SHAMAN MAGE", "on offer, the broken set until it is tried")
  check(not Main.findClass("paladin"), "no class for a set that fails to compile")
  eq(table.concat(Main.classes(), " "), "WARRIOR SHAMAN MAGE", "and left out once tried")
  eq(Main.class(), "SHAMAN", "nothing chosen: the Shaman")
  check(Main.setClass("MAGE"), "the Mage chosen")
  eq(settings.class, "MAGE", "stored")
  eq(refreshed.n, 1, "the window refreshed")
  eq(Main.class(), "MAGE", "read back")
  for _, bad in ipairs({ "PALADIN", "DRUID", "TEST", "mage", "NOPE", 3 }) do
    check(not Main.setClass(bad), tostring(bad) .. " refused")
    eq(settings.class, "MAGE", tostring(bad) .. " leaves the choice")
  end
  eq(refreshed.n, 1, "no refresh for a refusal")
  check(Main.cycleClass(1), "next")
  eq(Main.class(), "WARRIOR", "next wraps to the first")
  check(Main.cycleClass(-1), "previous")
  eq(Main.class(), "MAGE", "previous wraps to the last")
  Main.cycleClass(-1)
  eq(Main.class(), "SHAMAN", "previous")
  -- A stored class that cannot run falls back without being overwritten.
  for _, stored in ipairs({ "PALADIN", "DRUID", "TEST", "BOGUS" }) do
    settings.class = stored
    eq(Main.class(), "SHAMAN", stored .. ": the Shaman")
    eq(settings.class, stored, stored .. ": kept")
  end
  local noShaman = { classes = content.classes, sets = { PALADIN = broken, MAGE = fixture, DRUID = fixture } }
  local M2 = mainOn(noShaman, { class = "PALADIN" })
  eq(M2.class(), "MAGE", "no Shaman: the first class that can run")
  check(M2.cycleClass(1) and M2.class() == "DRUID", "the arrows step from the fallback")
  -- Names: the key or the locale name, in any case, among those on offer.
  eq(Main.findClass("  mAgE "), "MAGE", "a key in any case")
  eq(Main.findClass("Warrior"), "WARRIOR", "a name")
  eq(Main.findClass("ARCANIST"), "MAGE", "a name unlike its key, in any case")
  eq(Main.findClass("mage"), "MAGE", "and its key")
  Main.chooseClass("arcanist")
  eq(Main.class(), "MAGE", "/kk class by a name unlike the key")
  eq(printed[#printed], string.format("CLASS_CHOSEN_FMT", "Arcanist"), "its message names the class")
  check(Main.findClass("paladin") == nil and Main.findClass("") == nil and Main.findClass(nil) == nil,
    "no class for a name not on offer, or none")
  Main.chooseClass("warrior")
  eq(Main.class(), "WARRIOR", "/kk class")
  eq(printed[#printed], string.format("CLASS_CHOSEN_FMT", "Warrior"), "its message")
  Main.chooseClass("druid")
  eq(Main.class(), "WARRIOR", "an unknown name changes nothing")
  eq(printed[#printed], "CLASS_LIST_FMT", "the list printed")

  -- With a run in progress the choice holds; once it has ended it is free.
  local world = { status = "running", header = { class = "WARRIOR" } }
  local M3, _, printed3 = mainOn(content, settings, world)
  check(M3.runInProgress(), "a run in progress")
  check(not M3.setClass("MAGE") and not M3.cycleClass(1), "refused")
  M3.chooseClass("mage")
  eq(printed3[#printed3], "CLASS_IN_RUN", "the refusal")
  eq(settings.class, "WARRIOR", "unchanged")
  for _, status in ipairs({ "won", "lost", "faulted" }) do
    world = { status = status, header = { class = "WARRIOR" } }
    local M4, uns4 = mainOn(content, settings, world)
    uns4.db.run, uns4.db.fault, uns4.db.runPoints = "snapshot", {}, {}
    uns4.Window.mainMenu, uns4.Window.screen = true, "talents"
    check(not M4.runInProgress(), status .. ": no run in progress")
    check(M4.setClass("WARRIOR"), status .. ": the run's own class")
    check(uns4.Driver.getWorld() == world, status .. ": keeps the ended run")
    check(uns4.Window.mainMenu == true and uns4.Window.screen == "talents", status .. ": and the screen shown")
    check(M4.setClass("MAGE"), status .. ": the choice is free")
    check(uns4.Driver.getWorld() == nil, status .. ": another class drops the ended run")
    check(uns4.db.run == nil and uns4.db.fault == nil and uns4.db.runPoints == nil, status .. ": and its saved data")
    check(uns4.Window.mainMenu == false and uns4.Window.screen == nil, status .. ": back to the setup panel")
    eq(settings.class, "MAGE", status .. ": chosen")
    settings.class = "WARRIOR"
  end
end)

test("classes: a set compiles once, when its class is first chosen, shown or played; the arrows skip one that fails", function()
  local compiled, order = {}, {}
  local function counting(uns)
    uns.Sim = setmetatable({ compile = function(content)
      compiled[content] = (compiled[content] or 0) + 1
      order[#order + 1] = content
      return ns.Sim.compile(content)
    end }, { __index = ns.Sim })
  end
  local sets = ns.Content.sets
  local Main, uns = mainOn({ classes = ns.Content.classes, sets = sets }, {})
  counting(uns)
  eq(#Main.classes(), #ns.Content.classes, "every class listed")
  eq(#order, 0, "and none compiled")
  eq(Main.class(), "SHAMAN", "the Shaman")
  check(#order == 1 and order[1] == sets.SHAMAN, "only its set compiled")
  check(Main.cycleClass(1) and Main.class() == "MAGE", "the next arrow")
  check(#order == 2 and order[2] == sets.MAGE, "compiles the Mage")
  eq(Main.findClass("druid"), "DRUID", "a name")
  check(#order == 3 and order[3] == sets.DRUID, "compiles the Druid")
  for _ = 1, 3 do
    Main.classes()
    Main.class()
    Main.cycleClass(-1)
    Main.cycleClass(1)
  end
  for _, n in pairs(compiled) do eq(n, 1, "each set compiled once") end

  -- A broken set between the class shown and the next one is skipped.
  local fixture = ns.Content.fixture
  local broken = deepCopy(fixture)
  broken.tower.abilities = { 99 }
  local settings = { class = "WARRIOR" }
  local M2 = mainOn({ classes = { "WARRIOR", "PALADIN", "SHAMAN" },
    sets = { WARRIOR = fixture, PALADIN = broken, SHAMAN = fixture } }, settings)
  check(M2.cycleClass(1), "the next arrow")
  eq(M2.class(), "SHAMAN", "steps past the broken set")
  eq(table.concat(M2.classes(), " "), "WARRIOR SHAMAN", "which is left out")
  check(M2.cycleClass(-1) and M2.class() == "WARRIOR", "the previous arrow from the Shaman")
  -- During a run the arrows compile nothing.
  local M3, uns3, printed3 = mainOn({ classes = ns.Content.classes, sets = sets }, { class = "MAGE" },
    { status = "running", header = { class = "MAGE" } })
  order = {}
  counting(uns3)
  check(not M3.cycleClass(1) and not M3.cycleClass(-1), "refused during a run")
  eq(#order, 0, "nothing compiled")
  M3.chooseClass("druid")
  eq(printed3[#printed3], "CLASS_IN_RUN", "/kk class during a run: refused")
  M3.chooseClass("nope")
  eq(printed3[#printed3], "CLASS_LIST_FMT", "an unknown name: the list")
  eq(#order, 0, "and still nothing compiled")
  -- A name whose set fails to compile prints the list.
  local _, uns4, printed4 = mainOn({ classes = { "WARRIOR", "PALADIN", "SHAMAN" },
    sets = { WARRIOR = fixture, PALADIN = broken, SHAMAN = fixture } }, { class = "WARRIOR" })
  uns4.Main.chooseClass("paladin")
  eq(printed4[#printed4], "CLASS_LIST_FMT", "a broken set: the list")
  eq(uns4.db.settings.class, "WARRIOR", "and the choice kept")
end)

test("classes: a run started or restarted plays its class, which becomes the one chosen", function()
  local settings = { class = "MAGE" }
  local world = { status = "lost", header = { class = "WARRIOR", keystone = 1 } }
  local Main, uns = mainOn({ classes = ns.Content.classes, sets = ns.Content.sets }, settings, world)
  uns.db.profile = ns.Sim.Progress.load(nil)
  uns.state = {}
  uns.Api.freshSeed = function() return 5 end
  uns.Window.show = function() end
  local started
  uns.Driver.setWorld = function(w) started = w end
  uns.Driver.unpause = function() end
  Main.restart()
  check(started, "a run started")
  eq(started.header.class, "WARRIOR", "the restarted run's class")
  eq(settings.class, "WARRIOR", "now the class chosen")
  world.status = "won"
  settings.class = "MAGE"
  Main.newRun()
  eq(started.header.class, "MAGE", "a new run plays the class chosen")
  eq(settings.class, "MAGE", "which stays chosen")
end)

test("saved data: a schema that is no whole number from 1 up reads as 1, a higher one as newer data, and none hangs", function()
  local nns = {}
  assert(loadfile(T.root .. "/KeystoneKeep/Core/Namespace.lua"))(Loader.ADDON, nns)
  local S = nns.SCHEMA
  -- { saved schema, schema after, newer }
  local cases = {
    { -1e300, S }, { -2 ^ 31, S }, { 0, S }, { 0.5, S }, { 1.5, S }, { -1, S }, { 0 / 0, S }, { -math.huge, S },
    { 1, S }, { S, S }, { S + 1, S + 1, true }, { math.huge, math.huge, true },
  }
  for _, case in ipairs(cases) do
    local v = case[1]
    nns.state.dbNewer = nil
    -- A loop over the schemas runs once a schema; far more is a hang.
    debug.sethook(function() error("KK-HANG", 0) end, "", 1000000)
    local ok, db = pcall(nns.initDB, { schema = v })
    debug.sethook()
    check(ok, tostring(v) .. ": " .. tostring(db))
    eq(db.schema, case[2], tostring(v) .. ": the schema after")
    eq(nns.state.dbNewer == true, case[3] == true, tostring(v) .. ": newer data")
  end
end)

-- A win unlocks the next level of the class, and any unlocked level can be
-- replayed (README, Keystone levels): from an old level's replay, the
-- button goes one above the run just won, not to the highest level.
test("runs: the victory screen's next keystone button starts the same class one level up, and keeps that level chosen", function()
  local c = T.client()
  local uns = c.start()
  c.slash("/kk")
  T.winAt(c, uns, "MAGE", 5, 4)
  local won = T.winAt(c, uns, "MAGE", 2, 5)
  c.click(c.button("Keystone +3"))
  local world = uns.Driver.getWorld()
  check(world ~= won and world.status == "running", "a new run")
  eq(world.header.class .. " +" .. world.header.keystone, "MAGE +3", "its class and level")
  eq(uns.Panels.current(), "draft", "on its first draft")
  c.click(uns.Panels.frames.draft.offers[1])
  c.frame(0.05)
  check(world.tick > 0, "it plays without a Resume")
  c.click(c.button(uns.L.PAUSE))
  c.click(c.button(uns.L.ABANDON))
  c.click(c.button(uns.L.ABANDON))
  c.click(uns.Panels.frames.setup.start)
  eq(uns.Driver.getWorld().header.keystone, 3, "the next run from the setup screen starts there too")
end)

-- A review before the first release found that a load dropped damaged
-- progress with no copy left: whatever it drops is to be kept aside.
test("saved data: what a load drops of the profile and the records is kept aside, load after load, and a sound load keeps nothing", function()
  -- Logs in on saved, logs out and returns what the client then writes.
  local function session(saved)
    local c = T.client({ saved = saved })
    c.start()
    c.fire("PLAYER_LOGOUT")
    return c.env.KeystoneKeepDB
  end
  local db = session(nil)
  ns.Sim.Progress.claim(db.profile, "MAGE", 1, 20, true)
  db = session(db)
  eq(db.profileBroken, nil, "a sound profile")
  eq(db.recordsBroken, nil, "sound records")
  db.profile.classes[true] = { best = 3 }
  db.records.best[1.5] = "KRtext"
  db = session(db)
  eq(db.profile.classes.MAGE.best, 1, "the Mage's win stays")
  eq(T.fp(db.profileBroken), T.fp({ { classes = { [true] = { best = 3 } } } }), "the class kept aside")
  eq(T.fp(db.recordsBroken), T.fp({ { best = { [1.5] = "KRtext" } } }), "the best win kept aside")
  -- A number that is not finite is no number in the file the client writes.
  db.profile.classes.MAGE.unlocked = math.huge
  db.profile.classes[-math.huge] = {}
  db = session(db)
  eq(db.profile.classes.MAGE.unlocked, 2, "the level after the best win")
  eq(T.fp(db.profileBroken), T.fp({
    { classes = { [true] = { best = 3 } } },
    { classes = { MAGE = { unlocked = "inf" }, ["-inf"] = {} } },
  }), "the second loss after the first, as text")
  eq(#db.recordsBroken, 1, "nothing more of the records")
end)
