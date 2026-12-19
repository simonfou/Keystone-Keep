-- The keystone affixes where the player reads them: the setup panel's
-- line under the level, the starter draft's line, the end screen's line
-- for the level a win opens, and /kk state's line. Fortified, from +6,
-- is the one affix the roster declares.

local T = ...
local test, eq, check = T.test, T.eq, T.check

-- The addon on the mock client with the Mage unlocked up to level k.
local function session(k)
  local c = T.client()
  local ans = c.start()
  c.slash("/kk")
  c.slash("/kk class mage")
  c.slash("/kk unlock " .. k)
  return c, ans
end

test("affixes: the setup panel names the level's affixes, and at +5 where they begin, and nothing below", function()
  local c, ans = session(7)
  local setup = ans.Panels.frames.setup
  local lines = { setup.affixes:GetText() }
  for _ = 1, 6 do
    c.click(setup.up)
    lines[#lines + 1] = setup.affixes:GetText()
  end
  eq(table.concat(lines, "|"), "|||" .. "|Affixes begin at +6|Fortified|Fortified, Mortal Wound, Battle Shout", "levels 1 to 7")
end)

test("affixes: hovering the setup panel's affix line lists each affix with its rule's numbers from the content", function()
  local c, ans = session(6)
  local setup = ans.Panels.frames.setup
  for _ = 1, 5 do c.click(setup.up) end
  local tip, real = {}, ans.Api.showTooltip
  ans.Api.showTooltip = function(owner, title, lines)
    tip.owner, tip.title, tip.line = owner, title, lines[1] and lines[1].text
    return real(owner, title, lines)
  end
  c.hover(setup.affixHover)
  eq(tip.title, "Affixes", "the title")
  eq(tip.line, "Fortified: Regular enemies: +4% health and damage", "Fortified's rule at its size")
  eq(tip.owner, setup.affixHover, "on the line")
  c.click(setup.down)
  tip.title = nil
  c.hover(setup.affixHover)
  eq(tip.title, nil, "no tooltip where no affix is active")
end)

test("affixes: the starter draft names the run's affixes on its own line, at an affixed level only", function()
  for _, case in ipairs({ { 5, "" }, { 6, "+6: Fortified" }, { 7, "+7: Fortified, Mortal Wound, Battle Shout" } }) do
    local c, ans = session(case[1])
    ans.Main.setLevel(case[1])
    c.seedRandom(3)
    c.click(ans.Panels.frames.setup.start)
    eq(ans.Panels.current(), "draft", "the starter draft")
    eq(ans.Panels.frames.draft.affixes:GetText(), case[2], "+" .. case[1])
  end
end)

test("affixes: the end screen of a win that opens a level names the affixes that level adds", function()
  local c, ans = session(5)
  local Main = ans.Main
  local function hint(keystone, status, opened)
    Main.runPaid, Main.runUnlocked, Main.runReward = 0, opened, 0
    return Main.endHint({ status = status, header = { class = "MAGE", keystone = keystone },
      spec = Main.spec() })
  end
  eq(hint(5, "won", 6), "Keystone +6 unlocked\n+6 adds Fortified", "a win at +5 opens +6")
  eq(hint(6, "won", 7), "Keystone +7 unlocked\n+7 adds Mortal Wound, Battle Shout", "a win at +6 opens +7")
  eq(hint(7, "won", 8), "Keystone +8 unlocked\n+8 adds Tyrannical", "a win at +7 opens +8")
  eq(hint(8, "won", 9), "Keystone +9 unlocked\n+9 adds Wild Rage", "a win at +8 opens +9")
  eq(hint(9, "won", 10):find("adds", 1, true), nil, "+10 adds no new affix")
  check(not hint(5, "lost", 0):find("adds", 1, true), "a loss names none")
  check(not hint(5, "won", 0):find("adds", 1, true), "a win that opens nothing names none")
  Main.runUnlocked = 0
end)

test("affixes: /kk state names the affixes of the run in play by their ids", function()
  local function affixLine(c)
    c.takePrinted()
    c.slash("/kk state")
    for _, line in ipairs(c.takePrinted()) do
      local text = line:match("affixes (%S+) tick")
      if text then return text end
      if line:match("Run %u+ %+") then return "none" end
    end
  end
  local c, ans = session(6)
  eq(affixLine(c), nil, "no run, no affixes")
  for _, case in ipairs({ { 5, "none" }, { 6, "1" } }) do
    ans.Main.setLevel(case[1])
    c.seedRandom(3)
    c.click(ans.Panels.frames.setup.start)
    eq(affixLine(c), case[2], "+" .. case[1])
    ans.Main.abandon()
  end
end)

test("affixes: the tower's health bar carries the Mortal Wound stacks it bears, and none once they lapse", function()
  local c, ans = session(7)
  ans.Main.setLevel(7)
  c.seedRandom(3)
  c.click(ans.Panels.frames.setup.start)
  local world = ans.Driver.getWorld()
  local function label()
    ans.Window.updateHud()
    for _, r in ipairs(c.regions) do
      local text = r.kind == "FontString" and r.text
      if type(text) == "string" and text:find("^%d+ / %d+") then return text end
    end
  end
  local plain = label()
  check(plain and not plain:find(" x", 1, true), "no stacks: the plain health")
  world.woundN, world.woundUntil = 3, world.tick + 50
  eq(label(), plain .. " x3", "three stacks")
  world.woundUntil = world.tick
  eq(label(), plain, "lapsed")
end)

test("affixes: at +9 the tooltip lists the five affixes with their numbers from the content", function()
  local c, ans = session(9)
  local setup = ans.Panels.frames.setup
  ans.Main.setLevel(9)
  local lines, real = {}, ans.Api.showTooltip
  ans.Api.showTooltip = function(owner, title, rows)
    for i, row in ipairs(rows) do lines[i] = row.text end
    return real(owner, title, rows)
  end
  c.hover(setup.affixHover)
  eq(table.concat(lines, "|"), table.concat({
    "Fortified: Regular enemies: +4% health and damage",
    "Mortal Wound: Melee hits on the tower: -9% healing a stack",
    "Battle Shout: A death rallies the pack: +3% a stack",
    "Tyrannical: Elites and bosses: +10% health and damage",
    "Wild Rage: Enemies under 20% health: +40% damage",
  }, "|"), "one line each")
end)
