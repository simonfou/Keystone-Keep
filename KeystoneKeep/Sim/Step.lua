local addonName, ns = ...

local Sim = ns.Sim
local Int = Sim.Int
local Defs = Sim.Defs
local Rng = Sim.Rng
local World = Sim.World
local Status = Sim.Status
local Enemy = Sim.Enemy
local Abil = Sim.Abil
local Buff = Sim.Buff
local Trigger = Sim.Trigger
local Ally = Sim.Ally
local Draft = Sim.Draft

local Step = {}
Sim.Step = Step

-- Input kinds: the name is what the presentation passes, the code is what the
-- snapshot stores. Codes are never reused.
--   place x y: drop the placeable at (x, y), in 1/256 arena units
--   ult: fire the ultimate
--   pick i: take offer i of the open draft (0: Skip)
Step.INPUT_CODE = { test = 1, place = 2, ult = 3, pick = 4 }
Step.INPUT_NAME = { "test", "place", "ult", "pick" }
Step.INPUT_KINDS = 4

local TEST_MOD = 2147483647

local function applyInput(world, code, a, b)
  if code == 1 then
    world.testSum = Int.floorMod(world.testSum * 31 + a + 7 * b, TEST_MOD)
    world.testLast = b
  elseif code == 2 then
    local p = world.spec.tower.placeable
    local r = 0
    if p > 0 then r = Trigger.rowOf(world, p) end
    if r > 0 then Abil.place(world, r, a, b) end
  elseif code == 3 then
    local u = world.cache.ultimate
    local r = 0
    if u > 0 then r = Trigger.rowOf(world, u) end
    if r > 0 then Abil.ultimate(world, r) end
  elseif code == 4 then
    Draft.pick(world, a)
  end
end

local function applyQueue(world)
  local q = world.queue
  for i = 1, q.n do
    applyInput(world, q.kind[i], q.a[i], q.b[i])
    q.kind[i] = 0
    q.a[i] = 0
    q.b[i] = 0
    q.mask[i] = 0
  end
  q.n = 0
end

-- Each wave draws from its own SPAWN substream, one draw per enemy, so
-- nothing the build does can change which enemies a wave sends or where.
-- A wave start scales the counters that keep a share across waves and
-- grows the slots whose ward grows, then runs the wave-start triggers,
-- before the wave's spawns.
local function runSchedule(world)
  local spec, sched = world.spec, world.sched
  local tick = world.tick
  local started = false
  while world.wave < spec.waveN and spec.waveAt[world.wave + 1] - world.shift <= tick do
    world.wave = world.wave + 1
    if spec.anyWaveBp == 1 then Buff.waveStart(world) end
    if spec.anyGrow == 1 then Ally.grow(world) end
    Trigger.emit(world, Defs.ON_WAVE, 0, 0, 0, 0)
    started = true
  end
  if started then Trigger.drain(world) end
  if sched.remaining == 0 then return end
  local left, nextAt = sched.left, sched.nextAt
  for g = 1, spec.groupN do
    while left[g] > 0 and nextAt[g] <= tick do
      -- A full world holds the spawn, and its draw, until a slot frees.
      if not World.hasRoom(world) then return end
      local h = Rng.find(world, Rng.SPAWN, spec.groupWave[g])
      local dir = Rng.below(world, h, 256)
      World.spawnEnemy(world, spec.groupEnemy[g], dir, nil, spec.waveScale[spec.groupWave[g]])
      left[g] = left[g] - 1
      nextAt[g] = nextAt[g] + spec.groupEvery[g]
      sched.remaining = sched.remaining - 1
    end
  end
end

-- A wave cleared early pulls the schedule forward: once every enemy of the
-- waves so far has spawned and none is left, the next wave starts with the
-- next tick, and every spawn still to come moves as much earlier.
local function clearEarly(world)
  local spec, sched = world.spec, world.sched
  local k = world.wave
  if k < 1 or k >= spec.waveN or world.enemyCount > 0 then return end
  local d = spec.waveAt[k + 1] - world.shift - world.tick
  if d <= 0 then return end
  local left = sched.left
  for g = 1, spec.groupN do
    if left[g] > 0 and spec.groupWave[g] <= k then return end
  end
  world.shift = world.shift + d
  local nextAt = sched.nextAt
  for g = 1, spec.groupN do
    if left[g] > 0 then nextAt[g] = nextAt[g] - d end
  end
end

-- Whether the run is won: every enemy spawned and dead, or, with a boss in
-- the last wave, that wave's bosses all spawned and dead.
local function won(world)
  local spec, sched = world.spec, world.sched
  if sched.remaining == 0 and world.enemyCount == 0 then return true end
  if spec.bossGroupN == 0 or world.cache.bossN > 0 then return false end
  for i = 1, spec.bossGroupN do
    if sched.left[spec.bossGroups[i]] > 0 then return false end
  end
  return true
end

-- One tick: inputs, spawns, statuses, enemies, pets, then the keep side's
-- abilities, the delayed actions that are due, buff and counter timers, and
-- wards and pets whose life is over and mines that trip; then a cleared
-- wave pulls the next one to the next tick, and a draft opens if the next
-- tick starts a wave. While a draft is open, a step only applies the inputs
-- and the tick does not advance. The start of a tick, spawns and enemy moves
-- mark the grid stale; the next target query rebuilds it.
function Step.run(world)
  if world.status ~= "running" then return end
  world.grid.stale = true
  applyQueue(world)
  if world.draft.open == 1 then return end
  runSchedule(world)
  world.grid.stale = true
  Status.run(world)
  if world.status == "running" then Enemy.act(world) end
  world.grid.stale = true
  if world.status == "running" then Ally.act(world) end
  if world.status == "running" then Abil.run(world) end
  if world.status == "running" then Trigger.runDelays(world) end
  if world.status == "running" then Buff.run(world) end
  if world.status == "running" then Ally.run(world) end
  World.compact(world)
  if world.status == "running" and won(world) then world.status = "won" end
  world.tick = world.tick + 1
  if world.status == "running" then clearEarly(world) end
  if world.status == "running" then Draft.waveEnd(world) end
end
