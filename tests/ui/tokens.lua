-- UI/Board.lua's tokens on the mock client: the roster's looks with a
-- display draw as a portrait on a ring in the look's colour, ranked by
-- their frame, next to the squares of the kinds without one.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local World = Sim.World
local test, eq, check = T.test, T.eq, T.check

-- The board's side at the default window, where a look's px holds as is.
local REF = 251
local RING, BOSS_RING = 1.25, 1.4
local DISC = 130924
local ELITE_ATLAS = "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold"
local BOSS_ATLAS = "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold-Winged"
local GOLD = "255,200,40"

-- The roster's tokens: role, display, px floor, radius, name.
local ROSTER = {
  [50] = { "swarmer", 31, 16, 2, "Murloc Forager" },
  [51] = { "runner", 1762, 16, 2, "Murloc Coastrunner" },
  [52] = { "shooter", 346, 20, 2, "Murloc Hunter" },
  [53] = { "healer", 3619, 20, 3, "Murloc Oracle" },
  [54] = { "swarmer", 1418, 16, 2, "Plagued Rat" },
  [55] = { "swarmer", 158, 16, 2, "Risen Skeleton" },
  [56] = { "sapper", 1201, 20, 3, "Bloated Zombie" },
  [57] = { "bruiser", 1061, 20, 4, "Stitched Horror" },
  [58] = { "caster", 915, 20, 3, "Wailing Banshee" },
  [59] = { "summoner", 1245, 20, 3, "Skeletal Summoner" },
  [60] = { "elite", 391, 28, 4, "Murkdeep" },
  [61] = { "elite", 5243, 28, 4, "Old Murk-Eye" },
  [62] = { "elite", 12073, 28, 5, "Rattlegore" },
  [63] = { "elite", 4972, 28, 4, "Lady Sarevess" },
  [64] = { "elite", 7919, 28, 5, "Ras Frostwhisper" },
  [65] = { "boss", 12818, 44, 6, "Ramstein the Gorger" },
  [66] = { "boss", 2837, 44, 6, "Aku'mai" },
  [67] = { "swarmer", 184, 16, 2, "Defias Thug" },
  [68] = { "runner", 231, 16, 2, "Defias Night Runner" },
  [69] = { "shooter", 149, 20, 2, "Defias Highwayman" },
  [70] = { "healer", 129, 20, 3, "Defias Squallshaper" },
  [71] = { "swarmer", 128, 16, 2, "Defias Pirate" },
  [72] = { "swarmer", 71, 16, 2, "Harvest Watcher" },
  [73] = { "sapper", 1140, 20, 3, "Goblin Engineer" },
  [74] = { "bruiser", 1269, 20, 4, "Goblin Shredder" },
  [75] = { "caster", 277, 20, 3, "Defias Evoker" },
  [76] = { "summoner", 184, 20, 3, "Defias Taskmaster" },
  [77] = { "elite", 508, 28, 4, "Garrick Padfoot" },
  [78] = { "elite", 576, 28, 4, "Bazil Thredd" },
  [79] = { "elite", 548, 28, 5, "Foe Reaper 4000" },
  [80] = { "elite", 208, 28, 4, "Klaven Mortwake" },
  [81] = { "elite", 1302, 28, 5, "Gilnid" },
  [82] = { "boss", 1302, 44, 6, "Captain Greenskin" },
  [83] = { "boss", 210, 44, 6, "Edwin VanCleef" },
  [84] = { "swarmer", 373, 16, 2, "Kobold Miner" },
  [85] = { "runner", 512, 16, 2, "Riverpaw Outrunner" },
  [86] = { "shooter", 374, 20, 2, "Riverpaw Scout" },
  [87] = { "healer", 502, 20, 3, "Riverpaw Mystic" },
  [94] = { "elite", 774, 28, 4, "Narg the Taskmaster" },
  [95] = { "elite", 493, 28, 4, "Gruff Swiftbite" },
  [97] = { "elite", 609, 28, 4, "Sergeant Brashclaw" },
  [100] = { "boss", 384, 44, 6, "Hogger" },
  [105] = { "swarmer", 1122, 16, 2, "Mo'grosh Ogre" },
  [106] = { "swarmer", 10706, 16, 2, "Mo'grosh Enforcer" },
  [107] = { "sapper", 11549, 20, 3, "Firegut Ogre" },
  [108] = { "bruiser", 10710, 20, 4, "Mo'grosh Brute" },
  [109] = { "caster", 1045, 20, 3, "Mo'grosh Shaman" },
  [110] = { "summoner", 11569, 20, 3, "Mosh'Ogg Lord" },
  [113] = { "elite", 14403, 28, 5, "Rhahk'Zor" },
  [115] = { "elite", 3250, 28, 5, "Hamhock" },
  [116] = { "boss", 11583, 44, 6, "King Gordok" },
  [122] = { "swarmer", 7949, 16, 2, "Legion Hound" },
  [123] = { "swarmer", 5049, 16, 2, "Lesser Felguard" },
  [124] = { "sapper", 10905, 20, 3, "Searing Infernal" },
  [125] = { "bruiser", 5048, 20, 4, "Felguard" },
  [126] = { "caster", 2834, 20, 3, "Mannoroc Lasher" },
  [127] = { "summoner", 11345, 20, 3, "Xavian Hellcaller" },
  [130] = { "elite", 4426, 28, 5, "Lord Azrethoc" },
  [132] = { "elite", 8611, 28, 5, "Lord Banehollow" },
  [133] = { "boss", 12449, 44, 6, "Lord Kazzak" },
}
local RINGS = {
  swarmer = "200,70,60", runner = "255,140,30", bruiser = "170,110,70", shooter = "30,200,190",
  caster = "255,80,170", healer = "70,220,90", sapper = "255,30,30", summoner = "255,170,225",
  elite = GOLD, boss = GOLD,
}

-- The creatures that fight for the keep: display, px floor, and whether it
-- is the one that stays with the hero.
local SUMMONS = {
  HUNTER = {
    [3820] = { 165, 20, true }, [3821] = { 704, 20, true }, [3822] = { 838, 20, true },
    [3823] = { 1336, 20, true }, [3824] = { 12168, 20, true }, [3825] = { 130234, 16 }, [3826] = { 130234, 16 },
  },
  SHAMAN = { [30] = { 1236, 16 } },
  WARLOCK = {
    [8820] = { 4449, 20, true }, [8821] = { 1132, 20, true }, [8822] = { 4162, 20, true },
    [8823] = { 850, 20, true }, [8824] = { 5047, 20, true }, [8825] = { 4449, 16 }, [8826] = { 169, 24 },
    [8827] = { 1912, 24 },
  },
  DRUID = { [9803] = { 864, 16 }, [9804] = { 864, 16 }, [9805] = { 864, 16 } },
}
-- The pets that are no creature and draw as a disc: the Mage's Arcane Orb.
local OBJECTS = { [7805] = true }

-- Looks for hand-built worlds: the content's, plus an ally (35), a ground
-- ward (36), a ground look with a display (37), a summon (38) and a pet
-- (39) of the keep, a look with a display whose radius beats its floor (90),
-- one whose radius beats its px but not its px grown with the board (91)
-- and one with a display and no px (92).
local function looks()
  local visual = setmetatable({
    [35] = { r = 255, g = 120, b = 40, size = 2 },
    [36] = { r = 180, g = 220, b = 255, size = 20, ground = true },
    [37] = { r = 180, g = 220, b = 255, size = 20, ground = true, display = 31, px = 16 },
    [38] = ns.Content.summonLook(2, 31, 16),
    [39] = ns.Content.summonLook(2, 31, 20, true),
    [90] = { r = 10, g = 20, b = 30, size = 10, display = 31, px = 4 },
    [91] = { r = 10, g = 20, b = 30, size = 3, display = 31, px = 10 },
    [92] = { r = 10, g = 20, b = 30, size = 1, display = 31 },
  }, { __index = ns.Content.visual })
  return { visual = visual }
end

-- The board on a mock client with Compat and the simulation's API loaded,
-- side units wide. opts go to the client; opts.atlases replaces its
-- atlases, and opts.noCompat leaves Compat out. Returns Board, the client
-- and the ns.
local function tokenBoard(opts, side)
  opts = opts or {}
  local c = T.client(opts)
  if opts.atlases then c.atlases = opts.atlases end
  local bns = { Content = opts.content or looks(), L = opts.L, Sim = Sim }
  if not opts.noCompat then
    c.load("Compat/Client.lua", bns)
    c.load("Compat/Api.lua", bns)
  end
  c.load("UI/Board.lua", bns)
  if opts.bars then c.load("UI/Bars.lua", bns) end
  bns.Board.create(c.UIParent):SetSize(side or REF, side or REF)
  bns.Board.frame:SetPoint("CENTER", c.UIParent, "CENTER", 0, 0)
  bns.Board.setTime(1)
  return bns.Board, c, bns
end

