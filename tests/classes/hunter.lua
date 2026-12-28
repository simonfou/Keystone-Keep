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
local BARR, SCATTER_T, WRATH_T, RF_T, WILD_T, BITE_T = 262144, 524288, 1048576, 2097152, 4194304, 8388608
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
-- Roster enemies (Content/Roster.lua), by index: the forager, the
-- skeleton (Armor 25), the Stitched Horror (Armor 60), the banshee (a
-- bolt from 50) and Ramstein (an end boss).
local SWARMER, SKELETON, HORROR, CASTER, BOSS = 1, 6, 8, 9, 16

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
  c.waves = { { at = 0, groups = { { enemy = T.ordinaryEnemy(c), count = 1, every = 1,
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

  -- Intent: the Hunter sends the pet into the fight; it does not wait
  -- beside the hero for the enemies to reach it.
  { "a pet goes out to an enemy where it appears", function()
    local cases = {
      { at = 98, id = WOLF_BITE },
      { at = 98, card = C_GORILLA, id = GORILLA_SMASH },
    }
    for _, case in ipairs(cases) do
      local w = run()
      own(w, case.card or C_MARK)
      local e = park(w, SWARMER, 0, case.at)
      local n = #firings(w, 200, case.id)
      local what = case.card and "gorilla" or "wolf"
      check(n > 0, what .. " strikes a forager at " .. case.at)
      check(w.ent.alive[e], "which still stands")
    end
  end },

  -- Intent (the approved pet plan): a pet meets the wave out in the arena,
  -- taking an enemy still walking in before one that stands at the hero, and
  -- stays on it until it dies.
  { "a pet takes a walking enemy before one at the hero, and stays on it until it dies", function()
    local w = run()
    own(w, C_MARK)
    local wall = park(w, SWARMER, 0, 10)
    local far = World.spawnEnemy(w, SWARMER, 0)
    w.ent.hp[far], w.ent.maxHp[far] = 1000000, 1000000
    playTo(w, 30)
    local wolf
    for s = 1, w.ent.count do
      if w.ent.alive[s] and w.ent.role[s] == D.ROLE_PET then wolf = s end
    end
    eq(w.ent.tgtId[wolf], w.ent.id[far], "the walker, not the nearer standing enemy")
    local nearer = World.spawnEnemy(w, SWARMER, 0)
    w.ent.hp[nearer], w.ent.maxHp[nearer] = 1000000, 1000000
    w.ent.x[nearer], w.ent.y[nearer] = w.ent.x[wolf], w.ent.y[wolf]
    w.grid.stale = true
    playTo(w, 100)
    eq(w.ent.tgtId[wolf], w.ent.id[far], "still on it, past the next retarget")
    w.ent.hp[far] = 1
    playTo(w, 200)
    check(not w.ent.alive[far], "it falls")
    eq(w.ent.tgtId[wolf], w.ent.id[nearer], "then the next walker")
  end },

  -- Intent: the captain's answer that the enemy the wolf bites stops to
  -- fight it, so the fight stays away from the hero.
  { "an enemy the wolf bites stops out there to fight it", function()
    local w = run()
    own(w, C_MARK)
    local s = World.spawnEnemy(w, SWARMER, 0)
    w.ent.hp[s], w.ent.maxHp[s] = 1000000, 1000000
    local ent, tw = w.ent, w.towerSlot
    local function out() return math.sqrt((ent.x[s] - ent.x[tw]) ^ 2 + (ent.y[s] - ent.y[tw]) ^ 2) / SUB end
    local bitten
    playTo(w, 200, function(kind, a, b, x, y, v)
      if kind == "shot" and v == WOLF_BITE and b == ent.id[s] and not bitten then bitten = out() end
    end)
    check(bitten and bitten > 40, "bitten out in the arena: " .. tostring(bitten))
    playTo(w, 300)
    check(out() > 40, "and held there: " .. out())
  end },

  -- Intent: the hawk goes to the enemy it was sent at and fights it, also
  -- where a standing enemy is nearer the hero than a walking one.
  { "the hawk flies to the enemy its dive hits and fights it", function()
    local w = run()
    -- No wolf: it would hold the walker.
    own(w, C_LONE_WOLF)
    local far = World.spawnEnemy(w, SWARMER, 0)
    w.ent.hp[far], w.ent.maxHp[far] = 1000000, 1000000
    -- A few steps in from the spawn ring, past the dive's 70 of old.
    playTo(w, 5)
    local wall = park(w, SWARMER, 0, 10)
    own(w, C_HAWK)
    local dived, struck = nil, {}
    playTo(w, 100, function(kind, a, b, x, y, v)
      if kind == "shot" and v == HAWK_DIVE and not dived then dived = b end
      if kind == "shot" and v == HAWK_TALON then struck[b] = (struck[b] or 0) + 1 end
    end)
    eq(dived, w.ent.id[far], "the dive takes the walker at the arena's edge")
    check((struck[dived] or 0) > 0, "the hawk fights it")
    eq(struck[w.ent.id[wall]], nil, "and not the enemy at the hero")
  end },

  -- Intent: a hawk whose dive does not kill its enemy fights that enemy
  -- next, also where the hawk's own order would now take another.
  { "the hawk keeps the enemy its dive hit, also once that one stops walking", function()
    local w = run()
    own(w, C_LONE_WOLF)
    local near = World.spawnEnemy(w, SWARMER, 0, 40 * SUB)
    -- The other side of the tower, so the hawk never passes one on its way
    -- to the other.
    local far = World.spawnEnemy(w, SWARMER, #Sim.Int.UX / 2, 80 * SUB)
    for _, s in ipairs({ near, far }) do w.ent.hp[s], w.ent.maxHp[s] = 1000000, 1000000 end
    playTo(w, 5)
    own(w, C_HAWK)
    local dived, struck = nil, {}
    playTo(w, 100, function(kind, a, b, x, y, v)
      if kind == "shot" and v == HAWK_DIVE and not dived then
        dived = b
        -- It reaches its stop on the tick of the dive: the other one is
        -- now the only walker.
        w.ent.dist[near], w.ent.speed[near] = 0, 0
      end
      if kind == "shot" and v == HAWK_TALON then struck[b] = true end
    end)
    eq(dived, w.ent.id[near], "the dive takes the nearer walker")
    check(struck[dived], "the hawk fights it")
    eq(struck[w.ent.id[far]], nil, "and not the enemy still walking in")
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

  { "Multi-Shot, the kit's, hits the 3 nearest within 70 every 6 s; Aimed Shot keeps a cooldown of its own", function()
    local w = run()
    own(w, C_MARK)
    local near = { park(w, SWARMER, 0, 12), park(w, SWARMER, 10, 12), park(w, SWARMER, -10, 12) }
    local far = { park(w, SWARMER, 0, 40), park(w, SWARMER, 0, 65) }
    local ids = {}
    for _, s in ipairs(near) do ids[w.ent.id[s]] = "near" end
    for _, s in ipairs(far) do ids[w.ent.id[s]] = "far" end
    local multi, hit, cur = {}, { near = 0, far = 0 }, nil
    playTo(w, 400, function(kind, a, b, x, y, v, t)
      if kind == "shot" or kind == "interrupt" then cur = v elseif kind == "area" then cur = b end
      if kind == "area" and b == MULTI then multi[#multi + 1] = t end
      if kind == "hit" and cur == MULTI and ids[b] then hit[ids[b]] = hit[ids[b]] + 1 end
    end)
    check(#multi >= 3, "Multi-Shots: " .. #multi)
    for k = 2, #multi do eq(multi[k] - multi[k - 1], 120, "Multi-Shot " .. k .. " six seconds after the one before") end
    eq(hit.near, 3 * #multi, "each Multi-Shot hits the 3 nearest")
    eq(hit.far, 0, "and none farther")
    -- With Aimed Shot owned, both fire on cooldowns of their own.
    own(w, C_AIMED)
    local m, a = 0, 0
    playTo(w, 1000, function(kind, _, b, x, y, v)
      if kind == "area" and b == MULTI then m = m + 1 end
      if kind == "shot" and v == AIMED then a = a + 1 end
    end)
    check(m >= 4 and a >= 4, ("Multi-Shot %d and Aimed Shot %d in 30 s"):format(m, a))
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
    -- A rank-1 bite of 33% of 36, and that bite with Kill Command's +150%.
    local plain, boosted = 11, 27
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

  { "Explosive Trap is thrown under the nearest enemy that stands, a boss at the wall first; one waits", function()
    for _, id in ipairs({ EXPLOSIVE, IMMOLATION, FREEZING }) do
      eq(row("abilities", id).wardCap, nil, "trap " .. id .. ": one waits at a time")
    end
    local w = run()
    own(w, C_EXPLOSIVE)
    local boss = park(w, BOSS, 0, 14)
    park(w, SWARMER, 0, 45)
    local drops, bursts, onBoss = 0, 0, 0
    local id = w.ent.id[boss]
    local cur
    playTo(w, 400, function(kind, a, b, x, y, v, t)
      if kind == "spawn" and b == K_EXPLOSIVE then
        drops = drops + 1
        local dx, dy = x / SUB, y / SUB - 14
        check(dx * dx + dy * dy <= 16, "the trap lies under the boss at the wall, not the forager farther out")
      end
      if kind == "shot" or kind == "area" then cur = kind == "area" and b or v end
      if kind == "area" and b == EXPLO_BURST then bursts = bursts + 1 end
      if kind == "hit" and cur == EXPLO_BURST and b == id then onBoss = onBoss + 1 end
    end)
    check(drops >= 2, "traps thrown: " .. drops)
    eq(bursts, drops, "each trap bursts")
    eq(onBoss, drops, "each burst hits the boss")
  end },

  { "a trap is thrown where a walking enemy will be in 1 s", function()
    local w = run()
    -- No wolf: it would hold the swarmer out of the trap's reach.
    own(w, C_LONE_WOLF)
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
    -- Foragers that walk to the wall and strike it there.
    for k = 1, 8 do
      local s = World.spawnEnemy(w, SWARMER, k)
      w.ent.hp[s], w.ent.maxHp[s] = 1000000, 1000000
    end
    local dodges, bites = 0, 0
    playTo(w, 3000, function(kind, a, b, x, y, v)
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
    park(w, SWARMER, 0, 45)
    park(w, SWARMER, 30, 40)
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
    eq(tower.armor, 40, "the mail tower's Armor")
    eq(table.concat(tower.abilities, " "), AUTO_SHOT .. " " .. SCATTER .. " " .. MULTI,
      "the kit: Auto Shot first, Scatter Shot, Multi-Shot")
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
      { P_WOLF, 300, 384, 100, 10000 }, { P_BOAR, 330, 448, 100, 15000 }, { P_GORILLA, 400, 352, 100, 12500 },
      { P_SERPENT, 260, 384, 100, 5000 }, { P_HOUND, 360, 384, 100, 10000 },
    }
    for _, b in ipairs(beasts) do
      local p = row("pets", b[1])
      eq(p.hp, b[2], "pet " .. b[1] .. " health")
      eq(p.speed, b[3], "pet " .. b[1] .. " speed")
      eq(p.leash, b[4], "pet " .. b[1] .. " leash")
      eq(p.armorBp, b[5], "pet " .. b[1] .. " Armor share")
      eq(p.reach, 3, "pet " .. b[1] .. " reach")
      eq(p.stay, 1, "pet " .. b[1] .. " stays on its enemy")
      local walk = 1
      if b[1] ~= P_WOLF then
        eq(p.sel[1].filter .. " " .. p.sel[1].param, D.F_MARK .. " " .. D.MARK_CASTER,
          "a drafted beast hunts the casters first")
        walk = 2
      end
      eq(p.sel[walk].filter .. " " .. p.sel[walk].param, D.F_MARK .. " " .. D.MARK_WALKING, "then the walkers")
      eq(p.sel[walk + 1].filter .. " " .. p.sel[walk + 1].score, D.F_ANY .. " " .. D.S_NEAREST,
        "then the enemy nearest to it")
    end
    eq(row("abilities", WOLF_BITE).tauntTicks, 40, "the wolf holds what it bites")
    eq(row("abilities", BOAR_GORE).power, 5800, "the boar's gore 58%")
    eq(row("abilities", BOAR_GORE).tauntTicks, 40, "and its hold")
    eq(row("abilities", GORILLA_SMASH).power, 4100, "the gorilla's smash 41%")
    eq(row("abilities", HOUND_BITE).power, 4100, "the hound's bite 41%")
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
    -- The hawks: one at a time, never struck, anywhere in the arena.
    eq(row("abilities", SUMMON_HAWK).petCap, 1, "one hawk")
    eq(row("pets", P_HAWK).leash, 100, "as far as enemies appear")
    eq(row("pets", P_HAWK).hp, 1, "a hawk")
    eq(row("pets", P_HAWK).speed, 1800, "flies faster than any beast runs")
    eq(row("pets", P_WRATH_HAWK).speed, row("pets", P_HAWK).speed, "Bestial Wrath's hawks as fast")
    eq(row("pets", P_WRATH_HAWK).life, row("buffs", WRATH_BUFF).duration, "and they stay while Bestial Wrath lasts")
    local sel = row("abilities", HAWK_DIVE).sel
    eq(row("pets", P_HAWK).sel, sel, "the hawk takes the dive's order")
    eq(row("pets", P_WRATH_HAWK).sel, sel, "and so do Bestial Wrath's")
    eq(sel[1].filter .. " " .. sel[1].param, D.F_MARK .. " " .. HUNT, "the marked enemy first")
    eq(sel[2].param, D.MARK_WALKING, "then the walkers")
    eq(row("abilities", HAWK_DIVE).range, row("pets", P_HAWK).leash - 1, "the dive reaches all but the spawn ring")
    eq(row("abilities", HAWK_TALON).power, 2700, "talons 27%")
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
    eq(multi.cap, 3, "Multi-Shot hits 3")
    eq(multi.radius, 70, "within 70")
    eq(multi.minTargets, nil, "whatever stands in reach")
    eq(multi.orElse, nil, "on a cooldown of its own")
    eq(row("cards", C_MULTI).kit, 1, "the kit's card")
    eq(row("cards", C_MULTI).family, nil, "of no family")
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
    eq(#explosive.sel, 2, "Explosive Trap: an enemy that stands, else a walker")
    eq(explosive.sel[1].filter .. " " .. explosive.sel[1].param, D.F_NOMARK .. " " .. D.MARK_WALKING,
      "under the nearest enemy that stands first")
    eq(explosive.sel[2].filter .. " " .. explosive.sel[2].param, D.F_MARK .. " " .. D.MARK_WALKING,
      "else ahead of the nearest walker")
    eq(row("abilities", FREEZING).sel[3].score, D.S_HPMAX, "Freezing Trap's last stage: the toughest")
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
      eq(math.floor(row("abilities", id).tags / MELEE) % 2, 1, id .. " is a melee hit")
      eq(row("abilities", id).range, 20, id .. " at the wall")
    end
    eq(row("abilities", STRIDER).sel[1].score, D.S_HPMAX, "Strider Kick at the toughest")
    eq(row("abilities", LACERATE).sel[1].filter, D.F_LACKS, "Lacerate on an enemy that lacks it")
    eq(row("counters", MONGOOSE_C).decay, 200, "Mongoose charges kept 10 s")
    eq(row("cards", C_MONGOOSE).triggers[1].on, D.ON_DODGE, "a dodge gives a charge")
    eq(row("cards", C_ENTRAPMENT).triggers[1].tag, TRAP, "Entrapment hears every trap")
    eq(row("cards", C_ENTRAPMENT).needs, FIRETRAP, "offered with a fire trap: a Freezing Trap deals no hit")
    eq(row("cards", C_LACERATING).needs, BITE_T, "Lacerating Strikes offered with Raptor Strike or Mongoose Bite")
    for _, a in ipairs(ns.Content.sets.HUNTER.abilities) do
      local hasBite = math.floor((a.tags or 0) / BITE_T) % 2 == 1
      eq(hasBite, a.id == RAPTOR or a.id == MONGOOSE, a.id .. ": the strikes Lacerating Strikes hears")
    end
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
    eq(row("tree", 4).mods[1].tag, BEAST, "Bestial Swiftness: the beast's speed")
    eq(row("tree", 4).mods[2].tag, BEAST, "and the beast's damage, not the hawks'")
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

  { "a drafted beast hunts a caster before a nearer forager; the wolf takes the nearer", function()
    for _, case in ipairs({ { id = WOLF_BITE, caster = false }, { card = C_GORILLA, id = GORILLA_SMASH, caster = true } }) do
      local w = run()
      own(w, case.card or C_MARK)
      local forager = park(w, SWARMER, 0, 24)
      local caster = park(w, CASTER, 20, 20)
      local first
      playTo(w, 400, function(kind, a, b, x, y, v)
        if kind == "shot" and v == case.id and not first then first = b end
      end)
      check(first, "ability " .. case.id .. " struck")
      eq(first == w.ent.id[caster], case.caster, "ability " .. case.id .. " first on the caster")
      check(first == w.ent.id[caster] or first == w.ent.id[forager], "on one of the two")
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

  { "Freezing Trap freezes a caster mid-cast; Auto Shot spares it while frozen", function()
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
    local forager = park(w, SWARMER, 0, 45)
    local roots, throws = 0, {}
    playTo(w, 500, function(kind, a, b, x, y, v, t)
      if kind == "control" and b == 2 then roots = roots + 1 end
      if kind == "shot" and v == EXPLOSIVE then throws[#throws + 1] = t end
    end)
    check(#throws >= 3, "throws: " .. #throws)
    for k = 2, #throws do eq(throws[k] - throws[k - 1], 96, "one throw every 96 ticks") end
    check(roots >= 1, "the trap's victim is rooted")
    check(w.ent.alive[forager], "the forager stands")
  end },

  { "Entrapment roots the enemy that sets off an Immolation Trap, for 5 s", function()
    local w = run()
    own(w, C_IMMOLATION)
    own(w, C_ENTRAPMENT)
    local forager = park(w, SWARMER, 0, 45)
    local id = w.ent.id[forager]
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
    check(burns >= 2, "the forager burns: " .. burns)
    eq(roots, burns, "a root with each trap")
    eq(rootLen, row("abilities", ENTRAP_ROOT).rootTicks, "for 5 s")
  end },

  { "Strider Kick knocks back the toughest enemy at the wall", function()
    local w = run({ 11, 12 }, 11)
    own(w, C_STRIDER)
    park(w, SWARMER, 6, 13)
    local horror = park(w, HORROR, 0, 14, 2000000)
    local knocks = {}
    playTo(w, 250, function(kind, a, b, x, y, v)
      if kind == "knock" then knocks[#knocks + 1] = { a, v } end
    end)
    check(#knocks >= 1, "a kick")
    eq(knocks[1][1], w.ent.id[horror], "the toughest")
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

  { "Arcane Shot ignores Armor: it hits a Stitched Horror as hard as a forager", function()
    local dealt = {}
    for _, e in ipairs({ SWARMER, HORROR }) do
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
    local s = park(w, HORROR, 0, 24)
    local taunts = 0
    playTo(w, 300, function(kind, a, b)
      if kind == "taunt" and a == w.ent.id[s] then taunts = taunts + 1 end
    end)
    check(taunts >= 1, "the Horror is taunted")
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
      CARD_883 = "1 wolf: holds foes, " .. pct(ab(WOLF_BITE).power) .. "% bites",
      CARD_1293241 = "1 hawk every " .. sec(ab(SUMMON_HAWK).cd) .. " s: " .. pct(ab(HAWK_DIVE).power) .. "% dive, fights",
      CARD_409379 = "+" .. pct(kc.mods[1].value) .. "% on " .. n(kc.charges) .. " beast hits, every "
        .. sec(ab(KILL_COMMAND).cd) .. " s",
      CARD_19577 = sec(ab(INTIMIDATION).stunTicks) .. " s stun, "
        .. (ab(INTIMIDATION).critBp == BP and "sure crit" or "?") .. ", every " .. sec(ab(INTIMIDATION).cd) .. " s",
      CARD_27685 = "1 boar: holds foes, " .. sec(ab(BOAR_CHARGE).stunTicks) .. " s stun charge",
      CARD_1264455 = "1 gorilla: holds foes, " .. pct(ab(GORILLA_STOMP).power) .. "% stomp",
      CARD_25012 = "1 serpent: " .. pct(ab(SERPENT_BREATH).power) .. "% breath, range " .. n(ab(SERPENT_BREATH).range),
      CARD_444681 = "1 hound: holds, Lava Breath on " .. n(ab(LAVA_BREATH).jumps),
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
        .. "% haste, " .. sec(bf(FRENZY_BUFF).duration) .. " s",
      CARD_19434 = pct(ab(AIMED).power) .. "% to the marked or toughest foe",
      CARD_2643 = pct(ab(MULTI).power) .. "% on " .. n(ab(MULTI).cap) .. " foes, every " .. sec(ab(MULTI).cd) .. " s",
      CARD_3044 = pct(ab(ARCANE).power) .. "% " .. school(ab(ARCANE)) .. " through Armor, every " .. sec(ab(ARCANE).cd)
        .. " s",
      CARD_1978 = total(st(SERPENT_DOT)) .. "% " .. school(st(SERPENT_DOT)) .. " over "
        .. sec(st(SERPENT_DOT).duration) .. " s, every "
        .. sec(ab(SERPENT_STING).cd) .. " s",
      CARD_1130 = "+" .. pct(st(MARK).takenBp) .. "% damage taken by toughest foe",
      CARD_5116 = pct(ab(3058).slowBp) .. "% slow for " .. sec(ab(3058).slowTicks) .. " s, every " .. sec(ab(3058).cd)
        .. " s",
      CARD_1510 = n(pulses) .. " pulses of " .. pct(ab(VOLLEY_PULSE).power) .. "% " .. school(ab(VOLLEY_PULSE))
        .. ", every "
        .. sec(ab(VOLLEY).cd) .. " s",
      CARD_13165 = "+" .. pct(ward(3607).mods[1].value) .. "% ranged damage",
      CARD_19485 = "+" .. pct(mod(19485)) .. "% ranged crit damage",
      CARD_415405 = "+" .. pct(bf(RK_BUFF).mods[1].value) .. "% on the next shot after a kill",
      CARD_19461 = "+" .. pct(barrage[1].value) .. "% Aimed, Multi, Volley; +" .. n(barrage[2].value) .. " target",
      CARD_19498 = "+" .. n(eye[1].value) .. " range for the ranged attacks",
      CARD_415370 = "+" .. pct(ward(3606).mods[1].value) .. "% damage, no pet",
      CARD_1310687 = pct(ab(SNIPER).power) .. "% at the farthest, every " .. sec(ab(SNIPER).cd) .. " s",
      CARD_13813 = pct(ab(EXPLO_BURST).power) .. "% " .. school(ab(EXPLO_BURST)) .. " plus "
        .. total(st(EXPLO_BURN)) .. "% burn, every "
        .. sec(ab(EXPLOSIVE).cd) .. " s",
      CARD_13795 = pct(ab(IMMO_HIT).power + st(IMMO_DOT).power * st(IMMO_DOT).duration / st(IMMO_DOT).period) .. "% "
        .. school(st(IMMO_DOT)) .. " over " .. sec(st(IMMO_DOT).duration) .. " s, every "
        .. sec(ab(IMMOLATION).cd) .. " s",
      CARD_1499 = sec(ab(FREEZE).stunTicks) .. " s " .. (ab(FREEZE).breakable == 1 and "breakable " or "")
        .. "freeze, every " .. sec(ab(FREEZING).cd) .. " s",
      CARD_2973 = pct(ab(RAPTOR).power) .. "% within " .. n(ab(RAPTOR).range) .. ", every " .. sec(ab(RAPTOR).cd) .. " s",
      CARD_24118 = total(st(LACERATE_DOT)) .. "% bleed over " .. sec(st(LACERATE_DOT).duration) .. " s, every "
        .. sec(ab(LACERATE).cd) .. " s",
      CARD_1495 = "+" .. pct(mod(C_MONGOOSE)) .. "% dodge; " .. pct(ab(MONGOOSE).power) .. "% bite per dodge",
      CARD_13163 = "+" .. pct(ward(3608).mods[1].value) .. "% dodge",
      CARD_19184 = sec(ab(3070).rootTicks) .. " s root on every fire trap hit",
      CARD_19239 = "+" .. pct(clever[1].value) .. "% fire trap damage and frost time",
      CARD_1310496 = "-" .. cut(mod(1310496)) .. "% trap cooldowns",
      CARD_1317257 = pct(ab(STRIDER).power) .. "% to the toughest, knock back " .. n(ab(STRIDER).knock),
      CARD_1310533 = "+" .. pct(card(1310533).triggers[1].b) .. "% bleed on Raptor, Mongoose hits",
      NODE_HUNTER_1_FACE = "Ultimate: for " .. sec(wrath.duration) .. " s, pets and hawks deal "
        .. pct(wrath.mods[1].value) .. "% more and act " .. pct(wrath.mods[2].value)
        .. "% faster (bosses: a quarter of both), the beast cannot die, and " .. n(ab(WRATH_HAWKS).count) .. " more hawks dive in.",
      NODE_HUNTER_2_FACE = "The draft can offer Frenzy: " .. pct(card(19621).triggers[1].chance)
        .. "% of the beast's crits quicken it by "
        .. pct(bf(FRENZY_BUFF).mods[1].value) .. "% for " .. sec(bf(FRENZY_BUFF).duration) .. " s.",
      NODE_HUNTER_3_FACE = "The draft can offer the Core Hound: a beast whose Lava Breath burns "
        .. n(ab(LAVA_BREATH).jumps) .. " enemies and slows their casts.",
      NODE_HUNTER_7_FACE = "The draft can offer Lone Wolf: no pet, and " .. pct(ward(3606).mods[1].value)
        .. "% more damage for everything else.",
      NODE_HUNTER_4_FACE = "The beast runs " .. pct(node(4).mods[1].value) .. "% faster and deals "
        .. pct(node(4).mods[2].value) .. "% more.",
      NODE_HUNTER_5_FACE = "Bestial Wrath lasts " .. sec1(wrath.duration * node(5).mods[1].value / BP)
        .. " s longer, its hawks stay as long, and " .. n(ab(WRATH_HAWKS).count) .. " more hawks dive in.",
      NODE_HUNTER_6_FACE = "Ultimate: for " .. sec(rf.duration) .. " s, Auto Shot and the shots fire "
        .. n((BP + rf.mods[1].value) / BP) .. " times as fast (bosses: a quarter of the gain).",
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
    -- The notes that carry numbers, and the gates the notes name. Lua 5.1
    -- allows a function 60 upvalues, so the boar's and the gorilla's plain
    -- attacks are read by number here.
    local gore, smash, lava = ab(3023), ab(3026), st(ab(LAVA_BREATH).status)
    local sniped = bf(card(1310687).triggers[1].a)
    local notes = {
      CARD_1293241_NOTE = "It flies to its enemy and fights " .. sec(pet(P_HAWK).life) .. " s",
      CARD_19434_NOTE = "A " .. sec1(ab(AIMED).busy) .. " s cast, every " .. sec(ab(AIMED).cd) .. " s",
      CARD_2643_NOTE = "The " .. n(ab(MULTI).cap) .. " nearest within " .. n(ab(MULTI).radius),
      CARD_1495_NOTE = n(ctr(MONGOOSE_C).cap) .. " charges at most, kept " .. sec(ctr(MONGOOSE_C).decay) .. " s",
      CARD_1223755_NOTE = "Offered while a beast holds the slot",
      CARD_19184_NOTE = "Offered with a fire trap",
      CARD_1310533_NOTE = "Offered with Raptor or Mongoose",
      CARD_27685_NOTE = pct(gore.power * 20 / gore.cd) .. "% a second; a " .. pct(ab(BOAR_CHARGE).power)
        .. "% charge per " .. sec(ab(BOAR_CHARGE).cd) .. " s",
      CARD_1264455_NOTE = pct(smash.power * 20 / smash.cd) .. "% a second; a stomp per "
        .. sec(ab(GORILLA_STOMP).cd) .. " s",
      CARD_25012_NOTE = "Every " .. sec1(ab(SERPENT_BREATH).cd) .. " s; it holds no foe",
      CARD_444681_NOTE = pct(ab(LAVA_BREATH).power) .. "% + " .. total(lava) .. "% burn "
        .. sec(lava.duration) .. " s, casts " .. pct(lava.castSlowBp) .. "% slower",
      CARD_415405_NOTE = "Or a death under Serpent Sting",
      CARD_19461_NOTE = "The extra target is Multi-Shot's",
      CARD_1310687_NOTE = sec(ab(SNIPER).busy) .. " s cast, then +" .. n(sniped.mods[1].value) .. " range on "
        .. n(sniped.charges) .. " shots",
      CARD_1317257_NOTE = "Every " .. sec(ab(STRIDER).cd) .. " s, within " .. n(ab(STRIDER).range),
    }
    eq(card(1223755).needs, BEAST, "Focused Fire is offered while a beast holds the slot")
    local keys = T.localeKeys()
    for _, k in ipairs(T.sortedKeysAny(faces)) do
      local key = k:match("^CARD_") and k .. "_FACE" or k
      eq(keys[key] and keys[key].text, faces[k], key)
    end
    for _, k in ipairs(T.sortedKeysAny(notes)) do eq(keys[k] and keys[k].text, notes[k], k) end
  end },

  { "Auto Shot is every family's base attack: the nearest within 70, and with nothing in reach the tower waits", function()
    eq(row("abilities", AUTO_SHOT).range, 70, "Auto Shot reaches 70")
    for _, starter in ipairs({ C_HAWK, C_AIMED, C_EXPLOSIVE }) do
      local w = run()
      own(w, starter)
      park(w, SWARMER, 0, 76)
      local n = 0
      local function count(kind, a, b, x, y, v) if kind == "shot" and v == AUTO_SHOT then n = n + 1 end end
      playTo(w, 200, count)
      eq(n, 0, starter .. ": no Auto Shot with nothing within 70")
      park(w, SWARMER, 0, 64)
      playTo(w, 400, count)
      check(n >= 10, starter .. ": Auto Shots at an enemy at 64: " .. n)
    end
  end },

  { "every MELEE-tagged attack reaches 28 or less", function()
    local melee = 0
    for _, a in ipairs(ns.Content.sets.HUNTER.abilities) do
      if (a.tags or 0) % (2 * MELEE) >= MELEE then
        melee = melee + 1
        local reach = a.act == D.ACT_AREA and a.radius or a.range
        check(reach and reach <= 28, a.id .. ": MELEE reaches " .. tostring(reach))
      end
    end
    eq(melee, 4, "Raptor Strike, Mongoose Bite, Lacerate and Strider Kick")
  end },

  { "Scatter Shot reaches every cast the roster starts on its way in", function()
    local sc, n = row("abilities", SCATTER), 0
    for _, e in ipairs(ns.Content.sets.HUNTER.enemies) do
      if e.castFrom then
        n = n + 1
        check(e.castFrom <= sc.range, "kind " .. e.kind .. " casts from " .. e.castFrom)
      end
    end
    check(n >= 3, "enemies that cast on the way in: " .. n)
  end },

  { "Entrapment is offered with a fire trap, not with Freezing Trap alone; Lacerating Strikes with Raptor Strike or Mongoose Bite", function()
    local w = run({ 11, 12, 13 }, 11)
    check(not valid(w, C_ENTRAPMENT), "no trap, no Entrapment")
    own(w, C_FREEZING)
    check(not valid(w, C_ENTRAPMENT), "not with Freezing Trap alone")
    own(w, C_IMMOLATION)
    check(valid(w, C_ENTRAPMENT), "with Immolation Trap")
    check(not valid(w, C_LACERATING), "no strike, no Lacerating Strikes")
    own(w, 24118)
    own(w, C_STRIDER)
    check(not valid(w, C_LACERATING), "not with Lacerate and Strider Kick")
    own(w, C_RAPTOR)
    check(valid(w, C_LACERATING), "with Raptor Strike")
    w = run({ 11, 12, 13 }, 11)
    own(w, C_MONGOOSE)
    check(valid(w, C_LACERATING), "with Mongoose Bite")
    own(w, C_EXPLOSIVE)
    check(valid(w, C_ENTRAPMENT), "with Explosive Trap")
  end },

  -- Freezing Trap and Intimidation look for a caster first and fall back
  -- on other enemies, which most of their uses are: the faces promise no
  -- caster, and the notes name the fallback the selectors have.
  { "Freezing Trap and Intimidation take a caster first and fall back, as their notes say", function()
    local keys = T.localeKeys()
    local freezing, intim = row("abilities", FREEZING), row("abilities", INTIMIDATION)
    local sel = freezing.sel
    eq(#sel, 3, "Freezing Trap: a caster, then two fallbacks")
    eq(sel[1].filter .. " " .. sel[1].param, D.F_MARK .. " " .. D.MARK_CASTING, "Freezing Trap: a casting enemy first")
    eq(sel[2].filter .. " " .. sel[2].param .. " " .. sel[2].score, D.F_MARK .. " " .. D.MARK_WALKING .. " "
      .. D.S_HPMAX, "else the toughest walking enemy")
    eq(sel[3].filter .. " " .. sel[3].score, D.F_ANY .. " " .. D.S_HPMAX, "else the toughest")
    eq(keys.CARD_1499_NOTE.text, "A caster first, else the toughest", "Freezing Trap's note")
    eq(intim.act, D.ACT_INTERRUPT, "Intimidation stops a cast")
    eq(intim.orElse, INTIM_BITE, "else the beast bites its own foe")
    eq(row("abilities", INTIM_BITE).sel[1].score, D.S_NEAREST, "the foe nearest to the beast")
    eq(keys.CARD_19577_NOTE.text, "A caster first, else the beast's foe", "Intimidation's note")
    for _, k in ipairs({ "CARD_1499_FACE", "CARD_19577_FACE" }) do
      check(not keys[k].text:find("caster", 1, true), k .. " promises no caster: " .. keys[k].text)
    end
  end },

  -- Barrage's face names Aimed Shot, Multi-Shot and Volley: each takes
  -- +15% a pick, and Multi-Shot one more target.
  { "Barrage raises Aimed Shot, Multi-Shot and Volley by 15%, and Multi-Shot by one target", function()
    local function measure(barrage)
      local w = run()
      own(w, C_AIMED)
      own(w, C_VOLLEY)
      if barrage then own(w, 19461) end
      local ids = {}
      for _, at in ipairs({ { 0, 12 }, { 4, 12 }, { -4, 12 }, { 2, 15 }, { -2, 15 } }) do
        ids[w.ent.id[park(w, SWARMER, at[1], at[2])]] = true
      end
      local cur, first, multiHits, multis = nil, {}, 0, 0
      playTo(w, 700, function(kind, a, b, x, y, v)
        if kind == "shot" or kind == "interrupt" or kind == "arc" then cur = v elseif kind == "area" then cur = b end
        if kind == "area" and b == MULTI then multis = multis + 1 end
        if kind == "hit" and ids[b] then
          check(v % 2 == 0, "a plain hit, no crit")
          if cur == MULTI then multiHits = multiHits + 1 end
          if cur and not first[cur] then first[cur] = (v - v % 2) / 2 end
        end
      end)
      check(multis >= 3, "Multi-Shots: " .. multis)
      return first, multiHits / multis
    end
    local base, baseN = measure(false)
    local raised, raisedN = measure(true)
    local card = row("cards", 19461)
    eq(card.mods[1].value .. " " .. card.mods[2].value, "1500 1", "Barrage: +15% and one target a pick")
    for _, id in ipairs({ AIMED, MULTI, VOLLEY_PULSE }) do
      check(base[id] and raised[id], "ability " .. id .. " hits")
      eq(raised[id], math.floor(base[id] * 115 / 100), "ability " .. id .. ": +15% with Barrage")
    end
    eq(baseN, row("abilities", MULTI).cap, "Multi-Shot's targets without Barrage")
    eq(raisedN, row("abilities", MULTI).cap + 1, "and one more with it")
  end },

  -- Multi-Shot clears the ring for every family, and the Explosive burst
  -- for Survival: each kills a wave-1 forager (32 health) and a wave-1
  -- skeleton (38 health, Armor 25) in one rank-1 hit. A sturdy enemy at
  -- 10 holds Auto Shot and the wolf; the body stands at 15 beside it.
  -- The page states the hits.
  { "Multi-Shot and the Explosive burst kill a wave-1 forager and a wave-1 skeleton in one rank-1 hit", function()
    local R = ns.Content.roster
    local c = ns.Content.sets.HUNTER
    eq(c.enemies[SWARMER].kind .. " " .. c.enemies[SKELETON].kind, R.kinds.FORAGER .. " " .. R.kinds.SKELETON,
      "the forager's and the skeleton's indices")
    local said = { [MULTI] = {}, [EXPLO_BURST] = {} }
    local armorK
    for _, e in ipairs({ SWARMER, SKELETON }) do
      local w = run()
      own(w, C_MARK)
      armorK = w.spec.armorK
      park(w, SWARMER, 0, 10)
      local s = World.spawnEnemy(w, e, 2, 15 * SUB, R.waves[1].scale)
      w.ent.speed[s] = 0
      w.grid.stale = true
      local sid, hp, armor = w.ent.id[s], w.ent.maxHp[s], w.ent.armor[s]
      eq(hp .. " " .. armor, e == SWARMER and "28 0" or "34 25", "the body's health and Armor")
      local cur, hits = nil, 0
      playTo(w, 200, function(kind, a, b, x, y, v)
        if kind == "shot" or kind == "interrupt" then cur = v elseif kind == "area" then cur = b end
        if kind == "hit" and b == sid then
          hits = hits + 1
          eq(cur, MULTI, "Multi-Shot strikes the body first")
          check(v % 2 == 0, "a plain hit, no crit")
          said[MULTI][e] = math.floor(v / 2)
        end
      end)
      eq(hits, 1, "one hit on " .. e)
      check(not w.ent.alive[s] or w.ent.id[s] ~= sid, e .. " falls")
      -- The burst: a rank-1 hit of its power, through the same Armor.
      local raw = math.floor(c.unit * row("abilities", EXPLO_BURST).power / BP)
      eq(Sim.Effect.reduce(math.floor(c.unit * row("abilities", MULTI).power / BP), armor, armorK), said[MULTI][e],
        "Multi-Shot's hit is its rank-1 power through the Armor")
      said[EXPLO_BURST][e] = Sim.Effect.reduce(raw, armor, armorK)
      check(said[EXPLO_BURST][e] >= hp, e .. ": the burst kills it")
    end
    check(row("abilities", EXPLO_BURST).radius >= 5, "the burst reaches the body beside its target")
    -- The margins, each rank-1 hit less the body's health: a change of a
    -- power, an Armor or the wave scale moves them here, by name. The
    -- skeleton's margin under Multi-Shot is 0: one point less and the ring
    -- clear leaves it standing.
    local margins = ("Multi-Shot %d %d, the burst %d %d"):format(said[MULTI][SWARMER] - 32,
      said[MULTI][SKELETON] - 38, said[EXPLO_BURST][SWARMER] - 32, said[EXPLO_BURST][SKELETON] - 38)
    eq(margins, "Multi-Shot 16 0, the burst 22 5", "the rank-1 margins over a forager and a skeleton")
    local page = T.readFile(T.root .. "/docs/classes/hunter.md"):gsub("%s+", " ")
    local phrase = ("Multi-Shot deals %d (%d through the skeleton's Armor), the Explosive burst %d (%d)"):format(
      said[MULTI][SWARMER], said[MULTI][SKELETON], said[EXPLO_BURST][SWARMER], said[EXPLO_BURST][SKELETON])
    check(page:find(phrase, 1, true), "hunter.md does not say: " .. phrase)
  end },

  -- The feel gates fail only when a run misses a limit, so a loosened
  -- limit passes them: this test holds each family's limits as the
  -- option writes them and as the gates read them over the role's
  -- defaults.
  { "the feel option holds every family's role and limits: ranged, far deaths 14%, 8% and 15%", function()
    local feel = T.classFile("HUNTER").options.feel
    local function limits(t)
      local parts = {}
      for _, k in ipairs(T.sortedKeysAny(t)) do
        if k ~= "role" then parts[#parts + 1] = k .. "=" .. tostring(t[k]) end
      end
      return table.concat(parts, " ")
    end
    local written = {}
    for _, f in ipairs(T.sortedKeysAny(feel)) do
      written[#written + 1] = tostring(f) .. " " .. tostring(feel[f].role) .. " " .. limits(feel[f])
    end
    eq(table.concat(written, "; "), "1 ranged farDeaths=14; 2 ranged farDeaths=8; 3 ranged farDeaths=15",
      "the option as written")
    local read = {}
    for _, g in ipairs(T.Feel.gates({ feel = feel })) do
      read[#read + 1] = g.family .. " " .. g.role .. " " .. limits(g.limits)
    end
    eq(table.concat(read, "; "), "1 ranged aliveMax=250 farDeaths=14; 2 ranged aliveMax=250 farDeaths=8; "
      .. "3 ranged aliveMax=250 farDeaths=15", "the limits the gates read")
  end },

  -- docs/classes/hunter.md states numbers that the card strings leave out;
  -- these tests read each one from the data. A number in a measure (the
  -- Balance numbers block, a probe) is a measure of runs, not data.
  { "docs/classes/hunter.md states the kit, the slots, the ultimates and the tree as the data has them", function()
    local c = ns.Content.sets.HUNTER
    local page = T.readFile(T.root .. "/docs/classes/hunter.md"):gsub("%s+", " ")
    local function num(v)
      local s = ("%.2f"):format(v):gsub("0+$", ""):gsub("%.$", "")
      return s
    end
    local function pct(bp) return num(bp / 100) end
    local function sec(t) return num(t / 20) end
    local function ab(id) return row("abilities", id) end
    local function node(id) return row("tree", id) end
    local WORD = { "one", "two", "three", "four", "five", "six" }
    local auto, scatter, multi = ab(AUTO_SHOT), ab(SCATTER), ab(MULTI)
    local frost, slick = ab(c.tower.placeable), ab(FROST_SLICK)
    local frostWard = row("wards", frost.ward)
    local wolf, bite, call = row("pets", P_WOLF), ab(WOLF_BITE), ab(CALL_WOLF)
    local slot = row("wards", W_WOLF)
    local wrath, rf = row("buffs", WRATH_BUFF), row("buffs", RF_BUFF)
    local from, to = 1000, 0
    for _, e in ipairs(c.enemies) do
      if e.castFrom then from, to = math.min(from, e.castFrom), math.max(to, e.castFrom) end
    end
    local root
    for _, nd in ipairs(c.tree) do if nd.placeable == 1 then root = nd.id end end
    local feel = T.classFile("HUNTER").options.feel
    local spec = Sim.compile(c)
    for a = 1, #spec.abilities do eq(spec.abilities[a].rankBp, 3500, "ability " .. spec.abilities[a].id .. "'s rank step") end
    eq(c.tower.abilities[1] .. " " .. c.tower.abilities[3], AUTO_SHOT .. " " .. MULTI, "the kit's base attack and ring clear")
    eq(row("cards", C_CALL_PET).maxRank, 2, "the wolf stops at rank II")
    -- A drafted beast's top rank: its card's, the same for every beast.
    local ROMAN = { "I", "II", "III", "IV", "V", "VI" }
    local beastTop
    for _, id in ipairs({ C_BOAR, C_GORILLA, C_SERPENT, C_HOUND }) do
      local top = spec.cards[spec.cardIndex[id]].maxRank
      beastTop = beastTop or top
      eq(top, beastTop, "beast card " .. id .. "'s top rank")
    end
    local phrases = {
      "the wolf stops at rank " .. ROMAN[row("cards", C_CALL_PET).maxRank] .. ", a drafted beast grows to "
        .. ROMAN[beastTop] .. ".",
      "Unit " .. c.unit .. "; a rank-1 Auto Shot deals " .. pct(auto.power) .. "% of it ("
        .. math.floor(c.unit * auto.power / BP) .. "). Tower " .. c.tower.hp .. " health, Armor " .. c.tower.armor
        .. " (mail), " .. WORD[c.tower.spellSlots] .. " spell slots.",
      "**Auto Shot**, every family's base attack: " .. pct(auto.power) .. "% every " .. sec(auto.cd)
        .. " s at the nearest enemy within " .. auto.range .. " that is not stunned, else the nearest.",
      "With no enemy within " .. auto.range .. " the tower waits. It is the kit card " .. C_AUTO,
      "**Multi-Shot**, every family's ring clear: every " .. sec(multi.cd) .. " s, " .. pct(multi.power) .. "% on the "
        .. multi.cap .. " nearest enemies within " .. multi.radius,
      "It is the kit card " .. C_MULTI .. "; its Rank cards raise it.",
      "**Scatter Shot**, the interrupt: every " .. sec(scatter.cd) .. " s, the casting enemy within " .. scatter.range
        .. " whose cast ends first takes " .. pct(scatter.power) .. "%, loses its cast and is disoriented for "
        .. sec(scatter.stunTicks) .. " s",
      "(from " .. from .. " to " .. to .. " out) are in reach",
      "opened by the root node " .. root .. ": a mine set within " .. frost.range .. " every " .. sec(frost.cd)
        .. " s. It waits up to " .. sec(frostWard.life) .. " s for an enemy within " .. frostWard.trip .. ", then for "
        .. sec(frostWard.tripLife) .. " s every enemy within " .. slick.radius .. " of it is slowed " .. pct(slick.slowBp)
        .. "%",
      "(kit card " .. C_CALL_PET .. ") holds it from the start: " .. wolf.hp .. " health and the tower's Armor, a "
        .. pct(bite.power) .. "% bite every " .. sec(bite.cd) .. " s that holds its enemy on the wolf for "
        .. sec(bite.tauntTicks) .. " s.",
      "anywhere within " .. wolf.leash .. " of the tower, where the enemies appear",
      "calls it again " .. sec(call.cd) .. " s after it falls",
      "gains a rank every " .. slot.growWaves .. " waves it holds the slot",
      "(" .. row("counters", MONGOOSE_C).cap .. " at most, emptied " .. sec(row("counters", MONGOOSE_C).decay)
        .. " s after the last gain)",
      "for " .. sec(wrath.duration) .. " s pets and hawks deal double and act " .. pct(wrath.mods[2].value)
        .. "% faster, the beast cannot die, and " .. ab(WRATH_HAWKS).count .. " hawks join (1)",
      "fire " .. num(1 + rf.mods[1].value / BP) .. " times as fast for " .. sec(rf.duration) .. " s (6)",
      "Wildfire Bomb: " .. pct(ab(ULT_WILD).power) .. "% Fire and a burn on every enemy",
      "+" .. pct(3500) .. "% of its rank-1 power per rank",
      -- The tree.
      "the beast runs " .. pct(node(4).mods[1].value) .. "% faster and deals " .. pct(node(4).mods[2].value) .. "% more |",
      "Bestial Wrath and its hawks last " .. pct(node(5).mods[1].value) .. "% longer, and " .. ab(WRATH_HAWKS).count
        .. " more hawks",
      "Scatter Shot every " .. sec(math.floor(scatter.cd * BP / (BP + node(9).mods[1].value) + 0.5)) .. " s |",
      "Rapid Fire lasts " .. sec(math.floor(rf.duration * (BP + node(10).mods[1].value) / BP)) .. " s, and the pets and "
        .. "hawks act " .. num(1 + row("buffs", TRUESHOT_BUFF).mods[1].value / BP) .. " times as fast with it",
      "roots the enemies in it for " .. sec(ab(FROST_ROOT).rootTicks) .. " s, once per trap",
      "Wildfire Bomb's burn lasts " .. sec(math.floor(row("statuses", WILD_BURN).duration * node(15).mods[1].value / BP))
        .. " s longer",
      -- The departures.
      "**Scatter Shot** comes every " .. sec(scatter.cd) .. " s, where the design gives 20 s",
      "(node 9) brings it to " .. sec(math.floor(scatter.cd * BP / (BP + node(9).mods[1].value) + 0.5)) .. " s.",
      "**Multi-Shot** is a kit spell for every family, the ring clear, every " .. sec(multi.cd) .. " s on a cooldown "
        .. "of its own. The 1.x spell comes every 10 s, longer",
      "Multi-Shot keeps its " .. multi.cd .. "-tick cooldown in every family",
      "It keeps the 1.x spell's " .. multi.cap .. " targets",
      -- The feel limits and the suite's random gate.
      ("far-death limit at least 10 points under its share above: %d%% for Beast Mastery, %d%% for Marksmanship and %d%% "
        .. "for Survival"):format(feel[1].farDeaths, feel[2].farDeaths, feel[3].farDeaths),
      "at most " .. T.randomGate(T.classFile("HUNTER").options) .. " (`randomGate`)",
    }
    eq(node(4).mods[1].stat .. " " .. node(5).mods[1].stat, D.M_MOVE .. " " .. D.M_BUFF_DURATION, "nodes 4 and 5")
    eq(wrath.mods[1].value, BP, "Bestial Wrath: double damage")
    for _, p in ipairs(phrases) do check(page:find(p, 1, true), "hunter.md says: " .. p) end
    -- A number the page states twice is held at each place.
    local function every(pattern, want, what)
      local n = 0
      for got in page:gmatch(pattern) do
        n = n + 1
        eq(got, want, what .. ", mention " .. n)
      end
      check(n >= 1, what .. ": not on the page")
    end
    every("Tower (%d+) health", tostring(c.tower.hp), "the tower's health")
    every("Auto Shot at (%d+)", tostring(auto.range), "Auto Shot's reach")
    every("the wolf stops at rank (I+)", "II", "the wolf's top rank")
    every("Multi%-Shot deals (%d+)", tostring(math.floor(c.unit * multi.power / BP)), "Multi-Shot's rank-1 hit")
    -- The Hunter's row of docs/classes.md: its tower and its unit.
    local line = ("| Hunter | mail | %d / %d | Beast Mastery, Marksmanship, Survival | %d (one rank-1 Auto Shot) |"):format(
      c.tower.hp, c.tower.armor, c.unit)
    check(T.readFile(T.root .. "/docs/classes.md"):find(line, 1, true), "docs/classes.md says: " .. line)
  end },

  { "docs/classes/hunter.md states the Beast Mastery and Marksmanship cards as the data has them", function()
    local page = T.readFile(T.root .. "/docs/classes/hunter.md"):gsub("%s+", " ")
    local function num(v)
      local s = ("%.2f"):format(v):gsub("0+$", ""):gsub("%.$", "")
      return s
    end
    local function pct(bp) return num(bp / 100) end
    local function sec(t) return num(t / 20) end
    local function ab(id) return row("abilities", id) end
    local function card(id) return row("cards", id) end
    local function pet(id) return row("pets", id) end
    local function mod(id, k) return card(id).mods[k or 1].value end
    local hawk, dive, talon = pet(P_HAWK), ab(HAWK_DIVE), ab(HAWK_TALON)
    local kc, intim = row("buffs", KC_BUFF), ab(INTIMIDATION)
    local gore, charge, smash, stomp = ab(BOAR_GORE), ab(BOAR_CHARGE), ab(GORILLA_SMASH), ab(GORILLA_STOMP)
    local breath, hbite, lava = ab(SERPENT_BREATH), ab(HOUND_BITE), ab(LAVA_BREATH)
    local growl, pbite, claw = ab(PET_GROWL), ab(PET_BITE), ab(PET_CLAW)
    local aimed, arcane, sting, volley, pulse = ab(AIMED), ab(ARCANE), ab(SERPENT_STING), ab(VOLLEY), ab(VOLLEY_PULSE)
    local vward = row("wards", row("abilities", VOLLEY).ward)
    local conc, sniper, sbuff = ab(CONCUSSIVE), ab(SNIPER), row("buffs", SNIPER_BUFF)
    local pulses = math.floor((vward.life - pulse.delay) / pulse.cd) + 1
    -- The targets the page names: the marked enemy, else the toughest.
    for _, a in ipairs({ aimed, arcane }) do
      eq(a.sel[1].filter .. " " .. a.sel[1].param, D.F_MARK .. " " .. HUNT, a.id .. ": the marked enemy first")
    end
    eq(aimed.sel[2].score, D.S_HPMAX, "Aimed Shot: else the toughest")
    eq(arcane.sel[2].score, D.S_NEAREST, "Arcane Shot: else the nearest")
    local phrases = {
      "every " .. sec(ab(SUMMON_HAWK).cd) .. " s a hawk dives for " .. pct(dive.power) .. "% on the marked enemy, else "
        .. "the nearest still walking in, else the nearest, within " .. dive.range .. ", flies to it and fights it for "
        .. sec(hawk.life) .. " s, " .. pct(talon.power) .. "% every " .. sec(talon.cd) .. " s.",
      "**Kill Command**: every " .. sec(ab(KILL_COMMAND).cd) .. " s, the beast's next " .. kc.charges .. " hits within "
        .. sec(kc.duration) .. " s deal +" .. pct(kc.mods[1].value) .. "%.",
      "every " .. sec(intim.cd) .. " s the beast's sure crit for " .. pct(intim.power) .. "% stuns for "
        .. sec(intim.stunTicks) .. " s the casting enemy within " .. intim.range .. " of it",
      "beasts that hunt within " .. pet(P_BOAR).leash .. " of the tower and walk to the casters first",
      "Boar: " .. pct(gore.power) .. "% gores that hold the enemy on the boar for " .. sec(gore.tauntTicks)
        .. " s, and a charge from " .. charge.range .. " away every " .. sec(charge.cd) .. " s, " .. pct(charge.power)
        .. "% and a " .. sec(charge.stunTicks) .. " s stun",
      "Gorilla: " .. pct(smash.power) .. "% smashes that hold, and every " .. sec(stomp.cd) .. " s a "
        .. pct(stomp.power) .. "% Nature stomp within " .. stomp.radius .. " of it.",
      "an " .. pct(breath.power) .. "% Nature breath every " .. sec(breath.cd) .. " s at range " .. breath.range,
      "Core Hound: " .. pct(hbite.power) .. "% bites that hold, and every " .. sec(lava.cd) .. " s a Lava Breath on "
        .. lava.jumps .. " enemies, " .. pct(lava.power) .. "% Fire and a burn that slows their casts by "
        .. pct(row("statuses", LAVA_BURN).castSlowBp) .. "%.",
      "**Unleashed Fury**: +" .. pct(mod(19616)) .. "% pet damage per pick, " .. card(19616).maxPicks
        .. " picks. **Ferocity**: +" .. pct(mod(19598)) .. "% pet crit chance per pick, " .. card(19598).maxPicks
        .. " picks. **Focused Fire**: +" .. pct(mod(1223755)) .. "% damage per pick, " .. card(1223755).maxPicks
        .. " picks",
      "Great Stamina (+" .. pct(mod(C_STAMINA)) .. "% beast health, " .. card(C_STAMINA).maxPicks .. " picks), Natural "
        .. "Armor (+" .. mod(C_ARMOR) .. " beast Armor, " .. card(C_ARMOR).maxPicks .. " picks) and Growl (a taunt of "
        .. sec(growl.tauntTicks) .. " s on the enemies within " .. growl.radius .. " of the beast, every "
        .. sec(growl.cd) .. " s) defend; Bite (" .. pct(pbite.power) .. "% every " .. sec(pbite.cd) .. " s), Claw ("
        .. pct(claw.power) .. "% every " .. sec(claw.cd) .. " s) and Dash (+" .. pct(mod(C_DASH)) .. "% beast speed)",
      "(node " .. card(C_FRENZY).node .. "), " .. pct(card(C_FRENZY).triggers[1].chance) .. "% of the beast's crits give "
        .. "it +" .. pct(row("buffs", FRENZY_BUFF).mods[1].value) .. "% haste for "
        .. sec(row("buffs", FRENZY_BUFF).duration) .. " s; **Core Hound** (node " .. card(C_HOUND).node .. ")",
      -- Marksmanship.
      "a " .. sec(aimed.busy) .. " s cast, then " .. pct(aimed.power) .. "% at the marked enemy, else the toughest "
        .. "within " .. aimed.range .. ", every " .. sec(aimed.cd) .. " s",
      "**Arcane Shot**: " .. pct(arcane.power) .. "% Arcane through " .. (arcane.pierceBp == BP and "all" or "?")
        .. " Armor, at the marked enemy, else the nearest, every " .. sec(arcane.cd) .. " s.",
      "a Nature sting every " .. sec(sting.cd) .. " s on the toughest enemy within " .. sting.range,
      "marks the toughest enemy within " .. ab(HUNTERS_MARK).range,
      "+" .. pct(row("statuses", MARK).takenBp) .. "% damage from every Hunter hit and tick",
      "every " .. sec(volley.cd) .. " s, a rain dropped on the densest cell within " .. volley.range .. " pulses "
        .. pulses .. " times, " .. sec(pulse.cd) .. " s apart, for " .. pct(pulse.power) .. "% Arcane within "
        .. pulse.radius,
      "every " .. sec(conc.cd) .. " s, the toughest enemy within " .. conc.range .. " that is still walking is slowed "
        .. pct(conc.slowBp) .. "% for " .. sec(conc.slowTicks) .. " s",
      "(Aspect slot): +" .. pct(row("wards", W_HAWK).mods[1].value) .. "% ranged damage. **Mortal Shots**: +"
        .. pct(mod(19485)) .. "% crit damage",
      "+" .. pct(row("buffs", RK_BUFF).mods[1].value) .. "%, within " .. sec(row("buffs", RK_BUFF).duration) .. " s.",
      "**Barrage**: +" .. pct(mod(19461)) .. "% per pick to Aimed Shot, Multi-Shot and Volley, and one more target per "
        .. "pick for Multi-Shot. " .. card(19461).maxPicks .. " picks. **Hawk Eye**: +" .. mod(19498)
        .. " range per pick for the ranged attacks, and Multi-Shot's radius with them. " .. card(19498).maxPicks
        .. " picks.",
      "(node " .. card(C_LONE_WOLF).node .. ", pet slot), the pet sent off and +"
        .. pct(row("wards", W_LONE_WOLF).mods[1].value) .. "% damage; **Sniper Shot** (node " .. card(C_SNIPER).node
        .. "), a " .. sec(sniper.busy) .. " s cast, then " .. pct(sniper.power) .. "% at the farthest enemy within "
        .. sniper.range .. ", every " .. sec(sniper.cd) .. " s, and +" .. sbuff.mods[1].value .. " range for the next "
        .. sbuff.charges .. " shots within " .. sec(sbuff.duration) .. " s.",
    }
    for _, p in ipairs(phrases) do check(page:find(p, 1, true), "hunter.md says: " .. p) end
  end },

  { "docs/classes/hunter.md states the Survival cards and the departures as the data has them", function()
    local page = T.readFile(T.root .. "/docs/classes/hunter.md"):gsub("%s+", " ")
    local function num(v)
      local s = ("%.2f"):format(v):gsub("0+$", ""):gsub("%.$", "")
      return s
    end
    local function pct(bp) return num(bp / 100) end
    local function sec(t) return num(t / 20) end
    local function ab(id) return row("abilities", id) end
    local function card(id) return row("cards", id) end
    local function mod(id, k) return card(id).mods[k or 1].value end
    local intim, charge, sniper = ab(INTIMIDATION), ab(BOAR_CHARGE), ab(SNIPER)
    local expl, burst, burn = ab(EXPLOSIVE), ab(EXPLO_BURST), row("statuses", EXPLO_BURN)
    local immo, ihit, idot = ab(IMMOLATION), ab(IMMO_HIT), row("statuses", IMMO_DOT)
    local freezing, freeze, raptor, mongoose = ab(FREEZING), ab(FREEZE), ab(RAPTOR), ab(MONGOOSE)
    local lacerate, ldot, strider = ab(LACERATE), row("statuses", LACERATE_DOT), ab(STRIDER)
    local tward = row("wards", expl.ward)
    eq(tward.life .. " " .. tward.trip, row("wards", immo.ward).life .. " " .. row("wards", immo.ward).trip,
      "every trap waits as long, set off as near")
    local ticks = math.floor(idot.duration / idot.period)
    local phrases = {
      -- Survival.
      "where the nearest walking enemy will be in " .. sec(expl.lead) .. " s.",
      -- The trap's cooldown, cut by Trap Discipline.
      "the Explosive Trap is thrown every " .. expl.cd .. " ticks (its " .. sec(expl.cd) .. " s cooldown), and every "
        .. math.floor(expl.cd * BP / (BP + mod(C_DISCIPLINE)) + 0.5) .. " ("
        .. sec(math.floor(expl.cd * BP / (BP + mod(C_DISCIPLINE)) + 0.5)) .. " s) once Trap Discipline is owned",
      "second ring clear, thrown every " .. expl.cd .. " ticks (" .. math.floor(expl.cd * BP / (BP
        + mod(C_DISCIPLINE)) + 0.5) .. " with Trap Discipline",
      "A trap waits " .. sec(tward.life) .. " s for an enemy within " .. tward.trip .. ", then goes off",
      "**Explosive Trap** (starter): every " .. sec(expl.cd) .. " s; " .. pct(burst.power) .. "% Fire within "
        .. burst.radius .. ", and a burn of " .. math.floor(burn.duration / burn.period) .. " ticks of "
        .. pct(burn.power) .. "% over " .. sec(burn.duration) .. " s.",
      "**Immolation Trap**: every " .. sec(immo.cd) .. " s; on the one enemy that set it off, a hit of "
        .. pct(ihit.power) .. "% Fire, then a burn of " .. ticks .. " more ticks of " .. pct(idot.power) .. "% ("
        .. math.floor(ihit.power * (ticks + 1) / 100) .. "% in all).",
      "**Freezing Trap**: every " .. sec(freezing.cd) .. " s,",
      "it freezes the enemy that set it off for " .. sec(freeze.stunTicks) .. " s.",
      "**Raptor Strike**: " .. pct(raptor.power) .. "% at the nearest enemy within " .. raptor.range .. ", every "
        .. sec(raptor.cd) .. " s.",
      "**Lacerate**: a bleed over " .. sec(ldot.duration) .. " s, every " .. sec(lacerate.cd)
        .. " s, on the nearest enemy within " .. lacerate.range,
      "**Mongoose Bite**: +" .. pct(mod(C_MONGOOSE)) .. "% dodge; each dodged hit gives a charge ("
        .. row("counters", MONGOOSE_C).cap .. " at most), and each charge bites the nearest enemy within "
        .. mongoose.range .. " for " .. pct(mongoose.power) .. "%, one every " .. sec(mongoose.cd) .. " s.",
      "\"Monkey Aspect\"): +" .. pct(row("wards", W_MONKEY).mods[1].value) .. "% dodge.",
      "**Entrapment**: every trap hit roots its target for " .. sec(ab(ENTRAP_ROOT).rootTicks) .. " s.",
      "**Clever Traps**: +" .. pct(mod(19239)) .. "% per pick to the fire traps' damage and to the frost traps' control "
        .. "and slow durations. " .. card(19239).maxPicks .. " picks.",
      "-" .. num(100 - 100 * BP / (BP + mod(C_DISCIPLINE))) .. "% trap cooldowns (+" .. pct(mod(C_DISCIPLINE))
        .. "% speed)",
      "**Strider Kick** (node " .. card(C_STRIDER).node .. "), " .. pct(strider.power) .. "% at the toughest enemy "
        .. "within " .. strider.range .. ", knocked back " .. strider.knock .. ", every " .. sec(strider.cd)
        .. " s; **Lacerating Strikes** (node " .. card(C_LACERATING).node .. "), "
        .. pct(card(C_LACERATING).triggers[1].b) .. "% of each Raptor Strike and Mongoose Bite hit bleeds again over "
        .. sec(row("statuses", LACERATING).duration) .. " s",
      -- The departures.
      "a stun that the next damage it takes breaks",
      "at a caster within " .. intim.range .. " of it, else at the enemy it fights",
      "a fallen beast is back within " .. sec(ab(CALL_WOLF).cd) .. " s.",
      pct(card(C_LACERATING).triggers[1].b) .. "% of each hit's damage before Armor",
      "a charge every " .. sec(charge.cd) .. " s from " .. charge.range .. " away",
      "Hunter source by " .. pct(row("statuses", MARK).takenBp) .. "%, rather than",
      "**Sniper Shot** reaches " .. sniper.range .. " rather than range + 40",
      "is the Forever talent's -" .. num(100 - 100 * BP / (BP + mod(C_DISCIPLINE))) .. "% on the trap cooldowns",
    }
    eq(freeze.breakable, 1, "the freeze breaks on damage")
    for _, p in ipairs(phrases) do check(page:find(p, 1, true), "hunter.md says: " .. p) end
  end },

  -- A node's face is the tree tooltip's text, which wraps; every other
  -- string here shows on one line.
  { "every card string holds 36 characters at most, the draft's one-line limit at the default window", function()
    local MAX = 36
    local keys, L = T.localeKeys()
    local spec = Sim.compile(ns.Content.sets.HUNTER)
    local mine, long, checked = {}, {}, 0
    local function fits(key, text)
      checked = checked + 1
      if #text > MAX then long[#long + 1] = ("%s (%d) %q"):format(key, #text, text) end
    end
    for key, v in pairs(keys) do
      if v.file == "Locales/enUS_Hunter.lua" then
        local id = tonumber(key:match("^CARD_(%d+)") or "")
        if id then mine[id] = true end
        if id or key:match("^NODE_HUNTER_%d+$") or key:match("^ABILITY_HUNTER_") or key:match("^BRANCH_HUNTER_")
          or key == "PLACE_HUNTER" or key == "CLASS_HUNTER" then
          fits(key, v.text)
        end
      end
    end
    local ROMAN = { "I", "II", "III", "IV" }
    for k = 1, spec.cardN do
      local card = spec.cards[k]
      if mine[card.id] and card.hidden == 0 and card.kind == D.CARD_SPELL and card.maxRank > 1 then
        local name = L["CARD_" .. card.id]
        fits("Rank " .. card.id, name .. " " .. ROMAN[card.maxRank])
        fits("Rank face " .. card.id, L.RANK_FACE_FMT:format(name, ROMAN[card.maxRank]))
      end
    end
    table.sort(long)
    check(#long == 0, "over " .. MAX .. " characters:\n" .. table.concat(long, "\n"))
    for _, key in ipairs({ "CARD_2643_NOTE", "CARD_1293241_FACE", "ABILITY_HUNTER_3002", "PLACE_HUNTER" }) do
      check(keys[key] and keys[key].file == "Locales/enUS_Hunter.lua", key .. " is checked")
    end
    check(checked >= 100, "strings checked: " .. checked)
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
    -- Every family is ranged: Auto Shot at 70 is its base attack. Multi-Shot
    -- clears the ring at the wall, so most bodies fall within 28 and the
    -- far-death limits sit 10 points under each family's share on 20
    -- seeds. Survival's traps land under the enemies at the wall and its
    -- strikes reach 20; its melee strikes deal a small share of its
    -- damage, so it is read as ranged too.
    feel = {
      [1] = { role = "ranged", farDeaths = 14 },
      [2] = { role = "ranged", farDeaths = 8 },
      [3] = { role = "ranged", farDeaths = 15 },
    },
  },
  tests = tests,
}
