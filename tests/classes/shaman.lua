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
local SHAMAN_CONTENT_HASH = 1468116540345869

-- Ids the tests read, from Content/Shaman.lua.
local LIGHTNING_BOLT, EARTH_SHOCK, IMBUE_HOLD, CHAIN_LIGHTNING = 1, 2, 9, 10
local WEAPON_SWING, STORMSTRIKE, MAELSTROM_BOLT, SEARING, FIRE_NOVA, RECALL_NOVA = 20, 21, 24, 30, 32, 35
local CAPACITOR, MANA_TIDE, MASTERY = 34, 37, 14
local FROST_SHOCK = 13
local FLURRY_BUFF, MASTERY_BUFF, TIDE_BUFF, IMBUE = 3, 4, 5, 7
local W_CAPACITOR = 108
local C_LB, C_NOVA, C_CHAIN, C_WINDFURY, C_SEARING = 403, 408341, 421, 8232, 3599
local C_MAELSTROM, C_RECALL, C_TIDE, C_CAPACITOR, C_MASTERY = 408498, 36936, 16190, 192058, 16166
local C_SURGE, C_FLURRY, C_RESET, C_FROST = 77756, 16256, 1223031, 8056
-- Roster enemies (Content/Roster.lua), by index: the forager, the
-- hunter (a spear from 58), the banshee (a bolt from 50) and Rattlegore
-- (an elite with Armor 100, no cast).
local SWARMER, HUNTER, CASTER, ELITE = 1, 3, 9, 13

-- The feel limits the generic feel gates hold the families to (options
-- feel), read back by a test and stated on the class page.
local FEEL_ELEMENTAL = { role = "ranged", farDeaths = 20 }
local FEEL_ENHANCEMENT = { role = "melee", aliveMean = 19, crowdTicks = 35 }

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

