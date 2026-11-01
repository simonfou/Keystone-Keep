local addonName, ns = ...

-- Enemies: each walks its ray straight at the tower, stops at its stop
-- distance and attacks the tower on its cooldown. A stunned enemy does
-- nothing; a rooted one cannot move but still attacks once in place; a slow
-- scales its speed.

local Sim = ns.Sim
local Int = Sim.Int
local World = Sim.World
local Effect = Sim.Effect
local floorDiv = Int.floorDiv
local bp = Int.bp

local Enemy = {}
Sim.Enemy = Enemy

-- Walks every live enemy in spawn order: move toward the tower, then attack
-- once in position. Stops as soon as the tower dies.
function Enemy.act(world)
  local ent = world.ent
  local order, alive, team = ent.order, ent.alive, ent.team
  local dist, stop, speed, dir, cd = ent.dist, ent.stop, ent.speed, ent.dir, ent.cd
  local ex, ey = ent.x, ent.y
  local stunUntil, rootUntil, slowUntil, slowBp = ent.stunUntil, ent.rootUntil, ent.slowUntil, ent.slowBp
  local UX, UY, UNIT = Int.UX, Int.UY, Int.UNIT
  local tick = world.tick
  local t = world.towerSlot
  local tx, ty = ex[t], ey[t]
  for i = 1, ent.orderN do
    local slot = order[i]
    if alive[slot] and team[slot] == World.TEAM_ENEMY and stunUntil[slot] <= tick then
      local d = dist[slot]
      if d > stop[slot] and rootUntil[slot] <= tick then
        local sp = speed[slot]
        if slowUntil[slot] > tick then sp = bp(sp, 10000 - slowBp[slot]) end
        d = d - sp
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
            World.pushEvent(world, "shot", ent.id[slot], ent.id[t], ex[slot], ey[slot], 0)
          end
          cd[slot] = ent.cooldown[slot] - 1
          if Effect.damage(world, slot, t, ent.damage[slot], 0) then return end
        end
      end
    end
  end
end
