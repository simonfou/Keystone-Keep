local addonName, ns = ...

-- Presentation only, outside the hashed content: what the tower's 3D
-- model shows, keyed by class. Every class has an entry; a class without
-- one keeps the 2D tower.
--
-- A skin's display is a CreatureDisplayInfo id. faction and race give
-- another display for the player's faction (UnitFactionGroup) or race
-- file (UnitRace). zoom scales the camera's distance from the model (1 by
-- default; under 1 frames it closer). states, first match wins, each name
-- exactly one of buff (a buff of the class, while it is up), card (a card
-- of the class, while the run owns it) or ward (a ward of the class with
-- an element slot, elem above 0, while it holds that slot, whether its
-- totem or pet stands or not). Each has its own display; with none
-- matching, the skin's display shows, or the 2D tower when the skin has
-- none. attack and cast are AnimationData ids the model plays once when
-- the tower fires anything but a buff: attack for a melee ability, cast
-- for any other (or for a melee one when attack is unset), paced by
-- UI/Skin.lua; without them the model only stands.
--
-- hero, on Forever: the player's own character, dressed by the class's
-- best keystone, shows in place of the skin's display once every gate
-- of UI/Skin.lua passed; a state that holds still shows its display over
-- it, the 2D tower stands in while the outfit loads, and the display
-- once it failed.
-- Its looks are item ids keyed by slot: start, the starting look of a
-- class with no keystone won (white vendor pieces of its armour type,
-- head and shoulders bare); set, its dungeon set, one piece earned per
-- keystone won in the order of Skin.SLOTS (wrist, waist, feet, hands,
-- legs, shoulder, chest, head); plain, the weapon until keystone 9, and
-- prestige from keystone 9 on, each { main = id, off = id } with off
-- only for a pair; tier1, Forever's own tier 1 set of the class, each
-- piece worn once a step of the class's Champion achievement unlocked it
-- (Content/Achievements.lua), over the set's piece of its slot.
-- Forever's tier 1 has no wrist or waist piece, and a class's role
-- variants share one look, so one variant stands for all. Its attack and
-- cast play on the hero; its zoom scales the camera's distance as a
-- skin's does. Only items the client holds records for can draw.
--
-- heroRaces, on Forever: the race the hero shows, by race id (the third
-- result of UnitRace, which tells the two Skyborne apart). known lists
-- the race ids the content knows; any other race keeps the player's own
-- character. canPlay lists,
-- by class, the race ids Forever lets play it (its CharBaseInfo, build
-- 71542); a player whose race is listed keeps their own character. Any
-- other race's hero takes stand[class][faction], a race id of the
-- player's faction that can play it. A class without a stand entry never
-- changes.

local Content = ns.Content or {}
ns.Content = Content

-- The starting looks, one white line of each armour type.
local CLOTH = {
  wrist = 3588, -- Embroidered Bracers
  waist = 3587, -- Embroidered Belt
  feet = 2438, -- Embroidered Boots
  hands = 2440, -- Embroidered Gloves
  legs = 2437, -- Embroidered Pants
  chest = 2435, -- Embroidered Armor
}
local LEATHER = {
  wrist = 2474, -- Reinforced Leather Bracers
  waist = 2471, -- Reinforced Leather Belt
  feet = 2473, -- Reinforced Leather Boots
  hands = 2475, -- Reinforced Leather Gloves
  legs = 2472, -- Reinforced Leather Pants
  chest = 2470, -- Reinforced Leather Vest
}
local MAIL = {
  wrist = 2427, -- Brigandine Bracers
  waist = 2424, -- Brigandine Belt
  feet = 2426, -- Brigandine Boots
  hands = 2428, -- Brigandine Gloves
  legs = 2425, -- Brigandine Leggings
  chest = 2423, -- Brigandine Vest
}
local PLATE = {
  wrist = 8090, -- Platemail Bracers
  waist = 8088, -- Platemail Belt
  feet = 8089, -- Platemail Boots
  hands = 8091, -- Platemail Gloves
  legs = 8093, -- Platemail Leggings
  chest = 8094, -- Platemail Armor
}

