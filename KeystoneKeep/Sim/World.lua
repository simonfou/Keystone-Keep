local addonName, ns = ...

-- World layout. Every mutable value of a run lives in the world table, so
-- two runs (a live one and a replay) can share one Lua state. All arrays are
-- preallocated to their capacity: step() writes only to existing keys.

local Sim = ns.Sim
local Int = Sim.Int
local Rng = Sim.Rng
local floorDiv = Int.floorDiv
local UX, UY, UNIT = Int.UX, Int.UY, Int.UNIT

local World = {}
Sim.World = World

World.MAX_ENT = 1024
World.EVENT_CAP = 1024
World.QUEUE_MAX = 32
World.ARENA_HALF = 25600
World.SUB = 256
World.GRID_N = 16
World.GRID_CELL = 3200

World.TEAM_KEEP = 1
World.TEAM_ENEMY = 2

World.STATUS_CODE = { running = 1, lost = 2, won = 3, faulted = 4 }
World.STATUS_NAME = { "running", "lost", "won", "faulted" }

local function filled(n, v)
  local t = {}
  for i = 1, n do t[i] = v end
  return t
end

-- Entity fields that the snapshot stores, in schema order. "alive" is
-- stored separately as 0/1.
World.ENT_FIELDS = {
  "id", "kind", "team", "x", "y", "radius", "hp", "maxHp", "armor",
  "dist", "dir", "speed", "stop", "cd", "cooldown", "damage", "range", "spec",
}
World.ENT_FIELD_COUNT = 18

function World.alloc(spec, header)
  local MAX = World.MAX_ENT
  local ent = {
    count = 0, top = 0, freeN = 0, orderN = 0,
    free = filled(MAX, 0), order = filled(MAX, 0),
    alive = filled(MAX, false),
  }
  local fields = World.ENT_FIELDS
  for f = 1, World.ENT_FIELD_COUNT do ent[fields[f]] = filled(MAX, 0) end

  local cells = World.GRID_N * World.GRID_N
  local q = World.QUEUE_MAX
  local ecap = World.EVENT_CAP
  return {
    header = header,
    spec = spec,
    tick = 0,
    status = "running",
    wave = 0,
    arenaHalf = World.ARENA_HALF,
    nextId = 1,
    towerSlot = 0,
    enemyCount = 0,
    testSum = 0,
    testLast = 0,
    ent = ent,
    sched = { left = filled(spec.groupN, 0), nextAt = filled(spec.groupN, 0), remaining = 0 },
    rng = Rng.newState(),
    queue = { n = 0, kind = filled(q, 0), a = filled(q, 0), b = filled(q, 0), mask = filled(q, 0) },
    inputLog = { n = 0, tick = {}, kind = {}, mask = {}, a = {}, b = {} },
    -- Scratch rebuilt every tick; never saved or hashed.
    grid = {
      count = filled(cells, 0), start = filled(cells + 1, 0), fill = filled(cells, 0),
      items = filled(MAX, 0), cellOf = filled(MAX, 0),
    },
    -- Presentation events: a ring buffer, never read by the simulation.
    events = {
      head = 1, n = 0, dropped = 0,
      kind = filled(ecap, ""), a = filled(ecap, 0), b = filled(ecap, 0),
      x = filled(ecap, 0), y = filled(ecap, 0),
    },
  }
end

function World.pushEvent(world, kind, a, b, x, y)
  local ev = world.events
  local cap = World.EVENT_CAP
  local n = ev.n
  if n < cap then
    n = n + 1
    ev.n = n
  else
    local h = ev.head + 1
    if h > cap then h = 1 end
    ev.head = h
    ev.dropped = ev.dropped + 1
  end
  local i = ev.head + n - 1
  if i > cap then i = i - cap end
  ev.kind[i] = kind
  ev.a[i] = a
  ev.b[i] = b
  ev.x[i] = x
  ev.y[i] = y
end

-- Returns a free slot, or 0 when the world is full.
local function allocSlot(ent)
  local slot
  if ent.freeN > 0 then
    slot = ent.free[ent.freeN]
    ent.free[ent.freeN] = 0
    ent.freeN = ent.freeN - 1
  elseif ent.top < World.MAX_ENT then
    slot = ent.top + 1
    ent.top = slot
  else
    return 0
  end
  if slot > ent.count then ent.count = slot end
  local n = ent.orderN + 1
  ent.orderN = n
  ent.order[n] = slot
  ent.alive[slot] = true
  return slot
end

