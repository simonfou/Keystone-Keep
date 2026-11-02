-- The Mage's tests: options for the generic class tests, its own tests,
-- and the cards and nodes that wait for an engine feature. See
-- docs/classes.md and docs/classes/mage.md.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local World, Mods, Draft = Sim.World, Sim.Mods, Sim.Draft
local eq, check, own = T.eq, T.check, T.own

local SUB = World.SUB
-- Ability, buff and counter ids of Content/Mage.lua.
local SHOOT, COUNTERSPELL, RING_PULSE = 7001, 7002, 7004
local STORM_PULSE, BLIZZ_FREEZE, CS_STUN = 7008, 7009, 7010
local MISSILES, ARCANE_BLAST = 7020, 7021
local FIREBALL, PYROBLAST, FIRE_BLAST = 7040, 7041, 7042
local FROSTBOLT, FROST_BLAST, ICE_LANCE, FROST_NOVA = 7060, 7061, 7062, 7063
local FROSTBITE, ARMOR_CHILL, COLD_SNAP = 7065, 7066, 7069
local CHARGES = 7501
local K_RING = 7802
-- Pyroblast's tags.
local PYRO_TAGS = D.TAG_SPELL + 262144 + 32768
-- Roster spec indices, in the shared roster's order.
local SWARMER, BRUISER, CASTER = 1, 3, 5

-- The cards and tree nodes left for later, each with the feature it waits
-- for. Their strings come with them.
local pending = {
  cards = {
    { 400610, "Arcane Barrage", "counter costs and counter-scaled jumps (costs, counter rules)" },
    { 11213, "Clearcasting", "a reset of the row that cast (reset modes)" },
    { 12043, "Presence of Mind", "a reset of the longest cooldown (reset modes)" },
    { 6057, "Wand Expertise", "a reset of the cooldown with the most time left (reset modes)" },
    { 1463, "Mana Shield", "shields on the tower (shields)" },
    { 400624, "Heating Up", "counter rules and spend, cooldown cuts (costs, EFF_CUT)" },
    { 11119, "Ignite", "the event amount and status pools (event amount, EFF_POOL)" },
    { 2948, "Scorch", "status stacks (status stacks)" },
    { 2120, "Flamestrike", "dropped wards (ACT_DROP)" },
    { 400613, "Living Bomb", "a delayed action at the target (EFF_LATER_AT)" },
    { 11124, "Fire Power", "mark modifiers (mark modifiers)" },
    { 543, "Fire Ward", "shields and reflection (shields, EFF_REFLECT)" },
    { 10, "Blizzard", "dropped wards (ACT_DROP)" },
    { 11170, "Shatter", "mark modifiers on the frozen mark (mark modifiers, stun kinds)" },
    { 400647, "Fingers of Frost", "hits that treat a target as frozen (hit modifiers)" },
    { 11180, "Winter's Chill", "status stacks (status stacks)" },
    { 11426, "Ice Barrier", "shields and the frozen mark (shields, stun kinds)" },
  },
  -- Nodes 3 and 7 open a pending card; node 15 lengthens a freeze.
  nodes = {
    { 3, "Presence of Mind", "its card (reset modes)" },
    { 7, "Living Bomb", "its card (EFF_LATER_AT)" },
    { 15, "Blizzard+", "duration modifiers on control (control duration)" },
  },
  -- The kit's parts that wait: the charges' damage, their fade and hold.
  kit = {
    { "Arcane Charges", "+15% Arcane damage per charge, a fade from the first gain, held by Arcane Power"
      .. " (counter-scaled modifiers, counter rules)" },
    { "Frozen", "every freeze is a stun until the frozen stun kind (stun kinds)" },
    { "Ward slot", "Mana Shield, Fire Ward and Ice Barrier (shields)" },
  },
}

-- The Mage with a tower that does not fall, no crits, no point cap and
-- one far-off spawn: the board holds only the enemies a test parks.
local function quiet()
  local c = T.deepCopy(ns.Content.sets.MAGE)
  c.tower.hp = 2000000
  c.rules.rareDraft, c.rules.pointsPerLevel = nil, nil
  c.tower.mods = { { stat = D.M_CRIT, value = -500 } }
  c.waves = { { at = 0, groups = { { enemy = ns.Content.shared.kinds.SWARMER, count = 1, every = 1,
    delay = 100000 } } } }
  return c
