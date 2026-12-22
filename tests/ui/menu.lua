-- The main menu's tile home and its registry (UI/Menu.lua), layout A: the setup screen keeps its
-- top and holds one tile for each registered section, three to a row, by
-- order; a click opens the section's panel, built on that first click,
-- with a title and a Back to the home. The first test walks every
-- section a session registers, so a section added later is covered
-- without a line here.

local T = ...
local test, eq, check, fp = T.test, T.eq, T.check, T.fp

-- A logged-in client with the window open, on Forever unless
-- opts.classic: the one with the Options section and the gear.
local function client(opts)
  opts = opts or {}
  local c = T.client({ settings = true })
  if not opts.classic then
    c.env.GetBuildInfo = function() return "1.60.1", "71542", "Dec 17 2026", 16001 end
    c.env.issecretvalue = function() return false end
  end
  c.seedRandom(3)
  local ns = c.start()
  c.slash("/kk")
  c.takePrinted()
  return c, ns
end

-- A section of the test's own, with every field of the contract.
local function standIn(extra)
  local built, refreshed = 0, 0
  local def = {
    id = "standin", order = 35, label = "STANDIN", tip = "STANDIN_TIP", icon = 134063, width = 240, height = 200,
    build = function(p) built = built + 1; p.body = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall") end,
    refresh = function(p) refreshed = refreshed + 1; p.body:SetText("body") end,
  }
  for k, v in pairs(extra or {}) do def[k] = v end
  return def, function() return built, refreshed end
end

local function addLocale(ns, key, text)
  ns.L[key] = text
end

local function tileTop(c, ns, id)
  local _, b, _, h = c.rect(ns.Menu.tile(id))
  return b + h
end

local function tileLeft(c, ns, id)
  return (c.rect(ns.Menu.tile(id)))
end

