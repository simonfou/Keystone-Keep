-- Endless (Sim.Endless), from design.md section 5: any win opens it; the
-- same run goes on with the same build, drafts going on, each wave about
-- 6% stronger, compounding, a boss every 10 waves, the ultimate charged
-- again and the Refresh and Banish uses left carried over, none given
-- back, until an enrage from a fixed wave ends any run. Its records rank
-- by keystone level then wave (design.md section 9). Built on real runs
-- of the legacy set, whose last ten waves (11 to 20) send its elite
-- caster on wave 15 alone and its end boss on wave 20.

local T = ...
local Sim = T.Sim
local World, Records = Sim.World, Sim.Records
local test, eq, check = T.test, T.eq, T.check

-- The legacy Endless run (T.LEGACY_RUNS.endless): the greedy win at
-- keystone 1 carried on into Endless, where it falls on wave 31. It logs
-- the win's 21 inputs, the endless input and 12 more.
local ENDLESS = { status = "lost", wave = 31, tick = 14720, inputs = 34, wonAt = 9793 }

local function spec()
  return Sim.compile(Sim.contentFor(T.LEGACY))
end

local function endlessRun()
  local w = T.legacyRun("endless")
  eq(("%s %d %d %d"):format(w.status, w.wave, w.tick, w.inputLog.n),
    ("%s %d %d %d"):format(ENDLESS.status, ENDLESS.wave, ENDLESS.tick, ENDLESS.inputs), "the fixture's Endless run")
  return w
end

-- A world of its own restored from w's snapshot.
local function copyOf(w)
  local s = spec()
  return assert(Sim.restore(Sim.snapshot(w), function() return s end))
end

-- The legacy greedy win at keystone 1 with every talent and the Keep's
-- 3 Refresh and 1 Banish uses, its uses spent before the win or kept.
local function wonWith(spend)
  local s = spec()
  local nodes = 0
  for i = 1, s.nodeN do nodes = nodes + s.nodes[i].bit end
  local lo = T.Balance.loadoutAt(Sim, T.LEGACY, { nodes = nodes, keep = { 0, 0, 3, 1 }, top = 1 }, 1)
  return T.Balance.play(Sim, T.LEGACY, "greedy", 1, 8919, lo, { place = true, spend = spend }).world
end

