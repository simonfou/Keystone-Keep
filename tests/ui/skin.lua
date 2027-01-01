-- UI/Skin.lua and Compat/Model.lua on the mock client: the creature
-- display each class's tower shows and when it changes, the camera a
-- bounding box gives, what a steady frame costs, and the 2D square that
-- comes back whenever the model cannot show. The client reports itself
-- as Classic Era, where no hero shows (tests/ui/hero.lua).

local T = ...
local Sim, ns = T.Sim, T.ns
local Buff = Sim.Buff
local test, eq, check = T.test, T.eq, T.check

local BEAR_BUFF, CAT, TREE, MOONKIN = 9454, 768, 439745, 24858
local FACTIONS = { Alliance = true, Horde = true }

-- Every overlay module Board may call, as no-ops, for the fakes below.
local function fakeModule(fns)
  local M = {}
  for _, name in ipairs({ "create", "reset", "onEvent", "noteHidden", "render", "entity", "finish" }) do
    M[name] = function() end
  end
  for name, fn in pairs(fns or {}) do M[name] = fn end
  return M
end

-- The board and the skin with the model wrapper on a mock client made
-- with opts, reading the real content; extra holds modules set in ns
-- before the board is made, before(c) runs before any file loads, and
-- more lists files loaded after the board and the skin.
local function skinned(opts, extra, before, more)
  local c = T.client(opts)
  if before then before(c) end
  local bns = { Content = ns.Content, Sim = Sim }
  for k, v in pairs(extra or {}) do bns[k] = v end
  for _, rel in ipairs({ "Compat/Client.lua", "Compat/Api.lua", "Compat/Model.lua", "Locales/enUS.lua",
    "UI/Board.lua", "UI/Impacts.lua", "UI/Hero.lua", "UI/Skin.lua" }) do
    c.load(rel, bns)
  end
  for _, rel in ipairs(more or {}) do c.load(rel, bns) end
  local board = bns.Board.create(c.UIParent)
  board:SetSize(500, 500)
  board:SetPoint("CENTER", c.UIParent, "CENTER", 0, 0)
  bns.Board.setTime(1)
  return bns, c
end

