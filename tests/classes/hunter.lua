-- The Hunter's tests: options for the generic class tests, and its own
-- tests. See docs/classes.md and docs/classes/hunter.md.

local T = ...
local ns, Sim, D = T.ns, T.Sim, T.D
local World, Buff = Sim.World, Sim.Buff
local check, eq, own = T.check, T.eq, T.own

local SUB = World.SUB
local BP = D.BP
local MELEE, PET = D.TAG_MELEE, D.TAG_PET
-- Ids of Content/Hunter.lua.
local AUTO_SHOT, SCATTER, FROST_SLICK, ULT_WRATH, ULT_RF, ULT_WILD = 3001, 3002, 3004, 3005, 3006, 3007
local WRATH_HAWKS, WRATH_TALON, FROST_ROOT = 3008, 3009, 3010
local CALL_WOLF, WOLF_BITE, BOAR_GORE, BOAR_CHARGE, GORILLA_SMASH, GORILLA_STOMP = 3020, 3021, 3023, 3024, 3026,
  3027
local SERPENT_BREATH, HOUND_BITE, LAVA_BREATH = 3029, 3031, 3032
local PET_BITE, PET_CLAW, PET_GROWL = 3035, 3036, 3037
local SUMMON_HAWK, HAWK_DIVE, HAWK_TALON, KILL_COMMAND, INTIMIDATION, INTIM_BITE = 3040, 3041, 3042, 3043, 3044, 3045
local AIMED, MULTI, ARCANE, HUNTERS_MARK, SNIPER, VOLLEY, VOLLEY_PULSE, SERPENT_STING = 3050, 3051, 3052, 3053,
  3054, 3055, 3056, 3057
local CONCUSSIVE = 3058
local EXPLOSIVE, EXPLO_BURST, IMMOLATION, IMMO_HIT, FREEZING, FREEZE = 3060, 3061, 3062, 3063, 3064, 3065
local RAPTOR, MONGOOSE, LACERATE, STRIDER, ENTRAP_ROOT = 3066, 3067, 3068, 3069, 3070
local MARK, SERPENT_DOT, EXPLO_BURN, IMMO_DOT, LACERATE_DOT, LAVA_BURN, WILD_BURN = 3400, 3401, 3402, 3403, 3404,
  3406, 3407
local WRATH_BUFF, RF_BUFF, TRUESHOT_BUFF, KC_BUFF, FRENZY_BUFF, SNIPER_BUFF, RK_BUFF = 3450, 3451, 3452, 3453, 3454,
  3455, 3456
local LACERATING = 3405
local MONGOOSE_C = 3500
local W_WOLF, W_BOAR, W_LONE_WOLF, W_HAWK, W_MONKEY, W_FROST = 3601, 3602, 3606, 3607, 3608, 3609
local W_EXPLOSIVE, W_IMMOLATION, W_FREEZING, W_VOLLEY = 3610, 3611, 3612, 3613
local P_WOLF, P_BOAR, P_GORILLA, P_SERPENT, P_HOUND, P_HAWK, P_WRATH_HAWK = 3701, 3702, 3703, 3704, 3705, 3706, 3707
local K_EXPLOSIVE, K_IMMOLATION, K_VOLLEY, K_WRATH_HAWK = 3803, 3804, 3806, 3826
-- Class-local tags and mark.
local RANGED, SHOT, TRAP, FIRETRAP, FROSTTRAP, BEAST = 4096, 8192, 16384, 32768, 65536, 131072
local BARR, SCATTER_T, WRATH_T, RF_T, WILD_T = 262144, 524288, 1048576, 2097152, 4194304
local HUNT = 1
-- Cards.
local C_AUTO, C_CALL_PET, C_HAWK, C_KILL_COMMAND, C_BOAR, C_GORILLA = 75, 883, 1293241, 409379, 27685, 1264455
local C_STAMINA, C_ARMOR, C_GROWL, C_BITE, C_CLAW, C_DASH = 4187, 24545, 2649, 17253, 16827, 23099
local C_AIMED, C_MULTI, C_ARCANE, C_STING, C_MARK, C_LONE_WOLF = 19434, 2643, 3044, 1978, 1130, 415370
local C_RAPID_KILLING = 415405
local C_INTIMIDATION, C_SERPENT, C_HOUND, C_FRENZY = 19577, 25012, 444681, 19621
local C_CONCUSSIVE, C_VOLLEY, C_SNIPER = 5116, 1510, 1310687
local C_EXPLOSIVE, C_IMMOLATION, C_FREEZING, C_MONGOOSE, C_ENTRAPMENT = 13813, 13795, 1499, 1495, 19184
local C_RAPTOR, C_STRIDER, C_LACERATING, C_DISCIPLINE = 2973, 1317257, 1310533, 1310496
-- Roster spec indices, in the shared roster's order.
local SWARMER, BRUISER, ARCHER, CASTER, BOSS = 1, 3, 4, 5, 10

-- The entry of id in list kind of the Hunter's content.
local function row(kind, id)
  for _, e in ipairs(ns.Content.sets.HUNTER[kind]) do
    if e.id == id then return e end
  end
  error("no " .. kind .. " entry " .. id)
end

-- The Hunter with a tower that does not fall, no crits, no point cap and
-- one far-off spawn: the board holds only the enemies a test parks.
local function quiet()
  local c = T.deepCopy(ns.Content.sets.HUNTER)
  c.tower.hp = 2000000
  c.tower.mods = { { stat = D.M_CRIT, value = -500 } }
  c.rules.rareDraft, c.rules.pointsPerLevel = nil, nil
  c.waves = { { at = 0, groups = { { enemy = ns.Content.shared.kinds.SWARMER, count = 1, every = 1,
    delay = 100000 } } } }
  return c
end
ns.Content.sets.HUNTER_QUIET = quiet()

-- The Hunter on its own waves with a tower that does not fall.
local function hardy()
  local c = T.deepCopy(ns.Content.sets.HUNTER)
  c.tower.hp = 2000000
  c.rules.rareDraft, c.rules.pointsPerLevel = nil, nil
  return c
end
ns.Content.sets.HUNTER_HARDY = hardy()

local function bits(ids)
  local n = 0
  for _, id in ipairs(ids or {}) do n = n + 2 ^ (id - 1) end
  return n
end

local function run(nodes, ult, class)
  return Sim.newRun({ seed = 7, keystone = 1, class = class or "HUNTER_QUIET", nodes = bits(nodes), ult = ult or 0 })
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

