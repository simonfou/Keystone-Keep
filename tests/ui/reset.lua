-- The progress reset: a player can reset their progress and achievements.
-- A Reset progress button at the
-- bottom of the Options panel (Forever), a question in the window, then
-- everything the account earned erased and the settings kept. Built on
-- runs played through the window.

local T = ...
local test, eq, check, fp, deepCopy = T.test, T.eq, T.check, T.fp, T.deepCopy

local PREFIX = "|cff66bbffKeystone Keep|r: "
local SEEN, DONE = 1, 2

local function played(best)
  local claimed = {}
  for level = 1, best do claimed[level] = 15 end
  return { unlocked = best + 1, best = best, claimed = claimed, nodes = 0, ult = 0, bonus = 0 }
end

-- A profile whose classes won up to the given keystones.
local function profileOf(bests)
  local classes = {}
  for class, best in pairs(bests) do classes[class] = played(best) end
  return { classes = classes, keep = { ranks = {}, bonus = 0 } }
end

-- Every affix of the roster marked done: the codex's affix achievement.
local function affixCodex(ns)
  local codex = { affixes = {} }
  for _, a in ipairs(ns.Content.roster.rules.affixes) do codex.affixes[a.id] = DONE end
  return codex
end

-- A Forever client logged in on saved, in a guild, the window open on the
-- home. Returns it, the addon and what login printed.
local function session(saved)
  local c = T.client({ settings = true, saved = saved })
  c.env.GetBuildInfo = function() return "1.60.1", "71542", "Dec 17 2026", 16001 end
  c.env.issecretvalue = function() return false end
  c.inGuild, c.inGroup = true, true
  c.seedRandom(3)
  local ns = c.start()
  local printed = c.takePrinted()
  c.slash("/kk")
  c.takePrinted()
  return c, ns, printed
end

-- What a player has saved before a reset: three classes' wins, a codex
-- with every affix beaten, settings of every kind and the notes the reset
-- keeps.
local function fullSave(ns)
  return {
    profile = profileOf({ WARRIOR = 5, PALADIN = 7, MAGE = 4 }),
    codex = affixCodex(ns or T.ns),
    endlessWaves = { WARRIOR = { [7] = 31 } },
    settings = { class = "MAGE", bragMuted = false, bragChannel = "SAY", versionNotice = false,
      outfits = { WARRIOR = "PLATE" }, levels = { MAGE = 3 }, minimapAngle = 120 },
    window = { point = "CENTER", relPoint = "CENTER", x = 40, y = -30, w = 600, h = 420 },
    versionSeen = { version = "0.2.0", at = 1700000000 },
    profileBroken = { classes = "damaged" },
    recordsBroken = { best = "damaged" },
  }
end

local function open(c, ns)
  c.click(T.gear(c))
  return ns.Panels.frames.options
end

-- The question: Reset progress… clicked on the shown options panel.
local function ask(c, ns)
  local p = open(c, ns)
  c.click(c.button(ns.L.RESET_BUTTON))
  return p
end

-- A reset answered after the wait.
local function reset(c, ns)
  ask(c, ns)
  c.advance(3.1)
  c.click(c.button(ns.L.RESET_CONFIRM))
end

-- Whether a visible text reads text.
local function shows(c, text)
  for _, r in ipairs(c.regions) do
    if r.kind == "FontString" and r.text == text and r:IsVisible() then return true end
  end
  return false
end

local function chat(c)
  return table.concat(c.takePrinted(), " | ")
end

-- Plays a real win at level through the window, as the brag's tests do.
local function win(c, ns, class, level)
  return T.winAt(c, ns, class, level, level - 1)
end

---------------------------------------------------------------------------

