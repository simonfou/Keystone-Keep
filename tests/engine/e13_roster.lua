-- The roster of Content/Roster.lua as content: its rows (kinds, flags,
-- creature types, the contact rule), its summons and death spawns, the
-- kinds each group names under each family pair, each wave's
-- alternatives with their bodies, effective health and bosses (read
-- under pair 1, the murlocs and the Scourge; the other pairs fill the
-- same slots),
-- each group's schedule, the packs' timing and spacing, the two-sided
-- shapes and which pack each turned one lands opposite, a pinned hash,
-- the bosses the balance tools read; then whole runs on fixture towers
-- (one that cannot fall and kills, one that falls early, one that never
-- kills):
-- determinism, exact restores, the alternatives two seeds draw, the
-- world's entity limit, the win on the drawn pair's end boss; the tick time
-- with 500 bodies of the busiest wave; and the boss-alone margin against
-- each end boss. Every tower is a fixture of its own, registered at load
-- as Content.sets.RO_*; no class content is read.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local World, Effect, Rng, Int = Sim.World, Sim.Effect, Sim.Rng, Sim.Int
local test, eq, check, fp = T.test, T.eq, T.check, T.fp
local Balance = T.Balance

local R = ns.Content.roster
local K = R.kinds
-- The roster under family pair 1 alone (Balance.pairContent): each group
-- names its pair 1 kind as its enemy.
local R1 = Balance.pairContent(R, 1)
local SUB = World.SUB
local NEAR = { { filter = D.F_ANY, score = D.S_NEAREST } }

-- The roster's pinned content hash (Sim.contentHash of Content.roster).
-- Update only with a deliberate change to the roster.
local ROSTER_HASH = 4310055199100900

-- Every row, field by field: kind, hp, armor, radius, speed, damage,
-- cooldown, range, flags, creature, castKind, castTicks, castEvery,
-- castPower, castRange, castEnemy, castCount, castFrom, deathEnemy,
-- deathCount, fuse (0 for a field the row leaves out).
local FIELDS = { "kind", "hp", "armor", "radius", "speed", "damage", "cooldown", "range", "flags", "creature",
  "castKind", "castTicks", "castEvery", "castPower", "castRange", "castEnemy", "castCount", "castFrom",
  "deathEnemy", "deathCount", "fuse" }
local ROWS = {
  "FORAGER 50 20 0 2 160 2 160 0 0 7 0 0 0 0 0 0 0 0 0 0 0",
  "COASTRUNNER 51 25 0 2 320 2 120 0 0 7 0 0 0 0 0 0 0 0 0 0 0",
  "HUNTER 52 35 0 2 160 4 160 0 0 7 1 10 100 5 0 0 0 58 0 0 0",
  "ORACLE 53 50 0 3 140 4 160 0 0 7 2 30 100 36 30 0 0 58 0 0 0",
  "RAT 54 15 0 2 176 2 160 0 0 1 0 0 0 0 0 0 0 0 0 0 0",
  "SKELETON 55 24 25 2 128 3 160 0 0 6 0 0 0 0 0 0 0 0 0 0 0",
  "ZOMBIE 56 60 0 3 96 40 20 0 0 6 0 0 0 0 0 0 0 0 0 0 1",
  "HORROR 57 160 60 4 72 12 80 0 0 6 0 0 0 0 0 0 0 0 54 4 0",
  "BANSHEE 58 70 0 3 112 4 160 0 0 6 1 30 140 10 0 0 0 50 0 0 0",
  "SUMMONER 59 90 20 3 100 4 160 0 0 6 3 40 160 0 0 55 3 0 0 0 0",
  "MURKDEEP 60 520 30 4 120 12 30 0 1 7 3 30 200 0 0 50 6 0 0 0 0",
  "MURKEYE 61 450 30 4 140 10 30 0 1 7 1 20 80 36 0 0 0 58 51 5 0",
  "RATTLEGORE 62 300 100 5 70 20 40 0 1 6 0 0 0 0 0 0 0 0 55 6 0",
  "SAREVESS 63 1000 30 4 100 8 30 0 1 7 1 30 100 36 0 0 0 58 0 0 0",
  "RAS 64 2750 50 5 80 48 40 0 1 6 1 40 200 58 0 0 0 58 0 0 0",
  "RAMSTEIN 65 4800 70 6 56 12 40 0 2 6 3 40 240 0 0 54 8 0 0 0 0",
  "AKUMAI 66 6000 35 6 64 10 40 0 2 1 1 30 140 36 0 0 0 58 0 0 0",
  "THUG 67 20 0 2 160 2 160 0 0 7 0 0 0 0 0 0 0 0 0 0 0",
  "NIGHTRUNNER 68 25 0 2 320 2 120 0 0 7 0 0 0 0 0 0 0 0 0 0 0",
  "HIGHWAYMAN 69 35 0 2 160 4 160 0 0 7 1 10 100 5 0 0 0 58 0 0 0",
  "SQUALLSHAPER 70 50 0 3 140 4 160 0 0 7 2 30 100 36 30 0 0 58 0 0 0",
  "PIRATE 71 15 0 2 176 2 160 0 0 7 0 0 0 0 0 0 0 0 0 0 0",
  "WATCHER 72 24 25 2 128 3 160 0 0 9 0 0 0 0 0 0 0 0 0 0 0",
  "ENGINEER 73 60 0 3 96 40 20 0 0 7 0 0 0 0 0 0 0 0 0 0 1",
  "SHREDDER 74 160 60 4 72 12 80 0 0 9 0 0 0 0 0 0 0 0 71 4 0",
  "EVOKER 75 70 0 3 112 4 160 0 0 7 1 30 140 10 0 0 0 50 0 0 0",
  "TASKMASTER 76 90 20 3 100 4 160 0 0 7 3 40 160 0 0 72 3 0 0 0 0",
  "PADFOOT 77 520 30 4 120 12 30 0 1 7 3 30 200 0 0 67 6 0 0 0 0",
  "THREDD 78 450 30 4 140 10 30 0 1 7 1 20 80 36 0 0 0 58 68 5 0",
  "FOEREAPER 79 300 100 5 70 20 40 0 1 9 0 0 0 0 0 0 0 0 72 6 0",
  "MORTWAKE 80 1000 30 4 100 8 30 0 1 7 1 30 100 36 0 0 0 58 0 0 0",
  "GILNID 81 2750 50 5 80 48 40 0 1 7 1 40 200 58 0 0 0 58 0 0 0",
  "GREENSKIN 82 4800 70 6 56 12 40 0 2 7 3 40 240 0 0 71 8 0 0 0 0",
  "VANCLEEF 83 6000 35 6 64 10 40 0 2 7 1 30 140 36 0 0 0 58 0 0 0",
  "KOBOLD 84 20 0 2 160 2 160 0 0 7 0 0 0 0 0 0 0 0 0 0 0",
  "OUTRUNNER 85 25 0 2 320 2 120 0 0 7 0 0 0 0 0 0 0 0 0 0 0",
  "SCOUT 86 35 0 2 160 4 160 0 0 7 1 10 100 5 0 0 0 58 0 0 0",
  "MYSTIC 87 50 0 3 140 4 160 0 0 7 2 30 100 36 30 0 0 58 0 0 0",
  "NARG 94 520 30 4 120 12 30 0 1 7 3 30 200 0 0 84 6 0 0 0 0",
  "SWIFTBITE 95 450 30 4 140 10 30 0 1 7 1 20 80 36 0 0 0 58 85 5 0",
  "BRASHCLAW 97 1000 30 4 100 8 30 0 1 7 1 30 100 36 0 0 0 58 0 0 0",
  "HOGGER 100 6000 35 6 64 10 40 0 2 7 1 30 140 36 0 0 0 58 0 0 0",
  "OGRE 105 15 0 2 176 2 160 0 0 7 0 0 0 0 0 0 0 0 0 0 0",
  "ENFORCER 106 24 25 2 128 3 160 0 0 7 0 0 0 0 0 0 0 0 0 0 0",
  "FIREGUT 107 60 0 3 96 40 20 0 0 7 0 0 0 0 0 0 0 0 0 0 1",
  "OGREBRUTE 108 160 60 4 72 12 80 0 0 7 0 0 0 0 0 0 0 0 105 4 0",
  "OGRESHAMAN 109 70 0 3 112 4 160 0 0 7 1 30 140 10 0 0 0 50 0 0 0",
  "OGRELORD 110 90 20 3 100 4 160 0 0 7 3 40 160 0 0 106 3 0 0 0 0",
  "RHAHKZOR 113 300 100 5 70 20 40 0 1 7 0 0 0 0 0 0 0 0 106 6 0",
  "HAMHOCK 115 2750 50 5 80 48 40 0 1 7 1 40 200 58 0 0 0 58 0 0 0",
  "GORDOK 116 4800 70 6 56 12 40 0 2 7 3 40 240 0 0 105 8 0 0 0 0",
  "HOUND 122 15 0 2 176 2 160 0 0 3 0 0 0 0 0 0 0 0 0 0 0",
  "LESSERFEL 123 24 25 2 128 3 160 0 0 3 0 0 0 0 0 0 0 0 0 0 0",
  "INFERNAL 124 60 0 3 96 40 20 0 0 3 0 0 0 0 0 0 0 0 0 0 1",
  "FELGUARD 125 160 60 4 72 12 80 0 0 3 0 0 0 0 0 0 0 0 122 4 0",
  "LASHER 126 70 0 3 112 4 160 0 0 3 1 30 140 10 0 0 0 50 0 0 0",
  "HELLCALLER 127 90 20 3 100 4 160 0 0 3 3 40 160 0 0 123 3 0 0 0 0",
  "AZRETHOC 130 300 100 5 70 20 40 0 1 3 0 0 0 0 0 0 0 0 123 6 0",
  "BANEHOLLOW 132 2750 50 5 80 48 40 0 1 3 1 40 200 58 0 0 0 58 0 0 0",
  "KAZZAK 133 4800 70 6 56 12 40 0 2 3 3 40 240 0 0 122 8 0 0 0 0",
}

