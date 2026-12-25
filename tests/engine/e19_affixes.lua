-- Keystone affixes (rules.affixes and rules.keystoneSteps), the scale kind:
-- a row active from its level up multiplies the health, melee damage and
-- cast power of the regular enemies, or of the elites and bosses, into the
-- keystone's scale. The factors per body kind, the level a row starts at,
-- adds and summons by their own flags, the step a level takes from
-- keystoneSteps, the compile checks, exact restores, and content without
-- affixes scaling as before. Built on small content of its own, registered
-- at load as Content.sets.AF_*.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local World, Int = Sim.World, Sim.Int
local test, eq, check = T.test, T.eq, T.check

local NEAR = { { filter = D.F_ANY, score = D.S_NEAREST } }
local K_WALKER, K_ELITE, K_BOSS, K_CASTER, K_BOSSCALLER, K_BOSSCASTER = 2, 3, 4, 5, 6, 7
local I_WALKER, I_ELITE, I_BOSS, I_CASTER, I_CALLER, I_BOSSCASTER = 1, 2, 3, 4, 5, 6

-- A tower that never falls and never fires, with no armour; enemies of
-- health 1000 and melee damage 100, so that a factor of x% shows whole in
-- the damage; keystoneBp 0, so that the keystone's own scale stays 1.
local function base(affixes, steps)
  return {
    rules = { spawnRadius = 100, armorK = 100, keystoneBp = 0, affixes = affixes, keystoneSteps = steps },
    unit = 100,
    tower = { kind = 1, x = 0, y = 0, radius = 8, hp = 1000000, armor = 0, abilities = { 1 },
      mods = { { stat = D.M_CRIT, value = -500 } } },
    abilities = {
      { id = 1, act = D.ACT_STRIKE, cd = 1000, delay = 100000, range = 90, school = D.FROST, tags = D.TAG_SPELL,
        power = 0, sel = NEAR },
    },
    enemies = {
      { kind = K_WALKER, hp = 1000, armor = 0, radius = 2, speed = 100, damage = 100, cooldown = 20, range = 0 },
      { kind = K_ELITE, hp = 1000, armor = 0, radius = 3, speed = 100, damage = 100, cooldown = 20, range = 0,
        flags = D.FLAG_ELITE },
      { kind = K_BOSS, hp = 1000, armor = 0, radius = 4, speed = 100, damage = 100, cooldown = 20, range = 0,
        flags = D.FLAG_BOSS },
      { kind = K_CASTER, hp = 1000, armor = 0, radius = 3, speed = 100, damage = 100, cooldown = 20, range = 40,
        castKind = D.CAST_BOLT, castTicks = 2, castEvery = 1000, castPower = 100 },
      { kind = K_BOSSCALLER, hp = 1000, armor = 0, radius = 4, speed = 100, damage = 100, cooldown = 20, range = 0,
        flags = D.FLAG_BOSS, castKind = D.CAST_SUMMON, castTicks = 2, castEvery = 1000, castEnemy = K_WALKER,
        castCount = 1 },
      { kind = K_BOSSCASTER, hp = 1000, armor = 0, radius = 4, speed = 100, damage = 100, cooldown = 20, range = 40,
        flags = D.FLAG_BOSS, castKind = D.CAST_BOLT, castTicks = 2, castEvery = 1000, castPower = 100 },
    },
    waves = { { at = 0, groups = { { enemy = K_WALKER, count = 1, every = 10, delay = 0 } } } },
  }
end

local function fortified(from, bp) return { id = 1, kind = D.AFFIX_SCALE, from = from, who = D.AFFIX_REGULAR, hpBp = bp, dmgBp = bp } end
local function tyrannical(from, bp) return { id = 4, kind = D.AFFIX_SCALE, from = from, who = D.AFFIX_BOSSES, hpBp = bp, dmgBp = bp } end

