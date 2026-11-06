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
