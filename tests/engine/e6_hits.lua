-- Hit modifiers: damage and crit chance against marked targets, counted
-- once or per stack, Armor penetration from modifiers, the ability and
-- the target's debuffs, crit and elite bonuses on an ability, a sure crit
-- against a mark, and the target cap modifier. Built on small content of
-- its own, registered at load as Content.sets.HIT_*.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local World, Effect, Mods, Rng = Sim.World, Sim.Effect, Sim.Mods, Sim.Rng
local test, eq, check = T.test, T.eq, T.check

local NEAR = { { filter = D.F_ANY, score = D.S_NEAREST } }
local GRUNT, ARMORED, ELITE, UNDEAD = 1, 2, 3, 4
local BLEED, POISON = 4, 8
-- Status ids.
local BLEEDING, POISONED, DOT, SUNDER = 1, 2, 3, 4

-- A tower that never falls, enemies that deal no damage and a single wave
-- far away: tests park the enemies they need. No crits. extra(c) adjusts
-- the content.
local function base(abilities, extra)
  local c = {
    rules = { spawnRadius = 100, armorK = 100 },
    unit = 100,
    tower = { kind = 1, x = 0, y = 0, radius = 8, hp = 1000000, armor = 0, abilities = {},
      mods = { { stat = D.M_CRIT, value = -500 } } },
    abilities = {},
    statuses = {
      { id = BLEEDING, duration = 400, mark = BLEED },
      { id = POISONED, duration = 400, period = 10, power = 1000, school = D.NATURE, stackCap = 10, mark = POISON },
      { id = DOT, duration = 400, period = 10, power = 1000, school = D.NATURE },
      { id = SUNDER, duration = 400, armorDown = 2000, stackCap = 5 },
    },
    enemies = {
      { kind = 2, hp = 1000000, armor = 0, radius = 2, speed = 100, damage = 0, cooldown = 20, range = 0 },
      { kind = 3, hp = 1000000, armor = 100, radius = 2, speed = 100, damage = 0, cooldown = 20, range = 0 },
      { kind = 4, hp = 1000000, armor = 0, radius = 2, speed = 100, damage = 0, cooldown = 20, range = 0, flags = 1 },
      { kind = 5, hp = 1000000, armor = 0, radius = 2, speed = 100, damage = 0, cooldown = 20, range = 0,
        creature = D.CREATURE_UNDEAD },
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

-- A row that fires only when a test readies it: a strike of range 60 at
-- the nearest enemy, power 100% unless given.
local function button(id, more)
  local a = { id = id, act = D.ACT_STRIKE, cd = 1000, delay = 100000, range = 60, school = D.NATURE,
    tags = D.TAG_SPELL, power = 10000, sel = NEAR }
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

-- Steps once; returns the keep-side hits as { target id, damage, crit }.
local function step(w)
  Sim.drainEvents(w, function() end)
  Sim.step(w)
  local hits = {}
  local tower = w.ent.id[w.towerSlot]
  Sim.drainEvents(w, function(kind, a, b, x, y, v)
    if kind == "hit" and b ~= tower then hits[#hits + 1] = { b, math.floor(v / 2), v % 2 } end
  end)
  return hits
end

local function press(w, id)
  w.abl.acc[T.ownedRow(w, id, w.towerSlot)] = 0
  return step(w)
end

local function damageTo(hits, s, w)
  local id, total = w.ent.id[s], 0
  for _, h in ipairs(hits) do
    if h[1] == id then total = total + h[2] end
  end
  return total
end

-- The damage the next press of button id deals to the only enemy s.
local function hitOn(w, id, s)
  return damageTo(press(w, id), s, w)
end

local function put(w, s, id, value, stacks)
  return Effect.applyStatus(w, s, w.spec.statusIndex[id], value or 0, 400, stacks)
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

---------------------------------------------------------------------------
-- Modifiers against marked targets

-- One button per school, each with its own marked modifier: Nature +20%
-- against a bleed and +5% per poison stack (at most 6, perStack); Fire +10% against
-- a low-health target; Frost +30% against a held one; Holy +50% against
-- the unholy; Arcane +100% crit chance against a stunned one. A talent
-- card adds +10% Shadow against a bleed per pick.
sets.HIT_MARKS = base({
  button(1),
  button(2, { school = D.FIRE }),
  button(3, { school = D.FROST }),
  button(4, { school = D.HOLY }),
  button(5, { school = D.ARCANE }),
  button(6, { school = D.SHADOW }),
  button(7, { power = 0, status = DOT }),
}, function(c)
  local m = c.tower.mods
  m[2] = { stat = D.M_DAMAGE, school = D.NATURE, mark = BLEED, value = 2000 }
  m[3] = { stat = D.M_DAMAGE, school = D.NATURE, mark = POISON, each = 6, perStack = 1, value = 500 }
  m[4] = { stat = D.M_DAMAGE, school = D.FIRE, mark = D.MARK_LOW, value = 1000 }
  m[5] = { stat = D.M_DAMAGE, school = D.FROST, mark = D.MARK_HELD, value = 3000 }
  m[6] = { stat = D.M_DAMAGE, school = D.HOLY, mark = D.MARK_UNHOLY, value = 5000 }
  m[7] = { stat = D.M_CRIT, school = D.ARCANE, mark = D.MARK_STUNNED, value = 10000 }
  c.cards = { { id = 9001, kind = D.CARD_TALENT, icon = 1, maxPicks = 3,
    mods = { { stat = D.M_DAMAGE, school = D.SHADOW, mark = BLEED, value = 1000 } } } }
end)

test("mark modifiers: a bleed's +20%, only against the marked", function()
  local w = run("HIT_MARKS")
  eq(w.spec.anyMarkMod, 1, "the content has mark modifiers")
  eq(w.spec.markModN, 7, "seven of them")
  local s = park(w, GRUNT, 30, 0)
  eq(hitOn(w, 1, s), 100, "unmarked")
  put(w, s, BLEEDING)
  eq(hitOn(w, 1, s), 120, "against the bleed")
  eq(hitOn(w, 2, s), 100, "a Fire hit takes no Nature modifier")
  eq(w.cache.mmods.n, 6, "six rows with no talent picked")
  eq(Mods.sum(w, D.M_DAMAGE, D.TAG_SPELL, D.NATURE), 0, "no damage sum sees a mark row")
  eq(Mods.sum(w, D.M_CRIT, D.TAG_SPELL, D.ARCANE), -500, "nor a crit sum")
end)

test("mark modifiers: counted per stack up to each", function()
  local w = run("HIT_MARKS")
  local s = park(w, GRUNT, 30, 0)
  put(w, s, POISONED, 0, 1)
  eq(hitOn(w, 1, s), 105, "one stack")
  put(w, s, POISONED, 0, 3)
  eq(hitOn(w, 1, s), 120, "four stacks")
  put(w, s, POISONED, 0, 6)
  eq(w.st.stacks[(s - 1) * World.STATUS_SLOTS + 1], 10, "ten stacks")
  eq(hitOn(w, 1, s), 130, "at most six counted")
  put(w, s, BLEEDING)
  eq(hitOn(w, 1, s), 150, "with the bleed's")
end)

-- Fire Power: +3% Fire damage per Fire effect on the target, at most
-- +12%, counted per entry; Winter's Chill: +10% Frost per stack of its
-- status, at most 5, counted per stack. Vulnerability stacks to 5 and
-- carries the Fire mark, as do three burns; Chill stacks to 5.
local FIREM, CHILLM = 16, 32
sets.HIT_ENTRIES = base({
  button(1, { school = D.FIRE }),
  button(2, { school = D.FROST }),
}, function(c)
  c.statuses[5] = { id = 5, duration = 400, stackCap = 5, mark = FIREM }
  for i = 1, 3 do c.statuses[5 + i] = { id = 5 + i, duration = 400, period = 100, power = 100, mark = FIREM } end
  c.statuses[9] = { id = 9, duration = 400, stackCap = 5, mark = CHILLM }
  c.tower.mods[2] = { stat = D.M_DAMAGE, school = D.FIRE, mark = FIREM, each = 4, value = 300 }
  c.tower.mods[3] = { stat = D.M_DAMAGE, school = D.FROST, mark = CHILLM, each = 5, perStack = 1, value = 1000 }
end)

test("mark modifiers: each counts entries; perStack counts their stacks", function()
  local w = run("HIT_ENTRIES")
  local s = park(w, GRUNT, 30, 0)
  put(w, s, 5, 0, 5)
  eq(hitOn(w, 1, s), 103, "a vulnerability at five stacks is one Fire effect")
  put(w, s, 6)
  eq(hitOn(w, 1, s), 106, "two Fire effects")
  put(w, s, 7)
  put(w, s, 8)
  eq(hitOn(w, 1, s), 112, "four: the most counted")
  eq(select(2, Sim.Target.markCount(w, s, FIREM)), 8, "eight stacks among those four entries")
  put(w, s, 9, 0, 3)
  eq(hitOn(w, 2, s), 130, "Chill: three stacks")
  put(w, s, 9, 0, 4)
  eq(hitOn(w, 2, s), 150, "at most five")
end)

test("mark modifiers: against low health, held, unholy, and crit chance against stunned", function()
  local w = run("HIT_MARKS")
  local s = park(w, GRUNT, 30, 0, 1000000)
  eq(hitOn(w, 2, s), 100, "full health")
  w.ent.hp[s] = 200000
  eq(hitOn(w, 2, s), 110, "low health")
  eq(hitOn(w, 3, s), 100, "free")
  w.ent.rootUntil[s] = w.tick + 50
  eq(hitOn(w, 3, s), 130, "rooted")
  w.ent.rootUntil[s] = 0
  w.ent.stunUntil[s] = w.tick + 50
  eq(hitOn(w, 3, s), 130, "stunned is held too")
  local hits = press(w, 5)
  eq(hits[1][3], 1, "a sure crit against the stunned")
  eq(hits[1][2], 150, "at the crit multiplier")
  w.ent.stunUntil[s] = 0
  hits = press(w, 5)
  eq(hits[1][3], 0, "no crit otherwise")
  eq(hitOn(w, 4, s), 100, "a living target")
  local u = park(w, UNDEAD, 20, 0)
  eq(hitOn(w, 4, u), 150, "the unholy")
end)

test("mark modifiers: a damage-over-time tick takes none", function()
  local w = run("HIT_MARKS")
  local s = park(w, GRUNT, 30, 0)
  put(w, s, BLEEDING)
  press(w, 7)
  local ticks = 0
  for _ = 1, 12 do ticks = ticks + damageTo(step(w), s, w) end
  eq(ticks, 10, "the tick is plain")
end)

test("mark modifiers: a card's value counts once per pick", function()
  local w = run("HIT_MARKS")
  local s = park(w, GRUNT, 30, 0)
  put(w, s, BLEEDING)
  eq(hitOn(w, 6, s), 100, "not picked")
  w.card.picks[1] = 2
  Mods.rebuild(w)
  eq(w.cache.mmods.n, 7, "the card's row")
  eq(hitOn(w, 6, s), 120, "two picks: +20%")
end)

---------------------------------------------------------------------------
-- Armor penetration

-- Modifiers ignore 30% of Armor; button 2 pierces 40% more; button 3
-- applies a Sunder stack (20% of Armor per stack); button 4 a DoT.
sets.HIT_PEN = base({
  button(1, { school = D.FIRE }),
  button(2, { school = D.FIRE, pierceBp = 4000 }),
  button(3, { power = 0, status = SUNDER, stacks = 1 }),
  button(4, { power = 0, status = DOT }),
}, function(c)
  c.tower.mods[2] = { stat = D.M_ARMOR_PEN, school = D.FIRE, value = 3000 }
end)

test("penetration: modifiers, the ability and the debuff summed, at most all of the Armor", function()
  local w = run("HIT_PEN")
  eq(w.spec.anyPen, 1, "the content penetrates")
  local s = park(w, ARMORED, 30, 0)
  local function at(armor) return Effect.reduce(100, armor, 100) end
  eq(hitOn(w, 1, s), at(70), "30% of the Armor ignored")
  eq(hitOn(w, 2, s), at(30), "and 40% more pierced")
  press(w, 3)
  eq(hitOn(w, 1, s), at(50), "with one Sunder stack")
  press(w, 3)
  eq(hitOn(w, 2, s), 100, "110% in all: no Armor")
  -- A tick ignores only the debuff's share.
  press(w, 4)
  local tick = 0
  for _ = 1, 12 do tick = tick + damageTo(step(w), s, w) end
  eq(tick, Effect.reduce(10, 60, 100), "two stacks: 40% of the Armor gone")
  eq(Effect.armorAfter(w, s, 20000), 0, "at most all of it")
  eq(Effect.armorAfter(w, s, 0), 100, "none")
end)

---------------------------------------------------------------------------
-- Crit and elite bonuses, sure crits

-- Button 1 has +100% crit chance; button 2 +50% damage against elites;
-- button 3 +20% crit chance and a sure crit against a bleed; button 4
-- applies the bleed.
sets.HIT_CRIT = base({
  button(1, { critBp = 10000 }),
  button(2, { eliteBp = 5000 }),
  button(3, { critBp = 2000, critMark = BLEED }),
  button(4, { power = 0, status = BLEEDING }),
  button(5),
})

local function critState(w)
  local off = (w.cache.hCrit - 1) * 6
  local out = {}
  for i = 1, 6 do out[i] = w.rng.s[off + i] end
  return table.concat(out, ",")
end

test("crit bonuses: an ability's crit chance and elite damage", function()
  local w = run("HIT_CRIT")
  local s = park(w, GRUNT, 30, 0)
  local hits = press(w, 1)
  eq(hits[1][3], 1, "+100%: a crit")
  eq(hits[1][2], 150, "at the multiplier")
  eq(press(w, 5)[1][3], 0, "another ability does not crit")
  eq(hitOn(w, 2, s), 100, "not an elite")
  local e = park(w, ELITE, 20, 0)
  eq(hitOn(w, 2, e), 150, "+50% against an elite")
  eq(hitOn(w, 5, e), 100, "only on that ability")
end)

-- The same buttons against a boss while an ultimate buff gives +20%
-- Arcane crit chance and +40% elite damage. Button 6 is an Arcane button
-- 1.
sets.HIT_CRIT_BOSS = base({
  button(1, { critBp = 10000 }),
  button(2, { eliteBp = 5000 }),
  button(6, { critBp = 10000, school = D.ARCANE }),
}, function(c)
  c.buffs = { { id = 1, duration = 2000, ultimate = 1, mods = {
    { stat = D.M_CRIT, school = D.ARCANE, value = 2000 }, { stat = D.M_VS_ELITE, value = 4000 } } } }
  c.enemies[5] = { kind = 6, hp = 100000000, armor = 0, radius = 2, speed = 100, damage = 0, cooldown = 20,
    range = 0, flags = D.FLAG_BOSS }
end)

test("crit bonuses: a boss gets the ability's crit and elite bonuses whole, and a share of an ultimate's", function()
  local w = run("HIT_CRIT_BOSS")
  local b = park(w, 5, 30, 0)
  Sim.Buff.apply(w, 1)
  check(w.cache.limited, "an ultimate buff is up")
  local ctx = Effect.prepare(w, T.ownedRow(w, 6, w.towerSlot), D.BP)
  eq(ctx.crit, 12000, "the ability's 100% and the buff's 20%")
  eq(ctx.bossCrit, 10000 + 500, "a boss: the ability's whole, a quarter of the buff's")
  ctx = Effect.prepare(w, T.ownedRow(w, 2, w.towerSlot), D.BP)
  eq(ctx.vsElite, 9000, "50% and 40% against elites")
  eq(ctx.bossVsElite, 5000 + 1000, "a boss: the ability's whole, a quarter of the buff's")
  for _ = 1, 6 do
    local hits = press(w, 6)
    eq(hits[1][3], 1, "every hit on the boss crits")
  end
  eq(hitOn(w, 2, b), 160, "+60% on the boss")
end)

test("crit bonuses: a sure crit against a mark draws nothing", function()
  local w = run("HIT_CRIT")
  local s = park(w, GRUNT, 30, 0)
  local before = critState(w)
  press(w, 3)
  check(critState(w) ~= before, "unmarked: the 20% chance draws")
  press(w, 4)
  check(w.cache.hCrit > 0, "the crit stream")
  for _ = 1, 5 do
    before = critState(w)
    local hits = press(w, 3)
    eq(hits[1][3], 1, "a crit against the bleed")
    eq(critState(w), before, "with no draw")
  end
end)

test("crit bonuses: replays agree and restores continue with a sure crit", function()
  local w = run("HIT_CRIT", 3)
  park(w, GRUNT, 30, 0)
  press(w, 4)
  press(w, 3)
  press(w, 1)
  local snap = Sim.snapshot(w)
  local back = assert(Sim.restore(snap))
  for _ = 1, 20 do
    press(w, 3)
    press(back, 3)
    eq(Sim.hash(back), Sim.hash(w), "tick " .. w.tick)
    eq(critState(back), critState(w), "the crit stream")
  end
end)

---------------------------------------------------------------------------
-- Target caps

-- A strike that splashes nobody unless a modifier raises its cap, an
-- Area that hits nobody without it, an Area the tower's modifier skips
-- (a card not picked raises it), and an Area of cap 1 that a modifier
-- takes below 0.
sets.HIT_CAP = base({
  button(1, { splash = 30, splashBp = 5000, cap = 0 }),
  button(2, { act = D.ACT_AREA, radius = 50, cap = 0, sel = nil }),
  button(3, { act = D.ACT_AREA, radius = 50, cap = 0, sel = nil, school = D.FIRE }),
  button(4, { splash = 30, splashBp = 5000 }),
  button(5, { act = D.ACT_AREA, radius = 50, cap = 1, sel = nil, school = D.ARCANE }),
}, function(c)
  c.tower.mods[2] = { stat = D.M_CAP, school = D.NATURE, value = 2 }
  c.tower.mods[3] = { stat = D.M_CAP, school = D.ARCANE, value = -2 }
  c.cards = { { id = 9001, kind = D.CARD_TALENT, icon = 1, mods = { { stat = D.M_CAP, school = D.FIRE, value = 1 } } } }
end)

test("caps: a cap of 0 and a +2 cap modifier hit 2, on a splash and on an area", function()
  local w = run("HIT_CAP")
  eq(w.spec.anyCap, 1, "the content changes caps")
  for i = 1, 5 do park(w, GRUNT, 30 + i, 0) end
  local hits = press(w, 1)
  eq(#hits, 3, "the target and two splashed")
  eq(hits[1][2] + hits[2][2] + hits[3][2], 200, "100 and 50 twice")
  eq(#press(w, 2), 2, "the area hits two")
  eq(#press(w, 4), 5, "the plain splash: the target and four")
  local r = T.ownedRow(w, 3, w.towerSlot)
  eq(#press(w, 3), 0, "an area whose cap stays 0 hits nobody")
  eq(w.abl.acc[r], 0, "and waits, ready")
  r = T.ownedRow(w, 5, w.towerSlot)
  eq(#press(w, 5), 0, "a cap taken below 0 is 0")
  eq(w.abl.acc[r], 0, "and the area waits")
  w.card.picks[1] = 1
  Mods.rebuild(w)
  eq(#press(w, 3), 1, "the card raises the Fire area's cap to 1")
end)

---------------------------------------------------------------------------
-- Flags and compile checks

test("hit modifiers: the Shaman pays for none", function()
  local s = Sim.compile(ns.Content.sets.SHAMAN)
  for _, f in ipairs({ "anyStacks", "anyTaken", "anyArmorDown", "anyWeaken", "anyCastSlow", "anyKeep", "anyPen",
    "anyCap", "anyMarkMod", "markModN" }) do
    eq(s[f], 0, f)
  end
end)

test("hit modifiers: compile checks", function()
  local function mods(list, more)
    return base({ button(1) }, function(c)
      for i, m in ipairs(list) do c.tower.mods[1 + i] = m end
      if more then more(c) end
    end)
  end
  local function mark(n)
    local list = {}
    for i = 1, n do list[i] = { stat = D.M_DAMAGE, mark = BLEED, school = 1 + i % 7, value = 100 } end
    return mods(list)
  end
  accepts(mark(8), "eight mark modifiers")
  rejects(mark(9), "too many mark modifiers")
  rejects(mods({ { stat = D.M_HASTE, mark = BLEED, value = 100 } }), "a mark modifier is a damage or crit chance modifier")
  rejects(mods({ { stat = D.M_DAMAGE, mark = 3, value = 100 } }), "a modifier mark must be a single bit")
  rejects(mods({ { stat = D.M_DAMAGE, each = 2, value = 100 } }), "a count per entry needs a mark")
  rejects(mods({ { stat = D.M_DAMAGE, mark = BLEED, perStack = 1, value = 100 } }), "a count per stack needs each")
  rejects(mods({ { stat = D.M_DAMAGE, mark = BLEED, each = 2, perStack = 2, value = 100 } }),
    "content field perStack out of range")
  accepts(mods({ { stat = D.M_DAMAGE, mark = BLEED, each = 2, perStack = 1, value = 100 } }), "a count per stack")
  rejects(mods({ { stat = D.M_DAMAGE, mark = BLEED, each = 601, value = 100 } }), "content field each out of range")
  accepts(mods({ { stat = D.M_DAMAGE, mark = BLEED, each = 10, value = 10000 } }), "100% x 10")
  rejects(mods({ { stat = D.M_DAMAGE, mark = BLEED, each = 11, value = 10000 } }), "a mark modifier too large")
  rejects(mods({ { stat = D.M_DAMAGE, mark = BLEED, value = 100, ctr = 1 } }, function(c)
    c.counters = { { id = 1, cap = 5 } }
  end), "a mark modifier does not scale with a counter")
  rejects(mods({}, function(c)
    c.buffs = { { id = 1, duration = 50, mods = { { stat = D.M_DAMAGE, mark = BLEED, value = 100 } } } }
  end), "a keep buff has no mark modifier")
  for _, stat in ipairs({ 15, 16, 17 }) do
    rejects(mods({ { stat = stat, value = 100 } }), "content names an unknown modifier stat")
  end
  accepts(mods({ { stat = D.M_ARMOR_PEN, value = 10000 }, { stat = D.M_CAP, value = 3 } }), "pen and cap")
  -- Abilities.
  local function ab(more)
    return base({ button(1, more) })
  end
  accepts(ab({ pierceBp = 10000, critBp = -10000, eliteBp = 100000, critMark = D.MARK_STUNNED }), "every hit field")
  rejects(ab({ pierceBp = 10001 }), "content field pierceBp out of range")
  rejects(ab({ critBp = 10001 }), "content field critBp out of range")
  rejects(ab({ eliteBp = -10001 }), "content field eliteBp out of range")
  rejects(ab({ critMark = 12 }), "critMark must be a single bit")
  rejects(ab({ cap = 0 }), "a cap of 0 needs an area or a splash")
  -- A cap of 0 needs a cap modifier that can raise it.
  local function cap0(capMods, more)
    return mods(capMods, function(c)
      for k, v in pairs(more) do c.abilities[1][k] = v end
    end)
  end
  local splash = { cap = 0, splash = 10, splashBp = 5000 }
  local area = { cap = 0, act = D.ACT_AREA, radius = 10, sel = nil }
  local raise = "a cap of 0 needs a cap modifier that raises it"
  accepts(cap0({ { stat = D.M_CAP, value = 1 } }, splash), "a splash's cap of 0")
  accepts(cap0({ { stat = D.M_CAP, school = D.NATURE, tag = D.TAG_SPELL, value = 1 } }, area), "an area's cap of 0")
  rejects(cap0({}, splash), raise)
  rejects(cap0({}, area), raise)
  rejects(cap0({ { stat = D.M_CAP, school = D.FIRE, value = 1 } }, area), raise)
  rejects(cap0({ { stat = D.M_CAP, tag = D.TAG_MELEE, value = 1 } }, splash), raise)
  rejects(cap0({ { stat = D.M_CAP, value = -1 } }, area), raise)
  local function byCard(c)
    c.abilities[1].cap, c.abilities[1].act, c.abilities[1].radius, c.abilities[1].sel = 0, D.ACT_AREA, 10, nil
    c.cards = { { id = 9001, kind = D.CARD_TALENT, icon = 1, mods = { { stat = D.M_CAP, value = 2 } } } }
  end
  accepts(mods({}, byCard), "a card's cap modifier")
end)
