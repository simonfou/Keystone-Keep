-- The Shaman's tests: options for the generic class tests, and its own
-- tests: its content hash, cards, kit, base attacks, tree, locale file and
-- page as the Shaman's. See docs/classes.md and docs/classes/shaman.md.

local T = ...
local ns, Sim, D = T.ns, T.Sim, T.D
local Int, World, Abil, Buff = Sim.Int, Sim.World, Sim.Abil, Sim.Buff
local eq, check, deepCopy, own, stepFor = T.eq, T.check, T.deepCopy, T.own, T.stepFor
local ownedRow, cardText = T.ownedRow, T.cardText
local expectedCandidates, checkCandidates = T.expectedCandidates, T.checkCandidates

local SUB, BP = World.SUB, D.BP

-- The Shaman's content hash. Update only with a deliberate change to the
-- Shaman's or the shared content.
local SHAMAN_CONTENT_HASH = 3857472646976240

-- Ids the tests read, from Content/Shaman.lua.
local LIGHTNING_BOLT, EARTH_SHOCK, IMBUE_HOLD, CHAIN_LIGHTNING = 1, 2, 9, 10
local WEAPON_SWING, STORMSTRIKE, MAELSTROM_BOLT, SEARING, FIRE_NOVA, RECALL_NOVA = 20, 21, 24, 30, 32, 35
local CAPACITOR, MANA_TIDE, MASTERY = 34, 37, 14
local FROST_SHOCK, FLAME_SHOCK, LAVA_BURST, RAGE_BOLT, ULT_CHAIN = 13, 11, 12, 17, 6
local LAVA_LASH, SHIELD_ZAP, FERAL_SPIRIT, FLAMETONGUE, MAGMA, EARTHBIND, EARTHBOUND_ROOT = 22, 23, 25, 27, 31, 33, 36
local STONECLAW, STONECLAW_TAUNT, GRASP_SLOW, WOLF_BITE, EYE_BOLT, COTE_BURST = 5, 38, 39, 26, 16, 4
local FLAME_DOT, STORM_MARK = 1, 3
local FARSEER_BUFF, COTE_BUFF = 1, 2
local MAELSTROM, ORBS = 1, 2
local W_FLAMETONGUE, W_STRENGTH, W_SPRING, P_WOLF = 103, 105, 106, 201
local C_STRENGTH, C_FLAMETONGUE, C_STORMSTRIKE, C_LAVA_LASH, C_SHIELD = 8075, 8227, 17364, 60103, 324
local ENHANCEMENT = 2
local FLURRY_BUFF, MASTERY_BUFF, TIDE_BUFF, IMBUE = 3, 4, 5, 7
local W_CAPACITOR, W_STONECLAW = 108, 109
local C_LB, C_NOVA, C_CHAIN, C_WINDFURY, C_SEARING = 403, 408341, 421, 8232, 3599
local C_MAELSTROM, C_RECALL, C_TIDE, C_CAPACITOR, C_MASTERY = 408498, 36936, 16190, 192058, 16166
local C_SURGE, C_FLURRY, C_RESET, C_FROST = 77756, 16256, 1223031, 8056
-- Roster enemies (Content/Roster.lua), by index: the forager, the
-- hunter (a spear from 58), the banshee (a bolt from 50) and Rattlegore
-- (an elite with Armor 100, no cast).
local SWARMER, HUNTER, CASTER, ELITE = 1, 3, 9, 13

-- The tree bits of the given node ids, and of all sixteen.
local function nodeBits(...)
  local v = 0
  for _, id in ipairs({ ... }) do v = v + 2 ^ (id - 1) end
  return v
end
local ALL_NODES = 2 ^ 16 - 1

local function find(list, id)
  for _, e in ipairs(list) do
    if e.id == id then return e end
  end
  error("no entry " .. id)
end

local function fxRun(class, seed)
  return Sim.newRun({ seed = seed or 7, keystone = 1, class = class })
end

local function tough(w, s)
  w.ent.hp[s], w.ent.maxHp[s] = 1000000, 1000000
  return s
end

-- Whether row r stands: its owner lives.
local function stands(w, r)
  local o = w.abl.owner[r]
  return w.abl.state[r] ~= 0 and w.ent.alive[o] and w.ent.id[o] == w.abl.ownerId[r]
end

-- The standing row of ability id, or 0.
local function rowOf(w, id)
  local a = w.spec.abilityIndex[id]
  for r = 1, w.abl.n do
    if w.abl.spec[r] == a and stands(w, r) then return r end
  end
  return 0
end

-- The weapon imbue let go for 3 s of every 15 s: the hold waits and the
-- buff ends, so Lightning Bolt fires in a run that owns Windfury Weapon.
local function releaseImbue(w)
  local phase = w.tick % 300
  if phase >= 200 and phase < 260 then
    local r = rowOf(w, IMBUE_HOLD)
    if r > 0 then w.abl.acc[r] = 10 * BP end
    local b = w.spec.buffIndex[IMBUE]
    for k = 1, World.BUF_MAX do
      if w.buf.state[k] ~= 0 and w.buf.spec[k] == b and w.buf.endAt[k] > w.tick then w.buf.endAt[k] = w.tick end
    end
  end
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

-- The Shaman on the roster, on a tower that does not fall and never
-- crits, with one swarmer due at tick at plus 90000 (no wave starts before
-- at); without Windfury's extra swings (and Elemental Weapons, which
-- raises their chance) when calm is given.
local function set(at, calm)
  local c = deepCopy(ns.Content.sets.SHAMAN)
  c.rules.rareDraft, c.rules.pointsPerLevel = nil, nil
  c.tower.hp = 2000000
  c.tower.mods = { { stat = D.M_CRIT, value = -10000 } }
  c.waves = { { at = at, groups = { { enemy = c.enemies[SWARMER].kind, count = 1, every = 1, delay = 90000 } } } }
  if calm then
    find(c.cards, C_WINDFURY).triggers = nil
    for i, card in ipairs(c.cards) do
      if card.id == 16266 then table.remove(c.cards, i) break end
    end
  end
  return c
end
ns.Content.sets.SHAMAN_AIM = set(100000)
ns.Content.sets.SHAMAN_CALM = set(100000, true)
ns.Content.sets.SHAMAN_WAVE = set(30)

-- The Shaman with a tougher tower, twice its health, for the Enhancement
-- feel gate (options.feelSets): on the shipped tower the family picker's
-- runs end near wave 11, before the crowded waves the melee limits
-- describe; on this one they go on to wave 18 on average.
local function feelSet()
  local c = deepCopy(ns.Content.sets.SHAMAN)
  c.tower.hp = 2 * c.tower.hp
  return c
end
ns.Content.sets.SHAMAN_FEEL = feelSet()

-- A run of set (SHAMAN_AIM by default) with cards owned in order.
local function run(cards, class)
  local w = Sim.newRun({ seed = 7, keystone = 1, class = class or "SHAMAN_AIM" })
  for _, id in ipairs(cards or {}) do own(w, id) end
  return w
end

-- A run of the Shaman as it ships, with cards owned in order: its draft
-- streams are the roster's, for the draft tests.
local function draftRun(cards)
  local w = Sim.newRun({ seed = 3, keystone = 1, class = "SHAMAN" })
  for _, id in ipairs(cards) do own(w, id) end
  return w
end

-- Parks a still enemy of roster enemy e at dist arena units from the
-- tower, at angle a (0 by default), with health hp (1000000 by default).
local function park(w, e, dist, a, hp)
  local s = World.spawnEnemy(w, e, a or 0, dist * SUB)
  local ent = w.ent
  ent.speed[s] = 0
  ent.hp[s], ent.maxHp[s] = hp or 1000000, hp or 1000000
  w.grid.stale = true
  return s
end

-- Parks a still enemy of roster enemy e at x, y arena units from the
-- tower.
local function parkAt(w, e, x, y)
  local s = park(w, e, 0)
  w.ent.x[s], w.ent.y[s] = x * SUB, y * SUB
  w.grid.stale = true
  return s
end

