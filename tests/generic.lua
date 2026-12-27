-- The generic class tests: what every class set must pass, driven by the
-- options its tests/classes/<class>.lua returns. Called with T; returns
-- register(class, options), which adds the class's tests and the content
-- variants they run on (Content.sets.<CLASS>_ULT<node>, _TREE, _CROWD),
-- the tough runs' driver(spec, options, variant), their status
-- pressure counter, pressure(andThen), the feel gate's body,
-- feelGate(class, options, gate), optionProblems(options),
-- crowdWorld(class, options), the world of the tick time tests, and
-- randomGate(options), the random gate's limit for a class. The tick
-- time is measured against the legacy set's crowd world
-- (Content.sets.LEGACY_CROWD, added when this file loads).
--
-- Options (all optional; register raises on a key not listed here):
--   ticks     the tough run's length (default 3000; at least one rotation
--             period per card of the longest slot)
--   rotate    ticks between slot card rotations (default 1000)
--   inputs    { [tick] = { kind, a, b } } instead of the ultimate at 400
--             and the placeable at 500 and 1700
--   step      function(w) run before every step of a tough run, after
--             the cards, rotations and inputs
--   quiet     { [ability id] = "why" }: abilities no event shows firing
--   untouched { [kind .. ":" .. id] = "why" }, kind being status, buff or
--             counter: what no tough run reaches
--   noSkipGate "why": the always-Skip and greedy gate does not run (a
--             class off the roster)
--   randomGate the most runs of the first 60 a random picker may win, for
--             a class on the roster (default RANDOM_GATE, 21)
--   gateLevel the keystone level of that gate and of the feel gates
--             (default 1)
--   feel      { [family] = "melee" | "ranged" | { role = ..., <limit> =
--             value } }: the families the feel gates hold to their
--             role's limits (tests/feel.lua, Feel.GATES), with the
--             table's own values over them; a family left out has none
--   feelSets  { [family] = set key }: that family's feel gate plays the
--             named set, a test-local copy the class's file adds to
--             Content.sets, in place of the class's own
--   support   card ids left out of the boss-alone build (tools/bossalone.lua)
--   families  the three families' names, for the balance tools
--   gate      the rules the balance gate (tools/gate.lua) reads the class
--             by where they differ from its rows as written: { floors =
--             { [family] = percent }, crossOn = { family, ... } }
--             (Balance.gateRules)

local T = ...
local ns, Sim, D = T.ns, T.Sim, T.D

-- The option keys above.
local OPTIONS = {
  ticks = true, rotate = true, inputs = true, step = true, quiet = true, untouched = true, noSkipGate = true,
  randomGate = true, gateLevel = true, feel = true, feelSets = true, support = true, families = true, gate = true,
}
local World = Sim.World
local check, eq, fail, own = T.check, T.eq, T.fail, T.own

-- The budgets a class stays within (docs/classes.md).
local BUDGET = { rows = 64, triggers = 64, modifiers = 128, counters = 8, buffs = 16, cards = 128 }
local NAME_MAX, FACE_MAX = 18, 42
-- A card's note, one line under its face.
local NOTE_MAX = 42
local ROMAN = { "I", "II", "III", "IV" }
-- A Rank card's name adds " " and a numeral of up to three letters.
local RANK_NAME_MAX = NAME_MAX + 4
local PERF_WARN, PERF_FAIL = 2, 3
local CROWD = 500
-- The skip gate's seeds are tools/balance.lua's: seed i is 1000 + 7919 * i.
-- Always-Skip must lose on each of the first GATE_SKIP_SEEDS; greedy must
-- win at least GATE_WINS of the first GATE_SEEDS. A rate rather than every
-- seed, so that a shared change that moves single runs does not flip the
-- gate for a class whose greedy play wins about four runs in five. It
-- catches a collapse, not a drift: a class at a 60% greedy rate still
-- clears it one time in three, one at 70% three times in four;
-- tools/balance.lua measures the rate itself.
local GATE_SEEDS, GATE_WINS, GATE_SKIP_SEEDS = 24, 16, 8
-- A class on the roster: random plays the first RANDOM_SEEDS, about 0.4 s
-- each on a roster class, and wins at most RANDOM_GATE of them (35%) on
-- the eased level 1 unless the class's randomGate says otherwise, as the
-- balance gate's eased target does (Balance.EASED_TARGET).
local RANDOM_SEEDS, RANDOM_COST, RANDOM_GATE = 60, 25, 21

-- The random gate's limit for a class's options.
local function randomGate(options)
  return options.randomGate or RANDOM_GATE
end
-- The draft-use runs: Refresh 3 and Banish 3 of the shared Keep, on seed
-- i = 1 (spending) and i = 2 (spending none, against no Keep).
local SPEND_KEEP = { 0, 0, 3, 3 }
local SPEND_SEED, IDENTITY_SEED = 1000 + 7919, 1000 + 7919 * 2
-- A feel gate plays Feel.GATE_SEEDS runs of its family, about 0.3 s each.
local FEEL_COST = 3

