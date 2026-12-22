local addonName, ns = ...

-- Presentation only, outside the hashed content: the looks of the roster's
-- families, the murlocs and the Scourge (kinds 50-66), the Defias (67-83),
-- the gnolls and kobolds (84-100, light slots only), the ogres (105-116,
-- heavy slots only) and the demons (122-133, heavy slots only), which the
-- board draws as tokens (UI/Board.lua). r, g and b are the ring's colour,
-- by the enemy's role; size the simulation's radius in arena units; display
-- the CreatureDisplayInfo id of the portrait; px the portrait's smallest
-- side at the default window; frame the rank whose elite frame surrounds
-- the portrait: "elite" for a lesser boss, "boss" for an end boss. Each
-- kind's name is the locale key ENEMY_<kind>. A kind of a later family
-- fills the slot of the kind 17 x its block below it, and takes that kind's
-- ring, size, px and frame. Content.pairLines, after the looks, holds the
-- starter draft's words for each family pair.

local Content = ns.Content

local SWARMER = { 200, 70, 60 }
local RUNNER = { 255, 140, 30 }
local BRUISER = { 170, 110, 70 }
local SHOOTER = { 30, 200, 190 }
local CASTER = { 255, 80, 170 }
local HEALER = { 70, 220, 90 }
local SAPPER = { 255, 30, 30 }
local SUMMONER = { 255, 170, 225 }
local GOLD = { 255, 200, 40 }

local function look(ring, size, display, px, frame)
  return { r = ring[1], g = ring[2], b = ring[3], size = size, display = display, px = px, frame = frame }
end

Content.addVisuals("ROSTER", {
  [50] = look(SWARMER, 2, 31, 16), -- Murloc Forager
  [51] = look(RUNNER, 2, 1762, 16), -- Murloc Coastrunner
  [52] = look(SHOOTER, 2, 346, 20), -- Murloc Hunter
  [53] = look(HEALER, 3, 3619, 20), -- Murloc Oracle
  [54] = look(SWARMER, 2, 1418, 16), -- Plagued Rat
  [55] = look(SWARMER, 2, 158, 16), -- Risen Skeleton
  [56] = look(SAPPER, 3, 1201, 20), -- Bloated Zombie
  [57] = look(BRUISER, 4, 1061, 20), -- Stitched Horror
  [58] = look(CASTER, 3, 915, 20), -- Wailing Banshee
  [59] = look(SUMMONER, 3, 1245, 20), -- Skeletal Summoner
  [60] = look(GOLD, 4, 391, 28, "elite"), -- Murkdeep
  [61] = look(GOLD, 4, 5243, 28, "elite"), -- Old Murk-Eye
  [62] = look(GOLD, 5, 12073, 28, "elite"), -- Rattlegore
  [63] = look(GOLD, 4, 4972, 28, "elite"), -- Lady Sarevess
  [64] = look(GOLD, 5, 7919, 28, "elite"), -- Ras Frostwhisper
  [65] = look(GOLD, 6, 12818, 44, "boss"), -- Ramstein the Gorger
  [66] = look(GOLD, 6, 2837, 44, "boss"), -- Aku'mai
  [67] = look(SWARMER, 2, 184, 16), -- Defias Thug
  [68] = look(RUNNER, 2, 231, 16), -- Defias Night Runner
  [69] = look(SHOOTER, 2, 149, 20), -- Defias Highwayman
  [70] = look(HEALER, 3, 129, 20), -- Defias Squallshaper
  [71] = look(SWARMER, 2, 128, 16), -- Defias Pirate
  [72] = look(SWARMER, 2, 71, 16), -- Harvest Watcher
  [73] = look(SAPPER, 3, 1140, 20), -- Goblin Engineer
  [74] = look(BRUISER, 4, 1269, 20), -- Goblin Shredder
  [75] = look(CASTER, 3, 277, 20), -- Defias Evoker
  [76] = look(SUMMONER, 3, 184, 20), -- Defias Taskmaster
  [77] = look(GOLD, 4, 508, 28, "elite"), -- Garrick Padfoot
  [78] = look(GOLD, 4, 576, 28, "elite"), -- Bazil Thredd
  [79] = look(GOLD, 5, 548, 28, "elite"), -- Foe Reaper 4000
  [80] = look(GOLD, 4, 208, 28, "elite"), -- Klaven Mortwake
  [81] = look(GOLD, 5, 1302, 28, "elite"), -- Gilnid
  [82] = look(GOLD, 6, 1302, 44, "boss"), -- Captain Greenskin
  [83] = look(GOLD, 6, 210, 44, "boss"), -- Edwin VanCleef
  [84] = look(SWARMER, 2, 373, 16), -- Kobold Miner
  [85] = look(RUNNER, 2, 512, 16), -- Riverpaw Outrunner
  [86] = look(SHOOTER, 2, 374, 20), -- Riverpaw Scout
  [87] = look(HEALER, 3, 502, 20), -- Riverpaw Mystic
  [94] = look(GOLD, 4, 774, 28, "elite"), -- Narg the Taskmaster
  [95] = look(GOLD, 4, 493, 28, "elite"), -- Gruff Swiftbite
  [97] = look(GOLD, 4, 609, 28, "elite"), -- Sergeant Brashclaw
  [100] = look(GOLD, 6, 384, 44, "boss"), -- Hogger
  [105] = look(SWARMER, 2, 1122, 16), -- Mo'grosh Ogre
  [106] = look(SWARMER, 2, 10706, 16), -- Mo'grosh Enforcer
  [107] = look(SAPPER, 3, 11549, 20), -- Firegut Ogre
  [108] = look(BRUISER, 4, 10710, 20), -- Mo'grosh Brute
  [109] = look(CASTER, 3, 1045, 20), -- Mo'grosh Shaman
  [110] = look(SUMMONER, 3, 11569, 20), -- Mosh'Ogg Lord
  [113] = look(GOLD, 5, 14403, 28, "elite"), -- Rhahk'Zor
  [115] = look(GOLD, 5, 3250, 28, "elite"), -- Hamhock
  [116] = look(GOLD, 6, 11583, 44, "boss"), -- King Gordok
  [122] = look(SWARMER, 2, 7949, 16), -- Legion Hound
  [123] = look(SWARMER, 2, 5049, 16), -- Lesser Felguard
  [124] = look(SAPPER, 3, 10905, 20), -- Searing Infernal
  [125] = look(BRUISER, 4, 5048, 20), -- Felguard
  [126] = look(CASTER, 3, 2834, 20), -- Mannoroc Lasher
  [127] = look(SUMMONER, 3, 11345, 20), -- Xavian Hellcaller
  [130] = look(GOLD, 5, 4426, 28, "elite"), -- Lord Azrethoc
  [132] = look(GOLD, 5, 8611, 28, "elite"), -- Lord Banehollow
  [133] = look(GOLD, 6, 12449, 44, "boss"), -- Lord Kazzak
})

