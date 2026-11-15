-- Approach casts: an enemy with castFrom casts on its way in to the
-- tower, or to the source of a taunt, then walks on; what acts on a cast
-- acts on one cast on the approach (interrupts, lockouts, stuns, roots,
-- freezes, knocks, pulls, cast slows, weaken, taunts, the boss rules,
-- marks, events), restores mid-cast continue exactly, a caster without
-- castFrom is left as it was, and the compile checks. Built on small
-- content of its own, registered at load as Content.sets.AP_*.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local World, Effect, Target, Int = Sim.World, Sim.Effect, Sim.Target, Sim.Int
local test, eq, check = T.test, T.eq, T.check

local NEAR = { { filter = D.F_ANY, score = D.S_NEAREST } }
local ULT = D.TAG_ULT
local SUB = World.SUB
local FROM = 58 * SUB
local CONTACT = (8 + 2) * SUB
-- Enemy specs: a bolter casting from 58 (20 ticks, 50 damage, every 200
-- ticks), the same caster without castFrom, a healer casting from 58, a
-- melee grunt, a bolter of range 30 casting from 58, and a boss bolter
-- casting from 58.
local BOLTER, LEGACY, HEALER, GRUNT, SHOOTER, BOSS = 1, 2, 3, 4, 5, 6
-- Statuses: a 40% weaken and a 50% cast slow.
local WEAKEN, SLOW_CAST = 2, 3

local function bolter(kind, more)
  local e = { kind = kind, hp = 1000000, armor = 0, radius = 2, speed = 100, damage = 40, cooldown = 20, range = 0,
    castKind = D.CAST_BOLT, castTicks = 20, castEvery = 200, castPower = 50, castFrom = 58 }
  for k, v in pairs(more or {}) do
    if v == false then e[k] = nil else e[k] = v end
  end
  return e
end

-- A row that fires only when a test readies it: a strike of range 90 at
-- the nearest enemy, of no power unless given.
local function button(id, more)
  local a = { id = id, act = D.ACT_STRIKE, cd = 1000, delay = 100000, range = 90, school = D.FROST,
    tags = D.TAG_SPELL, power = 0, sel = NEAR }
  for k, v in pairs(more or {}) do a[k] = v end
  return a
end

-- A tower of 100000 health and no Armor, no crits, a placeable ward of
-- 10000 health, enemies placed by the tests and a single wave far away.
-- extra(c) adjusts the content.
local function base(extra)
  local c = {
    rules = { spawnRadius = 100, armorK = 100 },
    unit = 100,
    tower = { kind = 1, x = 0, y = 0, radius = 8, hp = 100000, armor = 0, abilities = { 1, 2, 3, 4, 5, 6, 7, 8 },
      mods = { { stat = D.M_CRIT, value = -500 } }, placeable = 9 },
    abilities = {
      button(1),
      { id = 2, act = D.ACT_INTERRUPT, cd = 1000, delay = 100000, range = 60, school = D.ARCANE, lockTicks = 50 },
      button(3, { stunTicks = 30 }),
      button(4, { rootTicks = 200 }),
      button(5, { knock = 25 }),
      button(6, { pull = 1 }),
      button(7, { stunTicks = 30, tags = D.TAG_SPELL + ULT }),
      button(8, { stunTicks = 30, freeze = 1 }),
      { id = 9, act = D.ACT_PLACE, ward = 601, range = 99, cd = 1, school = D.NATURE },
    },
    statuses = {
      { id = 1, duration = 200, period = 10, power = 100, school = D.SHADOW },
      { id = WEAKEN, duration = 400, weakenBp = 4000 },
      { id = SLOW_CAST, duration = 400, castSlowBp = 5000 },
    },
    buffs = {},
    wards = { { id = 601, kind = 851, hpBp = 1000 } },
    enemies = {
      bolter(2),
      bolter(3, { castFrom = false }),
      bolter(4, { hp = 1000, damage = 10, castKind = D.CAST_HEAL, castPower = 30, castRange = 30 }),
      { kind = 5, hp = 1000, armor = 0, radius = 2, speed = 100, damage = 40, cooldown = 20, range = 0 },
      bolter(6, { range = 30 }),
      bolter(7, { radius = 4, flags = D.FLAG_BOSS }),
    },
    waves = { { at = 100000, groups = { { enemy = 2, count = 1, every = 1, delay = 0 } } } },
  }
  if extra then extra(c) end
  return c
end

local sets = ns.Content.sets
sets.AP_BASE = base()
-- The same content with castFrom on no enemy.
sets.AP_LEGACY = base(function(c)
  for _, e in ipairs(c.enemies) do e.castFrom = nil end
end)
-- The bolter casting from 5, inside its contact distance of 10.
sets.AP_INSIDE = base(function(c) c.enemies[BOLTER].castFrom = 5 end)

local function run(class, seed)
  return Sim.newRun({ seed = seed or 7, keystone = 1, class = class })
end

-- An enemy of spec e on ray dir at dist units, walking at speed (0 when
-- nil).
local function onRay(w, e, dir, dist, speed)
  local s = World.spawnEnemy(w, e, dir, dist * SUB)
  w.ent.speed[s] = speed or 0
  return s
end

