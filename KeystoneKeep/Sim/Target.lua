local addonName, ns = ...

-- Target queries over the enemy grid. Queries only read the world, but a
-- Random stage draws from the PICK stream; ties always go to the lower
-- spawn id, and lists come back in a fixed order (cells row by row, spawn
-- order within a cell), so every caller is deterministic. Distances are
-- centre to centre.

local Sim = ns.Sim
local Int = Sim.Int
local World = Sim.World
local Defs = Sim.Defs
local Rng = Sim.Rng
local floorDiv = Int.floorDiv
local hasBit = Int.hasBit

local Target = {}
Sim.Target = Target

local BP = Defs.BP
local F_ANY, F_ELITE, F_LACKS, F_MARK, F_NOMARK = Defs.F_ANY, Defs.F_ELITE, Defs.F_LACKS, Defs.F_MARK, Defs.F_NOMARK
local S_NEAREST, S_HPMAX, S_FARTHEST, S_HPMIN = Defs.S_NEAREST, Defs.S_HPMAX, Defs.S_FARTHEST, Defs.S_HPMIN
local S_HPLOW, S_RANDOM, S_DENSE = Defs.S_HPLOW, Defs.S_RANDOM, Defs.S_DENSE
local MARK_LOCAL_MAX = Defs.MARK_LOCAL_MAX
local MARK_HELD, MARK_STUNNED, MARK_LOW = Defs.MARK_HELD, Defs.MARK_STUNNED, Defs.MARK_LOW
local MARK_FROZEN, CTL_FROZEN = Defs.MARK_FROZEN, Defs.CTL_FROZEN
local MARK_CASTING, MARK_MELEE, MARK_BOSS, MARK_WALKING = Defs.MARK_CASTING, Defs.MARK_MELEE, Defs.MARK_BOSS, Defs.MARK_WALKING
local FLAG_BOSS = Defs.FLAG_BOSS
-- Health shares compare in 1/2^20 of the maximum: below 2^53 for any
-- health up to Defs.MAX_HP.
local SHARE = 1048576
-- S_MARKS ranks by entries first, then stacks (at most 600, below
-- MARKS_STACKS), then health (below 2^30).
local MARKS_WEIGHT = 1073741824
local MARKS_STACKS = 1024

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

-- Whether enemy slot s is on the move: not held or casting, with speed
-- left after its slow, and short of where it stops (on its ray, or from
-- the source of a taunt that holds it).
local function walking(world, s, tick)
  local ent = world.ent
  if ent.rootUntil[s] > tick or ent.stunUntil[s] > tick or ent.castEnd[s] > 0 then return false end
  local sp = ent.speed[s]
  if ent.slowUntil[s] > tick then sp = Int.bp(sp, BP - ent.slowBp[s]) end
  if sp <= 0 then return false end
  local stopD = ent.stop[s]
  if ent.seek[s] == 1 then
    local src = ent.tgtSlot[s]
    if src > 0 and ent.tgtEnd[s] > tick and ent.alive[src] and ent.id[src] == ent.tgtId[s] then
      if ent.range[s] > 0 then stopD = ent.range[s] else stopD = ent.radius[src] + ent.radius[s] end
    end
  end
  return ent.dist[s] > stopD
end

-- Whether enemy slot s carries the shared mark bit: its state now, or the
-- marks its spec was compiled with (creature type, a cast). FROZEN: a
-- stun that is a freeze.
local function sharedMark(world, s, bit)
  local ent, tick = world.ent, world.tick
  if bit == MARK_HELD then return ent.rootUntil[s] > tick or ent.stunUntil[s] > tick end
  if bit == MARK_STUNNED then return ent.stunUntil[s] > tick end
  if bit == MARK_FROZEN then return ent.stunUntil[s] > tick and hasBit(ent.ctlBits[s], CTL_FROZEN) end
  if bit == MARK_LOW then return ent.hp[s] * BP <= ent.maxHp[s] * world.spec.lowHpBp end
  if bit == MARK_CASTING then return ent.castEnd[s] > 0 end
  if bit == MARK_MELEE then return ent.range[s] == 0 end
  if bit == MARK_BOSS then return hasBit(ent.flags[s], FLAG_BOSS) end
  if bit == MARK_WALKING then return walking(world, s, tick) end
  return hasBit(world.spec.enemies[ent.spec[s]].marks, bit)
end

