-- Statuses: stacks and consume, damage pools and the pool effect, the
-- debuffs a status gives its carrier (damage taken, Armor, weaken, cast
-- slow), unique and kept statuses, status tags on ticks, a status and
-- control scaled by the points a firing spends, and the delayed actions
-- the full delay list drops. Built on small content of its own,
-- registered at load as Content.sets.ST_*.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local World, Effect, Snapshot = Sim.World, Sim.Effect, Sim.Snapshot
local test, eq, check = T.test, T.eq, T.check

local NEAR = { { filter = D.F_ANY, score = D.S_NEAREST } }
local LOCAL = D.TAG_LOCAL
local BP = D.BP
local GRUNT, ARMORED, ARCHER, CASTER = 1, 2, 3, 4

-- Status ids.
local DOT, STACKED, POOL, SHADOW_TAKEN, SUNDER, WEAKEN, SLOW_CAST, MARK, DOOM = 1, 2, 3, 4, 5, 6, 7, 8, 9
local BLEED = 4

-- A tower that never falls, enemies that deal no damage unless an archer
-- or a caster, and a single wave far away: tests park the enemies they
-- need. No crits. extra(c) adjusts the content.
local function base(abilities, extra)
  local c = {
    rules = { spawnRadius = 100, armorK = 100 },
    unit = 100,
    tower = { kind = 1, x = 0, y = 0, radius = 8, hp = 1000000, armor = 0, abilities = {},
      mods = { { stat = D.M_CRIT, value = -500 } } },
    abilities = {},
    statuses = {
      { id = DOT, duration = 200, period = 10, power = 1000, school = D.FIRE },
      { id = STACKED, duration = 200, period = 10, power = 1000, school = D.FIRE, stackCap = 5, mark = BLEED },
      { id = POOL, duration = 40, period = 10, pool = 1, school = D.PHYSICAL },
    },
    counters = { { id = 1, cap = 5 } },
    enemies = {
      { kind = 2, hp = 1000000, armor = 0, radius = 2, speed = 100, damage = 0, cooldown = 20, range = 0 },
      { kind = 3, hp = 1000000, armor = 100, radius = 2, speed = 100, damage = 0, cooldown = 20, range = 0 },
      { kind = 4, hp = 1000000, armor = 0, radius = 2, speed = 100, damage = 50, cooldown = 20, range = 30 },
      { kind = 5, hp = 1000000, armor = 0, radius = 2, speed = 100, damage = 0, cooldown = 20, range = 30,
        castKind = D.CAST_BOLT, castTicks = 20, castEvery = 40, castPower = 80 },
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

local function strike(id, cd, more)
  local a = { id = id, act = D.ACT_STRIKE, cd = cd, range = 60, school = D.NATURE, tags = D.TAG_SPELL,
    power = 10000, sel = NEAR }
  for k, v in pairs(more or {}) do a[k] = v end
  return a
end

-- A row that fires only when a test readies it.
local function button(id, more)
  local a = strike(id, 1000, { delay = 100000 })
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
  if hp then w.ent.hp[s], w.ent.maxHp[s] = hp, hp end
  w.grid.stale = true
  return s
end

-- Steps once; returns the keep-side hits as { target id, damage } and the
-- status events as { target id, status id, end }.
local function step(w)
  Sim.drainEvents(w, function() end)
  Sim.step(w)
  local hits, statuses = {}, {}
  local tower = w.ent.id[w.towerSlot]
  Sim.drainEvents(w, function(kind, a, b, x, y, v)
    if kind == "hit" and b ~= tower then hits[#hits + 1] = { b, math.floor(v / 2) } end
    if kind == "status" then statuses[#statuses + 1] = { a, b, v } end
  end)
  return hits, statuses
end

local function rowOf(w, id) return T.ownedRow(w, id, w.towerSlot) end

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

-- The damage over the next n steps to s, tick by tick.
local function ticksTo(w, s, n)
  local out = {}
  for _ = 1, n do
    local d = damageTo(step(w), s, w)
    if d > 0 then out[#out + 1] = d end
  end
  return out
end

-- The entry of status id on slot s, or 0.
local function entryOf(w, s, id)
  local p = w.spec.statusIndex[id]
  local b = (s - 1) * World.STATUS_SLOTS
  for k = b + 1, b + World.STATUS_SLOTS do
    if w.st.spec[k] == p then return k end
  end
  return 0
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

local function continues(w, ticks, what)
  local s = Sim.snapshot(w)
  local back, err = Sim.restore(s)
  check(back, what .. ": restores (" .. tostring(err) .. ")")
  eq(Sim.snapshot(back), s, what .. ": re-snapshot")
  for _ = 1, ticks do
    Sim.step(w)
    Sim.step(back)
    eq(Sim.hash(back), Sim.hash(w), what .. ": tick " .. w.tick)
  end
end

---------------------------------------------------------------------------
-- Stacks

-- Button 1 puts 2 stacks of the stacking DoT; button 2 is a hit with no
-- status; button 3 consumes the stacks after a hit whose bonus counts
-- them (+10% per bleed stack, at most 5). Button 4 picks the enemy with
-- the most bleed entries, then stacks.
sets.ST_STACKS = base({
  button(1, { power = 0, status = STACKED, stacks = 2 }),
  button(2),
  button(3, { consume = STACKED }),
  button(4, { sel = { { filter = D.F_MARK, param = BLEED, score = D.S_MARKS } } }),
}, function(c)
  c.tower.mods[2] = { stat = D.M_DAMAGE, mark = BLEED, each = 5, perStack = 1, value = 1000 }
  c.statuses[4] = { id = 11, duration = 200, mark = BLEED }
end)

test("stacks: an entry stacks to its cap, keeps its phase and ticks once per stack", function()
  local w = run("ST_STACKS")
  eq(w.spec.anyStacks, 1, "the content stacks")
  eq(Sim.compile(ns.Content.fixture).anyStacks, 0, "the fixture does not")
  local s = park(w, GRUNT, 30, 0)
  local t0 = w.tick
  press(w, 1)
  local k = entryOf(w, s, STACKED)
  check(k > 0, "applied")
  eq(w.st.stacks[k], 2, "a new entry starts at the stacks applied")
  eq(w.st.nextAt[k], t0 + 10, "its first tick")
  for _ = 1, 3 do step(w) end
  press(w, 1)
  eq(w.st.stacks[k], 4, "stacks add")
  eq(w.st.nextAt[k], t0 + 10, "the phase is kept")
  eq(w.st.endAt[k], t0 + 4 + 200, "a new end")
  press(w, 1)
  eq(w.st.stacks[k], 5, "at most the cap")
  local dealt
  while w.tick <= t0 + 10 do
    local hits = step(w)
    if #hits > 0 then dealt = damageTo(hits, s, w) end
  end
  eq(dealt, 10 * 5, "the tick deals its value once per stack")
  -- A non-stacking status keeps one stack.
  local d = Effect.applyStatus(w, s, w.spec.statusIndex[DOT], 10, 50, 3)
  eq(w.st.stacks[d], 1, "a status that does not stack holds one stack")
end)

test("stacks: a tick is clamped at the damage cap", function()
  local w = run("ST_STACKS")
  local s = park(w, GRUNT, 30, 0, D.MAX_HP)
  Effect.applyStatus(w, s, w.spec.statusIndex[STACKED], D.DAMAGE_CAP - 1, 100, 3)
  local dealt = 0
  for _ = 1, 11 do dealt = dealt + damageTo(step(w), s, w) end
  eq(dealt, D.DAMAGE_CAP, "value x stacks, at most the cap")
end)

test("stacks: consume removes the entry after a hit whose bonus counted its stacks", function()
  local w = run("ST_STACKS")
  local s = park(w, GRUNT, 30, 0)
  local p = w.spec.statusIndex[STACKED]
  Effect.applyStatus(w, s, p, 10, 100, 3)
  eq(damageTo(press(w, 2), s, w), 130, "+10% per stack on a plain hit")
  local hits, statuses = press(w, 3)
  eq(damageTo(hits, s, w), 130, "the consuming hit gets the bonus")
  eq(entryOf(w, s, STACKED), 0, "then the entry is gone")
  eq(#statuses, 1, "with a status event")
  eq(statuses[1][3], w.tick - 1, "ending on the hit's tick")
  eq(damageTo(press(w, 3), s, w), 100, "nothing left to count or consume")
  -- A hit that kills consumes nothing.
  local v = park(w, GRUNT, 20, 0, 50)
  Effect.applyStatus(w, v, p, 10, 100, 2)
  local _, after = press(w, 3)
  check(not w.ent.alive[v], "killed")
  eq(#after, 0, "no status event for the dead target")
end)

test("stacks: the marks score ranks by entries, then stacks, then health", function()
  local w = run("ST_STACKS")
  local a = park(w, GRUNT, 30, 0, 2000)
  local b = park(w, GRUNT, -30, 0, 1000)
  local p, q = w.spec.statusIndex[STACKED], w.spec.statusIndex[11]
  Effect.applyStatus(w, a, p, 0, 100, 1)
  Effect.applyStatus(w, b, p, 0, 100, 4)
  local n, m = Sim.Target.markCount(w, b, BLEED)
  eq(n, 1, "one entry")
  eq(m, 4, "four stacks")
  local function picked() return press(w, 4)[1][1] end
  eq(picked(), w.ent.id[b], "the same entries: the most stacks")
  Effect.applyStatus(w, a, q, 0, 100)
  n, m = Sim.Target.markCount(w, a, BLEED)
  eq(n * 10 + m, 22, "two entries, two stacks")
  eq(picked(), w.ent.id[a], "more entries before more stacks")
  Effect.applyStatus(w, b, q, 0, 100)
  eq(picked(), w.ent.id[b], "two entries each: the most stacks")
  Effect.applyStatus(w, a, p, 0, 100, 3)
  eq(picked(), w.ent.id[a], "the same entries and stacks: the most health")
end)

-- A death spreads the stacking DoT to the two nearest within 20.
sets.ST_SPREAD = base({ button(1) }, function(c)
  c.tower.triggers = { { on = D.ON_DEATH, effect = D.EFF_SPREAD, a = STACKED, b = 2, c = 20 } }
end)

test("stacks: a spread copies them", function()
  local w = run("ST_SPREAD")
  local a = park(w, GRUNT, 30, 0, 50)
  local b = park(w, GRUNT, 40, 0)
  Effect.applyStatus(w, a, w.spec.statusIndex[STACKED], 10, 100, 4)
  press(w, 1)
  check(not w.ent.alive[a], "the carrier died")
  local k = entryOf(w, b, STACKED)
  check(k > 0, "spread")
  eq(w.st.stacks[k], 4, "with its stacks")
end)

-- A damage-over-time that builds up: 10 per stack every 20 ticks for
-- 120 ticks, a stack more after each tick, at most 12 (a Bane of Agony);
-- another gains 2 a tick up to 4.
sets.ST_GROW = base({
  button(1, { power = 0, status = 12 }),
  button(2, { power = 0, status = 13 }),
}, function(c)
  c.statuses[4] = { id = 12, duration = 120, period = 20, power = 1000, school = D.SHADOW, stackCap = 12,
    growStacks = 1 }
  c.statuses[5] = { id = 13, duration = 120, period = 20, power = 1000, school = D.SHADOW, stackCap = 4,
    growStacks = 2 }
end)

test("build-up: a stack more after each tick, the end kept; applied again, it starts over", function()
  local w = run("ST_GROW")
  local s = park(w, GRUNT, 30, 0)
  local t0 = w.tick
  press(w, 1)
  local k = entryOf(w, s, 12)
  eq(w.st.stacks[k], 1, "one stack to start")
  eq(table.concat(ticksTo(w, s, 125), ","), "10,20,30,40,50,60", "it builds up over its duration")
  eq(entryOf(w, s, 12), 0, "and ends at its own end")
  -- Applied again mid-way: the build-up starts over, phase kept.
  t0 = w.tick
  press(w, 1)
  k = entryOf(w, s, 12)
  ticksTo(w, s, 60)
  eq(w.st.stacks[k], 4, "three ticks later")
  local t1 = w.tick
  press(w, 1)
  eq(w.st.stacks[k], 1, "applied again: one stack")
  eq(w.st.endAt[k], t1 + 120, "a new end")
  eq(w.st.nextAt[k], t0 + 80, "the same phase")
  eq(table.concat(ticksTo(w, s, 30), ","), "10", "the next tick at one stack")
  continues(w, 100, "building up")
  -- A cap it reaches between two ticks.
  local v = park(w, GRUNT, 20, 0)
  press(w, 2)
  eq(table.concat(ticksTo(w, v, 125), ","), "10,30,40,40,40,40", "1, 3, then 4 at most")
end)

test("stacks: saved, hashed and bounded on restore; content without stacks saves none", function()
  local w = run("ST_STACKS")
  local s = park(w, GRUNT, 30, 0)
  press(w, 1)
  press(w, 1)
  local k = entryOf(w, s, STACKED)
  continues(w, 30, "stacked")
  local h = Sim.hash(w)
  w.st.stacks[k] = 3
  check(Sim.hash(w) ~= h, "the stacks are hashed")
  eq(reason(w), nil, "3 of 5")
  w.st.stacks[k] = 0
  eq(reason(w), "snapshot status stacks out of range", "a used entry with no stack")
  w.st.stacks[k] = 6
  eq(reason(w), "snapshot status stacks out of range", "past the cap")
  w.st.stacks[k] = 4
  local d = Effect.applyStatus(w, s, w.spec.statusIndex[DOT], 10, 50)
  w.st.stacks[d] = 2
  eq(reason(w), "snapshot status stacks out of range", "a status that does not stack")
  w.st.stacks[d] = 1
  w.st.value[d] = D.DAMAGE_CAP + 1
  eq(reason(w), "snapshot status value out of range", "a value past the damage cap")
  w.st.value[d] = -1
  eq(reason(w), "snapshot status value out of range", "a negative value")
  w.st.value[d] = 10
  eq(reason(w), nil, "valid again")
  local free = (s - 1) * World.STATUS_SLOTS + 1
  while w.st.spec[free] ~= 0 do free = free + 1 end
  w.st.stacks[free] = 1
  eq(Snapshot.validate(w), "snapshot status stacks out of range", "an empty entry with a stack")
  local back = assert(Sim.restore(Sim.snapshot(w)))
  eq(back.st.stacks[free], 0, "an empty entry saves no stack")
end)

-- No stacking status: the saved state has no stacks column.
sets.ST_PLAIN = base({ button(1, { power = 0, status = DOT }) }, function(c) c.statuses = { c.statuses[1] } end)

test("stacks: content that never stacks saves and hashes no stacks; a restore gives one", function()
  local w = run("ST_PLAIN")
  eq(w.spec.anyStacks, 0, "nothing stacks")
  local s = park(w, GRUNT, 30, 0)
  press(w, 1)
  local k = entryOf(w, s, DOT)
  local h, snap = Sim.hash(w), Sim.snapshot(w)
  w.st.stacks[k] = 2
  eq(Sim.hash(w), h, "not hashed")
  eq(Sim.snapshot(w), snap, "not saved")
  local back = assert(Sim.restore(snap))
  eq(back.st.stacks[entryOf(back, s, DOT)], 1, "restored as one stack")
  continues(back, 20, "plain")
end)

---------------------------------------------------------------------------
-- Pools

-- Button 1 hits for 100; half its damage goes to the pool, added (an
-- Ignite). Button 2 hits for 200 and button 3 for 40 into a pool that
-- keeps the larger (a Deep Wounds).
sets.ST_POOL = base({ button(1), button(2, { power = 20000 }), button(3, { power = 4000 }) }, function(c)
  c.statuses[4] = { id = 10, duration = 40, period = 10, pool = 1, school = D.PHYSICAL }
  c.tower.triggers = {
    { on = D.ON_HIT, ability = 1, effect = D.EFF_POOL, a = POOL, b = 5000, c = 1 },
    { on = D.ON_HIT, ability = 2, effect = D.EFF_POOL, a = 10, b = 5000, c = 0 },
    { on = D.ON_HIT, ability = 3, effect = D.EFF_POOL, a = 10, b = 5000, c = 0 },
  }
end)

test("pool: ticks share what is left, the last the rest, and an added pool rolls over", function()
  local w = run("ST_POOL")
  local s = park(w, GRUNT, 30, 0)
  local t0 = w.tick
  eq(damageTo(press(w, 1), s, w), 100, "the hit")
  local k = entryOf(w, s, POOL)
  eq(w.st.value[k], 50, "half of it pooled")
  eq(w.st.endAt[k], t0 + 40, "for the pool's duration")
  eq(table.concat(ticksTo(w, s, 40), ","), "12,12,13,13", "floor(left / ticks left), the last the rest")
  eq(entryOf(w, s, POOL), 0, "spent and gone")
  -- Roll-over: a second hit between ticks adds to what is left, resets
  -- the end and keeps the phase.
  t0 = w.tick
  press(w, 1)
  local first = ticksTo(w, s, 12)
  eq(table.concat(first, ","), "12", "the first tick")
  local t1 = w.tick
  press(w, 1)
  k = entryOf(w, s, POOL)
  eq(w.st.value[k], 38 + 50, "added to what is left")
  eq(w.st.endAt[k], t1 + 40, "a new end")
  eq(w.st.nextAt[k], t0 + 20, "the same phase")
  local rest = ticksTo(w, s, 50)
  local sum = 12
  for _, v in ipairs(rest) do sum = sum + v end
  eq(sum, 100, "every point pooled is dealt")
  eq(#rest, 4, "over the new duration")
end)

test("pool: an added pool holds at most the damage cap", function()
  local w = run("ST_POOL")
  local s = park(w, GRUNT, 30, 0, D.MAX_HP)
  local p = w.spec.statusIndex[POOL]
  Effect.fillPool(w, s, p, D.DAMAGE_CAP - 10, 1)
  Effect.fillPool(w, s, p, 100, 1)
  eq(w.st.value[entryOf(w, s, POOL)], D.DAMAGE_CAP, "capped")
  eq(reason(w), nil, "a save that restores")
end)

test("pool: a keep-the-larger pool, through Armor", function()
  local w = run("ST_POOL")
  local s = park(w, ARMORED, 30, 0)
  local hit = damageTo(press(w, 2), s, w)
  eq(hit, Effect.reduce(200, 100, 100), "the hit through Armor")
  local k = entryOf(w, s, 10)
  eq(w.st.value[k], 100, "half the hit before Armor")
  press(w, 3)
  eq(w.st.value[k], 100, "a smaller amount keeps the larger")
  local ticks = ticksTo(w, s, 45)
  eq(ticks[1], Effect.reduce(25, 100, 100), "each tick through Armor")
  -- A larger amount replaces it.
  local v = park(w, GRUNT, -30, 0)
  Effect.applyStatus(w, v, w.spec.statusIndex[10], 30, 40)
  w.ent.x[s], w.ent.y[s] = 50 * 256, 0
  w.grid.stale = true
  press(w, 2)
  eq(w.st.value[entryOf(w, v, 10)], 100, "the larger amount")
end)

---------------------------------------------------------------------------
-- Debuffs

-- Shadow damage taken +20% (hits and ticks), Sunder (-20% Armor per
-- stack), a weaken, a cast slow; buttons for a Shadow strike, a Fire
-- strike, a Shadow DoT and each debuff.
local function debuffs(taken)
  return base({
    button(1, { school = D.SHADOW }),
    button(2, { school = D.FIRE }),
    button(3, { power = 0, status = DOT }),
    button(4, { power = 0, status = SHADOW_TAKEN }),
    button(5, { power = 0, status = SUNDER, stacks = 1 }),
    button(6, { power = 0, status = WEAKEN }),
    button(7, { power = 0, status = SLOW_CAST }),
  }, function(c)
    c.statuses[1].school = D.SHADOW
    c.statuses[4] = { id = SHADOW_TAKEN, duration = 400, takenBp = 2000, takenSchool = D.SHADOW, takenDot = taken }
    c.statuses[5] = { id = SUNDER, duration = 400, armorDown = 2000, stackCap = 5 }
    c.statuses[6] = { id = WEAKEN, duration = 400, weakenBp = 4000 }
    c.statuses[7] = { id = SLOW_CAST, duration = 400, castSlowBp = 5000 }
    c.statuses[8] = { id = 14, duration = 400, weakenBp = 2500 }
    c.statuses[9] = { id = 15, duration = 400, castSlowBp = 2000 }
  end)
end
sets.ST_TAKEN = debuffs(0)
sets.ST_TAKEN_TICKS = debuffs(D.TAKEN_TICKS)
sets.ST_TAKEN_HITS = debuffs(D.TAKEN_HITS)

local function takenRun(set)
  local w = run(set)
  local s = park(w, GRUNT, 30, 0)
  press(w, 4)
  local shadow = damageTo(press(w, 1), s, w)
  local fire = damageTo(press(w, 2), s, w)
  press(w, 3)
  local tick = ticksTo(w, s, 12)[1]
  return shadow, fire, tick
end

test("debuffs: damage taken by school, on hits and ticks, ticks only or hits only", function()
  local shadow, fire, tick = takenRun("ST_TAKEN")
  eq(shadow, 120, "+20% on a Shadow hit")
  eq(fire, 100, "a Fire hit takes nothing more")
  eq(tick, 12, "+20% on a Shadow tick")
  shadow, fire, tick = takenRun("ST_TAKEN_TICKS")
  eq(shadow, 100, "ticks only: the hit is plain")
  eq(tick, 12, "ticks only: the tick takes it")
  shadow, fire, tick = takenRun("ST_TAKEN_HITS")
  eq(shadow, 120, "hits only: the hit takes it")
  eq(tick, 10, "hits only: the tick is plain")
  eq(Sim.compile(ns.Content.sets[T.LEGACY]).anyTaken, 0, "the legacy set scans for none")
end)

test("debuffs: Sunder's Armor share per stack, on hits and ticks", function()
  local w = run("ST_TAKEN")
  local s = park(w, ARMORED, 30, 0)
  eq(damageTo(press(w, 2), s, w), Effect.reduce(100, 100, 100), "full Armor")
  for _ = 1, 3 do press(w, 5) end
  eq(Effect.armorDown(w, s), 6000, "three stacks of 20%")
  eq(damageTo(press(w, 2), s, w), Effect.reduce(100, 40, 100), "60% of the Armor gone")
  press(w, 5)
  press(w, 5)
  press(w, 5)
  eq(Effect.armorDown(w, s), 10000, "the cap of five stacks")
  eq(damageTo(press(w, 2), s, w), 100, "no Armor left")
  -- A tick ignores the Armor its carrier lost.
  local v = park(w, ARMORED, -30, 0)
  Effect.applyStatus(w, v, w.spec.statusIndex[SUNDER], 0, 400, 2)
  Effect.applyStatus(w, v, w.spec.statusIndex[DOT], 100, 400)
  eq(ticksTo(w, v, 11)[1], Effect.reduce(100, 60, 100), "the tick through what is left")
end)

test("debuffs: a weakened archer's arrows and a caster's bolts deal less; a slowed cast takes longer", function()
  local w = run("ST_TAKEN")
  eq(w.spec.anyWeaken, 1, "the content weakens")
  local t = w.towerSlot
  local a = park(w, ARCHER, 25, 0)
  local hp = w.ent.hp[t]
  for _ = 1, 3 do step(w) end
  eq(hp - w.ent.hp[t], 50, "a plain arrow")
  -- Two weakens: the strongest counts, not their sum.
  Effect.applyStatus(w, a, w.spec.statusIndex[14], 0, 400)
  Effect.applyStatus(w, a, w.spec.statusIndex[WEAKEN], 0, 400)
  eq(Effect.strongest(w, a, "weakenBp"), 4000, "the strongest of 40% and 25%")
  hp = w.ent.hp[t]
  for _ = 1, 21 do step(w) end
  eq(hp - w.ent.hp[t], 30, "a weakened arrow: 40% less")
  w.ent.alive[a] = false
  w.enemyCount = w.enemyCount - 1
  -- A caster: its cast takes 50% longer, and its bolt deals 40% less.
  local c = park(w, CASTER, 25, 0)
  Effect.applyStatus(w, c, w.spec.statusIndex[15], 0, 400)
  Effect.applyStatus(w, c, w.spec.statusIndex[SLOW_CAST], 0, 400)
  Effect.applyStatus(w, c, w.spec.statusIndex[WEAKEN], 0, 400)
  eq(Effect.strongest(w, c, "castSlowBp"), 5000, "the strongest of 50% and 20%")
  local start
  for _ = 1, 3 do
    step(w)
    if not start and w.ent.castEnd[c] > 0 then start = w.tick - 1 end
  end
  check(start, "the cast started")
  eq(w.ent.castEnd[c] - start, 30, "20 ticks, 50% longer, not 70%")
  hp = w.ent.hp[t]
  for _ = 1, 30 do step(w) end
  eq(hp - w.ent.hp[t], 48, "a weakened bolt")
end)

-- +50% damage taken from hits and ticks with the local tag: a plain and
-- a tagged strike, a plain and a tagged DoT.
sets.ST_TAKEN_TAG = base({
  button(1, { power = 0, status = 16 }),
  button(2),
  button(3, { tags = D.TAG_SPELL + LOCAL }),
  button(4, { power = 0, status = DOT }),
  button(5, { power = 0, status = 17 }),
}, function(c)
  c.statuses[4] = { id = 16, duration = 1000, takenBp = 5000, takenTag = LOCAL }
  c.statuses[5] = { id = 17, duration = 200, period = 10, power = 1000, school = D.FIRE, tags = LOCAL }
end)

test("debuffs: damage taken by tag, on hits and on ticks", function()
  local w = run("ST_TAKEN_TAG")
  local s = park(w, GRUNT, 30, 0)
  press(w, 1)
  eq(damageTo(press(w, 2), s, w), 100, "a hit without the tag")
  eq(damageTo(press(w, 3), s, w), 150, "a hit with it")
  press(w, 4)
  eq(ticksTo(w, s, 12)[1], 10, "a tick without the tag")
  Effect.removeStatus(w, s, w.spec.statusIndex[DOT])
  press(w, 5)
  eq(ticksTo(w, s, 12)[1], 15, "a tick of a status carrying it")
end)

-- Enemies that hit for 100 in melee, a 25% weaken and a full reflect.
sets.ST_WEAK_MELEE = base({ button(1) }, function(c)
  c.enemies[1].damage = 100
  c.statuses[4] = { id = WEAKEN, duration = 4000, weakenBp = 2500 }
  c.tower.triggers = { { on = D.ON_HIT_TAKEN, effect = D.EFF_REFLECT, b = 10000 } }
end)

test("debuffs: a weakened melee hit taken carries its weakened amount", function()
  local w = run("ST_WEAK_MELEE")
  local s = park(w, GRUNT, 10, 0)
  w.ent.dist[s] = 0
  Effect.applyStatus(w, s, w.spec.statusIndex[WEAKEN], 0, 4000)
  local t = w.towerSlot
  local hp, ehp = w.ent.hp[t], w.ent.hp[s]
  for _ = 1, 2 do step(w) end
  eq(hp - w.ent.hp[t], 75, "the tower takes the weakened hit")
  eq(ehp - w.ent.hp[s], 75, "and the reflect reads that amount")
end)

---------------------------------------------------------------------------
-- Unique and kept statuses

sets.ST_UNIQUE = base({ strike(1, 10, { power = 0, status = MARK }) }, function(c)
  c.statuses[4] = { id = MARK, duration = 50, unique = 1 }
end)

test("unique: a strike applying it waits while any live enemy carries it", function()
  local w = run("ST_UNIQUE")
  local a = park(w, GRUNT, 20, 0)
  local b = park(w, GRUNT, 40, 0)
  local fired = {}
  for _ = 1, 120 do
    local _, st = step(w)
    for _, e in ipairs(st) do
      if e[3] > w.tick then fired[#fired + 1] = { w.tick - 1, e[1] } end
    end
  end
  eq(#fired, 3, "applied once per lifetime: " .. #fired)
  eq(fired[1][2], w.ent.id[a], "the nearest first")
  eq(fired[2][1] - fired[1][1], 50, "again once it ended")
  -- Once its carrier dies, another enemy takes it.
  w.ent.hp[a] = 0
  w.ent.alive[a] = false
  w.enemyCount = w.enemyCount - 1
  local again
  for _ = 1, 15 do
    local _, st = step(w)
    for _, e in ipairs(st) do
      if e[1] == w.ent.id[b] and e[3] > w.tick then again = true end
    end
  end
  check(again, "the other enemy is marked once the carrier is dead")
end)

-- Button 1's hit fires the unique strike 2 at its target (an Extra);
-- button 3 applies the unique status itself and cleaves to the nearest
-- other enemy within 20.
sets.ST_UNIQUE_FORCED = base({
  button(1),
  strike(2, 1, { power = 0, status = MARK, passive = 1 }),
  button(3, { status = MARK }),
}, function(c)
  c.statuses[4] = { id = MARK, duration = 500, unique = 1 }
  c.tower.triggers = {
    { on = D.ON_HIT, ability = 1, effect = D.EFF_EXTRA, a = 2, b = 1, c = 10000 },
    { on = D.ON_HIT, ability = 3, effect = D.EFF_CLEAVE, b = 20, c = 10000 },
  }
end)

test("unique: an Extra or a Cleave aimed at another enemy waits while one carries it", function()
  local w = run("ST_UNIQUE_FORCED")
  local a = park(w, GRUNT, 30, 0)
  local b = park(w, GRUNT, 20, 0)
  local p = w.spec.statusIndex[MARK]
  Effect.applyStatus(w, a, p, 0, 500)
  press(w, 1)
  eq(entryOf(w, b, MARK), 0, "the Extra on the nearest waits")
  Effect.removeStatus(w, a, p)
  press(w, 1)
  check(entryOf(w, b, MARK) > 0, "with no carrier, the Extra marks it")
  Effect.removeStatus(w, b, p)
  local hits = press(w, 3)
  check(entryOf(w, b, MARK) > 0, "the strike marks the nearest")
  eq(entryOf(w, a, MARK), 0, "the cleave waits")
  eq(#hits, 1, "and hits nothing")
end)

sets.ST_KEEP = base({ button(1) }, function(c)
  c.statuses[4] = { id = DOOM, duration = 1000, period = 1000, keep = 1 }
  for i = 1, 6 do c.statuses[4 + i] = { id = 20 + i, duration = 100 + i, period = 10, power = 100 } end
  c.statuses[11] = { id = 30, duration = 50, keep = 1 }
end)

test("keep: a kept status is never evicted; with every entry kept, a new one is dropped", function()
  local w = run("ST_KEEP")
  local s = park(w, GRUNT, 30, 0)
  local idx = w.spec.statusIndex
  check(Effect.applyStatus(w, s, idx[DOOM], 0, 1000) > 0, "Doom")
  for i = 1, 6 do Effect.applyStatus(w, s, idx[20 + i], 1, 100 + i) end
  check(entryOf(w, s, DOOM) > 0, "Doom survives six newer DoTs")
  eq(entryOf(w, s, 21), 0, "the earliest-ending other entry went")
  -- Five more kept entries fill the slot.
  local v = park(w, GRUNT, -30, 0)
  Effect.applyStatus(w, v, idx[DOOM], 0, 1000)
  Effect.applyStatus(w, v, idx[30], 0, 50)
  for i = 1, 4 do Effect.applyStatus(w, v, idx[20 + i], 1, 100) end
  check(Effect.applyStatus(w, v, idx[25], 1, 100) > 0, "a free entry still takes it")
  local all = 0
  for k = (v - 1) * 6 + 1, v * 6 do
    if w.spec.statuses[w.st.spec[k]].keep == 1 then all = all + 1 end
  end
  eq(all, 2, "two kept entries among six")
  -- Every entry kept: the fixture's spec as a kept slot.
  local u = park(w, GRUNT, 0, 30)
  for k = (u - 1) * 6 + 1, u * 6 do
    w.st.spec[k], w.st.endAt[k], w.st.stacks[k] = idx[DOOM], w.tick + 500, 1
  end
  eq(Effect.applyStatus(w, u, idx[21], 1, 100), 0, "dropped")
  eq(entryOf(w, u, 21), 0, "nothing applied")
end)

-- A one-charge mark (40) and six plain statuses (41-46), for the class
-- tests' status pressure counter.
local _, _, pressure = assert(loadfile(T.root .. "/tests/generic.lua"))(T)
sets.ST_PRESSURE = base({ button(1) }, function(c)
  c.statuses[4] = { id = 40, duration = 500, charges = 1, mark = 1 }
  for i = 1, 6 do c.statuses[4 + i] = { id = 40 + i, duration = 300 + i } end
end)

test("pressure: a mark spent and replaced in one step evicts nothing; a full entry list evicts one", function()
  local w = run("ST_PRESSURE")
  local s = park(w, GRUNT, 30, 0)
  local idx = w.spec.statusIndex
  Effect.applyStatus(w, s, idx[40], 1, 500)
  for i = 1, 5 do Effect.applyStatus(w, s, idx[40 + i], 0, 300 + i) end
  local drained = 0
  local pr = pressure(function(x)
    Sim.drainEvents(x, function() end)
    drained = drained + 1
  end)
  local function stepWith(effects)
    pr.before(w)
    effects()
    Sim.step(w)
    pr.after(w)
  end
  Sim.drainEvents(w, function() end)
  -- The mark's charge goes as a spent mark's does, and 46 takes its entry.
  stepWith(function()
    Effect.removeStatus(w, s, idx[40])
    check(Effect.applyStatus(w, s, idx[46], 0, 400) > 0, "46 put on")
  end)
  eq(entryOf(w, s, 40), 0, "the mark is gone")
  eq(pr.evictions, 0, "a removed entry taken again is no eviction")
  eq(pr.fullTicks, 1, "every entry taken after the first step")
  eq(drained, 1, "the events drain after the count")
  -- Every entry taken: the mark put on again evicts 41, which still ran.
  stepWith(function() check(Effect.applyStatus(w, s, idx[40], 1, 500) > 0, "the mark put on again") end)
  eq(entryOf(w, s, 41), 0, "41 evicted")
  eq(pr.evictions, 1, "an entry that still ran, replaced")
  eq(pr.fullTicks, 2, "every entry taken after both steps")
end)

---------------------------------------------------------------------------
-- Status tags

sets.ST_TAGS = base({ button(1, { power = 0, status = 41 }), button(2, { power = 0, status = DOT }) }, function(c)
  c.statuses[4] = { id = 41, duration = 100, period = 10, power = 1000, school = D.FIRE, tags = 2 * LOCAL }
  c.tower.mods[2] = { stat = D.M_DAMAGE, tag = 2 * LOCAL, value = 5000 }
  c.counters[2] = { id = 2, cap = 1000 }
  c.tower.triggers = { { on = D.ON_DOT, tag = 2 * LOCAL, effect = D.EFF_COUNTER, a = 2, b = 1 } }
end)

test("status tags: its ticks carry them for modifiers and triggers", function()
  local w = run("ST_TAGS")
  local s = park(w, GRUNT, 30, 0)
  press(w, 1)
  eq(w.st.value[entryOf(w, s, 41)], 15, "the status's tag reaches its damage modifiers")
  press(w, 2)
  eq(w.st.value[entryOf(w, s, DOT)], 10, "not another status's")
  for _ = 1, 20 do step(w) end
  eq(w.ctr.value[2], 2, "a tick trigger by tag hears only the tagged status's ticks")
end)

---------------------------------------------------------------------------
-- A status and control scaled by the points spent

-- Combo points cap 5. A Rupture spends all from 1: +40 ticks and +5% U
-- per point above 1. A Kidney Shot: a stun of 20 ticks, +20 per point. A
-- slow of 20 ticks, +20 per point. Button 4 is a Rupture whose tag a
-- +50% duration modifier reads.
sets.ST_POINTS = base({
  button(1, { power = 0, status = 42, ctr = 1, cost = 1, spendAll = 1, durationPerPoint = 40, statusPerPoint = 500 }),
  button(2, { power = 0, stunTicks = 20, ctr = 1, cost = 1, spendAll = 1, controlPerPoint = 20 }),
  button(3, { power = 0, slowBp = 5000, slowTicks = 20, ctr = 1, cost = 1, spendAll = 1, controlPerPoint = 20 }),
  button(4, { power = 0, status = 42, ctr = 1, cost = 1, spendAll = 1, durationPerPoint = 40, tags = D.TAG_SPELL + LOCAL }),
}, function(c)
  c.statuses[4] = { id = 42, duration = 120, period = 20, power = 1000, school = D.PHYSICAL }
  c.tower.mods[2] = { stat = D.M_DURATION, tag = LOCAL, value = 5000 }
end)

test("per point: a finisher's status and stun grow with the points it spends", function()
  local w = run("ST_POINTS")
  local s = park(w, GRUNT, 30, 0)
  w.ctr.value[1] = 5
  local t0 = w.tick
  press(w, 1)
  eq(w.ctr.value[1], 0, "spent all")
  local k = entryOf(w, s, 42)
  eq(w.st.endAt[k], t0 + 120 + 4 * 40, "4 points above the cost: +160 ticks")
  eq(w.st.value[k], 10 + 4 * 5, "and +5% U each on its value")
  w.ctr.value[1] = 3
  t0 = w.tick
  press(w, 1)
  eq(w.st.endAt[k], t0 + 120 + 2 * 40, "2 points above the cost")
  eq(w.st.value[k], 20, "a smaller value")
  w.ctr.value[1] = 5
  local v = park(w, GRUNT, 20, 0)
  t0 = w.tick
  press(w, 2)
  eq(w.ent.stunUntil[v], t0 + 1 + 20 + 4 * 20, "the stun: 20 ticks and 20 per point above the cost")
  w.ctr.value[1] = 1
  local u = park(w, GRUNT, 10, 0)
  t0 = w.tick
  press(w, 2)
  eq(w.ent.stunUntil[u], t0 + 1 + 20, "at the cost only, the base stun")
  eq(w.ent.slowUntil[v] + w.ent.rootUntil[v], 0, "a stun only: no slow, no root")
end)

test("per point: a slow grows alone, and the points' ticks join the duration before its modifiers", function()
  local w = run("ST_POINTS")
  local s = park(w, GRUNT, 30, 0)
  w.ctr.value[1] = 5
  local t0 = w.tick
  press(w, 3)
  eq(w.ent.slowUntil[s], t0 + 1 + 20 + 4 * 20, "the slow: 20 ticks and 20 per point above the cost")
  eq(w.ent.rootUntil[s] + w.ent.stunUntil[s], 0, "a slow only: no root, no stun")
  w.ctr.value[1] = 5
  t0 = w.tick
  press(w, 4)
  eq(w.st.endAt[entryOf(w, s, 42)], t0 + (120 + 4 * 40) * 3 / 2, "(120 + 160) x 150%")
end)

---------------------------------------------------------------------------
-- Delayed actions

-- A field over every enemy whose hits each queue a later firing.
sets.ST_DELAYS = base({ button(1, { act = D.ACT_FIELD, sel = nil, power = 100 }), strike(2, 10, { passive = 1 }) },
  function(c)
    c.tower.triggers = { { on = D.ON_HIT, ability = 1, effect = D.EFF_LATER, a = 2, b = 500, c = 10000 } }
  end)

test("delays: a full delay list drops and counts; a restore counts from 0", function()
  local w = run("ST_DELAYS")
  for i = 1, 40 do park(w, GRUNT, 20 + i % 10, i % 7) end
  press(w, 1)
  eq(w.delay.n, 40, "40 queued")
  eq(w.cache.delayDropped, 0, "nothing dropped")
  press(w, 1)
  eq(w.delay.n, World.DELAY_MAX, "the list is full")
  eq(w.cache.delayDropped, 80 - World.DELAY_MAX, "the rest were dropped and counted")
  local back = assert(Sim.restore(Sim.snapshot(w)))
  eq(back.cache.delayDropped, 0, "derived: not saved")
end)

---------------------------------------------------------------------------
-- Replays, restores and allocation

-- The fixture's waves with stacking, building, pooled, debuffing, kept,
-- unique and tagged statuses, consumes, mark modifiers per entry and per
-- stack, the marks score and a finisher scaled by its points.
sets.ST_MIX = (function()
  local c = T.deepCopy(ns.Content.fixture)
  c.tower.hp = 100000
  c.statuses = {
    { id = 1, duration = 80, period = 10, power = 1500, school = D.FIRE, stackCap = 4, mark = BLEED,
      takenBp = 1000, takenSchool = D.FIRE },
    { id = 2, duration = 40, period = 10, pool = 1, school = D.PHYSICAL },
    { id = 3, duration = 60, armorDown = 2500, stackCap = 3, weakenBp = 3000, castSlowBp = 4000, keep = 1 },
    { id = 4, duration = 30, unique = 1, takenBp = 2000, tags = LOCAL },
    { id = 5, duration = 100, period = 20, power = 800, school = D.PHYSICAL, tags = LOCAL, stackCap = 6,
      growStacks = 1, mark = 2 * BLEED },
  }
  c.tower.mods = {
    { stat = D.M_DAMAGE, mark = BLEED, each = 3, perStack = 1, value = 500 },
    { stat = D.M_DAMAGE, mark = 2 * BLEED, each = 2, value = 300 },
  }
  c.counters = { { id = 1, cap = 5 } }
  c.abilities = {
    { id = 1, act = D.ACT_STRIKE, cd = 9, range = 60, school = D.FIRE, tags = D.TAG_SPELL, power = 5000,
      sel = { { filter = D.F_MARK, param = BLEED, score = D.S_MARKS }, { filter = D.F_ANY, score = D.S_NEAREST } },
      status = 1, stacks = 2 },
    { id = 2, act = D.ACT_STRIKE, cd = 17, range = 60, school = D.PHYSICAL, tags = D.TAG_MELEE, power = 7000,
      sel = NEAR, status = 3, consume = 1 },
    { id = 3, act = D.ACT_STRIKE, cd = 31, range = 60, school = D.NATURE, power = 2000,
      sel = { { filter = D.F_ELITE, score = D.S_HPMAX }, { filter = D.F_ANY, score = D.S_NEAREST } }, status = 4 },
    { id = 4, act = D.ACT_STRIKE, cd = 13, range = 60, school = D.PHYSICAL, power = 3000, sel = NEAR,
      ctr = 1, cost = 1, spendAll = 1, status = 5, durationPerPoint = 20, statusPerPoint = 200, perPoint = 500 },
  }
  c.tower.abilities = { 1, 2, 3, 4 }
  c.tower.triggers = {
    { on = D.ON_HIT, ability = 1, effect = D.EFF_COUNTER, a = 1, b = 1 },
    { on = D.ON_HIT, ability = 2, chance = 5000, effect = D.EFF_POOL, a = 2, b = 4000, c = 1 },
    { on = D.ON_DOT, tag = LOCAL, chance = 3000, effect = D.EFF_COUNTER, a = 1, b = 1 },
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

test("statuses: replays agree and restores continue bit-identically", function()
  local LIMIT = 1100
  local a, b = play(run("ST_MIX", 5), LIMIT), play(run("ST_MIX", 5), LIMIT)
  eq(Sim.hash(a), Sim.hash(b), "same seed, same run")
  check(a.status ~= "faulted", "the run stands")
  local seen = T.firedIds(run("ST_MIX", 5), LIMIT)
  for id = 1, 4 do check(seen[id], "ability " .. id .. " fires") end
  local hashes, snaps = {}, {}
  local stacked = 0
  play(run("ST_MIX", 6), LIMIT, function(w)
    hashes[w.tick] = Sim.hash(w)
    for k = 1, w.ent.top * World.STATUS_SLOTS do
      if w.st.stacks[k] > 1 then stacked = stacked + 1 end
    end
    if w.tick % 61 == 7 then snaps[#snaps + 1] = Sim.snapshot(w) end
  end)
  check(stacked > 0, "entries stacked")
  check(#snaps >= 10, "snapshots: " .. #snaps)
  for _, snap in ipairs(snaps) do
    local w = assert(Sim.restore(snap))
    eq(Sim.snapshot(w), snap, "re-snapshot")
    play(w, math.min(w.tick + 120, LIMIT), function(x) eq(Sim.hash(x), hashes[x.tick], "restored, tick " .. x.tick) end)
  end
end)

test("statuses: step() allocates nothing with every new status rule at 400 enemies", function()
  local w = run("ST_MIX", 3)
  for i = 1, 400 do World.spawnEnemy(w, (i % 3) + 1, (i * 53) % 256) end
  for _ = 1, 40 do Sim.step(w) end
  local kb = T.allocatedKB(function()
    for _ = 1, 300 do if w.status == "running" then Sim.step(w) end end
  end)
  check(kb == 0, ("step allocated %.3f KB over 300 ticks"):format(kb))
  eq(w.cache.delayDropped, 0, "no delayed action dropped")
end)

---------------------------------------------------------------------------
-- Compile checks

test("statuses: compile checks", function()
  local function st(t, more)
    return base({ button(1), button(2, { power = 0, status = 50, notOnTower = true }) }, function(c)
      t.id = 50
      t.duration = t.duration or 100
      c.statuses[4] = t
      if more then more(c) end
    end)
  end
  rejects(st({ charges = 2, stackCap = 2 }), "a status with charges has no stacks")
  rejects(st({ charges = 2, mark = 1, takenBp = 100 }), "a status with charges changes no damage taken or Armor")
  rejects(st({ charges = 2, mark = 1, armorDown = 100 }), "a status with charges changes no damage taken or Armor")
  accepts(st({ charges = 2, mark = 1, weakenBp = 100 }), "a charged weaken")
  accepts(st({ period = 10, power = 100, stackCap = 5, growStacks = 1 }), "a status that builds up")
  rejects(st({ period = 10, power = 100, growStacks = 1 }), "a status that builds up stacks and ticks")
  rejects(st({ stackCap = 5, growStacks = 1 }), "a status that builds up stacks and ticks")
  rejects(st({ period = 10, stackCap = 5, growStacks = 101 }), "content field growStacks out of range")
  rejects(st({ stackCap = 101 }), "content field stackCap out of range")
  rejects(st({ pool = 1 }), "a pool needs a period")
  rejects(st({ pool = 1, period = 10, power = 100 }), "a pool has no power, charges or stacks")
  rejects(st({ pool = 1, period = 10, stackCap = 2 }), "a pool has no power, charges or stacks")
  rejects(st({ pool = 1, period = 10, duration = 9 }), "a pool's duration holds no tick")
  rejects(st({ takenSchool = D.FIRE }), "a damage taken filter needs a share")
  rejects(st({ takenDot = 1 }), "a damage taken filter needs a share")
  rejects(st({ takenBp = 100, takenDot = 3 }), "content field takenDot out of range")
  rejects(st({ takenBp = 100, takenTag = 3 }), "a status's taken tag must be a single bit")
  accepts(st({ takenBp = 10000, stackCap = 10 }), "1000% at the cap of stacks")
  rejects(st({ takenBp = 10000, stackCap = 11 }), "a damage taken share too large")
  rejects(st({ takenBp = -10000, stackCap = 11 }), "a damage taken share too large")
  rejects(st({ armorDown = 10001 }), "content field armorDown out of range")
  rejects(st({ tags = D.TAG_FIELD }), "only a field act carries the field tag")
  accepts(st({ takenBp = -10000, takenSchool = D.FIRE, takenTag = LOCAL, takenDot = 2, armorDown = 10000,
    weakenBp = 10000, castSlowBp = 100000, tags = LOCAL, keep = 1 }), "every debuff field")
  -- Abilities.
  local function ab(more, status)
    return st(status or { period = 10, power = 100, stackCap = 3 }, function(c)
      for k, v in pairs(more) do c.abilities[2][k] = v end
    end)
  end
  accepts(ab({ stacks = 3 }), "stacks on a stacking status")
  rejects(ab({ stacks = 2 }, { period = 10, power = 100 }), "stacks need a stacking status")
  rejects(ab({ stacks = 2, status = 0 }), "stacks need a stacking status")
  rejects(ab({}, { pool = 1, period = 10 }), "a pool status fills from a pool effect")
  rejects(ab({ act = D.ACT_AREA, radius = 10, sel = nil }, { unique = 1 }),
    "a unique status comes from a strike without a splash")
  rejects(ab({ splash = 10, splashBp = 5000 }, { unique = 1 }), "a unique status comes from a strike without a splash")
  accepts(ab({}, { unique = 1 }), "a unique status from a strike")
  rejects(st({ period = 10, power = 100 }, function(c)
    c.buffs = { { id = 1, duration = 50 } }
    c.abilities[2] = { id = 2, act = D.ACT_BUFF, cd = 100, school = D.NATURE, buff = 1, consume = 50 }
  end), "a consume needs an ability that hits")
  rejects(ab({ consume = 99 }), "content names an unknown status")
  rejects(ab({ statusPerPoint = 100 }), "a cost needs a counter")
  rejects(ab({ ctr = 1, cost = 1, statusPerPoint = 100 }), "power per point needs a cost range")
  rejects(ab({ ctr = 1, cost = 1, spendAll = 1, statusPerPoint = 100 }, { duration = 50 }),
    "status power per point needs a damage-over-time status")
  rejects(ab({ ctr = 1, cost = 1, spendAll = 1, durationPerPoint = 10, status = 0 }), "status ticks per point need a status")
  rejects(ab({ ctr = 1, cost = 1, spendAll = 1, controlPerPoint = 10 }), "control per point needs control")
  rejects(ab({ ctr = 1, cost = 1, spendAll = 1, statusPerPoint = 199981 }), "status power per point too large")
  rejects(ab({ ctr = 1, cost = 1, spendAll = 1, durationPerPoint = 100000 }, { duration = 600000, period = 10,
    power = 100 }), "status ticks per point too large")
  rejects(ab({ ctr = 1, cost = 1, spendAll = 1, stunTicks = 1000, controlPerPoint = 19801 }),
    "control per point too large")
  accepts(ab({ ctr = 1, cost = 1, spendAll = 1, stunTicks = 1000, controlPerPoint = 19800, durationPerPoint = 10,
    statusPerPoint = 100 }), "every per-point field")
  -- Triggers.
  local function tr(t, status)
    return st(status or { period = 10, pool = 1 }, function(c)
      c.abilities[2].status, c.abilities[2].power = nil, 10000
      c.tower.triggers = { t }
    end)
  end
  accepts(tr({ on = D.ON_HIT, effect = D.EFF_POOL, a = 50, b = 5000, c = 1 }), "a pool on a hit")
  accepts(tr({ on = D.ON_CRIT, effect = D.EFF_POOL, a = 50, b = 5000 }), "a pool on a crit")
  rejects(tr({ on = D.ON_KILL, effect = D.EFF_POOL, a = 50, b = 5000 }), "a pool fills from a hit or a crit")
  rejects(tr({ on = D.ON_HIT, effect = D.EFF_POOL, a = 1, b = 5000 }), "a pool effect needs a pool status")
  rejects(tr({ on = D.ON_HIT, effect = D.EFF_POOL, a = 50 }), "a pool effect needs a share")
  rejects(tr({ on = D.ON_HIT, effect = D.EFF_POOL, a = 50, b = 1, c = 2 }), "a pool effect keeps the larger or adds")
  rejects(tr({ on = D.ON_HIT, effect = D.EFF_STATUS, a = 50 }), "a status effect puts no pool and no unique status")
  rejects(tr({ on = D.ON_HIT, effect = D.EFF_STATUS, a = 50 }, { unique = 1 }),
    "a status effect puts no pool and no unique status")
  local dot = { period = 10, power = 1, stackCap = 3 }
  rejects(tr({ on = D.ON_DOT, status = 50, effect = D.EFF_STATUS, a = 50 }, dot), "a status's own tick does not put it again")
  accepts(tr({ on = D.ON_DOT, status = 50, effect = D.EFF_STATUS, a = 1 }, dot), "another status on a tick")
  rejects(tr({ on = D.ON_DEATH, effect = D.EFF_SPREAD, a = 50, b = 1, c = 10 }),
    "a spread copies no pool and no unique status")
  accepts(tr({ on = D.ON_DOT, tag = LOCAL, effect = D.EFF_COUNTER, a = 1, b = 1 }, { period = 10, power = 1, tags = LOCAL }),
    "a tick's tag its status carries")
  accepts(tr({ on = D.ON_DOT, tag = D.TAG_PERIODIC, effect = D.EFF_COUNTER, a = 1, b = 1 }), "the periodic tag")
  rejects(tr({ on = D.ON_DOT, tag = 2 * LOCAL, effect = D.EFF_COUNTER, a = 1, b = 1 }, { period = 10, power = 1,
    tags = LOCAL }), "no status tick carries this tag")
  rejects(tr({ on = D.ON_DOT, tag = LOCAL, status = 1, effect = D.EFF_COUNTER, a = 1, b = 1 }, { period = 10,
    power = 1, tags = LOCAL }), "no status tick carries this tag")
end)