-- The slots' kinds under each family pair, in pair order (the murlocs
-- and the Scourge, the Defias and the Scourge, the murlocs and the
-- Defias, the gnolls and kobolds and the Scourge, the gnolls and kobolds
-- and the Defias, the murlocs and the ogres, the Defias and the ogres, the
-- gnolls and kobolds and the ogres, the murlocs and the demons, the Defias
-- and the demons, the gnolls and kobolds and the demons): the light half's
-- slots, then the heavy half's.
local FILLS = {
  "FORAGER THUG FORAGER KOBOLD KOBOLD FORAGER THUG KOBOLD FORAGER THUG KOBOLD",
  "COASTRUNNER NIGHTRUNNER COASTRUNNER OUTRUNNER OUTRUNNER COASTRUNNER NIGHTRUNNER OUTRUNNER COASTRUNNER NIGHTRUNNER OUTRUNNER",
  "HUNTER HIGHWAYMAN HUNTER SCOUT SCOUT HUNTER HIGHWAYMAN SCOUT HUNTER HIGHWAYMAN SCOUT",
  "ORACLE SQUALLSHAPER ORACLE MYSTIC MYSTIC ORACLE SQUALLSHAPER MYSTIC ORACLE SQUALLSHAPER MYSTIC",
  "MURKDEEP PADFOOT MURKDEEP NARG NARG MURKDEEP PADFOOT NARG MURKDEEP PADFOOT NARG",
  "MURKEYE THREDD MURKEYE SWIFTBITE SWIFTBITE MURKEYE THREDD SWIFTBITE MURKEYE THREDD SWIFTBITE",
  "SAREVESS MORTWAKE SAREVESS BRASHCLAW BRASHCLAW SAREVESS MORTWAKE BRASHCLAW SAREVESS MORTWAKE BRASHCLAW",
  "AKUMAI VANCLEEF AKUMAI HOGGER HOGGER AKUMAI VANCLEEF HOGGER AKUMAI VANCLEEF HOGGER",
  "RAT RAT PIRATE RAT PIRATE OGRE OGRE OGRE HOUND HOUND HOUND",
  "SKELETON SKELETON WATCHER SKELETON WATCHER ENFORCER ENFORCER ENFORCER LESSERFEL LESSERFEL LESSERFEL",
  "ZOMBIE ZOMBIE ENGINEER ZOMBIE ENGINEER FIREGUT FIREGUT FIREGUT INFERNAL INFERNAL INFERNAL",
  "HORROR HORROR SHREDDER HORROR SHREDDER OGREBRUTE OGREBRUTE OGREBRUTE FELGUARD FELGUARD FELGUARD",
  "BANSHEE BANSHEE EVOKER BANSHEE EVOKER OGRESHAMAN OGRESHAMAN OGRESHAMAN LASHER LASHER LASHER",
  "SUMMONER SUMMONER TASKMASTER SUMMONER TASKMASTER OGRELORD OGRELORD OGRELORD HELLCALLER HELLCALLER HELLCALLER",
  "RATTLEGORE RATTLEGORE FOEREAPER RATTLEGORE FOEREAPER RHAHKZOR RHAHKZOR RHAHKZOR AZRETHOC AZRETHOC AZRETHOC",
  "RAS RAS GILNID RAS GILNID HAMHOCK HAMHOCK HAMHOCK BANEHOLLOW BANEHOLLOW BANEHOLLOW",
  "RAMSTEIN RAMSTEIN GREENSKIN RAMSTEIN GREENSKIN GORDOK GORDOK GORDOK KAZZAK KAZZAK KAZZAK",
}
-- The first eight FILLS are the light half's slots.
local LIGHT_SLOTS = 8
-- The block of kinds each half takes under each pair: a slot's kind
-- under pair p is its pair 1 kind + 17 x the half's block (block 0 the
-- murlocs and the Scourge, 1 the Defias, 2 the gnolls and kobolds, 3 the
-- ogres, 4 the demons).
local LIGHT_BLOCK = { 0, 1, 0, 2, 2, 0, 1, 2, 0, 1, 2 }
local HEAVY_BLOCK = { 0, 0, 1, 0, 1, 3, 3, 3, 4, 4, 4 }

-- A roster kind's block, and the kind of its slot under pair 1.
local function blockOf(kind) return math.floor((kind - 50) / 17) end
local function twinOf(kind) return kind - 17 * blockOf(kind) end

-- Each wave's enemy health and damage scale (bp).
local SCALES = {
  16000, 16000, 16000, 16000, 16000, 16000, 16000, 16000, 16000, 16000, 16000, 16000, 16000, 16000,
  16330, 16675, 17020, 17365, 17710, 18055,
}

-- Per wave, each alternative's bodies (the groups' counts: no summons, no
-- death spawns) and effective health, rounded: health x (Armor + 100) /
-- 100 x the wave's scale, death spawns included, summons not.
local WAVE_PINS = {
  "52 1696, 62 1632, 56 1664",
  "48 1664, 50 1632, 60 1632",
  "50 1776, 58 1872, 64 1792",
  "42 1971, 53 1818, 54 1936",
  "69 3322, 55 3120, 61 3216",
  "42 2080, 64 2304, 43 2058",
  "68 2416, 52 2400, 85 2280",
  "69 2434, 61 2344, 68 2488",
  "70 2714, 54 2611, 69 2496",
  "71 9314, 83 9592, 97 10136",
  "108 3072, 73 3066, 82 3024",
  "92 3072, 84 3072, 85 3050",
  "78 3363, 110 3520, 70 3200",
  "84 3443, 90 3504, 94 3536",
  "112 5872, 126 5686, 129 5944",
  "124 4135, 106 4205, 104 4085",
  "111 4521, 114 4493, 160 4766",
  "114 4814, 116 4827, 121 5010",
  "146 5207, 151 5430, 112 5667",
  "99 18445, 77 18037, 93 18380, 82 18084",
}

