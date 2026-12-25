-- UI/Impacts.lua on the mock client: what an ability's hit shows on the
-- enemy it lands on, on Forever, the pool's cap, when it all goes, and
-- that Classic Era shows none. Its cost is in tests/ui/budget.lua.
-- Intent, for every test here unless it names another: a player asked to
-- see each spell's effect land on the board's enemies, as flat animated
-- pictures of the client's own art, from a pool of about six that keeps
-- the rarest ability's, on Forever.

local T = ...
local Sim, Content = T.Sim, T.ns.Content
local test, eq, check = T.test, T.eq, T.check
local client, box, ringOf, middleOf = T.Board.client, T.Board.box, T.Board.ringOf, T.Board.middleOf
local played, untilEvent = T.Board.played, T.Board.untilEvent

local UNIT = 256
local STEP = 0.05
-- Druid cards and abilities.
local MOONKIN, MOONFIRE_CARD, MOONFIRE = 24858, 9835, 9023
-- Warrior abilities: the base attack, Mortal Strike, Overpower (triggered,
-- its cooldown 1 in the content), an ultimate's strike (1 too) and
-- Whirlwind, an area around the tower.
local ATTACK, MORTAL_STRIKE, OVERPOWER, ULTIMATE, WHIRLWIND = 1001, 1012, 1013, 1010, 1021
-- The Shaman's burst around every totem, as it drops them fresh.
local TOTEM_BURST = 4
-- The Hunter's area around the tower, its wolf's bite, and a shot that deals
-- no damage.
local MULTI_SHOT, WOLF_BITE, SERPENT_STING = 3051, 3021, 3057
-- The Druid's area around the tower and each treant, and a treant's bite.
local TRANQUILITY, TREANT_BITE = 9013, 9063
-- An end boss, by its kind.
local END_BOSS = 65
-- The beam's texture, spells\t_vfx_beam_up2.
local BEAM = 241050
-- The cracked ground's, spells\lavaground.
local CRACKED_GROUND = 166445
-- The Mage's card and the kind of the ground it leaves burning.
local FLAMESTRIKE_CARD, BURNING_GROUND = 2120, 7809
local POOL = 6
-- How near two enemies share an impact, in arena units.
local SHARED = 7
-- By class, a starter card and one whose ability hits an area.
local AREA_CARDS = {
  WARRIOR = { 78, 1680 }, PALADIN = { 679, 26573 }, HUNTER = { 75, 2643 }, ROGUE = { 1752, 399986 },
  PRIEST = { 585, 15237 }, SHAMAN = { 403, 408341 }, MAGE = { 116, 1449 }, WARLOCK = { 686, 27243 },
  DRUID = { 24858, 1238215 },
}

local function near(a, b, slack, what)
  check(math.abs(a - b) <= slack, ("%s: %.3f, expected %.3f"):format(what, a, b))
end

