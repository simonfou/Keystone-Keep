local addonName, ns = ...

-- Statuses on enemies over time: damage-over-time ticks and expiry. Each
-- entity keeps stDue, the next tick one of its statuses ticks or ends, so an
-- entity with nothing due costs one compare. Ticks never crit. Each tick
-- queues the damage-over-time triggers, then the death triggers of an
-- enemy it killed, which run once the entity's due statuses are done.
--
-- A tick deals the entry's value once per stack (at most DAMAGE_CAP), and
-- a status that builds up then gains its growStacks; a pool's tick deals
-- its share of what is left, floor(left / ticks left), and its last tick
-- the rest. The carrier's damage taken scales it, and
-- the Armor its statuses take away is gone for it. A tick with leech (the
-- status's leechBp and the leech modifiers on its tags and school) heals
-- the tower that share of the health it removed.

local Sim = ns.Sim
local World = Sim.World
local Defs = Sim.Defs
local Effect = Sim.Effect
local Trigger = Sim.Trigger
local Tally = Sim.Tally
local Int = Sim.Int
local CAP = Defs.DAMAGE_CAP
local TAKEN_HITS = Defs.TAKEN_HITS

local Status = {}
Sim.Status = Status

-- Runs the due statuses of slot s. Returns false once s has died.
local function runSlot(world, s, tick)
  local st = world.st
  local specs = world.spec.statuses
  local stSpec, stEnd, stNext, stValue, stStacks = st.spec, st.endAt, st.nextAt, st.value, st.stacks
  local spec = world.spec
  local SLOTS = World.STATUS_SLOTS
  local base = (s - 1) * SLOTS
  local src = world.towerSlot
  local due = 0
  for k = base + 1, base + SLOTS do
    local p = stSpec[k]
    if p > 0 then
      local sp = specs[p]
      local nextAt = stNext[k]
      if sp.period > 0 and nextAt <= tick and nextAt <= stEnd[k] then
        stNext[k] = nextAt + sp.period
        local v = stValue[k]
        if sp.pool == 1 then
          -- Ticks left, this one included.
          local n = Int.floorDiv(stEnd[k] - nextAt, sp.period) + 1
          if n > 1 then v = Int.floorDiv(v, n) end
          stValue[k] = stValue[k] - v
        elseif sp.stackCap > 1 then
          local n = stStacks[k]
          v = v * n
          if v > CAP then v = CAP end
          -- A status that builds up gains its stacks after the tick.
          local grow = sp.growStacks
          if grow > 0 and n < sp.stackCap then
            n = n + grow
            if n > sp.stackCap then n = sp.stackCap end
            stStacks[k] = n
          end
        end
        local armor = nil
        if v > 0 then
          if spec.anyTaken == 1 then
            local taken = Effect.taken(world, s, sp.school, sp.tickTags, TAKEN_HITS)
            if taken ~= 0 then
              v = Int.bp(v, Defs.BP + taken)
              if v > CAP then v = CAP end
            end
          end
          if spec.anyArmorDown == 1 then armor = Effect.armorAfter(world, s, Effect.armorDown(world, s)) end
        end
        local died, removed = false, 0
        if v > 0 then
          died, removed = Effect.hurt(world, src, s, v, 0, armor)
          Tally.tick(world, k, p, removed)
        end
        if removed > 0 and spec.anyLeech == 1 then
          local leech = sp.leechBp + Sim.Mods.sum(world, Defs.M_LEECH, sp.tickTags, sp.school)
          if leech > 0 then Effect.healTower(world, Int.bp(removed, leech)) end
        end
        Trigger.emit(world, Defs.ON_DOT, 0, p, s, 0)
        if died then
          Effect.died(world, s)
          return false
        end
      end
      if stEnd[k] <= tick then
        stSpec[k] = 0
        stEnd[k] = 0
        stNext[k] = 0
        stValue[k] = 0
        stStacks[k] = 0
      else
        local d = stEnd[k]
        if sp.period > 0 and stNext[k] <= d then d = stNext[k] end
        if due == 0 or d < due then due = d end
      end
    end
  end
  world.ent.stDue[s] = due
  return true
end

-- Walks live enemies in spawn order and runs every status that is due.
function Status.run(world)
  local ent = world.ent
  local order, alive, stDue = ent.order, ent.alive, ent.stDue
  local tick = world.tick
  for i = 1, ent.orderN do
    local s = order[i]
    local due = stDue[s]
    if due > 0 and due <= tick and alive[s] then
      runSlot(world, s, tick)
      Trigger.drain(world)
      if world.status ~= "running" then return end
    end
  end
end
