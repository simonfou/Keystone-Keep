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
local Endless = Sim.Endless

local floorDiv, floorMod = Int.floorDiv, Int.floorMod

local Step = {}
Sim.Step = Step

-- Input kinds: the name is what the presentation passes, the code is what the
-- snapshot stores. Codes are never reused.
--   place x y: drop the placeable at (x, y), in 1/256 arena units
--   ult: fire the ultimate
--   pick i: take offer i of the open draft (0: Skip)
--   refresh: deal a new wave draft in place of the shown one
--   banish i: take offer i's card out of the run's drafts and deal a new
--   wave draft
--   endless: carry a won run on into Endless (Endless.start), applied as
--   it is queued since a won world never steps; it never waits in the
--   queue
Step.INPUT_CODE = { test = 1, place = 2, ult = 3, pick = 4, refresh = 5, banish = 6, endless = 7 }
Step.INPUT_NAME = { "test", "place", "ult", "pick", "refresh", "banish", "endless" }
Step.INPUT_KINDS = 7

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
  elseif code == 5 then
    Draft.refresh(world)
  elseif code == 6 then
    Draft.banish(world, a)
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

-- Bodies k of a pack's row spread evenly over the rays -arc .. arc
-- around its centre: the offset of body j (0 .. k - 1), rounded half
-- away from 0, so a row is symmetric.
local function spread(j, k, arc)
  if k == 1 then return 0 end
  local num, den = arc * (2 * j - k + 1), k - 1
  if num >= 0 then return floorDiv(2 * num + den, 2 * den) end
  return -floorDiv(den - 2 * num, 2 * den)
end

-- Spawns n bodies of group g's pack centred on ray dir: rows of
-- groupRows bodies, the first on the spawn ring and each next one
-- PACK_ROW_STEP farther out, front row first and each row from its
-- lowest offset up.
local function spawnPack(world, g, run, dir, n)
  local spec = world.spec
  local e, arc, per = World.groupEnemy(world, g), spec.groupArc[g], spec.groupRows[g]
  local scale = Endless.scaleAt(spec, run)
  local dist = spec.spawnDist
  local m = 0
  while m < n do
    local k = n - m
    if k > per then k = per end
    for j = 0, k - 1 do
      World.spawnEnemy(world, e, floorMod(dir + spread(j, k, arc), 256), dist, scale)
    end
    m = m + k
    dist = dist + World.PACK_ROW_STEP
  end
end

-- In content with alternatives: the first draw of wave k's SPAWN
-- substream, as it starts, picks one of its alternatives, with even odds
-- among those of the run's family pair when the wave's alternatives list
-- pairs (one draw, even when the pair has one); the groups of the others
-- never spawn, and the picked one's spawns join those to come. Every
-- wave of that content is announced with its pick (0: a wave without
-- alternatives).
local function startWave(world, k)
  local spec, sched = world.spec, world.sched
  local n, a = spec.waveAlts[k], 0
  if n > 0 then
    local lists = spec.wavePairAlts[k]
    if lists == nil then
      a = Rng.below(world, Rng.find(world, Rng.SPAWN, k), n) + 1
    else
      local list = lists[world.pair]
      a = list[Rng.below(world, Rng.find(world, Rng.SPAWN, k), list.n) + 1]
    end
    sched.pick[k] = a
    local left, alt = sched.left, spec.groupAlt
    for g = spec.waveG1[k], spec.waveG2[k] do
      if alt[g] == a then
        sched.remaining = sched.remaining + left[g]
      else
        left[g] = 0
      end
    end
  end
  World.pushEvent(world, "wave", k, a, 0, 0, 0)
end

-- The due spawn events of content with packs or relative directions: one
-- event spawns a group's whole pack, on a direction drawn once from its
-- wave's SPAWN substream, or turned from the previous event of its wave
-- without a draw. A world without room for the whole pack holds the
-- event, its draw and every event after it.
local function spawnPacks(world)
  local spec, sched = world.spec, world.sched
  local tick = world.tick
  local left, nextAt, lastDir = sched.left, sched.nextAt, sched.lastDir
  local pack, turn, every, wave = spec.groupPack, spec.groupTurn, spec.groupEvery, spec.groupWave
  local turns = spec.anyTurn == 1
  for g = 1, spec.groupN do
    while left[g] > 0 and nextAt[g] <= tick do
      local n = pack[g]
      if not World.hasRoomFor(world, n) then return end
      local w = wave[g]
      local run = Endless.runOf(world, w)
      local dir
      if turn[g] >= 0 then
        dir = floorMod(lastDir[w] + turn[g], 256)
      else
        dir = Rng.below(world, Rng.find(world, Rng.SPAWN, run), 256)
      end
      if turns then lastDir[w] = dir end
      spawnPack(world, g, run, dir, n)
      left[g] = left[g] - n
      nextAt[g] = nextAt[g] + every[g]
      sched.remaining = sched.remaining - n
    end
  end
end