-- A run of set (SHAMAN_AIM by default) with cards owned in order.
local function run(cards, class)
  local w = Sim.newRun({ seed = 7, keystone = 1, class = class or "SHAMAN_AIM" })
  for _, id in ipairs(cards or {}) do own(w, id) end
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
    -- The tough runs own every card, Windfury Weapon included, so the
    -- imbue keeps Lightning Bolt back: for 3 s of every 15 s it is let
    -- go. The Chain Lightning ultimate's tree nodes act on the enemies it
    -- hits, so they need enemies that live through it.
    step = function(w)
      releaseImbue(w)
      if w.tick == 400 then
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
    feel = { [1] = FEEL_ELEMENTAL, [2] = FEEL_ENHANCEMENT },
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

    { "the kit: a mail tower of 2500 health and Armor 50, Lightning Bolt, Earth Shock and Fire Nova, three spell slots", function()
      local c = ns.Content.sets.SHAMAN
      eq(c.tower.hp, 2500, "2500 health")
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

    { "the swing: 120% at the nearest within 20 every 2.5 s, half on the 5 nearest its target within 12", function()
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
      eq(on[target], hit(12000), "120%")
      eq(n, 6, "the target and 5 more")
      local split = 0
      for _, s in ipairs(others) do
        if on[s] then
          eq(on[s], math.floor(hit(12000) * 5000 / BP), "half")
          split = split + 1
        end
      end
      eq(split, 5, "5 of the 6 within 12")
      -- Lightning Bolt's Rank cards raise it.
      w = run({ C_WINDFURY }, "SHAMAN_CALM")
      for r = 2, 4 do own(w, C_LB, r) end
      target = park(w, SWARMER, 15)
      ok, first, on = fire(w, WEAPON_SWING)
      eq(on[target], math.floor(U * 12000 * (BP + 3 * 3500) / BP / BP), "at rank IV")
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
      -- The Maelstrom bolts reach out only for a caster mid-cast or an
      -- elite; else the nearest, in reach of the melee hit that fired them.
      for _, id in ipairs({ MAELSTROM_BOLT, 17 }) do
        local sel = find(c.abilities, id).sel
        eq(sel[1].param, D.MARK_CASTING, id .. ": a caster first")
        eq(sel[2].filter, D.F_ELITE, id .. ": then an elite")
        eq(sel[3].score, D.S_NEAREST, id .. ": then the nearest")
      end
    end },

    { "Fire Nova: 80% within 20 of the tower every 9 s, the ring clear", function()
      local w = run()
      local near = park(w, SWARMER, 15)
      local far = park(w, SWARMER, 25, 2)
      local ok, _, on = fire(w, FIRE_NOVA)
      check(ok, "it fires")
      eq(on[near], hit(8000), "80% within 20")
      check(not on[far], "nothing at 25")
      -- From the first wave on, every family has it.
      for _, starter in ipairs({ C_CHAIN, C_WINDFURY, C_SEARING }) do
        w = run({ starter }, "SHAMAN_WAVE")
        park(w, SWARMER, 12)
        local fired = watch(w, 400)
        check((fired[FIRE_NOVA] or 0) >= 2, starter .. ": Fire Nova " .. (fired[FIRE_NOVA] or 0))
      end
    end },

    { "Chain Lightning: 150% at the nearest within 60, then 15 jumps within 20, each 7% weaker", function()
      local w = run({ C_CHAIN })
      local line = {}
      for k = 1, 18 do line[k] = park(w, SWARMER, 30 + 10 * (k - 1)) end
      local ok, first, on, n = fire(w, CHAIN_LIGHTNING)
      check(ok and first == line[1], "the nearest first")
      eq(n, 16, "16 hits")
      eq(on[line[1]], hit(15000), "150%")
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

    { "every card face it changes reads its numbers from the data", function()
      local c = ns.Content.sets.SHAMAN
      local _, L = T.localeKeys()
      local function ab(id) return find(c.abilities, id) end
      local function card(id) return find(c.cards, id) end
      local function bf(id) return find(c.buffs, id) end
      local lb, nova, cl, sw = ab(LIGHTNING_BOLT), ab(FIRE_NOVA), ab(CHAIN_LIGHTNING), ab(WEAPON_SWING)
      local wf = card(C_WINDFURY)
      local rank4 = sw.power * (BP + 3 * 3500) / BP
      local faces = {
        { "CARD_403_FACE", pct(lb.power) .. "% Nature bolt every " .. sec(lb.cd) .. " s" },
        { "CARD_408341_FACE", pct(nova.power) .. "% fire within " .. n0(nova.radius) .. " every " .. sec(nova.cd) .. " s" },
        { "CARD_421_FACE", pct(cl.power) .. "%, " .. n0(cl.jumps) .. " targets, -" .. pct(cl.falloff) .. "% per jump" },
        { "CARD_8232_FACE", pct(sw.power) .. "% swing, " .. pct(wf.triggers[1].chance) .. "%: " .. n0(wf.triggers[1].b)
          .. " extra swings" },
        { "CARD_8232_NOTE", "+" .. pct(wf.mods[1].value) .. "% health, cleaves " .. n0(sw.cap) .. " within "
          .. n0(sw.splash) },
        { "LOOK_SHAMAN_403_FACE", pct(sw.power) .. "% within " .. n0(sw.range) .. " every " .. sec(sw.cd) .. " s, cleaves" },
        { "LOOK_SHAMAN_403_NOTE", "Each rank +35% swing, " .. pct(rank4) .. "% at IV" },
        { "CARD_408498_FACE", "+" .. pct(card(C_MAELSTROM).triggers[1].chance) .. "% Maelstrom chance per melee hit" },
        { "CARD_36936_FACE", pct(ab(RECALL_NOVA).power) .. "% Fire Nova when a Fire totem ends" },
        { "CARD_16190_FACE", "+" .. pct(bf(TIDE_BUFF).mods[1].value) .. "% cooldown speed " .. sec(bf(TIDE_BUFF).duration)
          .. " s per 45 s" },
        { "CARD_192058_FACE", sec(ab(CAPACITOR).stunTicks) .. " s stun, " .. sec(find(c.wards, W_CAPACITOR).trip)
          .. " s after an enemy nears" },
        { "CARD_16166_FACE", sec(bf(MASTERY_BUFF).duration) .. " s free Chain Lightning per " .. sec(ab(MASTERY).cd)
          .. " s" },
        { "CARD_77756_FACE", pct(card(C_SURGE).triggers[1].chance) .. "% per burn tick: Lava Burst ready" },
        { "CARD_16256_FACE", "+" .. pct(bf(FLURRY_BUFF).mods[1].value) .. "% speed for " .. n0(bf(FLURRY_BUFF).charges)
          .. " swings after a crit" },
        { "CARD_1223031_FACE", pct(card(C_RESET).triggers[1].chance) .. "% Stormstrike reset per Windfury" },
        { "CARD_8056_FACE", pct(ab(FROST_SHOCK).power) .. "% Frost, " .. pct(ab(FROST_SHOCK).slowBp)
          .. "% slow, marks target" },
      }
      for _, f in ipairs(faces) do eq(L[f[1]], f[2], f[1]) end
      -- Mana Tide's burst comes every 900 ticks (its own test), 45 s.
      eq(ab(MANA_TIDE).cd, 1140, "Mana Tide's cooldown at double speed")
      eq(ab(STORMSTRIKE).range, 20, "Stormstrike in reach")
      eq(ab(SEARING).range, 50, "Searing Totem within 50")
    end },

    { "the feel limits: Elemental's far deaths and Enhancement's alive mean and crowd share", function()
      eq(FEEL_ELEMENTAL.role, "ranged", "Elemental, ranged")
      eq(FEEL_ELEMENTAL.farDeaths, 20, "20% of its kills beyond 28 at least")
      eq(FEEL_ENHANCEMENT.role, "melee", "Enhancement, melee")
      eq(FEEL_ENHANCEMENT.aliveMean, 19, "19 alive a tick at least")
      eq(FEEL_ENHANCEMENT.crowdTicks, 35, "3 or more within 28 on 35% of the ticks at least")
      local limits = T.Feel.gates({ feel = { [1] = FEEL_ELEMENTAL, [2] = FEEL_ENHANCEMENT } })
      eq(#limits, 2, "two gates, Restoration none")
      eq(limits[2].limits.nearDamage, 60, "Enhancement keeps the melee role's damage share")
      eq(limits[2].limits.nearDeaths, 60, "and its death share")
    end },

    { "docs/classes/shaman.md states the numbers the card strings leave out as the data has them", function()
      local c = ns.Content.sets.SHAMAN
      local function ab(id) return find(c.abilities, id) end
      local f = assert(io.open(T.root .. "/docs/classes/shaman.md", "r"))
      local page = f:read("*a"):gsub("%s+", " ")
      f:close()
      local lb, es, nova, cl, sw = ab(LIGHTNING_BOLT), ab(EARTH_SHOCK), ab(FIRE_NOVA), ab(CHAIN_LIGHTNING),
        ab(WEAPON_SWING)
      local wf = find(c.cards, C_WINDFURY)
      local phrases = {
        "Tower " .. n0(c.tower.hp) .. " health, Armor " .. n0(c.tower.armor),
        "**Lightning Bolt**: " .. pct(lb.power) .. "% Nature at the nearest enemy within " .. n0(lb.range) .. " every "
          .. sec(lb.cd) .. " s",
        "**Earth Shock**: every " .. sec(es.cd) .. " s, the casting enemy within " .. n0(es.range),
        "**Fire Nova**: every " .. sec(nova.cd) .. " s, " .. pct(nova.power) .. "% Fire to every enemy within "
          .. n0(nova.radius),
        "**Chain Lightning**: every " .. sec(cl.cd) .. " s, " .. pct(cl.power) .. "% at the nearest within "
          .. n0(cl.range) .. ", then up to " .. n0(cl.jumps - 1) .. " jumps",
        "within " .. n0(cl.jumpRange) .. ", each " .. pct(cl.falloff) .. "% weaker",
        "the swing: " .. pct(sw.power) .. "% Physical at the nearest within " .. n0(sw.range) .. " every " .. sec(sw.cd)
          .. " s, and " .. pct(sw.splashBp) .. "% of it on the " .. n0(sw.cap) .. " enemies nearest its target within "
          .. n0(sw.splash),
        "+" .. pct(wf.mods[1].value) .. "% tower health",
        pct(wf.triggers[1].chance) .. "% of swings add " .. n0(wf.triggers[1].b) .. " extra swings",
        "far-death limit of " .. n0(FEEL_ELEMENTAL.farDeaths) .. "%",
        "alive-mean limit of " .. n0(FEEL_ENHANCEMENT.aliveMean) .. " and a crowd limit of "
          .. n0(FEEL_ENHANCEMENT.crowdTicks) .. "%",
      }
      for _, p in ipairs(phrases) do check(page:find(p, 1, true), "shaman.md says: " .. p) end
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
