-- The Mage's tests: options for the generic class tests, and its own
-- tests. See docs/classes.md and docs/classes/mage.md.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local World, Mods, Draft, Buff = Sim.World, Sim.Mods, Sim.Draft, Sim.Buff
local eq, check, own = T.eq, T.check, T.own

local SUB = World.SUB
-- Ability, status, buff and counter ids of Content/Mage.lua.
local SHOOT, COUNTERSPELL, RING_PULSE = 7001, 7002, 7004
local STORM_PULSE, BLIZZ_FREEZE, CS_STUN = 7008, 7009, 7010
local MISSILES, ARCANE_BLAST, EXPLOSION, WRATH, ARCANE_BARRAGE, MS_BURST = 7020, 7021, 7022, 7023, 7024, 7027
local FIREBALL, PYROBLAST, FIRE_BLAST, BLAST_WAVE, IMPACT_STUN, FROSTFIRE = 7040, 7041, 7042, 7043, 7044, 7045
local SCORCH, FS_BURST, FS_BURN, LB_BLAST = 7046, 7048, 7049, 7051
local FROSTBOLT, FROST_BLAST, ICE_LANCE, FROST_NOVA, CONE = 7060, 7061, 7062, 7063, 7064
local FROSTBITE, ARMOR_CHILL, ORB_PULSE, COLD_SNAP = 7065, 7066, 7068, 7069
local BLIZZ_PULSE, IB_NOVA = 7071, 7073
local FIREBALL_DOT, PYRO_DOT = 7401, 7402
local IGNITE, FIRE_VULN, LB_DOT, LB_SPREAD, WINTERS_CHILL = 7404, 7405, 7406, 7407, 7408
local SNAP_BUFF, FOF_BUFF, MS_BUFF, FW_BUFF, IB_BUFF = 7454, 7456, 7457, 7458, 7459
local CHARGES = 7501
local K_RING, K_FLAMESTRIKE = 7802, 7809
-- Pyroblast's tags.
local PYRO_TAGS = D.TAG_SPELL + 262144 + 32768
-- Roster spec indices, in the shared roster's order.
local SWARMER, BRUISER, CASTER, ELITE, BOSS = 1, 3, 5, 7, 10
-- The control event's slow, stun and attack slow kinds.
local CTL_SLOW, CTL_STUN, CTL_ATK = 1, 3, 4

