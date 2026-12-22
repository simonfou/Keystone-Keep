-- The achievements of design.md section 6 (Content/Achievements.lua,
-- UI/Achievements.lua): goals a profile reaches once for good, from its
-- keystone wins and its codex, and the only path the hero's outfits and
-- tier 1 pieces unlock by. They took over the keystone rules that granted
-- those unlocks before them, keeping their keystones, so a profile from
-- before them loses nothing. Built on the real content and saved data in
-- the shape the addon writes it.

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

test("achievements: thirty, an Adept and a Champion of each class, a Veteran of each armour type and eight of the codex, each named with its goal in words", function()
  local _, ns = session()
  local A = ns.Achievements
  local keys = T.localeKeys()
  local ids, tabs = {}, {}
  for _, row in ipairs(ns.Content.achievements) do
    check(type(row.id) == "string" and not ids[row.id], tostring(row.id) .. ": an id of its own")
    ids[row.id] = row
    tabs[row.tab] = (tabs[row.tab] or 0) + 1
    check(keys[row.name], row.id .. ": its name is set")
    check(row.kind == "best" or keys[row.desc], row.id .. ": its goal is set")
    check(type(row.icon) == "number", row.id .. ": an icon")
  end
  eq(#ns.Content.achievements, 30, "thirty achievements")
  eq(("%d %d %d"):format(tabs.class or 0, tabs.armour or 0, tabs.codex or 0), "18 4 8",
    "on the Classes, Armour and Codex tabs")
  for _, class in ipairs(ns.Content.classes) do
    check(ids[class .. "_ADEPT"] and ids[class .. "_CHAMPION"], class .. ": an Adept and a Champion")
  end

  local function said(id, k) return A.name(ids[id]) .. ": " .. A.goal(ids[id], k) end
  eq(said("WARRIOR_ADEPT"), "Warrior Adept: win keystone +5 with the Warrior", "an Adept")
  eq(said("DRUID_CHAMPION"), "Druid Champion: win keystones +10 to +15 with the Druid", "a Champion")
  eq(said("DRUID_CHAMPION", 3), "Druid Champion: win keystone +12 with the Druid", "a Champion's third step")
  eq(said("CLOTH_VETERAN"), "Cloth Veteran: win keystone +7 with a Priest, Mage or Warlock", "a Veteran")
  eq(said("LEATHER_VETERAN"), "Leather Veteran: win keystone +7 with a Rogue or Druid", "another")
  eq(said("CODEX_220"), "Scholar of the Keep: pick, kill or beat 220 codex entries", "a codex count")
  eq(said("CODEX_ALL"), "Keeper of the Codex: pick, kill or beat every codex entry", "the whole codex")
  eq(said("CODEX_AFFIXES"), "Unbowed: win a run under every affix", "the affixes")
end)

test("achievements: each outfit unlocks at one achievement step, a class's at +5, an armour type's at +7, and each class's tier 1 pieces at its Champion's steps, feet at +10 to head at +15", function()
  local _, ns = session()
  local A = ns.Achievements
  local at = {}
  for _, row in ipairs(ns.Content.achievements) do
    for k, r in ipairs(row.rewards or {}) do
      if r.outfit then
        check(not at[r.outfit], r.outfit .. ": unlocked at one step")
        at[r.outfit] = A.name(row) .. " +" .. row.steps[k]
      end
    end
  end
  local list = {}
  for _, o in ipairs(ns.Content.outfits) do list[#list + 1] = o.key .. ": " .. tostring(at[o.key]) end
  eq(table.concat(list, ", "), "WARRIOR: Warrior Adept +5, PALADIN: Paladin Adept +5, HUNTER: Hunter Adept +5, "
    .. "ROGUE: Rogue Adept +5, PRIEST: Priest Adept +5, SHAMAN: Shaman Adept +5, MAGE: Mage Adept +5, "
    .. "WARLOCK: Warlock Adept +5, DRUID: Druid Adept +5, CLOTH: Cloth Veteran +7, LEATHER: Leather Veteran +7, "
    .. "MAIL: Mail Veteran +7, PLATE: Plate Veteran +7", "each outfit and the step that unlocks it")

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
    PLATE_VETERAN = 1, CODEX_AFFIXES = 1 }), "the steps the Warrior's +12, the Paladin's +7 and the affixes reach")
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
  eq(achievementLines(c.takePrinted()), "", "the Rogue at +4: none")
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
  eq(T.fp(ns.db.achievements), T.fp({ WARRIOR_ADEPT = 1, WARRIOR_CHAMPION = 2, LATER_VERSION_ROW = 3 }),
    "the whole counts kept, the rest dropped")
  eq(achievementLines(printed), "", "nothing named")
  check(ns.Outfit.unlocked(ns.Outfit.find("WARRIOR")), "the Warrior's outfit kept with its best at 0")
  local t = A.tier1("WARRIOR", {})
  eq(("%s %s %s"):format(tostring(t.feet), tostring(t.hands), tostring(t.legs)), "true true nil",
    "the Champion's two steps keep their pieces")
  T.winAt(c, ns, "WARRIOR", 4, 3)
  eq(ns.db.achievements.WARRIOR_CHAMPION, 2, "a lower win takes nothing back")
  c.fire("PLAYER_LOGOUT")
  eq(T.fp(c.env.KeystoneKeepDB.achievements), T.fp({ WARRIOR_ADEPT = 1, WARRIOR_CHAMPION = 2, LATER_VERSION_ROW = 3 }),
    "saved as read")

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