-- The roster's six families as the codex lists them (UI/Codex.lua), each
-- with the locale key of its name and its kinds in roster order: a
-- family of the light half holds the light slots' kinds of its block, a
-- family of the heavy half the heavy slots', and the Defias, who fill
-- both halves, their whole block. Every roster kind is in one family.
Content.families = {
  { name = "FAMILY_MURLOCS", kinds = { 50, 51, 52, 53, 60, 61, 63, 66 } },
  { name = "FAMILY_SCOURGE", kinds = { 54, 55, 56, 57, 58, 59, 62, 64, 65 } },
  { name = "FAMILY_DEFIAS", kinds = { 67, 68, 69, 70, 71, 72, 73, 74, 75, 76, 77, 78, 79, 80, 81, 82, 83 } },
  { name = "FAMILY_GNOLLS", kinds = { 84, 85, 86, 87, 94, 95, 97, 100 } },
  { name = "FAMILY_OGRES", kinds = { 105, 106, 107, 108, 109, 110, 113, 115, 116 } },
  { name = "FAMILY_DEMONS", kinds = { 122, 123, 124, 125, 126, 127, 130, 132, 133 } },
}

-- The roster's family pairs as the starter draft names them, in the
-- roster's pair order (rules.pairs): per pair, the locale key of the
-- title that names its two families, and by threat the id of the threat's
-- words where the pair words it its own way: the threat shows as
-- THREAT_NAME_<id> and THREAT_ANSWER_<id>. Threat 3 names the heavy half's
-- sapper: the Scourge's zombie in pairs 1, 2 and 4 (id 3), the Defias'
-- goblin engineer in pairs 3 and 5, the ogres' Firegut in pairs 6, 7 and
-- 8, the demons' searing infernal in pairs 9, 10 and 11. Every other
-- threat t's id is t.
Content.pairLines = {
  { title = "PAIR_1" },
  { title = "PAIR_2" },
  { title = "PAIR_3", threat = { [3] = "3_DEFIAS" } },
  { title = "PAIR_4" },
  { title = "PAIR_5", threat = { [3] = "3_DEFIAS" } },
  { title = "PAIR_6", threat = { [3] = "3_OGRES" } },
  { title = "PAIR_7", threat = { [3] = "3_OGRES" } },
  { title = "PAIR_8", threat = { [3] = "3_OGRES" } },
  { title = "PAIR_9", threat = { [3] = "3_DEMONS" } },
  { title = "PAIR_10", threat = { [3] = "3_DEMONS" } },
  { title = "PAIR_11", threat = { [3] = "3_DEMONS" } },
}
