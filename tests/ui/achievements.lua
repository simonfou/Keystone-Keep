-- The achievements of design.md section 6 (Content/Achievements.lua,
-- UI/Achievements.lua): goals a profile reaches once for good, from its
-- keystone wins and its codex, and the only path the hero's outfits, tier
-- 1 pieces and starter shoulders unlock by. They took over the keystone
-- rules that granted the outfits and pieces before them, keeping their
-- keystones, so a profile from before them loses nothing. The Start tab's
-- goals are the easy ones asked for on 2026-12-31: none is earned before a
-- player's third run has finished, and all seven give starter shoulders.
-- Built on the real content and saved data in the shape the addon writes
-- it.

local T = ...
local test, eq, check = T.test, T.eq, T.check

local SEEN, DONE = 1, 2
local PREFIX = "|cff66bbffKeystone Keep|r: "
local GOLD, PART, NONE = "1.00,0.82,0.00", "0.50,0.50,0.50", "0.22,0.22,0.22"

local function rgb(t) return ("%.2f,%.2f,%.2f"):format(t[1], t[2], t[3]) end

-- A class's saved progress after wins up to keystone best: every
-- milestone of each level claimed, the next level open.
local function played(best)
  local claimed = {}
  for level = 1, best do claimed[level] = 15 end
  return { unlocked = best + 1, best = best, claimed = claimed, nodes = 0, ult = 0, bonus = 0 }
end

local function profileOf(bests)
  local classes = {}
  for class, best in pairs(bests) do classes[class] = played(best) end
  return { classes = classes, keep = { ranks = {}, bonus = 0 } }
end

-- A client with saved as its saved variables, logged in; on Forever
-- unless classic. Returns it, the addon and what login printed.
local function session(saved, classic)
  local c = T.client({ saved = saved })
  if not classic then
    c.env.GetBuildInfo = function() return "1.60.1", "71542", "Dec 17 2026", 16001 end
    c.env.issecretvalue = function(v) return v == c.SECRET end
  end
  local ns = c.start()
  local printed = c.takePrinted()
  if not classic then c.fitOutfits(ns.Skin, ns.Content.skins, ns.Content.outfits) end
  c.slash("/kk")
  c.takePrinted()
  return c, ns, printed
end