-- The keys of t, sorted: numbers in order, then strings.
local function list(t)
  return T.sortedKeysAny(t or {})
end

local function setOf(ids)
  local out = {}
  for _, id in ipairs(ids or {}) do out[id] = true end
  return out
end

-- The class content on the tough waves: a tower that does not fall,
-- enemies with fifteen times their health, no point cap or rare draft.
-- A tower whose base attack (with its fallback, when the kit holds one)
-- reaches less than an enemy's range meets that enemy in contact, as the
-- contact roster's enemies fight: a melee-only kit runs the shared
-- roster's archers and casters at its wall.
local function toughBase(class)
  local c = T.deepCopy(ns.Content.sets[class])
  c.tower.hp = 2000000
  c.rules.rareDraft, c.rules.pointsPerLevel, c.rules.keystoneEase = nil, nil, nil
  T.withToughWaves(c)
  local rows, kit = {}, {}
  for _, a in ipairs(c.abilities) do rows[a.id] = a end
  for _, id in ipairs(c.tower.abilities) do kit[id] = true end
  local base = rows[c.tower.abilities[1]]
  local reach = base.range or 0
  if base.orElse and kit[base.orElse] then reach = math.max(reach, rows[base.orElse].range or 0) end
  for _, e in ipairs(c.enemies) do
    e.hp = e.hp * 15
    if (e.range or 0) > reach then e.range = 0 end
  end
  return c
end

