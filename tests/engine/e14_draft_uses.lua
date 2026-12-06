-- Refresh and Banish, the draft uses the Keep gives, on fixtures of their
-- own: Content.sets.DU_CARDS, the card fixture FXCARDS with two Keep
-- nodes (one Refresh and one Banish per rank), and DU_RARE, the same over
-- FXRARE, whose first wave draft is the rare draft. Compile and the uses
-- per run; which inputs are taken and when; the order of a draft's
-- queued inputs; what a Refresh and a Banish deal; what only shrinks
-- within a draft, so that a log replays as it was played; saved state,
-- validation, restore and resume; allocation; and a pinned run.

local T = ...
local Sim, ns = T.Sim, T.ns
local D = T.D
local Draft, Snapshot = Sim.Draft, Sim.Snapshot
local test, eq, check = T.test, T.eq, T.check

-- The pinned run (GOLDEN_USES_SCRIPT on DU_CARDS): its hash is taken with
-- the header's sim and fmt fields at GOLDEN_USES_SIM and GOLDEN_USES_FMT,
-- as the golden replay's. Update them only when that run or the fields it
-- saves change.
local GOLDEN_USES = 4220622331096467
local GOLDEN_USES_SIM = 37
local GOLDEN_USES_FMT = 16
local GOLDEN_USES_TICKS = 2654
local GOLDEN_USES_STATUS = "won"

local KEEP = {
  { id = 1, ranks = 3, cost = 1, icon = 134493, refresh = 1 },
  { id = 2, ranks = 3, cost = 1, icon = 136135, banish = 1 },
}
local function withUses(c)
  c.keep = T.deepCopy(KEEP)
  return c
end
ns.Content.sets.DU_CARDS = withUses(T.deepCopy(ns.Content.sets.FXCARDS))
ns.Content.sets.DU_RARE = withUses(T.deepCopy(ns.Content.sets.FXRARE))
-- DU_BANISH: FXCARDS with a Keep of one Banish node only.
ns.Content.sets.DU_BANISH = T.deepCopy(ns.Content.sets.FXCARDS)
ns.Content.sets.DU_BANISH.keep = { T.deepCopy(KEEP[2]) }
ns.Content.sets.DU_BANISH.keep[1].id = 1

-- FXCARDS's card ids.
local LB, SURGE, SEAR, MAGMA = 408490, 77756, 3599, 8190
local SHARED_ICON = 237582

local function run(seed, keep, class)
  return Sim.newRun({ seed = seed, keystone = 1, class = class or "DU_CARDS", keep = keep or { 3, 3 } })
end

local function drain(w) Sim.drainEvents(w, function() end) end

local function step(w)
  Sim.step(w)
  drain(w)
end

-- Queues offer 1, or Skip when no card is offered.
local function pickFirst(w)
  return Sim.queueInput(w, "pick", w.draft.offerN > 0 and 1 or 0)
end

-- Steps w until a wave draft is open (true) or the run ends (false),
-- taking offer 1 in every draft on the way; a wave draft already open
-- is taken first.
local function nextWaveDraft(w)
  if w.draft.open == 1 then
    pickFirst(w)
    step(w)
  end
  while w.status == "running" and w.tick < T.RUN_LIMIT do
    local d = w.draft
    if d.open == 1 then
      if d.n > 0 then return true end
      pickFirst(w)
    end
    step(w)
  end
  return false
end

-- A world at its first wave draft.
local function atDraft(seed, keep, class)
  local w = run(seed, keep, class)
  check(nextWaveDraft(w), "a wave draft opens")
  return w
end

-- The icons the open draft shows, as a set, and its cards, as a set.
local function shown(w)
  local d, spec = w.draft, w.spec
  local icons, cards = {}, {}
  for i = 1, d.offerN do
    icons[spec.cards[d.card[i]].icon] = true
    cards[d.card[i]] = true
  end
  return icons, cards
end

-- Whether card c, or its next Rank card, can be offered now.
local function inPool(w, c)
  local r = Draft.rank(w, c)
  return Draft.valid(w, c, 0) or (r > 0 and Draft.valid(w, c, r + 1))
end

-- The distinct icons of the cards that can be offered now, those of the
-- shown offers left out: their count and their set.
local function newIcons(w)
  local spec, icons = w.spec, shown(w)
  local out, n = {}, 0
  for c = 1, spec.cardN do
    local icon = spec.cards[c].icon
    if not icons[icon] and not out[icon] and inPool(w, c) then
      out[icon] = true
      n = n + 1
    end
  end
  return n, out
end

-- Bans every card the open draft does not show, but the cards of the
-- first keepIcons new icons, in card order. Returns how many it kept.
local function thinPool(w, keepIcons)
  local spec = w.spec
  local icons, cards = shown(w)
  local kept, n = {}, 0
  for c = 1, spec.cardN do
    local icon = spec.cards[c].icon
    if spec.cards[c].hidden == 0 and not cards[c] then
      if not kept[icon] and not icons[icon] and n < keepIcons and inPool(w, c) then
        kept[icon] = true
        n = n + 1
      end
      if not kept[icon] then w.card.banned[c] = 1 end
    end
  end
  return n
end

-- Steps once and returns the events of kind, as tables.
local stepFor = T.stepFor

-- Steps w after a refresh or a banish was queued, and checks that it
-- spent a use, so that a loop spending uses always ends.
local function stepSpent(w)
  local left = w.draft.refresh + w.draft.banish
  step(w)
  check(w.draft.refresh + w.draft.banish < left, "the queued input spent a use")
end

local function offerKey(w, i)
  return w.spec.cards[w.draft.card[i]].id .. ":" .. w.draft.rank[i]
end

---------------------------------------------------------------------------
-- 1. Compile

test("draft uses: compile reads refresh and banish, and Sim.draftUses sums ranks times uses", function()
  local spec = Sim.compile(ns.Content.sets.DU_CARDS)
  eq(spec.keep[1].refresh, 1, "Refresh per rank")
  eq(spec.keep[1].banish, 0, "no Banish on the Refresh node")
  eq(spec.keep[2].banish, 1, "Banish per rank")
  eq(spec.keep[2].refresh, 0, "no Refresh on the Banish node")
  eq(spec.anyDraftUse, 1, "a node gives draft uses")
  eq(Sim.compile(ns.Content.sets.FXCARDS).anyDraftUse, 0, "no Keep")
  local plain = T.deepCopy(ns.Content.sets.FXCARDS)
  plain.keep = { { id = 1, ranks = 5, cost = 1, icon = 135987, mods = { { stat = D.M_MAX_HP, value = 400 } } } }
  eq(Sim.compile(plain).anyDraftUse, 0, "a Keep of modifiers only")
  eq(Sim.compile(ns.Content.sets.DU_BANISH).anyDraftUse, 1, "a Keep of a Banish node only")
  local real = Sim.compile(ns.Content.sets[T.LEGACY])
  eq(real.anyDraftUse, 1, "the legacy set's Keep gives draft uses")
  for _, field in ipairs({ "refresh", "banish" }) do
    for _, bad in ipairs({ -1, 11, 1.5 }) do
      local c = T.deepCopy(ns.Content.sets.DU_CARDS)
      c.keep[1][field] = bad
      local ok, err = pcall(Sim.compile, c)
      check(not ok, field .. " = " .. bad .. " is refused")
      -- A fraction is refused by the content hash, before the field check.
      if bad ~= 1.5 then eq(err, "content field " .. field .. " out of range", field .. " = " .. bad) end
    end
    local c = T.deepCopy(ns.Content.sets.DU_CARDS)
    c.keep[1][field] = 10
    check(pcall(Sim.compile, c), field .. " = 10 compiles")
  end
  local both = T.deepCopy(ns.Content.sets.DU_CARDS)
  both.keep[1].refresh, both.keep[1].banish, both.keep[2].banish = 2, 1, 3
  local bs = Sim.compile(both)
  local r, b = Sim.draftUses(bs, { keep = { 2, 1 } })
  eq(r .. " " .. b, "4 5", "2 x (2, 1) + 1 x (0, 3)")
  r, b = Sim.draftUses(spec, { keep = { 0, 0 } })
  eq(r .. " " .. b, "0 0", "no ranks")
  r, b = Sim.draftUses(real, { keep = { 5, 5, 2, 3 } })
  eq(r .. " " .. b, "2 3", "the legacy set's Keep: one use a rank")
end)

