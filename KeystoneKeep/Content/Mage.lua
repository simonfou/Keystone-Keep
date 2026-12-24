local addonName, ns = ...

-- The Mage: its kit and its three families' cards, on the shared neutral
-- cards (Content/Shared.lua) and the roster of the murlocs, the Scourge,
-- the Defias, the gnolls and kobolds, the ogres and the demons, two
-- families a run, with its rules and waves (Content/Roster.lua), every
-- enemy of which ends in contact with the tower. Distances are in arena
-- units, times in ticks (20 per second), powers in basis points of the
-- class unit (30, one rank-1 Shoot). Card ids are spell ids and icons are
-- file ids; card names and faces live in the locale table under CARD_<id>
-- and CARD_<id>_FACE, outside the hashed content. Ids come from block 7
-- (7001-7999, docs/classes.md): abilities 7001-7399, statuses 7400-7449,
-- buffs 7450-7499, counters 7500-7549, wards 7600-7699, pets 7700-7799,
-- kinds 7800-7999.

local Content = ns.Content or {}
ns.Content = Content
local D = ns.Sim.Defs
local Shared = Content.shared

local SPELL, SWING, ULT, PLACE = D.TAG_SPELL, D.TAG_SWING, D.TAG_ULT, D.TAG_PLACE
-- Class-local tags, from Defs.TAG_LOCAL: the interrupt; chills (the slows
-- that roll Frostbite and Fingers of Frost); Ice Lance; Pyroblast; Fire
-- Blast; Frost spells (Cold Snap's reset); Fire spells; the bolts that roll
-- Missile Barrage; the three ultimates' own, for the nodes that raise
-- them; the crits that heat Pyroblast up; Cone of Cold (Winter's Chill);
-- the tower's own spell casts, the rows Clearcasting, Presence of Mind and
-- Wand Expertise make ready (never a pulse of a ground spell, the orb or
-- the storm).
local INTERRUPT, CHILL, LANCE, PYRO = 4096, 8192, 16384, 32768
local FIREBLAST, FROSTSP, FIRESP, BARRAGE = 65536, 131072, 262144, 524288
local AP_T, COMB_T, BLIZZ_T = 1048576, 2097152, 4194304
local HEAT, CONE_T, CAST = 8388608, 16777216, 33554432
-- Read by the draft alone, so that a card that acts only through another
-- is offered once the run owns it: the freezes that last the run (Shatter);
-- the hits that add Winter's Chill; the burns (Fire Power).
local FREEZE_T, WCS_T, BURN_T = 67108864, 134217728, 268435456
-- Class-local marks: the burns (Fire Power counts them); Winter's Chill.
local BURN, WCM = 1, 2
local FROZEN = D.MARK_FROZEN
local NEAREST = { filter = D.F_ANY, score = D.S_NEAREST }
local TOUGHEST = { filter = D.F_ANY, score = D.S_HPMAX }
local DENSEST = { filter = D.F_ANY, score = D.S_DENSE }

-- Abilities: the kit and the parts of the ultimates.
local SHOOT, COUNTERSPELL, RING, RING_PULSE = 7001, 7002, 7003, 7004
local ULT_AP, ULT_COMB, ULT_BLIZZ = 7005, 7006, 7007
-- Abilities of tree nodes.
local STORM_PULSE, BLIZZ_FREEZE, CS_STUN = 7008, 7009, 7010
-- Arcane.
local MISSILES, ARCANE_BLAST, EXPLOSION, WRATH = 7020, 7021, 7022, 7023
local ARCANE_BARRAGE, PRESENCE, MS_CAST, MS_BURST = 7024, 7025, 7026, 7027
-- Fire.
local FIREBALL, PYROBLAST, FIRE_BLAST, BLAST_WAVE, IMPACT_STUN, FROSTFIRE = 7040, 7041, 7042, 7043, 7044, 7045
local SCORCH, FLAMESTRIKE, FS_BURST, FS_BURN = 7046, 7047, 7048, 7049
local LIVING_BOMB, LB_BLAST, FW_CAST = 7050, 7051, 7052
-- Frost.
local FROSTBOLT, FROST_BLAST, ICE_LANCE, FROST_NOVA, CONE = 7060, 7061, 7062, 7063, 7064
local FROSTBITE, ARMOR_CHILL, ORB_SUMMON, ORB_PULSE, COLD_SNAP = 7065, 7066, 7067, 7068, 7069
local BLIZZARD, BLIZZ_PULSE, IB_CAST, IB_NOVA = 7070, 7071, 7072, 7073
-- Statuses, buffs, counters.
local FIREBALL_DOT, PYRO_DOT, RING_CAUGHT, IGNITE = 7401, 7402, 7403, 7404
local FIRE_VULN, LB_DOT, LB_SPREAD, WINTERS_CHILL = 7405, 7406, 7407, 7408
local AP_BUFF, COMB_BUFF, BLIZZ_BUFF, SNAP_BUFF, POM_BUFF = 7451, 7452, 7453, 7454, 7455
local FOF_BUFF, MS_BUFF, FW_BUFF, IB_BUFF = 7456, 7457, 7458, 7459
local COMBP_BUFF = 7460
local CHARGES, HEAT_C, MS_STORE = 7501, 7502, 7503
-- Wards and pets: the ring; the Armor slot's two cards; the Ward slot's
-- three; the two ground spells.
local W_RING, W_FROST_ARMOR, W_MAGE_ARMOR = 7601, 7602, 7603
local W_MANA_SHIELD, W_FIRE_WARD, W_ICE_BARRIER = 7604, 7605, 7606
local W_FLAMESTRIKE, W_BLIZZARD = 7607, 7608
local P_ORB = 7701
-- Content kinds, one look each: the tower, the ring, the slots' wards
-- (hidden), the orb and the two ground spells.
local K_TOWER, K_RING, K_FROST_ARMOR, K_MAGE_ARMOR, K_ORB = 7801, 7802, 7803, 7804, 7805
local K_MANA_SHIELD, K_FIRE_WARD, K_ICE_BARRIER, K_FLAMESTRIKE, K_BLIZZARD = 7806, 7807, 7808, 7809, 7810
-- The Armor slot and the Ward slot.
local ARMOR, WARD = D.EARTH, D.WATER

-- Cards, by spell id.
local C_MISSILES, C_FIREBALL, C_FROSTBOLT = 5143, 133, 116
local C_PYROBLAST, C_CONE, C_LANCE = 11366, 120, 1312002

local S, T = D.CARD_SPELL, D.CARD_TALENT
local UNCOMMON, RARE, EPIC = 2, 3, 4
local ARCANE, FIRE, FROST = 1, 2, 3

Content.mage = {
  rules = Content.roster.rules,
  unit = 30,
  tower = {
    kind = K_TOWER, x = 0, y = 0, radius = 8,
    -- Cloth: the least Armor. The health is sized to stand in the swarm
    -- that every roster enemy brings to the ring, where each hit costs at
    -- least 1 health and a Skip heals nothing.
    hp = 887, armor = 20,
    -- Shoot first, the base attack, which reaches every enemy on its way
    -- in. Arcane Explosion, a spell every Mage learns, is the kit's ring
    -- clear.
    abilities = { SHOOT, COUNTERSPELL, EXPLOSION },
    -- The placeable and the ultimates come from the tree.
    placeable = RING,
    spellSlots = 4,
    -- The Armor slot starts with Frost Armor, the armor every Mage wears.
    totems = { W_FROST_ARMOR },
    -- +15% Arcane damage per Arcane Charge.
    mods = { { stat = D.M_DAMAGE, school = D.ARCANE, value = 1500, ctr = CHARGES } },
  },
  abilities = {
    -- The kit: Shoot, Counterspell, Arcane Explosion, Ring of Frost and
    -- the ultimates.
    -- Shoot is a wand: Physical, so no school card boosts it.
    { id = SHOOT, act = D.ACT_STRIKE, cd = 10, range = 60, school = D.PHYSICAL, tags = SWING,
      power = 10000, sel = { NEAREST } },
    -- No damage and no Spell tag: no spell card reads or hastens it. Its
    -- reach covers every cast the roster starts on its way in.
    { id = COUNTERSPELL, act = D.ACT_INTERRUPT, cd = 400, range = 60, lockTicks = 200, school = D.ARCANE,
      tags = INTERRUPT },
    { id = RING, act = D.ACT_PLACE, cd = 1200, range = 60, school = D.FROST, tags = PLACE + FREEZE_T, ward = W_RING },
    -- Each enemy inside is caught once for the ring's life: a 3 s freeze,
    -- then the slow for 4 s more; at most 10 a pulse.
    { id = RING_PULSE, act = D.ACT_AREA, cd = 5, radius = 14, cap = 10, school = D.FROST, tags = PLACE,
      status = RING_CAUGHT, stunTicks = 60, freeze = 1, slowBp = 5000, slowTicks = 140,
      sel = { { filter = D.F_LACKS, param = RING_CAUGHT } } },
    { id = ULT_AP, act = D.ACT_BUFF, cd = 1, school = D.ARCANE, tags = SPELL + ULT, buff = AP_BUFF },
    { id = ULT_COMB, act = D.ACT_BUFF, cd = 1, school = D.FIRE, tags = SPELL + ULT, buff = COMB_BUFF },
    { id = ULT_BLIZZ, act = D.ACT_BUFF, cd = 1, school = D.FROST, tags = SPELL + ULT + FREEZE_T, buff = BLIZZ_BUFF },
    -- Blizzard's storm: a pulse over the field every second while its buff
    -- is up, at 85% of Frostbolt's rank; the freeze when the buff ends.
    { id = STORM_PULSE, act = D.ACT_FIELD, cd = 20, school = D.FROST, tags = SPELL + ULT + CHILL,
      power = 14875, rankOf = FROSTBOLT, slowBp = 5000, slowTicks = 30, needBuff = BLIZZ_BUFF },
    { id = BLIZZ_FREEZE, act = D.ACT_FIELD, passive = 1, cd = 1, school = D.FROST, tags = SPELL + ULT + BLIZZ_T,
      stunTicks = 80, freeze = 1 },
    -- Improved Counterspell's stun on the caster it counters.
    { id = CS_STUN, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.ARCANE, stunTicks = 80,
      sel = { NEAREST } },

    -- Arcane. Missiles: the cast is the first missile, four more follow,
    -- one a second.
    { id = MISSILES, act = D.ACT_STRIKE, cd = 100, range = 60, school = D.ARCANE, tags = SPELL + CAST,
      power = 4000, sel = { NEAREST } },
    { id = ARCANE_BLAST, act = D.ACT_STRIKE, cd = 40, range = 60, school = D.ARCANE, tags = SPELL + CAST,
      power = 12500, sel = { NEAREST } },
    -- Arcane Explosion, the ring clear: every enemy within 24 of the
    -- tower, the whole contact ring, every 3 s. A rank-1 hit kills a
    -- forager or a rat of the first waves.
    { id = EXPLOSION, act = D.ACT_AREA, cd = 60, radius = 24, school = D.ARCANE, tags = SPELL + CAST,
      power = 14000 },
    { id = WRATH, act = D.ACT_STRIKE, cd = 120, range = 60, school = D.ARCANE, tags = SPELL + CAST + BARRAGE,
      power = 80000, sel = { TOUGHEST } },
    -- One more target per charge it spends; late, so the spells that read
    -- the charges in the same tick fire first.
    { id = ARCANE_BARRAGE, act = D.ACT_CHAIN, cd = 120, range = 60, school = D.ARCANE, tags = SPELL + CAST,
      power = 16500, jumps = 1, jumpRange = 20, jumpCtr = CHARGES, ctr = CHARGES, spendAll = 1, prio = 12,
      sel = { NEAREST } },
    { id = PRESENCE, act = D.ACT_BUFF, cd = 300, school = D.ARCANE, buff = POM_BUFF },
    -- The Ward slot's Mana Shield: a shield of 15% of the tower's health
    -- every 30 s; its break bursts around the tower, adding what it absorbed.
    -- Each shield waits while one of the other two holds, so a card that
    -- replaces another in the slot never stacks its shield on the old one.
    { id = MS_CAST, act = D.ACT_BUFF, cd = 600, school = D.ARCANE, buff = MS_BUFF, noBuff = FW_BUFF,
      noBuff2 = IB_BUFF },
    { id = MS_BURST, act = D.ACT_AREA, passive = 1, cd = 1, radius = 24, school = D.ARCANE, tags = SPELL,
      power = 25000, addCounter = MS_STORE },

    -- Fire.
    { id = FIREBALL, act = D.ACT_STRIKE, cd = 40, range = 60, school = D.FIRE,
      tags = SPELL + CAST + FIRESP + BARRAGE + HEAT + BURN_T, power = 18500, status = FIREBALL_DOT, sel = { NEAREST } },
    { id = PYROBLAST, act = D.ACT_STRIKE, cd = 160, range = 60, school = D.FIRE,
      tags = SPELL + CAST + FIRESP + PYRO + BURN_T, power = 110000, status = PYRO_DOT,
      sel = { { filter = D.F_ELITE, score = D.S_HPMAX }, TOUGHEST } },
    { id = FIRE_BLAST, act = D.ACT_STRIKE, cd = 120, range = 50, school = D.FIRE,
      tags = SPELL + CAST + FIRESP + FIREBLAST, power = 29000, sel = { NEAREST } },
    { id = SCORCH, act = D.ACT_STRIKE, cd = 30, range = 60, school = D.FIRE,
      tags = SPELL + CAST + FIRESP + HEAT, power = 10000, status = FIRE_VULN, sel = { NEAREST } },
    -- Dropped on the thickest pack: a blast once, then the ground burns
    -- every second for 8 s.
    { id = FLAMESTRIKE, act = D.ACT_DROP, cd = 200, range = 60, school = D.FIRE,
      tags = SPELL + CAST + FIRESP, ward = W_FLAMESTRIKE, sel = { DENSEST } },
    { id = FS_BURST, act = D.ACT_AREA, cd = 10000, radius = 16, school = D.FIRE, tags = SPELL + FIRESP,
      power = 21000 },
    { id = FS_BURN, act = D.ACT_AREA, cd = 20, delay = 20, radius = 16, school = D.FIRE, tags = SPELL,
      power = 4200 },
    { id = BLAST_WAVE, act = D.ACT_AREA, cd = 200, radius = 24, school = D.FIRE, tags = SPELL + CAST + FIRESP,
      power = 29000, slowBp = 5000, slowTicks = 120 },
    -- The bomb burns its target 4 s, then explodes there, or where it
    -- falls if it dies first; the blast burns the ones around it, once.
    { id = LIVING_BOMB, act = D.ACT_STRIKE, cd = 160, range = 60, school = D.FIRE,
      tags = SPELL + CAST + FIRESP + BURN_T,
      status = LB_DOT, sel = { { filter = D.F_LACKS, score = D.S_NEAREST, param = LB_DOT }, NEAREST } },
    { id = LB_BLAST, act = D.ACT_AREA, passive = 1, cd = 1, radius = 12, origin = D.ORIGIN_TARGET,
      school = D.FIRE, tags = SPELL + FIRESP, power = 25000, status = LB_SPREAD },
    { id = IMPACT_STUN, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.FIRE, stunTicks = 40,
      sel = { NEAREST } },
    -- Fire by school; its chill and Frost tags carry its Frost side.
    { id = FROSTFIRE, act = D.ACT_STRIKE, cd = 50, range = 60, school = D.FIRE,
      tags = SPELL + CAST + FIRESP + CHILL + FROSTSP + BARRAGE + HEAT, power = 14000, slowBp = 4000,
      slowTicks = 180, sel = { NEAREST } },
    -- The Ward slot's Fire Ward: the same shield; melee hits on it burn
    -- back.
    { id = FW_CAST, act = D.ACT_BUFF, cd = 600, school = D.FIRE, buff = FW_BUFF, noBuff = MS_BUFF,
      noBuff2 = IB_BUFF },

    -- Frost.
    { id = FROSTBOLT, act = D.ACT_STRIKE, cd = 40, range = 60, school = D.FROST,
      tags = SPELL + CAST + CHILL + FROSTSP + BARRAGE + WCS_T, power = 17500, slowBp = 4000, slowTicks = 180,
      sel = { NEAREST } },
    { id = FROST_BLAST, act = D.ACT_STRIKE, cd = 16, range = 60, school = D.FROST,
      tags = SPELL + CAST + CHILL + FROSTSP + BARRAGE + WCS_T, power = 6000, slowBp = 4000, slowTicks = 180,
      sel = { NEAREST } },
    -- x3 on a frozen enemy, which it seeks first.
    { id = ICE_LANCE, act = D.ACT_STRIKE, cd = 20, range = 60, school = D.FROST,
      tags = SPELL + CAST + LANCE + FROSTSP, power = 9000, vsMark = FROZEN, vsBp = 20000,
      sel = { { filter = D.F_MARK, score = D.S_NEAREST, param = FROZEN }, NEAREST } },
    -- Waits for an enemy its freeze would take, and spares the others.
    { id = FROST_NOVA, act = D.ACT_AREA, cd = 400, radius = 24, school = D.FROST,
      tags = SPELL + CAST + FROSTSP + FREEZE_T, stunTicks = 60, freeze = 1, sel = { { filter = D.F_ANY, hold = 1 } } },
    -- Its hits count the target's Winter's Chill, then clear it.
    { id = CONE, act = D.ACT_STRIKE, cd = 160, range = 60, school = D.FROST,
      tags = SPELL + CAST + CHILL + FROSTSP + CONE_T, power = 19000, splash = 16, splashBp = 10000, slowBp = 5000,
      slowTicks = 60, consume = WINTERS_CHILL, sel = { NEAREST } },
    -- Dropped on the thickest pack: a chill every second for 8 s.
    { id = BLIZZARD, act = D.ACT_DROP, cd = 240, range = 60, school = D.FROST,
      tags = SPELL + CAST + FROSTSP, ward = W_BLIZZARD, sel = { DENSEST } },
    { id = BLIZZ_PULSE, act = D.ACT_AREA, cd = 20, delay = 20, radius = 20, school = D.FROST, tags = SPELL + CHILL,
      power = 5000, slowBp = 4000, slowTicks = 30 },
    { id = FROSTBITE, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.FROST, tags = FREEZE_T,
      stunTicks = 40, freeze = 1, sel = { NEAREST } },
    { id = ARMOR_CHILL, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.FROST,
      slowBp = 3000, slowTicks = 100, atkSlowBp = 2500, atkSlowTicks = 100, sel = { NEAREST } },
    { id = ORB_SUMMON, act = D.ACT_SUMMON, cd = 600, school = D.FROST,
      tags = SPELL + CAST + FROSTSP, pet = P_ORB,
      count = 1, petCap = 1 },
    { id = ORB_PULSE, act = D.ACT_AREA, cd = 20, delay = 20, radius = 12, school = D.FROST, tags = SPELL + CHILL,
      power = 8500, slowBp = 4000, slowTicks = 30 },
    { id = COLD_SNAP, act = D.ACT_BUFF, cd = 600, school = D.FROST, buff = SNAP_BUFF },
    -- The Ward slot's Ice Barrier: the same shield; its break freezes every
    -- enemy within 30 of the tower.
    { id = IB_CAST, act = D.ACT_BUFF, cd = 600, school = D.FROST, buff = IB_BUFF, noBuff = MS_BUFF,
      noBuff2 = FW_BUFF },
    { id = IB_NOVA, act = D.ACT_AREA, passive = 1, cd = 1, radius = 30, school = D.FROST, stunTicks = 60,
      freeze = 1 },
  },
  statuses = {
    { id = FIREBALL_DOT, period = 20, power = 1000, duration = 80, school = D.FIRE, mark = BURN },
    { id = PYRO_DOT, period = 20, power = 2500, duration = 120, school = D.FIRE, mark = BURN },
    -- The ring's catch: no damage; it outlasts the ring's last pulse.
    { id = RING_CAUGHT, duration = 205, school = D.FROST },
    -- What Fire crits leave burning: their share, over the next 4 s.
    { id = IGNITE, period = 20, duration = 80, school = D.FIRE, mark = BURN, pool = 1 },
    -- +3% Fire damage taken per stack, up to 5.
    { id = FIRE_VULN, duration = 600, school = D.FIRE, stackCap = 5, takenBp = 300, takenSchool = D.FIRE },
    -- The bomb ends as its blast comes, so a blast that kills its target
    -- does not explode it again.
    { id = LB_DOT, period = 20, power = 1000, duration = 80, school = D.FIRE, mark = BURN },
    { id = LB_SPREAD, period = 20, power = 1000, duration = 80, school = D.FIRE, mark = BURN },
    { id = WINTERS_CHILL, duration = 300, school = D.FROST, mark = WCM, stackCap = 5 },
  },
  -- Then the shared buffs.
  buffs = Shared.join({
    { id = AP_BUFF, duration = 300, ultimate = 1, tags = AP_T,
      mods = { { stat = D.M_DAMAGE, tag = SPELL, value = 5000 } } },
    -- Every Fire hit crits; Pyroblast cools down four times as fast.
    { id = COMB_BUFF, duration = 720, ultimate = 1, tags = COMB_T,
      mods = { { stat = D.M_CRIT, school = D.FIRE, value = 10000 },
        { stat = D.M_HASTE, tag = PYRO, value = 30000 } } },
    -- Combustion+: Fire damage doubled for as long as Combustion.
    { id = COMBP_BUFF, duration = 720, ultimate = 1, tags = COMB_T,
      mods = { { stat = D.M_DAMAGE, school = D.FIRE, value = 10000 } } },
    { id = BLIZZ_BUFF, duration = 160, ultimate = 1, tags = BLIZZ_T, endAbility = BLIZZ_FREEZE },
    -- One tick: starting makes every Frost spell on cooldown ready.
    { id = SNAP_BUFF, duration = 1, cdTag = FROSTSP, cdTo = 100000 },
    -- A marker for Presence of Mind's cast.
    { id = POM_BUFF, duration = 1 },
    -- The next two Ice Lances treat their target as frozen.
    { id = FOF_BUFF, duration = 300, charges = 2, consumeTag = LANCE, marks = FROZEN },
    -- The Ward slot's shields, cast again before they run out.
    { id = MS_BUFF, duration = 600, shield = 1, shieldBp = 1500, store = MS_STORE, endAbility = MS_BURST },
    { id = FW_BUFF, duration = 600, shield = 1, shieldBp = 1500 },
    { id = IB_BUFF, duration = 600, shield = 1, shieldBp = 1500, endAbility = IB_NOVA,
      mods = { { stat = D.M_DAMAGE, school = D.FROST, value = 300 } } },
  }, Shared.buffs),
  counters = {
    -- They fade 15 s after the first; Arcane Power holds them.
    { id = CHARGES, cap = 4, decay = 300, fade = 1, hold = AP_BUFF },
    -- The cuts Pyroblast took since its last cast.
    { id = HEAT_C, cap = 3 },
    -- What Mana Shield absorbed, for its burst.
    { id = MS_STORE, cap = 1000000, store = 1 },
  },
  wards = {
    { id = W_RING, kind = K_RING, hpBp = 1000, life = 200, radius = 14, abilities = { RING_PULSE } },
    { id = W_FROST_ARMOR, kind = K_FROST_ARMOR, hpBp = 1000, elem = ARMOR, abilities = { ARMOR_CHILL },
      triggers = { { on = D.ON_HIT_TAKEN, effect = D.EFF_EXTRA, a = ARMOR_CHILL, b = 1, c = 10000 } } },
    -- -10% Arcane spell cooldowns: 11.11% more speed.
    { id = W_MAGE_ARMOR, kind = K_MAGE_ARMOR, hpBp = 1000, elem = ARMOR,
      mods = { { stat = D.M_HASTE, tag = SPELL, school = D.ARCANE, value = 1111 } } },
    { id = W_MANA_SHIELD, kind = K_MANA_SHIELD, hpBp = 1000, elem = WARD, abilities = { MS_CAST, MS_BURST } },
    { id = W_FIRE_WARD, kind = K_FIRE_WARD, hpBp = 1000, elem = WARD, abilities = { FW_CAST } },
    { id = W_ICE_BARRIER, kind = K_ICE_BARRIER, hpBp = 1000, elem = WARD, abilities = { IB_CAST, IB_NOVA } },
    -- Their first pulse comes a second after the drop; the life covers
    -- the eighth.
    { id = W_FLAMESTRIKE, kind = K_FLAMESTRIKE, hpBp = 1000, life = 161, radius = 16,
      abilities = { FS_BURST, FS_BURN } },
    { id = W_BLIZZARD, kind = K_BLIZZARD, hpBp = 1000, life = 161, radius = 20, abilities = { BLIZZ_PULSE } },
  },
  pets = {
    -- 90 units in 6 s, after the enemy nearest to it.
    { id = P_ORB, kind = K_ORB, hp = 1, speed = 192, reach = 1, life = 120, abilities = { ORB_PULSE } },
  },
  -- Then the neutral cards.
  cards = Shared.join({
    -- Shoot and Arcane Explosion are the tower's own: the run owns their
    -- cards from the start, for their Rank cards. Frost Armor holds the
    -- Armor slot from the start; Mage Armor replaces it, and the draft can
    -- offer it back.
    { id = 5019, kind = S, kit = 1, icon = 132317, abilities = { SHOOT } },
    { id = 1449, kind = S, kit = 1, icon = 136116, abilities = { EXPLOSION } },
    { id = 168, kind = S, kit = 1, family = FROST, icon = 135843, ward = W_FROST_ARMOR, maxRank = 1 },

    -- Arcane.
    { id = C_MISSILES, kind = S, family = ARCANE, starter = 1, icon = 136096, abilities = { MISSILES },
      triggers = {
        { on = D.ON_CAST, ability = MISSILES, noEcho = 1, effect = D.EFF_LATER, a = MISSILES, b = 20, c = 10000 },
        { on = D.ON_CAST, ability = MISSILES, noEcho = 1, effect = D.EFF_LATER, a = MISSILES, b = 40, c = 10000 },
        { on = D.ON_CAST, ability = MISSILES, noEcho = 1, effect = D.EFF_LATER, a = MISSILES, b = 60, c = 10000 },
        { on = D.ON_CAST, ability = MISSILES, noEcho = 1, effect = D.EFF_LATER, a = MISSILES, b = 80, c = 10000 },
      } },
    -- The card also carries the bolts' tag, for the draft: Arcane Blast
    -- rolls Missile Barrage too.
    { id = 400574, kind = S, family = ARCANE, icon = 135735, abilities = { ARCANE_BLAST },
      tags = SPELL + CAST + BARRAGE,
      triggers = { { on = D.ON_HIT, ability = ARCANE_BLAST, effect = D.EFF_COUNTER, a = CHARGES, b = 1 } } },
    { id = 400610, kind = S, family = ARCANE, rarity = UNCOMMON, icon = 236205, abilities = { ARCANE_BARRAGE } },
    -- Offered with Arcane Missiles and a spell that rolls it.
    { id = 400588, kind = T, family = ARCANE, rarity = UNCOMMON, icon = 236221, needsCard = C_MISSILES,
      needs = BARRAGE,
      triggers = {
        { on = D.ON_HIT, ability = ARCANE_BLAST, chance = 4000, effect = D.EFF_RESET, a = MISSILES },
        { on = D.ON_HIT, tag = BARRAGE, chance = 2000, effect = D.EFF_RESET, a = MISSILES },
      } },
    -- A spell the tower casts may be ready again at once.
    { id = 11213, kind = T, family = ARCANE, rarity = UNCOMMON, icon = 136170,
      triggers = { { on = D.ON_CAST, tag = CAST, noEcho = 1, chance = 1000, effect = D.EFF_RESET } } },
    { id = 15058, kind = T, family = ARCANE, icon = 136222, maxPicks = 3,
      mods = { { stat = D.M_DAMAGE, tag = SPELL, value = 200 }, { stat = D.M_CRIT, tag = SPELL, value = 200 } } },
    -- A Shoot hit may finish the spell cooldown with the most time left.
    { id = 6057, kind = T, family = ARCANE, rarity = UNCOMMON, icon = 135463,
      mods = { { stat = D.M_DAMAGE, tag = SWING, value = 2500 } },
      triggers = { { on = D.ON_HIT, ability = SHOOT, chance = 500, effect = D.EFF_RESET, b = 1, c = CAST } } },
    { id = 6117, kind = S, family = ARCANE, icon = 135991, ward = W_MAGE_ARMOR, maxRank = 1 },
    -- Defence: the burst answers the hits that break it.
    { id = 1463, kind = S, family = ARCANE, rarity = UNCOMMON, icon = 136153, ward = W_MANA_SHIELD, maxRank = 1 },
    -- Tree-gated: Arcane Wrath, Presence of Mind (the spell cooling down
    -- longest by its full cooldown finishes).
    { id = 1326079, kind = S, family = ARCANE, rarity = RARE, icon = 236222, node = 2, abilities = { WRATH } },
    { id = 12043, kind = T, family = ARCANE, rarity = EPIC, icon = 136031, node = 3, abilities = { PRESENCE },
      triggers = { { on = D.ON_CAST, ability = PRESENCE, effect = D.EFF_RESET, b = 2, c = CAST } } },

    -- Fire.
    { id = C_FIREBALL, kind = S, family = FIRE, starter = 1, icon = 135812, abilities = { FIREBALL } },
    { id = C_PYROBLAST, kind = S, family = FIRE, rarity = UNCOMMON, icon = 135808, abilities = { PYROBLAST } },
    -- The card also carries the heat tag, for the draft: a Fire Blast hit
    -- heats Pyroblast up.
    { id = 2136, kind = S, family = FIRE, icon = 135807, abilities = { FIRE_BLAST },
      tags = SPELL + CAST + FIRESP + FIREBLAST + HEAT },
    { id = 2948, kind = S, family = FIRE, icon = 135827, abilities = { SCORCH } },
    { id = 2120, kind = S, family = FIRE, rarity = UNCOMMON, icon = 135826, abilities = { FLAMESTRIKE } },
    { id = 11113, kind = S, family = FIRE, rarity = RARE, icon = 135903, abilities = { BLAST_WAVE } },
    -- Each crit of Fireball, Scorch or Frostfire Bolt, and each Fire Blast
    -- hit, takes 2.5 s off Pyroblast's cooldown, three times per Pyroblast.
    -- Offered with Pyroblast and one of them.
    { id = 400624, kind = T, family = FIRE, rarity = UNCOMMON, icon = 135809, needsCard = C_PYROBLAST, needs = HEAT,
      triggers = {
        { on = D.ON_CRIT, tag = HEAT, effect = D.EFF_CUT, a = PYROBLAST, b = 50, c = HEAT_C },
        { on = D.ON_HIT, ability = FIRE_BLAST, effect = D.EFF_CUT, a = PYROBLAST, b = 50, c = HEAT_C },
        { on = D.ON_CAST, ability = PYROBLAST, effect = D.EFF_SPEND, a = HEAT_C },
      } },
    -- Ignite is a burn, for Fire Power's draft.
    { id = 11119, kind = T, family = FIRE, rarity = UNCOMMON, icon = 135818, needs = FIRESP, tags = BURN_T,
      triggers = { { on = D.ON_CRIT, tag = FIRESP, effect = D.EFF_POOL, a = IGNITE, b = 4000, c = 1 } } },
    { id = 11115, kind = T, family = FIRE, icon = 136115, maxPicks = 3, needs = FIRESP,
      mods = { { stat = D.M_CRIT, school = D.FIRE, value = 600 } } },
    -- +3% per burn on the target, up to four; offered with a burn.
    { id = 11124, kind = T, family = FIRE, rarity = UNCOMMON, icon = 135817, needs = BURN_T,
      mods = { { stat = D.M_DAMAGE, school = D.FIRE, mark = BURN, each = 4, value = 300 } } },
    { id = 11103, kind = T, family = FIRE, rarity = UNCOMMON, icon = 135821, needs = FIRESP,
      abilities = { IMPACT_STUN },
      triggers = { { on = D.ON_HIT, tag = FIRESP, chance = 1000, effect = D.EFF_EXTRA, a = IMPACT_STUN, b = 1,
        c = 10000 } } },
    -- Defence and retaliation: half of each melee hit on the shield burns
    -- its attacker.
    { id = 543, kind = S, family = FIRE, rarity = UNCOMMON, icon = 135806, ward = W_FIRE_WARD, maxRank = 1,
      triggers = { { on = D.ON_HIT_TAKEN, buff = FW_BUFF, effect = D.EFF_REFLECT, b = 5000 } } },
    -- Tree-gated: Living Bomb; Frostfire Bolt, in the Frost pool too.
    { id = 400613, kind = S, family = FIRE, rarity = EPIC, icon = 236220, node = 7,
      abilities = { LIVING_BOMB, LB_BLAST },
      triggers = {
        { on = D.ON_CAST, ability = LIVING_BOMB, effect = D.EFF_LATER_AT, a = LB_BLAST, b = 80, c = 10000 },
        { on = D.ON_DEATH, status = LB_DOT, effect = D.EFF_EXTRA, a = LB_BLAST, b = 1, c = 10000 },
      } },
    { id = 401502, kind = S, family = FIRE, family2 = FROST, rarity = RARE, icon = 236217, node = 8,
      abilities = { FROSTFIRE } },

    -- Frost.
    { id = C_FROSTBOLT, kind = S, family = FROST, starter = 1, icon = 135846, abilities = { FROSTBOLT } },
    { id = 1326053, kind = S, family = FROST, icon = 135989, abilities = { FROST_BLAST } },
    { id = C_LANCE, kind = S, family = FROST, icon = 135844, abilities = { ICE_LANCE } },
    { id = C_CONE, kind = S, family = FROST, rarity = UNCOMMON, icon = 135852, abilities = { CONE } },
    { id = 10, kind = S, family = FROST, rarity = UNCOMMON, icon = 135857, abilities = { BLIZZARD } },
    { id = 122, kind = S, family = FROST, icon = 135848, abilities = { FROST_NOVA }, maxRank = 1 },
    { id = 11071, kind = T, family = FROST, rarity = UNCOMMON, icon = 135842, needs = CHILL,
      abilities = { FROSTBITE },
      triggers = {
        { on = D.ON_HIT, tag = CHILL, chance = 1500, effect = D.EFF_EXTRA, a = FROSTBITE, b = 1, c = 10000 },
      } },
    -- Offered with a freeze the run keeps: Frost Nova, Frostbite, Fingers
    -- of Frost's Lances, the Ring or the Blizzard storm. Ice Barrier's
    -- break freezes too, but another shield can take its slot.
    { id = 11170, kind = T, family = FROST, rarity = UNCOMMON, icon = 135849, needs = FREEZE_T,
      mods = { { stat = D.M_CRIT, mark = FROZEN, value = 5000 } } },
    -- Offered with a chill and Ice Lance, the spell it lends its Frozen
    -- to; its Lances freeze for Shatter and add Winter's Chill.
    { id = 400647, kind = T, family = FROST, rarity = RARE, icon = 236227, needs = CHILL, needsCard = C_LANCE,
      tags = FREEZE_T + WCS_T,
      triggers = { { on = D.ON_HIT, tag = CHILL, chance = 1500, effect = D.EFF_BUFF, a = FOF_BUFF } } },
    -- Frostbolt, Frost Blast and an Ice Lance on Fingers of Frost add a
    -- stack; Cone of Cold deals +10% per stack. Offered with Cone of Cold
    -- and one of them.
    { id = 11180, kind = T, family = FROST, icon = 135836, needsCard = C_CONE, needs = WCS_T,
      mods = { { stat = D.M_DAMAGE, tag = CONE_T, mark = WCM, each = 5, perStack = 1, value = 1000 } },
      triggers = {
        { on = D.ON_HIT, ability = FROSTBOLT, effect = D.EFF_STATUS, a = WINTERS_CHILL },
        { on = D.ON_HIT, ability = FROST_BLAST, effect = D.EFF_STATUS, a = WINTERS_CHILL },
        { on = D.ON_HIT, ability = ICE_LANCE, buff = FOF_BUFF, effect = D.EFF_STATUS, a = WINTERS_CHILL },
      } },
    -- Defence: its break freezes the enemies around the tower.
    { id = 11426, kind = S, family = FROST, rarity = RARE, icon = 135988, ward = W_ICE_BARRIER, maxRank = 1 },
    -- Tree-gated: Frozen Orb, Cold Snap.
    { id = 440802, kind = S, family = FROST, rarity = EPIC, icon = 135851, node = 13, abilities = { ORB_SUMMON } },
    { id = 12472, kind = T, family = FROST, rarity = EPIC, icon = 135865, node = 14, abilities = { COLD_SNAP } },
  }, Shared.cards),
  -- The class tree: a branch per family, each opening with its ultimate,
  -- every node after the one before it; Ring of Frost after any ultimate.
  -- Nodes 2, 3, 7, 8, 13 and 14 open their cards for the draft.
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
    -- Combustion+: its own buff, cast with Combustion.
    { id = 10, branch = FIRE, cost = 3, icon = 135824, after = { 9 },
      triggers = { { on = D.ON_CAST, ability = ULT_COMB, effect = D.EFF_BUFF, a = COMBP_BUFF } } },
    -- Blizzard: the storm's pulses belong to the node.
    { id = 11, branch = FROST, cost = 1, icon = 135857, ultimate = ULT_BLIZZ,
      abilities = { STORM_PULSE, BLIZZ_FREEZE } },
    -- Ring of Frost+: every 45 s, radius 18.
    { id = 12, branch = FROST, cost = 2, icon = 136203, after = { 11 },
      mods = { { stat = D.M_HASTE, tag = PLACE, value = 3334 },
        { stat = D.M_RADIUS, tag = PLACE, value = 2858 } } },
    { id = 13, branch = FROST, cost = 2, icon = 135851, after = { 12 } },
    -- Cold Snap: its card, and the storm lasts 16 s.
    { id = 14, branch = FROST, cost = 3, icon = 135865, after = { 13 },
      mods = { { stat = D.M_BUFF_DURATION, tag = BLIZZ_T, value = 10000 } } },
    -- Blizzard+: the final freeze lasts 6 s.
    { id = 15, branch = FROST, cost = 3, icon = 135857, after = { 14 },
      mods = { { stat = D.M_DURATION, tag = BLIZZ_T, value = 5000 } } },
    { id = 16, cost = 2, icon = 136203, placeable = 1, after = { 1, 6, 11 } },
  },
  keep = Content.keepNodes,
  enemies = Content.roster.enemies,
  waves = Content.roster.waves,
}

Content.sets = Content.sets or {}
Content.sets.MAGE = Content.mage

-- Presentation only, outside the hashed content. Sizes are radii in arena
-- units. The slots' wards are states, not tokens on the board. Area
-- flashes are keyed by ability id.
Content.addVisuals("MAGE", {
  [K_TOWER] = { r = 160, g = 110, b = 240, size = 8 },
  [K_RING] = { r = 170, g = 220, b = 255, size = 14, ground = true },
  [K_FROST_ARMOR] = { r = 150, g = 200, b = 255, size = 2, hidden = true },
  [K_MAGE_ARMOR] = { r = 190, g = 130, b = 255, size = 2, hidden = true },
  [K_ORB] = { r = 140, g = 210, b = 255, size = 3 },
  [K_MANA_SHIELD] = { r = 200, g = 150, b = 255, size = 2, hidden = true },
  [K_FIRE_WARD] = { r = 255, g = 140, b = 60, size = 2, hidden = true },
  [K_ICE_BARRIER] = { r = 170, g = 225, b = 255, size = 2, hidden = true },
  [K_FLAMESTRIKE] = { r = 255, g = 110, b = 30, size = 16, ground = true, cracks = true },
  [K_BLIZZARD] = { r = 180, g = 220, b = 255, size = 20, ground = true },
}, {
  [RING_PULSE] = { r = 170, g = 220, b = 255 },
  [STORM_PULSE] = { r = 150, g = 200, b = 255 },
  [BLIZZ_FREEZE] = { r = 200, g = 235, b = 255 },
  [EXPLOSION] = { r = 200, g = 120, b = 255 },
  [MS_BURST] = { r = 210, g = 160, b = 255 },
  [BLAST_WAVE] = { r = 255, g = 120, b = 30 },
  [FS_BURST] = { r = 255, g = 140, b = 40 },
  [FS_BURN] = { r = 230, g = 90, b = 20 },
  [LB_BLAST] = { r = 255, g = 170, b = 60 },
  [FROST_NOVA] = { r = 190, g = 230, b = 255 },
  [BLIZZ_PULSE] = { r = 160, g = 210, b = 255 },
  [ORB_PULSE] = { r = 140, g = 210, b = 255 },
  [IB_NOVA] = { r = 200, g = 240, b = 255 },
  [CONE] = { r = 160, g = 210, b = 250 },
})
