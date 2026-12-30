-- Headless Rush report (Content/Rush.lua): for each class, how often a
-- player who stays in one family wins a Rush, taking that family's
-- ultimate, dropping the placeable whenever it is ready.
-- Usage, from the repo root:
--   lua-5.1 tools/rush.lua [seeds] [classes] [first]
--   seeds: runs per family (default 20), classes: comma list (default
--   all nine), first: the first seed index (default 1): the runs play
--   seeds 1000 + 7919 * i for i = first .. first + seeds - 1. A faster
--   interpreter of the same language (luajit) plays the same runs.

local root = (arg and arg[0] or ""):match("^(.*)/tools/[^/]*$") or "."
local T = loadfile(root .. "/tests/lib.lua")(root)
local Balance, Sim, Content = T.Balance, T.Sim, T.ns.Content
local Rush = Content.rush

local seeds = tonumber(arg[1]) or 20
local classes = {}
for class in (arg[2] or table.concat(Content.classes, ",")):gmatch("[^,]+") do classes[#classes + 1] = class:upper() end
local first = tonumber(arg[3]) or 1

local total, totalWins = 0, 0
for _, class in ipairs(classes) do
  local set = assert(Rush.set(class), "no Rush for " .. class)
  local spec = Sim.compile(set)
  local names = T.classFile(class).options.families
  local ults = Rush.ultimates(spec)
  local wins, n, ticks, per = 0, 0, {}, {}
  for f = 1, 3 do
    local won = 0
    for i = first, first + seeds - 1 do
      local seed = 1000 + 7919 * i
      local r = Balance.play(Sim, class, "family" .. f, Rush.KEYSTONE, seed, Rush.header(spec, class, ults[f], seed),
        { names = names, place = true, ultFrom = 5, spec = spec })
      if r.status == "won" then
        won = won + 1
        ticks[#ticks + 1] = r.tick
      end
      n = n + 1
    end
    wins = wins + won
    per[f] = ("%s %3.0f%%"):format(names[f], 100 * won / seeds)
  end
  table.sort(ticks)
  total, totalWins = total + n, totalWins + wins
  print(("%-8s %3d%% enemies, wins %3.0f%% (%d/%d), %s; a win plays %.0f s"):format(class, Rush.SCALE_PCT[class],
    100 * wins / n, wins, n, table.concat(per, ", "), (ticks[math.ceil(#ticks / 2)] or 0) / Sim.TICK_RATE))
  io.stdout:flush()
end
print(("all      wins %.0f%% (%d/%d)"):format(100 * totalWins / total, totalWins, total))
