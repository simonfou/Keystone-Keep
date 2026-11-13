-- Headless balance report: plays seeds of a class at keystone levels with
-- scripted pickers (tests/balance.lua) and prints win rates, waves
-- reached, run length and, per card, how often it is picked and won with.
-- Usage, from the repo root:
--   lua-5.1 tools/balance.lua [pickers] [levels] [seeds] [class] [nodes] [ult] [keep] [place] [spend] [first]
--   pickers: comma list (default: skip, random, greedy, family1..3; a
--   class's family names from its test options work too), levels: comma
--   list (default 1,5,10), seeds: runs per picker and level (default 20),
--   class: a class key (default SHAMAN), nodes: comma list of the tree
--   nodes owned (default none), ult: the node whose ultimate the runs
--   take (default: the first owned ultimate node, as the game picks),
--   keep: comma list of Keep ranks (default none), place: 1 to drop the
--   placeable at the nearest enemy whenever it is ready (default off),
--   spend: 1 to spend the run's Refresh and Banish uses by the balance
--   policy (Balance.spendChoice; default off), first: the first seed
--   index (default 1): the runs play seeds 1000 + 7919 * i for i = first
--   .. first + seeds - 1. At each level the run takes what of the loadout
--   the level's point caps allow, as the game does; with spend on, each
--   line ends with the uses spent per run.

local root = (arg and arg[0] or ""):match("^(.*)/tools/[^/]*$") or "."
local T = loadfile(root .. "/tests/lib.lua")(root)
local Balance, Sim = T.Balance, T.Sim

local function list(s, default)
  if not s or s == "" then return default end
  local out = {}
  for item in s:gmatch("[^,]+") do out[#out + 1] = tonumber(item) or item end
  return out
end

local pickers = list(arg[1], Balance.PICKERS)
local levels = list(arg[2], { 1, 5, 10 })
local seeds = tonumber(arg[3]) or 20
local class = (arg[4] or "SHAMAN"):upper()
local nodes = 0
for _, id in ipairs(list(arg[5], {})) do nodes = nodes + 2 ^ (id - 1) end
local loadout = { nodes = nodes, ult = tonumber(arg[6]) or 0, keep = list(arg[7], {}) }
if not T.ns.Content.sets[class] then
  print("no class set named " .. class)
  os.exit(1)
end
local file = T.classFile(class)
if not file then error("tests/classes/" .. class:lower() .. ".lua is missing: it names the families", 0) end
local spend = arg[9] == "1"
local first = tonumber(arg[10]) or 1
local opts = { place = arg[8] == "1", spend = spend, names = file.options and file.options.families }
local names = {}
for f = 1, 3 do names[f] = "family" .. f .. "=" .. (opts.names and opts.names[f] or "?") end
print(("%s, families %s, auto-placer %s, spend %s, seeds i = %d .. %d"):format(class, table.concat(names, " "),
  opts.place and "on" or "off", spend and "on" or "off", first, first + seeds - 1))

local cardStats = {}
for _, name in ipairs(pickers) do
  for _, k in ipairs(levels) do
    local wins, waves, ticks, seconds, refreshes, banishes = 0, 0, 0, 0, 0, 0
    local reached = {}
    local at = Balance.loadoutAt(Sim, class, loadout, k)
    if at.nodes ~= loadout.nodes or at.ult ~= loadout.ult then
      print(("%-12s L%-3d takes nodes %.0f, ultimate %.0f of the loadout"):format(name, k, at.nodes, at.ult))
    end
    for i = first, first + seeds - 1 do
      local t0 = os.clock()
      local r = Balance.play(Sim, class, name, k, 1000 + 7919 * i, at, opts)
      seconds = seconds + os.clock() - t0
      local win = r.status == "won"
      if win then wins = wins + 1 end
      waves = waves + r.wave
      ticks = ticks + r.tick
      refreshes = refreshes + r.refreshes
      banishes = banishes + r.banishes
      reached[#reached + 1] = win and "W" or tostring(r.wave)
      for _, id in ipairs(r.picks) do
        local base = id:match("^(%d+)")
        local cs = cardStats[base] or { picked = 0, won = 0 }
        cs.picked = cs.picked + 1
        if win then cs.won = cs.won + 1 end
        cardStats[base] = cs
      end
    end
    local uses = spend and ("  uses/run refresh %.2f banish %.2f"):format(refreshes / seeds, banishes / seeds) or ""
    print(("%-12s L%-3d wins %3d%% (%d/%d)  wave %5.1f  %6.0f ticks  %5.2f s/run  [%s]%s"):format(
      name, k, math.floor(100 * wins / seeds + 0.5), wins, seeds, waves / seeds, ticks / seeds, seconds / seeds,
      table.concat(reached, " "), uses))
  end
end

local ids = {}
for id in pairs(cardStats) do ids[#ids + 1] = id end
table.sort(ids, function(a, b)
  if cardStats[a].picked ~= cardStats[b].picked then return cardStats[a].picked > cardStats[b].picked end
  return tonumber(a) < tonumber(b)
end)
print("\ncard        picked   win%")
for _, id in ipairs(ids) do
  local cs = cardStats[id]
  print(("%-10s %7d   %4.0f"):format(id, cs.picked, 100 * cs.won / cs.picked))
end
