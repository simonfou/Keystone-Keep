local addonName, ns = ...

-- The enemy roster of two families, the Scourge (slow, armoured, with
-- death mechanics) and the murlocs (fast, fragile, many), with its 20
-- waves: ten regular enemies, five lesser bosses (elites) and two end
-- bosses. Every enemy walks into contact with the tower: none holds a
-- range, so its ranged damage comes only from the casts it makes on its
-- way in (castFrom). Each wave lists alternatives, one of which the run's
-- seed picks as the wave starts; waves 5, 10 and 15 open on a lesser
-- boss and wave 20 on an end boss, each alternative its own. A class set
-- that runs on this roster references both Content.roster.enemies and
-- Content.roster.waves. Looks and names are presentation, outside this
-- file. docs/enemies.md describes the roster. Distances are in arena
-- units, speeds in 1/256 unit per tick, times in ticks (20 per second).

local Content = ns.Content or {}
ns.Content = Content
local D = ns.Sim.Defs
local floorDiv = ns.Sim.Int.floorDiv
local function min(a, b) if a < b then return a end return b end
local function max(a, b) if a > b then return a end return b end

-- Enemy kinds 50-66.
local FORAGER, COASTRUNNER, HUNTER, ORACLE, RAT = 50, 51, 52, 53, 54
local SKELETON, ZOMBIE, HORROR, BANSHEE, SUMMONER = 55, 56, 57, 58, 59
local MURKDEEP, MURKEYE, RATTLEGORE, SAREVESS, RAS, RAMSTEIN, AKUMAI = 60, 61, 62, 63, 64, 65, 66

local BEAST, UNDEAD, HUMANOID = D.CREATURE_BEAST, D.CREATURE_UNDEAD, D.CREATURE_HUMANOID
local BOLT, HEAL, SUMMON = D.CAST_BOLT, D.CAST_HEAL, D.CAST_SUMMON
local ELITE, BOSS = D.FLAG_ELITE, D.FLAG_BOSS

-- The rules of the class sets that play this roster: the shared rules,
-- field by field, except that a Skip heals nothing and that a keystone
-- level adds 8%, not 10%, up to level 5, and 2.5% a level above it.
-- Every body that reaches the tower costs health whatever the build, so
-- a free heal on each Skip would carry a tower that never drafts a wave
-- or two further. Above level 5 the Keep and a build's own branch are
-- full and a level buys only nodes of the other branches, so a smaller
-- step keeps the levels past 5 hard by pressure rather than a wall.
local shared = Content.shared.rules
local rules = {
  spawnRadius = shared.spawnRadius, armorK = shared.armorK, rareDraft = shared.rareDraft,
  pointsPerLevel = shared.pointsPerLevel, lowHpBp = shared.lowHpBp, blockBp = shared.blockBp,
  skipHealBp = 0, keystoneBp = 800, keystoneHighFrom = 5, keystoneHighBp = 250,
}

