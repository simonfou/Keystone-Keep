local addonName, ns = ...

-- Public simulation API. See the contract in each function's comment; the
-- presentation reads world fields directly and never writes them.

local Sim = ns.Sim
local Int = Sim.Int
local Rng = Sim.Rng
local World = Sim.World
local Step = Sim.Step
local Snapshot = Sim.Snapshot

local SUB = World.SUB
local INPUT_LIMIT = 2147483648

-- Content --------------------------------------------------------------------

local function hashValue(sink, v)
  local tv = type(v)
  if tv == "number" then
    sink:int(1)
    sink:int(v)
  elseif tv == "string" then
    sink:int(2)
    local n = string.len(v)
    sink:int(n)
    for i = 1, n do sink:int(string.byte(v, i)) end
  elseif tv == "table" then
    local keys, n = Int.sortedKeys(v)
    sink:int(3)
    sink:int(n)
    for i = 1, n do
      local k = keys[i]
      local item = v[k]
      if type(item) == "string" then error("content values must be integers", 0) end
      hashValue(sink, k)
      hashValue(sink, item)
    end
  else
    error("content holds a " .. tv, 0)
  end
end

-- Canonical hash of the simulation content: keys in byte order, integers
-- only. Presentation data (ns.Content.visual) is not part of it.
function Sim.contentHash(content)
  local sink = Snapshot.newHasher()
  hashValue(sink, content)
  return Snapshot.digest(sink)
end

local function need(t, key, lo, hi)
  local v = t[key]
  if not Int.isInt(v) or v < lo or v > hi then
    error("content field " .. key .. " out of range", 0)
  end
  return v
end

local function listCount(t)
  local n = 0
  while t[n + 1] ~= nil do n = n + 1 end
  return n
end

-- Converts content (arena units) into a read-only spec (1/256 units).
function Sim.compile(content)
  local spec = { hash = Sim.contentHash(content) }
  local rules = content.rules
  spec.armorK = need(rules, "armorK", 1, 100000)
  spec.spawnDist = need(rules, "spawnRadius", 1, 140) * SUB

  local t = content.tower
  spec.tower = {
    kind = need(t, "kind", 1, 100000),
    hp = need(t, "hp", 1, 1000000000),
    armor = need(t, "armor", 0, 100000),
    radius = need(t, "radius", 1, 50) * SUB,
    range = need(t, "range", 1, 140) * SUB,
    damage = need(t, "damage", 0, 1000000),
    cooldown = need(t, "cooldown", 1, 100000),
    x = need(t, "x", -100, 100) * SUB,
    y = need(t, "y", -100, 100) * SUB,
  }
  if spec.tower.range >= spec.spawnDist then error("tower range must stay inside the spawn ring", 0) end

  spec.enemies = {}
  spec.enemyN = listCount(content.enemies)
  for i = 1, spec.enemyN do
    local e = content.enemies[i]
    local es = {
      kind = need(e, "kind", 1, 100000),
      hp = need(e, "hp", 1, 1000000000),
      armor = need(e, "armor", 0, 100000),
      radius = need(e, "radius", 1, 50) * SUB,
      speed = need(e, "speed", 1, 25600),
      damage = need(e, "damage", 0, 1000000),
      cooldown = need(e, "cooldown", 1, 100000),
      range = need(e, "range", 0, 140) * SUB,
    }
    if es.range > spec.tower.range then error("an enemy outranges the tower", 0) end
    if es.kind == spec.tower.kind then error("duplicate content kind", 0) end
    for j = 1, i - 1 do
      if spec.enemies[j].kind == es.kind then error("duplicate content kind", 0) end
    end
    spec.enemies[i] = es
  end

  spec.waveN = listCount(content.waves)
  spec.waveAt = {}
  spec.groupN = 0
  spec.groupWave, spec.groupEnemy, spec.groupCount, spec.groupEvery, spec.groupAt = {}, {}, {}, {}, {}
  local last = 0
  for w = 1, spec.waveN do
    local wave = content.waves[w]
    local at = need(wave, "at", last, 10000000)
    last = at
    spec.waveAt[w] = at
    for g = 1, listCount(wave.groups) do
      local grp = wave.groups[g]
      local kind = need(grp, "enemy", 1, 100000)
      local e = 0
      for i = 1, spec.enemyN do
        if spec.enemies[i].kind == kind then e = i end
      end
      if e == 0 then error("wave group names an unknown enemy", 0) end
      local n = spec.groupN + 1
      spec.groupN = n
      spec.groupWave[n] = w
      spec.groupEnemy[n] = e
      spec.groupCount[n] = need(grp, "count", 1, 1000)
      spec.groupEvery[n] = need(grp, "every", 1, 100000)
      spec.groupAt[n] = at + need(grp, "delay", 0, 100000)
    end
  end
  return spec
