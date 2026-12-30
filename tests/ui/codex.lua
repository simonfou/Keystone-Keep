-- The codex of design.md section 6: one entry for every card, enemy, boss
-- and affix, from unseen to seen, then picked or killed (an affix: beaten
-- by a won run), kept for the account. Built on runs played through the
-- window, the codex's only source. Its tooltips also show stats, asked for
-- as "est-ce qu'il serait possible de montrer des stats dans le codex?
-- Quand j'amène ma souris sa dit juste que je l'ai tuer" and chosen from
-- the plan drawn on it: how an entry fights, an enemy or a boss only once
-- killed, and the player's kills, runs and wins.

local T = ...
local test, eq, check = T.test, T.eq, T.check

local UNSEEN, SEEN, DONE = 0, 1, 2
local STEP = 0.1
local QUESTION = 134400
local GOLD, GREY_BORDER = "1.00,0.82,0.00", "0.50,0.50,0.50"

local function rgb(t) return ("%.2f,%.2f,%.2f"):format(t[1], t[2], t[3]) end

-- A client with saved as its saved variables, logged in.
local function session(saved)
  local c = T.client({ saved = saved })
  c.seedRandom(3)
  local ns = c.start()
  c.takePrinted()
  return c, ns
end

-- The roster's rows by kind, and whether a row is a boss of either rank.
local function rosterRows(ns)
  local out = {}
  for _, e in ipairs(ns.Content.roster.enemies) do out[e.kind] = e end
  return out
end

local function isBoss(row)
  return (row.flags or 0) ~= 0
end

