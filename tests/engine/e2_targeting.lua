-- Targeting: shared marks, the selector scores and the stage buff, area
-- filters and the trigger mark and school filters. Built on small content
-- of its own, registered at load as Content.sets.AIM_*.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local World, Target, Abil, Buff, Rng = Sim.World, Sim.Target, Sim.Abil, Sim.Buff, Sim.Rng
local test, eq, check = T.test, T.eq, T.check

local SUB = World.SUB
local NEAR = { { filter = D.F_ANY, score = D.S_NEAREST } }
local FLAME = 1
-- Enemy spec indices of base(): a grunt, an archer, an elite, a boss, a
-- Demon caster and an Undead grunt.
local GRUNT, ARCHER, ELITE, BOSS, CASTER, UNDEAD = 1, 2, 3, 4, 5, 6

-- A tower that never falls, enemies that deal no damage, a single wave far
-- away (tests park the enemies they need) and no crits. Abilities stay off
-- their start delay unless they give one: tests fire them by hand.
local function base(abilities, more)
  local c = {
    rules = { spawnRadius = 100, armorK = 100 },
    unit = 100,
    tower = { kind = 1, x = 0, y = 0, radius = 8, hp = 1000000, armor = 0, abilities = {},
      mods = { { stat = D.M_CRIT, value = -500 } } },
    abilities = {},
    statuses = {
      { id = 1, duration = 100000, mark = FLAME },
      { id = 2, duration = 100000, mark = FLAME },
      { id = 3, duration = 100000, mark = FLAME, charges = 3 },
      { id = 4, duration = 100000 },
    },
    buffs = { { id = 1, duration = 50 } },
    counters = { { id = 1, cap = 1000 }, { id = 2, cap = 1000 }, { id = 3, cap = 1000 } },
    enemies = {
      { kind = 2, hp = 1000000, armor = 0, radius = 2, speed = 100, damage = 0, cooldown = 20, range = 0 },
      { kind = 3, hp = 1000000, armor = 0, radius = 2, speed = 100, damage = 0, cooldown = 20, range = 45 },
      { kind = 4, hp = 1000000, armor = 0, radius = 3, speed = 100, damage = 0, cooldown = 20, range = 0,
        flags = D.FLAG_ELITE },
      { kind = 5, hp = 1000000, armor = 0, radius = 4, speed = 100, damage = 0, cooldown = 20, range = 0,
        flags = D.FLAG_BOSS },
      { kind = 6, hp = 1000000, armor = 0, radius = 2, speed = 100, damage = 0, cooldown = 20, range = 45,
        creature = D.CREATURE_DEMON, castKind = D.CAST_BOLT, castTicks = 30, castEvery = 180, castPower = 1 },
      { kind = 7, hp = 1000000, armor = 0, radius = 2, speed = 100, damage = 0, cooldown = 20, range = 0,
        creature = D.CREATURE_UNDEAD },
    },
    waves = { { at = 100000, groups = { { enemy = 2, count = 1, every = 1, delay = 0 } } } },
  }
  for i, a in ipairs(abilities) do
    if a.delay == nil then a.delay = 100000 end
    c.abilities[i] = a
    c.tower.abilities[i] = a.id
  end
  for k, v in pairs(more or {}) do c[k] = v end
  return c
end

-- A strike of id: range 60, no damage unless power is given; extra fields
-- from more.
local function strike(id, sel, more)
  local a = { id = id, act = D.ACT_STRIKE, cd = 20, range = 60, school = D.NATURE, tags = D.TAG_SPELL,
    power = 0, sel = sel }
  for k, v in pairs(more or {}) do a[k] = v end
  return a
end

local function stage(filter, score, param, buff)
  return { filter = filter, score = score, param = param, buff = buff }
end

-- A stage with its second condition: a nomark bit and hold.
local function both(filter, score, param, nomark, hold)
  return { filter = filter, score = score, param = param, nomark = nomark, hold = hold }
end

local sets = ns.Content.sets

local function run(class, seed)
  return Sim.newRun({ seed = seed or 7, keystone = 1, class = class })
end

-- Spawns enemy spec e standing still at (x, y) arena units.
local function park(w, e, x, y)
  local s = World.spawnEnemy(w, e, 0)
  w.ent.x[s], w.ent.y[s] = x * SUB, y * SUB
  w.ent.dist[s], w.ent.speed[s] = 0, 0
  w.grid.stale = true
  return s
end

local function rowOf(w, id) return T.ownedRow(w, id, w.towerSlot) end

-- Fires ability id by hand; returns whether it fired and its first target.
local function fire(w, id)
  Sim.drainEvents(w, function() end)
  return Abil.fire(w, rowOf(w, id))
end

-- The damage each enemy slot took in the events since the last drain.
local function hits(w)
  local byId, out = {}, {}
  Sim.drainEvents(w, function(kind, a, b, x, y, v)
    if kind == "hit" then byId[b] = (byId[b] or 0) + math.floor(v / 2) end
  end)
  for s = 1, w.ent.count do
    if w.ent.team[s] == World.TEAM_ENEMY and byId[w.ent.id[s]] then out[s] = byId[w.ent.id[s]] end
  end
  return out
end

local function rejects(content, msg)
  local ok, err = pcall(Sim.compile, content)
  check(not ok, msg .. ": accepted")
  eq(err, msg, "the rule that fires")
end

local function pickWords(w)
  local off = (w.cache.hPick - 1) * 6
  local out = {}
  for i = 1, 6 do out[i] = w.rng.s[off + i] end
  return table.concat(out, ",")
end

---------------------------------------------------------------------------
-- Shared marks

sets.AIM_MARKS = base({ strike(1, NEAR) })

