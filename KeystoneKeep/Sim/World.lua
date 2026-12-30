local addonName, ns = ...

-- World layout. Every mutable value of a run lives in the world table, so
-- two runs (a live one and a replay) can share one Lua state. All arrays are
-- preallocated to their capacity: step() writes only to existing keys.

local Sim = ns.Sim
local Int = Sim.Int
local Rng = Sim.Rng
local Defs = Sim.Defs
local floorDiv = Int.floorDiv
local UX, UY, UNIT = Int.UX, Int.UY, Int.UNIT

local World = {}
Sim.World = World

World.MAX_ENT = 1024
World.EVENT_CAP = 4096
World.STATUS_SLOTS = 6
-- Ability rows; the tower's kit and cards take at most half of them.
World.ABL_MAX = 128
World.MOD_MAX = 128
World.BUF_MAX = 16
World.CTR_MAX = 8
-- Past it, a delayed action is dropped and counted (cache.delayDropped).
World.DELAY_MAX = 64
-- The action lane opens at most this many ticks ahead.
World.LANE_MAX = 100000
World.TRIG_MAX = 64
-- Modifiers against marked targets that one content set may hold.
World.MARK_MOD_MAX = 8
-- A field over every enemy fits two triggers per hit; past it, entries
-- are dropped and counted (cache.trq.dropped).
World.TRQ_MAX = 2048
World.QUEUE_MAX = 32
World.CARD_MAX = 128
World.OFFER_MAX = 4
World.ARENA_HALF = 25600
-- Positions and distances stay within REACH, so their squares stay exact.
World.REACH = 4 * World.ARENA_HALF
-- Input arguments are signed 32-bit integers.
World.INPUT_LIMIT = 2147483648
World.SUB = 256
World.GRID_N = 16
World.GRID_CELL = 3200
-- Packs: each row behind a pack's first starts this much farther out, no
-- row starts beyond SPAWN_MAX (the farthest spawn ring), and a pack's arc
-- is at most PACK_ARC_MAX rays to either side. A wave has at most ALT_MAX
-- alternatives.
World.PACK_ROW_STEP = 3 * World.SUB
World.SPAWN_MAX = 140 * World.SUB
World.PACK_ARC_MAX = 127
World.ALT_MAX = 16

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
-- stored separately as 0/1. A freed slot has every field back at 0.
--   role, flags: Defs.ROLE_*, sums of Defs.FLAG_*
--   stDue: the next tick a status of the entity ticks or ends (0: none)
--   slowBp/slowUntil, rootUntil, stunUntil, immuneUntil: control (Effect)
--   castEnd (0: not casting), castCd, lockUntil: enemy casts (Enemy)
--   spec: the content index for the role (enemy, ward or pet spec)
--   lifeEnd: the tick a ward or pet expires (0: never); elem: a totem's
--   element
--   tgtSlot, tgtId, tgtEnd: an enemy's taunt source and the first tick it
--   no longer holds; a pet's target and its next retarget tick
--   seek: 1 once an enemy has left its ray; it then walks straight at its
--   target
--   wait: 1 while a mine ward waits for an enemy within its trip radius
World.ENT_FIELDS = {
  "id", "kind", "team", "x", "y", "radius", "hp", "maxHp", "armor",
  "dist", "dir", "speed", "stop", "cd", "cooldown", "damage", "range", "spec",
  "role", "flags", "stDue", "slowBp", "slowUntil", "rootUntil", "stunUntil",
  "immuneUntil", "castEnd", "castCd", "lockUntil", "lifeEnd", "elem",
  "tgtSlot", "tgtId", "tgtEnd", "seek", "wait",
}
World.ENT_FIELD_COUNT = 36
-- Control columns written only for content whose abilities slow attacks
-- or stun with a kind (spec.anyCtl), after the fields above:
--   atkSlowBp/atkSlowUntil: the attack slow (atkSlowBp 10000: disarmed)
--   ctlBits: the kind of the enemy's stun, sums of Defs.CTL_*; cleared
--   when the enemy next acts unstunned
World.ENT_CTL_FIELDS = { "atkSlowBp", "atkSlowUntil", "ctlBits" }
World.ENT_CTL_FIELD_COUNT = 3