---------------------------------------------------------------------------
-- 2. A new run's uses

test("draft uses: a run starts with ranks times uses, kept until its first wave draft", function()
  local w = run(7, { 2, 1 })
  eq(w.draft.refresh .. " " .. w.draft.banish, "2 1", "ranks times one")
  local none = Sim.newRun({ seed = 7, keystone = 1, class = "FXCARDS" })
  eq(none.draft.refresh .. " " .. none.draft.banish, "0 0", "no Keep, no uses")
  local zero = run(7, { 0, 0 })
  eq(zero.draft.refresh .. " " .. zero.draft.banish, "0 0", "no ranks")
  local legacy = Sim.newRun({ seed = 7, keystone = 3, class = T.LEGACY, keep = { 0, 0, 3, 2 } })
  eq(legacy.draft.refresh .. " " .. legacy.draft.banish, "3 2", "the legacy set's Keep")
  eq(Sim.newRun({ seed = 7, keystone = 3, class = T.LEGACY }).draft.refresh, 0, "the legacy set's Keep at rank 0")
  local u = run(9)
  local steps = 0
  while not (u.draft.open == 1 and u.draft.n > 0) do
    eq(u.draft.refresh .. " " .. u.draft.banish, "3 3", "full uses at tick " .. u.tick)
    if u.draft.open == 1 then pickFirst(u) end
    step(u)
    steps = steps + 1
  end
  check(steps > 100, "the first wave ran")
  eq(u.draft.refresh .. " " .. u.draft.banish, "3 3", "full uses at the first wave draft")
end)

---------------------------------------------------------------------------
-- 3. Which inputs are taken

local function refused(w, what, kind, a, b)
  local n = w.inputLog.n
  check(not Sim.queueInput(w, kind, a, b), what .. ": refused")
  eq(w.inputLog.n, n, what .. ": nothing logged")
  eq(w.queue.n, 0, what .. ": nothing queued")
end

test("draft uses: refresh and banish are taken only in an open wave draft that allows them", function()
  local s = run(7)
  eq(s.draft.n .. " " .. s.draft.open, "0 1", "the starter draft")
  refused(s, "refresh in the starter draft", "refresh")
  refused(s, "banish in the starter draft", "banish", 1)
  check(not Draft.canRefresh(s) and not Draft.canBanish(s, 1), "neither in the starter draft")
  pickFirst(s)
  step(s)
  eq(s.draft.open, 0, "a wave runs")
  refused(s, "refresh with no draft", "refresh")
  refused(s, "banish with no draft", "banish", 1)

  local w = atDraft(7)
  eq(w.draft.offerN, 3, "a full draft")
  for _, i in ipairs({ 0, 4 }) do refused(w, "banish " .. i, "banish", i) end
  check(not Draft.canBanish(w, 1.5), "banish 1.5")
  check(not Draft.canBanish(w, nil), "banish with no index")
  refused(w, "banish with no index", "banish")
  local n = w.inputLog.n
  check(not pcall(Sim.queueInput, w, "banish", 1.5), "a fraction raises, as for every input")
  eq(w.inputLog.n, n, "banish 1.5: nothing logged")
  refused(w, "refresh with an argument", "refresh", 1)
  refused(w, "refresh with b", "refresh", nil, 1)
  refused(w, "banish with b", "banish", 1, 1)
  refused(w, "place in a draft", "place", 0, 0)

  local status = w.status
  w.status = "lost"
  refused(w, "refresh when the run is over", "refresh")
  refused(w, "banish when the run is over", "banish", 1)
  w.status = status

  local zero = atDraft(7, { 0, 0 })
  refused(zero, "refresh with no use", "refresh")
  refused(zero, "banish with no use", "banish", 1)

  -- Accepted, and logged with the world's tick.
  check(Sim.queueInput(w, "refresh"), "a refresh")
  local log = w.inputLog
  eq(log.tick[log.n] .. " " .. log.kind[log.n] .. " " .. log.mask[log.n], w.tick .. " refresh 0", "logged")
  check(Sim.queueInput(w, "banish", 3), "a banish")
  eq(log.tick[log.n] .. " " .. log.kind[log.n] .. " " .. log.mask[log.n] .. " " .. log.a[log.n],
    w.tick .. " banish 1 3", "logged")
  eq(w.queue.kind[1] .. " " .. w.queue.kind[2], "5 6", "queued with their codes")

  -- A draft of fewer than rules.offers offers takes no refresh.
  local short = atDraft(8)
  short.draft.card[3], short.draft.rank[3], short.draft.offerN = 0, 0, 2
  check(newIcons(short) >= 3, "other icons are left")
  refused(short, "refresh in a draft of two offers", "refresh")
  check(Draft.canBanish(short, 2) and not Draft.canBanish(short, 3), "banish up to the offers shown")

  -- A pool with fewer than rules.offers new icons takes no refresh; with
  -- exactly that many it does.
  local thin = atDraft(9)
  eq(thinPool(thin, 2), 2, "two new icons kept")
  eq(newIcons(thin), 2, "two new icons left")
  refused(thin, "refresh with two new icons", "refresh")
  local three = atDraft(9)
  eq(thinPool(three, 3), 3, "three new icons kept")
  check(Draft.canRefresh(three), "refresh with three new icons")
  local one = atDraft(9)
  eq(thinPool(one, 1), 1, "one new icon kept")
  check(not Draft.canRefresh(one), "refresh with one new icon")
end)

test("draft uses: a Refresh counts the Rank cards that can come among the new icons", function()
  local w = atDraft(32)
  local spec, d = w.spec, w.draft
  local icons, cards = shown(w)
  local rc
  for c = 1, spec.cardN do
    local r = Draft.rank(w, c)
    if not rc and r > 0 and spec.cards[c].hidden == 0 and not icons[spec.cards[c].icon] and Draft.valid(w, c, r + 1) then
      rc = c
    end
  end
  check(rc, "a Rank card of a new icon can come")
  -- Two new icons of cards not owned and that Rank card's are kept; the
  -- other cards not shown are banned, owned ones included.
  local kept, n = { [spec.cards[rc].icon] = true }, 0
  for c = 1, spec.cardN do
    local card = spec.cards[c]
    if card.hidden == 0 and not cards[c] and c ~= rc then
      local own = Draft.rank(w, c) > 0
      if not own and not kept[card.icon] and not icons[card.icon] and n < 2 and Draft.valid(w, c, 0) then
        kept[card.icon] = true
        n = n + 1
      end
      if own or not kept[card.icon] then w.card.banned[c] = 1 end
    end
  end
  eq(n, 2, "two new icons of cards not owned")
  eq(newIcons(w), 3, "three new icons with the Rank card's")
  check(Draft.canRefresh(w), "a refresh is taken")
  check(Sim.queueInput(w, "refresh"), "refresh")
  step(w)
  eq(d.offerN, 3, "a full draft")
  local dealt = false
  for i = 1, d.offerN do
    if d.card[i] == rc and d.rank[i] > 0 then dealt = true end
  end
  check(dealt, "the Rank card dealt")
end)

---------------------------------------------------------------------------
-- 4. Queue order

