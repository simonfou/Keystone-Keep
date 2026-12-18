-- Run threats: content whose rules declare threats draws one of them from
-- the run's seed alone, and its wave groups may list a count under each
-- threat. The draw and its spread, the streams it leaves alone, the
-- compile checks of counts and of relative directions, the schedule each
-- threat spawns, exact restores under every threat, and content without
-- threats, which ignores counts. Built on small content of its own,
-- registered at load as Content.sets.TH_*. Then the roster's threats
-- (Content/Roster.lua): the draw on a roster class, the base groups its
-- waves spawn without threats, each threat's enemies in every leaning
-- alternative, three alternatives group by group, restores of whole runs
-- under each threat, and the feel gates' seeds.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local World, Rng = Sim.World, Sim.Rng
local test, eq, check = T.test, T.eq, T.check

local NEAR = { { filter = D.F_ANY, score = D.S_NEAREST } }
local K_WALKER, K_BRUTE, K_ARCHER = 2, 3, 4

-- Seed i of the balance tools.
local function seedOf(i) return 1000 + 7919 * i end

local function g(kind, count, every, delay, more)
  local t = { enemy = kind, count = count, every = every, delay = delay }
  for k, v in pairs(more or {}) do t[k] = v end
  return t
end

-- A tower that never falls and never fires, enemies that deal no damage,
-- the rules' threats and the waves given.
local function base(threats, waves)
  return {
    rules = { spawnRadius = 100, armorK = 100, threats = threats },
    unit = 100,
    tower = { kind = 1, x = 0, y = 0, radius = 8, hp = 1000000, armor = 0, abilities = { 1 },
      mods = { { stat = D.M_CRIT, value = -500 } } },
    abilities = {
      { id = 1, act = D.ACT_STRIKE, cd = 1000, delay = 100000, range = 90, school = D.FROST, tags = D.TAG_SPELL,
        power = 0, sel = NEAR },
    },
    enemies = {
      { kind = K_WALKER, hp = 1000, armor = 0, radius = 2, speed = 100, damage = 0, cooldown = 20, range = 0 },
      { kind = K_BRUTE, hp = 1000, armor = 0, radius = 4, speed = 80, damage = 0, cooldown = 20, range = 0 },
      { kind = K_ARCHER, hp = 1000, armor = 0, radius = 3, speed = 120, damage = 0, cooldown = 20, range = 45 },
    },
    waves = waves,
  }
end

-- The waves: a plain first wave, a second whose groups list counts (one
-- in packs of 2, one that spawns only under some threats, one without
-- counts), and a third of two alternatives, the first listing counts.
local function waves()
  return {
    { at = 0, groups = { g(K_WALKER, 2, 10, 0) } },
    { at = 300, groups = {
      g(K_WALKER, 4, 10, 0, { pack = 2, counts = { 6, 2, 0, 4 } }),
      g(K_ARCHER, 0, 20, 10, { counts = { 0, 3, 1, 0 } }),
      g(K_BRUTE, 1, 1, 20),
    } },
    { at = 600, alts = {
      { groups = { g(K_WALKER, 2, 10, 0, { counts = { 4, 2, 2, 0 } }), g(K_BRUTE, 2, 30, 10, { counts = { 1, 2, 1, 2 } }) } },
      { groups = { g(K_ARCHER, 1, 1, 0) } },
    } },
  }
end

local sets = ns.Content.sets
sets.TH_FIX = base(4, waves())
-- The same waves in content without threats.
sets.TH_PLAIN = base(nil, waves())

-- Per threat (index 0: without threats), each group's spawns, in group
-- order: wave 1, wave 2's three, wave 3's alternatives' three.
local FULL = {
  [0] = { 2, 4, 0, 1, 2, 2, 1 },
  { 2, 6, 0, 1, 4, 1, 1 },
  { 2, 2, 3, 1, 2, 2, 1 },
  { 2, 0, 1, 1, 2, 1, 1 },
  { 2, 4, 0, 1, 0, 2, 1 },
}
-- Groups 1 to 4 lie outside the alternatives; groups 5 and 6 are wave
-- 3's first alternative, group 7 its second.
local OUTSIDE = 4
local ALT_GROUPS = { { 5, 6 }, { 7 } }

local function run(class, seed)
  return Sim.newRun({ seed = seed, keystone = 1, class = class })
end