-- Each wave draws from its own SPAWN substream, one draw per enemy (per
-- pack with packs), so nothing the build does can change which enemies a
-- wave sends or where. A wave start picks its alternative, scales the
-- counters that keep a share across waves and grows the slots whose ward
-- grows, then runs the wave-start triggers, before the wave's spawns. In
-- Endless the waves past the last official one start the same way, until
-- the enrage's wave ends the run.
local function runSchedule(world)
  local spec, sched = world.spec, world.sched
  local tick = world.tick
  local started = false
  while world.wave < spec.waveN and spec.waveAt[world.wave + 1] - world.shift <= tick do
    world.wave = world.wave + 1
    if spec.anyAlts == 1 then startWave(world, world.wave) end
    if spec.anyWaveBp == 1 then Buff.waveStart(world) end
    if spec.anyGrow == 1 then Ally.grow(world) end
    Trigger.emit(world, Defs.ON_WAVE, 0, 0, 0, 0)
    started = true
  end
  if world.endless then
    while world.wave >= spec.waveN and Endless.waveAt(spec, world.wave + 1) - world.shift <= tick do
      local w = world.wave + 1
      if w >= Endless.enrageWave(spec) then
        Endless.enrage(world)
        return
      end
      world.wave = w
      Endless.startWave(world, w)
      if spec.anyWaveBp == 1 then Buff.waveStart(world) end
      if spec.anyGrow == 1 then Ally.grow(world) end
      Trigger.emit(world, Defs.ON_WAVE, 0, 0, 0, 0)
      started = true
    end
  end
  if started then Trigger.drain(world) end
  if sched.remaining == 0 then return end
  if spec.anyPack == 1 then
    spawnPacks(world)
    return
  end
  local left, nextAt = sched.left, sched.nextAt
  for g = 1, spec.groupN do
    while left[g] > 0 and nextAt[g] <= tick do
      -- A full world holds the spawn, and its draw, until a slot frees.
      if not World.hasRoom(world) then return end
      local run = Endless.runOf(world, spec.groupWave[g])
      local h = Rng.find(world, Rng.SPAWN, run)
      local dir = Rng.below(world, h, 256)
      World.spawnEnemy(world, World.groupEnemy(world, g), dir, nil, Endless.scaleAt(spec, run))
      left[g] = left[g] - 1
      nextAt[g] = nextAt[g] + spec.groupEvery[g]
      sched.remaining = sched.remaining - 1
    end
  end
end

-- A wave cleared early pulls the schedule forward: once every enemy of the
-- waves so far has spawned and none is left, the next wave starts with the
-- next tick, and every spawn still to come moves as much earlier. In
-- Endless that holds up to the enrage's wave.
local function clearEarly(world)
  local spec, sched = world.spec, world.sched
  local k = world.wave
  if k < 1 or world.enemyCount > 0 then return end
  if world.endless then
    if k >= Endless.enrageWave(spec) then return end
  elseif k >= spec.waveN then
    return
  end
  local d = Endless.waveAt(spec, k + 1) - world.shift - world.tick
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

-- Whether the run is won: every enemy spawned and dead, with every wave's
-- alternative picked, or, with a boss in the last wave (in its picked
-- alternative), that wave's bosses all spawned and dead.
local function won(world)
  local spec, sched = world.spec, world.sched
  if sched.remaining == 0 and world.enemyCount == 0 and world.wave >= spec.lastAltWave then return true end
  if spec.bossGroupN == 0 or world.cache.bossN > 0 then return false end
  if spec.waveAlts[spec.waveN] > 0 then
    local a = sched.pick[spec.waveN]
    if a == 0 or spec.altBossN[a] == 0 then return false end
  end
  for i = 1, spec.bossGroupN do
    if sched.left[spec.bossGroups[i]] > 0 then return false end
  end
  return true
end

-- One tick: inputs, spawns, statuses, enemies, pets, then the keep side's
-- abilities, the delayed actions that are due, buff and counter timers, and
-- wards and pets whose life is over and mines that trip; then the dead
-- leave their slots, the tick's deaths spawn their adds, a cleared wave
-- pulls the next one to the next tick, and a draft opens if the next
-- tick starts a wave. While a draft is open, a step only applies the inputs
-- and the tick does not advance. The start of a tick, spawns and enemy moves
-- mark the grid stale; the next target query rebuilds it.
function Step.run(world)
  if world.status ~= "running" then return end
  world.grid.stale = true
  applyQueue(world)
  local splits = world.spec.anyDeathSpawn == 1
  if world.draft.open == 1 then
    Enemy.bolsterAll(world)
    if splits then Enemy.splitAll(world) end
    return
  end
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
  Enemy.bolsterAll(world)
  if splits then Enemy.splitAll(world) end
  if world.status == "running" and not world.endless and won(world) then world.status = "won" end
  world.tick = world.tick + 1
  if world.status == "running" then clearEarly(world) end
  if world.status == "running" then Draft.waveEnd(world) end
end
