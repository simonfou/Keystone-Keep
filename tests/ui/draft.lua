-- The draft panel on the mock client: a frame colour per card kind, the
-- offer's tooltip with the card's full name and note, and the Rank card's
-- lines.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local test, eq, check = T.test, T.eq, T.check

local ROMAN = { "I", "II", "III", "IV" }
local FACE_MAX = 42
local GREEN = "|cff1eff00"

local function plain(s)
  return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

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
  eq(c.tooltip.lines[1], offers[3].face:GetText(), "the card's line in full")
  check(c.tooltip.lines[1]:find(" to " .. GREEN, 1, true), "what grows, the new value in green")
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

-- A share of the class unit (bp) at rank, in whole percent.
local function percentAt(bp, rankBp, rank)
  return math.floor(bp * (10000 + rankBp * (rank - 1)) / 10000 / 100 + 0.5)
end

-- Each number card c's rank raises on its own abilities, from the compiled
-- spec: the hit, what it gains per point and the damage over time, each
-- with every amount a line may give it as. look, when the card reads as
-- another, leaves the one ability it shows.
local function raisedNumbers(spec, c, look)
  local card = spec.cards[c]
  local out, seen = {}, {}
  local function add(a)
    if a == 0 or seen[a] then return end
    local as = spec.abilities[a]
    if as.rankOf > 0 and not seen[as.rankOf] then return end
    seen[a] = true
    for _, holder in ipairs({ as.ward > 0 and spec.wards[as.ward] or false, as.pet > 0 and spec.pets[as.pet] or false }) do
      for k = 1, holder and holder.abilityN or 0 do add(holder.abilities[k]) end
    end
    if as.fixedRank > 0 or (look and as.id ~= look.shows) then return end
    local s = as.status > 0 and spec.statuses[as.status] or nil
    local total = 0
    if s and s.power > 0 and s.period > 0 then
      for i = 1, math.floor(s.duration / s.period) do
        total = total + s.power * (s.growStacks > 0 and math.min(1 + (i - 1) * s.growStacks, s.stackCap) or 1)
      end
    end
    local function number(what, rankBp, bp)
      out[#out + 1] = { what = what, id = as.id, rankBp = rankBp, bp = bp }
    end
    if as.power > 0 then
      -- A hit reads as itself, a second, or one sum with its damage over time.
      number("the hit", as.rankBp, { as.power, as.power * 20 / as.cd, as.power + total })
    end
    if as.perPoint > 0 then number("the gain per point", as.rankBp, { as.perPoint }) end
    if total > 0 then
      number("the damage over time", s.rankBp, { total, total * (10000 + s.takenBp) / 10000, s.power,
        s.power * 20 / s.period, as.statusPerPoint * 20 / s.period, total + as.power })
    end
  end
  local ward = card.ward > 0 and spec.wards[card.ward] or nil
  if ward then
    for k = 1, ward.abilityN do add(ward.abilities[k]) end
    for k = 1, ward.petN or 0 do
      local pet = spec.pets[ward.pets[k]]
      for j = 1, pet.abilityN do add(pet.abilities[j]) end
    end
  end
  for k = 1, card.abilityN do add(card.abilities[k]) end
  return out
end

-- The player's ask: a Rank card says what its rank does, not "+1 rank".
test("draft: every class's Rank lines name each number the rank raises and fit the face's length", function()
  local ans = T.client().start()
  local L, cards = ans.L, 0
  for _, class in ipairs(ans.Content.classes) do
    local spec = Sim.compile(ans.Content.sets[class])
    local w = { spec = spec, header = { class = class }, card = { picks = {} } }
    local looks = ans.Content.cardLook[class] or {}
    for c = 1, spec.cardN do
      local card = spec.cards[c]
      if card.kind == D.CARD_SPELL and card.hidden == 0 and card.maxRank > 1 and card.noRanks == 0 then
        local keys = { "CARD_" .. card.id }
        if looks[card.id] then keys[2] = "LOOK_" .. class .. "_" .. card.id end
        for _, key in ipairs(keys) do
          for rank = 2, card.maxRank do
            local what = class .. " " .. L[key] .. " rank " .. rank
            local line = ans.Ranks.line(w, c, rank, key)
            check(line, what .. ": a line")
            check(#plain(line) <= FACE_MAX, what .. ": over 42 characters: " .. plain(line))
            check(not line:find("[{}]"), what .. ": a number left unplaced: " .. line)
            local text = plain(line) .. "\n" .. plain(table.concat(ans.Ranks.spent(w, c, rank, key), "\n"))
            for _, numbers in ipairs(raisedNumbers(spec, c, looks[card.id] and key:find("^LOOK_") and looks[card.id])) do
              local said = false
              for _, bp in ipairs(numbers.bp) do
                local n = percentAt(bp, numbers.rankBp, rank)
                for _, form in ipairs({ "to " .. n .. "%%", ">" .. n .. "%f[%D]" }) do
                  said = said or text:find(form) ~= nil
                end
              end
              check(said, what .. ": " .. numbers.what .. " of ability " .. numbers.id .. " is not named: " .. text)
            end
            cards = cards + 1
          end
        end
      end
    end
  end
  check(cards >= 456, "every class's Rank cards read: " .. cards)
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

-- The numbers a rank of Wrath and of Claw raises.
local function grows(from, to, word)
  return from .. "% to " .. GREEN .. to .. "%|r " .. word
end
local WRATH_LINE = { nil, grows(100, 135, "Nature"), grows(135, 170, "Nature"), grows(170, 205, "Nature") }
local CLAW_LINE = { nil, grows(90, 122, "Physical"), grows(122, 153, "Physical"), grows(153, 185, "Physical") }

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
      icon = b.icon:GetTexture(), title = c.tooltip.title, face2 = c.tooltip.lines[1], note2 = #c.tooltip.lines > 1 and c.tooltip.lines[#c.tooltip.lines] or nil }
  end
  local function same(got, want, what)
    for _, k in ipairs({ "name", "face", "note", "icon", "title", "face2", "note2" }) do
      eq(got[k], want[k], what .. ": " .. k)
    end
  end
  local function wrath(rank)
    local name = L.CARD_5176 .. (rank > 0 and " " .. ROMAN[rank] or "")
    local face = rank > 0 and WRATH_LINE[rank] or L.CARD_5176_FACE
    return { name = name, face = face, icon = 136006, title = name, face2 = face,
      note2 = rank > 0 and L.RANK_NOTHING_ELSE or nil }
  end
  eq(rawget(L, "CARD_5176_NOTE"), nil, "Wrath's card has no note")
  -- Before the starter is picked: Wrath.
  same(shows(0), wrath(0), "before the starter")
  same(shows(2), wrath(2), "a Rank card before the starter")
  -- With Feral: Claw, its icon and its own face and note.
  w.card.picks[feral] = 1
  for _, rank in ipairs({ 0, 2, 3, 4 }) do
    local name = "Claw" .. (rank > 0 and " " .. ROMAN[rank] or "")
    local face = rank > 0 and CLAW_LINE[rank] or L.LOOK_DRUID_5176_FACE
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
  eq(table.concat(T.sortedKeysAny(looks), " "), "DRUID SHAMAN", "only the Druid and the Shaman have a look")
  eq(table.concat(T.sortedKeysAny(looks.DRUID), " "), "5176", "the Druid's on its kit card alone")
  eq(table.concat(T.sortedKeysAny(looks.SHAMAN), " "), "403", "the Shaman's on its kit card alone")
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
      T.showDraft(c, ans)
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

---------------------------------------------------------------------------
-- Refresh and Banish beside Skip: shown in a wave draft while the run or
-- the profile has uses of their kind, Banish arming the offers first, and
-- every click waiting for the last input and BUSY seconds.

local E = 1e-6
local BUSY = 0.4
local SHUT, USABLE, ARMED = "0.22,0.22,0.22", "1.00,0.82,0.00", "0.85,0.05,0.05"
local RED, GOLD = "1.00,0.40,0.40", "1.00,0.82,0.00"

local function colour(col) return ("%.2f,%.2f,%.2f"):format(col[1], col[2], col[3]) end

-- What Panels last handed the tooltip: owner, title and its lines, each
-- as { text, colour }.
local function recordTips(ans)
  local tip, real = {}, ans.Api.showTooltip
  ans.Api.showTooltip = function(owner, title, lines)
    tip.owner, tip.title, tip.lines = owner, title, {}
    for i, l in ipairs(lines) do tip.lines[i] = { text = l.text, color = colour({ l.r, l.g, l.b }) } end
    return real(owner, title, lines)
  end
  return tip
end

local function lastLine(tip) return tip.lines[#tip.lines] end

-- A run of class (the Mage by default) at keystone +2 with Refresh rank r
-- and Banish rank b bought, its starter draft open. The points granted pay
-- for the ranks, so no repair trims them.
local function usesRun(r, b, class, opts)
  local c = T.client(opts)
  local ans = c.start()
  c.slash("/kk")
  c.slash("/kk class " .. (class or "mage"))
  local Main, P = ans.Main, ans.Sim.Progress
  local profile, key = Main.profile(), Main.class()
  P.grant(profile, key, 20)
  P.unlock(profile, key, 2)
  Main.setLevel(2)
  profile.keep.ranks[3], profile.keep.ranks[4] = r, b
  c.seedRandom(3)
  c.click(ans.Panels.frames.setup.start)
  local w = ans.Driver.getWorld()
  eq(w.header.keystone, 2, "a +2 run")
  eq(ans.Panels.current(), "draft", "the starter draft")
  return c, ans, w
end

-- Takes the starter's first offer and plays on to the first wave draft.
local function toWaveDraft(c, ans, w)
  local p = ans.Panels.frames.draft
  c.click(p.offers[1])
  local frames = 0
  repeat
    c.frame(0.15)
    frames = frames + 1
  until (w.draft.open == 1 and w.draft.n > 0) or w.status ~= "running" or frames > 20000
  check(w.draft.open == 1 and w.draft.n > 0, "a wave draft opens")
  T.showDraft(c, ans)
  eq(ans.Panels.current(), "draft", "on the draft panel")
  return p
end

-- How a use button shows: hidden, grey, use or armed, each checked
-- against its border.
local function look(b)
  if not b:IsShown() then return "hidden" end
  local border = colour(b.border.color)
  if b.icon.desaturated then
    eq(border, SHUT, "a greyed button's border")
    return "grey"
  end
  if border == ARMED then return "armed" end
  eq(border, USABLE, "a usable button's border")
  return "use"
end

local function looks(p) return look(p.refresh) .. " " .. look(p.banish) end
local function corners(p) return p.refresh.corner:GetText() .. " " .. p.banish.corner:GetText() end

-- The log's entries of kind.
local function logged(w, kind)
  local n = 0
  for i = 1, w.inputLog.n do
    if w.inputLog.kind[i] == kind then n = n + 1 end
  end
  return n
end

-- The icons the open draft offers, as a set.
local function shownIcons(w)
  local d, out = w.draft, {}
  for i = 1, d.offerN do out[w.spec.cards[d.card[i]].icon] = true end
  return out
end

-- Waits out the click lock.
local function settle(c)
  for _ = 1, 3 do c.frame(0.15) end
end

test("draft uses: hidden in the starter draft and with no rank owned, greyed when bought after the run began, the uses left in the corners", function()
  local c, ans, w = usesRun(3, 2)
  local L = ans.L
  local p = ans.Panels.frames.draft
  eq(looks(p), "hidden hidden", "the starter draft")
  toWaveDraft(c, ans, w)
  eq(w.draft.refresh .. " " .. w.draft.banish, "3 2", "the run's uses")
  eq(looks(p), "use use", "a wave draft")
  eq(corners(p), "3 2", "the uses left in the corners")
  eq(p.refresh.icon:GetTexture(), 134493, "Refresh's node icon")
  eq(p.banish.icon:GetTexture(), 136135, "Banish's node icon")
  local tip = recordTips(ans)
  c.hover(p.refresh)
  eq(tip.title, L.KEEP_3, "Refresh's tooltip title")
  eq(tip.lines[1].text, L.REFRESH_TIP, "what a Refresh does")
  eq(lastLine(tip).text .. "|" .. lastLine(tip).color, L.USES_LEFT_FMT:format(3) .. "|" .. GOLD, "the uses left")
  c.hover(p.banish)
  eq(tip.title, L.KEEP_4, "Banish's tooltip title")
  eq(tip.lines[1].text .. "|" .. tip.lines[2].text, L.BANISH_TIP .. "|" .. L.BANISH_HOW, "what a Banish does and how")
  eq(lastLine(tip).text .. "|" .. lastLine(tip).color, L.USES_LEFT_FMT:format(2) .. "|" .. GOLD, "its uses left")

  -- No rank owned: hidden in a wave draft too.
  local c2, ans2, w2 = usesRun(0, 0)
  local p2 = toWaveDraft(c2, ans2, w2)
  eq(looks(p2), "hidden hidden", "no rank owned")
  -- Bought during the run: greyed, no use in the corner, and why.
  local tip2 = recordTips(ans2)
  local profile = ans2.Main.profile()
  profile.keep.ranks[3], profile.keep.ranks[4] = 1, 1
  ans2.Panels.refresh()
  eq(looks(p2), "grey grey", "owned, not in the run")
  eq(corners(p2), "0 0", "no use")
  for _, b in ipairs({ p2.refresh, p2.banish }) do
    c2.hover(b)
    eq(lastLine(tip2).text .. "|" .. lastLine(tip2).color, L.USES_IDLE .. "|" .. RED, "why it does nothing")
    local n = w2.inputLog.n
    c2.click(b)
    eq(w2.inputLog.n, n, "a click on it does nothing")
    eq(looks(p2), "grey grey", "nor arms")
  end
  profile.keep.ranks[4] = 0
  ans2.Panels.refresh()
  eq(looks(p2), "grey hidden", "Refresh alone owned")

  -- One kind in the run: the other hidden.
  for _, ranks in ipairs({ { 2, 0, "use hidden" }, { 0, 2, "hidden use" } }) do
    local c3, ans3, w3 = usesRun(ranks[1], ranks[2])
    local p3 = toWaveDraft(c3, ans3, w3)
    local what = "Refresh " .. ranks[1] .. ", Banish " .. ranks[2]
    eq(looks(p3), ranks[3], what)
    local shown = p3.refresh:IsShown() and p3.refresh or p3.banish
    eq(shown.corner:GetText(), "2", what .. ": its uses in the corner")
  end
end)

test("draft uses: a Refresh deals new offers one frame later and spends one use, and clicks wait for the input and 0.4 s", function()
  local c, ans, w = usesRun(3, 2)
  local p = toWaveDraft(c, ans, w)
  local d = w.draft
  local before, k, n0 = shownIcons(w), d.n, w.inputLog.n
  check(ans.Sim.Draft.canRefresh(w), "a Refresh can be taken")
  c.click(p.refresh)
  eq(logged(w, "refresh"), 1, "one refresh logged")
  eq(w.queue.n, 1, "it waits for the next step")
  -- While it waits, no click queues anything.
  c.click(p.refresh)
  c.click(p.offers[1])
  c.click(p.skip)
  c.click(p.banish)
  eq(w.inputLog.n, n0 + 1, "nothing more logged while the input waits")
  eq(look(p.banish), "use", "Banish not armed")
  c.frame(0.1)
  eq(w.queue.n, 0, "applied")
  eq(d.open .. " " .. d.n, "1 " .. k, "the draft stays open")
  eq(d.offerN, w.spec.offers, "a full draft")
  for i = 1, d.offerN do
    local icon = w.spec.cards[d.card[i]].icon
    check(not before[icon], "offer " .. i .. ": an icon not shown before")
    eq(p.offers[i].icon:GetTexture(), icon, "offer " .. i .. " shows the new card")
  end
  eq(d.refresh, 2, "a use spent")
  eq(corners(p), "2 2", "Refresh's count drops, Banish's stays")
  -- Until 0.4 s after the click, no click queues anything.
  check(ans.Sim.Draft.canRefresh(w), "another Refresh can be taken")
  c.click(p.refresh)
  c.click(p.offers[1])
  c.click(p.skip)
  c.click(p.banish)
  eq(w.inputLog.n, n0 + 1, "nothing logged within 0.4 s")
  eq(look(p.banish), "use", "Banish not armed within 0.4 s")
  eq(d.open, 1, "the draft still open")
  c.frame(BUSY - 0.1 - 0.01)
  c.click(p.refresh)
  c.click(p.offers[1])
  c.click(p.skip)
  c.click(p.banish)
  eq(w.inputLog.n, n0 + 1, "nothing logged 0.39 s after the click")
  eq(look(p.banish), "use", "Banish not armed 0.39 s after the click")
  c.frame(0.06)
  c.click(p.refresh)
  eq(logged(w, "refresh"), 2, "a click after 0.4 s takes")
  -- A hitch longer than 0.4 s drops its frame, so the input still waits:
  -- clicks still queue nothing.
  c.frame(BUSY + 0.1)
  eq(w.queue.n, 1, "still waiting after the hitch")
  c.click(p.offers[1])
  c.click(p.skip)
  c.click(p.refresh)
  eq(w.inputLog.n, n0 + 2, "nothing logged while it waits, the lock's time gone")
  c.frame(0.1)
  eq(w.queue.n .. " " .. d.refresh .. " " .. d.open, "0 1 1", "applied, the draft open")
end)

test("draft uses: Banish arms the offers; Banish, Cancel, Refresh, a right click and a hide each disarm with nothing spent", function()
  local c, ans, w = usesRun(3, 2)
  local L = ans.L
  local p = toWaveDraft(c, ans, w)
  local tip = recordTips(ans)
  local d = w.draft
  local sub, skip, n0 = p.sub:GetText(), p.skip:GetText(), w.inputLog.n
  local function arm(what)
    settle(c)
    c.click(p.banish)
    eq(look(p.banish), "armed", what .. ": armed")
  end
  local function disarmed(what)
    eq(looks(p), "use use", what .. ": disarmed")
    eq(p.sub:GetText(), sub, what .. ": the sub line back")
    eq(colour(p.sub.textColor), "1.00,1.00,1.00", what .. ": in white")
    eq(p.skip:GetText(), skip, what .. ": Skip back")
    for i = 1, d.offerN do check(colour(p.offers[i].border.color) ~= ARMED, what .. ": offer " .. i .. "'s own border") end
    eq(w.inputLog.n, n0, what .. ": nothing logged")
    eq(d.refresh .. " " .. d.banish .. " " .. d.open, "3 2 1", what .. ": nothing spent, the draft open")
  end
  arm("first")
  eq(p.sub:GetText(), L.BANISH_PICK, "the sub line asks for a card")
  eq(colour(p.sub.textColor), RED, "in red")
  for i = 1, d.offerN do eq(colour(p.offers[i].border.color), ARMED, "offer " .. i .. ": the armed border") end
  eq(p.skip:GetText(), L.CANCEL, "Skip reads Cancel")
  eq(look(p.refresh), "grey", "Refresh greyed")
  c.hover(p.banish)
  eq(lastLine(tip).text, L.BANISH_CANCEL, "Banish's tooltip says how to stop")
  c.hover(p.offers[1])
  eq(lastLine(tip).text .. "|" .. lastLine(tip).color,
    (d.rank[1] > 0 and L.BANISH_RANK or L.BANISH_OFFER) .. "|" .. RED, "the offer's tooltip says what a Banish does")
  c.click(p.banish)
  disarmed("Banish again")
  c.hover(p.banish)
  check(lastLine(tip).text ~= L.BANISH_CANCEL, "no stop line once disarmed")
  c.hover(p.offers[1])
  check(lastLine(tip).text ~= L.BANISH_OFFER and lastLine(tip).text ~= L.BANISH_RANK, "nor on the offer")
  arm("Cancel")
  c.click(p.skip)
  disarmed("Cancel")
  eq(logged(w, "pick"), 1, "no pick but the starter's")
  arm("Refresh")
  c.click(p.refresh)
  disarmed("Refresh")
  arm("a right click on an offer")
  c.click(p.offers[2], "RightButton")
  disarmed("a right click on an offer")
  arm("a right click on Banish")
  c.click(p.banish, "RightButton")
  disarmed("a right click on Banish")
  -- A hide: the pause menu, then Resume.
  arm("a hide")
  p.offers[1].scripts.OnEnter(p.offers[1])
  check(c.tooltip:IsShown(), "a tooltip on an offer")
  c.click(c.button(L.PAUSE))
  check(not p:IsShown(), "the panel hidden by the pause menu")
  check(not c.tooltip:IsShown(), "and its tooltip")
  c.click(c.button(L.RESUME))
  eq(ans.Panels.current(), "draft", "the draft again")
  disarmed("a hide")
  -- A redraw that finds fewer Banishes left.
  arm("fewer Banishes")
  d.banish = 1
  ans.Panels.refresh()
  eq(look(p.banish), "use", "fewer Banishes left: disarmed")
  d.banish = 2
  ans.Panels.refresh()
  disarmed("fewer Banishes")
  -- Armed over a Rank card: its own line.
  local spell = find(w.spec, function(card) return card.kind == D.CARD_SPELL and card.maxRank > 1 end)
  offer(ans, w, { { spell, 0 }, { spell, 2 }, { spell, 0 } })
  arm("over a Rank card")
  c.hover(p.offers[2])
  eq(lastLine(tip).text, L.BANISH_RANK, "a Rank card: no more ranks")
  c.hover(p.offers[1])
  eq(lastLine(tip).text, L.BANISH_OFFER, "a card: never offered again")
end)

test("draft uses: closing the window by its close button or by /kk disarms Banish and leaves no tooltip", function()
  local c, ans, w = usesRun(3, 2)
  local L = ans.L
  local p = toWaveDraft(c, ans, w)
  local sub, skip, n0 = p.sub:GetText(), p.skip:GetText(), w.inputLog.n
  local close
  for _, f in ipairs(c.frames) do
    if f.template == "UIPanelCloseButton" and f:IsVisible() then close = f end
  end
  check(close, "the window's close button")
  local ways = {
    { "the close button", function() c.click(close) end },
    { "/kk", function() c.slash("/kk") end },
  }
  for _, way in ipairs(ways) do
    local what = way[1]
    settle(c)
    c.click(p.banish)
    eq(look(p.banish), "armed", what .. ": armed")
    p.offers[1].scripts.OnEnter(p.offers[1])
    check(c.tooltip:IsShown(), what .. ": a tooltip on an offer")
    way[2]()
    check(not p:IsVisible(), what .. ": the window closed")
    c.slash("/kk")
    c.click(c.button(L.RESUME))
    eq(ans.Panels.current(), "draft", what .. ": the draft again")
    eq(looks(p), "use use", what .. ": disarmed")
    eq(p.sub:GetText() .. "|" .. p.skip:GetText(), sub .. "|" .. skip, what .. ": the sub line and Skip back")
    for i = 1, w.draft.offerN do check(colour(p.offers[i].border.color) ~= ARMED, what .. ": offer " .. i .. "'s own border") end
    check(not c.tooltip:IsShown(), what .. ": no tooltip back")
    eq(w.inputLog.n, n0, what .. ": nothing logged")
  end
  -- Another panel shown in the draft's place disarms too.
  settle(c)
  c.click(p.banish)
  eq(look(p.banish), "armed", "armed again")
  ans.Panels.show("talents")
  ans.Panels.show("draft")
  eq(looks(p), "use use", "another panel shown: disarmed")
  -- The next left click on an offer picks it; it never banishes.
  settle(c)
  c.click(p.offers[1])
  eq(w.inputLog.n .. " " .. w.inputLog.kind[w.inputLog.n], (n0 + 1) .. " pick", "a pick logged")
  eq(logged(w, "banish"), 0, "no banish")
end)

test("draft uses: a double click that disarms Banish logs nothing and leaves it disarmed", function()
  local c, ans, w = usesRun(3, 2)
  local p = toWaveDraft(c, ans, w)
  local d, n0, skip = w.draft, w.inputLog.n, p.skip:GetText()
  local ways = {
    { "Cancel", function() c.click(p.skip); c.click(p.skip) end },
    { "the greyed Refresh", function() c.click(p.refresh); c.click(p.refresh) end },
    { "Banish", function() c.click(p.banish); c.click(p.banish) end },
    { "a right click on an offer, then a left click", function() c.click(p.offers[1], "RightButton"); c.click(p.offers[1]) end },
    { "a right click on Banish, then a left click on an offer", function() c.click(p.banish, "RightButton"); c.click(p.offers[1]) end },
  }
  for _, way in ipairs(ways) do
    local what = way[1]
    settle(c)
    c.click(p.banish)
    eq(look(p.banish), "armed", what .. ": armed")
    way[2]()
    eq(looks(p), "use use", what .. ": disarmed")
    eq(p.skip:GetText(), skip, what .. ": Skip back")
    eq(w.inputLog.n .. " " .. w.queue.n, n0 .. " 0", what .. ": nothing logged")
    c.frame(0.1)
    eq(d.open .. " " .. d.refresh .. " " .. d.banish, "1 3 2", what .. ": the draft open, nothing spent")
  end
  -- A Refresh greyed for want of offers disarms too, and refreshes nothing.
  offer(ans, w, { { d.card[1], d.rank[1] }, { d.card[2], d.rank[2] } })
  settle(c)
  c.click(p.banish)
  eq(looks(p), "grey armed", "armed over a short draft")
  c.click(p.refresh)
  eq(looks(p), "grey use", "disarmed by the greyed Refresh")
  eq(w.inputLog.n, n0, "nothing logged")
  -- Once the lock is over, Skip skips.
  settle(c)
  c.click(p.skip)
  eq(w.inputLog.kind[w.inputLog.n] .. " " .. w.inputLog.a[w.inputLog.n], "pick 0", "Skip skips")
end)

test("draft uses: the tooltip under the pointer on Refresh or on Banish follows what a click changes", function()
  local c, ans, w = usesRun(1, 2)
  local L = ans.L
  local p = toWaveDraft(c, ans, w)
  local tip = recordTips(ans)
  p.refresh.scripts.OnEnter(p.refresh)
  eq(lastLine(tip).text, L.USES_LEFT_FMT:format(1), "one Refresh left")
  c.click(p.refresh)
  c.frame(0.1)
  eq(w.draft.refresh, 0, "the Refresh applied")
  eq(tip.owner, p.refresh, "the tooltip still on Refresh")
  eq(lastLine(tip).text .. "|" .. lastLine(tip).color, L.USES_NONE .. "|" .. RED, "none left, without a new hover")
  check(c.tooltip:IsShown(), "shown")
  settle(c)
  p.banish.scripts.OnEnter(p.banish)
  eq(lastLine(tip).text, L.USES_LEFT_FMT:format(2), "two Banishes left")
  c.click(p.banish)
  eq(tip.owner, p.banish, "the tooltip still on Banish")
  eq(lastLine(tip).text, L.BANISH_CANCEL, "armed: how to stop, without a new hover")
  c.click(p.banish, "RightButton")
  eq(lastLine(tip).text, L.USES_LEFT_FMT:format(2), "disarmed: the count again")
  check(c.tooltip:IsShown(), "still shown")
end)

test("draft uses: a right click on an offer or on Banish that is not armed does nothing", function()
  local c, ans, w = usesRun(3, 2)
  local p = toWaveDraft(c, ans, w)
  local n0, d = w.inputLog.n, w.draft
  for i = 1, d.offerN do c.click(p.offers[i], "RightButton") end
  c.click(p.banish, "RightButton")
  eq(w.inputLog.n, n0, "nothing logged")
  eq(w.queue.n, 0, "nothing queued")
  eq(looks(p), "use use", "nothing armed")
  settle(c)
  eq(d.open, 1, "the draft open")
  -- The client delivers no right click to a button that did not ask.
  check(not pcall(c.click, p.skip, "RightButton"), "Skip takes no right click")
  check(not pcall(c.click, p.refresh, "RightButton"), "nor Refresh")
end)

test("draft uses: banishing offer 2 deals a new draft, spends a Banish only, and the tooltip under the cursor shows the new card", function()
  local c, ans, w = usesRun(3, 2)
  local L = ans.L
  local p = toWaveDraft(c, ans, w)
  local tip = recordTips(ans)
  local d, spec = w.draft, w.spec
  local before, k = shownIcons(w), d.n
  local gone = d.card[2]
  local goneIcon = spec.cards[gone].icon
  -- The pointer rests on offer 2.
  p.offers[2].scripts.OnEnter(p.offers[2])
  eq(tip.owner, p.offers[2], "the tooltip on offer 2")
  c.click(p.banish)
  c.click(p.offers[2])
  eq(logged(w, "banish"), 1, "one banish logged")
  eq(w.inputLog.a[w.inputLog.n], 2, "of offer 2")
  eq(look(p.banish), "use", "disarmed once it is queued")
  c.frame(0.1)
  eq(w.card.banned[gone], 1, "the card banned")
  eq(d.open .. " " .. d.n, "1 " .. k, "the draft stays open")
  eq(d.offerN, spec.offers, "a full new draft")
  for i = 1, d.offerN do
    local icon = spec.cards[d.card[i]].icon
    check(icon ~= goneIcon, "offer " .. i .. ": not the banished icon")
    check(not before[icon], "offer " .. i .. ": an icon not shown before")
    eq(p.offers[i].icon:GetTexture(), icon, "offer " .. i .. " shows the new card")
  end
  eq(d.banish .. " " .. d.refresh, "1 3", "a Banish spent, no Refresh")
  eq(corners(p), "3 1", "the corners")
  -- The tooltip still under the pointer names the card now in place 2.
  local key = ans.Labels.cardKey(spec, w.header.class, w.card.picks, d.card[2])
  local title = rawget(L, key .. "_TIP") or L[key]
  if d.rank[2] > 0 then title = title .. " " .. ROMAN[d.rank[2]] end
  eq(tip.owner, p.offers[2], "the tooltip still on offer 2")
  eq(tip.title, title, "naming the card now there")
  check(c.tooltip:IsShown(), "shown")
  -- A pick then works.
  c.frame(BUSY)
  local picked, picks = d.card[1], w.card.picks[d.card[1]]
  c.click(p.offers[1])
  c.frame(0.15)
  eq(d.open, 0, "the pick closes the draft")
  eq(w.card.picks[picked], picks + 1, "the card taken")
end)

test("draft uses: greyed when used up, when the draft is short for a Refresh, and with no offer to banish", function()
  local c, ans, w = usesRun(1, 1)
  local L = ans.L
  local p = toWaveDraft(c, ans, w)
  local tip = recordTips(ans)
  local d = w.draft
  c.click(p.refresh)
  settle(c)
  c.click(p.banish)
  c.click(p.offers[1])
  settle(c)
  eq(d.refresh .. " " .. d.banish, "0 0", "both used up")
  eq(looks(p), "grey grey", "both greyed")
  eq(corners(p), "0 0", "none left")
  local n = w.inputLog.n
  c.click(p.refresh)
  c.click(p.banish)
  eq(w.inputLog.n, n, "a click does nothing")
  eq(looks(p), "grey grey", "nor arms")
  eq(p.skip:GetText(), ans.Panels.skipLabel(w.spec.skipHealBp), "Skip still skips")
  for _, b in ipairs({ p.refresh, p.banish }) do
    c.hover(b)
    eq(lastLine(tip).text .. "|" .. lastLine(tip).color, L.USES_NONE .. "|" .. RED, "none left, in the tooltip")
  end
  -- Uses left, but a draft short of offers: Refresh greyed, Banish not.
  local c2, ans2, w2 = usesRun(3, 3)
  local p2 = toWaveDraft(c2, ans2, w2)
  local tip2 = recordTips(ans2)
  local d2 = w2.draft
  -- The pointer on offer 3, which the shorter draft hides: its tooltip goes.
  p2.offers[3].scripts.OnEnter(p2.offers[3])
  check(c2.tooltip:IsShown(), "a tooltip on offer 3")
  offer(ans2, w2, { { d2.card[1], d2.rank[1] }, { d2.card[2], d2.rank[2] } })
  check(not c2.tooltip:IsShown(), "gone with offer 3")
  eq(looks(p2), "grey use", "two offers")
  c2.hover(p2.refresh)
  eq(lastLine(tip2).text .. "|" .. lastLine(tip2).color, L.REFRESH_SHORT .. "|" .. RED, "too few for a Refresh")
  local n2 = w2.inputLog.n
  c2.click(p2.refresh)
  eq(w2.inputLog.n, n2, "a click does nothing")
  offer(ans2, w2, {})
  eq(looks(p2), "grey grey", "no offer")
  c2.hover(p2.banish)
  eq(lastLine(tip2).text .. "|" .. lastLine(tip2).color, L.BANISH_NONE .. "|" .. RED, "nothing to banish")
  c2.click(p2.banish)
  eq(look(p2.banish), "grey", "a click does not arm")
  check(p2.sub:GetText() ~= L.BANISH_PICK, "no armed line")
end)

-- Region r's rectangle on the screen as { left, right, bottom, top },
-- grown by out on every side.
local function box(c, r, out)
  local l, b, w, h = c.rect(r)
  out = out or 0
  return { l - out, l + w + out, b - out, b + h + out }
end

local function overlap(a, b)
  return a[1] < b[2] - E and b[1] < a[2] - E and a[3] < b[4] - E and b[3] < a[4] - E
end

local function inside(a, b)
  return a[1] >= b[1] - E and a[2] <= b[2] + E and a[3] >= b[3] - E and a[4] <= b[4] + E
end

test("draft uses: the buttons and the armed line fit the panel at any size, and a reload brings back the offers, uses and banned card", function()
  local c, ans, w = usesRun(3, 3)
  local L = ans.L
  local p = toWaveDraft(c, ans, w)
  local d, spec = w.draft, w.spec
  local spell = find(spec, function(card) return card.kind == D.CARD_SPELL and card.maxRank > 1 end)
  local list = { { d.card[1], d.rank[1] }, { d.card[2], d.rank[2] }, { d.card[3], d.rank[3] } }
  -- Four offers put the buttons lowest.
  offer(ans, w, { list[1], list[2], list[3], { spell, 0 } })
  for _, size in ipairs({ { 1000, 1000 }, { 100, 100 } }) do
    ans.Panels.layout(size[1], size[2])
    local what = size[1] .. ": "
    local s = p:GetEffectiveScale()
    local panel = box(c, p)
    local mid = (panel[1] + panel[2]) / 2
    local skip = box(c, p.skip)
    for _, name in ipairs({ "refresh", "banish" }) do
      local b = p[name]
      check(b:IsVisible(), what .. name .. " shown")
      local r = box(c, b, 2 * s)
      check(inside(r, panel), what .. name .. " inside the panel")
      check(not overlap(r, skip), what .. name .. " clear of Skip")
      for i = 1, 4 do
        check(not overlap(r, box(c, p.offers[i], 2 * s)), what .. name .. " clear of offer " .. i .. "'s border")
      end
      local cb = box(c, b)
      eq(("%.0f"):format(((cb[1] + cb[2]) / 2 - mid) / s), name == "refresh" and "-114" or "114", what .. name .. "'s x")
    end
    -- The armed line: one line, its text inside the panel.
    c.click(p.banish)
    eq(p.sub:GetText(), L.BANISH_PICK, what .. "armed")
    local sl, sb, _, sh = c.rect(p.sub)
    local width = #p.sub:GetText() * 5 * s
    check(not p.sub.w and #p.sub.points == 1 and p.sub.points[1].point == "TOP", what .. "a centred line as wide as its text")
    check(sl - width / 2 >= panel[1] - E and sl + width / 2 <= panel[2] + E, what .. "the armed line inside the panel's sides")
    check(sb + sh <= panel[4] + E and sb + sh - 10 * s >= box(c, p.offers[1], 2 * s)[4] - E,
      what .. "between the title and the offers")
    c.click(p.banish)
    settle(c)
  end
  offer(ans, w, list)
  -- A Refresh and a Banish, then a reload in the draft.
  c.click(p.refresh)
  settle(c)
  c.click(p.banish)
  c.click(p.offers[1])
  settle(c)
  eq(d.refresh .. " " .. d.banish, "2 2", "one of each spent")
  local function state(world)
    local offers, banned = {}, {}
    for i = 1, world.draft.offerN do offers[i] = world.draft.card[i] .. ":" .. world.draft.rank[i] end
    for i = 1, spec.cardN do
      if world.card.banned[i] == 1 then banned[#banned + 1] = i end
    end
    return table.concat(offers, " "), table.concat(banned, " ")
  end
  local offers, banned = state(w)
  check(banned ~= "" and not banned:find(" "), "one card banned: " .. banned)
  local hash = ans.Sim.hash(w)
  c.fire("PLAYER_LOGOUT")
  local c2 = T.client({ saved = T.deepCopy(c.env.KeystoneKeepDB) })
  local ans2 = c2.start()
  c2.slash("/kk")
  local w2 = ans2.Driver.getWorld()
  check(w2 and w2 ~= w, "the run restored")
  eq(ans2.Sim.hash(w2), hash, "as it was saved")
  c2.click(c2.button(L.RESUME))
  eq(ans2.Panels.current(), "draft", "the draft again")
  local p2 = ans2.Panels.frames.draft
  local offers2, banned2 = state(w2)
  eq(offers2, offers, "the same offers")
  eq(banned2, banned, "the same banned card")
  eq(corners(p2), "2 2", "the same uses left")
  eq(looks(p2), "use use", "both usable")
  for i = 1, w2.draft.offerN do
    eq(p2.offers[i].icon:GetTexture(), spec.cards[w2.draft.card[i]].icon, "offer " .. i .. " shown")
  end
end, nil, 1)

---------------------------------------------------------------------------
-- The Skip button reads the heal a Skip gives, and plain Skip on a set
-- whose Skip heals nothing, as on the roster's rules.

-- A run of class (a class key or the legacy set) with the window at its
-- default or its smallest size, played to its first wave draft; healBp,
-- when given, replaces the heal of the set's Skip.
local function skipDraft(class, size, healBp)
  local saved = size == "smallest" and { window = { point = "LEFT", relPoint = "LEFT", x = 40, y = 0, w = 1, h = 1 } }
    or nil
  local c = T.client({ saved = saved })
  local ans = c.start()
  if healBp then
    local set = ans.Content.sets[class]
    local rules = {}
    for k, v in pairs(set.rules) do rules[k] = v end
    rules.skipHealBp = healBp
    set.rules = rules
  end
  if class == T.LEGACY then
    T.loadLegacy(ans)
    local classes = ans.Content.classes
    classes[#classes + 1] = T.LEGACY
    check(ans.Main.setClass(T.LEGACY), "the legacy set chosen")
    c.slash("/kk")
  else
    c.slash("/kk")
    c.slash("/kk class " .. class:lower())
  end
  eq(ans.Main.class(), class, class .. " chosen")
  local frame = c.env.KeystoneKeepFrame
  if size == "smallest" then
    eq(frame:GetHeight(), frame.bounds[2], class .. ": the window at its smallest height")
  else
    eq(frame:GetHeight(), math.floor(c.screenH * 0.4 + 0.5), class .. ": the window at its default height")
  end
  c.seedRandom(3)
  c.click(ans.Panels.frames.setup.start)
  local w = ans.Driver.getWorld()
  return c, ans, w, toWaveDraft(c, ans, w)
end

-- Checks that the Skip button shows text, one line in the template's
-- 12 px font that fits the button's width.
local function skipReads(c, p, text, what)
  check(p.skip:IsVisible(), what .. ": Skip shown")
  eq(p.skip:GetText(), text, what .. ": Skip's label")
  local _, _, bw = c.rect(p.skip)
  local tw = #text * 5 * 12 / 10 * p.skip:GetEffectiveScale()
  check(tw <= bw + E, ("%s: %q takes about %.1f px, in %.1f"):format(what, text, tw, bw))
end

test("draft: on the roster, whose Skip heals nothing, the Skip button reads plain Skip and fits, default and smallest", function()
  local n = 0
  for _, class in ipairs({ "DRUID", "WARRIOR" }) do
    check(ns.Content.sets[class].rules == ns.Content.roster.rules, class .. " plays the roster's rules")
    for _, size in ipairs({ "default", "smallest" }) do
      local c, ans, w, p = skipDraft(class, size)
      eq(w.spec.skipHealBp, 0, class .. ": a Skip heals nothing")
      eq(ans.L.SKIP, "Skip", "the plain label")
      skipReads(c, p, ans.L.SKIP, class .. " " .. size)
      n = n + 1
    end
  end
  eq(n, 4, "two classes at two sizes")
end, nil, 1)

test("draft: the Skip label is plain Skip with no heal, else the heal in whole percent rounded half up, 1% at least", function()
  local ans = T.client().start()
  local got = {}
  for _, bp in ipairs({ 0, 1, 49, 50, 100, 149, 150, 300, 10000 }) do
    got[#got + 1] = bp .. "=" .. ans.Panels.skipLabel(bp)
  end
  eq(table.concat(got, "; "), "0=Skip; 1=Skip: heal 1%; 49=Skip: heal 1%; 50=Skip: heal 1%; 100=Skip: heal 1%; "
    .. "149=Skip: heal 1%; 150=Skip: heal 2%; 300=Skip: heal 3%; 10000=Skip: heal 100%", "the labels")
end)

test("draft: a set whose Skip heals 1%, or less than 1%, reads 1% on the button, and fits", function()
  for _, bp in ipairs({ 100, 1 }) do
    local c, ans, w, p = skipDraft("MAGE", "default", bp)
    eq(w.spec.skipHealBp, bp, "a Skip heals " .. bp .. " bp")
    skipReads(c, p, "Skip: heal 1%", bp .. " bp heal")
  end
end, nil, 1)

test("draft: on the roster, Banish turns Skip into Cancel and a second click turns it back", function()
  for _, class in ipairs({ "druid", "warrior" }) do
    local c, ans, w = usesRun(3, 2, class)
    check(ans.Content.sets[ans.Main.class()].rules == ans.Content.roster.rules, class .. " plays the roster's rules")
    local p = toWaveDraft(c, ans, w)
    eq(w.spec.skipHealBp, 0, class .. ": a Skip heals nothing")
    eq(p.skip:GetText(), ans.L.SKIP, class .. ": plain Skip")
    settle(c)
    c.click(p.banish)
    eq(look(p.banish), "armed", class .. ": Banish armed")
    eq(p.skip:GetText(), ans.L.CANCEL, class .. ": Skip reads Cancel")
    c.click(p.banish)
    eq(look(p.banish), "use", class .. ": disarmed")
    eq(p.skip:GetText(), ans.L.SKIP, class .. ": plain Skip back")
  end
end, nil, 1)

test("draft: on the legacy set the Skip button reads its 3% heal and fits, default and smallest", function()
  for _, size in ipairs({ "default", "smallest" }) do
    local c, ans, w, p = skipDraft(T.LEGACY, size)
    eq(w.spec.skipHealBp, 300, "a Skip heals 3%")
    skipReads(c, p, "Skip: heal 3%", "legacy " .. size)
    eq(ans.Panels.skipLabel(w.spec.skipHealBp), "Skip: heal 3%", "the heal's label")
  end
end, nil, 1)

test("mock client: a click with a mouse button the button did not register raises", function()
  local c = T.client()
  local b = c.env.CreateFrame("Button", nil, c.UIParent)
  local got = {}
  b:SetScript("OnClick", function(_, mouse) got[#got + 1] = mouse end)
  c.click(b)
  check(not pcall(c.click, b, "RightButton"), "a new button takes no right click")
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  c.click(b, "RightButton")
  b:RegisterForClicks("AnyUp")
  c.click(b, "RightButton")
  b:RegisterForClicks("RightButtonUp")
  check(not pcall(c.click, b), "nor a left click once only the right is registered")
  eq(table.concat(got, " "), "LeftButton RightButton RightButton", "the clicks delivered")
end)

-- A whole run of class on the mock client that spends its uses through
-- the buttons, at most one Banish a draft (on the last offer), picking
-- with family1; its log, replayed from the header as a verifier replays
-- it, reaches the same state.
for _, class in ipairs(ns.Content.classes) do
  test(class .. ": draft uses: a whole session spends every use by its buttons, and its log replays from the header", function()
    local t0 = os.clock()
    local c, ans, w = usesRun(3, 3, class:lower())
    local p = ans.Panels.frames.draft
    local pick = T.Balance.makePicker("family1")
    local state = { r = 1 + w.header.seed % 2147483646 }
    local frames, spentIn = 0, -1
    while w.status == "running" and frames < 200000 do
      local d = w.draft
      if d.open == 1 and w.queue.n == 0 then
        T.showDraft(c, ans)
        eq(ans.Panels.current(), "draft", "the draft shows at tick " .. w.tick)
        if spentIn ~= d.n and look(p.banish) == "use" then
          c.click(p.banish)
          c.click(p.offers[d.offerN])
          spentIn = d.n
          settle(c)
        elseif look(p.refresh) == "use" then
          c.click(p.refresh)
          settle(c)
        else
          local i = pick(w, state)
          c.click(i > 0 and p.offers[i] or p.skip)
        end
      end
      c.frame(0.15)
      frames = frames + 1
    end
    check(w.status == "won" or w.status == "lost", class .. ": the run ended: " .. w.status)
    eq(logged(w, "refresh") .. " " .. logged(w, "banish"), "3 3", class .. ": every use logged")
    eq(w.draft.refresh .. " " .. w.draft.banish, "0 0", class .. ": every use spent")
    local Sim2, h = ans.Sim, w.header
    local r = Sim2.newRun({ seed = h.seed, keystone = h.keystone, class = h.class, nodes = h.nodes, keep = h.keep,
      ult = h.ult })
    local log = T.logInputs(w)
    local cursor, refused = 1, 0
    while r.status == "running" and r.tick < T.Balance.LIMIT do
      while cursor <= #log and log[cursor][1] <= r.tick do
        local e = log[cursor]
        if e[1] ~= r.tick or not Sim2.queueInput(r, e[2], e[3], e[4]) then refused = refused + 1 end
        cursor = cursor + 1
      end
      if r.draft.open == 1 and r.queue.n == 0 then break end
      Sim2.step(r)
      Sim2.drainEvents(r, function() end)
    end
    eq(refused, 0, class .. ": log entries refused on replay")
    eq(r.status .. " " .. r.tick, w.status .. " " .. w.tick, class .. ": the replay's end")
    eq(Sim2.hash(r), Sim2.hash(w), class .. ": the replay's hash")
    print(("     %s session: %s at wave %d, tick %d, %d frames, %d inputs logged, %.2f s"):format(class, w.status,
      w.wave, w.tick, frames, w.inputLog.n, os.clock() - t0))
  end, class, 1.5)
end

-- Hands world w to the driver at its starter draft; returns the draft
-- panel, its title, its threat line (nil while hidden) and its second
-- line.
local function starterLine(c, ans, w)
  ans.Driver.setWorld(w)
  ans.Panels.refresh()
  eq(ans.Panels.current(), "draft", "the starter draft")
  local p = ans.Panels.frames.draft
  return p, p.title:GetText(), p.threat:IsShown() and p.threat:GetText() or nil, p.sub:GetText()
end

-- Each threat as the starter draft shows it under its title: its name,
-- then the answer it asks of the tower (design.md, the card draft).
local THREATS = {
  { "Threat: Swarms", "Hit many at once" },
  { "Threat: Casters", "Interrupt or focus them" },
  { "Threat: Zombies", "Stop them before they burst" },
  { "Threat: Brutes", "Armor cuts, single targets" },
}
local ORANGE = "1.00,0.50,0.10"
local WHITE = "1.00,1.00,1.00"

-- The roster's family pairs, as the starter draft's title names them.
local PAIR_TITLES = { "Murlocs and the Scourge", "Defias and the Scourge", "Murlocs and the Defias",
  "Gnolls and the Scourge", "Gnolls and the Defias", "Murlocs and ogres", "Defias and ogres", "Gnolls and ogres",
  "Murlocs and the Legion", "Defias and the Legion", "Gnolls and the Legion" }

-- Threat 3 where the Defias hold the heavy half (pairs 3 and 5).
local DEFIAS_SAPPERS = { "Threat: Sappers", "Stop them before they burst" }
-- Threat 3 where the ogres hold the heavy half (pairs 6, 7 and 8).
local OGRE_FIREGUTS = { "Threat: Fireguts", "Stop them before they blow" }
-- Threat 3 where the demons hold the heavy half (pairs 9, 10 and 11).
local DEMON_INFERNALS = { "Threat: Infernals", "Stop them before they hit" }

-- Threat 3 under each pair: the Scourge's zombies, the Defias' sappers,
-- the ogres' Fireguts or the demons' Infernals, by the pair's heavy half.
local ZOMBIES_LINES = {
  THREATS[3], THREATS[3], DEFIAS_SAPPERS, THREATS[3], DEFIAS_SAPPERS, OGRE_FIREGUTS, OGRE_FIREGUTS, OGRE_FIREGUTS,
  DEMON_INFERNALS, DEMON_INFERNALS, DEMON_INFERNALS,
}

local function seedOf(i) return 1000 + 7919 * i end

-- Checks that font string f's text fits inside panel p's sides at the
-- smallest window, in f's own font: the client's default font runs about
-- 5 units a character at 10 px, in proportion to the font's size.
local function fitsPanel(c, ans, p, f, what)
  ans.Panels.layout(100, 100)
  local s = p:GetEffectiveScale()
  local panel = box(c, p)
  local sl = c.rect(f)
  local width = #f:GetText() * 5 * f.lineHeight / 10 * s
  check(sl - width / 2 >= panel[1] - E and sl + width / 2 <= panel[2] + E,
    ("%s: %q, about %.1f px, inside the panel's %.1f"):format(what, f:GetText(), width, panel[2] - panel[1]))
  ans.Panels.layout(1000, 1000)
  return width, panel[2] - panel[1]
end

test("draft: the starter draft names a roster run's threat under its title in outlined orange, its answer on the second line, and a set without threats keeps its hint", function()
  local c, ans = draftOpen("warrior")
  local L, Sim2 = ans.L, ans.Sim
  local spec = ans.Driver.getWorld().spec
  eq(spec.threatN, 4, "the roster's four threats")
  -- Seeds 1000 + 7919 i: i 4 draws Swarms, i 1 Casters, i 3 Zombies;
  -- then the first that draws Brutes. Their pairs (10, 8, 2 and 1) keep
  -- the shipped words of these threats.
  local seeds = { seedOf(4), seedOf(1), seedOf(3) }
  for i = 1, 100 do
    if not seeds[4] and Sim2.World.threatOf(spec, seedOf(i)) == 4 then seeds[4] = seedOf(i) end
  end
  for t = 1, 4 do
    local w = Sim2.newRun({ seed = seeds[t], keystone = 1, class = "WARRIOR" })
    eq(w.threat, t, "seed " .. seeds[t] .. "'s threat")
    local p, title, threat, answer = starterLine(c, ans, w)
    eq(title, L["PAIR_" .. w.pair], "seed " .. seeds[t] .. ": its pair's title")
    eq(tostring(threat) .. " | " .. answer, THREATS[t][1] .. " | " .. THREATS[t][2], "threat " .. t .. "'s words")
    eq(p.threat.font, "GameFontNormalOutline", "threat " .. t .. ": its name in outlined letters")
    eq(colour(p.threat.textColor), ORANGE, "threat " .. t .. ": its name in orange")
    eq(colour(p.sub.textColor), WHITE, "threat " .. t .. ": its answer in white")
    eq(p.sub.points[1].rel, p.threat, "threat " .. t .. ": its answer under its name")
    fitsPanel(c, ans, p, p.threat, "threat " .. t .. "'s name")
    fitsPanel(c, ans, p, p.sub, "threat " .. t .. "'s answer")
  end
  -- The Warrior's set with rules that declare no threats: it still draws
  -- pairs, so the title names the pair over the hint.
  local plain = T.deepCopy(ans.Content.sets.WARRIOR)
  plain.rules.threats = nil
  ans.Content.sets.TH_PLAIN_WARRIOR = plain
  local w = Sim2.newRun({ seed = seedOf(1), keystone = 1, class = "TH_PLAIN_WARRIOR" })
  eq(w.threat, 0, "no threat")
  local p, title, threat, line = starterLine(c, ans, w)
  ans.Content.sets.TH_PLAIN_WARRIOR = nil
  eq(threat, nil, "content without threats: no threat line")
  eq(line, L.DRAFT_STARTER_HINT, "content without threats: the hint")
  eq(p.sub.points[1].rel, p.title, "the hint under the title")
  eq(title .. " " .. w.pair, PAIR_TITLES[8] .. " 8", "its pair's title still")
  -- Every answer at most as long as the hint, 36 characters.
  eq(#L.DRAFT_STARTER_HINT, 36, "the hint's length")
  for _, id in ipairs({ "1", "2", "3", "4", "3_DEFIAS", "3_OGRES", "3_DEMONS" }) do
    check(#L["THREAT_ANSWER_" .. id] <= 36, "THREAT_ANSWER_" .. id .. " fits 36 characters")
  end
  eq(rawget(L, "THREAT_NAME_5"), nil, "four threats")
end)

test("draft: the starter draft's title, threat, answer and affixes stand clear of its first offer, and the wave draft after it brings its offers back up", function()
  local c, ans = draftOpen("warrior")
  local Sim2 = ans.Sim
  -- A +9 run shows the affixes' line too, the starter's tallest stack.
  local w = Sim2.newRun({ seed = seedOf(3), keystone = 9, class = "WARRIOR" })
  local p, _, threat = starterLine(c, ans, w)
  check(threat and p.affixes:GetText() ~= "", "a threat and the affixes' line")
  for _, size in ipairs({ 1000, 100 }) do
    ans.Panels.layout(size, size)
    local _, ob, _, oh = c.rect(p.offers[1])
    local bottom = c.textBottom(p.affixes)
    check(bottom >= ob + oh - E, ("window %d: the affixes' line ends at %.1f, over the first offer's top %.1f"):format(
      size, bottom, ob + oh))
  end
  ans.Panels.layout(1000, 1000)
  local _, sb, _, sh = c.rect(p.offers[1])
  -- A run's own starter, then its first wave draft.
  local c2, ans2, w2 = usesRun(0, 0, "warrior")
  local p2 = ans2.Panels.frames.draft
  check(p2.threat:IsShown(), "the run's starter names its threat")
  toWaveDraft(c2, ans2, w2)
  check(not p2.threat:IsShown(), "no threat line on a wave draft")
  eq(p2.sub.points[1].rel, p2.title, "the wave draft's second line under its title")
  local _, wb, _, wh = c2.rect(p2.offers[1])
  check(wb + wh > sb + sh + E, ("the wave draft's first offer at %.1f, above the starter's %.1f"):format(wb + wh, sb + sh))
  check(c2.textBottom(p2.sub) >= wb + wh - E, "the wave draft's second line clear of its first offer")
end)

test("draft: on the roster the starter draft's title names the run's family pair, and a run whose heavy half is the Defias, the ogres or the demons names its sappers apart", function()
  local c, ans = draftOpen("warrior")
  local L, Sim2, Content = ans.L, ans.Sim, ans.Content
  local spec = ans.Driver.getWorld().spec
  local pairN = spec.pairN
  eq(pairN, 11, "the roster's eleven pairs")
  eq(#Content.pairLines, Content.roster.rules.pairs, "the starter's words for every pair, and no more")
  eq(#PAIR_TITLES .. " " .. #ZOMBIES_LINES, pairN .. " " .. pairN, "the words pinned for every pair")
  -- Per pair and threat, the first seed 1000 + 7919 i of i 1-240 that
  -- draws them.
  local first = {}
  for p = 1, pairN do first[p] = {} end
  for i = 1, 240 do
    local p, t = Sim2.World.pairOf(spec, seedOf(i)), Sim2.World.threatOf(spec, seedOf(i))
    first[p][t] = first[p][t] or seedOf(i)
  end
  -- The Zombies threat under each pair.
  local seeds = {}
  for pair = 1, pairN do
    seeds[pair] = first[pair][3]
    check(seeds[pair], "pair " .. pair .. ": a seed of i 1-240 draws the Zombies threat")
  end
  for pair = 1, pairN do
    local w = Sim2.newRun({ seed = seeds[pair], keystone = 1, class = "WARRIOR" })
    eq(w.threat .. " " .. w.pair, "3 " .. pair, "seed " .. seeds[pair] .. "'s threat and pair")
    local p, title, threat, answer = starterLine(c, ans, w)
    eq(title, L["PAIR_" .. pair], "pair " .. pair .. "'s title key")
    eq(title, PAIR_TITLES[pair], "pair " .. pair .. "'s families")
    eq(tostring(threat) .. " | " .. answer, ZOMBIES_LINES[pair][1] .. " | " .. ZOMBIES_LINES[pair][2],
      "pair " .. pair .. ": the Zombies threat's words")
    -- The three lines inside the panel's sides at the smallest window,
    -- the title in its large font.
    eq(p.title.lineHeight, 16, "the title's font")
    local tw, pw = fitsPanel(c, ans, p, p.title, "pair " .. pair .. "'s title")
    local nw = fitsPanel(c, ans, p, p.threat, "pair " .. pair .. "'s threat")
    local aw = fitsPanel(c, ans, p, p.sub, "pair " .. pair .. "'s answer")
    print(("     pair %d at the smallest window: title %q %.1f px, threat %q %.1f px, answer %q %.1f px, panel %.1f px"):format(
      pair, title, tw, threat, nw, answer, aw, pw))
    -- A run restored from its snapshot draws its pair again from the
    -- seed and shows the same lines.
    local copy = assert(Sim2.restore(Sim2.snapshot(w), ans.Main.spec))
    eq(copy.pair, pair, "pair " .. pair .. " restored")
    local _, title2, threat2, answer2 = starterLine(c, ans, copy)
    eq(title2 .. " | " .. tostring(threat2) .. " | " .. answer2, title .. " | " .. threat .. " | " .. answer,
      "pair " .. pair .. ": the restored run's lines")
  end
  -- Every other threat keeps its shipped words in every pair.
  for pair = 1, pairN do
    for _, t in ipairs({ 1, 2, 4 }) do
      local seed = first[pair][t]
      check(seed, "pair " .. pair .. ": a seed of i 1-240 draws threat " .. t)
      local w = Sim2.newRun({ seed = seed, keystone = 1, class = "WARRIOR" })
      eq(w.pair .. " " .. w.threat, pair .. " " .. t, "seed " .. seed .. "'s pair and threat")
      local _, _, threat, answer = starterLine(c, ans, w)
      eq(tostring(threat) .. " | " .. answer, THREATS[t][1] .. " | " .. THREATS[t][2],
        "pair " .. pair .. ": threat " .. t .. "'s shipped words")
    end
  end
  -- The title fits where the plain starter title fits: no longer.
  for pair = 1, pairN do
    check(#L["PAIR_" .. pair] <= #L.DRAFT_STARTER, "PAIR_" .. pair .. " no longer than DRAFT_STARTER")
  end
  -- A one-pair copy declares no pairs: both shipped lines.
  Content.sets.TH_PAIR3_WARRIOR = T.Balance.pairContent(Content.sets.WARRIOR, 3)
  local w = Sim2.newRun({ seed = seeds[3], keystone = 1, class = "TH_PAIR3_WARRIOR" })
  local _, title, threat, answer = starterLine(c, ans, w)
  Content.sets.TH_PAIR3_WARRIOR = nil
  eq(w.pair .. " | " .. title .. " | " .. tostring(threat) .. " | " .. answer,
    "0 | " .. L.DRAFT_STARTER .. " | " .. THREATS[3][1] .. " | " .. THREATS[3][2],
    "content without pairs: the plain title and the threat's shipped words")
end)

-- The draft pause. Intent: a wave's last deaths show before the draft
-- covers the board, for 0.6 s with no text; no other draft waits.

local STEP = 0.05 -- one tick a frame

-- A Warrior run from the setup panel, its starter draft taken, played to
-- its first wave draft that passes wanted(world).
local function playToDraft(wanted)
  local c = T.client()
  local ans = c.start()
  c.slash("/kk")
  c.slash("/kk class warrior")
  c.seedRandom(1)
  c.click(ans.Panels.frames.setup.start)
  local w = ans.Driver.getWorld()
  local offers = ans.Panels.frames.draft.offers
  c.click(offers[1])
  for _ = 1, 20000 do
    c.frame(STEP)
    if w.draft.open == 1 then
      if wanted(w) then return c, ans, w end
      c.advance(2, STEP)
      c.click(offers[1])
    end
  end
  error("no such draft: the run is " .. w.status .. " at wave " .. w.wave)
end

local function cleared(w) return w.enemyCount == 0 end

-- "board", "draft" or "menu": what the window shows over the arena.
local function inView(ans)
  local overlay, menu = ans.Window.overlayFrames()
  if not overlay:IsVisible() then return "board" end
  if menu:IsVisible() then return "menu" end
  return ans.Panels.frames.draft:IsVisible() and "draft" or "another panel"
end

test("draft pause: a cleared wave's board stays in view for 0.6 s, then the draft opens", function()
  local c, ans, w = playToDraft(cleared)
  eq(w.wave, 1, "the first wave, cleared")
  eq(inView(ans), "board", "the frame the draft opens")
  c.advance(0.55, STEP)
  eq(inView(ans), "board", "0.55 s on")
  c.advance(0.1, STEP)
  eq(inView(ans), "draft", "0.65 s on")
end)

test("draft pause: a draft that opens with enemies alive, and the starter draft, do not wait", function()
  local _, ans = draftOpen("warrior")
  eq(inView(ans), "draft", "the starter draft, the frame it opens")
  local _, ans2 = playToDraft(function(w) return w.enemyCount > 0 end)
  eq(inView(ans2), "draft", "enemies alive, the frame the draft opens")
end)

test("draft pause: the pause menu shows over it, and a resume after the 0.6 s shows the draft", function()
  local c, ans = playToDraft(cleared)
  ans.Driver.pause("user")
  eq(inView(ans), "menu", "paused while the board is in view")
  c.advance(1, STEP)
  eq(inView(ans), "menu", "still paused")
  ans.Driver.unpause("user")
  eq(inView(ans), "draft", "resumed")
end)

test("draft pause: a new run's starter draft does not wait for the old run's pause", function()
  local c, ans, w = playToDraft(cleared)
  ans.Main.newRun()
  check(ans.Driver.getWorld() ~= w, "another run")
  eq(inView(ans), "draft", "the new run's starter draft")
end)

test("draft pause: a run restored with its wave draft open shows the draft on Resume", function()
  local c, ans = playToDraft(cleared)
  c.fire("PLAYER_LOGOUT")
  local c2 = T.client({ saved = c.env.KeystoneKeepDB })
  local ans2 = c2.start()
  c2.slash("/kk")
  local w = ans2.Driver.getWorld()
  eq(("%d %d %d"):format(w.wave, w.draft.open, w.enemyCount), "1 1 0", "restored in the cleared wave's draft")
  ans2.Driver.unpause("user")
  eq(inView(ans2), "draft", "the frame of the resume")
end)
