-- UI/Bars.lua on the mock client, under UI/Board.lua: the health bars
-- over flagged entities, the boss's strip on the board's top edge, and
-- what a steady frame costs.

local T = ...
local Sim, D = T.Sim, T.D
local World = Sim.World
local test, eq, check = T.test, T.eq, T.check

local SIDE = 500
local ENEMY = 60

-- The board with Bars on a mock client, its strip text in a format of
-- its own, each texture keeping its pixel snapping. Returns Board, Bars
-- and the client.
local function barsOn()
  local c = T.client()
  local Texture = getmetatable(c.env.CreateFrame("Frame", nil, c.UIParent):CreateTexture())
  function Texture:SetSnapToPixelGrid(on) self.snap = on end
  function Texture:SetTexelSnappingBias(bias) self.snapBias = bias end
  local bns = {
    Content = { visual = { [1] = { r = 120, g = 160, b = 255 }, [ENEMY] = { r = 200, g = 60, b = 60 } } },
    L = { TOWER_HP_FMT = "%.0f of %.0f" },
  }
  c.load("UI/Board.lua", bns)
  c.load("UI/Bars.lua", bns)
  bns.Board.create(c.UIParent):SetSize(SIDE, SIDE)
  bns.Board.frame:SetPoint("CENTER", c.UIParent, "CENTER", 0, 0)
  bns.Board.setTime(1)
  return bns.Board, bns.Bars, c
end

-- The tower in slot 1, an elite in slot 2, the boss in slot 3, then
-- regular enemies.
local function world(regulars)
  local n = 3 + regulars
  local ent = { count = n, alive = {}, id = {}, kind = {}, team = {}, x = {}, y = {}, radius = {},
    flags = {}, hp = {}, maxHp = {} }
  for i = 1, n do
    ent.alive[i], ent.id[i] = true, 200 + i
    ent.kind[i] = i == 1 and 1 or ENEMY
    ent.team[i] = i == 1 and World.TEAM_KEEP or World.TEAM_ENEMY
    ent.x[i], ent.y[i], ent.radius[i] = (i % 8 - 4) * 3072, (math.floor(i / 8) - 2) * 3072, i <= 3 and 1024 or 512
    ent.flags[i] = i == 2 and D.FLAG_ELITE or i == 3 and D.FLAG_BOSS or 0
    ent.hp[i], ent.maxHp[i] = 300, 400
  end
  ent.hp[3], ent.maxHp[3] = 1500, 6000
  return { arenaHalf = World.ARENA_HALF, tick = 10, ent = ent, towerSlot = 1 }
end

-- The shown OVERLAY textures under the board, split into the entity bars'
-- backs and the strip's back (the one anchored on two points to the top).
local function overlays(c, board)
  local backs, strip = {}, nil
  for _, r in ipairs(c.regions) do
    if r.kind == "Texture" and c.under(r, board) and r:IsVisible() and r.layer == "OVERLAY" and r.sublevel == 0 then
      if #r.points == 2 then strip = r else backs[#backs + 1] = r end
    end
  end
  return backs, strip
end

-- The fill anchored on back.
local function fillOf(c, back)
  for _, r in ipairs(c.regions) do
    if r.kind == "Texture" and r.points[1] and r.points[1].rel == back then return r end
  end
end

local function width(c, r)
  local _, _, w = c.rect(r)
  return w
end

local function stripText(c, board)
  for _, r in ipairs(c.regions) do
    if r.kind == "FontString" and c.under(r, board) and r:IsVisible() then return r end
  end
end

