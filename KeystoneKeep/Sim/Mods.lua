local addonName, ns = ...

-- Modifiers: flat rows of (stat, tag, school, value) gathered from every
-- source the run owns. The list is derived state: rebuilt from the saved
-- state whenever a source changes, never saved itself. Each row also keeps
-- its boss share in bp: a buff whose spec sets bossBp counts for that share
-- of its value against a boss.

local Sim = ns.Sim
local Int = Sim.Int
local Defs = Sim.Defs
local hasBit = Int.hasBit

local Mods = {}
Sim.Mods = Mods

local function add(list, m, boss)
  local n = list.n + 1
  if n > Sim.World.MOD_MAX then error("too many modifiers", 0) end
  list.n = n
  list.stat[n] = m.stat
  list.tag[n] = m.tag
  list.school[n] = m.school
  list.value[n] = m.value
  list.boss[n] = boss
end

-- Rebuilds cache.mods from the tower's own modifiers and those of every
-- active keep buff.
function Mods.rebuild(world)
  local cache = world.cache
  local list = cache.mods
  local BP = Defs.BP
  for i = 1, list.n do
    list.stat[i] = 0
    list.tag[i] = 0
    list.school[i] = 0
    list.value[i] = 0
    list.boss[i] = 0
  end
  list.n = 0
  local tower = world.spec.tower
  for i = 1, tower.modN do add(list, tower.mods[i], BP) end
  local buf = world.buf
  local buffs = world.spec.buffs
  for r = 1, Sim.World.BUF_MAX do
    if buf.state[r] ~= 0 then
      local b = buffs[buf.spec[r]]
      local boss = BP
      if b.bossBp > 0 then boss = b.bossBp end
      for i = 1, b.modN do add(list, b.mods[i], boss) end
    end
  end
  cache.dirty = true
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

-- The same sum against a boss: each value counts for its boss share.
function Mods.sumBoss(world, stat, tags, school)
  local list = world.cache.mods
  local st, tg, sc, val, boss = list.stat, list.tag, list.school, list.value, list.boss
  local total = 0
  for i = 1, list.n do
    if st[i] == stat then
      local t, s = tg[i], sc[i]
      if (t == 0 or hasBit(tags, t)) and (s == 0 or s == school) then
        total = total + Int.bp(val[i], boss[i])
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
