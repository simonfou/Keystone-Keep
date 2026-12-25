-- Boss alone: for each family of a class, the ticks each end boss takes
-- to die on its own at keystone 5, at the scale of the wave that brings
-- it and with no affix on top, against that family's build: its starter
-- and cards, spells and the base attack at rank IV, its ultimate fired as
-- soon as the boss stands, the placeable dropped at the boss whenever it
-- is ready. The class's support cards (its test options) stay out. Each
-- card is taken only when the draft could offer it to the build so far.
-- Prints each seed's time, the median, and its ratio to that boss's
-- reference (BOSS_REFERENCE in tests/balance.lua: the median of every
-- class family's time against it, pinned), marking a family past x1.5.
-- The mark is a report, not a failure.
-- Then each family's margin, from a second run per seed against the
-- class's real tower (its own health and Armor, its heals, shields,
-- health costs and health gates working as in play), kept standing by
-- the tool, which tops it up and counts the health it adds as lost: the
-- time the boss would need to kill that tower, at the net health per
-- tick it lost, over the time to kill the boss; its median over the
-- seeds. A margin under 1 means the real tower falls first, and the line
-- says so. With node, each family adds a line with two more margins and
-- times, from runs that own the tree node the family's ultimate sits on,
-- so that node's own rows (pulses, procs) count: the first fires the
-- ultimate as without node, the second once the boss stands at the tower
-- rather than as it appears. The first margin, the times and the marks
-- stay as without node.
-- The bosses are the class set's own end bosses (Balance.endBosses): the
-- first boss of its last wave, or of each of that wave's alternatives,
-- under each family pair on a set that declares pairs, at that wave's
-- scale. Each class names each of its bosses, with the pairs it ends on
-- a set with pairs, and measures every family against each one in turn.
-- The report ends with the read: per end boss, the median of every
-- family it measured; with all, that is the median BOSS_REFERENCE pins.
-- The same arguments print the same numbers.
-- Usage, from the repo root:
--   lua-5.1 tools/bossalone.lua [class|all] [seeds] [node] [keystone=N]
--   (the options may follow the class directly)
--   class: a class key (default SHAMAN), or all for every class with a
--   set; seeds: runs per family (default 5, at most 5); node: the word
--   node for the node margins; keystone=N: measure at level N with its
--   affixes (default 5, where the references are pinned)

local root = (arg and arg[0] or ""):match("^(.*)/tools/[^/]*$") or "."
local T = loadfile(root .. "/tests/lib.lua")(root)
local Sim, Balance, Content = T.Sim, T.Balance, T.ns.Content

local which = (arg[1] or "SHAMAN"):upper()
-- The seed count is optional: an option may stand where it would.
local seeds = tonumber(arg[2])
local seedN = math.min(seeds or #Balance.BOSS_SEEDS, #Balance.BOSS_SEEDS)
local withNode = false
for i = seeds and 3 or 2, #arg do
  local level = arg[i]:match("^keystone=(%d+)$")
  if arg[i] == "node" then
    withNode = true
  elseif level and tonumber(level) >= 1 and tonumber(level) <= T.Sim.Defs.KEYSTONE_MAX then
    Balance.bossKeystone = tonumber(level)
  else
    io.write("the arguments after the class are a seed count, node and keystone=N\n")
    os.exit(1)
  end
end
local classes = {}
for _, class in ipairs(Content.classes) do
  if Content.sets[class] and (which == "ALL" or which == class) then classes[#classes + 1] = class end
end
if #classes == 0 then
  io.write("no class set named " .. which .. "\n")
  os.exit(1)
end

-- The report itself is Balance.bossAloneReport; the support cards and
-- the family names come from each class's test options.
Balance.bossAloneReport(Sim, Content, classes, function(class)
  local file = T.classFile(class)
  if not file then error("tests/classes/" .. class:lower() .. ".lua is missing: it lists the support cards", 0) end
  return file.options or {}
end, seedN, withNode, io.write)