test("marks: each shared mark reads the enemy's state or spec", function()
  local w = run("AIM_MARKS")
  local ent = w.ent
  local has = function(s, bit) return Target.hasMark(w, s, bit) end
  local g = park(w, GRUNT, 20, 0)
  local a = park(w, ARCHER, -20, 0)
  local b = park(w, BOSS, 0, 20)
  local c = park(w, CASTER, 0, -20)
  local u = park(w, UNDEAD, 20, 20)
  local e = park(w, ELITE, -20, -20)
  for _, bit in ipairs({ D.MARK_HELD, D.MARK_STUNNED, D.MARK_FROZEN, D.MARK_LOW, D.MARK_CASTING }) do
    for _, s in ipairs({ g, a, b, c, u, e }) do check(not has(s, bit), "no state mark " .. bit .. " on a fresh enemy") end
  end
  -- HELD and STUNNED: a root holds, a stun holds and stuns, until the end tick.
  ent.rootUntil[g] = w.tick + 1
  check(has(g, D.MARK_HELD) and not has(g, D.MARK_STUNNED), "rooted: held, not stunned")
  ent.rootUntil[g] = w.tick
  check(not has(g, D.MARK_HELD), "a root that ends this tick holds no more")
  ent.stunUntil[g] = w.tick + 5
  check(has(g, D.MARK_HELD) and has(g, D.MARK_STUNNED), "stunned: held and stunned")
  check(not has(g, D.MARK_FROZEN), "a stun is no freeze")
  ent.stunUntil[g] = 0
  -- LOW: at or below 20% of its maximum.
  ent.hp[g] = 200000
  check(has(g, D.MARK_LOW), "20% is low")
  ent.hp[g] = 200001
  check(not has(g, D.MARK_LOW), "just above 20% is not")
  -- The largest health stays exact.
  ent.maxHp[g], ent.hp[g] = D.MAX_HP, D.MAX_HP / 5
  check(has(g, D.MARK_LOW), "20% of the largest health is low")
  ent.hp[g] = D.MAX_HP / 5 + 1
  check(not has(g, D.MARK_LOW), "one above it is not")
  ent.maxHp[g], ent.hp[g] = 1000000, 1000000
  -- CASTING, MELEE, BOSS.
  ent.castEnd[c] = w.tick + 10
  check(has(c, D.MARK_CASTING) and not has(a, D.MARK_CASTING), "casting while castEnd is set")
  check(has(g, D.MARK_MELEE) and has(b, D.MARK_MELEE) and not has(a, D.MARK_MELEE) and not has(c, D.MARK_MELEE),
    "melee: range 0")
  check(has(b, D.MARK_BOSS) and not has(e, D.MARK_BOSS) and not has(g, D.MARK_BOSS), "boss: the boss flag only")
  -- Innate: the spec's creature type and cast.
  check(has(c, D.MARK_CASTER) and not has(g, D.MARK_CASTER) and not has(b, D.MARK_CASTER), "caster: a spec with a cast")
  check(has(c, D.MARK_DEMON) and has(c, D.MARK_UNHOLY) and not has(c, D.MARK_UNDEAD), "a Demon")
  check(has(u, D.MARK_UNDEAD) and has(u, D.MARK_UNHOLY) and not has(u, D.MARK_DEMON), "an Undead")
  check(not has(g, D.MARK_UNHOLY) and not has(b, D.MARK_UNHOLY), "no creature type, no Unholy")
  eq(w.spec.enemies[CASTER].marks, D.MARK_DEMON + D.MARK_UNHOLY + D.MARK_CASTER, "the caster's compiled marks")
  eq(w.spec.enemies[GRUNT].marks, 0, "the grunt's")
  -- A class-local mark still comes from a status.
  check(not has(g, FLAME), "no flame yet")
  Sim.Effect.applyStatus(w, g, 1, 0, 100)
  check(has(g, FLAME), "a status with the flame mark")
  eq(Target.markCount(w, g, FLAME), 1, "one entry")
end)

test("marks: walking means moving, free, not casting and short of where it stops", function()
  local w = run("AIM_MARKS")
  local ent = w.ent
  local s = World.spawnEnemy(w, GRUNT, 0)
  local has = function() return Target.hasMark(w, s, D.MARK_WALKING) end
  check(has(), "a fresh spawn on its ray walks")
  ent.rootUntil[s] = w.tick + 1
  check(not has(), "rooted")
  ent.rootUntil[s] = 0
  ent.stunUntil[s] = w.tick + 1
  check(not has(), "stunned")
  ent.stunUntil[s] = w.tick
  check(has(), "a stun that ends this tick")
  ent.castEnd[s] = w.tick + 1
  check(not has(), "casting")
  ent.castEnd[s] = 0
  ent.slowBp[s], ent.slowUntil[s] = 10000, w.tick + 1
  check(not has(), "slowed to a stop")
  ent.slowBp[s] = 9000
  check(has(), "slowed but moving")
  ent.slowUntil[s] = w.tick
  ent.slowBp[s] = 10000
  check(has(), "a slow that ended")
  ent.dist[s] = ent.stop[s]
  check(not has(), "at its stop distance")
  ent.dist[s] = ent.stop[s] + 1
  check(has(), "one short of it")
  check(not Target.hasMark(w, park(w, GRUNT, 30, 0), D.MARK_WALKING), "no speed, no walking")
  -- A taunted enemy walks to its source and stops at its own reach of it.
  local src = World.spawnAlly(w, D.ROLE_WARD, 50, 0, 0, 2 * SUB, 100)
  Sim.Effect.applyTaunt(w, s, src, 100)
  ent.dist[s] = ent.radius[s] + ent.radius[src] + 1
  check(has(), "short of its taunt source")
  ent.dist[s] = ent.radius[s] + ent.radius[src]
  check(not has(), "at its taunt source")
  ent.dist[s] = ent.stop[s] - 1
  check(has(), "short of its taunt source, inside its stop distance from the tower")
  ent.tgtEnd[s] = w.tick
  check(not has(), "the taunt over: its own stop distance again")
  -- A taunt whose source died, or whose source slot holds another entity,
  -- leaves the enemy its own stop distance.
  ent.tgtEnd[s] = w.tick + 100
  check(has(), "taunted again")
  ent.alive[src] = false
  check(not has(), "its source died")
  ent.alive[src] = true
  ent.tgtId[s] = ent.id[src] + 1000
  check(not has(), "its source slot holds another entity")
  ent.tgtId[s] = ent.id[src]
  check(has(), "the same source")
  -- A ranged enemy stops at its range from its source, not at touch.
  local a = World.spawnEnemy(w, ARCHER, 64)
  Sim.Effect.applyTaunt(w, a, src, 100)
  ent.dist[a] = ent.range[a] + 1
  check(Target.hasMark(w, a, D.MARK_WALKING), "a taunted archer short of its range")
  ent.dist[a] = ent.range[a]
  check(not Target.hasMark(w, a, D.MARK_WALKING), "a taunted archer at its range")
  ent.dist[a] = ent.radius[a] + ent.radius[src] + 1
  check(not Target.hasMark(w, a, D.MARK_WALKING), "well inside its range")
end)

-- Hits worth 100, doubled against a low target; one more with Boss as its
-- mark, against a status with charges.
sets.AIM_VSLOW = base({
  strike(1, NEAR, { power = 10000, vsMark = D.MARK_LOW, vsBp = 10000 }),
  strike(2, NEAR, { power = 10000, vsMark = D.MARK_BOSS, vsBp = 10000 }),
})

test("marks: vsMark LOW adds its bonus only at or under 20%; shared marks spend no charge", function()
  local w = run("AIM_VSLOW")
  local g = park(w, GRUNT, 20, 0)
  fire(w, 1)
  eq(hits(w)[g], 100, "a healthy target")
  w.ent.hp[g] = 200100
  fire(w, 1)
  eq(hits(w)[g], 100, "just above 20%")
  eq(w.ent.hp[g], 200000, "now at 20%")
  fire(w, 1)
  eq(hits(w)[g], 200, "at 20%: the bonus")
  local b = run("AIM_VSLOW")
  local boss = park(b, BOSS, 20, 0)
  Sim.Effect.applyStatus(b, boss, 3, 3, 100)
  fire(b, 2)
  eq(hits(b)[boss], 200, "the boss bonus")
  eq(b.st.value[(boss - 1) * World.STATUS_SLOTS + 1], 3, "the charges are untouched")
end)

-- LOW at a rules threshold of 30%.
sets.AIM_LOW30 = base({ strike(1, NEAR) }, { rules = { spawnRadius = 100, armorK = 100, lowHpBp = 3000 } })

