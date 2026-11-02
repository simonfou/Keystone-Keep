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
local FIREBALL, FROSTBOLT, ICE_LANCE, FROST_NOVA, ARMOR_CHILL, COLD_SNAP = 7040, 7060, 7062, 7063, 7066, 7069
local CHARGES = 7501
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
    local pulses, freeze = {}, {}
    playTo(w, 200, function(kind, a, b, x, y, v, t)
      if kind == "area" and b == STORM_PULSE then pulses[#pulses + 1] = t end
      if kind == "area" and b == BLIZZ_FREEZE then freeze[#freeze + 1] = t end
    end)
    eq(table.concat(pulses, " "), "0 20 40 60 80 100 120 140", "8 pulses while the storm lasts")
    eq(table.concat(freeze, " "), "160", "the freeze when it ends")
    check(w.ent.stunUntil[s] > 160, "the field is frozen")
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
