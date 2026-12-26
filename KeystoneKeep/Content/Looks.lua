local addonName, ns = ...

-- Presentation only, outside the hashed content, like Content.visual.
-- Content.towerColor gives a class's tower a colour of its own, read
-- through the run header's class, where classes share a tower kind.
--
-- The tower overlay (UI/Tower.lua) reads the next three, keyed by class:
-- - towerState: the states the tower's badge shows, first match wins. An
--   entry names a buff (while it is up), a card (while it is owned) or a
--   slot ward kind (while that ward stands). icon is the badge, a
--   FileDataID; a kind entry without one takes the icon of the card that
--   places that ward. alpha, when given, is the tower's opacity in percent.
--   The badge leaves out a state the tower's model shows.
-- - ultRing: the buffs that draw a ring under the tower while they run,
--   in the ring's colour.
-- - pips: the counters shown on the tower, in rows in this order: n
--   pips of per points each, or with bar = true a thin bar the tower's
--   width, filled by the counter's share of its cap, in r, g and b
--   (0-255). A pip row starts with icon, a FileDataID (the card or node
--   that fills the counter, or the ability that fills or spends it where
--   no one card does), and its lit pips take r, g and b. cards,
--   when given, are card ids of which one must be owned for the row to
--   show: a counter that starts above 0 would otherwise show before its
--   card. A row's name and its line on the tooltip are the locale keys
--   PIP_<CLASS>_<ctr> and PIP_<CLASS>_<ctr>_TIP; a state's name,
--   HEROSTATE_<CLASS>_<buff, card or kind>.
--
-- Content.towerAbility gives an ability the tower fires a name and icon
-- of its own on the ability rows (UI/Labels.lua), in place of the card's
-- or node's that lists it: content id -> icon, a FileDataID, keyed by
-- class. Each one's name is the locale key ABILITY_<CLASS>_<id>. An entry
-- is an ability of its class that a list puts on the tower: the tower's
-- own, or a card's or tree node's (a kit ability no card lists, or a
-- spell a card lists beside the one it is named for). What fires in an
-- entry's place, or as a buff it starts ends, reads the entry's name.
-- The base attack, and what fires in its place, stays without a row.
--
-- Content.cardLook gives a card another look while another card is owned,
-- keyed by class: card id -> { card = the id of the card that turns the
-- look on, icon = a FileDataID }. While it is on, the card reads by the
-- locale keys LOOK_<CLASS>_<id> (its name), LOOK_<CLASS>_<id>_FACE and,
-- where set, _NOTE and _TIP, with the look's icon, in the draft (its Rank
-- cards included) and on the ability rows (UI/Labels.lua, Labels.cardKey).
-- The card's id, numbers and ranks stay its own. shows is the id of the
-- ability whose numbers its Rank cards give while the look is on.
--
-- Content.affixIcon gives each keystone affix its icon, a FileDataID, by
-- the affix's id (rules.affixes): the window's title bar shows the run's
-- affixes by these, and the tower's health bar Mortal Wound's while its
-- stacks stand (UI/Window.lua). Each one's name is the locale key
-- AFFIX_<id>. Icons both clients have that no card uses.

local Content = ns.Content or {}
ns.Content = Content

Content.affixIcon = {
  [1] = 136098, -- Fortified: Interface\Icons\Spell_Nature_StoneSkinTotem
  [2] = 132334, -- Mortal Wound: Interface\Icons\Ability_Warrior_BloodFrenzy
  [3] = 132333, -- Battle Shout: Interface\Icons\Ability_Warrior_BattleShout
  [4] = 133730, -- Tyrannical: Interface\Icons\INV_Misc_Bone_HumanSkull_01
  [5] = 132277, -- Wild Rage: Interface\Icons\Ability_Racial_BloodRage
}

Content.towerColor = {
  WARRIOR = { r = 199, g = 156, b = 110 },
}

Content.towerState = {
  WARRIOR = {
    { card = 772, icon = 132349 }, -- Battle Stance, with Rend
    { card = 1680, icon = 132275 }, -- Berserker Stance, with Whirlwind
    { card = 6572, icon = 132341 }, -- Defensive Stance, with Revenge
  },
  PALADIN = {
    { kind = 2802 }, -- Seal of Righteousness
    { kind = 2803 }, -- Seal of Fury
    { kind = 2804 }, -- Seal of Command
    { kind = 2805 }, -- Seal of the Crusader
    { kind = 2806 }, -- Seal of Justice
    { kind = 2807 }, -- Seal of Wisdom
  },
  HUNTER = {
    { kind = 3816 }, -- Aspect of the Hawk
    { kind = 3817 }, -- Aspect of the Monkey
  },
  ROGUE = {
    { buff = 4451, icon = 132320, alpha = 50 }, -- Stealth
    { buff = 4460, alpha = 50 }, -- Shadow Dance
  },
  PRIEST = {
    { card = 15473, icon = 136200 }, -- Shadowform
  },
  SHAMAN = {
    { card = 8232, icon = 136018 }, -- Windfury Weapon, the imbued weapon
  },
  MAGE = {
    { kind = 7803 }, -- Frost Armor
    { kind = 7804 }, -- Mage Armor
  },
  WARLOCK = {
    { kind = 8815 }, -- Demonic Sacrifice
  },
  DRUID = {
    { buff = 9454, icon = 132276 }, -- Bear Form
    { card = 768, icon = 132115 }, -- Cat Form, while Feral is owned
    { card = 439745, icon = 132145 }, -- Tree of Life
    { card = 24858, icon = 136036 }, -- Moonkin Form
  },
}