local sets = ns.Content.sets
sets.AF_NONE = base()
-- Fortified at 6 (+4%), Tyrannical at 8 (+10%).
sets.AF_SET = base({ fortified(6, 400), tyrannical(8, 1000) })
-- Health and damage that differ.
sets.AF_SPLIT = base({ { id = 1, kind = D.AFFIX_SCALE, from = 2, who = D.AFFIX_REGULAR, hpBp = 1000, dmgBp = 2500 } })

-- Mortal Wound from 2: 9% a stack, up to 5 stacks, lapsing 30 ticks after the last hit.
local function wound(from) return { id = 2, kind = D.AFFIX_WOUND, from = from, stepBp = 900, stacks = 5, ticks = 30 } end
sets.AF_WOUND = base({ wound(2) })
sets.AF_WOUND.waves = { { at = 0, groups = {} } }
sets.AF_WOUND_DODGE = base({ wound(2) })
sets.AF_WOUND_DODGE.tower.mods[2] = { stat = D.M_DODGE, value = 10000 }

-- Bolstering from 2: +3% a stack, up to 3 stacks, radius 20 units.
sets.AF_BOLSTER = base({ { id = 3, kind = D.AFFIX_BOLSTER, from = 2, bp = 300, stacks = 3, radius = 20 } })
sets.AF_BOLSTER.waves = { { at = 0, groups = {} } }

-- Raging from 2: +40% at or under the low mark (20%).
sets.AF_RAGE = base({ { id = 5, kind = D.AFFIX_RAGE, from = 2, bp = 4000 } })
sets.AF_RAGE.waves = { { at = 0, groups = {} } }
sets.AF_RAGE_BOLSTER = base({ { id = 5, kind = D.AFFIX_RAGE, from = 2, bp = 4000 },
  { id = 3, kind = D.AFFIX_BOLSTER, from = 2, bp = 300, stacks = 3, radius = 20 } })
sets.AF_RAGE_BOLSTER.waves = { { at = 0, groups = {} } }

-- Levels 3 and 5 named in the table; and a level 6 named past the high rule.
sets.AF_STEPS = base(nil, { [3] = 0, [5] = 5000 })
sets.AF_STEPS.rules.keystoneBp = 1000
sets.AF_STEPS2 = base(nil, { [6] = 0 })
sets.AF_STEPS2.rules.keystoneBp, sets.AF_STEPS2.rules.keystoneHighFrom, sets.AF_STEPS2.rules.keystoneHighBp = 1000, 4, 200

local function run(class, k) return Sim.newRun({ seed = 7, keystone = k, class = class }) end

-- A body of spec index i placed on the spawn ring, hp and damage read.
local function body(w, i)
  local s = World.spawnEnemy(w, i, 0)
  return w.ent.maxHp[s], w.ent.damage[s], s
end

test("affixes: content without any scales every body by the keystone alone, as before", function()
  for _, k in ipairs({ 1, 6, 9, 12 }) do
    local w = run("AF_NONE", k)
    eq(w.cache.enemyBp, 10000, "keystoneBp 0: no scale at " .. k)
    eq(w.cache.hpReg .. " " .. w.cache.dmgReg .. " " .. w.cache.hpBig .. " " .. w.cache.dmgBig,
      "10000 10000 10000 10000", "no factor at " .. k)
  end
  local spec = Sim.compile(sets.AF_NONE)
  eq(spec.affixN, 0, "no rows")
  local _, n = Sim.affixesAt(spec, 9)
  eq(n, 0, "none active")
end)

test("affixes: a row is active from its level up, and below it nothing moves", function()
  local spec = Sim.compile(sets.AF_SET)
  local function ids(k)
    local list, n = Sim.affixesAt(spec, k)
    local out = {}
    for i = 1, n do out[i] = list[i].id end
    return table.concat(out, ",")
  end
  eq(ids(5), "", "level 5")
  eq(ids(6), "1", "level 6: Fortified")
  eq(ids(7), "1", "level 7")
  eq(ids(8), "1,4", "level 8: and Tyrannical")
  eq(ids(40), "1,4", "and above")
  local hp, dmg = body(run("AF_SET", 5), I_WALKER)
  eq(hp .. " " .. dmg, "1000 100", "a regular at 5")
  hp, dmg = body(run("AF_SET", 6), I_WALKER)
  eq(hp .. " " .. dmg, "1040 104", "a regular at 6: +4% health and damage")
  hp, dmg = body(run("AF_SET", 6), I_BOSS)
  eq(hp .. " " .. dmg, "1000 100", "a boss at 6: not reached")
  hp, dmg = body(run("AF_SET", 7), I_ELITE)
  eq(hp .. " " .. dmg, "1000 100", "an elite at 7: not reached")
end)

