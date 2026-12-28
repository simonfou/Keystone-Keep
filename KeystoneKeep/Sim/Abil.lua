local addonName, ns = ...

-- Ability rows. Every ability the keep side owns is one row: its spec, its
-- owner (slot and id), its rank and a cooldown accumulator in bp-ticks.
-- Each tick the accumulator drops by the owner's rate (10000 plus haste);
-- the ability is ready at 0 or below, and firing adds cooldown x 10000, so
-- the overshoot carries over and haste stays exact. The cooldown is added
-- before the row fires, so a reset its own hit triggers makes it ready; a
-- buff's cooldown override shortens it while the buff is up. A ready
-- ability with no target, or whose gates fail, waits, unless its fallback
-- fires in its place. A passive row never fires on its own: only triggers
-- fire it. Nor does a timed fallback while its owner holds the row naming
-- it: it fires in that row's place. A manual row (the placeable, the
-- ultimate) counts its cooldown down but fires only on the player's
-- input. A refilling summon's cooldown runs only while its pets are
-- fewer than its cap. Rows tick in three passes: the early ones (prio below normal),
-- every normal one in row order, then the late ones; early and late by
-- prio, then row. A row with a cost fires only when its counter can pay,
-- and spends once its act is done; one with a health cost pays it from
-- the tower then, never below 1 health. The tower's action lane lets one of
-- its members fire at a time: a ready member waits while the lane is
-- closed, and its firing closes the lane for its busy time, or until its
-- target dies for a channel.

local Sim = ns.Sim
local Int = Sim.Int
local World = Sim.World
local Defs = Sim.Defs
local Mods = Sim.Mods
local Target = Sim.Target
local Effect = Sim.Effect
local Buff = Sim.Buff
local Trigger = Sim.Trigger
local bp = Int.bp

local Abil = {}
Sim.Abil = Abil

local BP = Defs.BP
local SUB = World.SUB
-- Modded radii stay between 0 and twice the arena's width; modded ranges
-- stay below the spawn ring.
local REACH_MAX = World.REACH
local hasBit = Int.hasBit
local PRIO_NORMAL = Defs.PRIO_NORMAL
local CHAIN_MAX = 16

-- Adds an active row for ability spec index a, owned by slot owner, at
-- rank, with its start delay. Takes the first free row; an ally never
-- takes one of the rows the tower may still need (spec.towerRows).
-- Returns the row, or 0 when no row is left for that owner.
function Abil.add(world, a, owner, rank)
  local abl = world.abl
  local t = world.towerSlot
  local r, used, mine = 0, 0, 0
  for i = abl.n, 1, -1 do
    if abl.state[i] == 0 then
      r = i
    else
      used = used + 1
      if abl.owner[i] == t then mine = mine + 1 end
    end
  end
  if owner ~= t and World.ABL_MAX - used <= world.spec.towerRows - mine then return 0 end
  if r == 0 then
    if abl.n >= World.ABL_MAX then return 0 end
    r = abl.n + 1
    abl.n = r
  end
  abl.state[r] = World.ABL_ACTIVE
  abl.spec[r] = a
  abl.owner[r] = owner
  abl.ownerId[r] = world.ent.id[owner]
  abl.rank[r] = rank
  abl.acc[r] = world.spec.abilities[a].delay * BP
  world.cache.dirty = true
  world.cache.passStale = true
  return r
end

-- Whether n enemies, those of list[1 .. n], meet the crowd gates of as: a
-- count from minTargets to maxTargets. With crowdElite, an elite or boss
-- among them passes too, and is needed when no count is set.
local function crowdIn(world, as, list, n)
  if as.crowdElite == 1 then
    local flags = world.ent.flags
    for i = 1, n do
      if flags[list[i]] > 0 then return true end
    end
    if as.minTargets == 0 and as.maxTargets < 0 then return false end
  end
  return n >= as.minTargets and (as.maxTargets < 0 or n <= as.maxTargets)
end

-- The tower health a firing of as costs: hpCostBp of the tower's maximum
-- health, or with hpCostOf of its current health.
local function hpCost(world, as)
  local ent, t = world.ent, world.towerSlot
  if as.hpCostOf == 1 then return bp(ent.hp[t], as.hpCostBp) end
  return bp(ent.maxHp[t], as.hpCostBp)
end

