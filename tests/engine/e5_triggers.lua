-- Trigger events and effects: the death event and what works from where
-- an enemy fell, cooldown cuts and resets, heals, cleaves, statuses and
-- later firings at a target, chance modifiers, the event amount and the
-- reflect that reads it, and the queue's dropped-entry count. Built on
-- small content of its own, registered at load as Content.sets.TRG_*.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local World, Trigger, Effect = Sim.World, Sim.Trigger, Sim.Effect
local test, eq, check = T.test, T.eq, T.check

local NEAR = { { filter = D.F_ANY, score = D.S_NEAREST } }
local LOCAL = D.TAG_LOCAL
local GRUNT = 1
local BP = D.BP

-- A tower that never falls, enemies that deal no damage and a single wave
-- far away: tests park the enemies they need. No crits.
local function base(abilities, more)
  local c = {
    rules = { spawnRadius = 100, armorK = 100 },
    unit = 100,
    tower = { kind = 1, x = 0, y = 0, radius = 8, hp = 1000000, armor = 0, abilities = {},
      mods = { { stat = D.M_CRIT, value = -500 } } },
    abilities = {},
    statuses = {
      { id = 1, duration = 200, period = 10, power = 1000, school = D.FIRE },
      { id = 2, duration = 200, mark = 1 },
    },
    buffs = { { id = 1, duration = 50 } },
    counters = { { id = 1, cap = 1000, store = 1 }, { id = 2, cap = 10 } },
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
  for k, v in pairs(more or {}) do c.tower[k] = v end
  return c
end

-- A strike of id: range 60, nearest target, power 100% unless given;
-- extra fields from more.
local function strike(id, cd, more)
  local a = { id = id, act = D.ACT_STRIKE, cd = cd, range = 60, school = D.NATURE, tags = D.TAG_SPELL,
    power = 10000, sel = NEAR }
  for k, v in pairs(more or {}) do a[k] = v end
  return a
end

-- A row that fires only when a test readies it.
local function button(id, more)
  local a = strike(id, 1000, { delay = 100000, power = 0 })
  for k, v in pairs(more or {}) do a[k] = v end
  return a
end

local sets = ns.Content.sets

local function run(class, seed)
  return Sim.newRun({ seed = seed or 7, keystone = 1, class = class })
end

local function park(w, e, x, y, hp)
  local s = World.spawnEnemy(w, e, 0)
  w.ent.x[s], w.ent.y[s] = x * 256, y * 256
  w.ent.dist[s], w.ent.speed[s] = 0, 0
  if hp then w.ent.hp[s] = hp end
  w.grid.stale = true
  return s
end

-- An enemy parked short of its attack: it never hits the tower.
local function idle(w, s)
  w.ent.dist[s] = 90 * 256
  return s
end

-- Steps once; returns the ability ids fired (shot events, and area events
-- for an area), the keep-side hits as { target id, damage }, the heal
-- events as { healer id, target id, amount } and the status events as
-- { target id, status id }.
local function step(w)
  Sim.drainEvents(w, function() end)
  Sim.step(w)
  local fired, hits, heals, statuses = {}, {}, {}, {}
  local tower = w.ent.id[w.towerSlot]
  Sim.drainEvents(w, function(kind, a, b, x, y, v)
    if kind == "shot" then fired[#fired + 1] = v end
    if kind == "area" then fired[#fired + 1] = b end
    if kind == "hit" and b ~= tower then hits[#hits + 1] = { b, math.floor(v / 2) } end
    if kind == "heal" then heals[#heals + 1] = { a, b, v } end
    if kind == "status" then statuses[#statuses + 1] = { a, b } end
  end)
  return fired, hits, heals, statuses
end

local function rowOf(w, id) return T.ownedRow(w, id, w.towerSlot) end

-- Fires the button row of ability id on the next step.
local function press(w, id)
  w.abl.acc[rowOf(w, id)] = 0
  return step(w)
end

local function damageTo(hits, s, w)
  local id, total = w.ent.id[s], 0
  for _, h in ipairs(hits) do
    if h[1] == id then total = total + h[2] end
  end
  return total
end

local function rejects(content, msg)
  local ok, err = pcall(Sim.compile, content)
  check(not ok, msg .. ": accepted")
  eq(err, msg, "the rule that fires")
end

---------------------------------------------------------------------------
-- Deaths

-- Counter 1 counts deaths; counter 2 gains on a kill and empties on a
-- death, so it ends at 0 only when the kill's triggers run first.
sets.TRG_DEATH = (function()
  local c = base({ button(1, { power = 10000 }) })
  c.tower.triggers = {
    { on = D.ON_DEATH, effect = D.EFF_COUNTER, a = 1, b = 1 },
    { on = D.ON_KILL, effect = D.EFF_COUNTER, a = 2, b = 1 },
    { on = D.ON_DEATH, effect = D.EFF_SPEND, a = 2, b = 0 },
  }
  return c
end)()

test("death: a hit's kill and a status tick's both queue the death triggers, after their own", function()
  local w = run("TRG_DEATH")
  eq(w.spec.anyDeath, 1, "the content listens to deaths")
  eq(Sim.compile(ns.Content.fixture).anyDeath, 0, "the fixture does not")
  park(w, GRUNT, 30, 0, 50)
  press(w, 1)
  eq(w.ctr.value[1], 1, "the hit's kill is a death")
  eq(w.ctr.value[2], 0, "the kill's gain ran before the death's spend")
  local s = park(w, GRUNT, 30, 0, 15)
  Effect.applyStatus(w, s, 1, 10, 100)
  for _ = 1, 25 do step(w) end
  check(not w.ent.alive[s], "the tick killed")
  eq(w.ctr.value[1], 2, "a status tick's kill is a death")
  eq(w.cache.trq.dropped, 0, "nothing dropped")
end)

-- A Field kills three enemies at once: one with status 1, one with the
-- marked status 2, one with neither.
sets.TRG_DEATH_FILTERS = (function()
  local c = base({ button(1), { id = 2, act = D.ACT_FIELD, cd = 1000, delay = 100000, school = D.FIRE, power = 10000 } })
  c.tower.triggers = {
    { on = D.ON_DEATH, status = 1, effect = D.EFF_COUNTER, a = 1, b = 1 },
    { on = D.ON_DEATH, mark = 1, effect = D.EFF_COUNTER, a = 2, b = 1 },
  }
  return c
end)()

test("death: a status filter and a mark filter read the enemy as it died", function()
  local w = run("TRG_DEATH_FILTERS")
  local a, b, c = park(w, GRUNT, 30, 0, 50), park(w, GRUNT, 0, 30, 50), park(w, GRUNT, -30, 0, 50)
  Effect.applyStatus(w, a, 1, 1, 100)
  Effect.applyStatus(w, b, 2, 0, 100)
  press(w, 2)
  check(not (w.ent.alive[a] or w.ent.alive[b] or w.ent.alive[c]), "all three died")
  eq(w.ctr.value[1], 1, "one carried status 1")
  eq(w.ctr.value[2], 1, "one carried the mark")
end)

-- Spread: status 1 from the dead enemy to the 2 nearest within 20 that
-- lack it.
sets.TRG_SPREAD = (function()
  local c = base({ button(1, { power = 10000 }) })
  c.tower.triggers = { { on = D.ON_DEATH, effect = D.EFF_SPREAD, a = 1, b = 2, c = 20 } }
  return c
end)()

test("death: a spread copies the dead enemy's entry to the nearest live enemies that lack it", function()
  local w = run("TRG_SPREAD")
  local dead = park(w, GRUNT, 30, 0, 50)
  local has = park(w, GRUNT, 33, 0)
  local n2, n3, n4 = park(w, GRUNT, 36, 0), park(w, GRUNT, 39, 0), park(w, GRUNT, 42, 0)
  local far = park(w, GRUNT, 30, 25)
  Effect.applyStatus(w, dead, 1, 777, 200)
  Effect.applyStatus(w, has, 1, 5, 40)
  for _ = 1, 3 do step(w) end
  press(w, 1)
  check(not w.ent.alive[dead], "the carrier died")
  local function entry(s)
    local SLOTS = World.STATUS_SLOTS
    for k = (s - 1) * SLOTS + 1, s * SLOTS do
      if w.st.spec[k] == 1 then return w.st.value[k], w.st.endAt[k] end
    end
  end
  local v, e = entry(n2)
  eq(v, 777, "the nearest that lacks it gets the value")
  eq(e, 200, "and the time left")
  v, e = entry(n3)
  eq(v, 777, "the second nearest too")
  eq(e, 200, "with the same end")
  check(entry(n4) == nil, "two at most")
  check(entry(far) == nil, "none beyond the radius")
  v, e = entry(has)
  eq(v, 5, "one that had it keeps its own")
  eq(e, 40, "and its own end")
end)

-- An area centred on its target, fired by a death at the enemy that died.
sets.TRG_CORPSE = (function()
  local c = base({ button(1, { power = 10000 }),
    { id = 2, act = D.ACT_AREA, passive = 1, origin = D.ORIGIN_TARGET, radius = 10, school = D.FIRE, power = 5000,
      cd = 1 } })
  c.tower.triggers = { { on = D.ON_DEATH, effect = D.EFF_EXTRA, a = 2, b = 1, c = 10000 } }
  return c
end)()

test("death: an Extra fires an area centred on the enemy where it fell", function()
  local w = run("TRG_CORPSE")
  local dead = park(w, GRUNT, 30, 0, 50)
  local near, far = park(w, GRUNT, 37, 0), park(w, GRUNT, 45, 0)
  local fired, hits = press(w, 1)
  check(not w.ent.alive[dead], "died")
  eq(fired[2], 2, "the area fired")
  eq(damageTo(hits, near, w), 50, "an enemy beside it is hit")
  eq(damageTo(hits, far, w), 0, "one beyond the radius is not")
end)

-- A Field over many enemies: one death trigger each, or three hit
-- triggers each.
sets.TRG_FIELD_KILL = (function()
  local c = base({ button(1), { id = 2, act = D.ACT_FIELD, cd = 1000, delay = 100000, school = D.FIRE, power = 10000 } })
  c.tower.triggers = { { on = D.ON_DEATH, effect = D.EFF_COUNTER, a = 1, b = 1 } }
  return c
end)()

sets.TRG_FLOOD = (function()
  local c = T.deepCopy(sets.TRG_FIELD_KILL)
  c.counters[1].cap = 100000
  c.tower.triggers = {
    { on = D.ON_HIT, effect = D.EFF_COUNTER, a = 1, b = 1 },
    { on = D.ON_HIT, effect = D.EFF_COUNTER, a = 1, b = 1 },
    { on = D.ON_HIT, effect = D.EFF_COUNTER, a = 1, b = 1 },
  }
  return c
end)()

test("death: a field kill of 500 with one death trigger stays under the queue cap", function()
  local w = run("TRG_FIELD_KILL")
  for i = 1, 500 do
    local s = World.spawnEnemy(w, GRUNT, (i * 53) % 256)
    w.ent.hp[s] = 1
  end
  press(w, 2)
  eq(w.enemyCount, 0, "all 500 died")
  eq(w.ctr.value[1], 500, "every death ran")
  eq(w.cache.trq.dropped, 0, "nothing dropped")
end)

test("triggers: a full queue drops entries and counts them", function()
  local w = run("TRG_FLOOD")
  for i = 1, 1000 do World.spawnEnemy(w, GRUNT, (i * 53) % 256) end
  press(w, 2)
  eq(w.ctr.value[1], World.TRQ_MAX, "the queue's entries ran")
  eq(w.cache.trq.dropped, 3000 - World.TRQ_MAX, "the rest were dropped and counted")
  eq(w.cache.trq.n, 0, "the queue is empty")
end)

---------------------------------------------------------------------------
-- Event amounts and reflect

sets.TRG_AMOUNT = (function()
  local c = base({ strike(1, 1000, { delay = 100000, power = 20000 }) })
  c.enemies[1].armor = 100
  c.tower.triggers = {
    { on = D.ON_HIT, effect = D.EFF_COUNTER, a = 2, b = 1 },
    { on = D.ON_KILL, effect = D.EFF_COUNTER, a = 2, b = 1 },
    { on = D.ON_DEATH, effect = D.EFF_COUNTER, a = 2, b = 1 },
    { on = D.ON_CAST, effect = D.EFF_COUNTER, a = 2, b = 1 },
  }
  return c
end)()

test("amounts: hit and kill entries carry the damage before Armor, after the hit's own order", function()
  local w = run("TRG_AMOUNT")
  local s = park(w, GRUNT, 30, 0, 50)
  local r = rowOf(w, 1)
  local ctx = Effect.prepare(w, r, BP)
  Effect.strike(w, ctx, s)
  local q = w.cache.trq
  eq(q.n, 3, "hit, kill and death queued")
  local want = { { 1, 200 }, { 2, 200 }, { 3, 0 } }
  for i, x in ipairs(want) do
    local k = q.head + i - 1
    eq(q.trig[k], x[1], "entry " .. i .. "'s trigger")
    eq(q.amount[k], x[2], "entry " .. i .. "'s amount")
  end
  Trigger.drain(w)
  eq(q.n, 0, "drained")
  for k = 1, 3 do eq(q.amount[k], 0, "cleared") end
end)

-- An enemy that hits for 100 beside the tower; the reflect sends half back
-- through the enemy's Armor of 50.
sets.TRG_REFLECT = (function()
  local c = base({ button(1) })
  c.enemies[1].damage = 100
  c.enemies[1].armor = 50
  c.tower.triggers = {
    { on = D.ON_HIT_TAKEN, effect = D.EFF_REFLECT, b = 5000 },
    { on = D.ON_HIT, effect = D.EFF_COUNTER, a = 2, b = 1 },
    { on = D.ON_DEATH, effect = D.EFF_COUNTER, a = 1, b = 1 },
  }
  return c
end)()

test("reflect: a hit taken sends a share of the enemy's damage back through its Armor, with no hit triggers", function()
  local w = run("TRG_REFLECT")
  local s = park(w, GRUNT, 10, 0)
  local t = w.towerSlot
  local _, hits = step(w)
  eq(w.ent.maxHp[t] - w.ent.hp[t], 100, "the tower took the hit")
  eq(damageTo(hits, s, w), Effect.reduce(50, 50, 100), "half back, through Armor")
  eq(w.ctr.value[2], 0, "no hit trigger hears a reflect")
  w.ent.hp[s] = 10
  for _ = 1, 20 do step(w) end
  check(not w.ent.alive[s], "a reflect kills")
  eq(w.ctr.value[1], 1, "and its kill is a death")
end)

---------------------------------------------------------------------------
-- Cooldown cuts and resets

-- Button 1 cuts 30 ticks from every timed row tagged LOCAL; row 4 is
-- passive, row 5 untagged.
sets.TRG_CUT = (function()
  local tagged = D.TAG_SPELL + LOCAL
  local c = base({
    button(1),
    strike(2, 100, { tags = tagged, delay = 50 }),
    strike(3, 100, { tags = tagged, delay = 20 }),
    strike(4, 100, { tags = tagged, passive = 1 }),
    strike(5, 100, { delay = 50 }),
  })
  c.tower.triggers = { { on = D.ON_CAST, ability = 1, effect = D.EFF_CUT, b = 30, c = LOCAL } }
  return c
end)()

test("cut: every timed row with the tag loses the ticks, never below ready", function()
  local w = run("TRG_CUT")
  park(w, GRUNT, 30, 0)
  local r2, r3, r4, r5 = rowOf(w, 2), rowOf(w, 3), rowOf(w, 4), rowOf(w, 5)
  w.abl.acc[r4] = 40 * BP
  local fired = press(w, 1)
  -- Cut first (row 1 fires before the others tick), then one tick.
  eq(w.abl.acc[r2], 19 * BP, "50 - 30 - 1")
  check(fired[2] == 3, "row 3, cut to ready, fires on the tick")
  eq(w.abl.acc[r3], 100 * BP, "and starts its cooldown")
  eq(w.abl.acc[r4], 40 * BP, "a passive row is untouched")
  eq(w.abl.acc[r5], 49 * BP, "an untagged row is untouched")
end)

-- Button 1 cuts 10 ticks from row 2 while counter 2 (cap 10) is under its
-- cap, and counts each cut there.
sets.TRG_CUT_CAP = (function()
  local c = base({ button(1), strike(2, 1000, { delay = 500 }) })
  c.counters[2].cap = 2
  c.tower.triggers = { { on = D.ON_CAST, ability = 1, effect = D.EFF_CUT, a = 2, b = 10, c = 2 } }
  return c
end)()

test("cut: one ability's row, with a counter that caps the cuts", function()
  local w = run("TRG_CUT_CAP")
  park(w, GRUNT, 30, 0)
  local r = rowOf(w, 2)
  press(w, 1)
  eq(w.abl.acc[r], (500 - 10 - 1) * BP, "cut once")
  eq(w.ctr.value[2], 1, "counted")
  press(w, 1)
  eq(w.abl.acc[r], (500 - 20 - 2) * BP, "cut twice")
  eq(w.ctr.value[2], 2, "the counter is full")
  press(w, 1)
  eq(w.abl.acc[r], (500 - 20 - 3) * BP, "no cut at the cap")
  w.ctr.value[2] = 0
  w.abl.acc[r] = 0
  local fired = press(w, 1)
  eq(table.concat(fired, ","), "1,2", "the button, then the ready row")
  eq(w.abl.acc[r], 1000 * BP, "a ready row is not cut: it fires with its whole cooldown")
  eq(w.ctr.value[2], 0, "and nothing is counted")
end)

-- Row 2 resets itself on its cast; button 1 resets by mode 1 and button
-- 6 by mode 2 among the rows tagged LOCAL, button 7 by mode 2 among all.
sets.TRG_RESET = (function()
  local tagged = D.TAG_SPELL + LOCAL
  local c = base({
    button(1),
    strike(2, 100, { tags = D.TAG_SPELL + 2 * LOCAL }),
    strike(3, 300, { tags = tagged, delay = 100000 }),
    strike(4, 200, { tags = tagged, delay = 100000 }),
    strike(5, 2000, { delay = 100000 }),
    button(6),
    button(7),
    strike(8, 300, { tags = tagged, delay = 100000 }),
  })
  c.tower.triggers = {
    { on = D.ON_CAST, ability = 2, effect = D.EFF_RESET },
    { on = D.ON_CAST, ability = 1, effect = D.EFF_RESET, b = 1, c = LOCAL },
    { on = D.ON_CAST, ability = 6, effect = D.EFF_RESET, b = 2, c = LOCAL },
    { on = D.ON_CAST, ability = 7, effect = D.EFF_RESET, b = 2 },
  }
  return c
end)()

test("reset: the causing row, the most cooldown left, the longest base cooldown", function()
  local w = run("TRG_RESET")
  park(w, GRUNT, 30, 0)
  local at = {}
  for t = 0, 3 do
    for _, id in ipairs(step(w)) do
      if id == 2 then at[#at + 1] = t end
    end
  end
  eq(table.concat(at, ","), "0,1,2,3", "a row that resets itself fires every tick")
  w.abl.acc[rowOf(w, 2)] = 1000 * BP
  local r3, r4, r5, r8 = rowOf(w, 3), rowOf(w, 4), rowOf(w, 5), rowOf(w, 8)
  local function set(a3, a4, a5, a8)
    w.abl.acc[r3], w.abl.acc[r4], w.abl.acc[r5], w.abl.acc[r8] = a3 * BP, a4 * BP, a5 * BP, a8 * BP
  end
  -- A row reset fires on the same tick, its pass being still to come.
  set(500, 800, 900, 800)
  local fired = press(w, 1)
  eq(table.concat(fired, ","), "1,4", "mode 1: the most left among the tagged, ties to the lower row")
  eq(w.abl.acc[r8], 799 * BP, "the tie's higher row keeps its cooldown")
  eq(w.abl.acc[r5], 899 * BP, "an untagged row is not a candidate")
  -- Rows 3 and 8 share the longest base cooldown; the reset rows tick
  -- before the buttons, so they fire on the next tick.
  set(10, 500, 900, 5)
  press(w, 6)
  eq(w.abl.acc[r3], 0, "mode 2: the longest base cooldown still cooling, ties to the lower row")
  eq(w.abl.acc[r8], 4 * BP, "the tie's higher row keeps its cooldown")
  eq(w.abl.acc[r4], 499 * BP, "a shorter one keeps its cooldown")
  set(10, 500, 900, 0)
  press(w, 6)
  eq(w.abl.acc[r3], 0, "a ready row is no candidate")
  set(10, 500, 900, 400)
  press(w, 7)
  eq(w.abl.acc[r5], 0, "mode 2 with no tag: every tower row is a candidate")
end)

---------------------------------------------------------------------------
-- Heal, cleave, status, later at the target

sets.TRG_HEAL = (function()
  local c = base({ button(1) })
  c.tower.triggers = { { on = D.ON_CAST, ability = 1, effect = D.EFF_HEAL, a = 250 } }
  return c
end)()

test("heal: the tower heals a share of its maximum, floored, never past it", function()
  local w = run("TRG_HEAL")
  park(w, GRUNT, 30, 0)
  local ent, t = w.ent, w.towerSlot
  local id = ent.id[t]
  ent.maxHp[t], ent.hp[t] = 999999, 500000
  local _, _, heals = press(w, 1)
  eq(ent.hp[t], 500000 + 24999, "2.5%, floored")
  eq(#heals, 1, "one heal event")
  eq(table.concat(heals[1], ","), id .. "," .. id .. ",24999", "from the tower to the tower")
  ent.hp[t] = 999999 - 100
  _, _, heals = press(w, 1)
  eq(ent.hp[t], 999999, "never past the maximum")
  eq(heals[1][3], 100, "the event says what it restored")
  _, _, heals = press(w, 1)
  eq(#heals, 0, "no event at full health")
end)

-- Row 1's hits cleave at half power to the nearest other enemy within 10;
-- the cleave is an echo, so the noEcho trigger does not hear it.
sets.TRG_CLEAVE = (function()
  local c = base({ button(1, { power = 10000 }) })
  c.tower.triggers = { { on = D.ON_HIT, ability = 1, noEcho = 1, effect = D.EFF_CLEAVE, b = 10, c = 5000 } }
  return c
end)()

test("cleave: the nearest other enemy near the target takes the ability again, even when the target died", function()
  local w = run("TRG_CLEAVE")
  local a = park(w, GRUNT, 30, 0)
  local b, c, d = park(w, GRUNT, 36, 0), park(w, GRUNT, 38, 0), park(w, GRUNT, 30, 15)
  local _, hits = press(w, 1)
  eq(damageTo(hits, a, w), 100, "the target")
  eq(damageTo(hits, b, w), 50, "the nearest other, at half power")
  eq(damageTo(hits, c, w) + damageTo(hits, d, w), 0, "once")
  w.ent.hp[a] = 50
  _, hits = press(w, 1)
  check(not w.ent.alive[a], "the target died")
  eq(damageTo(hits, b, w), 50, "the cleave still lands beside it")
  w.ent.alive[b], w.ent.alive[c] = false, false
  w.enemyCount = w.enemyCount - 2
  World.compact(w)
  _, hits = press(w, 1)
  eq(#hits, 1, "no one else within the radius")
end)

-- Row 1 (rank 2, +100% per rank) puts status 3 on what it hits; a hit
-- taken puts it on the attacker at rank 1. Duration modifiers on the
-- periodic tag count only for the second.
sets.TRG_STATUS = (function()
  local c = base({ button(1, { power = 10000, rankBp = 10000 }) })
  c.statuses[3] = { id = 3, duration = 50, period = 10, power = 1000, rankBp = 10000, school = D.FIRE }
  c.tower.mods[2] = { stat = D.M_DURATION, tag = D.TAG_PERIODIC, value = 5000 }
  c.tower.triggers = {
    { on = D.ON_HIT, ability = 1, effect = D.EFF_STATUS, a = 3 },
    { on = D.ON_HIT_TAKEN, effect = D.EFF_STATUS, a = 3 },
  }
  return c
end)()

test("status: a trigger puts a status at the causing row's rank and tags, rank 1 for a hit taken", function()
  local w = run("TRG_STATUS")
  local dead = idle(w, park(w, GRUNT, 25, 0, 50))
  local _, _, _, statuses = press(w, 1)
  check(not w.ent.alive[dead], "a hit that kills")
  eq(#statuses, 0, "puts nothing on the dead")
  local s = idle(w, park(w, GRUNT, 30, 0))
  w.abl.rank[rowOf(w, 1)] = 2
  press(w, 1)
  local function entry(x)
    local SLOTS = World.STATUS_SLOTS
    for k = (x - 1) * SLOTS + 1, x * SLOTS do
      if w.st.spec[k] == 3 then return w.st.value[k], w.st.endAt[k] end
    end
  end
  local v, e = entry(s)
  eq(v, 20, "10 per tick at rank 2")
  eq(e, w.tick - 1 + 50, "the row's tags: no periodic duration bonus")
  local m = park(w, GRUNT, 10, 0)
  for _ = 1, 3 do step(w) end
  v, e = entry(m)
  check(v, "the attacker got it")
  eq(v, 10, "rank 1")
  local applied = w.st.nextAt[(m - 1) * World.STATUS_SLOTS + 1] - 10
  eq(e, applied + 75, "the periodic tag's duration bonus")
end)

-- Row 1's hit fires ability 3 at its target 5 ticks later at 200%, and
-- the target-centred area 4 there 8 ticks later.
sets.TRG_LATER_AT = (function()
  local c = base({ button(1, { power = 100 }), strike(3, 1, { passive = 1 }),
    { id = 4, act = D.ACT_AREA, passive = 1, origin = D.ORIGIN_TARGET, radius = 10, school = D.FIRE, power = 3000,
      cd = 1 } })
  c.tower.triggers = {
    { on = D.ON_HIT, ability = 1, effect = D.EFF_LATER_AT, a = 3, b = 5, c = 20000 },
    { on = D.ON_HIT, ability = 1, effect = D.EFF_LATER_AT, a = 4, b = 8, c = 10000 },
  }
  return c
end)()

test("later at: an ability fires at the trigger's target after the delay, or not at all once it is gone", function()
  local w = run("TRG_LATER_AT")
  local s = park(w, GRUNT, 30, 0)
  local side = park(w, GRUNT, 36, 0)
  press(w, 1)
  local nearer = park(w, GRUNT, 20, 5)
  local got = {}
  for i = 1, 8 do
    local _, hits = step(w)
    got[i] = { damageTo(hits, s, w), damageTo(hits, side, w) }
  end
  eq(got[4][1], 0, "nothing before the delay")
  eq(got[5][1], 200, "200% at its target, 5 ticks on")
  eq(got[5][2], 0, "at that target alone")
  eq(got[8][1] + got[8][2], 60, "the area centred on the target, 8 ticks on")
  w.ent.alive[nearer] = false
  w.enemyCount = w.enemyCount - 1
  press(w, 1)
  w.ent.alive[s] = false
  w.enemyCount = w.enemyCount - 1
  local total = 0
  for _ = 1, 8 do
    local _, hits = step(w)
    total = total + #hits
  end
  eq(total, 0, "a target gone drops both")
end)

---------------------------------------------------------------------------
-- Chance modifiers

-- A 15% proc on local casts; card 9101 adds 10% to triggers tagged LOCAL;
-- buff 1 adds 85%, buff 2 takes 30%.
sets.TRG_CHANCE = (function()
  local c = base({ strike(1, 1, { tags = D.TAG_SPELL + LOCAL, power = 0 }) })
  c.tower.triggers = {
    { on = D.ON_CAST, tag = LOCAL, chance = 1500, effect = D.EFF_COUNTER, a = 1, b = 1 },
    { on = D.ON_CAST, chance = 1500, effect = D.EFF_COUNTER, a = 2, b = 1 },
  }
  c.buffs = { { id = 1, duration = 50, mods = { { stat = D.M_CHANCE, tag = LOCAL, value = 8500 } } },
    { id = 2, duration = 50, mods = { { stat = D.M_CHANCE, tag = LOCAL, value = -3000 } } } }
  c.cards = { { id = 9101, kind = D.CARD_STAT, icon = 1, mods = { { stat = D.M_CHANCE, tag = LOCAL, value = 1000 } } } }
  return c
end)()

test("chance: a card's chance modifier raises a 15% proc to 25%, and a buff's counts while it is up", function()
  local w = run("TRG_CHANCE", 11)
  eq(w.spec.anyChance, 1, "the content has chance modifiers")
  eq(Sim.compile(ns.Content.fixture).anyChance, 0, "the fixture has none")
  park(w, GRUNT, 30, 0)
  local function count(n)
    local before = w.ctr.value[1]
    for _ = 1, n do Sim.step(w) end
    return w.ctr.value[1] - before
  end
  eq(w.cache.chance[1], 1500, "15%")
  local low = count(2000)
  check(low >= 240 and low <= 360, "about 300 of 2000 at 15%: " .. low)
  T.own(w, 9101)
  eq(w.cache.chance[1], 2500, "25% with the card")
  eq(w.cache.chance[2], 1500, "a trigger without the tag keeps its chance")
  w.ctr.value[1] = 0
  local high = count(2000)
  check(high >= 420 and high <= 580, "about 500 of 2000 at 25%: " .. high)
  Sim.Buff.apply(w, 1)
  eq(w.cache.chance[1], 10000, "the buff's 85%, clamped at 100%")
  local before = w.ctr.value[1]
  for _ = 1, 50 do Sim.step(w) end
  eq(w.ctr.value[1] - before, 50, "every cast procs while it is up")
  Sim.step(w)
  eq(w.cache.chance[1], 2500, "back once it ends")
  Sim.Buff.apply(w, 2)
  eq(w.cache.chance[1], 0, "clamped at 0")
end)

---------------------------------------------------------------------------
-- Free cleaves, depth, ranks and the rows a reset sees

-- Row 1 costs 4 of counter 2 and spends up to 8, at +25% of U per point
-- above 4, and spends a charge of buff 1 as it fires; its hits cleave at
-- full power.
sets.TRG_CLEAVE_FREE = (function()
  local c = base({ button(1, { power = 10000, tags = D.TAG_SPELL + LOCAL, ctr = 2, cost = 4, costMax = 8,
    perPoint = 2500 }) })
  c.counters[2].cap = 100
  c.buffs = { { id = 1, duration = 1000, charges = 3, consumeTag = LOCAL } }
  c.tower.triggers = { { on = D.ON_HIT, ability = 1, noEcho = 1, effect = D.EFF_CLEAVE, b = 10, c = 10000 } }
  return c
end)()

test("cleave: the second target costs nothing, spends no buff charge and adds no points above the cost", function()
  local w = run("TRG_CLEAVE_FREE")
  local a, b = park(w, GRUNT, 30, 0), park(w, GRUNT, 36, 0)
  Sim.Buff.apply(w, 1)
  w.ctr.value[2] = 10
  local _, hits = press(w, 1)
  eq(damageTo(hits, a, w), 200, "the swing spends 8: 4 points above the cost")
  eq(damageTo(hits, b, w), 100, "the cleave at the base power")
  eq(w.ctr.value[2], 2, "the swing's spend alone")
  eq(w.buf.charges[1], 2, "one charge, for the swing")
  w.ctr.value[2] = 4
  _, hits = press(w, 1)
  eq(damageTo(hits, b, w), 100, "a swing that spends all it has still cleaves")
  eq(w.ctr.value[2], 0, "and pays once")
  eq(w.buf.charges[1], 1, "one charge again")
  _, hits = press(w, 1)
  eq(#hits, 0, "short of the cost: no swing, no cleave")
end)

-- Row 1 (cd 100, tagged LOCAL) under an ultimate's override to 20, at a
-- boss; its hit cuts its own row by 1 tick, or resets it.
local function bossRefund(effect)
  local c = base({ strike(1, 100, { tags = D.TAG_SPELL + LOCAL, power = 100 }) })
  c.enemies[2] = { kind = 3, hp = 1000000, armor = 0, radius = 2, speed = 100, damage = 0, cooldown = 20, range = 0,
    flags = D.FLAG_BOSS }
  c.waves = { { at = 100000, groups = { { enemy = 2, count = 1, every = 1, delay = 0 },
    { enemy = 3, count = 1, every = 1, delay = 0 } } } }
  c.buffs = { { id = 1, duration = 5000, ultimate = 1, cdTo = 20, cdTag = LOCAL } }
  if effect then c.tower.triggers = { effect } end
  return c
end
sets.TRG_ULT_BOSS = bossRefund()
sets.TRG_ULT_BOSS_CUT = bossRefund({ on = D.ON_HIT, ability = 1, effect = D.EFF_CUT, a = 1, b = 1 })
sets.TRG_ULT_BOSS_RESET = bossRefund({ on = D.ON_HIT, ability = 1, effect = D.EFF_RESET })

test("cut: a cut of the firing row at a boss keeps the ultimate's refund, less the cut", function()
  local function acc(set)
    local w = run(set)
    park(w, 2, 30, 0)
    Sim.Buff.apply(w, 1)
    local r = rowOf(w, 1)
    w.abl.acc[r] = 0
    step(w)
    return w.abl.acc[r]
  end
  eq(acc("TRG_ULT_BOSS"), 100 * BP, "the boss sees the whole cooldown")
  eq(acc("TRG_ULT_BOSS_CUT"), 99 * BP, "less the 1-tick cut")
  eq(acc("TRG_ULT_BOSS_RESET"), 0, "a reset still gives nothing back")
end)

-- Button 1 fires Extra 2, which fires Extra 3, which fires Extra 4, all
-- on its target; the one that kills is set per run. A death counts in
-- counter 1 (quiet) and fires a target-centred area (not quiet); a kill
-- counts in counter 2.
local function deathDepth(depth)
  local ab = { button(1, { power = 100 }) }
  for i = 2, 4 do ab[i] = strike(i, 1, { passive = 1, power = 100 }) end
  ab[depth + 1].power = 100000
  ab[5] = { id = 5, act = D.ACT_AREA, passive = 1, origin = D.ORIGIN_TARGET, radius = 10, school = D.FIRE,
    power = 5000, cd = 1 }
  local c = base(ab)
  c.tower.triggers = {
    { on = D.ON_HIT, ability = 1, effect = D.EFF_EXTRA, a = 2, b = 1, c = 10000 },
    { on = D.ON_HIT, ability = 2, effect = D.EFF_EXTRA, a = 3, b = 1, c = 10000 },
    { on = D.ON_HIT, ability = 3, effect = D.EFF_EXTRA, a = 4, b = 1, c = 10000 },
    { on = D.ON_DEATH, effect = D.EFF_COUNTER, a = 1, b = 1 },
    { on = D.ON_DEATH, effect = D.EFF_EXTRA, a = 5, b = 1, c = 10000 },
    { on = D.ON_KILL, effect = D.EFF_COUNTER, a = 2, b = 1 },
  }
  return c
end
for d = 2, 3 do sets["TRG_DEPTH_" .. d] = deathDepth(d) end

test("death: a death at the depth limit still queues the death triggers that fire nothing", function()
  local function go(d)
    local w = run("TRG_DEPTH_" .. d)
    local s = idle(w, park(w, GRUNT, 30, 0, 1000))
    local near = idle(w, park(w, GRUNT, 36, 0))
    local _, hits = press(w, 1)
    check(not w.ent.alive[s], "depth " .. d .. ": the kill")
    return w.ctr.value[1], w.ctr.value[2], damageTo(hits, near, w)
  end
  local deaths, kills, burst = go(2)
  eq(deaths .. "," .. kills, "1,1", "below the limit: the death and the kill")
  eq(burst, 50, "and the death's area")
  deaths, kills, burst = go(3)
  eq(deaths, 1, "at the limit: the death still counts")
  eq(kills, 0, "a kill trigger does not")
  eq(burst, 0, "nor a death trigger that fires an ability")
end)

test("reflect: a death it causes queues its triggers at the reflect's depth", function()
  local w = run("TRG_REFLECT")
  local s = park(w, GRUNT, 10, 0, 10)
  local seen = {}
  local emit = Trigger.emit
  Trigger.emit = function(world, on, row, p, tgt, amount)
    if on == D.ON_DEATH then seen[#seen + 1] = world.cache.depth end
    return emit(world, on, row, p, tgt, amount)
  end
  local ok, err = pcall(function() for _ = 1, 20 do step(w) end end)
  Trigger.emit = emit
  check(ok, tostring(err))
  check(not w.ent.alive[s], "the reflect killed")
  eq(table.concat(seen, ","), "1", "one death, at the hit taken's trigger depth")
end)

-- A death of an enemy carrying status 1 summons a pet and gives buff 1.
sets.TRG_DEATH_ACTS = (function()
  local c = base({ button(1, { power = 10000 }),
    { id = 2, act = D.ACT_SUMMON, passive = 1, cd = 1, school = D.NATURE, pet = 201, count = 1, petCap = 1 },
    { id = 3, act = D.ACT_BUFF, passive = 1, cd = 1, school = D.NATURE, buff = 1 } })
  c.pets = { { id = 201, kind = 30, hp = 100, speed = 1, reach = 10 } }
  c.buffs = { { id = 1, duration = 50 } }
  c.tower.triggers = {
    { on = D.ON_DEATH, status = 1, effect = D.EFF_EXTRA, a = 2, b = 1, c = 10000 },
    { on = D.ON_DEATH, status = 1, effect = D.EFF_EXTRA, a = 3, b = 1, c = 10000 },
  }
  return c
end)()

test("death: an Extra may summon or give a buff, which aim at no enemy", function()
  local w = run("TRG_DEATH_ACTS")
  local dead = park(w, GRUNT, 30, 0, 50)
  idle(w, park(w, GRUNT, 0, 40))
  Effect.applyStatus(w, dead, 1, 1, 100)
  local pets = 0
  for i = 1, w.ent.count do if w.ent.alive[i] and w.ent.kind[i] == 30 then pets = pets + 1 end end
  eq(pets, 0, "no pet yet")
  press(w, 1)
  check(not w.ent.alive[dead], "died")
  for i = 1, w.ent.count do if w.ent.alive[i] and w.ent.kind[i] == 30 then pets = pets + 1 end end
  eq(pets, 1, "the death summoned the pet")
  check(Sim.Buff.active(w, 1), "and gave the buff")
end)

-- A spread from a dead enemy: a boss beside it lacks the status too.
sets.TRG_SPREAD_BOSS = (function()
  local c = T.deepCopy(sets.TRG_SPREAD)
  c.enemies[2] = { kind = 3, hp = 1000000, armor = 0, radius = 2, speed = 100, damage = 0, cooldown = 20, range = 0,
    flags = D.FLAG_BOSS }
  c.waves = { { at = 100000, groups = { { enemy = 2, count = 1, every = 1, delay = 0 },
    { enemy = 3, count = 1, every = 1, delay = 0 } } } }
  return c
end)()

test("death: a spread never lands on a boss", function()
  local w = run("TRG_SPREAD_BOSS")
  local dead = park(w, GRUNT, 30, 0, 50)
  local boss = park(w, 2, 33, 0)
  local n2, n3 = park(w, GRUNT, 38, 0), park(w, GRUNT, 42, 0)
  Effect.applyStatus(w, dead, 1, 500, 200)
  press(w, 1)
  check(not w.ent.alive[dead], "the carrier died")
  local function has(s)
    local SLOTS = World.STATUS_SLOTS
    for k = (s - 1) * SLOTS + 1, s * SLOTS do
      if w.st.spec[k] == 1 then return true end
    end
    return false
  end
  check(not has(boss), "the nearest, a boss, is passed over")
  check(has(n2) and has(n3), "the next two get it")
end)

-- Row 1 (rank 2) puts status 3 on what it hits at its own rank; buff 1
-- lifts spells to rank 4. Ward 601's row 11 ranks a status of its own,
-- which the tower's hits put through trigger b; button 2's names an
-- ability nobody owns.
sets.TRG_STATUS_RANK = (function()
  local c = base({ button(1, { power = 0, rankBp = 10000 }), button(2, { power = 0 }),
    strike(11, 1, { passive = 1, power = 0, notOnTower = true }), strike(12, 1, { passive = 1, notOnTower = true }) })
  c.statuses[3] = { id = 3, duration = 50, period = 10, power = 1000, rankBp = 10000, school = D.FIRE }
  c.buffs = { { id = 1, duration = 1000, rankTo = 4, rankTag = D.TAG_SPELL } }
  c.tower.totems = { 601 }
  c.wards = { { id = 601, kind = 801, hpBp = 1000, elem = D.EARTH, abilities = { 11 } } }
  c.tower.triggers = {
    { on = D.ON_CAST, ability = 1, effect = D.EFF_STATUS, a = 3 },
    { on = D.ON_CAST, ability = 2, effect = D.EFF_STATUS, a = 3, b = 11 },
    { on = D.ON_CAST, ability = 2, effect = D.EFF_STATUS, a = 1, b = 12 },
  }
  return c
end)()

test("status: a trigger's status takes a rank boost, and with b another ability's rank", function()
  local w = run("TRG_STATUS_RANK")
  local s = idle(w, park(w, GRUNT, 30, 0))
  step(w)
  local function entry(x, p)
    local SLOTS = World.STATUS_SLOTS
    for k = (x - 1) * SLOTS + 1, x * SLOTS do
      if w.st.spec[k] == p then return w.st.value[k] end
    end
  end
  w.abl.rank[rowOf(w, 1)] = 2
  press(w, 1)
  eq(entry(s, 3), 20, "the causing row's rank 2")
  Sim.Buff.apply(w, 1)
  press(w, 1)
  eq(entry(s, 3), 40, "rank 4 under the rank boost")
  w.buf.endAt[1] = w.tick
  step(w)
  check(not Sim.Buff.active(w, 1), "the boost ended")
  w.abl.rank[T.ownedRow(w, 11, w.elem.slot[D.EARTH])] = 3
  press(w, 2)
  eq(entry(s, 3), 30, "b: the ward row's rank 3, not the button's 1")
  check(entry(s, 1) == nil, "b names an ability nobody owns: nothing")
end)

-- Button 1 resets by mode 1 and button 2 by mode 2 among rows tagged
-- LOCAL; button 3 cuts them all by 50. Row 4 is the tower's, row 11 the
-- Earth slot ward's, row 12 a pet's.
sets.TRG_RESET_SIDE = (function()
  local tagged = D.TAG_SPELL + LOCAL
  local c = base({ button(1), button(2), button(3),
    strike(4, 300, { tags = tagged, delay = 100000 }),
    { id = 5, act = D.ACT_SUMMON, cd = 100000, school = D.NATURE, pet = 201, count = 1, petCap = 1 },
    strike(11, 900, { tags = tagged, delay = 100000, notOnTower = true }),
    strike(12, 5000, { tags = tagged, delay = 100000, notOnTower = true }) })
  c.pets = { { id = 201, kind = 30, hp = 100, speed = 1, reach = 10, abilities = { 12 } } }
  c.tower.totems = { 601 }
  c.wards = { { id = 601, kind = 801, hpBp = 1000, elem = D.EARTH, abilities = { 11 } } }
  c.tower.triggers = {
    { on = D.ON_CAST, ability = 1, effect = D.EFF_RESET, b = 1, c = LOCAL },
    { on = D.ON_CAST, ability = 2, effect = D.EFF_RESET, b = 2, c = LOCAL },
    { on = D.ON_CAST, ability = 3, effect = D.EFF_CUT, b = 50, c = LOCAL },
  }
  return c
end)()

test("reset: the modes pick among the tower's and its element wards' rows, not a pet's; a cut reaches all", function()
  local w = run("TRG_RESET_SIDE")
  idle(w, park(w, GRUNT, 30, 0))
  step(w)
  local pet = 0
  for i = 1, w.ent.count do if w.ent.alive[i] and w.ent.kind[i] == 30 then pet = i end end
  check(pet > 0, "the pet stands")
  local r4, r11, r12 = rowOf(w, 4), T.ownedRow(w, 11, w.elem.slot[D.EARTH]), T.ownedRow(w, 12, pet)
  check(r11 > 0 and r12 > 0, "the ward's and the pet's rows")
  local function set(a4, a11, a12)
    w.abl.acc[r4], w.abl.acc[r11], w.abl.acc[r12] = a4 * BP, a11 * BP, a12 * BP
  end
  set(100, 800, 2000)
  press(w, 1)
  eq(w.abl.acc[r11], 900 * BP, "mode 1: the slot ward's row, the most left, reset and fired")
  eq(w.abl.acc[r12], 1999 * BP, "a pet's row is no candidate")
  eq(w.abl.acc[r4], 99 * BP, "the tower's row keeps its cooldown")
  set(100, 800, 2000)
  press(w, 2)
  eq(w.abl.acc[r11], 900 * BP, "mode 2: the slot ward's row, the longest base cooldown")
  eq(w.abl.acc[r12], 1999 * BP, "a pet's row is no candidate")
  set(100, 800, 2000)
  press(w, 3)
  eq(w.abl.acc[r4] .. "," .. w.abl.acc[r11] .. "," .. w.abl.acc[r12],
    (49 * BP) .. "," .. (749 * BP) .. "," .. (1949 * BP), "a tag cut reaches the tower's, the ward's and the pet's rows")
end)

-- A trigger listens to MELEE casts and reads its chance by POISON; a
-- death trigger reads it by POISON as well.
sets.TRG_CHANCE_TAG = (function()
  local MELEE, POISON = LOCAL, 2 * LOCAL
  local c = base({ strike(1, 1, { tags = D.TAG_SPELL + MELEE, power = 0 }) })
  c.tower.triggers = {
    { on = D.ON_CAST, tag = MELEE, chanceTag = POISON, chance = 3000, effect = D.EFF_COUNTER, a = 1, b = 1 },
    { on = D.ON_CAST, tag = MELEE, chance = 500, effect = D.EFF_COUNTER, a = 2, b = 1 },
    { on = D.ON_DEATH, chanceTag = POISON, chance = 1000, effect = D.EFF_COUNTER, a = 2, b = 1 },
  }
  c.cards = {
    { id = 9101, kind = D.CARD_STAT, icon = 1, mods = { { stat = D.M_CHANCE, tag = POISON, value = 3300 } } },
    { id = 9102, kind = D.CARD_STAT, icon = 1, mods = { { stat = D.M_CHANCE, tag = MELEE, value = 1000 } } },
  }
  return c
end)()

test("chance: a trigger's chance tag, apart from its tag filter, takes the chance modifiers", function()
  local w = run("TRG_CHANCE_TAG")
  local ch = w.cache.chance
  eq(ch[1] .. "," .. ch[2] .. "," .. ch[3], "3000,500,1000", "base chances")
  T.own(w, 9101)
  eq(ch[1] .. "," .. ch[2] .. "," .. ch[3], "6300,500,4300", "POISON lifts the chance-tagged ones, the death's too")
  T.own(w, 9102)
  eq(ch[1] .. "," .. ch[2] .. "," .. ch[3], "6300,1500,4300", "MELEE lifts only the one that reads its tag filter")
end)

---------------------------------------------------------------------------
-- Replays, restores and allocation

-- The fixture's waves with every new event and effect: deaths spread a
-- status and gain a counter, kills heal and give a chance buff, hits
-- cleave and put a status at random, crits fire later at the target, a
-- hit taken reflects, casts cut and reset.
sets.TRG_MIX = (function()
  local c = T.deepCopy(ns.Content.fixture)
  local tagged = D.TAG_SPELL + LOCAL
  c.tower.hp = 100000
  c.statuses = { { id = 1, duration = 80, period = 10, power = 1500, school = D.FIRE } }
  c.buffs = { { id = 1, duration = 40, mods = { { stat = D.M_CHANCE, tag = LOCAL, value = 3000 } } } }
  c.counters = { { id = 1, cap = 1000 }, { id = 2, cap = 3 } }
  c.abilities = {
    { id = 1, act = D.ACT_STRIKE, cd = 9, range = 60, school = D.NATURE, tags = tagged, power = 6000, sel = NEAR },
    { id = 2, act = D.ACT_STRIKE, cd = 23, range = 60, school = D.FIRE, tags = D.TAG_SPELL, power = 3000, sel = NEAR,
      status = 1 },
    { id = 3, act = D.ACT_AREA, passive = 1, origin = D.ORIGIN_TARGET, radius = 12, school = D.FIRE, power = 2000,
      cd = 1 },
    { id = 4, act = D.ACT_FIELD, cd = 120, school = D.FIRE, power = 1500 },
  }
  c.tower.abilities = { 1, 2, 3, 4 }
  c.tower.triggers = {
    { on = D.ON_DEATH, status = 1, effect = D.EFF_SPREAD, a = 1, b = 2, c = 15 },
    { on = D.ON_DEATH, effect = D.EFF_COUNTER, a = 1, b = 1 },
    { on = D.ON_KILL, effect = D.EFF_HEAL, a = 10 },
    { on = D.ON_KILL, chance = 3000, effect = D.EFF_BUFF, a = 1 },
    { on = D.ON_HIT, ability = 1, noEcho = 1, tag = LOCAL, chance = 2000, effect = D.EFF_CLEAVE, b = 8, c = 5000 },
    { on = D.ON_HIT, tag = LOCAL, chance = 1500, effect = D.EFF_STATUS, a = 1 },
    { on = D.ON_CRIT, effect = D.EFF_LATER_AT, a = 3, b = 6, c = 10000 },
    { on = D.ON_HIT_TAKEN, effect = D.EFF_REFLECT, b = 3000 },
    { on = D.ON_CAST, ability = 1, chance = 4000, effect = D.EFF_CUT, a = 4, b = 5, c = 2 },
    { on = D.ON_CAST, ability = 4, effect = D.EFF_SPEND, a = 2, b = 0 },
    { on = D.ON_CAST, ability = 2, chance = 2500, effect = D.EFF_RESET, b = 1, c = LOCAL },
    { on = D.ON_DOT, chance = 500, effect = D.EFF_RESET, b = 2 },
  }
  return c
end)()

local function play(w, limit, each)
  while w.status == "running" and w.tick < limit do
    Sim.step(w)
    if each then each(w) end
  end
  return w
end

test("triggers: replays agree and restores continue bit-identically", function()
  local LIMIT = 1100
  local a, b = play(run("TRG_MIX", 5), LIMIT), play(run("TRG_MIX", 5), LIMIT)
  eq(Sim.hash(a), Sim.hash(b), "same seed, same run")
  check(a.status ~= "faulted", "the run stands")
  check(a.ctr.value[1] > 20, "deaths counted: " .. a.ctr.value[1])
  local seen = T.firedIds(run("TRG_MIX", 5), LIMIT)
  for id = 1, 4 do check(seen[id], "ability " .. id .. " fires") end
  local other = play(run("TRG_MIX", 6), LIMIT)
  check(Sim.hash(other) ~= Sim.hash(a), "another seed, another run")
  local hashes, snaps = {}, {}
  local buffed = 0
  play(run("TRG_MIX", 6), LIMIT, function(w)
    hashes[w.tick] = Sim.hash(w)
    if Sim.Buff.active(w, 1) then buffed = buffed + 1 end
    if w.tick % 89 == 7 or (Sim.Buff.active(w, 1) and w.tick % 7 == 0) then snaps[#snaps + 1] = Sim.snapshot(w) end
  end)
  check(buffed > 0, "the chance buff came up")
  check(#snaps >= 10, "snapshots: " .. #snaps)
  for _, snap in ipairs(snaps) do
    local w = assert(Sim.restore(snap))
    eq(Sim.snapshot(w), snap, "re-snapshot")
    play(w, math.min(w.tick + 120, LIMIT), function(x) eq(Sim.hash(x), hashes[x.tick], "restored, tick " .. x.tick) end)
  end
end)

test("triggers: step() allocates nothing with every new event and effect at 400 enemies", function()
  local w = run("TRG_MIX", 3)
  for i = 1, 400 do World.spawnEnemy(w, (i % 3) + 1, (i * 53) % 256) end
  for _ = 1, 40 do Sim.step(w) end
  local kb = T.allocatedKB(function()
    for _ = 1, 300 do if w.status == "running" then Sim.step(w) end end
  end)
  check(kb == 0, ("step allocated %.3f KB over 300 ticks"):format(kb))
end)

---------------------------------------------------------------------------
-- Compile checks

test("triggers: compile checks for the death event and the new effects", function()
  local function trig(t, more)
    local c = base({ button(1),
      { id = 2, act = D.ACT_AREA, passive = 1, origin = D.ORIGIN_TARGET, radius = 10, school = D.FIRE, cd = 1 },
      strike(3, 10, { passive = 1 }), strike(4, 10, { notOnTower = true }) })
    c.tower.ultimate = 4
    c.tower.triggers = { t }
    if more then more(c) end
    return c
  end
  local function accepts(t, what, more)
    local ok, err = pcall(Sim.compile, trig(t, more))
    check(ok, what .. ": " .. tostring(err))
  end
  local DEATH = D.ON_DEATH
  -- The death event is rowless and aims at an enemy that is gone.
  rejects(trig({ on = DEATH, ability = 1, effect = D.EFF_HEAL, a = 1 }), "this event has no ability to match")
  rejects(trig({ on = DEATH, tag = LOCAL, effect = D.EFF_HEAL, a = 1 }), "this event has no ability to match")
  rejects(trig({ on = DEATH, onlyEcho = 1, effect = D.EFF_HEAL, a = 1 }), "only an ability's events have echoes")
  rejects(trig({ on = DEATH, effect = D.EFF_ECHO, a = 1, b = 1 }), "this event has no ability to repeat")
  rejects(trig({ on = DEATH, effect = D.EFF_EXTRA, b = 1, c = 1 }), "this event has no ability to repeat")
  rejects(trig({ on = DEATH, effect = D.EFF_CLEAVE, b = 1, c = 1 }), "this event has no ability to repeat")
  rejects(trig({ on = DEATH, school = D.FIRE, effect = D.EFF_HEAL, a = 1 }), "a school filter needs an ability or a status")
  rejects(trig({ on = DEATH, effect = D.EFF_EXTRA, a = 1, b = 1, c = 1 }),
    "a death fires only an area centred on the enemy, a summon or a buff")
  accepts({ on = DEATH, effect = D.EFF_EXTRA, a = 2, b = 1, c = 10000 }, "a death's area at the enemy")
  local function acts(c)
    c.abilities[5] = { id = 5, act = D.ACT_SUMMON, cd = 100, school = D.NATURE, pet = 201, count = 1, petCap = 1 }
    c.abilities[6] = { id = 6, act = D.ACT_BUFF, cd = 100, school = D.NATURE, buff = 1 }
    c.pets = { { id = 201, kind = 30, hp = 100, speed = 1, reach = 10 } }
    c.tower.abilities[#c.tower.abilities + 1] = 5
    c.tower.abilities[#c.tower.abilities + 1] = 6
  end
  accepts({ on = DEATH, effect = D.EFF_EXTRA, a = 5, b = 1, c = 10000 }, "a death's summon", acts)
  accepts({ on = DEATH, effect = D.EFF_EXTRA, a = 6, b = 1, c = 10000 }, "a death's buff", acts)
  rejects(trig({ on = DEATH, effect = D.EFF_ZAP, a = 1, b = 3 }), "a zap needs an enemy target")
  rejects(trig({ on = DEATH, effect = D.EFF_STATUS, a = 1 }), "this effect needs a live enemy target")
  rejects(trig({ on = DEATH, effect = D.EFF_LATER_AT, a = 3, b = 1, c = 1 }), "this effect needs a live enemy target")
  accepts({ on = DEATH, status = 1, mark = 1, effect = D.EFF_CLEAVE, a = 3, b = 10, c = 10000 }, "a death's cleave")
  rejects(trig({ on = D.ON_HIT, status = 1, effect = D.EFF_HEAL, a = 1 }), "a status filter needs a tick or a death")
  -- A cast aimed at nobody (here an area's) has no enemy for the effects
  -- that need one.
  for _, t in ipairs({ { effect = D.EFF_STATUS, a = 1 }, { effect = D.EFF_LATER_AT, a = 3, b = 1, c = 1 },
    { effect = D.EFF_CLEAVE, a = 3, b = 1, c = 1 }, { effect = D.EFF_ZAP, a = 1, b = 3 } }) do
    t.on, t.ability = D.ON_CAST, 2
    rejects(trig(t), "this effect needs a cast with a target")
    t.ability = 1
    accepts(t, "effect " .. t.effect .. " on a strike's cast")
  end
  rejects(trig({ on = D.ON_CAST, ability = 2, mark = 1, effect = D.EFF_STATUS, a = 1 }),
    "a mark filter needs a cast with a target")
  -- Spread.
  rejects(trig({ on = D.ON_KILL, effect = D.EFF_SPREAD, a = 1, b = 1, c = 10 }), "only a death spreads a status")
  rejects(trig({ on = DEATH, effect = D.EFF_SPREAD, b = 1, c = 10 }), "a spread needs a status")
  rejects(trig({ on = DEATH, effect = D.EFF_SPREAD, a = 1, b = 17, c = 10 }), "a spread reaches 1 to 16 enemies")
  rejects(trig({ on = DEATH, effect = D.EFF_SPREAD, a = 1, b = 1, c = 141 }), "a spread needs a radius of 1 to 140")
  accepts({ on = DEATH, effect = D.EFF_SPREAD, a = 1, b = 16, c = 140 }, "a spread")
  -- Cut.
  rejects(trig({ on = D.ON_HIT, effect = D.EFF_CUT, a = 1 }), "a cut needs 1 to 100000 ticks")
  rejects(trig({ on = D.ON_HIT, effect = D.EFF_CUT, a = 3, b = 1 }), "a cut needs a timed ability")
  rejects(trig({ on = D.ON_HIT, effect = D.EFF_CUT, a = 4, b = 1 }), "a trigger fires a manual ability")
  rejects(trig({ on = D.ON_HIT, effect = D.EFF_CUT, a = 1, b = 1, c = 3 }), "content names an unknown counter")
  rejects(trig({ on = D.ON_HIT, effect = D.EFF_CUT, b = 1, c = 3 }), "a cut or reset tag must be a single bit")
  accepts({ on = DEATH, effect = D.EFF_CUT, b = 1, c = D.BIT_TOP }, "a cut by the top tag bit")
  rejects(trig({ on = D.ON_HIT, effect = D.EFF_COUNTER, a = 1, b = 1, c = D.BIT_TOP }), "content field c out of range")
  -- Reset modes.
  rejects(trig({ on = D.ON_HIT, effect = D.EFF_RESET, a = 1, b = 1 }), "a reset names an ability or a mode")
  rejects(trig({ on = D.ON_HIT, effect = D.EFF_RESET, a = 1, c = 1 }), "a reset names an ability or a mode")
  rejects(trig({ on = D.ON_HIT, effect = D.EFF_RESET, c = LOCAL }), "a reset names an ability or a mode")
  rejects(trig({ on = D.ON_HIT, effect = D.EFF_RESET, b = 3 }), "a reset mode is 0 to 2")
  for _, ev in ipairs({ D.ON_DOT, D.ON_HIT_TAKEN, D.ON_WAVE, D.ON_EXPIRE, DEATH }) do
    rejects(trig({ on = ev, effect = D.EFF_RESET }), "a reset of the causing ability needs an ability's event")
  end
  accepts({ on = D.ON_WAVE, effect = D.EFF_RESET, b = 2 }, "a wave start's longest-cooldown reset")
  -- Heal, cleave, status, later at the target, reflect.
  rejects(trig({ on = D.ON_HIT, effect = D.EFF_HEAL }), "a heal needs 1 to 10000 bp")
  rejects(trig({ on = D.ON_HIT, effect = D.EFF_HEAL, a = 10001 }), "a heal needs 1 to 10000 bp")
  accepts({ on = D.ON_WAVE, effect = D.EFF_HEAL, a = 10000 }, "a wave start's heal")
  rejects(trig({ on = D.ON_HIT, effect = D.EFF_CLEAVE, c = 1 }), "a cleave needs a radius of 1 to 140")
  rejects(trig({ on = D.ON_HIT, effect = D.EFF_CLEAVE, b = 1 }), "a cleave needs a power")
  rejects(trig({ on = D.ON_HIT, effect = D.EFF_CLEAVE, a = 4, b = 1, c = 1 }), "a trigger fires a manual ability")
  rejects(trig({ on = D.ON_WAVE, effect = D.EFF_CLEAVE, a = 3, b = 1, c = 1 }), "a cleave needs an enemy target")
  rejects(trig({ on = D.ON_EXPIRE, effect = D.EFF_CLEAVE, a = 3, b = 1, c = 1 }), "a cleave needs an enemy target")
  rejects(trig({ on = D.ON_HIT, effect = D.EFF_STATUS }), "a status effect needs a status")
  rejects(trig({ on = D.ON_HIT, effect = D.EFF_STATUS, a = 1, b = 99 }), "content names an unknown ability")
  accepts({ on = D.ON_HIT_TAKEN, effect = D.EFF_STATUS, a = 1, b = 3 }, "a status ranked by another ability's row")
  rejects(trig({ on = D.ON_WAVE, effect = D.EFF_STATUS, a = 1 }), "this effect needs a live enemy target")
  accepts({ on = D.ON_HIT_TAKEN, effect = D.EFF_STATUS, a = 1 }, "a hit taken's status on the attacker")
  rejects(trig({ on = D.ON_HIT, effect = D.EFF_LATER_AT, b = 1, c = 1 }), "a later firing needs an ability")
  rejects(trig({ on = D.ON_HIT, effect = D.EFF_LATER_AT, a = 3, c = 1 }),
    "a later firing needs a delay of 1 to 100000 ticks")
  rejects(trig({ on = D.ON_HIT, effect = D.EFF_LATER_AT, a = 3, b = 1 }), "a later firing needs a power")
  rejects(trig({ on = D.ON_HIT, effect = D.EFF_LATER_AT, a = 4, b = 1, c = 1 }), "a trigger fires a manual ability")
  rejects(trig({ on = D.ON_EXPIRE, effect = D.EFF_LATER_AT, a = 3, b = 1, c = 1 }),
    "this effect needs a live enemy target")
  accepts({ on = D.ON_HIT, effect = D.EFF_LATER_AT, a = 2, b = 1, c = 1 }, "a later area centred on the target")
  rejects(trig({ on = D.ON_HIT, effect = D.EFF_LATER, a = 2, b = 1, c = 1 }), "a later firing has no target to aim at")
  rejects(trig({ on = D.ON_HIT_TAKEN, effect = D.EFF_REFLECT }), "a reflect needs a share")
  rejects(trig({ on = D.ON_HIT, effect = D.EFF_REFLECT, b = 1 }), "only a hit taken reflects")
  rejects(trig({ on = D.ON_HIT, effect = D.EFF_POOL, b = 1 }), "a pool effect needs a pool status")
  -- Chance modifiers.
  local function mod(m, t)
    return trig(t or { on = D.ON_HIT, tag = LOCAL, effect = D.EFF_HEAL, a = 1 }, function(c) c.tower.mods[2] = m end)
  end
  rejects(mod({ stat = D.M_CHANCE, value = 100 }), "a chance modifier needs a tag and no school")
  rejects(mod({ stat = D.M_CHANCE, tag = LOCAL, school = D.FIRE, value = 100 }),
    "a chance modifier needs a tag and no school")
  rejects(mod({ stat = D.M_CHANCE, tag = LOCAL, value = 100, ctr = 1 }),
    "only a damage, crit or elite modifier scales with a counter")
  for stat = 15, 17 do rejects(mod({ stat = stat, value = 1 }), "content names an unknown modifier stat") end
  rejects(mod({ stat = 21, value = 1 }), "content field stat out of range")
  check(pcall(Sim.compile, mod({ stat = D.M_CHANCE, tag = LOCAL, value = -100 })), "a negative chance modifier")
  -- It must reach a trigger by its chance tag: the tag filter's, or the
  -- trigger's own chance tag, which a rowless event may take too.
  rejects(mod({ stat = D.M_CHANCE, tag = 2 * LOCAL, value = 100 }), "a chance modifier matches no trigger")
  rejects(mod({ stat = D.M_CHANCE, tag = 2 * LOCAL, value = 100 },
    { on = D.ON_HIT, tag = 2 * LOCAL, chanceTag = LOCAL, effect = D.EFF_HEAL, a = 1 }),
    "a chance modifier matches no trigger")
  accepts({ on = DEATH, chanceTag = 2 * LOCAL, chance = 100, effect = D.EFF_HEAL, a = 1 }, "a death's chance tag",
    function(c) c.tower.mods[2] = { stat = D.M_CHANCE, tag = 2 * LOCAL, value = 100 } end)
  rejects(trig({ on = D.ON_HIT, chanceTag = 3, effect = D.EFF_HEAL, a = 1 }),
    "a trigger chance tag must be a single bit")
end)