test("affixes: Tyrannical reaches elites and bosses only, and Fortified stands beside it", function()
  local w = run("AF_SET", 8)
  local hp, dmg = body(w, I_WALKER)
  eq(hp .. " " .. dmg, "1040 104", "a regular: Fortified only")
  hp, dmg = body(w, I_ELITE)
  eq(hp .. " " .. dmg, "1100 110", "an elite: +10%")
  hp, dmg = body(w, I_BOSS)
  eq(hp .. " " .. dmg, "1100 110", "a boss: +10%, not both rows")
end)

test("affixes: health and damage take their own bp, and a wave's scale multiplies the folded scale", function()
  local w = run("AF_SPLIT", 2)
  local hp, dmg = body(w, I_WALKER)
  eq(hp .. " " .. dmg, "1100 125", "+10% health, +25% damage")
  local s = World.spawnEnemy(w, I_WALKER, 0, nil, 20000)
  eq(w.ent.maxHp[s] .. " " .. w.ent.damage[s], "2200 250", "a wave of x2")
end)

test("affixes: a summoned add takes its own kind's factor, not its summoner's", function()
  local w = run("AF_SET", 8)
  local caller = World.spawnEnemy(w, I_CALLER, 0)
  w.ent.speed[caller] = 0
  w.ent.dist[caller] = 0
  local before = w.enemyCount
  for _ = 1, 60 do
    Sim.step(w)
    if w.enemyCount > before then break end
  end
  local found = false
  local ent = w.ent
  for i = 1, ent.orderN do
    local s = ent.order[i]
    if ent.alive[s] and ent.team[s] == World.TEAM_ENEMY and ent.spec[s] == I_WALKER and ent.id[s] > ent.id[caller] then
      eq(ent.maxHp[s], 1040, "the add's health: Fortified, not Tyrannical")
      found = true
    end
  end
  check(found, "the caller summoned an add")
end)

test("affixes: a bolt's power takes its caster's factor", function()
  local function bolt(class, k, i)
    local w = run(class, k)
    local c = World.spawnEnemy(w, i, 0, 20 * 256)
    local ent = w.ent
    ent.speed[c] = 0
    local t = w.towerSlot
    local hp = ent.hp[t]
    for _ = 1, 40 do
      Sim.step(w)
      if ent.hp[t] < hp then break end
    end
    return hp - ent.hp[t]
  end
  eq(bolt("AF_SET", 5, I_CASTER), 100, "a caster at 5: its power")
  eq(bolt("AF_SET", 8, I_CASTER), 104, "a caster at 8: Fortified")
  eq(bolt("AF_SET", 8, I_BOSSCASTER), 110, "a boss caster at 8: Tyrannical")
end)

test("affixes: a restore keeps the factors and the same world", function()
  local w = run("AF_SET", 8)
  body(w, I_BOSS)
  Sim.step(w)
  local r = assert(Sim.restore(Sim.snapshot(w)))
  eq(r.cache.hpReg .. " " .. r.cache.dmgBig, "10400 11000", "the folded scales")
  eq(Sim.snapshot(r), Sim.snapshot(w), "and the same world")
end)

test("affixes: a level named in keystoneSteps takes that step, others the rule", function()
  local function scale(k) return run("AF_STEPS", k).cache.enemyBp end
  eq(scale(2), 11000, "level 2: the rule")
  eq(scale(3), 11000, "level 3: a step of 0")
  eq(scale(4), 12100, "level 4: the rule again")
  eq(scale(5), 18150, "level 5: 50%")
  eq(run("AF_STEPS2", 5).cache.enemyBp, 13576, "level 5: the high rule")
  eq(run("AF_STEPS2", 6).cache.enemyBp, 13576, "level 6: 0, in place of the high rule")
  eq(run("AF_STEPS2", 7).cache.enemyBp, 13847, "level 7: the high rule resumes")
end)

