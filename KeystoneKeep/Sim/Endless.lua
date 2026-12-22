local addonName, ns = ...

-- Endless (design.md section 5): a won run that carries on past its last
-- wave with the same build. Its waves replay the run's last CYCLE waves
-- in turn, so a boss comes every CYCLE waves; each Endless wave is as long
-- as the last official wave's gap, draws from a SPAWN substream of its
-- own and scales enemy health and damage WAVE_BP above the wave before it,
-- compounding from the last official wave. Drafts go on after each wave,
-- each from a DRAFT substream of its own. The wave WAVES past the last
-- official one never starts: its enrage ends the run, which keeps every
-- number within the simulation's integer range.
--
-- These are engine constants, not content rules: a content rule enters
-- every class's content hash, which would put every kept record and saved
-- run under other rules though no official run plays differently.
--
-- A world is in Endless (world.endless, derived and never saved) once the
-- SPAWN substream of the wave after its last official one exists: only
-- Endless.start adds it.

local Sim = ns.Sim
local Int = Sim.Int
local Rng = Sim.Rng
local World = Sim.World
local Defs = Sim.Defs

local floorMod = Int.floorMod

local Endless = {}
Sim.Endless = Endless

Endless.WAVE_BP = 600
Endless.CYCLE = 10
Endless.WAVES = 30

-- The wave whose start ends an Endless run.
function Endless.enrageWave(spec)
  return spec.waveN + Endless.WAVES
end

local function cycle(spec)
  if spec.waveN < Endless.CYCLE then return spec.waveN end
  return Endless.CYCLE
end

-- The ticks between two Endless waves.
local function waveTicks(spec)
  return spec.waveAt[spec.waveN] - spec.waveAt[spec.waveN - 1]
end

-- The official wave Endless wave w (past spec.waveN) replays.
function Endless.source(spec, w)
  local c = cycle(spec)
  return spec.waveN - c + 1 + floorMod(w - spec.waveN - 1, c)
end

-- The tick wave w starts on before the schedule's shift: an official
-- wave's own, an Endless wave one Endless wave after the one before it.
function Endless.waveAt(spec, w)
  local n = spec.waveN
  if w <= n then return spec.waveAt[w] end
  return spec.waveAt[n] + (w - n) * waveTicks(spec)
end

-- The wave scale of wave w (nil for none, as for wave 0).
function Endless.scaleAt(spec, w)
  local n = spec.waveN
  if w <= n then return spec.waveScale[w] end
  local f = spec.waveScale[n]
  local step = Defs.BP + Endless.WAVE_BP
  for _ = n + 1, w do
    f = Int.bp(f, step)
    if f >= Defs.SCALE_MAX then return Defs.SCALE_MAX end
  end
  return f
end

-- The wave whose run group spawns of official wave m (spec.groupWave)
-- belong to now: m itself until an Endless wave has replayed it, then the
-- latest Endless wave that did. Its SPAWN substream and scale are theirs.
function Endless.runOf(world, m)
  local spec = world.spec
  local w, n = world.wave, spec.waveN
  if not world.endless or w <= n then return m end
  local c = cycle(spec)
  if m <= n - c then return m end
  local latest = w - floorMod(Endless.source(spec, w) - m, c)
  if latest <= n then return m end
  return latest
end

-- The streams Endless adds: a SPAWN substream per Endless wave, and with
-- cards a DRAFT substream per draft after the last official wave up to
-- the one before the enrage's wave.
local function streamsNeeded(spec)
  local n = Endless.WAVES - 1
  if spec.cardN > 0 then n = n + Endless.WAVES - 1 end
  return n
end

-- Whether won world w can go on into Endless: a won run not yet in it,
-- with at least two waves to time its waves by and room for its streams.
function Endless.canStart(world)
  local spec = world.spec
  return world.status == "won" and not world.endless and spec.waveN >= 2 and waveTicks(spec) > 0
    and world.rng.n + streamsNeeded(spec) <= Rng.MAX_STREAMS
end

-- Carries won world w on into Endless, outside step() (adding streams
-- allocates): running again, the ultimate's charge back, the Refresh and
-- Banish uses left as they are, the first Endless wave due now, and with
-- cards the draft after the last official wave open.
function Endless.start(world)
  local spec = world.spec
  local first = Rng.firstWords(world.header.seed)
  local e = Endless.enrageWave(spec)
  for w = spec.waveN + 1, e - 1 do Rng.addStream(world, Rng.SPAWN, w, first) end
  if spec.cardN > 0 then
    for k = spec.waveN, e - 2 do Rng.addStream(world, Rng.DRAFT, k, first) end
  end
  world.endless = true
  world.status = "running"
  local u = world.cache.ultimate
  if u > 0 then
    local r = Sim.Trigger.rowOf(world, u)
    if r > 0 and world.abl.state[r] == World.ABL_SPENT then world.abl.state[r] = World.ABL_ACTIVE end
  end
  world.shift = Endless.waveAt(spec, spec.waveN + 1) - world.tick
  if spec.cardN > 0 then Sim.Draft.open(world, spec.waveN) end
end

-- Starts Endless wave w in step(): its official wave's alternative drawn
-- again from w's own SPAWN substream, that wave's groups dealt again from
-- the wave's start (spawns an earlier run still holds give way to the new
-- run's), and its last direction reset. Announced as an official wave
-- is, in content with alternatives.
function Endless.startWave(world, w)
  local spec, sched = world.spec, world.sched
  local m = Endless.source(spec, w)
  local a = 0
  local n = spec.waveAlts[m]
  if n > 0 then
    local h = Rng.find(world, Rng.SPAWN, w)
    local lists = spec.wavePairAlts[m]
    if lists == nil then
      a = Rng.below(world, h, n) + 1
    else
      local list = lists[world.pair]
      a = list[Rng.below(world, h, list.n) + 1]
    end
    sched.pick[m] = a
  end
  local start = Endless.waveAt(spec, w) - world.shift
  local base = spec.waveAt[m]
  local left, nextAt, alt, at = sched.left, sched.nextAt, spec.groupAlt, spec.groupAt
  for g = spec.waveG1[m], spec.waveG2[m] do
    sched.remaining = sched.remaining - left[g]
    if alt[g] == 0 or alt[g] == a then
      local full = World.groupFull(world, g)
      left[g] = full
      nextAt[g] = start + at[g] - base
      sched.remaining = sched.remaining + full
    else
      left[g] = 0
    end
  end
  sched.lastDir[m] = 0
  if spec.anyAlts == 1 then World.pushEvent(world, "wave", w, a, 0, 0, 0) end
end

-- The enrage: the run ends lost as wave Endless.enrageWave starts.
function Endless.enrage(world)
  world.wave = Endless.enrageWave(world.spec)
  world.status = "lost"
  World.pushEvent(world, "enrage", world.wave, 0, 0, 0, 0)
end
