-- The Shaman's tests: options for the generic class tests, and its own
-- tests: its content hash, cards, kit, tree and locale file as the
-- Shaman's. See docs/classes.md. The tests of the engine, the UI, the
-- tools and the test library play the legacy set (tests/legacy.lua), not
-- this class.

local T = ...
local ns, Sim, D = T.ns, T.Sim, T.D
local Int, World = Sim.Int, Sim.World
local eq, check, deepCopy, own, stepFor = T.eq, T.check, T.deepCopy, T.own, T.stepFor
local ownedRow, cardText = T.ownedRow, T.cardText
local expectedCandidates, checkCandidates = T.expectedCandidates, T.checkCandidates

-- The Shaman's content hash. Update only with a deliberate change to the
-- Shaman's or the shared content.
local SHAMAN_CONTENT_HASH = 1538157012484578

-- The tree bits of the given node ids, and of all sixteen.
local function nodeBits(...)
  local v = 0
  for _, id in ipairs({ ... }) do v = v + 2 ^ (id - 1) end
  return v
end
local ALL_NODES = 2 ^ 16 - 1

local function fxRun(class, seed)
  return Sim.newRun({ seed = seed or 7, keystone = 1, class = class })
end

local function tough(w, s)
  w.ent.hp[s], w.ent.maxHp[s] = 1000000, 1000000
  return s
end

-- The Shaman, tough: a tower that does not fall and enemies with fifteen
-- times their health, so the fight crowds the tower. The run owns every card at
-- its pick limit; its totems change every 1000 ticks, so each one expires
-- at least once. The waves are the eight short ones of T.TOUGH_WAVES,
-- with the legacy roster they name (T.withToughWaves).

-- The Shaman on the tough waves, its tree and Keep kept, with no point cap.
local function shamanTree()
  local c = deepCopy(ns.Content.shaman)
  c.tower.hp = 2000000
  c.rules.rareDraft, c.rules.pointsPerLevel = nil, nil
  T.withToughWaves(c)
  for _, e in ipairs(c.enemies) do e.hp = e.hp * 15 end
  return c
end
ns.Content.sets.SHAMANTREE = shamanTree()

local function shamanTough(ultimate)
  local c = shamanTree()
  -- The tree's gates, ultimates and placeable aside: everything at once.
  c.tree, c.keep = nil, nil
  for _, card in ipairs(c.cards) do card.node = nil end
  c.tower.ultimate = ultimate or 6
  return c
end
ns.Content.sets.SHAMANALL = shamanTough()
ns.Content.sets.SHAMANFARSEER = shamanTough(7)
ns.Content.sets.SHAMANCOTE = shamanTough(8)
-- By element: Earthbind and Strength; Searing, Magma and Flametongue; Mana
-- Spring and Mana Tide; Capacitor.
local SHAMAN_TOTEMS = { { 2484, 8075 }, { 3599, 8190, 8227 }, { 5675, 16190 }, { 192058 } }
local SHAMAN_INPUTS = { [400] = { "ult" }, [500] = { "place", 20 * 256, 30 * 256 }, [1700] = { "place", -30 * 256, 0 } }

