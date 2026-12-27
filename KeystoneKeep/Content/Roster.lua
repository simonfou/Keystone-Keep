local addonName, ns = ...

-- The enemy roster of six families, with its 20 waves. Its kinds fill
-- seventeen slots, each a role in one of two halves: the light half (a
-- swarm, a runner, a shooter, a healer, three lesser bosses and an end
-- boss) and the heavy half (a swarm, an armoured swarm, a sapper, a brute,
-- a caster, a summoner, two lesser bosses and an end boss). The murlocs
-- (fast, fragile, many) fill the light half; the Scourge (slow, armoured,
-- with death mechanics) the heavy half; the Defias Brotherhood both, its
-- thieves and their leaders the light half and the Deadmines crew, with its
-- goblin engineering and Westfall's harvest golems, the heavy half; the
-- Riverpaw gnolls and the kobolds of the Elwynn mines the light half only;
-- the ogres (Loch Modan's Mo'grosh clan, a Firegut of the Burning Steppes,
-- a Mosh'Ogg lord and the ogre bosses of the Deadmines, the Stockade and
-- Dire Maul) the heavy half only; the demons of the Burning Legion
-- (Ashenvale's felhounds, felguards, infernals, Mannoroc lashers and Xavian
-- satyrs, with Lord Azrethoc of Desolace, Felwood's Lord Banehollow and
-- Lord Kazzak of the Blasted Lands) the heavy half only. The run's seed
-- draws one of eleven family pairs, each a light half and a heavy half of
-- two families: the murlocs and the Scourge, the Defias and the Scourge,
-- the murlocs and the Defias, the gnolls and kobolds and the Scourge, the
-- gnolls and kobolds and the Defias, the murlocs and the ogres, the Defias
-- and the ogres, the gnolls and kobolds and the ogres, the murlocs and the
-- demons, the Defias and the demons, the gnolls and kobolds and the demons.
-- A wave names slots, and each group spawns its slot's kind under the run's
-- pair; every kind of a slot holds that slot's numbers, so every pair plays
-- the same counts, health, damage and timings. Every enemy walks into
-- contact with the tower: none holds a range, so its ranged damage comes
-- only from the casts it makes on its way in (castFrom). Each wave lists
-- alternatives, one of which the run's seed picks as the wave starts; waves
-- 5, 10 and 15 open on a lesser boss and wave 20 on an end boss, each
-- alternative its own. A class set that runs on this roster references both
-- Content.roster.enemies and Content.roster.waves. Looks and names are
-- presentation, outside this file. docs/enemies.md describes the roster.
-- Distances are in arena units, speeds in 1/256 unit per tick, times in
-- ticks (20 per second).

local Content = ns.Content or {}
ns.Content = Content
local D = ns.Sim.Defs
local Int = ns.Sim.Int
local floorDiv = Int.floorDiv
local check = Content.shared.check
local function min(a, b) if a < b then return a end return b end
local function max(a, b) if a > b then return a end return b end

-- Enemy kinds 50-66: the murlocs and the Scourge.
local FORAGER, COASTRUNNER, HUNTER, ORACLE, RAT = 50, 51, 52, 53, 54
local SKELETON, ZOMBIE, HORROR, BANSHEE, SUMMONER = 55, 56, 57, 58, 59
local MURKDEEP, MURKEYE, RATTLEGORE, SAREVESS, RAS, RAMSTEIN, AKUMAI = 60, 61, 62, 63, 64, 65, 66
-- Enemy kinds 67-83: the Defias, each the kind of its slot above + 17.
local THUG, NIGHTRUNNER, HIGHWAYMAN, SQUALLSHAPER, PIRATE = 67, 68, 69, 70, 71
local WATCHER, ENGINEER, SHREDDER, EVOKER, TASKMASTER = 72, 73, 74, 75, 76
local PADFOOT, THREDD, FOEREAPER, MORTWAKE, GILNID, GREENSKIN, VANCLEEF = 77, 78, 79, 80, 81, 82, 83
-- Enemy kinds 84-87, 94, 95, 97 and 100: the gnolls and kobolds, each the
-- kind of its slot above + 34.
local KOBOLD, OUTRUNNER, SCOUT, MYSTIC = 84, 85, 86, 87
local NARG, SWIFTBITE, BRASHCLAW, HOGGER = 94, 95, 97, 100
-- Enemy kinds 105-110, 113, 115 and 116: the ogres, each the kind of its
-- slot above + 51.
local OGRE, ENFORCER, FIREGUT, OGREBRUTE, OGRESHAMAN, OGRELORD = 105, 106, 107, 108, 109, 110
local RHAHKZOR, HAMHOCK, GORDOK = 113, 115, 116
-- Enemy kinds 122-127, 130, 132 and 133: the demons, each the kind of
-- its slot above + 68.
local HOUND, LESSERFEL, INFERNAL, FELGUARD, LASHER, HELLCALLER = 122, 123, 124, 125, 126, 127
local AZRETHOC, BANEHOLLOW, KAZZAK = 130, 132, 133

local BEAST, UNDEAD, HUMANOID = D.CREATURE_BEAST, D.CREATURE_UNDEAD, D.CREATURE_HUMANOID
local MECHANICAL, DEMON = D.CREATURE_MECHANICAL, D.CREATURE_DEMON
local BOLT, HEAL, SUMMON = D.CAST_BOLT, D.CAST_HEAL, D.CAST_SUMMON
local ELITE, BOSS = D.FLAG_ELITE, D.FLAG_BOSS