-- The Mage with a tower that does not fall, no crits, no point cap and
-- one far-off spawn: the board holds only the enemies a test parks.
local function quiet(critBp)
  local c = T.deepCopy(ns.Content.sets.MAGE)
  c.tower.hp = 2000000
  c.rules.rareDraft, c.rules.pointsPerLevel = nil, nil
  local mods = c.tower.mods
  mods[#mods + 1] = { stat = D.M_CRIT, value = -500 + (critBp or 0) }
  c.waves = { { at = 0, groups = { { enemy = ns.Content.shared.kinds.SWARMER, count = 1, every = 1,
    delay = 100000 } } } }
  return c
end
ns.Content.sets.MAGE_QUIET = quiet()
-- Every hit crits.
ns.Content.sets.MAGE_CRIT = quiet(10000)

-- The quiet Mage with an 800-health tower, for the shields.
local function cloth()
  local c = quiet()
  c.tower.hp = 800
  return c
end
ns.Content.sets.MAGE_CLOTH = cloth()

local function run(nodes, ult, class)
  return Sim.newRun({ seed = 7, keystone = 1, class = class or "MAGE_QUIET", nodes = nodes, ult = ult })
end

-- Spawns roster enemy e and parks it at (x, y) arena units, standing still,
-- with a million health.
local function park(w, e, x, y)
  local s = World.spawnEnemy(w, e, 0)
  local ent = w.ent
  ent.x[s], ent.y[s] = x * SUB, y * SUB
  ent.dist[s], ent.speed[s] = 0, 0
  ent.hp[s], ent.maxHp[s] = 1000000, 1000000
  return s
end

-- Steps w until tick limit, calling fn(kind, a, b, x, y, v, tick) for each
-- event.
local function playTo(w, limit, fn)
  while w.status == "running" and w.tick < limit do
    local t = w.tick
    if w.draft.open == 1 then Sim.queueInput(w, "pick", 0) end
    Sim.step(w)
    Sim.drainEvents(w, function(kind, a, b, x, y, v) if fn then fn(kind, a, b, x, y, v, t) end end)
  end
end

-- The ticks at which ability id fired, through its shot or area events.
local function firings(w, limit, id)
  local out = {}
  playTo(w, limit, function(kind, a, b, x, y, v, t)
    if ((kind == "shot" or kind == "interrupt") and v == id) or (kind == "area" and b == id) then
      out[#out + 1] = t
    end
  end)
  return table.concat(out, " ")
end

-- Steps w until tick limit; the hits on enemy slot s that follow a shot or
-- an area of ability id, as "tick:amount" (or amounts alone).
local function hitsBy(w, limit, s, id, plain)
  local tid = w.ent.id[s]
  local cur, out = nil, {}
  playTo(w, limit, function(kind, a, b, x, y, v, t)
    if kind == "shot" or kind == "interrupt" then cur = v
    elseif kind == "area" then cur = b
    elseif kind == "hit" and b == tid and cur == id then
      local amount = (v - v % 2) / 2
      out[#out + 1] = plain and amount or (t .. ":" .. amount)
    end
  end)
  return table.concat(out, " ")
end

-- Steps w until tick limit; for each control event of kind on enemy slot
-- s, its length: the end tick less the tick it came in.
local function controls(w, limit, s, ctl)
  local id, out = w.ent.id[s], {}
  playTo(w, limit, function(kind, a, b, x, y, v, t)
    if kind == "control" and a == id and b == ctl then out[#out + 1] = v - t end
  end)
  return out
end

-- Stacks of status id on slot s (0: none).
local function stacksOf(w, s, id)
  local p = w.spec.statusIndex[id]
  local base = (s - 1) * World.STATUS_SLOTS
  for k = 1, World.STATUS_SLOTS do
    if w.st.spec[base + k] == p then return w.st.stacks[base + k] end
  end
  return 0
end

local function card(w, id) return w.spec.cardIndex[id] end

-- The ticks at which the ultimate's buff starts and ends, cast at tick 0.
local function buffSpan(nodes, ult)
  local w = run(nodes, ult)
  own(w, 5143)
  park(w, SWARMER, 0, 40)
  Sim.queueInput(w, "ult")
  local from, to
  playTo(w, 600, function(kind, a, b, x, y, v, t)
    if kind == "buff" and b == 1 and not from then from = t end
    if kind == "buff" and b == 0 and not to then to = t end
  end)
  return from .. "-" .. to
end

-- Over ticks (4000 by default) against one parked enemy with the cards
-- ids: the shots of ability lead and of ability extra.
local function shotCounts(class, ids, lead, extra, ticks)
  local w = Sim.newRun({ seed = 7, keystone = 1, class = class })
  own(w, 5143)
  for _, id in ipairs(ids) do own(w, id) end
  park(w, SWARMER, 0, 40)
  local n, m = 0, 0
  playTo(w, ticks or 4000, function(kind, a, b, x, y, v)
    if kind == "shot" and v == lead then n = n + 1 end
    if kind == "shot" and v == extra then m = m + 1 end
  end)
  return n, m
end

-- The Mage with Arcane Missiles as a single missile that never cools
-- down on its own: each cast after the first is a reset.
local function barrage()
  local c = quiet()
  for _, a in ipairs(c.abilities) do
    if a.id == MISSILES then a.cd = 100000 end
  end
  for _, k in ipairs(c.cards) do
    if k.id == 5143 then k.triggers = nil end
  end
  return c
end
ns.Content.sets.MAGE_BARRAGE = barrage()

-- The Mage with Fire Blast every tick: more hits than Heating Up's three
-- cuts per Pyroblast.
local function heat()
  local c = quiet()
  for _, a in ipairs(c.abilities) do
    if a.id == FIRE_BLAST then a.cd = 1 end
  end
  return c
end
ns.Content.sets.MAGE_HEAT = heat()

-- The Mage whose Arcane Charges never fade, hold up to 1000 and add no
-- damage.
local function hoard()
  local c = quiet()
  local mods = {}
  for _, m in ipairs(c.tower.mods) do
    if m.ctr ~= CHARGES then mods[#mods + 1] = m end
  end
  c.tower.mods = mods
  for _, k in ipairs(c.counters) do
    if k.id == CHARGES then k.cap, k.decay, k.fade, k.hold = 1000, nil, nil, nil end
  end
  return c
end
ns.Content.sets.MAGE_HOARD = hoard()

-- The Mage whose Clearcasting readies every spell it hears.
local function clearcasting()
  local c = quiet()
  for _, k in ipairs(c.cards) do
    if k.id == 11213 then k.triggers[1].chance = 10000 end
  end
  return c
end
ns.Content.sets.MAGE_CC = clearcasting()

local tests = {
  { "Arcane Missiles: the cast, then four more missiles a second apart; again every 5 s", function()
    local w = run()
    own(w, 5143)
    local s = park(w, SWARMER, 0, 40)
    eq(firings(w, 130, MISSILES), "0 20 40 60 80 100 120", "a cast and four later missiles")
    -- 95% of 30 is 28.
    eq(hitsBy(w, 200, s, MISSILES), "140:28 160:28 180:28", "28 each")
  end },

  { "Arcane Charges: one per Arcane Blast hit up to 4, +15% Arcane each, gone 300 ticks after the first",
    function()
      local w = run()
      own(w, 400574)
      local s = park(w, SWARMER, 0, 40)
      local ctr = w.spec.counterIndex[CHARGES]
      local seen = {}
      playTo(w, 200, function(kind, a, b, x, y, v, t)
        if kind == "shot" and v == ARCANE_BLAST then seen[#seen + 1] = t .. ":" .. w.ctr.value[ctr] end
      end)
      eq(table.concat(seen, " "), "0:1 40:2 80:3 120:4 160:4", "one charge per hit, at most 4")
      -- 125% of 30 is 37; +60% at four charges.
      eq(hitsBy(w, 400, s, ARCANE_BLAST, true), "59 59 59 37 42", "full, then faded at 300 and built again")
      eq(Mods.sum(w, D.M_DAMAGE, D.TAG_SPELL, D.ARCANE), 3000, "+30% at two charges")
      eq(Mods.sum(w, D.M_DAMAGE, D.TAG_SPELL, D.FIRE), 0, "Arcane only")
    end },

  { "Arcane Power fills the charges and holds them while it lasts", function()
    local w = run(1, 1)
    own(w, 5143)
    park(w, SWARMER, 0, 40)
    local ctr = w.spec.counterIndex[CHARGES]
    Sim.queueInput(w, "ult")
    playTo(w, 1)
    eq(w.ctr.value[ctr], 4, "Arcane Power fills the charges")
    playTo(w, 598)
    eq(w.ctr.value[ctr], 4, "held through the buff, then 300 ticks from its last tick")
    playTo(w, 602)
    eq(w.ctr.value[ctr], 0, "then gone")
  end },

  { "Arcane Barrage: one more target per charge, spending them all", function()
    local w = run()
    own(w, 400610)
    local ids = {}
    for i = 1, 6 do ids[w.ent.id[park(w, SWARMER, 0, 30 + 4 * i)]] = true end
    local ctr = w.spec.counterIndex[CHARGES]
    Buff.gain(w, ctr, 3)
    Mods.rebuild(w)
    local cur, hits = nil, {}
    playTo(w, 140, function(kind, a, b, x, y, v, t)
      if kind == "shot" then cur = v end
      if kind == "hit" and ids[b] and cur == ARCANE_BARRAGE then hits[#hits + 1] = t .. ":" .. (v - v % 2) / 2 end
    end)
    -- 165% of 30 is 49; +45% at three charges.
    eq(table.concat(hits, " "), "0:71 0:71 0:71 0:71 120:49", "four targets at three charges, then one")
    eq(w.ctr.value[ctr], 0, "the charges spent")
  end },

  { "Clearcasting readies about 10% of spells again at once", function()
    local n = shotCounts("MAGE_QUIET", { 133 }, FIREBALL, MISSILES)
    eq(n, 100, "100 Fireballs without it")
    n = shotCounts("MAGE_QUIET", { 133, 11213 }, FIREBALL, MISSILES)
    check(n > 101 and n < 125, "about 111 with it: " .. n)
  end },

  { "Presence of Mind: every 15 s, the spell with the longest cooldown is ready", function()
    local function pyros(nodes)
      local w = run(nodes, 1)
      own(w, 11366)
      if nodes > 3 then own(w, 12043) end
      park(w, SWARMER, 0, 40)
      return firings(w, 700, PYROBLAST)
    end
    eq(pyros(3), "0 160 320 480 640", "Pyroblast at its own pace")
    eq(pyros(7), "0 1 161 301 461 601", "ready again at each Presence of Mind")
  end },

  { "Wand Expertise: +25% Shoot, and 5% of Shoot hits ready the spell with the most time left", function()
    local w = run()
    own(w, 6057)
    eq(Mods.sum(w, D.M_DAMAGE, D.TAG_SWING, D.PHYSICAL), 2500, "+25% Shoot")
    local n = shotCounts("MAGE_QUIET", { 11366 }, PYROBLAST, SHOOT)
    eq(n, 25, "25 Pyroblasts without it")
    local m
    n, m = shotCounts("MAGE_QUIET", { 11366, 6057 }, PYROBLAST, SHOOT)
    check(n > 32 and n < 50, "about 20 resets over " .. m .. " Shoots: " .. n)
  end },

  { "Mana Shield: a 120 shield; its break bursts within 24 for 250% plus what it absorbed", function()
    local w = run(nil, nil, "MAGE_CLOTH")
    own(w, 1463)
    local s = park(w, SWARMER, 10, 0)
    park(w, BRUISER, 0, 12)
    playTo(w, 1)
    eq(w.buf.absorb[1] + w.buf.absorb[2], 120, "15% of 800")
    eq(hitsBy(w, 600, s, MS_BURST, true), "195", "75 and the 120 it took")
    check(not Buff.active(w, w.spec.buffIndex[MS_BUFF]), "broken")
    playTo(w, 601)
    check(Buff.active(w, w.spec.buffIndex[MS_BUFF]), "cast again after 30 s")
  end },

  { "Fire Ward: a 120 shield; half of each melee hit on it burns the attacker", function()
    local w = run(nil, nil, "MAGE_CLOTH")
    own(w, 543)
    local s = park(w, BRUISER, 0, 12)
    local id = w.ent.id[s]
    local absorbed, reflected, last = 0, 0, nil
    playTo(w, 500, function(kind, a, b, x, y, v)
      if kind == "absorb" and a == id then absorbed = absorbed + v end
      if kind == "hit" and b == id and last == "absorb" then reflected = reflected + (v - v % 2) / 2 end
      last = kind
    end)
    eq(absorbed, 120, "the shield took 120")
    -- 60 back, less the bruiser's 60 Armor.
    eq(reflected, 42, "half back")
    check(not Buff.active(w, w.spec.buffIndex[FW_BUFF]), "broken")
  end },

  { "Ice Barrier: a 120 shield and +3% Frost while it holds; its break freezes within 30", function()
    local w = run(nil, nil, "MAGE_CLOTH")
    own(w, 11426)
    local b = park(w, BRUISER, 0, 12)
    local far = park(w, SWARMER, 0, -35)
    playTo(w, 1)
    eq(Mods.sum(w, D.M_DAMAGE, D.TAG_SPELL, D.FROST), 300, "+3% Frost")
    local novas, stunned = {}, {}
    playTo(w, 600, function(kind, a, b2, x, y, v, t)
      if kind == "area" and b2 == IB_NOVA then novas[#novas + 1] = t end
      if kind == "control" and b2 == CTL_STUN then stunned[a] = true end
    end)
    eq(#novas, 1, "one nova when it broke")
    check(stunned[w.ent.id[b]], "the bruiser frozen")
    check(not stunned[w.ent.id[far]], "the swarmer at 35 spared")
    eq(Mods.sum(w, D.M_DAMAGE, D.TAG_SPELL, D.FROST), 0, "the +3% left with it")
  end },

  { "Scorch: +3% Fire taken per stack, up to 5", function()
    local w = run()
    own(w, 2948)
    local s = park(w, SWARMER, 0, 40)
    eq(hitsBy(w, 200, s, SCORCH, true), "30 30 31 32 33 34 34", "100% of 30, then +3% per stack")
    eq(stacksOf(w, s, FIRE_VULN), 5, "five stacks")
  end },

  { "Flamestrike: dropped on the thickest pack, 210% once, then 42% each second for 8 s", function()
    local w = run()
    own(w, 2120)
    local lone = park(w, SWARMER, -20, 0)
    local s = park(w, SWARMER, 30, 30)
    park(w, SWARMER, 32, 30)
    park(w, SWARMER, 30, 32)
    local id, loneId = w.ent.id[s], w.ent.id[lone]
    local cur, hits, stray = nil, {}, 0
    playTo(w, 200, function(kind, a, b, x, y, v, t)
      if kind == "shot" then cur = v elseif kind == "area" then cur = b end
      if kind == "hit" and (cur == FS_BURST or cur == FS_BURN) then
        if b == id then hits[#hits + 1] = t .. ":" .. (v - v % 2) / 2 end
        if b == loneId then stray = stray + 1 end
      end
    end)
    eq(table.concat(hits, " "), "1:63 20:12 40:12 60:12 80:12 100:12 120:12 140:12 160:12",
      "210% of 30 a tick after the drop, then eight burns of 42%")
    eq(stray, 0, "not on the lone enemy")
  end },

  { "Living Bomb: a 4 s burn, then 250% within 12 of its target; at once if the target dies", function()
    local w = run(2 ^ 5 + 2 ^ 6, 6)
    own(w, 400613)
    local s = park(w, SWARMER, 0, 40)
    local near = park(w, SWARMER, 6, 40)
    park(w, SWARMER, 0, -60)
    eq(stacksOf(w, near, LB_SPREAD), 0, "no burn before the blast")
    eq(hitsBy(w, 81, near, LB_BLAST), "80:75", "250% of 30 on its neighbour, 4 s after the cast")
    eq(stacksOf(w, near, LB_SPREAD), 1, "which burns too")

    local d = run(2 ^ 5 + 2 ^ 6, 6)
    own(d, 400613)
    local t = park(d, SWARMER, 0, 40)
    park(d, SWARMER, 6, 40)
    playTo(d, 1)
    eq(stacksOf(d, t, LB_DOT), 1, "the bomb on the nearest")
    d.ent.hp[t] = 2
    -- Shot dead at 10.
    eq(firings(d, 200, LB_BLAST), "10", "where it fell, at its death, and not again")
  end },

  { "Heating Up: each Fire crit and Fire Blast hit takes 2.5 s off Pyroblast, three times per Pyroblast", function()
    local function pyros(class, other)
      local w = run(nil, nil, class)
      own(w, 11366)
      own(w, other or 2136)
      own(w, 400624)
      park(w, SWARMER, 0, 40)
      return firings(w, 500, PYROBLAST)
    end
    eq(pyros("MAGE_QUIET"), "0 110 220 330 440", "a cut per Fire Blast")
    -- Three cuts of 50 in its first ticks, then 10 more.
    local n = 0
    for _ in pyros("MAGE_HEAT"):gmatch("%d+") do n = n + 1 end
    eq(n, 50, "at most three cuts: one every 10 ticks")
    -- Every Fireball crits, every 40 ticks: two cuts per Pyroblast.
    eq(pyros("MAGE_CRIT", 133), "0 60 121 201 281 361 441", "a cut per Fireball crit")
    eq(pyros("MAGE_QUIET", 133), "0 160 320 480", "none without a crit")
  end },

  { "Ignite: a Fire crit burns 40% of itself again over 4 s", function()
    local w = run(nil, nil, "MAGE_CRIT")
    own(w, 2136)
    own(w, 11119)
    local s = park(w, SWARMER, 0, 40)
    local id = w.ent.id[s]
    local hits = {}
    playTo(w, 100, function(kind, a, b, x, y, v, t)
      if kind == "hit" and b == id then hits[#hits + 1] = t .. ":" .. (v - v % 2) / 2 end
    end)
    -- Shoot crits for 45 every 10 ticks; Fire Blast for 130 (290% of 30,
    -- x1.5), and its Ignite burns 52 in four ticks of 13.
    eq(table.concat(hits, " "), "0:45 0:130 10:45 20:13 20:45 30:45 40:13 40:45 50:45 60:13 60:45 70:45 80:13 80:45 90:45",
      "the burn after the crit")
    eq(stacksOf(w, s, IGNITE), 0, "burnt out")
  end },

  { "Fire Power: +3% Fire damage per burn on the target", function()
    local w = run()
    own(w, 133)
    own(w, 11124)
    local s = park(w, SWARMER, 0, 40)
    -- 185% of 30 is 55; the second Fireball finds the first one's burn.
    eq(hitsBy(w, 100, s, FIREBALL, true), "55 56 56", "+3% with one burn")
  end },

  { "Blizzard: dropped on the thickest pack, 50% and a 40% chill each second for 8 s", function()
    local w = run()
    own(w, 10)
    park(w, SWARMER, -20, 0)
    local s = park(w, SWARMER, 30, 30)
    park(w, SWARMER, 32, 30)
    park(w, SWARMER, 30, 32)
    eq(hitsBy(w, 200, s, BLIZZ_PULSE), "20:15 40:15 60:15 80:15 100:15 120:15 140:15 160:15", "eight pulses of 15")
    eq(w.ent.slowBp[s], 4000, "chilled")
  end },

  { "the Armor slot: Frost Armor adds 20 Armor and chills melee attackers; Mage Armor replaces it", function()
    local w = run()
    own(w, 5143)
    own(w, 168)
    eq(w.ent.armor[w.towerSlot], 40, "20 and 20")
    local s = park(w, BRUISER, 0, 20)
    local chills = 0
    playTo(w, 400, function(kind, a, b, x, y, v)
      if kind == "shot" and v == ARMOR_CHILL then chills = chills + 1 end
    end)
    check(chills > 0, "Frost Armor answers the bruiser's hits")
    eq(w.ent.slowBp[s], 3000, "a 30% slow")
    eq(w.ent.atkSlowBp[s], 2500, "and its attacks 25% slower")
    eq(Mods.rate(w, D.TAG_SPELL, D.ARCANE), 10000, "no haste yet")
    own(w, 6117)
    eq(w.card.picks[card(w, 168)], 0, "Frost Armor is no longer owned")
    eq(w.ent.armor[w.towerSlot], 20, "its Armor gone")
    w.draft.n = 1
    check(Draft.valid(w, card(w, 168), 0), "and the draft can offer it again")
    eq(Mods.rate(w, D.TAG_SPELL, D.ARCANE), 11111, "-10% Arcane spell cooldowns")
    eq(Mods.rate(w, D.TAG_SPELL, D.FIRE), 10000, "Fire spells unchanged")
    chills = 0
    playTo(w, 800, function(kind, a, b, x, y, v)
      if kind == "shot" and v == ARMOR_CHILL then chills = chills + 1 end
    end)
    eq(chills, 0, "the chill left with Frost Armor")
  end },

  { "Ice Lance seeks a frozen enemy and deals three times its damage to it, not to a stunned one", function()
    local w = run()
    own(w, 122)
    own(w, 1312002)
    local p = park(w, SWARMER, 0, 10)
    Sim.Effect.applyControl(w, p, 0, 0, 0, 100, 0)
    local f = park(w, SWARMER, 0, 22)
    eq(hitsBy(w, 61, f, ICE_LANCE), "0:81 20:81 40:81 60:81", "90% of 30 is 27, x3 while frozen")
    eq(hitsBy(w, 101, p, ICE_LANCE), "80:27 100:27", "x1 on the plain stun")
  end },

  { "the freeze: 3 s on an enemy, half on an elite", function()
    local w = run()
    own(w, 122)
    local s = park(w, SWARMER, 0, 20)
    local e = park(w, ELITE, 20, 0)
    eq(firings(w, 1, FROST_NOVA), "0", "Frost Nova at once")
    eq(w.ent.stunUntil[s], 61, "60 ticks")
    eq(w.ent.stunUntil[e], 31, "30 ticks on the elite")
    check(Sim.Int.hasBit(w.ent.ctlBits[s], D.CTL_FROZEN), "frozen")
  end },

  { "Fingers of Frost: about 15% of chills grant two Ice Lances as if the target were frozen", function()
    local w = run()
    own(w, 1312002)
    local s = park(w, SWARMER, 0, 40)
    Buff.apply(w, w.spec.buffIndex[FOF_BUFF])
    eq(hitsBy(w, 41, s, ICE_LANCE, true), "81 81 27", "two at x3, then x1")

    local f = run()
    own(f, 1326053)
    own(f, 400647)
    park(f, SWARMER, 0, 40)
    local procs = 0
    playTo(f, 4000, function(kind, a, b)
      if kind == "buff" and a == FOF_BUFF and b > 0 then procs = procs + 1 end
    end)
    check(procs > 22 and procs < 55, "about 37 of 250 Frost Blasts: " .. procs)
  end },

  { "Frostbite: about 15% of chills freeze for 2 s; a boss is slowed instead", function()
    local n, m = shotCounts("MAGE_QUIET", { 1326053, 11071 }, FROST_BLAST, FROSTBITE)
    eq(n, 250, "250 Frost Blasts")
    check(m > 25 and m < 50, "Frostbite on 10-20% of them: " .. m)

    local w = run()
    own(w, 1326053)
    own(w, 11071)
    local s = park(w, SWARMER, 0, 40)
    local freezes = controls(w, 400, s, CTL_STUN)
    check(#freezes > 0, "Frostbite froze the swarmer")
    for _, f in ipairs(freezes) do eq(f, 41, "40 ticks from the next phase") end

    local b = run()
    own(b, 1326053)
    own(b, 11071)
    local boss = park(b, BOSS, 0, 40)
    local bites, fof = 0, 0
    playTo(b, 1000, function(kind, a, v, x, y, id)
      if kind == "shot" and id == FROSTBITE then bites = bites + 1 end
      if kind == "buff" and a == FOF_BUFF and v > 0 then fof = fof + 1 end
    end)
    check(bites > 0, "Frostbite on the boss")
    eq(fof, 0, "no Fingers of Frost from it")
    eq(b.ent.stunUntil[boss], 0, "never stunned")
  end },

  { "Shatter: +50% crit chance against frozen enemies", function()
    local w = run()
    own(w, 122)
    own(w, 1312002)
    own(w, 11170)
    local s = park(w, SWARMER, 0, 20)
    local id = w.ent.id[s]
    local frozen, crits, cold = 0, 0, 0
    local cur
    playTo(w, 8000, function(kind, a, b, x, y, v)
      if kind == "shot" then cur = v end
      if kind == "hit" and b == id and cur == ICE_LANCE then
        if (v - v % 2) / 2 > 27 then
          frozen = frozen + 1
          crits = crits + v % 2
        else
          cold = cold + v % 2
        end
      end
    end)
    check(crits * 4 > frozen and crits * 4 < frozen * 3, ("about half of %d: %d"):format(frozen, crits))
    eq(cold, 0, "no crits on the others")
  end },

  { "Winter's Chill: a stack per Frostbolt hit, up to 5; Cone of Cold deals +10% per stack and clears them",
    function()
      local w = run()
      own(w, 116)
      own(w, 120)
      own(w, 11180)
      local s = park(w, SWARMER, 0, 40)
      -- 190% of 30 is 57.
      eq(hitsBy(w, 330, s, CONE, true), "62 79 79", "one stack at 0, then four, five at most")
      eq(stacksOf(w, s, WINTERS_CHILL), 0, "cleared")
    end },

  { "Ring of Frost freezes each enemy inside once in its life, then slows it", function()
    local w = run(2 ^ 15 + 1, 1)
    own(w, 5143)
    local ids = {}
    for i = 1, 4 do ids[park(w, SWARMER, 30 + i, 30)] = 0 end
    local idOf = {}
    for s in pairs(ids) do idOf[w.ent.id[s]] = s end
    Sim.queueInput(w, "place", 32 * SUB, 30 * SUB)
    local stuns = {}
    playTo(w, 220, function(kind, a, b)
      if kind == "control" and b == CTL_STUN and idOf[a] then stuns[a] = (stuns[a] or 0) + 1 end
    end)
    for id in pairs(idOf) do eq(stuns[id], 1, "enemy " .. id .. " frozen once") end
    for s in pairs(ids) do check(w.ent.slowUntil[s] > w.ent.stunUntil[s], "slowed past the freeze") end
  end },

  { "Blizzard pulses over the field each second for 8 s, then freezes it; Blizzard+ holds it 6 s", function()
    local function storm(nodes)
      local w = run(nodes, 11)
      own(w, 116)
      local s = park(w, SWARMER, 0, 50)
      Sim.queueInput(w, "ult")
      local id = w.ent.id[s]
      local pulses, freeze, hits = {}, {}, {}
      local on = false
      playTo(w, 200, function(kind, a, b, x, y, v, t)
        if kind == "shot" or kind == "area" then on = kind == "area" and b == STORM_PULSE end
        if kind == "area" and b == STORM_PULSE then pulses[#pulses + 1] = t end
        if kind == "area" and b == BLIZZ_FREEZE then freeze[#freeze + 1] = t end
        if kind == "hit" and b == id and on then hits[#hits + 1] = (v - v % 2) / 2 end
      end)
      return table.concat(pulses, " "), table.concat(hits, " "), table.concat(freeze, " "), w.ent.stunUntil[s]
    end
    local pulses, hits, freeze, untilT = storm(2 ^ 10)
    eq(pulses, "0 20 40 60 80 100 120 140", "8 pulses while the storm lasts")
    -- 85% of Frostbolt's rank-1 power (175% of 30) is 44.
    eq(hits, "44 44 44 44 44 44 44 44", "each pulse at 85% of Frostbolt")
    eq(freeze, "160", "the freeze when it ends")
    eq(untilT, 241, "the field frozen 80 ticks from the next phase")
    pulses, hits, freeze, untilT = storm(2 ^ 10 + 2 ^ 11 + 2 ^ 12 + 2 ^ 13 + 2 ^ 14)
    eq(untilT, 281, "Blizzard+: 120 ticks")
  end },

  { "the ultimates' buffs: 15 s, 12 s and 8 s; nodes 5 and 10 lengthen theirs to 20 s and 16 s", function()
    eq(buffSpan(1, 1), "0-300", "Arcane Power")
    eq(buffSpan(1 + 2 + 4 + 8 + 16, 1), "0-400", "Arcane Power+")
    eq(buffSpan(2 ^ 5, 6), "0-240", "Combustion")
    eq(buffSpan(2 ^ 5 + 2 ^ 6 + 2 ^ 7 + 2 ^ 8 + 2 ^ 9, 6), "0-320", "Combustion+")
    eq(buffSpan(2 ^ 10, 11), "0-160", "Blizzard")
  end },

  { "Combustion: every Fire hit crits while it lasts", function()
    local w = run(2 ^ 5, 6)
    own(w, 133)
    local s = park(w, SWARMER, 0, 40)
    local id = w.ent.id[s]
    Sim.queueInput(w, "ult")
    local during, after = {}, {}
    local shot = false
    playTo(w, 400, function(kind, a, b, x, y, v, t)
      if kind == "shot" then shot = v == FIREBALL end
      if kind == "hit" and b == id and shot then
        local l = t <= 240 and during or after
        l[#l + 1] = v % 2
      end
    end)
    eq(table.concat(during, ""), "1111111", "every Fireball crits for 12 s")
    eq(table.concat(after, ""), "000", "none after, with no crit chance")

    local p = run(2 ^ 5, 6)
    own(p, 133)
    park(p, SWARMER, 0, 40)
    eq(Mods.rate(p, PYRO_TAGS, D.FIRE), 10000, "Pyroblast at its own pace")
    Sim.queueInput(p, "ult")
    playTo(p, 2)
    eq(Mods.rate(p, PYRO_TAGS, D.FIRE), 40000, "Pyroblast cools down 4 times as fast")
    eq(Mods.rate(p, D.TAG_SPELL, D.FIRE), 10000, "other Fire spells unchanged")
  end },

  { "Pyroblast: 1100% and a burn of 25% every second for 6 s, every 8 s", function()
    local w = run()
    own(w, 11366)
    local s = park(w, SWARMER, 0, 40)
    local id = w.ent.id[s]
    -- A hit right after a shot is the shot's; any other is a burn tick.
    local shot, pyro, burns = nil, {}, {}
    playTo(w, 200, function(kind, a, b, x, y, v, t)
      if kind == "shot" then shot = v end
      if kind == "hit" and b == id then
        if shot == PYROBLAST then pyro[#pyro + 1] = t .. ":" .. (v - v % 2) / 2
        elseif not shot then burns[#burns + 1] = t .. ":" .. (v - v % 2) / 2 end
        shot = nil
      end
    end)
    eq(table.concat(pyro, " "), "0:330 160:330", "1100% of 30")
    -- 25% of 30 is 7.
    eq(table.concat(burns, " "), "20:7 40:7 60:7 80:7 100:7 120:7 180:7", "six burn ticks")
  end },

  { "Improved Fire Blast: range 65, every 5 s", function()
    local function fireBlasts(nodes)
      local w = run(nodes, 6)
      own(w, 2136)
      park(w, SWARMER, 0, 62)
      return firings(w, 400, FIRE_BLAST)
    end
    eq(fireBlasts(2 ^ 5), "", "out of reach at 62")
    eq(fireBlasts(2 ^ 5 + 2 ^ 6 + 2 ^ 7 + 2 ^ 8), "0 100 200 300", "reaches 62, every 100 ticks")
  end },

  { "Ring of Frost+: every 45 s, radius 18", function()
    local function ring(nodes)
      local w = run(nodes, 11)
      own(w, 5143)
      local dist = {}
      for _, d in ipairs({ 13, 15, 17, 19 }) do dist[w.ent.id[park(w, SWARMER, 30, 30 + d)]] = d end
      Sim.queueInput(w, "place", 30 * SUB, 30 * SUB)
      local caught = {}
      playTo(w, 300, function(kind, a, b)
        if kind == "control" and b == CTL_STUN and dist[a] then caught[#caught + 1] = dist[a] end
      end)
      table.sort(caught)
      -- Asked to place every tick: the rings that start.
      local p = run(nodes, 11)
      own(p, 5143)
      local rings = {}
      while p.status == "running" and p.tick < 2000 do
        local t = p.tick
        if p.draft.open == 1 then Sim.queueInput(p, "pick", 0) end
        Sim.queueInput(p, "place", 30 * SUB, 30 * SUB)
        Sim.step(p)
        Sim.drainEvents(p, function(kind, a, b) if kind == "spawn" and b == K_RING then rings[#rings + 1] = t end end)
      end
      return table.concat(caught, " "), table.concat(rings, " ")
    end
    local caught, rings = ring(2 ^ 15 + 2 ^ 10)
    eq(caught, "13", "radius 14")
    eq(rings, "0 1200", "every 60 s")
    caught, rings = ring(2 ^ 15 + 2 ^ 10 + 2 ^ 11)
    eq(caught, "13 15 17", "radius 18")
    eq(rings, "0 900 1800", "every 45 s")
  end },

  { "Missile Barrage readies Missiles on about 40% of Arcane Blasts", function()
    local n, m = shotCounts("MAGE_BARRAGE", { 400574, 400588 }, ARCANE_BLAST, MISSILES)
    eq(n, 100, "100 Arcane Blasts")
    check(m - 1 > 28 and m - 1 < 52, "Missiles reset on 28-52% of them: " .. (m - 1))
  end },

  { "Cold Snap makes every Frost spell on cooldown ready", function()
    local w = run(2 ^ 10 + 2 ^ 11 + 2 ^ 12 + 2 ^ 13, 11)
    own(w, 116)
    park(w, SWARMER, 0, 40)
    playTo(w, 20)
    -- Frostbolt fired at 0; Cold Snap, picked at 20, fires at once and
    -- readies it for the next tick.
    own(w, 12472)
    check(T.ownedRow(w, COLD_SNAP, w.towerSlot) > 0, "Cold Snap's own row")
    eq(firings(w, 70, FROSTBOLT), "21 61", "ready again 19 ticks early")
  end },

  { "Improved Counterspell: every 15 s, and the caster it counters is stunned 4 s", function()
    local w = run(1 + 2 + 4 + 8, 1)
    own(w, 5143)
    local s = park(w, CASTER, 0, 45)
    local id = w.ent.id[s]
    local counters, stuns = {}, {}
    playTo(w, 1000, function(kind, a, b, x, y, v, t)
      if kind == "interrupt" and v == COUNTERSPELL then counters[#counters + 1] = t end
      if kind == "shot" and v == CS_STUN and b == id then stuns[#stuns + 1] = t end
    end)
    check(#counters >= 2, "Counterspell counters the caster")
    eq(table.concat(stuns, " "), table.concat(counters, " "), "a stun with every counter")
    for i = 2, #counters do check(counters[i] - counters[i - 1] >= 300, "at most every 300 ticks") end
  end },

  { "Counterspell: a 10 s lockout, every 20 s", function()
    local w = run()
    own(w, 5143)
    park(w, CASTER, 0, 45)
    local counters, stops = {}, {}
    playTo(w, 1000, function(kind, a, b, x, y, v, t)
      if kind == "interrupt" and v == COUNTERSPELL then counters[#counters + 1] = t end
      if kind == "castStop" then stops[t] = v end
    end)
    local out = {}
    for _, t in ipairs(counters) do out[#out + 1] = t .. ":" .. tostring(stops[t]) end
    -- Locked from the next phase for 200 ticks; the next cast comes
    -- after the cooldown.
    eq(table.concat(out, " "), "0:201 411:612 822:1023", "locked 200 ticks after each counter")
  end },

  { "Blast Wave: 290% within 24 and a 50% slow for 6 s, every 10 s", function()
    local w = run()
    own(w, 11113)
    local s = park(w, SWARMER, 0, 23)
    local far = park(w, SWARMER, 0, -25)
    eq(firings(w, 1, BLAST_WAVE), "0", "at once")
    eq(w.ent.slowBp[s], 5000, "a 50% slow")
    eq(w.ent.slowBp[far], 0, "none at 25")
    -- 290% of 30 is 87.
    eq(hitsBy(w, 450, s, BLAST_WAVE), "200:87 400:87", "87 every 200 ticks")
    local b = run()
    own(b, 11113)
    eq(table.concat(controls(b, 1, park(b, SWARMER, 0, 23), CTL_SLOW), " "), "121", "120 ticks from the next phase")
  end },

  { "Frostfire Bolt: 140% Fire and a 40% chill for 9 s, every 2.5 s", function()
    local w = run()
    own(w, 401502)
    local s = park(w, SWARMER, 0, 40)
    eq(table.concat(controls(w, 1, s, CTL_SLOW), " "), "181", "180 ticks")
    eq(w.ent.slowBp[s], 4000, "a 40% chill")
    -- 140% of 30 is 42.
    eq(hitsBy(w, 160, s, FROSTFIRE), "50:42 100:42 150:42", "42 every 50 ticks")
    w = run()
    own(w, 401502)
    own(w, 11124)
    local f = park(w, SWARMER, 0, 40)
    Sim.Effect.applyStatus(w, f, w.spec.statusIndex[FIREBALL_DOT], 1, 1000)
    eq(hitsBy(w, 1, f, FROSTFIRE, true), "43", "Fire: Fire Power reads it")
  end },

  { "Fire Power counts up to four burns: +6% at two, +12% at four and at five", function()
    local function blast(ids)
      local w = run()
      own(w, 2136)
      own(w, 11124)
      local s = park(w, SWARMER, 0, 40)
      for _, id in ipairs(ids) do Sim.Effect.applyStatus(w, s, w.spec.statusIndex[id], 1, 1000) end
      return hitsBy(w, 1, s, FIRE_BLAST, true)
    end
    -- 290% of 30 is 87.
    eq(blast({}), "87", "no burn")
    eq(blast({ FIREBALL_DOT, PYRO_DOT }), "92", "two burns")
    eq(blast({ FIREBALL_DOT, PYRO_DOT, IGNITE, LB_DOT }), "97", "four burns")
    eq(blast({ FIREBALL_DOT, PYRO_DOT, IGNITE, LB_DOT, LB_SPREAD }), "97", "five: four at most")
  end },

  { "Winter's Chill: five stacks give Cone of Cold +50%, and no more", function()
    local w = run()
    own(w, 1326053)
    own(w, 120)
    own(w, 11180)
    local s = park(w, SWARMER, 0, 40)
    -- 190% of 30 is 57; the first Cone finds one stack, the next ones the
    -- five of ten Frost Blasts.
    eq(hitsBy(w, 330, s, CONE, true), "62 85 85", "+10% at one stack, +50% at five")
  end },

  { "Impact: about 10% of Fire spell hits stun for 2 s", function()
    local w = run()
    own(w, 133)
    own(w, 11103)
    local s = park(w, SWARMER, 0, 40)
    local stuns = controls(w, 4000, s, CTL_STUN)
    check(#stuns > 3 and #stuns < 20, "about 10 of 100 Fireballs: " .. #stuns)
    for _, d in ipairs(stuns) do eq(d, 41, "40 ticks from the next phase") end
  end },

  { "Arcane Instability: +2% spell damage and crit chance; Critical Mass: +6% Fire crit chance", function()
    local w = run()
    local dmg, crit = Mods.sum(w, D.M_DAMAGE, D.TAG_SPELL, D.FROST), Mods.sum(w, D.M_CRIT, D.TAG_SPELL, D.FROST)
    local fire = Mods.sum(w, D.M_CRIT, D.TAG_SPELL, D.FIRE)
    own(w, 15058)
    eq(Mods.sum(w, D.M_DAMAGE, D.TAG_SPELL, D.FROST) - dmg, 200, "+2% damage")
    eq(Mods.sum(w, D.M_CRIT, D.TAG_SPELL, D.FROST) - crit, 200, "+2% crit chance")
    own(w, 11115)
    eq(Mods.sum(w, D.M_CRIT, D.TAG_SPELL, D.FIRE) - fire, 800, "+6% Fire crit chance")
    eq(Mods.sum(w, D.M_CRIT, D.TAG_SPELL, D.FROST) - crit, 200, "Frost unchanged")
  end },

  { "Missile Barrage readies Missiles on about 20% of Frostbolt hits", function()
    local n, m = shotCounts("MAGE_BARRAGE", { 116, 400588 }, FROSTBOLT, MISSILES)
    eq(n, 100, "100 Frostbolts")
    check(m - 1 > 9 and m - 1 < 32, "Missiles reset on 10-32% of them: " .. (m - 1))
  end },

  { "Arcane Explosion: 85% within 24 every 3 s; a hit adds a charge about one time in three", function()
    local w = run()
    own(w, 1449)
    local s = park(w, SWARMER, 0, 20)
    -- 85% of 30 is 25.
    eq(firings(w, 121, EXPLOSION), "0 60 120", "every 60 ticks")
    local h = run()
    own(h, 1449)
    eq(hitsBy(h, 1, park(h, SWARMER, 0, 23), EXPLOSION), "0:25", "25 at 23")
    local c = run(nil, nil, "MAGE_HOARD")
    own(c, 1449)
    park(c, SWARMER, 0, 20)
    playTo(c, 12000)
    local gains = c.ctr.value[c.spec.counterIndex[CHARGES]]
    check(gains > 50 and gains < 84, "about 67 of 200 hits: " .. gains)
  end },

  { "Cold Snap: every 30 s", function()
    local w = run(2 ^ 10 + 2 ^ 11 + 2 ^ 12 + 2 ^ 13, 11)
    own(w, 116)
    park(w, SWARMER, 0, 40)
    own(w, 12472)
    local snaps = {}
    playTo(w, 1300, function(kind, a, b, x, y, v, t)
      if kind == "buff" and a == SNAP_BUFF and b > 0 then snaps[#snaps + 1] = t end
    end)
    eq(table.concat(snaps, " "), "0 600 1200", "every 600 ticks")
  end },

  { "Frost Armor's chill and attack slow last 5 s; Ice Barrier's nova freezes for 3 s", function()
    local w = run()
    own(w, 5143)
    own(w, 168)
    local s = park(w, BRUISER, 0, 12)
    local id = w.ent.id[s]
    local slows, atk = {}, {}
    playTo(w, 200, function(kind, a, b, x, y, v, t)
      if kind == "control" and a == id and b == CTL_SLOW then slows[#slows + 1] = v - t end
      if kind == "control" and a == id and b == CTL_ATK then atk[#atk + 1] = v - t end
    end)
    check(#slows > 0, "the bruiser chilled")
    for i = 1, #slows do eq(slows[i], 101, "100 ticks") end
    for i = 1, #atk do eq(atk[i], 101, "100 ticks") end
    eq(#atk, #slows, "and its attacks slowed")

    local c = run(nil, nil, "MAGE_CLOTH")
    own(c, 11426)
    local b = park(c, BRUISER, 0, 12)
    local stuns = controls(c, 600, b, CTL_STUN)
    eq(table.concat(stuns, " "), "61", "one freeze of 60 ticks")
  end },

  { "the Ward slot holds one shield: a new card's shield waits for the old one to end", function()
    -- Owns the cards in turn, a tick apart; the most shields up at once
    -- and the tick each shield first came up.
    local function swap(cards)
      local w = run(nil, nil, "MAGE_CLOTH")
      park(w, SWARMER, 0, 60)
      local bi = w.spec.buffIndex
      local most, first = 0, {}
      for i = 1, 1300 do
        if cards[i] then own(w, cards[i]) end
        Sim.step(w)
        Sim.drainEvents(w, function() end)
        local n = 0
        for _, id in ipairs({ MS_BUFF, FW_BUFF, IB_BUFF }) do
          if Buff.active(w, bi[id]) then
            n = n + 1
            first[id] = first[id] or w.tick - 1
          end
        end
        if n > most then most = n end
      end
      return most, first
    end
    local most, first = swap({ 1463, 543, 11426 })
    eq(most, 1, "never two shields at once")
    eq(first[FW_BUFF], nil, "Fire Ward never came up: Mana Shield held until Ice Barrier took the slot")
    eq(first[IB_BUFF], 600, "Ice Barrier once Mana Shield ran out")
    most, first = swap({ 543, 1463 })
    eq(most, 1, "Mana Shield waits for Fire Ward")
    eq(first[MS_BUFF], 600, "and comes up when it runs out")
    most, first = swap({ 11426, 1463 })
    eq(most, 1, "Mana Shield waits for Ice Barrier")
    eq(first[MS_BUFF], 600, "and comes up when it runs out")
  end },

  { "Clearcasting readies the tower's casts, never a pulse: 8 storm pulses, one Flamestrike burst a drop", function()
    local w = run(2 ^ 10, 11, "MAGE_CC")
    own(w, 11213)
    own(w, 116)
    park(w, SWARMER, 0, 50)
    Sim.queueInput(w, "ult")
    local pulses, bolts = 0, 0
    playTo(w, 200, function(kind, a, b, x, y, v)
      if kind == "area" and b == STORM_PULSE then pulses = pulses + 1 end
      if kind == "shot" and v == FROSTBOLT then bolts = bolts + 1 end
    end)
    eq(pulses, 8, "8 pulses")
    eq(bolts, 200, "a Frostbolt every tick")

    local f = run(nil, nil, "MAGE_CC")
    own(f, 11213)
    own(f, 2120)
    park(f, SWARMER, 30, 30)
    park(f, SWARMER, 32, 30)
    local drops, bursts, most = 0, {}, 0
    playTo(f, 40, function(kind, a, b)
      if kind == "spawn" and b == K_FLAMESTRIKE then drops = drops + 1 end
      if kind == "area" and b == FS_BURST then
        bursts[a] = (bursts[a] or 0) + 1
        if bursts[a] > most then most = bursts[a] end
      end
    end)
    check(drops > 1, "Flamestrike dropped again at once: " .. drops)
    eq(most, 1, "one burst a drop")
  end },

  { "Arcane Wrath: 800% on the toughest enemy every 6 s; Frost Blast: 60% every 0.8 s", function()
    local w = run()
    own(w, 1326079)
    park(w, SWARMER, 0, 30)
    local e = park(w, SWARMER, 0, 50)
    w.ent.maxHp[e] = 2000000
    -- 800% of 30 is 240.
    eq(hitsBy(w, 250, e, WRATH), "0:240 120:240 240:240", "240 every 120 ticks")
    local f = run()
    own(f, 1326053)
    -- 60% of 30 is 18.
    eq(hitsBy(f, 50, park(f, SWARMER, 0, 40), FROST_BLAST), "0:18 16:18 32:18 48:18", "18 every 16 ticks")
  end },

  { "Frozen Orb: chases the nearest enemy, 85% and a 40% chill within 12 each second", function()
    local w = run()
    own(w, 440802)
    local s = park(w, SWARMER, 0, 20)
    -- 85% of 30 is 25.
    eq(hitsBy(w, 130, s, ORB_PULSE, true), "25 25 25 25 25 25", "six pulses of 25")
    eq(w.ent.slowBp[s], 4000, "chilled")
  end },

  { "Living Bomb: a blast that kills its own target explodes once", function()
    local w = run(2 ^ 5 + 2 ^ 6, 6)
    own(w, 400613)
    local s = park(w, SWARMER, 0, 40)
    park(w, SWARMER, 6, 40)
    playTo(w, 70)
    -- Shot at 70 for 30: alive at 80 with less than the blast's 75.
    w.ent.hp[s] = 70
    eq(firings(w, 200, LB_BLAST), "80", "one blast")
    check(not w.ent.alive[s], "the blast killed it")
  end },

  { "the Ward slot's cards and Frost Nova have no Rank cards", function()
    local w = run()
    for _, id in ipairs({ 1463, 543, 11426, 168, 6117, 122 }) do
      eq(w.spec.cards[card(w, id)].maxRank, 1, id .. " stays at rank 1")
    end
  end },
}

return {
  options = {
    -- Every card kills the tough run's boss: from its arrival the
    -- enemies on the board live through the rest of the run.
    step = function(w)
      -- The Ward slot's shields hold 15% of the tough tower's health:
      -- worn down to 1 now and then, so that they break.
      if w.tick % 100 == 0 then
        local absorb = w.buf.absorb
        for r = 1, World.BUF_MAX do
          if absorb[r] > 1 then absorb[r] = 1 end
        end
      end
      if w.tick == 2101 then
        local ent = w.ent
        for i = 1, ent.orderN do
          local s = ent.order[i]
          if ent.alive[s] and ent.team[s] == World.TEAM_ENEMY then ent.hp[s], ent.maxHp[s] = 1000000, 1000000 end
        end
      end
    end,
    -- The Ward slot's cards in turn every 700 ticks, Mana Shield again
    -- when the boss comes to the tower.
    rotate = 700,
    ticks = 3000,
    -- The second ring on the tower, where the melee enemies stand.
    inputs = { [400] = { "ult" }, [500] = { "place", 20 * 256, 30 * 256 }, [1700] = { "place", 0, 0 } },
    -- Frost Armor answers hits on the tower: retaliation. The Ward slot's
    -- shields defend.
    support = { 168, 1463, 543, 11426 },
    families = { "arcane", "fire", "frost" },
  },
  tests = tests,
}