-- Status slots: entity slot s owns entries (s - 1) * STATUS_SLOTS + 1 ..
-- s * STATUS_SLOTS. spec 0 is an empty entry. value is the damage per
-- tick (per stack), the charges left, or what is left of a pool; stacks is
-- 1 on a used entry of a status that does not stack and 0 on an empty
-- one. The snapshot writes stacks only for content with a stacking status.
World.ST_FIELDS = { "spec", "endAt", "nextAt", "value", "stacks" }
World.ST_FIELD_COUNT = 5

-- Ability rows, fired in row order every tick. state 0 is a free row.
World.ABL_FIELDS = { "state", "spec", "owner", "ownerId", "rank", "acc" }
World.ABL_FIELD_COUNT = 6
World.ABL_ACTIVE = 1
World.ABL_SPENT = 2

-- Keep buffs (state 0: free row), counters (one per counter spec), delayed
-- actions (kept in insertion order) and each trigger's next ready tick.
-- A buff row also holds absorb, what is left of a shield (0 for any other
-- buff), and stacks, 1 on a used row of a buff that does not stack and 0
-- on a free one; the snapshot writes each only for content with a shield
-- or a stacking buff, after the fields here.
World.BUF_FIELDS = { "state", "spec", "endAt", "charges" }
World.BUF_FIELD_COUNT = 4
World.DELAY_FIELDS = { "at", "row", "tgt", "tgtId", "power", "depth" }
World.DELAY_FIELD_COUNT = 6

-- Run threats a content set may declare (rules.threats).
World.THREAT_MAX = 8

-- The run's threat, 1 .. spec.threatN (0: content without threats): the
-- first draw of SPAWN substream 0, which no wave uses (wave k draws from
-- substream k). It reads the seed alone, so it is known before the
-- starter draft opens, never saved, and the same on every replay and
-- restore. The draw runs on a copy of the substream's words, so the run's
-- own streams stay as they are.
function World.threatOf(spec, seed)
  if spec.threatN == 0 then return 0 end
  local words = Rng.streamWords(seed, Rng.SPAWN, 0)
  local z = Rng.nextZ(words, 0)
  return floorDiv((z - 1) * spec.threatN, Rng.M1) + 1
end

-- Family pairs a content set may declare (rules.pairs). Eight families
-- make 28 pairs. Nothing in a run needs fewer: the pair draw is exact far
-- past it, and a wave's alternatives do not bound the pairs, since a
-- group names one kind a pair (enemies) and an alternative without pair
-- belongs to every pair. The bound keeps small what grows with the pairs
-- at compile: each such group's kinds and, per wave whose alternatives
-- list pairs, a list of alternatives a pair.
World.PAIR_MAX = 32

-- The run's family pair, 1 .. spec.pairN (0: content without pairs): the
-- second draw of SPAWN substream 0, the threat's being the first, on a
-- copy of the substream's words. Like the threat it reads the seed alone,
-- is never saved and moves no stream of the run; a seed's threat is the
-- same whatever the pairs, and its pair whatever the threats. Content
-- with one pair draws nothing.
function World.pairOf(spec, seed)
  local n = spec.pairN
  if n <= 1 then return n end
  local words = Rng.streamWords(seed, Rng.SPAWN, 0)
  Rng.nextZ(words, 0)
  local z = Rng.nextZ(words, 0)
  return floorDiv((z - 1) * n, Rng.M1) + 1
end

-- Group g's spawns in this run: its count under the run's threat when it
-- lists one a threat, else its count.
function World.groupFull(world, g)
  local list = world.spec.groupThreatCount[g]
  if list ~= nil and world.threat > 0 then return list[world.threat] end
  return world.spec.groupCount[g]
end

-- Group g's enemy (an index into spec.enemies) in this run: its kind
-- under the run's family pair when it names one a pair, else its enemy.
function World.groupEnemy(world, g)
  local list = world.spec.groupPairEnemy[g]
  if list ~= nil then return list[world.pair] end
  return world.spec.groupEnemy[g]
end