local roster = {
  rules = rules,
  kinds = {
    FORAGER = FORAGER, COASTRUNNER = COASTRUNNER, HUNTER = HUNTER, ORACLE = ORACLE, RAT = RAT,
    SKELETON = SKELETON, ZOMBIE = ZOMBIE, HORROR = HORROR, BANSHEE = BANSHEE, SUMMONER = SUMMONER,
    MURKDEEP = MURKDEEP, MURKEYE = MURKEYE, RATTLEGORE = RATTLEGORE, SAREVESS = SAREVESS, RAS = RAS,
    RAMSTEIN = RAMSTEIN, AKUMAI = AKUMAI,
  },
  enemies = {
    -- Murlocs. The forager and the runner come in packs, the runner
    -- first; the hunter throws a spear from 58 on its way in; the oracle
    -- heals the most hurt within 30, from 58 on.
    { kind = FORAGER, hp = 20, armor = 0, radius = 2, speed = 160, damage = 2, cooldown = 160, range = 0,
      creature = HUMANOID },
    { kind = COASTRUNNER, hp = 25, armor = 0, radius = 2, speed = 320, damage = 2, cooldown = 120, range = 0,
      creature = HUMANOID },
    { kind = HUNTER, hp = 35, armor = 0, radius = 2, speed = 160, damage = 4, cooldown = 160, range = 0,
      creature = HUMANOID, castKind = BOLT, castTicks = 10, castEvery = 100, castPower = 5, castFrom = 58 },
    { kind = ORACLE, hp = 50, armor = 0, radius = 3, speed = 140, damage = 4, cooldown = 160, range = 0,
      creature = HUMANOID, castKind = HEAL, castTicks = 30, castEvery = 100, castPower = 36, castRange = 30,
      castFrom = 58 },
    -- The Scourge. The rat is the plague swarm, the Horror's split and
    -- Ramstein's call; the skeleton an armoured swarm, the summoner's and
    -- Rattlegore's adds; the zombie a sapper that dies with its first
    -- hit; the Horror dies into four rats; the banshee's bolt starts at
    -- 50, within reach of a kit interrupt; the summoner calls three
    -- skeletons wherever it stands.
    { kind = RAT, hp = 15, armor = 0, radius = 2, speed = 176, damage = 2, cooldown = 160, range = 0,
      creature = BEAST },
    { kind = SKELETON, hp = 24, armor = 25, radius = 2, speed = 128, damage = 3, cooldown = 160, range = 0,
      creature = UNDEAD },
    { kind = ZOMBIE, hp = 60, armor = 0, radius = 3, speed = 96, damage = 40, cooldown = 20, range = 0,
      creature = UNDEAD, fuse = 1 },
    { kind = HORROR, hp = 160, armor = 60, radius = 4, speed = 72, damage = 12, cooldown = 80, range = 0,
      creature = UNDEAD, deathEnemy = RAT, deathCount = 4 },
    { kind = BANSHEE, hp = 70, armor = 0, radius = 3, speed = 112, damage = 4, cooldown = 160, range = 0,
      creature = UNDEAD, castKind = BOLT, castTicks = 30, castEvery = 140, castPower = 10, castFrom = 50 },
    { kind = SUMMONER, hp = 90, armor = 20, radius = 3, speed = 100, damage = 4, cooldown = 160, range = 0,
      creature = UNDEAD, castKind = SUMMON, castTicks = 40, castEvery = 160, castEnemy = SKELETON, castCount = 3 },
    -- Lesser bosses: Murkdeep calls six foragers; Old Murk-Eye throws from
    -- 58 and dies into five runners; Rattlegore carries Armor 100 and
    -- dies into six skeletons; Lady Sarevess casts lightning from 58; Ras
    -- Frostwhisper's slow, heavy frostbolt starts at 58, within reach of
    -- a range-60 interrupt. Ras leads all of wave 10: a tower that holds
    -- only its starter kills him slowly and takes his blows all the while,
    -- and the waves after him wear down what health it keeps; a drafted
    -- build kills him first.
    { kind = MURKDEEP, hp = 520, armor = 30, radius = 4, speed = 120, damage = 12, cooldown = 30, range = 0,
      flags = ELITE, creature = HUMANOID, castKind = SUMMON, castTicks = 30, castEvery = 200, castEnemy = FORAGER,
      castCount = 6 },
    { kind = MURKEYE, hp = 450, armor = 30, radius = 4, speed = 140, damage = 10, cooldown = 30, range = 0,
      flags = ELITE, creature = HUMANOID, castKind = BOLT, castTicks = 20, castEvery = 80, castPower = 36,
      castFrom = 58, deathEnemy = COASTRUNNER, deathCount = 5 },
    { kind = RATTLEGORE, hp = 300, armor = 100, radius = 5, speed = 70, damage = 20, cooldown = 40, range = 0,
      flags = ELITE, creature = UNDEAD, deathEnemy = SKELETON, deathCount = 6 },
    { kind = SAREVESS, hp = 1000, armor = 30, radius = 4, speed = 100, damage = 8, cooldown = 30, range = 0,
      flags = ELITE, creature = HUMANOID, castKind = BOLT, castTicks = 30, castEvery = 100, castPower = 36,
      castFrom = 58 },
    { kind = RAS, hp = 2750, armor = 50, radius = 5, speed = 80, damage = 48, cooldown = 40, range = 0,
      flags = ELITE, creature = UNDEAD, castKind = BOLT, castTicks = 40, castEvery = 200, castPower = 58,
      castFrom = 58 },
    -- End bosses: Ramstein calls eight rats at his spawn and every 14 s;
    -- Aku'mai bolts from 58 and bites at contact.
    { kind = RAMSTEIN, hp = 4800, armor = 70, radius = 6, speed = 56, damage = 12, cooldown = 40, range = 0,
      flags = BOSS, creature = UNDEAD, castKind = SUMMON, castTicks = 40, castEvery = 240, castEnemy = RAT,
      castCount = 8 },
    { kind = AKUMAI, hp = 6000, armor = 35, radius = 6, speed = 64, damage = 10, cooldown = 40, range = 0,
      flags = BOSS, creature = BEAST, castKind = BOLT, castTicks = 30, castEvery = 140, castPower = 36,
      castFrom = 58 },
  },
  waves = {},
}

