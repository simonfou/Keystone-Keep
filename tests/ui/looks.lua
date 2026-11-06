-- The presentation tables in Content: an area look for every ability that
-- flashes an area, and the ground flag only on the large wards that lie
-- under the enemies.

local T = ...
local D, ns = T.D, T.ns
local test, eq, check = T.test, T.eq, T.check

-- The abilities whose firing flashes an area: areas and fields, splash
-- strikes and totem bursts.
local function areaAbilities(content)
  local out = {}
  for _, a in ipairs(content.abilities) do
    if a.act == D.ACT_AREA or a.act == D.ACT_FIELD or (a.splashBp or 0) > 0
      or (a.act == D.ACT_TOTEMS and (a.power or 0) > 0) then
      out[#out + 1] = a
    end
  end
  return out
end

local MIN_GROUND_SIZE = 10

test("looks: every ability of every class that flashes an area has an area look", function()
  local Content, classes = ns.Content, 0
  for _, class in ipairs(Content.classes) do
    local content = Content.sets[class]
    if content then
      classes = classes + 1
      for _, a in ipairs(areaAbilities(content)) do
        check(Content.areaVisual[a.id], ("%s: area %.0f has no look"):format(class, a.id))
      end
    end
  end
  eq(classes, #Content.classes, "every class has a set")
end)

test("looks: a ground look is a large ward of its class's keep that is not a mine", function()
  local Content = ns.Content
  -- Each ward kind of every class, with the class that owns it.
  local wardOf, owner = {}, {}
  for _, class in ipairs(Content.classes) do
    for _, wd in ipairs(Content.sets[class].wards or {}) do
      wardOf[wd.kind], owner[wd.kind] = wd, class
    end
  end
  local kinds = {}
  for kind, v in pairs(Content.visual) do
    check(v.ground == nil or v.ground == true, ("kind %.0f: ground is true or absent"):format(kind))
    if v.ground then kinds[#kinds + 1] = kind end
  end
  table.sort(kinds)
  for _, kind in ipairs(kinds) do
    local v, wd = Content.visual[kind], wardOf[kind]
    check(wd, ("kind %.0f: a ground look on a kind that is no class's ward"):format(kind))
    if wd then
      eq(wd.trip or 0, 0, ("%s kind %.0f: a ground look is not a mine"):format(owner[kind], kind))
    end
    check(not v.hidden, ("kind %.0f: a ground look is drawn"):format(kind))
    check(v.size >= MIN_GROUND_SIZE, ("kind %.0f: a ground look has size %.0f or more"):format(kind, MIN_GROUND_SIZE))
  end
  eq(table.concat(kinds, " "), "3806 7802 7809 7810 8802 8803",
    "Volley, Ring of Frost, Flamestrike, Blizzard, cursed ground and Rain of Fire")
  check(not Content.visual[3802].ground and (wardOf[3802].trip or 0) > 0, "the Frost trap is a mine, not ground")
end)
