-- UI/Impacts.lua on the mock client: what an ability's hit shows on the
-- enemy it lands on, on Forever, the pool's cap, when it all goes, and
-- that Classic Era shows none. Its cost is in tests/ui/budget.lua.
-- Intent, for every test here unless it names another: a player asked to
-- see each spell's effect land on the board's enemies, as flat animated
-- pictures of the client's own art, from a pool of about six that keeps
-- the rarest ability's, on Forever.

local T = ...
local Sim, Content = T.Sim, T.ns.Content
local World = Sim.World
local test, eq, check = T.test, T.eq, T.check

local UNIT = 256
local STEP = 0.05
-- Druid cards and abilities.
local MOONKIN, MOONFIRE_CARD, MOONFIRE = 24858, 9835, 9023
-- Warrior abilities: the base attack, Mortal Strike and Execute, by their
-- cooldowns from the commonest to the rarest.
local ATTACK, MORTAL_STRIKE = 1001, 1012
-- The beam's texture, spells\t_vfx_beam_up2.
local BEAM = 241050
local POOL = 6

local function near(a, b, slack, what)
  check(math.abs(a - b) <= slack, ("%s: %.3f, expected %.3f"):format(what, a, b))
end

local function client(era)
  local c = T.client()
  if not era then c.env.GetBuildInfo = function() return "1.60.1", "71619", "Dec 22 2026", 16001 end end
  local ns = c.start()
  eq(ns.Client.key, era and "classic_era" or "forever", "the client")
  c.slash("/kk")
  return c, ns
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

-- The box around pictures: left, right, bottom and top from the board's
-- centre.
local function box(c, ns, list)
  local bl, br, bb, bt = T.sides(c, ns.Board.frame)
  local cx, cy = (bl + br) / 2, (bb + bt) / 2
  local L, R, B, Tp = math.huge, -math.huge, math.huge, -math.huge
  for _, r in ipairs(list) do
    local l, rt, b, t = T.sides(c, r)
    L, R, B, Tp = math.min(L, l), math.max(R, rt), math.min(B, b), math.max(Tp, t)
  end
  return L - cx, R - cx, B - cy, Tp - cy, br - bl
end

-- The ring of the token of enemy id, a texture of its own on the board.
local function ringOf(c, ns, id)
  for _, r in ipairs(c.regions) do
    if r.kkId == id and r:IsVisible() and c.under(r, ns.Board.frame) then return r end
  end
end

