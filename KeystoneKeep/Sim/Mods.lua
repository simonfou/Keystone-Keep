local addonName, ns = ...

-- Modifiers: flat rows of (stat, tag, school, value) gathered from every
-- source the run owns. The list is derived state: rebuilt from the saved
-- state whenever a source changes, never saved itself.

local Sim = ns.Sim
local Int = Sim.Int
local Defs = Sim.Defs
local hasBit = Int.hasBit

local Mods = {}
Sim.Mods = Mods

local function add(list, m)
  local n = list.n + 1
  if n > Sim.World.MOD_MAX then error("too many modifiers", 0) end
  list.n = n
  list.stat[n] = m.stat
  list.tag[n] = m.tag
  list.school[n] = m.school
  list.value[n] = m.value
end

-- Rebuilds cache.mods from the tower's own modifiers.
function Mods.rebuild(world)
  local list = world.cache.mods
  for i = 1, list.n do
    list.stat[i] = 0
    list.tag[i] = 0
    list.school[i] = 0
    list.value[i] = 0
  end
  list.n = 0
  local tower = world.spec.tower
  for i = 1, tower.modN do add(list, tower.mods[i]) end
  world.cache.dirty = true
end

-- Sum of the stat over every modifier that applies to an ability with these
-- tags and school.
function Mods.sum(world, stat, tags, school)
  local list = world.cache.mods
  local st, tg, sc, val = list.stat, list.tag, list.school, list.value
  local total = 0
  for i = 1, list.n do
    if st[i] == stat then
      local t, s = tg[i], sc[i]
      if (t == 0 or hasBit(tags, t)) and (s == 0 or s == school) then
        total = total + val[i]
      end
    end
  end
  return total
end

-- Cooldown speed of an ability, in bp per tick (10000 = normal speed).
function Mods.rate(world, tags, school)
  local rate = Defs.BP + Mods.sum(world, Defs.M_HASTE, tags, school)
  if rate < 1000 then rate = 1000 end
  return rate
end
