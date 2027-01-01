-- The hero's figure on the main menu (UI/MenuHero.lua), in the whole addon
-- on a mock client that reports itself as Forever. The intent is the
-- approved plan of 2026-12-31, after the request to show the character
-- with the class selection: the figure between the class line and the
-- outfit line, dressed as a run would dress it, never undressed, the
-- class's icon when it is late, and a window that opens taller on a small
-- screen so that the text keeps its size.

local T = ...
local test, eq, check = T.test, T.eq, T.check

local STEP = 0.05
local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }

local function near(a, b, what)
  check(math.abs(a - b) < 0.01, ("%s: %.3f, expected %.3f"):format(what, a, b))
end

-- The window open on the menu of an Undead player whose best with every
-- class is +7, on a screen of screenH units (1200 by default, where the
-- window opens 432 by 480). opts.classic: on Classic Era. opts.before(c)
-- runs before the window opens.
local function open(screenH, opts)
  opts = opts or {}
  screenH = screenH or 1200
  local c = T.client({ settings = true, screenW = screenH * 16 / 9, screenH = screenH })
  if not opts.classic then
    c.env.GetBuildInfo = function() return "1.60.1", "71542", "Dec 17 2026", 16001 end
    c.env.issecretvalue = function() return false end
  end
  c.faction, c.race, c.raceID = "Horde", "Scourge", 5
  c.seedRandom(3)
  local ns = c.start()
  for _, class in ipairs(CLASSES) do
    local record = ns.Sim.Progress.class(ns.db.profile, class)
    record.best, record.unlocked = 7, 8
  end
  -- The tier 1 pieces those wins earn.
  ns.Achievements.update()
  ns.db.settings.class = "ROGUE"
  c.fitOutfits(ns.Skin, ns.Content.skins, ns.Content.outfits)
  if opts.before then opts.before(c, ns) end
  c.slash("/kk")
  return c, ns, ns.Panels.frames.setup
end

-- The menu figure's actor: the unit's actor that is not on the board.
local function actor(c, ns)
  for _, a in ipairs(c.unitActors) do
    if a.scene.parent.parent ~= ns.Board.frame then return a end
  end
end

local function shows(a)
  return a ~= nil and a.scene:IsVisible() and a.scene:GetEffectiveAlpha() > 0
end

-- The place: the frame the figure's holder fills, off the board.
local function place(c, ns)
  for _, f in ipairs(c.frames) do
    if f.kind == "ModelScene" and f.parent.parent ~= ns.Board.frame then return f.parent.parent end
  end
end

-- The class icon standing in, or nil.
local function icon(c, ns)
  for _, r in ipairs(c.regions) do
    if r.kind == "Texture" and r.file and r:IsVisible() and r.parent.parent == place(c, ns) then return r end
  end
end

local function expected(c, ns, class)
  local wear = ns.Outfit.wear(class, c.faction)
  return c.outfitWorn(ns.Skin, ns.Content.skins[class].hero, ns.Main.best(class), wear,
    ns.Achievements.tier1(class, {}))
end

-- Frames for seconds, failing at the first one that shows a figure not
-- wearing worn whole.
local function play(c, seconds, worn, what)
  for i = 1, math.floor(seconds / STEP + 0.5) do
    c.frame(STEP)
    local problem = worn and c.heroProblem(worn)
    if problem then T.fail(what .. ", frame " .. i .. ": " .. problem, 2) end
  end
end

-- The rectangle of r as its bottom and top.
local function span(c, r)
  local _, b, _, h = c.rect(r)
  return b, b + h
end

test("menu figure: the captain's window keeps its text size and gives the 80 free units to the figure, between the class line and the outfit line", function()
  local c, ns, p = open(1200)
  eq(ns.Window.lastError(), nil, "the menu draws")
  eq(p:GetScale(), 1, "the text keeps its size")
  local stage = place(c, ns)
  check(stage and stage:IsVisible(), "the figure's place shows")
  eq(stage:GetHeight(), 80, "80 units high")
  -- The mock gives a line no height: the place hangs from it as the
  -- outfit line did.
  local low, high = span(c, stage)
  local classBottom = span(c, p.class)
  near(classBottom - high, 7, "7 units under the class line")
  local _, outfitTop = span(c, p.outfit)
  near(low - outfitTop, 7, "7 units over the outfit line")
  play(c, 2, expected(c, ns, "ROGUE"), "the Rogue")
  local a = actor(c, ns)
  check(shows(a), "the figure shows")
  eq(a.scene.mouse, nil, "it takes no mouse")
  check(a.scene:GetFrameLevel() < p:GetFrameLevel(), "it draws under the menu's text")
  check(a.scene:GetWidth() >= 2 * stage:GetHeight(), "its scene leaves room around the body")
end)