-- The tower's build: the times each card was picked, its ability rows
-- with their ranks, its maximum health and its Armor.
local function buildOf(w)
  local abl, rows = w.abl, {}
  for r = 1, abl.n do
    if abl.state[r] ~= 0 and abl.owner[r] == w.towerSlot then rows[#rows + 1] = abl.spec[r] .. ":" .. abl.rank[r] end
  end
  return ("picks %s | rows %s | health %d | armor %d"):format(table.concat(w.card.picks, ","), table.concat(rows, " "),
    w.ent.maxHp[w.towerSlot], w.ent.armor[w.towerSlot])
end

local function ultState(w)
  return w.abl.state[Sim.Trigger.rowOf(w, w.cache.ultimate)]
end

-- Plays record r again to its verdict.
local function verdictOf(r)
  local rp, why = Records.replay(r, spec())
  if not rp then return why end
  while true do
    local v = Records.advance(rp)
    if v then return v end
    check(rp.world.tick <= r.tick + 1, "the replay ends")
  end
end

-- Record s with fields changed and its checksum taken again.
local function forged(s, change)
  local r = assert(Records.decode(s))
  change(r)
  return Records.encode(r)
end

test("endless: only a won run takes the endless input, once; it runs on with the same build, the draft after wave 20 open, the ultimate charged again and the uses left as they were", function()
  eq(Sim.queueInput(T.legacyRun("loss"), "endless"), false, "a lost run")
  eq(Sim.queueInput(Sim.newRun({ seed = 8919, keystone = 1, class = T.LEGACY }), "endless"), false, "a running run")
  local kept
  for _, case in ipairs({ { "uses spent", true, "0/0" }, { "uses kept", false, "3/1" } }) do
    local name, w = case[1], wonWith(case[2])
    eq(w.status .. " " .. w.wave, "won 20", name .. ": the win")
    eq(ultState(w), World.ABL_SPENT, name .. ": the ultimate spent in the run")
    eq(w.draft.refresh .. "/" .. w.draft.banish, case[3], name .. ": the uses left at the win")
    local build, tick, n = buildOf(w), w.tick, w.inputLog.n
    eq(Sim.queueInput(w, "endless", 1), false, name .. ": with an argument, refused")
    check(Sim.queueInput(w, "endless"), name .. ": taken")
    eq(Sim.queueInput(w, "endless"), false, name .. ": taken once")
    eq(("%s %s %d %d"):format(w.status, tostring(w.endless), w.tick, w.wave), "running true " .. tick .. " 20",
      name .. ": running again from the win's tick and wave")
    local log = w.inputLog
    eq(("%d %s %d"):format(log.n, log.kind[log.n], log.tick[log.n]), ("%d endless %d"):format(n + 1, tick),
      name .. ": logged at the win's tick")
    eq(("%d %d %s"):format(w.draft.open, w.draft.n, tostring(w.draft.offerN > 0)), "1 20 true",
      name .. ": the draft after wave 20 open, with offers")
    eq(ultState(w), World.ABL_ACTIVE, name .. ": the ultimate charged again")
    eq(w.draft.refresh .. "/" .. w.draft.banish, case[3], name .. ": the uses left as they were")
    eq(buildOf(w), build, name .. ": the same build")
    kept = w
  end
  check(Sim.queueInput(kept, "refresh"), "a Refresh carried over is taken in the Endless draft")
  Sim.step(kept)
  eq(kept.draft.refresh .. "/" .. kept.draft.banish, "2/1", "and spent there")
end, nil, 1.8)

-- A tower nothing can bring down stands in for a build that outlasts
-- every Endless wave: its health is put back after every step. Drafts
-- take their first offer.
test("endless: past wave 20 the waves replay waves 11 to 20 in turn, each about 6% stronger than the one before, a draft after each, until the enrage at wave 50 ends the run", function()
  local w = copyOf(T.legacyRun("fullWin"))
  local s = w.spec
  local K = T.ns.Content.legacyKinds
  check(Sim.queueInput(w, "endless"), "into Endless")
  local hpOf, dmgOf = {}, {}
  for e = 1, s.enemyN do hpOf[s.enemies[e].kind], dmgOf[s.enemies[e].kind] = s.enemies[e].hp, s.enemies[e].damage end
  -- Wave 20's scale, 157%, then 6% more a wave.
  local function scaled(base, wave) return base * 1.57 * 1.06 ^ (wave - 20) end
  local wavesOf, swarmerTop, drafts, enrage = { [K.BOSS] = {}, [K.ELITE_CASTER] = {}, [K.MINIBOSS] = {} }, {}, {}, nil
  local tower = w.towerSlot
  local steps = 0
  while w.status == "running" do
    if w.draft.open == 1 then
      drafts[#drafts + 1] = w.draft.n
      check(Sim.queueInput(w, "pick", 1), "the first offer taken")
    end
    local first = w.nextId
    Sim.step(w)
    steps = steps + 1
    check(steps < 40000, "the run ends")
    Sim.drainEvents(w, function(kind, a)
      if kind == "enrage" then enrage = a end
    end)
    local ent = w.ent
    for slot = 1, ent.top do
      if ent.alive[slot] and ent.id[slot] >= first and ent.team[slot] == World.TEAM_ENEMY then
        local kind = ent.kind[slot]
        local list = wavesOf[kind]
        if list and list[#list] ~= w.wave then list[#list + 1] = w.wave end
        if kind == K.SWARMER then swarmerTop[w.wave] = math.max(swarmerTop[w.wave] or 0, ent.maxHp[slot]) end
        if kind == K.BOSS then
          local hp, dmg = scaled(hpOf[kind], w.wave), scaled(dmgOf[kind], w.wave)
          check(math.abs(ent.maxHp[slot] - hp) <= hp / 1000,
            ("the boss of wave %d: health %d, %.0f wanted"):format(w.wave, ent.maxHp[slot], hp))
          check(ent.damage[slot] <= dmg and ent.damage[slot] >= math.floor(dmg) - 1,
            ("the boss of wave %d: damage %d, %.1f wanted"):format(w.wave, ent.damage[slot], dmg))
        end
      end
    end
    if w.status == "running" then ent.hp[tower] = ent.maxHp[tower] end
  end
  eq(table.concat(wavesOf[K.BOSS], " "), "30 40", "the end boss: every 10 waves")
  eq(table.concat(wavesOf[K.ELITE_CASTER], " "), "25 35 45", "wave 15's elite caster: on the waves replaying it")
  eq(#wavesOf[K.MINIBOSS], 0, "wave 10's mini-boss: never, wave 10 being no wave of the last ten")
  for wave = 21, 49 do
    local want = scaled(hpOf[K.SWARMER], wave)
    local got = swarmerTop[wave] or 0
    check(got <= want and got > want - 1.5, ("wave %d's swarmers: health %d, %.1f wanted"):format(wave, got, want))
  end
  local want = {}
  for n = 20, 48 do want[#want + 1] = n end
  eq(table.concat(drafts, " "), table.concat(want, " "), "a draft after each wave up to the one before the enrage's")
  eq(("%s %d %d"):format(w.status, w.wave, enrage or 0), "lost 50 50", "the enrage at wave 50 ends the run, lost")
  check(w.ent.hp[tower] > 0, "the tower still stands: the enrage ended it")
end, nil, 1.7)

test("endless: an Endless run saved at its win, in its drafts and mid-wave restores to the same world and plays on to its recorded end", function()
  local r = assert(Records.decode(Records.encode(Records.fromWorld(endlessRun()))))
  local rp = assert(Records.replay(r, spec()))
  local met = {}
  local function swap(name, endless)
    local w = rp.world
    local back, why = Sim.restore(Sim.snapshot(w))
    check(back, name .. ": restores (" .. tostring(why) .. ")")
    eq(Sim.hash(back), Sim.hash(w), name .. ": the same world")
    eq(back.endless, endless, name .. ": in Endless or not, as it was")
    rp.world = back
    met[#met + 1] = name
  end
  local v
  repeat
    local w = rp.world
    if w.status == "won" then
      swap("the win", false)
      -- The replay takes the endless input and the pick after it in one
      -- call: the input is taken here as it would take it, to save the
      -- draft it opens.
      eq(r.log.kind[rp.cursor], "endless", "the next input logged carries the win on")
      check(Sim.queueInput(rp.world, "endless"), "taken")
      rp.cursor = rp.cursor + 1
      eq(rp.world.draft.open .. " " .. rp.world.draft.n, "1 20", "the draft after wave 20 open")
      swap("the draft after wave 20", true)
    elseif w.wave == 25 and w.draft.open == 0 and not met[3] then
      swap("mid wave 25", true)
    elseif w.draft.open == 1 and w.draft.n == 27 and met[3] and not met[4] then
      swap("the draft after wave 27", true)
    elseif w.tick == r.tick - 1 then
      swap("the tick before the end", true)
    end
    v = Records.advance(rp)
  until v
  eq(table.concat(met, ", "), "the win, the draft after wave 20, mid wave 25, the draft after wave 27, the tick before the end",
    "every point met, in order")
  eq(v, Records.VERIFIED, "the restored worlds played on to the recorded end")
end, nil, 2.0)

test("endless: an Endless run's record plays again to verified; one edited to claim a later wave, a higher keystone or no Endless plays to differs", function()
  local w = endlessRun()
  local s = Records.encode(Records.fromWorld(w))
  local r = assert(Records.decode(s))
  check(Records.isEndless(r), "an Endless run's record")
  eq(Records.isEndless(assert(Records.decode(Records.encode(Records.fromWorld(T.legacyRun("win")))))), false,
    "a win's is not")
  eq(verdictOf(r), Records.VERIFIED, "played again: verified")
  local function drop(kind)
    return function(e)
      local log, j = e.log, 0
      for i = 1, log.n do
        if log.kind[i] ~= kind then
          j = j + 1
          log.tick[j], log.kind[j], log.mask[j], log.a[j], log.b[j] = log.tick[i], log.kind[i], log.mask[i], log.a[i], log.b[i]
        end
      end
      log.n = j
    end
  end
  for _, case in ipairs({
    { "a later wave", function(e) e.wave = e.wave + 1 end },
    { "a higher keystone", function(e) e.keystone = 2 end },
    { "the endless input dropped", drop("endless") },
  }) do
    eq(verdictOf(assert(Records.decode(forged(s, case[2])))), Records.DIFFERS, case[1])
  end
end, nil, 2.9)

test("records: an Endless run is noted among the recent runs as Endless and as its class's best Endless, by keystone then wave, apart from its class's best win", function()
  local w = endlessRun()
  local s = Records.encode(Records.fromWorld(w))
  local win = Records.encode(Records.fromWorld(T.legacyRun("win")))
  local store = Records.load({ best = { [T.LEGACY] = { s = win, verdict = Records.VERIFIED } } })
  eq(Records.note(store, w), true, "the first Endless run is the best Endless")
  eq(store.endless[T.LEGACY].s, s, "its record, whole")
  eq(store.best[T.LEGACY].s, win, "the best win as it was")
  local e = store.recent[1]
  eq(("%s %d %s %d %s"):format(e.class, e.keystone, e.status, e.wave, tostring(e.endless)), "LEGACY 1 lost 31 true",
    "first among the recent runs, marked Endless")
  local function stored(change, verdict) return { s = forged(s, change), verdict = verdict } end
  for _, case in ipairs({
    { "a later wave at its keystone", stored(function(r) r.wave = 32 end), false },
    { "a higher keystone on an earlier wave", stored(function(r) r.keystone, r.wave = 2, 22 end), false },
    { "an earlier wave at its keystone", stored(function(r) r.wave = 30 end), true },
    { "the same wave under older rules", stored(function(r) r.sim = r.sim - 1 end), true },
    { "the same wave found to differ", { s = s, verdict = Records.DIFFERS }, true },
    { "the same wave, verified", { s = s, verdict = Records.VERIFIED }, false },
  }) do
    store.endless[T.LEGACY] = case[2]
    eq(Records.note(store, w), case[3], case[1] .. (case[3] and ": gives way" or ": stays"))
    if not case[3] then check(store.endless[T.LEGACY] == case[2], case[1] .. ": the same entry") end
  end
end, nil, 0.4)

test("records: saved Endless bests are made whole as the bests are, and a recent run marked Endless that did not end lost is dropped alone", function()
  local s = Records.encode(Records.fromWorld(endlessRun()))
  local store = Records.load({
    endless = { LEGACY = { s = s, verdict = "verified" }, PRIEST = { s = s, verdict = "trusted" }, MAGE = { s = 12 } },
    recent = {
      { class = "LEGACY", keystone = 1, status = "lost", wave = 31, sim = 44, endless = true },
      { class = "LEGACY", keystone = 1, status = "won", wave = 20, sim = 44 },
      { class = "LEGACY", keystone = 1, status = "won", wave = 20, sim = 44, endless = true },
      { class = "LEGACY", keystone = 1, status = "lost", wave = 31, sim = 44 },
    },
  })
  eq(table.concat(T.sortedKeysAny(store.endless), " "), "LEGACY PRIEST", "the Endless bests kept")
  eq(tostring(store.endless.LEGACY.verdict) .. " " .. tostring(store.endless.PRIEST.verdict), "verified nil",
    "a verdict it knows, and one it does not dropped")
  local recent = {}
  for i, e in ipairs(store.recent) do recent[i] = e.status .. " " .. tostring(e.endless) end
  eq(table.concat(recent, ", "), "lost true, won nil, lost nil", "the other recent runs, each marked as saved")
  eq(next(Records.load(nil).endless), nil, "no saved records: no Endless best")
end, nil, 0.4)
