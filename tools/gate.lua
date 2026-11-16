-- The balance gate of a class: plays seed windows with the pickers of
-- tests/balance.lua, logs the random runs' drafts, learns card-value
-- tables from them and prints the gate rows (docs/classes.md, "Balance
-- tools"). tools/gate.sh runs a whole gate, 4 processes at a time.
-- Usage, from the repo root (seed i is 1000 + 7919 * i):
--   lua-5.1 tools/gate.lua play <class> <picker> <first> <count> <outdir> [table=<file>] [shard=i/n] [keystone=k]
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
--     hash, the keystone and SIM_VERSION; a play or report on an outdir
--     stamped otherwise stops, so that runs of other content are never
--     mixed. keystone: the runs' keystone level (default 1), nothing
--     bought.
--   lua-5.1 tools/gate.lua log <class> <first> <count> <outdir> [shard=i/n] [keystone=k]
--     play with the random picker.
--   lua-5.1 tools/gate.lua learn <table-out> <first> <last> <log>...
--     the value table (Balance.learnValues) of the logged runs with i in
--     first .. last: every i of the window must be logged; a run logged
--     twice counts once (two different lines for one i stop it). Writes
--     the table's text (Balance.tableText) and prints the run count, the
--     mean outcome and the key count.
--   lua-5.1 tools/gate.lua gate <class> <outdir> <step> [windows] [shard=i/n] [keystone=k]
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
--   lua-5.1 tools/gate.lua report <class> <outdir> [windows] [keystone=k]
--     the gate rows G1-G6 with pass or fail, the spread, and the reported
--     rows, from the jobs of the gate step. With a spread table, the
--     placed reading of G2 is the mean of the two tables' wins; without
--     one, the first table's. Also written to
--     <outdir>/report-<CLASS>-T<runs>-<learn>-<report>-n<n>-spread<i or
--     none>.txt, a name of its own for each set of windows. Exit code 1
--     when a job is missing.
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

-- The outdir's stamp for class: the runs it holds are of this content.
local function stamp(class, outdir, keystone)
  local text = ("class %s content %.0f keystone %d sim %s\n"):format(class,
    Sim.contentHash(Sim.contentFor(class)), keystone, tostring(Sim.SIM_VERSION))
  local path = outdir .. "/stamp-" .. class .. ".txt"
  local old = readFile(path)
  if old == nil then
    mkdir(outdir .. "/runs")
    mkdir(outdir .. "/tables")
    writeFile(path, text)
  elseif old ~= text then
    die(("%s holds runs of other content or another keystone:\n  %s  this checkout: %s  use another outdir")
      :format(outdir, old, text))
  end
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

local function playJob(class, outdir, job, keystone, names)
  local values, tableDigest = tableOf(job.table)
  local base = chunkBase(outdir, class, labelOf(job.picker, job.table), job.first)
  if jobDone(base, job.count, tableDigest) then
    io.write(("done %s\n"):format(base))
    return
  end
  local runs, logs = {}, {}
  local t0 = os.clock()
  for i = job.first, job.first + job.count - 1 do
    local r = Balance.play(Sim, class, job.picker, keystone, 1000 + 7919 * i, nil,
      { values = values, log = true, names = names })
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
  local keystone = keystoneOf(opt)
  stamp(class, outdir, keystone)
  local s, n = shardOf(opt)
  local names = familyNames(class)
  for k, job in ipairs(list) do
    if (k - 1) % n == s - 1 then playJob(class, outdir, job, keystone, names) end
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

local function gateJobs(class, outdir, w, step)
  local list = {}
  local A = tablePath(outdir, class, w.learn, w.runs)
  local B = w.spread and tablePath(outdir, class, w.spread, w.runs)
  if step == "runs" then
    chunks(list, "random", w.learn, w.runs)
    if w.spread then chunks(list, "random", w.spread, w.runs) end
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
    playJobs(class, outdir, (gateJobs(class, outdir, w, step)), opt)
  elseif step == "learn" then
    stamp(class, outdir, keystoneOf(opt))
    local _, A, B = gateJobs(class, outdir, w, step)
    for _, t in ipairs({ { A, w.learn }, { B, w.spread } }) do
      if t[1] then
        if readFile(t[1]) then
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
  local keystone = keystoneOf(opt)
  stamp(class, outdir, keystone)
  local w = windowsOf(opt)
  local _, A, B = gateJobs(class, outdir, w, "values")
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

  put("gate %s, keystone %d, content %.0f\n", class, keystone, Sim.contentHash(Sim.contentFor(class)))
  put("windows: report i %d-%d (scripts i %d-%d); table %s from random i %d-%d; spread table %s\n",
    w.report, w.report + w.n - 1, w.report, w.report + w.scripts - 1, A:match("([^/]+)$"), w.learn,
    w.learn + w.runs - 1, B and (("%s from random i %d-%d"):format(B:match("([^/]+)$"), w.spread,
      w.spread + w.runs - 1)) or "not learned")

  local g1w, n = wins(random), w.n
  local g1 = Balance.rateAtMost(g1w, n, 0, n, 10)
  put("G1 careless: random %s; at most 10%%: %s\n", rate(random), verdict(g1))

  -- The band and the gap read the first table. One table's reading moves
  -- by several points with its learning window, so with a spread table
  -- the placed reading is the mean of the two tables' wins.
  local g2w = wins(value)
  local band = Balance.rateAtLeast(g2w, n, 0, n, 30) and Balance.rateAtMost(g2w, n, 0, n, 50)
  local gap = Balance.rateAtLeast(g2w, n, g1w, n, 30)
  local placedW, placedN = g2w, n
  if spreadCell then placedW, placedN = g2w + wins(spreadCell), 2 * n end
  local placed = Balance.rateAtLeast(placedW, placedN, 0, n, 35) and Balance.rateAtMost(placedW, placedN, 0, n, 45)
  local readings = ("value %s"):format(rate(value))
  if spreadCell then
    readings = ("%s; spread table %s; mean %s"):format(readings, rate(spreadCell), pct(placedW, placedN))
  end
  put("G2 value picker: %s; within 30-50%%: %s; within 35-45%% (placed%s): %s; at least G1 + 30: %s; %s\n",
    readings, band and "yes" or "no", spreadCell and ", on the mean" or "", placed and "yes" or "no",
    gap and "yes" or "no", verdict(band and gap))

  local top = 0
  for f = 1, 3 do top = math.max(top, wins(forced[f])) end
  local g3 = true
  local parts = {}
  for f = 1, 3 do
    local fw = wins(forced[f])
    local ok = Balance.rateAtLeast(fw, n, 0, n, 20) and Balance.rateAtLeast(fw, n, g1w, n, 15)
      and Balance.rateAtLeast(fw, n, top, n, -30)
    g3 = g3 and ok
    parts[#parts + 1] = ("valueS%d %s %s"):format(f, rate(forced[f]), ok and "ok" or "short")
  end
  put("G3 themes: %s; each at least 20%%, G1 + 15 and the best - 30: %s\n", table.concat(parts, ", "), verdict(g3))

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
  local sets, cross = {}, 0
  for k, run in ipairs(pooled) do
    sets[k] = run.set
    if Balance.crossesFamilies(run, 2) then cross = cross + 1 end
  end
  local distinct = Balance.distinctSets(sets)
  local jac = Balance.meanJaccard(sets)
  local g6 = #pooled >= 2 and 100 * distinct >= 95 * #pooled and jac <= 0.60 and 10 * cross >= 9 * #pooled
  put("G6 no prescribed build: %d wins pooled (%d free wins were a forced run's own and count once); distinct card sets %d (%s, at least 95%%); mean Jaccard %s (at most 0.60); 2+ cards of another family %d (%s, at least 90%%): %s\n",
    #pooled, same, distinct, pct(distinct, #pooled), jac and ("%.2f"):format(jac) or "-", cross, pct(cross, #pooled),
    #pooled < 2 and "FAIL (fewer than 2 wins)" or verdict(g6))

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
  for k, ok in ipairs({ g1, band and gap, g3, g4, g5, g6 }) do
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
  writeFile(("%s/report-%s-T%d-%d-%d-n%d-spread%s.txt"):format(outdir, class, w.runs, w.learn, w.report, w.n,
    w.spread and tostring(w.spread) or "none"), text)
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

local command = arg[1]
if command == "play" or command == "log" then
  local pos, opt = parseArgs(2)
  if command == "log" then table.insert(pos, 2, "random") end
  if #pos ~= 5 then die("usage: play <class> <picker> <first> <count> <outdir> [table=<file>] [shard=i/n] [keystone=k]") end
  local class, picker = classOf(pos[1]), pos[2]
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
  if #pos ~= 3 then die("usage: gate <class> <outdir> <step> [report=<i>] [learn=<i>] [runs=<n>] [spread=<i>|none] [n=<count>] [shard=i/n] [keystone=k]") end
  gateStep(classOf(pos[1]), pos[2], pos[3], opt)
elseif command == "report" then
  local pos, opt = parseArgs(2)
  if #pos ~= 2 then die("usage: report <class> <outdir> [report=<i>] [learn=<i>] [runs=<n>] [spread=<i>|none] [n=<count>] [keystone=k]") end
  report(classOf(pos[1]), pos[2], opt)
elseif command == "summary" then
  local files = {}
  for k = 2, #arg do files[#files + 1] = arg[k] end
  if #files == 0 then die("usage: summary <runs file>...") end
  summary(files)
else
  die("the command is play, log, learn, gate, report or summary")
end