Content.skins = {
  WARRIOR = {
    display = 14541, faction = { Horde = 14542 }, -- Battle Standard
    hero = {
      start = PLATE,
      set = { -- Battlegear of Valor
        wrist = 16735, -- Bracers of Valor
        waist = 16736, -- Belt of Valor
        feet = 16734, -- Boots of Valor
        hands = 16737, -- Gauntlets of Valor
        legs = 16732, -- Legplates of Valor
        shoulder = 16733, -- Spaulders of Valor
        chest = 16730, -- Breastplate of Valor
        head = 16731, -- Helm of Valor
      },
      tier1 = { -- Battlegear of Glory
        feet = 280900, -- Greaves of Glory
        hands = 280899, -- Gauntlets of Glory
        legs = 280901, -- Legplates of Glory
        shoulder = 280903, -- Shoulders of Glory
        chest = 280902, -- Breastplate of Glory
        head = 280904, -- Helm of Glory
      },
      plain = { main = 2529 }, -- Zweihander
      prestige = { main = 12592 }, -- Blackblade of Shahram
      cast = 18, -- Attack2H
    },
  },
  PALADIN = {
    display = 14584, -- Charger
    hero = {
      start = PLATE,
      set = { -- Lightforge Armor
        wrist = 16722, -- Lightforge Bracers
        waist = 16723, -- Lightforge Belt
        feet = 16725, -- Lightforge Boots
        hands = 16724, -- Lightforge Gauntlets
        legs = 16728, -- Lightforge Legplates
        shoulder = 16729, -- Lightforge Spaulders
        chest = 16726, -- Lightforge Breastplate
        head = 16727, -- Lightforge Helm
      },
      tier1 = { -- Justice Battlegear
        feet = 280926, -- Justice Greaves
        hands = 280925, -- Justice Gauntlets
        legs = 280927, -- Justice Leggings
        shoulder = 280929, -- Justice Spaulders
        chest = 280928, -- Justice Breastplate
        head = 280930, -- Justice Crown
      },
      plain = { main = 2533 }, -- War Maul
      prestige = { main = 22333 }, -- Hammer of Divine Might
      attack = 18, cast = 53, -- Attack2H, SpellCastDirected
    },
  },
  HUNTER = {
    display = 165, -- Wolf
    hero = {
      start = MAIL,
      set = { -- Beaststalker Armor
        wrist = 16681, -- Beaststalker's Bindings
        waist = 16680, -- Beaststalker's Belt
        feet = 16675, -- Beaststalker's Boots
        hands = 16676, -- Beaststalker's Gloves
        legs = 16678, -- Beaststalker's Pants
        shoulder = 16679, -- Beaststalker's Mantle
        chest = 16674, -- Beaststalker's Tunic
        head = 16677, -- Beaststalker's Cap
      },
      tier1 = { -- Wildstalker Armor
        feet = 280894, -- Wildstalker's Greaves
        hands = 280893, -- Wildstalker's Gauntlets
        legs = 280895, -- Wildstalker's Legguards
        shoulder = 280897, -- Wildstalker's Spaulders
        chest = 280896, -- Wildstalker's Breastplate
        head = 280898, -- Wildstalker's Helm
      },
      plain = { main = 3027 }, -- Heavy Recurve Bow
      prestige = { main = 18680 }, -- Ancient Bone Bow
      cast = 46, -- AttackBow
    },
  },
  ROGUE = {
    display = 5908, faction = { Horde = 2684 }, -- Flint Shadowmore of SI:7; Deathstalker Erland
    hero = {
      start = LEATHER,
      set = { -- Shadowcraft Armor
        wrist = 16710, -- Shadowcraft Bracers
        waist = 16713, -- Shadowcraft Belt
        feet = 16711, -- Shadowcraft Boots
        hands = 16712, -- Shadowcraft Gloves
        legs = 16709, -- Shadowcraft Pants
        shoulder = 16708, -- Shadowcraft Spaulders
        chest = 16721, -- Shadowcraft Tunic
        head = 16707, -- Shadowcraft Cap
      },
      tier1 = { -- Grimstitch Armor
        feet = 280878, -- Grimstitch Boots
        hands = 280875, -- Grimstitch Gloves
        legs = 280872, -- Grimstitch Pants
        shoulder = 280876, -- Grimstitch Spaulders
        chest = 280879, -- Grimstitch Chestpiece
        head = 280877, -- Grimstitch Mask
      },
      plain = { main = 2534, off = 2526 }, -- Rondel; Main Gauche
      prestige = { main = 12590, off = 13368 }, -- Felstriker; Bonescraper
      cast = 17, -- Attack1H
    },
  },
  PRIEST = {
    display = 16031, -- Spirit of Redemption
    hero = {
      start = CLOTH,
      set = { -- Vestments of the Devout
        wrist = 16697, -- Devout Bracers
        waist = 16696, -- Devout Belt
        feet = 16691, -- Devout Sandals
        hands = 16692, -- Devout Gloves
        legs = 16694, -- Devout Skirt
        shoulder = 16695, -- Devout Mantle
        chest = 16690, -- Devout Robe
        head = 16693, -- Devout Crown
      },
      tier1 = { -- Vestments of Conviction
        feet = 280914, -- Boots of Conviction
        hands = 280913, -- Handguards of Conviction
        legs = 280915, -- Leggings of Conviction
        shoulder = 280917, -- Pauldrons of Conviction
        chest = 280912, -- Robes of Conviction
        head = 280918, -- Halo of Conviction
      },
      plain = { main = 2535 }, -- War Staff
      prestige = { main = 22394 }, -- Staff of Metanoia
      cast = 53, -- SpellCastDirected
    },
  },
  SHAMAN = {
    display = 4588, -- Earth totem
    hero = {
      start = MAIL,
      set = { -- The Elements
        wrist = 16671, -- Bindings of Elements
        waist = 16673, -- Cord of Elements
        feet = 16670, -- Boots of Elements
        hands = 16672, -- Gauntlets of Elements
        legs = 16668, -- Kilt of Elements
        shoulder = 16669, -- Pauldrons of Elements
        chest = 16666, -- Vest of Elements
        head = 16667, -- Coif of Elements
      },
      tier1 = { -- The Spiritcaller
        feet = 280945, -- Spiritcaller Greaves
        hands = 280949, -- Spiritcaller Gauntlets
        legs = 280947, -- Spiritcaller Pants
        shoulder = 280944, -- Spiritcaller Epaulets
        chest = 280950, -- Spiritcaller Breastplate
        head = 280951, -- Spiritcaller Helmet
      },
      plain = { main = 2535 }, -- War Staff
      prestige = { main = 20556 }, -- Wildstaff
      attack = 18, cast = 53, -- Attack2H, SpellCastDirected
    },
  },
  MAGE = {
    display = 525, -- Water Elemental
    hero = {
      start = CLOTH,
      set = { -- Magister's Regalia
        wrist = 16683, -- Magister's Bindings
        waist = 16685, -- Magister's Belt
        feet = 16682, -- Magister's Boots
        hands = 16684, -- Magister's Gloves
        legs = 16687, -- Magister's Leggings
        shoulder = 16689, -- Magister's Mantle
        chest = 16688, -- Magister's Robes
        head = 16686, -- Magister's Crown
      },
      tier1 = { -- Manaflare Regalia
        feet = 280452, -- Manaflare Boots
        hands = 280451, -- Manaflare Gloves
        legs = 280453, -- Manaflare Pants
        shoulder = 280454, -- Manaflare Mantle
        chest = 280450, -- Manaflare Robes
        head = 280455, -- Manaflare Crown
      },
      plain = { main = 2535 }, -- War Staff
      prestige = { main = 13161 }, -- Trindlehaven Staff
      cast = 53, -- SpellCastDirected
    },
  },
  WARLOCK = {
    display = 14554, -- Dreadsteed
    hero = {
      start = CLOTH,
      set = { -- Dreadmist Raiment
        wrist = 16703, -- Dreadmist Bracers
        waist = 16702, -- Dreadmist Belt
        feet = 16704, -- Dreadmist Sandals
        hands = 16705, -- Dreadmist Wraps
        legs = 16699, -- Dreadmist Leggings
        shoulder = 16701, -- Dreadmist Mantle
        chest = 16700, -- Dreadmist Robe
        head = 16698, -- Dreadmist Mask
      },
      tier1 = { -- Demonheart Raiment
        feet = 280889, -- Demonheart Boots
        hands = 280888, -- Demonheart Gloves
        legs = 280886, -- Demonheart Leggings
        shoulder = 280882, -- Demonheart Spaulders
        chest = 280883, -- Demonheart Robes
        head = 280887, -- Demonheart Skullcap
      },
      plain = { main = 2527 }, -- Battle Staff
      prestige = { main = 20536 }, -- Soul Harvester
      cast = 53, -- SpellCastDirected
    },
  },
  DRUID = {
    attack = 16, cast = 53, -- AttackUnarmed, SpellCastDirected
    states = {
      { buff = 9454, display = 2281, race = { Tauren = 2289 } }, -- Bear Form
      { card = 768, display = 892, race = { Tauren = 8571 } }, -- Cat Form
      { card = 439745, display = 864 }, -- Tree of Life
      { card = 24858, display = 15374, race = { Tauren = 15375 } }, -- Moonkin Form
    },
    hero = {
      start = LEATHER,
      set = { -- Wildheart Raiment
        wrist = 16714, -- Wildheart Bracers
        waist = 16716, -- Wildheart Belt
        feet = 16715, -- Wildheart Boots
        hands = 16717, -- Wildheart Gloves
        legs = 16719, -- Wildheart Kilt
        shoulder = 16718, -- Wildheart Spaulders
        chest = 16706, -- Wildheart Vest
        head = 16720, -- Wildheart Cowl
      },
      tier1 = { -- Grovekeeper Raiment
        feet = 280967, -- Grovekeeper Boots
        hands = 280965, -- Grovekeeper Handguards
        legs = 280971, -- Grovekeeper Legguards
        shoulder = 280976, -- Grovekeeper Pauldrons
        chest = 280974, -- Grovekeeper Chestguard
        head = 280977, -- Grovekeeper Cover
      },
      plain = { main = 2527 }, -- Battle Staff
      prestige = { main = 22458 }, -- Moonshadow Stave
      attack = 18, cast = 53, -- Attack2H, SpellCastDirected
    },
  },
}