-- Per wave, each alternative's groups in order: enemy, count / bodies
-- per pack, @ the first event's delay + the ticks between events, and
-- > the turn of a group that turns. The groups of count 0, which spawn
-- only under a run threat, follow on a line of their own.
local SCHEDULE = {
  -- 1
  "FORAGER 48/8 @40+60, COASTRUNNER 4/4 @0+1",
  "RAT 56/8 @40+51, SKELETON 6/6 @20+1",
  "FORAGER 40/8 @40+72, RAT 16/8 @40+180 >128",
  -- 2
  "FORAGER 32/8 @40+90, COASTRUNNER 16/4 @0+100",
  "RAT 32/8 @40+90, SKELETON 18/6 @20+126",
  "RAT 48/8 @40+60, COASTRUNNER 12/4 @0+133",
  -- 3
  "FORAGER 40/8 @40+72, HUNTER 6/3 @80+160, COASTRUNNER 4/4 @0+1"
    .. ", FORAGER 0/8 @40+200, BANSHEE 0/2 @120+1, ZOMBIE 0/1 @100+1, HORROR 0/1 @0+1",
  "RAT 40/8 @40+72, SKELETON 12/6 @20+190, HUNTER 6/3 @80+160"
    .. ", RAT 0/8 @40+180, BANSHEE 0/2 @120+1, ZOMBIE 0/1 @100+1, HORROR 0/1 @0+1",
  "FORAGER 32/8 @40+90, RAT 32/8 @40+90 >128"
    .. ", FORAGER 0/8 @40+200, BANSHEE 0/2 @120+1, ZOMBIE 0/1 @100+1, HORROR 0/1 @0+1",
  -- 4
  "RAT 40/8 @40+72, HORROR 2/1 @0+200"
    .. ", RAT 0/8 @40+180, BANSHEE 0/2 @120+1, ZOMBIE 0/1 @100+1, HORROR 0/1 @0+1",
  "RAT 48/8 @40+60, HORROR 1/1 @0+1, COASTRUNNER 4/4 @0+1"
    .. ", RAT 0/8 @40+180, BANSHEE 0/2 @120+1, ZOMBIE 0/1 @100+1, HORROR 0/1 @0+1",
  "FORAGER 40/8 @40+72, HUNTER 6/3 @80+160, COASTRUNNER 8/4 @0+200"
    .. ", FORAGER 0/8 @40+200, BANSHEE 0/2 @120+1, ZOMBIE 0/1 @100+1, HORROR 0/1 @0+1",
  -- 5
  "MURKDEEP 1/1 @0+1, FORAGER 60/10 @40+60, COASTRUNNER 8/4 @0+200"
    .. ", FORAGER 0/10 @40+200, BANSHEE 0/2 @120+1, ZOMBIE 0/1 @100+1, HORROR 0/1 @0+1",
  "RATTLEGORE 1/1 @0+1, RAT 30/10 @40+120, SKELETON 24/6 @20+95"
    .. ", RAT 0/10 @40+200, BANSHEE 0/2 @120+1, ZOMBIE 0/1 @100+1, HORROR 0/1 @0+1",
  "MURKEYE 1/1 @0+1, FORAGER 40/10 @40+90, COASTRUNNER 20/4 @0+80"
    .. ", FORAGER 0/10 @40+200, BANSHEE 0/2 @120+1, ZOMBIE 0/1 @100+1, HORROR 0/1 @0+1",
  -- 6
  "FORAGER 20/10 @40+180, BANSHEE 6/2 @120+93, SKELETON 16/8 @20+190"
    .. ", FORAGER 0/10 @40+200, BANSHEE 0/2 @120+1, ZOMBIE 0/1 @100+1, HORROR 0/1 @0+1",
  "FORAGER 50/10 @40+72, HUNTER 9/3 @80+106, COASTRUNNER 5/5 @0+1"
    .. ", FORAGER 0/10 @40+200, BANSHEE 0/2 @120+1, ZOMBIE 0/1 @100+1, HORROR 0/1 @0+1",
  "RAT 30/10 @40+120, BANSHEE 4/2 @120+140, HORROR 1/1 @0+1, SKELETON 8/8 @20+1"
    .. ", RAT 0/10 @40+180, BANSHEE 0/2 @120+1, ZOMBIE 0/1 @100+1, HORROR 0/1 @0+1",
  -- 7
  "FORAGER 60/10 @40+60, ORACLE 2/1 @140+130, HUNTER 6/3 @80+160"
    .. ", FORAGER 0/10 @40+200, BANSHEE 0/2 @120+1, ZOMBIE 0/1 @100+1, HORROR 0/1 @0+1",
  "FORAGER 30/10 @40+120, BANSHEE 6/2 @120+93, SKELETON 16/8 @20+190"
    .. ", FORAGER 0/10 @40+200, BANSHEE 0/2 @120+1, ZOMBIE 0/1 @100+1, HORROR 0/1 @0+1",
  "RAT 70/10 @40+51, COASTRUNNER 15/5 @0+133"
    .. ", RAT 0/10 @40+180, BANSHEE 0/2 @120+1, ZOMBIE 0/1 @100+1, HORROR 0/1 @0+1",
  -- 8
  "RAT 60/10 @40+60, HORROR 1/1 @0+1, ZOMBIE 3/1 @100+100, COASTRUNNER 5/5 @0+1"
    .. ", RAT 0/10 @40+180, BANSHEE 0/2 @120+1, ZOMBIE 0/1 @100+1, HORROR 0/1 @0+1",
  "FORAGER 40/10 @40+90, HUNTER 9/3 @80+106, COASTRUNNER 10/5 @0+200, ORACLE 2/1 @140+130"
    .. ", FORAGER 0/10 @40+200, BANSHEE 0/2 @120+1, ZOMBIE 0/1 @100+1, HORROR 0/1 @0+1",
  "FORAGER 50/10 @40+72, ZOMBIE 3/1 @100+100, COASTRUNNER 15/5 @0+133"
    .. ", FORAGER 0/10 @40+200, BANSHEE 0/2 @120+1, ZOMBIE 0/1 @100+1, HORROR 0/1 @0+1",
  -- 9
  "RAT 48/12 @40+90, SUMMONER 2/1 @140+130, BANSHEE 4/2 @120+140, SKELETON 16/8 @20+190"
    .. ", RAT 0/12 @40+180, BANSHEE 0/2 @120+1, ZOMBIE 0/1 @100+1, HORROR 0/1 @0+1",
  "RAT 48/12 @40+90, HORROR 2/1 @0+200, BANSHEE 4/2 @120+140"
    .. ", RAT 0/12 @40+180, BANSHEE 0/2 @120+1, ZOMBIE 0/1 @100+1, HORROR 0/1 @0+1",
  "FORAGER 60/12 @40+72, ORACLE 3/1 @140+86, HUNTER 6/3 @80+160"
    .. ", FORAGER 0/12 @40+200, BANSHEE 0/2 @120+1, ZOMBIE 0/1 @100+1, HORROR 0/1 @0+1",
  -- 10
  "RAS 1/1 @0+1, RAT 48/12 @40+90, SUMMONER 2/1 @140+130, BANSHEE 4/2 @120+140, SKELETON 16/8 @20+190",
  "RAS 1/1 @0+1, FORAGER 60/12 @40+72, HUNTER 12/4 @80+106, COASTRUNNER 10/5 @0+200",
  "RAS 1/1 @0+1, FORAGER 72/12 @40+60, HUNTER 12/4 @80+106, COASTRUNNER 10/5 @0+200, ORACLE 2/1 @140+130",
  -- 11
  "FORAGER 60/12 @40+72, RAT 48/12 @40+90 >128"
    .. ", FORAGER 0/12 @40+200, BANSHEE 0/2 @120+1, ZOMBIE 0/1 @100+1, HORROR 0/1 @0+1",
  "RAT 48/12 @40+90, BANSHEE 4/2 @120+140, HORROR 1/1 @0+1, SKELETON 20/10 @20+190"
    .. ", RAT 0/12 @40+180, BANSHEE 0/2 @120+1, ZOMBIE 0/1 @100+1, HORROR 0/1 @0+1",
  "FORAGER 60/12 @40+72, ZOMBIE 4/1 @100+75, COASTRUNNER 18/6 @0+133"
    .. ", FORAGER 0/12 @40+200, BANSHEE 0/2 @120+1, ZOMBIE 0/1 @100+1, HORROR 0/1 @0+1",
  -- 12
  "RAT 60/12 @40+72, SKELETON 20/10 @20+190, HUNTER 12/4 @80+106"
    .. ", RAT 0/12 @40+180, BANSHEE 0/2 @120+1, ZOMBIE 0/1 @100+1, HORROR 0/1 @0+1",
  "FORAGER 72/12 @40+60, ORACLE 4/2 @140+130, HUNTER 8/4 @80+160"
    .. ", FORAGER 0/12 @40+200, BANSHEE 0/2 @120+1, ZOMBIE 0/1 @100+1, HORROR 0/1 @0+1",
  "RAT 72/12 @40+60, HORROR 1/1 @0+1, ZOMBIE 6/2 @100+100, COASTRUNNER 6/6 @0+1"
    .. ", RAT 0/12 @40+180, BANSHEE 0/2 @120+1, ZOMBIE 0/1 @100+1, HORROR 0/1 @0+1",
  -- 13
  "RAT 70/14 @40+72, HORROR 2/1 @0+200, BANSHEE 6/2 @120+93"
    .. ", RAT 0/14 @40+180, BANSHEE 0/2 @120+1, HUNTER 0/3 @80+1, ZOMBIE 0/2 @100+1, HORROR 0/1 @0+1",
  "FORAGER 42/14 @40+120, RAT 56/14 @40+90 >128, ZOMBIE 4/2 @100+150, HUNTER 8/4 @80+160"
    .. ", FORAGER 0/14 @40+200, BANSHEE 0/2 @120+1, HUNTER 0/3 @80+1, ZOMBIE 0/2 @100+1, HORROR 0/1 @0+1",
  "FORAGER 42/14 @40+120, BANSHEE 8/2 @120+70, SKELETON 20/10 @20+190"
    .. ", FORAGER 0/14 @40+200, BANSHEE 0/2 @120+1, HUNTER 0/3 @80+1, ZOMBIE 0/2 @100+1, HORROR 0/1 @0+1",
  -- 14
  "RAT 56/14 @40+90, SUMMONER 4/2 @140+130, BANSHEE 4/2 @120+140, SKELETON 20/10 @20+190"
    .. ", RAT 0/14 @40+180, BANSHEE 0/2 @120+1, HUNTER 0/3 @80+1, ZOMBIE 0/2 @100+1, HORROR 0/1 @0+1",
  "FORAGER 56/14 @40+90, HUNTER 12/4 @80+106, COASTRUNNER 18/6 @0+133, ORACLE 4/2 @140+130"
    .. ", FORAGER 0/14 @40+200, BANSHEE 0/2 @120+1, HUNTER 0/3 @80+1, ZOMBIE 0/2 @100+1, HORROR 0/1 @0+1",
  "FORAGER 70/14 @40+72, ZOMBIE 6/2 @100+100, COASTRUNNER 18/6 @0+133"
    .. ", FORAGER 0/14 @40+200, BANSHEE 0/2 @120+1, HUNTER 0/3 @80+1, ZOMBIE 0/2 @100+1, HORROR 0/1 @0+1",
  -- 15
  "SAREVESS 1/1 @0+1, RAT 98/14 @40+51, HORROR 1/1 @0+1, ZOMBIE 6/2 @100+100, COASTRUNNER 6/6 @0+1"
    .. ", RAT 0/14 @40+180, BANSHEE 0/2 @120+1, HUNTER 0/3 @80+1, ZOMBIE 0/2 @100+1, HORROR 0/1 @0+1",
  "MURKDEEP 1/1 @0+1, RAT 98/14 @40+51, BANSHEE 6/2 @120+93, HORROR 1/1 @0+1, SKELETON 20/10 @20+190"
    .. ", RAT 0/14 @40+120, BANSHEE 0/2 @120+1, HUNTER 0/3 @80+1, ZOMBIE 0/2 @100+1, HORROR 0/1 @0+1, SKELETON 0/8 @20+1",
  "RATTLEGORE 1/1 @0+1, FORAGER 112/14 @40+45, ORACLE 4/2 @140+130, HUNTER 12/4 @80+106"
    .. ", FORAGER 0/14 @40+180, BANSHEE 0/2 @120+1, HUNTER 0/3 @80+1, ZOMBIE 0/2 @100+1, HORROR 0/1 @0+1, SKELETON 0/8 @20+1",
  -- 16
  "FORAGER 56/14 @40+90, RAT 56/14 @40+90 >128, ZOMBIE 4/2 @100+150, HUNTER 8/4 @80+160"
    .. ", FORAGER 0/14 @40+180, BANSHEE 0/2 @120+1, HUNTER 0/3 @80+1, ZOMBIE 0/2 @100+1, HORROR 0/1 @0+1",
  "RAT 98/14 @40+51, HORROR 2/1 @0+200, BANSHEE 6/2 @120+93"
    .. ", RAT 0/14 @40+120, BANSHEE 0/2 @120+1, HUNTER 0/3 @80+1, ZOMBIE 0/2 @100+1, HORROR 0/1 @0+1",
  "FORAGER 70/14 @40+72, HUNTER 20/4 @80+64, COASTRUNNER 14/7 @0+200"
    .. ", FORAGER 0/14 @40+180, BANSHEE 0/2 @120+1, HUNTER 0/3 @80+1, ZOMBIE 0/2 @100+1, HORROR 0/1 @0+1",
  -- 17
  "RAT 80/16 @40+72, BANSHEE 6/2 @120+93, HORROR 1/1 @0+1, SKELETON 24/12 @20+190"
    .. ", RAT 0/16 @40+180, BANSHEE 0/2 @120+1, HUNTER 0/3 @80+1, ZOMBIE 0/2 @100+1, HORROR 0/1 @0+1, SKELETON 0/8 @20+1",
  "FORAGER 96/16 @40+60, ORACLE 6/2 @140+86, HUNTER 12/4 @80+106"
    .. ", FORAGER 0/16 @40+180, BANSHEE 0/2 @120+1, HUNTER 0/3 @80+1, ZOMBIE 0/2 @100+1, HORROR 0/1 @0+1, SKELETON 0/8 @20+1",
  "FORAGER 80/16 @40+72, RAT 80/16 @40+72 >128"
    .. ", FORAGER 0/16 @40+180, BANSHEE 0/2 @120+1, HUNTER 0/3 @80+1, ZOMBIE 0/2 @100+1, HORROR 0/1 @0+1, SKELETON 0/8 @20+1",
  -- 18
  "RAT 80/16 @40+72, SUMMONER 4/2 @140+130, BANSHEE 6/2 @120+93, SKELETON 24/12 @20+190"
    .. ", RAT 0/16 @40+120, BANSHEE 0/2 @120+1, HUNTER 0/3 @80+1, ZOMBIE 0/2 @100+1, HORROR 0/1 @0+1, SKELETON 0/8 @20+1",
  "FORAGER 80/16 @40+72, ZOMBIE 8/2 @100+75, COASTRUNNER 28/7 @0+100"
    .. ", FORAGER 0/16 @40+180, BANSHEE 0/2 @120+1, HUNTER 0/3 @80+1, ZOMBIE 0/2 @100+1, HORROR 0/1 @0+1, SKELETON 0/8 @20+1",
  "FORAGER 80/16 @40+72, HUNTER 16/4 @80+80, COASTRUNNER 21/7 @0+133, ORACLE 4/2 @140+130"
    .. ", FORAGER 0/16 @40+180, BANSHEE 0/2 @120+1, HUNTER 0/3 @80+1, ZOMBIE 0/2 @100+1, HORROR 0/1 @0+1, SKELETON 0/8 @20+1",
  -- 19
  "FORAGER 48/16 @40+120, RAT 80/16 @40+72 >128, ZOMBIE 6/2 @100+100, HUNTER 12/4 @80+106"
    .. ", FORAGER 0/16 @40+180, BANSHEE 0/2 @120+1, HUNTER 0/3 @80+1, ZOMBIE 0/2 @100+1, HORROR 0/1 @0+1, SKELETON 0/8 @20+1",
  "RAT 128/16 @40+45, HORROR 1/1 @0+1, ZOMBIE 8/2 @100+75, COASTRUNNER 14/7 @0+200"
    .. ", RAT 0/16 @40+120, BANSHEE 0/2 @120+1, HUNTER 0/3 @80+1, ZOMBIE 0/2 @100+1, HORROR 0/1 @0+1, SKELETON 0/8 @20+1",
  "FORAGER 64/16 @40+90, BANSHEE 12/2 @120+46, SKELETON 36/12 @20+126"
    .. ", FORAGER 0/16 @40+180, BANSHEE 0/2 @120+1, HUNTER 0/3 @80+1, ZOMBIE 0/2 @100+1, HORROR 0/1 @0+1, SKELETON 0/8 @20+1",
  -- 20
  "RAMSTEIN 1/1 @0+1, RAT 80/16 @40+72, SUMMONER 2/2 @140+1, BANSHEE 4/2 @120+140, SKELETON 12/12 @20+1",
  "RAMSTEIN 1/1 @0+1, FORAGER 48/16 @40+120, HUNTER 12/4 @80+106, COASTRUNNER 14/7 @0+200, ORACLE 2/2 @140+1",
  "AKUMAI 1/1 @0+1, FORAGER 80/16 @40+72, ORACLE 4/2 @140+130, HUNTER 8/4 @80+160",
  "AKUMAI 1/1 @0+1, RAT 64/16 @40+90, BANSHEE 4/2 @120+140, HORROR 1/1 @0+1, SKELETON 12/12 @20+1",
}