-- A wave group: enemy kind, count, bodies per pack, ticks between its
-- pack events and its first event's delay; turn, if given, centres each
-- event that many rays from the wave's previous one (128: the opposite
-- side). A pack spawns as one row, each body on a ray of its own, at
-- least PACK_GAP rays from its neighbours: the pack's arc (half its
-- width, in rays of 256) is the least that spread gives that gap. Bodies
-- on rays of their own never walk onto one another's position, and at
-- the default window bodies 3 rays apart stay more than a pixel apart
-- down to the contact ring.
local PACK_GAP = 3
local function g(enemy, count, pack, every, delay, turn)
  local arc = 0
  if pack > 1 then arc = floorDiv(PACK_GAP * (pack - 1) + 1, 2) end
  return { enemy = enemy, count = count, pack = pack, arc = arc, rows = pack, every = every, delay = delay,
    turn = turn }
end

-- 20 waves of 30 s, each a row of its enemy health and damage scale (bp),
-- then its alternatives, each a list of groups. Every group's last event
-- comes by tick 400 of its wave. The scale is max(16000, 1.15 times a
-- base scale of 10000 and 300 more a wave): 16000 on waves 1-14, so the first waves already
-- press a tower that holds only its starter, then 16330 on wave 15 and
-- 345 more a wave. A wave's alternatives hold about the same effective
-- health (health x (Armor + 100) / 100 x scale, death spawns included,
-- summons not), which grows 9% a wave from 1000; waves 5, 10 and 15 hold
-- 1.6, 3.5 and 1.5 times that with their lesser boss, wave 20 its end
-- boss and 0.6 times it. Two-sided shapes (Two shores, Flood, Pincer)
-- turn their second group to the opposite side.
local WAVE_TICKS = 600
local WAVES = {
  -- 1: Tide, Plague, Two shores
  { 16000,
    { g(FORAGER, 48, 8, 60, 40), g(COASTRUNNER, 4, 4, 1, 0) },
    { g(RAT, 56, 8, 51, 40), g(SKELETON, 6, 6, 1, 20) },
    { g(FORAGER, 40, 8, 72, 40), g(RAT, 16, 8, 180, 40, 128) } },
  -- 2: Rush, Ossuary, Scramble
  { 16000,
    { g(FORAGER, 32, 8, 90, 40), g(COASTRUNNER, 16, 4, 100, 0) },
    { g(RAT, 32, 8, 90, 40), g(SKELETON, 18, 6, 126, 20) },
    { g(RAT, 48, 8, 60, 40), g(COASTRUNNER, 12, 4, 133, 0) } },
  -- 3: Volley, Spear wall, Flood
  { 16000,
    { g(FORAGER, 40, 8, 72, 40), g(HUNTER, 6, 3, 160, 80), g(COASTRUNNER, 4, 4, 1, 0) },
    { g(RAT, 40, 8, 72, 40), g(SKELETON, 12, 6, 190, 20), g(HUNTER, 6, 3, 160, 80) },
    { g(FORAGER, 32, 8, 90, 40), g(RAT, 32, 8, 90, 40, 128) } },
  -- 4: Wall, Rot, Shoal
  { 16000,
    { g(RAT, 40, 8, 72, 40), g(HORROR, 2, 1, 200, 0) },
    { g(RAT, 48, 8, 60, 40), g(HORROR, 1, 1, 1, 0), g(COASTRUNNER, 4, 4, 1, 0) },
    { g(FORAGER, 40, 8, 72, 40), g(HUNTER, 6, 3, 160, 80), g(COASTRUNNER, 8, 4, 200, 0) } },
  -- 5: Murkdeep: Tide, Rattlegore: Ossuary, Old Murk-Eye: Rush
  { 16000,
    { g(MURKDEEP, 1, 1, 1, 0), g(FORAGER, 60, 10, 60, 40), g(COASTRUNNER, 8, 4, 200, 0) },
    { g(RATTLEGORE, 1, 1, 1, 0), g(RAT, 30, 10, 120, 40), g(SKELETON, 24, 6, 95, 20) },
    { g(MURKEYE, 1, 1, 1, 0), g(FORAGER, 40, 10, 90, 40), g(COASTRUNNER, 20, 4, 80, 0) } },
  -- 6: Wail, Volley, Graveyard
  { 16000,
    { g(FORAGER, 20, 10, 180, 40), g(BANSHEE, 6, 2, 93, 120), g(SKELETON, 16, 8, 190, 20) },
    { g(FORAGER, 50, 10, 72, 40), g(HUNTER, 9, 3, 106, 80), g(COASTRUNNER, 5, 5, 1, 0) },
    { g(RAT, 30, 10, 120, 40), g(BANSHEE, 4, 2, 140, 120), g(HORROR, 1, 1, 1, 0),
      g(SKELETON, 8, 8, 1, 20) } },
  -- 7: Oracle tide, Wail, Scramble
  { 16000,
    { g(FORAGER, 60, 10, 60, 40), g(ORACLE, 2, 1, 130, 140), g(HUNTER, 6, 3, 160, 80) },
    { g(FORAGER, 30, 10, 120, 40), g(BANSHEE, 6, 2, 93, 120), g(SKELETON, 16, 8, 190, 20) },
    { g(RAT, 70, 10, 51, 40), g(COASTRUNNER, 15, 5, 133, 0) } },
  -- 8: Rot, Shoal, Burst
  { 16000,
    { g(RAT, 60, 10, 60, 40), g(HORROR, 1, 1, 1, 0), g(ZOMBIE, 3, 1, 100, 100),
      g(COASTRUNNER, 5, 5, 1, 0) },
    { g(FORAGER, 40, 10, 90, 40), g(HUNTER, 9, 3, 106, 80), g(COASTRUNNER, 10, 5, 200, 0),
      g(ORACLE, 2, 1, 130, 140) },
    { g(FORAGER, 50, 10, 72, 40), g(ZOMBIE, 3, 1, 100, 100), g(COASTRUNNER, 15, 5, 133, 0) } },
  -- 9: Necropolis, Wall, Oracle tide
  { 16000,
    { g(RAT, 48, 12, 90, 40), g(SUMMONER, 2, 1, 130, 140), g(BANSHEE, 4, 2, 140, 120),
      g(SKELETON, 16, 8, 190, 20) },
    { g(RAT, 48, 12, 90, 40), g(HORROR, 2, 1, 200, 0), g(BANSHEE, 4, 2, 140, 120) },
    { g(FORAGER, 60, 12, 72, 40), g(ORACLE, 3, 1, 86, 140), g(HUNTER, 6, 3, 160, 80) } },
  -- 10: Ras Frostwhisper: Necropolis, Ras Frostwhisper: Volley, Ras Frostwhisper: Shoal
  { 16000,
    { g(RAS, 1, 1, 1, 0), g(RAT, 48, 12, 90, 40), g(SUMMONER, 2, 1, 130, 140),
      g(BANSHEE, 4, 2, 140, 120), g(SKELETON, 16, 8, 190, 20) },
    { g(RAS, 1, 1, 1, 0), g(FORAGER, 60, 12, 72, 40), g(HUNTER, 12, 4, 106, 80),
      g(COASTRUNNER, 10, 5, 200, 0) },
    { g(RAS, 1, 1, 1, 0), g(FORAGER, 72, 12, 60, 40), g(HUNTER, 12, 4, 106, 80),
      g(COASTRUNNER, 10, 5, 200, 0), g(ORACLE, 2, 1, 130, 140) } },
  -- 11: Flood, Graveyard, Burst
  { 16000,
    { g(FORAGER, 60, 12, 72, 40), g(RAT, 48, 12, 90, 40, 128) },
    { g(RAT, 48, 12, 90, 40), g(BANSHEE, 4, 2, 140, 120), g(HORROR, 1, 1, 1, 0),
      g(SKELETON, 20, 10, 190, 20) },
    { g(FORAGER, 60, 12, 72, 40), g(ZOMBIE, 4, 1, 75, 100), g(COASTRUNNER, 18, 6, 133, 0) } },
  -- 12: Spear wall, Oracle tide, Rot
  { 16000,
    { g(RAT, 60, 12, 72, 40), g(SKELETON, 20, 10, 190, 20), g(HUNTER, 12, 4, 106, 80) },
    { g(FORAGER, 72, 12, 60, 40), g(ORACLE, 4, 2, 130, 140), g(HUNTER, 8, 4, 160, 80) },
    { g(RAT, 72, 12, 60, 40), g(HORROR, 1, 1, 1, 0), g(ZOMBIE, 6, 2, 100, 100),
      g(COASTRUNNER, 6, 6, 1, 0) } },
  -- 13: Wall, Pincer, Wail
  { 16000,
    { g(RAT, 70, 14, 72, 40), g(HORROR, 2, 1, 200, 0), g(BANSHEE, 6, 2, 93, 120) },
    { g(FORAGER, 42, 14, 120, 40), g(RAT, 56, 14, 90, 40, 128), g(ZOMBIE, 4, 2, 150, 100),
      g(HUNTER, 8, 4, 160, 80) },
    { g(FORAGER, 42, 14, 120, 40), g(BANSHEE, 8, 2, 70, 120), g(SKELETON, 20, 10, 190, 20) } },
  -- 14: Necropolis, Shoal, Burst
  { 16000,
    { g(RAT, 56, 14, 90, 40), g(SUMMONER, 4, 2, 130, 140), g(BANSHEE, 4, 2, 140, 120),
      g(SKELETON, 20, 10, 190, 20) },
    { g(FORAGER, 56, 14, 90, 40), g(HUNTER, 12, 4, 106, 80), g(COASTRUNNER, 18, 6, 133, 0),
      g(ORACLE, 4, 2, 130, 140) },
    { g(FORAGER, 70, 14, 72, 40), g(ZOMBIE, 6, 2, 100, 100), g(COASTRUNNER, 18, 6, 133, 0) } },
  -- 15: Lady Sarevess: Rot, Murkdeep: Graveyard, Rattlegore: Oracle tide
  { 16330,
    { g(SAREVESS, 1, 1, 1, 0), g(RAT, 98, 14, 51, 40), g(HORROR, 1, 1, 1, 0),
      g(ZOMBIE, 6, 2, 100, 100), g(COASTRUNNER, 6, 6, 1, 0) },
    { g(MURKDEEP, 1, 1, 1, 0), g(RAT, 98, 14, 51, 40), g(BANSHEE, 6, 2, 93, 120),
      g(HORROR, 1, 1, 1, 0), g(SKELETON, 20, 10, 190, 20) },
    { g(RATTLEGORE, 1, 1, 1, 0), g(FORAGER, 112, 14, 45, 40), g(ORACLE, 4, 2, 130, 140),
      g(HUNTER, 12, 4, 106, 80) } },
  -- 16: Pincer, Wall, Volley
  { 16675,
    { g(FORAGER, 56, 14, 90, 40), g(RAT, 56, 14, 90, 40, 128), g(ZOMBIE, 4, 2, 150, 100),
      g(HUNTER, 8, 4, 160, 80) },
    { g(RAT, 98, 14, 51, 40), g(HORROR, 2, 1, 200, 0), g(BANSHEE, 6, 2, 93, 120) },
    { g(FORAGER, 70, 14, 72, 40), g(HUNTER, 20, 4, 64, 80), g(COASTRUNNER, 14, 7, 200, 0) } },
  -- 17: Graveyard, Oracle tide, Flood
  { 17020,
    { g(RAT, 80, 16, 72, 40), g(BANSHEE, 6, 2, 93, 120), g(HORROR, 1, 1, 1, 0),
      g(SKELETON, 24, 12, 190, 20) },
    { g(FORAGER, 96, 16, 60, 40), g(ORACLE, 6, 2, 86, 140), g(HUNTER, 12, 4, 106, 80) },
    { g(FORAGER, 80, 16, 72, 40), g(RAT, 80, 16, 72, 40, 128) } },
  -- 18: Necropolis, Burst, Shoal
  { 17365,
    { g(RAT, 80, 16, 72, 40), g(SUMMONER, 4, 2, 130, 140), g(BANSHEE, 6, 2, 93, 120),
      g(SKELETON, 24, 12, 190, 20) },
    { g(FORAGER, 80, 16, 72, 40), g(ZOMBIE, 8, 2, 75, 100), g(COASTRUNNER, 28, 7, 100, 0) },
    { g(FORAGER, 80, 16, 72, 40), g(HUNTER, 16, 4, 80, 80), g(COASTRUNNER, 21, 7, 133, 0),
      g(ORACLE, 4, 2, 130, 140) } },
  -- 19: Pincer, Rot, Wail
  { 17710,
    { g(FORAGER, 48, 16, 120, 40), g(RAT, 80, 16, 72, 40, 128), g(ZOMBIE, 6, 2, 100, 100),
      g(HUNTER, 12, 4, 106, 80) },
    { g(RAT, 128, 16, 45, 40), g(HORROR, 1, 1, 1, 0), g(ZOMBIE, 8, 2, 75, 100),
      g(COASTRUNNER, 14, 7, 200, 0) },
    { g(FORAGER, 64, 16, 90, 40), g(BANSHEE, 12, 2, 46, 120), g(SKELETON, 36, 12, 126, 20) } },
  -- 20: Ramstein: Necropolis, Ramstein: Shoal, Aku'mai: Oracle tide,
  -- Aku'mai: Graveyard; four alternatives, so each end boss comes in
  -- half the runs.
  { 18055,
    { g(RAMSTEIN, 1, 1, 1, 0), g(RAT, 80, 16, 72, 40), g(SUMMONER, 2, 2, 1, 140),
      g(BANSHEE, 4, 2, 140, 120), g(SKELETON, 12, 12, 1, 20) },
    { g(RAMSTEIN, 1, 1, 1, 0), g(FORAGER, 48, 16, 120, 40), g(HUNTER, 12, 4, 106, 80),
      g(COASTRUNNER, 14, 7, 200, 0), g(ORACLE, 2, 2, 1, 140) },
    { g(AKUMAI, 1, 1, 1, 0), g(FORAGER, 80, 16, 72, 40), g(ORACLE, 4, 2, 130, 140),
      g(HUNTER, 8, 4, 160, 80) },
    { g(AKUMAI, 1, 1, 1, 0), g(RAT, 64, 16, 90, 40), g(BANSHEE, 4, 2, 140, 120),
      g(HORROR, 1, 1, 1, 0), g(SKELETON, 12, 12, 1, 20) } },
}