local function compileError(c)
  local ok, err = pcall(Sim.compile, c)
  if ok then return nil end
  return err
end

test("affixes: the compile checks refuse a bad row, two rows of one kind and target, and a bad step", function()
  local function with(rows, steps) return base(rows, steps) end
  check(compileError(with({ fortified(6, 400), tyrannical(8, 1000) })) == nil, "Fortified and Tyrannical compile together")
  local function badRow(mutate)
    local row = fortified(6, 400)
    mutate(row)
    return compileError(with({ row }))
  end
  eq(badRow(function(r) r.from = 0 end), "content field from out of range", "from 0")
  eq(badRow(function(r) r.from = D.KEYSTONE_MAX + 1 end), "content field from out of range", "from too high")
  eq(badRow(function(r) r.hpBp = 10001 end), "content field hpBp out of range", "hpBp over 10000")
  eq(badRow(function(r) r.dmgBp = -1 end), "content field dmgBp out of range", "dmgBp negative")
  eq(badRow(function(r) r.dmgBp = nil end), "content field dmgBp out of range", "dmgBp missing")
  eq(badRow(function(r) r.who = 3 end), "content field who out of range", "who unknown")
  eq(badRow(function(r) r.who = nil end), "content field who out of range", "who missing")
  eq(badRow(function(r) r.kind = 0 end), "content field kind out of range", "kind 0")
  eq(badRow(function(r) r.kind = 9 end), "content field kind out of range", "a kind not built")
  eq(badRow(function(r) r.id = 0 end), "content field id out of range", "id 0")
  eq(badRow(function(r) r.id = D.AFFIX_MAX + 1 end), "content field id out of range", "id over the bound")
  eq(compileError(with({ fortified(6, 400), { id = 2, kind = D.AFFIX_SCALE, from = 7, who = D.AFFIX_REGULAR, hpBp = 1, dmgBp = 1 } })),
    "two affixes of one kind and target", "two scale rows on the regulars")
  eq(compileError(with({ fortified(6, 400), fortified(7, 400) })), "duplicate affix id", "one id twice")
  local many = {}
  for i = 1, D.AFFIX_MAX + 1 do many[i] = fortified(6, 1) end
  eq(compileError(with(many)), "too many affixes", "past the bound")
  eq(compileError(with(nil, { [1] = 0 })), "keystoneSteps level out of range", "level 1 has no step")
  eq(compileError(with(nil, { [D.KEYSTONE_MAX + 1] = 0 })), "keystoneSteps level out of range", "level past the maximum")
  eq(compileError(with(nil, { [3] = 10001 })), "content field 3 out of range", "a step over 10000")
  eq(compileError(with(nil, { [3] = -1 })), "content field 3 out of range", "a negative step")
  check(tostring(compileError(with(nil, { [3] = 1.5 }))):find("non-integer", 1, true), "a fractional step")
  check(tostring(compileError(with(nil, { [2.5] = 0 }))):find("non-integer", 1, true), "a fractional level")
  check(compileError(with(nil, {})) == nil, "an empty table of steps compiles")
end)

test("affixes: the rows and steps are part of the content hash", function()
  local h = Sim.contentHash
  check(h(sets.AF_NONE) ~= h(sets.AF_SET), "rows change the hash")
  check(h(base({ fortified(6, 400) })) ~= h(base({ fortified(6, 500) })), "a size changes it")
  check(h(base(nil, { [6] = 0 })) ~= h(base()), "steps change it")
  eq(h(base({ fortified(6, 400) })), h(base({ fortified(6, 400) })), "the same rows, the same hash")
end)