test("bars: one elite, the boss and 20 regular enemies draw 2 bars and the boss's strip", function()
  local Board, Bars, c = barsOn()
  local w = world(20)
  Board.render(w, 1)
  local backs, strip = overlays(c, Board.frame)
  eq(#backs, 2, "two entity bars")
  eq(Bars.shown(), 2, "two bars in use")
  check(strip, "the boss's strip")
  for _, back in ipairs(backs) do
    eq(back.points[1].point, "BOTTOMLEFT", "a bar anchors by its bottom left")
  end
  eq(c.drawn(Board.frame), 23, "the entities' count is unchanged by the bars")
  local text = stripText(c, Board.frame)
  eq(text and text:GetText(), "1500 of 6000", "the boss's health")
  -- The strip spans the board's top edge.
  local sl, sb, sw, sh = c.rect(strip)
  local bl, bb, bw, bh = c.rect(Board.frame)
  check(sl > bl and sl + sw < bl + bw, "inside the board's width")
  check(sb + sh <= bb + bh and sb + sh > bb + bh - 10, "at the board's top")
  check(sw > bw * 0.9, "along most of the edge")
end)

test("bars: a bar sits over its entity, as wide as it and at least 8, filled to its share of health", function()
  local Board, _, c = barsOn()
  local w = world(0)
  w.ent.hp[2] = 100
  w.ent.radius[2] = 128
  Board.render(w, 1)
  local backs, strip = overlays(c, Board.frame)
  local scale = SIDE / (2 * w.arenaHalf)
  for _, back in ipairs(backs) do
    local slot = back.w == 8 and 2 or 3
    local px = math.max(2, w.ent.radius[slot] * 2 * scale)
    eq(back.w, math.max(8, px), "slot " .. slot .. ": its width")
    local l, b = c.rect(back)
    local cx, cy = Board.frame:GetCenter()
    local ex, ey = cx + w.ent.x[slot] * scale, cy + w.ent.y[slot] * scale
    check(b >= ey + px / 2 and b < ey + px / 2 + 4, "slot " .. slot .. ": just above its square")
    check(math.abs(l + back.w / 2 - ex) < 1e-6, "slot " .. slot .. ": centred on it")
    local share = w.ent.hp[slot] / w.ent.maxHp[slot]
    local fill = fillOf(c, back)
    check(math.abs(width(c, fill) - width(c, back) * share) <= 1, "slot " .. slot .. ": the fill's share")
  end
  local fill = fillOf(c, strip)
  check(math.abs(width(c, fill) - width(c, strip) * 0.25) <= 1, "the strip's share")
  -- A hit moves the fill.
  w.ent.hp[3] = 3000
  Board.render(w, 1)
  check(math.abs(width(c, fill) - width(c, strip) * 0.5) <= 1, "the strip after a heal")
  eq(stripText(c, Board.frame):GetText(), "3000 of 6000", "its text")
end)

-- The back's height, and its fill drawn over it from its left edge.
local function checkPair(c, back, h, what)
  local fill = fillOf(c, back)
  check(fill, what .. ": a fill")
  local _, _, _, bh = c.rect(back)
  eq(bh, h, what .. ": its height")
  check(fill.layer == back.layer and fill.sublevel > back.sublevel, what .. ": the fill over its back")
  eq(#fill.points, 2, what .. ": the fill's anchors")
  for k, name in ipairs({ "TOPLEFT", "BOTTOMLEFT" }) do
    local p = fill.points[k]
    check(p.point == name and p.relPoint == name and p.rel == back and p.x == 0 and p.y == 0,
      what .. ": the fill on its back's " .. name)
  end
  local fl, fb, _, fh = c.rect(fill)
  local bl, bb = c.rect(back)
  eq(fl, bl, what .. ": drains toward its left edge")
  check(fb == bb and fh == bh, what .. ": as high as its back")
  for _, t in ipairs({ back, fill }) do
    check(t.snap == false and t.snapBias == 0, what .. ": not snapped to the pixel grid")
  end
end

test("bars: a bar is 3 high and the strip 6, each fill over its back and anchored on its left", function()
  local Board, _, c = barsOn()
  local w = world(0)
  w.ent.hp[2] = 100
  Board.render(w, 1)
  local backs, strip = overlays(c, Board.frame)
  eq(#backs, 2, "two bars")
  for i, back in ipairs(backs) do checkPair(c, back, 3, "bar " .. i) end
  check(strip, "the strip")
  checkPair(c, strip, 6, "the strip")
end)

test("bars: a bar leaves with its entity, the strip with the boss and with a reset", function()
  local Board, Bars, c = barsOn()
  local w = world(4)
  Board.render(w, 1)
  eq(#overlays(c, Board.frame), 2, "both bars")
  w.ent.alive[2] = false
  Board.render(w, 1)
  local backs, strip = overlays(c, Board.frame)
  eq(#backs, 1, "the elite's bar gone")
  eq(Bars.shown(), 1, "back in the pool")
  check(strip, "the strip stays")
  w.ent.alive[3] = false
  Board.render(w, 1)
  backs, strip = overlays(c, Board.frame)
  eq(#backs, 0, "the boss's bar gone")
  check(not strip, "the strip gone with the boss")
  check(not stripText(c, Board.frame), "and its text")
  w.ent.alive[2], w.ent.alive[3] = true, true
  Board.render(w, 1)
  backs, strip = overlays(c, Board.frame)
  check(#backs == 2 and strip, "both back")
  Board.reset()
  backs, strip = overlays(c, Board.frame)
  check(#backs == 0 and not strip, "nothing after a reset")
  eq(Bars.shown(), 0, "every bar free")
  -- A slot that a new entity takes gets a fresh bar.
  w.ent.id[2] = 999
  w.ent.hp[2] = 40
  Board.render(w, 1)
  backs = overlays(c, Board.frame)
  eq(#backs, 2, "both again after the reset")
end)

test("bars: at most 16 bars, and a steady frame sets no width, anchor or text", function()
  local Board, Bars, c = barsOn()
  local w = world(30)
  for i = 4, w.ent.count do w.ent.flags[i] = D.FLAG_ELITE end
  Board.capture(w)
  Board.render(w, 1)
  eq(Bars.shown(), 16, "the pool's cap")
  eq(#overlays(c, Board.frame), 16, "16 drawn")
  c.resetCalls()
  Board.render(w, 1)
  for name, k in pairs(c.calls) do eq(k, 0, name .. " calls on a steady frame") end
  -- Two hits, on an elite and on the boss: their fills, the strip's and
  -- its text, and no anchor.
  c.resetCalls()
  w.ent.hp[5] = 200
  w.ent.hp[3] = 1400
  Board.render(w, 1)
  eq(c.calls.SetWidth, 3, "the two fills and the strip's")
  eq(c.calls.SetText, 1, "the strip's text")
  eq(c.calls.SetPoint, 0, "nothing moved")
end)

test("bars: the boss's strip reads Defs.FLAG_BOSS, and an elite with both flags shows it", function()
  local Board, _, c = barsOn()
  local w = world(0)
  w.ent.flags[3] = D.FLAG_ELITE
  Board.render(w, 1)
  local _, strip = overlays(c, Board.frame)
  check(not strip, "no boss, no strip")
  w.ent.flags[2] = D.FLAG_ELITE + D.FLAG_BOSS
  Board.render(w, 1)
  _, strip = overlays(c, Board.frame)
  check(strip, "the strip")
  eq(stripText(c, Board.frame):GetText(), "300 of 400", "the flagged entity's health")
end)