test("marks: LOW reads rules.lowHpBp", function()
  local w = run("AIM_LOW30")
  eq(w.spec.lowHpBp, 3000, "compiled")
  local g = park(w, GRUNT, 20, 0)
  w.ent.hp[g] = 250000
  check(Target.hasMark(w, g, D.MARK_LOW), "25% is low at 30%")
  w.ent.hp[g] = 300000
  check(Target.hasMark(w, g, D.MARK_LOW), "30% is low at 30%")
  w.ent.hp[g] = 310000
  check(not Target.hasMark(w, g, D.MARK_LOW), "31% is not")
end)

-- Two strikes that prefer Unholy and anything but a boss, and the legacy
-- set's roster (tests/legacy.lua).
sets.AIM_ROSTER = (function()
  local c = base({
    strike(1, { stage(D.F_MARK, D.S_NEAREST, D.MARK_UNHOLY) }),
    strike(2, { stage(D.F_NOMARK, D.S_NEAREST, D.MARK_BOSS) }),
  })
  c.enemies = T.deepCopy(ns.Content.legacy.enemies)
  c.waves = { { at = 100000, groups = { { enemy = c.enemies[1].kind, count = 1, every = 1, delay = 0 } } } }
  return c
end)()

test("marks: an Undead roster kind passes Mark Unholy; No mark Boss skips the boss", function()
  local w = run("AIM_ROSTER")
  local K = ns.Content.legacyKinds
  local function index(kind)
    for e = 1, w.spec.enemyN do if w.spec.enemies[e].kind == kind then return e end end
  end
  local beast = park(w, index(K.SWARMER), 10, 0)
  local undead = park(w, index(K.ARCHER), 30, 0)
  local _, first = fire(w, 1)
  eq(first, undead, "the Undead archer over the nearer Beast")
  local boss = park(w, index(K.BOSS), 5, 0)
  _, first = fire(w, 2)
  eq(first, beast, "the boss is skipped")
  check(Target.hasMark(w, boss, D.MARK_DEMON), "the roster's boss is a Demon")
  for e = 1, w.spec.enemyN do
    local es = w.spec.enemies[e]
    local unholy = es.creature == D.CREATURE_UNDEAD or es.creature == D.CREATURE_DEMON
    eq(Sim.Int.hasBit(es.marks, D.MARK_UNHOLY), unholy, "kind " .. es.kind .. " Unholy")
    eq(Sim.Int.hasBit(es.marks, D.MARK_CASTER), es.castKind > 0, "kind " .. es.kind .. " Caster")
  end
end)

test("marks: compile checks the No mark filter's parameter", function()
  local function with(sel)
    return base({ strike(1, sel) })
  end
  check(pcall(Sim.compile, with({ stage(D.F_NOMARK, D.S_NEAREST, D.MARK_HELD) })), "a shared bit")
  check(pcall(Sim.compile, with({ stage(D.F_NOMARK, D.S_NEAREST, FLAME) })), "a class-local bit")
  rejects(with({ stage(D.F_NOMARK, D.S_NEAREST, 0) }), "a mark stage needs a mark")
  rejects(with({ stage(D.F_NOMARK, D.S_NEAREST, 3) }), "a mark stage's mark must be a single bit")
  rejects(with({ stage(D.F_NOMARK, D.S_NEAREST, 2 * D.BIT_TOP) }), "content field param out of range")
  rejects(with({ stage(D.FILTERS + 1, D.S_NEAREST, 0) }), "content field filter out of range")
end)

---------------------------------------------------------------------------
-- Selector scores

sets.AIM_SCORES = base({
  strike(10, NEAR),
  strike(1, { stage(D.F_ANY, D.S_FARTHEST) }, { range = 40 }),
  strike(2, { stage(D.F_ANY, D.S_FARTHEST) }, { range = 40, minRange = 15 }),
  strike(3, { stage(D.F_ANY, D.S_HPMIN) }),
  strike(4, { stage(D.F_ANY, D.S_HPLOW) }),
  strike(5, { stage(D.F_ANY, D.S_HPMAX) }),
  strike(6, { stage(D.F_ANY, D.S_RANDOM) }),
  strike(7, { stage(D.F_ANY, D.S_DENSE) }),
  strike(8, { stage(D.F_MARK, D.S_MARKS, FLAME) }),
  strike(9, { stage(D.F_ELITE, D.S_FARTHEST), stage(D.F_ANY, D.S_HPMIN) }, { range = 40 }),
})

test("scores: Farthest within range, and its ties", function()
  local w = run("AIM_SCORES")
  park(w, GRUNT, 10, 0)
  local mid = park(w, GRUNT, 0, 30)
  park(w, GRUNT, 50, 0)
  local _, first = fire(w, 1)
  eq(first, mid, "the farthest within 40")
  local tie = park(w, GRUNT, -30, 0)
  _, first = fire(w, 1)
  eq(first, mid, "equal distance: the lower id")
  check(w.ent.id[mid] < w.ent.id[tie], "ids")
  local n = run("AIM_SCORES")
  park(n, GRUNT, 10, 0)
  _, first = fire(n, 2)
  eq(first, 0, "nothing past minRange")
  local far = park(n, GRUNT, 16, 0)
  _, first = fire(n, 2)
  eq(first, far, "the one past minRange")
end)

test("scores: least health, lowest share, most health, and their ties", function()
  local w = run("AIM_SCORES")
  local ent = w.ent
  local a = park(w, GRUNT, 10, 0)
  local b = park(w, GRUNT, 20, 0)
  local c = park(w, GRUNT, 30, 0)
  ent.maxHp[a], ent.hp[a] = 1000, 100   -- 10%, 100
  ent.maxHp[b], ent.hp[b] = 100, 50     -- 50%, 50
  ent.maxHp[c], ent.hp[c] = 100000, 90000
  local _, first = fire(w, 3)
  eq(first, b, "least health")
  _, first = fire(w, 4)
  eq(first, a, "lowest share")
  _, first = fire(w, 5)
  eq(first, c, "most health")
  ent.maxHp[c], ent.hp[c] = 100, 50
  _, first = fire(w, 3)
  eq(first, b, "least health tie: the lower id")
  ent.maxHp[b], ent.hp[b] = 1000, 100
  _, first = fire(w, 4)
  eq(first, a, "share tie: the lower id")
  -- Shares stay exact at the largest health.
  ent.maxHp[b], ent.hp[b] = D.MAX_HP, D.MAX_HP / 10 - 1000
  _, first = fire(w, 4)
  eq(first, b, "a share just under 10% at the largest health")
end)

test("scores: a later stage runs when the first finds nobody", function()
  local w = run("AIM_SCORES")
  local a = park(w, GRUNT, 10, 0)
  park(w, GRUNT, 20, 0)
  w.ent.hp[a] = 5
  local _, first = fire(w, 9)
  eq(first, a, "no elite: least health")
  local e = park(w, ELITE, 39, 0)
  park(w, ELITE, 30, 0)
  _, first = fire(w, 9)
  eq(first, e, "the farthest elite")
end)