-- Whether the gates of as let it fire now from (x, y): its buffs, the
-- tower's health, what paying its health cost would leave of it, and the
-- crowd within crowdRadius, counted through the row's area filter (every
-- enemy for a row without one). Without an elite gate the count stops at
-- one past what the gates can tell apart.
local function gatesPass(world, as, x, y)
  if as.needBuff > 0 and not Buff.up(world, as.needBuff) then return false end
  if as.noBuff > 0 and Buff.left(world, as.noBuff) > as.buffLeft then return false end
  if as.noBuff2 > 0 and Buff.up(world, as.noBuff2) then return false end
  if as.hpBelow > 0 then
    local ent, t = world.ent, world.towerSlot
    if ent.hp[t] * BP > as.hpBelow * ent.maxHp[t] then return false end
  end
  if as.hpFloorBp > 0 then
    local ent, t = world.ent, world.towerSlot
    if (ent.hp[t] - hpCost(world, as)) * BP < as.hpFloorBp * ent.maxHp[t] then return false end
  end
  if as.crowdRadius > 0 then
    local cap = as.minTargets
    if as.maxTargets + 1 > cap then cap = as.maxTargets + 1 end
    if as.crowdElite == 1 then cap = World.MAX_ENT end
    local out = world.cache.sel
    local n = Target.within(world, x, y, as.crowdRadius, cap, as.areaFilter, as.areaParam, as.areaNomark,
      as.areaHold, out)
    return crowdIn(world, as, out, n)
  end
  return true
end

-- The row of ability spec a held by slot o (the same entity), or 0.
local function rowOn(world, a, o)
  local abl = world.abl
  local state, spec, owner, ownerId = abl.state, abl.spec, abl.owner, abl.ownerId
  local id = world.ent.id[o]
  for r = 1, abl.n do
    if state[r] ~= 0 and spec[r] == a and owner[r] == o and ownerId[r] == id then return r end
  end
  return 0
end

-- Recomputes each row's haste after a modifier source or the rows
-- changed, and which timed rows stand in for another row of their owner.
function Abil.refresh(world)
  local abl, cache = world.abl, world.cache
  local specs = world.spec.abilities
  local standIn = cache.standIn
  for r = 1, abl.n do
    standIn[r] = 0
    if abl.state[r] ~= 0 then
      local as = specs[abl.spec[r]]
      cache.haste[r] = Mods.rate(world, as.tags, as.school)
    else
      cache.haste[r] = 0
    end
  end
  if world.spec.anyStandIn == 1 then
    for r = 1, abl.n do
      if abl.state[r] ~= 0 then
        local e = specs[abl.spec[r]].orElse
        if e > 0 and specs[e].passive == 0 then
          local f = rowOn(world, e, abl.owner[r])
          if f > 0 then standIn[f] = 1 end
        end
      end
    end
  end
  cache.dirty = false
end

-- Range: arena units added, then a share added.
local function rangeOf(world, as)
  local add = Mods.sum(world, Defs.M_RANGE, as.tags, as.school)
  local pct = Mods.sum(world, Defs.M_RANGE_BP, as.tags, as.school)
  if add == 0 and pct == 0 then return as.range end
  local range = as.range + add * SUB
  if pct ~= 0 then range = bp(range, BP + pct) end
  return Int.clamp(range, 0, world.spec.spawnDist - SUB)
end

local function radiusOf(world, as, radius)
  local add = Mods.sum(world, Defs.M_RADIUS, as.tags, as.school)
  if add == 0 then return radius end
  return Int.clamp(bp(radius, BP + add), 0, REACH_MAX)
end

-- Falloff for the next chain hit: a hit that dealt damage never decays
-- below 1.
local function decay(v, falloff)
  if v <= 0 then return v end
  v = bp(v, BP - falloff)
  if v < 1 then v = 1 end
  return v
end

-- An Area's or a splash's cap with the cap modifiers that match it, 0 to
-- the world's size.
local function capOf(world, as)
  if world.spec.anyCap == 0 then return as.cap end
  return Int.clamp(as.cap + Mods.sum(world, Defs.M_CAP, as.tags, as.school), 0, World.MAX_ENT)
end

-- Whether a live enemy carries status p.
local function carried(world, p)
  local ent = world.ent
  local order, alive, team = ent.order, ent.alive, ent.team
  for i = 1, ent.orderN do
    local s = order[i]
    if alive[s] and team[s] == World.TEAM_ENEMY and Target.hasStatus(world, s, p) then return true end
  end
  return false
end

-- Each act below fires row r of spec as, owned by slot o at (ox, oy).
-- tgt is a forced first target (0: use the selector) and power scales the
-- ability's damage. Each returns whether it fired, then its first target
-- (0 for an area, a field or a buff).

