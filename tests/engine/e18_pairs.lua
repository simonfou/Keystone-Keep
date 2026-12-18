-- Family pairs: content whose rules declare pairs draws one of them from
-- the run's seed alone, a wave's alternative may list the pair it belongs
-- to, and a group may name its enemy under each pair. The draw and its
-- spread beside the threat's, the streams it leaves alone, the pick among
-- the pair's alternatives, the kind a group spawns under each pair, the
-- compile checks, the bodies each pair spawns and the win its last wave
-- decides, exact restores and replays under every pair, no allocation in
-- step, and content without pairs picking as before. Built on small
-- content of its own, registered at load as Content.sets.PR_*.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local World, Rng, Int = Sim.World, Sim.Rng, Sim.Int
local Balance = T.Balance
local test, eq, check = T.test, T.eq, T.check

local NEAR = { { filter = D.F_ANY, score = D.S_NEAREST } }
local K_WALKER, K_BRUTE, K_ARCHER, K_BOSS_A, K_BOSS_B = 2, 3, 4, 5, 6

-- Seed i of the balance tools.
local function seedOf(i) return 1000 + 7919 * i end

local function g(kind, count, every, delay)
  return { enemy = kind, count = count, every = every, delay = delay }
end

-- An alternative of the groups given, in pair p (nil: every pair).
local function alt(p, ...)
  return { pair = p, groups = { ... } }
end

-- A tower that never falls and never fires, enemies that deal no damage,
-- the rules' threats and pairs and the waves given.
local function base(threats, pairN, waves)
  return {
    rules = { spawnRadius = 100, armorK = 100, threats = threats, pairs = pairN },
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
      { kind = K_BOSS_A, hp = 1000, armor = 0, radius = 4, speed = 100, damage = 0, cooldown = 20, range = 0,
        flags = D.FLAG_BOSS },
      { kind = K_BOSS_B, hp = 1000, armor = 0, radius = 4, speed = 100, damage = 0, cooldown = 20, range = 0,
        flags = D.FLAG_BOSS },
    },
    waves = waves,
  }
end

-- The waves, with each alternative's pair when paired: a plain first
-- wave; a second of four alternatives, one per pair and one shared; a
-- third of three that list no pair; a last of four with the bosses, pair
-- 2 holding one of them alone.
local function waves(paired)
  local function p(n) return paired and n or nil end
  return {
    { at = 0, groups = { g(K_WALKER, 2, 10, 0) } },
    { at = 300, alts = {
      alt(p(1), g(K_WALKER, 3, 10, 0)),
      alt(p(2), g(K_BRUTE, 2, 20, 0)),
      alt(p(3), g(K_ARCHER, 4, 10, 0)),
      alt(nil, g(K_WALKER, 1, 10, 0), g(K_ARCHER, 1, 10, 5)),
    } },
    { at = 600, alts = {
      alt(nil, g(K_WALKER, 2, 10, 0)),
      alt(nil, g(K_BRUTE, 1, 10, 0)),
      alt(nil, g(K_ARCHER, 3, 10, 0)),
    } },
    { at = 900, alts = {
      alt(p(1), g(K_BOSS_A, 1, 1, 0), g(K_WALKER, 2, 10, 0)),
      alt(p(3), g(K_BOSS_B, 1, 1, 0)),
      alt(p(2), g(K_BOSS_A, 1, 1, 0)),
      alt(p(3), g(K_BOSS_A, 1, 1, 0), g(K_BRUTE, 1, 10, 0)),
    } },
  }
end

local sets = ns.Content.sets
sets.PR_FIX = base(4, 3, waves(true))
-- The same waves without pairs, with and without threats.
sets.PR_PLAIN = base(4, nil, waves(false))
sets.PR_BARE = base(nil, nil, waves(false))
-- One pair, every alternative listing it or none.
local function onePair()
  local w = waves(false)
  w[2].alts[1].pair, w[4].alts[2].pair = 1, 1
  return base(nil, 1, w)
end
sets.PR_ONE = onePair()

-- A tower that kills, two threats and three pairs, and a last wave of one
-- alternative per pair, each with a boss of its own.
local function winning()
  local c = base(2, 3, {
    { at = 0, groups = { { enemy = K_WALKER, count = 1, counts = { 1, 2 }, every = 10, delay = 0 } } },
    { at = 300, alts = {
      alt(1, g(K_BOSS_A, 1, 1, 0), { enemy = K_WALKER, count = 0, counts = { 0, 3 }, every = 5, delay = 0 }),
      alt(2, g(K_BOSS_B, 1, 1, 0)),
      alt(3, g(K_BRUTE, 1, 1, 0), g(K_WALKER, 2, 5, 0)),
    } },
  })
  c.tower.mods = nil
  c.abilities[1].cd, c.abilities[1].delay, c.abilities[1].power = 3, nil, 30000
  c.enemies[2].flags = D.FLAG_BOSS
  for _, e in ipairs(c.enemies) do e.hp = e.flags and 300 or 100 end
  return c
end
sets.PR_WIN = winning()

-- Per pair, the alternatives of waves 2 and 4 it picks among.
local LIST = {
  { { 1, 4 }, { 1 } },
  { { 2, 4 }, { 3 } },
  { { 3, 4 }, { 2, 4 } },
}

-- Per wave, each alternative's bodies; wave 1's 2 lie outside them.
local BODIES = {
  [2] = { 3, 2, 4, 2 },
  [3] = { 2, 1, 3 },
  [4] = { 3, 1, 1, 2 },
}

local function run(class, seed)
  return Sim.newRun({ seed = seed, keystone = 1, class = class })
end

-- The first seed index from first whose seed draws pair p on spec.
local function seedFor(spec, p, first)
  for i = first or 1, 1000 do
    if World.pairOf(spec, seedOf(i)) == p then return seedOf(i) end
  end
  error("no seed draws pair " .. p)
end

-- The error compiling content c raises, or nil.
local function compileError(c)
  local ok, err = pcall(Sim.compile, c)
  if ok then return nil end
  return err
end

-- The first draw of wave k's SPAWN substream, for seed, on a copy.
local function firstZ(seed, k)
  local words = Rng.streamWords(seed, Rng.SPAWN, k)
  return Rng.nextZ(words, 0)
end

-- The pick among n alternatives of a wave that lists no pair.
local function plainPick(seed, k, n)
  return Int.floorDiv((firstZ(seed, k) - 1) * n, Rng.M1) + 1
end

-- Plays w to tick limit, its hash every 100 ticks into hashes when given.
local function playTo(w, limit, hashes)
  while w.status == "running" and w.tick < limit do
    Sim.step(w)
    Sim.drainEvents(w, function() end)
    if hashes and w.tick % 100 == 0 then hashes[w.tick] = Sim.hash(w) end
  end
end

