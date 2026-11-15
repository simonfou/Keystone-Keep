-- Pack spawns, relative directions and wave alternatives: a group's
-- spawn event brings a whole pack in rows on rays around one drawn (or
-- turned) direction; a wave may list alternative group sets, one of
-- them picked by its own spawn stream as it starts. Geometry, draws,
-- determinism, restores, early clears, a full world, the win test with
-- boss alternatives, the draft, events, the tick budget, restore and
-- compile checks, and legacy content left as it was. Built on small
-- content of its own, registered at load as Content.sets.PK_*.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local World, Effect, Rng, Int = Sim.World, Sim.Effect, Sim.Rng, Sim.Int
local test, eq, check = T.test, T.eq, T.check

local SUB = World.SUB
local NEAR = { { filter = D.F_ANY, score = D.S_NEAREST } }
local RING = 100 * SUB
local STEP = World.PACK_ROW_STEP
-- Enemy specs (kinds 2 to 5): a walker, two bosses and a walker that
-- barely moves.
local WALKER, BOSS_A, BOSS_B, STILL = 1, 2, 3, 4
local K_WALKER, K_BOSS_A, K_BOSS_B, K_STILL = 2, 3, 4, 5

-- A group of enemy kind, with the pack fields in more.
local function g(kind, count, every, delay, more)
  local t = { enemy = kind, count = count, every = every, delay = delay }
  for k, v in pairs(more or {}) do t[k] = v end
  return t
end

local function alt(...)
  return { groups = { ... } }
end

-- A tower that never falls and a row that never fires, enemies that deal
-- no damage, and the waves given. extra(c) adjusts the content.
local function base(waves, extra)
  local c = {
    rules = { spawnRadius = 100, armorK = 100 },
    unit = 100,
    tower = { kind = 1, x = 0, y = 0, radius = 8, hp = 1000000, armor = 0, abilities = { 1 },
      mods = { { stat = D.M_CRIT, value = -500 } } },
    abilities = {
      { id = 1, act = D.ACT_STRIKE, cd = 1000, delay = 100000, range = 90, school = D.FROST, tags = D.TAG_SPELL,
        power = 0, sel = NEAR },
    },
    enemies = {
      { kind = K_WALKER, hp = 1000, armor = 0, radius = 2, speed = 100, damage = 0, cooldown = 20, range = 0 },
      { kind = K_BOSS_A, hp = 1000, armor = 0, radius = 4, speed = 100, damage = 0, cooldown = 20, range = 0,
        flags = D.FLAG_BOSS },
      { kind = K_BOSS_B, hp = 1000, armor = 0, radius = 4, speed = 100, damage = 0, cooldown = 20, range = 0,
        flags = D.FLAG_BOSS },
      { kind = K_STILL, hp = 1000, armor = 0, radius = 2, speed = 1, damage = 0, cooldown = 20, range = 0 },
    },
    waves = waves,
  }
  if extra then extra(c) end
  return c
end

-- With a card, so a draft opens after each wave but the last.
local function withCard(c)
  c.abilities[2] = { id = 2, act = D.ACT_STRIKE, cd = 1, passive = 1, range = 50, school = D.NATURE,
    tags = D.TAG_SPELL, power = 0, sel = NEAR }
  c.cards = { { id = 9001, kind = D.CARD_TALENT, icon = 1, abilities = { 2 } } }
end

local sets = ns.Content.sets
local FAR = { at = 100000, groups = { g(K_WALKER, 1, 1, 0) } }

-- Packs of 8 in rows of 4, of 7 in rows of 4 (the back row of 3), 3 on
-- one ray in rows of 2, 2 at the widest arc, then plain spawns and the first group's
-- second pack.
sets.PK_GEOM = base({
  { at = 0, groups = {
    g(K_WALKER, 16, 50, 0, { pack = 8, arc = 4, rows = 4 }),
    g(K_WALKER, 7, 1, 10, { pack = 7, arc = 4, rows = 4 }),
    g(K_WALKER, 3, 1, 20, { pack = 3, rows = 2 }),
    g(K_WALKER, 2, 1, 30, { pack = 2, arc = 127 }),
    g(K_WALKER, 2, 5, 40),
  } },
  FAR,
})

