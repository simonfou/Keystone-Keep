-- UI/Tower.lua on the mock client: the tower's state badge and opacity,
-- the ring of a running ultimate, the counters' icons and bars, and the
-- looks in Content/Looks.lua against each class's content.

local T = ...
local Sim, ns = T.Sim, T.ns
local test, eq, check = T.test, T.eq, T.check

local RING_FILE = 130924
-- The counters' sizes as the plan the player approved draws them ("one icon
-- of the same size with its number"), as shares of the tower's side: an
-- icon of 21 px on a 34-unit tower at 1.2 px a unit, 0.12 apart, its top
-- 0.46 under the tower, a count in 12-unit type on that tower, and a Rage
-- bar of 2.5 by 0.2.
local ICON, GAP, TOP, COUNT = 0.516, 0.12, 0.46, 12 / 34
local BAR_WIDE, BAR_HIGH = 2.5, 0.2
local LAYER_RANK = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4, HIGHLIGHT = 5 }

local function near(a, b, what)
  check(math.abs(a - b) < 1e-6, ("%s: %.6f, expected %.6f"):format(what, a, b))
end

-- The board and the tower overlay on a mock client, with the addon's
-- content (or content) and simulation.
local function towerOn(content)
  local c = T.client()
  local bns = { Content = content or ns.Content, Sim = Sim }
  c.load("UI/Board.lua", bns)
  c.load("UI/Tower.lua", bns)
  local Board = bns.Board
  Board.create(c.UIParent):SetSize(500, 500)
  Board.frame:SetPoint("CENTER", c.UIParent, "CENTER", 0, 0)
  Board.setTime(1)
  return Board, c, bns.Tower
end

