-- Deaths that spawn and fuses: an enemy with deathEnemy spawns deathCount
-- enemies of that kind where it fell, at the end of the tick, however it
-- died; an enemy with fuse dies with its first attack once that attack
-- has resolved. Places, scale, exactly once, the wave clear, the draft,
-- the win rules, a full world, many deaths in one tick, triggers and
-- counters, the defences a fuse meets, determinism and restores, the
-- tick budget, compile checks and legacy content left as it was. Built
-- on small content of its own, registered at load as Content.sets.DS_*.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local World, Effect, Int, Buff = Sim.World, Sim.Effect, Sim.Int, Sim.Buff
local test, eq, check = T.test, T.eq, T.check

local SUB = World.SUB
local NEAR = { { filter = D.F_ANY, score = D.S_NEAREST } }
local RING = 100 * SUB
-- Enemy specs: a splitter into 4 rats, the rat, a sapper (fuse), a sapper
-- that splits into 3 rats, a boss that splits into 5 rats, an elite that
-- splits into 2 rats, a grunt, a still body, a ranged sapper and a sapper
-- of 1 health.
local SPLITTER, RAT, SAPPER, BOMB, BOSS, ELITE, GRUNT, STILL, SHOOTER, FRAIL = 1, 2, 3, 4, 5, 6, 7, 8, 9, 10
local K = { 2, 3, 4, 5, 6, 7, 8, 9, 10, 11 }
-- Abilities: a strike, an area over the whole board, a status button, a
-- pet summon, a disarm (each fires only when a test readies it), the
-- ultimate and the placeable ward.
local STRIKE, AREA, DOT_ROW, SUMMON, ULT, DISARM, PLACE = 1, 2, 3, 4, 5, 8, 9
local DOT, SHIELD, DEATHS, KILLS = 1, 1, 1, 2
local CONTACT = (8 + 3) * SUB

local function enemy(kind, more)
  local e = { kind = kind, hp = 100, armor = 0, radius = 3, speed = 100, damage = 0, cooldown = 20, range = 0 }
  for k, v in pairs(more or {}) do
    if v == false then e[k] = nil else e[k] = v end
  end
  return e
end

local function button(id, more)
  local a = { id = id, act = D.ACT_STRIKE, cd = 1000, delay = 100000, range = 99, school = D.FROST,
    tags = D.TAG_SPELL, power = 1000000, sel = NEAR }
  for k, v in pairs(more or {}) do a[k] = v end
  return a
end

-- A tower of 1,000,000 health and no Armor or crits, whose rows fire only
-- when a test readies them; counters of enemy deaths and of kills; the
-- enemies above;
-- one wave far off. extra(c) adjusts the content.
local function base(extra)
  local c = {
    rules = { spawnRadius = 100, armorK = 100 },
    unit = 100,
    tower = { kind = 1, x = 0, y = 0, radius = 8, hp = 1000000, armor = 0, abilities = { 1, 2, 3, 4, 8 },
      mods = { { stat = D.M_CRIT, value = -500 } }, placeable = PLACE, ultimate = ULT,
      triggers = { { on = D.ON_DEATH, effect = D.EFF_COUNTER, a = DEATHS, b = 1 },
        { on = D.ON_KILL, effect = D.EFF_COUNTER, a = KILLS, b = 1 } } },
    abilities = {
      button(STRIKE),
      { id = AREA, act = D.ACT_AREA, cd = 1000, delay = 100000, radius = 99, school = D.FIRE, power = 1000000 },
      button(DOT_ROW, { power = 0, status = DOT }),
      { id = SUMMON, act = D.ACT_SUMMON, cd = 1000, delay = 100000, school = D.NATURE, pet = 701, count = 1 },
      { id = ULT, act = D.ACT_AREA, cd = 1, radius = 99, school = D.FIRE, tags = D.TAG_SPELL + D.TAG_ULT,
        power = 1000000 },
      { id = 6, act = D.ACT_STRIKE, cd = 1000, delay = 100000, range = 3, school = D.PHYSICAL, power = 0, sel = NEAR },
      button(DISARM, { power = 0, atkSlowBp = 10000, atkSlowTicks = 60 }),
      { id = PLACE, act = D.ACT_PLACE, ward = 601, range = 99, cd = 1, school = D.NATURE },
    },
    statuses = { { id = DOT, duration = 100, period = 5, power = 1000000, school = D.SHADOW } },
    buffs = { { id = SHIELD, duration = 100000, shield = 1, shieldBp = 1000 } },
    counters = { { id = DEATHS, cap = 1000000, store = 1 }, { id = KILLS, cap = 1000000, store = 1 } },
    wards = { { id = 601, kind = 851, hpBp = 1000 } },
    pets = { { id = 701, kind = 861, hp = 1000, speed = 100, reach = 3, abilities = { 6 } } },
    enemies = {
      enemy(K[SPLITTER], { deathEnemy = K[RAT], deathCount = 4 }),
      enemy(K[RAT], { hp = 50, radius = 2 }),
      enemy(K[SAPPER], { damage = 40, fuse = 1 }),
      enemy(K[BOMB], { damage = 40, fuse = 1, deathEnemy = K[RAT], deathCount = 3 }),
      enemy(K[BOSS], { radius = 4, flags = D.FLAG_BOSS, deathEnemy = K[RAT], deathCount = 5 }),
      enemy(K[ELITE], { flags = D.FLAG_ELITE, deathEnemy = K[RAT], deathCount = 2 }),
      enemy(K[GRUNT]),
      enemy(K[STILL], { hp = 1000000000, speed = 1 }),
      enemy(K[SHOOTER], { damage = 40, range = 30, fuse = 1 }),
      enemy(K[FRAIL], { hp = 1, damage = 40, fuse = 1 }),
    },
    waves = { { at = 100000, groups = { { enemy = K[GRUNT], count = 1, every = 1, delay = 0 } } } },
  }
  if extra then extra(c) end
  return c
end

local sets = ns.Content.sets
sets.DS_BASE = base()
-- Every melee hit taken reflects whole.
sets.DS_REFLECT = base(function(c)
  c.tower.triggers[3] = { on = D.ON_HIT_TAKEN, effect = D.EFF_REFLECT, b = 10000 }
end)
-- The tower dodges, or blocks, every melee hit; a dodge and a block each
-- count.
local DODGES = 3
local function avoiding(stat)
  return base(function(c)
    c.tower.mods[2] = { stat = stat, value = 10000 }
    c.counters[3] = { id = DODGES, cap = 1000 }
    c.tower.triggers[3] = { on = stat == D.M_DODGE and D.ON_DODGE or D.ON_BLOCK, effect = D.EFF_COUNTER, a = DODGES,
      b = 1 }
  end)