-- The rules of the class sets that play this roster: the shared rules,
-- field by field, except that a Skip heals nothing, that a keystone level
-- adds 8%, not 10%, up to level 5, and 2.5% a level above it, and that
-- levels 1 and 2 are eased (keystoneEase).
-- Every body that reaches the tower costs health whatever the build, so
-- a free heal on each Skip would carry a tower that never drafts a wave
-- or two further. Above level 5 the Keep and a build's own branch are
-- full and a level buys only nodes of the other branches, so a smaller
-- step keeps the levels past 5 hard by pressure rather than a wall. The
-- family pairs and the run threats are declared below, with the waves.
local shared = Content.shared.rules
local rules = {
  spawnRadius = shared.spawnRadius, armorK = shared.armorK, rareDraft = shared.rareDraft,
  pointsPerLevel = shared.pointsPerLevel, lowHpBp = shared.lowHpBp, blockBp = shared.blockBp,
  skipHealBp = 0, keystoneBp = 800, keystoneHighFrom = 5, keystoneHighBp = 250,
  -- Keystone affixes: no affix up to +5, and a level that names its affixes
  -- takes no hidden step of its own (keystoneSteps), so that each level is
  -- harder by exactly what it names. Levels past the list keep the rule above.
  -- Fortified (id 1): regular enemies, adds included, +3% health and damage.
  affixes = {
    { id = 1, kind = D.AFFIX_SCALE, from = 6, who = D.AFFIX_REGULAR, hpBp = 300, dmgBp = 300 },
    -- Mortal Wound (id 2): each melee hit the tower takes that is not dodged
    -- cuts its healing 9% more, up to 10 stacks, all lapsing 5 s after the last.
    { id = 2, kind = D.AFFIX_WOUND, from = 7, stepBp = 900, stacks = 10, ticks = 100 },
    -- Bolstering, shown as Battle Shout (id 3): a regular enemy killed by a hit
    -- gives each regular enemy within 20 units a stack, +2% health and melee
    -- damage, up to 5.
    { id = 3, kind = D.AFFIX_BOLSTER, from = 7, bp = 200, stacks = 5, radius = 20 },
    -- Tyrannical (id 4): elites and bosses, +6% health and damage.
    { id = 4, kind = D.AFFIX_SCALE, from = 8, who = D.AFFIX_BOSSES, hpBp = 600, dmgBp = 600 },
    -- Raging, shown as Wild Rage (id 5): a regular or elite enemy at or under the
    -- low mark hits and bolts 40% harder; end bosses are spared.
    { id = 5, kind = D.AFFIX_RAGE, from = 9, bp = 4000 },
  },
  keystoneSteps = { [6] = 0, [7] = 0, [8] = 0, [9] = 0 },
  -- Levels 1 and 2 are the way in: enemy health, damage and cast power at 90%
  -- of the ladder's.
  keystoneEase = { [1] = 9000, [2] = 9000 },
}