test("pairs: the seed alone draws the pair, evenly, after the threat's draw, and moves no stream", function()
  local spec = Sim.compile(sets.PR_FIX)
  eq(spec.pairN, 3, "three pairs")
  eq(spec.threatN, 4, "four threats")
  local first = {}
  for i = 1, 12 do first[i] = World.pairOf(spec, seedOf(i)) end
  eq(table.concat(first, " "), "2 2 1 3 1 1 1 2 1 3 1 2", "seeds 1 to 12")
  -- The second draw of a copy of SPAWN substream 0, the threat's the first.
  for i = 1, 40 do
    local words = Rng.streamWords(seedOf(i), Rng.SPAWN, 0)
    local z1 = Rng.nextZ(words, 0)
    local z2 = Rng.nextZ(words, 0)
    eq(World.threatOf(spec, seedOf(i)), Int.floorDiv((z1 - 1) * 4, Rng.M1) + 1, "threat, seed " .. i)
    eq(World.pairOf(spec, seedOf(i)), Int.floorDiv((z2 - 1) * 3, Rng.M1) + 1, "pair, seed " .. i)
  end
  -- The spread over 6000 seeds, and jointly with the threat: one copy of
  -- the substream a seed, its two draws scaled as above.
  local n, joint = { 0, 0, 0 }, {}
  for t = 1, 4 do joint[t] = { 0, 0, 0 } end
  for i = 1, 6000 do
    local words = Rng.streamWords(seedOf(i), Rng.SPAWN, 0)
    local t = Int.floorDiv((Rng.nextZ(words, 0) - 1) * 4, Rng.M1) + 1
    local p = Int.floorDiv((Rng.nextZ(words, 0) - 1) * 3, Rng.M1) + 1
    n[p] = n[p] + 1
    joint[t][p] = joint[t][p] + 1
  end
  eq(table.concat(n, " / "), "1976 / 2032 / 1992", "over 6000 seeds")
  for t = 1, 4 do
    for p = 1, 3 do
      local c = joint[t][p]
      check(c >= 430 and c <= 570, ("threat %d, pair %d: %d of 6000"):format(t, p, c))
    end
  end
  -- The pair moves no threat, and the threats no pair.
  local plain, bare = Sim.compile(sets.PR_PLAIN), Sim.compile(sets.PR_BARE)
  eq(plain.pairN, 0, "no pairs")
  local noThreat = Sim.compile(base(nil, 3, waves(true)))
  for i = 1, 200 do
    eq(World.threatOf(plain, seedOf(i)), World.threatOf(spec, seedOf(i)), "threat with and without pairs, seed " .. i)
    eq(World.pairOf(noThreat, seedOf(i)), World.pairOf(spec, seedOf(i)), "pair with and without threats, seed " .. i)
    eq(World.pairOf(plain, seedOf(i)), 0, "content without pairs draws none")
    eq(World.pairOf(bare, seedOf(i)), 0, "content without pairs or threats draws none")
  end
  for i = 1, 8 do
    local seed = seedOf(i)
    local w, p = run("PR_FIX", seed), run("PR_PLAIN", seed)
    eq(w.pair, first[i], "the run's pair, seed " .. i)
    eq(p.pair, 0, "no pair without pairs, seed " .. i)
    eq(w.threat, p.threat, "the same threat, seed " .. i)
    eq(Rng.find(w, Rng.SPAWN, 0), 0, "no substream 0 of SPAWN")
    eq(w.rng.n, p.rng.n, "as many streams")
    for h = 1, w.rng.n do
      eq(w.rng.purpose[h] .. ":" .. w.rng.index[h], p.rng.purpose[h] .. ":" .. p.rng.index[h], "stream " .. h)
    end
    for k = 1, #p.rng.s do eq(w.rng.s[k], p.rng.s[k], "stream word " .. k) end
  end
end, nil, 7)

test("pairs: one pair draws nothing and picks as content without pairs", function()
  local one = Sim.compile(sets.PR_ONE)
  eq(one.pairN, 1, "one pair")
  eq(one.anyPairAlts, 1, "waves 2 and 4 list it")
  for i = 1, 40 do
    local seed = seedOf(i)
    eq(World.pairOf(one, seed), 1, "pair 1, seed " .. i)
    local w, p = run("PR_ONE", seed), run("PR_BARE", seed)
    eq(w.pair, 1, "the run's pair")
    playTo(w, 1000)
    playTo(p, 1000)
    for k = 1, 4 do eq(w.sched.pick[k], p.sched.pick[k], ("seed %d, wave %d"):format(i, k)) end
  end
end)