test("menu figure: the window never resized opens up to 47% of the screen, at most 480 units, and never under 40%; a saved one keeps its size", function()
  for _, case in ipairs({ { 768, 361 }, { 900, 423 }, { 1080, 480 }, { 1200, 480 }, { 1440, 576 } }) do
    local c, ns = open(case[1])
    eq(ns.Window.lastError(), nil, "the menu draws")
    local window = c.env.KeystoneKeepFrame or ns.Board.frame.parent
    while window.parent ~= c.UIParent do window = window.parent end
    eq(window:GetHeight(), case[2], "a screen of " .. case[1])
    check(place(c, ns):IsVisible(), "the figure has its place on a screen of " .. case[1])
  end
  local c, ns = open(768)
  ns.db.window = { point = "LEFT", relPoint = "LEFT", x = 40, y = 38, w = 270, h = 300 }
  ns.Window.restoreGeometry()
  local window = ns.Board.frame
  while window.parent ~= c.UIParent do window = window.parent end
  eq(window:GetHeight(), 300, "the saved height")
end)

test("menu figure: a window too small for it shows the menu as it was, and one grown again dresses it", function()
  local c, ns, p = open(1200)
  local window = ns.Board.frame
  while window.parent ~= c.UIParent do window = window.parent end
  local function resize(h)
    ns.db.window = { point = "LEFT", relPoint = "LEFT", x = 40, y = 0, w = h - 48, h = h }
    ns.Window.restoreGeometry()
    ns.Window.hide()
    ns.Window.show()
  end
  local function outfitGap()
    local _, top = span(c, p.outfit)
    return span(c, p.class) - top
  end
  resize(300)
  eq(place(c, ns):IsVisible(), false, "no place")
  near(outfitGap(), 14 * p:GetScale(), "the outfit line under the class line, as before")
  near(p:GetScale(), (300 - 52) / 348, "the menu's scale is the one it had without a figure")
  resize(480)
  check(place(c, ns):IsVisible(), "the place is back")
  play(c, 2, expected(c, ns, "ROGUE"), "grown again")
  check(shows(actor(c, ns)), "the figure shows")
end)

test("menu figure: each class arrow and outfit arrow dresses it as the lines name, in a body that can play the class, never undressed", function()
  local c, ns, p = open(1200, { before = function(_, bns)
    bns.Outfit.unlocked = function() return true end
  end })
  -- An Undead keeps their body where they can play the class; Hunter and
  -- Shaman show an Orc (2), Druid a Tauren (6).
  local body = { HUNTER = 2, SHAMAN = 2, DRUID = 6 }
  local seen = {}
  local worn = expected(c, ns, ns.Main.class())
  for _ = 1, #CLASSES do
    c.click(p.nextClass)
    local class = ns.Main.class()
    seen[class] = true
    check(not shows(actor(c, ns)), class .. ": the last class's figure leaves with the click")
    worn = expected(c, ns, class)
    play(c, 1.5, worn, class)
    local a = actor(c, ns)
    check(shows(a), class .. ": shows")
    eq(a.last.SetModelByUnit[7], body[class], class .. ": the body")
    eq(a.last.SetModelByUnit[5], true, class .. ": never in a form")
  end
  for _, class in ipairs(CLASSES) do check(seen[class], class .. " was shown") end
  local before = expected(c, ns, ns.Main.class())
  local line = p.outfit:GetText()
  c.click(p.nextOutfit)
  check(p.outfit:GetText() ~= line, "the outfit line names another outfit")
  local after = expected(c, ns, ns.Main.class())
  check(T.fp(after) ~= T.fp(before), "which dresses other pieces")
  check(not shows(actor(c, ns)), "the last outfit leaves with the click")
  play(c, 1.5, after, "the chosen outfit")
  check(shows(actor(c, ns)), "the chosen outfit shows")
end)