end

-- Runs -----------------------------------------------------------------------

local function checkHeader(h)
  if type(h) ~= "table" then error("header must be a table", 3) end
  if not Int.isInt(h.seed) or h.seed < 1 or h.seed > 2147483646 then error("header seed out of range", 3) end
  if not Int.isInt(h.keystone) or h.keystone < 1 or h.keystone > 1000 then error("header keystone out of range", 3) end
  if type(h.class) ~= "string" or string.len(h.class) < 1 or string.len(h.class) > 32 then
    error("header class must be a short string", 3)
  end
  for i = 1, string.len(h.class) do
    local c = string.byte(h.class, i)
    if c < 32 or c > 126 then error("header class must be printable ASCII", 3) end
  end
end

-- header = { seed = 1 .. 2^31 - 2, keystone = 1, class = "TEST" }. The world
-- keeps a copy with fmt, sim and content added.
function Sim.newRun(header)
  checkHeader(header)
  local spec = Sim.compile(ns.Content.fixture)
  local h = {
    seed = header.seed, keystone = header.keystone, class = header.class,
    fmt = Sim.FMT, sim = Sim.SIM_VERSION, content = spec.hash,
  }
  local world = World.alloc(spec, h)
  Rng.addStream(world, Rng.COMBAT, 0)
  Rng.addStream(world, Rng.DRAFT, 0)
  Rng.addStream(world, Rng.AFFIX, 0)
  for w = 1, spec.waveN do Rng.addStream(world, Rng.SPAWN, w) end
  World.spawnTower(world)
  local sched = world.sched
  for g = 1, spec.groupN do
    sched.left[g] = spec.groupCount[g]
    sched.nextAt[g] = spec.groupAt[g]
    sched.remaining = sched.remaining + spec.groupCount[g]
  end
  return world
end

-- Advances one tick. Allocates nothing; a no-op unless status is "running".
function Sim.step(world)
  Step.run(world)
end

local function checkArg(v)
  if v == nil then return true end
  return Int.isInt(v) and v > -INPUT_LIMIT and v < INPUT_LIMIT
end

-- Queues an input for the start of the next tick and logs it with that tick.
-- Returns false when the run is over or the queue is full.
function Sim.queueInput(world, kind, a, b)
  local code = Step.INPUT_CODE[kind]
  if not code then error("unknown input kind", 2) end
  if not checkArg(a) or not checkArg(b) then error("input arguments must be integers or nil", 2) end
  if world.status ~= "running" then return false end
  local q = world.queue
  if q.n >= World.QUEUE_MAX then return false end
  local mask = 0
  if a ~= nil then mask = mask + 1 end
  if b ~= nil then mask = mask + 2 end
  local n = q.n + 1
  q.n = n
  q.kind[n] = code
  q.mask[n] = mask
  q.a[n] = a or 0
  q.b[n] = b or 0
  local log = world.inputLog
  local m = log.n + 1
  log.n = m
  log.tick[m] = world.tick
  log.kind[m] = kind
  log.mask[m] = mask
  log.a[m] = a
  log.b[m] = b
  return true
end

-- Marks a run whose step raised an error; the driver keeps its last good
-- snapshot.
function Sim.fault(world)
  world.status = "faulted"
end

function Sim.snapshot(world)
  return Snapshot.write(world)
end

function Sim.restore(s)
  return Snapshot.read(s, function(h)
    local spec = Sim.compile(ns.Content.fixture)
    if spec.hash ~= h.content then return nil, "snapshot made with other content" end
    return spec
  end)
end

function Sim.hash(world)
  return Snapshot.hash(world)
end

-- Calls fn(kind, a, b, x, y) for each pending event, oldest first, then
-- empties the buffer. fn must not step the world.
function Sim.drainEvents(world, fn)
  local ev = world.events
  local cap = World.EVENT_CAP
  local head, n = ev.head, ev.n
  ev.head = 1
  ev.n = 0
  for k = 0, n - 1 do
    local i = head + k
    if i > cap then i = i - cap end
    fn(ev.kind[i], ev.a[i], ev.b[i], ev.x[i], ev.y[i])
  end
end