test("pairs: a wave whose alternatives list pairs picks among the run's pair's, by its one draw", function()
  local spec = Sim.compile(sets.PR_FIX)
  eq(spec.anyPairAlts, 1, "pairs listed")
  eq(spec.wavePairAlts[1], nil, "wave 1 has no alternatives")
  eq(spec.wavePairAlts[3], nil, "wave 3's alternatives list no pair")
  for p = 1, 3 do
    eq(table.concat(spec.wavePairAlts[2][p], " "), table.concat(LIST[p][1], " "), "wave 2, pair " .. p)
    eq(table.concat(spec.wavePairAlts[4][p], " "), table.concat(LIST[p][2], " "), "wave 4, pair " .. p)
  end
  eq(table.concat(spec.waveAltPair[2], " "), "1 2 3 0", "wave 2's pairs")
  eq(table.concat(spec.waveAltPair[4], " "), "1 3 2 3", "wave 4's pairs")
  local seen = { {}, {}, {} }
  for i = 1, 120 do
    local seed = seedOf(i)
    local w = run("PR_FIX", seed)
    local p = w.pair
    playTo(w, 1000)
    eq(w.wave, 4, "every wave started")
    for k = 2, 4, 2 do
      local list = LIST[p][k / 2]
      local want = list[Int.floorDiv((firstZ(seed, k) - 1) * #list, Rng.M1) + 1]
      eq(w.sched.pick[k], want, ("seed %d, pair %d, wave %d"):format(i, p, k))
      seen[p][k .. ":" .. want] = true
    end
    -- A wave whose alternatives list no pair picks as before.
    eq(w.sched.pick[3], plainPick(seed, 3, 3), "wave 3, seed " .. i)
    -- Content without pairs picks as before on every wave.
    local b = run("PR_BARE", seed)
    playTo(b, 1000)
    for k = 2, 4 do eq(b.sched.pick[k], plainPick(seed, k, #BODIES[k]), ("no pairs, seed %d, wave %d"):format(i, k)) end
  end
  -- Every alternative of its pair comes up, and only those.
  for p = 1, 3 do
    local got = {}
    for key in pairs(seen[p]) do got[#got + 1] = key end
    table.sort(got)
    local want = {}
    for idx, k in ipairs({ 2, 4 }) do
      for _, a in ipairs(LIST[p][idx]) do want[#want + 1] = k .. ":" .. a end
    end
    table.sort(want)
    eq(table.concat(got, " "), table.concat(want, " "), "pair " .. p .. "'s picks")
  end
end, nil, 4)

test("pairs: each pair's run spawns its picks' bodies, and its last pick holds one boss", function()
  local spec = Sim.compile(sets.PR_FIX)
  for p = 1, 3 do
    for n = 1, 2 do
      local seed = seedFor(spec, p, n == 1 and 1 or 200)
      local w = run("PR_FIX", seed)
      eq(w.pair, p, "the pair drawn")
      playTo(w, 1200)
      eq(w.status, "running", ("pair %d: the tower stands and no boss dies"):format(p))
      eq(w.sched.remaining, 0, ("pair %d: every spawn made"):format(p))
      local sum = 2
      for k = 2, 4 do sum = sum + BODIES[k][w.sched.pick[k]] end
      eq(w.enemyCount, sum, ("pair %d: the bodies spawned"):format(p))
      eq(spec.altBossN[w.sched.pick[4]], 1, "the picked set's boss")
    end
  end
  -- The bosses whose death wins a run, read from the raw content.
  local ends = Balance.endBosses(Sim, sets.PR_FIX)
  local kinds = {}
  for i, b in ipairs(ends) do kinds[i] = b.kind end
  eq(table.concat(kinds, " "), K_BOSS_A .. " " .. K_BOSS_B, "both end bosses")
end)

test("pairs: a run whose last wave lists pairs is won when its pair's pick is cleared", function()
  local spec = Sim.compile(sets.PR_WIN)
  eq(spec.lastAltWave, 2, "the last wave has alternatives")
  local BOSS = { K_BOSS_A, K_BOSS_B, K_BRUTE }
  local seen = {}
  for i = 1, 30 do
    local w = run("PR_WIN", seedOf(i))
    local spawned = {}
    local function note(kind, _, b)
      if kind == "spawn" then spawned[b] = true end
    end
    while w.status == "running" and w.tick < 5000 do
      Sim.step(w)
      Sim.drainEvents(w, note)
    end
    local p = w.pair
    seen[p] = (seen[p] or 0) + 1
    eq(w.sched.pick[2], p, ("seed %d: the pair's alternative"):format(i))
    eq(w.status, "won", ("seed %d, pair %d, threat %d"):format(i, p, w.threat))
    for k, b in ipairs(BOSS) do
      eq(spawned[b] == true, k == p, ("seed %d, pair %d: boss %d spawned"):format(i, p, b))
    end
  end
  for p = 1, 3 do check((seen[p] or 0) > 0, "pair " .. p .. " drawn") end
end, nil, 2)

test("pairs: compile checks a pair's range, pairs without rules and a wave without a pair's alternative", function()
  local function with(pairN, mod)
    local c = base(nil, pairN, waves(true))
    mod(c.waves)
    return c
  end
  local RANGE = "content field pair out of range"
  eq(compileError(with(3, function(w) w[2].alts[1].pair = 0 end)), RANGE, "pair 0")
  eq(compileError(with(3, function(w) w[2].alts[1].pair = 4 end)), RANGE, "past the pairs")
  local frac = compileError(with(3, function(w) w[2].alts[1].pair = 1.5 end))
  check(frac and frac:find("non%-integer"), "not whole: " .. tostring(frac))
  eq(compileError(with(3, function(w) w[2].alts[1].pair = "1" end)), "content values must be integers", "not a number")
  local NONE = "an alternative names a pair in content without pairs"
  eq(compileError(with(nil, function() end)), NONE, "pairs listed, none declared")
  eq(compileError(with(0, function() end)), NONE, "pairs 0")
  eq(compileError(base(nil, nil, (function()
    local w = waves(false)
    w[3].alts[2].pair = 1
    return w
  end)())), NONE, "one pair listed, none declared")
  local HOLE = "a wave holds no alternative for some pair"
  eq(compileError(with(3, function(w) w[2].alts[4] = nil end)), nil, "wave 2 without its shared alternative")
  eq(compileError(with(3, function(w)
    w[2].alts[4] = nil
    w[2].alts[3].pair = 2
  end)), HOLE, "wave 2 without pair 3")
  eq(compileError(with(4, function() end)), HOLE, "a fourth pair that no wave lists")
  eq(compileError(with(3, function(w) w[4].alts[3].pair = 1 end)), HOLE, "wave 4 without pair 2")
  eq(compileError(base(nil, World.PAIR_MAX + 1, waves(false))), "content field pairs out of range", "too many pairs")
  local most = Sim.compile(base(nil, World.PAIR_MAX, waves(false)))
  eq(most.pairN, World.PAIR_MAX, "the most pairs")
  eq(most.anyPairAlts, 0, "no alternative lists one")
  -- A pair's alternative with no group is still refused as such.
  eq(compileError(with(3, function(w) w[2].alts[1].groups = {} end)), "an alternative holds no group", "empty")
  -- Pairs declared, none listed: every wave picks as before.
  local spec = Sim.compile(base(4, 3, waves(false)))
  eq(spec.anyPairAlts, 0, "none listed")
  for k = 1, 4 do eq(spec.wavePairAlts[k], nil, "wave " .. k) end
end)

test("pairs: a run restored or replayed at any point plays as the plain run, under every pair", function()
  local spec = Sim.compile(sets.PR_FIX)
  for p = 1, 3 do
    local seed = seedFor(spec, p)
    local w = run("PR_FIX", seed)
    local hashes = {}
    playTo(w, 1200, hashes)
    local want = Sim.hash(w) .. " " .. w.status .. " " .. w.wave .. " " .. w.tick
    local again = run("PR_FIX", seed)
    playTo(again, 1200)
    eq(Sim.hash(again) .. " " .. again.status .. " " .. again.wave .. " " .. again.tick, want,
      ("pair %d: replayed"):format(p))
    for _, at in ipairs({ 0, 15, 305, 350, 610, 905, 950 }) do
      local r = run("PR_FIX", seed)
      playTo(r, at)
      local snap = Sim.snapshot(r)
      local back = assert(Sim.restore(snap))
      eq(back.pair, p, ("pair %d, tick %d: the pair restored"):format(p, at))
      eq(back.threat, r.threat, ("pair %d, tick %d: the threat restored"):format(p, at))
      eq(Sim.snapshot(back), snap, ("pair %d, tick %d: re-snapshot"):format(p, at))
      while back.status == "running" and back.tick < 1200 do
        Sim.step(back)
        Sim.drainEvents(back, function() end)
        if hashes[back.tick] then
          eq(Sim.hash(back), hashes[back.tick], ("pair %d, from %d: tick %d"):format(p, at, back.tick))
        end
      end
      eq(Sim.hash(back) .. " " .. back.status .. " " .. back.wave .. " " .. back.tick, want,
        ("pair %d, restored at tick %d"):format(p, at))
    end
  end
end, nil, 2)

test("pairs: restore refuses a wave's pick outside the run's pair", function()
  local spec = Sim.compile(sets.PR_FIX)
  local seed = seedFor(spec, 1)
  -- A pair-1 run in wave 2, its pick moved to alternative b with b's
  -- spawns all left: the reason restore gives, or nil.
  local function reason(b)
    local w = run("PR_FIX", seed)
    playTo(w, 310)
    eq(w.wave, 2, "wave 2 started")
    if b then
      local sum = 0
      for gi = 1, spec.groupN do
        local ga = spec.groupAlt[gi]
        if spec.groupWave[gi] == 2 then
          w.sched.left[gi] = ga == b and spec.groupCount[gi] or 0
        end
        if ga == 0 or (spec.groupWave[gi] == 2 and ga == b) then sum = sum + w.sched.left[gi] end
      end
      w.sched.pick[2], w.sched.remaining = b, sum
    end
    local _, err = Sim.restore(Sim.snapshot(w))
    return err
  end
  eq(reason(nil), nil, "a good snapshot")
  -- Pair 1 picks wave 2's alternative 1 or 4 (shared); 2 and 3 are the
  -- other pairs'.
  eq(reason(1), nil, "pair 1's alternative")
  eq(reason(4), nil, "the shared alternative")
  eq(reason(2), "snapshot wave alternative out of range", "pair 2's alternative")
  eq(reason(3), "snapshot wave alternative out of range", "pair 3's alternative")
end)

---------------------------------------------------------------------------
-- A group's enemy under each pair (enemies)

local K_BOSS_C = 7

-- base() with a third boss kind.
local function fillBase(threats, pairN, waves)
  local c = base(threats, pairN, waves)
  c.enemies[#c.enemies + 1] = { kind = K_BOSS_C, hp = 1000, armor = 0, radius = 4, speed = 100, damage = 0,
    cooldown = 20, range = 0, flags = D.FLAG_BOSS }
  return c
end

-- The waves of the fill sets, each group's kind given by kinds(list): a
-- group naming one kind a pair ({ enemies = list }) or a single kind. A
-- plain first wave, a second of three alternatives (one a threat lists
-- counts in), a last of two that each hold a boss group. With packs, the
-- groups spawn in packs and the second wave turns.
local function fillWaves(kinds, packs)
  local function grp(list, count, every, delay, extra)
    local out = kinds(list)
    out.count, out.every, out.delay = count, every, delay
    for k, v in pairs(extra or {}) do out[k] = v end
    if packs and not out.pack then out.pack = 1 end
    return out
  end
  return {
    { at = 0, groups = {
      grp({ K_WALKER, K_BRUTE, K_ARCHER }, 4, 10, 0, packs and { pack = 2, arc = 4 } or nil),
      grp({ K_ARCHER }, 1, 10, 5),
    } },
    { at = 300, alts = {
      { groups = { grp({ K_ARCHER, K_WALKER, K_BRUTE }, 1, 10, 0, { counts = { 1, 3 } }),
        grp({ K_BRUTE }, 2, 10, 0, packs and { turn = 128 } or nil) } },
      { groups = { grp({ K_BRUTE, K_BRUTE, K_WALKER }, 2, 20, 0) } },
      { groups = { grp({ K_WALKER, K_ARCHER, K_ARCHER }, 3, 10, 0) } },
    } },
    { at = 600, alts = {
      { groups = { grp({ K_BOSS_A, K_BOSS_B, K_BOSS_C }, 1, 1, 0), grp({ K_WALKER, K_BRUTE, K_ARCHER }, 2, 5, 0) } },
      { groups = { grp({ K_BOSS_C, K_BOSS_A, K_BOSS_B }, 1, 1, 0) } },
    } },
  }
end

-- A group of fill waves: every pair's kind, or only pair p's (a list of
-- one kind is that kind under every pair).
local function filled(list)
  if #list == 1 then return { enemy = list[1] } end
  return { enemies = list }
end
local function onlyPair(p)
  return function(list) return { enemy = list[#list == 1 and 1 or p] } end
end

sets.PR_FILL = fillBase(2, 3, fillWaves(filled))
sets.PR_FILLPACK = fillBase(2, 3, fillWaves(filled, true))
for p = 1, 3 do
  sets["PR_FILL_P" .. p] = fillBase(2, nil, fillWaves(onlyPair(p)))
  sets["PR_FILLPACK_P" .. p] = fillBase(2, nil, fillWaves(onlyPair(p), true))
end

-- Run seed's spawns to tick limit: one line a spawn event (tick, kind,
-- position), and the run.
local function spawnLines(class, seed, limit)
  local w = run(class, seed)
  local out = {}
  local function note(kind, id, b, x, y)
    if kind == "spawn" then out[#out + 1] = ("%d %d %d %d %d"):format(w.tick, id, b, x, y) end
  end
  while w.status == "running" and w.tick < limit do
    Sim.step(w)
    Sim.drainEvents(w, note)
  end
  return out, w
end

test("pairs: a group naming one kind a pair spawns its run's pair's kind, where one naming it alone would", function()
  local spec = Sim.compile(sets.PR_FILL)
  eq(spec.anyPairEnemy, 1, "fills compiled")
  eq(spec.groupEnemy[1] .. " " .. table.concat(spec.groupPairEnemy[1], " "), "0 1 2 3", "group 1: one index a pair")
  eq(spec.groupPairEnemy[2], nil, "group 2 names one enemy")
  eq(Sim.compile(sets.PR_FILL_P1).anyPairEnemy, 0, "no fills")
  local seen = {}
  for _, set in ipairs({ "PR_FILL", "PR_FILLPACK" }) do
    for i = 1, 60 do
      local seed = seedOf(i)
      local lines, w = spawnLines(set, seed, 1000)
      local p = w.pair
      seen[set .. p] = true
      local want, alone = spawnLines(set:gsub("^(PR_FILL%a*)$", "%1_P" .. p), seed, 1000)
      eq(#lines, #want, ("%s, seed %d, pair %d: the spawns"):format(set, i, p))
      eq(table.concat(lines, "\n"), table.concat(want, "\n"), ("%s, seed %d, pair %d: each spawn"):format(set, i, p))
      eq(w.threat, alone.threat, "the same threat")
      for k = 2, 3 do eq(w.sched.pick[k], alone.sched.pick[k], "the same pick") end
      -- Wave 1's bodies: group 1's four of the pair's kind, and no other
      -- pair's, beside group 2's archer.
      local kinds = {}
      for _, line in ipairs(lines) do
        local tick, kind = line:match("^(%d+) %d+ (%d+)")
        if tonumber(tick) < 300 and tonumber(kind) ~= 1 then kinds[#kinds + 1] = tonumber(kind) end
      end
      table.sort(kinds)
      local own = ({ K_WALKER, K_BRUTE, K_ARCHER })[p]
      local wave1 = { own, own, own, own, K_ARCHER }
      table.sort(wave1)
      eq(table.concat(kinds, " "), table.concat(wave1, " "), ("%s, seed %d: wave 1's bodies"):format(set, i))
    end
  end
  for p = 1, 3 do check(seen["PR_FILL" .. p] and seen["PR_FILLPACK" .. p], "pair " .. p .. " drawn on both sets") end
end, nil, 5)

test("pairs: a run whose last wave's boss groups name one boss a pair is won once its pair's bosses die", function()
  local function winningFill()
    local c = fillBase(2, 3, {
      { at = 0, groups = { { enemies = { K_WALKER, K_BRUTE, K_ARCHER }, count = 1, counts = { 1, 2 }, every = 10,
        delay = 0 } } },
      { at = 300, alts = {
        { groups = { { enemies = { K_BOSS_A, K_BOSS_B, K_BOSS_C }, count = 1, every = 1, delay = 0 },
          { enemies = { K_WALKER, K_BRUTE, K_ARCHER }, count = 0, counts = { 0, 3 }, every = 5, delay = 0 } } },
        { groups = { { enemies = { K_BOSS_C, K_BOSS_A, K_BOSS_B }, count = 1, every = 1, delay = 0 },
          { enemies = { K_BOSS_B, K_BOSS_C, K_BOSS_A }, count = 1, every = 1, delay = 30 } } },
      } },
    })
    c.tower.mods = nil
    c.abilities[1].cd, c.abilities[1].delay, c.abilities[1].power = 3, nil, 30000
    for _, e in ipairs(c.enemies) do e.hp = e.flags and 300 or 100 end
    return c
  end
  sets.PR_FILLWIN = winningFill()
  local spec = Sim.compile(sets.PR_FILLWIN)
  eq(spec.bossGroupN .. " " .. spec.altBossN[1] .. " " .. spec.altBossN[2], "3 1 2", "the last wave's boss groups")
  -- Per pair, the bosses of each alternative.
  local BOSSES = {
    { { K_BOSS_A }, { K_BOSS_C, K_BOSS_B } },
    { { K_BOSS_B }, { K_BOSS_A, K_BOSS_C } },
    { { K_BOSS_C }, { K_BOSS_B, K_BOSS_A } },
  }
  local seen = {}
  for i = 1, 30 do
    local w = run("PR_FILLWIN", seedOf(i))
    local spawned = {}
    local function note(kind, _, b)
      if kind == "spawn" and b >= K_BOSS_A then spawned[#spawned + 1] = b end
    end
    while w.status == "running" and w.tick < 5000 do
      Sim.step(w)
      Sim.drainEvents(w, note)
    end
    local p, a = w.pair, w.sched.pick[2]
    seen[p .. ":" .. a] = true
    eq(w.status, "won", ("seed %d, pair %d, alternative %d"):format(i, p, a))
    eq(table.concat(spawned, " "), table.concat(BOSSES[p][a], " "), ("seed %d, pair %d: the bosses spawned"):format(i, p))
    eq(w.cache.bossN, 0, "no boss stands")
  end
  for p = 1, 3 do check(seen[p .. ":1"] or seen[p .. ":2"], "pair " .. p .. " drawn") end
  sets.PR_FILLWIN = nil
end, nil, 2)

test("pairs: fills leave the threat and each group's count under it as they are", function()
  local spec, alone = Sim.compile(sets.PR_FILL), Sim.compile(sets.PR_FILL_P2)
  eq(spec.groupN, alone.groupN, "the same groups")
  for i = 1, 200 do
    local seed = seedOf(i)
    eq(World.threatOf(spec, seed), World.threatOf(alone, seed), "threat, seed " .. i)
  end
  for i = 1, 24 do
    local w, a = run("PR_FILL", seedOf(i)), run("PR_FILL_P2", seedOf(i))
    eq(w.threat, a.threat, "the run's threat, seed " .. i)
    for gi = 1, spec.groupN do
      eq(World.groupFull(w, gi), World.groupFull(a, gi), ("seed %d, group %d's count"):format(i, gi))
      eq(w.sched.left[gi], a.sched.left[gi], ("seed %d, group %d's spawns"):format(i, gi))
    end
    -- The group that lists counts spawns its threat's.
    eq(World.groupFull(w, 3), ({ 1, 3 })[w.threat], "seed " .. i .. ": counts[threat]")
  end
end)

test("pairs: a run with fills restored or replayed at any point plays as the plain run, under every pair", function()
  for _, set in ipairs({ "PR_FILL", "PR_FILLPACK" }) do
    local spec = Sim.compile(sets[set])
    for p = 1, 3 do
      local seed = seedFor(spec, p)
      local w = run(set, seed)
      local hashes = {}
      playTo(w, 900, hashes)
      local want = Sim.hash(w) .. " " .. w.status .. " " .. w.wave .. " " .. w.tick
      local again = run(set, seed)
      playTo(again, 900)
      eq(Sim.hash(again) .. " " .. again.status .. " " .. again.wave .. " " .. again.tick, want,
        ("%s, pair %d: replayed"):format(set, p))
      for _, at in ipairs({ 0, 3, 25, 305, 340, 605, 640 }) do
        local r = run(set, seed)
        playTo(r, at)
        local snap = Sim.snapshot(r)
        local back = assert(Sim.restore(snap))
        eq(back.pair, p, ("%s, pair %d, tick %d: the pair restored"):format(set, p, at))
        eq(Sim.snapshot(back), snap, ("%s, pair %d, tick %d: re-snapshot"):format(set, p, at))
        while back.status == "running" and back.tick < 900 do
          Sim.step(back)
          Sim.drainEvents(back, function() end)
          if hashes[back.tick] then
            eq(Sim.hash(back), hashes[back.tick], ("%s, pair %d, from %d: tick %d"):format(set, p, at, back.tick))
          end
        end
        eq(Sim.hash(back) .. " " .. back.status .. " " .. back.wave .. " " .. back.tick, want,
          ("%s, pair %d, restored at tick %d"):format(set, p, at))
      end
    end
  end
end, nil, 3)

test("pairs: step() allocates nothing while groups naming one kind a pair spawn", function()
  local noop = function() end
  for _, set in ipairs({ "PR_FILL", "PR_FILLPACK" }) do
    for i = 1, 3 do
      local w = run(set, seedOf(i))
      local kb = T.allocatedKB(function()
        for _ = 1, 700 do
          Sim.step(w)
          Sim.drainEvents(w, noop)
        end
      end)
      eq(w.wave, 3, set .. ": every wave started")
      check(w.enemyCount > 0, set .. ": spawns made")
      check(kb == 0, ("%s, seed %d: step allocated %.3f KB"):format(set, i, kb))
    end
  end
end)

test("pairs: compile checks a group's enemies and refuses a pair on a wave or a group", function()
  local function with(pairN, mod, threats)
    local c = fillBase(threats or 2, pairN, fillWaves(filled))
    mod(c.waves)
    return c
  end
  eq(compileError(with(3, function() end)), nil, "the fill set")
  local LENGTH = "a group's enemies are not one a pair"
  eq(compileError(with(3, function(w) w[1].groups[1].enemies = { K_WALKER, K_BRUTE } end)), LENGTH, "one short")
  eq(compileError(with(3, function(w) w[1].groups[1].enemies[4] = K_WALKER end)), LENGTH, "one over")
  eq(compileError(with(3, function(w) w[1].groups[1].enemies[2] = nil end)), LENGTH, "a gap")
  eq(compileError(with(3, function(w) w[1].groups[1].enemies = {} end)), LENGTH, "empty")
  eq(compileError(with(3, function(w) w[1].groups[1].enemies = K_WALKER end)), LENGTH, "not a list")
  eq(compileError(with(2, function() end)), LENGTH, "three kinds, two pairs")
  eq(compileError(with(3, function(w) w[2].alts[2].groups[1].enemies = { K_BRUTE } end)), LENGTH,
    "an alternative's group")
  local NONE = "a group names enemies in content without pairs"
  eq(compileError(with(nil, function() end)), NONE, "no pairs")
  eq(compileError(with(0, function() end)), NONE, "pairs 0")
  eq(compileError(with(nil, function() end, 0)), NONE, "no pairs, no threats")
  eq(compileError(with(3, function(w) w[1].groups[1].enemy = K_WALKER end)), "a group names both enemy and enemies",
    "both forms")
  local UNKNOWN = "wave group names an unknown enemy"
  eq(compileError(with(3, function(w) w[1].groups[1].enemies[2] = 99 end)), UNKNOWN, "an unknown kind")
  eq(compileError(with(3, function(w) w[3].alts[1].groups[1].enemies[3] = 98 end)), UNKNOWN, "an unknown boss kind")
  eq(compileError(with(3, function(w) w[1].groups[1].enemies[3] = 0 end)), "content field 3 out of range", "kind 0")
  eq(compileError(with(3, function(w) w[1].groups[1].enemies[3] = "4" end)), "content values must be integers",
    "not a number")
  local MIX = "a group's enemies mix bosses and other enemies"
  eq(compileError(with(3, function(w) w[1].groups[1].enemies[2] = K_BOSS_A end)), MIX, "a boss among others")
  eq(compileError(with(3, function(w) w[3].alts[2].groups[1].enemies[1] = K_WALKER end)), MIX, "another among bosses")
  -- Elites may mix: group 1 names an elite under pair 3 alone.
  local elite = with(3, function() end)
  elite.enemies[3].flags = D.FLAG_ELITE
  eq(compileError(elite), nil, "an elite among others")
  -- One pair: a list of one kind.
  local one = Sim.compile(fillBase(nil, 1, { { at = 0, groups = { { enemies = { K_BRUTE }, count = 1, every = 1,
    delay = 0 } } } }))
  eq(one.groupPairEnemy[1][1], 2, "one pair, one kind")
  -- The most pairs, with a group naming one kind each.
  local most = {}
  for p = 1, World.PAIR_MAX do most[p] = p % 2 == 0 and K_BRUTE or K_WALKER end
  local big = Sim.compile(fillBase(nil, World.PAIR_MAX, { { at = 0, groups = { { enemies = most, count = 1,
    every = 1, delay = 0 } } } }))
  eq(big.pairN .. " " .. big.groupPairEnemy[1][World.PAIR_MAX], World.PAIR_MAX .. " 2", "32 pairs")
  eq(World.PAIR_MAX, 32, "the most pairs")
  check(World.PAIR_MAX > World.ALT_MAX, "more pairs than a wave's alternatives")
  -- A pair belongs to an alternative alone.
  eq(compileError(with(3, function(w) w[1].groups[2].pair = 1 end)), "a group names a pair", "a plain wave's group")
  eq(compileError(with(3, function(w) w[2].alts[2].groups[1].pair = 2 end)), "a group names a pair",
    "an alternative's group")
  eq(compileError(with(3, function(w) w[1].pair = 1 end)), "a wave names a pair", "a plain wave")
  eq(compileError(with(3, function(w) w[2].pair = 1 end)), "a wave names a pair", "a wave of alternatives")
  eq(compileError(with(nil, function(w)
    w[1].groups[1] = { enemy = K_WALKER, count = 1, every = 1, delay = 0, pair = 1 }
  end)), "a group names a pair", "a group, in content without pairs")
  eq(compileError(with(3, function(w) w[2].alts[2].pair = 2 end)), nil, "an alternative's pair")
end)

---------------------------------------------------------------------------
-- The tools: cells by pair, the boss lists, the feel gates' seeds, a pair
-- played alone

test("pairs: G9 reads the report's cells by pair and prints them as G8 does by threat", function()
  -- Run i's pair is (i - 1) % 2 + 1.
  local function pairOfHand(i) return (i - 1) % 2 + 1 end
  local function cell(won)
    local out = {}
    for i = 1, 6 do out[i] = { i = i, status = won[i] and "won" or "lost", wave = won[i] and 20 or 11 } end
    return out
  end
  local cells = { random = cell({ [1] = true }), skip = cell({}), values = { cell({ [2] = true }), cell({}) },
    forced = { cell({ [1] = true }), cell({ [4] = true }), cell({}) } }
  local rows, read = Balance.pairCells(cells, 2, pairOfHand)
  check(not read, "3 runs a pair: not read")
  eq(rows[1].n .. " " .. rows[1].random .. " " .. rows[2].value .. "/" .. rows[2].valueN, "3 1 1/6", "the rows")
  eq(Balance.pairLines(rows, read),
    "G9 pairs (reported, not gated): pair 1 n 3: random 1/3 33.3%, value 0/6 0.0%, skip median end wave 11.0; "
    .. "pair 2 n 3: random 0/3 0.0%, value 1/6 16.7%, skip median end wave 11.0; value spread 16.7 points; value "
    .. "25-60%, random at most 10%, skip median end wave 8-14 on every pair: not read: under 200 runs a pair\n"
    .. "G9 starters by pair (information): pair 1: valueS1 1/3 33.3%, valueS2 0/3 0.0%, valueS3 0/3 0.0%, best "
    .. "valueS1; pair 2: valueS1 0/3 0.0%, valueS2 1/3 33.3%, valueS3 0/3 0.0%, best valueS2; each starter the best "
    .. "or within 5 points of it on a pair, none the best on every pair: no\n", "the lines")
  -- Read at 200 runs a pair, by G8's limits.
  local function many(n, wins)
    local out = {}
    for i = 1, n do
      local w = wins(pairOfHand(i), math.floor((i - 1) / 2) + 1)
      out[i] = { i = i, status = w and "won" or "lost", wave = w and 20 or 11 }
    end
    return out
  end
  local none = function() return false end
  local function hand(n, valueWins)
    return Balance.pairCells({ random = many(n, none), skip = many(n, none),
      values = { many(n, valueWins) }, forced = { many(n, none), many(n, none), many(n, none) } }, 2, pairOfHand)
  end
  local okRows, okRead = hand(400, function(_, k) return k <= 50 end)
  check(okRead, "200 runs a pair: read")
  check(Balance.pairLines(okRows, okRead):find("on every pair: pass\n", 1, true), "value 25% on each pair holds")
  local lowRows, lowRead = hand(400, function(p, k) return k <= (p == 1 and 49 or 50) end)
  check(Balance.pairLines(lowRows, lowRead):find("on every pair: FAIL\n", 1, true), "value 24.5% on pair 1 fails")
  local _, short = hand(398, function() return true end)
  check(not short, "199 runs a pair: not read")
  eq(Balance.G9_RUNS, 200, "the runs a pair G9 needs")
  local ok, err = pcall(Balance.pairCells, cells, 1, pairOfHand)
  check(not ok and err == "run 2: pair 2 out of 1-1", "a pair outside the set's: " .. tostring(err))
  -- The draw G9 reads is the simulation's own.
  local spec = Sim.compile(sets.PR_FILL)
  local byPair = Balance.pairCells({ random = many(30, none), skip = {}, values = {}, forced = {} }, 3,
    function(i) return World.pairOf(spec, seedOf(i)) end)
  local n = { 0, 0, 0 }
  for i = 1, 30 do
    local p = World.pairOf(spec, seedOf(i))
    n[p] = n[p] + 1
  end
  eq(byPair[1].n .. " " .. byPair[2].n .. " " .. byPair[3].n, table.concat(n, " "), "runs a pair")
end)

test("pairs: Balance.bosses and endBosses read every pair's bosses, and the end bosses name their pairs", function()
  local function kinds(list)
    local out = {}
    for i, b in ipairs(list) do
      out[i] = b.kind .. (b.pairs and (":" .. table.concat(b.pairs, ",")) or "") .. " " .. b.scale
    end
    return table.concat(out, ", ")
  end
  local s = 10000
  eq(kinds(Balance.bosses(Sim, sets.PR_FILL)), ("5 %d, 6 %d, 7 %d"):format(s, s, s), "the fill set's bosses")
  eq(kinds(Balance.endBosses(Sim, sets.PR_FILL)), ("5:1,2 %d, 6:2,3 %d, 7:1,3 %d"):format(s, s, s),
    "each alternative's boss under each pair")
  -- Alternatives that list pairs: each under its own pair only.
  eq(kinds(Balance.endBosses(Sim, sets.PR_FIX)), ("5:1,2,3 %d, 6:3 %d"):format(s, s), "the paired alternatives' bosses")
  -- Content without pairs: no pair lists.
  eq(kinds(Balance.endBosses(Sim, sets.PR_PLAIN)), ("5 %d, 6 %d"):format(s, s), "no pairs")
  eq(kinds(Balance.endBosses(Sim, sets.PR_FILL_P2)), ("6 %d, 5 %d"):format(s, s), "pair 2's waves alone")
  -- A boss only a fill brings is still found, at its first wave's scale.
  local c = fillBase(nil, 2, {
    { at = 0, scale = 20000, groups = { { enemies = { K_BOSS_A, K_BOSS_C }, count = 1, every = 1, delay = 0 } } },
    { at = 100, groups = { { enemies = { K_BOSS_B, K_BOSS_B }, count = 1, every = 1, delay = 0 } } },
  })
  eq(kinds(Balance.bosses(Sim, c)), ("5 %d, 6 %d, 7 %d"):format(2 * s, s, 2 * s), "a fill's bosses and scales")
  eq(kinds(Balance.endBosses(Sim, c)), ("6:1,2 %d"):format(s), "one end boss for both pairs")
  -- An end boss a wave before brings under another pair stands at the
  -- last wave's scale, where its pairs meet it as the end boss.
  c = fillBase(nil, 2, {
    { at = 0, scale = 20000, groups = { { enemies = { K_BOSS_A, K_BOSS_B }, count = 1, every = 1, delay = 0 } } },
    { at = 100, groups = { { enemies = { K_BOSS_B, K_BOSS_B }, count = 1, every = 1, delay = 0 } } },
  })
  eq(kinds(Balance.bosses(Sim, c)), ("5 %d, 6 %d"):format(2 * s, 2 * s), "the boss list: each at its first wave's scale")
  eq(kinds(Balance.endBosses(Sim, c)), ("6:1,2 %d"):format(s), "the end boss: at the last wave's scale")
end)

-- The Warrior's set under two pairs: pair 1 its waves under the roster's
-- pair 1 (the murlocs and the Scourge), pair 2 with the Forager and the
-- Rat swapped and Aku'mai's place taken by a boss of its own (kind 99,
-- Aku'mai's row with twice the health).
local function warriorPairs()
  local roster, war = ns.Content.roster, ns.Content.sets.WARRIOR
  local k = roster.kinds
  local swap = { [k.FORAGER] = k.RAT, [k.RAT] = k.FORAGER, [k.AKUMAI] = 99 }
  local set = {}
  for key, v in pairs(war) do set[key] = v end
  set.rules = T.deepCopy(war.rules)
  set.rules.pairs = 2
  set.enemies = T.deepCopy(war.enemies)
  for _, e in ipairs(war.enemies) do
    if e.kind == k.AKUMAI then
      local boss = T.deepCopy(e)
      boss.kind, boss.hp = 99, 2 * e.hp
      set.enemies[#set.enemies + 1] = boss
    end
  end
  set.waves = Balance.pairContent(war, 1).waves
  for _, wave in ipairs(set.waves) do
    for _, groups in ipairs(Balance.groupLists(wave)) do
      for _, g in ipairs(groups) do
        g.enemies, g.enemy = { g.enemy, swap[g.enemy] or g.enemy }, nil
      end
    end
  end
  return set
end

test("pairs: tools/bossalone.lua's report measures the end bosses of every pair and names their pairs", function()
  local k = ns.Content.roster.kinds
  sets.FXP_WAR = warriorPairs()
  local ends = Balance.endBosses(Sim, sets.FXP_WAR)
  local got = {}
  for i, b in ipairs(ends) do got[i] = b.kind .. ":" .. table.concat(b.pairs, ",") end
  eq(table.concat(got, " "), k.RAMSTEIN .. ":1,2 " .. k.AKUMAI .. ":1 99:2", "the end bosses and their pairs")
  local options = T.classFile("WARRIOR").options
  local parts = {}
  Balance.bossAloneReport(Sim, ns.Content, { "FXP_WAR" }, function() return options end, 1, false,
    function(text) parts[#parts + 1] = text end)
  local out = table.concat(parts)
  local _, blocks = out:gsub("\n  median of the families: ", "")
  eq(blocks, 3, "one block per end boss")
  for _, b in ipairs(ends) do
    local ref = Balance.BOSS_REFERENCE[b.kind]
    local head = ("  boss kind %d, wave scale %d bp, pairs %s, reference %s\n"):format(b.kind, b.scale,
      table.concat(b.pairs, ", "), ref and ("%d ticks (%.1f s)"):format(ref, ref / 20) or "none")
    check(out:find(head, 1, true), "its block: " .. head)
    eq(sets[("FXP_WAR_BOSS1_%d"):format(b.kind)].waves[1].groups[1].enemy, b.kind, "measured against kind " .. b.kind)
  end
  -- The boss of pair 2 alone, at twice Aku'mai's health, takes longer.
  local t1 = Balance.bossAlone(Sim, ("FXP_WAR_BOSS1_%d"):format(k.AKUMAI), 1, Balance.BOSS_SEEDS[1], options.support)
  local t2 = Balance.bossAlone(Sim, "FXP_WAR_BOSS1_99", 1, Balance.BOSS_SEEDS[1], options.support)
  check(t1 and t2 and t2 > t1, ("pair 2's boss outlives pair 1's: %s, %s"):format(tostring(t1), tostring(t2)))
  for name in pairs(sets) do
    if name:find("^FXP_WAR") then sets[name] = nil end
  end
end, nil, 2)

test("pairs: the feel gates' seeds weigh the pairs as alike as eight seeds allow, beside the threats", function()
  local Feel = T.Feel
  sets.PR_PAIRONLY = base(nil, 3, waves(true))
  -- The rule spelled out: in i order, a seed is taken while its threat
  -- has fewer than want and its pair fewer than share, or share while
  -- fewer than over pairs have gone past it.
  local function expect(set, threatN, want, share, over)
    local spec = Sim.compile(sets[set])
    local out, perT, perP, i = {}, {}, {}, 0
    while #out < want * threatN do
      i = i + 1
      local seed = seedOf(i)
      local t = threatN > 1 and World.threatOf(spec, seed) or 1
      local p = World.pairOf(spec, seed)
      local had = perP[p] or 0
      if (perT[t] or 0) < want and (had < share or had == share and over > 0) then
        if had == share then over = over - 1 end
        perT[t], perP[p] = (perT[t] or 0) + 1, had + 1
        out[#out + 1] = seed
      end
    end
    return out
  end
  -- What the seeds come to: their count by threat and by pair (sorted,
  -- largest first, pairs with none included).
  local function counts(set, seeds)
    local spec = Sim.compile(sets[set])
    local perT, perP = {}, {}
    for t = 1, math.max(spec.threatN, 1) do perT[t] = 0 end
    for p = 1, spec.pairN do perP[p] = 0 end
    for _, seed in ipairs(seeds) do
      local t = spec.threatN > 0 and World.threatOf(spec, seed) or 1
      local p = World.pairOf(spec, seed)
      perT[t], perP[p] = perT[t] + 1, perP[p] + 1
    end
    table.sort(perP, function(a, b) return a > b end)
    return table.concat(perT, " ") .. " | " .. table.concat(perP, " ")
  end
  local cases = {
    { "PR_FILL", 2, 4, 2, 2, "4 4 | 3 3 2" },
    { "PR_FIX", 4, 2, 2, 2, "2 2 2 2 | 3 3 2" },
    { "PR_PAIRONLY", 1, 8, 2, 2, "8 | 3 3 2" },
  }
  for _, case in ipairs(cases) do
    local set = case[1]
    local seeds = Feel.gateSeeds(Sim, set)
    eq(table.concat(seeds, " "), table.concat(expect(set, case[2], case[3], case[4], case[5]), " "), set .. ": the seeds")
    eq(counts(set, seeds), case[6], set .. ": per threat | per pair")
  end
  -- From five pairs on, each pair's count is eight seeds over the pairs
  -- rounded down or up, every threat keeping its own: up to eight pairs
  -- each get one at least, past eight, eight pairs one each.
  local spread = {
    [5] = "2 2 2 1 1", [6] = "2 2 1 1 1 1", [7] = "2 1 1 1 1 1 1", [8] = "1 1 1 1 1 1 1 1",
    [9] = "1 1 1 1 1 1 1 1 0", [15] = "1 1 1 1 1 1 1 1 0 0 0 0 0 0 0",
  }
  for _, pairN in ipairs({ 5, 6, 7, 8, 9, 15 }) do
    for _, threats in ipairs({ 0, 4 }) do
      sets.PR_SPREAD = base(threats > 0 and threats or nil, pairN, waves(false))
      local seeds = Feel.gateSeeds(Sim, "PR_SPREAD")
      local byThreat = threats > 0 and "2 2 2 2" or "8"
      eq(counts("PR_SPREAD", seeds), byThreat .. " | " .. spread[pairN],
        ("%d pairs, %d threats: per threat | per pair"):format(pairN, threats))
    end
  end
  sets.PR_SPREAD = nil
  -- One pair: as content without pairs.
  eq(table.concat(Feel.gateSeeds(Sim, "PR_ONE"), " "), table.concat(Feel.seeds(Feel.GATE_SEEDS), " "), "one pair")
  sets.PR_PAIRONLY = nil
  -- Pairs no seed draws give up, within the bound.
  local draws = 0
  local stub = {
    compile = function() return { threatN = 0, pairN = 2 } end,
    contentFor = function() return {} end,
    World = { pairOf = function()
      draws = draws + 1
      if draws > 2 * Feel.GATE_SCAN then error("unbounded", 0) end
      return 1
    end },
  }
  local ok, err = pcall(Feel.gateSeeds, stub, "ANY")
  check(not ok and err == "too few seeds of some threat and pair in the first 1000", "gives up: " .. tostring(err))
  eq(draws, 1000, "the seeds looked at")
end)

test("pairs: a set's copy under one pair plays as the set's runs that draw it, seed for seed", function()
  -- The fill set's copy is its waves under that pair, as written.
  for p = 1, 3 do
    eq(Sim.contentHash(Balance.pairContent(sets.PR_FILL, p)), Sim.contentHash(sets["PR_FILL_P" .. p]),
      "fill set, pair " .. p)
    eq(Sim.contentHash(Balance.pairContent(sets.PR_FILLPACK, p)), Sim.contentHash(sets["PR_FILLPACK_P" .. p]),
      "fill set with packs, pair " .. p)
  end
  check(sets.PR_FILL.waves[1].groups[1].enemies and sets.PR_FILL.rules.pairs == 3, "the set itself is left as it was")
  -- Alternatives that list pairs: pair 3's, renumbered, play as pair 3's
  -- runs; a pair holding one alternative of a wave is refused.
  sets.PR_FIX_P3 = Balance.pairContent(sets.PR_FIX, 3)
  local alone = sets.PR_FIX_P3
  eq(#alone.waves[2].alts .. " " .. #alone.waves[4].alts .. " " .. tostring(alone.waves[4].alts[1].pair), "2 2 nil",
    "pair 3's alternatives")
  local spec = Sim.compile(sets.PR_FIX)
  local n = 0
  for i = 1, 60 do
    if World.pairOf(spec, seedOf(i)) == 3 then
      n = n + 1
      local lines, w = spawnLines("PR_FIX", seedOf(i), 1200)
      local want, a = spawnLines("PR_FIX_P3", seedOf(i), 1200)
      eq(table.concat(lines, "\n"), table.concat(want, "\n"), "seed " .. i .. ": the spawns")
      eq(w.threat, a.threat, "the threat")
      eq(w.sched.pick[2] .. " " .. w.sched.pick[4], LIST[3][1][a.sched.pick[2]] .. " " .. LIST[3][2][a.sched.pick[4]],
        "seed " .. i .. ": the picks, renumbered")
    end
  end
  check(n >= 10, "pair 3 drawn: " .. n)
  sets.PR_FIX_P3 = nil
  local function refused(c, p)
    local ok, err = pcall(Balance.pairContent, c, p)
    return not ok and err
  end
  eq(refused(sets.PR_FIX, 1), "wave 4 holds one alternative for pair 1", "pair 1")
  eq(refused(sets.PR_FIX, 2), "wave 4 holds one alternative for pair 2", "pair 2")
  eq(refused(sets.PR_PLAIN, 1), "the content declares no family pairs", "no pairs")
  eq(refused(sets.PR_FILL, 0), "pair 0 is not 1 to 3", "pair 0")
  eq(refused(sets.PR_FILL, 4), "pair 4 is not 1 to 3", "pair 4")
  eq(refused(sets.PR_FILL, 1.5), "pair 1.5 is not 1 to 3", "pair 1.5")
end)

test("pairs: a class set's copy under each pair plays its runs seed for seed, pair 1 as the set it was made from", function()
  sets.FXP_WAR = warriorPairs()
  local spec = Sim.compile(sets.FXP_WAR)
  local function line(r) return ("%s %d %d %d %s"):format(r.status, r.wave, r.tick, r.hp, table.concat(r.picks, " ")) end
  local seen = {}
  for p = 1, 2 do
    sets["FXP_WAR_P" .. p] = Balance.pairContent(sets.FXP_WAR, p)
    local n = 0
    for i = 1, 40 do
      local seed = seedOf(i)
      if World.pairOf(spec, seed) == p and n < 3 then
        n = n + 1
        local paired = Balance.play(Sim, "FXP_WAR", "greedy", 1, seed)
        eq(line(Balance.play(Sim, "FXP_WAR_P" .. p, "greedy", 1, seed)), line(paired),
          ("seed %d, pair %d"):format(i, p))
        seen[p] = (seen[p] or 0) + 1
      end
    end
    -- Every seed, whatever pair it draws, plays the copy.
    check(Balance.play(Sim, "FXP_WAR_P" .. p, "greedy", 1, seedOf(41)).status ~= "running", "pair " .. p .. " on seed 41")
  end
  check(seen[1] == 3 and seen[2] == 3, "both pairs read")
  -- Pair 1 holds the Warrior's waves under the roster's pair 1: its copy
  -- plays as the Warrior's runs that draw the roster's pair 1.
  local war = Sim.compile(Sim.contentFor("WARRIOR"))
  local n = 0
  for i = 1, 40 do
    if n < 3 and World.pairOf(war, seedOf(i)) == 1 then
      n = n + 1
      eq(line(Balance.play(Sim, "FXP_WAR_P1", "greedy", 1, seedOf(i))), line(Balance.play(Sim, "WARRIOR", "greedy", 1,
        seedOf(i))), "seed " .. i .. ": the Warrior's run")
    end
  end
  eq(n, 3, "three Warrior runs on the roster's pair 1")
  for name in pairs(sets) do
    if name:find("^FXP_WAR") then sets[name] = nil end
  end
end, nil, 9)

test("pairs: tools/gate.lua takes pair= and refuses it on a set without pairs", function()
  local function tool(args)
    local p = io.popen("cd '" .. T.root:gsub("'", "'\\''") .. "' && lua-5.1 tools/gate.lua " .. args .. " 2>&1; echo \"exit $?\"")
    local out = p:read("*a")
    p:close()
    return out
  end
  local dir = os.tmpname()
  os.remove(dir)
  local out = tool("play legacy random 2 1 '" .. dir .. "' pair=1")
  check(out:find("gate: pair=1: the content declares no family pairs\n", 1, true) and out:find("exit 2\n", 1, true),
    "no pairs: " .. out)
  out = tool("play legacy random 2 1 '" .. dir .. "' pair=x")
  check(out:find("gate: pair must be a whole number, not x\n", 1, true), "not a number: " .. out)
  out = tool("report legacy '" .. dir .. "' pair=2")
  check(out:find("gate: pair=2: the content declares no family pairs\n", 1, true), "report: " .. out)
  check(io.open(dir .. "/stamp-LEGACY.txt") == nil, "no outdir stamped")
  os.execute("rm -rf '" .. dir .. "'")
end)
