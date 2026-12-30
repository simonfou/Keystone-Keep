local addonName, ns = ...

-- Public simulation API. See the contract in each function's comment; the
-- presentation reads world fields directly and never writes them.

local Sim = ns.Sim
local Int = Sim.Int
local Rng = Sim.Rng
local World = Sim.World
local Step = Sim.Step
local Snapshot = Sim.Snapshot
local Mods = Sim.Mods
local Abil = Sim.Abil
local Trigger = Sim.Trigger
local Ally = Sim.Ally
local Draft = Sim.Draft
local Defs = Sim.Defs
local Endless = Sim.Endless

local INPUT_LIMIT = World.INPUT_LIMIT

-- Runs -----------------------------------------------------------------------

local function checkHeader(h)
  if type(h) ~= "table" then error("header must be a table", 3) end
  if not Int.isInt(h.seed) or h.seed < 1 or h.seed > Defs.SEED_MAX then error("header seed out of range", 3) end
  if not Int.isInt(h.keystone) or h.keystone < 1 or h.keystone > Defs.KEYSTONE_MAX then
    error("header keystone out of range", 3)
  end
  if type(h.class) ~= "string" or string.len(h.class) < 1 or string.len(h.class) > 32 then
    error("header class must be a short string", 3)
  end
  for i = 1, string.len(h.class) do
    local c = string.byte(h.class, i)
    if c < 32 or c > 126 then error("header class must be printable ASCII", 3) end
  end
  if h.keep ~= nil and type(h.keep) ~= "table" then error("header keep must be a table", 3) end
end

-- The content set a class runs on.
function Sim.contentFor(class)
  local sets = ns.Content.sets
  local c = sets and sets[class]
  if not c then error("no content for class " .. class, 3) end
  return c
end

-- Enemy health and damage at keystone level k: keystoneBp more per level
-- above 1, keystoneHighBp per level above keystoneHighFrom when it is set,
-- compounding, at most Defs.SCALE_MAX. A level named in keystoneSteps takes
-- that step instead. keystoneEase weakens a named level after the ladder, so
-- that the levels above it keep their scale.
local function enemyScale(spec, k)
  local f = Defs.BP
  local high = spec.keystoneHighFrom
  for level = 2, k do
    local step = spec.keystoneSteps[level]
    if step == nil then
      step = spec.keystoneBp
      if high > 0 and level > high then step = spec.keystoneHighBp end
    end
    f = Int.bp(f, Defs.BP + step)
    if f >= Defs.SCALE_MAX then
      f = Defs.SCALE_MAX
      break
    end
  end
  local ease = spec.keystoneEase[k]
  if ease then return Int.bp(f, ease) end
  return f
end

-- The affix rows active at keystone level k, in content order.
function Sim.affixesAt(spec, k)
  local list, n = {}, 0
  for i = 1, spec.affixN do
    local a = spec.affixes[i]
    if a.from <= k then
      n = n + 1
      list[n] = a
    end
  end
  return list, n
end

-- The keystone scale with the scale affixes of one target class (regular
-- enemies, or elites and bosses) folded in, as health and as damage. The
-- factors multiply into the keystone scale, never a second rounding after
-- the wave scale, so a small hit keeps its share (see World.spawnEnemy).
local function affixScale(spec, k, base, who)
  local hp, dmg = Defs.BP, Defs.BP
  local list, n = Sim.affixesAt(spec, k)
  for i = 1, n do
    local a = list[i]
    if a.kind == Defs.AFFIX_SCALE and a.who == who then
      hp = Int.bp(hp, Defs.BP + a.hpBp)
      dmg = Int.bp(dmg, Defs.BP + a.dmgBp)
    end
  end
  return Int.clamp(Int.bp(base, hp), 1, Defs.SCALE_MAX), Int.clamp(Int.bp(base, dmg), 1, Defs.SCALE_MAX)
end

-- Enemy health and damage scales at level k (bp), for elites and bosses
-- when big, regular enemies otherwise: what a world at k spawns by.
function Sim.scalesAt(spec, k, big)
  return affixScale(spec, k, enemyScale(spec, k), big and Defs.AFFIX_BOSSES or Defs.AFFIX_REGULAR)
end

-- The Mortal Wound stacks on the tower now (0 once they have lapsed).
function Sim.woundStacks(world)
  if world.woundN > 0 and world.woundUntil > world.tick then return world.woundN end
  return 0
end