test("scores: Random draws once with two or more, never with one", function()
  local w = run("AIM_SCORES")
  local _, first = fire(w, 6)
  eq(first, 0, "nobody")
  local a = park(w, GRUNT, 10, 0)
  local before = pickWords(w)
  _, first = fire(w, 6)
  eq(first, a, "the only one")
  eq(pickWords(w), before, "no draw with one candidate")
  local b = park(w, GRUNT, 20, 0)
  local c = park(w, GRUNT, -20, 0)
  local seen, n = {}, 0
  for _ = 1, 60 do
    local words = pickWords(w)
    local h = w.cache.hPick
    local copy = T.deepCopy(w.rng)
    _, first = fire(w, 6)
    check(pickWords(w) ~= words, "one draw")
    -- The same draw, by hand: uniform among the three in within order.
    local probe = { rng = copy }
    local k = Rng.below(probe, h, 3)
    local out = w.cache.sel
    eq(first, out[k + 1], "the drawn entry of the within list")
    if not seen[first] then n = n + 1 end
    seen[first] = true
  end
  eq(n, 3, "all three get picked")
  check(seen[a] and seen[b] and seen[c], "each one")
  -- Only PICK moved: crit and proc streams are where they were.
  local fresh = run("AIM_SCORES")
  for _, hName in ipairs({ "hCrit", "hProc" }) do
    local off = (w.cache[hName] - 1) * 6
    for i = 1, 6 do eq(w.rng.s[off + i], fresh.rng.s[off + i], hName .. " word " .. i) end
  end
end)

test("scores: Dense picks the pack, nearest its cell's centre", function()
  local w = run("AIM_SCORES")
  -- Cells are 12.5 units wide, from -100: the cell [0, 12.5) x [0, 12.5)
  -- has its centre at (6.25, 6.25).
  park(w, GRUNT, -3, 0)
  park(w, GRUNT, 0, -20)
  park(w, GRUNT, 1, 1)
  local p2 = park(w, GRUNT, 6, 7)
  park(w, GRUNT, 11, 11)
  local _, first = fire(w, 7)
  eq(first, p2, "the pack's enemy nearest its cell's centre")
  for c = 1, World.GRID_N * World.GRID_N do eq(w.cache.cellN[c], 0, "cell counts cleared") end
  -- Two cells of two: the lower cell index (row by row, from -y).
  local t = run("AIM_SCORES")
  local lo1 = park(t, GRUNT, 20, -20)
  park(t, GRUNT, 21, -21)
  park(t, GRUNT, -20, 20)
  park(t, GRUNT, -21, 21)
  _, first = fire(t, 7)
  eq(first, lo1, "the tie goes to the lower cell")
  -- A pack out of range does not count.
  local r = run("AIM_SCORES")
  local single = park(r, GRUNT, 10, 10)
  park(r, GRUNT, 70, 0)
  park(r, GRUNT, 71, 1)
  _, first = fire(r, 7)
  eq(first, single, "only enemies in range count")
end)

test("scores: Marks counts entries, then most health, then the lower id", function()
  local w = run("AIM_SCORES")
  local ent = w.ent
  local a = park(w, GRUNT, 10, 0)
  local b = park(w, GRUNT, 20, 0)
  local c = park(w, GRUNT, 30, 0)
  local _, first = fire(w, 8)
  eq(first, 0, "nobody marked")
  Sim.Effect.applyStatus(w, b, 1, 0, 100)
  _, first = fire(w, 8)
  eq(first, b, "the only marked one")
  Sim.Effect.applyStatus(w, a, 1, 0, 100)
  Sim.Effect.applyStatus(w, a, 2, 0, 100)
  ent.hp[a] = 10
  _, first = fire(w, 8)
  eq(first, a, "two entries over one, whatever the health")
  Sim.Effect.applyStatus(w, c, 1, 0, 100)
  Sim.Effect.applyStatus(w, c, 3, 3, 100)
  ent.hp[c] = 11
  _, first = fire(w, 8)
  eq(first, c, "two entries each: the most health")
  ent.hp[c] = 10
  _, first = fire(w, 8)
  eq(first, a, "the same health: the lower id")
  Sim.Effect.applyStatus(w, c, 4, 0, 100)
  eq(Target.markCount(w, c, FLAME), 2, "an unmarked status does not count")
end)

test("scores: compile checks scores and Marks", function()
  local function with(sel) return base({ strike(1, sel) }) end
  rejects(with({ stage(D.F_ANY, D.S_MARKS) }), "a marks score needs a mark stage on a class-local mark")
  rejects(with({ stage(D.F_NOMARK, D.S_MARKS, FLAME) }), "a marks score needs a mark stage on a class-local mark")
  rejects(with({ stage(D.F_MARK, D.S_MARKS, D.MARK_LOW) }), "a marks score needs a mark stage on a class-local mark")
  rejects(with({ stage(D.F_ANY, D.SCORES + 1) }), "content field score out of range")
  rejects(with({ stage(D.F_ANY, D.S_NEAREST, nil, 9) }), "content names an unknown buff")
end)

---------------------------------------------------------------------------
-- The stage buff

sets.AIM_STAGEBUFF = base({
  strike(1, { stage(D.F_ANY, D.S_FARTHEST, nil, 1), stage(D.F_ANY, D.S_NEAREST) }),
})

test("stage buff: a stage that names a buff runs only while it is up", function()
  local w = run("AIM_STAGEBUFF")
  local near = park(w, GRUNT, 10, 0)
  local far = park(w, GRUNT, 50, 0)
  local _, first = fire(w, 1)
  eq(first, near, "no buff: the next stage")
  local b = w.spec.buffIndex[1]
  Buff.apply(w, b)
  _, first = fire(w, 1)
  eq(first, far, "buff up: its stage")
  while Buff.up(w, b) do Sim.step(w) end
  check(Buff.active(w, b), "still active on its end tick, but no longer up")
  _, first = fire(w, 1)
  eq(first, near, "buff no longer up: the next stage again")
end)

---------------------------------------------------------------------------
-- Area filters

sets.AIM_AREAS = base({
  strike(1, NEAR),
  { id = 2, act = D.ACT_FIELD, cd = 20, school = D.NATURE, power = 10000,
    sel = { stage(D.F_NOMARK, nil, D.MARK_BOSS) } },
  { id = 3, act = D.ACT_AREA, cd = 20, radius = 40, school = D.NATURE, power = 10000, status = 4,
    sel = { stage(D.F_LACKS, nil, 4) } },
  { id = 4, act = D.ACT_AREA, cd = 20, radius = 40, minRange = 15, school = D.NATURE, power = 10000 },
  { id = 5, act = D.ACT_AREA, cd = 20, radius = 40, school = D.NATURE, power = 10000, minTargets = 2,
    sel = { stage(D.F_NOMARK, nil, D.MARK_BOSS) } },
  { id = 6, act = D.ACT_AREA, cd = 20, radius = 10, school = D.NATURE, power = 10000, minTargets = 2,
    crowdRadius = 40, sel = { stage(D.F_NOMARK, nil, D.MARK_BOSS) } },
  strike(7, { stage(D.F_MARK, D.S_NEAREST, D.MARK_BOSS), stage(D.F_ANY, D.S_NEAREST) },
    { minTargets = 2, crowdRadius = 40 }),
  { id = 8, act = D.ACT_FIELD, cd = 20, school = D.NATURE, power = 10000 },
})

test("areas: a filtered Field skips the boss and waits while nobody passes", function()
  local w = run("AIM_AREAS")
  local boss = park(w, BOSS, 10, 0)
  local fired = fire(w, 2)
  check(not fired, "only the boss: the field waits")
  local g = park(w, GRUNT, 20, 0)
  local e = park(w, ELITE, -20, 0)
  fired = fire(w, 2)
  check(fired, "fires with others there")
  local h = hits(w)
  check(h[boss] == nil, "the boss is not hit")
  eq(h[g], 100, "a grunt takes the field's hit")
  eq(h[e], 100, "and the elite")
  fire(w, 8)
  h = hits(w)
  check(h[boss] ~= nil and h[g] ~= nil, "an unfiltered field hits everyone")
end)