-- Before tick t's step: the cards, the totems and inputs due, Skip on a
-- draft.
local function shamanStep(w)
  local spec, picks = w.spec, w.card.picks
  if w.tick == 0 and w.draft.open == 1 and w.draft.n == 0 then
    own(w, 421)
    for c = 1, spec.cardN do
      local card = spec.cards[c]
      if card.ward == 0 and card.hidden == 0 then
        while picks[c] < card.maxPicks do own(w, card.id) end
      end
    end
  end
  if w.tick % 1000 == 0 then
    local k = w.tick / 1000
    for _, list in ipairs(SHAMAN_TOTEMS) do
      local id = list[1 + k % #list]
      if picks[spec.cardIndex[id]] == 0 then own(w, id) end
    end
  end
  local input = SHAMAN_INPUTS[w.tick]
  if input then Sim.queueInput(w, input[1], input[2], input[3]) end
  if w.draft.open == 1 then Sim.queueInput(w, "pick", 0) end
end

local function shamanRun(w, limit, each)
  while w.status == "running" and w.tick < limit do
    if each then each(w) end
    shamanStep(w)
    Sim.step(w)
  end
  return w
end

-- The ability ids a run's events show firing; each(w), if given, runs
-- before every step.
local function firedIds(w, limit, each)
  local seen = {}
  shamanRun(w, limit, function(v)
    Sim.drainEvents(v, function(kind, a, b, x, y, val)
      if kind == "shot" or kind == "arc" then seen[val] = true end
      if kind == "area" then seen[b] = true end
    end)
    if each then each(v) end
  end)
  return seen
end

return {
  options = {
    quiet = {
      -- Call of the Elements' drop puts every totem down fresh; a drop
      -- shows no event of its own (its own tests check the fresh ids).
      [3] = "the drop shows as new totems only",
    },
    -- The Chain Lightning ultimate's tree nodes act on the enemies it
    -- hits, so they need enemies that live through it.
    step = function(w)
      if w.tick == 400 then
        local ent = w.ent
        for i = 1, ent.orderN do
          local s = ent.order[i]
          if ent.alive[s] and ent.team[s] == T.Sim.World.TEAM_ENEMY then ent.hp[s], ent.maxHp[s] = 1000000, 1000000 end
        end
      end
    end,
    -- Lightning Shield answers hits on the tower: retaliation.
    support = { 324 },
    families = { "elemental", "enhancement", "restoration" },
  },
  tests = {
    { "compiles and every card has its name and face", function()
      local spec = Sim.compile(ns.Content.shaman)
      eq(spec.cardN, 44 + 16 + 4, "44 cards, then 16 tree and 4 Keep nodes")
      local text, L = cardText()
      local ids = {}
      for c = 1, 44 do
        local id = spec.cards[c].id
        ids[id] = true
        local name, face, tip = rawget(L, "CARD_" .. id), rawget(L, "CARD_" .. id .. "_FACE"), rawget(L, "CARD_" .. id .. "_TIP")
        check(type(name) == "string" and #name > 0, id .. " has a name")
        check(type(face) == "string" and #face > 0, id .. " has a face")
        if name then check(#name <= 18, ("%d: name %q is over 18 characters"):format(id, name)) end
        if face then
          check(#face <= 42, ("%d: face %q is over 42 characters"):format(id, face))
          check(face:match("^[%d%+%-]"), ("%d: face %q starts with a number or a sign"):format(id, face))
        end
        if tip then check(tip ~= name, id .. ": a tip only where the name shortens it") end
      end
      -- The Shaman's card keys live in its own locale file, the neutral
      -- cards' in the shared one.
      local neutral = {}
      for _, c in ipairs(ns.Content.shared.cards) do neutral[c.id] = true end
      for k, t in pairs(text) do
        check(t.part == "" or t.part == "_FACE" or t.part == "_TIP" or t.part == "_NOTE", k .. " is not a card key")
        if t.file == "Locales/enUS_Shaman.lua" then
          check(ids[t.id] and not neutral[t.id], k .. " names no Shaman card")
        end
        if ids[t.id] and not neutral[t.id] then eq(t.file, "Locales/enUS_Shaman.lua", k .. "'s file") end
        if neutral[t.id] then eq(t.file, "Locales/enUS.lua", k .. "'s file") end
        if t.file == "Locales/enUS.lua" then check(neutral[t.id], k .. " names no neutral card") end
      end
    end },
    { "its content hash; on the shared rules, roster and waves, its lists closed by the neutral cards and the shared buff", function()
      local Content = ns.Content
      local shared, shaman = Content.shared, Content.shaman
      eq(Sim.contentHash(shaman), SHAMAN_CONTENT_HASH, "the Shaman's content hash")
      check(shaman.rules == shared.rules, "the Shaman's rules are the shared table")
      check(shaman.enemies == shared.enemies, "the shared roster")
      check(shaman.waves == shared.waves, "the shared waves")
      check(Content.visual[shaman.tower.kind], "the tower has a look")
      -- The neutral cards and the shared buff close the Shaman's lists, the
      -- same tables.
      local nc, nb, sc, sb = #shared.cards, #shared.buffs, #shaman.cards, #shaman.buffs
      for i = 1, nc do check(shaman.cards[sc - nc + i] == shared.cards[i], "neutral card " .. i) end
      for i = 1, nb do check(shaman.buffs[sb - nb + i] == shared.buffs[i], "shared buff " .. i) end
      local seen = {}
      for _, class in ipairs(Content.classes) do seen[class] = true end
      check(seen.SHAMAN and Content.sets.SHAMAN == shaman, "the Shaman is a listed class")
    end },
    { "its locale file sets only its cards', nodes' and branches' keys", function()
      local keys = T.localeKeys()
      local file = "Locales/enUS_Shaman.lua"
      eq(#T.strayLocaleKeys("SHAMAN", ns.Content.shaman, keys, file), 0, "the Shaman's file")
    end },
    { "a tough run with every card fires every ability, the three ultimates included", function()
      local c = ns.Content.shaman
      local seen = firedIds(fxRun("SHAMANALL", 3), 3000)
      local missing = {}
      local function need(id, what)
        if not seen[id] then missing[#missing + 1] = what .. " " .. id end
      end
      for _, a in ipairs(c.tower.abilities) do
        if a ~= 3 and a ~= 4 then need(a, "kit ability") end
      end
      need(6, "ultimate")
      for _, card in ipairs(c.cards) do
        for _, a in ipairs(card.abilities or {}) do need(a, "ability of card " .. card.id) end
      end
      for _, wd in ipairs(c.wards) do
        for _, a in ipairs(wd.abilities or {}) do need(a, "ability of ward " .. wd.id) end
      end
      for _, p in ipairs(c.pets) do
        for _, a in ipairs(p.abilities or {}) do need(a, "ability of pet " .. p.id) end
      end
      check(#missing == 0, "never fired: " .. table.concat(missing, ", "))
      check(firedIds(fxRun("SHAMANFARSEER", 3), 1000)[7], "Rage of the Farseer fires")
      -- The fresh drop shows no event of its own: every totem changes id.
      local ids, fresh = {}, 0
      local cote = firedIds(fxRun("SHAMANCOTE", 3), 1000, function(v)
        for e = 1, D.ELEMENTS do
          if v.tick == 400 then ids[e] = v.elem.id[e] end
          if v.tick == 401 and v.elem.id[e] > 0 and v.elem.id[e] ~= ids[e] then fresh = fresh + 1 end
        end
      end)
      check(cote[8], "Call of the Elements fires")
      eq(fresh, D.ELEMENTS, "and drops every totem fresh")
      check(cote[4], "then bursts at its end")
    end },
    { "the kit meets no need for a totem; Mana Tide bursts every 900 ticks, twice per drop", function()
      local w = fxRun("SHAMANALL", 3)
      check(not Int.hasBit(w.spec.tower.tags, D.TAG_TOTEM), "the tower has no Totem tag")
      own(w, 421)
      local cand = expectedCandidates(w)
      check(not cand["36936:0"] and not cand["16173:0"], "no Totemic Recall or Focus without a totem")
      checkCandidates(w, "Chain Lightning alone")
      own(w, 16190)
      cand = expectedCandidates(w)
      check(cand["36936:0"] and cand["16173:0"], "a totem card meets their need")
      local bursts = {}
      while w.status == "running" and w.tick < 2000 do
        local t = w.tick
        if w.draft.open == 1 then Sim.queueInput(w, "pick", 0) end
        for _, b in ipairs(stepFor(w, "buff")) do
          if b.a == 5 and b.b == 1 then bursts[#bursts + 1] = t end
        end
      end
      eq(w.tick, 2000, "the tower stands")
      -- The totem lives 1780 ticks; its slot drops the next one at the end of
      -- tick 1800, which bursts on the tick after.
      eq(table.concat(bursts, " "), "0 900 1801", "two bursts per drop")
      own(w, 16173)
      own(w, 192058)
      eq(w.ent.lifeEnd[w.elem.slot[D.AIR]], w.tick + 600, "Capacitor's wait ignores Totemic Focus")
    end },
    { "every node's ability fires in a tough run that owns the whole tree", function()
      local function run(ult, limit, each)
        return firedIds(Sim.newRun({ seed = 3, keystone = 1, class = "SHAMANTREE", nodes = ALL_NODES, ult = ult }),
          limit, each)
      end
      -- The ultimate's hits need survivors.
      local function hardy(v)
        if v.tick == 400 then
          for i = 1, v.ent.orderN do
            local s = v.ent.order[i]
            if v.ent.alive[s] and v.ent.team[s] == World.TEAM_ENEMY then tough(v, s) end
          end
        end
      end
      local elemental = run(1, 1000, hardy)
      check(elemental[6], "Chain Lightning fires")
      check(elemental[15], "Overcharged Storm adds Overcharge")
      check(elemental[16], "Eye of the Storm adds its bolt")
      local enh = run(7, 1000)
      check(enh[7], "Rage of the Farseer fires")
      check(enh[39], "Earth's Grasp slows around the Stoneclaw")
      -- Maelstrom Rage fires its own bolt, without Maelstrom Weapon.
      local m = Sim.newRun({ seed = 3, keystone = 1, class = "SHAMANTREE", nodes = ALL_NODES, ult = 7 })
      own(m, 8232)
      local bolts = 0
      while m.status == "running" and m.tick < 1000 do
        if m.draft.open == 1 then Sim.queueInput(m, "pick", 0) end
        if m.tick == 400 then Sim.queueInput(m, "ult") end
        Sim.step(m)
        Sim.drainEvents(m, function(kind, a, b, x, y, v)
          if kind == "shot" and v == 17 then bolts = bolts + 1 end
        end)
      end
      eq(m.card.picks[m.spec.cardIndex[408498]], 0, "no Maelstrom Weapon")
      check(bolts > 0, "Maelstrom Rage fires its own bolt")
      -- Zandalar raises the ultimate: offered only to a run that has one.
      local function zandalar(h)
        local z = Sim.newRun(h)
        own(z, 421)
        z.draft.n = 1
        return Sim.Draft.valid(z, z.spec.cardIndex[24425], 0)
      end
      check(not zandalar({ seed = 3, keystone = 1, class = "SHAMAN" }), "no Zandalar without an ultimate")
      check(zandalar({ seed = 3, keystone = 1, class = "SHAMAN", nodes = 1, ult = 1 }), "Zandalar with one")
      -- Call of the Spirits bursts the totems 200 ticks after the cast, before
      -- the ultimate's end (400 ticks, +30% from 24425). Nature's Swiftness
      -- drops every totem fresh and readies Fire Nova as each wave starts.
      -- Waves cleared early start sooner, so the checks follow each wave's
      -- start: every totem fresh on it, and Fire Nova, held back between
      -- starts, ready on it.
      local function resto(nodes)
        local bursts, ids, nova = {}, {}, {}
        local starts, drops, wave = 0, 0, 0
        local w = Sim.newRun({ seed = 3, keystone = 1, class = "SHAMANTREE", nodes = nodes, ult = 12 })
        shamanRun(w, 1300, function(v)
          local t = v.tick - 1
          Sim.drainEvents(v, function(kind, a, b)
            if kind == "area" and b == 4 and bursts[#bursts] ~= t then bursts[#bursts + 1] = t end
          end)
          local fresh = true
          for e = 1, D.ELEMENTS do
            if v.elem.id[e] == 0 or v.elem.id[e] == ids[e] then fresh = false end
            ids[e] = v.elem.id[e]
          end
          local fn = ownedRow(v, 32, v.towerSlot)
          if v.wave ~= wave then
            wave = v.wave
            starts = starts + 1
            if fresh then drops = drops + 1 end
            if wave > 1 then nova[#nova + 1] = v.abl.acc[fn] < 100000000 and "ready" or "waits" end
          end
          v.abl.acc[fn] = 1000000000
        end)
        return table.concat(bursts, " "), drops, starts, table.concat(nova, " ")
      end
      local function times(word, n)
        local t = {}
        for i = 1, n do t[i] = word end
        return table.concat(t, " ")
      end
      local b, drops, starts, n = resto(ALL_NODES)
      eq(b, "600 920", "Call of the Spirits, then the ultimate's end")
      check(starts >= 5, "waves started: " .. starts)
      eq(drops, starts, "a fresh drop as each wave starts")
      eq(n, times("ready", starts - 1), "Fire Nova ready as each wave starts")
      b, drops, starts, n = resto(nodeBits(12, 13))
      eq(b, "920", "the ultimate's end alone")
      eq(drops, 1, "the totems drop at the start alone")
      eq(n, times("waits", starts - 1), "Fire Nova waits for its cooldown")
    end },
  },
}