-- The boss (or lesser boss) each alternative opens on, by wave.
local BOSS_PINS = {
  [5] = "MURKDEEP RATTLEGORE MURKEYE",
  [10] = "RAS RAS RAS",
  [15] = "SAREVESS MURKDEEP RATTLEGORE",
  [20] = "RAMSTEIN RAMSTEIN AKUMAI AKUMAI",
}

-- Each pack size's arc (half the pack's width, in rays of 256): the
-- least that puts the bodies of a one-row pack PACK_GAP rays apart.
local ARCS = { [1] = 0, [2] = 2, [3] = 3, [4] = 5, [5] = 6, [6] = 8, [7] = 9, [8] = 11, [10] = 14, [12] = 17, [14] = 20,
  [16] = 23 }
local PACK_GAP = 3

-- The two-sided alternatives (wave:alternative): Two shores, Flood and
-- Pincer, whose second group turns 128 from the event before it.
local TWO_SIDED = "1:3 3:3 11:1 13:2 16:1 17:3 19:1"

local nameOf = {}
for name, kind in pairs(K) do nameOf[kind] = name end

local function rowOf(kind)
  for _, e in ipairs(R.enemies) do
    if e.kind == kind then return e end
  end
  return nil
end

local function hasFlag(e, f) return Int.hasBit(e.flags or 0, f) end

-- An enemy's effective health at scale 1, times 100 (health x (Armor +
-- 100)), its death spawns included.
local function effUnit(kind)
  local e = rowOf(kind)
  local v = e.hp * (e.armor + 100)
  if e.deathEnemy then v = v + e.deathCount * effUnit(e.deathEnemy) end
  return v
end

-- A group list's bodies and effective health times 10^6 at scale bp.
local function measure(groups, scale)
  local bodies, eff = 0, 0
  for _, g in ipairs(groups) do
    bodies = bodies + g.count
    eff = eff + g.count * effUnit(g.enemy)
  end
  return bodies, eff * scale
end

local function rounded(eff) return math.floor((eff + 500000) / 1000000) end