-- The content's entries, counted from the content itself: each class's
-- cards without the neutral ones every class shares, then those once; the
-- roster's rows by rank; the roster's affixes.
local function contentCounts(ns)
  local C = ns.Content
  local neutral = {}
  for _, card in ipairs(C.shared.cards) do neutral[card.id] = true end
  local cards = #C.shared.cards
  for _, class in ipairs(C.classes) do
    for _, card in ipairs(C.sets[class].cards) do
      if not neutral[card.id] then cards = cards + 1 end
    end
  end
  local enemies, bosses = 0, 0
  for _, e in ipairs(C.roster.enemies) do
    if isBoss(e) then bosses = bosses + 1 else enemies = enemies + 1 end
  end
  local n = { cards = cards, enemies = enemies, bosses = bosses, affixes = #C.roster.rules.affixes }
  n.total = n.cards + n.enemies + n.bosses + n.affixes
  return n
end

test("codex: one entry for every card, enemy, boss and affix of the content, all unseen on a new profile", function()
  local c, ns = session()
  local Codex, L = ns.Codex, ns.L
  local keys = T.localeKeys()
  local n = contentCounts(ns)

  local listed = {}
  for _, group in ipairs(Codex.cardGroups()) do
    for _, id in ipairs(group.ids) do
      check(not listed[id], ("card %.0f listed once"):format(id))
      listed[id] = true
    end
  end
  for _, tab in ipairs({ "cards", "enemies", "bosses", "affixes" }) do
    local seen, done, total = Codex.count(tab)
    eq(("%d %d %d"):format(seen, done, total), ("0 0 %d"):format(n[tab]), tab .. ": seen, done and total")
  end

  -- Every roster kind in one family's row of the tab its rank puts it in.
  local at = {}
  for _, tab in ipairs({ "enemies", "bosses" }) do
    for _, row in ipairs(Codex.foeRows(tab)) do
      check(keys[row.name], row.name .. ": the family's name is set")
      for _, kind in ipairs(row.kinds) do
        check(not at[kind], ("kind %.0f in one row"):format(kind))
        at[kind] = tab
      end
    end
  end
  for kind, e in pairs(rosterRows(ns)) do
    eq(at[kind], isBoss(e) and "bosses" or "enemies", ("kind %.0f's tab"):format(kind))
  end

  c.slash("/kk")
  local tile = ns.Menu.tile("codex")
  eq(tile.name:GetText(), L.CODEX, "the tile's name")
  eq(tile.status:GetText(), ("0 / %d"):format(n.total), "the tile counts the entries done")
  c.hover(tile)
  eq(c.tooltip.title, L.CODEX, "the tile's tooltip")
  eq(table.concat(c.tooltip.lines, " | "), L.CODEX_TIP .. (" | Seen: 0 of %d | Picked, killed or beaten: 0"):format(n.total),
    "its lines")
end)

-- The draft panel's shown offers, by card id.
local function offerIds(ns)
  local w = ns.Driver.getWorld()
  local d, out = w.draft, {}
  for i = 1, d.offerN do out[i] = w.spec.cards[d.card[i]].id end
  return out
end

-- Plays the window's run in frames of STEP until stop(world) or its end,
-- clicking the first offer of each draft that opens (none with noPick),
-- and checks after each frame that every kind the board saw spawn so far
-- is seen. Returns the roster kinds the board saw spawn, and those it saw
-- die other than by their own explosion (an explode event right before
-- the same entity's death), and the kinds that exploded.
local function play(c, ns, stop, noPick)
  local rows = rosterRows(ns)
  local spawned, killed, burst, blown = {}, {}, {}, nil
  local onEvent = ns.Board.onEvent
  ns.Board.onEvent = function(kind, a, b, ...)
    if kind == "spawn" and rows[b] then
      spawned[b] = true
    elseif kind == "explode" then
      blown = a
      burst[b] = true
    elseif kind == "death" then
      if rows[b] and blown ~= a then killed[b] = true end
      blown = nil
    end
    return onEvent(kind, a, b, ...)
  end
  local frames = 0
  while true do
    local w = ns.Driver.getWorld()
    if w.status ~= "running" or stop(w) then break end
    if w.draft.open == 1 and ns.Panels.current() == "draft" then
      check(not noPick, "no draft opens")
      c.click(ns.Panels.frames.draft.offers[1])
    end
    c.frame(STEP)
    frames = frames + 1
    check(frames < 4000, "the run plays on")
    for kind in pairs(spawned) do
      check(ns.Codex.state("enemies", kind) >= SEEN, ("kind %.0f seen in the frame it spawned"):format(kind))
    end
  end
  ns.Board.onEvent = onEvent
  return spawned, killed, burst
end

-- What the codex holds for each roster kind after a run whose window saw
-- spawned and killed, from before: killed, else seen, else as before.
local function checkFoes(ns, before, spawned, killed)
  for kind in pairs(rosterRows(ns)) do
    local was = before[kind] or UNSEEN
    local want = killed[kind] and DONE or math.max(spawned[kind] and SEEN or UNSEEN, was)
    eq(ns.Codex.state("enemies", kind), want, ("kind %.0f"):format(kind))
  end
end

local function foeStates(ns)
  local out = {}
  for kind in pairs(rosterRows(ns)) do out[kind] = ns.Codex.state("enemies", kind) end
  return out
end

test("codex: a Warrior run marks its starter offers seen, its kit card and the card picked picked, the enemies that spawn seen and those killed killed", function()
  local c, ns = session()
  local Codex = ns.Codex
  c.slash("/kk")
  c.slash("/kk class warrior")
  c.click(ns.Panels.frames.setup.start)
  eq(ns.Panels.current(), "draft", "the starter draft")
  -- Heroic Strike: the Warrior's kit card, owned from the run's start.
  eq(Codex.state("cards", 78), DONE, "Heroic Strike picked")
  local offers = offerIds(ns)
  check(#offers >= 2, "the starter draft offers cards")
  for _, id in ipairs(offers) do
    eq(Codex.state("cards", id), SEEN, ("starter offer %.0f seen"):format(id))
  end
  c.click(ns.Panels.frames.draft.offers[1])
  c.frame(STEP)
  eq(Codex.state("cards", offers[1]), DONE, "the offer clicked picked")
  for i = 2, #offers do
    eq(Codex.state("cards", offers[i]), SEEN, ("starter offer %.0f still seen"):format(offers[i]))
  end

  local before = foeStates(ns)
  local spawned, killed = play(c, ns, function(w) return w.tick >= 1800 end)
  checkFoes(ns, before, spawned, killed)
  local nKilled = 0
  for _ in pairs(killed) do nKilled = nKilled + 1 end
  check(nKilled > 0, "the run killed enemies")
end)

---------------------------------------------------------------------------
-- A real win

-- The first win of the Warrior's greedy runs at keystone +6 with every
-- tree node and Keep rank (tests/balance.lua, placing and spending) among
-- seeds 1000 + 7919 i: its header, input log and last tick, and its first
-- explosion of an enemy on the tower with no input from the input before
-- it to two ticks after it and no kill of its kind in that span: { tick,
-- kind, from }, from the first tick after the input before it.
local KEYSTONE, CLASS = 6, "WARRIOR"
local win
local function warriorWin()
  if win then return win end
  local Sim, Balance = T.Sim, T.Balance
  local spec = Sim.compile(Sim.contentFor(CLASS))
  local nodes, keep = 0, {}
  for i = 1, spec.nodeN do nodes = nodes + spec.nodes[i].bit end
  for i = 1, spec.keepN do keep[i] = spec.keep[i].ranks end
  local lo = Balance.loadoutAt(Sim, CLASS, { nodes = nodes, keep = keep, top = KEYSTONE }, KEYSTONE)
  for i = 0, 40 do
    local seed = 1000 + 7919 * i
    local r = Balance.play(Sim, CLASS, "greedy", KEYSTONE, seed, lo, { place = true, spend = true })
    if r.status == "won" then
      local header = { seed = seed, keystone = KEYSTONE, class = CLASS, nodes = lo.nodes, ult = lo.ult, keep = lo.keep }
      local inputs = T.logInputs(r.world)
      local inputAt = {}
      for _, inp in ipairs(inputs) do inputAt[inp[1]] = true end
      -- Replayed with its events: the deaths that are kills, by tick and
      -- kind, and the explosions.
      local w = Sim.newRun(header)
      local cursor, blown, kills, bursts = 1, nil, {}, {}
      while w.status == "running" do
        cursor = T.feed(w, inputs, cursor)
        Sim.step(w)
        Sim.drainEvents(w, function(kind, a, b)
          if kind == "explode" then
            blown = a
            bursts[#bursts + 1] = { tick = w.tick, kind = b }
          elseif kind == "death" then
            if blown ~= a then kills[#kills + 1] = { tick = w.tick, kind = b } end
            blown = nil
          end
        end)
      end
      eq(w.tick, r.world.tick, "the replay ends where the run did")
      local burst
      for _, e in ipairs(bursts) do
        local from = e.tick
        while from > 0 and not inputAt[from - 1] do from = from - 1 end
        local clear = not (inputAt[e.tick] or inputAt[e.tick + 1] or inputAt[e.tick + 2])
        for _, k in ipairs(kills) do
          if k.kind == e.kind and k.tick >= from and k.tick <= e.tick + 2 then clear = false end
        end
        if clear and from > 1 then
          burst = { tick = e.tick, kind = e.kind, from = from }
          break
        end
      end
      win = { header = header, inputs = inputs, finish = r.world.tick, last = inputs[#inputs][1], burst = burst }
      return win
    end
  end
  T.fail("no win among the seeds")
end

-- The win's snapshot at tick, played from its own inputs.
local function snapshotAt(tick)
  local Sim = T.Sim
  local run = warriorWin()
  local w = Sim.newRun(run.header)
  T.runToEnd(w, run.inputs, tick)
  eq(w.tick, tick, "the snapshot's tick")
  return Sim.snapshot(w)
end

-- A session restoring the snapshot, its run resumed in the window.
local function resumed(snapshot)
  local c, ns = session({ run = snapshot })
  c.slash("/kk")
  c.click(c.button(ns.L.RESUME))
  return c, ns
end

test("codex: an enemy that bursts on the tower is seen, not killed; one the tower kills is killed", function()
  local run = warriorWin()
  local burst = run.burst
  check(burst, "the win holds an explosion with no input around it")
  local c, ns = resumed(snapshotAt(burst.from))
  local w = ns.Driver.getWorld()
  eq(w.tick, burst.from, "the run restored")
  local before = foeStates(ns)
  local spawned, killed, burstKinds = play(c, ns, function(world) return world.tick > burst.tick end, true)
  check(burstKinds[burst.kind], ("kind %.0f burst on the tower in the window"):format(burst.kind))
  eq(ns.Codex.state("enemies", burst.kind), SEEN, ("kind %.0f: seen, its burst no kill"):format(burst.kind))
  checkFoes(ns, before, spawned, killed)
end, nil, 3.5)

test("codex: a run won at keystone +6 beats the affixes active at +6 and leaves the later ones unseen", function()
  local run = warriorWin()
  local c, ns = resumed(snapshotAt(run.last + 1))
  local Codex = ns.Codex
  local affixes = ns.Content.roster.rules.affixes
  for _, a in ipairs(affixes) do
    eq(Codex.state("affixes", a.id), a.from <= KEYSTONE and SEEN or UNSEEN,
      ("%s: as the restored run stands"):format(ns.L["AFFIX_" .. a.id]))
  end
  local before = foeStates(ns)
  local spawned, killed = play(c, ns, function() return false end, true)
  local w = ns.Driver.getWorld()
  eq(w.status .. " " .. w.tick, "won " .. run.finish, "the run won where it did when recorded")
  local beaten = 0
  for _, a in ipairs(affixes) do
    eq(Codex.state("affixes", a.id), a.from <= KEYSTONE and DONE or UNSEEN,
      ("%s: after the win"):format(ns.L["AFFIX_" .. a.id]))
    if a.from <= KEYSTONE then beaten = beaten + 1 end
  end
  check(beaten > 0, "an affix is active at +6")
  checkFoes(ns, before, spawned, killed)
end, nil, 3.5)

---------------------------------------------------------------------------
-- The saved data

test("codex: the codex is kept through a logout and a reload, what this version cannot read dropped", function()
  local c, ns = session()
  c.slash("/kk")
  c.slash("/kk class warrior")
  c.click(ns.Panels.frames.setup.start)
  local offers = offerIds(ns)
  c.fire("PLAYER_LOGOUT")
  local saved = c.env.KeystoneKeepDB
  eq(saved.codex.cards[78], DONE, "the kit card saved picked")
  for _, id in ipairs(offers) do eq(saved.codex.cards[id], SEEN, ("offer %.0f saved seen"):format(id)) end

  local cards = saved.codex.cards
  cards.x, cards[1.5], cards[79] = DONE, SEEN, 3
  saved.codex.enemies = "broken"
  saved.codex.affixes = { [1] = "2", [2] = SEEN }
  local c2, ns2 = session(saved)
  local codex = ns2.db.codex
  local kept = {}
  for k, v in pairs(codex.cards) do kept[#kept + 1] = ("%s=%s"):format(tostring(k), tostring(v)) end
  table.sort(kept)
  local want = { "78=2" }
  for _, id in ipairs(offers) do want[#want + 1] = ("%.0f=1"):format(id) end
  table.sort(want)
  eq(table.concat(kept, " "), table.concat(want, " "), "the cards kept")
  eq(next(codex.enemies), nil, "a section that is no table: empty")
  eq(T.fp(codex.affixes), T.fp({ [2] = SEEN }), "the affixes kept")
  eq(ns2.Codex.state("cards", 78), DONE, "the kit card still picked")
  c2.fire("PLAYER_LOGOUT")
  eq(T.fp(c2.env.KeystoneKeepDB.codex.affixes), T.fp({ [2] = SEEN }), "saved again as read")
end)

---------------------------------------------------------------------------
-- The panel

-- The Warrior's card id: its content row.
local function warriorCard(id)
  for _, card in ipairs(T.ns.Content.sets.WARRIOR.cards) do
    if card.id == id or (not id and not card.kit) then return card end
  end
end

-- A profile whose codex holds Heroic Strike picked, card seen, the Murloc
-- Forager (kind 50) killed, Murkdeep (60) seen, Fortified beaten and
-- Mortal Wound faced; the window open on the Codex, Warrior chosen.
local function opened(card)
  local codex = { cards = { [78] = DONE, [card.id] = SEEN }, enemies = { [50] = DONE, [60] = SEEN },
    affixes = { [1] = DONE, [2] = SEEN } }
  local c, ns = session({ codex = codex, settings = { class = "WARRIOR" } })
  c.slash("/kk")
  c.slash("/kk class warrior")
  c.click(ns.Menu.tile("codex"))
  eq(ns.Panels.current(), "codex", "the Codex")
  return c, ns, ns.Panels.frames.codex
end

local function shownCells(p)
  local out = {}
  for _, b in ipairs(p.cells) do
    if b:IsShown() then out[#out + 1] = b end
  end
  return out
end

local function cellOf(p, section, key)
  for _, b in ipairs(shownCells(p)) do
    if b.kkSection == section and b.kkKey == key then return b end
  end
end

-- A cell's look: its picture, grey or not, and its border.
local function look(b)
  local icon = b.icon
  local picture = icon.portrait and ("portrait " .. icon.portrait) or icon.file and ("file " .. icon.file) or "colour"
  return ("%s %s %s"):format(picture, icon.desaturated and "grey" or "colour", rgb(b.border.color))
end

local function tipOf(c, b)
  c.hover(b)
  return c.tooltip.title .. " | " .. table.concat(c.tooltip.lines, " | ")
end

test("codex panel: the Cards tab shows the class's cards, unseen as a question mark, seen grey, picked with a gold border", function()
  -- The Warrior's first card outside its kit.
  local card = warriorCard()
  local c, ns, p = opened(card)
  local L = ns.L
  local n = contentCounts(ns)
  eq(p.title:GetText(), L.CODEX, "the title")
  eq(p.summary:GetText(), ("Seen 6 of %d, of which 3 picked, killed or beaten"):format(n.total), "the summary")
  eq(p.group:GetText(), L.CLASS_WARRIOR, "the class chosen")
  local warrior = 0
  local neutral = {}
  for _, x in ipairs(ns.Content.shared.cards) do neutral[x.id] = true end
  for _, x in ipairs(ns.Content.sets.WARRIOR.cards) do
    if not neutral[x.id] then warrior = warrior + 1 end
  end
  eq(#shownCells(p), warrior, "one cell a Warrior card")
  eq(p.count:GetText(), ("Seen 2 of %d, picked 1"):format(warrior), "the Warrior's count")

  eq(look(cellOf(p, "cards", 78)), ("file %s colour %s"):format(tostring(warriorCard(78).icon), GOLD),
    "Heroic Strike: its icon in colour, a gold border")
  eq(look(cellOf(p, "cards", card.id)), ("file %s grey %s"):format(tostring(card.icon), GREY_BORDER),
    "the seen card: its icon in grey")
  local unseen
  for _, b in ipairs(shownCells(p)) do
    if b.kkKey ~= 78 and b.kkKey ~= card.id then unseen = b break end
  end
  eq(look(unseen):match("^(%S+ %S+ %S+)"), "file " .. QUESTION .. " grey", "an unseen card: a question mark")

  eq(tipOf(c, unseen), L.CODEX_UNKNOWN .. " | " .. L.CODEX_UNSEEN, "an unseen card's tooltip names nothing")
  local tip = tipOf(c, cellOf(p, "cards", card.id))
  local name = rawget(L, "CARD_" .. card.id .. "_TIP") or L["CARD_" .. card.id]
  check(tip:find(name, 1, true) == 1, "the seen card's tooltip: its name, " .. tip)
  check(tip:find(L["CARD_" .. card.id .. "_FACE"], 1, true), "its face")
  check(tip:sub(-#L.CODEX_CARD_SEEN) == L.CODEX_CARD_SEEN, "and its state")
  local strike = tipOf(c, cellOf(p, "cards", 78))
  check(strike:sub(-#L.CODEX_CARD_DONE) == L.CODEX_CARD_DONE, "Heroic Strike's tooltip: picked")

  -- The arrows step through the classes, then the neutral cards.
  c.click(p.nextGroup)
  eq(p.group:GetText(), L["CLASS_" .. ns.Content.classes[2]], "> : the next class")
  c.click(p.prevGroup)
  c.click(p.prevGroup)
  eq(p.group:GetText(), L.CODEX_NEUTRAL, "< from the first class: the neutral cards")
  eq(#shownCells(p), #ns.Content.shared.cards, "one cell a neutral card")
end)

test("codex panel: the Enemies, Bosses and Affixes tabs show each family's foes and each affix by its state", function()
  local c, ns, p = opened(warriorCard())
  local L, Codex = ns.L, ns.Codex
  local tabs = {}
  for _, t in ipairs(p.tabs) do tabs[t.text:GetText()] = t end

  c.click(tabs[L.CODEX_ENEMIES])
  local rows = Codex.foeRows("enemies")
  local labels, cells = {}, 0
  for i, f in ipairs(p.rowLabels) do
    if f:IsShown() then labels[i] = f:GetText() end
  end
  local names = {}
  for i, row in ipairs(rows) do
    names[i] = L[row.name]
    cells = cells + #row.kinds
  end
  eq(table.concat(labels, " "), table.concat(names, " "), "one row a family, by name")
  eq(#shownCells(p), cells, "one cell an enemy")
  local display = ns.Content.visual[50].display
  eq(look(cellOf(p, "enemies", 50)), ("portrait %s colour %s"):format(display, GOLD), "the Murloc Forager: killed")
  local forager = tipOf(c, cellOf(p, "enemies", 50))
  check(forager:find(L.ENEMY_50 .. " | " .. L.FAMILY_MURLOCS .. ", ", 1, true) == 1, "its tooltip: " .. forager)
  check(forager:sub(-#L.CODEX_FOE_DONE) == L.CODEX_FOE_DONE, "killed before the counts: " .. forager)
  local other = cellOf(p, "enemies", 51)
  eq(look(other):match("^(%S+ %S+ %S+)"), "file " .. QUESTION .. " grey", "an unseen enemy: a question mark")
  eq(tipOf(c, other), L.CODEX_UNKNOWN .. " | " .. L.FAMILY_MURLOCS .. " | " .. L.CODEX_UNSEEN, "its tooltip")
  local seen, done, total = Codex.count("enemies")
  eq(p.count:GetText(), ("Seen %d of %d, killed %d"):format(seen, total, done), "the count")
  eq(seen .. " " .. done, "1 1", "the Murloc Forager counted")

  c.click(tabs[L.CODEX_BOSSES])
  eq(look(cellOf(p, "enemies", 60)), ("portrait %s grey %s"):format(ns.Content.visual[60].display, GREY_BORDER),
    "Murkdeep: seen")
  eq(tipOf(c, cellOf(p, "enemies", 60)),
    L.ENEMY_60 .. " | " .. L.FAMILY_MURLOCS .. ", " .. L.CODEX_LESSER_BOSS .. " | " .. L.CODEX_FOE_SEEN, "its tooltip")
  check(cellOf(p, "enemies", 65), "Ramstein, an end boss, among the bosses")
  check(not cellOf(p, "enemies", 50), "no enemy among the bosses")

  c.click(tabs[L.AFFIXES])
  local lines = {}
  for i, r in ipairs(p.affixRows) do
    if r.name:IsShown() then
      lines[i] = ("%s %s: %s"):format(r.level:GetText(), r.name:GetText(), r.state:GetText())
    end
  end
  local want = {}
  for i, a in ipairs(ns.Content.roster.rules.affixes) do
    local state = a.id == 1 and L.CODEX_AFFIX_DONE or a.id == 2 and L.CODEX_AFFIX_SEEN or L.CODEX_AFFIX_UNSEEN
    want[i] = ("+%d %s: %s"):format(a.from, a.id <= 2 and L["AFFIX_" .. a.id] or L.CODEX_UNKNOWN, state)
  end
  eq(table.concat(lines, " / "), table.concat(want, " / "), "one row an affix")
  local fortified = ns.Content.roster.rules.affixes[1]
  eq(tipOf(c, cellOf(p, "affixes", 1)), L.AFFIX_1 .. " | " .. ns.Main.affixRule(ns.Content.roster.rules, fortified)
    .. " | " .. ("From keystone +%d"):format(fortified.from) .. " | " .. L.CODEX_AFFIX_DONE, "Fortified's tooltip")
  eq(look(cellOf(p, "affixes", 1)), ("file %s colour %s"):format(ns.Content.affixIcon[1], GOLD), "Fortified's icon")
  check(tipOf(c, cellOf(p, "affixes", 3)):find(L.CODEX_UNKNOWN, 1, true) == 1, "an unfaced affix's name hidden")

  c.click(tabs[L.CODEX_CARDS])
  eq(p.group:GetText(), L.CLASS_WARRIOR, "Cards again: the class")
  c.click(p.back)
  eq(ns.Panels.current(), "setup", "Back: the setup panel")
end)

-- From a player's report that the yellow border, then 2 units, is too wide.
-- The client's portraits are round and clear outside their disc, so what
-- lies under a cell's picture shows in its corners: a black square there
-- keeps the border's colour to its edge.
test("codex panel: on every tab a cell's border is a thin edge, its colour not under the picture", function()
  local c, _, p = opened(warriorCard())
  local depth = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3 }
  for _, t in ipairs(p.tabs) do
    c.click(t)
    local cells = shownCells(p)
    check(#cells > 0, t.kkTab .. ": cells shown")
    for _, b in ipairs(cells) do
      local what = ("%s, cell %s"):format(t.kkTab, tostring(b.kkKey))
      local l, r, bottom, top = T.sides(c, b.icon)
      local bl, br, bb, bt = T.sides(c, b.border)
      for side, wide in pairs({ left = l - bl, right = br - r, bottom = bottom - bb, top = bt - top }) do
        check(wide > 0 and wide < 2, ("%s: %.2f units of border on its %s"):format(what, wide, side))
      end
      local covered
      for _, x in ipairs(c.regions) do
        if x.kind == "Texture" and x.parent == b and x:IsVisible() and x.color and rgb(x.color) == "0.00,0.00,0.00"
          and (x.color[4] or 1) == 1 and depth[x.layer] > depth[b.border.layer]
          and depth[x.layer] < depth[b.icon.layer] then
          local xl, xr, xb, xt = T.sides(c, x)
          covered = covered or xl <= l and xr >= r and xb <= bottom and xt >= top
        end
      end
      check(covered, what .. ": black between the border and the picture")
    end
  end
end)

-- The boxes the panel shows: each cell with its border, each line of
-- text on the panel, each button on it.
local function boxes(c, p)
  local out = {}
  for _, b in ipairs(p.cells) do
    if b:IsShown() then out[#out + 1] = { "cell " .. tostring(b.kkKey), b.border } end
  end
  for _, r in ipairs(c.regions) do
    if r.kind == "FontString" and r.parent == p and r:IsShown() and (r:GetText() or "") ~= "" then
      out[#out + 1] = { "text " .. r:GetText(), r }
    end
  end
  for _, f in ipairs(c.frames) do
    if f.kind == "Button" and f.parent == p and f:IsShown() and not f.kkSection and f.border == nil then
      out[#out + 1] = { "button " .. tostring(f.text or (f.text == nil and f.kkTab)), f }
    end
  end
  return out
end

local function layoutProblems(c, p, what)
  local pl, pr, pb, pt = T.sides(c, p)
  local list, sides = boxes(c, p), {}
  for i, e in ipairs(list) do
    sides[i] = { T.sides(c, e[2]) }
    check(T.within(c, e[2], pl, pr, pb, pt), what .. ": " .. e[1] .. " inside the panel")
  end
  for i = 1, #list do
    for j = i + 1, #list do
      check(not T.overlap(sides[i], sides[j]), what .. ": " .. list[i][1] .. " clear of " .. list[j][1])
    end
  end
end

test("codex panel: every tab and every class's cards fit the panel, nothing overlapping", function()
  local c, ns, p = opened(warriorCard())
  local L = ns.L
  eq(T.overlayProblem(c, ns), nil, "the overlay holds the Codex alone")
  for g = 1, #ns.Codex.cardGroups() do
    layoutProblems(c, p, "cards of " .. p.group:GetText())
    c.click(p.nextGroup)
  end
  for _, t in ipairs(p.tabs) do
    c.click(t)
    layoutProblems(c, p, t.text:GetText())
  end
  check(L.CODEX_NEUTRAL ~= "", "the neutral cards have a name")
end)

---------------------------------------------------------------------------
-- The stats

-- A session whose class has keystone level open and chosen, on the Codex.
local function statsAt(codex, class, level)
  local c, ns = session({ codex = codex, settings = { class = class } })
  ns.Sim.Progress.class(ns.db.profile, class).unlocked = level
  ns.Main.setLevel(level, class)
  c.slash("/kk")
  c.click(ns.Menu.tile("codex"))
  return c, ns, ns.Panels.frames.codex
end

local function tabOf(c, ns, p, name)
  for _, t in ipairs(p.tabs) do
    if t.kkTab == name then c.click(t) end
  end
end

-- A codex with a history: the Goblin Shredder (74) killed 38 times, Ras
-- Frostwhisper (64) 5 times of 7 met, Fireball (133) in 14 runs, 5 won,
-- Fortified in 6 runs, 2 won, and Murkdeep (60) met but never killed.
local function history()
  return { cards = { [133] = DONE }, enemies = { [74] = DONE, [64] = DONE, [60] = SEEN }, affixes = { [1] = DONE },
    counts = { met = { [74] = 41, [64] = 7, [60] = 1 }, killed = { [74] = 38, [64] = 5 }, cardRuns = { [133] = 14 },
      cardWins = { [133] = 5 }, affixRuns = { [1] = 6 }, affixWins = { [1] = 2 } } }
end

test("codex stats: at keystone +3 a killed enemy and boss say how they fight and how often they were killed", function()
  local c, ns, p = statsAt(history(), "WARRIOR", 3)
  tabOf(c, ns, p, "enemies")
  eq(tipOf(c, cellOf(p, "enemies", 74)), "Goblin Shredder | Defias, Mechanical | At keystone +3"
    .. " | Health 298 to 336, Armor 60 (38% less damage) | Hits for 22 to 24 every 4 s | Dies into Defias Pirate x4"
    .. " | Reaches the tower in 15.6 s | Killed 38 times", "the Goblin Shredder")
  tabOf(c, ns, p, "bosses")
  eq(tipOf(c, cellOf(p, "enemies", 64)), "Ras Frostwhisper | Scourge, Lesser boss, Undead, wave 10 | At keystone +3"
    .. " | Health 5,132, Armor 50 (33% less damage) | Hits for 88 every 2 s | Bolt from range: 67 every 12 s"
    .. " | Reaches the tower in 13.9 s | Killed 5 of 7 met", "Ras Frostwhisper")
  eq(tipOf(c, cellOf(p, "enemies", 60)), "Murkdeep | Murlocs, Lesser boss | Seen, never killed",
    "a boss only seen says nothing of how it fights")
end)

test("codex stats: a card gives its numbers at every rank and its runs and wins, an affix its runs won", function()
  local c, ns, p = statsAt(history(), "MAGE", 1)
  local fireball = tipOf(c, cellOf(p, "cards", 133))
  check(fireball:find(" | Fire by rank: 185% / 250% / 315% / 379% | Before bonuses: 56 / 75 / 94 / 114"
    .. " | Burn by rank: 40% / 54% / 68% / 82% | Before bonuses: 12 / 16 / 20 / 25 | Picked in 14 runs, won 5", 1, true),
    fireball)
  tabOf(c, ns, p, "affixes")
  eq(tipOf(c, cellOf(p, "affixes", 1)),
    "Fortified | Regular enemies: +3% health and damage | From keystone +6 | Beaten: won 2 of 6 runs", "Fortified")
end)

-- The waves kind comes in, by the simulation's own compiled groups, a
-- summon's and a death spawn's included, as their wave scales.
local function spawnScales(ns, spec, e)
  local Sim = ns.Sim
  local scales, seen = {}, {}
  local function at(i, wave)
    if seen[i .. " " .. wave] then return end
    seen[i .. " " .. wave] = true
    if i == e then scales[#scales + 1] = Sim.Endless.scaleAt(spec, wave) end
    local es = spec.enemies[i]
    if es.castEnemy > 0 then at(es.castEnemy, wave) end
    if es.deathEnemy > 0 then at(es.deathEnemy, wave) end
  end
  for g = 1, spec.groupN do
    local list = spec.groupPairEnemy[g] or { spec.groupEnemy[g] }
    for _, i in ipairs(list) do at(i, spec.groupWave[g]) end
  end
  return scales
end

test("codex stats: every kind's health, hit and walk agree with the enemy the simulation spawns", function()
  local codex = { enemies = {} }
  for _, e in ipairs(T.ns.Content.roster.enemies) do codex.enemies[e.kind] = DONE end
  for _, level in ipairs({ 1, 6, 15 }) do
    local c, ns, p = statsAt(codex, "WARRIOR", level)
    local spec = ns.Main.spec("WARRIOR")
    local world = ns.Sim.newRun({ seed = 20261031, keystone = level, class = "WARRIOR" })
    local n = 0
    for _, tab in ipairs({ "enemies", "bosses" }) do
      tabOf(c, ns, p, tab)
      for e, es in ipairs(spec.enemies) do
        local b = cellOf(p, "enemies", es.kind)
        if b then
          n = n + 1
          local tip = tipOf(c, b):gsub("(%d),(%d)", "%1%2")
          local what = ("kind %.0f at +%.0f: %s"):format(es.kind, level, tip)
          local hp, hit, walk = {}, {}, nil
          for _, scale in ipairs(spawnScales(ns, spec, e)) do
            local s = ns.Sim.World.spawnEnemy(world, e, 0, nil, scale)
            check(s > 0, "room to spawn")
            hp[#hp + 1] = world.ent.hp[s]
            hit[#hit + 1] = world.ent.damage[s]
            walk = (spec.spawnDist - world.ent.stop[s]) / world.ent.speed[s] / ns.Sim.TICK_RATE
            world.ent.alive[s] = false
          end
          table.sort(hp)
          table.sort(hit)
          local function agree(pattern, got, label)
            local lo, hi = tip:match(pattern .. "(%d+) to (%d+)")
            if not lo then lo = tip:match(pattern .. "(%d+)"); hi = lo end
            check(lo and math.abs(lo - got[1]) <= 1 and math.abs(hi - got[#got]) <= 1,
              ("%s %.0f to %.0f, %s"):format(label, got[1], got[#got], what))
          end
          agree("Health ", hp, "health")
          agree(es.fuse == 1 and "Bursts on the tower for " or "Hits for ", hit, "hit")
          local shown = tonumber(tip:match("Reaches the tower in ([%d.]+) s"))
          check(shown and math.abs(shown - walk) <= 0.051, ("walk %.2f s, %s"):format(walk, what))
        end
      end
    end
    eq(n, #spec.enemies, "every kind read")
  end
end, nil, 2)

-- Counts, by name and key, as one sorted line.
local function counts(ns)
  local out = {}
  for name, t in pairs(ns.db.codex.counts) do
    if type(t) == "table" then
      for k, v in pairs(t) do out[#out + 1] = ("%s %.0f=%.0f"):format(name, k, v) end
    end
  end
  table.sort(out)
  return table.concat(out, ", ")
end

-- The counts a run's end adds for the cards and affixes of world.
local function endCounts(ns, world, won, into)
  -- The codex's cards: a run owns its talents too, which have no entry.
  local listed = {}
  for _, group in ipairs(ns.Codex.cardGroups()) do
    for _, id in ipairs(group.ids) do listed[id] = true end
  end
  local spec = world.spec
  for i = 1, spec.cardN do
    if world.card.picks[i] > 0 and listed[spec.cards[i].id] then
      into[#into + 1] = ("cardRuns %.0f=1"):format(spec.cards[i].id)
      if won then into[#into + 1] = ("cardWins %.0f=1"):format(spec.cards[i].id) end
    end
  end
  for i = 1, spec.affixN do
    local a = spec.affixes[i]
    if a.from <= world.header.keystone then
      into[#into + 1] = ("affixRuns %.0f=1"):format(a.id)
      if won then into[#into + 1] = ("affixWins %.0f=1"):format(a.id) end
    end
  end
end

test("codex stats: a won run counts the board's own spawns and kills, and once, through a reload and Endless", function()
  local run = warriorWin()
  local c, ns = resumed(snapshotAt(run.burst.from))
  eq(counts(ns), "", "restoring a run counts nothing")
  local met, killed, blown = {}, {}, nil
  local onEvent = ns.Board.onEvent
  ns.Board.onEvent = function(kind, a, b, ...)
    if kind == "spawn" and rosterRows(ns)[b] then
      met[b] = (met[b] or 0) + 1
    elseif kind == "explode" then
      blown = a
    elseif kind == "death" then
      if rosterRows(ns)[b] and blown ~= a then killed[b] = (killed[b] or 0) + 1 end
      blown = nil
    end
    return onEvent(kind, a, b, ...)
  end
  play(c, ns, function() return false end)
  local world = ns.Driver.getWorld()
  eq(world.status, "won", "the run won")
  local want = {}
  for name, t in pairs({ met = met, killed = killed }) do
    for k, v in pairs(t) do want[#want + 1] = ("%s %.0f=%.0f"):format(name, k, v) end
  end
  check(#want > 0, "the run spawned enemies")
  endCounts(ns, world, true, want)
  table.sort(want)
  eq(counts(ns), table.concat(want, ", "), "the counts")
  local after = counts(ns)

  c.fire("PLAYER_LOGOUT")
  local c2, ns2 = session(c.env.KeystoneKeepDB)
  eq(ns2.Driver.getWorld().status, "won", "the won run restored")
  eq(counts(ns2), after, "a reload counts nothing again")
  check(ns2.Driver.endless(), "into Endless")
  c2.slash("/kk")
  local w = ns2.Driver.getWorld()
  w.ent.hp[w.towerSlot] = 1
  local frames = 0
  while ns2.Driver.getWorld().status == "running" do
    if w.draft.open == 1 and ns2.Panels.current() == "draft" then
      c2.click(ns2.Panels.frames.draft.offers[1])
    elseif ns2.Driver.isPaused() then
      c2.click(c2.button(ns2.L.RESUME))
    end
    c2.frame(STEP)
    frames = frames + 1
    check(frames < 2000, "Endless ends")
  end
  local function ends(line) return (line:gsub("met %d+=%d+,? ?", ""):gsub("killed %d+=%d+,? ?", "")) end
  eq(ends(counts(ns2)), ends(after), "the end of Endless counts no run again")
end, nil, 3.5)

test("codex stats: a run lost counts as picked and not won", function()
  local run = warriorWin()
  local c, ns = resumed(snapshotAt(run.burst.from))
  local w = ns.Driver.getWorld()
  w.ent.hp[w.towerSlot] = 1
  play(c, ns, function() return false end)
  eq(w.status, "lost", "the run lost")
  local want, got = {}, {}
  endCounts(ns, w, false, want)
  table.sort(want)
  for line in counts(ns):gmatch("[^,]+") do
    line = line:match("^ *(.*)")
    if not line:find("^met ") and not line:find("^killed ") then got[#got + 1] = line end
  end
  eq(table.concat(got, ", "), table.concat(want, ", "), "runs, no win")
end, nil, 2)

test("codex stats: a codex saved without counts keeps its entries and counts from that day; a new one names no day", function()
  local c, ns, p = statsAt({ cards = { [78] = DONE }, enemies = { [74] = DONE }, affixes = {} }, "WARRIOR", 1)
  tabOf(c, ns, p, "enemies")
  eq(ns.Codex.state("enemies", 74), DONE, "still killed")
  local tip = tipOf(c, cellOf(p, "enemies", 74))
  check(tip:sub(-#" | Killed") == " | Killed", "a kill from before is not numbered: " .. tip)
  ns.Codex.onEvent("death", 1, 74)
  tip = tipOf(c, cellOf(p, "enemies", 74))
  -- The client's clock starts at 1800000000, 15 January 2027.
  check(tip:sub(-#"Killed 1 time since 15 Jan 2027") == "Killed 1 time since 15 Jan 2027", tip)
  c.fire("PLAYER_LOGOUT")
  local _, ns2 = session(c.env.KeystoneKeepDB)
  eq(ns2.db.codex.counts.killed[74], 1, "the count kept")
  eq(ns2.db.codex.counts.since, 1800000000, "and its day")

  local c3, ns3, p3 = statsAt(nil, "WARRIOR", 1)
  ns3.Codex.onEvent("spawn", 1, 74)
  ns3.Codex.onEvent("death", 1, 74)
  tabOf(c3, ns3, p3, "enemies")
  tip = tipOf(c3, cellOf(p3, "enemies", 74))
  check(tip:sub(-#" | Killed 1 time") == " | Killed 1 time", "a new codex names no day: " .. tip)
end)
