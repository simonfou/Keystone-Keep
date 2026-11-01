local addonName, ns = ...

local Sim = ns.Sim
local Int = Sim.Int
local World = Sim.World
local floorDiv = Int.floorDiv

local Combat = {}
Sim.Combat = Combat

-- Damage taken after reduction DR = A / (A + K), rounded in favour of the
-- target, never below 1.
function Combat.reduce(amount, armor, k)
  if armor <= 0 then return amount end
  local taken = amount - floorDiv(amount * armor + armor + k - 1, armor + k)
  if taken < 1 then taken = 1 end
  return taken
end

-- Applies damage from slot src to slot tgt; returns true if tgt died.
function Combat.damage(world, src, tgt, amount)
  local ent = world.ent
  local taken = Combat.reduce(amount, ent.armor[tgt], world.spec.armorK)
  local hp = ent.hp[tgt] - taken
  local tx, ty = ent.x[tgt], ent.y[tgt]
  World.pushEvent(world, "hit", ent.id[src], ent.id[tgt], tx, ty)
  if hp > 0 then
    ent.hp[tgt] = hp
    return false
  end
  ent.hp[tgt] = 0
  ent.alive[tgt] = false
  World.pushEvent(world, "death", ent.id[tgt], ent.kind[tgt], tx, ty)
  if tgt == world.towerSlot then
    world.status = "lost"
  else
    world.enemyCount = world.enemyCount - 1
  end
  return true
end

-- Closest live enemy to (x, y) within range (centre to centre), ties broken
-- by the lower spawn id. Walks grid rings outward and stops once no unseen
-- cell can hold a closer enemy. Returns the slot, or 0.
function Combat.nearestEnemy(world, x, y, range)
  local ent, grid = world.ent, world.grid
  local N, CELL, HALF = World.GRID_N, World.GRID_CELL, World.ARENA_HALF
  local start, items = grid.start, grid.items
  local ex, ey, eid, alive = ent.x, ent.y, ent.id, ent.alive
  local cx = Int.clamp(floorDiv(x + HALF, CELL), 0, N - 1)
  local cy = Int.clamp(floorDiv(y + HALF, CELL), 0, N - 1)
  local range2 = range * range
  local best, bestD, bestId = 0, 0, 0
  local maxR = floorDiv(range + CELL - 1, CELL) + 1
  for r = 0, maxR do
    local y0, y1 = cy - r, cy + r
    for gy = y0, y1 do
      if gy >= 0 and gy < N then
        local edge = gy == y0 or gy == y1
        local gx = cx - r
        while gx <= cx + r do
          if gx >= 0 and gx < N then
            local c = gy * N + gx + 1
            for k = start[c], start[c + 1] - 1 do
              local slot = items[k]
              if alive[slot] then
                local dx, dy = ex[slot] - x, ey[slot] - y
                local d = dx * dx + dy * dy
                if d <= range2 and (best == 0 or d < bestD or (d == bestD and eid[slot] < bestId)) then
                  best, bestD, bestId = slot, d, eid[slot]
                end
              end
            end
          end
          if edge or r == 0 then
            gx = gx + 1
          else
            gx = gx + 2 * r
          end
        end
      end
    end
    -- Every cell outside rings 0..r lies at least r * CELL away.
    local reach = r * CELL
    if best ~= 0 and bestD < reach * reach then break end
    if reach > range then break end
  end
  return best
end

function Combat.towerAct(world)
  local ent = world.ent
  local t = world.towerSlot
  local cd = ent.cd[t]
  if cd > 0 then
    ent.cd[t] = cd - 1
    return
  end
  local target = Combat.nearestEnemy(world, ent.x[t], ent.y[t], ent.range[t])
  if target == 0 then return end
  World.pushEvent(world, "shot", ent.id[t], ent.id[target], ent.x[t], ent.y[t])
  Combat.damage(world, t, target, ent.damage[t])
  ent.cd[t] = ent.cooldown[t] - 1
end

-- Walks every live enemy in spawn order: move toward the tower, then attack
-- once in position. Stops as soon as the tower dies.
function Combat.enemiesAct(world)
  local ent = world.ent
  local order, alive, team = ent.order, ent.alive, ent.team
  local dist, stop, speed, dir, cd = ent.dist, ent.stop, ent.speed, ent.dir, ent.cd
  local ex, ey = ent.x, ent.y
  local UX, UY, UNIT = Int.UX, Int.UY, Int.UNIT
  local t = world.towerSlot
  local tx, ty = ex[t], ey[t]
  for i = 1, ent.orderN do
    local slot = order[i]
    if alive[slot] and team[slot] == World.TEAM_ENEMY then
      local d = dist[slot]
      if d > stop[slot] then
        d = d - speed[slot]
        if d < stop[slot] then d = stop[slot] end
        dist[slot] = d
        local k = dir[slot] + 1
        ex[slot] = tx + floorDiv(UX[k] * d, UNIT)
        ey[slot] = ty + floorDiv(UY[k] * d, UNIT)
      end
      if d <= stop[slot] then
        local c = cd[slot]
        if c > 0 then
          cd[slot] = c - 1
        else
          if ent.range[slot] > 0 then
            World.pushEvent(world, "shot", ent.id[slot], ent.id[t], ex[slot], ey[slot])
          end
          cd[slot] = ent.cooldown[slot] - 1
          if Combat.damage(world, slot, t, ent.damage[slot]) then return end
        end
      end
    end
  end
end