local roster = {
  rules = rules,
  kinds = {
    FORAGER = FORAGER, COASTRUNNER = COASTRUNNER, HUNTER = HUNTER, ORACLE = ORACLE, RAT = RAT,
    SKELETON = SKELETON, ZOMBIE = ZOMBIE, HORROR = HORROR, BANSHEE = BANSHEE, SUMMONER = SUMMONER,
    MURKDEEP = MURKDEEP, MURKEYE = MURKEYE, RATTLEGORE = RATTLEGORE, SAREVESS = SAREVESS, RAS = RAS,
    RAMSTEIN = RAMSTEIN, AKUMAI = AKUMAI,
    THUG = THUG, NIGHTRUNNER = NIGHTRUNNER, HIGHWAYMAN = HIGHWAYMAN, SQUALLSHAPER = SQUALLSHAPER, PIRATE = PIRATE,
    WATCHER = WATCHER, ENGINEER = ENGINEER, SHREDDER = SHREDDER, EVOKER = EVOKER, TASKMASTER = TASKMASTER,
    PADFOOT = PADFOOT, THREDD = THREDD, FOEREAPER = FOEREAPER, MORTWAKE = MORTWAKE, GILNID = GILNID,
    GREENSKIN = GREENSKIN, VANCLEEF = VANCLEEF,
    KOBOLD = KOBOLD, OUTRUNNER = OUTRUNNER, SCOUT = SCOUT, MYSTIC = MYSTIC, NARG = NARG, SWIFTBITE = SWIFTBITE,
    BRASHCLAW = BRASHCLAW, HOGGER = HOGGER,
    OGRE = OGRE, ENFORCER = ENFORCER, FIREGUT = FIREGUT, OGREBRUTE = OGREBRUTE, OGRESHAMAN = OGRESHAMAN,
    OGRELORD = OGRELORD, RHAHKZOR = RHAHKZOR, HAMHOCK = HAMHOCK, GORDOK = GORDOK,
    HOUND = HOUND, LESSERFEL = LESSERFEL, INFERNAL = INFERNAL, FELGUARD = FELGUARD, LASHER = LASHER,
    HELLCALLER = HELLCALLER, AZRETHOC = AZRETHOC, BANEHOLLOW = BANEHOLLOW, KAZZAK = KAZZAK,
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
    -- The Defias, each row its slot's row above with its own kind and
    -- creature type, its adds the Defias of the add's slot. The
    -- Brotherhood (light half): the thug and the night runner come in
    -- packs; the highwayman throws a knife from 58; the squallshaper
    -- heals the most hurt within 30, from 58 on.
    { kind = THUG, hp = 20, armor = 0, radius = 2, speed = 160, damage = 2, cooldown = 160, range = 0,
      creature = HUMANOID },
    { kind = NIGHTRUNNER, hp = 25, armor = 0, radius = 2, speed = 320, damage = 2, cooldown = 120, range = 0,
      creature = HUMANOID },
    { kind = HIGHWAYMAN, hp = 35, armor = 0, radius = 2, speed = 160, damage = 4, cooldown = 160, range = 0,
      creature = HUMANOID, castKind = BOLT, castTicks = 10, castEvery = 100, castPower = 5, castFrom = 58 },
    { kind = SQUALLSHAPER, hp = 50, armor = 0, radius = 3, speed = 140, damage = 4, cooldown = 160, range = 0,
      creature = HUMANOID, castKind = HEAL, castTicks = 30, castEvery = 100, castPower = 36, castRange = 30,
      castFrom = 58 },
    -- The Mines (heavy half): the pirate is the swarm, the shredder's
    -- split and Captain Greenskin's call; the harvest watcher an armoured
    -- swarm, the taskmaster's and the Foe Reaper's adds; the goblin
    -- engineer a sapper that dies with its first hit; the shredder dies
    -- into four pirates; the evoker's bolt starts at 50; the taskmaster
    -- calls three watchers wherever he stands.
    { kind = PIRATE, hp = 15, armor = 0, radius = 2, speed = 176, damage = 2, cooldown = 160, range = 0,
      creature = HUMANOID },
    { kind = WATCHER, hp = 24, armor = 25, radius = 2, speed = 128, damage = 3, cooldown = 160, range = 0,
      creature = MECHANICAL },
    { kind = ENGINEER, hp = 60, armor = 0, radius = 3, speed = 96, damage = 40, cooldown = 20, range = 0,
      creature = HUMANOID, fuse = 1 },
    { kind = SHREDDER, hp = 160, armor = 60, radius = 4, speed = 72, damage = 12, cooldown = 80, range = 0,
      creature = MECHANICAL, deathEnemy = PIRATE, deathCount = 4 },
    { kind = EVOKER, hp = 70, armor = 0, radius = 3, speed = 112, damage = 4, cooldown = 160, range = 0,
      creature = HUMANOID, castKind = BOLT, castTicks = 30, castEvery = 140, castPower = 10, castFrom = 50 },
    { kind = TASKMASTER, hp = 90, armor = 20, radius = 3, speed = 100, damage = 4, cooldown = 160, range = 0,
      creature = HUMANOID, castKind = SUMMON, castTicks = 40, castEvery = 160, castEnemy = WATCHER, castCount = 3 },
    -- Lesser bosses: Garrick Padfoot calls six thugs; Bazil Thredd throws
    -- from 58 and dies into five night runners; the Foe Reaper 4000
    -- carries Armor 100 and dies into six watchers; Klaven Mortwake
    -- throws from 58; Gilnid holds Ras Frostwhisper's numbers and leads
    -- wave 10 in his place.
    { kind = PADFOOT, hp = 520, armor = 30, radius = 4, speed = 120, damage = 12, cooldown = 30, range = 0,
      flags = ELITE, creature = HUMANOID, castKind = SUMMON, castTicks = 30, castEvery = 200, castEnemy = THUG,
      castCount = 6 },
    { kind = THREDD, hp = 450, armor = 30, radius = 4, speed = 140, damage = 10, cooldown = 30, range = 0,
      flags = ELITE, creature = HUMANOID, castKind = BOLT, castTicks = 20, castEvery = 80, castPower = 36,
      castFrom = 58, deathEnemy = NIGHTRUNNER, deathCount = 5 },
    { kind = FOEREAPER, hp = 300, armor = 100, radius = 5, speed = 70, damage = 20, cooldown = 40, range = 0,
      flags = ELITE, creature = MECHANICAL, deathEnemy = WATCHER, deathCount = 6 },
    { kind = MORTWAKE, hp = 1000, armor = 30, radius = 4, speed = 100, damage = 8, cooldown = 30, range = 0,
      flags = ELITE, creature = HUMANOID, castKind = BOLT, castTicks = 30, castEvery = 100, castPower = 36,
      castFrom = 58 },
    { kind = GILNID, hp = 2750, armor = 50, radius = 5, speed = 80, damage = 48, cooldown = 40, range = 0,
      flags = ELITE, creature = HUMANOID, castKind = BOLT, castTicks = 40, castEvery = 200, castPower = 58,
      castFrom = 58 },
    -- End bosses: Captain Greenskin calls eight pirates at his spawn and
    -- every 14 s; Edwin VanCleef throws from 58 and strikes at contact.
    { kind = GREENSKIN, hp = 4800, armor = 70, radius = 6, speed = 56, damage = 12, cooldown = 40, range = 0,
      flags = BOSS, creature = HUMANOID, castKind = SUMMON, castTicks = 40, castEvery = 240, castEnemy = PIRATE,
      castCount = 8 },
    { kind = VANCLEEF, hp = 6000, armor = 35, radius = 6, speed = 64, damage = 10, cooldown = 40, range = 0,
      flags = BOSS, creature = HUMANOID, castKind = BOLT, castTicks = 30, castEvery = 140, castPower = 36,
      castFrom = 58 },
    -- Gnolls and kobolds (light half only), each row its slot's murloc row
    -- with its own kind, its adds the gnolls and kobolds of the add's
    -- slot: the kobold miner and the outrunner come in packs; the scout
    -- shoots from 58; the mystic heals the most hurt within 30, from 58
    -- on. Lesser bosses: Narg the Taskmaster calls six kobold miners;
    -- Gruff Swiftbite throws from 58 and dies into five outrunners;
    -- Sergeant Brashclaw throws from 58. End boss: Hogger throws from 58
    -- and strikes at contact.
    { kind = KOBOLD, hp = 20, armor = 0, radius = 2, speed = 160, damage = 2, cooldown = 160, range = 0,
      creature = HUMANOID },
    { kind = OUTRUNNER, hp = 25, armor = 0, radius = 2, speed = 320, damage = 2, cooldown = 120, range = 0,
      creature = HUMANOID },
    { kind = SCOUT, hp = 35, armor = 0, radius = 2, speed = 160, damage = 4, cooldown = 160, range = 0,
      creature = HUMANOID, castKind = BOLT, castTicks = 10, castEvery = 100, castPower = 5, castFrom = 58 },
    { kind = MYSTIC, hp = 50, armor = 0, radius = 3, speed = 140, damage = 4, cooldown = 160, range = 0,
      creature = HUMANOID, castKind = HEAL, castTicks = 30, castEvery = 100, castPower = 36, castRange = 30,
      castFrom = 58 },
    { kind = NARG, hp = 520, armor = 30, radius = 4, speed = 120, damage = 12, cooldown = 30, range = 0,
      flags = ELITE, creature = HUMANOID, castKind = SUMMON, castTicks = 30, castEvery = 200, castEnemy = KOBOLD,
      castCount = 6 },
    { kind = SWIFTBITE, hp = 450, armor = 30, radius = 4, speed = 140, damage = 10, cooldown = 30, range = 0,
      flags = ELITE, creature = HUMANOID, castKind = BOLT, castTicks = 20, castEvery = 80, castPower = 36,
      castFrom = 58, deathEnemy = OUTRUNNER, deathCount = 5 },
    { kind = BRASHCLAW, hp = 1000, armor = 30, radius = 4, speed = 100, damage = 8, cooldown = 30, range = 0,
      flags = ELITE, creature = HUMANOID, castKind = BOLT, castTicks = 30, castEvery = 100, castPower = 36,
      castFrom = 58 },
    { kind = HOGGER, hp = 6000, armor = 35, radius = 6, speed = 64, damage = 10, cooldown = 40, range = 0,
      flags = BOSS, creature = HUMANOID, castKind = BOLT, castTicks = 30, castEvery = 140, castPower = 36,
      castFrom = 58 },
    -- Ogres (heavy half only), each row its slot's Scourge row with its
    -- own kind, its adds the ogres of the add's slot: the Mo'grosh ogre is
    -- the swarm, the brute's split and King Gordok's call; the enforcer an
    -- armoured swarm, the Mosh'Ogg lord's and Rhahk'Zor's adds; the Firegut
    -- ogre a sapper that dies with its first hit; the brute dies into four
    -- ogres; the shaman's bolt starts at 50; the lord calls three
    -- enforcers wherever he stands. Lesser bosses: Rhahk'Zor carries Armor
    -- 100 and dies into six enforcers; Hamhock holds Ras Frostwhisper's
    -- numbers and leads wave 10 in his place. End boss: King Gordok calls
    -- eight ogres at his spawn and every 14 s.
    { kind = OGRE, hp = 15, armor = 0, radius = 2, speed = 176, damage = 2, cooldown = 160, range = 0,
      creature = HUMANOID },
    { kind = ENFORCER, hp = 24, armor = 25, radius = 2, speed = 128, damage = 3, cooldown = 160, range = 0,
      creature = HUMANOID },
    { kind = FIREGUT, hp = 60, armor = 0, radius = 3, speed = 96, damage = 40, cooldown = 20, range = 0,
      creature = HUMANOID, fuse = 1 },
    { kind = OGREBRUTE, hp = 160, armor = 60, radius = 4, speed = 72, damage = 12, cooldown = 80, range = 0,
      creature = HUMANOID, deathEnemy = OGRE, deathCount = 4 },
    { kind = OGRESHAMAN, hp = 70, armor = 0, radius = 3, speed = 112, damage = 4, cooldown = 160, range = 0,
      creature = HUMANOID, castKind = BOLT, castTicks = 30, castEvery = 140, castPower = 10, castFrom = 50 },
    { kind = OGRELORD, hp = 90, armor = 20, radius = 3, speed = 100, damage = 4, cooldown = 160, range = 0,
      creature = HUMANOID, castKind = SUMMON, castTicks = 40, castEvery = 160, castEnemy = ENFORCER, castCount = 3 },
    { kind = RHAHKZOR, hp = 300, armor = 100, radius = 5, speed = 70, damage = 20, cooldown = 40, range = 0,
      flags = ELITE, creature = HUMANOID, deathEnemy = ENFORCER, deathCount = 6 },
    { kind = HAMHOCK, hp = 2750, armor = 50, radius = 5, speed = 80, damage = 48, cooldown = 40, range = 0,
      flags = ELITE, creature = HUMANOID, castKind = BOLT, castTicks = 40, castEvery = 200, castPower = 58,
      castFrom = 58 },
    { kind = GORDOK, hp = 4800, armor = 70, radius = 6, speed = 56, damage = 12, cooldown = 40, range = 0,
      flags = BOSS, creature = HUMANOID, castKind = SUMMON, castTicks = 40, castEvery = 240, castEnemy = OGRE,
      castCount = 8 },
    -- Demons (heavy half only), each row its slot's Scourge row with its
    -- own kind, its creature type (Demon, the Legion hound swarm included)
    -- and its adds the demons of the add's slot: the Legion hound is the
    -- swarm, the felguard's split and Lord Kazzak's call; the lesser
    -- felguard an armoured swarm, the Xavian hellcaller's and Lord
    -- Azrethoc's adds; the searing infernal a sapper that dies with its
    -- first hit; the felguard dies into four hounds; the Mannoroc lasher's
    -- bolt starts at 50; the hellcaller calls three lesser felguards
    -- wherever it stands. Lesser bosses: Lord Azrethoc carries Armor 100
    -- and dies into six lesser felguards; Lord Banehollow holds Ras
    -- Frostwhisper's numbers and leads wave 10 in his place. End boss: Lord
    -- Kazzak calls eight hounds at his spawn and every 14 s.
    { kind = HOUND, hp = 15, armor = 0, radius = 2, speed = 176, damage = 2, cooldown = 160, range = 0,
      creature = DEMON },
    { kind = LESSERFEL, hp = 24, armor = 25, radius = 2, speed = 128, damage = 3, cooldown = 160, range = 0,
      creature = DEMON },
    { kind = INFERNAL, hp = 60, armor = 0, radius = 3, speed = 96, damage = 40, cooldown = 20, range = 0,
      creature = DEMON, fuse = 1 },
    { kind = FELGUARD, hp = 160, armor = 60, radius = 4, speed = 72, damage = 12, cooldown = 80, range = 0,
      creature = DEMON, deathEnemy = HOUND, deathCount = 4 },
    { kind = LASHER, hp = 70, armor = 0, radius = 3, speed = 112, damage = 4, cooldown = 160, range = 0,
      creature = DEMON, castKind = BOLT, castTicks = 30, castEvery = 140, castPower = 10, castFrom = 50 },
    { kind = HELLCALLER, hp = 90, armor = 20, radius = 3, speed = 100, damage = 4, cooldown = 160, range = 0,
      creature = DEMON, castKind = SUMMON, castTicks = 40, castEvery = 160, castEnemy = LESSERFEL, castCount = 3 },
    { kind = AZRETHOC, hp = 300, armor = 100, radius = 5, speed = 70, damage = 20, cooldown = 40, range = 0,
      flags = ELITE, creature = DEMON, deathEnemy = LESSERFEL, deathCount = 6 },
    { kind = BANEHOLLOW, hp = 2750, armor = 50, radius = 5, speed = 80, damage = 48, cooldown = 40, range = 0,
      flags = ELITE, creature = DEMON, castKind = BOLT, castTicks = 40, castEvery = 200, castPower = 58,
      castFrom = 58 },
    { kind = KAZZAK, hp = 4800, armor = 70, radius = 6, speed = 56, damage = 12, cooldown = 40, range = 0,
      flags = BOSS, creature = DEMON, castKind = SUMMON, castTicks = 40, castEvery = 240, castEnemy = HOUND,
      castCount = 8 },
  },
  waves = {},
}

