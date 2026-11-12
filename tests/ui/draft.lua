-- The draft panel on the mock client: a frame colour per card kind, the
-- offer's tooltip with the card's full name and note, and the Rank card's
-- face.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local test, eq, check = T.test, T.eq, T.check

local ROMAN = { "I", "II", "III", "IV" }
local FACE_MAX = 42

-- A run of class (the Mage by default) started from the setup panel, its
-- starter draft open.
local function draftOpen(class)
  local c = T.client()
  local ans = c.start()
  c.slash("/kk")
  c.slash("/kk class " .. (class or "mage"))
  c.seedRandom(3)
  c.click(ans.Panels.frames.setup.start)
  eq(ans.Panels.current(), "draft", "the starter draft")
  return c, ans, ans.Driver.getWorld()
end

-- The first card of spec that passes keep, by card index.
local function find(spec, keep)
  for i = 1, spec.cardN do
    if keep(spec.cards[i]) then return i end
  end
end

local function rgb(t)
  local col = t.color
  return ("%.0f,%.0f,%.0f"):format(col[1] * 255, col[2] * 255, col[3] * 255)
end

-- Puts offers (card index and rank pairs) in the open draft and shows them.
local function offer(ans, w, list)
  local d = w.draft
  d.offerN = #list
  for i, o in ipairs(list) do d.card[i], d.rank[i] = o[1], o[2] end
  ans.Panels.refresh()
end