-- Fires the row of ability id by hand, at slot tgt (0: its selector).
-- Returns whether it fired, its first target, and the hits that followed
-- (its own and its triggers'): by enemy slot, their damage; then their
-- count.
local function fire(w, id, tgt)
  Sim.drainEvents(w, function() end)
  local fired, first = Abil.fireAt(w, rowOf(w, id), tgt or 0, BP, 0, 0)
  local byId, n = {}, 0
  local tower = w.ent.id[w.towerSlot]
  Sim.drainEvents(w, function(kind, a, b, x, y, v)
    if kind == "hit" and b ~= tower then
      byId[b] = (byId[b] or 0) + math.floor(v / 2)
      n = n + 1
    end
  end)
  local on = {}
  for s = 1, w.ent.count do
    if w.ent.team[s] == World.TEAM_ENEMY and byId[w.ent.id[s]] then on[s] = byId[w.ent.id[s]] end
  end
  return fired, first, on, n
end

-- Steps w ticks times and counts the firings (shots and areas) by ability
-- id, and by ability id the enemy ids its hits landed on.
local function watch(w, ticks)
  local fired, on = {}, {}
  local tower = w.ent.id[w.towerSlot]
  for _ = 1, ticks do
    if w.draft.open == 1 then Sim.queueInput(w, "pick", 0) end
    Sim.step(w)
    local last
    Sim.drainEvents(w, function(kind, a, b, x, y, v)
      local id
      if kind == "shot" then id = v end
      if kind == "area" then id = b end
      if id then
        last = id
        fired[id] = (fired[id] or 0) + 1
      elseif kind == "hit" and b ~= tower and last then
        on[last] = on[last] or {}
        on[last][b] = true
      end
    end)
  end
  return fired, on
end

local U = 90
-- What a hit of power bp deals at rank 1 against no Armor.
local function hit(power) return math.floor(U * power / BP) end
local function n0(v) return ("%.0f"):format(math.floor(v)) end
local function pct(bp) return n0(bp / 100) end
local function sec(t) return t % 20 == 0 and n0(t / 20) or ("%.1f"):format(t / 20) end

-- By element: Earthbind and Strength; Searing, Magma and Flametongue; Mana
-- Spring and Mana Tide; Capacitor.
local SHAMAN_TOTEMS = { { 2484, 8075 }, { 3599, 8190, 8227 }, { 5675, 16190 }, { 192058 } }
local SHAMAN_INPUTS = { [400] = { "ult" }, [500] = { "place", 20 * 256, 30 * 256 }, [1700] = { "place", -30 * 256, 0 } }
-- The generic tough runs' ultimate tick (options inputs): the tough
-- waves' elite comes at 1200 and their casters at 1500.
local ULT_AT = 1200

-- Before tick t's step: the cards, the totems and inputs due, Skip on a
-- draft, and the imbue let go now and then.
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
  releaseImbue(w)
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
    -- The ultimates go as the tough waves' elite comes, at tick 1200: the
    -- Maelstrom bolts strike casters mid-cast and elites alone, and
    -- Maelstrom Rage builds only while Rage of the Farseer is up.
    inputs = { [ULT_AT] = { "ult" }, [500] = { "place", 20 * 256, 30 * 256 }, [1700] = { "place", -30 * 256, 0 } },
    -- The tough runs own every card, Windfury Weapon included, so the
    -- imbue keeps Lightning Bolt back: for 3 s of every 15 s it is let
    -- go. The Chain Lightning ultimate's tree nodes act on the enemies it
    -- hits, so they need enemies that live through it.
    step = function(w)
      releaseImbue(w)
      if w.tick == ULT_AT then
        local ent = w.ent
        for i = 1, ent.orderN do
          local s = ent.order[i]
          if ent.alive[s] and ent.team[s] == T.Sim.World.TEAM_ENEMY then ent.hp[s], ent.maxHp[s] = 1000000, 1000000 end
        end
      end
    end,
    -- Elemental kills from range with Lightning Bolt and Chain Lightning
    -- but clears its ring with Fire Nova, and Chain Lightning's jumps run
    -- through the ring, so most of its kills fall within 28: its
    -- far-death limit sits under its measured share. Enhancement fights
    -- in contact; its swing and Fire Nova clear the ring, so fewer enemies
    -- stand than the melee role's mean of 25 and its crowd share is close
    -- to the role's 40%. Restoration's totems fight from the tower and
    -- its Searing Totem reaches 50, which neither role's limits describe:
    -- it has no gate.
    feel = {
      [1] = { role = "ranged", farDeaths = 20 },
      [2] = { role = "melee", aliveMean = 19, crowdTicks = 35 },
    },
    -- Enhancement's gate plays the tougher tower above, so that its runs
    -- reach the waves its limits are about.
    feelSets = { [2] = "SHAMAN_FEEL" },
    -- Lightning Shield answers hits on the tower: retaliation.
    support = { 324 },
    families = { "elemental", "enhancement", "restoration" },
    -- The balance gate's floor for the Searing Totem opener (G3) is 15%:
    -- it opens the build the other two openers also reach, with a weaker
    -- first card, and wins about one run in five where they win two.
    gate = { floors = { [3] = 15 } },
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
    { "its content hash; on the roster with its rules and waves, its lists closed by the neutral cards and the shared buff", function()
      local Content = ns.Content
      local shared, shaman, roster = Content.shared, Content.shaman, Content.roster
      eq(Sim.contentHash(shaman), SHAMAN_CONTENT_HASH, "the Shaman's content hash")
      check(shaman.rules == roster.rules, "the roster's rules")
      check(shaman.enemies == roster.enemies, "the roster's enemies")
      check(shaman.waves == roster.waves, "the roster's waves")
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

    { "the kit: a mail tower of 1556 health and Armor 50, Lightning Bolt, Earth Shock and Fire Nova, three spell slots", function()
      local c = ns.Content.sets.SHAMAN
      eq(c.tower.hp, 1556, "1556 health")
      eq(c.tower.armor, 50, "Armor 50")
      eq(c.tower.spellSlots, 3, "three spell slots")
      eq(table.concat(c.tower.abilities, " "), "1 2 32 3 4", "Lightning Bolt first, Earth Shock, Fire Nova, the drop parts")
      local lb, nova = find(c.abilities, LIGHTNING_BOLT), find(c.abilities, FIRE_NOVA)
      eq(lb.range, 60, "Lightning Bolt reaches 60")
      eq(lb.cd, 30, "every 1.5 s")
      eq(lb.noBuff, IMBUE, "and waits while the weapon is imbued")
      -- The ring clear comes every 3 to 9 s.
      eq(nova.radius, 20, "Fire Nova within 20")
      check(nova.cd >= 60 and nova.cd <= 180, "Fire Nova every 3 to 9 s: " .. nova.cd)
      eq(find(c.cards, C_NOVA).kit, 1, "Fire Nova's card is a kit card")
      eq(find(c.cards, C_LB).kit, 1, "so is Lightning Bolt's")
      local w = run()
      check(rowOf(w, LIGHTNING_BOLT) > 0 and rowOf(w, FIRE_NOVA) > 0 and rowOf(w, EARTH_SHOCK) > 0, "rows from the start")
    end },

    { "the base attack per family: Lightning Bolt for Elemental and Restoration, the swing with Windfury Weapon", function()
      local BASE = { [C_CHAIN] = LIGHTNING_BOLT, [C_WINDFURY] = WEAPON_SWING, [C_SEARING] = LIGHTNING_BOLT }
      for _, starter in ipairs({ C_CHAIN, C_WINDFURY, C_SEARING }) do
        local w = run({ starter }, "SHAMAN_WAVE")
        local s = park(w, SWARMER, 15)
        local fired, on = watch(w, 100)
        local base = BASE[starter]
        check((fired[base] or 0) >= 2, starter .. ": its base attack " .. base .. " fires: " .. (fired[base] or 0))
        for _, other in ipairs({ LIGHTNING_BOLT, WEAPON_SWING }) do
          if other ~= base then eq(fired[other] or 0, 0, starter .. ": no " .. other) end
        end
        check((on[base] or {})[w.ent.id[s]], starter .. ": on the enemy in reach")
      end
      -- The imbue comes on with the first enemy and holds for the run.
      local w = run({ C_WINDFURY }, "SHAMAN_WAVE")
      park(w, SWARMER, 15)
      watch(w, 5)
      check(Buff.up(w, w.spec.buffIndex[IMBUE]), "the weapon imbued")
      eq(find(ns.Content.sets.SHAMAN.buffs, IMBUE).duration, 1000000, "for the whole run")
    end },

    { "with nothing within 20, an Enhancement tower waits; Lightning Bolt reaches what it cannot", function()
      local w = run({ C_WINDFURY }, "SHAMAN_WAVE")
      park(w, SWARMER, 40)
      park(w, ELITE, 45, 2)
      local fired = watch(w, 200)
      local any = {}
      for id, k in pairs(fired) do
        if id ~= IMBUE_HOLD then any[#any + 1] = id .. "x" .. k end
      end
      eq(table.concat(any, " "), "", "nothing fires")
      eq(fired[IMBUE_HOLD], 1, "but the imbue, once")
      w = run({ C_CHAIN }, "SHAMAN_WAVE")
      park(w, SWARMER, 40)
      fired = watch(w, 200)
      check((fired[LIGHTNING_BOLT] or 0) >= 5, "Elemental's Lightning Bolt at 40: " .. (fired[LIGHTNING_BOLT] or 0))
      -- A caster mid-cast is the reason to reach out: Earth Shock stops it.
      w = run({ C_WINDFURY }, "SHAMAN_WAVE")
      local s = park(w, CASTER, 50)
      w.ent.castEnd[s] = w.tick + 30
      local ok, first = fire(w, EARTH_SHOCK)
      check(ok and first == s, "Earth Shock at the caster")
    end },

    { "the swing: 144% at the nearest within 20 every 2.5 s, half on the 5 nearest its target within 12", function()
      local c = ns.Content.sets.SHAMAN
      local sw = find(c.abilities, WEAPON_SWING)
      eq(sw.rankOf, LIGHTNING_BOLT, "at Lightning Bolt's rank")
      eq(sw.cd, 50, "every 2.5 s")
      eq(find(c.cards, C_WINDFURY).maxRank, 1, "Windfury Weapon has no Rank cards")
      local w = run({ C_WINDFURY }, "SHAMAN_CALM")
      local target = parkAt(w, SWARMER, 15, 0)
      local others = {
        parkAt(w, SWARMER, 22, 0), parkAt(w, SWARMER, 15, 8), parkAt(w, SWARMER, 15, -8),
        parkAt(w, SWARMER, 25, 3), parkAt(w, SWARMER, 18, 10), parkAt(w, SWARMER, 20, -9),
      }
      park(w, SWARMER, 45, 2)
      local ok, first, on, n = fire(w, WEAPON_SWING)
      check(ok and first == target, "the nearest")
      eq(on[target], hit(14400), "144%")
      eq(n, 6, "the target and 5 more")
      local split = 0
      for _, s in ipairs(others) do
        if on[s] then
          eq(on[s], math.floor(hit(14400) * 5000 / BP), "half")
          split = split + 1
        end
      end
      eq(split, 5, "5 of the 6 within 12")
      -- Lightning Bolt's Rank cards raise it: the rank-1 hit, floored, then
      -- +35% a rank, floored.
      w = run({ C_WINDFURY }, "SHAMAN_CALM")
      for r = 2, 4 do own(w, C_LB, r) end
      target = park(w, SWARMER, 15)
      ok, first, on = fire(w, WEAPON_SWING)
      eq(on[target], math.floor(hit(14400) * (BP + 3 * 3500) / BP), "at rank IV")
    end },

    { "Windfury rolls once a swing, Maelstrom stacks once a tick, however many its splash hits", function()
      local c = ns.Content.sets.SHAMAN
      eq(find(c.cards, C_WINDFURY).triggers[1].icd, 1, "Windfury")
      eq(find(c.cards, C_MAELSTROM).triggers[1].icd, 1, "Maelstrom Weapon")
      eq(find(c.tree, 11).triggers[1].icd, 1, "Maelstrom Rage")
    end },

    { "every MELEE-tagged attack reaches 28 or less", function()
      local melee = 0
      for _, a in ipairs(ns.Content.sets.SHAMAN.abilities) do
        if (a.tags or 0) % (2 * D.TAG_MELEE) >= D.TAG_MELEE and (a.act == D.ACT_STRIKE or a.act == D.ACT_AREA) then
          melee = melee + 1
          local reach = a.act == D.ACT_STRIKE and a.range or a.radius
          check(reach and reach <= 28, a.id .. ": MELEE reaches " .. tostring(reach))
        end
      end
      check(melee >= 4, "the MELEE attacks: " .. melee)
    end },

    { "Earth Shock: the casting enemy within 60, which covers every cast the roster starts on its way in", function()
      local c = ns.Content.sets.SHAMAN
      local es = find(c.abilities, EARTH_SHOCK)
      eq(es.range, 60, "within 60")
      for _, e in ipairs(c.enemies) do
        if (e.castKind or 0) ~= 0 then
          check((e.castFrom or 0) <= es.range, "kind " .. e.kind .. " casts from " .. tostring(e.castFrom))
        end
      end
      local w = run()
      local s = park(w, HUNTER, 58)
      check(not fire(w, EARTH_SHOCK), "no cast, no shock")
      w.ent.castEnd[s] = w.tick + 30
      local ok, first = fire(w, EARTH_SHOCK)
      check(ok and first == s, "at the hunter at 58")
      eq(w.ent.castEnd[s], 0, "its cast stopped")
      eq(es.lockTicks, 40, "the caster locked out 2 s")
      eq(es.power, 10800, "then a 108% hit")
    end },

    { "the Maelstrom bolts strike a caster mid-cast within 60, else an elite or a boss, and nothing else", function()
      local c = ns.Content.sets.SHAMAN
      for _, id in ipairs({ MAELSTROM_BOLT, RAGE_BOLT }) do
        local a = find(c.abilities, id)
        eq(a.range, 60, id .. ": within 60")
        eq(a.minRange or 0, 0, id .. ": from the tower out")
        local stages = {}
        for k, st in ipairs(a.sel) do
          stages[k] = st.filter .. "/" .. (st.param or 0) .. "/" .. st.score .. "/" .. (st.nomark or 0)
        end
        eq(table.concat(stages, " "), D.F_MARK .. "/" .. D.MARK_CASTING .. "/" .. D.S_NEAREST .. "/0 " .. D.F_ELITE .. "/0/"
          .. D.S_NEAREST .. "/0", id .. ": a caster mid-cast, then an elite or a boss, nearest first")
      end
      eq(find(c.counters, MAELSTROM).cap, 3, "Maelstrom fires at 3")
      -- In play: plain walkers near and far give it nothing to strike.
      local w = run({ C_WINDFURY, C_MAELSTROM })
      park(w, SWARMER, 15)
      park(w, SWARMER, 40, 2)
      check(not fire(w, MAELSTROM_BOLT), "no bolt at plain walkers")
      local caster = park(w, CASTER, 50, 4)
      check(not fire(w, MAELSTROM_BOLT), "nor at a caster that does not cast")
      w.ent.castEnd[caster] = w.tick + 30
      local ok, first = fire(w, MAELSTROM_BOLT)
      check(ok and first == caster, "at the caster mid-cast at 50")
      w = run({ C_WINDFURY, C_MAELSTROM })
      local near = park(w, CASTER, 12)
      w.ent.castEnd[near] = w.tick + 30
      ok, first = fire(w, MAELSTROM_BOLT)
      check(ok and first == near, "at a caster mid-cast at 12")
      w = run({ C_WINDFURY, C_MAELSTROM })
      park(w, SWARMER, 15)
      local elite = park(w, ELITE, 45, 2)
      ok, first = fire(w, MAELSTROM_BOLT)
      check(ok and first == elite, "at the elite at 45")
    end },

    { "in Enhancement runs every Maelstrom bolt that lands beyond 28 lands on a caster mid-cast, an elite or a boss", function()
      local names = T.classFile("SHAMAN").options.families
      local bolts, far, plain = 0, 0, {}
      -- Twelve seeds: Enhancement runs end near wave 11, and a run that
      -- drafts no Maelstrom Weapon fires no bolt.
      for i = 1, 12 do
        local seed = 1000 + 7919 * i
        local w = Sim.newRun({ seed = seed, keystone = 1, class = "SHAMAN" })
        local picker = T.Balance.makePicker("family2", names)
        local state = { r = 1 + seed % 2147483646 }
        local ult = false
        local ent = w.ent
        while w.status == "running" and w.tick < T.Balance.LIMIT do
          if w.draft.open == 1 then
            Sim.queueInput(w, "pick", picker(w, state))
          elseif not ult and w.cache.bossN > 0 then
            ult = Sim.queueInput(w, "ult")
          end
          -- The reasons on the board as the tick starts: a cast bar, an
          -- elite's or a boss's frame.
          local why = {}
          for k = 1, ent.orderN do
            local e = ent.order[k]
            if ent.alive[e] and ent.team[e] == World.TEAM_ENEMY
              and (ent.castEnd[e] > 0 or ent.flags[e] % 4 > 0) then why[ent.id[e]] = true end
          end
          Sim.step(w)
          local aimed = {}
          Sim.drainEvents(w, function(kind, a, b, x, y, v)
            if kind == "castStart" then why[a] = true end
            if kind == "shot" and (v == MAELSTROM_BOLT or v == RAGE_BOLT) then
              aimed[b] = true
              bolts = bolts + 1
            elseif kind == "hit" and aimed[b] then
              aimed[b] = nil
              if x * x + y * y > (28 * SUB) ^ 2 then
                far = far + 1
                if not why[b] then
                  plain[#plain + 1] = ("seed %d tick %d at %.1f"):format(seed, w.tick, math.sqrt(x * x + y * y) / SUB)
                end
              end
            end
          end)
        end
      end
      check(bolts >= 20 and far >= 5, ("bolts %d, beyond 28 %d"):format(bolts, far))
      eq(table.concat(plain, "; "), "", "bolts beyond 28 on a plain walker")
    end },

    -- A summoner casts where it stands: the summons it starts beyond
    -- Earth Shock's reach start beyond the reach Elemental Reach gives it
    -- too, so the node adds no summon to what Earth Shock stops.
    { "in every family's runs no summon starts between Earth Shock's reach with Elemental Reach and without it", function()
      local c = ns.Content.sets.SHAMAN
      local names = T.classFile("SHAMAN").options.families
      local es, reach = find(c.abilities, EARTH_SHOCK), find(c.tree, 4).mods[1]
      local near, far = es.range * SUB, (es.range + reach.value) * SUB
      local inside, beyond, between = 0, 0, {}
      -- Three seeds a family (i = family, family + 3, family + 6): the
      -- family pickers' runs end near wave 11.
      for k = 0, 8 do
        local family = 1 + k % 3
        local seed = 1000 + 7919 * (family + 3 * math.floor(k / 3))
        local w = Sim.newRun({ seed = seed, keystone = 1, class = "SHAMAN" })
        local picker = T.Balance.makePicker("family" .. family, names)
        local state = { r = 1 + seed % 2147483646 }
        while w.status == "running" and w.tick < T.Balance.LIMIT do
          if w.draft.open == 1 then Sim.queueInput(w, "pick", picker(w, state)) end
          Sim.step(w)
          Sim.drainEvents(w, function(kind, a, b, x, y)
            if kind == "castStart" and b == D.CAST_SUMMON then
              local d2 = x * x + y * y
              if d2 <= near * near then
                inside = inside + 1
              elseif d2 > far * far then
                beyond = beyond + 1
              else
                between[#between + 1] = ("family %d tick %d at %.1f"):format(family, w.tick, math.sqrt(d2) / SUB)
              end
            end
          end)
        end
      end
      check(inside >= 10 and beyond >= 10, ("summons within %d: %d, beyond %d: %d"):format(es.range, inside,
        es.range + reach.value, beyond))
      eq(table.concat(between, "; "), "", "summons started between " .. es.range .. " and " .. (es.range + reach.value))
    end },

    { "Windfury Weapon shuts out the other starters and every other family's card that strikes past the swing", function()
      local c = ns.Content.sets.SHAMAN
      local wf = find(c.cards, C_WINDFURY)
      eq(table.concat(wf.excludes, " "), "421 8050 408490 8056 16578 3599 192058 16189", "the list")
      local out = {}
      for _, id in ipairs(wf.excludes) do out[id] = true end
      for _, card in ipairs(c.cards) do
        if card.starter == 1 and card.id ~= C_WINDFURY then check(out[card.id], card.id .. ": a starter it shuts out") end
      end
      -- What a Windfury tower may still own of another family strikes
      -- within 28, widens no area or range, and raises more than the
      -- Lightning casts the imbue holds back.
      local abil, wards, neutral = {}, {}, {}
      for _, a in ipairs(c.abilities) do abil[a.id] = a end
      for _, wd in ipairs(c.wards) do wards[wd.id] = wd end
      for _, nc in ipairs(ns.Content.shared.cards) do neutral[nc] = true end
      local kept = 0
      for _, card in ipairs(c.cards) do
        if not neutral[card] and card.family ~= ENHANCEMENT and not out[card.id] and card.kit ~= 1 then
          kept = kept + 1
          local list = {}
          for _, a in ipairs(card.abilities or {}) do list[#list + 1] = a end
          for _, a in ipairs(card.ward and wards[card.ward].abilities or {}) do list[#list + 1] = a end
          for _, id in ipairs(list) do
            local a = abil[id]
            if (a.power or 0) > 0 then
              local reach = a.act == D.ACT_AREA and a.radius or a.range
              check(reach <= 28, ("%d: ability %d reaches %d"):format(card.id, id, reach))
            end
          end
          for _, m in ipairs(card.mods or {}) do
            check(m.stat ~= D.M_RADIUS and m.stat ~= D.M_RANGE and m.stat ~= D.M_RANGE_BP, card.id .. ": widens")
            check(m.tag ~= D.TAG_LIGHTNING, card.id .. ": raises Lightning casts")
          end
        end
      end
      eq(kept, 12, "the other families' cards a Windfury tower may own")
      -- In the draft, both ways.
      local w = draftRun({ C_WINDFURY })
      local cand = expectedCandidates(w)
      for id in pairs(out) do check(not cand[id .. ":0"], id .. " offered to a Windfury tower") end
      checkCandidates(w, "Windfury Weapon")
      for _, id in ipairs({ C_CHAIN, C_SEARING }) do
        w = draftRun({ id })
        check(not expectedCandidates(w)[C_WINDFURY .. ":0"], "no Windfury Weapon beside " .. id)
      end
    end },

    { "Stormstrike Reset needs the Windfury swing and Stormstrike: a run on another starter is never offered it", function()
      local c = ns.Content.sets.SHAMAN
      local reset = find(c.cards, C_RESET)
      eq(reset.needs, D.TAG_SWING, "needs the swing")
      eq(reset.needsCard, C_STORMSTRIKE, "needs Stormstrike")
      -- Its triggers hear the swing alone, and Windfury Weapon is the
      -- only card that brings a swing.
      for _, g in ipairs(reset.triggers) do eq(g.ability, WEAPON_SWING, "a trigger on the swing") end
      local spec = Sim.newRun({ seed = 3, keystone = 1, class = "SHAMAN" }).spec
      check(not Sim.Int.hasBit(spec.tower.tags, D.TAG_SWING), "the kit has no swing")
      for i = 1, spec.cardN do
        local card = spec.cards[i]
        eq(Sim.Int.hasBit(card.tags, D.TAG_SWING), card.id == C_WINDFURY, card.id .. " brings a swing")
      end
      for i = 1, spec.abilityN do
        local a = spec.abilities[i]
        eq(Sim.Int.hasBit(a.tags, D.TAG_SWING), a.id == WEAPON_SWING, "ability " .. a.id .. " is a swing")
      end
      -- With the whole tree owned, node 10 included, at keystone 9 whose
      -- cap holds it, beside each starter.
      local at = T.Balance.loadoutAt(Sim, "SHAMAN", { nodes = ALL_NODES, ult = 1 }, 9)
      local function with(cards)
        local w = Sim.newRun({ seed = 3, keystone = 9, class = "SHAMAN", nodes = at.nodes, ult = at.ult, keep = at.keep })
        for _, id in ipairs(cards) do own(w, id) end
        return w
      end
      for _, starter in ipairs({ C_CHAIN, C_SEARING }) do
        local w = with({ starter, C_STORMSTRIKE })
        check(not expectedCandidates(w)[C_RESET .. ":0"], "not offered beside " .. starter .. " and Stormstrike")
        checkCandidates(w, starter .. " and Stormstrike")
      end
      local w = with({ C_WINDFURY })
      check(not expectedCandidates(w)[C_RESET .. ":0"], "not offered without Stormstrike")
      checkCandidates(w, "Windfury Weapon")
      w = with({ C_WINDFURY, C_STORMSTRIKE })
      check(expectedCandidates(w)[C_RESET .. ":0"], "offered beside Windfury Weapon and Stormstrike")
      checkCandidates(w, "Windfury Weapon and Stormstrike")
      -- Without the node, not even there.
      w = draftRun({ C_WINDFURY, C_STORMSTRIKE })
      check(not expectedCandidates(w)[C_RESET .. ":0"], "not offered without its node")
    end },

    { "Strength of Earth and Flametongue Totem need a melee attack; Flametongue follows the tower's melee hits", function()
      local c = ns.Content.sets.SHAMAN
      for _, id in ipairs({ C_STRENGTH, C_FLAMETONGUE }) do
        eq(find(c.cards, id).needs, D.TAG_MELEE, id .. " needs a melee attack")
      end
      local w = draftRun({ C_CHAIN })
      local cand = expectedCandidates(w)
      check(not cand[C_STRENGTH .. ":0"] and not cand[C_FLAMETONGUE .. ":0"], "not offered to Elemental")
      checkCandidates(w, "Chain Lightning")
      w = draftRun({ C_WINDFURY })
      cand = expectedCandidates(w)
      check(cand[C_STRENGTH .. ":0"] and cand[C_FLAMETONGUE .. ":0"], "offered with the swing")
      -- One trigger per melee strike of the tower, none on a tag a wolf's
      -- bite carries.
      local strikes = {}
      for _, a in ipairs(c.abilities) do
        if Int.hasBit(a.tags or 0, D.TAG_MELEE) and not Int.hasBit(a.tags or 0, D.TAG_PET) then
          strikes[#strikes + 1] = a.id
        end
      end
      local heard = {}
      for _, t in ipairs(find(c.wards, W_FLAMETONGUE).triggers) do
        eq(t.tag, nil, "no tag filter")
        eq(t.on .. " " .. t.effect .. " " .. t.a, D.ON_HIT .. " " .. D.EFF_EXTRA .. " " .. FLAMETONGUE, "a Flametongue hit")
        heard[#heard + 1] = t.ability
      end
      eq(table.concat(heard, " "), table.concat(strikes, " "), "the swing, Stormstrike and Lava Lash")
      eq(table.concat(strikes, " "), WEAPON_SWING .. " " .. STORMSTRIKE .. " " .. LAVA_LASH, "the tower's melee strikes")
    end },

    { "Fire Nova: 72% within 20 of the tower every 9 s, the ring clear", function()
      local w = run()
      local near = park(w, SWARMER, 15)
      local far = park(w, SWARMER, 25, 2)
      local ok, _, on = fire(w, FIRE_NOVA)
      check(ok, "it fires")
      eq(on[near], hit(7200), "72% within 20")
      check(not on[far], "nothing at 25")
      -- From the first wave on, every family has it.
      for _, starter in ipairs({ C_CHAIN, C_WINDFURY, C_SEARING }) do
        w = run({ starter }, "SHAMAN_WAVE")
        park(w, SWARMER, 12)
        local fired = watch(w, 400)
        check((fired[FIRE_NOVA] or 0) >= 2, starter .. ": Fire Nova " .. (fired[FIRE_NOVA] or 0))
      end
    end },

    -- The ring clears kill the first wave's bodies in one rank-1 hit,
    -- Armor included, so that one pass of each clears a wave-1 pack: Fire
    -- Nova (every family), the swing's cleave (Enhancement) and Chain
    -- Lightning's jumps (Elemental). A sturdy enemy parked at 10 takes the
    -- swing and the chain's first hit; a forager or a skeleton at wave 1's
    -- scale stands at 15 beside it, one body a run, so that each takes
    -- the cleave or the chain's first jump. The page states the hits.
    { "each ring clear kills a wave-1 forager and a wave-1 skeleton in one rank-1 hit", function()
      local R = ns.Content.roster
      local SKELETON = 6
      local enemies = ns.Content.sets.SHAMAN.enemies
      eq(enemies[SWARMER].kind .. " " .. enemies[SKELETON].kind, R.kinds.FORAGER .. " " .. R.kinds.SKELETON,
        "the forager's and the skeleton's indices")
      local said = {}
      for _, case in ipairs({ { FIRE_NOVA }, { WEAPON_SWING, C_WINDFURY }, { CHAIN_LIGHTNING, C_CHAIN } }) do
        local id = case[1]
        said[id] = {}
        for _, e in ipairs({ SWARMER, SKELETON }) do
          local w = run({ case[2] }, case[2] == C_WINDFURY and "SHAMAN_CALM" or nil)
          park(w, SWARMER, 10)
          local s = World.spawnEnemy(w, e, 2, 15 * SUB, R.waves[1].scale)
          w.ent.speed[s] = 0
          w.grid.stale = true
          local sid = w.ent.id[s]
          eq(w.ent.maxHp[s] .. " " .. w.ent.armor[s], e == SWARMER and "32 0" or "38 25",
            id .. ": the body's health and Armor")
          local hits = 0
          Sim.drainEvents(w, function() end)
          check(Abil.fireAt(w, rowOf(w, id), 0, BP, 0, 0), id .. ": it fires")
          Sim.drainEvents(w, function(kind, a, b, x, y, v)
            if kind == "hit" and b == sid then
              hits = hits + 1
              check(v % 2 == 0, id .. ": a plain hit, no crit")
              said[id][e] = math.floor(v / 2)
            end
          end)
          eq(hits, 1, id .. ": one hit on " .. e)
          check(not w.ent.alive[s] or w.ent.id[s] ~= sid, id .. ": " .. e .. " falls")
        end
      end
      -- What the page states: the forager's hit (no Armor) and the
      -- skeleton's (through its Armor).
      local page = T.readFile(T.root .. "/docs/classes/shaman.md"):gsub("%s+", " ")
      local phrase = ("Fire Nova deals %d (%d through the skeleton's Armor), the swing's cleave %d (%d), Chain "
        .. "Lightning's first jump %d (%d)"):format(said[FIRE_NOVA][SWARMER], said[FIRE_NOVA][SKELETON],
        said[WEAPON_SWING][SWARMER], said[WEAPON_SWING][SKELETON], said[CHAIN_LIGHTNING][SWARMER],
        said[CHAIN_LIGHTNING][SKELETON])
      check(page:find(phrase, 1, true), "shaman.md does not say: " .. phrase)
    end },

    { "Chain Lightning: 135% at the nearest within 60, then 15 jumps within 20, each 7% weaker", function()
      local w = run({ C_CHAIN })
      local line = {}
      for k = 1, 18 do line[k] = park(w, SWARMER, 30 + 10 * (k - 1)) end
      local ok, first, on, n = fire(w, CHAIN_LIGHTNING)
      check(ok and first == line[1], "the nearest first")
      eq(n, 16, "16 hits")
      eq(on[line[1]], hit(13500), "135%")
      for k = 2, 16 do check(on[line[k]] and on[line[k]] < on[line[k - 1]], k .. ": weaker than the one before") end
      check(not on[line[17]], "no 17th")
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
        for _, a in ipairs(card.abilities or {}) do
          if a ~= IMBUE_HOLD then need(a, "ability of card " .. card.id) end
        end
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
      local function treeRun(ult, limit, each)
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
      local elemental = treeRun(1, 1000, hardy)
      check(elemental[6], "Chain Lightning fires")
      check(elemental[15], "Overcharged Storm adds Overcharge")
      check(elemental[16], "Eye of the Storm adds its bolt")
      local enh = treeRun(7, 1000)
      check(enh[7], "Rage of the Farseer fires")
      check(enh[39], "Earth's Grasp slows around the Stoneclaw")
      -- Maelstrom Rage fires its own bolt, without Maelstrom Weapon.
      -- Its bolt waits for a caster mid-cast or an elite: the ultimate goes
      -- as the tough waves' elite comes.
      local m = Sim.newRun({ seed = 3, keystone = 1, class = "SHAMANTREE", nodes = ALL_NODES, ult = 7 })
      own(m, 8232)
      local bolts, ulted = 0, false
      while m.status == "running" and m.tick < ULT_AT + 500 do
        if m.draft.open == 1 then
          Sim.queueInput(m, "pick", 0)
        elseif not ulted and m.tick >= ULT_AT then
          ulted = Sim.queueInput(m, "ult")
        end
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

    { "the ability rows and the look: the swing reads Weapon Swing, the kit card reads it while Windfury is owned", function()
      local _, L = T.localeKeys()
      eq(ns.Content.towerAbility.SHAMAN[WEAPON_SWING], 132223, "the swing's icon")
      eq(L.ABILITY_SHAMAN_20, "Weapon Swing", "its name")
      local look = ns.Content.cardLook.SHAMAN[C_LB]
      eq(look.card, C_WINDFURY, "Lightning Bolt's card reads the swing while Windfury Weapon is owned")
      eq(look.icon, 132223, "with the swing's icon")
      eq(L.LOOK_SHAMAN_403, L.ABILITY_SHAMAN_20, "and its name")
      local state = ns.Content.towerState.SHAMAN
      eq(#state, 1, "one tower state")
      eq(state[1].card, C_WINDFURY, "the imbued weapon, while Windfury Weapon is owned")
    end },

    { "every card and node face and every note reads its numbers from the data", function()
      local c = ns.Content.sets.SHAMAN
      local _, L = T.localeKeys()
      local function ab(id) return find(c.abilities, id) end
      local function card(id) return find(c.cards, id) end
      local function bf(id) return find(c.buffs, id) end
      local function st(id) return find(c.statuses, id) end
      local function ward(id) return find(c.wards, id) end
      local function mod(id, k) return card(id).mods[k or 1].value end
      local lb, nova, cl, sw = ab(LIGHTNING_BOLT), ab(FIRE_NOVA), ab(CHAIN_LIGHTNING), ab(WEAPON_SWING)
      local wf = card(C_WINDFURY)
      local rank4 = sw.power * (BP + 3 * 3500) / BP
      local dot, ss, ll, zap = st(FLAME_DOT), ab(STORMSTRIKE), ab(LAVA_LASH), ab(SHIELD_ZAP)
      local sear, magma, bind, spirit = ab(SEARING), ab(MAGMA), ab(EARTHBIND), ab(FERAL_SPIRIT)
      local overload = card(408438).triggers[1]
      local function node(id) return find(c.tree, id) end
      local bossUlt = pct(D.BOSS_ULT_SHARE)
      eq(overload.b, 5000, "Lightning Overload recasts at half damage")
      for _, id in ipairs({ LIGHTNING_BOLT, MAELSTROM_BOLT, RAGE_BOLT, SHIELD_ZAP, EARTH_SHOCK, CHAIN_LIGHTNING }) do
        eq(ab(id).vsMark .. " " .. ab(id).vsBp, D.MARK_STORM .. " " .. lb.vsBp, id .. " reads Stormstrike's mark")
      end
      local faces = {
        { "CARD_403_FACE", pct(lb.power) .. "% Nature bolt every " .. sec(lb.cd) .. " s" },
        { "CARD_408341_FACE", pct(nova.power) .. "% fire within " .. n0(nova.radius) .. " every " .. sec(nova.cd) .. " s" },
        { "CARD_421_FACE", pct(cl.power) .. "%, " .. n0(cl.jumps) .. " targets, -" .. pct(cl.falloff) .. "% per jump" },
        { "CARD_421_NOTE", "Every " .. sec(cl.cd) .. " s; each jump reaches " .. n0(cl.jumpRange) },
        { "CARD_8050_FACE", pct(ab(FLAME_SHOCK).power) .. "% fire, " .. pct(dot.power * dot.duration / dot.period)
          .. "% burn " .. sec(dot.duration) .. " s, every " .. sec(ab(FLAME_SHOCK).cd) .. " s" },
        { "CARD_8050_NOTE", "Marks its target for Lava Burst" },
        { "CARD_408490_FACE", pct(ab(LAVA_BURST).power) .. "% fire every " .. sec(ab(LAVA_BURST).cd) .. " s, +"
          .. pct(ab(LAVA_BURST).vsBp) .. "% if marked" },
        { "CARD_408490_NOTE", "Marked: Flame Shock, Frost Shock" },
        { "CARD_408438_FACE", pct(overload.chance) .. "% chance to recast at half damage" },
        { "CARD_408438_NOTE", "Lightning Bolt and Chain Lightning" },
        { "CARD_16578_FACE", "+" .. pct(mod(16578)) .. "% Lightning cast speed" },
        { "CARD_16038_FACE", "+" .. pct(mod(16038)) .. "% Fire damage, +" .. sec(dot.duration * mod(16038, 2) / BP)
          .. " s Flame Shock" },
        { "CARD_16089_FACE", "+" .. pct(mod(16089)) .. "% critical strike damage" },
        { "CARD_8232_FACE", pct(sw.power) .. "% swing; " .. pct(wf.triggers[1].chance) .. "%: " .. n0(wf.triggers[1].b)
          .. " more, " .. pct(wf.triggers[1].c - BP) .. "% harder" },
        { "CARD_8232_NOTE", "Lightning Bolt stops; +" .. pct(wf.mods[1].value) .. "% health" },
        { "LOOK_SHAMAN_403_FACE", pct(sw.power) .. "% within " .. n0(sw.range) .. " every " .. sec(sw.cd) .. " s, cleaves" },
        { "LOOK_SHAMAN_403_NOTE", "Each rank +35% swing, " .. pct(rank4) .. "% at IV" },
        { "CARD_17364_FACE", pct(ss.power) .. "% every " .. sec(ss.cd) .. " s; next " .. n0(st(STORM_MARK).charges)
          .. " Nature +" .. pct(lb.vsBp) .. "%" },
        { "CARD_17364_NOTE", "On its target, an elite first" },
        { "CARD_60103_FACE", pct(ll.power) .. "% fire every " .. sec(ll.cd) .. " s, " .. pct(ll.splashBp) .. "% within "
          .. n0(ll.splash) },
        { "CARD_324_FACE", n0(find(c.counters, ORBS).cap) .. " orbs zap melee attackers for " .. pct(zap.power) .. "%" },
        { "CARD_324_NOTE", "One per " .. sec(card(C_SHIELD).triggers[1].icd) .. " s; one back every "
          .. sec(find(c.counters, ORBS).refill) .. " s" },
        { "CARD_408498_FACE", "+" .. pct(card(C_MAELSTROM).triggers[1].chance) .. "% Maelstrom chance per melee hit" },
        { "CARD_408498_NOTE", "At " .. n0(find(c.counters, MAELSTROM).cap) .. ": a " .. pct(ab(MAELSTROM_BOLT).power)
          .. "% bolt, caster or elite" },
        { "CARD_16256_FACE", "+" .. pct(bf(FLURRY_BUFF).mods[1].value) .. "% speed, " .. n0(bf(FLURRY_BUFF).charges)
          .. " swings, per melee crit" },
        { "CARD_16266_FACE", "+" .. pct(card(16266).chanceBp) .. "% Windfury chance" },
        { "CARD_16255_FACE", "+" .. pct(mod(16255)) .. "% critical strike chance" },
        { "CARD_8075_FACE", "+" .. pct(ward(W_STRENGTH).mods[1].value) .. "% melee damage" },
        { "CARD_8227_FACE", "+" .. pct(ab(FLAMETONGUE).power) .. "% fire hit on each melee hit" },
        { "CARD_8227_NOTE", "The tower's own melee hits only" },
        { "CARD_51533_FACE", n0(spirit.count) .. " wolves for " .. sec(find(c.pets, P_WOLF).life) .. " s, every "
          .. sec(spirit.cd) .. " s" },
        { "CARD_51533_NOTE", "Each bites for " .. pct(ab(WOLF_BITE).power * 20 / ab(WOLF_BITE).cd) .. "% a second, taunts" },
        { "CARD_1223031_FACE", pct(card(C_RESET).triggers[1].chance) .. "% reset per Windfury extra swing" },
        { "CARD_3599_FACE", pct(sear.power) .. "% fire bolt every " .. sec(sear.cd) .. " s" },
        { "CARD_8190_FACE", pct(magma.power) .. "% fire to all within " .. n0(magma.radius) .. ", per " .. sec(magma.cd)
          .. " s" },
        { "CARD_2484_FACE", pct(bind.slowBp) .. "% slow within " .. n0(bind.radius) .. " of the totem" },
        { "CARD_5675_FACE", "+" .. pct(ward(W_SPRING).mods[1].value) .. "% cooldown speed for all" },
        { "CARD_16173_FACE", "+" .. pct(mod(16173)) .. "% totem duration" },
        { "CARD_16189_FACE", "+" .. pct(mod(16189)) .. "% totem radius" },
        { "CARD_36936_FACE", pct(ab(RECALL_NOVA).power) .. "% fire burst as a Fire totem ends" },
        { "CARD_36936_NOTE", "Within " .. n0(ab(RECALL_NOVA).radius) .. " of the totem" },
        { "CARD_1222988_FACE", sec(ab(EARTHBOUND_ROOT).rootTicks) .. " s root when Earthbind drops" },
        { "CARD_16190_FACE", "+" .. pct(bf(TIDE_BUFF).mods[1].value) .. "% cooldown speed " .. sec(bf(TIDE_BUFF).duration)
          .. " s per 45 s" },
        { "CARD_192058_FACE", sec(ab(CAPACITOR).stunTicks) .. " s stun, " .. sec(find(c.wards, W_CAPACITOR).trip)
          .. " s after an enemy nears" },
        { "CARD_192058_NOTE", pct(ab(CAPACITOR).power) .. "% Nature within " .. n0(ab(CAPACITOR).radius) .. "; back in "
          .. sec(ward(W_CAPACITOR).tripLife + ward(W_CAPACITOR).redrop) .. " s" },
        { "CARD_16166_FACE", sec(bf(MASTERY_BUFF).duration) .. " s: Chain Lightning every " .. sec(bf(MASTERY_BUFF).cdTo)
          .. " s" },
        { "CARD_16166_NOTE", "Every " .. sec(ab(MASTERY).cd) .. " s" },
        { "CARD_77756_FACE", pct(card(C_SURGE).triggers[1].chance) .. "% per burn tick: Lava Burst ready" },
        { "CARD_77756_NOTE", "Each tick of Flame Shock's burn" },
        { "CARD_8056_FACE", pct(ab(FROST_SHOCK).power) .. "% Frost, " .. pct(ab(FROST_SHOCK).slowBp) .. "% slow "
          .. sec(ab(FROST_SHOCK).slowTicks) .. " s, every " .. sec(ab(FROST_SHOCK).cd) .. " s" },
        { "CARD_8056_NOTE", "Marks its target for Lava Burst" },
        -- The ultimates' percentages are of the class's unit, never of the
        -- spell an ultimate is named after.
        { "NODE_SHAMAN_1_FACE", "Ultimate: one bolt hits every enemy for " .. pct(ab(ULT_CHAIN).power)
          .. "% Nature, at Chain Lightning's rank (bosses " .. bossUlt .. "%)." },
        { "NODE_SHAMAN_3_FACE", "The draft can offer Elemental Mastery: for " .. sec(bf(MASTERY_BUFF).duration) .. " s, every "
          .. sec(ab(MASTERY).cd) .. " s, Chain Lightning comes every " .. sec(bf(MASTERY_BUFF).cdTo) .. " s instead of "
          .. sec(cl.cd) .. " s." },
        { "NODE_SHAMAN_4_FACE", "+" .. n0(node(4).mods[1].value) .. " spell range, and Stoneclaw Totem is ready "
          .. sec(ab(STONECLAW).cd - ab(STONECLAW).cd * BP / (BP + node(4).mods[2].value)) .. " s sooner." },
        { "NODE_SHAMAN_6_FACE", pct(node(6).triggers[1].chance) .. "% of the Chain Lightning ultimate's hits add a "
          .. pct(ab(EYE_BOLT).power) .. "% bolt (bosses " .. bossUlt .. "%)." },
        { "NODE_SHAMAN_7_FACE", "Ultimate: for " .. sec(bf(FARSEER_BUFF).duration)
          .. " s, the tower, its totems and its wolves act " .. pct(bf(FARSEER_BUFF).mods[1].value)
          .. "% faster (bosses: a quarter of the gain)." },
        { "NODE_SHAMAN_8_FACE", "Stoneclaw Totem also slows the enemies near it by " .. pct(ab(GRASP_SLOW).slowBp) .. "%." },
        { "NODE_SHAMAN_9_FACE", "The draft can offer Feral Spirit: two wolves every " .. sec(spirit.cd) .. " s." },
        { "NODE_SHAMAN_11_FACE", "During Rage of the Farseer, every melee hit builds Maelstrom: at "
          .. n0(find(c.counters, MAELSTROM).cap) .. ", a " .. pct(ab(RAGE_BOLT).power)
          .. "% Nature bolt strikes a caster or an elite." },
        { "NODE_SHAMAN_12_FACE", "Ultimate: every totem drops fresh at rank IV for " .. sec(bf(COTE_BUFF).duration)
          .. " s, then bursts for " .. pct(ab(COTE_BURST).power) .. "% Fire at rank IV within " .. n0(ab(COTE_BURST).radius)
          .. " (bosses " .. bossUlt .. "%)." },
        -- The burst comes every 900 ticks (Mana Tide's own test), 45 s.
        { "NODE_SHAMAN_13_FACE", "The draft can offer Mana Tide Totem: +" .. pct(bf(TIDE_BUFF).mods[1].value)
          .. "% cooldown speed for " .. sec(bf(TIDE_BUFF).duration) .. " s, every 45 s." },
        { "NODE_SHAMAN_15_FACE", "Call of the Elements also bursts the totems " .. sec(node(15).triggers[1].b)
          .. " s after it is cast." },
        { "NODE_SHAMAN_16_FACE", "Click the board to drop a totem that taunts the enemies within "
          .. n0(ab(STONECLAW_TAUNT).radius) .. " for " .. sec(ward(W_STONECLAW).life) .. " s. Every " .. sec(ab(STONECLAW).cd)
          .. " s." },
      }
      local held = {}
      for _, f in ipairs(faces) do
        eq(L[f[1]], f[2], f[1])
        held[f[1]] = true
      end
      -- Every face and note of the Shaman's cards is in the list, and every
      -- node face with a number.
      local keys = T.localeKeys()
      local missing = {}
      for key, v in pairs(keys) do
        if v.file == "Locales/enUS_Shaman.lua" and (key:match("^CARD_%d+_FACE$") or key:match("^CARD_%d+_NOTE$")
          or key:match("^LOOK_SHAMAN_%d+_") or key:match("^NODE_SHAMAN_%d+_FACE$") and v.text:match("%d")) and not held[key] then missing[#missing + 1] = key end
      end
      table.sort(missing)
      eq(table.concat(missing, " "), "", "faces not read from the data")
      -- Mana Tide's burst comes every 900 ticks (its own test), 45 s.
      eq(ab(MANA_TIDE).cd, 1140, "Mana Tide's cooldown at double speed")
      eq(ab(STORMSTRIKE).range, 20, "Stormstrike in reach")
      eq(ab(SEARING).range, 50, "Searing Totem within 50")
    end },

    -- The numbers no string or page line states, each of which changes
    -- play.
    { "the kit's other numbers: the imbue's hold and buff, the swing's selector, the totems' lives, the look", function()
      local c = ns.Content.sets.SHAMAN
      local function ab(id) return find(c.abilities, id) end
      local hold, buff = ab(IMBUE_HOLD), find(c.buffs, IMBUE)
      -- The hold is read once a second, as a wave's first enemy comes.
      eq(hold.cd .. " " .. hold.prio .. " " .. hold.buff .. " " .. hold.noBuff, "20 1 7 7", "the imbue's hold")
      eq(buff.mods, nil, "the imbue changes no number")
      local sw = ab(WEAPON_SWING)
      eq(#sw.sel .. " " .. sw.sel[1].filter .. " " .. sw.sel[1].score, "1 " .. D.F_ANY .. " " .. D.S_NEAREST,
        "the swing takes the nearest")
      eq(sw.tags, D.TAG_MELEE + D.TAG_SWING, "a melee swing")
      eq(ab(RECALL_NOVA).rankOf, FIRE_NOVA, "Totemic Recall's burst at Fire Nova's rank")
      local lives = {}
      for _, wd in ipairs(c.wards) do lives[#lives + 1] = wd.id .. "=" .. wd.life end
      eq(table.concat(lives, " "), "101=600 102=400 103=600 104=300 105=600 106=600 107=1780 108=600 109=300",
        "the totems' lives")
      eq(find(c.counters, MAELSTROM).decay, 600, "Maelstrom lost 30 s after its last gain")
      local state = ns.Content.towerState.SHAMAN[1]
      eq(state.icon, find(c.cards, C_WINDFURY).icon, "the imbued weapon's badge, Windfury Weapon's icon")
    end },

    -- The feel gates fail only when a run misses a limit, so a loosened
    -- limit passes them: this test holds each family's limits as the
    -- option writes them and as the gates read them over the role's
    -- defaults.
    { "the feel option holds every family's role and limits: Elemental ranged, far deaths 20%; Enhancement melee, alive mean 19, crowd 35%; Restoration none", function()
      local feel = T.classFile("SHAMAN").options.feel
      local function limits(t)
        local parts = {}
        for _, k in ipairs(T.sortedKeysAny(t)) do
          if k ~= "role" then parts[#parts + 1] = k .. "=" .. tostring(t[k]) end
        end
        return table.concat(parts, " ")
      end
      local written = {}
      for _, f in ipairs(T.sortedKeysAny(feel)) do
        local e = feel[f]
        written[#written + 1] = tostring(f) .. " "
          .. (type(e) == "table" and tostring(e.role) .. " " .. limits(e) or tostring(e))
      end
      eq(table.concat(written, "; "), "1 ranged farDeaths=20; 2 melee aliveMean=19 crowdTicks=35", "the option as written")
      local read = {}
      for _, g in ipairs(T.Feel.gates({ feel = feel })) do
        read[#read + 1] = g.family .. " " .. g.role .. " " .. limits(g.limits)
      end
      eq(table.concat(read, "; "), "1 ranged aliveMax=250 farDeaths=20; "
        .. "2 melee aliveMax=250 aliveMean=19 crowdTicks=35 nearDamage=60 nearDeaths=60", "the limits the gates read")
      -- Enhancement's gate alone plays the tougher tower: the Shaman's set
      -- with twice its health and nothing else changed.
      local sets = T.classFile("SHAMAN").options.feelSets
      eq(table.concat(T.sortedKeysAny(sets), " ") .. " " .. sets[2], "2 SHAMAN_FEEL", "the Enhancement gate's set")
      local tough, shipped = deepCopy(ns.Content.sets.SHAMAN_FEEL), ns.Content.sets.SHAMAN
      eq(tough.tower.hp, 2 * shipped.tower.hp, "twice the tower's health")
      tough.tower.hp = shipped.tower.hp
      eq(Sim.contentHash(tough), Sim.contentHash(shipped), "and the Shaman's content otherwise")
    end },

    { "docs/classes/shaman.md states the numbers the card strings leave out as the data has them", function()
      local c = ns.Content.sets.SHAMAN
      local _, L = T.localeKeys()
      local function ab(id) return find(c.abilities, id) end
      local function node(id) return find(c.tree, id) end
      local f = assert(io.open(T.root .. "/docs/classes/shaman.md", "r"))
      local page = f:read("*a"):gsub("%s+", " ")
      f:close()
      local SCHOOL = { [D.PHYSICAL] = "Physical", [D.NATURE] = "Nature", [D.FIRE] = "Fire", [D.FROST] = "Frost" }
      local WORD = { "one", "two", "three", "four" }
      local ROMAN = { "I", "II", "III", "IV" }
      local lb, es, nova, cl, sw = ab(LIGHTNING_BOLT), ab(EARTH_SHOCK), ab(FIRE_NOVA), ab(CHAIN_LIGHTNING),
        ab(WEAPON_SWING)
      local mb, ss, ll, sear, stone = ab(MAELSTROM_BOLT), ab(STORMSTRIKE), ab(LAVA_LASH), ab(SEARING), ab(STONECLAW)
      local wf = find(c.cards, C_WINDFURY)
      local extra = wf.triggers[1]
      local farseer, cote = find(c.buffs, FARSEER_BUFF), find(c.buffs, COTE_BUFF)
      local maelstrom = find(c.counters, MAELSTROM)
      local reach = node(4).mods
      local feel = T.classFile("SHAMAN").options.feel
      eq(mb.rankOf, LIGHTNING_BOLT, "the Maelstrom bolt at Lightning Bolt's rank")
      eq(reach[1].stat .. " " .. reach[1].tag .. " " .. reach[2].stat .. " " .. reach[2].tag,
        D.M_RANGE .. " " .. D.TAG_SPELL .. " " .. D.M_HASTE .. " " .. D.TAG_PLACE, "Elemental Reach: spell range, the placeable")
      eq(farseer.mods[1].stat, D.M_HASTE, "Rage of the Farseer: speed")
      eq(ss.sel[1].filter .. " " .. ss.sel[2].filter, D.F_ELITE .. " " .. D.F_ANY, "Stormstrike: an elite first")
      -- Where the roster's bolts and heals start, and the summoner, which
      -- casts where it stands.
      local from, to = 1000, 0
      for _, e in ipairs(c.enemies) do
        if e.castKind == D.CAST_BOLT or e.castKind == D.CAST_HEAL then
          from, to = math.min(from, e.castFrom), math.max(to, e.castFrom)
        elseif e.castKind == D.CAST_SUMMON then
          eq(e.castFrom, nil, "kind " .. e.kind .. " summons where it stands")
        end
      end
      -- The root node that opens the placeable.
      local root
      for _, n in ipairs(c.tree) do if n.placeable == 1 then root = n.id end end
      local placeSooner = stone.cd - math.floor(stone.cd * BP / (BP + reach[2].value))
      local shut = {}
      for _, id in ipairs(wf.excludes) do shut[#shut + 1] = L["CARD_" .. id] end
      -- The class's own buffs, the shared one apart.
      local own, sharedBuff = {}, {}
      for _, b in ipairs(ns.Content.shared.buffs) do sharedBuff[b] = true end
      for _, b in ipairs(c.buffs) do if not sharedBuff[b] then own[#own + 1] = b.id end end
      eq(table.concat(own, " "), "1 2 3 4 5 7", "buffs 1-5 and 7")
      eq(ns.Content.shared.buffs[1].id, 6, "the shared buff")
      local maxA, wMin, wMax, kMin, kMax = 0, 1e9, 0, 1e9, 0
      for _, a in ipairs(c.abilities) do maxA = math.max(maxA, a.id) end
      for _, wd in ipairs(c.wards) do
        wMin, wMax, kMin, kMax = math.min(wMin, wd.id), math.max(wMax, wd.id), math.min(kMin, wd.kind), math.max(kMax, wd.kind)
      end
      for _, p in ipairs(c.pets) do kMin, kMax = math.min(kMin, p.kind), math.max(kMax, p.kind) end
      -- What a rank-1 Lightning Bolt deals against no Armor.
      local lbHit = math.floor(c.unit * lb.power / BP)
      -- G3's floor of the Searing Totem opener (family 3), the class's gate
      -- option.
      local searingFloor = T.classFile("SHAMAN").options.gate.floors[3]
      local phrases = {
        -- Kit.
        "Unit " .. n0(c.unit) .. "; a rank-1 Lightning Bolt deals " .. pct(lb.power) .. "% of it (" .. n0(lbHit)
          .. "). Tower " .. n0(c.tower.hp) .. " health, Armor " .. n0(c.tower.armor),
        WORD[c.tower.spellSlots] .. " spell slots",
        "**Lightning Bolt**: " .. pct(lb.power) .. "% " .. SCHOOL[lb.school] .. " at the nearest enemy within " .. n0(lb.range)
          .. " every " .. sec(lb.cd) .. " s, the kit card " .. C_LB,
        "with no enemy within " .. n0(sw.range) .. " an Enhancement tower waits",
        "**Earth Shock**: every " .. sec(es.cd) .. " s, the casting enemy within " .. n0(es.range)
          .. ", its cast stopped and the caster locked out " .. sec(es.lockTicks) .. " s, then a " .. pct(es.power) .. "% "
          .. SCHOOL[es.school] .. " hit",
        "(from " .. n0(from) .. " to " .. n0(to) .. " out) are in reach",
        "its summons started beyond " .. n0(es.range) .. " are not",
        "**Fire Nova**: every " .. sec(nova.cd) .. " s, " .. pct(nova.power) .. "% " .. SCHOOL[nova.school]
          .. " to every enemy within " .. n0(nova.radius) .. " of the tower",
        "It is the kit card " .. C_NOVA .. "; its Rank cards raise it and Totemic Recall's burst",
        "opened by the root node " .. n0(root),
        -- Families.
        "Rage of the Farseer, +" .. pct(farseer.mods[1].value) .. "% speed for " .. sec(farseer.duration) .. " s (7)",
        "Call of the Elements, every totem at rank " .. ROMAN[cote.rankTo] .. ", then a burst (12)",
        "**Chain Lightning**: every " .. sec(cl.cd) .. " s, " .. pct(cl.power) .. "% at the nearest within "
          .. n0(cl.range) .. ", then up to " .. n0(cl.jumps - 1) .. " jumps",
        "within " .. n0(cl.jumpRange) .. ", each " .. pct(cl.falloff) .. "% weaker",
        "the swing: " .. pct(sw.power) .. "% " .. SCHOOL[sw.school] .. " at the nearest within " .. n0(sw.range) .. " every "
          .. sec(sw.cd) .. " s, and " .. pct(sw.splashBp) .. "% of it on the " .. n0(sw.cap)
          .. " enemies nearest its target within " .. n0(sw.splash),
        pct(extra.chance) .. "% of swings add " .. n0(extra.b) .. " extra swings, each at " .. pct(extra.c)
          .. "% of the swing's power (" .. pct(sw.power * extra.c / BP) .. "% at rank I)",
        "+" .. pct(wf.mods[1].value) .. "% tower health",
        "the Lightning casts the imbue holds back: " .. table.concat(shut, ", ") .. ".",
        "Maelstrom Weapon fills a counter of " .. n0(maelstrom.cap) .. " on melee hits, lost " .. sec(maelstrom.decay)
          .. " s after the last gain; at " .. n0(maelstrom.cap) .. " a " .. pct(mb.power) .. "% " .. SCHOOL[mb.school]
          .. " bolt at Lightning Bolt's rank strikes a caster mid-cast within " .. n0(mb.range) .. ", else an elite or a boss",
        "With neither, the counter stays full, and the bolt goes on a later melee hit that adds to it, once a caster "
          .. "casts or an elite or a boss is in reach.",
        "**Stormstrike**: every " .. sec(ss.cd) .. " s, " .. pct(ss.power) .. "% at an elite within " .. n0(ss.range)
          .. " first, else the nearest",
        "**Lava Lash**: every " .. sec(ll.cd) .. " s, " .. pct(ll.power) .. "% " .. SCHOOL[ll.school]
          .. " at the nearest within " .. n0(ll.range) .. ", and " .. pct(ll.splashBp) .. "% of it within " .. n0(ll.splash)
          .. " of its target",
        "Strength of Earth Totem (+" .. pct(find(c.wards, W_STRENGTH).mods[1].value) .. "% melee damage)",
        "a " .. pct(sear.power) .. "% bolt every " .. sec(sear.cd) .. " s at the nearest within " .. n0(sear.range),
        -- Tree.
        "Elemental Reach (node 4) adds " .. n0(reach[1].value) .. " to every spell's range and readies the placeable "
          .. sec(placeSooner) .. " s sooner",
        "Earth Shock reaches " .. n0(es.range) .. " without it, and " .. n0(es.range + reach[1].value) .. " with it. "
          .. "The bolts and heals the roster starts on its way in (from " .. n0(from) .. " to " .. n0(to)
          .. " out) are in reach either way; the summons started beyond " .. n0(es.range) .. " are not, with it or "
          .. "without it, since on the roster they start beyond " .. n0(es.range + reach[1].value) .. ".",
        -- Ids.
        "abilities 1-" .. maxA .. ", statuses 1-" .. #c.statuses .. ", buffs 1-5 and 7 (6 is the shared buff), counters 1-"
          .. #c.counters .. ", wards " .. wMin .. "-" .. wMax .. ", pet " .. c.pets[1].id .. ", kinds " .. kMin .. "-" .. kMax,
        -- Feel.
        "far-death limit of " .. n0(feel[1].farDeaths) .. "%",
        "alive-mean limit of " .. n0(feel[2].aliveMean) .. " and a crowd limit of " .. n0(feel[2].crowdTicks) .. "%",
        "the test-local tougher tower its feel gate plays (" .. (ns.Content.sets.SHAMAN_FEEL.tower.hp == 2 * c.tower.hp
          and "twice" or "?") .. " the health)",
        -- Balance.
        "at most " .. n0(T.randomGate(T.classFile("SHAMAN").options)) .. " (`randomGate`)",
        "For this opener the floor is " .. n0(searingFloor) .. "%, the class's `gate` test option (`floors = { [3] = "
          .. n0(searingFloor) .. " }`)",
        "the tower's " .. n0(c.tower.hp) .. " health against the end boss's damage",
      }
      for _, p in ipairs(phrases) do check(page:find(p, 1, true), "shaman.md says: " .. p) end
      -- The Shaman's row of docs/classes.md: its tower and its unit.
      local row = ("| Shaman | mail | %s / %s | Elemental, Enhancement, Restoration | %s (a rank-1 Lightning Bolt "
        .. "deals %s) |"):format(n0(c.tower.hp), n0(c.tower.armor), n0(c.unit), n0(lbHit))
      check(T.readFile(T.root .. "/docs/classes.md"):find(row, 1, true), "docs/classes.md says: " .. row)
      -- docs/classes.md names the Shaman's gate rule as its option states it.
      local rule = "The Shaman states " .. n0(searingFloor) .. "% for Searing Totem."
      check(T.readFile(T.root .. "/docs/classes.md"):gsub("%s+", " "):find(rule, 1, true), "docs/classes.md says: " .. rule)
      -- A number the page states twice is held at each place.
      local function every(pattern, want, what)
        local n = 0
        for got in page:gmatch(pattern) do
          n = n + 1
          eq(got, want, what .. ", mention " .. n)
        end
        check(n >= 1, what .. ": not on the page")
      end
      every("Tower (%d+) health", n0(c.tower.hp), "the tower's health")
      every("%+(%d+)%% tower health", pct(wf.mods[1].value), "Windfury Weapon's health")
      every("(%d+)%% of swings add", pct(extra.chance), "Windfury's chance")
      every("Earth Shock reaches (%d+)", n0(es.range), "Earth Shock's reach")
      every("hits up to (%d+) enemies", n0(cl.jumps), "Chain Lightning's targets")
      every("enemies, (%d+)%% weaker a jump", pct(cl.falloff), "Chain Lightning's falloff")
      every("swing cleaves%*%*: (%d+)%%", pct(sw.splashBp), "the cleave")
    end },

    -- A node's face is the tree tooltip's text, which wraps; every other
    -- string here shows on one line.
    { "every card string holds 36 characters at most, the draft's one-line limit at the default window", function()
      local MAX = 36
      local keys, L = T.localeKeys()
      local spec = Sim.compile(ns.Content.sets.SHAMAN)
      local mine, long, checked = {}, {}, 0
      local function fits(key, text)
        checked = checked + 1
        if #text > MAX then long[#long + 1] = ("%s (%d) %q"):format(key, #text, text) end
      end
      for key, v in pairs(keys) do
        if v.file == "Locales/enUS_Shaman.lua" then
          local id = tonumber(key:match("^CARD_(%d+)") or "")
          if id then mine[id] = true end
          if id or key:match("^NODE_SHAMAN_%d+$") or key:match("^ABILITY_SHAMAN_") or key:match("^BRANCH_SHAMAN_")
            or key:match("^LOOK_SHAMAN_") or key == "PLACE_SHAMAN" or key == "CLASS_SHAMAN" then
            fits(key, v.text)
          end
        end
      end
      local ROMAN = { "I", "II", "III", "IV" }
      for c = 1, spec.cardN do
        local card = spec.cards[c]
        if mine[card.id] and card.hidden == 0 and card.kind == D.CARD_SPELL and card.maxRank > 1 then
          local name = L["CARD_" .. card.id]
          fits("Rank " .. card.id, name .. " " .. ROMAN[card.maxRank])
          fits("Rank face " .. card.id, L.RANK_FACE_FMT:format(name, ROMAN[card.maxRank]))
        end
      end
      local look = L.LOOK_SHAMAN_403
      fits("Rank look 403", look .. " " .. ROMAN[spec.cards[spec.cardIndex[C_LB]].maxRank])
      fits("Rank look face 403", L.RANK_FACE_FMT:format(look, ROMAN[spec.cards[spec.cardIndex[C_LB]].maxRank]))
      table.sort(long)
      check(#long == 0, "over " .. MAX .. " characters:\n" .. table.concat(long, "\n"))
      for _, key in ipairs({ "CARD_8232_NOTE", "CARD_421_FACE", "LOOK_SHAMAN_403_FACE", "LOOK_SHAMAN_403_NOTE",
        "ABILITY_SHAMAN_20" }) do
        check(keys[key] and keys[key].file == "Locales/enUS_Shaman.lua", key .. " is checked")
      end
      check(checked >= 80, "strings checked: " .. checked)
    end },
  },
}