function World.alloc(spec, header)
  local MAX = World.MAX_ENT
  local ent = {
    count = 0, top = 0, freeN = 0, orderN = 0,
    free = filled(MAX, 0), order = filled(MAX, 0),
    alive = filled(MAX, false),
  }
  local fields = World.ENT_FIELDS
  for f = 1, World.ENT_FIELD_COUNT do ent[fields[f]] = filled(MAX, 0) end
  for f = 1, World.ENT_CTL_FIELD_COUNT do ent[World.ENT_CTL_FIELDS[f]] = filled(MAX, 0) end
  ent.bolster = filled(MAX, 0)
  local st = {}
  for f = 1, World.ST_FIELD_COUNT do st[World.ST_FIELDS[f]] = filled(MAX * World.STATUS_SLOTS, 0) end
  local abl = { n = 0 }
  for f = 1, World.ABL_FIELD_COUNT do abl[World.ABL_FIELDS[f]] = filled(World.ABL_MAX, 0) end
  local buf = {}
  for f = 1, World.BUF_FIELD_COUNT do buf[World.BUF_FIELDS[f]] = filled(World.BUF_MAX, 0) end
  buf.absorb = filled(World.BUF_MAX, 0)
  buf.stacks = filled(World.BUF_MAX, 0)
  local delay = { n = 0 }
  for f = 1, World.DELAY_FIELD_COUNT do delay[World.DELAY_FIELDS[f]] = filled(World.DELAY_MAX, 0) end

  local cells = World.GRID_N * World.GRID_N
  local q = World.QUEUE_MAX
  local ecap = World.EVENT_CAP
  return {
    header = header,
    spec = spec,
    -- The run's threat (World.threatOf), derived from the seed.
    threat = header.seed and World.threatOf(spec, header.seed) or 0,
    -- The run's family pair (World.pairOf), derived from the seed.
    pair = header.seed and World.pairOf(spec, header.seed) or 0,
    tick = 0,
    status = "running",
    wave = 0,
    -- Ticks the wave schedule has moved earlier for waves cleared early
    -- (in Endless, also the ticks it moved to start the first Endless wave
    -- as Endless began: any integer there).
    shift = 0,
    -- Whether the run has gone on into Endless (Sim.Endless): derived from
    -- its streams, never saved.
    endless = false,
    -- Whether hits on the tower do nothing (Sim.makeInvincible). Never
    -- saved or hashed: a replay does not know it, so no record may be
    -- made of such a run.
    invincible = false,
    arenaHalf = World.ARENA_HALF,
    nextId = 1,
    towerSlot = 0,
    enemyCount = 0,
    testSum = 0,
    testLast = 0,
    -- The fraction of a point (in bp) the tower's mitigation has yet to
    -- remove from a hit.
    mitCarry = 0,
    -- Mortal Wound: the stacks on the tower, the first tick they have all
    -- lapsed, and the fraction of a point (in 1/10000) the healing cut has
    -- yet to remove.
    woundN = 0,
    woundUntil = 0,
    woundCarry = 0,
    -- The first tick the tower's action lane is open again, and the slot
    -- and id of the target a channel holds it on (0: none).
    laneAt = 0,
    laneTgt = 0,
    laneTgtId = 0,
    ent = ent,
    st = st,
    abl = abl,
    buf = buf,
    ctr = { value = filled(World.CTR_MAX, 0), last = filled(World.CTR_MAX, 0) },
    delay = delay,
    trigReady = filled(World.TRIG_MAX, 0),
    -- Totem slots, one per element: the ward spec (0: empty), its rank, the
    -- live totem (slot and id, 0 when none), the tick it drops again and
    -- the wave its ward took the slot (saved only for content with a slot
    -- that grows).
    elem = {
      spec = filled(Defs.ELEMENTS, 0), rank = filled(Defs.ELEMENTS, 0), slot = filled(Defs.ELEMENTS, 0),
      id = filled(Defs.ELEMENTS, 0), nextAt = filled(Defs.ELEMENTS, 0), since = filled(Defs.ELEMENTS, 0),
    },
    -- The wave schedule: per group, the spawns left and the tick of its
    -- next event; the spawns still to come from the waves without
    -- alternatives and the picked alternatives; per wave, its picked
    -- alternative (0: none yet, or a wave without any; saved only for
    -- content with alternatives) and the direction of its last event
    -- (saved only for content with a relative direction).
    sched = {
      left = filled(spec.groupN, 0), nextAt = filled(spec.groupN, 0), remaining = 0,
      pick = filled(spec.waveN, 0), lastDir = filled(spec.waveN, 0),
    },
    -- Times each card was picked, and 1 for each card a Banish took out of
    -- the run's drafts (saved only for content with draft uses).
    card = { picks = filled(spec.cardN, 0), banned = filled(spec.cardN, 0) },
    -- The draft: open (1 while it freezes the run), its number n (0: the
    -- opening draft, k: after wave k), the offers, each a card index and
    -- the rank it raises the card to (0: the card itself), and the run's
    -- Refresh and Banish uses left (saved only for content with draft
    -- uses).
    draft = {
      open = 0, n = 0, offerN = 0, card = filled(World.OFFER_MAX, 0), rank = filled(World.OFFER_MAX, 0),
      refresh = 0, banish = 0,
    },
    rng = Rng.newState(),
    queue = { n = 0, kind = filled(q, 0), a = filled(q, 0), b = filled(q, 0), mask = filled(q, 0) },
    inputLog = { n = 0, tick = {}, kind = {}, mask = {}, a = {}, b = {} },
    -- Scratch: the first query after a spawn or a move rebuilds it
    -- (stale); never saved or hashed.
    grid = {
      stale = true,
      count = filled(cells, 0), start = filled(cells + 1, 0), fill = filled(cells, 0),
      items = filled(MAX, 0), cellOf = filled(MAX, 0),
    },
    -- Presentation events: a ring buffer, never read by the simulation.
    events = {
      head = 1, n = 0, dropped = 0,
      kind = filled(ecap, ""), a = filled(ecap, 0), b = filled(ecap, 0),
      x = filled(ecap, 0), y = filled(ecap, 0), v = filled(ecap, 0),
    },
    -- Values derived from the saved state, rebuilt by World.rebuildCache
    -- after newRun and restore, and the damage count (Tally), which starts
    -- blank and is lost on a reload; never saved or hashed.
    cache = World.newCache(spec),
  }