end
ns.Content.sets.MAGE_QUIET = quiet()

local function run(nodes, ult)
  return Sim.newRun({ seed = 7, keystone = 1, class = "MAGE_QUIET", nodes = nodes, ult = ult })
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

-- Over 4000 ticks against one parked enemy with the cards ids: the shots
-- of ability lead and of ability extra.
local function shotCounts(class, ids, lead, extra)
  local w = Sim.newRun({ seed = 7, keystone = 1, class = class })
  own(w, 5143)
  for _, id in ipairs(ids) do own(w, id) end
  park(w, SWARMER, 0, 40)
  local n, m = 0, 0
  playTo(w, 4000, function(kind, a, b, x, y, v)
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

local tests = {
  { "Arcane Missiles fires five missiles 10 ticks apart, each on its own target", function()
    local w = run()
    own(w, 5143)
    park(w, SWARMER, 0, 40)
    eq(firings(w, 130, MISSILES), "0 10 20 30 40 60 70 80 90 100 120", "a cast and four later missiles")
  end },

  { "Arcane Charges: one per Arcane Blast hit up to 4, gone 300 ticks after the last; Arcane Power fills them",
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
      -- No more hits: the charges fade 300 ticks after the last gain.
      Sim.Effect.damage(w, w.towerSlot, s, w.ent.hp[s], 0)
      playTo(w, 459)
      eq(w.ctr.value[ctr], 4, "held until 300 ticks after the gain at 160")
      playTo(w, 461)
      eq(w.ctr.value[ctr], 0, "then gone")

      local ap = run(1, 1)
      own(ap, 5143)
      park(ap, SWARMER, 0, 40)
      Sim.queueInput(ap, "ult")
      playTo(ap, 1)
      eq(ap.ctr.value[ap.spec.counterIndex[CHARGES]], 4, "Arcane Power fills the charges")
    end },

  { "the Armor slot: Frost Armor chills melee attackers, Mage Armor replaces it and hastens Arcane spells", function()
    local w = run()
    own(w, 5143)
    own(w, 168)
    local s = park(w, BRUISER, 0, 20)
    local chills = 0
    playTo(w, 400, function(kind, a, b, x, y, v)
      if kind == "shot" and v == ARMOR_CHILL then chills = chills + 1 end
    end)
    check(chills > 0, "Frost Armor answers the bruiser's hits")
    eq(w.ent.slowBp[s], 3000, "a 30% slow")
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

  { "Ice Lance seeks a stunned enemy and deals three times its damage to it", function()
    local w = run()
    own(w, 116)
    own(w, 1312002)
    park(w, SWARMER, 0, 30)
    local far = park(w, SWARMER, 0, 50)
    Sim.Effect.applyControl(w, far, 0, 0, 0, 100, 0)
    local farId = w.ent.id[far]
    local lance, hits = 0, {}
    playTo(w, 31, function(kind, a, b, x, y, v)
      if kind == "shot" and v == ICE_LANCE and b == farId then lance = lance + 1 end
      if kind == "hit" and b == farId then hits[#hits + 1] = (v - v % 2) / 2 end
    end)
    eq(lance, 2, "both Lances at the stunned enemy")
    -- 75% of 30 is 22, x3.
    eq(table.concat(hits, " "), "66 66", "x3 on the stunned enemy")
  end },

  { "Frost Nova waits for an enemy its freeze would take", function()
    local w = run()
    own(w, 122)
    local s = park(w, SWARMER, 0, 20)
    -- Stunned 100 phases from tick 0, then immune for 40.
    Sim.Effect.applyControl(w, s, 0, 0, 0, 100, 0)
    eq(w.ent.immuneUntil[s], 140, "immune until 140")
    -- Fired after the enemies act, it holds the next tick's phase.
    eq(firings(w, 200, FROST_NOVA), "139", "the Nova as soon as its freeze can take")
    eq(w.ent.stunUntil[s], 200, "frozen from phase 140")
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
      if kind == "control" and b == 3 and idOf[a] then stuns[a] = (stuns[a] or 0) + 1 end
    end)
    for id in pairs(idOf) do eq(stuns[id], 1, "enemy " .. id .. " frozen once") end
    for s in pairs(ids) do check(w.ent.slowUntil[s] > w.ent.stunUntil[s], "slowed past the freeze") end
  end },

  { "Blizzard pulses over the field each second for 8 s, then freezes it", function()
    local w = run(2 ^ 10, 11)
    own(w, 116)
    local s = park(w, SWARMER, 0, 50)
    Sim.queueInput(w, "ult")
    local id = w.ent.id[s]
    local pulses, freeze, hits = {}, {}, {}
    local storm = false
    playTo(w, 200, function(kind, a, b, x, y, v, t)
      if kind == "shot" or kind == "area" then storm = kind == "area" and b == STORM_PULSE end
      if kind == "area" and b == STORM_PULSE then pulses[#pulses + 1] = t end
      if kind == "area" and b == BLIZZ_FREEZE then freeze[#freeze + 1] = t end
      if kind == "hit" and b == id and storm then hits[#hits + 1] = (v - v % 2) / 2 end
    end)
    eq(table.concat(pulses, " "), "0 20 40 60 80 100 120 140", "8 pulses while the storm lasts")
    -- 85% of Frostbolt's rank-1 power (150% of 30) is 38.
    eq(table.concat(hits, " "), "38 38 38 38 38 38 38 38", "each pulse at 85% of Frostbolt")
    eq(table.concat(freeze, " "), "160", "the freeze when it ends")
    eq(w.ent.stunUntil[s], 241, "the field frozen 80 ticks from the next phase")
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

  { "Pyroblast: 920% and a burn of 25% every second for 6 s", function()
    local w = run()
    own(w, 11366)
    local s = park(w, SWARMER, 0, 40)
    local id = w.ent.id[s]
    -- A hit right after a shot is the shot's; any other is a burn tick.
    local shot, pyro, burns = nil, {}, {}
    playTo(w, 200, function(kind, a, b, x, y, v, t)
      if kind == "shot" then shot = v end
      if kind == "hit" and b == id then
        if shot == PYROBLAST then pyro[#pyro + 1] = (v - v % 2) / 2
        elseif not shot then burns[#burns + 1] = t .. ":" .. (v - v % 2) / 2 end
        shot = nil
      end
    end)
    eq(table.concat(pyro, " "), "276", "920% of 30")
    -- 25% of 30 is 7.
    eq(table.concat(burns, " "), "20:7 40:7 60:7 80:7 100:7 120:7", "six burn ticks")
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
        if kind == "control" and b == 3 and dist[a] then caught[#caught + 1] = dist[a] end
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

  { "Frostbite stuns on about 15% of chill hits; Missile Barrage resets Missiles on about 40% of Arcane Blasts",
    function()
      local n, m = shotCounts("MAGE_QUIET", { 1326053, 11071 }, FROST_BLAST, FROSTBITE)
      eq(n, 250, "250 Frost Blasts")
      check(m > 25 and m < 50, "Frostbite on 10-20% of them: " .. m)
      n, m = shotCounts("MAGE_BARRAGE", { 400574, 400588 }, ARCANE_BLAST, MISSILES)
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

  { "the pending cards are not in the set yet and have no strings; the stub nodes hold nothing", function()
    local keys = T.localeKeys()
    local spec = Sim.compile(ns.Content.sets.MAGE)
    for _, p in ipairs(pending.cards) do
      check(spec.cardIndex[p[1]] == nil, p[2] .. " is not in the set")
      check(keys["CARD_" .. p[1]] == nil, p[2] .. " has no strings")
    end
    for _, p in ipairs(pending.nodes) do
      local node
      for _, n in ipairs(ns.Content.sets.MAGE.tree) do
        if n.id == p[1] then node = n end
      end
      check(node, "node " .. p[1] .. " is in the tree")
      check(not node.abilities and not node.mods and not node.triggers, p[2] .. " holds nothing yet")
    end
  end },
}

return {
  options = {
    -- Frost Armor answers hits on the tower: retaliation.
    support = { 168 },
    families = { "arcane", "fire", "frost" },
  },
  tests = tests,
  pending = pending,
}