-- The first seed index whose seed draws threat t on spec.
local function seedFor(spec, t)
  for i = 1, 1000 do
    if World.threatOf(spec, seedOf(i)) == t then return seedOf(i) end
  end
  error("no seed draws threat " .. t)
end

-- The error compiling content c raises, or nil.
local function compileError(c)
  local ok, err = pcall(Sim.compile, c)
  if ok then return nil end
  return err
end

test("threats: the seed alone draws the threat, uniformly, and moves no stream of the run", function()
  local spec = Sim.compile(sets.TH_FIX)
  eq(spec.threatN, 4, "four threats")
  local first = {}
  for i = 1, 12 do first[i] = World.threatOf(spec, seedOf(i)) end
  eq(table.concat(first, " "), "2 2 3 1 2 2 2 2 1 2 2 1", "seeds 1 to 12")
  local n = { 0, 0, 0, 0 }
  for i = 1, 10000 do
    local t = World.threatOf(spec, seedOf(i))
    n[t] = n[t] + 1
  end
  eq(table.concat(n, " / "), "2481 / 2511 / 2513 / 2495", "over 10000 seeds")
  local plain = Sim.compile(sets.TH_PLAIN)
  eq(plain.threatN, 0, "no threats")
  eq(World.threatOf(plain, seedOf(1)), 0, "content without threats draws none")
  for i = 1, 8 do
    local seed = seedOf(i)
    local w, p = run("TH_FIX", seed), run("TH_PLAIN", seed)
    eq(w.threat, first[i], "the run's threat, seed " .. i)
    eq(p.threat, 0, "no threat without threats, seed " .. i)
    eq(Rng.find(w, Rng.SPAWN, 0), 0, "no substream 0 of SPAWN")
    eq(w.rng.n, p.rng.n, "as many streams")
    for h = 1, w.rng.n do
      eq(w.rng.purpose[h] .. ":" .. w.rng.index[h], p.rng.purpose[h] .. ":" .. p.rng.index[h], "stream " .. h)
    end
    for k = 1, #p.rng.s do eq(w.rng.s[k], p.rng.s[k], "stream word " .. k) end
  end
end, nil, 14)

test("threats: counts compile one a threat, in whole packs, and content without threats ignores them", function()
  local function with(threats, mod)
    local c = base(threats, waves())
    mod(c.waves[2].groups)
    return c
  end
  eq(compileError(with(4, function(gs) gs[1].counts = { 6, 2, 0 } end)), "a group's counts are not one a threat",
    "three counts for four threats")
  eq(compileError(with(4, function(gs) gs[1].counts = { 6, 2, 0, 4, 2 } end)), "a group's counts are not one a threat",
    "five counts")
  eq(compileError(with(4, function(gs) gs[1].counts = 6 end)), "a group's counts are not one a threat", "not a list")
  eq(compileError(with(4, function(gs) gs[2].counts = { 0, -1, 1, 0 } end)), "content field 2 out of range", "under 0")
  eq(compileError(with(4, function(gs) gs[2].counts = { 0, 3, 1001, 0 } end)), "content field 3 out of range",
    "over 1000")
  local frac = compileError(with(4, function(gs) gs[2].counts = { 0, 1.5, 1, 0 } end))
  check(frac and frac:find("non%-integer"), "not whole: " .. tostring(frac))
  eq(compileError(with(4, function(gs) gs[1].counts = { 6, 3, 0, 4 } end)),
    "a group's count is not a whole number of packs", "half a pack")
  eq(compileError(with(4, function(gs) gs[3].count = 0 end)), "content field count out of range",
    "count 0 without counts")
  eq(compileError(with(nil, function(gs) gs[3].count = 0 end)), "content field count out of range",
    "count 0 without counts, without threats")
  local spec = Sim.compile(sets.TH_FIX)
  eq(spec.anyThreatCount, 1, "counts compiled")
  eq(table.concat(spec.groupThreatCount[2], " "), "6 2 0 4", "group 2's counts")
  eq(spec.groupThreatCount[4], nil, "a group without counts holds none")
  -- Without threats the counts are not read, whatever they hold.
  local plain = Sim.compile(with(nil, function(gs) gs[1].counts = { 1, 2 } end))
  eq(plain.anyThreatCount, 0, "counts ignored")
  eq(plain.groupThreatCount[2], nil, "group 2 holds none")
  eq(plain.groupCount[2], 4, "group 2 spawns its count")
  -- Threats past the most a content may declare.
  eq(compileError(base(World.THREAT_MAX + 1, waves())), "content field threats out of range", "too many threats")
  check(compileError(base(World.THREAT_MAX, waves())) ~= nil, "eight threats, counts of four")
end)