end

-- Scratch lists for target queries and the per-hit context, sized once.
function World.newCache(spec)
  local MAX = World.MAX_ENT
  return {
    dirty = true,
    hCrit = 0, hProc = 0, hPick = 0,
    -- Enemy health and damage at the run's keystone level, in bp, and the
    -- live bosses.
    enemyBp = 10000, bossN = 0,
    -- The Wound affix: its step, stack cap and duration.
    woundBp = 0, woundMax = 0, woundTicks = 0,
    -- The enemy scale with the keystone's scale affixes folded in, as
    -- health and as damage, for regular enemies and for elites and bosses.
    hpReg = 10000, dmgReg = 10000, hpBig = 10000, dmgBig = 10000,
    haste = filled(World.ABL_MAX, 0),
    tally = Sim.Tally.new(spec),
    -- The rows of the early (prio below normal) and late (above) passes,
    -- by priority then row; stale once a row is added or freed.
    early = filled(World.ABL_MAX, 0), earlyN = 0, late = filled(World.ABL_MAX, 0), lateN = 0,
    passStale = true,
    -- 1 for a timed row that stands in for another row of its owner (that
    -- row's fallback): it fires only in that row's place.
    standIn = filled(World.ABL_MAX, 0),
    sel = filled(MAX, 0),
    chain = filled(16, 0),
    -- Per grid cell, a count a Dense stage fills and clears again.
    cellN = filled(World.GRID_N * World.GRID_N, 0),
    -- Wards and pets in spawn order (dead ones until compact).
    allyN = 0, ally = filled(MAX, 0),
    -- An Area on the allies: its candidate centres, their scores and the
    -- centres it takes.
    allyCand = filled(MAX + 1, 0), allyScore = filled(MAX + 1, 0), allyPick = filled(MAX + 1, 0),
    -- Per slot, tick + 1 of the last tick whose enemy phase it ran: control
    -- applied before an enemy's phase holds that phase.
    acted = filled(MAX, 0),
    -- Per slot, 1 while a breakable stun landed by the firing being
    -- resolved holds it, so that firing's own damage and the triggers it
    -- queued do not break it; freshList holds those slots, and the
    -- outermost Trigger.drain clears them.
    fresh = filled(MAX, 0), freshList = filled(MAX, 0), freshN = 0,
    -- The action being resolved: an echo or extra attack sets echo, and a
    -- trigger's actions carry its depth.
    echo = 0, depth = 0, draining = false,
    -- The firing being resolved: what it spends from its counter, and the
    -- points of that above its cost.
    spent = 0, over = 0,
    -- From active buffs: whether an ultimate buff is up, a rank boost
    -- (abilities with rankTag act at rankTo) and a cooldown override
    -- (abilities with cdTag fire on at most cdTo ticks; cdUlt when an
    -- ultimate buff gives it).
    limited = false, rankTo = 0, rankTag = 0, cdTo = 0, cdTag = 0, cdUlt = false,
    -- The tower's defence from the modifier list: the bp of a hit it takes
    -- (10000 plus its damage taken, 1000 at least), and its dodge and
    -- block chances against melee hits; the bp of a hit its mitigation
    -- removes after Armor.
    towerTaken = 10000, towerDodge = 0, towerBlock = 0, towerMit = 0,
    -- 1 while a hit taken from range is being queued; per buff row, 1 for
    -- a shield the hit being resolved emptied; the shield breaking; the
    -- shield specs the last hit on the tower broke.
    rangedHit = 0, breaking = 0, broken = filled(World.BUF_MAX, 0),
    brokeN = 0, brokeSpec = filled(World.BUF_MAX, 0),
    -- The run's ultimate ability, from its header.
    ultimate = 0,
    -- Each trigger's chance, from its spec and, for a card's, its picks
    -- (chanceBase), then the chance modifiers on its tag (chance).
    chance = filled(World.TRIG_MAX, 0),
    chanceBase = filled(World.TRIG_MAX, 0),
    -- Draft candidates: card index, rank (0: the card itself) and weight.
    cand = {
      n = 0, card = filled(2 * spec.cardN, 0), rank = filled(2 * spec.cardN, 0),
      weight = filled(2 * spec.cardN, 0),
    },
    -- The active triggers (g: index into spec.triggers) with their filters.
    trig = {
      n = 0, g = filled(World.TRIG_MAX, 0), on = filled(World.TRIG_MAX, 0), tag = filled(World.TRIG_MAX, 0),
      ability = filled(World.TRIG_MAX, 0), status = filled(World.TRIG_MAX, 0),
      noEcho = filled(World.TRIG_MAX, 0), onlyEcho = filled(World.TRIG_MAX, 0), elem = filled(World.TRIG_MAX, 0),
      buff = filled(World.TRIG_MAX, 0), buffUp = filled(World.TRIG_MAX, 0), mark = filled(World.TRIG_MAX, 0),
      school = filled(World.TRIG_MAX, 0),
      chanceTag = filled(World.TRIG_MAX, 0), quiet = filled(World.TRIG_MAX, 0),
      ranged = filled(World.TRIG_MAX, 0),
    },
    -- The trigger queue, with each entry's event amount. dropped counts
    -- the entries refused while it was full since the world was made or
    -- restored.
    trq = {
      head = 1, n = 0, dropped = 0, trig = filled(World.TRQ_MAX, 0), row = filled(World.TRQ_MAX, 0),
      tgt = filled(World.TRQ_MAX, 0), tgtId = filled(World.TRQ_MAX, 0), depth = filled(World.TRQ_MAX, 0),
      amount = filled(World.TRQ_MAX, 0),
    },
    -- Delayed actions refused while the list was full since the world was
    -- made or restored.
    delayDropped = 0,
    -- The deaths of the tick whose enemies spawn others where they fall,
    -- in the order they died: the dead enemy's id and spec, its ray and
    -- distance from the tower, and its position. Each enemy dies once and
    -- a dead slot is freed only once the tick's phases are over, so a
    -- tick holds at most MAX_ENT; empty between ticks.
    split = {
      n = 0, id = filled(MAX, 0), e = filled(MAX, 0), dir = filled(MAX, 0), dist = filled(MAX, 0),
      x = filled(MAX, 0), y = filled(MAX, 0),
    },
    -- The regular enemies that fell this tick by a hit, where, for Bolstering
    -- (Enemy.bolsterAll); empty between ticks.
    rally = { n = 0, x = filled(MAX, 0), y = filled(MAX, 0) },
    bolBp = 0, bolMax = 0, bolRadius = 0, rageBp = 0,
    -- A one-slot skip list for target queries.
    skip = filled(1, 0),
    mods = {
      n = 0, stat = filled(World.MOD_MAX, 0), tag = filled(World.MOD_MAX, 0),
      school = filled(World.MOD_MAX, 0), value = filled(World.MOD_MAX, 0),
      lim = filled(World.MOD_MAX, 0), ctr = filled(World.MOD_MAX, 0),
    },
    -- The modifiers against marked targets the run's sources give, apart
    -- from cache.mods: no sum over abilities reads them.
    mmods = {
      n = 0, stat = filled(World.MARK_MOD_MAX, 0), tag = filled(World.MARK_MOD_MAX, 0),
      school = filled(World.MARK_MOD_MAX, 0), value = filled(World.MARK_MOD_MAX, 0),
      mark = filled(World.MARK_MOD_MAX, 0), each = filled(World.MARK_MOD_MAX, 0),
      perStack = filled(World.MARK_MOD_MAX, 0),
    },
    -- The firing's hit context. mm*: the modifiers against marked targets
    -- that match its ability; pen: the Armor share its hits ignore before
    -- the target's own reduction; consume: the status a hit removes;
    -- stacks: the stacks its status gains; stPower, stTicks: what the
    -- points spent add to that status's power and duration; extra: 1 when
    -- a hit reads any of these; leech: the bp of the health its hits
    -- remove that heals the tower; flat: the stored power each hit adds;
    -- ctlBits: the kind of its stun; more: 1 when a hit also locks out
    -- casts (lockTicks), slows attacks or knocks back; marks: the marks its
    -- keep buffs grant it.
    ctx = {
      row = 0, src = 0, base = 0, bossBase = 0, flat = 0, school = 0, tags = 0, crit = 0, critMult = 0,
      vsMark = 0, vsBp = 0, vsElite = 0, bossCrit = 0, bossCritMult = 0, bossVsElite = 0,
      status = 0, rank = 1, realRank = 1, durationBp = 0,
      slowBp = 0, slowTicks = 0, rootTicks = 0, stunTicks = 0, tauntTicks = 0,
      ctlBits = 0, more = 0, lockTicks = 0, atkSlowBp = 0, atkSlowTicks = 0, knock = 0, marks = 0,
      critMark = 0, pen = 0, consume = 0, stacks = 1, stPower = 0, stTicks = 0, extra = 0, leech = 0,
      mmN = 0, mmStat = filled(World.MARK_MOD_MAX, 0), mmMark = filled(World.MARK_MOD_MAX, 0),
      mmEach = filled(World.MARK_MOD_MAX, 0), mmValue = filled(World.MARK_MOD_MAX, 0),
      mmPerStack = filled(World.MARK_MOD_MAX, 0),
    },
  }
end

function World.pushEvent(world, kind, a, b, x, y, v)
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
  ev.v[i] = v or 0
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
  ent.role[slot] = Defs.ROLE_TOWER
  world.towerSlot = slot
  World.pushEvent(world, "spawn", id, t.kind, t.x, t.y)
  return slot
end

-- Places a ward or a pet (role) of content kind at (x, y), on the keep's
-- team. Returns the slot, or 0 when the world is full.
function World.spawnAlly(world, role, kind, x, y, radius, hp)
  local ent = world.ent
  local slot = allocSlot(ent)
  if slot == 0 then return 0 end
  local id = world.nextId
  world.nextId = id + 1
  ent.id[slot] = id
  ent.kind[slot] = kind
  ent.team[slot] = World.TEAM_KEEP
  ent.x[slot] = x
  ent.y[slot] = y
  ent.radius[slot] = radius
  ent.hp[slot] = hp
  ent.maxHp[slot] = hp
  ent.role[slot] = role
  local cache = world.cache
  cache.allyN = cache.allyN + 1
  cache.ally[cache.allyN] = slot
  World.pushEvent(world, "spawn", id, kind, x, y)
  return slot
end

-- Rebuilds the ally list from the spawn order.
function World.rebuildAllies(world)
  local ent, cache = world.ent, world.cache
  local ally, n = cache.ally, 0
  for i = 1, ent.orderN do
    local s = ent.order[i]
    if ent.alive[s] and ent.team[s] == World.TEAM_KEEP and s ~= world.towerSlot then
      n = n + 1
      ally[n] = s
    end
  end
  for i = n + 1, cache.allyN do ally[i] = 0 end
  cache.allyN = n
end

-- Moves slot s straight toward (tx, ty) by at most sp, stopping stopD
-- short of it. Returns its distance to the point after the move.
function World.seek(ent, s, tx, ty, stopD, sp)
  local dx, dy = tx - ent.x[s], ty - ent.y[s]
  local d = Int.isqrt(dx * dx + dy * dy)
  if d <= stopD or d == 0 then return d end
  local step = d - stopD
  if step > sp then step = sp end
  ent.x[s] = ent.x[s] + floorDiv(dx * step, d)
  ent.y[s] = ent.y[s] + floorDiv(dy * step, d)
  return d - step
end

-- Whether a slot is free for a new entity.
function World.hasRoom(world)
  local ent = world.ent
  return ent.freeN > 0 or ent.top < World.MAX_ENT
end

-- Whether n slots are free for new entities.
function World.hasRoomFor(world, n)
  local ent = world.ent
  return ent.freeN + World.MAX_ENT - ent.top >= n
end

-- Places enemy spec e in direction dir (0..255) at dist from the tower
-- (default: on the spawn ring), walking straight at the tower, with its
-- health and damage at the run's keystone level times waveBp (default
-- 10000), at most Defs.SCALE_MAX. Returns the slot, or 0 when the world is
-- full.
function World.spawnEnemy(world, e, dir, dist, waveBp)
  local ent = world.ent
  local slot = allocSlot(ent)
  if slot == 0 then return 0 end
  local spec = world.spec
  local es = spec.enemies[e]
  local tower = world.towerSlot
  local tx, ty = ent.x[tower], ent.y[tower]
  dist = dist or spec.spawnDist
  local big = Int.hasBit(es.flags, Defs.FLAG_ELITE) or Int.hasBit(es.flags, Defs.FLAG_BOSS)
  local cache = world.cache
  local scale, dscale = cache.hpReg, cache.dmgReg
  if big then scale, dscale = cache.hpBig, cache.dmgBig end
  if waveBp then scale = Int.clamp(Int.bp(scale, waveBp), 1, Defs.SCALE_MAX) end
  local hp = Int.clamp(Int.bp(es.hp, scale), 1, Defs.MAX_HP)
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
  ent.hp[slot] = hp
  ent.maxHp[slot] = hp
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
  -- Damage: the base times the wave scale, rounded down, then times the
  -- keystone scale. The fraction of that last product is one more point
  -- for that share of the bodies, by the body's id, so that the damage
  -- of a wave grows with every keystone level even when a body's hit is
  -- a few points. At a scale of 10000 the product has no fraction.
  local dmg = es.damage
  if waveBp then dmg = Int.bp(dmg, Int.clamp(waveBp, 1, Defs.SCALE_MAX)) end
  local raw = dmg * dscale
  dmg = floorDiv(raw, Defs.BP)
  if Int.floorMod(id * 7919 + 4111, Defs.BP) < raw - dmg * Defs.BP then dmg = dmg + 1 end
  local top = Int.bp(es.damage, Defs.SCALE_MAX)
  if dmg > top then dmg = top end
  ent.damage[slot] = dmg
  ent.range[slot] = es.range
  ent.spec[slot] = e
  ent.role[slot] = Defs.ROLE_ENEMY
  ent.flags[slot] = es.flags
  world.enemyCount = world.enemyCount + 1
  if Int.hasBit(es.flags, Defs.FLAG_BOSS) then world.cache.bossN = world.cache.bossN + 1 end
  -- A spawn inside a phase (a summon) must reach later queries.
  world.grid.stale = true
  World.pushEvent(world, "spawn", id, es.kind, x, y)
  return slot