test("draft uses: a draft's queued inputs apply in order, a pick taking the redealt offer", function()
  local twin = atDraft(11)
  check(Sim.queueInput(twin, "refresh"), "refresh")
  step(twin)
  local after = offerKey(twin, 1)
  local w = atDraft(11)
  local tick = w.tick
  check(Sim.queueInput(w, "refresh"), "refresh")
  check(Sim.queueInput(w, "pick", 1), "then pick 1")
  local picks = stepFor(w, "pick")
  eq(#picks, 1, "one pick")
  eq(picks[1].a .. ":" .. picks[1].b, after, "the pick takes the redealt offer 1")
  eq(w.tick, tick + 1, "the pick plays its tick")
  eq(w.draft.refresh, 2, "one refresh spent")

  local one = atDraft(11, { 1, 0 })
  local ref = atDraft(11, { 1, 0 })
  check(Sim.queueInput(one, "refresh") and Sim.queueInput(one, "refresh"), "two refreshes queued with one use")
  check(Sim.queueInput(ref, "refresh"), "one refresh")
  local evs = stepFor(one, "refresh")
  step(ref)
  eq(#evs, 1, "one refresh applied")
  eq(one.draft.refresh, 0, "the use spent")
  eq(one.inputLog.n, ref.inputLog.n + 1, "both logged")
  eq(one.tick, ref.tick, "same tick")
  eq(T.fp(T.offers(one)), T.fp(T.offers(ref)), "the second is a no-op")

  local btwin = atDraft(12)
  check(Sim.queueInput(btwin, "banish", 2), "banish 2")
  step(btwin)
  local second = offerKey(btwin, 2)
  local b = atDraft(12)
  check(Sim.queueInput(b, "banish", 2), "banish 2")
  check(Sim.queueInput(b, "pick", 2), "then pick 2")
  local bp = stepFor(b, "pick")
  eq(bp[1].a .. ":" .. bp[1].b, second, "the pick takes offer 2 of the new draft")
  eq(b.draft.banish, 2, "one banish spent")
end)

---------------------------------------------------------------------------
-- 5. Refresh

test("draft uses: a Refresh deals a full draft of new icons, three times in one draft", function()
  local w = atDraft(13, { 3, 0 })
  local d = w.draft
  for k = 1, 3 do
    local before = shown(w)
    local n = d.offerN
    eq(n, 3, "a full draft before refresh " .. k)
    check(Sim.queueInput(w, "refresh"), "refresh " .. k)
    local evs = stepFor(w, "refresh")
    eq(#evs, 1, "one refresh event")
    eq(d.offerN, 3, "a full draft after refresh " .. k)
    for i = 1, d.offerN do
      check(not before[w.spec.cards[d.card[i]].icon], "refresh " .. k .. ": offer " .. i .. " is a new icon")
    end
    eq(d.refresh, 3 - k, "uses go down")
    local e = evs[1]
    eq(e.a .. " " .. e.b .. " " .. e.x .. " " .. e.y .. " " .. e.v, d.n .. " 3 0 0 " .. (3 - k), "event fields")
    eq(d.open, 1, "the draft stays open")
  end
  refused(w, "refresh with none left", "refresh")
  check(Sim.queueInput(w, "pick", 1), "a pick still")

  -- The event's v counts the Refreshes left, whatever the Banishes.
  local both = atDraft(14, { 2, 3 })
  check(Sim.queueInput(both, "refresh"), "a refresh with Banishes left")
  local be = stepFor(both, "refresh")
  eq(#be .. " " .. be[1].v, "1 1", "one Refresh left")

  -- Over whole runs, every refresh shows only icons the draft did not.
  local refreshes = 0
  for seed = 1, 12 do
    local r = run(100 + seed, { 3, 0 })
    while nextWaveDraft(r) do
      while Draft.canRefresh(r) do
        local before = shown(r)
        check(Sim.queueInput(r, "refresh"), "refresh taken")
        stepSpent(r)
        refreshes = refreshes + 1
        eq(r.draft.offerN, r.spec.offers, "full")
        for i = 1, r.draft.offerN do
          check(not before[r.spec.cards[r.draft.card[i]].icon], "seed " .. seed .. ": a shown icon dealt again")
        end
      end
    end
  end
  eq(refreshes, 36, "three refreshes in each of twelve runs")
end)

test("draft uses: a Refresh in the rare draft deals a Rare first while Rare weight is left", function()
  local rares, without = 0, 0
  for seed = 1, 40 do
    local w = atDraft(seed, { 3, 0 }, "DU_RARE")
    eq(w.draft.n, 1, "the first wave draft is the rare one")
    local spec = w.spec
    local icons = shown(w)
    local rareLeft = false
    for c = 1, spec.cardN do
      if not icons[spec.cards[c].icon] and spec.cards[c].rarity >= D.RARE and Draft.valid(w, c, 0) then rareLeft = true end
    end
    if Draft.canRefresh(w) then
      check(Sim.queueInput(w, "refresh"), "refresh")
      step(w)
      local first = spec.cards[w.draft.card[1]]
      if rareLeft then
        rares = rares + 1
        check(w.draft.rank[1] == 0 and first.rarity >= D.RARE, "seed " .. seed .. ": a Rare first")
      else
        without = without + 1
      end
    end
  end
  check(rares >= 10, "drafts with Rare weight left: " .. rares)
  io.write(("     rare first after a refresh: %d drafts, %d with no Rare left\n"):format(rares, without))
end)

---------------------------------------------------------------------------
-- 6. Banish

-- Plays seed with policy(w) choosing, in each wave draft, the offer to
-- banish (nil: none) while uses are left; calls seen(w) after every step.
local function banishRun(seed, policy, seen)
  local w = run(seed, { 0, 3 })
  while nextWaveDraft(w) do
    local i = w.draft.banish > 0 and policy(w)
    while i do
      check(Sim.queueInput(w, "banish", i), "banish taken")
      stepSpent(w)
      seen(w)
      i = w.draft.banish > 0 and policy(w)
    end
    seen(w)
  end
  return w
end

test("draft uses: a banished card is never offered again, nor its later Rank cards", function()
  local bans, rankBans = 0, 0
  for seed = 1, 16 do
    local banned = {}
    banishRun(200 + seed, function(w)
      local d = w.draft
      if d.offerN == 0 then return nil end
      local i = 1 + seed % d.offerN
      banned[#banned + 1] = d.card[i]
      bans = bans + 1
      return i
    end, function(w)
      local d = w.draft
      if d.open == 1 then
        for i = 1, d.offerN do
          for _, c in ipairs(banned) do check(d.card[i] ~= c, "seed " .. seed .. ": a banned card offered") end
        end
      end
    end)
  end
  check(bans >= 40, "banishes: " .. bans)

  -- A Rank card: the spell keeps its rank and no later Rank card comes.
  for seed = 1, 30 do
    local held = {}
    banishRun(300 + seed, function(w)
      local d, spec = w.draft, w.spec
      for i = 1, d.offerN do
        local c = d.card[i]
        if d.rank[i] > 0 and spec.cards[c].ward == 0 then
          held[c] = Draft.rank(w, c)
          rankBans = rankBans + 1
          return i
        end
      end
      return nil
    end, function(w)
      local d = w.draft
      for c, rank in pairs(held) do
        eq(Draft.rank(w, c), rank, "seed " .. seed .. ": the spell keeps its rank")
        for i = 1, d.offerN do check(d.card[i] ~= c, "seed " .. seed .. ": a later Rank card offered") end
      end
    end)
  end
  check(rankBans >= 5, "Rank cards banished: " .. rankBans)
  io.write(("     %d banishes of any offer, %d of Rank cards\n"):format(bans, rankBans))
end)

test("draft uses: a banished slot card never comes back once another card takes its slot", function()
  -- Searing Totem (a starter) holds the Fire slot; its Rank card is
  -- banished; Magma Totem then takes the slot.
  local function setUp(banish)
    local w = run(21)
    local spec = w.spec
    local sear, magma = spec.cardIndex[SEAR], spec.cardIndex[MAGMA]
    eq(spec.cards[w.draft.card[3]].id, SEAR, "the totem starter")
    check(Sim.queueInput(w, "pick", 3), "Searing Totem")
    step(w)
    check(nextWaveDraft(w), "a wave draft")
    local d = w.draft
    d.card[1], d.rank[1] = sear, 2
    check(Draft.valid(w, sear, 2), "Searing Totem's Rank card can be offered")
    if banish then
      check(Sim.queueInput(w, "banish", 1), "banish Searing Totem's Rank card")
      step(w)
      eq(w.card.banned[sear], 1, "banned")
    end
    T.own(w, MAGMA)
    eq(w.card.picks[sear], 0, "Magma Totem took the slot")
    eq(w.elem.spec[spec.cards[magma].elem], spec.cards[magma].ward, "Magma's ward holds it")
    return w, sear
  end
  local control, cs = setUp(false)
  check(Draft.valid(control, cs, 0), "without a banish, Searing Totem can be drafted back")
  local w, sear = setUp(true)
  check(not Draft.valid(w, sear, 0), "banished, it cannot")
  local drafts = 0
  while nextWaveDraft(w) do
    drafts = drafts + 1
    for i = 1, w.draft.offerN do check(w.draft.card[i] ~= sear, "Searing Totem offered back") end
  end
  check(drafts >= 4, "later drafts: " .. drafts)
end)

test("draft uses: a Banish deals a whole new draft of new icons, never the banished icon", function()
  -- Lava Burst and Lava Surge share an icon: banishing Lava Burst never
  -- deals Lava Surge in that draft, though Surge can still be drafted.
  local w = atDraft(31)
  local spec, d = w.spec, w.draft
  T.own(w, 8050)
  Draft.open(w, 1)
  local lb, surge = spec.cardIndex[LB], spec.cardIndex[SURGE]
  local place = 1
  for i = 1, d.offerN do
    if spec.cards[d.card[i]].icon == SHARED_ICON then place = i end
  end
  d.card[place], d.rank[place] = lb, 0
  check(Draft.valid(w, lb, 0) and Draft.valid(w, surge, 0), "both Lava cards can be offered")
  local before = shown(w)
  local refresh = d.refresh
  check(Sim.queueInput(w, "banish", place), "banish Lava Burst")
  local evs = stepFor(w, "banish")
  eq(#evs, 1, "one banish event")
  local e = evs[1]
  eq(e.a .. " " .. e.b .. " " .. e.x .. " " .. e.y .. " " .. e.v, LB .. " 0 0 0 2", "event fields")
  eq(d.offerN, 3, "a full draft")
  eq(d.open, 1, "the draft stays open")
  eq(d.refresh, refresh, "no Refresh spent")
  for i = 1, d.offerN do
    local icon = spec.cards[d.card[i]].icon
    check(icon ~= SHARED_ICON, "the banished icon is not dealt")
    check(not before[icon], "offer " .. i .. " is a new icon")
  end
  check(Draft.valid(w, surge, 0), "Lava Surge can still come in a later draft")

  -- A Rank card's banish names the card and the rank it would have given.
  local rk = atDraft(32)
  local cl = rk.spec.cardIndex[421]
  eq(Draft.rank(rk, cl), 1, "Chain Lightning at rank 1")
  rk.draft.card[1], rk.draft.rank[1] = cl, 2
  check(Sim.queueInput(rk, "banish", 1), "banish its Rank card")
  local re = stepFor(rk, "banish")
  eq(re[1].a .. " " .. re[1].b .. " " .. re[1].v, "421 2 2", "the event names the card and rank 2")
  eq(Draft.rank(rk, cl), 1, "the spell keeps its rank")

  -- Over whole runs: each banish's draft is new icons while enough are left.
  local full, shortN = 0, 0
  for seed = 1, 12 do
    local r = run(400 + seed, { 0, 3 })
    while nextWaveDraft(r) do
      while r.draft.banish > 0 and r.draft.offerN > 0 do
        local icons = shown(r)
        local i = 1 + (seed + r.draft.banish) % r.draft.offerN
        local gone = r.spec.cards[r.draft.card[i]].icon
        local enough = newIcons(r)
        check(Sim.queueInput(r, "banish", i), "banish")
        stepSpent(r)
        for k = 1, r.draft.offerN do
          local icon = r.spec.cards[r.draft.card[k]].icon
          check(icon ~= gone, "seed " .. seed .. ": the banished icon dealt")
        end
        if r.draft.offerN == r.spec.offers then
          full = full + 1
          local again = false
          for k = 1, r.draft.offerN do
            if icons[r.spec.cards[r.draft.card[k]].icon] then again = true end
          end
          check(not again or enough < 3, "seed " .. seed .. ": a shown icon dealt again with enough left")
        else
          shortN = shortN + 1
        end
      end
    end
  end
  check(full >= 30, "full redeals: " .. full)
  io.write(("     banish redeals: %d full, %d short\n"):format(full, shortN))
end)

test("draft uses: a Banish in the rare draft deals a Rare first while Rare weight is left", function()
  local rares = 0
  for seed = 1, 40 do
    local w = atDraft(seed, { 0, 3 }, "DU_RARE")
    local spec, d = w.spec, w.draft
    local gone = spec.cards[d.card[1]].icon
    local icons = shown(w)
    -- With rules.offers new icons left, the shown icons are left out too.
    local leaveShown = newIcons(w) >= spec.offers
    local rareLeft = false
    for c = 1, spec.cardN do
      local icon = spec.cards[c].icon
      if icon ~= gone and not (leaveShown and icons[icon]) and spec.cards[c].rarity >= D.RARE
        and Draft.valid(w, c, 0) then
        rareLeft = true
      end
    end
    check(Sim.queueInput(w, "banish", 1), "banish offer 1")
    step(w)
    if rareLeft then
      rares = rares + 1
      local first = spec.cards[d.card[1]]
      check(d.rank[1] == 0 and first.rarity >= D.RARE, "seed " .. seed .. ": a Rare first")
    end
  end
  check(rares >= 10, "drafts with Rare weight left: " .. rares)
end)

test("draft uses: a Banish in a thin pool deals no Rank card of the banished icon", function()
  -- Lava Burst owned: its Rank card shares Lava Surge's icon. Lava Surge
  -- banished with no new icon left: the other shown cards come back, and
  -- not Lava Burst's Rank card.
  local w = atDraft(33)
  local spec, d = w.spec, w.draft
  local lb, surge = spec.cardIndex[LB], spec.cardIndex[SURGE]
  T.own(w, 8050)
  T.own(w, LB)
  Draft.open(w, 1)
  check(Draft.valid(w, lb, Draft.rank(w, lb) + 1), "Lava Burst's Rank card can come")
  check(Draft.valid(w, surge, 0), "Lava Surge can be offered")
  local place = 1
  for i = 1, d.offerN do
    if spec.cards[d.card[i]].icon == SHARED_ICON then place = i end
  end
  d.card[place], d.rank[place] = surge, 0
  thinPool(w, 0)
  w.card.banned[lb] = 0
  local others = {}
  for i = 1, d.offerN do
    check(Draft.valid(w, d.card[i], d.rank[i]), "offer " .. i .. " is valid")
    if i ~= place then others[d.card[i]] = true end
  end
  check(Sim.queueInput(w, "banish", place), "banish Lava Surge")
  step(w)
  eq(d.offerN, 2, "the other two shown cards only")
  for i = 1, d.offerN do
    check(spec.cards[d.card[i]].icon ~= SHARED_ICON, "no card of the banished icon")
    check(others[d.card[i]], "a shown card dealt again")
  end
  check(Draft.valid(w, lb, Draft.rank(w, lb) + 1), "Lava Burst's Rank card can come in a later draft")
end)

test("draft uses: a Banish in a thin pool deals what is left, and Skip stays", function()
  local w = atDraft(41)
  local spec, d = w.spec, w.draft
  eq(thinPool(w, 0), 0, "no new icon left")
  local icons = {}
  for i = 2, 3 do icons[spec.cards[d.card[i]].icon] = true end
  local gone = spec.cards[d.card[1]].icon
  check(Sim.queueInput(w, "banish", 1), "banish offer 1")
  step(w)
  eq(d.offerN, 2, "a shorter draft")
  for i = 1, d.offerN do
    local icon = spec.cards[d.card[i]].icon
    check(icon ~= gone, "never the banished icon")
    check(icons[icon], "the other shown offers dealt again")
  end
  eq(d.open, 1, "open")
  refused(w, "refresh in a draft of two", "refresh")

  -- One or two new icons left: the other shown cards are dealt with them
  -- (one new icon and both of them; three of the four icons). Three new
  -- icons left: a draft of those three only.
  for keep = 1, 3 do
    for seed = 41, 48 do
      local v = atDraft(seed)
      local vd = v.draft
      eq(thinPool(v, keep), keep, keep .. " new icons kept")
      local _, fresh = newIcons(v)
      local before = shown(v)
      local banished = spec.cards[vd.card[1]].icon
      check(Sim.queueInput(v, "banish", 1), "banish offer 1")
      step(v)
      eq(vd.offerN, 3, ("%d new icons, seed %d: a full draft"):format(keep, seed))
      local newN = 0
      for i = 1, vd.offerN do
        local icon = v.spec.cards[vd.card[i]].icon
        check(icon ~= banished, "never the banished icon")
        if fresh[icon] then newN = newN + 1 else check(before[icon], "a shown card dealt again") end
      end
      if keep == 2 then
        check(newN >= 1, ("2 new icons, seed %d: a new icon dealt"):format(seed))
      else
        eq(newN, keep, ("%d new icons, seed %d: every new icon dealt"):format(keep, seed))
      end
    end
  end

  -- The only card left banished: Skip alone, the draft open.
  local one = atDraft(42)
  local od = one.draft
  thinPool(one, 0)
  for i = 2, 3 do one.card.banned[od.card[i]] = 1 end
  od.card[2], od.rank[2], od.card[3], od.rank[3], od.offerN = 0, 0, 0, 0, 1
  check(Sim.queueInput(one, "banish", 1), "banish the only offer")
  step(one)
  eq(od.offerN, 0, "no offer")
  eq(od.open, 1, "the draft stays open")
  refused(one, "banish with no offer", "banish", 1)
  refused(one, "refresh with no offer", "refresh")
  check(Sim.queueInput(one, "pick", 0), "Skip")
  step(one)
  eq(od.open, 0, "Skip closes it")
end)

---------------------------------------------------------------------------
-- What only shrinks within a draft (the replay argument)

-- Plays seed with draft inputs drawn by an LCG: up to perStep of them
-- queued before each step of a wave draft, each a refresh, a banish of
-- any index 0 .. offerN + 1 or a pick (refused ones are not logged).
local function chaos(seed, keep, perStep)
  local w = run(seed, keep)
  local r = seed
  local function rand(n)
    r = (r * 16807) % 2147483647
    return r % n
  end
  while w.status == "running" and w.tick < T.RUN_LIMIT do
    local d = w.draft
    if d.open == 1 and d.n > 0 then
      local queued = 0
      for _ = 1, perStep do
        local k = rand(5)
        if k == 0 then
          if Sim.queueInput(w, "refresh") then queued = queued + 1 end
        elseif k <= 2 then
          if Sim.queueInput(w, "banish", rand(d.offerN + 2)) then queued = queued + 1 end
        elseif k == 3 or queued == 0 then
          local n = d.offerN
          if Sim.queueInput(w, "pick", n > 0 and 1 + rand(n) or 0) then break end
        end
      end
    elseif d.open == 1 then
      pickFirst(w)
    end
    step(w)
  end
  return w
end

local function counts(w)
  local n = newIcons(w)
  return { offerN = w.draft.offerN, refresh = w.draft.refresh, banish = w.draft.banish, icons = n,
    canRefresh = Draft.canRefresh(w) }
end

test("draft uses: within a draft the offers, the uses and the new icons never grow", function()
  local grew, applied = 0, 0
  for seed = 1, 24 do
    local w = run(500 + seed)
    local r = seed
    local function rand(n)
      r = (r * 16807) % 2147483647
      return r % n
    end
    while w.status == "running" and w.tick < T.RUN_LIMIT do
      local d = w.draft
      if d.open == 1 and d.n > 0 then
        local before = counts(w)
        local k = rand(4)
        local ok
        if k == 0 then
          ok = Sim.queueInput(w, "refresh")
        elseif k == 1 then
          ok = Sim.queueInput(w, "banish", 1 + rand(math.max(d.offerN, 1)))
        end
        if ok then
          step(w)
          applied = applied + 1
          local after = counts(w)
          local what = ("seed %d, draft %d"):format(seed, d.n)
          check(after.offerN <= before.offerN, what .. ": the offers grew")
          check(after.refresh <= before.refresh and after.banish <= before.banish, what .. ": the uses grew")
          check(not after.canRefresh or before.canRefresh, what .. ": a refresh became possible")
          if after.offerN == w.spec.offers then
            check(after.icons <= before.icons, what .. ": the new icons grew in a full draft")
          elseif after.icons > before.icons then
            grew = grew + 1
          end
        else
          pickFirst(w)
          step(w)
        end
      else
        if d.open == 1 then pickFirst(w) end
        step(w)
      end
    end
  end
  check(applied >= 100, "draft inputs applied: " .. applied)
  io.write(("     %d draft inputs applied; new icons grew in %d short drafts\n"):format(applied, grew))

  -- A Banish that leaves a short draft can raise the count of new icons
  -- while the draft stays short, so a refresh stays refused: the shown
  -- offers' icon shared by a card left in the pool comes back as new.
  local w = atDraft(43)
  local spec, d = w.spec, w.draft
  local lb, surge = spec.cardIndex[LB], spec.cardIndex[SURGE]
  T.own(w, 8050)
  Draft.open(w, 1)
  local place = 1
  for i = 1, d.offerN do
    if spec.cards[d.card[i]].icon == SHARED_ICON then place = i end
  end
  d.card[place], d.rank[place] = lb, 0
  thinPool(w, 0)
  w.card.banned[surge] = 0
  check(Draft.valid(w, lb, 0) and Draft.valid(w, surge, 0), "both Lava cards in the pool")
  for i = 1, 3 do check(Draft.valid(w, d.card[i], d.rank[i]), "offer " .. i .. " is valid") end
  local before = counts(w)
  eq(before.icons, 0, "no new icon before")
  check(Sim.queueInput(w, "banish", place), "banish Lava Burst")
  step(w)
  local after = counts(w)
  eq(after.offerN, 2, "a short draft without the shared icon")
  for i = 1, d.offerN do check(spec.cards[d.card[i]].icon ~= SHARED_ICON, "Lava Surge is not dealt") end
  eq(after.icons, 1, "the shared icon counts as new again")
  check(not after.canRefresh and not before.canRefresh, "no refresh either side")
end)

test("draft uses: a log of several draft inputs a step replays from its header, every entry taken", function()
  -- Each input of a draft is checked again against the draft as it
  -- stood before any of them applied: the replay queues them all there.
  local entries = 0
  for _, perStep in ipairs({ 1, 3 }) do
    for seed = 1, 12 do
      local w = chaos(700 + 20 * perStep + seed, { 3, 3 }, perStep)
      local log = T.logInputs(w)
      local r = run(700 + 20 * perStep + seed)
      local cursor = 1
      while r.status == "running" and r.tick < T.RUN_LIMIT do
        while cursor <= #log and log[cursor][1] <= r.tick do
          local e = log[cursor]
          eq(e[1], r.tick, "no entry left behind")
          check(Sim.queueInput(r, e[2], e[3], e[4]), ("seed %d: %s at tick %d taken again"):format(seed, e[2], e[1]))
          if e[2] ~= "pick" then entries = entries + 1 end
          cursor = cursor + 1
        end
        if r.draft.open == 1 and r.queue.n == 0 then break end
        Sim.step(r)
      end
      eq(cursor, #log + 1, "every entry replayed")
      eq(Sim.hash(r), Sim.hash(w), "seed " .. seed .. ": the replay reaches the run's hash")
    end
  end
  check(entries >= 100, "refreshes and banishes replayed: " .. entries)
  io.write(("     %d refreshes and banishes replayed\n"):format(entries))
end)

local QUEUE_MAX = Sim.World.QUEUE_MAX

-- The entries of w's log at tick, and the most at any one tick.
local function loggedAt(w, tick)
  local log, n, most, run, last = w.inputLog, 0, 0, 0, nil
  for m = 1, log.n do
    if log.tick[m] == tick then n = n + 1 end
    if log.tick[m] == last then run = run + 1 else run, last = 1, log.tick[m] end
    if run > most then most = run end
  end
  return n, most
end

-- Replays log from seed's header by the replay rule: before each step,
-- every entry of the world's tick. Returns the world and how many entries
-- were refused.
local function replayed(seed, keep, log)
  local r = run(seed, keep)
  local cursor, refusedN = 1, 0
  while r.status == "running" and r.tick < T.RUN_LIMIT do
    local n = r.inputLog.n
    local c = T.feed(r, log, cursor)
    refusedN = refusedN + (c - cursor) - (r.inputLog.n - n)
    cursor = c
    if r.draft.open == 1 and r.queue.n == 0 then break end
    Sim.step(r)
  end
  return r, refusedN
end

test("draft uses: one draft logs at most QUEUE_MAX inputs, the last a Skip, and its log replays", function()
  -- Refreshes queued on one use: all are taken while places are left,
  -- and all but the first apply as no-ops.
  local w = atDraft(81, { 1, 3 })
  local tick = w.tick
  local taken = 0
  for _ = 1, QUEUE_MAX + 8 do
    if Sim.queueInput(w, "refresh") then taken = taken + 1 end
  end
  eq(taken, QUEUE_MAX - 1, "refreshes taken up to the last place")
  step(w)
  eq(w.draft.refresh .. " " .. w.draft.open .. " " .. w.tick, "0 1 " .. tick, "one applied, the draft open")
  refused(w, "a banish in the last place", "banish", 1)
  refused(w, "a pick of an offer in the last place", "pick", 1)
  check(Sim.queueInput(w, "pick", 0), "Skip in the last place")
  eq(loggedAt(w, tick), QUEUE_MAX, "QUEUE_MAX entries at the draft's tick")
  check(not Sim.queueInput(w, "pick", 0), "a second Skip is refused")
  eq(w.inputLog.n .. " " .. w.queue.n, (w.inputLog.n) .. " 1", "nothing more logged or queued")
  step(w)
  eq(w.draft.open .. " " .. w.tick, "0 " .. (tick + 1), "Skip closed the draft and played its tick")
  while nextWaveDraft(w) do end
  check(w.status ~= "running", "the run ends")
  local r, refusedN = replayed(81, { 1, 3 }, T.logInputs(w))
  eq(refusedN, 0, "every entry taken again")
  eq(Sim.hash(r), Sim.hash(w), "the replay reaches the run's hash")

  -- Over whole runs, floods of draft inputs across several steps of one
  -- draft, picks among them (some after a banish that shortened the
  -- draft, doing nothing): no draft is stranded, no tick logs more than
  -- QUEUE_MAX entries, and every log replays.
  local full = 0
  for seed = 1, 10 do
    local f = run(820 + seed, { 3, 3 })
    local s = seed
    local function rand(n)
      s = (s * 16807) % 2147483647
      return s % n
    end
    while f.status == "running" and f.tick < T.RUN_LIMIT do
      local d = f.draft
      if d.open == 1 and d.n > 0 then
        local any = false
        for _ = 1, 16 + rand(40) do
          local k = rand(16)
          local ok
          if k <= 11 then
            ok = Sim.queueInput(f, "refresh")
          elseif k <= 14 then
            ok = Sim.queueInput(f, "banish", 1 + rand(math.max(d.offerN, 1)))
          elseif d.refresh + d.banish == 0 or rand(3) == 0 then
            ok = Sim.queueInput(f, "pick", d.offerN > 0 and 1 + rand(d.offerN) or 0)
          end
          any = any or ok
        end
        if not any and not pickFirst(f) then check(Sim.queueInput(f, "pick", 0), "Skip is always taken") end
      elseif d.open == 1 then
        pickFirst(f)
      end
      step(f)
    end
    check(f.status ~= "running", "seed " .. seed .. ": the run ends")
    local _, most = loggedAt(f, -1)
    check(most <= QUEUE_MAX, "seed " .. seed .. ": " .. most .. " entries at one tick")
    if most == QUEUE_MAX then full = full + 1 end
    local r2, refused2 = replayed(820 + seed, { 3, 3 }, T.logInputs(f))
    eq(refused2, 0, "seed " .. seed .. ": every entry taken again")
    eq(Sim.hash(r2), Sim.hash(f), "seed " .. seed .. ": the replay reaches the run's hash")
  end
  check(full >= 3, "runs that filled a tick's places: " .. full)
  io.write(("     %d of 10 flooded runs filled a draft's %d places\n"):format(full, QUEUE_MAX))
end)

---------------------------------------------------------------------------
-- 7. Saved state, validation, restore and resume

-- Plays seed spending every use, one draft input a step: a refresh while
-- it can, else a banish of offer 1. Returns the world and, after each
-- step that applied one, its snapshot and log length.
local function spendRun(seed)
  local w = run(seed)
  local saves = {}
  while nextWaveDraft(w) do
    while true do
      local ok = (Draft.canRefresh(w) and Sim.queueInput(w, "refresh"))
        or (w.draft.offerN > 0 and Sim.queueInput(w, "banish", 1))
      if not ok then break end
      stepSpent(w)
      saves[#saves + 1] = { s = Sim.snapshot(w), n = w.inputLog.n, hash = Sim.hash(w) }
    end
  end
  return w, saves
end

test("draft uses: a snapshot after each refresh and banish restores exactly and resumes by log index", function()
  local byTick, restores = 0, 0
  for _, seed in ipairs({ 51, 52, 53 }) do
    local w, saves = spendRun(seed)
    eq(w.draft.refresh .. " " .. w.draft.banish, "0 0", "every use spent")
    local final = Sim.hash(w)
    local log = T.logInputs(w)
    for _, sv in ipairs(saves) do
      local back = assert(Sim.restore(sv.s))
      eq(Sim.hash(back), sv.hash, "the same hash")
      eq(Sim.snapshot(back), sv.s, "the same snapshot")
      eq(Sim.hash(T.runToEnd(back, log, nil, sv.n + 1)), final, "resumed at entry n + 1")
      restores = restores + 1
      local tick = assert(Sim.restore(sv.s))
      if Sim.hash(T.runToEnd(tick, log)) == final then byTick = byTick + 1 end
    end
  end
  check(restores >= 18, "restores: " .. restores)
  check(byTick < restores, "resuming by tick queues an applied input again")
  io.write(("     %d restores; resumed by tick, %d reach the same end\n"):format(restores, byTick))
end)

test("draft uses: validate refuses uses, banned cards and queued inputs out of range", function()
  local w = atDraft(61)
  check(Sim.queueInput(w, "refresh"), "refresh")
  step(w)
  check(Sim.queueInput(w, "banish", 2), "banish")
  step(w)
  local s = Sim.snapshot(w)
  local function fresh() return assert(Sim.restore(s)) end
  eq(Snapshot.validate(fresh()), nil, "the save is sound")
  local function bad(what, msg, edit)
    local v = fresh()
    edit(v, v.draft, v.spec)
    eq(Snapshot.validate(v), msg, what)
  end
  local USES, BANNED, INPUT = "snapshot draft uses out of range", "snapshot banned out of range", "snapshot input out of range"
  bad("Refresh above the maximum", USES, function(v, d) d.refresh = 4 end)
  bad("Refresh below 0", USES, function(v, d) d.refresh = -1 end)
  bad("Banish above the maximum", USES, function(v, d) d.banish = 4 end)
  bad("Banish below 0", USES, function(v, d) d.banish = -1 end)
  local hidden = 0
  for c = 1, w.spec.cardN do
    if w.spec.cards[c].hidden == 1 then hidden = c end
  end
  check(hidden > 0, "a hidden Keep card")
  bad("a banned hidden card", BANNED, function(v, d) v.card.banned[hidden] = 1 d.banish = d.banish - 1 end)
  local banned
  for c = 1, w.spec.cardN do
    if w.card.banned[c] == 1 then banned = c end
  end
  bad("a banned value of 2", BANNED, function(v) v.card.banned[banned] = 2 end)
  bad("a banned card unbanned", BANNED, function(v) v.card.banned[banned] = 0 end)
  local free
  local _, cards = shown(w)
  for c = 1, w.spec.cardN do
    if w.spec.cards[c].hidden == 0 and w.card.banned[c] == 0 and not cards[c] then free = c end
  end
  bad("one more banned card than banishes spent", BANNED, function(v) v.card.banned[free] = 1 end)
  bad("a banned card among the offers", "snapshot offer out of range", function(v, d)
    v.card.banned[d.card[1]] = 1
    d.banish = d.banish - 1
  end)
  local function queue(v, kind, mask, a)
    local q = v.queue
    q.n = q.n + 1
    q.kind[q.n], q.mask[q.n], q.a[q.n], q.b[q.n] = kind, mask, a or 0, 0
  end
  bad("a queued banish at offerN + 1", INPUT, function(v, d) queue(v, 6, 1, d.offerN + 1) end)
  bad("a queued banish at 0", INPUT, function(v) queue(v, 6, 1, 0) end)
  bad("a queued refresh with mask 1", INPUT, function(v) queue(v, 5, 1, 1) end)
  bad("a queued banish with mask 0", INPUT, function(v) queue(v, 6, 0, 1) end)
  bad("a queued refresh with none left", INPUT, function(v, d) d.refresh = 0 queue(v, 5, 0) end)

  -- Uses spent with d.n == 0.
  local start = run(61)
  eq(Snapshot.validate(start), nil, "a starter draft is sound")
  start.draft.refresh = 2
  eq(Snapshot.validate(start), USES, "a Refresh spent before the first wave draft")
  local start2 = run(61)
  start2.draft.banish = 2
  eq(Snapshot.validate(start2), USES, "a Banish spent before the first wave draft")

  -- No draft open: neither waits in the queue.
  local wave = run(61)
  pickFirst(wave)
  step(wave)
  eq(wave.draft.open, 0, "a wave runs")
  for _, k in ipairs({ 5, 6 }) do
    local v = assert(Sim.restore(Sim.snapshot(wave)))
    queue(v, k, k == 5 and 0 or 1, 1)
    eq(Snapshot.validate(v), INPUT, "code " .. k .. " queued with no draft open")
  end

  -- A queued refresh then pick 1 is a sound save.
  local ok = atDraft(62)
  check(Sim.queueInput(ok, "refresh") and Sim.queueInput(ok, "pick", 1), "refresh, pick 1")
  local back, err = Sim.restore(Sim.snapshot(ok))
  check(back, "restored: " .. tostring(err))
  eq(back.queue.n, 2, "both wait")
  step(back)
  step(ok)
  eq(Sim.hash(back), Sim.hash(ok), "and apply as before")

  -- So is a queued banish, alone or between a pick and a refresh.
  for _, inputs in ipairs({ { { "banish", 2 } }, { { "pick", 1 }, { "banish", 2 }, { "refresh" } } }) do
    local qb = atDraft(63)
    for _, inp in ipairs(inputs) do check(Sim.queueInput(qb, inp[1], inp[2]), inp[1] .. " queued") end
    local bb, berr = Sim.restore(Sim.snapshot(qb))
    check(bb, #inputs .. " queued with a banish restored: " .. tostring(berr))
    eq(bb.queue.n, #inputs, "all wait")
    step(bb)
    step(qb)
    eq(Sim.hash(bb), Sim.hash(qb), "and apply as before")
  end

  -- A Keep of Banish nodes only saves the Banishes left and the banned cards.
  local only = atDraft(64, { 3 }, "DU_BANISH")
  eq(only.draft.refresh .. " " .. only.draft.banish, "0 3", "Banish uses only")
  local gone = only.draft.card[1]
  check(Sim.queueInput(only, "banish", 1), "banish offer 1")
  step(only)
  local ob, oerr = Sim.restore(Sim.snapshot(only))
  check(ob, "restored: " .. tostring(oerr))
  eq(ob.draft.banish .. " " .. ob.card.banned[gone], "2 1", "the Banishes left and the banned card")
  eq(Sim.hash(ob), Sim.hash(only), "the same hash")
end)

---------------------------------------------------------------------------
-- 8. Allocation

test("draft uses: a step that applies a refresh or a banish allocates nothing", function()
  local w = atDraft(71)
  -- Warm the step once: a refresh and a banish applied before measuring.
  check(Sim.queueInput(w, "refresh"), "refresh")
  step(w)
  check(Sim.queueInput(w, "banish", 1), "banish")
  step(w)
  check(Sim.queueInput(w, "refresh"), "refresh")
  local kb = T.allocatedKB(function() Sim.step(w) end)
  eq(kb, 0, "a refresh step allocated " .. kb .. " KB")
  drain(w)
  check(Sim.queueInput(w, "banish", 2), "banish")
  kb = T.allocatedKB(function() Sim.step(w) end)
  eq(kb, 0, "a banish step allocated " .. kb .. " KB")
  eq(w.draft.refresh .. " " .. w.draft.banish, "1 1", "both applied")
end)

---------------------------------------------------------------------------
-- 9. The pinned run

-- The scripted draft inputs: { draft number, kind, a } in order; every
-- other draft picks 1, or Skip when no card shows.
local GOLDEN_USES_SCRIPT = {
  { 0, "pick", 1 },
  { 1, "refresh" }, { 1, "pick", 1 },
  { 2, "banish", 1 }, { 2, "banish", 2 }, { 2, "pick", 1 },
  { 3, "refresh" }, { 3, "banish", 1 }, { 3, "pick", 0 },
}

local function goldenUses()
  local w = Sim.newRun({ seed = 20261113, keystone = 1, class = "DU_CARDS", keep = { 3, 3 } })
  local k, accepted = 1, 0
  local saves = {}
  while w.status == "running" and w.tick < T.RUN_LIMIT do
    local d = w.draft
    if d.open == 1 then
      local e = GOLDEN_USES_SCRIPT[k]
      if e and e[1] == d.n then
        check(Sim.queueInput(w, e[2], e[3]), ("draft %d: %s taken"):format(d.n, e[2]))
        accepted = accepted + 1
        k = k + 1
        step(w)
        if e[2] ~= "pick" then saves[#saves + 1] = { s = Sim.snapshot(w), n = w.inputLog.n } end
      else
        check(not e or e[1] > d.n, "the script's draft " .. tostring(e and e[1]) .. " came")
        pickFirst(w)
        step(w)
      end
    else
      step(w)
    end
  end
  eq(accepted, #GOLDEN_USES_SCRIPT, "every scripted input taken")
  return w, saves
end

local function pinned(w)
  local sim, fmt = w.header.sim, w.header.fmt
  w.header.sim, w.header.fmt = GOLDEN_USES_SIM, GOLDEN_USES_FMT
  local h = Sim.hash(w)
  w.header.sim, w.header.fmt = sim, fmt
  return h
end

test("draft uses: the pinned run, its replay from the header and its restores", function()
  local w, saves = goldenUses()
  local h = pinned(w)
  io.write(("     golden uses: status=%s ticks=%d hash=%d\n"):format(w.status, w.tick, h))
  eq(w.draft.refresh .. " " .. w.draft.banish, "1 0", "the uses left")
  eq(w.status, GOLDEN_USES_STATUS, "status")
  eq(w.tick, GOLDEN_USES_TICKS, "ticks")
  eq(h, GOLDEN_USES, "hash")
  local log = T.logInputs(w)
  local same = 0
  for i = 2, #log do
    if log[i][1] == log[i - 1][1] then same = same + 1 end
  end
  check(same >= 5, "the log holds same-tick entries: " .. same)
  local r = Sim.newRun({ seed = 20261113, keystone = 1, class = "DU_CARDS", keep = { 3, 3 } })
  local cursor = 1
  while r.status == "running" and r.tick < T.RUN_LIMIT do
    local n = r.inputLog.n
    local c = T.feed(r, log, cursor)
    eq(r.inputLog.n - n, c - cursor, "every entry of tick " .. r.tick .. " taken")
    cursor = c
    if r.draft.open == 1 and r.queue.n == 0 then break end
    Sim.step(r)
  end
  eq(r.inputLog.n, #log, "the replay logged every entry")
  eq(pinned(r), GOLDEN_USES, "the replay reaches the pinned hash")
  eq(#saves, 5, "a save after each refresh and banish")
  for _, sv in ipairs(saves) do
    local back = assert(Sim.restore(sv.s))
    eq(pinned(T.runToEnd(back, log, nil, sv.n + 1)), GOLDEN_USES, "a restore at entry " .. sv.n .. " resumed")
  end
end)

---------------------------------------------------------------------------
-- 10. The bots' spending policy (Balance.spendChoice)

test("draft uses: the bots banish a card of another family and refresh a draft with nothing good", function()
  local B = T.Balance
  -- The legacy set with a card of two families: Flame Shock, Elemental,
  -- also Enhancement.
  local FLAME_SHOCK, ENHANCEMENT = 8050, 2
  local dualSet = T.deepCopy(ns.Content.legacy)
  for _, card in ipairs(dualSet.cards) do
    if card.id == FLAME_SHOCK then card.family2 = ENHANCEMENT end
  end
  ns.Content.sets.DU_DUAL = dualSet
  local w = run(7, { 0, 0, 3, 3 }, "DU_DUAL")
  check(nextWaveDraft(w), "a wave draft")
  local spec, d = w.spec, w.draft
  -- A card of family f, not a kit card, whose second family is g (nil:
  -- any).
  local function find(f, g)
    for c = 1, spec.cardN do
      local card = spec.cards[c]
      if card.kit == 0 and card.hidden == 0 and card.family == f and (g == nil or card.family2 == g) then return c end
    end
  end
  local F, dual
  for c = 1, spec.cardN do
    local card = spec.cards[c]
    if not dual and card.kit == 0 and card.hidden == 0 and card.family > 0 and card.family2 > 0 then
      F, dual = card.family2, c
    end
  end
  check(dual, "a card with a second family")
  local other = find(spec.cards[dual].family, 0)
  local mine = find(F, 0)
  local kit
  for c = 1, spec.cardN do
    if not kit and spec.cards[c].kit == 1 and spec.cards[c].family ~= F then kit = c end
  end
  check(other and mine and kit, "cards of each kind")
  local picker = "family" .. F
  local function offer(list)
    for i = 1, Sim.World.OFFER_MAX do d.card[i], d.rank[i] = 0, 0 end
    for i, o in ipairs(list) do d.card[i], d.rank[i] = o[1], o[2] end
    d.offerN = #list
  end
  local function choice(name)
    local kind, j = B.spendChoice(w, name or picker)
    return tostring(kind) .. " " .. tostring(j)
  end

  -- A card of F as its second family is kept; the card of another family goes.
  d.refresh, d.banish = 3, 3
  offer({ { dual, 0 }, { other, 0 } })
  eq(choice(), "banish 2", "the card of another family banished")
  -- Never in the starter draft.
  local n = d.n
  d.n = 0
  eq(choice(), "nil nil", "nothing in the starter draft")
  d.n = n
  -- No Banish left: a draft with a good offer is kept, one without refreshed.
  d.banish = 0
  offer({ { kit, 2 }, { other, 0 } })
  eq(choice(), "nil nil", "a kit card's Rank card is good")
  offer({ { mine, 0 }, { other, 0 } })
  eq(choice(), "nil nil", "a card of F is good")
  offer({ { other, 0 }, { dual, 0 } })
  eq(choice(), "nil nil", "a card of F as its second family is good")
  offer({ { other, 2 }, { other, 0 } })
  eq(choice(), "refresh nil", "nothing good: refresh")
  d.refresh = 0
  eq(choice(), "nil nil", "nothing left to spend")

  -- A picker of no family steers to the family of the most owned cards,
  -- the lowest on a tie.
  for c = 1, spec.cardN do
    if spec.cards[c].kit == 0 and spec.cards[c].hidden == 0 then w.card.picks[c] = 0 end
  end
  d.banish = 3
  eq(choice("greedy"), "nil nil", "no owned card, no family")
  local x, y
  local lo, hi
  for f = 1, 3 do
    for g = f + 1, 3 do
      if not lo then
        -- An offer of each family, neither of the other as its second family.
        local cx, cy
        for c = 1, spec.cardN do
          local card = spec.cards[c]
          if card.kit == 0 and card.hidden == 0 and card.family2 ~= f and card.family2 ~= g then
            if card.family == f and not cx then cx = c end
            if card.family == g and not cy then cy = c end
          end
        end
        if cx and cy then lo, hi, x, y = f, g, cx, cy end
      end
    end
  end
  check(lo, "two families with an offer each")
  w.card.picks[x], w.card.picks[y] = 1, 1
  offer({ { x, 0 }, { y, 0 } })
  eq(choice("greedy"), "banish 2", "a tie steers to the lower family")
  local second
  for c = 1, spec.cardN do
    local card = spec.cards[c]
    if not second and c ~= y and card.kit == 0 and card.hidden == 0 and card.family == hi then second = c end
  end
  check(second, "a second card of the higher family")
  w.card.picks[second] = 1
  eq(choice("greedy"), "banish 1", "the family of the most owned cards")

  -- A value picker with its table spends by the table: a good offer is
  -- worth 0.3 here, the value at two thirds of the four wave keys.
  local function key(c) return tostring(spec.cards[c].id) end
  local values = { [key(mine)] = 0.5, [key(other)] = -0.2, [key(dual)] = 0.1, [key(kit) .. ":R"] = 0.3, ["S:" .. key(mine)] = 9 }
  local function byValue(name)
    local kind, j = B.spendChoice(w, name or "valueS1", nil, values)
    return tostring(kind) .. " " .. tostring(j)
  end
  d.refresh, d.banish = 3, 3
  offer({ { mine, 0 }, { other, 0 } })
  eq(byValue(), "nil nil", "a good offer keeps the draft")
  eq(byValue("value"), "nil nil", "under the plain value picker too")
  offer({ { kit, 2 }, { other, 0 } })
  eq(byValue(), "nil nil", "a Rank card at the good value keeps it")
  offer({ { dual, 0 }, { other, 0 } })
  eq(byValue(), "banish 2", "nothing good: the lowest-valued offer banished")
  offer({ { other, 0 }, { dual, 0 } })
  eq(byValue(), "banish 1", "wherever it sits")
  offer({ { other, 2 }, { dual, 0 } })
  eq(byValue(), "banish 2", "never a Rank card: an unknown key counts 0")
  offer({ { kit, 0 }, { dual, 0 } })
  eq(byValue(), "banish 2", "never a kit card")
  offer({ { other, 2 }, { kit, 0 } })
  eq(byValue(), "refresh nil", "nothing to banish: refresh")
  d.banish = 0
  offer({ { dual, 0 }, { other, 0 } })
  eq(byValue(), "refresh nil", "no Banish left: refresh")
  d.refresh = 0
  eq(byValue(), "nil nil", "nothing left to spend")
  d.refresh, d.banish, d.n = 3, 3, 0
  eq(byValue(), "nil nil", "nothing in the starter draft")
  d.n = n
  -- Without a table, or under another picker, the family rule stands.
  offer({ { x, 0 }, { y, 0 } })
  eq(tostring(B.spendChoice(w, "valueS1")), tostring(B.spendChoice(w, "greedy")), "no table: the family rule")
  eq(tostring(B.spendChoice(w, "greedy", nil, values)), tostring(B.spendChoice(w, "greedy")), "a table under a family picker changes nothing")
  ns.Content.sets.DU_DUAL = nil
end)