-- Eight threats, the most content may declare: one group, whose count
-- under threat t is t.
sets.TH_EIGHT = base(8, { { at = 0, groups = { g(K_WALKER, 2, 10, 0, { counts = { 1, 2, 3, 4, 5, 6, 7, 8 } }) } } })

test("threats: content declares up to eight, and the draw reaches each of them", function()
  eq(compileError(base(9, waves())), "content field threats out of range", "nine threats")
  eq(compileError(sets.TH_EIGHT), nil, "eight threats, counts of eight")
  local spec = Sim.compile(sets.TH_EIGHT)
  eq(spec.threatN, 8, "eight threats")
  local n, seen = {}, {}
  for i = 1, 2000 do
    local t = World.threatOf(spec, seedOf(i))
    n[t] = (n[t] or 0) + 1
    if not seen[t] then seen[t] = seedOf(i) end
  end
  local parts, sum = {}, 0
  for t = 1, 8 do
    parts[t] = n[t] or 0
    sum = sum + (n[t] or 0)
  end
  eq(sum, 2000, "every draw is 1 to 8")
  for t = 1, 8 do check((n[t] or 0) > 0, ("threat %d drawn over 2000 seeds: %s"):format(t, table.concat(parts, " "))) end
  -- The run of a seed that draws threat 8 spawns the group's eighth count.
  local w = run("TH_EIGHT", seen[8])
  eq(w.threat .. " " .. w.sched.left[1], "8 8", "threat 8: its count")
end)

test("threats: a boss group spawns its boss under every threat, and in content without threats", function()
  local K_BOSS = 9
  -- Wave 2, the last, holds the boss group, counts as given, and a walker
  -- group. With early, wave 1 holds that group and wave 2 a boss group of
  -- count 1.
  local function boss(threats, count, counts, early)
    local tried, plain = g(K_BOSS, count, 1, 0, { counts = counts }), g(K_BOSS, 1, 1, 0)
    local c = base(threats, {
      { at = 0, groups = { g(K_WALKER, 2, 10, 0), early and tried or nil } },
      { at = 300, groups = { early and plain or tried, g(K_WALKER, 2, 10, 0) } },
    })
    c.enemies[#c.enemies + 1] = { kind = K_BOSS, hp = 1000, armor = 0, radius = 4, speed = 80, damage = 0,
      cooldown = 20, range = 0, flags = D.FLAG_BOSS }
    return c
  end
  local NONE = "a boss group spawns no boss"
  eq(compileError(boss(2, 1, { 1, 0 })), NONE, "a boss group of 0 under a threat")
  eq(compileError(boss(4, 1, { 1, 1, 0, 1 })), NONE, "a boss group of 0 under the third of four threats")
  eq(compileError(boss(nil, 0, { 1 })), NONE, "a boss group of count 0 without threats")
  eq(compileError(boss(2, 0, { 1, 1 })), nil, "count 0, a boss under every threat")
  eq(compileError(boss(nil, 1, { 0 })), nil, "without threats, a boss group of count 1 ignores its counts")
  eq(compileError(boss(2, 1, nil)), nil, "a boss group without counts")
  -- The rule holds in every wave, not only in the last.
  eq(compileError(boss(2, 1, { 1, 0 }, true)), NONE, "an earlier wave's boss group of 0 under a threat")
  eq(compileError(boss(nil, 0, { 1 }, true)), NONE, "an earlier wave's boss group of count 0 without threats")
  eq(compileError(boss(2, 0, { 1, 1 }, true)), nil, "an earlier wave's boss group, a boss under every threat")
  -- A group of another enemy may still spawn nothing.
  local walker = boss(nil, 1, nil)
  walker.waves[2].groups[2].count, walker.waves[2].groups[2].counts = 0, { 2 }
  eq(compileError(walker), nil, "a walker group of count 0 without threats")
end)

