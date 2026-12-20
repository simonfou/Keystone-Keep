-- The Talents screen on the mock client: the class tree left of a divider
-- and The Keep right of it, each pool with its own points line and its
-- own Respec, at every window size; the Keep icons' borders and corners;
-- the tooltips, with the line that a change made during a run applies
-- from the next run; and the ways in and out of the screen.

local T = ...
local test, eq, check, deepCopy = T.test, T.eq, T.check, T.deepCopy

local E = 1e-6
local STEP = 0.05
-- Forever sets no UI scale: UIParent is 768 units tall.
local SCREEN_H = 768

local RED, GOLD, GREEN, GREY, WHITE = "1.00,0.40,0.40", "1.00,0.82,0.00", "0.20,1.00,0.20", "0.75,0.75,0.75",
  "1.00,1.00,1.00"
local BORDER = {
  idle = "0.50,0.42,0.20", owned = "1.00,0.82,0.00", open = "0.20,0.80,0.25", shut = "0.22,0.22,0.22",
}

local function rgb(r, g, b) return ("%.2f,%.2f,%.2f"):format(r, g, b) end

local function session(opts)
  local c = T.client(opts)
  return c, c.start()
end

-- A session whose class is the legacy set (tests/legacy.lua), loaded into
-- the client's content and offered after the classes, so that a test of
-- the screen's layout reads a tree no class file changes. Its names are
-- the locale's keys.
local function legacySession(opts)
  local c = T.client(opts)
  local ns = c.start()
  T.loadLegacy(ns)
  local classes = ns.Content.classes
  classes[#classes + 1] = T.LEGACY
  check(ns.Main.setClass(T.LEGACY), "the legacy set chosen")
  return c, ns
end

-- What Panels last handed the tooltip: owner, title and its lines, each
-- as { text, colour }.
local function recordTips(ns)
  local tip, real = {}, ns.Api.showTooltip
  ns.Api.showTooltip = function(owner, title, lines)
    tip.owner, tip.title, tip.lines = owner, title, {}
    for i, l in ipairs(lines) do tip.lines[i] = { text = l.text, color = rgb(l.r, l.g, l.b) } end
    return real(owner, title, lines)
  end
  return tip
end

-- The tooltip's lines as "text|colour" strings.
local function tipLines(tip)
  local out = {}
  for i, l in ipairs(tip.lines) do out[i] = l.text .. "|" .. l.color end
  return out
end

local function openTalents(c, ns)
  local setup = ns.Panels.frames.setup
  if not ns.Window.isShown() then c.slash("/kk") end
  c.click(setup.talents)
  eq(ns.Panels.current(), "talents", "the Talents screen")
  return ns.Panels.frames.talents
end

local function borderOf(b)
  local col = b.border.color
  return rgb(col[1], col[2], col[3])
end

---------------------------------------------------------------------------
-- Geometry, in screen pixels from the mock's anchors.

-- The width a text takes in a font of px pixels, in units: the client's
-- default font runs about 5 units a character at 10 px, in proportion to
-- the font's size.
local function textUnits(text, px)
  return #text * 5 * px / 10
end

local function textWidth(f)
  return textUnits(f:GetText() or "", f.lineHeight or 10)
end

-- Region r's sides on the screen: left, right, bottom, top. A font string
-- has no height of its own: its box runs one line down from its top. One
-- anchored at a single point with no width of its own is as wide as its
-- text, on the side its point gives.
local function sides(c, r)
  local l, b, w, h = c.rect(r)
  if not l then return nil end
  if r.kind == "FontString" then
    local top = b + h
    if #r.points == 1 and not r.w then
      w = textWidth(r) * r:GetEffectiveScale()
      local point = r.points[1].point
      if point:find("RIGHT") then
        l = l - w
      elseif not point:find("LEFT") then
        l = l - w / 2
      end
    end
    return l, l + w, top - (r.lineHeight or 0) * r:GetEffectiveScale(), top
  end
  return l, l + w, b, b + h
end

local function within(c, r, l, rt, b, t)
  local rl, rr, rb, rtop = sides(c, r)
  return rl ~= nil and rl >= l - E and rr <= rt + E and rb >= b - E and rtop <= t + E
end

-- A line that the client cuts short rather than wraps: one line, a fixed
-- width from both its ends, inside the box l..rt.
local function oneLineInside(c, f, l, rt, what)
  eq(f.wrap, false, what .. ": one line, never wrapped")
  local fl, fr = sides(c, f)
  check(#f.points == 2 and fr - fl > 0, what .. ": a fixed width, from both ends")
  check(fl >= l - E and fr <= rt + E, what .. ": inside its box")
  check(textWidth(f) * f:GetEffectiveScale() <= fr - fl + E,
    ("%s: its text %q, about %.0f units, fits its box"):format(what, f:GetText() or "", textWidth(f)))
end

-- Whether two rectangles { left, right, bottom, top } overlap.
local function overlap(a, b)
  return a[1] < b[2] - E and b[1] < a[2] - E and a[3] < b[4] - E and b[3] < a[4] - E
end

-- Every layout check of the Talents screen at the size it shows now: each
-- widget inside its side of the divider, the tree's and The Keep's above
-- the strip, and no two widgets overlapping.
local function checkLayout(c, ns, what)
  local p = ns.Panels.frames.talents
  local spec = ns.Main.spec()
  local pl, pr, pb, pt = sides(c, p)
  local dl, dr = sides(c, p.divider)
  local _, _, _, strip = sides(c, p.back)
  for _, b in ipairs({ p.respecTree, p.respecKeep }) do
    local _, _, _, top = sides(c, b)
    eq(top, strip, what .. ": the bottom strip is one row")
  end
  check(within(c, p.divider, pl, pr, strip, pt), what .. ": the divider ends above the strip")
  local all = {}
  -- Region r, named name, lies in l..rt and above bottom.
  local function add(name, r, l, rt, bottom)
    check(within(c, r, l, rt, bottom, pt), what .. ": " .. name .. " inside its side")
    local rl, rr, rb, rtop = sides(c, r)
    all[#all + 1] = { rl, rr, rb, rtop, name = name }
  end
  add("the title", p.title, pl, pr, strip)
  add("the class name", p.className, pl, dl, strip)
  add("the talent points line", p.treePoints, pl, dl, strip)
  for b = 1, 3 do add("head " .. b, p.heads[b], pl, dl, strip) end
  for i = 1, spec.nodeN do
    check(p.nodes[i]:IsShown(), what .. ": node " .. i .. " shown")
    add("node " .. i, p.nodes[i], pl, dl, strip)
  end
  add("The Keep's head", p.keepTitle, dr, pr, strip)
  add("the Keep points line", p.keepFree, dr, pr, strip)
  add("the Keep hint", p.keepHint, dr, pr, strip)
  for i = 1, spec.keepN do
    check(p.keepIcons[i]:IsShown(), what .. ": Keep icon " .. i .. " shown")
    add("Keep icon " .. i, p.keepIcons[i], dr, pr, strip)
  end
  add("Respec tree", p.respecTree, pl, pr, pb)
  add("Back", p.back, pl, pr, pb)
  add("Respec Keep", p.respecKeep, pl, pr, pb)
  local l, r, b, t = sides(c, p.divider)
  all[#all + 1] = { l, r, b, t, name = "the divider" }
  for i = 2, #all do
    for j = 1, i - 1 do
      if overlap(all[i], all[j]) then check(false, what .. ": " .. all[j].name .. " and " .. all[i].name .. " overlap") end
    end
  end
  for b = 1, 3 do oneLineInside(c, p.heads[b], pl, dl, what .. ": head " .. b) end
  oneLineInside(c, p.treePoints, pl, dl, what .. ": the talent points line")
  oneLineInside(c, p.keepFree, dr, pr, what .. ": the Keep points line")
  oneLineInside(c, p.keepHint, dr, pr, what .. ": the Keep hint")
end

-- The icon buttons (tree nodes and Keep icons, which carry kkNode) that
-- show on the Talents screen p, read from every frame the client holds
-- rather than from the panel's own lists.
local function shownIcons(c, p)
  local n = 0
  for _, f in ipairs(c.frames) do
    if f.kind == "Button" and f.kkNode and c.under(f, p) and f:IsVisible() then n = n + 1 end
  end
  return n
end

-- Region r of panel p in units from the panel's top centre, as
-- "left..right,top..bottom".
local function place(c, p, r)
  local pl, pr, _, pt = sides(c, p)
  local s = p:GetEffectiveScale()
  local mid = (pl + pr) / 2
  local l, rt, b, t = sides(c, r)
  return ("%.0f..%.0f,%.0f..%.0f"):format((l - mid) / s, (rt - mid) / s, (t - pt) / s, (b - pt) / s)
end

-- A font string's single anchor and font, as "point x,y font".
local function anchor(p, f)
  check(#f.points == 1, "one anchor")
  local a = f.points[1]
  check(a.rel == p and a.relPoint == a.point, "anchored to the panel's same point")
  return ("%s %.0f,%.0f %s"):format(a.point, a.x, a.y, f.font)
end

---------------------------------------------------------------------------

test("talents screen: setup has one Talents button and no Keep button; Talents and Back move between the two screens", function()
  local c, ns = session()
  local L, Panels, Window = ns.L, ns.Panels, ns.Window
  c.slash("/kk")
  local setup = Panels.frames.setup
  eq(Panels.current(), "setup", "the setup panel")
  eq(#c.buttons(L.TALENTS), 1, "one Talents button")
  eq(#c.buttons(L.THE_KEEP), 0, "no button labelled The Keep")
  check(setup.keepButton == nil and Panels.frames.keep == nil and Panels.frames.tree == nil, "no Keep button, no old panels")
  local _, rel = setup.back:GetPoint(1)
  check(rel == setup.talents, "Back hangs under Talents")
  c.click(c.button(L.TALENTS))
  eq(Panels.current(), "talents", "Talents opens the Talents screen")
  eq(Window.screen, "talents", "the screen's name")
  local p = Panels.frames.talents
  eq(p.title:GetText(), L.TALENTS, "its title")
  eq(p.keepTitle:GetText(), L.THE_KEEP, "The Keep's head")
  c.click(p.back)
  eq(Panels.current(), "setup", "Back returns to setup")
  eq(Window.screen, "setup", "the setup screen")
  -- The end screen's Talents.
  c.click(setup.start)
  c.click(Panels.frames.draft.offers[1])
  for _ = 1, 20 do c.frame(STEP) end
  ns.Driver.getWorld().status = "lost"
  Window.refresh()
  c.click(c.button(L.TALENTS))
  eq(Panels.current(), "talents", "the end screen's Talents opens the Talents screen")
  eq(Window.screen, "talents", "its name")
  check(Window.mainMenu, "in the main menu")
  c.click(p.back)
  eq(Panels.current(), "setup", "Back returns to setup")
  check(setup.back:IsShown(), "and setup's Back returns to the end screen")
end)

-- Each size checks every node of the class's tree and every Keep icon.
T.eachClass("the Talents screen shows its tree left of the divider and The Keep right of it, at every window size",
  function(class)
  local sizes = 0
  for _, size in ipairs({ "default", "smallest" }) do
    local saved = size == "smallest" and { window = { point = "LEFT", relPoint = "LEFT", x = 40, y = 0, w = 1, h = 1 } }
      or nil
    local c, ns = session({ saved = saved, screenH = SCREEN_H })
    c.slash("/kk")
    c.slash("/kk class " .. class)
    eq(ns.Main.class(), class, class .. ": chosen")
    openTalents(c, ns)
    local p = ns.Panels.frames.talents
    local spec = ns.Main.spec()
    check(spec.nodeN > 0 and spec.keepN > 0, class .. ": a tree and The Keep")
    local icons = spec.nodeN + spec.keepN
    if size == "default" then
      -- The arena area of the default window: 251 by 255 units.
      local area = p.parent
      eq(("%.0f x %.0f"):format(area:GetWidth(), area:GetHeight()), "251 x 255", class .. ": the default arena area")
      eq(("%.3f"):format(p:GetScale()), "0.765", class .. ": the Talents screen's scale")
    else
      eq(p:GetScale(), 0.7, class .. ": the smallest window's scale")
    end
    checkLayout(c, ns, class .. " " .. size)
    eq(shownIcons(c, p), icons, class .. " " .. size .. ": the icons shown, one a node and a Keep node")
    sizes = sizes + 1
    if size == "default" then
      for _, wh in ipairs({ { 1000, 1000 }, { 100, 100 } }) do
        ns.Panels.layout(wh[1], wh[2])
        checkLayout(c, ns, class .. " " .. wh[1])
        eq(shownIcons(c, p), icons, class .. " " .. wh[1] .. ": the icons shown, one a node and a Keep node")
        sizes = sizes + 1
      end
      ns.Panels.layout(p.parent:GetWidth(), p.parent:GetHeight())
    end
    c.click(p.back)
    eq(ns.Panels.current(), "setup", class .. " " .. size .. ": Back")
  end
  eq(sizes, 4, "four sizes")
end)

test("talents screen: in a 251 by 255 area the Talents screen scales to 0.765 and the other panels to 0.797", function()
  local c, ns = session()
  c.slash("/kk")
  ns.Panels.layout(251, 255)
  local frames = ns.Panels.frames
  eq(frames.talents.kkW .. " x " .. frames.talents.kkH, "328 x 320", "the Talents screen's size")
  eq(("%.4f"):format(frames.talents:GetScale()), ("%.4f"):format(251 / 328), "the Talents screen's scale")
  eq(("%.3f"):format(frames.talents:GetScale()), "0.765", "0.765")
  local others = 0
  for name, p in pairs(frames) do
    if name ~= "talents" then
      eq(p.kkW .. " x " .. p.kkH, "280 x 320", name .. ": its size")
      eq(("%.3f"):format(p:GetScale()), "0.797", name .. ": its scale")
      others = others + 1
    end
  end
  eq(others, 3, "setup, the draft and the options")
  ns.Panels.layout(1000, 1000)
  for name, p in pairs(frames) do eq(p:GetScale(), 1, name .. ": at most 1") end
  ns.Panels.layout(100, 100)
  for name, p in pairs(frames) do eq(p:GetScale(), 0.7, name .. ": at least 0.7") end
end)

test("talents screen: every head, line, node, the divider and the strip's buttons sit at their place, in units from the top centre", function()
  local c, ns = legacySession({ screenH = SCREEN_H })
  c.slash("/kk")
  local p = openTalents(c, ns)
  local spec = ns.Main.spec()
  eq(ns.Main.class(), T.LEGACY, "the legacy set, whose tree has a node of no branch")
  for _, size in ipairs({ "default", "1000" }) do
    if size == "1000" then ns.Panels.layout(1000, 1000) end
    eq(anchor(p, p.title), "TOP 0,-10 GameFontNormalLarge", size .. ": the title")
    eq(anchor(p, p.className), "TOP -38,-30 GameFontNormal", size .. ": the class name")
    eq(anchor(p, p.keepTitle), "TOP 127,-30 GameFontNormal", size .. ": The Keep's head")
    local lines = {
      { p.treePoints, "-160..84,-44..-54 GameFontHighlightSmall", "the talent points line" },
      { p.heads[1], "-164..-80,-60..-70 GameFontNormalSmall", "head 1" },
      { p.heads[2], "-80..4,-60..-70 GameFontNormalSmall", "head 2" },
      { p.heads[3], "4..88,-60..-70 GameFontNormalSmall", "head 3" },
      { p.keepFree, "94..160,-44..-54 GameFontHighlightSmall", "the Keep points line" },
      { p.keepHint, "94..160,-56..-66 GameFontDisableSmall", "the Keep hint" },
    }
    for _, l in ipairs(lines) do eq(place(c, p, l[1]) .. " " .. l[1].font, l[2], size .. ": " .. l[3]) end
    eq(place(c, p, p.divider), "90..91,-28..-286", size .. ": the divider")
    local col = p.divider.color
    eq(("%.2f,%.2f,%.2f,%.2f"):format(col[1], col[2], col[3], col[4]), "0.50,0.50,0.50,0.50", "the divider's colour")
    eq(place(c, p, p.respecTree), "-160..-60,-292..-314", size .. ": Respec tree")
    eq(place(c, p, p.back), "-36..36,-292..-314", size .. ": Back")
    eq(place(c, p, p.respecKeep), "70..160,-292..-314", size .. ": Respec Keep")
    -- Node n of branch b: its top at (-38 + (b - 2) x 84, -74 - (n - 1) x 30).
    -- The nodes of no branch: one row centred on -38 under the deepest
    -- column, 38 apart.
    local count, deepest, loose = { [0] = 0, 0, 0, 0 }, 0, 0
    for i = 1, spec.nodeN do
      local b = spec.nodes[i].branch
      count[b] = count[b] + 1
      if b > 0 then deepest = math.max(deepest, count[b]) else loose = loose + 1 end
    end
    count = { [0] = 0, 0, 0, 0 }
    for i = 1, spec.nodeN do
      local b = spec.nodes[i].branch
      count[b] = count[b] + 1
      local x, y
      if b > 0 then
        x, y = -38 + (b - 2) * 84, -74 - (count[b] - 1) * 30
      else
        x, y = -38 + (count[0] - 1 - (loose - 1) / 2) * 38, -74 - deepest * 30 - 4
      end
      eq(place(c, p, p.nodes[i]), ("%.0f..%.0f,%.0f..%.0f"):format(x - 12, x + 12, y, y - 24), size .. ": node " .. i)
    end
    eq(deepest .. " " .. loose, "6 1", "the legacy set: six nodes in the deepest branch, one of no branch")
    eq(place(c, p, p.nodes[6]), "-134..-110,-224..-248", size .. ": the deepest branch's last node")
    eq(place(c, p, p.nodes[16]), "-50..-26,-258..-282", size .. ": the node of no branch")
  end
end)

test("talents screen: a tree node spends class points and a Keep rank Keep points; each Respec refunds its own pool only", function()
  local c, ns = session()
  local L, Main, P = ns.L, ns.Main, ns.Sim.Progress
  c.slash("/kk")
  c.slash("/kk grant 6")
  local p = openTalents(c, ns)
  local spec, profile, class = Main.spec(), Main.profile(), Main.class()
  local function free()
    local e, s = P.points(spec, profile, class)
    local ke, ks = P.keepPoints(spec, profile)
    return e - s, ke - ks
  end
  local function lines()
    local tree, keep = free()
    eq(p.treePoints:GetText(), L.TALENT_POINTS_FMT:format(tree, spec.pointsPerLevel, 1), "the talent points line")
    eq(p.keepFree:GetText(), L.KEEP_FREE_FMT:format(keep), "the Keep points line")
  end
  lines()
  check(not p.respecTree.enabled and not p.respecKeep.enabled, "nothing spent: both Respecs off")
  local node
  for i = 1, spec.nodeN do
    if not node and P.whyNot(spec, profile, class, i) == nil then node = i end
  end
  c.click(p.nodes[node])
  local tree, keep = free()
  eq(tree .. " " .. keep, (6 - spec.nodes[node].cost) .. " 6", "the node spends class points only")
  lines()
  check(p.respecTree.enabled and not p.respecKeep.enabled, "Respec tree on, Respec Keep off")
  c.click(p.keepIcons[2])
  tree, keep = free()
  eq(tree .. " " .. keep, (6 - spec.nodes[node].cost) .. " 5", "the Keep rank spends Keep points only")
  lines()
  check(p.respecTree.enabled and p.respecKeep.enabled, "both on")
  c.click(p.respecKeep)
  tree, keep = free()
  eq(tree .. " " .. keep, (6 - spec.nodes[node].cost) .. " 6", "Respec Keep refunds the Keep only")
  check(P.class(profile, class).nodes > 0, "the node stays")
  check(p.respecTree.enabled and not p.respecKeep.enabled, "Respec Keep off once nothing is spent in it")
  lines()
  c.click(p.keepIcons[1])
  c.click(p.respecTree)
  tree, keep = free()
  eq(tree .. " " .. keep, "6 5", "Respec tree refunds the tree only")
  eq(P.keepRank(spec, profile, 1), 1, "the Keep rank stays")
  check(not p.respecTree.enabled and p.respecKeep.enabled, "Respec tree off once nothing is spent in it")
  lines()
end)

test("talents screen: a Keep icon's border is idle, owned, open or shut in that order, and its corner reads rank/max", function()
  local c, ns = session()
  local Main = ns.Main
  c.slash("/kk")
  local p = openTalents(c, ns)
  local spec = Main.spec()
  eq(spec.keepN, 4, "Fortitude, Stoneskin, Refresh, Banish")
  local function state()
    local out = {}
    for i = 1, spec.keepN do
      local b = p.keepIcons[i]
      local name
      for k, v in pairs(BORDER) do
        if v == borderOf(b) then name = k end
      end
      out[i] = ("%s %s %s"):format(b.corner:GetText(), tostring(name), b.icon.desaturated and "grey" or "colour")
    end
    return table.concat(out, ", ")
  end
  eq(state(), "0/5 shut grey, 0/5 shut grey, 0/3 shut grey, 0/3 shut grey", "nothing to spend")
  c.slash("/kk grant 3")
  eq(state(), "0/5 open grey, 0/5 open grey, 0/3 open grey, 0/3 open grey", "points to spend")
  for _ = 1, 3 do c.click(p.keepIcons[3]) end
  eq(state(), "0/5 shut grey, 0/5 shut grey, 3/3 owned colour, 0/3 shut grey", "Refresh at full ranks, in use")
  -- A +1 run uses 4 Keep points, taken in content order.
  c.slash("/kk grant 7")
  for _ = 1, 5 do c.click(p.keepIcons[1]) end
  eq(state(), "5/5 idle colour, 0/5 open grey, 3/3 idle colour, 0/3 open grey", "idle before owned")
  c.click(p.keepIcons[2])
  eq(state(), "5/5 idle colour, 1/5 idle colour, 3/3 idle colour, 0/3 open grey", "idle before open")
  -- A higher level gives the cap room for every rank bought.
  c.slash("/kk unlock 3")
  c.click(ns.Panels.frames.talents.back)
  c.click(ns.Panels.frames.setup.up)
  c.click(ns.Panels.frames.setup.up)
  eq(Main.level(), 3, "keystone +3")
  openTalents(c, ns)
  eq(state(), "5/5 owned colour, 1/5 open colour, 3/3 owned colour, 0/3 open grey", "every rank in use at +3")
end)

test("talents screen: the Keep's cap, in the tooltip and the borders, counts the highest level any class has claimed a milestone at", function()
  local c, ns = session()
  local L, Main, P = ns.L, ns.Main, ns.Sim.Progress
  local tip = recordTips(ns)
  c.slash("/kk")
  local spec, profile = Main.spec(), Main.profile()
  P.claim(profile, "MAGE", 3, 1000, true)
  c.slash("/kk grant 20")
  local p = openTalents(c, ns)
  eq(Main.class() .. " +" .. Main.level(), "SHAMAN +1", "the Shaman at +1")
  local _, _, top = P.keepPoints(spec, profile)
  eq(top, 3, "a milestone claimed at +3, by another class")
  for _ = 1, 5 do c.click(p.keepIcons[1]) end
  for _ = 1, 5 do c.click(p.keepIcons[2]) end
  for _ = 1, 3 do c.click(p.keepIcons[3]) end
  -- 13 points bought against a cap of 12 at +1: Refresh takes 2 of its 3.
  local cap = L.KEEP_CAP_TIP_FMT:format(1, 12)
  local want = { BORDER.owned, BORDER.owned, BORDER.idle, BORDER.open }
  for i = 1, spec.keepN do
    eq(borderOf(p.keepIcons[i]), want[i], "Keep icon " .. i .. "'s border")
    c.hover(p.keepIcons[i])
    local last = tip.lines[#tip.lines]
    eq(last.text .. "|" .. last.color, cap .. "|" .. GREY, "Keep icon " .. i .. ": a +1 run uses up to 12")
    local idle, prefix = nil, L.KEEP_IDLE_TIP_FMT:match("^[^%%]*")
    for _, l in ipairs(tip.lines) do
      if l.text:sub(1, #prefix) == prefix then idle = l.text end
    end
    eq(idle, i == 3 and L.KEEP_IDLE_TIP_FMT:format(2) or nil, "Keep icon " .. i .. ": its idle line")
  end
end)

test("talents screen: the tooltips of a node, a Keep icon, both Respecs and the Talents button, and the next-run line", function()
  local c, ns = session()
  local L, Main, Panels = ns.L, ns.Main, ns.Panels
  local tip = recordTips(ns)
  c.slash("/kk")
  local setup = Panels.frames.setup
  c.hover(setup.talents)
  eq(tip.title, L.TALENTS, "the Talents button's title")
  eq(table.concat(tipLines(tip), " / "), L.TALENTS_TIP .. "|" .. WHITE, "and its line")
  check(tip.owner == setup.talents, "on the button")
  check(not c.tooltip.shown, "leaving the button hides its tooltip")
  c.slash("/kk grant 10")
  local p = openTalents(c, ns)
  local spec = Main.spec()
  for _ = 1, 5 do c.click(p.keepIcons[1]) end
  -- Fortitude 5 at +1: every rank bought, 4 in use.
  c.hover(p.keepIcons[1])
  eq(tip.title, L.KEEP_1, "the Keep icon's title")
  eq(table.concat(tipLines(tip), " / "), table.concat({
    L.KEEP_1_FACE .. "|" .. WHITE,
    L.KEEP_COST_FMT:format(1) .. "|" .. GREY,
    L.KEEP_RANK_TIP_FMT:format(5, 5) .. "|" .. GOLD,
    L.KEEP_MAX .. "|" .. GOLD,
    L.KEEP_IDLE_TIP_FMT:format(4) .. "|" .. RED,
    L.KEEP_CAP_TIP_FMT:format(1, 4) .. "|" .. GREY,
  }, " / "), "an idle Keep icon's lines")
  c.hover(p.keepIcons[4])
  eq(table.concat(tipLines(tip), " / "), table.concat({
    L.KEEP_4_FACE .. "|" .. WHITE,
    L.KEEP_COST_FMT:format(1) .. "|" .. GREY,
    L.KEEP_RANK_TIP_FMT:format(0, 3) .. "|" .. GOLD,
    L.KEEP_BUY .. "|" .. GREEN,
    L.KEEP_CAP_TIP_FMT:format(1, 4) .. "|" .. GREY,
  }, " / "), "a Keep icon a rank can be bought on")
  c.click(p.keepIcons[4])
  eq(tip.lines[3].text, L.KEEP_RANK_TIP_FMT:format(1, 3), "a click shows the tooltip again with the new rank")
  for _ = 1, 4 do c.click(p.keepIcons[2]) end
  c.hover(p.keepIcons[3])
  eq(tip.lines[4].text .. "|" .. tip.lines[4].color, L.NODE_POINTS .. "|" .. RED, "no point left")
  c.hover(p.respecTree)
  eq(tip.title, L.RESPEC_TREE, "Respec tree's title")
  eq(table.concat(tipLines(tip), " / "), L.RESPEC_TREE_TIP_FMT:format(L.CLASS_SHAMAN) .. "|" .. WHITE,
    "names the class's tree")
  c.hover(p.respecKeep)
  eq(tip.title, L.RESPEC_KEEP, "Respec Keep's title")
  eq(table.concat(tipLines(tip), " / "), L.RESPEC_KEEP_TIP .. "|" .. RED, "names The Keep, every class")
  c.hover(p.nodes[1])
  eq(tip.title, L["NODE_SHAMAN_" .. spec.nodes[1].id], "a node's title")

  -- No line about the next run while no run is in progress.
  local owners = { p.nodes[1], p.keepIcons[1], p.respecTree, p.respecKeep }
  local function nextRun(what, want)
    for i, b in ipairs(owners) do
      c.hover(b)
      local last = tip.lines[#tip.lines]
      eq(last.text == L.NEXT_RUN and last.color == RED, want, what .. ": tooltip " .. i)
      local n = 0
      for _, l in ipairs(tip.lines) do
        if l.text == L.NEXT_RUN then n = n + 1 end
      end
      eq(n, want and 1 or 0, what .. ": next-run lines on tooltip " .. i)
    end
  end
  nextRun("no run", false)
  -- A run in progress: pause, Main menu, Talents.
  c.click(p.back)
  c.click(setup.start)
  c.click(Panels.frames.draft.offers[1])
  for _ = 1, 20 do c.frame(STEP) end
  c.click(c.button(L.PAUSE))
  c.click(c.button(L.MAIN_MENU))
  openTalents(c, ns)
  check(Main.runInProgress(), "a run in progress")
  nextRun("in a run", true)
  -- Buying and respec during the run change the profile, and show the line
  -- at the moment of the click; the run keeps its header and its state.
  local P, profile, class = ns.Sim.Progress, Main.profile(), Main.class()
  local world = ns.Driver.getWorld()
  local before = world.header.keep[1]
  local header, hash, tick = T.fp(world.header), ns.Sim.hash(world), world.tick
  local function keepRanks()
    local n = 0
    for i = 1, spec.keepN do n = n + P.keepRank(spec, profile, i) end
    return n
  end
  check(keepRanks() > 0, "Keep ranks bought before the run")
  c.click(p.respecKeep)
  eq(tip.lines[#tip.lines].text, L.NEXT_RUN, "the click shows the line again")
  eq(keepRanks(), 0, "Respec Keep refunds every rank during the run")
  check(not p.respecKeep.enabled, "and turns off")
  local node
  for i = 1, spec.nodeN do
    if not node and P.whyNot(spec, profile, class, i) == nil then node = i end
  end
  c.click(p.nodes[node])
  check(P.class(profile, class).nodes > 0, "a node bought during the run")
  eq(tip.lines[#tip.lines].text, L.NEXT_RUN, "a node bought during the run says so")
  c.click(p.respecTree)
  eq(P.class(profile, class).nodes, 0, "Respec tree refunds the tree during the run")
  eq(tip.lines[#tip.lines].text, L.NEXT_RUN, "and says so")
  c.click(p.keepIcons[1])
  eq(tip.lines[#tip.lines].text, L.NEXT_RUN, "a buy during the run says so")
  eq(P.keepRank(spec, profile, 1), 1, "the rank is bought")
  eq(world.header.keep[1], before, "the run keeps its header")
  eq(T.fp(world.header), header, "the whole header")
  eq(ns.Sim.hash(world), hash, "the run's state")
  eq(world.tick, tick, "and its tick")
  -- The run over: the end screen's Talents shows no such line.
  c.click(p.back)
  c.click(setup.back)
  world.status = "lost"
  ns.Window.refresh()
  c.click(c.button(L.TALENTS))
  nextRun("after the run", false)
end)

test("talents screen: a content of 8 Keep nodes lays them out two per row inside the Keep's column", function()
  local c, ns = session({ screenH = SCREEN_H })
  local set = deepCopy(ns.Content.sets.SHAMAN)
  for id = #set.keep + 1, 8 do
    set.keep[id] = { id = id, ranks = 1, cost = 1, icon = 134493 }
    ns.L["KEEP_" .. id], ns.L["KEEP_" .. id .. "_FACE"] = "Node " .. id, "+1 per rank"
  end
  ns.Content.sets.SHAMAN = set
  c.slash("/kk")
  local p = openTalents(c, ns)
  local spec = ns.Main.spec()
  eq(spec.keepN, 8, "eight Keep nodes")
  for _, wh in ipairs({ { 251, 255 }, { 1000, 1000 }, { 100, 100 } }) do
    ns.Panels.layout(wh[1], wh[2])
    checkLayout(c, ns, "8 nodes at " .. wh[1])
    local s = p:GetEffectiveScale()
    local pl, pr, _, pt = sides(c, p)
    local mid = (pl + pr) / 2
    local spots = {}
    for j = 1, 8 do
      local l, r, _, t = sides(c, p.keepIcons[j])
      spots[j] = ("%.0f,%.0f"):format(((l + r) / 2 - mid) / s, (t - pt) / s)
    end
    eq(table.concat(spots, " "), "109,-74 145,-74 109,-104 145,-104 109,-134 145,-134 109,-164 145,-164",
      wh[1] .. ": two per row")
  end
  -- A class whose content has fewer Keep nodes hides the icons past them.
  c.slash("/kk class mage")
  if ns.Panels.current() ~= "talents" then openTalents(c, ns) end
  eq(ns.Main.spec().keepN, 4, "the Mage's four Keep nodes")
  local shown = {}
  for j = 1, 8 do shown[j] = p.keepIcons[j]:IsShown() and "shown" or "hidden" end
  eq(table.concat(shown, " "), "shown shown shown shown hidden hidden hidden hidden", "icons 5 to 8 hidden")
  checkLayout(c, ns, "the Mage after 8 nodes")
  -- Seven nodes or fewer: one column.
  local c2, ns2 = session({ screenH = SCREEN_H })
  c2.slash("/kk")
  local p2 = openTalents(c2, ns2)
  local pl, pr, _, pt = sides(c2, p2)
  local s = p2:GetEffectiveScale()
  for j = 1, ns2.Main.spec().keepN do
    local l, r, _, t = sides(c2, p2.keepIcons[j])
    eq(("%.0f,%.0f"):format(((l + r) / 2 - (pl + pr) / 2) / s, (t - pt) / s), "127," .. (-74 - (j - 1) * 30),
      "four nodes: one column, node " .. j)
  end
end)

test("talents screen: a tree of fewer nodes, shown after a full one, hides the node buttons past its own", function()
  local c, ns = legacySession({ screenH = SCREEN_H })
  local p = openTalents(c, ns)
  local full = ns.Main.spec()
  eq(full.nodeN, 16, "the legacy set's sixteen nodes")
  eq(shownIcons(c, p), full.nodeN + full.keepN, "the full tree's icons")
  -- The legacy set with its tree cut to its first 14 nodes, offered under
  -- its own key, so that the screen lays out a second, smaller tree.
  local set = deepCopy(ns.Content.sets[T.LEGACY])
  local tree = {}
  for _, node in ipairs(set.tree) do
    if node.id <= 14 then tree[#tree + 1] = node end
  end
  set.tree = tree
  ns.Content.sets.FX_SMALLTREE = set
  local classes = ns.Content.classes
  classes[#classes + 1] = "FX_SMALLTREE"
  c.slash("/kk class fx_smalltree")
  eq(ns.Main.class(), "FX_SMALLTREE", "the smaller tree chosen")
  if ns.Panels.current() ~= "talents" then openTalents(c, ns) end
  local small = ns.Main.spec()
  eq(small.nodeN, 14, "fourteen nodes")
  eq(shownIcons(c, p), small.nodeN + small.keepN, "the smaller tree's icons only")
  local hidden = {}
  for i = small.nodeN + 1, full.nodeN do hidden[#hidden + 1] = p.nodes[i]:IsShown() and "shown" or "hidden" end
  eq(table.concat(hidden, " "), "hidden hidden", "nodes 15 and 16 hidden")
end)

test("talents screen: every shared line and button label fits its box, with two-digit numbers", function()
  local c, ns = session()
  local L = ns.L
  c.slash("/kk")
  openTalents(c, ns)
  local n = 0
  -- text in a font of px pixels fits box units.
  local function fits(text, px, box, what)
    local w = textUnits(text, px)
    check(w <= box + E, ("%s: %q takes about %.0f units, in %.0f"):format(what, text, w, box))
    n = n + 1
  end
  fits(L.TALENTS, 16, 328, "the title")
  fits(L.TALENT_POINTS_FMT:format(99, 99, 99), 10, 244, "the talent points line")
  fits(L.THE_KEEP, 12, 66, "The Keep's head")
  fits(L.KEEP_FREE_FMT:format(99), 10, 66, "the Keep points line")
  fits(L.KEEP_HINT, 10, 66, "the Keep hint")
  -- Button labels in the template's 12 px font.
  fits(L.RESPEC_TREE, 12, 100, "Respec tree")
  fits(L.BACK, 12, 72, "Back")
  fits(L.RESPEC_KEEP, 12, 90, "Respec Keep")
  eq(n, 8, "every text")
end)

T.eachClass("the Talents screen's class name and heads fit their boxes", function(class)
  local c, ns = session()
  local L = ns.L
  c.slash("/kk")
  c.slash("/kk class " .. class)
  eq(ns.Main.class(), class, class .. ": chosen")
  openTalents(c, ns)
  local n = 0
  local name = rawget(L, "CLASS_" .. class)
  check(name, class .. ": a class name")
  local w = textUnits(name, 12)
  check(w <= 244 + E, ("%s: the class name %q takes about %.0f units, in 244"):format(class, name, w))
  n = n + 1
  -- A head's 10 px text takes up to 6.4 units a character on the client
  -- ("Marksmanship" is wider than 76 units), more than textUnits counts.
  for b = 1, 3 do
    local head = rawget(L, "BRANCH_" .. class .. "_" .. b)
    check(head, class .. ": head " .. b)
    check(#head * 6.4 <= 84 + E, ("%s: head %d %q takes up to %.0f units, in 84"):format(class, b, head, #head * 6.4))
    n = n + 1
  end
  eq(n, 4, "every text")
end)

test("talents screen: an idle Keep icon tells its idle ranks, shows its face in full in its tooltip, and the icons never overlap", function()
  local c, ns = session()
  local L, Main = ns.L, ns.Main
  local tip = recordTips(ns)
  c.slash("/kk")
  local spec, profile = Main.spec(), Main.profile()
  -- A rank this level cannot use.
  profile.keep.ranks[spec.keep[1].id] = spec.keep[1].ranks
  local p = openTalents(c, ns)
  eq(borderOf(p.keepIcons[1]), BORDER.idle, "the idle border")
  for _, wh in ipairs({ { 1000, 1000 }, { 100, 100 } }) do
    ns.Panels.layout(wh[1], wh[2])
    checkLayout(c, ns, "idle at " .. wh[1])
  end
  c.hover(p.keepIcons[1])
  eq(tip.lines[1].text, L["KEEP_" .. spec.keep[1].id .. "_FACE"], "the face in full")
  local idle = L.KEEP_IDLE_TIP_FMT:format(4)
  local found
  for _, l in ipairs(tip.lines) do
    if l.text == idle then found = l.color end
  end
  eq(found, RED, "the idle ranks, in red")
  c.hover(p.keepIcons[2])
  for _, l in ipairs(tip.lines) do check(l.text ~= idle, "no idle line on a node in use") end
end)