-- The model scenes made on c.
local function scenes(c)
  local out = {}
  for _, f in ipairs(c.frames) do
    if f.kind == "ModelScene" then out[#out + 1] = f end
  end
  return out
end

-- Runs fn on each ModelScene c makes, and on each actor it makes.
local function onScenes(c, fn)
  local create = c.env.CreateFrame
  c.env.CreateFrame = function(kind, ...)
    local f = create(kind, ...)
    if kind == "ModelScene" then fn(f) end
    return f
  end
end

local function onActors(c, fn)
  onScenes(c, function(scene)
    local createActor = scene.CreateActor
    scene.CreateActor = function(self)
      local a = createActor(self)
      fn(a)
      return a
    end
  end)
end

-- The content with skins in place of the real ones.
local function withSkins(skins)
  return setmetatable({ skins = skins }, { __index = ns.Content })
end

local function theScene(c)
  local list = scenes(c)
  eq(#list, 1, "one model scene")
  return list[1], list[1].actors[1]
end

-- A run of class a few ticks in.
local function run(class, seed)
  local w = Sim.newRun({ seed = seed or 3, keystone = 1, class = class })
  for _ = 1, 3 do Sim.step(w) end
  return w
end

local function render(bns, w, n)
  for _ = 1, n or 1 do bns.Board.render(w, 1) end
end

local function step(w, n)
  for _ = 1, n or 1 do Sim.step(w) end
end

-- The display the actor was last asked for, and whether the skin shows.
local function showing(bns, c)
  local list = scenes(c)
  local a = list[1] and list[1].actors[1]
  return a and a.display, bns.Skin.shown()
end

-- The class's content and whether it owns buff or card id.
local function owns(content, field, id)
  for _, e in ipairs(content[field] or {}) do
    if e.id == id then return true end
  end
  return false
end

-- Whether the class's content has ward id holding an element slot.
local function slotWard(content, id)
  for _, e in ipairs(content.wards or {}) do
    if e.id == id then return (e.elem or 0) > 0 end
  end
  return false
end

local function isDisplay(d) return type(d) == "number" and d > 0 and d == math.floor(d) end
local function isId(v) return type(v) == "number" and v > 0 and v == math.floor(v) end
local function isAnim(v) return type(v) == "number" and v >= 0 and v == math.floor(v) end

-- What is wrong with a class's hero entry, or nil.
local function heroProblem(hero, slots, tier1)
  local known = {}
  for _, slot in ipairs(slots) do known[slot] = true end
  if type(hero) ~= "table" then return "no hero" end
  for slot, id in pairs(hero.start or {}) do
    if not known[slot] then return "start: an unknown slot " .. tostring(slot) end
    if not isId(id) then return "start " .. slot .. ": not an item id" end
  end
  for _, slot in ipairs({ "chest", "legs", "feet", "hands" }) do
    if not (hero.start and hero.start[slot]) then return "start: no " .. slot end
  end
  for _, slot in ipairs({ "head", "shoulder" }) do
    if hero.start and hero.start[slot] then return "start: a " .. slot .. " piece" end
  end
  local n = 0
  for slot, id in pairs(hero.set or {}) do
    n = n + 1
    if not known[slot] then return "set: an unknown slot " .. tostring(slot) end
    if not isId(id) then return "set " .. slot .. ": not an item id" end
    if hero.start and hero.start[slot] == id then return "set " .. slot .. ": the starting piece" end
  end
  if n ~= #slots then return "set: " .. n .. " pieces" end
  local tier1Slots, m = {}, 0
  for _, slot in ipairs(tier1) do tier1Slots[slot] = true end
  for slot, id in pairs(hero.tier1 or {}) do
    m = m + 1
    if not tier1Slots[slot] then return "tier1: a slot no keystone earns, " .. tostring(slot) end
    if not isId(id) then return "tier1 " .. slot .. ": not an item id" end
    if hero.set[slot] == id then return "tier1 " .. slot .. ": the set's piece" end
  end
  if m ~= #tier1 then return "tier1: " .. m .. " pieces" end
  for _, look in ipairs({ "plain", "prestige" }) do
    local w = hero[look]
    if type(w) ~= "table" or not isId(w.main) then return look .. ": no main hand" end
    if w.off ~= nil and not isId(w.off) then return look .. ": an off hand that is no item id" end
    for k in pairs(w) do
      if k ~= "main" and k ~= "off" then return look .. ": an unknown hand " .. tostring(k) end
    end
  end
  if (hero.plain.off == nil) ~= (hero.prestige.off == nil) then return "an off hand in one look only" end
  if hero.plain.main == hero.prestige.main then return "the same weapon at 9" end
  if hero.attack ~= nil and not isAnim(hero.attack) then return "attack: not an animation id" end
  if hero.cast ~= nil and not isAnim(hero.cast) then return "cast: not an animation id" end
  if hero.zoom ~= nil and not (type(hero.zoom) == "number" and hero.zoom > 0) then return "zoom: not above 0" end
  return nil
end

test("skin: every skin is keyed by a class, each state names a buff, a card or a slot ward its class owns, and each hero a whole outfit and a whole tier 1", function()
  local Skin = skinned().Skin
  local slots, tier1 = Skin.SLOTS, Skin.TIER1_SLOTS
  local classes = {}
  for _, class in ipairs(ns.Content.classes) do classes[class] = true end
  local n = 0
  for class, skin in pairs(ns.Content.skins) do
    n = n + 1
    check(classes[class], class .. ": a class")
    local content = ns.Content.sets[class]
    check(content, class .. ": has content")
    check(skin.display == nil or isDisplay(skin.display), class .. ": a display id")
    check(skin.zoom == nil or (type(skin.zoom) == "number" and skin.zoom > 0), class .. ": a zoom above 0")
    for faction, d in pairs(skin.faction or {}) do
      check(FACTIONS[faction] and isDisplay(d), class .. ": a faction's display")
    end
    for race, d in pairs(skin.race or {}) do check(type(race) == "string" and isDisplay(d), class .. ": a race's display") end
    for i, s in ipairs(skin.states or {}) do
      local what = class .. " state " .. i
      eq((s.buff ~= nil and 1 or 0) + (s.card ~= nil and 1 or 0) + (s.ward ~= nil and 1 or 0), 1,
        what .. ": one of a buff, a card or a ward")
      if s.buff then check(owns(content, "buffs", s.buff), what .. ": its class's buff " .. s.buff) end
      if s.card then check(owns(content, "cards", s.card), what .. ": its class's card " .. s.card) end
      if s.ward then check(slotWard(content, s.ward), what .. ": its class's slot ward " .. s.ward) end
      check(isDisplay(s.display), what .. ": a display id")
      for race, d in pairs(s.race or {}) do check(type(race) == "string" and isDisplay(d), what .. ": a race's display") end
      check(s.zoom == nil or (type(s.zoom) == "number" and s.zoom > 0), what .. ": a zoom above 0")
    end
    check(skin.display or skin.states, class .. ": a display or states")
    local problem = heroProblem(skin.hero, slots, tier1)
    check(problem == nil, class .. ": its hero, " .. tostring(problem))
  end
  eq(n, #ns.Content.classes, "every class has a skin")
  for _, class in ipairs(ns.Content.classes) do
    check(ns.Content.skins[class], class .. ": has a skin")
  end
  check(isDisplay(ns.Content.skins.HUNTER.display), "the Hunter: a display of its own, for any beast or none")
  check(ns.Content.skins.HUNTER.states == nil, "the Hunter: no beast states, its hero shows")
end)

test("skin: each class's displays, faction and race ones included", function()
  local CLOTH = { wrist = 3588, waist = 3587, feet = 2438, hands = 2440, legs = 2437, chest = 2435 }
  local LEATHER = { wrist = 2474, waist = 2471, feet = 2473, hands = 2475, legs = 2472, chest = 2470 }
  local MAIL = { wrist = 2427, waist = 2424, feet = 2426, hands = 2428, legs = 2425, chest = 2423 }
  local PLATE = { wrist = 8090, waist = 8088, feet = 8089, hands = 8091, legs = 8093, chest = 8094 }
  eq(T.fp(ns.Content.skins), T.fp({
    WARRIOR = { display = 14541, faction = { Horde = 14542 }, hero = { start = PLATE,
      set = { wrist = 16735, waist = 16736, feet = 16734, hands = 16737, legs = 16732, shoulder = 16733,
        chest = 16730, head = 16731 },
      tier1 = { feet = 280900, hands = 280899, legs = 280901, shoulder = 280903, chest = 280902, head = 280904 },
      plain = { main = 2529 }, prestige = { main = 12592 }, cast = 18 } },
    PALADIN = { display = 14584, hero = { start = PLATE,
      set = { wrist = 16722, waist = 16723, feet = 16725, hands = 16724, legs = 16728, shoulder = 16729,
        chest = 16726, head = 16727 },
      tier1 = { feet = 280926, hands = 280925, legs = 280927, shoulder = 280929, chest = 280928, head = 280930 },
      plain = { main = 2533 }, prestige = { main = 22333 }, attack = 18, cast = 53 } },
    HUNTER = { display = 165, hero = { start = MAIL,
      set = { wrist = 16681, waist = 16680, feet = 16675, hands = 16676, legs = 16678, shoulder = 16679,
        chest = 16674, head = 16677 },
      tier1 = { feet = 280894, hands = 280893, legs = 280895, shoulder = 280897, chest = 280896, head = 280898 },
      plain = { main = 3027 }, prestige = { main = 18680 }, cast = 46 } },
    ROGUE = { display = 5908, faction = { Horde = 2684 }, hero = { start = LEATHER,
      set = { wrist = 16710, waist = 16713, feet = 16711, hands = 16712, legs = 16709, shoulder = 16708,
        chest = 16721, head = 16707 },
      tier1 = { feet = 280878, hands = 280875, legs = 280872, shoulder = 280876, chest = 280879, head = 280877 },
      plain = { main = 2534, off = 2526 }, prestige = { main = 12590, off = 13368 }, cast = 17 } },
    PRIEST = { display = 16031, hero = { start = CLOTH,
      set = { wrist = 16697, waist = 16696, feet = 16691, hands = 16692, legs = 16694, shoulder = 16695,
        chest = 16690, head = 16693 },
      tier1 = { feet = 280914, hands = 280913, legs = 280915, shoulder = 280917, chest = 280912, head = 280918 },
      plain = { main = 2535 }, prestige = { main = 22394 }, cast = 53 } },
    SHAMAN = { display = 4588, hero = { start = MAIL,
      set = { wrist = 16671, waist = 16673, feet = 16670, hands = 16672, legs = 16668, shoulder = 16669,
        chest = 16666, head = 16667 },
      tier1 = { feet = 280945, hands = 280949, legs = 280947, shoulder = 280944, chest = 280950, head = 280951 },
      plain = { main = 2535 }, prestige = { main = 20556 }, attack = 18, cast = 53 } },
    MAGE = { display = 525, hero = { start = CLOTH,
      set = { wrist = 16683, waist = 16685, feet = 16682, hands = 16684, legs = 16687, shoulder = 16689,
        chest = 16688, head = 16686 },
      tier1 = { feet = 280452, hands = 280451, legs = 280453, shoulder = 280454, chest = 280450, head = 280455 },
      plain = { main = 2535 }, prestige = { main = 13161 }, cast = 53 } },
    WARLOCK = { display = 14554, hero = { start = CLOTH,
      set = { wrist = 16703, waist = 16702, feet = 16704, hands = 16705, legs = 16699, shoulder = 16701,
        chest = 16700, head = 16698 },
      tier1 = { feet = 280889, hands = 280888, legs = 280886, shoulder = 280882, chest = 280883, head = 280887 },
      plain = { main = 2527 }, prestige = { main = 20536 }, cast = 53 } },
    DRUID = {
      attack = 16, cast = 53,
      states = {
        { buff = BEAR_BUFF, display = 2281, race = { Tauren = 2289 } },
        { card = CAT, display = 892, race = { Tauren = 8571 } },
        { card = TREE, display = 864 },
        { card = MOONKIN, display = 15374, race = { Tauren = 15375 } },
      },
      hero = { start = LEATHER,
        set = { wrist = 16714, waist = 16716, feet = 16715, hands = 16717, legs = 16719, shoulder = 16718,
          chest = 16706, head = 16720 },
        tier1 = { feet = 280967, hands = 280965, legs = 280971, shoulder = 280976, chest = 280974, head = 280977 },
        plain = { main = 2527 }, prestige = { main = 22458 }, attack = 18, cast = 53 },
    },
  }), "the skins")
end)

test("skin: the Druid's form picks the model: Cat, Bear while it lasts, Cat again; Moonkin and Tree", function()
  local bns, c = skinned()
  local w = run("DRUID")
  render(bns, w, 2)
  eq(#scenes(c), 0, "no form, no model: no scene made")
  check(not bns.Skin.shown(), "the square while no form is owned")
  T.own(w, CAT)
  step(w)
  render(bns, w, 2)
  local display, shown = showing(bns, c)
  eq(display, 892, "Cat Form")
  check(shown, "the model shows")
  Buff.apply(w, w.spec.buffIndex[BEAR_BUFF])
  step(w)
  render(bns, w, 2)
  eq(showing(bns, c), 2281, "Bear Form while the buff is up")
  check(bns.Skin.shown(), "and shows")
  local guard = 0
  while Buff.left(w, w.spec.buffIndex[BEAR_BUFF]) > 0 do
    guard = guard + 1
    check(guard < 200, "the Bear buff ends")
    step(w)
    render(bns, w)
  end
  render(bns, w)
  eq(showing(bns, c), 892, "Cat Form again once Bear ends")
  check(bns.Skin.shown(), "and shows")
  eq(#theScene(c).actors, 1, "one actor, reused")

  for card, want in pairs({ [MOONKIN] = 15374, [TREE] = 864 }) do
    local b2, c2 = skinned()
    local w2 = run("DRUID")
    T.own(w2, card)
    step(w2)
    render(b2, w2)
    eq(showing(b2, c2), want, "card " .. card)
  end
end)

test("skin: a Tauren Druid gets the Tauren Cat and Bear", function()
  local bns, c = skinned()
  c.race = "Tauren"
  local w = run("DRUID")
  T.own(w, CAT)
  step(w)
  render(bns, w, 2)
  local display, shown = showing(bns, c)
  eq(display, 8571, "the Tauren Cat")
  check(shown, "shows")
  Buff.apply(w, w.spec.buffIndex[BEAR_BUFF])
  step(w)
  render(bns, w, 2)
  eq(showing(bns, c), 2289, "the Tauren Bear")
end)

test("skin: the Warrior's banner follows the player's faction, Alliance without one", function()
  for _, case in ipairs({ { "Horde", 14542 }, { "Alliance", 14541 }, { false, 14541 } }) do
    local bns, c = skinned()
    c.faction = case[1] or nil
    render(bns, run("WARRIOR"))
    eq(showing(bns, c), case[2], tostring(case[1]))
  end
end)

test("skin: the Rogue's model follows the player's faction, Alliance without one; the Mage's water elemental", function()
  for _, case in ipairs({ { "Horde", 2684 }, { "Alliance", 5908 }, { false, 5908 } }) do
    local bns, c = skinned()
    c.faction = case[1] or nil
    render(bns, run("ROGUE"), 2)
    eq(showing(bns, c), case[2], tostring(case[1]))
    check(bns.Skin.shown(), tostring(case[1]) .. ": shows")
  end
  local bns, c = skinned()
  render(bns, run("MAGE"), 2)
  eq(showing(bns, c), 525, "the Water Elemental")
  check(bns.Skin.shown() and bns.Skin.state() == nil, "shows, in no state")
end)

test("skin: the camera holds the box's sphere: the Earth totem at d 5.22, from (-4.90, 0, 1.79)", function()
  local bns = skinned()
  local Model = bns.Model
  local box = { -0.89700078964, -0.85283696651, -0.23764196038, 0.92208856344, 0.96625226736, 1.46582758427 }
  local x, y, z, d = Model.camera(box, 1, 0.35)
  eq(("%.2f %.2f %.2f %.2f"):format(d, x, y, z), "5.22 -4.90 0.00 1.79", "d and the camera")
  local _, _, _, d2 = Model.camera(box, 0.5, 0.35)
  eq(("%.2f"):format(d2), "2.61", "half the zoom, half the distance")
end)

test("skin: a box of six numbers and one of two vectors frame alike", function()
  local placed = {}
  for _, form in ipairs({ "numbers", "vectors", "fields" }) do
    local bns, c = skinned()
    c.boxForm = form
    render(bns, run("SHAMAN"), 2)
    eq(showing(bns, c), 4588, form .. ": the Earth totem")
    check(bns.Skin.shown(), form .. ": shows")
    local scene, actor = theScene(c)
    local pos = scene.last.SetCameraPosition
    placed[#placed + 1] = ("%.4f %.4f %.4f"):format(pos[1], pos[2], pos[3])
    eq(("%.4f %.4f %.4f"):format(unpack(scene.last.SetCameraOrientationByYawPitchRoll)), "0.0000 0.3500 0.0000",
      form .. ": looking down")
    eq(scene.last.SetCameraFieldOfView[1], 0.6, form .. ": the field of view")
    eq(scene.last.SetCameraNearClip[1], 0.1, form .. ": the near clip")
    eq(scene.last.SetCameraFarClip[1], 500, form .. ": the far clip")
    eq(scene.last.SetLightType[1], 0, form .. ": a directional light")
    eq(("%.4f %.4f %.4f"):format(unpack(scene.last.SetLightDirection)), "0.9394 0.0000 -0.3429",
      form .. ": along the camera's view")
    eq(table.concat(scene.last.SetLightAmbientColor, ","), "0.7,0.7,0.7", form .. ": ambient")
    eq(table.concat(scene.last.SetLightDiffuseColor, ","), "0.8,0.8,0.8", form .. ": diffuse")
    eq(tostring(actor.last.SetUseCenterForOrigin[1]) .. tostring(actor.last.SetUseCenterForOrigin[3]), "truetrue",
      form .. ": centred")
    eq(("%.4f"):format(actor.last.SetYaw[1]), ("%.4f"):format(math.pi - 0.5), form .. ": turned to the camera")
  end
  eq(placed[1], "-4.9039 0.0000 1.7901", "the camera of six numbers")
  eq(placed[2], placed[1], "two vectors with GetXYZ")
  eq(placed[3], placed[1], "two vectors with fields")
end)

test("skin: a skin's zoom, or a state's, scales the camera's distance", function()
  -- The camera's distance from the model at the origin.
  local function distance(content, class, card)
    local bns, c = skinned(nil, { Content = content })
    local w = run(class)
    if card then
      T.own(w, card)
      step(w)
    end
    render(bns, w, 2)
    check(bns.Skin.shown(), class .. ": shows")
    local p = theScene(c).last.SetCameraPosition
    return ("%.4f"):format(math.sqrt(p[1] * p[1] + p[2] * p[2] + p[3] * p[3]))
  end
  local function half(d) return ("%.4f"):format(tonumber(d) / 2) end
  local totem = distance(ns.Content, "SHAMAN")
  eq(totem, "5.2204", "the Earth totem at zoom 1")
  eq(distance(withSkins({ SHAMAN = { display = 4588, zoom = 0.5 } }), "SHAMAN"), half(totem), "a skin's zoom")
  local cat = distance(ns.Content, "DRUID", CAT)
  eq(distance(withSkins({ DRUID = { states = { { card = CAT, display = 892, zoom = 0.5 } } } }), "DRUID", CAT),
    half(cat), "a state's zoom")
  eq(distance(withSkins({ DRUID = { zoom = 0.5, states = { { card = CAT, display = 892 } } } }), "DRUID", CAT),
    half(cat), "a state with none takes its skin's")
  eq(distance(withSkins({ DRUID = { zoom = 2, states = { { card = CAT, display = 892, zoom = 0.5 } } } }), "DRUID",
    CAT), half(cat), "a state's own wins over its skin's")
end)

test("skin: the scene sits between the board's enemies and its canvas, never takes the mouse, and stands on the tower", function()
  local bns, c = skinned()
  local w = run("SHAMAN")
  render(bns, w, 2)
  local scene = theScene(c)
  local board = bns.Board.frame
  local canvas, low = board.children[2], board.children[3]
  check(canvas and canvas.kind == "Frame", "the canvas")
  check(low and low.kind == "Frame", "the enemies' frame")
  eq(scene.parent, board, "a child of the board")
  eq(low:GetFrameLevel(), board:GetFrameLevel() + 1, "the enemies' frame above the board")
  eq(scene:GetFrameLevel(), board:GetFrameLevel() + 2, "the scene above the enemies")
  eq(canvas:GetFrameLevel(), board:GetFrameLevel() + 3, "the canvas above the scene")
  check(scene.mouse == nil, "the scene never takes the mouse")
  -- An in-game review found the tower's model too small on a 28-unit
  -- scene: the scene is 1.5 times that, its bottom edge kept 10 units
  -- under the tower's centre, where the model stood on the tower.
  local scale = 500 / (2 * w.arenaHalf)
  eq(scene.w, 42 * 256 * scale, "42 arena units wide")
  eq(scene.h, 42 * 256 * scale, "and high")
  local point, rel, relPoint, x, y = scene:GetPoint(1)
  check(point == "CENTER" and rel == board and relPoint == "CENTER", "centred on the board")
  eq(x, w.ent.x[w.towerSlot] * scale, "on the tower")
  eq(y, (w.ent.y[w.towerSlot] + 11 * 256) * scale, "raised 11 units, its bottom edge 10 under the tower's centre")
  local sizes = 0
  local setSize = scene.SetSize
  scene.SetSize = function(...) sizes = sizes + 1 return setSize(...) end
  render(bns, w, 5)
  eq(sizes, 0, "not re-anchored while the scale holds")
  board:SetSize(400, 400)
  render(bns, w, 5)
  eq(sizes, 1, "re-anchored once on a new scale")
  eq(scene.w, 42 * 256 * 400 / (2 * w.arenaHalf), "to the new scale")
end)

-- The animations the scene's actors were asked for, in order.
local function anims(actor)
  local out = {}
  for _, e in ipairs(actor.log) do
    if e[1] == "SetAnimation" then out[#out + 1] = tostring(e[2]) end
  end
  return table.concat(out, " ")
end

-- The gestures the actor was asked for, in order: each SetAnimation's
-- animation, the speed passed (1 without one) and the clock then.
local function gestures(actor)
  local out = {}
  for _, e in ipairs(actor.log) do
    if e[1] == "SetAnimation" then out[#out + 1] = { anim = e[2], speed = e[4] or 1, at = e.at } end
  end
  return out
end

-- The speed the skin gives a gesture after a gap between two shots (nil:
-- no shot before), from its constants.
local function speedFor(Skin, gap)
  if not Skin.SCALE_SPEED or not gap then return 1 end
  local room = gap * (1 - Skin.SPEED_MARGIN)
  local speed = room > 0 and Skin.GESTURE_SECONDS / room or Skin.SPEED_MAX
  return math.max(1, math.min(Skin.SPEED_MAX, speed))
end

-- A Cat Druid's board on a mock whose actors stamp each SetAnimation
-- with the clock (e.at), driver paused while paused[1] is true; before(c)
-- runs before any file loads.
local function catBoard(before)
  local paused = { false }
  local driver = { isPaused = function() return paused[1] end }
  local bns, c = skinned(nil, { Driver = driver }, function(c0)
    onActors(c0, function(a)
      local set = a.SetAnimation
      rawset(a, "SetAnimation", function(self, ...)
        set(self, ...)
        self.log[#self.log].at = c0.time
      end)
    end)
    if before then before(c0) end
  end)
  local w = run("DRUID")
  T.own(w, CAT)
  step(w)
  render(bns, w, 2)
  check(bns.Skin.shown(), "the Cat shows")
  local _, actor = theScene(c)
  return bns, c, w, actor, paused
end

local CLAW, WRATH, SWIPE, KEEP_BEAR, MOONFIRE = 9041, 9001, 9043, 9045, 9002
-- Triggered, then two that spend points, then Berserk's own strike.
local THORNS, STARFIRE, BITE, BERSERK = 9065, 9022, 9042, 9012

test("skin: the Druid's model plays an attack for a melee shot and a cast for any other, then stands", function()
  local bns, c, w, actor, paused = catBoard()
  local Skin = bns.Skin
  local G, H = Skin.GESTURE_SECONDS, Skin.HOLD_SECONDS
  local tower = w.ent.id[w.towerSlot]
  local Board = bns.Board
  eq(anims(actor), "", "no animation before a shot")
  c.time = c.time + 1
  Board.onEvent("shot", tower, nil, nil, nil, CLAW)
  render(bns, w)
  eq(anims(actor), "16", "Claw: the attack")
  render(bns, w, 3)
  eq(anims(actor), "16", "once per shot")
  c.time = c.time + 0.2
  Board.onEvent("shot", tower, nil, nil, nil, WRATH)
  render(bns, w)
  eq(anims(actor), "16", "a shot before the gesture had its time starts nothing")
  c.time = c.time + G - 0.2
  Board.onEvent("shot", tower, nil, nil, nil, CLAW)
  Board.onEvent("shot", 999999, nil, nil, nil, CLAW)
  Board.onEvent("shot", tower, nil, nil, nil, WRATH)
  Board.onEvent("hit", 999999, tower, nil, nil, 2)
  render(bns, w)
  eq(anims(actor), "16 53", "the gesture had its time: the tower's latest of two equal cooldowns, Wrath, a cast")
  c.time = c.time + 1
  Board.onEvent("area", tower, SWIPE, nil, nil, nil)
  render(bns, w)
  eq(anims(actor), "16 53 16", "Swipe's area: the attack")
  local speed = speedFor(Skin, 1)
  eq(gestures(actor)[3].speed, speed, "a second apart: its speed")
  c.time = c.time + 0.5
  Board.onEvent("shot", 999999, nil, nil, nil, WRATH)
  render(bns, w)
  eq(anims(actor), "16 53 16", "another entity's shot starts nothing")
  c.time = c.time + (G + H) / speed - 0.5 - 0.01
  render(bns, w)
  eq(anims(actor), "16 53 16", "still holding just before the gesture and its hold had their time")
  c.time = c.time + 0.02
  render(bns, w, 3)
  eq(anims(actor), "16 53 16 0", "stands again once they had it, once")

  -- A buff the tower fires is no strike and no cast: nothing starts, and
  -- a strike fired before it on the same frame still plays.
  c.time = c.time + 1
  Board.onEvent("shot", tower, nil, nil, nil, KEEP_BEAR)
  render(bns, w)
  eq(anims(actor), "16 53 16 0", "a buff starts nothing")
  Board.onEvent("shot", tower, nil, nil, nil, CLAW)
  Board.onEvent("shot", tower, nil, nil, nil, KEEP_BEAR)
  render(bns, w)
  eq(anims(actor), "16 53 16 0 16", "the strike before the buff plays")
  c.time = c.time + (G + H) + 0.01
  render(bns, w)
  eq(anims(actor), "16 53 16 0 16 0", "and stands again")

  -- Paused, nothing starts; a class without animations never asks.
  paused[1] = true
  c.time = c.time + 1
  Board.onEvent("shot", tower, nil, nil, nil, WRATH)
  render(bns, w)
  eq(anims(actor), "16 53 16 0 16 0", "paused: no animation")
  local b2, c2 = skinned()
  local w2 = run("PALADIN")
  render(b2, w2, 2)
  check(b2.Skin.shown(), "the Paladin's charger shows")
  local _, a2 = theScene(c2)
  c2.time = c2.time + 1
  b2.Board.onEvent("shot", w2.ent.id[w2.towerSlot], nil, nil, nil, w2.spec.abilities[1].id)
  render(b2, w2)
  eq(anims(a2), "", "no skin animation: none asked")

  -- An actor without SetAnimation keeps its model and raises nothing.
  local b3, c3 = skinned(nil, nil, function(c0) onActors(c0, function(a) rawset(a, "SetAnimation", false) end) end)
  local w3 = run("DRUID")
  T.own(w3, CAT)
  step(w3)
  render(b3, w3, 2)
  c3.time = c3.time + 1
  b3.Board.onEvent("shot", w3.ent.id[w3.towerSlot], nil, nil, nil, CLAW)
  render(b3, w3)
  c3.time = c3.time + 0.3
  b3.Board.onEvent("shot", w3.ent.id[w3.towerSlot], nil, nil, nil, CLAW)
  render(b3, w3)
  check(b3.Skin.shown(), "no SetAnimation: the model still shows")
end)

test("skin: of a render's shots the rarest ability gestures: an ultimate, then a long cooldown, then one no timer paces", function()
  local bns, c, w, actor = catBoard()
  local tower = w.ent.id[w.towerSlot]
  local spec = w.spec
  local function cd(id) return spec.abilities[spec.abilityIndex[id]].cd end
  check(cd(MOONFIRE) > cd(CLAW) and cd(CLAW) == cd(WRATH), "Moonfire's cooldown the longest, Claw's and Wrath's equal")
  check(cd(THORNS) == 1 and cd(STARFIRE) == 1 and cd(BITE) == cd(CLAW), "no cooldown tells how rare the others are")
  local cases = {
    { { MOONFIRE, CLAW }, 53, "Moonfire before Claw: Moonfire's cast" },
    { { CLAW, MOONFIRE }, 53, "Claw before Moonfire: Moonfire's cast" },
    { { CLAW, MOONFIRE, CLAW, CLAW }, 53, "Moonfire amid Claws: its cast" },
    { { SWIPE, WRATH }, 16, "Swipe's longer cooldown over Wrath: the attack" },
    { { CLAW, WRATH }, 53, "a tie: the latest, Wrath" },
    { { WRATH, CLAW }, 16, "a tie: the latest, Claw" },
    { { MOONFIRE, KEEP_BEAR }, 53, "a buff after it changes nothing" },
    { { THORNS, CLAW }, 53, "a triggered ability before the base attack: its cast" },
    { { CLAW, THORNS }, 53, "a triggered ability after the base attack: its cast" },
    { { STARFIRE, CLAW }, 53, "one that spends points before the base attack: its cast" },
    { { BITE, WRATH }, 16, "one that spends points over an equal cooldown: its attack" },
    { { THORNS, MOONFIRE, CLAW }, 53, "a long cooldown stays rarer than both" },
    { { BITE, THORNS }, 16, "two that no timer paces: the longer cooldown's attack" },
    { { BERSERK, MOONFIRE }, 16, "an ultimate before the longest cooldown: its attack" },
    { { MOONFIRE, BERSERK, THORNS }, 16, "an ultimate amid the others: its attack" },
  }
  for _, case in ipairs(cases) do
    c.time = c.time + 5
    render(bns, w)
    local before = #gestures(actor)
    for _, id in ipairs(case[1]) do bns.Board.onEvent("shot", tower, nil, nil, nil, id) end
    render(bns, w)
    local g = gestures(actor)
    eq(#g, before + 1, case[3] .. ": one gesture")
    eq(g[#g].anim, case[2], case[3])
  end
end)

test("skin: a crowd's shots never hide the rarest one, fired last", function()
  local bns, c, w, actor = catBoard()
  local tower = w.ent.id[w.towerSlot]
  c.time = c.time + 5
  for _ = 1, 40 do bns.Board.onEvent("shot", tower, nil, nil, nil, CLAW) end
  bns.Board.onEvent("shot", tower, nil, nil, nil, MOONFIRE)
  render(bns, w)
  eq(anims(actor), "53", "Moonfire's cast after forty Claws")
end)

test("skin: a gesture is never restarted before its time, over shots at every rhythm, and never left held", function()
  for _, gap in ipairs({ 0.1, 0.25, 0.4, 0.55, 0.7, 0.85, 1.0, 1.3, 2.0 }) do
    local what = "a shot every " .. gap .. " s"
    local bns, c, w, actor = catBoard()
    local Skin = bns.Skin
    local G, H, MAX = Skin.GESTURE_SECONDS, Skin.HOLD_SECONDS, Skin.SPEED_MAX
    local tower = w.ent.id[w.towerSlot]
    local start = c.time
    local frame = 1 / 60
    -- Shots on a rhythm a frame's worth uneven, for 12 s; renders at 60
    -- per second, 2 s more after the last shot.
    local shots, k, nextShot = 0, 0, start
    while c.time < start + 14 do
      c.time = c.time + frame
      if c.time < start + 12 and c.time >= nextShot then
        bns.Board.onEvent("shot", tower, nil, nil, nil, CLAW)
        shots = shots + 1
        k = k + 1
        nextShot = start + k * gap + ((k % 3) - 1) * 0.012
      end
      render(bns, w)
    end
    local g = gestures(actor)
    local last
    local starts = 0
    for i, e in ipairs(g) do
      if e.anim ~= 0 then
        starts = starts + 1
        check(e.speed >= 1 and e.speed <= MAX + 1e-9, what .. ": a speed of " .. e.speed .. " within 1 to " .. MAX)
        if not Skin.SCALE_SPEED then eq(e.speed, 1, what .. ": without scaling, speed 1") end
        if last then
          check(e.at - last.at >= G / last.speed - 1e-9,
            ("%s: a gesture at %.3f restarted %.3f s after one at speed %.3f"):format(what, e.at - start,
            e.at - last.at, last.speed))
          -- A gap long enough for the gesture and its hold saw a stand.
          if e.at - last.at > (G + H) / last.speed + frame + 1e-9 then
            eq(g[i - 1].anim, 0, what .. ": stood between gestures " .. (e.at - last.at) .. " s apart")
          end
        end
        last = e
      end
    end
    eq(g[#g].anim, 0, what .. ": standing at the end")
    check(g[#g].at - last.at <= (G + H) / last.speed + frame + 1e-9, what .. ": stood once the last had its time")
    -- The rhythm followed: every shot gestures when the fastest speed
    -- fits a gesture in the gap, else one every few shots. The first
    -- gesture has no gap to go by and plays at speed 1: the second shot
    -- may land within it. Without scaling every gesture plays at speed 1.
    local top = Skin.SCALE_SPEED and MAX or 1
    if gap * (1 - Skin.SPEED_MARGIN) >= G / top + 0.03 then
      check(starts >= shots - 1 and starts <= shots, what .. ": " .. starts .. " gestures for " .. shots .. " shots")
      if gap >= G + 0.05 then eq(starts, shots, what .. ": every shot gestured") end
    else
      local each = math.ceil((G / top) / gap - 1e-9) + 1
      check(starts >= math.floor(shots / each), what .. ": " .. starts .. " gestures for " .. shots .. " shots")
    end
  end
end, nil, 0.6)

test("skin: a gesture's speed follows the gap between the tower's last two shots, within its range", function()
  local bns, c, w, actor = catBoard()
  local Skin = bns.Skin
  local tower = w.ent.id[w.towerSlot]
  local function fire(dt)
    c.time = c.time + dt
    bns.Board.onEvent("shot", tower, nil, nil, nil, WRATH)
    render(bns, w)
  end
  fire(1)
  local function lastCall()
    local e = actor.log[#actor.log]
    return e[1] == "SetAnimation" and e or nil
  end
  local e = lastCall()
  eq(e[2] .. " " .. tostring(e[4]), "53 nil", "the first shot: speed 1, the plain call")
  eq(select("#", unpack(e)), 2, "one argument")
  if not Skin.SCALE_SPEED then
    -- Without scaling every call is the plain one, and no gesture starts
    -- before the last had its whole length.
    for _ = 1, 12 do fire(0.4) end
    for _, x in ipairs(actor.log) do
      if x[1] == "SetAnimation" then eq(select("#", unpack(x)), 2, "without scaling: one argument") end
    end
    local starts, last = 0, nil
    for _, x in ipairs(gestures(actor)) do
      if x.anim ~= 0 then
        if last then check(x.at - last >= Skin.GESTURE_SECONDS - 1e-9, "without scaling: restarted early") end
        starts, last = starts + 1, x.at
      end
    end
    check(starts >= 4, "without scaling: gestures still play, " .. starts)
    return
  end
  local n0 = #gestures(actor)
  fire(0.8)
  eq(#gestures(actor), n0, "0.8 s after a gesture at speed 1: none starts")
  fire(0.8)
  e = lastCall()
  eq(e[4], speedFor(Skin, 0.8), "0.8 s after: faster")
  check(e[4] > 1 and e[4] < Skin.SPEED_MAX, "within the range: " .. e[4])
  eq(e[3], nil, "no variation")
  local n = #gestures(actor)
  fire(0.4)
  eq(#gestures(actor), n, "0.4 s after: the gesture had not had its time, none starts")
  fire(0.4)
  eq(lastCall()[4], Skin.SPEED_MAX, "0.4 s gap: the fastest speed, not past it")
  fire(3)
  e = lastCall()
  eq(e[2] .. " " .. tostring(e[4]), "53 nil", "3 s after: speed 1 again")
  fire(Skin.GESTURE_SECONDS * 2)
  eq(tostring(lastCall()[4]), "nil", "a gap past the gesture's length: speed 1")
end)

test("skin: a client that raises on a speed gets the plain call at once, and never a speed again", function()
  local raised = 0
  local bns, c, w, actor = catBoard(function(c0)
    onActors(c0, function(a)
      local set = a.SetAnimation
      rawset(a, "SetAnimation", function(self, anim, variation, speed)
        if speed ~= nil then
          self.log[#self.log + 1] = { "SetAnimationRaised", anim, variation, speed }
          raised = raised + 1
          error("SetAnimation: bad argument #3", 2)
        end
        return set(self, anim)
      end)
    end)
  end)
  local Skin = bns.Skin
  local tower = w.ent.id[w.towerSlot]
  local function fire(dt)
    c.time = c.time + dt
    bns.Board.onEvent("shot", tower, nil, nil, nil, WRATH)
    render(bns, w)
  end
  fire(1)
  fire(0.8)
  fire(0.8)
  -- Without scaling no speed is ever passed.
  local tried = Skin.SCALE_SPEED and 1 or 0
  eq(raised, tried, "the speed tried once")
  local log = {}
  for _, e in ipairs(actor.log) do
    if e[1] == "SetAnimation" or e[1] == "SetAnimationRaised" then log[#log + 1] = e[1] .. ":" .. tostring(e[4]) end
  end
  local expected = "SetAnimation:nil SetAnimation:nil"
  if Skin.SCALE_SPEED then
    expected = "SetAnimation:nil SetAnimationRaised:" .. speedFor(Skin, 0.8) .. " SetAnimation:nil"
  end
  eq(table.concat(log, " "), expected, "raised, then the plain call at once")
  -- The gesture plays at speed 1, so it has its whole length.
  local n = #gestures(actor)
  fire(Skin.GESTURE_SECONDS * 0.9)
  eq(#gestures(actor), n, "at speed 1 the gesture takes its whole length")
  for _ = 1, 20 do fire(0.3) end
  eq(raised, tried, "never a speed again")
  check(#gestures(actor) > n + 3, "gestures still play")
  for _, e in ipairs(gestures(actor)) do eq(e.speed, 1, "every gesture at the plain call") end
end)

test("skin: a client that raises on the plain call gets the speed at 1 instead, and its gestures still stand", function()
  local raised = 0
  local bns, c, w, actor = catBoard(function(c0)
    c0.recordErrors()
    onActors(c0, function(a)
      local set = a.SetAnimation
      rawset(a, "SetAnimation", function(self, ...)
        if select("#", ...) == 1 then
          raised = raised + 1
          error("SetAnimation: bad argument #2", 2)
        end
        return set(self, ...)
      end)
    end)
  end)
  local Skin = bns.Skin
  local G, H = Skin.GESTURE_SECONDS, Skin.HOLD_SECONDS
  local tower = w.ent.id[w.towerSlot]
  local function fire(dt)
    c.time = c.time + dt
    bns.Board.onEvent("shot", tower, nil, nil, nil, WRATH)
    render(bns, w)
  end
  fire(1)
  local g = gestures(actor)
  eq(#g, 1, "the first shot gestures")
  eq(g[1].anim .. " " .. tostring(actor.log[#actor.log][4]), "53 1", "through the speed at 1")
  c.time = c.time + G + H + 0.01
  render(bns, w)
  eq(anims(actor), "53 0", "and stands once it had its time")
  for _ = 1, 6 do fire(0.8) end
  c.time = c.time + (G + H) + 0.01
  render(bns, w)
  g = gestures(actor)
  check(#g > 4, "gestures still play: " .. #g)
  eq(g[#g].anim, 0, "standing at the end")
  eq(raised, 1, "the plain call tried once")
  eq(#c.errors, 0, "nothing handed to the error handler")
end)

test("skin: a pause stands a gesture first and pauses the scene from the next render; resuming replays nothing", function()
  local bns, c, w, actor, paused = catBoard()
  local scene = theScene(c)
  local Skin = bns.Skin
  local tower = w.ent.id[w.towerSlot]
  local function pauseState() return tostring(scene.last.SetPaused and scene.last.SetPaused[1]) end
  eq(pauseState(), "false", "running")
  c.time = c.time + 1
  bns.Board.onEvent("shot", tower, nil, nil, nil, WRATH)
  render(bns, w)
  eq(anims(actor), "53", "a gesture plays")
  c.time = c.time + 0.1
  paused[1] = true
  bns.Board.onEvent("shot", tower, nil, nil, nil, CLAW)
  render(bns, w)
  eq(anims(actor), "53 0", "the pause stands it")
  eq(pauseState(), "false", "the scene not paused in the render that stands it")
  check(Skin.settling(), "a render still owed")
  c.time = c.time + 0.05
  render(bns, w)
  eq(pauseState(), "true", "paused from the next render")
  check(not Skin.settling(), "nothing owed")
  local log = #scene.log
  for _ = 1, 40 do
    c.time = c.time + 0.05
    render(bns, w)
  end
  eq(#scene.log, log, "no model call while paused")
  paused[1] = false
  c.time = c.time + 0.05
  render(bns, w, 5)
  eq(pauseState(), "false", "resumed")
  eq(anims(actor), "53 0", "nothing replays")
  bns.Board.onEvent("shot", tower, nil, nil, nil, WRATH)
  render(bns, w)
  eq(anims(actor), "53 0 53", "the next shot gestures at once")

  -- A pause while the model stands pauses the scene in its own render.
  c.time = c.time + 5
  render(bns, w)
  eq(anims(actor), "53 0 53 0", "stood")
  paused[1] = true
  render(bns, w)
  eq(pauseState(), "true", "paused at once")
  eq(anims(actor), "53 0 53 0", "no stand asked again")
  check(not Skin.settling(), "nothing owed")
end)

test("skin: a reset mid-gesture stands the actor, which the next run's same display reuses", function()
  local bns, c, w, actor = catBoard()
  c.time = c.time + 1
  bns.Board.onEvent("shot", w.ent.id[w.towerSlot], nil, nil, nil, CLAW)
  render(bns, w)
  eq(anims(actor), "16", "a gesture plays")
  bns.Board.reset()
  eq(anims(actor), "16 0", "the reset stands it")
  check(not bns.Skin.settling(), "nothing owed")
  local w2 = run("DRUID", 5)
  T.own(w2, CAT)
  step(w2)
  c.modelCalls = 0
  render(bns, w2, 3)
  check(bns.Skin.shown() and theScene(c).actors[1] == actor, "the same actor shows the Cat")
  eq(anims(actor), "16 0", "standing, nothing replayed")
end)

test("skin: a Cat Druid run strikes with its model as the tower fires, never restarting a gesture early", function()
  local bns, c = skinned(nil, nil, function(c0)
    onActors(c0, function(a)
      local set = a.SetAnimation
      rawset(a, "SetAnimation", function(self, ...)
        set(self, ...)
        self.log[#self.log].at = c0.time
      end)
    end)
  end)
  local w = run("DRUID")
  local starts = 0
  local _, actor
  for _ = 1, 1600 do
    -- The Cat Form starter, then the first offer of each draft.
    if w.draft.open == 1 then
      local d, pick = w.draft, 1
      for k = 1, d.offerN do
        if d.card[k] == w.spec.cardIndex[CAT] then pick = k end
      end
      Sim.queueInput(w, "pick", pick)
    end
    Sim.step(w)
    Sim.drainEvents(w, function(...) bns.Board.onEvent(...) end)
    c.time = c.time + 0.05
    render(bns, w)
    if not actor and #scenes(c) > 0 then _, actor = theScene(c) end
  end
  check(actor, "the model was made")
  local seen, last = {}, nil
  local G = bns.Skin.GESTURE_SECONDS
  for _, e in ipairs(gestures(actor)) do
    seen[e.anim] = (seen[e.anim] or 0) + 1
    if e.anim ~= 0 then
      starts = starts + 1
      if last then check(e.at - last.at >= G / last.speed - 1e-9, "restarted early at " .. e.at) end
      last = e
    end
  end
  -- A form strikes and casts nothing: the model plays the attack, and
  -- the buffs that hold the form start no animation.
  check((seen[16] or 0) > 10, "the strikes played the attack, " .. tostring(seen[16]) .. " times")
  check((seen[53] or 0) <= 2, "next to no cast played, " .. tostring(seen[53]) .. " times")
  check(starts <= 1600 * 0.05 / (G / bns.Skin.SPEED_MAX) + 1, "at most one start per fastest gesture: " .. starts)
  eq(w.status, "running", "the run went on")
end)

test("skin: 300 steady renders make no model, camera, light or widget call", function()
  for _, class in ipairs({ "SHAMAN", "DRUID", "HUNTER" }) do
    local bns, c = skinned()
    local w = run(class)
    if class == "DRUID" then
      T.own(w, CAT)
      step(w)
    elseif class == "HUNTER" then
      T.own(w, 27685) -- the boar
      step(w)
    end
    render(bns, w, 2)
    check(bns.Skin.shown(), class .. ": shows")
    local scene = theScene(c)
    local widget = 0
    for _, name in ipairs({ "SetAlpha", "SetPoint", "SetSize", "Show", "Hide", "SetFrameLevel" }) do
      local fn = scene[name]
      scene[name] = function(...) widget = widget + 1 return fn(...) end
    end
    c.modelCalls = 0
    for i = 1, 300 do
      if i % 10 == 0 and class ~= "DRUID" then step(w) end
      render(bns, w)
    end
    eq(c.modelCalls, 0, class .. ": model calls")
    eq(widget, 0, class .. ": scene widget calls")
    check(bns.Skin.shown(), class .. ": still shows")
  end
end)

-- The Hunter's pet slot: its wards and the cards that place them.
local W_BOAR, W_GORILLA, W_FROST = 3602, 3603, 3609
local C_WOLF, C_BOAR, C_GORILLA, C_LONE_WOLF = 883, 27685, 1264455, 415370
local PET_SLOT = 1

-- A Hunter skin of the tests' own: the Earth totem for the wolf, the
-- Charger for the boar, the Dreadsteed for the gorilla; the Druid's own.
local BEAST_SKINS = withSkins({
  HUNTER = { display = 4588, states = { { ward = W_BOAR, display = 14584 }, { ward = W_GORILLA, display = 14554 } } },
  DRUID = ns.Content.skins.DRUID,
})

-- The model's state as text: its buff, card and ward indices.
local function stateText(bns)
  local b, c, w = bns.Skin.state()
  return tostring(b) .. " " .. tostring(c) .. " " .. tostring(w)
end

-- The live pet's slot, or nil.
local function livePet(w)
  local ent = w.ent
  for i = 1, ent.orderN do
    local o = ent.order[i]
    if ent.alive[o] and ent.role[o] == Sim.Defs.ROLE_PET then return o end
  end
  return nil
end

-- The SetModelByCreatureDisplayID calls in actor's log.
local function loads(actor)
  local n = 0
  for _, e in ipairs(actor.log) do
    if e[1] == "SetModelByCreatureDisplayID" then n = n + 1 end
  end
  return n
end

test("skin: a ward state follows the slot's holder: the base for the wolf, the boar, the gorilla, the wolf drafted back", function()
  local bns, c = skinned(nil, { Content = BEAST_SKINS })
  local w = run("HUNTER")
  render(bns, w, 2)
  eq(w.elem.spec[PET_SLOT], w.spec.wardIndex[3601], "the wolf holds the pet slot")
  eq(showing(bns, c), 4588, "the skin's own display for the wolf")
  check(bns.Skin.shown() and bns.Skin.state() == nil, "shows, in no state")
  T.own(w, C_BOAR)
  step(w)
  render(bns, w, 2)
  eq(showing(bns, c), 14584, "the boar's display")
  check(bns.Skin.shown(), "shows")
  eq(stateText(bns), "false false " .. w.spec.wardIndex[W_BOAR], "the boar's ward state")
  T.own(w, C_GORILLA)
  step(w)
  render(bns, w, 2)
  eq(showing(bns, c), 14554, "the gorilla's display")
  eq(stateText(bns), "false false " .. w.spec.wardIndex[W_GORILLA], "the gorilla's ward state")
  T.own(w, C_WOLF)
  step(w)
  render(bns, w, 2)
  eq(showing(bns, c), 4588, "the wolf drafted back: the skin's own display")
  check(bns.Skin.shown() and bns.Skin.state() == nil, "in no state")

  -- The next world's states hold no ward of the last.
  bns.Board.reset()
  local d = run("DRUID")
  T.own(d, CAT)
  step(d)
  render(bns, d, 3)
  eq(showing(bns, c), 892, "a Druid next: Cat Form")
  eq(select(3, bns.Skin.state()), false, "a card state, no ward")
end)

test("skin: a ward state reads the slot's holder, not the slot cards' picks", function()
  local bns, c = skinned(nil, { Content = BEAST_SKINS })
  local w = run("HUNTER")
  T.own(w, C_GORILLA)
  step(w)
  render(bns, w, 2)
  eq(showing(bns, c), 14554, "the gorilla")
  local picks, cardIndex = w.card.picks, w.spec.cardIndex
  picks[cardIndex[C_BOAR]], picks[cardIndex[C_GORILLA]] = 1, 0
  step(w)
  render(bns, w, 2)
  eq(showing(bns, c), 14554, "the gorilla while it holds the slot, the boar's card picked")
  w.elem.spec[PET_SLOT] = w.spec.wardIndex[W_BOAR]
  picks[cardIndex[C_BOAR]], picks[cardIndex[C_GORILLA]] = 0, 1
  step(w)
  render(bns, w, 2)
  eq(showing(bns, c), 14584, "the boar once it holds the slot, the gorilla's card picked")
end)

-- Plays a Hunter owning the boar on content, whose skin shows display
-- boar for it: the model holds while the boar falls and comes back, then
-- while the slot's ward is down, with no new load.
local function petFalls(content, boar)
  local bns, c = skinned(nil, { Content = content })
  local w = run("HUNTER")
  T.own(w, C_BOAR)
  local guard = 0
  repeat
    guard = guard + 1
    step(w)
    render(bns, w)
  until livePet(w) or guard > 400
  local pet = livePet(w)
  check(pet, "the boar stands")
  eq(showing(bns, c), boar, "the boar's display")
  check(bns.Skin.shown(), "shows")
  local _, actor = theScene(c)
  local before = loads(actor)
  Sim.Effect.damage(w, w.towerSlot, pet, 1000000, 0)
  check(livePet(w) == nil, "the boar fell")
  local dead, back = 0, false
  for _ = 1, 300 do
    step(w)
    render(bns, w)
    if livePet(w) then back = true elseif not back then dead = dead + 1 end
    eq(showing(bns, c), boar, "the boar's display while it is down and back")
    check(bns.Skin.shown(), "the model shows while the boar is down and back")
  end
  check(dead > 0, "renders while the boar was down: " .. dead)
  check(back, "the boar came back")
  eq(loads(actor) - before, 0, "no new load")

  local ward = w.elem.slot[PET_SLOT]
  check(ward > 0, "the slot's ward stands")
  Sim.Effect.damage(w, w.towerSlot, ward, 1000000, 0)
  eq(w.elem.slot[PET_SLOT], 0, "the slot's ward fell")
  local down = 0
  for _ = 1, 30 do
    step(w)
    render(bns, w)
    if w.elem.slot[PET_SLOT] == 0 then down = down + 1 end
    eq(showing(bns, c), boar, "the boar's display while the slot's ward is down")
    check(bns.Skin.shown(), "the model shows while the slot's ward is down")
  end
  check(down > 0, "renders while the slot's ward was down: " .. down)
  eq(loads(actor) - before, 0, "still no new load")
end

test("skin: a falling pet and a fallen slot ward keep the model, with no new load", function()
  petFalls(BEAST_SKINS, 14584)
end)

test("skin: Lone Wolf holds the pet slot with no state: the skin's own display", function()
  local bns, c = skinned(nil, { Content = BEAST_SKINS })
  local w = run("HUNTER")
  T.own(w, C_BOAR)
  step(w)
  render(bns, w, 2)
  eq(showing(bns, c), 14584, "the boar")
  T.own(w, C_LONE_WOLF)
  step(w)
  render(bns, w, 2)
  eq(w.elem.spec[PET_SLOT], w.spec.wardIndex[3606], "Lone Wolf holds the pet slot")
  eq(showing(bns, c), 4588, "the skin's own display")
  check(bns.Skin.shown() and bns.Skin.state() == nil, "shows, in no state")
end)

test("skin: a ward state naming a ward with no slot or one the class lacks never holds; the next state still does", function()
  local bns, c = skinned(nil, { Content = withSkins({ HUNTER = { display = 4588, states = {
    { ward = W_FROST, display = 14584 }, { ward = 999999, display = 14554 }, { ward = W_BOAR, display = 16031 },
  } } }) })
  local w = run("HUNTER")
  render(bns, w, 2)
  eq(showing(bns, c), 4588, "the skin's own display")
  T.own(w, C_BOAR)
  step(w)
  render(bns, w, 2)
  eq(showing(bns, c), 16031, "the boar's state, third")
  eq(stateText(bns), "false false " .. w.spec.wardIndex[W_BOAR], "the boar's ward state")
end)

test("skin: resolving a ward state each new tick allocates nothing", function()
  local bns, c = skinned(nil, { Content = BEAST_SKINS })
  local w = run("HUNTER")
  T.own(w, C_BOAR)
  step(w)
  local Skin = bns.Skin
  local real, scale, px = Skin.render, nil, nil
  Skin.render = function(world, s, p)
    scale, px = s, p
    return real(world, s, p)
  end
  render(bns, w, 2)
  Skin.render = real
  check(Skin.shown() and px, "the boar shows on the tower")
  eq(showing(bns, c), 14584, "the boar")
  local tick = w.tick
  local kb = T.allocatedKB(function()
    for i = 1, 300 do
      w.tick = tick + i
      Skin.render(w, scale, px)
    end
  end)
  w.tick = tick
  eq(kb, 0, "KB allocated by 300 renders on new ticks")
  check(Skin.shown(), "still shows")
  eq(showing(bns, c), 14584, "still the boar")
end)

local C_SERPENT, C_HOUND = 25012, 444681

test("skin: the Hunter's tower shows the wolf whatever beast holds the pet slot, and through its falls, with no new load", function()
  for _, card in ipairs({ false, C_BOAR, C_GORILLA, C_SERPENT, C_HOUND, C_LONE_WOLF }) do
    local what = card and ("card " .. card) or "no beast card"
    local bns, c = skinned()
    local w = run("HUNTER")
    if card then
      T.own(w, card)
      step(w)
    end
    render(bns, w, 2)
    eq(showing(bns, c), 165, what .. ": the wolf")
    check(bns.Skin.shown() and bns.Skin.state() == nil, what .. ": shows, in no state")
  end
  petFalls(withSkins({ HUNTER = ns.Content.skins.HUNTER }), 165)
end)

test("skin: the model follows the tower's alpha and the run's pause, one call per change", function()
  local alpha, paused = 1, false
  local tower = fakeModule({ alpha = function() return alpha end })
  local driver = { isPaused = function() return paused end }
  local bns, c = skinned(nil, { Tower = tower, Driver = driver })
  local w = run("SHAMAN")
  render(bns, w, 2)
  local scene = theScene(c)
  eq(scene.alpha, 1, "opaque")
  eq(tostring(scene.last.SetPaused[1]) .. " " .. tostring(scene.last.SetPaused[2]), "false false", "running")
  local log = #scene.log
  alpha = 0.5
  render(bns, w, 3)
  eq(scene.alpha, 0.5, "half transparent with the tower")
  paused = true
  render(bns, w, 3)
  eq(tostring(scene.last.SetPaused[1]) .. " " .. tostring(scene.last.SetPaused[2]), "true false",
    "paused, the game's pause untouched")
  eq(#scene.log, log + 1, "one model call for the pause")
  paused = false
  render(bns, w)
  eq(scene.last.SetPaused[1], false, "resumed")
end)

-- The tower's texture on bns's board: the visible single-anchored
-- texture at the tower's position.
local function squareShown(bns, c, w)
  local tex
  for _, r in ipairs(c.regions) do
    if r.kind == "Texture" and r.kkId == w.ent.id[w.towerSlot] then tex = r end
  end
  return tex ~= nil and tex:IsVisible()
end

test("skin: the tower's square leaves the board while the model shows, and a reset into another class swaps it", function()
  -- The real skins but the Mage's, for a class with none.
  local noMage = {}
  for class, skin in pairs(ns.Content.skins) do
    if class ~= "MAGE" then noMage[class] = skin end
  end
  local bns, c = skinned(nil, { Content = withSkins(noMage) })
  local w = run("SHAMAN")
  render(bns, w)
  local drawn = c.drawn(bns.Board.frame)
  check(squareShown(bns, c, w), "the square while the model loads")
  render(bns, w, 2)
  check(bns.Skin.shown(), "the model shows")
  eq(c.drawn(bns.Board.frame), drawn - 1, "the square left out")
  check(not squareShown(bns, c, w), "the tower's square hidden")
  local scene, actor = theScene(c)

  bns.Board.reset()
  check(not bns.Skin.shown() and not scene:IsShown(), "nothing after a reset")
  local w2 = run("PALADIN")
  render(bns, w2, 3)
  eq(showing(bns, c), 14584, "the Paladin's Charger")
  check(bns.Skin.shown() and scene:IsShown(), "shows")
  check(theScene(c).actors[1] == actor and #scene.actors == 1, "the same scene and actor")
  check(not squareShown(bns, c, w2), "the Paladin's square left out")

  bns.Board.reset()
  local w3 = run("MAGE")
  render(bns, w3, 3)
  check(not bns.Skin.shown() and not scene:IsShown(), "no model for a class with no skin")
  check(squareShown(bns, c, w3), "its square")

  -- The same display after a reset shows again with no new load.
  bns.Board.reset()
  local w4 = run("PALADIN", 5)
  c.modelCalls = 0
  render(bns, w4, 3)
  check(bns.Skin.shown(), "the Charger again")
  eq(c.modelCalls, 0, "no model call: the actor kept its model")
end)

-- Plays a Shaman's first renders on c and returns whether the skin
-- shows and the square does.
local function fallback(bns, c, renders)
  local w = run("SHAMAN")
  for _ = 1, renders or 3 do
    c.time = c.time + 0.1
    render(bns, w)
  end
  return bns.Skin.shown(), squareShown(bns, c, w), w
end

test("skin: a client with no ModelScene keeps the square, warns once and never asks again", function()
  local asked = 0
  local bns, c = skinned({ noModelScene = true }, nil, function(c)
    local create = c.env.CreateFrame
    c.env.CreateFrame = function(kind, ...)
      if kind == "ModelScene" then asked = asked + 1 end
      return create(kind, ...)
    end
  end)
  local shown, square = fallback(bns, c)
  check(not shown and square, "the square")
  eq(#scenes(c), 0, "no scene")
  local printed = c.takePrinted()
  eq(#printed, 1, "one warning")
  check(printed[1]:find("ModelScene is missing on this client; models is disabled.", 1, true), printed[1])
  bns.Board.reset()
  local w = run("PALADIN")
  render(bns, w, 3)
  check(not bns.Skin.shown() and squareShown(bns, c, w), "the square for the next class")
  eq(#c.takePrinted(), 0, "no second warning")
  eq(asked, 1, "one ModelScene asked for")
end)

test("skin: a scene or actor lacking a method is made once, warns once and keeps the square through form changes", function()
  local cases = {
    { "a scene lacking a camera method", function(scene) scene.SetCameraOrientationByYawPitchRoll = false end },
    { "an actor lacking its box", function(scene)
      local createActor = scene.CreateActor
      scene.CreateActor = function(self)
        local a = createActor(self)
        a.GetActiveBoundingBox = false
        return a
      end
    end },
    { "CreateActor raising", function(scene) scene.CreateActor = function() error("CreateActor failed") end end },
    { "CreateActor answering nil", function(scene) scene.CreateActor = function() return nil end end },
  }
  for _, case in ipairs(cases) do
    local what = case[1]
    local bns, c = skinned()
    onScenes(c, case[2])
    local w = run("DRUID")
    T.own(w, CAT)
    step(w)
    render(bns, w, 3)
    Buff.apply(w, w.spec.buffIndex[BEAR_BUFF])
    step(w)
    render(bns, w, 3)
    local guard = 0
    while Buff.left(w, w.spec.buffIndex[BEAR_BUFF]) > 0 do
      guard = guard + 1
      check(guard < 200, what .. ": the Bear buff ends")
      step(w)
      render(bns, w)
    end
    render(bns, w)
    bns.Board.reset()
    local w2 = run("PALADIN")
    render(bns, w2, 3)
    eq(#scenes(c), 1, what .. ": one scene made over Cat, Bear, Cat and the Paladin")
    check(not scenes(c)[1]:IsShown(), what .. ": the scene hidden")
    check(not bns.Skin.shown() and squareShown(bns, c, w2), what .. ": the square")
    local printed = c.takePrinted()
    eq(#printed, 1, what .. ": one warning")
    check(printed[1] and printed[1]:find("ModelScene is missing", 1, true), what .. ": " .. tostring(printed[1]))
  end
end)

test("skin: the model leaves with the tower", function()
  local bns, c = skinned()
  local w = run("SHAMAN")
  render(bns, w, 2)
  check(bns.Skin.shown(), "the model shows")
  local scene = theScene(c)
  check(scene:IsShown(), "the scene shows")
  Sim.Effect.hurt(w, w.towerSlot, w.towerSlot, 1e9, 0, 0)
  eq(w.status, "lost", "the tower falls")
  w.tick = w.tick + 1
  render(bns, w)
  check(not bns.Skin.shown(), "no model")
  check(not scene:IsShown(), "the scene hidden")
end)

test("skin: a failed load, a load past 2 s and a missing or flat box each keep the square", function()
  local cases = {
    { "a failed load", function(c) c.badDisplays[4588] = true end },
    { "a load that never ends", function(c) c.loadFrames = math.huge end, 30 },
    { "no box", function(c) c.boxes[4588] = false end },
    { "a box with no volume", function(c) c.boxes[4588] = { 0, 0, 0, 0, 0, 0 } end },
    { "a box flat on its height", function(c) c.boxes[4588] = { -1, -1, 1, 1, 1, 1 } end },
    { "a box with a hole", function(c) c.boxes[4588] = { -1, -1, 0, 1, 0 / 0, 1 } end },
    { "a box with no end", function(c) c.boxes[4588] = { -1, -1, 0, 1, 1, math.huge } end },
    { "a box too small to frame", function(c) c.boxes[4588] = { 0, 0, 0, 0.001, 0.001, 0.005 } end },
    { "vectors whose GetXYZ raises", function(c)
      onActors(c, function(a)
        local v = { GetXYZ = function() error("GetXYZ failed") end }
        a.GetActiveBoundingBox = function() return v, v end
      end)
    end },
  }
  for _, case in ipairs(cases) do
    local what = case[1]
    local bns, c = skinned()
    case[2](c)
    local shown, square = fallback(bns, c, case[3])
    check(not shown, what .. ": no model")
    check(square, what .. ": the square")
    local scene = theScene(c)
    check(not scene:IsShown(), what .. ": the scene hidden")
    local log = #scene.log
    fallback(bns, c, 5)
    eq(#scene.log - log, 0, what .. ": no retry without a change")
  end
end)

test("skin: a load that has not finished in 2 s gives up, counting only while renders run", function()
  local bns, c = skinned()
  c.loadFrames = math.huge
  local w = run("SHAMAN")
  render(bns, w)
  local scene = theScene(c)
  check(scene:IsShown() and scene.alpha == 0, "the scene loads unseen")
  check(not bns.Skin.shown() and squareShown(bns, c, w), "the square meanwhile")
  c.time = c.time + 60
  render(bns, w)
  check(scene:IsShown(), "a long gap counts as one short poll")
  for _ = 1, 6 do
    c.time = c.time + 0.25
    render(bns, w)
  end
  check(scene:IsShown(), "under 2 s of renders: still waiting")
  c.time = c.time + 0.25
  render(bns, w)
  check(not scene:IsShown() and not bns.Skin.shown(), "given up at 2 s")
  check(squareShown(bns, c, w), "the square stays")
end)

test("skin: a slow form swap keeps the last model shown for 2 s of renders, then the square", function()
  local bns, c = skinned()
  local w = run("DRUID")
  T.own(w, CAT)
  step(w)
  render(bns, w, 2)
  check(bns.Skin.shown(), "Cat shows")
  local scene = theScene(c)
  c.loadFrames = math.huge
  Buff.apply(w, w.spec.buffIndex[BEAR_BUFF])
  step(w)
  for _ = 1, 8 do
    c.time = c.time + 0.25
    render(bns, w)
  end
  eq(showing(bns, c), 2281, "Bear asked for")
  check(bns.Skin.shown() and scene:IsShown() and not squareShown(bns, c, w), "under 2 s: the scene stands in")
  eq(scene.alpha, 1, "at the tower's alpha")
  c.time = c.time + 0.25
  render(bns, w)
  check(not bns.Skin.shown() and not scene:IsShown(), "given up at 2 s")
  render(bns, w)
  check(squareShown(bns, c, w), "the square on the next render")
end)

test("skin: a load answering a secret or nothing counts as started, and a secret IsLoaded waits", function()
  for _, answer in ipairs({ "secret", "nothing" }) do
    local SECRET = setmetatable({}, { __tostring = function() return "secret" end })
    local bns, c = skinned(nil, nil, function(c)
      c.env.issecretvalue = function(v) return v == SECRET end
    end)
    local polls = 0
    onActors(c, function(a)
      local load, loaded = a.SetModelByCreatureDisplayID, a.IsLoaded
      a.SetModelByCreatureDisplayID = function(...)
        load(...)
        if answer == "secret" then return SECRET end
      end
      a.IsLoaded = function(...)
        polls = polls + 1
        if polls <= 3 then return SECRET end
        return loaded(...)
      end
    end)
    local w = run("SHAMAN")
    render(bns, w, 3)
    check(not bns.Skin.shown(), answer .. ": waiting while IsLoaded answers a secret")
    render(bns, w, 3)
    eq(showing(bns, c), 4588, answer .. ": the Earth totem")
    check(bns.Skin.shown() and not squareShown(bns, c, w), answer .. ": the model shows")
  end
end)

test("skin: a failed Cat leaves the square, and the next form retries", function()
  local bns, c = skinned()
  c.badDisplays[892] = true
  local w = run("DRUID")
  T.own(w, CAT)
  step(w)
  render(bns, w, 3)
  check(not bns.Skin.shown() and squareShown(bns, c, w), "the square for a failed Cat")
  Buff.apply(w, w.spec.buffIndex[BEAR_BUFF])
  step(w)
  render(bns, w, 3)
  eq(showing(bns, c), 2281, "Bear")
  check(bns.Skin.shown() and not squareShown(bns, c, w), "the Bear's model")
end)

test("skin: the model code never uses a PlayerModel or SetModelAlpha", function()
  for _, rel in ipairs({ "UI/Hero.lua", "UI/Skin.lua", "Compat/Model.lua" }) do
    local src = T.readFile(T.root .. "/KeystoneKeep/" .. rel)
    check(not src:find("PlayerModel", 1, true), rel .. ": no PlayerModel")
    check(not src:find("SetModelAlpha", 1, true), rel .. ": no SetModelAlpha")
  end
end)

test("skin: in the whole addon the model shows under the overlay, pauses with the run and leaves with an abandon", function()
  local c = T.client()
  local ans = c.start()
  local L, Panels = ans.L, ans.Panels
  c.slash("/kk")
  c.slash("/kk class shaman")
  c.click(Panels.frames.setup.start)
  for _ = 1, 10 do c.frame(0.05) end
  check(ans.Skin.shown(), "the Earth totem shows")
  local scene = theScene(c)
  eq(scene.actors[1].display, 4588, "the Shaman's display")
  local board = ans.Board.frame
  local overlay
  for _, f in ipairs(c.frames) do
    if f.kind == "Frame" and f.mouse and f:GetFrameLevel() == board:GetFrameLevel() + 10 then overlay = f end
  end
  check(overlay, "the window's overlay")
  check(scene:GetFrameLevel() < overlay:GetFrameLevel(), "the overlay above the scene")
  eq(scene.last.SetPaused[1], false, "animating while the run goes on")
  c.click(c.button(L.PAUSE))
  c.frame(0.05)
  eq(scene.last.SetPaused[1], true, "paused with the run")
  c.click(c.button(L.RESUME))
  c.frame(0.05)
  eq(scene.last.SetPaused[1], false, "resumed with the run")
  c.click(c.button(L.PAUSE))
  c.click(c.button(L.ABANDON))
  c.click(c.button(L.ABANDON))
  check(ans.Driver.getWorld() == nil, "the run abandoned")
  check(not ans.Skin.shown() and not scene:IsShown(), "no model after an abandon")
  for _, msg in ipairs(c.takePrinted()) do
    check(not msg:find("ModelScene", 1, true) and not msg:find("Unit", 1, true), msg)
  end
end)

-- What the board shows: each visible region's kind, layer, texture and
-- rect, and the display of each visible scene, sorted.
local function boardView(c, board)
  local out = {}
  for _, r in ipairs(c.regions) do
    if r.kind ~= "Frame" and c.under(r, board) and r:IsVisible() then
      local key = ("%s %s/%s %s %s"):format(r.kind, tostring(r.layer), tostring(r.sublevel), tostring(r.file),
        tostring(r.text))
      local l, b, wd, h = c.rect(r)
      if l then key = key .. (" @%.1f,%.1f %.1fx%.1f"):format(l, b, wd, h) end
      out[#out + 1] = key
    end
  end
  for _, f in ipairs(c.frames) do
    if f.kind == "ModelScene" and f:IsVisible() then
      out[#out + 1] = "scene " .. tostring(f.actors[1] and f.actors[1].display) .. " alpha " .. tostring(f.alpha)
    end
  end
  table.sort(out)
  return table.concat(out, "\n")
end

test("skin: a Druid run restored at login waits paused with its model shown, as the board stood at logout", function()
  local c = T.client()
  c.race, c.faction = "NightElf", "Alliance"
  local ans = c.start()
  c.slash("/kk")
  c.slash("/kk class druid")
  c.seedRandom(4)
  c.click(ans.Panels.frames.setup.start)
  local w = ans.Driver.getWorld()
  for _ = 1, 4000 do
    if w.wave >= 2 and ans.Panels.current() ~= "draft" then break end
    local o = ans.Panels.frames.draft.offers[1]
    if ans.Panels.current() == "draft" and o.enabled and o:IsVisible() then c.click(o) end
    c.frame(0.05)
  end
  for _ = 1, 40 do c.frame(0.05) end
  eq(w.status, "running", "the run goes on")
  c.click(c.button(ans.L.PAUSE))
  c.frame(0.05)
  check(ans.Skin.shown(), "the model shows at logout")
  local before = boardView(c, ans.Board.frame)
  c.fire("PLAYER_LOGOUT")
  local d = T.client({ saved = T.deepCopy(c.env.KeystoneKeepDB) })
  d.race, d.faction = "NightElf", "Alliance"
  local dns = d.start()
  d.slash("/kk")
  for _ = 1, 10 do d.frame(0.05) end
  check(dns.Driver.getWorld() and dns.Driver.getWorld().tick == w.tick, "the run restored at its tick")
  check(dns.Skin.shown(), "the model shows while the restored run waits")
  eq(boardView(d, dns.Board.frame), before, "the board as it stood at logout")
end)

-- Where a region draws among the board's: frame level first, then a
-- texture's layer and sublevel. A frame's own content, the model of a
-- scene among it, draws over its textures.
local LAYER_RANK = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4, HIGHLIGHT = 5 }
local function drawOrder(r)
  if r.kind == "Texture" or r.kind == "FontString" then
    return r.parent:GetFrameLevel() * 100 + LAYER_RANK[r.layer or "ARTWORK"] * 16 + (r.sublevel or 0) + 8
  end
  return r:GetFrameLevel() * 100 + 99
end

test("skin: the ultimate's ring draws under the model and the ability rows over it, above its top, in any window", function()
  for _, size in ipairs({ "default", "smallest" }) do
    local saved = size == "smallest" and { window = { point = "LEFT", relPoint = "LEFT", x = 40, y = 0, w = 1, h = 1 } }
      or nil
    local c = T.client({ saved = saved, screenW = 1365, screenH = 768 })
    local ans = c.start()
    c.slash("/kk")
    c.slash("/kk class paladin")
    c.seedRandom(2)
    c.click(ans.Panels.frames.setup.start)
    local w = ans.Driver.getWorld()
    for _ = 1, 400 do
      if ans.Panels.current() == "draft" then
        local offer = ans.Panels.frames.draft.offers[1]
        if offer.enabled then c.click(offer) end
      end
      c.frame(0.05)
      if w.enemyCount > 2 and w.tick > 150 then break end
    end
    check(w.status == "running", size .. ": the run goes on")
    check(ans.Skin.shown(), size .. ": the charger shows")
    local ring = ans.Content.ultRing.PALADIN[2].buff
    Buff.apply(w, w.spec.buffIndex[ring])
    local towerId = w.ent.id[w.towerSlot]
    local Labels, nameds = ans.Labels, 0
    for a = 1, w.spec.abilityN do
      local id = w.spec.abilities[a].id
      if nameds < 4 and Labels.describe(w.spec, "PALADIN", id) then
        nameds = nameds + 1
        ans.Board.onEvent("shot", towerId, 0, nil, nil, id)
      end
    end
    eq(nameds, 4, size .. ": four named abilities fired")
    w.tick = w.tick + 1
    ans.Board.setTime(c.time)
    ans.Board.render(w, 1)
    ans.Board.render(w, 1)

    local board = ans.Board.frame
    local scene = theScene(c)
    check(scene:IsVisible(), size .. ": the scene shows")
    local disc, square, bg
    local rowFrames = {}
    for _, r in ipairs(c.regions) do
      if c.under(r, board) then
        if r.kind == "Texture" and r.file == 130924 and #r.points == 2 then disc = r end
        if r.kind == "Texture" and r.kkId == towerId then square = r end
        if r.kind == "Texture" and r.parent == board and r.layer == "BACKGROUND" then bg = r end
        if r.kind == "FontString" and r:IsVisible() and r.parent.kind == "Frame" and r.parent ~= board then
          rowFrames[#rowFrames + 1] = r.parent
        end
      end
    end
    check(disc and disc:IsVisible(), size .. ": the ring shows")
    check(drawOrder(disc) < drawOrder(scene), size .. ": the ring under the model")
    check(drawOrder(disc) < drawOrder(square), size .. ": and under the tower's square")
    check(drawOrder(disc) > drawOrder(bg), size .. ": over the board's background")

    local _, bb, bw, bh = c.rect(board)
    local _, sb, _, sh = c.rect(scene)
    local stack = 0
    for _, f in ipairs(rowFrames) do
      if f.points[1] and f.points[1].point == "BOTTOM" then
        stack = stack + 1
        local _, fb, _, fh = c.rect(f)
        check(drawOrder(f) > drawOrder(scene), size .. ": a row over the model")
        check(fb + fh <= bb + bh + 1e-6, size .. ": a row inside the board")
        if size == "default" then check(fb >= sb + sh, size .. ": a row above the model's top") end
      end
    end
    eq(stack, 4, size .. ": four rows")
    local lowest = math.huge
    for _, f in ipairs(rowFrames) do
      local _, fb = c.rect(f)
      if fb < lowest then lowest = fb end
    end
    local _, tb, _, th = c.rect(square)
    check(lowest > tb + th, size .. ": the rows above the tower's square")
    check(bw > 0, size .. ": the board has a size")
  end
end)

test("skin: enemies in contact draw under the model, the tower's overlay over it; a token stays off the tower", function()
  local bns, c = skinned(nil, nil, nil, { "UI/Tower.lua" })
  local World = Sim.World
  local w = run("WARRIOR")
  T.own(w, 772) -- Rend, with Battle Stance
  local ent = w.ent
  local foe = World.spawnEnemy(w, 1, 0)
  check(foe and ent.team[foe] == World.TEAM_ENEMY, "an enemy")
  -- A lesser boss standing in contact on the tower's right.
  local tower = w.towerSlot
  ent.id[foe], ent.kind[foe] = 9999, 60
  ent.x[foe], ent.y[foe] = ent.x[tower] + 12 * 256, ent.y[tower]
  ent.dist[foe], ent.speed[foe] = 0, 0
  w.ctr.value[w.spec.counterIndex[1501]] = 50
  w.tick = w.tick + 1
  render(bns, w, 6)
  check(bns.Skin.shown(), "the standard shows")
  local scene = theScene(c)
  local ring, portrait, frame, badge, fill
  for _, r in ipairs(c.regions) do
    local p = r.points[1]
    if r.kind == "Texture" and r.kkId == 9999 then ring = r end
    if r.kind == "Texture" and p and p.relPoint == "CENTER" and p.point == "BOTTOMRIGHT" and r:IsVisible()
      and r.layer == "OVERLAY" then badge = r end
  end
  for _, r in ipairs(c.regions) do
    local p = r.points[1]
    if p and p.rel == ring and p.relPoint == "TOPLEFT" then portrait = r end
    if p and p.rel == ring and p.relPoint == "CENTER" then frame = r end
    if r.kind == "Texture" and p and type(p.rel) == "table" and p.rel.kind == "Texture" and p.relPoint == "TOPLEFT"
      and p.rel ~= ring and r:IsVisible() then fill = r end
  end
  check(ring and portrait and frame and badge and fill, "the token's parts, the badge and the Rage bar")
  for name, r in pairs({ ring = ring, portrait = portrait, frame = frame }) do
    check(drawOrder(r) < drawOrder(scene), "the token's " .. name .. " under the model")
  end
  check(drawOrder(badge) > drawOrder(scene), "the badge over the model")
  check(drawOrder(fill) > drawOrder(scene), "the Rage bar over the model")
  -- Drawn touching the tower's disc, not over it.
  local scale = 500 / (2 * w.arenaHalf)
  local bx = bns.Board.frame:GetCenter()
  local l, _, rw = c.rect(ring)
  local towerR = 8 * 256 * scale
  check(math.abs(l + rw / 2 - (bx + ent.x[tower] * scale) - (towerR + rw / 2)) < 1e-6, "pushed out to touch the tower")
end)