test("areas: a Lacks area catches each enemy once", function()
  local w = run("AIM_AREAS")
  local a = park(w, GRUNT, 10, 0)
  local b = park(w, GRUNT, 0, 10)
  check(fire(w, 3), "first pulse")
  local h = hits(w)
  check(h[a] and h[b], "both hit")
  check(not fire(w, 3), "everyone caught: it waits")
  local c = park(w, GRUNT, -10, 0)
  check(fire(w, 3), "a newcomer")
  h = hits(w)
  check(h[c] and not h[a] and not h[b], "only the newcomer")
end)

test("areas: an Area's minRange drops enemies near its centre", function()
  local w = run("AIM_AREAS")
  local near = park(w, GRUNT, 10, 0)
  check(not fire(w, 4), "only a near enemy: it waits")
  local far = park(w, GRUNT, 20, 0)
  check(fire(w, 4), "fires")
  local h = hits(w)
  check(h[far] and not h[near], "only the far one")
end)

test("areas: crowd counts take the area filter; a strike's crowd counts everyone", function()
  local w = run("AIM_AREAS")
  park(w, BOSS, 10, 0)
  park(w, GRUNT, 0, 10)
  check(not fire(w, 5), "own area: a boss and one grunt are one that passes")
  check(not fire(w, 6), "crowd radius: the same")
  local fired, first = fire(w, 7)
  check(fired, "a strike's crowd counts the boss")
  eq(w.ent.flags[first], D.FLAG_BOSS, "and its first stage takes it")
  park(w, GRUNT, -10, 0)
  check(fire(w, 5), "two that pass in its own area")
  check(fire(w, 6), "two that pass within the crowd radius")
end)

test("areas: compile allows one filter stage and no buff on it", function()
  local function area(sel, act)
    return base({ strike(1, NEAR), { id = 2, act = act or D.ACT_AREA, cd = 20, radius = 20, school = D.NATURE,
      sel = sel } })
  end
  local two = { stage(D.F_ELITE), stage(D.F_ANY) }
  rejects(area(two), "an area has one filter stage at most")
  rejects(area(two, D.ACT_FIELD), "an area has one filter stage at most")
  rejects(area({ stage(D.F_ELITE, nil, nil, 1) }), "an area's filter stage names no buff")
  local spec = Sim.compile(area({ stage(D.F_MARK, D.S_DENSE, D.MARK_LOW) }))
  eq(spec.abilities[2].areaFilter, D.F_MARK, "its filter")
  eq(spec.abilities[2].areaParam, D.MARK_LOW, "its parameter")
  spec = Sim.compile(area(nil))
  eq(spec.abilities[2].areaFilter, D.F_ANY, "no stage: every enemy")
  eq(spec.abilities[1].areaFilter, D.F_ANY, "a strike's stages filter no crowd")
end)

sets.AIM_AREA_RING = base({ strike(1, NEAR), { id = 2, act = D.ACT_AREA, cd = 20, radius = 30, minRange = 10,
  school = D.NATURE, power = 10000, minTargets = 2 } })

test("areas: an Area's own crowd counts only the enemies past its minRange", function()
  local w = run("AIM_AREA_RING")
  local near = park(w, GRUNT, 5, 0)
  park(w, GRUNT, 20, 0)
  check(not fire(w, 2), "two in the area, one past minRange: it waits")
  local far = park(w, GRUNT, 0, 20)
  check(fire(w, 2), "two past minRange")
  local h = hits(w)
  check(h[far] and not h[near], "the near one is not hit")
end)

---------------------------------------------------------------------------
-- Stage conditions: nomark and hold

-- Roots: a 40-tick root on the nearest walker that a root would take; a
-- strike on the nearest melee enemy that is no boss; a Buff kept while two
-- such enemies are within 40; a Field that spares the boss with no other
-- filter.
sets.AIM_HOLD = base({
  strike(1, { both(D.F_MARK, D.S_NEAREST, D.MARK_WALKING, 0, 1) }, { rootTicks = 40 }),
  strike(2, { both(D.F_MARK, D.S_NEAREST, D.MARK_MELEE, D.MARK_BOSS) }),
  { id = 3, act = D.ACT_BUFF, cd = 20, school = D.NATURE, buff = 1, crowdRadius = 40, minTargets = 2,
    sel = { both(D.F_MARK, nil, D.MARK_MELEE, D.MARK_BOSS) } },
  { id = 4, act = D.ACT_FIELD, cd = 20, school = D.NATURE, power = 10000, sel = { both(D.F_ANY, nil, 0, D.MARK_BOSS) } },
  strike(5, { both(D.F_ANY, D.S_FARTHEST, 0, 0, 1) }, { stunTicks = 10 }),
})

test("stage conditions: a root on walkers skips a nearer boss and an immune walker", function()
  local w = run("AIM_HOLD")
  local ent = w.ent
  local boss = World.spawnEnemy(w, BOSS, 0, 40 * SUB)
  local g = World.spawnEnemy(w, GRUNT, 128, 55 * SUB)
  local stopped = World.spawnEnemy(w, GRUNT, 64, 30 * SUB)
  ent.dist[stopped] = ent.stop[stopped]
  w.grid.stale = true
  check(Target.hasMark(w, boss, D.MARK_WALKING), "the boss walks")
  local fired, first = fire(w, 1)
  check(fired, "fires")
  eq(first, g, "the walking grunt, not the nearer boss or the stopped grunt")
  check(ent.rootUntil[g] > w.tick, "and roots it")
  while ent.rootUntil[g] > w.tick do Sim.step(w) end
  check(Target.hasMark(w, g, D.MARK_WALKING), "freed, it walks")
  check(ent.immuneUntil[g] > w.tick, "and is immune")
  fired = fire(w, 1)
  check(not fired, "an immune walker and a boss: the root waits")
  while ent.immuneUntil[g] > w.tick + 1 do Sim.step(w) end
  check(not fire(w, 1), "immune through its next phase")
  Sim.step(w)
  fired, first = fire(w, 1)
  check(fired and first == g, "immunity over: rooted again")
  check(ent.rootUntil[g] > w.tick, "held")
end)

test("stage conditions: hold skips held enemies and bosses for a stun", function()
  local w = run("AIM_HOLD")
  local ent = w.ent
  local far = park(w, GRUNT, 50, 0)
  local mid = park(w, GRUNT, 30, 0)
  park(w, BOSS, 0, 55)
  local _, first = fire(w, 5)
  eq(first, far, "the farthest that a stun takes, not the boss")
  check(ent.stunUntil[far] > w.tick, "stunned")
  _, first = fire(w, 5)
  eq(first, mid, "the stunned one is held: the next")
  check(Target.holdable(w, park(w, ELITE, 10, 0)), "an elite can be held")
end)