-- Whether enemy slot s hits and bolts harder under Wild Rage (Raging) now:
-- the affix is active and s is at or under the low mark, an end boss
-- excepted. The rule the enemy's attacks read (Enemy.lua); a keep slot is
-- never asked there, so its answer for one means nothing.
function Sim.raging(world, s)
  return Sim.Enemy.raging(world, s)
end

-- Rebuilds the values a world derives from its saved state.
local function rebuildCache(world)
  local cache = world.cache
  cache.hCrit = Rng.find(world, Rng.CRIT, 0)
  cache.hProc = Rng.find(world, Rng.PROC, 0)
  cache.hPick = Rng.find(world, Rng.PICK, 0)
  local k = world.header.keystone
  cache.enemyBp = enemyScale(world.spec, k)
  cache.hpReg, cache.dmgReg = affixScale(world.spec, k, cache.enemyBp, Defs.AFFIX_REGULAR)
  cache.hpBig, cache.dmgBig = affixScale(world.spec, k, cache.enemyBp, Defs.AFFIX_BOSSES)
  cache.woundBp, cache.woundMax, cache.woundTicks = 0, 0, 0
  local list, n = Sim.affixesAt(world.spec, k)
  for i = 1, n do
    local a = list[i]
    if a.kind == Defs.AFFIX_WOUND then cache.woundBp, cache.woundMax, cache.woundTicks = a.stepBp, a.stacks, a.ticks end
  end
  cache.rageBp = 0
  for i = 1, n do
    if list[i].kind == Defs.AFFIX_RAGE then cache.rageBp = list[i].bp end
  end
  cache.bolBp, cache.bolMax, cache.bolRadius = 0, 0, 0
  for i = 1, n do
    local a = list[i]
    if a.kind == Defs.AFFIX_BOLSTER then cache.bolBp, cache.bolMax, cache.bolRadius = a.bp, a.stacks, a.radius end
  end
  cache.ultimate = Sim.ultimateOf(world.spec, world.header)
  local ent = world.ent
  cache.bossN = 0
  for i = 1, ent.orderN do
    local s = ent.order[i]
    if ent.alive[s] and ent.team[s] == World.TEAM_ENEMY and Int.hasBit(ent.flags[s], Defs.FLAG_BOSS) then
      cache.bossN = cache.bossN + 1
    end
  end
  World.rebuildAllies(world)
  Mods.rebuild(world)
  Trigger.rebuild(world)
  cache.dirty = true
end

