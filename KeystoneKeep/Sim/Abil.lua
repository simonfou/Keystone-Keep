local addonName, ns = ...

-- Ability rows. Every ability the keep side owns is one row: its spec, its
-- owner (slot and id), its rank and a cooldown accumulator in bp-ticks.
-- Each tick the accumulator drops by the owner's rate (10000 plus haste);
-- the ability is ready at 0 or below, and firing adds cooldown x 10000, so
-- the overshoot carries over and haste stays exact. The cooldown is added
-- before the row fires, so a reset its own hit triggers makes it ready; a
-- buff's cooldown override shortens it while the buff is up. A ready
-- ability with no target waits. A passive row never fires on its own: only
-- triggers fire it. A manual row (the placeable, the ultimate) counts its
-- cooldown down but fires only on the player's input.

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
  return r
end

-- Recomputes each row's haste after a modifier source changed.
function Abil.refresh(world)
  local abl, cache = world.abl, world.cache
  local specs = world.spec.abilities
  for r = 1, abl.n do
    if abl.state[r] ~= 0 then
      local as = specs[abl.spec[r]]
      cache.haste[r] = Mods.rate(world, as.tags, as.school)
    else
      cache.haste[r] = 0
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

-- Each act below fires row r of spec as, owned by slot o at (ox, oy).
-- tgt is a forced first target (0: use the selector) and power scales the
-- ability's damage. Each returns whether it fired, then its first target
-- (0 for an area, a field or a buff).

-- One target; with a splash, then every other enemy within the splash
-- radius of it (past the cap, the nearest) at splashBp of the hit.
local function fireStrike(world, r, as, o, ox, oy, tgt, power)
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
    local n = Target.within(world, px, py, radius, World.MAX_ENT, Defs.F_ANY, 0, out)
    -- The first target is out of the list, whether it died or not.
    local k = 0
    for i = 1, n do
      if out[i] ~= tgt then
        k = k + 1
        out[k] = out[i]
      end
    end
    if k > as.cap then k = Target.keepNearest(world, out, k, px, py, as.cap) end
    if k > 0 then
      World.pushEvent(world, "area", ent.id[o], as.id, px, py, radius)
      ctx.base = bp(ctx.base, as.splashBp)
      ctx.bossBase = bp(ctx.bossBase, as.splashBp)
      for i = 1, k do Effect.strike(world, ctx, out[i]) end
    end
  end
  return true, tgt
end

-- A first target, then up to jumps - 1 bounces, each to the nearest enemy
-- not hit yet within jumpRange of the last target, each falloff bp weaker
-- than the hit before it.
local function fireChain(world, r, as, o, ox, oy, first, power)
  if first == 0 then first = Target.pick(world, as, ox, oy, as.minRange, rangeOf(world, as)) end
  if first == 0 then return false, 0 end
  local ent = world.ent
  local ctx = Effect.prepare(world, r, power)
  local chain = world.cache.chain
  World.pushEvent(world, "shot", ent.id[o], ent.id[first], ox, oy, as.id)
  Effect.strike(world, ctx, first)
  chain[1] = first
  local last = first
  for j = 2, as.jumps do
    local nxt = Target.nearest(world, ent.x[last], ent.y[last], 0, as.jumpRange, Defs.F_ANY, 0, chain, j - 1)
    if nxt == 0 then break end
    World.pushEvent(world, "arc", ent.id[last], ent.id[nxt], ent.x[last], ent.y[last], as.id)
    ctx.base = decay(ctx.base, as.falloff)
    ctx.bossBase = decay(ctx.bossBase, as.falloff)
    Effect.strike(world, ctx, nxt)
    chain[j] = nxt
    last = nxt
  end
  for j = 1, as.jumps do chain[j] = 0 end
  return true, first
end

