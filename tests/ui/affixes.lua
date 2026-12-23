-- The keystone affixes where the player reads them: the setup panel's
-- line under the level, the starter draft's line, the end screen's line
-- for the level a win opens, and /kk state's line.

local T = ...
local test, eq, check = T.test, T.eq, T.check

-- The addon on the mock client with the Mage unlocked up to level k.
local function session(k)
  local c = T.client()
  local ans = c.start()
  c.slash("/kk")
  c.slash("/kk class mage")
  c.slash("/kk unlock " .. k)
  return c, ans
end

test("affixes: the setup panel names the level's affixes, and at +5 where they begin, and nothing below", function()
  local c, ans = session(7)
  local setup = ans.Panels.frames.setup
  local lines = { setup.affixes:GetText() }
  for _ = 1, 6 do
    c.click(setup.up)
    lines[#lines + 1] = setup.affixes:GetText()
  end
  eq(table.concat(lines, "|"), "|||" .. "|Affixes begin at +6|Fortified|Fortified, Mortal Wound, Battle Shout", "levels 1 to 7")
end)

test("affixes: hovering the setup panel's affix line lists each affix with its rule's numbers from the content", function()
  local c, ans = session(6)
  local setup = ans.Panels.frames.setup
  for _ = 1, 5 do c.click(setup.up) end
  local tip, real = {}, ans.Api.showTooltip
  ans.Api.showTooltip = function(owner, title, lines)
    tip.owner, tip.title, tip.line = owner, title, lines[1] and lines[1].text
    return real(owner, title, lines)
  end
  c.hover(setup.affixHover)
  eq(tip.title, "Affixes", "the title")
  eq(tip.line, "Fortified: Regular enemies: +3% health and damage", "Fortified's rule at its size")
  eq(tip.owner, setup.affixHover, "on the line")
  c.click(setup.down)
  tip.title = nil
  c.hover(setup.affixHover)
  eq(tip.title, nil, "no tooltip where no affix is active")
end)

test("affixes: the starter draft names the run's affixes on its own line, at an affixed level only", function()
  for _, case in ipairs({ { 5, "" }, { 6, "+6: Fortified" }, { 7, "+7: Fortified, Mortal Wound, Battle Shout" } }) do
    local c, ans = session(case[1])
    ans.Main.setLevel(case[1])
    c.seedRandom(3)
    c.click(ans.Panels.frames.setup.start)
    eq(ans.Panels.current(), "draft", "the starter draft")
    eq(ans.Panels.frames.draft.affixes:GetText(), case[2], "+" .. case[1])
  end
end)

test("affixes: the end screen of a win that opens a level names the affixes that level adds", function()
  local c, ans = session(5)
  local Main = ans.Main
  local function hint(keystone, status, opened)
    Main.runPaid, Main.runUnlocked, Main.runReward = 0, opened, 0
    return Main.endHint({ status = status, header = { class = "MAGE", keystone = keystone },
      spec = Main.spec() })
  end
  eq(hint(5, "won", 6), "Keystone +6 unlocked\n+6 adds Fortified", "a win at +5 opens +6")
  eq(hint(6, "won", 7), "Keystone +7 unlocked\n+7 adds Mortal Wound, Battle Shout", "a win at +6 opens +7")
  eq(hint(7, "won", 8), "Keystone +8 unlocked\n+8 adds Tyrannical", "a win at +7 opens +8")
  eq(hint(8, "won", 9), "Keystone +9 unlocked\n+9 adds Wild Rage", "a win at +8 opens +9")
  eq(hint(9, "won", 10):find("adds", 1, true), nil, "+10 adds no new affix")
  check(not hint(5, "lost", 0):find("adds", 1, true), "a loss names none")
  check(not hint(5, "won", 0):find("adds", 1, true), "a win that opens nothing names none")
  Main.runUnlocked = 0
end)

test("affixes: /kk state names the affixes of the run in play by their ids", function()
  local function affixLine(c)
    c.takePrinted()
    c.slash("/kk state")
    for _, line in ipairs(c.takePrinted()) do
      local text = line:match("affixes (%S+) tick")
      if text then return text end
      if line:match("Run %u+ %+") then return "none" end
    end
  end
  local c, ans = session(6)
  eq(affixLine(c), nil, "no run, no affixes")
  for _, case in ipairs({ { 5, "none" }, { 6, "1" } }) do
    ans.Main.setLevel(case[1])
    c.seedRandom(3)
    c.click(ans.Panels.frames.setup.start)
    eq(affixLine(c), case[2], "+" .. case[1])
    ans.Main.abandon()
  end
end)

-- While Mortal Wound's stacks stand, the tower's health bar shows the
-- affix's icon with the stacks as a number on it, the health's text
-- centred in what the icon leaves.
test("affixes: the tower's health bar shows Mortal Wound's icon and stack count while its stacks stand, set only when the count changes", function()
  local c, ans = session(7)
  ans.Main.setLevel(7)
  c.seedRandom(3)
  c.click(ans.Panels.frames.setup.start)
  local world = ans.Driver.getWorld()
  ans.Window.updateHud()
  -- Shown alone: the setup panel's tiles, hidden now, hold counts of
  -- the same shape.
  local label
  for _, r in ipairs(c.regions) do
    local text = r.kind == "FontString" and r:IsVisible() and r.text
    if type(text) == "string" and text:find("^%d+ / %d+") then label = r end
  end
  local plain = label.text
  local _, bar = label:GetPoint(1)
  -- The status line, which starts right of the bar.
  local status
  for _, r in ipairs(label.parent.children) do
    local point, rel = r:GetPoint(1)
    if r.kind == "FontString" and rel == bar and point == "LEFT" then status = r end
  end
  local bl, _, bw = c.rect(bar)
  local function centre(r)
    local l, _, w = c.rect(r)
    return l + w / 2
  end
  -- The icon is the bar's sibling (the title bar shows the same icon).
  local function wound()
    for _, r in ipairs(label.parent.children) do
      if r.kind == "Texture" and r.file == 132334 then return r end
    end
  end
  local function count(icon)
    local il, ib, iw, ih = c.rect(icon)
    for _, r in ipairs(label.parent.children) do
      if r.kind == "FontString" and r ~= label and r:IsVisible() then
        local l, b = c.rect(r)
        if l >= il - 2 and l <= il + iw + 2 and b >= ib - 2 and b <= ib + ih then return r end
      end
    end
  end
  check(not (wound() and wound():IsVisible()), "no stacks: no icon")
  check(math.abs(centre(label) - (bl + bw / 2)) < 0.01, "no stacks: the health centred on the bar")

  world.woundN, world.woundUntil = 3, world.tick + 50
  ans.Window.updateHud()
  local icon = wound()
  check(icon and icon:IsVisible(), "three stacks: Mortal Wound's icon shows")
  local il, ib, iw, ih = c.rect(icon)
  local _, bb, _, bh = c.rect(bar)
  check(ib >= bb and ib + ih <= bb + bh, "within the health bar's height")
  check(il < bl + bw and il + iw > bl + bw, "on the health bar's right end")
  check(il + iw <= (c.rect(status)), "short of the status line")
  local num = count(icon)
  eq(num and num.text, "3", "the stack count on the icon")
  eq(label.text, plain, "the health's text keeps the health alone")
  check(math.abs(centre(label) - (bl + il) / 2) < 0.01, "centred between the bar's left end and the icon")

  c.resetCalls()
  ans.Window.updateHud()
  for _, name in ipairs({ "SetTexture", "Show", "Hide", "SetPoint" }) do
    eq(c.callsOf(icon, name), 0, "the same count: " .. name .. " on the icon")
  end
  eq(c.callsOf(num, "SetText"), 0, "the same count: no new text")
  eq(c.callsOf(label, "SetPoint"), 0, "the same count: the health's text stays put")
  world.woundN = 4
  ans.Window.updateHud()
  eq(num.text, "4", "a fourth stack")
  eq(c.callsOf(icon, "SetTexture"), 0, "another count: the icon stays")

  world.woundUntil = world.tick
  ans.Window.updateHud()
  check(not icon:IsVisible() and not num:IsVisible(), "lapsed: icon and count gone")
  eq(label.text, plain, "lapsed: the plain health")
  check(math.abs(centre(label) - (bl + bw / 2)) < 0.01, "lapsed: centred on the bar again")
end)

-- The ask: every affix text a player reads says what the affix does, with
-- its numbers and its limits.
test("affixes: at +9 the tooltip lists the five affixes with their numbers and limits from the content", function()
  local c, ans = session(9)
  local setup = ans.Panels.frames.setup
  ans.Main.setLevel(9)
  local lines, real = {}, ans.Api.showTooltip
  ans.Api.showTooltip = function(owner, title, rows)
    for i, row in ipairs(rows) do lines[i] = row.text end
    return real(owner, title, rows)
  end
  c.hover(setup.affixHover)
  eq(table.concat(lines, "|"), table.concat({
    "Fortified: Regular enemies: +3% health and damage",
    "Mortal Wound: Each melee hit on the tower: -9% healing for 5 s, up to 10 stacks",
    "Battle Shout: A regular enemy killed: +2% health and melee damage to regular enemies within 20, up to 5 stacks",
    "Tyrannical: Elites and bosses: +6% health and damage",
    "Wild Rage: Enemies under 20% health, end bosses aside: +40% damage",
  }, "|"), "one line each")
end)

-- The window's title bar, found by its Pause button; the visible affix
-- icons on it, left to right; the title; the leftmost button.
local function titleBar(c, ans)
  local pause = c.button(ans.L.PAUSE)
  local bar = pause.parent
  local icons, title = {}, nil
  for _, r in ipairs(bar.children) do
    if r.kind == "Texture" and r.file and r:IsVisible() then icons[#icons + 1] = r end
    if r.kind == "FontString" then title = r end
  end
  table.sort(icons, function(a, b) return (c.rect(a)) < (c.rect(b)) end)
  return bar, icons, title, T.gear(c) or pause
end

-- A run at level k started from the setup panel.
local function run(c, ans, k)
  ans.Main.setLevel(k)
  c.seedRandom(3)
  c.click(ans.Panels.frames.setup.start)
  ans.Window.updateHud()
end

-- The icons chosen for the affixes (Fortified, Mortal Wound, Battle Shout,
-- Tyrannical, Wild Rage), in the order the setup panel names them. The test client's
-- screen is 1080 units tall, where the window opens wide enough for five.
test("affixes: at +9 the title bar shows the five affix icons between the title and the buttons, set only when the run's level changes", function()
  local c, ans = session(9)
  run(c, ans, 9)
  local bar, icons, title, buttons = titleBar(c, ans)
  local files = {}
  for i, icon in ipairs(icons) do files[i] = tostring(icon.file) end
  eq(table.concat(files, ","), "136098,132334,132333,133730,132277", "the five icons in order")
  local bl, bb, bw, bh = c.rect(bar)
  local _, _, tw = c.rect(title)
  local tl = c.rect(title)
  local edge = tl + tw
  for i, icon in ipairs(icons) do
    local l, b, w, h = c.rect(icon)
    check(b >= bb and b + h <= bb + bh, "icon " .. i .. " fits the bar's height")
    check(l >= edge, ("icon %d starts after what is left of it: %s, %s"):format(i, l, edge))
    edge = l + w
  end
  check(edge <= (c.rect(buttons)), "the last icon ends before the buttons")
  check(tw > 0, "the title keeps room")

  c.resetCalls()
  c.advance(1)
  ans.Window.updateHud()
  for i, icon in ipairs(icons) do
    for _, name in ipairs({ "SetTexture", "SetPoint", "Show", "Hide" }) do
      eq(c.callsOf(icon, name), 0, ("a frame of the same run: %s on icon %d"):format(name, i))
    end
  end
  eq(c.callsOf(title, "SetPoint"), 0, "a frame of the same run: the title stays put")

  ans.Main.abandon()
  ans.Window.updateHud()
  eq(#select(2, titleBar(c, ans)), 0, "no run: no icons")
  run(c, ans, 5)
  local _, none, title5 = titleBar(c, ans)
  eq(#none, 0, "+5: no icons")
  local l5, _, w5 = c.rect(title5)
  check(l5 + w5 > tl + tw, "+5: the title takes back the icons' room")
  check(l5 + w5 <= (c.rect(buttons)), "+5: the title ends before the buttons")
  ans.Main.abandon()
  run(c, ans, 7)
  eq(#select(2, titleBar(c, ans)), 3, "+7: three icons")
end)

test("affixes: hovering the title bar lists the run's affixes as the setup panel's line does, and nothing without any", function()
  local c, ans = session(9)
  local bar = titleBar(c, ans)
  c.tooltip.title = nil
  c.hover(bar)
  eq(c.tooltip.title, nil, "no run: no tooltip")

  run(c, ans, 9)
  c.hover(ans.Panels.frames.setup.affixHover)
  local setupLines = table.concat(c.tooltip.lines, "|")
  c.tooltip.title = nil
  c.hover(bar)
  eq(c.tooltip.title, "Affixes", "the title")
  eq(c.tooltip.owner, bar, "on the title bar")
  eq(#c.tooltip.lines, 5, "one line an affix")
  eq(table.concat(c.tooltip.lines, "|"), setupLines, "the setup panel's lines")
  check(not c.tooltip:IsShown(), "gone once the pointer leaves")

  ans.Main.abandon()
  run(c, ans, 5)
  c.tooltip.title = nil
  c.hover(bar)
  eq(c.tooltip.title, nil, "+5: no tooltip")
end)

-- The addon on a Forever client (the gear on the title bar) with a
-- 768-unit tall screen, the Mage unlocked up to level k.
local function foreverSession(k)
  local c = T.client({ settings = true, screenW = 1366, screenH = 768 })
  c.env.GetBuildInfo = function() return "1.60.1", "71542", "Dec 17 2026", 16001 end
  c.env.issecretvalue = function() return false end
  local ans = c.start()
  c.slash("/kk")
  c.slash("/kk class mage")
  c.slash("/kk unlock " .. k)
  return c, ans
end

-- The widest run title, "+99   Wave 20/20", measured in the game's own
-- font at GameFontNormal's size: 102.6 units.
local TITLE_ROOM = 103

-- The icons never cut the run title short: they show only where the
-- widest title keeps its room beside them, and the tooltip names them at
-- any width.
test("affixes: the title bar shows the affix icons only where the widest title keeps its room, all or none, following the window as it resizes", function()
  for _, case in ipairs({ { 9, 5, 0 }, { 6, 1, 1 } }) do
    local k, n, atDefault = case[1], case[2], case[3]
    local c, ans = foreverSession(k)
    run(c, ans, k)
    local bar, icons, title, buttons = titleBar(c, ans)
    check(buttons == T.gear(c), "the gear leads the buttons")
    eq(#icons, atDefault, ("+%d: icons at the window's default size"):format(k))
    c.tooltip.title = nil
    c.hover(bar)
    eq(#c.tooltip.lines, n, ("+%d: the tooltip lists every affix there"):format(k))

    -- The window widened a unit at a time, as its size grip does.
    local window = bar.parent
    local area
    for _, f in ipairs(c.frames) do
      if f.parent == window and f.scripts.OnSizeChanged then area = f end
    end
    local first
    for w = math.floor(window:GetWidth()) - 30, 420 do
      window:SetWidth(w)
      area.scripts.OnSizeChanged(area, area:GetWidth(), area:GetHeight())
      local _, shown = titleBar(c, ans)
      local tl, _, tw = c.rect(title)
      check(#shown == 0 or #shown == n, ("+%d at %d: all icons or none, got %d"):format(k, w, #shown))
      if #shown > 0 then
        first = first or w
        check(tw >= TITLE_ROOM, ("+%d at %d: the title keeps its room: %s"):format(k, w, tw))
        local edge = tl + tw
        for _, icon in ipairs(shown) do
          local l, _, iw = c.rect(icon)
          check(l >= edge, ("+%d at %d: the icons follow the title"):format(k, w))
          edge = l + iw
        end
        check(edge <= (c.rect(buttons)), ("+%d at %d: and end before the buttons"):format(k, w))
        if w == first then
          check(tw < TITLE_ROOM + 1, ("+%d: the icons show at the first width that leaves the room: %s at %d"):format(k, tw, w))
        end
      else
        check(not first, ("+%d at %d: once shown, they stay as the window widens"):format(k, w))
      end
    end
    check(first, ("+%d: the icons show in a wide enough window"):format(k))
  end
end)