-- Steps once; returns the events of the step, as { kind, a, b, x, y, v }.
local function step(w)
  Sim.drainEvents(w, function() end)
  Sim.step(w)
  local out = {}
  Sim.drainEvents(w, function(kind, a, b, x, y, v) out[#out + 1] = { kind = kind, a = a, b = b, x = x, y = y, v = v } end)
  return out
end

-- The events of evs of this kind from entity id (any when nil).
local function only(evs, kind, id)
  local out = {}
  for _, e in ipairs(evs) do
    if e.kind == kind and (id == nil or e.a == id) then out[#out + 1] = e end
  end
  return out
end

local function rowOf(w, id) return T.ownedRow(w, id, w.towerSlot) end

-- Readies ability id and steps once: it fires in step 6, after the
-- enemies' phase, so its control holds from the next tick's phase.
local function press(w, id)
  w.abl.acc[rowOf(w, id)] = 0
  return step(w)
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

local function distTo(w, s, o)
  local dx, dy = w.ent.x[o] - w.ent.x[s], w.ent.y[o] - w.ent.y[s]
  return Int.isqrt(dx * dx + dy * dy)
end

-- Steps until enemy s starts a cast, at most n times; returns the tick
-- its phase started it, or nil.
local function untilCast(w, s, n)
  local id = w.ent.id[s]
  for _ = 1, n do
    local t = w.tick
    if #only(step(w), "castStart", id) > 0 then return t end
  end
  return nil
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

---------------------------------------------------------------------------
-- The approach

test("approach casts: a caster casts on its way in, walks on, then melees and casts at contact", function()
  local w = run("AP_BASE")
  eq(w.spec.anyCastFrom, 1, "the content casts on the approach")
  eq(w.spec.enemies[BOLTER].castFrom, FROM, "castFrom in sub-units")
  local s = World.spawnEnemy(w, BOLTER, 0)
  local t = w.towerSlot
  local id, tid = w.ent.id[s], w.ent.id[t]
  local starts, bolts, melee, stops = {}, {}, {}, {}
  local castingMoved, walkingWhileCasting = false, false
  for _ = 1, 600 do
    local tick, before, hp = w.tick, w.ent.dist[s], w.ent.hp[t]
    local wasCasting = w.ent.castEnd[s] > 0
    local evs = step(w)
    local cast = only(evs, "cast", id)
    for _, e in ipairs(only(evs, "castStart", id)) do
      starts[#starts + 1] = { t = tick, d = w.ent.dist[s], before = before, v = e.v, b = e.b }
    end
    for _, e in ipairs(cast) do bolts[#bolts + 1] = { t = tick, b = e.b, d = w.ent.dist[s], hp = hp - w.ent.hp[t] } end
    if #cast == 0 then
      for _, e in ipairs(only(evs, "hit", id)) do
        if e.b == tid then melee[#melee + 1] = { t = tick, d = w.ent.dist[s] } end
      end
    end
    for _ = 1, #only(evs, "castStop", id) do stops[#stops + 1] = tick end
    if wasCasting and w.ent.dist[s] ~= before then castingMoved = true end
    if w.ent.castEnd[s] > 0 then
      check(Target.hasMark(w, s, D.MARK_CASTING), "casting carries the casting mark")
      if Target.hasMark(w, s, D.MARK_WALKING) then walkingWhileCasting = true end
    end
  end
  check(#starts >= 3, "casts: " .. #starts)
  eq(#stops, 0, "no cast cancelled")
  -- The first cast: from the first tick within 58, standing where it was.
  local first = starts[1]
  eq(first.before, 25600 - 108 * 100, "it walked 108 ticks of 100")
  eq(first.d, first.before, "it does not move on the tick it starts")
  check(first.d <= FROM and first.before + 100 > FROM, "the first tick within 58")
  eq(first.b, D.CAST_BOLT, "a bolt")
  eq(first.v, first.t + 20, "the castStart event carries the end")
  check(not castingMoved, "it never moves while casting")
  check(not walkingWhileCasting, "and is never walking while it casts")
  -- The bolt lands from where it was cast.
  eq(bolts[1].t, first.t + 20, "the bolt resolves castTicks later")
  eq(bolts[1].b, tid, "at the tower")
  eq(bolts[1].d, first.d, "from where it was cast")
  eq(bolts[1].hp, 50, "for its power")
  -- It walks on, reaches contact, then melees.
  check(#melee > 0, "it melees")
  check(melee[1].t > bolts[1].t, "after the approach bolt")
  for _, m in ipairs(melee) do eq(m.d, CONTACT, "every melee hit from contact") end
  eq(melee[1].t, bolts[1].t + math.ceil((first.d - CONTACT) / 100), "on the tick it arrives")
  -- At contact it casts again on its cooldown and melees in between.
  eq(starts[2].t, bolts[1].t + 200, "the next cast once its cooldown is over")
  eq(starts[2].d, CONTACT, "at contact")
  eq(bolts[2].t, starts[2].t + 20, "and its bolt")
  eq(starts[3].t, bolts[2].t + 200, "on its cooldown")
  local between, during = 0, 0
  for _, m in ipairs(melee) do
    if m.t > bolts[1].t and m.t < starts[2].t then between = between + 1 end
    if m.t >= starts[2].t and m.t <= bolts[2].t then during = during + 1 end
  end
  check(between >= 3, "melee between the casts: " .. between)
  eq(during, 0, "no melee while it casts")
end)

test("approach casts: a cast starts at the first tick within castFrom, not one sub-unit before", function()
  local w = run("AP_BASE")
  local out = World.spawnEnemy(w, BOLTER, 0, FROM + 1)
  w.ent.speed[out] = 0
  local at = onRay(w, BOLTER, 128, 58)
  local x, y = w.ent.x[at], w.ent.y[at]
  local evs = step(w)
  local cs = only(evs, "castStart", w.ent.id[at])
  eq(#cs, 1, "at exactly 58 it casts")
  eq(cs[1].x, x, "the castStart event at its x")
  eq(cs[1].y, y, "and its y")
  for _ = 1, 50 do evs = step(w) eq(#only(evs, "castStart", w.ent.id[out]), 0, "one sub-unit past 58 it does not") end
  -- One sub-unit short of contact it casts where it stands, not after a
  -- step in.
  w = run("AP_BASE")
  local near = World.spawnEnemy(w, BOLTER, 0, CONTACT + 1)
  eq(#only(step(w), "castStart", w.ent.id[near]), 1, "it casts one sub-unit short of contact")
  eq(w.ent.dist[near], CONTACT + 1, "where it stands")
  -- Walking in: on every tick its phase starts within 58 and not before.
  w = run("AP_BASE")
  local s = World.spawnEnemy(w, BOLTER, 37)
  local started
  for _ = 1, 200 do
    local before = w.ent.dist[s]
    local c = #only(step(w), "castStart", w.ent.id[s])
    if c > 0 then
      started = before
      break
    end
    check(before > FROM or w.ent.castCd[s] > 0, "no cast within 58 is missed")
  end
  check(started and started <= FROM and started + 100 > FROM, "it started at the first tick within 58")
  -- A cooldown not over: it walks on within reach, and casts where it
  -- stands once it is.
  w = run("AP_BASE")
  s = onRay(w, BOLTER, 0, 55, 100)
  w.ent.castCd[s] = 31
  local t0 = w.tick
  local tick = untilCast(w, s, 100)
  eq(tick, t0 + 30, "once the cooldown counts down")
  eq(w.ent.dist[s], 55 * SUB - 30 * 100, "it walked until then")
end)

test("approach casts: an interrupt in range stops the cast, and the caster walks on", function()
  local w = run("AP_BASE")
  local s = onRay(w, BOLTER, 0, 55, 100)
  local id = w.ent.id[s]
  step(w)
  check(w.ent.castEnd[s] > 0, "it casts at 55")
  local t = w.tick
  local evs = press(w, 2)
  eq(#only(evs, "interrupt", w.ent.id[w.towerSlot]), 1, "an interrupt event")
  eq(#only(evs, "castStop", id), 1, "a castStop event")
  eq(w.ent.castEnd[s], 0, "the cast cancelled")
  eq(w.ent.castCd[s], 200, "its cooldown starts over")
  eq(w.ent.lockUntil[s], t + 1 + 50, "and it is locked out")
  local d = w.ent.dist[s]
  step(w)
  eq(w.ent.dist[s], d - 100, "it walks on")
  check(Target.hasMark(w, s, D.MARK_WALKING), "walking")
  local cast = false
  for _ = 1, 150 do
    if #only(step(w), "castStart", id) > 0 then cast = true end
  end
  check(not cast, "no cast before its cooldown is over")
  eq(w.ent.dist[s], CONTACT, "it reached contact")
end)

test("approach casts: a cast started within 58 is inside a range-60 interrupt on every ray", function()
  local w = run("AP_BASE")
  local slots = {}
  for dir = 0, 255 do slots[#slots + 1] = onRay(w, BOLTER, dir, 58) end
  step(w)
  for _, s in ipairs(slots) do check(w.ent.castEnd[s] > 0, "it casts") end
  local row = rowOf(w, 2)
  for _ = 1, 256 do check(Sim.Abil.fireAt(w, row, 0, D.BP, 0, 0), "an interrupt finds a cast") end
  for _, s in ipairs(slots) do eq(w.ent.castEnd[s], 0, "every cast stopped") end
end)

test("approach casts: a stun cancels the cast and holds the caster, then it walks on", function()
  local w = run("AP_BASE")
  local s = onRay(w, BOLTER, 0, 55, 100)
  local id = w.ent.id[s]
  step(w)
  check(w.ent.castEnd[s] > 0, "it casts")
  local t = w.tick
  local evs = press(w, 3)
  eq(#only(evs, "castStop", id), 1, "the stun cancels the cast")
  eq(w.ent.stunUntil[s], t + 1 + 30, "stunned for 30 of its phases")
  local d = w.ent.dist[s]
  for _ = 1, 30 do
    eq(#only(step(w), "castStart", id), 0, "no cast while stunned")
    eq(w.ent.dist[s], d, "held")
  end
  step(w)
  eq(w.ent.dist[s], d - 100, "it walks on")
  eq(w.ent.castCd[s], 199, "its cooldown counts from the cancel, not while stunned")
  -- A freeze is a stun: it cancels the cast too.
  w = run("AP_BASE")
  s = onRay(w, BOLTER, 0, 55, 100)
  step(w)
  evs = press(w, 8)
  eq(#only(evs, "castStop", w.ent.id[s]), 1, "the freeze cancels the cast")
  step(w)
  check(Target.hasMark(w, s, D.MARK_FROZEN), "frozen")
end)

test("approach casts: a root holds the caster but not its cast", function()
  -- Rooted outside 58: it waits there and never casts.
  local w = run("AP_BASE")
  local s = onRay(w, BOLTER, 0, 62, 100)
  local id = w.ent.id[s]
  press(w, 4)
  local d = w.ent.dist[s]
  for _ = 1, 150 do
    eq(#only(step(w), "castStart", id), 0, "no cast outside 58")
    eq(w.ent.dist[s], d, "rooted")
  end
  -- Rooted inside 58: it casts where it stands once its cooldown is over.
  w = run("AP_BASE")
  s = onRay(w, BOLTER, 0, 50, 100)
  id = w.ent.id[s]
  w.ent.castCd[s] = 40
  press(w, 4)
  d = w.ent.dist[s]
  local tick = untilCast(w, s, 60)
  check(tick, "it casts while rooted")
  check(w.ent.rootUntil[s] > tick, "still rooted")
  eq(w.ent.dist[s], d, "where it stands")
  local landed = false
  for _ = 1, 21 do
    if #only(step(w), "cast", id) > 0 then landed = true end
  end
  check(landed, "the bolt lands")
  eq(w.ent.dist[s], d, "and it stays rooted")
  -- A root during the cast leaves the cast.
  w = run("AP_BASE")
  s = onRay(w, BOLTER, 0, 55, 100)
  step(w)
  local ends = w.ent.castEnd[s]
  check(ends > 0, "it casts")
  press(w, 4)
  eq(w.ent.castEnd[s], ends, "the cast goes on")
end)

test("approach casts: a healer casts only while someone in range is hurt", function()
  local w = run("AP_BASE")
  local h = onRay(w, HEALER, 0, 50, 100)
  local id = w.ent.id[h]
  local g = onRay(w, GRUNT, 4, 50)
  local walked = false
  for _ = 1, 150 do
    if #only(step(w), "castStart", id) > 0 then walked = nil end
    if walked == false and w.ent.dist[h] == CONTACT then walked = true end
  end
  eq(walked, true, "nobody hurt: it walks to contact without casting")
  -- Hurt, within its range of 30: it heals at contact.
  w.ent.hp[h] = 500
  check(untilCast(w, h, 2), "it heals itself at contact")
  -- On the approach, with a hurt grunt beside it.
  w = run("AP_BASE")
  h = onRay(w, HEALER, 0, 50, 100)
  id = w.ent.id[h]
  g = onRay(w, GRUNT, 4, 50)
  w.ent.hp[g] = 500
  local evs = step(w)
  eq(#only(evs, "castStart", id), 1, "it casts at 50")
  eq(w.ent.dist[h], 50 * SUB, "where it stands")
  local healed = 0
  for _ = 1, 20 do
    for _, e in ipairs(only(step(w), "heal", id)) do
      if e.b == w.ent.id[g] then healed = e.v end
    end
  end
  eq(healed, 30, "the grunt healed")
  eq(w.ent.hp[g], 530, "by its power")
  step(w)
  eq(w.ent.dist[h], 50 * SUB - 100, "it walks on")
  -- A hurt enemy beyond its range of 30 does not start a cast.
  w = run("AP_BASE")
  h = onRay(w, HEALER, 0, 50, 100)
  g = onRay(w, GRUNT, 64, 50)
  w.ent.hp[g] = 500
  eq(#only(step(w), "castStart", w.ent.id[h]), 0, "nobody hurt in range")
  eq(w.ent.dist[h], 50 * SUB - 100, "it walks")
end)

---------------------------------------------------------------------------
-- Bolts, taunts and displacement

test("approach casts: a bolt fizzles when a taunt takes its target beyond castFrom", function()
  local w = run("AP_BASE")
  local ward = placeWard(w, -80, 0)
  local s = onRay(w, BOLTER, 0, 58, 100)
  local id = w.ent.id[s]
  step(w)
  check(w.ent.castEnd[s] > 0, "it casts at the tower")
  Effect.applyTaunt(w, s, ward, 500)
  local evs = {}
  for _ = 1, 20 do
    for _, e in ipairs(step(w)) do evs[#evs + 1] = e end
  end
  eq(#only(evs, "castStop", id), 1, "the bolt fizzles")
  eq(#only(evs, "cast", id), 0, "no bolt lands")
  eq(w.ent.castCd[s], 200, "its cooldown starts over")
  eq(w.ent.hp[ward], 10000, "the ward untouched")
end)

test("approach casts: a bolt cast at the tower from castFrom lands from every ray, at every speed", function()
  for _, sp in ipairs({ 37, 64, 100, 160, 256 }) do
    local w = run("AP_BASE")
    for dir = 0, 255 do onRay(w, BOLTER, dir, 100, sp) end
    -- Long enough for every caster's bolt on its approach to resolve.
    local stops, casts = 0, 0
    for _ = 1, 360 do
      local evs = step(w)
      stops = stops + #only(evs, "castStop")
      casts = casts + #only(evs, "cast")
    end
    eq(stops, 0, "no bolt fizzles at speed " .. sp)
    check(casts >= 256, "bolts landed at speed " .. sp .. ": " .. casts)
  end
end)

test("approach casts: a bolt reaches castFrom plus one unit, and fizzles one sub-unit past it", function()
  -- The caster stands on ray 0 (along x) at 90; the taunt source moves
  -- along that line while the bolt is cast at it.
  for _, extra in ipairs({ 0, 1 }) do
    local w = run("AP_BASE")
    local s = onRay(w, BOLTER, 0, 90)
    local ex = w.ent.x[s]
    local ward = placeWard(w, 40, 0)
    Effect.applyTaunt(w, s, ward, 1000)
    eq(#only(step(w), "castStart", w.ent.id[s]), 1, "it casts at the ward 50 away")
    w.ent.x[ward] = ex - (FROM + SUB + extra)
    eq(distTo(w, s, ward), FROM + SUB + extra, "the ward moved")
    local evs = {}
    for _ = 1, 21 do
      for _, e in ipairs(step(w)) do evs[#evs + 1] = e end
    end
    if extra == 0 then
      eq(#only(evs, "cast", w.ent.id[s]), 1, "the bolt lands at 59")
      eq(w.ent.hp[ward], 10000 - 50, "on the ward")
    else
      eq(#only(evs, "castStop", w.ent.id[s]), 1, "the bolt fizzles one sub-unit past 59")
      eq(w.ent.hp[ward], 10000, "the ward untouched")
    end
  end
end)

test("approach casts: the first phase after a taunt ends measures the distance to the tower", function()
  -- 50 from the tower on ray 0, the ward 75 to its side: the taunt holds
  -- three phases, during which its cooldown runs out.
  local w = run("AP_BASE")
  local ward = placeWard(w, 50, 75)
  local s = onRay(w, BOLTER, 0, 50, 100)
  w.ent.castCd[s] = 4
  Effect.applyTaunt(w, s, ward, 3)
  for i = 1, 3 do eq(#only(step(w), "castStart", w.ent.id[s]), 0, "no cast while taunted, phase " .. i) end
  check(w.ent.dist[s] > FROM, "its distance is still the one to the ward")
  check(distTo(w, s, w.towerSlot) <= FROM, "within 58 of the tower")
  eq(#only(step(w), "castStart", w.ent.id[s]), 1, "it casts at the tower on the first phase after the taunt")
end)

test("approach casts: castFrom inside the stop distance changes nothing", function()
  local function trace(class, e)
    local w = run(class)
    local s = World.spawnEnemy(w, e, 17)
    local out = {}
    for _ = 1, 400 do
      local evs = step(w)
      out[#out + 1] = table.concat({ w.ent.dist[s], w.ent.x[s], w.ent.y[s], w.ent.castEnd[s], w.ent.castCd[s],
        w.ent.cd[s], #evs }, " ")
    end
    return out
  end
  local inside, legacy = trace("AP_INSIDE", BOLTER), trace("AP_LEGACY", BOLTER)
  for i = 1, #legacy do eq(inside[i], legacy[i], "tick " .. i) end
end)

test("approach casts: a bolt lands on a new taunt source within castFrom, where a legacy bolt fizzles", function()
  local w = run("AP_BASE")
  local ward = placeWard(w, 18, 0)
  local s = onRay(w, BOLTER, 0, 58, 100)
  step(w)
  Effect.applyTaunt(w, s, ward, 500)
  local cast
  for _ = 1, 20 do
    for _, e in ipairs(only(step(w), "cast", w.ent.id[s])) do cast = e end
  end
  check(cast, "the bolt lands")
  eq(cast.b, w.ent.id[ward], "on the ward")
  eq(w.ent.hp[ward], 10000 - 50, "for its power")
  -- A caster without castFrom casts only at contact; a taunt from 40
  -- away makes its bolt fizzle.
  w = run("AP_BASE")
  ward = placeWard(w, 50, 0)
  s = onRay(w, LEGACY, 0, 10)
  step(w)
  check(w.ent.castEnd[s] > 0, "it casts at contact")
  Effect.applyTaunt(w, s, ward, 500)
  local evs = {}
  for _ = 1, 20 do
    for _, e in ipairs(step(w)) do evs[#evs + 1] = e end
  end
  eq(#only(evs, "castStop", w.ent.id[s]), 1, "the legacy bolt fizzles")
end)

test("approach casts: a taunted caster casts at its taunt source from within castFrom, then melees it", function()
  local w = run("AP_BASE")
  local ward = placeWard(w, 60, 60)
  local s = World.spawnEnemy(w, BOLTER, 0)
  local id, wid = w.ent.id[s], w.ent.id[ward]
  Effect.applyTaunt(w, s, ward, 100000)
  local started, landed, hit
  for _ = 1, 400 do
    local before = distTo(w, s, ward)
    local evs = step(w)
    if #only(evs, "castStart", id) > 0 and not started then started = before end
    if not started then check(before > FROM, "no cast short of 58 from the ward") end
    for _, e in ipairs(only(evs, "cast", id)) do landed = e.b end
    if landed and not hit then
      for _, e in ipairs(only(evs, "hit", id)) do
        if e.b == wid and #only(evs, "cast", id) == 0 then hit = distTo(w, s, ward) end
      end
    end
  end
  check(started and started <= FROM and started + 100 + SUB > FROM, "it cast once within 58 of the ward: "
    .. tostring(started))
  eq(landed, wid, "its bolt hit the ward")
  check(hit and hit <= 4 * SUB + 2, "then it melees the ward from touch: " .. tostring(hit))
  -- A taunt that ends mid-cast leaves the bolt on the tower, out of reach:
  -- it fizzles.
  w = run("AP_BASE")
  ward = placeWard(w, 60, 60)
  s = World.spawnEnemy(w, BOLTER, 0)
  Effect.applyTaunt(w, s, ward, 100000)
  check(untilCast(w, s, 200), "it casts at the ward")
  check(distTo(w, s, w.towerSlot) > FROM + SUB, "beyond 58 of the tower")
  w.ent.tgtEnd[s] = w.tick
  local evs = {}
  for _ = 1, 20 do
    for _, e in ipairs(step(w)) do evs[#evs + 1] = e end
  end
  eq(#only(evs, "castStop", w.ent.id[s]), 1, "it fizzles")
  -- Once the taunt is over it casts at the tower from within 58 of it.
  local before
  for _ = 1, 400 do
    local d = distTo(w, s, w.towerSlot)
    if #only(step(w), "castStart", w.ent.id[s]) > 0 then
      before = d
      break
    end
  end
  check(before and before <= FROM, "it casts again within 58 of the tower: " .. tostring(before))
end)

test("approach casts: a taunt counts from its first phase, and from touch of its source", function()
  -- Taunted on its ray, within 58 of the tower but 130 from the ward: it
  -- walks at the ward.
  local w = run("AP_BASE")
  local ward = placeWard(w, -80, 0)
  local s = onRay(w, BOLTER, 0, 50, 100)
  Effect.applyTaunt(w, s, ward, 1000)
  eq(#only(step(w), "castStart", w.ent.id[s]), 0, "no cast 130 from the ward")
  check(distTo(w, s, ward) < 130 * SUB, "it walks at the ward")
  -- Taunted on its ray at 70 from the tower and 30 from the ward: it casts
  -- at the ward at once.
  w = run("AP_BASE")
  ward = placeWard(w, 40, 0)
  s = onRay(w, BOLTER, 0, 70, 100)
  Effect.applyTaunt(w, s, ward, 1000)
  eq(#only(step(w), "castStart", w.ent.id[s]), 1, "a cast 30 from the ward")
  eq(w.ent.dist[s], 70 * SUB, "where it stands")
  -- 8 from the ward: inside its stop distance from the tower, short of
  -- touching the ward: it casts.
  w = run("AP_BASE")
  ward = placeWard(w, 40, 0)
  s = onRay(w, BOLTER, 0, 48, 100)
  Effect.applyTaunt(w, s, ward, 1000)
  eq(#only(step(w), "castStart", w.ent.id[s]), 1, "a cast 8 from the ward")
  -- Touching it: it attacks it instead, and casts there on its cooldown.
  w = run("AP_BASE")
  ward = placeWard(w, 40, 0)
  s = onRay(w, BOLTER, 0, 44, 100)
  w.ent.castCd[s] = 10
  Effect.applyTaunt(w, s, ward, 1000)
  local evs = step(w)
  eq(#only(evs, "castStart", w.ent.id[s]), 0, "no cast at touch")
  eq(#only(evs, "hit", w.ent.id[s]), 1, "an attack")
end)

test("approach casts: a knock cancels the cast; a pulled ranged caster keeps it", function()
  local w = run("AP_BASE")
  local s = onRay(w, BOLTER, 0, 55, 100)
  step(w)
  check(w.ent.castEnd[s] > 0, "it casts")
  local evs = press(w, 5)
  eq(#only(evs, "castStop", w.ent.id[s]), 1, "the knock cancels the cast")
  eq(w.ent.dist[s], 80 * SUB, "and pushes it out 25")
  step(w)
  eq(w.ent.dist[s], 80 * SUB - 100, "it walks on")
  -- A ranged caster pulled during its cast: its bolt lands, then it walks
  -- to contact.
  w = run("AP_BASE")
  s = onRay(w, SHOOTER, 0, 50, 100)
  step(w)
  local ends = w.ent.castEnd[s]
  check(ends > 0, "it casts at 50, beyond its range of 30")
  press(w, 6)
  eq(w.ent.range[s], 0, "pulled")
  eq(w.ent.castEnd[s], ends, "the cast goes on")
  local landed = false
  for _ = 1, 20 do
    if #only(step(w), "cast", w.ent.id[s]) > 0 then landed = true end
  end
  check(landed, "its bolt lands")
  for _ = 1, 200 do step(w) end
  eq(w.ent.dist[s], CONTACT, "it walks to contact")
end)

test("approach casts: a ranged caster casts on its way in and again at its range", function()
  local w = run("AP_BASE")
  local s = World.spawnEnemy(w, SHOOTER, 0)
  local id = w.ent.id[s]
  local starts = {}
  for _ = 1, 600 do
    local t = w.tick
    if #only(step(w), "castStart", id) > 0 then starts[#starts + 1] = { t = t, d = w.ent.dist[s] } end
  end
  check(#starts >= 2, "casts: " .. #starts)
  check(starts[1].d <= FROM and starts[1].d > 30 * SUB, "on the approach")
  eq(starts[2].d, 30 * SUB, "then at its range")
end)

test("approach casts: a boss is never stunned or moved, but either cancels its cast unless an ultimate's", function()
  local w = run("AP_BASE")
  local s = onRay(w, BOSS, 0, 55, 100)
  step(w)
  local ends = w.ent.castEnd[s]
  check(ends > 0, "it casts")
  press(w, 7)
  eq(w.ent.castEnd[s], ends, "an ultimate's stun leaves the cast")
  eq(w.ent.stunUntil[s], 0, "and does not stun it")
  press(w, 3)
  eq(w.ent.castEnd[s], 0, "another's cancels it")
  local d = w.ent.dist[s]
  step(w)
  eq(w.ent.dist[s], d - 100, "it walks on")
  w.ent.castCd[s] = 0
  step(w)
  check(w.ent.castEnd[s] > 0, "it casts again")
  d = w.ent.dist[s]
  press(w, 5)
  eq(w.ent.castEnd[s], 0, "a knock cancels it")
  eq(w.ent.dist[s], d, "and does not move it")
end)

test("approach casts: a slowed cast takes longer and a weakened bolt deals less", function()
  local w = run("AP_BASE")
  local s = onRay(w, BOLTER, 0, 55, 100)
  Effect.applyStatus(w, s, w.spec.statusIndex[SLOW_CAST], 0, 400)
  Effect.applyStatus(w, s, w.spec.statusIndex[WEAKEN], 0, 400)
  local t0 = w.tick
  step(w)
  eq(w.ent.castEnd[s], t0 + 30, "20 ticks, 50% longer")
  local t = w.towerSlot
  local hp = w.ent.hp[t]
  for _ = 1, 30 do step(w) end
  eq(hp - w.ent.hp[t], 30, "a bolt 40% weaker")
end)

---------------------------------------------------------------------------
-- Restore, legacy and allocation

-- Waves of approach casters, healers, ranged casters, grunts and a boss
-- against a tower whose base attack kills them.
sets.AP_RUN = base(function(c)
  c.abilities[1] = { id = 1, act = D.ACT_STRIKE, cd = 8, range = 90, school = D.FROST, tags = D.TAG_SPELL,
    power = 3000, sel = NEAR }
  c.abilities[#c.abilities + 1] = { id = 10, act = D.ACT_STRIKE, cd = 40, range = 60, school = D.FIRE,
    tags = D.TAG_SPELL, power = 1000, lockTicks = 20, stunTicks = 10,
    sel = { { filter = D.F_MARK, param = D.MARK_CASTING, score = D.S_NEAREST } } }
  c.tower.abilities[#c.tower.abilities + 1] = 10
  for i = 1, 6 do c.enemies[i].hp = 400 end
  c.enemies[BOSS].hp = 3000
  local function g(enemy, count, every, delay) return { enemy = enemy, count = count, every = every, delay = delay } end
  c.waves = {
    { at = 0, groups = { g(2, 8, 23, 0), g(4, 3, 60, 10), g(5, 6, 30, 5) } },
    { at = 300, groups = { g(6, 4, 40, 0), g(3, 3, 50, 0), g(2, 6, 17, 20) } },
    { at = 600, groups = { g(7, 1, 1, 0), g(2, 5, 30, 0) } },
  }
end)

test("approach casts: replays agree and restores mid-cast continue bit-identically", function()
  local LIMIT = 1200
  local function play(w, limit, each)
    while w.status == "running" and w.tick < limit do
      Sim.step(w)
      if each then each(w) end
    end
    return w
  end
  local a, b = play(run("AP_RUN", 5), LIMIT), play(run("AP_RUN", 5), LIMIT)
  eq(Sim.hash(a), Sim.hash(b), "same seed, same run")
  check(a.status ~= "faulted", "the run stands")
  local hashes, snaps, approach = {}, {}, 0
  play(run("AP_RUN", 6), LIMIT, function(w)
    hashes[w.tick] = Sim.hash(w)
    local ent = w.ent
    local mid = false
    for i = 1, ent.orderN do
      local s = ent.order[i]
      if ent.alive[s] and ent.team[s] == World.TEAM_ENEMY and ent.castEnd[s] > 0 and ent.dist[s] > ent.stop[s] then
        mid = true
      end
    end
    if mid then
      approach = approach + 1
      if approach % 37 == 1 then snaps[#snaps + 1] = Sim.snapshot(w) end
    end
  end)
  check(approach > 50, "ticks with an approach cast under way: " .. approach)
  check(#snaps >= 4, "snapshots mid-cast: " .. #snaps)
  for _, s in ipairs(snaps) do
    local w = assert(Sim.restore(s))
    eq(Sim.snapshot(w), s, "re-snapshot")
    local stop = w.tick + 150
    play(w, stop, function(x) eq(Sim.hash(x), hashes[x.tick], "restored, tick " .. x.tick) end)
  end
  -- A taunted caster mid-cast at its source.
  local w = run("AP_BASE")
  local ward = placeWard(w, 60, 60)
  local s = World.spawnEnemy(w, BOLTER, 0)
  Effect.applyTaunt(w, s, ward, 100000)
  check(untilCast(w, s, 200), "it casts at the ward")
  step(w)
  local r = assert(Sim.restore(Sim.snapshot(w)))
  for _ = 1, 100 do
    Sim.step(w)
    Sim.step(r)
    eq(Sim.hash(r), Sim.hash(w), "restored taunted caster, tick " .. w.tick)
  end
end, nil, 1)

test("approach casts: a caster without castFrom is left as it was, in content that has one", function()
  -- The legacy caster walks in and casts only at contact, the same tick
  -- by tick as in content where no enemy casts on its approach.
  local function trace(class)
    local w = run(class)
    eq(w.spec.enemies[LEGACY].castFrom, 0, "no castFrom")
    local s = World.spawnEnemy(w, LEGACY, 0)
    local h = onRay(w, HEALER, 30, 50, 100)
    w.ent.hp[h] = 500
    local out = {}
    for _ = 1, 500 do
      local evs = step(w)
      local starts = only(evs, "castStart", w.ent.id[s])
      out[#out + 1] = table.concat({ w.ent.dist[s], w.ent.castEnd[s], w.ent.castCd[s], w.ent.cd[s],
        #starts, #only(evs, "cast", w.ent.id[s]), #only(evs, "hit", w.ent.id[s]) }, " ")
      if #starts > 0 then eq(w.ent.dist[s], CONTACT, "a legacy caster casts only at contact") end
    end
    return out
  end
  local mixed, legacy = trace("AP_BASE"), trace("AP_LEGACY")
  eq(#mixed, #legacy, "the same length")
  for i = 1, #mixed do eq(mixed[i], legacy[i], "tick " .. i) end
  -- A healer without castFrom attacks at contact rather than cast on its
  -- approach.
  local w = run("AP_LEGACY")
  eq(w.spec.anyCastFrom, 0, "no approach casts")
  local h = onRay(w, HEALER, 0, 50, 100)
  w.ent.hp[h] = 500
  local tick = untilCast(w, h, 200)
  eq(w.ent.dist[h], CONTACT, "it heals once in position")
  check(tick and tick > w.tick - 5, "on arrival")
end)

-- A set on the shared roster, whichever roster the classes play.
local ON_SHARED = T.sharedSet("PALADIN")

test("approach casts: no class off the roster, the fixture or the test content casts on the approach", function()
  -- A class set on Content.roster uses them by design.
  local names = { "TEST", ON_SHARED }
  for _, class in ipairs(ns.Content.classes) do
    local set = ns.Content.sets[class]
    if set and set.enemies ~= ns.Content.roster.enemies then names[#names + 1] = class end
  end
  for _, name in ipairs(names) do
    local s = Sim.compile(ns.Content.sets[name])
    eq(s.anyCastFrom, 0, name)
    for i = 1, s.enemyN do eq(s.enemies[i].castFrom, 0, name .. " enemy " .. i) end
  end
  eq(Sim.compile(ns.Content.fixture).anyCastFrom, 0, "the fixture")
end)

test("approach casts: step() allocates nothing with 300 approach casters, healers and grunts", function()
  local w = run("AP_BASE")
  local ward = placeWard(w, 40, -40)
  local slots = {}
  for i = 1, 300 do
    local e = ({ BOLTER, HEALER, GRUNT, SHOOTER, LEGACY })[i % 5 + 1]
    local s = World.spawnEnemy(w, e, (i * 53) % 256, (40 + i % 60) * SUB)
    if i % 7 == 0 then w.ent.hp[s] = 300 end
    if i % 11 == 0 then Effect.applyTaunt(w, s, ward, 300) end
    slots[#slots + 1] = s
  end
  for _ = 1, 10 do Sim.step(w) end
  local casting = 0
  for _, s in ipairs(slots) do
    if w.ent.castEnd[s] > 0 and w.ent.dist[s] > w.ent.stop[s] then casting = casting + 1 end
  end
  check(casting > 50, "approach casts under way: " .. casting)
  local kb = T.allocatedKB(function()
    for _ = 1, 300 do Sim.step(w) end
  end)
  eq(w.status, "running", "the run stands")
  check(kb == 0, ("step allocated %.3f KB over 300 ticks"):format(kb))
end)

test("approach casts: 24 healers on their approach with nobody hurt in range, among 500, stay in the tick budget", function()
  -- Held between castFrom and contact, a healer whose cooldown is over
  -- looks for someone hurt on every tick; a grunt far off is hurt.
  local w = run("AP_BASE")
  local healers = {}
  for i = 1, 24 do
    local s = onRay(w, HEALER, (i * 53) % 256, 40 + i % 15)
    healers[#healers + 1] = s
  end
  for i = 1, 475 do onRay(w, GRUNT, (i * 29) % 256, 90) end
  w.ent.hp[w.ent.order[w.ent.orderN]] = 10
  for _ = 1, 20 do Sim.step(w) end
  local ticks = 300
  local t0 = os.clock()
  for _ = 1, ticks do Sim.step(w) end
  local per = (os.clock() - t0) * 1000 / ticks
  io.write(("     %.3f ms per tick\n"):format(per))
  for _, s in ipairs(healers) do
    eq(w.ent.castEnd[s], 0, "no healer casts")
    eq(w.ent.castCd[s], 0, "with its cooldown over")
  end
  check(per < 2, ("%.3f ms per tick is over the 2 ms bound"):format(per))
end)

---------------------------------------------------------------------------
-- Compile checks

test("approach casts: compile checks", function()
  local function with(e, more)
    return base(function(c)
      for k, v in pairs(more) do c.enemies[e][k] = v end
    end)
  end
  rejects(with(GRUNT, { castFrom = 58 }), "an approach cast needs a bolt or a heal")
  rejects(with(GRUNT, { castFrom = 1 }), "an approach cast needs a bolt or a heal")
  rejects(base(function(c)
    c.enemies[7] = { kind = 8, hp = 1000, armor = 0, radius = 2, speed = 100, damage = 0, cooldown = 20, range = 0,
      castKind = D.CAST_SUMMON, castTicks = 20, castEvery = 200, castEnemy = 5, castCount = 2, castFrom = 58 }
  end), "a summoner casts wherever it stands, with no approach cast")
  rejects(with(BOLTER, { castFrom = 101 }), "an approach cast starts beyond the spawn ring")
  rejects(with(BOLTER, { castFrom = 141 }), "content field castFrom out of range")
  rejects(with(BOLTER, { castFrom = -1 }), "content field castFrom out of range")
  local s = accepts(with(BOLTER, { castFrom = 100 }), "castFrom at the spawn ring")
  eq(s and s.enemies[BOLTER].castFrom, 100 * SUB, "in sub-units")
  s = accepts(with(GRUNT, { castFrom = 0 }), "castFrom 0 on an enemy without a cast")
  eq(s and s.anyCastFrom, 1, "the others still cast on the approach")
  s = accepts(sets.AP_LEGACY, "no castFrom")
  eq(s and s.anyCastFrom, 0, "nothing casts on the approach")
  -- castFrom is not a reach: a tower whose base attack reaches 16 meets
  -- enemies that cast from 58.
  local function short(more)
    return base(function(c)
      c.abilities[1].range = 16
      c.enemies[SHOOTER].range = 0
      for k, v in pairs(more or {}) do c.enemies[BOLTER][k] = v end
    end)
  end
  s = accepts(short(), "a short base attack")
  eq(s and s.enemies[BOLTER].castFrom, FROM, "castFrom kept")
  rejects(short({ range = 17 }), "an enemy outranges the tower")
end)