end

-- Puts every field and status entry of a slot back to 0.
local function clearSlot(world, slot)
  local ent, st = world.ent, world.st
  local fields = World.ENT_FIELDS
  for f = 1, World.ENT_FIELD_COUNT do ent[fields[f]][slot] = 0 end
  for f = 1, World.ENT_CTL_FIELD_COUNT do ent[World.ENT_CTL_FIELDS[f]][slot] = 0 end
  ent.bolster[slot] = 0
  local SLOTS = World.STATUS_SLOTS
  local base = (slot - 1) * SLOTS
  local sf = World.ST_FIELDS
  for f = 1, World.ST_FIELD_COUNT do
    local arr = st[sf[f]]
    for k = base + 1, base + SLOTS do arr[k] = 0 end
  end
end

-- Frees the ability rows owned by slot. Returns true if it freed any. The
-- pass lists are rebuilt before they are next walked, so a row added in a
-- pass never takes a freed index that pass still holds.
local function freeRows(world, slot)
  local abl = world.abl
  local fields = World.ABL_FIELDS
  local freed = false
  for r = 1, abl.n do
    if abl.state[r] ~= 0 and abl.owner[r] == slot then
      for f = 1, World.ABL_FIELD_COUNT do abl[fields[f]][r] = 0 end
      world.cache.dirty = true
      world.cache.passStale = true
      freed = true
    end
  end
  return freed
