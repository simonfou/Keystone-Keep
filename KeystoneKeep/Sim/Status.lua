local addonName, ns = ...

-- Statuses on enemies over time: damage-over-time ticks and expiry. Each
-- entity keeps stDue, the next tick one of its statuses ticks or ends, so an
-- entity with nothing due costs one compare. Ticks never crit. Each tick
-- queues the damage-over-time triggers, then the death triggers of an
-- enemy it killed, which run once the entity's due statuses are done.

local Sim = ns.Sim
local World = Sim.World
local Defs = Sim.Defs
local Effect = Sim.Effect
local Trigger = Sim.Trigger

local Status = {}
Sim.Status = Status

-- Runs the due statuses of slot s. Returns false once s has died.
local function runSlot(world, s, tick)
  local st = world.st
  local specs = world.spec.statuses
  local stSpec, stEnd, stNext, stValue = st.spec, st.endAt, st.nextAt, st.value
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
        local died = stValue[k] > 0 and Effect.hurt(world, src, s, stValue[k], 0)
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