-- One single-row pack per (size, arc), one group a tick.
local SIZES = { 1, 2, 3, 4, 5, 7, 8, 13, 16 }
local ARCS = { 0, 1, 3, 4, 6, 127 }
do
  local groups = {}
  for _, k in ipairs(SIZES) do
    for _, a in ipairs(ARCS) do groups[#groups + 1] = g(K_WALKER, k, 1, #groups, { pack = k, arc = a }) end
  end
  sets.PK_SPREAD = base({ { at = 0, groups = groups }, FAR })
end

-- Relative directions: a pair of packs on opposite sides twice, then a
-- quarter turn from the last of them; a second wave turning 0 from its
-- own draw; a third whose turning group chains from its own events.
sets.PK_TURN = base({
  { at = 0, groups = {
    g(K_WALKER, 4, 100, 0, { pack = 2, arc = 2 }),
    g(K_WALKER, 4, 100, 0, { pack = 2, arc = 2, turn = 128 }),
    g(K_WALKER, 1, 1, 150, { turn = 64 }),
  } },
  { at = 300, groups = { g(K_WALKER, 1, 1, 0), g(K_WALKER, 3, 1, 0, { pack = 3, arc = 1, turn = 0 }) } },
  { at = 400, groups = { g(K_WALKER, 1, 1, 0), g(K_WALKER, 3, 5, 0, { turn = 10 }) } },
  FAR,
})

-- Alternatives on waves 1, 3 and 4 (the last, two of them with bosses),
-- a plain wave 2.
sets.PK_ALTS = base({
  { at = 0, alts = {
    alt(g(K_WALKER, 4, 10, 0, { pack = 2, arc = 1 })),
    alt(g(K_WALKER, 6, 10, 0, { pack = 3 })),
    alt(g(K_STILL, 2, 10, 0)),
  } },
  { at = 400, groups = { g(K_WALKER, 2, 10, 0) } },
  { at = 800, alts = {
    alt(g(K_WALKER, 1, 1, 0)),
    alt(g(K_WALKER, 2, 1, 0), g(K_STILL, 1, 1, 5)),
    alt(g(K_STILL, 3, 1, 0, { pack = 3, arc = 3 })),
  } },
  { at = 1200, alts = {
    alt(g(K_BOSS_A, 1, 1, 0), g(K_WALKER, 10, 5, 0)),
    alt(g(K_BOSS_B, 1, 1, 0), g(K_BOSS_A, 1, 1, 50)),
    alt(g(K_WALKER, 3, 1, 0, { pack = 3 })),
  } },
})

-- A last wave whose alternatives hold one boss, two bosses, or none.
sets.PK_BOSS = base({
  { at = 0, groups = { g(K_WALKER, 1, 1, 0) } },
  { at = 100, alts = {
    alt(g(K_BOSS_A, 1, 1, 0), g(K_WALKER, 5, 1, 0, { pack = 5, arc = 2 })),
    alt(g(K_BOSS_B, 1, 1, 0), g(K_BOSS_A, 1, 1, 50)),
    alt(g(K_WALKER, 3, 1, 0, { pack = 3 })),
  } },
})

-- Wave 1: two packs 100 ticks apart; wave 2 far off.
sets.PK_CLEAR = base({
  { at = 0, groups = { g(K_WALKER, 6, 100, 0, { pack = 3, arc = 2 }) } },
  { at = 1000, groups = { g(K_WALKER, 1, 1, 0) } },
})

-- With a card: wave 1's alternatives send a pack at once, or a pack at
-- once and one 250 ticks later; wave 3's alternatives differ in size.
sets.PK_DRAFT = base({
  { at = 0, alts = {
    alt(g(K_WALKER, 4, 10, 0, { pack = 2 })),
    alt(g(K_WALKER, 3, 1, 0, { pack = 3 }), g(K_WALKER, 2, 1, 250, { pack = 2 })),
  } },
  { at = 300, groups = { g(K_WALKER, 2, 1, 0) } },
  { at = 600, alts = { alt(g(K_WALKER, 2, 1, 0)), alt(g(K_WALKER, 5, 1, 0, { pack = 5 })) } },
}, withCard)

-- 1015 enemies at once, leaving 8 slots; then a pack of 10.
sets.PK_FULL = base({
  { at = 0, groups = { g(K_STILL, 1000, 1, 0, { pack = 1000 }), g(K_STILL, 15, 1, 0, { pack = 15 }) } },
  { at = 10, groups = { g(K_WALKER, 10, 1, 0, { pack = 10, arc = 5 }) } },
})

-- 1022 enemies at once, leaving 1 slot; then five packs of 2 due one a
-- tick, a plain group listed after them and a plain spawn of the next
-- wave, all due while the world has room for the plain ones only.
sets.PK_HOLD = base({
  { at = 0, groups = { g(K_STILL, 1000, 1, 0, { pack = 1000 }), g(K_STILL, 22, 1, 0, { pack = 22 }) } },
  { at = 10, groups = { g(K_WALKER, 10, 1, 0, { pack = 2, arc = 1 }), g(K_WALKER, 3, 1, 0) } },
  { at = 12, groups = { g(K_WALKER, 1, 1, 0) } },
})

-- Packs of two summoners and of two walkers, each in rows of one: the
-- second body of each stands a row behind the spawn ring.
local K_SUMMONER = 6
sets.PK_BACK = base({
  { at = 0, groups = {
    g(K_SUMMONER, 2, 1, 0, { pack = 2, rows = 1 }),
    g(K_WALKER, 2, 1, 0, { pack = 2, rows = 1 }),
  } },
  FAR,
}, function(c)
  c.enemies[5] = { kind = K_SUMMONER, hp = 1000, armor = 0, radius = 2, speed = 100, damage = 0, cooldown = 20,
    range = 0, castKind = D.CAST_SUMMON, castTicks = 5, castEvery = 1000, castEnemy = K_WALKER, castCount = 2 }
end)

-- A run with packs, turns and alternatives against a tower whose attack
-- kills them.
sets.PK_RUN = base({
  { at = 0, groups = {
    g(K_WALKER, 12, 40, 0, { pack = 4, arc = 3, rows = 2 }),
    g(K_WALKER, 9, 40, 0, { pack = 3, arc = 2, turn = 128 }),
  } },
  { at = 200, alts = {
    alt(g(K_WALKER, 10, 30, 0, { pack = 5, arc = 4, rows = 3 }), g(K_WALKER, 4, 30, 10, { pack = 2, turn = 100 })),
    alt(g(K_STILL, 6, 25, 0, { pack = 6, arc = 6 }), g(K_WALKER, 8, 9, 5)),
  } },
  { at = 400, alts = {
    alt(g(K_BOSS_A, 1, 1, 0), g(K_WALKER, 12, 20, 0, { pack = 6, arc = 5, rows = 3 })),
    alt(g(K_BOSS_B, 1, 1, 0), g(K_WALKER, 8, 20, 0, { pack = 4, arc = 2, turn = 128 })),
  } },
}, function(c)
  c.abilities[1] = { id = 1, act = D.ACT_STRIKE, cd = 3, range = 90, school = D.FROST, tags = D.TAG_SPELL,
    power = 30000, sel = NEAR }
end)

-- 500 bodies in packs, two alternatives of the same size.
do
  local function packs(turn)
    return alt(
      g(K_WALKER, 160, 10, 0, { pack = 20, arc = 6, rows = 5 }),
      g(K_WALKER, 160, 10, 3, { pack = 20, arc = 6, rows = 5, turn = turn }),
      g(K_WALKER, 120, 10, 5, { pack = 15, arc = 4, rows = 5 }),
      g(K_STILL, 60, 10, 7, { pack = 10, arc = 2, rows = 2 }))
  end
  sets.PK_MANY = base({ { at = 0, alts = { packs(128), packs(64) } }, FAR })
end

local function run(class, seed)
  return Sim.newRun({ seed = seed or 7, keystone = 1, class = class })
end

-- The first draws of wave k's SPAWN substream for seed, below each n of
-- list in turn, from a fresh run of class.
local function draws(class, seed, k, list)
  local r = run(class, seed)
  local h = Rng.find(r, Rng.SPAWN, k)
  local out = {}
  for i, n in ipairs(list) do out[i] = Rng.below(r, h, n) end
  return out
end

-- The words of wave k's SPAWN substream.
local function words(w, k)
  local off = (Rng.find(w, Rng.SPAWN, k) - 1) * 6
  local s = w.rng.s
  return table.concat({ s[off + 1], s[off + 2], s[off + 3], s[off + 4], s[off + 5], s[off + 6] }, " ")
end

-- Those words after n draws below 256 (and first below first, if given).
local function wordsAfter(class, seed, k, n, first)
  local r = run(class, seed)
  local h = Rng.find(r, Rng.SPAWN, k)
  if first then Rng.below(r, h, first) end
  for _ = 1, n do Rng.below(r, h, 256) end
  return words(r, k)
end

-- Steps once; returns the events of the step, as tables. A run that has
-- ended fails the test rather than loop.
local function step(w)
  if w.status ~= "running" then error("the run ended at tick " .. w.tick .. ": " .. w.status, 2) end
  Sim.drainEvents(w, function() end)
  Sim.step(w)
  local out = {}
  Sim.drainEvents(w, function(kind, a, b, x, y, v) out[#out + 1] = { kind = kind, a = a, b = b, x = x, y = y, v = v } end)
  return out
end

local function only(evs, kind)
  local out = {}
  for _, e in ipairs(evs) do
    if e.kind == kind then out[#out + 1] = e end
  end
  return out
end

-- The slot of entity id, or 0.
local function slotOf(w, id)
  for i = 1, w.ent.orderN do
    local s = w.ent.order[i]
    if w.ent.id[s] == id then return s end
  end
  return 0
end

-- The live enemies of spec e (any when nil), in spawn order.
local function enemies(w, e)
  local ent, out = w.ent, {}
  for i = 1, ent.orderN do
    local s = ent.order[i]
    if ent.alive[s] and ent.team[s] == World.TEAM_ENEMY and (e == nil or ent.spec[s] == e) then out[#out + 1] = s end
  end
  return out
end

local function kill(w, s)
  check(Effect.damage(w, w.towerSlot, s, 1000000000, 0), "the enemy dies")
end

local function killAll(w)
  for _, s in ipairs(enemies(w)) do kill(w, s) end
end

-- Steps w until its tick is tick, skipping every draft.
local function stepTo(w, tick)
  local guard = 0
  while w.tick < tick and w.status == "running" do
    if w.draft.open == 1 then check(Sim.queueInput(w, "pick", 0), "skip") end
    Sim.step(w)
    guard = guard + 1
    if guard > 100000 then error("stepTo stuck") end
  end
end

-- An offset from centre c to ray d, in -128 .. 127.
local function offset(d, c)
  return Int.floorMod(d - c + 128, 256) - 128
end

-- Where a spawn on ray d at dist lands.
local function at(d, dist)
  return Int.floorDiv(Int.UX[d + 1] * dist, Int.UNIT), Int.floorDiv(Int.UY[d + 1] * dist, Int.UNIT)
end

-- A seed of class whose picks (first draws below n of waves) match want
-- (nil entries match anything).
local function seedFor(class, waves, n, want)
  for seed = 1, 400 do
    local ok = true
    for i, k in ipairs(waves) do
      if want[i] and draws(class, seed, k, { n[i] })[1] + 1 ~= want[i] then ok = false end
    end
    if ok then return seed end
  end
  error("no seed found")
end

local function rejects(content, msg)
  local ok, err = pcall(Sim.compile, content)
  check(not ok, msg .. ": accepted")
  eq(err, msg, "the rule that fires")
end

local function accepts(content, what)
  local ok, err = pcall(Sim.compile, content)
  check(ok, what .. ": " .. tostring(err))
  return ok and err
end

local function reason(w)
  local _, err = Sim.restore(Sim.snapshot(w))
  return err
end

---------------------------------------------------------------------------
-- Packs

test("packs: one event spawns the pack in rows, each row spread over its arc, in a fixed order", function()
  local seed = 11
  local c = draws("PK_GEOM", seed, 1, { 256, 256, 256, 256, 256, 256, 256 })
  local w = run("PK_GEOM", seed)
  eq(w.spec.anyPack, 1, "pack content")
  -- What each event of wave 1 spawns: (offset, distance) in order.
  local want = {
    [0] = { c[1], { -4, 0 }, { -1, 0 }, { 1, 0 }, { 4, 0 }, { -4, 1 }, { -1, 1 }, { 1, 1 }, { 4, 1 } },
    [10] = { c[2], { -4, 0 }, { -1, 0 }, { 1, 0 }, { 4, 0 }, { -4, 1 }, { 0, 1 }, { 4, 1 } },
    [20] = { c[3], { 0, 0 }, { 0, 0 }, { 0, 1 } },
    [30] = { c[4], { -127, 0 }, { 127, 0 } },
    [40] = { c[5], { 0, 0 } },
    [45] = { c[6], { 0, 0 } },
    [50] = { c[7], { -4, 0 }, { -1, 0 }, { 1, 0 }, { 4, 0 }, { -4, 1 }, { -1, 1 }, { 1, 1 }, { 4, 1 } },
  }
  local nextId = w.nextId
  local events = 0
  while w.tick <= 50 do
    local tick = w.tick
    local spawns = only(step(w), "spawn")
    local e = want[tick]
    if e then
      events = events + 1
      eq(#spawns, #e - 1, "bodies at tick " .. tick)
      for i = 2, #e do
        local ev = spawns[i - 1]
        eq(ev.a, nextId, "ids in order at tick " .. tick)
        nextId = nextId + 1
        eq(ev.b, K_WALKER, "kind")
        local s = slotOf(w, ev.a)
        local dir = w.ent.dir[s]
        eq(dir, Int.floorMod(e[1] + e[i][1], 256), "ray of body " .. (i - 1) .. " at tick " .. tick)
        eq(offset(dir, e[1]), e[i][1], "offset")
        local x, y = at(dir, RING + e[i][2] * STEP)
        eq(ev.x * 100000000 + ev.y, x * 100000000 + y, "where body " .. (i - 1) .. " starts at tick " .. tick)
      end
    else
      eq(#spawns, 0, "nothing at tick " .. tick)
    end
  end
  eq(events, 7, "seven events")
  eq(w.sched.left[1], 0, "the first group spent")
  eq(w.sched.remaining, 1, "the far wave still to come")
  -- One draw per event.
  eq(words(w, 1), wordsAfter("PK_GEOM", seed, 1, 7), "seven draws for 34 bodies")
  -- A back row starts its step farther out and walks in behind.
  local back = slotOf(w, nextId - 1)
  local front = slotOf(w, nextId - 5)
  eq(w.ent.dist[back] - w.ent.dist[front], STEP, "the back row a step behind")
end)

test("packs: every row is symmetric, spans its arc and rounds half away from 0", function()
  local seed = 5
  local w = run("PK_SPREAD", seed)
  local n = #SIZES * #ARCS
  local c = draws("PK_SPREAD", seed, 1, (function()
    local t = {}
    for i = 1, n do t[i] = 256 end
    return t
  end)())
  local i = 0
  for _, k in ipairs(SIZES) do
    for _, a in ipairs(ARCS) do
      i = i + 1
      local spawns = only(step(w), "spawn")
      eq(#spawns, k, "pack size")
      local prev = -129
      for j = 0, k - 1 do
        local s = slotOf(w, spawns[j + 1].a)
        local o = offset(w.ent.dir[s], c[i])
        local want = 0
        if k > 1 then
          local x = a * (2 * j - k + 1) / (k - 1)
          if x >= 0 then want = math.floor(x + 0.5) else want = -math.floor(-x + 0.5) end
        end
        eq(o, want, ("pack %d arc %d body %d"):format(k, a, j))
        check(o >= prev, "offsets rise")
        prev = o
        eq(w.ent.dist[s], RING - 100, "one row")
      end
    end
  end
  eq(words(w, 1), wordsAfter("PK_SPREAD", seed, 1, n), "one draw per pack")
end)

-- PK_GEOM's waves with no pack field, and with pack 1 on every group.
do
  local function plainWaves(one)
    local groups = { g(K_WALKER, 16, 50, 0), g(K_WALKER, 7, 1, 10), g(K_WALKER, 3, 1, 20), g(K_WALKER, 2, 1, 30),
      g(K_WALKER, 2, 5, 40) }
    if one then
      for _, grp in ipairs(groups) do grp.pack = 1 end
    end
    return { { at = 0, groups = groups }, FAR }
  end
  sets.PK_PLAIN = base(plainWaves(false))
  sets.PK_ONES = base(plainWaves(true))
end

test("packs: pack 1 on every group gives the run of content without packs", function()
  local p = run("PK_PLAIN", 3)
  eq(p.spec.anyPack, 0, "no pack field")
  local o = run("PK_ONES", 3)
  eq(o.spec.anyPack, 1, "pack 1 everywhere")
  for _ = 1, 80 do
    local a, b = step(p), step(o)
    eq(#a, #b, "events at tick " .. p.tick)
    for i = 1, #a do
      eq(table.concat({ a[i].kind, a[i].a, a[i].b, a[i].x, a[i].y, a[i].v }, " "),
        table.concat({ b[i].kind, b[i].a, b[i].b, b[i].x, b[i].y, b[i].v }, " "), "event " .. i)
    end
    eq(words(p, 1), words(o, 1), "the same draws")
  end
  -- And the hash is the same but for the class's and the content's.
  o.header.class, o.header.content = p.header.class, p.header.content
  eq(Sim.hash(o), Sim.hash(p), "the same world")
end)

test("packs: a full world holds a pack event and its draw until the whole pack fits", function()
  local seed = 9
  local w = run("PK_FULL", seed)
  stepTo(w, 12)
  eq(w.wave, 2, "wave 2 started")
  eq(#enemies(w), 1015, "1015 enemies")
  check(World.hasRoomFor(w, 8) and not World.hasRoomFor(w, 9), "8 slots free")
  eq(w.sched.left[3], 10, "the pack still to come")
  eq(w.sched.remaining, 10, "counted as to come")
  local idle = words(w, 2)
  eq(idle, wordsAfter("PK_FULL", seed, 2, 0), "no draw while it waits")
  local r = assert(Sim.restore(Sim.snapshot(w)))
  for _, v in ipairs({ w, r }) do
    kill(v, enemies(v, STILL)[1])
    Sim.step(v)
    Sim.step(v)
    eq(v.sched.left[3], 10, "9 slots hold nothing")
    eq(words(v, 2), idle, "still no draw")
    kill(v, enemies(v, STILL)[1])
    Sim.step(v)
    eq(v.sched.left[3], 10, "the slot frees at the end of the step")
    local spawns = only(step(v), "spawn")
    eq(#spawns, 10, "10 slots let the pack in")
    eq(v.sched.left[3], 0, "spawned")
    eq(words(v, 2), wordsAfter("PK_FULL", seed, 2, 1), "one draw")
    local c = draws("PK_FULL", seed, 2, { 256 })[1]
    eq(offset(v.ent.dir[slotOf(v, spawns[1].a)], c), -5, "around the first draw")
  end
  eq(Sim.snapshot(r), Sim.snapshot(w), "the restored run spawns it the same way")
end)

test("packs: a held pack event holds every later group, then every due event spawns at once, in group order", function()
  local seed = 13
  local w = run("PK_HOLD", seed)
  local c2 = draws("PK_HOLD", seed, 2, { 256, 256, 256, 256, 256, 256, 256, 256 })
  local c3 = draws("PK_HOLD", seed, 3, { 256 })[1]
  local idle2, idle3 = wordsAfter("PK_HOLD", seed, 2, 0), wordsAfter("PK_HOLD", seed, 3, 0)
  local held = 0
  while w.tick < 20 do
    held = held + #only(step(w), "spawn")
  end
  eq(w.wave, 3, "waves 2 and 3 started")
  eq(#enemies(w), 1022, "1022 enemies")
  check(World.hasRoomFor(w, 1) and not World.hasRoomFor(w, 2), "1 slot free")
  eq(held, 1022, "only wave 1 spawned")
  eq(table.concat({ w.sched.left[3], w.sched.left[4], w.sched.left[5], w.sched.remaining }, " "), "10 3 1 14",
    "the pack group, the plain group after it and the next wave's spawn all wait")
  eq(words(w, 2), idle2, "wave 2 draws nothing while its pack waits")
  eq(words(w, 3), idle3, "neither does wave 3")
  local r = assert(Sim.restore(Sim.snapshot(w)))
  for _, v in ipairs({ w, r }) do
    local still = enemies(v, STILL)
    for i = 1, 13 do kill(v, still[i]) end
    eq(#only(step(v), "spawn"), 0, "the slots free at the end of the step")
    local spawns = only(step(v), "spawn")
    eq(#spawns, 14, "every due event spawns on the tick room returns")
    local got, want = {}, {}
    for i, e in ipairs(spawns) do got[i] = v.ent.dir[slotOf(v, e.a)] end
    -- Five packs of 2 at their centres -1 and +1, the plain group's
    -- three spawns, then wave 3's.
    for i = 1, 5 do
      want[#want + 1] = Int.floorMod(c2[i] - 1, 256)
      want[#want + 1] = Int.floorMod(c2[i] + 1, 256)
    end
    for i = 6, 8 do want[#want + 1] = c2[i] end
    want[#want + 1] = c3
    eq(table.concat(got, " "), table.concat(want, " "), "in group order, one draw each")
    eq(words(v, 2), wordsAfter("PK_HOLD", seed, 2, 8), "wave 2: eight draws")
    eq(words(v, 3), wordsAfter("PK_HOLD", seed, 3, 1), "wave 3: one draw")
    eq(table.concat({ v.sched.left[3], v.sched.left[4], v.sched.left[5], v.sched.remaining }, " "), "0 0 0 0",
      "nothing left to come")
  end
  eq(Sim.snapshot(r), Sim.snapshot(w), "restored while held, the same run")
end)

test("packs: bodies behind the spawn ring stay there under a knock, and a summoner there calls its adds on the ring", function()
  local seed = 3
  local c = draws("PK_BACK", seed, 1, { 256 })
  local w = run("PK_BACK", seed)
  local spawns = only(step(w), "spawn")
  eq(#spawns, 4, "two packs of 2")
  local s = {}
  for i, e in ipairs(spawns) do s[i] = slotOf(w, e.a) end
  eq(table.concat({ w.ent.dist[s[1]], w.ent.dist[s[2]], w.ent.dist[s[3]], w.ent.dist[s[4]] }, " "),
    table.concat({ RING, RING + STEP, RING - 100, RING + STEP - 100 }, " "),
    "each second body a row behind the ring; the summoners cast, the walkers take a step")
  -- A walker in the back row is still behind the ring: a knock that would
  -- take it past the ring leaves it where it stands.
  local back = s[4]
  local d = w.ent.dist[back]
  check(d > RING, "still behind the ring")
  local x, y = w.ent.x[back], w.ent.y[back]
  Sim.drainEvents(w, function() end)
  Effect.displace(w, back, 0, 10 * SUB, 0)
  local knocks = 0
  Sim.drainEvents(w, function(kind) if kind == "knock" then knocks = knocks + 1 end end)
  eq(table.concat({ w.ent.dist[back], w.ent.x[back], w.ent.y[back], knocks }, " "),
    table.concat({ d, x, y, 0 }, " "), "not moved, no knock event")
  -- Both summoners cast where they stand; the back one's adds come on the
  -- ring, 4 rays to either side of its own.
  local got = {}
  for _ = 1, 20 do
    for _, e in ipairs(only(step(w), "spawn")) do
      local a = slotOf(w, e.a)
      got[#got + 1] = w.ent.dir[a] .. "@" .. w.ent.dist[a]
      eq(w.ent.dist[s[2]], RING + STEP, "the back summoner has not moved")
    end
  end
  eq(#got, 4, "two adds each")
  eq(got[3] .. " " .. got[4], Int.floorMod(c[1] + 4, 256) .. "@" .. RING .. " "
    .. Int.floorMod(c[1] - 4, 256) .. "@" .. RING, "on the ring, not behind it")
end)

test("packs: a wave cleared early waits for its packs still to come, then pulls the next wave", function()
  local w = run("PK_CLEAR", 4)
  step(w)
  eq(#enemies(w), 3, "the first pack")
  killAll(w)
  stepTo(w, 99)
  eq(w.shift, 0, "a pack to come holds the schedule")
  eq(w.wave, 1, "still wave 1")
  local r = assert(Sim.restore(Sim.snapshot(w)))
  for _, v in ipairs({ w, r }) do
    stepTo(v, 101)
    eq(#enemies(v), 3, "the second pack")
    killAll(v)
    step(v)
    eq(v.shift, 1000 - 102, "cleared, the schedule moves")
    step(v)
    eq(v.wave * 10000 + v.tick, 20000 + 103, "wave 2 starts on the next tick")
    eq(#enemies(v), 1, "with its spawn")
  end
  eq(Sim.snapshot(r), Sim.snapshot(w), "restored between two packs, the same run")
end)

test("packs: replays agree, and restores between two events of a group continue bit-identically", function()
  local function play(w, limit, each)
    while w.status == "running" and w.tick < limit do
      Sim.step(w)
      if each then each(w) end
    end
    return w
  end
  local a, b = play(run("PK_RUN", 5), 900), play(run("PK_RUN", 5), 900)
  eq(Sim.hash(a), Sim.hash(b), "same seed, same run")
  eq(a.status, "won", "the run is won")
  for seed = 6, 9 do
    local hashes, snaps = {}, {}
    play(run("PK_RUN", seed), 900, function(w)
      hashes[w.tick] = Sim.hash(w)
      -- Between the packs of a group, and on each side of wave 2's pick.
      local t = w.tick
      if t == 1 or t == 20 or t == 199 or t == 200 or t == 201 or t == 215 or t == 399 or t == 401 then
        snaps[#snaps + 1] = Sim.snapshot(w)
      end
    end)
    check(#snaps >= 6, "snapshots: " .. #snaps)
    for _, s in ipairs(snaps) do
      local w = assert(Sim.restore(s))
      eq(Sim.snapshot(w), s, "re-snapshot")
      play(w, w.tick + 250, function(x) eq(Sim.hash(x), hashes[x.tick], "seed " .. seed .. ", tick " .. x.tick) end)
    end
  end
end, nil, 2)

---------------------------------------------------------------------------
-- Relative directions

test("turns: a group turns from the previous event of its wave without a draw", function()
  local seed = 21
  local c = draws("PK_TURN", seed, 1, { 256, 256 })
  local w = run("PK_TURN", seed)
  eq(w.spec.anyTurn, 1, "turn content")
  local function centres(evs)
    local out = {}
    for _, e in ipairs(only(evs, "spawn")) do out[#out + 1] = w.ent.dir[slotOf(w, e.a)] end
    return table.concat(out, " ")
  end
  local function ring(...)
    local out = {}
    for i, v in ipairs({ ... }) do out[i] = Int.floorMod(v, 256) end
    return table.concat(out, " ")
  end
  eq(centres(step(w)), ring(c[1] - 2, c[1] + 2, c[1] + 126, c[1] + 130), "the second pack on the opposite side")
  eq(w.sched.lastDir[1], Int.floorMod(c[1] + 128, 256), "the wave's last direction")
  local mid = Sim.snapshot(w)
  stepTo(w, 100)
  eq(centres(step(w)), ring(c[2] - 2, c[2] + 2, c[2] + 126, c[2] + 130), "again from the next draw")
  stepTo(w, 150)
  eq(centres(step(w)), ring(c[2] + 192), "a quarter turn from the last event")
  eq(words(w, 1), wordsAfter("PK_TURN", seed, 1, 2), "two draws for three groups")
  -- A wave turns from its own events, never another wave's.
  local c2 = draws("PK_TURN", seed, 2, { 256 })[1]
  stepTo(w, 300)
  eq(centres(step(w)), ring(c2, c2 - 1, c2, c2 + 1), "wave 2 turns 0 from its own draw")
  local c3 = draws("PK_TURN", seed, 3, { 256 })[1]
  stepTo(w, 400)
  local got = {}
  for _ = 1, 16 do
    for _, e in ipairs(only(step(w), "spawn")) do got[#got + 1] = w.ent.dir[slotOf(w, e.a)] end
  end
  eq(table.concat(got, " "), ring(c3, c3 + 10, c3 + 20, c3 + 30), "a group turning from its own events")
  -- Restored between the two events, the same run.
  local r = assert(Sim.restore(mid))
  eq(r.sched.lastDir[1], Int.floorMod(c[1] + 128, 256), "restored with its last direction")
  local ref = run("PK_TURN", seed)
  step(ref)
  for _ = 1, 500 do
    Sim.step(ref)
    Sim.step(r)
    eq(Sim.hash(r), Sim.hash(ref), "tick " .. r.tick)
  end
end)

test("turns: a turn of 128 always lands opposite, for every drawn direction", function()
  local seen = {}
  for seed = 1, 40 do
    local w = run("PK_TURN", seed)
    local evs = only(step(w), "spawn")
    local d1 = w.ent.dir[slotOf(w, evs[1].a)] + 2
    local d2 = w.ent.dir[slotOf(w, evs[3].a)] + 2
    eq(Int.floorMod(d2 - d1, 256), 128, "opposite, seed " .. seed)
    seen[Int.floorMod(d1, 256)] = true
  end
  local n = 0
  for d = 0, 255 do
    if seen[d] then n = n + 1 end
  end
  check(n > 25, "many directions: " .. n)
end)

---------------------------------------------------------------------------
-- Alternatives

-- What a PK_ALTS run spawns per wave: "kind:ray" in spawn order.
local function sends(w, limit, each)
  local out = { {}, {}, {}, {} }
  while w.tick < limit and w.status == "running" do
    local evs = step(w)
    for _, e in ipairs(only(evs, "spawn")) do
      local s = slotOf(w, e.a)
      local t = out[w.wave]
      t[#t + 1] = e.b .. ":" .. w.ent.dir[s]
    end
    if each then each(w) end
  end
  for k = 1, 4 do out[k] = table.concat(out[k], " ") end
  return out
end

test("alternatives: the first draw of a wave's stream picks its set as it starts", function()
  local vectors, distinct = {}, 0
  for seed = 1, 24 do
    local w = run("PK_ALTS", seed)
    eq(w.spec.anyAlts, 1, "alternatives")
    eq(w.sched.remaining, 2, "only the plain wave counts before the picks")
    local wave = {}
    stepTo(w, 1300)
    local key = {}
    for _, k in ipairs({ 1, 3, 4 }) do
      local want = draws("PK_ALTS", seed, k, { 3 })[1] + 1
      eq(w.sched.pick[k], want, "wave " .. k .. ", seed " .. seed)
      key[#key + 1] = want
      wave[k] = want
    end
    eq(w.sched.pick[2], 0, "a wave without alternatives picks nothing")
    -- The others' groups never spawn.
    for gi = 1, w.spec.groupN do
      local a = w.spec.groupAlt[gi]
      if a > 0 and a ~= wave[w.spec.groupWave[gi]] then eq(w.sched.left[gi], 0, "passed over") end
    end
    local kk = table.concat(key, "")
    if not vectors[kk] then
      vectors[kk] = true
      distinct = distinct + 1
    end
    -- The same seed picks the same.
    local again = run("PK_ALTS", seed)
    stepTo(again, 1300)
    eq(Sim.hash(again), Sim.hash(w), "same seed, same run")
  end
  check(distinct >= 8, "seeds pick different sets: " .. distinct)
end, nil, 2)

test("alternatives: the picked set is what the wave sends, whatever the build and however early it starts", function()
  for _, seed in ipairs({ 2, 3, 17 }) do
    local w = run("PK_ALTS", seed)
    local quiet = sends(w, 1300)
    local fast = run("PK_ALTS", seed)
    local early = sends(fast, 1300, killAll)
    check(fast.shift > 0, "cleared early: " .. fast.shift)
    -- Its last wave may end on a boss's death, so it compares as a start.
    for k = 1, 3 do eq(early[k], quiet[k], "wave " .. k .. ", seed " .. seed) end
    eq(quiet[4]:sub(1, #early[4]), early[4], "wave 4, seed " .. seed)
    for k = 1, 4 do eq(fast.sched.pick[k], w.sched.pick[k], "pick " .. k) end
    -- What wave 1 sends is its picked set.
    local a = w.sched.pick[1]
    local n = select(2, quiet[1]:gsub(":", ":"))
    eq(n, ({ 4, 6, 2 })[a], "wave 1 sends alternative " .. a)
  end
end, nil, 2)

test("alternatives: a wave start announces the wave and its pick", function()
  local w = run("PK_ALTS", 3)
  local got = {}
  while w.tick < 1300 do
    for _, e in ipairs(only(step(w), "wave")) do got[#got + 1] = e.a .. ":" .. e.b .. ":" .. e.v end
  end
  eq(table.concat(got, " "), ("1:%d:0 2:0:0 3:%d:0 4:%d:0"):format(w.sched.pick[1], w.sched.pick[3], w.sched.pick[4]),
    "one event per wave")
  -- Content without alternatives announces nothing.
  local p = run("PK_GEOM")
  local n = 0
  for _ = 1, 60 do n = n + #only(step(p), "wave") end
  eq(n, 0, "no wave event")
end)

test("alternatives: restores before and after a pick continue bit-identically", function()
  local seed = 13
  local ref, hashes = run("PK_ALTS", seed), {}
  local snaps = {}
  while ref.tick < 1300 do
    step(ref)
    hashes[ref.tick] = Sim.hash(ref)
    local t = ref.tick
    if t == 1 or t == 799 or t == 800 or t == 801 or t == 1199 or t == 1201 then snaps[#snaps + 1] = Sim.snapshot(ref) end
  end
  eq(#snaps, 6, "six snapshots")
  for _, s in ipairs(snaps) do
    local w = assert(Sim.restore(s))
    eq(Sim.snapshot(w), s, "re-snapshot")
    if w.tick == 799 then eq(w.sched.pick[3], 0, "wave 3 not picked yet") end
    if w.tick == 801 then check(w.sched.pick[3] > 0, "wave 3 picked") end
    while w.tick < 1300 do
      step(w)
      eq(Sim.hash(w), hashes[w.tick], "tick " .. w.tick)
    end
  end
end)

test("alternatives: early clear, the spawns to come and the draft follow the picked set", function()
  -- Alternative 1 sends two packs at once; alternative 2 a pack at once
  -- and one at 250.
  local one = seedFor("PK_DRAFT", { 1 }, { 2 }, { 1 })
  local two = seedFor("PK_DRAFT", { 1 }, { 2 }, { 2 })
  for _, case in ipairs({ { one, 1, 4 }, { two, 2, 5 } }) do
    local seed, a, bodies = case[1], case[2], case[3]
    local w = run("PK_DRAFT", seed)
    eq(w.sched.remaining, 2, "only wave 2 counted at the start")
    step(w)
    eq(w.sched.pick[1], a, "picked")
    local now = #enemies(w)
    eq(w.sched.remaining, 2 + bodies - now, "the picked set's spawns join those to come")
    -- Untouched, the draft opens on the tick before wave 2.
    local q = run("PK_DRAFT", seed)
    while q.draft.open == 0 do step(q) end
    eq(q.tick * 10 + q.shift, 3000, "the draft at 300")
    -- Killed as they come: the clear waits for the picked set only.
    while w.draft.open == 0 do
      killAll(w)
      step(w)
    end
    if a == 1 then
      check(w.tick < 50, "the other set's late pack holds nothing: " .. w.tick)
    else
      check(w.tick > 250 and w.tick < 300, "its own late pack holds the clear: " .. w.tick)
    end
    eq(w.tick, w.spec.waveAt[2] - w.shift, "the draft on the tick before wave 2")
    eq(w.sched.remaining, 2, "nothing of wave 1 to come")
    check(Sim.queueInput(w, "pick", 0), "skip")
    Sim.step(w)
    eq(w.wave, 2, "wave 2 starts at once")
    -- Wave 2 cleared with wave 3 still to pick: nothing counted to come,
    -- and no win.
    while w.draft.open == 0 do
      killAll(w)
      step(w)
    end
    eq(w.sched.remaining, 0, "wave 2 spawned")
    eq(w.status, "running", "wave 3 still to pick")
    eq(w.sched.pick[3], 0, "not picked yet")
    check(Sim.queueInput(w, "pick", 0), "skip")
    Sim.step(w)
    -- Wave 3's pick adds its set.
    local p3 = w.sched.pick[3]
    eq(p3, draws("PK_DRAFT", seed, 3, { 2 })[1] + 1, "wave 3 picked")
    eq(w.sched.remaining + #enemies(w), ({ 2, 5 })[p3], "wave 3's set")
  end
end)

test("alternatives: the spawns to come count the picked sets exactly", function()
  for seed = 1, 12 do
    local w = run("PK_ALTS", seed)
    local spawned = 0
    while w.tick < 1300 do
      local evs = step(w)
      spawned = spawned + #only(evs, "spawn")
      local total = 2
      for _, k in ipairs({ 1, 3, 4 }) do
        local a = w.sched.pick[k]
        if a > 0 then
          for gi = w.spec.waveG1[k], w.spec.waveG2[k] do
            if w.spec.groupAlt[gi] == a then total = total + w.spec.groupCount[gi] end
          end
        end
      end
      eq(w.sched.remaining, total - spawned, "seed " .. seed .. ", tick " .. w.tick)
    end
  end
end, nil, 2)

test("alternatives: a boss alternative of the last wave wins when its bosses die, the others' never spawned", function()
  -- Alternative 1: boss A among walkers.
  local w = run("PK_BOSS", seedFor("PK_BOSS", { 2 }, { 3 }, { 1 }))
  stepTo(w, 101)
  eq(w.sched.pick[2], 1, "boss A's set")
  eq(#enemies(w, BOSS_A), 1, "boss A")
  eq(#enemies(w, BOSS_B), 0, "never boss B")
  local before = assert(Sim.restore(Sim.snapshot(w)))
  kill(w, enemies(w, BOSS_A)[1])
  Sim.step(w)
  eq(w.status, "won", "won with the walkers standing")
  check(#enemies(w, WALKER) >= 5, "walkers stand")
  -- Restored before the kill, the same.
  kill(before, enemies(before, BOSS_A)[1])
  Sim.step(before)
  eq(Sim.hash(before), Sim.hash(w), "restored, the same win")
  -- Alternative 2: two bosses, the second 50 ticks in.
  local v = run("PK_BOSS", seedFor("PK_BOSS", { 2 }, { 3 }, { 2 }))
  stepTo(v, 102)
  eq(v.sched.pick[2], 2, "two bosses' set")
  kill(v, enemies(v, BOSS_B)[1])
  stepTo(v, 140)
  eq(v.status, "running", "the second boss is still to come")
  stepTo(v, 151)
  eq(#enemies(v, BOSS_A), 1, "boss A came")
  kill(v, enemies(v, BOSS_A)[1])
  Sim.step(v)
  eq(v.status, "won", "both dead")
  -- Alternative 3: no boss, so every enemy must die.
  local u = run("PK_BOSS", seedFor("PK_BOSS", { 2 }, { 3 }, { 3 }))
  stepTo(u, 102)
  eq(u.sched.pick[2], 3, "the set without a boss")
  eq(u.cache.bossN, 0, "no boss")
  stepTo(u, 200)
  eq(u.status, "running", "no win while walkers stand")
  local ws = enemies(u, WALKER)
  for i = 1, #ws - 1 do kill(u, ws[i]) end
  Sim.step(u)
  eq(u.status, "running", "one left")
  kill(u, ws[#ws])
  Sim.step(u)
  eq(u.status, "won", "every enemy dead")
  -- Before the last wave starts no boss rule holds.
  local e = run("PK_BOSS", 1)
  step(e)
  killAll(e)
  Sim.step(e)
  eq(e.status, "running", "an alternative still to pick wins nothing")
  eq(e.sched.remaining, 0, "nothing counted to come")
end)

---------------------------------------------------------------------------
-- Allocation and the tick budget

test("packs: step() allocates nothing while 500 bodies arrive in packs, and stays in the tick budget", function()
  local w = run("PK_MANY", 3)
  Sim.step(w)
  local kb = T.allocatedKB(function()
    for _ = 1, 120 do Sim.step(w) end
  end)
  eq(#enemies(w), 500, "500 enemies")
  check(kb == 0, ("step allocated %.3f KB over 120 ticks"):format(kb))
  local ticks = 150
  local t0 = os.clock()
  for _ = 1, ticks do Sim.step(w) end
  local per = (os.clock() - t0) * 1000 / ticks
  io.write(("     %.3f ms per tick\n"):format(per))
  eq(#enemies(w), 500, "all standing")
  check(per < 2, ("%.3f ms per tick is over the 2 ms bound"):format(per))
  -- Spawning a 20-pack costs little more than any tick.
  local v = run("PK_MANY", 4)
  local t1 = os.clock()
  for _ = 1, 80 do Sim.step(v) end
  local spawnPer = (os.clock() - t1) * 1000 / 80
  io.write(("     %.3f ms per tick while they spawn\n"):format(spawnPer))
  check(spawnPer < 2, ("%.3f ms per tick while spawning"):format(spawnPer))
end)

---------------------------------------------------------------------------
-- Restore checks

test("packs: restore refuses a schedule step() could not run on", function()
  local seed = 13
  local w = run("PK_ALTS", seed)
  stepTo(w, 805)
  check(Sim.restore(Sim.snapshot(w)), "a good snapshot")
  local p3, n = w.sched.pick[3], 0
  local function try(set, undo, msg, what)
    set()
    eq(reason(w), msg, what)
    undo()
    check(Sim.restore(Sim.snapshot(w)), "undone: " .. what)
    n = n + 1
  end
  try(function() w.sched.pick[3] = 4 end, function() w.sched.pick[3] = p3 end,
    "snapshot wave alternative out of range", "a pick past the alternatives")
  try(function() w.sched.pick[3] = 0 end, function() w.sched.pick[3] = p3 end,
    "snapshot wave alternative out of range", "a started wave without a pick")
  try(function() w.sched.pick[4] = 1 end, function() w.sched.pick[4] = 0 end,
    "snapshot wave alternative out of range", "a pick before the wave starts")
  -- A group of a passed-over alternative with spawns left.
  local other
  for gi = w.spec.waveG1[3], w.spec.waveG2[3] do
    if w.spec.groupAlt[gi] ~= p3 then other = gi end
  end
  try(function() w.sched.left[other] = 1 end, function() w.sched.left[other] = 0 end,
    "snapshot schedule out of range", "a passed-over group with spawns left")
  -- A group of a wave still to pick missing spawns.
  local later = w.spec.waveG1[4]
  try(function() w.sched.left[later] = 0 end, function() w.sched.left[later] = w.spec.groupCount[later] end,
    "snapshot schedule out of range", "a group still to pick that spawned")
  try(function() w.sched.remaining = w.sched.remaining + 1 end, function() w.sched.remaining = w.sched.remaining - 1 end,
    "snapshot schedule out of range", "spawns to come that are not the sum")
  try(function() w.sched.left[1] = -2 end, function() w.sched.left[1] = 0 end,
    "snapshot schedule out of range", "negative spawns left")
  eq(n, 7, "every case ran")
  -- Packs: spawns left a whole number of packs, at most the count.
  local f = run("PK_CLEAR", 2)
  step(f)
  f.sched.left[1], f.sched.remaining = 2, 3
  eq(reason(f), "snapshot schedule out of range", "a part of a pack")
  f.sched.left[1], f.sched.remaining = 9, 10
  eq(reason(f), "snapshot schedule out of range", "more than the count")
  f.sched.left[1], f.sched.remaining = 3, 4
  check(Sim.restore(Sim.snapshot(f)), "a whole pack")
  -- A last direction is a ray.
  local t = run("PK_TURN", 2)
  step(t)
  t.sched.lastDir[1] = 256
  eq(reason(t), "snapshot wave direction out of range", "past 255")
  t.sched.lastDir[1] = -1
  eq(reason(t), "snapshot wave direction out of range", "negative")
  t.sched.lastDir[1] = 255
  check(Sim.restore(Sim.snapshot(t)), "255")
end)

---------------------------------------------------------------------------
-- Compile checks and legacy content

test("packs: compile checks", function()
  local function wave(groups) return base({ { at = 0, groups = groups } }) end
  local function one(more) return wave({ g(K_WALKER, 12, 1, 0, more) }) end
  rejects(one({ pack = 0 }), "content field pack out of range")
  rejects(one({ pack = World.MAX_ENT + 1 }), "content field pack out of range")
  rejects(one({ pack = World.MAX_ENT }), "a pack is larger than the world")
  rejects(one({ pack = 5 }), "a group's count is not a whole number of packs")
  rejects(one({ pack = 12, rows = 0 }), "content field rows out of range")
  rejects(one({ pack = 4, rows = 5 }), "content field rows out of range")
  rejects(one({ rows = 2 }), "content field rows out of range")
  rejects(one({ arc = -1 }), "content field arc out of range")
  rejects(one({ arc = World.PACK_ARC_MAX + 1 }), "content field arc out of range")
  rejects(one({ turn = -1 }), "content field turn out of range")
  rejects(wave({ g(K_WALKER, 1, 1, 0), g(K_WALKER, 1, 1, 0, { turn = 256 }) }), "content field turn out of range")
  -- Rows: 100 units out, 3 a row, 140 at most.
  local s = accepts(wave({ g(K_WALKER, 14, 1, 0, { pack = 14, rows = 1 }) }), "a back row at 139")
  eq(s and s.groupRows[1], 1, "rows")
  rejects(wave({ g(K_WALKER, 15, 1, 0, { pack = 15, rows = 1 }) }), "a pack's back row starts outside the arena")
  rejects(base({ { at = 0, groups = { g(K_WALKER, 2, 1, 0, { pack = 2, rows = 1 }) } } }, function(c)
    c.rules.spawnRadius = 138
  end), "a pack's back row starts outside the arena")
  -- A short back row counts: 15 in rows of 2 is 8 rows.
  local function far(pack, rows)
    return base({ { at = 0, groups = { g(K_WALKER, pack, 1, 0, { pack = pack, rows = rows }) } } }, function(c)
      c.rules.spawnRadius = 120
    end)
  end
  rejects(far(15, 2), "a pack's back row starts outside the arena")
  accepts(far(14, 2), "7 rows from 120 end at 138")
  s = accepts(one({ pack = 12, rows = 5, arc = World.PACK_ARC_MAX }), "three rows, the widest arc")
  eq(s and s.groupPack[1] * 1000 + s.groupRows[1] * 10 + s.anyPack, 12051, "compiled")
  s = accepts(one({ arc = 3 }), "an arc on single spawns")
  eq(s and s.anyPack, 1, "a pack field alone")
  -- Turns.
  rejects(wave({ g(K_WALKER, 1, 1, 0, { turn = 128 }) }), "a relative direction has no event before it")
  rejects(wave({ g(K_WALKER, 1, 1, 5), g(K_WALKER, 1, 1, 4, { turn = 128 }) }),
    "a relative direction has no event before it")
  rejects(wave({ g(K_WALKER, 1, 1, 0, { turn = 1 }), g(K_WALKER, 1, 1, 0) }),
    "a relative direction has no event before it")
  s = accepts(wave({ g(K_WALKER, 1, 1, 4), g(K_WALKER, 1, 1, 4, { turn = 128 }), g(K_WALKER, 1, 1, 9, { turn = 0 }) }),
    "turns after an event at the same tick, and a chain")
  eq(s and s.groupTurn[1] * 1000000 + s.groupTurn[2] * 1000 + s.groupTurn[3], -1000000 + 128000, "turns")
  eq(s and s.anyTurn * 10 + s.anyPack, 11, "turn content takes the pack path")
  rejects(base({ { at = 0, alts = { alt(g(K_WALKER, 1, 1, 0)), alt(g(K_WALKER, 1, 1, 0, { turn = 128 })) } } }),
    "a relative direction has no event before it")
  rejects(base({ { at = 0, groups = { g(K_WALKER, 1, 1, 0) } }, { at = 10, groups = { g(K_WALKER, 1, 1, 0, { turn = 7 }) } } }),
    "a relative direction has no event before it")
  -- Alternatives.
  local A, B = alt(g(K_WALKER, 1, 1, 0)), alt(g(K_WALKER, 2, 1, 0))
  rejects(base({ { at = 0, groups = { g(K_WALKER, 1, 1, 0) }, alts = { A, B } } }), "a wave lists both groups and alternatives")
  rejects(base({ { at = 0, alts = { A } } }), "a wave's alternatives are 2 to 16")
  rejects(base({ { at = 0, alts = {} } }), "a wave's alternatives are 2 to 16")
  local many = {}
  for i = 1, World.ALT_MAX + 1 do many[i] = alt(g(K_WALKER, i, 1, 0)) end
  rejects(base({ { at = 0, alts = many } }), "a wave's alternatives are 2 to 16")
  many[World.ALT_MAX + 1] = nil
  s = accepts(base({ { at = 0, alts = many } }), "16 alternatives")
  eq(s and s.waveAlts[1], 16, "16")
  rejects(base({ { at = 0, alts = { A, { at = 0, groups = { g(K_WALKER, 1, 1, 0) } } } } }),
    "an alternative sets its wave's start or scale")
  rejects(base({ { at = 0, alts = { A, { scale = 10000, groups = { g(K_WALKER, 1, 1, 0) } } } } }),
    "an alternative sets its wave's start or scale")
  rejects(base({ { at = 0, alts = { A, { groups = {} } } } }), "an alternative holds no group")
  rejects(base({ { at = 0, alts = { A, {} } } }), "an alternative holds no group")
  rejects(base({ { at = 0, alts = { A, alt(g(99, 1, 1, 0)) } } }), "wave group names an unknown enemy")
  rejects(base({ { at = 0, alts = { A, alt(g(K_WALKER, 3, 1, 0, { pack = 2 })) } } }),
    "a group's count is not a whole number of packs")
  s = accepts(base({ { at = 0, groups = { g(K_WALKER, 1, 1, 0) } },
    { at = 10, scale = 15000, alts = { A, alt(g(K_BOSS_A, 1, 1, 0), g(K_BOSS_B, 1, 1, 5)) } } }), "two alternatives")
  if s then
    eq(table.concat({ s.anyAlts, s.lastAltWave, s.waveAlts[1], s.waveAlts[2], s.waveG1[2], s.waveG2[2] }, " "),
      "1 2 0 2 2 4", "the waves")
    eq(table.concat({ s.groupAlt[1], s.groupAlt[2], s.groupAlt[3], s.groupAlt[4] }, " "), "0 1 2 2", "the groups")
    eq(table.concat({ s.groupAt[3], s.groupAt[4], s.bossGroupN, s.altBossN[1], s.altBossN[2] }, " "), "10 15 2 0 2",
      "the bosses")
    eq(s.anyPack, 0, "no pack field")
  end
end)

test("packs: compile takes a back row exactly 140 units out and refuses one a row farther", function()
  local function ring(radius, groups)
    return base({ { at = 0, groups = groups } }, function(c) c.rules.spawnRadius = radius end)
  end
  local function rowsOfOne(n) return { g(K_WALKER, n, 1, 0, { pack = n, rows = 1 }) } end
  eq(101 * SUB + 13 * STEP, World.SPAWN_MAX, "14 rows from 101 end at 140")
  accepts(ring(101, rowsOfOne(14)), "a back row at 140")
  rejects(ring(101, rowsOfOne(15)), "a pack's back row starts outside the arena")
  accepts(ring(140, { g(K_WALKER, 3, 1, 0) }), "plain spawns on a ring at 140")
  accepts(ring(140, { g(K_WALKER, 4, 1, 0, { pack = 4, arc = 3 }) }), "a one-row pack on a ring at 140")
  rejects(ring(140, rowsOfOne(2)), "a pack's back row starts outside the arena")
end)

test("alternatives: compile refuses alternatives that are not lists of group sets, or leave a gap", function()
  local A, B = alt(g(K_WALKER, 1, 1, 0)), alt(g(K_WALKER, 2, 1, 0))
  local C = alt(g(K_WALKER, 3, 1, 0))
  local function alts(list) return base({ { at = 0, alts = list } }) end
  rejects(alts(5), "a wave's alternatives are not a list")
  rejects(alts({ A, 5 }), "an alternative holds no group")
  rejects(alts({ A, { groups = 3 } }), "an alternative holds no group")
  rejects(alts({ A, B, nil, C }), "a wave's alternatives leave a gap")
  local gapped = { A, B }
  gapped[World.ALT_MAX + 1] = C
  rejects(alts(gapped), "a wave's alternatives leave a gap")
  rejects(alts({ A, nil, B }), "a wave's alternatives leave a gap")
  local s = accepts(alts({ A, B, C }), "three alternatives")
  eq(s and s.waveAlts[1], 3, "all three")
end)

-- A set on the shared roster, whichever roster the classes play.
local ON_SHARED = T.sharedSet("PALADIN")

test("packs: no class off the roster, the fixture or the test content uses packs, turns or alternatives", function()
  -- A class set on Content.roster uses them by design.
  local names = { "TEST", ON_SHARED }
  for _, class in ipairs(ns.Content.classes) do
    local set = ns.Content.sets[class]
    if set and set.enemies ~= ns.Content.roster.enemies then names[#names + 1] = class end
  end
  local specs = {}
  for _, name in ipairs(names) do specs[#specs + 1] = { name, Sim.compile(ns.Content.sets[name]) } end
  specs[#specs + 1] = { "the fixture", Sim.compile(ns.Content.fixture) }
  for _, p in ipairs(specs) do
    local name, s = p[1], p[2]
    eq(table.concat({ s.anyPack, s.anyTurn, s.anyAlts, s.lastAltWave }, " "), "0 0 0 0", name)
    for gi = 1, s.groupN do
      eq(table.concat({ s.groupPack[gi], s.groupRows[gi], s.groupArc[gi], s.groupTurn[gi], s.groupAlt[gi] }, " "),
        "1 1 0 -1 0", name .. " group " .. gi)
    end
    for k = 1, s.waveN do eq(s.waveAlts[k], 0, name .. " wave " .. k) end
  end
end)
