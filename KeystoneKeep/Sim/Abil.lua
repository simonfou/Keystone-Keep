local addonName, ns = ...

-- Ability rows. Every ability the keep side owns is one row: its spec, its
-- owner (slot and id), its rank and a cooldown accumulator in bp-ticks.
-- Each tick the accumulator drops by the owner's rate (10000 plus haste);
-- the ability is ready at 0 or below, and firing adds cooldown x 10000, so
-- the overshoot carries over and haste stays exact. A ready ability with no
-- target waits.

local Sim = ns.Sim
local Int = Sim.Int
local World = Sim.World
local Defs = Sim.Defs
local Mods = Sim.Mods
local Target = Sim.Target
local Effect = Sim.Effect
local bp = Int.bp

local Abil = {}
Sim.Abil = Abil

local BP = Defs.BP
local SUB = World.SUB

-- Adds an active row for ability spec index a, owned by slot owner, at
-- rank. Takes the first free row. Returns the row, or 0 when every row is
-- taken.
function Abil.add(world, a, owner, rank)
  local abl = world.abl
  local r = 0
  for i = abl.n, 1, -1 do
    if abl.state[i] == 0 then r = i end
  end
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
  abl.acc[r] = 0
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

local function rangeOf(world, as)
  local add = Mods.sum(world, Defs.M_RANGE, as.tags, as.school)
  return as.range + add * SUB
end

local function radiusOf(world, as)
  local add = Mods.sum(world, Defs.M_RADIUS, as.tags, as.school)
  if add == 0 then return as.radius end
  return bp(as.radius, BP + add)
end

local function fireStrike(world, r, as, o, ox, oy)
  local tgt = Target.pick(world, as, ox, oy, as.minRange, rangeOf(world, as))
  if tgt == 0 then return false end
  local ent = world.ent
  local ctx = Effect.prepare(world, r, BP)
  World.pushEvent(world, "shot", ent.id[o], ent.id[tgt], ox, oy, as.id)
  Effect.strike(world, ctx, tgt)
  return true
end

-- A first target from the selector, then up to jumps - 1 bounces, each to
-- the nearest enemy not hit yet within jumpRange of the last target, each
-- falloff bp weaker than the hit before it.
local function fireChain(world, r, as, o, ox, oy)
  local first = Target.pick(world, as, ox, oy, as.minRange, rangeOf(world, as))
  if first == 0 then return false end
  local ent = world.ent
  local ctx = Effect.prepare(world, r, BP)
  local chain = world.cache.chain
  World.pushEvent(world, "shot", ent.id[o], ent.id[first], ox, oy, as.id)
  Effect.strike(world, ctx, first)
  chain[1] = first
  local last = first
  for j = 2, as.jumps do
    local nxt = Target.nearest(world, ent.x[last], ent.y[last], 0, as.jumpRange, Defs.F_ANY, 0, chain, j - 1)
    if nxt == 0 then break end
    World.pushEvent(world, "arc", ent.id[last], ent.id[nxt], ent.x[last], ent.y[last], as.id)
    ctx.base = bp(ctx.base, BP - as.falloff)
    Effect.strike(world, ctx, nxt)
    chain[j] = nxt
    last = nxt
  end
  for j = 1, as.jumps do chain[j] = 0 end
  return true
end

-- Every enemy within the radius of the owner, up to the cap. Waits while
-- nobody is in the area.
local function fireArea(world, r, as, o, ox, oy)
  local out = world.cache.sel
  local radius = radiusOf(world, as)
  local n = Target.within(world, ox, oy, radius, as.cap, Defs.F_ANY, 0, out)
  if n == 0 then return false end
  local ctx = Effect.prepare(world, r, BP)
  World.pushEvent(world, "area", world.ent.id[o], as.id, ox, oy, radius)
  for i = 1, n do Effect.strike(world, ctx, out[i]) end
  return true
end

-- Every live enemy, in spawn order.
local function fireField(world, r, as, o, ox, oy)
  if world.enemyCount == 0 then return false end
  local ent = world.ent
  local ctx = Effect.prepare(world, r, BP)
  World.pushEvent(world, "area", ent.id[o], as.id, ox, oy, 0)
  local order, alive, team = ent.order, ent.alive, ent.team
  for i = 1, ent.orderN do
    local s = order[i]
    if alive[s] and team[s] == World.TEAM_ENEMY then Effect.strike(world, ctx, s) end
  end
  return true
end

local FIRE = {
  [Defs.ACT_STRIKE] = fireStrike,
  [Defs.ACT_CHAIN] = fireChain,
  [Defs.ACT_AREA] = fireArea,
  [Defs.ACT_FIELD] = fireField,
}

-- Fires row r now if it has a target. Returns true if it fired.
function Abil.fire(world, r)
  local abl = world.abl
  local as = world.spec.abilities[abl.spec[r]]
  local o = abl.owner[r]
  local ent = world.ent
  return FIRE[as.act](world, r, as, o, ent.x[o], ent.y[o])
end

-- Ticks every active row in row order and fires the ready ones.
function Abil.run(world)
  if world.cache.dirty then Abil.refresh(world) end
  local abl, ent = world.abl, world.ent
  local state, owner, ownerId, acc = abl.state, abl.owner, abl.ownerId, abl.acc
  local haste = world.cache.haste
  local specs = world.spec.abilities
  local alive, id = ent.alive, ent.id
  for r = 1, abl.n do
    if state[r] == World.ABL_ACTIVE then
      local o = owner[r]
      if alive[o] and id[o] == ownerId[r] then
        local a = acc[r]
        if a > 0 then a = a - haste[r] end
        if a <= 0 and Abil.fire(world, r) then
          a = a + specs[abl.spec[r]].cd * BP
        end
        acc[r] = a
        if world.status ~= "running" then return end
      end
    end
  end
end