test("threats: a relative direction needs an earlier group that spawns under every threat", function()
  local function turning(threats, counts)
    return base(threats, {
      { at = 0, groups = {
        g(K_WALKER, 2, 10, 0, { counts = counts }),
        g(K_WALKER, 2, 10, 5, { turn = 128 }),
      } },
    })
  end
  local NO = "a relative direction has no event before it"
  eq(compileError(turning(4, { 2, 2, 0, 2 })), NO, "an anchor that spawns nothing under one threat")
  eq(compileError(turning(4, { 2, 2, 2, 2 })), nil, "an anchor under every threat")
  eq(compileError(turning(4, nil)), nil, "an anchor without counts")
  -- Under threats its counts decide, whatever its count.
  local listed = turning(4, { 2, 2, 2, 2 })
  listed.waves[1].groups[1].count = 0
  eq(compileError(listed), nil, "an anchor of count 0 that spawns under every threat")
  local zero = turning(nil, { 2, 2, 2, 2 })
  zero.waves[1].groups[1].count = 0
  eq(compileError(zero), NO, "an anchor of count 0 without threats")
  eq(compileError(turning(nil, { 0, 0, 0, 0 })), nil, "counts ignored without threats")
end)

test("threats: each threat's schedule is its counts, and exactly those bodies spawn", function()
  local spec = Sim.compile(sets.TH_FIX)
  for t = 0, 4 do
    local class = t == 0 and "TH_PLAIN" or "TH_FIX"
    local seed = t == 0 and seedOf(1) or seedFor(spec, t)
    local w = run(class, seed)
    eq(w.threat, t, "the threat drawn")
    local left, sum = {}, 0
    for gi = 1, w.spec.groupN do
      left[gi] = w.sched.left[gi]
      eq(World.groupFull(w, gi), FULL[t][gi], ("threat %d, group %d's spawns"):format(t, gi))
      if gi <= OUTSIDE then sum = sum + left[gi] end
    end
    eq(table.concat(left, " "), table.concat(FULL[t], " "), "threat " .. t .. ": spawns left")
    eq(w.sched.remaining, sum, "threat " .. t .. ": spawns to come")
    while w.tick < 1200 do
      Sim.step(w)
      Sim.drainEvents(w, function() end)
    end
    eq(w.status, "running", "threat " .. t .. ": the tower stands")
    eq(w.sched.remaining, 0, "threat " .. t .. ": every spawn made")
    local a = w.sched.pick[3]
    for _, gi in ipairs(ALT_GROUPS[a]) do sum = sum + FULL[t][gi] end
    eq(w.enemyCount, sum, "threat " .. t .. ": the bodies spawned")
  end
end)

-- Plays w to tick limit, its hash every 100 ticks into hashes when given.
local function playTo(w, limit, hashes)
  while w.status == "running" and w.tick < limit do
    Sim.step(w)
    Sim.drainEvents(w, function() end)
    if hashes and w.tick % 100 == 0 then hashes[w.tick] = Sim.hash(w) end
  end
end

test("threats: a run restored at any point plays as the plain run, under every threat", function()
  local spec = Sim.compile(sets.TH_FIX)
  for t = 0, 4 do
    local class = t == 0 and "TH_PLAIN" or "TH_FIX"
    local seed = t == 0 and seedOf(1) or seedFor(spec, t)
    local w = run(class, seed)
    local hashes = {}
    playTo(w, 1200, hashes)
    local want = Sim.hash(w) .. " " .. w.status .. " " .. w.wave .. " " .. w.tick
    for _, at in ipairs({ 0, 15, 305, 350, 600, 640, 900 }) do
      local r = run(class, seed)
      playTo(r, at)
      local snap = Sim.snapshot(r)
      local back = assert(Sim.restore(snap))
      eq(back.threat, t, ("threat %d, tick %d: the threat restored"):format(t, at))
      eq(Sim.snapshot(back), snap, ("threat %d, tick %d: re-snapshot"):format(t, at))
      while back.status == "running" and back.tick < 1200 do
        Sim.step(back)
        Sim.drainEvents(back, function() end)
        if hashes[back.tick] then eq(Sim.hash(back), hashes[back.tick], ("threat %d, from %d: tick %d"):format(t, at, back.tick)) end
      end
      eq(Sim.hash(back) .. " " .. back.status .. " " .. back.wave .. " " .. back.tick, want,
        ("threat %d, restored at tick %d"):format(t, at))
    end
  end
end, nil, 2)