test("achievements panel: its tile counts the earned; the Classes tab shows the chosen class's two with their state, goal, reward and the Champion's steps", function()
  local c, ns, p = opened()
  local tile = ns.Menu.tile("achievements")
  eq(tile.name:GetText(), "Achievements", "the tile's name")
  eq(tile.status:GetText(), "2 / 30", "the tile: the Warrior's Adept and the Plate Veteran earned")
  c.hover(tile)
  eq(table.concat(c.tooltip.lines, " | "), ns.L.ACHIEVEMENTS_TIP
    .. " | Some unlock your hero's outfits and its tier 1 pieces. | Earned: 2 of 30", "its tooltip")

  eq(p.summary:GetText(), "Earned 2 of 30", "the summary")
  eq(p.class:GetText(), "Warrior", "the class chosen")
  eq(table.concat(rowTexts(p), " / "),
    "Warrior Adept | Earned | Win keystone +5 with the Warrior | Unlocks the outfit Field Marshal's Battlegear / "
    .. "Warrior Champion | +11 / +15 | Win keystones +10 to +15 with the Warrior "
    .. "| Unlocks a tier 1 piece at each step", "the Warrior's two")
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
    .. "| Unlocks a tier 1 piece at each step", "the Paladin's, nothing won")
  local paladin = p.rows[1].icon
  eq(("%s %s"):format(tostring(paladin.icon.desaturated), rgb(paladin.border.color)), "true " .. NONE,
    "an icon not earned: grey")
  c.click(p.prevClass)
  c.click(p.prevClass)
  eq(p.class:GetText(), "Druid", "< from the first class: the last")
end, nil, 1)

test("achievements panel: the Armour and Codex tabs list theirs with their counts; on Classic Era no reward is named", function()
  local c, ns, p = opened()
  c.click(tabOf(ns, p, "Armour"))
  check(not p.class:IsShown() and not p.nextClass:IsShown(), "no class on the Armour tab")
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
  eq(table.concat(rowTexts(ep), " / "),
    "Warrior Adept | Earned | Win keystone +5 with the Warrior / "
    .. "Warrior Champion | +11 / +15 | Win keystones +10 to +15 with the Warrior", "Classic Era: no reward line")
  eq(tipOf(e, ep.cells[1]), "Warrior Champion | Win keystone +10 with the Warrior | Earned",
    "a step: the achievement, no piece")
  eq(next(e.itemRequests), nil, "no item asked for")
  e.hover(ens.Menu.tile("achievements"))
  eq(table.concat(e.tooltip.lines, " | "), ens.L.ACHIEVEMENTS_TIP .. " | Earned: 2 of 30",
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