-- True when enemy slot s carries the mark bit: a shared one from its
-- state or spec, a class-local one from a status entry.
function Target.hasMark(world, s, bit)
  if bit > MARK_LOCAL_MAX then return sharedMark(world, s, bit) end
  local stSpec = world.st.spec
  local specs = world.spec.statuses
  local SLOTS = World.STATUS_SLOTS
  local base = (s - 1) * SLOTS
  for k = base + 1, base + SLOTS do
    local p = stSpec[k]
    if p > 0 and hasBit(specs[p].mark, bit) then return true end
  end
  return false
end

-- The status entries of slot s that carry the class-local mark bit, then
-- their stacks (an entry of a status that does not stack counts one).
function Target.markCount(world, s, bit)
  local stSpec, stacks = world.st.spec, world.st.stacks
  local specs = world.spec.statuses
  local SLOTS = World.STATUS_SLOTS
  local base = (s - 1) * SLOTS
  local n, m = 0, 0
  for k = base + 1, base + SLOTS do
    local p = stSpec[k]
    if p > 0 and hasBit(specs[p].mark, bit) then
      n = n + 1
      if specs[p].stackCap > 1 then m = m + stacks[k] else m = m + 1 end
    end
  end
  return n, m
end

-- The first enemy phase that control applied now holds: this tick's if
-- enemy s has not acted yet this tick, else the next tick's.
function Target.nextPhase(world, s)
  local tick = world.tick
  if world.cache.acted[s] == tick + 1 then return tick + 1 end
  return tick
end

-- Whether a root or stun applied to enemy s now would take: no boss, and
-- neither held nor immune at its next phase (as Effect.applyControl).
function Target.holdable(world, s)
  local ent = world.ent
  if hasBit(ent.flags[s], FLAG_BOSS) then return false end
  local t = Target.nextPhase(world, s)
  return ent.immuneUntil[s] <= t and ent.rootUntil[s] <= t and ent.stunUntil[s] <= t
end

-- Whether enemy slot s passes a stage's condition: its filter and param,
-- and with them, when set, the lack of the nomark bit and (hold 1) that
-- control would take on it.
local function passes(world, s, filter, param, nomark, hold)
  if nomark > 0 and Target.hasMark(world, s, nomark) then return false end
  if hold == 1 and not Target.holdable(world, s) then return false end
  if filter == F_ANY then return true end
  if filter == F_ELITE then return world.ent.flags[s] > 0 end
  if filter == F_LACKS then return not Target.hasStatus(world, s, param) end
  if filter == F_MARK then return Target.hasMark(world, s, param) end
  if filter == F_NOMARK then return not Target.hasMark(world, s, param) end
  return false
end
Target.passes = passes

-- Closest live enemy to (x, y) with rMin <= distance <= rMax that passes
-- the condition (filter, param, nomark, hold) and is not in
-- skip[1 .. skipN] (slots). Walks grid rings outward and stops once no
-- unseen cell can hold a closer enemy. Returns the slot, or 0.
function Target.nearest(world, x, y, rMin, rMax, filter, param, nomark, hold, skip, skipN)
  local ent, grid = world.ent, world.grid
  if grid.stale then World.rebuildGrid(world) end
  local N, CELL, HALF = World.GRID_N, World.GRID_CELL, World.ARENA_HALF
  local start, items = grid.start, grid.items
  local ex, ey, eid, alive = ent.x, ent.y, ent.id, ent.alive
  local cx = Int.clamp(floorDiv(x + HALF, CELL), 0, N - 1)
  local cy = Int.clamp(floorDiv(y + HALF, CELL), 0, N - 1)
  local max2, min2 = rMax * rMax, rMin * rMin
  local all = filter == F_ANY and nomark == 0 and hold == 0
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
                  local ok = all or passes(world, slot, filter, param, nomark, hold)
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
-- passes the condition (filter, param, nomark, hold), at most cap of them,
-- cells row by row and spawn order within a cell. Returns n.
function Target.within(world, x, y, radius, cap, filter, param, nomark, hold, out)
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
  local all = filter == F_ANY and nomark == 0 and hold == 0
  local n = 0
  for gy = gy0, gy1 do
    for gx = gx0, gx1 do
      local c = gy * N + gx + 1
      for k = start[c], start[c + 1] - 1 do
        local slot = items[k]
        if alive[slot] then
          local dx, dy = ex[slot] - x, ey[slot] - y
          if dx * dx + dy * dy <= r2 and (all or passes(world, slot, filter, param, nomark, hold)) then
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

