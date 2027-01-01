local addonName, ns = ...

-- Presentation only, outside the hashed content: the achievements
-- (design.md section 6), goals a profile reaches once for good, and what
-- reaching them unlocks. UI/Achievements.lua weighs them against the saved
-- progress and codex, saves the steps earned, and is the only place the
-- hero's outfits (Content/Outfits.lua) and tier 1 pieces (Content/Skins.lua)
-- unlock from.
--
-- A row:
--   id       its key in the saved steps: kept for good, never given to
--            another goal.
--   tab      the panel's tab it shows in: "start", "class", "armour",
--            "codex" or "endless".
--   name     the locale key of its name; a class row's names the class
--            (%s), the others are whole.
--   icon     a file id under Interface/Icons the Forever client holds.
--   class    a class row's class; armour, an armour row's type, as
--            Content.classArmour gives it.
--   kind     what it counts: "best", the highest keystone won with its
--            class or, for an armour row, with any class of its type;
--            "codex", the codex entries of its part done (UI/Codex.lua);
--            "endless", the furthest Endless wave reached with its class,
--            or with any class for a row without one; "start", an easy goal
--            of a new player's first runs, held until the third run has
--            finished (UI/Achievements.lua).
--   count    a start row's count: finished "runs", "wins", "bosses" and
--            enemies ("kills") killed, "codex" entries done, "keep" points
--            spent, "classes" with a finished run, or the other start rows
--            earned ("starts").
--   keystone an Endless row's lowest keystone: only Endless runs of that
--            keystone or higher count; any when unset.
--   part     a codex row's entries: "all", every entry; "class", the cards
--            of one class, the class closest to all of them; "neutral",
--            the neutral cards; "enemies", "bosses" or "affixes".
--   desc     a start, codex or class-free Endless row's locale key for its
--            goal, formatted with its step's count when it has steps, then
--            an Endless row's keystone. A best row's goal, and a class
--            Endless row's, is said from its kind, class or armour and
--            steps.
--   steps    the count each step needs, rising. A codex row without steps
--            has one: every entry of its part, however many the content
--            holds.
--   rewards  by step, what that step unlocks: { outfit = key } of
--            Content.outfits, { tier1 = slot }, the row's class's tier 1
--            piece of that slot, or { gift = "shoulder" }, every class's
--            starter shoulders (UI/Skin.lua).
--   giftDesc the goal on a client that gives the row's gift, which names
--            it; desc elsewhere.
--
-- The rewards keep the keystone rules that granted them before the
-- achievements: a class's outfit at a win at +5 with it, an armour type's
-- at +7 with any class of that type, and the tier 1 pieces at +10 to +15
-- in the order of Skin.TIER1_SLOTS; a profile's bests earn them again.
-- A class's dungeon set 2 outfit is Endless's reward (design.md section
-- 5): its Survivor, Endless wave 30 with the class.

local Content = ns.Content or {}
ns.Content = Content

-- Each class's icon (interface/icons/classicon_<class>).
local CLASS_ICON = {
	WARRIOR = 626008,
	PALADIN = 626003,
	HUNTER = 626000,
	ROGUE = 626005,
	PRIEST = 626004,
	SHAMAN = 626006,
	MAGE = 626001,
	WARLOCK = 626007,
	DRUID = 625999,
}
-- The menu's figure shows it where the hero cannot.
Content.classIcons = CLASS_ICON
-- achievement_challengemode_gold
local CHAMPION_ICON = 618858
-- spell_nature_timestop
local SURVIVOR_ICON = 136106

-- The rows in the panel's order. The lint of this file's section bars the
-- length operator, so they are counted as they are added.
local rows, n = {}, 0
local function add(row)
	n = n + 1
	rows[n] = row
end

-- The classes in the order of Content.classes, loaded before this file.
local classes = Content.classes
local i = 1
while classes[i] do
	local class = classes[i]
	add({
		id = class .. "_ADEPT",
		tab = "class",
		name = "ACH_ADEPT_FMT",
		icon = CLASS_ICON[class],
		class = class,
		kind = "best",
		steps = { 5 },
		rewards = { { outfit = class } },
	})
	add({
		id = class .. "_CHAMPION",
		tab = "class",
		name = "ACH_CHAMPION_FMT",
		icon = CHAMPION_ICON,
		class = class,
		kind = "best",
		steps = { 10, 11, 12, 13, 14, 15 },
		rewards = {
			{ tier1 = "feet" },
			{ tier1 = "hands" },
			{ tier1 = "legs" },
			{ tier1 = "shoulder" },
			{ tier1 = "chest" },
			{ tier1 = "head" },
		},
	})
	add({
		id = class .. "_SURVIVOR",
		tab = "class",
		name = "ACH_SURVIVOR_FMT",
		icon = SURVIVOR_ICON,
		class = class,
		kind = "endless",
		steps = { 30 },
		rewards = { { outfit = class .. "_SET2" } },
	})
	i = i + 1