test("threats: restore bounds a group's spawns left by its count under the run's threat", function()
  local spec = Sim.compile(sets.TH_FIX)
  local function reason(w)
    local _, err = Sim.restore(Sim.snapshot(w))
    return err
  end
  -- Threat 3: wave 2's first group spawns nothing, though its count is 4.
  local w = run("TH_FIX", seedFor(spec, 3))
  check(Sim.restore(Sim.snapshot(w)), "a good snapshot")
  w.sched.left[2], w.sched.remaining = 2, w.sched.remaining + 2
  eq(reason(w), "snapshot schedule out of range", "spawns left past the threat's count")
  -- Threat 1: the same group holds 6, past its count of 4.
  local v = run("TH_FIX", seedFor(spec, 1))
  eq(v.sched.left[2], 6, "the threat's count")
  check(Sim.restore(Sim.snapshot(v)), "spawns left up to the threat's count")
  v.sched.left[2], v.sched.remaining = 8, v.sched.remaining + 2
  eq(reason(v), "snapshot schedule out of range", "past the threat's count")
  -- An alternative still to pick holds the threat's count.
  local a = run("TH_FIX", seedFor(spec, 4))
  eq(a.sched.left[5], 0, "threat 4: the alternative's group spawns nothing")
  check(Sim.restore(Sim.snapshot(a)), "a good snapshot")
  a.sched.left[5] = 2
  eq(reason(a), "snapshot schedule out of range", "an alternative still to pick past its threat's count")
end)

---------------------------------------------------------------------------
-- The roster's threats (Content/Roster.lua)

local R = ns.Content.roster
local nameOf = {}
for name, kind in pairs(R.kinds) do nameOf[kind] = name end

-- The waves that lean towards the run's threat.
local function leans(w) return w >= 3 and w <= 19 and w ~= 10 end

-- The roster's waves compiled under rules without threats (with its
-- family pairs): per group that spawns (count above 0), its wave,
-- alternative, enemy index under pair 1, count, pack, rows, arc,
-- interval, first event and turn, hashed. These are the base groups
-- alone: the groups of a run threat's package never spawn there.
local OPT_IN_HASH = 2587208442104686
local OPT_IN_GROUPS = 204

-- Three alternatives as the roster lists them, by pair 1's kinds: each
-- group, "KIND count" when no threat moves it, "KIND count {c1,c2,c3,c4}"
-- when its count under each threat differs, "+KIND {c1,c2,c3,c4}/pack
-- every E delay D" for a group that spawns only under its threat.
local SPOTS = {
  ["3.1"] = "FORAGER 40 {40,24,32,24}; HUNTER 6 {0,6,6,3}; COASTRUNNER 4; +FORAGER {16,0,0,0}/8 every 200 delay 40;"
    .. " +BANSHEE {0,2,0,0}/2 every 1 delay 120; +ZOMBIE {0,0,1,0}/1 every 1 delay 100;"
    .. " +HORROR {0,0,0,1}/1 every 1 delay 0",
  ["13.2"] = "FORAGER 42 {42,28,28,28}; RAT 56 {56,42,42,42}; ZOMBIE 4 {0,2,4,4}; HUNTER 8 {0,8,4,8};"
    .. " +FORAGER {28,0,0,0}/14 every 200 delay 40; +BANSHEE {0,2,0,0}/2 every 1 delay 120;"
    .. " +HUNTER {0,3,0,0}/3 every 1 delay 80; +ZOMBIE {0,0,2,0}/2 every 1 delay 100;"
    .. " +HORROR {0,0,0,1}/1 every 1 delay 0",
  ["19.3"] = "FORAGER 64 {64,48,48,48}; BANSHEE 12 {8,12,10,8}; SKELETON 36 {24,24,24,36};"
    .. " +FORAGER {48,0,0,0}/16 every 180 delay 40; +BANSHEE {0,2,0,0}/2 every 1 delay 120;"
    .. " +HUNTER {0,3,0,0}/3 every 1 delay 80; +ZOMBIE {0,0,2,0}/2 every 1 delay 100;"
    .. " +HORROR {0,0,0,1}/1 every 1 delay 0; +SKELETON {0,0,0,8}/8 every 1 delay 20",
}