-- The slots, and the kind that fills each under each family pair, pair 1
-- first: the murlocs and the Scourge, then the Defias and the Scourge, the
-- murlocs and the Defias, the gnolls and kobolds and the Scourge, the
-- gnolls and kobolds and the Defias, the murlocs and the ogres, the Defias
-- and the ogres, the gnolls and kobolds and the ogres, the murlocs and the
-- demons, the Defias and the demons, and the gnolls and kobolds and the
-- demons. The light half: SW1 the swarm, RUN the runner (twice a swarmer's
-- speed), SHO the shooter, HEA the healer; L5S and L5X the lesser bosses of
-- wave 5 (a summoner, a shooter that dies into runners), L15 wave 15's, L20
-- an end boss. The heavy half: SW2 the swarm, ARM the armoured swarm, SAP
-- the sapper, BRU the brute (dies into SW2), CAS the caster, SUM the
-- summoner (calls ARM); H5 wave 5's lesser boss (dies into ARM), H10 wave
-- 10's, H20 an end boss (calls SW2). A summon or death spawn stays in its
-- half, so a pair's fill of a half is one family's.
local SW1, RUN, SHO, HEA, SW2, ARM, SAP, BRU, CAS, SUM = 1, 2, 3, 4, 5, 6, 7, 8, 9, 10
local L5S, L5X, H5, L15, H10, H20, L20 = 11, 12, 13, 14, 15, 16, 17
local SLOTS = 17
local PAIRS = 11
local FILL = {
  [SW1] = { FORAGER, THUG, FORAGER, KOBOLD, KOBOLD, FORAGER, THUG, KOBOLD, FORAGER, THUG, KOBOLD },
  [RUN] = { COASTRUNNER, NIGHTRUNNER, COASTRUNNER, OUTRUNNER, OUTRUNNER, COASTRUNNER, NIGHTRUNNER, OUTRUNNER,
    COASTRUNNER, NIGHTRUNNER, OUTRUNNER },
  [SHO] = { HUNTER, HIGHWAYMAN, HUNTER, SCOUT, SCOUT, HUNTER, HIGHWAYMAN, SCOUT, HUNTER, HIGHWAYMAN, SCOUT },
  [HEA] = { ORACLE, SQUALLSHAPER, ORACLE, MYSTIC, MYSTIC, ORACLE, SQUALLSHAPER, MYSTIC, ORACLE, SQUALLSHAPER,
    MYSTIC },
  [SW2] = { RAT, RAT, PIRATE, RAT, PIRATE, OGRE, OGRE, OGRE, HOUND, HOUND, HOUND },
  [ARM] = { SKELETON, SKELETON, WATCHER, SKELETON, WATCHER, ENFORCER, ENFORCER, ENFORCER, LESSERFEL, LESSERFEL,
    LESSERFEL },
  [SAP] = { ZOMBIE, ZOMBIE, ENGINEER, ZOMBIE, ENGINEER, FIREGUT, FIREGUT, FIREGUT, INFERNAL, INFERNAL, INFERNAL },
  [BRU] = { HORROR, HORROR, SHREDDER, HORROR, SHREDDER, OGREBRUTE, OGREBRUTE, OGREBRUTE, FELGUARD, FELGUARD,
    FELGUARD },
  [CAS] = { BANSHEE, BANSHEE, EVOKER, BANSHEE, EVOKER, OGRESHAMAN, OGRESHAMAN, OGRESHAMAN, LASHER, LASHER,
    LASHER },
  [SUM] = { SUMMONER, SUMMONER, TASKMASTER, SUMMONER, TASKMASTER, OGRELORD, OGRELORD, OGRELORD, HELLCALLER,
    HELLCALLER, HELLCALLER },
  [L5S] = { MURKDEEP, PADFOOT, MURKDEEP, NARG, NARG, MURKDEEP, PADFOOT, NARG, MURKDEEP, PADFOOT, NARG },
  [L5X] = { MURKEYE, THREDD, MURKEYE, SWIFTBITE, SWIFTBITE, MURKEYE, THREDD, SWIFTBITE, MURKEYE, THREDD,
    SWIFTBITE },
  [H5] = { RATTLEGORE, RATTLEGORE, FOEREAPER, RATTLEGORE, FOEREAPER, RHAHKZOR, RHAHKZOR, RHAHKZOR, AZRETHOC,
    AZRETHOC, AZRETHOC },
  [L15] = { SAREVESS, MORTWAKE, SAREVESS, BRASHCLAW, BRASHCLAW, SAREVESS, MORTWAKE, BRASHCLAW, SAREVESS,
    MORTWAKE, BRASHCLAW },
  [H10] = { RAS, RAS, GILNID, RAS, GILNID, HAMHOCK, HAMHOCK, HAMHOCK, BANEHOLLOW, BANEHOLLOW, BANEHOLLOW },
  [H20] = { RAMSTEIN, RAMSTEIN, GREENSKIN, RAMSTEIN, GREENSKIN, GORDOK, GORDOK, GORDOK, KAZZAK, KAZZAK, KAZZAK },
  [L20] = { AKUMAI, VANCLEEF, AKUMAI, HOGGER, HOGGER, AKUMAI, VANCLEEF, HOGGER, AKUMAI, VANCLEEF, HOGGER },
}
rules.pairs = PAIRS

