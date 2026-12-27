-- The balance gate of a class: plays seed windows with the pickers of
-- tests/balance.lua, logs the random runs' drafts, learns card-value
-- tables from them and prints the gate rows (docs/classes.md, "Balance
-- tools"). tools/gate.sh runs a whole gate, 4 processes at a time.
-- Usage, from the repo root (seed i is 1000 + 7919 * i):
--   lua-5.1 tools/gate.lua play <class> <picker> <first> <count> <outdir> [table=<file>] [shard=i/n] [keystone=k] [loadout] [spend=1] [place=1] [ultfrom=<wave>] [pair=<p>] [affixes=<file>|none]
--     plays seeds i = first .. first + count - 1 with the picker (a
--     tests/balance.lua picker, the class's family names included; value
--     and valueS1-3 need table=), in
--     chunks of 60 seeds from first, each chunk one job: with shard=i/n,
--     this process plays the jobs i, i + n, ... of the list. A job writes
--     <outdir>/runs/<CLASS>-<label>-<chunk first>.log (one draft log line
--     a run, Balance.logLine), .meta ("runs <n> secs <cpu seconds> table
--     <table digest or ->") and, last, .runs (one line a run: "<i>
--     <status> <wave> <tick> <hp> T:<h3>,<h6>,<h9>,<h12>,<h15> <picks>",
--     h being the tower's health percent as the draft after that wave
--     opens, - when the run ended before it). label is the picker, then
--     -<table file name without .txt> for a value picker. A job whose
--     .runs holds its count of lines and whose .meta names the same
--     table digest is not played again, so a cut gate resumes where it
--     stopped. <outdir>/stamp-<CLASS>.txt holds the class set's content
--     hash, the keystone, SIM_VERSION, the loadout and the spending; a
--     play or report on an outdir stamped otherwise stops, so that runs
--     of other content or another loadout are never mixed. keystone: the
--     runs' keystone level (default 1). loadout: nodes=<ids> (comma list
--     of the tree nodes owned), ult=<id> (the node whose ultimate the
--     runs take; default the first owned ultimate node) and keep=<ranks>
--     (comma list of Keep ranks in content order), as tools/balance.lua
--     takes them, and top=<level> (the highest keystone level at which
--     the profile has claimed a milestone, default 0: the Keep's cap is
--     that level's when it is above the run's): the runs take the part of
--     it the point caps allow (Balance.loadoutAt), which play prints and
--     the stamp holds. Without nodes=, ult= or keep=, nothing is bought.
--     spend=1: the runs spend their Refresh and Banish uses
--     (Balance.spendChoice); default 0, the uses left unspent.
--     place=1: the runs drop the placeable at the nearest enemy whenever
--     it is ready (Balance.autoPlace); default 0, never dropped.
--     ultfrom=<wave>: the runs fire the ultimate as soon as an elite
--     stands from that wave on, as well as when an end boss stands;
--     default: when an end boss stands only. The stamp holds both.
--     pair=<p>: on a set that declares family pairs, every run plays
--     pair p, whatever its seed draws: the set is replaced, in this
--     process, by its copy under that pair alone (Balance.pairContent,
--     which says what it keeps and what it refuses). A seed then plays
--     as on the set when it draws p, so a pair reads on the window's
--     every seed and two pairs compare seed for seed. The copy's content
--     hash is its own and the stamp names the pair, so its runs need an
--     outdir of their own, and a value picker's tables learned on it.
--     affixes=<file>|none: the set's keystone affixes are replaced, in this
--     process, by the rows that Lua file returns (Balance.affixContent;
--     a keystoneSteps field on the returned table replaces the set's
--     steps), or all taken away with none. The copy's content hash is its
--     own and the stamp holds it, so its runs need an outdir of their own.
--   lua-5.1 tools/gate.lua log <class> <first> <count> <outdir> [shard=i/n] [keystone=k] [loadout] [spend=1] [place=1] [ultfrom=<wave>] [pair=<p>] [affixes=<file>|none]
--     play with the random picker.
--   lua-5.1 tools/gate.lua learn <table-out> <first> <last> <log>...
--     the value table (Balance.learnValues) of the logged runs with i in
--     first .. last: every i of the window must be logged; a run logged
--     twice counts once (two different lines for one i stop it). Writes
--     the table's text (Balance.tableText) and prints the run count, the
--     mean outcome and the key count.
--   lua-5.1 tools/gate.lua gate <class> <outdir> <step> [windows] [tables=<outdir>] [shard=i/n] [keystone=k] [loadout] [spend=1] [place=1] [ultfrom=<wave>] [pair=<p>] [affixes=<file>|none]
--     one step of a whole gate: runs (every table-free job), learn (the
--     tables, each unless its file exists), values (the value pickers'
--     jobs). windows: report=<i> (default 23001), learn=<i> (default
--     21001), runs=<n> (the learning runs a table, default 1920),
--     n=<count> (the report window's seeds, default 240; the scripts play
--     its first half), spread=<i>|none (the spread table's window, default
--     30001). The three windows must not overlap.
--     Jobs: random on the learning and spread windows (runs seeds each)
--     and on the report window (n), skip on the report window (n),
--     family1-3, greedy and breadth on its first n/2 seeds; then value
--     with each table and valueS1-3 with the first (n each). Tables:
--     <outdir>/tables/<CLASS>-T<runs>-<first>.txt.
--     tables=<outdir>: the tables are read from that other gate's outdir
--     and never learned, so runs plays no job on the learning and spread
--     windows and learn only checks that each table is there. The gate
--     then costs the report's own runs; its tables value the cards as
--     that other gate's content did, which holds for a change the cards'
--     worth barely moves with, such as a step of tower health.
--   lua-5.1 tools/gate.lua report <class> <outdir> [windows] [tables=<outdir>] [keystone=k] [loadout] [spend=1] [place=1] [ultfrom=<wave>] [pair=<p>] [affixes=<file>|none] [rules=<file>|none]
--     the gate rows G1-G7 with pass or fail, the spread, and the reported
--     rows, from the jobs of the gate step. With a spread table, the
--     placed reading of G2 is the mean of the two tables' wins; without
--     one, the first table's. On a set with run threats, G8 follows G7:
--     the cells by each run's threat (Balance.threatCells), reported and
--     not part of the verdict, read once every threat has
--     Balance.G8_RUNS report runs. On a set with two or more family
--     pairs, G9 follows: the same cells by each run's pair
--     (Balance.pairCells and Balance.pairLines), reported and read by
--     G8's limits once every pair has Balance.G9_RUNS report runs. The
--     rows read the class by its gate rules (the gate option of its test
--     options, Balance.gateRules), which a line names when there are
--     any; rules=<file> reads it by the table that Lua file returns
--     instead, rules=none by none. Also written to
--     <outdir>/report-<CLASS>-T<runs>-<learn>-<report>-n<n>-spread<i or
--     none>.txt, a name of its own for each set of windows (and
--     -rulesnone or -rules-<file name> after it with rules=, then
--     -borrowed with tables=, which a line of the report names). Exit code
--     1 when a job is missing. Every command but learn and summary stops
--     on an option it does not take.
--   lua-5.1 tools/gate.lua rules <class> [rules=<file>|none]
--     prints the gate rules the report reads the class by.
--   lua-5.1 tools/gate.lua summary <runs file>...
--     per file and over all: wins, the median end wave of the losses and
--     their share on waves 8-14, the mean health percent after waves 3, 6
--     and 9 (a run that ended before counts 0), CPU seconds per run.

