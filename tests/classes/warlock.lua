-- The Warlock's tests: options for the generic class tests, and its own
-- tests. See docs/classes.md and docs/classes/warlock.md.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local World, Buff = Sim.World, Sim.Buff
local eq, check, own = T.eq, T.check, T.own

local SUB = World.SUB
local BP = D.BP
-- Ability, status, buff, counter, ward and pet ids of Content/Warlock.lua.
local SHADOW_BOLT, DEATH_COIL, EXHAUSTION, EXH_PULSE = 8001, 8002, 8003, 8004
local ULT_DOOM, ULT_INFERNO, ULT_HELLFIRE = 8005, 8006, 8007
local DG_BOLT, INF_METEOR, INF_IMMOLATION, INF_SLAM, HF_PULSE = 8011, 8012, 8013, 8014, 8015
local CORRUPTION, AGONY, SIPHON, DRAIN, WRACK, SEED, SEED_BURST, ELEM_CURSE = 8020, 8021, 8022, 8023, 8024,
  8025, 8026, 8027
local IMP_FIREBOLT, VW_TORMENT, VW_HIT, SU_LASH, FH_LOCK, FH_BITE = 8041, 8043, 8044, 8046, 8048, 8049
local FG_CLEAVE, FG_INTERCEPT, SEARING, WILD_IMPS, HAND_BURST, WILD_FIREBOLT, IMP_THORNS = 8051, 8052, 8053,
  8054, 8055, 8056, 8057
local IMMOLATE, CONFLAG, SHADOWBURN, SOUL_FIRE, RAIN_PULSE = 8070, 8071, 8072, 8073, 8075
local HAVOC, RECKLESS, DAZE, PYRO_STUN, INCINERATE = 8076, 8077, 8078, 8079, 8080
local CORRUPTION_DOT, AGONY_DOT, SIPHON_DOT, WRACK_DOT, SEED_ST = 8401, 8402, 8403, 8404, 8405
local ELEM_ST, DOOM_ST, BRAND, IMMOLATE_DOT = 8406, 8407, 8409, 8410
local HAVOC_ST, RECKLESS_ST, VULN = 8412, 8413, 8414
local HF_BUFF, SF_SHADOW, SF_FIRE = 8451, 8452, 8453
local SHARDS = 8501
local W_EXHAUST, W_RAIN, W_IMP, W_SACRIFICE = 8601, 8602, 8603, 8608
local P_IMP, P_VOID, P_SUCC, P_FELH, P_FELGUARD = 8701, 8702, 8703, 8704, 8705
local P_WILD, P_INFERNAL, P_DOOMGUARD = 8706, 8707, 8708
-- Cards.
local C_CORRUPTION, C_AGONY, C_SIPHON, C_DRAIN, C_WRACK, C_SEED = 172, 980, 18265, 1120, 1316697, 27243
local C_ELEMENTS, C_PANDEMIC, C_NIGHTFALL, C_SOUL_SIPHON, C_GRIM_REACH = 440892, 427712, 18094, 17804, 18218
local C_SWIFT, C_HARVEST = 17810, 437032
local C_IMP, C_VOID, C_SUCC, C_FELH, C_SACRIFICE, C_SEARING, C_HAND = 688, 697, 712, 691, 18788, 5676, 105174
local C_BRAND, C_UNHOLY, C_DEMONOLOGIST, C_IMPROVED_IMP, C_FELGUARD, C_KNOWLEDGE = 1293695, 18769, 23785,
  18694, 427733, 412732
local C_IMMOLATE, C_CONFLAG, C_SHADOWBURN, C_SOUL_FIRE, C_RAIN, C_HAVOC = 348, 1293817, 17877, 6353, 5740,
  1225228
local C_RECKLESS, C_RUIN, C_AFTERMATH, C_VULN, C_PYRO, C_INCINERATE, C_SHADOW_FLAME = 704, 17959, 18119, 17793,
  18073, 412758, 426316
-- Roster spec indices, in the roster's order: the forager, the hunter,
-- the skeleton, the banshee and Rattlegore.
local SWARMER, HUNTER, SKELETON, CASTER, ELITE = 1, 3, 6, 9, 13
-- The control event's slow and stun kinds.
local CTL_SLOW, CTL_STUN = 1, 3
-- The Demon, Curse and Bane slots.
local DEMON, CURSE, BANE = D.EARTH, D.FIRE_ELEM, D.WATER

-- The entry of id in list kind of the Warlock's content.
local function row(kind, id)
  for _, e in ipairs(ns.Content.sets.WARLOCK[kind]) do
    if e.id == id then return e end
  end
  error("no " .. kind .. " entry " .. id)
end

-- The Warlock with a tower that does not fall, no crits, no point cap and
-- one far-off spawn: the board holds only the enemies a test parks. It
-- opens on no starter draft and has room for every spell card. Mute,
-- Shadow Bolt finds no target, so a test sees its other spells alone.
-- Rain of Fire and its kit card stay off the board unless rain is set.
local function quiet(mute, critBp, rain)
  local c = T.deepCopy(ns.Content.sets.WARLOCK)
  c.tower.hp, c.tower.spellSlots = 2000000, 8
  if not rain then
    c.tower.totems = nil
    for i = #c.cards, 1, -1 do
      if c.cards[i].id == C_RAIN then table.remove(c.cards, i) end
    end
  end
  c.tower.mods = { { stat = D.M_CRIT, value = -500 + (critBp or 0) } }
  for _, k in ipairs(c.cards) do k.starter = nil end
  c.rules.rareDraft, c.rules.pointsPerLevel = nil, nil
  c.waves = { { at = 0, groups = { { enemy = T.ordinaryEnemy(c), count = 1, every = 1,
    delay = 100000 } } } }
  if mute then
    for _, a in ipairs(c.abilities) do
      if a.id == SHADOW_BOLT then a.sel = { { filter = D.F_MARK, score = D.S_NEAREST, param = 128 } } end
    end
  end
  return c
end
ns.Content.sets.WARLOCK_QUIET = quiet()
ns.Content.sets.WARLOCK_MUTE = quiet(true)
-- Every hit crits.
ns.Content.sets.WARLOCK_CRIT = quiet(false, 10000)
ns.Content.sets.WARLOCK_MUTE_CRIT = quiet(true, 10000)
-- Mute, with Rain of Fire around the tower.
ns.Content.sets.WARLOCK_RAIN = quiet(true, nil, true)

local function bits(ids)
  local n = 0
  for _, id in ipairs(ids or {}) do n = n + 2 ^ (id - 1) end
  return n
end

-- A run past its starter draft.
local function run(class, nodes, ult)
  local w = Sim.newRun({ seed = 7, keystone = 1, class = class or "WARLOCK_QUIET", nodes = bits(nodes), ult = ult or 0 })
  w.draft.n = 1
  return w
end

-- Spawns roster enemy e and parks it at (x, y) arena units, standing still,
-- with hp health (a million by default).
local function park(w, e, x, y, hp)
  local s = World.spawnEnemy(w, e, 0)
  local ent = w.ent
  ent.x[s], ent.y[s] = x * SUB, y * SUB
  ent.dist[s], ent.speed[s] = 0, 0
  ent.hp[s], ent.maxHp[s] = hp or 1000000, hp or 1000000
  return s
end

-- Steps w until tick limit, skipping every draft and calling
-- fn(kind, a, b, x, y, v, tick) for each event.
local function playTo(w, limit, fn)
  while w.status == "running" and w.tick < limit do
    local t = w.tick
    if w.draft.open == 1 then Sim.queueInput(w, "pick", 0) end
    Sim.step(w)
    Sim.drainEvents(w, function(kind, a, b, x, y, v) if fn then fn(kind, a, b, x, y, v, t) end end)
  end
end