-- Each roster row by kind, and the slot each kind fills.
local ROW, KIND_SLOT = {}, {}
local enemyN = 0
while roster.enemies[enemyN + 1] do
  enemyN = enemyN + 1
  ROW[roster.enemies[enemyN].kind] = roster.enemies[enemyN]
end
for s = 1, SLOTS do
  for p = 1, PAIRS do
    local kind = FILL[s][p]
    -- A row a cell short leaves kind nil, which ".." cannot join; the
    -- simulation's sandbox and lint forbid tostring.
    check(ROW[kind] ~= nil, "slot " .. s .. ": kind " .. (kind or "nil") .. " has no row")
    check(KIND_SLOT[kind] == nil or KIND_SLOT[kind] == s, "kind " .. kind .. " fills two slots")
    KIND_SLOT[kind] = s
  end
end
for i = 1, enemyN do
  check(KIND_SLOT[roster.enemies[i].kind] ~= nil, "kind " .. roster.enemies[i].kind .. " fills no slot")
end
-- Counts are shared by every pair, so each kind of a slot holds the
-- numbers of the slot's pair 1 kind, field for field, but its kind and
-- creature type; its summon and death spawn are the same slot's kind
-- under the same pair.
for s = 1, SLOTS do
  local ref = ROW[FILL[s][1]]
  for p = 2, PAIRS do
    local e = ROW[FILL[s][p]]
    local a, an = Int.sortedKeys(ref)
    local b, bn = Int.sortedKeys(e)
    check(an == bn, "kind " .. e.kind .. ": not the fields of kind " .. ref.kind)
    for i = 1, an do
      local f = a[i]
      check(b[i] == f, "kind " .. e.kind .. ": not the fields of kind " .. ref.kind)
      if f == "castEnemy" or f == "deathEnemy" then
        check(e[f] == FILL[KIND_SLOT[ref[f]]][p], "kind " .. e.kind .. ": its " .. f .. " is not its pair's")
      elseif f ~= "kind" and f ~= "creature" then
        check(e[f] == ref[f], "kind " .. e.kind .. ": its " .. f .. " differs from kind " .. ref.kind .. "'s")
      end
    end
  end
end

