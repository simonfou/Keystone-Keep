-- UI/Labels.lua on the mock client: a row with the name and icon of each
-- ability the tower fires, for a second; none for the base attack, the
-- totems or the pets; at most four rows. Over each class's tough tree
-- runs, every ability the tower fires but the base attack has a name and
-- an icon.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local test, eq, check = T.test, T.eq, T.check
local _, driver = assert(loadfile(T.root .. "/tests/generic.lua"))(T)

local ROWS = 4

local localeL
local function locale()
  if not localeL then
    local _, L = T.localeKeys()
    localeL = L
  end
  return localeL
end

-- The board and the labels on a mock client, with the addon's content,
-- simulation and strings.
local function labelsOn()
  local c = T.client()
  local bns = { Content = ns.Content, Sim = Sim, L = locale() }
  c.load("UI/Board.lua", bns)
  c.load("UI/Labels.lua", bns)
  local Board = bns.Board
  Board.create(c.UIParent):SetSize(500, 500)
  Board.frame:SetPoint("CENTER", c.UIParent, "CENTER", 0, 0)
  Board.setTime(1)
  return Board, c, bns.Labels
end

-- The visible rows, bottom up: { text, icon, alpha, row }.
local function rows(c, Board)
  local out = {}
  for _, f in ipairs(c.frames) do
    if c.under(f, Board.frame) and f:IsVisible() then
      local text, icon
      for _, r in ipairs(f.children) do
        if r.kind == "FontString" then text = r end
        if r.kind == "Texture" then icon = r end
      end
      if text then
        out[#out + 1] = { text = text.text, icon = icon:IsShown() and icon.file or nil, alpha = f.alpha, row = f }
      end
    end
  end
  table.sort(out, function(a, b) return a.row.points[1].y < b.row.points[1].y end)
  return out
end

local function texts(c, Board)
  local out = {}
  for i, r in ipairs(rows(c, Board)) do out[i] = r.text end
  return table.concat(out, ", ")
end

local function startedRun(class)
  local w = Sim.newRun({ seed = 3, keystone = 1, class = class })
  for c = 1, w.spec.cardN do
    local card = w.spec.cards[c]
    if card.starter == 1 and card.hidden == 0 then
      T.own(w, card.id)
      break
    end
  end
  Sim.step(w)
  Sim.drainEvents(w, function() end)
  return w
end

-- The content ids of abilities a row can name in w, one per name, in
-- content order.
local function named(Labels, w, class)
  local out, keys = {}, {}
  for a = 1, w.spec.abilityN do
    local id = w.spec.abilities[a].id
    local key = Labels.describe(w.spec, class, id)
    if key and not keys[key] then
      keys[key] = true
      out[#out + 1] = id
    end
  end
  return out
end

test("labels: a tower shot shows its ability's name and icon above the tower for 1 s", function()
  local Board, c, Labels = labelsOn()
  local w = startedRun("WARRIOR")
  Board.render(w, 1)
  local towerId = w.ent.id[w.towerSlot]
  local id = named(Labels, w, "WARRIOR")[1]
  local key, icon = Labels.describe(w.spec, "WARRIOR", id)
  check(key and icon > 0, "a named ability")
  Board.onEvent("shot", towerId, 0, nil, nil, id)
  Board.render(w, 1)
  local list = rows(c, Board)
  eq(#list, 1, "one row")
  eq(list[1].text, locale()[key], "the ability's name")
  eq(list[1].icon, icon, "and icon")
  eq(list[1].alpha, 1, "opaque")
  local row = list[1].row
  local tower
  for _, r in ipairs(c.regions) do
    if r.kind == "Texture" and r.kkId == towerId then tower = r end
  end
  local rl, rb, rw = c.rect(row)
  local tl, tb, tw, th = c.rect(tower)
  check(rb > tb + th, "above the tower")
  eq(rl + rw / 2, tl + tw / 2, "centred over it")
  eq(row.points[1].point, "BOTTOM", "BOTTOM-anchored")
  local canvas, frames = tower.parent, 0
  for _, f in ipairs(c.frames) do
    if f.parent == canvas and f.kind == "Frame" then
      frames = frames + 1
      check(f:GetFrameLevel() > canvas:GetFrameLevel(), "a row frame drawn over the canvas")
    end
  end
  eq(frames, ROWS, "one frame per row")
  c.resetCalls()
  Board.render(w, 1)
  for name, k in pairs(c.calls) do eq(k, 0, name .. " calls on a steady frame") end
  Board.setTime(1.8)
  Board.render(w, 1)
  check(rows(c, Board)[1].alpha < 1, "fading in its last 0.3 s")
  Board.setTime(1.99)
  Board.render(w, 1)
  eq(#rows(c, Board), 1, "still shown before 1 s")
  Board.setTime(2)
  Board.render(w, 1)
  eq(#rows(c, Board), 0, "hidden at now + 1")

  Board.onEvent("shot", towerId, 0, nil, nil, id)
  Board.render(w, 1)
  Board.setTime(2.9)
  Board.render(w, 1)
  check(rows(c, Board)[1].alpha < 1, "fading again")
  Board.onEvent("shot", towerId, 0, nil, nil, id)
  Board.render(w, 1)
  eq(rows(c, Board)[1].alpha, 1, "a refire while fading is opaque again")
  Board.setTime(3.85)
  Board.render(w, 1)
  eq(#rows(c, Board), 1, "and lasts 1 s from the refire")
end)

test("labels: a refire refreshes its row in place, the rows never pass 4, and reset hides them", function()
  local Board, c, Labels = labelsOn()
  local w = startedRun("PALADIN")
  Board.render(w, 1)
  local towerId = w.ent.id[w.towerSlot]
  local ids = named(Labels, w, "PALADIN")
  check(#ids >= ROWS + 2, "enough named abilities")
  local L = locale()
  local function name(id) return L[(Labels.describe(w.spec, "PALADIN", id))] end
  local t = 1
  for k = 1, ROWS + 2 do
    t = t + 0.1
    Board.setTime(t)
    Board.onEvent("shot", towerId, 0, nil, nil, ids[k])
    Board.render(w, 1)
    check(#rows(c, Board) <= ROWS, "at most 4 rows")
  end
  local shown = {}
  for _, r in ipairs(rows(c, Board)) do shown[r.text] = true end
  eq(#rows(c, Board), ROWS, "4 rows")
  check(shown[name(ids[ROWS + 2])] and shown[name(ids[ROWS + 1])], "the newest shown")
  check(not shown[name(ids[1])] and not shown[name(ids[2])], "the oldest replaced")
  local before = rows(c, Board)
  local frameOf = {}
  for _, r in ipairs(before) do frameOf[r.text] = r.row end
  Board.setTime(t + 0.1)
  Board.onEvent("area", towerId, ids[ROWS], 0, 0, 512)
  Board.render(w, 1)
  eq(#rows(c, Board), ROWS, "a refire takes no new row")
  for _, r in ipairs(rows(c, Board)) do check(frameOf[r.text] == r.row, r.text .. " kept its place") end
  Board.setTime(t + 1.05)
  Board.render(w, 1)
  eq(texts(c, Board), name(ids[ROWS]), "only the refreshed row stays")
  Board.reset()
  eq(#rows(c, Board), 0, "reset hides every row")
end)

test("labels: the base attack, a totem's shot and a pet's shot make no row", function()
  local Board, c, Labels = labelsOn()
  local w = startedRun(T.LEGACY)
  -- A totem: a card whose ward has an element and a look that is drawn.
  local totemCard
  for k = 1, w.spec.cardN do
    local card = w.spec.cards[k]
    local ward = card.ward > 0 and w.spec.wards[card.ward]
    local look = ward and ns.Content.visual[ward.kind]
    if ward and ward.elem > 0 and ward.abilityN > 0 and card.hidden == 0 and look and not look.hidden then
      totemCard = card
      break
    end
  end
  check(totemCard, "a totem card")
  T.own(w, totemCard.id)
  local totem
  for _ = 1, 400 do
    Sim.step(w)
    Sim.drainEvents(w, function() end)
    for i = 1, w.ent.count do
      if w.ent.alive[i] and w.ent.role[i] == D.ROLE_WARD and w.ent.elem[i] > 0 then totem = i end
    end
    if totem then break end
  end
  check(totem, "a totem stands")
  Board.render(w, 1)
  local totemAbility = w.spec.abilities[w.spec.wards[totemCard.ward].abilities[1]].id
  check(Labels.describe(w.spec, T.LEGACY, totemAbility), "the totem's ability has a name")
  Board.onEvent("shot", w.ent.id[totem], 0, 0, 0, totemAbility)
  Board.onEvent("area", w.ent.id[totem], totemAbility, 0, 0, 1024)
  local base = w.spec.abilities[w.spec.tower.abilities[1]].id
  eq(Labels.describe(w.spec, T.LEGACY, base), nil, "the base attack has no row")
  Board.onEvent("shot", w.ent.id[w.towerSlot], 0, 0, 0, base)
  Board.render(w, 1)
  eq(#rows(c, Board), 0, "no row for the totem or the base attack")
  Board.onEvent("shot", w.ent.id[w.towerSlot], 0, 0, 0, totemAbility)
  Board.render(w, 1)
  eq(#rows(c, Board), 1, "the same ability from the tower makes one")

  local Hb, hc, HL = labelsOn()
  local h = startedRun("HUNTER")
  local pet
  for _ = 1, 400 do
    Sim.step(h)
    Sim.drainEvents(h, function() end)
    for i = 1, h.ent.count do
      if h.ent.alive[i] and h.ent.role[i] == D.ROLE_PET then pet = i end
    end
    if pet then break end
  end
  check(pet, "a pet out")
  Hb.render(h, 1)
  local id = named(HL, h, "HUNTER")[1]
  Hb.onEvent("shot", h.ent.id[pet], 0, 0, 0, id)
  Hb.onEvent("interrupt", h.ent.id[pet], 0, 0, 0, id)
  Hb.render(h, 1)
  eq(#rows(hc, Hb), 0, "no row for the pet")
end)

test("labels: in a real run the rows name what the tower drained, and stay above the tower", function()
  local Board, c, Labels = labelsOn()
  local w = startedRun("MAGE")
  local L = locale()
  local fired, seen = {}, 0
  for _ = 1, 600 do
    Board.capture(w)
    Sim.step(w)
    Sim.drainEvents(w, function(kind, a, b, x, y, v)
      if (kind == "shot" or kind == "interrupt" or kind == "area") and Board.isTowerId(a) then
        local id = kind == "area" and b or v
        local key = Labels.describe(w.spec, "MAGE", id)
        if key then fired[L[key]] = true end
      end
      Board.onEvent(kind, a, b, x, y, v)
    end)
    Board.setTime(w.tick / 20)
    Board.render(w, 1)
    local list = rows(c, Board)
    check(#list <= ROWS, "at most 4 rows")
    for _, r in ipairs(list) do
      check(fired[r.text], r.text .. " was fired by the tower")
      check(r.icon and r.icon > 0, r.text .. " has an icon")
      seen = seen + 1
    end
  end
  check(seen > 0, "rows shown")
end)

test("labels: a world without a tower or a spec shows no row", function()
  local Board, c, Labels = labelsOn()
  local w = startedRun("WARRIOR")
  Board.render(w, 1)
  local id = named(Labels, w, "WARRIOR")[1]
  Board.onEvent("shot", w.ent.id[w.towerSlot], 0, 0, 0, id)
  Board.render(w, 1)
  eq(#rows(c, Board), 1, "a row")
  local ent = { count = 1, alive = { true }, id = { 1 }, kind = { w.spec.tower.kind }, team = { 1 },
    x = { 0 }, y = { 0 }, radius = { 2048 } }
  Board.render({ arenaHalf = w.arenaHalf, tick = 1, ent = ent, towerSlot = 1 }, 1)
  eq(#rows(c, Board), 0, "none without a spec")
  Board.onEvent("shot", 1, 0, 0, 0, id)
  Board.render({ arenaHalf = w.arenaHalf, tick = 1, ent = ent }, 1)
  eq(#rows(c, Board), 0, "none without a tower")
end)

test("labels: the rows leave while the run is paused, in a draft or over", function()
  local c = T.client()
  local paused = false
  local bns = { Content = ns.Content, Sim = Sim, L = locale(), Driver = { isPaused = function() return paused end } }
  c.load("UI/Board.lua", bns)
  c.load("UI/Labels.lua", bns)
  local Board = bns.Board
  Board.create(c.UIParent):SetSize(500, 500)
  Board.frame:SetPoint("CENTER", c.UIParent, "CENTER", 0, 0)
  Board.setTime(1)
  local w = startedRun("WARRIOR")
  local id = named(bns.Labels, w, "WARRIOR")[1]
  local function shot()
    Board.render(w, 1)
    Board.onEvent("shot", w.ent.id[w.towerSlot], 0, nil, nil, id)
    Board.render(w, 1)
    return #rows(c, Board)
  end
  eq(shot(), 1, "a row while the run goes")
  paused = true
  Board.render(w, 1)
  eq(#rows(c, Board), 0, "none once paused")
  eq(shot(), 0, "nor while paused")
  paused = false
  eq(shot(), 1, "back on resume")
  w.draft.open = 1
  Board.render(w, 1)
  eq(#rows(c, Board), 0, "none in a draft")
  w.draft.open = 0
  eq(shot(), 1, "back after the draft")
  w.status = "lost"
  Board.render(w, 1)
  eq(#rows(c, Board), 0, "none once the run is over")
end)

-- The content ids of the base attack and of what fires in its place.
local function baseChain(spec)
  local out, a = {}, spec.tower.abilities[1]
  while a > 0 and not out[spec.abilities[a].id] do
    out[spec.abilities[a].id] = true
    a = spec.abilities[a].orElse
  end
  return out
end

-- The content ids of the tower's other abilities that no card lists:
-- id -> ability index.
local function kitOnly(spec)
  local listed, out = {}, {}
  for c = 1, spec.cardN do
    local card = spec.cards[c]
    for k = 1, card.abilityN do listed[card.abilities[k]] = true end
  end
  for k = 2, spec.tower.abilityN do
    local a = spec.tower.abilities[k]
    if not listed[a] then out[spec.abilities[a].id] = a end
  end
  return out
end

-- The ability indexes each card, node, the placeable or an entry of
-- Content.towerAbility puts on the tower, by locale key: its abilities,
-- its ward's abilities and burst, and from those what fires in their
-- place or when a buff they start ends.
local function reach(spec, class)
  local out = {}
  local function add(key, a)
    if a and a > 0 then
      out[key] = out[key] or {}
      out[key][a] = true
    end
  end
  local function addCard(key, card)
    for k = 1, card.abilityN do add(key, card.abilities[k]) end
    if card.ward > 0 then
      local w = spec.wards[card.ward]
      for k = 1, w.abilityN do add(key, w.abilities[k]) end
      add(key, w.burst)
    end
  end
  for c = 1, spec.cardN do
    local card = spec.cards[c]
    if card.treeNode == 0 and card.id > 0 then addCard("CARD_" .. card.id, card) end
  end
  for i = 1, spec.nodeN do
    local node = spec.nodes[i]
    local key = "NODE_" .. class .. "_" .. node.id
    add(key, node.ultimate)
    if spec.cards[node.card] then addCard(key, spec.cards[node.card]) end
    if node.placeable > 0 then add("PLACE_" .. class, spec.tower.placeable) end
  end
  for id in pairs(ns.Content.towerAbility[class] or {}) do
    add("ABILITY_" .. class .. "_" .. id, spec.abilityIndex[id])
  end
  for _, set in pairs(out) do
    for _ = 1, 4 do
      for a in pairs(set) do
        local as = spec.abilities[a]
        if as.orElse > 0 then set[as.orElse] = true end
        if as.buff > 0 and spec.buffs[as.buff].endAbility > 0 then set[spec.buffs[as.buff].endAbility] = true end
      end
    end
  end
  return out
end

for _, class in ipairs(ns.Content.classes) do
  if ns.Content.sets[class] then
    test(class .. ": labels: each name is that of the card, node or ability named apart that puts it on the tower", function()
      local spec = Sim.compile(ns.Content.sets[class])
      local c = T.client()
      local lns = { Sim = Sim, Content = ns.Content }
      c.load("UI/Labels.lua", lns)
      local Labels, L = lns.Labels, locale()
      for id in pairs(baseChain(spec)) do
        eq(Labels.describe(spec, class, id), nil, id .. ": the base attack or what fires in its place, no row")
      end
      for i = 1, spec.nodeN do
        local node = spec.nodes[i]
        if node.ultimate > 0 then
          local key = "NODE_" .. class .. "_" .. node.id
          eq(Labels.describe(spec, class, spec.abilities[node.ultimate].id), key, "the ultimate of node " .. node.id)
          check(rawget(L, key), key .. " has a name")
        end
      end
      local from = reach(spec, class)
      local own = ns.Content.towerAbility[class] or {}
      for a = 1, spec.abilityN do
        local id = spec.abilities[a].id
        local key, icon = Labels.describe(spec, class, id)
        if key then
          check(from[key] and from[key][a], id .. " is named " .. key .. ", which does not put it on the tower")
          check(rawget(L, key) and icon and icon > 0, id .. ": " .. key .. " has a name and an icon")
        end
      end
      for id, a in pairs(kitOnly(spec)) do
        local key = Labels.describe(spec, class, id)
        local as = spec.abilities[a]
        -- A totem drop with no power pushes no event of its own.
        local silent = as.act == D.ACT_TOTEMS and as.power == 0
        check(key or silent, id .. ": a tower ability no card lists has a name")
        check(not key or key:match("^NODE_") or own[id], id .. ": a tower ability no card lists is named " .. tostring(key))
      end
    end, class)
  end
end

test("labels: what fires in an ability's place, or when its buff ends, is named after it", function()
  local c = T.client()
  local lns = {}
  c.load("UI/Labels.lua", lns)
  local function ability(id, orElse, buff) return { id = id, orElse = orElse or 0, buff = buff or 0 } end
  local spec = {
    abilityN = 5,
    abilities = { ability(10, 2), ability(11), ability(12, 0, 1), ability(13), ability(14, 5) },
    buffs = { { endAbility = 4 } },
    cardN = 1,
    cards = { { id = 7, icon = 99, treeNode = 0, ward = 0, abilityN = 2, abilities = { 1, 3 } } },
    nodeN = 0,
    tower = { abilityN = 2, abilities = { 5, 1 } },
  }
  local function name(id)
    local key, icon = lns.Labels.describe(spec, "X", id)
    return tostring(key) .. "/" .. tostring(icon)
  end
  eq(name(10), "CARD_7/99", "the card's ability")
  eq(name(11), "CARD_7/99", "what fires in its place")
  eq(name(13), "CARD_7/99", "what fires when its buff ends")
  eq(name(14), "nil/nil", "the base attack")
  eq(name(15), "nil/nil", "an unknown id")
end)

test("labels: a chain two links deep is named after its head, whatever the order of its abilities", function()
  local c = T.client()
  local lns = {}
  c.load("UI/Labels.lua", lns)
  local function ability(id, orElse, buff) return { id = id, orElse = orElse or 0, buff = buff or 0 } end
  -- The card lists 32; 31 fires in its place and starts a buff that ends
  -- with 30. Both links point back in content order.
  local spec = {
    abilityN = 4,
    abilities = { ability(30), ability(31, 0, 1), ability(32, 2), ability(33) },
    buffs = { { endAbility = 1 } },
    cardN = 1,
    cards = { { id = 7, icon = 99, treeNode = 0, ward = 0, abilityN = 1, abilities = { 3 } } },
    nodeN = 0,
    tower = { abilityN = 1, abilities = { 4 } },
  }
  local function name(id)
    local key, icon = lns.Labels.describe(spec, "X", id)
    return tostring(key) .. "/" .. tostring(icon)
  end
  eq(name(32), "CARD_7/99", "the card's ability")
  eq(name(31), "CARD_7/99", "the first link")
  eq(name(30), "CARD_7/99", "the second link")
end)

test("labels: an ability named apart reads its own name over its card's, and so does what fires after it", function()
  local c = T.client()
  local lns = { Content = { towerAbility = { X = { [20] = 55, [22] = 66, [14] = 88 } } } }
  c.load("UI/Labels.lua", lns)
  local function ability(id, orElse, buff) return { id = id, orElse = orElse or 0, buff = buff or 0 } end
  local spec = {
    abilityN = 6,
    abilities = { ability(20, 2), ability(21), ability(22, 0, 1), ability(23), ability(24), ability(14) },
    abilityIndex = { [20] = 1, [21] = 2, [22] = 3, [23] = 4, [24] = 5, [14] = 6 },
    buffs = { { endAbility = 4 } },
    cardN = 1,
    cards = { { id = 7, icon = 99, treeNode = 0, ward = 0, abilityN = 4, abilities = { 1, 2, 3, 5 } } },
    nodeN = 0,
    tower = { abilityN = 1, abilities = { 6 } },
  }
  local function name(id)
    local key, icon = lns.Labels.describe(spec, "X", id)
    return tostring(key) .. "/" .. tostring(icon)
  end
  eq(name(20), "ABILITY_X_20/55", "a spell its card lists, named apart")
  eq(name(21), "ABILITY_X_20/55", "what fires in its place, though the card lists it too")
  eq(name(22), "ABILITY_X_22/66", "another")
  eq(name(23), "ABILITY_X_22/66", "what fires when its buff ends")
  eq(name(24), "CARD_7/99", "the card's other spell")
  eq(name(14), "nil/nil", "the base attack, an entry or not")
end)

test("labels: Kick and Eviscerate show their own names, and a Rogue node or card names only what it adds", function()
  local Board, c, Labels = labelsOn()
  local w = startedRun("ROGUE")
  Board.render(w, 1)
  local EVISCERATE, KICK, KICK_LOCK = 4003, 4004, 4046
  check(w.spec.abilityIndex[KICK] and w.spec.abilityIndex[KICK_LOCK], "Kick and its lock")
  eq(Labels.describe(w.spec, "ROGUE", KICK), "ABILITY_ROGUE_4004", "Kick is named after itself")
  eq(Labels.describe(w.spec, "ROGUE", EVISCERATE), "ABILITY_ROGUE_4003",
    "Eviscerate is not named after the kit card's Sinister Strike")
  eq(Labels.describe(w.spec, "ROGUE", KICK_LOCK), "CARD_13754", "the lock is named after Improved Kick")
  eq(Labels.describe(w.spec, "ROGUE", 4014), "NODE_ROGUE_15",
    "the Vanish that ends Shadow Dance is named after the node that adds it")
  Board.onEvent("interrupt", w.ent.id[w.towerSlot], 0, 0, 0, KICK)
  Board.render(w, 1)
  eq(texts(c, Board), "Kick", "a Kick without the card reads Kick")
  Board.onEvent("shot", w.ent.id[w.towerSlot], 0, 0, 0, EVISCERATE)
  Board.render(w, 1)
  eq(texts(c, Board), "Kick, Eviscerate", "and Eviscerate its own name")
end)

test("labels: a card with a look names its rows by the look while the look's card is owned, by its own name otherwise", function()
  local c = T.client()
  local lns = { Content = { cardLook = { X = { [7] = { card = 8, icon = 4242 } } } } }
  c.load("UI/Labels.lua", lns)
  local function ability(id, orElse) return { id = id, orElse = orElse or 0, buff = 0 } end
  local spec = {
    abilityN = 4,
    abilities = { ability(20, 2), ability(21), ability(22), ability(14) },
    abilityIndex = { [20] = 1, [21] = 2, [22] = 3, [14] = 4 },
    buffs = {},
    cardN = 2,
    cardIndex = { [7] = 1, [8] = 2 },
    cards = { { id = 7, icon = 99, treeNode = 0, ward = 0, abilityN = 1, abilities = { 1 } },
      { id = 8, icon = 77, treeNode = 0, ward = 0, abilityN = 1, abilities = { 3 } } },
    nodeN = 0,
    tower = { abilityN = 1, abilities = { 4 } },
  }
  local function name(id, picks)
    local key, icon = lns.Labels.describe(spec, "X", id, picks)
    return tostring(key) .. "/" .. tostring(icon)
  end
  eq(name(20), "CARD_7/99", "no run")
  eq(name(20, { 0, 0 }), "CARD_7/99", "a run without the look's card")
  eq(name(20, { 1, 1 }), "LOOK_X_7/4242", "the look's card owned")
  eq(name(21, { 1, 1 }), "LOOK_X_7/4242", "what fires in its place")
  eq(name(22, { 1, 1 }), "CARD_8/77", "the look's own card reads as itself")
  eq(name(20, { 1, 0 }), "CARD_7/99", "the look's card given up")
  eq(name(20, { 0, 1 }), "LOOK_X_7/4242", "the card itself not owned")
  eq(lns.Labels.describe(spec, "Y", 20, { 1, 1 }), "CARD_7", "another class has no look")
end)

test("labels: a row shows its card's look from the first fire after the look's card is drafted", function()
  local L = setmetatable({ LOOK_DRUID_9904 = "Rake look" }, { __index = locale() })
  local Content = setmetatable({ cardLook = { DRUID = { [9904] = { card = 768, icon = 4242 } } } },
    { __index = ns.Content })
  local bns = { Content = Content, Sim = Sim, L = L }
  local c = T.client()
  c.load("UI/Board.lua", bns)
  c.load("UI/Labels.lua", bns)
  local Board = bns.Board
  Board.create(c.UIParent):SetSize(500, 500)
  Board.frame:SetPoint("CENTER", c.UIParent, "CENTER", 0, 0)
  Board.setTime(1)
  local w = startedRun("DRUID")
  local RAKE, feral = 9047, w.spec.cardIndex[768]
  eq(w.card.picks[feral], 0, "Feral not owned")
  local towerId = w.ent.id[w.towerSlot]
  local function fired()
    Board.render(w, 1)
    Board.onEvent("shot", towerId, 0, nil, nil, RAKE)
    Board.render(w, 1)
    local list = rows(c, Board)
    eq(#list, 1, "one row")
    return list[1].text .. "/" .. tostring(list[1].icon)
  end
  eq(fired(), L.CARD_9904 .. "/132122", "without Feral: Rake")
  -- A draft frees the rows; Feral is taken in it.
  w.draft.open = 1
  Board.render(w, 1)
  eq(#rows(c, Board), 0, "no row in the draft")
  w.card.picks[feral] = 1
  w.draft.open = 0
  eq(fired(), "Rake look/4242", "with Feral: the look")
  -- A refire while the row still shows takes the new name in place.
  w.card.picks[feral] = 0
  Board.setTime(1.5)
  local row = rows(c, Board)[1].row
  eq(fired(), L.CARD_9904 .. "/132122", "Feral gone: Rake again")
  check(rows(c, Board)[1].row == row, "on the same row")
end)

-- The content ids a list puts on the tower of spec: the tower's own list
-- and every card's, the cards of the tree nodes included. A ward's lists
-- and a node's ultimate are not among them.
local function listedOnTower(spec)
  local out = {}
  local function add(list, n)
    for k = 1, n do out[spec.abilities[list[k]].id] = true end
  end
  add(spec.tower.abilities, spec.tower.abilityN)
  for c = 1, spec.cardN do add(spec.cards[c].abilities, spec.cards[c].abilityN) end
  return out
end

-- Why ability id may not take a name of its own in spec, or nil: it must
-- be an ability of the class's compiled content that a list puts on the
-- tower, outside the base attack and what fires in its place.
local function namedApartProblem(spec, id)
  if not spec.abilityIndex[id] then return "not an ability of its class" end
  if not listedOnTower(spec)[id] then return "on no list of the tower, a card or a tree node" end
  if baseChain(spec)[id] then return "the base attack or what fires in its place" end
end

-- How many abilities each class names apart, which its own row pins. One
-- entry a class with a blank line between, so that changes to two
-- classes' entries never touch neighbouring lines and merge apart.
local NAMED_APART = {
  WARRIOR = 4,

  PALADIN = 2,

  HUNTER = 1,

  ROGUE = 2,

  PRIEST = 2,

  SHAMAN = 2,

  MAGE = 1,

  WARLOCK = 1,

  DRUID = 12,
}

T.eachClass("an ability it names apart is one a list puts on its tower, outside the base attack", function(class)
  local own, L = ns.Content.towerAbility, locale()
  local spec = Sim.compile(ns.Content.sets[class])
  local entries = 0
  for id, icon in pairs(own[class] or {}) do
    local problem = namedApartProblem(spec, id)
    check(not problem, ("%s %.0f: %s"):format(class, id, tostring(problem)))
    check(type(icon) == "number" and icon > 0, ("%s %.0f: an icon"):format(class, id))
    check(rawget(L, "ABILITY_" .. class .. "_" .. id), ("%s %.0f: a name"):format(class, id))
    entries = entries + 1
  end
  eq(entries, NAMED_APART[class] or 0, class .. ": the entries")
end)

test("labels: an ability named apart is one a list puts on its class's tower, outside the base attack", function()
  local own = ns.Content.towerAbility
  for class in pairs(own) do check(ns.Content.sets[class], class .. " is a class") end
  -- Every class's count is pinned; its own row checks it.
  for _, class in ipairs(ns.Content.classes) do check(NAMED_APART[class], class .. ": its count") end
  for class in pairs(NAMED_APART) do check(ns.Content.sets[class], class .. " is counted but not a class") end
  -- The rule turns down what is not on the tower's lists.
  local warrior, druid = Sim.compile(ns.Content.sets.WARRIOR), Sim.compile(ns.Content.sets.DRUID)
  eq(namedApartProblem(warrior, 999999), "not an ability of its class", "an unknown id")
  eq(namedApartProblem(warrior, 9041), "not an ability of its class", "another class's ability")
  eq(namedApartProblem(warrior, 1005), "on no list of the tower, a card or a tree node", "the banner's taunt, a ward's")
  eq(namedApartProblem(druid, 9005), "on no list of the tower, a card or a tree node", "Hurricane's call, an ultimate")
  eq(namedApartProblem(warrior, 1001), "the base attack or what fires in its place", "Heroic Strike")
  eq(namedApartProblem(warrior, 1003), nil, "Intercept, on the tower's list")
  eq(namedApartProblem(warrior, 1033), nil, "Thunder Clap, on the Revenge card's")
  eq(namedApartProblem(druid, 9010), nil, "Hurricane's pulse, on its node's")
end)

-- Every row of class: for each ability of its compiled content in id
-- order, "id=key/icon;" (nil for no row), and a digest of that text.
local function rowsDigest(class)
  local spec = Sim.compile(ns.Content.sets[class])
  local c = T.client()
  local lns = { Sim = Sim, Content = ns.Content }
  c.load("UI/Labels.lua", lns)
  local ids = {}
  for a = 1, spec.abilityN do ids[a] = spec.abilities[a].id end
  table.sort(ids)
  local parts = {}
  for i, id in ipairs(ids) do
    local key, icon = lns.Labels.describe(spec, class, id)
    parts[i] = ("%.0f=%s/%s;"):format(id, tostring(key), tostring(icon))
  end
  local text, h = table.concat(parts), 0
  for k = 1, #text do h = (h * 31 + text:byte(k)) % 2147483647 end
  return h, #ids, text
end

-- Each class's ability count and digest of its rows (rowsDigest), or
-- false: that class's label rows are deliberately not pinned, and no row
-- test reads them. Every class has an entry, so a class is never left
-- out by omission. A deliberate change to a pinned class's rows updates
-- its pin. One entry a class with a blank line between, so that
-- changes to two classes' entries never touch neighbouring lines and
-- merge apart.
local PINNED_ROWS = {
  WARRIOR = false,

  PALADIN = { 38, 1889251940 },

  HUNTER = { 52, 1940105347 },

  ROGUE = { 40, 1186543932 },

  PRIEST = { 33, 1919495648 },

  SHAMAN = { 35, 1631251294 },

  MAGE = { 45, 313371478 },

  WARLOCK = { 51, 1271338063 },

  DRUID = false,
}

test("labels: every class's rows are pinned or named as not pinned", function()
  for _, class in ipairs(ns.Content.classes) do
    check(PINNED_ROWS[class] ~= nil, class .. " is pinned or named as not pinned")
  end
  for class in pairs(PINNED_ROWS) do check(ns.Content.sets[class], class .. " is pinned but not a class") end
end)

for _, class in ipairs(ns.Content.classes) do
  local pinned = PINNED_ROWS[class]
  if pinned then
    test(class .. ": its rows read as pinned, by ability, key and icon", function()
      local h, count, text = rowsDigest(class)
      eq(count, pinned[1], class .. ": its abilities")
      eq(h, pinned[2], class .. ": the digest of its rows " .. text)
    end, class)
  end
end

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
  return { seed = 3, class = class, nodes = nodes, ult = id, keystone = per > 0 and math.ceil(cost / per) or 1 }
end

test("labels: each tree ultimate fired in a run shows its node's name", function()
  local L = locale()
  local fired = 0
  for _, class in ipairs(ns.Content.classes) do
    for _, node in ipairs(ns.Content.sets[class].tree or {}) do
      if node.ultimate then
        local Board, c = labelsOn()
        local w = Sim.newRun(owning(class, node.id))
        for k = 1, w.spec.cardN do
          local card = w.spec.cards[k]
          if card.starter == 1 and card.hidden == 0 then
            T.own(w, card.id)
            break
          end
        end
        local t = 1
        local function step()
          Board.capture(w)
          Sim.step(w)
          Sim.drainEvents(w, function(...) Board.onEvent(...) end)
          t = t + 0.05
          Board.setTime(t)
          Board.render(w, 1)
        end
        for _ = 1, 2000 do
          step()
          if w.enemyCount > 0 then break end
        end
        check(w.enemyCount > 0, class .. " " .. node.id .. ": an enemy comes")
        t = t + 5
        Board.setTime(t)
        Board.render(w, 1)
        Sim.queueInput(w, "ult")
        local want, seen = L["NODE_" .. class .. "_" .. node.id], {}
        for _ = 1, 4 do
          step()
          for _, r in ipairs(rows(c, Board)) do seen[r.text] = true end
        end
        check(seen[want], class .. " " .. node.id .. ": a row reads " .. tostring(want))
        fired = fired + 1
      end
    end
  end
  eq(fired, 27, "the tree ultimates")
end, nil, 1.5)

-- The ids of the tower and of the live entities whose look is hidden.
local function towerIds(w, into)
  local ent, visual = w.ent, ns.Content.visual
  into[ent.id[w.towerSlot]] = true
  for i = 1, ent.count do
    if ent.alive[i] then
      local look = visual[ent.kind[i]]
      if look and look.hidden then into[ent.id[i]] = true end
    end
  end
end

for _, class in ipairs(ns.Content.classes) do
  if ns.Content.sets[class] then
    test(class .. ": labels: every ability the tower fires in the tough tree runs has a name and an icon", function()
      local content = ns.Content.sets[class]
      local set = class .. "_TREE"
      check(ns.Content.sets[set], set .. " is the generic tests' tree content")
      local c = T.client()
      local lns = { Sim = Sim, Content = ns.Content }
      c.load("UI/Labels.lua", lns)
      local Labels, L = lns.Labels, locale()
      local all, ults = 0, {}
      for _, node in ipairs(content.tree or {}) do
        all = all + 2 ^ (node.id - 1)
        if node.ultimate then ults[#ults + 1] = node.id end
      end
      if #ults == 0 then ults[1] = 0 end
      local missing, count = {}, 0
      for i, u in ipairs(ults) do
        local w = Sim.newRun({ seed = 3, keystone = 1, class = set, nodes = all, ult = u })
        local drive, ticks = driver(w.spec, T.classOptions[class] or {}, i)
        local base = baseChain(w.spec)
        local ids = {}
        while w.status == "running" and w.tick < ticks do
          drive(w)
          for k in pairs(ids) do ids[k] = nil end
          towerIds(w, ids)
          Sim.step(w)
          towerIds(w, ids)
          Sim.drainEvents(w, function(kind, a, b, x, y, v)
            local id = (kind == "shot" or kind == "interrupt") and v or kind == "area" and b or nil
            if id and id > 0 and ids[a] and base[id] then
              check(not Labels.describe(w.spec, class, id), id .. ": the base attack makes no row")
            elseif id and id > 0 and ids[a] then
              local key, icon = Labels.describe(w.spec, class, id)
              count = count + 1
              if not (key and rawget(L, key) and icon and icon > 0) and not missing[id] then
                missing[id] = tostring(key)
              end
            end
          end)
        end
      end
      check(count > 0, "the tower fired")
      local list = {}
      for id, key in pairs(missing) do list[#list + 1] = id .. " (" .. key .. ")" end
      table.sort(list)
      check(#list == 0, "abilities with no name or icon: " .. table.concat(list, ", "))
    end, class, 1.2)
  end
end
