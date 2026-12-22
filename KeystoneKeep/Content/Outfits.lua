local addonName, ns = ...

-- Presentation only, outside the hashed content: the outfits the tower's
-- hero can wear on Forever in place of the one its class's best keystone
-- gives (Content.skins), each a set of armour pieces keyed by the slot
-- names of Skin.SLOTS. A slot an outfit has no piece for is bare; the
-- weapon stays the keystone's. Achievements unlock them
-- (Content/Achievements.lua); UI/Outfit.lua says which are unlocked and
-- which the player chose.
--
-- Thirteen outfits: one per class (class), its rank 13 honour set, in
-- the player's faction's version (faction; a player of neither faction
-- wears the Alliance one), and one per armour type (armour), a
-- Scholomance set any class of that type wears. classArmour gives each
-- class's armour type. key names the outfit in the saved choice and in
-- the locale's OUTFIT_<key> (OUTFIT_<key>_<faction> for a class outfit).
--
-- Every piece has a valid ItemSparse record among those the server sent
-- the client (Cache/ADB/enUS/DBCache.bin, build 71542) and an
-- ItemModifiedAppearance row; only items the client holds records for
-- can draw.

local Content = ns.Content or {}
ns.Content = Content

Content.classArmour = {
  WARRIOR = "PLATE",
  PALADIN = "PLATE",
  HUNTER = "MAIL",
  SHAMAN = "MAIL",
  ROGUE = "LEATHER",
  DRUID = "LEATHER",
  PRIEST = "CLOTH",
  MAGE = "CLOTH",
  WARLOCK = "CLOTH",
}

Content.outfits = {
  {
    key = "WARRIOR",
    class = "WARRIOR",
    faction = {
      Alliance = { -- Field Marshal's Battlegear
        hands = 272793, feet = 272792, legs = 272788, chest = 272786, shoulder = 272789, head = 272787,
      },
      Horde = { -- Warlord's Battlegear
        hands = 272513, feet = 272510, legs = 272508, chest = 272506, shoulder = 272509, head = 272507,
      },
    },
  },
  {
    key = "PALADIN",
    class = "PALADIN",
    faction = {
      Alliance = { -- Field Marshal's Aegis
        hands = 273329, feet = 273330, legs = 273333, chest = 273331, shoulder = 273334, head = 273332,
      },
      Horde = { -- Warlord's Aegis
        hands = 274250, feet = 274251, legs = 274254, chest = 274252, shoulder = 274255, head = 274253,
      },
    },
  },
  {
    key = "HUNTER",
    class = "HUNTER",
    faction = {
      Alliance = { -- Field Marshal's Pursuit
        hands = 272772, feet = 272771, legs = 272776, chest = 272775, shoulder = 272777, head = 272774,
      },
      Horde = { -- Warlord's Pursuit
        hands = 272536, feet = 272534, legs = 272532, chest = 272530, shoulder = 272533, head = 272531,
      },
    },
  },
  {
    key = "ROGUE",
    class = "ROGUE",
    faction = {
      Alliance = { -- Field Marshal's Vestments
        hands = 272763, feet = 272755, legs = 272765, chest = 272762, shoulder = 272766, head = 272764,
      },
      Horde = { -- Warlord's Vestments
        hands = 272525, feet = 272523, legs = 272529, chest = 272528, shoulder = 272527, head = 272526,
      },
    },
  },
  {
    key = "PRIEST",
    class = "PRIEST",
    faction = {
      Alliance = { -- Field Marshal's Raiment
        hands = 272824, feet = 272823, legs = 272819, chest = 272821, shoulder = 272820, head = 272818,
      },
      Horde = { -- Warlord's Raiment
        hands = 272572, feet = 272570, legs = 272577, chest = 272576, shoulder = 272574, head = 272575,
      },
    },
  },
  {
    key = "SHAMAN",
    class = "SHAMAN",
    faction = {
      Alliance = { -- Field Marshal's Earthshaker
        hands = 274184, feet = 274183, legs = 274189, chest = 274187, shoulder = 274190, head = 274188,
      },
      Horde = { -- Warlord's Earthshaker
        hands = 272539, feet = 272538, legs = 272544, chest = 272542, shoulder = 272545, head = 272543,
      },
    },
  },
  {
    key = "MAGE",
    class = "MAGE",
    faction = {
      Alliance = { -- Field Marshal's Regalia
        hands = 272749, feet = 272746, legs = 272751, chest = 272752, shoulder = 272753, head = 272750,
      },
      Horde = { -- Warlord's Regalia
        hands = 272505, feet = 272504, legs = 272499, chest = 272500, shoulder = 272501, head = 272498,
      },
    },
  },
  {
    key = "WARLOCK",
    class = "WARLOCK",
    faction = {
      Alliance = { -- Field Marshal's Threads
        hands = 272808, feet = 272807, legs = 272803, chest = 272805, shoulder = 272804, head = 272802,
      },
      Horde = { -- Warlord's Threads
        hands = 272556, feet = 272554, legs = 272561, chest = 272560, shoulder = 272558, head = 272559,
      },
    },
  },
  {
    key = "DRUID",
    class = "DRUID",
    faction = {
      Alliance = { -- Field Marshal's Sanctuary
        hands = 272757, feet = 272768, legs = 272759, chest = 272761, shoulder = 272758, head = 272760,
      },
      Horde = { -- Warlord's Sanctuary
        hands = 272520, feet = 272519, legs = 272517, chest = 272514, shoulder = 272516, head = 272515,
      },
    },
  },
  {
    key = "CLOTH",
    armour = "CLOTH",
    pieces = { -- Necropile Raiment
      wrist = 14629, feet = 14631, legs = 14632, shoulder = 14633, chest = 14626,
    },
  },
  {
    key = "LEATHER",
    armour = "LEATHER",
    pieces = { -- Cadaverous Garb
      waist = 14636, hands = 14640, feet = 14641, legs = 14638, chest = 14637,
    },
  },
  {
    key = "MAIL",
    armour = "MAIL",
    pieces = { -- Bloodmail Regalia
      waist = 14614, hands = 14615, feet = 14616, legs = 14612, chest = 14611,
    },
  },
  {
    key = "PLATE",
    armour = "PLATE",
    pieces = { -- Deathbone Guardian
      waist = 14620, hands = 14622, feet = 14621, legs = 14623, chest = 14624,
    },
  },
}
