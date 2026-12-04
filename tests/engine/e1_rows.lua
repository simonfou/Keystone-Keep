-- The row pipeline: priority passes, gates, fallbacks, talents that own
-- timed rows and the ultimate cooldown override against a boss. Built on
-- small content of its own, registered at load as Content.sets.ROWS_*.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local World = Sim.World
local test, eq, check, fp = T.test, T.eq, T.check, T.fp

local BP = D.BP
local NEAR = { { filter = D.F_ANY, score = D.S_NEAREST } }
local LOCAL = D.TAG_LOCAL
-- Enemy spec indices of base(): a durable grunt, a one-hit grunt, an
-- elite, a boss and an archer.
local GRUNT, FRAIL, ELITE, BOSS, ARCHER = 1, 2, 3, 4, 5

-- A tower that never falls, enemies that deal no damage, and a single
-- wave far away: tests park the enemies they need. Crits are off unless
-- crit is set.
local function base(abilities, opts)
  opts = opts or {}
  local c = {
    rules = { spawnRadius = 100, armorK = 100 },
    unit = 100,
    tower = { kind = 1, x = 0, y = 0, radius = 8, hp = 1000000, armor = 0, abilities = {},
      mods = not opts.crit and { { stat = D.M_CRIT, value = -500 } } or nil },
    abilities = {},
    buffs = {
      { id = 1, duration = 200 },
      { id = 2, duration = 100 },
      { id = 3, duration = 100000, ultimate = 1, cdTo = 10, cdTag = LOCAL },
      { id = 4, duration = 100000, cdTo = 10, cdTag = LOCAL },
    },
    counters = { { id = 1, cap = 1 } },
    enemies = {
      { kind = 2, hp = 1000000, armor = 0, radius = 2, speed = 100, damage = 0, cooldown = 20, range = 0 },
      { kind = 3, hp = 1, armor = 0, radius = 2, speed = 100, damage = 0, cooldown = 20, range = 0 },
      { kind = 4, hp = 1000000, armor = 0, radius = 3, speed = 100, damage = 0, cooldown = 20, range = 0,
        flags = D.FLAG_ELITE },
      { kind = 5, hp = 1000000, armor = 0, radius = 4, speed = 100, damage = 0, cooldown = 20, range = 0,
        flags = D.FLAG_BOSS },
      { kind = 6, hp = 1000000, armor = 0, radius = 2, speed = 100, damage = 0, cooldown = 20, range = 45 },
    },
    waves = { { at = 100000, groups = { { enemy = 2, count = 1, every = 1, delay = 0 } } } },
  }
  for i, a in ipairs(abilities) do
    c.abilities[i] = a
    if not a.notOnTower then c.tower.abilities[#c.tower.abilities + 1] = a.id end
    a.notOnTower = nil
  end
  return c
end

-- A strike of id: range 60, nearest target, no damage unless power is
-- given; extra fields from more.
local function strike(id, cd, more)
  local a = { id = id, act = D.ACT_STRIKE, cd = cd, range = 60, school = D.NATURE, tags = D.TAG_SPELL,
    power = 0, sel = NEAR }
  for k, v in pairs(more or {}) do a[k] = v end
  return a
end

local function with(a, more)
  for k, v in pairs(more) do a[k] = v end
  return a
end

local function quietBase(id)
  -- A base attack that never comes off its start delay in these tests.
  return strike(id, 1000, { delay = 100000 })
end

local sets = ns.Content.sets

local function run(class, seed, extra)
  local h = { seed = seed or 7, keystone = 1, class = class }
  for k, v in pairs(extra or {}) do h[k] = v end
  return Sim.newRun(h)
end

-- Spawns enemy spec e standing still at (x, y) arena units.
local function park(w, e, x, y)
  local s = World.spawnEnemy(w, e, 0)
  w.ent.x[s], w.ent.y[s] = x * 256, y * 256
  w.ent.dist[s], w.ent.speed[s] = 0, 0
  w.grid.stale = true
  return s
end

-- Steps once; returns the ability ids fired, in order (shot and area
-- events), and the buff ids applied.
local function step(w)
  Sim.drainEvents(w, function() end)
  Sim.step(w)
  local fired, buffs = {}, {}
  Sim.drainEvents(w, function(kind, a, b, x, y, v)
    if kind == "shot" then fired[#fired + 1] = v end
    if kind == "area" then fired[#fired + 1] = b end
    if kind == "buff" and b == 1 then buffs[#buffs + 1] = a end
  end)
  return fired, buffs
end

-- Steps to tick limit; returns for each ability id the ticks it fired on.
local function fireTicks(w, limit, each)
  local out = {}
  while w.status == "running" and w.tick < limit do
    if each then each(w) end
    local t = w.tick
    local fired = step(w)
    for _, id in ipairs(fired) do
      out[id] = out[id] or {}
      out[id][#out[id] + 1] = t
    end
  end
  return out
end

local function count(list) return list and #list or 0 end

local function rowOf(w, id) return T.ownedRow(w, id, w.towerSlot) end

local function buffIndex(w, id) return w.spec.buffIndex[id] end

local function rejects(content, msg)
  local ok, err = pcall(Sim.compile, content)
  check(not ok, msg .. ": accepted")
  eq(err, msg, "the rule that fires")
end

---------------------------------------------------------------------------
-- Priority passes

-- Rows in the order 1, 2 (late), 3 (prio 5), 4 and 5 (prio 3), 6.
sets.ROWS_PASSES = base({
  strike(1, 20), strike(2, 20, { prio = 12 }), strike(3, 20, { prio = 5 }),
  strike(4, 20, { prio = 3 }), strike(5, 20, { prio = 3 }), strike(6, 20),
})
-- A prio-3 row and the base attack, both after one frail enemy.
sets.ROWS_EARLY = base({ strike(1, 20, { power = 10000 }), strike(2, 20, { power = 10000, prio = 3 }) })
sets.ROWS_NORMAL = base({ strike(1, 20, { power = 10000 }), strike(2, 20, { power = 10000 }) })

test("rows: early rows by prio then row, then normal rows in row order, then late rows", function()
  local w = run("ROWS_PASSES")
  park(w, GRUNT, 30, 0)
  local fired = step(w)
  eq(table.concat(fired, ","), "4,5,3,1,6,2", "firing order on the first tick")
end)

test("rows: an early row takes the target a normal row would have taken", function()
  local w = run("ROWS_EARLY")
  park(w, FRAIL, 30, 0)
  local fired = step(w)
  eq(table.concat(fired, ","), "2", "the prio-3 row fires alone")
  check(w.abl.acc[rowOf(w, 1)] <= 0, "the base attack waits, ready")
  local n = run("ROWS_NORMAL")
  park(n, FRAIL, 30, 0)
  eq(table.concat(step(n), ","), "1", "in row order the base attack takes it")
end)

-- The fixture with a second bolt: at the normal prio, late on the last row
-- with the base attack early, and the same with every prio left out.
do
  local function fixtureWith(prio1, prio2)
    local c = T.deepCopy(ns.Content.fixture)
    local a2 = T.deepCopy(c.abilities[1])
    a2.id, a2.cd, a2.power = 2, 11, 6000
    c.abilities[2] = a2
    c.tower.abilities = { 1, 2 }
    c.abilities[1].prio, a2.prio = prio1, prio2
    return c
  end
  sets.ROWS_ORDER8 = fixtureWith(nil, nil)
  sets.ROWS_ORDERPRIO = fixtureWith(3, 12)
end

test("rows: priorities that follow row order leave the run as it is", function()
  local a = T.runToEnd(run("ROWS_ORDER8", 20261031))
  local b = T.runToEnd(run("ROWS_ORDERPRIO", 20261031))
  check(b.spec.anyPrio == 1 and a.spec.anyPrio == 0, "only the second set has priorities")
  eq(b.tick, a.tick, "ticks")
  eq(b.status, a.status, "status")
  b.header.content, b.header.class = a.header.content, a.header.class
  eq(Sim.hash(b), Sim.hash(a), "hash with the class and content hash set aside")
end)

-- A Totems act on the normal pass drops four slot wards whose rows are
-- late, early, normal and late again.
sets.ROWS_DROP = (function()
  local ward = function(id, elem, ab) return { id = id, kind = 20 + elem, hpBp = 1000, elem = elem, abilities = { ab } } end
  local c = base({
    quietBase(1),
    { id = 2, act = D.ACT_TOTEMS, cd = 1000, delay = 50, school = D.NATURE, tags = D.TAG_TOTEM },
    with(strike(11, 1000, { prio = 12 }), { notOnTower = true }),
    with(strike(12, 1000, { prio = 3 }), { notOnTower = true }),
    with(strike(13, 1000), { notOnTower = true }),
    with(strike(14, 1000, { prio = 15 }), { notOnTower = true }),
  })
  c.wards = { ward(101, 1, 11), ward(102, 2, 12), ward(103, 3, 13), ward(104, 4, 14) }
  c.tower.totems = { 101, 102, 103, 104 }
  return c
end)()

test("rows: a row added during a tick joins the late pass that tick, the early pass the next", function()
  local w = run("ROWS_DROP")
  park(w, GRUNT, 30, 0)
  -- The first tick: the opening drop's rows fire in their passes.
  eq(table.concat(step(w), ","), "12,13,11,14", "first tick")
  for _ = 1, 48 do step(w) end
  -- At tick 49 the Totems act drops the four afresh. The new rows come
  -- after the row loop's end, so the new normal row waits like the early
  -- one, while the late pass, rebuilt after the normal rows, takes the
  -- new late rows at once.
  eq(table.concat(step(w), ","), "11,14", "the redrop tick")
  eq(table.concat(step(w), ","), "12,13", "the tick after")
end)

---------------------------------------------------------------------------
-- Gates

-- Buff 1 (200 ticks) from row 2 at tick 9 (a start delay of d ticks makes
-- a row ready on tick d - 1); a Field pulse every 20 ticks while it is up,
-- and the same pulse ungated.
sets.ROWS_PULSE = base({
  quietBase(1),
  { id = 2, act = D.ACT_BUFF, cd = 10000, delay = 10, school = D.NATURE, buff = 1 },
  { id = 3, act = D.ACT_FIELD, cd = 20, school = D.NATURE, needBuff = 1 },
  { id = 4, act = D.ACT_FIELD, cd = 20, school = D.NATURE },
})

test("gates: a 200-tick buff gates a 20-tick pulse exactly 10 times", function()
  local w = run("ROWS_PULSE")
  park(w, GRUNT, 30, 0)
  local ticks = fireTicks(w, 600)
  eq(count(ticks[3]), 10, "gated pulses")
  eq(ticks[3][1], 9, "the first with the buff")
  eq(ticks[3][10], 189, "the last 20 ticks before its end")
  eq(count(ticks[4]), 30, "the ungated pulse all along")
end)

-- Bear (buff 2, 100 ticks) from row 2 every 300 ticks from tick 49; Cat
-- swipes wait while it is up, Bear swipes need it.
sets.ROWS_FORMS = base({
  quietBase(1),
  { id = 2, act = D.ACT_BUFF, cd = 300, delay = 50, school = D.NATURE, buff = 2 },
  strike(3, 10, { noBuff = 2 }),
  strike(4, 10, { needBuff = 2 }),
})

test("gates: noBuff holds while needBuff fires", function()
  local w = run("ROWS_FORMS")
  park(w, GRUNT, 30, 0)
  local ticks = fireTicks(w, 600)
  local function bear(t) return (t >= 49 and t < 149) or (t >= 349 and t < 449) end
  for _, t in ipairs(ticks[3]) do check(not bear(t), "a cat swipe at " .. t) end
  for _, t in ipairs(ticks[4]) do check(bear(t), "a bear swipe at " .. t) end
  eq(count(ticks[4]), 20, "bear swipes")
  eq(table.concat(ticks[3], ",", 1, 6), "0,10,20,30,40,149", "cat swipes wait out the form")
end)

-- Strikes and an Area with crowd gates: 2 at least 3 within 30, 3 at
-- most 1 within 30, 4 an Area of radius 25 holding at least 3, 5 an elite
-- within 30.
sets.ROWS_CROWD = base({
  quietBase(1),
  strike(2, 5, { minTargets = 3, crowdRadius = 30 }),
  strike(3, 5, { maxTargets = 1, crowdRadius = 30 }),
  { id = 4, act = D.ACT_AREA, cd = 5, radius = 25, school = D.NATURE, minTargets = 3 },
  strike(5, 5, { crowdElite = 1, crowdRadius = 30 }),
})

test("gates: a crowd count waits for its third enemy, a maximum and an elite", function()
  local w = run("ROWS_CROWD")
  park(w, GRUNT, 20, 0)
  park(w, GRUNT, 50, 0)
  local ticks = fireTicks(w, 10)
  eq(count(ticks[2]), 0, "one within 30: no crowd strike")
  eq(count(ticks[3]), 2, "at most one within 30")
  eq(count(ticks[4]), 0, "no crowd area")
  park(w, GRUNT, 0, 20)
  ticks = fireTicks(w, 20)
  eq(count(ticks[2]), 0, "two within 30: still waits")
  eq(count(ticks[3]), 0, "two within 30: past the maximum")
  park(w, GRUNT, -20, 0)
  local t0 = w.tick
  ticks = fireTicks(w, 30)
  eq(ticks[2] and ticks[2][1], t0, "the third enemy lets it fire at once")
  eq(count(ticks[2]), 2, "then on its cooldown")
  eq(count(ticks[4]), 2, "the area holds three")
  eq(count(ticks[5]), 0, "no elite yet")
  park(w, ELITE, 40, 0)
  eq(count(fireTicks(w, 40)[5]), 0, "an elite at 40 is too far")
  park(w, ELITE, 0, -25)
  eq(count(fireTicks(w, 50)[5]), 2, "an elite within 30")
end)

-- Row 2 strikes while the tower is at half health or below.
sets.ROWS_HP = base({ quietBase(1), strike(2, 5, { hpBelow = 5000 }) })

test("gates: hpBelow reads the tower's health share", function()
  local w = run("ROWS_HP")
  park(w, GRUNT, 30, 0)
  local t = w.towerSlot
  w.ent.hp[t] = w.ent.maxHp[t] / 2 + 1
  eq(count(fireTicks(w, 10)[2]), 0, "above half")
  w.ent.hp[t] = w.ent.maxHp[t] / 2
  eq(count(fireTicks(w, 20)[2]), 2, "at half")
end)

-- Row 2 refreshes buff 2 (100 ticks) once it ends within 20 ticks; row 3
-- refreshes buff 1 (200 ticks) only once it is no longer up.
sets.ROWS_REFRESH = base({
  quietBase(1),
  { id = 2, act = D.ACT_BUFF, cd = 1, school = D.NATURE, buff = 2, noBuff = 2, buffLeft = 20 },
  { id = 3, act = D.ACT_BUFF, cd = 1, school = D.NATURE, buff = 1, noBuff = 1 },
})

test("gates: buffLeft refreshes a buff that ends within it", function()
  local w = run("ROWS_REFRESH")
  park(w, GRUNT, 30, 0)
  local ticks = fireTicks(w, 500)
  eq(table.concat(ticks[2], ","), "0,80,160,240,320,400,480", "refreshed 20 ticks before its end")
  eq(table.concat(ticks[3], ","), "0,200,400", "refreshed on its end tick")
  check(T.Sim.Buff.active(w, buffIndex(w, 1)) and T.Sim.Buff.active(w, buffIndex(w, 2)), "both still up")
end)

-- Row 2 needs buff 1 and has crits on: a failing gate keeps its
-- accumulator and draws nothing.
sets.ROWS_DRAW = base({ quietBase(1), strike(2, 50, { needBuff = 1, power = 100 }) }, { crit = true })

test("gates: a failing gate keeps the accumulator, adds no cooldown and draws nothing", function()
  local w = run("ROWS_DRAW")
  park(w, GRUNT, 30, 0)
  local r = rowOf(w, 2)
  step(w)
  local acc, rng = w.abl.acc[r], fp(w.rng.s)
  check(acc <= 0, "ready")
  for _ = 1, 30 do step(w) end
  eq(w.abl.acc[r], acc, "accumulator kept")
  eq(fp(w.rng.s), rng, "no draw")
  T.Sim.Buff.apply(w, buffIndex(w, 1))
  local fired = step(w)
  eq(table.concat(fired, ","), "2", "fires once the buff is up")
  eq(w.abl.acc[r], acc + 50 * BP, "with its cooldown")
  check(fp(w.rng.s) ~= rng, "and its crit draw")
end)

-- Triggers that fire gated passive rows: an extra attack of row 3 on each
-- hit of the base attack, a full counter firing row 4, a later firing of
-- row 5; each needs buff 2, which row 2 applies at tick 99 (a start
-- delay of d ticks makes a row ready on tick d - 1) in the early pass.
sets.ROWS_PATHS = (function()
  local c = base({
    strike(1, 10, { power = 10000 }),
    { id = 2, act = D.ACT_BUFF, cd = 10000, delay = 100, school = D.NATURE, buff = 2, prio = 1 },
    strike(3, 1, { passive = 1, needBuff = 2 }),
    strike(4, 1, { passive = 1, needBuff = 2 }),
    strike(5, 1, { passive = 1, needBuff = 2 }),
  })
  c.tower.triggers = {
    { on = D.ON_HIT, ability = 1, effect = D.EFF_EXTRA, a = 3, b = 1, c = 10000 },
    { on = D.ON_HIT, ability = 1, effect = D.EFF_COUNTER, a = 1, b = 1, c = 4 },
    { on = D.ON_HIT, ability = 1, effect = D.EFF_LATER, a = 5, b = 5, c = 10000 },
  }
  return c
end)()

test("gates: an extra attack, a counter and a later firing of a gated row wait for its window", function()
  local w = run("ROWS_PATHS")
  park(w, GRUNT, 30, 0)
  local ticks = fireTicks(w, 100)
  eq(count(ticks[1]), 10, "the base attack hits")
  eq(count(ticks[3]) + count(ticks[4]) + count(ticks[5]), 0, "nothing gated fires before the buff")
  eq(w.ctr.value[1], 1, "the counter stays full")
  ticks = fireTicks(w, 300)
  eq(table.concat(ticks[3], ","), "100,110,120,130,140,150,160,170,180,190", "extra attacks in the window")
  eq(table.concat(ticks[4], ","), "100,110,120,130,140,150,160,170,180,190", "counter firings in the window")
  eq(table.concat(ticks[5], ","), "105,115,125,135,145,155,165,175,185,195", "later firings in the window")
  eq(w.ctr.value[1], 1, "the counter full again after the window")
end)

test("gates: compile checks", function()
  rejects(base({ strike(1, 10, { needBuff = 9 }) }), "content names an unknown buff")
  rejects(base({ strike(1, 10, { buffLeft = 10 }) }), "a buff window needs a buff to wait on")
  rejects(base({ strike(1, 10, { minTargets = 3, maxTargets = 2, crowdRadius = 20 }) }),
    "a crowd's minimum is above its maximum")
  rejects(base({ strike(1, 10, { minTargets = 3 }) }), "a crowd count needs a radius")
  rejects(base({ strike(1, 10, { crowdElite = 1 }) }), "a crowd count needs a radius")
  rejects(base({ strike(1, 10, { crowdRadius = 20 }) }), "a crowd radius needs a count")
  rejects(base({ strike(1, 10, { maxTargets = 65, crowdRadius = 20 }) }), "content field maxTargets out of range")
  rejects(base({ strike(1, 10, { hpBelow = 10001 }) }), "content field hpBelow out of range")
  local ult = base({ strike(1, 10), { id = 2, act = D.ACT_BUFF, cd = 1, school = D.NATURE, buff = 3, needBuff = 1 } })
  ult.tower.abilities, ult.tower.ultimate = { 1 }, 2
  rejects(ult, "a manual ability has no gate and no fallback")
  local area = base({ strike(1, 10), { id = 2, act = D.ACT_AREA, cd = 1, radius = 20, school = D.NATURE, maxTargets = 0 } })
  check(pcall(Sim.compile, area), "an Area counts in its own radius")
end)

---------------------------------------------------------------------------
-- Fallbacks

-- Fixture rows, named in the tests after the spells they stand for, not
-- after any class kit: "Heroic Strike" (range 16, cooldown 24) falls back
-- to "Throw" (range 60); "Multi-Shot" (3 within 60) to "Aimed Shot".
sets.ROWS_HEROIC = base({
  strike(1, 24, { range = 16, orElse = 2 }),
  strike(2, 1, { passive = 1 }),
  strike(3, 30, { minTargets = 3, crowdRadius = 60, orElse = 4 }),
  strike(4, 1, { passive = 1 }),
})

test("fallbacks: Heroic Strike falls back to Throw on an archer at 45", function()
  local w = run("ROWS_HEROIC")
  park(w, ARCHER, 45, 0)
  local ticks = fireTicks(w, 50)
  eq(table.concat(ticks[2] or {}, ","), "0,24,48", "Throw on Heroic Strike's cooldown")
  eq(count(ticks[1]), 0, "Heroic Strike never reaches")
  eq(w.abl.acc[rowOf(w, 1)], 23 * BP, "the row kept the cooldown it added")
  local n = run("ROWS_HEROIC")
  park(n, GRUNT, 10, 0)
  ticks = fireTicks(n, 50)
  eq(table.concat(ticks[1], ","), "0,24,48", "Heroic Strike in reach")
  eq(count(ticks[2]), 0, "no Throw")
end)

test("fallbacks: Multi-Shot under three targets falls back to Aimed Shot", function()
  local w = run("ROWS_HEROIC")
  park(w, GRUNT, 10, 0)
  park(w, GRUNT, 40, 0)
  local ticks = fireTicks(w, 31)
  eq(table.concat(ticks[4], ","), "0,30", "Aimed Shot with two")
  eq(count(ticks[3]), 0, "no Multi-Shot")
  park(w, GRUNT, 0, 50)
  ticks = fireTicks(w, 61)
  eq(table.concat(ticks[3], ","), "60", "Multi-Shot with three")
  eq(count(ticks[4]), 0, "no Aimed Shot")
end)

test("fallbacks: the reach check and compile checks", function()
  local function kit(fbOnCard)
    local c = base({ strike(1, 24, { range = 16, orElse = 2 }), strike(2, 1, { passive = 1, range = 50 }) })
    if fbOnCard then
      c.tower.abilities = { 1 }
      c.cards = { { id = 9001, kind = D.CARD_TALENT, icon = 1, abilities = { 2 } } }
    end
    return c
  end
  check(pcall(Sim.compile, kit(false)), "the kit's fallback reaches the archer")
  rejects(kit(true), "an enemy outranges the tower")
  local short = kit(false)
  short.abilities[1].orElse = nil
  rejects(short, "an enemy outranges the tower")
  local function far(edit)
    local c = base({ strike(1, 10, { orElse = 2 }), strike(2, 1, { passive = 1 }), strike(3, 1, { passive = 1 }) })
    edit(c)
    return c
  end
  check(pcall(Sim.compile, far(function(c) c.abilities[2].passive = nil end)), "a timed fallback")
  rejects(far(function(c) c.abilities[2].orElse = 3 end),
    "a fallback is not manual and has no fallback of its own")
  rejects(far(function(c)
    c.abilities[2] = { id = 2, act = D.ACT_PLACE, cd = 10, range = 30, school = D.NATURE, ward = 101 }
    c.tower.abilities, c.tower.placeable = { 1, 3 }, 2
    c.wards = { { id = 101, kind = 20, hpBp = 1000, life = 100 } }
  end), "a fallback is not manual and has no fallback of its own")
  rejects(far(function(c) c.abilities[1].passive = 1 end), "only a timed ability has a fallback")
  rejects(far(function(c)
    c.abilities[2] = { id = 2, act = D.ACT_AREA, cd = 1, radius = 10, school = D.NATURE, passive = 1,
      origin = D.ORIGIN_TARGET }
  end), "a fallback has no target to aim at")
  rejects(far(function(c)
    c.tower.abilities = { 1, 3 }
    c.wards = { { id = 101, kind = 20, hpBp = 1000, life = 100, abilities = { 2 } } }
  end), "a fallback belongs to the ability's own owner")
  rejects(far(function(c) c.abilities[1].orElse = 99 end), "content names an unknown ability")
end)

---------------------------------------------------------------------------
-- Priorities: who may take one

test("rows: compile checks on priorities", function()
  rejects(base({ strike(1, 10, { prio = 0 }) }), "content field prio out of range")
  rejects(base({ strike(1, 10, { prio = 16 }) }), "content field prio out of range")
  local function ally(edit)
    local c = base({ strike(1, 10), with(strike(2, 10, { prio = 3 }), { notOnTower = true }) })
    edit(c)
    return c
  end
  check(pcall(Sim.compile, ally(function(c)
    c.wards = { { id = 101, kind = 20, hpBp = 1000, elem = D.EARTH, abilities = { 2 } } }
  end)), "a slot ward's ability takes a priority")
  local PRIO = "only the tower's and its slot wards' abilities take a priority"
  rejects(ally(function(c)
    c.wards = { { id = 101, kind = 20, hpBp = 1000, life = 100, abilities = { 2 } } }
  end), PRIO)
  rejects(ally(function(c)
    c.pets = { { id = 201, kind = 30, hp = 100, speed = 100, reach = 3, abilities = { 2 } } }
  end), PRIO)
  rejects(ally(function() end), PRIO)
end)

---------------------------------------------------------------------------
-- Talents and tree nodes that own timed rows

-- Node 1: the ultimate buff (3) and a Field pulse gated on it; node 2:
-- another ultimate.
sets.ROWS_TREE = (function()
  local c = base({
    quietBase(1),
    with({ id = 10, act = D.ACT_BUFF, cd = 1, school = D.NATURE, buff = 5 }, { notOnTower = true }),
    with({ id = 11, act = D.ACT_FIELD, cd = 20, school = D.NATURE, needBuff = 5 }, { notOnTower = true }),
    with({ id = 12, act = D.ACT_BUFF, cd = 1, school = D.NATURE, buff = 2 }, { notOnTower = true }),
  })
  c.buffs[5] = { id = 5, duration = 100, ultimate = 1 }
  c.tree = {
    { id = 1, cost = 1, icon = 1, ultimate = 10, abilities = { 11 } },
    { id = 2, cost = 1, icon = 2, ultimate = 12 },
  }
  return c
end)()

test("talents: a tree node owns a gated pulse that fires only during its ultimate", function()
  local w = run("ROWS_TREE", 7, { nodes = 1, ult = 1 })
  eq(T.rowCount(w, 11), 1, "the node's row")
  park(w, GRUNT, 30, 0)
  for _ = 1, 30 do step(w) end
  check(Sim.queueInput(w, "ult"), "ultimate queued")
  local ticks = fireTicks(w, 400)
  eq(table.concat(ticks[11], ","), "30,50,70,90,110", "five pulses in the 100-tick buff")
  local back = assert(Sim.restore(Sim.snapshot(w)))
  eq(T.rowCount(back, 11), 1, "restored with its row")
  local other = run("ROWS_TREE", 7, { nodes = 2, ult = 2 })
  eq(T.rowCount(other, 11), 0, "a run without the node has no such row")
  check(Sim.restore(Sim.snapshot(other)) ~= nil, "and restores")
end)

test("talents: a talent picked once owns a timed row of any act but Place", function()
  local function talent(maxPicks, act)
    local a = strike(2, 10)
    if act == D.ACT_PLACE then a = { id = 2, act = D.ACT_PLACE, cd = 10, range = 30, school = D.NATURE, ward = 101 } end
    local c = base({ strike(1, 10), with(a, { notOnTower = true }) })
    c.wards = { { id = 101, kind = 20, hpBp = 1000, life = 100 } }
    c.cards = { { id = 9001, kind = D.CARD_TALENT, icon = 1, maxPicks = maxPicks, abilities = { 2 } } }
    return c
  end
  check(pcall(Sim.compile, talent(1)), "picked once: a strike")
  rejects(talent(2), "a talent's abilities are passive or timed")
  rejects(talent(1, D.ACT_PLACE), "a talent owns no placeable")
end)

---------------------------------------------------------------------------
-- An ultimate's cooldown override against a boss

-- The base attack (cooldown 40, the local tag); buffs 3 (an ultimate's)
-- and 4 (not) take it to 10.
sets.ROWS_CDTO = base({ strike(1, 40, { tags = D.TAG_SPELL + LOCAL }) })

test("ultimates: a boss sees an ultimate's cooldown override at the ability's own pace", function()
  local function gaps(e, b)
    local w = run("ROWS_CDTO")
    park(w, e, 30, 0)
    for _ = 1, 5 do step(w) end
    T.Sim.Buff.apply(w, buffIndex(w, b))
    local ticks = fireTicks(w, 205)[1]
    local out = {}
    for i = 2, #ticks do out[#out + 1] = ticks[i] - ticks[i - 1] end
    return table.concat(out, ","), ticks[1]
  end
  local g, first = gaps(BOSS, 3)
  eq(first, 5, "ready at once when the buff starts")
  eq(g, "40,40,40,40", "a boss: the ability's own cooldown")
  local tens = "10" .. string.rep(",10", 18)
  eq((gaps(GRUNT, 3)), tens, "any other enemy: the override")
  eq((gaps(BOSS, 4)), tens, "a buff that is no ultimate's: the override on a boss too")
end)

---------------------------------------------------------------------------
-- Replays, restores and allocation

-- The fixture's waves and enemies with every part of the pipeline: an
-- early, a late and a normal row, a gate on a buff that a crit grants, a
-- crowd area, a fallback, crits and a chance trigger.
sets.ROWS_MIX = (function()
  local c = T.deepCopy(ns.Content.fixture)
  local tags = D.TAG_SPELL
  c.tower.hp = 100000
  c.abilities = {
    { id = 1, act = D.ACT_STRIKE, cd = 9, range = 40, school = D.NATURE, tags = tags, power = 8000, sel = NEAR,
      orElse = 6 },
    { id = 2, act = D.ACT_STRIKE, cd = 13, range = 50, school = D.FIRE, tags = tags, power = 6000, sel = NEAR,
      prio = 2 },
    { id = 3, act = D.ACT_AREA, cd = 17, radius = 40, school = D.NATURE, power = 4000, minTargets = 2, prio = 13 },
    { id = 4, act = D.ACT_STRIKE, cd = 7, range = 60, school = D.FROST, tags = tags, power = 5000, sel = NEAR,
      needBuff = 1 },
    { id = 5, act = D.ACT_FIELD, cd = 40, school = D.NATURE, power = 1500, noBuff = 1, buffLeft = 10, prio = 10 },
    { id = 6, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 90, school = D.NATURE, tags = tags, power = 3000,
      sel = NEAR },
  }
  c.tower.abilities = { 1, 2, 3, 4, 5, 6 }
  c.buffs = { { id = 1, duration = 60 } }
  c.tower.mods = { { stat = D.M_CRIT, value = 1500 } }
  c.tower.triggers = { { on = D.ON_CRIT, effect = D.EFF_BUFF, a = 1, chance = 5000 } }
  return c
end)()

test("rows: replays agree and restores continue bit-identically", function()
  local LIMIT = 1000
  local function play(w, limit, each)
    while w.status == "running" and w.tick < limit do
      Sim.step(w)
      if each then each(w) end
    end
    return w
  end
  local a, b = play(run("ROWS_MIX", 5), LIMIT), play(run("ROWS_MIX", 5), LIMIT)
  eq(Sim.hash(a), Sim.hash(b), "same seed, same run")
  check(a.status ~= "faulted", "the run stands")
  local seen = T.firedIds(run("ROWS_MIX", 5), LIMIT)
  for id = 1, 6 do check(seen[id], "ability " .. id .. " fires") end
  local hashes, snaps = {}, {}
  play(run("ROWS_MIX", 6), LIMIT, function(w)
    hashes[w.tick] = Sim.hash(w)
    if w.tick % 97 == 11 then snaps[#snaps + 1] = Sim.snapshot(w) end
  end)
  check(#snaps >= 8, "snapshots: " .. #snaps)
  for _, s in ipairs(snaps) do
    local w = assert(Sim.restore(s))
    eq(Sim.snapshot(w), s, "re-snapshot")
    local stop = w.tick + 120
    play(w, stop, function(x) eq(Sim.hash(x), hashes[x.tick], "restored, tick " .. x.tick) end)
  end
end)

-- 124 rows: a kit of 60 (every prio, gates, fallbacks) and four slot
-- wards of 16 each that leave and drop again, so the pass lists rebuild.
sets.ROWS_FULL = (function()
  local list = {}
  local function add(a) list[#list + 1] = a end
  for i = 1, 60 do
    local a = strike(i, 5 + i % 7, { power = 200, prio = 1 + i % 15 })
    if i % 5 == 0 then a.needBuff = 1 end
    if i % 6 == 0 then a.minTargets, a.crowdRadius = 4, 25 end
    if i % 4 == 1 and i > 1 then a.noBuff, a.buffLeft = 1, 10 end
    add(a)
  end
  list[1].prio = nil
  list[2].orElse, list[3].orElse = 61, 61
  add(strike(61, 1, { passive = 1 }))
  for e = 1, 4 do
    for k = 1, 16 do
      local id = 100 + e * 20 + k
      local a = { id = id, act = D.ACT_AREA, cd = 3 + k % 5, radius = 15 + k, school = D.NATURE, power = 100,
        prio = 1 + (e * 16 + k) % 15, notOnTower = true }
      if k % 3 == 0 then a.minTargets = 2 end
      add(a)
    end
  end
  local c = base(list)
  c.wards = {}
  for e = 1, 4 do
    local ab = {}
    for k = 1, 16 do ab[k] = 100 + e * 20 + k end
    c.wards[e] = { id = 300 + e, kind = 20 + e, hpBp = 1000, elem = e, life = 40 + 10 * e, redrop = 5, abilities = ab }
  end
  c.tower.totems = { 301, 302, 303, 304 }
  c.buffs[1].duration = 30
  c.tower.triggers = { { on = D.ON_CAST, ability = 7, effect = D.EFF_BUFF, a = 1 } }
  return c
end)()

test("rows: step() allocates nothing with 124 rows in three passes", function()
  local w = run("ROWS_FULL", 3)
  for i = 1, 300 do World.spawnEnemy(w, (i % 3) + 1, (i * 53) % 256) end
  for _ = 1, 40 do Sim.step(w) end
  local rows = 0
  for r = 1, w.abl.n do if w.abl.state[r] ~= 0 then rows = rows + 1 end end
  check(rows >= 120, "rows in use: " .. rows)
  check(w.cache.earlyN > 0 and w.cache.lateN > 0, "both pass lists in use")
  local drops = 0
  local kb = T.allocatedKB(function()
    for _ = 1, 400 do
      local stale = w.cache.passStale
      Sim.step(w)
      if stale then drops = drops + 1 end
    end
  end)
  eq(w.status, "running", "the run stands")
  check(drops > 5, "the pass lists rebuilt: " .. drops)
  check(kb == 0, ("step allocated %.3f KB over 400 ticks"):format(kb))
end)

---------------------------------------------------------------------------
-- Pass lists across compaction

-- A slot ward that lives 20 ticks holds a prio-3 row; a summon at tick 29,
-- in the early (prio 1) or the late (prio 12) pass, adds a pet whose
-- normal row takes the ward row's freed index.
local function freedSet(prio)
  local c = base({
    quietBase(1),
    { id = 6, act = D.ACT_SUMMON, cd = 1000, delay = 30, school = D.NATURE, pet = 201, prio = prio },
    with(strike(21, 1000, { prio = 3, delay = 100000 }), { notOnTower = true }),
    with(strike(31, 10), { notOnTower = true }),
  })
  c.wards = { { id = 101, kind = 20, hpBp = 1000, elem = D.EARTH, life = 20, redrop = 1000, abilities = { 21 } } }
  c.tower.totems = { 101 }
  c.pets = { { id = 201, kind = 30, hp = 100000, speed = 1, reach = 3, abilities = { 31 } } }
  return c
end
sets.ROWS_FREED_EARLY = freedSet(1)
sets.ROWS_FREED_LATE = freedSet(12)

test("rows: a row freed at compaction leaves the pass lists, so the row taking its index ticks once", function()
  local cases = { { "ROWS_FREED_EARLY", "29,39,49,59,69,79" }, { "ROWS_FREED_LATE", "30,40,50,60,70" } }
  for _, case in ipairs(cases) do
    local set = case[1]
    local function play(w, hashes)
      local strikes = {}
      while w.tick < 80 do
        local t = w.tick
        for _, id in ipairs(step(w)) do
          if id == 31 then strikes[#strikes + 1] = t end
        end
        if hashes then eq(Sim.hash(w), hashes[w.tick], set .. ": restored, tick " .. w.tick) end
      end
      return table.concat(strikes, ",")
    end
    local w = run(set)
    park(w, GRUNT, 30, 0)
    local wardRow = T.ownedRow(w, 21, w.elem.slot[D.EARTH])
    local snap, hashes = nil, {}
    while w.tick < 29 do step(w) end
    snap = Sim.snapshot(w)
    local strikes = {}
    while w.tick < 80 do
      local t = w.tick
      for _, id in ipairs(step(w)) do
        if id == 31 then strikes[#strikes + 1] = t end
      end
      hashes[w.tick] = Sim.hash(w)
    end
    local petRow = 0
    for r = 1, w.abl.n do
      if w.abl.state[r] ~= 0 and w.spec.abilities[w.abl.spec[r]].id == 31 then petRow = r end
    end
    eq(petRow, wardRow, set .. ": the pet's row takes the freed index")
    eq(table.concat(strikes, ","), case[2], set .. ": the pet strikes on its cooldown")
    eq(play(assert(Sim.restore(snap)), hashes), case[2], set .. ": restored before the summon")
  end
end)

---------------------------------------------------------------------------
-- Elite gates, area counts, zaps

-- Adrenaline Rush (row 2) when three enemies or an elite or boss stand
-- within 20; row 3 with an elite gate alone.
sets.ROWS_ELITE = base({
  quietBase(1),
  { id = 2, act = D.ACT_BUFF, cd = 5, school = D.NATURE, buff = 2, minTargets = 3, crowdRadius = 20, crowdElite = 1 },
  strike(3, 5, { crowdElite = 1, crowdRadius = 20 }),
})

test("gates: an elite gate passes on an elite or a boss, or else on its count when it has one", function()
  local function fired(parks)
    local w = run("ROWS_ELITE")
    for _, p in ipairs(parks) do park(w, p[1], p[2], p[3]) end
    local ticks = fireTicks(w, 5)
    return count(ticks[2]) .. "," .. count(ticks[3])
  end
  eq(fired({ { BOSS, 10, 0 } }), "1,1", "a lone boss")
  eq(fired({ { ELITE, 10, 0 } }), "1,1", "a lone elite")
  eq(fired({ { GRUNT, 10, 0 }, { GRUNT, -10, 0 }, { GRUNT, 0, 10 } }), "1,0", "three grunts")
  eq(fired({ { GRUNT, 10, 0 }, { GRUNT, -10, 0 } }), "0,0", "two grunts")
  eq(fired({ { GRUNT, 10, 0 }, { GRUNT, -10, 0 }, { BOSS, 30, 0 } }), "0,0", "two grunts and a boss at 30")
end)

-- An Area of radius 30 that hits the 2 nearest and needs at most 3 enemies
-- in its area.
sets.ROWS_AREACAP = base({
  quietBase(1),
  { id = 2, act = D.ACT_AREA, cd = 5, radius = 30, cap = 2, school = D.NATURE, maxTargets = 3 },
})

test("gates: an Area counts every enemy in its area, not only those its cap hits", function()
  local spots = { { 10, 0 }, { -10, 0 }, { 0, 10 }, { 0, -10 } }
  local function fired(n)
    local w = run("ROWS_AREACAP")
    for i = 1, n do park(w, GRUNT, spots[i][1], spots[i][2]) end
    return count(fireTicks(w, 5)[2])
  end
  eq(fired(3), 1, "three in the area")
  eq(fired(4), 0, "four in the area: past the maximum")
end)

-- The base attack's hits zap row 3, gated on buff 2, while counter 1 (cap
-- 3, starting at 1) holds a charge.
sets.ROWS_ZAP = (function()
  local c = base({ strike(1, 10, { power = 100 }), strike(3, 1, { passive = 1, needBuff = 2, power = 100 }) })
  c.counters = { { id = 1, cap = 3, start = 1 } }
  c.tower.triggers = { { on = D.ON_HIT, ability = 1, effect = D.EFF_ZAP, a = 1, b = 3 } }
  return c
end)()

test("gates: a zap whose row's gate fails keeps its charge", function()
  local w = run("ROWS_ZAP")
  park(w, GRUNT, 30, 0)
  local last = w.ctr.last[1]
  local ticks = fireTicks(w, 35)
  eq(count(ticks[1]), 4, "the base attack hits")
  eq(count(ticks[3]), 0, "no zap outside the window")
  eq(w.ctr.value[1], 1, "the counter keeps its charge")
  eq(w.ctr.last[1], last, "and its last change")
  T.Sim.Buff.apply(w, buffIndex(w, 2))
  ticks = fireTicks(w, 65)
  eq(table.concat(ticks[3], ","), "40", "a zap in the window spends it")
  eq(w.ctr.value[1] .. "," .. w.ctr.last[1], "0,40", "spent on that tick")
end)

---------------------------------------------------------------------------
-- Timed fallbacks

-- Multi-Shot (an Area of radius 60 on the 3 nearest, needing 3 in it)
-- falls back to Aimed Shot, a timed row of its own; both on 120 ticks.
-- Variants: Multi-Shot's row first with Aimed Shot early (prio 6), Aimed
-- Shot's row first at the normal prio, Multi-Shot's first at the normal
-- prio, and Aimed Shot alone.
local function shots(order, aimedPrio, withMulti)
  local multi = { id = 3, act = D.ACT_AREA, cd = 120, radius = 60, cap = 3, school = D.NATURE, minTargets = 3,
    orElse = 4 }
  local aimed = strike(4, 120, { prio = aimedPrio })
  if not withMulti then return base({ quietBase(1), aimed }) end
  if order == "multi" then return base({ quietBase(1), multi, aimed }) end
  return base({ quietBase(1), aimed, multi })
end
sets.ROWS_SHOTS = shots("multi", 6, true)
sets.ROWS_SHOTS_AIMED_ROW = shots("aimed", nil, true)
sets.ROWS_SHOTS_MULTI_ROW = shots("multi", nil, true)
sets.ROWS_SHOTS_ALONE = shots("aimed", 6, false)

test("fallbacks: a timed fallback fires only in its row's place, and the pair keeps one tempo", function()
  for _, set in ipairs({ "ROWS_SHOTS", "ROWS_SHOTS_AIMED_ROW", "ROWS_SHOTS_MULTI_ROW" }) do
    local w = run(set)
    park(w, GRUNT, 10, 0)
    park(w, GRUNT, 40, 0)
    local ticks = fireTicks(w, 400)
    eq(table.concat(ticks[4], ","), "0,120,240,360", set .. ": Aimed Shot once a period with two")
    eq(count(ticks[3]), 0, set .. ": no Multi-Shot")
    park(w, GRUNT, 0, 50)
    ticks = fireTicks(w, 800)
    eq(table.concat(ticks[3], ","), "480,600,720", set .. ": Multi-Shot with three")
    eq(count(ticks[4]), 0, set .. ": no Aimed Shot")
  end
  local w = run("ROWS_SHOTS_ALONE")
  park(w, GRUNT, 10, 0)
  eq(table.concat(fireTicks(w, 400)[4], ","), "0,120,240,360", "Aimed Shot alone on its own row")
end)

-- Aimed Shot starts 50 ticks late.
sets.ROWS_SHOTS_LATE = (function()
  local c = shots("multi", 6, true)
  c.abilities[3].delay = 50
  return c
end)()

test("fallbacks: a timed fallback that is not ready holds its row, which then waits", function()
  local w = run("ROWS_SHOTS_LATE")
  park(w, GRUNT, 10, 0)
  park(w, GRUNT, 40, 0)
  local ticks = fireTicks(w, 30)
  eq(count(ticks[3]) + count(ticks[4]), 0, "nothing fires before Aimed Shot is ready")
  check(w.abl.acc[rowOf(w, 3)] <= 0, "Multi-Shot waits, ready")
  ticks = fireTicks(w, 200)
  eq(table.concat(ticks[4], ","), "49,169", "Aimed Shot once its own cooldown ran out, then on the pair's")
  eq(count(ticks[3]), 0, "no Multi-Shot")
end)

test("fallbacks: runs with a timed fallback replay and restore bit-identically", function()
  local function play(w, limit, each)
    while w.status == "running" and w.tick < limit do
      if w.tick == 200 then park(w, GRUNT, 0, 50) end
      Sim.step(w)
      if each then each(w) end
    end
    return w
  end
  local function start()
    local w = run("ROWS_SHOTS")
    park(w, GRUNT, 10, 0)
    park(w, GRUNT, 40, 0)
    return w
  end
  local hashes, snaps = {}, {}
  play(start(), 400, function(w)
    hashes[w.tick] = Sim.hash(w)
    if w.tick % 61 == 5 then snaps[#snaps + 1] = Sim.snapshot(w) end
  end)
  eq(Sim.hash(play(start(), 400)), hashes[400], "same run twice")
  check(#snaps >= 6, "snapshots: " .. #snaps)
  for _, s in ipairs(snaps) do
    local w = assert(Sim.restore(s))
    play(w, 400, function(x) eq(Sim.hash(x), hashes[x.tick], "restored, tick " .. x.tick) end)
  end
  local seen = T.firedIds(start(), 400, function(w) if w.tick == 200 then park(w, GRUNT, 0, 50) end end)
  check(seen[3] and seen[4], "both shots fire")
  -- Two enemies: Aimed Shot stands in every period.
  local w = start()
  for _ = 1, 10 do Sim.step(w) end
  local kb = T.allocatedKB(function()
    for _ = 1, 400 do Sim.step(w) end
  end)
  check(kb == 0, ("step allocated %.3f KB over 400 ticks"):format(kb))
end)

-- Two pets of one spec, whose Bite (gated on buff 1, never up) falls back
-- to their own Throw.
sets.ROWS_PETS = (function()
  local c = base({
    quietBase(1),
    { id = 6, act = D.ACT_SUMMON, cd = 100000, school = D.NATURE, pet = 201, count = 2 },
    with(strike(31, 10, { needBuff = 1, orElse = 32 }), { notOnTower = true }),
    with(strike(32, 1, { passive = 1 }), { notOnTower = true }),
  })
  c.pets = { { id = 201, kind = 30, hp = 100000, speed = 1, reach = 3, abilities = { 31, 32 } } }
  return c
end)()

test("fallbacks: each pet falls back to its own row", function()
  local w = run("ROWS_PETS")
  park(w, GRUNT, 30, 0)
  Sim.drainEvents(w, function() end)
  local by, owners = {}, {}
  while w.tick < 50 do
    Sim.step(w)
    Sim.drainEvents(w, function(kind, a, b, x, y, v)
      if kind == "shot" and v == 32 then
        if not by[a] then
          by[a] = 0
          owners[#owners + 1] = a
        end
        by[a] = by[a] + 1
      end
    end)
  end
  eq(#owners, 2, "throws from two pets")
  check(by[owners[1]] >= 4 and by[owners[1]] == by[owners[2]], "as often each: " .. by[owners[1]])
end)

---------------------------------------------------------------------------
-- Ultimate overrides with fallbacks, resets and other overrides

-- The base attack (cooldown 40, range 16, the local tag) falls back to a
-- throw (range 60); a boss stands at 30.
sets.ROWS_CDTO_FALLBACK = base({
  strike(1, 40, { tags = D.TAG_SPELL + LOCAL, range = 16, orElse = 2 }),
  strike(2, 1, { passive = 1 }),
})
-- The base attack resets itself on its first hit during buff 3.
sets.ROWS_CDTO_RESET = (function()
  local c = base({ strike(1, 40, { tags = D.TAG_SPELL + LOCAL, power = 100 }) })
  c.tower.triggers = { { on = D.ON_HIT, ability = 1, effect = D.EFF_RESET, a = 1, buff = 3, icd = 100000 } }
  return c
end)()
-- Buff 6 takes the local tag to 5 and is no ultimate's.
sets.ROWS_CDTO_TWO = (function()
  local c = base({ strike(1, 40, { tags = D.TAG_SPELL + LOCAL }) })
  c.buffs[#c.buffs + 1] = { id = 6, duration = 100000, cdTo = 5, cdTag = LOCAL }
  return c
end)()

test("ultimates: the boss rule covers a fallback, skips a reset row and follows the override in force", function()
  local function ticksAfter(set, id, buffs)
    local w = run(set)
    park(w, BOSS, 30, 0)
    for _ = 1, 5 do step(w) end
    for _, b in ipairs(buffs) do T.Sim.Buff.apply(w, buffIndex(w, b)) end
    return table.concat(fireTicks(w, 100)[id], ",")
  end
  eq(ticksAfter("ROWS_CDTO_FALLBACK", 2, { 3 }), "5,45,85", "a fallback at a boss: the row's own pace")
  eq(ticksAfter("ROWS_CDTO_RESET", 1, { 3 }), "5,6,46,86", "a firing that reset its row keeps the reset")
  eq(ticksAfter("ROWS_CDTO_TWO", 1, { 3, 6 }), "5,10,15,20,25,30,35,40,45,50,55,60,65,70,75,80,85,90,95",
    "a shorter override that is no ultimate's: no boss rule")
end)

---------------------------------------------------------------------------
-- Compile checks on every holder

test("rows: priority and fallback checks read every holder of a shared ability", function()
  local PRIO = "only the tower's and its slot wards' abilities take a priority"
  local OWNER = "a fallback belongs to the ability's own owner"
  -- Ability 2 (prio 3) on a placed ward and a slot ward, in both orders.
  local function wards(placedFirst)
    local c = base({ strike(1, 10), with(strike(2, 10, { prio = 3 }), { notOnTower = true }),
      { id = 5, act = D.ACT_PLACE, cd = 10, range = 30, school = D.NATURE, ward = 101 } })
    c.tower.abilities, c.tower.placeable = { 1 }, 5
    local placed = { id = 101, kind = 20, hpBp = 1000, life = 100, abilities = { 2 } }
    local slot = { id = 102, kind = 21, hpBp = 1000, elem = D.EARTH, abilities = { 2 } }
    c.wards = placedFirst and { placed, slot } or { slot, placed }
    c.tower.totems = { 102 }
    return c
  end
  rejects(wards(true), PRIO)
  rejects(wards(false), PRIO)
  -- Ability 2 (fallback 3) on wards A and B, the fallback on A only, in
  -- both orders; then on both.
  local function fallback(aFirst, both)
    local c = base({ strike(1, 10),
      with(strike(2, 10, { orElse = 3, range = 10 }), { notOnTower = true }),
      with(strike(3, 1, { passive = 1 }), { notOnTower = true }) })
    local a = { id = 101, kind = 20, hpBp = 1000, elem = D.EARTH, abilities = { 2, 3 } }
    local b = { id = 102, kind = 21, hpBp = 1000, elem = D.FIRE_ELEM, abilities = { 2 } }
    if both then b.abilities[2] = 3 end
    c.wards = aFirst and { a, b } or { b, a }
    c.tower.totems = { 101, 102 }
    return c
  end
  rejects(fallback(true), OWNER)
  rejects(fallback(false), OWNER)
  check(pcall(Sim.compile, fallback(true, true)), "both wards hold the fallback")
  -- The fallback on another ward than its row.
  local other = fallback(true, true)
  other.wards[1].abilities, other.wards[2].abilities = { 2 }, { 3 }
  rejects(other, OWNER)
end)

test("rows: a manual Area has no crowd count of its own", function()
  local c = base({ strike(1, 10), { id = 2, act = D.ACT_AREA, cd = 1, radius = 20, school = D.NATURE, minTargets = 2 } })
  c.tower.abilities, c.tower.ultimate = { 1 }, 2
  rejects(c, "a manual ability has no gate and no fallback")
end)