-- A wave group: its slot, count, bodies per pack, ticks between its pack
-- events and its first event's delay; turn, if given, centres each event
-- that many rays from the wave's previous one (128: the opposite side).
-- A pack spawns as one row, each body on a ray of its own, at least
-- PACK_GAP rays from its neighbours: the pack's arc (half its width, in
-- rays of 256) is the least that spread gives that gap. Bodies on rays of
-- their own never walk onto one another's position, and at the default
-- window bodies 3 rays apart stay more than a pixel apart down to the
-- contact ring.
local PACK_GAP = 3
local function g(slot, count, pack, every, delay, turn)
  local arc = 0
  if pack > 1 then arc = floorDiv(PACK_GAP * (pack - 1) + 1, 2) end
  return { slot = slot, count = count, pack = pack, arc = arc, rows = pack, every = every, delay = delay,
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
-- turn their second group to the opposite side; under a pair of two
-- families, the two sides are one family each.
local WAVE_TICKS = 600
local WAVES = {
  -- 1: Tide, Plague, Two shores
  { 16000,
    { g(SW1, 48, 8, 60, 40), g(RUN, 4, 4, 1, 0) },
    { g(SW2, 56, 8, 51, 40), g(ARM, 6, 6, 1, 20) },
    { g(SW1, 40, 8, 72, 40), g(SW2, 16, 8, 180, 40, 128) } },
  -- 2: Rush, Ossuary, Scramble
  { 16000,
    { g(SW1, 32, 8, 90, 40), g(RUN, 16, 4, 100, 0) },
    { g(SW2, 32, 8, 90, 40), g(ARM, 18, 6, 126, 20) },
    { g(SW2, 48, 8, 60, 40), g(RUN, 12, 4, 133, 0) } },
  -- 3: Volley, Spear wall, Flood
  { 16000,
    { g(SW1, 40, 8, 72, 40), g(SHO, 6, 3, 160, 80), g(RUN, 4, 4, 1, 0) },
    { g(SW2, 40, 8, 72, 40), g(ARM, 12, 6, 190, 20), g(SHO, 6, 3, 160, 80) },
    { g(SW1, 32, 8, 90, 40), g(SW2, 32, 8, 90, 40, 128) } },
  -- 4: Wall, Rot, Shoal
  { 16000,
    { g(SW2, 40, 8, 72, 40), g(BRU, 2, 1, 200, 0) },
    { g(SW2, 48, 8, 60, 40), g(BRU, 1, 1, 1, 0), g(RUN, 4, 4, 1, 0) },
    { g(SW1, 40, 8, 72, 40), g(SHO, 6, 3, 160, 80), g(RUN, 8, 4, 200, 0) } },
  -- 5: L5S: Tide, H5: Ossuary, L5X: Rush
  { 16000,
    { g(L5S, 1, 1, 1, 0), g(SW1, 60, 10, 60, 40), g(RUN, 8, 4, 200, 0) },
    { g(H5, 1, 1, 1, 0), g(SW2, 30, 10, 120, 40), g(ARM, 24, 6, 95, 20) },
    { g(L5X, 1, 1, 1, 0), g(SW1, 40, 10, 90, 40), g(RUN, 20, 4, 80, 0) } },
  -- 6: Wail, Volley, Graveyard
  { 16000,
    { g(SW1, 20, 10, 180, 40), g(CAS, 6, 2, 93, 120), g(ARM, 16, 8, 190, 20) },
    { g(SW1, 50, 10, 72, 40), g(SHO, 9, 3, 106, 80), g(RUN, 5, 5, 1, 0) },
    { g(SW2, 30, 10, 120, 40), g(CAS, 4, 2, 140, 120), g(BRU, 1, 1, 1, 0),
      g(ARM, 8, 8, 1, 20) } },
  -- 7: Oracle tide, Wail, Scramble
  { 16000,
    { g(SW1, 60, 10, 60, 40), g(HEA, 2, 1, 130, 140), g(SHO, 6, 3, 160, 80) },
    { g(SW1, 30, 10, 120, 40), g(CAS, 6, 2, 93, 120), g(ARM, 16, 8, 190, 20) },
    { g(SW2, 70, 10, 51, 40), g(RUN, 15, 5, 133, 0) } },
  -- 8: Rot, Shoal, Burst
  { 16000,
    { g(SW2, 60, 10, 60, 40), g(BRU, 1, 1, 1, 0), g(SAP, 3, 1, 100, 100),
      g(RUN, 5, 5, 1, 0) },
    { g(SW1, 40, 10, 90, 40), g(SHO, 9, 3, 106, 80), g(RUN, 10, 5, 200, 0),
      g(HEA, 2, 1, 130, 140) },
    { g(SW1, 50, 10, 72, 40), g(SAP, 3, 1, 100, 100), g(RUN, 15, 5, 133, 0) } },
  -- 9: Necropolis, Wall, Oracle tide
  { 16000,
    { g(SW2, 48, 12, 90, 40), g(SUM, 2, 1, 130, 140), g(CAS, 4, 2, 140, 120),
      g(ARM, 16, 8, 190, 20) },
    { g(SW2, 48, 12, 90, 40), g(BRU, 2, 1, 200, 0), g(CAS, 4, 2, 140, 120) },
    { g(SW1, 60, 12, 72, 40), g(HEA, 3, 1, 86, 140), g(SHO, 6, 3, 160, 80) } },
  -- 10: H10: Necropolis, H10: Volley, H10: Shoal
  { 16000,
    { g(H10, 1, 1, 1, 0), g(SW2, 48, 12, 90, 40), g(SUM, 2, 1, 130, 140),
      g(CAS, 4, 2, 140, 120), g(ARM, 16, 8, 190, 20) },
    { g(H10, 1, 1, 1, 0), g(SW1, 60, 12, 72, 40), g(SHO, 12, 4, 106, 80),
      g(RUN, 10, 5, 200, 0) },
    { g(H10, 1, 1, 1, 0), g(SW1, 72, 12, 60, 40), g(SHO, 12, 4, 106, 80),
      g(RUN, 10, 5, 200, 0), g(HEA, 2, 1, 130, 140) } },
  -- 11: Flood, Graveyard, Burst
  { 16000,
    { g(SW1, 60, 12, 72, 40), g(SW2, 48, 12, 90, 40, 128) },
    { g(SW2, 48, 12, 90, 40), g(CAS, 4, 2, 140, 120), g(BRU, 1, 1, 1, 0),
      g(ARM, 20, 10, 190, 20) },
    { g(SW1, 60, 12, 72, 40), g(SAP, 4, 1, 75, 100), g(RUN, 18, 6, 133, 0) } },
  -- 12: Spear wall, Oracle tide, Rot
  { 16000,
    { g(SW2, 60, 12, 72, 40), g(ARM, 20, 10, 190, 20), g(SHO, 12, 4, 106, 80) },
    { g(SW1, 72, 12, 60, 40), g(HEA, 4, 2, 130, 140), g(SHO, 8, 4, 160, 80) },
    { g(SW2, 72, 12, 60, 40), g(BRU, 1, 1, 1, 0), g(SAP, 6, 2, 100, 100),
      g(RUN, 6, 6, 1, 0) } },
  -- 13: Wall, Pincer, Wail
  { 16000,
    { g(SW2, 70, 14, 72, 40), g(BRU, 2, 1, 200, 0), g(CAS, 6, 2, 93, 120) },
    { g(SW1, 42, 14, 120, 40), g(SW2, 56, 14, 90, 40, 128), g(SAP, 4, 2, 150, 100),
      g(SHO, 8, 4, 160, 80) },
    { g(SW1, 42, 14, 120, 40), g(CAS, 8, 2, 70, 120), g(ARM, 20, 10, 190, 20) } },
  -- 14: Necropolis, Shoal, Burst
  { 16000,
    { g(SW2, 56, 14, 90, 40), g(SUM, 4, 2, 130, 140), g(CAS, 4, 2, 140, 120),
      g(ARM, 20, 10, 190, 20) },
    { g(SW1, 56, 14, 90, 40), g(SHO, 12, 4, 106, 80), g(RUN, 18, 6, 133, 0),
      g(HEA, 4, 2, 130, 140) },
    { g(SW1, 70, 14, 72, 40), g(SAP, 6, 2, 100, 100), g(RUN, 18, 6, 133, 0) } },
  -- 15: L15: Rot, L5S: Graveyard, H5: Oracle tide
  { 16330,
    { g(L15, 1, 1, 1, 0), g(SW2, 98, 14, 51, 40), g(BRU, 1, 1, 1, 0),
      g(SAP, 6, 2, 100, 100), g(RUN, 6, 6, 1, 0) },
    { g(L5S, 1, 1, 1, 0), g(SW2, 98, 14, 51, 40), g(CAS, 6, 2, 93, 120),
      g(BRU, 1, 1, 1, 0), g(ARM, 20, 10, 190, 20) },
    { g(H5, 1, 1, 1, 0), g(SW1, 112, 14, 45, 40), g(HEA, 4, 2, 130, 140),
      g(SHO, 12, 4, 106, 80) } },
  -- 16: Pincer, Wall, Volley
  { 16675,
    { g(SW1, 56, 14, 90, 40), g(SW2, 56, 14, 90, 40, 128), g(SAP, 4, 2, 150, 100),
      g(SHO, 8, 4, 160, 80) },
    { g(SW2, 98, 14, 51, 40), g(BRU, 2, 1, 200, 0), g(CAS, 6, 2, 93, 120) },
    { g(SW1, 70, 14, 72, 40), g(SHO, 20, 4, 64, 80), g(RUN, 14, 7, 200, 0) } },
  -- 17: Graveyard, Oracle tide, Flood
  { 17020,
    { g(SW2, 80, 16, 72, 40), g(CAS, 6, 2, 93, 120), g(BRU, 1, 1, 1, 0),
      g(ARM, 24, 12, 190, 20) },
    { g(SW1, 96, 16, 60, 40), g(HEA, 6, 2, 86, 140), g(SHO, 12, 4, 106, 80) },
    { g(SW1, 80, 16, 72, 40), g(SW2, 80, 16, 72, 40, 128) } },
  -- 18: Necropolis, Burst, Shoal
  { 17365,
    { g(SW2, 80, 16, 72, 40), g(SUM, 4, 2, 130, 140), g(CAS, 6, 2, 93, 120),
      g(ARM, 24, 12, 190, 20) },
    { g(SW1, 80, 16, 72, 40), g(SAP, 8, 2, 75, 100), g(RUN, 28, 7, 100, 0) },
    { g(SW1, 80, 16, 72, 40), g(SHO, 16, 4, 80, 80), g(RUN, 21, 7, 133, 0),
      g(HEA, 4, 2, 130, 140) } },
  -- 19: Pincer, Rot, Wail
  { 17710,
    { g(SW1, 48, 16, 120, 40), g(SW2, 80, 16, 72, 40, 128), g(SAP, 6, 2, 100, 100),
      g(SHO, 12, 4, 106, 80) },
    { g(SW2, 128, 16, 45, 40), g(BRU, 1, 1, 1, 0), g(SAP, 8, 2, 75, 100),
      g(RUN, 14, 7, 200, 0) },
    { g(SW1, 64, 16, 90, 40), g(CAS, 12, 2, 46, 120), g(ARM, 36, 12, 126, 20) } },
  -- 20: H20: Necropolis, H20: Shoal, L20: Oracle tide, L20: Graveyard;
  -- four alternatives, so each end boss slot comes in half the runs.
  { 18055,
    { g(H20, 1, 1, 1, 0), g(SW2, 80, 16, 72, 40), g(SUM, 2, 2, 1, 140),
      g(CAS, 4, 2, 140, 120), g(ARM, 12, 12, 1, 20) },
    { g(H20, 1, 1, 1, 0), g(SW1, 48, 16, 120, 40), g(SHO, 12, 4, 106, 80),
      g(RUN, 14, 7, 200, 0), g(HEA, 2, 2, 1, 140) },
    { g(L20, 1, 1, 1, 0), g(SW1, 80, 16, 72, 40), g(HEA, 4, 2, 130, 140),
      g(SHO, 8, 4, 160, 80) },
    { g(L20, 1, 1, 1, 0), g(SW2, 64, 16, 90, 40), g(CAS, 4, 2, 140, 120),
      g(BRU, 1, 1, 1, 0), g(ARM, 12, 12, 1, 20) } },
}

-- Run threats. The run's seed draws one of four as the run starts, and
-- the starter draft names it: from wave LEAN_FROM to LEAN_TO, every
-- alternative gives the threat's enemies a share of its escort's
-- effective health (its groups but the boss's), taken from the groups of
-- the other threats in proportion and in whole packs, and given to the
-- threat's own package. A threat's enemies are those its answer is asked
-- of: area damage (swarms), an interrupt or a kill order (casters, the
-- summoner among them), a kill before contact or a sure block (sappers),
-- Armor cuts and single-target damage (brutes). A threat names slots, so
-- it holds the same enemies' numbers under every pair. THREAT_SHARE 0
-- reads the waves without threats.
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
local SLOT_THREAT = {
  [SW1] = SWARMS, [RUN] = SWARMS, [SW2] = SWARMS,
  [SHO] = CASTERS, [HEA] = CASTERS, [CAS] = CASTERS, [SUM] = CASTERS,
  [SAP] = SAPPERS,
  [BRU] = BRUTES, [ARM] = BRUTES,
}
-- Each regular kind's threat, its slot's.
local KIND_THREAT = {}
for s = 1, SLOTS do
  if SLOT_THREAT[s] then
    for p = 1, PAIRS do KIND_THREAT[FILL[s][p]] = SLOT_THREAT[s] end
  end
end
roster.threatKinds = KIND_THREAT

-- Effective health of one body of a kind before the wave scale, in
-- health x (Armor + 100), its death spawns included; and of a slot, its
-- kinds' (each kind of a slot holds the same).
local EH = {}
for i = 1, enemyN do
  local e = roster.enemies[i]
  EH[e.kind] = e.hp * (e.armor + 100)
end
for i = 1, enemyN do
  local e = roster.enemies[i]
  if e.deathEnemy then EH[e.kind] = EH[e.kind] + e.deathCount * EH[e.deathEnemy] end
end
local SLOT_EH = {}
for s = 1, SLOTS do
  SLOT_EH[s] = EH[FILL[s][1]]
  for p = 2, PAIRS do check(EH[FILL[s][p]] == SLOT_EH[s], "slot " .. s .. ": its kinds' effective health differs") end
end

-- A package group of n bodies of slot in packs of pack, its events spread
-- from delay to tick 400 at most.
local function packGroup(slot, n, pack, delay)
  local events = floorDiv(n, pack)
  local every = 1
  if events > 1 then every = min(200, floorDiv(400 - delay, events - 1)) end
  return g(slot, n, pack, every, delay)
end

-- The whole packs of slot nearest to effective health eh.
local function roundPacks(eh, slot, pack)
  return pack * floorDiv(2 * eh + SLOT_EH[slot] * pack, 2 * SLOT_EH[slot] * pack)
end

-- Threat t's package of effective health eh in an alternative whose
-- first swarm group is of swarmSlot in packs of swarmPack: its groups, in
-- order, and their effective health. A caster, sapper or brute package
-- holds at least its minimum (a caster pair, a sapper, a brute), so that
-- the threat shows in every leaning wave.
local function package(t, eh, swarmSlot, swarmPack)
  local out, n, total = {}, 0, 0
  local function add(slot, c, pack, delay)
    if c > 0 then
      n = n + 1
      out[n] = packGroup(slot, c, pack, delay)
      total = total + c * SLOT_EH[slot]
    end
  end
  local least = THREAT_MIN_PACKS
  if t == SWARMS then
    add(swarmSlot, roundPacks(eh, swarmSlot, swarmPack), swarmPack, 40)
  elseif t == CASTERS then
    local half = floorDiv(eh, 2)
    add(CAS, max(roundPacks(half, CAS, 2), 2 * least), 2, 120)
    add(SHO, roundPacks(eh - half, SHO, 3), 3, 80)
  elseif t == SAPPERS then
    local c = roundPacks(eh, SAP, 2)
    if c > 0 then add(SAP, c, 2, 100) else add(SAP, least, 1, 100) end
  else
    local brutes = max(roundPacks(floorDiv(eh, 2), BRU, 1), least)
    add(BRU, brutes, 1, 0)
    if eh > brutes * SLOT_EH[BRU] then add(ARM, roundPacks(eh - brutes * SLOT_EH[BRU], ARM, 8), 8, 20) end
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
  local swarmSlot, swarmPack = 0, 8
  local escort = 0
  for j = 1, gn do
    local grp = groups[j]
    if SLOT_THREAT[grp.slot] then escort = escort + grp.count * SLOT_EH[grp.slot] end
    if SLOT_THREAT[grp.slot] == SWARMS and swarmSlot == 0 and grp.slot ~= RUN then
      swarmSlot, swarmPack = grp.slot, grp.pack
    end
  end
  if swarmSlot == 0 then swarmSlot = SW2 end
  for t = 1, THREATS do
    local donors = 0
    for j = 1, gn do
      local k = SLOT_THREAT[groups[j].slot]
      if k and k ~= t then donors = donors + groups[j].count * SLOT_EH[groups[j].slot] end
    end
    -- The package weighs the share it takes; what its minimum adds past
    -- that weight the donors give health for health.
    local share = floorDiv(escort * THREAT_SHARE[t], 10000)
    local want = floorDiv(share * 10000, THREAT_WEIGHT[t])
    local list, ln, pkg = package(t, want, swarmSlot, swarmPack)
    local take = min(share + max(0, pkg - want), donors)
    local removed = 0
    for j = 1, gn do
      local grp = groups[j]
      local k = SLOT_THREAT[grp.slot]
      local c = grp.count
      if k and k ~= t and donors > 0 then
        c = grp.pack * floorDiv(2 * grp.count * (donors - take) + donors * grp.pack, 2 * donors * grp.pack)
        if j == 1 and c == 0 then c = grp.pack end
      end
      counts[j][t] = c
      removed = removed + (grp.count - c) * SLOT_EH[grp.slot]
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
    local copy = { slot = grp.slot, count = grp.count, pack = grp.pack, arc = grp.arc, rows = grp.rows,
      every = grp.every, delay = grp.delay, turn = grp.turn }
    if not same then copy.counts = counts[j] end
    out[j] = copy
  end
  for i = 1, en do out[gn + i] = extra[i] end
  return out
end

-- The groups as the content lists them: each names its slot's kind under
-- each pair (enemies), in a list of its own.
local function filled(groups)
  local out, j = {}, 1
  while groups[j] do
    local grp = groups[j]
    local kinds = {}
    for p = 1, PAIRS do kinds[p] = FILL[grp.slot][p] end
    out[j] = { enemies = kinds, count = grp.count, counts = grp.counts, pack = grp.pack, arc = grp.arc,
      rows = grp.rows, every = grp.every, delay = grp.delay, turn = grp.turn }
    j = j + 1
  end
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
    alts[a - 1] = { groups = filled(groups) }
    a = a + 1
  end
  roster.waves[w] = { at = (w - 1) * WAVE_TICKS, scale = row[1], alts = alts }
  w = w + 1
end

Content.roster = roster