-- One target; with a splash, then every other enemy within the splash
-- radius of it (past the cap, the nearest) at splashBp of the hit. A
-- strike whose status is unique waits while a live enemy carries it.
local function fireStrike(world, r, as, o, ox, oy, tgt, power)
  if as.unique == 1 and carried(world, as.status) then return false, 0 end
  if tgt == 0 then tgt = Target.pick(world, as, ox, oy, as.minRange, rangeOf(world, as)) end
  if tgt == 0 then return false, 0 end
  local ent = world.ent
  local ctx = Effect.prepare(world, r, power)
  local px, py = ent.x[tgt], ent.y[tgt]
  World.pushEvent(world, "shot", ent.id[o], ent.id[tgt], ox, oy, as.id)
  Effect.strike(world, ctx, tgt)
  if as.splash > 0 then
    local out = world.cache.sel
    local radius = radiusOf(world, as, as.splash)
    local n = Target.within(world, px, py, radius, World.MAX_ENT, Defs.F_ANY, 0, 0, 0, out)
    -- The first target is out of the list, whether it died or not.
    local k = 0
    for i = 1, n do
      if out[i] ~= tgt then
        k = k + 1
        out[k] = out[i]
      end
    end
    local cap = capOf(world, as)
    if k > cap then k = Target.keepNearest(world, out, k, px, py, cap) end
    if k > 0 then
      World.pushEvent(world, "area", ent.id[o], as.id, px, py, radius)
      ctx.base = bp(ctx.base, as.splashBp)
      ctx.bossBase = bp(ctx.bossBase, as.splashBp)
      for i = 1, k do Effect.strike(world, ctx, out[i]) end
    end
  end
  if as.pet > 0 then Sim.Ally.send(world, as.pet, tgt) end
  return true, tgt
end

-- A first target, then up to jumps - 1 bounces, each to the nearest enemy
-- not hit yet within jumpRange of the last target, each falloff bp weaker
-- than the hit before it.
-- With jumpCtr, jumpsPer more bounces per point that counter holds, up to
-- the chain list's length.
local function fireChain(world, r, as, o, ox, oy, first, power)
  if first == 0 then first = Target.pick(world, as, ox, oy, as.minRange, rangeOf(world, as)) end
  if first == 0 then return false, 0 end
  local ent = world.ent
  local ctx = Effect.prepare(world, r, power)
  local chain = world.cache.chain
  local jumps = as.jumps
  if as.jumpCtr > 0 then
    jumps = jumps + world.ctr.value[as.jumpCtr] * as.jumpsPer
    if jumps > CHAIN_MAX then jumps = CHAIN_MAX end
  end
  World.pushEvent(world, "shot", ent.id[o], ent.id[first], ox, oy, as.id)
  Effect.strike(world, ctx, first)
  chain[1] = first
  local last = first
  for j = 2, jumps do
    local nxt = Target.nearest(world, ent.x[last], ent.y[last], 0, as.jumpRange, Defs.F_ANY, 0, 0, 0, chain, j - 1)
    if nxt == 0 then break end
    World.pushEvent(world, "arc", ent.id[last], ent.id[nxt], ent.x[last], ent.y[last], as.id)
    ctx.base = decay(ctx.base, as.falloff)
    ctx.bossBase = decay(ctx.bossBase, as.falloff)
    Effect.strike(world, ctx, nxt)
    chain[j] = nxt
    last = nxt
  end
  for j = 1, jumps do chain[j] = 0 end
  return true, first
end

-- The enemies an Area of as centred on (x, y) with this radius takes,
-- in out[1 .. n]: those within it that pass its filter and stand at
-- least minRange from the centre (with minRangeOf, the radius of that
-- ability as its modifiers leave it). Returns n.
local function areaList(world, as, x, y, radius, out)
  local n = Target.within(world, x, y, radius, World.MAX_ENT, as.areaFilter, as.areaParam, as.areaNomark,
    as.areaHold, out)
  local inner = as.minRange
  if as.minRangeOf > 0 then
    local of = world.spec.abilities[as.minRangeOf]
    inner = radiusOf(world, of, of.radius)
  end
  if inner > 0 then n = Target.dropNear(world, out, n, x, y, inner) end
  return n
end