function World.spawnTower(world)
  local t = world.spec.tower
  local ent = world.ent
  local slot = allocSlot(ent)
  local id = world.nextId
  world.nextId = id + 1
  ent.id[slot] = id
  ent.kind[slot] = t.kind
  ent.team[slot] = World.TEAM_KEEP
  ent.x[slot] = t.x
  ent.y[slot] = t.y
  ent.radius[slot] = t.radius
  ent.hp[slot] = t.hp
  ent.maxHp[slot] = t.hp
  ent.armor[slot] = t.armor
  ent.dist[slot] = 0
  ent.dir[slot] = 0
  ent.speed[slot] = 0
  ent.stop[slot] = 0
  ent.cd[slot] = 0
  ent.cooldown[slot] = t.cooldown
  ent.damage[slot] = t.damage
  ent.range[slot] = t.range
  ent.spec[slot] = 0
  world.towerSlot = slot
  World.pushEvent(world, "spawn", id, t.kind, t.x, t.y)
  return slot
end

-- Places enemy spec e on the spawn ring in direction dir (0..255), walking
-- straight at the tower. Returns the slot, or 0 when the world is full.
function World.spawnEnemy(world, e, dir)
  local ent = world.ent
  local slot = allocSlot(ent)
  if slot == 0 then return 0 end
  local spec = world.spec
  local es = spec.enemies[e]
  local tower = world.towerSlot
  local tx, ty = ent.x[tower], ent.y[tower]
  local dist = spec.spawnDist
  local id = world.nextId
  world.nextId = id + 1
  local x = tx + floorDiv(UX[dir + 1] * dist, UNIT)
  local y = ty + floorDiv(UY[dir + 1] * dist, UNIT)
  ent.id[slot] = id
  ent.kind[slot] = es.kind
  ent.team[slot] = World.TEAM_ENEMY
  ent.x[slot] = x
  ent.y[slot] = y
  ent.radius[slot] = es.radius
  ent.hp[slot] = es.hp
  ent.maxHp[slot] = es.hp
  ent.armor[slot] = es.armor
  ent.dist[slot] = dist
  ent.dir[slot] = dir
  ent.speed[slot] = es.speed
  if es.range > 0 then
    ent.stop[slot] = es.range
  else
    ent.stop[slot] = ent.radius[tower] + es.radius
  end
  ent.cd[slot] = 0
  ent.cooldown[slot] = es.cooldown
  ent.damage[slot] = es.damage
  ent.range[slot] = es.range
  ent.spec[slot] = e
  world.enemyCount = world.enemyCount + 1
  World.pushEvent(world, "spawn", id, es.kind, x, y)
  return slot
end

-- Drops dead entities from the spawn-order list and frees their slots.
-- Runs at the end of a tick, so a slot freed this tick is reused next tick.
function World.compact(world)
  local ent = world.ent
  local order, alive = ent.order, ent.alive
  local n, kept = ent.orderN, 0
  for i = 1, n do
    local slot = order[i]
    if alive[slot] then
      kept = kept + 1
      order[kept] = slot
    else
      local f = ent.freeN + 1
      ent.freeN = f
      ent.free[f] = slot
    end
  end
  for i = kept + 1, n do order[i] = 0 end
  ent.orderN = kept
  local c = ent.count
  while c > 0 and not alive[c] do c = c - 1 end
  ent.count = c
end

-- Counting sort of live enemies into grid cells, in spawn order within a
-- cell. Positions are clamped into the arena for indexing only.
function World.rebuildGrid(world)
  local ent, grid = world.ent, world.grid
  local N, CELL, HALF = World.GRID_N, World.GRID_CELL, World.ARENA_HALF
  local cells = N * N
  local count, start, fill, items, cellOf = grid.count, grid.start, grid.fill, grid.items, grid.cellOf
  local order, alive, team, ex, ey = ent.order, ent.alive, ent.team, ent.x, ent.y
  for c = 1, cells do count[c] = 0 end
  local n = ent.orderN
  for i = 1, n do
    local slot = order[i]
    if alive[slot] and team[slot] == World.TEAM_ENEMY then
      local cx = Int.clamp(floorDiv(ex[slot] + HALF, CELL), 0, N - 1)
      local cy = Int.clamp(floorDiv(ey[slot] + HALF, CELL), 0, N - 1)
      local c = cy * N + cx + 1
      cellOf[slot] = c
      count[c] = count[c] + 1
    else
      cellOf[slot] = 0
    end
  end
  local acc = 1
  for c = 1, cells do
    start[c] = acc
    fill[c] = acc
    acc = acc + count[c]
  end
  start[cells + 1] = acc
  for i = 1, n do
    local slot = order[i]
    local c = cellOf[slot]
    if c > 0 then
      items[fill[c]] = slot
      fill[c] = fill[c] + 1
    end
  end
end