test("draft: a Spell, a Rank, a Talent and a Stat offer each show their own frame colour", function()
  local c, ans, w = draftOpen()
  local spec = w.spec
  local spell = find(spec, function(card) return card.kind == D.CARD_SPELL and card.maxRank > 1 end)
  local talent = find(spec, function(card) return card.kind == D.CARD_TALENT end)
  local stat = find(spec, function(card) return card.kind == D.CARD_STAT end)
  check(spell and talent and stat, "the Mage has each kind")
  offer(ans, w, { { spell, 0 }, { spell, 2 }, { talent, 0 }, { stat, 0 } })
  local offers, seen = ans.Panels.frames.draft.offers, {}
  for i = 1, 4 do
    local b = offers[i]
    check(b:IsVisible(), "offer " .. i .. " shown")
    local border = b.border
    check(border and border.color, "offer " .. i .. ": a frame")
    eq(border.layer, "BACKGROUND", "offer " .. i .. ": behind the card")
    check(border.sublevel < 0, "offer " .. i .. ": under its background")
    eq(#border.points, 2, "offer " .. i .. ": around the card")
    -- The frame shows 2 units out from each side of the card.
    local l, b0, bw, bh = c.rect(border)
    local cl, cb, cw, ch = c.rect(b)
    check(math.abs(cl - l - 2) < 1e-6 and math.abs(cb - b0 - 2) < 1e-6, "offer " .. i .. ": 2 out on the left and bottom")
    check(math.abs(bw - cw - 4) < 1e-6 and math.abs(bh - ch - 4) < 1e-6, "offer " .. i .. ": 2 out on the right and top")
    local key = rgb(border)
    check(not seen[key], "offer " .. i .. ": a colour no other kind has: " .. key)
    seen[key] = true
  end
  -- The same kind keeps its colour from one draft to the next.
  local talentColour, statColour = rgb(offers[3].border), rgb(offers[4].border)
  offer(ans, w, { { stat, 0 }, { spell, 0 }, { talent, 0 } })
  eq(rgb(offers[1].border), statColour, "a Stat's colour on another offer")
  eq(rgb(offers[3].border), talentColour, "a Talent's colour again")
end)

test("draft: hovering an offer shows the card's full name and its face", function()
  local c, ans, w = draftOpen()
  local L, spec = ans.L, w.spec
  local tipped = find(spec, function(card) return rawget(L, "CARD_" .. card.id .. "_TIP") ~= nil end)
  local plain = find(spec, function(card)
    return rawget(L, "CARD_" .. card.id .. "_TIP") == nil and card.kind == D.CARD_SPELL and card.maxRank > 1
  end)
  check(tipped and plain, "a card with a full name and one without")
  offer(ans, w, { { tipped, 0 }, { plain, 0 }, { plain, 3 } })
  local offers = ans.Panels.frames.draft.offers
  local id, pid = spec.cards[tipped].id, spec.cards[plain].id
  c.hover(offers[1])
  eq(c.tooltip.title, L["CARD_" .. id .. "_TIP"], "the full name")
  eq(c.tooltip.owner, offers[1], "on the offer")
  eq(c.tooltip.lines[1], L["CARD_" .. id .. "_FACE"], "its face")
  check(not c.tooltip:IsShown(), "gone once the pointer leaves")
  c.hover(offers[2])
  eq(c.tooltip.title, L["CARD_" .. pid], "the name where nothing is shortened")
  c.hover(offers[3])
  eq(c.tooltip.title, L["CARD_" .. pid] .. " III", "a Rank card's name and numeral")
  eq(c.tooltip.lines[1], L.RANK_FACE_FMT:format(L["CARD_" .. pid], "III"), "its Rank face")
end)

test("draft: hovering a Paladin card with a note shows the note under its face", function()
  local c, ans, w = draftOpen("paladin")
  local L, spec = ans.L, w.spec
  local noted = find(spec, function(card) return rawget(L, "CARD_" .. card.id .. "_NOTE") ~= nil end)
  local plain = find(spec, function(card) return rawget(L, "CARD_" .. card.id .. "_NOTE") == nil end)
  check(noted and plain, "a Paladin card with a note and one without")
  offer(ans, w, { { noted, 0 }, { plain, 0 } })
  local offers = ans.Panels.frames.draft.offers
  local id = spec.cards[noted].id
  c.hover(offers[1])
  eq(c.tooltip.lines[1], L["CARD_" .. id .. "_FACE"], "its face")
  eq(c.tooltip.lines[2], L["CARD_" .. id .. "_NOTE"], "the note")
  c.hover(offers[2])
  eq(c.tooltip.lines[2], nil, "no note line on a card without one")
end)

test("draft: every class's Rank faces start with a digit or a sign and fit the face's length", function()
  local _, L = T.localeKeys()
  local faces = 0
  for _, class in ipairs(ns.Content.classes) do
    local spec = Sim.compile(ns.Content.sets[class])
    for i = 1, spec.cardN do
      local card = spec.cards[i]
      if card.kind == D.CARD_SPELL and card.maxRank > 1 then
        local name = L["CARD_" .. card.id]
        check(name, class .. ": card " .. card.id .. " has a name")
        for rank = 2, card.maxRank do
          local face = L.RANK_FACE_FMT:format(name, ROMAN[rank])
          check(face:match("^[%d%+%-]"), class .. ": Rank face " .. face .. " starts with a digit or a sign")
          check(#face <= FACE_MAX, class .. ": Rank face " .. face .. " is over 42 characters")
          check(face:find(name, 1, true) and face:find(ROMAN[rank], 1, true), class .. ": " .. face .. " names the card")
          faces = faces + 1
        end
      end
    end
  end
  check(faces > 0, "Rank faces checked")
end)

-- The top of font string f on the screen: where its anchor puts it, under
-- the line it hangs from when that is another font string.
local function textTop(c, f)
  local p = f.points[1]
  local s = f:GetEffectiveScale()
  if p.rel.kind == "FontString" and p.relPoint == "BOTTOMLEFT" then
    return textTop(c, p.rel) - p.rel.lineHeight * s + p.y * s
  end
  local _, b, _, h = c.rect(f)
  return b + h
end

-- Checks that each of lines (font strings) is one line, cut short by the
-- client, inside box (a region), and returns how many it checked.
local function oneLineInside(c, box, lines, what)
  local l, b, w, h = c.rect(box)
  local n = 0
  for name, f in pairs(lines) do
    local where = what .. " " .. name
    eq(f.wrap, false, where .. ": one line, never wrapped")
    local fl, _, fw = c.rect(f)
    check(fw > 0 and #f.points == 2, where .. ": a fixed width, from both ends")
    check(fl >= l - 1e-6 and fl + fw <= l + w + 1e-6, where .. ": inside the box's sides")
    local top = textTop(c, f)
    check(top <= b + h + 1e-6, where .. ": under the box's top")
    check(top - f.lineHeight * f:GetEffectiveScale() >= b - 1e-6, where .. ": over the box's bottom")
    n = n + 1
  end
  return n
end

test("draft: every text of an offer is one line inside its card, at any window size, and in full in its tooltip", function()
  local c, ans, w = draftOpen("druid")
  local L, spec = ans.L, w.spec
  local noted = find(spec, function(card) return rawget(L, "CARD_" .. card.id .. "_NOTE") ~= nil end)
  local ranked = find(spec, function(card) return card.kind == D.CARD_SPELL and card.maxRank > 1 end)
  check(noted and ranked, "a Druid card with a note and one with ranks")
  -- A note longer than any card: the card still holds one line of it.
  local long = ("A note far longer than a card can hold on one line, "):rep(3)
  L["CARD_" .. spec.cards[noted].id .. "_NOTE"] = long
  offer(ans, w, { { noted, 0 }, { ranked, 2 }, { noted, 0 }, { ranked, 0 } })
  local offers = ans.Panels.frames.draft.offers
  for _, size in ipairs({ { 1000, 1000 }, { 100, 100 } }) do
    ans.Panels.layout(size[1], size[2])
    local n = 0
    for i = 1, 4 do
      local b = offers[i]
      local lines = { name = b.name, face = b.face }
      if b.note:IsShown() then lines.note = b.note end
      n = n + oneLineInside(c, b, lines, ("%.0f: offer %.0f"):format(size[1], i))
    end
    local notes = 0
    for i = 1, 4 do
      if offers[i].note:IsShown() then notes = notes + 1 end
    end
    check(notes >= 2, size[1] .. ": two notes at least")
    eq(n, 8 + notes, size[1] .. ": the names, faces and notes")
  end
  c.hover(offers[1])
  eq(c.tooltip.lines[1], offers[1].face:GetText(), "the face in full in the tooltip")
  eq(c.tooltip.lines[2], long, "the long note in full")
  L["CARD_" .. spec.cards[noted].id .. "_NOTE"] = nil
end)

test("draft: a card with a look reads by it while the look's card is owned: the Druid's kit card is Claw with Feral", function()
  local c, ans, w = draftOpen("druid")
  local L, spec = ans.L, w.spec
  local kit, feral = spec.cardIndex[5176], spec.cardIndex[768]
  local offers = ans.Panels.frames.draft.offers
  local function shows(rank)
    offer(ans, w, { { kit, rank } })
    local b = offers[1]
    c.hover(b)
    return { name = b.name:GetText(), face = b.face:GetText(), note = b.note:IsShown() and b.note:GetText() or nil,
      icon = b.icon:GetTexture(), title = c.tooltip.title, face2 = c.tooltip.lines[1], note2 = c.tooltip.lines[2] }
  end
  local function same(got, want, what)
    for _, k in ipairs({ "name", "face", "note", "icon", "title", "face2", "note2" }) do
      eq(got[k], want[k], what .. ": " .. k)
    end
  end
  local function wrath(rank)
    local name = L.CARD_5176 .. (rank > 0 and " " .. ROMAN[rank] or "")
    local face = rank > 0 and L.RANK_FACE_FMT:format(L.CARD_5176, ROMAN[rank]) or L.CARD_5176_FACE
    return { name = name, face = face, note = L.CARD_5176_NOTE, icon = 136006, title = name, face2 = face,
      note2 = L.CARD_5176_NOTE }
  end
  -- Before the starter is picked: Wrath.
  same(shows(0), wrath(0), "before the starter")
  same(shows(2), wrath(2), "a Rank card before the starter")
  -- With Feral: Claw, its icon and its own face and note.
  w.card.picks[feral] = 1
  for _, rank in ipairs({ 0, 2, 3, 4 }) do
    local name = "Claw" .. (rank > 0 and " " .. ROMAN[rank] or "")
    local face = rank > 0 and L.RANK_FACE_FMT:format("Claw", ROMAN[rank]) or L.LOOK_DRUID_5176_FACE
    same(shows(rank), { name = name, face = face, note = L.LOOK_DRUID_5176_NOTE, icon = 132140, title = name,
      face2 = face, note2 = L.LOOK_DRUID_5176_NOTE }, "Feral, rank " .. rank)
  end
  eq(L.LOOK_DRUID_5176, L.ABILITY_DRUID_9041, "the look's name is Claw's row name")
  eq(ns.Content.cardLook.DRUID[5176].icon, ns.Content.towerAbility.DRUID[9041], "the look's icon is Claw's row icon")
  -- Moonkin Form or Tree of Life owned in Feral's place: Wrath again.
  for _, other in ipairs({ 24858, 439745 }) do
    w.card.picks[feral] = 0
    w.card.picks[spec.cardIndex[other]] = 1
    same(shows(2), wrath(2), other .. " owned")
    w.card.picks[spec.cardIndex[other]] = 0
  end
end)

test("draft: a look's own tooltip title replaces the card's while the look is on", function()
  local c, ans, w = draftOpen("druid")
  local L, spec = ans.L, w.spec
  local kit, feral = spec.cardIndex[5176], spec.cardIndex[768]
  local offers = ans.Panels.frames.draft.offers
  local function title(rank)
    offer(ans, w, { { kit, rank } })
    c.hover(offers[1])
    return c.tooltip.title
  end
  -- The kit card with a tooltip title of its own: it shows before Feral,
  -- never once Feral turns the look on.
  L.CARD_5176_TIP = "Wrath of the Wild"
  eq(title(0), "Wrath of the Wild", "the card's own title before the starter")
  eq(title(2), "Wrath of the Wild II", "on its Rank card")
  w.card.picks[feral] = 1
  eq(title(0), L.LOOK_DRUID_5176, "the look's name once Feral is owned")
  eq(title(3), L.LOOK_DRUID_5176 .. " III", "on its Rank card")
  -- A look with its own tooltip title shows it.
  L.LOOK_DRUID_5176_TIP = "Claw of the Cat"
  eq(title(0), "Claw of the Cat", "the look's own title")
  eq(title(4), "Claw of the Cat IV", "on its Rank card")
  w.card.picks[feral] = 0
  eq(title(0), "Wrath of the Wild", "the card's own again without Feral")
  L.CARD_5176_TIP, L.LOOK_DRUID_5176_TIP = nil, nil
end)

test("draft: a card with no look reads as its own card whatever is owned, in every class", function()
  local ans = T.client().start()
  local looks = ans.Content.cardLook
  for _, class in ipairs(ans.Content.classes) do
    local spec = Sim.compile(ans.Content.sets[class])
    local all = {}
    for i = 1, spec.cardN do all[i] = 1 end
    for i = 1, spec.cardN do
      local card = spec.cards[i]
      local look = looks[class] and looks[class][card.id]
      for _, picks in ipairs({ {}, all }) do
        local key, icon = ans.Labels.cardKey(spec, class, picks, i)
        if look and picks == all then
          eq(key, "LOOK_" .. class .. "_" .. card.id, class .. " " .. card.id .. ": its look")
          eq(icon, look.icon, class .. " " .. card.id .. ": its look's icon")
        else
          eq(key, "CARD_" .. card.id, class .. " " .. card.id .. ": its own key")
          eq(icon, card.icon, class .. " " .. card.id .. ": its own icon")
        end
      end
    end
  end
  eq(table.concat(T.sortedKeysAny(looks), " "), "DRUID", "only the Druid has a look")
  eq(table.concat(T.sortedKeysAny(looks.DRUID), " "), "5176", "on its kit card alone")
end)

test("draft: every card look is a class card's, names a card of its class and has its strings within the limits", function()
  local keys, L = T.localeKeys()
  for class, list in pairs(ns.Content.cardLook) do
    local spec = Sim.compile(ns.Content.sets[class])
    local file = "Locales/enUS_" .. T.className(class) .. ".lua"
    for id, look in pairs(list) do
      local c = spec.cardIndex[id]
      check(c and spec.cards[c].hidden == 0, class .. " " .. id .. ": a shown card of the class")
      check(spec.cardIndex[look.card] and look.card ~= id, class .. " " .. id .. ": turned on by another of its cards")
      check(type(look.icon) == "number" and look.icon > 0, class .. " " .. id .. ": an icon")
      local key = "LOOK_" .. class .. "_" .. id
      for _, k in ipairs({ key, key .. "_FACE" }) do
        check(keys[k] and keys[k].file == file, k .. " is set in " .. file)
      end
      check(#L[key] <= 18, key .. ": a name of 18 characters at most")
      check(#L[key .. "_FACE"] <= FACE_MAX and L[key .. "_FACE"]:match("^[%d%+%-]"), key .. "_FACE: a face")
      if keys[key .. "_NOTE"] then check(#L[key .. "_NOTE"] <= FACE_MAX, key .. "_NOTE: within the limit") end
      local card = spec.cards[c]
      if card.kind == D.CARD_SPELL and card.maxRank > 1 then
        check(#L.RANK_FACE_FMT:format(L[key], ROMAN[card.maxRank]) <= FACE_MAX, key .. ": its Rank face fits")
      end
    end
  end
end)

-- Every text the client shows now: the visible font strings, the buttons'
-- labels, and the chat since the last call.
local function shownTexts(c, out)
  for _, r in ipairs(c.regions) do
    if r.kind == "FontString" and type(r.text) == "string" and r:IsVisible() then out[#out + 1] = r.text end
  end
  for _, f in ipairs(c.frames) do
    if f.kind == "Button" and type(f.text) == "string" and f:IsVisible() then out[#out + 1] = f.text end
  end
  for _, msg in ipairs(c.takePrinted()) do out[#out + 1] = tostring(msg) end
  return out
end

test("draft: a whole Feral run on the mock client shows no Wrath: offers, tooltips, rows and chat", function()
  local c, ans, w = draftOpen("druid")
  local Panels = ans.Panels
  local spec = w.spec
  local pick = T.Balance.makePicker("family2")
  local state = { r = 1 + w.header.seed % 2147483646 }
  local kit = spec.cardIndex[5176]
  local wrath, claws, offered, tips, frames = {}, 0, 0, 0, 0
  local function scan(texts)
    for _, t in ipairs(texts) do
      if t:find("Wrath", 1, true) then wrath[#wrath + 1] = t end
      if t:find("Claw", 1, true) then claws = claws + 1 end
    end
  end
  while w.status == "running" and frames < 200000 do
    if w.draft.open == 1 then
      eq(Panels.current(), "draft", "the draft shows at tick " .. w.tick)
      local d = w.draft
      for i = 1, d.offerN do
        if d.card[i] == kit then offered = offered + 1 end
        c.hover(Panels.frames.draft.offers[i])
        local tip = { tostring(c.tooltip.title) }
        for _, l in ipairs(c.tooltip.lines or {}) do tip[#tip + 1] = l end
        tips = tips + 1
        scan(tip)
      end
      scan(shownTexts(c, {}))
      local i = pick(w, state)
      c.click(i > 0 and Panels.frames.draft.offers[i] or Panels.frames.draft.skip)
    end
    c.frame(0.15)
    frames = frames + 1
    scan(shownTexts(c, {}))
  end
  print(("     feral run: status=%s wave=%d ticks=%d frames=%d hovered=%d kit offers=%d claw texts=%d"):format(
    w.status, w.wave, w.tick, frames, tips, offered, claws))
  check(w.card.picks[spec.cardIndex[768]] > 0, "the run took Feral")
  check(w.status ~= "running", "the run ended: " .. w.status .. " at tick " .. w.tick)
  check(offered > 0, "the kit card's Rank cards were offered: " .. offered)
  check(tips > 20, "offers hovered: " .. tips)
  check(claws > 0, "Claw shows")
  eq(table.concat(wrath, " | "), "", "texts that name Wrath")
end, nil, 1)

test("keep: every text of a Keep row is one line inside the panel, and the tooltip shows the row's face in full", function()
  local c = T.client()
  local ans = c.start()
  c.slash("/kk")
  local spec, profile = ans.Main.spec(), ans.Main.profile()
  -- A rank this level cannot use: the row says so in its face.
  profile.keep.ranks[spec.keep[1].id] = spec.keep[1].ranks
  c.click(ans.Panels.frames.setup.keepButton)
  eq(ans.Panels.current(), "keep", "the Keep panel")
  local p = ans.Panels.frames.keep
  local idle = p.rows[1].face:GetText()
  -- The panel's points label hides the mock's anchor list of the same
  -- name: anchor the panel again, as Panels does, for the checks.
  local pointsLabel = p.points
  p.points = {}
  p:SetPoint("CENTER", p.parent, "CENTER", 0, 0)
  check(idle ~= ans.L["KEEP_" .. spec.keep[1].id .. "_FACE"], "the first row's face tells its idle ranks: " .. idle)
  for _, size in ipairs({ { 1000, 1000 }, { 100, 100 } }) do
    ans.Panels.layout(size[1], size[2])
    local n = 0
    for i = 1, spec.keepN do
      local row = p.rows[i]
      n = n + oneLineInside(c, p, { name = row.name, face = row.face }, ("%.0f: row %.0f"):format(size[1], i))
      if i < spec.keepN then
        check(textTop(c, row.face) - row.face.lineHeight * row.face:GetEffectiveScale() >= textTop(c, p.rows[i + 1].name),
          ("%.0f: row %.0f over the next"):format(size[1], i))
      end
    end
    eq(n, 2 * spec.keepN, size[1] .. ": every row's name and face")
  end
  c.hover(p.rows[1])
  eq(c.tooltip.lines[1], idle, "the row's face in full in the tooltip")
  p.points = pointsLabel
end)
