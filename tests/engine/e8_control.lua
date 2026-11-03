-- Control: pull and knock, lockouts from any hit, attack slows and
-- disarms, breakable stuns and freezes with the frozen mark, marks a keep
-- buff grants, duration modifiers on control, and an Area whose inner
-- bound is another ability's radius. Built on small content of its own,
-- registered at load as Content.sets.CTL_*.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local World, Effect, Buff, Target, Snapshot = Sim.World, Sim.Effect, Sim.Buff, Sim.Target, Sim.Snapshot
local test, eq, check = T.test, T.eq, T.check

local NEAR = { { filter = D.F_ANY, score = D.S_NEAREST } }
local LOCAL = D.TAG_LOCAL
local ULT = D.TAG_ULT
local SUB = World.SUB
-- Enemy specs: a melee grunt hitting for 40 every 20 ticks, an archer
-- shooting from range 30, a caster whose bolt deals 50 after 40 ticks, an
-- elite grunt, a boss grunt and a boss caster.
local GRUNT, ARCHER, CASTER, ELITE, BOSS, BOSS_CASTER = 1, 2, 3, 4, 5, 6

-- A tower of 100000 health and no Armor, no crits, enemies parked by the
-- tests and a single wave far away. extra(c) adjusts the content.
local function base(abilities, extra)
  local c = {
    rules = { spawnRadius = 100, armorK = 100 },
    unit = 100,
    tower = { kind = 1, x = 0, y = 0, radius = 8, hp = 100000, armor = 0, abilities = {},
      mods = { { stat = D.M_CRIT, value = -500 } } },
    abilities = {},
    statuses = { { id = 1, duration = 200, period = 10, power = 100, school = D.SHADOW } },
    buffs = {},
    enemies = {
      { kind = 2, hp = 1000000, armor = 0, radius = 2, speed = 100, damage = 40, cooldown = 20, range = 0 },
      { kind = 3, hp = 1000000, armor = 0, radius = 2, speed = 100, damage = 30, cooldown = 20, range = 30 },
      { kind = 4, hp = 1000000, armor = 0, radius = 2, speed = 100, damage = 0, cooldown = 100000, range = 30,
        castKind = D.CAST_BOLT, castTicks = 40, castEvery = 100000, castPower = 50 },
      { kind = 5, hp = 1000000, armor = 0, radius = 2, speed = 100, damage = 40, cooldown = 20, range = 0,
        flags = D.FLAG_ELITE },
      { kind = 6, hp = 1000000, armor = 0, radius = 4, speed = 100, damage = 40, cooldown = 20, range = 0,
        flags = D.FLAG_BOSS },
      { kind = 7, hp = 1000000, armor = 0, radius = 4, speed = 100, damage = 0, cooldown = 100000, range = 30,
        flags = D.FLAG_BOSS, castKind = D.CAST_BOLT, castTicks = 40, castEvery = 100000, castPower = 50 },
    },
    waves = { { at = 100000, groups = { { enemy = 2, count = 1, every = 1, delay = 0 } } } },
  }
  for i, a in ipairs(abilities) do
    c.abilities[i] = a
    if not a.notOnTower then c.tower.abilities[#c.tower.abilities + 1] = a.id end
    a.notOnTower = nil
  end
  if extra then extra(c) end
  return c
end

-- A row that fires only when a test readies it: a strike of range 90 at
-- the nearest enemy, of no power unless given.
local function button(id, more)
  local a = { id = id, act = D.ACT_STRIKE, cd = 1000, delay = 100000, range = 90, school = D.FROST,
    tags = D.TAG_SPELL, power = 0, sel = NEAR }
  for k, v in pairs(more or {}) do a[k] = v end
  return a
end

local sets = ns.Content.sets

local function run(class, seed)
  return Sim.newRun({ seed = seed or 7, keystone = 1, class = class })
end

-- Parks an enemy of spec e at (x, y), in reach of its attack: it attacks
-- the tower at once, then on its cooldown.
local function park(w, e, x, y)
  local s = World.spawnEnemy(w, e, 0)
  w.ent.x[s], w.ent.y[s] = x * 256, y * 256
  w.ent.dist[s], w.ent.speed[s] = 0, 0
  w.grid.stale = true
  return s
end

-- An enemy on ray dir at dist units, standing still.
local function onRay(w, e, dir, dist)
  local s = World.spawnEnemy(w, e, dir, dist * SUB)
  w.ent.speed[s] = 0
  return s
end

-- Steps once; returns the events of the step, as { kind, a, b, x, y, v }.
local function step(w)
  Sim.drainEvents(w, function() end)
  Sim.step(w)
  local out = {}
  Sim.drainEvents(w, function(kind, a, b, x, y, v) out[#out + 1] = { kind = kind, a = a, b = b, x = x, y = y, v = v } end)
  return out
end

local function only(evs, kind, b)
  local out = {}
  for _, e in ipairs(evs) do
    if e.kind == kind and (b == nil or e.b == b) then out[#out + 1] = e end
  end
  return out
end

local function rowOf(w, id) return T.ownedRow(w, id, w.towerSlot) end

-- Readies ability id and steps once: it fires in step 6, after the
-- enemies' phase, so its control holds from the next tick's phase.
local function press(w, id)
  w.abl.acc[rowOf(w, id)] = 0
  return step(w)
end

local function rejects(content, msg)
  local ok, err = pcall(Sim.compile, content)
  check(not ok, msg .. ": accepted")
  eq(err, msg, "the rule that fires")
end

local function accepts(content, what)
  local ok, err = pcall(Sim.compile, content)
  check(ok, what .. ": " .. tostring(err))
end

local function reason(w)
  local _, err = Sim.restore(Sim.snapshot(w))
  return err
end

-- The ticks at which enemy slot s hit the tower over n steps.
local function attackTicks(w, s, n)
  local out = {}
  local id, tid = w.ent.id[s], w.ent.id[w.towerSlot]
  for _ = 1, n do
    local t = w.tick
    for _, e in ipairs(step(w)) do
      if e.kind == "hit" and e.a == id and e.b == tid then out[#out + 1] = t end
    end
  end
  return out
end

---------------------------------------------------------------------------
-- Pull and knock

sets.CTL_MOVE = base({
  button(1, { pull = 1 }),
  button(2, { knock = 25 }),
  button(3, { knock = 25, tags = D.TAG_SPELL + ULT }),
  button(4, { pull = 1, tags = D.TAG_SPELL + ULT }),
})

test("pull: a ranged enemy turns melee, walks in to the contact ring and attacks there", function()
  local w = run("CTL_MOVE")
  local s = onRay(w, ARCHER, 0, 40)
  w.ent.speed[s] = 100
  local evs = press(w, 1)
  eq(w.ent.range[s], 0, "melee now")
  eq(w.ent.stop[s], (8 + 2) * SUB, "it stops at the tower's contact ring")
  local pull = only(evs, "pull")
  eq(#pull, 1, "one pull event")
  eq(pull[1].a .. " " .. pull[1].v, w.ent.id[s] .. " " .. 10 * SUB, "the enemy and its new stop")
  check(Target.hasMark(w, s, D.MARK_MELEE), "it carries the melee mark")
  local hits = attackTicks(w, s, 200)
  check(#hits > 0, "it reaches the tower and attacks")
  eq(w.ent.dist[s], 10 * SUB, "from the contact ring")
  -- A melee enemy is left as it is.
  local g = onRay(w, GRUNT, 64, 40)
  local stop = w.ent.stop[g]
  eq(#only(press(w, 1), "pull"), 0, "no pull event for a melee enemy")
  eq(w.ent.stop[g], stop, "its stop unchanged")
end)

test("pull: a caster keeps its cast, and its bolt fizzles out of reach", function()
  local w = run("CTL_MOVE")
  local s = onRay(w, CASTER, 0, 30)
  step(w)
  local ends = w.ent.castEnd[s]
  check(ends > 0, "it casts")
  press(w, 1)
  eq(w.ent.castEnd[s], ends, "the cast goes on")
  local fizzled = false
  while w.tick < ends + 1 do
    for _, e in ipairs(step(w)) do
      if e.kind == "castStop" and e.a == w.ent.id[s] then fizzled = true end
      check(not (e.kind == "cast" and e.a == w.ent.id[s]), "no bolt lands")
    end
  end
  check(fizzled, "the bolt fizzles")
end)

test("knock: along its ray, at most to the spawn ring; its cast is cancelled", function()
  local w = run("CTL_MOVE")
  local s = onRay(w, CASTER, 64, 30)
  step(w)
  check(w.ent.castEnd[s] > 0, "it casts")
  local evs = press(w, 2)
  eq(w.ent.dist[s], 55 * SUB, "25 units farther")
  eq(w.ent.x[s] .. " " .. w.ent.y[s], math.floor(Sim.Int.UX[65] * 55 * SUB / Sim.Int.UNIT) .. " "
    .. math.floor(Sim.Int.UY[65] * 55 * SUB / Sim.Int.UNIT), "on its ray")
  eq(w.ent.castEnd[s], 0, "the cast cancelled")
  eq(#only(evs, "castStop"), 1, "a castStop event")
  local k = only(evs, "knock")
  eq(#k, 1, "one knock event")
  eq(k[1].v, 55 * SUB, "with its new distance")
  -- Capped at the spawn ring.
  w.ent.dist[s] = 90 * SUB
  press(w, 2)
  eq(w.ent.dist[s], 100 * SUB, "the spawn ring")
  -- A direct knock leaves the grid stale.
  local g = onRay(w, GRUNT, 0, 20)
  w.grid.stale = false
  Effect.displace(w, g, 0, 10 * SUB, 0)
  check(w.grid.stale, "the grid goes stale")
end)

test("knock: an enemy off its ray goes straight away from the tower", function()
  local w = run("CTL_MOVE")
  local s = park(w, GRUNT, 30, 40)
  w.ent.seek[s] = 1
  w.ent.dist[s] = 50 * SUB
  Effect.displace(w, s, 0, 10 * SUB, 0)
  eq(w.ent.x[s] .. " " .. w.ent.y[s], 36 * SUB .. " " .. 48 * SUB, "60 units out on the same line")
  eq(w.ent.dist[s], 60 * SUB, "its distance")
end)

test("pull and knock: a boss never moves; either cancels its cast unless an ultimate's", function()
  local w = run("CTL_MOVE")
  local s = onRay(w, BOSS_CASTER, 0, 30)
  step(w)
  local x, y = w.ent.x[s], w.ent.y[s]
  local ends = w.ent.castEnd[s]
  check(ends > 0, "it casts")
  press(w, 3)
  eq(w.ent.castEnd[s], ends, "an ultimate's knock leaves the cast")
  press(w, 4)
  eq(w.ent.castEnd[s], ends, "an ultimate's pull too")
  local evs = press(w, 2)
  eq(w.ent.castEnd[s], 0, "a knock cancels it")
  eq(w.ent.x[s] .. " " .. w.ent.y[s] .. " " .. w.ent.dist[s], x .. " " .. y .. " " .. 30 * SUB, "never moved")
  eq(#only(evs, "knock"), 0, "no knock event")
  w.ent.castEnd[s] = w.tick + 10
  press(w, 1)
  eq(w.ent.castEnd[s], 0, "a pull cancels it")
  eq(w.ent.range[s], 30 * SUB, "and leaves its range")
end)

---------------------------------------------------------------------------
-- Lockouts

sets.CTL_LOCK = base({
  button(1, { lockTicks = 50 }),
  button(2, { lockTicks = 50, tags = D.TAG_SPELL + ULT }),
  { id = 3, act = D.ACT_INTERRUPT, cd = 1000, delay = 100000, range = 90, school = D.ARCANE, lockTicks = 50 },
  button(4, { lockTicks = 10 }),
})

test("lockout: any hit with lockTicks locks a caster out, casting or not", function()
  local w = run("CTL_LOCK")
  local s = park(w, CASTER, 20, 0)
  w.ent.castCd[s] = 5
  local t = w.tick
  local evs = press(w, 1)
  eq(w.ent.lockUntil[s], t + 1 + 50, "50 of its phases from the next")
  local lock = only(evs, "control", Effect.CTL_LOCK)
  eq(#lock, 1, "a lockout control event")
  eq(lock[1].v, t + 51, "with its end")
  local started
  while not started and w.tick < t + 100 do
    local now = w.tick
    for _, e in ipairs(step(w)) do
      if e.kind == "castStart" and e.a == w.ent.id[s] then started = now end
    end
  end
  eq(started, t + 51, "its first cast once the lockout ends")
  -- Casting: cancelled and locked.
  t = w.tick
  evs = press(w, 1)
  eq(w.ent.castEnd[s], 0, "the cast cancelled")
  eq(#only(evs, "castStop"), 1, "a castStop event")
  eq(w.ent.lockUntil[s], t + 51, "and locked")
end)

test("lockout: an ultimate's leaves a boss alone; any other cancels and locks it", function()
  local w = run("CTL_LOCK")
  local s = park(w, BOSS_CASTER, 20, 0)
  step(w)
  local ends = w.ent.castEnd[s]
  check(ends > 0, "it casts")
  press(w, 2)
  eq(w.ent.castEnd[s] .. " " .. w.ent.lockUntil[s], ends .. " 0", "an ultimate's lockout")
  local t = w.tick
  press(w, 1)
  eq(w.ent.castEnd[s] .. " " .. w.ent.lockUntil[s], "0 " .. (t + 51), "another's")
end)

test("lockout: an Interrupt still locks only the cast it stops", function()
  local w = run("CTL_LOCK")
  local s = park(w, CASTER, 20, 0)
  w.ent.castCd[s] = 500
  step(w)
  check(Sim.Abil.fireAt(w, rowOf(w, 3), s, D.BP, 0, 0), "fired at a caster that is not casting")
  eq(w.ent.lockUntil[s], 0, "no lockout")
end)

test("lockout: a shorter lockout leaves a longer one in place", function()
  local w = run("CTL_LOCK")
  local s = park(w, CASTER, 20, 0)
  w.ent.castCd[s] = 500
  local t = w.tick
  press(w, 1)
  eq(w.ent.lockUntil[s], t + 51, "locked for 50")
  local evs = press(w, 4)
  eq(w.ent.lockUntil[s], t + 51, "a 10-tick lockout keeps it")
  eq(#only(evs, "control", Effect.CTL_LOCK), 0, "and sends no event")
  t = w.tick
  w.ent.lockUntil[s] = t + 5
  press(w, 4)
  eq(w.ent.lockUntil[s], t + 11, "a longer one replaces a shorter")
end)

---------------------------------------------------------------------------
-- Attack slows

sets.CTL_ATK = base({
  button(1, { atkSlowBp = 2000, atkSlowTicks = 200 }),
  button(2, { atkSlowBp = 10000, atkSlowTicks = 60 }),
  button(3, { atkSlowBp = 2000, atkSlowTicks = 20, ctr = 1, cost = 1, spendAll = 1, controlPerPoint = 20 }),
}, function(c)
  c.counters = { { id = 1, cap = 5 } }
end)

test("attack slow: 20% longer between attacks while it lasts, with a control event of kind 4", function()
  local w = run("CTL_ATK")
  local s = park(w, GRUNT, 10, 0)
  local first = attackTicks(w, s, 1)
  eq(#first, 1, "an attack at once")
  local t = w.tick
  local evs = press(w, 1)
  local c = only(evs, "control", 4)
  eq(#c, 1, "one attack slow event")
  eq(c[1].v, t + 201, "200 of its phases from the next")
  eq(w.ent.atkSlowBp[s] .. " " .. w.ent.atkSlowUntil[s], "2000 " .. (t + 201), "on the enemy")
  local hits = attackTicks(w, s, 150)
  -- The cooldown running when it landed is kept; each later one is 24.
  eq(hits[1], first[1] + 20, "the running cooldown")
  for i = 2, #hits do eq(hits[i] - hits[i - 1], 24, "20 ticks + 20%") end
  check(#hits >= 5, "attacks: " .. #hits)
end)

test("attack slow: 10000 disarms until it ends; the strongest wins, then the longer", function()
  local w = run("CTL_ATK")
  local s = park(w, GRUNT, 10, 0)
  attackTicks(w, s, 1)
  local t = w.tick
  press(w, 2)
  local hits = attackTicks(w, s, 100)
  eq(hits[1], t + 61, "no attack until the disarm ends, then at once")
  eq(hits[2] - hits[1], 20, "its plain cooldown after")
  -- Strongest, then longer.
  local g = park(w, GRUNT, 0, 10)
  Effect.applyAtkSlow(w, g, 3000, 50)
  local u = w.ent.atkSlowUntil[g]
  Effect.applyAtkSlow(w, g, 2000, 200)
  eq(w.ent.atkSlowBp[g] .. " " .. w.ent.atkSlowUntil[g], "3000 " .. u, "a weaker one is ignored")
  Effect.applyAtkSlow(w, g, 3000, 80)
  eq(w.ent.atkSlowUntil[g], u + 30, "an equal longer one extends it")
  Effect.applyAtkSlow(w, g, 4000, 10)
  eq(w.ent.atkSlowBp[g], 4000, "a stronger one takes over")
end)

test("attack slow: halved on a boss, so a disarm only slows it", function()
  local w = run("CTL_ATK")
  local s = park(w, BOSS, 10, 0)
  attackTicks(w, s, 1)
  press(w, 2)
  eq(w.ent.atkSlowBp[s], 5000, "half")
  local hits = attackTicks(w, s, 80)
  check(#hits >= 2, "it still attacks")
  eq(hits[2] - hits[1], 30, "20 ticks + 50%")
end)

test("attack slow: a finisher's controlPerPoint lengthens it per point above the cost", function()
  local w = run("CTL_ATK")
  local s = park(w, GRUNT, 10, 0)
  w.ctr.value[1] = 5
  local t = w.tick
  press(w, 3)
  eq(w.ent.atkSlowUntil[s], t + 1 + 20 + 4 * 20, "20 ticks and 20 per point above the cost")
  w.ctr.value[1] = 1
  local g = park(w, GRUNT, 0, 6)
  t = w.tick
  press(w, 3)
  eq(w.ent.atkSlowUntil[g], t + 1 + 20, "at the cost, its own ticks")
end)

---------------------------------------------------------------------------
-- Breakable stuns and freezes

local FROSTT = LOCAL * 2
sets.CTL_STUN = base({
  button(1, { stunTicks = 100, breakable = 1 }),
  button(2, { power = 10000, school = D.FIRE }),
  button(3, { status = 1 }),
  button(4, { stunTicks = 100, freeze = 1 }),
  button(5, { stunTicks = 100, freeze = 1, tags = D.TAG_SPELL + ULT }),
  button(6, { stunTicks = 100 }),
  button(7, { power = 10000, stunTicks = 100, breakable = 1 }),
  button(8, { stunTicks = 1, freeze = 1 }),
  button(9, { power = 10000, critMark = D.MARK_FROZEN, tags = D.TAG_SPELL + FROSTT }),
  button(10, { power = 10000, vsMark = D.MARK_FROZEN, vsBp = 10000, tags = D.TAG_SPELL + FROSTT }),
  button(11, { power = 10000, critMark = D.MARK_FROZEN }),
}, function(c)
  c.buffs = { { id = 1, duration = 500, charges = 1, consumeTag = FROSTT, marks = D.MARK_FROZEN } }
end)

test("breakable stun: the next damage ends it, then immunity; its own hit does not", function()
  local w = run("CTL_STUN")
  local s = park(w, GRUNT, 10, 0)
  step(w)
  local t = w.tick
  local evs = press(w, 1)
  eq(w.ent.stunUntil[s], t + 101, "stunned")
  eq(w.ent.ctlBits[s], D.CTL_BREAKABLE, "breakable")
  eq(#only(evs, "control", Effect.CTL_STUN), 1, "a stun event")
  step(w)
  eq(w.ent.stunUntil[s], t + 101, "nothing breaks it while nothing hurts it")
  t = w.tick
  evs = press(w, 2)
  eq(w.ent.stunUntil[s], t + 1, "a hit ends it from the next phase")
  eq(w.ent.immuneUntil[s], t + 1 + D.CC_IMMUNE_TICKS, "immunity follows")
  eq(w.ent.ctlBits[s], 0, "its kind clears")
  local c = only(evs, "control", Effect.CTL_STUN)
  eq(#c, 1, "a control event")
  eq(c[1].v, t + 1, "ending it")
  local hits = attackTicks(w, s, 25)
  check(#hits >= 1, "it acts again")
  -- A stun with a power: the hit lands before the stun, which holds.
  local g = park(w, GRUNT, 0, 6)
  t = w.tick
  press(w, 7)
  eq(w.ent.stunUntil[g], t + 101, "its own hit does not break it")
end)

test("breakable stun: a damage-over-time tick ends it before the enemy acts", function()
  local w = run("CTL_STUN")
  local s = park(w, GRUNT, 10, 0)
  step(w)
  press(w, 3)
  local t = w.tick
  press(w, 1)
  check(w.ent.stunUntil[s] > t + 50, "stunned")
  local broke
  while not broke and w.tick < t + 30 do
    local now = w.tick
    step(w)
    if w.ent.ctlBits[s] == 0 then broke = now end
  end
  check(broke, "a tick broke it")
  eq(w.ent.stunUntil[s], broke, "its phase in that tick is free")
end)

local MEL = LOCAL * 16
sets.CTL_GOUGE = base({
  button(1, { power = 3000, stunTicks = 80, breakable = 1, tags = D.TAG_SPELL + MEL }),
  button(2, { power = 5000, tags = D.TAG_SPELL + MEL }),
  button(3, { power = 2000, passive = 1, cd = 1, delay = nil }),
}, function(c)
  c.tower.triggers = { { on = D.ON_HIT, tag = MEL, effect = D.EFF_EXTRA, a = 3, b = 1, c = 10000 } }
end)

test("breakable stun: the procs of its own firing do not break it; the next firing does", function()
  local w = run("CTL_GOUGE")
  local s = park(w, GRUNT, 10, 0)
  step(w)
  local t = w.tick
  local evs = press(w, 1)
  local hits = 0
  for _, e in ipairs(evs) do
    if e.kind == "hit" and e.b == w.ent.id[s] then hits = hits + 1 end
  end
  eq(hits, 2, "its hit and the on-hit proc's")
  eq(w.ent.stunUntil[s] .. " " .. w.ent.ctlBits[s], (t + 81) .. " " .. D.CTL_BREAKABLE, "the stun holds")
  eq(w.cache.freshN .. " " .. w.cache.fresh[s], "0 0", "nothing held past the firing")
  t = w.tick
  press(w, 2)
  eq(w.ent.stunUntil[s] .. " " .. w.ent.ctlBits[s], (t + 1) .. " 0", "a later firing breaks it")
  -- Readied in the same tick, the strike after it in row order is another
  -- firing: it breaks the stun.
  local w2 = run("CTL_GOUGE")
  local g = park(w2, GRUNT, 10, 0)
  step(w2)
  t = w2.tick
  w2.abl.acc[rowOf(w2, 1)] = 0
  w2.abl.acc[rowOf(w2, 2)] = 0
  step(w2)
  eq(w2.ent.stunUntil[g] .. " " .. w2.ent.ctlBits[g], (t + 1) .. " 0", "broken by the next row's firing")
end)

test("freeze: half the ticks on an elite (at least 1), the frozen mark while it holds", function()
  local w = run("CTL_STUN")
  local s = park(w, GRUNT, 10, 0)
  local e = park(w, ELITE, 40, 0)
  step(w)
  local t = w.tick
  w.ent.speed[e] = 0
  press(w, 4)
  eq(w.ent.stunUntil[s], t + 101, "full on a plain enemy")
  eq(w.ent.ctlBits[s], D.CTL_FROZEN, "a freeze")
  step(w)
  check(Target.hasMark(w, s, D.MARK_FROZEN) and Target.hasMark(w, s, D.MARK_STUNNED), "frozen and stunned")
  check(not Target.hasMark(w, e, D.MARK_FROZEN), "the elite is not")
  Effect.applyControl(w, e, 0, 0, 0, 100, 0, D.CTL_FROZEN)
  eq(w.ent.stunUntil[e], Target.nextPhase(w, e) + 50, "half on an elite")
  local f = park(w, ELITE, 0, 40)
  Effect.applyControl(w, f, 0, 0, 0, 1, 0, D.CTL_FROZEN)
  eq(w.ent.stunUntil[f], Target.nextPhase(w, f) + 1, "at least 1")
  local h = park(w, ELITE, -40, 0)
  Effect.applyControl(w, h, 0, 0, 0, 100, 0)
  eq(w.ent.stunUntil[h], Target.nextPhase(w, h) + 100, "a plain stun holds an elite in full")
  local k = park(w, ELITE, -40, 20)
  Effect.applyControl(w, k, 0, 0, 0, 100, 0, D.CTL_BREAKABLE)
  eq(w.ent.stunUntil[k], Target.nextPhase(w, k) + 100, "so does a breakable one")
  local g = park(w, GRUNT, 0, -40)
  Effect.applyControl(w, g, 0, 0, 0, 100, 0)
  step(w)
  check(Target.hasMark(w, g, D.MARK_STUNNED) and not Target.hasMark(w, g, D.MARK_FROZEN), "a plain stun")
  -- Once the freeze is over, no mark, and its kind clears as it acts.
  while w.ent.stunUntil[s] > w.tick do step(w) end
  check(not Target.hasMark(w, s, D.MARK_FROZEN), "no mark after")
  step(w)
  eq(w.ent.ctlBits[s], 0, "its kind clears once it acts")
end)

test("freeze: a boss is slowed 25% for the ticks instead, its cast cancelled unless an ultimate's", function()
  local w = run("CTL_STUN")
  local s = park(w, BOSS_CASTER, 20, 0)
  step(w)
  local ends = w.ent.castEnd[s]
  check(ends > 0, "it casts")
  local t = w.tick
  local evs = press(w, 5)
  eq(w.ent.slowBp[s] .. " " .. w.ent.slowUntil[s], D.FREEZE_BOSS_SLOW .. " " .. (t + 101), "slowed")
  eq(w.ent.castEnd[s], ends, "an ultimate's freeze leaves the cast")
  eq(#only(evs, "control", Effect.CTL_SLOW), 1, "a slow event")
  eq(w.ent.stunUntil[s] .. " " .. w.ent.ctlBits[s], "0 0", "never stunned")
  press(w, 4)
  eq(w.ent.castEnd[s], 0, "another's cancels it")
  check(not Target.hasMark(w, s, D.MARK_FROZEN), "a boss is never frozen")
  -- A plain stun gives a boss no slow.
  local b = park(w, BOSS, 0, 20)
  Effect.applyControl(w, b, 0, 0, 0, 100, 0)
  eq(w.ent.slowUntil[b], 0, "no slow from a plain stun")
end)

test("freeze: damage does not end one that is not breakable, in content that has breakable stuns", function()
  local w = run("CTL_STUN")
  check(w.spec.anyBreak == 1, "the content has a breakable stun")
  local s = park(w, GRUNT, 10, 0)
  step(w)
  local t = w.tick
  press(w, 4)
  eq(w.ent.stunUntil[s], t + 101, "frozen")
  press(w, 2)
  eq(w.ent.stunUntil[s] .. " " .. w.ent.ctlBits[s], (t + 101) .. " " .. D.CTL_FROZEN, "a hit leaves the freeze")
  local g = park(w, GRUNT, 0, 6)
  step(w)
  t = w.tick
  press(w, 6)
  eq(w.ent.stunUntil[g], t + 101, "a plain stun")
  press(w, 2)
  eq(w.ent.stunUntil[g], t + 101, "a hit leaves it too")
end)

test("stun kinds: a new stun's kind replaces the last one's", function()
  local w = run("CTL_STUN")
  local s = park(w, GRUNT, 10, 0)
  step(w)
  press(w, 4)
  eq(w.ent.ctlBits[s], D.CTL_FROZEN, "frozen")
  -- Still stunned through this tick's phase, then free to take another.
  w.ent.stunUntil[s], w.ent.immuneUntil[s] = w.tick + 1, w.tick + 1
  press(w, 6)
  eq(w.ent.ctlBits[s], 0, "a plain stun clears it")
  check(w.ent.stunUntil[s] > w.tick, "stunned")
end)

test("buff marks: a buff's mark counts for the abilities that spend it, until its charge goes", function()
  local w = run("CTL_STUN")
  local s = park(w, GRUNT, 10, 0)
  step(w)
  local function strike(id)
    local evs = press(w, id)
    for _, e in ipairs(evs) do
      if e.kind == "hit" and e.b == w.ent.id[s] then return math.floor(e.v / 2), e.v % 2 end
    end
  end
  local dmg, crit = strike(9)
  eq(dmg .. " " .. crit, "100 0", "no crit unaided")
  Buff.apply(w, w.spec.buffIndex[1])
  dmg, crit = strike(9)
  eq(dmg .. " " .. crit, "150 1", "treated as frozen: a sure crit")
  check(not Buff.active(w, w.spec.buffIndex[1]), "the charge spent")
  eq(strike(10), 100, "no bonus without the buff")
  Buff.apply(w, w.spec.buffIndex[1])
  eq(strike(10), 200, "the vs-frozen bonus with it")
  check(not Target.hasMark(w, s, D.MARK_FROZEN), "the target itself is not frozen")
  eq(Buff.marksFor(w, D.TAG_SPELL), 0, "nothing for an ability without the tag")
  -- While the buff is up, an ability without its consume tag gets none of
  -- its marks and spends no charge.
  Buff.apply(w, w.spec.buffIndex[1])
  eq(Buff.marksFor(w, D.TAG_SPELL), 0, "none while it is up either")
  eq(Buff.marksFor(w, D.TAG_SPELL + FROSTT), D.MARK_FROZEN, "the tagged ability's mark")
  dmg, crit = strike(11)
  eq(dmg .. " " .. crit, "100 0", "an untagged sure crit against FROZEN does not crit")
  check(Buff.active(w, w.spec.buffIndex[1]), "the charge kept")
end)

sets.CTL_MARKMOD = base({
  button(1, { power = 10000, tags = D.TAG_SPELL + FROSTT }),
}, function(c)
  c.buffs = { { id = 1, duration = 500, charges = 2, consumeTag = FROSTT, marks = D.MARK_FROZEN } }
  c.tower.mods[2] = { stat = D.M_DAMAGE, mark = D.MARK_FROZEN, value = 5000 }
end)

test("buff marks: a modifier against the mark counts them too", function()
  local w = run("CTL_MARKMOD")
  local s = park(w, GRUNT, 10, 0)
  step(w)
  local function strike()
    for _, e in ipairs(press(w, 1)) do
      if e.kind == "hit" and e.b == w.ent.id[s] then return math.floor(e.v / 2) end
    end
  end
  eq(strike(), 100, "unaided")
  Buff.apply(w, w.spec.buffIndex[1])
  eq(strike(), 150, "+50% against the granted mark")
end)

---------------------------------------------------------------------------
-- Duration modifiers on control

local LONG = LOCAL * 4
sets.CTL_DUR = base({
  button(1, { rootTicks = 100, tags = D.TAG_SPELL + LONG }),
  button(2, { stunTicks = 100, tags = D.TAG_SPELL + LONG }),
  button(3, { slowBp = 3000, slowTicks = 100, tags = D.TAG_SPELL + LONG }),
  button(4, { atkSlowBp = 3000, atkSlowTicks = 100, tags = D.TAG_SPELL + LONG }),
  button(5, { rootTicks = 100 }),
  button(6, { stunTicks = 100, school = D.FIRE, tags = D.TAG_SPELL }),
}, function(c)
  c.tower.mods[2] = { stat = D.M_DURATION, tag = LONG, value = 3000 }
  c.tower.mods[3] = { stat = D.M_DURATION, school = D.FIRE, value = -9999 }
end)

test("control duration: duration modifiers stretch roots, stuns, slows and attack slows, to 1 tick at least", function()
  -- Ability id on a lone grunt: the field it sets, past the next phase.
  local function lasts(id, field)
    local w = run("CTL_DUR")
    local s = park(w, GRUNT, 10, 0)
    step(w)
    local t = w.tick
    press(w, id)
    return w.ent[field][s] - (t + 1)
  end
  eq(lasts(1, "rootUntil"), 130, "+30% root")
  eq(lasts(2, "stunUntil"), 130, "+30% stun")
  eq(lasts(3, "slowUntil"), 130, "+30% slow")
  eq(lasts(4, "atkSlowUntil"), 130, "+30% attack slow")
  eq(lasts(5, "rootUntil"), 100, "an ability the modifier does not match")
  eq(lasts(6, "stunUntil"), 1, "never under 1 tick")
end)

---------------------------------------------------------------------------
-- An inner bound read from another ability's radius

local NOVA_T = LOCAL * 8
sets.CTL_RING = base({
  button(3),
  { id = 1, act = D.ACT_AREA, cd = 1000, delay = 100000, radius = 20, school = D.HOLY, tags = NOVA_T, power = 1000 },
  { id = 2, act = D.ACT_AREA, cd = 1000, delay = 100000, radius = 100, school = D.HOLY, power = 1000,
    minRangeOf = 1 },
}, function(c)
  c.buffs = { { id = 1, duration = 10000, mods = { { stat = D.M_RADIUS, tag = NOVA_T, value = 5000 } } } }
end)

test("area bound: an area's inner bound follows the radius another ability's modifiers give it", function()
  local w = run("CTL_RING")
  local near, mid, far = park(w, GRUNT, 15, 0), park(w, GRUNT, 0, 25), park(w, GRUNT, -50, 0)
  step(w)
  local function hitBy()
    local got = {}
    for _, e in ipairs(press(w, 2)) do
      if e.kind == "hit" and e.a == w.ent.id[w.towerSlot] then got[#got + 1] = e.b end
    end
    table.sort(got)
    return table.concat(got, " ")
  end
  local id = w.ent.id
  eq(hitBy(), id[mid] .. " " .. id[far], "beyond the nova's 20")
  Buff.apply(w, w.spec.buffIndex[1])
  eq(hitBy(), tostring(id[far]), "beyond the nova's widened 30")
  check(near > 0, "the near one stays out")
end)

---------------------------------------------------------------------------
-- Saved state, replays and allocation

test("control columns: saved, hashed and bounded on restore; content without them saves none", function()
  local w = run("CTL_STUN")
  local s = park(w, GRUNT, 10, 0)
  step(w)
  press(w, 1)
  local back = assert(Sim.restore(Sim.snapshot(w)))
  eq(back.ent.ctlBits[s] .. " " .. back.ent.stunUntil[s], w.ent.ctlBits[s] .. " " .. w.ent.stunUntil[s], "restored")
  local h = Sim.hash(w)
  w.ent.ctlBits[s] = 3
  check(Sim.hash(w) ~= h, "the kind is hashed")
  eq(reason(w), nil, "both kinds")
  w.ent.ctlBits[s] = 4
  eq(reason(w), "snapshot control out of range", "an unknown kind")
  w.ent.ctlBits[s] = 1
  local held = w.ent.stunUntil[s]
  w.ent.stunUntil[s] = w.tick
  eq(reason(w), nil, "a stun that ends at this tick's phase")
  w.ent.stunUntil[s] = w.tick - 1
  eq(reason(w), "snapshot control out of range", "a kind with no stun")
  w.ent.stunUntil[s] = held
  local t = w.towerSlot
  w.ent.ctlBits[t] = 1
  eq(reason(w), "snapshot control out of range", "a kind on the tower")
  w.ent.ctlBits[t] = 0
  w.ent.atkSlowUntil[t] = 5
  eq(reason(w), "snapshot control out of range", "an attack slow on the tower")
  w.ent.atkSlowUntil[t] = 0
  h = Sim.hash(w)
  w.ent.atkSlowBp[s], w.ent.atkSlowUntil[s] = 10000, w.tick + 5
  check(Sim.hash(w) ~= h, "the attack slow is hashed")
  eq(reason(w), nil, "a disarm")
  w.ent.atkSlowBp[s] = 10001
  eq(reason(w), "snapshot control out of range", "past 10000")
  w.ent.atkSlowBp[s] = -1
  eq(reason(w), "snapshot control out of range", "negative")
  w.ent.atkSlowBp[s] = 0
  w.ent.atkSlowUntil[s] = -1
  eq(reason(w), "snapshot control out of range", "a negative end")
  w.ent.atkSlowUntil[s] = 0
  -- Content without them.
  local x = run("CTL_LOCK")
  local g = park(x, GRUNT, 10, 0)
  step(x)
  local h2, snap = Sim.hash(x), Sim.snapshot(x)
  x.ent.atkSlowBp[g], x.ent.ctlBits[g] = 5000, 1
  eq(Sim.hash(x), h2, "neither is hashed")
  eq(Sim.snapshot(x), snap, "nor saved")
  local xb = assert(Sim.restore(snap))
  eq(xb.ent.atkSlowBp[g] .. " " .. xb.ent.ctlBits[g], "0 0", "restore gives none")
end)

-- The fixture's waves against a tower whose rows pull, knock, lock out,
-- slow attacks, stun breakably and freeze, with a buff granting the
-- frozen mark and duration modifiers on control.
sets.CTL_MIX = (function()
  local c = T.deepCopy(ns.Content.fixture)
  c.tower.hp = 100000
  c.buffs = c.buffs or {}
  local FT = LOCAL * 16
  c.buffs[#c.buffs + 1] = { id = 601, duration = 100, charges = 2, consumeTag = FT, marks = D.MARK_FROZEN }
  local na = #c.abilities
  local function row(k, a)
    a.id = 600 + k
    a.school = a.school or D.FROST
    c.abilities[na + k] = a
    c.tower.abilities[#c.tower.abilities + 1] = a.id
  end
  row(1, { act = D.ACT_STRIKE, cd = 31, range = 60, power = 3000, pull = 1, sel = NEAR })
  row(2, { act = D.ACT_AREA, cd = 47, radius = 20, power = 2000, knock = 15 })
  row(3, { act = D.ACT_STRIKE, cd = 23, range = 60, power = 4000, lockTicks = 30, atkSlowBp = 3000,
    atkSlowTicks = 60, sel = NEAR })
  row(4, { act = D.ACT_STRIKE, cd = 41, range = 60, stunTicks = 50, breakable = 1, sel = NEAR })
  row(5, { act = D.ACT_AREA, cd = 53, radius = 25, stunTicks = 40, freeze = 1, tags = FT })
  row(6, { act = D.ACT_STRIKE, cd = 17, range = 60, power = 6000, critMark = D.MARK_FROZEN, tags = FT, sel = NEAR })
  row(7, { act = D.ACT_BUFF, cd = 90, buff = 601 })
  c.tower.mods = c.tower.mods or {}
  c.tower.mods[#c.tower.mods + 1] = { stat = D.M_DURATION, tag = FT, value = 2000 }
  return c
end)()

local function play(w, limit, each)
  while w.status == "running" and w.tick < limit do
    Sim.step(w)
    if each then each(w) end
  end
  return w
end

test("control: replays agree and restores continue bit-identically", function()
  local LIMIT = 1100
  local a, b = play(run("CTL_MIX", 5), LIMIT), play(run("CTL_MIX", 5), LIMIT)
  eq(Sim.hash(a), Sim.hash(b), "same seed, same run")
  check(a.status ~= "faulted", "the run stands")
  local seen = T.firedIds(run("CTL_MIX", 5), LIMIT)
  for id = 601, 607 do check(seen[id], "row " .. id .. " fires") end
  local hashes, snaps = {}, {}
  local kinds = {}
  play(run("CTL_MIX", 6), LIMIT, function(w)
    hashes[w.tick] = Sim.hash(w)
    Sim.drainEvents(w, function(kind, _, eb)
      if kind == "control" then kinds["control" .. eb] = true else kinds[kind] = true end
    end)
    if w.tick % 61 == 7 then snaps[#snaps + 1] = Sim.snapshot(w) end
  end)
  check(kinds.pull and kinds.knock and kinds.control3 and kinds.control4, "pulls, knocks, stuns and attack slows")
  check(#snaps >= 10, "snapshots: " .. #snaps)
  for _, snap in ipairs(snaps) do
    local w = assert(Sim.restore(snap))
    eq(Sim.snapshot(w), snap, "re-snapshot")
    play(w, math.min(w.tick + 120, LIMIT), function(x) eq(Sim.hash(x), hashes[x.tick], "restored, tick " .. x.tick) end)
  end
end)

test("control: step() allocates nothing at 400 enemies", function()
  local w = run("CTL_MIX", 3)
  for i = 1, 400 do World.spawnEnemy(w, (i % 3) + 1, (i * 53) % 256) end
  for _ = 1, 40 do Sim.step(w) end
  local kb = T.allocatedKB(function()
    for _ = 1, 300 do if w.status == "running" then Sim.step(w) end end
  end)
  check(kb == 0, ("step allocated %.3f KB over 300 ticks"):format(kb))
  eq(w.cache.trq.dropped, 0, "no trigger dropped")
end)

---------------------------------------------------------------------------
-- Compile checks

test("control: compile checks", function()
  local function ab(more, act)
    local a = act or button(1)
    for k, v in pairs(more) do a[k] = v end
    return base({ a, button(2), { id = 3, act = D.ACT_AREA, cd = 10, radius = 20, school = D.HOLY },
      { id = 4, act = D.ACT_BUFF, cd = 10, school = D.HOLY, buff = 1 } }, function(c)
      c.buffs = { { id = 1, duration = 100 } }
      c.counters = { { id = 1, cap = 10 } }
    end)
  end
  accepts(ab({ pull = 1, lockTicks = 10, atkSlowBp = 10000, atkSlowTicks = 100000, stunTicks = 5, breakable = 1,
    freeze = 1 }), "every new field")
  accepts(ab({ knock = 140 }), "a knock of 140")
  rejects(ab({ knock = 141 }), "content field knock out of range")
  rejects(ab({ pull = 2 }), "content field pull out of range")
  rejects(ab({ atkSlowBp = 10001, atkSlowTicks = 1 }), "content field atkSlowBp out of range")
  rejects(ab({ atkSlowBp = 100 }), "an attack slow needs a strength and a duration")
  rejects(ab({ atkSlowTicks = 100 }), "an attack slow needs a strength and a duration")
  rejects(ab({ breakable = 1 }), "a breakable stun or a freeze needs a stun")
  rejects(ab({ freeze = 1, rootTicks = 10 }), "a breakable stun or a freeze needs a stun")
  rejects(ab({ pull = 1, knock = 5 }), "a pull and a knock pull opposite ways")
  local buffAct = { id = 1, act = D.ACT_BUFF, cd = 10, school = D.HOLY, buff = 1 }
  for _, f in ipairs({ { lockTicks = 5 }, { pull = 1 }, { knock = 5 }, { atkSlowBp = 100, atkSlowTicks = 5 } }) do
    local a = T.deepCopy(buffAct)
    rejects(ab(f, a), "control needs an ability that hits")
  end
  accepts(ab({ ctr = 1, cost = 1, costMax = 3, controlPerPoint = 10, atkSlowBp = 100, atkSlowTicks = 5 }),
    "control per point on an attack slow")
  rejects(ab({ ctr = 1, cost = 1, costMax = 3, controlPerPoint = 50000, atkSlowBp = 100, atkSlowTicks = 5 }),
    "control per point too large")
  -- Buff marks.
  local function buff(t)
    return base({ button(1) }, function(c)
      t.id, t.duration = 1, 100
      c.buffs = { t }
    end)
  end
  accepts(buff({ charges = 1, consumeTag = FROSTT, marks = D.MARK_FROZEN + 1 }), "marks with a consume tag")
  rejects(buff({ charges = 1, marks = D.MARK_FROZEN }), "buff marks need a consume tag")
  rejects(buff({ consumeTag = FROSTT, marks = 2 ^ 30 }), "content field marks out of range")
  -- Inner bounds.
  local function ring(more, of)
    return base({
      button(2),
      { id = 1, act = D.ACT_AREA, cd = 10, radius = 20, school = D.HOLY },
      of or { id = 3, act = D.ACT_AREA, cd = 10, radius = 100, school = D.HOLY, minRangeOf = 1 },
    }, function(c)
      for k, v in pairs(more) do c.abilities[3][k] = v end
    end)
  end
  accepts(ring({}), "an area bound by another's radius")
  rejects(ring({ minRangeOf = 2 }), "an inner bound names an ability with a radius")
  rejects(ring({ minRangeOf = 9 }), "content names an unknown ability")
  rejects(ring({ minRange = 5 }), "an area takes one inner bound")
  rejects(ring({ radius = 20 }), "an area's minRange leaves it no room")
  rejects(ring({ minRangeOf = 3 }), "an area's minRange leaves it no room")
  rejects(ring({}, button(3, { minRangeOf = 1 })), "only an area reads another's radius")
end)