-- The pictures showing on the board: the visible textures whose file is
-- one a look draws.
local function pictures(c, ns, file)
  local files, out = {}, {}
  for _, l in pairs(ns.Impacts.LOOKS) do
    for _, layer in ipairs(l) do files[layer.file] = true end
  end
  for _, r in ipairs(c.regions) do
    if r.kind == "Texture" and c.under(r, ns.Board.frame) and r:IsVisible() and r.file
      and (r.file == file or not file and files[r.file]) then
      out[#out + 1] = r
    end
  end
  return out
end

local function strikes(ability)
  return function(e, after)
    return e.kind == "shot" and e.v == ability and e.b > 0 and after and after.kind == "hit" and after.b == e.b
  end
end

-- The shared still board, where on(k) reads whether an impact shows on the
-- k-th enemy.
local function still(class, era, n)
  local s = T.Board.still(class, era, n)
  local w = s.w
  function s.on(k)
    local _, _, _, _, side = box(s.c, s.ns, {})
    local i, scale = s.foes[k], side / (2 * w.arenaHalf)
    for _, r in ipairs(pictures(s.c, s.ns)) do
      local l, rt, b, t = box(s.c, s.ns, { r })
      if math.abs((l + rt) / 2 - w.ent.x[i] * scale) < 1 and math.abs((b + t) / 2 - w.ent.y[i] * scale) < 1 then
        return true
      end
    end
    return false
  end
  return s
end

-- Intent: a Druid's player expects Moonfire to show the light that comes
-- down on its target, not only the hero's hands.
test("impacts: Moonfire's hit stands a beam of light on the enemy it hits, gone within a second", function()
  local c, ns, w, frame = played("DRUID", { MOONKIN, MOONFIRE_CARD })
  local struck = strikes(MOONFIRE)
  local _, hit = untilEvent(frame, w, function(e, after)
    return struck(e, after) and ringOf(c, ns, after.b)
  end, "Moonfire's hit on an enemy that survives it")
  local token = ringOf(c, ns, hit.b)
  local tl, tr, tb, tt = box(c, ns, { token })
  local x, y, px = (tl + tr) / 2, (tb + tt) / 2, tr - tl
  -- Moonfire also hits the enemies around its target, each under its own.
  local beam, off = nil, math.huge
  for _, p in ipairs(pictures(c, ns, BEAM)) do
    local l, r = box(c, ns, { p })
    if math.abs((l + r) / 2 - x) < off then beam, off = p, math.abs((l + r) / 2 - x) end
  end
  check(beam, "a beam shows on the frame of the hit")
  check(off <= 1, ("its middle over the enemy, %.1f px off"):format(off))
  local _, _, b, t = box(c, ns, { beam })
  check(b <= y and b >= y - 1.5 * px, ("its foot at the enemy's feet: %.1f, the enemy at %.1f"):format(b, y))
  check(t >= y + 3 * px, ("it comes down from well above: %.1f, the enemy at %.1f"):format(t, y))
  check(beam.blendMode == "ADD" and beam.alpha > 0.5, "as light, bright")
  -- No other impact covers for it: the run stands still under the clock.
  for _ = 1, 20 do
    ns.Board.setTime(c.time)
    ns.Board.render(w, 1)
    c.time = c.time + STEP
  end
  eq(#pictures(c, ns), 0, "pictures a second later")
end, nil, 0.5)

-- Intent: a Hunter's player saw the traps' cast and nothing of the trap
-- itself; they expect its own effect on the board once it goes off.
test("impacts: each of the Hunter's traps goes off on the ground, where it was laid and at least as wide as its area", function()
  local s = still("HUNTER", nil, 1)
  -- By card, the ability whose area the trap sets off.
  local traps = { { 13813, 3061, "Explosive Trap" }, { 13795, 3063, "Immolation Trap" }, { 1499, 3065, "Freezing Trap" } }
  for _, trap in ipairs(traps) do
    local card, ability, name = unpack(trap)
    local _, _, w, frame = played("HUNTER", { card })
    local area = untilEvent(frame, w, function(e) return e.kind == "area" and e.b == ability end, name)
    -- The same burst alone on a board, so every picture is its own.
    s.render(5)
    eq(#pictures(s.c, s.ns), 0, name .. ": nothing before it")
    s.ns.Board.onEvent("area", s.tower, ability, area.x, area.y, area.v)
    local widest, shown = 0, 0
    for _ = 1, 12 do
      s.render(0.05)
      local list = pictures(s.c, s.ns)
      if #list > 0 then
        local l, r, _, _, side = box(s.c, s.ns, list)
        local scale = side / (2 * s.w.arenaHalf)
        shown = shown + 1
        near((l + r) / 2, area.x * scale, 1, name .. ": its middle, where the trap was")
        widest = math.max(widest, (r - l) / (2 * area.v * scale))
      end
    end
    check(shown >= 10, name .. ": shows for half a second, " .. shown .. " renders")
    check(widest >= 1, ("%s: at least as wide as its area, %.2f of it"):format(name, widest))
  end
end, nil, 1)

-- Intent: a Hunter's player found that Explosive Trap's burst was not the
-- game's: there, a column of fire shoots up over cracked ground, which
-- glows on after it. They then found it too small or too short, with the
-- fire out within a second.
test("impacts: Explosive Trap and Flamestrike send a tall column of fire up from their area, and the trap's ground glows on after it", function()
  -- The ability of each class, its area's radius in arena units and the
  -- pictures its fire leaves: Flamestrike's ground is its ward's to show.
  for class, spell in pairs({ HUNTER = { 3061, 12, 1 }, MAGE = { 7048, 16, 0 } }) do
    local s = still(class, nil, 1)
    local radius = spell[2] * UNIT
    s.ns.Board.onEvent("area", s.tower, spell[1], 0, 0, radius)
    s.render(0)
    local highest = 0
    for k = 1, 10 do
      s.render(0.1)
      local list = pictures(s.c, s.ns)
      check(#list > 1, ("%s: the fire burns %.1f s after"):format(class, k / 10))
      local _, _, _, top, side = box(s.c, s.ns, list)
      highest = math.max(highest, top / (2 * radius * side / (2 * s.w.arenaHalf)))
    end
    check(highest >= 2, ("%s: the fire's top, %.2f area widths over its middle, at least 2"):format(class, highest))
    s.render(0.6)
    local after = pictures(s.c, s.ns)
    eq(#after, spell[3], class .. ": pictures 1.6 s after")
    for _, r in ipairs(after) do eq(r.file, CRACKED_GROUND, class .. ": the one left, the cracked ground") end
    s.render(0.6)
    eq(#pictures(s.c, s.ns), 0, class .. ": pictures 2.2 s after")
  end
end, nil, 0.5)

-- A Mage's run up to the frame that shows the first ground a Flamestrike
-- leaves burning, and that ground's id.
local function burning(era)
  local c, ns, w, frame = played("MAGE", { FLAMESTRIKE_CARD }, nil, era)
  local spawn = untilEvent(frame, w, function(e) return e.kind == "spawn" and e.b == BURNING_GROUND end, "Flamestrike")
  return c, ns, w, frame, spawn.a
end

-- Intent: a Mage's player saw a solid orange circle where Flamestrike burns
-- and asked for Explosive Trap's ground there, for the 8 seconds it burns.
test("impacts: Flamestrike's ground is Explosive Trap's cracked ground, one of it, from the cast until it stops burning 8 s later", function()
  local c, ns, w, frame, id = burning()
  local ground, seconds = ringOf(c, ns, id), 0
  while ringOf(c, ns, id) do
    local at = ("%.2f s after the cast: "):format(seconds)
    local list = pictures(c, ns, CRACKED_GROUND)
    eq(#list, 1, at .. "cracked grounds on the board")
    check(list[1] == ground, at .. "it is the burning ground's own picture, with no disc")
    check(ground.blendMode == "ADD" and ground.alpha == 1, at .. "it glows")
    local slot
    for i = 1, w.ent.count do
      if w.ent.id[i] == id then slot = i end
    end
    local l, r, b, t, side = box(c, ns, list)
    local scale = side / (2 * w.arenaHalf)
    near((l + r) / 2, w.ent.x[slot] * scale, 1, at .. "its middle, across")
    near((b + t) / 2, w.ent.y[slot] * scale, 1, at .. "its middle, up")
    check(r - l >= 2 * 16 * UNIT * scale, at .. "at least as wide as the area it burns")
    frame()
    seconds = seconds + STEP
  end
  near(seconds, 8, 0.11, "seconds it shows")
  eq(#pictures(c, ns, CRACKED_GROUND), 0, "cracked grounds once it stops burning")
  -- The board gives its texture to an enemy that comes later.
  for _ = 1, 400 do
    if ground.kkId and ground:IsVisible() then break end
    frame()
  end
  check(ground.kkId and ground.kkId ~= id and ground:IsVisible(), "another entity takes the texture")
  check(ground.file ~= CRACKED_GROUND and ground.blendMode == "BLEND", "and nothing of the ground stays on it")
end, nil, 0.5)

-- The look the content gives an ability's hits: its own entry's, else none
-- for a pet's own attack, else its kind's.
local function lookOf(class, as)
  local own = Content.impactOf[class][as.id]
  if own ~= nil then return own or nil end
  local has, Defs = Sim.Int.hasBit, Sim.Defs
  if has(as.tags, Defs.TAG_PET) then return nil end
  return has(as.tags, Defs.TAG_MELEE) and Content.impactMelee or Content.impactSchool[as.school]
end

-- Every class plays a minute and a half of a real run with an ability that
-- hits an area: each hit of the tower's own abilities shows its ability's
-- look on the enemy it hits, on its token or where that stood as it died.
-- Only a full pool, or an enemy hit by the same look close by, may stand
-- for it.
T.eachClass("impacts: a run's hits, one by one and by area, show on the enemies they hit", function(class)
  local c, ns, w, frame = played(class, AREA_CARDS[class])
  local looks = ns.Impacts.LOOKS
  local near2 = (SHARED * UNIT * ns.Board.frame:GetWidth() / (2 * w.arenaHalf)) ^ 2
  local strikesSeen, areasSeen = 0, 0
  -- Whether look name has a picture centred on x, y (px from the board's
  -- centre), among those showing.
  local function shows(list, name, x, y)
    for _, r in ipairs(list) do
      for _, layer in ipairs(looks[name]) do
        if layer.file == r.file then
          local l, rt, b, t = box(c, ns, { r })
          if math.abs((l + rt) / 2 - x) <= 1 and math.abs((b + t) / 2 - y) <= 1 then return true end
        end
      end
    end
    return false
  end
  while w.tick < 1800 and w.status == "running" do
    local events = frame()
    if w.status ~= "running" then break end
    -- The frame's hits by an ability that has a look on its target.
    local hits = {}
    for k, e in ipairs(events) do
      local as = (e.v or 0) > 0 and (e.kind == "shot" or e.kind == "arc") and w.spec.abilities[w.spec.abilityIndex[e.v]]
        or e.kind == "area" and w.spec.abilities[w.spec.abilityIndex[e.b]]
      local name = as and lookOf(class, as)
      if name and e.kind ~= "area" then
        local after = events[k + 1]
        if not looks[name].ground and after and after.kind == "hit" and after.b == e.b and after.a ~= after.b then
          hits[#hits + 1] = { look = name, hit = after, ability = e.v }
        end
      elseif name and not looks[name].ground then
        for n = k + 1, #events do
          local h = events[n]
          if h.kind == "shot" or h.kind == "arc" or h.kind == "area" then break end
          if h.kind == "hit" and h.a == e.a and h.a ~= h.b
            and (e.v == 0 or (h.x - e.x) ^ 2 + (h.y - e.y) ^ 2 <= e.v ^ 2) then
            hits[#hits + 1] = { look = name, hit = h, ability = e.b, area = true }
          end
        end
      end
    end
    if #hits > 0 then
      local list = pictures(c, ns)
      for _, h in ipairs(hits) do
        h.x, h.y = middleOf(c, ns, h.hit.b)
        if not h.x then h.x, h.y = h.hit.drawnX, h.hit.drawnY end
        h.shown = h.x and shows(list, h.look, h.x, h.y)
      end
      for _, h in ipairs(hits) do
        if h.shown then
          if h.area then areasSeen = areasSeen + 1 else strikesSeen = strikesSeen + 1 end
        elseif h.x and ns.Impacts.live() < POOL then
          local shared = false
          for _, o in ipairs(hits) do
            shared = shared or o.shown and o.look == h.look and (o.x - h.x) ^ 2 + (o.y - h.y) ^ 2 < near2
          end
          check(shared, ("%s, tick %.0f: ability %.0f's hit shows nothing on enemy %.0f"):format(class, w.tick,
            h.ability, h.hit.b))
        end
      end
    end
  end
  check(strikesSeen >= 20, ("%s: %d strikes shown on their enemies"):format(class, strikesSeen))
  check(areasSeen >= 10, ("%s: %d area hits shown on their enemies"):format(class, areasSeen))
end, 1)

-- Intent: an end boss's token is wide, so the board draws it pushed out of
-- the tower, past the radius of an area that still hits it where it stands.
test("impacts: an area that hits an end boss at the tower shows on its token, and nothing on an enemy out of reach", function()
  local s = still("WARRIOR", nil, 2)
  local ent, boss, tower = s.w.ent, s.foes[1], s.w.towerSlot
  ent.id[boss], ent.kind[boss], ent.flags[boss] = 100000, END_BOSS, T.D.FLAG_BOSS
  ent.radius[boss] = 6 * UNIT
  ent.x[boss], ent.y[boss] = ent.x[tower] + ent.radius[tower] + ent.radius[boss], ent.y[tower]
  local radius = s.w.spec.abilities[s.w.spec.abilityIndex[WHIRLWIND]].radius
  -- The other stands two units out of it: a burn ticks on it.
  local far = s.foes[2]
  ent.x[far], ent.y[far] = ent.x[tower], ent.y[tower] - radius - 2 * UNIT
  s.render()
  s.ns.Board.onEvent("area", s.tower, WHIRLWIND, ent.x[tower], ent.y[tower], radius)
  for _, i in ipairs({ boss, far }) do
    s.ns.Board.onEvent("hit", s.tower, ent.id[i], ent.x[i], ent.y[i], 20)
  end
  s.render()
  local bossX = middleOf(s.c, s.ns, ent.id[boss])
  local scale = s.ns.Board.frame:GetWidth() / (2 * s.w.arenaHalf)
  check(ent.x[boss] - ent.x[tower] <= radius, "the boss stands inside the area")
  check(bossX > (radius + 8 * UNIT) * scale, "and is drawn well outside it")
  local shown = pictures(s.c, s.ns)
  check(#shown > 0, "the area shows on it")
  for _, p in ipairs(shown) do
    local l, r = box(s.c, s.ns, { p })
    near((l + r) / 2, bossX, 1, "each picture's middle, the boss's token's")
  end
end)

test("impacts: the Shaman's burst around a totem shows on the enemy it hits", function()
  local s = still("SHAMAN", nil, 1)
  local ent, foe = s.w.ent, s.foes[1]
  -- A totem ten units beside the enemy.
  local x, y = ent.x[foe] + 10 * UNIT, ent.y[foe]
  local radius = s.w.spec.abilities[s.w.spec.abilityIndex[TOTEM_BURST]].radius
  -- The area comes from the totem, its hits from the tower.
  local TOTEM = 900001
  s.ns.Board.onEvent("area", TOTEM, TOTEM_BURST, x, y, radius)
  s.ns.Board.onEvent("hit", s.tower, s.id(1), ent.x[foe], ent.y[foe], 20)
  s.render()
  check(s.on(1), "the burst shows on it")
end)

-- Intent: a review of the projectiles found that an enemy the wolf bit right
-- after a Multi-Shot showed the Multi-Shot's impact.
test("impacts: an area shows on the enemies it hits, not on what is struck after it", function()
  local s = still("HUNTER", nil, 5)
  local ent, Board = s.w.ent, s.ns.Board
  local WOLF, TREANT = 900001, 900002
  local function hit(by, k) Board.onEvent("hit", by, s.id(k), ent.x[s.foes[k]], ent.y[s.foes[k]], 20) end
  -- The fifth stands in for a pet.
  ent.team[s.foes[5]] = Sim.World.TEAM_KEEP
  Board.onEvent("area", s.tower, MULTI_SHOT, 0, 0, 200 * UNIT)
  hit(s.tower, 1)
  hit(s.id(4), 5)
  hit(s.tower, 2)
  Board.onEvent("shot", WOLF, s.id(3), 0, 0, WOLF_BITE)
  hit(WOLF, 3)
  s.render()
  check(s.on(1) and s.on(2), "it shows on both enemies it hit")
  check(not s.on(3), "none on the one the wolf bit")
  check(not s.on(5), "none on the pet an enemy struck")
  -- Tranquility pulses around a treant, whose bite comes from that same
  -- source.
  s = still("DRUID", nil, 2)
  ent, Board = s.w.ent, s.ns.Board
  Board.onEvent("area", TREANT, TRANQUILITY, 0, 0, 200 * UNIT)
  hit(s.tower, 1)
  Board.onEvent("shot", TREANT, s.id(2), 0, 0, TREANT_BITE)
  hit(TREANT, 2)
  s.render()
  check(s.on(1), "Tranquility shows on the enemy it hit")
  check(not s.on(2), "none on the one the treant bit")
end, nil, 0.8)

-- The first seed brings such a bite within two minutes of play; the others
-- stand by for a change of content.
test("impacts: in a run, the wolf's bite after a Multi-Shot shows none on the enemy it bites", function()
  local bites, areaHits = 0, 0
  for seed = 3, 8 do
    local _, ns, w, frame = played("HUNTER", AREA_CARDS.HUNTER, seed)
    local Impacts = ns.Impacts
    local real = Impacts.onEvent
    local area, biting, struck = nil, false, {}
    -- Whether an impact on enemy b at x, y would be one more: in the area's
    -- reach, on an enemy that shows none yet, and clear of those that do.
    local function alone(b, x, y)
      if (x - area.x) ^ 2 + (y - area.y) ^ 2 > area.v ^ 2 then return false end
      if struck[b] and w.tick - struck[b] < 20 then return false end
      for _, h in ipairs(area.hit) do
        if (x - h.x) ^ 2 + (y - h.y) ^ 2 < (2 * SHARED * UNIT) ^ 2 then return false end
      end
      return true
    end
    Impacts.onEvent = function(kind, a, b, x, y, v)
      local before = Impacts.live()
      real(kind, a, b, x, y, v)
      if kind == "area" then
        area = b == MULTI_SHOT and { x = x, y = y, v = v, hit = {} } or nil
      elseif kind == "shot" then
        biting = v == WOLF_BITE
      elseif kind == "hit" and area then
        if not biting then
          area.hit[#area.hit + 1] = { x = x, y = y }
          areaHits = areaHits + Impacts.live() - before
        elseif before < POOL and alone(b, x, y) then
          bites = bites + 1
          eq(Impacts.live(), before, ("seed %d, tick %.0f: impacts showing after the bite"):format(seed, w.tick))
        end
      end
      if kind == "hit" and not biting then struck[b] = w.tick end
    end
    while bites == 0 and w.tick < 6000 and w.status == "running" do
      area, biting = nil, false
      frame()
    end
    if bites > 0 then break end
  end
  check(bites > 0, "a bite in Multi-Shot's reach, on an enemy it did not hit")
  check(areaHits > 0, "Multi-Shot shows on the enemies it hits")
end, nil, 1)

-- Intent: at a low frame rate, a burning enemy flashed as if an area had hit
-- it, because the area came in an earlier step drawn in the same frame.
test("impacts: a burn's tick a step after an area shows none, however many steps one render draws", function()
  -- The seconds of each frame up to the render, and whether renders are
  -- slow, so that the driver skips the one between them.
  local cases = {
    { "two steps a frame", { 2 * STEP } },
    { "three steps a frame", { 3 * STEP } },
    { "a frame a step, its render skipped", { STEP, STEP }, true },
  }
  for _, case in ipairs(cases) do
    local what, frames, slow = unpack(case)
    local s = still("HUNTER", nil, 3)
    local w, ns, ent = s.w, s.ns, s.w.ent
    local ms, renders, render = 0, 0, ns.Board.render
    ns.Api.profileMs = function() return ms end
    ns.Board.render = function(...)
      render(...)
      renders = renders + 1
      if slow then ms = ms + 2 end
    end
    local steps = 0
    local function hit(k) Sim.World.pushEvent(w, "hit", s.tower, s.id(k), ent.x[s.foes[k]], ent.y[s.foes[k]], 20) end
    -- The fight stands still but for these events. The first step's shot
    -- deals no damage.
    ns.Sim.step = function()
      steps = steps + 1
      if steps == 1 then
        Sim.World.pushEvent(w, "shot", s.tower, s.id(3), 0, 0, SERPENT_STING)
        Sim.World.pushEvent(w, "area", s.tower, MULTI_SHOT, 0, 0, 200 * UNIT)
        hit(1)
      else
        hit(2)
      end
    end
    ns.Driver.setWorld(w)
    if slow then
      s.c.frame(0)
      eq(renders, 1, what .. ": renders before the steps")
    end
    local before = renders
    for _, seconds in ipairs(frames) do s.c.frame(seconds) end
    check(steps >= 2, what .. ": steps run, " .. steps)
    eq(renders - before, 1, what .. ": renders since the area")
    check(s.on(1), what .. ": the area shows on the enemy it hit")
    check(not s.on(2), what .. ": none on the one that burns a step later")
    check(s.on(3), what .. ": the shot of the area's step shows on its target")
  end
end, nil, 0.8)

test("impacts: every look an ability is given is one the board draws, and the ability is its class's", function()
  local _, ns = client()
  local looks, own = ns.Impacts.LOOKS, ns.Content
  local function known(name, what)
    check(looks[name], ("%s: %s is no look of the board"):format(what, tostring(name)))
  end
  known(own.impactMelee, "a melee ability")
  for school = 1, 7 do known(own.impactSchool[school], "school " .. school) end
  for _, class in ipairs(own.classes) do
    local entries = own.impactOf[class]
    check(entries, class .. " has its entries")
    local w = Sim.newRun({ seed = 1, keystone = 1, class = class })
    for id, name in pairs(entries) do
      if name then known(name, class .. " " .. id) end
      check(w.spec.abilityIndex[id], class .. " " .. id .. ": no ability of this class")
    end
  end
end)

test("impacts: a burn's tick, an enemy's strike and the tower's own cost show nothing", function()
  local s = still("WARRIOR", nil, 1)
  local Board, foe = s.ns.Board, s.foes[1]
  local x, y = s.w.ent.x[foe], s.w.ent.y[foe]
  s.strike(1, ATTACK)
  s.render()
  check(s.on(1), "the strike itself shows")
  s.render(1)
  eq(#pictures(s.c, s.ns), 0, "over a second later")
  Board.onEvent("hit", s.tower, s.id(1), x, y, 6)
  s.render()
  eq(#pictures(s.c, s.ns), 0, "a tick: a hit no strike came before")
  Board.onEvent("shot", s.id(1), s.tower, x, y, 0)
  Board.onEvent("hit", s.id(1), s.tower, 0, 0, 12)
  s.render()
  eq(#pictures(s.c, s.ns), 0, "an enemy's strike on the tower")
  Board.onEvent("hit", s.tower, s.tower, 0, 0, 12)
  s.render()
  eq(#pictures(s.c, s.ns), 0, "a cost the tower pays itself")
end)

test("impacts: six show at once, and a full board gives its commonest up to a rarer ability only", function()
  local s = still("WARRIOR", nil, POOL + 2)
  local function count()
    local n = 0
    for k = 1, POOL + 2 do
      if s.on(k) then n = n + 1 end
    end
    return n
  end
  for k = 1, POOL + 1 do s.strike(k, ATTACK) end
  s.render()
  eq(count(), POOL, "enemies of seven struck at once that show an impact")
  check(not s.on(POOL + 1), "the seventh, no rarer, shows none")
  -- Each pair, the commoner first. An ability with no timer of its own has
  -- the content's least cooldown, and an ultimate's strike too.
  for _, pair in ipairs({ { ATTACK, MORTAL_STRIKE }, { ATTACK, OVERPOWER }, { MORTAL_STRIKE, ULTIMATE } }) do
    local common, rare = unpack(pair)
    local what = ("%.0f and %.0f: "):format(common, rare)
    s.render(1)
    for k = 1, POOL do s.strike(k, common) end
    s.render()
    s.strike(POOL + 2, rare)
    s.render(0.02)
    check(s.on(POOL + 2), what .. "the rarer ability's shows")
    eq(count(), POOL, what .. "in a common one's place")
    -- A board full of the rarer one's leaves none to the common one.
    s.render(1)
    for k = 1, POOL do s.strike(k, rare) end
    s.render()
    s.strike(POOL + 1, common)
    s.render(0.02)
    check(not s.on(POOL + 1), what .. "the commoner ability's waits")
    eq(count(), POOL, what .. "and the rarer ones stay")
  end
end)

test("impacts: enemies hit at once on the same spot share one beam, and those apart have their own", function()
  local s = still("DRUID", nil, 3)
  local ent, foes, Board = s.w.ent, s.foes, s.ns.Board
  -- Three units apart, well under half a token; the third enemy is far.
  ent.x[foes[2]], ent.y[foes[2]] = ent.x[foes[1]] + 3 * UNIT, ent.y[foes[1]]
  s.render()
  s.strike(1, MOONFIRE)
  Board.onEvent("area", s.tower, MOONFIRE, ent.x[foes[1]], ent.y[foes[1]], 0)
  for k = 2, 3 do Board.onEvent("hit", s.tower, s.id(k), ent.x[foes[k]], ent.y[foes[k]], 20) end
  s.render()
  eq(#pictures(s.c, s.ns, BEAM), 2, "beams for a pair and an enemy apart")
end)

test("impacts: a killing blow shows over the death it leaves and under the health bars", function()
  local s = still("WARRIOR", nil, 2)
  local c, ns, w = s.c, s.ns, s.w
  local ORDER = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4 }
  local function over(a, b)
    local la, lb = a.parent:GetFrameLevel(), b.parent:GetFrameLevel()
    if la ~= lb then return la > lb end
    if a.layer ~= b.layer then return ORDER[a.layer] > ORDER[b.layer] end
    return (a.sublevel or 0) > (b.sublevel or 0)
  end
  -- An elite beside it, for its bar.
  w.ent.flags[s.foes[2]] = T.D.FLAG_ELITE
  s.render()
  local foe = s.foes[1]
  local seen = {}
  for _, r in ipairs(c.regions) do seen[r] = r:IsVisible() end
  s.strike(1, MORTAL_STRIKE)
  ns.Board.onEvent("death", s.id(1), w.ent.kind[foe], w.ent.x[foe], w.ent.y[foe], 0)
  w.ent.alive[foe] = false
  s.render()
  local mine, death, bar = {}, nil, nil
  for _, r in ipairs(pictures(c, ns)) do mine[r] = true end
  check(next(mine), "the blow shows")
  local scale = ns.Board.frame:GetWidth() / (2 * w.arenaHalf)
  for _, r in ipairs(c.regions) do
    if r.kind == "Texture" and c.under(r, ns.Board.frame) and r:IsVisible() and not mine[r] then
      local l, rt = box(c, ns, { r })
      if not seen[r] and rt - l >= 16 and math.abs((l + rt) / 2 - w.ent.x[foe] * scale) < 1 then death = r end
      if r.layer == "OVERLAY" and r.color and math.abs((l + rt) / 2 - w.ent.x[s.foes[2]] * scale) < 1 then bar = r end
    end
  end
  check(death, "the death leaves its disc")
  check(bar, "the elite has its bar")
  for r in pairs(mine) do
    check(over(r, death), "over the death")
    check(over(bar, r), "under the bars")
  end
end)

test("impacts: a pause, an abandoned run and a new one leave none on the board", function()
  local struck = strikes(ATTACK)
  local function shown(c, ns, frame, w)
    untilEvent(frame, w, struck, "the base attack's hit")
    check(#pictures(c, ns) > 0, "an impact shows")
  end
  local c, ns, w, frame = played("WARRIOR")
  shown(c, ns, frame, w)
  ns.Driver.pause("user")
  c.frame(0.01)
  eq(#pictures(c, ns), 0, "pictures under the pause menu")
  ns.Driver.unpause("user")
  shown(c, ns, frame, w)
  c.click(c.button(ns.L.PAUSE))
  c.click(c.button(ns.L.ABANDON))
  c.click(c.button(ns.L.ABANDON))
  check(ns.Driver.getWorld() == nil, "the run is abandoned")
  eq(#pictures(c, ns), 0, "pictures once abandoned")
  c.click(ns.Panels.frames.setup.start)
  c.frame(0.01)
  eq(#pictures(c, ns), 0, "pictures as the next run starts")
end)

-- Intent: the pictures were checked against Forever's client only, so
-- Classic Era keeps the board it had.
test("impacts: Classic Era draws none", function()
  local s = still("WARRIOR", true, 1)
  local before = #s.c.regions
  s.strike(1, MORTAL_STRIKE)
  s.render()
  eq(#pictures(s.c, s.ns), 0, "pictures of a strike")
  local made = 0
  for i = before + 1, #s.c.regions do
    if s.c.regions[i].blendMode then made = made + 1 end
  end
  eq(made, 0, "textures made for one")
  local c, ns, _, _, id = burning(true)
  local DISC = 130924
  eq(ringOf(c, ns, id).file, DISC, "the ground Flamestrike burns, its disc")
  eq(#pictures(c, ns, CRACKED_GROUND), 0, "cracked grounds")
end)
