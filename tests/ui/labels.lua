-- UI/Labels.lua on the mock client: a row with the name and icon of each
-- ability the tower fires, for a second; none for the base attack, the
-- totems or the pets; at most four rows. Over each class's tough tree
-- runs, every ability the tower fires has a name and an icon.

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
  local w = startedRun("SHAMAN")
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
  check(Labels.describe(w.spec, "SHAMAN", totemAbility), "the totem's ability has a name")
  Board.onEvent("shot", w.ent.id[totem], 0, 0, 0, totemAbility)
  Board.onEvent("area", w.ent.id[totem], totemAbility, 0, 0, 1024)
  local base = w.spec.abilities[w.spec.tower.abilities[1]].id
  eq(Labels.describe(w.spec, "SHAMAN", base), nil, "the base attack has no row")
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
      local lns = {}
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
        local base = w.spec.abilities[w.spec.tower.abilities[1]].id
        local ids = {}
        while w.status == "running" and w.tick < ticks do
          drive(w)
          for k in pairs(ids) do ids[k] = nil end
          towerIds(w, ids)
          Sim.step(w)
          towerIds(w, ids)
          Sim.drainEvents(w, function(kind, a, b, x, y, v)
            local id = (kind == "shot" or kind == "interrupt") and v or kind == "area" and b or nil
            if id and id > 0 and ids[a] and id ~= base then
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