test("reset: a full profile empties part by part, the settings, the window and the notes stay", function()
  local c, ns = session(fullSave())
  local P, db = ns.Sim.Progress, ns.db
  win(c, ns, "WARRIOR", 6)
  c.takePrinted()
  check(next(db.records.best) ~= nil and #db.records.recent > 0, "the win is in the records")
  check(next(db.achievements) ~= nil, "achievements were earned")
  eq(db.achievements.WARRIOR_SURVIVOR, 1, "the Warrior's Endless wave 31 earned its Survivor")
  -- A run in progress, paused, its snapshot and points saved.
  c.click(T.gear(c))
  ns.Main.setClass("MAGE")
  ns.Main.newRun()
  c.frame(0.05)
  check(ns.Main.runInProgress(), "a run is in progress")
  db.fault = { message = "x", tick = 1, version = "v" }
  db.run = ns.Sim.snapshot(ns.Driver.getWorld())
  db.runPoints = { paid = 3, unlocked = 0 }
  local kept = { settings = fp({ class = db.settings.class, bragMuted = db.settings.bragMuted,
    bragChannel = db.settings.bragChannel, versionNotice = db.settings.versionNotice,
    outfits = db.settings.outfits, minimapAngle = db.settings.minimapAngle }),
    window = fp(db.window), versionSeen = fp(db.versionSeen), schema = db.schema }

  reset(c, ns)

  eq(chat(c), PREFIX .. "progress reset.", "one line, in the player's own chat")
  for class, state in pairs(db.profile.classes) do
    eq(fp(state), fp(played(0)), class .. ": no win, level, claim or talent left")
  end
  eq(fp(db.profile.keep), fp({ ranks = {}, bonus = 0 }), "no Keep rank or point")
  eq(fp(db.records), fp(ns.Sim.Records.load(nil)), "no best wins, no Endless bests, no recent runs")
  eq(fp(db.achievements), fp({}), "no achievement, the Endless ones included")
  eq(fp(db.endlessWaves), fp({}), "no Endless wave reached")
  eq(fp(db.codex), fp(ns.Codex.load(nil)), "no codex entry")
  eq(db.profileBroken, nil, "the damaged profile copy goes")
  eq(db.recordsBroken, nil, "the damaged records copy goes")
  eq(next(db.settings.levels or {}), nil, "the chosen levels go")
  eq(db.run, nil, "no saved run")
  eq(db.runPoints, nil, "no saved run points")
  eq(db.fault, nil, "no saved fault")
  check(ns.Driver.getWorld() == nil and not ns.Main.runInProgress(), "the run in progress is dropped")
  eq(fp({ class = db.settings.class, bragMuted = db.settings.bragMuted, bragChannel = db.settings.bragChannel,
    versionNotice = db.settings.versionNotice, outfits = db.settings.outfits,
    minimapAngle = db.settings.minimapAngle }), kept.settings, "the settings stay")
  eq(fp(db.window), kept.window, "the window's place stays")
  eq(fp(db.versionSeen), kept.versionSeen, "the newest version heard stays")
  eq(db.schema, kept.schema, "the schema stays")
  eq(ns.Panels.current(), "setup", "back on the home")
  check(not ns.Window.options, "the options panel is closed")
  eq(ns.Main.level("WARRIOR"), 1, "a class starts again at +1")
  eq(ns.Main.best("WARRIOR"), 0, "and has no best")
  c.fire("PLAYER_LOGOUT")
  eq(fp(c.env.KeystoneKeepDB.profile), fp(db.profile), "saved at logout")
end)

test("reset: the replay under way and the run in progress stop", function()
  local c, ns = session(fullSave())
  win(c, ns, "WARRIOR", 6)
  c.click(c.button(ns.L.MAIN_MENU))
  c.click(ns.Menu.tile("records"))
  for _ = 1, 200 do
    if ns.Leaderboard.checking() then break end
    c.frame(0.05)
  end
  eq(ns.Leaderboard.checking(), "WARRIOR", "the best win's replay runs")
  reset(c, ns)
  c.click(ns.Menu.tile("records"))
  for _ = 1, 20 do c.frame(0.05) end
  eq(ns.Leaderboard.checking(), nil, "no replay after the reset, the records shown")
  for _, row in ipairs(ns.Leaderboard.rows()) do
    eq(row.keystone, 0, row.class .. ": no win on the leaderboard")
    check(row.state ~= ns.Leaderboard.CHECKING, row.class .. ": not checking")
  end
  eq(fp(ns.db.records), fp(ns.Sim.Records.load(nil)), "nothing wrote the erased records again")
end)

test("reset: the window asks first, Reset everything works after three seconds, Cancel and Back change nothing", function()
  local c, ns = session(fullSave())
  local db, L = ns.db, ns.L
  local before = fp({ profile = db.profile, codex = db.codex, achievements = db.achievements,
    records = db.records, settings = db.settings })
  local p = ask(c, ns)
  local confirm = c.button(L.RESET_CONFIRM)
  check(#c.buttons(L.CANCEL) == 1, "Cancel beside it")
  check(not confirm.enabled, "Reset everything is shut at first")
  check(shows(c, L.RESET_TITLE) and not shows(c, L.SETTING_MUTE) and not shows(c, L.SETTING_SPELL_SOUND)
    and #c.buttons(L.RESET_BUTTON) == 0,
    "the question replaces the settings")
  -- A click that lands before the button's state is redrawn.
  confirm.scripts.OnClick(confirm, "LeftButton", false)
  c.advance(2.5)
  check(not confirm.enabled, "still shut at 2.5 s")
  confirm.scripts.OnClick(confirm, "LeftButton", false)
  eq(fp({ profile = db.profile, codex = db.codex, achievements = db.achievements, records = db.records,
    settings = db.settings }), before, "nothing erased before three seconds")
  eq(chat(c), "", "and nothing said")
  c.advance(0.6)
  check(confirm.enabled, "open after three seconds")
  c.click(c.button(L.CANCEL))
  eq(#c.buttons(L.RESET_CONFIRM), 0, "Cancel closes the question")
  check(#c.buttons(L.RESET_BUTTON) == 1, "the options show again")
  eq(fp({ profile = db.profile, codex = db.codex, achievements = db.achievements, records = db.records,
    settings = db.settings }), before, "Cancel changes nothing")
  -- Asked again, the wait starts over; leaving the panel drops the question.
  c.click(c.button(L.RESET_BUTTON))
  check(not c.button(L.RESET_CONFIRM).enabled, "the wait starts again")
  c.click(c.button(L.BACK))
  p = open(c, ns)
  check(#c.buttons(L.RESET_BUTTON) == 1 and #c.buttons(L.RESET_CONFIRM) == 0, "reopened, the button, not the question")
  eq(chat(c), "", "no chat line from any of it")
  eq(fp({ profile = db.profile, codex = db.codex, achievements = db.achievements, records = db.records,
    settings = db.settings }), before, "nothing erased")
end)

test("reset: the question lists the counts, the best keystone, and the run only when one is in progress", function()
  local c, ns = session(fullSave())
  local L = ns.L
  ask(c, ns)
  check(shows(c, "- " .. string.format(L.RESET_ITEM_CLASSES_FMT, 3)), "three classes played")
  check(shows(c, "- " .. string.format(L.RESET_ITEM_BEST_FMT, 7)), "best +7")
  local earned, total = ns.Achievements.totals()
  eq(total, #ns.Content.achievements, "every achievement is counted")
  check(shows(c, "- " .. string.format(L.RESET_ITEM_ACHIEVEMENTS_FMT, earned, total)), "the achievements")
  check(not shows(c, "- " .. L.RESET_ITEM_RUN), "no run in progress: no line about one")
  c.click(c.button(L.CANCEL))
  c.click(c.button(L.BACK))
  ns.Main.setClass("MAGE")
  ns.Main.newRun()
  c.frame(0.05)
  local p = ask(c, ns)
  check(shows(c, "- " .. L.RESET_ITEM_RUN), "a run in progress: its line")
  -- Every line the question can hold at once, cut short rather than
  -- wrapped by the client, must fit its box.
  local left, right = T.sides(c, p)
  for i, f in ipairs(p.askItems) do
    check(f:GetText() ~= "", "line " .. i .. " is filled with a run in progress and a best")
    T.oneLineInside(c, f, left, right, "question line " .. i)
  end
end)

test("reset: no slash command wipes, and /kk reset still only puts the window back", function()
  local c, ns = session(fullSave())
  local db = ns.db
  local before = fp({ profile = db.profile, codex = db.codex, achievements = db.achievements, settings = db.settings })
  check(db.window ~= nil, "a window place is saved")
  c.slash("/kk reset")
  c.slash("/kk reset progress")
  c.slash("/kk reset everything")
  eq(db.window, nil, "the window's saved place is cleared: /kk reset kept its meaning")
  eq(fp({ profile = db.profile, codex = db.codex, achievements = db.achievements, settings = db.settings }),
    before, "the saved progress is whole")
end)

test("reset: the brag stays silent up to the old best and posts one level above it", function()
  local saved = fullSave()
  saved.profile = profileOf({ WARRIOR = 5 })
  local c, ns = session(saved)
  eq(ns.Brag.channel(), "SAY", "the saved channel")
  c.indoors = true -- Say posts by itself in an instance
  check(not ns.Brag.muted(), "the brag is on")
  local adept
  for _, row in ipairs(ns.Content.achievements) do
    if row.id == "WARRIOR_ADEPT" then adept = row end
  end
  reset(c, ns)
  eq(fp(ns.db.resetBest), fp({ WARRIOR = 5 }), "the best before the reset is kept per class")
  for level = 1, 5 do
    win(c, ns, "WARRIOR", level)
    eq(#c.sent, 0, "+" .. level .. " after a reset from +5: nothing posted")
    eq(ns.Main.best("WARRIOR"), level, "+" .. level .. " is the profile's best again")
    eq(ns.Achievements.earned(adept), level >= 5 and 1 or 0, "+" .. level .. ": the Adept reads the new profile alone")
  end
  eq(chat(c):find("Your new best", 1, true), nil, "no 'your new best' line either")
  win(c, ns, "WARRIOR", 6)
  eq(#c.sent, 1, "+6 posts")
  eq(c.sent[1].text, "[Keystone Keep] New personal best: keystone +6 cleared with the Warrior. Beat that.", "its words")
  eq(c.sent[1].chatType, "SAY", "on the chosen channel")
  -- The floor is the brag's alone: the leaderboard and the achievements read the real profile.
  eq(ns.Leaderboard.rows()[1].keystone, 6, "the leaderboard reads the profile's best")
end)

test("reset: a second reset keeps the highest best of both, per class", function()
  local saved = fullSave()
  saved.profile = profileOf({ WARRIOR = 5, MAGE = 2 })
  local c, ns = session(saved)
  reset(c, ns)
  win(c, ns, "MAGE", 1)
  win(c, ns, "MAGE", 2)
  win(c, ns, "MAGE", 3)
  reset(c, ns)
  eq(fp(ns.db.resetBest), fp({ WARRIOR = 5, MAGE = 3 }), "Warrior's +5 stays, the Mage's +3 beats +2")
  c.fire("PLAYER_LOGOUT")
  eq(fp(c.env.KeystoneKeepDB.resetBest), fp({ WARRIOR = 5, MAGE = 3 }), "saved")
end)

-- A best lost on load would post wins below it to the guild.
test("reset: the best before a reset still holds the brag after a /reload, a second reset and another /reload", function()
  local saved = fullSave()
  saved.profile = profileOf({ WARRIOR = 5 })
  local c, ns = session(saved)
  local function reload()
    c.fire("PLAYER_LOGOUT")
    c, ns = session(deepCopy(c.env.KeystoneKeepDB))
  end
  reset(c, ns)
  reload()
  reset(c, ns)
  reload()
  eq(ns.Main.best("WARRIOR"), 0, "the profile itself has no best")
  win(c, ns, "WARRIOR", 5)
  eq(#c.sent, 0, "+5 again: nothing posted")
  win(c, ns, "WARRIOR", 6)
  eq(#c.sent, 1, "+6 posts")
end)

test("reset: the codex goes with the rest and takes its achievements, none named", function()
  local c, ns = session(fullSave())
  local A = ns.Achievements
  local codexRow
  for _, row in ipairs(ns.Content.achievements) do
    if row.id == "CODEX_AFFIXES" then codexRow = row end
  end
  check(codexRow ~= nil and A.earned(codexRow) == 1, "the affix achievement was earned at login")
  local before = A.totals()
  check(before >= 4, "several achievements before: " .. before)
  reset(c, ns)
  local after, total = A.totals()
  eq(after, 0, "none earned of " .. total)
  eq(A.earned(codexRow), 0, "the affix achievement went with the codex")
  eq(chat(c), PREFIX .. "progress reset.", "no achievement named, nothing but the reset line")
  c.advance(1)
  eq(chat(c), "", "and none named later")
end)

test("reset: saved data that did not load is left alone and the button is shut", function()
  local c, ns = session(42)
  check(ns.state.savedUnread, "the saved data did not load")
  open(c, ns)
  check(not c.button(ns.L.RESET_BUTTON).enabled, "the button is shut")
  eq(ns.Main.resetProgress(), false, "a call is refused")
  eq(chat(c):find("progress reset", 1, true), nil, "nothing said")
end)
