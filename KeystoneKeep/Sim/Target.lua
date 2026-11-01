local addonName, ns = ...

-- Target queries over the enemy grid. Queries only read the world; ties
-- always go to the lower spawn id, and lists come back in a fixed order
-- (cells row by row, spawn order within a cell), so every caller is
-- deterministic. Distances are centre to centre.

local Sim = ns.Sim
local Int = Sim.Int
local World = Sim.World
local Defs = Sim.Defs
local floorDiv = Int.floorDiv
local hasBit = Int.hasBit

local Target = {}
Sim.Target = Target

local F_ANY, F_ELITE, F_LACKS, F_MARK = Defs.F_ANY, Defs.F_ELITE, Defs.F_LACKS, Defs.F_MARK
local S_NEAREST, S_HPMAX = Defs.S_NEAREST, Defs.S_HPMAX

-- True when slot s carries status spec index p.
function Target.hasStatus(world, s, p)
  local spec = world.st.spec
  local SLOTS = World.STATUS_SLOTS
  local base = (s - 1) * SLOTS
  for k = base + 1, base + SLOTS do
    if spec[k] == p then return true end
  end
  return false
end

-- True when slot s carries a status with any of the mark bits.
function Target.hasMark(world, s, bits)
  local stSpec = world.st.spec
  local specs = world.spec.statuses
  local SLOTS = World.STATUS_SLOTS
  local base = (s - 1) * SLOTS
  for k = base + 1, base + SLOTS do
    local p = stSpec[k]
    if p > 0 and Int.hasBit(specs[p].mark, bits) then return true end
  end
  return false
end

local function passes(world, s, filter, param)
  if filter == F_ANY then return true end
  if filter == F_ELITE then return world.ent.flags[s] > 0 end
  if filter == F_LACKS then return not Target.hasStatus(world, s, param) end
  if filter == F_MARK then return Target.hasMark(world, s, param) end
  return false
end
Target.passes = passes

-- Closest live enemy to (x, y) with rMin <= distance <= rMax that passes
-- the filter and is not in skip[1 .. skipN] (slots). Walks grid rings
-- outward and stops once no unseen cell can hold a closer enemy.
-- Returns the slot, or 0.
function Target.nearest(world, x, y, rMin, rMax, filter, param, skip, skipN)
  local ent, grid = world.ent, world.grid
  if grid.stale then World.rebuildGrid(world) end
  local N, CELL, HALF = World.GRID_N, World.GRID_CELL, World.ARENA_HALF
  local start, items = grid.start, grid.items
  local ex, ey, eid, alive = ent.x, ent.y, ent.id, ent.alive
  local cx = Int.clamp(floorDiv(x + HALF, CELL), 0, N - 1)
  local cy = Int.clamp(floorDiv(y + HALF, CELL), 0, N - 1)
  local max2, min2 = rMax * rMax, rMin * rMin
  local best, bestD, bestId = 0, 0, 0
  local maxR = floorDiv(rMax + CELL - 1, CELL) + 1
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
                if d <= max2 and d >= min2 and (best == 0 or d < bestD or (d == bestD and eid[slot] < bestId)) then
                  local ok = filter == F_ANY or passes(world, slot, filter, param)
                  if ok and skipN > 0 then
                    for j = 1, skipN do
                      if skip[j] == slot then ok = false end
                    end
                  end
                  if ok then best, bestD, bestId = slot, d, eid[slot] end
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
    if reach > rMax then break end
  end
  return best
end

-- Writes into out[1 .. n] every live enemy within radius of (x, y) that
-- passes the filter, at most cap of them, cells row by row and spawn order
-- within a cell. Returns n.
function Target.within(world, x, y, radius, cap, filter, param, out)
  local ent, grid = world.ent, world.grid
  if grid.stale then World.rebuildGrid(world) end
  local N, CELL, HALF = World.GRID_N, World.GRID_CELL, World.ARENA_HALF
  local start, items = grid.start, grid.items
  local ex, ey, alive = ent.x, ent.y, ent.alive
  local gx0 = Int.clamp(floorDiv(x - radius + HALF, CELL), 0, N - 1)
  local gx1 = Int.clamp(floorDiv(x + radius + HALF, CELL), 0, N - 1)
  local gy0 = Int.clamp(floorDiv(y - radius + HALF, CELL), 0, N - 1)
  local gy1 = Int.clamp(floorDiv(y + radius + HALF, CELL), 0, N - 1)
  local r2 = radius * radius
  local n = 0
  for gy = gy0, gy1 do
    for gx = gx0, gx1 do
      local c = gy * N + gx + 1
      for k = start[c], start[c + 1] - 1 do
        local slot = items[k]
        if alive[slot] then
          local dx, dy = ex[slot] - x, ey[slot] - y
          if dx * dx + dy * dy <= r2 and (filter == F_ANY or passes(world, slot, filter, param)) then
            n = n + 1
            out[n] = slot
            if n >= cap then return n end
          end
        end
      end
    end
  end
  return n
end

-- Reorders list[1 .. n] so its first cap entries are the cap nearest to
-- (x, y), nearest first, ties by lower id. Returns cap.
function Target.keepNearest(world, list, n, x, y, cap)
  local ent = world.ent
  local ex, ey, id = ent.x, ent.y, ent.id
  for i = 1, cap do
    local best = i
    local bs = list[i]
    local bdx, bdy = ex[bs] - x, ey[bs] - y
    local bd = bdx * bdx + bdy * bdy
    for j = i + 1, n do
      local s = list[j]
      local dx, dy = ex[s] - x, ey[s] - y
      local d = dx * dx + dy * dy
      if d < bd or (d == bd and id[s] < id[bs]) then best, bs, bd = j, s, d end
    end
    list[best] = list[i]
    list[i] = bs
  end
  return cap
end

-- One selector stage that scores by most health: highest hp, ties by
-- lower id. Returns the slot, or 0.
local function hpMax(world, x, y, rMin, rMax, filter, param)
  local out = world.cache.sel
  local n = Target.within(world, x, y, rMax, World.MAX_ENT, filter, param, out)
  local ent = world.ent
  local min2 = rMin * rMin
  local best, bestHp, bestId = 0, 0, 0
  for i = 1, n do
    local s = out[i]
    local dx, dy = ent.x[s] - x, ent.y[s] - y
    if dx * dx + dy * dy >= min2 then
      local hp, id = ent.hp[s], ent.id[s]
      if best == 0 or hp > bestHp or (hp == bestHp and id < bestId) then
        best, bestHp, bestId = s, hp, id
      end
    end
  end
  return best
end

-- Runs an ability's selector stages from (x, y) within [rMin, rMax].
-- as = the compiled ability spec, with selN stages in selFilter,
-- selScore and selParam.
function Target.pick(world, as, x, y, rMin, rMax)
  for k = 1, as.selN do
    local filter, score, param = as.selFilter[k], as.selScore[k], as.selParam[k]
    local s = 0
    if score == S_NEAREST then
      s = Target.nearest(world, x, y, rMin, rMax, filter, param, nil, 0)
    elseif score == S_HPMAX then
      s = hpMax(world, x, y, rMin, rMax, filter, param)
    end
    if s ~= 0 then return s end
  end
  return 0
end
