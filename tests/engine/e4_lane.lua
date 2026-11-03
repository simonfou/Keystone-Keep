-- The action lane: one global cooldown and cast bar for the tower's lane
-- members, in pass order, hasted, bypassed by triggers, through
-- fallbacks, saved and restored; then a mixed run of costs, counter rules
-- and the lane that replays, restores and allocates nothing. Built on
-- small content of its own, registered at load as Content.sets.LANE_*.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local World = Sim.World
local test, eq, check = T.test, T.eq, T.check

local NEAR = { { filter = D.F_ANY, score = D.S_NEAREST } }
local LOCAL = D.TAG_LOCAL
local GRUNT = 1

local function base(abilities, gcd)
  local c = {
    rules = { spawnRadius = 100, armorK = 100 },
    unit = 100,
    tower = { kind = 1, x = 0, y = 0, radius = 8, hp = 1000000, armor = 0, abilities = {}, gcd = gcd,
      mods = { { stat = D.M_CRIT, value = -500 } } },
    abilities = {},
    buffs = { { id = 1, duration = 200 } },
    counters = { { id = 1, cap = 5 } },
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

local function run(class, seed)
  return Sim.newRun({ seed = seed or 7, keystone = 1, class = class })
end

local function park(w, e, x, y)
  local s = World.spawnEnemy(w, e, 0)
  w.ent.x[s], w.ent.y[s] = x * 256, y * 256
  w.ent.dist[s], w.ent.speed[s] = 0, 0
  w.grid.stale = true
  return s
end

-- Steps once; returns the ability ids fired (shot events) and the lane
-- events, as { a, b, v }.
local function step(w)
  Sim.drainEvents(w, function() end)
  Sim.step(w)
  local fired, lanes = {}, {}
  Sim.drainEvents(w, function(kind, a, b, x, y, v)
    if kind == "shot" then fired[#fired + 1] = v end
    if kind == "lane" then lanes[#lanes + 1] = { a = a, b = b, v = v } end
  end)
  return fired, lanes
end

-- Steps to tick limit; returns for each ability id the ticks it fired on,
-- as a comma list.
local function fireTicks(w, limit, each)
  local out = {}
  while w.status == "running" and w.tick < limit do
    if each then each(w) end
    local t = w.tick
    for _, id in ipairs((step(w))) do
      out[id] = out[id] or {}
      out[id][#out[id] + 1] = t
    end
  end
  for id, list in pairs(out) do out[id] = table.concat(list, ",") end
  return out
end

local function has(list, v)
  for _, x in ipairs(list or {}) do
    if x == v then return true end
  end
  return false
end

local function rejects(content, msg)
  local ok, err = pcall(Sim.compile, content)
  check(not ok, msg .. ": accepted")
  eq(err, msg, "the rule that fires")
end

local function reason(w)
  local _, err = Sim.restore(Sim.snapshot(w))
  return err
end

---------------------------------------------------------------------------
-- Order, busy time and haste

-- gcd 20: lane member 2 (prio 3, cd 40), lane member 3 (cd 10) and row 4,
-- off the lane (cd 5).
sets.LANE_ORDER = base({
  quietBase(1),
  strike(2, 40, { lane = 1, prio = 3 }),
  strike(3, 10, { lane = 1 }),
  strike(4, 5),
}, 20)

test("lane: members fire one at a time, in pass order; other rows ignore it", function()
  local w = run("LANE_ORDER")
  park(w, GRUNT, 30, 0)
  local at = fireTicks(w, 121)
  -- 2 takes the lane at 0, 40, 80 and 120 (its early pass comes first);
  -- 3, ready from tick 0 and every 10 ticks, takes it whenever 2 does not.
  eq(at[2], "0,40,80,120", "the early member")
  eq(at[3], "20,60,100", "the normal member, in the gaps")
  eq(at[4], "0,5,10,15,20,25,30,35,40,45,50,55,60,65,70,75,80,85,90,95,100,105,110,115,120", "off the lane")
  eq(w.laneAt, 140, "closed until 20 ticks after the last firing")
end)

-- Member 2 casts for 30 ticks (cd 60); member 3 takes the gcd (cd 1).
local function busy(haste)
  local c = base({ quietBase(1), strike(2, 60, { lane = 1, busy = 30, tags = D.TAG_SPELL + LOCAL }),
    strike(3, 1, { lane = 1 }) }, 20)
  if haste then c.tower.mods[2] = { stat = D.M_HASTE, tag = LOCAL, value = haste } end
  return c
end
sets.LANE_BUSY = busy()
sets.LANE_HASTE = busy(10000)
sets.LANE_SLOW = busy(-9500)

test("lane: a member's busy time keeps the others out, and haste shortens it", function()
  local w = run("LANE_BUSY")
  park(w, GRUNT, 30, 0)
  local fired, lanes = step(w)
  check(has(fired, 2) and not has(fired, 3), "2 casts first")
  eq(#lanes, 1, "one lane event")
  eq(lanes[1].a, w.ent.id[w.towerSlot], "the tower holds the lane")
  eq(lanes[1].b, 2, "for ability 2")
  eq(lanes[1].v, 30, "until tick 30")
  local at = fireTicks(w, 101)
  eq(at[3], "30,50,100", "3 waits out the cast, then fires on its gcd")
  -- 2 is ready at 60, with the lane closed to 70; there it comes first in
  -- row order.
  eq(at[2], "70", "2 again at the first opening once ready")
  -- +100% haste on 2: its cast takes 15 ticks, and its cooldown 30.
  w = run("LANE_HASTE")
  park(w, GRUNT, 30, 0)
  at = fireTicks(w, 71)
  -- Its hasted cooldown readies it at 30, while 3's gcd holds the lane to
  -- 35.
  eq(at[2], "0,35,70", "2 at each opening once ready")
  eq(at[3], "15,50", "3 after each 15-tick cast")
  -- At the slowest rate (10%), 30 ticks of busy hold the lane 300 ticks.
  w = run("LANE_SLOW")
  park(w, GRUNT, 30, 0)
  step(w)
  eq(w.laneAt, 300, "busy x 10")
end)

-- Two busy-1 members (cd 5) under +100% haste: half a tick of busy time.
sets.LANE_TICK = (function()
  local c = base({ quietBase(1), strike(2, 5, { lane = 1, busy = 1 }), strike(3, 5, { lane = 1, busy = 1 }) })
  c.tower.mods[2] = { stat = D.M_HASTE, value = 10000 }
  return c
end)()

test("lane: a firing closes the lane for one tick at least, so one member fires a tick", function()
  local w = run("LANE_TICK")
  park(w, GRUNT, 30, 0)
  local members = 0
  for _ = 1, 100 do
    local tick = w.tick
    local fired, lanes = step(w)
    local n = 0
    for _, id in ipairs(fired) do
      if id == 2 or id == 3 then n = n + 1 end
    end
    check(n <= 1, "tick " .. tick .. ": " .. n .. " members fired")
    members = members + n
    if n == 1 then eq(lanes[1].v, tick + 1, "tick " .. tick .. ": closed to the next tick") end
  end
  -- Each is ready every 2.5 ticks hasted: together 0.8 a tick, all fired.
  eq(members, 80, "every ready member, one a tick")
end)

---------------------------------------------------------------------------
-- Triggers and members that cannot fire

-- Member 2 (cd 1, gcd 20); row 3 off the lane (cd 7) fires member 2 as an
-- extra attack on each cast.
sets.LANE_EXTRA = (function()
  local c = base({ quietBase(1), strike(2, 1, { lane = 1 }), strike(3, 7) }, 20)
  c.tower.triggers = { { on = D.ON_CAST, ability = 3, effect = D.EFF_EXTRA, a = 2, b = 1, c = 10000 } }
  return c
end)()

test("lane: a trigger fires a member outside the lane and leaves the lane as it was", function()
  local w = run("LANE_EXTRA")
  park(w, GRUNT, 30, 0)
  local lanes = {}
  local at = fireTicks(w, 41, function(x) lanes[x.tick] = x.laneAt end)
  -- At 0, member 2 fires (lane to 20), then 3 and its extra.
  eq(at[2], "0,0,7,14,20,21,28,35,40", "on the lane every 20 ticks, extras every 7")
  eq(lanes[8], 20, "the extra at 7 left the lane closing at 20")
  eq(lanes[21], 40, "the lane firing at 20 closed it to 40")
end)

-- gcd 20: member 2 (prio 3) needs buff 1, which is never up; member 3
-- (prio 4) has a cost it cannot pay; member 4 (prio 5) reaches 5 units;
-- member 5 fires.
sets.LANE_SKIP = base({
  quietBase(1),
  strike(2, 10, { lane = 1, prio = 3, needBuff = 1 }),
  strike(3, 10, { lane = 1, prio = 4, ctr = 1, cost = 5 }),
  strike(4, 10, { lane = 1, prio = 5, range = 5 }),
  strike(5, 10, { lane = 1 }),
}, 20)

test("lane: a member that cannot fire leaves the lane open for the next", function()
  local w = run("LANE_SKIP")
  park(w, GRUNT, 30, 0)
  local fired, lanes = step(w)
  eq(table.concat(fired, ","), "5", "gate, cost and range each pass the lane on")
  eq(lanes[1].b, 5, "member 5 holds it")
  eq(w.laneAt, 20, "for its gcd")
  w.ctr.value[1] = 5
  local at = fireTicks(w, 41)
  eq(at[3], "20", "the paid member takes the next opening")
  eq(at[5], "40", "and 5 the one after")
end)

---------------------------------------------------------------------------
-- Fallbacks

-- gcd 20. Member 2 (busy 40, out of reach) falls back to passive Throw
-- (3); member 4 (busy 10, gated off) to timed lane member 5 (busy 30);
-- member 6 (busy 10, gated off) to timed row 7 off the lane.
local function fallback(which)
  local list = { quietBase(1) }
  if which == 1 then
    list[2] = strike(2, 100, { lane = 1, busy = 40, range = 5, orElse = 3 })
    list[3] = strike(3, 1, { passive = 1 })
  elseif which == 2 then
    list[2] = strike(4, 100, { lane = 1, busy = 10, needBuff = 1, orElse = 5 })
    list[3] = strike(5, 100, { lane = 1, busy = 30 })
  else
    list[2] = strike(6, 100, { lane = 1, busy = 10, needBuff = 1, orElse = 7 })
    list[3] = strike(7, 100)
  end
  list[4] = strike(8, 1, { lane = 1 })
  return base(list, 20)
end
sets.LANE_FB_PASSIVE = fallback(1)
sets.LANE_FB_LANE = fallback(2)
sets.LANE_FB_TIMED = fallback(3)

test("lane: a fallback's firing counts as the lane's, closed by its own busy time when it is a member", function()
  for _, case in ipairs({
    { "LANE_FB_PASSIVE", 3, 40, "a passive fallback, for the member's busy" },
    { "LANE_FB_LANE", 5, 30, "a timed lane member, for its own busy" },
    { "LANE_FB_TIMED", 7, 10, "a timed row off the lane, for the member's busy" },
  }) do
    local w = run(case[1])
    park(w, GRUNT, 30, 0)
    local fired, lanes = step(w)
    check(has(fired, case[2]) and not has(fired, 8), case[4] .. ": the fallback fired, 8 waits")
    eq(#lanes, 1, case[4] .. ": one lane event")
    eq(lanes[1].b, case[2], case[4] .. ": naming the fallback")
    eq(w.laneAt, case[3], case[4])
  end
end)

-- gcd 20: member 2 (prio 3, cd 5, out of reach) falls back to passive
-- Throw (3); member 4 (cd 30) closes the lane at 0.
sets.LANE_FB_CLOSED = base({
  quietBase(1),
  strike(4, 30, { lane = 1, prio = 2 }),
  strike(2, 5, { lane = 1, prio = 3, range = 5, orElse = 3 }),
  strike(3, 1, { passive = 1 }),
}, 20)

test("lane: while the lane is closed a member waits, and its fallback with it", function()
  local w = run("LANE_FB_CLOSED")
  park(w, GRUNT, 30, 0)
  local at = fireTicks(w, 41)
  -- 2 is ready every tick from 0, out of reach: its Throw waits for the
  -- lane, closed by 4 to 20, and holds it to 40 in turn.
  eq(at[4], "0,40", "4 takes the lane at 0, and at 40 once it opens")
  eq(at[3], "20", "Throw only when the lane opens for 2")
  eq(w.laneAt, 60, "4's firing at 40")
end)

---------------------------------------------------------------------------
-- Channels

-- gcd 20: Mind Flay (2) channels 60 ticks on the nearest enemy within 40,
-- its hit echoed 20 and 40 ticks later; Penance (3, prio 6) is ready from
-- tick 5 and reaches 72. Enemy 2 takes 150 to kill: Flay's hit and its
-- first echo.
local function channel(on)
  local c = base({
    quietBase(1),
    strike(2, 60, { lane = 1, busy = 60, channel = on, range = 40, power = 10000 }),
    strike(3, 240, { lane = 1, busy = 60, range = 72, prio = 6, delay = 5, power = 100 }),
  }, 20)
  c.enemies[2] = { kind = 3, hp = 150, armor = 0, radius = 2, speed = 100, damage = 0, cooldown = 20, range = 0 }
  c.tower.triggers = {
    { on = D.ON_CAST, ability = 2, noEcho = 1, effect = D.EFF_ECHO, a = 20, b = 10000 },
    { on = D.ON_CAST, ability = 2, noEcho = 1, effect = D.EFF_ECHO, a = 40, b = 10000 },
  }
  return c
end
sets.LANE_CHANNEL = channel(1)
sets.LANE_CAST = channel(0)

-- Steps to tick limit; returns Penance's first firing tick and every lane
-- event as "tick:ability:open".
local function channelRun(class, target)
  local w = run(class)
  park(w, target, 30, 0)
  park(w, GRUNT, 70, 0)
  local penance, log = nil, {}
  while w.tick < 70 do
    local t = w.tick
    local fired, lanes = step(w)
    if has(fired, 3) and not penance then penance = t end
    for _, l in ipairs(lanes) do log[#log + 1] = t .. ":" .. l.b .. ":" .. l.v end
  end
  return penance, table.concat(log, ","), w
end

test("lane: a channel's target dying opens the lane at the next tick", function()
  local p, log, w = channelRun("LANE_CHANNEL", 2)
  -- The echo at 20 kills it; at 21 the channel ends and Penance fires.
  eq(log, "0:2:60,21:0:21,21:3:81", "Flay, its early end, then Penance")
  eq(p, 21, "Penance takes the lane the tick after the death")
  eq(w.laneTgt, 0, "no channel left")
  -- A target that lives holds the lane the whole channel; so does a cast.
  p, log = channelRun("LANE_CHANNEL", GRUNT)
  eq(log, "0:2:60,60:3:120", "the full channel")
  eq(p, 60, "Penance after it")
  p, log = channelRun("LANE_CAST", 2)
  eq(log, "0:2:60,60:3:120", "not a channel: the death ends nothing")
  eq(p, 60, "Penance after the cast")
  -- A new enemy in the dead target's slot is not the channel's target.
  w = run("LANE_CHANNEL")
  local slot = park(w, 2, 30, 0)
  park(w, GRUNT, 70, 0)
  for _ = 1, 21 do Sim.step(w) end
  eq(w.laneTgt, slot, "the channel still names the slot")
  check(not w.ent.alive[slot], "its target died at 20")
  eq(park(w, GRUNT, 30, 0), slot, "a grunt takes the slot")
  local fired = step(w)
  check(has(fired, 3), "Penance at 21 all the same")
end)

test("lane: restore continues mid-channel and refuses a channel target out of range", function()
  local w = run("LANE_CHANNEL")
  park(w, 2, 30, 0)
  park(w, GRUNT, 70, 0)
  for _ = 1, 10 do Sim.step(w) end
  check(w.laneTgt > 0 and w.laneTgtId > 0, "mid-channel")
  local s = Sim.snapshot(w)
  local back = assert(Sim.restore(s))
  eq(back.laneTgt, w.laneTgt, "the target slot restored")
  eq(back.laneTgtId, w.laneTgtId, "and its id")
  eq(Sim.snapshot(back), s, "re-snapshot")
  local opened
  for _ = 1, 60 do
    local t = w.tick
    Sim.step(w)
    Sim.step(back)
    eq(Sim.hash(back), Sim.hash(w), "tick " .. t)
    eq(back.laneAt, w.laneAt, "lane at tick " .. t)
    if not opened and w.laneTgt == 0 then opened = t end
  end
  eq(opened, 21, "both end the channel early")
  -- The target is saved and hashed.
  w = run("LANE_CHANNEL")
  park(w, 2, 30, 0)
  for _ = 1, 3 do Sim.step(w) end
  local h, keep, keepId = Sim.hash(w), w.laneTgt, w.laneTgtId
  w.laneTgtId = keepId + 1
  check(Sim.hash(w) ~= h, "the id is hashed")
  w.laneTgtId = keepId
  w.laneTgt = keep - 1
  check(Sim.hash(w) ~= h, "the slot is hashed")
  w.laneTgt = w.ent.top
  eq(reason(w), nil, "the top slot")
  w.laneTgt = w.ent.top + 1
  eq(reason(w), "snapshot lane target out of range", "past the top slot")
  w.laneTgt = -1
  eq(reason(w), "snapshot lane target out of range", "below 0")
  w.laneTgt = keep
  w.laneTgtId = 0
  eq(reason(w), "snapshot lane target out of range", "a slot with no id")
  w.laneTgt, w.laneTgtId = 0, keepId
  eq(reason(w), "snapshot lane target out of range", "an id with no slot")
  w.laneTgtId = -1
  eq(reason(w), "snapshot lane target out of range", "a negative id")
end)

---------------------------------------------------------------------------
-- Saved state

-- A cast of 30 ticks every 50 (first in its pass), and a gcd member, on a
-- slot ward and the tower.
sets.LANE_SAVE = (function()
  local c = base({
    quietBase(1),
    with(strike(2, 50, { lane = 1, busy = 30, power = 100, prio = 3 }), { notOnTower = true }),
    strike(3, 1, { lane = 1, power = 100 }),
  }, 20)
  c.wards = { { id = 101, kind = 20, hpBp = 1000, elem = D.EARTH, abilities = { 2 } } }
  c.tower.totems = { 101 }
  return c
end)()

sets.LANE_NONE = base({ strike(1, 10) })

test("lane: a slot ward's member shares the tower's lane; restore continues mid-cast and refuses a lane past its bound", function()
  local w = run("LANE_SAVE")
  park(w, GRUNT, 30, 0)
  local at = fireTicks(w, 101)
  eq(at[2], "0,50,100", "the stance's cast every 50")
  eq(at[3], "30,80", "the tower's member after each cast")
  for _ = 1, 12 do Sim.step(w) end
  check(w.laneAt > w.tick, "mid-cast")
  local s = Sim.snapshot(w)
  local back = assert(Sim.restore(s))
  eq(back.laneAt, w.laneAt, "the lane restored")
  eq(Sim.snapshot(back), s, "re-snapshot")
  for _ = 1, 100 do
    Sim.step(w)
    Sim.step(back)
    eq(Sim.hash(back), Sim.hash(w), "tick " .. w.tick)
  end
  local keep = w.laneAt
  w.laneAt = keep + 1
  check(Sim.hash(w) ~= Sim.hash(back), "the lane is hashed")
  w.laneAt = w.tick + World.LANE_MAX
  eq(reason(w), nil, "at its bound")
  w.laneAt = w.tick + World.LANE_MAX + 1
  eq(reason(w), "snapshot lane out of range", "past it")
  w.laneAt = -1
  eq(reason(w), "snapshot lane out of range", "below 0")
  -- Content without a lane neither saves nor hashes it.
  local plain = run("LANE_EXTRA")
  check(plain.spec.anyLane == 1, "the extra set has a lane")
  local none = run("LANE_NONE")
  eq(none.spec.anyLane, 0, "no lane")
  local h = Sim.hash(none)
  none.laneAt = 5
  none.laneTgt, none.laneTgtId = 1, 1
  eq(Sim.hash(none), h, "not hashed without a lane")
end)

---------------------------------------------------------------------------
-- Compile checks

test("lane: compile checks", function()
  check(pcall(Sim.compile, base({ strike(1, 10, { lane = 1 }) }, 20)), "a member on the gcd")
  check(pcall(Sim.compile, base({ strike(1, 10, { lane = 1, busy = 5 }) })), "a member with its own busy")
  rejects(base({ strike(1, 10, { lane = 1 }) }), "a lane member needs a busy time or a gcd")
  rejects(base({ strike(1, 10, { busy = 5 }) }, 20), "a busy time needs a lane")
  rejects(base({ strike(1, 10) }, 20), "a gcd needs a lane member")
  rejects(base({ strike(1, 10), strike(2, 10, { lane = 1, passive = 1 }) }, 20), "a lane member is timed")
  rejects(base({ strike(1, 10, { lane = 2 }) }, 20), "content field lane out of range")
  rejects(base({ strike(1, 10, { lane = 1, busy = 10001 }) }), "content field busy out of range")
  check(pcall(Sim.compile, base({ strike(1, 10, { lane = 1, channel = 1 }) }, 20)), "a channel")
  rejects(base({ strike(1, 10), strike(2, 10, { channel = 1 }) }, 20), "a channel needs a lane")
  rejects(base({ strike(1, 10, { lane = 1 }), { id = 2, act = D.ACT_AREA, cd = 10, range = 30, radius = 10,
    school = D.NATURE, lane = 1, channel = 1 } }, 20), "a channel needs a target")
  rejects(base({ strike(1, 10, { lane = 1, channel = 2 }) }, 20), "content field channel out of range")
  local ult = base({ strike(1, 10), strike(2, 10, { lane = 1 }) }, 20)
  ult.tower.abilities, ult.tower.ultimate = { 1 }, 2
  rejects(ult, "a lane member is timed")
  -- A pet's or a placed ward's rows stay off the lane; a slot ward's join.
  local pet = base({ strike(1, 10, { lane = 1 }),
    { id = 2, act = D.ACT_SUMMON, cd = 100, school = D.NATURE, pet = 201 },
    with(strike(3, 10, { lane = 1 }), { notOnTower = true }) }, 20)
  pet.pets = { { id = 201, kind = 30, hp = 100, speed = 1, reach = 10, abilities = { 3 } } }
  rejects(pet, "only the tower's and its slot wards' abilities join the lane")
  local placed = base({ strike(1, 10, { lane = 1 }),
    { id = 2, act = D.ACT_PLACE, cd = 100, range = 30, school = D.NATURE, ward = 101 },
    with(strike(3, 10, { lane = 1 }), { notOnTower = true }) }, 20)
  placed.wards = { { id = 101, kind = 20, hpBp = 1000, abilities = { 3 } } }
  placed.tower.placeable = 2
  placed.tower.abilities = { 1 }
  rejects(placed, "only the tower's and its slot wards' abilities join the lane")
  local place = base({ strike(1, 10, { lane = 1 }),
    { id = 2, act = D.ACT_PLACE, cd = 100, range = 30, school = D.NATURE, ward = 101, lane = 1 } }, 20)
  place.wards = { { id = 101, kind = 20, hpBp = 1000 } }
  place.tower.placeable = 2
  place.tower.abilities = { 1 }
  rejects(place, "a lane member is timed")
end)

---------------------------------------------------------------------------
-- A mixed run

-- The fixture's waves and enemies with a lane (gcd 10), a 25-tick
-- channel, a builder whose hits gain combo points and rage (waveBp,
-- fade), a finisher that spends them all for more power, an Execute-like
-- row with a cost modifier, a counter-scaled modifier, a chain that
-- bounces per point, Ready and Spend effects, and a hold buff.
sets.LANE_MIX = (function()
  local c = T.deepCopy(ns.Content.fixture)
  local tags = D.TAG_SPELL
  c.tower.hp = 100000
  c.tower.gcd = 10
  c.abilities = {
    { id = 1, act = D.ACT_STRIKE, cd = 9, range = 40, school = D.NATURE, tags = tags, power = 6000, sel = NEAR,
      lane = 1, orElse = 6 },
    { id = 2, act = D.ACT_STRIKE, cd = 30, range = 50, school = D.FIRE, tags = tags + LOCAL, power = 9000, sel = NEAR,
      lane = 1, busy = 25, prio = 3, channel = 1 },
    { id = 3, act = D.ACT_STRIKE, cd = 12, range = 50, school = D.NATURE, tags = tags, power = 4000, sel = NEAR,
      ctr = 1, cost = 3, costMax = 5, perPoint = 2000, lane = 1, prio = 5 },
    { id = 4, act = D.ACT_CHAIN, cd = 21, range = 50, school = D.NATURE, tags = tags, power = 3000, sel = NEAR,
      jumps = 1, jumpRange = 20, jumpCtr = 1, jumpsPer = 1, ctr = 2, cost = 10, costMax = 30, costStep = 10 },
    { id = 5, act = D.ACT_BUFF, cd = 200, school = D.ARCANE, buff = 1, ctr = 2, below = 90 },
    { id = 6, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 90, school = D.NATURE, tags = tags, power = 2000,
      sel = NEAR },
  }
  c.tower.abilities = { 1, 2, 3, 4, 5, 6 }
  c.buffs = { { id = 1, duration = 60, mods = { { stat = D.M_DAMAGE, tag = LOCAL, value = 2000, ctr = 1 } } } }
  c.counters = {
    { id = 1, cap = 5, decay = 200, fade = 1, hold = 1 },
    { id = 2, cap = 100, waveBp = 5000 },
  }
  c.tower.mods = { { stat = D.M_CRIT, value = 1500 }, { stat = D.M_COST, tag = LOCAL, value = -1 } }
  c.tower.triggers = {
    { on = D.ON_HIT, ability = 1, effect = D.EFF_COUNTER, a = 1, b = 1 },
    { on = D.ON_HIT, effect = D.EFF_COUNTER, a = 2, b = 4, chance = 5000 },
    { on = D.ON_CRIT, effect = D.EFF_READY, a = 1, b = 1, c = 2 },
    { on = D.ON_KILL, effect = D.EFF_SPEND, a = 2, b = 3 },
    { on = D.ON_WAVE, effect = D.EFF_COUNTER, a = 2, b = 20 },
  }
  return c
end)()

test("resources and lane: replays agree, restores continue bit-identically, step allocates nothing", function()
  local LIMIT = 1500
  local function play(w, limit, each)
    while w.status == "running" and w.tick < limit do
      Sim.step(w)
      if each then each(w) end
    end
    return w
  end
  local a, b = play(run("LANE_MIX", 5), LIMIT), play(run("LANE_MIX", 5), LIMIT)
  eq(Sim.hash(a), Sim.hash(b), "same seed, same run")
  check(a.status ~= "faulted", "the run stands")
  local seen = T.firedIds(run("LANE_MIX", 5), LIMIT)
  for id = 1, 6 do check(seen[id], "ability " .. id .. " fires") end
  local hashes, snaps = {}, {}
  local lanes, full, early = 0, 0, 0
  play(run("LANE_MIX", 6), LIMIT, function(w)
    hashes[w.tick] = Sim.hash(w)
    Sim.drainEvents(w, function(kind, a, b) if kind == "lane" and b == 0 then early = early + 1 end end)
    if w.laneAt > w.tick then lanes = lanes + 1 end
    if w.ctr.value[1] == 5 then full = full + 1 end
    if w.tick % 89 == 13 then snaps[#snaps + 1] = Sim.snapshot(w) end
  end)
  check(lanes > 100, "the lane is closed often: " .. lanes)
  check(early > 0, "channels end early: " .. early)
  check(full > 0, "the combo points fill")
  check(#snaps >= 10, "snapshots: " .. #snaps)
  for _, s in ipairs(snaps) do
    local w = assert(Sim.restore(s))
    eq(Sim.snapshot(w), s, "re-snapshot")
    local stop = math.min(w.tick + 120, LIMIT)
    play(w, stop, function(x) eq(Sim.hash(x), hashes[x.tick], "restored, tick " .. x.tick) end)
  end
  local w = run("LANE_MIX", 7)
  for _ = 1, 50 do Sim.step(w) end
  local kb = T.allocatedKB(function()
    for _ = 1, 400 do Sim.step(w) end
  end)
  check(kb == 0, ("step allocated %.3f KB over 400 ticks"):format(kb))
end)