-- The overlay's regions under the board: the badge (anchored by its bottom
-- right corner to the tower's centre) and its two edge textures (anchored
-- to the badge, the black one over the gold), the ring (the round mask on
-- two anchors), the bars (a back anchored by its top, its fill anchored to
-- the back's left edge), the counters' icons (anchored by their top left
-- corner to the tower's bottom edge) and each one's edge and count
-- (anchored to the icon), shown or not.
local function parts(c, Board)
  local out = { bars = {}, icons = {}, edges = {}, edgeOf = {}, countOf = {} }
  local backs = {}
  for _, r in ipairs(c.regions) do
    local p = r.points
    if r.kind == "Texture" and #p == 2 and p[1].point == "TOPLEFT" and type(p[1].rel) == "table"
      and p[1].rel.kind == "Texture" and p[1].relPoint == "TOPLEFT" then
      backs[p[1].rel] = r
    end
  end
  for _, r in ipairs(c.regions) do
    if c.under(r, Board.frame) then
      local p = r.points
      if r.kind == "FontString" and #p == 1 and p[1].point == "BOTTOMRIGHT" then
        out.countOf[p[1].rel] = r
      elseif r.kind ~= "Texture" then
      elseif #p == 2 and p[1].point == "BOTTOMRIGHT" and p[1].relPoint == "CENTER" then
        out.badge = r
      elseif #p == 2 and r.file == RING_FILE then
        out.ring = r
      elseif #p == 2 and p[1].rel == out.badge then
        out.edges[#out.edges + 1] = r
      elseif #p == 1 and p[1].point == "TOPLEFT" and p[1].relPoint == "BOTTOM" then
        out.icons[#out.icons + 1] = r
      elseif #p == 1 and p[1].point == "TOP" and backs[r] then
        out.bars[#out.bars + 1] = { back = r, fill = backs[r] }
      end
    end
  end
  for icon, edge in pairs(backs) do out.edgeOf[icon] = edge end
  return out
end

local function colour(t)
  return ("%.0f,%.0f,%.0f"):format(t.color[1] * 255, t.color[2] * 255, t.color[3] * 255)
end
local FULL = "255,209,64"

-- The shown counters' icons, left to right.
local function shownIcons(c, Board)
  local list = {}
  for _, t in ipairs(parts(c, Board).icons) do
    if t:IsVisible() then list[#list + 1] = t end
  end
  table.sort(list, function(a, b) return a.points[1].x < b.points[1].x end)
  return list
end

-- The badge's icon, or nil while it is hidden.
local function badgeIcon(c, Board)
  local b = parts(c, Board).badge
  return b and b:IsVisible() and b.file or nil
end

-- The tower's entity texture.
local function towerTexture(c, Board, w)
  local id = w.ent.id[w.towerSlot]
  for _, r in ipairs(c.regions) do
    if r.kind == "Texture" and c.under(r, Board.frame) and r.kkId == id then return r end
  end
end

-- The shown counts, left to right, a * on one whose edge is gold (full).
local function counts(c, Board)
  local p, out = parts(c, Board), {}
  for k, t in ipairs(shownIcons(c, Board)) do
    local count, edge = p.countOf[t], p.edgeOf[t]
    check(count:IsVisible() and edge:IsVisible(), "an icon with its count and its edge")
    out[k] = count.text .. (colour(edge) == FULL and "*" or "")
  end
  return table.concat(out, " ")
end

-- The tower's mouse area and the one under it, in the order made.
local function mouseAreas(c)
  local out = {}
  for _, f in ipairs(c.frames) do
    if f.mouse and f.scripts.OnEnter then out[#out + 1] = f end
  end
  return out[1], out[2]
end

local function newRun(class, header)
  header = header or {}
  header.seed, header.keystone, header.class = header.seed or 3, header.keystone or 1, class
  return Sim.newRun(header)
end

-- Picks the run's first starter, closing the opening draft.
local function start(w)
  for c = 1, w.spec.cardN do
    local card = w.spec.cards[c]
    if card.starter == 1 and card.hidden == 0 then
      T.own(w, card.id)
      return card.id
    end
  end
end

local function stepUntil(w, cond, limit)
  for _ = 1, limit or 2000 do
    if cond() then return true end
    Sim.step(w)
    Sim.drainEvents(w, function() end)
  end
  return cond()
end

local function buffLeft(w, id)
  return Sim.Buff.left(w, w.spec.buffIndex[id])
end

test("tower: the Warrior's stance, its family starter's, shows on the badge", function()
  local Board, c = towerOn()
  local w = newRun("WARRIOR")
  Sim.step(w)
  Board.render(w, 1)
  eq(badgeIcon(c, Board), nil, "no stance before the starter")
  T.own(w, 772)
  Sim.step(w)
  Board.render(w, 1)
  eq(badgeIcon(c, Board), 132349, "Battle Stance, with Rend")
  local badge, tower = parts(c, Board).badge, towerTexture(c, Board, w)
  local bl, bb, bw, bh = c.rect(badge)
  local tl, tb, tw, th = c.rect(tower)
  eq(bw, tw / 2, "half the tower's width")
  eq(bh, th / 2, "half the tower's height")
  eq(bl, tl, "on the tower's left edge")
  eq(bb + bh, tb + th, "on the tower's top edge")
  eq(table.concat(badge.texCoord, ","), "0.08,0.92,0.08,0.92", "the icon's border trimmed")
  c.resetCalls()
  Board.render(w, 1)
  for name, k in pairs(c.calls) do eq(k, 0, name .. " calls on a steady frame") end
  Board.reset()
  w = newRun("WARRIOR")
  T.own(w, 6572)
  Sim.step(w)
  Board.render(w, 1)
  eq(badgeIcon(c, Board), 132341, "Defensive Stance, with Revenge")
  Board.reset()
  w = newRun("WARRIOR")
  T.own(w, 1680)
  Sim.step(w)
  Board.render(w, 1)
  eq(badgeIcon(c, Board), 132275, "Berserker Stance, with Whirlwind")
  Board.reset()
  eq(badgeIcon(c, Board), nil, "hidden after a reset")
end)

test("tower: drafting another Seal changes the Paladin's badge", function()
  local Board, c = towerOn()
  local w = newRun("PALADIN")
  Sim.step(w)
  Board.render(w, 1)
  local first = badgeIcon(c, Board)
  eq(first, 132325, "Seal of Righteousness")
  T.own(w, 20375)
  Sim.step(w)
  Board.render(w, 1)
  eq(badgeIcon(c, Board), 132347, "Seal of Command")
end)

test("tower: the Druid's badge shows its form, Bear over it while Bear Form lasts, also restored", function()
  local Board, c = towerOn()
  local w = newRun("DRUID")
  Sim.step(w)
  Board.render(w, 1)
  eq(badgeIcon(c, Board), nil, "no badge without a form card")
  T.own(w, 768)
  Sim.step(w)
  Board.render(w, 1)
  eq(badgeIcon(c, Board), 132115, "Cat Form")
  Sim.Buff.apply(w, w.spec.buffIndex[9454])
  check(buffLeft(w, 9454) > 0, "Bear Form up")
  Board.render(w, 1)
  eq(badgeIcon(c, Board), 132276, "Bear Form")

  local restored = assert(Sim.restore(Sim.snapshot(w)))
  local Fresh, fc = towerOn()
  Fresh.render(restored, 1)
  eq(badgeIcon(fc, Fresh), 132276, "Bear Form on the restored world")
  Board.reset()
  Board.render(restored, 1)
  eq(badgeIcon(c, Board), 132276, "Bear Form on the restored world, after a reset")

  check(stepUntil(w, function() return buffLeft(w, 9454) == 0 end, 100), "Bear Form ends")
  Board.reset()
  Board.render(w, 1)
  eq(badgeIcon(c, Board), 132115, "Cat Form again")
end)

test("tower: the Priest's badge shows Shadowform only once its card is owned", function()
  local Board, c = towerOn()
  local w = newRun("PRIEST")
  Sim.step(w)
  Board.render(w, 1)
  eq(badgeIcon(c, Board), nil, "no badge without Shadowform")
  T.own(w, 15473)
  Sim.step(w)
  Board.render(w, 1)
  eq(badgeIcon(c, Board), 136200, "Shadowform")
end)

test("tower: the Rogue's tower is half transparent with the Stealth badge while Stealth holds", function()
  local Board, c, Tower = towerOn()
  local w = newRun("ROGUE")
  start(w)
  check(stepUntil(w, function() return buffLeft(w, 4451) > 0 end), "Stealth at a wave start")
  Board.render(w, 1)
  local tower = towerTexture(c, Board, w)
  eq(tower.alpha, 0.5, "the tower half transparent")
  eq(Tower.alpha(), 0.5, "Tower.alpha")
  eq(badgeIcon(c, Board), 132320, "the Stealth badge")
  check(stepUntil(w, function() return buffLeft(w, 4451) == 0 end), "an opener spends Stealth")
  Board.render(w, 1)
  eq(tower.alpha, 1, "the tower opaque")
  eq(Tower.alpha(), 1, "Tower.alpha")
  eq(badgeIcon(c, Board), nil, "no badge")
end)

-- A run header that owns tree node id of class, the nodes it is bought
-- after and the keystone level that pays for them.
local function owning(class, id)
  local content = ns.Content.sets[class]
  local byId = {}
  for _, node in ipairs(content.tree or {}) do byId[node.id] = node end
  local nodes, cost = 0, 0
  local node = byId[id]
  while node do
    nodes, cost = nodes + 2 ^ (node.id - 1), cost + node.cost
    node = node.after and byId[node.after[1]]
  end
  local per = content.rules.pointsPerLevel or 0
  return { nodes = nodes, ult = id, keystone = per > 0 and math.ceil(cost / per) or 1 }
end

-- The tree node of class whose ultimate starts buff id, or nil.
local function ultNode(class, buffId)
  local spec = Sim.compile(ns.Content.sets[class])
  for i = 1, spec.nodeN do
    local u = spec.nodes[i].ultimate
    if u > 0 and spec.abilities[u].buff > 0 and spec.buffs[spec.abilities[u].buff].id == buffId then
      return spec.nodes[i].id
    end
  end
end

test("tower: each ultimate's ring shows under the tower while its buff runs, and fades as it drains", function()
  local fired = 0
  for _, class in ipairs(ns.Content.classes) do
    for _, e in ipairs(ns.Content.ultRing[class] or {}) do
      local node = ultNode(class, e.buff)
      check(node, class .. ": a node's ultimate starts buff " .. e.buff)
      local Board, c = towerOn()
      local w = newRun(class, owning(class, node))
      start(w)
      check(stepUntil(w, function() return w.enemyCount > 0 end), class .. ": an enemy comes")
      Sim.queueInput(w, "ult")
      check(stepUntil(w, function() return buffLeft(w, e.buff) > 0 end, 5), class .. ": the ultimate " .. e.buff .. " runs")
      fired = fired + 1
      Board.render(w, 1)
      local ring = parts(c, Board).ring
      check(ring and ring:IsVisible(), class .. ": the ring shows")
      eq(ring.alpha, 0.5, class .. ": at full strength")
      eq(("%.0f,%.0f,%.0f"):format(ring.vertex[1] * 255, ring.vertex[2] * 255, ring.vertex[3] * 255),
        ("%.0f,%.0f,%.0f"):format(e.r, e.g, e.b), class .. ": in its colour")
      local rl, rb, rw = c.rect(ring)
      local tl, tb, tw = c.rect(towerTexture(c, Board, w))
      check(math.abs(rw - 1.6 * tw) < 1e-6, class .. ": 1.6 times the tower")
      check(math.abs(rl + rw / 2 - (tl + tw / 2)) < 1e-6 and math.abs(rb + rw / 2 - (tb + tw / 2)) < 1e-6,
        class .. ": centred on the tower")
      local square = towerTexture(c, Board, w)
      check(ring.parent:GetFrameLevel() < square.parent:GetFrameLevel()
        or (ring.parent == square.parent and LAYER_RANK[ring.layer] < LAYER_RANK[square.layer]),
        class .. ": drawn under the tower")
      check(ring.parent == Board.frame and LAYER_RANK[ring.layer] > LAYER_RANK.BACKGROUND,
        class .. ": on the board, over its background")
      local len, low = buffLeft(w, e.buff), 0.5
      while buffLeft(w, e.buff) > 0 and w.status == "running" do
        -- A long buff outlasts its wave: the draft is passed.
        if w.draft.open == 1 then Sim.queueInput(w, "pick", 0) end
        Sim.step(w)
        Sim.drainEvents(w, function() end)
        Board.render(w, 1)
        local left = buffLeft(w, e.buff)
        eq(ring:IsVisible(), left > 0, class .. ": shown exactly while the buff runs")
        if left > 0 then
          if left > len then len = left end
          check(math.abs(ring.alpha - 0.5 * left / len) < 1e-9, class .. ": 0.5 times the share of the buff left")
          if ring.alpha < low then low = ring.alpha end
        end
      end
      eq(buffLeft(w, e.buff), 0, class .. ": the buff ran out")
      check(low < 0.1, class .. ": faded near the end")
    end
  end
  eq(fired, 11, "the ultimates with a ring")
end, nil, 2)

test("tower: a refreshed ultimate's ring is back at full strength, never above it", function()
  local Board, c = towerOn()
  local w = newRun("WARRIOR", owning("WARRIOR", ultNode("WARRIOR", 1452)))
  start(w)
  check(stepUntil(w, function() return w.enemyCount > 0 end), "an enemy comes")
  Sim.queueInput(w, "ult")
  check(stepUntil(w, function() return buffLeft(w, 1452) > 0 end, 5), "the ultimate runs")
  Board.render(w, 1)
  local ring = parts(c, Board).ring
  for _ = 1, 40 do Sim.step(w) end
  Board.render(w, 1)
  check(ring.alpha < 0.5, "fading")
  Sim.Buff.apply(w, w.spec.buffIndex[1452])
  Board.render(w, 1)
  eq(ring.alpha, 0.5, "full strength after the refresh")
  Sim.step(w)
  Board.render(w, 1)
  check(ring.alpha < 0.5, "fading from the refreshed length")
end)

-- The player's report: the icons under the hero are too small to read.
-- Their answer to the plan: one large icon with its number a counter.
test("tower: each counter above 0 is an icon with its count, side by side in one centred row under the tower", function()
  local function show(class, values)
    local Board, c = towerOn()
    local w = newRun(class)
    Sim.step(w)
    for id, v in pairs(values) do w.ctr.value[w.spec.counterIndex[id]] = v end
    Board.render(w, 1)
    return counts(c, Board), Board, c, w
  end
  eq(show("ROGUE", { [4501] = 3 }), "3", "Rogue: 3 combo points")
  eq(show("ROGUE", { [4501] = 5 }), "5*", "Rogue: full")
  eq(show("WARLOCK", { [8501] = 30 }), "3", "Warlock: 3 shards")
  eq(show("WARLOCK", { [8501] = 35 }), "3", "Warlock: 35, a fourth shard not yet whole")
  eq(show("PALADIN", { [2500] = 0, [2501] = 0, [2502] = 500 }), "", "a store shows none")

  for _, case in ipairs({ { values = { [9502] = 2, [9504] = 3 }, want = "2 3*" },
    { values = { [9501] = 4, [9502] = 2, [9503] = 2, [9504] = 3 }, want = "4 2 2 3*" } }) do
    local got, Board, c, w = show("DRUID", case.values)
    eq(got, case.want, "Druid: the counts in the entries' order")
    local tl, tb, tw, th = c.rect(towerTexture(c, Board, w))
    local icons = shownIcons(c, Board)
    local n = #icons
    for k, t in ipairs(icons) do
      local l, b, iw, ih = c.rect(t)
      near(iw, ICON * th, "icon width")
      near(ih, ICON * th, "icon height")
      near(b + ih, tb - TOP * th, "its top under the tower")
      near(l - (tl + tw / 2), (-(n * ICON + (n - 1) * GAP) / 2 + (k - 1) * (ICON + GAP)) * th, "no place kept for a hidden counter")
    end
    c.resetCalls()
    Board.render(w, 1)
    for name, k in pairs(c.calls) do eq(k, 0, name .. " calls on a steady frame") end
  end

  local got, Board, c, w = show("PALADIN", { [2500] = 1, [2501] = 2 })
  eq(got, "1 2", "Paladin: two counters")
  w.ctr.value[w.spec.counterIndex[2500]] = 0
  Board.render(w, 1)
  eq(counts(c, Board), "2", "the emptied counter leaves")
  local icon = shownIcons(c, Board)[1]
  local l, _, iw = c.rect(icon)
  local tl, _, tw = c.rect(towerTexture(c, Board, w))
  near(l + iw / 2, tl + tw / 2, "and the other one centres")
end)

test("tower: the Druid's counters drop on the tick of a shift: the points as Bear Form starts, the Swipes as Cat Form returns", function()
  local COMBO, SWINGS, BEAR, LOCK = 9501, 9503, 9454, 9455
  for _, case in ipairs({ { cards = {}, back = "" }, { cards = { 17056 }, back = "2" } }) do
    local Board, c = towerOn()
    local w = newRun("DRUID")
    T.own(w, 768)
    for _, id in ipairs(case.cards) do T.own(w, id) end
    local what = #case.cards .. " cards: "
    local function set(id, v) w.ctr.value[w.spec.counterIndex[id]] = v end
    local function step()
      if w.draft.open == 1 then Sim.queueInput(w, "pick", 0) end
      Sim.step(w)
      Sim.drainEvents(w, function() end)
      Board.render(w, 1)
    end
    -- Steps with hold() before each tick until done() holds after one.
    local function until_(hold, done)
      for _ = 1, 8000 do
        if w.status ~= "running" then return false end
        hold()
        step()
        if done() then return true end
      end
      return false
    end
    -- Cat Form holding two points, until Bear Form starts.
    local before
    check(until_(function()
      set(COMBO, 2)
      Board.render(w, 1)
      before = counts(c, Board)
    end, function() return buffLeft(w, BEAR) > 0 end), what .. "Bear Form starts")
    eq(before, "2", what .. "two points shown in Cat Form")
    eq(counts(c, Board), "", what .. "none on the tick Bear Form starts")
    -- Bear Form holding two Swipes toward Maul and no point, until Cat
    -- Form comes back.
    check(until_(function()
      if buffLeft(w, BEAR) > 0 then
        set(SWINGS, 2)
        Board.render(w, 1)
        before = counts(c, Board)
      end
    end, function() return buffLeft(w, LOCK) > 0 end), what .. "Cat Form comes back")
    eq(before, "2", what .. "the Swipes shown in Bear Form, no point")
    eq(counts(c, Board), case.back, what .. "on the tick Cat Form comes back")
  end
end)

test("tower: a steady frame with a state, a ring and a counter makes no widget call", function()
  local Board, c = towerOn()
  local w = newRun("ROGUE", owning("ROGUE", ultNode("ROGUE", 4460)))
  start(w)
  check(stepUntil(w, function() return w.enemyCount > 0 end), "an enemy comes")
  Sim.queueInput(w, "ult")
  check(stepUntil(w, function() return buffLeft(w, 4460) > 0 end, 5), "Shadow Dance runs")
  w.ctr.value[w.spec.counterIndex[4501]] = 2
  Board.render(w, 1)
  local p = parts(c, Board)
  check(p.ring:IsVisible(), "the ring")
  eq(counts(c, Board), "2", "the counter")
  eq(towerTexture(c, Board, w).alpha, 0.5, "the tower half transparent")
  c.resetCalls()
  Board.render(w, 0.5)
  Board.render(w, 1)
  eq(c.calls.SetTexture + c.calls.SetColorTexture + c.calls.SetVertexColor + c.calls.SetAlpha, 0,
    "no texture call on a steady frame")
  eq(c.calls.SetPoint + c.calls.SetSize + c.calls.Show + c.calls.Hide, 0, "nor any anchor or visibility call")
  eq(c.calls.SetText + c.calls.SetFont, 0, "nor any text call")
  Board.reset()
  check(not p.ring:IsVisible(), "a reset hides the ring")
  eq(counts(c, Board), "", "and the counter")
  eq(badgeIcon(c, Board), nil, "and the badge")
end)

test("tower: a world without a spec or a tower shows no overlay", function()
  local Board, c, Tower = towerOn()
  local w = newRun("ROGUE")
  start(w)
  check(stepUntil(w, function() return buffLeft(w, 4451) > 0 end), "Stealth")
  w.ctr.value[w.spec.counterIndex[4501]] = 2
  Board.render(w, 1)
  check(badgeIcon(c, Board) and counts(c, Board) ~= "", "the overlay shows")
  local ent = { count = 1, alive = { true }, id = { 1 }, kind = { w.spec.tower.kind }, team = { 1 },
    x = { 0 }, y = { 0 }, radius = { 2048 } }
  Board.render({ arenaHalf = w.arenaHalf, tick = 1, ent = ent, towerSlot = 1, header = { class = "ROGUE" } }, 1)
  eq(badgeIcon(c, Board), nil, "no badge without a spec")
  eq(counts(c, Board), "", "no counters")
  eq(Tower.alpha(), 1, "opaque")
  Board.render({ arenaHalf = w.arenaHalf, tick = 1, ent = ent }, 1)
  eq(badgeIcon(c, Board), nil, "no badge without a tower slot")
end)

test("tower: every class with a look is a class", function()
  local C = ns.Content
  local classes = {}
  for _, class in ipairs(C.classes) do classes[class] = true end
  for _, name in ipairs({ "towerState", "ultRing", "pips" }) do
    for class in pairs(C[name]) do check(classes[class], name .. ": " .. tostring(class) .. " is a class") end
  end
end)

T.eachClass("every tower look names a ward kind, buff, card or counter it owns", function(class)
  local C = ns.Content
  do
    local spec = Sim.compile(C.sets[class])
    local hiddenKind = {}
    for i = 1, spec.wardN do
      local v = C.visual[spec.wards[i].kind]
      if v and v.hidden then hiddenKind[spec.wards[i].kind] = true end
    end
    local function where(e) return class .. " " .. (e.kind or e.buff or e.card or e.ctr or "?") end
    for _, e in ipairs(C.towerState[class] or {}) do
      local n = (e.kind and 1 or 0) + (e.buff and 1 or 0) + (e.card and 1 or 0)
      eq(n, 1, where(e) .. ": one of kind, buff and card")
      if e.kind then
        check(hiddenKind[e.kind], where(e) .. ": a hidden slot ward kind of the class")
        local icon
        for c = 1, spec.cardN do
          local card = spec.cards[c]
          if card.ward > 0 and spec.wards[card.ward].kind == e.kind then icon = icon or card.icon end
        end
        check((e.icon or icon or 0) > 0, where(e) .. ": an icon")
      elseif e.buff then
        check(spec.buffIndex[e.buff], where(e) .. ": a buff of the class")
      else
        check(spec.cardIndex[e.card], where(e) .. ": a card of the class")
      end
      if e.buff or e.card then check((e.icon or 1) > 0, where(e) .. ": no icon or a FileDataID") end
      check(e.alpha == nil or (e.alpha > 0 and e.alpha <= 100), where(e) .. ": an alpha in percent")
    end
    for _, e in ipairs(C.ultRing[class] or {}) do
      local b = spec.buffIndex[e.buff]
      check(b and spec.buffs[b].ultimate == 1, where(e) .. ": an ultimate buff of the class")
      for _, k in ipairs({ "r", "g", "b" }) do check(e[k] >= 0 and e[k] <= 255, where(e) .. ": a colour") end
    end
    for _, e in ipairs(C.pips[class] or {}) do
      local i = spec.counterIndex[e.ctr]
      check(i, where(e) .. ": a counter of the class")
      for _, id in ipairs(e.cards or {}) do check(spec.cardIndex[id], where(e) .. ": card " .. id .. " is a card of the class") end
      if i and spec.counters[i].start > 0 and not e.bar then
        check(e.cards, where(e) .. ": a counter that starts above 0 shows only with its card")
      end
      check(i and spec.counters[i].store == 0, where(e) .. ": not a store")
      if e.bar then
        check(e.bar == true and e.n == nil and e.per == nil, where(e) .. ": a bar, without pips")
        for _, k in ipairs({ "r", "g", "b" }) do check(e[k] >= 0 and e[k] <= 255, where(e) .. ": a colour") end
      else
        check(e.n >= 1 and e.n <= 5 and e.per >= 1, where(e) .. ": 1 to 5 pips of 1 point or more")
        check(e.icon and e.icon > 0, where(e) .. ": the icon of the card or node that fills the counter")
        for _, k in ipairs({ "r", "g", "b" }) do check(e[k] >= 0 and e[k] <= 255, where(e) .. ": a colour") end
        check(i and e.n * e.per <= spec.counters[i].cap, where(e) .. ": within the counter's cap")
      end
    end
  end
end)

test("tower: a bar entry draws the Warrior's Rage as a red bar under the tower, filled by its share of the cap", function()
  local Board, c, Tower = towerOn()
  local w = newRun("WARRIOR")
  Sim.step(w)
  local ctr = w.spec.counterIndex[1501]
  eq(w.spec.counters[ctr].cap, 100, "Rage caps at 100")
  local function show(v)
    w.ctr.value[ctr] = v
    Board.render(w, 1)
    return parts(c, Board).bars[1]
  end
  check(show(0) == nil, "no bar before Rage")
  local bar = show(60)
  check(bar and bar.back:IsVisible() and bar.fill:IsVisible(), "a bar at 60 Rage")
  eq(counts(c, Board), "", "and no icon")
  local back, fill = bar.back, bar.fill
  local tl, tb, tw, th = c.rect(towerTexture(c, Board, w))
  local bl, bb, bw, bh = c.rect(back)
  near(bw, BAR_WIDE * tw, "2.5 towers wide")
  near(bh, BAR_HIGH * th, "its height")
  near(bl + bw / 2, tl + tw / 2, "centred on the tower")
  near(bb + bh, tb - TOP * th, "its top under the tower")
  eq(table.concat(back.color, ","), "0.15,0.15,0.15,1", "on a dark back")
  local fl, fb, fw, fh = c.rect(fill)
  near(fw, 0.6 * BAR_WIDE * tw, "filled to 60%")
  near(fl, bl, "from the back's left edge")
  near(fb, bb, "as high as the back")
  near(fh, bh, "as high as the back")
  eq(table.concat(fill.color, ","), "1,0,0,1", "red")
  check(fill.layer == back.layer and fill.sublevel > back.sublevel, "the fill over the back")
  c.resetCalls()
  Board.render(w, 1)
  for name, k in pairs(c.calls) do eq(k, 0, name .. " calls on a steady frame") end
  w.ctr.value[ctr] = 85
  c.resetCalls()
  Board.render(w, 1)
  local total = 0
  for _, k in pairs(c.calls) do total = total + k end
  eq(c.calls.SetWidth, 1, "a new value: one SetWidth")
  eq(total, 1, "and nothing else")
  near(select(3, c.rect(fill)), 0.85 * BAR_WIDE * tw, "filled to 85%")
  show(100)
  near(select(3, c.rect(fill)), BAR_WIDE * tw, "full at the cap")
  show(250)
  near(select(3, c.rect(fill)), BAR_WIDE * tw, "never past the bar's width")
  local created = c.created.textures
  show(0)
  check(not back:IsVisible() and not fill:IsVisible(), "hidden at 0")
  eq(counts(c, Board), "", "no icon either")
  show(30)
  check(back:IsVisible() and fill:IsVisible(), "back at 30")
  near(select(3, c.rect(fill)), 0.3 * BAR_WIDE * tw, "filled to 30%")
  eq(c.created.textures, created, "on the same textures")
  -- Back at the width it holds: the fill keeps it while hidden.
  show(0)
  w.ctr.value[ctr] = 30
  c.resetCalls()
  Board.render(w, 1)
  eq(c.calls.SetWidth, 0, "the same share again: no SetWidth")
  check(fill:IsVisible(), "shown again")
  -- The tower drawn on another texture of its size: the bar moves under it.
  local real, args = Tower.render, nil
  Tower.render = function(...)
    args = { ... }
    return real(...)
  end
  Board.render(w, 1)
  Tower.render = real
  local other = Board.frame:CreateTexture(nil, "ARTWORK")
  other:SetSize(args[5], args[5])
  other:SetPoint("CENTER", Board.frame, "CENTER", 40, 0)
  real(args[1], args[2], args[3], other, args[5])
  eq(back.points[1].rel, other, "the bar under the new texture")
  Board.reset()
  check(not back:IsVisible() and not fill:IsVisible(), "a reset hides the bar")
end)

test("tower: a bar of a small counter fills by its own cap, full from the cap on, beside another counter's icon", function()
  -- The Paladin's Swift Retribution as a bar, with Reckoning as pips.
  local content = setmetatable({ pips = { PALADIN = { { ctr = 2500, bar = true, r = 0, g = 0, b = 255 },
    { ctr = 2501, n = 4, per = 1 } } } }, { __index = ns.Content })
  local Board, c = towerOn(content)
  local w = newRun("PALADIN")
  Sim.step(w)
  local ctr = w.spec.counterIndex[2500]
  check(ctr, "the Paladin has the counter")
  local cap = w.spec.counters[ctr].cap
  check(cap > 1 and cap < 50, ("a small cap: %.0f"):format(cap))
  w.ctr.value[w.spec.counterIndex[2501]] = 2
  Board.render(w, 1)
  eq(counts(c, Board), "2", "Reckoning's icon")
  local tw = select(3, c.rect(towerTexture(c, Board, w)))
  local last
  for v = 1, 2 * cap do
    w.ctr.value[ctr] = v
    c.resetCalls()
    Board.render(w, 1)
    local bar = parts(c, Board).bars[1]
    check(bar and bar.fill:IsVisible(), v .. ": the bar shows")
    local share = math.min(v / cap, 1)
    near(select(3, c.rect(bar.fill)), share * BAR_WIDE * tw, ("%.0f of %.0f: filled to its share"):format(v, cap))
    eq(c.calls.SetWidth or 0, share ~= last and 1 or 0, v .. ": one SetWidth when the share changes, else none")
    last = share
  end
  eq(counts(c, Board), "2", "the icon kept")
  c.resetCalls()
  Board.render(w, 1)
  for name, k in pairs(c.calls) do eq(k, 0, name .. " calls on a steady frame") end
end)

test("tower: a bar stands under the icons' row, both over the health bars, and they follow a resized tower", function()
  local content = setmetatable({ pips = { WARRIOR = { { ctr = 1501, bar = true, r = 10, g = 20, b = 30 },
    { ctr = 1501, n = 4, per = 25, icon = 132292 } } } }, { __index = ns.Content })
  local Board, c = towerOn(content)
  local w = newRun("WARRIOR")
  Sim.step(w)
  w.ctr.value[w.spec.counterIndex[1501]] = 50
  Board.render(w, 1)
  local p = parts(c, Board)
  local function placed(what)
    local tl, tb, tw, th = c.rect(towerTexture(c, Board, w))
    local _, ib, _, ih = c.rect(p.icons[1])
    near(ih, ICON * th, what .. ": the icon")
    near(ib + ih, tb - TOP * th, what .. ": the row's top")
    local bl, bb, bw, bh = c.rect(p.bars[1].back)
    near(bw, BAR_WIDE * tw, what .. ": the bar's width")
    near(bh, BAR_HIGH * th, what .. ": its height")
    near(bb + bh, ib - GAP * th, what .. ": one gap under the row")
    near(select(3, c.rect(p.bars[1].fill)), 0.5 * bw, what .. ": half full")
    near(p.countOf[p.icons[1]].lineHeight, COUNT * th, what .. ": the count's type")
    eq(p.countOf[p.icons[1]].fontFlags, "OUTLINE", what .. ": outlined")
  end
  eq(counts(c, Board), "2", "the icon's count")
  placed("500")
  local fill = p.bars[1].fill.color
  eq(("%.0f,%.0f,%.0f"):format(fill[1] * 255, fill[2] * 255, fill[3] * 255), "10,20,30", "in its colour")
  -- The badge and the health bars of UI/Bars.lua draw on the OVERLAY
  -- layer's sublevels 0 and 1: the counters draw over both.
  local back, barFill, icon = p.bars[1].back, p.bars[1].fill, p.icons[1]
  local edge, count = p.edgeOf[icon], p.countOf[icon]
  check(back.layer == "OVERLAY" and back.sublevel > 1, "the bar's back over the badge and the health bars")
  eq(barFill.sublevel, back.sublevel + 1, "its fill over its back")
  check(edge.layer == "OVERLAY" and edge.sublevel > 1, "an icon's edge over the badge and the health bars")
  check(icon.sublevel > edge.sublevel and count.sublevel > icon.sublevel, "the count over the icon over its edge")
  check(p.badge and p.badge.layer == "OVERLAY" and p.badge.sublevel < edge.sublevel, "the badge under the counters")
  Board.frame:SetSize(1000, 1000)
  Board.render(w, 1)
  placed("1000")
end)

-- Each counter wears the icon of the card or node that fills it, so that a
-- row says which counter it is.
test("tower: a counter's icon is its card's, trimmed, with a black edge until it is full", function()
  local Board, c = towerOn()
  local w = newRun("SHAMAN")
  Sim.step(w)
  local ctr = w.spec.counterIndex[1]
  w.ctr.value[ctr] = 2
  Board.render(w, 1)
  eq(counts(c, Board), "2", "Maelstrom Weapon at 2 of 3")
  local icon = shownIcons(c, Board)[1]
  eq(icon.file, 237584, "the icon of the Maelstrom Weapon card")
  eq(table.concat(icon.texCoord, ","), "0.08,0.92,0.08,0.92", "its border trimmed")
  local edge = parts(c, Board).edgeOf[icon]
  eq(colour(edge), "0,0,0", "a black edge")
  local il, _, iw = c.rect(icon)
  local el, _, ew = c.rect(edge)
  check(el < il and el + ew > il + iw, "round the icon")
  w.ctr.value[ctr] = 3
  Board.render(w, 1)
  eq(counts(c, Board), "3*", "gold when full")

  -- A bar has no icon.
  Board, c = towerOn()
  w = newRun("WARRIOR")
  Sim.step(w)
  w.ctr.value[w.spec.counterIndex[1501]] = 50
  Board.render(w, 1)
  eq(#parts(c, Board).icons, 0, "Rage draws no icon")
  eq(colour(parts(c, Board).bars[1].fill), "255,0,0", "and stays red")
end)

-- Lightning Shield's orbs (card 324) and Shadowguard (card 18137)
-- start full and showed from the first tick without their card.
test("tower: Lightning Shield's and Shadowguard's counters show only once their card is owned", function()
  for _, case in ipairs({ { class = "SHAMAN", ctr = 2, card = 324 }, { class = "PRIEST", ctr = 5501, card = 18137 } }) do
    local Board, c = towerOn()
    local w = newRun(case.class)
    start(w)
    local idx = w.spec.counterIndex[case.ctr]
    for _, tick in ipairs({ 1, 499 }) do
      for _ = 1, 2000 do
        if w.tick >= tick then break end
        if w.draft.open == 1 then Sim.queueInput(w, "pick", 0) end
        Sim.step(w)
        Sim.drainEvents(w, function() end)
      end
      eq(w.tick, tick, "reached the tick")
      check(w.card.picks[w.spec.cardIndex[case.card]] == 0, case.class .. " tick " .. tick .. ": without the card")
      eq(w.ctr.value[idx], 3, case.class .. ": the counter holds its full start")
      Board.render(w, 1)
      eq(counts(c, Board), "", case.class .. " tick " .. tick .. ": no icon")
    end
    T.own(w, case.card)
    Sim.step(w)
    Board.render(w, 1)
    eq(counts(c, Board), "3*", case.class .. ": the icon, full, with the card")
  end
end)

-- The state badge keeps its place with a black edge and a thin gold line
-- so it reads as an icon.
test("tower: the state badge has a black edge and a thin gold line round it, shown and hidden with it", function()
  local Board, c = towerOn()
  local w = newRun("SHAMAN")
  Sim.step(w)
  local p = parts(c, Board)
  for _, e in ipairs(p.edges) do check(not e:IsVisible(), "no edge without a state") end
  T.own(w, 8232)
  Sim.step(w)
  Board.render(w, 1)
  p = parts(c, Board)
  check(p.badge:IsVisible(), "the badge")
  eq(#p.edges, 2, "two edge textures")
  local black, gold = p.edges[1], p.edges[2]
  if colour(black) ~= "0,0,0" then black, gold = gold, black end
  eq(colour(black), "0,0,0", "black, over")
  eq(colour(gold), "255,209,64", "gold, under")
  check(black.sublevel < p.badge.sublevel and gold.sublevel < black.sublevel, "the badge over the black over the gold")
  check(black:IsVisible() and gold:IsVisible(), "both shown")
  local bl, bb, bw, bh = c.rect(p.badge)
  local kl, kb, kw = c.rect(black)
  local gl, gb, gw = c.rect(gold)
  local th = select(4, c.rect(towerTexture(c, Board, w)))
  near(bl - kl, 0.02 * th, "the black edge")
  near(kl - gl, 0.012 * th, "the gold line outside it, thinner")
  near(kw, bw + 2 * 0.02 * th, "the black edge on both sides")
  near(gw, bw + 2 * 0.032 * th, "the gold line on both sides")
  Board.reset()
  check(not black:IsVisible() and not gold:IsVisible(), "a reset hides the edges")
end)

-- Hovering the tower shows a GameTooltip: the state's name, then each
-- shown counter's name, value / cap and one line on what it does.
test("tower: hovering the tower or its counters shows the state, then each shown counter's name, value over cap and line", function()
  local c = T.client()
  local _, L = T.localeKeys()
  local bns = { Content = ns.Content, Sim = Sim, L = L }
  for _, rel in ipairs({ "Compat/Client.lua", "Compat/Api.lua", "UI/Board.lua", "UI/Tower.lua" }) do c.load(rel, bns) end
  local Board = bns.Board
  Board.create(c.UIParent):SetSize(500, 500)
  Board.frame:SetPoint("CENTER", c.UIParent, "CENTER", 0, 0)
  Board.setTime(1)
  local w = newRun("SHAMAN")
  T.own(w, 8232)
  Sim.step(w)
  local function set(id, v) w.ctr.value[w.spec.counterIndex[id]] = v end
  set(1, 2)
  set(2, 0)
  Board.render(w, 1)
  local hover, under = mouseAreas(c)
  check(hover and under, "a mouse area on the tower and one under it")
  local tl, tb, tw, th = c.rect(towerTexture(c, Board, w))
  local hl, hb, hw, hh = c.rect(hover)
  near(hl, tl, "on the tower: left")
  near(hb, tb, "bottom")
  near(hw, tw, "width")
  near(hh, th, "height")
  -- Under it: from the tower's bottom edge to the icon's edge.
  local icon = shownIcons(c, Board)[1]
  local il, ib, iw = c.rect(icon)
  local ul, ub, uw, uh = c.rect(under)
  near(ub + uh, tb, "from the tower's bottom edge")
  check(ub <= ib and ul <= il and ul + uw >= il + iw, "over the icon")
  near(ul + uw / 2, tl + tw / 2, "centred")
  hover.scripts.OnEnter(hover)
  local tip = c.tooltip
  check(tip:IsShown() and tip.owner == hover, "the tooltip, owned by the hover frame")
  eq(tip.title, L.HERO_TIP, "the title")
  eq(table.concat(tip.lines, "|"), table.concat({ "Windfury Weapon", "Maelstrom Weapon  2 / 3", L.PIP_SHAMAN_1_TIP }, "|"),
    "the state, then the counter with its value over its cap and its line")
  set(1, 3)
  Board.render(w, 1)
  eq(tip.lines[2], "Maelstrom Weapon  3 / 3", "the value follows while hovered")
  T.own(w, 324)
  set(2, 3)
  Board.render(w, 1)
  eq(#tip.lines, 5, "Lightning Shield joins once its card is owned")
  eq(tip.lines[4], "Lightning Shield  3 / 3", "its name and value")
  eq(tip.lines[5], L.PIP_SHAMAN_2_TIP, "and its line")
  hover.scripts.OnLeave(hover)
  check(not tip:IsShown(), "gone once the pointer leaves")
  set(1, 1)
  Board.render(w, 1)
  check(not tip:IsShown(), "and not drawn again while the pointer is away")
  under.scripts.OnEnter(under)
  check(tip:IsShown() and tip.owner == hover, "the same tooltip over the counters")
  eq(tip.lines[2], "Maelstrom Weapon  1 / 3", "with their values")
  set(1, 0)
  set(2, 0)
  Board.render(w, 1)
  check(not under:IsVisible(), "no area without a counter")
  check(not tip:IsShown(), "and its tooltip goes with it")
  set(1, 1)
  Board.render(w, 1)
  check(under:IsVisible(), "back with the counter")
  Board.reset()
  check(not under:IsVisible() and not hover:IsVisible(), "a reset hides both areas")
  hover.scripts.OnEnter(hover)
  check(not tip:IsShown(), "no tooltip with no tower")
end)

-- The textures of a board outlive its worlds: a class chosen after another
-- in one session draws its own icons.
test("tower: a row's icon is its own counter's after the class changes on the same board", function()
  local Board, c = towerOn()
  local w = newRun("SHAMAN")
  Sim.step(w)
  w.ctr.value[w.spec.counterIndex[1]] = 1
  Board.render(w, 1)
  eq(parts(c, Board).icons[1].file, 237584, "the Shaman's Maelstrom Weapon")
  Board.reset()
  w = newRun("ROGUE")
  Sim.step(w)
  w.ctr.value[w.spec.counterIndex[4501]] = 3
  Board.render(w, 1)
  local icons = parts(c, Board).icons
  eq(icons[1].file, 132292, "the Rogue's combo points, on the same texture")
  eq(#icons, 1, "no new texture")
end)

-- The mouse areas sit where a left click places the placeable: the board's
-- click reaches it from both.
test("tower: a click on the tower or on its counters reaches the board's click handler", function()
  local Board, c = towerOn()
  local got
  Board.frame:SetScript("OnMouseDown", function(self, button) got = { self, button } end)
  local w = newRun("SHAMAN")
  Sim.step(w)
  w.ctr.value[w.spec.counterIndex[1]] = 1
  Board.render(w, 1)
  local hover, under = mouseAreas(c)
  check(under, "a mouse area over the counters")
  for _, area in ipairs({ hover, under }) do
    got = nil
    c.mouseDown(area, "LeftButton")
    check(got and got[1] == Board.frame and got[2] == "LeftButton", "the board's handler, with the button")
  end
end)

test("tower: the tooltip counts the Warlock's shards whole, in tenths of one", function()
  local c = T.client()
  local _, L = T.localeKeys()
  local bns = { Content = ns.Content, Sim = Sim, L = L }
  for _, rel in ipairs({ "Compat/Client.lua", "Compat/Api.lua", "UI/Board.lua", "UI/Tower.lua" }) do c.load(rel, bns) end
  bns.Board.create(c.UIParent):SetSize(500, 500)
  bns.Board.frame:SetPoint("CENTER", c.UIParent, "CENTER", 0, 0)
  bns.Board.setTime(1)
  local w = newRun("WARLOCK")
  Sim.step(w)
  w.ctr.value[w.spec.counterIndex[8501]] = 37
  bns.Board.render(w, 1)
  local hover = mouseAreas(c)
  hover.scripts.OnEnter(hover)
  eq(c.tooltip.lines[1], "Soul Shards  3.7 / 5", "the value and cap in shards, as the icon")
  eq(counts(c, bns.Board), "3", "3 whole shards on the icon")
end)

-- The board, the overlay and the model on a mock client with Compat.
local function skinnedTower(opts)
  local c = T.client(opts)
  local bns = { Content = ns.Content, Sim = Sim }
  for _, rel in ipairs({ "Compat/Client.lua", "Compat/Api.lua", "Compat/Model.lua", "UI/Board.lua", "UI/Tower.lua",
    "UI/Hero.lua", "UI/Skin.lua" }) do
    c.load(rel, bns)
  end
  bns.Board.create(c.UIParent):SetSize(500, 500)
  bns.Board.frame:SetPoint("CENTER", c.UIParent, "CENTER", 0, 0)
  bns.Board.setTime(1)
  return bns.Board, c, bns
end

-- Ticks the world once, then renders until the model is settled.
local function settle(Board, w)
  Sim.step(w)
  Sim.drainEvents(w, function() end)
  for _ = 1, 6 do Board.render(w, 1) end
end

test("tower: no badge while the model shows the tower's state; a 2D tower or a model of something else keeps it", function()
  -- The Druid: its forms' models stand in for their badges.
  local Board, c, bns = skinnedTower()
  local w = newRun("DRUID")
  T.own(w, 768)
  settle(Board, w)
  check(bns.Skin.shown(), "the Cat model shows")
  eq(badgeIcon(c, Board), nil, "no Cat Form badge over the Cat")
  local bear = w.spec.buffIndex[9454]
  Sim.Buff.apply(w, bear)
  -- While the Bear model loads, the Cat still shows: the Bear's badge too.
  c.loadFrames = 3
  Sim.step(w)
  Sim.drainEvents(w, function() end)
  Board.render(w, 1)
  Board.render(w, 1)
  check(bns.Skin.shown() and bns.Skin.state() == nil, "the Cat shows while the Bear loads")
  eq(badgeIcon(c, Board), 132276, "the Bear Form badge over the Cat")
  settle(Board, w)
  check(bns.Skin.shown() and bns.Skin.state() == bear, "the Bear model shows")
  eq(badgeIcon(c, Board), nil, "no Bear Form badge over the Bear")
  c.resetCalls()
  Board.render(w, 1)
  for name, k in pairs(c.calls) do eq(k, 0, name .. " calls on a steady frame") end
  -- A model that fails to load: the 2D tower and its badge.
  local Fail, fc, fns = skinnedTower()
  fc.badDisplays[892] = true
  local fw = newRun("DRUID")
  T.own(fw, 768)
  settle(Fail, fw)
  check(not fns.Skin.shown(), "no Cat model")
  eq(badgeIcon(fc, Fail), 132115, "the Cat Form badge on the 2D tower")
  -- A client without models: the badge too.
  local Flat, nc = skinnedTower({ noModelScene = true })
  local nw = newRun("DRUID")
  T.own(nw, 768)
  settle(Flat, nw)
  eq(badgeIcon(nc, Flat), 132115, "the Cat Form badge without a model")
  -- The Warrior's model is its standard, not its stance: the badge stays.
  local War, wc, wns = skinnedTower()
  local ww = newRun("WARRIOR")
  T.own(ww, 772) -- Rend, with Battle Stance
  settle(War, ww)
  check(wns.Skin.shown(), "the standard shows")
  eq(wns.Skin.state(), nil, "the skin's own display, no state")
  eq(badgeIcon(wc, War), 132349, "the Battle Stance badge over the standard")
  -- Beside its pole, in the square's top left quarter (docs/classes.md).
  local bl, bb, _, bh = wc.rect(parts(wc, War).badge)
  local tl, tb, _, th = wc.rect(towerTexture(wc, War, ww))
  near(bl, tl, "on the square's left edge")
  near(bb + bh, tb + th, "on its top edge")
end)
