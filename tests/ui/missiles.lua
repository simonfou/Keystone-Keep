-- The missiles of UI/Bolts.lua on a real board of the mock client: what
-- flies from the tower to the enemy an ability hits, on Forever. The
-- tracers are in tests/ui/bolts.lua, the missiles' cost in
-- tests/ui/budget.lua.
-- Intent, for every test here: a player asked to see the spells as they are
-- cast, and chose to see each spell's projectile fly from the tower to its
-- target as a flat picture of the client's own art, in place of the small
-- square, on Forever. They then saw the squares left in the game and called
-- them yellow pixels: none of the tower's attacks sends one there.

local T = ...
local Sim, Content = T.Sim, T.ns.Content
local test, eq, check = T.test, T.eq, T.check
local played, untilEvent, middleOf = T.Board.played, T.Board.untilEvent, T.Board.middleOf

local UNIT = 256
-- The longest a missile may fly: past it, it would land well after its hit.
local LONGEST = 0.3
local POOL = 12
-- Abilities: the Hunter's own shot, Arcane Shot, Multi-Shot and Volley's
-- pulse; the Warrior's Mortal Strike; Righteous Hammer; Prayer of Mending;
-- the Shaman's Chain Lightning; the Rogue's Shuriken Toss and Eviscerate;
-- and those that deal no damage as they land, the Hunter's Serpent Sting,
-- Concussive Shot, Hunter's Mark and Explosive Trap; and Raptor Strike.
local AUTO_SHOT, ARCANE_SHOT, MULTI_SHOT, VOLLEY = 3001, 3052, 3051, 3056
local MORTAL_STRIKE, RIGHTEOUS_HAMMER, MENDING, CHAIN_LIGHTNING = 1012, 2065, 5044, 10
local SHURIKEN_TOSS, EVISCERATE = 4063, 4003
local SERPENT_STING, CONCUSSIVE_SHOT, HUNTERS_MARK, EXPLOSIVE_TRAP = 3057, 3058, 3053, 3060
local RAPTOR_STRIKE = 3066
-- The farthest a pet's bite reaches: the Succubus's lash, the longest.
local BITE = 8 * UNIT
-- The client's picture of an arrow, Spells\arrow2: its nose is the middle
-- of its left edge.
local ARROW = 240791
-- Particles\green_glow3, which Serpent Sting's arrow alone of the Hunter's
-- shots glows with.
local GREEN_GLOW = 165426

local function near(a, b, slack, what)
  check(math.abs(a - b) <= slack, ("%s: %.3f, expected %.3f"):format(what, a, b))
end