-- Steps w until tick limit; the hits on enemy slot s that follow a shot or
-- an area of ability id, as { tick, amount }.
local function hitsBy(w, limit, s, id)
  local tid = w.ent.id[s]
  local cur, out = nil, {}
  playTo(w, limit, function(kind, a, b, x, y, v, t)
    if kind == "shot" or kind == "interrupt" or kind == "arc" then cur = v
    elseif kind == "area" then cur = b
    elseif kind == "hit" and b == tid and cur == id then
      out[#out + 1] = { t, (v - v % 2) / 2 }
    end
  end)
  return out
end

-- Steps w to the start of wave n, skipping every draft.
local function toWave(w, n)
  while w.status == "running" and w.wave < n and w.tick < 40000 do playTo(w, w.tick + 1) end
  eq(w.wave, n, "reached wave " .. n)
end

local function picks(w, id) return w.card.picks[w.spec.cardIndex[id]] end

local function valid(w, id, rank)
  local n = w.draft.n
  if n == 0 then w.draft.n = 1 end
  local ok = Sim.Draft.valid(w, w.spec.cardIndex[id], rank or 0)
  w.draft.n = n
  return ok
end

-- Live pets of pet spec id.
local function petsOf(w, id)
  local p, n, ent = w.spec.petIndex[id], 0, w.ent
  for s = 1, ent.count do
    if ent.alive[s] and ent.team[s] == World.TEAM_KEEP and ent.kind[s] == w.spec.pets[p].kind then n = n + 1 end
  end
  return n
end

local function buffUp(w, id) return Buff.up(w, w.spec.buffIndex[id]) end

local tests = {
  { "Auto Shot fires every 0.6 s and waits while Aimed Shot casts", function()
    local w = run()
    own(w, C_AIMED)
    park(w, SWARMER, 0, 40)
    local autos, aims = {}, {}
    playTo(w, 400, function(kind, a, b, x, y, v, t)
      if kind == "shot" and v == AUTO_SHOT then autos[#autos + 1] = t end
      if kind == "shot" and v == AIMED then aims[#aims + 1] = t end
    end)
    check(#aims >= 3, "Aimed Shots: " .. #aims)
    for k = 2, #aims do eq(aims[k] - aims[k - 1], 120, "Aimed Shot " .. k .. " six seconds after the one before") end
    local gaps = {}
    for k = 2, #autos do
      local held = false
      for _, a in ipairs(aims) do
        check(not (autos[k] > a and autos[k] < a + 30), "no Auto Shot during the cast at " .. a .. ": " .. autos[k])
        if autos[k - 1] <= a and autos[k] > a then held = true end
      end
      if not held then gaps[autos[k] - autos[k - 1]] = true end
    end
    eq(T.sortedKeysAny(gaps)[1], 12, "between casts, an Auto Shot every 12 ticks")
    eq(#T.sortedKeysAny(gaps), 1, "one gap between casts")
  end },

  { "the starting wolf reaches rank II at wave 4 and grows no further; a new beast starts untrained", function()
    local w = run(nil, nil, "HUNTER_HARDY")
    own(w, C_MARK)
    local e = D.EARTH
    eq(w.elem.rank[e], 1, "the wolf starts at rank I")
    toWave(w, 3)
    eq(w.elem.rank[e], 1, "rank I through wave 3")
    toWave(w, 4)
    eq(w.elem.rank[e], 2, "rank II at wave 4")
    toWave(w, 10)
    eq(w.elem.rank[e], 2, "still rank II at wave 10: the wolf's card stops at II")
    check(not valid(w, C_CALL_PET, 2), "the wolf's card offers no Rank card")
    own(w, C_STAMINA)
    own(w, C_BITE)
    eq(T.rowCount(w, PET_BITE), 1, "the trained wolf bites")
    own(w, C_BOAR)
    eq(w.elem.rank[e], 1, "the boar starts at rank I")
    eq(picks(w, C_CALL_PET), 0, "the wolf's card is no longer owned")
    eq(picks(w, C_STAMINA), 0, "Great Stamina leaves with the wolf")
    eq(picks(w, C_BITE), 0, "Bite leaves with the wolf")
    playTo(w, w.tick + 1)
    eq(petsOf(w, P_WOLF), 0, "the wolf is gone")
    eq(T.rowCount(w, PET_BITE), 0, "no pet bites")
    check(valid(w, C_STAMINA) and valid(w, C_BITE), "the boar's training can be drafted")
    check(valid(w, C_CALL_PET), "the wolf can be drafted back")
    -- Taken during wave 10: rank II once it held waves 11 to 13 whole.
    toWave(w, 13)
    eq(w.elem.rank[e], 1, "the boar holds rank I through wave 13")
    toWave(w, 14)
    eq(w.elem.rank[e], 2, "the boar reaches rank II at wave 14")
  end },

  { "the wolf guards within 30 of the tower; a drafted beast hunts within 50", function()
    local cases = {
      { at = 28, id = WOLF_BITE, hits = true },
      { at = 45, id = WOLF_BITE, hits = false },
      { at = 45, card = C_GORILLA, id = GORILLA_SMASH, hits = true },
    }
    for _, case in ipairs(cases) do
      local w = run()
      own(w, C_MARK)
      if case.card then own(w, case.card) end
      local s = park(w, ARCHER, 0, case.at)
      local n = #hitsBy(w, 400, s, case.id)
      local what = ("%s on an archer at %d: %d hits"):format(case.card and "gorilla" or "wolf", case.at, n)
      check((n > 0) == case.hits, what)
    end
  end },

  { "Lone Wolf sends the pet off, adds 20% damage and closes the training", function()
    local w = run()
    own(w, C_ARCANE)
    local s = park(w, SWARMER, 0, 40)
    playTo(w, 5)
    eq(petsOf(w, P_WOLF), 1, "the wolf stands")
    check(valid(w, C_STAMINA) and valid(w, C_KILL_COMMAND), "the training and Kill Command are offered")
    local before = hitsBy(w, 60, s, AUTO_SHOT)
    own(w, C_LONE_WOLF)
    playTo(w, 70)
    eq(petsOf(w, P_WOLF), 0, "no wolf")
    check(not valid(w, C_STAMINA) and not valid(w, C_KILL_COMMAND), "no training and no Kill Command")
    local after = hitsBy(w, 200, s, AUTO_SHOT)
    eq(after[1][2], math.floor(before[1][2] * 12 / 10), "Auto Shot deals 20% more")
  end },

  { "Multi-Shot fires in Aimed Shot's place when three enemies stand in reach", function()
    local w = run()
    own(w, C_AIMED)
    own(w, C_MULTI)
    park(w, SWARMER, 0, 40)
    local multi, aimed = 0, 0
    playTo(w, 400, function(kind, a, b, x, y, v)
      if kind == "area" and b == MULTI then multi = multi + 1 end
      if kind == "shot" and v == AIMED then aimed = aimed + 1 end
    end)
    eq(multi, 0, "one enemy: no Multi-Shot")
    check(aimed >= 3, "one enemy: Aimed Shot fires, " .. aimed)
    park(w, SWARMER, 20, 40)
    park(w, SWARMER, -20, 40)
    multi, aimed = 0, 0
    playTo(w, 800, function(kind, a, b, x, y, v)
      if kind == "area" and b == MULTI then multi = multi + 1 end
      if kind == "shot" and v == AIMED then aimed = aimed + 1 end
    end)
    check(multi >= 3, "three enemies: Multi-Shot fires, " .. multi)
    eq(aimed, 0, "three enemies: no Aimed Shot")
  end },

  { "Hunter's Mark marks the toughest enemy alone, and the shots aim at it", function()
    local w = run()
    own(w, C_MARK)
    own(w, C_ARCANE)
    park(w, SWARMER, 0, 30)
    local tough = park(w, SWARMER, 0, 60, 2000000)
    local marked = {}
    local arcane = {}
    playTo(w, 400, function(kind, a, b, x, y, v)
      if kind == "status" and b == MARK then marked[a] = true end
      if kind == "shot" and v == ARCANE then arcane[b] = (arcane[b] or 0) + 1 end
    end)
    local ids = T.sortedKeysAny(marked)
    eq(#ids, 1, "one enemy marked")
    eq(ids[1], w.ent.id[tough], "the toughest")
    eq(#T.sortedKeysAny(arcane), 1, "Arcane Shot aims at one enemy")
    check(arcane[w.ent.id[tough]] ~= nil, "Arcane Shot aims at the marked enemy, not the nearest")
  end },

  { "Serpent Sting stings each enemy once while it lasts", function()
    local w = run()
    own(w, C_STING)
    local slots = { park(w, SWARMER, 0, 30), park(w, SWARMER, 20, 30), park(w, SWARMER, -20, 30) }
    local stung = {}
    playTo(w, 300, function(kind, a, b, x, y, v, t)
      if kind == "status" and b == SERPENT_DOT then
        stung[a] = stung[a] or {}
        stung[a][#stung[a] + 1] = t
      end
    end)
    for _, s in ipairs(slots) do
      local l = stung[w.ent.id[s]]
      check(l and #l == 1, "enemy " .. s .. " stung once in 15 s")
    end
  end },

  { "Kill Command raises the beast's next 4 hits by 150%", function()
    local w = run()
    own(w, C_KILL_COMMAND)
    local s = park(w, SWARMER, 0, 20)
    local commands, hits = {}, {}
    local id = w.ent.id[s]
    local cur
    playTo(w, 700, function(kind, a, b, x, y, v, t)
      if kind == "shot" then cur = v end
      if kind == "shot" and v == KILL_COMMAND then commands[#commands + 1] = t end
      if kind == "hit" and b == id and cur == WOLF_BITE then hits[#hits + 1] = { t, (v - v % 2) / 2 } end
    end)
    check(#commands >= 4, "Kill Commands: " .. #commands)
    -- A rank-1 bite of 60% of 36, and that bite with Kill Command's +150%.
    local plain, boosted = 21, 52
    for k = 1, #commands - 1 do
      local n = 0
      for _, h in ipairs(hits) do
        if h[1] > commands[k] and h[1] <= commands[k + 1] then
          n = n + 1
          eq(h[2], n <= 4 and boosted or plain, ("bite %d after the command at %d"):format(n, commands[k]))
        end
      end
      check(n >= 5, "bites between commands: " .. n)
    end
  end },

  { "Explosive Trap is thrown under an enemy that stopped at range, never a boss at the wall; one waits", function()
    for _, id in ipairs({ EXPLOSIVE, IMMOLATION, FREEZING }) do
      eq(row("abilities", id).wardCap, nil, "trap " .. id .. ": one waits at a time")
    end
    local w = run()
    own(w, C_EXPLOSIVE)
    park(w, BOSS, 0, 14)
    local archer = park(w, ARCHER, 0, 45)
    local drops, bursts, onArcher = 0, 0, 0
    local id = w.ent.id[archer]
    local cur
    playTo(w, 400, function(kind, a, b, x, y, v, t)
      if kind == "spawn" and b == K_EXPLOSIVE then
        drops = drops + 1
        local dx, dy = x / SUB, y / SUB - 45
        check(dx * dx + dy * dy <= 16, "the trap lies under the archer, not the boss")
      end
      if kind == "shot" or kind == "area" then cur = kind == "area" and b or v end
      if kind == "area" and b == EXPLO_BURST then bursts = bursts + 1 end
      if kind == "hit" and cur == EXPLO_BURST and b == id then onArcher = onArcher + 1 end
    end)
    check(drops >= 2, "traps thrown: " .. drops)
    eq(bursts, drops, "each trap bursts")
    eq(onArcher, drops, "each burst hits the archer")
  end },

  { "a trap is thrown where a walking enemy will be in 1 s", function()
    local w = run()
    own(w, C_EXPLOSIVE)
    local s = World.spawnEnemy(w, SWARMER, 0)
    w.ent.hp[s], w.ent.maxHp[s] = 1000000, 1000000
    local ent = w.ent
    local at, where
    playTo(w, 200, function(kind, a, b, x, y, v, t)
      if kind == "spawn" and b == K_EXPLOSIVE and not at then at, where = t, { x / SUB, y / SUB } end
    end)
    check(at, "a trap is thrown")
    local d = math.sqrt(where[1] * where[1] + where[2] * where[2])
    check(d < 100 and d > 10, "ahead of the swarmer, short of the tower: " .. d)
    check(ent.alive[s], "the swarmer stands")
  end },

  { "Mongoose Bite answers dodges, one bite per charge", function()
    local w = run()
    own(w, C_MONGOOSE)
    park(w, SWARMER, 0, 10)
    local dodges, bites = 0, 0
    playTo(w, 2000, function(kind, a, b, x, y, v)
      if kind == "avoid" and b == 2 then dodges = dodges + 1 end
      if kind == "shot" and v == MONGOOSE then bites = bites + 1 end
    end)
    check(dodges >= 3, "dodges: " .. dodges)
    check(bites >= 1 and bites <= dodges, ("bites %d, dodges %d"):format(bites, dodges))
  end },

  { "Rapid Killing readies a stronger shot after a kill, spent by the next shot", function()
    local w = run()
    own(w, C_RAPID_KILLING)
    own(w, C_ARCANE)
    local tough = park(w, SWARMER, 0, 60)
    playTo(w, 5)
    local weak = park(w, SWARMER, 0, 20, 1)
    local started, ended
    playTo(w, 400, function(kind, a, b, x, y, v, t)
      if kind == "buff" and a == RK_BUFF then
        if b == 1 and not started then started = t end
        if b == 0 and started and not ended then ended = t end
      end
    end)
    check(not w.ent.alive[weak], "the weak enemy died")
    check(started, "the buff came with the kill")
    check(ended and ended - started < 400, "a shot spent it")
    check(w.ent.alive[tough], "the tough enemy stands")
  end },

  { "Bestial Wrath calls two hawks, and Improved Wrath two more that live as long", function()
    for _, case in ipairs({ { nodes = { 1 }, hawks = 2 }, { nodes = { 1, 2, 3, 4, 5 }, hawks = 4 } }) do
      local w = run(case.nodes, 1)
      own(w, C_MARK)
      park(w, SWARMER, 0, 20)
      Sim.queueInput(w, "ult")
      local spawned, talons, wrath = 0, 0, nil
      playTo(w, 300, function(kind, a, b, x, y, v, t)
        if kind == "spawn" and b == K_WRATH_HAWK then spawned = spawned + 1 end
        if kind == "shot" and v == WRATH_TALON then talons = talons + 1 end
      end)
      eq(spawned, case.hawks, #case.nodes .. " nodes: hawks")
      check(talons > 0, "the hawks strike")
      check(buffUp(w, WRATH_BUFF), "Bestial Wrath is up")
    end
  end },

  { "Rapid Fire triples the ranged pace for 15 s, and Trueshot Aura makes it 20 s for the pets too", function()
    for _, case in ipairs({ { nodes = { 6 }, len = 300 }, { nodes = { 6, 7, 8, 9, 10 }, len = 400 } }) do
      local w = run(case.nodes, 6)
      own(w, C_MARK)
      park(w, SWARMER, 0, 40)
      playTo(w, 50)
      Sim.queueInput(w, "ult")
      local starts, ends = {}, {}
      local autos = {}
      playTo(w, 600, function(kind, a, b, x, y, v, t)
        if kind == "buff" then
          if b == 1 and not starts[a] then starts[a] = t end
          if b == 0 and not ends[a] then ends[a] = t end
        end
        if kind == "shot" and v == AUTO_SHOT and t >= 100 and t < 200 then autos[#autos + 1] = t end
      end)
      eq(ends[RF_BUFF] - starts[RF_BUFF], case.len, "Rapid Fire's length")
      if #case.nodes == 5 then
        eq(ends[TRUESHOT_BUFF] - starts[TRUESHOT_BUFF], case.len, "Trueshot Aura's length")
      else
        check(not starts[TRUESHOT_BUFF], "no Trueshot Aura without node 10")
      end
      check(#autos >= 24, "Auto Shot every 4 ticks: " .. #autos)
    end
  end },

  { "Wildfire Bomb burns every enemy and throws every trap again", function()
    local w = run({ 11 }, 11)
    own(w, C_EXPLOSIVE)
    own(w, C_IMMOLATION)
    own(w, C_FREEZING)
    park(w, ARCHER, 0, 45)
    park(w, ARCHER, 30, 40)
    playTo(w, 60)
    Sim.queueInput(w, "ult")
    local fired = {}
    local burnt = 0
    playTo(w, 64, function(kind, a, b, x, y, v, t)
      if kind == "shot" then fired[v] = (fired[v] or 0) + 1 end
      if kind == "status" and b == WILD_BURN then burnt = burnt + 1 end
    end)
    eq(burnt, 2, "both enemies burn")
    for _, id in ipairs({ EXPLOSIVE, IMMOLATION, FREEZING }) do eq(fired[id], 1, "trap " .. id .. " thrown again") end
  end },

  { "Scatter Shot stops a cast and breaks on the next hit", function()
    local w = run()
    own(w, C_MARK)
    local s = park(w, CASTER, 0, 45)
    local stops, stunEnd = 0, nil
    playTo(w, 300, function(kind, a, b, x, y, v, t)
      if kind == "interrupt" and v == SCATTER then stops = stops + 1 end
      if kind == "control" and a == w.ent.id[s] and b == 3 and not stunEnd then stunEnd = v end
    end)
    check(stops >= 1, "Scatter Shot fired")
    check(stunEnd, "the caster was disoriented")
  end },

  { "the kit, the pet slot and the beasts hold the numbers the class is sized on", function()
    local tower = ns.Content.sets.HUNTER.tower
    eq(tower.hp, 1000, "the mail tower's health")
    eq(tower.armor, 40, "and Armor")
    eq(tower.spellSlots, 5, "five spell slots")
    eq(tower.placeable, 3003, "Frost Trap is the placeable")
    eq(tower.totems[1], W_WOLF, "the wolf holds the pet slot from the start")
    local auto = row("abilities", AUTO_SHOT)
    eq(auto.tags, RANGED, "Auto Shot is a ranged attack, no melee hit")
    eq(auto.lane, 1, "Auto Shot sits on the lane")
    eq(auto.busy, 1, "and holds it one tick")
    eq(auto.sel[1].filter, D.F_NOMARK, "it spares a stunned enemy")
    eq(auto.sel[1].param, D.MARK_STUNNED, "it spares a stunned enemy")
    local scatter = row("abilities", SCATTER)
    eq(scatter.cd, 240, "Scatter Shot every 12 s")
    eq(scatter.range, 70, "as far as Auto Shot")
    eq(scatter.stunTicks, 80, "a 4 s disorient")
    eq(scatter.breakable, 1, "that damage breaks")
    eq(scatter.tags, SCATTER_T, "its own tag, for node 9")
    eq(row("abilities", 3003).range, 90, "Frost Trap set within 90")
    eq(row("abilities", FROST_SLICK).slowTicks, 5, "the slick's slow ends 5 ticks after leaving it")
    eq(row("abilities", FROST_SLICK).radius, row("wards", W_FROST).radius, "the slick covers the trap's radius")
    -- The pet slot: each beast's ward refills its one pet 10 s after it
    -- falls, resets the rank and grows it every 3 waves.
    for _, id in ipairs({ W_WOLF, W_BOAR, 3603, 3604, 3605 }) do
      local ward = row("wards", id)
      eq(ward.elem, D.EARTH, "the pet slot is Earth")
      eq(ward.rankReset, 1, "a new beast starts at rank I")
      eq(ward.growWaves, 3, "a rank every 3 waves")
      eq(ward.tags, BEAST + PET, "the beast's ward carries the beast tag")
      local call = row("abilities", ward.abilities[1])
      eq(call.act, D.ACT_SUMMON, "the ward calls its beast")
      eq(call.cd, 200, "10 s after it falls")
      eq(call.refill, 1, "only when it is missing")
      eq(call.petCap, 1, "one beast")
    end
    eq(row("wards", W_LONE_WOLF).rankReset, 1, "Lone Wolf resets the slot as a beast does")
    eq(row("wards", W_LONE_WOLF).tags, nil, "Lone Wolf carries no beast tag")
    -- Health, speed, leash and Armor share per beast.
    local beasts = {
      { P_WOLF, 300, 384, 30, 10000 }, { P_BOAR, 330, 448, 50, 15000 }, { P_GORILLA, 400, 352, 50, 12500 },
      { P_SERPENT, 260, 384, 50, 5000 }, { P_HOUND, 360, 384, 50, 10000 },
    }
    for _, b in ipairs(beasts) do
      local p = row("pets", b[1])
      eq(p.hp, b[2], "pet " .. b[1] .. " health")
      eq(p.speed, b[3], "pet " .. b[1] .. " speed")
      eq(p.leash, b[4], "pet " .. b[1] .. " leash")
      eq(p.armorBp, b[5], "pet " .. b[1] .. " Armor share")
      eq(p.reach, 3, "pet " .. b[1] .. " reach")
      if b[1] == P_WOLF then
        eq(p.sel, nil, "the wolf takes the enemy nearest to it")
      else
        eq(p.sel[1].filter, D.F_NOMARK, "a drafted beast hunts the ranged enemies first")
        eq(p.sel[1].param, D.MARK_MELEE, "a drafted beast hunts the ranged enemies first")
      end
    end
    eq(row("abilities", WOLF_BITE).tauntTicks, nil, "the wolf holds nobody")
    eq(row("abilities", BOAR_GORE).power, 10500, "the boar's gore 105%")
    eq(row("abilities", BOAR_GORE).tauntTicks, 40, "and its hold")
    eq(row("abilities", GORILLA_SMASH).power, 7500, "the gorilla's smash 75%")
    eq(row("abilities", HOUND_BITE).power, 7500, "the hound's bite 75%")
    eq(row("abilities", HOUND_BITE).tauntTicks, 40, "and its hold")
    eq(row("abilities", BOAR_CHARGE).range, 30, "the charge from 30")
    eq(row("abilities", BOAR_CHARGE).sel[1].param, D.MARK_CASTING, "a caster first")
    eq(row("abilities", GORILLA_STOMP).radius, 10, "the stomp within 10")
    eq(row("abilities", GORILLA_STOMP).cd, 100, "every 100 ticks")
    eq(row("abilities", LAVA_BREATH).cd, 60, "Lava Breath every 60 ticks")
    eq(row("abilities", LAVA_BREATH).jumpRange, 15, "the breath jumps 15")
    eq(row("statuses", LAVA_BURN).castSlowBp, 2500, "and slows casts 25%")
    eq(row("cards", C_CALL_PET).rarity, 3, "the wolf comes back as seldom as a beast")
    eq(row("cards", C_CALL_PET).maxRank, 2, "the wolf grows to rank II")
    for _, id in ipairs({ C_BOAR, C_GORILLA, C_SERPENT }) do eq(row("cards", id).rarity, 3, "beast " .. id .. " is Rare") end
    eq(row("cards", C_HOUND).rarity, 4, "the Core Hound is Epic")
    -- The hawks: one at a time, never struck, within 30 of the tower.
    eq(row("abilities", SUMMON_HAWK).petCap, 1, "one hawk")
    eq(row("pets", P_HAWK).leash, 30, "within 30")
    eq(row("pets", P_HAWK).hp, 1, "a hawk")
    eq(row("pets", P_HAWK).speed, 600, "flies faster than any beast runs")
    eq(row("pets", P_WRATH_HAWK).speed, row("pets", P_HAWK).speed, "Bestial Wrath's hawks as fast")
    eq(row("pets", P_WRATH_HAWK).life, row("buffs", WRATH_BUFF).duration, "and they stay while Bestial Wrath lasts")
    eq(row("abilities", HAWK_DIVE).sel[1], row("abilities", AIMED).sel[1], "the dive takes the mark first")
    eq(row("abilities", HAWK_DIVE).sel[2].nomark, D.MARK_MELEE, "then an enemy stopped at range")
    eq(row("abilities", HAWK_TALON).power, 3500, "talons 35%")
    eq(row("cards", 1293241).triggers[1].b, 1, "each summon dives once")
    eq(row("abilities", HAWK_TALON).cd, 15, "every 15 ticks")
  end },

  { "the Beast Mastery and Marksmanship cards hold the numbers and rules the class relies on", function()
    local kc = row("buffs", KC_BUFF)
    eq(kc.consumeTag, BEAST, "Kill Command is spent by the beast's hits")
    eq(kc.duration, 120, "within 6 s")
    eq(row("cards", C_KILL_COMMAND).needs, BEAST, "offered while a beast holds the slot")
    local intim = row("abilities", INTIMIDATION)
    eq(intim.range, 40, "Intimidation reaches the casters from the beast")
    eq(intim.orElse, INTIM_BITE, "else the beast's own target")
    eq(intim.critBp, 10000, "a sure crit")
    eq(intim.tags, PET, "no beast tag, so the card never opens the beast's cards on its own")
    eq(row("abilities", INTIM_BITE).stunTicks, intim.stunTicks, "the fallback stuns as long")
    eq(row("abilities", INTIM_BITE).power, intim.power, "and bites as hard")
    eq(row("abilities", INTIM_BITE).critBp, intim.critBp, "with the same sure crit")
    eq(row("cards", C_INTIMIDATION).onPets, BEAST, "on the beast")
    for _, id in ipairs({ C_STAMINA, C_ARMOR, C_GROWL, C_BITE, C_CLAW, C_DASH }) do
      local card = row("cards", id)
      eq(card.bound, D.EARTH, "training " .. id .. " is bound to the pet slot")
      eq(card.needs, BEAST, "training " .. id .. " needs a beast")
      eq(card.family, 1, "training " .. id .. " is Beast Mastery")
    end
    eq(row("cards", C_STAMINA).maxPicks, 3, "Great Stamina 3 picks")
    eq(row("cards", C_ARMOR).maxPicks, 3, "Natural Armor 3 picks")
    eq(row("cards", C_ARMOR).mods[1].stat, D.M_PET_ARMOR, "Natural Armor is pet Armor")
    eq(row("cards", C_STAMINA).mods[1].tag, BEAST, "Great Stamina reaches the beast only")
    eq(row("cards", C_DASH).mods[1].stat, D.M_MOVE, "Dash is speed")
    eq(row("abilities", PET_GROWL).radius, 12, "Growl within 12 of the beast")
    eq(row("cards", C_FRENZY).triggers[1].tag, BEAST, "Frenzy hears the beast's crits")
    eq(row("buffs", FRENZY_BUFF).mods[1].tag, BEAST, "and quickens the beast")
    eq(row("cards", 19616).maxPicks, 3, "Unleashed Fury 3 picks")
    eq(row("cards", 19598).maxPicks, 2, "Ferocity 2 picks")
    eq(row("cards", 1223755).maxPicks, 2, "Focused Fire 2 picks")
    eq(row("cards", 19616).mods[1].tag, PET, "Unleashed Fury raises the hawks too")
    -- Marksmanship.
    local aimed = row("abilities", AIMED)
    eq(aimed.busy, 30, "Aimed Shot casts 1.5 s")
    eq(aimed.prio, 6, "ahead of Sniper Shot")
    eq(aimed.sel[1].param, HUNT, "at the mark first")
    eq(row("abilities", SNIPER).prio, 7, "Sniper Shot after Aimed Shot")
    eq(row("abilities", SNIPER).sel[1].score, D.S_FARTHEST, "at the farthest")
    local multi = row("abilities", MULTI)
    eq(multi.minTargets, 3, "Multi-Shot with 3 enemies in reach")
    eq(multi.orElse, AIMED, "else Aimed Shot")
    eq(row("abilities", ARCANE).pierceBp, 10000, "Arcane Shot ignores all Armor")
    eq(row("abilities", ARCANE).sel[1].param, HUNT, "at the mark first")
    local mark = row("statuses", MARK)
    eq(mark.unique, 1, "one mark at a time")
    eq(mark.keep, 1, "never evicted")
    eq(mark.mark, HUNT, "the Hunter's mark bit")
    eq(row("abilities", HUNTERS_MARK).cd, 20, "checked every second")
    eq(row("abilities", SERPENT_STING).sel[1].filter, D.F_LACKS, "one sting per enemy")
    eq(row("abilities", CONCUSSIVE).power, nil, "Concussive Shot deals no damage")
    eq(row("abilities", CONCUSSIVE).sel[1].param, D.MARK_WALKING, "at an enemy walking in")
    eq(row("abilities", VOLLEY).sel[1].score, D.S_DENSE, "Volley on the thickest pack")
    eq(row("abilities", VOLLEY_PULSE).radius, 12, "within 12")
    eq(row("wards", W_VOLLEY).life, 121, "six pulses")
    eq(row("buffs", SNIPER_BUFF).charges, 3, "Sniper Shot's next 3 shots")
    eq(row("buffs", SNIPER_BUFF).mods[1].value, 15, "+15 range")
    eq(row("buffs", SNIPER_BUFF).duration, 200, "within 200 ticks")
    eq(row("buffs", RK_BUFF).charges, 1, "Rapid Killing's next shot")
    eq(row("buffs", RK_BUFF).duration, 400, "within 400 ticks")
    eq(row("buffs", RK_BUFF).consumeTag, SHOT, "a shot spends it")
    eq(row("cards", 415405).triggers[2].status, 3401, "or by a death under Serpent Sting")
    eq(row("wards", W_HAWK).elem, D.AIR, "the Aspects share the Air slot")
    eq(row("wards", W_MONKEY).elem, D.AIR, "the Aspects share the Air slot")
    eq(row("cards", 19461).maxPicks, 2, "Barrage 2 picks")
    eq(row("cards", 19498).maxPicks, 3, "Hawk Eye 3 picks")
    eq(row("cards", C_LONE_WOLF).node, 7, "Lone Wolf behind node 7")
    eq(row("cards", C_SNIPER).node, 8, "Sniper Shot behind node 8")
  end },

  { "the Survival cards hold the numbers and rules the class relies on", function()
    for _, id in ipairs({ EXPLOSIVE, IMMOLATION, FREEZING }) do
      local a = row("abilities", id)
      eq(a.lead, 20, "trap " .. id .. " thrown 1 s ahead")
      eq(a.range, 70, "trap " .. id .. " within 70")
    end
    local explosive = row("abilities", EXPLOSIVE)
    eq(#explosive.sel, 2, "Explosive Trap: a walker, else one that stopped at range")
    eq(explosive.sel[2].nomark, D.MARK_MELEE, "never an enemy at the wall")
    eq(row("abilities", IMMOLATION).sel[1].score, D.S_HPMAX, "Immolation Trap at the toughest")
    -- The burn's first tick is the trap's hit, for Entrapment to hear.
    eq(row("abilities", IMMO_HIT).power, row("statuses", IMMO_DOT).power, "Immolation's hit is a burn tick")
    eq(row("abilities", IMMO_HIT).status, IMMO_DOT, "and lays the rest")
    eq(row("abilities", MONGOOSE).cd, 20, "one Mongoose Bite every 20 ticks")
    eq(row("abilities", FREEZING).sel[1].param, D.MARK_CASTING, "Freezing Trap under a caster first")
    for _, id in ipairs({ W_EXPLOSIVE, W_IMMOLATION, W_FREEZING }) do
      local ward = row("wards", id)
      eq(ward.life, 400, "trap " .. id .. " waits 20 s")
      eq(ward.trip, 4, "for an enemy within 4")
      eq(ward.fixedLife, 1, "whatever the life modifiers")
    end
    eq(row("abilities", EXPLO_BURST).radius, 12, "the burst within 12")
    eq(row("abilities", IMMO_HIT).cap, 1, "the burn on one enemy")
    eq(row("abilities", FREEZE).freeze, 1, "Freezing Trap freezes")
    eq(row("abilities", FREEZE).breakable, 1, "and damage breaks the ice")
    for _, id in ipairs({ RAPTOR, MONGOOSE, LACERATE, STRIDER }) do
      eq(row("abilities", id).tags, MELEE, id .. " is a melee hit")
      eq(row("abilities", id).range, 20, id .. " at the wall")
    end
    eq(row("abilities", STRIDER).sel[1].score, D.S_HPMAX, "Strider Kick at the toughest")
    eq(row("abilities", LACERATE).sel[1].filter, D.F_LACKS, "Lacerate on an enemy that lacks it")
    eq(row("counters", MONGOOSE_C).decay, 200, "Mongoose charges kept 10 s")
    eq(row("cards", C_MONGOOSE).triggers[1].on, D.ON_DODGE, "a dodge gives a charge")
    eq(row("cards", C_ENTRAPMENT).triggers[1].tag, TRAP, "Entrapment hears every trap")
    eq(row("cards", 19239).mods[1].tag, FIRETRAP, "Clever Traps: the fire traps' damage")
    eq(row("cards", 19239).mods[2].tag, FROSTTRAP, "and the frost traps' durations")
    eq(row("cards", C_DISCIPLINE).mods[1].tag, TRAP, "Survivalist's Discipline: every trap")
    eq(row("cards", C_DISCIPLINE).maxPicks, nil, "one pick")
    eq(row("cards", C_LACERATING).triggers[2].ability, MONGOOSE, "Lacerating Strikes hears Mongoose Bite")
    eq(row("cards", C_LACERATING).triggers[2].b, row("cards", C_LACERATING).triggers[1].b, "as much as Raptor Strike")
    eq(row("cards", C_STRIDER).node, 12, "Strider Kick behind node 12")
    eq(row("cards", C_LACERATING).node, 13, "Lacerating Strikes behind node 13")
    eq(row("cards", 13163).ward, W_MONKEY, "Aspect of the Monkey holds the Aspect slot")
  end },

  { "the tree: costs, gates, ultimates and their parts", function()
    local costs = { 1, 2, 2, 3, 3 }
    for b = 1, 3 do
      for k = 1, 5 do
        local node = row("tree", (b - 1) * 5 + k)
        eq(node.branch, b, "node " .. node.id .. " branch")
        eq(node.cost, costs[k], "node " .. node.id .. " cost")
        if k > 1 then eq(node.after[1], node.id - 1, "node " .. node.id .. " after the one before") end
      end
    end
    local root = row("tree", 16)
    eq(root.cost, 2, "the root costs 2")
    eq(root.placeable, 1, "and opens Frost Trap")
    eq(#root.after, 3, "after any ultimate")
    eq(row("tree", 1).ultimate, ULT_WRATH, "Bestial Wrath at 1")
    eq(row("tree", 6).ultimate, ULT_RF, "Rapid Fire at 6")
    eq(row("tree", 11).ultimate, ULT_WILD, "Wildfire Bomb at 11")
    for _, id in ipairs({ ULT_WRATH, WRATH_HAWKS, WRATH_TALON }) do
      check(math.floor(row("abilities", id).tags / WRATH_T) % 2 == 1, id .. " carries Bestial Wrath's tag")
      check(math.floor(row("abilities", id).tags / D.TAG_ULT) % 2 == 1, id .. " carries the ultimate tag")
    end
    eq(row("abilities", ULT_RF).tags, D.TAG_ULT + RF_T, "Rapid Fire's own tags")
    eq(row("abilities", ULT_WILD).tags, D.TAG_ULT + WILD_T, "Wildfire Bomb's own tags")
    eq(row("abilities", ULT_WILD).rankOf, EXPLOSIVE, "the bomb at Explosive Trap's rank")
    eq(row("abilities", WRATH_TALON).rankOf, SUMMON_HAWK, "the Wrath hawks at Summon Hawk's rank")
    eq(row("abilities", WRATH_HAWKS).petCap, 4, "up to 4 Wrath hawks")
    eq(row("buffs", WRATH_BUFF).undyingTag, BEAST, "the beast cannot die under Bestial Wrath")
    eq(row("buffs", WRATH_BUFF).mods[1].tag, PET, "the pets and hawks deal more")
    eq(row("buffs", RF_BUFF).mods[1].tag, RANGED, "Rapid Fire hastes the ranged attacks")
    eq(row("buffs", TRUESHOT_BUFF).tags, RF_T, "Trueshot Aura lengthens with Rapid Fire")
    local resets = {}
    for _, t in ipairs(row("tree", 11).triggers) do resets[#resets + 1] = t.a end
    eq(table.concat(resets, " "), EXPLOSIVE .. " " .. IMMOLATION .. " " .. FREEZING, "Wildfire readies every trap")
    eq(row("tree", 4).mods[2].tag, BEAST, "Bestial Swiftness: the beast's leash")
    eq(row("tree", 5).mods[1].tag, WRATH_T, "Improved Wrath: Bestial Wrath only")
    eq(row("tree", 5).mods[2].tag, WRATH_T, "and its hawks' life only")
    eq(row("tree", 9).mods[1].tag, SCATTER_T, "Improved Scatter Shot: Scatter Shot only")
    eq(row("tree", 10).mods[1].tag, RF_T, "Trueshot Aura: Rapid Fire only")
    eq(row("tree", 14).onWard, W_FROST, "Entrapment Frost on the Frost Trap")
    eq(row("abilities", FROST_ROOT).cd, 10000, "once per trap")
    eq(row("tree", 15).mods[1].tag, WILD_T, "Improved Wildfire: the bomb's burn only")
  end },

  { "Lone Wolf closes the training and Kill Command even with Intimidation owned; a beast opens them", function()
    local w = run()
    own(w, C_INTIMIDATION)
    own(w, C_LONE_WOLF)
    playTo(w, 5)
    eq(picks(w, C_INTIMIDATION), 1, "Intimidation stays owned")
    for _, id in ipairs({ C_STAMINA, C_ARMOR, C_GROWL, C_BITE, C_CLAW, C_DASH, C_KILL_COMMAND, 1223755 }) do
      check(not valid(w, id), "card " .. id .. " is closed under Lone Wolf")
    end
    own(w, C_BOAR)
    eq(picks(w, C_LONE_WOLF), 0, "the boar ends Lone Wolf")
    check(valid(w, C_STAMINA) and valid(w, C_KILL_COMMAND), "the training and Kill Command come back")
  end },

  { "a drafted beast hunts an archer before a nearer swarmer; the wolf takes the nearer", function()
    for _, case in ipairs({ { id = WOLF_BITE, archer = false }, { card = C_GORILLA, id = GORILLA_SMASH, archer = true } }) do
      local w = run()
      own(w, case.card or C_MARK)
      local swarmer = park(w, SWARMER, 0, 24)
      local archer = park(w, ARCHER, 20, 20)
      local first
      playTo(w, 400, function(kind, a, b, x, y, v)
        if kind == "shot" and v == case.id and not first then first = b end
      end)
      check(first, "ability " .. case.id .. " struck")
      eq(first == w.ent.id[archer], case.archer, "ability " .. case.id .. " first on the archer")
      check(first == w.ent.id[archer] or first == w.ent.id[swarmer], "on one of the two")
    end
  end },

  { "Concussive Shot slows the toughest walking enemy 50% for 4 s and deals no damage", function()
    local w = run()
    own(w, C_CONCUSSIVE)
    park(w, SWARMER, 0, 30, 5000000)
    local weak = World.spawnEnemy(w, SWARMER, 0)
    local tough = World.spawnEnemy(w, SWARMER, 0)
    w.ent.hp[weak], w.ent.maxHp[weak] = 1000000, 1000000
    w.ent.hp[tough], w.ent.maxHp[tough] = 2000000, 2000000
    local slows, at = {}, {}
    local hits = 0
    local cur
    playTo(w, 300, function(kind, a, b, x, y, v, t)
      if kind == "shot" then cur = v end
      if kind == "shot" and v == CONCUSSIVE then at[#at + 1] = { t, b } end
      if kind == "control" and b == 1 and cur == CONCUSSIVE then slows[#slows + 1] = { a, v - t - 1 } end
      if kind == "hit" and cur == CONCUSSIVE then hits = hits + 1 end
    end)
    check(#at >= 1, "Concussive Shot fired")
    eq(at[1][2], w.ent.id[tough], "at the toughest walker, not the standing one")
    if at[2] then eq(at[2][1] - at[1][1], 240, "every 12 s") end
    eq(hits, 0, "no damage")
    check(#slows >= 1, "a slow")
    eq(slows[1][2], 80, "for 4 s")
  end },

  { "Immolation Trap is thrown at the toughest enemy: under a boss at the wall before a walker", function()
    local w = run()
    own(w, C_IMMOLATION)
    local boss = park(w, BOSS, 0, 14, 3000000)
    local s = World.spawnEnemy(w, SWARMER, 0)
    w.ent.hp[s], w.ent.maxHp[s] = 1000000, 1000000
    local drops, burnt = 0, {}
    playTo(w, 400, function(kind, a, b, x, y, v)
      if kind == "spawn" and b == K_IMMOLATION then
        drops = drops + 1
        local dx, dy = x / SUB, y / SUB - 14
        check(dx * dx + dy * dy <= 16, "the trap lies under the boss")
      end
      if kind == "status" and b == IMMO_DOT then burnt[a] = true end
    end)
    check(drops >= 1, "a trap thrown")
    check(burnt[w.ent.id[boss]], "the boss burns")
  end },

  { "Freezing Trap freezes a caster that stopped at range; Auto Shot spares it while frozen", function()
    local w = run()
    own(w, C_MARK)
    local caster = park(w, CASTER, 0, 45)
    local other = park(w, SWARMER, 30, 30)
    -- Past the disorient of the Scatter Shot that met its first cast.
    playTo(w, 100)
    own(w, C_FREEZING)
    local cid = w.ent.id[caster]
    local frozenUntil, frozenAt, spared, hitFrozen = nil, nil, 0, 0
    local cur
    playTo(w, 600, function(kind, a, b, x, y, v, t)
      if kind == "shot" or kind == "area" or kind == "interrupt" then cur = kind == "area" and b or v end
      if kind == "control" and a == cid and b == 3 and cur == FREEZE and not frozenAt then frozenAt, frozenUntil = t + 1, v end
      if kind == "shot" and v == AUTO_SHOT and frozenAt and t > frozenAt and t < frozenUntil then
        if b == cid then hitFrozen = hitFrozen + 1 else spared = spared + 1 end
      end
    end)
    check(frozenAt, "the caster froze")
    eq(frozenUntil - frozenAt, row("abilities", FREEZE).stunTicks, "for 10 s")
    eq(hitFrozen, 0, "no Auto Shot at the frozen caster")
    check(spared > 0, "Auto Shot shot the other enemy")
    check(w.ent.alive[other], "the swarmer stands")
  end },

  { "Frost Trap: its slick slows what stands on it; Entrapment Frost roots once per trap", function()
    for _, case in ipairs({ { nodes = { 11, 16 }, roots = 0 }, { nodes = { 11, 12, 13, 14, 16 }, roots = 1 } }) do
      local w = run(case.nodes, 11)
      own(w, C_MARK)
      local s = park(w, SWARMER, 0, 40)
      local id = w.ent.id[s]
      playTo(w, 2)
      Sim.queueInput(w, "place", 0, 40 * SUB)
      local slows, roots, rootLen = 0, 0, nil
      playTo(w, 400, function(kind, a, b, x, y, v, t)
        if kind == "control" and a == id and b == 1 then slows = slows + 1 end
        if kind == "control" and a == id and b == 2 then
          roots = roots + 1
          rootLen = v - t - 1
        end
      end)
      check(slows >= 10, #case.nodes .. " nodes: the slick slows, " .. slows)
      eq(roots, case.roots, #case.nodes .. " nodes: roots")
      if rootLen then eq(rootLen, row("abilities", FROST_ROOT).rootTicks, "a 3 s root") end
    end
  end },

  { "Explosive Trap's victims are rooted with Entrapment; Survivalist's Discipline throws every 4.8 s", function()
    local w = run()
    own(w, C_EXPLOSIVE)
    own(w, C_ENTRAPMENT)
    own(w, C_DISCIPLINE)
    local archer = park(w, ARCHER, 0, 45)
    local roots, throws = 0, {}
    playTo(w, 500, function(kind, a, b, x, y, v, t)
      if kind == "control" and b == 2 then roots = roots + 1 end
      if kind == "shot" and v == EXPLOSIVE then throws[#throws + 1] = t end
    end)
    check(#throws >= 3, "throws: " .. #throws)
    for k = 2, #throws do eq(throws[k] - throws[k - 1], 96, "one throw every 96 ticks") end
    check(roots >= 1, "the trap's victim is rooted")
    check(w.ent.alive[archer], "the archer stands")
  end },

  { "Entrapment roots the enemy that sets off an Immolation Trap, for 5 s", function()
    local w = run()
    own(w, C_IMMOLATION)
    own(w, C_ENTRAPMENT)
    local archer = park(w, ARCHER, 0, 45)
    local id = w.ent.id[archer]
    local roots, burns, rootLen = 0, 0, nil
    local cur
    playTo(w, 700, function(kind, a, b, x, y, v, t)
      if kind == "shot" or kind == "interrupt" then cur = v elseif kind == "area" then cur = b end
      if kind == "control" and a == id and b == 2 and cur == ENTRAP_ROOT then
        roots = roots + 1
        rootLen = v - t - 1
      end
      if kind == "status" and a == id and b == IMMO_DOT then burns = burns + 1 end
    end)
    check(burns >= 2, "the archer burns: " .. burns)
    eq(roots, burns, "a root with each trap")
    eq(rootLen, row("abilities", ENTRAP_ROOT).rootTicks, "for 5 s")
  end },

  { "Strider Kick knocks back the toughest enemy at the wall", function()
    local w = run({ 11, 12 }, 11)
    own(w, C_STRIDER)
    park(w, SWARMER, 6, 13)
    local bruiser = park(w, BRUISER, 0, 14, 2000000)
    local knocks = {}
    playTo(w, 250, function(kind, a, b, x, y, v)
      if kind == "knock" then knocks[#knocks + 1] = { a, v } end
    end)
    check(#knocks >= 1, "a kick")
    eq(knocks[1][1], w.ent.id[bruiser], "the toughest")
  end },

  { "Lacerating Strikes: a Raptor Strike hit bleeds 40% of itself again over 21 s", function()
    local w = run({ 11, 12, 13 }, 11)
    own(w, C_RAPTOR)
    own(w, C_LACERATING)
    local s = park(w, SWARMER, 0, 14)
    local id = w.ent.id[s]
    local raptor, bleed = nil, nil
    local cur
    playTo(w, 140, function(kind, a, b, x, y, v, t)
      if kind == "shot" then cur = v end
      if kind == "hit" and b == id and cur == RAPTOR and not raptor then raptor = (v - v % 2) / 2 end
      if kind == "status" and b == LACERATING and a == id then bleed = v - t end
    end)
    check(raptor, "Raptor Strike hit")
    eq(bleed, 420, "the bleed runs 21 s")
  end },

  { "Sniper Shot strikes the farthest enemy, and the next 3 shots reach 15 farther", function()
    local w = run({ 6, 7, 8 }, 6)
    own(w, C_SNIPER)
    park(w, SWARMER, 0, 30)
    local far = park(w, SWARMER, 0, 95)
    local first, shotAt, buffAt
    playTo(w, 400, function(kind, a, b, x, y, v, t)
      if kind == "shot" and v == SNIPER and not first then first, shotAt = b, t end
      if kind == "buff" and a == SNIPER_BUFF and b > 0 and not buffAt then buffAt = t end
    end)
    eq(first, w.ent.id[far], "the farthest")
    eq(buffAt, shotAt, "its cast readies the longer shots")
  end },

  { "Volley drops on the thickest pack and pulses 6 times", function()
    local w = run()
    own(w, C_VOLLEY)
    for k = -1, 1 do park(w, SWARMER, 30 + 3 * k, 40) end
    park(w, SWARMER, -40, 30)
    local drops, pulses = {}, 0
    playTo(w, 260, function(kind, a, b, x, y, v)
      if kind == "spawn" and b == K_VOLLEY then drops[#drops + 1] = { x / SUB, y / SUB } end
      if kind == "area" and b == VOLLEY_PULSE then pulses = pulses + 1 end
    end)
    eq(#drops, 1, "one Volley")
    check(drops[1][1] > 20, "on the pack: " .. drops[1][1])
    eq(pulses, 6, "six pulses")
  end },

  { "Arcane Shot ignores Armor: it hits a bruiser as hard as a swarmer", function()
    local dealt = {}
    for _, e in ipairs({ SWARMER, BRUISER }) do
      local w = run()
      own(w, C_ARCANE)
      local s = park(w, e, 0, 50)
      local h = hitsBy(w, 120, s, ARCANE)
      check(#h >= 1, "Arcane Shot hit enemy " .. e)
      dealt[#dealt + 1] = h[1][2]
    end
    eq(dealt[2], dealt[1], "the same damage through 60 Armor")
  end },

  { "the boar charges a caster within 30 of it and stuns it 1 s", function()
    local w = run()
    own(w, C_BOAR)
    local caster = park(w, CASTER, 0, 45)
    local id = w.ent.id[caster]
    local stun = false
    local cur
    playTo(w, 400, function(kind, a, b, x, y, v, t)
      if kind == "shot" then cur = v end
      if kind == "control" and a == id and b == 3 and cur == BOAR_CHARGE and v - t - 1 == 20 then stun = true end
    end)
    check(stun, "a 1 s stun from the charge")
  end },

  { "Growl taunts the enemies near the beast onto it", function()
    local w = run()
    own(w, C_GROWL)
    local s = park(w, BRUISER, 0, 24)
    local taunts = 0
    playTo(w, 300, function(kind, a, b)
      if kind == "taunt" and a == w.ent.id[s] then taunts = taunts + 1 end
    end)
    check(taunts >= 1, "the bruiser is taunted")
  end },

  { "every card and node face reads its numbers from the data", function()
    local c = ns.Content.sets.HUNTER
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
    local function ctr(id) return find(c.counters, id) end
    local function pet(id) return find(c.pets, id) end
    local function ward(id) return find(c.wards, id) end
    local function n(v) return ("%.0f"):format(math.floor(v)) end
    local function pct(bp) return n(bp / 100) end
    local function sec(t) return n(t / 20) end
    local function sec1(t) return ("%.1f"):format(t / 20) end
    local function total(s) return pct(s.power * s.duration / s.period) end
    local schools = { [D.PHYSICAL] = "Physical", [D.NATURE] = "Nature", [D.FIRE] = "Fire", [D.FROST] = "Frost",
      [D.ARCANE] = "Arcane" }
    local function school(r) return schools[r.school] end
    local function mod(cardId, k) return card(cardId).mods[k or 1].value end
    -- A cooldown haste of bp as the cooldown it cuts, in percent.
    local function cut(bp) return pct(BP - math.floor(BP * BP / (BP + bp) + 0.5)) end
    local auto, kc, wrath, rf = ab(AUTO_SHOT), bf(KC_BUFF), bf(WRATH_BUFF), bf(RF_BUFF)
    local frost, slick = ward(W_FROST), ab(FROST_SLICK)
    local volley = find(c.wards, 3613)
    local pulses = math.floor((volley.life - 1) / ab(VOLLEY_PULSE).cd)
    local scatter = math.ceil(ab(SCATTER).cd * BP / (BP + node(9).mods[1].value))
    local barrage = card(19461).mods
    eq(barrage[2].value, 1, "Barrage adds one target")
    local clever = card(19239).mods
    eq(clever[2].value, clever[1].value, "Clever Traps: fire damage and frost duration alike")
    local eye = card(19498).mods
    eq(math.floor(ab(MULTI).radius * eye[2].value / BP + 0.5), eye[1].value, "Hawk Eye: Multi-Shot's radius as the range")
    eq(ab(HAWK_DIVE).cd, 1, "the dive goes with the summon")
    eq(pet(P_HAWK).life, ab(SUMMON_HAWK).cd, "a hawk fights until the next")
    local faces = {
      CARD_75 = pct(auto.power) .. "% shot every " .. sec1(auto.cd) .. " s, range " .. n(auto.range),
      CARD_883 = "1 wolf guards the tower, " .. pct(ab(WOLF_BITE).power) .. "% bites",
      CARD_1293241 = "1 hawk: " .. pct(ab(HAWK_DIVE).power) .. "% dive, fights " .. sec(pet(P_HAWK).life)
        .. " s, every " .. sec(ab(SUMMON_HAWK).cd) .. " s",
      CARD_409379 = "+" .. pct(kc.mods[1].value) .. "% on " .. n(kc.charges) .. " beast hits, every "
        .. sec(ab(KILL_COMMAND).cd) .. " s",
      CARD_19577 = sec(ab(INTIMIDATION).stunTicks) .. " s beast stun on a caster, every "
        .. sec(ab(INTIMIDATION).cd) .. " s",
      CARD_27685 = "1 boar, holds foes, charges: " .. sec(ab(BOAR_CHARGE).stunTicks) .. " s stun",
      CARD_1264455 = "1 gorilla, holds foes, " .. pct(ab(GORILLA_STOMP).power) .. "% " .. school(ab(GORILLA_STOMP))
        .. " stomp",
      CARD_25012 = "1 serpent, " .. pct(ab(SERPENT_BREATH).power) .. "% " .. school(ab(SERPENT_BREATH))
        .. " breath, range "
        .. n(ab(SERPENT_BREATH).range),
      CARD_444681 = "1 hound, holds foes, Lava Breath on " .. n(ab(LAVA_BREATH).jumps),
      CARD_19616 = "+" .. pct(mod(19616)) .. "% pet damage",
      CARD_19598 = "+" .. pct(mod(19598)) .. "% pet crit chance",
      CARD_1223755 = "+" .. pct(mod(1223755)) .. "% damage",
      CARD_4187 = "+" .. pct(mod(C_STAMINA)) .. "% beast health",
      CARD_24545 = "+" .. n(mod(C_ARMOR)) .. " beast Armor",
      CARD_2649 = sec(ab(PET_GROWL).tauntTicks) .. " s taunt near the beast, every " .. sec(ab(PET_GROWL).cd) .. " s",
      CARD_17253 = pct(ab(PET_BITE).power) .. "% beast bite every " .. sec(ab(PET_BITE).cd) .. " s",
      CARD_16827 = pct(ab(PET_CLAW).power) .. "% beast claw every " .. sec1(ab(PET_CLAW).cd) .. " s",
      CARD_23099 = "+" .. pct(mod(C_DASH)) .. "% beast speed",
      CARD_19621 = pct(card(19621).triggers[1].chance) .. "% of beast crits: +" .. pct(bf(FRENZY_BUFF).mods[1].value)
        .. "% haste for " .. sec(bf(FRENZY_BUFF).duration) .. " s",
      CARD_19434 = pct(ab(AIMED).power) .. "% at the marked or toughest, every " .. sec(ab(AIMED).cd) .. " s",
      CARD_2643 = pct(ab(MULTI).power) .. "% on " .. n(ab(MULTI).cap) .. " foes, every " .. sec(ab(MULTI).cd) .. " s",
      CARD_3044 = pct(ab(ARCANE).power) .. "% " .. school(ab(ARCANE)) .. ", ignores Armor, every "
        .. sec(ab(ARCANE).cd) .. " s",
      CARD_1978 = total(st(SERPENT_DOT)) .. "% " .. school(st(SERPENT_DOT)) .. " over "
        .. sec(st(SERPENT_DOT).duration) .. " s, every "
        .. sec(ab(SERPENT_STING).cd) .. " s",
      CARD_1130 = "+" .. pct(st(MARK).takenBp) .. "% damage taken by the toughest foe",
      CARD_5116 = sec(ab(3058).slowTicks) .. " s " .. pct(ab(3058).slowBp) .. "% slow on the toughest, every "
        .. sec(ab(3058).cd) .. " s",
      CARD_1510 = n(pulses) .. " pulses of " .. pct(ab(VOLLEY_PULSE).power) .. "% " .. school(ab(VOLLEY_PULSE))
        .. ", every "
        .. sec(ab(VOLLEY).cd) .. " s",
      CARD_13165 = "+" .. pct(ward(3607).mods[1].value) .. "% ranged damage",
      CARD_19485 = "+" .. pct(mod(19485)) .. "% ranged crit damage",
      CARD_415405 = "+" .. pct(bf(RK_BUFF).mods[1].value) .. "% on the next shot after a kill",
      CARD_19461 = "+" .. pct(barrage[1].value) .. "% Aimed, Multi and Volley, +1 target",
      CARD_19498 = "+" .. n(eye[1].value) .. " range for the ranged attacks",
      CARD_415370 = "+" .. pct(ward(3606).mods[1].value) .. "% damage, no pet",
      CARD_1310687 = pct(ab(SNIPER).power) .. "% at the farthest, every " .. sec(ab(SNIPER).cd) .. " s",
      CARD_13813 = pct(ab(EXPLO_BURST).power) .. "% " .. school(ab(EXPLO_BURST)) .. " plus "
        .. total(st(EXPLO_BURN)) .. "% burn, every "
        .. sec(ab(EXPLOSIVE).cd) .. " s",
      CARD_13795 = pct(ab(IMMO_HIT).power + st(IMMO_DOT).power * st(IMMO_DOT).duration / st(IMMO_DOT).period) .. "% "
        .. school(st(IMMO_DOT)) .. " over " .. sec(st(IMMO_DOT).duration) .. " s, every "
        .. sec(ab(IMMOLATION).cd) .. " s",
      CARD_1499 = sec(ab(FREEZE).stunTicks) .. " s freeze, breaks on damage, every " .. sec(ab(FREEZING).cd) .. " s",
      CARD_2973 = pct(ab(RAPTOR).power) .. "% within " .. n(ab(RAPTOR).range) .. ", every " .. sec(ab(RAPTOR).cd) .. " s",
      CARD_24118 = total(st(LACERATE_DOT)) .. "% bleed over " .. sec(st(LACERATE_DOT).duration) .. " s, every "
        .. sec(ab(LACERATE).cd) .. " s",
      CARD_1495 = "+" .. pct(mod(C_MONGOOSE)) .. "% dodge; " .. pct(ab(MONGOOSE).power) .. "% per dodge, "
        .. n(ctr(MONGOOSE_C).cap) .. " at most",
      CARD_13163 = "+" .. pct(ward(3608).mods[1].value) .. "% dodge",
      CARD_19184 = sec(ab(3070).rootTicks) .. " s root on every trap hit",
      CARD_19239 = "+" .. pct(clever[1].value) .. "% fire trap damage and frost duration",
      CARD_1310496 = "-" .. cut(mod(1310496)) .. "% trap cooldowns",
      CARD_1317257 = pct(ab(STRIDER).power) .. "% to the toughest, knocked back " .. n(ab(STRIDER).knock),
      CARD_1310533 = "+" .. pct(card(1310533).triggers[1].b) .. "% of Raptor and Mongoose hits bleed",
      NODE_HUNTER_1_FACE = "Ultimate: for " .. sec(wrath.duration) .. " s, pets and hawks deal "
        .. pct(wrath.mods[1].value) .. "% more and act " .. pct(wrath.mods[2].value)
        .. "% faster, the beast cannot die, and " .. n(ab(WRATH_HAWKS).count) .. " more hawks dive in.",
      NODE_HUNTER_2_FACE = "The draft can offer Frenzy: the beast's crits can quicken it by "
        .. pct(bf(FRENZY_BUFF).mods[1].value) .. "% for " .. sec(bf(FRENZY_BUFF).duration) .. " s.",
      NODE_HUNTER_3_FACE = "The draft can offer the Core Hound: a beast whose Lava Breath burns "
        .. n(ab(LAVA_BREATH).jumps) .. " enemies and slows their casts.",
      NODE_HUNTER_7_FACE = "The draft can offer Lone Wolf: no pet, and " .. pct(ward(3606).mods[1].value)
        .. "% more damage for everything else.",
      NODE_HUNTER_4_FACE = "The beast runs " .. pct(node(4).mods[1].value) .. "% faster and hunts "
        .. n(node(4).mods[2].value) .. " farther from the tower.",
      NODE_HUNTER_5_FACE = "Bestial Wrath lasts " .. sec(wrath.duration * node(5).mods[1].value / BP)
        .. " s longer, its hawks stay as long, and " .. n(ab(WRATH_HAWKS).count) .. " more hawks dive in.",
      NODE_HUNTER_6_FACE = "Ultimate: for " .. sec(rf.duration) .. " s, Auto Shot and the shots fire "
        .. n((BP + rf.mods[1].value) / BP) .. " times as fast.",
      NODE_HUNTER_8_FACE = "The draft can offer Sniper Shot: a " .. sec(ab(SNIPER).busy)
        .. " s cast that hits the farthest enemy for " .. pct(ab(SNIPER).power) .. "%.",
      NODE_HUNTER_9_FACE = "Scatter Shot comes every " .. sec(scatter) .. " s.",
      NODE_HUNTER_10_FACE = "Rapid Fire lasts " .. sec(rf.duration * (BP + node(10).mods[1].value) / BP)
        .. " s, and the pets and hawks act " .. n((BP + bf(TRUESHOT_BUFF).mods[1].value) / BP)
        .. " times as fast with it.",
      NODE_HUNTER_11_FACE = "Ultimate: a bomb on every enemy, " .. pct(ab(ULT_WILD).power) .. "% "
        .. school(ab(ULT_WILD)) .. " and a "
        .. total(st(WILD_BURN)) .. "% burn over " .. sec(st(WILD_BURN).duration)
        .. " s (bosses 25%), and every trap is thrown again.",
      NODE_HUNTER_12_FACE = "The draft can offer Strider Kick: " .. pct(ab(STRIDER).power)
        .. "% to the toughest enemy within " .. n(ab(STRIDER).range) .. ", knocked back " .. n(ab(STRIDER).knock) .. ".",
      NODE_HUNTER_13_FACE = "The draft can offer Lacerating Strikes: Raptor Strike and Mongoose Bite hits bleed "
        .. pct(card(1310533).triggers[1].b) .. "% more over " .. sec(st(3405).duration) .. " s.",
      NODE_HUNTER_14_FACE = "The Frost Trap's slick also roots the enemies in it for " .. sec(ab(FROST_ROOT).rootTicks)
        .. " s, once per trap.",
      NODE_HUNTER_15_FACE = "Wildfire Bomb's burn lasts " .. sec(st(WILD_BURN).duration * node(15).mods[1].value / BP)
        .. " s longer: " .. n(st(WILD_BURN).duration * node(15).mods[1].value / BP / st(WILD_BURN).period)
        .. " more ticks.",
      NODE_HUNTER_16_FACE = "Click the board to set a Frost Trap: once an enemy comes within " .. n(frost.trip)
        .. ", the ice slows enemies on it " .. pct(slick.slowBp) .. "% for " .. sec(frost.tripLife) .. " s. Every "
        .. sec(ab(3003).cd) .. " s.",
    }
    local keys = T.localeKeys()
    eq(keys.CARD_1223755_NOTE and keys.CARD_1223755_NOTE.text, "Offered while a beast holds the pet slot",
      "Focused Fire's gate under its face")
    eq(card(1223755).needs, BEAST, "Focused Fire is offered while a beast holds the slot")
    for _, k in ipairs(T.sortedKeysAny(faces)) do
      local key = k:match("^CARD_") and k .. "_FACE" or k
      eq(keys[key] and keys[key].text, faces[k], key)
    end
  end },
}

return {
  options = {
    -- Every enemy standing when the boss comes lives through the rest of
    -- the run, so that the pet slot's last beasts find enemies.
    step = function(w)
      if w.tick == 2101 then
        local ent = w.ent
        for i = 1, ent.orderN do
          local s = ent.order[i]
          if ent.alive[s] and ent.team[s] == World.TEAM_ENEMY then ent.hp[s], ent.maxHp[s] = 1000000, 1000000 end
        end
      end
    end,
    quiet = {
      [WRATH_TALON] = "Bestial Wrath's hawks come from node 1, which no tough run owns; a class test fires them",
    },
    untouched = {
      ["buff:" .. TRUESHOT_BUFF] = "Trueshot Aura's buff comes from node 10, which no tough run owns; a class test"
        .. " starts it",
    },
    -- The pet slot's six cards in turn, every 500 ticks.
    rotate = 500,
    ticks = 3000,
    -- Mongoose Bite answers dodges (retaliation); Aspect of the Monkey
    -- dodges (defence).
    support = { C_MONGOOSE, 13163 },
    families = { "beastmastery", "marksmanship", "survival" },
  },
  tests = tests,
}
