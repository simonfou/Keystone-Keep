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
local ORB_SUMMON = 7067
local K_RING, K_FLAMESTRIKE = 7802, 7809
-- Pyroblast's tags.
local PYRO_TAGS = D.TAG_SPELL + 262144 + 32768
-- Roster enemies (Content/Roster.lua), by index: the forager, the
-- skeleton (Armor 25), the Horror (Armor 60), the banshee (a bolt from
-- 50), Rattlegore (an elite with no cast) and Aku'mai (the boss, a bolt
-- from 58).
local SWARMER, SKELETON, BRUISER, CASTER, ELITE, BOSS = 1, 6, 8, 9, 13, 17
-- The control event's slow, stun and attack slow kinds.
local CTL_SLOW, CTL_STUN, CTL_ATK = 1, 3, 4

-- The Mage with a tower that does not fall, no crits, no point cap and
-- one far-off spawn: the board holds only the enemies a test parks. Its
-- Armor slot starts empty, Frost Armor a draft card again, so that no
-- chill answers the parked enemies' blows; armored keeps the slot's
-- Frost Armor, as the class's own set starts.
local function quiet(critBp, armored)
  local c = T.deepCopy(ns.Content.sets.MAGE)
  c.tower.hp = 2000000
  c.rules.rareDraft, c.rules.pointsPerLevel = nil, nil
  local mods = c.tower.mods
  mods[#mods + 1] = { stat = D.M_CRIT, value = -500 + (critBp or 0) }
  c.waves = { { at = 0, groups = { { enemy = T.ordinaryEnemy(c), count = 1, every = 1,
    delay = 100000 } } } }
  if not armored then
    c.tower.totems = nil
    for _, k in ipairs(c.cards) do
      if k.id == 168 then k.kit = nil end
    end
  end
  return c
end
ns.Content.sets.MAGE_QUIET = quiet()
-- Every hit crits.
ns.Content.sets.MAGE_CRIT = quiet(10000)
-- The Armor slot as the class starts it.
ns.Content.sets.MAGE_ARMORED = quiet(0, true)

-- The quiet Mage whose banshees start a cast each tick after the last
-- ends: one is casting whenever no lockout holds it.
local function chatter()
  local c = quiet()
  c.enemies[CASTER].castEvery = 1
  return c
end
ns.Content.sets.MAGE_CHATTER = chatter()

-- The quiet Mage with the class's own tower health, for the shields.
local function cloth()
  local c = quiet()
  c.tower.hp = ns.Content.sets.MAGE.tower.hp
  return c
end
ns.Content.sets.MAGE_CLOTH = cloth()

local function run(nodes, ult, class)
  return Sim.newRun({ seed = 7, keystone = 1, class = class or "MAGE_QUIET", nodes = nodes, ult = ult })
end

-- Spawns roster enemy e and parks it at (x, y) arena units, standing still
-- and in contact (it attacks the tower), with a million health.
local function park(w, e, x, y)
  local s = World.spawnEnemy(w, e, 0)
  local ent = w.ent
  ent.x[s], ent.y[s] = x * SUB, y * SUB
  ent.dist[s], ent.speed[s] = 0, 0
  ent.hp[s], ent.maxHp[s] = 1000000, 1000000
  return s
end

-- Parks a Horror (Armor 60) at (x, y) that hits the tower for 10 every
-- 30 ticks: blows enough to break a shield within a test.
local function bruiser(w, x, y)
  local s = park(w, BRUISER, x, y)
  w.ent.damage[s], w.ent.cooldown[s] = 10, 30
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
  playTo(w, 800, function(kind, a, b, x, y, v, t)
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

local BP = D.BP

local function find(list, id)
  for _, e in ipairs(list) do
    if e.id == id then return e end
  end
  error("no entry " .. id)
end

local function n0(v) return ("%.0f"):format(math.floor(v)) end
local function pct(bp) return n0(bp / 100) end
local function sec(t) return t % 20 == 0 and n0(t / 20) or ("%.1f"):format(t / 20) end

-- Whether the draft may offer card id now.
local function valid(w, id)
  local n = w.draft.n
  if n == 0 then w.draft.n = 1 end
  local ok = Draft.valid(w, w.spec.cardIndex[id], 0)
  w.draft.n = n
  return ok
end

local tests = {
  { "Arcane Missiles: the cast, then four more missiles a second apart; again every 5 s", function()
    local w = run()
    own(w, 5143)
    local s = park(w, SWARMER, 0, 40)
    eq(firings(w, 130, MISSILES), "0 20 40 60 80 100 120", "a cast and four later missiles")
    -- 40% of 30 is 12.
    eq(hitsBy(w, 200, s, MISSILES), "140:12 160:12 180:12", "12 each")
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

  { "Mana Shield: a shield of 15% of the tower's health; its break bursts within 24 for 250% plus what it absorbed",
    function()
    local w = run(nil, nil, "MAGE_CLOTH")
    own(w, 1463)
    local s = park(w, SWARMER, 10, 0)
    bruiser(w, 0, 12)
    playTo(w, 1)
    eq(w.buf.absorb[1] + w.buf.absorb[2], 133, "15% of 887")
    eq(hitsBy(w, 600, s, MS_BURST, true), "208", "75 and the 133 it took")
    check(not Buff.active(w, w.spec.buffIndex[MS_BUFF]), "broken")
    playTo(w, 601)
    check(Buff.active(w, w.spec.buffIndex[MS_BUFF]), "cast again after 30 s")
  end },

  { "Fire Ward: a shield of 15% of the tower's health; half of each melee hit on it burns the attacker", function()
    local w = run(nil, nil, "MAGE_CLOTH")
    own(w, 543)
    local s = bruiser(w, 0, 12)
    local id = w.ent.id[s]
    local absorbed, reflected, last = 0, 0, nil
    playTo(w, 600, function(kind, a, b, x, y, v)
      if kind == "absorb" and a == id then absorbed = absorbed + v end
      if kind == "hit" and b == id and last == "absorb" then reflected = reflected + (v - v % 2) / 2 end
      last = kind
    end)
    eq(absorbed, 133, "the shield took 133")
    -- Each of the Horror's raw blows of 10 sends half back, 5, which its
    -- Armor 60 cuts to 3: 16 blows on the shield, 48.
    eq(reflected, 48, "half back")
    check(not Buff.active(w, w.spec.buffIndex[FW_BUFF]), "broken")
  end },

  { "Ice Barrier: the same shield and +3% Frost while it holds; its break freezes within 30", function()
    local w = run(nil, nil, "MAGE_CLOTH")
    own(w, 11426)
    local b = bruiser(w, 0, 12)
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

  { "the Armor slot starts with Frost Armor, which chills melee attackers; Mage Armor replaces it", function()
    local w = run(nil, nil, "MAGE_ARMORED")
    own(w, 5143)
    eq(w.card.picks[card(w, 168)], 1, "Frost Armor holds the slot from the start")
    eq(w.ent.armor[w.towerSlot], 20, "the cloth tower's 20: Frost Armor adds none")
    local s = bruiser(w, 0, 20)
    local sid, tower = w.ent.id[s], w.ent.id[w.towerSlot]
    local chills, blows = 0, 0
    playTo(w, 400, function(kind, a, b, x, y, v)
      if kind == "shot" and v == ARMOR_CHILL then chills = chills + 1 end
      if kind == "hit" and a == sid and b == tower then blows = blows + 1 end
    end)
    check(blows > 5, "the bruiser's blows: " .. blows)
    eq(chills, blows, "Frost Armor answers every one of them")
    eq(w.ent.slowBp[s], 3000, "a 30% slow")
    eq(w.ent.atkSlowBp[s], 2500, "and its attacks 25% slower")
    eq(Mods.rate(w, D.TAG_SPELL, D.ARCANE), 10000, "no haste yet")
    own(w, 6117)
    eq(w.card.picks[card(w, 168)], 0, "Frost Armor is no longer owned")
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

  { "Frost Nova waits for an enemy its freeze can take: no firing at a boss alone or at an enemy already held", function()
    local w = run()
    own(w, 122)
    park(w, BOSS, 0, 20)
    eq(firings(w, 200, FROST_NOVA), "", "a boss alone within 24: no Nova")
    park(w, SWARMER, 0, 22)
    eq(firings(w, 201, FROST_NOVA), "200", "it fires once a plain enemy stands within 24")
    w = run()
    own(w, 122)
    local held = park(w, SWARMER, 0, 10)
    Sim.Effect.applyControl(w, held, 0, 0, 0, 150, 0)
    eq(firings(w, 150, FROST_NOVA), "", "an enemy already held: no Nova")
    eq(firings(w, 400, FROST_NOVA), tostring(150 + D.CC_IMMUNE_TICKS - 1), "one Nova, once the enemy can be held again")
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

  { "Ring of Frost catches at most 10 enemies a pulse; the rest at the next one", function()
    local w = run(2 ^ 15 + 1, 1)
    own(w, 5143)
    local mine = {}
    for i = 1, 12 do mine[w.ent.id[park(w, SWARMER, 26 + i, 30)]] = true end
    Sim.queueInput(w, "place", 32 * SUB, 30 * SUB)
    local at, order = {}, {}
    playTo(w, 40, function(kind, a, b, x, y, v, t)
      if kind == "control" and b == CTL_STUN and mine[a] then
        if not at[t] then order[#order + 1] = t end
        at[t] = (at[t] or 0) + 1
      end
    end)
    local out = {}
    for _, t in ipairs(order) do out[#out + 1] = at[t] end
    eq(table.concat(out, " "), "10 2", "10 at the first pulse, 2 at the next")
  end },

  { "Blizzard pulses over the field each second for 8 s, 16 s with node 14, then freezes it; Blizzard+ holds it 6 s", function()
    local function storm(nodes, limit)
      local w = run(nodes, 11)
      own(w, 116)
      local s = park(w, SWARMER, 0, 50)
      Sim.queueInput(w, "ult")
      local id = w.ent.id[s]
      local pulses, freeze, hits = {}, {}, {}
      local on = false
      playTo(w, limit or 200, function(kind, a, b, x, y, v, t)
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
    pulses, hits, freeze, untilT = storm(2 ^ 10 + 2 ^ 11 + 2 ^ 12 + 2 ^ 13, 400)
    eq(pulses, "0 20 40 60 80 100 120 140 160 180 200 220 240 260 280 300", "node 14: 16 pulses")
    eq(freeze, "320", "the freeze after 16 s")
    eq(untilT, 401, "still 80 ticks")
    pulses, hits, freeze, untilT = storm(2 ^ 10 + 2 ^ 11 + 2 ^ 12 + 2 ^ 13 + 2 ^ 14, 400)
    eq(untilT, 441, "Blizzard+: 120 ticks")
  end },

  { "the ultimates' buffs: 15 s, 36 s and 8 s; node 5 lengthens Arcane Power to 20 s, node 10 leaves Combustion's span", function()
    eq(buffSpan(1, 1), "0-300", "Arcane Power")
    eq(buffSpan(1 + 2 + 4 + 8 + 16, 1), "0-400", "Arcane Power+")
    eq(buffSpan(2 ^ 5, 6), "0-720", "Combustion")
    eq(buffSpan(2 ^ 5 + 2 ^ 6 + 2 ^ 7 + 2 ^ 8 + 2 ^ 9, 6), "0-720", "Combustion+")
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
    playTo(w, 880, function(kind, a, b, x, y, v, t)
      if kind == "shot" then shot = v == FIREBALL end
      if kind == "hit" and b == id and shot then
        local l = t <= 720 and during or after
        l[#l + 1] = v % 2
      end
    end)
    eq(table.concat(during, ""), string.rep("1", 19), "every Fireball crits for 36 s")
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

  { "Combustion+: +100% Fire damage for as long as Combustion, the other schools unchanged", function()
    local function fire(w) return Mods.sum(w, D.M_DAMAGE, D.TAG_SPELL, D.FIRE) end
    local function frost(w) return Mods.sum(w, D.M_DAMAGE, D.TAG_SPELL, D.FROST) end
    local w = run(2 ^ 5 + 2 ^ 6 + 2 ^ 7 + 2 ^ 8 + 2 ^ 9, 6)
    own(w, 5143)
    park(w, SWARMER, 0, 40)
    local f0, c0 = fire(w), frost(w)
    Sim.queueInput(w, "ult")
    playTo(w, 2)
    eq(fire(w) - f0, 10000, "Fire damage doubled")
    eq(frost(w), c0, "Frost unchanged")
    playTo(w, 719)
    eq(fire(w) - f0, 10000, "still up on Combustion's last tick")
    playTo(w, 722)
    eq(fire(w), f0, "gone with Combustion")

    local p = run(2 ^ 5, 6)
    own(p, 5143)
    park(p, SWARMER, 0, 40)
    local p0 = fire(p)
    Sim.queueInput(p, "ult")
    playTo(p, 2)
    eq(fire(p), p0, "nothing without node 10")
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
    -- Banshees that cast again as soon as no lockout holds them: one is
    -- casting whenever the cooldown ends.
    local w = run(1 + 2 + 4 + 8, 1, "MAGE_CHATTER")
    own(w, 5143)
    for i = 1, 3 do park(w, CASTER, 15 * i - 30, 45) end
    local counters, stuns, lengths, countered = {}, {}, {}, {}
    playTo(w, 1000, function(kind, a, b, x, y, v, t)
      if kind == "interrupt" and v == COUNTERSPELL then
        counters[#counters + 1] = t
        countered[b] = t
      end
      if kind == "shot" and v == CS_STUN and countered[b] == t then stuns[#stuns + 1] = t end
      if kind == "control" and b == CTL_STUN and countered[a] == t then lengths[#lengths + 1] = v - t end
    end)
    -- 400 ticks at a third more speed: 300.
    eq(table.concat(counters, " "), "0 300 600 900", "every 300 ticks")
    eq(table.concat(stuns, " "), table.concat(counters, " "), "a stun on the caster of every counter")
    -- 80 ticks from the next phase.
    eq(table.concat(lengths, " "), "81 81 81 81", "a 4 s stun each")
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
    -- Locked from the next phase for 200 ticks; the banshee casts again
    -- before the next Counterspell is ready, which counters it at once.
    eq(table.concat(out, " "), "0:201 400:601 800:1001", "locked 200 ticks after each counter")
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

  { "Arcane Explosion, the kit's ring clear: 140% within 24 every 3 s, building no charge", function()
    local w = run()
    check(T.ownedRow(w, EXPLOSION, w.towerSlot) > 0, "the tower's own, with no card drafted")
    eq(w.card.picks[card(w, 1449)], 1, "its kit card owned, for its Rank cards")
    own(w, 5143)
    park(w, SWARMER, 0, 20)
    eq(firings(w, 121, EXPLOSION), "0 60 120", "every 60 ticks")
    local h = run()
    own(h, 5143)
    -- 140% of 30 is 42.
    eq(hitsBy(h, 1, park(h, SWARMER, 0, 23), EXPLOSION), "0:42", "42 at 23")
    eq(hitsBy(h, 1, park(h, SWARMER, 0, 25), EXPLOSION), "", "none at 25")
    local c = run(nil, nil, "MAGE_HOARD")
    own(c, 5143)
    park(c, SWARMER, 0, 20)
    playTo(c, 1200)
    eq(c.ctr.value[c.spec.counterIndex[CHARGES]], 0, "20 hits, no charge")
  end },

  { "Arcane Explosion is a cast: Clearcasting and Presence of Mind ready it", function()
    -- Clearcasting on every cast readies it each tick.
    local w = run(nil, nil, "MAGE_CC")
    own(w, 11213)
    park(w, SWARMER, 0, 20)
    local n = 0
    for _ in firings(w, 20, EXPLOSION):gmatch("%d+") do n = n + 1 end
    eq(n, 20, "an Explosion every tick")
    -- Presence of Mind finishes the longest cooldown: with Shoot alone
    -- beside it, the Explosion's.
    local p = run()
    own(p, 12043)
    park(p, SWARMER, 0, 20)
    eq(firings(p, 62, EXPLOSION), "0 1 61", "ready again the tick after its cast")
  end },

  { "Arcane Explosion's rank-1 hit kills a wave-1 forager and takes two to a skeleton", function()
    local R = ns.Content.roster
    local scale = R.waves[1].scale
    local function waveHp(e)
      local w = run()
      return w.ent.maxHp[World.spawnEnemy(w, e, 0, nil, scale)]
    end
    eq(waveHp(SWARMER), 28, "a wave-1 forager's health at +1")
    eq(waveHp(SKELETON), 34, "a wave-1 skeleton's health at +1")
    local w = run()
    own(w, 5143)
    local fh = hitsBy(w, 1, park(w, SWARMER, 0, 20), EXPLOSION, true)
    w = run()
    own(w, 5143)
    local kh = hitsBy(w, 1, park(w, SKELETON, 0, 20), EXPLOSION, true)
    eq(fh, "42", "42 on the forager: dead in one hit")
    check(tonumber(fh) >= waveHp(SWARMER), "one hit kills a forager")
    -- Armor 25 takes a fifth.
    eq(kh, "33", "33 on the skeleton behind its Armor 25")
    check(tonumber(kh) < waveHp(SKELETON) and 2 * tonumber(kh) >= waveHp(SKELETON), "two hits kill a skeleton")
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
    local w = run(nil, nil, "MAGE_ARMORED")
    own(w, 5143)
    local s = bruiser(w, 0, 12)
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
    local b = bruiser(c, 0, 12)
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

  { "Living Bomb goes to the nearest enemy without one, and to the nearest when all carry one", function()
    local w = run(2 ^ 5 + 2 ^ 6, 6)
    local near = park(w, SWARMER, 0, 30)
    local far = park(w, SWARMER, 0, -50)
    Sim.Effect.applyStatus(w, near, w.spec.statusIndex[LB_DOT], 1, 1000)
    own(w, 400613)
    playTo(w, 1)
    eq(stacksOf(w, far, LB_DOT), 1, "the farther enemy, which had none")
    local a = run(2 ^ 5 + 2 ^ 6, 6)
    local n2 = park(a, SWARMER, 0, 30)
    local f2 = park(a, SWARMER, 0, -50)
    Sim.Effect.applyStatus(a, n2, a.spec.statusIndex[LB_DOT], 1, 1000)
    Sim.Effect.applyStatus(a, f2, a.spec.statusIndex[LB_DOT], 1, 1000)
    own(a, 400613)
    local at
    playTo(a, 1, function(kind, x1, b, x, y, v)
      if kind == "shot" and v == 7050 then at = b end
    end)
    eq(at, a.ent.id[n2], "the nearest, once every enemy carries one")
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

  { "the base attack of every family is Shoot, 100% Physical at the nearest within 60 every 0.5 s", function()
    local c = ns.Content.sets.MAGE
    eq(c.tower.abilities[1], SHOOT, "the base attack first")
    local sh = find(c.abilities, SHOOT)
    eq(sh.range .. " " .. sh.cd .. " " .. sh.power .. " " .. sh.school .. " " .. sh.tags .. " " .. sh.sel[1].score,
      "60 10 10000 " .. D.PHYSICAL .. " " .. D.TAG_SWING .. " " .. D.S_NEAREST, "Shoot")
    for _, a in ipairs(c.abilities) do eq(a.orElse, nil, a.id .. ": nothing fires in its place") end
    for _, starter in ipairs({ 5143, 133, 116 }) do
      local w = run()
      own(w, starter)
      eq(T.ownedRow(w, SHOOT, w.towerSlot) > 0, true, starter .. ": Shoot stays")
      park(w, SWARMER, 0, 59)
      local t = firings(w, 200, SHOOT)
      eq(select(2, t:gsub("%d+", "")), 20, starter .. ": a Shoot every 0.5 s at 59")
    end
  end },

  { "with nothing within 60 nothing fires: Shoot, the starters and the kit's spells wait", function()
    for _, starter in ipairs({ 5143, 133, 116 }) do
      local w = run()
      own(w, starter)
      park(w, SWARMER, 0, 61)
      local fired = {}
      playTo(w, 400, function(kind, a, b, x, y, v)
        if kind == "shot" or kind == "interrupt" then fired[#fired + 1] = v end
        if kind == "area" then fired[#fired + 1] = b end
      end)
      eq(table.concat(fired, " "), "", starter .. ": nothing at 61")
    end
  end },

  { "with nothing within 60, no drafted attack fires; the shields, Presence of Mind, Cold Snap and the orb do", function()
    local c = ns.Content.sets.MAGE
    local shared = {}
    for _, k in ipairs(ns.Content.shared.cards) do shared[k.id] = true end
    local fired, n = {}, 0
    for _, k in ipairs(c.cards) do
      if not shared[k.id] and not k.kit and (k.abilities or k.ward) then
        n = n + 1
        -- No tree node: Improved Fire Blast reaches 65.
        local w = run()
        if k.needsCard then own(w, k.needsCard) end
        own(w, k.id)
        park(w, SWARMER, 0, 61)
        local seen = {}
        playTo(w, 800, function(kind, a, b, x, y, v)
          local id = (kind == "shot" or kind == "interrupt") and v or kind == "area" and b
          if id and not seen[id] then
            seen[id] = true
            fired[#fired + 1] = k.id .. ":" .. id
          end
        end)
      end
    end
    eq(n, 27, "every Mage card that adds an ability or a slot ward")
    table.sort(fired)
    -- The three shields' casts, Presence of Mind, Cold Snap, the orb's
    -- summon and its pulses on the enemy it chased.
    eq(table.concat(fired, " "), "11426:7072 12043:7025 12472:7069 1463:7026 440802:7067 440802:7068 543:7052",
      "what fires at 61")
  end },

  { "Arcane Explosion comes with the kit: each family's run clears the ring in wave 1, before any pick past the starter",
    function()
    for _, starter in ipairs({ 5143, 133, 116 }) do
      local w = Sim.newRun({ seed = 1000 + 7919, keystone = 1, class = "MAGE" })
      eq(w.draft.open, 1, starter .. ": the starter draft")
      local pick
      for i = 1, w.draft.offerN do
        if w.spec.cards[w.draft.card[i]].id == starter then pick = i end
      end
      Sim.queueInput(w, "pick", pick)
      Sim.step(w)
      eq(w.draft.open, 0, starter .. ": picked")
      eq(T.ownedRow(w, EXPLOSION, w.towerSlot) > 0, true, starter .. ": Arcane Explosion owned")
      local fired = 0
      while w.draft.open == 0 and w.status == "running" and w.wave <= 1 do
        Sim.step(w)
        Sim.drainEvents(w, function(kind, a, b)
          if kind == "area" and b == EXPLOSION then fired = fired + 1 end
        end)
      end
      eq(w.wave, 1, starter .. ": wave 1, before its draft")
      check(fired >= 3, starter .. ": Arcane Explosion at the ring in wave 1 (" .. fired .. ")")
    end
  end },

  { "a card that needs another is offered only with it", function()
    local c = ns.Content.sets.MAGE
    -- What each one also needs comes first: a spell that rolls Missile
    -- Barrage, heats Pyroblast up, chills, or adds Winter's Chill.
    local first = { [5143] = 133, [11366] = 133, [1312002] = 116, [120] = 116 }
    local n, needs = 0, {}
    for _, k in ipairs(c.cards) do
      if k.needsCard then
        n = n + 1
        needs[#needs + 1] = k.id .. ">" .. k.needsCard
        local w = run()
        own(w, first[k.needsCard])
        check(not valid(w, k.id), k.id .. ": not offered without " .. k.needsCard)
        own(w, k.needsCard)
        check(valid(w, k.id), k.id .. ": offered with " .. k.needsCard)
      end
    end
    eq(table.concat(needs, " "), "400588>5143 400624>11366 400647>1312002 11180>120",
      "Missile Barrage, Heating Up, Fingers of Frost and Winter's Chill")
    eq(n, 4, "the cards that need another")
  end },

  { "a card that acts only through another spell is offered once the run owns one that makes it act", function()
    -- The card, the cards owned, and whether the draft may offer it then.
    local cases = {
      -- Missile Barrage hears Arcane Blast and the bolts.
      { 400588, { 5143 }, false }, { 400588, { 133 }, false }, { 400588, { 5143, 2136 }, false },
      { 400588, { 5143, 400574 }, true }, { 400588, { 5143, 133 }, true }, { 400588, { 5143, 116 }, true },
      { 400588, { 5143, 1326053 }, true }, { 400588, { 5143, 401502 }, true }, { 400588, { 5143, 1326079 }, true },
      -- Heating Up hears the crits of Fireball, Scorch and Frostfire Bolt,
      -- and Fire Blast's hits.
      { 400624, { 11366 }, false }, { 400624, { 133 }, false }, { 400624, { 11366, 2120 }, false },
      { 400624, { 11366, 133 }, true }, { 400624, { 11366, 2948 }, true }, { 400624, { 11366, 2136 }, true },
      { 400624, { 11366, 401502 }, true },
      -- Critical Mass: a Fire spell.
      { 11115, { 5143 }, false }, { 11115, { 116, 1312002 }, false }, { 11115, { 5143, 133 }, true },
      { 11115, { 116, 2136 }, true }, { 11115, { 116, 2120 }, true }, { 11115, { 5143, 11113 }, true },
      -- Fire Power: a burn.
      { 11124, { 5143 }, false }, { 11124, { 2136 }, false }, { 11124, { 2948 }, false }, { 11124, { 2120 }, false },
      { 11124, { 11113 }, false }, { 11124, { 401502 }, false }, { 11124, { 133 }, true }, { 11124, { 11366 }, true },
      { 11124, { 2136, 11119 }, true }, { 11124, { 400613 }, true },
      -- Shatter: a freeze the run keeps. Ice Barrier's slot can change hands.
      { 11170, { 116 }, false }, { 11170, { 116, 1312002 }, false }, { 11170, { 116, 11426 }, false },
      { 11170, { 116, 122 }, true }, { 11170, { 116, 11071 }, true }, { 11170, { 116, 1312002, 400647 }, true },
      -- Fingers of Frost: a chill and Ice Lance.
      { 400647, { 116 }, false }, { 400647, { 5143, 1312002 }, false }, { 400647, { 116, 1312002 }, true },
      { 400647, { 1326053, 1312002 }, true }, { 400647, { 120, 1312002 }, true }, { 400647, { 401502, 1312002 }, true },
      -- Winter's Chill: Cone of Cold and a hit that adds a stack.
      { 11180, { 116 }, false }, { 11180, { 120 }, false }, { 11180, { 120, 1312002 }, false },
      { 11180, { 120, 116 }, true }, { 11180, { 120, 1326053 }, true }, { 11180, { 120, 1312002, 400647 }, true },
    }
    for _, k in ipairs(cases) do
      local w = run()
      for _, id in ipairs(k[2]) do own(w, id) end
      eq(valid(w, k[1]) and true or false, k[3], k[1] .. " with " .. table.concat(k[2], ","))
    end
    -- The Ring of Frost and the Blizzard storm freeze for Shatter.
    eq(valid(run(2 ^ 15 + 1, 1), 11170) and true or false, true, "Shatter with the Ring")
    eq(valid(run(2 ^ 10, 11), 11170) and true or false, true, "Shatter with the Blizzard storm")
    eq(valid(run(1, 1), 11170) and true or false, false, "not with Arcane Power")
  end },

  { "no Mage attack is MELEE: every family fights at range", function()
    local n = 0
    for _, a in ipairs(ns.Content.sets.MAGE.abilities) do
      if (a.tags or 0) % (2 * D.TAG_MELEE) >= D.TAG_MELEE then n = n + 1 end
    end
    eq(n, 0, "no MELEE tag")
  end },

  { "every family's feel gate is the ranged one, with its own far-death limit", function()
    local feel = T.classFile("MAGE").options.feel
    local got = {}
    for f = 1, 3 do
      local keys = {}
      for k in pairs(feel[f]) do keys[#keys + 1] = k end
      table.sort(keys)
      got[f] = feel[f].role .. " " .. feel[f].farDeaths .. " " .. table.concat(keys, ",")
    end
    eq(table.concat(got, " | "), "ranged 24 farDeaths,role | ranged 30 farDeaths,role | ranged 29 farDeaths,role",
      "Arcane 24%, Fire 30%, Frost 29%")
  end },

  { "the starting Armor slot holds Frost Armor's kit card, which gives no Armor and has no Rank card", function()
    local c = ns.Content.sets.MAGE
    local W_FROST_ARMOR = 7602
    local fa = find(c.cards, 168)
    eq(c.tower.totems[1] .. " " .. fa.ward .. " " .. fa.kit .. " " .. fa.maxRank, W_FROST_ARMOR .. " " .. W_FROST_ARMOR
      .. " 1 1", "the slot's card and its ward")
    -- A Frost card, as the page lists it: offered back, it weighs as
    -- one of the Frost family.
    eq(fa.family, 3, "Frost Armor is a Frost card")
    eq(fa.mods, nil, "the card changes no number")
    eq(find(c.wards, W_FROST_ARMOR).mods, nil, "its ward gives no Armor")
  end },

  { "every card face and note reads its numbers from the data", function()
    local c = ns.Content.sets.MAGE
    local _, L = T.localeKeys()
    local function ab(id) return find(c.abilities, id) end
    local function cd(id) return find(c.cards, id) end
    local function bf(id) return find(c.buffs, id) end
    local function st(id) return find(c.statuses, id) end
    local function ctr(id) return find(c.counters, id) end
    local function ward(id) return find(c.wards, id) end
    local function burn(s) return pct(s.power * s.duration / s.period) end
    -- A dropped ground spell pulses from its delay to the ward's life.
    local function pulses(a, wd) return sec(wd.life - a.delay - (wd.life - a.delay) % a.cd + a.cd) end
    local sh, ms, blast, bar, ex = ab(SHOOT), ab(MISSILES), ab(ARCANE_BLAST), ab(ARCANE_BARRAGE), ab(EXPLOSION)
    local fb, py, fbl, sc, fs, fsn = ab(FIREBALL), ab(PYROBLAST), ab(FIRE_BLAST), ab(SCORCH), ab(7047), ab(FS_BURN)
    local bw, lb, lbb, ff = ab(BLAST_WAVE), ab(7050), ab(LB_BLAST), ab(FROSTFIRE)
    local fr, fbs, il, nova, cone, bl, blp = ab(FROSTBOLT), ab(FROST_BLAST), ab(ICE_LANCE), ab(FROST_NOVA), ab(CONE),
      ab(7070), ab(BLIZZ_PULSE)
    local chill, orb, op = ab(ARMOR_CHILL), find(c.pets, 7701), ab(ORB_PULSE)
    local mb = cd(400588).triggers
    local haste = ward(7603).mods[1].value
    local perCharge
    for _, m in ipairs(c.tower.mods) do if m.stat == D.M_DAMAGE and m.ctr == CHARGES then perCharge = m end end
    eq(cd(15058).mods[2].value, cd(15058).mods[1].value, "Arcane Instability: crit as damage")
    eq(chill.atkSlowTicks, chill.slowTicks, "Frost Armor: both slows as long")
    eq(cone.splashBp, BP, "Cone of Cold: all in its splash at full")
    eq(op.cd, 20, "the orb pulses each second")
    eq(py.sel[1].filter, D.F_ELITE, "Pyroblast: elites first")
    eq(burn(st(LB_SPREAD)) .. " " .. burn(st(LB_DOT)), "40 40", "Living Bomb: the blast's burn as its own")
    local faces = {
      { "CARD_5019_FACE", pct(sh.power) .. "% wand shot every " .. sec(sh.cd) .. " s" },
      { "CARD_5143_FACE", n0(1 + #cd(5143).triggers) .. " missiles of " .. pct(ms.power) .. "% Arcane every "
        .. sec(ms.cd) .. " s" },
      { "CARD_400574_FACE", pct(blast.power) .. "% Arcane, +" .. n0(cd(400574).triggers[1].b) .. " Charge, every "
        .. sec(blast.cd) .. " s" },
      { "CARD_400610_FACE", pct(bar.power) .. "% Arcane, +" .. n0(bar.jumpsPer or 1) .. " jump a Charge, " .. sec(bar.cd)
        .. " s" },
      { "CARD_400574_NOTE", "+" .. pct(perCharge.value) .. "% Arcane damage a Charge, up to " .. n0(ctr(CHARGES).cap) },
      { "CARD_400610_NOTE", "Spends the Charges; jumps within " .. n0(bar.jumpRange) },
      { "CARD_1449_FACE", pct(ex.power) .. "% Arcane within " .. n0(ex.radius) .. " every " .. sec(ex.cd) .. " s" },
      { "CARD_400588_FACE", pct(mb[1].chance) .. "%/" .. pct(mb[2].chance) .. "% chance to reset Missiles" },
      { "CARD_400588_NOTE", "Arcane Blast " .. pct(mb[1].chance) .. "%, Fireball etc. " .. pct(mb[2].chance) .. "%" },
      { "CARD_11213_FACE", pct(cd(11213).triggers[1].chance) .. "% chance a spell has no cooldown" },
      { "CARD_15058_FACE", "+" .. pct(cd(15058).mods[1].value) .. "% spell damage and crit chance" },
      { "CARD_6057_FACE", "+" .. pct(cd(6057).mods[1].value) .. "% Shoot, " .. pct(cd(6057).triggers[1].chance)
        .. "% to reset a cooldown" },
      { "CARD_6117_FACE", "-" .. n0(100 - 100 * BP / (BP + haste) + 0.5) .. "% Arcane spell cooldowns" },
      { "CARD_6117_NOTE", "Takes Frost Armor's place" },
      { "CARD_1463_FACE", pct(bf(MS_BUFF).shieldBp) .. "% hp shield; burst " .. pct(ab(MS_BURST).power) .. "% + absorbed" },
      { "CARD_1463_NOTE", "Every " .. sec(ab(7026).cd) .. " s; the burst within " .. n0(ab(MS_BURST).radius) },
      { "CARD_1326079_FACE", pct(ab(WRATH).power) .. "% Arcane at the toughest, " .. sec(ab(WRATH).cd) .. " s" },
      { "CARD_12043_FACE", "1 cooldown reset every " .. sec(ab(7025).cd) .. " s" },
      { "CARD_12043_NOTE", "The spell with the longest cooldown" },
      { "CARD_133_FACE", pct(fb.power) .. "% Fire, " .. burn(st(FIREBALL_DOT)) .. "% burn over "
        .. sec(st(FIREBALL_DOT).duration) .. " s, " .. sec(fb.cd) .. " s" },
      { "CARD_11366_FACE", pct(py.power) .. "% Fire + " .. burn(st(PYRO_DOT)) .. "% burn, " .. sec(py.cd) .. " s" },
      { "CARD_11366_NOTE", "Elites first, then the toughest" },
      { "CARD_2136_FACE", pct(fbl.power) .. "% Fire every " .. sec(fbl.cd) .. " s, range " .. n0(fbl.range) },
      { "CARD_2948_FACE", pct(sc.power) .. "% Fire, +" .. pct(st(FIRE_VULN).takenBp) .. "% Fire taken, " .. sec(sc.cd)
        .. " s" },
      { "CARD_2948_NOTE", "Up to " .. n0(st(FIRE_VULN).stackCap) .. " stacks, for " .. sec(st(FIRE_VULN).duration) .. " s" },
      { "CARD_2120_FACE", pct(ab(FS_BURST).power) .. "% Fire on a pack, then " .. pct(fsn.power) .. "%/s "
        .. pulses(fsn, ward(7607)) .. " s" },
      { "CARD_2120_NOTE", "Every " .. sec(fs.cd) .. " s, the thickest pack" },
      { "CARD_11113_FACE", pct(bw.power) .. "% Fire within " .. n0(bw.radius) .. ", " .. pct(bw.slowBp) .. "% slow, "
        .. sec(bw.cd) .. " s" },
      { "CARD_400624_FACE", "-" .. sec(cd(400624).triggers[1].b) .. " s Pyroblast cooldown" },
      { "CARD_400624_NOTE", "Per crit or Fire Blast, up to " .. n0(ctr(7502).cap) },
      { "CARD_11119_FACE", pct(cd(11119).triggers[1].b) .. "% of each Fire crit burns over " .. sec(st(IGNITE).duration)
        .. " s" },
      { "CARD_11115_FACE", "+" .. pct(cd(11115).mods[1].value) .. "% Fire crit chance" },
      { "CARD_11124_FACE", "+" .. pct(cd(11124).mods[1].value) .. "% Fire damage per burn, up to "
        .. n0(cd(11124).mods[1].each) },
      { "CARD_11124_NOTE", "Counts the burns on the target" },
      { "CARD_11103_FACE", pct(cd(11103).triggers[1].chance) .. "% of Fire spell hits stun for "
        .. sec(ab(IMPACT_STUN).stunTicks) .. " s" },
      { "CARD_543_FACE", pct(bf(FW_BUFF).shieldBp) .. "% hp shield; reflects " .. pct(cd(543).triggers[1].b)
        .. "% of melee" },
      { "CARD_543_NOTE", "Every " .. sec(ab(7052).cd) .. " s" },
      { "CARD_400613_FACE", sec(st(LB_DOT).duration) .. " s burn, then " .. pct(lbb.power) .. "% Fire in "
        .. n0(lbb.radius) .. ", " .. sec(lb.cd) .. " s" },
      { "CARD_400613_NOTE", "A " .. burn(st(LB_DOT)) .. "% burn; the blast burns the same" },
      { "CARD_401502_FACE", pct(ff.power) .. "% Fire and " .. pct(ff.slowBp) .. "% chill every " .. sec(ff.cd) .. " s" },
      { "CARD_116_FACE", pct(fr.power) .. "% Frost and " .. pct(fr.slowBp) .. "% chill every " .. sec(fr.cd) .. " s" },
      { "CARD_1326053_FACE", pct(fbs.power) .. "% Frost and " .. pct(fbs.slowBp) .. "% chill every " .. sec(fbs.cd)
        .. " s" },
      { "CARD_1312002_FACE", pct(il.power) .. "% Frost, x" .. n0((BP + il.vsBp) / BP) .. " if frozen, every "
        .. sec(il.cd) .. " s" },
      { "CARD_120_FACE", pct(cone.power) .. "% Frost + all in " .. n0(cone.splash) .. ", slow, " .. sec(cone.cd) .. " s" },
      { "CARD_120_NOTE", "A " .. pct(cone.slowBp) .. "% slow for " .. sec(cone.slowTicks) .. " s" },
      { "CARD_10_FACE", pct(blp.power) .. "% Frost + chill on a pack, " .. pulses(blp, ward(7608)) .. " s" },
      { "CARD_10_NOTE", "Every " .. sec(bl.cd) .. " s, the thickest pack" },
      { "CARD_122_FACE", sec(nova.stunTicks) .. " s freeze within " .. n0(nova.radius) .. ", every " .. sec(nova.cd)
        .. " s" },
      { "CARD_11071_FACE", pct(cd(11071).triggers[1].chance) .. "% of chills freeze for " .. sec(ab(FROSTBITE).stunTicks)
        .. " s" },
      { "CARD_11170_FACE", "+" .. pct(cd(11170).mods[1].value) .. "% crit chance on frozen enemies" },
      { "CARD_400647_FACE", pct(cd(400647).triggers[1].chance) .. "% chance of " .. n0(bf(FOF_BUFF).charges)
        .. " boosted Ice Lances" },
      { "CARD_400647_NOTE", "On a chill; they hit as if frozen" },
      { "CARD_11180_FACE", "+" .. pct(cd(11180).mods[1].value) .. "% Cone of Cold per stack, up to "
        .. n0(cd(11180).mods[1].each) },
      { "CARD_11180_NOTE", "Frostbolt, Frost Blast hits add one" },
      { "CARD_168_FACE", pct(chill.slowBp) .. "%/" .. pct(chill.atkSlowBp) .. "% slower melee attackers, "
        .. sec(chill.slowTicks) .. " s" },
      { "CARD_168_NOTE", "In the Armor slot from the start" },
      { "CARD_11426_FACE", pct(bf(IB_BUFF).shieldBp) .. "% hp shield, +" .. pct(bf(IB_BUFF).mods[1].value) .. "% Frost" },
      { "CARD_11426_NOTE", "Every " .. sec(ab(7072).cd) .. " s; its break freezes in " .. n0(ab(IB_NOVA).radius) },
      { "CARD_440802_FACE", sec(orb.life) .. " s orb: " .. pct(op.power) .. "% Frost + chill a second" },
      { "CARD_440802_NOTE", "Every " .. sec(ab(ORB_SUMMON).cd) .. " s, within " .. n0(op.radius) .. " of the orb" },
      { "CARD_12472_FACE", "1 reset of all Frost spells per " .. sec(ab(COLD_SNAP).cd) .. " s" },
    }
    local held = {}
    for _, f in ipairs(faces) do
      eq(L[f[1]], f[2], f[1])
      held[f[1]] = true
    end
    eq(L.PIP_MAGE_7501_TIP, "Arcane Blast adds one; each makes Arcane hit " .. pct(perCharge.value) .. "% harder.",
      "the Charges' tooltip")
    -- Every face and note of the Mage's cards is in the list.
    local keys = T.localeKeys()
    local missing = {}
    for key, v in pairs(keys) do
      if v.file == "Locales/enUS_Mage.lua" and (key:match("^CARD_%d+_FACE$") or key:match("^CARD_%d+_NOTE$"))
        and not held[key] then missing[#missing + 1] = key end
    end
    table.sort(missing)
    eq(table.concat(missing, " "), "", "faces not read from the data")
  end },

  { "every tree node's face reads its numbers from the data", function()
    local c = ns.Content.sets.MAGE
    local _, L = T.localeKeys()
    local function ab(id) return find(c.abilities, id) end
    local function bf(id) return find(c.buffs, id) end
    local function node(id) return find(c.tree, id) end
    -- A cooldown at bp more speed, and a length bp longer, in ticks.
    local function hasted(cd, bp) return math.floor(cd * BP / (BP + bp) + 0.5) end
    local function longer(t, bp) return math.floor(t * (BP + bp) / BP + 0.5) end
    local ap, comb, bliz = bf(7451), bf(7452), bf(7453)
    local cs, ring, rp, fbl, fr = ab(COUNTERSPELL), ab(7003), ab(RING_PULSE), ab(FIRE_BLAST), ab(FROSTBOLT)
    local storm, freeze = ab(STORM_PULSE), ab(BLIZZ_FREEZE)
    eq(comb.mods[1].value, BP, "Combustion: every Fire hit crits")
    eq(storm.cd, 20, "the storm pulses each second")
    eq(node(1).triggers[1].b, find(c.counters, CHARGES).cap, "Arcane Power fills the charges")
    local n9, n12 = node(9).mods, node(12).mods
    local faces = {
      { 1, "Ultimate: for " .. sec(ap.duration) .. " s, spells deal " .. pct(ap.mods[1].value)
        .. "% more damage, and the Arcane Charges fill to " .. n0(node(1).triggers[1].b) .. " and hold." },
      { 2, "The draft can offer Arcane Wrath: a heavy hit on the toughest enemy." },
      { 3, "The draft can offer Presence of Mind: every " .. sec(ab(7025).cd)
        .. " s, the spell with the longest cooldown is ready." },
      { 4, "Counterspell every " .. sec(hasted(cs.cd, node(4).mods[1].value)) .. " s, and it stuns its target for "
        .. sec(ab(CS_STUN).stunTicks) .. " s." },
      { 5, "Arcane Power lasts " .. sec(longer(ap.duration, node(5).mods[1].value)) .. " s instead of "
        .. sec(ap.duration) .. " s." },
      { 6, "Ultimate: for " .. sec(comb.duration) .. " s, every Fire hit crits and Pyroblast cools down "
        .. n0((BP + comb.mods[2].value) / BP) .. " times as fast." },
      { 7, "The draft can offer Living Bomb: a burn that explodes after " .. sec(find(c.statuses, LB_DOT).duration)
        .. " s and burns the enemies around it." },
      { 8, "The draft can offer Frostfire Bolt, to Fire and Frost: a Fire bolt that chills." },
      { 9, "Fire Blast reaches " .. n0(fbl.range + n9[1].value) .. " instead of " .. n0(fbl.range)
        .. " and comes back " .. sec(fbl.cd - hasted(fbl.cd, n9[2].value)) .. " s sooner." },
      { 10, "+" .. pct(bf(7460).mods[1].value) .. "% Fire damage while Combustion lasts." },
      { 11, "Ultimate: for " .. sec(bliz.duration) .. " s, every enemy takes " .. pct(storm.power * BP / fr.power)
        .. "% of Frostbolt (bosses " .. pct(D.BOSS_ULT_SHARE) .. "%) and a " .. pct(storm.slowBp) .. "% chill each second, then freezes for "
        .. sec(freeze.stunTicks) .. " s." },
      { 12, "Ring of Frost every " .. sec(hasted(ring.cd, n12[1].value)) .. " s instead of " .. sec(ring.cd)
        .. " s, radius " .. n0(longer(rp.radius, n12[2].value)) .. " instead of " .. n0(rp.radius) .. "." },
      { 13, "The draft can offer Frozen Orb: an orb that chases enemies and chills them." },
      -- A card is called Blizzard too; these two nodes change the ultimate.
      { 14, "The Blizzard ultimate lasts " .. sec(longer(bliz.duration, node(14).mods[1].value)) .. " s instead of " .. sec(bliz.duration)
        .. " s. The draft can offer Cold Snap: every " .. sec(ab(COLD_SNAP).cd) .. " s, every Frost spell is ready." },
      { 15, "The Blizzard ultimate's final freeze lasts " .. sec(longer(freeze.stunTicks, node(15).mods[1].value))
        .. " s instead of " .. sec(freeze.stunTicks) .. " s." },
      { 16, "Click the board to drop a ring for " .. sec(find(c.wards, ring.ward).life) .. " s: it freezes each enemy within "
        .. n0(rp.radius) .. " once, for " .. sec(rp.stunTicks) .. " s, then slows it " .. pct(rp.slowBp) .. "% for "
        .. sec(rp.slowTicks - rp.stunTicks) .. " s. Every " .. sec(ring.cd) .. " s." },
    }
    eq(#faces, #c.tree, "every node")
    for _, f in ipairs(faces) do eq(L["NODE_MAGE_" .. f[1] .. "_FACE"], f[2], "node " .. f[1]) end
  end },

  -- A node's face is the tree tooltip's text, which wraps; every other
  -- string here shows on one line.
  { "every card string holds 36 characters at most, the draft's one-line limit at the default window", function()
    local MAX = 36
    local keys, L = T.localeKeys()
    local spec = Sim.compile(ns.Content.sets.MAGE)
    local mine, long, checked = {}, {}, 0
    local function fits(key, text)
      checked = checked + 1
      if #text > MAX then long[#long + 1] = ("%s (%d) %q"):format(key, #text, text) end
    end
    for key, v in pairs(keys) do
      if v.file == "Locales/enUS_Mage.lua" then
        local id = tonumber(key:match("^CARD_(%d+)") or "")
        if id then mine[id] = true end
        if id or key:match("^NODE_MAGE_%d+$") or key:match("^ABILITY_MAGE_") or key:match("^BRANCH_MAGE_")
          or key == "PLACE_MAGE" or key == "CLASS_MAGE" then
          fits(key, v.text)
        end
      end
    end
    local ROMAN = { "I", "II", "III", "IV" }
    for k = 1, spec.cardN do
      local cd = spec.cards[k]
      if mine[cd.id] and cd.hidden == 0 and cd.kind == D.CARD_SPELL and cd.maxRank > 1 then
        local name = L["CARD_" .. cd.id]
        fits("Rank " .. cd.id, name .. " " .. ROMAN[cd.maxRank])
      end
    end
    table.sort(long)
    check(#long == 0, "over " .. MAX .. " characters:\n" .. table.concat(long, "\n"))
    check(checked >= 100, "strings checked: " .. checked)
  end },

  { "docs/classes/mage.md's kit, family and tree lines read their numbers from the data", function()
    local c = ns.Content.sets.MAGE
    local page = T.readFile(T.root .. "/docs/classes/mage.md"):gsub("%s+", " ")
    local function ab(id) return find(c.abilities, id) end
    local function cd(id) return find(c.cards, id) end
    local function bf(id) return find(c.buffs, id) end
    local function st(id) return find(c.statuses, id) end
    local function ward(id) return find(c.wards, id) end
    local function node(id) return find(c.tree, id) end
    local function hasted(t, bp) return math.floor(t * BP / (BP + bp) + 0.5) end
    local function longer(t, bp) return math.floor(t * (BP + bp) / BP + 0.5) end
    local function burn(s) return pct(s.power * s.duration / s.period) end
    local function pulses(a, wd) return sec(wd.life - a.delay - (wd.life - a.delay) % a.cd + a.cd) end
    local WORDS = { "one", "two", "three", "four", "five" }
    local ms, blast, bar, wrath = ab(MISSILES), ab(ARCANE_BLAST), ab(ARCANE_BARRAGE), ab(WRATH)
    local fb, py, fbl, sc, fs, fsb, fsn = ab(FIREBALL), ab(PYROBLAST), ab(FIRE_BLAST), ab(SCORCH), ab(7047), ab(FS_BURST),
      ab(FS_BURN)
    local bw, lb, lbb, ff = ab(BLAST_WAVE), ab(7050), ab(LB_BLAST), ab(FROSTFIRE)
    local fr, fbs, il, nova, cone, bl, blp = ab(FROSTBOLT), ab(FROST_BLAST), ab(ICE_LANCE), ab(FROST_NOVA), ab(CONE),
      ab(7070), ab(BLIZZ_PULSE)
    local orb, op, rp, cs = find(c.pets, 7701), ab(ORB_PULSE), ab(RING_PULSE), ab(COUNTERSPELL)
    local ap, comb, bliz, fv = bf(7451), bf(7452), bf(7453), st(FIRE_VULN)
    local mt, mb, hu = cd(5143).triggers, cd(400588).triggers, cd(400624).triggers
    local fp, wc = cd(11124).mods[1], cd(11180).mods[1]
    -- The bolts the page names for Missile Barrage are its tag's.
    local bolts = {}
    for _, a in ipairs(c.abilities) do
      if a.tags and a.tags % (2 * 524288) >= 524288 then bolts[#bolts + 1] = a.id end
    end
    eq(table.concat(bolts, " "), table.concat({ WRATH, FIREBALL, FROSTFIRE, FROSTBOLT, FROST_BLAST }, " "),
      "Missile Barrage's bolts")
    eq(fbs.slowBp .. " " .. fbs.slowTicks, fr.slowBp .. " " .. fr.slowTicks, "Frost Blast: Frostbolt's chill")
    eq(bar.jumpsPer, nil, "Arcane Barrage: one more target a charge")
    eq(cd(543).triggers[1].b, BP / 2, "Fire Ward: half back")
    local phrases = {
      -- Kit.
      "at most " .. n0(rp.cap) .. " a pulse: a " .. sec(rp.stunTicks) .. " s freeze, then a " .. pct(rp.slowBp)
        .. "% slow for " .. sec(rp.slowTicks - rp.stunTicks) .. " s more.",
      "every " .. sec(ab(7026).cd) .. " s, lasting " .. sec(bf(MS_BUFF).duration) .. " s,",
      "Mana Shield: its break bursts within " .. n0(ab(MS_BURST).radius) .. " of the tower for "
        .. pct(ab(MS_BURST).power) .. "% plus everything it absorbed.",
      "Ice Barrier: +" .. pct(bf(IB_BUFF).mods[1].value) .. "% Frost damage while it holds; its break freezes every enemy within "
        .. n0(ab(IB_NOVA).radius) .. " of the tower for " .. sec(ab(IB_NOVA).stunTicks) .. " s.",
      -- The families' ultimates.
      "Arcane Power, +" .. pct(ap.mods[1].value) .. "% spell damage for " .. sec(ap.duration) .. " s",
      "Combustion, every Fire hit crits for " .. sec(comb.duration) .. " s, Pyroblast "
        .. n0((BP + comb.mods[2].value) / BP) .. " times as fast",
      "Blizzard, a storm over the field for " .. sec(bliz.duration) .. " s, then a " .. sec(ab(BLIZZ_FREEZE).stunTicks)
        .. " s freeze",
      -- Arcane.
      "Arcane Missiles: the cast and " .. WORDS[#mt] .. " more missiles " .. sec(mt[1].b) .. " s apart, each of "
        .. pct(ms.power) .. "% on its own nearest target, every " .. sec(ms.cd) .. " s.",
      "Arcane Blast: " .. pct(blast.power) .. "% and a charge, every " .. sec(blast.cd) .. " s.",
      "Arcane Barrage: " .. pct(bar.power) .. "% on the nearest enemy, every " .. sec(bar.cd)
        .. " s, then one more enemy within " .. n0(bar.jumpRange) .. " for each charge it spends.",
      "bolts): " .. pct(mb[1].chance) .. "% of Arcane Blast hits and " .. pct(mb[2].chance)
        .. "% of the hits of Fireball, Frostbolt, Frost Blast, Frostfire Bolt and Arcane Wrath ready Arcane Missiles.",
      "Clearcasting: a spell the tower casts is ready again at once, " .. pct(cd(11213).triggers[1].chance)
        .. "% of the time.",
      "Arcane Instability: +" .. pct(cd(15058).mods[1].value) .. "% spell damage and crit chance, up to "
        .. n0(cd(15058).maxPicks) .. " picks.",
      "Wand Expertise: +" .. pct(cd(6057).mods[1].value) .. "% Shoot damage, and " .. pct(cd(6057).triggers[1].chance)
        .. "% of Shoot hits finish the cooldown",
      "Mage Armor (Armor slot): -" .. n0(100 - 100 * BP / (BP + ward(7603).mods[1].value) + 0.5)
        .. "% Arcane spell cooldowns.",
      "Arcane Wrath (node 2): " .. pct(wrath.power) .. "% on the toughest enemy, every " .. sec(wrath.cd) .. " s.",
      "Presence of Mind (node 3): every " .. sec(ab(7025).cd) .. " s,",
      -- Fire.
      "Fireball: " .. pct(fb.power) .. "% and a burn of " .. burn(st(FIREBALL_DOT)) .. "% over "
        .. sec(st(FIREBALL_DOT).duration) .. " s, every " .. sec(fb.cd) .. " s.",
      "Pyroblast: " .. pct(py.power) .. "% and a burn of " .. burn(st(PYRO_DOT)) .. "% over " .. sec(st(PYRO_DOT).duration)
        .. " s, every " .. sec(py.cd) .. " s,",
      "Fire Blast: " .. pct(fbl.power) .. "%, every " .. sec(fbl.cd) .. " s, range " .. n0(fbl.range) .. ".",
      "Scorch: " .. pct(sc.power) .. "%, every " .. sec(sc.cd) .. " s; each hit adds a stack of Fire Vulnerability (+"
        .. pct(fv.takenBp) .. "% Fire damage taken, up to " .. n0(fv.stackCap) .. " stacks, for " .. sec(fv.duration)
        .. " s).",
      "Flamestrike: every " .. sec(fs.cd) .. " s, dropped on the thickest pack within " .. n0(fs.range) .. ": "
        .. pct(fsb.power) .. "% within " .. n0(fsb.radius) .. " as it lands, then " .. pct(fsn.power)
        .. "% there each second for " .. pulses(fsn, ward(7607)) .. " s.",
      "Blast Wave: " .. pct(bw.power) .. "% within " .. n0(bw.radius) .. " and a " .. pct(bw.slowBp) .. "% slow for "
        .. sec(bw.slowTicks) .. " s, every " .. sec(bw.cd) .. " s.",
      "takes " .. sec(hu[1].b) .. " s off Pyroblast's cooldown, at most " .. WORDS[find(c.counters, 7502).cap]
        .. " times between two Pyroblasts.",
      "Ignite: each Fire spell crit pools " .. pct(cd(11119).triggers[1].b) .. "% of its damage into a burn over the next "
        .. sec(st(IGNITE).duration) .. " s.",
      "Critical Mass (needs a Fire spell): +" .. pct(cd(11115).mods[1].value) .. "% Fire crit chance, up to "
        .. n0(cd(11115).maxPicks) .. " picks.",
      "+" .. pct(fp.value) .. "% Fire damage per burn on the target, up to " .. n0(fp.each) .. " burns",
      "Impact: " .. pct(cd(11103).triggers[1].chance) .. "% of Fire spell hits stun for " .. sec(ab(IMPACT_STUN).stunTicks)
        .. " s.",
      "Living Bomb (node 7): every " .. sec(lb.cd) .. " s, a burn of " .. pct(st(LB_DOT).power) .. "% a second for "
        .. sec(st(LB_DOT).duration) .. " s on the nearest enemy without one; then the bomb explodes there for "
        .. pct(lbb.power) .. "% within " .. n0(lbb.radius) .. ", and the blast burns the enemies it hits for "
        .. burn(st(LB_SPREAD)) .. "% over " .. sec(st(LB_SPREAD).duration) .. " s.",
      "Frostfire Bolt (node 8, also a Frost card): " .. pct(ff.power) .. "% Fire and a " .. pct(ff.slowBp)
        .. "% chill, every " .. sec(ff.cd) .. " s.",
      -- Frost.
      "Frost Blast: " .. pct(fbs.power) .. "% and the same chill, every " .. sec(fbs.cd) .. " s.",
      "Ice Lance: " .. pct(il.power) .. "%, every " .. sec(il.cd) .. " s, at a Frozen enemy first; x"
        .. n0((BP + il.vsBp) / BP) .. " against one.",
      "Cone of Cold: " .. pct(cone.power) .. "% on the nearest enemy and every enemy within " .. n0(cone.splash)
        .. " of it, a " .. pct(cone.slowBp) .. "% slow for " .. sec(cone.slowTicks) .. " s, every " .. sec(cone.cd) .. " s.",
      "Blizzard: every " .. sec(bl.cd) .. " s, dropped on the thickest pack within " .. n0(bl.range) .. ": "
        .. pct(blp.power) .. "% and a " .. pct(blp.slowBp) .. "% chill within " .. n0(blp.radius)
        .. " each second for " .. pulses(blp, ward(7608)) .. " s.",
      "Frost Nova: a " .. sec(nova.stunTicks) .. " s freeze within " .. n0(nova.radius) .. ", every " .. sec(nova.cd)
        .. " s.",
      "Frostbite: " .. pct(cd(11071).triggers[1].chance) .. "% of chill hits freeze for " .. sec(ab(FROSTBITE).stunTicks)
        .. " s.",
      "+" .. pct(cd(11170).mods[1].value) .. "% crit chance against Frozen enemies.",
      pct(cd(400647).triggers[1].chance) .. "% of chill hits grant " .. WORDS[bf(FOF_BUFF).charges]
        .. " Ice Lances, within " .. sec(bf(FOF_BUFF).duration) .. " s, that treat their target as Frozen.",
      "adds a stack (up to " .. n0(st(WINTERS_CHILL).stackCap) .. ", for " .. sec(st(WINTERS_CHILL).duration)
        .. " s); Cone of Cold deals +" .. pct(wc.value) .. "% per stack on its target and clears them.",
      "Frozen Orb (node 13): every " .. sec(ab(7067).cd) .. " s, an orb that chases the nearest enemy for "
        .. sec(orb.life) .. " s, pulsing " .. pct(op.power) .. "% and a " .. pct(op.slowBp) .. "% chill within "
        .. n0(op.radius) .. " each second.",
      "Cold Snap (node 14): every " .. sec(ab(COLD_SNAP).cd) .. " s, every Frost spell on cooldown is ready.",
      -- Tree.
      "Node 4, Improved Counterspell: Counterspell every " .. sec(hasted(cs.cd, node(4).mods[1].value)) .. " s, and a "
        .. sec(ab(CS_STUN).stunTicks) .. " s stun on the caster it counters.",
      "Node 5 lengthens Arcane Power to " .. sec(longer(ap.duration, node(5).mods[1].value)) .. " s",
      "Node 10, Combustion+: +" .. pct(bf(7460).mods[1].value) .. "% Fire damage while Combustion lasts",
      "Node 9, Improved Fire Blast: range " .. n0(fbl.range + node(9).mods[1].value) .. ", every "
        .. sec(hasted(fbl.cd, node(9).mods[2].value)) .. " s.",
      "Node 12, Ring of Frost+: every " .. sec(hasted(ab(7003).cd, node(12).mods[1].value)) .. " s, radius "
        .. n0(longer(rp.radius, node(12).mods[2].value)) .. ".",
      "Node 14, Cold Snap: besides its card, Blizzard's storm lasts " .. sec(longer(bliz.duration, node(14).mods[1].value)) .. " s",
      "Node 15, Blizzard+: the storm's final freeze lasts "
        .. sec(longer(ab(BLIZZ_FREEZE).stunTicks, node(15).mods[1].value)) .. " s.",
      -- Departures.
      "**Ring of Frost** holds at most " .. n0(rp.cap) .. " enemies a pulse",
      "flying " .. n0(orb.speed * orb.life / SUB) .. " units in " .. sec(orb.life) .. " s",
      "come back every " .. sec(ab(7052).cd) .. " s, Fire Ward's and Ice Barrier's cooldown",
    }
    eq(ab(7072).cd, ab(7052).cd, "Ice Barrier's cooldown is Fire Ward's")
    for _, p in ipairs(phrases) do check(page:find(p, 1, true), "mage.md says: " .. p) end
  end },

  { "docs/classes/mage.md states the numbers the card strings leave out as the data has them", function()
    local c = ns.Content.sets.MAGE
    local function ab(id) return find(c.abilities, id) end
    local page = T.readFile(T.root .. "/docs/classes/mage.md"):gsub("%s+", " ")
    local feel = T.classFile("MAGE").options.feel
    local sh, ex, cs, ring, rp = ab(SHOOT), ab(EXPLOSION), ab(COUNTERSPELL), ab(7003), ab(RING_PULSE)
    local ms, chill = ab(MISSILES), ab(ARMOR_CHILL)
    local shield = find(c.buffs, MS_BUFF).shieldBp
    local charges = find(c.counters, CHARGES)
    local R = ns.Content.roster
    local scale = R.waves[1].scale
    local function waveHp(e)
      local w = run()
      return w.ent.maxHp[World.spawnEnemy(w, e, 0, nil, scale)]
    end
    local exHit = math.floor(c.unit * ex.power / BP)
    -- Where the roster's bolts and heals start.
    local from, to = 1000, 0
    for _, e in ipairs(c.enemies) do
      if e.castKind == D.CAST_BOLT or e.castKind == D.CAST_HEAL then
        from, to = math.min(from, e.castFrom), math.max(to, e.castFrom)
      end
    end
    local root
    for _, n in ipairs(c.tree) do if n.placeable == 1 then root = n.id end end
    local phrases = {
      "Unit " .. n0(c.unit) .. ": one rank-1 Shoot. Four spell slots.",
      "Tower " .. n0(c.tower.hp) .. " health, Armor " .. n0(c.tower.armor) .. ": cloth",
      "the kit card 5019: " .. pct(sh.power) .. "% Physical at the nearest enemy within " .. n0(sh.range) .. " every "
        .. sec(sh.cd) .. " s",
      "With no enemy within " .. n0(sh.range) .. ", no attack fires",
      "Arcane Explosion for one within " .. n0(ex.radius),
      "the kit card 1449, owned from the start: " .. pct(ex.power) .. "% Arcane to every enemy within " .. n0(ex.radius)
        .. " of the tower every " .. sec(ex.cd) .. " s",
      "kills a wave-1 forager (" .. n0(waveHp(SWARMER)) .. " health at +1) at once: " .. n0(exHit) .. ".",
      "A wave-1 skeleton (" .. n0(waveHp(SKELETON)) .. " health, Armor " .. n0(R.enemies[SKELETON].armor) .. ") takes 33",
      "**Counterspell** is the interrupt: every " .. sec(cs.cd) .. " s, range " .. n0(cs.range) .. ", a "
        .. sec(cs.lockTicks) .. " s lockout and no damage",
      "(from " .. n0(from) .. " to " .. n0(to) .. " out) are in reach",
      "opened by the root node " .. n0(root) .. ": a ring of radius " .. n0(rp.radius) .. " at a clicked point within "
        .. n0(ring.range) .. ", for " .. sec(find(c.wards, 7601).life) .. " s, every " .. sec(ring.cd) .. " s",
      "a counter of 0 to " .. n0(charges.cap) .. ": +" .. pct(c.tower.mods[1].value) .. "% Arcane damage each",
      "They empty " .. sec(charges.decay) .. " s after the gain",
      "melee hits on the tower chill the attacker by " .. pct(chill.slowBp) .. "% and slow its attacks by "
        .. pct(chill.atkSlowBp) .. "%, for " .. sec(chill.slowTicks) .. " s",
      "a shield of " .. pct(shield) .. "% of the tower's health (" .. n0(c.tower.hp * shield / BP) .. " at "
        .. n0(c.tower.hp) .. ") every " .. sec(ab(7026).cd) .. " s",
      "four more missiles 1 s apart, each of " .. pct(ms.power) .. "% on its own nearest target, every " .. sec(ms.cd)
        .. " s",
      "Arcane " .. n0(feel[1].farDeaths) .. "%, Fire " .. n0(feel[2].farDeaths) .. "%, Frost " .. n0(feel[3].farDeaths)
        .. "%",
      "the random picker wins at most " .. n0(T.randomGate(T.classFile("MAGE").options))
        .. " of the first 60 (`randomGate`)",
      "the tower's " .. n0(c.tower.hp) .. " health against the end boss's damage",
      "It deals " .. pct(ex.power) .. "% within " .. n0(ex.radius) .. " every " .. sec(ex.cd) .. " s",
      "Each missile deals " .. pct(ms.power) .. "%",
      "Counterspell** reaches " .. n0(cs.range),
      "Frostbolt: " .. pct(ab(FROSTBOLT).power) .. "% and a " .. pct(ab(FROSTBOLT).slowBp) .. "% chill for "
        .. sec(ab(FROSTBOLT).slowTicks) .. " s, every " .. sec(ab(FROSTBOLT).cd) .. " s",
    }
    for _, p in ipairs(phrases) do check(page:find(p, 1, true), "mage.md says: " .. p) end
    -- The Mage's row of docs/classes.md: its tower and its unit.
    local row = ("| Mage | cloth | %s / %s | Arcane, Fire, Frost | %s (one rank-1 Shoot) |"):format(n0(c.tower.hp),
      n0(c.tower.armor), n0(c.unit))
    check(T.readFile(T.root .. "/docs/classes.md"):find(row, 1, true), "docs/classes.md says: " .. row)
    -- A number the page states twice is held at each place.
    local function every(pattern, want, what)
      local n = 0
      for got in page:gmatch(pattern) do
        n = n + 1
        eq(got, want, what .. ", mention " .. n)
      end
      check(n >= 1, what .. ": not on the page")
    end
    every("Tower (%d+) health", n0(c.tower.hp), "the tower's health")
    every("tower's (%d+) health", n0(c.tower.hp), "the tower's health")
    every("(%d+)%% within 24 every 3 s", pct(ex.power), "Arcane Explosion's power")
    every("of (%d+)%% on its own nearest target", pct(ms.power), "a missile's power")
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
    -- Node-owned: the tough runs own only their ultimate's node. The
    -- class tests cover it.
    untouched = {
      ["buff:7460"] = "Combustion+'s Fire damage (node 10)",
    },
    support = { 1463, 543, 11426 },
    families = { "arcane", "fire", "frost" },
    -- Every family is ranged: Shoot reaches 60 and kills on the approach,
    -- but on the roster every enemy walks to the tower and Arcane
    -- Explosion, the kit's ring clear, kills at the ring, so most bodies
    -- die within 28. Each family's far-death limit sits under its share
    -- on 20 seeds (i = 1-20): Arcane 29.6%, Fire 38.5%, Frost 39.7%.
    feel = {
      [1] = { role = "ranged", farDeaths = 24 },
      [2] = { role = "ranged", farDeaths = 30 },
      [3] = { role = "ranged", farDeaths = 29 },
    },
  },
  tests = tests,
}