test("threats: the roster declares four, and draws them as any content with four does", function()
  eq(R.rules.threats, 4, "four threats")
  local spec = Sim.compile(Sim.contentFor("WARRIOR"))
  eq(spec.threatN, 4, "a roster class compiles them")
  local first = {}
  for i = 1, 12 do first[i] = World.threatOf(spec, seedOf(i)) end
  eq(table.concat(first, " "), "2 2 3 1 2 2 2 2 1 2 2 1", "seeds 1 to 12")
  -- The threats' kinds: swarms, casters, sappers, brutes; the bosses none.
  local by = { {}, {}, {}, {} }
  for kind, t in pairs(R.threatKinds) do by[t][#by[t] + 1] = nameOf[kind] end
  for t = 1, 4 do table.sort(by[t]) end
  eq(table.concat(by[1], " ") .. " | " .. table.concat(by[2], " ") .. " | " .. table.concat(by[3], " ") .. " | "
    .. table.concat(by[4], " "), "COASTRUNNER FORAGER HOUND KOBOLD NIGHTRUNNER OGRE OUTRUNNER PIRATE RAT THUG | "
    .. "BANSHEE EVOKER HELLCALLER HIGHWAYMAN HUNTER LASHER MYSTIC OGRELORD OGRESHAMAN ORACLE SCOUT SQUALLSHAPER "
    .. "SUMMONER TASKMASTER | ENGINEER FIREGUT INFERNAL ZOMBIE | ENFORCER FELGUARD HORROR LESSERFEL OGREBRUTE SHREDDER "
    .. "SKELETON WATCHER",
    "each threat's kinds")
  -- A kind of a later family holds the threat of its twin, the kind 17 x
  -- its block below it (block 1 the Defias, 2 the gnolls and kobolds, 3
  -- the ogres, 4 the demons), whose slot it fills.
  for kind, t in pairs(R.threatKinds) do
    local block = math.floor((kind - 50) / 17)
    if block >= 1 then eq(t, R.threatKinds[kind - 17 * block], nameOf[kind] .. ": its twin's threat") end
  end
  for _, e in ipairs(R.enemies) do
    if T.Sim.Int.hasBit(e.flags or 0, D.FLAG_ELITE) or T.Sim.Int.hasBit(e.flags or 0, D.FLAG_BOSS) then
      eq(R.threatKinds[e.kind], nil, nameOf[e.kind] .. ": a boss has no threat")
    end
  end
end)

test("threats: the roster's waves read without threats spawn their base groups; the example sets keep their hashes",
  function()
  local spec = Sim.compile({
    rules = { spawnRadius = 100, armorK = 100, pairs = R.rules.pairs },
    unit = 1000,
    tower = { kind = 1, x = 0, y = 0, radius = 8, hp = 1000, armor = 0, abilities = { 1 } },
    abilities = { { id = 1, act = D.ACT_STRIKE, cd = 4, range = 99, school = D.FROST, tags = D.TAG_SPELL, power = 1,
      sel = NEAR } },
    enemies = R.enemies,
    waves = R.waves,
  })
  eq(spec.threatN, 0, "no threats")
  local out = {}
  for gi = 1, spec.groupN do
    if spec.groupCount[gi] > 0 then
      out[#out + 1] = { spec.groupWave[gi], spec.groupAlt[gi], spec.groupPairEnemy[gi][1], spec.groupCount[gi],
        spec.groupPack[gi], spec.groupRows[gi], spec.groupArc[gi], spec.groupEvery[gi], spec.groupAt[gi],
        spec.groupTurn[gi] }
    end
  end
  eq(#out, OPT_IN_GROUPS, "the groups that spawn")
  eq(Sim.contentHash(out), OPT_IN_HASH, "each group as before")
  eq(Sim.contentHash(ns.Content.legacy), 1538157012484578, "the legacy set")
  eq(Sim.contentHash(ns.Content.sets.TEST), 2100077379000669, "the fixture set")
end)

test("threats: under each threat and pair, each leaning alternative holds the threat's enemies; the others list no counts", function()
  for w, wave in ipairs(R.waves) do
    for a, set in ipairs(wave.alts) do
      local where = ("wave %d alternative %d"):format(w, a)
      local listed = false
      for _, grp in ipairs(set.groups) do
        if grp.counts then listed = true end
      end
      eq(listed, leans(w), where .. ": lists counts")
      if leans(w) then
        for t = 1, 4 do
          for p = 1, R.rules.pairs do
            local bodies = 0
            for _, grp in ipairs(set.groups) do
              local c = grp.counts and grp.counts[t] or grp.count
              if R.threatKinds[grp.enemies[p]] == t then bodies = bodies + c end
            end
            check(bodies > 0, ("%s, threat %d, pair %d: none of its enemies"):format(where, t, p))
          end
        end
      end
    end
  end
end)

test("threats: three alternatives read group by group, counts included", function()
  for spot, want in pairs(SPOTS) do
    local w, a = spot:match("^(%d+)%.(%d+)$")
    local parts = {}
    for _, grp in ipairs(R.waves[tonumber(w)].alts[tonumber(a)].groups) do
      local name = nameOf[grp.enemies[1]]
      if grp.counts == nil then
        parts[#parts + 1] = name .. " " .. grp.count
      elseif grp.count == 0 then
        parts[#parts + 1] = ("+%s {%s}/%d every %d delay %d"):format(name, table.concat(grp.counts, ","), grp.pack,
          grp.every, grp.delay)
      else
        parts[#parts + 1] = ("%s %d {%s}"):format(name, grp.count, table.concat(grp.counts, ","))
      end
    end
    eq(table.concat(parts, "; "), want, "alternative " .. spot)
  end
end)

-- Plays a roster class's run, the first offer of every draft picked, to
-- its end or tick limit (the run limit when nil); on(w), when given, runs
-- before every step.
local function playRoster(w, on, limit)
  while w.status == "running" and w.tick < (limit or T.Balance.LIMIT) do
    if on then on(w) end
    if w.draft.open == 1 then Sim.queueInput(w, "pick", w.draft.offerN > 0 and 1 or 0) end
    Sim.step(w)
    Sim.drainEvents(w, function() end)
  end
end

-- The Warrior with a tower of ten times the health, whose runs reach wave
-- 12 under every threat.
do
  local c = T.deepCopy(ns.Content.sets.WARRIOR)
  c.tower.hp = 10 * c.tower.hp
  sets.TH_TOUGH = c
end

test("threats: a roster run restored at the starter draft, after a draft, on waves 3, 6 and 12 and at tick 5000 "
  .. "ends as the plain run, under every threat", function()
  local spec = Sim.compile(Sim.contentFor("TH_TOUGH"))
  for t = 1, 4 do
    local seed = seedFor(spec, t)
    local w = Sim.newRun({ seed = seed, keystone = 1, class = "TH_TOUGH" })
    eq(w.threat, t, "the threat drawn")
    local snaps, order = {}, {}
    local function take(name)
      if not snaps[name] then
        snaps[name] = Sim.snapshot(w)
        order[#order + 1] = name
      end
    end
    take("starter")
    local drafts = 0
    playRoster(w, function(v)
      if v.draft.open == 1 and v.draft.n == 1 then drafts = 1 end
      if drafts == 1 and v.draft.open == 0 then take("draft 1") end
      for _, k in ipairs({ 3, 6, 12 }) do
        if v.wave == k then take("wave " .. k) end
      end
      if v.tick == 5000 then take("tick 5000") end
    end)
    local want = Sim.hash(w) .. " " .. w.status .. " " .. w.wave .. " " .. w.tick
    eq(table.concat(order, ", "), "starter, draft 1, wave 3, wave 6, tick 5000, wave 12", "threat " .. t .. ": every point")
    for _, name in ipairs(order) do
      local r = assert(Sim.restore(snaps[name]))
      eq(r.threat, t, ("threat %d, %s: the threat restored"):format(t, name))
      playRoster(r)
      eq(Sim.hash(r) .. " " .. r.status .. " " .. r.wave .. " " .. r.tick, want, ("threat %d: restored at %s"):format(t,
        name))
    end
  end
end, nil, 20)

test("threats: a roster run at the lowest and the highest seed restores its threat and plays on as the plain run",
  function()
  -- Seed 1 draws threat 1 and the highest seed threat 4.
  for _, case in ipairs({ { 1, 1 }, { D.SEED_MAX, 4 } }) do
    local seed, t = case[1], case[2]
    local w = Sim.newRun({ seed = seed, keystone = 1, class = "WARRIOR" })
    eq(w.threat, t, ("seed %d: the threat drawn"):format(seed))
    local snaps = { Sim.snapshot(w) }
    playRoster(w, function(v) if v.tick == 600 and not snaps[2] then snaps[2] = Sim.snapshot(v) end end, 1500)
    check(snaps[2], ("seed %d: a snapshot at tick 600"):format(seed))
    local want = Sim.hash(w) .. " " .. w.status .. " " .. w.wave .. " " .. w.tick
    for k, snap in ipairs(snaps) do
      local back, err = Sim.restore(snap)
      check(back, ("seed %d, snapshot %d: restored: %s"):format(seed, k, tostring(err)))
      eq(back.threat, t, ("seed %d, snapshot %d: the threat restored"):format(seed, k))
      playRoster(back, nil, 1500)
      eq(Sim.hash(back) .. " " .. back.status .. " " .. back.wave .. " " .. back.tick, want,
        ("seed %d, snapshot %d: plays on as the plain run"):format(seed, k))
    end
  end
end, nil, 4)

test("threats: the feel gates read as many seeds of each threat, the first of each in seed order, the roster's "
  .. "pairs as alike as eight seeds allow", function()
  local Feel = T.Feel
  local spec = Sim.compile(Sim.contentFor("DRUID"))
  local seeds = Feel.gateSeeds(Sim, "DRUID")
  local pairN = spec.pairN
  eq(#seeds, Feel.GATE_SEEDS, "the gate's seed count")
  eq(pairN, 11, "the roster's eleven family pairs")
  -- The first two seeds of each threat, in i order, each taken while its
  -- pair holds fewer than its share (eight over the pairs, rounded down),
  -- or its share while fewer pairs than the remainder hold one more.
  local share, over = math.floor(8 / pairN), 8 % pairN
  local want, per, perPair = {}, { 0, 0, 0, 0 }, {}
  for p = 1, pairN do perPair[p] = 0 end
  local i = 0
  while #want < 8 do
    i = i + 1
    local t = World.threatOf(spec, seedOf(i))
    local p = World.pairOf(spec, seedOf(i))
    if per[t] < 2 and (perPair[p] < share or perPair[p] == share and over > 0) then
      if perPair[p] == share then over = over - 1 end
      per[t] = per[t] + 1
      perPair[p] = perPair[p] + 1
      want[#want + 1] = seedOf(i)
    end
  end
  eq(table.concat(seeds, " "), table.concat(want, " "), "two seeds of each threat")
  local n, np = { 0, 0, 0, 0 }, {}
  for p = 1, pairN do np[p] = 0 end
  for _, seed in ipairs(seeds) do
    local t = World.threatOf(spec, seed)
    n[t] = n[t] + 1
    local p = World.pairOf(spec, seed)
    np[p] = np[p] + 1
  end
  eq(table.concat(n, " "), "2 2 2 2", "each threat twice")
  table.sort(np, function(a, b) return a > b end)
  eq(table.concat(np, " "), "1 1 1 1 1 1 1 1 0 0 0", "the pairs as alike as eight seeds allow")
  -- docs/classes.md lists the roster's gate seeds by their index i.
  local idx = {}
  for k, seed in ipairs(seeds) do idx[k] = ("%d"):format((seed - 1000) / 7919) end
  local list = table.concat(idx, ", ", 1, #idx - 1) .. " and " .. idx[#idx]
  local page = T.readFile(T.root .. "/docs/classes.md"):gsub("%s+", " ")
  check(page:find("on the roster i = " .. list .. ")", 1, true), "docs/classes.md lists the gate's seeds: i = " .. list)
  eq(table.concat(Feel.gateSeeds(Sim, "LEGACY"), " "), table.concat(Feel.seeds(Feel.GATE_SEEDS), " "),
    "content without threats: the first seeds")
end)

test("threats: the feel gates' seeds give up on a threat that no seed draws", function()
  local Feel = T.Feel
  -- A simulation whose two-threat content always draws threat 1; it
  -- raises past twice the seeds the search may look at, so that a search
  -- without its bound fails here instead of running on.
  local draws = 0
  local stub = {
    compile = function() return { threatN = 2 } end,
    contentFor = function() return {} end,
    World = { threatOf = function()
      draws = draws + 1
      if draws > 2 * Feel.GATE_SCAN then error("unbounded", 0) end
      return 1
    end },
  }
  local ok, err = pcall(Feel.gateSeeds, stub, "ANY")
  check(not ok, "no seed list")
  eq(err, "no seed draws threat 2 in the first 1000", "the threat no seed draws")
  eq(draws, 1000, "the seeds looked at")
  eq(Feel.GATE_SCAN, 1000, "the seeds the search looks at")
end)