-- A run started in the window as class, with cards picked, and the list
-- of the events its last frame drew.
local function played(class, cards, seed)
  local c, ns = client()
  c.slash("/kk class " .. class:lower())
  c.seedRandom(seed or 5)
  c.click(ns.Panels.frames.setup.start)
  local w = ns.Driver.getWorld()
  for _, id in ipairs(cards or {}) do T.own(w, id) end
  local events, real = {}, ns.Board.onEvent
  ns.Board.onEvent = function(kind, a, b, x, y, v)
    events[#events + 1] = { kind = kind, a = a, b = b, x = x, y = y, v = v }
    return real(kind, a, b, x, y, v)
  end
  local function frame(elapsed)
    for i = #events, 1, -1 do events[i] = nil end
    local offer = ns.Panels.current() == "draft" and ns.Panels.frames.draft.offers[1]
    if offer and offer.enabled then c.click(offer) end
    c.frame(elapsed or STEP)
    return events
  end
  return c, ns, w, frame
end

-- Frames on until one drew an event found by find; returns it.
local function untilEvent(frame, w, find, what)
  for _ = 1, 6000 do
    if w.status ~= "running" then break end
    local events = frame()
    for k, e in ipairs(events) do
      if find(e, events[k + 1]) then return e, events[k + 1] end
    end
  end
  T.fail(what .. " never came")
end

local function strikes(ability)
  return function(e, after)
    return e.kind == "shot" and e.v == ability and e.b > 0 and after and after.kind == "hit" and after.b == e.b
  end
end

-- A board of real enemies of a class's run standing still, driven one
-- event at a time: at(k) is the k-th enemy, and say pushes an event.
local function still(class, era, n)
  local c, ns = client(era)
  local w = Sim.newRun({ seed = 3, keystone = 1, class = class })
  for k = 1, w.spec.cardN do
    local card = w.spec.cards[k]
    if card.starter == 1 and card.hidden == 0 then
      T.own(w, card.id)
      break
    end
  end
  local foes = {}
  for _ = 1, 4000 do
    Sim.step(w)
    Sim.drainEvents(w, function() end)
    foes = {}
    for i = 1, w.ent.count do
      if w.ent.alive[i] and w.ent.team[i] == World.TEAM_ENEMY then foes[#foes + 1] = i end
    end
    if #foes >= n then break end
  end
  check(#foes >= n, n .. " enemies on the board")
  local s = { c = c, ns = ns, w = w, foes = foes, tower = w.ent.id[w.towerSlot], t = 100 }
  -- Spread out in two rows, clear of the tower and of each other.
  for k, i in ipairs(foes) do
    w.ent.x[i], w.ent.y[i] = ((k - 1) % 5 - 2) * 36 * UNIT, (k <= 5 and -1 or 1) * 60 * UNIT
  end
  function s.id(k) return w.ent.id[foes[k]] end
  function s.render(seconds)
    s.t = s.t + (seconds or 0)
    ns.Board.setTime(s.t)
    ns.Board.capture(w)
    ns.Board.render(w, 1)
  end
  function s.strike(k, ability)
    local i = foes[k]
    ns.Board.onEvent("shot", s.tower, w.ent.id[i], 0, 0, ability)
    ns.Board.onEvent("hit", s.tower, w.ent.id[i], w.ent.x[i], w.ent.y[i], 20)
  end
  -- Whether a picture shows on the k-th enemy.
  function s.on(k)
    local _, _, _, _, side = box(c, ns, {})
    local i, scale = foes[k], side / (2 * w.arenaHalf)
    for _, r in ipairs(pictures(c, ns)) do
      local l, rt, b, t = box(c, ns, { r })
      if math.abs((l + rt) / 2 - w.ent.x[i] * scale) < 1 and math.abs((b + t) / 2 - w.ent.y[i] * scale) < 1 then
        return true
      end
    end
    return false
  end
  s.render()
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
test("impacts: each of the Hunter's traps goes off on the ground, where it was laid and as wide as its area", function()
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

-- Every class plays a minute and a half of a real run: each strike of the
-- tower's own shows an impact, but those Content.impactOf turns off (a
-- taunt, a mark) and a pet's own.
T.eachClass("impacts: a run's strikes show on the enemies they hit", function(class)
  local c, ns, w, frame = played(class)
  local Defs, off = Sim.Defs, Content.impactOf[class]
  local seen, kinds = 0, 0
  local drawn = {}
  while w.tick < 1800 and w.status == "running" do
    local events = frame()
    for k, e in ipairs(events) do
      local after = events[k + 1]
      if w.status == "running" and (e.kind == "shot" or e.kind == "arc") and e.v > 0 and after and after.kind == "hit"
        and after.b == e.b and after.b ~= after.a and e.b ~= w.ent.id[w.towerSlot] then
        local as = w.spec.abilities[w.spec.abilityIndex[e.v]]
        if off[e.v] ~= false and not Sim.Int.hasBit(as.tags, Defs.TAG_PET) then
          seen = seen + 1
          if not drawn[e.v] then
            drawn[e.v] = true
            kinds = kinds + 1
          end
          check(#pictures(c, ns) > 0, ("%s, tick %.0f: ability %.0f's hit shows nothing"):format(class, w.tick, e.v))
        end
      end
    end
  end
  check(seen >= 20 and kinds >= 1, ("%s: %d strikes of %d abilities"):format(class, seen, kinds))
end, 1)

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
  s.strike(POOL + 2, MORTAL_STRIKE)
  s.render(0.02)
  check(s.on(POOL + 2), "a rarer ability's shows")
  eq(count(), POOL, "in a common one's place")
  -- A board full of the rarer one's leaves none to the common one.
  s.render(1)
  for k = 1, POOL do s.strike(k, MORTAL_STRIKE) end
  s.render()
  s.strike(POOL + 1, ATTACK)
  s.render(0.02)
  check(not s.on(POOL + 1), "a commoner ability's waits")
  eq(count(), POOL, "and the rarer ones stay")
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
end)