test("stage conditions: nomark refuses a mark on top of the filter", function()
  local w = run("AIM_HOLD")
  local boss = park(w, BOSS, 10, 0)
  park(w, ARCHER, 15, 0)
  local _, first = fire(w, 2)
  eq(first, 0, "a melee boss and an archer: nobody")
  local g = park(w, GRUNT, 30, 0)
  _, first = fire(w, 2)
  eq(first, g, "the melee grunt behind them")
  -- A Buff's crowd gate counts through its stage.
  check(not fire(w, 3), "one melee non-boss within 40")
  park(w, GRUNT, 0, 20)
  check(fire(w, 3), "two")
  -- A Field with only a nomark spares the boss.
  fire(w, 4)
  local h = hits(w)
  check(h[boss] == nil and h[g] ~= nil, "the field spares the boss")
  eq(w.spec.abilities[w.spec.abilityIndex[4]].areaAll, 0, "a nomark alone is a filter")
end)

-- A mine (trip 10, life 30 once tripped) whose root pulse spares the boss.
sets.AIM_MINE = (function()
  local c = base({ strike(1, NEAR) })
  c.abilities[2] = { id = 2, act = D.ACT_PLACE, cd = 20, range = 60, school = D.NATURE, ward = 1 }
  c.abilities[3] = { id = 3, act = D.ACT_AREA, cd = 5, radius = 12, school = D.NATURE, power = 10000,
    rootTicks = 20, sel = { stage(D.F_NOMARK, nil, D.MARK_BOSS) } }
  c.wards = { { id = 1, kind = 60, hpBp = 1000, trip = 10, tripLife = 30, abilities = { 3 } } }
  c.tower.placeable = 2
  return c
end)()

test("mines: a mine trips only on an enemy its filter passes", function()
  local w = run("AIM_MINE")
  local ent = w.ent
  check(Abil.place(w, T.ownedRow(w, 2, w.towerSlot), 40 * SUB, 0), "placed")
  local mine = 0
  for i = 1, w.cache.allyN do
    local s = w.cache.ally[i]
    if ent.alive[s] and ent.role[s] == D.ROLE_WARD then mine = s end
  end
  check(mine > 0, "the mine stands")
  eq(w.spec.wards[1].tripFilter, D.F_NOMARK, "the trip takes its Area's filter")
  local boss = park(w, BOSS, 45, 0)
  local bossHit = false
  for _ = 1, 40 do
    Sim.step(w)
    if hits(w)[boss] then bossHit = true end
  end
  check(ent.alive[mine] and ent.wait[mine] == 1, "the boss on it: still waiting")
  check(not bossHit, "and the boss untouched")
  local g = park(w, GRUNT, 40, 3)
  Sim.step(w)
  eq(ent.wait[mine], 0, "a grunt trips it")
  local gHit = false
  for _ = 1, 10 do
    Sim.step(w)
    local h = hits(w)
    if h[boss] then bossHit = true end
    if h[g] then gHit = true end
  end
  check(gHit and not bossHit, "its pulse hits the grunt alone")
end)

test("stage conditions: compile checks", function()
  local function with(sel, more)
    return base({ strike(1, sel, more) })
  end
  local spec = Sim.compile(with({ both(D.F_MARK, D.S_NEAREST, D.MARK_WALKING, D.MARK_BOSS, 1) }))
  eq(spec.abilities[1].selNomark[1], D.MARK_BOSS, "nomark")
  eq(spec.abilities[1].selHold[1], 1, "hold")
  eq(spec.abilities[1].areaAll, 1, "a strike's stages filter no crowd")
  rejects(with({ both(D.F_ANY, D.S_NEAREST, 0, 3) }), "a stage's nomark must be a single bit")
  rejects(with({ both(D.F_ANY, D.S_NEAREST, 0, 0, 2) }), "content field hold out of range")
  rejects(with({ both(D.F_MARK, D.S_NEAREST, D.MARK_BOSS, D.MARK_BOSS) }), "a stage needs and refuses one mark")
  for _, m in ipairs({ D.MARK_HELD, D.MARK_STUNNED, D.MARK_BOSS }) do
    rejects(with({ both(D.F_MARK, D.S_NEAREST, m, 0, 1) }), "a hold stage takes no held enemy and no boss")
  end
  -- Acts that read no stage.
  local function act(a)
    local c = base({ strike(1, NEAR), a })
    return c
  end
  local one = { stage(D.F_ELITE) }
  rejects(act({ id = 2, act = D.ACT_INTERRUPT, cd = 20, range = 40, school = D.NATURE, sel = one }),
    "this act reads no selector")
  rejects(act({ id = 2, act = D.ACT_TOTEMS, cd = 20, school = D.NATURE, sel = one }), "this act reads no selector")
  rejects(act({ id = 2, act = D.ACT_BUFF, cd = 20, school = D.NATURE, buff = 1, sel = one }),
    "a buff's filter stage needs a crowd radius")
  rejects(act({ id = 2, act = D.ACT_BUFF, cd = 20, school = D.NATURE, buff = 1, crowdRadius = 20, minTargets = 1,
    sel = { stage(D.F_ELITE), stage(D.F_ANY) } }), "an area has one filter stage at most")
  spec = Sim.compile(act({ id = 2, act = D.ACT_BUFF, cd = 20, school = D.NATURE, buff = 1, crowdRadius = 20,
    minTargets = 1, sel = one }))
  eq(spec.abilities[2].areaFilter, D.F_ELITE, "a buff's stage filters its crowd")
  -- An Area whose minRange covers its radius.
  rejects(act({ id = 2, act = D.ACT_AREA, cd = 20, radius = 20, minRange = 20, school = D.NATURE }),
    "an area's minRange leaves it no room")
  check(pcall(Sim.compile, act({ id = 2, act = D.ACT_AREA, cd = 20, radius = 20, minRange = 19, school = D.NATURE })),
    "a ring")
  -- A mine's abilities share one filter.
  local c = T.deepCopy(sets.AIM_MINE)
  c.abilities[4] = { id = 4, act = D.ACT_AREA, cd = 5, radius = 12, school = D.NATURE, power = 10000 }
  c.wards[1].abilities = { 3, 4 }
  rejects(c, "a mine's abilities share one filter")
  c.abilities[4].sel = { stage(D.F_NOMARK, nil, D.MARK_BOSS) }
  check(pcall(Sim.compile, c), "the same filter twice")
end)

---------------------------------------------------------------------------
-- Trigger filters

sets.AIM_TRIGGERS = (function()
  local c = base({
    strike(1, NEAR, { power = 10000 }),
    strike(2, NEAR, { power = 10000, school = D.FIRE }),
    strike(3, NEAR, { status = 5 }),
    strike(4, NEAR, { status = 6 }),
  })
  c.statuses[5] = { id = 5, duration = 1000, period = 10, power = 100, school = D.FIRE }
  c.statuses[6] = { id = 6, duration = 1000, period = 10, power = 100, school = D.SHADOW }
  c.tower.triggers = {
    { on = D.ON_HIT, mark = D.MARK_BOSS, effect = D.EFF_COUNTER, a = 1, b = 1 },
    { on = D.ON_HIT, mark = FLAME, effect = D.EFF_COUNTER, a = 2, b = 1 },
    { on = D.ON_HIT, school = D.FIRE, effect = D.EFF_COUNTER, a = 3, b = 1 },
    { on = D.ON_DOT, school = D.FIRE, effect = D.EFF_COUNTER, a = 3, b = 100 },
  }
  return c
end)()