-- header = { seed = 1 .. 2^31 - 2, keystone = 1, class = "TEST", nodes,
-- keep, ult }; class names a content set in ns.Content.sets. The loadout
-- is optional: nodes, the class tree nodes owned (the sum of 2^(id - 1));
-- keep, each Keep node's rank in content order; ult, the id of the owned
-- node whose ultimate the run takes (0: the tower's own, if any). The
-- world keeps a copy with fmt, sim and content added. spec, optional, is
-- the class's compiled content, which a caller that keeps its compiled
-- specs passes to skip the compile; without it the class's set is
-- compiled.
function Sim.newRun(header, spec)
  checkHeader(header)
  spec = spec or Sim.compile(Sim.contentFor(header.class))
  local keep = {}
  if header.keep then
    local keys, n = Int.sortedKeys(header.keep)
    for i = 1, n do
      local k = keys[i]
      if not Int.isInt(k) or k < 1 or k > spec.keepN then error("header keep out of range", 2) end
    end
  end
  -- Only a missing field means 0; any other value must pass the checks.
  for i = 1, spec.keepN do
    local r = header.keep and header.keep[i]
    if r == nil then r = 0 end
    keep[i] = r
  end
  local nodes, ult = header.nodes, header.ult
  if nodes == nil then nodes = 0 end
  if ult == nil then ult = 0 end
  local h = {
    seed = header.seed, keystone = header.keystone, class = header.class,
    nodes = nodes, keep = keep, ult = ult,
    fmt = Sim.FMT, sim = Sim.SIM_VERSION, content = spec.hash,
  }
  local bad = Sim.checkLoadout(spec, h)
  if bad then error(bad, 2) end
  local world = World.alloc(spec, h)
  local first = Rng.firstWords(h.seed)
  Rng.addStream(world, Rng.COMBAT, 0, first)
  Rng.addStream(world, Rng.DRAFT, 0, first)
  Rng.addStream(world, Rng.AFFIX, 0, first)
  Rng.addStream(world, Rng.CRIT, 0, first)
  Rng.addStream(world, Rng.PROC, 0, first)
  Rng.addStream(world, Rng.PICK, 0, first)
  for w = 1, spec.waveN do Rng.addStream(world, Rng.SPAWN, w, first) end
  if spec.cardN > 0 then
    for w = 1, spec.waveN - 1 do Rng.addStream(world, Rng.DRAFT, w, first) end
  end
  local tower = World.spawnTower(world)
  for i = 1, spec.tower.abilityN do Abil.add(world, spec.tower.abilities[i], tower, 1) end
  if Sim.ownsPlaceable(spec, h) then Abil.add(world, spec.tower.placeable, tower, 1) end
  local u = Sim.ultimateOf(spec, h)
  if u > 0 then Abil.add(world, u, tower, 1) end
  for c = 1, spec.counterN do world.ctr.value[c] = spec.counters[c].start end
  -- Kit cards are owned from the start; their abilities are the tower's.
  local picks = world.card.picks
  for c = 1, spec.cardN do
    if spec.cards[c].kit == 1 then picks[c] = 1 end
  end
  -- So are tree nodes, once each, and Keep nodes, once per rank: their
  -- abilities join the tower, or the ward they name.
  for i = 1, spec.nodeN do
    if Sim.ownsNode(spec, h, i) then
      local c = spec.nodes[i].card
      picks[c] = 1
      local card = spec.cards[c]
      if card.onWard == 0 and card.onPets == 0 then
        for k = 1, card.abilityN do Abil.add(world, card.abilities[k], tower, 1) end
      end
    end
  end
  for i = 1, spec.keepN do picks[spec.keep[i].card] = h.keep[i] end
  -- The run's draft uses come from its Keep ranks.
  world.draft.refresh, world.draft.banish = Sim.draftUses(spec, h)
  local elem = world.elem
  for i = 1, spec.tower.totemN do
    local w = spec.tower.totems[i]
    local e = spec.wards[w].elem
    elem.spec[e] = w
    elem.rank[e] = 1
  end
  rebuildCache(world)
  Draft.towerHealth(world)
  Ally.dropAll(world)
  local sched = world.sched
  for g = 1, spec.groupN do
    sched.left[g] = World.groupFull(world, g)
    sched.nextAt[g] = spec.groupAt[g]
    -- An alternative's spawns count once it is picked.
    if spec.groupAlt[g] == 0 then sched.remaining = sched.remaining + sched.left[g] end
  end
  Draft.start(world)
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

-- The inputs logged with the world's tick, counted back from the end of
-- the log, up to World.QUEUE_MAX.
local function loggedNow(world)
  local log, tick, max = world.inputLog, world.tick, World.QUEUE_MAX
  local n, m = 0, log.n
  while m > 0 and n < max and log.tick[m] == tick do
    n = n + 1
    m = m - 1
  end
  return n
end

-- Queues an input for the start of the next tick and logs it with that tick.
-- An endless input is the exception: taken only by a won run that can go
-- on (Endless.canStart), with no argument, it is logged with the world's
-- tick and applied at once, since a won world never steps.
-- Returns false when the run is over, the input does not fit the draft,
-- or the log already holds World.QUEUE_MAX inputs of this tick: while a
-- draft is open only a pick, a refresh or a banish is taken, each only
-- when the draft as it stands allows it (Draft.canPick, Draft.canRefresh,
-- Draft.canBanish), and none of them otherwise; in a wave draft the last
-- of a tick's QUEUE_MAX places takes only Skip, which always applies, so
-- a draft never runs out of inputs that close it. No check reads the
-- queue: the inputs already queued for the draft only lower what it
-- allows when they apply, and a replay that queues every input of a tick
-- before its step logs them as they were, so it accepts each of them
-- again and its queue holds them all. (The queue holds only inputs logged
-- with the world's tick, so its own bound never decides.)
function Sim.queueInput(world, kind, a, b)
  local code = Step.INPUT_CODE[kind]
  if not code then error("unknown input kind", 2) end
  if not checkArg(a) or not checkArg(b) then error("input arguments must be integers or nil", 2) end
  if kind == "endless" then
    if a ~= nil or b ~= nil or not Endless.canStart(world) then return false end
    local log = world.inputLog
    local m = log.n + 1
    log.n = m
    log.tick[m], log.kind[m], log.mask[m], log.a[m], log.b[m] = world.tick, kind, 0, nil, nil
    Endless.start(world)
    return true
  end
  if world.status ~= "running" then return false end
  if kind == "pick" then
    if not Draft.canPick(world, a) then return false end
  elseif kind == "refresh" then
    if a ~= nil or b ~= nil or not Draft.canRefresh(world) then return false end
  elseif kind == "banish" then
    if b ~= nil or not Draft.canBanish(world, a) then return false end
  elseif world.draft.open == 1 then
    return false
  end
  local logged = loggedNow(world)
  if logged >= World.QUEUE_MAX then return false end
  if logged == World.QUEUE_MAX - 1 and world.draft.open == 1 and world.draft.n > 0
    and not (kind == "pick" and a == 0) then
    return false
  end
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

-- From now on no hit hurts world's tower, for testing. An Endless run
-- still ends at its enrage. A snapshot does not hold this: whoever
-- restores one sets it again.
function Sim.makeInvincible(world)
  world.invincible = true
end

-- Marks a run whose step raised an error; the driver keeps its last good
-- snapshot.
function Sim.fault(world)
  world.status = "faulted"
end

function Sim.snapshot(world)
  return Snapshot.write(world)
end

-- The live pets' speed, max health and Armor as a snapshot holds them
-- (nil without pets): checked against what their modifiers give once
-- the modifiers are rebuilt, since the rebuild rewrites them.
local function savedPets(world)
  if world.spec.petN == 0 then return nil end
  local ent, out, n = world.ent, {}, 0
  for i = 1, ent.orderN do
    local s = ent.order[i]
    if ent.role[s] == Defs.ROLE_PET then
      out[n + 1] = ent.speed[s]
      out[n + 2] = ent.maxHp[s]
      out[n + 3] = ent.armor[s]
      n = n + 3
    end
  end
  return out
end

-- Whether every live pet's speed, max health and Armor in the snapshot
-- are those its spec and modifiers give.
local function samePets(world, saved)
  local ent, pets, k = world.ent, world.spec.pets, 0
  for i = 1, ent.orderN do
    local s = ent.order[i]
    if ent.role[s] == Defs.ROLE_PET then
      local ps = pets[ent.spec[s]]
      if saved[k + 1] ~= Ally.petSpeed(world, ps) or saved[k + 2] ~= Ally.petHp(world, ps)
        or saved[k + 3] ~= Ally.petArmor(world, ps) then
        return false
      end
      k = k + 3
    end
  end
  return true
end

-- The snapshot names its class and the hash of that class's content; it
-- resumes on the class's set only while the set still has that hash.
-- specOf(class), optional, returns the class's compiled content or nil: a
-- caller that keeps its compiled specs passes it to skip the compile.
-- Without it the class's set is compiled once.
function Sim.restore(s, specOf)
  local world, err = Snapshot.read(s, function(h, class)
    local spec
    if specOf then
      spec = specOf(class)
    else
      local sets = ns.Content.sets
      local c = sets and sets[class]
      if c then spec = Sim.compile(c) end
    end
    if not spec then return nil, "snapshot names a class with no content" end
    if spec.hash ~= h.content then return nil, "snapshot made with other content" end
    return spec
  end)
  if world then
    local pets = savedPets(world)
    rebuildCache(world)
    -- The damage of the wave under way is only partly to come.
    world.cache.tally.first = world.wave + 1
    -- Checked once the modifiers are rebuilt.
    if world.ent.maxHp[world.towerSlot] ~= Draft.maxHealth(world) then return nil, "snapshot health out of range" end
    if world.ent.armor[world.towerSlot] ~= Draft.armor(world) then return nil, "snapshot armor out of range" end
    if pets and not samePets(world, pets) then return nil, "snapshot pet out of range" end
    local c = world.cache
    local bolster = world.ent.bolster
    for i = 1, world.ent.top do
      if bolster[i] < 0 or bolster[i] > c.bolMax then return nil, "snapshot bolster out of range" end
    end
    if world.woundN < 0 or world.woundN > c.woundMax or world.woundUntil < 0 or world.woundUntil > world.tick + c.woundTicks
      or world.woundCarry < 0 or world.woundCarry >= Defs.BP then
      return nil, "snapshot wound out of range"
    end
    if world.mitCarry < 0 or world.mitCarry >= Defs.BP then return nil, "snapshot mitigation out of range" end
  end
  return world, err
end

function Sim.hash(world)
  return Snapshot.hash(world)
end

-- Calls fn(kind, a, b, x, y, v) for each pending event, oldest first, then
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
    fn(ev.kind[i], ev.a[i], ev.b[i], ev.x[i], ev.y[i], ev.v[i])
  end
end
