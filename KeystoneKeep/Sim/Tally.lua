local addonName, ns = ...

-- The damage the tower's side removes from enemies, by wave, for the draft's
-- "share of your damage" line. It sits in world.cache: the simulation never
-- reads it and it is never saved or hashed, so a restored run starts it
-- again, from the next wave on.

local Sim = ns.Sim
local World, Int = Sim.World, Sim.Int

local Tally = {}
Sim.Tally = Tally

-- The waves a share reads; one more is kept, the one being fought.
Tally.WAVES = 3
local BUCKETS = Tally.WAVES + 1

local function zeros(n)
  local t = {}
  for i = 1, n do t[i] = 0 end
  return t
end

-- Sized once: nothing is allocated while a run steps.
function Tally.new(spec)
  local abilityN, statusN = spec.abilityN, spec.statusN
  local buckets = {}
  for i = 1, BUCKETS do
    buckets[i] = { wave = -1, total = 0, ability = zeros(abilityN), status = zeros(statusN) }
  end
  -- first: the first wave counted from its start. from: per status entry,
  -- the ability that put it there (0: not known).
  return { abilityN = abilityN, statusN = statusN, first = 1, buckets = buckets, from = zeros(World.MAX_ENT * World.STATUS_SLOTS) }
end

local function bucket(world)
  local wave, t = world.wave, world.cache.tally
  local b = t.buckets[Int.floorMod(wave, BUCKETS) + 1]
  if b.wave ~= wave then
    b.wave, b.total = wave, 0
    for i = 1, t.abilityN do b.ability[i] = 0 end
    for i = 1, t.statusN do b.status[i] = 0 end
  end
  return b
end

-- Every removal from an enemy.
function Tally.removed(world, amount)
  local b = bucket(world)
  b.total = b.total + amount
end

-- The part of it ability spec a's hit removed.
function Tally.hit(world, a, amount)
  local b = bucket(world)
  b.ability[a] = b.ability[a] + amount
end

-- The part of it a tick of status p in entry k removed: the ability's that
-- put it there, else the status's (a spread copy has no ability).
function Tally.tick(world, k, p, amount)
  local b = bucket(world)
  local a = world.cache.tally.from[k]
  if a > 0 then
    b.ability[a] = b.ability[a] + amount
  else
    b.status[p] = b.status[p] + amount
  end
end

-- The share, in percent, that the abilities and statuses of the two sets
-- removed over the last WAVES waves up to wave last, and how many waves
-- those are; nil before one of them was counted from its start.
function Tally.share(world, abilities, statuses, last)
  local t = world.cache.tally
  local low = last - Tally.WAVES + 1
  if low < t.first then low = t.first end
  local total, part = 0, 0
  for wave = low, last do
    local b = t.buckets[Int.floorMod(wave, BUCKETS) + 1]
    if b.wave == wave then
      total = total + b.total
      for a = 1, t.abilityN do
        if abilities[a] then part = part + b.ability[a] end
      end
      for p = 1, t.statusN do
        if statuses[p] then part = part + b.status[p] end
      end
    end
  end
  if total == 0 then return nil end
  local percent = Int.floorDiv(part * 200 + total, total * 2)
  if percent == 0 and part > 0 then percent = 1 end
  return percent, last - low + 1
end