-- Keeps the entries of list[1 .. n] at least rMin from (x, y), in order.
-- Returns the new length.
function Target.dropNear(world, list, n, x, y, rMin)
  local ent = world.ent
  local ex, ey = ent.x, ent.y
  local min2 = rMin * rMin
  local k = 0
  for i = 1, n do
    local s = list[i]
    local dx, dy = ex[s] - x, ey[s] - y
    if dx * dx + dy * dy >= min2 then
      k = k + 1
      list[k] = s
    end
  end
  return k
end

-- The enemy of list[1 .. n] nearest the centre of the grid cell that
-- holds the most of them (ties: the lower cell), ties by lower id.
local function dense(world, list, n)
  local count, cellOf = world.cache.cellN, world.grid.cellOf
  local cell, most = 0, 0
  for i = 1, n do
    local c = cellOf[list[i]]
    local k = count[c] + 1
    count[c] = k
    if k > most or (k == most and c < cell) then cell, most = c, k end
  end
  for i = 1, n do count[cellOf[list[i]]] = 0 end
  local N, CELL, HALF = World.GRID_N, World.GRID_CELL, World.ARENA_HALF
  local gy = floorDiv(cell - 1, N)
  local cx = (cell - 1 - gy * N) * CELL - HALF + floorDiv(CELL, 2)
  local cy = gy * CELL - HALF + floorDiv(CELL, 2)
  local ent = world.ent
  local best, bestD, bestId = 0, 0, 0
  for i = 1, n do
    local s = list[i]
    if cellOf[s] == cell then
      local dx, dy = ent.x[s] - cx, ent.y[s] - cy
      local d = dx * dx + dy * dy
      if best == 0 or d < bestD or (d == bestD and ent.id[s] < bestId) then best, bestD, bestId = s, d, ent.id[s] end
    end
  end
  return best
end

-- One selector stage with any score but Nearest, over the enemies within
-- [rMin, rMax] of (x, y) that pass its condition. Random draws once from
-- the PICK stream when two or more pass; Dense takes the fullest grid
-- cell; every other score keeps the highest key, ties by lower id.
-- Returns the slot, or 0.
local function scored(world, x, y, rMin, rMax, filter, param, nomark, hold, score)
  local out = world.cache.sel
  local n = Target.within(world, x, y, rMax, World.MAX_ENT, filter, param, nomark, hold, out)
  if rMin > 0 then n = Target.dropNear(world, out, n, x, y, rMin) end
  if n == 0 then return 0 end
  if score == S_RANDOM then
    if n == 1 then return out[1] end
    return out[Rng.below(world, world.cache.hPick, n) + 1]
  end
  if score == S_DENSE then return dense(world, out, n) end
  local ent = world.ent
  local hp, id = ent.hp, ent.id
  local best, bestKey, bestId = 0, 0, 0
  for i = 1, n do
    local s = out[i]
    local key
    if score == S_HPMAX then
      key = hp[s]
    elseif score == S_FARTHEST then
      local dx, dy = ent.x[s] - x, ent.y[s] - y
      key = dx * dx + dy * dy
    elseif score == S_HPMIN then
      key = -hp[s]
    elseif score == S_HPLOW then
      key = -floorDiv(hp[s] * SHARE, ent.maxHp[s])
    else
      local entries, stacks = Target.markCount(world, s, param)
      key = (entries * MARKS_STACKS + stacks) * MARKS_WEIGHT + hp[s]
    end
    if best == 0 or key > bestKey or (key == bestKey and id[s] < bestId) then
      best, bestKey, bestId = s, key, id[s]
    end
  end
  return best
end

-- Runs an ability's selector stages from (x, y) within [rMin, rMax].
-- as = the compiled ability spec, with selN stages in selFilter,
-- selScore, selParam, selNomark, selHold and selBuff; a stage whose buff
-- is not up is skipped.
function Target.pick(world, as, x, y, rMin, rMax)
  for k = 1, as.selN do
    local b = as.selBuff[k]
    if b == 0 or Sim.Buff.up(world, b) then
      local filter, score, param = as.selFilter[k], as.selScore[k], as.selParam[k]
      local nomark, hold = as.selNomark[k], as.selHold[k]
      local s
      if score == S_NEAREST then
        s = Target.nearest(world, x, y, rMin, rMax, filter, param, nomark, hold, nil, 0)
      else
        s = scored(world, x, y, rMin, rMax, filter, param, nomark, hold, score)
      end
      if s ~= 0 then return s end
    end
  end
  return 0
end