end
sets.DS_DODGE = avoiding(D.M_DODGE)
sets.DS_BLOCK = avoiding(D.M_BLOCK)
-- The same content with neither field on any enemy.
sets.DS_LEGACY = base(function(c)
  for _, e in ipairs(c.enemies) do e.deathEnemy, e.deathCount, e.fuse = nil, nil, nil end
end)

local function g(kind, count, every, delay)
  return { enemy = kind, count = count, every = every, delay = delay }
end

-- Wave 1 (scale 15000): one splitter; wave 2 (scale 30000) at 200: one
-- grunt; wave 3 at 400, the last: a boss splitter. With a card, so a
-- draft opens after waves 1 and 2.
sets.DS_WAVES = base(function(c)
  c.waves = {
    { at = 0, scale = 15000, groups = { g(K[SPLITTER], 1, 1, 0) } },
    { at = 200, scale = 30000, groups = { g(K[GRUNT], 1, 1, 0) } },
    { at = 400, groups = { g(K[BOSS], 1, 1, 0) } },
  }
  c.abilities[#c.abilities + 1] = { id = 7, act = D.ACT_STRIKE, cd = 1, passive = 1, range = 50, school = D.NATURE,
    tags = D.TAG_SPELL, power = 0, sel = NEAR }
  c.cards = { { id = 9001, kind = D.CARD_TALENT, icon = 1, abilities = { 7 } } }
end)
-- The same waves, the splitter a grunt, the boss a plain one.
sets.DS_WAVES_PLAIN = base(function(c)
  c.waves = {
    { at = 0, scale = 15000, groups = { g(K[GRUNT], 1, 1, 0) } },
    { at = 200, scale = 30000, groups = { g(K[GRUNT], 1, 1, 0) } },
    { at = 400, groups = { g(K[BOSS], 1, 1, 0) } },
  }
  c.enemies[BOSS].deathEnemy, c.enemies[BOSS].deathCount = nil, nil
  c.abilities[#c.abilities + 1] = { id = 7, act = D.ACT_STRIKE, cd = 1, passive = 1, range = 50, school = D.NATURE,
    tags = D.TAG_SPELL, power = 0, sel = NEAR }
  c.cards = { { id = 9001, kind = D.CARD_TALENT, icon = 1, abilities = { 7 } } }
end)
-- The rat listed first, so a split's adds are the roster's first enemy.
sets.DS_FIRST = base(function(c)
  c.enemies[SPLITTER], c.enemies[RAT] = c.enemies[RAT], c.enemies[SPLITTER]
end)
-- A death trigger that hears only a death at low health (the dead read
-- as they died).
local LOWS = 3
sets.DS_LOW = base(function(c)
  c.counters[3] = { id = LOWS, cap = 1000 }
  c.tower.triggers[3] = { on = D.ON_DEATH, mark = D.MARK_LOW, effect = D.EFF_COUNTER, a = LOWS, b = 1 }
end)
-- A last wave of one splitter and no boss.
sets.DS_LAST = base(function(c)
  c.waves = { { at = 0, groups = { g(K[SPLITTER], 1, 1, 0) } } }
end)

-- A run of splitters, sappers, bombs, an elite and a boss that splits,
-- against a tower whose strike and area kill them and that reflects.
sets.DS_RUN = base(function(c)
  c.abilities[STRIKE] = button(STRIKE, { cd = 6, delay = 0, power = 20000 })
  c.abilities[AREA] = { id = AREA, act = D.ACT_AREA, cd = 37, delay = 0, radius = 30, school = D.FIRE, power = 6000 }
  c.abilities[DOT_ROW] = button(DOT_ROW, { cd = 23, delay = 0, power = 0, status = DOT })
  c.statuses[1] = { id = DOT, duration = 60, period = 10, power = 300, school = D.SHADOW }
  c.tower.triggers[3] = { on = D.ON_HIT_TAKEN, effect = D.EFF_REFLECT, b = 10000 }
  for _, e in ipairs(c.enemies) do
    if e.hp == 100 then e.hp = 300 end
  end
  c.enemies[SAPPER].hp = 3000
  c.waves = {
    { at = 0, groups = { g(K[SPLITTER], 6, 25, 0), g(K[SAPPER], 6, 30, 10), g(K[GRUNT], 4, 40, 5) } },
    { at = 250, scale = 14000, groups = { g(K[BOMB], 6, 20, 0), g(K[ELITE], 2, 60, 10), g(K[SHOOTER], 3, 50, 0) } },
    { at = 500, groups = { g(K[BOSS], 1, 1, 0), g(K[SPLITTER], 4, 30, 0) } },
  }
end)

local function run(class, seed)
  return Sim.newRun({ seed = seed or 7, keystone = 1, class = class })
end