test("menu: every registered section has a tile, opens a panel with its title and a Back to the home, and its locale keys and order are its own", function()
  local keys = T.localeKeys()
  for _, classic in ipairs({ false, true }) do
    local c, ns = client({ classic = classic })
    local Menu, L, Panels = ns.Menu, ns.L, ns.Panels
    local list = Menu.list()
    check(#list >= 2, "Talents and Options register")
    local orders = {}
    for i, s in ipairs(list) do
      local what = (classic and "Classic " or "Forever ") .. s.id
      check(not orders[s.order], what .. ": its order " .. s.order .. " is taken by " .. tostring(orders[s.order]))
      orders[s.order] = s.id
      check(i == 1 or list[i - 1].order < s.order, what .. ": listed by order")
      -- The client's L answers a missing key with the key itself, so the
      -- keys are read from the locale files.
      check(keys[s.label], what .. ": the label's locale key " .. s.label)
      if type(s.tip) == "string" then
        check(keys[s.tip], what .. ": the tip's locale key " .. s.tip)
      elseif s.tip ~= nil then
        local lines = Menu.tipLines(s)
        check(#lines > 0, what .. ": the tip's lines")
        for _, l in ipairs(lines) do check(type(l.text) == "string" and l.text ~= "", what .. ": a tip line has text") end
      end

      local hidden = s.shown ~= nil and not s.shown()
      local tile = Menu.tile(s.id)
      eq(tile ~= nil and tile:IsVisible() or false, not hidden, what .. ": its tile shows unless the section hides it")
      if not hidden then
        eq(Panels.frames[s.id], nil, what .. ": built on its first click only")
        c.click(tile)
        eq(Panels.current(), s.id, what .. ": the click opens its panel")
        local p = Panels.frames[s.id]
        check(p and p:IsVisible(), what .. ": its panel shows")
        eq(p.title:GetText(), L[s.label], what .. ": the title the menu gives")
        c.click(p.back)
        eq(Panels.current(), "setup", what .. ": Back returns to the home")
        eq(Panels.frames[s.id], p, what .. ": the panel is the one built before")
        c.click(Menu.tile(s.id))
        eq(Panels.frames[s.id], p, what .. ": a second open builds nothing")
        c.click(p.back)
      end
    end
    eq(Menu.tile("options") ~= nil and Menu.tile("options"):IsVisible() or false, not classic,
      "Options shows on Forever and not on Classic")
  end
end)

test("menu: the contract's fields draw, and the registry refuses a missing field and a taken id", function()
  local c, ns = client()
  local Menu = ns.Menu
  addLocale(ns, "STANDIN", "Stand-in")
  addLocale(ns, "STANDIN_TIP", "A section of the test's own.")
  local on, count, badge = true, 3, nil
  local def, counts = standIn({
    shown = function() return on end,
    status = function() return count .. " things" end,
    badge = function() return badge end,
  })
  Menu.register(def)
  Menu.refresh()
  local tile = Menu.tile("standin")
  check(tile:IsVisible(), "the tile shows")
  eq(tile.name:GetText(), "Stand-in", "its name")
  eq(tile.status:GetText(), "3 things", "its status line")
  check(not tile.badge:IsShown(), "no badge while badge() answers nil")
  count, badge = 4, 2
  Menu.refresh()
  eq(tile.status:GetText(), "4 things", "Menu.refresh redraws the status line")
  eq(tile.badge.number:GetText(), "2", "and the badge")
  check(tile.badge:IsShown(), "the badge shows")
  on = false
  Menu.refresh()
  check(not tile:IsVisible(), "shown() false hides the tile")
  on = true
  Menu.refresh()

  c.hover(tile)
  eq(select(1, counts()), 0, "nothing built before a click")
  c.click(tile)
  local built, refreshed = counts()
  eq(built, 1, "built once on the first click")
  check(refreshed >= 1, "refreshed when shown")
  eq(ns.Panels.frames.standin.kkW .. "x" .. ns.Panels.frames.standin.kkH, "240x200", "the panel's size is the section's")
  c.click(ns.Panels.frames.standin.back)
  c.click(tile)
  eq((counts()), 1, "built once whatever the opens")
  c.click(ns.Panels.frames.standin.back)

  -- Only the badge hides on 0; a disabled tile greys and does not open.
  badge = 0
  Menu.refresh()
  check(not tile.badge:IsShown(), "a badge of 0 shows none")
  local enabled = true
  local bareDef = standIn({ id = "bare", order = 36, enabled = function() return enabled end })
  bareDef.tip, bareDef.width, bareDef.height = nil, nil, nil
  Menu.register(bareDef)
  Menu.refresh()
  local bare = Menu.tile("bare")
  check(bare.enabled, "an enabled tile takes clicks")
  enabled = false
  Menu.refresh()
  check(not bare.enabled, "enabled() false shuts the tile")
  check(not pcall(c.click, bare), "and a click on it opens nothing")
  eq(ns.Panels.current(), "setup", "still on the home")
  enabled = true
  Menu.refresh()
  c.hover(bare)
  check(#Menu.tipLines(bareDef) == 0, "a section with no tip has an empty tooltip")
  c.click(bare)
  eq(ns.Panels.frames.bare.kkW .. "x" .. ns.Panels.frames.bare.kkH, "280x320", "a section with no size takes 280 by 320")
  c.click(ns.Panels.frames.bare.back)

  local ok = pcall(Menu.register, standIn())
  check(not ok, "a second section with the same id is refused")
  local noBuild = standIn({ id = "other", order = 36 })
  noBuild.build = nil
  check(not pcall(Menu.register, noBuild), "a section with no build is refused")
end)

test("menu: tiles sit three to a row by order, each row centred, and the top of the setup screen stays", function()
  local c, ns = client()
  local Menu = ns.Menu
  -- The sections the session registers, then stand-ins between them and
  -- after them until the last row holds one tile.
  local all = {}
  for _, s in ipairs(Menu.visible()) do all[#all + 1] = { id = s.id, order = s.order } end
  local function add(id, order)
    Menu.register(standIn({ id = id, order = order, label = "TITLE", tip = "TITLE" }))
    all[#all + 1] = { id = id, order = order }
  end
  for i = 1, 3 do add("s" .. i, 10 + i * 5 - 1) end
  local n = 0
  repeat
    n = n + 1
    add("last" .. n, 100 + n)
  until #all % 3 == 1
  table.sort(all, function(a, b) return a.order < b.order end)
  Menu.refresh()
  local ids, want = {}, {}
  for i, s in ipairs(Menu.visible()) do ids[i] = s.id end
  for i, s in ipairs(all) do want[i] = s.id end
  eq(table.concat(ids, " "), table.concat(want, " "), "the visible sections by order")
  local first = tileTop(c, ns, want[1])
  eq(tileTop(c, ns, want[2]), first, "the second tile is on the first row")
  eq(tileTop(c, ns, want[3]), first, "the third tile too")
  check(tileTop(c, ns, want[4]) < first, "the fourth tile starts the second row")
  check(tileLeft(c, ns, want[2]) > tileLeft(c, ns, want[1]), "left to right")
  eq(tileLeft(c, ns, want[4]), tileLeft(c, ns, want[1]), "the second row starts under the first")
  -- The lone tile of the last row sits on the panel's centre.
  local pl, _, pw = c.rect(ns.Panels.frames.setup)
  local l, _, w = c.rect(Menu.tile(want[#want]))
  check(math.abs((l + w / 2) - (pl + pw / 2)) < 1e-6, "a row of one is centred on the setup panel")
  local p = ns.Panels.frames.setup
  for _, id in ipairs(ids) do
    local l, b, w, h = c.rect(Menu.tile(id))
    local pl, pb, pw, ph = c.rect(p)
    check(l >= pl and l + w <= pl + pw and b >= pb and b + h <= pb + ph, id .. ": the tile is inside the setup panel")
  end
  -- The top of the screen, as before.
  for _, f in ipairs({ "class", "levelText", "best", "ult", "start" }) do check(p[f]:IsVisible(), f .. " shows") end
  check(p.pointsText == nil and p.keep == nil and p.talents == nil, "the points lines and the Talents button are gone from the home")
end)

test("menu: Back sits beside Start run while a run is in progress, and Start run still asks before it abandons the run", function()
  local c, ns = client()
  local p, L = ns.Panels.frames.setup, ns.L
  check(not p.back:IsVisible(), "no Back without a run")
  local _, _, w0 = c.rect(p.start)
  c.slash("/kk class mage")
  c.click(p.start)
  c.click(ns.Panels.frames.draft.offers[1])
  c.advance(0.5)
  c.click(c.button(L.PAUSE))
  c.click(c.button(L.MAIN_MENU))
  eq(ns.Panels.current(), "setup", "the home")
  check(p.back:IsVisible(), "Back shows")
  local sl, sb, sw = c.rect(p.start)
  local bl, bb, bw = c.rect(p.back)
  eq(bb, sb, "Back is on Start run's line")
  check(bl >= sl + sw, "right of Start run")
  check(sw < w0, "Start run is narrower to make room")
  c.click(p.start)
  check(#c.buttons(L.CANCEL) == 1, "Start run asks first")
  c.click(c.button(L.CANCEL))
  c.click(ns.Panels.frames.setup.back)
  check(not ns.Window.mainMenu, "Back leaves the menu for the run")
end)

test("menu: Options opened from its tile goes back to the home, opened by the gear it closes over what it covered", function()
  local c, ns = client()
  local Menu, Window = ns.Menu, ns.Window
  c.click(Menu.tile("options"))
  eq(Window.screen, "options", "its tile opens it as a screen")
  check(not Window.options, "the gear's flag stays off")
  c.click(T.gear(c))
  check(not Window.options, "the gear changes nothing on the Options screen")
  c.click(ns.Panels.frames.options.back)
  eq(Window.screen, "setup", "one Back returns to the home")
  eq(ns.Panels.current(), "setup", "the home shows")
  c.click(T.gear(c))
  check(Window.options, "the gear opens it over the screen")
  c.click(ns.Panels.frames.options.back)
  check(not Window.options, "and its Back closes it")
  eq(ns.Panels.current(), "setup", "over the home it covered")
end)

test("menu: the Talents tile carries the points lines in its status line and tooltip", function()
  local c, ns = client()
  local L, Main, P = ns.L, ns.Main, ns.Sim.Progress
  Main.grant(7)
  c.takePrinted()
  ns.Menu.refresh()
  local spec, profile, class = Main.spec(), Main.profile(), Main.class()
  local earned, spent = P.points(spec, profile, class)
  local kEarned, kSpent = P.keepPoints(spec, profile)
  local free, keep = earned - spent, kEarned - kSpent
  check(free > 0, "points to show")
  local tile = ns.Menu.tile("talents")
  eq(tile.status:GetText(), L.TALENTS_STATUS_FMT:format(free, keep), "the status line")
  local tip = {}
  local real = ns.Api.showTooltip
  ns.Api.showTooltip = function(owner, title, lines)
    tip.owner, tip.title, tip.lines = owner, title, lines
    return real(owner, title, lines)
  end
  c.hover(tile)
  eq(tip.title, L.TALENTS, "the tooltip's title")
  local texts = {}
  for i, l in ipairs(tip.lines) do texts[i] = l.text end
  eq(table.concat(texts, "|"), table.concat({
    L.TALENTS_TIP, L.CLASS_POINTS_FMT:format(free, spec.pointsPerLevel * Main.level()), L.KEEP_POINTS_FMT:format(keep),
  }, "|"), "its lines: the tip, then both points lines")
  -- As the old Talents button was: shut while no class content loads.
  check(tile.enabled, "the tile opens with content loaded")
  local realSpec = Main.spec
  Main.spec = function() return nil end
  ns.Menu.refresh()
  check(not tile.enabled, "the tile is shut without class content")
  check(not ns.Menu.tile("records").enabled, "so is the Leaderboard's, as its button was")
  eq(tile.status:GetText(), "", "with no status line")
  Main.spec = realSpec
end)

test("menu: opening the home and its sections saves nothing and the home's tiles change no run", function()
  local c, ns = client()
  local before = fp({ settings = ns.db.settings, profile = ns.db.profile, run = ns.db.run, runPoints = ns.db.runPoints })
  local keys = {}
  for k in pairs(ns.db) do keys[#keys + 1] = k end
  table.sort(keys)
  for _, s in ipairs(ns.Menu.visible()) do
    c.click(ns.Menu.tile(s.id))
    c.click(ns.Panels.frames[s.id].back)
  end
  eq(fp({ settings = ns.db.settings, profile = ns.db.profile, run = ns.db.run, runPoints = ns.db.runPoints }), before,
    "settings, profile and run are as they were")
  local after = {}
  for k in pairs(ns.db) do after[#after + 1] = k end
  table.sort(after)
  eq(table.concat(after, " "), table.concat(keys, " "), "no key joins the saved data")
  check(ns.Driver.getWorld() == nil, "no run began")
end)

test("menu: a section whose build raises leaves no half-built panel, shows the window's fallback and is built afresh the next time", function()
  local c, ns = client()
  addLocale(ns, "STANDIN", "Stand-in")
  addLocale(ns, "STANDIN_TIP", "x")
  local broken = true
  local def = standIn()
  local build = def.build
  def.build = function(p)
    build(p)
    if broken then error("broken build") end
  end
  ns.Menu.register(def)
  ns.Menu.refresh()
  local errors = c.recordErrors()
  c.click(ns.Menu.tile("standin"))
  eq(#errors, 1, "the error is handed to the client once")
  check((ns.Window.lastError() or ""):find("broken build", 1, true), "the window kept the error")
  eq(ns.Panels.frames.standin, nil, "no half-built panel stays")
  eq(T.overlayProblem(c, ns), nil, "the overlay holds its fallback menu")
  eq(ns.Window.screen, nil, "the fallback forgets the failed screen")
  c.slash("/kk")
  c.slash("/kk")
  eq(ns.Panels.current(), "setup", "the window reopens on the home, not on the section")
  broken = false
  c.click(ns.Menu.tile("standin"))
  eq(ns.Panels.frames.standin.title:GetText(), "Stand-in", "built afresh, with its title")
  c.click(ns.Panels.frames.standin.back)
  eq(ns.Panels.current(), "setup", "and Back works")
end)
