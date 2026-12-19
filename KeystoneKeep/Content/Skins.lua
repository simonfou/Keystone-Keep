local addonName, ns = ...

-- Presentation only, outside the hashed content: the creature displays
-- the tower's 3D model shows, keyed by class. Every class has an entry;
-- a class without one keeps the 2D tower.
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
-- for any other (or for a melee one when attack is unset); without them
-- the model only stands.
--
-- The Hunter's model is the beast that holds its pet slot: the skin's
-- own display is the wolf, which the slot starts with, and stands for
-- Lone Wolf too.

local Content = ns.Content or {}
ns.Content = Content

Content.skins = {
  WARRIOR = { display = 14541, faction = { Horde = 14542 } }, -- Battle Standard
  PALADIN = { display = 14584 }, -- Charger
  HUNTER = {
    display = 165, -- Wolf: the pet slot's first beast, and Lone Wolf
    states = {
      { ward = 3602, display = 704 }, -- Boar
      { ward = 3603, display = 838 }, -- Gorilla
      { ward = 3604, display = 1336 }, -- Wind Serpent
      { ward = 3605, display = 12168 }, -- Core Hound
    },
  },
  ROGUE = { display = 5908, faction = { Horde = 2684 } }, -- Flint Shadowmore of SI:7; Deathstalker Erland
  PRIEST = { display = 16031 }, -- Spirit of Redemption
  SHAMAN = { display = 4588 }, -- Earth totem
  MAGE = { display = 525 }, -- Water Elemental
  WARLOCK = { display = 14554 }, -- Dreadsteed
  DRUID = {
    attack = 16, cast = 53, -- AttackUnarmed, SpellCastDirected
    states = {
      { buff = 9454, display = 2281, race = { Tauren = 2289 } }, -- Bear Form
      { card = 768, display = 892, race = { Tauren = 8571 } }, -- Cat Form
      { card = 439745, display = 864 }, -- Tree of Life
      { card = 24858, display = 15374, race = { Tauren = 15375 } }, -- Moonkin Form
    },
  },
}
