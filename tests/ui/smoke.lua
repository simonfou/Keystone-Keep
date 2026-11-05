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

-- Plays class on client c from the setup panel and abandons the run.
-- Returns the inputs the run logged, by kind.
local function play(c, ns, class, index)
  local Main, Panels, L, Sim = ns.Main, ns.Panels, ns.L, ns.Sim
  local setup, tree, keep = Panels.frames.setup, Panels.frames.tree, Panels.frames.keep
  eq(Panels.current(), "setup", class .. ": the setup panel")
  if index % 2 == 1 then
    arrowsTo(c, ns, class, index % 4 == 1 and 1 or -1)
  else
    local name = index % 4 == 0 and class:lower() or L["CLASS_" .. class]:upper()
    c.slash("/kk class " .. name)
  end
  eq(Main.class(), class, "the class picked")
  eq(setup.class:GetText(), L["CLASS_" .. class], class .. ": the class line")

  -- The branch's ultimate and the placeable, bought in the tree.
  c.slash("/kk grant 3")
  c.click(setup.tree)
  eq(Panels.current(), "tree", class .. ": the tree")
  local spec = Main.spec()
  local ult, place = treeNodes(spec, index % 3 + 1)
  for i = 1, spec.nodeN do c.hover(tree.nodes[i]) end
  c.click(tree.nodes[ult])
  c.click(tree.nodes[place])
  c.click(tree.nodes[ult])
  c.click(tree.back)
  c.click(setup.keepButton)
  for i = 1, spec.keepN do c.hover(keep.rows[i]) end
  c.click(keep.back)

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
      if ultButton and ultButton.enabled then c.click(ultButton) end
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