-- Run threats. The run's seed draws one of four as the run starts, and
-- the starter draft names it: from wave LEAN_FROM to LEAN_TO, every
-- alternative gives the threat's enemies a share of its escort's
-- effective health (its groups but the boss's), taken from the groups of
-- the other threats in proportion and in whole packs, and given to the
-- threat's own package. A threat's enemies are those its answer is asked
-- of: area damage (swarms), an interrupt or a kill order (casters, the
-- summoner among them), a kill before contact or a sure block (sappers),
-- Armor cuts and single-target damage (brutes). THREAT_SHARE 0 reads the
-- waves without threats.
local SWARMS, CASTERS, SAPPERS, BRUTES = 1, 2, 3, 4
local THREATS = 4
local THREAT_SHARE = { 2000, 2000, 2000, 2000 }
-- What a threat's package weighs against the effective health it takes,
-- in bp: a package of weight 20000 holds half the effective health it
-- replaces, so that a threat whose bodies cost the tower more per point
-- of health asks about as much as a swarm.
local THREAT_WEIGHT = { 6500, 38000, 65000, 12000 }
-- Packs each group of a threat's package brings at least, so that the
-- threat shows in every leaning wave.
local THREAT_MIN_PACKS = 1
local LEAN_FROM, LEAN_TO = 3, 19
-- Waves in that span that keep their escort whatever the threat.
local LEAN_KEEP = { [10] = true }
local KIND_THREAT = {
  [FORAGER] = SWARMS, [COASTRUNNER] = SWARMS, [RAT] = SWARMS,
  [HUNTER] = CASTERS, [ORACLE] = CASTERS, [BANSHEE] = CASTERS, [SUMMONER] = CASTERS,
  [ZOMBIE] = SAPPERS,
  [HORROR] = BRUTES, [SKELETON] = BRUTES,
}
roster.threatKinds = KIND_THREAT

-- Effective health of one body of a kind before the wave scale, in
-- health x (Armor + 100), its death spawns included.
local EH = {}
local enemyN = 0
while roster.enemies[enemyN + 1] do enemyN = enemyN + 1 end
for i = 1, enemyN do
  local e = roster.enemies[i]
  EH[e.kind] = e.hp * (e.armor + 100)
end
for i = 1, enemyN do
  local e = roster.enemies[i]
  if e.deathEnemy then EH[e.kind] = EH[e.kind] + e.deathCount * EH[e.deathEnemy] end
end

-- A package group of n bodies in packs of pack, its events spread from
-- delay to tick 400 at most.
local function packGroup(kind, n, pack, delay)
  local events = floorDiv(n, pack)
  local every = 1
  if events > 1 then every = min(200, floorDiv(400 - delay, events - 1)) end
  return g(kind, n, pack, every, delay)
end

-- The whole packs of kind nearest to effective health eh.
local function roundPacks(eh, kind, pack)
  return pack * floorDiv(2 * eh + EH[kind] * pack, 2 * EH[kind] * pack)
end

-- Threat t's package of effective health eh in an alternative whose
-- first swarm group is of swarmKind in packs of swarmPack: its groups, in
-- order, and their effective health. A caster, sapper or brute package
-- holds at least its minimum (a banshee pair, a zombie, a Horror), so
-- that the threat shows in every leaning wave.
local function package(t, eh, swarmKind, swarmPack)
  local out, n, total = {}, 0, 0
  local function add(kind, c, pack, delay)
    if c > 0 then
      n = n + 1
      out[n] = packGroup(kind, c, pack, delay)
      total = total + c * EH[kind]
    end
  end
  local least = THREAT_MIN_PACKS
  if t == SWARMS then
    add(swarmKind, roundPacks(eh, swarmKind, swarmPack), swarmPack, 40)
  elseif t == CASTERS then
    local half = floorDiv(eh, 2)
    add(BANSHEE, max(roundPacks(half, BANSHEE, 2), 2 * least), 2, 120)
    add(HUNTER, roundPacks(eh - half, HUNTER, 3), 3, 80)
  elseif t == SAPPERS then
    local c = roundPacks(eh, ZOMBIE, 2)
    if c > 0 then add(ZOMBIE, c, 2, 100) else add(ZOMBIE, least, 1, 100) end
  else
    local horrors = max(roundPacks(floorDiv(eh, 2), HORROR, 1), least)
    add(HORROR, horrors, 1, 0)
    if eh > horrors * EH[HORROR] then add(SKELETON, roundPacks(eh - horrors * EH[HORROR], SKELETON, 8), 8, 20) end
  end
  return out, n, total
end

-- The alternative's groups under every threat: each base group with its
-- counts, then each threat's package groups (count 0 without threats).
local function leanAlt(groups)
  local gn = 0
  while groups[gn + 1] do gn = gn + 1 end
  local counts = {}
  for j = 1, gn do counts[j] = {} end
  local extra, en = {}, 0
  local swarmKind, swarmPack = 0, 8
  local escort = 0
  for j = 1, gn do
    local grp = groups[j]
    if KIND_THREAT[grp.enemy] then escort = escort + grp.count * EH[grp.enemy] end
    if KIND_THREAT[grp.enemy] == SWARMS and swarmKind == 0 and grp.enemy ~= COASTRUNNER then
      swarmKind, swarmPack = grp.enemy, grp.pack
    end
  end
  if swarmKind == 0 then swarmKind = RAT end
  for t = 1, THREATS do
    local donors = 0
    for j = 1, gn do
      local k = KIND_THREAT[groups[j].enemy]
      if k and k ~= t then donors = donors + groups[j].count * EH[groups[j].enemy] end
    end
    -- The package weighs the share it takes; what its minimum adds past
    -- that weight the donors give health for health.
    local share = floorDiv(escort * THREAT_SHARE[t], 10000)
    local want = floorDiv(share * 10000, THREAT_WEIGHT[t])
    local list, ln, pkg = package(t, want, swarmKind, swarmPack)
    local take = min(share + max(0, pkg - want), donors)
    local removed = 0
    for j = 1, gn do
      local grp = groups[j]
      local k = KIND_THREAT[grp.enemy]
      local c = grp.count
      if k and k ~= t and donors > 0 then
        c = grp.pack * floorDiv(2 * grp.count * (donors - take) + donors * grp.pack, 2 * donors * grp.pack)
        if j == 1 and c == 0 then c = grp.pack end
      end
      counts[j][t] = c
      removed = removed + (grp.count - c) * EH[grp.enemy]
    end
    for i = 1, ln do
      local pg = list[i]
      local c = pg.count
      pg.count = 0
      pg.counts = {}
      for u = 1, THREATS do pg.counts[u] = 0 end
      pg.counts[t] = c
      en = en + 1
      extra[en] = pg
    end
  end
  local out = {}
  for j = 1, gn do
    local grp = groups[j]
    local same = true
    for t = 1, THREATS do
      if counts[j][t] ~= grp.count then same = false end
    end
    local copy = { enemy = grp.enemy, count = grp.count, pack = grp.pack, arc = grp.arc, rows = grp.rows,
      every = grp.every, delay = grp.delay, turn = grp.turn }
    if not same then copy.counts = counts[j] end
    out[j] = copy
  end
  for i = 1, en do out[gn + i] = extra[i] end
  return out
end

local leaning = THREAT_SHARE[1] + THREAT_SHARE[2] + THREAT_SHARE[3] + THREAT_SHARE[4] > 0
if leaning then rules.threats = THREATS end

local w = 1
while WAVES[w] do
  local row = WAVES[w]
  local alts, a = {}, 2
  while row[a] do
    local groups = row[a]
    if leaning and w >= LEAN_FROM and w <= LEAN_TO and not LEAN_KEEP[w] then groups = leanAlt(groups) end
    alts[a - 1] = { groups = groups }
    a = a + 1
  end
  roster.waves[w] = { at = (w - 1) * WAVE_TICKS, scale = row[1], alts = alts }
  w = w + 1
end

Content.roster = roster
