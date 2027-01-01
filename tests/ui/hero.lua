-- The tower's hero (UI/Skin.lua, Compat/Model.lua) on a mock client that
-- reports itself as Forever, with hero skins of the tests' own: the
-- player's character never shows undressed or half dressed (checked
-- after every render, c.heroProblem), whatever loads late, fails or
-- changes under it; the square stands in while it loads, and the skin's
-- display once it failed.

local T = ...
local Sim, ns = T.Sim, T.ns
local Buff = Sim.Buff
local test, eq, check = T.test, T.eq, T.check

local function near(a, b, what)
  check(math.abs(a - b) < 1e-6, ("%s: %.6f, expected %.6f"):format(what, a, b))
end

local CAT, BEAR_BUFF = 768, 9454
local CLAW, WRATH = 9041, 9001
local STEP = 0.05

-- A set of eight pieces whose ids start after base.
local function set(base)
  return { wrist = base + 1, waist = base + 2, feet = base + 3, hands = base + 4, legs = base + 5,
    shoulder = base + 6, chest = base + 7, head = base + 8 }
end
local START = { wrist = 101, waist = 102, feet = 103, hands = 104, legs = 105, chest = 106 }
-- A tier 1 set of six pieces, Forever's: no wrist or waist.
local function tier1(base)
  return { feet = base + 1, hands = base + 2, legs = base + 3, shoulder = base + 4, chest = base + 5, head = base + 6 }
end

local SKINS = {
  SHAMAN = { display = 4588, hero = { start = START, set = set(200), plain = { main = 301 }, prestige = { main = 302 },
    attack = 18, cast = 53 } },
  WARRIOR = { display = 14541, hero = { start = START, set = set(400), plain = { main = 501 },
    prestige = { main = 502 }, cast = 18 } },
  MAGE = { display = 525, hero = { start = START, set = set(600), plain = { main = 701 }, prestige = { main = 702 },
    cast = 53 } },
  ROGUE = { display = 5908, hero = { start = START, set = set(800), tier1 = tier1(850), plain = { main = 901, off = 902 },
    prestige = { main = 903, off = 904 }, cast = 17 } },
  HUNTER = { display = 165, hero = { start = START, set = set(1000), plain = { main = 1101 },
    prestige = { main = 1102 }, cast = 46 } },
  DRUID = { attack = 16, cast = 53, states = ns.Content.skins.DRUID.states, hero = { start = START, set = set(1200),
    plain = { main = 1301 }, prestige = { main = 1302 }, attack = 18, cast = 53 } },
  PALADIN = { display = 14584 },
}
local OWN = setmetatable({ skins = SKINS }, { __index = ns.Content })