-- The tower in slot 1, 80 units up, then one entity per kind (enemies for
-- the roster's kinds), spread along x, with the control columns. The
-- tower stands clear of the tokens, which it would push out.
local function tokenWorld(kinds)
  local ent = { count = 0, alive = {}, id = {}, kind = {}, team = {}, x = {}, y = {}, radius = {},
    stunUntil = {}, rootUntil = {}, slowUntil = {}, ctlBits = {}, wait = {} }
  local function add(kind)
    local i = ent.count + 1
    ent.count = i
    ent.alive[i], ent.id[i], ent.kind[i] = true, 100 + i, kind
    ent.team[i] = kind >= T.ROSTER_KINDS[1] and kind <= T.ROSTER_KINDS[2] and World.TEAM_ENEMY or World.TEAM_KEEP
    ent.x[i], ent.y[i], ent.radius[i] = -20480 + (i - 1) * 2560, 0, 512
    ent.stunUntil[i], ent.rootUntil[i], ent.slowUntil[i], ent.ctlBits[i], ent.wait[i] = 0, 0, 0, 0, 0
  end
  add(1)
  ent.x[1], ent.y[1] = 0, 80 * 256
  for _, kind in ipairs(kinds) do add(kind) end
  return { arenaHalf = World.ARENA_HALF, tick = 10, ent = ent, towerSlot = 1 }
end

-- The visible texture drawing entity id, or nil.
local function texOf(c, Board, id)
  for _, r in ipairs(c.regions) do
    if r.kind == "Texture" and r.kkId == id and c.under(r, Board.frame) and r:IsVisible() then return r end
  end
  return nil
end

-- The textures anchored to ring t, shown or not: its portrait (anchored by
-- its corners) and its frame (anchored to its centre).
local function parts(c, t)
  local portrait, frame
  for _, r in ipairs(c.regions) do
    local p = r.kind == "Texture" and r.points[1]
    if p and p.rel == t then
      if p.relPoint == "TOPLEFT" then portrait = r elseif p.relPoint == "CENTER" then frame = r end
    end
  end
  return portrait, frame
end

local function shown(r) return r ~= nil and r:IsVisible() end

local function rgb(col)
  return ("%.0f,%.0f,%.0f"):format(col[1] * 255, col[2] * 255, col[3] * 255)
end

-- A texture's colour: a square's colour texture or a vertex colour.
local function colourOf(r)
  return rgb(r.color or r.vertex or { 1, 1, 1 })
end

local function tint(Board, name) return rgb(Board.TINTS[name]) end

local function near(a, b, what)
  check(math.abs(a - b) < 1e-6, ("%s: %.6f, expected %.6f"):format(what, a, b))
end

-- r's side (it must be square) and centre on the screen.
local function box(c, r)
  local l, b, w, h = c.rect(r)
  return w, l + w / 2, b + h / 2, h
end

test("tokens: every roster kind has a look with a display, a px floor, its ring and frame, and a name", function()
  local visual, set = ns.Content.visual, T.localeKeys()
  local kinds = T.sortedKeysAny(ROSTER)
  eq(#kinds, 60, "the roster's kinds")
  for _, kind in ipairs(kinds) do
    local e, v = ROSTER[kind], visual[kind]
    check(v, kind .. ": a look")
    eq(v.display, e[2], kind .. ": its display")
    eq(v.px, e[3], kind .. ": its floor")
    eq(v.size, e[4], kind .. ": its radius")
    eq(("%.0f,%.0f,%.0f"):format(v.r, v.g, v.b), RINGS[e[1]], kind .. ": its ring is the " .. e[1] .. "'s")
    local rank = (e[1] == "elite" or e[1] == "boss") and e[1] or nil
    eq(v.frame, rank, kind .. ": its frame")
    check(not v.ground and not v.hidden, kind .. ": drawn as a token")
    eq(set["ENEMY_" .. kind] and set["ENEMY_" .. kind].text, e[5], kind .. ": its name")
  end
  for kind = 40, 49 do
    local v = visual[kind]
    if v then
      check(v.display == nil and v.px == nil and v.frame == nil, kind .. ": still a square")
      check(set["ENEMY_" .. kind] == nil, kind .. ": no name")
    end
  end
  -- A kind of a later family takes the ring, px floor, radius and frame
  -- of its twin, the kind 17 x its block below it (block 1 the Defias, 2
  -- the gnolls and kobolds, 3 the ogres, 4 the demons), whose slot it
  -- fills.
  for _, kind in ipairs(kinds) do
    local block = math.floor((kind - 50) / 17)
    if block >= 1 then
      local e, twin = ROSTER[kind], ROSTER[kind - 17 * block]
      check(twin, kind .. ": a twin in the first block")
      eq(e[1] .. " " .. e[3] .. " " .. e[4], twin[1] .. " " .. twin[3] .. " " .. twin[4], kind .. ": its twin's look")
    end
  end
  for kind = 50, T.ROSTER_KINDS[2] do
    if not ROSTER[kind] then check(visual[kind] == nil, kind .. ": no look yet") end
  end
end)

test("tokens: every enemy of Content.roster has a token look of its radius, the frame of its rank and a name", function()
  local R, visual, set = ns.Content.roster, ns.Content.visual, T.localeKeys()
  local function has(e, flag) return (e.flags or 0) % (2 * flag) >= flag end
  local rows = {}
  for _, e in ipairs(R.enemies) do
    local what = ("kind %.0f"):format(e.kind)
    check(rows[e.kind] == nil, what .. ": one row")
    rows[e.kind] = e
    local v = visual[e.kind]
    check(v ~= nil and v.display ~= nil and v.px ~= nil, what .. ": a look with a display and a px floor")
    if v then
      eq(v.size, e.radius, what .. ": the look's size is the enemy's radius")
      local rank = has(e, D.FLAG_BOSS) and "boss" or has(e, D.FLAG_ELITE) and "elite" or nil
      eq(v.frame, rank, what .. ": the frame of its rank")
    end
    local name = set["ENEMY_" .. e.kind]
    check(name ~= nil and name.text ~= "", what .. ": a name")
  end
  -- A roster kind's token look or an enemy name belongs to an enemy of the
  -- roster.
  for kind, v in pairs(visual) do
    if v.display ~= nil and kind >= T.ROSTER_KINDS[1] and kind <= T.ROSTER_KINDS[2] then
      check(rows[kind] ~= nil, ("kind %.0f: a token look without an enemy"):format(kind))
    end
  end
  for key in pairs(set) do
    local kind = key:match("^ENEMY_(%d+)$")
    if kind then check(rows[tonumber(kind)] ~= nil, key .. ": a name without an enemy") end
  end
end)

test("tokens: every creature that fights for the keep has a token look, in one ring apart from every enemy's, and nothing else of the keep has one", function()
  local visual = ns.Content.visual
  local found = {}
  for _, class in ipairs(ns.Content.classes) do
    for _, pet in ipairs(ns.Content.sets[class].pets or {}) do
      local want = SUMMONS[class] and SUMMONS[class][pet.kind]
      local what = ("%s pet %.0f, kind %.0f"):format(class, pet.id, pet.kind)
      check((want == nil) == (OBJECTS[pet.kind] == true), what .. ": listed as a creature or as an object")
      if want then
        found[pet.kind] = true
        local v = visual[pet.kind]
        eq(v.display, want[1], what .. ": its creature")
        eq(v.px, want[2], what .. ": its px floor")
        eq(v.pet, want[3], what .. ": whether it is the hero's own")
        check(v.frame == nil and v.ground == nil and v.hidden == nil, what .. ": a plain token")
        eq(("%.0f,%.0f,%.0f"):format(v.r, v.g, v.b), "200,205,215", what .. ": the one ring")
      end
    end
  end
  for class, kinds in pairs(SUMMONS) do
    for kind in pairs(kinds) do check(found[kind], ("%s: kind %.0f is a pet's"):format(class, kind)) end
  end
  for kind, v in pairs(visual) do
    if v.display ~= nil then
      check(found[kind] or ROSTER[kind], ("kind %.0f: a display on neither an enemy nor a creature of the keep"):format(kind))
    end
  end
  for role, ring in pairs(RINGS) do
    local r, g, b = ring:match("(%d+),(%d+),(%d+)")
    local d = math.sqrt((r - 200) ^ 2 + (g - 205) ^ 2 + (b - 215) ^ 2)
    check(d >= 60, ("the ring within 60 of the %s's: %.0f"):format(role, d))
  end
end)

test("tokens: rings share the portraits and frames, so tokens on other rings create no texture", function()
  local Board, c = tokenBoard()
  -- Slots 2-3 hold a token and a framed token, slots 4-5 two squares.
  local w = tokenWorld({ 50, 60, 40, 40 })
  Board.render(w, 1)
  local created = c.created.textures
  -- Other entities take the slots: the squares' textures become the
  -- tokens and the tokens' textures squares.
  local swapped = tokenWorld({ 40, 40, 50, 60 })
  for i = 1, swapped.ent.count do swapped.ent.id[i] = 200 + i end
  Board.render(swapped, 1)
  eq(c.created.textures, created, "no texture for the second tokens")
  for slot, kind in ipairs({ 50, 60 }) do
    local t = texOf(c, Board, swapped.ent.id[slot + 3])
    local portrait, frame = parts(c, t)
    check(shown(portrait), kind .. ": its portrait on its ring")
    eq(shown(frame), kind == 60, kind .. ": its frame")
  end
  for slot = 2, 3 do
    local portrait, frame = parts(c, texOf(c, Board, swapped.ent.id[slot]))
    check(not shown(portrait) and not shown(frame), "slot " .. slot .. ": a square wears no part")
  end
  -- Two framed tokens at once need a second frame, and only that.
  local two = tokenWorld({ 40, 40, 60, 61 })
  for i = 1, two.ent.count do two.ent.id[i] = 300 + i end
  Board.render(two, 1)
  eq(c.created.textures, created + 1, "one more frame for two framed tokens at once")
end)

test("tokens: a token is its portrait on a ring in its colour, at least its px, grown with the board", function()
  for _, side in ipairs({ REF, 2 * REF, REF / 2, 4 * REF }) do
    local Board, c = tokenBoard(nil, side)
    local w = tokenWorld({ 50, 53, 60, 65, 40, 90, 91 })
    local ent = w.ent
    Board.render(w, 1)
    local grow = side / REF
    local scale = side / (2 * w.arenaHalf)
    local bx, by = Board.frame:GetCenter()
    for slot = 2, 5 do
      local kind = ent.kind[slot]
      local e = ROSTER[kind]
      local t = texOf(c, Board, ent.id[slot])
      local what = ("%.0f at %.0f"):format(kind, side)
      eq(t.file, DISC, what .. ": the ring is a disc")
      eq(colourOf(t), RINGS[e[1]], what .. ": in its colour")
      local p = parts(c, t)
      check(shown(p), what .. ": the portrait shows")
      eq(p.portrait, e[2], what .. ": of its display")
      eq(p.parent, t.parent, what .. ": on the ring's frame, so clipped with it")
      eq(colourOf(p), "255,255,255", what .. ": untinted")
      local ps, px, py = box(c, p)
      local ts, tx, ty = box(c, t)
      local floor = math.max(e[3] * grow, e[4] * 512 * scale)
      near(ps, floor, what .. ": the portrait's side")
      near(ts, floor * (e[1] == "boss" and BOSS_RING or RING), what .. ": the ring's side")
      near(px, tx, what .. ": the portrait centred on the ring")
      near(py, ty, what .. ": the portrait centred on the ring")
      near(tx, bx + ent.x[slot] * scale, what .. ": at its entity")
      eq(t.kkPx, ts, what .. ": the size it reports")
    end
    -- A radius that beats the floor sizes the token.
    local big = texOf(c, Board, ent.id[7])
    near(box(c, parts(c, big)), 10 * 512 * scale, "a large radius")
    -- The floor is px grown with the board, even where the radius beats px.
    local mid = texOf(c, Board, ent.id[8])
    near(box(c, parts(c, mid)), math.max(10 * grow, 3 * 512 * scale), "a radius between px and its growth")
    -- Kinds without a display keep their square.
    local square = texOf(c, Board, ent.id[6])
    check(square.file == nil and square.color, "kind 40 a square")
    eq(square.sublevel, 1, "on the enemies' sublevel")
    near(box(c, square), math.max(2, 2 * 2 * 256 * scale), "kind 40 at its radius")
    check(parts(c, square) == nil, "kind 40 has no portrait")
    eq(c.drawn(Board.frame), ent.count, "one drawn texture per entity")
  end
end)

test("tokens: the hero's pet draws over summons over end bosses over lesser bosses over regular tokens, all on a frame under the keep's other allies", function()
  local Board, c = tokenBoard()
  local w = tokenWorld({ 50, 60, 65, 35, 38, 39 })
  Board.render(w, 1)
  local ent = w.ent
  local function order(slot)
    local t = texOf(c, Board, ent.id[slot])
    local p, f = parts(c, t)
    return t, p, f
  end
  local ring1, face1, frame1 = order(2)
  local ring2, face2, frame2 = order(3)
  local ring3, face3, frame3 = order(4)
  local ally = texOf(c, Board, ent.id[5])
  local ring4, face4, frame4 = order(6)
  local ring5, face5, frame5 = order(7)
  check(frame1 == nil and frame4 == nil and frame5 == nil, "a regular token and the keep's have no frame")
  local list = { ring1, face1, ring2, face2, frame2, ring3, face3, frame3, ring4, face4, ring5, face5 }
  local names = { "regular ring", "regular portrait", "elite ring", "elite portrait", "elite frame", "boss ring",
    "boss portrait", "boss frame", "summon ring", "summon portrait", "pet ring", "pet portrait" }
  local lowFrame = ring1.parent
  check(lowFrame ~= ally.parent and lowFrame.parent == Board.frame, "the tokens on a frame of the board's own")
  check(lowFrame:GetFrameLevel() < ally.parent:GetFrameLevel(), "under the canvas")
  for i, r in ipairs(list) do
    eq(r.layer, "ARTWORK", names[i] .. ": ARTWORK")
    eq(r.parent, lowFrame, names[i] .. ": on the low frame")
    if i > 1 then check(r.sublevel > list[i - 1].sublevel, names[i] .. " over " .. names[i - 1]) end
  end
  eq(ally.layer, "ARTWORK", "the ally on ARTWORK")
  eq(ally.sublevel, 2, "the ally on sublevel 2")
  eq(texOf(c, Board, ent.id[1]).parent, ally.parent, "the tower on the canvas, over every token")
  -- Ground looks and area flashes stay under every token.
  local gw = tokenWorld({ 36, 50 })
  Board.reset()
  Board.render(gw, 1)
  local ground = texOf(c, Board, gw.ent.id[2])
  eq(ground.layer, "BORDER", "the ground ward on the layer under ARTWORK")
  eq(ground.parent, lowFrame, "on the tokens' frame")
  eq(ground.alpha, 0.35, "see-through")
  -- A ground look stays ground with a display.
  local dw = tokenWorld({ 37 })
  dw.ent.id[2] = 500
  Board.render(dw, 1)
  local disc = texOf(c, Board, 500)
  check(disc.layer == "BORDER" and disc.alpha == 0.35 and not shown((parts(c, disc))),
    "a ground look with a display")
  Board.reset()
  Board.render(gw, 1)
  Board.onEvent("area", 1, 9001, 0, 0, 2048)
  Board.render(gw, 1)
  local areas = 0
  for _, r in ipairs(c.regions) do
    if r.kind == "Texture" and not r.kkId and c.under(r, Board.frame) and r:IsVisible() and r.file == DISC then
      areas = areas + 1
      eq(r.layer, "BORDER", "the area flash under ARTWORK")
      eq(r.sublevel, 0, "on sublevel 0")
      eq(r.parent, lowFrame, "on the tokens' frame")
    end
  end
  eq(areas, 1, "one area flash")
end)

test("tokens: a lesser boss wears the elite frame and an end boss the winged one, placed as the target frame does", function()
  for _, side in ipairs({ REF, 2 * REF }) do
    local Board, c = tokenBoard(nil, side)
    local w = tokenWorld({ 62, 66 })
    Board.render(w, 1)
    for slot, spec in pairs({ [2] = { ELITE_ATLAS, 100, 100, 5, -1, 28, RING }, [3] = { BOSS_ATLAS, 110, 90, 11, -1, 44,
      BOSS_RING } }) do
      local t = texOf(c, Board, w.ent.id[slot])
      local p, f = parts(c, t)
      local what = spec[1] .. " at " .. side
      check(shown(f), what .. ": the frame shows")
      eq(f.atlas, spec[1], what .. ": its atlas")
      eq(colourOf(f), "255,255,255", what .. ": untinted")
      check(f.sublevel > p.sublevel, what .. ": over the portrait")
      local ps, px, py = box(c, p)
      near(ps, spec[6] * side / REF, what .. ": the portrait at its floor")
      local fw, fx, fy, fh = box(c, f)
      near(fw, ps * spec[2] / 58, what .. ": the frame's width")
      near(fh, ps * spec[3] / 58, what .. ": the frame's height")
      near(fx - px, ps * spec[4] / 58, what .. ": the frame's centre right of the portrait's")
      near(fy - py, ps * spec[5] / 58, what .. ": and below it")
      near(box(c, t), ps * spec[7], what .. ": the ring under it")
      eq(t.alpha, 0, what .. ": the ring transparent, the frame its border")
      check(p.alpha == 1 and f.alpha == 1, what .. ": the portrait and the frame opaque")
      eq(colourOf(t), GOLD, what .. ": gold")
    end
  end
end)

test("tokens: without the frame's atlas a lesser boss keeps a gold ring, an end boss a thicker one", function()
  -- Neither atlas, then only the winged one missing: each is asked for by name.
  for _, atlases in ipairs({ {}, { [ELITE_ATLAS:lower()] = { width = 100, height = 100 } } }) do
    local Board, c = tokenBoard({ atlases = atlases })
    local w = tokenWorld({ 60, 65 })
    Board.render(w, 1)
    local elite, boss = texOf(c, Board, w.ent.id[2]), texOf(c, Board, w.ent.id[3])
    local ep, ef = parts(c, elite)
    local bp, bf = parts(c, boss)
    eq(shown(ef), atlases[ELITE_ATLAS:lower()] ~= nil, "the elite's frame only with its atlas")
    check(not shown(bf), "no winged frame")
    check(bf == nil or bf.atlas == nil, "and no atlas set on a texture for it")
    check(shown(ep) and shown(bp), "the portraits show")
    eq(colourOf(elite), GOLD, "the elite's ring gold")
    eq(colourOf(boss), GOLD, "the boss's ring gold")
    eq(boss.alpha, 1, "the boss's ring shows without its frame")
    eq(elite.alpha, atlases[ELITE_ATLAS:lower()] and 0 or 1, "the elite's ring shows only without its frame")
    local es, bs = box(c, ep), box(c, bp)
    near(box(c, elite), es * RING, "the elite's ring")
    near(box(c, boss), bs * BOSS_RING, "the boss's ring, thicker")
    check((box(c, boss) - bs) / bs > (box(c, elite) - es) / es, "thicker for its size too")
    eq(c.calls.SetAtlas, atlases[ELITE_ATLAS:lower()] and 1 or 0, "SetAtlas only for an atlas the client has")
  end
end)

test("tokens: each control state tints the ring and the portrait until its tick; the flash only the ring and the frame", function()
  local Board, c = tokenBoard()
  local w = tokenWorld({ 50, 60, 50, 50 })
  local ent = w.ent
  ent.stunUntil[2], ent.stunUntil[3], ent.rootUntil[4], ent.slowUntil[5] = w.tick + 40, w.tick + 40, w.tick + 20,
    w.tick + 60
  ent.stunUntil[4], ent.ctlBits[4] = w.tick + 10, D.CTL_FROZEN
  Board.render(w, 1)
  local cases = { { 2, "tokenStun", 40 }, { 3, "tokenStun", 40 }, { 4, "frozen", 10 }, { 5, "slow", 60 } }
  for _, k in ipairs(cases) do
    local t = texOf(c, Board, ent.id[k[1]])
    eq(colourOf(t), tint(Board, k[2]), k[2] .. ": the ring")
    eq(colourOf(parts(c, t)), tint(Board, k[2]), k[2] .. ": the portrait")
  end
  -- A stunned lesser boss reads apart from its gold.
  local elite = texOf(c, Board, ent.id[3])
  check(colourOf(elite) ~= GOLD and colourOf(parts(c, elite)) ~= "255,255,255", "a stunned elite looks it")
  -- The frozen stun ends and the root under it shows, then ends too.
  local t = texOf(c, Board, ent.id[4])
  w.tick = w.tick + 10
  Board.render(w, 1)
  eq(colourOf(t), tint(Board, "root"), "root: the ring once the freeze ends")
  eq(colourOf(parts(c, t)), tint(Board, "root"), "root: the portrait")
  w.tick = w.tick + 10
  Board.render(w, 1)
  eq(colourOf(t), RINGS.swarmer, "the root over: its own ring")
  eq(colourOf(parts(c, t)), "255,255,255", "the root over: its own face")
  -- A hit on the stunned elite: the ring and the frame flash, the face
  -- keeps the stun.
  local _, frame = parts(c, elite)
  eq(colourOf(frame), "255,255,255", "the frame untinted")
  Board.onEvent("hit", 0, ent.id[3], nil, nil, 2)
  c.resetCalls()
  Board.render(w, 1)
  eq(colourOf(elite), "255,255,255", "the flash on the ring")
  eq(colourOf(parts(c, elite)), tint(Board, "tokenStun"), "the stun stays on the face")
  eq(colourOf(frame), "115,115,115", "the frame dims")
  eq(c.calls.SetVertexColor, 2, "the ring and the frame recoloured, the face not")
  Board.setTime(1.2)
  Board.render(w, 1)
  eq(colourOf(elite), tint(Board, "tokenStun"), "the stun after the flash")
  eq(colourOf(frame), "255,255,255", "the frame back")
  -- A cast: the ring and the face, and a flash over it keeps the face.
  local regular = texOf(c, Board, ent.id[5])
  Board.onEvent("castStart", ent.id[5], 0, 0, 0, w.tick + 5)
  Board.render(w, 1)
  eq(colourOf(regular), tint(Board, "cast"), "a cast on the ring over the slow")
  eq(colourOf(parts(c, regular)), tint(Board, "cast"), "and on the face")
  Board.onEvent("hit", 0, ent.id[5], nil, nil, 2)
  Board.render(w, 1)
  eq(colourOf(regular), "255,255,255", "a flash over the cast")
  eq(colourOf(parts(c, regular)), tint(Board, "cast"), "the cast on the face through the flash")
  Board.setTime(1.4)
  w.tick = w.tick + 5
  Board.render(w, 1)
  eq(colourOf(regular), tint(Board, "slow"), "the cast over: the slow")
  eq(colourOf(parts(c, regular)), tint(Board, "slow"), "on the face too")
  -- A flash on a token in no state leaves its face as it is.
  ent.slowUntil[5] = 0
  Board.render(w, 1)
  Board.onEvent("hit", 0, ent.id[5], nil, nil, 2)
  c.resetCalls()
  Board.render(w, 1)
  eq(colourOf(regular), "255,255,255", "the flash")
  eq(colourOf(parts(c, regular)), "255,255,255", "an untinted face")
  eq(c.calls.SetVertexColor, 1, "one recolour: the ring")
  -- Stunned by the hit that flashes it: the face takes the stun at once and
  -- keeps it after the flash.
  Board.setTime(1.6)
  Board.render(w, 1)
  ent.stunUntil[5] = w.tick + 20
  Board.onEvent("hit", 0, ent.id[5], nil, nil, 2)
  Board.render(w, 1)
  eq(colourOf(regular), "255,255,255", "the flash on the ring")
  eq(colourOf(parts(c, regular)), tint(Board, "tokenStun"), "the stun on the face under it")
  Board.setTime(1.8)
  Board.render(w, 1)
  eq(colourOf(regular), tint(Board, "tokenStun"), "the stun on the ring after the flash")
  eq(colourOf(parts(c, regular)), tint(Board, "tokenStun"), "and on the face")
end)

-- A Warrior run of the roster at keystone level k, its first starter
-- owned, played until n regular enemies stand on the board. Returns the
-- world and their slots.
local function rosterRun(k, n)
  local w = Sim.newRun({ seed = 3, keystone = k, class = "WARRIOR" })
  for i = 1, w.spec.cardN do
    local card = w.spec.cards[i]
    if card.starter == 1 and card.hidden == 0 then
      T.own(w, card.id)
      break
    end
  end
  local ent = w.ent
  for _ = 1, 2000 do
    Sim.step(w)
    local foes = {}
    for i = 1, ent.count do
      if ent.alive[i] and ent.team[i] == World.TEAM_ENEMY and ent.flags[i] == 0 then foes[#foes + 1] = i end
    end
    if #foes >= n then return w, foes end
  end
  error(("fewer than %d regular enemies on the board"):format(n))
end

-- Wild Rage (Raging) on the board: an enemy the affix drives at the low
-- mark takes a red tint in the tint pass, under the flash, the cast and
-- the control states and over Battle Shout's; an end boss, which the rule
-- spares, never does.
test("tokens: at +9 Wild Rage turns a regular or elite enemy at or under the low mark red, ring and portrait, under a state, over Battle Shout, never an end boss", function()
  local Board, c = tokenBoard()
  local w, foes = rosterRun(9, 4)
  local ent = w.ent
  local atMark, elite, over, boss = foes[1], foes[2], foes[3], foes[4]
  ent.flags[elite], ent.flags[boss] = D.FLAG_ELITE, D.FLAG_BOSS
  -- The most health at the low mark.
  local function mark(i) return math.floor(ent.maxHp[i] * w.spec.lowHpBp / D.BP) end
  ent.hp[atMark], ent.hp[elite], ent.hp[over], ent.hp[boss] = mark(atMark), 1, mark(over) + 1, 1
  local function ring(i) return colourOf(texOf(c, Board, ent.id[i])) end
  local function face(i) return colourOf(parts(c, texOf(c, Board, ent.id[i]))) end
  -- Slot i's own ring, its kind's look.
  local function own(world, i)
    local v = ns.Content.visual[world.ent.kind[i]]
    return ("%.0f,%.0f,%.0f"):format(v.r, v.g, v.b)
  end
  local RAGE = tint(Board, "rage")
  Board.render(w, 1)
  eq(ring(atMark) .. " " .. face(atMark), RAGE .. " " .. RAGE, "at the mark: ring and portrait")
  eq(ring(elite) .. " " .. face(elite), RAGE .. " " .. RAGE, "an elite under it")
  eq(ring(over) .. " " .. face(over), own(w, over) .. " 255,255,255", "a point over it: its own look")
  eq(ring(boss) .. " " .. face(boss), own(w, boss) .. " 255,255,255", "an end boss under it: its own look")

  ent.stunUntil[atMark] = w.tick + 20
  Board.render(w, 1)
  eq(ring(atMark) .. " " .. face(atMark), tint(Board, "tokenStun") .. " " .. tint(Board, "tokenStun"),
    "a stun over the red")
  ent.stunUntil[atMark] = 0
  ent.bolster[atMark], ent.bolster[over] = w.cache.bolMax, w.cache.bolMax
  Board.render(w, 1)
  eq(ring(atMark) .. " " .. face(atMark), RAGE .. " " .. RAGE, "the red over Battle Shout's stacks")
  eq(ring(over), tint(Board, "bolster"), "the same stacks over the mark: Battle Shout's tint")
  Board.onEvent("hit", 0, ent.id[atMark], nil, nil, 2)
  Board.render(w, 1)
  eq(ring(atMark) .. " " .. face(atMark), "255,255,255 " .. RAGE, "a hit's flash on the ring, the red on the face")
  Board.setTime(1.2)
  Board.render(w, 1)
  eq(ring(atMark), RAGE, "the red after the flash")
  -- Healed out of it, as an Oracle's heal may.
  ent.bolster[atMark] = 0
  ent.hp[atMark] = mark(atMark) + 1
  Board.render(w, 1)
  eq(ring(atMark) .. " " .. face(atMark), own(w, atMark) .. " 255,255,255", "over the mark again: its own look")

  -- At +8 the affix is not active: the mark alone tints nothing.
  local Board8, c8 = tokenBoard()
  local w8, foes8 = rosterRun(8, 1)
  local low = foes8[1]
  w8.ent.hp[low] = 1
  Board8.render(w8, 1)
  local t8 = texOf(c8, Board8, w8.ent.id[low])
  eq(colourOf(t8) .. " " .. colourOf(parts(c8, t8)), own(w8, low) .. " 255,255,255", "+8: its own look")
end)

test("tokens: a token over the tower is drawn pushed out along its ray until the discs touch; squares and the rest stay", function()
  for _, side in ipairs({ REF, 2 * REF }) do
    local Board, c = tokenBoard(nil, side)
    -- Around a tower off the board's centre: an end boss and a lesser boss
    -- in contact, a token inside the tower, one on its centre, a square
    -- overlapping it, a token far out, and one whose disc just touches the
    -- tower's.
    local w = tokenWorld({ 65, 60, 50, 51, 40, 52, 53 })
    local ent = w.ent
    local scale = side / (2 * w.arenaHalf)
    local floors = { [65] = 44 * 1.4, [60] = 28 * 1.25, [53] = 20 * 1.25 }
    local touch = (8 * 256 * scale + floors[53] * side / REF / 2) / scale
    local ox, oy = 20 * 256, -15 * 256
    local at = {
      { 0, 0 }, { 14 * 256, 0 }, { -12 * 181, 12 * 181 }, { 0, -2 * 256 }, { 0, 0 }, { -6 * 256, 0 },
      { 60 * 256, 60 * 256 }, { 0, touch },
    }
    for i = 1, ent.count do ent.x[i], ent.y[i] = ox + at[i][1], oy + at[i][2] end
    local simX, simY = {}, {}
    for i = 1, ent.count do simX[i], simY[i] = ent.x[i], ent.y[i] end
    Board.render(w, 1)
    local bx, by = Board.frame:GetCenter()
    local tower = texOf(c, Board, ent.id[1])
    local towerR, cx0, cy0 = box(c, tower)
    towerR = towerR / 2
    near(towerR, 8 * 256 * scale, side .. ": the tower's disc, its look's size")
    near(cx0, bx + ox * scale, side .. ": the tower at its entity")
    near(cy0, by + oy * scale, side .. ": the tower at its entity")
    for slot = 2, 4 do
      local t = texOf(c, Board, ent.id[slot])
      local ts, tx, ty = box(c, t)
      local dx, dy = tx - cx0, ty - cy0
      local what = ("%.0f, slot %.0f"):format(side, slot)
      near(math.sqrt(dx * dx + dy * dy), towerR + ts / 2, what .. ": touching the tower")
      local len = math.sqrt(at[slot][1] ^ 2 + at[slot][2] ^ 2)
      near(dx / (towerR + ts / 2), at[slot][1] / len, what .. ": along its ray")
      near(dy / (towerR + ts / 2), at[slot][2] / len, what .. ": along its ray")
    end
    local centre = texOf(c, Board, ent.id[5])
    local cs, cx, cy = box(c, centre)
    near(cx, cx0, side .. ": a token on the centre, straight")
    near(cy, cy0 - towerR - cs / 2, side .. ": down")
    for _, slot in ipairs({ 6, 7, 8 }) do
      local _, tx, ty = box(c, texOf(c, Board, ent.id[slot]))
      near(tx, bx + simX[slot] * scale, side .. ", slot " .. slot .. ": at its entity")
      near(ty, by + simY[slot] * scale, side .. ", slot " .. slot .. ": at its entity")
    end
    for i = 1, ent.count do
      check(ent.x[i] == simX[i] and ent.y[i] == simY[i], "the simulation's positions untouched")
    end
    -- A steady frame moves nothing. Tokens pushed out that step closer
    -- along their ray stay where they are drawn, at most one SetPoint per
    -- moved token as before.
    c.resetCalls()
    Board.render(w, 1)
    eq(c.calls.SetPoint, 0, side .. ": no call on a steady frame")
    local before = {}
    for slot = 2, 3 do before[slot] = { select(2, box(c, texOf(c, Board, ent.id[slot]))) } end
    Board.capture(w)
    ent.x[2] = ox + 13 * 256
    ent.x[3], ent.y[3] = ox - 11 * 181, oy + 11 * 181
    ent.x[7] = ent.x[7] + 256
    c.resetCalls()
    Board.render(w, 1)
    check(c.calls.SetPoint <= 3, side .. ": at most one SetPoint per moved token")
    for slot = 2, 3 do
      local _, tx, ty = box(c, texOf(c, Board, ent.id[slot]))
      near(tx, before[slot][1], side .. ", slot " .. slot .. ": still drawn touching the tower")
      near(ty, before[slot][2], side .. ", slot " .. slot .. ": still drawn touching the tower")
    end
  end
end)

test("tokens: a pushed token's hits, shots, death and explosion draw where the token was drawn, clear of the tower", function()
  for _, side in ipairs({ REF, 2 * REF }) do
    local Board, c = tokenBoard(nil, side)
    -- An end boss, a lesser boss and a sapper in contact with a tower off
    -- the board's centre, and a token far out.
    local w = tokenWorld({ 65, 60, 56, 50 })
    local ent = w.ent
    local scale = side / (2 * w.arenaHalf)
    local ox, oy = 20 * 256, -15 * 256
    local at = { { 0, 0 }, { 14 * 256, 0 }, { -12 * 181, 12 * 181 }, { 0, -11 * 256 }, { 60 * 256, 60 * 256 } }
    for i = 1, ent.count do ent.x[i], ent.y[i] = ox + at[i][1], oy + at[i][2] end
    Board.render(w, 1)
    local towerS, tx0, ty0 = box(c, texOf(c, Board, ent.id[1]))
    local drawn = {}
    for slot = 2, 5 do drawn[slot] = { select(2, box(c, texOf(c, Board, ent.id[slot]))) } end
    local function x(slot) return ent.x[slot] end
    local function y(slot) return ent.y[slot] end
    -- The lesser boss is hit and shoots; the end boss and the far token
    -- die; the sapper explodes, then dies.
    Board.onEvent("hit", ent.id[1], ent.id[3], x(3), y(3), 20)
    Board.onEvent("shot", ent.id[3], ent.id[1], x(3), y(3), 0)
    Board.onEvent("death", ent.id[2], 65, x(2), y(2))
    Board.onEvent("death", ent.id[5], 50, x(5), y(5))
    Board.onEvent("explode", ent.id[4], 56, x(4), y(4))
    Board.onEvent("death", ent.id[4], 56, x(4), y(4))
    ent.alive[2], ent.alive[4], ent.alive[5] = false, false, false
    Board.render(w, 1)
    local fx = {}
    for _, r in ipairs(c.regions) do
      if r.kind == "Texture" and not r.kkId and c.under(r, Board.frame) and r:IsVisible() and #r.points == 1
        and r.points[1].point == "CENTER" then
        fx[#fx + 1] = r
      end
    end
    -- Each effect's centre, matched to the token drawn there.
    local seen = {}
    for _, r in ipairs(fx) do
      local s, cx, cy = box(c, r)
      for slot = 2, 5 do
        if math.abs(cx - drawn[slot][1]) < 1e-6 and math.abs(cy - drawn[slot][2]) < 1e-6 then
          seen[slot] = (seen[slot] or 0) + 1
          if slot == 2 then
            local d = math.sqrt((cx - tx0) ^ 2 + (cy - ty0) ^ 2)
            check(d >= towerS / 2 + s / 2 - 1e-6, side .. ": the boss's death disc clear of the tower")
          end
        end
      end
    end
    local what = tostring(side)
    eq(seen[3], 2, what .. ": the hit's and the shot's sparks on the lesser boss as drawn")
    eq(seen[2], 1, what .. ": the end boss's death disc where it was drawn")
    eq(seen[4], 3, what .. ": the sapper's blast, core and death disc where it was drawn")
    eq(seen[5], 1, what .. ": the far token's death at its entity")
    eq(#fx, 7, what .. ": no other effect")
  end
end)

test("tokens: a pushed splitter's split burst draws on its death disc, where its token was drawn", function()
  for _, side in ipairs({ REF, 2 * REF }) do
    local Board, c = tokenBoard(nil, side)
    -- A Horror (57) in contact with a tower off the board's centre, which
    -- pushes its token out, dies into four rats (54).
    local w = tokenWorld({ 57 })
    local ent = w.ent
    local ox, oy = 20 * 256, -15 * 256
    ent.x[1], ent.y[1] = ox, oy
    ent.x[2], ent.y[2] = ox + 9 * 181, oy + 9 * 181
    Board.render(w, 1)
    local _, dx, dy = box(c, texOf(c, Board, ent.id[2]))
    Board.onEvent("death", ent.id[2], 57, ent.x[2], ent.y[2])
    Board.onEvent("split", ent.id[2], 4, ent.x[2], ent.y[2], 54)
    ent.alive[2] = false
    Board.render(w, 1)
    local centres = {}
    for _, r in ipairs(c.regions) do
      if r.kind == "Texture" and not r.kkId and c.under(r, Board.frame) and r:IsVisible() and #r.points == 1
        and r.points[1].point == "CENTER" then
        local _, cx, cy = box(c, r)
        centres[#centres + 1] = { cx, cy }
      end
    end
    eq(#centres, 2, side .. ": the death disc and the split burst")
    for i, p in ipairs(centres) do
      near(p[1], dx, side .. ", effect " .. i .. ": x where the token was drawn")
      near(p[2], dy, side .. ", effect " .. i .. ": y where the token was drawn")
    end
  end
end)

test("tokens: a token follows its entity by id with one SetPoint, its parts with none", function()
  local Board, c = tokenBoard()
  local w = tokenWorld({ 50, 60, 65 })
  local ent = w.ent
  Board.render(w, 1)
  Board.capture(w)
  for i = 2, 4 do ent.x[i] = ent.x[i] + 1024 end
  c.resetCalls()
  Board.render(w, 0.5)
  eq(c.calls.SetPoint, 3, "one SetPoint per token")
  local scale = REF / (2 * w.arenaHalf)
  local bx = Board.frame:GetCenter()
  for i = 2, 4 do
    local t = texOf(c, Board, ent.id[i])
    local _, tx = box(c, t)
    near(tx, bx + (ent.x[i] - 512) * scale, i .. ": halfway")
    local p, f = parts(c, t)
    local _, px = box(c, p)
    near(px, tx, i .. ": the portrait with it")
    if f then
      local _, fx = box(c, f)
      check(fx > tx, i .. ": the frame with it")
    end
  end
  -- A new entity in the slot jumps to its place.
  Board.capture(w)
  ent.id[2], ent.x[2] = 900, ent.x[2] + 4096
  Board.render(w, 0.5)
  local _, tx = box(c, texOf(c, Board, 900))
  near(tx, bx + ent.x[2] * scale, "a new id jumps")
end)

test("tokens: a token's death leaves a fading disc of its size, a square's death the square it left", function()
  local Board, c = tokenBoard()
  local w = tokenWorld({ 65, 40 })
  local ent = w.ent
  Board.render(w, 1)
  local boss = texOf(c, Board, ent.id[2])
  local p, f = parts(c, boss)
  ent.alive[2], ent.alive[3] = false, false
  Board.onEvent("death", ent.id[2], 65, ent.x[2], ent.y[2], 0)
  Board.onEvent("death", ent.id[3], 40, ent.x[3], ent.y[3], 0)
  Board.render(w, 1)
  check(not shown(boss) and not shown(p) and not shown(f), "the token and its parts gone")
  local scale = REF / (2 * w.arenaHalf)
  local bx = Board.frame:GetCenter()
  local disc, square
  for _, r in ipairs(c.regions) do
    if r.kind == "Texture" and not r.kkId and c.under(r, Board.frame) and r:IsVisible() and #r.points == 1 then
      local _, x = box(c, r)
      if math.abs(x - (bx + ent.x[2] * scale)) < 1e-6 then disc = r end
      if math.abs(x - (bx + ent.x[3] * scale)) < 1e-6 then square = r end
    end
  end
  check(disc and square, "both deaths drawn")
  eq(disc.file, DISC, "the token's death a disc")
  near(box(c, disc), 44 * BOSS_RING, "as wide as the token")
  eq(disc.sublevel, 3, "over the entities")
  near(disc.alpha, 1, "opaque at first")
  check(square.file == nil and square.color, "the square's death a square")
  near(box(c, square), math.max(2, 4 * 256 * scale), "4 units wide")
  Board.setTime(1.15)
  Board.render(w, 1)
  near(disc.alpha, 0.5, "half faded")
  Board.setTime(1.31)
  Board.render(w, 1)
  check(not disc:IsVisible(), "faded out")
end)

test("tokens: one portrait call when a texture takes a token, none on a steady frame, none to move or tint", function()
  local Board, c = tokenBoard()
  local kinds = {}
  -- Kinds 50-58 four times, 59-66 three times: 21 framed tokens.
  for i = 1, 60 do kinds[i] = 50 + (i - 1) % 17 end
  local w = tokenWorld(kinds)
  local ent = w.ent
  for i = 1, ent.count do ent.x[i] = -24000 + (i - 1) * 768 end
  c.resetCalls()
  Board.render(w, 1)
  eq(c.calls.SetPortraitTextureFromCreatureDisplayID, 60, "one per token")
  eq(c.calls.SetAtlas, 21, "one per framed token")
  c.resetCalls()
  Board.render(w, 1)
  for name, k in pairs(c.calls) do eq(k, 0, name .. " on a steady frame") end
  -- Moved, stunned, then the stun over: no portrait or atlas call.
  Board.capture(w)
  for i = 2, ent.count do
    ent.x[i] = ent.x[i] + 256
    ent.stunUntil[i] = w.tick + 5
  end
  c.resetCalls()
  Board.render(w, 1)
  eq(c.calls.SetPoint, 60, "one SetPoint per moved token")
  eq(c.calls.SetVertexColor, 120, "the ring and the face of each stunned token")
  w.tick = w.tick + 5
  c.resetCalls()
  Board.render(w, 1)
  eq(c.calls.SetVertexColor, 120, "and back")
  eq(c.calls.SetPortraitTextureFromCreatureDisplayID + c.calls.SetAtlas + c.calls.SetTexture, 0,
    "no image set to move or tint")
  -- A new entity on a slot takes the portrait again, even of the same display.
  ent.id[2] = 990
  c.resetCalls()
  Board.render(w, 1)
  eq(c.calls.SetPortraitTextureFromCreatureDisplayID, 1, "one for the new entity")
  -- A resized board resizes each token once: its ring, then its parts'
  -- anchors.
  Board.frame:SetSize(2 * REF, 2 * REF)
  c.resetCalls()
  Board.render(w, 1)
  eq(c.calls.SetSize, 60 + 1, "one SetSize per token, and the tower")
  eq(c.calls.SetPoint, 60 + 1 + 60 * 2 + 21 * 2, "a SetPoint per entity, two per portrait and two per frame")
  eq(c.calls.SetPortraitTextureFromCreatureDisplayID, 0, "no portrait call to resize")
end)

-- The state of ring t's parts, as text: each one's visibility and image.
local function stateOf(c, t)
  local p, f = parts(c, t)
  local function one(r)
    if not shown(r) then return "hidden" end
    return ("%s/%s/%s/%s/%s/%s"):format(tostring(r.file), tostring(r.portrait), tostring(r.atlas),
      r.color and rgb(r.color) or "-", r.vertex and rgb(r.vertex) or "-", tostring(r.sublevel))
  end
  return one(p) .. " " .. one(f)
end

test("tokens: a pooled texture reused in any direction keeps nothing of its last use", function()
  -- Each case: the kind first drawn on the slot, then the kind that
  -- reuses its texture, or with apart set the kind that takes a texture of
  -- the other frame (an ally's after an enemy's, or the reverse).
  local cases = {
    { 65, 40, "a boss to a square" },
    { 40, 60, "a square to an elite" },
    { 60, 50, "an elite to a regular token" },
    { 50, 66, "a regular token to a boss" },
    { 66, 62, "a boss to an elite" },
    { 50, 52, "a token to another display" },
    { 62, 36, "an elite to a ground ward" },
    { 65, 35, "a boss to an ally", true },
    { 36, 65, "a ground ward to a boss" },
    { 35, 51, "an ally to a token", true },
    { 38, 35, "a summon to an ally", true },
    { 35, 39, "an ally to the pet", true },
    { 38, 50, "a summon to an enemy's token" },
    { 65, 39, "a boss to the pet" },
    { 39, 38, "the pet to a summon" },
  }
  -- Released on a frame of its own, or taken by the next entity of its
  -- slot on the frame the last one left.
  local runs = {}
  for _, inPlace in ipairs({ false, true }) do
    for _, k in ipairs(cases) do
      runs[#runs + 1] = { k[1], k[2], k[3] .. (inPlace and ", in place" or ""), inPlace, k[4] }
    end
  end
  for _, k in ipairs(runs) do
    local inPlace = k[4]
    local Board, c = tokenBoard()
    local w = tokenWorld({ k[1] })
    local ent = w.ent
    ent.stunUntil[2] = w.tick + 40
    Board.render(w, 1)
    Board.onEvent("hit", 0, ent.id[2], nil, nil, 2)
    Board.render(w, 1)
    local old = texOf(c, Board, ent.id[2])
    if not inPlace then
      ent.alive[2] = false
      Board.render(w, 1)
      check(texOf(c, Board, ent.id[2]) == nil, k[3] .. ": released")
      local p, f = parts(c, old)
      check(not shown(p) and not shown(f), k[3] .. ": its parts hidden with it")
    end
    ent.alive[2], ent.id[2], ent.kind[2], ent.stunUntil[2] = true, 700, k[2], 0
    ent.team[2] = k[2] >= T.ROSTER_KINDS[1] and k[2] <= T.ROSTER_KINDS[2] and World.TEAM_ENEMY or World.TEAM_KEEP
    Board.render(w, 1)
    local tex = texOf(c, Board, 700)
    if k[5] then
      check(tex and tex ~= old and tex.parent ~= old.parent, k[3] .. ": a texture of the other frame")
      check(not old:IsVisible(), k[3] .. ": the old one hidden")
      local p, f = parts(c, old)
      check(not shown(p) and not shown(f), k[3] .. ": its parts hidden with it")
    else
      check(tex == old, k[3] .. ": the texture reused")
    end
    -- The same kind on a fresh board: what it must look like.
    local Fresh, c2 = tokenBoard()
    local fw = tokenWorld({ k[2] })
    fw.ent.id[2] = 700
    Fresh.render(fw, 1)
    local ref = texOf(c2, Fresh, 700)
    for _, field in ipairs({ "file", "portrait", "atlas", "layer", "sublevel", "alpha", "w", "h" }) do
      eq(tex[field], ref[field], k[3] .. ": its " .. field)
    end
    eq(tex.color and rgb(tex.color) or "-", ref.color and rgb(ref.color) or "-", k[3] .. ": its colour")
    eq(tex.vertex and rgb(tex.vertex) or "255,255,255", ref.vertex and rgb(ref.vertex) or "255,255,255",
      k[3] .. ": its vertex colour")
    eq(stateOf(c, tex), stateOf(c2, ref), k[3] .. ": its parts")
    local _, atX, atY = box(c, tex)
    local _, refX, refY = box(c2, ref)
    near(atX, refX, k[3] .. ": where it draws")
    near(atY, refY, k[3] .. ": where it draws")
    local tp, tf = parts(c, tex)
    local rp, rf = parts(c2, ref)
    if shown(rp) then near(box(c, tp), box(c2, rp), k[3] .. ": the portrait's side") end
    if shown(rf) then
      near(box(c, tf), box(c2, rf), k[3] .. ": the frame's side")
      local _, ax, ay = box(c, tf)
      local _, bx, by = box(c2, rf)
      local _, tx, ty = box(c, tex)
      local _, rx, ry = box(c2, ref)
      near(ax - tx, bx - rx, k[3] .. ": the frame's offset")
      near(ay - ty, by - ry, k[3] .. ": the frame's offset")
    end
  end
end)

test("tokens: a reset hides every token's parts, and the next world's tokens set theirs again", function()
  local Board, c = tokenBoard()
  local w = tokenWorld({ 60, 65, 50 })
  Board.render(w, 1)
  Board.reset()
  local any = false
  for _, r in ipairs(c.regions) do
    if r.kind == "Texture" and c.under(r, Board.frame) and r:IsVisible() and (r.portrait or r.atlas) then any = true end
  end
  check(not any, "no portrait or frame after a reset")
  c.resetCalls()
  Board.render(w, 1)
  eq(c.calls.SetPortraitTextureFromCreatureDisplayID, 3, "the portraits set again")
  eq(c.calls.SetAtlas, 2, "the frames set again")
end)

test("tokens: a client without the portrait call draws a disc in the ring's colour, and no part", function()
  for _, opts in ipairs({ { noPortrait = true }, { noCompat = true } }) do
    local what = opts.noPortrait and "no portrait call" or "no Compat"
    local Board, c = tokenBoard(opts)
    local w = tokenWorld({ 50, 60, 65, 40 })
    Board.render(w, 1)
    for slot = 2, 4 do
      local kind = w.ent.kind[slot]
      local t = texOf(c, Board, w.ent.id[slot])
      eq(t.file, DISC, what .. ": " .. kind .. " a disc")
      eq(colourOf(t), RINGS[ROSTER[kind][1]], what .. ": " .. kind .. " in its ring's colour")
      local p, f = parts(c, t)
      check(p == nil and f == nil, what .. ": " .. kind .. " has no part")
      near(box(c, t), ROSTER[kind][3] * (kind == 65 and BOSS_RING or RING), what .. ": " .. kind .. " the token's size")
    end
    eq(c.calls.SetAtlas, 0, what .. ": no atlas")
    Board.onEvent("hit", 0, w.ent.id[3], nil, nil, 2)
    w.ent.stunUntil[4] = w.tick + 5
    Board.render(w, 1)
    eq(colourOf(texOf(c, Board, w.ent.id[3])), "255,255,255", what .. ": the flash")
    eq(colourOf(texOf(c, Board, w.ent.id[4])), tint(Board, "tokenStun"), what .. ": the stun")
  end
end)

test("tokens: a portrait the client fails to set leaves the ring's disc, with no frame", function()
  local Board, c = tokenBoard()
  c.env.SetPortraitTextureFromCreatureDisplayID = function() error("no portrait") end
  local w = tokenWorld({ 50, 65 })
  Board.render(w, 1)
  for slot = 2, 3 do
    local t = texOf(c, Board, w.ent.id[slot])
    eq(t.file, DISC, slot .. ": a disc")
    local p, f = parts(c, t)
    check(not shown(p) and not shown(f), slot .. ": no portrait and no frame shown")
  end
  eq(c.calls.SetAtlas, 0, "no frame set")
  for _, r in ipairs(c.regions) do
    if r.kind == "Texture" and c.under(r, Board.frame) and r:IsVisible() then
      check(r.file or r.color or r.portrait or r.atlas, "no texture shown without an image")
    end
  end
end)

test("tokens: the mock refuses what the client refuses, and a texture holds one image at a time", function()
  local c = T.client()
  local f = c.env.CreateFrame("Frame", nil, c.UIParent)
  local t = f:CreateTexture(nil, "ARTWORK")
  local fs = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  local portrait = c.env.SetPortraitTextureFromCreatureDisplayID
  local function refused(fn, what) check(not pcall(fn), what .. " refused") end
  refused(function() t:SetAtlas(5) end, "an atlas that is not a string")
  refused(function() t:SetAtlas("no-such-atlas") end, "an atlas the client lacks")
  refused(function() fs:SetAtlas(ELITE_ATLAS) end, "SetAtlas on a font string")
  refused(function() portrait(fs, 31) end, "a portrait on a font string")
  refused(function() portrait(f, 31) end, "a portrait on a frame")
  refused(function() portrait(t, "31") end, "a display that is not a number")
  refused(function() portrait(t, 31.5) end, "a display that is not an integer")
  refused(function() f:CreateTexture(nil, "ARTWORK", nil, 8) end, "a sublevel over 7")
  refused(function() t:SetDrawLayer("ARTWORK", -9) end, "a sublevel under -8")
  refused(function() t:SetVertexColor("1", 1, 1) end, "a colour that is not a number")
  refused(function() c.env.C_Texture.GetAtlasInfo(nil) end, "an atlas query without a name")
  eq(c.env.C_Texture.GetAtlasInfo(ELITE_ATLAS:lower()).width, 100, "an atlas matched in any case")
  eq(c.env.C_Texture.GetAtlasInfo("no-such-atlas"), nil, "a missing atlas answers nil")
  portrait(t, 31)
  check(t.portrait == 31 and t.file == nil and t.atlas == nil, "the portrait")
  t:SetAtlas(BOSS_ATLAS)
  check(t.atlas == BOSS_ATLAS and t.portrait == nil, "the atlas replaces it")
  t:SetTexture(DISC)
  check(t.file == DISC and t.atlas == nil, "a file replaces it")
  t:SetColorTexture(1, 0, 0, 1)
  check(t.color and t.file == nil and t.portrait == nil, "a colour replaces it")
  check(T.client({ noPortrait = true }).env.SetPortraitTextureFromCreatureDisplayID == nil, "noPortrait: no call")
end)

-- The widget calls a world of the kinds without a display makes: its
-- first frame, a steady one, all moved, all stunned, the stun over, a hit
-- flash, a death and an area.
local function legacyCalls(Board, c)
  local w = tokenWorld({ 40, 41, 45, 46, 35, 36 })
  local ent = w.ent
  local out = {}
  local function step(name, fn)
    c.resetCalls()
    fn()
    local counts = {}
    for _, m in ipairs({ "SetPoint", "SetSize", "SetAlpha", "SetColorTexture", "SetVertexColor", "SetTexture", "Show",
      "Hide", "SetAtlas", "SetPortraitTextureFromCreatureDisplayID" }) do
      counts[#counts + 1] = c.calls[m] or 0
    end
    out[#out + 1] = name .. " " .. table.concat(counts, ",")
  end
  step("first", function() Board.render(w, 1) end)
  step("steady", function() Board.render(w, 1) end)
  step("moved", function()
    Board.capture(w)
    for i = 1, ent.count do ent.x[i] = ent.x[i] + 256 end
    Board.render(w, 1)
  end)
  step("stunned", function()
    for i = 2, ent.count do ent.stunUntil[i] = w.tick + 5 end
    Board.render(w, 1)
  end)
  step("over", function()
    w.tick = w.tick + 5
    Board.render(w, 1)
  end)
  step("flash", function()
    Board.onEvent("hit", 0, ent.id[2], ent.x[2], ent.y[2], 2)
    Board.render(w, 1)
  end)
  step("death", function()
    ent.alive[3] = false
    Board.onEvent("death", ent.id[3], 41, ent.x[3], ent.y[3], 0)
    Board.render(w, 1)
  end)
  step("area", function()
    Board.onEvent("area", 1, 9001, 0, 0, 2048)
    Board.render(w, 1)
  end)
  -- The layer and sublevel of every entity texture, by slot.
  local layers = {}
  for i = 1, ent.count do
    local t = texOf(c, Board, ent.id[i])
    layers[#layers + 1] = t and (t.layer .. " " .. tostring(t.sublevel)) or "-"
  end
  return table.concat(out, "; "), table.concat(layers, ",")
end

-- The widget calls legacyCalls counts for squares, discs and a ground ward,
-- pinned: what draws them does not change with tokens. The ground ward
-- lies on BORDER 0, under every token.
local LEGACY_CALLS = "first 7,7,7,10,4,2,8,0,0,0; steady 0,0,0,0,0,0,0,0,0,0; moved 7,0,0,0,0,0,0,0,0,0; "
  .. "stunned 0,0,0,4,2,0,0,0,0,0; over 0,0,0,4,2,0,0,0,0,0; flash 1,1,1,2,0,0,1,0,0,0; "
  .. "death 2,1,2,1,0,0,2,1,0,0; area 3,1,3,0,1,1,3,0,0,0"
local LEGACY_LAYERS = "ARTWORK 2,ARTWORK 1,-,ARTWORK 1,ARTWORK 1,ARTWORK 2,BORDER 0"

test("tokens: the kinds without a display make the same widget calls, with tokens on the board or without", function()
  local Board, c = tokenBoard()
  local calls, layers = legacyCalls(Board, c)
  eq(calls, LEGACY_CALLS, "the calls")
  eq(layers, LEGACY_LAYERS, "the layers")
  -- With tokens on the board too, the legacy textures end as they would.
  local B2, c2 = tokenBoard()
  local w = tokenWorld({ 40, 60, 46, 65 })
  B2.render(w, 1)
  local square, boss = texOf(c2, B2, w.ent.id[2]), texOf(c2, B2, w.ent.id[4])
  for _, t in ipairs({ square, boss }) do
    check(t.file == nil and t.color, "a square")
    eq(t.sublevel, 1, "on the enemies' sublevel")
    check(t.vertex == nil, "never given a vertex colour")
    check(parts(c2, t) == nil, "no part")
  end
end)

-- A world with the tower, a boss of kind and 3 regular enemies, every
-- column Bars reads.
local function bossWorld(kind)
  local w = tokenWorld({ kind, 50, 40, 51 })
  local ent = w.ent
  ent.flags, ent.hp, ent.maxHp = {}, {}, {}
  for i = 1, ent.count do ent.flags[i], ent.hp[i], ent.maxHp[i] = 0, 100, 100 end
  ent.flags[2], ent.hp[2], ent.maxHp[2] = D.FLAG_BOSS, 1500, 6000
  return w
end

local function stripText(c, board)
  for _, r in ipairs(c.regions) do
    if r.kind == "FontString" and c.under(r, board) and r:IsVisible() then return r:GetText() end
  end
end

test("tokens: the boss strip names a boss whose name the locale sets, and shows health alone otherwise", function()
  local L = setmetatable({ TOWER_HP_FMT = "%.0f of %.0f", ENEMY_65 = "Ramstein the Gorger", BOSS_NAME_FMT = "%s: %s" },
    { __index = function(_, key) return key end })
  local Board, c = tokenBoard({ bars = true, L = L })
  local w = bossWorld(65)
  Board.render(w, 1)
  eq(stripText(c, Board.frame), "Ramstein the Gorger: 1500 of 6000", "the name, then the health")
  c.resetCalls()
  Board.render(w, 1)
  eq(c.calls.SetText, 0, "no text call on a steady frame")
  -- Another boss in its place at the same health: its own text.
  w.ent.kind[2], w.ent.id[2] = 66, 800
  Board.render(w, 1)
  eq(stripText(c, Board.frame), "1500 of 6000", "kind 66 has no name here: health alone")
  w.ent.kind[2], w.ent.id[2] = 65, 801
  Board.render(w, 1)
  eq(stripText(c, Board.frame), "Ramstein the Gorger: 1500 of 6000", "named again")
  w.ent.kind[2], w.ent.id[2] = 46, 802
  Board.render(w, 1)
  eq(stripText(c, Board.frame), "1500 of 6000", "a legacy boss: health alone, the missing key not shown")
  -- Without a format of its own, the strip's default joins them.
  local Plain, c2 = tokenBoard({ bars = true, L = { ENEMY_65 = "Ramstein the Gorger" } })
  Plain.render(bossWorld(65), 1)
  eq(stripText(c2, Plain.frame), "Ramstein the Gorger   1500 / 6000", "the default format")
end)

test("tokens: in the addon, the strip names the roster's end bosses from the locale", function()
  local c = T.client()
  local ans = c.start()
  c.slash("/kk")
  local board = ans.Board.frame
  for _, kind in ipairs({ 65, 66, 46 }) do
    ans.Board.reset()
    ans.Board.render(bossWorld(kind), 1)
    local name = kind ~= 46 and ROSTER[kind][5]
    eq(stripText(c, board), name and (name .. "   1500 / 6000") or "1500 / 6000", kind .. ": the strip")
  end
end)

-- The visible textures on the board that draw no entity and have one
-- anchor: the hit sparks, shots, deaths and area flashes.
local function effects(c, Board)
  local out = {}
  for _, r in ipairs(c.regions) do
    if r.kind == "Texture" and not r.kkId and c.under(r, Board.frame) and r:IsVisible() and #r.points == 1 then
      out[#out + 1] = r
    end
  end
  return out
end

test("tokens: a token's death disc is as wide as the token drawn, at any board side and any radius", function()
  for _, k in ipairs({ { 65, 2 * REF }, { 65, REF / 2 }, { 90, REF }, { 60, 3 * REF } }) do
    local Board, c = tokenBoard(nil, k[2])
    local w = tokenWorld({ k[1] })
    local ent = w.ent
    Board.render(w, 1)
    local side = box(c, texOf(c, Board, ent.id[2]))
    ent.alive[2] = false
    Board.onEvent("death", ent.id[2], ent.kind[2], ent.x[2], ent.y[2], 0)
    Board.render(w, 1)
    local what = k[1] .. " at " .. k[2]
    local fx = effects(c, Board)
    eq(#fx, 1, what .. ": one disc")
    eq(fx[1].file, DISC, what .. ": round")
    near(box(c, fx[1]), side, what .. ": as wide as the token")
  end
end)

test("tokens: an effect that takes the slot of a token's death keeps none of its size or shape", function()
  local Board, c = tokenBoard()
  local w = tokenWorld({})
  Board.onEvent("death", 999, 65, 0, 0, 0)
  -- 95 shots fill the other slots; the hit after them takes the death's.
  for k = 1, 95 do Board.onEvent("shot", 1, 2, 100 * k, 0, 0) end
  Board.onEvent("hit", 0, nil, -5000, 3000, 2)
  Board.render(w, 1)
  local scale = REF / (2 * w.arenaHalf)
  local bx, by = Board.frame:GetCenter()
  local spark
  for _, r in ipairs(effects(c, Board)) do
    local _, x, y = box(c, r)
    if math.abs(x - (bx - 5000 * scale)) < 1e-6 and math.abs(y - (by + 3000 * scale)) < 1e-6 then spark = r end
  end
  check(spark, "the spark drawn")
  near(box(c, spark), math.max(2, 1.5 * 256 * scale), "the spark's own size")
  check(spark.file == nil and spark.color, "a square spark")
end)

test("tokens: a ground look with a display dies as a ground look does, and a display without px has no floor", function()
  local Board, c = tokenBoard()
  local w = tokenWorld({ 92 })
  Board.render(w, 1)
  local scale = REF / (2 * w.arenaHalf)
  near(box(c, (parts(c, texOf(c, Board, w.ent.id[2])))), math.max(2, 512 * scale), "no px: the radius alone")
  w.ent.alive[2] = false
  Board.onEvent("death", 999, 37, 0, 0, 0)
  Board.onEvent("death", 998, 36, 0, 0, 0)
  Board.render(w, 1)
  local fx = effects(c, Board)
  eq(#fx, 2, "two deaths")
  for _, r in ipairs(fx) do
    check(r.file == nil and r.color, "a square, as a ground ward's death")
    near(box(c, r), math.max(2, 4 * 256 * scale), "4 units wide")
  end
end)

test("tokens: a texture reused by a token keeps no part, flash or frame state of its last token", function()
  -- A portrait that fails on a texture that was an elite shows no frame.
  local Board, c = tokenBoard()
  local w = tokenWorld({ 60 })
  Board.render(w, 1)
  local tex = texOf(c, Board, w.ent.id[2])
  w.ent.alive[2] = false
  Board.render(w, 1)
  c.env.SetPortraitTextureFromCreatureDisplayID = function() error("no portrait") end
  w.ent.alive[2], w.ent.id[2] = true, 777
  c.resetCalls()
  Board.render(w, 1)
  check(texOf(c, Board, 777) == tex, "reused")
  local p, f = parts(c, tex)
  check(not shown(p) and not shown(f), "no portrait and no frame")
  eq(c.calls.SetAtlas, 0, "no frame set for it")
  -- A regular token reused from an elite recolours its ring alone on a flash.
  Board, c = tokenBoard()
  w = tokenWorld({ 60 })
  Board.render(w, 1)
  w.ent.alive[2] = false
  Board.render(w, 1)
  w.ent.alive[2], w.ent.id[2], w.ent.kind[2] = true, 778, 50
  Board.render(w, 1)
  Board.onEvent("hit", 0, 778, nil, nil, 2)
  c.resetCalls()
  Board.render(w, 1)
  eq(c.calls.SetVertexColor, 1, "the ring only")
  -- An elite reusing a texture released mid-flash dims its frame on its
  -- own first hit.
  Board, c = tokenBoard()
  w = tokenWorld({ 60 })
  Board.render(w, 1)
  Board.onEvent("hit", 0, w.ent.id[2], nil, nil, 2)
  Board.render(w, 1)
  tex = texOf(c, Board, w.ent.id[2])
  w.ent.alive[2] = false
  Board.render(w, 1)
  w.ent.alive[2], w.ent.id[2] = true, 779
  Board.onEvent("hit", 0, 779, nil, nil, 2)
  Board.render(w, 1)
  local _, frame = parts(c, tex)
  eq(colourOf(frame), "115,115,115", "the frame dims")
  Board.setTime(1.2)
  Board.render(w, 1)
  eq(colourOf(frame), "255,255,255", "and comes back")
end)

test("tokens: Compat asks the client for an atlas once per name", function()
  local Board, c = tokenBoard()
  local n = 0
  local get = c.env.C_Texture.GetAtlasInfo
  c.env.C_Texture.GetAtlasInfo = function(...)
    n = n + 1
    return get(...)
  end
  local kinds = {}
  for i = 1, 20 do kinds[i] = i % 2 == 0 and 60 or 65 end
  Board.render(tokenWorld(kinds), 1)
  eq(n, 2, "two names, two queries")
  eq(c.calls.SetAtlas, 20, "every frame set")
end)

test("tokens: the mock's portrait call replaces the file, the colour or the atlas a texture held", function()
  local c = T.client()
  local f = c.env.CreateFrame("Frame", nil, c.UIParent)
  local t = f:CreateTexture(nil, "ARTWORK")
  local portrait = c.env.SetPortraitTextureFromCreatureDisplayID
  t:SetTexture(DISC)
  portrait(t, 31)
  check(t.file == nil and t.portrait == 31, "the file replaced")
  t:SetColorTexture(1, 0, 0, 1)
  portrait(t, 31)
  check(t.color == nil and t.portrait == 31, "the colour replaced")
  t:SetAtlas(ELITE_ATLAS)
  portrait(t, 32)
  check(t.atlas == nil and t.portrait == 32, "the atlas replaced")
end)

test("tokens: a stunned square keeps the square's stun, a stunned token takes the token's, apart from gold", function()
  local Board, c = tokenBoard()
  local w = tokenWorld({ 40, 50, 60 })
  for i = 2, 4 do w.ent.stunUntil[i] = w.tick + 5 end
  Board.render(w, 1)
  local col = texOf(c, Board, w.ent.id[2]).color
  check(col[1] == 1 and col[2] == 0.92 and col[3] == 0.3, "the square's stun: 1, 0.92, 0.3")
  local tok = Board.TINTS.tokenStun
  for slot = 3, 4 do
    local t = texOf(c, Board, w.ent.id[slot])
    for _, r in ipairs({ t, (parts(c, t)) }) do
      check(r.vertex[1] == tok[1] and r.vertex[2] == tok[2] and r.vertex[3] == tok[3], slot .. ": the token's stun")
    end
  end
  local d = 0
  for k, v in ipairs({ 255, 200, 40 }) do d = d + (tok[k] * 255 - v) ^ 2 end
  check(math.sqrt(d) >= 60, "the token's stun 60 or more from the elites' gold")
end)

-- The board with the tower at the arena's centre and one ally per kind,
-- all at x, y units from it.
local function alliesAt(kinds, x, y, side)
  local Board, c, bns = tokenBoard(nil, side)
  local w = tokenWorld(kinds)
  local ent = w.ent
  ent.x[1], ent.y[1] = 0, 0
  for i = 2, ent.count do ent.x[i], ent.y[i] = x * 256, y * 256 end
  return Board, c, w, bns
end

-- Entity slot's token: its width, and its centre from the board's in px.
local function spot(c, Board, w, slot)
  local bx, by = Board.frame:GetCenter()
  local s, x, y = box(c, texOf(c, Board, w.ent.id[slot]))
  return s, x - bx, y - by
end

test("tokens: a creature of the keep draws as its portrait on the keep's ring, grown with the board, over no enemy's name", function()
  for _, side in ipairs({ REF, 2 * REF }) do
    local Board, c, w = alliesAt({ 39, 38 }, 60, 0, side)
    Board.render(w, 1)
    for slot, px in pairs({ [2] = 20, [3] = 16 }) do
      local t = texOf(c, Board, w.ent.id[slot])
      local p, f = parts(c, t)
      local what = ("slot %.0f at %.0f"):format(slot, side)
      eq(t.file, DISC, what .. ": a disc")
      eq(colourOf(t), "200,205,215", what .. ": in the keep's colour")
      near(box(c, t), px * RING * side / REF, what .. ": the ring's side")
      check(shown(p) and p.portrait == 31, what .. ": its creature's portrait")
      near(box(c, p), px * side / REF, what .. ": the portrait's side")
      check(f == nil, what .. ": no frame")
    end
  end
end)

test("tokens: a pet draws beside its place, so the enemy it bites shows, and summons on one point draw apart", function()
  local Board, c, w = alliesAt({ 39, 38, 38, 38, 50 }, 60, 0)
  local ent = w.ent
  -- The enemy a pet bites stands 3 units past it.
  ent.x[6] = 63 * 256
  Board.render(w, 1)
  local scale = REF / 200
  local s, px, py = spot(c, Board, w, 2)
  near(px, 60 * scale, "the pet as far out as its place")
  near(py, 10 * scale, "10 units to the left of the line from the tower")
  local es, ex, ey = spot(c, Board, w, 6)
  check(math.sqrt((px - ex) ^ 2 + (py - ey) ^ 2) > s / 2, "the enemy's centre clear of the pet's token")
  check(es > 0, "the enemy drawn")
  for a = 2, 5 do
    local sa, ax, ay = spot(c, Board, w, a)
    for b = a + 1, 5 do
      local sb, bx, by = spot(c, Board, w, b)
      local gap = math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
      check(gap >= 0.35 * (sa + sb), ("slots %.0f and %.0f: %.1f px apart"):format(a, b, gap))
    end
  end
  for i = 2, 5 do check(ent.x[i] == 60 * 256 and ent.y[i] == 0, "the simulation's positions untouched") end
end)

-- The player's report: a Hunter's pets look buggy and do not move smoothly.
test("tokens: a pet that crosses the tower passes under it at its own pace, and settles beside where it walks to", function()
  -- The Hunter's hawk is the fastest: 600 / 256 units a tick, 20 ticks a
  -- second.
  local STEP = 600 / 256 * 20 / 60
  local SCALE = REF / 200
  for _, slope in ipairs({ 0, 0.01, 0.3 }) do
    local Board, c, w = alliesAt({ 39 }, -40, -40 * slope)
    local ent = w.ent
    Board.render(w, 1)
    local _, lx, ly = spot(c, Board, w, 2)
    local len = math.sqrt(1 + slope * slope)
    local walked, nearest = STEP * len * SCALE, math.huge
    local x = -40
    while x < 40 do
      x = x + STEP
      ent.x[2], ent.y[2] = x * 256, x * slope * 256
      Board.render(w, 1)
      local _, nx, ny = spot(c, Board, w, 2)
      local dx, dy = nx - lx, ny - ly
      local what = ("slope %.2f at %.1f"):format(slope, x)
      check(math.sqrt(dx * dx + dy * dy) <= 1.25 * walked, what .. ": at most a quarter faster than its walk")
      check((dx + dy * slope) / len >= 0.9 * walked, what .. ": on its way, never back or aside")
      nearest = math.min(nearest, math.sqrt(nx * nx + ny * ny))
      lx, ly = nx, ny
    end
    check(nearest < SCALE, ("slope %.2f: under the tower's middle, %.1f px off"):format(slope, nearest))
    -- Its place, 10 units to the left of the line it stands on.
    near(lx, (x - 10 * slope / len) * SCALE, "across from where it came: x")
    near(ly, (x * slope + 10 / len) * SCALE, "across from where it came: y")
  end
end)

-- The same report: a hawk drew up to 24 units from the enemy it bit, by
-- its id.
test("tokens: a summon alone draws 10 units aside whatever its id, and one called as another leaves takes its side", function()
  local Board, c, w = alliesAt({ 38, 38 }, 60, 0)
  local ent = w.ent
  ent.alive[2] = false
  for id = 501, 503 do
    -- The slot under the one that leaves, so that it is drawn first.
    local new, old = 2 + id % 2, 3 - id % 2
    ent.alive[old], ent.alive[new], ent.id[new] = false, true, id
    Board.render(w, 1)
    local _, x, y = spot(c, Board, w, new)
    near(x, 60 * REF / 200, id .. ": as far out as its place")
    near(y, -10 * REF / 200, id .. ": 10 units to the right of the line from the tower")
  end
end)

-- The same report: every pet jumped on the frame the run was lost.
test("tokens: the tower's fall moves no token", function()
  local Board, c, w = alliesAt({ 39, 38, 50 }, 5, 0)
  Board.render(w, 1)
  local at = {}
  for slot = 2, 4 do at[slot] = { spot(c, Board, w, slot) } end
  w.ent.alive[1] = false
  Board.render(w, 1)
  for slot = 2, 4 do
    local _, x, y = spot(c, Board, w, slot)
    near(x, at[slot][2], slot .. ": x")
    near(y, at[slot][3], slot .. ": y")
  end
end)

-- The same report, on the readings of a real run.
test("tokens: over a real Hunter run no pet draws far faster than it walks, at 60 and at 20 frames a second", function()
  for _, fps in ipairs({ 60, 20 }) do
    local c = T.client()
    local rns = c.start()
    c.slash("/kk")
    local Board, Driver = rns.Board, rns.Driver
    local w = Sim.newRun({ seed = 16838, keystone = 2, class = "HUNTER" })
    local pick, state = T.Balance.makePicker("greedy"), { r = 16839 }
    -- Each slot's id and place before the last step, and how far the
    -- render is from there to the present place.
    local from, alpha = {}, 1
    local capture, render = Board.capture, Board.render
    Board.capture = function(world)
      for i = 1, world.ent.count do from[i] = { world.ent.id[i], world.ent.x[i], world.ent.y[i] } end
      return capture(world)
    end
    Board.render = function(world, a)
      alpha = a
      return render(world, a)
    end
    Driver.setWorld(w)
    local ent, last, seen, bad = w.ent, {}, 0, nil
    for _ = 1, 60 * fps do
      for r in pairs(Driver.pauses) do Driver.unpause(r) end
      if w.draft.open == 1 then
        Sim.queueInput(w, "pick", pick(w, state))
        Sim.step(w)
        Sim.drainEvents(w, Board.onEvent)
      end
      c.frame(1 / fps)
      local scale = Board.frame:GetWidth() / (2 * w.arenaHalf)
      for i = 1, ent.count do
        local x, y = Board.tokenAt(ent.id[i])
        if x and ent.alive[i] and ent.role[i] == D.ROLE_PET then
          local px, py, f = ent.x[i], ent.y[i], from[i]
          if f and f[1] == ent.id[i] then
            px, py = f[2] + (px - f[2]) * alpha, f[3] + (py - f[3]) * alpha
          end
          px, py = px * scale, py * scale
          local l = last[ent.id[i]]
          if l then
            seen = seen + 1
            local walked = math.sqrt((px - l[1]) ^ 2 + (py - l[2]) ^ 2)
            local drawn = math.sqrt((x - l[3]) ^ 2 + (y - l[4]) ^ 2)
            if not bad and drawn > 2 * walked + 1 then
              bad = ("%.0f fps, %.2f s, pet %.0f: walked %.1f px, drawn %.1f px further"):format(fps, c.time, ent.id[i], walked, drawn)
            end
          end
          last[ent.id[i]] = { px, py, x, y }
        end
      end
    end
    check(seen > 60 * fps, ("%.0f pet frames seen"):format(seen))
    check(not bad, bad)
  end
end)

test("tokens: a pet on the tower's centre stands beside it, summons called there around it, and a steady frame costs no call", function()
  local Board, c, w = alliesAt({ 39, 38, 38, 38 }, 0, 0)
  Board.render(w, 1)
  local scale = REF / 200
  local at = {}
  for slot = 2, 5 do
    local s, x, y = spot(c, Board, w, slot)
    at[slot] = { x, y }
    near(math.sqrt(x * x + y * y), 8 * scale + s / 2, "slot " .. slot .. ": touching the tower")
  end
  check(at[2][1] > 0 and at[2][2] < 0, "the pet to the right, below the middle")
  for a = 3, 5 do
    for b = a + 1, 5 do
      check(math.abs(at[a][1] - at[b][1]) + math.abs(at[a][2] - at[b][2]) > 10, "summons " .. a .. " and " .. b .. " apart")
    end
  end
  Board.setTime(2)
  c.resetCalls()
  Board.render(w, 1)
  eq(c.calls.SetPoint + c.calls.SetSize + c.calls.SetTexture + c.calls.SetVertexColor
    + c.calls.SetPortraitTextureFromCreatureDisplayID, 0, "no call on a steady frame")
end)

test("tokens: a pet's hits and death draw on its token, and its missile leaves from there", function()
  local Board, c, w, bns = alliesAt({ 39 }, 5, 0)
  local ent = w.ent
  Board.render(w, 1)
  local _, px, py = spot(c, Board, w, 2)
  local shot
  local missiles = false
  bns.Bolts = { onEvent = function(kind, _, _, x, y) if kind == "shot" then shot = { x, y } end end,
    missiles = function() return missiles end, render = function() end }
  local function sparks()
    local n = 0
    local bx, by = Board.frame:GetCenter()
    for _, r in ipairs(c.regions) do
      if r.kind == "Texture" and not r.kkId and c.under(r, Board.frame) and r:IsVisible() and #r.points == 1
        and r.points[1].point == "CENTER" then
        local _, x, y = box(c, r)
        near(x, bx + px, "an effect on the token: x")
        near(y, by + py, "an effect on the token: y")
        n = n + 1
      end
    end
    return n
  end
  Board.onEvent("hit", 999, ent.id[2], ent.x[2], ent.y[2], 20)
  Board.onEvent("shot", ent.id[2], 999, ent.x[2], ent.y[2], 8001)
  Board.render(w, 1)
  eq(sparks(), 2, "the hit's spark and the shot's")
  missiles = true
  shot = nil
  Board.onEvent("shot", ent.id[2], 999, ent.x[2], ent.y[2], 8001)
  local scale = REF / (2 * w.arenaHalf)
  near(shot[1] * scale, px, "the missile's start: x")
  near(shot[2] * scale, py, "the missile's start: y")
  Board.render(w, 1)
  eq(sparks(), 2, "no spark under a missile")
  Board.onEvent("death", ent.id[2], 39, ent.x[2], ent.y[2])
  ent.alive[2] = false
  Board.render(w, 1)
  eq(sparks(), 3, "the death's disc")
end)

test("tokens: a health bar rests over a framed token's frame, and over a ring or a square as before", function()
  local Board, c = tokenBoard({ bars = true })
  local w = tokenWorld({ 60, 65, 50, 40 })
  local ent = w.ent
  ent.flags, ent.hp, ent.maxHp = {}, {}, {}
  for i = 1, ent.count do ent.flags[i], ent.hp[i], ent.maxHp[i] = i > 1 and D.FLAG_ELITE or 0, 100, 100 end
  Board.render(w, 1)
  -- The bottom of the bar over texture t.
  local function barOver(t)
    local _, tx = box(c, t)
    for _, r in ipairs(c.regions) do
      local p = r.points[1]
      if r.kind == "Texture" and r.layer == "OVERLAY" and r.sublevel == 0 and #r.points == 1 and p.point == "BOTTOMLEFT"
        and c.under(r, Board.frame) and r:IsVisible() then
        local l, b, bw = c.rect(r)
        if math.abs(l + bw / 2 - tx) < 1e-6 then return b end
      end
    end
  end
  local function top(r)
    local _, b, _, h = c.rect(r)
    return b + h
  end
  local square = texOf(c, Board, ent.id[5])
  local gap = barOver(square) - top(square)
  check(gap > 0, "a gap over a square")
  local regular = texOf(c, Board, ent.id[4])
  near(barOver(regular) - top(regular), gap, "over a regular token's ring")
  for slot = 2, 3 do
    local t = texOf(c, Board, ent.id[slot])
    local _, f = parts(c, t)
    check(top(f) > top(t), slot .. ": the frame rises over the ring")
    near(barOver(t) - top(f), gap, slot .. ": the bar over the frame")
  end
  -- The slots of the elite and the boss taken by a square and a regular
  -- token on the frame they leave: their bars sit as theirs.
  ent.id[2], ent.kind[2] = 950, 40
  ent.id[3], ent.kind[3] = 951, 50
  Board.render(w, 1)
  for slot = 2, 3 do
    local t = texOf(c, Board, ent.id[slot])
    near(barOver(t) - top(t), gap, slot .. ": the bar over the new look")
  end
end)