end

local function veteran(key, icon)
	add({
		id = key .. "_VETERAN",
		tab = "armour",
		name = "ACH_" .. key .. "_VETERAN",
		icon = icon,
		armour = key,
		kind = "best",
		steps = { 7 },
		rewards = { { outfit = key } },
	})
end
-- inv_chest_cloth_04, inv_chest_leather_03, inv_chest_chain_05,
-- inv_chest_plate03
veteran("CLOTH", 132645)
veteran("LEATHER", 132718)
veteran("MAIL", 132627)
veteran("PLATE", 132738)

local codex = {
	-- inv_misc_book_09
	{ id = "CODEX_100", icon = 133741, part = "all", desc = "ACH_CODEX_N_FMT", steps = { 100 } },
	-- inv_misc_book_10
	{ id = "CODEX_220", icon = 133742, part = "all", desc = "ACH_CODEX_N_FMT", steps = { 220 } },
	-- inv_misc_book_11
	{ id = "CODEX_ALL", icon = 133743, part = "all", desc = "ACH_CODEX_ALL_DESC" },
	-- inv_misc_ticket_tarot_stack_01
	{ id = "CODEX_CLASS", icon = 134493, part = "class", desc = "ACH_CODEX_CLASS_DESC" },
	-- inv_misc_bag_10
	{ id = "CODEX_NEUTRAL", icon = 133639, part = "neutral", desc = "ACH_CODEX_NEUTRAL_DESC" },
	-- inv_misc_monsterhead_01
	{ id = "CODEX_ENEMIES", icon = 134299, part = "enemies", desc = "ACH_CODEX_ENEMIES_DESC" },
	-- inv_misc_head_dragon_black
	{ id = "CODEX_BOSSES", icon = 134154, part = "bosses", desc = "ACH_CODEX_BOSSES_DESC" },
	-- inv_misc_bone_humanskull_01
	{ id = "CODEX_AFFIXES", icon = 133730, part = "affixes", desc = "ACH_CODEX_AFFIXES_DESC" },
}
i = 1
while codex[i] do
	local row = codex[i]
	row.tab = "codex"
	row.name = "ACH_" .. row.id
	row.kind = "codex"
	add(row)
	i = i + 1
end

-- The enrage's wave is Sim/Endless.lua's, 30 waves past the last of the
-- roster's 20.
add({
	id = "ENDLESS_ENRAGE",
	tab = "endless",
	name = "ACH_ENDLESS_ENRAGE",
	-- racial_troll_berserk
	icon = 135727,
	kind = "endless",
	desc = "ACH_ENDLESS_ENRAGE_DESC",
	steps = { 50 },
})
add({
	id = "ENDLESS_HIGH",
	tab = "endless",
	name = "ACH_ENDLESS_HIGH",
	-- inv_misc_pocketwatch_01
	icon = 134376,
	kind = "endless",
	keystone = 10,
	desc = "ACH_ENDLESS_HIGH_DESC",
	steps = { 30 },
})

-- The easy goals of the first runs, in the Start tab's order. The last one
-- counts the others, so it stays after them: one weighing earns both.
local function start(id, count, icon, need)
	add({ id = id, tab = "start", name = "ACH_" .. id, icon = icon, kind = "start", count = count,
		desc = "ACH_" .. id .. "_DESC", steps = { need } })
end
start("START_RUNS", "runs", 134414, 3)
start("START_WIN", "wins", 134229, 1)
start("START_BOSSES", "bosses", 133447, 12)
add({ id = "CODEX_75", tab = "start", name = "ACH_CODEX_75", icon = 134939, kind = "start", count = "codex",
	desc = "ACH_CODEX_N_FMT", steps = { 75 } })
start("START_KILLS", "kills", 132349, 5000)
start("START_KEEP", "keep", 133053, 10)
start("START_CLASSES", "classes", 132288, 3)
add({ id = "START_ALL", tab = "start", name = "ACH_START_ALL", icon = 135039, kind = "start", count = "starts",
	desc = "ACH_START_ALL_DESC", giftDesc = "ACH_START_ALL_GIFT_DESC", steps = { 7 },
	rewards = { { gift = "shoulder" } } })

Content.achievements = rows
