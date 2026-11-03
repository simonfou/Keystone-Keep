local addonName, ns = ...

-- Modifiers: flat rows of (stat, tag, school, value) gathered from every
-- source the run owns: the tower, its cards (a card's value counts once
-- per pick), live totems and active keep buffs. The
-- list is derived state: rebuilt from the saved state whenever a source
-- changes, never saved itself. A row from an ultimate buff is marked
-- limited, so a boss can get only a share of its boost (Effect.prepare).
-- A row with a counter counts its value once per point the counter holds
-- when the sum is read, so a gain or a spend needs no rebuild.

local Sim = ns.Sim
local Int = Sim.Int
local Defs = Sim.Defs
local hasBit = Int.hasBit

local Mods = {}
Sim.Mods = Mods

local function add(list, m, value, lim)
  local n = list.n + 1
  if n > Sim.World.MOD_MAX then error("too many modifiers", 0) end
  list.n = n
  list.stat[n] = m.stat
  list.tag[n] = m.tag
  list.school[n] = m.school
  list.value[n] = value
  list.lim[n] = lim
  list.ctr[n] = m.ctr
end

-- Rebuilds cache.mods, and the ultimate, rank-boost and cooldown-override
-- state of active buffs (cdUlt: the override in force is an ultimate
-- buff's), then the trigger chances that chance modifiers change.
function Mods.rebuild(world)
  local cache = world.cache
  local list = cache.mods
  for i = 1, list.n do
    list.stat[i] = 0
    list.tag[i] = 0
    list.school[i] = 0
    list.value[i] = 0
    list.lim[i] = 0
    list.ctr[i] = 0
  end
  list.n = 0
  local spec = world.spec
  local tower = spec.tower
  for i = 1, tower.modN do add(list, tower.mods[i], tower.mods[i].value, 0) end
  local picks = world.card.picks
  for c = 1, spec.cardN do
    local k = picks[c]
    if k > 0 then
      local card = spec.cards[c]
      for i = 1, card.modN do add(list, card.mods[i], card.mods[i].value * k, 0) end
    end
  end
  local elem, ent = world.elem, world.ent
  for e = 1, Defs.ELEMENTS do
    local s = elem.slot[e]
    if s > 0 and ent.alive[s] and ent.id[s] == elem.id[e] then
      local w = spec.wards[elem.spec[e]]
      for i = 1, w.modN do add(list, w.mods[i], w.mods[i].value, 0) end
    end
  end
  local buf = world.buf
  local buffs = spec.buffs
  local limited, rankTo, rankTag, cdTo, cdTag, cdUlt = false, 0, 0, 0, 0, false
  for r = 1, Sim.World.BUF_MAX do
    if buf.state[r] ~= 0 then
      local b = buffs[buf.spec[r]]
      local lim = b.ultimate
      for i = 1, b.modN do add(list, b.mods[i], b.mods[i].value, lim) end
      if lim == 1 then limited = true end
      if b.rankTo > rankTo then rankTo, rankTag = b.rankTo, b.rankTag end
      -- One override at a time: the shortest, with its own tag.
      if b.cdTo > 0 and (cdTo == 0 or b.cdTo < cdTo) then cdTo, cdTag, cdUlt = b.cdTo, b.cdTag, lim == 1 end
    end
  end
  cache.limited = limited
  cache.rankTo = rankTo
  cache.rankTag = rankTag
  cache.cdTo = cdTo
  cache.cdTag = cdTag
  cache.cdUlt = cdUlt
  cache.dirty = true
  -- A buff's chance modifiers reach the triggers while it is up.
  if spec.anyChance == 1 then Sim.Trigger.rechance(world) end
end

-- Sum of the stat over every modifier that applies to an ability with these
-- tags and school; with unlimitedOnly, without the rows of ultimate buffs.
local function sum(world, stat, tags, school, unlimitedOnly)
  local list = world.cache.mods
  local st, tg, sc, val, lim, ctr = list.stat, list.tag, list.school, list.value, list.lim, list.ctr
  local total = 0
  for i = 1, list.n do
    if st[i] == stat and not (unlimitedOnly and lim[i] == 1) then
      local t, s = tg[i], sc[i]
      if (t == 0 or hasBit(tags, t)) and (s == 0 or s == school) then
        local c = ctr[i]
        if c > 0 then
          total = total + val[i] * world.ctr.value[c]
        else
          total = total + val[i]
        end
      end
    end
  end
  return total
end

function Mods.sum(world, stat, tags, school)
  return sum(world, stat, tags, school, false)
end

function Mods.sumUnlimited(world, stat, tags, school)
  return sum(world, stat, tags, school, true)
end

local function rateOf(haste)
  local rate = Defs.BP + haste
  if rate < 1000 then rate = 1000 end
  return rate
end

-- Cooldown speed of an ability, in bp per tick (10000 = normal speed).
function Mods.rate(world, tags, school)
  return rateOf(sum(world, Defs.M_HASTE, tags, school, false))
end

-- The same without ultimate buffs.
function Mods.rateUnlimited(world, tags, school)
  return rateOf(sum(world, Defs.M_HASTE, tags, school, true))
end