-- A walker or a caster on the tower, its first attack landing within the
-- cooldown; the tower's stacks after n ticks.
local function woundAfter(class, i, n)
  local w = run(class, 2)
  local s = World.spawnEnemy(w, i, 0)
  w.ent.speed[s] = 0
  if i == I_WALKER then w.ent.dist[s] = 0 else w.ent.dist[s] = 20 * 256 end
  for _ = 1, n do Sim.step(w) end
  return w
end

test("wound: each melee hit the tower takes adds a stack, up to the row's most", function()
  local w = run("AF_WOUND", 2)
  local s = World.spawnEnemy(w, I_WALKER, 0)
  w.ent.speed[s], w.ent.dist[s] = 0, 0
  local seen, last = {}, 0
  for _ = 1, 200 do
    Sim.step(w)
    local n = Sim.woundStacks(w)
    if n ~= last then seen[#seen + 1] = n last = n end
  end
  eq(table.concat(seen, ","), "1,2,3,4,5", "one stack a hit, none past the most")
end)

test("wound: a dodged hit and a ranged hit add no stack, and a keystone below the row has none", function()
  local dodged, hit = woundAfter("AF_WOUND_DODGE", I_WALKER, 70), woundAfter("AF_WOUND", I_WALKER, 70)
  -- Four attacks land on the tower in 70 ticks; at the dodge cap of 75% this seed dodges all four.
  eq(hit.woundN, 4, "four hits, four stacks")
  eq(dodged.ent.hp[dodged.towerSlot], dodged.ent.maxHp[dodged.towerSlot], "all four dodged")
  eq(dodged.woundN, 0, "a dodge adds no stack")
  local caster = woundAfter("AF_WOUND", I_CASTER, 100)
  check(caster.ent.hp[caster.towerSlot] < caster.ent.maxHp[caster.towerSlot], "the bolt landed")
  eq(caster.woundN, 0, "a bolt")
  local w = Sim.newRun({ seed = 7, keystone = 1, class = "AF_WOUND" })
  eq(w.cache.woundMax, 0, "below the row's level the world has no wound")
end)

test("wound: the stacks lapse ticks after the last hit, and heal then in full", function()
  local w = woundAfter("AF_WOUND", I_WALKER, 25)
  check(Sim.woundStacks(w) > 0, "stacks under attack")
  local t = w.towerSlot
  for i = 1, w.ent.orderN do
    local s = w.ent.order[i]
    if w.ent.team[s] == World.TEAM_ENEMY then w.ent.speed[s] = 0 w.ent.damage[s] = 0 end
  end
  local until_ = w.woundUntil
  w.woundN = 4
  w.woundUntil = w.tick + 30
  w.ent.hp[t] = 1000
  Sim.Effect.healTower(w, 1000)
  eq(w.ent.hp[t], 1000 + 640, "4 stacks cut 36%")
  w.tick = w.woundUntil
  eq(Sim.woundStacks(w), 0, "lapsed")
  w.ent.hp[t] = 1000
  Sim.Effect.healTower(w, 1000)
  eq(w.ent.hp[t], 2000, "full heal once lapsed")
  eq(w.woundN, 0, "and the count cleared")
  check(until_ > 0, "the hits had set a lapse")
end)

test("wound: the cut carries the part of a point it leaves over", function()
  local w = run("AF_WOUND", 2)
  local t = w.towerSlot
  w.woundN, w.woundUntil = 5, w.tick + 1000
  w.ent.hp[t] = 1000
  local got = {}
  for i = 1, 3 do
    local before = w.ent.hp[t]
    Sim.Effect.healTower(w, 3)
    got[i] = w.ent.hp[t] - before
  end
  eq(table.concat(got, ","), "1,2,1", "55% of 3 three times: 1, 2, 1 with the carry")
  eq(w.woundCarry, 9500, "the remainder")
end)

test("wound: a restore keeps the stacks and refuses ones the content cannot have", function()
  local w = run("AF_WOUND", 2)
  w.woundN, w.woundUntil, w.woundCarry = 3, w.tick + 20, 1234
  local r = assert(Sim.restore(Sim.snapshot(w)))
  eq(r.woundN .. " " .. r.woundUntil .. " " .. r.woundCarry, "3 20 1234", "kept")
  eq(Sim.snapshot(r), Sim.snapshot(w), "the same world")
  w.woundN = 6
  local bad, err = Sim.restore(Sim.snapshot(w))
  eq(bad, nil, "more stacks than the row's most")
  eq(err, "snapshot wound out of range", "named")
end)

test("wound: the compile checks refuse a row that cuts more than all healing or has no stacks", function()
  local function bad(mutate)
    local row = wound(2)
    mutate(row)
    return compileError(base({ row }))
  end
  eq(bad(function(r) r.stepBp = 2100 end), "wound cuts more than all healing", "21% x 5 stacks is over all")
  eq(bad(function(r) r.stacks = 0 end), "content field stacks out of range", "no stacks")
  eq(bad(function(r) r.ticks = 0 end), "content field ticks out of range", "no time")
  eq(bad(function(r) r.stepBp = nil end), "content field stepBp out of range", "no step")
  eq(compileError(base({ wound(2), { id = 3, kind = D.AFFIX_WOUND, from = 3, stepBp = 1, stacks = 1, ticks = 1 } })),
    "two affixes of one kind and target", "two wounds")
end)

test("wound: a save of the earlier format is refused, as the stacks it lacks change the world", function()
  local w = run("AF_WOUND", 2)
  w.header.fmt = Sim.FMT - 1
  local bad, err = Sim.restore(Sim.snapshot(w))
  eq(bad, nil, "refused")
  eq(err, "unsupported snapshot format", "named")
end)

-- Bodies of spec index i standing still on the ring at the rays dirs (4 rays
-- are about 10 units apart there, 40 about 98), then the world.
local function pack(class, i, dirs)
  local w = run(class, 2)
  local slots = {}
  for k, dir in ipairs(dirs) do
    local s = World.spawnEnemy(w, i, dir)
    w.ent.speed[s] = 0
    slots[k] = s
  end
  return w, slots
end

local function kill(w, s) Sim.Effect.hurt(w, w.towerSlot, s, 1000000, 0) end

test("bolster: a regular enemy killed by a hit gives one stack to each regular within the radius, and its health and hit grow", function()
  local w, s = pack("AF_BOLSTER", I_WALKER, { 0, 4, 8, 40 })
  kill(w, s[1])
  Sim.step(w)
  local ent = w.ent
  eq(ent.bolster[s[2]] .. " " .. ent.bolster[s[3]] .. " " .. ent.bolster[s[4]], "1 1 0", "10 and 20 units away rallied, 98 not")
  eq(ent.maxHp[s[2]] .. " " .. ent.hp[s[2]], "1030 1030", "+3% health, in both")
  eq(ent.maxHp[s[4]], 1000, "the far one untouched")
end)

test("bolster: the stacks stop at the row's most, and a killed body rallies once", function()
  local w, s = pack("AF_BOLSTER", I_WALKER, { 0, 1, 2, 3, 4, 5, 6 })
  for k = 1, 5 do
    kill(w, s[k])
    Sim.step(w)
  end
  eq(w.ent.bolster[s[6]] .. " " .. w.ent.bolster[s[7]], "3 3", "five kills, three stacks at most")
  eq(w.ent.maxHp[s[6]], 1000 + 30 + 30 + 31, "each stack on the grown health")
end)

test("bolster: elites and bosses neither give nor take, and a pack killed in one tick rallies no one", function()
  local w = run("AF_BOLSTER", 2)
  local walkers, big = {}, {}
  for k, dir in ipairs({ 0, 2 }) do walkers[k] = World.spawnEnemy(w, I_WALKER, dir) end
  big[1] = World.spawnEnemy(w, I_ELITE, 1)
  big[2] = World.spawnEnemy(w, I_BOSS, 3)
  for _, s in ipairs({ walkers[1], walkers[2], big[1], big[2] }) do w.ent.speed[s] = 0 end
  kill(w, big[1])
  Sim.step(w)
  eq(w.ent.bolster[walkers[1]] .. w.ent.bolster[walkers[2]], "00", "an elite's death rallies no one")
  kill(w, walkers[1])
  Sim.step(w)
  eq(w.ent.bolster[big[2]], 0, "a boss takes none")
  eq(w.ent.bolster[walkers[2]], 1, "a regular does")
  local w2, s2 = pack("AF_BOLSTER", I_WALKER, { 0, 2, 4 })
  kill(w2, s2[1])
  kill(w2, s2[2])
  Sim.step(w2)
  eq(w2.ent.bolster[s2[3]], 2, "the survivor takes one for each of the two that fell")
end)

test("bolster: a body that explodes rallies no one", function()
  local w, s = pack("AF_BOLSTER", I_WALKER, { 0, 4 })
  Sim.Effect.explode(w, s[1])
  Sim.step(w)
  eq(w.ent.bolster[s[2]], 0, "a fuse's own death")
end)

test("bolster: a hit grows with the stacks by the fraction-by-id rule, and a reused slot starts clean", function()
  local w, s = pack("AF_BOLSTER", I_WALKER, { 0, 4 })
  kill(w, s[1])
  Sim.step(w)
  local victim = s[2]
  w.ent.speed[victim] = 100
  w.ent.dist[victim] = 0
  local t = w.towerSlot
  local before = w.ent.hp[t]
  for _ = 1, 25 do
    Sim.step(w)
    if w.ent.hp[t] < before then break end
  end
  eq(before - w.ent.hp[t], 103, "100 x 1.03")
  kill(w, victim)
  Sim.step(w)
  local fresh = World.spawnEnemy(w, I_WALKER, 10)
  eq(w.ent.bolster[fresh], 0, "a new body takes no stacks of the one before it")
end)

test("bolster: a restore keeps the stacks and refuses ones the content cannot have", function()
  local w, s = pack("AF_BOLSTER", I_WALKER, { 0, 4, 8 })
  kill(w, s[1])
  Sim.step(w)
  local r = assert(Sim.restore(Sim.snapshot(w)))
  eq(r.ent.bolster[s[2]] .. r.ent.bolster[s[3]], "11", "kept")
  eq(Sim.snapshot(r), Sim.snapshot(w), "the same world")
  w.ent.bolster[s[2]] = 4
  local bad, err = Sim.restore(Sim.snapshot(w))
  eq(bad, nil, "more stacks than the row's most")
  eq(err, "snapshot bolster out of range", "named")
  local none = Sim.newRun({ seed = 7, keystone = 1, class = "AF_BOLSTER" })
  none.ent.bolster[1] = 1
  eq((Sim.restore(Sim.snapshot(none))), nil, "a stack where the level has no affix")
end)

test("bolster: the compile checks refuse a bad row", function()
  local function bad(mutate)
    local row = { id = 3, kind = D.AFFIX_BOLSTER, from = 2, bp = 300, stacks = 3, radius = 20 }
    mutate(row)
    return compileError(base({ row }))
  end
  eq(bad(function(r) r.bp = 0 end), "content field bp out of range", "no bp")
  eq(bad(function(r) r.stacks = 11 end), "content field stacks out of range", "stacks over 10")
  eq(bad(function(r) r.radius = 141 end), "content field radius out of range", "radius too wide")
  eq(bad(function(r) r.radius = nil end), "content field radius out of range", "no radius")
end)

test("boss alone: a keystone argument measures at that level and says its references are the keystone 5 ones", function()
  local Balance = T.Balance
  local function header(level)
    Balance.bossKeystone = level
    local out = {}
    local ok, err = pcall(Balance.bossAloneReport, Sim, ns.Content, {}, function() return {} end, 1, false,
      function(s) out[#out + 1] = s end)
    Balance.bossKeystone = nil
    check(ok, tostring(err))
    return table.concat(out):match("^[^\n]*")
  end
  eq(header(nil), "keystone 5, no affix; each end boss's reference is its pinned median, past x1.5 reported", "as before")
  eq(header(8),
    "keystone 8 with its affixes; the references below are the keystone 5 medians, shown for comparison, past x1.5 reported",
    "at 8")
  local p = io.popen("cd '" .. T.root:gsub("'", "'\\''") .. "' && " .. T.LUA .. " tools/bossalone.lua SHAMAN 1 keystone=0 2>&1")
  local out = p:read("*a")
  p:close()
  check(out:find("keystone=N", 1, true) and not out:find("with its affixes", 1, true), "level 0 is refused: " .. out)
end)

-- What the first hit or bolt of an enemy of spec index i, left at hp, takes
-- off the tower.
local function firstHit(class, i, hp, stacks)
  local w = run(class, 2)
  local caster = i == I_CASTER or i == I_BOSSCASTER
  local s = World.spawnEnemy(w, i, 0, caster and 20 * 256 or nil)
  local ent = w.ent
  ent.speed[s] = 0
  if not caster then ent.dist[s] = 0 end
  -- A caster's plain attack deals nothing, so only its bolt takes health.
  if i == I_CASTER or i == I_BOSSCASTER then ent.damage[s], ent.castCd[s] = 0, 0 end
  if hp then ent.hp[s] = hp end
  if stacks then ent.bolster[s] = stacks end
  local t = w.towerSlot
  local before = ent.hp[t]
  for _ = 1, 100 do
    Sim.step(w)
    if ent.hp[t] < before then break end
  end
  return before - ent.hp[t]
end

test("rage: a regular or elite enemy at or under the low mark hits and bolts 40% harder, an end boss never", function()
  eq(firstHit("AF_RAGE", I_WALKER, 1000), 100, "above the mark")
  eq(firstHit("AF_RAGE", I_WALKER, 201), 100, "one point above 20%")
  eq(firstHit("AF_RAGE", I_WALKER, 200), 140, "at 20%")
  eq(firstHit("AF_RAGE", I_WALKER, 1), 140, "near death")
  eq(firstHit("AF_RAGE", I_ELITE, 100), 140, "an elite")
  eq(firstHit("AF_RAGE", I_BOSS, 100), 100, "a boss is spared")
  eq(firstHit("AF_RAGE", I_CASTER, 1000), 100, "a bolt above the mark")
  eq(firstHit("AF_RAGE", I_CASTER, 100), 140, "a bolt under it")
  eq(firstHit("AF_RAGE", I_BOSSCASTER, 100), 100, "a boss's bolt is spared")
  eq(firstHit("AF_NONE", I_WALKER, 100), 100, "no affix, no rage")
end)

test("rage: with Battle Shout the factors multiply in one product before the share of a point", function()
  -- 100 x 1.03 x 1.40 = 144.2: 144, and one point more for the share of bodies the 0.2 names.
  local hits = {}
  for k = 1, 8 do
    local w = run("AF_RAGE_BOLSTER", 2)
    local s = World.spawnEnemy(w, I_WALKER, 0)
    w.ent.speed[s], w.ent.dist[s], w.ent.hp[s], w.ent.bolster[s] = 0, 0, 100, 1
    local t, before = w.towerSlot, w.ent.hp[w.towerSlot]
    for _ = 1, 25 do
      Sim.step(w)
      if w.ent.hp[t] < before then break end
    end
    hits[#hits + 1] = before - w.ent.hp[t]
  end
  for _, h in ipairs(hits) do check(h == 144 or h == 145, "a hit of 144 or 145, got " .. h) end
  eq(firstHit("AF_RAGE_BOLSTER", I_WALKER, 1000, 0), 100, "neither")
  eq(firstHit("AF_RAGE_BOLSTER", I_WALKER, 1000, 3), 109, "three stacks alone: 109")
end)

test("rage: the compile check refuses a row with no bp", function()
  eq(compileError(base({ { id = 5, kind = D.AFFIX_RAGE, from = 2, bp = 0 } })), "content field bp out of range", "bp 0")
  eq(compileError(base({ { id = 5, kind = D.AFFIX_RAGE, from = 2, bp = 4000 } })), nil, "a good row")
end)
