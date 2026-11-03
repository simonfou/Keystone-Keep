-- Costs on counters: a row fires only when its counter can pay, spends
-- after its act, may spend more in steps up to costMax for more power or
-- more pets, and the cost modifiers shift what it costs. Built on small
-- content of its own, registered at load as Content.sets.COST_*.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local World = Sim.World
local test, eq, check = T.test, T.eq, T.check

local NEAR = { { filter = D.F_ANY, score = D.S_NEAREST } }
local LOCAL = D.TAG_LOCAL
local GRUNT = 1
-- Counter ids: combo points (cap 5) and rage (cap 100).
local COMBO, RAGE = 1, 2

-- A tower that never falls, enemies that deal no damage and a single wave
-- far away: tests park the enemies they need. No crits.
local function base(abilities)
  local c = {
    rules = { spawnRadius = 100, armorK = 100 },
    unit = 100,
    tower = { kind = 1, x = 0, y = 0, radius = 8, hp = 1000000, armor = 0, abilities = {},
      mods = { { stat = D.M_CRIT, value = -500 } } },
    abilities = {},
    buffs = { { id = 1, duration = 200 } },
    counters = { { id = COMBO, cap = 5 }, { id = RAGE, cap = 100 } },
    pets = { { id = 201, kind = 30, hp = 100, speed = 1, reach = 10 } },
    enemies = {
      { kind = 2, hp = 1000000, armor = 0, radius = 2, speed = 100, damage = 0, cooldown = 20, range = 0 },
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
  return strike(id, 1000, { delay = 100000 })
end

local sets = ns.Content.sets

local function run(class)
  return Sim.newRun({ seed = 7, keystone = 1, class = class })
end

local function park(w, e, x, y)
  local s = World.spawnEnemy(w, e, 0)
  w.ent.x[s], w.ent.y[s] = x * 256, y * 256
  w.ent.dist[s], w.ent.speed[s] = 0, 0
  w.grid.stale = true
  return s
end

-- Steps once; returns the ability ids fired (shot events) and the damage
-- of each keep-side hit, in order.
local function step(w)
  Sim.drainEvents(w, function() end)
  Sim.step(w)
  local fired, hits = {}, {}
  local tower = w.ent.id[w.towerSlot]
  Sim.drainEvents(w, function(kind, a, b, x, y, v)
    if kind == "shot" then fired[#fired + 1] = v end
    if kind == "hit" and b ~= tower then hits[#hits + 1] = math.floor(v / 2) end
  end)
  return fired, hits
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

local function has(list, v)
  for _, x in ipairs(list or {}) do
    if x == v then return true end
  end
  return false
end

local function rowOf(w, id) return T.ownedRow(w, id, w.towerSlot) end

local function rejects(content, msg)
  local ok, err = pcall(Sim.compile, content)
  check(not ok, msg .. ": accepted")
  eq(err, msg, "the rule that fires")
end

local function gain(id, counter, n)
  return { on = D.ON_CAST, ability = id, effect = D.EFF_COUNTER, a = counter, b = n }
end

---------------------------------------------------------------------------
-- Paying

-- A builder (1 point a cast, every 20 ticks) and a cost-5 finisher.
sets.COST_FINISHER = (function()
  local c = base({ strike(1, 20), strike(2, 10, { ctr = COMBO, cost = 5 }) })
  c.tower.triggers = { gain(1, COMBO, 1) }
  return c
end)()

test("costs: a finisher waits under its cost and fires on the first tick it can pay", function()
  local w = run("COST_FINISHER")
  park(w, GRUNT, 30, 0)
  local seen, acc = {}, {}
  local at = fireTicks(w, 200, function(x)
    seen[x.tick] = x.ctr.value[COMBO]
    acc[x.tick] = x.abl.acc[rowOf(x, 2)]
  end)
  eq(table.concat(at[1], ","), "0,20,40,60,80,100,120,140,160,180", "the builder every 20 ticks")
  eq(table.concat(at[2], ","), "80,180", "the finisher on the ticks the fifth point lands")
  eq(seen[80], 4, "four points before the fifth builder")
  eq(seen[81], 0, "the finisher spent all five")
  check(acc[81] > 0, "on cooldown after its firing")
  -- Between firings it waits ready: its accumulator never drops further.
  local w2 = run("COST_FINISHER")
  park(w2, GRUNT, 30, 0)
  for _ = 1, 50 do Sim.step(w2) end
  eq(w2.abl.acc[rowOf(w2, 2)], 0, "ready and waiting, nothing added")
end)

-- An Execute: cost 10, up to 30 in steps of 5, +10% of U per point above
-- 10; and a cost-4 row whose hit gains 3.
sets.COST_EXECUTE = base({
  quietBase(1),
  strike(2, 10, { ctr = RAGE, cost = 10, costMax = 30, costStep = 5, perPoint = 1000, power = 10000 }),
})

test("costs: an Execute spends up to costMax in whole steps and adds power per point above its cost", function()
  local w = run("COST_EXECUTE")
  park(w, GRUNT, 30, 0)
  w.ctr.value[RAGE] = 27
  local fired, hits = step(w)
  check(has(fired, 2), "fires at 27")
  -- 10 + 3 steps of 5 = 25 spent, 2 left; 15 above the cost: +150% of U.
  eq(w.ctr.value[RAGE], 2, "spent 25 of 27")
  eq(hits[1], 250, "100 + 15 x 10")
  w.abl.acc[rowOf(w, 2)] = 0
  w.ctr.value[RAGE] = 9
  fired = step(w)
  check(not has(fired, 2), "waits at 9")
  eq(w.ctr.value[RAGE], 9, "nothing spent")
  w.ctr.value[RAGE] = 50
  fired, hits = step(w)
  eq(w.ctr.value[RAGE], 20, "30 at most")
  eq(hits[1], 300, "100 + 20 x 10")
  w.abl.acc[rowOf(w, 2)] = 0
  w.ctr.value[RAGE] = 10
  fired, hits = step(w)
  eq(w.ctr.value[RAGE], 0, "the cost alone")
  eq(hits[1], 100, "no point above it")
end)

sets.COST_ORDER = (function()
  local c = base({ quietBase(1), strike(2, 10, { ctr = COMBO, cost = 4, power = 100 }) })
  c.tower.triggers = { { on = D.ON_HIT, ability = 2, effect = D.EFF_COUNTER, a = COMBO, b = 3 } }
  return c
end)()

test("costs: the gains a firing causes land after its spend", function()
  local w = run("COST_ORDER")
  park(w, GRUNT, 30, 0)
  w.ctr.value[COMBO] = 5
  local fired = step(w)
  check(has(fired, 2), "fires")
  -- 5 - 4 = 1, then +3: 4. Gained first, the cap would have eaten it: 1.
  eq(w.ctr.value[COMBO], 4, "spent, then gained")
end)

-- The base attack's hit fires passive row 2 (cost 3) as an extra attack,
-- and echoes row 3 (cost 2) 5 ticks later.
sets.COST_EXTRA = (function()
  local c = base({
    strike(1, 20, { power = 100 }),
    strike(2, 1, { passive = 1, ctr = COMBO, cost = 3 }),
    strike(3, 100000, { ctr = COMBO, cost = 2, delay = 100000 }),
  })
  c.tower.triggers = {
    { on = D.ON_HIT, ability = 1, effect = D.EFF_EXTRA, a = 2, b = 1, c = 10000 },
    { on = D.ON_HIT, ability = 1, effect = D.EFF_LATER, a = 3, b = 5, c = 10000 },
  }
  return c
end)()

test("costs: a trigger's firing of a row it cannot pay does nothing", function()
  local w = run("COST_EXTRA")
  park(w, GRUNT, 30, 0)
  w.ctr.value[COMBO] = 2
  local fired = step(w)
  check(has(fired, 1) and not has(fired, 2), "the extra attack cannot pay 3")
  eq(w.ctr.value[COMBO], 2, "nothing spent")
  for _ = 1, 4 do step(w) end
  fired = step(w)
  check(has(fired, 3), "the later firing pays 2")
  eq(w.ctr.value[COMBO], 0, "and spends them")
  for _ = 1, 14 do step(w) end
  w.ctr.value[COMBO] = 5
  fired = step(w)
  check(has(fired, 1) and has(fired, 2), "the extra attack pays 3 of 5")
  eq(w.ctr.value[COMBO], 2, "spent 3")
  for _ = 1, 4 do step(w) end
  w.ctr.value[COMBO] = 1
  fired = step(w)
  check(not has(fired, 3), "the later firing cannot pay 2 of 1")
  eq(w.ctr.value[COMBO], 1, "nothing spent")
end)

---------------------------------------------------------------------------
-- What changes the cost

-- Finishers 2 (local tag) and 3 (spell only) cost 5; row 4 costs 1 to 3.
local function costMods(value)
  local c = base({
    quietBase(1),
    strike(2, 10, { ctr = COMBO, cost = 5, tags = D.TAG_SPELL + LOCAL }),
    strike(3, 10, { ctr = COMBO, cost = 5 }),
    strike(4, 10, { ctr = RAGE, cost = 1, costMax = 3 }),
  })
  c.tower.mods[2] = { stat = D.M_COST, tag = LOCAL, value = value }
  return c
end
sets.COST_MOD = costMods(-1)
sets.COST_MOD_UP = costMods(10)
sets.COST_MOD_FREE = costMods(-10)
sets.COST_MOD_FREE.abilities[4].tags = D.TAG_SPELL + LOCAL

test("costs: a cost modifier shifts the cost and its range, never below 0", function()
  local w = run("COST_MOD")
  park(w, GRUNT, 30, 0)
  w.ctr.value[COMBO] = 4
  local fired = step(w)
  check(has(fired, 2) and not has(fired, 3), "the local finisher fires at 4, the other waits")
  eq(w.ctr.value[COMBO], 0, "it spent 4")
  w.abl.acc[rowOf(w, 2)] = 0
  w.ctr.value[COMBO] = 5
  fired = step(w)
  -- Row 2 comes first and spends 4 of 5 (its range moved down with its
  -- cost); row 3 then finds 1.
  check(has(fired, 2) and not has(fired, 3), "at 5, the local finisher still takes its 4")
  eq(w.ctr.value[COMBO], 1, "one left")
  w = run("COST_MOD_UP")
  park(w, GRUNT, 30, 0)
  w.ctr.value[COMBO] = 5
  fired = step(w)
  check(not has(fired, 2) and has(fired, 3), "a cost of 15 on a cap of 5 never pays")
  w = run("COST_MOD_FREE")
  park(w, GRUNT, 30, 0)
  w.ctr.value[RAGE] = 50
  fired = step(w)
  check(has(fired, 2) and has(fired, 4), "both free at -10")
  eq(w.ctr.value[COMBO], 0, "the finisher spends nothing")
  eq(w.ctr.value[RAGE], 50, "nor does row 4: 1 to 3, less 10, is 0 to 0")
end)

-- Spending all: a finisher of 5 on a cap-5 counter, and an Execute of 15
-- (10% of U) with +3% of U per point above it, each under a cost
-- modifier m on its local tag; and a shard spender of 10 in whole steps
-- of 10.
local function spendAll(m)
  local c = base({
    quietBase(1),
    strike(2, 10, { ctr = COMBO, cost = 5, spendAll = 1, tags = D.TAG_SPELL + LOCAL }),
    strike(3, 10, { ctr = RAGE, cost = 15, spendAll = 1, perPoint = 300, power = 1000, tags = D.TAG_SPELL + LOCAL }),
  })
  if m ~= 0 then c.tower.mods[2] = { stat = D.M_COST, tag = LOCAL, value = m } end
  return c
end
sets.COST_ALL = spendAll(0)
sets.COST_ALL_LESS = spendAll(-5)
sets.COST_ALL_MORE = spendAll(10)
sets.COST_ALL_STEP = base({ quietBase(1), strike(2, 10, { ctr = RAGE, cost = 10, costStep = 10, spendAll = 1 }) })

test("costs: spendAll spends everything the counter holds, under any cost modifier", function()
  -- With v the value and c the shifted cost: spends v; perPoint counts v - c.
  for _, case in ipairs({
    { "COST_ALL", 5, 100, 0, 0, 10 + 85 * 3, "unmodified" },
    { "COST_ALL_LESS", 5, 100, 0, 0, 10 + 90 * 3, "a reduction: the finisher costs 0, Execute 10" },
    { "COST_ALL_MORE", 5, 100, 5, 0, 10 + 75 * 3, "an increase: the finisher costs 15, Execute 25" },
  }) do
    local w = run(case[1])
    park(w, GRUNT, 30, 0)
    w.ctr.value[COMBO], w.ctr.value[RAGE] = case[2], case[3]
    local fired, hits = step(w)
    check(has(fired, 3), case[7] .. ": Execute fires")
    eq(w.ctr.value[COMBO], case[4], case[7] .. ": combo points left")
    eq(w.ctr.value[RAGE], case[5], case[7] .. ": rage left")
    eq(hits[#hits], case[6], case[7] .. ": Execute's hit")
  end
  -- Under the reduction the finisher fires at 4 and spends 4.
  local w = run("COST_ALL_LESS")
  park(w, GRUNT, 30, 0)
  w.ctr.value[COMBO], w.ctr.value[RAGE] = 4, 20
  local fired, hits = step(w)
  check(has(fired, 2) and has(fired, 3), "both fire")
  eq(w.ctr.value[COMBO], 0, "the finisher spent 4 of 4")
  eq(w.ctr.value[RAGE], 0, "Execute spent 20")
  eq(hits[#hits], 10 + 10 * 3, "10 above its cost of 10")
  -- In whole steps: 37 spends 30.
  w = run("COST_ALL_STEP")
  park(w, GRUNT, 30, 0)
  w.ctr.value[RAGE] = 37
  step(w)
  eq(w.ctr.value[RAGE], 7, "three whole steps of 10")
end)

-- A builder that fires only while the combo points are under 3.
sets.COST_BELOW = (function()
  local c = base({ quietBase(1), strike(2, 10, { ctr = COMBO, below = 3 }) })
  c.tower.triggers = { gain(2, COMBO, 1) }
  return c
end)()

test("costs: below fires only while the counter is under its bound", function()
  local w = run("COST_BELOW")
  park(w, GRUNT, 30, 0)
  local at = fireTicks(w, 100)
  eq(table.concat(at[2], ","), "0,10,20", "three builders, then it waits")
  eq(w.ctr.value[COMBO], 3, "at its bound")
  w.ctr.value[COMBO] = 2
  local fired = step(w)
  check(has(fired, 2), "under it again")
end)

-- Hand of Gul'dan: one pet per 10 points, 10 to 30 in steps of 10.
sets.COST_UNITS = base({
  quietBase(1),
  { id = 2, act = D.ACT_SUMMON, cd = 10, school = D.SHADOW, pet = 201, count = 1, petCap = 3,
    ctr = RAGE, cost = 10, costMax = 30, costStep = 10, perUnit = 1 },
})

sets.COST_UNITS_MORE = T.deepCopy(sets.COST_UNITS)
sets.COST_UNITS_MORE.tower.mods[2] = { stat = D.M_COST, value = 30 }

test("costs: a summon per unit makes one pet per whole cost spent, up to its cap", function()
  local w = run("COST_UNITS")
  park(w, GRUNT, 30, 0)
  local function pets()
    local n = 0
    for i = 1, w.ent.orderN do
      local s = w.ent.order[i]
      if w.ent.alive[s] and w.ent.role[s] == D.ROLE_PET then n = n + 1 end
    end
    return n
  end
  w.ctr.value[RAGE] = 25
  step(w)
  eq(pets(), 2, "20 spent: two pets")
  eq(w.ctr.value[RAGE], 5, "five left")
  w.abl.acc[rowOf(w, 2)] = 0
  step(w)
  eq(pets(), 2, "5 cannot pay")
  w.ctr.value[RAGE] = 100
  step(w)
  eq(pets(), 3, "30 spent: three pets, the oldest gone past the cap")
  eq(w.ctr.value[RAGE], 70, "thirty spent")
  -- A cost increase widens the range past the compile bound: 40 to 60
  -- spends 60, six units of the base cost, still at most petCap.
  w = run("COST_UNITS_MORE")
  park(w, GRUNT, 30, 0)
  w.ctr.value[RAGE] = 100
  local fired = step(w)
  check(has(fired, 2), "the summon fires")
  eq(w.ctr.value[RAGE], 40, "sixty spent")
  eq(pets(), 3, "six units, three pets")
end)

-- Execute against a boss while an ultimate buff (+50% damage) is up: the
-- boss gets BOSS_ULT_SHARE of the boost on the hit with its points.
sets.COST_BOSS = (function()
  local c = base({ quietBase(1), strike(2, 10, { ctr = RAGE, cost = 0, costMax = 100, perPoint = 300, power = 1000 }) })
  c.buffs = { { id = 1, duration = 2000, ultimate = 1, mods = { { stat = D.M_DAMAGE, value = 5000 } } } }
  c.enemies[2] = { kind = 3, hp = 100000000, armor = 0, radius = 2, speed = 100, damage = 0, cooldown = 20, range = 0,
    flags = D.FLAG_BOSS }
  return c
end)()

test("costs: perPoint power counts in a boss's share of an ultimate buff", function()
  local w = run("COST_BOSS")
  park(w, 2, 30, 0)
  Sim.Buff.apply(w, 1)
  w.ctr.value[RAGE] = 100
  local fired, hits = step(w)
  check(has(fired, 2), "fires")
  -- Plain 10 + 100 x 3 = 310, boosted 465: 310 x 0.75 + 465 x 0.25.
  eq(hits[1], 232 + 116, "plain and boosted both carry the points")
end)

---------------------------------------------------------------------------
-- Fallbacks

-- Row 2 (cost 5) falls back to passive Throw (3); row 4 (cost 5) to timed
-- row 5 (cost 3).
sets.COST_FALLBACK = base({
  quietBase(1),
  strike(2, 20, { ctr = COMBO, cost = 5, orElse = 3 }),
  strike(3, 1, { passive = 1 }),
  strike(4, 20, { ctr = RAGE, cost = 5, orElse = 5 }),
  strike(5, 40, { ctr = RAGE, cost = 3 }),
})

test("costs: a row that cannot pay falls back; a timed fallback that cannot pay is not ready", function()
  local w = run("COST_FALLBACK")
  park(w, GRUNT, 30, 0)
  w.ctr.value[RAGE] = 2
  local fired = step(w)
  check(has(fired, 3) and not has(fired, 2), "Throw in the unpaid finisher's place")
  check(w.abl.acc[rowOf(w, 2)] > 0, "the finisher took its cooldown")
  check(not has(fired, 4) and not has(fired, 5), "neither rage row can pay")
  eq(w.abl.acc[rowOf(w, 4)], 0, "row 4 waits ready")
  eq(w.abl.acc[rowOf(w, 5)], 0, "its fallback too, nothing added")
  w.ctr.value[RAGE] = 3
  fired = step(w)
  check(has(fired, 5) and not has(fired, 4), "3 pays the fallback in row 4's place")
  eq(w.ctr.value[RAGE], 0, "it spent 3")
  check(w.abl.acc[rowOf(w, 4)] > 0 and w.abl.acc[rowOf(w, 5)] > 0, "both took their cooldowns")
end)

---------------------------------------------------------------------------
-- Compile checks

test("costs: compile checks", function()
  local function one(more, extra)
    local c = base({ strike(1, 10), with(strike(2, 10), more) })
    if extra then extra(c) end
    return c
  end
  rejects(one({ cost = 3 }), "a cost needs a counter")
  rejects(one({ perPoint = 100, costMax = 3 }), "a cost needs a counter")
  rejects(one({ ctr = COMBO }), "an ability's counter needs a cost or a bound")
  rejects(one({ ctr = COMBO, cost = 6 }), "a cost is above its counter's cap")
  rejects(one({ ctr = COMBO, cost = 3, costMax = 6 }), "a cost is above its counter's cap")
  rejects(one({ ctr = COMBO, cost = 3, costMax = 2 }), "content field costMax out of range")
  rejects(one({ ctr = COMBO, cost = 3, below = 3 }), "a cost leaves its bound no room")
  rejects(one({ ctr = COMBO, below = 6 }), "a cost is above its counter's cap")
  rejects(one({ ctr = COMBO, cost = 3, perPoint = 100 }), "power per point needs a cost range")
  rejects(one({ ctr = RAGE, cost = 0, costMax = 100, perPoint = 100000, power = 1 }), "power per point too large")
  check(pcall(Sim.compile, one({ ctr = RAGE, cost = 0, costMax = 100, perPoint = 100000 })), "at the most")
  rejects(one({ ctr = COMBO, cost = 1, perUnit = 1 }), "a count per unit needs a summon and a cost")
  rejects(one({ ctr = 9 }), "content names an unknown counter")
  local function summon(more)
    local a = { id = 2, act = D.ACT_SUMMON, cd = 10, school = D.SHADOW, pet = 201, count = 2, petCap = 5,
      ctr = RAGE, cost = 10, costMax = 30, perUnit = 1 }
    for k, v in pairs(more) do a[k] = v end
    return base({ strike(1, 10), a })
  end
  rejects(summon({}), "a summon outnumbers its cap")
  check(pcall(Sim.compile, summon({ costMax = 20 })), "two units of two within five")
  rejects(summon({ cost = 0 }), "a count per unit needs a summon and a cost")
  rejects(one({ ctr = COMBO, cost = 1 }, function(c) c.tower.ultimate = 2 c.tower.abilities = { 1 } end),
    "a manual ability has no cost")
  check(pcall(Sim.compile, one({ ctr = COMBO, cost = 0, costMax = 5, perPoint = 100 })), "spends up to 5 from 0")
  check(pcall(Sim.compile, one({ ctr = COMBO, below = 5 })), "a bound alone")
  check(pcall(Sim.compile, one({ ctr = COMBO, spendAll = 1 })), "spend all from 0")
  check(pcall(Sim.compile, one({ ctr = COMBO, cost = 5, spendAll = 1, perPoint = 100 })), "spend all at the cap")
  rejects(one({ spendAll = 1 }), "a cost needs a counter")
  rejects(one({ ctr = COMBO, cost = 3, costMax = 4, spendAll = 1 }), "a cost that spends all takes no costMax")
  rejects(one({ ctr = COMBO, cost = 6, spendAll = 1 }), "a cost is above its counter's cap")
  -- With spendAll a reduction can count every point of the cap.
  rejects(one({ ctr = RAGE, cost = 50, spendAll = 1, perPoint = 100000, power = 1 }), "power per point too large")
  check(pcall(Sim.compile, one({ ctr = RAGE, cost = 50, spendAll = 1, perPoint = 100000 })), "a cap's worth at most")
  local all = summon({ spendAll = 1 })
  all.abilities[2].costMax = nil
  rejects(all, "a summon outnumbers its cap")
  -- perPoint scales a hit, so only an ability that hits takes it.
  rejects(summon({ perUnit = 0, perPoint = 100 }), "power per point needs an ability that hits")
  rejects(base({ strike(1, 10), { id = 2, act = D.ACT_BUFF, cd = 10, school = D.ARCANE, buff = 1, ctr = COMBO,
    cost = 1, costMax = 5, perPoint = 100 } }), "power per point needs an ability that hits")
end)