-- The missiles' pictures showing on the board, those of file if given: they
-- lie over the enemies and under the impacts, in sublevels of their own.
local function pictures(c, ns, file)
  local out = {}
  for _, r in ipairs(c.regions) do
    if r.kind == "Texture" and c.under(r, ns.Board.frame) and r:IsVisible() and r.layer == "OVERLAY"
      and r.sublevel and r.sublevel < -5 and (not file or r.file == file) then
      out[#out + 1] = r
    end
  end
  return out
end

-- Where the middle of picture r's left edge is drawn, in px from the
-- board's centre, read back from its texture coordinates.
local function noseOf(c, ns, r)
  local l, rt, b, t = T.Board.box(c, ns, { r })
  local ulx, uly, llx, lly, urx, ury = unpack(r.texCoord)
  local ax, ay, bx, by = urx - ulx, ury - uly, llx - ulx, lly - uly
  local dx, dy = -ulx, 0.5 - uly
  local det = ax * by - ay * bx
  local across, down = (dx * by - dy * bx) / det, (ax * dy - ay * dx) / det
  return l + across * (rt - l), t - down * (t - b)
end

-- The small yellow squares showing on the board: a tracer, or the flash
-- where a shot leaves from. A hit's own spark is paler.
local function squares(c, ns)
  local n = 0
  for _, r in ipairs(c.regions) do
    local rgb = r.kind == "Texture" and r.color
    if rgb and rgb[1] > 0.9 and rgb[2] > 0.8 and rgb[3] < 0.6 and c.under(r, ns.Board.frame) and r:IsVisible() then
      local left, right, bottom, top = T.sides(c, r)
      if right - left < 5 and top - bottom < 5 then n = n + 1 end
    end
  end
  return n
end

-- Whether ability as strikes one enemy, or jumps from it.
local function strikes(as)
  local Defs = Sim.Defs
  return as.act == Defs.ACT_STRIKE or as.act == Defs.ACT_CHAIN or as.act == Defs.ACT_INTERRUPT
end

-- Whether it does so from afar: neither a melee ability nor a pet's bite.
local function ranged(as)
  local Defs, hasBit = Sim.Defs, Sim.Int.hasBit
  return strikes(as) and not hasBit(as.tags, Defs.TAG_MELEE)
    and not (hasBit(as.tags, Defs.TAG_PET) and as.range <= BITE)
end

local function eachFlies(class)
  local own = Content.missileOf[class] or {}
  local s = T.Board.still(class, nil, 1)
  local Bolts = s.ns.Bolts
  local tried = 0
  for id in pairs(own) do check(s.w.spec.abilityIndex[id], id .. " is one of the class's abilities") end
  for _, as in ipairs(s.w.spec.abilities) do
    local id = as.id
    if own[id] or own[id] == nil and ranged(as) then
      tried = tried + 1
      if as.act == Sim.Defs.ACT_AREA then
        local foe, ent = s.foes[1], s.w.ent
        -- At its edge: the board draws the token of an enemy that near the
        -- tower farther out.
        ent.x[foe], ent.y[foe] = 0, as.radius
        s.ns.Board.onEvent("area", s.tower, id, 0, 0, as.radius)
        s.ns.Board.onEvent("hit", s.tower, s.id(1), ent.x[foe], ent.y[foe], 20)
      else
        s.strike(1, id)
      end
      s.render(0)
      eq(Bolts.flying(), 1, id .. ": missiles")
      eq(Bolts.live(), 0, id .. ": tracers")
      eq(squares(s.c, s.ns), 0, id .. ": yellow squares")
      check(#pictures(s.c, s.ns) > 0, id .. ": it shows")
      s.render(0.12)
      eq(Bolts.flying(), 1, id .. ": still on its way when a tracer would have landed")
      s.render(LONGEST - 0.12)
      eq(Bolts.flying(), 0, id .. ": landed")
      eq(#pictures(s.c, s.ns), 0, id .. ": pictures once it has landed")
    elseif strikes(as) or as.act == Sim.Defs.ACT_DROP then
      s.strike(1, id)
      -- A burn's tick on the same enemy, before the board draws.
      s.hit(1)
      s.render(0)
      eq(Bolts.flying() + Bolts.live(), 0, id .. ": in flight from what flies nothing")
      s.render(1)
    end
  end
  check(tried > 0, "it has some")
end

for _, class in ipairs(Content.classes) do
  test(class .. ": missiles: each attack from afar flies one to the enemy it hits, alone, and it lands soon after",
    function() eachFlies(class) end, class, 0.5)
end

test("missiles: an attack whose spell has none in the game flies a bolt of its school", function()
  -- A picture of each school's, by the client's name for it.
  for _, one in ipairs({
    { "WARRIOR", 1024, 948001, "Heroic Throw", "flare" },
    { "DRUID", 9024, 165426, "Insect Swarm", "green_glow3" },
    { "MAGE", 7046, 166449, "Scorch", "lavalump2" },
    { "SHAMAN", 13, 166914, "Frost Shock", "snowflake2" },
    { "PRIEST", 5001, 166977, "Smite", "starflashyellowa" },
    { "WARLOCK", 8020, 8533006, "Corruption", "deathcoil_missile" },
    { "MAGE", 7021, 949743, "Arcane Blast", "star5tga" },
  }) do
    local s = T.Board.still(one[1], nil, 1)
    s.strike(1, one[2])
    s.render(0)
    eq(#pictures(s.c, s.ns, one[3]), 1, one[4] .. "'s pictures of " .. one[5])
  end
end, nil, 1.5)

-- Intent: in the game, Serpent Sting and Concussive Shot sent no arrow
-- while the Hunter's other shots did.
test("missiles: in a run, each Serpent Sting and Concussive Shot sends one arrow of its own at its enemy", function()
  local c, ns, w, frame = played("HUNTER", { 1978, 5116 })
  local Bolts = ns.Bolts
  local seen = { [SERPENT_STING] = 0, [CONCUSSIVE_SHOT] = 0 }
  for _ = 1, 400 do
    -- What an earlier shot sent is still in flight at the next step.
    Bolts.reset()
    local shots, sting, others, foe = 0, 0, 0, nil
    for _, e in ipairs(frame()) do
      if e.kind == "shot" and seen[e.v] then
        shots, foe = shots + 1, e.b
        if e.v == SERPENT_STING then sting = sting + 1 end
      elseif e.kind == "shot" or e.kind == "area" or e.kind == "arc" then
        others = others + 1
      end
    end
    -- Another ability of the same frame may send its own.
    if shots > 0 and others == 0 then
      seen[SERPENT_STING] = seen[SERPENT_STING] + sting
      seen[CONCUSSIVE_SHOT] = seen[CONCUSSIVE_SHOT] + shots - sting
      eq(Bolts.flying(), shots, "missiles for the frame's shots")
      eq(#pictures(c, ns, ARROW), shots, "arrows")
      eq(#pictures(c, ns, GREEN_GLOW), sting, "green glows, Serpent Sting's")
      local x, y = middleOf(c, ns, foe)
      if shots == 1 and x then
        local nx, ny = noseOf(c, ns, pictures(c, ns, ARROW)[1])
        near(math.atan2(ny, nx), math.atan2(y, x), 0.05, "its way, toward the enemy")
      end
    end
    if seen[SERPENT_STING] >= 3 and seen[CONCUSSIVE_SHOT] >= 2 then return end
  end
  T.fail("the Hunter seldom shot them alone")
end, nil, 1)

test("missiles: a shot that deals no damage sends one, whatever strikes its enemy next", function()
  local s = T.Board.still("HUNTER", nil, 1)
  for _, after in ipairs({
    { "nothing", function() end, 1 },
    { "a burn", function() s.hit(1) end, 1 },
    { "a melee strike", function() s.strike(1, RAPTOR_STRIKE) end, 1 },
    { "a mark", function() s.strike(1, HUNTERS_MARK) end, 1 },
    { "a trap, then its burn", function() s.strike(1, EXPLOSIVE_TRAP) s.hit(1) end, 1 },
    { "Auto Shot", function() s.strike(1, AUTO_SHOT) end, 2 },
    { "another such shot", function() s.strike(1, CONCUSSIVE_SHOT) end, 2 },
    { "Multi-Shot", function()
      s.ns.Board.onEvent("area", s.tower, MULTI_SHOT, 0, 0, 200 * UNIT)
      s.hit(1)
    end, 2 },
    -- Last: it leaves the board empty.
    { "its death", function()
      local i = s.foes[1]
      s.strike(1, RAPTOR_STRIKE)
      s.ns.Board.onEvent("death", s.id(1), 0, s.w.ent.x[i], s.w.ent.y[i])
      s.w.ent.alive[i] = false
    end, 1 },
  }) do
    s.strike(1, SERPENT_STING)
    after[2]()
    s.render(0)
    eq(s.ns.Bolts.flying(), after[3], after[1] .. ": missiles")
    eq(#pictures(s.c, s.ns, GREEN_GLOW), 1, after[1] .. ": Serpent Sting's")
    s.render(LONGEST)
    s.hit(1)
    s.render(0)
    eq(s.ns.Bolts.flying(), 0, after[1] .. ": missiles once they have landed and a burn has struck")
  end
end, nil, 0.5)

test("missiles: Arcane Shot's arrow flies nose first from the tower to the enemy, whichever way that is", function()
  local s = T.Board.still("HUNTER", nil, 1)
  local ent, foe = s.w.ent, s.foes[1]
  for _, at in ipairs({ { 60, 0 }, { 0, 60 }, { -60, 0 }, { -35, -50 }, { 20, 45 } }) do
    local way = ("toward %d, %d"):format(at[1], at[2])
    ent.x[foe], ent.y[foe] = at[1] * UNIT, at[2] * UNIT
    s.render(1)
    local x, y = middleOf(s.c, s.ns, s.id(1))
    s.strike(1, ARCANE_SHOT)
    s.render(0)
    local arrow = pictures(s.c, s.ns, ARROW)[1]
    check(arrow, "an arrow flies " .. way)
    local nx, ny = noseOf(s.c, s.ns, arrow)
    local gone = (nx * x + ny * y) / (x * x + y * y)
    check(gone >= 0 and gone < 0.35, ("it leaves from the tower %s: %.2f of the way"):format(way, gone))
    for _ = 1, 3 do
      s.render(0.05)
      nx, ny = noseOf(s.c, s.ns, arrow)
      local far = (nx * x + ny * y) / (x * x + y * y)
      check(far > gone + 0.1 and far < 1, ("it nears the enemy %s: %.2f of the way, from %.2f"):format(way, far, gone))
      near(nx, far * x, 0.5, "its nose on the line to the enemy, x, " .. way)
      near(ny, far * y, 0.5, "its nose on the line to the enemy, y, " .. way)
      gone = far
    end
    local l, r, b, t = T.Board.box(s.c, s.ns, { arrow })
    check((nx - (l + r) / 2) * x + (ny - (b + t) / 2) * y > 0, "its nose leads " .. way)
  end
end, nil, 0.5)

test("missiles: in a run, Multi-Shot sends an arrow to each enemy it hits", function()
  local c, ns, w, frame = played("HUNTER", { 75, 2643 })
  local tower = w.ent.id[w.towerSlot]
  local Bolts = ns.Bolts
  local real = Bolts.onEvent
  -- From Multi-Shot's area to the next shot, whose hit is its own.
  local from, hit, n, sent, most = false, {}, 0, 0, 0
  Bolts.onEvent = function(kind, a, b, x, y, v, ...)
    local before = Bolts.flying()
    real(kind, a, b, x, y, v, ...)
    if kind == "area" and b == MULTI_SHOT then
      from, hit, n, sent = true, {}, 0, 0
    elseif kind == "area" or kind == "shot" then
      from = false
    elseif from and kind == "hit" and a == tower then
      if not hit[b] then hit[b], n = true, n + 1 end
      sent = sent + Bolts.flying() - before
    end
  end
  for _ = 1, 40 do
    untilEvent(frame, w, function(e) return e.kind == "area" and e.b == MULTI_SHOT end, "Multi-Shot")
    eq(sent, n, "missiles for its hits")
    check(#pictures(c, ns, ARROW) >= n, "each is an arrow")
    most = math.max(most, n)
    if most >= 3 then return end
  end
  T.fail("no Multi-Shot hit three enemies")
end, nil, 1)

test("missiles: in a run, Volley sends one from the tower to each place it rains on", function()
  local c, ns, w, frame = played("HUNTER", { 1510 })
  local Bolts = ns.Bolts
  local seen
  local real = Bolts.onEvent
  Bolts.onEvent = function(kind, a, b, x, y, v, ...)
    local before = Bolts.flying()
    real(kind, a, b, x, y, v, ...)
    if kind == "area" and b == VOLLEY then seen = Bolts.flying() - before end
  end
  local area = untilEvent(frame, w, function(e) return e.kind == "area" and e.b == VOLLEY end, "Volley's pulse")
  check(area.x ~= 0 or area.y ~= 0, "it rains away from the tower")
  eq(seen, 1, "missiles for the pulse")
  check(#pictures(c, ns) > 0, "it shows")
end, nil, 1)

test("missiles: in a run, Righteous Hammer throws one hammer, and its splash none", function()
  local _, ns, w, frame = played("PALADIN", { 407632 })
  local splashes = 0
  local Bolts = ns.Bolts
  local real, before = Bolts.onEvent, 0
  Bolts.onEvent = function(kind, a, b, x, y, v, ...)
    if kind == "shot" and v == RIGHTEOUS_HAMMER then before = Bolts.flying() end
    real(kind, a, b, x, y, v, ...)
  end
  for _ = 1, 5 do
    untilEvent(frame, w, function(e, after)
      if e.kind == "area" and e.b == RIGHTEOUS_HAMMER then
        splashes = splashes + 1
        check(after and after.kind == "hit", "the splash hits")
        return true
      end
    end, "Righteous Hammer's splash")
    eq(Bolts.flying() - before, 1, "missiles for the throw and its splash")
  end
  eq(splashes, 5, "splashes")
end, nil, 1)

test("missiles: Prayer of Mending's light and Chain Lightning fly on from each enemy to the next", function()
  for class, id in pairs({ PRIEST = MENDING, SHAMAN = CHAIN_LIGHTNING }) do
    local s = T.Board.still(class, nil, 3)
    local Board, ent = s.ns.Board, s.w.ent
    local function place(k) return ent.x[s.foes[k]], ent.y[s.foes[k]] end
    s.strike(1, id)
    for k = 2, 3 do
      local x, y = place(k - 1)
      Board.onEvent("arc", s.id(k - 1), s.id(k), x, y, id)
      x, y = place(k)
      Board.onEvent("hit", s.tower, s.id(k), x, y, 20)
    end
    s.render(0)
    eq(s.ns.Bolts.flying(), 3, class .. ": missiles")
    eq(s.ns.Bolts.live(), 0, class .. ": tracers")
  end
end, nil, 0.7)

test("missiles: an enemy's shot keeps its tracer, and a strike at arm's length sends nothing", function()
  local s = T.Board.still("HUNTER", nil, 1)
  local Bolts = s.ns.Bolts
  s.ns.Board.onEvent("shot", s.id(1), s.tower, s.w.ent.x[s.foes[1]], s.w.ent.y[s.foes[1]], 0)
  s.ns.Board.onEvent("hit", s.id(1), s.tower, 0, 0, 20)
  s.render(0)
  eq(Bolts.live(), 1, "tracers")
  eq(Bolts.flying(), 0, "missiles")
  s = T.Board.still("WARRIOR", nil, 1)
  s.strike(1, MORTAL_STRIKE)
  s.render(0)
  eq(s.ns.Bolts.live() + s.ns.Bolts.flying(), 0, "in flight from a melee strike")
end, nil, 0.8)

-- Intent: a review of the missiles found darts and shadow bolts flying from
-- pets that bite at contact and from what a melee blow sets off.
test("missiles: a pet's bite and a proc on a melee blow send nothing, a pet's bolt flies", function()
  for class, ids in pairs({
    -- Wolf Bite, Boar Gore, the training bite, the hawks' talons.
    HUNTER = { 3021, 3023, 3009, 3042 },
    -- The Voidwalker's hit, the Succubus's lash, the Felguard's cleave, the
    -- Infernal's slam.
    WARLOCK = { 8044, 8046, 8051, 8014 },
    -- Deadly and Instant Poison, Envenom, Riposte.
    ROGUE = { 4020, 4021, 4027, 4042 },
    -- The hits of the Seals of Righteousness, Fury and Command.
    PALADIN = { 2021, 2023, 2025 },
    -- Flametongue.
    SHAMAN = { 27 },
  }) do
    local s = T.Board.still(class, nil, 1)
    for _, id in ipairs(ids) do
      s.strike(1, id)
      s.render(0)
      eq(s.ns.Bolts.flying() + s.ns.Bolts.live(), 0, class .. " " .. id .. ": in flight")
      eq(squares(s.c, s.ns), 0, class .. " " .. id .. ": yellow squares")
    end
  end
  -- The Imp's Firebolt, the wild imps', the Doomguard's bolt.
  local s = T.Board.still("WARLOCK", nil, 1)
  for k, id in ipairs({ 8041, 8056, 8011 }) do
    s.strike(1, id)
    eq(s.ns.Bolts.flying(), k, id .. ": missiles in flight")
  end
end, nil, 2)

-- Intent: the review found that a melee strike of the same tick as Shuriken
-- Toss or Multi-Shot sent one of its shurikens or arrows.
test("missiles: Shuriken Toss sends one to each enemy it hits, and none to what is struck after it", function()
  local s = T.Board.still("ROGUE", nil, 4)
  local ent, Board, Bolts = s.w.ent, s.ns.Board, s.ns.Bolts
  local reach = 21 * UNIT
  for k, at in ipairs({ { 15, 0 }, { 0, 21 }, { -10, -10 }, { 0, -22 } }) do
    ent.x[s.foes[k]], ent.y[s.foes[k]] = at[1] * UNIT, at[2] * UNIT
  end
  local function hit(k) Board.onEvent("hit", s.tower, s.id(k), ent.x[s.foes[k]], ent.y[s.foes[k]], 20) end
  Board.onEvent("area", s.tower, SHURIKEN_TOSS, 0, 0, reach)
  hit(1)
  hit(2)
  eq(Bolts.flying(), 2, "shurikens for its two hits")
  hit(4)
  eq(Bolts.flying(), 2, "shurikens after a hit out of its reach")
  s.strike(3, EVISCERATE)
  eq(Bolts.flying(), 2, "shurikens after a melee strike in its reach")
end, nil, 0.5)

-- Intent: at a low frame rate, an arrow flew at a burning enemy Multi-Shot
-- had not hit, because the area came in an earlier step drawn in the same
-- frame.
test("missiles: a burn's tick a step after an area sends none, however many steps one render draws", function()
  T.Board.severalSteps(function() return T.Board.still("HUNTER", nil, 2) end, function(s, n)
    if n == 1 then
      Sim.World.pushEvent(s.w, "area", s.tower, MULTI_SHOT, 0, 0, 200 * UNIT)
      s.simHit(1)
    else
      s.simHit(2)
    end
  end, function(s, what)
    local arrows = pictures(s.c, s.ns, ARROW)
    eq(#arrows, 1, what .. ": arrows")
    local nx, ny = noseOf(s.c, s.ns, arrows[1])
    local x, y = middleOf(s.c, s.ns, s.id(1))
    near(math.atan2(ny, nx), math.atan2(y, x), 0.01, what .. ": its way, toward the enemy the area hit")
  end)
end, nil, 0.8)

-- The first of these ways has not drawn the enemy before it is shot, as when
-- one splits off another between two renders.
test("missiles: a burn's tick a step after a shot that deals no damage sends no second one", function()
  T.Board.severalSteps(function() return T.Board.still("HUNTER", nil, 1) end, function(s, n)
    if n == 1 then
      Sim.World.pushEvent(s.w, "shot", s.tower, s.id(1), 0, 0, SERPENT_STING)
    else
      s.simHit(1)
    end
  end, function(s, what)
    eq(s.ns.Bolts.flying(), 1, what .. ": missiles")
    eq(#pictures(s.c, s.ns, GREEN_GLOW), 1, what .. ": Serpent Sting's")
  end)
end, nil, 0.8)

-- Intent: the review found that a missile in flight when the run is held or
-- ends stayed on the board, under the overlay.
test("missiles: a pause and a run's end leave none on the board, nor a tracer", function()
  local function stops(era, how, stop)
    local c, ns, w, frame = played("HUNTER", nil, nil, era)
    local Bolts = ns.Bolts
    untilEvent(frame, w, function(e) return e.kind == "shot" and e.v == AUTO_SHOT end, "a shot")
    check((era and Bolts.live() or Bolts.flying()) > 0, how .. ": one is in flight")
    stop(ns, w)
    -- Shorter than the flight, longer than a tick.
    c.frame(0.05)
    eq(Bolts.flying(), 0, how .. ": missiles")
    eq(Bolts.live(), 0, how .. ": tracers")
    eq(#pictures(c, ns), 0, how .. ": pictures")
  end
  for _, era in ipairs({ false, true }) do
    stops(era, "paused", function(ns) ns.Driver.pause("user") end)
    for _, status in ipairs({ "won", "lost" }) do
      stops(era, status, function(ns, w)
        -- A run ends inside a tick.
        local step = ns.Sim.step
        ns.Sim.step = function(world)
          step(world)
          w.status = status
        end
      end)
    end
  end
end, nil, 1.5)

test("missiles: a crowd's shots show twelve at once, the latest, and a new run starts with none", function()
  local s = T.Board.still("HUNTER", nil, 1)
  local ent, foe = s.w.ent, s.foes[1]
  -- The first goes up, the twelve after it down.
  for k = 0, POOL do
    ent.x[foe], ent.y[foe] = 0, (k == 0 and 60 or -60) * UNIT
    s.strike(1, AUTO_SHOT)
  end
  s.render(0.1)
  s.render(0.1)
  local arrows = pictures(s.c, s.ns, ARROW)
  eq(#arrows, POOL, "arrows")
  for _, r in ipairs(arrows) do
    local _, ny = noseOf(s.c, s.ns, r)
    check(ny < 0, "each is one of the last twelve")
  end
  s.ns.Board.reset()
  eq(#pictures(s.c, s.ns), 0, "pictures after a reset")
  eq(s.ns.Bolts.flying(), 0, "missiles after a reset")
end, nil, 0.4)

test("missiles: Classic Era keeps the tracer", function()
  local s = T.Board.still("HUNTER", true, 1)
  s.strike(1, ARCANE_SHOT)
  s.render(0)
  eq(s.ns.Bolts.live(), 1, "tracers")
  eq(squares(s.c, s.ns), 2, "yellow squares: the tracer, and the flash where it leaves from")
  eq(#pictures(s.c, s.ns), 0, "pictures")
end, nil, 0.4)
