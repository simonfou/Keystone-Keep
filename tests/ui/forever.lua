-- The whole addon on a mock client that reports itself as Forever
-- (interface 16001, with issecretvalue): every class plays a short run
-- with every board module loaded, and an abandon leaves nothing shown on
-- the board, no warning in chat and no locale key unset.

local T = ...
local test, eq, check = T.test, T.eq, T.check

local STEP = 0.05
-- Past the first wave's start, with enemies on the board and the first
-- draft taken.
local TICKS = 500
local MODULES = { "Board", "Bars", "Tower", "Labels", "Bolts", "Skin" }

-- Forever's AddOn profiler metrics (Blizzard_APIDocumentationGenerated,
-- AddOnProfilerConstantsDocumentation.lua).
local METRICS = { "SessionAverageTime", "RecentAverageTime", "EncounterAverageTime", "LastTime", "PeakTime",
  "CountTimeOver1Ms", "CountTimeOver5Ms", "CountTimeOver10Ms", "CountTimeOver50Ms", "CountTimeOver100Ms",
  "CountTimeOver500Ms", "CountTimeOver1000Ms" }

-- A logged-in Forever client whose locale table records every key read
-- that no locale file sets.
local function forever()
  local c = T.client()
  c.env.GetBuildInfo = function() return "1.60.1", "70790", "Nov 4 2026", 16001 end
  c.env.issecretvalue = function() return false end
  local metric = {}
  for i, name in ipairs(METRICS) do metric[name] = i - 1 end
  c.env.Enum = { AddOnProfilerMetric = metric }
  c.env.C_AddOnProfiler = { GetAddOnMetric = function(_, m) return m == metric.CountTimeOver5Ms and 0 or 0.25 end }
  local ns = c.start()
  c.missing = {}
  getmetatable(ns.L).__index = function(_, key)
    c.missing[#c.missing + 1] = tostring(key)
    return key
  end
  return c, ns
end

-- Gives the running world card id, as a draft pick would.
local function own(ns, world, id)
  local d = world.draft
  d.open, d.offerN, d.card[1], d.rank[1] = 1, 1, world.spec.cardIndex[id], 0
  check(ns.Sim.Draft.pick(world, 1), "picked " .. id)
end

-- The regions under the board whose own shown flag is set.
local function shownUnder(c, board)
  local out = {}
  for _, r in ipairs(c.regions) do
    if r ~= board and c.under(r, board) and r:IsShown() then out[r] = true end
  end
  return out
end

test("forever: each class plays a short run with every board module and an abandon leaves nothing shown", function()
  local c, ns = forever()
  eq(ns.Client.key, "forever", "the client is Forever")
  for _, name in ipairs(MODULES) do check(ns[name], name .. " is loaded") end
  c.slash("/kk")
  local L, Panels, Driver, Skin = ns.L, ns.Panels, ns.Driver, ns.Skin
  local board = ns.Board.frame
  local before = shownUnder(c, board)
  local modelled, printed = {}, {}
  for i, class in ipairs(ns.Content.classes) do
    c.slash("/kk class " .. class:lower())
    eq(ns.Main.class(), class, class .. ": picked")
    c.seedRandom(i)
    c.click(Panels.frames.setup.start)
    local world = Driver.getWorld()
    eq(world.header.class, class, class .. ": the run's class")
    local enemies, drew = 0, false
    while world.tick < TICKS do
      check(world.status == "running", class .. ": the run goes on, status " .. world.status)
      if Panels.current() == "draft" then
        local offer = Panels.frames.draft.offers[1]
        if offer.enabled then c.click(offer) end
      end
      c.frame(STEP)
      if world.enemyCount > enemies then enemies = world.enemyCount end
      if Skin.shown() then modelled[class] = true end
      if not drew and c.drawn(board) > 0 then drew = true end
    end
    check(enemies > 0, class .. ": enemies came")
    -- A skin that shows only in a form: the run owns the first form card
    -- it names when the drafts did not offer one.
    local skin = ns.Content.skins[class]
    if skin and not modelled[class] and not skin.display and skin.states then
      for _, s in ipairs(skin.states) do
        if s.card then
          own(ns, world, s.card)
          break
        end
      end
      for _ = 1, 10 do
        c.frame(STEP)
        if Skin.shown() then modelled[class] = true end
      end
    end
    for _, msg in ipairs(c.takePrinted()) do printed[#printed + 1] = msg end
    c.slash("/kk perf")
    local perf = table.concat(c.takePrinted(), " ")
    check(perf:find("recent average 0.25 ms", 1, true), class .. ": /kk perf reads the profiler: " .. perf)
    -- The board draws on the last frame too, unless it has nothing to
    -- draw: no enemy stands and the model stands in for the tower.
    check(drew, class .. ": the board draws the run")
    check(c.drawn(board) > 0 or (world.enemyCount == 0 and Skin.shown()),
      class .. ": the board draws the last frame, " .. world.enemyCount .. " enemies standing")
    c.click(c.button(L.PAUSE))
    c.click(c.button(L.ABANDON))
    c.click(c.button(L.ABANDON))
    check(Driver.getWorld() == nil, class .. ": the run abandoned")
    eq(Panels.current(), "setup", class .. ": back on the setup panel")
    eq(c.drawn(board), 0, class .. ": no entity drawn")
    local left = 0
    for r in pairs(shownUnder(c, board)) do
      if not before[r] then left = left + 1 end
    end
    eq(left, 0, class .. ": regions under the board still shown after the abandon")
    check(not Skin.shown(), class .. ": no model shown")
  end
  eq(table.concat(c.missing, " "), "", "locale keys read and set nowhere")
  for _, msg in ipairs(c.takePrinted()) do printed[#printed + 1] = msg end
  for _, msg in ipairs(printed) do
    check(not msg:find("missing", 1, true) and not msg:find("Error", 1, true)
      and not msg:find("could not", 1, true), "printed: " .. msg)
  end
  for class in pairs(ns.Content.skins) do
    check(modelled[class], class .. ": its model shows")
  end
end, nil, 1.5)