-- Race ids: Human 1, Orc 2, Dwarf 3, Night Elf 4, Undead 5, Tauren 6,
-- Gnome 7, Troll 8, Skyborne 95 (Alliance) and 96 (Horde).
Content.heroRaces = {
  known = { 1, 2, 3, 4, 5, 6, 7, 8, 95, 96 },
  canPlay = {
    WARRIOR = { 1, 2, 3, 4, 5, 6, 7, 8, 95, 96 },
    PALADIN = { 1, 3, 5 },
    HUNTER = { 1, 2, 3, 4, 6, 8, 95, 96 },
    ROGUE = { 1, 2, 3, 4, 5, 7, 8, 95, 96 },
    PRIEST = { 1, 3, 4, 5, 7, 8 },
    SHAMAN = { 2, 3, 6, 8, 96 },
    MAGE = { 1, 2, 5, 7, 8, 95 },
    WARLOCK = { 1, 2, 5, 7, 8 },
    DRUID = { 4, 6, 95, 96 },
  },
  stand = {
    PALADIN = { Alliance = 1, Horde = 5 }, -- Human, Undead
    HUNTER = { Alliance = 3, Horde = 2 }, -- Dwarf, Orc
    ROGUE = { Alliance = 1, Horde = 5 }, -- Human, Undead
    PRIEST = { Alliance = 1, Horde = 5 }, -- Human, Undead
    SHAMAN = { Alliance = 3, Horde = 2 }, -- Dwarf, Orc
    MAGE = { Alliance = 1, Horde = 5 }, -- Human, Undead
    WARLOCK = { Alliance = 1, Horde = 5 }, -- Human, Undead
    DRUID = { Alliance = 4, Horde = 6 }, -- Night Elf, Tauren
  },
}
