-- Counter rules: a share kept across wave starts, a decay that counts from
-- the first gain, a hold buff, the spend and ready effects, modifiers
-- that scale with a counter and chains that bounce once more per point.
-- Built on small content of its own, registered at load as
-- Content.sets.CTR_*.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local World, Buff = Sim.World, Sim.Buff
local test, eq, check = T.test, T.eq, T.check

local NEAR = { { filter = D.F_ANY, score = D.S_NEAREST } }
local LOCAL = D.TAG_LOCAL
local GRUNT = 1

local function base(abilities, counters)
  local c = {
    rules = { spawnRadius = 100, armorK = 100 },
    unit = 100,
    tower = { kind = 1, x = 0, y = 0, radius = 8, hp = 1000000, armor = 0, abilities = {},
      mods = { { stat = D.M_CRIT, value = -500 } } },
    abilities = {},
    buffs = { { id = 1, duration = 200 } },
    counters = counters or { { id = 1, cap = 100 } },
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
-- of each keep-side hit.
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

---------------------------------------------------------------------------
-- Wave starts

-- Rage halves at each wave start, then a wave-start trigger gains 10;
-- counter 2 keeps all it holds; counter 3 empties at each wave start and
-- refills 25 ticks after it reached 0.
sets.CTR_WAVE = (function()
  local c = base({ quietBase(1) }, { { id = 1, cap = 100, waveBp = 5000, refill = 1000 }, { id = 2, cap = 100 },
    { id = 3, cap = 10, waveBp = 0, refill = 25 } })
  c.waves = {
    { at = 10, groups = { { enemy = 2, count = 1, every = 1, delay = 0 } } },
    { at = 50, groups = { { enemy = 2, count = 1, every = 1, delay = 0 } } },
    { at = 90, groups = { { enemy = 2, count = 1, every = 1, delay = 0 } } },
  }
  c.tower.triggers = { { on = D.ON_WAVE, effect = D.EFF_COUNTER, a = 1, b = 10 } }
  return c
end)()

test("counters: waveBp keeps a share at each wave start, before the wave-start triggers", function()
  local w = run("CTR_WAVE")
  check(w.spec.anyWaveBp == 1, "the content scales a counter at wave starts")
  w.ctr.value[1], w.ctr.value[2] = 61, 61
  for _ = 1, 11 do Sim.step(w) end
  eq(w.ctr.value[1], 40, "61 halves to 30, then gains 10")
  eq(w.ctr.value[2], 61, "a counter without waveBp keeps all")
  for _ = 1, 40 do Sim.step(w) end
  eq(w.ctr.value[1], 30, "40 halves to 20, then gains 10")
  -- Counter 3 refilled at 25, from its start at 0, and the wave start at
  -- 50 emptied it: its refill counts from there.
  eq(w.ctr.value[3], 0, "emptied at 50")
  eq(w.ctr.last[3], 50, "reached 0 at the wave start")
  -- Emptied by the halving: it counts as reaching 0 for its refill.
  w.ctr.value[1], w.ctr.value[2] = 1, 0
  w.ctr.last[1] = 0
  for _ = 1, 40 do Sim.step(w) end
  eq(w.wave, 3, "the third wave started")
  eq(w.ctr.value[1], 10, "1 halves to 0, then gains 10")
  eq(w.ctr.last[1], 90, "the gain at the wave start is its last")
  eq(w.ctr.value[3], 0, "refilled at 75, emptied again at 90")
  check(Sim.compile(base({ quietBase(1) })).anyWaveBp == 0, "no scaling in content without it")
end)

---------------------------------------------------------------------------
-- Decay

-- A builder every 20 ticks gains 1 on a fading counter (decay 300) and on
-- a plain one with the same decay.
sets.CTR_FADE = (function()
  local c = base({ strike(1, 20) }, { { id = 1, cap = 100, decay = 300, fade = 1 }, { id = 2, cap = 100, decay = 300 } })
  c.tower.triggers = {
    { on = D.ON_CAST, ability = 1, effect = D.EFF_COUNTER, a = 1, b = 1 },
    { on = D.ON_CAST, ability = 1, effect = D.EFF_COUNTER, a = 2, b = 1 },
  }
  return c
end)()

test("counters: a fading counter decays from the gain that lifted it from 0, despite later gains", function()
  local w = run("CTR_FADE")
  park(w, GRUNT, 30, 0)
  local seen = {}
  while w.tick < 341 do
    Sim.step(w)
    seen[w.tick - 1] = { w.ctr.value[1], w.ctr.value[2] }
  end
  eq(seen[299][1], 15, "15 gains by tick 299")
  eq(seen[300][1], 0, "empty 300 ticks after the first gain, its own gain that tick included")
  eq(seen[300][2], 16, "the plain counter keeps every gain")
  eq(seen[320][1], 1, "the next gain lifts it from 0 again")
  eq(w.ctr.last[1], 320, "and starts its decay over")
  eq(seen[340][2], 18, "the plain counter still growing")
end)

-- Buff 1 (200 ticks, from row 2 at tick 0) holds a counter with a decay
-- of 100; row 3's cast spends 2 (ticks 150, 200, 250), and row 4 costs 1
-- (tick 160).
sets.CTR_HOLD = (function()
  local c = base({
    quietBase(1),
    { id = 2, act = D.ACT_BUFF, cd = 100000, school = D.ARCANE, buff = 1 },
    strike(3, 50, { delay = 151 }),
    strike(4, 1000, { delay = 161, ctr = 1, cost = 1 }),
  }, { { id = 1, cap = 100, decay = 100, hold = 1 } })
  c.tower.triggers = { { on = D.ON_CAST, ability = 3, effect = D.EFF_SPEND, a = 1, b = 2 } }
  return c
end)()

test("counters: a hold buff stops decay and spends; decay counts from its last tick", function()
  local w = run("CTR_HOLD")
  park(w, GRUNT, 30, 0)
  w.ctr.value[1] = 5
  local seen = {}
  local fired = {}
  while w.tick < 320 do
    local t = w.tick
    local f = step(w)
    for _, id in ipairs(f) do fired[id] = fired[id] or t end
    seen[t] = w.ctr.value[1]
  end
  eq(fired[2], 0, "the hold starts at tick 0")
  eq(fired[3], 150, "a spend during the hold")
  eq(fired[4], 160, "a cost row during the hold fires")
  eq(seen[160], 5, "neither lowered the counter")
  eq(seen[199], 5, "no decay through the hold's last tick")
  eq(seen[200], 3, "a spend once the hold is over takes 2")
  eq(seen[250], 1, "and the next")
  -- Spends are no gains: the decay still counts from tick 199.
  eq(seen[298], 1, "99 ticks after the hold")
  eq(seen[299], 0, "decays 100 ticks after the hold's last tick")
end)

-- Buffs 1 and 4 end on an empty field. Buff 1's end ability, idle, still
-- starts buff 2, and its cast empties counter 1; buff 4's, not idle,
-- waits like any buff row, so buff 3 stays down and counter 2 full.
sets.CTR_IDLE = (function()
  local c = base({
    quietBase(1),
    { id = 2, act = D.ACT_BUFF, passive = 1, idle = 1, cd = 1, school = D.ARCANE, buff = 2 },
    { id = 3, act = D.ACT_BUFF, passive = 1, cd = 1, school = D.ARCANE, buff = 3 },
  }, { { id = 1, cap = 100 }, { id = 2, cap = 100 } })
  c.buffs = { { id = 1, duration = 20, endAbility = 2 }, { id = 2, duration = 100 }, { id = 3, duration = 100 },
    { id = 4, duration = 20, endAbility = 3 } }
  c.tower.triggers = { { on = D.ON_CAST, ability = 2, effect = D.EFF_SPEND, a = 1, b = 0 },
    { on = D.ON_CAST, ability = 3, effect = D.EFF_SPEND, a = 2, b = 0 } }
  return c
end)()

test("counters: an idle buff ability fires with no enemy alive, so an end ability's cast triggers run", function()
  local w = run("CTR_IDLE")
  local spec = w.spec
  Buff.apply(w, spec.buffIndex[1])
  Buff.apply(w, spec.buffIndex[4])
  w.ctr.value[1], w.ctr.value[2] = 5, 5
  local fired = {}
  for _ = 1, 25 do
    local t = w.tick
    for _, id in ipairs(step(w)) do fired[id] = fired[id] or t end
  end
  eq(w.enemyCount, 0, "no enemy alive")
  check(not Buff.active(w, spec.buffIndex[1]) and not Buff.active(w, spec.buffIndex[4]), "both buffs ended")
  eq(fired[2], 20, "the idle end ability fires as its buff ends")
  check(Buff.up(w, spec.buffIndex[2]), "and starts its buff")
  eq(w.ctr.value[1], 0, "its cast trigger empties counter 1")
  eq(fired[3], nil, "the other end ability waits")
  check(not Buff.active(w, spec.buffIndex[3]), "its buff stays down")
  eq(w.ctr.value[2], 5, "counter 2 keeps what it holds")
end)

-- A strike every tick under buff 1 (20 ticks): counter 1 hears it while
-- the buff is active, counter 2 (buffUp) while it is up.
sets.CTR_BUFF_UP = (function()
  local c = base({ strike(1, 1) }, { { id = 1, cap = 100 }, { id = 2, cap = 100 } })
  c.buffs = { { id = 1, duration = 20 } }
  c.tower.triggers = { { on = D.ON_CAST, ability = 1, buff = 1, effect = D.EFF_COUNTER, a = 1, b = 1 },
    { on = D.ON_CAST, ability = 1, buff = 1, buffUp = 1, effect = D.EFF_COUNTER, a = 2, b = 1 } }
  return c
end)()

test("counters: a buffUp trigger hears its buff as an ability gate does, not on its end tick", function()
  local w = run("CTR_BUFF_UP")
  park(w, GRUNT, 30, 0)
  Buff.apply(w, w.spec.buffIndex[1])
  local casts = 0
  for _ = 1, 25 do
    if has(step(w), 1) then casts = casts + 1 end
  end
  eq(casts, 25, "a strike every tick")
  eq(w.ctr.value[1], 21, "the buff filter: 20 ticks up and the end tick")
  eq(w.ctr.value[2], 20, "buffUp: the 20 ticks up")
end)

---------------------------------------------------------------------------
-- Spend and ready

-- Row 1 (every 20) gains 1 on counter 1 (cap 3) with Ready on row 2, which
-- comes before it in row order; row 3's cast spends 2 of counter 2, row 4's
-- spends all of it.
sets.CTR_READY = (function()
  local c = base({
    strike(2, 1000, { range = 60 }),
    strike(1, 20, { range = 95 }),
    strike(3, 1000, { delay = 6 }),
    strike(4, 1000, { delay = 8 }),
  }, { { id = 1, cap = 3 }, { id = 2, cap = 100 } })
  c.tower.triggers = {
    { on = D.ON_CAST, ability = 1, effect = D.EFF_READY, a = 1, b = 1, c = 2 },
    { on = D.ON_CAST, ability = 3, effect = D.EFF_SPEND, a = 2, b = 2 },
    { on = D.ON_CAST, ability = 4, effect = D.EFF_SPEND, a = 2, b = 0 },
  }
  return c
end)()

test("counters: Ready makes an ability ready without firing it, and stays full while it is ready", function()
  local w = run("CTR_READY")
  park(w, GRUNT, 30, 0)
  w.ctr.value[2] = 10
  local at = {}
  while w.tick < 62 do
    local t = w.tick
    for _, id in ipairs(step(w)) do
      at[id] = at[id] or {}
      at[id][#at[id] + 1] = t
    end
    if t == 5 then eq(w.ctr.value[2], 8, "spend 2") end
    if t == 7 then eq(w.ctr.value[2], 0, "spend all") end
  end
  eq(table.concat(at[1], ","), "0,20,40,60", "the builder")
  -- The third gain, at tick 40, readies row 2, which ticked already: it
  -- fires on the next tick, from the row loop.
  eq(table.concat(at[2], ","), "0,41", "ready at 40, fired at 41")
  eq(w.ctr.value[1], 1, "emptied at 40, one gain since")
  -- Already ready: the counter stays full.
  local r = rowOf(w, 2)
  w.abl.acc[r] = 0
  w.ent.x[w.ent.order[2]] = 90 * 256
  w.grid.stale = true
  w.ctr.value[1] = 2
  for _ = 1, 20 do Sim.step(w) end
  eq(w.ctr.value[1], 3, "full, with row 2 ready and waiting for a target")
  eq(w.abl.acc[r], 0, "still ready")
end)

---------------------------------------------------------------------------
-- Counter-scaled modifiers and chains

-- +15% damage and +10% crit per arcane charge (cap 4) on local abilities,
-- from the tower and from buff 1.
sets.CTR_MODS = (function()
  local c = base({ quietBase(1), strike(2, 10, { power = 10000, tags = D.TAG_SPELL + LOCAL }) },
    { { id = 1, cap = 4 } })
  c.tower.mods[2] = { stat = D.M_DAMAGE, tag = LOCAL, value = 1500, ctr = 1 }
  c.buffs[1].mods = { { stat = D.M_CRIT, tag = LOCAL, value = 1000, ctr = 1 } }
  return c
end)()

test("counters: a counter-scaled modifier counts once per point, read as the ability fires", function()
  local w = run("CTR_MODS")
  park(w, GRUNT, 30, 0)
  local tags = D.TAG_SPELL + LOCAL
  for v = 0, 4 do
    w.ctr.value[1] = v
    eq(Sim.Mods.sum(w, D.M_DAMAGE, tags, D.NATURE), 1500 * v, v .. " charges")
  end
  eq(Sim.Mods.sum(w, D.M_DAMAGE, D.TAG_SPELL, D.NATURE), 0, "not on other tags")
  w.ctr.value[1] = 2
  local _, hits = step(w)
  eq(hits[1], 130, "+30% at two charges")
  Buff.apply(w, 1)
  eq(Sim.Mods.sum(w, D.M_CRIT, tags, D.NATURE), -500 + 2000, "the buff's crit, per charge")
  w.ctr.value[1] = 0
  eq(Sim.Mods.sum(w, D.M_CRIT, tags, D.NATURE), -500, "none at 0, with no rebuild")
end)

-- Barrage: one hit, two more per charge (cap 10), along a line of enemies
-- 10 apart.
sets.CTR_CHAIN = base({
  quietBase(1),
  { id = 2, act = D.ACT_CHAIN, cd = 10, range = 60, school = D.ARCANE, power = 100, sel = NEAR,
    jumpRange = 15, jumpCtr = 1, jumpsPer = 2 },
}, { { id = 1, cap = 10 } })

test("counters: a chain bounces jumpsPer more times per point, up to 16 hits", function()
  local w = run("CTR_CHAIN")
  for i = 1, 20 do park(w, GRUNT, 10 * i, 0) end
  for _, case in ipairs({ { 0, 1 }, { 1, 3 }, { 3, 7 }, { 7, 15 }, { 10, 16 } }) do
    w.ctr.value[1] = case[1]
    w.abl.acc[rowOf(w, 2)] = 0
    local _, hits = step(w)
    eq(#hits, case[2], case[1] .. " charges")
  end
  for j = 1, 16 do eq(w.cache.chain[j], 0, "the chain list is cleared") end
end)

---------------------------------------------------------------------------
-- Compile checks

test("counters: compile checks", function()
  local function counters(list, more)
    local c = base({ quietBase(1) }, list)
    if more then more(c) end
    return c
  end
  rejects(counters({ { id = 1, cap = 1001 } }), "content field cap out of range")
  check(pcall(Sim.compile, counters({ { id = 1, cap = D.MAX_HP, store = 1 } })), "a store holds up to MAX_HP")
  rejects(counters({ { id = 1, cap = D.MAX_HP + 1, store = 1 } }), "content field cap out of range")
  rejects(counters({ { id = 1, cap = 5, fade = 1 } }), "a fading counter needs a decay")
  rejects(counters({ { id = 1, cap = 5, hold = 9 } }), "content names an unknown buff")
  rejects(counters({ { id = 1, cap = 5, waveBp = 10001 } }), "content field waveBp out of range")
  rejects(base({ quietBase(1), strike(2, 20, { idle = 1 }) }), "only a buff fires with no enemy alive")
  local function mod(m)
    return counters({ { id = 1, cap = 4 } }, function(c) c.tower.mods[2] = m end)
  end
  rejects(mod({ stat = D.M_HASTE, value = 100, ctr = 1 }), "only a damage, crit or elite modifier scales with a counter")
  rejects(mod({ stat = D.M_COST, value = 1, ctr = 1 }), "only a damage, crit or elite modifier scales with a counter")
  rejects(mod({ stat = D.M_DAMAGE, value = 25001, ctr = 1 }), "a counter-scaled modifier too large")
  rejects(mod({ stat = D.M_DAMAGE, value = -25001, ctr = 1 }), "a counter-scaled modifier too large")
  check(pcall(Sim.compile, mod({ stat = D.M_VS_ELITE, value = -25000, ctr = 1 })), "4 x 25000 fits")
  rejects(mod({ stat = D.M_DAMAGE, value = 100, ctr = 2 }), "content names an unknown counter")
  local function trig(t)
    return counters({ { id = 1, cap = 4 } }, function(c) c.tower.triggers = { t } end)
  end
  rejects(trig({ on = D.ON_WAVE, effect = D.EFF_POOL, a = 0, b = 1 }), "a pool effect needs a pool status")
  rejects(trig({ on = D.ON_WAVE, effect = D.EFFECTS + 1, a = 1 }), "content field effect out of range")
  rejects(trig({ on = D.ON_WAVE, effect = D.EFF_SPEND, a = 0 }), "a spend needs a counter")
  rejects(trig({ on = D.ON_WAVE, buffUp = 1, effect = D.EFF_SPEND, a = 1 }), "a trigger read while a buff is up needs a buff")
  rejects(trig({ on = D.ON_BREAK, buff = 1, buffUp = 1, effect = D.EFF_SPEND, a = 1 }),
    "a break trigger hears its shield's break")
  rejects(trig({ on = D.ON_WAVE, buff = 1, buffUp = 2, effect = D.EFF_SPEND, a = 1 }), "content field buffUp out of range")
  check(pcall(Sim.compile, trig({ on = D.ON_WAVE, effect = D.EFF_SPEND, a = 1 })), "spend all on a wave start")
  rejects(trig({ on = D.ON_WAVE, effect = D.EFF_READY, a = 1, b = 0, c = 1 }),
    "a ready effect needs a counter, a gain and an ability")
  rejects(trig({ on = D.ON_WAVE, effect = D.EFF_READY, a = 1, b = 1 }),
    "a ready effect needs a counter, a gain and an ability")
  check(pcall(Sim.compile, trig({ on = D.ON_WAVE, effect = D.EFF_READY, a = 1, b = 1, c = 1 })), "a ready effect")
  -- A passive row's accumulator is never read: readying it would only
  -- empty the counter.
  local passive = trig({ on = D.ON_WAVE, effect = D.EFF_READY, a = 1, b = 1, c = 2 })
  passive.abilities[2] = strike(2, 1, { passive = 1 })
  passive.tower.abilities[2] = 2
  rejects(passive, "a ready effect needs a timed ability")
  local function chain(more)
    local a = { id = 2, act = D.ACT_CHAIN, cd = 10, range = 60, school = D.ARCANE, sel = NEAR, jumpRange = 15 }
    for k, v in pairs(more) do a[k] = v end
    return base({ quietBase(1), a }, { { id = 1, cap = 4 } })
  end
  check(pcall(Sim.compile, chain({ jumpCtr = 1 })), "a counter's jumps")
  rejects(chain({ jumpCtr = 1, jumpRange = 0 }), "counter jumps need a chain with a jump range")
  rejects(chain({ jumpsPer = 2 }), "jumps per point need a counter")
  rejects(chain({ idle = 1 }), "only a buff fires with no enemy alive")
  rejects(base({ quietBase(1), { id = 2, act = D.ACT_BUFF, passive = 1, idle = 2, cd = 1, school = D.ARCANE, buff = 1 } }),
    "content field idle out of range")
  rejects(chain({ jumpCtr = 1, jumpsPer = 17 }), "content field jumpsPer out of range")
  rejects(base({ strike(1, 10, { jumpCtr = 1 }) }, { { id = 1, cap = 4 } }), "counter jumps need a chain with a jump range")
end)