-- Every enemy within the radius of the owner, of the live totem of the
-- ability's origin element, or of the entity a trigger aimed it at; past
-- the cap, the nearest ones. Waits while nobody is in the area or the
-- totem or target is missing.
local function fireArea(world, r, as, o, ox, oy, tgt, power)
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
  local n = Target.within(world, ox, oy, radius, World.MAX_ENT, Defs.F_ANY, 0, out)
  if n == 0 then return false, 0 end
  if n > as.cap then n = Target.keepNearest(world, out, n, ox, oy, as.cap) end
  local ctx = Effect.prepare(world, r, power)
  World.pushEvent(world, "area", world.ent.id[o], as.id, ox, oy, radius)
  for i = 1, n do Effect.strike(world, ctx, out[i]) end
  return true, 0
end

-- Every live enemy, in spawn order.
local function fireField(world, r, as, o, ox, oy, tgt, power)
  if world.enemyCount == 0 then return false, 0 end
  local ent = world.ent
  local ctx = Effect.prepare(world, r, power)
  World.pushEvent(world, "area", ent.id[o], as.id, ox, oy, 0)
  local order, alive, team = ent.order, ent.alive, ent.team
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

-- A keep buff, only while an enemy is alive.
local function fireBuff(world, r, as, o, ox, oy, tgt, power)
  if world.enemyCount == 0 then return false, 0 end
  World.pushEvent(world, "shot", world.ent.id[o], 0, ox, oy, as.id)
  Buff.apply(world, as.buff)
  return true, 0
end

-- The placeable fires only through Abil.place.
local function firePlace()
  return false, 0
end

-- Pets, only while an enemy is alive.
local function fireSummon(world, r, as, o, ox, oy, tgt, power)
  if world.enemyCount == 0 then return false, 0 end
  World.pushEvent(world, "shot", world.ent.id[o], 0, ox, oy, as.id)
  Sim.Ally.summon(world, r, as, ox, oy)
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
}

-- Fires row r with a forced target (0: the selector), power in bp, as an
-- echo or not, at a trigger depth. Then queues the cast triggers aimed at
-- its first target, spends buff charges and drains the trigger queue. A
-- row whose owner died does nothing. Returns true if it fired.
function Abil.fireAt(world, r, tgt, power, echo, depth)
  local abl = world.abl
  local as = world.spec.abilities[abl.spec[r]]
  local o = abl.owner[r]
  local ent = world.ent
  if not ent.alive[o] or ent.id[o] ~= abl.ownerId[r] then return false end
  local cache = world.cache
  cache.echo = echo
  cache.depth = depth
  local fired, first = FIRE[as.act](world, r, as, o, ent.x[o], ent.y[o], tgt, power)
  if fired then
    Trigger.emit(world, Defs.ON_CAST, r, 0, first)
    Buff.consume(world, as.tags)
  end
  cache.echo = 0
  cache.depth = 0
  Trigger.drain(world)
  return fired
end

-- Fires row r now if it has a target. Returns true if it fired.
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

-- Ticks every active row in row order and fires the ready ones; the rows
-- of a mine that waits hold.
function Abil.run(world)
  local cache = world.cache
  local abl, ent = world.abl, world.ent
  local state, owner, ownerId, acc = abl.state, abl.owner, abl.ownerId, abl.acc
  local specs = world.spec.abilities
  local alive, id, wait = ent.alive, ent.id, ent.wait
  for r = 1, abl.n do
    if cache.dirty then Abil.refresh(world) end
    if state[r] == World.ABL_ACTIVE then
      local o = owner[r]
      local as = specs[abl.spec[r]]
      if as.passive == 0 and alive[o] and id[o] == ownerId[r] and wait[o] == 0 then
        local a = acc[r]
        if a > 0 then a = a - cache.haste[r] end
        acc[r] = a
        if a <= 0 and as.manual == 0 then
          local cd = as.cd
          if cache.cdTo > 0 and cache.cdTo < cd and hasBit(as.tags, cache.cdTag) then cd = cache.cdTo end
          acc[r] = a + cd * BP
          if not Abil.fire(world, r) then acc[r] = a end
        end
        if world.status ~= "running" then return end
      end
    end
  end
end