test("menu figure: a figure late or refused leaves the class's icon after a second until it is ready, and nothing in the menu moves", function()
  local c, ns, p = open(1200, { before = function(client, bns)
    client.unitFails = true
    bns.db.settings.class = "MAGE"
  end })
  local function layout()
    local out = {}
    for _, r in ipairs({ p.class, p.outfit, p.levelText, p.start, p.rush, p.grid }) do
      out[#out + 1] = table.concat({ c.rect(r) }, ",")
    end
    return table.concat(out, ";")
  end
  local before = layout()
  play(c, 0.9, {}, "refused")
  eq(icon(c, ns), nil, "the place is empty for a second")
  play(c, 0.3, {}, "refused")
  local mage = icon(c, ns)
  check(mage, "the icon stands in")
  -- interface/icons/classicon_mage
  eq(mage.file, 626001, "the Mage's")
  -- A try every 5 seconds, each refused: the icon never leaves.
  for _ = 1, 240 do
    play(c, STEP, {}, "refused")
    check(icon(c, ns), "the icon stays through the next tries")
  end
  eq(layout(), before, "nothing moved")
  c.takePrinted()
  c.slash("/kk state")
  local state = table.concat(c.takePrinted(), "\n")
  check(state:find("menu figure: failed at unit model", 1, true), "/kk state names the failure:\n" .. state)
  c.unitFails = false
  play(c, 7, expected(c, ns, "MAGE"), "given again")
  check(shows(actor(c, ns)), "the next try shows it")
  eq(icon(c, ns), nil, "and the icon leaves")
  eq(layout(), before, "nothing moved")
  for _, f in ipairs(c.frames) do
    if f.kind == "ModelScene" then
      eq(f.last.SetModelByCreatureDisplayID, nil, "no creature ever loads for the menu")
    end
  end
end)

test("menu figure: a refused figure is asked again at once when the player's model changes, and a shown one is dressed again", function()
  local c, ns = open(1200, { before = function(client) client.unitFails = true end })
  play(c, 3.5, {}, "refused")
  c.unitFails = false
  c.fire("UNIT_MODEL_CHANGED", "player")
  local worn = expected(c, ns, "ROGUE")
  play(c, 1.5, worn, "after the model changed")
  check(shows(actor(c, ns)), "shown well before the next try")
  c.followUnit = true
  c.fire("UNIT_MODEL_CHANGED", "player")
  eq(c.heroProblem(worn), nil, "the player's own gear never shows")
  check(not shows(actor(c, ns)), "dropped at once")
  play(c, 1.5, worn, "dressed again")
  check(shows(actor(c, ns)), "and shown again")
end)

test("menu figure: a paused run keeps its own hero, and the menu's class stays the run's", function()
  local c, ns, p = open(1200)
  c.click(p.start)
  local worn = expected(c, ns, "ROGUE")
  play(c, 3, worn, "the run")
  eq(ns.Skin.heroStatus(), "shown", "the run's hero")
  c.click(c.button(ns.L.PAUSE))
  c.click(c.button(ns.L.MAIN_MENU))
  play(c, 2, worn, "the menu over the run")
  check(not p.nextClass:IsShown(), "no class arrows during a run")
  check(shows(actor(c, ns)), "the menu's figure")
  eq(ns.Skin.heroStatus(), "shown", "the run's hero still stands")
  eq(#c.unitActors, 2, "each on its own actor")
end)

test("menu figure: settled or closed, it makes no model call and runs no frame", function()
  local c, ns = open(1200)
  local function running()
    local n = 0
    for _, f in ipairs(c.frames) do
      if f.scripts.OnUpdate and f:IsVisible() and f.parent == place(c, ns) then n = n + 1 end
    end
    return n
  end
  play(c, 0.2, {}, "loading")
  eq(running(), 1, "a frame runs while it loads")
  play(c, 2, expected(c, ns, "ROGUE"), "settled")
  eq(running(), 0, "none once it shows")
  local calls = c.modelCalls
  play(c, 2, expected(c, ns, "ROGUE"), "settled")
  eq(c.modelCalls, calls, "no model call once it shows")
  ns.Window.hide()
  calls = c.modelCalls
  play(c, 2, nil, "closed")
  eq(c.modelCalls, calls, "nor while the window is closed")
  eq(running(), 0, "and no frame")
end)

test("menu figure: Classic Era keeps the menu it had, with no model made", function()
  local c, ns, p = open(1200, { classic = true })
  play(c, 2, nil, "Classic")
  eq(#c.unitActors, 0, "no hero")
  -- The title's block, two rows of tiles and their margin: no place added.
  eq(p:GetHeight(), 324, "the menu's height")
  c.takePrinted()
  c.slash("/kk state")
  local state = table.concat(c.takePrinted(), "\n")
  check(state:find("menu figure: none", 1, true), "/kk state:\n" .. state)
end)

-- The plan's point 4, the look exactly the run's, which the easy goals of
-- 2026-12-31 extend with starter shoulders under +6.
test("menu figure: it wears the starter shoulders the run's hero wears, once the goals give them", function()
  local c, ns = open(1200, { before = function(c, ns)
    ns.Sim.Progress.class(ns.db.profile, "ROGUE").best = 0
    ns.db.achievements.START_ALL = 1
    c.itemSlot[5254] = 3
  end })
  play(c, 2, nil, "the Rogue")
  local a = actor(c, ns)
  check(shows(a), "the figure shows")
  eq(a.worn[3], 5254, "Rugged Spaulders, leather's")
end)