Content.ultRing = {
  WARRIOR = {
    { buff = 1452, r = 220, g = 50, b = 40 }, -- Recklessness
  },
  PALADIN = {
    { buff = 2453, r = 255, g = 220, b = 120 }, -- Templar's Bulwark
    { buff = 2454, r = 255, g = 235, b = 150 }, -- Avenging Wrath
  },
  HUNTER = {
    { buff = 3450, r = 240, g = 120, b = 60 }, -- Bestial Wrath
    { buff = 3451, r = 150, g = 210, b = 90 }, -- Rapid Fire
  },
  ROGUE = {
    { buff = 4454, r = 90, g = 200, b = 60 }, -- Venom
    { buff = 4460, r = 110, g = 60, b = 150 }, -- Shadow Dance
  },
  SHAMAN = {
    { buff = 1, r = 140, g = 190, b = 255 }, -- Rage of the Farseer
    { buff = 2, r = 255, g = 220, b = 150 }, -- Call of the Elements
  },
  MAGE = {
    { buff = 7451, r = 200, g = 150, b = 255 }, -- Arcane Power
    { buff = 7452, r = 255, g = 120, b = 30 }, -- Combustion
  },
}

Content.pips = {
  WARRIOR = {
    { ctr = 1501, bar = true, r = 255, g = 0, b = 0 }, -- Rage
  },
  PALADIN = {
    { ctr = 2500, n = 3, per = 1, icon = 236258, r = 120, g = 220, b = 255 }, -- Swift Retribution
    { ctr = 2501, n = 4, per = 1, icon = 135882, r = 240, g = 90, b = 60 }, -- Reckoning
  },
  HUNTER = {
    { ctr = 3500, n = 3, per = 1, icon = 132215, r = 120, g = 210, b = 80 }, -- Mongoose Bite
  },
  ROGUE = {
    { ctr = 4501, n = 5, per = 1, icon = 132292, r = 235, g = 70, b = 70 }, -- combo points, Eviscerate's icon: no one card fills them
  },
  PRIEST = {
    { ctr = 5500, n = 3, per = 1, icon = 135863, r = 230, g = 230, b = 255 }, -- Inner Focus
    { ctr = 5501, n = 3, per = 1, icon = 136051, r = 160, g = 90, b = 220, cards = { 18137 } }, -- Shadowguard
  },
  SHAMAN = {
    { ctr = 1, n = 3, per = 1, icon = 237584, r = 170, g = 110, b = 255 }, -- Maelstrom Weapon
    { ctr = 2, n = 3, per = 1, icon = 136051, r = 80, g = 170, b = 255, cards = { 324 } }, -- Lightning Shield orbs
  },
  MAGE = {
    { ctr = 7501, n = 4, per = 1, icon = 135735, r = 190, g = 110, b = 255 }, -- Arcane Charges
    { ctr = 7502, n = 3, per = 1, icon = 135809, r = 255, g = 130, b = 40 }, -- Heat
  },
  WARLOCK = {
    { ctr = 8501, n = 5, per = 10, icon = 136163, r = 190, g = 80, b = 220 }, -- soul shards
  },
  DRUID = {
    { ctr = 9501, n = 5, per = 1, icon = 132115, r = 235, g = 70, b = 70 }, -- combo points
    { ctr = 9502, n = 4, per = 1, icon = 236151, r = 130, g = 170, b = 255 }, -- Eclipse
    { ctr = 9503, n = 3, per = 1, icon = 134296, r = 200, g = 140, b = 70 }, -- Swipes toward Maul, the Swipe ability's icon
    { ctr = 9504, n = 3, per = 1, icon = 134206, r = 110, g = 220, b = 110 }, -- Lifebloom
  },
}

Content.cardLook = {
  SHAMAN = {
    [403] = { card = 8232, icon = 132223, shows = 20 }, -- Lightning Bolt reads the swing while Windfury is owned
  },
  DRUID = {
    [5176] = { card = 768, icon = 132140, shows = 9041 }, -- Wrath reads Claw while Feral is owned
  },
}

Content.towerAbility = {
  WARRIOR = {
    [1003] = 132307, -- Intercept
    [1020] = 132306, -- Sweeping Strikes, on the Rend card
    [1045] = 132306, -- Sweeping Strikes, its sweep
    [1033] = 136105, -- Thunder Clap, on the Revenge card
  },
  PALADIN = {
    [2001] = 135959, -- Judgement
    [2003] = 135963, -- Hammer of Justice
  },
  HUNTER = {
    [3002] = 132153, -- Scatter Shot
  },
  ROGUE = {
    [4003] = 132292, -- Eviscerate
    [4004] = 132219, -- Kick
  },
  PRIEST = {
    [5002] = 136164, -- Silence
    [5011] = 135940, -- Power Word: Shield
  },
  SHAMAN = {
    [2] = 136026, -- Earth Shock
    [20] = 132223, -- the weapon swing, on the Windfury Weapon card
  },
  MAGE = {
    [7002] = 135856, -- Counterspell
  },
  WARLOCK = {
    [8002] = 136145, -- Death Coil
  },
  DRUID = {
    [9002] = 132183, -- Feral Charge
    [9044] = 132276, -- Bear Form, the shift
    [9045] = 132276, -- Bear Form, its hold
    [9041] = 132140, -- Claw, on the Feral card
    [9042] = 132127, -- Ferocious Bite, on the Feral card
    [9043] = 134296, -- Swipe, on the Feral card
    [9051] = 132136, -- Maul, on the Feral card
    [9046] = 132115, -- Cat Form, the shift back
    [9056] = 132115, -- Cat Form, the form's hold
    [9021] = 135753, -- Starfire, on the Moonkin Form card
    [9022] = 135753, -- Eclipse Starfire, on the Moonkin Form card
    [9030] = 236170, -- Typhoon, on the Moonkin Form card
  },
}
