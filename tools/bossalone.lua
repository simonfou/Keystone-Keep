-- Boss alone: for each family of a class, the ticks the boss takes to die
-- on its own at keystone 7, at its own wave's scale times Tyrannical's
-- 130% (health and damage), against that family's build: its starter and
-- cards, spells and the base attack at rank IV, its ultimate fired as
-- soon as the boss stands, the placeable dropped at the boss whenever it
-- is ready. The class's support cards (its test options) stay out. Each
-- card is taken only when the draft could offer it to the build so far.
-- Prints each seed's time, the median, and the ratio to the pinned
-- reference (tests/balance.lua), flagging a family outside its spread.
-- Then each family's margin, from a second run per seed against the
-- class's real tower (its own health and Armor, its heals, shields,
-- health costs and health gates working as in play), kept standing by
-- the tool, which tops it up and counts the health it adds as lost: the
-- time the boss would need to kill that tower, at the net health per
-- tick it lost, over the time to kill the boss; its median over the
-- seeds, and its ratio to the Shaman's pinned margin. A margin under 1
-- means the real tower falls first. With node, each family adds a line
-- with two more margins and times, from runs that own the tree node the
-- family's ultimate sits on, so that node's own rows (pulses, procs)
-- count: the first fires the ultimate as without node, the second once
-- the boss stands at the tower rather than as it appears. The first
-- margin, the times and the gate stay as without node.
-- The boss is the class set's own: each enemy of its roster with the
-- boss flag that one of its waves brings, at the scale of the first such
-- wave. When every class measured has one boss at one scale, the header
-- names that scale; otherwise each class names each of its bosses and
-- measures every family against each one in turn.
-- The same arguments print the same numbers.
-- Usage, from the repo root:
--   lua-5.1 tools/bossalone.lua [class|all] [seeds] [node]
--   class: a class key (default SHAMAN), or all for every class with a
--   set; seeds: runs per family (default 5, at most 5); node: the word
--   node for the node margins

local root = (arg and arg[0] or ""):match("^(.*)/tools/[^/]*$") or "."
local T = loadfile(root .. "/tests/lib.lua")(root)
local Sim, Balance, Content = T.Sim, T.Balance, T.ns.Content

local which = (arg[1] or "SHAMAN"):upper()
local seedN = math.min(tonumber(arg[2]) or #Balance.BOSS_SEEDS, #Balance.BOSS_SEEDS)
local withNode = arg[3] == "node"
if arg[3] and not withNode then
  io.write("the third argument is node or nothing\n")
  os.exit(1)
end
local classes = {}
for _, class in ipairs(Content.classes) do
  if Content.sets[class] and (which == "ALL" or which == class) then classes[#classes + 1] = class end
end
if #classes == 0 then
  io.write("no class set named " .. which .. "\n")
  os.exit(1)
end

-- Each class's bosses, and the one scale they all share, if they do.
local bossesOf, common = {}, nil
for i, class in ipairs(classes) do
  local list = Balance.bosses(Sim, Content.sets[class])
  bossesOf[class] = list
  if i == 1 then common = #list == 1 and list[1].scale or nil end
  if #list ~= 1 or list[1].scale ~= common then common = nil end
end

local ref = Balance.BOSS_MEDIAN
io.write(("keystone %d, %sreference %d ticks (%.1f s), spread x%.1f, Shaman margin %.2f\n")
  :format(Balance.BOSS_KEYSTONE, common and ("boss wave scale %d bp, "):format(common) or "", ref, ref / 20,
    Balance.BOSS_SPREAD, Balance.BOSS_MARGIN))
for _, class in ipairs(classes) do
  local file = T.classFile(class)
  if not file then error("tests/classes/" .. class:lower() .. ".lua is missing: it lists the support cards", 0) end
  local options = file.options or {}
  local names = options.families or {}
  local hp = Content.sets[class].tower.hp
  io.write(("\n%s, tower %d health, Armor %d\n"):format(class, hp, Content.sets[class].tower.armor or 0))
  local bosses = bossesOf[class]
  for _, boss in ipairs(bosses) do
    local medians = {}
    local marginLines = {}
    local suffix = #bosses > 1 and ("_" .. boss.kind) or ""
    if not common then io.write(("  boss kind %d, wave scale %d bp\n"):format(boss.kind, boss.scale)) end
    for f = 1, 3 do
      local set = class .. "_BOSS" .. f .. suffix
      Content.sets[set] = Balance.bossContent(Content.sets[class], boss, f)
      local real = class .. "_REAL" .. f .. suffix
      Content.sets[real] = Balance.bossContent(Content.sets[class], boss, f, hp)
      local times = {}
      local cells = {}
      local margins = {}
      for i = 1, seedN do
        times[i] = Balance.bossAlone(Sim, set, f, Balance.BOSS_SEEDS[i], options.support)
        cells[i] = times[i] and ("%6d"):format(times[i]) or "     -"
        margins[i] = Balance.bossMargin(Sim, real, f, Balance.BOSS_SEEDS[i], options.support)
      end
      local mm = Balance.median(margins, seedN)
      marginLines[f] = ("  %-12s margin %s, x%s the Shaman's"):format(names[f] or ("family" .. f),
        mm and ("%.2f"):format(mm) or "-", mm and ("%.2f"):format(mm / Balance.BOSS_MARGIN) or "-")
      if withNode then
        local parts = {}
        for k, atTower in ipairs({ false, true }) do
          local m2, t2, node = Balance.nodeMargins(Sim, Content, class, f, seedN, options.support, atTower, boss)
          if not node then break end
          parts[k] = ("%s: margin %s, x%s, median %s ticks, x%s"):format(
            atTower and "fired at the tower" or ("node %d"):format(node.id),
            m2 and ("%.2f"):format(m2) or "-", m2 and ("%.2f"):format(m2 / Balance.BOSS_MARGIN) or "-",
            t2 and ("%d"):format(t2) or "-", t2 and ref > 0 and ("%.2f"):format(t2 / ref) or "-")
        end
        marginLines[f] = marginLines[f] .. "\n" .. ("%-15s"):format("") ..
          (#parts > 0 and table.concat(parts, "; ") or "no ultimate node")
      end
      local m = Balance.median(times, seedN)
      medians[f] = m
      local ratio, flag = "", ""
      if m and ref > 0 then
        local x = m / ref
        ratio = ("x%.2f"):format(x)
        if x > Balance.BOSS_SPREAD or x < 1 / Balance.BOSS_SPREAD then flag = "  outside the spread" end
      end
      io.write(("  %-12s %s   median %s ticks (%s s) %s%s\n"):format(names[f] or ("family" .. f),
        table.concat(cells, " "), m and ("%6d"):format(m) or "     -", m and ("%.1f"):format(m / 20) or "-",
        ratio, flag))
    end
    local m = Balance.median(medians, 3)
    io.write(("  median of the families: %s ticks\n"):format(m and ("%d"):format(m) or "-"))
    for f = 1, 3 do io.write(marginLines[f] .. "\n") end
  end
end