-- The tree's ultimate nodes, in tree order: { node, ability }.
local function ultimates(content)
  local out = {}
  for _, node in ipairs(content.tree or {}) do
    if node.ultimate then out[#out + 1] = { node = node.id, ability = node.ultimate } end
  end
  return out
end

-- The tough content without its tree or Keep, every card open, the
-- ultimate the tower's own.
local function toughUlt(class, ability)
  local c = toughBase(class)
  c.tree, c.keep = nil, nil
  for _, card in ipairs(c.cards) do card.node = nil end
  if ability then c.tower.ultimate = ability end
  return c
end

-- Everything the class's content names, by kind.
local function inventory(content)
  local nodeAbility, other = {}, {}
  for _, node in ipairs(content.tree or {}) do
    for _, a in ipairs(node.abilities or {}) do nodeAbility[a] = true end
  end
  local function mark(ids) for _, a in ipairs(ids or {}) do other[a] = true end end
  mark(content.tower.abilities)
  if content.tower.placeable then other[content.tower.placeable] = true end
  for _, u in ipairs(ultimates(content)) do other[u.ability] = true end
  for _, card in ipairs(content.cards) do mark(card.abilities) end
  for _, x in ipairs(content.wards or {}) do mark(x.abilities) end
  for _, x in ipairs(content.pets or {}) do mark(x.abilities) end
  -- An ability no list names (one only a trigger fires) counts with the
  -- cards'.
  for _, a in ipairs(content.abilities) do
    if not nodeAbility[a.id] then other[a.id] = true end
  end
  local nodeOnly = {}
  for a in pairs(nodeAbility) do
    if not other[a] then nodeOnly[a] = true end
  end
  return { other = other, nodeOnly = nodeOnly }
end

-- A tough run's driver, called before every step: at tick 0 the first
-- starter, then every card that is not a slot card at its pick limit,
-- with a group's places filled in turn from its cards (in card order,
-- wrapping) starting at the one at (variant - 1) * places, so that the
-- variants together own every grouped card when they have places
-- enough; every rotate ticks the next card of each slot; the scripted
-- inputs; Skip on a draft; then the class's own step. variant counts
-- from 1 (the default).
local function driver(spec, options, variant)
  local rotate = options.rotate or 1000
  variant = variant or 1
  local inputs = options.inputs or {
    [400] = { "ult" }, [500] = { "place", 20 * 256, 30 * 256 }, [1700] = { "place", -30 * 256, 0 },
  }
  -- In tick order. A draft refuses other inputs, so an input due while a
  -- draft is open waits for it to close; the world's input log tells how
  -- many went in, so a restored world carries on the same.
  local due = {}
  for _, t in ipairs(list(inputs)) do due[#due + 1] = { tick = t, input = inputs[t] } end
  local starter, slots, longest = nil, {}, 0
  for c = 1, spec.cardN do
    local card = spec.cards[c]
    if card.hidden == 0 then
      if card.starter == 1 and not starter then starter = card.id end
      if card.ward > 0 then
        local l = slots[card.elem] or {}
        slots[card.elem] = l
        l[#l + 1] = card.id
        if #l > longest then longest = #l end
      end
    end
  end
  -- Each group's draftable cards, in card order.
  local grouped = {}
  for c = 1, spec.cardN do
    local card = spec.cards[c]
    if card.group > 0 and card.ward == 0 and card.hidden == 0 then
      local l = grouped[card.group] or {}
      grouped[card.group] = l
      l[#l + 1] = c
    end
  end
  local drive = function(w)
    local picks = w.card.picks
    if w.tick == 0 and w.draft.open == 1 and w.draft.n == 0 then
      if starter then own(w, starter) end
      -- The grouped cards this variant owns, on top of those already owned.
      local take = {}
      for g = 1, w.spec.tower.groupN do
        local l, places = grouped[g] or {}, w.spec.tower.groups[g]
        local held = 0
        for c = 1, w.spec.cardN do
          if picks[c] > 0 and w.spec.cards[c].group == g then held = held + 1 end
        end
        local k = 0
        while held < places and k < #l do
          local c = l[1 + ((variant - 1) * places + k) % #l]
          if picks[c] == 0 then
            take[c] = true
            held = held + 1
          end
          k = k + 1
        end
      end
      for c = 1, w.spec.cardN do
        local card = w.spec.cards[c]
        if card.ward == 0 and card.hidden == 0 and (card.group == 0 or picks[c] > 0 or take[c]) then
          while picks[c] < card.maxPicks do own(w, card.id) end
        end
      end
    end
    if w.tick % rotate == 0 then
      local k = w.tick / rotate
      for e = 1, D.ELEMENTS do
        local l = slots[e]
        if l then
          local id = l[1 + k % #l]
          if picks[w.spec.cardIndex[id]] == 0 then own(w, id) end
        end
      end
    end
    if w.draft.open == 1 then
      Sim.queueInput(w, "pick", 0)
    else
      local log, sent = w.inputLog, 0
      for i = 1, log.n do
        if log.kind[i] ~= "pick" then sent = sent + 1 end
      end
      local nextIn = due[sent + 1]
      if nextIn and w.tick >= nextIn.tick then
        local input = nextIn.input
        Sim.queueInput(w, input[1], input[2], input[3])
      end
    end
    if options.step then options.step(w) end
  end
  local ticks = options.ticks or 3000
  if rotate * longest > ticks then ticks = rotate * longest end
  return drive, ticks
end

-- What a run shows: the abilities firing, the statuses put on, the buffs
-- started and the counters moved.
local function observer(spec)
  local seen = { fired = {}, status = {}, buff = {}, counter = {} }
  local start = {}
  for c = 1, spec.counterN do start[c] = spec.counters[c].start end
  local function onEvent(kind, a, b, x, y, val)
    if kind == "shot" or kind == "arc" or kind == "interrupt" then seen.fired[val] = true
    elseif kind == "area" then seen.fired[b] = true
    elseif kind == "status" then seen.status[b] = true
    elseif kind == "buff" and b == 1 then seen.buff[a] = true end
  end
  local after = function(w)
    Sim.drainEvents(w, onEvent)
    for c = 1, spec.counterN do
      if w.ctr.value[c] ~= start[c] then seen.counter[spec.counters[c].id] = true end
    end
  end
  return seen, after
end

-- Counts status evictions: an entry whose status would still run after
-- the step, replaced by another status during it. An entry the step
-- removed on purpose (a mark's last charge spent, a status consumed or
-- removed) announces it with a status event ending on the step's tick;
-- a status that then takes its entry evicts nothing. An entry counts at
-- most once a step, and an enemy the step killed not at all, so a step
-- that evicts twice from one entry counts one. after(w) reads the step's
-- events, then calls andThen(w), which may drain them.
local function pressure(andThen)
  local r = { evictions = 0, fullTicks = 0 }
  local pid, pspec, pend = {}, {}, {}
  local tick = 0
  local SLOTS = World.STATUS_SLOTS
  local function enemies(w, fn)
    local ent = w.ent
    for i = 1, ent.orderN do
      local s = ent.order[i]
      if ent.alive[s] and ent.team[s] == World.TEAM_ENEMY then fn(s) end
    end
  end
  -- The statuses the step removed, as removed[entity id][status id].
  local function removals(w)
    local ev, cap, out = w.events, World.EVENT_CAP, {}
    for j = 0, ev.n - 1 do
      local i = ev.head + j
      if i > cap then i = i - cap end
      if ev.kind[i] == "status" and ev.v[i] == tick then
        local by = out[ev.a[i]] or {}
        out[ev.a[i]] = by
        by[ev.b[i]] = true
      end
    end
    return out
  end
  r.before = function(w)
    local st = w.st
    tick = w.tick
    enemies(w, function(s)
      pid[s] = w.ent.id[s]
      for k = (s - 1) * SLOTS + 1, s * SLOTS do pspec[k], pend[k] = st.spec[k], st.endAt[k] end
    end)
  end
  r.after = function(w)
    local st, specs = w.st, w.spec.statuses
    local removed = removals(w)
    enemies(w, function(s)
      local full = true
      local id = w.ent.id[s]
      for k = (s - 1) * SLOTS + 1, s * SLOTS do
        local now, was = st.spec[k], pspec[k] or 0
        if now == 0 then full = false end
        if pid[s] == id and was > 0 and pend[k] > tick and now > 0 and now ~= was
          and not (removed[id] and removed[id][specs[was].id]) then
          r.evictions = r.evictions + 1
        end
      end
      if full then r.fullTicks = r.fullTicks + 1 end
    end)
    if andThen then andThen(w) end
  end
  return r
end

-- Steps w to limit: before(w), then drive(w), then the step, then
-- after(w). A snapshot taken in before restores to a world that the same
-- drive continues exactly.
local function play(w, limit, drive, after, before)
  while w.status == "running" and w.tick < limit do
    if before then before(w) end
    drive(w)
    Sim.step(w)
    if after then after(w) end
  end
  return w
end

-- Gives every live enemy a million health, so a crowd stays a crowd.
local function hardy(w)
  local ent = w.ent
  for i = 1, ent.orderN do
    local s = ent.order[i]
    if ent.alive[s] and ent.team[s] == World.TEAM_ENEMY then ent.hp[s], ent.maxHp[s] = 1000000, 1000000 end
  end
end

-- The budgets a compiled set uses.
local function budgets(spec)
  local most = spec.tower.modN
  for i = 1, spec.cardN do most = most + spec.cards[i].modN end
  for e = 1, D.ELEMENTS do
    local m = 0
    for i = 1, spec.wardN do
      local w = spec.wards[i]
      if w.elem == e and w.modN > m then m = w.modN end
    end
    most = most + m
  end
  local sizes = {}
  for i = 1, spec.buffN do sizes[i] = spec.buffs[i].modN end
  table.sort(sizes, function(a, b) return a > b end)
  for i = 1, math.min(#sizes, World.BUF_MAX) do most = most + sizes[i] end
  return {
    rows = spec.towerRows, triggers = spec.triggerN, modifiers = most, counters = spec.counterN,
    buffs = spec.buffN, cards = spec.cardN,
  }
end

-- The class's crowd: its first tough content on one far-off spawn, every
-- card owned, then CROWD - 1 enemies of the roster (bosses aside) around
-- the tower, the ultimate and the placeable used, warmed up.
-- The crowd set of class: its tough set of the first ultimate, with one
-- far-off spawn.
local function crowdSet(class)
  local ults = ultimates(ns.Content.sets[class])
  local crowd = toughUlt(class, ults[1] and ults[1].ability)
  crowd.waves = { { at = 0, groups = { { enemy = T.ordinaryEnemy(crowd), count = 1, every = 1, delay = 100000 } } } }
  return crowd
end
ns.Content.sets[T.LEGACY .. "_CROWD"] = crowdSet(T.LEGACY)

local function crowdWorld(class, options)
  local w = Sim.newRun({ seed = 500, keystone = 1, class = class .. "_CROWD" })
  local drive = driver(w.spec, { rotate = options.rotate, inputs = { [5] = { "ult" }, [10] = { "place", 0, 25 * 256 } } })
  drive(w)
  local kinds = {}
  for e = 1, w.spec.enemyN do
    if not Sim.Int.hasBit(w.spec.enemies[e].flags, D.FLAG_BOSS) then kinds[#kinds + 1] = e end
  end
  local live = 0
  for i = 1, w.ent.count do if w.ent.alive[i] then live = live + 1 end end
  for i = 1, CROWD - live do World.spawnEnemy(w, kinds[1 + i % #kinds], (i * 53) % 256) end
  hardy(w)
  play(w, 150, drive, function(v) Sim.drainEvents(v, function() end) end)
  return w
end

local function liveCount(w)
  local n = 0
  for i = 1, w.ent.count do if w.ent.alive[i] then n = n + 1 end end
  return n
end

-- The problems of a class's options, as lines: each key OPTIONS does not
-- list, and gate rules Balance.gateRules refuses, sorted.
local function optionProblems(options)
  local out = {}
  for k in pairs(options) do
    if not OPTIONS[k] then
      local hint = (k == "melee" or k == "ranged") and " (the feel gates' option is feel)" or ""
      out[#out + 1] = ("unknown option %s%s"):format(tostring(k), hint)
    end
  end
  if options.gate ~= nil then
    local ok, err = pcall(T.Balance.gateRules, options.gate)
    if not ok then out[#out + 1] = tostring(err) end
  end
  table.sort(out)
  return out
end

-- A feel gate (Feel.gates): the gate's family, played with its family
-- picker over Feel.GATE_SEEDS seeds (Feel.gateSeeds) at the gate level, fails
-- on every limit of its role it misses. It plays the class's set, or the
-- set options.feelSets names for the family. Returns the stats it read.
local function feelGate(class, options, gate)
  local level = options.gateLevel or 1
  local set = options.feelSets and options.feelSets[gate.family] or class
  local cell = T.Feel.measure(Sim, set, "family" .. gate.family, level, T.Feel.gateSeeds(Sim, set),
    { names = options.families })
  local s = T.Feel.stats(cell)
  local on = set == class and "" or (" on " .. set)
  io.write(("     keystone %d, %d seeds%s: %s\n"):format(level, T.Feel.GATE_SEEDS, on, T.Feel.summary(s)))
  local missed = T.Feel.judge(s, gate)
  check(#missed == 0, table.concat(missed, "; "))
  return s
end

local function register(class, options)
  local problems = optionProblems(options)
  if #problems > 0 then error(class .. ": " .. table.concat(problems, "; "), 0) end
  local content = ns.Content.sets[class]
  local name = T.className(class)
  local ults = ultimates(content)
  local variants = {}
  if #ults == 0 then
    variants[1] = { set = class .. "_ULT0", node = 0 }
    ns.Content.sets[variants[1].set] = toughUlt(class, nil)
  end
  for _, u in ipairs(ults) do
    local v = { set = class .. "_ULT" .. u.node, node = u.node, ability = u.ability }
    variants[#variants + 1] = v
    ns.Content.sets[v.set] = toughUlt(class, u.ability)
  end
  local treeSet = class .. "_TREE"
  ns.Content.sets[treeSet] = toughBase(class)
  ns.Content.sets[class .. "_CROWD"] = crowdSet(class)
  local quiet = options.quiet or {}
  local function test(title, fn, cost) T.test(class .. ": " .. title, fn, class, cost) end

  test("compiles within its budgets and id block", function()
    local spec = Sim.compile(content)
    local b = budgets(spec)
    local parts = {}
    for _, k in ipairs({ "rows", "triggers", "modifiers", "counters", "buffs", "cards" }) do
      parts[#parts + 1] = ("%s %d/%d"):format(k, b[k], BUDGET[k])
      check(b[k] <= BUDGET[k], ("%s: %d over the budget of %d"):format(k, b[k], BUDGET[k]))
    end
    io.write("     " .. table.concat(parts, ", ") .. "\n")
    -- A slot ward that stays until replaced is a state, not a token.
    for _, wd in ipairs(content.wards or {}) do
      if (wd.elem or 0) > 0 and (wd.life or 0) == 0 then
        local look = ns.Content.visual[wd.kind]
        check(look and look.hidden == true, ("ward %.0f: a slot ward's look is hidden"):format(wd.id))
      end
    end
    local mine = T.classSetProblems({ { class = class, content = content, block = T.CLASS_BLOCK[class] } })
    check(#mine == 0, table.concat(mine, "; "))
    local all = T.classSetProblems(T.realSets())
    check(#all == 0, table.concat(all, "; "))
  end)

  test("the tough waves keep every enemy range that the tower's base attack reaches", function()
    local rows, kit = {}, {}
    for _, a in ipairs(content.abilities) do rows[a.id] = a end
    for _, id in ipairs(content.tower.abilities) do kit[id] = true end
    local base = rows[content.tower.abilities[1]]
    local reach = base.range or 0
    local alt = base.orElse and kit[base.orElse] and rows[base.orElse]
    if alt and (alt.range or 0) > reach then reach = alt.range end
    local tough = ns.Content.sets[treeSet].enemies
    for i, e in ipairs(ns.Content.legacy.enemies) do
      local r = e.range or 0
      eq(tough[i].range or 0, r <= reach and r or 0, ("enemy %d: range %d against a reach of %d"):format(e.kind, r, reach))
    end
  end)

  test("every card, node and name has its strings, within their limits", function()
    local keys, L = T.localeKeys()
    local file = "Locales/enUS_" .. name .. ".lua"
    local spec = Sim.compile(content)
    local neutral = {}
    for _, c in ipairs(ns.Content.shared.cards) do neutral[c.id] = true end
    local function has(key, where)
      check(keys[key], key .. " is missing")
      if where then eq(keys[key].file, where, key .. "'s file") end
      return keys[key].text
    end
    for c = 1, spec.cardN do
      local card = spec.cards[c]
      if card.hidden == 0 then
        local id = card.id
        local where = neutral[id] and "Locales/enUS.lua" or file
        local nm, face = has("CARD_" .. id, where), has("CARD_" .. id .. "_FACE", where)
        local tip = keys["CARD_" .. id .. "_TIP"]
        local note = keys["CARD_" .. id .. "_NOTE"]
        if note then
          eq(note.file, where, "CARD_" .. id .. "_NOTE's file")
          check(#note.text > 0 and #note.text <= NOTE_MAX,
            ("%.0f: note %q is empty or over %d characters"):format(id, note.text, NOTE_MAX))
        end
        check(#nm <= NAME_MAX, ("%.0f: name %q is over %d characters"):format(id, nm, NAME_MAX))
        check(#face <= FACE_MAX, ("%.0f: face %q is over %d characters"):format(id, face, FACE_MAX))
        check(face:match("^[%d%+%-]"), ("%.0f: face %q starts with a number or a sign"):format(id, face))
        if tip then check(tip.text ~= nm, id .. ": a tip only where the name shortens it") end
        if card.kind == D.CARD_SPELL and card.maxRank > 1 then
          local numeral = ROMAN[card.maxRank]
          local rankName = nm .. " " .. numeral
          check(#rankName <= RANK_NAME_MAX, ("%.0f: Rank name %q is too long"):format(id, rankName))
          local rankFace = L.RANK_FACE_FMT:format(nm, numeral)
          check(#rankFace <= FACE_MAX, ("%.0f: Rank face %q is too long"):format(id, rankFace))
        end
      end
    end
    has("CLASS_" .. class, file)
    if content.tower.placeable then has("PLACE_" .. class, file) end
    local branches = {}
    for _, node in ipairs(content.tree or {}) do
      has("NODE_" .. class .. "_" .. node.id, file)
      has("NODE_" .. class .. "_" .. node.id .. "_FACE", file)
      if node.branch then branches[node.branch] = true end
    end
    for b in pairs(branches) do has("BRANCH_" .. class .. "_" .. b, file) end
    for id in pairs(ns.Content.towerAbility and ns.Content.towerAbility[class] or {}) do
      has("ABILITY_" .. class .. "_" .. id, file)
    end
    local stray = T.strayLocaleKeys(class, content, keys, file)
    check(#stray == 0, file .. " sets keys not of the class's: " .. table.concat(stray, ", "))
  end)

  test("tough runs, one per ultimate, fire every ability and touch every status, buff and counter", function()
    local inv = inventory(content)
    local fired, touched = {}, { status = {}, buff = {}, counter = {} }
    local report
    for i, v in ipairs(variants) do
      local w = Sim.newRun({ seed = 3, keystone = 1, class = v.set })
      local drive, ticks = driver(w.spec, options, i)
      local seen, observe = observer(w.spec)
      local pr = i == 1 and pressure(observe) or nil
      play(w, ticks, drive, pr and pr.after or observe, pr and pr.before)
      eq(w.status, "running", v.set .. ": the run stands to the end")
      eq(w.events.dropped, 0, v.set .. ": events dropped")
      eq(w.cache.trq.dropped, 0, v.set .. ": trigger queue entries dropped")
      eq(w.cache.delayDropped, 0, v.set .. ": delayed actions dropped")
      for id in pairs(seen.fired) do fired[id] = true end
      for k in pairs(touched) do
        for id in pairs(seen[k]) do touched[k][id] = true end
      end
      if v.ability then check(seen.fired[v.ability], v.set .. ": the ultimate " .. v.ability .. " fires") end
      if pr then report = pr end
    end
    local missing = {}
    for _, id in ipairs(list(inv.other)) do
      if not fired[id] and not quiet[id] then missing[#missing + 1] = "ability " .. id end
    end
    for _, kind in ipairs({ "status", "buff", "counter" }) do
      local all = kind == "status" and content.statuses or kind == "buff" and content.buffs or content.counters
      for _, x in ipairs(all or {}) do
        if not touched[kind][x.id] and not (options.untouched or {})[kind .. ":" .. x.id] then
          missing[#missing + 1] = kind .. " " .. x.id
        end
      end
    end
    check(#missing == 0, "never reached: " .. table.concat(missing, ", "))
    io.write(("     status pressure: %d evictions, %d enemy-ticks with every entry taken\n")
      :format(report.evictions, report.fullTicks))
  end, 1)

  for vi, v in ipairs(variants) do
    test("a tough run is deterministic and restores exactly (" .. v.set .. ")", function()
      local LIMIT = 2600
      local function make(seed) return Sim.newRun({ seed = seed, keystone = 1, class = v.set }) end
      local drain = function(w) Sim.drainEvents(w, function() end) end
      local drive = driver(make(5).spec, options, vi)
      local a, b = play(make(5), LIMIT, drive, drain), play(make(5), LIMIT, drive, drain)
      eq(Sim.hash(a), Sim.hash(b), "same seed, same run")
      local hashes, snaps = {}, {}
      play(make(6), LIMIT, drive, drain, function(w)
        local t = w.tick
        if w.draft.open == 1 or t % 197 == 13 or (t >= 400 and t <= 820 and t % 83 == 0) then
          snaps[t] = Sim.snapshot(w)
        end
        if t % 5 == 0 then hashes[t] = Sim.hash(w) end
      end)
      local restores = 0
      for _, t in ipairs(list(snaps)) do
        local str = snaps[t]
        local back = assert(Sim.restore(str))
        eq(Sim.snapshot(back), str, "re-snapshot at " .. t)
        play(back, math.min(t + 150, LIMIT), drive, drain, function(w)
          if w.tick % 5 == 0 and hashes[w.tick] then
            eq(Sim.hash(w), hashes[w.tick], "restored at " .. t .. ", tick " .. w.tick)
          end
        end)
        restores = restores + 1
      end
      check(restores >= 15, "restores: " .. restores)
    end, 3.5)
  end

  test("step() allocates no memory with every card at " .. CROWD .. " entities", function()
    local w = crowdWorld(class, options)
    local kb = T.allocatedKB(function()
      for _ = 1, 1000 do if w.status == "running" then Sim.step(w) end end
    end)
    eq(w.status, "running", "the crowd stands")
    check(kb == 0, ("step allocated %.3f KB over 1000 ticks"):format(kb))
    eq(w.cache.trq.dropped, 0, "trigger queue entries dropped")
    eq(w.cache.delayDropped, 0, "delayed actions dropped")
  end, 1)

  test("the tick at " .. CROWD .. " entities stays within " .. PERF_FAIL .. " times the legacy set's", function()
    local mine = crowdWorld(class, options)
    local ref = crowdWorld(T.LEGACY, T.LEGACY_OPTIONS)
    local t, tr = 0, 0
    for _ = 1, 4 do
      local t0 = os.clock()
      for _ = 1, 100 do Sim.step(mine) end
      t = t + os.clock() - t0
      t0 = os.clock()
      for _ = 1, 100 do Sim.step(ref) end
      tr = tr + os.clock() - t0
    end
    local per = t * 1000 / 400
    eq(mine.cache.trq.dropped, 0, "trigger queue entries dropped")
    eq(mine.cache.delayDropped, 0, "delayed actions dropped")
    local perRef = tr * 1000 / 400
    local ratio = per / perRef
    io.write(("     %.3f ms per tick (the legacy set's %.3f ms, x%.2f), %d live at the end%s\n")
      :format(per, perRef, ratio, liveCount(mine), ratio > PERF_WARN and "; over x" .. PERF_WARN or ""))
    check(ratio <= PERF_FAIL, ("x%.2f the legacy set's tick is over x%d"):format(ratio, PERF_FAIL))
  end, 1)

  -- A class on the roster: always-Skip loses each of the first
  -- GATE_SKIP_SEEDS on waves 8-14, and random wins at most randomGate of
  -- the first RANDOM_SEEDS. A careless draft is meant to lose there, and a
  -- class's full balance gate is tools/gate.sh.
  if content.waves == ns.Content.roster.waves then
    test("an always-Skip run loses on waves 8-14 and a random one wins at most its share", function()
      check(not options.noSkipGate, "noSkipGate is for a class off the roster")
      local limit = randomGate(options)
      local level = options.gateLevel or 1
      local ends = {}
      for i = 1, GATE_SKIP_SEEDS do
        local seed = 1000 + 7919 * i
        local r = T.Balance.play(Sim, class, "skip", level, seed)
        eq(r.status, "lost", "Skip, seed " .. seed)
        check(r.wave >= 8 and r.wave <= 14, ("Skip, seed %d: ends on wave %d, outside 8-14"):format(seed, r.wave))
        ends[i] = r.wave
      end
      local wins, won = 0, {}
      for i = 1, RANDOM_SEEDS do
        local seed = 1000 + 7919 * i
        if T.Balance.play(Sim, class, "random", level, seed).status == "won" then
          wins = wins + 1
          won[#won + 1] = seed
        end
      end
      io.write(("     keystone %d: always-Skip loses %d of %d, on waves %s; random wins %d of %d (at most %d)\n")
        :format(level, GATE_SKIP_SEEDS, GATE_SKIP_SEEDS, table.concat(ends, " "), wins, RANDOM_SEEDS, limit))
      check(wins <= limit, ("random wins %d of %d, over %d; won seeds %s")
        :format(wins, RANDOM_SEEDS, limit, table.concat(won, ", ")))
    end, RANDOM_COST)
  else
    test("an always-Skip run loses and a greedy one wins", function()
      if options.noSkipGate then
        io.write("     not run: " .. options.noSkipGate .. "\n")
        return
      end
      local level = options.gateLevel or 1
      local deepest = 0
      for i = 1, GATE_SKIP_SEEDS do
        local seed = 1000 + 7919 * i
        local r = T.Balance.play(Sim, class, "skip", level, seed)
        eq(r.status, "lost", "Skip, seed " .. seed)
        if r.wave > deepest then deepest = r.wave end
      end
      local wins, lost = 0, {}
      for i = 1, GATE_SEEDS do
        local seed = 1000 + 7919 * i
        if T.Balance.play(Sim, class, "greedy", level, seed).status == "won" then
          wins = wins + 1
        else
          lost[#lost + 1] = seed
        end
      end
      io.write(("     keystone %d: always-Skip loses %d of %d, by wave %d; greedy wins %d of %d (at least %d)\n")
        :format(level, GATE_SKIP_SEEDS, GATE_SKIP_SEEDS, deepest, wins, GATE_SEEDS, GATE_WINS))
      check(wins >= GATE_WINS, ("greedy wins %d of %d, under %d; lost seeds %s")
        :format(wins, GATE_SEEDS, GATE_WINS, table.concat(lost, ", ")))
    end, 9)
  end

  test("runs that spend Refresh and Banish replay from their log and resume by log index", function()
    local spent = { refresh = 0, banish = 0 }
    for f = 1, 3 do
      local saves, spec = {}, nil
      local logged = 0
      local r = T.Balance.play(Sim, class, "family" .. f, 1, SPEND_SEED, { keep = SPEND_KEEP }, {
        place = true, spend = true, names = options.families,
        start = function(w) spec = w.spec end,
        after = function(w)
          local log = w.inputLog
          if log.n > logged and w.draft.open == 1 then
            local kind = log.kind[log.n]
            if kind == "refresh" or kind == "banish" then saves[#saves + 1] = { s = Sim.snapshot(w), n = log.n } end
          end
          logged = log.n
        end,
      })
      local w = r.world
      local what = ("family%d"):format(f)
      spent.refresh, spent.banish = spent.refresh + r.refreshes, spent.banish + r.banishes
      eq(#saves, r.refreshes + r.banishes, what .. ": a save after each draft input")
      local final = Sim.hash(w)
      local log = T.logInputs(w)
      -- The replay: before each step, every entry of the world's tick.
      local h = { seed = w.header.seed, keystone = w.header.keystone, class = class, keep = SPEND_KEEP }
      local p = Sim.newRun(h)
      local cursor, refusedN = 1, 0
      while p.status == "running" and p.tick < T.Balance.LIMIT do
        while cursor <= #log and log[cursor][1] <= p.tick do
          local e = log[cursor]
          if e[1] ~= p.tick or not Sim.queueInput(p, e[2], e[3], e[4]) then refusedN = refusedN + 1 end
          cursor = cursor + 1
        end
        -- A draft left with nothing queued never advances.
        if p.draft.open == 1 and p.queue.n == 0 then break end
        Sim.step(p)
        Sim.drainEvents(p, function() end)
      end
      eq(refusedN, 0, what .. ": log entries refused on replay")
      eq(p.status .. " " .. p.tick, w.status .. " " .. w.tick, what .. ": the replay's end")
      eq(Sim.hash(p), final, what .. ": the replay's hash")
      for _, sv in ipairs(saves) do
        local back = assert(Sim.restore(sv.s, function() return spec end))
        T.runToEnd(back, log, T.Balance.LIMIT, sv.n + 1)
        eq(Sim.hash(back), final, what .. ": resumed at log entry " .. (sv.n + 1))
      end
    end
    io.write(("     uses spent: %d refreshes, %d banishes\n"):format(spent.refresh, spent.banish))
    check(spent.refresh >= 1, "a Refresh spent")
    check(spent.banish >= 1, "a Banish spent")
  end, 6)

  test("a run with Refresh and Banish ranks that spends none plays as one without them", function()
    local function played(picker, loadout)
      local out = {}
      -- The events every step drains, through the Sim the run is given.
      local seen = setmetatable({
        drainEvents = function(w, fn)
          Sim.drainEvents(w, function(kind, a, b, x, y, v)
            out[#out + 1] = ("%s %.0f %.0f %.0f %.0f %.0f"):format(kind, a, b, x, y, v)
            fn(kind, a, b, x, y, v)
          end)
        end,
      }, { __index = Sim })
      local r = T.Balance.play(seen, class, picker, 1, IDENTITY_SEED, loadout, { place = true, names = options.families })
      return r, out
    end
    for _, picker in ipairs({ "family1", "family2", "family3", "random" }) do
      local a, ea = played(picker, { keep = SPEND_KEEP })
      local b, eb = played(picker, nil)
      eq(a.refreshes + a.banishes, 0, picker .. ": no use spent")
      eq(a.world.draft.refresh .. " " .. a.world.draft.banish, "3 3", picker .. ": the uses kept")
      eq(a.status .. " " .. a.tick .. " " .. a.hp, b.status .. " " .. b.tick .. " " .. b.hp, picker .. ": the end")
      eq(table.concat(a.picks, ","), table.concat(b.picks, ","), picker .. ": the picks")
      eq(#ea, #eb, picker .. ": the events drained")
      for i = 1, #ea do
        if ea[i] ~= eb[i] then eq(ea[i], eb[i], picker .. ": event " .. i) end
      end
    end
  end, 3)

  -- The feel gates: one per family the feel option names.
  for _, gate in ipairs(T.Feel.gates(options)) do
    local fname = (options.families or {})[gate.family] or ("family" .. gate.family)
    test(("feel gate: %s holds the %s limits"):format(fname, gate.role), function()
      feelGate(class, options, gate)
    end, FEEL_COST)
  end

  test("every tree node's ability fires in a tough run that owns the whole tree", function()
    local nodes, all = content.tree or {}, 0
    for _, node in ipairs(nodes) do all = all + 2 ^ (node.id - 1) end
    local runs = {}
    local any = {}
    for i, u in ipairs(#ults > 0 and ults or { { node = 0 } }) do
      local w = Sim.newRun({ seed = 3, keystone = 1, class = treeSet, nodes = all, ult = u.node })
      local drive, ticks = driver(w.spec, options, i)
      local seen, observe = observer(w.spec)
      play(w, ticks, drive, observe)
      runs[u.node] = seen.fired
      for id in pairs(seen.fired) do any[id] = true end
    end
    local missing = {}
    for _, node in ipairs(nodes) do
      for _, a in ipairs(node.abilities or {}) do
        if not any[a] and not quiet[a] then missing[#missing + 1] = ("node %d's ability %d"):format(node.id, a) end
      end
      if node.ultimate and not runs[node.id][node.ultimate] then
        missing[#missing + 1] = ("node %d's ultimate %d"):format(node.id, node.ultimate)
      end
      if node.placeable and not any[content.tower.placeable] then
        missing[#missing + 1] = ("node %d's placeable %d"):format(node.id, content.tower.placeable)
      end
    end
    check(#missing == 0, "never fired: " .. table.concat(missing, ", "))
  end, 1)
end

return register, driver, pressure, feelGate, optionProblems, crowdWorld, randomGate
