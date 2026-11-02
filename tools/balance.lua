-- Headless balance report: plays seeds of a class at keystone levels with
-- scripted pickers (tests/balance.lua) and prints win rates, waves
-- reached, run length and, per card, how often it is picked and won with.
-- Usage, from the repo root:
--   lua-5.1 tools/balance.lua [pickers] [levels] [seeds] [class] [nodes] [ult] [keep]
--   pickers: comma list (default: all), levels: comma list (default
--   1,5,10), seeds: runs per picker and level (default 20), class:
--   content set (default SHAMAN), nodes: comma list of the tree nodes
--   owned (default none), ult: the node whose ultimate the runs take
--   (default: the first owned ultimate node, as the game picks), keep:
--   comma list of Keep ranks (default none). At each level the run takes
--   what of the loadout the level's point caps allow, as the game does.

local root = (arg and arg[0] or ""):match("^(.*)/tools/[^/]*$") or "."
local Loader = dofile(root .. "/tests/loader.lua")
local Balance = dofile(root .. "/tests/balance.lua")
local ns = Loader.load(root)
local Sim = ns.Sim

local function list(s, default)
  if not s or s == "" then return default end
  local out = {}
  for item in s:gmatch("[^,]+") do out[#out + 1] = tonumber(item) or item end
  return out
end

local pickers = list(arg[1], Balance.PICKERS)
local levels = list(arg[2], { 1, 5, 10 })
local seeds = tonumber(arg[3]) or 20
local class = arg[4] or "SHAMAN"
local nodes = 0
for _, id in ipairs(list(arg[5], {})) do nodes = nodes + 2 ^ (id - 1) end
local loadout = { nodes = nodes, ult = tonumber(arg[6]) or 0, keep = list(arg[7], {}) }

local cardStats = {}
for _, name in ipairs(pickers) do
  for _, k in ipairs(levels) do
    local wins, waves, ticks, seconds = 0, 0, 0, 0
    local reached = {}
    local at = Balance.loadoutAt(Sim, class, loadout, k)
    if at.nodes ~= loadout.nodes or at.ult ~= loadout.ult then
      print(("%-12s L%-3d takes nodes %.0f, ultimate %.0f of the loadout"):format(name, k, at.nodes, at.ult))
    end
    for i = 1, seeds do
      local t0 = os.clock()
      local r = Balance.play(Sim, class, name, k, 1000 + 7919 * i, at)
      seconds = seconds + os.clock() - t0
      local win = r.status == "won"
      if win then wins = wins + 1 end
      waves = waves + r.wave
      ticks = ticks + r.tick
      reached[#reached + 1] = win and "W" or tostring(r.wave)
      for _, id in ipairs(r.picks) do
        local base = id:match("^(%d+)")
        local cs = cardStats[base] or { picked = 0, won = 0 }
        cs.picked = cs.picked + 1
        if win then cs.won = cs.won + 1 end
        cardStats[base] = cs
      end
    end
    print(("%-12s L%-3d wins %3d%%  wave %5.1f  %6.0f ticks  %5.2f s/run  [%s]"):format(
      name, k, math.floor(100 * wins / seeds + 0.5), waves / seeds, ticks / seeds, seconds / seeds,
      table.concat(reached, " ")))
  end
end

local ids = {}
for id in pairs(cardStats) do ids[#ids + 1] = id end
table.sort(ids, function(a, b) return cardStats[a].picked > cardStats[b].picked end)
print("\ncard        picked   win%")
for _, id in ipairs(ids) do
  local cs = cardStats[id]
  print(("%-10s %7d   %4.0f"):format(id, cs.picked, 100 * cs.won / cs.picked))
end