test("trigger filters: a mark trigger runs only on an enemy carrying the mark", function()
  local w = run("AIM_TRIGGERS")
  local ctr = w.ctr.value
  local g = park(w, GRUNT, 10, 0)
  fire(w, 1)
  eq(ctr[1], 0, "a grunt is no boss")
  eq(ctr[2], 0, "and carries no flame")
  Sim.Effect.applyStatus(w, g, 1, 0, 100)
  fire(w, 1)
  eq(ctr[2], 1, "a flame status")
  eq(ctr[1], 0, "still no boss")
  local b = run("AIM_TRIGGERS")
  park(b, BOSS, 10, 0)
  fire(b, 1)
  eq(b.ctr.value[1], 1, "a boss")
end)

test("trigger filters: a school trigger hears its school's hits and ticks", function()
  local w = run("AIM_TRIGGERS")
  local ctr = w.ctr.value
  park(w, GRUNT, 10, 0)
  fire(w, 1)
  eq(ctr[3], 0, "a Nature hit")
  fire(w, 2)
  eq(ctr[3], 1, "a Fire hit")
  fire(w, 4)
  for _ = 1, 25 do Sim.step(w) end
  eq(ctr[3], 1, "Shadow ticks do not count")
  fire(w, 3)
  for _ = 1, 25 do Sim.step(w) end
  eq(ctr[3], 201, "two Fire ticks")
end)

-- A hit worth 100, doubled on a flame target; a trigger on hits at a
-- flame target.
sets.AIM_SPENT = (function()
  local c = base({ strike(1, NEAR, { power = 10000, vsMark = FLAME, vsBp = 10000 }) })
  c.tower.triggers = { { on = D.ON_HIT, mark = FLAME, effect = D.EFF_COUNTER, a = 1, b = 1 } }
  return c
end)()

test("trigger filters: the hit that spends a mark's last charge still counts as marked", function()
  local w = run("AIM_SPENT")
  local g = park(w, GRUNT, 10, 0)
  Sim.Effect.applyStatus(w, g, w.spec.statusIndex[3], 1, 100)
  fire(w, 1)
  eq(hits(w)[g], 200, "the mark bonus")
  eq(w.ctr.value[1], 1, "and the trigger heard a marked hit")
  check(not Target.hasMark(w, g, FLAME), "the charge is spent")
  fire(w, 1)
  eq(hits(w)[g], 100, "no mark left")
  eq(w.ctr.value[1], 1, "no trigger")
end)

test("trigger filters: compile checks marks and schools against the event", function()
  local function with(t)
    local c = base({ strike(1, NEAR) })
    c.tower.triggers = { t }
    return c
  end
  for _, on in ipairs({ D.ON_HIT, D.ON_CRIT, D.ON_KILL, D.ON_CAST, D.ON_DOT, D.ON_HIT_TAKEN }) do
    check(pcall(Sim.compile, with({ on = on, mark = D.MARK_HELD, effect = D.EFF_COUNTER, a = 1, b = 1 })),
      "a mark on event " .. on)
  end
  for _, on in ipairs({ D.ON_HIT, D.ON_CRIT, D.ON_KILL, D.ON_CAST, D.ON_DOT }) do
    check(pcall(Sim.compile, with({ on = on, school = D.FIRE, effect = D.EFF_COUNTER, a = 1, b = 1 })),
      "a school on event " .. on)
  end
  for _, on in ipairs({ D.ON_WAVE, D.ON_EXPIRE }) do
    rejects(with({ on = on, mark = D.MARK_HELD, effect = D.EFF_COUNTER, a = 1, b = 1 }),
      "a mark filter needs an enemy target")
  end
  for _, on in ipairs({ D.ON_HIT_TAKEN, D.ON_WAVE, D.ON_EXPIRE }) do
    rejects(with({ on = on, school = D.FIRE, effect = D.EFF_COUNTER, a = 1, b = 1 }),
      "a school filter needs an ability or a status")
  end
  rejects(with({ on = D.ON_HIT, mark = 3, effect = D.EFF_COUNTER, a = 1, b = 1 }), "a trigger mark must be a single bit")
  -- Filters that could never match together.
  local function on(t, abilities, statuses)
    local c = base(abilities)
    for k, v in pairs(statuses or {}) do c.statuses[k] = v end
    c.tower.triggers = { t }
    return c
  end
  local area = { id = 2, act = D.ACT_AREA, cd = 20, radius = 20, school = D.NATURE }
  local buff = { id = 3, act = D.ACT_BUFF, cd = 20, school = D.NATURE, buff = 1 }
  local fire2 = strike(4, NEAR, { school = D.FIRE })
  rejects(on({ on = D.ON_CAST, mark = D.MARK_HELD, ability = 2, effect = D.EFF_COUNTER, a = 1, b = 1 },
    { strike(1, NEAR), area }), "a mark filter needs a cast with a target")
  rejects(on({ on = D.ON_CAST, mark = D.MARK_HELD, ability = 3, effect = D.EFF_COUNTER, a = 1, b = 1 },
    { strike(1, NEAR), buff }), "a mark filter needs a cast with a target")
  check(pcall(Sim.compile, on({ on = D.ON_CAST, mark = D.MARK_HELD, ability = 1, effect = D.EFF_COUNTER, a = 1,
    b = 1 }, { strike(1, NEAR) })), "a strike's cast has a target")
  check(pcall(Sim.compile, on({ on = D.ON_HIT, mark = D.MARK_HELD, ability = 2, effect = D.EFF_COUNTER, a = 1,
    b = 1 }, { strike(1, NEAR), area })), "an area's hits do")
  rejects(on({ on = D.ON_HIT, school = D.FIRE, ability = 1, effect = D.EFF_COUNTER, a = 1, b = 1 },
    { strike(1, NEAR) }), "a school filter differs from its ability's")
  check(pcall(Sim.compile, on({ on = D.ON_HIT, school = D.FIRE, ability = 4, effect = D.EFF_COUNTER, a = 1, b = 1 },
    { strike(1, NEAR), fire2 })), "the ability's own school")
  local shadow = { [5] = { id = 5, duration = 100, period = 10, power = 100, school = D.SHADOW } }
  rejects(on({ on = D.ON_DOT, school = D.FIRE, status = 5, effect = D.EFF_COUNTER, a = 1, b = 1 },
    { strike(1, NEAR) }, shadow), "a school filter differs from its status's")
  check(pcall(Sim.compile, on({ on = D.ON_DOT, school = D.SHADOW, status = 5, effect = D.EFF_COUNTER, a = 1, b = 1 },
    { strike(1, NEAR) }, shadow)), "the status's own school")
  -- A status tick, a hit taken, a wave start and an expiry come from no
  -- ability row: neither an ability nor an ability tag can match them. A
  -- tick's tags are its status's: a tag no ticking status carries is
  -- refused; an expiry's are its ally's: a tag no ward or pet carries is
  -- refused.
  local ROWLESS = "this event has no ability to match"
  for _, ev in ipairs({ D.ON_DOT, D.ON_HIT_TAKEN, D.ON_WAVE, D.ON_EXPIRE }) do
    rejects(on({ on = ev, ability = 1, effect = D.EFF_COUNTER, a = 1, b = 1 }, { strike(1, NEAR) }), ROWLESS)
    rejects(on({ on = ev, tag = D.TAG_SPELL, effect = D.EFF_COUNTER, a = 1, b = 1 }, { strike(1, NEAR) }),
      ev == D.ON_DOT and "no status tick carries this tag"
        or ev == D.ON_EXPIRE and "no ward or pet carries this tag" or ROWLESS)
    check(pcall(Sim.compile, on({ on = ev, effect = D.EFF_COUNTER, a = 1, b = 1 }, { strike(1, NEAR) })),
      "event " .. ev .. " with no ability filter")
  end
  rejects(on({ on = D.ON_DOT, ability = 1, status = 5, effect = D.EFF_COUNTER, a = 1, b = 1 },
    { strike(1, NEAR) }, shadow), ROWLESS)
  rejects(on({ on = D.ON_DOT, ability = 1, school = D.HOLY, effect = D.EFF_COUNTER, a = 1, b = 1 },
    { strike(1, NEAR) }), ROWLESS)
  for _, ev in ipairs({ D.ON_HIT, D.ON_CRIT, D.ON_KILL, D.ON_CAST }) do
    check(pcall(Sim.compile, on({ on = ev, ability = 1, tag = D.TAG_SPELL, effect = D.EFF_COUNTER, a = 1, b = 1 },
      { strike(1, NEAR) })), "event " .. ev .. " names an ability and a tag")
  end
  check(pcall(Sim.compile, on({ on = D.ON_HIT, ability = 1, effect = D.EFF_COUNTER, a = 1, b = 1 },
    { strike(1, NEAR) })), "a hit names its ability")
  rejects(with({ on = D.ON_HIT, school = 8, effect = D.EFF_COUNTER, a = 1, b = 1 }),
    "content field school out of range")
end)