-- The ticks at which ability id fired, through its shot, arc, interrupt
-- or area events, until tick limit.
local function firings(w, limit, id)
  local out = {}
  playTo(w, limit, function(kind, a, b, x, y, v, t)
    if ((kind == "shot" or kind == "arc" or kind == "interrupt") and v == id) or (kind == "area" and b == id) then
      out[#out + 1] = t
    end
  end)
  return out
end

-- Steps w until tick limit; every hit on enemy slot s, as "tick:amount".
local function hitsOn(w, limit, s)
  local tid, out = w.ent.id[s], {}
  playTo(w, limit, function(kind, a, b, x, y, v, t)
    if kind == "hit" and b == tid then out[#out + 1] = t .. ":" .. (v - v % 2) / 2 end
  end)
  return table.concat(out, " ")
end

-- Steps w until tick limit; the hits on enemy slot s that follow a shot or
-- an area of ability id, as amounts.
local function hitsBy(w, limit, s, id)
  local tid = w.ent.id[s]
  local cur, out = nil, {}
  playTo(w, limit, function(kind, a, b, x, y, v, t)
    if kind == "shot" or kind == "interrupt" or kind == "arc" then cur = v
    elseif kind == "area" then cur = b
    elseif kind == "hit" and b == tid and cur == id then out[#out + 1] = (v - v % 2) / 2 end
  end)
  return out
end

-- Steps w until tick limit; for each control event of kind on enemy slot
-- s, its length: the end tick less the tick it came in.
local function controls(w, limit, s, ctl)
  local id, out = w.ent.id[s], {}
  playTo(w, limit, function(kind, a, b, x, y, v, t)
    if kind == "control" and a == id and b == ctl then out[#out + 1] = v - t end
  end)
  return out
end

-- Stacks of status id on slot s (0: none).
local function stacksOf(w, s, id)
  local p = w.spec.statusIndex[id]
  local base = (s - 1) * World.STATUS_SLOTS
  for k = 1, World.STATUS_SLOTS do
    if w.st.spec[base + k] == p then return w.st.stacks[base + k] end
  end
  return 0
end

-- Live pets of pet spec id.
local function petsOf(w, id)
  local p, n, ent = w.spec.petIndex[id], 0, w.ent
  for s = 1, ent.count do
    if ent.alive[s] and ent.team[s] == World.TEAM_KEEP and ent.kind[s] == w.spec.pets[p].kind then n = n + 1 end
  end
  return n
end

-- The slot of the first live pet of pet spec id, or 0.
local function petSlot(w, id)
  local p, ent = w.spec.petIndex[id], w.ent
  for s = 1, ent.count do
    if ent.alive[s] and ent.team[s] == World.TEAM_KEEP and ent.kind[s] == w.spec.pets[p].kind then return s end
  end
  return 0
end

local function shards(w) return w.ctr.value[w.spec.counterIndex[SHARDS]] end
local function setShards(w, v) w.ctr.value[w.spec.counterIndex[SHARDS]] = v end
local function picks(w, id) return w.card.picks[w.spec.cardIndex[id]] end
local function buffUp(w, id) return Buff.up(w, w.spec.buffIndex[id]) end

local function valid(w, id, rank)
  local n = w.draft.n
  if n == 0 then w.draft.n = 1 end
  local ok = Sim.Draft.valid(w, w.spec.cardIndex[id], rank or 0)
  w.draft.n = n
  return ok
end

-- Leaves slot s 1 health: its next hit kills it.
local function kill(w, s) w.ent.hp[s] = 1 end

-- Enemy slot e deals amount to slot s, and its triggers follow.
local function strike(w, e, s, amount) Sim.Effect.damage(w, e, s, amount, 0) end

-- The ticks at which a pet of pet spec id appears, until tick limit.
local function arrivals(w, limit, id)
  local kind, out = w.spec.pets[w.spec.petIndex[id]].kind, {}
  playTo(w, limit, function(k, a, b, x, y, v, t) if k == "spawn" and b == kind then out[#out + 1] = t end end)
  return out
end

local tests = {
  { "Shadow Bolt: 90 Shadow at the nearest enemy every 1.5 s", function()
    local w = run()
    local s = park(w, SWARMER, 0, 40)
    eq(hitsOn(w, 100, s), "0:90 30:90 60:90 90:90", "four bolts")
    -- The nearest, over a farther and tougher enemy.
    w = run()
    s = park(w, SWARMER, 0, 20, 5000)
    park(w, ELITE, 0, -50)
    eq(hitsOn(w, 40, s), "0:90 30:90", "the nearer of two")
    for _, case in ipairs({ { y = 60, n = 2 }, { y = 62, n = 0 } }) do
      w = run()
      park(w, SWARMER, 0, case.y)
      eq(#firings(w, 40, SHADOW_BOLT), case.n, "Shadow Bolt at " .. case.y)
    end
  end },

  { "Death Coil interrupts a caster, stuns it 3 s and heals the tower by its damage, every 15 s", function()
    local w = run("WARLOCK_MUTE")
    park(w, CASTER, 0, 30)
    w.ent.hp[w.towerSlot] = 1000
    local seen = {}
    playTo(w, 400, function(kind, a, b, x, y, v, t)
      if kind == "interrupt" and v == DEATH_COIL then seen[#seen + 1] = "coil@" .. t end
      if kind == "heal" then seen[#seen + 1] = "heal:" .. v end
      if kind == "control" and b == CTL_STUN then seen[#seen + 1] = "stun:" .. (v - t) end
    end)
    eq(table.concat(seen, " ", 1, 3), "coil@0 heal:81 stun:61", "the coil, its leech and its stun")
    for _, case in ipairs({ { y = 60, n = 1 }, { y = 62, n = 0 } }) do
      w = run("WARLOCK_MUTE")
      park(w, CASTER, 0, case.y)
      local n = 0
      playTo(w, 50, function(kind, a, b, x, y, v) if kind == "interrupt" and v == DEATH_COIL then n = 1 end end)
      eq(n, case.n, "Death Coil at " .. case.y)
    end
  end },

  { "a death gives a tenth of a soul shard, up to 5 shards", function()
    local w = run("WARLOCK_MUTE")
    local e = park(w, SWARMER, 0, 40)
    local s = park(w, SWARMER, 0, 45, 10)
    strike(w, e, s, 100)
    playTo(w, w.tick + 1)
    eq(shards(w), 1, "a tenth")
    setShards(w, 50)
    s = park(w, SWARMER, 0, 45, 10)
    strike(w, e, s, 100)
    playTo(w, w.tick + 1)
    eq(shards(w), 50, "the cap holds")
  end },

  -- Affliction.
  { "Corruption: four ticks of 36 over 12 s, then a fresh one; a new foe per 1.5 s, the farthest first", function()
    local w = run("WARLOCK_MUTE")
    own(w, C_CORRUPTION)
    local s = park(w, SWARMER, 0, 40)
    eq(hitsOn(w, 310, s), "60:36 120:36 180:36 240:36 300:36", "the ticks")
    w = run("WARLOCK_MUTE")
    own(w, C_CORRUPTION)
    local near, mid, far = park(w, SWARMER, 0, 40), park(w, SWARMER, 0, 45), park(w, SWARMER, 0, 50)
    local order = {}
    for _, t in ipairs({ 1, 31, 61 }) do
      playTo(w, t)
      order[#order + 1] = stacksOf(w, near, CORRUPTION_DOT) .. stacksOf(w, mid, CORRUPTION_DOT)
        .. stacksOf(w, far, CORRUPTION_DOT)
    end
    eq(table.concat(order, " "), "001 011 111", "the farthest, then the next")
    eq(table.concat(firings(w, 100, CORRUPTION), " "), "", "none while every enemy has it")
  end },

  { "Bane of Agony builds up over 24 s: one stack, two, then three", function()
    local w = run("WARLOCK_MUTE")
    own(w, C_AGONY)
    local s = park(w, SWARMER, 0, 40)
    eq(hitsOn(w, 570, s), "80:17 160:34 240:51 320:51 400:51 480:51 560:17", "the ticks, then a fresh one")
    eq(w.elem.spec[BANE] > 0, true, "Agony holds the Bane slot")
    -- Corruption's casts never restart it.
    w = run("WARLOCK_MUTE")
    own(w, C_AGONY)
    own(w, C_CORRUPTION)
    s = park(w, SWARMER, 0, 40)
    local stacks = {}
    for t = 1, 401, 80 do
      playTo(w, t)
      stacks[#stacks + 1] = stacksOf(w, s, AGONY_DOT)
    end
    eq(table.concat(stacks, " "), "1 2 3 3 3 3", "stacks for each tick")
  end },

  { "Siphon Life: 21 Shadow every 3 s for 30 s, each tick healing the tower by 15", function()
    local w = run("WARLOCK_MUTE")
    own(w, C_SIPHON)
    local s = park(w, SWARMER, 0, 40)
    w.ent.hp[w.towerSlot] = 1000
    local heals = {}
    playTo(w, 200, function(kind, a, b, x, y, v, t) if kind == "heal" then heals[#heals + 1] = t .. ":" .. v end end)
    eq(table.concat(heals, " "), "60:15 120:15 180:15", "the heals")
    eq(hitsOn(w, 610, s), "240:21 300:21 360:21 420:21 480:21 540:21 600:21", "ten ticks, then a fresh one")
  end },

  { "Drain Soul hits three times as hard under 20%; its kill gives a shard, Soul Harvest a second", function()
    local w = run("WARLOCK_MUTE")
    own(w, C_DRAIN)
    local s = park(w, SWARMER, 0, 40)
    eq(hitsOn(w, 50, s), "0:27 20:27 40:27", "27 every second")
    w.ent.hp[s] = 200000
    eq(hitsOn(w, 90, s), "60:81 80:81", "81 under 20%")
    w = run("WARLOCK_MUTE")
    own(w, C_DRAIN)
    park(w, SWARMER, 0, 40, 20)
    playTo(w, 5)
    eq(shards(w), 11, "a shard and the death's tenth")
    w = run("WARLOCK_MUTE", { 1, 2, 3 })
    own(w, C_DRAIN)
    own(w, C_HARVEST)
    park(w, SWARMER, 0, 40, 20)
    playTo(w, 5)
    eq(shards(w), 21, "two shards with Soul Harvest")
    for _, case in ipairs({ { y = 50, n = 3 }, { y = 52, n = 0 } }) do
      w = run("WARLOCK_MUTE")
      own(w, C_DRAIN)
      park(w, SWARMER, 0, case.y)
      eq(#firings(w, 60, DRAIN), case.n, "Drain Soul at " .. case.y)
    end
  end },

  { "Wrack: 54 Shadow every second for 6 s; its target takes 20% more from the tower's ticks", function()
    local w = run("WARLOCK_MUTE")
    own(w, C_CORRUPTION)
    own(w, C_WRACK)
    local s = park(w, SWARMER, 0, 40)
    eq(hitsOn(w, 250, s), "20:54 40:54 60:43 60:54 80:54 100:54 120:43 120:54 180:36 240:36",
      "Wrack's ticks and the Corruption ticks it raises")
    -- Ticks only: Drain Soul's hits are not raised.
    w = run("WARLOCK_MUTE")
    own(w, C_WRACK)
    own(w, C_DRAIN)
    s = park(w, SWARMER, 0, 40)
    eq(table.concat(hitsBy(w, 50, s, DRAIN), " "), "27 54 27 54 27", "Drain Soul's 27 among Wrack's ticks")
    -- The enemy with three of the tower's damage-over-time effects, over
    -- a nearer one with one.
    w = run("WARLOCK_MUTE")
    local near = park(w, SWARMER, 0, 30)
    local far = park(w, SWARMER, 0, 55)
    Sim.Effect.applyStatus(w, near, w.spec.statusIndex[CORRUPTION_DOT], 0, 1000, 1)
    for _, id in ipairs({ CORRUPTION_DOT, AGONY_DOT, SIPHON_DOT }) do
      Sim.Effect.applyStatus(w, far, w.spec.statusIndex[id], 0, 1000, 1)
    end
    own(w, C_WRACK)
    playTo(w, 3)
    eq(stacksOf(w, near, WRACK_DOT) .. " " .. stacksOf(w, far, WRACK_DOT), "0 1", "Wrack on the one with three")
  end },

  { "Seed of Corruption: a shard, then a 108 burst within 15 that spreads Corruption", function()
    local w = run("WARLOCK_MUTE")
    own(w, C_SEED)
    setShards(w, 15)
    local s = park(w, SWARMER, 0, 40)
    local near = park(w, SWARMER, 10, 40)
    local far = park(w, SWARMER, 0, 60)
    eq(table.concat(firings(w, 50, SEED), " "), "0", "one seed")
    eq(shards(w), 5, "a shard spent")
    eq(hitsOn(w, 130, s), "120:108", "the burst when the fuse runs out")
    eq(stacksOf(w, near, CORRUPTION_DOT), 1, "Corruption within 15")
    eq(stacksOf(w, far, CORRUPTION_DOT), 0, "none 20 away")
    -- The host's death bursts it early.
    w = run("WARLOCK_MUTE")
    own(w, C_SEED)
    setShards(w, 10)
    s = park(w, SWARMER, 0, 40)
    near = park(w, SWARMER, 10, 40)
    playTo(w, 5)
    strike(w, near, s, 10000000)
    eq(hitsOn(w, 10, near), "5:108", "the burst at the host's death")
    -- The healthiest enemy, over a nearer one.
    w = run("WARLOCK_MUTE")
    own(w, C_SEED)
    setShards(w, 10)
    near = park(w, SWARMER, 0, 30, 500000)
    s = park(w, SWARMER, 0, 55)
    playTo(w, 3)
    eq(stacksOf(w, near, SEED_ST) .. " " .. stacksOf(w, s, SEED_ST), "0 1", "the seed on the healthiest")
  end },

  { "Nightfall: 4% of Corruption ticks loose a free Shadow Bolt", function()
    local w = run("WARLOCK_MUTE")
    own(w, C_CORRUPTION)
    own(w, C_NIGHTFALL)
    park(w, SWARMER, 0, 40)
    local n = #firings(w, 20000, SHADOW_BOLT)
    check(n >= 6 and n <= 22, "free bolts over 333 ticks: " .. n)
  end },

  { "Grim Reach: a Corrupted death passes its Corruption, time left, to a foe within 25", function()
    local w = run("WARLOCK_MUTE")
    own(w, C_CORRUPTION)
    own(w, C_GRIM_REACH)
    local s = park(w, SWARMER, 0, 50)
    local near = park(w, SWARMER, 0, 74)
    playTo(w, 30)
    kill(w, s)
    eq(hitsOn(w, 300, near), "120:36 180:36 240:36", "the ticks left")
    w = run("WARLOCK_MUTE")
    own(w, C_CORRUPTION)
    own(w, C_GRIM_REACH)
    s = park(w, SWARMER, 0, 50)
    local far = park(w, SWARMER, 0, 78)
    playTo(w, 30)
    kill(w, s)
    eq(hitsOn(w, 300, far), "", "28 away: no jump")
  end },

  { "Elemental Curse: cursed foes take 15% more", function()
    local w = run()
    own(w, C_ELEMENTS)
    local s = park(w, SWARMER, 0, 40)
    eq(hitsOn(w, 70, s), "0:90 30:103 60:103", "the curse lands with the first bolt")
    eq(w.elem.spec[CURSE] > 0, true, "the curse holds the Curse slot")
  end },

  { "both curses last 30 s, then go on again", function()
    for _, c in ipairs({ { C_ELEMENTS, ELEM_CURSE }, { C_RECKLESS, RECKLESS } }) do
      local w = run("WARLOCK_MUTE")
      own(w, c[1])
      park(w, SWARMER, 0, 40)
      eq(table.concat(firings(w, 1300, c[2]), " "), "0 600 1200", "curse " .. c[1])
    end
  end },

  { "Soul Siphon: +12% Drain Soul per damage-over-time effect on its target", function()
    local w = run("WARLOCK_MUTE")
    own(w, C_DRAIN)
    own(w, C_SOUL_SIPHON)
    own(w, C_CORRUPTION)
    own(w, C_SIPHON)
    local s = park(w, SWARMER, 0, 40)
    local hits = hitsOn(w, 50, s)
    check(hits:find("20:33 40:33", 1, true), "33 under two effects: " .. hits)
  end },

  { "Pandemic doubles Drain Soul's crits", function()
    local w = run("WARLOCK_MUTE_CRIT")
    own(w, C_DRAIN)
    local s = park(w, SWARMER, 0, 40)
    eq(hitsOn(w, 30, s), "0:40 20:40", "x1.5 alone")
    w = run("WARLOCK_MUTE_CRIT")
    own(w, C_DRAIN)
    own(w, C_PANDEMIC)
    s = park(w, SWARMER, 0, 40)
    eq(hitsOn(w, 30, s), "0:54 20:54", "x2 with Pandemic")
  end },

  { "Swift Corruption: 10% stronger, a new foe per second", function()
    local w = run("WARLOCK_MUTE", { 1, 2 })
    own(w, C_CORRUPTION)
    own(w, C_SWIFT)
    local s = park(w, SWARMER, 0, 40)
    park(w, SWARMER, 0, 45)
    eq(table.concat(firings(w, 30, CORRUPTION), " "), "0 20", "a cast every 20 ticks")
    eq(hitsOn(w, 90, s), "80:39", "39 a tick, from the second cast at 1 s")
  end },

  -- Demonology.
  { "the Demon slot: a new demon sends the old one off, and a slot card can be drafted back", function()
    local w = run("WARLOCK_MUTE")
    own(w, C_IMP)
    park(w, SWARMER, 0, 40)
    playTo(w, 10)
    eq(petsOf(w, P_IMP), 1, "the Imp stands")
    own(w, C_VOID)
    playTo(w, w.tick + 3)
    eq(petsOf(w, P_IMP), 0, "the Imp is gone")
    eq(petsOf(w, P_VOID), 1, "the Voidwalker stands")
    eq(picks(w, C_IMP), 0, "the Imp's card is no longer owned")
    check(valid(w, C_IMP), "the Imp can be drafted back")
  end },

  { "Demonic Sacrifice consumes the demon for +15% damage, needs one, and closes Demonic Knowledge", function()
    local w = run("WARLOCK_QUIET", { 6, 7, 8, 9 })
    check(not valid(w, C_SACRIFICE), "no demon, no Sacrifice")
    own(w, C_IMP)
    check(valid(w, C_SACRIFICE), "a demon opens it")
    check(valid(w, C_KNOWLEDGE), "Demonic Knowledge is offered")
    own(w, C_SACRIFICE)
    local s = park(w, SWARMER, 0, 40)
    playTo(w, 3)
    eq(petsOf(w, P_IMP), 0, "the Imp is consumed")
    check(not valid(w, C_KNOWLEDGE), "Demonic Knowledge is closed")
    eq(hitsOn(w, 40, s), "30:103", "+15% Shadow Bolt")
    eq(row("wards", W_SACRIFICE).elem, DEMON, "Sacrifice holds the Demon slot")
  end },

  { "a fallen demon returns after 10 s, after 3 s with Fel Domination", function()
    for _, case in ipairs({ { nodes = {}, gap = 200 }, { nodes = { 6, 7, 8 }, gap = 60 } }) do
      local w = run("WARLOCK_MUTE", case.nodes)
      own(w, C_IMP)
      local e = park(w, SWARMER, 0, 90)
      playTo(w, 3)
      strike(w, e, petSlot(w, P_IMP), 100000)
      -- The death lands after the last step.
      local t = w.tick - 1
      local back = arrivals(w, t + 300, P_IMP)
      eq(back[1] and back[1] - t, case.gap, "back after " .. case.gap)
    end
  end },

  { "the Imp: 36 Fire every second, never struck; Unholy Power and Demonologist raise it", function()
    local cases = {
      { cards = {}, hit = 36, bolt = 0 },
      { cards = { C_UNHOLY }, hit = 43, bolt = 0 },
      { cards = { C_DEMONOLOGIST }, hit = 39, bolt = 99 },
      { cards = { C_IMPROVED_IMP }, hit = 46, bolt = 0 },
    }
    for _, case in ipairs(cases) do
      local w = run(case.bolt > 0 and "WARLOCK_QUIET" or "WARLOCK_MUTE")
      own(w, C_IMP)
      for _, id in ipairs(case.cards) do own(w, id) end
      local s = park(w, SWARMER, 0, 20)
      local hits = hitsBy(w, 100, s, IMP_FIREBOLT)
      eq(hits[1], case.hit, "Firebolt with " .. table.concat(case.cards, ","))
      if case.bolt > 0 then eq(hitsBy(w, 140, s, SHADOW_BOLT)[1], case.bolt, "Demonologist's Shadow Bolt") end
    end
    check(not valid(run(), C_UNHOLY), "Unholy Power needs a demon")
    check(not valid(run(), C_DEMONOLOGIST), "Demonologist needs a demon")
  end },

  { "Demonic Brand: Searing Pain brands for 3 demon hits of 60% more of the class unit", function()
    local w = run("WARLOCK_MUTE")
    own(w, C_IMP)
    own(w, C_SEARING)
    own(w, C_BRAND)
    local s = park(w, SWARMER, 0, 40)
    eq(hitsOn(w, 45, s), "0:36 18:90 20:36 38:90 40:36", "Searing Pain's 36, the branded Firebolt's 90")
    eq(row("statuses", BRAND).charges, 3, "three hits")
    -- Every demon's branded hit adds the same 60% of the unit.
    for _, id in ipairs({ IMP_FIREBOLT, VW_HIT, SU_LASH, FH_BITE, FG_CLEAVE, WILD_FIREBOLT }) do
      local a = row("abilities", id)
      eq(math.floor(a.power * a.vsBp / BP / 100), 60, "the brand's bonus on " .. id)
    end
  end },

  { "Improved Imp's Fire Shield burns melee attackers only while the Imp holds the slot", function()
    local w = run("WARLOCK_MUTE")
    own(w, C_IMP)
    own(w, C_IMPROVED_IMP)
    park(w, SWARMER, 0, 0)
    -- The forager swings every 8 s.
    eq(#firings(w, 800, IMP_THORNS), 5, "a burn per swing")
    own(w, C_VOID)
    eq(#firings(w, 1600, IMP_THORNS), 0, "none with the Voidwalker")
  end },

  { "Hand of Gul'dan: a Wild Imp per shard, up to 3, and a 72 burst; the imps stay 6 s", function()
    local w = run("WARLOCK_MUTE")
    own(w, C_HAND)
    setShards(w, 50)
    park(w, SWARMER, 0, 40)
    playTo(w, 3)
    eq(petsOf(w, P_WILD), 3, "three imps")
    eq(shards(w), 20, "three shards spent")
    w = run("WARLOCK_MUTE")
    own(w, C_HAND)
    setShards(w, 15)
    local s = park(w, SWARMER, 0, 40)
    eq(hitsOn(w, 22, s), "0:72 1:13 21:13", "the burst, then the imp's Firebolt")
    eq(petsOf(w, P_WILD), 1, "one imp")
    eq(shards(w), 5, "one shard spent")
    playTo(w, 115)
    eq(petsOf(w, P_WILD), 1, "still there")
    playTo(w, 125)
    eq(petsOf(w, P_WILD), 0, "gone after 6 s")
    -- The burst reaches 12 from its target.
    for _, case in ipairs({ { dx = 12, hit = "72" }, { dx = 13, hit = "" } }) do
      w = run("WARLOCK_MUTE")
      own(w, C_HAND)
      setShards(w, 10)
      park(w, SWARMER, 0, 40)
      s = park(w, SWARMER, case.dx, 40)
      eq(table.concat(hitsBy(w, 5, s, HAND_BURST), " "), case.hit, "the burst " .. case.dx .. " away")
    end
  end },

  { "Demonic Knowledge raises the tower's spells, not the demons' attacks", function()
    local w = run("WARLOCK_MUTE", { 6, 7, 8, 9, 11, 12 })
    own(w, C_IMP)
    own(w, C_INCINERATE)
    own(w, C_KNOWLEDGE)
    local s = park(w, SWARMER, 0, 20)
    eq(hitsBy(w, 30, s, IMP_FIREBOLT)[1], 36, "the Imp's Firebolt")
    eq(hitsBy(w, 50, s, INCINERATE)[1], 82, "Incinerate, +15%")
  end },

  { "the Voidwalker taunts every 15 s, the Felhunter locks casters, the Succubus lashes", function()
    local w = run("WARLOCK_MUTE")
    own(w, C_VOID)
    park(w, SWARMER, 0, 10)
    local taunts = {}
    playTo(w, 400, function(kind, a, b, x, y, v, t)
      if kind == "taunt" then taunts[#taunts + 1] = t .. ":" .. (v - t) end
    end)
    eq(table.concat(taunts, " "), "1:101 301:101", "Torment")
    w = run("WARLOCK_MUTE")
    own(w, C_FELH)
    park(w, CASTER, 0, 30)
    local locks = {}
    playTo(w, 600, function(kind, a, b, x, y, v, t) if kind == "interrupt" and v == FH_LOCK then locks[#locks + 1] = t end end)
    check(#locks >= 1, "Spell Lock")
    w = run("WARLOCK_MUTE")
    own(w, C_FELH)
    park(w, CASTER, 0, 30)
    local stop, lock = 0, nil
    playTo(w, 600, function(kind, a, b, x, y, v, t)
      if kind == "castStop" then stop = v end
      if kind == "interrupt" and v == FH_LOCK and not lock then lock = stop - t end
    end)
    eq(lock, 61, "locked out until 3 s after the tick of the lock")
    w = run("WARLOCK_MUTE")
    own(w, C_SUCC)
    local s = park(w, CASTER, 0, 30)
    eq(hitsBy(w, 100, s, SU_LASH)[1], 63, "the lash")
    w = run("WARLOCK_MUTE")
    own(w, C_SUCC)
    park(w, CASTER, 0, 30)
    taunts = {}
    playTo(w, 100, function(kind, a, b, x, y, v, t)
      if kind == "taunt" then taunts[#taunts + 1] = t .. ":" .. (v - t) end
    end)
    eq(table.concat(taunts, " "), "32:61 62:61 92:61", "each lash taunts 3 s")
  end },

  { "the cloth tower; the demons' health, Armor, speed, leash and life", function()
    local tower = ns.Content.sets.WARLOCK.tower
    eq(tower.hp .. "/" .. tower.armor, "1680/20", "1680 health, Armor 20")
    eq(tower.spellSlots, 3, "three spell slots")
    local want = {
      [P_IMP] = "200 0 150 40 0", [P_VOID] = "800 20000 120 40 0", [P_SUCC] = "400 10000 180 50 0",
      [P_FELH] = "500 10000 180 50 0", [P_FELGUARD] = "700 15000 180 50 0", [P_WILD] = "50 0 200 50 120",
      [P_INFERNAL] = "1500 20000 120 50 600", [P_DOOMGUARD] = "1 0 150 50 400",
    }
    eq(row("abilities", INF_SLAM).tauntTicks, 60, "the Infernal's slam taunts 3 s")
    for id, line in pairs(want) do
      local p = row("pets", id)
      eq(table.concat({ p.hp, p.armorBp or 0, p.speed, p.leash, p.life or 0 }, " "), line, "pet " .. id)
    end
  end },

  { "each demon hunts its quarry, then a branded enemy, then the nearest", function()
    -- The enemy the first demon of pet spec id goes for, two ticks after
    -- card summons it, with the enemies setup parks.
    local function quarry(card, id, setup)
      local w = run("WARLOCK_MUTE", { 6, 7 })
      own(w, card)
      if card == C_HAND then setShards(w, 10) end
      local want = setup(w)
      playTo(w, 2)
      local p = petSlot(w, id)
      check(p > 0, "pet " .. id .. " stands")
      return w.ent.tgtSlot[p] == want
    end
    local function brand(w, s) Sim.Effect.applyStatus(w, s, w.spec.statusIndex[BRAND], 0, 200, 1) end
    local demons = { { C_IMP, P_IMP }, { C_VOID, P_VOID }, { C_SUCC, P_SUCC }, { C_FELH, P_FELH },
      { C_FELGUARD, P_FELGUARD }, { C_HAND, P_WILD } }
    for _, d in ipairs(demons) do
      check(quarry(d[1], d[2], function(w) return park(w, SWARMER, 0, 30) end), d[2] .. ": the nearest")
      check(quarry(d[1], d[2], function(w)
        park(w, SWARMER, 0, 20)
        local s = park(w, SWARMER, 0, -35)
        brand(w, s)
        return s
      end), d[2] .. ": the branded one")
    end
    -- The Felhunter hunts a caster, the Succubus an enemy still walking in,
    -- over a nearer branded one.
    check(quarry(C_FELH, P_FELH, function(w)
      local s = park(w, CASTER, 0, -40)
      brand(w, park(w, SWARMER, 0, 20))
      return s
    end), P_FELH .. ": the caster")
    check(quarry(C_SUCC, P_SUCC, function(w)
      local s = park(w, SWARMER, 0, -40)
      w.ent.dist[s], w.ent.speed[s] = 40 * SUB, 1
      brand(w, park(w, SWARMER, 0, 20))
      return s
    end), P_SUCC .. ": the walker")
    check(not quarry(C_SUCC, P_SUCC, function(w)
      local s = park(w, CASTER, 0, -40)
      brand(w, park(w, SWARMER, 0, 20))
      return s
    end), P_SUCC .. ": a caster standing still is no quarry")
  end },

  { "the Felguard cleaves two enemies within 8 for 54, and intercepts from 50", function()
    for k = 1, 2 do
      local w = run("WARLOCK_MUTE", { 6, 7 })
      own(w, C_FELGUARD)
      local s = { park(w, SWARMER, 0, 20), park(w, SWARMER, 4, 20) }
      eq(hitsBy(w, 100, s[k], FG_CLEAVE)[1], 54, "enemy " .. k)
    end
    for _, case in ipairs({ { dx = 8, n = 3 }, { dx = 9, n = 0 } }) do
      local w = run("WARLOCK_MUTE", { 6, 7 })
      own(w, C_FELGUARD)
      park(w, SWARMER, 0, 20)
      local s = park(w, SWARMER, case.dx, 20)
      eq(#hitsBy(w, 100, s, FG_CLEAVE), case.n, "the cleave " .. case.dx .. " away")
    end
    -- Intercept lands from where the Felguard stands, 50 away.
    local w = run("WARLOCK_MUTE", { 6, 7 })
    own(w, C_FELGUARD)
    park(w, SWARMER, 0, 50)
    eq(table.concat(firings(w, 300, FG_INTERCEPT), " "), "1 201", "Intercept every 10 s")
  end },

  -- Destruction.
  { "Immolate: 54 Fire and five burns of 18; Conflagrate eats it for 216", function()
    local w = run("WARLOCK_MUTE")
    own(w, C_IMMOLATE)
    local s = park(w, SWARMER, 0, 40)
    eq(hitsOn(w, 130, s), "0:54 50:54 60:18 100:54 120:18", "the hits and burns")
    check(not valid(run(), C_CONFLAG), "Conflagrate needs Immolate")
    w = run("WARLOCK_MUTE")
    own(w, C_IMMOLATE)
    own(w, C_CONFLAG)
    s = park(w, SWARMER, 0, 40)
    eq(hitsOn(w, 115, s), "0:54 0:216 50:54 100:54 110:18", "Conflagrate eats the first Immolate")
    eq(table.concat(firings(w, 500, CONFLAG), " "), "160 320 480", "every 8 s")
  end },

  { "Shadowburn: a shard for 270 on a foe under 20%, given back when it dies within 8 s", function()
    local w = run("WARLOCK_MUTE")
    own(w, C_SHADOWBURN)
    setShards(w, 20)
    park(w, SWARMER, 0, 40, 1000)
    local s = park(w, SWARMER, 0, 45, 1000)
    eq(#firings(w, 100, SHADOWBURN), 0, "nobody under 20%")
    w.ent.hp[s] = 150
    eq(hitsOn(w, 200, s), "100:270", "the hit")
    eq(shards(w), 21, "the shard back, and the death's tenth")
    w = run("WARLOCK_MUTE")
    own(w, C_SHADOWBURN)
    setShards(w, 20)
    local e = park(w, SWARMER, 0, 40, 2000)
    s = park(w, SWARMER, 0, 45, 2000)
    w.ent.hp[s] = 390
    playTo(w, 5)
    eq(shards(w), 10, "spent")
    strike(w, e, s, 100000)
    playTo(w, w.tick + 1)
    eq(shards(w), 21, "back on a death within 8 s")
  end },

  { "Soul Fire: a shard for 720 Fire on the toughest elite; Pyroclasm stuns it 3 s", function()
    local w = run("WARLOCK_MUTE")
    own(w, C_SOUL_FIRE)
    own(w, C_PYRO)
    setShards(w, 10)
    park(w, SWARMER, 0, 40)
    local s = park(w, ELITE, 0, 50)
    eq(hitsOn(w, 5, s), "0:360", "720 through 100 Armor")
    eq(shards(w), 0, "a shard spent")
    w = run("WARLOCK_MUTE")
    own(w, C_SOUL_FIRE)
    own(w, C_PYRO)
    setShards(w, 10)
    s = park(w, ELITE, 0, 50)
    eq(table.concat(controls(w, 100, s, CTL_STUN), " "), "61", "Pyroclasm's 3 s")
    -- Rain of Fire comes with the kit, so Pyroclasm needs no card.
    eq(row("cards", C_PYRO).needsCard, nil, "Pyroclasm needs no card")
    check(valid(run(), C_PYRO), "Pyroclasm is offered from the start")
    -- A quarter of the Rain's hits stun 3 s: each enemy a pulse hits rolls
    -- on its own.
    local trig = row("cards", C_PYRO).triggers[2]
    eq(trig.on .. " " .. trig.ability .. " " .. trig.chance .. " " .. trig.a,
      D.ON_HIT .. " " .. RAIN_PULSE .. " 2500 " .. PYRO_STUN, "on a quarter of the Rain's hits")
    -- Eight enemies inside the ring, 35 s on four seeds: the stuns of each
    -- pulse. A stunned enemy is held, then immune for 2 s, so a rain's
    -- second pulse finds fewer to stun.
    local pulses, cur = {}, nil
    for seed = 1, 4 do
      w = Sim.newRun({ seed = seed, keystone = 1, class = "WARLOCK_RAIN", nodes = 0, ult = 0 })
      w.draft.n = 1
      own(w, C_PYRO)
      local ids = {}
      for k = 1, 8 do
        ids[w.ent.id[park(w, SWARMER, k % 2 == 0 and 12 or -12, 2 * k - 9)]] = true
      end
      playTo(w, 700, function(kind, a, b)
        if kind == "area" and b == RAIN_PULSE then
          cur = { n = 0 }
          pulses[#pulses + 1] = cur
        elseif kind == "control" and b == CTL_STUN and ids[a] and cur then
          cur.n = cur.n + 1
        end
      end)
    end
    local stuns, mixed = 0, 0
    for _, p in ipairs(pulses) do
      stuns = stuns + p.n
      if p.n >= 2 and p.n < 8 then mixed = mixed + 1 end
    end
    eq(#pulses, 40, "two pulses a rain, five rains a seed")
    check(mixed >= 5, "pulses that stun two or more of the 8 and not all: " .. mixed)
    check(stuns >= 40 and stuns <= 100, "stuns of 40 pulses on 8 enemies, about 70: " .. stuns)
  end },

  { "Rain of Fire falls around the tower from the start: two pulses of 49 within 20, 1 s apart, every 7 s", function()
    local w = run("WARLOCK_RAIN")
    local s = park(w, SWARMER, 0, 20)
    local out = park(w, SWARMER, 0, 22)
    eq(hitsOn(w, 300, s), "0:49 20:49 141:49 161:49 281:49", "the pulses")
    eq(hitsOn(w, 300, out), "", "none 22 away")
    -- The kit card ranks it; the Rain needs no card of its own.
    local kit = row("cards", C_RAIN)
    eq(kit.kit .. " " .. kit.ward, "1 " .. W_RAIN, "the kit card holds the Rain")
    eq(kit.maxRank, nil, "the Rain ranks as far as a spell does")
    local spec = Sim.compile(ns.Content.sets.WARLOCK)
    eq(spec.cards[spec.cardIndex[C_RAIN]].hidden, 0, "the kit card shows, with its Rank cards")
    eq(table.concat(ns.Content.sets.WARLOCK.tower.totems, " "), tostring(W_RAIN), "it starts on the board")
    -- The ring drawn on the ground is the ring the pulse burns.
    local ward, pulse = row("wards", W_RAIN), row("abilities", RAIN_PULSE)
    eq(ward.radius .. " " .. ns.Content.visual[ward.kind].size, pulse.radius .. " " .. pulse.radius,
      "the Rain's ward and its look span the pulse's radius")
    -- Its Rank cards raise the pulse.
    w = run("WARLOCK_RAIN")
    check(valid(w, C_RAIN, 2), "Rain of Fire II is offered")
    own(w, C_RAIN, 2)
    s = park(w, SWARMER, 0, 20)
    check(hitsBy(w, 5, s, RAIN_PULSE)[1] > 49, "Rain of Fire II hits harder than rank 1")
    -- Rank 1 against the roster's wave-1 forager and skeleton: 49, and 39
    -- through the skeleton's Armor 25; one pulse kills each at its wave-1
    -- health.
    local read = {}
    for _, e in ipairs({ { SWARMER, 49, 28 }, { SKELETON, 39, 34 } }) do
      w = run("WARLOCK_RAIN")
      s = World.spawnEnemy(w, e[1], 0, 10 * SUB, ns.Content.roster.waves[1].scale)
      w.ent.speed[s] = 0
      local hp = w.ent.hp[s]
      eq(hp, e[3], "enemy " .. e[1] .. "'s wave-1 health")
      w.ent.hp[s], w.ent.maxHp[s] = 1000000, 1000000
      local hit = hitsBy(w, 5, s, RAIN_PULSE)[1]
      eq(hit, e[2], "a pulse on enemy " .. e[1])
      read[#read + 1] = { hit = hit, hp = hp }
    end
    -- The class page states the two hits as measured here.
    local page = T.readFile(T.root .. "/docs/classes/warlock.md"):gsub("%s+", " ")
    local armor = ns.Content.roster.enemies[SKELETON].armor
    local ph = ("a pulse deals %d to a wave-1 forager (%d health at +1) and %d through a wave-1 skeleton's Armor %d (%d health)")
      :format(read[1].hit, read[1].hp, read[2].hit, armor, read[2].hp)
    check(page:find(ph, 1, true), "warlock.md says: " .. ph)
  end },

  { "Bane of Havoc: the elite first, one foe at a time, 20% more damage taken", function()
    local w = run()
    own(w, C_HAVOC)
    local s = park(w, SWARMER, 0, 40)
    local elite = park(w, ELITE, 0, 50)
    playTo(w, 300)
    eq(stacksOf(w, elite, HAVOC_ST), 1, "on the elite")
    eq(stacksOf(w, s, HAVOC_ST), 0, "not on the swarmer")
    eq(w.elem.spec[BANE] > 0, true, "Havoc holds the Bane slot")
    -- A second elite, now the toughest, waits for the first one's death.
    local other = park(w, ELITE, 0, 55)
    w.ent.hp[elite] = 1000
    playTo(w, 600)
    eq(stacksOf(w, other, HAVOC_ST), 0, "one at a time")
    strike(w, s, elite, 10000000)
    playTo(w, 720)
    eq(stacksOf(w, other, HAVOC_ST), 1, "the next once the first dies")
    w = run()
    own(w, C_HAVOC)
    s = park(w, SWARMER, 0, 40)
    eq(hitsOn(w, 40, s), "0:90 30:108", "+20% from the second bolt")
    -- An elite goes first even when another enemy has more health.
    w = run("WARLOCK_MUTE")
    own(w, C_HAVOC)
    s = park(w, SWARMER, 0, 40, 2000000)
    elite = park(w, ELITE, 0, 50)
    playTo(w, 5)
    eq(stacksOf(w, s, HAVOC_ST) .. " " .. stacksOf(w, elite, HAVOC_ST), "0 1", "the elite over a healthier swarmer")
    -- Havoc is never evicted, even when it would end first.
    w = run("WARLOCK_MUTE")
    s = park(w, SWARMER, 0, 40)
    Sim.Effect.applyStatus(w, s, w.spec.statusIndex[HAVOC_ST], 0, 100, 1)
    for _, id in ipairs({ CORRUPTION_DOT, AGONY_DOT, SIPHON_DOT, WRACK_DOT, ELEM_ST, RECKLESS_ST }) do
      Sim.Effect.applyStatus(w, s, w.spec.statusIndex[id], 0, 1000, 1)
    end
    eq(stacksOf(w, s, HAVOC_ST), 1, "still under Havoc")
  end },

  { "Recklessness strips 67% of a cursed foe's Armor", function()
    local w = run()
    own(w, C_RECKLESS)
    local s = park(w, ELITE, 0, 40)
    eq(hitsOn(w, 70, s), "0:45 30:67 60:67", "100 Armor, then 33")
  end },

  { "Vulnerability: a Shadow Bolt crit makes its target take 20% more Shadow for 12 s", function()
    local w = run("WARLOCK_CRIT")
    own(w, C_VULN)
    local s = park(w, SWARMER, 0, 40)
    eq(hitsOn(w, 40, s), "0:135 30:162", "the crit, then a crit on a vulnerable foe")
    eq(stacksOf(w, s, VULN), 1, "vulnerable")
    -- Shadow only: Searing Pain's Fire is not raised.
    w = run("WARLOCK_CRIT")
    own(w, C_VULN)
    own(w, C_SEARING)
    s = park(w, SWARMER, 0, 40)
    eq(table.concat(hitsBy(w, 45, s, SEARING), " "), "54 54 54", "Fire crits")
    eq(stacksOf(w, s, VULN), 1, "vulnerable")
    -- Hits only: a Corruption tick on a vulnerable foe is not raised.
    w = run("WARLOCK_MUTE")
    own(w, C_CORRUPTION)
    s = park(w, SWARMER, 0, 40)
    Sim.Effect.applyStatus(w, s, w.spec.statusIndex[VULN], 0, 1000, 1)
    eq(hitsOn(w, 70, s), "60:36", "Corruption's 36")
  end },

  { "Aftermath: +20% Immolate, hit and burn; each hit slows 50% for 5 s", function()
    local w = run("WARLOCK_MUTE")
    own(w, C_IMMOLATE)
    own(w, C_AFTERMATH)
    local s = park(w, SWARMER, 0, 40)
    eq(hitsOn(w, 70, s), "0:64 50:64 60:21", "the hits and the burn")
    w = run("WARLOCK_MUTE")
    own(w, C_IMMOLATE)
    own(w, C_AFTERMATH)
    s = park(w, SWARMER, 0, 40)
    eq(table.concat(controls(w, 60, s, CTL_SLOW), " "), "101 101", "a slow per hit")
  end },

  { "Incinerate: 72 Fire, 90 on a burning foe", function()
    local w = run("WARLOCK_MUTE", { 11, 12 })
    own(w, C_INCINERATE)
    local s = park(w, SWARMER, 0, 40)
    eq(hitsOn(w, 50, s), "0:72 40:72", "not burning")
    w = run("WARLOCK_MUTE", { 11, 12 })
    own(w, C_IMMOLATE)
    own(w, C_INCINERATE)
    s = park(w, SWARMER, 0, 40)
    eq(hitsBy(w, 50, s, INCINERATE)[1], 90, "burning")
    check(not valid(run(nil, { 11 }), C_INCINERATE), "Incinerate needs node 12")
    check(valid(run(nil, { 11, 12 }), C_INCINERATE), "node 12 opens it")
  end },

  { "Shadow and Flame: Conflagrate keeps Immolate and raises Shadow; Shadowburn's shard returns on a later death", function()
    local w = run("WARLOCK_MUTE", { 11, 12, 13 })
    own(w, C_IMMOLATE)
    own(w, C_CONFLAG)
    own(w, C_SHADOW_FLAME)
    local s = park(w, SWARMER, 0, 40)
    eq(hitsOn(w, 70, s), "0:54 0:216 50:54 60:18", "a burn after the Conflagrate")
    check(buffUp(w, SF_SHADOW), "+10% Shadow")
    w = run("WARLOCK_MUTE", { 11, 12, 13 })
    own(w, C_SHADOWBURN)
    own(w, C_SHADOW_FLAME)
    setShards(w, 10)
    local e = park(w, SWARMER, 0, 60)
    s = park(w, SWARMER, 0, 40, 10000)
    w.ent.hp[s] = 1990
    playTo(w, 3)
    eq(shards(w), 0, "spent")
    check(buffUp(w, SF_FIRE), "+10% Fire")
    -- 60 s on, still marked: its death gives the shard back, once.
    playTo(w, 1200)
    strike(w, e, s, 100000)
    playTo(w, w.tick + 1)
    eq(shards(w), 11, "the shard back, and the death's tenth")
    -- A kill gives it back once, too.
    setShards(w, 10)
    s = park(w, SWARMER, 0, 45, 10000)
    w.ent.hp[s] = 200
    playTo(w, w.tick + 200)
    eq(shards(w), 11, "a Shadowburn kill: one shard back")
  end },

  -- The tree.
  { "Bane of Doom: 1080 Shadow on every enemy 5 s later; a Doomed death calls the Doomguard", function()
    local w = run("WARLOCK_MUTE", { 1 }, 1)
    local s = park(w, SWARMER, 0, 40)
    local s2 = park(w, SWARMER, 30, 40)
    check(Sim.queueInput(w, "ult"), "cast")
    eq(hitsOn(w, 200, s), "100:1080", "the Doom")
    eq(w.ent.maxHp[s2] - w.ent.hp[s2], 1080, "on every enemy")
    eq(petsOf(w, P_DOOMGUARD), 0, "no Doomguard without node 5")
    -- Doom is never evicted, though it ends first.
    w = run("WARLOCK_MUTE", { 1 }, 1)
    s = park(w, SWARMER, 0, 40)
    Sim.queueInput(w, "ult")
    playTo(w, 2)
    for _, id in ipairs({ CORRUPTION_DOT, AGONY_DOT, SIPHON_DOT, WRACK_DOT, ELEM_ST, RECKLESS_ST }) do
      Sim.Effect.applyStatus(w, s, w.spec.statusIndex[id], 0, 1000, 1)
    end
    eq(stacksOf(w, s, DOOM_ST), 1, "still Doomed")
    w = run("WARLOCK_MUTE", { 1, 2, 3, 4, 5 }, 1)
    park(w, SWARMER, 0, 40, 500)
    s2 = park(w, SWARMER, 0, 50)
    Sim.queueInput(w, "ult")
    playTo(w, 102)
    eq(petsOf(w, P_DOOMGUARD), 1, "the Doomguard")
    local bolts = hitsBy(w, 600, s2, DG_BOLT)
    eq(bolts[1], 72, "80% Shadow")
    eq(#bolts, 13, "for 20 s")
    eq(petsOf(w, P_DOOMGUARD), 0, "then gone")
  end },

  { "Inferno: 180 Fire and a 2 s stun on every enemy; the Infernal stays 30 s, 45 s with node 10", function()
    local w = run("WARLOCK_MUTE", { 6 }, 6)
    local s = park(w, SWARMER, 0, 40)
    Sim.queueInput(w, "ult")
    local stun = controls(w, 3, s, CTL_STUN)
    eq(stun[1], 40, "the stun")
    eq(w.ent.maxHp[s] - w.ent.hp[s], 180, "the meteor")
    eq(petsOf(w, P_INFERNAL), 1, "the Infernal")
    -- It rises even when the meteor leaves no enemy standing.
    w = run("WARLOCK_MUTE", { 6 }, 6)
    park(w, SWARMER, 0, 40, 100)
    Sim.queueInput(w, "ult")
    playTo(w, 3)
    eq(petsOf(w, P_INFERNAL), 1, "the Infernal after a clean sweep")
    for _, case in ipairs({ { nodes = { 6 }, life = 600 }, { nodes = { 6, 7, 8, 9, 10 }, life = 900 } }) do
      w = run("WARLOCK_MUTE", case.nodes, 6)
      park(w, SWARMER, 0, 40)
      Sim.queueInput(w, "ult")
      local gone = 0
      playTo(w, 1300, function(kind, a, b, x, y, v, t) if kind == "expire" and gone == 0 then gone = t end end)
      eq(gone, case.life, "the Infernal's life")
    end
  end },

  { "Hellfire: ten pulses of 54 for 10% of the tower's health; Burning Hellfire Immolates", function()
    local w = run("WARLOCK_MUTE", { 11 }, 11)
    local s = park(w, SWARMER, 0, 40)
    w.ent.hp[w.towerSlot] = 1000
    Sim.queueInput(w, "ult")
    local cost = {}
    eq(hitsOn(w, 300, s), "0:54 20:54 40:54 60:54 80:54 100:54 120:54 140:54 160:54 180:54", "the pulses")
    w = run("WARLOCK_MUTE", { 11 }, 11)
    s = park(w, SWARMER, 0, 40)
    w.ent.hp[w.towerSlot] = 1000
    Sim.queueInput(w, "ult")
    local t = w.ent.id[w.towerSlot]
    playTo(w, 5, function(kind, a, b, x, y, v) if kind == "hit" and a == t and b == t then cost[#cost + 1] = v / 2 end end)
    eq(table.concat(cost, " "), "100", "a tenth of the tower's current health")
    eq(stacksOf(w, s, IMMOLATE_DOT), 0, "no Immolate without node 15")
    w = run("WARLOCK_MUTE", { 11, 12, 13, 14, 15 }, 11)
    s = park(w, SWARMER, 0, 40)
    Sim.queueInput(w, "ult")
    playTo(w, 3)
    eq(stacksOf(w, s, IMMOLATE_DOT), 1, "Immolate with node 15")
  end },

  { "Exhaustion: the cursed ground slows 50%, and a death inside gives a shard", function()
    local w = run("WARLOCK_MUTE", { 1, 16 }, 1)
    local s = park(w, SWARMER, 0, 30)
    local out = park(w, SWARMER, 40, 30)
    check(Sim.queueInput(w, "place", 0, 30 * SUB), "placed")
    eq(table.concat(controls(w, 20, s, CTL_SLOW), " "), "13 13", "slowed inside")
    eq(#controls(w, 40, out, CTL_SLOW), 0, "not outside")
    strike(w, out, s, 10000000)
    playTo(w, w.tick + 1)
    eq(shards(w), 11, "a shard and the death's tenth")
    -- One that left the ground 15 ticks before it died gives none.
    s = park(w, SWARMER, 0, 30)
    local pulsed = false
    while not pulsed do
      playTo(w, w.tick + 1, function(kind, a, b) if kind == "area" and b == EXH_PULSE then pulsed = true end end)
    end
    w.ent.x[s] = 40 * SUB
    playTo(w, w.tick + 15)
    strike(w, out, s, 10000000)
    playTo(w, w.tick + 1)
    eq(shards(w), 12, "the death's tenth alone")
  end },

  { "Rank II: the Demon slot's reaches the Imp already standing; each ultimate runs at its core's rank", function()
    local w = run("WARLOCK_MUTE")
    own(w, C_IMP)
    local s = park(w, SWARMER, 0, 20)
    eq(table.concat(hitsBy(w, 60, s, IMP_FIREBOLT), " "), "36 36 36", "rank I")
    local imp = w.ent.id[petSlot(w, P_IMP)]
    own(w, C_IMP, 2)
    eq(table.concat(hitsBy(w, 120, s, IMP_FIREBOLT), " "), "48 48 48", "rank II")
    eq(w.ent.id[petSlot(w, P_IMP)], imp, "the same Imp")
    -- Inferno's meteor at Shadow Bolt's rank.
    w = run("WARLOCK_MUTE", { 6 }, 6)
    own(w, 686, 2)
    s = park(w, SWARMER, 0, 40)
    Sim.queueInput(w, "ult")
    playTo(w, 3)
    eq(w.ent.maxHp[s] - w.ent.hp[s], 243, "the meteor")
    -- Hellfire and Burning Hellfire's Immolate at Immolate's, out of
    -- Immolate's own range.
    w = run("WARLOCK_MUTE", { 11, 12, 13, 14, 15 }, 11)
    own(w, C_IMMOLATE)
    own(w, C_IMMOLATE, 2)
    s = park(w, SWARMER, 0, 70)
    Sim.queueInput(w, "ult")
    eq(hitsOn(w, 70, s), "0:72 20:72 40:72 60:24 60:72", "the pulses and the burn")
    -- Doom at Corruption's.
    w = run("WARLOCK_MUTE", { 1 }, 1)
    own(w, C_CORRUPTION)
    own(w, C_CORRUPTION, 2)
    s = park(w, SWARMER, 0, 70)
    Sim.queueInput(w, "ult")
    playTo(w, 110)
    eq(w.ent.maxHp[s] - w.ent.hp[s], 1458, "the Doom")
  end },

  -- The kit.
  { "every family's base attack is Shadow Bolt at the nearest within 60, beside its starter", function()
    local c = ns.Content.sets.WARLOCK
    eq(c.tower.abilities[1], SHADOW_BOLT, "the kit's base attack")
    local sb = row("abilities", SHADOW_BOLT)
    eq(sb.range .. " " .. sb.cd .. " " .. sb.school, "60 30 " .. D.SHADOW, "60 reach, every 1.5 s, Shadow")
    local starters = {}
    for _, k in ipairs(c.cards) do
      if k.starter then
        starters[#starters + 1] = k.id
        local w = run("WARLOCK_QUIET")
        own(w, k.id)
        park(w, SWARMER, 0, 60)
        check(#firings(w, 40, SHADOW_BOLT) == 2, k.id .. ": Shadow Bolt still fires at 60")
      end
    end
    eq(table.concat(starters, " "), C_CORRUPTION .. " " .. C_IMP .. " " .. C_IMMOLATE, "one starter a family")
    -- With nothing within 60 the tower waits.
    local w = run("WARLOCK_QUIET")
    park(w, SWARMER, 0, 62)
    eq(#firings(w, 200, SHADOW_BOLT), 0, "no bolt at 62")
  end },

  { "no ability is MELEE-tagged: every family fights from range", function()
    local n = 0
    for _, a in ipairs(ns.Content.sets.WARLOCK.abilities) do
      check((a.tags or 0) % (2 * D.TAG_MELEE) < D.TAG_MELEE, a.id .. " is MELEE-tagged")
      n = n + 1
    end
    check(n >= 50, "abilities read: " .. n)
  end },

  { "a card that needs another is offered only once that card is owned", function()
    local c = ns.Content.sets.WARLOCK
    local byId, all = {}, {}
    for _, k in ipairs(c.cards) do byId[k.id] = k end
    for _, node in ipairs(c.tree) do all[#all + 1] = node.id end
    local function ownWithNeeds(w, id)
      local need = byId[id].needsCard
      if need then ownWithNeeds(w, need) end
      if picks(w, id) == 0 then own(w, id) end
    end
    local seen = {}
    for _, k in ipairs(c.cards) do
      if k.needsCard then
        local w = run(nil, all)
        if byId[k.needsCard].needsCard then ownWithNeeds(w, byId[k.needsCard].needsCard) end
        check(not valid(w, k.id), k.id .. ": not offered without " .. k.needsCard)
        ownWithNeeds(w, k.needsCard)
        check(valid(w, k.id), k.id .. ": offered with " .. k.needsCard)
        seen[#seen + 1] = k.id .. ">" .. k.needsCard
      end
    end
    eq(table.concat(seen, " "), "18094>172 17804>1120 18218>172 17810>172 437032>1120 1293695>5676 18694>688 "
      .. "1293817>348 18119>348 426316>1293817", "the cards that need another")
  end },

  -- The feel gates fail only when a run misses a limit, so a loosened
  -- limit passes them: this test holds each family's limits as the
  -- option writes them and as the gates read them over the role's
  -- defaults.
  { "the feel option holds every family's role and limits: all three ranged, far deaths 6%, 9% and 14%", function()
    local feel = T.classFile("WARLOCK").options.feel
    local function limits(t)
      local parts = {}
      for _, k in ipairs(T.sortedKeysAny(t)) do
        if k ~= "role" then parts[#parts + 1] = k .. "=" .. tostring(t[k]) end
      end
      return table.concat(parts, " ")
    end
    local written = {}
    for _, f in ipairs(T.sortedKeysAny(feel)) do written[#written + 1] = f .. " " .. feel[f].role .. " " .. limits(feel[f]) end
    eq(table.concat(written, "; "), "1 ranged farDeaths=6; 2 ranged farDeaths=9; 3 ranged farDeaths=14", "the option")
    local read = {}
    for _, g in ipairs(T.Feel.gates({ feel = feel })) do
      read[#read + 1] = g.family .. " " .. g.role .. " " .. limits(g.limits)
    end
    eq(table.concat(read, "; "), "1 ranged aliveMax=250 farDeaths=6; 2 ranged aliveMax=250 farDeaths=9; "
      .. "3 ranged aliveMax=250 farDeaths=14", "the limits the gates read")
  end },

  -- A node's face is the tree tooltip's text, which wraps; every other
  -- string here shows on one line.
  { "every card string holds 36 characters at most, the draft's one-line limit at the default window", function()
    local MAX = 36
    local keys, L = T.localeKeys()
    local spec = Sim.compile(ns.Content.sets.WARLOCK)
    local mine, long, checked = {}, {}, 0
    local function fits(key, text)
      checked = checked + 1
      if #text > MAX then long[#long + 1] = ("%s (%d) %q"):format(key, #text, text) end
    end
    for key, v in pairs(keys) do
      if v.file == "Locales/enUS_Warlock.lua" then
        local id = tonumber(key:match("^CARD_(%d+)") or "")
        if id then mine[id] = true end
        if id or key:match("^NODE_WARLOCK_%d+$") or key:match("^ABILITY_WARLOCK_") or key:match("^BRANCH_WARLOCK_")
          or key == "PLACE_WARLOCK" or key == "CLASS_WARLOCK" then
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
      end
    end
    table.sort(long)
    check(#long == 0, "over " .. MAX .. " characters:\n" .. table.concat(long, "\n"))
    for _, key in ipairs({ "CARD_5740_FACE", "CARD_17877_NOTE", "CARD_1316697_NOTE", "ABILITY_WARLOCK_8002" }) do
      check(keys[key] and keys[key].file == "Locales/enUS_Warlock.lua", key .. " is checked")
    end
    check(checked >= 80, "strings checked: " .. checked)
  end },

  { "docs/classes/warlock.md states the kit's, the departures' and the feel's numbers as the data has them", function()
    local c = ns.Content.sets.WARLOCK
    local f = assert(io.open(T.root .. "/docs/classes/warlock.md", "r"))
    local page = f:read("*a"):gsub("%s+", " ")
    f:close()
    local function n0(v) return ("%.0f"):format(v) end
    local function p0(bp) return n0(math.floor(bp / 100 + 0.5)) end
    local function s0(t) return n0(t / 20) end
    local WORD = { "one", "two", "three", "four" }
    local sb, coil, pulse = row("abilities", SHADOW_BOLT), row("abilities", DEATH_COIL), row("abilities", RAIN_PULSE)
    local rain, corr, doom = row("wards", W_RAIN), row("statuses", CORRUPTION_DOT), row("statuses", DOOM_ST)
    local immolate, corruption = row("abilities", IMMOLATE), row("abilities", CORRUPTION)
    local feel = T.classFile("WARLOCK").options.feel
    eq(sb.school .. " " .. pulse.school .. " " .. coil.school, D.SHADOW .. " " .. D.FIRE .. " " .. D.SHADOW, "the schools")
    eq(corruption.sel[1].score .. " " .. immolate.sel[1].score, D.S_FARTHEST .. " " .. D.S_FARTHEST, "the farthest first")
    -- Where the roster's bolts and heals start.
    local from, to = 1000, 0
    for _, e in ipairs(c.enemies) do
      if e.castKind == D.CAST_BOLT or e.castKind == D.CAST_HEAL then
        from, to = math.min(from, e.castFrom), math.max(to, e.castFrom)
      end
    end
    check(coil.range >= to, "Death Coil reaches every approach cast")
    local pulses = math.floor((rain.life - 1) / pulse.cd) + 1
    local hit = math.floor(c.unit * pulse.power / BP)
    local phrases = {
      "Unit " .. n0(c.unit) .. ": one rank-1 Shadow Bolt. Tower " .. n0(c.tower.hp) .. " health, Armor "
        .. n0(c.tower.armor) .. ": cloth. " .. WORD[c.tower.spellSlots]:gsub("^%l", string.upper) .. " spell slots.",
      "**Shadow Bolt**, " .. p0(sb.power) .. "% Shadow at the nearest enemy within " .. n0(sb.range) .. " every "
        .. ("%.1f"):format(sb.cd / 20) .. " s, the kit card 686",
      "With no enemy within " .. n0(sb.range) .. " the tower waits.",
      "up to " .. WORD[pulses] .. " pulses of " .. p0(pulse.power) .. "% Fire " .. s0(pulse.cd) .. " s apart on every enemy within "
        .. n0(pulse.radius) .. ", then " .. s0(rain.life + rain.redrop - (pulses - 1) * pulse.cd) .. " s of clear sky; a rain every "
        .. s0(rain.life + rain.redrop) .. " s",
      "It is the kit card 5740",
      "a pulse deals " .. n0(hit) .. " to a wave-1 forager",
      "**Death Coil** is the interrupt: every " .. s0(coil.cd) .. " s, the casting enemy within " .. n0(coil.range) .. ", "
        .. p0(coil.power) .. "% Shadow, a " .. s0(coil.stunTicks) .. " s stun",
      "(from " .. n0(from) .. " to " .. n0(to) .. " out) are in its reach",
      "Corruption: " .. p0(corr.power * corr.duration / corr.period) .. "% Shadow over " .. s0(corr.duration) .. " s (four ticks of "
        .. p0(corr.power) .. "%), at the farthest enemy",
      "**Death Coil comes every " .. s0(coil.cd) .. " s**",
      "every enemy Doomed, " .. n0(doom.power / corr.power) .. " Corruption ticks at once",
      "Immolate: " .. p0(immolate.power) .. "% Fire",
      "at the farthest enemy that is not burning, else the nearest",
      "| Affliction | 7.8% | 8.3% | " .. n0(feel[1].farDeaths) .. "% |",
      "| Demonology | 11.7% | 13.3% | " .. n0(feel[2].farDeaths) .. "% |",
      "| Destruction | 17.2% | 15.8% | " .. n0(feel[3].farDeaths) .. "% |",
      "The alive limit is the ranged role's " .. n0(T.Feel.gates({ feel = feel })[1].limits.aliveMax),
      "Affliction's limit of " .. n0(feel[1].farDeaths) .. "% sits 1.8 points under its share on the gate's seeds",
      "feel gate reads " .. n0(T.Feel.GATE_SEEDS) .. " seeds, " .. WORD[T.Feel.GATE_SEEDS / c.rules.threats] .. " of each run threat",
    }
    -- Six active slots: the spell slots and the one-card slots a drafted
    -- card takes; the kit's Rain holds its slot with no card to take it.
    local typed = {}
    for _, card in ipairs(c.cards) do
      if card.ward and not card.kit then typed[row("wards", card.ward).elem] = true end
    end
    local typedN = #T.sortedKeysAny(typed)
    eq(c.tower.spellSlots + typedN, 6, "six active slots: " .. c.tower.spellSlots .. " spell and " .. typedN .. " typed")
    phrases[#phrases + 1] = "**Six active slots**: " .. WORD[c.tower.spellSlots]
      .. " spell slots and the Demon, Curse and Bane slots."
    -- The spells and demons the page states numbers for (local ids: Lua
    -- 5.1's upvalue limit).
    local siphon, imp, impPet = row("statuses", 8403), row("abilities", 8041), row("pets", 8701)
    local lock, bite, hand, burst = row("abilities", 8048), row("abilities", 8049), row("abilities", 8054),
      row("abilities", 8055)
    local wild, wildPet, soulFire, pyro = row("abilities", 8056), row("pets", 8706), row("abilities", 8073),
      row("abilities", 8079)
    local infernal, immolation = row("pets", 8707), row("abilities", 8013)
    local node = {}
    for _, nd in ipairs(c.tree) do node[nd.id] = nd end
    eq(imp.cd .. " " .. wild.cd, "20 20", "the imps' Firebolts: every second")
    local pyroRain = row("cards", 18073).triggers[2]
    local QUARTER = { [2500] = "a quarter" }
    -- Ruin's Destruction spells, in the content's order.
    local NAMES = { [8001] = "Shadow Bolt", [8053] = "Searing Pain", [8070] = "Immolate", [8071] = "Conflagrate",
      [8072] = "Shadowburn", [8073] = "Soul Fire", [8075] = "Rain of Fire", [8080] = "Incinerate" }
    local DESTRO_TAG = 1048576
    local destro = {}
    for _, a in ipairs(c.abilities) do
      if math.floor((a.tags or 0) / DESTRO_TAG) % 2 == 1 then
        destro[#destro + 1] = NAMES[a.id] or ("ability " .. a.id)
      end
    end
    eq(#destro, 8, "the Destruction spells")
    local list = table.concat(destro, ", ", 1, #destro - 1) .. " and " .. destro[#destro]
    for _, ph in ipairs({
      "Siphon Life: " .. p0(siphon.power * siphon.duration / siphon.period) .. "% Shadow over "
        .. s0(siphon.duration) .. " s; each tick heals the tower by " .. p0(siphon.leechBp) .. "% of its damage.",
      "Summon Imp: " .. p0(imp.power) .. "% Fire every second at range " .. n0(imp.range) .. ", within "
        .. n0(impPet.leash) .. " of the tower.",
      "Spell Lock every " .. s0(lock.cd) .. " s at range " .. n0(lock.range) .. ", a " .. s0(lock.lockTicks)
        .. " s lockout, and a " .. p0(bite.power) .. "% bite.",
      "Hand of Gul'dan: every " .. s0(hand.cd) .. " s, one to " .. WORD[hand.costMax / hand.costStep]
        .. " shards, a Wild Imp per shard (" .. s0(wildPet.life) .. " s, " .. p0(wild.power)
        .. "% Fire every second at range " .. n0(wild.range) .. ") and a burst of " .. p0(burst.power)
        .. "% Shadow at the nearest enemy and within " .. n0(burst.splash) .. " of it.",
      "**A Wild Imp's Firebolt is " .. p0(wild.power) .. "% of the unit**",
      "an enemy under Demonic Brand still takes " .. p0(wild.power * wild.vsBp / BP) .. "% more of the unit",
      "Soul Fire: a shard for " .. p0(soulFire.power) .. "% Fire on the toughest elite, else the toughest enemy, every "
        .. s0(soulFire.cd) .. " s.",
      "Node 4, Malevolence: +" .. p0(node[4].mods[1].value) .. "% crit chance for Shadow spells, +"
        .. p0(node[4].mods[2].value) .. "% tower health.",
      "Node 10, Greater Infernal: the Infernal stays " .. s0(infernal.life * (BP + node[10].mods[1].value) / BP)
        .. " s, its Immolation reaches " .. n0(immolation.radius * (BP + node[10].mods[2].value) / BP) .. ".",
      "The Destruction spells: " .. list .. ".",
      "Pyroclasm: every Soul Fire hit stuns for " .. s0(pyro.stunTicks) .. " s, and so does "
        .. QUARTER[pyroRain.chance] .. " of Rain of Fire's hits: each enemy a pulse hits rolls on its own.",
    }) do
      phrases[#phrases + 1] = ph
    end
    for _, ph in ipairs(phrases) do check(page:find(ph, 1, true), "warlock.md says: " .. ph) end
    -- The Warlock's row of docs/classes.md: its tower and its unit.
    local line = ("| Warlock | cloth | %s / %s | Affliction, Demonology, Destruction | %s (one rank-1 Shadow Bolt) |")
      :format(n0(c.tower.hp), n0(c.tower.armor), n0(c.unit))
    check(T.readFile(T.root .. "/docs/classes.md"):find(line, 1, true), "docs/classes.md says: " .. line)
    -- A number the page states twice is held at each place.
    local function every(pattern, want, what)
      local k = 0
      for got in page:gmatch(pattern) do
        k = k + 1
        eq(got, want, what .. ", mention " .. k)
      end
      check(k >= 1, what .. ": not on the page")
    end
    every("Tower (%d+) health", n0(c.tower.hp), "the tower's health")
    every("a rain every (%d+) s", s0(rain.life + rain.redrop), "the Rain's period")
    every("Corruption: (%d+)%% Shadow", p0(corr.power * corr.duration / corr.period), "Corruption's total")
    -- The gate's table: each count of 240 runs beside its share.
    local gate = assert(page:match("Wins of 240: (.-) %- Every row G1%-G7 passes on this gate"), "the gate's table")
    local counted = 0
    for wins, share in gate:gmatch("(%d+) %((%d+%.%d)%%%)") do
      counted = counted + 1
      eq(("%.1f"):format(tonumber(wins) * 100 / 240), share, "the gate's " .. wins .. " of 240")
    end
    check(counted >= 6, "the gate's counts: " .. counted)
  end },

  { "every card and node face reads its numbers from the data", function()
    -- Local copies of the ids, within Lua 5.1's upvalue limit.
    local CORRUPTION_DOT, AGONY_DOT, SIPHON_DOT, WRACK_DOT, ELEM_ST = 8401, 8402, 8403, 8404, 8406
    local DOOM_ST, BRAND, IMMOLATE_DOT, HAVOC_ST, RECKLESS_ST, VULN = 8407, 8409, 8410, 8412, 8413, 8414
    local HF_BUFF, SF_SHADOW, SF_FIRE = 8451, 8452, 8453
    local C_DRAIN, C_PANDEMIC, C_NIGHTFALL, C_SOUL_SIPHON, C_GRIM_REACH = 1120, 427712, 18094, 17804, 18218
    local C_SWIFT, C_HARVEST, C_UNHOLY, C_DEMONOLOGIST, C_IMPROVED_IMP = 17810, 437032, 18769, 23785, 18694
    local C_KNOWLEDGE, C_RUIN, C_AFTERMATH, C_PYRO = 412732, 17959, 18119, 18073
    local W_RAIN, W_EXHAUST, W_SACRIFICE, P_INFERNAL, P_DOOMGUARD = 8602, 8601, 8608, 8707, 8708
    local c = ns.Content.sets.WARLOCK
    local function find(list, id)
      for _, e in ipairs(list) do
        if e.id == id then return e end
      end
      error("no entry " .. id)
    end
    local function ab(id) return find(c.abilities, id) end
    local function st(id) return find(c.statuses, id) end
    local function bf(id) return find(c.buffs, id) end
    local function card(id) return find(c.cards, id) end
    local function node(id) return find(c.tree, id) end
    local function ward(id) return find(c.wards, id) end
    local function pet(id) return find(c.pets, id) end
    local function n(v) return ("%.0f"):format(math.floor(v + 0.5)) end
    local function pct(bp) return n(bp / 100) end
    -- Seconds, with a tenth when there is one.
    local function sec(t)
      local tenths = math.floor(t / 2 + 0.5)
      if tenths % 10 == 0 then return n(tenths / 10) end
      return ("%.1f"):format(tenths / 10)
    end
    -- A status's damage over its whole duration.
    local function total(s) return pct(s.power * s.duration / s.period) end
    local function trig(cardId, k) return card(cardId).triggers[k or 1] end
    local function mod(cardId, k) return card(cardId).mods[k or 1].value end
    local function crits(v) return n((D.BASE_CRIT_MULT + v) / BP) end
    local low = pct(c.rules.lowHpBp)
    local corr, agony, siphon, wrack = st(CORRUPTION_DOT), st(AGONY_DOT), st(SIPHON_DOT), st(WRACK_DOT)
    local immo, doom, vuln = st(IMMOLATE_DOT), st(DOOM_ST), st(VULN)
    -- Agony's ticks carry one stack, then one more a tick up to its cap.
    local agonyStacks = 0
    for k = 1, agony.duration / agony.period do agonyStacks = agonyStacks + math.min(k, agony.stackCap) end
    local drain, seed, burst, hand = ab(DRAIN), ab(SEED), ab(SEED_BURST), ab(WILD_IMPS)
    local imp, torment, lock, cleave, intercept = ab(IMP_FIREBOLT), ab(VW_TORMENT), ab(FH_LOCK), ab(FG_CLEAVE),
      ab(FG_INTERCEPT)
    local imm, sb, sf, pulse = ab(IMMOLATE), ab(SHADOWBURN), ab(SOUL_FIRE), ab(RAIN_PULSE)
    local daze, pyro, inc, flame = ab(DAZE), ab(PYRO_STUN), ab(INCINERATE), bf(SF_SHADOW)
    local swift = card(C_SWIFT).mods
    local swiftCd = ab(CORRUPTION).cd * BP / (BP + swift[1].value)
    local infernal, greater = pet(P_INFERNAL), node(10).mods
    local call = ab(8040).cd
    local hf, hfPulse, exh, exhPulse = ab(ULT_HELLFIRE), ab(HF_PULSE), ab(EXHAUSTION), ab(EXH_PULSE)
    eq(drain.cd, 20, "Drain Soul: per second")
    eq(hfPulse.cd, 20, "Hellfire: each second")
    eq(bf(SF_FIRE).mods[1].value, flame.mods[1].value, "Shadow and Flame's two buffs")
    eq(bf(SF_FIRE).duration, flame.duration, "Shadow and Flame's two buffs last as long")
    eq(trig(C_HARVEST).b, trig(C_DRAIN).b, "Soul Harvest's shard is Drain Soul's")
    local faces = {
      CARD_686 = pct(ab(SHADOW_BOLT).power) .. "% Shadow every " .. sec(ab(SHADOW_BOLT).cd) .. " s",
      CARD_172 = total(corr) .. "% Shadow over " .. sec(corr.duration) .. " s",
      CARD_172_NOTE = "A new foe every " .. sec(ab(CORRUPTION).cd) .. " s",
      CARD_980 = pct(agony.power * agonyStacks) .. "% Shadow over " .. sec(agony.duration) .. " s, building up",
      CARD_18265 = total(siphon) .. "% Shadow over " .. sec(siphon.duration) .. " s, heals " .. pct(siphon.leechBp) .. "%",
      CARD_1120 = pct(drain.power) .. "% Shadow per s, x" .. n((BP + drain.vsBp) / BP) .. " under " .. low .. "%",
      CARD_1120_NOTE = "A kill gives " .. n(trig(C_DRAIN).b / 10) .. " soul shard",
      -- Wrack's own ticks are among those it raises.
      CARD_1316697 = pct(wrack.power * wrack.duration / wrack.period * (BP + wrack.takenBp) / BP) .. "% Shadow over "
        .. sec(wrack.duration) .. " s, +" .. pct(wrack.takenBp) .. "% DoT taken",
      CARD_1316697_NOTE = "Every " .. sec(ab(WRACK).cd) .. " s, the foe with most DoTs",
      CARD_27243 = n(seed.cost / 10) .. " shard: " .. pct(burst.power) .. "% within " .. n(burst.radius)
        .. " + Corruption",
      CARD_27243_NOTE = "Every " .. sec(seed.cd) .. " s; a " .. sec(st(seed.status).duration) .. " s fuse, or its death",
      CARD_440892 = "+" .. pct(st(ELEM_ST).takenBp) .. "% damage taken by cursed foes",
      CARD_427712 = crits(mod(C_PANDEMIC)) .. "x crits: Shadow Bolt and Drain Soul",
      CARD_18094 = pct(trig(C_NIGHTFALL).chance) .. "% chance of a free Shadow Bolt",
      CARD_18094_NOTE = "On each Corruption tick",
      CARD_17804 = "+" .. pct(mod(C_SOUL_SIPHON)) .. "% Drain Soul per DoT, up to "
        .. n(card(C_SOUL_SIPHON).mods[1].each),
      CARD_18218 = n(trig(C_GRIM_REACH).b) .. " Corruption jump on death within " .. n(trig(C_GRIM_REACH).c),
      CARD_17810 = "+" .. pct(swift[2].value) .. "% Corruption, a new foe per " .. sec(swiftCd) .. " s",
      CARD_437032 = "+" .. n(trig(C_HARVEST).b / 10) .. " more shard per Drain Soul kill",
      CARD_688 = pct(imp.power) .. "% Fire every " .. sec(imp.cd) .. " s, never struck",
      CARD_697 = n(torment.cap) .. " foes within " .. n(torment.radius) .. " taunted every " .. sec(torment.cd) .. " s",
      CARD_712 = pct(ab(SU_LASH).power) .. "% Shadow lash, hunts walking foes",
      CARD_691 = "1 interrupt per " .. sec(lock.cd) .. " s, hunts casters",
      CARD_18788 = "+" .. pct(ward(W_SACRIFICE).mods[1].value) .. "% damage; the demon is consumed",
      CARD_5676 = pct(ab(SEARING).power) .. "% Fire every " .. sec(ab(SEARING).cd) .. " s",
      CARD_105174 = pct(ab(HAND_BURST).power) .. "% burst; 1 Wild Imp a shard, max " .. n(hand.costMax / hand.costStep),
      CARD_105174_NOTE = "Every " .. sec(hand.cd) .. " s; the imps stay " .. sec(pet(hand.pet).life) .. " s",
      CARD_1293695 = n(st(BRAND).charges) .. " branded demon hits, +" .. pct(imp.power * imp.vsBp / BP) .. "% each",
      CARD_1293695_NOTE = "Searing Pain brands a foe for " .. sec(st(BRAND).duration) .. " s",
      CARD_18769 = "+" .. pct(mod(C_UNHOLY)) .. "% demon damage",
      CARD_23785 = "+" .. pct(mod(C_DEMONOLOGIST)) .. "% damage, tower and demons",
      CARD_18694 = "+" .. pct(mod(C_IMPROVED_IMP)) .. "% Firebolt, " .. pct(ab(IMP_THORNS).power) .. "% Fire thorns",
      CARD_427733 = pct(cleave.power) .. "% cleave on " .. n(1 + cleave.cap) .. "; " .. sec(intercept.stunTicks)
        .. " s stun every " .. sec(intercept.cd) .. " s",
      CARD_412732 = "+" .. pct(mod(C_KNOWLEDGE)) .. "% spell damage",
      CARD_348 = pct(imm.power) .. "% Fire + " .. total(immo) .. "% burn over " .. sec(immo.duration) .. " s",
      CARD_1293817 = pct(ab(CONFLAG).power) .. "% Fire; eats the foe's Immolate",
      CARD_1293817_NOTE = "Every " .. sec(ab(CONFLAG).cd) .. " s, the toughest burning foe",
      CARD_17877 = n(sb.cost / 10) .. " shard: " .. pct(sb.power) .. "% Shadow, foe under " .. low .. "%",
      CARD_17877_NOTE = "Shard back if the foe dies in " .. sec(st(8411).duration) .. " s",
      CARD_6353 = n(sf.cost / 10) .. " shard: " .. pct(sf.power) .. "% Fire, the biggest foe",
      CARD_6353_NOTE = "Every " .. sec(sf.cd) .. " s, elites and bosses first",
      CARD_5740 = pct(pulse.power) .. "% Fire within " .. n(pulse.radius) .. ", "
        .. "up to " .. n(math.floor((ward(W_RAIN).life - 1) / pulse.cd) + 1) .. "x per "
        .. sec(ward(W_RAIN).life + ward(W_RAIN).redrop) .. " s",
      CARD_1225228 = "1 foe takes +" .. pct(st(HAVOC_ST).takenBp) .. "% damage till it dies",
      CARD_704 = "-" .. pct(st(RECKLESS_ST).armorDown) .. "% Armor on cursed foes",
      CARD_17959 = crits(mod(C_RUIN)) .. "x crits for Destruction spells",
      CARD_18119 = "+" .. pct(mod(C_AFTERMATH)) .. "% Immolate; hits slow " .. pct(daze.slowBp) .. "% for "
        .. sec(daze.slowTicks) .. " s",
      CARD_17793 = "+" .. pct(vuln.takenBp) .. "% Shadow taken " .. sec(vuln.duration) .. " s per bolt crit",
      CARD_17793_NOTE = "Hits only, not damage over time",
      CARD_18073 = sec(pyro.stunTicks) .. " s stun from Soul Fire",
      CARD_18073_NOTE = "Rain of Fire: " .. pct(trig(C_PYRO, 2).chance) .. "% chance per hit",
      CARD_412758 = pct(inc.power) .. "% Fire every " .. sec(inc.cd) .. " s, +" .. pct(inc.vsBp) .. "% if burning",
      CARD_426316 = "+" .. pct(flame.mods[1].value) .. "% Shadow/Fire " .. sec(flame.duration) .. " s, Immolate kept",
      CARD_426316_NOTE = "After Conflagrate / after Shadowburn",
      NODE_WARLOCK_1_FACE = "Ultimate: every enemy is Doomed; " .. sec(doom.period) .. " s later each takes "
        .. n(doom.power / corr.power) .. " Corruption ticks at once (bosses 25%).",
      NODE_WARLOCK_2_FACE = "The draft can offer Swift Corruption: Corruption every " .. sec(swiftCd)
        .. " s instead of " .. sec(ab(CORRUPTION).cd) .. " s, and " .. pct(swift[2].value) .. "% stronger.",
      NODE_WARLOCK_4_FACE = "+" .. pct(node(4).mods[1].value) .. "% crit chance for Shadow spells, +"
        .. pct(node(4).mods[2].value) .. "% tower health.",
      NODE_WARLOCK_5_FACE = "The first enemy to die while Doomed calls a Doomguard for " .. sec(pet(P_DOOMGUARD).life)
        .. " s: " .. pct(ab(DG_BOLT).power) .. "% Shadow every " .. sec(ab(DG_BOLT).cd) .. " s.",
      NODE_WARLOCK_6_FACE = "Ultimate: " .. pct(ab(INF_METEOR).power) .. "% Fire on every enemy and a "
        .. sec(ab(INF_METEOR).stunTicks) .. " s stun (bosses 25%, no stun); an Infernal fights for "
        .. sec(infernal.life) .. " s.",
      NODE_WARLOCK_8_FACE = "A fallen demon comes back after " .. sec(call * BP / (BP + node(8).mods[1].value))
        .. " s instead of " .. sec(call) .. " s.",
      NODE_WARLOCK_9_FACE = "The draft can offer Demonic Knowledge: +" .. pct(mod(C_KNOWLEDGE))
        .. "% spell damage, unless the demon is sacrificed.",
      NODE_WARLOCK_10_FACE = "The Infernal stays " .. sec(infernal.life * (BP + greater[1].value) / BP)
        .. " s instead of " .. sec(infernal.life) .. " s, and its Immolation reaches "
        .. n(ab(INF_IMMOLATION).radius * (BP + greater[2].value) / BP) .. " instead of "
        .. n(ab(INF_IMMOLATION).radius) .. ".",
      NODE_WARLOCK_11_FACE = "Ultimate: for " .. sec(bf(HF_BUFF).duration) .. " s, "
        .. pct(hfPulse.power * BP / immo.power) .. "% of an Immolate tick on every enemy each second (bosses 25%), for "
        .. pct(hf.hpCostBp) .. "% of the tower's health.",
      NODE_WARLOCK_13_FACE = "The draft can offer Shadow and Flame: Conflagrate keeps Immolate and gives +"
        .. pct(flame.mods[1].value) .. "% Shadow damage for " .. sec(flame.duration) .. " s; Shadowburn gives +"
        .. pct(bf(SF_FIRE).mods[1].value) .. "% Fire damage, and its shard returns on a death within "
        .. sec(st(8411).duration * (BP + mod(426316)) / BP) .. " s.",
      NODE_WARLOCK_14_FACE = "+" .. pct(node(14).mods[1].value) .. "% crit chance for Conflagrate.",
      NODE_WARLOCK_16_FACE = "Click the board to curse the ground within " .. n(ward(W_EXHAUST).radius) .. " for " .. sec(ward(W_EXHAUST).life) .. " s: "
        .. pct(exhPulse.slowBp) .. "% slower enemies, a soul shard per death. Every " .. sec(exh.cd) .. " s.",
    }
    local keys = T.localeKeys()
    for _, k in ipairs(T.sortedKeysAny(faces)) do
      local key = (k:match("^CARD_%d+$") and k .. "_FACE") or k
      eq(keys[key] and keys[key].text, faces[k], key)
    end
  end },
}

return {
  options = {
    -- From the boss's arrival the enemies on the board live through the
    -- rest of the run.
    step = function(w)
      if w.tick == 2101 then
        local ent = w.ent
        for i = 1, ent.orderN do
          local s = ent.order[i]
          if ent.alive[s] and ent.team[s] == World.TEAM_ENEMY then ent.hp[s], ent.maxHp[s] = 1000000, 1000000 end
        end
      end
    end,
    -- The Doomguard and the Infernal come with their nodes alone, which
    -- the tough runs do not own; the class tests see them fight.
    quiet = {
      [DG_BOLT] = "the Doomguard's bolt: node 5 only",
      [INF_IMMOLATION] = "the Infernal's Immolation: node 6 only",
      [INF_SLAM] = "the Infernal's slam: node 6 only",
    },
    -- The Demon slot's six cards in turn, 500 ticks each, then the Imp
    -- again while the enemies stand at the wall, for Improved Imp's
    -- Fire Shield.
    rotate = 500,
    ticks = 3500,
    -- The ultimate at tick 300, the crest of the tough waves' second
    -- group, so that Bane of Doom finds a field of enemies and one of them
    -- dies Doomed; at tick 400 the kit has cleared the field.
    inputs = { [300] = { "ult" }, [500] = { "place", 20 * 256, 30 * 256 }, [1700] = { "place", -30 * 256, 0 } },
    support = { C_IMPROVED_IMP },
    families = { "affliction", "demonology", "destruction" },
    -- Every family fights from range, and the kit's Rain of Fire kills
    -- most bodies within 20 of the tower: each far-death limit sits a few
    -- points under the family's share at the gate's seeds.
    feel = {
      [1] = { role = "ranged", farDeaths = 6 },
      [2] = { role = "ranged", farDeaths = 9 },
      [3] = { role = "ranged", farDeaths = 14 },
    },
  },
  tests = tests,
}
