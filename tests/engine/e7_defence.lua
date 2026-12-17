-- Tower defence: shields and what breaks them, stored power, block and
-- dodge, damage taken, hit-taken triggers that hear ranged attacks and
-- bolts, health costs, leech and stacking buffs, with the kit shield of a
-- class whose tower casts it whenever it has neither the shield nor its
-- lockout. Built on small content of its own, registered at load as
-- Content.sets.DEF_*.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local World, Effect, Buff, Rng, Snapshot = Sim.World, Sim.Effect, Sim.Buff, Sim.Rng, Sim.Snapshot
local test, eq, check, fp = T.test, T.eq, T.check, T.fp

local NEAR = { { filter = D.F_ANY, score = D.S_NEAREST } }
local LOCAL = D.TAG_LOCAL
local BP = D.BP
-- Enemy specs: a melee grunt hitting for 40 every 20 ticks, an archer
-- shooting 30 from range 30, a caster whose bolt deals 50 after 10 ticks,
-- and a dummy that deals nothing.
local GRUNT, ARCHER, CASTER, DUMMY = 1, 2, 3, 4
-- Counters: a store, and a tally the triggers count on.
local STORE, TALLY = 1, 2

-- A tower of 10000 health and no Armor, no crits, enemies parked by the
-- tests and a single wave far away. extra(c) adjusts the content.
local function base(abilities, extra)
  local c = {
    rules = { spawnRadius = 100, armorK = 100 },
    unit = 100,
    tower = { kind = 1, x = 0, y = 0, radius = 8, hp = 10000, armor = 0, abilities = {},
      mods = { { stat = D.M_CRIT, value = -500 } } },
    abilities = {},
    statuses = { { id = 1, duration = 200, period = 10, power = 1000, school = D.SHADOW } },
    buffs = {},
    counters = { { id = STORE, cap = 1000000, store = 1 }, { id = TALLY, cap = 1000 } },
    enemies = {
      { kind = 2, hp = 1000000, armor = 0, radius = 2, speed = 100, damage = 40, cooldown = 20, range = 0 },
      { kind = 3, hp = 1000000, armor = 0, radius = 2, speed = 100, damage = 30, cooldown = 20, range = 30 },
      { kind = 4, hp = 1000000, armor = 0, radius = 2, speed = 100, damage = 0, cooldown = 100000, range = 30,
        castKind = D.CAST_BOLT, castTicks = 10, castEvery = 100000, castPower = 50 },
      { kind = 5, hp = 1000000, armor = 0, radius = 2, speed = 100, damage = 0, cooldown = 20, range = 0 },
    },
    waves = { { at = 100000, groups = { { enemy = 5, count = 1, every = 1, delay = 0 } } } },
  }
  for i, a in ipairs(abilities) do
    c.abilities[i] = a
    if not a.notOnTower then c.tower.abilities[#c.tower.abilities + 1] = a.id end
    a.notOnTower = nil
  end
  if extra then extra(c) end
  return c
end

-- A row that fires only when a test readies it: a strike of range 60 at
-- the nearest enemy, power 100% unless given.
local function button(id, more)
  local a = { id = id, act = D.ACT_STRIKE, cd = 1000, delay = 100000, range = 60, school = D.NATURE,
    tags = D.TAG_SPELL, power = 10000, sel = NEAR }
  for k, v in pairs(more or {}) do a[k] = v end
  return a
end

-- A Buff act of buff that fires only when a test readies it.
local function cast(id, buff, more)
  local a = { id = id, act = D.ACT_BUFF, cd = 1000, delay = 100000, school = D.HOLY, buff = buff }
  for k, v in pairs(more or {}) do a[k] = v end
  return a
end

local sets = ns.Content.sets

local function run(class, seed)
  return Sim.newRun({ seed = seed or 7, keystone = 1, class = class })
end

-- Parks an enemy of spec e at (x, y), in reach of its attack: it attacks
-- the tower at once, then on its cooldown.
local function park(w, e, x, y, hp)
  local s = World.spawnEnemy(w, e, 0)
  w.ent.x[s], w.ent.y[s] = x * 256, y * 256
  w.ent.dist[s], w.ent.speed[s] = 0, 0
  if hp then w.ent.hp[s], w.ent.maxHp[s] = hp, hp end
  w.grid.stale = true
  return s
end

-- An enemy parked short of its attack: it never hits the tower.
local function idle(w, e, x, y)
  local s = park(w, e, x, y)
  w.ent.dist[s] = 90 * 256
  return s
end

-- Steps once; returns the events of the step, as { kind, a, b, v }.
local function step(w)
  Sim.drainEvents(w, function() end)
  Sim.step(w)
  local out = {}
  Sim.drainEvents(w, function(kind, a, b, x, y, v) out[#out + 1] = { kind = kind, a = a, b = b, v = v } end)
  return out
end

-- The events of kind among evs.
local function only(evs, kind)
  local out = {}
  for _, e in ipairs(evs) do
    if e.kind == kind then out[#out + 1] = e end
  end
  return out
end

-- The damage evs' hit events dealt to slot s.
local function damageTo(evs, s, w)
  local id, total = w.ent.id[s], 0
  for _, e in ipairs(evs) do
    if e.kind == "hit" and e.b == id then total = total + math.floor(e.v / 2) end
  end
  return total
end

local function rowOf(w, id) return T.ownedRow(w, id, w.towerSlot) end

local function press(w, id)
  w.abl.acc[rowOf(w, id)] = 0
  return step(w)
end

local function buffOf(w, id) return w.spec.buffIndex[id] end

-- The row of buff id, or 0 when it is not up.
local function bufRow(w, id)
  local b = buffOf(w, id)
  for r = 1, World.BUF_MAX do
    if w.buf.state[r] ~= 0 and w.buf.spec[r] == b then return r end
  end
  return 0
end

local function absorbOf(w, id)
  local r = bufRow(w, id)
  if r == 0 then return 0 end
  return w.buf.absorb[r]
end

local function lost(w)
  local t = w.towerSlot
  return w.ent.maxHp[t] - w.ent.hp[t]
end

-- Steps until the tick before enemy slot s's next attack.
local function untilAttack(w, s)
  local stop = w.tick + 1000
  while w.ent.cd[s] > 0 do
    check(w.tick < stop, "the attacker attacks")
    step(w)
  end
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
-- Shields

local WARD = LOCAL
-- Buff 1: a shield whose cap is its row's power (tagged WARD); buff 2: a
-- shield of 10% of the tower's base health that fills to half; buff 3: +50%
-- shield on WARD.
sets.DEF_CAP = base({
  button(1),
  cast(2, 1, { power = 15000 }),
  cast(3, 2),
  cast(4, 2, { power = 15000 }),
}, function(c)
  c.buffs = {
    { id = 1, duration = 1000, shield = 1, tags = WARD },
    { id = 2, duration = 1000, shield = 1, shieldBp = 1000, shieldFill = 5000 },
    { id = 3, duration = 1000, mods = { { stat = D.M_SHIELD, tag = WARD, value = 5000 } } },
  }
end)

test("shields: the cap is the row's power at its rank and a share of the base health, scaled by shield modifiers", function()
  local w = run("DEF_CAP")
  eq(w.spec.anyShield, 1, "the content has shields")
  eq(w.spec.anyGuard, 1, "so tower hits take the long path")
  idle(w, DUMMY, 30, 0)
  press(w, 2)
  eq(absorbOf(w, 1), 150, "150% of U at rank 1")
  Buff.apply(w, buffOf(w, 1), 0)
  eq(absorbOf(w, 1), 150, "applying it again never lowers it")
  w.buf.absorb[bufRow(w, 1)] = 10
  w.abl.rank[rowOf(w, 2)] = 2
  press(w, 2)
  eq(absorbOf(w, 1), 202, "x1.35 at rank 2, refilled")
  Buff.apply(w, buffOf(w, 3))
  w.buf.absorb[bufRow(w, 1)] = 10
  press(w, 2)
  eq(absorbOf(w, 1), 303, "+50% from a shield modifier on its tag")
  press(w, 3)
  eq(absorbOf(w, 2), 500, "half of 10% of 10000: its fill share, no row power")
  w.ent.maxHp[w.towerSlot] = 50000
  w.buf.absorb[bufRow(w, 2)] = 0
  press(w, 4)
  eq(absorbOf(w, 2), 575, "the base share reads the tower's base health; a row's power adds")
  Buff.apply(w, buffOf(w, 2))
  eq(absorbOf(w, 2), 575, "a trigger's apply keeps the larger")
  w.buf.absorb[bufRow(w, 2)] = 100
  Buff.apply(w, buffOf(w, 2))
  eq(absorbOf(w, 2), 500, "and refills to its fill share of the base cap")
end)

-- Two shields over a tower with Armor 100 and +50% damage taken: buff 1
-- holds 50 and fills the store, buff 2 holds 100. Break triggers count
-- each shield's break on the tally; buff 1 ends with a nova around the
-- tower.
sets.DEF_ORDER = base({
  button(1),
  { id = 2, act = D.ACT_AREA, cd = 1, passive = 1, radius = 20, school = D.FROST, power = 10000, notOnTower = true },
}, function(c)
  c.tower.armor = 100
  c.tower.mods[2] = { stat = D.M_TAKEN, value = 5000 }
  c.tower.abilities[2] = 2
  c.buffs = {
    { id = 1, duration = 1000, shield = 1, shieldBp = 50, store = STORE, endAbility = 2 },
    { id = 2, duration = 1000, shield = 1, shieldBp = 100 },
  }
  c.tower.triggers = {
    { on = D.ON_BREAK, buff = 1, effect = D.EFF_COUNTER, a = TALLY, b = 1 },
    { on = D.ON_BREAK, buff = 2, effect = D.EFF_COUNTER, a = TALLY, b = 10 },
  }
end)

test("shields: hits drain them in buff-row order after damage taken and Armor; the store gets what they take", function()
  local w = run("DEF_ORDER")
  eq(w.cache.towerTaken, 15000, "+50% taken, cached")
  Buff.apply(w, buffOf(w, 1))
  Buff.apply(w, buffOf(w, 2))
  eq(bufRow(w, 1), 1, "the first shield takes row 1")
  local s = park(w, GRUNT, 10, 0)
  local probe = idle(w, DUMMY, 12, 0)
  local hit = Effect.reduce(60, 100, 100)
  eq(hit, 30, "40 x 1.5 through Armor 100")
  local evs = step(w)
  eq(lost(w), 0, "absorbed whole")
  eq(#only(evs, "hit"), 0, "no hit event for a hit absorbed whole")
  local ab = only(evs, "absorb")
  eq(#ab, 1, "one absorb event")
  eq(ab[1].a, w.ent.id[s], "from the attacker")
  eq(ab[1].b, 1, "on buff 1")
  eq(ab[1].v, 30, "what it took")
  eq(absorbOf(w, 1), 20, "buff 1 first")
  eq(absorbOf(w, 2), 100, "buff 2 untouched")
  eq(w.ctr.value[STORE], 30, "into the store")
  untilAttack(w, s)
  evs = step(w)
  ab = only(evs, "absorb")
  eq(#ab, 2, "two shields took a part")
  eq(ab[1].v .. "," .. ab[2].v, "20,10", "the rest of buff 1, then buff 2")
  eq(bufRow(w, 1), 0, "buff 1 broke and ended")
  eq(w.ctr.value[TALLY], 1, "its break triggers ran, its buff filter matched")
  eq(damageTo(evs, probe, w), 100, "its end ability fired on the break")
  eq(w.ctr.value[STORE], 50, "the store holds what buff 1 absorbed")
  eq(absorbOf(w, 2), 90, "buff 2 holds the rest")
  for _ = 1, 3 do
    untilAttack(w, s)
    step(w)
  end
  eq(bufRow(w, 2), 0, "buff 2 broke on a hit it took whole")
  eq(lost(w), 0, "a hit that empties a shield exactly removes no health")
  eq(w.ctr.value[TALLY], 11, "buff 2's break")
  untilAttack(w, s)
  evs = step(w)
  eq(lost(w), 30, "unshielded")
  eq(#only(evs, "absorb"), 0, "nothing absorbs")
end)

test("shields: a break is aimed at the attacker with the hit as it reached the shields; a killing hit breaks none", function()
  local w = run("DEF_ORDER")
  Buff.apply(w, buffOf(w, 2))
  local s = idle(w, GRUNT, 10, 0)
  local t = w.towerSlot
  local q = w.cache.trq
  Effect.damage(w, s, t, 300, 0)
  eq(q.n, 1, "one break queued")
  eq(q.tgt[q.head], s, "aimed at the attacker")
  eq(q.amount[q.head], Effect.reduce(450, 100, 100), "the hit after damage taken and Armor")
  eq(bufRow(w, 2), 0, "ended")
  eq(lost(w), Effect.reduce(450, 100, 100) - 100, "the rest landed")
  Sim.Trigger.drain(w)
  eq(w.ctr.value[TALLY], 10, "the break ran")
  -- A hit that kills the tower breaks nothing more.
  Buff.apply(w, buffOf(w, 1))
  w.ent.hp[t] = 5
  Effect.damage(w, s, t, 1000, 0)
  eq(w.status, "lost", "the tower fell")
  eq(q.n, 0, "no break queued")
  eq(w.cache.broken[bufRow(w, 1)], 0, "no shield left marked")
end)

-- Buff 1 breaks or runs out; either way its end ability, a nova, fires.
sets.DEF_END = base({
  button(1),
  { id = 2, act = D.ACT_AREA, cd = 1, passive = 1, radius = 20, school = D.FROST, power = 10000, notOnTower = true },
}, function(c)
  c.tower.abilities[2] = 2
  c.buffs = { { id = 1, duration = 100, shield = 1, shieldBp = 100, endAbility = 2 } }
end)

test("shields: the end ability fires on a break and on running out", function()
  local w = run("DEF_END")
  local probe = idle(w, DUMMY, 12, 0)
  Buff.apply(w, buffOf(w, 1))
  local fired = 0
  for _ = 1, 101 do
    local evs = step(w)
    fired = fired + damageTo(evs, probe, w)
    if bufRow(w, 1) == 0 then break end
  end
  eq(fired, 100, "once, on running out")
  Buff.apply(w, buffOf(w, 1))
  local s = park(w, GRUNT, 10, 0)
  fired = 0
  for _ = 1, 61 do
    fired = fired + damageTo(step(w), probe, w)
  end
  eq(bufRow(w, 1), 0, "broken by the third hit")
  eq(fired, 100, "once, on the break")
  check(w.ent.alive[s], "the attacker stands")
end)

-- A strike that tops up a shield of 5% of the tower's base health by 20%
-- of U per hit; a strike and an Area that release the store as flat
-- damage, the strike under +100% damage.
sets.DEF_FILL = base({
  button(1),
  button(2, { addCounter = STORE }),
  { id = 3, act = D.ACT_AREA, cd = 1000, delay = 100000, radius = 24, school = D.HOLY, addCounter = STORE },
}, function(c)
  c.buffs = { { id = 1, duration = 1000, shield = 1, shieldBp = 500, tags = WARD } }
  c.tower.triggers = { { on = D.ON_HIT, ability = 1, effect = D.EFF_SHIELD, a = 1, b = 2000 } }
end)

test("shields: a shield effect tops up to the base cap, applies an absent shield and keeps its end", function()
  local w = run("DEF_FILL")
  idle(w, DUMMY, 30, 0)
  press(w, 1)
  eq(absorbOf(w, 1), 20, "applied with 20")
  local r = bufRow(w, 1)
  local endAt = w.buf.endAt[r]
  eq(endAt, w.tick - 1 + 1000, "its duration from then")
  press(w, 1)
  eq(absorbOf(w, 1), 40, "+20")
  eq(w.buf.endAt[r], endAt, "its end kept")
  w.buf.absorb[r] = 490
  press(w, 1)
  eq(absorbOf(w, 1), 500, "up to 5% of 10000")
  w.buf.absorb[r] = 900
  press(w, 1)
  eq(absorbOf(w, 1), 900, "one holding more keeps it")
end)

test("stored power: each hit adds the counter as it is, then the firing empties it", function()
  local w = run("DEF_FILL")
  local a = idle(w, DUMMY, 10, 0)
  local b = idle(w, DUMMY, 14, 0)
  w.ctr.value[STORE] = 50
  local evs = press(w, 2)
  eq(damageTo(evs, a, w), 150, "100 + 50")
  eq(w.ctr.value[STORE], 0, "emptied")
  eq(damageTo(press(w, 2), a, w), 100, "nothing stored, nothing added")
  w.ctr.value[STORE] = 70
  evs = press(w, 3)
  eq(damageTo(evs, a, w) .. "," .. damageTo(evs, b, w), "70,70", "every hit of the firing gets it")
  eq(w.ctr.value[STORE], 0, "emptied once")
  evs = press(w, 3)
  eq(#only(evs, "hit"), 0, "an Area of no power deals nothing with the store empty")
end)

sets.DEF_FILL_DMG = base({ button(1), button(2, { addCounter = STORE }) }, function(c)
  c.tower.mods[2] = { stat = D.M_DAMAGE, value = 10000 }
end)

test("stored power: the damage modifiers do not scale it", function()
  local w = run("DEF_FILL_DMG")
  local a = idle(w, DUMMY, 10, 0)
  w.ctr.value[STORE] = 50
  eq(damageTo(press(w, 2), a, w), 250, "200 + 50")
end)

-- Releases of the store: a strike of no power, one of 100% and a field of
-- no power, from a tower whose hits crit surely (+50%) and deal +100%
-- against elites and bosses and +100% against the boss mark.
sets.DEF_FLAT = base({
  button(1, { power = 0, addCounter = STORE }),
  button(2, { addCounter = STORE }),
  { id = 3, act = D.ACT_FIELD, cd = 1000, delay = 100000, school = D.HOLY, addCounter = STORE },
}, function(c)
  c.tower.mods = { { stat = D.M_CRIT, value = 9500 }, { stat = D.M_VS_ELITE, value = 10000 },
    { stat = D.M_DAMAGE, mark = D.MARK_BOSS, value = 10000 } }
  c.statuses[2] = { id = 2, duration = 1000, takenBp = 10000 }
end)

test("stored power: no target bonus, mark modifier, damage taken, crit or boss scale changes it", function()
  local w = run("DEF_FLAT")
  local a = idle(w, DUMMY, 10, 0)
  w.ent.flags[a] = D.FLAG_BOSS
  w.cache.bossN = w.cache.bossN + 1
  Effect.applyStatus(w, a, w.spec.statusIndex[2], 0, 1000, 1)
  w.ctr.value[STORE] = 100
  local evs = press(w, 1)
  eq(damageTo(evs, a, w), 100, "a strike of no power deals the store as it is")
  local crits = 0
  for _, e in ipairs(only(evs, "hit")) do crits = crits + e.v % 2 end
  eq(crits, 1, "on a crit")
  eq(w.ctr.value[STORE], 0, "emptied")
  w.ctr.value[STORE] = 100
  eq(damageTo(press(w, 2), a, w), 100 * 4 * 3 / 2 + 100, "100% x (1 + elite + mark + taken) x crit, then 100")
  w.ctr.value[STORE] = 100
  eq(damageTo(press(w, 3), a, w), 100, "a field on a boss: no boss scale on it")
  eq(damageTo(press(w, 1), a, w), 0, "nothing stored: a strike of no power deals nothing")
end)

-- A shield with a cap of its own, 150% of U at the rank of its own Buff
-- act (tagged BOOSTED); a shield whose cap is its act's power (BOOSTED
-- too); a rank boost to 3 on BOOSTED. A strike's hit applies the first
-- shield; another's tops it up by 50% of U.
local BOOSTED = LOCAL * 4
sets.DEF_OWN = base({
  button(1),
  cast(2, 1, { tags = BOOSTED }),
  cast(3, 2, { power = 15000, tags = BOOSTED }),
  button(4),
  button(5),
}, function(c)
  c.buffs = {
    { id = 1, duration = 1000, shield = 1, shieldPower = 15000, shieldRank = 2 },
    { id = 2, duration = 1000, shield = 1 },
    { id = 3, duration = 1000, rankTo = 3, rankTag = BOOSTED },
  }
  c.tower.triggers = {
    { on = D.ON_HIT, ability = 4, effect = D.EFF_BUFF, a = 1 },
    { on = D.ON_HIT, ability = 5, effect = D.EFF_SHIELD, a = 1, b = 5000 },
  }
end)

test("shields: a cap of its own is the same from its act, a trigger or a shield effect, at its act's rank", function()
  local w = run("DEF_OWN")
  idle(w, DUMMY, 30, 0)
  press(w, 4)
  eq(absorbOf(w, 1), 150, "a trigger applies it full: 150% of U")
  w.buf.absorb[bufRow(w, 1)] = 10
  press(w, 4)
  eq(absorbOf(w, 1), 150, "and refills it")
  w.buf.absorb[bufRow(w, 1)] = 10
  press(w, 2)
  eq(absorbOf(w, 1), 150, "its act gives the same cap")
  w.abl.rank[rowOf(w, 2)] = 2
  w.buf.absorb[bufRow(w, 1)] = 10
  press(w, 4)
  eq(absorbOf(w, 1), 202, "x1.35 at its act's rank 2, from a trigger")
  w.buf.absorb[bufRow(w, 1)] = 150
  press(w, 5)
  eq(absorbOf(w, 1), 200, "a shield effect adds 50, up to the same cap")
  press(w, 5)
  eq(absorbOf(w, 1), 202, "capped there")
  Buff.apply(w, buffOf(w, 3))
  w.buf.absorb[bufRow(w, 1)] = 10
  press(w, 4)
  eq(absorbOf(w, 1), 255, "a rank boost to 3 on its act's tag counts")
  press(w, 3)
  eq(absorbOf(w, 2), 255, "and on an act's power: 150% at rank 3")
end)

-- A shield of 60 absorb. A melee hit taken while it is up sends half of
-- the hit back; a block (all hits are blocked in the second content)
-- tallies 1 while it is up; a strike's hit tallies 100 while it is up.
local function heard(more)
  return base({ button(1) }, function(c)
    c.buffs = { { id = 1, duration = 1000, shield = 1, shieldBp = 60 } }
    c.tower.triggers = {
      { on = D.ON_HIT_TAKEN, buff = 1, effect = D.EFF_REFLECT, b = 5000 },
      { on = D.ON_BLOCK, buff = 1, effect = D.EFF_COUNTER, a = TALLY, b = 1 },
      { on = D.ON_HIT, ability = 1, buff = 1, effect = D.EFF_COUNTER, a = TALLY, b = 100 },
    }
    if more then more(c) end
  end)
end
sets.DEF_HEARD = heard()
sets.DEF_HEARD_BLOCK = heard(function(c) c.tower.mods[2] = { stat = D.M_BLOCK, value = 10000 } end)

test("shields: the hit that breaks a shield is still heard by its hit-taken and block triggers", function()
  local w = run("DEF_HEARD")
  local probe = idle(w, DUMMY, 30, 0)
  Buff.apply(w, buffOf(w, 1))
  local g = park(w, GRUNT, 10, 0)
  local evs = step(w)
  eq(damageTo(evs, g, w), 20, "a hit on the shield: half of 40 back")
  untilAttack(w, g)
  evs = step(w)
  eq(bufRow(w, 1), 0, "the second hit broke it")
  eq(lost(w), 20, "20 absorbed, 20 landed")
  eq(damageTo(evs, g, w), 20, "the breaking hit is heard")
  press(w, 1)
  eq(w.ctr.value[TALLY], 0, "no other event after the break hears it")
  untilAttack(w, g)
  evs = step(w)
  eq(damageTo(evs, g, w), 0, "nor the next hit")
  check(w.ent.alive[probe], "the probe stands")
  -- Blocks: 20 of each hit lands on the shield, the third breaks it.
  w = run("DEF_HEARD_BLOCK")
  Buff.apply(w, buffOf(w, 1))
  g = park(w, GRUNT, 10, 0)
  for n = 1, 4 do
    if n > 1 then untilAttack(w, g) end
    step(w)
    eq(w.ctr.value[TALLY], math.min(n, 3), "block " .. n)
  end
  eq(bufRow(w, 1), 0, "broken by the third block")
end)

-- An arrow and a bolt that break a shield of 10, whose break gives the
-- tower a second shield of 100 before a grunt behind them hits for 40.
-- No trigger hears ranged hits.
sets.DEF_RANGED_BREAK = base({ button(1) }, function(c)
  c.buffs = {
    { id = 1, duration = 1000, shield = 1, shieldBp = 10 },
    { id = 2, duration = 1000, shield = 1, shieldBp = 1000 },
  }
  c.tower.triggers = { { on = D.ON_BREAK, buff = 1, effect = D.EFF_SHIELD, a = 2, b = 10000 } }
end)

test("shields: a shot or a bolt that breaks a shield runs its break triggers before the next enemy acts", function()
  local w = run("DEF_RANGED_BREAK")
  eq(w.spec.anyRanged, 0, "no ranged hit-taken trigger")
  Buff.apply(w, buffOf(w, 1))
  park(w, ARCHER, 25, 0)
  park(w, GRUNT, 10, 0)
  step(w)
  eq(lost(w), 20, "the shot: 10 absorbed, 20 landed; the grunt's 40 on the new shield")
  eq(absorbOf(w, 2), 60, "the new shield took the grunt's hit")
  w = run("DEF_RANGED_BREAK")
  Buff.apply(w, buffOf(w, 1))
  park(w, CASTER, 25, 0)
  for _ = 1, 10 do step(w) end
  eq(lost(w), 0, "the bolt is on its way")
  park(w, GRUNT, 10, 0)
  step(w)
  eq(lost(w), 40, "the bolt: 10 absorbed, 40 landed; the grunt's 40 on the new shield")
  eq(absorbOf(w, 2), 60, "the new shield took the grunt's hit")
end)

-- Strike 1 fires Extra 2, which fires Extra 3, which fires Extra 4: the
-- last kills at the depth limit. A death gives a shield of 10; a kill
-- tallies.
sets.DEF_DEATH_SHIELD = base({
  button(1, { power = 100 }),
  button(2, { passive = 1, power = 100 }),
  button(3, { passive = 1, power = 100 }),
  button(4, { passive = 1, power = 100000 }),
}, function(c)
  c.buffs = { { id = 1, duration = 1000, shield = 1, shieldBp = 1000 } }
  c.tower.triggers = {
    { on = D.ON_HIT, ability = 1, effect = D.EFF_EXTRA, a = 2, b = 1, c = 10000 },
    { on = D.ON_HIT, ability = 2, effect = D.EFF_EXTRA, a = 3, b = 1, c = 10000 },
    { on = D.ON_HIT, ability = 3, effect = D.EFF_EXTRA, a = 4, b = 1, c = 10000 },
    { on = D.ON_DEATH, effect = D.EFF_SHIELD, a = 1, b = 1000 },
    { on = D.ON_KILL, effect = D.EFF_COUNTER, a = TALLY, b = 1 },
  }
end)

test("shields: a death's shield effect still lands at the depth limit", function()
  local w = run("DEF_DEATH_SHIELD")
  local s = idle(w, DUMMY, 20, 0)
  w.ent.hp[s] = 1000
  press(w, 1)
  check(not w.ent.alive[s], "the kill")
  eq(w.ctr.value[TALLY], 0, "at the depth limit: no kill trigger")
  eq(absorbOf(w, 1), 10, "but the death's shield")
end)

---------------------------------------------------------------------------
-- Block and dodge

-- Shield Block: two sure blocks, spent by blocks. Triggers: a hit taken
-- tallies 1, a block 10 and, while Shield Block is up, 100.
local SBLOCK = 1
sets.DEF_BLOCK = base({ button(1) }, function(c)
  c.buffs = { { id = SBLOCK, duration = 1000, charges = 2, spendOn = D.ON_BLOCK,
    mods = { { stat = D.M_BLOCK, value = 10000 } } } }
  c.tower.triggers = {
    { on = D.ON_HIT_TAKEN, effect = D.EFF_COUNTER, a = TALLY, b = 1 },
    { on = D.ON_BLOCK, effect = D.EFF_COUNTER, a = TALLY, b = 10 },
    { on = D.ON_BLOCK, buff = SBLOCK, effect = D.EFF_COUNTER, a = TALLY, b = 100 },
  }
end)

test("block: a sure block halves a melee hit, draws nothing and spends a charge after its triggers", function()
  local w = run("DEF_BLOCK")
  eq(w.spec.anyAvoid, 1, "the content blocks")
  eq(w.spec.anyGuard, 0, "no shield or damage taken: the short path")
  local s = park(w, GRUNT, 10, 0)
  Buff.apply(w, buffOf(w, SBLOCK))
  eq(w.cache.towerBlock, 10000, "a sure block while it is up")
  local rng = fp(w.rng.s)
  local evs = step(w)
  eq(lost(w), 20, "half of 40 lands")
  local av = only(evs, "avoid")
  eq(#av, 1, "an avoid event")
  eq(av[1].b .. "," .. av[1].v, "1,40", "a block of the full hit")
  eq(w.ctr.value[TALLY], 111, "hit taken, block, and the block heard with the buff up")
  eq(w.buf.charges[bufRow(w, SBLOCK)], 1, "a charge spent")
  untilAttack(w, s)
  step(w)
  eq(lost(w), 40, "a second block")
  eq(w.ctr.value[TALLY], 222, "the last charge's block still hears the buff")
  eq(bufRow(w, SBLOCK), 0, "spent")
  eq(w.cache.towerBlock, 0, "no block left")
  untilAttack(w, s)
  step(w)
  eq(lost(w), 80, "a full hit")
  eq(w.ctr.value[TALLY], 223, "a hit taken, no block")
  eq(fp(w.rng.s), rng, "no draw: sure blocks, then no chance at all")
end)

-- Dodge 90% (75% at most) and block 50% (what dodge leaves, 25%); a
-- dodge and a block each reflect the attacker's full hit, a dodge whole
-- and a block at half.
sets.DEF_AVOID = base({ button(1) }, function(c)
  c.tower.mods[2] = { stat = D.M_DODGE, value = 9000 }
  c.tower.mods[3] = { stat = D.M_BLOCK, value = 5000 }
  c.tower.triggers = {
    { on = D.ON_HIT_TAKEN, effect = D.EFF_COUNTER, a = TALLY, b = 1 },
    { on = D.ON_DODGE, effect = D.EFF_REFLECT, b = 10000 },
    { on = D.ON_BLOCK, effect = D.EFF_REFLECT, b = 5000 },
  }
end)

test("avoid: one draw per melee hit, dodge on the low draws, block on the next; dodge capped; ranged never rolls", function()
  local w = run("DEF_AVOID")
  eq(w.cache.towerDodge, 7500, "dodge at most 75%")
  eq(w.cache.towerBlock, 2500, "block takes what dodge leaves")
  local s = park(w, GRUNT, 10, 0)
  local seen = { 0, 0 }
  for _ = 1, 40 do
    untilAttack(w, s)
    local probe = { rng = T.deepCopy(w.rng) }
    local r = Rng.below(probe, w.cache.hProc, BP)
    local before, tally = lost(w), w.ctr.value[TALLY]
    local evs = step(w)
    eq(fp(w.rng.s), fp(probe.rng.s), "exactly one draw")
    local back = damageTo(evs, s, w)
    if r < 7500 then
      seen[1] = seen[1] + 1
      eq(lost(w), before, "a dodge deals nothing")
      eq(w.ctr.value[TALLY], tally, "and is no hit taken")
      eq(back, 40, "its reflect sends the full hit back")
    else
      seen[2] = seen[2] + 1
      eq(lost(w) - before, 20, "a block halves")
      eq(w.ctr.value[TALLY], tally + 1, "a blocked hit is a hit taken")
      eq(back, 20, "its reflect reads the full hit")
    end
  end
  check(seen[1] > 20 and seen[2] > 4, "both happen: " .. seen[1] .. " dodges, " .. seen[2] .. " blocks")
  -- An archer's shots never roll.
  w.ent.alive[s] = false
  local a = park(w, ARCHER, 25, 0)
  local rng = fp(w.rng.s)
  local before = lost(w)
  for _ = 1, 3 do
    untilAttack(w, a)
    step(w)
  end
  eq(lost(w) - before, 90, "three full shots")
  eq(fp(w.rng.s), rng, "no draw")
end)

sets.DEF_SOME = base({ button(1) }, function(c)
  c.tower.mods[2] = { stat = D.M_DODGE, value = 2000 }
end)

test("avoid: with some chance short of sure, a miss lands in full", function()
  local w = run("DEF_SOME")
  local s = park(w, GRUNT, 10, 0)
  local full, dodged = 0, 0
  for _ = 1, 30 do
    untilAttack(w, s)
    local before = lost(w)
    step(w)
    if lost(w) == before then dodged = dodged + 1 else full = full + 1 eq(lost(w) - before, 40, "in full") end
  end
  check(dodged > 0 and full > dodged, dodged .. " dodged, " .. full .. " landed")
end)

-- Dodge 75% and no block: a buff that spends on blocks, one that spends
-- on dodges.
sets.DEF_SPEND = base({ button(1) }, function(c)
  c.tower.mods[2] = { stat = D.M_DODGE, value = 7500 }
  c.buffs = {
    { id = 1, duration = 100000, charges = 2, spendOn = D.ON_BLOCK },
    { id = 2, duration = 100000, charges = 9, spendOn = D.ON_DODGE },
  }
end)

test("avoid: a dodge spends only the buffs that spend on a dodge; a hit that lands spends none", function()
  local w = run("DEF_SPEND")
  Buff.apply(w, buffOf(w, 1))
  Buff.apply(w, buffOf(w, 2))
  local s = park(w, GRUNT, 10, 0)
  local dodges, landed = 0, 0
  for _ = 1, 8 do
    untilAttack(w, s)
    local evs = step(w)
    if #only(evs, "avoid") > 0 then dodges = dodges + 1 else landed = landed + 1 end
  end
  check(dodges > 0 and landed > 0, dodges .. " dodges, " .. landed .. " landed")
  eq(w.buf.charges[bufRow(w, 1)], 2, "the block buff keeps its charges")
  eq(w.buf.charges[bufRow(w, 2)], 9 - dodges, "the dodge buff spends one per dodge")
end)

-- Every melee hit blocked; a hit taken sends all of it back.
sets.DEF_BLOCK_BACK = base({ button(1) }, function(c)
  c.tower.mods[2] = { stat = D.M_BLOCK, value = 10000 }
  c.tower.triggers = { { on = D.ON_HIT_TAKEN, effect = D.EFF_REFLECT, b = 10000 } }
end)

test("block: a blocked hit's hit-taken amount is the half that landed", function()
  local w = run("DEF_BLOCK_BACK")
  local s = park(w, GRUNT, 10, 0)
  local evs = step(w)
  eq(lost(w), 20, "half of 40")
  eq(damageTo(evs, s, w), 20, "the reflect reads the 20 that landed")
end)

---------------------------------------------------------------------------
-- Damage taken and ranged hits taken

-- Recklessness: +20% damage taken while up. Hit-taken triggers: a melee
-- one tallies 1, a ranged one 100 and sends half back.
local RECK = 1
sets.DEF_TAKEN = base({ button(1) }, function(c)
  c.buffs = { { id = RECK, duration = 1000, mods = { { stat = D.M_TAKEN, value = 2000 } } } }
  c.tower.triggers = {
    { on = D.ON_HIT_TAKEN, effect = D.EFF_COUNTER, a = TALLY, b = 1 },
    { on = D.ON_HIT_TAKEN, ranged = 1, effect = D.EFF_COUNTER, a = TALLY, b = 100 },
    { on = D.ON_HIT_TAKEN, ranged = 1, effect = D.EFF_REFLECT, b = 5000 },
  }
end)

test("damage taken: scales melee hits, shots and bolts before Armor, never under 10%", function()
  local w = run("DEF_TAKEN")
  eq(w.spec.anyRanged, 1, "the content hears ranged hits")
  local s = park(w, GRUNT, 10, 0)
  step(w)
  eq(lost(w), 40, "no modifier")
  Buff.apply(w, buffOf(w, RECK))
  eq(w.cache.towerTaken, 12000, "+20%")
  untilAttack(w, s)
  step(w)
  eq(lost(w), 88, "Recklessness: 48")
  w.ent.alive[s] = false
  local a = park(w, ARCHER, 25, 0)
  step(w)
  eq(lost(w), 124, "a shot: 36")
  w.ent.alive[a] = false
  park(w, CASTER, 25, 0)
  for _ = 1, 11 do step(w) end
  eq(lost(w), 184, "a bolt: 60")
end)

sets.DEF_FLOOR = base({ button(1) }, function(c)
  c.tower.mods[2] = { stat = D.M_TAKEN, value = -50000 }
end)

test("damage taken: never under 10% of the hit", function()
  local w = run("DEF_FLOOR")
  eq(w.cache.towerTaken, 1000, "10%")
  park(w, GRUNT, 10, 0)
  step(w)
  eq(lost(w), 4, "a tenth of 40")
end)

test("ranged hits taken: only the triggers marked ranged hear shots and bolts, at once, aimed at the shooter", function()
  local w = run("DEF_TAKEN")
  local s = park(w, GRUNT, 10, 0)
  step(w)
  eq(w.ctr.value[TALLY], 101, "a melee hit: both triggers")
  w.ent.alive[s] = false
  local a = park(w, ARCHER, 25, 0)
  local evs = step(w)
  eq(w.ctr.value[TALLY], 201, "a shot: only the ranged one")
  eq(damageTo(evs, a, w), 15, "its reflect at the archer: half of 30")
  w.ent.alive[a] = false
  local c = park(w, CASTER, 25, 0)
  local hp = w.ent.hp[c]
  -- The cast starts on the first step and lands on the eleventh.
  for _ = 1, 11 do step(w) end
  eq(w.ctr.value[TALLY], 301, "a bolt: only the ranged one")
  eq(hp - w.ent.hp[c], 25, "half of the bolt back at the caster")
  eq(w.cache.trq.n, 0, "drained at once")
end)

---------------------------------------------------------------------------
-- Health costs and leech

-- 1: an execute costing 5% of maximum health when its target survives,
-- held while paying would leave the tower under 10%; 2: a burst costing
-- 10% of current health; 3: a cost of all maximum health. The tower has
-- Armor, a shield and hit-taken triggers, none of which a cost reaches.
sets.DEF_COST = base({
  button(1, { hpCostBp = 500, hpCostKill = 1, hpFloorBp = 1000 }),
  { id = 2, act = D.ACT_AREA, cd = 1000, delay = 100000, radius = 40, school = D.FIRE, power = 10000,
    hpCostBp = 1000, hpCostOf = 1 },
  button(3, { hpCostBp = 10000 }),
}, function(c)
  c.tower.armor = 100
  c.buffs = { { id = 1, duration = 100000, shield = 1, shieldBp = 1000 } }
  c.tower.triggers = { { on = D.ON_HIT_TAKEN, effect = D.EFF_COUNTER, a = TALLY, b = 1 } }
end)

test("health costs: paid once the act is done, never below 1 health, through no Armor, shield or trigger", function()
  local w = run("DEF_COST")
  eq(w.spec.anyHpCost, 1, "the content has health costs")
  local t = w.towerSlot
  Buff.apply(w, buffOf(w, 1))
  local s = idle(w, DUMMY, 20, 0)
  local evs = press(w, 1)
  eq(lost(w), 500, "5% of 10000")
  eq(absorbOf(w, 1), 1000, "the shield takes none of it")
  eq(w.ctr.value[TALLY], 0, "no hit-taken trigger")
  local own = {}
  for _, e in ipairs(only(evs, "hit")) do
    if e.a == w.ent.id[t] and e.b == w.ent.id[t] then own[#own + 1] = e.v end
  end
  eq(table.concat(own, ","), "1000", "one hit event from the tower to itself")
  w.ent.hp[s] = 50
  press(w, 1)
  eq(lost(w), 500, "a target that died costs nothing")
  check(not w.ent.alive[s], "it died")
  idle(w, DUMMY, 20, 0)
  w.ent.hp[t] = 1499
  local r = rowOf(w, 1)
  w.abl.acc[r] = 0
  step(w)
  check(w.abl.acc[r] <= 0, "held: paying would leave 999, under 10%")
  w.ent.hp[t] = 1500
  step(w)
  eq(w.ent.hp[t], 1000, "fires at 1500, down to exactly 10%")
  w.ent.hp[t] = 5000
  press(w, 2)
  eq(w.ent.hp[t], 4500, "10% of current health")
  press(w, 3)
  eq(w.ent.hp[t], 1, "never below 1")
  evs = press(w, 3)
  eq(w.ent.hp[t], 1, "at 1 it pays nothing")
  for _, e in ipairs(only(evs, "hit")) do check(e.b ~= w.ent.id[t], "and shows no hit") end
end)

-- Leech: a strike that heals half the health it removes, a Shadow tick
-- with 20% of its own and +30% from a periodic Shadow leech modifier.
sets.DEF_LEECH = base({
  button(1, { leechBp = 5000 }),
  button(2, { power = 0, status = 1 }),
}, function(c)
  c.statuses[1].leechBp = 2000
  c.statuses[1].power = 10000
  c.tower.mods[2] = { stat = D.M_LEECH, tag = D.TAG_PERIODIC, school = D.SHADOW, value = 3000 }
end)

test("leech: a hit or a tick heals the tower its share of the health removed, never past its maximum", function()
  local w = run("DEF_LEECH")
  eq(w.spec.anyLeech, 1, "the content leeches")
  local t = w.towerSlot
  local s = idle(w, DUMMY, 20, 0)
  w.ent.hp[t] = 9000
  local evs = press(w, 1)
  eq(w.ent.hp[t], 9050, "half of 100")
  local heals = only(evs, "heal")
  eq(#heals, 1, "one heal event")
  eq(heals[1].a .. "," .. heals[1].b .. "," .. heals[1].v, w.ent.id[t] .. "," .. w.ent.id[t] .. ",50",
    "from the tower to itself")
  w.ent.hp[s] = 60
  press(w, 1)
  eq(w.ent.hp[t], 9080, "a kill heals half the health it removed, not of the hit")
  s = idle(w, DUMMY, 20, 0)
  w.ent.hp[t] = 9990
  press(w, 1)
  eq(w.ent.hp[t], 10000, "clamped at the maximum")
  w.ent.hp[t] = 9000
  press(w, 2)
  for _ = 1, 10 do step(w) end
  eq(w.ent.hp[t], 9050, "a tick of 100: 20% + 30%")
end)

-- A strike costing 5% of maximum health whose hits cleave to the nearest
-- other enemy within 20.
sets.DEF_COST_CLEAVE = base({ button(1, { hpCostBp = 500 }) }, function(c)
  c.tower.triggers = { { on = D.ON_HIT, ability = 1, noEcho = 1, effect = D.EFF_CLEAVE, b = 20, c = 10000 } }
end)

test("health costs: a cleave of a row with a cost pays nothing", function()
  local w = run("DEF_COST_CLEAVE")
  local a = idle(w, DUMMY, 20, 0)
  local b = idle(w, DUMMY, 26, 0)
  local evs = press(w, 1)
  eq(damageTo(evs, a, w) .. "," .. damageTo(evs, b, w), "100,100", "the strike and its cleave")
  eq(lost(w), 500, "one cost: the strike's")
end)

---------------------------------------------------------------------------
-- Buff stacks

sets.DEF_STACKS = base({ button(1) }, function(c)
  c.buffs = { { id = 1, duration = 100, stackCap = 3, mods = { { stat = D.M_DAMAGE, value = 500 } } } }
end)

test("buff stacks: applying again adds a stack up to the cap and refreshes; modifiers count per stack", function()
  local w = run("DEF_STACKS")
  eq(w.spec.anyBuffStacks, 1, "the content stacks buffs")
  local s = idle(w, DUMMY, 20, 0)
  eq(damageTo(press(w, 1), s, w), 100, "no buff")
  local b = buffOf(w, 1)
  for n = 1, 4 do
    Buff.apply(w, b)
    local r = bufRow(w, 1)
    eq(w.buf.stacks[r], math.min(n, 3), "stacks after " .. n)
    eq(w.buf.endAt[r], w.tick + 100, "refreshed")
    eq(damageTo(press(w, 1), s, w), 100 + 5 * math.min(n, 3), "+5% per stack, " .. n)
  end
  for _ = 1, 100 do step(w) end
  eq(bufRow(w, 1), 0, "ended")
  eq(damageTo(press(w, 1), s, w), 100, "and its stacks with it")
  Buff.apply(w, b)
  eq(w.buf.stacks[bufRow(w, 1)], 1, "a fresh one starts at 1")
end)

---------------------------------------------------------------------------
-- The kit shield: cast whenever the tower has neither the shield nor its
-- lockout, 150 absorb from the class unit; the lockout (300 ticks) lands
-- on the cast, and the store empties then. Its upgrades: a burst of the
-- whole absorb around the tower on a break, a shorter lockout, and a free
-- second strike on a break.

local PWS, WSOUL = 1, 2
local SOUL = LOCAL * 2
local AEGIS, WARDING, MARTYR = 9001, 9002, 9003
sets.DEF_KIT = base({
  button(1),
  cast(2, PWS, { cd = 20, delay = 0, power = 15000, noBuff = PWS, noBuff2 = WSOUL }),
  button(3, { cd = 240, delay = 240, power = 6500, school = D.HOLY }),
  { id = 4, act = D.ACT_AREA, cd = 1, passive = 1, radius = 24, school = D.HOLY, addCounter = STORE,
    notOnTower = true },
}, function(c)
  c.buffs = {
    { id = PWS, duration = 600, shield = 1, store = STORE },
    { id = WSOUL, duration = 300, tags = SOUL },
  }
  c.tower.triggers = {
    { on = D.ON_CAST, ability = 2, effect = D.EFF_BUFF, a = WSOUL },
    { on = D.ON_CAST, ability = 2, effect = D.EFF_SPEND, a = STORE },
  }
  c.cards = {
    { id = AEGIS, kind = D.CARD_TALENT, icon = 1, abilities = { 4 },
      triggers = { { on = D.ON_BREAK, buff = PWS, effect = D.EFF_EXTRA, a = 4, b = 1, c = 10000 } } },
    { id = WARDING, kind = D.CARD_TALENT, icon = 2,
      mods = { { stat = D.M_BUFF_DURATION, tag = SOUL, value = -2666 } } },
    { id = MARTYR, kind = D.CARD_TALENT, icon = 3,
      triggers = { { on = D.ON_BREAK, buff = PWS, effect = D.EFF_RESET, a = 3 } } },
  }
end)

-- Steps until the kit shield is cast; returns the tick it is up from.
local function untilShield(w, limit)
  while bufRow(w, PWS) == 0 and w.tick < limit do step(w) end
  return w.tick
end

test("kit shield: cast while neither the shield nor its lockout is up, with the lockout on the cast", function()
  local w = run("DEF_KIT")
  idle(w, DUMMY, 20, 0)
  local at = untilShield(w, 50)
  local g = park(w, GRUNT, 10, 0)
  eq(at, 1, "cast on the first tick")
  eq(absorbOf(w, PWS), 150, "150% of U")
  local ws = bufRow(w, WSOUL)
  check(ws > 0, "the lockout landed with it")
  eq(w.buf.endAt[ws], at - 1 + 300, "for 300 ticks")
  -- The grunt hits for 40 every 20 ticks: the fourth hit breaks it.
  local stop = w.tick + 2000
  while bufRow(w, PWS) > 0 do
    check(w.tick < stop, "the shield breaks")
    step(w)
  end
  eq(lost(w), 10, "150 absorbed, then 10 of the fourth hit")
  local broke = w.tick
  check(broke < w.buf.endAt[ws], "broken while the lockout holds")
  while bufRow(w, PWS) == 0 and w.tick < 400 do step(w) end
  eq(w.tick - 1, w.buf.endAt[bufRow(w, WSOUL)] - 300, "recast")
  eq(w.tick - 1, at - 1 + 300, "on the tick the lockout ends")
  check(w.ent.alive[g], "the grunt stands")
end)

test("kit shield: a shield still up holds the cast after the lockout ends", function()
  local w = run("DEF_KIT")
  idle(w, DUMMY, 20, 0)
  local at = untilShield(w, 50)
  w.buf.endAt[bufRow(w, PWS)] = 2000
  for _ = 1, 400 do step(w) end
  eq(bufRow(w, WSOUL), 0, "the lockout ended")
  eq(w.buf.endAt[bufRow(w, PWS)], 2000, "no recast while the shield stands")
  check(w.tick > at + 300, "past the lockout")
end)

test("kit shield: its upgrades burst the whole absorb, shorten the lockout and free a strike on a break", function()
  local w = run("DEF_KIT")
  T.own(w, AEGIS)
  T.own(w, WARDING)
  T.own(w, MARTYR)
  local near = idle(w, DUMMY, 20, 0)
  local far = idle(w, DUMMY, 40, 0)
  local at = untilShield(w, 50)
  local g = park(w, GRUNT, 10, 0)
  local ws = bufRow(w, WSOUL)
  eq(w.buf.endAt[ws] - (at - 1), 220, "the lockout 80 ticks shorter")
  local pen = rowOf(w, 3)
  check(w.abl.acc[pen] > 0, "the free strike cools")
  local burst, last = 0, nil
  local stop = w.tick + 2000
  while bufRow(w, PWS) > 0 do
    check(w.tick < stop, "the shield breaks")
    last = step(w)
    burst = burst + damageTo(last, near, w)
    check(damageTo(last, far, w) == 0, "nothing reaches past 24")
  end
  eq(burst, 150, "the whole absorb, once, to every enemy within 24")
  local areas, shots = {}, {}
  for _, e in ipairs(only(last, "area")) do areas[#areas + 1] = e.b end
  for _, e in ipairs(only(last, "shot")) do shots[#shots + 1] = e.v end
  eq(table.concat(areas, ","), "4", "the burst on the break")
  eq(table.concat(shots, ","), "3", "and the free strike, reset by it, in the same tick's row pass")
  eq(w.ent.maxHp[g] - w.ent.hp[g], 150 + 65, "the attacker takes the burst and the strike")
  eq(w.ctr.value[STORE], 0, "the store released")
  check(w.abl.acc[pen] > 0, "the strike cools again")
  w.ctr.value[STORE] = 77
  while bufRow(w, PWS) == 0 and w.tick < 400 do step(w) end
  eq(w.tick - at, 220, "recast 220 ticks after the first")
  eq(w.ctr.value[STORE], 0, "the cast empties the store")
end)

---------------------------------------------------------------------------
-- Saved state

test("shields and buff stacks: saved, hashed and bounded on restore; content without them saves neither", function()
  local w = run("DEF_KIT")
  idle(w, DUMMY, 20, 0)
  untilShield(w, 50)
  park(w, GRUNT, 10, 0)
  step(w)
  local r = bufRow(w, PWS)
  continues(w, 40, "shielded")
  local h = Sim.hash(w)
  w.buf.absorb[r] = w.buf.absorb[r] + 1
  check(Sim.hash(w) ~= h, "the absorb is hashed")
  w.buf.absorb[r] = D.DAMAGE_CAP
  eq(reason(w), nil, "the damage cap")
  w.buf.absorb[r] = D.DAMAGE_CAP + 1
  eq(reason(w), "snapshot buff absorb out of range", "past the damage cap")
  w.buf.absorb[r] = -1
  eq(reason(w), "snapshot buff absorb out of range", "negative")
  w.buf.absorb[r] = 100
  local ws = bufRow(w, WSOUL)
  w.buf.absorb[ws] = 5
  eq(reason(w), "snapshot buff absorb out of range", "a buff that is no shield")
  w.buf.absorb[ws] = 0
  w.buf.stacks[ws] = 2
  eq(Snapshot.validate(w), "snapshot buff stacks out of range", "a buff that does not stack")
  w.buf.stacks[ws] = 1
  local back = assert(Sim.restore(Sim.snapshot(w)))
  eq(back.buf.absorb[r], 100, "restored")
  eq(back.buf.stacks[ws], 1, "one stack on a used row, unsaved")
  local free = 1
  while w.buf.state[free] ~= 0 do free = free + 1 end
  w.buf.absorb[free] = 1
  eq(Snapshot.validate(w), "snapshot buff out of range", "a free row with an absorb")
  w.buf.absorb[free] = 0
  w.buf.stacks[free] = 1
  eq(Snapshot.validate(w), "snapshot buff out of range", "a free row with a stack")
  w.buf.stacks[free] = 0
  -- Stacks.
  local x = run("DEF_STACKS")
  idle(x, DUMMY, 20, 0)
  Buff.apply(x, buffOf(x, 1))
  Buff.apply(x, buffOf(x, 1))
  local k = bufRow(x, 1)
  continues(x, 20, "stacked")
  h = Sim.hash(x)
  x.buf.stacks[k] = 3
  check(Sim.hash(x) ~= h, "the stacks are hashed")
  eq(reason(x), nil, "3 of 3")
  x.buf.stacks[k] = 4
  eq(reason(x), "snapshot buff stacks out of range", "past the cap")
  x.buf.stacks[k] = 0
  eq(reason(x), "snapshot buff stacks out of range", "a used row with none")
  x.buf.stacks[k] = 2
  -- Content with neither.
  local y = run("DEF_BLOCK")
  park(y, GRUNT, 10, 0)
  Buff.apply(y, buffOf(y, SBLOCK))
  local b = bufRow(y, SBLOCK)
  local h2, snap = Sim.hash(y), Sim.snapshot(y)
  y.buf.stacks[b] = 2
  y.buf.absorb[b] = 7
  eq(Sim.hash(y), h2, "neither is hashed")
  eq(Sim.snapshot(y), snap, "nor saved")
  local yb = assert(Sim.restore(snap))
  eq(yb.buf.stacks[bufRow(yb, SBLOCK)], 1, "a restore gives one stack")
  eq(yb.buf.absorb[bufRow(yb, SBLOCK)], 0, "and no absorb")
end)

---------------------------------------------------------------------------
-- Replays, restores and allocation

-- The fixture's waves against a tower with shields, a stacking buff,
-- block and dodge, damage taken, ranged hit-taken triggers, a health
-- cost, leech and stored power.
sets.DEF_MIX = (function()
  local c = T.deepCopy(ns.Content.fixture)
  c.tower.hp = 100000
  c.buffs = c.buffs or {}
  local nb = #c.buffs
  local SH, ST, LOCK = 501, 502, 503
  c.buffs[nb + 1] = { id = SH, duration = 400, shield = 1, shieldBp = 50, store = 501 }
  c.buffs[nb + 2] = { id = ST, duration = 120, stackCap = 4, mods = { { stat = D.M_BLOCK, value = 1500 },
    { stat = D.M_TAKEN, value = -500 } } }
  c.buffs[nb + 3] = { id = LOCK, duration = 200 }
  c.counters = c.counters or {}
  c.counters[#c.counters + 1] = { id = 501, cap = 1000000, store = 1 }
  local na = #c.abilities
  c.abilities[na + 1] = { id = 501, act = D.ACT_BUFF, cd = 5, school = D.HOLY, buff = SH, power = 8000,
    noBuff = SH, noBuff2 = LOCK }
  c.abilities[na + 2] = { id = 502, act = D.ACT_STRIKE, cd = 37, range = 60, school = D.SHADOW, power = 9000,
    sel = NEAR, leechBp = 3000, hpCostBp = 200, hpCostKill = 1, hpFloorBp = 3000, addCounter = 501 }
  local n = #c.tower.abilities
  c.tower.abilities[n + 1] = 501
  c.tower.abilities[n + 2] = 502
  c.tower.mods = c.tower.mods or {}
  c.tower.mods[#c.tower.mods + 1] = { stat = D.M_DODGE, value = 1500 }
  c.tower.mods[#c.tower.mods + 1] = { stat = D.M_BLOCK, value = 1000 }
  c.tower.triggers = c.tower.triggers or {}
  local tr = c.tower.triggers
  tr[#tr + 1] = { on = D.ON_CAST, ability = 501, effect = D.EFF_BUFF, a = LOCK }
  tr[#tr + 1] = { on = D.ON_BLOCK, effect = D.EFF_BUFF, a = ST }
  tr[#tr + 1] = { on = D.ON_DODGE, chance = 5000, effect = D.EFF_REFLECT, b = 10000 }
  tr[#tr + 1] = { on = D.ON_HIT_TAKEN, ranged = 1, chance = 3000, effect = D.EFF_SHIELD, a = SH, b = 500 }
  return c
end)()

local function play(w, limit, each)
  while w.status == "running" and w.tick < limit do
    Sim.step(w)
    if each then each(w) end
  end
  return w
end

test("tower defence: replays agree and restores continue bit-identically", function()
  local LIMIT = 1100
  local a, b = play(run("DEF_MIX", 5), LIMIT), play(run("DEF_MIX", 5), LIMIT)
  eq(Sim.hash(a), Sim.hash(b), "same seed, same run")
  check(a.status ~= "faulted", "the run stands")
  local seen = T.firedIds(run("DEF_MIX", 5), LIMIT)
  check(seen[501] and seen[502], "both new rows fire")
  local hashes, snaps = {}, {}
  local kinds = {}
  play(run("DEF_MIX", 6), LIMIT, function(w)
    hashes[w.tick] = Sim.hash(w)
    Sim.drainEvents(w, function(kind, _, eb)
      if kind == "absorb" then kinds.absorb = true elseif kind == "avoid" then kinds["avoid" .. eb] = true end
    end)
    if w.tick % 61 == 7 then snaps[#snaps + 1] = Sim.snapshot(w) end
  end)
  check(kinds.absorb and kinds.avoid1 and kinds.avoid2, "absorbs, blocks and dodges happen")
  check(#snaps >= 10, "snapshots: " .. #snaps)
  for _, snap in ipairs(snaps) do
    local w = assert(Sim.restore(snap))
    eq(Sim.snapshot(w), snap, "re-snapshot")
    play(w, math.min(w.tick + 120, LIMIT), function(x) eq(Sim.hash(x), hashes[x.tick], "restored, tick " .. x.tick) end)
  end
end)

test("tower defence: step() allocates nothing at 400 enemies", function()
  local w = run("DEF_MIX", 3)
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

test("tower defence: compile checks", function()
  local function with(f) return base({ button(1), cast(2, 1) }, function(c)
    c.buffs = { { id = 1, duration = 100, shield = 1, shieldBp = 100 } }
    f(c)
  end) end
  local function buff(t) return with(function(c) c.buffs[2] = t; t.id = 2; t.duration = t.duration or 100 end) end
  accepts(buff({ shield = 1, shieldBp = 10000, shieldFill = 1, store = STORE, tags = WARD }), "every shield field")
  rejects(buff({ shieldBp = 100 }), "shield fields need a shield")
  rejects(buff({ shieldFill = 5000 }), "shield fields need a shield")
  rejects(buff({ store = STORE }), "shield fields need a shield")
  rejects(buff({ shield = 1, charges = 2 }), "a shield has no charges and no stacks")
  rejects(buff({ shield = 1, consumeTag = WARD }), "a shield has no charges and no stacks")
  rejects(buff({ shield = 1, stackCap = 2 }), "a shield has no charges and no stacks")
  rejects(buff({ shield = 1, shieldFill = 0 }), "content field shieldFill out of range")
  rejects(buff({ shield = 1, store = 9 }), "content names an unknown counter")
  accepts(buff({ stackCap = 10, mods = { { stat = D.M_DAMAGE, value = 10000 } } }), "100% x 10")
  rejects(buff({ stackCap = 11 }), "content field stackCap out of range")
  rejects(buff({ stackCap = 10, mods = { { stat = D.M_DAMAGE, value = 10001 } } }), "a stacking buff's modifier too large")
  accepts(buff({ charges = 2, spendOn = D.ON_DODGE }), "a dodge spends")
  rejects(buff({ charges = 2, spendOn = D.ON_HIT }), "a buff spends on a block or a dodge")
  rejects(buff({ spendOn = D.ON_BLOCK }), "a buff that spends on an event needs charges")
  -- Modifiers.
  local function mod(m) return with(function(c) c.tower.mods[2] = m end) end
  for _, stat in ipairs({ D.M_TAKEN, D.M_BLOCK, D.M_DODGE }) do
    accepts(mod({ stat = stat, value = -100 }), "stat " .. stat)
    rejects(mod({ stat = stat, value = 100, tag = WARD }), "damage taken, block and dodge have no tag or school")
    rejects(mod({ stat = stat, value = 100, school = D.FIRE }), "damage taken, block and dodge have no tag or school")
  end
  accepts(mod({ stat = D.M_SHIELD, tag = WARD, value = 100 }), "a shield modifier on a tag")
  rejects(mod({ stat = D.M_SHIELD, school = D.FIRE, value = 100 }), "a shield modifier has no school")
  accepts(mod({ stat = D.M_LEECH, tag = WARD, school = D.FIRE, value = 100 }), "a leech modifier on a tag and school")
  rejects(mod({ stat = D.M_TAKEN, value = 100, ctr = STORE }), "only a damage, crit or elite modifier scales with a counter")
  rejects(mod({ stat = D.M_BLOCK, value = 100, mark = 1 }), "a mark modifier is a damage or crit chance modifier")
  -- Abilities.
  local function ab(more, act)
    return with(function(c)
      local a = act or button(3)
      for k, v in pairs(more) do a[k] = v end
      c.abilities[3] = a
      c.tower.abilities[3] = 3
    end)
  end
  accepts(ab({ hpCostBp = 10000, hpCostOf = 1, hpCostKill = 1, hpFloorBp = 10000, leechBp = 10000,
    addCounter = STORE, noBuff2 = 1 }), "every new ability field")
  rejects(ab({ hpCostOf = 1 }), "a health cost's options need a cost")
  rejects(ab({ hpCostKill = 1 }), "a health cost's options need a cost")
  rejects(ab({ hpFloorBp = 100 }), "a health cost's options need a cost")
  rejects(ab({ hpCostBp = 10001 }), "content field hpCostBp out of range")
  rejects(ab({ hpCostBp = 100, hpCostKill = 1 }, { id = 3, act = D.ACT_AREA, cd = 10, radius = 10,
    school = D.FIRE }), "a cost on survival needs a target")
  accepts(ab({ hpCostBp = 100 }, cast(3, 1)), "a cost on a buff act")
  rejects(ab({ leechBp = 100 }, cast(3, 1)), "a leech needs an ability that hits")
  rejects(ab({ addCounter = STORE }, cast(3, 1)), "stored power needs an ability that hits")
  rejects(ab({ addCounter = 9 }), "content names an unknown counter")
  rejects(ab({ noBuff2 = 9 }), "content names an unknown buff")
  rejects(with(function(c)
    c.tower.ultimate = 3
    c.abilities[3] = button(3, { hpCostBp = 100, hpFloorBp = 100 })
  end), "a manual ability has no gate and no fallback")
  accepts(with(function(c)
    c.tower.ultimate = 3
    c.abilities[3] = button(3, { hpCostBp = 100 })
  end), "a health cost on the ultimate")
  -- Statuses.
  local function st(t) return with(function(c) c.statuses[2] = t; t.id = 2; t.duration = 100 end) end
  accepts(st({ period = 10, power = 100, leechBp = 10000 }), "a leeching tick")
  accepts(st({ period = 10, pool = 1, leechBp = 100 }), "a leeching pool")
  rejects(st({ leechBp = 100 }), "a leech needs a status that deals damage")
  -- Triggers.
  local function tr(t) return with(function(c) c.tower.triggers = { t } end) end
  for _, on in ipairs({ D.ON_BREAK, D.ON_BLOCK, D.ON_DODGE }) do
    accepts(tr({ on = on, mark = D.MARK_CASTER, buff = 1, effect = D.EFF_COUNTER, a = TALLY, b = 1 }), "event " .. on)
    accepts(tr({ on = on, effect = D.EFF_ZAP, a = TALLY, b = 1 }), "a zap at the attacker on " .. on)
    rejects(tr({ on = on, ability = 1, effect = D.EFF_COUNTER, a = TALLY, b = 1 }), "this event has no ability to match")
    rejects(tr({ on = on, tag = D.TAG_SPELL, effect = D.EFF_COUNTER, a = TALLY, b = 1 }),
      "this event has no ability to match")
    rejects(tr({ on = on, school = D.FIRE, effect = D.EFF_COUNTER, a = TALLY, b = 1 }),
      "a school filter needs an ability or a status")
    rejects(tr({ on = on, effect = D.EFF_ECHO, a = 1, b = 1 }), "this event has no ability to repeat")
    rejects(tr({ on = on, ranged = 1, effect = D.EFF_COUNTER, a = TALLY, b = 1 }), "only a hit taken comes from range")
  end
  accepts(tr({ on = D.ON_BLOCK, effect = D.EFF_REFLECT, b = 100 }), "a block reflects")
  accepts(tr({ on = D.ON_DODGE, effect = D.EFF_REFLECT, b = 100 }), "a dodge reflects")
  rejects(tr({ on = D.ON_BREAK, effect = D.EFF_REFLECT, b = 100 }),
    "only a hit taken, a block, a dodge or a hit on an ally reflects")
  rejects(with(function(c)
    c.buffs[2] = { id = 2, duration = 10 }
    c.tower.triggers = { { on = D.ON_BREAK, buff = 2, effect = D.EFF_COUNTER, a = TALLY, b = 1 } }
  end), "a break trigger's buff is a shield")
  accepts(tr({ on = D.ON_HIT_TAKEN, buff = 1, effect = D.EFF_COUNTER, a = TALLY, b = 1 }), "a hit taken while a shield is up")
  accepts(tr({ on = D.ON_HIT_TAKEN, ranged = 1, effect = D.EFF_REFLECT, b = 100 }), "a ranged hit taken reflects")
  rejects(tr({ on = D.ON_HIT, ranged = 1, effect = D.EFF_COUNTER, a = TALLY, b = 1 }), "only a hit taken comes from range")
  rejects(tr({ on = D.ON_HIT_TAKEN, ranged = 2, effect = D.EFF_COUNTER, a = TALLY, b = 1 }),
    "content field ranged out of range")
  accepts(tr({ on = D.ON_DEATH, effect = D.EFF_SHIELD, a = 1, b = 1000000 }), "a shield on a death")
  rejects(tr({ on = D.ON_HIT, effect = D.EFF_SHIELD, a = 1 }), "a shield effect needs an amount")
  rejects(tr({ on = D.ON_HIT, effect = D.EFF_SHIELD, a = 9, b = 1 }), "content names an unknown buff")
  rejects(with(function(c)
    c.buffs[2] = { id = 2, duration = 10, shield = 1 }
    c.tower.triggers = { { on = D.ON_HIT, effect = D.EFF_SHIELD, a = 2, b = 1 } }
  end), "a shield effect needs a shield with a cap of its own")
  rejects(with(function(c)
    c.buffs[2] = { id = 2, duration = 10 }
    c.tower.triggers = { { on = D.ON_HIT, effect = D.EFF_SHIELD, a = 2, b = 1 } }
  end), "a shield effect needs a shield with a cap of its own")
  accepts(with(function(c)
    c.buffs[2] = { id = 2, duration = 10, shield = 1, shieldPower = 100 }
    c.tower.triggers = { { on = D.ON_HIT, effect = D.EFF_SHIELD, a = 2, b = 1 } }
  end), "a shield effect on a shield with its own power")
  -- Caps: every way of applying a shield gives it one.
  local function cap(b2, a3, trig)
    return with(function(c)
      b2.id, b2.duration, b2.shield = 2, 10, 1
      c.buffs[2] = b2
      if a3 then
        c.abilities[3] = cast(3, 2, a3)
        c.tower.abilities[3] = 3
      end
      if trig then c.tower.triggers = { { on = D.ON_HIT, effect = D.EFF_BUFF, a = 2 } } end
    end)
  end
  accepts(cap({}, { power = 100 }), "a cap from the act's power")
  accepts(cap({ shieldBp = 1 }, {}, true), "a base share, from an act of no power or a trigger")
  accepts(cap({ shieldPower = 100, shieldRank = 3 }, {}, true), "its own power, ranked by an act")
  rejects(cap({}, {}), "a shield needs a base share, its own power or the act's")
  rejects(cap({}, { power = 100 }, true), "a trigger's shield needs a cap of its own")
  rejects(cap({ shieldPower = 100 }, { power = 100 }), "a shield with its own power takes none from the act")
  rejects(cap({ shieldBp = 1, shieldFill = 9999 }), "a shield's fill share of its cap is nothing")
  rejects(cap({ shieldPower = 1, shieldFill = 9999 }), "a shield's fill share of its cap is nothing")
  rejects(cap({ shieldFill = 99 }, { power = 10000 }), "a shield's fill share of its cap is nothing")
  accepts(cap({ shieldFill = 100 }, { power = 10000 }), "a fill share of 1")
  rejects(cap({ shieldRank = 3 }, { power = 100 }), "a shield's rank needs its own power")
  rejects(cap({ shieldPower = 100, shieldRank = 9 }), "content names an unknown ability")
  rejects(buff({ shieldPower = 100 }), "shield fields need a shield")
  rejects(buff({ shieldRank = 1 }), "shield fields need a shield")
  -- Flags: content without any of it takes none of the new paths.
  local plain = Sim.compile(base({ button(1) }))
  for _, f in ipairs({ "anyShield", "anyBuffStacks", "anyTowerTaken", "anyAvoid", "anyRanged", "anyHpCost",
    "anyLeech", "anyGuard" }) do
    eq(plain[f], 0, f)
  end
end)