-- The board and the skin on a Forever mock client made with opts,
-- reading content (the tests' own skins by default); best is every
-- class's best keystone, as Main gives it and the saved profile holds it,
-- with what it reaches of the achievements earned, as the wins that
-- raised it would have (none: no Main and no saved data). extra's fields
-- go on the namespace, a db among them earning what its profile reaches.
-- before(c) runs before any file loads.
local function heroed(opts, best, before, content, extra)
  local c = T.client(opts)
  c.env.GetBuildInfo = function() return "1.60.1", "71542", "Dec 17 2026", 16001 end
  c.env.issecretvalue = function(v) return v == c.SECRET end
  if before then before(c) end
  local bns = { Content = content or OWN, Sim = Sim }
  if best then
    bns.Main = { best = function() return best end }
    local classes = {}
    for _, class in ipairs(ns.Content.classes) do classes[class] = { best = best } end
    bns.db = { profile = { classes = classes }, achievements = {} }
  end
  for k, v in pairs(extra or {}) do bns[k] = v end
  for _, rel in ipairs({ "Compat/Client.lua", "Compat/Api.lua", "Compat/Model.lua", "Locales/enUS.lua",
    "UI/Board.lua", "UI/Impacts.lua", "UI/Hero.lua", "UI/Skin.lua", "UI/Outfit.lua", "UI/Menu.lua", "UI/Achievements.lua" }) do
    c.load(rel, bns)
  end
  if bns.db then bns.Achievements.update() end
  local board = bns.Board.create(c.UIParent)
  board:SetSize(500, 500)
  board:SetPoint("CENTER", c.UIParent, "CENTER", 0, 0)
  bns.Board.setTime(1)
  c.fitOutfits(bns.Skin, bns.Content.skins, bns.Content.outfits)
  return bns, c
end

-- A run of class a few ticks in.
local function run(class, seed)
  local w = Sim.newRun({ seed = seed or 3, keystone = 1, class = class })
  for _ = 1, 3 do Sim.step(w) end
  return w
end

-- What class's hero wears at best on the mock's actor, with the tier 1
-- pieces its achievements unlocked.
local function outfit(bns, c, class, best)
  local tier1 = bns.Achievements.tier1(class, {})
  return c.outfitWorn(bns.Skin, bns.Content.skins[class].hero, best or 0, nil, tier1)
end

-- Renders w n times, STEP apart, and fails at the first render after
-- which a unit's model shows without wearing expected whole.
local function play(bns, c, w, n, expected, what)
  for i = 1, n or 1 do
    c.time = c.time + STEP
    bns.Board.render(w, 1)
    local problem = c.heroProblem(expected)
    if problem then T.fail((what or "the hero") .. ", render " .. i .. ": " .. problem, 2) end
  end
end

-- The hero's holder, scene and actor, or nil before the first is made.
local function hero(bns, c)
  for _, f in ipairs(c.frames) do
    if f.kind == "ModelScene" and f.parent.parent == bns.Board.frame then return f.parent, f, f.actors[1] end
  end
  return nil
end

-- The display's scene and actor, or nil.
local function displayScene(bns, c)
  for _, f in ipairs(c.frames) do
    if f.kind == "ModelScene" and f.parent == bns.Board.frame then return f, f.actors[1] end
  end
  return nil
end

-- Whether the hero shows: its scene visible at an alpha above 0.
local function heroShows(bns, c)
  local _, scene = hero(bns, c)
  return scene ~= nil and scene:IsVisible() and scene:GetEffectiveAlpha() > 0
end

-- The display shown, or nil.
local function displayShown(bns, c)
  local scene, actor = displayScene(bns, c)
  if scene and scene:IsVisible() and scene:GetEffectiveAlpha() > 0 then return actor.display end
  return nil
end

-- How many times the model calls in log were name.
local function calls(log, name)
  local n = 0
  for _, e in ipairs(log or {}) do
    if e[1] == name then n = n + 1 end
  end
  return n
end

-- The hero actor's calls of name, 0 before it is made.
local function heroCalls(bns, c, name)
  local _, scene = hero(bns, c)
  return scene and calls(scene.log, name) or 0
end

-- Every SetModelByUnit any scene took.
local function unitLoads(c)
  local n = 0
  for _, f in ipairs(c.frames) do
    if f.kind == "ModelScene" then n = n + calls(f.log, "SetModelByUnit") end
  end
  return n
end

-- Whether the tower's square shows on bns's board for world w.
local function squareShown(c, w)
  for _, r in ipairs(c.regions) do
    if r.kind == "Texture" and r.kkId == w.ent.id[w.towerSlot] then return r:IsVisible() end
  end
  return false
end

-- The hero's state and failed step, as one string.
local function status(bns)
  local state, step = bns.Skin.heroStatus()
  return state .. " " .. step
end

-- Plays until the hero shows, at most n renders.
local function untilShown(bns, c, w, expected, n)
  for _ = 1, n or 200 do
    play(bns, c, w, 1, expected)
    if heroShows(bns, c) then return true end
  end
  return false
end

test("hero: a piece whose data never comes keeps the display, never loads the unit and asks once a world", function()
  -- The first piece dressed, a piece amid the armour, then the weapon,
  -- the last piece dressed.
  for _, never in ipairs({ START.wrist, START.chest, SKINS.SHAMAN.hero.plain.main }) do
    local what = "item " .. never
    local bns, c = heroed()
    c.itemNever[never] = true
    local w = run("SHAMAN")
    local worn = outfit(bns, c, "SHAMAN")
    play(bns, c, w, 600, worn, what)
    check(not heroShows(bns, c), what .. ": the hero never shows")
    eq(unitLoads(c), 0, what .. ": no unit model loaded")
    for _, id in pairs(worn) do eq(c.itemRequests[id], 1, what .. ": item " .. id .. " asked for once") end
    eq(displayShown(bns, c), 4588, what .. ": the Earth totem stands in")
    check(bns.Skin.shown() and not bns.Skin.loading(), what .. ": a model shows, and nothing loads any more")
    local holder, scene = hero(bns, c)
    check(not holder:IsShown() and not scene:IsShown(), what .. ": the hero's holder and scene hidden")

    local w2 = run("SHAMAN", 5)
    play(bns, c, w2, 10, worn, what)
    eq(c.itemRequests[never], 2, what .. ": the next world asks again")
    eq(c.itemRequests[START.wrist], 2, what .. ": for every piece")
    eq(unitLoads(c), 0, what .. ": still no unit model")
  end
end, nil, 1.2)

test("hero: a refused try-on, or data still pending past the settle, keeps the display; pending once then taken shows", function()
  -- A refusal gives up in the render that dresses, the reader there or
  -- not.
  for _, opts in ipairs({ false, { noReadback = true } }) do
    for _, answer in ipairs({ 1, 2, 7 }) do
      local what = "answer " .. answer .. (opts and ", no reader" or "")
      local bns, c = heroed(opts or nil)
      c.tryOnAnswer[START.legs] = answer
      local w = run("SHAMAN")
      local worn = outfit(bns, c, "SHAMAN")
      for _ = 1, 200 do
        play(bns, c, w, 1, worn, what)
        if heroCalls(bns, c, "TryOn") > 0 then break end
      end
      check(heroCalls(bns, c, "TryOn") > 0, what .. ": dressed")
      eq(status(bns), "failed " .. bns.Hero.FAILED_TRY_ON, what .. ": given up at the dress")
      eq(unitLoads(c), 1, what .. ": one unit model, no second")
      play(bns, c, w, 200, worn, what)
      check(not heroShows(bns, c), what .. ": never shown")
      eq(displayShown(bns, c), 4588, what .. ": the display")
      eq(status(bns), "failed " .. bns.Hero.FAILED_TRY_ON, what .. ": still failed after the next tries")
    end
  end

  local bns, c = heroed()
  c.tryOnAnswer[START.legs] = 3
  local w = run("SHAMAN")
  local pending = outfit(bns, c, "SHAMAN")
  for _ = 1, 200 do
    play(bns, c, w, 1, pending, "pending")
    if status(bns) == "failed " .. bns.Hero.FAILED_SETTLE then break end
  end
  check(not heroShows(bns, c), "pending: never shown")
  local tries = heroCalls(bns, c, "Undress")
  check(tries >= 5 and tries <= 8, "pending: dressed again every 0.5 s until 3 s, " .. tries .. " times")
  play(bns, c, w, 5, pending, "pending")
  eq(displayShown(bns, c), 4588, "pending: the display")

  bns, c = heroed()
  c.tryOnAnswer[START.legs] = { 3, 0 }
  w = run("SHAMAN")
  local worn = outfit(bns, c, "SHAMAN")
  check(untilShown(bns, c, w, worn), "pending once, then taken: shown")
  eq(heroCalls(bns, c, "Undress"), 2, "dressed twice")
end, nil, 0.6)

test("hero: an answer of nothing or a secret is no refusal, and shows only when every slot reads back", function()
  for _, answer in ipairs({ "nothing", "secret" }) do
    local bns, c = heroed()
    c.tryOnDefault = answer
    c.unitAnswer = answer
    local w = run("SHAMAN")
    check(untilShown(bns, c, w, outfit(bns, c, "SHAMAN")), answer .. ": shown")

    bns, c = heroed({ noReadback = true })
    c.tryOnDefault = answer
    w = run("SHAMAN")
    play(bns, c, w, 200, outfit(bns, c, "SHAMAN"), answer .. ", no reader")
    check(not heroShows(bns, c), answer .. ", no reader: never shown")
    eq(displayShown(bns, c), 4588, answer .. ", no reader: the display")
    eq(status(bns), "failed " .. bns.Hero.FAILED_SETTLE, answer .. ", no reader: given up")
  end
end, nil, 0.4)

test("hero: try-ons that draw nothing never show a bare body, with the reader or without", function()
  -- Every try-on draws nothing, answering nothing or Success; or one
  -- piece answers nothing and draws nothing.
  local cases = {
    { "silent, reader", nil, function(c) c.tryOnDefault = "silent" end },
    { "silent, no reader", { noReadback = true }, function(c) c.tryOnDefault = "silent" end },
    { "Success, reader", nil, function(c) c.tryOnDefault = "silentok" end },
    { "the chest silent, no reader", { noReadback = true }, function(c) c.tryOnAnswer[START.chest] = "silent" end },
  }
  for _, case in ipairs(cases) do
    local what = case[1]
    local bns, c = heroed(case[2])
    case[3](c)
    local w = run("SHAMAN")
    play(bns, c, w, 200, outfit(bns, c, "SHAMAN"), what)
    check(not heroShows(bns, c), what .. ": never shown")
    eq(heroCalls(bns, c, "Undress") > 0, true, what .. ": dressed")
    eq(displayShown(bns, c), 4588, what .. ": the display")
    eq(status(bns), "failed " .. bns.Hero.FAILED_SETTLE, what .. ": given up")
  end
  -- The real content, every class at its starting look.
  for _, class in ipairs(ns.Content.classes) do
    local bns, c = heroed(nil, 0, nil, ns.Content)
    c.tryOnDefault = "silent"
    local w = run(class)
    play(bns, c, w, 200, outfit(bns, c, class, 0), class .. " silent")
    check(not heroShows(bns, c), class .. " silent: never shown")
  end
end, nil, 1.5)

test("hero: an outfit loading late after the class or the world changed never shows; the new one shows only whole", function()
  -- The Warrior's items come late; a Mage world starts before they do,
  -- with a reset or without.
  for _, reset in ipairs({ true, false }) do
    local what = reset and "after a reset" or "a new world"
    local bns, c = heroed()
    local warrior = outfit(bns, c, "WARRIOR")
    for _, id in pairs(warrior) do c.itemDelay[id] = 1 end
    local w = run("WARRIOR")
    play(bns, c, w, 5, warrior, what)
    if reset then bns.Board.reset() end
    local mage = outfit(bns, c, "MAGE")
    local m = run("MAGE")
    play(bns, c, m, 60, mage, what)
    check(heroShows(bns, c), what .. ": the Mage shows")
    eq(unitLoads(c), 1, what .. ": one unit model, the Mage's")
  end

  -- The Warrior's items come late; the next world's class has no hero.
  do
    local bns, c = heroed()
    local warrior = outfit(bns, c, "WARRIOR")
    for _, id in pairs(warrior) do c.itemDelay[id] = 1 end
    local w = run("WARRIOR")
    play(bns, c, w, 5, warrior, "a class with no hero")
    local p = run("PALADIN")
    play(bns, c, p, 60, warrior, "a class with no hero")
    check(not heroShows(bns, c), "a class with no hero: the Warrior's outfit never shows")
    eq(unitLoads(c), 0, "a class with no hero: no unit model")
    eq(displayShown(bns, c), 14584, "a class with no hero: its display")
    check(not bns.Skin.loading(), "a class with no hero: nothing loading")
  end

  -- The world changes while the Warrior's outfit settles.
  local bns, c = heroed()
  local warrior, mage = outfit(bns, c, "WARRIOR"), outfit(bns, c, "MAGE")
  local w = run("WARRIOR")
  for _ = 1, 40 do
    play(bns, c, w, 1, warrior)
    if heroCalls(bns, c, "TryOn") > 0 then break end
  end
  check(heroCalls(bns, c, "TryOn") > 0 and not heroShows(bns, c), "dressed, settling")
  local m = run("MAGE")
  play(bns, c, m, 1, mage)
  check(not heroShows(bns, c), "the Warrior's outfit does not show")
  check(untilShown(bns, c, m, mage), "the Mage shows")

  -- An abandon while the unit's model loads.
  bns, c = heroed()
  c.unitLoadFrames = 6
  warrior = outfit(bns, c, "WARRIOR")
  w = run("WARRIOR")
  for _ = 1, 40 do
    play(bns, c, w, 1, warrior)
    if unitLoads(c) > 0 then break end
  end
  eq(unitLoads(c), 1, "the unit's model loads")
  bns.Board.reset()
  local holder, scene = hero(bns, c)
  check(holder.alpha == 0 and not holder:IsShown() and not scene:IsShown(), "nothing of the hero after the abandon")
  check(not bns.Skin.shown() and not bns.Skin.loading(), "no model, nothing loading")
  local w2 = run("WARRIOR", 9)
  check(untilShown(bns, c, w2, warrior), "the next world dresses afresh and shows")
  eq(unitLoads(c), 2, "with its own unit model")
end, nil, 0.8)

test("hero: a unit model that fails, raises or never loads keeps the display", function()
  local cases = {
    { "fails", function(c) c.unitFails = true end },
    { "raises", function(c) c.unitRaises = true end },
    { "never loads", function(c) c.unitLoadFrames = math.huge end },
  }
  for _, case in ipairs(cases) do
    local bns, c = heroed()
    case[2](c)
    local w = run("SHAMAN")
    play(bns, c, w, 200, outfit(bns, c, "SHAMAN"), case[1])
    check(not heroShows(bns, c), case[1] .. ": never shown")
    eq(heroCalls(bns, c, "TryOn"), 0, case[1] .. ": never dressed")
    eq(displayShown(bns, c), 4588, case[1] .. ": the display")
    eq(status(bns), "failed " .. bns.Hero.FAILED_UNIT, case[1] .. ": given up")
  end
end, nil, 0.4)

test("hero: geometry never ready or a slot not read back keeps the display", function()
  local cases = {
    { "geometry never ready", function(c) c.geoStuck = true end },
    { "the chest not read back", function(c) c.readbackNil[5] = true end },
  }
  for _, case in ipairs(cases) do
    local bns, c = heroed()
    case[2](c)
    local w = run("SHAMAN")
    play(bns, c, w, 200, outfit(bns, c, "SHAMAN"), case[1])
    check(not heroShows(bns, c), case[1] .. ": never shown")
    eq(displayShown(bns, c), 4588, case[1] .. ": the display")
    eq(status(bns), "failed " .. bns.Hero.FAILED_SETTLE, case[1] .. ": given up")
  end
end)

test("hero: a body back in the player's own gear after the dress never shows, every slot of it read back", function()
  -- The player's gear reads back in every slot: the outfit's slots all
  -- answer, and only the slots the outfit leaves bare tell it apart.
  for _, best in ipairs({ 0, 9 }) do
    local what = "best " .. best
    local bns, c = heroed(nil, best)
    c.readbackPlayer = true
    c.geoFrames = 0
    local w = run("SHAMAN")
    local worn = outfit(bns, c, "SHAMAN", best)
    local n = 0
    for _ in pairs(worn) do n = n + 1 end
    local reverted = false
    for _ = 1, 200 do
      local _, _, a = hero(bns, c)
      -- After every dress, the later tries' too.
      if a and heroCalls(bns, c, "TryOn") >= n then
        a.worn = "player"
        reverted = true
      end
      play(bns, c, w, 1, worn, what)
    end
    check(reverted, what .. ": dressed, then back in the player's gear")
    check(not heroShows(bns, c), what .. ": never shown")
    eq(displayShown(bns, c), 4588, what .. ": the display")

    bns, c = heroed(nil, best)
    c.readbackPlayer = true
    check(untilShown(bns, c, run("SHAMAN"), worn), what .. ": dressed whole and left so, shown")
  end
end, nil, 0.4)

test("hero: an item in a slot the outfit leaves bare keeps the display", function()
  -- The head and shoulders while bare, and the shirt, back and tabard.
  for _, case in ipairs({ { 0, 1 }, { 0, 3 }, { 6, 1 }, { 9, 4 }, { 9, 15 }, { 9, 19 } }) do
    local best, slot = case[1], case[2]
    local what = "best " .. best .. ", slot " .. slot
    local bns, c = heroed(nil, best)
    local w = run("SHAMAN")
    local worn = outfit(bns, c, "SHAMAN", best)
    local n = 0
    for _ in pairs(worn) do n = n + 1 end
    local held = false
    for _ = 1, 200 do
      local _, _, a = hero(bns, c)
      -- After every dress, the later tries' too.
      if a and type(a.worn) == "table" and heroCalls(bns, c, "TryOn") >= n then
        a.worn[slot] = 999
        held = true
      end
      play(bns, c, w, 1, worn, what)
    end
    check(held, what .. ": dressed, then holding an item there")
    check(not heroShows(bns, c), what .. ": never shown")
    eq(displayShown(bns, c), 4588, what .. ": the display")
  end
end, nil, 0.4)

-- The easy goals' reward, asked for on 2026-12-31: all seven give each
-- class its armour type's shoulders, until the hero has earned others.
test("hero: with First Steps the armour type's starter shoulders are worn under +6; the +6 piece and a tier 1 one replace them", function()
  local function worn(class, best, earned)
    local bns, c = heroed(nil, best)
    for id, n in pairs(earned) do bns.db.achievements[id] = n end
    local skin = bns.Content.skins[class].hero
    for _, id in ipairs({ 4661, 5254, 6388, 8163 }) do c.itemSlot[id] = 3 end
    local expected = outfit(bns, c, class, best)
    local w = run(class)
    local shoulder
    for _ = 1, 200 do
      bns.Board.setTime(1)
      c.time = c.time + STEP
      bns.Board.render(w, 1)
      if heroShows(bns, c) then
        local _, _, actor = hero(bns, c)
        shoulder = actor.worn[3]
        break
      end
    end
    check(heroShows(bns, c), class .. " at +" .. best .. ": the hero shows")
    return shoulder
  end
  local all = { START_ALL = 1 }
  for class, id in pairs({ MAGE = 4661, ROGUE = 5254, SHAMAN = 6388, WARRIOR = 8163 }) do
    eq(worn(class, 0, all), id, class .. ": its armour type's")
    eq(worn(class, 5, all), id, class .. ": still at +5")
  end
  eq(worn("SHAMAN", 0, {}), nil, "without First Steps: bare")
  eq(worn("SHAMAN", 6, all), SKINS.SHAMAN.hero.set.shoulder, "from +6: the dungeon set's")
  eq(worn("ROGUE", 0, { START_ALL = 1, ROGUE_CHAMPION = 4 }), SKINS.ROGUE.hero.tier1.shoulder, "its tier 1 piece")
end)

test("hero: with First Steps a chosen outfit still dresses the shoulders, bare where it has none", function()
  local bns = heroed()
  local ids, hands, slots = {}, {}, {}
  local function shoulder(wear)
    for i = 1, bns.Skin.outfit(SKINS.ROGUE.hero, 0, ids, hands, slots, wear, nil, 5254) do
      if slots[i] == 3 then return ids[i] end
    end
  end
  eq(shoulder(nil), 5254, "no outfit: the starter shoulders")
  eq(shoulder({ shoulder = 77, chest = 78 }), 77, "an outfit's own")
  eq(shoulder({ chest = 78 }), nil, "an outfit without: bare")
end)

test("hero: shown only after every gate: items, unit, dress, geometry, read back, settle, framing", function()
  local bns, c = heroed()
  local w = run("SHAMAN")
  local worn = outfit(bns, c, "SHAMAN")
  play(bns, c, w, 1, worn)
  check(bns.Skin.loading() and not heroShows(bns, c), "loading, not shown")
  eq(status(bns), "loading 0", "the hero's state")
  local dressedAt, renders = nil, 1
  for _ = 1, 200 do
    eq(displayScene(bns, c), nil, "no creature display made while the hero loads, render " .. renders)
    check(squareShown(c, w) and not bns.Skin.shown(), "the square while the hero loads, render " .. renders)
    play(bns, c, w, 1, worn)
    renders = renders + 1
    if not dressedAt and heroCalls(bns, c, "Undress") > 0 then dressedAt = c.time end
    if heroShows(bns, c) then break end
  end
  check(heroShows(bns, c), "the hero shows")
  check(renders >= 10, "after " .. renders .. " renders of the square")
  check(dressedAt and c.time - dressedAt >= 0.5 - 1e-9, "at least 0.5 s after the dress")
  check(not bns.Skin.loading(), "done loading")
  eq(status(bns), "shown 0", "the hero's state shown")
  local holder, scene, a = hero(bns, c)
  eq(displayScene(bns, c), nil, "no creature display ever made")
  play(bns, c, w, 1, worn)
  check(not squareShown(c, w), "the square out from the next render")
  check(bns.Skin.shown() and bns.Skin.state() == nil, "a model shows, in no state")
  eq(holder.alpha, 1, "the holder at the tower's alpha")
  eq(scene.alpha, 1, "the scene's own alpha untouched")
  eq(a.unit, "player", "the player's character")
  local args = a.last.SetModelByUnit
  eq(table.concat({ tostring(args[1]), tostring(args[2]), tostring(args[3]), tostring(args[4]), tostring(args[5]),
    tostring(args[6]) }, " "), "player false true false true false", "in its own gear, weapons in hand, native form")
  eq(calls(scene.log, "Undress"), 1, "undressed once")
  -- Armour in the earning order, then the weapon, each slot once.
  local order = {}
  for _, e in ipairs(scene.log) do
    if e[1] == "TryOn" then order[#order + 1] = e[2] end
  end
  eq(table.concat(order, " "), "item:101 item:102 item:103 item:104 item:105 item:106 item:301", "the try-ons")
  local board = bns.Board.frame
  eq(holder.parent, board, "the holder under the board")
  eq(holder:GetFrameLevel(), board:GetFrameLevel() + 2, "the holder between the enemies and the canvas")
  eq(scene:GetFrameLevel(), board:GetFrameLevel() + 2, "and its scene")
  check(holder.mouse == nil and scene.mouse == nil, "never taking the mouse")
  -- The display a failed hero leaves stands on the tower the hero stood on.
  local fns, fc = heroed()
  fc.unitFails = true
  local fw = run("SHAMAN")
  play(fns, fc, fw, 70, {})
  local d, da = displayScene(fns, fc)
  eq(status(fns), "failed " .. fns.Hero.FAILED_UNIT, "a unit model that fails")
  eq(da.display, 4588, "its display stands in")
  check(da.unit == nil and a.display == nil, "the display's actor never holds the unit, nor the hero's a display")
  eq(select(4, scene:GetPoint(1)), select(4, d:GetPoint(1)), "centred on the same tower")
end)

test("hero: the board hidden drops the hero at once and dresses it again before it shows", function()
  local bns, c = heroed()
  local w = run("SHAMAN")
  local worn = outfit(bns, c, "SHAMAN")
  check(untilShown(bns, c, w, worn), "shown")
  local holder, _, a = hero(bns, c)
  local board = bns.Board.frame
  local undress, tries = heroCalls(bns, c, "Undress"), heroCalls(bns, c, "TryOn")
  board:Hide()
  eq(holder.alpha, 0, "alpha 0 at the hide")
  -- Whatever the hidden model holds when it shows again.
  a.worn = "player"
  board:Show()
  check(not heroShows(bns, c), "not shown on the show")
  check(untilShown(bns, c, w, worn), "shown again, dressed")
  eq(heroCalls(bns, c, "Undress") - undress, 1, "undressed again")
  eq(heroCalls(bns, c, "TryOn") - tries, 7, "every piece tried on again")
  eq(unitLoads(c), 1, "the same unit model")
end)

test("hero: the player's model changing drops the hero at once and loads it again; another unit's changes nothing", function()
  for _, follow in ipairs({ false, true }) do
    local what = follow and "following" or "not following"
    local bns, c = heroed()
    c.followUnit = follow
    local w = run("SHAMAN")
    local worn = outfit(bns, c, "SHAMAN")
    check(untilShown(bns, c, w, worn), what .. ": shown")
    local holder = hero(bns, c)
    local log = #select(2, hero(bns, c)).log
    bns.Hero.onUnitModel("target")
    play(bns, c, w, 5, worn, what)
    eq(#select(2, hero(bns, c)).log, log, what .. ": the target's model changes nothing")
    check(heroShows(bns, c), what .. ": still shown")
    if follow then c.followModel("player") end
    bns.Hero.onUnitModel("player")
    eq(holder.alpha, 0, what .. ": alpha 0 at once")
    play(bns, c, w, 1, worn, what)
    check(not heroShows(bns, c), what .. ": not shown")
    check(untilShown(bns, c, w, worn), what .. ": shown again")
    eq(unitLoads(c), 2, what .. ": the unit's model loaded again")
    eq(heroCalls(bns, c, "Undress"), 2, what .. ": and dressed again")
  end
end, nil, 0.3)

test("hero: a client lacking a hero method or C_Item never tries it; one without the geometry or read back skips those gates", function()
  -- An actor without TryOn: the hero is never made again, the display
  -- stands in, one warning.
  local bns, c = heroed(nil, nil, function(c0)
    local create = c0.env.CreateFrame
    c0.env.CreateFrame = function(kind, ...)
      local f = create(kind, ...)
      if kind == "ModelScene" then
        local createActor = f.CreateActor
        f.CreateActor = function(self)
          local a = createActor(self)
          a.TryOn = false
          return a
        end
      end
      return f
    end
  end)
  local w = run("SHAMAN")
  play(bns, c, w, 60, {})
  eq(unitLoads(c), 0, "no TryOn: no unit model")
  eq(displayShown(bns, c), 4588, "no TryOn: the display")
  local printed = c.takePrinted()
  eq(#printed, 1, "one warning")
  check(printed[1]:find("the tower's hero is disabled", 1, true), tostring(printed[1]))
  local made = #c.frames
  play(bns, c, run("SHAMAN", 4), 30, {})
  eq(#c.frames, made, "never asked again")
  eq(#c.takePrinted(), 0, "no second warning")

  bns, c = heroed({ noItems = true })
  play(bns, c, run("SHAMAN"), 60, {})
  check(hero(bns, c) == nil, "no C_Item: no hero made")
  eq(displayShown(bns, c), 4588, "no C_Item: the display")

  for _, opt in ipairs({ "noGeo", "noReadback", "noCachedCheck" }) do
    bns, c = heroed({ [opt] = true })
    w = run("SHAMAN")
    check(untilShown(bns, c, w, outfit(bns, c, "SHAMAN")), opt .. ": shown")
  end
end, nil, 0.4)

test("hero: framed from the front, from its box or the fixed camera; a box holding no body keeps the display", function()
  local function framed(box)
    local bns, c = heroed()
    if box ~= nil then c.unitBox = box end
    local w = run("SHAMAN")
    return bns, c, untilShown(bns, c, w, outfit(bns, c, "SHAMAN"))
  end
  for _, case in ipairs({ { "flat", { 0, 0, 0, 1, 1, 0 } }, { "too tall", { -1, -1, 0, 1, 1, 9 } },
    { "too short", { -0.1, -0.1, 0, 0.1, 0.1, 0.3 } }, { "with a hole", { -1, -1, 0, 1, 0 / 0, 2 } } }) do
    local bns, c, shown = framed(case[2])
    check(not shown, case[1] .. ": never shown")
    eq(displayShown(bns, c), 4588, case[1] .. ": the display")
  end

  local bns, c, shown = framed(false)
  check(shown, "no box: shown")
  local _, scene, a = hero(bns, c)
  -- The hero's room (the test below) sets every hero's camera 5.5 times
  -- as far as its framing asks.
  eq(table.concat(scene.last.SetCameraPosition, " "), "-23.1 0 1.1", "no box: the fixed camera, 5.5 times as far")
  eq(table.concat(scene.last.SetCameraOrientationByYawPitchRoll, " "), "0 0 0", "level")
  eq(scene.last.SetCameraFieldOfView[1], 0.7, "the field of view")
  eq(("%.4f"):format(a.last.SetYaw[1]), ("%.4f"):format(math.pi), "facing the camera")
  eq(tostring(a.last.SetUseCenterForOrigin[1]), "false", "its feet at the origin")
  eq(table.concat(scene.last.SetLightAmbientColor, ","), "0.7,0.7,0.7", "the displays' light")

  bns, c, shown = framed(nil)
  check(shown, "a human's box: shown")
  _, scene, a = hero(bns, c)
  local b = c.unitBox
  local dx, dy, dz = b[4] - b[1], b[5] - b[2], b[6] - b[3]
  local d = math.sqrt(dx * dx + dy * dy + dz * dz) / 2 / math.sin(0.35)
  eq(("%.4f %.4f %.4f"):format(unpack(scene.last.SetCameraPosition)), ("%.4f 0.0000 0.0000"):format(-5.5 * d),
    "the box: level, at 5.5 times the sphere's distance")
  check(d > 3.5 and d < 4.3, "near the distance seen working: " .. d)
  eq(table.concat(scene.last.SetCameraOrientationByYawPitchRoll, " "), "0 0 0", "level")
  eq(tostring(a.last.SetUseCenterForOrigin[1]), "true", "centred")
  eq(("%.4f"):format(a.last.SetYaw[1]), ("%.4f"):format(math.pi), "facing the camera")
end, nil, 0.4)

-- An in-game capture of the larger tower showed the hero's boots cut at its
-- scene's bottom edge, and its player saw the bow cut at times: the client
-- draws a body larger than its box, which the camera frames.
test("hero: its scene leaves room around the body at the display's size, raised 13.1 units over the tower's centre", function()
  local bns, c = heroed()
  local w = run("SHAMAN")
  check(untilShown(bns, c, w, outfit(bns, c, "SHAMAN")), "shown")
  local holder, scene = hero(bns, c)
  local board = bns.Board.frame
  local scale = 500 / (2 * w.arenaHalf)
  -- The display's scene is 42 units on a side (tests/ui/skin.lua): the
  -- hero's is 5.5 times that, and its camera 5.5 times as far as the
  -- framing test above reads, so the body draws at the display's size.
  eq(scene.w, 42 * 5.5 * 256 * scale, "231 arena units wide")
  eq(scene.h, scene.w, "and as high")
  local point, rel, relPoint, x, y = scene:GetPoint(1)
  check(point == "CENTER" and rel == board and relPoint == "CENTER", "centred on the board")
  eq(x, w.ent.x[w.towerSlot] * scale, "on the tower")
  -- Raised 13.1 units, a capture in game showed the soles whole, about
  -- 14 units under the tower's centre.
  near(y, (w.ent.y[w.towerSlot] + 13.1 * 256) * scale, "raised 13.1 units")
  -- A look in game on 2026-12-23 still saw the scene's edge around a wide
  -- visual ("montre tres clairement la limite du cadre"): the scene covers
  -- the whole board, 500 on a side here, which clips it.
  check(math.abs(x) + 250 <= scene.w / 2 and math.abs(y) + 250 <= scene.h / 2, "no scene edge inside the board")
  check(holder:GetEffectiveAlpha() > 0, "the hero shows")
  near(bns.Skin.top(scale), (13.1 + 29.4) * 256 * scale, "the ability rows' reference, 42.5 units up, not the scene's own top")
end)

test("hero: a bow in the ranged slot reads back; a pair of weapons names its hands, a single one none", function()
  local bns, c = heroed()
  c.rangedSlot[1101] = true
  local w = run("HUNTER")
  local worn = outfit(bns, c, "HUNTER")
  eq(worn[18], 1101, "the bow in slot 18")
  check(untilShown(bns, c, w, worn), "the Hunter shows")
  local _, scene = hero(bns, c)
  for _, e in ipairs(scene.log) do
    if e[1] == "TryOn" then eq(e[3], nil, e[2] .. ": no hand named") end
  end
  eq(calls(scene.log, "ResetNextHandSlot"), 0, "no hand slot reset")

  bns, c = heroed(nil, 9)
  w = run("ROGUE")
  worn = outfit(bns, c, "ROGUE", 9)
  check(untilShown(bns, c, w, worn), "the Rogue shows")
  _, scene = hero(bns, c)
  local seq = {}
  for _, e in ipairs(scene.log) do
    if e[1] == "ResetNextHandSlot" then seq[#seq + 1] = "reset" end
    if e[1] == "TryOn" and e[3] then seq[#seq + 1] = e[2] .. "=" .. e[3] end
  end
  eq(table.concat(seq, " "), "reset item:903=MAINHANDSLOT item:904=SECONDARYHANDSLOT", "the pair in its hands")
  eq(worn[16] .. " " .. worn[17], "903 904", "both hands worn")
end)

-- Skin.outfit's list for hero h at best, in wear's pieces when given,
-- with the tier 1 slots of tier1 unlocked: id@slot each, /hand where it
-- names one.
local function outfitList(Skin, h, best, wear, tier1)
  local ids, hands, slots = {}, {}, {}
  local n = Skin.outfit(h, best, ids, hands, slots, wear, tier1)
  local out = {}
  for i = 1, n do out[i] = ids[i] .. "@" .. slots[i] .. (hands[i] and ("/" .. hands[i]) or "") end
  return table.concat(out, " ")
end

-- Intent (docs/design.md, "Tower skins"): the hero dresses for its class's
-- best keystone, a set piece per keystone and the prestige weapon at 9,
-- and wears each tier 1 piece its achievements unlocked over the set's.
test("hero: the outfit is the starting look, the set earned piece by piece, the prestige weapon at 9, and each tier 1 piece unlocked over its slot", function()
  local bns = heroed()
  local Skin = bns.Skin
  local h = SKINS.ROGUE.hero
  local function list(best, tier1) return outfitList(Skin, h, best, nil, tier1) end
  local plain = "901@16/MAINHANDSLOT 902@17/SECONDARYHANDSLOT"
  local start = "101@9 102@6 103@8 104@10 105@7 106@5 "
  eq(list(0), start .. plain, "0: the starting look, head and shoulders bare")
  eq(list(nil), list(0), "nil reads as 0")
  eq(list(-3), list(0), "-3 reads as 0")
  eq(list(0 / 0), list(0), "NaN reads as 0")
  eq(list(1), "801@9 102@6 103@8 104@10 105@7 106@5 " .. plain, "1: the set's wrists")
  eq(list(4.7), "801@9 802@6 803@8 804@10 105@7 106@5 " .. plain, "4: wrists, waist, feet, hands")
  eq(list(5), "801@9 802@6 803@8 804@10 805@7 106@5 " .. plain, "5: the legs")
  eq(list(6), "801@9 802@6 803@8 804@10 805@7 806@3 106@5 " .. plain, "6: the shoulders")
  eq(list(8), "801@9 802@6 803@8 804@10 805@7 806@3 807@5 808@1 " .. plain, "8: the whole set, the plain weapons")
  local prestige = "903@16/MAINHANDSLOT 904@17/SECONDARYHANDSLOT"
  local whole = "801@9 802@6 803@8 804@10 805@7 806@3 807@5 808@1 " .. prestige
  eq(list(9), whole, "9: the prestige weapons")
  eq(list(15), whole, "15 with no tier 1 unlocked dresses as 9")
  -- Forever's tier 1 has no wrist or waist piece: the set's stay.
  eq(list(9, { feet = true }), "801@9 802@6 851@8 804@10 805@7 806@3 807@5 808@1 " .. prestige, "the tier 1 feet")
  eq(list(12, { feet = true, legs = true, shoulder = true }),
    "801@9 802@6 851@8 804@10 853@7 854@3 807@5 808@1 " .. prestige, "the feet, legs and shoulders, the hands still the set's")
  local all = { feet = true, hands = true, legs = true, shoulder = true, chest = true, head = true }
  eq(list(15, all), "801@9 802@6 851@8 852@10 853@7 854@3 855@5 856@1 " .. prestige,
    "the whole tier 1, the set's wrists and waist")
  eq(list(3, { feet = true, head = true }), "801@9 802@6 851@8 104@10 105@7 106@5 856@1 " .. plain,
    "unlocked at a lower best, as a best that fell: each piece over the start, the plain weapons")
  eq(table.concat(Skin.SLOTS, " "), "wrist waist feet hands legs shoulder chest head", "the earning order")
  eq(Skin.PRESTIGE, 9, "the prestige weapon at 9")
  local ids, hands, slots = {}, {}, {}
  local n = Skin.outfit(SKINS.WARRIOR.hero, 15, ids, hands, slots, nil, all)
  eq(table.concat(ids, " ", 1, n), "401 402 403 404 405 406 407 408 502", "a hero with no tier 1: the set")
  -- A single weapon names no hand.
  n = Skin.outfit(SKINS.MAGE.hero, 9, ids, hands, slots)
  eq(ids[n] .. " " .. slots[n] .. " " .. tostring(hands[n]), "702 16 nil", "the Mage's prestige staff")
end)

test("hero: the reward item is the set's piece of the keystone's slot, the prestige main hand at 9, a tier 1 piece by its slot, nil off Forever", function()
  local bns = heroed()
  local Skin = bns.Skin
  eq(Skin.rewardItem("ROGUE", 1), 801, "1: the wrists")
  eq(Skin.rewardItem("ROGUE", 4), 804, "4: the hands")
  eq(Skin.rewardItem("ROGUE", 8), 808, "8: the head")
  eq(Skin.rewardItem("ROGUE", 9), 903, "9: the main hand")
  eq(Skin.rewardItem("ROGUE", 10), nil, "10: no keystone piece, tier 1 comes with the achievements")
  eq(Skin.rewardItem("ROGUE", 0), nil, "0: nothing")
  eq(Skin.rewardItem("PALADIN", 1), nil, "no hero")
  eq(Skin.tier1Item("ROGUE", "feet"), 851, "the tier 1 feet")
  eq(Skin.tier1Item("ROGUE", "head"), 856, "the tier 1 head")
  eq(Skin.tier1Item("ROGUE", "wrist"), nil, "no tier 1 wrists")
  eq(Skin.tier1Item("WARRIOR", "feet"), nil, "a hero with no tier 1")
  local cns = heroed(nil, nil, function(c0) c0.env.GetBuildInfo = function() return "1.15.9", "70576", "", 11509 end end)
  eq(cns.Skin.rewardItem("ROGUE", 1), nil, "Classic Era: nil")
  eq(cns.Skin.tier1Item("ROGUE", "feet"), nil, "Classic Era: no tier 1")
  -- A world requests the pieces its win would earn.
  local c
  bns, c = heroed(nil, 3)
  local w = Sim.newRun({ seed = 3, keystone = 4, class = "ROGUE" })
  play(bns, c, w, 1, {})
  eq(c.itemRequests[804], 1, "keystone 4 over best 3: the hands asked for")
  bns, c = heroed(nil, 5)
  play(bns, c, Sim.newRun({ seed = 3, keystone = 4, class = "ROGUE" }), 1, {})
  eq(c.itemRequests[804], 1, "keystone 4 under best 5: the hands worn, asked for once")
  eq(c.itemRequests[805], 1, "the legs worn")
  eq(c.itemRequests[806], nil, "nothing to earn: the shoulders not asked for")
  bns, c = heroed(nil, 9)
  play(bns, c, Sim.newRun({ seed = 3, keystone = 10, class = "ROGUE" }), 1, {})
  eq(c.itemRequests[851], 1, "keystone 10 over best 9: the tier 1 feet its Champion's first step unlocks asked for")
  eq(c.itemRequests[852], nil, "the tier 1 hands not asked for")
  bns, c = heroed(nil, 11)
  play(bns, c, Sim.newRun({ seed = 3, keystone = 13, class = "ROGUE" }), 1, {})
  eq(c.itemRequests[851] .. " " .. c.itemRequests[852], "1 1", "best 11: the feet and hands worn")
  eq(c.itemRequests[853] .. " " .. c.itemRequests[854], "1 1", "keystone 13: the legs and shoulders it would unlock asked for")
  eq(c.itemRequests[855], nil, "the chest not asked for")
end)

test("hero: a Druid's form shows over the hero, which comes back in one render untouched", function()
  local bns, c = heroed()
  local w = run("DRUID")
  local worn = outfit(bns, c, "DRUID")
  check(untilShown(bns, c, w, worn), "the hero shows out of form")
  check(displayScene(bns, c) == nil, "no display made: the Druid has none out of form")
  local holder = hero(bns, c)
  local loads, tries = unitLoads(c), heroCalls(bns, c, "TryOn")
  T.own(w, CAT)
  Sim.step(w)
  play(bns, c, w, 3, worn)
  eq(displayShown(bns, c), 892, "Cat Form shows")
  eq(holder.alpha, 0, "the hero at alpha 0 under it")
  check(bns.Skin.shown() and select(2, bns.Skin.state()), "the Cat's state")
  w.card.picks[w.spec.cardIndex[CAT]] = 0
  Sim.step(w)
  play(bns, c, w, 1, worn)
  check(heroShows(bns, c), "the hero back in one render")
  eq(displayShown(bns, c), nil, "the Cat gone")
  for i = 1, 5 do
    T.own(w, CAT)
    Sim.step(w)
    play(bns, c, w, 3, worn)
    eq(displayShown(bns, c), 892, "Cat " .. i)
    check(not heroShows(bns, c), "Cat " .. i .. ": the hero under it")
    w.card.picks[w.spec.cardIndex[CAT]] = 0
    Sim.step(w)
    play(bns, c, w, 1, worn)
    check(heroShows(bns, c), "Cat " .. i .. " dropped: the hero back")
  end
  Buff.apply(w, w.spec.buffIndex[BEAR_BUFF])
  Sim.step(w)
  play(bns, c, w, 3, worn)
  eq(displayShown(bns, c), 2281, "Bear Form")
  check(not heroShows(bns, c), "the hero under Bear")
  local guard = 0
  while Buff.left(w, w.spec.buffIndex[BEAR_BUFF]) > 0 do
    guard = guard + 1
    check(guard < 400, "the Bear buff ends")
    Sim.step(w)
    play(bns, c, w, 1, worn)
  end
  play(bns, c, w, 1, worn)
  check(heroShows(bns, c), "Bear over: the hero back")
  eq(unitLoads(c), loads, "no unit model loaded again")
  eq(heroCalls(bns, c, "TryOn"), tries, "no try-on again")
end, nil, 0.4)

test("hero: the holder follows the tower's alpha and the run's pause, one call per change", function()
  local alpha, paused = 1, false
  local tower = { alpha = function() return alpha end }
  for _, name in ipairs({ "create", "reset", "onEvent", "noteHidden", "render", "entity", "finish" }) do
    tower[name] = function() end
  end
  local driver = { isPaused = function() return paused end }
  local bns, c = heroed(nil, nil, nil, nil, { Tower = tower, Driver = driver })
  local w = run("ROGUE")
  check(untilShown(bns, c, w, outfit(bns, c, "ROGUE")), "shown")
  local holder, scene = hero(bns, c)
  local sets = 0
  local setAlpha = holder.SetAlpha
  holder.SetAlpha = function(...)
    sets = sets + 1
    return setAlpha(...)
  end
  eq(holder.alpha, 1, "opaque")
  alpha = 0.5
  play(bns, c, w, 3, outfit(bns, c, "ROGUE"))
  eq(holder.alpha, 0.5, "half transparent in Stealth")
  eq(scene.alpha, 1, "the scene's own alpha untouched")
  alpha = 1
  play(bns, c, w, 3, outfit(bns, c, "ROGUE"))
  eq(holder.alpha, 1, "opaque again")
  eq(sets, 2, "one SetAlpha per change")
  paused = true
  play(bns, c, w, 2, outfit(bns, c, "ROGUE"))
  eq(tostring(scene.last.SetPaused[1]) .. " " .. tostring(scene.last.SetPaused[2]), "true false", "paused")
end)

-- The animations an actor's log holds, in order.
local function anims(log)
  local out = {}
  for _, e in ipairs(log) do
    if e[1] == "SetAnimation" then out[#out + 1] = tostring(e[2]) end
  end
  return table.concat(out, " ")
end

test("hero: a pause stands the hero's gesture first and pauses its scene from the next render; resuming replays nothing", function()
  local paused = false
  local driver = { isPaused = function() return paused end }
  local bns, c = heroed(nil, nil, nil, nil, { Driver = driver })
  local w = run("WARRIOR")
  local worn = outfit(bns, c, "WARRIOR")
  check(untilShown(bns, c, w, worn), "shown")
  local _, scene = hero(bns, c)
  local function pauseState() return tostring(scene.last.SetPaused and scene.last.SetPaused[1]) end
  c.time = c.time + 1
  bns.Board.onEvent("shot", w.ent.id[w.towerSlot], nil, nil, nil, w.spec.abilities[1].id)
  play(bns, c, w, 1, worn)
  eq(anims(scene.log), "18", "the hero swings")
  paused = true
  play(bns, c, w, 1, worn)
  eq(anims(scene.log), "18 0", "the pause stands it")
  check(pauseState() ~= "true", "its scene not paused in that render")
  play(bns, c, w, 1, worn)
  eq(pauseState(), "true", "paused from the next render")
  play(bns, c, w, 30, worn)
  eq(anims(scene.log), "18 0", "nothing more while paused")
  paused = false
  play(bns, c, w, 30, worn)
  eq(pauseState(), "false", "resumed")
  eq(anims(scene.log), "18 0", "nothing replays")
end)

test("hero: the hero plays its own attack and cast; a form plays the skin's, and the actor left stands", function()
  local bns, c = heroed()
  local w = run("DRUID")
  local worn = outfit(bns, c, "DRUID")
  check(untilShown(bns, c, w, worn), "shown")
  local _, scene = hero(bns, c)
  local tower = w.ent.id[w.towerSlot]
  local Board = bns.Board
  c.time = c.time + 1
  Board.onEvent("shot", tower, nil, nil, nil, CLAW)
  play(bns, c, w, 1, worn)
  eq(anims(scene.log), "18", "Claw: the hero's attack")
  c.time = c.time + 1
  Board.onEvent("shot", tower, nil, nil, nil, WRATH)
  play(bns, c, w, 1, worn)
  eq(anims(scene.log), "18 53", "Wrath: the hero's cast")
  T.own(w, CAT)
  Sim.step(w)
  play(bns, c, w, 3, worn)
  eq(anims(scene.log), "18 53 0", "the hero stands as the Cat takes the tower")
  local d = displayScene(bns, c)
  c.time = c.time + 1
  Board.onEvent("shot", tower, nil, nil, nil, CLAW)
  play(bns, c, w, 1, worn)
  eq(anims(d.log), "16", "Claw in Cat Form: the skin's attack on the form")
  eq(anims(scene.log), "18 53 0", "nothing more on the hero")

  local b2, c2 = heroed()
  local w2 = run("WARRIOR")
  local worn2 = outfit(b2, c2, "WARRIOR")
  check(untilShown(b2, c2, w2, worn2), "the Warrior shows")
  c2.time = c2.time + 1
  b2.Board.onEvent("shot", w2.ent.id[w2.towerSlot], nil, nil, nil, w2.spec.abilities[1].id)
  play(b2, c2, w2, 1, worn2)
  local _, s2 = hero(b2, c2)
  eq(anims(s2.log), "18", "the Warrior's cast")
  eq(displayScene(b2, c2), nil, "no display made, none animated")
end)

test("hero: on Classic Era nothing of the hero is asked for or made", function()
  local c = T.client()
  local bns = { Content = OWN, Sim = Sim }
  for _, rel in ipairs({ "Compat/Client.lua", "Compat/Api.lua", "Compat/Model.lua", "Locales/enUS.lua",
    "UI/Board.lua", "UI/Hero.lua", "UI/Skin.lua", "UI/Outfit.lua" }) do
    c.load(rel, bns)
  end
  local board = bns.Board.create(c.UIParent)
  board:SetSize(500, 500)
  board:SetPoint("CENTER", c.UIParent, "CENTER", 0, 0)
  eq(bns.Client.key, "classic_era", "Classic Era")
  for _, class in ipairs({ "DRUID", "SHAMAN", "ROGUE" }) do
    bns.Board.reset()
    local w = run(class)
    for _ = 1, 60 do
      c.time = c.time + STEP
      bns.Board.render(w, 1)
    end
  end
  eq(unitLoads(c), 0, "no unit model")
  eq(c.itemCalls, 0, "no item asked for")
  check(hero(bns, c) == nil, "no hero made")
  eq(displayShown(bns, c), 5908, "the skin's display")
end)

test("hero: the addon registers the player's model changes on Forever only", function()
  local c = T.client()
  c.start()
  local f = T.client()
  f.env.GetBuildInfo = function() return "1.60.1", "71542", "Dec 17 2026", 16001 end
  f.env.issecretvalue = function() return false end
  f.start()
  local function registered(client)
    for _, fr in ipairs(client.frames) do
      if fr.events.UNIT_MODEL_CHANGED then return true end
    end
    return false
  end
  check(not registered(c), "Classic Era: not registered")
  check(registered(f), "Forever: registered")
end)

test("hero: the hero's state names the step a failure stopped at, and the next world starts afresh", function()
  local cases = {
    { "an item's data never comes", "FAILED_ITEMS", function(c) c.itemNever[START.legs] = true end },
    { "the unit's model fails", "FAILED_UNIT", function(c) c.unitFails = true end },
    { "the unit's model raises", "FAILED_UNIT", function(c) c.unitRaises = true end },
    { "the unit's model never loads", "FAILED_UNIT", function(c) c.unitLoadFrames = math.huge end },
    { "a try-on refused", "FAILED_TRY_ON", function(c) c.tryOnAnswer[START.legs] = 2 end },
    { "data pending past the settle", "FAILED_SETTLE", function(c) c.tryOnAnswer[START.legs] = 3 end },
    { "geometry never ready", "FAILED_SETTLE", function(c) c.geoStuck = true end },
    { "a slot not read back", "FAILED_SETTLE", function(c) c.readbackNil[5] = true end },
    { "a box holding no body", "FAILED_FRAMING", function(c) c.unitBox = { 0, 0, 0, 1, 1, 0 } end },
  }
  for _, case in ipairs(cases) do
    local what = case[1]
    local bns, c = heroed()
    case[3](c)
    local w = run("SHAMAN")
    local worn = outfit(bns, c, "SHAMAN")
    play(bns, c, w, 1, worn, what)
    eq(status(bns), "loading 0", what .. ": loading")
    play(bns, c, w, 200, worn, what)
    eq(status(bns), "failed " .. bns.Hero[case[2]], what .. ": failed at its step")
    eq(displayShown(bns, c), 4588, what .. ": the display stands in")
  end
  local bns, c = heroed()
  c.unitFails = true
  local w = run("SHAMAN")
  play(bns, c, w, 70, {})
  eq(status(bns), "failed " .. bns.Hero.FAILED_UNIT, "failed")
  c.unitFails = false
  local w2 = run("SHAMAN", 5)
  play(bns, c, w2, 1, {})
  eq(status(bns), "loading 0", "the next world loads afresh, no step left")
  check(untilShown(bns, c, w2, outfit(bns, c, "SHAMAN")), "and shows")
  eq(status(bns), "shown 0", "shown")
  bns.Board.reset()
  eq(status(bns), "none 0", "none after a reset")
  local p = run("PALADIN")
  play(bns, c, p, 5, {})
  eq(status(bns), "none 0", "none for a class with no hero")
end, nil, 0.6)

test("hero: no creature display loads while the hero dresses again; a Druid's form shows over a hero that loads", function()
  -- The board hidden, then the player's model changing, while the hero
  -- shows: the square stands in until it shows again.
  for _, how in ipairs({ "hidden", "model" }) do
    local bns, c = heroed()
    local w = run("SHAMAN")
    local worn = outfit(bns, c, "SHAMAN")
    check(untilShown(bns, c, w, worn), how .. ": shown")
    if how == "hidden" then
      bns.Board.frame:Hide()
      bns.Board.frame:Show()
    else
      bns.Hero.onUnitModel("player")
    end
    local renders = 0
    for _ = 1, 200 do
      play(bns, c, w, 1, worn, how)
      if heroShows(bns, c) then break end
      renders = renders + 1
      eq(status(bns), "loading 0", how .. ": loading again")
      eq(displayScene(bns, c), nil, how .. ": no creature display made, render " .. renders)
      check(squareShown(c, w), how .. ": the square, render " .. renders)
    end
    check(heroShows(bns, c) and renders >= 5, how .. ": shown again after " .. renders .. " renders")
  end

  -- A Druid in Cat Form from its first render: the Cat shows while the
  -- hero loads under it; the Cat dropped before the hero shows leaves
  -- the square.
  local bns, c = heroed()
  local w = run("DRUID")
  T.own(w, CAT)
  Sim.step(w)
  local worn = outfit(bns, c, "DRUID")
  play(bns, c, w, 3, worn)
  eq(status(bns), "loading 0", "the hero loads")
  eq(displayShown(bns, c), 892, "Cat Form shows over it")
  w.card.picks[w.spec.cardIndex[CAT]] = 0
  Sim.step(w)
  play(bns, c, w, 1, worn)
  eq(status(bns), "loading 0", "still loading")
  eq(displayShown(bns, c), nil, "the Cat gone, no display")
  play(bns, c, w, 1, worn)
  if not heroShows(bns, c) then check(squareShown(c, w), "the square stands in") end
  check(untilShown(bns, c, w, worn), "the hero shows")
end, nil, 0.4)

test("hero: a slot that reads back a NaN or a negative appearance counts as empty", function()
  local bns = heroed()
  local Model = bns.Model
  local answers = {}
  local actor = { GetItemTransmogInfo = function(_, slot) return answers[slot] end }
  for _, case in ipairs({ { 0 / 0, false, "NaN" }, { -1, false, "-1" }, { 0, false, "0" }, { "7", false, "a string" },
    { 7, true, "7" } }) do
    answers[5] = { appearanceID = case[1] }
    eq(Model.wears(actor, { 5 }, 1, {}, 0), case[2], case[3] .. " in the chest")
  end
  -- The main hand falls back on the ranged slot when it reads none.
  answers[16], answers[18] = { appearanceID = 0 / 0 }, { appearanceID = 9 }
  eq(Model.wears(actor, { 16 }, 1, {}, 0), true, "a NaN main hand, a bow in the ranged slot")
  answers[18] = { appearanceID = 0 / 0 }
  eq(Model.wears(actor, { 16 }, 1, {}, 0), false, "NaN in both")
  -- A bare slot reading NaN holds nothing.
  answers[1] = { appearanceID = 0 / 0 }
  answers[5] = { appearanceID = 7 }
  eq(Model.wears(actor, { 5 }, 1, { 1 }, 1), true, "NaN in the bare head: empty")

  -- On the mock: the chest reading NaN after the dress never shows.
  local b2, c2 = heroed()
  local w = run("SHAMAN")
  local worn = outfit(b2, c2, "SHAMAN")
  for _ = 1, 200 do
    local _, _, a = hero(b2, c2)
    if a and not a.nan then
      a.nan = true
      local get = a.GetItemTransmogInfo
      a.GetItemTransmogInfo = function(self, slot)
        local info = get(self, slot)
        if slot == 5 and info then return { appearanceID = 0 / 0 } end
        return info
      end
    end
    play(b2, c2, w, 1, worn)
  end
  check(not heroShows(b2, c2), "a NaN chest: never shown")
  eq(status(b2), "failed " .. b2.Hero.FAILED_SETTLE, "given up at the settle")
end)

test("hero: 300 steady renders of a shown hero make no model, item or widget call and allocate nothing", function()
  for _, class in ipairs({ "SHAMAN", "HUNTER", "DRUID" }) do
    local bns, c = heroed()
    local w = run(class)
    local worn = outfit(bns, c, class)
    check(untilShown(bns, c, w, worn), class .. ": shown")
    local holder, scene = hero(bns, c)
    local widget = 0
    for _, f in ipairs({ holder, scene, displayScene(bns, c) or false }) do
      if f then
        for _, name in ipairs({ "SetAlpha", "SetPoint", "SetSize", "Show", "Hide", "SetFrameLevel" }) do
          local fn = f[name]
          f[name] = function(...) widget = widget + 1 return fn(...) end
        end
      end
    end
    c.modelCalls, c.itemCalls = 0, 0
    local Skin = bns.Skin
    local real, scale, px = Skin.render, nil, nil
    Skin.render = function(world, s, p)
      scale, px = s, p
      return real(world, s, p)
    end
    bns.Board.render(w, 1)
    Skin.render = real
    local tick = w.tick
    local kb = T.allocatedKB(function()
      for i = 1, 300 do
        w.tick = tick + i
        Skin.render(w, scale, px)
      end
    end)
    w.tick = tick
    eq(kb, 0, class .. ": KB allocated by 300 renders on new ticks")
    eq(c.modelCalls, 0, class .. ": model calls")
    eq(c.itemCalls, 0, class .. ": item calls")
    eq(widget, 0, class .. ": widget calls")
    check(heroShows(bns, c), class .. ": still shown")
  end
end, nil, 0.4)

test("hero: renders that gesture, skip shots, stand, pause and resume allocate nothing, on the hero and on a form", function()
  for _, case in ipairs({ { "WARRIOR", false }, { "DRUID", true } }) do
    local class, form = case[1], case[2]
    local paused = false
    local driver = { isPaused = function() return paused end }
    local bns, c = heroed(nil, nil, nil, nil, { Driver = driver })
    local w = run(class)
    check(untilShown(bns, c, w, outfit(bns, c, class)), class .. ": shown")
    if form then
      T.own(w, CAT)
      Sim.step(w)
      play(bns, c, w, 3, {})
      eq(displayShown(bns, c), 892, "the Cat shows")
    end
    -- The mock's model calls allocate (their log): the scenes' and actors'
    -- calls this path makes are replaced by counters.
    local sets, pauses, speeds = 0, 0, 0
    for _, f in ipairs(c.frames) do
      if f.kind == "ModelScene" then
        f.SetPaused = function() pauses = pauses + 1 end
        for _, a in ipairs(f.actors) do
          a.SetAnimation = function(_, _, _, speed)
            sets = sets + 1
            if speed then speeds = speeds + 1 end
          end
        end
      end
    end
    local Skin = bns.Skin
    local real, scale, px = Skin.render, nil, nil
    Skin.render = function(world, sc, p)
      scale, px = sc, p
      return real(world, sc, p)
    end
    bns.Board.render(w, 1)
    Skin.render = real
    local tower = w.ent.id[w.towerSlot]
    local ability = form and CLAW or w.spec.abilities[1].id
    local tick = w.tick
    -- The last renders are quiet for longer than a gesture and its hold
    -- at speed 1.
    local lastShot = 600 - math.ceil((Skin.GESTURE_SECONDS + Skin.HOLD_SECONDS) / 0.02) - 1
    local function renders()
      for i = 1, 600 do
        c.time = c.time + 0.02
        w.tick = tick + i
        -- Shots at a few rhythms, a buff among them, a pause, and a quiet
        -- end in which the model stands.
        if i < lastShot and (i % 17 == 0 or i % 23 == 0) then Skin.onEvent("shot", tower, nil, nil, nil, ability) end
        if i < lastShot and i % 41 == 0 then
          Skin.onEvent("shot", tower, nil, nil, nil, BEAR_BUFF)
          Skin.onEvent("shot", tower, nil, nil, nil, WRATH)
        end
        paused = i > 300 and i < 330
        Skin.render(w, scale, px)
      end
    end
    -- A first pass grows the lists of shots to their size.
    renders()
    sets, pauses, speeds = 0, 0, 0
    local kb = T.allocatedKB(renders)
    w.tick = tick
    eq(kb, 0, class .. ": KB allocated by 600 renders")
    -- Without scaling no call carries a speed.
    local speedsSeen = speeds > 5
    if not Skin.SCALE_SPEED then speedsSeen = speeds == 0 end
    check(sets > 10 and speedsSeen and pauses >= 2, ("%s: %d animations, %d with a speed, %d pauses"):format(class,
      sets, speeds, pauses))
    check(not Skin.settling(), class .. ": stood at the end")
  end
end, nil, 0.4)

test("hero: renders of a hero that loads allocate nothing: waiting for items, the unit's model, pending data", function()
  for _, stage in ipairs({ "items", "unit", "pending" }) do
    local bns, c = heroed()
    if stage == "items" then c.itemNever[START.legs] = true end
    if stage == "unit" then c.unitLoadFrames = math.huge end
    if stage == "pending" then c.tryOnAnswer[START.legs] = 3 end
    local w = run("SHAMAN")
    play(bns, c, w, 8, outfit(bns, c, "SHAMAN"), stage)
    local _, _, a = hero(bns, c)
    -- The mock's own model calls allocate (their log, a fresh body):
    -- the actor's are replaced by calls that keep the stage as it is.
    local undress = 0
    if a then
      a.IsLoaded = function() return false end
      a.Undress = function() undress = undress + 1 end
      a.TryOn = function() return 3 end
    end
    local Skin = bns.Skin
    local real, scale, px = Skin.render, nil, nil
    Skin.render = function(world, s, p)
      scale, px = s, p
      return real(world, s, p)
    end
    bns.Board.render(w, 1)
    Skin.render = real
    local tick = w.tick
    local kb = T.allocatedKB(function()
      for i = 1, 80 do
        c.time = c.time + 0.02
        w.tick = tick + i
        Skin.render(w, scale, px)
      end
    end)
    w.tick = tick
    eq(kb, 0, stage .. ": KB allocated by 80 renders (1.6 s)")
    check(Skin.loading() and not heroShows(bns, c), stage .. ": still loading")
    if stage == "items" then eq(unitLoads(c), 0, "items: no unit model yet") end
    if stage == "unit" then eq(unitLoads(c) .. " " .. heroCalls(bns, c, "Undress"), "1 0", "unit: loading, not dressed") end
    if stage == "pending" then check(undress >= 3, "pending: dressed again " .. undress .. " times") end
  end
end, nil, 0.4)

-- The real content.

test("hero: every class's hero shows whole on the real content at best 0, 9 and 15, the display and the square out", function()
  for _, class in ipairs(ns.Content.classes) do
    for _, best in ipairs({ 0, 9, 15 }) do
      local what = class .. " at " .. best
      local bns, c = heroed(nil, best, nil, ns.Content)
      local w = run(class)
      local worn = outfit(bns, c, class, best)
      check(untilShown(bns, c, w, worn), what .. ": shown")
      play(bns, c, w, 1, worn, what)
      local _, _, a = hero(bns, c)
      eq(T.fp(a.worn), T.fp(worn), what .. ": wearing the outfit")
      eq(displayShown(bns, c), nil, what .. ": no display")
      check(bns.Skin.shown() and not squareShown(c, w), what .. ": the square out")
      local holder = hero(bns, c)
      eq(holder:GetFrameLevel(), bns.Board.frame:GetFrameLevel() + 2, what .. ": the holder's level")
    end
  end
end, nil, 2.2)

test("hero: each class's outfit is its starting look, one set piece per keystone in order, the prestige weapon from 9, each unlocked tier 1 piece over its slot", function()
  local Skin = heroed().Skin
  local unlocks = { {}, { feet = true }, { feet = true, hands = true, legs = true },
    { feet = true, hands = true, legs = true, shoulder = true, chest = true, head = true } }
  for _, class in ipairs(ns.Content.classes) do
    local h = ns.Content.skins[class].hero
    for u, tier1 in ipairs(unlocks) do
      for _, best in ipairs({ 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 15, 17, false, -3 }) do
        local b = best or 0
        local what = class .. " at " .. tostring(best) .. ", tier 1 unlocks " .. u
        local ids, hands, slots = {}, {}, {}
        local n = Skin.outfit(h, best or nil, ids, hands, slots, nil, tier1)
        local want = {}
        for k, slot in ipairs(Skin.SLOTS) do
          local id
          if tier1[slot] then
            id = h.tier1[slot]
          elseif b >= k then
            id = h.set[slot]
          else
            id = h.start[slot]
          end
          if id then want[#want + 1] = id end
        end
        local weapon = b >= 9 and h.prestige or h.plain
        want[#want + 1] = weapon.main
        if weapon.off then want[#want + 1] = weapon.off end
        eq(table.concat(ids, " ", 1, n), table.concat(want, " "), what)
        local seen = {}
        for i = 1, n do
          check(not seen[slots[i]], what .. ": slot " .. slots[i] .. " once")
          seen[slots[i]] = true
        end
        if b == 0 and u < 4 then check(not seen[1] and not seen[3], what .. ": head and shoulders bare") end
        eq(seen[17] == true, class == "ROGUE", what .. ": an off hand for the Rogue only")
      end
    end
  end
end)

test("hero: the Hunter shows its hero, and the wolf when an item never loads", function()
  local bns, c = heroed(nil, nil, nil, ns.Content)
  local w = run("HUNTER")
  check(untilShown(bns, c, w, outfit(bns, c, "HUNTER")), "the hero")
  bns, c = heroed(nil, nil, nil, ns.Content)
  c.itemNever[16681] = true
  c.itemNever[2427] = true
  w = run("HUNTER")
  play(bns, c, w, 200, outfit(bns, c, "HUNTER"))
  check(not heroShows(bns, c), "never shown")
  eq(displayShown(bns, c), 165, "the wolf")
end, nil, 0.3)

test("hero: on the real content a Druid's Cat shows over its hero, which comes back untouched", function()
  local bns, c = heroed(nil, nil, nil, ns.Content)
  local w = run("DRUID")
  local worn = outfit(bns, c, "DRUID")
  check(untilShown(bns, c, w, worn), "the hero shows")
  local holder = hero(bns, c)
  local loads, tries = unitLoads(c), heroCalls(bns, c, "TryOn")
  T.own(w, CAT)
  Sim.step(w)
  play(bns, c, w, 3, worn)
  eq(displayShown(bns, c), 892, "Cat Form")
  eq(holder.alpha, 0, "the hero under it")
  w.card.picks[w.spec.cardIndex[CAT]] = 0
  Sim.step(w)
  play(bns, c, w, 1, worn)
  check(heroShows(bns, c), "back in one render")
  eq(unitLoads(c) .. " " .. heroCalls(bns, c, "TryOn"), loads .. " " .. tries, "untouched")
end)

test("hero: each class's hero plays its own animation when the tower fires", function()
  for class, want in pairs({ WARRIOR = "18", HUNTER = "46", MAGE = "53", ROGUE = "17", PRIEST = "53" }) do
    local bns, c = heroed(nil, nil, nil, ns.Content)
    local w = run(class)
    local worn = outfit(bns, c, class)
    check(untilShown(bns, c, w, worn), class .. ": shown")
    local ability
    for a = 1, w.spec.abilityN do
      local ab = w.spec.abilities[a]
      if ab.act ~= Sim.Defs.ACT_BUFF and not Sim.Int.hasBit(ab.tags, Sim.Defs.TAG_MELEE) then
        ability = ab.id
        break
      end
    end
    check(ability, class .. ": an ability that is no buff")
    c.time = c.time + 1
    bns.Board.onEvent("shot", w.ent.id[w.towerSlot], nil, nil, nil, ability)
    play(bns, c, w, 1, worn)
    local _, scene = hero(bns, c)
    eq(anims(scene.log), want, class .. ": its cast")
  end
  local bns, c = heroed(nil, nil, nil, ns.Content)
  local w = run("DRUID")
  local worn = outfit(bns, c, "DRUID")
  check(untilShown(bns, c, w, worn), "the Druid shows")
  c.time = c.time + 1
  bns.Board.onEvent("shot", w.ent.id[w.towerSlot], nil, nil, nil, CLAW)
  play(bns, c, w, 1, worn)
  eq(anims(select(2, hero(bns, c)).log), "18", "the Druid's hero: Claw's attack")
  T.own(w, CAT)
  Sim.step(w)
  play(bns, c, w, 3, worn)
  c.time = c.time + 1
  bns.Board.onEvent("shot", w.ent.id[w.towerSlot], nil, nil, nil, CLAW)
  play(bns, c, w, 1, worn)
  eq(anims(displayScene(bns, c).log), "16", "in Cat Form: the form's attack")
end, nil, 0.4)

test("hero: on Classic Era the real content shows every class's display, and nothing of the hero", function()
  local c = T.client()
  local bns = { Content = ns.Content, Sim = Sim }
  for _, rel in ipairs({ "Compat/Client.lua", "Compat/Api.lua", "Compat/Model.lua", "Locales/enUS.lua",
    "UI/Board.lua", "UI/Hero.lua", "UI/Skin.lua", "UI/Outfit.lua" }) do
    c.load(rel, bns)
  end
  local board = bns.Board.create(c.UIParent)
  board:SetSize(500, 500)
  board:SetPoint("CENTER", c.UIParent, "CENTER", 0, 0)
  local want = { WARRIOR = 14541, PALADIN = 14584, HUNTER = 165, ROGUE = 5908, PRIEST = 16031, SHAMAN = 4588,
    MAGE = 525, WARLOCK = 14554 }
  for _, class in ipairs(ns.Content.classes) do
    bns.Board.reset()
    local w = run(class)
    for _ = 1, 10 do
      c.time = c.time + STEP
      bns.Board.render(w, 1)
    end
    eq(displayShown(bns, c), want[class], class .. ": its display")
  end
  eq(unitLoads(c), 0, "no unit model")
  eq(c.itemCalls, 0, "no item asked for")
  check(hero(bns, c) == nil, "no hero made")
end, nil, 0.4)

test("hero: 300 steady renders of a real class's shown hero make no call and allocate nothing", function()
  for _, class in ipairs({ "WARRIOR", "HUNTER", "DRUID" }) do
    local bns, c = heroed(nil, 4, nil, ns.Content)
    local w = run(class)
    check(untilShown(bns, c, w, outfit(bns, c, class, 4)), class .. ": shown")
    c.modelCalls, c.itemCalls = 0, 0
    local Skin = bns.Skin
    local real, scale, px = Skin.render, nil, nil
    Skin.render = function(world, s, p)
      scale, px = s, p
      return real(world, s, p)
    end
    bns.Board.render(w, 1)
    Skin.render = real
    local tick = w.tick
    local kb = T.allocatedKB(function()
      for i = 1, 300 do
        w.tick = tick + i
        Skin.render(w, scale, px)
      end
    end)
    w.tick = tick
    eq(kb, 0, class .. ": KB allocated")
    eq(c.modelCalls + c.itemCalls, 0, class .. ": calls")
    check(heroShows(bns, c), class .. ": still shown")
  end
end, nil, 0.3)

-- The whole addon logged in on a Forever mock, its window open.
local function foreverAddon(opts)
  local c = T.client(opts)
  c.env.GetBuildInfo = function() return "1.60.1", "71542", "Dec 17 2026", 16001 end
  c.env.issecretvalue = function(v) return v == c.SECRET end
  local ans = c.start()
  c.fitOutfits(ans.Skin, ans.Content.skins, ans.Content.outfits)
  c.slash("/kk")
  c.takePrinted()
  return c, ans
end

local winAt = T.winAt

local function heroLines(text)
  local n = 0
  for _ in text:gmatch("Your hero earned") do n = n + 1 end
  return n
end

test("hero: a win that raises the class's best names the piece it earned on the end screen, once", function()
  local c, ans = foreverAddon()
  c.itemNames[16737] = "Gauntlets of Valor"
  local world = winAt(c, ans, "WARRIOR", 4, 3)
  eq(ans.Sim.Progress.class(ans.db.profile, "WARRIOR").best, 4, "the best raised to 4")
  local hint = ans.Main.endHint(world)
  check(hint:find("Your hero earned: Gauntlets of Valor", 1, true), hint)
  eq(heroLines(hint), 1, "one line")
  eq(c.itemRequests[16737], 1, "the piece asked for as the world started")

  c.itemNever[16712] = true
  world = winAt(c, ans, "ROGUE", 4, 3)
  hint = ans.Main.endHint(world)
  check(hint:find(ans.L.END_HERO, 1, true), "its name not in: the plain line, " .. hint)
  eq(heroLines(hint), 1, "one line")

  world = winAt(c, ans, "WARRIOR", 4, 4)
  eq(heroLines(ans.Main.endHint(world)), 0, "a win that raises no best: no line")
  world = winAt(c, ans, "WARRIOR", 9, 8)
  check(ans.Main.endHint(world):find("Your hero earned: Item 12592", 1, true), "9: the prestige weapon")
  c.itemNames[280900] = "Greaves of Glory"
  world = winAt(c, ans, "WARRIOR", 10, 9)
  hint = ans.Main.endHint(world)
  check(hint:find("Achievement step: Warrior Champion, 1 of 6\nYour hero earned: Greaves of Glory", 1, true),
    "10: the Champion's first step, then the tier 1 feet it unlocked: " .. hint)
  eq(heroLines(hint), 1, "10: one line")
  eq(c.itemRequests[280900], 1, "the feet asked for as the world started")
  eq(ans.Main.runReward, 10, "the win's best")
  c.itemNames[280904] = "Helm of Glory"
  world = winAt(c, ans, "WARRIOR", 15, 14)
  hint = ans.Main.endHint(world)
  check(hint:find("Achievement earned: Warrior Champion\nYour hero earned: Helm of Glory", 1, true),
    "15: the Champion's last step, then the tier 1 head: " .. hint)
  eq(heroLines(hint), 1, "15: one line")
  world = winAt(c, ans, "WARRIOR", 16, 15)
  eq(heroLines(ans.Main.endHint(world)), 0, "16: nothing new to wear")
  ans.Main.restart()
  eq(ans.Main.runReward, 0, "a new run starts with none")

  local e = T.client()
  local ens = e.start()
  e.slash("/kk")
  world = winAt(e, ens, "WARRIOR", 4, 3)
  eq(heroLines(ens.Main.endHint(world)), 0, "Classic Era: no line")
end, nil, 1)

-- A player's report: a Mage who took a portal during a round was drawn as
-- a water elemental, the Mage's stand-in, until the run ended. The hero
-- keeps the player's own look after a loading screen.
test("hero: the player's model refused for a moment at a loading screen in a run: the hero shows again", function()
  local c, ans = foreverAddon()
  c.followUnit = true
  check(ans.Main.setClass("MAGE"), "the Mage")
  ans.Main.newRun()
  local view = { Board = ans.Board }
  local worn = c.outfitWorn(ans.Skin, ans.Content.skins.MAGE.hero, 0)
  local function untilHero(what)
    for _ = 1, 200 do
      c.frame(STEP)
      local problem = c.heroProblem(worn)
      if problem then T.fail(what .. ": " .. problem) end
      if heroShows(view, c) then return end
    end
    T.fail(what .. ": the hero does not show, " .. status(ans) .. ", display " .. tostring(displayShown(view, c)))
  end
  untilHero("before the loading screen")
  c.fire("LOADING_SCREEN_ENABLED")
  c.fire("PLAYER_LEAVING_WORLD")
  c.unitFails = true
  c.fire("UNIT_MODEL_CHANGED", "player")
  c.advance(0.1, STEP)
  c.unitFails = nil
  c.fire("PLAYER_ENTERING_WORLD")
  c.fire("LOADING_SCREEN_DISABLED")
  c.click(c.button(ans.L.RESUME))
  untilHero("after the loading screen")
  eq(displayShown(view, c), nil, "no stand-in left")
end, nil, 0.3)

-- The same report: however long the client withholds the model, the hero
-- comes back once it gives it, with or without a model change to say so.
test("hero: a hero that failed for want of its model is loaded again behind its stand-in until it shows", function()
  local cases = {
    { "refused", function(c) c.unitFails = true end, function(c) c.unitFails = nil end },
    { "never loading", function(c) c.unitLoadFrames = math.huge end, function(c) c.unitLoadFrames = 1 end },
    { "geometry not ready", function(c) c.geoStuck = true end, function(c) c.geoStuck = nil end },
  }
  for _, case in ipairs(cases) do
    local what, withhold, give = unpack(case)
    local bns, c = heroed()
    local w = run("SHAMAN")
    local worn = outfit(bns, c, "SHAMAN")
    check(untilShown(bns, c, w, worn), what .. ": shown")
    withhold(c)
    bns.Hero.onUnitModel("player")
    for _ = 1, 100 do
      play(bns, c, w, 1, worn, what)
      if bns.Skin.heroStatus() == "failed" then break end
    end
    -- The stand-in's own model takes a few renders.
    play(bns, c, w, 5, worn, what)
    eq(displayShown(bns, c), 4588, what .. ": the stand-in")
    -- A paused run renders for as long as something loads.
    check(not bns.Skin.loading(), what .. ": nothing loading before the next try")
    -- Through several more tries, the model still withheld.
    for i = 1, 400 do
      play(bns, c, w, 1, worn, what)
      eq(displayShown(bns, c), 4588, what .. ": the stand-in stays, render " .. i)
    end
    give(c)
    local shown = false
    for i = 1, 200 do
      play(bns, c, w, 1, worn, what)
      if heroShows(bns, c) then
        shown = true
        break
      end
      eq(displayShown(bns, c), 4588, what .. ": the stand-in until the hero shows, render " .. i)
    end
    check(shown, what .. ": the hero is back")
    eq(displayShown(bns, c), nil, what .. ": the stand-in gone")
    eq(status(bns), "shown 0", what .. ": and its state")
  end

  -- A model change tries at once: in 1.5 s, well before the next try.
  local bns, c = heroed()
  local w = run("SHAMAN")
  local worn = outfit(bns, c, "SHAMAN")
  c.unitFails = true
  play(bns, c, w, 70, worn)
  eq(status(bns), "failed " .. bns.Hero.FAILED_UNIT, "failed")
  c.unitFails = nil
  bns.Hero.onUnitModel("player")
  check(untilShown(bns, c, w, worn, 30), "the hero at the model change")
end, nil, 0.4)

-- /kk outfit is no command: it changes no outfit and prints the usage line.
-- The victory screen a won run comes back to after a reload (design.md
-- section 5) says all it said before.
test("hero: after a reload the victory screen still names the achievement step and the piece the win earned", function()
  local c, ans = foreverAddon()
  c.itemNames[280900] = "Greaves of Glory"
  winAt(c, ans, "WARRIOR", 10, 9)
  c.fire("PLAYER_LOGOUT")
  local c2, ans2 = foreverAddon({ saved = c.env.KeystoneKeepDB })
  c2.itemNames[280900] = "Greaves of Glory"
  c2.advance(1)
  local world = ans2.Driver.getWorld()
  eq(world and world.status, "won", "the won run is back")
  local hint = ans2.Main.endHint(world)
  check(hint:find("Achievement step: Warrior Champion, 1 of 6\nYour hero earned: Greaves of Glory", 1, true), hint)
end, nil, 0.5)

test("hero: /kk outfit is no longer a command: it prints the usage line and the hero keeps its class's best", function()
  local c, ans = foreverAddon()
  local usage = "|cff66bbffKeystone Keep|r: " .. ans.L.SLASH_USAGE .. " " .. ans.L.SLASH_USAGE_DEV
  for _, typed in ipairs({ "/kk outfit 9", "/kk outfit", "/kk outfit 12" }) do
    c.slash(typed)
    local said = c.takePrinted()
    eq(#said, 1, typed .. ": one line")
    check(said[1] == usage, typed .. ": the usage line")
    eq(ans.Main.best("WARRIOR"), 0, typed .. ": the class's own best, not an outfit")
  end
  check(not usage:find("/kk outfit", 1, true), "the usage line does not list /kk outfit")
  check(not ans.db.outfit and not ans.db.settings.outfit, "nothing saved")
end)

test("hero: in the whole addon a pause or the end screen mid-gesture stands the hero, then the renders stop", function()
  for _, how in ipairs({ "pause", "end" }) do
    local c, ans = foreverAddon()
    check(ans.Main.setClass("WARRIOR"), how .. ": the Warrior")
    ans.Main.newRun()
    local world = ans.Driver.getWorld()
    local worn = c.outfitWorn(ans.Skin, ans.Content.skins.WARRIOR.hero, 0)
    local shown = false
    for _ = 1, 100 do
      c.frame(STEP)
      local problem = c.heroProblem(worn)
      if problem then T.fail(problem) end
      if heroShows({ Board = ans.Board }, c) then
        shown = true
        break
      end
    end
    check(shown, how .. ": the hero shows")
    local _, scene = hero({ Board = ans.Board }, c)
    ans.Board.onEvent("shot", world.ent.id[world.towerSlot], nil, nil, nil, world.spec.abilities[1].id)
    c.frame(STEP)
    check(anims(scene.log):find("18$"), how .. ": the hero swings, " .. anims(scene.log))
    if how == "pause" then
      c.click(c.button(ans.L.PAUSE))
    else
      world.status = "lost"
    end
    local frames = 0
    while ans.Skin.settling() and frames < 200 do
      c.frame(STEP)
      frames = frames + 1
    end
    check(not ans.Skin.settling(), how .. ": settled after " .. frames .. " frames")
    check(anims(scene.log):find("18 0$"), how .. ": stood, " .. anims(scene.log))
    if how == "pause" then
      eq(frames, 2, "pause: stood in one frame, its scene paused in the next")
      eq(scene.last.SetPaused[1], true, "pause: the scene paused")
    else
      check(frames >= 10, "end: the gesture and its hold had their time, " .. frames .. " frames")
    end
    local log = #scene.log
    for _ = 1, 40 do c.frame(STEP) end
    eq(#scene.log, log, how .. ": no model call once settled")
  end
end, nil, 0.4)

test("hero: /kk state's hero line reads loading, shown, or failed and the step a failure stopped at", function()
  -- The hero line of /kk state, past the chat prefix.
  local function heroLine(c)
    c.takePrinted()
    c.slash("/kk state")
    for _, line in ipairs(c.takePrinted()) do
      local text = line:match("Hero: [^;]*")
      if text then return text end
    end
    return nil
  end
  local cases = {
    { "item data", function(c, ans)
      for _, id in pairs(c.outfitWorn(ans.Skin, ans.Content.skins.WARRIOR.hero, 0)) do c.itemNever[id] = true end
    end },
    { "unit model", function(c) c.unitFails = true end },
    { "try-on refused", function(c) c.tryOnDefault = 2 end },
    { "settle", function(c) c.geoStuck = true end },
    { "framing", function(c) c.unitBox = { 0, 0, 0, 1, 1, 0 } end },
  }
  for _, case in ipairs(cases) do
    local c, ans = foreverAddon()
    eq(heroLine(c), "Hero: none", case[1] .. ": none before a run")
    case[2](c, ans)
    check(ans.Main.setClass("WARRIOR"), "the Warrior")
    ans.Main.newRun()
    c.frame(STEP)
    eq(heroLine(c), "Hero: loading", case[1] .. ": loading")
    for _ = 1, 200 do c.frame(STEP) end
    eq(heroLine(c), "Hero: failed at " .. case[1], case[1])
  end
  local c, ans = foreverAddon()
  check(ans.Main.setClass("WARRIOR"), "the Warrior")
  ans.Main.newRun()
  for _ = 1, 100 do c.frame(STEP) end
  eq(heroLine(c), "Hero: shown", "shown")
end, nil, 0.4)

-- A look in game on 2026-12-23 found the state badge covering the hero of
-- these three classes, and asked for it over the head. In an in-game
-- capture, a bare Undead hero's head ends 32.6 arena units over the
-- tower's centre.
test("hero: the state badge of the Warrior, the Paladin and the Rogue stands over the hero's head, under the ability rows", function()
  local HEAD_UNITS = 32.6
  -- A starter card, the badge's icon and state, and an ability with a row.
  for _, case in ipairs({
    { "WARRIOR", 772, 132349, "Battle Stance", "Intercept", 1003 },
    { "PALADIN", 1311606, 132325, "Seal of Righteousness", "Judgement", 2001 },
    { "ROGUE", 13877, 132320, "Stealth", "Eviscerate", 4003 },
  }) do
    local class, starter, icon, name, ability, id = unpack(case)
    local c, ans = foreverAddon()
    local Board = ans.Board
    check(ans.Main.setClass(class), class)
    ans.Main.newRun()
    local w = ans.Driver.getWorld()
    T.own(w, starter)
    for _ = 1, 100 do
      if ans.Skin.heroStatus() == "shown" then break end
      c.frame(STEP)
    end
    eq(ans.Skin.heroStatus(), "shown", class .. ": the hero")
    if class == "ROGUE" then Buff.apply(w, w.spec.buffIndex[4451]) end
    for _, side in ipairs({ Board.frame:GetWidth(), 480 }) do
      local what = ("%s, a board of %.0f: "):format(class, side)
      Board.frame:SetSize(side, side)
      Board.onEvent("shot", w.ent.id[w.towerSlot], 0, nil, nil, id)
      Board.render(w, 1)
      Board.render(w, 1)
      -- The badge, its two edges round it, the ability's row and the
      -- tower's mouse area.
      local badge, row, hover
      for _, r in ipairs(c.regions) do
        if r.kind == "Texture" and r.file == icon and #r.points == 2 and c.under(r, Board.frame) and r:IsVisible() then
          badge = r
        elseif r.kind == "FontString" and r.text == ability and c.under(r, Board.frame) and r:IsVisible() then
          row = r.parent
        end
      end
      for _, f in ipairs(c.frames) do
        if f.mouse and f.scripts.OnEnter and c.under(f, Board.frame) and #f.points == 2 and f:IsVisible() then hover = f end
      end
      check(badge, what .. name .. "'s badge")
      check(row, what .. ability .. "'s row")
      local left, low, width, height = c.rect(badge)
      local right, high = left + width, low + height
      for _, r in ipairs(c.regions) do
        if r.kind == "Texture" and r.points[1] and r.points[1].rel == badge and r:IsVisible() then
          local l, b, rw, rh = c.rect(r)
          left, low, right, high = math.min(left, l), math.min(low, b), math.max(right, l + rw), math.max(high, b + rh)
        end
      end
      local bl, bb, bw = c.rect(Board.frame)
      local unit = bw / 200
      check(low > bb + bw / 2 + HEAD_UNITS * unit, what .. "over the head")
      check(high <= select(2, c.rect(row)), what .. "under the ability rows")
      near((left + right) / 2, bl + bw / 2, what .. "centred on the hero")
      -- The pointer on the badge still names the state.
      local hl, hb, hw, hh = c.rect(hover)
      local x, y, tw, th = c.rect(badge)
      check(hl <= x and hb <= y and hl + hw >= x + tw and hb + hh >= y + th - 1e-6, what .. "inside the mouse area")
      hover.scripts.OnEnter(hover)
      eq(c.tooltip.lines[1], name, what .. "named by the tooltip")
      hover.scripts.OnLeave(hover)
    end
  end
end, nil, 1)

-- The race the hero shows (the rule: the
-- player's race when it can play the class on Forever, else a race of
-- their faction that can). The races and their classes are Forever's
-- CharBaseInfo of build 71542; race ids are the third result of UnitRace.
local RACES = { -- id, faction, the classes it can play
  { 1, "Alliance", "WARRIOR PALADIN HUNTER ROGUE PRIEST MAGE WARLOCK" }, -- Human
  { 2, "Horde", "WARRIOR HUNTER ROGUE SHAMAN MAGE WARLOCK" }, -- Orc
  { 3, "Alliance", "WARRIOR PALADIN HUNTER ROGUE PRIEST SHAMAN" }, -- Dwarf
  { 4, "Alliance", "WARRIOR HUNTER ROGUE PRIEST DRUID" }, -- Night Elf
  { 5, "Horde", "WARRIOR PALADIN ROGUE PRIEST MAGE WARLOCK" }, -- Undead
  { 6, "Horde", "WARRIOR HUNTER SHAMAN DRUID" }, -- Tauren
  { 7, "Alliance", "WARRIOR ROGUE PRIEST MAGE WARLOCK" }, -- Gnome
  { 8, "Horde", "WARRIOR HUNTER ROGUE PRIEST SHAMAN MAGE WARLOCK" }, -- Troll
  { 95, "Alliance", "WARRIOR HUNTER ROGUE MAGE DRUID" }, -- Skyborne
  { 96, "Horde", "WARRIOR HUNTER ROGUE SHAMAN DRUID" }, -- Skyborne
}
local function plays(race, class)
  return (" " .. race[3] .. " "):find(" " .. class .. " ", 1, true) ~= nil
end
local function raceById(id)
  for _, r in ipairs(RACES) do
    if r[1] == id then return r end
  end
end

test("hero: every class of every race and faction gets its own race when it can play the class, else a legal race of its faction", function()
  local Skin = ns.Skin or heroed().Skin
  for _, class in ipairs(ns.Content.classes) do
    for _, race in ipairs(RACES) do
      local what = class .. " of race " .. race[1]
      local got = Skin.heroRace(class, race[1], race[2])
      if plays(race, class) then
        eq(got, nil, what .. ": its own character")
      else
        local shown = raceById(got)
        check(shown, what .. ": a known race, got " .. tostring(got))
        check(plays(shown, class), what .. ": race " .. tostring(got) .. " can play it")
        eq(shown[2], race[2], what .. ": of the same faction")
      end
    end
  end
  -- The replacements the rule names, Alliance then Horde.
  local want = { PALADIN = { 1, 5 }, HUNTER = { 3, 2 }, ROGUE = { 1, 5 }, PRIEST = { 1, 5 }, SHAMAN = { 3, 2 },
    MAGE = { 1, 5 }, WARLOCK = { 1, 5 }, DRUID = { 4, 6 } }
  for class, ids in pairs(want) do
    local races = ns.Content.heroRaces.stand[class]
    if not races then T.fail(class .. ": no replacement") end
    eq(races.Alliance .. " " .. races.Horde, ids[1] .. " " .. ids[2], class .. ": the rule's replacements")
  end
  for class in pairs(want) do
    eq(Skin.heroRace(class, 10, "Alliance"), nil, class .. ": an unknown race keeps the player")
    eq(Skin.heroRace(class, nil, "Alliance"), nil, class .. ": no race keeps the player")
  end
  eq(Skin.heroRace("HUNTER", 5, "Horde"), 2, "an Undead Hunter is an Orc")
  eq(Skin.heroRace("SHAMAN", 5, "Horde"), 2, "an Undead Shaman is an Orc")
  eq(Skin.heroRace("DRUID", 5, "Horde"), 6, "an Undead Druid is a Tauren")
  eq(Skin.heroRace("SHAMAN", 1, "Alliance"), 3, "a Human Shaman is a Dwarf")
  eq(Skin.heroRace("DRUID", 7, "Alliance"), 4, "a Gnome Druid is a Night Elf")
  eq(Skin.heroRace("PALADIN", 96, "Horde"), 5, "a Horde Skyborne Paladin is Undead")
  for _, class in ipairs({ "WARRIOR", "ROGUE", "MAGE" }) do
    eq(Skin.heroRace(class, 5, "Horde"), nil, class .. ": an Undead keeps the player")
  end
  for _, race in ipairs(RACES) do
    eq(Skin.heroRace("WARRIOR", race[1], race[2]), nil, "the Warrior of race " .. race[1] .. " never changes")
  end
  -- Unknown faction, faction nil, unknown class: the player's own.
  eq(Skin.heroRace("HUNTER", 5, nil), nil, "no faction")
  eq(Skin.heroRace("HUNTER", 5, "Neutral"), nil, "an unknown faction")
  eq(Skin.heroRace("TINKER", 5, "Horde"), nil, "an unknown class")
  eq(Skin.heroRace("HUNTER", 0 / 0, "Horde"), nil, "a race id that is NaN")
end)

-- The race id the hero's unit was loaded as, every call in order: nil
-- for a call without it.
local function loadedRaces(c)
  local out = {}
  for _, f in ipairs(c.frames) do
    if f.kind == "ModelScene" then
      for _, e in ipairs(f.log) do
        if e[1] == "SetModelByUnit" then
          local arg = e[8]
          out[#out + 1] = arg == nil and "own" or tostring(arg)
        end
      end
    end
  end
  return table.concat(out, " ")
end

-- A hero of class for a player of race id and faction, rendered until it
-- shows or gives up.
local function raced(class, id, faction, before)
  local bns, c = heroed(nil, nil, function(cl)
    cl.raceID, cl.faction = id, faction
    if before then before(cl) end
  end, ns.Content)
  local w = run(class)
  local shown = untilShown(bns, c, w, outfit(bns, c, class))
  return bns, c, shown
end

test("hero: an Undead Hunter loads as an Orc and a Human Mage as themself, the race the unit's seventh argument", function()
  local _, c, shown = raced("HUNTER", 5, "Horde")
  check(shown, "the Orc Hunter shows")
  eq(loadedRaces(c), "2", "loaded as an Orc")
  local bns, c2, shown2 = raced("MAGE", 5, "Horde")
  check(shown2, "the Undead Mage shows")
  eq(loadedRaces(c2), "own", "loaded as the player")
  local _, _, a = hero(bns, c2)
  eq(#a.last.SetModelByUnit, 6, "with the six arguments of before")
  local _, c3, shown3 = raced("DRUID", 5, "Horde")
  check(shown3, "the Tauren Druid shows")
  eq(loadedRaces(c3), "6", "loaded as a Tauren")
end)

test("hero: a race, a faction or an id the client does not give shows the player's own character", function()
  for _, case in ipairs({
    { "no race id", nil, "Horde" }, { "an unknown race id", 10, "Horde" }, { "no faction", 5, nil },
    { "an unknown faction", 5, "Neutral" },
  }) do
    local _, c, shown = raced("HUNTER", case[2], case[3])
    check(shown, case[1] .. ": the hero shows")
    eq(loadedRaces(c), "own", case[1] .. ": the player's own")
  end
  local _, c, shown = raced("HUNTER", 5, "Horde", function(cl) cl.env.UnitRace = nil end)
  check(shown, "no UnitRace: the hero shows")
  eq(loadedRaces(c), "own", "no UnitRace: the player's own")
end)

test("hero: a client that refuses the race argument shows the player's own character, never no hero", function()
  local bns, c, shown = raced("HUNTER", 5, "Horde", function(cl) cl.raceArgRaises = true end)
  check(shown, "the hero shows")
  eq(loadedRaces(c), "2 own", "the race asked, then the player's own")
  local _, _, a = hero(bns, c)
  eq(#a.last.SetModelByUnit, 6, "the last load has the six arguments")
  eq(status(bns), "shown 0", "no failure")
end)

test("hero: /kk class dresses the hero again and changes its race with the class", function()
  local c, ans = foreverAddon()
  c.raceID, c.faction = 5, "Horde"
  for _, case in ipairs({ { "HUNTER", "2" }, { "MAGE", "own" }, { "DRUID", "6" }, { "WARRIOR", "own" } }) do
    check(ans.Main.setClass(case[1]), case[1] .. " chosen")
    ans.Main.newRun()
    for _ = 1, 100 do c.frame(STEP) end
    eq(ans.Skin.heroStatus(), "shown", case[1] .. " shown")
    local seen = loadedRaces(c)
    eq(seen:match("%S+$"), case[2], case[1] .. ": the race it loaded as, of " .. seen)
    ans.Main.abandon()
  end
end, nil, 0.6)

---------------------------------------------------------------------------
-- Outfits (Content/Outfits.lua, UI/Outfit.lua). Intent (docs/design.md,
-- "Tower skins"): a skin is an outfit the hero wears in place of the
-- keystone's, one of its own per class and one per armour type; each
-- unlocks with an achievement (a class's Adept, at a win at keystone +5
-- with it; an armour type's Veteran, at a win at +7 with a class of that
-- type), and the player chooses one per class in run setup.

local function outfitOf(key)
  for _, o in ipairs(ns.Content.outfits) do
    if o.key == key then return o end
  end
  error("no outfit " .. key, 2)
end

-- A Forever board on the real content whose classes have the bests of
-- bests (0 for any other) and the Endless waves of waves, saved as
-- Achievements.noteEndless saves them, with the achievements they reach
-- earned, and the saved outfit choices of chosen; before runs as
-- heroed's does.
local function outfitted(bests, chosen, before, waves)
  local classes = {}
  for class, best in pairs(bests) do classes[class] = { best = best } end
  return heroed(nil, nil, before, ns.Content, {
    Main = { best = function(class) return bests[class] or 0 end },
    db = { settings = { outfits = chosen }, profile = { classes = classes }, achievements = {},
      endlessWaves = waves or {} },
  })
end

-- A win that raises class's best to best on outfitted's board, and the
-- achievements it reaches earned, as Main.onProgress earns them.
local function won(bns, class, best)
  bns.db.profile.classes[class] = { best = best }
  bns.Achievements.update()
end

test("outfit: twenty-two outfits, one of its own per class in each faction's version, one per armour type and each class's dungeon set 2, each piece in a slot the hero dresses", function()
  local Content, Skin = ns.Content, heroed().Skin
  local slot = {}
  for _, s in ipairs(Skin.SLOTS) do slot[s] = true end
  local function pieces(what, p)
    local n = 0
    for s, id in pairs(p) do
      check(slot[s], what .. ": " .. tostring(s) .. ", a slot the hero dresses")
      check(type(id) == "number" and id > 0 and id == math.floor(id), what .. ": an item id in " .. tostring(s))
      n = n + 1
    end
    check(n > 0, what .. ": a piece at least")
  end
  local own, set2, shared, keys, types = {}, {}, {}, {}, {}
  for _, o in ipairs(Content.outfits) do
    check(type(o.key) == "string" and not keys[o.key], tostring(o.key) .. ": a key of its own")
    keys[o.key] = true
    if o.class and o.pieces then
      check(o.armour == nil and o.faction == nil, o.key .. ": a class's dungeon set 2, one version")
      check(not set2[o.class], o.key .. ": its class's only one")
      set2[o.class] = true
      local n = 0
      for _ in pairs(o.pieces) do n = n + 1 end
      eq(n, #Skin.SLOTS, o.key .. ": a piece in every armour slot the hero dresses")
      pieces(o.key, o.pieces)
    elseif o.class then
      check(o.armour == nil, o.key .. ": a class outfit, its pieces by faction")
      check(not own[o.class], o.key .. ": its class's only one")
      own[o.class] = true
      local versions = {}
      for faction, p in pairs(o.faction) do
        versions[#versions + 1] = faction
        pieces(o.key .. " " .. faction, p)
      end
      table.sort(versions)
      eq(table.concat(versions, " "), "Alliance Horde", o.key .. ": a version for each faction")
    else
      check(o.armour and o.faction == nil and o.pieces, o.key .. ": a shared outfit, one version")
      check(not shared[o.armour], o.key .. ": its armour type's only one")
      shared[o.armour] = true
      types[#types + 1] = o.armour
      pieces(o.key, o.pieces)
    end
  end
  eq(#Content.outfits, 22, "twenty-two outfits")
  table.sort(types)
  eq(table.concat(types, " "), "CLOTH LEATHER MAIL PLATE", "one per armour type")
  for _, class in ipairs(Content.classes) do
    check(own[class], class .. ": an outfit of its own")
    check(set2[class], class .. ": its dungeon set 2")
    check(shared[Content.classArmour[class]], class .. ": a shared outfit of its armour type")
  end
end)

test("outfit: a class outfit unlocks with its Adept achievement, at a win at +5 with its class; a shared one with its Veteran, at +7 with a class of its armour type, never another's", function()
  local bns = outfitted({})
  local O = bns.Outfit
  local warrior, paladin, plate, cloth = outfitOf("WARRIOR"), outfitOf("PALADIN"), outfitOf("PLATE"), outfitOf("CLOTH")
  check(not O.unlocked(warrior) and not O.unlocked(plate), "no win: locked")
  won(bns, "WARRIOR", 4)
  check(not O.unlocked(warrior), "the Warrior at +4: its outfit locked")
  won(bns, "WARRIOR", 5)
  check(O.unlocked(warrior), "the Warrior at +5: its outfit unlocked")
  check(not O.unlocked(paladin), "the Warrior's win unlocks no Paladin outfit")
  won(bns, "WARRIOR", 6)
  won(bns, "MAGE", 9)
  check(not O.unlocked(plate), "the Warrior at +6, the Mage at +9: plate still locked")
  check(O.unlocked(cloth), "the Mage at +9: cloth unlocked")
  won(bns, "PALADIN", 7)
  check(O.unlocked(plate), "the Paladin at +7: plate unlocked")
  check(O.unlocked(paladin), "the Paladin at +7: its own outfit too")
end)

test("outfit: a saved choice dresses only an outfit the class may wear and has unlocked; anything else, the keystone's", function()
  local chosen = {}
  local bns = outfitted({ WARRIOR = 6, MAGE = 9 }, chosen)
  local O = bns.Outfit
  local function worn() local o = O.chosen("WARRIOR") return o and o.key or "keystone" end
  eq(worn(), "keystone", "nothing chosen")
  chosen.WARRIOR = "WARRIOR"
  eq(worn(), "WARRIOR", "its own, unlocked at +6")
  chosen.WARRIOR = "PLATE"
  eq(worn(), "keystone", "plate, still locked at +6")
  won(bns, "WARRIOR", 7)
  eq(worn(), "PLATE", "plate once the Warrior wins +7: the saved key kept meanwhile")
  for _, key in ipairs({ "MAGE", "CLOTH", "NO_SUCH", 5 }) do
    chosen.WARRIOR = key
    eq(worn(), "keystone", tostring(key) .. ": not the Warrior's to wear")
  end
  check(not O.choose("WARRIOR", outfitOf("MAGE")), "the Mage's outfit refused for the Warrior")
  eq(chosen.WARRIOR, 5, "the refusal saves nothing")
  check(O.choose("WARRIOR", outfitOf("PLATE")), "plate taken")
  eq(chosen.WARRIOR, "PLATE", "plate saved")
  check(O.choose("WARRIOR", nil), "the keystone's taken")
  eq(chosen.WARRIOR, nil, "the keystone's saves no key")
  local _, ans = foreverAddon()
  eq(ans.initDB({ settings = { outfits = "WARRIOR" } }).settings.outfits, nil, "saved outfits that are no table read as none")
  eq(ans.initDB({ settings = { outfits = { MAGE = "CLOTH" } } }).settings.outfits.MAGE, "CLOTH", "a table kept")
end)

test("outfit: an outfit's pieces dress every armour slot in their place, over the set and tier 1, bare where it has none, the weapon still the keystone's", function()
  local Skin = heroed().Skin
  local h = SKINS.ROGUE.hero
  local wear = { feet = 2003, chest = 2002, head = 2001 }
  local all = { feet = true, hands = true, legs = true, shoulder = true, chest = true, head = true }
  eq(outfitList(Skin, h, 0, wear), "2003@8 2002@5 2001@1 901@16/MAINHANDSLOT 902@17/SECONDARYHANDSLOT",
    "0: the outfit, the plain weapons")
  eq(outfitList(Skin, h, 9, wear), "2003@8 2002@5 2001@1 903@16/MAINHANDSLOT 904@17/SECONDARYHANDSLOT",
    "9: the outfit, the prestige weapons")
  eq(outfitList(Skin, h, 15, wear, all), "2003@8 2002@5 2001@1 903@16/MAINHANDSLOT 904@17/SECONDARYHANDSLOT",
    "the whole tier 1 unlocked: the outfit still, no tier 1 piece")
end)

test("outfit: the hero wears the chosen outfit in its faction's version with the keystone's weapon, whole, and dresses again when the choice changes", function()
  local h = ns.Content.skins.WARRIOR.hero
  for _, faction in ipairs({ "Alliance", "Horde" }) do
    local bns, c = outfitted({ WARRIOR = 9 }, { WARRIOR = "WARRIOR" }, function(c0) c0.faction = faction end)
    local wear = outfitOf("WARRIOR").faction[faction]
    local worn = c.outfitWorn(bns.Skin, h, 9, wear)
    eq(T.fp(worn), T.fp({ [1] = wear.head, [3] = wear.shoulder, [5] = wear.chest, [10] = wear.hands, [7] = wear.legs,
      [8] = wear.feet, [16] = h.prestige.main }), faction .. ": the six pieces and the prestige weapon")
    local w = run("WARRIOR")
    check(untilShown(bns, c, w, worn), faction .. ": shown")
    local _, _, a = hero(bns, c)
    eq(T.fp(a.worn), T.fp(worn), faction .. ": wearing the outfit")
    check(bns.Outfit.choose("WARRIOR", nil), faction .. ": the keystone's chosen")
    local keystone = c.outfitWorn(bns.Skin, h, 9)
    play(bns, c, w, 1, keystone, faction .. " after the choice")
    check(not heroShows(bns, c), faction .. ": the next render drops the hero")
    check(untilShown(bns, c, w, keystone), faction .. ": shown again")
    eq(T.fp(a.worn), T.fp(keystone), faction .. ": wearing the keystone's outfit")
  end
end)

test("outfit: every outfit shows whole on each class that may wear it, in each of its versions", function()
  local armour = ns.Content.classArmour
  for _, class in ipairs(ns.Content.classes) do
    for _, o in ipairs(ns.Content.outfits) do
      if o.class == class or (o.armour and o.armour == armour[class]) then
        for faction, wear in pairs(o.faction or { Alliance = o.pieces }) do
          local what = class .. " in " .. o.key .. " (" .. faction .. ")"
          local bns, c = outfitted({ [class] = 7 }, { [class] = o.key }, function(c0) c0.faction = faction end,
            { [class] = { [7] = 30 } })
          local worn = c.outfitWorn(bns.Skin, ns.Content.skins[class].hero, 7, wear)
          check(untilShown(bns, c, run(class), worn), what .. ": shown")
          local _, _, a = hero(bns, c)
          eq(T.fp(a.worn), T.fp(worn), what .. ": wearing it")
        end
      end
    end
  end
end, nil, 2)

-- How many outfits an end screen's text names.
local function outfitLines(text)
  local n = 0
  for _ in text:gmatch("Outfit unlocked") do n = n + 1 end
  return n
end

test("outfit: a win that unlocks an outfit names it on the end screen under its achievement, in the player's faction's version", function()
  local c, ans = foreverAddon()
  local hint = ans.Main.endHint(winAt(c, ans, "WARRIOR", 5, 4))
  check(hint:find("Achievement earned: Warrior Adept\nOutfit unlocked: Field Marshal's Battlegear", 1, true), hint)
  eq(outfitLines(hint), 1, "+5: the Warrior's own")
  hint = ans.Main.endHint(winAt(c, ans, "WARRIOR", 7, 6))
  check(hint:find("Achievement earned: Plate Veteran\nOutfit unlocked: Deathbone Guardian", 1, true), hint)
  eq(outfitLines(hint), 1, "+7: plate")
  eq(outfitLines(ans.Main.endHint(winAt(c, ans, "WARRIOR", 8, 7))), 0, "+8: nothing new")
  c.faction = "Horde"
  hint = ans.Main.endHint(winAt(c, ans, "PALADIN", 7, 4))
  check(hint:find("Outfit unlocked: Warlord's Aegis", 1, true), hint)
  eq(outfitLines(hint), 1, "the Paladin from +4 to +7: its own, plate already unlocked by the Warrior")
  hint = ans.Main.endHint(winAt(c, ans, "MAGE", 9, 4))
  check(hint:find("Outfit unlocked: Warlord's Regalia", 1, true) and hint:find("Outfit unlocked: Necropile Raiment", 1, true),
    hint)
  eq(outfitLines(hint), 2, "the Mage from +4 to +9: its own and cloth")
  ans.Main.restart()
  eq(#ans.Main.runAchievements, 0, "a new run starts with none")

  local e = T.client()
  local ens = e.start()
  e.slash("/kk")
  hint = ens.Main.endHint(winAt(e, ens, "WARRIOR", 5, 4))
  check(hint:find("Achievement earned: Warrior Adept", 1, true), "Classic Era: the achievement, " .. hint)
  eq(outfitLines(hint), 0, "Classic Era: no outfit line")
end, nil, 1)

test("outfit: run setup's outfit line offers the keystone's and each unlocked outfit in turn, keeps a choice per class, and its tooltip names the achievement that unlocks each", function()
  local c, ans = foreverAddon()
  local P = ans.Sim.Progress
  local setup = ans.Panels.frames.setup
  check(ans.Main.setClass("WARRIOR"), "the Warrior chosen")
  eq(setup.outfit:GetText(), "Outfit: Keystone outfit", "nothing unlocked")
  check(not setup.prevOutfit.enabled and not setup.nextOutfit.enabled, "nothing else to choose: the arrows off")
  c.hover(setup.outfitHover)
  eq(c.tooltip.title, "Outfit", "the tooltip's title")
  eq(table.concat(c.tooltip.lines, " | ", 2), "Keystone outfit: a piece for each keystone won | "
    .. "Field Marshal's Battlegear: win keystone +5 with the Warrior (Warrior Adept) | "
    .. "Deathbone Guardian: win keystone +7 with a Warrior or Paladin (Plate Veteran) | "
    .. "Battlegear of Heroism: reach Endless wave 30 with the Warrior (Warrior Survivor)",
    "each outfit and the achievement that unlocks it")
  -- A best raised as a win raises it, its achievements earned.
  local function reach(class, best)
    P.class(ans.db.profile, class).best = best
    ans.Achievements.update()
    ans.Window.refresh()
  end
  reach("WARRIOR", 5)
  c.click(setup.nextOutfit)
  eq(setup.outfit:GetText(), "Outfit: Field Marshal's Battlegear", "+5: the Warrior's own")
  eq(ans.db.settings.outfits.WARRIOR, "WARRIOR", "saved")
  c.click(setup.nextOutfit)
  eq(setup.outfit:GetText(), "Outfit: Keystone outfit", "the only other: back to the keystone's")
  eq(ans.db.settings.outfits.WARRIOR, nil, "the keystone's: no key")
  reach("PALADIN", 7)
  c.click(setup.prevOutfit)
  eq(setup.outfit:GetText(), "Outfit: Deathbone Guardian", "back from the keystone's: the last, plate")
  c.hover(setup.outfitHover)
  eq(c.tooltip.lines[3], "Field Marshal's Battlegear: unlocked", "an unlocked outfit")
  eq(c.tooltip.lines[4], "Deathbone Guardian: unlocked", "plate, by the Paladin's win")
  check(ans.Main.setClass("MAGE"), "the Mage chosen")
  eq(setup.outfit:GetText(), "Outfit: Keystone outfit", "the Mage's own choice")
  reach("MAGE", 5)
  c.click(setup.nextOutfit)
  eq(setup.outfit:GetText(), "Outfit: Field Marshal's Regalia", "the Mage's own, at +5")
  check(ans.Main.setClass("WARRIOR"), "the Warrior again")
  eq(setup.outfit:GetText(), "Outfit: Deathbone Guardian", "the Warrior's choice kept")
  eq(ans.db.settings.outfits.MAGE, "MAGE", "each class's choice saved apart")
  c.faction = "Horde"
  c.click(setup.prevOutfit)
  eq(setup.outfit:GetText(), "Outfit: Warlord's Battlegear", "a Horde player's name for it")

  local e = T.client()
  local ens = e.start()
  e.slash("/kk")
  eq(ens.Panels.frames.setup.outfit, nil, "Classic Era: no outfit line")
  check(not ens.Outfit.choose("WARRIOR", nil), "Classic Era: nothing to choose")
end, nil, 1)

test("outfit: run setup's outfit line holds the longest outfit name between its arrows, inside the panel at any window size, and the lines under it keep their room", function()
  local c, ans = foreverAddon()
  local p = ans.Panels.frames.setup
  local longest = ""
  for _, o in ipairs(ans.Content.outfits) do
    for _, faction in ipairs({ "Alliance", "Horde" }) do
      local name = ans.Outfit.name(o, faction)
      if #name > #longest then longest = name end
    end
  end
  local text = string.format(ans.L.OUTFIT_FMT, longest)
  for _, size in ipairs({ { 1000, 1000 }, { 100, 100 } }) do
    ans.Panels.layout(size[1], size[2])
    local what = size[1] .. ": "
    local s = p:GetEffectiveScale()
    -- The client's default font runs about 5 units a character at 10 px.
    local width = #text * 5 * p.outfit.lineHeight / 10 * s
    local ol, _, ow = c.rect(p.outfit)
    check(width <= ow + 1e-6, ("%s%q, about %.1f px, inside the line's %.1f"):format(what, text, width, ow))
    local pl, _, pw = c.rect(p)
    local al, _, aw = c.rect(p.prevOutfit)
    local bl, _, bw = c.rect(p.nextOutfit)
    check(al >= pl - 1e-6 and al + aw <= ol + 1e-6, what .. "the left arrow between the panel's side and the line")
    check(bl >= ol + ow - 1e-6 and bl + bw <= pl + pw + 1e-6, what .. "the right arrow between the line and the panel's side")
  end
  -- The room from the hint's top to the panel's bottom, as on Classic Era
  -- where no outfit line shows. The mock draws a line of text with no
  -- height, so the outfit line's own height is its font's size.
  local function room(cc, ns)
    ns.Panels.layout(1000, 1000)
    local setup = ns.Panels.frames.setup
    local _, pb = cc.rect(setup)
    local _, hb = cc.rect(setup.hint)
    return hb - pb
  end
  local e = T.client()
  local ens = e.start()
  -- Classic Era shows fewer section tiles (no Options); sections standing
  -- in for those keep both grids at the same rows, which then move
  -- neither room.
  for i = #ens.Menu.visible() + 1, #ans.Menu.visible() do
    ens.Menu.register({ id = "in-place-" .. i, order = 100 + i, label = "OPTIONS", icon = 134063,
      build = function() end, refresh = function() end })
  end
  e.slash("/kk")
  eq(#ens.Menu.visible(), #ans.Menu.visible(), "as many tiles on both")
  local _, lineHeight = ans.Panels.frames.setup.outfit:GetFont()
  eq(("%.1f"):format(room(c, ans) - lineHeight), ("%.1f"):format(room(e, ens)), "the room under the hint, with the outfit line and without")
end)

-- The spell visuals on the hero, asked for on 2026-12-22: "possible de
-- mettre le visuel des speel quand ils sont caster?". Kits are Forever
-- 71619's cast kits (Content/SpellKits.lua).
local WHIRLWIND_ID, WHIRLWIND_KIT = 1021, 369
local CLEAVE_ID = 1041
-- The Paladin has a kit with a sound and one without.
local EXORCISM_ID, HAMMER_ID, HAMMER_KIT = 2042, 2080, 6409
local HEROIC_ID = 1001

-- A Warrior's hero, or class's, shown on the real content, the spell-sound mute off
-- (saved data read, setting false) unless muted.
local function kitHero(muted, driver, class)
  class = class or "WARRIOR"
  local bns, c = heroed(nil, nil, nil, ns.Content, {
    state = { savedUnread = false }, db = { settings = { spellSoundMuted = muted == true } }, Driver = driver,
  })
  local w = run(class)
  local worn = outfit(bns, c, class)
  check(untilShown(bns, c, w, worn), class .. "'s hero shows")
  local _, scene, actor = hero(bns, c)
  return bns, c, w, worn, scene, actor
end

local function fire(bns, c, w, ability)
  c.time = c.time + 1
  bns.Board.onEvent("shot", w.ent.id[w.towerSlot], nil, nil, nil, ability)
end

-- The kit calls the actor took, in order: "0" for a clear, "id/true" for
-- a kit played once.
local function kits(log)
  local out = {}
  for _, e in ipairs(log) do
    if e[1] == "SetSpellVisualKit" then out[#out + 1] = tostring(e[2]) .. (e[3] and "/" .. tostring(e[3]) or "") end
  end
  return table.concat(out, " ")
end

test("hero kits: the ability the gesture picks plays its own cast kit once on the hero, after clearing the last", function()
  local bns, c, w, worn, scene, actor = kitHero()
  fire(bns, c, w, CLEAVE_ID)
  play(bns, c, w, 1, worn)
  eq(kits(scene.log), "0 366/true", "Cleave: its kit, once")
  eq(anims(scene.log), "18", "the gesture plays beside it")
  fire(bns, c, w, WHIRLWIND_ID)
  play(bns, c, w, 1, worn)
  eq(kits(scene.log), "0 366/true 0 369/true", "the next cast replaces it: one kit at a time")
end)

-- Each pair is fired in both orders, by ability id; the first is the rarer.
test("hero kits: the rarest ability of a render gives the kit", function()
  local cases = {
    ROGUE = {
      { 4003, 4026, 399, "Eviscerate, which spends combo points, over Fan of Knives' two seconds" },
      { 4042, 4026, 547, "Riposte, triggered, over Fan of Knives" },
      { 4061, 4003, 253, "Backstab's four seconds over Eviscerate" },
    },
    PALADIN = {
      { 2064, 2060, 753, "Retribution Aura, triggered, over Consecration's second" },
    },
    WARRIOR = {
      { 1014, 1045, 394, "Execute's cooldown over the Sweeping Strikes that follow each blow" },
      { 1016, 1014, 44, "Charge's ten seconds over Execute" },
    },
  }
  for class, rows in pairs(cases) do
    local bns, c, w, worn, scene = kitHero(false, nil, class)
    local tower = w.ent.id[w.towerSlot]
    local want = ""
    for _, case in ipairs(rows) do
      for turn = 1, 2 do
        c.time = c.time + 1
        bns.Board.onEvent("shot", tower, nil, nil, nil, case[turn])
        bns.Board.onEvent("shot", tower, nil, nil, nil, case[3 - turn])
        play(bns, c, w, 1, worn)
        want = want .. (want == "" and "" or " ") .. "0 " .. case[3] .. "/true"
        eq(kits(scene.log), want, class .. ": " .. case[4] .. ", fired " .. (turn == 1 and "first" or "last"))
      end
    end
  end
end)

test("hero kits: a buff, the base attack and an ability with no kit play none", function()
  local bns, c, w, worn, scene = kitHero()
  local buff
  for a = 1, w.spec.abilityN do
    if w.spec.abilities[a].act == Sim.Defs.ACT_BUFF then buff = w.spec.abilities[a].id break end
  end
  check(buff, "the Warrior has a buff")
  for _, id in ipairs({ buff, HEROIC_ID }) do
    fire(bns, c, w, id)
    play(bns, c, w, 1, worn)
  end
  eq(kits(scene.log), "", "no kit call at all")
  -- Every ability of every class the table names is a real one that is no buff.
  for class, byAbility in pairs(ns.Content.spellKit) do
    local set = ns.Content.sets[class]
    local byId = {}
    for _, a in ipairs(set.abilities) do byId[a.id] = a end
    for id, kit in pairs(byAbility) do
      check(byId[id] and byId[id].act ~= Sim.Defs.ACT_BUFF, class .. " " .. id .. ": an ability that is no buff")
      check(id ~= set.tower.abilities[1], class .. " " .. id .. ": not the base attack")
      check(type(kit) == "number" and kit > 0, class .. " " .. id .. ": a kit")
    end
  end
end)

test("hero kits: a kit is cleared after its time, and not before", function()
  local bns, c, w, worn, scene = kitHero()
  fire(bns, c, w, CLEAVE_ID)
  play(bns, c, w, 1, worn)
  c.time = c.time + bns.Skin.KIT_SECONDS - 0.5
  play(bns, c, w, 1, worn)
  eq(kits(scene.log), "0 366/true", "still playing")
  check(bns.Skin.settling(), "the gesture is over, and the kit still asks for renders")
  c.time = c.time + 1
  play(bns, c, w, 1, worn)
  eq(kits(scene.log), "0 366/true 0", "cleared")
  check(not bns.Skin.settling(), "nothing left to render for")
  play(bns, c, w, 5, worn)
  eq(kits(scene.log), "0 366/true 0", "cleared once")
end)

test("hero kits: a later base attack leaves the kit playing until its time", function()
  local bns, c, w, worn, scene = kitHero()
  fire(bns, c, w, CLEAVE_ID)
  play(bns, c, w, 1, worn)
  c.time = c.time + 1
  bns.Board.onEvent("shot", w.ent.id[w.towerSlot], nil, nil, nil, HEROIC_ID)
  play(bns, c, w, 1, worn)
  eq(anims(scene.log), "18 18", "the base attack gestures")
  eq(kits(scene.log), "0 366/true", "and the kit plays on")
  c.time = c.time + bns.Skin.KIT_SECONDS
  play(bns, c, w, 1, worn)
  eq(kits(scene.log), "0 366/true 0", "until its time")
end)

-- Asked for after a look in game on 2026-12-23: "pour le warrior le spell
-- whirlwind, possible de le faire un peu plus vite?".
test("hero kits: Whirlwind's kit ends with its swing, after one second", function()
  local bns, c, w, worn, scene = kitHero()
  fire(bns, c, w, WHIRLWIND_ID)
  play(bns, c, w, 1, worn)
  c.time = c.time + 0.8
  play(bns, c, w, 1, worn)
  eq(kits(scene.log), "0 369/true", "still turning at 0.8 s")
  c.time = c.time + 0.3
  play(bns, c, w, 1, worn)
  eq(kits(scene.log), "0 369/true 0", "cleared by 1.1 s")
end)

-- A kit that draws nothing would clear the one the hero shows.
test("hero kits: Hunter's Mark leaves a trap's visual playing", function()
  local bns, c, w, worn, scene = kitHero(false, nil, "HUNTER")
  fire(bns, c, w, 3064)
  play(bns, c, w, 1, worn)
  c.time = c.time + 0.5
  bns.Board.onEvent("shot", w.ent.id[w.towerSlot], nil, nil, nil, 3053)
  play(bns, c, w, 1, worn)
  eq(kits(scene.log), "0 202/true", "the frost plays on")
end)

-- The next look, the same day: Fan of Knives covered too much of the board.
test("hero kits: Fan of Knives' kit ends after a quarter of a second", function()
  local bns, c, w, worn, scene = kitHero(false, nil, "ROGUE")
  fire(bns, c, w, 4026)
  play(bns, c, w, 1, worn)
  c.time = c.time + 0.1
  play(bns, c, w, 1, worn)
  eq(kits(scene.log), "0 11409/true", "the knives fly at 0.1 s")
  c.time = c.time + 0.2
  play(bns, c, w, 1, worn)
  eq(kits(scene.log), "0 11409/true 0", "cleared by 0.3 s")
end)

-- Asked for after a look in game on 2026-12-23: Mind Flay's own burst was
-- too flashy.
test("hero kits: Mind Flay plays Shadow Word: Pain's glow, not its own burst", function()
  local bns, c, w, worn, scene = kitHero(false, nil, "PRIEST")
  fire(bns, c, w, 5060)
  play(bns, c, w, 1, worn)
  eq(kits(scene.log), "0 218/true", "the shadow glow in the hands")
end)

-- An earlier look: "Le hunter, je ne vois pas d'animation pour les trap".
test("hero kits: a Hunter's traps play a fire or frost cast, not their own empty kit", function()
  local bns, c, w, worn, scene = kitHero(false, nil, "HUNTER")
  for _, id in ipairs({ 3060, 3062, 3064 }) do
    fire(bns, c, w, id)
    play(bns, c, w, 1, worn)
  end
  eq(kits(scene.log), "0 38/true 0 38/true 0 202/true", "Explosive and Immolation in fire, Freezing in frost")
end)

test("hero kits: a cast that lands while the last gesture still plays shows its kit", function()
  local bns, c, w, worn, scene = kitHero()
  c.time = c.time + 1
  bns.Board.onEvent("shot", w.ent.id[w.towerSlot], nil, nil, nil, HEROIC_ID)
  play(bns, c, w, 1, worn)
  eq(anims(scene.log), "18", "the base attack gestures")
  c.time = c.time + 0.5
  bns.Board.onEvent("shot", w.ent.id[w.towerSlot], nil, nil, nil, WHIRLWIND_ID)
  play(bns, c, w, 1, worn)
  eq(anims(scene.log), "18", "no second gesture: the first still has its time")
  eq(kits(scene.log), "0 369/true", "Whirlwind's kit plays all the same")
end)

test("hero kits: a pause, a reset, a hidden board and a new world clear the kit at once", function()
  local paused = false
  local driver = { isPaused = function() return paused end }
  local function playing()
    local bns, c, w, worn, scene = kitHero(false, driver)
    fire(bns, c, w, WHIRLWIND_ID)
    play(bns, c, w, 1, worn)
    eq(kits(scene.log), "0 369/true", "a kit plays")
    return bns, c, w, worn, scene
  end

  local bns, c, w, worn, scene = playing()
  paused = true
  play(bns, c, w, 1, worn)
  eq(kits(scene.log), "0 369/true 0", "the pause clears it")
  paused = false
  play(bns, c, w, 3, worn)
  eq(kits(scene.log), "0 369/true 0", "resuming replays nothing")

  bns, c, w, worn, scene = playing()
  bns.Skin.reset()
  eq(kits(scene.log), "0 369/true 0", "the reset clears it")
  check(not bns.Skin.settling(), "and nothing plays")

  bns, c, w, worn, scene = playing()
  bns.Board.frame:Hide()
  eq(kits(scene.log), "0 369/true 0", "the hidden board clears it")

  bns, c, w, worn, scene = playing()
  play(bns, c, run("WARRIOR", 9), 1, worn)
  eq(kits(scene.log), "0 369/true 0", "a new world clears it")
end)

-- Asked for after a look in game on 2026-12-23, where the effect still met
-- the edge of a scene three times the body: "si tu garde le meme frame, mais
-- que tu réduit la grosseur de l'animation sa serait parfait".
test("hero kits: a kit's particles draw at half size while it plays, and their own size after", function()
  local bns, c, w, worn, scene, actor = kitHero()
  local function calls()
    local out = {}
    for _, e in ipairs(scene.log) do
      if e[1] == "SetSpellVisualKit" then
        out[#out + 1] = "kit " .. tostring(e[2])
      elseif e[1] == "SetParticleOverrideScale" then
        out[#out + 1] = "scale " .. tostring(e[2])
      end
    end
    return table.concat(out, ", ")
  end
  fire(bns, c, w, WHIRLWIND_ID)
  play(bns, c, w, 1, worn)
  eq(calls(), "kit 0, scale 0.5, kit 369", "half size before the kit starts")
  c.time = c.time + bns.Skin.KIT_SECONDS
  play(bns, c, w, 1, worn)
  eq(calls(), "kit 0, scale 0.5, kit 369, kit 0, scale nil", "lifted when the kit clears")

  -- A client that refuses nil gets their own size, 1.
  bns, c, w, worn, scene, actor = kitHero()
  local scales = {}
  rawset(actor, "SetParticleOverrideScale", function(_, v)
    if v == nil then error("bad argument", 2) end
    scales[#scales + 1] = v
  end)
  fire(bns, c, w, WHIRLWIND_ID)
  play(bns, c, w, 1, worn)
  bns.Board.frame:Hide()
  eq(table.concat(scales, " "), "0.5 1", "half size, then 1 when nil is refused")

  -- A client without the call still plays the kit.
  bns, c, w, worn, scene, actor = kitHero()
  rawset(actor, "SetParticleOverrideScale", false)
  fire(bns, c, w, WHIRLWIND_ID)
  play(bns, c, w, 1, worn)
  eq(kits(scene.log), "0 369/true", "the kit plays at its own size")
end)

test("hero kits: a client without the call or one that raises on it plays none and the gesture goes on", function()
  local bns, c, w, worn, scene, actor = kitHero()
  rawset(actor, "SetSpellVisualKit", false)
  fire(bns, c, w, WHIRLWIND_ID)
  play(bns, c, w, 1, worn)
  eq(anims(scene.log), "18", "the gesture plays")
  eq(kits(scene.log), "", "no kit asked of an actor without it")
  c.time = c.time + 5
  play(bns, c, w, 3, worn)

  bns, c, w, worn, scene, actor = kitHero()
  local raised = 0
  rawset(actor, "SetSpellVisualKit", function() raised = raised + 1 error("SetSpellVisualKit failed", 2) end)
  local errors = c.recordErrors()
  fire(bns, c, w, WHIRLWIND_ID)
  play(bns, c, w, 1, worn)
  eq(anims(scene.log), "18", "the gesture plays")
  eq(#errors, 0, "nothing raised out of the render")
  check(raised >= 1, "the call was tried")
  local before = raised
  c.time = c.time + 5
  play(bns, c, w, 3, worn)
  eq(raised, before, "and not cleared later")
  check(bns.Skin.shown(), "the hero still shows")
end)

test("hero kits: the spell-sound mute leaves out a kit that carries a sound and keeps one that does not", function()
  local bns, c, w, worn, scene = kitHero(true, nil, "PALADIN")
  fire(bns, c, w, EXORCISM_ID)
  play(bns, c, w, 1, worn)
  eq(kits(scene.log), "", "Exorcism's kit has a sound: not played while muted")
  eq(anims(scene.log), "53", "its gesture is")
  fire(bns, c, w, HAMMER_ID)
  play(bns, c, w, 1, worn)
  eq(kits(scene.log), "0 6409/true", "Hammer of Wrath's has none: played")

  bns, c, w, worn, scene = kitHero(false, nil, "PALADIN")
  fire(bns, c, w, EXORCISM_ID)
  play(bns, c, w, 1, worn)
  eq(kits(scene.log), "0 119/true", "unmuted: played")
  eq(bns.Skin.setSoundMuted(true), true, "muting")
  eq(kits(scene.log), "0 119/true 0", "muting stops a kit that has a sound at once")
  fire(bns, c, w, HAMMER_ID)
  play(bns, c, w, 1, worn)
  eq(kits(scene.log), "0 119/true 0 0 6409/true", "and a silent kit plays")
  eq(bns.Skin.setSoundMuted(true), true, "muting again")
  eq(kits(scene.log), "0 119/true 0 0 6409/true", "leaves a silent kit playing")
end)

test("hero kits: no entry uses a known precast kit, and every sound flag names a kit an ability plays", function()
  -- Kits whose sound loops (every precast kit of Forever 71619) are in no entry.
  local looping = { [30] = true, [194] = true, [114] = true, [124] = true, [184] = true }
  for class, byAbility in pairs(ns.Content.spellKit) do
    for id, kit in pairs(byAbility) do
      check(not looping[kit], class .. " " .. id .. ": kit " .. kit .. " is a precast kit")
    end
  end
  for kit in pairs(ns.Content.spellKitSound) do
    local used = false
    for _, byAbility in pairs(ns.Content.spellKit) do
      for _, k in pairs(byAbility) do used = used or k == kit end
    end
    check(used, "sound flag on kit " .. kit .. " that no ability plays")
  end
end)

test("hero kits: a form's creature display plays the kit too, and none shows on the hero", function()
  local bns, c = heroed(nil, nil, nil, ns.Content, {
    state = { savedUnread = false }, db = { settings = { spellSoundMuted = false } },
  })
  local w = run("DRUID")
  local worn = outfit(bns, c, "DRUID")
  check(untilShown(bns, c, w, worn), "the Druid's hero shows")
  T.own(w, CAT)
  Sim.step(w)
  play(bns, c, w, 3, worn)
  local d, actor = displayScene(bns, c)
  check(displayShown(bns, c), "the form shows")
  fire(bns, c, w, 9047)
  play(bns, c, w, 1, worn)
  eq(kits(d.log), "0 269/true", "Rake's kit on the form, once")
  eq(kits(select(2, hero(bns, c)).log), "", "none on the hero")
end)

test("hero kits: a stand-in display of a class with no display-level gesture still plays the kit", function()
  local bns, c = heroed(nil, nil, nil, ns.Content, {
    state = { savedUnread = false }, db = { settings = { spellSoundMuted = false } },
  })
  c.unitFails = true
  local w = run("WARRIOR")
  local d
  for _ = 1, 200 do
    play(bns, c, w, 1)
    d = displayScene(bns, c)
    if displayShown(bns, c) then break end
  end
  check(displayShown(bns, c), "the stand-in shows")
  fire(bns, c, w, WHIRLWIND_ID)
  play(bns, c, w, 1)
  eq(anims(d.log), "", "no gesture plays on it")
  eq(kits(d.log), "0 369/true", "Whirlwind's kit plays all the same")
end)

-- The visuals were asked for on Forever, and their kits are its own.
test("hero kits: on Classic Era the skin's display plays none, not even a kit without a sound", function()
  local c = T.client()
  local bns = { Content = ns.Content, Sim = Sim }
  for _, rel in ipairs({ "Compat/Client.lua", "Compat/Api.lua", "Compat/Model.lua", "Locales/enUS.lua",
    "UI/Board.lua", "UI/Impacts.lua", "UI/Hero.lua", "UI/Skin.lua", "UI/Outfit.lua" }) do
    c.load(rel, bns)
  end
  local board = bns.Board.create(c.UIParent)
  board:SetSize(500, 500)
  board:SetPoint("CENTER", c.UIParent, "CENTER", 0, 0)
  local w = run("PALADIN")
  play(bns, c, w, 10)
  eq(displayShown(bns, c), 14584, "the Paladin's display shows")
  check(not ns.Content.spellKitSound[HAMMER_KIT], "Hammer of Wrath's kit carries no sound, so no mute hides it")
  fire(bns, c, w, HAMMER_ID)
  play(bns, c, w, 1)
  eq(kits(displayScene(bns, c).log), "", "no kit")
end)

test("hero kits: a form over a hero that failed plays the kit, and a hidden board clears it", function()
  local bns, c = heroed(nil, nil, nil, ns.Content, {
    state = { savedUnread = false }, db = { settings = { spellSoundMuted = false } },
  })
  c.unitFails = true
  local w = run("DRUID")
  T.own(w, CAT)
  Sim.step(w)
  for _ = 1, 200 do
    play(bns, c, w, 1)
    if displayShown(bns, c) then break end
  end
  check(displayShown(bns, c), "the form shows")
  local d = displayScene(bns, c)
  fire(bns, c, w, 9047)
  play(bns, c, w, 1)
  eq(kits(d.log), "0 269/true", "the display's actor plays Rake's kit")
  bns.Board.frame:Hide()
  eq(kits(d.log), "0 269/true 0", "the hidden board clears it")
end)