-- Steps once; returns the events of the step, as tables.
local function step(w)
  Sim.drainEvents(w, function() end)
  Sim.step(w)
  local out = {}
  Sim.drainEvents(w, function(kind, a, b, x, y, v) out[#out + 1] = { kind = kind, a = a, b = b, x = x, y = y, v = v } end)
  return out
end

local function only(evs, kind, a)
  local out = {}
  for _, e in ipairs(evs) do
    if e.kind == kind and (a == nil or e.a == a) then out[#out + 1] = e end
  end
  return out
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

-- An enemy of spec e on ray dir at dist units, still unless given a speed.
local function onRay(w, e, dir, dist, speed)
  local s = World.spawnEnemy(w, e, dir, dist * SUB)
  w.ent.speed[s] = speed or 0
  return s
end

local function rowOf(w, id) return T.ownedRow(w, id, w.towerSlot) end

-- Readies ability id and steps once (it fires after the enemies' phase).
local function press(w, id)
  w.abl.acc[rowOf(w, id)] = 0
  return step(w)
end

local function kill(w, s)
  check(Effect.damage(w, w.towerSlot, s, 1000000000, 0), "the enemy dies")
end

local function deaths(w) return w.ctr.value[w.spec.counterIndex[DEATHS]] end
local function kills(w) return w.ctr.value[w.spec.counterIndex[KILLS]] end

-- The distance from the tower of an enemy that fell at (x, y), at most
-- the spawn ring.
local function fellAt(x, y)
  local d = Int.isqrt(x * x + y * y)
  if d > RING then d = RING end
  return d
end

-- The ray of the k-th add beside ray dir.
local function beside(dir, k)
  local off = 4 * math.floor((k + 1) / 2)
  if k % 2 == 0 then off = -off end
  return (dir + off) % 256
end

-- The adds of a split: the spawn events after the split event of dead
-- id, up to the next split or the end.
local function addsOf(evs, id)
  local out, on = {}, false
  for _, e in ipairs(evs) do
    if e.kind == "split" then on = e.a == id
    elseif on and e.kind == "spawn" then out[#out + 1] = e end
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

-- Checks the split of the enemy of id that fell at dist on ray dir in the
-- step whose events are evs: one split event, count adds of spec e on the
-- rays beside dir at dist, with hp health each.
local function splitAt(w, evs, id, dir, dist, e, count, hp, what)
  local sp = only(evs, "split", id)
  eq(#sp, 1, what .. ": one split event")
  if #sp ~= 1 then return end
  eq(sp[1].b, count, what .. ": its count")
  eq(sp[1].v, w.spec.enemies[e].kind, what .. ": the adds' kind")
  local adds = addsOf(evs, id)
  eq(#adds, count, what .. ": adds")
  for k, a in ipairs(adds) do
    local s = slotOf(w, a.a)
    check(s > 0 and w.ent.alive[s], what .. ": add " .. k .. " stands")
    eq(w.ent.spec[s], e, what .. ": add " .. k .. " spec")
    eq(a.b, w.spec.enemies[e].kind, what .. ": add " .. k .. " kind")
    eq(w.ent.dir[s], beside(dir, k), what .. ": add " .. k .. " ray")
    eq(w.ent.dist[s], dist, what .. ": add " .. k .. " distance")
    eq(w.ent.x[s], Int.floorDiv(Int.UX[beside(dir, k) + 1] * dist, Int.UNIT), what .. ": add " .. k .. " x")
    eq(w.ent.y[s], Int.floorDiv(Int.UY[beside(dir, k) + 1] * dist, Int.UNIT), what .. ": add " .. k .. " y")
    eq(w.ent.hp[s], hp, what .. ": add " .. k .. " health")
    eq(w.ent.maxHp[s], hp, what .. ": add " .. k .. " maximum")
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
  return ok and err
end

-- Places the ward at (x, y) units; returns its slot.
local function placeWard(w, x, y)
  check(Sim.queueInput(w, "place", x * SUB, y * SUB), "placed")
  step(w)
  for i = 1, w.ent.orderN do
    local s = w.ent.order[i]
    if w.ent.alive[s] and w.ent.role[s] == D.ROLE_WARD then return s end
  end
  error("no ward placed")
end

---------------------------------------------------------------------------
-- Spawn on death

test("death spawns: every way of dying spawns the adds once, where it fell, beside its ray", function()
  local cases = {
    { "a hit", "DS_BASE", function(w) return press(w, STRIKE) end },
    { "an area", "DS_BASE", function(w) return press(w, AREA) end },
    { "a status tick", "DS_BASE", function(w, s)
      local id = w.ent.id[s]
      Effect.applyStatus(w, s, w.spec.statusIndex[DOT], 1000000, 100)
      local evs = {}
      for _ = 1, 6 do
        for _, e in ipairs(step(w)) do evs[#evs + 1] = e end
        if w.ent.id[s] ~= id or not w.ent.alive[s] then break end
      end
      return evs
    end },
    { "the ultimate", "DS_BASE", function(w)
      check(Sim.queueInput(w, "ult"), "ultimate queued")
      return step(w)
    end },
    { "a reflect", "DS_REFLECT", function(w, s)
      w.ent.damage[s] = 1000
      return step(w)
    end, 11 },
  }
  for _, case in ipairs(cases) do
    local what, class, how = case[1], case[2], case[3]
    for _, dir in ipairs({ 0, 3, 77, 254 }) do
      local w = run(class)
      local s = onRay(w, SPLITTER, dir, case[4] or 40)
      local id, x, y = w.ent.id[s], w.ent.x[s], w.ent.y[s]
      local dist = fellAt(x, y)
      local evs = how(w, s)
      check(not w.ent.alive[s] or w.ent.id[s] ~= id, what .. ": it died")
      eq(#only(evs, "death", id), 1, what .. ": one death")
      splitAt(w, evs, id, dir, dist, RAT, 4, 50, what .. ", ray " .. dir)
      local sp = only(evs, "split", id)[1]
      if sp then
        eq(sp.x, x, what .. ": the split where it fell, x")
        eq(sp.y, y, what .. ": and y")
      end
      eq(#enemies(w, RAT), 4, what .. ": four rats")
      eq(w.enemyCount, 4, what .. ": the adds count as enemies")
      eq(deaths(w), 1, what .. ": one death heard")
      local hit = what ~= "a status tick" and what ~= "a reflect"
      eq(kills(w), hit and 1 or 0, what .. ": a kill only for a hit")
      eq(w.cache.split.n, 0, what .. ": nothing left to spawn")
      -- Nothing more on the next ticks.
      for _ = 1, 3 do eq(#only(step(w), "split"), 0, what .. ": exactly once") end
      eq(#enemies(w, RAT), 4, what .. ": still four")
    end
  end
end)

test("death spawns: a split whose adds are the roster's first enemy spawns them", function()
  local w = run("DS_FIRST")
  eq(w.spec.enemies[2].deathEnemy, 1, "the add resolves to spec 1")
  eq(w.spec.enemies[2].deathCount, 4, "its count")
  local s = onRay(w, 2, 30, 40)
  local id, x, y = w.ent.id[s], w.ent.x[s], w.ent.y[s]
  local evs = press(w, STRIKE)
  check(not w.ent.alive[s] or w.ent.id[s] ~= id, "it died")
  splitAt(w, evs, id, 30, fellAt(x, y), 1, 4, 50, "a split into spec 1")
  eq(#enemies(w, 1), 4, "four rats")
  eq(w.enemyCount, 4, "the adds count as enemies")
end)

test("death spawns: a fuse death spawns too, after its explode and death events", function()
  local w = run("DS_BASE")
  local s = onRay(w, BOMB, 9, 11, 100)
  local id, x, y = w.ent.id[s], w.ent.x[s], w.ent.y[s]
  local evs = step(w)
  local order = {}
  for _, e in ipairs(evs) do
    if (e.a == id and (e.kind == "explode" or e.kind == "death" or e.kind == "split")) or e.kind == "spawn" then
      order[#order + 1] = e.kind
    end
  end
  eq(table.concat(order, " "), "explode death split spawn spawn spawn", "the event order")
  splitAt(w, evs, id, 9, fellAt(x, y), RAT, 3, 50, "a fuse")
end)

test("death spawns: the adds appear at the end of the tick, run their first phase on the next, at the wave's scale", function()
  local w = run("DS_BASE")
  local s = onRay(w, SPLITTER, 20, 60)
  local other = onRay(w, GRUNT, 20 + 4, 61)
  local oid = w.ent.id[other]
  local d = fellAt(w.ent.x[s], w.ent.y[s])
  local evs = press(w, AREA)
  -- The area hit the splitter and the grunt once each, no add.
  local hits = only(evs, "hit", w.ent.id[w.towerSlot])
  eq(#hits, 2, "the area hits the two it found")
  eq(#only(evs, "death", oid), 1, "the grunt died too")
  local rats = enemies(w, RAT)
  eq(#rats, 4, "the rats")
  for _, r in ipairs(rats) do eq(w.ent.dist[r], d, "standing where the splitter fell") end
  step(w)
  for _, r in ipairs(rats) do eq(w.ent.dist[r], d - 100, "they walk on the next tick") end
  -- At the wave's scale: before any wave, 10000.
  check(w.ent.hp[rats[1]] == 50, "unscaled before a wave")
  -- In a wave of scale 15000, then 30000.
  local v = run("DS_WAVES")
  step(v)
  local sp = enemies(v, SPLITTER)[1]
  eq(v.ent.hp[sp], 150, "the splitter at wave 1's scale")
  kill(v, sp)
  step(v)
  for _, r in ipairs(enemies(v, RAT)) do eq(v.ent.hp[r], 75, "rats at wave 1's scale") end
  local u = run("DS_WAVES")
  step(u)
  local sp2 = enemies(u, SPLITTER)[1]
  u.ent.speed[sp2] = 0
  u.ent.hp[sp2] = 1000000
  u.ent.maxHp[sp2] = 1000000
  while u.wave < 2 do
    if u.draft.open == 1 then check(Sim.queueInput(u, "pick", 0), "skip") end
    Sim.step(u)
  end
  kill(u, sp2)
  step(u)
  local r2 = enemies(u, RAT)
  eq(#r2, 4, "rats in wave 2")
  for _, r in ipairs(r2) do eq(u.ent.hp[r], 150, "at the current wave's scale, not the splitter's") end
  for _, r in ipairs(r2) do eq(u.ent.damage[r], 0, "damage scaled from 0") end
end)

test("death spawns: an enemy off its ray splits beside the ray nearest it; one behind the ring on the ring", function()
  local w = run("DS_BASE")
  local ward = placeWard(w, 40, 0)
  local s = onRay(w, SPLITTER, 64, 50, 100)
  Effect.applyTaunt(w, s, ward, 100000)
  for _ = 1, 20 do step(w) end
  eq(w.ent.seek[s], 1, "it left its ray")
  w.ent.speed[s] = 0
  local dx, dy = w.ent.x[s], w.ent.y[s]
  local ray = Int.rayOf(dx, dy)
  check(ray ~= 64, "a ray of its own now: " .. ray)
  local d = Int.isqrt(dx * dx + dy * dy)
  local id = w.ent.id[s]
  local evs = press(w, STRIKE)
  splitAt(w, evs, id, ray, d, RAT, 4, 50, "off its ray")
  -- Behind the spawn ring.
  local v = run("DS_BASE")
  local b = onRay(v, SPLITTER, 100, 120)
  local bid = v.ent.id[b]
  kill(v, b)
  local bevs = step(v)
  splitAt(v, bevs, bid, 100, RING, RAT, 4, 50, "behind the ring")
  -- At contact, inside the adds' own stop distance: they attack there.
  local u = run("DS_BASE")
  local c = onRay(u, SPLITTER, 5, 11)
  local cid, cd = u.ent.id[c], fellAt(u.ent.x[c], u.ent.y[c])
  splitAt(u, press(u, STRIKE), cid, 5, cd, RAT, 4, 50, "at contact")
end)

test("death spawns: the adds keep the wave from clearing and the draft from opening", function()
  local function clearTick(class)
    local w = run(class)
    step(w)
    eq(w.wave, 1, "wave 1")
    for _, s in ipairs(enemies(w)) do kill(w, s) end
    local t0 = w.tick
    step(w)
    return w, t0
  end
  -- Without a split: the kill clears the wave and the draft opens at once.
  local p, p0 = clearTick("DS_WAVES_PLAIN")
  eq(p.draft.open, 1, "a plain kill opens the draft")
  check(p.shift > 0, "and moves the schedule")
  eq(p0, 1, "on the tick after the kill")
  -- With a split: the rats hold both.
  local w = clearTick("DS_WAVES")
  eq(#enemies(w, RAT), 4, "four rats")
  eq(w.shift, 0, "no early clear")
  eq(w.draft.open, 0, "no draft")
  for _ = 1, 20 do
    step(w)
    eq(w.draft.open, 0, "no draft while they stand")
  end
  local rats = enemies(w, RAT)
  for i = 1, 3 do kill(w, rats[i]) end
  step(w)
  eq(w.draft.open, 0, "one rat holds it")
  eq(#only(step(w), "split"), 0, "a rat spawns nothing")
  kill(w, rats[4])
  step(w)
  eq(w.draft.open, 1, "the last rat's death clears the wave")
  check(w.shift > 0, "early")
end)

test("death spawns: the last wave's boss that splits wins the run; a plain last wave waits for its adds", function()
  -- The boss of the last wave.
  local w = run("DS_WAVES")
  while w.wave < 3 do
    if w.draft.open == 1 then check(Sim.queueInput(w, "pick", 0), "skip") end
    for _, s in ipairs(enemies(w)) do kill(w, s) end
    Sim.step(w)
  end
  step(w)
  local b = enemies(w, BOSS)
  eq(#b, 1, "the boss stands")
  eq(w.cache.bossN, 1, "counted")
  local before = assert(Sim.restore(Sim.snapshot(w)))
  local bid = w.ent.id[b[1]]
  kill(w, b[1])
  local evs = step(w)
  eq(#only(evs, "split", bid), 1, "the boss splits")
  eq(#enemies(w, RAT), 5, "into five rats")
  eq(w.status, "won", "the run is won with its adds standing")
  kill(before, enemies(before, BOSS)[1])
  Sim.step(before)
  eq(Sim.hash(before), Sim.hash(w), "restored before the kill, the same win")
  -- A last wave without a boss.
  local v = run("DS_LAST")
  step(v)
  kill(v, enemies(v, SPLITTER)[1])
  step(v)
  eq(v.status, "running", "no win while the rats stand")
  eq(v.sched.remaining, 0, "nothing scheduled to come")
  local rats = enemies(v, RAT)
  eq(#rats, 4, "four rats")
  for i = 1, 3 do kill(v, rats[i]) end
  step(v)
  eq(v.status, "running", "one left")
  kill(v, rats[4])
  step(v)
  eq(v.status, "won", "won once every add is dead")
end)

test("death spawns: an elite splits as any enemy; the adds are never bosses and never split", function()
  local w = run("DS_BASE")
  local e = onRay(w, ELITE, 30, 50)
  local id, d = w.ent.id[e], fellAt(w.ent.x[e], w.ent.y[e])
  local evs = press(w, STRIKE)
  splitAt(w, evs, id, 30, d, RAT, 2, 50, "an elite")
  eq(w.cache.bossN, 0, "no boss")
  -- Rats dying spawn nothing.
  evs = press(w, AREA)
  eq(#only(evs, "death"), 2, "both rats die")
  eq(#only(evs, "split"), 0, "no chain")
  eq(w.enemyCount, 0, "none left")
end)

test("death spawns: a world too full spawns what fits, the dead's own slot included", function()
  for _, free in ipairs({ 0, 1, 2, 3, 10 }) do
    local w = run("DS_BASE")
    local s = onRay(w, SPLITTER, 50, 50)
    local id, d = w.ent.id[s], fellAt(w.ent.x[s], w.ent.y[s])
    -- The tower, the splitter and the stills fill all but free slots.
    local n = World.MAX_ENT - 2 - free
    for i = 1, n do onRay(w, STILL, i % 256, 90) end
    eq(w.ent.freeN + World.MAX_ENT - w.ent.top, free, "free slots")
    local evs = press(w, STRIKE)
    local fit = free + 1
    if fit > 4 then fit = 4 end
    splitAt(w, evs, id, 50, d, RAT, fit, 50, "free " .. free)
    eq(w.ent.freeN + World.MAX_ENT - w.ent.top, free + 1 - fit, "the slots they took")
    eq(w.enemyCount, n + fit, "counted")
  end
  -- Full, two splitters die: the first takes both freed slots.
  local w = run("DS_BASE")
  local a = onRay(w, SPLITTER, 10, 50)
  local b = onRay(w, SPLITTER, 90, 50)
  local aid, bid = w.ent.id[a], w.ent.id[b]
  for i = 1, World.MAX_ENT - 3 do onRay(w, STILL, i % 256, 90) end
  kill(w, a)
  kill(w, b)
  local evs = step(w)
  eq(only(evs, "split", aid)[1].b, 2, "the first death's split takes what fits")
  eq(only(evs, "split", bid)[1].b, 0, "the second gets nothing, with its event")
end)

test("death spawns: 50 splitters killed by one area spawn 200 rats, dropping nothing and allocating nothing", function()
  local w = run("DS_BASE")
  local ids = {}
  for i = 1, 50 do
    local s = onRay(w, SPLITTER, (i * 37) % 256, 20 + i)
    ids[#ids + 1] = w.ent.id[s]
  end
  for i = 1, 200 do onRay(w, GRUNT, (i * 11) % 256, 95, 0) end
  for _, s in ipairs(enemies(w, GRUNT)) do
    w.ent.hp[s], w.ent.maxHp[s] = 1000000000, 1000000000
  end
  step(w)
  Sim.drainEvents(w, function() end)
  w.abl.acc[rowOf(w, AREA)] = 0
  local kb = T.allocatedKB(function() Sim.step(w) end)
  check(kb == 0, ("the step allocated %.3f KB"):format(kb))
  local evs = {}
  Sim.drainEvents(w, function(kind, a, b, x, y, v) evs[#evs + 1] = { kind = kind, a = a, b = b, x = x, y = y, v = v } end)
  eq(w.events.dropped, 0, "no event dropped")
  eq(w.cache.trq.dropped, 0, "no trigger entry dropped")
  eq(#only(evs, "split"), 50, "50 splits")
  eq(#only(evs, "spawn"), 200, "200 rats")
  eq(#enemies(w, RAT), 200, "standing")
  eq(deaths(w), 50, "50 deaths heard")
  -- In the order they died: the area's hit order.
  local order = {}
  for _, e in ipairs(evs) do
    if e.kind == "death" then order[#order + 1] = e.a end
  end
  local splits = only(evs, "split")
  for i = 1, 50 do eq(splits[i].a, order[i], "split " .. i .. " in death order") end
  for i = 1, 50 do eq(#addsOf(evs, splits[i].a), 4, "four adds each") end
  eq(w.cache.split.n, 0, "nothing left to spawn")
  -- And the next area kills the 200 rats, which spawn nothing.
  w.abl.acc[rowOf(w, AREA)] = 0
  local evs2 = step(w)
  eq(#only(evs2, "death"), 200, "the rats die")
  eq(#only(evs2, "split"), 0, "and spawn nothing")
  eq(deaths(w), 250, "every death heard")
end)

test("death spawns: deaths inside the enemies' phase leave the walk intact", function()
  -- Splitters at contact reflect-killed one after another, and enemies
  -- after them in spawn order still act.
  local w = run("DS_REFLECT")
  local ss = {}
  for i = 1, 6 do
    local s = onRay(w, SPLITTER, i * 40, 11)
    w.ent.damage[s] = 1000
    ss[#ss + 1] = s
  end
  local tail = onRay(w, GRUNT, 3, 50, 100)
  local evs = step(w)
  eq(#only(evs, "split"), 6, "each splits")
  eq(#enemies(w, RAT), 24, "every rat")
  eq(w.ent.dist[tail], 50 * SUB - 100, "the enemy after them walked")
  eq(deaths(w), 6, "six deaths")
end)

---------------------------------------------------------------------------
-- Fuses

test("fuses: a fuse lands its attack, then dies with an explode event, as an ordinary death", function()
  local w = run("DS_BASE")
  local s = onRay(w, SAPPER, 7, 11)
  local id = w.ent.id[s]
  local t = w.towerSlot
  local hp = w.ent.hp[t]
  local x, y = w.ent.x[s], w.ent.y[s]
  local evs = step(w)
  eq(hp - w.ent.hp[t], 40, "the attack lands")
  check(not w.ent.alive[s], "the sapper is dead")
  local ex = only(evs, "explode", id)
  eq(#ex, 1, "one explode event")
  eq(ex[1].x, x, "at its position, x")
  eq(ex[1].y, y, "y")
  eq(ex[1].b, K[SAPPER], "its kind")
  eq(#only(evs, "death", id), 1, "one death")
  eq(#only(evs, "hit", id), 1, "one hit")
  local order = {}
  for _, e in ipairs(evs) do
    if e.a == id then order[#order + 1] = e.kind end
  end
  eq(table.concat(order, " "), "hit explode death", "hit, explode, death")
  eq(deaths(w), 1, "the death trigger heard it")
  eq(kills(w), 0, "no kill: no hit of the keep killed it")
  eq(w.enemyCount, 0, "it no longer counts")
  eq(#only(evs, "split"), 0, "it spawns nothing")
  -- A ranged fuse: its shot, then it explodes.
  local v = run("DS_BASE")
  local r = onRay(v, SHOOTER, 0, 30)
  local rid = v.ent.id[r]
  local revs = step(v)
  eq(#only(revs, "shot", rid), 1, "the shot")
  eq(#only(revs, "explode", rid), 1, "then it explodes")
  eq(v.ent.hp[v.towerSlot], 1000000 - 40, "the shot landed")
end)

test("fuses: a fuse death reads as a death at 0 health: a low-health death trigger hears it", function()
  local w = run("DS_LOW")
  local s = onRay(w, SAPPER, 0, 11)
  local id = w.ent.id[s]
  local evs = step(w)
  eq(#only(evs, "explode", id), 1, "it explodes")
  check(not w.ent.alive[s], "dead")
  eq(w.ctr.value[w.spec.counterIndex[LOWS]], 1, "the low-health death trigger heard it")
  eq(deaths(w), 1, "the plain death trigger too")
  -- A death by a hit, for comparison: the same trigger hears it.
  local v = run("DS_LOW")
  onRay(v, GRUNT, 0, 40)
  press(v, STRIKE)
  eq(v.ctr.value[v.spec.counterIndex[LOWS]], 1, "a death by a hit reads low too")
end)

test("fuses: a fuse explodes whether its attack is dodged, blocked or absorbed by a shield", function()
  -- Dodged: no damage, the dodge triggers run, then it explodes.
  local w = run("DS_DODGE")
  local s = onRay(w, SAPPER, 0, 11)
  local id = w.ent.id[s]
  local evs = step(w)
  eq(w.ent.hp[w.towerSlot], 1000000, "dodged")
  eq(#only(evs, "avoid", id), 1, "an avoid event")
  eq(only(evs, "avoid", id)[1].b, 2, "a dodge")
  eq(w.ctr.value[w.spec.counterIndex[DODGES]], 1, "the dodge trigger ran")
  eq(#only(evs, "explode", id), 1, "it explodes")
  eq(deaths(w), 1, "a death")
  -- Blocked: half lands, the block triggers run, then it explodes.
  local v = run("DS_BLOCK")
  s = onRay(v, BOMB, 0, 11)
  id = v.ent.id[s]
  evs = step(v)
  eq(v.ent.hp[v.towerSlot], 1000000 - 20, "half blocked")
  eq(only(evs, "avoid", id)[1].b, 1, "a block")
  eq(v.ctr.value[v.spec.counterIndex[DODGES]], 1, "the block trigger ran")
  eq(#only(evs, "explode", id), 1, "it explodes")
  splitAt(v, evs, id, 0, CONTACT, RAT, 3, 50, "a blocked bomb")
  -- Absorbed whole by a shield: no hit on the tower, still it explodes.
  local u = run("DS_BASE")
  Buff.apply(u, u.spec.buffIndex[SHIELD])
  s = onRay(u, SAPPER, 0, 11)
  id = u.ent.id[s]
  evs = step(u)
  eq(u.ent.hp[u.towerSlot], 1000000, "absorbed")
  eq(#only(evs, "hit", id), 0, "no hit")
  eq(#only(evs, "absorb", id), 1, "an absorb")
  eq(#only(evs, "explode", id), 1, "it explodes")
  check(not u.ent.alive[s], "dead")
end)

test("fuses: against a taunting ward or a pet, the fuse hits it and explodes", function()
  local w = run("DS_BASE")
  local ward = placeWard(w, 30, 0)
  local s = onRay(w, SAPPER, 0, 50, 100)
  local id = w.ent.id[s]
  Effect.applyTaunt(w, s, ward, 100000)
  local hp = w.ent.hp[ward]
  local landed
  for _ = 1, 100 do
    local evs = step(w)
    if #only(evs, "explode", id) > 0 then
      landed = only(evs, "hit", id)
      break
    end
  end
  check(landed, "it exploded")
  eq(#landed, 1, "one hit")
  eq(landed[1].b, w.ent.id[ward], "on the ward")
  eq(hp - w.ent.hp[ward], 40, "for its damage")
  eq(w.ent.hp[w.towerSlot], 1000000, "the tower untouched")
  eq(deaths(w), 1, "a death")
  -- A pet.
  local v = run("DS_BASE")
  local b = onRay(v, BOMB, 192, 40)
  local bid = v.ent.id[b]
  press(v, SUMMON)
  local pet
  for i = 1, v.ent.orderN do
    local o = v.ent.order[i]
    if v.ent.alive[o] and v.ent.role[o] == D.ROLE_PET then pet = o end
  end
  check(pet, "a pet")
  v.ent.speed[b] = 100
  Effect.applyTaunt(v, b, pet, 100000)
  local php = v.ent.hp[pet]
  local evs
  for _ = 1, 100 do
    evs = step(v)
    if #only(evs, "explode", bid) > 0 then break end
  end
  eq(#only(evs, "explode", bid), 1, "it exploded")
  eq(only(evs, "hit", bid)[1].b, v.ent.id[pet], "on the pet")
  eq(php - v.ent.hp[pet], 40, "for its damage")
  eq(#only(evs, "split", bid), 1, "and split")
  eq(#enemies(v, RAT), 3, "three rats")
end)

test("fuses: a fuse killed before its attack, or by its attack's reflect, never explodes", function()
  local w = run("DS_BASE")
  local s = onRay(w, BOMB, 0, 40, 100)
  local id = w.ent.id[s]
  step(w)
  local evs = press(w, STRIKE)
  eq(#only(evs, "death", id), 1, "killed")
  eq(#only(evs, "explode", id), 0, "no explode")
  eq(#only(evs, "split", id), 1, "but its death spawns")
  eq(w.ent.hp[w.towerSlot], 1000000, "it never attacked")
  -- Killed by its own attack's reflect: one death, no explode.
  local v = run("DS_REFLECT")
  local f = onRay(v, FRAIL, 0, 11)
  local fid = v.ent.id[f]
  evs = step(v)
  eq(v.ent.hp[v.towerSlot], 1000000 - 40, "its attack landed")
  eq(#only(evs, "death", fid), 1, "one death")
  eq(#only(evs, "explode", fid), 0, "no explode")
  eq(deaths(v), 1, "heard once")
  -- A bomb the reflect kills splits once.
  local u = run("DS_REFLECT")
  local b = onRay(u, BOMB, 0, 11)
  u.ent.hp[b] = 40
  local bid = u.ent.id[b]
  evs = step(u)
  eq(#only(evs, "death", bid), 1, "one death")
  eq(#only(evs, "split", bid), 1, "one split")
  eq(#enemies(u, RAT), 3, "three rats")
  -- Disarmed, it holds its attack and its fuse, then attacks and
  -- explodes once the disarm ends.
  local x = run("DS_BASE")
  local d = onRay(x, SAPPER, 0, 40)
  local did = x.ent.id[d]
  press(x, DISARM)
  x.ent.dist[d] = CONTACT
  x.ent.x[d], x.ent.y[d] = CONTACT, 0
  local at
  for k = 1, 80 do
    if #only(step(x), "explode", did) > 0 then
      at = k
      break
    end
    eq(x.ent.hp[x.towerSlot], 1000000, "no attack while disarmed")
  end
  check(at and at > 50, "it explodes once the disarm is over: " .. tostring(at))
  eq(x.ent.hp[x.towerSlot], 1000000 - 40, "with its attack")
end)

test("fuses: a fuse that kills the tower ends the run before it explodes, and nothing splits after", function()
  local w = run("DS_BASE")
  w.ent.hp[w.towerSlot] = 40
  local s = onRay(w, BOMB, 0, 11)
  -- A splitter killed before the step: its split would come at the end.
  kill(w, onRay(w, SPLITTER, 100, 50))
  eq(w.cache.split.n, 1, "a split to come")
  local evs = step(w)
  eq(w.status, "lost", "the tower fell")
  eq(#only(evs, "explode"), 0, "no explode")
  eq(#only(evs, "split"), 0, "no split once the run is over")
  eq(#only(evs, "spawn"), 0, "no add")
  eq(w.cache.split.n, 0, "nothing left to spawn")
  check(w.ent.alive[s], "the bomb stands")
end)

-- No input a draft takes kills, so this death is the test's own.
test("death spawns: a death while a draft holds the run spawns its adds within that step", function()
  local w = run("DS_WAVES")
  while w.draft.open == 0 do Sim.step(w) end
  local sp = enemies(w, SPLITTER)[1]
  local id = w.ent.id[sp]
  local d = fellAt(w.ent.x[sp], w.ent.y[sp])
  local dir = w.ent.dir[sp]
  local tick = w.tick
  kill(w, sp)
  local evs = step(w)
  eq(w.tick, tick, "the tick holds")
  eq(w.draft.open, 1, "the draft holds")
  splitAt(w, evs, id, dir, d, RAT, 4, 75, "during a draft")
  eq(w.cache.split.n, 0, "nothing left to spawn")
  -- The pick's step runs the tick, which frees the dead slot.
  check(Sim.queueInput(w, "pick", 0), "skip")
  Sim.step(w)
  eq(w.draft.open, 0, "the draft closed")
  local r = assert(Sim.restore(Sim.snapshot(w)))
  for _ = 1, 30 do
    Sim.step(w)
    Sim.step(r)
    eq(Sim.hash(r), Sim.hash(w), "restored, tick " .. w.tick)
  end
end)

---------------------------------------------------------------------------
-- Determinism, restore, budget

test("death spawns and fuses: replays agree, and restores on a death's tick and the next continue exactly", function()
  local LIMIT = 900
  local function play(w, limit, each)
    while w.status == "running" and w.tick < limit do
      if w.draft.open == 1 then Sim.queueInput(w, "pick", 0) end
      Sim.step(w)
      if each then each(w) end
    end
    return w
  end
  local a, b = play(run("DS_RUN", 5), LIMIT), play(run("DS_RUN", 5), LIMIT)
  eq(Sim.hash(a), Sim.hash(b), "same seed, same run")
  check(a.status ~= "faulted", "the run stands")
  local hashes, snaps, splits, explodes = {}, {}, 0, 0
  local last
  play(run("DS_RUN", 6), LIMIT, function(w)
    hashes[w.tick] = Sim.hash(w)
    eq(w.cache.split.n, 0, "nothing pending between ticks")
    local sp, ex = 0, 0
    Sim.drainEvents(w, function(kind)
      if kind == "split" then sp = sp + 1 end
      if kind == "explode" then ex = ex + 1 end
    end)
    splits, explodes = splits + sp, explodes + ex
    -- Before a step with a split, and after it.
    if sp > 0 and #snaps < 24 then
      if last then snaps[#snaps + 1] = last end
      snaps[#snaps + 1] = Sim.snapshot(w)
    end
    last = Sim.snapshot(w)
  end)
  check(splits >= 10, "splits: " .. splits)
  check(explodes >= 3, "explodes: " .. explodes)
  check(#snaps >= 10, "snapshots: " .. #snaps)
  for _, s in ipairs(snaps) do
    local w = assert(Sim.restore(s))
    eq(Sim.snapshot(w), s, "re-snapshot")
    play(w, w.tick + 60, function(x) eq(Sim.hash(x), hashes[x.tick], "restored, tick " .. x.tick) end)
  end
end, nil, 2)

-- A tower whose area of 25 units goes off every 10 ticks, and enemies
-- of 1000 health (rats 500, sappers and bombs 100,000) that walk slowly:
-- a crowd stays on the board while the bodies near the tower split and
-- explode.
sets.DS_CROWD = base(function(c)
  c.abilities[AREA] = { id = AREA, act = D.ACT_AREA, cd = 10, delay = 0, radius = 25, school = D.FIRE, power = 100000 }
  for _, e in ipairs(c.enemies) do
    if e.hp < 1000 then e.hp = e.hp * 10 end
  end
  c.enemies[SAPPER].hp, c.enemies[BOMB].hp = 100000, 100000
end)

test("death spawns and fuses: step() allocates nothing among 500 splitting, exploding and walking bodies", function()
  local function crowd()
    local w = run("DS_CROWD")
    for i = 1, 500 do
      local e = ({ SPLITTER, SAPPER, BOMB, GRUNT, SPLITTER })[i % 5 + 1]
      onRay(w, e, (i * 53) % 256, 12 + (i * 7) % 86, 30)
    end
    -- And bodies that stand off, so the crowd never thins below 500.
    for i = 1, 200 do onRay(w, STILL, (i * 29) % 256, 96) end
    return w
  end
  local split, explode = 0, 0
  local function count(kind)
    if kind == "split" then split = split + 1 end
    if kind == "explode" then explode = explode + 1 end
  end
  local w = crowd()
  for _ = 1, 5 do step(w) end
  local least = 1000
  local kb = T.allocatedKB(function()
    for _ = 1, 200 do
      Sim.step(w)
      Sim.drainEvents(w, count)
      if w.enemyCount < least then least = w.enemyCount end
    end
  end)
  eq(w.status, "running", "the run stands")
  check(kb == 0, ("step allocated %.3f KB over 200 ticks"):format(kb))
  check(split > 50, "splits: " .. split)
  check(explode > 20, "explodes: " .. explode)
  check(least >= 500, "enemies standing, at least: " .. least)
  eq(w.events.dropped, 0, "no event dropped")
  eq(w.cache.trq.dropped, 0, "no trigger entry dropped")
  -- The tick budget.
  local v = crowd()
  Sim.drainEvents(v, function() end)
  local ticks = 200
  local t0 = os.clock()
  for _ = 1, ticks do
    Sim.step(v)
    Sim.drainEvents(v, count)
  end
  local per = (os.clock() - t0) * 1000 / ticks
  io.write(("     %.3f ms per tick, %d enemies at the end\n"):format(per, v.enemyCount))
  check(per < 2, ("%.3f ms per tick is over the 2 ms bound"):format(per))
end)

---------------------------------------------------------------------------
-- Compile and legacy

test("death spawns and fuses: compile checks", function()
  local function with(e, more)
    return base(function(c)
      for k, v in pairs(more) do
        if v == false then c.enemies[e][k] = nil else c.enemies[e][k] = v end
      end
    end)
  end
  rejects(with(SPLITTER, { deathCount = false }), "a death spawn names an enemy and a count")
  rejects(with(GRUNT, { deathCount = 3 }), "a death spawn names an enemy and a count")
  rejects(with(SPLITTER, { deathCount = 0 }), "a death spawn names an enemy and a count")
  rejects(with(SPLITTER, { deathEnemy = 999 }), "a death spawn names an unknown enemy")
  rejects(with(SPLITTER, { deathEnemy = K[BOSS] }), "a death spawn is a boss")
  rejects(with(SPLITTER, { deathEnemy = K[ELITE] }), "a death spawn spawns on its own death")
  rejects(with(SPLITTER, { deathEnemy = K[SPLITTER] }), "a death spawn spawns on its own death")
  rejects(with(SPLITTER, { deathEnemy = K[BOMB] }), "a death spawn spawns on its own death")
  -- A later enemy that splits, named by an earlier one.
  rejects(base(function(c)
    c.enemies[GRUNT].deathEnemy, c.enemies[GRUNT].deathCount = K[STILL], 1
    c.enemies[RAT].deathEnemy, c.enemies[RAT].deathCount = K[GRUNT], 1
  end), "a death spawn spawns on its own death")
  rejects(with(SPLITTER, { deathCount = 11 }), "content field deathCount out of range")
  rejects(with(SPLITTER, { deathCount = -1 }), "content field deathCount out of range")
  rejects(with(SPLITTER, { deathEnemy = -1 }), "content field deathEnemy out of range")
  rejects(with(SAPPER, { fuse = 2 }), "content field fuse out of range")
  rejects(with(SAPPER, { fuse = -1 }), "content field fuse out of range")
  local s = accepts(sets.DS_BASE, "the base content")
  eq(s and s.anyDeathSpawn, 1, "death spawns")
  eq(s and s.anyFuse, 1, "fuses")
  eq(s and s.enemies[SPLITTER].deathEnemy, RAT, "the kind resolved to its spec")
  eq(s and s.enemies[SPLITTER].deathCount, 4, "the count")
  eq(s and s.enemies[BOSS].deathEnemy, RAT, "a boss may split")
  eq(s and s.enemies[SAPPER].fuse, 1, "a fuse")
  s = accepts(with(SPLITTER, { deathCount = 10 }), "ten adds")
  s = accepts(base(function(c)
    for _, e in ipairs(c.enemies) do e.deathEnemy, e.deathCount, e.fuse = 0, 0, 0 end
  end), "explicit zeros")
  eq(s and s.anyDeathSpawn, 0, "no death spawns")
  eq(s and s.anyFuse, 0, "no fuses")
  -- A summoner may call a splitter.
  accepts(base(function(c)
    c.enemies[#c.enemies + 1] = enemy(50, { castKind = D.CAST_SUMMON, castTicks = 10, castEvery = 100,
      castEnemy = K[SPLITTER], castCount = 2 })
  end), "a summoner of splitters")
  -- A death spawn that summons calls no enemy that spawns on its death:
  -- neither a cycle back to the splitter nor a splitter further on.
  local function summonerSpawn(calls)
    return base(function(c)
      c.enemies[#c.enemies + 1] = enemy(50, { castKind = D.CAST_SUMMON, castTicks = 10, castEvery = 100,
        castEnemy = K[calls], castCount = 2 })
      c.enemies[GRUNT].deathEnemy, c.enemies[GRUNT].deathCount = 50, 1
    end)
  end
  rejects(summonerSpawn(GRUNT), "a death spawn summons an enemy that spawns on its death")
  rejects(summonerSpawn(BOMB), "a death spawn summons an enemy that spawns on its death")
  s = accepts(summonerSpawn(RAT), "a death spawn that summons rats")
  eq(s and s.enemies[GRUNT].deathEnemy, s and s.enemyN, "the grunt splits into the summoner")
  s = accepts(with(SPLITTER, { deathEnemy = false, deathCount = false }), "only fuses")
  eq(s and s.anyDeathSpawn, 1, "the bomb, elite and boss still split")
  s = accepts(sets.DS_LEGACY, "no field")
  eq(s and s.anyDeathSpawn, 0, "legacy: no death spawns")
  eq(s and s.anyFuse, 0, "legacy: no fuses")
end)

-- A set on the shared roster, whichever roster the classes play.
local ON_SHARED = T.sharedSet("PALADIN")

test("death spawns and fuses: no class off the roster, the fixture or the test content uses them", function()
  -- A class set on Content.roster uses them by design.
  local names = { "TEST", ON_SHARED }
  for _, class in ipairs(ns.Content.classes) do
    local set = ns.Content.sets[class]
    if set and set.enemies ~= ns.Content.roster.enemies then names[#names + 1] = class end
  end
  for _, name in ipairs(names) do
    local s = Sim.compile(ns.Content.sets[name])
    eq(s.anyDeathSpawn, 0, name)
    eq(s.anyFuse, 0, name)
    for i = 1, s.enemyN do
      eq(s.enemies[i].deathEnemy + s.enemies[i].deathCount + s.enemies[i].fuse, 0, name .. " enemy " .. i)
    end
  end
  local f = Sim.compile(ns.Content.fixture)
  eq(f.anyDeathSpawn + f.anyFuse, 0, "the fixture")
end)

test("death spawns and fuses: content without them runs as it did, in content that has them", function()
  -- A grunt that walks in, hits the tower and is killed, in DS_BASE and
  -- in DS_LEGACY: the same events and state, tick by tick.
  local function trace(class)
    local w = run(class)
    local out = {}
    local g = onRay(w, GRUNT, 10, 40, 100)
    onRay(w, STILL, 50, 90)
    w.ent.damage[g] = 30
    for k = 1, 60 do
      local evs = k == 40 and press(w, STRIKE) or step(w)
      local line = {}
      for _, e in ipairs(evs) do line[#line + 1] = table.concat({ e.kind, e.a, e.b, e.x, e.y, e.v }, ",") end
      out[#out + 1] = table.concat(line, ";") .. "|" .. w.enemyCount .. "|" .. w.ent.hp[w.towerSlot]
    end
    return out
  end
  local a, b = trace("DS_BASE"), trace("DS_LEGACY")
  eq(#a, #b, "the same length")
  for i = 1, #a do eq(a[i], b[i], "tick " .. i) end
  -- A legacy sapper attacks on its cooldown and lives.
  local w = run("DS_LEGACY")
  local s = onRay(w, SAPPER, 0, 11)
  for _ = 1, 45 do step(w) end
  check(w.ent.alive[s], "it lives")
  eq(w.ent.hp[w.towerSlot], 1000000 - 3 * 40, "three attacks")
end)
