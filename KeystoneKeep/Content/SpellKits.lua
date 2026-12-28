local addonName, ns = ...

-- Presentation only, outside the hashed content, like Content/Looks.lua.
-- Content.spellKit gives an ability the tower fires the spell visual kit
-- the game plays on the tower's hero when the tower fires it, keyed by
-- class: ability content id -> kit id (UI/Skin.lua, through Compat/Model.lua).
-- A kit is the caster's cast kit (StartEvent 3, TargetType 1) of the spell
-- visual of the first card that lists the ability, a spell card before a
-- talent, from Forever 1.60.1.71619's SpellXSpellVisual and SpellVisualEvent
-- tables. Never a precast kit: every precast sound checked loops, and a
-- cast kit's sounds do not (SoundKit flag 512 is absent on them all).
-- Passives, buffs and the base attack have no entry and play nothing. Nor
-- has an ability whose kit holds only an animation and at most a sound
-- (Shield Slam, Hunter's Mark): it draws nothing, and playing it would clear
-- the visual the hero is showing.
-- An ability whose own spell has no visual on that build borrows a related
-- spell's kit, named on its line; so do the Hunter's traps, whose own kit
-- (277225) holds no model and drew nothing in game; the abilities that
-- fire a ward or a summon (Capacitor Totem, Envenom, Feral Spirit), Heroic
-- Throw and the base attacks (Holy Strike) play nothing.
-- Mind Flay borrows too: its own kit (429) is a white and blue burst over
-- the hero's whole chest, and each of the spell's three ticks, a second
-- apart, sets it off again, which was too bright in game.
-- Content.spellKitSound names the kits that carry a sound (a
-- SpellVisualKitEffect of type 5): the spell-sound mute plays none of
-- them. Content.spellKitMs shortens a kit, in milliseconds: the client
-- gives a kit no speed, only an end. Whirlwind's is a state that turns until it is cleared,
-- so it ends with the swing (UI/Skin.lua, GESTURE_SECONDS). Fan of Knives
-- throws its knives 22 yards out over a second, whatever the size of its
-- particles: it ends as the first ones reach the board's edge, about 5
-- yards from the hero at the hero's size there.

local Content = ns.Content or {}
ns.Content = Content

Content.spellKit = {
  WARRIOR = {
    [1011] = 324, -- Rend
    [1012] = 235311, -- Mortal Strike
    [1013] = 324, -- Overpower
    [1014] = 394, -- Execute
    [1015] = 276113, -- Spearing Strike
    [1016] = 44, -- Charge
    [1018] = 263039, -- Victory Rush
    [1021] = 369, -- Whirlwind
    [1022] = 324, -- Bloodthirst
    [1028] = 324, -- Raging Blow
    [1029] = 235308, -- Piercing Howl
    [1031] = 506, -- Revenge
    [1033] = 506, -- Revenge
    [1041] = 366, -- Cleave
    [1045] = 324, -- Rend
  },
  PALADIN = {
    [2040] = 119, -- Holy Shock (borrows Exorcism)
    [2041] = 191, -- Light's Vigil
    [2042] = 119, -- Exorcism
    [2060] = 165, -- Consecration
    [2061] = 165, -- Consecration
    [2063] = 5010, -- Holy Shield
    [2064] = 753, -- Retribution Aura
    [2065] = 11015, -- Righteous Hammer
    [2066] = 5010, -- Avenger's Shield (borrows Holy Shield)
    [2080] = 6409, -- Hammer of Wrath
    [2081] = 11088, -- Divine Storm
  },
  HUNTER = {
    [3044] = 189, -- Intimidation
    [3045] = 189, -- Intimidation
    [3060] = 38, -- Explosive Trap (borrows Fire Blast)
    [3062] = 38, -- Immolation Trap (borrows Fire Blast)
    [3064] = 202, -- Freezing Trap (borrows Frostbolt)
    [3066] = 324, -- Raptor Strike
    [3067] = 506, -- Mongoose Bite
    [3068] = 324, -- Lacerate
  },
  ROGUE = {
    [4003] = 399, -- Sinister Strike
    [4025] = 253, -- Mutilate (borrows Backstab)
    [4026] = 11409, -- Fan of Knives
    [4042] = 547, -- Riposte
    [4048] = 407, -- Gouge
    [4061] = 253, -- Backstab
    [4062] = 4491, -- Hemorrhage
  },
  PRIEST = {
    [5021] = 218, -- Shadow Word: Pain
    [5022] = 5670, -- Starshards
    [5024] = 237275, -- Shadowguard
    [5025] = 218, -- Feedback
    [5040] = 3154, -- Holy Nova
    [5041] = 61, -- Holy Fire
    [5042] = 267, -- Chastise
    [5044] = 188, -- Prayer of Mending
    [5045] = 263056, -- Confounding Flash
    [5060] = 218, -- Mind Flay (borrows Shadow Word: Pain)
    [5061] = 218, -- Devouring Plague
    [5062] = 218, -- Mind Blast
    [5064] = 4910, -- Mind Control
    [5065] = 389, -- Psychic Scream
    [5066] = 6778, -- Shadow Word: Death
  },
  SHAMAN = {
    [10] = 321, -- Chain Lightning
    [11] = 38, -- Flame Shock
    [12] = 38, -- Lava Burst
    [13] = 204, -- Frost Shock
    [20] = 181, -- Windfury Weapon
    [21] = 243245, -- Stormstrike
    [22] = 38, -- Lava Lash (borrows Flame Shock)
    [23] = 237275, -- Lightning Shield
    [32] = 38, -- Fire Nova (borrows Flame Shock)
    [35] = 181, -- Totemic Recall
  },
  MAGE = {
    [7021] = 730, -- Arcane Blast
    [7022] = 1004, -- Arcane Explosion
    [7023] = 730, -- Arcane Wrath
    [7024] = 730, -- Arcane Barrage
    [7040] = 38, -- Fireball
    [7041] = 38, -- Pyroblast
    [7042] = 38, -- Fire Blast
    [7043] = 984, -- Blast Wave
    [7045] = 194828, -- Frostfire Bolt
    [7046] = 38, -- Scorch
    [7047] = 61, -- Flamestrike
    [7050] = 61, -- Living Bomb
    [7051] = 61, -- Living Bomb
    [7060] = 202, -- Frostbolt
    [7061] = 202, -- Frost Blast
    [7062] = 202, -- Ice Lance
    [7063] = 160, -- Frost Nova
    [7064] = 1027, -- Cone of Cold
    [7067] = 203, -- Frozen Orb
    [7070] = 5390, -- Blizzard
  },
  WARLOCK = {
    [8020] = 118, -- Corruption
    [8022] = 118, -- Siphon Life
    [8023] = 948, -- Drain Soul
    [8024] = 280346, -- Wrack
    [8025] = 118, -- Seed of Corruption (borrows Corruption or Shadow Bolt)
    [8026] = 118, -- Seed of Corruption (borrows Corruption or Shadow Bolt)
    [8053] = 38, -- Searing Pain
    [8054] = 118, -- Hand of Gul'dan (borrows Corruption or Shadow Bolt)
    [8055] = 118, -- Hand of Gul'dan (borrows Corruption or Shadow Bolt)
    [8070] = 61, -- Immolate
    [8071] = 38, -- Conflagrate
    [8072] = 280599, -- Shadowburn
    [8073] = 38, -- Soul Fire
    [8080] = 38, -- Incinerate
  },
  DRUID = {
    [9023] = 730, -- Moonfire
    [9024] = 37, -- Insect Swarm
    [9025] = 181, -- Entangling Roots
    [9027] = 61, -- Sunfire
    [9029] = 8712, -- Starfall
    [9047] = 269, -- Rake
    [9048] = 3330, -- Rip
    [9050] = 182, -- Lacerate
    [9052] = 277891, -- Primal Bite
    [9054] = 3373, -- Shred
    [9064] = 181, -- Force of Nature
    [9065] = 181, -- Thorns
    [9066] = 181, -- Rejuvenation
    [9067] = 181, -- Rejuvenation
    [9068] = 181, -- Wild Growth
    [9069] = 183, -- Swiftmend
    [9070] = 242997, -- Nature's Swiftness
    [9072] = 181, -- Lifebloom
  },
}

Content.spellKitMs = {
  [369] = 1000, -- Whirlwind
  [11409] = 250, -- Fan of Knives
}

Content.spellKitSound = {
  [37] = true,
  [38] = true,
  [44] = true,
  [61] = true,
  [118] = true,
  [119] = true,
  [160] = true,
  [165] = true,
  [181] = true,
  [182] = true,
  [183] = true,
  [188] = true,
  [189] = true,
  [191] = true,
  [202] = true,
  [203] = true,
  [204] = true,
  [218] = true,
  [253] = true,
  [267] = true,
  [269] = true,
  [321] = true,
  [324] = true,
  [366] = true,
  [369] = true,
  [389] = true,
  [394] = true,
  [399] = true,
  [407] = true,
  [506] = true,
  [547] = true,
  [730] = true,
  [753] = true,
  [948] = true,
  [984] = true,
  [1004] = true,
  [1027] = true,
  [3154] = true,
  [3330] = true,
  [3373] = true,
  [4491] = true,
  [4910] = true,
  [5010] = true,
  [5390] = true,
  [6778] = true,
  [11015] = true,
  [11088] = true,
  [11409] = true,
  [194828] = true,
  [235308] = true,
  [235311] = true,
  [242997] = true,
  [243245] = true,
  [263039] = true,
  [263056] = true,
  [276113] = true,
  [277891] = true,
  [280346] = true,
  [280599] = true,
}

-- What an ability's hit looks like on the enemy it lands on, by name: each
-- name is a look of UI/Impacts.lua, which draws it on the board, on Forever
-- only. An ability of the tower's side that hits takes its entry in
-- Content.impactOf, keyed by class like Content.spellKit; false shows
-- nothing. Without an entry, a pet's own attack shows nothing, a melee
-- ability takes Content.impactMelee and any other its school's look. The
-- entries follow the impact kit of the ability's own spell visual on
-- Forever 1.60.1.71619 (TargetType 2), several kits sharing a look: the
-- red burst of Rend and Rip, the violet flash of Mortal Strike, the
-- magic burst of Aimed Shot, the lightning of Thunder Clap.
-- blast, pillar, flames, icetrap and frostnova lie on the ground: they
-- show once, where the ability's area is centred and sized by its width,
-- in place of a look on each enemy in it. The Hunter's traps take theirs
-- on the area they set off, not on the drop. blast follows the kit
-- Explosive Trap and Flamestrike play on the ground itself (TargetType 3);
-- pillar is blast without its cracked ground, which Flamestrike's ward
-- shows for as long as it burns (cracks in its look, UI/Board.lua).
Content.impactMelee = "slash"

Content.impactSchool = {
  [1] = "shot", -- Physical, not melee
  [2] = "nature",
  [3] = "fire",
  [4] = "frost",
  [5] = "holy",
  [6] = "shadow",
  [7] = "arcane",
}

Content.impactOf = {
  WARRIOR = {
    [1003] = "bash", -- Intercept
    [1011] = "bleed", -- Rend
    [1012] = "heavy", -- Mortal Strike
    [1013] = "heavy", -- Overpower
    [1014] = "heavy", -- Execute
    [1015] = "heavy", -- Spearing Strike
    [1016] = "bash", -- Charge
    [1017] = "heavy", -- Execute
    [1018] = "heavy", -- Victory Rush
    [1019] = "bleed", -- Bladestorm's Rend
    [1022] = "bleed", -- Bloodthirst
    [1024] = "slash", -- Heroic Throw
    [1027] = "bash", -- Improved Intercept
    [1028] = "heavy", -- Raging Blow
    [1031] = "heavy", -- Revenge
    [1032] = "bash", -- Shield Slam
    [1033] = "lightning", -- Thunder Clap
    [1034] = "bash", -- Concussion Blow
    [1035] = false, -- Taunt
    [1036] = "bash", -- Charge
    [1038] = "bash", -- Shield Bash
    [1044] = "bash", -- Shield Bash
  },
  PALADIN = {
    [2002] = "holystrike", -- Holy Strike
    [2003] = "smite", -- Hammer of Justice
    [2020] = "smite", -- Judgement of Righteousness
    [2021] = "holylow", -- Seal of Righteousness
    [2022] = "smite", -- Judgement of Fury
    [2023] = "holylow", -- Seal of Fury
    [2024] = "smite", -- Judgement of Command
    [2025] = "holylow", -- Seal of Command
    [2026] = "smite", -- Judgement of the Crusader
    [2027] = "smite", -- Judgement of Justice
    [2029] = "smite", -- Judgement of Wisdom
    [2042] = "smite", -- Exorcism
    [2060] = "holylow", -- Consecration
    [2061] = "holylow", -- Consecration
    [2063] = "holylow", -- Holy Shield
    [2064] = "holylow", -- Retribution Aura
    [2065] = "holystrike", -- Righteous Hammer
    [2069] = false, -- Righteous Fury's taunt
    [2080] = "smite", -- Hammer of Wrath
    [2081] = "holystrike", -- Divine Storm
  },
  HUNTER = {
    [3010] = "icetrap", -- Frost Trap's root
    [3044] = "bash", -- Intimidation
    [3045] = "bleed", -- Intimidation
    [3050] = "arcane", -- Aimed Shot
    [3053] = false, -- Hunter's Mark
    [3054] = "arcane", -- Sniper Shot
    [3057] = "poison", -- Serpent Sting
    [3058] = "arcane", -- Concussive Shot
    [3061] = "blast", -- Explosive Trap
    [3063] = "flames", -- Immolation Trap
    [3065] = "icetrap", -- Freezing Trap
    [3066] = "heavy", -- Raptor Strike
    [3067] = "heavy", -- Mongoose Bite
    [3068] = "bleed", -- Lacerate
    [3069] = "bash", -- Strider Kick
    [3070] = "nature", -- Entrapment
  },
  ROGUE = {
    [4003] = "heavy", -- Eviscerate
    [4004] = "bash", -- Kick
    [4011] = "poison", -- the venom ultimate
    [4020] = "poison", -- Deadly Poison
    [4021] = "poison", -- Instant Poison
    [4022] = "poison", -- Crippling Poison
    [4023] = "poison", -- Mind-numbing Poison
    [4024] = "poison", -- Occult Poison
    [4025] = "heavy", -- Mutilate
    [4027] = "poison", -- Envenom
    [4028] = "bleed", -- Garrote
    [4030] = "bash", -- Kidney Shot
    [4042] = "slash", -- Riposte
    [4045] = "bash", -- Cheap Shot
    [4046] = false, -- Kick's lockout
    [4048] = "bash", -- Gouge
    [4060] = "heavy", -- Ambush
    [4061] = "heavy", -- Backstab
    [4062] = "bleed", -- Hemorrhage
    [4065] = "bleed", -- Rupture
    [4066] = "bash", -- Sap
  },
  PRIEST = {
    [5012] = "holylow", -- Reflective Shield
    [5022] = "star", -- Starshards
    [5041] = "smite", -- Holy Fire
    [5042] = "smite", -- Chastise
    [5044] = "holylow", -- Prayer of Mending
  },
  SHAMAN = {
    [1] = "lightning", -- Lightning Bolt
    [6] = "lightning", -- the lightning ultimate
    [10] = "lightning", -- Chain Lightning
    [12] = "fireburst", -- Lava Burst
    [16] = "lightning", -- Eye of the Storm
    [17] = "lightning", -- Elemental Rage
    [21] = "lightning", -- Stormstrike
    [22] = "fire", -- Lava Lash
    [23] = "lightning", -- Lightning Shield
    [24] = "lightning", -- Maelstrom Weapon
    [34] = "lightning", -- Capacitor Totem
  },
  MAGE = {
    [7040] = "fireburst", -- Fireball
    [7041] = "fireburst", -- Pyroblast
    [7044] = false, -- Impact's stun
    [7048] = "pillar", -- Flamestrike
    [7051] = "fireburst", -- Living Bomb
    [7063] = "frostnova", -- Frost Nova
    [7073] = "frostnova", -- Ice Barrier's nova
  },
  WARLOCK = {
    [8012] = "fireburst", -- Infernal's landing
    [8071] = "fireburst", -- Conflagrate
    [8073] = "fireburst", -- Soul Fire
    [8078] = false, -- Aftermath's daze
    [8079] = false, -- Pyroclasm's stun
  },
  DRUID = {
    [9002] = "bash", -- Feral Charge
    [9012] = "claw", -- Berserk
    [9021] = "star", -- Starfire
    [9022] = "star", -- Eclipse Starfire
    [9023] = "moonbeam", -- Moonfire
    [9024] = "poison", -- Insect Swarm
    [9026] = false, -- Starfire's stun
    [9027] = "sunbeam", -- Sunfire
    [9029] = "star", -- Starfall
    [9041] = "claw", -- Claw
    [9042] = "bleed", -- Ferocious Bite
    [9043] = "claw", -- Swipe
    [9047] = "claw", -- Rake
    [9048] = "bleed", -- Rip
    [9049] = "bleed", -- Pounce
    [9050] = "bleed", -- Lacerate
    [9051] = "heavy", -- Maul
    [9052] = "bleed", -- Primal Bite
    [9053] = "claw", -- Furor
    [9054] = "claw", -- Shred
    [9055] = "bash", -- Bash
  },
}

-- The missile an ability flies to its target in place of the board's
-- tracer, by name: each is a look of UI/Bolts.lua, drawn on Forever only.
-- Keyed by class like Content.spellKit; false shows none, for a strike at
-- arm's length with no melee tag (a poison or a Seal on the blow), for what
-- another ability's hit or cast sets off on its own target (a stun, a
-- chill) and for a taunt or a mark. Without an entry, a melee ability, a
-- pet's bite, an area and a drop show nothing in flight and any other
-- ability takes its school's look. A look is for a spell whose own visual
-- has a missile on Forever 1.60.1.71619 (SpellVisual's missile set), or
-- whose triggered spell's has (Arcane Missiles), and for the abilities that
-- cast that same spell for free: it serves the spells that share a missile
-- model there. The others are for a spell with no missile that its school's
-- would not suit: an arrow for the Hunter's shots, an arcane bolt for the
-- wand, lightning rather than nature's green for the Shaman's.
Content.missileSchool = {
  [1] = "dart", -- Physical, not melee
  [2] = "naturebolt",
  [3] = "firebolt",
  [4] = "frostblast",
  [5] = "holybolt",
  [6] = "darkbolt",
  [7] = "arcanebolt",
}

Content.missileOf = {
  WARRIOR = {
    [1035] = false, -- Taunt
  },
  PALADIN = {
    [2001] = false, -- Judgement: its Seal's judgement flies
    [2021] = false, -- Seal of Righteousness
    [2023] = false, -- Seal of Fury
    [2025] = false, -- Seal of Command
    [2028] = false, -- Seal of Justice's stun
    [2065] = "hammer", -- Righteous Hammer
    [2069] = false, -- Righteous Fury's taunt
    [2080] = "holywrath", -- Hammer of Wrath
  },
  HUNTER = {
    [3001] = "arrow", -- Auto Shot
    [3002] = "arrow", -- Scatter Shot
    [3029] = "lightning", -- the Wind Serpent's breath
    [3032] = "lavaburst", -- the Core Hound's
    [3050] = "arcanearrow", -- Aimed Shot
    [3051] = "arrow", -- Multi-Shot
    [3052] = "arcanearrow", -- Arcane Shot
    [3041] = false, -- Summon Hawk's dive: the hawk itself flies
    [3053] = false, -- Hunter's Mark
    [3054] = "snipe", -- Sniper Shot
    [3056] = "volley", -- Volley's pulse
    [3057] = "poisonarrow", -- Serpent Sting
    [3058] = "arcanearrow", -- Concussive Shot
    [3070] = false, -- Entrapment's root
  },
  ROGUE = {
    [4020] = false, -- Deadly Poison
    [4021] = false, -- Instant Poison
    [4022] = false, -- Crippling Poison
    [4023] = false, -- Mind-numbing Poison
    [4024] = false, -- Occult Poison
    [4027] = false, -- Envenom
    [4042] = false, -- Riposte
    [4043] = "bullet", -- Between the Eyes
    [4046] = false, -- Kick's lockout
    [4063] = "shuriken", -- Shuriken Toss
  },
  PRIEST = {
    [5044] = "mending", -- Prayer of Mending
    [5063] = false, -- Blackout's stun
  },
  SHAMAN = {
    [1] = "lightning", -- Lightning Bolt
    [10] = "lightning", -- Chain Lightning
    [11] = "fireball", -- Flame Shock
    [12] = "lavaburst", -- Lava Burst
    [15] = "fireball", -- Overcharge's Flame Shock
    [17] = "lightning", -- Elemental Rage's Lightning Bolt
    [23] = "lightning", -- Lightning Shield
    [24] = "lightning", -- Maelstrom Weapon's Lightning Bolt
    [27] = false, -- Flametongue, on a blow
  },
  MAGE = {
    [7001] = "arcanebolt", -- Shoot
    [7010] = false, -- Improved Counterspell's stun
    [7020] = "arcane", -- Arcane Missiles
    [7023] = "arcanewrath", -- Arcane Wrath
    [7024] = "barrage", -- Arcane Barrage
    [7040] = "fireball", -- Fireball
    [7041] = "pyroblast", -- Pyroblast
    [7044] = false, -- Impact's stun
    [7045] = "frostfire", -- Frostfire Bolt
    [7060] = "frostbolt", -- Frostbolt
    [7061] = "frostblast", -- Frost Blast
    [7062] = "icelance", -- Ice Lance
    [7065] = false, -- Frostbite's freeze
    [7066] = false, -- Frost Armor's chill
  },
  WARLOCK = {
    [8001] = "shadowbolt", -- Shadow Bolt
    [8073] = "pyroblast", -- Soul Fire
    [8078] = false, -- Aftermath's daze
    [8079] = false, -- Pyroclasm's stun
    [8080] = "incinerate", -- Incinerate
  },
  DRUID = {
    [9001] = "wrath", -- Wrath
    [9026] = false, -- Starfire's stun
  },
}