---------------------------------------------------------------------------
-- Replays, restores and allocation

-- The fixture's waves and enemies with every new score, a filtered Field
-- and Area, a stage buff and both trigger filters.
sets.AIM_MIX = (function()
  local c = T.deepCopy(ns.Content.fixture)
  local tags = D.TAG_SPELL
  c.tower.hp = 100000
  c.statuses = { { id = 1, duration = 60, period = 10, power = 1000, school = D.FIRE, mark = FLAME } }
  c.buffs = { { id = 1, duration = 40 } }
  c.counters = { { id = 1, cap = 5 } }
  local function s(id, cd, sel, more)
    local a = { id = id, act = D.ACT_STRIKE, cd = cd, range = 60, school = D.NATURE, tags = tags, power = 4000,
      sel = sel }
    for k, v in pairs(more or {}) do a[k] = v end
    return a
  end
  c.abilities = {
    s(1, 9, { stage(D.F_ANY, D.S_RANDOM) }),
    s(2, 13, { stage(D.F_ANY, D.S_FARTHEST, nil, 1), stage(D.F_ANY, D.S_HPMIN) }, { school = D.FIRE, status = 1 }),
    s(3, 17, { stage(D.F_MARK, D.S_MARKS, FLAME), stage(D.F_NOMARK, D.S_HPLOW, D.MARK_WALKING) }),
    s(4, 21, { both(D.F_ANY, D.S_DENSE, 0, 0, 1), stage(D.F_ANY, D.S_DENSE) }, { minRange = 10, rootTicks = 20 }),
    { id = 5, act = D.ACT_AREA, cd = 15, radius = 30, school = D.NATURE, power = 3000, minTargets = 2,
      sel = { both(D.F_MARK, nil, D.MARK_WALKING, D.MARK_BOSS) } },
    { id = 6, act = D.ACT_FIELD, cd = 40, school = D.NATURE, power = 1000, sel = { stage(D.F_LACKS, nil, 1) } },
    s(7, 11, { stage(D.F_MARK, D.S_RANDOM, D.MARK_LOW), stage(D.F_ANY, D.S_RANDOM) }, { power = 2000 }),
  }
  c.tower.abilities = { 1, 2, 3, 4, 5, 6, 7 }
  c.tower.triggers = {
    { on = D.ON_DOT, school = D.FIRE, effect = D.EFF_COUNTER, a = 1, b = 1, c = 2 },
    { on = D.ON_HIT, mark = D.MARK_LOW, effect = D.EFF_BUFF, a = 1, chance = 5000 },
  }
  return c
end)()

sets.AIM_MIX_NORANDOM = (function()
  local c = T.deepCopy(sets.AIM_MIX)
  c.abilities[1].sel = { stage(D.F_ANY, D.S_NEAREST) }
  c.abilities[7].sel = { stage(D.F_ANY, D.S_NEAREST) }
  return c
end)()

local function play(w, limit, each)
  while w.status == "running" and w.tick < limit do
    Sim.step(w)
    if each then each(w) end
  end
  return w
end

test("targeting: replays agree and restores continue bit-identically", function()
  local LIMIT = 1000
  local a, b = play(run("AIM_MIX", 5), LIMIT), play(run("AIM_MIX", 5), LIMIT)
  eq(Sim.hash(a), Sim.hash(b), "same seed, same run")
  check(a.status ~= "faulted", "the run stands")
  local seen = T.firedIds(run("AIM_MIX", 5), LIMIT)
  for id = 1, 7 do check(seen[id], "ability " .. id .. " fires") end
  local other = play(run("AIM_MIX", 6), LIMIT)
  check(Sim.hash(other) ~= Sim.hash(a), "another seed, another run")
  local hashes, snaps = {}, {}
  play(run("AIM_MIX", 6), LIMIT, function(w)
    hashes[w.tick] = Sim.hash(w)
    if w.tick % 89 == 7 then snaps[#snaps + 1] = Sim.snapshot(w) end
  end)
  check(#snaps >= 8, "snapshots: " .. #snaps)
  for _, snap in ipairs(snaps) do
    local w = assert(Sim.restore(snap))
    eq(w.cache.hPick, Rng.find(w, Rng.PICK, 0), "the PICK handle")
    eq(Sim.snapshot(w), snap, "re-snapshot")
    play(w, w.tick + 120, function(x) eq(Sim.hash(x), hashes[x.tick], "restored, tick " .. x.tick) end)
  end
end)

test("targeting: the random stages draw from PICK alone", function()
  local w = run("AIM_MIX", 5)
  local fresh = run("AIM_MIX", 5)
  local function words(x, h)
    local off = (h - 1) * 6
    return table.concat({ x.rng.s[off + 1], x.rng.s[off + 2], x.rng.s[off + 3] }, ",")
  end
  play(w, 400)
  check(words(w, w.cache.hPick) ~= words(fresh, fresh.cache.hPick), "PICK moved")
  -- Without the random stages the run draws nothing from PICK.
  local n = play(run("AIM_MIX_NORANDOM", 5), 400)
  eq(words(n, n.cache.hPick), words(fresh, fresh.cache.hPick), "PICK untouched")
end)

test("targeting: step() allocates nothing with every score and filter at 400 enemies", function()
  local w = run("AIM_MIX", 3)
  for i = 1, 400 do World.spawnEnemy(w, (i % 3) + 1, (i * 53) % 256) end
  for _ = 1, 40 do Sim.step(w) end
  local kb = T.allocatedKB(function()
    for _ = 1, 300 do if w.status == "running" then Sim.step(w) end end
  end)
  check(kb == 0, ("step allocated %.3f KB over 300 ticks"):format(kb))
end)
