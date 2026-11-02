local addonName, ns = ...

-- The Mage: its kit and its three families' cards, on the shared rules,
-- roster, waves and neutral cards (Content/Shared.lua). Distances are in
-- arena units, times in ticks (20 per second), powers in basis points of
-- the class unit (30, one rank-1 Shoot). Card ids are spell ids and icons
-- are file ids; card names and faces live in the locale table under
-- CARD_<id> and CARD_<id>_FACE, outside the hashed content.
-- Ids come from block 7 (7001-7999, docs/classes.md): abilities
-- 7001-7399, statuses 7400-7449, buffs 7450-7499, counters 7500-7549,
-- wards 7600-7699, pets 7700-7799, kinds 7800-7999.

local Content = ns.Content or {}
ns.Content = Content
local D = ns.Sim.Defs
local Shared = Content.shared

local SPELL, SWING, ULT, PLACE = D.TAG_SPELL, D.TAG_SWING, D.TAG_ULT, D.TAG_PLACE
-- Class-local tags, from Defs.TAG_LOCAL: the interrupt; chills (the slows
-- that roll Frostbite); Ice Lance; Pyroblast; Fire Blast; Frost spells (Cold
-- Snap's reset); Fire spells; the bolts that roll Missile Barrage; and the
-- three ultimates' own, for the nodes that raise them.
local INTERRUPT, CHILL, LANCE, PYRO = 4096, 8192, 16384, 32768
local FIREBLAST, FROSTSP, FIRESP, BARRAGE = 65536, 131072, 262144, 524288
local AP_T, COMB_T, BLIZZ_T = 1048576, 2097152, 4194304
-- Class-local marks: the burns of Fireball and Pyroblast.
local BURN = 1
local NEAREST = { filter = D.F_ANY, score = D.S_NEAREST }
local TOUGHEST = { filter = D.F_ANY, score = D.S_HPMAX }

-- Abilities: the kit and the parts of the ultimates.
local SHOOT, COUNTERSPELL, RING, RING_PULSE = 7001, 7002, 7003, 7004
local ULT_AP, ULT_COMB, ULT_BLIZZ = 7005, 7006, 7007
-- Abilities of tree nodes.
local STORM_PULSE, BLIZZ_FREEZE, CS_STUN = 7008, 7009, 7010
-- Arcane.
local MISSILES, ARCANE_BLAST, EXPLOSION, WRATH = 7020, 7021, 7022, 7023
-- Fire.
local FIREBALL, PYROBLAST, FIRE_BLAST, BLAST_WAVE, IMPACT_STUN, FROSTFIRE = 7040, 7041, 7042, 7043, 7044, 7045
-- Frost.
local FROSTBOLT, FROST_BLAST, ICE_LANCE, FROST_NOVA, CONE = 7060, 7061, 7062, 7063, 7064
local FROSTBITE, ARMOR_CHILL, ORB_SUMMON, ORB_PULSE, COLD_SNAP = 7065, 7066, 7067, 7068, 7069
-- Statuses, buffs, counters.
local FIREBALL_DOT, PYRO_DOT, RING_CAUGHT = 7401, 7402, 7403
local AP_BUFF, COMB_BUFF, BLIZZ_BUFF, SNAP_BUFF = 7451, 7452, 7453, 7454
local CHARGES = 7501
-- Wards and pets: the ring, then the two cards of the Armor slot.
local W_RING, W_FROST_ARMOR, W_MAGE_ARMOR = 7601, 7602, 7603
local P_ORB = 7701
-- Content kinds, one look each: the tower, the ring, the Armor slot's
-- wards (hidden) and the orb.
local K_TOWER, K_RING, K_FROST_ARMOR, K_MAGE_ARMOR, K_ORB = 7801, 7802, 7803, 7804, 7805
-- The Armor slot.
local ARMOR = D.EARTH

-- Cards, by spell id.
local C_MISSILES, C_FIREBALL, C_FROSTBOLT = 5143, 133, 116

local S, T = D.CARD_SPELL, D.CARD_TALENT
local UNCOMMON, RARE, EPIC = 2, 3, 4
local ARCANE, FIRE, FROST = 1, 2, 3

Content.mage = {
  rules = Shared.rules,
  unit = 30,
  tower = {
    kind = K_TOWER, x = 0, y = 0, radius = 8,
    hp = 1000, armor = 40,
    -- The base attack first: no enemy may outrange it.
    abilities = { SHOOT, COUNTERSPELL },
    -- The placeable and the ultimates come from the tree.
    placeable = RING,
    spellSlots = 4,
  },
  abilities = {
    -- The kit: Shoot, Counterspell, Ring of Frost and the ultimates.
    -- Shoot is a wand: Physical, so no school card boosts it.
    { id = SHOOT, act = D.ACT_STRIKE, cd = 10, range = 60, school = D.PHYSICAL, tags = SWING,
      power = 10000, sel = { NEAREST } },
    -- No damage and no Spell tag: no spell card reads or hastens it.
    { id = COUNTERSPELL, act = D.ACT_INTERRUPT, cd = 400, range = 60, lockTicks = 200, school = D.ARCANE,
      tags = INTERRUPT },
    { id = RING, act = D.ACT_PLACE, cd = 1200, range = 60, school = D.FROST, tags = PLACE, ward = W_RING },
    -- Each enemy inside is caught once for the ring's life: a 3 s freeze,
    -- then the slow for 4 s more; at most 10 a pulse.
    { id = RING_PULSE, act = D.ACT_AREA, cd = 5, radius = 14, cap = 10, school = D.FROST, tags = PLACE,
      status = RING_CAUGHT, stunTicks = 60, slowBp = 5000, slowTicks = 140,
      sel = { { filter = D.F_LACKS, param = RING_CAUGHT } } },
    { id = ULT_AP, act = D.ACT_BUFF, cd = 1, school = D.ARCANE, tags = SPELL + ULT, buff = AP_BUFF },
    { id = ULT_COMB, act = D.ACT_BUFF, cd = 1, school = D.FIRE, tags = SPELL + ULT, buff = COMB_BUFF },
    { id = ULT_BLIZZ, act = D.ACT_BUFF, cd = 1, school = D.FROST, tags = SPELL + ULT, buff = BLIZZ_BUFF },
    -- Blizzard's storm: a pulse over the field every second while its buff
    -- is up, at 85% of Frostbolt's rank; the freeze when the buff ends.
    { id = STORM_PULSE, act = D.ACT_FIELD, cd = 20, school = D.FROST, tags = SPELL + ULT + CHILL,
      power = 12750, rankOf = FROSTBOLT, slowBp = 5000, slowTicks = 30, needBuff = BLIZZ_BUFF },
    { id = BLIZZ_FREEZE, act = D.ACT_FIELD, passive = 1, cd = 1, school = D.FROST, tags = SPELL + ULT + BLIZZ_T,
      stunTicks = 80 },
    -- Improved Counterspell's stun on the caster it counters.
    { id = CS_STUN, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.ARCANE, stunTicks = 80,
      sel = { NEAREST } },

    -- Arcane. Missiles: the cast is the first missile, four more follow.
    { id = MISSILES, act = D.ACT_STRIKE, cd = 60, range = 60, school = D.ARCANE, tags = SPELL,
      power = 8500, sel = { NEAREST } },
    { id = ARCANE_BLAST, act = D.ACT_STRIKE, cd = 40, range = 60, school = D.ARCANE, tags = SPELL,
      power = 12500, sel = { NEAREST } },
    { id = EXPLOSION, act = D.ACT_AREA, cd = 40, radius = 24, school = D.ARCANE, tags = SPELL, power = 8500 },
    { id = WRATH, act = D.ACT_STRIKE, cd = 120, range = 60, school = D.ARCANE, tags = SPELL + BARRAGE,
      power = 67000, sel = { TOUGHEST } },

    -- Fire.
    { id = FIREBALL, act = D.ACT_STRIKE, cd = 40, range = 60, school = D.FIRE, tags = SPELL + FIRESP + BARRAGE,
      power = 18500, status = FIREBALL_DOT, sel = { NEAREST } },
    { id = PYROBLAST, act = D.ACT_STRIKE, cd = 200, range = 60, school = D.FIRE, tags = SPELL + FIRESP + PYRO,
      power = 92000, status = PYRO_DOT,
      sel = { { filter = D.F_ELITE, score = D.S_HPMAX }, TOUGHEST } },
    { id = FIRE_BLAST, act = D.ACT_STRIKE, cd = 120, range = 50, school = D.FIRE,
      tags = SPELL + FIRESP + FIREBLAST, power = 29000, sel = { NEAREST } },
    { id = BLAST_WAVE, act = D.ACT_AREA, cd = 200, radius = 24, school = D.FIRE, tags = SPELL + FIRESP,
      power = 29000, slowBp = 5000, slowTicks = 120 },
    { id = IMPACT_STUN, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.FIRE, stunTicks = 40,
      sel = { NEAREST } },
    -- Fire by school; its chill and Frost tags carry its Frost side.
    { id = FROSTFIRE, act = D.ACT_STRIKE, cd = 50, range = 60, school = D.FIRE,
      tags = SPELL + FIRESP + CHILL + FROSTSP + BARRAGE, power = 14000, slowBp = 4000, slowTicks = 180,
      sel = { NEAREST } },

    -- Frost.
    { id = FROSTBOLT, act = D.ACT_STRIKE, cd = 40, range = 60, school = D.FROST,
      tags = SPELL + CHILL + FROSTSP + BARRAGE, power = 15000, slowBp = 4000, slowTicks = 180, sel = { NEAREST } },
    { id = FROST_BLAST, act = D.ACT_STRIKE, cd = 16, range = 60, school = D.FROST,
      tags = SPELL + CHILL + FROSTSP + BARRAGE, power = 5000, slowBp = 4000, slowTicks = 180, sel = { NEAREST } },
    -- x3 on a stunned enemy, which it seeks first: every freeze is a stun.
    { id = ICE_LANCE, act = D.ACT_STRIKE, cd = 30, range = 60, school = D.FROST, tags = SPELL + LANCE + FROSTSP,
      power = 7500, vsMark = D.MARK_STUNNED, vsBp = 20000,
      sel = { { filter = D.F_MARK, score = D.S_NEAREST, param = D.MARK_STUNNED }, NEAREST } },
    -- Waits for an enemy the freeze would take, and spares the others.
    { id = FROST_NOVA, act = D.ACT_AREA, cd = 400, radius = 24, school = D.FROST, tags = SPELL + FROSTSP,
      stunTicks = 60, sel = { { filter = D.F_ANY, hold = 1 } } },
    { id = CONE, act = D.ACT_STRIKE, cd = 160, range = 60, school = D.FROST, tags = SPELL + CHILL + FROSTSP,
      power = 19000, splash = 16, splashBp = 10000, slowBp = 5000, slowTicks = 60, sel = { NEAREST } },
    { id = FROSTBITE, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.FROST, stunTicks = 40,
      sel = { NEAREST } },
    { id = ARMOR_CHILL, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.FROST,
      slowBp = 3000, slowTicks = 100, sel = { NEAREST } },
    { id = ORB_SUMMON, act = D.ACT_SUMMON, cd = 600, school = D.FROST, tags = SPELL + FROSTSP, pet = P_ORB,
      count = 1, petCap = 1 },
    { id = ORB_PULSE, act = D.ACT_AREA, cd = 20, delay = 20, radius = 12, school = D.FROST, tags = SPELL + CHILL,
      power = 8500, slowBp = 4000, slowTicks = 30 },
    { id = COLD_SNAP, act = D.ACT_BUFF, cd = 600, school = D.FROST, buff = SNAP_BUFF },
  },
  statuses = {
    { id = FIREBALL_DOT, period = 20, power = 1000, duration = 80, school = D.FIRE, mark = BURN },
    { id = PYRO_DOT, period = 20, power = 2500, duration = 120, school = D.FIRE, mark = BURN },
    -- The ring's catch: no damage; it outlasts the ring's last pulse.
    { id = RING_CAUGHT, duration = 205, school = D.FROST },
  },
  -- Then the shared buffs.
  buffs = Shared.join({
    { id = AP_BUFF, duration = 300, ultimate = 1, tags = AP_T,
      mods = { { stat = D.M_DAMAGE, tag = SPELL, value = 5000 } } },
    -- Every Fire hit crits; Pyroblast cools down four times as fast.
    { id = COMB_BUFF, duration = 240, ultimate = 1, tags = COMB_T,
      mods = { { stat = D.M_CRIT, school = D.FIRE, value = 10000 },
        { stat = D.M_HASTE, tag = PYRO, value = 30000 } } },
    { id = BLIZZ_BUFF, duration = 160, ultimate = 1, endAbility = BLIZZ_FREEZE },
    -- One tick: starting makes every Frost spell on cooldown ready.
    { id = SNAP_BUFF, duration = 1, cdTag = FROSTSP, cdTo = 100000 },
  }, Shared.buffs),
  counters = {
    { id = CHARGES, cap = 4, decay = 300 },
  },
  wards = {
    { id = W_RING, kind = K_RING, hpBp = 1000, life = 200, radius = 14, abilities = { RING_PULSE } },
    { id = W_FROST_ARMOR, kind = K_FROST_ARMOR, hpBp = 1000, elem = ARMOR, abilities = { ARMOR_CHILL },
      triggers = { { on = D.ON_HIT_TAKEN, effect = D.EFF_EXTRA, a = ARMOR_CHILL, b = 1, c = 10000 } } },
    -- -10% Arcane spell cooldowns: 11.11% more speed.
    { id = W_MAGE_ARMOR, kind = K_MAGE_ARMOR, hpBp = 1000, elem = ARMOR,
      mods = { { stat = D.M_HASTE, tag = SPELL, school = D.ARCANE, value = 1111 } } },
  },
  pets = {
    -- 90 units in 6 s, after the enemy nearest to it.
    { id = P_ORB, kind = K_ORB, hp = 1, speed = 192, reach = 1, life = 120, abilities = { ORB_PULSE } },
  },
  -- Then the neutral cards.
  cards = Shared.join({
    -- Shoot is the tower's own attack: the run owns its card from the
    -- start, for its Rank cards.
    { id = 5019, kind = S, kit = 1, icon = 132317, abilities = { SHOOT } },

    -- Arcane.
    { id = C_MISSILES, kind = S, family = ARCANE, starter = 1, icon = 136096, abilities = { MISSILES },
      triggers = {
        { on = D.ON_CAST, ability = MISSILES, noEcho = 1, effect = D.EFF_LATER, a = MISSILES, b = 10, c = 10000 },
        { on = D.ON_CAST, ability = MISSILES, noEcho = 1, effect = D.EFF_LATER, a = MISSILES, b = 20, c = 10000 },
        { on = D.ON_CAST, ability = MISSILES, noEcho = 1, effect = D.EFF_LATER, a = MISSILES, b = 30, c = 10000 },
        { on = D.ON_CAST, ability = MISSILES, noEcho = 1, effect = D.EFF_LATER, a = MISSILES, b = 40, c = 10000 },
      } },
    { id = 400574, kind = S, family = ARCANE, icon = 135735, abilities = { ARCANE_BLAST },
      triggers = { { on = D.ON_HIT, ability = ARCANE_BLAST, effect = D.EFF_COUNTER, a = CHARGES, b = 1 } } },
    -- A charge per three enemies hit, on average.
    { id = 1449, kind = S, family = ARCANE, icon = 136116, abilities = { EXPLOSION },
      triggers = { { on = D.ON_HIT, ability = EXPLOSION, chance = 3333, effect = D.EFF_COUNTER, a = CHARGES,
        b = 1 } } },
    { id = 400588, kind = T, family = ARCANE, rarity = UNCOMMON, icon = 236221, needsCard = C_MISSILES,
      triggers = {
        { on = D.ON_HIT, ability = ARCANE_BLAST, chance = 4000, effect = D.EFF_RESET, a = MISSILES },
        { on = D.ON_HIT, tag = BARRAGE, chance = 2000, effect = D.EFF_RESET, a = MISSILES },
      } },
    { id = 15058, kind = T, family = ARCANE, icon = 136222, maxPicks = 3,
      mods = { { stat = D.M_DAMAGE, tag = SPELL, value = 200 }, { stat = D.M_CRIT, tag = SPELL, value = 200 } } },
    { id = 6117, kind = S, family = ARCANE, icon = 135991, ward = W_MAGE_ARMOR, maxRank = 1 },
    -- Tree-gated: Arcane Wrath.
    { id = 1326079, kind = S, family = ARCANE, rarity = RARE, icon = 236222, node = 2, abilities = { WRATH } },

    -- Fire.
    { id = C_FIREBALL, kind = S, family = FIRE, starter = 1, icon = 135812, abilities = { FIREBALL } },
    { id = 11366, kind = S, family = FIRE, rarity = UNCOMMON, icon = 135808, abilities = { PYROBLAST } },
    { id = 2136, kind = S, family = FIRE, icon = 135807, abilities = { FIRE_BLAST } },
    { id = 11113, kind = S, family = FIRE, rarity = RARE, icon = 135903, abilities = { BLAST_WAVE } },
    { id = 11115, kind = T, family = FIRE, icon = 136115, maxPicks = 3,
      mods = { { stat = D.M_CRIT, school = D.FIRE, value = 400 } } },
    { id = 11103, kind = T, family = FIRE, rarity = UNCOMMON, icon = 135821, needs = FIRESP,
      abilities = { IMPACT_STUN },
      triggers = { { on = D.ON_HIT, tag = FIRESP, chance = 1000, effect = D.EFF_EXTRA, a = IMPACT_STUN, b = 1,
        c = 10000 } } },
    -- Tree-gated: Frostfire Bolt, in the Frost pool too.
    { id = 401502, kind = S, family = FIRE, family2 = FROST, rarity = RARE, icon = 236217, node = 8,
      abilities = { FROSTFIRE } },

    -- Frost.
    { id = C_FROSTBOLT, kind = S, family = FROST, starter = 1, icon = 135846, abilities = { FROSTBOLT } },
    { id = 1326053, kind = S, family = FROST, icon = 135989, abilities = { FROST_BLAST } },
    { id = 1312002, kind = S, family = FROST, icon = 135844, abilities = { ICE_LANCE } },
    { id = 122, kind = S, family = FROST, icon = 135848, abilities = { FROST_NOVA }, maxRank = 1 },
    { id = 120, kind = S, family = FROST, rarity = UNCOMMON, icon = 135852, abilities = { CONE } },
    { id = 11071, kind = T, family = FROST, rarity = UNCOMMON, icon = 135842, needs = CHILL,
      abilities = { FROSTBITE },
      triggers = { { on = D.ON_HIT, tag = CHILL, chance = 1500, effect = D.EFF_EXTRA, a = FROSTBITE, b = 1,
        c = 10000 } } },
    -- Answers melee hits on the tower: retaliation.
    { id = 168, kind = S, family = FROST, icon = 135843, ward = W_FROST_ARMOR, maxRank = 1 },
    -- Tree-gated: Frozen Orb, Cold Snap.
    { id = 440802, kind = S, family = FROST, rarity = EPIC, icon = 135851, node = 13, abilities = { ORB_SUMMON } },
    { id = 12472, kind = T, family = FROST, rarity = EPIC, icon = 135865, node = 14, abilities = { COLD_SNAP } },
  }, Shared.cards),
  -- The class tree: a branch per family, each opening with its ultimate,
  -- every node after the one before it; Ring of Frost after any ultimate.
  -- Nodes 2, 8, 13 and 14 open their cards for the draft. Nodes 3 and 7
  -- name cards not in the set yet and node 15 holds nothing yet: the three
  -- keep their cost and place, and give nothing until their content exists.
  tree = {
    -- Arcane Power fills the Arcane Charges.
    { id = 1, branch = ARCANE, cost = 1, icon = 136048, ultimate = ULT_AP,
      triggers = { { on = D.ON_CAST, ability = ULT_AP, effect = D.EFF_COUNTER, a = CHARGES, b = 4 } } },
    { id = 2, branch = ARCANE, cost = 2, icon = 236222, after = { 1 } },
    { id = 3, branch = ARCANE, cost = 2, icon = 136031, after = { 2 } },
    -- Improved Counterspell: every 15 s, and the caster is stunned 4 s.
    { id = 4, branch = ARCANE, cost = 3, icon = 135856, after = { 3 }, abilities = { CS_STUN },
      mods = { { stat = D.M_HASTE, tag = INTERRUPT, value = 3334 } },
      triggers = { { on = D.ON_CAST, ability = COUNTERSPELL, effect = D.EFF_EXTRA, a = CS_STUN, b = 1,
        c = 10000 } } },
    -- Arcane Power+: 20 s.
    { id = 5, branch = ARCANE, cost = 3, icon = 136048, after = { 4 },
      mods = { { stat = D.M_BUFF_DURATION, tag = AP_T, value = 3334 } } },
    { id = 6, branch = FIRE, cost = 1, icon = 135824, ultimate = ULT_COMB },
    { id = 7, branch = FIRE, cost = 2, icon = 236220, after = { 6 } },
    { id = 8, branch = FIRE, cost = 2, icon = 236217, after = { 7 } },
    -- Improved Fire Blast: range 65, every 5 s.
    { id = 9, branch = FIRE, cost = 3, icon = 135807, after = { 8 },
      mods = { { stat = D.M_RANGE, tag = FIREBLAST, value = 15 },
        { stat = D.M_HASTE, tag = FIREBLAST, value = 2000 } } },
    -- Combustion+: 16 s.
    { id = 10, branch = FIRE, cost = 3, icon = 135824, after = { 9 },
      mods = { { stat = D.M_BUFF_DURATION, tag = COMB_T, value = 3334 } } },
    -- Blizzard: the storm's pulses belong to the node.
    { id = 11, branch = FROST, cost = 1, icon = 135857, ultimate = ULT_BLIZZ,
      abilities = { STORM_PULSE, BLIZZ_FREEZE } },
    -- Ring of Frost+: every 45 s, radius 18.
    { id = 12, branch = FROST, cost = 2, icon = 136203, after = { 11 },
      mods = { { stat = D.M_HASTE, tag = PLACE, value = 3334 },
        { stat = D.M_RADIUS, tag = PLACE, value = 2858 } } },
    { id = 13, branch = FROST, cost = 2, icon = 135851, after = { 12 } },
    { id = 14, branch = FROST, cost = 3, icon = 135865, after = { 13 } },
    { id = 15, branch = FROST, cost = 3, icon = 135857, after = { 14 } },
    { id = 16, cost = 2, icon = 136203, placeable = 1, after = { 1, 6, 11 } },
  },
  keep = Content.keepNodes,
  enemies = Shared.enemies,
  waves = Shared.waves,
}

Content.sets = Content.sets or {}
Content.sets.MAGE = Content.mage

-- Presentation only, outside the hashed content. Sizes are radii in arena
-- units. The Armor slot's wards are states, not tokens on the board. Area
-- flashes are keyed by ability id.
Content.addVisuals("MAGE", {
  [K_TOWER] = { r = 160, g = 110, b = 240, size = 8 },
  [K_RING] = { r = 170, g = 220, b = 255, size = 14 },
  [K_FROST_ARMOR] = { r = 150, g = 200, b = 255, size = 2, hidden = true },
  [K_MAGE_ARMOR] = { r = 190, g = 130, b = 255, size = 2, hidden = true },
  [K_ORB] = { r = 140, g = 210, b = 255, size = 3 },
}, {
  [RING_PULSE] = { r = 170, g = 220, b = 255 },
  [STORM_PULSE] = { r = 150, g = 200, b = 255 },
  [BLIZZ_FREEZE] = { r = 200, g = 235, b = 255 },
  [EXPLOSION] = { r = 200, g = 120, b = 255 },
  [BLAST_WAVE] = { r = 255, g = 120, b = 30 },
  [FROST_NOVA] = { r = 190, g = 230, b = 255 },
  [ORB_PULSE] = { r = 140, g = 210, b = 255 },
})
