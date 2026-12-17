-- Allies: wards dropped at an enemy or ahead of it, areas centred on the
-- allies with the most enemies around them, pets that refill, keep to a
-- leash and pick by a selector, pet modifiers, an undying buff, allies
-- that burst when killed, hits on allies, cards whose abilities join
-- pets, and a ward's Armor. Built on small content of its own,
-- registered at load as Content.sets.ALLY_*.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local World, Effect, Buff, Target, Int = Sim.World, Sim.Effect, Sim.Buff, Sim.Target, Sim.Int
local test, eq, check, own = T.test, T.eq, T.check, T.own

local NEAR = { { filter = D.F_ANY, score = D.S_NEAREST } }
local SUB = World.SUB
local TREANT = D.TAG_LOCAL
-- Enemy specs: a still grunt hitting for 40 in melee every 20 ticks, a
-- runner walking its ray, a still archer, a still caster and a still boss.
local GRUNT, RUNNER, ARCHER, CASTER, BOSS = 1, 2, 3, 4, 5

-- A tower of 100000 health and Armor 40, no crits and a single wave far
-- away: tests place the enemies. extra(c) adjusts the content.
local function base(abilities, extra)
  local c = {
    rules = { spawnRadius = 100, armorK = 100 },
    unit = 100,
    tower = { kind = 1, x = 0, y = 0, radius = 8, hp = 100000, armor = 40, abilities = {},
      mods = { { stat = D.M_CRIT, value = -500 } } },
    abilities = {},
    statuses = { { id = 1, duration = 200, period = 10, power = 100, school = D.SHADOW } },
    counters = { { id = 1, cap = 1000 } },
    buffs = {},
    wards = {},
    pets = {},
    cards = {},
    enemies = {
      { kind = 2, hp = 1000000, armor = 0, radius = 2, speed = 100, damage = 40, cooldown = 20, range = 0 },
      { kind = 3, hp = 1000000, armor = 0, radius = 2, speed = 100, damage = 0, cooldown = 20, range = 0 },
      { kind = 4, hp = 1000000, armor = 0, radius = 2, speed = 100, damage = 30, cooldown = 20, range = 30 },
      { kind = 5, hp = 1000000, armor = 0, radius = 2, speed = 100, damage = 0, cooldown = 100000, range = 30,
        castKind = D.CAST_BOLT, castTicks = 40, castEvery = 100000, castPower = 50 },
      { kind = 6, hp = 1000000, armor = 0, radius = 4, speed = 100, damage = 0, cooldown = 20, range = 0,
        flags = D.FLAG_BOSS },
    },
    waves = { { at = 100000, groups = { { enemy = 2, count = 1, every = 1, delay = 0 } } } },
  }
  for i, a in ipairs(abilities) do
    c.abilities[i] = a
    if not a.notOnTower then c.tower.abilities[#c.tower.abilities + 1] = a.id end
    a.notOnTower = nil
  end
  if extra then extra(c) end
  return c
end

-- Copies more's fields into t; false removes a field.
local function merge(t, more)
  for k, v in pairs(more or {}) do
    if v == false then t[k] = nil else t[k] = v end
  end
  return t
end

-- A row that fires only when a test readies it.
local function button(id, more)
  local a = { id = id, act = D.ACT_STRIKE, cd = 1000, delay = 100000, range = 90, school = D.NATURE,
    tags = D.TAG_SPELL, power = 0, sel = NEAR }
  merge(a, more)
  return a
end

local sets = ns.Content.sets

local function run(class, seed)
  return Sim.newRun({ seed = seed or 7, keystone = 1, class = class })
end

-- Parks a still enemy of spec e at (x, y) arena units.
local function park(w, e, x, y)
  local s = World.spawnEnemy(w, e, 0)
  w.ent.x[s], w.ent.y[s] = x * SUB, y * SUB
  w.ent.dist[s], w.ent.speed[s] = 0, 0
  w.grid.stale = true
  return s
end

-- Steps once; returns the events of the step, as tables.
local function step(w)
  Sim.drainEvents(w, function() end)
  Sim.step(w)
  local out = {}
  Sim.drainEvents(w, function(kind, a, b, x, y, v) out[#out + 1] = { kind = kind, a = a, b = b, x = x, y = y, v = v } end)
  return out
end

local function only(evs, kind)
  local out = {}
  for _, e in ipairs(evs) do
    if e.kind == kind then out[#out + 1] = e end
  end
  return out
end

local function rowOf(w, id) return T.ownedRow(w, id, w.towerSlot) end

-- Readies tower ability id and steps once.
local function press(w, id)
  w.abl.acc[rowOf(w, id)] = 0
  return step(w)
end

local function rejects(content, msg)
  local ok, err = pcall(Sim.compile, content)
  check(not ok, msg .. ": accepted")
  eq(err, msg, "the rule that fires")
end

local function accepts(content, what)
  local ok, err = pcall(Sim.compile, content)
  check(ok, what .. ": " .. tostring(err))
end

local function reason(w)
  local _, err = Sim.restore(Sim.snapshot(w))
  return err
end

-- Live allies of role and content kind k, in spawn order.
local function allies(w, role, k)
  local out, ent = {}, w.ent
  for i = 1, ent.orderN do
    local s = ent.order[i]
    if ent.alive[s] and ent.role[s] == role and ent.kind[s] == k then out[#out + 1] = s end
  end
  return out
end

-- The damage each enemy took in evs, by slot.
local function damageBy(w, evs)
  local out = {}
  for _, e in ipairs(evs) do
    if e.kind == "hit" then
      for s = 1, w.ent.count do
        if w.ent.id[s] == e.b and w.ent.team[s] == World.TEAM_ENEMY then out[s] = (out[s] or 0) + math.floor(e.v / 2) end
      end
    end
  end
  return out
end

local function count(t)
  local n = 0
  for _ in pairs(t) do n = n + 1 end
  return n
end

---------------------------------------------------------------------------
-- Drops

local W_TRAP, W_POST, W_BANNER = 601, 602, 603
local K_TRAP, K_POST, K_BANNER = 801, 802, 803

sets.ALLY_DROP = base({
  -- A trap ahead of the nearest enemy by 40 ticks of its walk.
  button(11, { act = D.ACT_DROP, ward = W_TRAP, lead = 40 }),
  -- A post at the densest pack, two at most.
  button(12, { act = D.ACT_DROP, ward = W_POST, wardCap = 2, sel = { { filter = D.F_ANY, score = D.S_DENSE } } }),
  -- A trap far ahead, never closer than 30.
  button(13, { act = D.ACT_DROP, ward = W_TRAP, lead = 200, minRange = 30 }),
  { id = 51, act = D.ACT_AREA, cd = 1000, radius = 6, power = 10000, school = D.FIRE, notOnTower = true },
  { id = 52, act = D.ACT_AREA, cd = 1000, radius = 6, power = 0, school = D.FIRE, notOnTower = true },
}, function(c)
  c.wards = {
    { id = W_TRAP, kind = K_TRAP, hpBp = 1000, trip = 6, tripLife = 30, life = 2000, abilities = { 51 } },
    { id = W_POST, kind = K_POST, hpBp = 1000, life = 2000, abilities = { 52 } },
  }
  -- Every expiry counts; a drop's cast puts the status on its target.
  c.tower.triggers = {
    { on = D.ON_EXPIRE, effect = D.EFF_COUNTER, a = 1, b = 1 },
    { on = D.ON_CAST, ability = 11, effect = D.EFF_STATUS, a = 1 },
  }
end)

test("drop: a trap lands ahead of a runner on its ray, then trips on it", function()
  local w = run("ALLY_DROP")
  local s = World.spawnEnemy(w, RUNNER, 0, 80 * SUB)
  local evs = press(w, 11)
  local d = w.ent.dist[s] - 100 * 40
  local traps = allies(w, D.ROLE_WARD, K_TRAP)
  eq(#traps, 1, "one trap")
  local t, tw = traps[1], w.towerSlot
  eq(w.ent.x[t], w.ent.x[tw] + Int.floorDiv(Int.UX[1] * d, Int.UNIT), "x on the ray, 40 ticks ahead")
  eq(w.ent.y[t], w.ent.y[tw] + Int.floorDiv(Int.UY[1] * d, Int.UNIT), "y on the ray")
  local shot = only(evs, "shot")
  eq(#shot, 1, "a shot event")
  eq(shot[1].b .. " " .. shot[1].v, w.ent.id[s] .. " 11", "at the runner, from the drop")
  check(Target.hasStatus(w, s, 1), "its target is the first target of the cast triggers")
  eq(w.ent.wait[t], 1, "the trap waits")
  local tripped, hit = 0, 0
  for _ = 1, 60 do
    local e = step(w)
    if tripped == 0 and w.ent.wait[t] == 0 then tripped = w.tick end
    hit = hit + (damageBy(w, e)[s] or 0)
  end
  check(tripped > 0, "it trips on the runner")
  check(hit > 0, "and its pulse hits it")
end)

test("drop: the lead reads the target's slowed speed, its stop and minRange", function()
  local w = run("ALLY_DROP")
  local s = World.spawnEnemy(w, RUNNER, 64, 80 * SUB)
  w.ent.slowBp[s], w.ent.slowUntil[s] = 5000, 100
  press(w, 11)
  local t, tw = allies(w, D.ROLE_WARD, K_TRAP)[1], w.towerSlot
  local d = w.ent.dist[s] - 50 * 40
  eq(w.ent.x[t] .. " " .. w.ent.y[t], (w.ent.x[tw] + Int.floorDiv(Int.UX[65] * d, Int.UNIT)) .. " "
    .. (w.ent.y[tw] + Int.floorDiv(Int.UY[65] * d, Int.UNIT)), "half speed, half as far ahead")
  -- 200 ticks ahead would pass the tower: minRange 30 holds it.
  local x = run("ALLY_DROP")
  World.spawnEnemy(x, RUNNER, 0, 50 * SUB)
  press(x, 13)
  t = allies(x, D.ROLE_WARD, K_TRAP)[1]
  eq(x.ent.x[t], Int.floorDiv(Int.UX[1] * 30 * SUB, Int.UNIT), "at minRange")
  -- Without minRange, at the runner's stop distance.
  local y = run("ALLY_DROP")
  local r = World.spawnEnemy(y, RUNNER, 0, 50 * SUB)
  y.ent.dist[r] = 15 * SUB
  y.ent.x[r] = Int.floorDiv(Int.UX[1] * 15 * SUB, Int.UNIT)
  y.grid.stale = true
  press(y, 11)
  t = allies(y, D.ROLE_WARD, K_TRAP)[1]
  eq(y.ent.x[t], Int.floorDiv(Int.UX[1] * y.ent.stop[r], Int.UNIT), "at its stop distance")
end)

test("drop: an enemy that stands, or walks off its ray, gets it where it is", function()
  local w = run("ALLY_DROP")
  local s = park(w, GRUNT, 30, 10)
  press(w, 11)
  local t = allies(w, D.ROLE_WARD, K_TRAP)[1]
  eq(w.ent.x[t] .. " " .. w.ent.y[t], w.ent.x[s] .. " " .. w.ent.y[s], "a standing enemy")
  local x = run("ALLY_DROP")
  local r = World.spawnEnemy(x, RUNNER, 0, 60 * SUB)
  x.ent.seek[r] = 1
  press(x, 11)
  t = allies(x, D.ROLE_WARD, K_TRAP)[1]
  eq(x.ent.x[t] .. " " .. x.ent.y[t], x.ent.x[r] .. " " .. x.ent.y[r], "one off its ray")
end)

test("drop: at the densest pack, and past wardCap the oldest leaves with no expiry trigger", function()
  local w = run("ALLY_DROP")
  park(w, GRUNT, -20, 0)
  local pack = { park(w, GRUNT, 40, 40), park(w, GRUNT, 41, 40), park(w, GRUNT, 40, 41) }
  press(w, 12)
  local posts = allies(w, D.ROLE_WARD, K_POST)
  eq(#posts, 1, "one post")
  local at = false
  for _, s in ipairs(pack) do
    if w.ent.x[s] == w.ent.x[posts[1]] and w.ent.y[s] == w.ent.y[posts[1]] then at = true end
  end
  check(at, "on the pack, not on the nearest enemy")
  local first = w.ent.id[posts[1]]
  press(w, 12)
  eq(#allies(w, D.ROLE_WARD, K_POST), 2, "two posts")
  local evs = press(w, 12)
  posts = allies(w, D.ROLE_WARD, K_POST)
  eq(#posts, 2, "still two")
  check(w.ent.id[posts[1]] ~= first and w.ent.id[posts[2]] ~= first, "the first one left")
  local gone = only(evs, "expire")
  eq(#gone .. " " .. gone[1].a, "1 " .. first, "with an expire event")
  eq(w.ctr.value[1], 0, "and no expiry trigger")
  eq(reason(w), nil, "a sound snapshot")
end)

test("drop: a mine dropped under a standing boss trips on the same tick", function()
  local w = run("ALLY_DROP")
  local b = park(w, BOSS, 30, 0)
  press(w, 11)
  local t = allies(w, D.ROLE_WARD, K_TRAP)[1]
  eq(w.ent.x[t], w.ent.x[b], "under the boss")
  eq(w.ent.wait[t], 0, "tripped at the end of its drop's tick")
  eq(w.ent.lifeEnd[t], w.tick - 1 + 30, "it leaves tripLife ticks later")
  local hit = 0
  for _ = 1, 3 do hit = hit + (damageBy(w, step(w))[b] or 0) end
  check(hit > 0, "its pulse hits the boss")
end)

---------------------------------------------------------------------------
-- Areas centred on the allies

local P_TREE, K_TREE = 701, 821

sets.ALLY_AREA = base({
  button(21, { act = D.ACT_AREA, origin = D.ORIGIN_ALLY, radius = 15, power = 10000, withTower = 1, sel = false }),
  button(22, { act = D.ACT_AREA, origin = D.ORIGIN_ALLY, radius = 15, power = 10000, allies = 3, sel = false }),
  button(23, { act = D.ACT_AREA, origin = D.ORIGIN_ALLY, radius = 15, power = 10000, allies = 2, withTower = 1,
    minTargets = 3, sel = false }),
  button(24, { act = D.ACT_AREA, origin = D.ORIGIN_ALLY, radius = 15, power = 10000, cap = 2, sel = false }),
  button(31, { act = D.ACT_SUMMON, pet = P_TREE, count = 1, petCap = 8, sel = false, range = false }),
}, function(c)
  c.pets = { { id = P_TREE, kind = K_TREE, hp = 1000, speed = 100, reach = 5 } }
end)

-- Summons a still pet and puts it at (x, y).
local function tree(w, x, y)
  press(w, 31)
  local list = allies(w, D.ROLE_PET, K_TREE)
  local s = list[#list]
  w.ent.x[s], w.ent.y[s], w.ent.speed[s] = x * SUB, y * SUB, 0
  return s
end

-- The centres of the areas of ability id in evs.
local function centres(evs, id)
  local out = {}
  for _, e in ipairs(evs) do
    if e.kind == "area" and e.b == id then out[#out + 1] = e.a end
  end
  return out
end

test("ally area: the pet with five enemies near it beats the tower with two", function()
  local w = run("ALLY_AREA")
  park(w, GRUNT, 3, 0)
  park(w, GRUNT, 0, 3)
  local p = tree(w, 60, 0)
  local pack = {}
  for i = 1, 5 do pack[i] = park(w, GRUNT, 58 + i, 2) end
  local evs = press(w, 21)
  local c = centres(evs, 21)
  eq(#c .. " " .. c[1], "1 " .. w.ent.id[p], "one area, on the pet")
  local hit = damageBy(w, evs)
  eq(count(hit), 5, "five enemies hit")
  for _, s in ipairs(pack) do check(hit[s] == 100, "each pack enemy takes 100") end
  -- The tower wins a tie: it is the first candidate.
  local x = run("ALLY_AREA")
  park(x, GRUNT, 3, 0)
  local q = tree(x, 60, 0)
  park(x, GRUNT, 60, 3)
  eq(centres(press(x, 21), 21)[1], x.ent.id[x.towerSlot], "the tower on a tie")
  check(q > 0, "the pet stands")
end)

test("ally area: past its cap the area takes the enemies nearest its centre", function()
  local w = run("ALLY_AREA")
  local pack = {}
  for i = 1, 5 do pack[i] = park(w, GRUNT, 60, i * 2) end
  local p = tree(w, 60, 0)
  local evs = press(w, 24)
  eq(centres(evs, 24)[1], w.ent.id[p], "on the pet")
  local hit = damageBy(w, evs)
  eq(count(hit), 2, "two hit")
  check(hit[pack[1]] and hit[pack[2]], "the two nearest the pet")
end)

test("ally area: allies 3 takes three centres, best first, ties by ally order", function()
  local w = run("ALLY_AREA")
  -- A summon waits for an enemy on the board.
  park(w, GRUNT, -90, -90)
  local p1, p2, p3, p4 = tree(w, 60, 0), tree(w, -60, 0), tree(w, 0, 60), tree(w, 0, -60)
  park(w, GRUNT, 62, 0)
  park(w, GRUNT, -62, 0)
  park(w, GRUNT, -58, 0)
  for i = 1, 3 do park(w, GRUNT, i, 62) end
  park(w, GRUNT, 0, -62)
  park(w, GRUNT, 2, -62)
  -- The tower is no candidate here: an enemy at it changes nothing.
  for i = 1, 4 do park(w, GRUNT, i, 0) end
  local c = centres(press(w, 22), 22)
  local id = w.ent.id
  eq(table.concat(c, ","), table.concat({ id[p3], id[p2], id[p4] }, ","), "three, two, then the later two")
  check(p1 > 0, "the pet with one waits its turn")
end)

test("ally area: waits with no enemy near any ally, and a centre short of its crowd scores nothing", function()
  local w = run("ALLY_AREA")
  park(w, GRUNT, -60, -60)
  tree(w, 60, 0)
  local evs = press(w, 21)
  eq(#centres(evs, 21), 0, "no area")
  check(w.abl.acc[rowOf(w, 21)] <= 0, "the row stays ready")
  local x = run("ALLY_AREA")
  park(x, GRUNT, 3, 0)
  park(x, GRUNT, 0, 3)
  local p = tree(x, 60, 0)
  for i = 1, 3 do park(x, GRUNT, 58 + i, 0) end
  local c = centres(press(x, 23), 23)
  eq(#c .. " " .. c[1], "1 " .. x.ent.id[p], "only the pet with three")
end)

---------------------------------------------------------------------------
-- Pets

local P_HOUND, P_FEL, P_HOUNDS, K_HOUND, K_FEL, K_HOUNDS = 702, 703, 704, 822, 823, 824

local function petContent(extra)
  return base({
    button(2),
    -- A hound kept topped up: cooldown 200, running only while it is gone.
    { id = 32, act = D.ACT_SUMMON, cd = 200, school = D.NATURE, pet = P_HOUND, petCap = 1, refill = 1 },
    button(33, { act = D.ACT_SUMMON, pet = P_FEL, count = 1, petCap = 1, sel = false, range = false }),
    { id = 34, act = D.ACT_SUMMON, cd = 100, delay = 100000, school = D.NATURE, pet = P_HOUNDS, count = 3,
      petCap = 3, refill = 1 },
    { id = 41, act = D.ACT_STRIKE, cd = 20, range = 4, power = 0, school = D.PHYSICAL, sel = NEAR, notOnTower = true },
  }, function(c)
    c.pets = {
      { id = P_HOUND, kind = K_HOUND, hp = 1000, speed = 200, reach = 3, leash = 80, abilities = { 41 } },
      { id = P_FEL, kind = K_FEL, hp = 1000, speed = 200, reach = 3, armorBp = 5000,
        sel = { { filter = D.F_MARK, param = D.MARK_CASTER }, { filter = D.F_ANY } } },
      { id = P_HOUNDS, kind = K_HOUNDS, hp = 1000, speed = 200, reach = 3 },
    }
    c.buffs = { { id = 1, duration = 100, undyingTag = D.TAG_PET } }
    c.cards = {
      { id = 901, kind = D.CARD_TALENT, icon = 1, mods = { { stat = D.M_PET_HP, tag = D.TAG_PET, value = 4000 } } },
      { id = 902, kind = D.CARD_TALENT, icon = 2, mods = { { stat = D.M_MOVE, tag = D.TAG_PET, value = 5000 } } },
      { id = 903, kind = D.CARD_TALENT, icon = 3, mods = { { stat = D.M_LEASH, tag = D.TAG_PET, value = 20 } } },
      { id = 904, kind = D.CARD_TALENT, icon = 4, mods = { { stat = D.M_PET_ARMOR, tag = D.TAG_PET, value = 15 } } },
    }
    if extra then extra(c) end
  end)
end

sets.ALLY_PET = petContent()
-- The undying buff names the pack's tag alone.
sets.ALLY_PET_TAGGED = petContent(function(c)
  c.pets[3].tags = TREANT
  c.buffs[1].undyingTag = TREANT
end)

local function hound(w)
  return allies(w, D.ROLE_PET, K_HOUND)[1]
end

test("refill: a pet comes back cd ticks after it dies, and its cooldown waits while it stands", function()
  local w = run("ALLY_PET")
  local g = park(w, GRUNT, 60, 60)
  w.ent.damage[g] = 0
  step(w)
  local h = hound(w)
  check(h, "summoned at once")
  local r = rowOf(w, 32)
  local acc = w.abl.acc[r]
  eq(acc, 200 * 10000, "a full cooldown")
  for _ = 1, 50 do step(w) end
  eq(w.abl.acc[r], acc, "no countdown while it stands")
  eq(reason(w), nil, "a sound snapshot")
  Effect.damage(w, g, h, 1000000, 0)
  local killed = w.tick
  local back
  for _ = 1, 210 do
    for _, e in ipairs(step(w)) do
      if e.kind == "shot" and e.v == 32 and not back then back = w.tick - 1 end
    end
  end
  eq(back, killed + 199, "the 200-tick cooldown runs from the death")
  eq(#allies(w, D.ROLE_PET, K_HOUND), 1, "one hound again")
end)

test("refill: only the missing pets come back", function()
  local w = run("ALLY_PET")
  local g = park(w, GRUNT, 60, 60)
  w.ent.damage[g] = 0
  press(w, 34)
  local pack = allies(w, D.ROLE_PET, K_HOUNDS)
  eq(#pack, 3, "three")
  local id1, id3 = w.ent.id[pack[1]], w.ent.id[pack[3]]
  Effect.damage(w, g, pack[2], 1000000, 0)
  for _ = 1, 101 do step(w) end
  local after = allies(w, D.ROLE_PET, K_HOUNDS)
  eq(#after, 3, "three again")
  eq(w.ent.id[after[1]] .. " " .. w.ent.id[after[2]], id1 .. " " .. id3, "the two that stood are the same pets")
  check(w.ent.id[after[3]] > id3, "and one new")
  local n = 0
  for s = 1, w.ent.count do
    if w.ent.kind[s] == K_HOUNDS and w.ent.alive[s] then n = n + 1 end
  end
  eq(n, 3, "none replaced")
end)

test("leash: a pet ignores an enemy beyond it, walks back, and M_LEASH widens it", function()
  local w = run("ALLY_PET")
  local far = park(w, GRUNT, 90, 0)
  step(w)
  local h = hound(w)
  w.ent.x[h] = 50 * SUB
  for _ = 1, 80 do step(w) end
  eq(w.ent.tgtSlot[h], 0, "no target beyond 80")
  eq(w.ent.x[h] .. " " .. w.ent.y[h], (11 * SUB) .. " 0", "back at its reach plus the tower's radius")
  local near = park(w, GRUNT, 70, 0)
  step(w)
  eq(w.ent.tgtSlot[h], near, "takes the enemy at 70")
  -- One that steps out of the leash is dropped.
  w.ent.x[near] = 95 * SUB
  w.grid.stale = true
  step(w)
  eq(w.ent.tgtSlot[h], 0, "dropped at 95")
  own(w, 903)
  for _ = 1, 21 do step(w) end
  check(w.ent.tgtSlot[h] == far, "+20 reaches the enemy at 90")
end)

test("pet selector: the Felhunter picks the caster over a nearer grunt, else the grunt", function()
  local w = run("ALLY_PET")
  local g = park(w, GRUNT, 10, 0)
  local c = park(w, CASTER, 40, 0)
  w.ent.damage[g] = 0
  press(w, 33)
  step(w)
  local f = allies(w, D.ROLE_PET, K_FEL)[1]
  eq(w.ent.tgtSlot[f], c, "the caster")
  w.ent.alive[c] = false
  World.compact(w)
  w.enemyCount = w.enemyCount - 1
  step(w)
  eq(w.ent.tgtSlot[f], g, "the grunt once no caster is left")
end)

test("pet modifiers: health and speed at the summon and on live pets, health moving by as much", function()
  local w = run("ALLY_PET")
  local g = park(w, GRUNT, 60, 60)
  w.ent.damage[g] = 0
  step(w)
  local h = hound(w)
  Effect.damage(w, g, h, 300, 0)
  eq(w.ent.hp[h] .. "/" .. w.ent.maxHp[h], "700/1000", "hurt")
  own(w, 901)
  eq(w.ent.hp[h] .. "/" .. w.ent.maxHp[h], "1100/1400", "+40%, and its health moves by as much")
  own(w, 902)
  eq(w.ent.speed[h], 300, "+50% speed")
  eq(reason(w), nil, "a sound snapshot")
  local back = assert(Sim.restore(Sim.snapshot(w)))
  eq(Sim.hash(back), Sim.hash(w), "restored as it was")
  w.ent.maxHp[h] = 1500
  eq(reason(w), "snapshot pet out of range", "a max health its modifiers do not give")
  w.ent.maxHp[h] = 1400
  w.ent.speed[h] = 200
  eq(reason(w), "snapshot pet out of range", "a speed its modifiers do not give")
  w.ent.speed[h] = 300
  -- A new pet starts with them.
  press(w, 33)
  local f = allies(w, D.ROLE_PET, K_FEL)[1]
  eq(w.ent.hp[f] .. "/" .. w.ent.maxHp[f] .. " " .. w.ent.speed[f], "1400/1400 300", "at the summon")
end)

test("pet Armor: a share of the tower's base Armor plus the pet Armor modifiers, checked on restore", function()
  local w = run("ALLY_PET")
  local g = park(w, GRUNT, 60, 60)
  w.ent.damage[g] = 0
  step(w)
  press(w, 33)
  local h, f = hound(w), allies(w, D.ROLE_PET, K_FEL)[1]
  eq(w.ent.armor[h] .. " " .. w.ent.armor[f], "0 20", "none, and half of 40")
  own(w, 904)
  eq(w.ent.armor[h] .. " " .. w.ent.armor[f], "15 35", "+15 on live pets")
  local _, removed = Effect.damage(w, g, f, 100, 0)
  eq(removed, Effect.reduce(100, 35, 100), "Armor reduces its damage")
  eq(reason(w), nil, "a sound snapshot")
  local back = assert(Sim.restore(Sim.snapshot(w)))
  eq(Sim.hash(back), Sim.hash(w), "restored as it was")
  w.ent.armor[f] = 36
  eq(reason(w), "snapshot pet out of range", "an Armor its modifiers do not give")
  w.ent.armor[f] = -1
  eq(reason(w), "snapshot pet out of range", "a negative Armor")
  w.ent.armor[f] = 35
  w.ent.armor[h] = 0
  eq(reason(w), "snapshot pet out of range", "a pet without its modifier")
  w.ent.armor[h] = 15
  eq(reason(w), nil, "sound again")
  -- A new pet starts with it.
  press(w, 33)
  eq(w.ent.armor[allies(w, D.ROLE_PET, K_FEL)[1]], 35, "at the summon")
end)

test("undying: a buff keeps the pets it names at 1 health while it is up", function()
  local w = run("ALLY_PET")
  local g = park(w, GRUNT, 60, 60)
  w.ent.damage[g] = 0
  step(w)
  local h = hound(w)
  Buff.apply(w, 1)
  local died = Effect.damage(w, g, h, 1000000, 0)
  check(not died, "it does not die")
  eq(w.ent.hp[h] .. " " .. tostring(w.ent.alive[h]), "1 true", "at 1 health")
  for _ = 1, 100 do step(w) end
  check(not Buff.up(w, 1), "the buff is over")
  check(Effect.damage(w, g, h, 10, 0), "then it dies")
end)

test("undying: a pet without the buff's tag dies under it", function()
  local w = run("ALLY_PET_TAGGED")
  local g = park(w, GRUNT, 60, 60)
  w.ent.damage[g] = 0
  step(w)
  press(w, 34)
  local h, p = hound(w), allies(w, D.ROLE_PET, K_HOUNDS)[1]
  Buff.apply(w, 1)
  check(not Effect.damage(w, g, p, 1000000, 0), "the tagged pet lives")
  eq(w.ent.hp[p], 1, "at 1 health")
  check(Effect.damage(w, g, h, 1000000, 0), "the hound dies")
end)

---------------------------------------------------------------------------
-- Ally events

local P_TREANT, P_THICKET, P_BEAR, P_PLAIN = 705, 706, 707, 708
local K_TREANT, K_THICKET, K_BEAR, K_PLAIN = 825, 826, 827, 828

sets.ALLY_EVENTS = base({
  button(2),
  button(35, { act = D.ACT_SUMMON, pet = P_TREANT, count = 1, petCap = 8, sel = false, range = false }),
  button(36, { act = D.ACT_SUMMON, pet = P_THICKET, count = 1, petCap = 8, sel = false, range = false }),
  button(37, { act = D.ACT_SUMMON, pet = P_BEAR, count = 1, petCap = 8, sel = false, range = false }),
  button(38, { act = D.ACT_SUMMON, pet = P_PLAIN, count = 1, petCap = 8, sel = false, range = false }),
  button(39, { act = D.ACT_PLACE, ward = W_BANNER, sel = false, notOnTower = true }),
  -- The bloom: an area centred on the ally that falls.
  { id = 61, act = D.ACT_AREA, passive = 1, cd = 1, radius = 10, power = 10000, origin = D.ORIGIN_TARGET,
    school = D.NATURE },
  { id = 62, act = D.ACT_STRIKE, cd = 20, range = 5, power = 0, school = D.NATURE, sel = NEAR, notOnTower = true },
}, function(c)
  c.tower.placeable = 39
  c.pets = {
    { id = P_TREANT, kind = K_TREANT, hp = 500, speed = 100, reach = 3, life = 400, burst = 1, tags = TREANT },
    { id = P_THICKET, kind = K_THICKET, hp = 500, speed = 100, reach = 3, life = 400, burst = 1 },
    { id = P_BEAR, kind = K_BEAR, hp = 500, speed = 100, reach = 3, tags = TREANT },
    { id = P_PLAIN, kind = K_PLAIN, hp = 500, speed = 100, reach = 3, life = 400 },
  }
  c.wards = { { id = W_BANNER, kind = K_BANNER, hpBp = 1000, life = 300, armorBp = 5000 } }
  c.tower.triggers = {
    { on = D.ON_EXPIRE, tag = TREANT, effect = D.EFF_EXTRA, a = 61, b = 1, c = 10000 },
    { on = D.ON_EXPIRE, effect = D.EFF_COUNTER, a = 1, b = 1 },
    { on = D.ON_ALLY_HIT, effect = D.EFF_REFLECT, b = 5000 },
  }
  c.cards = { { id = 911, kind = D.CARD_TALENT, icon = 1, onPets = TREANT, abilities = { 62 } } }
  c.buffs = { { id = 1, duration = 100, undyingTag = TREANT } }
end)

local function summon(w, id, k, x, y)
  press(w, id)
  local list = allies(w, D.ROLE_PET, k)
  local s = list[#list]
  w.ent.x[s], w.ent.y[s], w.ent.speed[s] = x * SUB, y * SUB, 0
  return s
end

test("burst: a treant killed blooms where it stands; a thicket and a plain pet do not", function()
  local w = run("ALLY_EVENTS")
  local g = park(w, GRUNT, 40, 0)
  w.ent.damage[g] = 0
  local tr = summon(w, 35, K_TREANT, 40, 3)
  local th = summon(w, 36, K_THICKET, -40, 0)
  local pl = summon(w, 38, K_PLAIN, 0, 40)
  local near = park(w, GRUNT, -40, 3)
  w.ent.damage[near] = 0
  Sim.drainEvents(w, function() end)
  local id = w.ent.id[tr]
  check(Effect.damage(w, g, tr, 1000000, 0), "the treant dies")
  local evs = {}
  Sim.drainEvents(w, function(kind, a, b, x, y, v) evs[#evs + 1] = { kind = kind, a = a, b = b, x = x, y = y, v = v } end)
  local bloom = only(evs, "area")
  eq(#bloom, 1, "one bloom")
  eq(bloom[1].b .. " " .. bloom[1].x .. " " .. bloom[1].y, "61 " .. (40 * SUB) .. " " .. (3 * SUB), "centred on it, as it stood")
  eq(damageBy(w, evs)[g], 100, "the grunt beside it takes the bloom")
  local order = {}
  for _, e in ipairs(evs) do
    if e.kind == "area" or (e.kind == "death" and e.a == id) then order[#order + 1] = e.kind end
  end
  eq(table.concat(order, ","), "area,death", "the bloom before it falls")
  eq(w.ctr.value[1], 1, "its expiry triggers ran")
  check(Effect.damage(w, g, th, 1000000, 0), "the thicket dies")
  check(Effect.damage(w, g, pl, 1000000, 0), "the plain pet dies")
  eq(w.ctr.value[1], 2, "the thicket bursts without the treant's tag; the plain pet runs none")
  Sim.drainEvents(w, function(kind) check(kind ~= "area", "no other bloom") end)
end)

test("burst: a treant whose life runs out blooms too; the tag filter reads its tags", function()
  local w = run("ALLY_EVENTS")
  -- A harmless grunt beside each: a bloom with nothing in it shows no area.
  w.ent.damage[park(w, GRUNT, 40, 0)] = 0
  w.ent.damage[park(w, GRUNT, -40, 3)] = 0
  summon(w, 35, K_TREANT, 40, 3)
  summon(w, 36, K_THICKET, -40, 0)
  local blooms = 0
  for _ = 1, 402 do
    for _, e in ipairs(step(w)) do
      if e.kind == "area" and e.b == 61 then blooms = blooms + 1 end
    end
  end
  eq(blooms, 1, "the treant's expiry only")
  eq(w.ctr.value[1], 2, "both expiries ran")
end)

test("burst: an undying treant takes the lethal hit at 1 health and runs no expiry trigger", function()
  local w = run("ALLY_EVENTS")
  local g = park(w, GRUNT, 40, 0)
  w.ent.damage[g] = 0
  local tr = summon(w, 35, K_TREANT, 40, 3)
  Buff.apply(w, 1)
  Sim.drainEvents(w, function() end)
  check(not Effect.damage(w, g, tr, 1000000, 0), "it does not die")
  eq(w.ent.hp[tr], 1, "at 1 health")
  eq(w.ctr.value[1], 0, "no expiry trigger ran")
  Sim.drainEvents(w, function(kind) check(kind ~= "area", "no bloom") end)
end)

test("pet stats: a pet's speed, max health and Armor are checked on restore without pet modifiers", function()
  local w = run("ALLY_EVENTS")
  park(w, GRUNT, 60, 60)
  press(w, 38)
  local p = allies(w, D.ROLE_PET, K_PLAIN)[1]
  eq(reason(w), nil, "a sound snapshot")
  w.ent.speed[p] = 101
  eq(reason(w), "snapshot pet out of range", "a speed its spec does not give")
  w.ent.speed[p] = 100
  w.ent.maxHp[p] = 501
  eq(reason(w), "snapshot pet out of range", "a max health its spec does not give")
  w.ent.maxHp[p] = 500
  w.ent.armor[p] = 1
  eq(reason(w), "snapshot pet out of range", "an Armor its spec does not give")
  w.ent.armor[p] = 0
  eq(reason(w), nil, "sound again")
end)

test("ally hit: a melee hit on a taunting pet reflects half its damage", function()
  local w = run("ALLY_EVENTS")
  local g = park(w, GRUNT, 30, 4)
  local a = park(w, ARCHER, 30, 25)
  local p = summon(w, 38, K_PLAIN, 30, 0)
  Effect.applyTaunt(w, g, p, 200)
  Effect.applyTaunt(w, a, p, 200)
  local took, gave, archerTook = 0, 0, 0
  for _ = 1, 30 do
    for _, e in ipairs(step(w)) do
      if e.kind == "hit" and e.b == w.ent.id[p] and e.a == w.ent.id[g] then gave = gave + math.floor(e.v / 2) end
      if e.kind == "hit" and e.b == w.ent.id[g] then took = took + math.floor(e.v / 2) end
      if e.kind == "hit" and e.b == w.ent.id[a] then archerTook = archerTook + math.floor(e.v / 2) end
    end
  end
  check(gave > 0, "the grunt hits the pet")
  eq(took, 20 * gave / 40, "it takes half of each 40 back")
  eq(archerTook, 0, "an arrow reflects nothing")
end)

test("onPets: a talent's abilities join lifeless pets at once, and pets with a life at their summon", function()
  local w = run("ALLY_EVENTS")
  park(w, GRUNT, 60, 60)
  local tr = summon(w, 35, K_TREANT, 40, 3)
  local bear = summon(w, 37, K_BEAR, -40, 3)
  local pl = summon(w, 38, K_PLAIN, 0, 40)
  own(w, 911)
  eq(T.ownedRow(w, 62, bear) > 0 and 1 or 0, 1, "the bear has it")
  eq(T.ownedRow(w, 62, tr), 0, "the live treant does not")
  eq(T.ownedRow(w, 62, pl), 0, "a pet without the tag does not")
  eq(T.ownedRow(w, 62, w.towerSlot), 0, "nor the tower")
  local fresh = summon(w, 35, K_TREANT, 20, 3)
  check(T.ownedRow(w, 62, fresh) > 0, "a new treant has it")
  -- Held still above; a snapshot holds the speed their spec gives.
  for _, s in ipairs({ tr, bear, pl, fresh }) do w.ent.speed[s] = 100 end
  eq(reason(w), nil, "a sound snapshot")
  local back = assert(Sim.restore(Sim.snapshot(w)))
  eq(Sim.hash(back), Sim.hash(w), "restored as it was")
  -- A row no summon could give it is refused.
  local r = Sim.Abil.add(w, w.spec.abilityIndex[62], pl, 1)
  check(r > 0, "added")
  eq(reason(w), "snapshot ward abilities out of range", "a stray pet row")
end)

test("ward Armor: a share of the tower's base Armor, checked on restore", function()
  local w = run("ALLY_EVENTS")
  local g = park(w, GRUNT, 30, 0)
  w.ent.damage[g] = 0
  local row = rowOf(w, 39)
  w.abl.acc[row] = 0
  Sim.Abil.place(w, row, 30 * SUB, 10 * SUB)
  local b = allies(w, D.ROLE_WARD, K_BANNER)[1]
  eq(w.ent.armor[b], 20, "half of 40")
  local _, removed = Effect.damage(w, g, b, 100, 0)
  eq(removed, Effect.reduce(100, 20, 100), "Armor reduces its damage")
  eq(reason(w), nil, "a sound snapshot")
  w.ent.armor[b] = 21
  eq(reason(w), "snapshot ward armor out of range", "another Armor")
end)

---------------------------------------------------------------------------
-- Replays, restores and allocation

local P_MIXTREANT, K_MIXTREANT = 709, 829
local W_SLOT = 604

-- Walking grunts and archers in waves against a tower that drops traps
-- ahead of them, pulses around its allies, keeps a leashed hound with a
-- growing slot rank and refills taunting treants that bloom, with
-- reflects on ally hits and an undying buff.
sets.ALLY_MIX = base({
  { id = 11, act = D.ACT_DROP, cd = 60, range = 90, school = D.FIRE, ward = W_TRAP, lead = 30, wardCap = 3,
    sel = { { filter = D.F_MARK, param = D.MARK_WALKING, score = D.S_FARTHEST }, { filter = D.F_ANY, score = D.S_DENSE } } },
  { id = 21, act = D.ACT_AREA, cd = 40, origin = D.ORIGIN_ALLY, radius = 15, power = 3000, allies = 2, withTower = 1,
    school = D.NATURE },
  { id = 35, act = D.ACT_SUMMON, cd = 120, school = D.NATURE, pet = P_MIXTREANT, count = 2, petCap = 2, refill = 1 },
  { id = 40, act = D.ACT_BUFF, cd = 300, school = D.NATURE, buff = 1 },
  { id = 32, act = D.ACT_SUMMON, cd = 200, school = D.NATURE, pet = P_HOUND, petCap = 1, refill = 1, notOnTower = true },
  { id = 41, act = D.ACT_STRIKE, cd = 20, range = 4, power = 5000, school = D.PHYSICAL, sel = NEAR, notOnTower = true },
  { id = 51, act = D.ACT_AREA, cd = 1000, radius = 6, power = 10000, school = D.FIRE, notOnTower = true },
  { id = 61, act = D.ACT_AREA, passive = 1, cd = 1, radius = 10, power = 10000, origin = D.ORIGIN_TARGET,
    school = D.NATURE },
  { id = 63, act = D.ACT_STRIKE, cd = 30, range = 5, power = 2000, school = D.NATURE, tauntTicks = 60, sel = NEAR,
    notOnTower = true },
}, function(c)
  c.tower.totems = { W_SLOT }
  c.wards = {
    { id = W_TRAP, kind = K_TRAP, hpBp = 1000, trip = 6, tripLife = 30, life = 2000, abilities = { 51 } },
    { id = W_SLOT, kind = 810, hpBp = 1000, elem = D.FIRE_ELEM, rankReset = 1, growWaves = 2, abilities = { 32 } },
  }
  c.pets = {
    { id = P_HOUND, kind = K_HOUND, hp = 3000, speed = 200, reach = 3, leash = 70, abilities = { 41 },
      sel = { { filter = D.F_NOMARK, param = D.MARK_CASTER }, { filter = D.F_ANY } } },
    { id = P_MIXTREANT, kind = K_MIXTREANT, hp = 400, speed = 150, reach = 4, life = 500, burst = 1, tags = TREANT,
      abilities = { 63 } },
  }
  c.buffs = { { id = 1, duration = 60, undyingTag = TREANT } }
  c.tower.mods[#c.tower.mods + 1] = { stat = D.M_PET_HP, tag = TREANT, value = 2000 }
  c.tower.triggers = {
    { on = D.ON_EXPIRE, tag = TREANT, effect = D.EFF_EXTRA, a = 61, b = 1, c = 10000 },
    { on = D.ON_ALLY_HIT, effect = D.EFF_REFLECT, b = 3000 },
  }
  c.enemies[1].hp, c.enemies[2].hp, c.enemies[3].hp = 3000, 2000, 2500
  c.enemies[2].damage = 30
  c.waves = {}
  for k = 1, 8 do
    c.waves[k] = { at = (k - 1) * 300, groups = {
      { enemy = 2, count = 6, every = 15, delay = 0 },
      { enemy = 3, count = 5, every = 20, delay = 5 },
      { enemy = 4, count = 2, every = 50, delay = 10 },
    } }
  end
end)

local function play(w, limit, each)
  while w.status == "running" and w.tick < limit do
    Sim.step(w)
    if each then each(w) end
  end
  return w
end

test("allies: replays agree and restores continue bit-identically", function()
  local LIMIT = 2500
  local a, b = play(run("ALLY_MIX", 5), LIMIT), play(run("ALLY_MIX", 5), LIMIT)
  eq(Sim.hash(a), Sim.hash(b), "same seed, same run")
  check(a.status ~= "faulted", "the run stands")
  local seen = T.firedIds(run("ALLY_MIX", 5), LIMIT)
  for _, id in ipairs({ 11, 21, 35, 32, 41, 51, 61, 63 }) do check(seen[id], "ability " .. id .. " fires") end
  local hashes, snaps, kinds, rank = {}, {}, {}, 0
  play(run("ALLY_MIX", 6), LIMIT, function(w)
    hashes[w.tick] = Sim.hash(w)
    Sim.drainEvents(w, function(kind, ea, eb)
      kinds[kind] = true
      if kind == "hit" and eb == ea then kinds.self = true end
    end)
    if w.elem.rank[D.FIRE_ELEM] > rank then rank = w.elem.rank[D.FIRE_ELEM] end
    if w.tick % 97 == 11 then snaps[#snaps + 1] = Sim.snapshot(w) end
  end)
  check(kinds.taunt and kinds.expire and kinds.death, "taunts, expiries and deaths")
  check(rank >= 3, "the slot grew to rank " .. rank)
  check(#snaps >= 10, "snapshots: " .. #snaps)
  for _, snap in ipairs(snaps) do
    local w = assert(Sim.restore(snap))
    eq(Sim.snapshot(w), snap, "re-snapshot")
    play(w, math.min(w.tick + 150, LIMIT), function(x) eq(Sim.hash(x), hashes[x.tick], "restored, tick " .. x.tick) end)
  end
end, nil, 10)

test("allies: step() allocates nothing at 400 enemies", function()
  local w = run("ALLY_MIX", 3)
  for _ = 1, 40 do Sim.step(w) end
  for i = 1, 400 do World.spawnEnemy(w, (i % 3) + 1, (i * 53) % 256) end
  for _ = 1, 40 do Sim.step(w) end
  local kb = T.allocatedKB(function()
    for _ = 1, 300 do if w.status == "running" then Sim.step(w) end end
  end)
  check(kb == 0, ("step allocated %.3f KB over 300 ticks"):format(kb))
  eq(w.cache.trq.dropped, 0, "no trigger dropped")
  eq(w.cache.delayDropped, 0, "no delayed action dropped")
end)

---------------------------------------------------------------------------
-- Compile checks

test("allies: compile checks", function()
  local function drop(more, extra)
    return base({ button(11, { act = D.ACT_DROP, ward = W_POST }), button(2) }, function(c)
      c.wards = {
        { id = W_POST, kind = K_POST, hpBp = 1000, life = 100 },
        { id = W_SLOT, kind = 810, hpBp = 1000, elem = D.FIRE_ELEM },
      }
      merge(c.abilities[1], more)
      if extra then extra(c) end
    end)
  end
  accepts(drop({ lead = 200, wardCap = 8, minRange = 10 }), "a drop with every field")
  rejects(drop({ lead = 201 }), "content field lead out of range")
  rejects(drop({ wardCap = 9 }), "content field wardCap out of range")
  rejects(drop({ wardCap = 0 }), "content field wardCap out of range")
  rejects(drop({ ward = 0 }), "a drop needs a ward")
  rejects(drop({ ward = W_SLOT }), "a placed ward has no element")
  rejects(drop({ sel = false }), "a targeted ability needs a selector")
  rejects(drop({ range = 0 }), "a targeted ability needs a range")
  rejects(drop({ manual = 1 }), "a drop is never manual")
  rejects(drop({}, function(c) c.tower.abilities, c.tower.ultimate = { 2 }, 11 end), "a drop is never manual")
  rejects(drop({}, function(c) c.abilities[2].lead = 10 end), "a lead and a ward cap need a drop")
  rejects(drop({}, function(c) c.abilities[2].wardCap = 2 end), "a lead and a ward cap need a drop")
  rejects(drop({}, function(c)
    c.tower.abilities = { 2 }
    c.pets = { { id = 701, kind = 821, hp = 10, speed = 10, reach = 5, abilities = { 11 } } }
  end), "only the tower and its slot wards drop wards")
  accepts(drop({}, function(c)
    c.tower.triggers = { { on = D.ON_CAST, ability = 11, mark = D.MARK_WALKING, effect = D.EFF_STATUS, a = 1 } }
  end), "a cast trigger aimed at a drop's target")
  -- Areas on the allies.
  local function area(more)
    local a = button(21, { act = D.ACT_AREA, origin = D.ORIGIN_ALLY, radius = 15, sel = false })
    merge(a, more)
    return base({ a, button(2) })
  end
  accepts(area({ allies = 16, withTower = 1 }), "16 allies and the tower")
  rejects(area({ allies = 17 }), "content field allies out of range")
  rejects(area({ allies = 0 }), "content field allies out of range")
  rejects(area({ withTower = 2 }), "content field withTower out of range")
  rejects(area({ origin = 0, allies = 2 }), "allies and the tower need an area on the allies")
  rejects(area({ origin = 0, withTower = 1 }), "allies and the tower need an area on the allies")
  rejects(base({ button(2, { origin = D.ORIGIN_ALLY }) }), "only an area has an origin")
  -- Pets.
  local function pet(more, extra)
    return base({ button(2), button(31, { act = D.ACT_SUMMON, pet = 701, sel = false, range = false }) }, function(c)
      c.pets = { { id = 701, kind = 821, hp = 10, speed = 10, reach = 5 } }
      merge(c.pets[1], more)
      if extra then extra(c) end
    end)
  end
  accepts(pet({ leash = 140, burst = 1, tags = TREANT, sel = { { filter = D.F_ELITE }, { filter = D.F_MARK,
    param = D.MARK_CASTER, nomark = D.MARK_BOSS, hold = 1 }, { filter = D.F_ANY } } }), "every pet field")
  rejects(pet({ leash = 141 }), "content field leash out of range")
  rejects(pet({ burst = 2 }), "content field burst out of range")
  rejects(pet({ sel = { { filter = 1 }, { filter = 1 }, { filter = 1 }, { filter = 1 } } }),
    "at most three selector stages")
  rejects(pet({ sel = { { filter = D.F_ANY, score = D.S_HPMAX } } }),
    "a pet takes the nearest enemy and no buff skips its stages")
  rejects(pet({ sel = { { filter = D.F_ANY, buff = 1 } } }), "a pet takes the nearest enemy and no buff skips its stages")
  rejects(pet({ sel = { { filter = D.F_MARK } } }), "a mark stage needs a mark")
  rejects(pet({}, function(c) c.abilities[1].refill = 1 end), "a refill needs a summon")
  accepts(pet({}, function(c) c.abilities[2].refill = 1 end), "a refilling summon")
  for _, stat in ipairs({ D.M_LEASH, D.M_MOVE, D.M_PET_HP, D.M_PET_ARMOR }) do
    accepts(pet({ leash = 50 }, function(c) c.tower.mods = { { stat = stat, tag = D.TAG_PET, value = 100 } } end),
      "stat " .. stat)
    accepts(pet({ leash = 50 }, function(c) c.tower.mods = { { stat = stat, value = 100 } } end),
      "stat " .. stat .. " on every pet")
    rejects(pet({ leash = 50 }, function(c) c.tower.mods = { { stat = stat, school = D.FIRE, value = 100 } } end),
      "a pet modifier has no school")
    -- It reaches some pet: one carrying its tag, with a leash for a leash
    -- modifier.
    rejects(pet({ leash = 50 }, function(c) c.tower.mods = { { stat = stat, tag = TREANT, value = 100 } } end),
      "a pet modifier reaches no pet")
    rejects(base({ button(2) }, function(c)
      c.cards = { { id = 901, kind = D.CARD_TALENT, icon = 1, mods = { { stat = stat, value = 100 } } } }
    end), "a pet modifier reaches no pet")
  end
  rejects(pet({}, function(c) c.tower.mods = { { stat = D.M_LEASH, value = 10 } } end),
    "a pet modifier reaches no pet")
  accepts(pet({ armorBp = 100000 }), "a pet's whole share of the tower's Armor")
  rejects(pet({ armorBp = 100001 }), "content field armorBp out of range")
  rejects(pet({}, function(c) c.buffs = { { id = 1, duration = 10, undyingTag = 3 } } end),
    "undyingTag must be a single bit")
  accepts(pet({ tags = TREANT }, function(c) c.buffs = { { id = 1, duration = 10, undyingTag = TREANT } } end),
    "an undying tag a pet carries")
  accepts(pet({}, function(c)
    c.wards = { { id = W_POST, kind = K_POST, hpBp = 1000, life = 100, tags = TREANT } }
    c.buffs = { { id = 1, duration = 10, undyingTag = TREANT } }
  end), "an undying tag a ward carries")
  rejects(pet({}, function(c) c.buffs = { { id = 1, duration = 10, undyingTag = TREANT } } end),
    "no ward or pet carries the undying tag")
  -- Ward fields.
  local function ward(more)
    return base({ button(2) }, function(c)
      c.wards = { { id = W_SLOT, kind = 810, hpBp = 1000, elem = D.FIRE_ELEM } }
      merge(c.wards[1], more)
    end)
  end
  accepts(ward({ armorBp = 100000, burst = 1, rankReset = 1, growWaves = 100 }), "every ward field")
  rejects(ward({ armorBp = 100001 }), "content field armorBp out of range")
  rejects(ward({ growWaves = 101, rankReset = 1 }), "content field growWaves out of range")
  rejects(ward({ growWaves = 3 }), "a slot's growth starts from a rank reset")
  rejects(ward({ rankReset = 1, life = 100 }), "a rank reset or growth needs a slot ward that stands until replaced")
  rejects(ward({ rankReset = 1, elem = 0 }), "a rank reset or growth needs a slot ward that stands until replaced")
  -- Triggers.
  local function trig(t)
    return pet({}, function(c) c.tower.triggers = { t } end)
  end
  accepts(trig({ on = D.ON_ALLY_HIT, mark = D.MARK_CASTER, effect = D.EFF_REFLECT, b = 100 }), "an ally hit reflects")
  rejects(trig({ on = D.ON_ALLY_HIT, tag = D.TAG_SPELL, effect = D.EFF_COUNTER, a = 1, b = 1 }),
    "this event has no ability to match")
  rejects(trig({ on = D.ON_ALLY_HIT, school = D.FIRE, effect = D.EFF_COUNTER, a = 1, b = 1 }),
    "a school filter needs an ability or a status")
  rejects(trig({ on = D.ON_ALLY_HIT, effect = D.EFF_ECHO, a = 1, b = 1 }), "this event has no ability to repeat")
  accepts(trig({ on = D.ON_EXPIRE, tag = D.TAG_PET, effect = D.EFF_COUNTER, a = 1, b = 1 }), "an expiry on a pet tag")
  rejects(trig({ on = D.ON_EXPIRE, tag = TREANT, effect = D.EFF_COUNTER, a = 1, b = 1 }),
    "no ward or pet carries this tag")
  -- Cards that add to pets.
  local function card(more, extra)
    return pet({ tags = TREANT }, function(c)
      c.abilities[3] = { id = 62, act = D.ACT_STRIKE, cd = 20, range = 5, school = D.NATURE, sel = NEAR }
      c.cards = { { id = 911, kind = D.CARD_TALENT, icon = 1, onPets = TREANT, abilities = { 62 } } }
      merge(c.cards[1], more)
      if extra then extra(c) end
    end)
  end
  accepts(card({}), "a talent that adds to pets")
  rejects(card({ onPets = 3 }), "a card's pet tag must be a single bit")
  rejects(card({ onPets = TREANT * 2 }), "a card's pet tag no pet carries")
  rejects(card({ abilities = false }), "a talent adds abilities to pets")
  rejects(card({ kind = D.CARD_STAT }), "a talent adds abilities to pets")
  rejects(card({}, function(c) c.abilities[3].range = 4 end), "a pet stops beyond its ability's range")
  rejects(card({}, function(c)
    c.wards = { { id = W_SLOT, kind = 810, hpBp = 1000, elem = D.FIRE_ELEM } }
    c.cards[1].onWard = W_SLOT
  end), "a talent adds abilities to pets")
end)