local root = (arg and arg[0] or ""):match("^(.*)/tools/[^/]*$") or "."
local T = loadfile(root .. "/tests/lib.lua")(root)
local Balance, Sim = T.Balance, T.Sim

local CHUNK = 60
local SCRIPTS = { "family1", "family2", "family3", "greedy", "breadth" }
local TRACE_WAVES = { 3, 6, 9, 12, 15 }

local function die(msg)
  io.stderr:write("gate: " .. msg .. "\n")
  os.exit(2)
end

local function quote(s) return "'" .. s:gsub("'", "'\\''") .. "'" end

local function readFile(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local text = f:read("*a")
  f:close()
  return text
end

-- Writes a file whole: the text goes to a temporary file next to it, then
-- takes its place in one rename, so that a reader sees the whole text or
-- what the path held before. The temporary file's name holds the name
-- os.tmpname reserved for this process until the rename, so that
-- processes writing one path at once (the shards of a gate stamping a new
-- outdir) never write or rename one another's temporary file.
local function writeFile(path, text)
  local reserved = os.tmpname()
  local part = path .. "." .. reserved:match("([^/]+)$") .. ".part"
  local f = assert(io.open(part, "wb"))
  f:write(text)
  f:close()
  assert(os.rename(part, path))
  os.remove(reserved)
end

local function mkdir(dir)
  if not os.execute("mkdir -p " .. quote(dir)) then die("cannot make " .. dir) end
end

local function lines(text)
  local out = {}
  for line in (text or ""):gmatch("[^\n]+") do out[#out + 1] = line end
  return out
end

-- djb2 of a text, mod 2^32, in hex.
local function digest(text)
  local h = 5381
  for i = 1, #text do h = (h * 33 + text:byte(i)) % 4294967296 end
  return ("%08x"):format(h)
end

-- Positional arguments and key=value options.
local function parseArgs(from)
  local pos, opt = {}, {}
  for k = from, #arg do
    local key, value = arg[k]:match("^(%a+)=(.*)$")
    if key then opt[key] = value else pos[#pos + 1] = arg[k] end
  end
  return pos, opt
end

local function number(s, what)
  local n = tonumber(s or "")
  if not n or n ~= math.floor(n) then die(what .. " must be a whole number, not " .. tostring(s)) end
  return n
end

local function shardOf(opt)
  local s = opt.shard or "1/1"
  local i, n = s:match("^(%d+)/(%d+)$")
  i, n = tonumber(i), tonumber(n)
  if not i or n < 1 or i < 1 or i > n then die("shard must be i/n with 1 <= i <= n") end
  return i, n
end

local function classOf(name)
  local class = (name or ""):upper()
  if not T.ns.Content.sets[class] then die("no class set named " .. tostring(name)) end
  return class
end

-- With pair=<p>, the class's set becomes its copy under pair p alone
-- (Balance.pairContent), for every later read in this process.
local function usePair(class, opt)
  if not opt.pair then return end
  local ok, c = pcall(Balance.pairContent, T.ns.Content.sets[class], number(opt.pair, "pair"))
  if not ok then die("pair=" .. opt.pair .. ": " .. tostring(c)) end
  T.ns.Content.sets[class] = c
end

-- With affixes=<file>, the class's set becomes its copy with the rows that
-- Lua file returns as its affixes (Balance.affixContent); affixes=none
-- takes them all away. For "this level without that affix" and for the
-- candidate sizes of a grid, with no edit to the tree: the copy's content
-- hash is its own and the stamp holds it.
local function useAffixes(class, opt)
  if not opt.affixes then return end
  local rows = {}
  if opt.affixes ~= "none" then
    local chunk, err = loadfile(opt.affixes)
    if not chunk then die("affixes: " .. tostring(err)) end
    rows = chunk()
  end
  local ok, c = pcall(Balance.affixContent, T.ns.Content.sets[class], rows)
  if not ok then die("affixes=" .. opt.affixes .. ": " .. tostring(c)) end
  T.ns.Content.sets[class] = c
end

-- The class's family names, from its test options (tests/classes/, or
-- the legacy set's), so that a family picker can go by its name; nil
-- without them.
local function familyNames(class)
  local file = class == T.LEGACY and { options = T.LEGACY_OPTIONS } or T.classFile(class)
  return file and file.options and file.options.families
end

local function keystoneOf(opt)
  local k = number(opt.keystone or "1", "keystone")
  if k < 1 then die("keystone must be at least 1") end
  return k
end

-- The runs' setting: { keystone, loadout, text, spend, place, ultFrom, pair }. loadout is nil
-- when none of nodes=, ult= and keep= is given (nothing bought); else the
-- part of that loadout the keystone level takes (Balance.loadoutAt, as
-- tools/balance.lua plays it, with top= the highest level claimed), and
-- text names it: "nodes <bits> ult <id> keep <ranks>", then "top <level>"
-- when top is above 0. spend: true with spend=1, the runs spending their
-- Refresh and Banish uses (Balance.spendChoice). place: true with
-- place=1, the runs dropping the placeable (Balance.autoPlace). ultFrom:
-- the wave of ultfrom=, from which a standing elite fires the ultimate;
-- nil without it. pair: the pair of pair=, nil without it.
local function settingOf(class, opt)
  local keystone = keystoneOf(opt)
  local pair = opt.pair and number(opt.pair, "pair")
  local spend = number(opt.spend or "0", "spend")
  if spend ~= 0 and spend ~= 1 then die("spend is 0 or 1, not " .. opt.spend) end
  spend = spend == 1
  local place = number(opt.place or "0", "place")
  if place ~= 0 and place ~= 1 then die("place is 0 or 1, not " .. opt.place) end
  place = place == 1
  local ultFrom
  if opt.ultfrom then
    ultFrom = number(opt.ultfrom, "ultfrom")
    if ultFrom < 1 or ultFrom ~= math.floor(ultFrom) then die("ultfrom is a wave from 1 up, not " .. opt.ultfrom) end
  end
  local top = number(opt.top or "0", "top")
  if top < 0 or top > Sim.Defs.KEYSTONE_MAX then die(("top is 0-%d, not %d"):format(Sim.Defs.KEYSTONE_MAX, top)) end
  if not (opt.nodes or opt.ult or opt.keep) then
    if opt.top then die("top= goes with a loadout: nodes=, ult= or keep=") end
    return { keystone = keystone, text = "", spend = spend, place = place, ultFrom = ultFrom, pair = pair }
  end
  local nodes, seen = 0, {}
  for id in (opt.nodes or ""):gmatch("[^,]+") do
    local n = number(id, "a node")
    if n < 1 or n > 16 then die("a node is 1-16, not " .. id) end
    if seen[n] then die("node " .. id .. " twice") end
    seen[n], nodes = true, nodes + 2 ^ (n - 1)
  end
  local keep = {}
  for r in (opt.keep or ""):gmatch("[^,]+") do
    keep[#keep + 1] = number(r, "a Keep rank")
    if keep[#keep] < 0 then die("a Keep rank is at least 0") end
  end
  local at = Balance.loadoutAt(Sim, class,
    { nodes = nodes, ult = number(opt.ult or "0", "ult"), keep = keep, top = top }, keystone)
  local ranks = {}
  for i, r in ipairs(at.keep) do ranks[i] = ("%d"):format(r) end
  return { keystone = keystone, loadout = at, spend = spend, place = place, ultFrom = ultFrom, pair = pair,
    text = ("nodes %.0f ult %.0f keep %s%s"):format(at.nodes, at.ult, #ranks > 0 and table.concat(ranks, ",") or "-",
      top > 0 and (" top %d"):format(top) or "") }
end

-- The outdir's stamp for class: the runs it holds are of this content,
-- keystone, loadout, spending, placing, ultimate timing and pair.
local function stamp(class, outdir, setting)
  local text = ("class %s content %.0f keystone %d sim %s%s%s%s%s%s\n"):format(class,
    Sim.contentHash(Sim.contentFor(class)), setting.keystone, tostring(Sim.SIM_VERSION),
    setting.loadout and (" " .. setting.text) or "", setting.spend and " spend" or "",
    setting.place and " place" or "", setting.ultFrom and (" ultfrom %d"):format(setting.ultFrom) or "",
    setting.pair and (" pair %d"):format(setting.pair) or "")
  local path = outdir .. "/stamp-" .. class .. ".txt"
  local old = readFile(path)
  if old == nil then
    mkdir(outdir .. "/runs")
    mkdir(outdir .. "/tables")
    writeFile(path, text)
  elseif old ~= text then
    die(("%s holds runs of other content, another keystone, another loadout or other spending, placing, ultimate timing or pair:\n  %s  this checkout: %s  use another outdir")
      :format(outdir, old, text))
  end
end

-- The gate rules the report reads class by (Balance.gateRules) and where
-- they come from: the gate option of the class's test options, or with
-- rules=<file> the table that Lua file returns, or none with rules=none.
local function rulesOf(class, opt)
  local raw, source
  if opt.rules == "none" then
    source = "rules=none"
  elseif opt.rules then
    local chunk, err = loadfile(opt.rules)
    if not chunk then die("rules: " .. tostring(err)) end
    raw, source = chunk(), opt.rules
  else
    local file = class == T.LEGACY and { options = T.LEGACY_OPTIONS } or T.classFile(class)
    raw = file and file.options and file.options.gate
    source = "the class's test options"
  end
  local ok, rules = pcall(Balance.gateRules, raw)
  if not ok then die(source .. ": " .. tostring(rules)) end
  return rules, source
end

-- A family's label in the report: "family <f>", with its name when the
-- class's test options name it.
local function familyLabel(f, names)
  if f == 0 then return "no starter" end
  if names and names[f] then return ("family %d (%s)"):format(f, names[f]) end
  return "family " .. tostring(f)
end

-- What rules change, as one line's parts; empty for none.
local function rulesParts(rules, names)
  local parts = {}
  for f = 1, 3 do
    if rules.floors[f] then
      parts[#parts + 1] = ("G3's floor for valueS%d is %d%%, not %d%%"):format(f, rules.floors[f], Balance.G3_FLOOR)
    end
  end
  if rules.crossOn then
    local on = {}
    for f = 1, 3 do
      if rules.crossOn[f] then on[#on + 1] = familyLabel(f, names) end
    end
    parts[#parts + 1] = ("G6's cross-family part is gated on the wins opened by %s alone"):format(
      table.concat(on, " and "))
  end
  return parts
end

local function labelOf(picker, tablePath)
  if not tablePath then return picker end
  local name = tablePath:match("([^/]+)$"):gsub("%.txt$", "")
  return picker .. "-" .. name
end

local function chunkBase(outdir, class, label, first)
  return ("%s/runs/%s-%s-%d"):format(outdir, class, label, first)
end

-- The jobs of a window: { picker, first, count, table }, one a chunk.
local function chunks(list, picker, first, count, tablePath)
  local i = first
  while i < first + count do
    local n = math.min(CHUNK, first + count - i)
    list[#list + 1] = { picker = picker, first = i, count = n, table = tablePath }
    i = i + n
  end
  return list
end

local function tableOf(path)
  if not path then return nil, "-" end
  local text = readFile(path)
  if not text then die("no table " .. path) end
  return Balance.parseTable(text), digest(text)
end

local function jobDone(base, count, tableDigest)
  local runs = readFile(base .. ".runs")
  local meta = readFile(base .. ".meta")
  if not runs or not meta then return false end
  return #lines(runs) == count and meta:match("table (%S+)") == tableDigest
end

local function playJob(class, outdir, job, setting, names)
  local values, tableDigest = tableOf(job.table)
  local base = chunkBase(outdir, class, labelOf(job.picker, job.table), job.first)
  if jobDone(base, job.count, tableDigest) then
    io.write(("done %s\n"):format(base))
    return
  end
  local runs, logs = {}, {}
  local t0 = os.clock()
  for i = job.first, job.first + job.count - 1 do
    local r = Balance.play(Sim, class, job.picker, setting.keystone, 1000 + 7919 * i, setting.loadout,
      { values = values, log = true, names = names, spend = setting.spend, place = setting.place,
        ultFrom = setting.ultFrom })
    local trace = {}
    for k, wave in ipairs(TRACE_WAVES) do trace[k] = r.health[wave] and ("%d"):format(r.health[wave]) or "-" end
    runs[#runs + 1] = ("%d %s %d %d %d T:%s %s\n"):format(i, r.status, r.wave, r.tick, r.hp,
      table.concat(trace, ","), table.concat(r.picks, " "))
    logs[#logs + 1] = Balance.logLine(i, r) .. "\n"
  end
  local secs = os.clock() - t0
  writeFile(base .. ".log", table.concat(logs))
  writeFile(base .. ".meta", ("runs %d secs %.2f table %s\n"):format(job.count, secs, tableDigest))
  writeFile(base .. ".runs", table.concat(runs))
  io.write(("played %s: %d runs, %.2f s/run\n"):format(base, job.count, secs / job.count))
end

local function playJobs(class, outdir, list, opt)
  local setting = settingOf(class, opt)
  stamp(class, outdir, setting)
  local s, n = shardOf(opt)
  local names = familyNames(class)
  if setting.loadout then io.write(("loadout at keystone %d: %s\n"):format(setting.keystone, setting.text)) end
  if setting.spend then io.write("the runs spend their Refresh and Banish uses\n") end
  if setting.place then io.write("the runs drop the placeable at the nearest enemy\n") end
  if setting.ultFrom then
    io.write(("the runs fire the ultimate at an elite from wave %d\n"):format(setting.ultFrom))
  end
  for k, job in ipairs(list) do
    if (k - 1) % n == s - 1 then playJob(class, outdir, job, setting, names) end
  end
end

-- The parsed log lines of files, by i, for i in first .. last; every i
-- must be there. Two different lines for one i stop it.
local function logsByI(files, first, last)
  local byI = {}
  for _, path in ipairs(files) do
    local text = readFile(path)
    if not text then die("no log " .. path) end
    for _, line in ipairs(lines(text)) do
      local rec = Balance.parseLogLine(line)
      if not rec then die(path .. ": not a log line: " .. line) end
      if rec.i >= first and rec.i <= last then
        if byI[rec.i] and byI[rec.i].line ~= line then die(("two different runs logged for i = %d"):format(rec.i)) end
        rec.line = line
        byI[rec.i] = rec
      end
    end
  end
  local list = {}
  for i = first, last do
    if not byI[i] then die(("no run logged for i = %d"):format(i)) end
    list[#list + 1] = byI[i]
  end
  return list
end

local function learn(out, first, last, files)
  local runs = logsByI(files, first, last)
  local rows, mean, count = Balance.learnValues(runs)
  writeFile(out, Balance.tableText(rows))
  io.write(("%s: %d runs, mean outcome %.2f, %d keys\n"):format(out, count, mean, #rows))
end

---------------------------------------------------------------------------
-- The whole gate.

local function windowsOf(opt)
  local w = {}
  w.report = number(opt.report or "23001", "report")
  w.learn = number(opt.learn or "21001", "learn")
  w.runs = number(opt.runs or "1920", "runs")
  w.n = number(opt.n or "240", "n")
  if opt.spread == "none" then
    w.spread = nil
  else
    w.spread = number(opt.spread or "30001", "spread")
  end
  if w.runs < 1 then die("runs must be at least 1") end
  if w.n < 2 then die("n must be at least 2") end
  w.scripts = math.floor(w.n / 2)
  local spans = { { "report", w.report, w.n }, { "learn", w.learn, w.runs } }
  if w.spread then spans[3] = { "spread", w.spread, w.runs } end
  for a = 1, #spans do
    for b = a + 1, #spans do
      local x, y = spans[a], spans[b]
      if x[2] < y[2] + y[3] and y[2] < x[2] + x[3] then
        die(("the %s window (i %d-%d) overlaps the %s window (i %d-%d)"):format(x[1], x[2], x[2] + x[3] - 1,
          y[1], y[2], y[2] + y[3] - 1))
      end
    end
  end
  return w
end

local function tablePath(outdir, class, first, runs)
  return ("%s/tables/%s-T%d-%d.txt"):format(outdir, class, runs, first)
end

-- The jobs of a step and the two tables' paths. from: the outdir whose
-- tables the gate borrows; the learning runs are then no job of its own.
local function gateJobs(class, outdir, w, step, from)
  local list = {}
  local A = tablePath(from or outdir, class, w.learn, w.runs)
  local B = w.spread and tablePath(from or outdir, class, w.spread, w.runs)
  if step == "runs" then
    if not from then
      chunks(list, "random", w.learn, w.runs)
      if w.spread then chunks(list, "random", w.spread, w.runs) end
    end
    chunks(list, "random", w.report, w.n)
    chunks(list, "skip", w.report, w.n)
    for _, p in ipairs(SCRIPTS) do chunks(list, p, w.report, w.scripts) end
  elseif step == "values" then
    chunks(list, "value", w.report, w.n, A)
    if B then chunks(list, "value", w.report, w.n, B) end
    for f = 1, 3 do chunks(list, "valueS" .. f, w.report, w.n, A) end
  end
  return list, A, B
end

local function randomLogs(outdir, class, first, count)
  local files = {}
  for _, job in ipairs(chunks({}, "random", first, count)) do
    files[#files + 1] = chunkBase(outdir, class, "random", job.first) .. ".log"
  end
  return files
end

local function gateStep(class, outdir, step, opt)
  local w = windowsOf(opt)
  if step == "runs" or step == "values" then
    playJobs(class, outdir, (gateJobs(class, outdir, w, step, opt.tables)), opt)
  elseif step == "learn" then
    stamp(class, outdir, settingOf(class, opt))
    local _, A, B = gateJobs(class, outdir, w, step, opt.tables)
    for _, t in ipairs({ { A, w.learn }, { B, w.spread } }) do
      if t[1] then
        if opt.tables then
          if not readFile(t[1]) then die("no table " .. t[1]) end
          io.write(("borrowed %s\n"):format(t[1]))
        elseif readFile(t[1]) then
          io.write(("kept %s\n"):format(t[1]))
        else
          learn(t[1], t[2], t[2] + w.runs - 1, randomLogs(outdir, class, t[2], w.runs))
        end
      end
    end
  else
    die("the step is runs, learn or values, not " .. tostring(step))
  end
end

-- A cell: the runs of one label on a window, read from its jobs' files:
-- { n, runs = { { i, status, wave, trace, rec } in i order }, secs }.
local function readCell(outdir, class, picker, tableFile, first, count, missing)
  local label = labelOf(picker, tableFile)
  local cell = { label = label, n = count, runs = {}, secs = 0 }
  local tableDigest = "-"
  if tableFile then
    local text = readFile(tableFile)
    if not text then
      missing[#missing + 1] = tableFile
      return cell
    end
    tableDigest = digest(text)
  end
  for _, job in ipairs(chunks({}, picker, first, count)) do
    local base = chunkBase(outdir, class, label, job.first)
    if not jobDone(base, job.count, tableDigest) then
      missing[#missing + 1] = base .. ".runs"
    else
      local logs = lines(readFile(base .. ".log"))
      for k, line in ipairs(lines(readFile(base .. ".runs"))) do
        local i, status, wave, trace = line:match("^(%d+) (%S+) (%d+) %S+ %S+ T:(%S+)")
        local h = {}
        for v in trace:gmatch("[^,]+") do h[#h + 1] = tonumber(v) or 0 end
        cell.runs[#cell.runs + 1] = {
          i = tonumber(i), status = status, wave = tonumber(wave), trace = h,
          rec = Balance.parseLogLine(logs[k]), line = logs[k],
        }
      end
      cell.secs = cell.secs + tonumber(readFile(base .. ".meta"):match("secs (%S+)"))
    end
  end
  return cell
end

local function wins(cell)
  local n = 0
  for _, r in ipairs(cell.runs) do
    if r.status == "won" then n = n + 1 end
  end
  return n
end

local function pct(a, n)
  if n == 0 then return "-" end
  return ("%.1f%%"):format(100 * a / n)
end

local function rate(cell)
  local w = wins(cell)
  return ("%d/%d %s"):format(w, cell.n, pct(w, cell.n))
end

local function verdict(ok) return ok and "pass" or "FAIL" end

-- Losses: the end waves, their median and how many fall on waves 8-14.
local function losses(cell)
  local ends, band = {}, 0
  for _, r in ipairs(cell.runs) do
    if r.status ~= "won" then
      ends[#ends + 1] = r.wave
      if r.wave >= 8 and r.wave <= 14 then band = band + 1 end
    end
  end
  return ends, band
end

local function healthAfter(cell)
  local out = {}
  for k = 1, 3 do
    local sum = 0
    for _, r in ipairs(cell.runs) do sum = sum + (r.trace[k] or 0) end
    out[k] = #cell.runs > 0 and ("%.1f"):format(sum / #cell.runs) or "-"
  end
  return table.concat(out, " / ")
end

local function report(class, outdir, opt)
  local setting = settingOf(class, opt)
  local keystone = setting.keystone
  stamp(class, outdir, setting)
  local rules, rulesSource = rulesOf(class, opt)
  local w = windowsOf(opt)
  local _, A, B = gateJobs(class, outdir, w, "values", opt.tables)
  local missing = {}
  local function cell(picker, tableFile, count)
    return readCell(outdir, class, picker, tableFile, w.report, count or w.n, missing)
  end
  local random, skip = cell("random"), cell("skip")
  local value = cell("value", A)
  local spreadCell = B and cell("value", B)
  local forced = {}
  for f = 1, 3 do forced[f] = cell("valueS" .. f, A) end
  local scripts = {}
  for k, p in ipairs(SCRIPTS) do scripts[k] = cell(p, nil, w.scripts) end
  if #missing > 0 then
    io.stderr:write("gate: the report needs jobs that are missing or incomplete:\n  " .. table.concat(missing, "\n  ") .. "\n")
    os.exit(1)
  end

  local spec = Sim.compile(Sim.contentFor(class))
  local byId = Balance.cardsById(spec)
  local L = T.localeKeys()
  local function name(key)
    local id = key:gsub("^S:", ""):gsub(":R$", "")
    local s = L["CARD_" .. id]
    return s and (key .. " " .. s.text) or key
  end
  local out = {}
  local function put(fmt, ...) out[#out + 1] = fmt:format(...) end

  put("gate %s, keystone %d, content %.0f%s%s%s%s%s\n", class, keystone, Sim.contentHash(Sim.contentFor(class)),
    setting.loadout and (", loadout " .. setting.text) or "", setting.spend and ", Refresh and Banish spent" or "",
    setting.place and ", placeable dropped" or "",
    setting.ultFrom and (", ultimate at an elite from wave %d"):format(setting.ultFrom) or "",
    setting.pair and (", family pair %d alone"):format(setting.pair) or "")
  put("windows: report i %d-%d (scripts i %d-%d); table %s from random i %d-%d; spread table %s\n",
    w.report, w.report + w.n - 1, w.report, w.report + w.scripts - 1, A:match("([^/]+)$"), w.learn,
    w.learn + w.runs - 1, B and (("%s from random i %d-%d"):format(B:match("([^/]+)$"), w.spread,
      w.spread + w.runs - 1)) or "not learned")
  if opt.tables then put("tables: borrowed from %s, not learned on this gate's content\n", opt.tables) end
  local names = familyNames(class)
  local ruleParts = rulesParts(rules, names)
  if #ruleParts > 0 then
    put("rules (%s): %s\n", rulesSource, table.concat(ruleParts, "; "))
  elseif opt.rules then
    put("rules (%s): none\n", rulesSource)
  end

  local target = Balance.target(spec, keystone)
  local g1w, n = wins(random), w.n
  local g1 = Balance.rateAtMost(g1w, n, 0, n, target.randomMax)
  put("G1 careless: random %s; at most %d%%: %s\n", rate(random), target.randomMax, verdict(g1))

  -- The band and the gap read the first table. One table's reading moves
  -- by several points with its learning window, so with a spread table
  -- the placed reading is the mean of the two tables' wins.
  local g2w = wins(value)
  local band = Balance.rateAtLeast(g2w, n, 0, n, target.valueMin)
    and Balance.rateAtMost(g2w, n, 0, n, target.valueMax)
  local gap = Balance.rateAtLeast(g2w, n, g1w, n, 30)
  local placedW, placedN = g2w, n
  if spreadCell then placedW, placedN = g2w + wins(spreadCell), 2 * n end
  local placed = Balance.rateAtLeast(placedW, placedN, 0, n, target.placedMin)
    and Balance.rateAtMost(placedW, placedN, 0, n, target.placedMax)
  local readings = ("value %s"):format(rate(value))
  if spreadCell then
    readings = ("%s; spread table %s; mean %s"):format(readings, rate(spreadCell), pct(placedW, placedN))
  end
  put("G2 value picker: %s; within %d-%d%%: %s; within %d-%d%% (placed%s): %s; at least G1 + 30: %s; %s\n",
    readings, target.valueMin, target.valueMax, band and "yes" or "no", target.placedMin, target.placedMax,
    spreadCell and ", on the mean" or "", placed and "yes" or "no",
    gap and "yes" or "no", verdict(band and gap))

  local top = 0
  for f = 1, 3 do top = math.max(top, wins(forced[f])) end
  -- A class's rules may set a forced starter's own floor (the others
  -- keep G3_FLOOR); G1 + 15 and the best - 30 hold for every starter.
  local g3 = true
  local parts, ownFloors = {}, {}
  for f = 1, 3 do
    local fw = wins(forced[f])
    local floor = rules.floors[f] or Balance.G3_FLOOR
    local ok = Balance.rateAtLeast(fw, n, 0, n, floor) and Balance.rateAtLeast(fw, n, g1w, n, 15)
      and Balance.rateAtLeast(fw, n, top, n, -30)
    g3 = g3 and ok
    parts[#parts + 1] = ("valueS%d %s %s%s"):format(f, rate(forced[f]), ok and "ok" or "short",
      rules.floors[f] and (" (floor %d%%)"):format(floor) or "")
    if rules.floors[f] then ownFloors[#ownFloors + 1] = ("valueS%d %d%%"):format(f, floor) end
  end
  put("G3 themes: %s; each at least %d%%%s, G1 + 15 and the best - 30: %s\n", table.concat(parts, ", "),
    Balance.G3_FLOOR, #ownFloors > 0 and (" (" .. table.concat(ownFloors, ", ") .. ")") or "", verdict(g3))

  local ends, inBand = losses(skip)
  local median = Balance.trueMedian(ends)
  local g4 = #ends == n and 10 * inBand >= 9 * #ends and median ~= nil and median >= 10 and median <= 13
  put("G4 floor: skip lost %d/%d, %d of the losses on waves 8-14 (%s, at least 90%%), median end wave %s (10-13): %s\n",
    #ends, n, inBand, pct(inBand, #ends), median and ("%.1f"):format(median) or "-", verdict(g4))

  local g5 = true
  parts = {}
  for k, p in ipairs(SCRIPTS) do
    local sw = wins(scripts[k])
    local ok = Balance.rateAtMost(sw, w.scripts, g2w, n, -15)
    g5 = g5 and ok
    parts[#parts + 1] = ("%s %s"):format(p, rate(scripts[k]))
  end
  put("G5 scripts and rules: %s; each at most G2 - 15 (%s): %s\n", table.concat(parts, ", "),
    ("%.1f%%"):format(100 * g2w / n - 15), verdict(g5))

  -- G6: the value picker's wins, free and forced pooled; a free run that
  -- is the very run a forced one played on its seed (same draft log)
  -- counts once.
  local forcedLine = {}
  for f = 1, 3 do
    for _, r in ipairs(forced[f].runs) do forcedLine[r.line] = true end
  end
  local pooled, same = {}, 0
  local function addWin(r)
    pooled[#pooled + 1] = Balance.readRun(byId, r.rec)
  end
  for f = 1, 3 do
    for _, r in ipairs(forced[f].runs) do
      if r.status == "won" then addWin(r) end
    end
  end
  for _, r in ipairs(value.runs) do
    if r.status == "won" then
      if forcedLine[r.line] then same = same + 1 else addWin(r) end
    end
  end
  -- The cross-family part, per starter family of the wins (0: no
  -- starter); a class's rules may gate it on some families' wins alone,
  -- which must then hold at least one.
  local sets, cross = {}, 0
  local winsBy, crossBy = {}, {}
  for k, run in ipairs(pooled) do
    sets[k] = run.set
    local f = run.family or 0
    winsBy[f] = (winsBy[f] or 0) + 1
    if Balance.crossesFamilies(run, 2) then
      cross = cross + 1
      crossBy[f] = (crossBy[f] or 0) + 1
    end
  end
  local distinct = Balance.distinctSets(sets)
  local jac = Balance.meanJaccard(sets)
  local crossOk, crossText
  if rules.crossOn then
    local gw, gc, on, off = 0, 0, {}, {}
    for f = 0, 3 do
      local text = ("%s %d of %d (%s)"):format(familyLabel(f, names), crossBy[f] or 0, winsBy[f] or 0,
        pct(crossBy[f] or 0, winsBy[f] or 0))
      if rules.crossOn[f] then
        gw, gc, on[#on + 1] = gw + (winsBy[f] or 0), gc + (crossBy[f] or 0), familyLabel(f, names)
      elseif winsBy[f] then
        off[#off + 1] = text
      end
    end
    crossOk = gw > 0 and 10 * gc >= 9 * gw
    crossText = ("%d (%s); on the wins opened by %s, %d of %d (%s, at least 90%%)%s"):format(cross,
      pct(cross, #pooled), table.concat(on, " and "), gc, gw, pct(gc, gw),
      #off > 0 and ("; not gated: " .. table.concat(off, ", ")) or "")
  else
    crossOk = 10 * cross >= 9 * #pooled
    crossText = ("%d (%s, at least 90%%)"):format(cross, pct(cross, #pooled))
  end
  local g6 = #pooled >= 2 and 100 * distinct >= target.distinct * #pooled and jac <= 0.60 and crossOk
  put("G6 no prescribed build: %d wins pooled (%d free wins were a forced run's own and count once); distinct card sets %d (%s, at least %d%%); mean Jaccard %s (at most 0.60); 2+ cards of another family %s: %s\n",
    #pooled, same, distinct, pct(distinct, #pooled), target.distinct, jac and ("%.2f"):format(jac) or "-", crossText,
    #pooled < 2 and "FAIL (fewer than 2 wins)" or verdict(g6))

  -- G7: no forced starter carries the class.
  local g7 = true
  parts = {}
  for f = 1, 3 do
    local ok = Balance.rateAtMost(wins(forced[f]), n, 0, n, target.starterMax)
    g7 = g7 and ok
    parts[#parts + 1] = ("valueS%d %s %s"):format(f, rate(forced[f]), ok and "ok" or "over")
  end
  put("G7 forced starters: %s; each at most %d%%: %s\n", table.concat(parts, ", "), target.starterMax, verdict(g7))

  -- G8: on a set that draws run threats, the cells by threat (a run's
  -- threat is the simulation's draw on its seed). Reported, not gated.
  if spec.threatN > 0 then
    local values = { value.runs }
    if spreadCell then values[2] = spreadCell.runs end
    local fr = {}
    for f = 1, 3 do fr[f] = forced[f].runs end
    local rows, read = Balance.threatCells({ random = random.runs, skip = skip.runs, values = values, forced = fr },
      spec.threatN, function(i) return Sim.World.threatOf(spec, 1000 + 7919 * i) end)
    local function threatName(t)
      local s = L["THREAT_NAME_" .. t]
      return s and s.text or ("threat " .. t)
    end
    local g = target.g8
    local holds, top, low = true, nil, nil
    parts = {}
    for t, r in ipairs(rows) do
      holds = holds and Balance.threatHolds(r, g)
      if r.valueN > 0 then
        local v = 100 * r.value / r.valueN
        top, low = math.max(top or v, v), math.min(low or v, v)
      end
      parts[#parts + 1] = ("%s n %d: random %d/%d %s, value %d/%d %s, skip median end wave %s"):format(threatName(t),
        r.n, r.random, r.n, pct(r.random, r.n), r.value, r.valueN, pct(r.value, r.valueN),
        r.median and ("%.1f"):format(r.median) or "-")
    end
    local g8
    if not read then
      g8 = ("not read: under %d runs a threat"):format(Balance.G8_RUNS)
    else
      g8 = verdict(holds)
    end
    put("G8 threats (reported, not gated): %s; value spread %s points; value %d-%d%%, random at most %d%%, skip median end wave %d-%d on every threat: %s\n",
      table.concat(parts, "; "), top and ("%.1f"):format(top - low) or "-", g.valueMin, g.valueMax, g.randomMax,
      g.skipMin, g.skipMax, g8)
    local balanced, best = Balance.starterTarget(rows)
    parts = {}
    for t, r in ipairs(rows) do
      local cells, names = {}, {}
      for f = 1, 3 do cells[f] = ("valueS%d %d/%d %s"):format(f, r.forced[f], r.n, pct(r.forced[f], r.n)) end
      for k, f in ipairs(best[t]) do names[k] = "valueS" .. f end
      parts[#parts + 1] = ("%s: %s, best %s"):format(threatName(t), table.concat(cells, ", "), table.concat(names, " and "))
    end
    put("G8 starters by threat (information): %s; each starter the best or within 5 points of it on a threat, none the best on every threat: %s\n",
      table.concat(parts, "; "), balanced and "yes" or "no")
  end

  -- G9: on a set that draws family pairs, the cells by pair (a run's
  -- pair is the simulation's draw on its seed). Reported, not gated.
  if spec.pairN > 1 then
    local values = { value.runs }
    if spreadCell then values[2] = spreadCell.runs end
    local fr = {}
    for f = 1, 3 do fr[f] = forced[f].runs end
    local rows, read = Balance.pairCells({ random = random.runs, skip = skip.runs, values = values, forced = fr },
      spec.pairN, function(i) return Sim.World.pairOf(spec, 1000 + 7919 * i) end)
    out[#out + 1] = Balance.pairLines(rows, read, target.g8)
  end

  local spreadNote
  if spreadCell then
    local sw = wins(spreadCell)
    local ok = Balance.rateAtMost(sw, n, g2w, n, 12) and Balance.rateAtMost(g2w, n, sw, n, 12)
    spreadNote = ok and "decided" or "not decided"
    put("spread: value with the spread table %s, %s points from G2; within 12: %s\n", rate(spreadCell),
      ("%.1f"):format(math.abs(100 * (sw - g2w) / n)), ok and "yes, decided" or "no, not decided")
  else
    put("spread: not learned\n")
  end
  local failed = {}
  for k, ok in ipairs({ g1, band and gap, g3, g4, g5, g6, g7 }) do
    if not ok then failed[#failed + 1] = "G" .. k end
  end
  put("gate: %s%s\n", #failed == 0 and "pass" or ("FAIL " .. table.concat(failed, " ")),
    spreadNote and (", reading " .. spreadNote) or "")

  put("\nreported\n")
  local starters, starterOrder = {}, {}
  for _, r in ipairs(value.runs) do
    local run = Balance.readRun(byId, r.rec)
    local key = run.starter or "none"
    if not starters[key] then starters[key], starterOrder[#starterOrder + 1] = 0, key end
    starters[key] = starters[key] + 1
  end
  table.sort(starterOrder, function(a, b)
    if starters[a] ~= starters[b] then return starters[a] > starters[b] end
    return a < b
  end)
  parts = {}
  for _, key in ipairs(starterOrder) do parts[#parts + 1] = ("%s %s"):format(name(key), pct(starters[key], n)) end
  put("value picker's starters: %s\n", table.concat(parts, ", "))

  local function picksOf(c)
    local agree, drafts, mix = 0, 0, { same = 0, other = 0, neutral = 0, kit = 0 }
    for _, r in ipairs(c.runs) do
      local run = Balance.readRun(byId, r.rec)
      agree, drafts = agree + run.agree, drafts + run.drafts
      for k, v in pairs(run.mix) do mix[k] = mix[k] + v end
    end
    local total = mix.same + mix.other + mix.neutral + mix.kit
    return ("agrees with the starter family's picker in %s of %d wave drafts; wave picks: starter's family %s, another family %s, neutral %s, kit Rank %s")
      :format(pct(agree, drafts), drafts, pct(mix.same, total), pct(mix.other, total), pct(mix.neutral, total),
        pct(mix.kit, total))
  end
  put("value: %s\n", picksOf(value))
  put("random: %s\n", picksOf(random))
  put("health %% after waves 3 / 6 / 9 (a run ended before counts 0): skip %s; random %s; value %s\n",
    healthAfter(skip), healthAfter(random), healthAfter(value))
  local function lossLine(c)
    local e, b = losses(c)
    local m = Balance.trueMedian(e)
    return ("%d losses, median end wave %s, %d on waves 8-14"):format(#e, m and ("%.1f"):format(m) or "-", b)
  end
  put("losses: random %s; value %s\n", lossLine(random), lossLine(value))

  local function coreLine(c)
    local ws = {}
    for _, r in ipairs(c.runs) do
      if r.status == "won" then ws[#ws + 1] = Balance.readRun(byId, r.rec).set end
    end
    local core = Balance.coreOf(ws, 0.8)
    return core, ws
  end
  local every
  for f = 1, 3 do
    local core, ws = coreLine(forced[f])
    local named = {}
    for k, key in ipairs(core or {}) do named[k] = name(key) end
    put("meta core of valueS%d (cards in at least 80%% of its %d wins): %s\n", f, #ws,
      core and table.concat(named, ", ") or "no wins")
    if core == nil then
      every = false
    elseif every == nil then
      every = {}
      for _, key in ipairs(core) do every[key] = true end
    elseif every then
      local keep = {}
      for _, key in ipairs(core) do
        if every[key] then keep[key] = true end
      end
      every = keep
    end
  end
  if every then
    local keys = {}
    for key in pairs(every) do keys[#keys + 1] = key end
    table.sort(keys)
    for k, key in ipairs(keys) do keys[k] = name(key) end
    put("meta core under every starter: %s\n", #keys > 0 and table.concat(keys, ", ") or "none")
  else
    put("meta core under every starter: - (a starter has no wins)\n")
  end
  local freeCore = coreLine(value)
  local named = {}
  for k, key in ipairs(freeCore or {}) do named[k] = name(key) end
  put("meta core of value: %s\n", freeCore and (#named > 0 and table.concat(named, ", ") or "none") or "no wins")

  local cells = { random, skip, value }
  if spreadCell then cells[#cells + 1] = spreadCell end
  for f = 1, 3 do cells[#cells + 1] = forced[f] end
  for k = 1, #SCRIPTS do cells[#cells + 1] = scripts[k] end
  local total, runs = 0, 0
  parts = {}
  for _, c in ipairs(cells) do
    total, runs = total + c.secs, runs + #c.runs
    parts[#parts + 1] = ("%s %.2f"):format(c.label, c.secs / #c.runs)
  end
  put("cost, CPU s/run: %s; the report's %d runs %.0f s\n", table.concat(parts, ", "), runs, total)

  local text = table.concat(out)
  io.write(text)
  -- A report read by other rules than the class's own gets a name of its
  -- own too.
  local rulesTag = ""
  if opt.rules == "none" then
    rulesTag = "-rulesnone"
  elseif opt.rules then
    rulesTag = "-rules-" .. opt.rules:match("([^/]+)$"):gsub("%.lua$", "")
  end
  writeFile(("%s/report-%s-T%d-%d-%d-n%d-spread%s%s%s.txt"):format(outdir, class, w.runs, w.learn, w.report, w.n,
    w.spread and tostring(w.spread) or "none", rulesTag, opt.tables and "-borrowed" or ""), text)
end

local function summary(files)
  local all = { runs = {}, secs = 0, n = 0, label = "all" }
  local function line(c)
    local e, b = losses(c)
    local m = Balance.trueMedian(e)
    local w = 0
    for _, r in ipairs(c.runs) do
      if r.status == "won" then w = w + 1 end
    end
    io.write(("%s: wins %d/%d %s; losses %d, median end wave %s, %d on waves 8-14 (%s); health %% after waves 3 / 6 / 9 %s; %s s/run\n")
      :format(c.label, w, #c.runs, pct(w, #c.runs), #e, m and ("%.1f"):format(m) or "-", b, pct(b, #e),
        healthAfter(c), #c.runs > 0 and ("%.2f"):format(c.secs / #c.runs) or "-"))
  end
  for _, path in ipairs(files) do
    local text = readFile(path)
    if not text then die("no file " .. path) end
    local c = { label = path:match("([^/]+)$"), runs = {}, secs = 0 }
    for _, l in ipairs(lines(text)) do
      local i, status, wave, trace = l:match("^(%d+) (%S+) (%d+) %S+ %S+ T:(%S+)")
      if not i then die(path .. ": not a runs line: " .. l) end
      local h = {}
      for v in trace:gmatch("[^,]+") do h[#h + 1] = tonumber(v) or 0 end
      local r = { i = tonumber(i), status = status, wave = tonumber(wave), trace = h }
      c.runs[#c.runs + 1] = r
      all.runs[#all.runs + 1] = r
    end
    local meta = readFile((path:gsub("%.runs$", ".meta")))
    c.secs = meta and tonumber(meta:match("secs (%S+)")) or 0
    all.secs = all.secs + c.secs
    line(c)
  end
  if #files > 1 then line(all) end
end

-- The options each command takes; another stops it, so that a misspelt
-- option is never read as its default.
local LOADOUT = { "keystone", "nodes", "ult", "keep", "top", "spend", "place", "ultfrom", "pair", "affixes" }
local WINDOWS = { "report", "learn", "runs", "n", "spread" }
local function known(opt, ...)
  local ok = {}
  for _, list in ipairs({ ... }) do
    for _, k in ipairs(list) do ok[k] = true end
  end
  for k in pairs(opt) do
    if not ok[k] then die("no option " .. k .. "=") end
  end
end

local command = arg[1]
if command == "play" or command == "log" then
  local pos, opt = parseArgs(2)
  if command == "log" then table.insert(pos, 2, "random") end
  if #pos ~= 5 then
    die("usage: play <class> <picker> <first> <count> <outdir> [table=<file>] [shard=i/n] [keystone=k] [nodes=<ids>] [ult=<id>] [keep=<ranks>] [top=<level>] [spend=1] [place=1] [ultfrom=<wave>] [pair=<p>] [affixes=<file>|none]")
  end
  known(opt, LOADOUT, { "table", "shard" })
  local class, picker = classOf(pos[1]), pos[2]
  usePair(class, opt)
  useAffixes(class, opt)
  local values = opt.table and tableOf(opt.table)
  if not pcall(Balance.makePicker, picker, familyNames(class), values or {}) then die("no picker " .. picker) end
  if picker:match("^value") and not opt.table then die("picker " .. picker .. " needs table=<file>") end
  local first, count = number(pos[3], "first"), number(pos[4], "count")
  if count < 1 then die("count must be at least 1") end
  playJobs(class, pos[5], chunks({}, picker, first, count, opt.table), opt)
elseif command == "learn" then
  if #arg < 5 then die("usage: learn <table-out> <first> <last> <log>...") end
  local files = {}
  for k = 5, #arg do files[#files + 1] = arg[k] end
  learn(arg[2], number(arg[3], "first"), number(arg[4], "last"), files)
elseif command == "gate" then
  local pos, opt = parseArgs(2)
  if #pos ~= 3 then
    die("usage: gate <class> <outdir> <step> [report=<i>] [learn=<i>] [runs=<n>] [spread=<i>|none] [n=<count>] [tables=<outdir>] [shard=i/n] [keystone=k] [nodes=<ids>] [ult=<id>] [keep=<ranks>] [top=<level>] [spend=1] [place=1] [ultfrom=<wave>] [pair=<p>] [affixes=<file>|none] [rules=<file>|none]")
  end
  -- rules= is the report's: taken, so that tools/gate.sh passes one set
  -- of options to every step, and not read here.
  known(opt, LOADOUT, WINDOWS, { "shard", "rules", "tables" })
  local class = classOf(pos[1])
  usePair(class, opt)
  useAffixes(class, opt)
  gateStep(class, pos[2], pos[3], opt)
elseif command == "report" then
  local pos, opt = parseArgs(2)
  if #pos ~= 2 then
    die("usage: report <class> <outdir> [report=<i>] [learn=<i>] [runs=<n>] [spread=<i>|none] [n=<count>] [tables=<outdir>] [keystone=k] [nodes=<ids>] [ult=<id>] [keep=<ranks>] [top=<level>] [spend=1] [place=1] [ultfrom=<wave>] [pair=<p>] [affixes=<file>|none] [rules=<file>|none]")
  end
  known(opt, LOADOUT, WINDOWS, { "rules", "tables" })
  local class = classOf(pos[1])
  usePair(class, opt)
  useAffixes(class, opt)
  report(class, pos[2], opt)
elseif command == "rules" then
  local pos, opt = parseArgs(2)
  if #pos ~= 1 then die("usage: rules <class> [rules=<file>|none]") end
  known(opt, { "rules" })
  local class = classOf(pos[1])
  local rules, source = rulesOf(class, opt)
  local parts = rulesParts(rules, familyNames(class))
  io.write(("%s rules (%s): %s\n"):format(class, source, #parts > 0 and table.concat(parts, "; ") or "none"))
elseif command == "summary" then
  local files = {}
  for k = 2, #arg do files[#files + 1] = arg[k] end
  if #files == 0 then die("usage: summary <runs file>...") end
  summary(files)
else
  die("the command is play, log, learn, gate, report, rules or summary")
end
