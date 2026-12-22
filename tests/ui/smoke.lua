-- The whole addon on the mock client, driven as a player drives it: the
-- window opened, a class picked with the arrows or /kk class, tree nodes
-- bought, a run started and played with its drafts, the placeable and
-- the ultimate, then abandoned; and the class choice across a reload.

local T = ...
local test, eq, check, deepCopy = T.test, T.eq, T.check, T.deepCopy

-- Past the first wave's end, so a run takes its starter and one draft.
local TICKS = 700
local STEP = 0.05

-- A logged-in client whose locale table records every key read that no
-- locale file sets.
local function session(saved)
  local c = T.client({ saved = saved })
  local ns = c.start()
  c.missing = {}
  getmetatable(ns.L).__index = function(_, key)
    c.missing[#c.missing + 1] = tostring(key)
    return key
  end
  return c, ns
end

local function noProblems(c, what)
  eq(table.concat(c.missing, " "), "", what .. ": locale keys read and set nowhere")
  for _, msg in ipairs(c.takePrinted()) do
    check(not msg:find("Error at tick", 1, true) and not msg:find("could not", 1, true), what .. ": " .. msg)
  end
end

-- The tree's node indices: the ultimate heading branch b, and the
-- placeable's.
local function treeNodes(spec, b)
  local ult, place
  for i = 1, spec.nodeN do
    local node = spec.nodes[i]
    if node.ultimate > 0 and node.branch == b then ult = i end
    if node.placeable == 1 then place = i end
  end
  return ult, place
end

-- Clicks the setup panel's next (step 1) or previous arrow until class
-- is chosen, at most once per class on offer.
local function arrowsTo(c, ns, class, step)
  local setup = ns.Panels.frames.setup
  local arrow = step == 1 and setup.nextClass or setup.prevClass
  local clicks = 0
  while ns.Main.class() ~= class do
    check(clicks < #ns.Main.classes(), class .. ": the arrows reach it")
    c.click(arrow)
    clicks = clicks + 1
  end
end

-- Whether a live enemy stands on the board of world: an ultimate fired
-- before the first one spawns finds no target, and the run drops it.
local function enemyOnBoard(Sim, world)
  local ent = world.ent
  for s = 1, ent.count do
    if ent.alive[s] and ent.team[s] == Sim.World.TEAM_ENEMY then return true end
  end
  return false
end

-- Plays class on client c from the setup panel and abandons the run.
-- Returns the inputs the run logged, by kind.
local function play(c, ns, class, index)
  local Main, Panels, L, Sim = ns.Main, ns.Panels, ns.L, ns.Sim
  local setup = Panels.frames.setup
  eq(Panels.current(), "setup", class .. ": the setup panel")
  if index % 2 == 1 then
    arrowsTo(c, ns, class, index % 4 == 1 and 1 or -1)
  else
    local name = index % 4 == 0 and class:lower() or L["CLASS_" .. class]:upper()
    c.slash("/kk class " .. name)
  end
  eq(Main.class(), class, "the class picked")
  eq(setup.class:GetText(), L["CLASS_" .. class], class .. ": the class line")

  -- The branch's ultimate and the placeable, bought on the Talents screen
  -- with the points they cost, at a keystone level whose cap fits them.
  local spec = Main.spec()
  local ult, place = treeNodes(spec, index % 3 + 1)
  local cost = spec.nodes[ult].cost + spec.nodes[place].cost
  local level = spec.pointsPerLevel > 0 and math.max(1, math.ceil(cost / spec.pointsPerLevel)) or 1
  c.slash("/kk grant " .. cost)
  if level > 1 then
    c.slash("/kk unlock " .. level)
    while Main.level() < level do c.click(setup.up) end
  end
  c.click(ns.Menu.tile("talents"))
  eq(Panels.current(), "talents", class .. ": the Talents screen")
  local talents = Panels.frames.talents
  for i = 1, spec.nodeN do c.hover(talents.nodes[i]) end
  c.click(talents.nodes[ult])
  c.click(talents.nodes[place])
  c.click(talents.nodes[ult])
  for i = 1, spec.keepN do c.hover(talents.keepIcons[i]) end
  c.hover(talents.respecTree)
  c.hover(talents.respecKeep)
  c.click(talents.back)

  c.seedRandom(index)
  c.click(setup.start)
  local world = ns.Driver.getWorld()
  eq(world.header.class, class, class .. ": the run's class")
  eq(world.header.ult, spec.nodes[ult].id, class .. ": the run's ultimate")
  local placeRow = Sim.Trigger.rowOf(world, world.spec.tower.placeable)
  check(placeRow > 0, class .. ": the run owns the placeable")
  local ultName = L["NODE_" .. class .. "_" .. world.header.ult]
  local board = ns.Board.frame
  while world.tick < TICKS do
    check(world.status == "running", class .. ": the run goes on, status " .. world.status)
    if Panels.current() == "draft" then
      local offer = Panels.frames.draft.offers[1]
      if offer.enabled then c.click(offer) end
    else
      if world.abl.acc[placeRow] <= 0 then
        local x, y = board:GetCenter()
        c.cursorX, c.cursorY = x + 24, y - 12
        c.mouseDown(board)
      end
      local ultButton = c.buttons(ultName)[1]
      if ultButton and ultButton.enabled and enemyOnBoard(Sim, world) then c.click(ultButton) end
    end
    c.frame(STEP)
  end
  local inputs = {}
  for i = 1, world.inputLog.n do
    local kind = world.inputLog.kind[i]
    inputs[kind] = (inputs[kind] or 0) + 1
  end
  check((inputs.pick or 0) >= 2 and (inputs.place or 0) >= 1 and inputs.ult == 1,
    ("%s: picks %s, placements %s, ultimates %s"):format(class, tostring(inputs.pick), tostring(inputs.place),
      tostring(inputs.ult)))
  eq(world.abl.state[Sim.Trigger.rowOf(world, world.cache.ultimate)], Sim.World.ABL_SPENT, class .. ": the ultimate cast")
  check(c.drawn(board) > 0, class .. ": the board draws the run")

  -- The main menu during the run offers no other class.
  c.click(c.button(L.PAUSE))
  c.click(c.button(L.MAIN_MENU))
  eq(Panels.current(), "setup", class .. ": the main menu")
  check(not setup.prevClass:IsShown() and not setup.nextClass:IsShown(), class .. ": no arrows during a run")
  c.takePrinted()
  c.slash("/kk class " .. (class == "MAGE" and "warrior" or "mage"))
  eq(Main.class(), class, class .. ": /kk class leaves a run in progress alone")
  eq(c.takePrinted()[1], "|cff66bbffKeystone Keep|r: " .. L.CLASS_IN_RUN, "the refusal")
  c.click(setup.back)
  c.click(c.button(L.ABANDON))
  check(ns.Driver.getWorld() == world, class .. ": Abandon run asks first")
  c.click(c.button(L.ABANDON))
  check(ns.Driver.getWorld() == nil, class .. ": the run abandoned")
  eq(Panels.current(), "setup", class .. ": back on the setup panel")
  check(setup.prevClass:IsShown() and setup.nextClass:IsShown(), class .. ": the arrows again")
  eq(c.drawn(board), 0, class .. ": nothing left drawn on the board")
  noProblems(c, class)
  return inputs
end

test("ui: every class is picked, played with its draft, placeable and ultimate, and abandoned, twice, with no leak", function()
  local c, ns = session()
  c.slash("/kk")
  check(ns.Window.isShown(), "the window opens")
  local classes = ns.Main.classes()
  eq(#classes, #ns.Content.classes, "every class is on offer")
  local first = {}
  for i, class in ipairs(classes) do first[class] = play(c, ns, class, i) end
  -- A second round plays the same runs: it creates no frame, texture or
  -- font string, so every pool the first round filled is reused.
  local created = deepCopy(c.created)
  for i, class in ipairs(classes) do
    local again = play(c, ns, class, i)
    for kind, n in pairs(first[class]) do eq(again[kind], n, class .. ": the same " .. kind .. " inputs") end
  end
  eq(c.created.frames, created.frames, "frames created by the second round")
  eq(c.created.textures, created.textures, "textures created by the second round")
  eq(c.created.fonts, created.fonts, "font strings created by the second round")
end, nil, 2)

test("ui: the class chosen survives a reload; a resumed run keeps its own class", function()
  local c, ns = session()
  c.slash("/kk")
  local setup = ns.Panels.frames.setup
  arrowsTo(c, ns, "MAGE", 1)
  c.fire("PLAYER_LOGOUT")
  eq(c.env.KeystoneKeepDB.settings.class, "MAGE", "saved")
  noProblems(c, "first session")

  c, ns = session(deepCopy(c.env.KeystoneKeepDB))
  eq(ns.Main.class(), "MAGE", "after the reload")
  c.slash("/kk")
  setup = ns.Panels.frames.setup
  eq(setup.class:GetText(), ns.L.CLASS_MAGE, "the setup panel")
  c.click(setup.start)
  c.click(ns.Panels.frames.draft.offers[1])
  for _ = 1, 40 do c.frame(STEP) end
  c.fire("PLAYER_LOGOUT")
  local saved = deepCopy(c.env.KeystoneKeepDB)
  check(type(saved.run) == "string", "the run saved")
  noProblems(c, "second session")

  -- Another class stored beside the run: the run's own class wins.
  saved.settings.class = "WARRIOR"
  c, ns = session(saved)
  local world = ns.Driver.getWorld()
  check(world and world.status == "running", "the run restored")
  eq(world.header.class, "MAGE", "the run's class")
  eq(ns.Main.class(), "MAGE", "the class shown follows the run")
  c.slash("/kk")
  c.click(c.button(ns.L.MAIN_MENU))
  setup = ns.Panels.frames.setup
  eq(setup.class:GetText(), ns.L.CLASS_MAGE, "the main menu shows the run's class")
  check(not setup.prevClass:IsShown(), "no arrows")
  c.slash("/kk class warrior")
  eq(ns.Main.class(), "MAGE", "/kk class refused")
  c.click(setup.back)
  c.click(c.button(ns.L.ABANDON))
  c.click(c.button(ns.L.ABANDON))
  check(setup.prevClass:IsShown(), "the arrows after the abandon")
  eq(ns.Main.class(), "MAGE", "still the Mage")
  c.fire("PLAYER_LOGOUT")
  check(c.env.KeystoneKeepDB.run == nil, "an abandoned run is not saved")
  noProblems(c, "third session")

  -- A stored class no run can play, or no class at all.
  for _, stored in ipairs({ "BOGUS", "TEST", 42 }) do
    saved = deepCopy(c.env.KeystoneKeepDB)
    saved.settings.class = stored
    local d, dns = session(saved)
    eq(dns.Main.class(), "SHAMAN", tostring(stored) .. ": the Shaman")
    if type(stored) == "string" then
      eq(dns.db.settings.class, stored, tostring(stored) .. ": kept as saved")
    else
      check(dns.db.settings.class == nil, "a stored number is dropped")
    end
    d.slash("/kk")
    eq(dns.Panels.frames.setup.class:GetText(), dns.L.CLASS_SHAMAN, tostring(stored) .. ": the setup panel")
    noProblems(d, tostring(stored))
  end
end, nil, 1)

-- What the setup panel and the Talents screen show for the class chosen.
local function panelLines(c, ns)
  local frames = ns.Panels.frames
  local setup = frames.setup
  local out = {
    class = setup.class:GetText(), level = setup.levelText:GetText(), best = setup.best:GetText(),
    ult = setup.ult:GetText(), points = ns.Menu.tile("talents").status:GetText(),
    up = setup.up.enabled, down = setup.down.enabled,
  }
  c.click(ns.Menu.tile("talents"))
  local talents = frames.talents
  out.className = talents.className:GetText()
  out.treePoints = talents.treePoints:GetText()
  out.heads = table.concat({ talents.heads[1]:GetText(), talents.heads[2]:GetText(), talents.heads[3]:GetText() }, " ")
  out.keepFree = talents.keepFree:GetText()
  c.click(talents.back)
  return out
end

-- The lines class should show at level, read from its own progress.
local function expectedLines(ns, class, level)
  local L, P = ns.L, ns.Sim.Progress
  local spec, profile = ns.Main.spec(class), ns.db.profile
  local c = P.class(profile, class)
  local h = P.header(spec, profile, class, level, 1)
  local earned, spent = P.points(spec, profile, class)
  local kEarned, kSpent = P.keepPoints(spec, profile)
  local ppl = spec.pointsPerLevel
  return {
    class = L["CLASS_" .. class], level = L.LEVEL_FMT:format(level),
    best = c.best > 0 and L.BEST_FMT:format(c.best) or L.NO_BEST,
    ult = h.ult > 0 and L.ULTIMATE_FMT:format(L["NODE_" .. class .. "_" .. h.ult]) or L.NO_ULTIMATE,
    points = L.TALENTS_STATUS_FMT:format(earned - spent, kEarned - kSpent),
    up = level < c.unlocked, down = level > 1,
    className = L["CLASS_" .. class],
    treePoints = L.TALENT_POINTS_FMT:format(earned - spent, ppl * level, level),
    heads = table.concat({ L["BRANCH_" .. class .. "_1"], L["BRANCH_" .. class .. "_2"],
      L["BRANCH_" .. class .. "_3"] }, " "),
    keepFree = L.KEEP_FREE_FMT:format(kEarned - kSpent),
  }
end

test("ui: a class switch shows the class's level, best win, ultimate, points and branches; the Keep's points stay", function()
  local c, ns = session()
  c.slash("/kk")
  local Main, P = ns.Main, ns.Sim.Progress
  local setup = ns.Panels.frames.setup
  -- The Mage at +2 of three levels open, with a best win, points and its
  -- ultimate; the Shaman as a new profile has it.
  c.slash("/kk class mage")
  c.slash("/kk unlock 3")
  c.slash("/kk grant 4")
  P.class(ns.db.profile, "MAGE").best = 2
  c.click(setup.up)
  local ult = treeNodes(Main.spec(), 1)
  c.click(ns.Menu.tile("talents"))
  local talents = ns.Panels.frames.talents
  c.click(talents.nodes[ult])
  c.click(talents.back)
  local mage = expectedLines(ns, "MAGE", 2)
  local shaman = expectedLines(ns, "SHAMAN", 1)
  -- The Keep's points are every class's.
  for key, line in pairs(mage) do
    check(line ~= shaman[key] or key == "keepFree", key .. ": the two classes read apart")
  end
  eq(mage.keepFree, shaman.keepFree, "the same Keep points for both")
  check(mage.up and mage.down, "the Mage between its first and last level")
  check(table.concat(Main.classes(), " "):find("SHAMAN MAGE", 1, true), "the Shaman just before the Mage")
  for round = 1, 2 do
    for key, line in pairs(panelLines(c, ns)) do eq(line, mage[key], round .. ": the Mage's " .. key) end
    c.click(setup.prevClass)
    eq(Main.class(), "SHAMAN", round .. ": the previous class")
    for key, line in pairs(panelLines(c, ns)) do eq(line, shaman[key], round .. ": the Shaman's " .. key) end
    c.click(setup.nextClass)
    eq(Main.class(), "MAGE", round .. ": the next class")
  end
  noProblems(c, "the switch")
end)

test("ui: each arrow steps one class its own way through the classes on offer and wraps at both ends", function()
  local c, ns = session()
  c.slash("/kk")
  local L, Main, setup = ns.L, ns.Main, ns.Panels.frames.setup
  local classes = Main.classes()
  local n = #classes
  eq(classes[1] .. " " .. classes[n], "WARRIOR DRUID", "the ends")
  for i = 1, n do
    local nextOne, prevOne = classes[i % n + 1], classes[(i - 2) % n + 1]
    c.slash("/kk class " .. classes[i])
    c.click(setup.nextClass)
    eq(Main.class(), nextOne, classes[i] .. ": next")
    eq(setup.class:GetText(), L["CLASS_" .. nextOne], classes[i] .. ": the next class's line")
    c.click(setup.prevClass)
    eq(Main.class(), classes[i], classes[i] .. ": next then previous")
    c.click(setup.prevClass)
    eq(Main.class(), prevOne, classes[i] .. ": previous")
    eq(setup.class:GetText(), L["CLASS_" .. prevOne], classes[i] .. ": the previous class's line")
  end
  noProblems(c, "the arrows")
end)

-- Starts a run of class, takes the first draft, pauses and resumes it, so
-- the pause menu has filled every overlay button.
local function pausedAndResumed(c, ns, class)
  c.slash("/kk class " .. class)
  c.click(ns.Panels.frames.setup.start)
  c.click(ns.Panels.frames.draft.offers[1])
  for _ = 1, 10 do c.frame(STEP) end
  c.click(c.button(ns.L.PAUSE))
  eq(#c.buttons(ns.L.ABANDON), 1, class .. ": the pause menu offers Abandon run")
  c.click(c.button(ns.L.RESUME))
  return ns.Driver.getWorld()
end

test("ui: no Abandon run on the end or fault screen; another class chosen after the end drops the run", function()
  local c, ns = session()
  c.slash("/kk")
  local L, Main, Driver = ns.L, ns.Main, ns.Driver
  local setup = ns.Panels.frames.setup
  check(L.SLASH_USAGE:find("/kk class <name>", 1, true) ~= nil, "the usage line lists /kk class")

  local world = pausedAndResumed(c, ns, "MAGE")
  world.status = "lost"
  ns.Window.refresh()
  eq(#c.buttons(L.ABANDON), 0, "no Abandon run on the end screen")
  eq(#c.buttons(L.RESTART) + #c.buttons(L.TALENTS) + #c.buttons(L.MAIN_MENU), 3, "Restart, Talents, Main menu")
  c.click(c.button(L.TALENTS))
  local talents = ns.Panels.frames.talents
  eq(talents.heads[1]:GetText(), L.BRANCH_MAGE_1, "the end screen's tree is the run's class")
  c.click(talents.back)
  check(setup.prevClass:IsShown() and setup.back:IsShown(), "the arrows, and Back to the end screen")
  -- The run's own class keeps its end screen.
  c.slash("/kk class mage")
  check(Driver.getWorld() == world, "the same class keeps the ended run")
  c.click(setup.back)
  eq(#c.buttons(L.RESTART), 1, "back on the end screen")
  c.click(c.button(L.MAIN_MENU))
  -- Another class: the ended run goes, and with it the end screen.
  c.click(setup.nextClass)
  eq(Main.class(), "WARLOCK", "the class after the Mage")
  check(Driver.getWorld() == nil, "the ended run dropped")
  eq(ns.Panels.current(), "setup", "still on the setup panel")
  check(not setup.back:IsShown(), "no Back to an end screen")
  c.click(ns.Menu.tile("talents"))
  talents = ns.Panels.frames.talents
  eq(talents.heads[1]:GetText(), L.BRANCH_WARLOCK_1, "the tree follows the class chosen")
  c.click(talents.back)

  world = pausedAndResumed(c, ns, "DRUID")
  Driver.markFaulted("probe", world.tick)
  eq(world.status, "faulted", "the run faulted")
  eq(#c.buttons(L.ABANDON), 0, "no Abandon run on the fault screen")
  eq(#c.buttons(L.RESTART) + #c.buttons(L.MAIN_MENU), 2, "Restart, Main menu")
  c.click(c.button(L.MAIN_MENU))
  c.slash("/kk class warrior")
  eq(Main.class(), "WARRIOR", "another class after a fault")
  check(Driver.getWorld() == nil, "the faulted run dropped")
  c.fire("PLAYER_LOGOUT")
  check(c.env.KeystoneKeepDB.run == nil and c.env.KeystoneKeepDB.fault == nil, "nothing of it saved")
  eq(table.concat(c.missing, " "), "", "locale keys read and set nowhere")
end)

test("smoke: opening the window compiles only the class shown, and each arrow click the class it lands on", function()
  local c, ns = session()
  local Sim, sets = ns.Sim, ns.Content.sets
  local real, order = Sim.compile, {}
  Sim.compile = function(content)
    order[#order + 1] = content
    return real(content)
  end
  c.slash("/kk")
  check(#order == 1 and order[1] == sets.SHAMAN, "the window opened: only the Shaman compiled, " .. #order .. " sets")
  local setup = ns.Panels.frames.setup
  check(setup.nextClass:IsShown(), "the arrows shown")
  c.click(setup.nextClass)
  check(#order == 2 and order[2] == sets.MAGE, "the next arrow: the Mage compiled")
  c.slash("/kk")
  c.slash("/kk")
  eq(#order, 2, "reopening compiles nothing")
  Sim.compile = real
  noProblems(c, "compiles")
end)