-- The chat lines of printed that name an achievement.
local function achievementLines(printed)
  local out = {}
  for _, s in ipairs(printed) do
    if s:find("Achievement", 1, true) then out[#out + 1] = s end
  end
  return table.concat(out, " | ")
end

local function rowById(ns, id)
  for _, row in ipairs(ns.Content.achievements) do
    if row.id == id then return row end
  end
end

-- The real content's codex entries, read from the content itself: each
-- class's cards without the neutral ones, the neutral cards, the roster's
-- foes by rank and its affixes.
local function entries(ns)
  local C = ns.Content
  local out = { cards = {}, neutral = {}, enemies = {}, bosses = {}, affixes = {} }
  local shared = {}
  for _, card in ipairs(C.shared.cards) do
    shared[card.id] = true
    out.neutral[#out.neutral + 1] = card.id
  end
  for _, class in ipairs(C.classes) do
    local ids = {}
    for _, card in ipairs(C.sets[class].cards) do
      if not shared[card.id] then ids[#ids + 1] = card.id end
    end
    out.cards[class] = ids
  end
  for _, e in ipairs(C.roster.enemies) do
    local rank = (e.flags or 0) ~= 0 and out.bosses or out.enemies
    rank[#rank + 1] = e.kind
  end
  for _, a in ipairs(C.roster.rules.affixes) do out.affixes[#out.affixes + 1] = a.id end
  return out
end

-- Marks ids state in section, but the last but of them, left seen.
local function mark(section, ids, state, but)
  for i, id in ipairs(ids) do
    section[id] = i > #ids - (but or 0) and SEEN or state
  end
end

---------------------------------------------------------------------------
-- The achievements and their rewards

test("achievements: forty-nine, eight of the Start tab, an Adept, a Champion and a Survivor of each class, a Veteran of each armour type, eight of the codex and two of Endless, each named with its goal in words", function()
  local _, ns = session()
  local A = ns.Achievements
  local keys = T.localeKeys()
  local ids, tabs = {}, {}
  for _, row in ipairs(ns.Content.achievements) do
    check(type(row.id) == "string" and not ids[row.id], tostring(row.id) .. ": an id of its own")
    ids[row.id] = row
    tabs[row.tab] = (tabs[row.tab] or 0) + 1
    check(keys[row.name], row.id .. ": its name is set")
    check(row.kind == "best" or (row.kind == "endless" and row.class) or keys[row.desc], row.id .. ": its goal is set")
    check(type(row.icon) == "number", row.id .. ": an icon")
  end
  eq(#ns.Content.achievements, 49, "forty-nine achievements")
  eq(("%d %d %d %d %d"):format(tabs.start or 0, tabs.class or 0, tabs.armour or 0, tabs.codex or 0, tabs.endless or 0),
    "8 27 4 8 2", "on the Start, Classes, Armor, Codex and Endless tabs")
  for _, class in ipairs(ns.Content.classes) do
    check(ids[class .. "_ADEPT"] and ids[class .. "_CHAMPION"] and ids[class .. "_SURVIVOR"],
      class .. ": an Adept, a Champion and a Survivor")
  end

  local function said(id, k) return A.name(ids[id]) .. ": " .. A.goal(ids[id], k) end
  local starts = {}
  for _, row in ipairs(ns.Content.achievements) do
    if row.tab == "start" then starts[#starts + 1] = said(row.id) end
  end
  eq(table.concat(starts, " / "), "Back for More: finish 3 runs, won or lost / The Keep Stands: win a run at any keystone "
    .. "/ Boss Hunter: kill 12 lesser or end bosses / Page Turner: pick, kill or beat 75 codex entries "
    .. "/ Crowd Control: kill 5000 enemies / Home Improvement: spend 10 points in The Keep "
    .. "/ Altoholic: finish a run with 3 classes / First Steps: earn all seven: starter shoulders, all classes",
    "the Start tab's eight, in its order")
  eq(said("WARRIOR_ADEPT"), "Warrior Adept: win keystone +5 with the Warrior", "an Adept")
  eq(said("DRUID_CHAMPION"), "Druid Champion: win keystones +10 to +15 with the Druid", "a Champion")
  eq(said("DRUID_CHAMPION", 3), "Druid Champion: win keystone +12 with the Druid", "a Champion's third step")
  eq(said("CLOTH_VETERAN"), "Cloth Veteran: win keystone +7 with a Priest, Mage or Warlock", "a Veteran")
  eq(said("LEATHER_VETERAN"), "Leather Veteran: win keystone +7 with a Rogue or Druid", "another")
  eq(said("CODEX_220"), "Scholar of the Keep: pick, kill or beat 220 codex entries", "a codex count")
  eq(said("CODEX_ALL"), "Keeper of the Codex: pick, kill or beat every codex entry", "the whole codex")
  eq(said("CODEX_AFFIXES"), "Unbowed: win a run under every affix", "the affixes")
  eq(said("MAGE_SURVIVOR"), "Mage Survivor: reach Endless wave 30 with the Mage", "a Survivor")
  eq(said("ENDLESS_ENRAGE"), "Until the Enrage: hold out in Endless to the enrage at wave 50", "the enrage")
  eq(said("ENDLESS_HIGH"), "Endless Master: reach Endless wave 30 at keystone +10 or higher", "Endless at +10")
  for _, class in ipairs(ns.Content.classes) do
    eq(ids.ENDLESS_ENRAGE.steps[1], ns.Sim.Endless.enrageWave(ns.Main.spec(class)),
      class .. ": Until the Enrage's wave, the enrage's")
  end
end)

test("achievements: each outfit unlocks at one achievement step, a class's at +5, an armour type's at +7, a class's dungeon set 2 at Endless wave 30 with it, and each class's tier 1 pieces at its Champion's steps, feet at +10 to head at +15", function()
  local _, ns = session()
  local A = ns.Achievements
  local at = {}
  for _, row in ipairs(ns.Content.achievements) do
    for k, r in ipairs(row.rewards or {}) do
      if r.outfit then
        check(not at[r.outfit], r.outfit .. ": unlocked at one step")
        at[r.outfit] = A.name(row) .. (row.kind == "endless" and " w" or " +") .. row.steps[k]
      end
    end
  end
  local list = {}
  for _, o in ipairs(ns.Content.outfits) do list[#list + 1] = o.key .. ": " .. tostring(at[o.key]) end
  eq(table.concat(list, ", "), "WARRIOR: Warrior Adept +5, PALADIN: Paladin Adept +5, HUNTER: Hunter Adept +5, "
    .. "ROGUE: Rogue Adept +5, PRIEST: Priest Adept +5, SHAMAN: Shaman Adept +5, MAGE: Mage Adept +5, "
    .. "WARLOCK: Warlock Adept +5, DRUID: Druid Adept +5, CLOTH: Cloth Veteran +7, LEATHER: Leather Veteran +7, "
    .. "MAIL: Mail Veteran +7, PLATE: Plate Veteran +7, WARRIOR_SET2: Warrior Survivor w30, "
    .. "PALADIN_SET2: Paladin Survivor w30, HUNTER_SET2: Hunter Survivor w30, ROGUE_SET2: Rogue Survivor w30, "
    .. "PRIEST_SET2: Priest Survivor w30, SHAMAN_SET2: Shaman Survivor w30, MAGE_SET2: Mage Survivor w30, "
    .. "WARLOCK_SET2: Warlock Survivor w30, DRUID_SET2: Druid Survivor w30", "each outfit and the step that unlocks it")

  for _, class in ipairs(ns.Content.classes) do
    local row = rowById(ns, class .. "_CHAMPION")
    local steps = {}
    for k, r in ipairs(row.rewards) do
      steps[k] = "+" .. row.steps[k] .. " " .. tostring(r.tier1)
      check(ns.Skin.tier1Item(class, r.tier1), class .. ": a tier 1 piece in " .. tostring(r.tier1))
    end
    eq(table.concat(steps, ", "), "+10 feet, +11 hands, +12 legs, +13 shoulder, +14 chest, +15 head",
      class .. ": the Champion's steps and the tier 1 piece each unlocks")
  end
end)

---------------------------------------------------------------------------
-- Earning them

test("achievements: at login a profile from before them earns, without a word, what its bests and codex reach, keeping the outfits and tier 1 pieces it had", function()
  local codex = { affixes = {} }
  mark(codex.affixes, entries(T.ns).affixes, DONE)
  local saved = { profile = profileOf({ WARRIOR = 12, PALADIN = 7, MAGE = 4 }), codex = codex,
    settings = { class = "WARRIOR" } }
  local c, ns, printed = session(saved)
  local A, O = ns.Achievements, ns.Outfit
  eq(achievementLines(printed), "", "login names no achievement")
  eq(T.fp(ns.db.achievements), T.fp({ WARRIOR_ADEPT = 1, WARRIOR_CHAMPION = 3, PALADIN_ADEPT = 1,
    PLATE_VETERAN = 1, CODEX_AFFIXES = 1, START_RUNS = 1, START_WIN = 1, START_CLASSES = 1 }),
    "the steps the Warrior's +12, the Paladin's +7 and the affixes reach, and the Start goals three won classes do")
  local unlocked = {}
  for _, o in ipairs(ns.Content.outfits) do
    if O.unlocked(o) then unlocked[#unlocked + 1] = o.key end
  end
  eq(table.concat(unlocked, " "), "WARRIOR PALADIN PLATE", "the outfits +5 and +7 unlocked before")
  local slots = {}
  for _, slot in ipairs(ns.Skin.TIER1_SLOTS) do
    if A.tier1("WARRIOR", {})[slot] then slots[#slots + 1] = slot end
  end
  eq(table.concat(slots, " "), "feet hands legs", "the Warrior's tier 1 pieces +10 to +12 unlocked before")
  eq(next(A.tier1("PALADIN", {})), nil, "the Paladin's +7: no tier 1 piece")
  c.fire("PLAYER_LOGOUT")
  eq(T.fp(c.env.KeystoneKeepDB.achievements), T.fp(ns.db.achievements), "saved")

  T.winAt(c, ns, "WARRIOR", 13, 12)
  eq(achievementLines(c.takePrinted()), PREFIX .. "Achievement step: Warrior Champion, 4 of 6.",
    "the first win names its own step alone")
end, nil, 1)

test("achievements: a run names each step it earns in the chat once, when it earns it; a win short of one, or with another class, names none", function()
  -- A codex one card short of a hundred picked: the casters' cards, none
  -- the Warrior's run can pick, so its kit's cards and its first pick,
  -- reported with the pick, make the hundredth.
  local e, cards = entries(T.ns), {}
  local casters = {}
  for _, class in ipairs({ "MAGE", "PRIEST", "WARLOCK" }) do
    for _, id in ipairs(e.cards[class]) do casters[#casters + 1] = id end
  end
  for i = 1, 99 do cards[casters[i]] = DONE end
  local c, ns = session({ codex = { cards = cards }, settings = { class = "WARRIOR" } })
  T.winAt(c, ns, "WARRIOR", 5, 4, true)
  eq(achievementLines(c.takePrinted()), PREFIX .. "Achievement earned: Student of the Keep. | "
    .. PREFIX .. "Achievement earned: Warrior Adept.", "+5: the hundredth entry at the first pick, the Adept at the win")
  for _ = 1, 20 do c.frame(0.05) end
  eq(achievementLines(c.takePrinted()), "", "each named once")
  T.winAt(c, ns, "WARRIOR", 5, 5)
  eq(achievementLines(c.takePrinted()), "", "+5 again: none")
  T.winAt(c, ns, "ROGUE", 4, 3)
  eq(achievementLines(c.takePrinted()), PREFIX .. "Achievement earned: Back for More. | "
    .. PREFIX .. "Achievement earned: The Keep Stands. | " .. PREFIX .. "Achievement earned: Page Turner.",
    "the Rogue at +4, the third run: no Rogue goal, the Start goals reached")
  T.winAt(c, ns, "ROGUE", 5, 4)
  eq(achievementLines(c.takePrinted()), PREFIX .. "Achievement earned: Rogue Adept.", "the Rogue's own Adept")
  T.winAt(c, ns, "WARRIOR", 10, 9)
  eq(achievementLines(c.takePrinted()), PREFIX .. "Achievement step: Warrior Champion, 1 of 6. | "
    .. PREFIX .. "Achievement earned: Unbowed.", "+10: the Champion's first step, and every affix beaten")
end, nil, 1)

test("achievements: saved steps load as whole counts, anything else dropped, a later version's kept, and never fall below what was earned", function()
  local profile = profileOf({ MAGE = 4 })
  local c, ns, printed = session({ profile = profile, achievements = {
    WARRIOR_ADEPT = 1, WARRIOR_CHAMPION = 2, PRIEST_ADEPT = "1", MAGE_ADEPT = 1.5, ROGUE_ADEPT = 0,
    HUNTER_ADEPT = -1, DRUID_ADEPT = 4294967296, [7] = 1, LATER_VERSION_ROW = 3 } })
  local A = ns.Achievements
  eq(T.fp(ns.db.achievements), T.fp({ WARRIOR_ADEPT = 1, WARRIOR_CHAMPION = 2, LATER_VERSION_ROW = 3,
    START_RUNS = 1, START_WIN = 1 }), "the whole counts kept, the rest dropped, four levels won earning two Start goals")
  eq(achievementLines(printed), "", "nothing named")
  check(ns.Outfit.unlocked(ns.Outfit.find("WARRIOR")), "the Warrior's outfit kept with its best at 0")
  local t = A.tier1("WARRIOR", {})
  eq(("%s %s %s"):format(tostring(t.feet), tostring(t.hands), tostring(t.legs)), "true true nil",
    "the Champion's two steps keep their pieces")
  T.winAt(c, ns, "WARRIOR", 4, 3)
  eq(ns.db.achievements.WARRIOR_CHAMPION, 2, "a lower win takes nothing back")
  c.fire("PLAYER_LOGOUT")
  eq(T.fp(c.env.KeystoneKeepDB.achievements), T.fp({ WARRIOR_ADEPT = 1, WARRIOR_CHAMPION = 2, LATER_VERSION_ROW = 3,
    START_RUNS = 1, START_WIN = 1 }), "saved as read")

  local _, ns2 = session({ achievements = "not a table" })
  eq(T.fp(ns2.db.achievements), T.fp({}), "a saved value that is no table: none")
end, nil, 1)

test("achievements: the codex ones count entries picked, killed or beaten, never one only seen; one class's cards are the class closest to all of them", function()
  local e = entries(T.ns)
  local cards, enemies, affixes = {}, {}, {}
  mark(cards, e.cards.WARRIOR, DONE)
  mark(cards, e.cards.MAGE, DONE, 2)
  mark(cards, e.neutral, SEEN)
  mark(enemies, e.enemies, DONE)
  mark(enemies, e.bosses, DONE, 1)
  mark(affixes, e.affixes, DONE)
  local done = #e.cards.WARRIOR + #e.cards.MAGE - 2 + #e.enemies + #e.bosses - 1 + #e.affixes
  check(done >= 100 and done < 220, ("%d entries done, between the first two counts"):format(done))
  local c, ns, printed = session({ codex = { cards = cards, enemies = enemies, affixes = affixes } })
  local A = ns.Achievements
  eq(T.fp(ns.db.achievements), T.fp({ CODEX_100 = 1, CODEX_CLASS = 1, CODEX_ENEMIES = 1, CODEX_AFFIXES = 1 }),
    "a hundred entries, the Warrior's cards, every enemy and every affix; not the bosses, one left")
  eq(achievementLines(printed), "", "nothing named at login")
  local function progress(id) return ("%d of %d"):format(A.progress(rowById(ns, id))) end
  eq(progress("CODEX_100"), ("%d of 100"):format(done), "the count of a hundred")
  eq(progress("CODEX_NEUTRAL"), ("0 of %d"):format(#e.neutral), "neutral cards seen only: none")
  eq(progress("CODEX_BOSSES"), ("%d of %d"):format(#e.bosses - 1, #e.bosses), "the bosses, one left")

  local cards2 = {}
  mark(cards2, e.cards.WARRIOR, DONE, 5)
  mark(cards2, e.cards.MAGE, DONE, 2)
  local _, ns2 = session({ codex = { cards = cards2 } })
  eq(("%d of %d"):format(ns2.Achievements.progress(rowById(ns2, "CODEX_CLASS"))),
    ("%d of %d"):format(#e.cards.MAGE - 2, #e.cards.MAGE), "two Mage cards left before five Warrior ones: the Mage's")
  eq(ns2.db.achievements.CODEX_CLASS, nil, "not earned")
end, nil, 1)

---------------------------------------------------------------------------
-- The panel

-- The window open on the Achievements panel for a profile whose Warrior
-- won +11 and Paladin nothing, the Warrior chosen.
local function opened(classic)
  local c, ns = session({ profile = profileOf({ WARRIOR = 11 }), settings = { class = "WARRIOR" } }, classic)
  -- The menu's figure asks for its own pieces as the window opens: the
  -- requests counted are the panel's.
  for id in pairs(c.itemRequests) do c.itemRequests[id] = nil end
  c.click(ns.Menu.tile("achievements"))
  eq(ns.Panels.current(), "achievements", "the Achievements panel")
  return c, ns, ns.Panels.frames.achievements
end

-- Each shown row: its name, state, goal and reward line.
local function rowTexts(p)
  local out = {}
  for _, r in ipairs(p.rows) do
    if r.icon:IsShown() then
      local parts = { r.name:GetText(), r.state:GetText(), r.goal:GetText() }
      if r.reward:IsShown() then parts[#parts + 1] = r.reward:GetText() end
      out[#out + 1] = table.concat(parts, " | ")
    end
  end
  return out
end

local function tipOf(c, b)
  c.hover(b)
  return c.tooltip.title .. " | " .. table.concat(c.tooltip.lines, " | ")
end

local function cellLooks(p)
  local out = {}
  for _, b in ipairs(p.cells) do
    if b:IsShown() then out[#out + 1] = b.text:GetText() .. " " .. rgb(b.border.color) end
  end
  return table.concat(out, ", ")
end

local function tabOf(ns, p, name)
  for _, t in ipairs(p.tabs) do
    if t.text:GetText() == name then return t end
  end
end

test("achievements panel: its tile counts the earned; the Classes tab shows the chosen class's three with their state, goal, reward and the Champion's steps", function()
  local c, ns, p = opened()
  c.click(tabOf(ns, p, "Classes"))
  local tile = ns.Menu.tile("achievements")
  eq(tile.name:GetText(), "Achievements", "the tile's name")
  eq(tile.status:GetText(), "4 / 49", "the tile: the Warrior's Adept, the Plate Veteran and two Start goals earned")
  c.hover(tile)
  eq(table.concat(c.tooltip.lines, " | "),
    "Goals reached once for good: your first runs, keystone wins with each class and armor type, the codex and Endless."
    .. " | Some unlock your hero's outfits, its tier 1 pieces and starter shoulders. | Earned: 4 of 49", "its tooltip")

  eq(p.summary:GetText(), "Earned 4 of 49", "the summary")
  eq(p.class:GetText(), "Warrior", "the class chosen")
  eq(table.concat(rowTexts(p), " / "),
    "Warrior Adept | Earned | Win keystone +5 with the Warrior | Unlocks the outfit Field Marshal's Battlegear / "
    .. "Warrior Champion | +11 / +15 | Win keystones +10 to +15 with the Warrior "
    .. "| Unlocks a tier 1 piece at each step / "
    .. "Warrior Survivor | w0 / w30 | Reach Endless wave 30 with the Warrior | Unlocks the outfit Battlegear of Heroism",
    "the Warrior's three")
  eq(cellLooks(p), ("+10 %s, +11 %s, +12 %s, +13 %s, +14 %s, +15 %s"):format(GOLD, GOLD, NONE, NONE, NONE, NONE),
    "the Champion's steps, the first two earned in gold")
  local adept, champion = p.rows[1].icon, p.rows[2].icon
  eq(("%s %s"):format(tostring(adept.icon.desaturated), rgb(adept.border.color)), "false " .. GOLD,
    "the Adept's icon: in colour, a gold border")
  eq(("%s %s"):format(tostring(champion.icon.desaturated), rgb(champion.border.color)), "false " .. PART,
    "the Champion's: in colour, a grey border, partly earned")

  eq(tipOf(c, adept), "Warrior Adept | Win keystone +5 with the Warrior "
    .. "| Unlocks the outfit Field Marshal's Battlegear | Earned", "the Adept's tooltip")
  eq(tipOf(c, champion), "Warrior Champion | Win keystones +10 to +15 with the Warrior "
    .. "| Unlocks a tier 1 piece at each step | Step 2 of 6 earned", "the Champion's")
  local feet, legs = p.cells[1], p.cells[3]
  eq(tipOf(c, feet), "Tier 1 piece | Win keystone +10 with the Warrior | Earned",
    "the first step before the client has its piece")
  eq(c.itemRequests[280900], 1, "its piece, the Greaves of Glory, asked for")
  c.itemNames[280900] = "Greaves of Glory"
  c.frame(0.5)
  eq(tipOf(c, feet), "Greaves of Glory | Win keystone +10 with the Warrior | Earned", "by the piece's name once in")
  eq(tipOf(c, legs):match(" | .*$"), " | Win keystone +12 with the Warrior | Not earned yet", "the third step")

  c.click(p.nextClass)
  eq(p.class:GetText(), "Paladin", "> : the next class")
  eq(table.concat(rowTexts(p), " / "),
    "Paladin Adept | +0 / +5 | Win keystone +5 with the Paladin | Unlocks the outfit Field Marshal's Aegis / "
    .. "Paladin Champion | +0 / +15 | Win keystones +10 to +15 with the Paladin "
    .. "| Unlocks a tier 1 piece at each step / "
    .. "Paladin Survivor | w0 / w30 | Reach Endless wave 30 with the Paladin | Unlocks the outfit Soulforge Armor",
    "the Paladin's, nothing won")
  local paladin = p.rows[1].icon
  eq(("%s %s"):format(tostring(paladin.icon.desaturated), rgb(paladin.border.color)), "true " .. NONE,
    "an icon not earned: grey")
  c.click(p.prevClass)
  c.click(p.prevClass)
  eq(p.class:GetText(), "Druid", "< from the first class: the last")
end, nil, 1)

test("achievements panel: the Armor and Codex tabs list theirs with their counts; on Classic Era no reward is named", function()
  local c, ns, p = opened()
  c.click(tabOf(ns, p, "Armor"))
  check(not p.class:IsShown() and not p.nextClass:IsShown(), "no class on the Armor tab")
  eq(table.concat(rowTexts(p), " / "),
    "Cloth Veteran | +0 / +7 | Win keystone +7 with a Priest, Mage or Warlock | Unlocks the outfit Necropile Raiment / "
    .. "Leather Veteran | +0 / +7 | Win keystone +7 with a Rogue or Druid | Unlocks the outfit Cadaverous Garb / "
    .. "Mail Veteran | +0 / +7 | Win keystone +7 with a Hunter or Shaman | Unlocks the outfit Bloodmail Regalia / "
    .. "Plate Veteran | Earned | Win keystone +7 with a Warrior or Paladin | Unlocks the outfit Deathbone Guardian",
    "the four armour types")
  eq(cellLooks(p), "", "no step cells")

  c.click(tabOf(ns, p, "Codex"))
  local rows = rowTexts(p)
  eq(#rows, 8, "eight codex rows")
  local _, _, total = ns.Codex.totals()
  eq(rows[1], "Student of the Keep | 0 / 100 | Pick, kill or beat 100 codex entries", "a count")
  eq(rows[3], ("Keeper of the Codex | 0 / %d | Pick, kill or beat every codex entry"):format(total), "the whole codex")
  eq(rows[8], ("Unbowed | 0 / %d | Win a run under every affix"):format(#ns.Content.roster.rules.affixes),
    "the affixes")

  local e, ens, ep = opened(true)
  e.click(tabOf(ens, ep, "Classes"))
  eq(table.concat(rowTexts(ep), " / "),
    "Warrior Adept | Earned | Win keystone +5 with the Warrior / "
    .. "Warrior Champion | +11 / +15 | Win keystones +10 to +15 with the Warrior / "
    .. "Warrior Survivor | w0 / w30 | Reach Endless wave 30 with the Warrior", "Classic Era: no reward line")
  eq(tipOf(e, ep.cells[1]), "Warrior Champion | Win keystone +10 with the Warrior | Earned",
    "a step: the achievement, no piece")
  eq(next(e.itemRequests), nil, "no item asked for")
  e.hover(ens.Menu.tile("achievements"))
  eq(table.concat(e.tooltip.lines, " | "), ens.L.ACHIEVEMENTS_TIP .. " | Earned: 4 of 49",
    "the tile's tooltip names no reward")
end, nil, 1)

-- The boxes the panel shows: each button on it with its border, each line
-- of text on it.
local function boxes(c, p)
  local out = {}
  for _, f in ipairs(c.frames) do
    if f.kind == "Button" and f.parent == p and f:IsShown() then
      local name = type(f.text) == "string" and f.text or f.kkTab or (f.kkRow and f.kkRow.id .. " " .. tostring(f.kkStep))
      out[#out + 1] = { "button " .. tostring(name), f.border or f }
    end
  end
  for _, r in ipairs(c.regions) do
    if r.kind == "FontString" and r.parent == p and r:IsShown() and (r:GetText() or "") ~= "" then
      out[#out + 1] = { "text " .. r:GetText(), r }
    end
  end
  return out
end

local function layoutProblems(c, p, what)
  local pl, pr, pb, pt = T.sides(c, p)
  local list, sides = boxes(c, p), {}
  for i, e in ipairs(list) do
    sides[i] = { T.sides(c, e[2]) }
    check(T.within(c, e[2], pl, pr, pb, pt), what .. ": " .. e[1] .. " inside the panel")
  end
  for i = 1, #list do
    for j = i + 1, #list do
      check(not T.overlap(sides[i], sides[j]), what .. ": " .. list[i][1] .. " clear of " .. list[j][1])
    end
  end
  for _, r in ipairs(p.rows) do
    if r.icon:IsShown() then
      for _, f in ipairs({ r.name, r.goal, r.reward }) do
        if f:IsShown() then T.oneLineInside(c, f, pl, pr, what .. ": " .. f:GetText()) end
      end
      check(T.textUnits(r.state:GetText(), r.state.lineHeight) <= r.state.w,
        what .. ": the state " .. r.state:GetText() .. " fits its width")
    end
  end
end

test("achievements panel: every tab and every class's rows fit the panel, nothing overlapping, on Forever and Classic Era", function()
  for _, classic in ipairs({ false, true }) do
    local c, ns, p = opened(classic)
    local where = classic and "Classic Era, " or "Forever, "
    eq(T.overlayProblem(c, ns), nil, where .. "the overlay holds the panel alone")
    layoutProblems(c, p, where .. "Start")
    c.click(tabOf(ns, p, "Classes"))
    for _ = 1, #ns.Content.classes do
      layoutProblems(c, p, where .. p.class:GetText())
      c.click(p.nextClass)
    end
    for _, t in ipairs(p.tabs) do
      c.click(t)
      layoutProblems(c, p, where .. t.text:GetText())
    end
    c.click(p.back)
    eq(ns.Panels.current(), "setup", where .. "Back: the setup panel")
  end
end, nil, 1)

---------------------------------------------------------------------------
-- The Start tab's goals

local function kitCard(class)
  for _, card in ipairs(T.ns.Content.sets[class].cards) do
    if card.kit == 1 and not card.ward then return card.id end
  end
end

-- A save of a new player: runs and wins by class as the codex counts them,
-- and whichever of the other Start counts are given. kills includes bosses.
local function beginner(o)
  local enemy, boss
  for _, e in ipairs(T.ns.Content.roster.enemies) do
    if (e.flags or 0) ~= 0 then boss = boss or e.kind else enemy = enemy or e.kind end
  end
  -- The entries go round the classes, so that none has every card.
  local cards, n, pools = {}, 0, entries(T.ns).cards
  for i = 1, 60 do
    for _, class in ipairs(T.ns.Content.classes) do
      local id = pools[class][i]
      if id and n < (o.entries or 0) then
        n = n + 1
        cards[id] = DONE
      end
    end
  end
  local runs, wins = {}, {}
  for class, k in pairs(o.runs or {}) do runs[kitCard(class)] = k end
  for class, k in pairs(o.wins or {}) do wins[kitCard(class)] = k end
  return { settings = { class = "WARRIOR" }, profile = { classes = {}, keep = { ranks = o.keep or {}, bonus = o.points or 0 } },
    codex = { cards = cards, counts = { cardRuns = runs, cardWins = wins,
      killed = { [enemy] = (o.kills or 0) - (o.bosses or 0), [boss] = o.bosses or 0 } } } }
end

-- Each Start row's "name state", from the panel as it opens.
local function startStates(c, ns)
  if ns.Panels.current() ~= "achievements" then c.click(ns.Menu.tile("achievements")) end
  local out = {}
  for _, r in ipairs(ns.Panels.frames.achievements.rows) do
    if r.icon:IsShown() then out[#out + 1] = r.name:GetText() .. " " .. r.state:GetText() end
  end
  return table.concat(out, ", ")
end

-- Ends the run on screen, "won" or "lost", at its next tick.
local function endNow(c, ns, status)
  local world, step = ns.Driver.getWorld(), ns.Sim.step
  ns.Sim.step = function(w)
    step(w)
    w.status = status
  end
  for _ = 1, 10 do
    if world.status ~= "running" then break end
    c.frame(0.05)
  end
  ns.Sim.step = step
  eq(world.status, status, "the run " .. status)
  return world
end

local EMPTY_START = "Back for More 0 / 3, The Keep Stands 0 / 1, Boss Hunter 0 / 12, Page Turner 0 / 75, "
  .. "Crowd Control 0 / 5000, Home Improvement 0 / 10, Altoholic 0 / 3, First Steps 0 / 7"

test("start goals: none is earned before the third finished run, even with its count reached; that run, lost, names them in the chat and on one line of its end screen", function()
  local c, ns, printed = session(beginner({ runs = { WARRIOR = 1, MAGE = 1 }, wins = { MAGE = 1 }, kills = 7200,
    bosses = 40, entries = 80, keep = { [1] = 5, [2] = 5 }, points = 10 }))
  eq(achievementLines(printed), "", "two finished runs: nothing at login")
  eq(T.fp(ns.db.achievements), T.fp({}), "nothing earned")
  eq(startStates(c, ns), "Back for More 2 / 3, The Keep Stands After run 3, Boss Hunter After run 3, "
    .. "Page Turner After run 3, Crowd Control After run 3, Home Improvement After run 3, Altoholic 2 / 3, "
    .. "First Steps 0 / 7", "a count reached waits for the third run")
  ns.Main.newRun()
  c.frame(0.05)
  eq(achievementLines(c.takePrinted()), "", "the third run under way: still nothing")
  local world = endNow(c, ns, "lost")
  local chat = {}
  for i, name in ipairs({ "Back for More", "The Keep Stands", "Boss Hunter", "Page Turner", "Crowd Control",
    "Home Improvement" }) do
    chat[i] = PREFIX .. "Achievement earned: " .. name .. "."
  end
  eq(achievementLines(c.takePrinted()), table.concat(chat, " | "), "each named in the chat")
  local hint = ns.Main.endHint(world)
  check(hint:find("Achievements earned: Back for More, The Keep Stands, Boss Hunter, Page Turner, Crowd Control, "
    .. "Home Improvement", 1, true), "one line for them: " .. hint)
  check(not hint:find("Achievement earned:", 1, true), "no line of its own for any: " .. hint)
end)

test("start goals: an abandoned run does not count; a Rush does, lost as well as won", function()
  local c, ns = session(beginner({ runs = { WARRIOR = 2 } }))
  ns.Main.newRun()
  c.frame(0.05)
  ns.Main.abandon()
  eq(startStates(c, ns):match("^[^,]*"), "Back for More 2 / 3", "the run abandoned: not a third")
  c.click(ns.Panels.frames.achievements.back)
  local function rush(status)
    ns.Main.startRush("WARRIOR", ns.Content.rush.ultimates(ns.Main.rushSpec("WARRIOR"))[1])
    c.frame(0.05)
    check(ns.Main.isRush(), "a Rush on screen")
    c.takePrinted()
    endNow(c, ns, status)
    return achievementLines(c.takePrinted())
  end
  eq(rush("lost"), PREFIX .. "Achievement earned: Back for More.", "the Rush lost: the third run")
  eq(rush("won"), PREFIX .. "Achievement earned: The Keep Stands.", "the Rush won: a win")
end)

test("start goals: a save from before the run counts has a run for each level won; a login earns what it meets without a word, and a reset takes it for good", function()
  -- Version 0.1.2's saved data: levels claimed, a codex with no counts.
  local c, ns, printed = session({ profile = profileOf({ WARRIOR = 3 }), codex = { cards = {}, enemies = {}, affixes = {} } })
  eq(achievementLines(printed), "", "login names none")
  eq(T.fp(ns.db.achievements), T.fp({ START_RUNS = 1, START_WIN = 1 }), "three levels won: three runs and a win")
  check(ns.Main.resetProgress(), "reset")
  eq(T.fp(ns.db.achievements), T.fp({}), "all taken")
  c.fire("PLAYER_LOGOUT")
  local c2, ns2 = session(T.deepCopy(c.env.KeystoneKeepDB))
  eq(T.fp(ns2.db.achievements), T.fp({}), "none back at the next login")
  eq(startStates(c2, ns2), EMPTY_START, "every count at 0")

  local c3, ns3 = session({ settings = { class = "WARRIOR" }, profile = profileOf({ WARRIOR = 2 }), codex = { cards = {}, enemies = {}, affixes = {} } })
  eq(T.fp(ns3.db.achievements), T.fp({}), "two levels won: two runs")
  ns3.Main.newRun()
  c3.frame(0.05)
  c3.takePrinted()
  endNow(c3, ns3, "lost")
  eq(achievementLines(c3.takePrinted()), PREFIX .. "Achievement earned: Back for More. | "
    .. PREFIX .. "Achievement earned: The Keep Stands.", "a run lost after the update is the third")
end)

test("start goals: the Keep's tenth point names Home Improvement as it is bought, and as the last goal First Steps and its shoulders", function()
  local c, ns = session(beginner({ runs = { WARRIOR = 3, MAGE = 1, ROGUE = 1 }, wins = { WARRIOR = 1 }, kills = 5000,
    bosses = 12, entries = 75, keep = { [1] = 5, [2] = 4 }, points = 10 }))
  eq(ns.db.achievements.START_KEEP, nil, "nine points spent")
  c.click(ns.Menu.tile("talents"))
  c.takePrinted()
  c.click(ns.Panels.frames.talents.keepIcons[3])
  eq(table.concat(c.takePrinted(), " | "), PREFIX .. "Achievement earned: Home Improvement. | "
    .. PREFIX .. "Achievement earned: First Steps. | " .. PREFIX .. "Your hero earned: starter shoulders",
    "named at the purchase")
end)

test("start goals: the panel opens on the Start tab until all eight are earned, then on Classes; all seven name First Steps and its shoulders", function()
  local save = beginner({ runs = { WARRIOR = 3, MAGE = 1, ROGUE = 1 }, wins = { WARRIOR = 1 }, kills = 5000,
    bosses = 12, entries = 75, keep = { [1] = 5, [2] = 4 }, points = 10 })
  local c, ns = session(save)
  eq(startStates(c, ns), "Back for More Earned, The Keep Stands Earned, Boss Hunter Earned, Page Turner Earned, "
    .. "Crowd Control Earned, Home Improvement 9 / 10, Altoholic Earned, First Steps 6 / 7", "one goal left: Start")
  local p = ns.Panels.frames.achievements
  c.click(p.back)
  c.click(ns.Menu.tile("talents"))
  c.takePrinted()
  c.click(ns.Panels.frames.talents.keepIcons[3])
  eq(achievementLines(c.takePrinted()), PREFIX .. "Achievement earned: Home Improvement. | "
    .. PREFIX .. "Achievement earned: First Steps.", "the seventh earns the eighth with it")
  eq(ns.Achievements.rewardLine(rowById(ns, "START_ALL"), 1), "Your hero earned: starter shoulders", "its reward")
  c.click(ns.Panels.frames.talents.back)
  c.click(ns.Menu.tile("achievements"))
  eq(p.rows[1].name:GetText(), "Warrior Adept", "every Start goal earned: Classes")

  local _, classic = session(T.deepCopy(save), true)
  local all = rowById(classic, "START_ALL")
  eq(classic.Achievements.goal(all), "earn all seven", "Classic Era: no shoulders named")
  eq(classic.Achievements.rewardLine(all, 1), nil, "and none given")
end)

---------------------------------------------------------------------------
-- Endless (design.md section 5): a class's Survivor, Endless wave 30 with
-- it, unlocks its dungeon set 2; two more count any class.

-- The Priest's real Endless run, snapshot at the draft after Endless wave
-- 29: the first of its runs at +1 with the whole loadout, family1's picks
-- and the seeds 1000 + 7919 i that, carried on into Endless, reaches wave
-- 30 (i = 1 on this content). The draft's pick starts wave 30.
local function priestAt29()
  local Sim = T.Sim
  local spec = Sim.compile(Sim.contentFor("PRIEST"))
  local nodes, keep = 0, {}
  for i = 1, spec.nodeN do nodes = nodes + spec.nodes[i].bit end
  for i = 1, spec.keepN do keep[i] = spec.keep[i].ranks end
  local loadout = T.Balance.loadoutAt(Sim, "PRIEST", { nodes = nodes, keep = keep, top = 1 }, 1)
  for i = 1, 20 do
    local snap
    local r = T.Balance.play(Sim, "PRIEST", "family1", 1, 1000 + 7919 * i, loadout, {
      place = true, spend = true, endless = true,
      after = function(w)
        if not snap and w.endless and w.wave == 29 and w.draft.open == 1 then snap = Sim.snapshot(w) end
      end,
    })
    if snap and r.wave >= 30 then return snap end
  end
  error("no Priest run of the fixture reached Endless wave 30")
end

test("achievements: an Endless run names its class's Survivor in the chat once, as wave 30 starts, and on its end screen with the dungeon set 2 it unlocks; the Endless tab counts its waves", function()
  local c, ns = session({ run = priestAt29(), settings = { class = "PRIEST" } })
  c.click(c.button(ns.L.RESUME))
  local world = ns.Driver.getWorld()
  eq(("%s %d %d"):format(tostring(world.endless), world.wave, world.draft.open), "true 29 1",
    "resumed in Endless at the draft after wave 29")
  eq(achievementLines(c.takePrinted()), "", "nothing named before wave 30")
  check(not ns.Outfit.unlocked(ns.Outfit.find("PRIEST_SET2")), "the Priest's dungeon set 2 locked")
  c.click(ns.Panels.frames.draft.offers[1])
  for _ = 1, 400 do
    if world.wave >= 30 then break end
    c.frame(0.05)
  end
  eq(world.wave, 30, "wave 30 started")
  eq(achievementLines(c.takePrinted()), PREFIX .. "Achievement earned: Priest Survivor.", "named as it starts")
  check(ns.Outfit.unlocked(ns.Outfit.find("PRIEST_SET2")), "the Priest's dungeon set 2 unlocked")
  local frames = 0
  while world.status == "running" do
    if world.draft.open == 1 then c.click(ns.Panels.frames.draft.offers[1]) end
    c.frame(0.15)
    frames = frames + 1
    check(frames < 20000, "the run ends")
  end
  eq(world.status, "lost", "the Endless run fell")
  eq(achievementLines(c.takePrinted()), "", "named once")
  local hint = ns.Main.endHint(world)
  check(hint:find("\nAchievement earned: Priest Survivor\nOutfit unlocked: Vestments of the Virtuous", 1, true),
    "the end screen names it and its outfit: " .. hint)
  eq(T.fp(ns.db.endlessWaves), T.fp({ PRIEST = { [1] = world.wave } }), "the wave it fell on kept for the Priest at +1")
  c.fire("PLAYER_LOGOUT")
  eq(T.fp(c.env.KeystoneKeepDB.endlessWaves), T.fp(ns.db.endlessWaves), "saved")

  c.click(c.button(ns.L.MAIN_MENU))
  c.click(ns.Menu.tile("achievements"))
  local p = ns.Panels.frames.achievements
  c.click(tabOf(ns, p, "Endless"))
  eq(table.concat(rowTexts(p), " / "),
    ("Until the Enrage | w%d / w50 | Hold out in Endless to the enrage at wave 50 / "):format(world.wave)
    .. "Endless Master | w0 / w30 | Reach Endless wave 30 at keystone +10 or higher",
    "the enrage one counts the Priest's wave; the +10 one no run at +1")
end, nil, 3)

test("achievements: at login the saved Endless waves earn, without a word, each Survivor, the enrage one and the +10 one they reach; a wave reached below +10 does not count for that one", function()
  local _, ns, printed = session({ endlessWaves = { WARRIOR = { [1] = 31, [10] = 29 }, MAGE = { [12] = 30 },
    ROGUE = { [2] = 50 } } })
  eq(achievementLines(printed), "", "login names none")
  eq(T.fp(ns.db.achievements), T.fp({ WARRIOR_SURVIVOR = 1, MAGE_SURVIVOR = 1, ROGUE_SURVIVOR = 1,
    ENDLESS_ENRAGE = 1, ENDLESS_HIGH = 1 }), "the Survivors of wave 30 and past, the Rogue's enrage, the Mage's +12")
  local unlocked = {}
  for _, o in ipairs(ns.Content.outfits) do
    if ns.Outfit.unlocked(o) then unlocked[#unlocked + 1] = o.key end
  end
  eq(table.concat(unlocked, " "), "WARRIOR_SET2 ROGUE_SET2 MAGE_SET2", "their classes' dungeon set 2 unlocked")

  local _, ns2 = session({ endlessWaves = { WARRIOR = { [1] = 31, [10] = 29 } } })
  eq(T.fp(ns2.db.achievements), T.fp({ WARRIOR_SURVIVOR = 1 }),
    "the Warrior's wave 31 at +1 earns no +10 one: its run at +10 fell on wave 29")

  local _, ns3 = session({ endlessWaves = { WARRIOR = { [1] = 31, [2] = 1.5, x = 3 }, MAGE = "w30",
    [5] = { [1] = 40 }, PRIEST = { [3] = 0 } } })
  eq(T.fp(ns3.db.endlessWaves), T.fp({ WARRIOR = { [1] = 31 } }),
    "whole waves by class name and keystone kept, anything else dropped")
end, nil, 1)