-- The alternative's boss or elite kinds.
local function bossesIn(groups)
  local out = {}
  for _, g in ipairs(groups) do
    local e = rowOf(g.enemy)
    if hasFlag(e, D.FLAG_BOSS) or hasFlag(e, D.FLAG_ELITE) then out[#out + 1] = g.enemy end
  end
  return out
end

---------------------------------------------------------------------------
-- Fixture towers

-- A tower on the roster under family pair 1: hp health, no Armor or
-- crits, and abilities; extra(c) adjusts the content.
local function tower(hp, abilities, extra)
  local ids = {}
  for i, a in ipairs(abilities) do ids[i] = a.id end
  local c = {
    rules = { spawnRadius = 100, armorK = 100 },
    unit = 1000,
    tower = { kind = 1, x = 0, y = 0, radius = 8, hp = hp, armor = 0, abilities = ids,
      mods = { { stat = D.M_CRIT, value = -500 } } },
    abilities = abilities,
    enemies = R.enemies,
    waves = R1.waves,
  }
  if extra then extra(c) end
  return c
end

-- With a card, so a draft opens after each wave but the last.
local function withCard(c)
  c.abilities[#c.abilities + 1] = { id = 9, act = D.ACT_STRIKE, cd = 1, passive = 1, range = 50, school = D.NATURE,
    tags = D.TAG_SPELL, power = 0, sel = NEAR }
  c.cards = { { id = 9001, kind = D.CARD_TALENT, icon = 1, abilities = { 9 } } }
end

local sets = ns.Content.sets
-- Cannot fall, and kills the nearest enemy within 99 every 4 ticks with
-- one hit; a draft after every wave. It plays the roster's own waves
-- under its family pairs, the run's pair drawn from its seed.
sets.RO_HOLD = tower(1000000000, {
  { id = 1, act = D.ACT_STRIKE, cd = 4, range = 99, school = D.FROST, tags = D.TAG_SPELL, power = 1000000, sel = NEAR },
}, function(c)
  withCard(c)
  c.rules.pairs = R.rules.pairs
  c.waves = R.waves
end)
-- Falls early: 300 health and a weak strike.
sets.RO_FALL = tower(300, {
  { id = 1, act = D.ACT_STRIKE, cd = 30, range = 40, school = D.FROST, tags = D.TAG_SPELL, power = 20, sel = NEAR },
})
-- Never kills and never falls: a strike that never fires.
local IDLE = { id = 1, act = D.ACT_STRIKE, cd = 1000, delay = 100000, range = 90, school = D.FROST, power = 0,
  sel = NEAR }
sets.RO_IDLE = tower(1000000000, { IDLE })
-- The same tower with one far-off wave, for enemies a test spawns itself.
sets.RO_STILL = tower(1000000000, { IDLE }, function(c)
  c.waves = { { at = 1000000, groups = { { enemy = K.FORAGER, count = 1, every = 1, delay = 0 } } } }
end)

-- The alternative with the most bodies: its wave and index.
local function busiest()
  local bw, ba, most = 0, 0, 0
  for w, wave in ipairs(R1.waves) do
    for a, set in ipairs(wave.alts) do
      local bodies = measure(set.groups, wave.scale)
      if bodies > most then bw, ba, most = w, a, bodies end
    end
  end
  return bw, ba, most
end
-- Four copies of the busiest alternative, 150 ticks apart, against the
-- tower that never kills.
do
  local bw, ba = busiest()
  local wave = R1.waves[bw]
  local waves = {}
  for i = 1, 4 do waves[i] = { at = (i - 1) * 150, scale = wave.scale, groups = wave.alts[ba].groups } end
  sets.RO_BUSY = tower(1000000000, { IDLE }, function(c) c.waves = waves end)
end

local function run(class, seed)
  return Sim.newRun({ seed = seed, keystone = 1, class = class })
end

-- Picks the first offer of an open draft, or skips when none is left.
local function drive(w)
  if w.draft.open == 1 then check(Sim.queueInput(w, "pick", w.draft.offerN > 0 and 1 or 0), "a pick") end
end

-- Steps w once with drive; returns the step's events as tables.
local function step(w)
  drive(w)
  Sim.drainEvents(w, function() end)
  Sim.step(w)
  local out = {}
  Sim.drainEvents(w, function(kind, a, b, x, y, v) out[#out + 1] = { kind = kind, a = a, b = b, v = v } end)
  return out
end

-- The alternative the first draw of wave k's spawn stream picks for seed.
local function predicted(seed, k)
  local r = run("RO_HOLD", seed)
  local h = Rng.find(r, Rng.SPAWN, k)
  return Rng.below(r, h, #R.waves[k].alts) + 1
end

---------------------------------------------------------------------------
-- The rows

test("roster: every row's kind, flags, creature type and numbers; none holds a range", function()
  local seen, n = {}, 0
  local pairOne = {}
  for _, f in ipairs(FILLS) do pairOne[K[f:match("^(%S+)")]] = true end
  for name, kind in pairs(K) do
    check(kind >= 50 and kind <= T.ROSTER_KINDS[2], name .. " in the roster's kinds")
    check(pairOne[twinOf(kind)], name .. ": its block's slot holds a pair 1 kind")
    check(not seen[kind], "kind " .. kind .. " named twice")
    seen[kind] = true
    n = n + 1
  end
  eq(n, 60, "sixty kinds")
  eq(#R.enemies, 60, "sixty rows")
  local known = {}
  for _, f in ipairs(FIELDS) do known[f] = true end
  for i, e in ipairs(R.enemies) do
    for k in pairs(e) do check(known[k], nameOf[e.kind] .. ": field " .. k .. " is pinned") end
    local parts = { nameOf[e.kind] or "?" }
    for j, f in ipairs(FIELDS) do parts[j + 1] = tostring(e[f] or 0) end
    eq(table.concat(parts, " "), ROWS[i], "row " .. i)
    eq(e.range, 0, nameOf[e.kind] .. ": the contact rule, range 0")
    check(seen[e.kind], "row " .. i .. " is a named kind")
    seen[e.kind] = false
  end
  -- Ten regulars, five lesser bosses (elites) and two end bosses in each
  -- of the two blocks that fill both halves (the murlocs and the
  -- Scourge, the Defias); four regulars, three lesser bosses and an end
  -- boss in the gnolls and kobolds' block, which fills the light half;
  -- six regulars, two lesser bosses and an end boss in each of the ogres'
  -- and the demons' blocks, which fill the heavy half.
  local regular, elite, boss = 0, 0, 0
  for _, e in ipairs(R.enemies) do
    if hasFlag(e, D.FLAG_BOSS) then boss = boss + 1
    elseif hasFlag(e, D.FLAG_ELITE) then elite = elite + 1
    else regular = regular + 1 end
    check(not (hasFlag(e, D.FLAG_BOSS) and hasFlag(e, D.FLAG_ELITE)), nameOf[e.kind] .. ": one tier")
  end
  eq(regular .. " " .. elite .. " " .. boss, "36 17 7", "regulars, lesser and end bosses")
  -- Each row past the first block is its twin's, the row of its slot's
  -- pair 1 kind (17 x its block below it), field for field, but its
  -- kind, its creature type and its adds (its own block's). Every row of
  -- the demons' block is a Demon, which carries the Unholy mark; no row of
  -- blocks 1 to 3 carries it.
  for i = 18, #R.enemies do
    local e = R.enemies[i]
    local block = blockOf(e.kind)
    local twin = rowOf(twinOf(e.kind))
    check(block >= 1 and twin ~= nil, "row " .. i .. ": a twin in block 0")
    eq(e.kind, twin.kind + 17 * block, "row " .. i .. ": its twin's kind + 17 x its block")
    for _, f in ipairs(FIELDS) do
      if f == "castEnemy" or f == "deathEnemy" then
        eq(e[f], twin[f] and twin[f] + 17 * block, nameOf[e.kind] .. ": its " .. f)
      elseif f ~= "kind" and f ~= "creature" then
        eq(e[f], twin[f], nameOf[e.kind] .. ": its " .. f .. " is " .. nameOf[twin.kind] .. "'s")
      end
    end
    if block == 4 then
      eq(e.creature, D.CREATURE_DEMON, nameOf[e.kind] .. ": a Demon")
    else
      check(e.creature ~= D.CREATURE_UNDEAD and e.creature ~= D.CREATURE_DEMON, nameOf[e.kind] .. ": no Unholy mark")
    end
  end
  -- Every approach cast starts within a range-60 interrupt on every ray.
  for _, e in ipairs(R.enemies) do
    check((e.castFrom or 0) <= 58, nameOf[e.kind] .. ": castFrom at most 58")
  end
end)

test("roster: every enemy stops at contact with the tower, whatever it casts", function()
  local w = run("RO_STILL", 1)
  local spec = w.spec
  eq(spec.enemyN, 60, "the roster compiles whole")
  for i = 1, spec.enemyN do
    local s = World.spawnEnemy(w, i, Int.floorMod(i * 13, 256), 100 * SUB)
    eq(w.ent.range[s], 0, nameOf[spec.enemies[i].kind] .. ": no range")
    eq(w.ent.stop[s], (8 + rowOf(spec.enemies[i].kind).radius) * SUB, nameOf[spec.enemies[i].kind] .. ": stops at contact")
  end
  -- Left alone, every one of them reaches contact.
  local guard = 0
  local done = false
  while not done and guard < 2000 do
    Sim.step(w)
    Sim.drainEvents(w, function() end)
    guard = guard + 1
    done = true
    for k = 1, w.ent.orderN do
      local s = w.ent.order[k]
      if w.ent.alive[s] and w.ent.team[s] == World.TEAM_ENEMY and w.ent.dist[s] > w.ent.stop[s] then done = false end
    end
  end
  check(done, "every enemy stands at contact by tick " .. w.tick)
end)

test("roster: summons and death spawns name a roster enemy, none a boss, none chained", function()
  local adds = {}
  for _, e in ipairs(R.enemies) do
    for _, f in ipairs({ "castEnemy", "deathEnemy" }) do
      local k = e[f]
      if k then
        local add = rowOf(k)
        check(add, nameOf[e.kind] .. ": its " .. f .. " is a roster enemy")
        check(not hasFlag(add, D.FLAG_BOSS) and not hasFlag(add, D.FLAG_ELITE), nameOf[e.kind] .. ": its add is a regular")
        check(add.castKind ~= D.CAST_SUMMON and add.deathEnemy == nil, nameOf[e.kind] .. ": its add spawns nothing")
        adds[#adds + 1] = nameOf[e.kind] .. ">" .. nameOf[k] .. "x" .. (e.castCount or e.deathCount)
      end
    end
  end
  eq(table.concat(adds, " "), "HORROR>RATx4 SUMMONER>SKELETONx3 MURKDEEP>FORAGERx6 MURKEYE>COASTRUNNERx5 "
    .. "RATTLEGORE>SKELETONx6 RAMSTEIN>RATx8 SHREDDER>PIRATEx4 TASKMASTER>WATCHERx3 PADFOOT>THUGx6 "
    .. "THREDD>NIGHTRUNNERx5 FOEREAPER>WATCHERx6 GREENSKIN>PIRATEx8 NARG>KOBOLDx6 SWIFTBITE>OUTRUNNERx5 "
    .. "OGREBRUTE>OGREx4 OGRELORD>ENFORCERx3 RHAHKZOR>ENFORCERx6 GORDOK>OGREx8 FELGUARD>HOUNDx4 "
    .. "HELLCALLER>LESSERFELx3 AZRETHOC>LESSERFELx6 KAZZAK>HOUNDx8", "every add")
end)

test("roster: the family pairs; each group names its slot's kind under each, every other field shared", function()
  local pairN = R.rules.pairs
  eq(pairN, 11, "eleven family pairs")
  eq(#LIGHT_BLOCK .. " " .. #HEAVY_BLOCK, pairN .. " " .. pairN, "a block of each half for every pair")
  local fillOf, slots = {}, 0
  for _, f in ipairs(FILLS) do
    local first = f:match("^(%S+)")
    check(fillOf[first] == nil, first .. ": one slot")
    fillOf[first] = f
    slots = slots + 1
  end
  eq(slots, 17, "seventeen slots")
  local used, groups = {}, 0
  for w, wave in ipairs(R.waves) do
    for a, set in ipairs(wave.alts) do
      for i, g in ipairs(set.groups) do
        local where = ("wave %d alternative %d group %d"):format(w, a, i)
        eq(g.enemy, nil, where .. ": no single enemy")
        eq(#g.enemies, pairN, where .. ": one kind a pair")
        local names = {}
        for p = 1, pairN do names[p] = nameOf[g.enemies[p]] or "?" end
        local got = table.concat(names, " ")
        eq(got, fillOf[names[1]], where .. ": its slot's fill")
        used[got] = true
        -- Pair 1's copy holds the same group, its pair 1 kind as enemy.
        local g1 = R1.waves[w].alts[a].groups[i]
        eq(g1.enemy, g.enemies[1], where .. ": pair 1's kind")
        for _, f in ipairs({ "count", "pack", "arc", "rows", "every", "delay", "turn" }) do
          eq(g1[f], g[f], where .. ": " .. f)
        end
        eq(fp(g1.counts), fp(g.counts), where .. ": counts")
        groups = groups + 1
      end
    end
  end
  eq(groups, 428, "every group")
  for _, f in ipairs(FILLS) do check(used[f], f .. ": some group fills it") end
  -- The halves: under each pair a slot holds its pair 1 kind + 17 x its
  -- half's block of that pair; pair 1 is the murlocs and the Scourge.
  for s, f in ipairs(FILLS) do
    local names = {}
    for name in f:gmatch("%S+") do names[#names + 1] = name end
    eq(#names, pairN, f .. ": a kind for every pair")
    check(K[names[1]] <= 66, f .. ": pair 1 is the murlocs and the Scourge")
    local blocks = s <= LIGHT_SLOTS and LIGHT_BLOCK or HEAVY_BLOCK
    for p = 1, pairN do
      eq(K[names[p]], K[names[1]] + 17 * blocks[p], f .. ": pair " .. p .. "'s block")
    end
  end
end)

-- A fill row one cell short, as a row left behind when a family pair is
-- added, stops the load on the check that names the row's slot: SW2 is
-- slot 5, and its missing cell is its last pair's.
test("roster: a fill row missing a cell stops the load on the message naming its slot", function()
  local Loader = T.Loader
  local src = T.readFile(T.root .. "/KeystoneKeep/Content/Roster.lua")
  local short, cut = src:gsub("(%[SW2%] = {[^}]-),%s*[%w_]+%s*}", "%1 }")
  eq(cut, 1, "SW2's fill row loses its last cell")
  local lns = {}
  for _, rel in ipairs(Loader.tocFiles(T.root)) do
    if rel == "Content/Roster.lua" then break end
    local chunk = assert(loadfile(T.root .. "/KeystoneKeep/" .. rel))
    setfenv(chunk, Loader.makeEnv())
    chunk(Loader.ADDON, lns)
  end
  local chunk = assert(loadstring(short, "=Content/Roster.lua"))
  setfenv(chunk, Loader.makeEnv())
  local ok, err = pcall(chunk, Loader.ADDON, lns)
  check(not ok, "the load stops")
  check(err:find(": slot 5: kind nil has no row", 1, true), "the load stops on: " .. err)
end)

---------------------------------------------------------------------------
-- The waves

test("roster: each wave's alternatives, bodies and effective health, within 12% of its target", function()
  eq(#R1.waves, 20, "twenty waves")
  local legacy = ns.Content.legacy.waves
  for w, wave in ipairs(R1.waves) do
    eq(wave.at, legacy[w].at, "wave " .. w .. ": the legacy start")
    -- At least 16000, so that a tower holding only its starter is pressed
    -- from wave 1; 1.15 times the legacy wave's scale above that.
    eq(wave.scale, math.max(16000, legacy[w].scale * 115 / 100), "wave " .. w .. ": max(16000, 1.15 x the legacy scale)")
    eq(wave.scale, SCALES[w], "wave " .. w .. ": its scale")
    check(wave.groups == nil, "wave " .. w .. ": alternatives only")
    eq(#wave.alts, w == 20 and 4 or 3, "wave " .. w .. ": its alternatives")
    -- The target grows 9% a wave at the legacy scale, and follows the
    -- wave's own scale.
    local ratio = wave.scale / legacy[w].scale
    local base = 1000 * 1.09 ^ (w - 1)
    local factor = ({ [5] = 1.6, [10] = 3.5, [15] = 1.5 })[w] or 1
    local parts = {}
    for a, set in ipairs(wave.alts) do
      local bodies, eff = measure(set.groups, wave.scale)
      parts[a] = bodies .. " " .. rounded(eff)
      local target = base * factor * ratio
      if w == 20 then
        -- The end boss, then 0.6 times the wave's target.
        local boss = set.groups[1].enemy
        target = effUnit(boss) * wave.scale / 1000000 + 0.6 * base * ratio
      end
      local off = math.abs(eff / 1000000 - target) / target
      check(off <= 0.12, ("wave %d alternative %d: %.0f against %.0f, %.1f%% off"):format(w, a, eff / 1000000, target,
        100 * off))
    end
    eq(table.concat(parts, ", "), WAVE_PINS[w], "wave " .. w)
  end
end)

test("roster: waves 5, 10, 15 and 20 open on their bosses, each end boss in two of wave 20's four", function()
  for w, wave in ipairs(R1.waves) do
    local names = {}
    for a, set in ipairs(wave.alts) do
      local b = bossesIn(set.groups)
      if BOSS_PINS[w] then
        eq(#b, 1, ("wave %d alternative %d: one boss"):format(w, a))
        local g = set.groups[1]
        eq(g.enemy, b[1], ("wave %d alternative %d: the boss leads"):format(w, a))
        eq(g.count .. " " .. g.delay, "1 0", ("wave %d alternative %d: alone, at once"):format(w, a))
        local e = rowOf(b[1])
        check(hasFlag(e, w == 20 and D.FLAG_BOSS or D.FLAG_ELITE),
          ("wave %d alternative %d: %s"):format(w, a, w == 20 and "an end boss" or "a lesser boss"))
        names[a] = nameOf[b[1]]
      else
        eq(#b, 0, ("wave %d alternative %d: no boss"):format(w, a))
      end
    end
    if BOSS_PINS[w] then eq(table.concat(names, " "), BOSS_PINS[w], "wave " .. w .. "'s bosses") end
  end
  -- The end bosses the balance tools read under pair 1: both, at wave
  -- 20's scale.
  local content = { enemies = R.enemies, waves = R1.waves }
  local ends = Balance.endBosses(Sim, content)
  eq(#ends .. " " .. nameOf[ends[1].kind] .. " " .. nameOf[ends[2].kind], "2 RAMSTEIN AKUMAI", "two end bosses")
  eq(ends[1].scale .. " " .. ends[2].scale, "18055 18055", "at wave 20's scale")
  eq(fp(Balance.bosses(Sim, content)), fp(ends), "the roster's bosses are its end bosses")
  -- Under its eleven pairs: seven end bosses, each with the pairs it ends,
  -- all at wave 20's scale, and they are the roster's bosses.
  local paired = { rules = R.rules, enemies = R.enemies, waves = R.waves }
  local got, kinds = {}, {}
  for i, b in ipairs(Balance.endBosses(Sim, paired)) do
    got[i] = nameOf[b.kind] .. ":" .. table.concat(b.pairs, ",") .. " " .. b.scale
    kinds[i] = b.kind
  end
  eq(table.concat(got, ", "), "RAMSTEIN:1,2,4 18055, GREENSKIN:3,5 18055, GORDOK:6,7,8 18055, KAZZAK:9,10,11 18055, "
    .. "AKUMAI:1,3,6,9 18055, VANCLEEF:2,7,10 18055, HOGGER:4,5,8,11 18055",
    "the end bosses of every pair")
  local all = {}
  for i, b in ipairs(Balance.bosses(Sim, paired)) do all[i] = b.kind end
  table.sort(kinds)
  eq(table.concat(all, " "), table.concat(kinds, " "), "the roster's bosses are its end bosses, in every pair")
end)

test("roster: packs are whole, every group's last event comes by tick 400, the two-sided shapes turn", function()
  local turned = {}
  for w, wave in ipairs(R1.waves) do
    for a, set in ipairs(wave.alts) do
      for i, g in ipairs(set.groups) do
        local where = ("wave %d alternative %d group %d"):format(w, a, i)
        check(g.pack and g.rows and g.arc, where .. ": pack, rows and arc")
        eq(Int.floorMod(g.count, g.pack), 0, where .. ": whole packs")
        eq(g.rows, g.pack, where .. ": one row")
        eq(g.arc, ARCS[g.pack], where .. ": the arc of a pack of " .. g.pack)
        local last = g.delay + (Int.floorDiv(g.count, g.pack) - 1) * g.every
        check(last <= 400, where .. ": last event at " .. last)
        if g.turn then
          eq(i, 2, where .. ": the second group turns")
          eq(g.turn, 128, where .. ": to the opposite side")
          eq(g.delay, set.groups[1].delay, where .. ": its first event pairs with the first group's")
          turned[#turned + 1] = w .. ":" .. a
        end
      end
    end
  end
  eq(table.concat(turned, " "), TWO_SIDED, "the two-sided shapes")
  -- The compiled roster: every group, the turns, the packs.
  local spec = run("RO_HOLD", 1).spec
  eq(spec.waveN .. " " .. spec.groupN .. " " .. spec.anyAlts .. " " .. spec.lastAltWave, "20 428 1 20", "compiled")
  eq(spec.pairN .. " " .. spec.anyPairEnemy .. " " .. spec.anyPairAlts, "11 1 0", "eleven pairs, every group a kind a pair")
  eq(spec.anyPack .. " " .. spec.anyTurn .. " " .. spec.anyCastFrom .. " " .. spec.anyDeathSpawn .. " " .. spec.anyFuse,
    "1 1 1 1 1", "the fields the roster uses")
  eq(#spec.altBossN, 4, "wave 20's alternatives")
  for a = 1, 4 do eq(spec.altBossN[a], 1, "one end boss in alternative " .. a) end
end)

test("roster: each group's enemy, count, pack, delay, interval and turn, alternative by alternative", function()
  local k, wrong = 0, {}
  for w, wave in ipairs(R1.waves) do
    for a, set in ipairs(wave.alts) do
      k = k + 1
      local parts = {}
      for _, g in ipairs(set.groups) do
        parts[#parts + 1] = ("%s %d/%d @%d+%d%s"):format(nameOf[g.enemy], g.count, g.pack, g.delay, g.every,
          g.turn and (" >" .. g.turn) or "")
      end
      local got = table.concat(parts, ", ")
      if got ~= SCHEDULE[k] then wrong[#wrong + 1] = ("wave %d alternative %d: %s"):format(w, a, got) end
    end
  end
  eq(k, #SCHEDULE, "every alternative pinned")
  check(#wrong == 0, "groups off their pins:\n" .. table.concat(wrong, "\n"))
end)

test("roster: every pack spawns as one row, its bodies on rays of their own at least 3 apart", function()
  -- Per pack size, the first group of that size that does not turn, alone
  -- as a one-wave run against the tower that never kills.
  local firstOf, sizes = {}, {}
  for _, wave in ipairs(R1.waves) do
    for _, set in ipairs(wave.alts) do
      for _, g in ipairs(set.groups) do
        if not firstOf[g.pack] and not g.turn and g.count > 0 then
          firstOf[g.pack] = { g = g, scale = wave.scale }
          sizes[#sizes + 1] = g.pack
        end
      end
    end
  end
  table.sort(sizes)
  local spawn0 = World.spawnEnemy
  local out = {}
  for _, size in ipairs(sizes) do
    local g, scale = firstOf[size].g, firstOf[size].scale
    sets.RO_ROW = tower(1000000000, { IDLE }, function(c)
      c.waves = { { at = 0, scale = scale, groups = { g } } }
    end)
    local r = run("RO_ROW", 1)
    local packs = {}
    World.spawnEnemy = function(world, e, dir, dist, bp)
      if world == r and r.spec.enemies[e].kind == g.enemy then
        local last = packs[#packs]
        if not last or #last == size then
          packs[#packs + 1] = {}
          last = packs[#packs]
        end
        last[#last + 1] = { dir = dir, dist = dist }
      end
      return spawn0(world, e, dir, dist, bp)
    end
    local ok, err = pcall(function()
      while r.sched.remaining > 0 and r.tick < 2000 do
        Sim.step(r)
        Sim.drainEvents(r, function() end)
      end
    end)
    World.spawnEnemy = spawn0
    sets.RO_ROW = nil
    check(ok, "pack of " .. size .. ": " .. tostring(err))
    eq(#packs * size, g.count, "pack of " .. size .. ": every body, in whole packs")
    local spans = {}
    for i, p in ipairs(packs) do
      local where = ("pack of %d, event %d"):format(size, i)
      local offs = {}
      for j, b in ipairs(p) do
        eq(b.dist, p[1].dist, where .. ": body " .. j .. " in the front row")
        offs[j] = Int.floorMod(b.dir - p[1].dir + 128, 256) - 128
      end
      table.sort(offs)
      for j = 2, #offs do
        check(offs[j] - offs[j - 1] >= PACK_GAP, ("%s: bodies %d and %d %d rays apart"):format(where, j - 1, j,
          offs[j] - offs[j - 1]))
      end
      spans[offs[#offs] - offs[1]] = true
    end
    local span = next(spans)
    check(next(spans, span) == nil, "pack of " .. size .. ": one width")
    eq(span, 2 * ARCS[size], "pack of " .. size .. ": its width")
    out[#out + 1] = size .. ":" .. span
  end
  eq(table.concat(out, " "), "1:0 2:4 3:6 4:10 5:12 6:16 7:18 8:22 10:28 12:34 14:40 16:46", "each size's width")
end)

-- Per two-sided alternative (<wave>:<alternative>): its turned packs,
-- then per group index the packs that one of that group's lands
-- opposite. The turn pairs with the wave's previous pack, so a group
-- that shares the first group's delay and every pairs with it every time;
-- one that does not pairs with whatever spawned last.
local OPPOSITE = "1:3 2 g1x2, 3:3 4 g1x4, 11:1 4 g1x4, 13:2 4 g1x3 g3x1, 16:1 4 g1x4, 17:3 5 g1x5, 19:1 5 g1x2 g3x3"

test("roster: each two-sided alternative's turned packs land opposite the pack spawned before them", function()
  local out = {}
  local spawn0 = World.spawnEnemy
  for spot in TWO_SIDED:gmatch("%S+") do
    local w, a = spot:match("^(%d+):(%d+)$")
    local wave = R1.waves[tonumber(w)]
    -- The groups that spawn in content without threats, as the fixture
    -- tower reads them.
    local groups = {}
    for _, g in ipairs(wave.alts[tonumber(a)].groups) do
      if g.count > 0 then groups[#groups + 1] = g end
    end
    local groupOf = {}
    for i, g in ipairs(groups) do
      check(groupOf[g.enemy] == nil, spot .. ": one group per kind")
      groupOf[g.enemy] = i
    end
    -- The alternative alone, as a one-wave run against the tower that
    -- never kills, so no pack waits for room and nothing dies.
    sets.RO_PAIR = tower(1000000000, { IDLE }, function(c)
      c.waves = { { at = 0, scale = wave.scale, groups = groups } }
    end)
    local counts = {}
    for _, seed in ipairs({ 1, 2 }) do
      local r = run("RO_PAIR", seed)
      -- Each pack: its group and its centre, the wave's direction as its
      -- first body spawns.
      local packs, bodies = {}, 0
      World.spawnEnemy = function(world, e, dir, dist, bp)
        if world == r then
          local g = groupOf[r.spec.enemies[e].kind]
          local last = packs[#packs]
          if not last or last.g ~= g or last.n == groups[g].pack then
            packs[#packs + 1] = { g = g, centre = r.sched.lastDir[1], n = 0 }
            last = packs[#packs]
          end
          last.n = last.n + 1
          bodies = bodies + 1
        end
        return spawn0(world, e, dir, dist, bp)
      end
      local ok, err = pcall(function()
        while r.sched.remaining > 0 and r.tick < 2000 do
          Sim.step(r)
          Sim.drainEvents(r, function() end)
        end
      end)
      World.spawnEnemy = spawn0
      check(ok, spot .. ": " .. tostring(err))
      eq(r.sched.remaining, 0, spot .. ": every pack spawned")
      local total = 0
      for _, g in ipairs(groups) do total = total + g.count end
      eq(bodies, total, spot .. ": every body, in whole packs")
      local opposite, turned = {}, 0
      for i, p in ipairs(packs) do
        eq(p.n, groups[p.g].pack, spot .. ": pack " .. i .. " whole")
        if groups[p.g].turn then
          turned = turned + 1
          local prev = packs[i - 1]
          check(prev, spot .. ": a pack before the turned one")
          eq(p.centre, Int.floorMod(prev.centre + 128, 256), spot .. ": pack " .. i .. " opposite the one before")
          opposite[prev.g] = (opposite[prev.g] or 0) + 1
        end
      end
      local parts = { tostring(turned) }
      for g = 1, #groups do
        if opposite[g] then parts[#parts + 1] = ("g%dx%d"):format(g, opposite[g]) end
      end
      counts[seed] = table.concat(parts, " ")
    end
    sets.RO_PAIR = nil
    eq(counts[1], counts[2], spot .. ": the same on every seed")
    out[#out + 1] = spot .. " " .. counts[1]
  end
  eq(table.concat(out, ", "), OPPOSITE, "the packs the turned ones land opposite")
end)

test("roster: its content hash is pinned", function()
  eq(Sim.contentHash(R), ROSTER_HASH, "the roster's content hash")
end)

---------------------------------------------------------------------------
-- Whole runs

test("roster runs: a tower that cannot fall wins on the drawn end boss; replays and restores agree", function()
  -- Two seeds whose wave 20 draws different end bosses.
  local seedA, seedB = 0, 0
  local seed = 0
  while (seedA == 0 or seedB == 0) and seed < 200 do
    seed = seed + 1
    local p = predicted(seed, 20)
    if seedA == 0 and p <= 2 then seedA = seed end
    if seedB == 0 and p >= 3 then seedB = seed end
  end
  check(seedA > 0 and seedB > 0, "seeds for both end bosses")
  local picks = {}
  for _, seed in ipairs({ seedA, seedB }) do
    local w = run("RO_HOLD", seed)
    local hashes, snaps = {}, {}
    local left = {}
    for g = 1, w.spec.groupN do left[g] = w.sched.left[g] end
    local most, splits, explodes, lastEvents = 0, 0, 0, nil
    while w.status == "running" and w.tick < 20000 do
      local evs = step(w)
      lastEvents = evs
      if w.enemyCount > most then most = w.enemyCount end
      local split, waveStart = false, false
      for _, e in ipairs(evs) do
        if e.kind == "split" then split, splits = true, splits + 1 end
        if e.kind == "explode" then explodes = explodes + 1 end
        if e.kind == "wave" and e.a > 1 then waveStart = true end
      end
      -- Mid-pack: a pack event of a group with events still to come.
      local midPack = false
      for g = 1, w.spec.groupN do
        local l = w.sched.left[g]
        if l < left[g] and l > 0 and w.spec.groupPack[g] > 1 then midPack = true end
        left[g] = l
      end
      if midPack and not snaps.pack then snaps.pack = Sim.snapshot(w) end
      if waveStart and w.wave >= 3 and not snaps.pick then snaps.pick = Sim.snapshot(w) end
      if split and not snaps.split then snaps.split = Sim.snapshot(w) end
      if Int.floorMod(w.tick, 500) == 0 then hashes[w.tick] = Sim.hash(w) end
    end
    eq(w.status, "won", "seed " .. seed .. ": won")
    eq(w.wave, 20, "seed " .. seed .. ": on wave 20")
    check(splits > 0 and explodes > 0, ("seed %d: deaths that split (%d) and fuses (%d)"):format(seed, splits, explodes))
    check(most < World.MAX_ENT, "seed " .. seed .. ": within the world, at most " .. most)
    -- The win: the picked alternative's end boss, under the run's pair,
    -- died on the last tick.
    local a = w.sched.pick[20]
    eq(a, predicted(seed, 20), "seed " .. seed .. ": the predicted end boss")
    eq(w.pair, World.pairOf(w.spec, seed), "seed " .. seed .. ": the pair its seed draws")
    local boss = R.waves[20].alts[a].groups[1].enemies[w.pair]
    local died = false
    for _, e in ipairs(lastEvents) do
      if e.kind == "death" and e.b == boss then died = true end
    end
    check(died, "seed " .. seed .. ": won as " .. nameOf[boss] .. " died")
    -- Every pick is one of its wave's alternatives.
    local p = {}
    for k = 1, 20 do
      check(w.sched.pick[k] >= 1 and w.sched.pick[k] <= #R.waves[k].alts, "seed " .. seed .. " wave " .. k)
      p[k] = w.sched.pick[k]
    end
    picks[#picks + 1] = table.concat(p, " ")
    io.write(("     seed %d, pair %d: won at tick %d on %s; picks %s; %d splits, %d fuses, at most %d alive\n"):format(
      seed, w.pair, w.tick, nameOf[boss], picks[#picks], splits, explodes, most))
    -- The same seed, the same run.
    local again = run("RO_HOLD", seed)
    while again.status == "running" and again.tick < 20000 do step(again) end
    eq(Sim.hash(again) .. " " .. again.tick, Sim.hash(w) .. " " .. w.tick, "seed " .. seed .. ": replayed")
    -- Restored mid-pack, after a pick, on a death-spawn tick: the same
    -- run to its end.
    for _, which in ipairs({ "pack", "pick", "split" }) do
      local snap = snaps[which]
      check(snap, "seed " .. seed .. ": a " .. which .. " snapshot")
      local r = assert(Sim.restore(snap))
      eq(Sim.snapshot(r), snap, which .. ": re-snapshot")
      while r.status == "running" and r.tick < 20000 do
        step(r)
        if hashes[r.tick] then eq(Sim.hash(r), hashes[r.tick], ("seed %d, %s: tick %d"):format(seed, which, r.tick)) end
      end
      eq(Sim.hash(r) .. " " .. r.tick .. " " .. r.status, Sim.hash(w) .. " " .. w.tick .. " won",
        ("seed %d, restored %s"):format(seed, which))
    end
  end
  check(picks[1] ~= picks[2], "two seeds draw different alternatives")
end, nil, 4)

test("roster runs: a tower that falls early loses, the same way twice", function()
  local w = run("RO_FALL", 77)
  while w.status == "running" and w.tick < 20000 do step(w) end
  eq(w.status, "lost", "the tower falls")
  check(w.wave <= 3, "early: wave " .. w.wave)
  local again = run("RO_FALL", 77)
  while again.status == "running" and again.tick < 20000 do step(again) end
  eq(Sim.hash(again) .. " " .. again.tick, Sim.hash(w) .. " " .. w.tick, "replayed")
end)

test("roster runs: against a tower that never kills, the board fills the world and never passes it", function()
  local w = run("RO_IDLE", 5)
  local most = 0
  while w.status == "running" and w.tick < 12000 do
    Sim.step(w)
    Sim.drainEvents(w, function() end)
    if w.enemyCount > most then most = w.enemyCount end
    check(w.ent.top <= World.MAX_ENT, "within the world's slots")
  end
  eq(w.status, "running", "neither side wins")
  -- Full: at most every slot but the tower's, and no room left for the
  -- roster's largest pack.
  local pack = 0
  for _, wave in ipairs(R1.waves) do
    for _, set in ipairs(wave.alts) do
      for _, g in ipairs(set.groups) do pack = math.max(pack, g.pack) end
    end
  end
  eq(pack, 16, "the largest pack")
  check(most <= World.MAX_ENT - 1, "never past the world: " .. most)
  check(most > World.MAX_ENT - 1 - pack, "the world fills: " .. most)
  check(w.sched.remaining > 0, "spawns held while it is full: " .. w.sched.remaining)
end, nil, 5)

test("roster: step() allocates nothing with 500 bodies of the busiest wave, and stays in the tick budget", function()
  local bw, ba, most = busiest()
  eq(bw .. " " .. ba .. " " .. most, "17 3 160", "the busiest alternative: wave 17's Flood")
  local w = run("RO_BUSY", 3)
  local guard = 0
  while w.enemyCount < 500 do
    Sim.step(w)
    Sim.drainEvents(w, function() end)
    guard = guard + 1
    check(guard < 2000, "500 bodies by tick 2000")
  end
  local kb = T.allocatedKB(function()
    for _ = 1, 120 do Sim.step(w) end
  end)
  Sim.drainEvents(w, function() end)
  check(kb == 0, ("step allocated %.3f KB over 120 ticks"):format(kb))
  local ticks = 150
  local t0 = os.clock()
  for _ = 1, ticks do
    Sim.step(w)
    Sim.drainEvents(w, function() end)
  end
  local per = (os.clock() - t0) * 1000 / ticks
  io.write(("     %.3f ms per tick, %d enemies at the end\n"):format(per, w.enemyCount))
  check(w.enemyCount >= 500, "500 or more standing: " .. w.enemyCount)
  check(per < 2, ("%.3f ms per tick is over the 2 ms bound"):format(per))
end)

---------------------------------------------------------------------------
-- The boss-alone margin against each end boss

test("roster: the boss-alone time and margin are measured against each end boss", function()
  -- A tower that strikes within 20 for a tenth of an end boss's health
  -- at keystone 5, so each boss reaches it and hurts it before it falls.
  local c = tower(20000, {
    { id = 1, act = D.ACT_STRIKE, cd = 20, range = 20, school = D.FROST, tags = D.TAG_SPELL, power = 2000, sel = NEAR },
  }, function(x) x.cards = {} end)
  local ends = Balance.endBosses(Sim, c)
  eq(#ends, 2, "two end bosses")
  local got = {}
  for i, boss in ipairs(ends) do
    sets.RO_ALONE = Balance.bossContent(c, boss, 1)
    sets.RO_REAL = Balance.bossContent(c, boss, 1, c.tower.hp)
    eq(sets.RO_ALONE.waves[1].groups[1].enemy .. " " .. sets.RO_ALONE.waves[1].scale, boss.kind .. " 18055",
      nameOf[boss.kind] .. " alone, at its scale")
    local ticks = Balance.bossAlone(Sim, "RO_ALONE", 1, 101)
    local m, lost, maxHp, mt = Balance.bossMargin(Sim, "RO_REAL", 1, 101)
    sets.RO_ALONE, sets.RO_REAL = nil, nil
    check(ticks and ticks > 0, nameOf[boss.kind] .. ": killed alone")
    check(m and lost > 0 and m < math.huge and maxHp == 20000, nameOf[boss.kind] .. ": it hurts the real tower")
    eq(mt, ticks, nameOf[boss.kind] .. ": the same kill, nothing reading the tower's health")
    got[i] = { ticks = ticks, lost = lost }
    io.write(("     %s: %d ticks, margin %.2f\n"):format(nameOf[boss.kind], ticks, m))
  end
  check(got[1].ticks ~= got[2].ticks and got[1].lost ~= got[2].lost, "the two end bosses measure apart")
end, nil, 2)