end

-- Drops the delayed actions of freed rows, keeping the others in order, so
-- a recycled row never fires an action meant for its old owner.
local function dropDelays(world)
  local d, state = world.delay, world.abl.state
  local fields, n, kept = World.DELAY_FIELDS, d.n, 0
  for i = 1, n do
    if state[d.row[i]] ~= 0 then
      kept = kept + 1
      if kept ~= i then
        for f = 1, World.DELAY_FIELD_COUNT do
          local arr = d[fields[f]]
          arr[kept] = arr[i]
        end
      end
    end
  end
  for i = kept + 1, n do
    for f = 1, World.DELAY_FIELD_COUNT do d[fields[f]][i] = 0 end
  end
  d.n = kept
end

-- Drops dead entities from the spawn-order list and frees their slots and
-- the ability rows of keep-side ones. Runs at the end of a tick, once its
-- phases are over: only the tick's death spawns (Enemy.splitAll) may take
-- a slot freed this tick; anything else spawned takes it next tick. The
-- tower's slot is never freed: a lost run keeps its tower.
function World.compact(world)
  local ent = world.ent
  local order, alive = ent.order, ent.alive
  local n, kept = ent.orderN, 0
  local freed = false
  for i = 1, n do
    local slot = order[i]
    if alive[slot] then
      kept = kept + 1
      order[kept] = slot
    elseif slot ~= world.towerSlot then
      if ent.team[slot] == World.TEAM_KEEP and freeRows(world, slot) then freed = true end
      clearSlot(world, slot)
      local f = ent.freeN + 1
      ent.freeN = f
      ent.free[f] = slot
    end
  end
  for i = kept + 1, n do order[i] = 0 end
  ent.orderN = kept
  if freed and world.delay.n > 0 then dropDelays(world) end
  local cache = world.cache
  if cache.allyN > 0 then
    local ally, k = cache.ally, 0
    for i = 1, cache.allyN do
      local s = ally[i]
      if alive[s] then
        k = k + 1
        ally[k] = s
      end
    end
    for i = k + 1, cache.allyN do ally[i] = 0 end
    cache.allyN = k
  end
  local c = ent.count
  while c > 0 and not alive[c] do c = c - 1 end
  ent.count = c
end

-- Counting sort of live enemies into grid cells, in spawn order within a
-- cell. Positions are clamped into the arena for indexing only.
function World.rebuildGrid(world)
  local ent, grid = world.ent, world.grid
  grid.stale = false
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