-- An Area on the allies: the tower (withTower) and the live pets, in
-- ally order, each scored by the enemies its area takes (0 when they
-- fail the Area's crowd gates). The allies best scores above 0, ties by
-- candidate order, each get the area, past the cap its nearest, with one
-- prepared hit and one area event each. Waits while none scores.
local function fireAllies(world, r, as, power)
  local ent, cache = world.ent, world.cache
  local cand, score, pick = cache.allyCand, cache.allyScore, cache.allyPick
  local n = 0
  if as.withTower == 1 then
    n = 1
    cand[1] = world.towerSlot
  end
  local ally, alive, role = cache.ally, ent.alive, ent.role
  for i = 1, cache.allyN do
    local s = ally[i]
    if alive[s] and role[s] == Defs.ROLE_PET then
      n = n + 1
      cand[n] = s
    end
  end
  local cap = capOf(world, as)
  if n == 0 or cap == 0 then return false, 0 end
  local out = cache.sel
  local radius = radiusOf(world, as, as.radius)
  for i = 1, n do
    local s = cand[i]
    local k = areaList(world, as, ent.x[s], ent.y[s], radius, out)
    if as.areaCrowd == 1 and k > 0 and not crowdIn(world, as, out, k) then k = 0 end
    score[i] = k
  end
  local m = 0
  for _ = 1, as.allies do
    local best = 0
    for i = 1, n do
      if score[i] > 0 and (best == 0 or score[i] > score[best]) then best = i end
    end
    if best == 0 then break end
    m = m + 1
    pick[m] = cand[best]
    score[best] = 0
  end
  for i = 1, n do
    cand[i] = 0
    score[i] = 0
  end
  if m == 0 then return false, 0 end
  for j = 1, m do
    local c = pick[j]
    pick[j] = 0
    local x, y = ent.x[c], ent.y[c]
    local k = areaList(world, as, x, y, radius, out)
    if k > cap then k = Target.keepNearest(world, out, k, x, y, cap) end
    if k > 0 then
      local ctx = Effect.prepare(world, r, power)
      World.pushEvent(world, "area", ent.id[c], as.id, x, y, radius)
      for i = 1, k do Effect.strike(world, ctx, out[i]) end
    end
  end
  return true, 0
end

-- Every enemy within the radius of the owner, of the live totem of the
-- ability's origin element, or of the entity a trigger aimed it at, that
-- passes the area filter and stands at least minRange from the centre
-- (with minRangeOf, the radius of that ability as its modifiers leave it);
-- past the cap, the nearest ones. Waits while nobody in the area passes,
-- or the totem or target is missing. An Area on the allies picks its
-- centres (fireAllies).
local function fireArea(world, r, as, o, ox, oy, tgt, power)
  if as.origin == Defs.ORIGIN_ALLY then return fireAllies(world, r, as, power) end
  if as.origin == Defs.ORIGIN_TARGET then
    if tgt == 0 then return false, 0 end
    ox, oy = world.ent.x[tgt], world.ent.y[tgt]
  elseif as.origin > 0 then
    local t = Sim.Ally.liveTotem(world, as.origin)
    if t == 0 then return false, 0 end
    o, ox, oy = t, world.ent.x[t], world.ent.y[t]
  end
  local out = world.cache.sel
  local radius = radiusOf(world, as, as.radius)
  local n = areaList(world, as, ox, oy, radius, out)
  if n == 0 then return false, 0 end
  if as.areaCrowd == 1 and not crowdIn(world, as, out, n) then return false, 0 end
  -- A cap of 0 hits nobody: the area waits.
  local cap = capOf(world, as)
  if cap == 0 then return false, 0 end
  if n > cap then n = Target.keepNearest(world, out, n, ox, oy, cap) end
  local ctx = Effect.prepare(world, r, power)
  World.pushEvent(world, "area", world.ent.id[o], as.id, ox, oy, radius)
  for i = 1, n do Effect.strike(world, ctx, out[i]) end
  return true, 0
end

-- Every live enemy, in spawn order. With an area filter, those that pass
-- it, and the field waits while none does.
local function fireField(world, r, as, o, ox, oy, tgt, power)
  if world.enemyCount == 0 then return false, 0 end
  local ent = world.ent
  local order, alive, team = ent.order, ent.alive, ent.team
  if as.areaAll == 0 then
    local out, n = world.cache.sel, 0
    local filter, param, nomark, hold = as.areaFilter, as.areaParam, as.areaNomark, as.areaHold
    for i = 1, ent.orderN do
      local s = order[i]
      if alive[s] and team[s] == World.TEAM_ENEMY and Target.passes(world, s, filter, param, nomark, hold) then
        n = n + 1
        out[n] = s
      end
    end
    if n == 0 then return false, 0 end
    local ctx = Effect.prepare(world, r, power)
    World.pushEvent(world, "area", ent.id[o], as.id, ox, oy, 0)
    for i = 1, n do Effect.strike(world, ctx, out[i]) end
    return true, 0
  end
  local ctx = Effect.prepare(world, r, power)
  World.pushEvent(world, "area", ent.id[o], as.id, ox, oy, 0)
  for i = 1, ent.orderN do
    local s = order[i]
    if alive[s] and team[s] == World.TEAM_ENEMY then Effect.strike(world, ctx, s) end
  end
  return true, 0
end

-- The casting enemy within range of (x, y) whose cast ends first, ties by
-- lower id; 0 when nobody in range casts.
local function castingTarget(world, x, y, range)
  local ent = world.ent
  local order, alive, castEnd, id = ent.order, ent.alive, ent.castEnd, ent.id
  local r2 = range * range
  local best, bestEnd, bestId = 0, 0, 0
  for i = 1, ent.orderN do
    local s = order[i]
    local e = castEnd[s]
    if e > 0 and alive[s] then
      local dx, dy = ent.x[s] - x, ent.y[s] - y
      if dx * dx + dy * dy <= r2 and (best == 0 or e < bestEnd or (e == bestEnd and id[s] < bestId)) then
        best, bestEnd, bestId = s, e, id[s]
      end
    end
  end
  return best
end

-- Cancels the cast that ends first, locks the caster out, then hits it.
local function fireInterrupt(world, r, as, o, ox, oy, tgt, power)
  if tgt == 0 then tgt = castingTarget(world, ox, oy, rangeOf(world, as)) end
  if tgt == 0 then return false, 0 end
  local ent = world.ent
  local ctx = Effect.prepare(world, r, power)
  World.pushEvent(world, "shot", ent.id[o], ent.id[tgt], ox, oy, as.id)
  if Effect.interruptCast(world, tgt, as.lockTicks) then
    World.pushEvent(world, "interrupt", ent.id[o], ent.id[tgt], ent.x[tgt], ent.y[tgt], as.id)
  end
  Effect.strike(world, ctx, tgt)
  return true, tgt
end

-- A keep buff, only while an enemy is alive unless the row is idle. A
-- shield holds at least its fill share of the cap it gets from this row
-- (Effect.shieldCap).
local function fireBuff(world, r, as, o, ox, oy, tgt, power)
  if world.enemyCount == 0 and as.idle == 0 then return false, 0 end
  World.pushEvent(world, "shot", world.ent.id[o], 0, ox, oy, as.id)
  local bs = world.spec.buffs[as.buff]
  if bs.shield == 1 then
    Buff.apply(world, as.buff, bp(Effect.shieldCap(world, r, as.buff), bs.shieldFill))
  else
    Buff.apply(world, as.buff)
  end
  return true, 0
end

-- The placeable fires only through Abil.place.
local function firePlace()
  return false, 0
end

-- Pets, only while an enemy is alive. With perUnit, count pets per whole
-- cost spent (one at least), up to petCap. A refill summons only the pets
-- its cap misses, at most count, and waits while none is missing.
local function fireSummon(world, r, as, o, ox, oy, tgt, power)
  if world.enemyCount == 0 then return false, 0 end
  local count = as.count
  if as.perUnit == 1 then
    local units = Int.floorDiv(world.cache.spent, as.cost)
    if units > 1 then count = count * units end
    if count > as.petCap then count = as.petCap end
  end
  if as.refill == 1 then
    local missing = as.petCap - Sim.Ally.petCount(world, as.pet)
    if missing <= 0 then return false, 0 end
    if count > missing then count = missing end
  end
  World.pushEvent(world, "shot", world.ent.id[o], 0, ox, oy, as.id)
  Sim.Ally.summon(world, r, as, ox, oy, count)
  return true, 0
end

-- Waits while the tower owns no totem.
local function fireTotems(world, r, as, o, ox, oy, tgt, power)
  local owned = false
  for e = 1, Defs.ELEMENTS do
    if world.elem.spec[e] > 0 then owned = true end
  end
  if not owned then return false, 0 end
  Sim.Ally.totems(world, r, as, power, radiusOf(world, as, as.radius))
  return true, 0
end

-- A ward at the enemy the selector picks (or the forced target), or
-- ahead of it (Ally.drop). Its first target is that enemy.
local function fireDrop(world, r, as, o, ox, oy, tgt, power)
  if tgt == 0 then tgt = Target.pick(world, as, ox, oy, as.minRange, rangeOf(world, as)) end
  if tgt == 0 then return false, 0 end
  local ent = world.ent
  World.pushEvent(world, "shot", ent.id[o], ent.id[tgt], ox, oy, as.id)
  Sim.Ally.drop(world, r, as, tgt)
  return true, tgt
end

local FIRE = {
  [Defs.ACT_STRIKE] = fireStrike,
  [Defs.ACT_CHAIN] = fireChain,
  [Defs.ACT_AREA] = fireArea,
  [Defs.ACT_FIELD] = fireField,
  [Defs.ACT_INTERRUPT] = fireInterrupt,
  [Defs.ACT_BUFF] = fireBuff,
  [Defs.ACT_PLACE] = firePlace,
  [Defs.ACT_SUMMON] = fireSummon,
  [Defs.ACT_TOTEMS] = fireTotems,
  [Defs.ACT_DROP] = fireDrop,
}

-- What a firing of as spends from its counter now, or -1 when it cannot
-- pay: the counter is under the cost or, with below, at or over that.
-- The cost modifiers shift cost and costMax alike (never below 0); above
-- the cost it spends whole costStep steps, up to costMax, or with
-- spendAll up to the counter's value, which no modifier shifts. Leaves
-- the spend in cache.spent and the points above the cost in cache.over.
local function costOf(world, as)
  local v = world.ctr.value[as.ctr]
  if as.below > 0 and v >= as.below then return -1 end
  local m = Mods.sum(world, Defs.M_COST, as.tags, as.school)
  local c, top = as.cost + m, as.costMax + m
  if as.spendAll == 1 then top = v end
  if c < 0 then c = 0 end
  if v < c then return -1 end
  if top > v then top = v end
  local over = 0
  if top > c then over = Int.floorDiv(top - c, as.costStep) * as.costStep end
  local cache = world.cache
  cache.spent = c + over
  cache.over = over
  return c + over
end

-- The tower pays the health cost of as: never below 1 health, through no
-- Armor or shield and with no trigger, as one hit event from itself.
local function payHp(world, as)
  local ent, t = world.ent, world.towerSlot
  local before = ent.hp[t]
  local hp = before - hpCost(world, as)
  if hp < 1 then hp = 1 end
  if hp >= before then return end
  ent.hp[t] = hp
  World.pushEvent(world, "hit", ent.id[t], ent.id[t], ent.x[t], ent.y[t], (before - hp) * 2)
end

-- Fires row r with a forced target (0: the selector), power in bp, as an
-- echo or not, at a trigger depth. Then queues the cast triggers aimed at
-- its first target, spends buff charges and its cost, pays its health
-- cost (with hpCostKill, only when its first target still stands),
-- empties the counter its hits added as stored power, and drains the
-- trigger queue, so gains the firing causes come after its spend. A row
-- whose owner died does nothing, and so does one whose gates fail or
-- that cannot pay, as with no target. A free firing (free 1: a cleave,
-- the same swing on a second target) keeps its gates but pays no cost,
-- no health, spends no points above it and no buff charge. Returns true
-- if it fired, then its first target (0 for none, an area, a field or a
-- buff).
function Abil.fireAt(world, r, tgt, power, echo, depth, free)
  local abl = world.abl
  local as = world.spec.abilities[abl.spec[r]]
  local o = abl.owner[r]
  local ent = world.ent
  if not ent.alive[o] or ent.id[o] ~= abl.ownerId[r] then return false, 0 end
  if as.gated == 1 and not gatesPass(world, as, ent.x[o], ent.y[o]) then return false, 0 end
  local cache = world.cache
  local spent = 0
  if as.ctr > 0 then
    if free == 1 then
      cache.spent, cache.over = 0, 0
    else
      spent = costOf(world, as)
      if spent < 0 then return false, 0 end
    end
  end
  cache.echo = echo
  cache.depth = depth
  local fired, first = FIRE[as.act](world, r, as, o, ent.x[o], ent.y[o], tgt, power)
  if fired then
    Trigger.emit(world, Defs.ON_CAST, r, 0, first, 0)
    if free ~= 1 then Buff.consume(world, as.tags) end
    if spent > 0 then Buff.spend(world, as.ctr, spent) end
    if as.hpCostBp > 0 and free ~= 1 and (as.hpCostKill == 0 or (first > 0 and ent.alive[first])) then
      payHp(world, as)
    end
    local c = as.addCounter
    if c > 0 and world.ctr.value[c] > 0 then
      world.ctr.value[c] = 0
      world.ctr.last[c] = world.tick
    end
  end
  cache.echo = 0
  cache.depth = 0
  Trigger.drain(world)
  return fired, first
end

-- Fires row r now if it has a target. Returns true if it fired, then its
-- first target.
function Abil.fire(world, r)
  return Abil.fireAt(world, r, 0, BP, 0, 0)
end

-- Player input: the placeable row r drops its ward at (x, y) if it is
-- ready. Returns true if it did.
function Abil.place(world, r, x, y)
  local abl = world.abl
  if abl.state[r] ~= World.ABL_ACTIVE or abl.acc[r] > 0 then return false end
  local as = world.spec.abilities[abl.spec[r]]
  Sim.Ally.place(world, r, x, y, rangeOf(world, as))
  abl.acc[r] = abl.acc[r] + as.cd * BP
  return true
end

-- Player input: fires the ultimate row r once per run. Returns true if it
-- fired.
function Abil.ultimate(world, r)
  local abl = world.abl
  if abl.state[r] ~= World.ABL_ACTIVE then return false end
  if not Abil.fireAt(world, r, 0, BP, 0, 0) then return false end
  abl.state[r] = World.ABL_SPENT
  return true
end

-- A lane member's firing closes the lane for busy ticks, hasted as row r
-- (at least 1), and tells the presentation which ability holds it. A
-- channel's target tgt (0: none) is kept by slot and id: its death ends
-- the channel at the next tick's start.
local function closeLane(world, r, busy, id, tgt)
  local tick = world.tick
  local at = tick + Int.floorDiv(busy * BP, world.cache.haste[r])
  if at <= tick then at = tick + 1 end
  world.laneAt = at
  local ent = world.ent
  world.laneTgt = tgt
  world.laneTgtId = tgt > 0 and ent.id[tgt] or 0
  local o = world.abl.owner[r]
  World.pushEvent(world, "lane", ent.id[o], id, ent.x[o], ent.y[o], at)
end

-- At a tick's start: a channel ends when its time is up, or early, with
-- a lane event for ability 0 opening the lane now, once its target is
-- dead or its slot holds another entity.
local function endChannel(world)
  local t = world.laneTgt
  local tick = world.tick
  if tick < world.laneAt then
    local ent = world.ent
    if ent.alive[t] and ent.id[t] == world.laneTgtId then return end
    world.laneAt = tick
    local o = world.towerSlot
    World.pushEvent(world, "lane", ent.id[o], 0, ent.x[o], ent.y[o], tick)
  end
  world.laneTgt = 0
  world.laneTgtId = 0
end

-- Row r of spec as is ready, its accumulator at a: adds its cooldown and
-- fires it. When it does not fire, its fallback (orElse) fires in its
-- place at depth 0 and the row keeps the cooldown; when neither fires,
-- the row keeps a and waits. A passive fallback fires at once; a timed
-- one only once its own row is ready, and then as a ready row of its own,
-- adding its own cooldown, so the pair keeps one tempo. A firing on an
-- ultimate buff's cooldown override whose first target is a boss gives
-- the row back what the override cut, unless the firing made the row
-- ready (a reset); a cut the firing caused still counts: a boss sees the
-- ability at its own pace. A lane member waits while the
-- lane is closed, its fallback with it; its firing, or its fallback's,
-- closes the lane: for the fallback's own busy time when the fallback is
-- a lane member itself (it closes the lane as it fires), else for the
-- member's. A channel's own firing holds the lane on its first target.
-- Returns whether a row fired.
local function fireReady(world, r, as, a)
  if as.lane == 1 and world.tick < world.laneAt then return false, 0 end
  local cache = world.cache
  local acc = world.abl.acc
  local cd, ult = as.cd, false
  if cache.cdTo > 0 and cache.cdTo < cd and hasBit(as.tags, cache.cdTag) then cd, ult = cache.cdTo, cache.cdUlt end
  local set = a + cd * BP
  acc[r] = set
  local fired, first = Abil.fire(world, r)
  local by, id = r, as.id
  local tgt = 0
  if fired and as.channel == 1 then tgt = first end
  if not fired and as.orElse > 0 then
    local e = rowOn(world, as.orElse, world.abl.owner[r])
    if e > 0 then
      local fs = world.spec.abilities[as.orElse]
      id = fs.id
      if fs.passive == 1 then
        fired, first = Abil.fire(world, e)
      elseif acc[e] <= 0 and world.abl.state[e] == World.ABL_ACTIVE then
        fired, first = fireReady(world, e, fs, acc[e])
        if fs.lane == 1 then by = 0 end
      end
    end
  end
  if not fired then
    acc[r] = a
    return false, 0
  end
  if ult and first > 0 and hasBit(world.ent.flags[first], Defs.FLAG_BOSS) and acc[r] > 0 then
    acc[r] = acc[r] + (as.cd - cd) * BP
  end
  if as.lane == 1 and by > 0 then closeLane(world, by, as.busy, id, tgt) end
  return fired, first
end

-- Whether a timed row of spec as counts its cooldown down: always, but a
-- refilling summon only while its pets are fewer than its cap.
local function cools(world, as)
  return as.refill == 0 or Sim.Ally.petCount(world, as.pet) < as.petCap
end

-- Ticks row r: an active, timed row whose owner stands and is no waiting
-- mine counts its cooldown down, and fires when it is ready, unless it
-- stands in for another row.
local function tickRow(world, r)
  local cache, abl, ent = world.cache, world.abl, world.ent
  if cache.dirty then Abil.refresh(world) end
  if abl.state[r] ~= World.ABL_ACTIVE then return end
  local o = abl.owner[r]
  local as = world.spec.abilities[abl.spec[r]]
  if as.passive == 0 and ent.alive[o] and ent.id[o] == abl.ownerId[r] and ent.wait[o] == 0 then
    local a = abl.acc[r]
    if a > 0 and cools(world, as) then a = a - cache.haste[r] end
    abl.acc[r] = a
    if a <= 0 and as.manual == 0 and cache.standIn[r] == 0 then fireReady(world, r, as, a) end
  end
end

-- Inserts row r of priority p into list[1 .. n], after every row of the
-- same or a lower priority. Returns the new length.
local function insertRow(world, list, n, r, p)
  local abl, specs = world.abl, world.spec.abilities
  local i = n
  while i > 0 and specs[abl.spec[list[i]]].prio > p do
    list[i + 1] = list[i]
    i = i - 1
  end
  list[i + 1] = r
  return n + 1
end

-- Rebuilds the early and late pass lists from the rows in use, each by
-- priority then row.
local function buildPasses(world)
  local abl, cache = world.abl, world.cache
  local specs = world.spec.abilities
  local early, late = cache.early, cache.late
  local ne, nl = 0, 0
  for r = 1, abl.n do
    if abl.state[r] ~= 0 then
      local p = specs[abl.spec[r]].prio
      if p < PRIO_NORMAL then
        ne = insertRow(world, early, ne, r, p)
      elseif p > PRIO_NORMAL then
        nl = insertRow(world, late, nl, r, p)
      end
    end
  end
  for i = ne + 1, cache.earlyN do early[i] = 0 end
  for i = nl + 1, cache.lateN do late[i] = 0 end
  cache.earlyN, cache.lateN = ne, nl
  cache.passStale = false
end

-- Ticks every active row and fires the ready ones: the early pass, then
-- the normal rows in row order, then the late pass; the rows of a mine
-- that waits hold. A row added during a pass joins the pass lists when
-- they are next rebuilt: before the late pass, else at the next tick's
-- start.
function Abil.run(world)
  local cache = world.cache
  if world.laneTgt > 0 then endChannel(world) end
  local passes = world.spec.anyPrio == 1
  if passes then
    if cache.passStale then buildPasses(world) end
    local early = cache.early
    for i = 1, cache.earlyN do
      tickRow(world, early[i])
      if world.status ~= "running" then return end
    end
  end
  local abl, ent = world.abl, world.ent
  local state, owner, ownerId, acc = abl.state, abl.owner, abl.ownerId, abl.acc
  local specs = world.spec.abilities
  local alive, id, wait = ent.alive, ent.id, ent.wait
  for r = 1, abl.n do
    if cache.dirty then Abil.refresh(world) end
    if state[r] == World.ABL_ACTIVE then
      local o = owner[r]
      local as = specs[abl.spec[r]]
      if as.passive == 0 and alive[o] and id[o] == ownerId[r] and wait[o] == 0
        and (not passes or as.prio == PRIO_NORMAL) then
        local a = acc[r]
        if a > 0 and (as.refill == 0 or cools(world, as)) then a = a - cache.haste[r] end
        acc[r] = a
        if a <= 0 and as.manual == 0 and cache.standIn[r] == 0 then fireReady(world, r, as, a) end
        if world.status ~= "running" then return end
      end
    end
  end
  if passes then
    if cache.passStale then buildPasses(world) end
    local late = cache.late
    for i = 1, cache.lateN do
      tickRow(world, late[i])
      if world.status ~= "running" then return end
    end
  end
end
