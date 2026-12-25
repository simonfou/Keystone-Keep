-- Headless test runner for the simulation. Plain lua-5.1, no dependencies.
-- Usage: lua-5.1 tests/run.lua   (from any directory)
-- Exit code 0 when every test passes. The core tests are here, in
-- tests/engine/*.lua and in tests/ui/*.lua, the class tests in
-- tests/generic.lua and tests/classes/*.lua; tests/lib.lua holds the
-- shared helpers and the runner, and docs/classes.md lists the KK_*
-- filters.

local root = (arg and arg[0] or ""):match("^(.*)/tests/[^/]*$")
if not root then root = "." end

local T = loadfile(root .. "/tests/lib.lua")(root)
local Loader, Lint, ns = T.Loader, T.Lint, T.ns
local Sim = ns.Sim
local Int, Rng, World = Sim.Int, Sim.Rng, Sim.World

local HEADER = { seed = 20261031, keystone = 1, class = "TEST" }
local RUN_LIMIT = T.RUN_LIMIT

-- Golden replay: fixture content, seed 20261031, GOLDEN_INPUTS. It pins the
-- run, not the version numbers: its hash is taken with the header's sim
-- and fmt fields at GOLDEN_SIM and GOLDEN_FMT, so a SIM_VERSION or FMT bump
-- that leaves the fixture's run and the fields it saves as they were keeps
-- it. Update them only when the fixture's run or its saved fields change.
local GOLDEN_HASH = 2697363588933901
local GOLDEN_SIM = 37
local GOLDEN_FMT = 16
local GOLDEN_TICKS = 1022
local GOLDEN_STATUS = "won"

-- The legacy set's content hash (tests/legacy.lua). The set is held
-- fixed: no content change moves it.
local LEGACY_CONTENT_HASH = 1538157012484578

-- Every class's content hash, by class key. Update a class's only with a
-- deliberate change to that class's or the shared content. One entry a
-- class with a blank line between, so that changes to two classes'
-- entries never touch neighbouring lines and merge apart.
local CLASS_CONTENT_HASH = {
  WARRIOR = 1614914299310591,

  PALADIN = 2361794216502321,

  HUNTER = 1699023298170857,

  ROGUE = 3264282912578252,

  PRIEST = 975907626595066,

  SHAMAN = 3857472646976240,

  MAGE = 1255476699903947,

  WARLOCK = 2183808709994809,

  DRUID = 2783950413151596,
}

local GOLDEN_INPUTS = {
  { 5, "test", 3, 4 },
  { 120, "test", -7, nil },
  { 120, "test", 11, 12 },
  { 400, "test", nil, 9 },
  { 801, "test", nil, nil },
}

---------------------------------------------------------------------------
-- Helpers

local fail, eq, check = T.fail, T.eq, T.check
local feed, cursorFor, runToEnd = T.feed, T.cursorFor, T.runToEnd
local sortedKeysAny, fp, deepCopy = T.sortedKeysAny, T.fp, T.deepCopy
local own, offers, ownedRow, rowCount, stepFor = T.own, T.offers, T.ownedRow, T.rowCount, T.stepFor
local growStack, allocatedKB = T.growStack, T.allocatedKB
local cardText, classSetProblems, localeSources = T.cardText, T.classSetProblems, T.localeSources
local CLASS_BLOCK = T.CLASS_BLOCK

local function header(seed)
  return { seed = seed or HEADER.seed, keystone = HEADER.keystone, class = HEADER.class }
end

local SCRATCH = { grid = true, events = true, cache = true }

-- Structural equality of two worlds, ignoring per-tick scratch and events.
local function sameWorld(a, b, path)
  path = path or "world"
  if type(a) ~= type(b) then return false, path .. ": type " .. type(a) .. " vs " .. type(b) end
  if type(a) ~= "table" then
    if a ~= b then return false, path .. ": " .. tostring(a) .. " vs " .. tostring(b) end
    return true
  end
  for _, k in ipairs(sortedKeysAny(a)) do
    if not (path == "world" and SCRATCH[k]) then
      local ok, where = sameWorld(a[k], b[k], path .. "." .. tostring(k))
      if not ok then return false, where end
    end
  end
  for k in pairs(b) do
    if a[k] == nil and not (path == "world" and SCRATCH[k]) then
      return false, path .. "." .. tostring(k) .. ": missing on the left"
    end
  end
  return true
end

-- Every number reachable from v must be an integer that survives %.16g.
local function assertIntegers(v, path, seen)
  seen = seen or {}
  local tv = type(v)
  if tv == "number" then
    if v ~= v or v == math.huge or v == -math.huge or math.floor(v) ~= v then
      fail(path .. " holds the non-integer " .. tostring(v), 2)
    end
    if tonumber(string.format("%.16g", v)) ~= v then
      fail(path .. " does not survive %.16g: " .. string.format("%.17g", v), 2)
    end
  elseif tv == "table" then
    if seen[v] then return end
    seen[v] = true
    for k, item in pairs(v) do
      assertIntegers(k, path .. "[key]", seen)
      assertIntegers(item, path .. "." .. tostring(k), seen)
    end
  elseif tv == "function" or tv == "userdata" or tv == "thread" then
    fail(path .. " holds a " .. tv, 2)
  end
end

-- Stored values stay inside 32-bit signed range. The two exceptions are the
-- MRG32k3a words (below 2^32) and the content hash (below 2^52).
local INT32 = 2147483648

local function assertStoredRange(w)
  local function walk(v, path)
    if type(v) == "number" then
      if v <= -INT32 or v >= INT32 then
        fail(("%s = %.0f is outside 32 bits"):format(path, v), 4)
      end
    elseif type(v) == "table" then
      for k, item in pairs(v) do walk(item, path .. "." .. tostring(k)) end
    end
  end
  for k, v in pairs(w) do
    local path = "world." .. tostring(k)
    if k == "rng" then
      walk(v.n, path .. ".n")
      walk(v.purpose, path .. ".purpose")
      walk(v.index, path .. ".index")
      for i = 1, v.n * 6 do
        if v.s[i] < 0 or v.s[i] >= 2 * INT32 then fail(path .. ".s[" .. i .. "] is outside 32 bits", 3) end
      end
    elseif k == "header" or k == "spec" then
      for hk, hv in pairs(v) do
        if hk ~= "content" and hk ~= "hash" then walk(hv, path .. "." .. tostring(hk)) end
      end
    else
      walk(v, path)
    end
  end
end

-- Mimic of the client's SavedVariables writer: numbers with %.16g.
local function svWrite(v, out)
  out = out or {}
  local tv = type(v)
  if tv == "number" then
    out[#out + 1] = string.format("%.16g", v)
  elseif tv == "string" then
    out[#out + 1] = string.format("%q", v)
  elseif tv == "boolean" then
    out[#out + 1] = tostring(v)
  elseif tv == "table" then
    out[#out + 1] = "{\n"
    for _, k in ipairs(sortedKeysAny(v)) do
      out[#out + 1] = "["
      svWrite(k, out)
      out[#out + 1] = "] = "
      svWrite(v[k], out)
      out[#out + 1] = ",\n"
    end
    out[#out + 1] = "}"
  else
    fail("cannot save a " .. tv)
  end
  return out
end

local function svRoundTrip(v)
  local text = "return " .. table.concat(svWrite(v))
  local chunk = assert(loadstring(text))
  setfenv(chunk, {})
  return chunk()
end

local function rngState(words)
  local s = {}
  for i = 1, 6 do s[i] = words[i] end
  return s
end

local function sameWords(s, expected, what)
  for i = 1, 6 do eq(s[i], expected[i], what .. " word " .. i) end
end

local function u01(z) return z / (Rng.M1 + 1) end

local function near(a, b, tol, what)
  if math.abs(a - b) > tol then
    fail(("%s: expected %.15g, got %.15g"):format(what, b, a), 2)
  end
end

---------------------------------------------------------------------------
-- Test registry

local test = T.test

---------------------------------------------------------------------------
-- Loader and lints

test("loader reads the Sim and Content list from the TOC", function()
  local files = Loader.tocFiles(root)
  check(#files >= 2, "too few files")
  for _, f in ipairs(files) do
    check(f:match("^Sim/") or f:match("^Content/"), "unexpected file " .. f)
    check(not f:find("\\", 1, true), "backslash left in " .. f)
  end
  eq(files[1], "Sim/Version.lua", "first file")
  eq(files[#files], "Content/Skins.lua", "last file")
  -- The shared tables, then the roster, load before every class set,
  -- which references them.
  local at = {}
  for i, f in ipairs(files) do at[f] = i end
  local shared, roster = at["Content/Shared.lua"], at["Content/Roster.lua"]
  check(shared and roster and shared < roster, "the roster loads after the shared tables")
  for _, class in ipairs(ns.Content.classes) do
    local file = "Content/" .. T.className(class) .. ".lua"
    check(at[file] and roster and roster < at[file], file .. " loads after the roster")
  end
end)

test("runner: the filters select by name, class, core and shard; the test files load in a fixed order", function()
  local all = { { name = "a" }, { name = "b", class = "SHAMAN" }, { name = "c", class = "WARRIOR" }, { name = "ab" },
    { name = "d", class = "SHAMAN" } }
  local function names(f)
    local out = {}
    for _, t in ipairs(T.select(all, f)) do out[#out + 1] = t.name end
    return table.concat(out, " ")
  end
  eq(names({}), "a b c ab d", "no filter")
  eq(names({ core = "0" }), "b c d", "KK_CORE=0")
  eq(names({ class = "shaman" }), "a b ab d", "KK_CLASS")
  eq(names({ class = "WARRIOR,SHAMAN", core = "0" }), "b c d", "two classes, no core")
  eq(names({ only = "a" }), "a ab", "KK_ONLY")
  eq(names({ only = "b", class = "WARRIOR" }), "ab", "KK_ONLY with KK_CLASS")
  eq(names({ shard = "1/2" }), "a c d", "shard 1 of 2")
  eq(names({ shard = "2/2" }), "b ab", "shard 2 of 2")
  eq(names({ shard = "3/3", only = "a" }), "", "a shard past the selection")
  eq(names({ shard = "1/1" }), "a b c ab d", "one shard")
  -- A misspelled filter fails, in a shard too: asked for by the project's
  -- full review.
  local function refused(f, names)
    local ok, err = pcall(T.select, all, f)
    check(not ok, names .. " accepted")
    check(err:find(names, 1, true), names .. " not named: " .. tostring(err))
  end
  refused({ only = "abc" }, "KK_ONLY=abc")
  refused({ only = "abc", shard = "2/2" }, "KK_ONLY=abc")
  refused({ only = "c", class = "SHAMAN" }, "KK_ONLY=c KK_CLASS=SHAMAN")
  refused({ class = "MAGE", core = "0" }, "KK_CLASS=MAGE KK_CORE=0")
  refused({ class = "WARIOR" }, "no class WARIOR")
  refused({ class = "SHAMAN,WARIOR" }, "no class WARIOR")
  -- Slow tests are shared out by the cost T.test keeps; each shard keeps
  -- registration order.
  local suite = T.tests
  T.tests = {}
  local ok, err = pcall(function()
    for _, c in ipairs({ { "h1", 3 }, { "h2", 3 }, { "s1" }, { "s2" }, { "s3" }, { "h3", 3 } }) do
      T.test(c[1], function() end, nil, c[2])
    end
  end)
  local costed = T.tests
  T.tests = suite
  check(ok, tostring(err))
  local function costNames(shard)
    local out = {}
    for _, t in ipairs(T.select(costed, { shard = shard })) do out[#out + 1] = t.name end
    return table.concat(out, " ")
  end
  eq(costNames("1/2"), "h1 h3", "the slow tests share out first")
  eq(costNames("2/2"), "h2 s1 s2 s3", "the rest fill the lighter shard")
  for _, bad in ipairs({ "0/2", "3/2", "1/0", "x", "1/" }) do
    check(not pcall(T.select, all, { shard = bad }), "shard " .. bad .. " accepted")
  end
  local want = {}
  for _, class in ipairs(ns.Content.classes) do want[#want + 1] = class:lower() .. ".lua" end
  table.sort(want, function(x, y) return x < y end)
  eq(table.concat(T.testFiles("classes"), " "), table.concat(want, " "), "one test file per class, sorted")
  eq(#T.testFiles("no-such-directory"), 0, "a missing directory lists nothing")
  -- Every class with a set has the generic tests, and only those.
  local per = {}
  for _, t in ipairs(T.tests) do
    if t.class then per[t.class] = (per[t.class] or 0) + 1 end
  end
  local skipped = {}
  for _, class in ipairs(T.skippedClasses) do skipped[class] = true end
  for _, class in ipairs(ns.Content.classes) do
    if ns.Content.sets[class] then
      check((per[class] or 0) >= 8, class .. " has the generic tests")
      check(not skipped[class], class .. " is not skipped")
    else
      eq(per[class], nil, class .. "'s tests")
      check(skipped[class], class .. " is skipped")
    end
  end
end)

test("strict environment rejects forbidden builtins", function()
  local probes = {
    "return math.random()", "return math.randomseed(1)", "return os.time()",
    "return io.write('x')", "return tostring(1)", "return tonumber('1')",
    "return string.format('%d', 1)", "return math.fmod(3, 2)", "return math.sin(1)",
    "leaked = 1", "return collectgarbage('count')", "return require('x')",
    "return next({})", "return ipairs({})", "return table.insert({}, 1)",
    "return ('%d'):format(1)", "return ('x'):rep(2)", "return ('x'):upper()",
    "local f = ('').format return f('%d', 1)", "return ('a'):find('a')",
  }
  for _, src in ipairs(probes) do
    local chunk = assert(loadstring(src))
    setfenv(chunk, Loader.makeEnv())
    local ok = pcall(chunk)
    check(not ok, "allowed: " .. src)
  end
  local okChunk = assert(loadstring("return math.floor(2.5) + string.len('ab') + ('ab'):byte(2) + ('abc'):len()"))
  setfenv(okChunk, Loader.makeEnv())
  eq(okChunk(), 105, "allowed builtins")
  eq(("%d"):format(7), "7", "the harness keeps the full string library")
end)

test("lint: Sim and Content are clean", function()
  local problems, n = Lint.run(root)
  check(n > 0, "no files linted")
  if #problems > 0 then fail(#problems .. " lint problems:\n  " .. table.concat(problems, "\n  ")) end
end)

test("lint: each rule fires on a bad sample", function()
  local samples = {
    { "local n = #t", "length" },
    { "local x = 2 ^ 3", "'^'" },
    { "local x = a / b", "'/'" },
    { "local x = a % b", "'%'" },
    { "local x = 0.5", "literal" },
    { "local x = 1e3", "literal" },
    { "local s = tostring(1)", "tostring" },
    { "local x = math.random(3)", "math.random" },
    { "local x = math.sin(3)", "math.sin" },
    { "local m = math", "aliasing" },
    { "local s = string.format('%d', 1)", "string.format" },
    { "local s = x:format(1)", ":format" },
    { "for k in pairs(t) do end", "pairs outside" },
    { "local f = pairs", "pairs outside" },
    { "if pairs == f then end", "pairs outside" },
    { "local f = next", "next" },
    { "local x = os.time()", "'os'" },
    { "local x = 2 * .5", "literal" },
    { "local s = y..0.5", "literal" },
    { "local s = x:gfind('a')", ":gfind" },
    { "table.sort(t)", "comparator" },
    { "table.sort(f(a, b))", "comparator" },
    { "local sort = table.sort", "comparator" },
    { "if a < 'b' then end", "string comparison" },
    { "if \"b\" >= a then end", "string comparison" },
  }
  for _, s in ipairs(samples) do
    local problems = {}
    Lint.sourceChecks("Sim/Sample.lua", "local addonName, ns = ...\n" .. s[1] .. "\n", problems)
    local hit = false
    for _, p in ipairs(problems) do if p:find(s[2], 1, true) then hit = true end end
    check(hit, "no '" .. s[2] .. "' report for: " .. s[1] .. " (got: " .. table.concat(problems, "; ") .. ")")
  end
  local clean = {}
  Lint.sourceChecks("Sim/Sample.lua", "local addonName, ns = ...\n-- 0.5 # ^ / tostring\nlocal s = \"a/b#c\"\n"
    .. "local m = \"a\"..5 .. t.x\nlocal function f(...) return ... end\ntable.sort(keys, less)\n"
    .. "if a < b and s == \"x\" and 'y' ~= s then end\nlocal r = { pairs = 3 }\nr.pairs = r.pairs + 1\n", clean)
  eq(#clean, 0, "comments, strings, a field named pairs and clean idioms are ignored; problems: "
    .. table.concat(clean, "; "))

  local toc = "## Title: X\n\n# Sim and Content\nSim\\A.lua\n\n# UI\nUI\\B.lua\nSim\\Late.lua\ncontent\\Extra.lua\n"
  local misplaced = Lint.tocPlacement(toc, { "Sim/A.lua" })
  eq(#misplaced, 2, "Sim and Content files outside the TOC section; problems")

  local path = os.tmpname()
  local f = assert(io.open(path, "wb"))
  f:write("local addonName, ns = ...\nleaked = 1\nlocal t = tostring\n")
  f:close()
  local problems = {}
  Lint.bytecodeGlobals(path, Loader.ALLOWED_GLOBALS, problems, "Sim/Sample.lua")
  os.remove(path)
  local sets, reads = false, false
  for _, p in ipairs(problems) do
    if p:find("sets global 'leaked'", 1, true) then sets = true end
    if p:find("reads global 'tostring'", 1, true) then reads = true end
  end
  check(sets and reads, "bytecode scan missed: " .. table.concat(problems, "; "))
end)

test("lint: no integer conversion in a format string", function()
  local problems, n = Lint.runFormats(root)
  check(n > #Loader.tocFiles(root), "the scan covers only " .. n .. " files")
  if #problems > 0 then fail(#problems .. " lint problems:\n  " .. table.concat(problems, "\n  ")) end
end)

test("lint: the format rule fires on templates and spares patterns", function()
  local bad = {
    { "Locales/enUS.lua", 'L.A = "Tick %d"' },
    { "Locales/enUS.lua", "L.B = [[%5i left]]" },
    { "UI/Sample.lua", 'local s = string.format("%d ms", n)' },
    { "UI/Sample.lua", "local s = format('%x', h)" },
    { "UI/Sample.lua", 'local s = ("%-3u"):format(n)' },
    { "UI/Sample.lua", 'return ("%d"):format(n)' },
    { "UI/Sample.lua", 'local s = a .. ("%i"):format(n)' },
  }
  for _, s in ipairs(bad) do
    local problems = {}
    Lint.formatChecks(s[1], "local addonName, ns = ...\n" .. s[2] .. "\n", problems)
    check(#problems == 1 and problems[1]:find("integer conversion", 1, true),
      "expected one report for: " .. s[2] .. " (got: " .. table.concat(problems, "; ") .. ")")
  end
  local clean = {}
  Lint.formatChecks("Locales/enUS.lua", 'local addonName, ns = ...\nL.A = "%.0f / %.0f"\nL.B = "100%% done"\nL.C = "%%d"\n'
    .. 'L.D = "20% off, 50% chance, 5% damage"\n', clean)
  Lint.formatChecks("UI/Sample.lua", 'local addonName, ns = ...\nlocal a = s:match("(%d+)%.(%d+)")\n'
    .. 'local b = string.format(L.A, n)\nlocal c = string.format("%.2f ms", t)\n-- string.format("%d", n)\n'
    .. 'local d = tmpl:format("%d")\nlocal e = v:match("(%d+)"):format(x)\n', clean)
  eq(#clean, 0, "safe templates, escapes, patterns and comments are ignored; problems: " .. table.concat(clean, "; "))

  local files = Lint.addonFiles("## Interface: 1\n# Core\nCore\\A.lua\n\nUI\\B.lua\r\nUI\\C.xml\n")
  eq(#files, 2, "Lua files listed in a TOC")
  eq(files[2], "UI/B.lua", "second TOC file")
end)

---------------------------------------------------------------------------
-- Integer helpers

test("integer helpers: floor division, modulo, isqrt", function()
  local cases = {
    { 7, 2, 3, 1 }, { -7, 2, -4, 1 }, { 7, -2, -4, -1 }, { -7, -2, 3, -1 },
    { -8, 2, -4, 0 }, { 0, 5, 0, 0 }, { -1, 256, -1, 255 }, { -256, 256, -1, 0 },
    { -257, 256, -2, 255 }, { 4503599627370495, 3, 1501199875790165, 0 },
    { -4503599627370497, 7, -643371375338643, 4 },
  }
  for _, c in ipairs(cases) do
    eq(Int.floorDiv(c[1], c[2]), c[3], ("floorDiv(%d, %d)"):format(c[1], c[2]))
    eq(Int.floorMod(c[1], c[2]), c[4], ("floorMod(%d, %d)"):format(c[1], c[2]))
  end
  check(not pcall(Int.floorDiv, 1, 0), "division by zero must raise")

  local x = 12345
  for _ = 1, 20000 do
    x = (x * 48271) % 2147483647
    local a = (x - 1073741823) * 2048 + (x % 977)
    local b = (x % 65521) - 32760
    if b == 0 then b = 1 end
    local q = Int.floorDiv(a, b)
    local r = a - q * b
    if b > 0 then check(r >= 0 and r < b, "floorDiv remainder") else check(r <= 0 and r > b, "floorDiv remainder") end
  end

  for _, n in ipairs({ 0, 1, 2, 3, 4, 15, 16, 17, 99, 100, 101, 65535, 65536, 4294967295,
                       4294967296, 2 ^ 52 - 1, 2 ^ 52, 2 ^ 53 - 1 }) do
    local r = Int.isqrt(n)
    check(r * r <= n and (r + 1) * (r + 1) > n, "isqrt(" .. string.format("%.0f", n) .. ")")
  end
  for k = 0, 3000 do
    local sq = (k * 1000003) * (k * 1000003)
    if sq < 2 ^ 53 then
      eq(Int.isqrt(sq), k * 1000003, "isqrt of a square")
      if sq > 0 then eq(Int.isqrt(sq - 1), k * 1000003 - 1, "isqrt below a square") end
    end
  end
end)

test("integer helpers: byte order and sorted keys", function()
  check(Int.byteLess("A", "a"), "A < a")
  check(Int.byteLess("Z", "a"), "Z < a")
  check(Int.byteLess("ab", "abc"), "prefix first")
  check(not Int.byteLess("abc", "abc"), "irreflexive")
  check(Int.byteLess("\195\169", "\195\170"), "bytes above 127")
  local keys, n = Int.sortedKeys({ b = 1, [3] = 1, a = 1, [1] = 1, B = 1, [-2] = 1 })
  eq(n, 6, "key count")
  local got = {}
  for i = 1, n do got[i] = tostring(keys[i]) end
  eq(table.concat(got, " "), "-2 1 3 B a b", "key order")
  check(not pcall(Int.sortedKeys, { [0.5] = 1 }), "fractional key must raise")
  check(not pcall(Int.sortedKeys, { [true] = 1 }), "boolean key must raise")
end)

test("unit-vector table: committed literals match the generator and are exact", function()
  local p = io.popen("cd '" .. root:gsub("'", "'\\''") .. "' && " .. T.LUA .. " tools/gen_unitvec.lua")
  local generated = p:read("*a")
  p:close()
  check(#generated > 1000, "generator produced nothing")
  local f = assert(io.open(root .. "/KeystoneKeep/Sim/Int.lua", "rb"))
  local src = f:read("*a")
  f:close()
  check(src:find(generated, 1, true), "Int.lua does not contain the generator output verbatim")

  local UX, UY, U = Int.UX, Int.UY, Int.UNIT
  eq(U, 65536, "UNIT")
  local count = 0
  for _ in pairs(UX) do count = count + 1 end
  eq(count, 256, "UX entries")
  eq(UX[1], U, "direction 0 x")
  eq(UY[1], 0, "direction 0 y")
  for k = 0, 255 do
    local x, y = UX[k + 1], UY[k + 1]
    check(math.floor(x) == x and math.floor(y) == y, "integer entries")
    local j = (k + 64) % 256
    eq(UX[j + 1], -y, "quarter turn x at " .. k)
    eq(UY[j + 1], x, "quarter turn y at " .. k)
    local a = 2 * math.pi * k / 256
    check(math.abs(x - math.cos(a) * U) <= 0.5 + 1e-6, "x rounding at " .. k)
    check(math.abs(y - math.sin(a) * U) <= 0.5 + 1e-6, "y rounding at " .. k)
    local n = (k + 1) % 256
    check(x * UY[n + 1] - y * UX[n + 1] > 0, "counter-clockwise order at " .. k)
  end
end)

---------------------------------------------------------------------------
-- MRG32k3a

-- Exact-integer reference: only additions, comparisons and halving, so no
-- intermediate leaves the integers below 2^34.
local function addMod(x, y, m)
  local s = x + y
  if s >= m then s = s - m end
  return s
end

local function refMulMod(a, b, m)
  local r, x = 0, b % m
  a = a % m
  while a > 0 do
    local half = math.floor(a / 2)
    if a - half * 2 == 1 then r = addMod(r, x, m) end
    x = addMod(x, x, m)
    a = half
  end
  return r
end

local REF_M1, REF_M2 = 4294967087, 4294944443

local function refNext(s)
  local p1 = addMod(refMulMod(1403580, s[2], REF_M1), refMulMod(REF_M1 - 810728, s[1], REF_M1), REF_M1)
  local p2 = addMod(refMulMod(527612, s[6], REF_M2), refMulMod(REF_M2 - 1370589, s[4], REF_M2), REF_M2)
  s[1], s[2], s[3] = s[2], s[3], p1
  s[4], s[5], s[6] = s[5], s[6], p2
  if p1 > p2 then return p1 - p2 end
  return p1 - p2 + REF_M1
end

local function refMatMul(a, b, m)
  local c = {}
  for i = 0, 2 do
    for j = 1, 3 do
      local v = 0
      for k = 1, 3 do v = addMod(v, refMulMod(a[i * 3 + k], b[(k - 1) * 3 + j], m), m) end
      c[i * 3 + j] = v
    end
  end
  return c
end

local function refTwoPow(a, e, m)
  local b = a
  for _ = 1, e do b = refMatMul(b, b, m) end
  return b
end

local SEED12345 = { 12345, 12345, 12345, 12345, 12345, 12345 }
local SEED1 = { 1, 1, 1, 1, 1, 1 }

test("MRG32k3a matches an exact-integer reference", function()
  local s, r = rngState(SEED12345), rngState(SEED12345)
  for i = 1, 20000 do
    local z = Rng.nextZ(s, 0)
    eq(z, refNext(r), "draw " .. i)
  end
  sameWords(s, r, "state after 20000 draws")
  local w = rngState({ 4294967086, 4294967086, 4294967086, 4294944442, 4294944442, 4294944442 })
  local wr = rngState(w)
  for i = 1, 2000 do eq(Rng.nextZ(w, 0), refNext(wr), "extreme-state draw " .. i) end
end)

test("MRG32k3a jump matrices equal the transition matrix squared", function()
  local M1, M2 = Rng.M1, Rng.M2
  local a1p76 = refTwoPow(Rng.A1, 76, M1)
  local a2p76 = refTwoPow(Rng.A2, 76, M2)
  local a1p127 = refTwoPow(a1p76, 51, M1)
  local a2p127 = refTwoPow(a2p76, 51, M2)
  for i = 1, 9 do
    eq(Rng.A1P76[i], a1p76[i], "A1p76[" .. i .. "]")
    eq(Rng.A2P76[i], a2p76[i], "A2p76[" .. i .. "]")
    eq(Rng.A1P127[i], a1p127[i], "A1p127[" .. i .. "]")
    eq(Rng.A2P127[i], a2p127[i], "A2p127[" .. i .. "]")
  end
  local p = Rng.matPow(Rng.A1, 1000003, M1)
  local q = { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
  local base, n = Rng.A1, 1000003
  while n > 0 do
    if n % 2 == 1 then q = refMatMul(q, base, M1) end
    base = refMatMul(base, base, M1)
    n = math.floor(n / 2)
  end
  for i = 1, 9 do eq(p[i], q[i], "A1^1000003[" .. i .. "]") end
end)

-- Published output of L'Ecuyer's RngStreams test program (test2RngStream.res).
test("MRG32k3a matches the published RngStreams results", function()
  sameWords(Rng.jump(SEED12345, 1, 0),
    { 3692455944, 1366884236, 2968912127, 335948734, 4161675175, 475798818 }, "g2 initial state")
  local g3 = Rng.jump(SEED12345, 2, 0)
  sameWords(g3, { 1015873554, 1310354410, 2249465273, 994084013, 2912484720, 3876682925 }, "g3 initial state")

  local g1 = rngState(SEED12345)
  for _ = 1, 35 do Rng.nextZ(g1, 0) end
  sameWords(g1, { 1040577685, 3747037609, 277208355, 1712706441, 627445683, 2408037141 }, "g1 after 35 steps")
  near(u01(Rng.nextZ(g1, 0)), 0.07941673614985, 5e-14, "g1 draw 36")

  g1 = rngState(SEED12345)
  local sumi = 0
  for _ = 1, 35 do sumi = sumi + 1 + math.floor(10 * u01(Rng.nextZ(g1, 0))) end
  eq(sumi, 186, "sum of 35 RandInt(1, 10) from g1")

  -- The reference program draws once from g3 before this sum.
  local s = rngState(g3)
  Rng.nextZ(s, 0)
  local sum = 0
  for _ = 1, 100 do sum = sum + u01(Rng.nextZ(s, 0)) end
  near(sum, 53.98590159232, 5e-11, "sum of 100 draws of g3 after its first")

  s = rngState(g3)
  local first = { 0.7285097861965, 0.9655872822837, 0.9961841304801, 0.1149884161813, 0.9731454191297 }
  for i = 1, 5 do near(u01(Rng.nextZ(s, 0)), first[i], 5e-14, "g3 draw " .. i) end

  s = rngState(Rng.jump(g3, 0, 4))
  local fourth = { 0.1734545396358, 0.03286351608942, 0.2643169129682, 0.3059403602117, 0.5476303035177 }
  for i = 1, 5 do near(u01(Rng.nextZ(s, 0)), fourth[i], 5e-14, "g3 fourth substream draw " .. i) end

  s = rngState(Rng.jump(SEED12345, 1, 0))
  sum = 0
  for _ = 1, 100000 do
    -- RngStreams' increased precision: two draws per value.
    local u = u01(Rng.nextZ(s, 0)) + u01(Rng.nextZ(s, 0)) * 2 ^ -24
    if u >= 1 then u = u - 1 end
    sum = sum + u
  end
  near(sum, 50098.22414959, 5e-8, "sum of 100000 double-precision values from the start of g2")

  sameWords(Rng.jump(SEED1, 1, 0),
    { 2662865579, 741857976, 4206142246, 3352832365, 2519202871, 655500294 }, "Laplace stream")
  sameWords(Rng.jump(SEED1, 2, 0),
    { 3784663252, 802042081, 160569404, 3391851556, 2150317468, 54240022 }, "Galois stream")
  sameWords(Rng.jump(SEED1, 3, 0),
    { 3276123839, 3170955788, 1470482105, 884064067, 1017894425, 16401881 }, "Cantor stream")
end)

test("MRG32k3a: a run's stream words are the jump from the default seed, with or without its first words", function()
  local DEFAULT = { 12345, 12345, 12345, 12345, 12345, 12345 }
  for _, seed in ipairs({ 1, 7, 20261031, 1000003, 2147483646 }) do
    local first = Rng.firstWords(seed)
    sameWords(first, Rng.jump(DEFAULT, seed * Rng.PURPOSES, 0), "seed " .. seed .. ": its first words")
    local kept = { first[1], first[2], first[3], first[4], first[5], first[6] }
    for purpose = 1, Rng.PURPOSES do
      for _, index in ipairs({ 0, 1, 5, 31 }) do
        local what = "seed " .. seed .. ", purpose " .. purpose .. ", index " .. index
        local want = Rng.jump(DEFAULT, seed * Rng.PURPOSES + purpose - 1, index)
        local got = Rng.streamWords(seed, purpose, index, first)
        sameWords(got, want, what)
        sameWords(Rng.streamWords(seed, purpose, index), want, what .. ", no first words")
        check(got ~= first, what .. ": a table of its own")
      end
    end
    sameWords(first, kept, "seed " .. seed .. ": its first words left as they were")
  end
end)

test("MRG32k3a below(n) is exact and in range", function()
  local w = Sim.newRun(header(7))
  local h = Rng.find(w, Rng.COMBAT, 0)
  check(h > 0, "COMBAT stream exists")
  local s = w.rng.s
  local off = (h - 1) * 6
  for i = 1, 5000 do
    local n = (i % 7 == 0) and Rng.MAX_BELOW or (i % 1000) + 1
    local copy = { s[off + 1], s[off + 2], s[off + 3], s[off + 4], s[off + 5], s[off + 6] }
    local z = refNext(copy)
    local v = Rng.below(w, h, n)
    check(v >= 0 and v < n, "below in range")
    local p = (z - 1) * n
    check(p < 2 ^ 53, "product exact")
    check(v * Rng.M1 <= p and (v + 1) * Rng.M1 > p, "below is floor((z - 1) * n / m1)")
  end
  local streams = {}
  for i = 1, w.rng.n do
    local key = w.rng.purpose[i] .. ":" .. w.rng.index[i]
    check(not streams[key], "duplicate stream " .. key)
    streams[key] = true
  end
end)

---------------------------------------------------------------------------
-- Runs, determinism, snapshots

test("contract: newRun header, world fields and API", function()
  local w = Sim.newRun(header())
  eq(w.header.seed, HEADER.seed, "seed")
  eq(w.header.fmt, Sim.FMT, "fmt")
  eq(w.header.sim, Sim.SIM_VERSION, "sim")
  eq(w.header.content, Sim.contentHash(ns.Content.fixture), "content")
  eq(Sim.TICK_RATE, 20, "TICK_RATE")
  eq(w.arenaHalf, 25600, "arenaHalf")
  eq(w.status, "running", "status")
  eq(w.tick, 0, "tick")
  local e, t = w.ent, w.towerSlot
  check(e.alive[t] and e.team[t] == 1, "tower is a live keep entity")
  eq(e.x[t], 0, "tower x")
  eq(e.count, 1, "count")
  for _, f in ipairs({ "alive", "id", "kind", "team", "x", "y", "radius", "hp", "maxHp" }) do
    check(type(e[f]) == "table", "ent." .. f)
  end
  for _, bad in ipairs({
    { seed = 0, keystone = 1, class = "TEST" }, { seed = 2147483647, keystone = 1, class = "TEST" },
    { seed = 1.5, keystone = 1, class = "TEST" }, { seed = 1, keystone = 0, class = "TEST" },
    { seed = 1, keystone = 1, class = "" }, { seed = 1, keystone = 1 },
  }) do
    check(not pcall(Sim.newRun, bad), "bad header accepted")
  end
  check(Sim.newRun({ seed = 2147483646, keystone = 1, class = "TEST" }), "max seed")
  local input = header()
  Sim.newRun(input)
  eq(input.fmt, nil, "caller's header is not modified")
end)

test("inputs: queue, apply at next tick, log", function()
  local w = Sim.newRun(header())
  for _ = 1, 3 do Sim.step(w) end
  local before = w.testSum
  check(Sim.queueInput(w, "test", 5, nil), "queued")
  eq(w.testSum, before, "not applied before the tick")
  eq(w.inputLog.n, 1, "logged")
  eq(w.inputLog.tick[1], 3, "logged with the tick that applies it")
  eq(w.inputLog.kind[1], "test", "log kind")
  eq(w.inputLog.a[1], 5, "log a")
  eq(w.inputLog.b[1], nil, "log b")
  Sim.step(w)
  check(w.testSum ~= before, "applied")
  eq(w.queue.n, 0, "queue drained")
  check(not pcall(Sim.queueInput, w, "nope", 1, 2), "unknown kind")
  check(not pcall(Sim.queueInput, w, "test", 0.5, 2), "fractional argument")
  check(not pcall(Sim.queueInput, w, "test", 2 ^ 31, 2), "argument out of range")
  for _ = 1, World.QUEUE_MAX do Sim.queueInput(w, "test", 1, 1) end
  check(not Sim.queueInput(w, "test", 1, 1), "full queue refuses")
  Sim.fault(w)
  local tick = w.tick
  Sim.step(w)
  eq(w.tick, tick, "a faulted run does not step")
  check(not Sim.queueInput(w, "test", 1, 1), "no input after the run ends")

  -- A restore between two inputs of the same tick changes nothing.
  local ref, split = Sim.newRun(header(14)), Sim.newRun(header(14))
  for _ = 1, 30 do Sim.step(ref) Sim.step(split) end
  Sim.queueInput(ref, "test", 1, nil)
  Sim.queueInput(ref, "test", nil, 2)
  Sim.queueInput(split, "test", 1, nil)
  split = assert(Sim.restore(Sim.snapshot(split)))
  Sim.queueInput(split, "test", nil, 2)
  eq(Sim.snapshot(split), Sim.snapshot(ref), "queue and log after a mid-tick restore")
  for _ = 1, 100 do Sim.step(ref) Sim.step(split) end
  eq(Sim.hash(split), Sim.hash(ref), "hash after a mid-tick restore")
end)

test("golden replay: fixed seed and inputs", function()
  local w = runToEnd(Sim.newRun(header()), GOLDEN_INPUTS)
  local sim, fmt = w.header.sim, w.header.fmt
  w.header.sim, w.header.fmt = GOLDEN_SIM, GOLDEN_FMT
  local h = Sim.hash(w)
  w.header.sim, w.header.fmt = sim, fmt
  io.write(("     golden: status=%s ticks=%d hash=%d tower hp=%d\n"):format(w.status, w.tick, h, w.ent.hp[w.towerSlot]))
  eq(w.status, GOLDEN_STATUS, "status")
  eq(w.tick, GOLDEN_TICKS, "ticks")
  eq(h, GOLDEN_HASH, "hash")
  eq(w.inputLog.n, #GOLDEN_INPUTS, "inputs logged")
end)

test("determinism: same seed and inputs agree, other seeds differ", function()
  local a = runToEnd(Sim.newRun(header(99)), GOLDEN_INPUTS)
  local b = runToEnd(Sim.newRun(header(99)), GOLDEN_INPUTS)
  eq(Sim.hash(a), Sim.hash(b), "same seed")
  eq(a.tick, b.tick, "same length")
  local hashes = {}
  for _, seed in ipairs({ 1, 2, 3, 99, 100, 2147483646 }) do
    local w = Sim.newRun(header(seed))
    for _ = 1, 300 do Sim.step(w) end
    local h = Sim.hash(w)
    check(not hashes[h], "seeds " .. seed .. " and " .. tostring(hashes[h]) .. " collide")
    hashes[h] = seed
  end
  local c = runToEnd(Sim.newRun(header(99)), { { 5, "test", 3, 5 } })
  local d = runToEnd(Sim.newRun(header(99)), { { 5, "test", 3, 4 } })
  check(Sim.hash(c) ~= Sim.hash(d), "inputs change the hash")
end)

test("determinism: interleaved worlds match their solo runs", function()
  local soloA = Sim.hash(runToEnd(Sim.newRun(header(11)), GOLDEN_INPUTS))
  local soloB = Sim.hash(runToEnd(Sim.newRun(header(12)), {}))
  local a, b = Sim.newRun(header(11)), Sim.newRun(header(12))
  local ca = 1
  while a.status == "running" or b.status == "running" do
    ca = feed(a, GOLDEN_INPUTS, ca)
    Sim.step(a)
    Sim.step(b)
    Sim.step(b)
  end
  eq(Sim.hash(a), soloA, "world A")
  eq(Sim.hash(b), soloB, "world B")
end)

test("outcomes: a weak tower loses, a win ends with no enemy left", function()
  local w = Sim.newRun(header(5))
  w.ent.hp[w.towerSlot] = 60
  runToEnd(w)
  eq(w.status, "lost", "status")
  eq(w.ent.hp[w.towerSlot], 0, "tower hp")
  local tick = w.tick
  Sim.step(w)
  eq(w.tick, tick, "no step after the end")
  local lost = assert(Sim.restore(Sim.snapshot(w)))
  eq(lost.status, "lost", "a lost run restores as lost")
  eq(Sim.hash(lost), Sim.hash(w), "lost run hash after restore")
  Sim.step(lost)
  eq(lost.tick, tick, "a restored lost run does not step")
  local f = Sim.newRun(header(6))
  for _ = 1, 40 do Sim.step(f) end
  Sim.queueInput(f, "test", 1, 2)
  Sim.fault(f)
  local faulted = assert(Sim.restore(Sim.snapshot(f)))
  eq(faulted.status, "faulted", "a faulted run restores as faulted")
  Sim.step(faulted)
  eq(faulted.tick, 40, "a restored faulted run does not step")
  local g = runToEnd(Sim.newRun(header()), GOLDEN_INPUTS)
  if g.status == "won" then
    eq(g.enemyCount, 0, "enemies left")
    eq(g.sched.remaining, 0, "schedule left")
    local alive = 0
    for i = 1, g.ent.count do if g.ent.alive[i] and g.ent.team[i] == 2 then alive = alive + 1 end end
    eq(alive, 0, "live enemy slots")
  end
end)

test("snapshot: restore at many ticks continues bit-identically", function()
  local inputs = {
    { 10, "test", 1, 2 }, { 50, "test", 3, nil }, { 50, "test", nil, 4 }, { 51, "test", -5, -6 },
    { 333, "test", 7, 8 }, { 900, "test", 9, nil },
  }
  local horizon = 120
  local restores = 0
  for _, seed in ipairs({ 1, 42, 777, 2147483646 }) do
    local w = Sim.newRun(header(seed))
    local hashes, snaps, queued = {}, {}, {}
    hashes[0] = Sim.hash(w)
    local cursor = 1
    while w.status == "running" do
      local t = w.tick
      if t % 53 == 0 then snaps[t] = Sim.snapshot(w) end
      cursor = feed(w, inputs, cursor)
      if w.queue.n > 0 then queued[t] = Sim.snapshot(w) end
      Sim.step(w)
      hashes[w.tick] = Sim.hash(w)
    end
    local final, finalTick = hashes[w.tick], w.tick
    snaps[finalTick] = Sim.snapshot(w)

    local function continueFrom(str, t, alreadyQueued, toEnd)
      local r, err = Sim.restore(str)
      check(r, "restore failed: " .. tostring(err))
      eq(r.tick, t, "restored tick")
      if not alreadyQueued then eq(Sim.hash(r), hashes[t], "hash right after restore at " .. t) end
      local c = cursorFor(inputs, t)
      if alreadyQueued then
        while c <= #inputs and inputs[c][1] == t do c = c + 1 end
      end
      local stop = toEnd and RUN_LIMIT or t + horizon
      while r.status == "running" and r.tick < stop do
        if not (alreadyQueued and r.tick == t) then c = feed(r, inputs, c) end
        Sim.step(r)
        eq(Sim.hash(r), hashes[r.tick], ("seed %d, restored at %d, tick %d"):format(seed, t, r.tick))
      end
      restores = restores + 1
      return r
    end

    for t, str in pairs(snaps) do continueFrom(str, t, false, false) end
    for t, str in pairs(queued) do continueFrom(str, t, true, false) end
    local mid = continueFrom(snaps[53 * 3], 53 * 3, false, true)
    eq(mid.tick, finalTick, "full continuation length")
    eq(Sim.hash(mid), final, "full continuation hash")
    local ended = assert(Sim.restore(snaps[finalTick]))
    eq(ended.status, w.status, "terminal status survives")
    eq(Sim.hash(ended), final, "terminal hash")

    -- Chained restores every 25 ticks.
    local chain = Sim.newRun(header(seed))
    local c = 1
    while chain.status == "running" do
      if chain.tick % 25 == 0 then
        chain = assert(Sim.restore(Sim.snapshot(chain)))
        c = cursorFor(inputs, chain.tick)
      end
      c = feed(chain, inputs, c)
      if chain.queue.n > 0 then
        chain = assert(Sim.restore(Sim.snapshot(chain)))
      end
      Sim.step(chain)
    end
    eq(chain.tick, finalTick, "chained restore length, seed " .. seed)
    eq(Sim.hash(chain), final, "chained restore hash, seed " .. seed)
  end
  check(restores > 100, "restores exercised")
end, nil, 8)

test("snapshot: restore rebuilds the exact world and the same string", function()
  local w = Sim.newRun(header(31337))
  local cursor = 1
  for t = 1, 1400 do
    cursor = feed(w, GOLDEN_INPUTS, cursor)
    if t % 97 == 0 or w.status ~= "running" then
      local s = Sim.snapshot(w)
      local r = assert(Sim.restore(s))
      local ok, where = sameWorld(w, r)
      check(ok, "restored world differs at tick " .. w.tick .. ": " .. tostring(where))
      eq(Sim.snapshot(r), s, "re-snapshot at tick " .. w.tick)
      check(s:match("^[%w]+$"), "snapshot is alphanumeric")
    end
    if w.status ~= "running" then break end
    Sim.step(w)
  end
end)

test("snapshot: no fractional number anywhere, %.16g round trip", function()
  local w = Sim.newRun(header(4242))
  local cursor = 1
  local checked = 0
  while w.status == "running" do
    cursor = feed(w, GOLDEN_INPUTS, cursor)
    Sim.step(w)
    if w.tick % 150 == 0 or w.status ~= "running" then
      assertIntegers(w, "world")
      assertStoredRange(w)
      local saved = {
        run = { snapshot = Sim.snapshot(w), hash = Sim.hash(w), tick = w.tick },
        header = w.header,
      }
      assertIntegers(saved, "saved")
      local back = svRoundTrip(saved)
      eq(fp(back), fp(saved), "SavedVariables round trip")
      local r = assert(Sim.restore(back.run.snapshot))
      eq(Sim.hash(r), back.run.hash, "hash after a %.16g round trip")
      checked = checked + 1
    end
  end
  check(checked > 5, "checkpoints")
  -- The mimic does change fractional values, so the check above has teeth.
  local frac = svRoundTrip({ 12346533 / 8192, 0.1 + 0.2 })
  check(frac[1] ~= 12346533 / 8192 or frac[2] ~= 0.1 + 0.2, "mimic alters fractions")
end)

test("snapshot: corrupt or foreign input is rejected", function()
  local w = Sim.newRun(header())
  for _ = 1, 200 do Sim.step(w) end
  local s = Sim.snapshot(w)
  local function rejects(str, what)
    local r, err = Sim.restore(str)
    check(r == nil and type(err) == "string", what .. " was accepted")
  end
  rejects(nil, "nil")
  rejects(42, "a number")
  rejects("", "empty")
  rejects("XX" .. s:sub(3), "wrong prefix")
  rejects(s:sub(1, #s - 1), "truncated")
  rejects(s .. "A", "trailing data")
  rejects(s:sub(1, 40) .. "!" .. s:sub(42), "bad character")
  local tampered = 0
  for pos = 10, #s - 5, 13 do
    local c = s:sub(pos, pos)
    local swap = c:match("%l") and (c == "a" and "b" or "a") or (c == "A" and "B" or "A")
    local r = Sim.restore(s:sub(1, pos - 1) .. swap .. s:sub(pos + 1))
    check(r == nil, "tampered byte " .. pos .. " accepted")
    tampered = tampered + 1
  end
  check(tampered > 10, "tamper positions")

  local h = w.header
  h.fmt = Sim.FMT + 1
  local otherFmt = Sim.snapshot(w)
  h.fmt = Sim.FMT
  local _, err = Sim.restore(otherFmt)
  check(err and err:find("format"), "format error: " .. tostring(err))
  h.sim = Sim.SIM_VERSION + 1
  local otherSim = Sim.snapshot(w)
  h.sim = Sim.SIM_VERSION
  _, err = Sim.restore(otherSim)
  check(err and err:find("version"), "sim version error: " .. tostring(err))
  h.content = h.content + 1
  local otherContent = Sim.snapshot(w)
  h.content = h.content - 1
  _, err = Sim.restore(otherContent)
  check(err and err:find("content"), "content error: " .. tostring(err))
  check(Sim.restore(s), "the original still restores")
end)

test("snapshot: restore compiles only the set its class names", function()
  local w = Sim.newRun(header())
  for _ = 1, 120 do Sim.step(w) end
  local s = Sim.snapshot(w)
  -- Counts what restore compiles and hashes; the originals come back before
  -- any check can fail.
  local compile, contentHash = Sim.compile, Sim.contentHash
  local compiled, hashed = {}, 0
  Sim.compile = function(c)
    compiled[#compiled + 1] = c
    return compile(c)
  end
  Sim.contentHash = function(c)
    hashed = hashed + 1
    return contentHash(c)
  end
  local ok, r = pcall(Sim.restore, s)
  Sim.compile, Sim.contentHash = compile, contentHash
  check(ok and r, "restores: " .. tostring(r))
  eq(#compiled, 1, "sets compiled")
  check(compiled[1] == ns.Content.sets.TEST, "the set the class names")
  eq(hashed, 1, "sets hashed")
  eq(Sim.snapshot(r), s, "same snapshot")

  -- A caller's own compiled specs: no compile at all.
  local spec, asked = Sim.compile(ns.Content.sets.TEST), {}
  local cached = assert(Sim.restore(s, function(class)
    asked[#asked + 1] = class
    return spec
  end))
  eq(#asked, 1, "specOf calls")
  eq(asked[1], "TEST", "specOf class")
  check(cached.spec == spec, "the caller's spec")
  eq(Sim.snapshot(cached), s, "same snapshot from the caller's spec")
  local r2, err = Sim.restore(s, function() return nil end)
  check(r2 == nil and err and err:find("no content"), "specOf without a spec: " .. tostring(err))
  r2, err = Sim.restore(s, function() return Sim.compile(ns.Content.sets.FXBOLT) end)
  check(r2 == nil and err and err:find("other content"), "specOf with another spec: " .. tostring(err))

  -- A class with no set, and a class naming another set, with a valid
  -- checksum both times.
  local h = w.header
  h.class = "NOSUCHCLASS"
  local unknown = Sim.snapshot(w)
  h.class = "FXBOLT"
  local other = Sim.snapshot(w)
  h.class = "TEST"
  r2, err = Sim.restore(unknown)
  check(r2 == nil and err and err:find("no content"), "unknown class: " .. tostring(err))
  r2, err = Sim.restore(other)
  check(r2 == nil and err and err:find("other content"), "another class: " .. tostring(err))
  -- A set that does not compile fails the restore, not the caller.
  ok, r2, err = pcall(Sim.restore, s, function() error("broken content", 0) end)
  check(ok and r2 == nil and err == "broken content", "a broken set: " .. tostring(err))
end)

-- The class a set key belongs to: the longest class key it starts with
-- (SHAMAN for SHAMANTREE and SHAMAN_ULT1), or nil for the test sets.
local function ownerOf(key)
  local best
  for _, class in ipairs(ns.Content.classes) do
    if key:sub(1, #class) == class and (not best or #class > #best) then best = class end
  end
  return best
end

-- Each set key, run 40 ticks, snapshot and restored under its own key.
local function restoresUnderItsKey(keys)
  for _, key in ipairs(keys) do
    local w = Sim.newRun({ seed = 5, keystone = 1, class = key })
    for _ = 1, 40 do Sim.step(w) end
    local s = Sim.snapshot(w)
    local r, err = Sim.restore(s)
    check(r, key .. ": " .. tostring(err))
    eq(r.header.class, key, key .. " class")
    eq(Sim.snapshot(r), s, key .. " snapshot")
  end
end

test("snapshot: every registered test set restores under its own class", function()
  local keys, n = {}, 0
  for _, key in ipairs(sortedKeysAny(ns.Content.sets)) do
    n = n + 1
    if not ownerOf(key) then keys[#keys + 1] = key end
  end
  check(n > 10, "sets registered: " .. n)
  restoresUnderItsKey(keys)
end, nil, 3)

T.eachClass("its set and every set registered under its key restore under their own class", function(class)
  local keys = {}
  for _, key in ipairs(sortedKeysAny(ns.Content.sets)) do
    if ownerOf(key) == class then keys[#keys + 1] = key end
  end
  check(keys[1] == class, class .. " is registered")
  restoresUnderItsKey(keys)
end)

---------------------------------------------------------------------------
-- Content, events, grid

test("content hash: covers the sim data only, canonical and strict", function()
  local fresh = Loader.load(root)
  eq(fresh.Sim.contentHash(fresh.Content.fixture), Sim.contentHash(ns.Content.fixture), "two loads agree")
  local base = Sim.contentHash(ns.Content.fixture)
  local function copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, item in pairs(v) do t[k] = copy(item) end
    return t
  end
  local c = copy(ns.Content.fixture)
  eq(Sim.contentHash(c), base, "a copy hashes the same")
  c.tower.hp = c.tower.hp + 1
  check(Sim.contentHash(c) ~= base, "a sim change changes the hash")
  c = copy(ns.Content.fixture)
  c.enemies[1].hp = 1.5
  check(not pcall(Sim.contentHash, c), "fractional content rejected")
  c = copy(ns.Content.fixture)
  c.enemies[1].name = "Swarmer"
  check(not pcall(Sim.contentHash, c), "text in the sim part rejected")
  for kind, v in pairs(ns.Content.visual) do
    check(Int.isInt(kind), "visual kind")
    for _, f in ipairs({ "r", "g", "b", "size" }) do check(Int.isInt(v[f]), "visual " .. f) end
    for _, f in ipairs({ "fanX", "fanY" }) do check(v[f] == nil or Int.isInt(v[f]), "visual " .. f) end
    check(v.hidden == nil or v.hidden == true, "visual hidden")
  end
  for id, v in pairs(ns.Content.areaVisual) do
    check(Int.isInt(id), "area visual id")
    for _, f in ipairs({ "r", "g", "b" }) do check(Int.isInt(v[f]), "area visual " .. f) end
  end
end)

test("events: kinds, order, fixed capacity", function()
  local w = Sim.newRun(header())
  local seen = { spawn = 0, hit = 0, death = 0, shot = 0 }
  local first
  local cursor = 1
  while w.status == "running" do
    cursor = feed(w, GOLDEN_INPUTS, cursor)
    Sim.step(w)
    Sim.drainEvents(w, function(kind, a, b, x, y)
      check(seen[kind], "unknown event kind " .. tostring(kind))
      seen[kind] = seen[kind] + 1
      first = first or { kind, a }
      check(Int.isInt(a) and Int.isInt(b) and Int.isInt(x) and Int.isInt(y), "integer payload")
    end)
    eq(w.events.n, 0, "drained")
  end
  eq(first[1], "spawn", "first event")
  eq(first[2], 1, "tower id")
  for k, n in pairs(seen) do check(n > 0, "no " .. k .. " event") end

  local hashBefore = Sim.hash(w)
  for i = 1, World.EVENT_CAP + 10 do World.pushEvent(w, "hit", i, 0, 0, 0) end
  eq(w.events.n, World.EVENT_CAP, "capacity")
  local firstA, count = nil, 0
  Sim.drainEvents(w, function(_, a) firstA = firstA or a; count = count + 1 end)
  eq(count, World.EVENT_CAP, "drained count")
  eq(firstA, 11, "oldest dropped")
  eq(Sim.hash(w), hashBefore, "events never reach the state")
end)

test("events: draining or not never changes the run", function()
  local never, every, sometimes = Sim.newRun(header(321)), Sim.newRun(header(321)), Sim.newRun(header(321))
  local ca, cb, cc, x = 1, 1, 1, 1
  local function sink() end
  while never.status == "running" do
    ca = feed(never, GOLDEN_INPUTS, ca)
    cb = feed(every, GOLDEN_INPUTS, cb)
    cc = feed(sometimes, GOLDEN_INPUTS, cc)
    Sim.step(never)
    Sim.step(every)
    Sim.step(sometimes)
    Sim.drainEvents(every, sink)
    x = (x * 48271) % 2147483647
    if x % 5 == 0 then Sim.drainEvents(sometimes, sink) end
    local h = Sim.hash(never)
    eq(Sim.hash(every), h, "drained every tick, tick " .. never.tick)
    eq(Sim.hash(sometimes), h, "drained now and then, tick " .. never.tick)
  end
  eq(every.status, never.status, "status")
  -- A crowded world overflows the undrained buffer.
  local full, drained = Sim.newRun(header(322)), Sim.newRun(header(322))
  for _, w in ipairs({ full, drained }) do
    w.ent.hp[w.towerSlot] = 1000000000
    for i = 1, 300 do World.spawnEnemy(w, (i % 3) + 1, (i * 29) % 256) end
  end
  for _ = 1, 1000 do
    Sim.step(full)
    Sim.step(drained)
    Sim.drainEvents(drained, sink)
  end
  check(full.events.dropped > 0, "the undrained buffer overflowed")
  eq(Sim.hash(full), Sim.hash(drained), "overflowing buffer")
end)

test("grid: nearest-enemy query matches a brute-force scan", function()
  local w = Sim.newRun(header(77))
  w.ent.hp[w.towerSlot] = 1000000000
  for i = 0, 400 do World.spawnEnemy(w, (i % 3) + 1, (i * 37) % 256) end
  local x = 1
  for step = 1, 300 do
    Sim.step(w)
    World.rebuildGrid(w)
    for _ = 1, 4 do
      x = (x * 48271) % 2147483647
      local qx = (x % 40000) - 20000
      local qy = (math.floor(x / 40000) % 40000) - 20000
      local range = (x % 70) * 256 + 256
      local best, bd, bid = 0, 0, 0
      local e = w.ent
      for s = 1, e.count do
        if e.alive[s] and e.team[s] == 2 then
          local dx, dy = e.x[s] - qx, e.y[s] - qy
          local d = dx * dx + dy * dy
          if d <= range * range and (best == 0 or d < bd or (d == bd and e.id[s] < bid)) then
            best, bd, bid = s, d, e.id[s]
          end
        end
      end
      eq(Sim.Target.nearest(w, qx, qy, 0, range, 0, 0, 0, 0, nil, 0), best, "nearest at step " .. step)
    end
  end
end)

---------------------------------------------------------------------------
-- Effects: content sets that exercise every chunk-1 primitive

local D = Sim.Defs
local NEAREST = { filter = D.F_ANY, score = D.S_NEAREST }
local FX_SWARM, FX_BRUTE, FX_ELITE, FX_BOSS = 2, 3, 4, 5

local function fxContent(towerAbilities, mods)
  return {
    rules = { spawnRadius = 100, armorK = 100 },
    unit = 100,
    tower = { kind = 1, x = 0, y = 0, radius = 8, hp = 2000000, armor = 0,
      abilities = towerAbilities, mods = mods },
    abilities = {
      { id = 1, act = D.ACT_STRIKE, cd = 20, range = 60, school = D.NATURE,
        tags = D.TAG_SPELL + D.TAG_LIGHTNING, power = 10000, sel = { NEAREST } },
      { id = 2, act = D.ACT_CHAIN, cd = 60, range = 60, school = D.NATURE,
        tags = D.TAG_SPELL + D.TAG_LIGHTNING, power = 10000, jumps = 3, jumpRange = 20,
        falloff = 3000, sel = { NEAREST } },
      { id = 3, act = D.ACT_STRIKE, cd = 60, range = 60, school = D.FIRE,
        tags = D.TAG_SPELL + D.TAG_SHOCK, power = 5000, status = 1,
        sel = { { filter = D.F_LACKS, score = D.S_NEAREST, param = 1 }, NEAREST } },
      { id = 4, act = D.ACT_STRIKE, cd = 100, range = 60, school = D.FIRE, tags = D.TAG_SPELL,
        power = 30000, vsMark = D.MARK_FLAME, vsBp = 2000,
        sel = { { filter = D.F_ELITE, score = D.S_NEAREST },
          { filter = D.F_MARK, score = D.S_HPMAX, param = D.MARK_FLAME }, NEAREST } },
      { id = 5, act = D.ACT_STRIKE, cd = 80, range = 60, school = D.FROST,
        tags = D.TAG_SPELL + D.TAG_SHOCK, power = 10000, status = 2, slowBp = 5000,
        slowTicks = 160, sel = { NEAREST } },
      { id = 6, act = D.ACT_AREA, cd = 40, school = D.NATURE, tags = D.TAG_TOTEM,
        radius = 25, slowBp = 5000, slowTicks = 60, rootTicks = 100 },
      { id = 7, act = D.ACT_AREA, cd = 400, school = D.NATURE, tags = D.TAG_TOTEM,
        power = 5000, radius = 20, stunTicks = 60 },
      { id = 8, act = D.ACT_FIELD, cd = 600, school = D.NATURE,
        tags = D.TAG_SPELL + D.TAG_ULT + D.TAG_FIELD, power = 60000 },
    },
    statuses = {
      { id = 1, period = 20, power = 1500, duration = 240, school = D.FIRE, mark = D.MARK_FLAME },
      { id = 2, duration = 160, school = D.FROST, mark = D.MARK_FLAME },
    },
    enemies = {
      { kind = FX_SWARM, hp = 300, armor = 0, radius = 2, speed = 160, damage = 6, cooldown = 20, range = 0 },
      { kind = FX_BRUTE, hp = 2000, armor = 60, radius = 4, speed = 80, damage = 25, cooldown = 30, range = 0 },
      { kind = FX_ELITE, hp = 3000, armor = 20, radius = 4, speed = 100, damage = 30, cooldown = 30,
        range = 45, flags = D.FLAG_ELITE },
      { kind = FX_BOSS, hp = 40000, armor = 40, radius = 6, speed = 60, damage = 80, cooldown = 40,
        range = 0, flags = D.FLAG_BOSS },
    },
    waves = {
      { at = 0, groups = { { enemy = FX_SWARM, count = 40, every = 6, delay = 0 } } },
      { at = 300, groups = {
        { enemy = FX_SWARM, count = 60, every = 4, delay = 0 },
        { enemy = FX_ELITE, count = 3, every = 60, delay = 20 },
        { enemy = FX_BRUTE, count = 6, every = 30, delay = 40 },
      } },
      { at = 700, groups = {
        { enemy = FX_BOSS, count = 1, every = 1, delay = 0 },
        { enemy = FX_SWARM, count = 80, every = 3, delay = 10 },
      } },
    },
  }
end

ns.Content.sets.FXALL = fxContent({ 1, 2, 3, 4, 5, 6, 7, 8 })
ns.Content.sets.FXBOLT = fxContent({ 1 })
ns.Content.sets.FXHASTE = fxContent({ 1 }, {
  { stat = D.M_HASTE, tag = D.TAG_LIGHTNING, value = 5000 },
  { stat = D.M_DAMAGE, school = D.NATURE, value = 2000 },
  { stat = D.M_VS_ELITE, value = 1000 },
})
ns.Content.sets.FXCRIT = fxContent({ 1 }, { { stat = D.M_CRIT, value = 9500 } })

-- The fixture with a tower that kills fast, for slot-reuse tests.
ns.Content.sets.CROWD = deepCopy(ns.Content.fixture)
ns.Content.sets.CROWD.unit = 100
ns.Content.sets.CROWD.abilities[1].cd = 1

-- The effect fixture plus casters, keep buffs, counters and abilities 9-13
-- for the triggers: 9 interrupt, 10 melee swing, 11 and 12 passive bolts
-- (Maelstrom, Lightning Shield), 13 a buff ultimate.
local FX_CASTER, FX_MENDER, FX_LICH = 6, 7, 8
local function fxTrig(towerAbilities, triggers, mods)
  local c = fxContent(towerAbilities, mods)
  c.tower.triggers = triggers
  local ab = c.abilities
  ab[9] = { id = 9, act = D.ACT_INTERRUPT, cd = 120, range = 60, school = D.NATURE, tags = D.TAG_SPELL,
    power = 5000, lockTicks = 60 }
  ab[10] = { id = 10, act = D.ACT_STRIKE, cd = 20, range = 60, school = D.PHYSICAL,
    tags = D.TAG_MELEE + D.TAG_SWING, power = 10000, sel = { NEAREST } }
  ab[11] = { id = 11, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.NATURE,
    tags = D.TAG_SPELL + D.TAG_LIGHTNING, power = 20000, sel = { NEAREST } }
  ab[12] = { id = 12, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60, school = D.NATURE,
    tags = D.TAG_SPELL + D.TAG_LIGHTNING, power = 5000, sel = { NEAREST } }
  ab[13] = { id = 13, act = D.ACT_BUFF, cd = 400, school = D.NATURE, tags = D.TAG_SPELL + D.TAG_ULT, buff = 1 }
  c.buffs = {
    { id = 1, duration = 200, ultimate = 1, mods = { { stat = D.M_DAMAGE, value = 10000 } } },
    { id = 2, duration = 300, charges = 3, consumeTag = D.TAG_SWING,
      mods = { { stat = D.M_HASTE, tag = D.TAG_MELEE, value = 3000 } } },
  }
  c.counters = {
    { id = 1, cap = 5, decay = 200 },
    { id = 2, cap = 3, start = 3, refill = 100 },
  }
  local en = c.enemies
  en[5] = { kind = FX_CASTER, hp = 2000, armor = 0, radius = 3, speed = 100, damage = 10, cooldown = 20,
    range = 40, castKind = D.CAST_BOLT, castTicks = 30, castEvery = 60, castPower = 200 }
  en[6] = { kind = FX_MENDER, hp = 1500, armor = 0, radius = 3, speed = 100, damage = 5, cooldown = 20,
    range = 40, castKind = D.CAST_HEAL, castTicks = 30, castEvery = 60, castPower = 500, castRange = 30 }
  en[7] = { kind = FX_LICH, hp = 30000, armor = 40, radius = 6, speed = 60, damage = 60, cooldown = 40,
    range = 40, flags = D.FLAG_BOSS, castKind = D.CAST_BOLT, castTicks = 40, castEvery = 80, castPower = 400 }
  local w2, w3 = c.waves[2].groups, c.waves[3].groups
  w2[#w2 + 1] = { enemy = FX_CASTER, count = 4, every = 50, delay = 30 }
  w2[#w2 + 1] = { enemy = FX_MENDER, count = 3, every = 70, delay = 60 }
  w3[#w3 + 1] = { enemy = FX_LICH, count = 1, every = 1, delay = 200 }
  return c
end

local NOCRIT = { { stat = D.M_CRIT, value = -500 } }
local OVERLOAD = { on = D.ON_CAST, ability = 1, noEcho = 1, effect = D.EFF_ECHO, a = 10, b = 5000 }
local WINDFURY = { on = D.ON_HIT, ability = 10, icd = 60, noEcho = 1, effect = D.EFF_EXTRA, b = 2, c = 10000 }
local MAELSTROM = { on = D.ON_HIT, tag = D.TAG_MELEE, effect = D.EFF_COUNTER, a = 1, b = 1, c = 11 }
local SURGE = { on = D.ON_DOT, status = 1, effect = D.EFF_RESET, a = 4 }
local FLURRY = { on = D.ON_CRIT, tag = D.TAG_MELEE, effect = D.EFF_BUFF, a = 2 }
local SHIELD = { on = D.ON_HIT_TAKEN, effect = D.EFF_ZAP, a = 2, b = 12 }
local RECURSE = { on = D.ON_HIT, ability = 1, effect = D.EFF_EXTRA, b = 1, c = 10000 }

local function withChance(t, chance)
  local c = deepCopy(t)
  c.chance = chance
  return c
end

-- The trigger content plus allies: four totems (101-104), the Stoneclaw
-- placeable (105, ability 26), wolves (201, summoned by 28) and the three
-- Shaman ultimates (29 Chain Lightning, 30 Rage of the Farseer, 31 Call of
-- the Elements with its fresh drop 32 and final burst 33). Also passive
-- zap areas (34 stuns, 35 hits), a screen-wide damage over time (36), an
-- ultimate buff of crits and elite damage (5) and a large counter (3).
local COTE_DROP = { on = D.ON_CAST, ability = 31, effect = D.EFF_EXTRA, a = 32, b = 1, c = 10000 }
local function fxAlly(towerAbilities, totems, opts)
  opts = opts or {}
  local c = fxTrig(towerAbilities, opts.triggers, opts.mods or NOCRIT)
  local ab = c.abilities
  local function add(t) ab[#ab + 1] = t end
  local TOTEM = D.TAG_TOTEM
  add({ id = 20, act = D.ACT_STRIKE, cd = 30, range = 50, school = D.FIRE, tags = D.TAG_SPELL + TOTEM,
    power = 6000, sel = { NEAREST } })
  add({ id = 22, act = D.ACT_AREA, cd = 40, radius = 25, school = D.NATURE, tags = TOTEM,
    slowBp = 5000, slowTicks = 40 })
  add({ id = 23, act = D.ACT_AREA, cd = 1000, radius = 20, school = D.NATURE, tags = TOTEM,
    power = 5000, stunTicks = 60, delay = 40 })
  add({ id = 24, act = D.ACT_AREA, cd = 200, radius = 25, school = D.FIRE, tags = D.TAG_SPELL,
    origin = D.FIRE_ELEM, power = 15000 })
  add({ id = 25, act = D.ACT_AREA, cd = 40, radius = 30, school = D.NATURE, tags = TOTEM, tauntTicks = 300 })
  add({ id = 26, act = D.ACT_PLACE, cd = 900, range = 80, school = D.NATURE, ward = 105 })
  add({ id = 27, act = D.ACT_STRIKE, cd = 20, range = 4, school = D.PHYSICAL, tags = D.TAG_MELEE + D.TAG_PET,
    power = 6000, tauntTicks = 60, sel = { NEAREST } })
  add({ id = 28, act = D.ACT_SUMMON, cd = 900, school = D.NATURE, tags = D.TAG_SPELL, pet = 201, count = 2,
    petCap = 2 })
  add({ id = 29, act = D.ACT_FIELD, cd = 1, school = D.NATURE, tags = D.TAG_SPELL + D.TAG_ULT + D.TAG_FIELD,
    power = 60000, rankOf = 2 })
  add({ id = 30, act = D.ACT_BUFF, cd = 1, school = D.NATURE, tags = D.TAG_SPELL + D.TAG_ULT, buff = 3 })
  add({ id = 31, act = D.ACT_BUFF, cd = 1, school = D.NATURE, tags = D.TAG_SPELL + D.TAG_ULT, buff = 4 })
  add({ id = 32, act = D.ACT_TOTEMS, passive = 1, cd = 1, school = D.NATURE, tags = TOTEM })
  add({ id = 33, act = D.ACT_TOTEMS, passive = 1, cd = 1, school = D.FIRE, tags = D.TAG_SPELL + D.TAG_ULT,
    power = 15000, radius = 25, fixedRank = 4 })
  add({ id = 34, act = D.ACT_AREA, passive = 1, cd = 1, radius = 30, school = D.NATURE, stunTicks = 1 })
  add({ id = 35, act = D.ACT_AREA, passive = 1, cd = 1, radius = 12, school = D.NATURE, power = 1000 })
  add({ id = 36, act = D.ACT_FIELD, cd = 600, school = D.FIRE, tags = D.TAG_SPELL, status = 1 })
  c.buffs[3] = { id = 3, duration = 400, ultimate = 1, mods = { { stat = D.M_HASTE, value = 5000 } } }
  c.buffs[4] = { id = 4, duration = 400, ultimate = 1, rankTo = 4, rankTag = TOTEM, endAbility = 33 }
  c.buffs[5] = { id = 5, duration = 400, ultimate = 1, mods = { { stat = D.M_CRIT, value = 10000 },
    { stat = D.M_CRIT_MULT, value = 5000 }, { stat = D.M_VS_ELITE, value = 10000 } } }
  c.counters[3] = { id = 3, cap = 1000 }
  c.wards = {
    { id = 101, kind = 20, hpBp = 1000, life = 600, elem = D.FIRE_ELEM, abilities = { 20 } },
    { id = 102, kind = 21, hpBp = 1000, life = 300, elem = D.EARTH, abilities = { 22 } },
    { id = 103, kind = 22, hpBp = 1000, life = 600, elem = D.WATER, mods = { { stat = D.M_HASTE, value = 1500 } } },
    { id = 104, kind = 23, hpBp = 1000, life = 41, elem = D.AIR, redrop = 400, abilities = { 23 } },
    { id = 105, kind = 24, hpBp = 2500, life = 300, radius = 3, abilities = { 25 } },
  }
  c.pets = { { id = 201, kind = 30, hp = 400, speed = 200, reach = 3, life = 300, abilities = { 27 } } }
  c.tower.totems = totems
  c.tower.placeable = opts.placeable
  c.tower.ultimate = opts.ultimate
  if opts.quiet then c.waves = { { at = 100000, groups = { { enemy = FX_SWARM, count = 1, every = 1, delay = 0 } } } } end
  return c
end
local TOTEMS = { 101, 102, 103, 104 }

ns.Content.sets.FXTOTEM = fxAlly({ 1, 24 }, TOTEMS, { quiet = true })
ns.Content.sets.FXPLACE = fxAlly({ 1 }, nil, { placeable = 26, quiet = true })
ns.Content.sets.FXPET = fxAlly({ 1, 28 }, nil, { quiet = true })
ns.Content.sets.FXULTCL = fxAlly({ 1, 2 }, nil, { ultimate = 29, quiet = true })
ns.Content.sets.FXULTFS = fxAlly({ 1 }, nil, { ultimate = 30, quiet = true })
ns.Content.sets.FXULTCE = fxAlly({ 1, 32, 33 }, TOTEMS, { ultimate = 31, triggers = { COTE_DROP }, quiet = true })
local function zap(b) return { { on = D.ON_HIT_TAKEN, effect = D.EFF_ZAP, a = 2, b = b } } end
ns.Content.sets.FXZAPSTUN = fxAlly({ 1, 34 }, nil, { triggers = zap(34), quiet = true })
ns.Content.sets.FXZAPGRID = fxAlly({ 1, 35 }, nil, { triggers = zap(35), quiet = true })
ns.Content.sets.FXDOTBOSS = fxAlly({ 1, 3, 36 }, nil, { quiet = true })
ns.Content.sets.FXFIELDCOUNT = fxAlly({ 1, 8 }, nil, {
  triggers = { { on = D.ON_HIT, ability = 8, effect = D.EFF_COUNTER, a = 3, b = 1 } }, quiet = true })
ns.Content.sets.FXSELFRESET = fxTrig({ 1 }, { { on = D.ON_HIT, ability = 1, effect = D.EFF_RESET, a = 1 } }, NOCRIT)
ns.Content.sets.FXALLY = fxAlly({ 1, 2, 3, 4, 5, 6, 9, 10, 11, 12, 13, 24, 28, 32, 33 }, TOTEMS, {
  placeable = 26, ultimate = 31, mods = {},
  triggers = { withChance(OVERLOAD, 4000), withChance(WINDFURY, 2500), MAELSTROM, withChance(SURGE, 3000),
    FLURRY, SHIELD, COTE_DROP },
})

local function abilityById(c, id)
  for _, a in ipairs(c.abilities) do
    if a.id == id then return a end
  end
end

-- FXALLY, heavier: a fragile taunting Earth totem that dies and drops
-- again, an echo on a Searing totem row (delays on rows that get freed), a
-- kill trigger on Mana Spring, wolves past their cap and a placeable on a
-- short cooldown that replaces its live ward.
do
  local c = fxAlly({ 1, 2, 3, 4, 5, 6, 9, 10, 11, 12, 13, 24, 28, 32, 33 }, TOTEMS, {
    placeable = 26, ultimate = 31, mods = {},
    triggers = { withChance(OVERLOAD, 4000), withChance(WINDFURY, 2500), MAELSTROM, withChance(SURGE, 3000),
      FLURRY, SHIELD, COTE_DROP },
  })
  abilityById(c, 28).cd, abilityById(c, 28).petCap = 120, 3
  abilityById(c, 26).cd = 100
  c.wards[2].abilities, c.wards[2].hpBp = { 22, 25 }, 20
  c.wards[1].triggers = { { on = D.ON_CAST, ability = 20, noEcho = 1, effect = D.EFF_ECHO, a = 15, b = 5000 } }
  c.wards[3].triggers = { { on = D.ON_KILL, effect = D.EFF_BUFF, a = 2, icd = 30 } }
  c.pets[1].hp = 150
  ns.Content.sets.FXALLY2 = c
end

-- The totem burst (33) alone, with a doubled radius or a cap of one.
ns.Content.sets.FXBURST = fxAlly({ 1, 33 }, TOTEMS, { quiet = true })
ns.Content.sets.FXBURSTWIDE = fxAlly({ 1, 33 }, TOTEMS, { quiet = true,
  mods = { NOCRIT[1], { stat = D.M_RADIUS, tag = D.TAG_ULT, value = 10000 } } })
do
  local c = fxAlly({ 1, 33 }, TOTEMS, { quiet = true })
  abilityById(c, 33).cap = 1
  ns.Content.sets.FXBURSTONE = c
end

-- Cards over the ally content: the three starters (Chain Lightning,
-- Windfury Weapon, Searing Totem), spells, totems (Magma shares the Fire
-- slot with Searing), talents and stats, and eight waves 200 ticks apart.
-- Lava Surge shares Lava Burst's icon; Windfury Weapon excludes Windfury
-- Totem.
local CARD = { CL = 421, WF = 8232, SEAR = 3599, FS = 8050, LB = 408490, FRS = 8056, NOVA = 408341,
  EB = 2484, MS = 5675, CAP = 192058, MAGMA = 8190, LO = 408438, SURGE = 77756, FURY = 16089,
  FENGUS = 22817, JUJU = 16322, WFT = 8512, MAEL = 408498 }
local function fxCards()
  local c = fxAlly({ 1, 9 }, nil, { placeable = 26, ultimate = 29 })
  local S, T, ST = D.CARD_SPELL, D.CARD_TALENT, D.CARD_STAT
  c.abilities[#c.abilities + 1] = { id = 37, act = D.ACT_AREA, cd = 40, radius = 20, school = D.FIRE,
    tags = D.TAG_TOTEM, power = 4000 }
  c.wards[#c.wards + 1] = { id = 106, kind = 25, hpBp = 1000, life = 400, elem = D.FIRE_ELEM, abilities = { 37 } }
  c.cards = {
    { id = CARD.CL, kind = S, family = 1, starter = 1, icon = 136015, abilities = { 2 } },
    { id = CARD.WF, kind = S, family = 2, starter = 1, icon = 136018, abilities = { 10 }, triggers = { WINDFURY } },
    { id = CARD.SEAR, kind = S, family = 3, starter = 1, icon = 135825, ward = 101 },
    { id = CARD.FS, kind = S, family = 1, icon = 135813, abilities = { 3 } },
    { id = CARD.LB, kind = S, family = 1, icon = 237582, abilities = { 4 } },
    { id = CARD.FRS, kind = S, family = 1, icon = 135849, abilities = { 5 } },
    { id = CARD.NOVA, kind = S, family = 3, icon = 135824, abilities = { 24 } },
    { id = CARD.EB, kind = S, family = 3, icon = 136102, ward = 102 },
    { id = CARD.MS, kind = S, family = 3, icon = 136053, ward = 103 },
    { id = CARD.CAP, kind = S, family = 3, icon = 136013, ward = 104 },
    { id = CARD.MAGMA, kind = S, family = 3, icon = 135826, ward = 106 },
    { id = CARD.LO, kind = T, family = 1, rarity = 2, icon = 136050, maxPicks = 3, needs = D.TAG_LIGHTNING,
      triggers = { withChance(OVERLOAD, 1000) } },
    { id = CARD.SURGE, kind = T, family = 1, rarity = 3, icon = 237582, needs = D.TAG_SHOCK,
      triggers = { withChance(SURGE, 800) } },
    { id = CARD.FURY, kind = T, family = 1, rarity = 4, icon = 135830,
      mods = { { stat = D.M_CRIT_MULT, value = 5000 } } },
    { id = CARD.FENGUS, kind = ST, icon = 136109, maxPicks = 5, mods = { { stat = D.M_DAMAGE, value = 600 } } },
    { id = CARD.JUJU, kind = ST, icon = 134319, maxPicks = 5, mods = { { stat = D.M_HASTE, value = 600 } } },
    { id = CARD.WFT, kind = T, family = 2, icon = 136114, excludes = { CARD.WF },
      mods = { { stat = D.M_HASTE, tag = D.TAG_MELEE, value = 1000 } } },
    { id = CARD.MAEL, kind = T, family = 2, rarity = 2, icon = 237584, needs = D.TAG_MELEE, abilities = { 11 },
      triggers = { MAELSTROM } },
  }
  c.waves = {}
  for w = 1, 8 do
    c.waves[w] = { at = (w - 1) * 200, groups = { { enemy = FX_SWARM, count = 8 + 2 * w, every = 8, delay = 0 } } }
  end
  c.waves[8].groups[2] = { enemy = FX_ELITE, count = 2, every = 40, delay = 30 }
  return c
end
ns.Content.sets.FXCARDS = fxCards()
local dry = fxCards()
dry.cards = { { id = CARD.FENGUS, kind = D.CARD_STAT, icon = 136109, mods = { { stat = D.M_DAMAGE, value = 600 } } } }
ns.Content.sets.FXDRY = dry

ns.Content.sets.FXSHORT = fxContent({ 3 }, { { stat = D.M_DURATION, value = -15000 } })
ns.Content.sets.FXLONG = fxContent({ 3 }, { { stat = D.M_DURATION, value = 5000 },
  { stat = D.M_DAMAGE, tag = D.TAG_PERIODIC, value = 10000 } })
ns.Content.sets.FXRANGE = fxContent({ 1, 6 }, { { stat = D.M_RANGE, value = 10 },
  { stat = D.M_RADIUS, value = 2000 } })
ns.Content.sets.FXCRITX = fxContent({ 1 }, { { stat = D.M_CRIT, value = 9500 },
  { stat = D.M_CRIT_MULT, value = 5000 } })
local capped = fxContent({ 1, 7 })
capped.abilities[7].cap = 1
ns.Content.sets.FXCAP = capped
local floor = fxContent({ 2 })
floor.abilities[2].power, floor.abilities[2].falloff, floor.abilities[2].jumps = 100, 6000, 4
ns.Content.sets.FXFLOOR = floor
local seven = fxContent({ 1 })
for i = 3, 7 do seven.statuses[i] = { id = i, duration = 100 } end
ns.Content.sets.FXSEVEN = seven

ns.Content.sets.FXCAST = fxTrig({ 1 }, nil, NOCRIT)
ns.Content.sets.FXECHO = fxTrig({ 1 }, { OVERLOAD }, NOCRIT)
ns.Content.sets.FXWIND = fxTrig({ 10 }, { WINDFURY }, NOCRIT)
ns.Content.sets.FXWINDHALF = fxTrig({ 10 }, { withChance(WINDFURY, 5000) }, NOCRIT)
ns.Content.sets.FXDEPTH = fxTrig({ 1 }, { RECURSE }, NOCRIT)
ns.Content.sets.FXMAEL = fxTrig({ 10, 11 }, { MAELSTROM }, NOCRIT)
ns.Content.sets.FXSURGE = fxTrig({ 3, 4 }, { SURGE }, NOCRIT)
ns.Content.sets.FXBUFF = fxTrig({ 10, 13 }, { FLURRY }, { { stat = D.M_CRIT, tag = D.TAG_MELEE, value = 9500 } })
ns.Content.sets.FXSHIELD = fxTrig({ 1, 12 }, { SHIELD }, NOCRIT)
ns.Content.sets.FXTRIG = fxTrig({ 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13 }, {
  withChance(OVERLOAD, 4000), withChance(WINDFURY, 2500), MAELSTROM, withChance(SURGE, 3000), FLURRY, SHIELD,
})

local function fxRun(class, seed)
  return Sim.newRun({ seed = seed or 7, keystone = 1, class = class })
end

-- Spawns enemy spec e and parks it at (x, y) arena units, standing still.
local function park(w, e, x, y)
  local s = World.spawnEnemy(w, e, 0)
  local ent = w.ent
  ent.x[s], ent.y[s] = x * 256, y * 256
  ent.dist[s] = 0
  ent.speed[s] = 0
  return s
end

local function abilityRow(w, id)
  local a = w.spec.abilityIndex[id]
  for r = 1, w.abl.n do
    if w.abl.state[r] ~= 0 and w.abl.spec[r] == a then return r end
  end
  return Sim.Abil.add(w, a, w.towerSlot, 1)
end

-- Marks every live enemy's phase of this tick as run, as when abilities
-- fire in a step.
local function afterEnemies(w)
  local ent = w.ent
  for i = 1, ent.orderN do w.cache.acted[ent.order[i]] = w.tick + 1 end
end

-- Fires ability id once from the tower, after the enemy phase, and returns
-- its hit events.
local function fireOnce(w, id)
  afterEnemies(w)
  World.rebuildGrid(w)
  Sim.drainEvents(w, function() end)
  local fired = Sim.Abil.fire(w, abilityRow(w, id))
  local hits = {}
  Sim.drainEvents(w, function(kind, a, b, x, y, v)
    if kind == "hit" then hits[#hits + 1] = { src = a, tgt = b, amount = math.floor(v / 2), crit = v % 2 } end
  end)
  return fired, hits
end

local function idOf(w, s) return w.ent.id[s] end

-- Runs fn and returns the hit events it pushed.
local function hitsOf(w, fn)
  Sim.drainEvents(w, function() end)
  fn()
  local hits = {}
  Sim.drainEvents(w, function(kind, a, b, x, y, v)
    if kind == "hit" then hits[#hits + 1] = { src = a, tgt = b, amount = math.floor(v / 2), crit = v % 2 } end
  end)
  return hits
end

-- Runs the enemy phase for n ticks.
local function act(w, n)
  for _ = 1, n do
    Sim.Enemy.act(w)
    w.tick = w.tick + 1
  end
end

local function buffRow(w, b)
  for r = 1, World.BUF_MAX do
    if w.buf.state[r] ~= 0 and w.buf.spec[r] == b then return r end
  end
  return 0
end

test("effects: damage pipeline, rank, modifiers, armor and crit draws", function()
  local w = fxRun("FXBOLT")
  local a = park(w, 1, 30, 0)
  local rngBefore = fp(w.rng.s)
  local fired, hits = fireOnce(w, 1)
  check(fired, "bolt fired")
  eq(#hits, 1, "one hit")
  eq(hits[1].tgt, idOf(w, a), "nearest target")
  local crits, total = 0, 0
  -- Unit 100, power 100%: 100 per hit, 150 on a crit.
  check(hits[1].amount == 100 or hits[1].amount == 150, "base hit " .. hits[1].amount)
  check(fp(w.rng.s) ~= rngBefore, "a 5% crit chance draws")
  w.abl.rank[abilityRow(w, 1)] = 3
  for _ = 1, 400 do
    w.ent.hp[a] = 1000000
    local _, h = fireOnce(w, 1)
    total = total + 1
    if h[1].crit == 1 then
      crits = crits + 1
      eq(h[1].amount, 255, "rank 3 crit: 170 x 1.5")
    else
      eq(h[1].amount, 170, "rank 3: +35% per rank")
    end
  end
  check(crits > 5 and crits < 40, "about 5% crits: " .. crits .. "/" .. total)

  local m = fxRun("FXHASTE")
  local brute = park(m, 2, 30, 0)
  local _, hb = fireOnce(m, 1)
  -- +20% Nature, armor 60 with K 100: 120 -> 120 - floor((120*60+60+99)/160) = 75.
  if hb[1].crit == 0 then eq(hb[1].amount, 75, "modifier then armor") end
  local elite = park(m, 3, 10, 0)
  local _, he = fireOnce(m, 1)
  eq(he[1].tgt, idOf(m, elite), "elite is nearer")
  -- 120 x 1.1 = 132, armor 20: 132 - floor((132*20+20+99)/120) = 110.
  if he[1].crit == 0 then eq(he[1].amount, 110, "vs elite bonus") end

  local c = fxRun("FXCRIT")
  park(c, 1, 30, 0)
  local _, hc = fireOnce(c, 1)
  eq(hc[1].crit, 1, "10000 bp crit")
  local before = fp(c.rng.s)
  fireOnce(c, 1)
  eq(fp(c.rng.s), before, "a certain crit draws nothing")
end)

test("effects: chain bounces with falloff, area and field", function()
  local w = fxRun("FXBOLT")
  local a = park(w, 1, 30, 0)
  local b = park(w, 1, 45, 0)
  local far = park(w, 1, 30, 30)
  local c = park(w, 1, 60, 5)
  local fired, hits = fireOnce(w, 2)
  check(fired, "chain fired")
  eq(#hits, 3, "three targets")
  eq(hits[1].tgt, idOf(w, a), "first: nearest")
  eq(hits[2].tgt, idOf(w, b), "second: nearest to the first")
  eq(hits[3].tgt, idOf(w, c), "third: nearest to the second, not hit yet")
  local base = { 100, 70, 49 }
  for i = 1, 3 do
    local exp = base[i]
    if hits[i].crit == 1 then exp = math.floor(exp * 15000 / 10000) end
    eq(hits[i].amount, exp, "jump " .. i .. " damage")
  end
  for _, h in ipairs(hits) do check(h.tgt ~= idOf(w, far), "out of jump range") end
  for i = 1, 16 do eq(w.cache.chain[i], 0, "chain scratch cleared") end

  local z = fxRun("FXBOLT")
  local inside = { park(z, 1, 10, 0), park(z, 1, -15, 10), park(z, 2, 0, -19) }
  local out = park(z, 1, 21, 0)
  fired, hits = fireOnce(z, 7)
  check(fired, "area fired")
  eq(#hits, 3, "three inside radius 20")
  for _, h in ipairs(hits) do check(h.tgt ~= idOf(z, out), "outside the radius") end
  for _, s in ipairs(inside) do eq(z.ent.stunUntil[s], z.tick + 61, "stunned from the next enemy phase") end
  eq(z.ent.stunUntil[out], 0, "not stunned outside")
  local empty = fxRun("FXBOLT")
  check(not fireOnce(empty, 7), "an area with nobody inside waits")

  local f = fxRun("FXBOLT")
  local boss = park(f, 4, 50, 0)
  local swarm = park(f, 1, -50, 0)
  f.ent.hp[swarm] = 1000000
  fired, hits = fireOnce(f, 8)
  check(fired, "field fired")
  eq(#hits, 2, "every enemy")
  for _, h in ipairs(hits) do
    local mult = h.crit == 1 and 15000 or 10000
    local raw = math.floor(600 * mult / 10000)
    if h.tgt == idOf(f, boss) then
      -- Screen-wide damage deals 25% to a boss, then armor 40.
      local scaled = math.floor(raw * 2500 / 10000)
      eq(h.amount, scaled - math.floor((scaled * 40 + 40 + 99) / 140), "boss takes 25%")
    else
      eq(h.amount, raw, "full damage to the rest")
    end
  end
end)

test("effects: statuses tick, refresh, mark and evict", function()
  local w = fxRun("FXBOLT")
  local a = park(w, 2, 30, 0)
  w.ent.armor[a] = 0
  local b = park(w, 1, 40, 0)
  w.ent.hp[a], w.ent.hp[b] = 1000000, 1000000
  local _, hits = fireOnce(w, 3)
  eq(hits[1].tgt, idOf(w, a), "flame shock: nearest without it")
  check(Sim.Target.hasStatus(w, a, 1), "status applied")
  check(Sim.Target.hasMark(w, a, D.MARK_FLAME), "marked")
  _, hits = fireOnce(w, 3)
  eq(hits[1].tgt, idOf(w, b), "second cast skips the marked one")
  _, hits = fireOnce(w, 3)
  eq(hits[1].tgt, idOf(w, a), "all marked: falls back to the nearest")

  -- 15% of 100 every 20 ticks for 240 ticks: 12 ticks of 15.
  local t = fxRun("FXBOLT")
  local s = park(t, 1, 30, 0)
  t.ent.hp[s] = 1000000
  fireOnce(t, 3)
  local hp0 = t.ent.hp[s]
  local ticks = 0
  for _ = 1, 300 do
    Sim.Status.run(t)
    t.tick = t.tick + 1
  end
  ticks = (hp0 - t.ent.hp[s]) / 15
  eq(ticks, 12, "dot ticks over the duration")
  check(not Sim.Target.hasStatus(t, s, 1), "expired")
  eq(t.ent.stDue[s], 0, "nothing due")

  -- Six entries, then the one ending first is evicted.
  local e = fxRun("FXBOLT")
  local x = park(e, 1, 30, 0)
  for i = 1, 6 do Sim.Effect.applyStatus(e, x, 2, 0, 100 + i) end
  local base = (x - 1) * World.STATUS_SLOTS
  eq(e.st.endAt[base + 1], e.tick + 106, "refresh in place")
  Sim.Effect.applyStatus(e, x, 1, 5, 50)
  eq(e.st.spec[base + 1], 2, "same spec kept one entry")
  eq(e.st.spec[base + 2], 1, "next empty entry")
  for k = 3, 6 do Sim.Effect.applyStatus(e, x, 1 + (k % 2), 1, 10 * k) end
  local used = 0
  for k = base + 1, base + 6 do if e.st.spec[k] ~= 0 then used = used + 1 end end
  eq(used, 2, "two specs, two entries")
end)

test("effects: selector stages, lava burst marks and frost shock", function()
  local w = fxRun("FXBOLT")
  local near = park(w, 1, 20, 0)
  local big = park(w, 2, 40, 0)
  w.ent.armor[big] = 0
  local small = park(w, 1, 30, 0)
  w.ent.hp[near], w.ent.hp[big], w.ent.hp[small] = 100000, 100000, 100000
  local _, hits = fireOnce(w, 4)
  eq(hits[1].tgt, idOf(w, near), "no elite, no mark: nearest")
  Sim.Effect.applyStatus(w, small, 1, 1, 200)
  Sim.Effect.applyStatus(w, big, 2, 0, 200)
  w.ent.hp[small] = 200000
  _, hits = fireOnce(w, 4)
  eq(hits[1].tgt, idOf(w, small), "marked with the most health")
  local exp = math.floor(30000 * 12000 / 10000 / 100)
  if hits[1].crit == 0 then eq(hits[1].amount, 360, "+20% on a marked target") end
  local elite = park(w, 3, 55, 0)
  w.ent.hp[elite] = 100000
  _, hits = fireOnce(w, 4)
  eq(hits[1].tgt, idOf(w, elite), "elites first")

  local f = fxRun("FXBOLT")
  local r = park(f, 1, 30, 0)
  f.ent.hp[r] = 100000
  fireOnce(f, 5)
  eq(f.ent.slowBp[r], 5000, "frost shock slows")
  eq(f.ent.slowUntil[r], f.tick + 161, "for its duration")
  check(Sim.Target.hasMark(f, r, D.MARK_FLAME), "and counts as a flame mark")
end)

test("effects: control rules, immunity and bosses", function()
  local w = fxRun("FXBOLT")
  local e = park(w, 1, 10, 0)
  local boss = park(w, 4, -10, 0)
  fireOnce(w, 6)
  eq(w.ent.rootUntil[e], w.tick + 101, "rooted for the next 100 enemy phases")
  eq(w.ent.immuneUntil[e], w.tick + 141, "immune 2 s after the root")
  eq(w.ent.slowBp[boss], 2500, "a slow on a boss is halved")
  eq(w.ent.rootUntil[boss], 0, "a boss is never rooted")
  w.tick = w.tick + 120
  fireOnce(w, 7)
  eq(w.ent.stunUntil[e], 0, "no stun while immune")
  eq(w.ent.stunUntil[boss], 0, "a boss is never stunned")
  w.tick = w.tick + 30
  fireOnce(w, 7)
  eq(w.ent.stunUntil[e], w.tick + 61, "stunned once immunity ends")

  -- A stunned enemy neither moves nor attacks; a rooted one attacks.
  local m = fxRun("FXBOLT")
  local s = World.spawnEnemy(m, 1, 0)
  m.ent.dist[s] = m.ent.stop[s]
  m.ent.stunUntil[s] = 50
  local hp = m.ent.hp[m.towerSlot]
  for _ = 1, 40 do Sim.Enemy.act(m) m.tick = m.tick + 1 end
  eq(m.ent.hp[m.towerSlot], hp, "stunned: no attack")
  m.ent.stunUntil[s] = 0
  m.ent.rootUntil[s] = 1000
  Sim.Enemy.act(m)
  check(m.ent.hp[m.towerSlot] < hp, "rooted: still attacks")
  local mover = World.spawnEnemy(m, 1, 64)
  m.ent.rootUntil[mover] = m.tick + 10
  local d0 = m.ent.dist[mover]
  Sim.Enemy.act(m)
  eq(m.ent.dist[mover], d0, "rooted: does not move")
  m.ent.rootUntil[mover] = 0
  m.ent.slowBp[mover], m.ent.slowUntil[mover] = 5000, m.tick + 10
  Sim.Enemy.act(m)
  eq(m.ent.dist[mover], d0 - 80, "slowed: half speed")
end)

test("effects: haste shortens cooldowns exactly", function()
  local function fires(class)
    local w = fxRun(class)
    local s = park(w, 1, 30, 0)
    local n = 0
    for _ = 1, 600 do
      w.ent.hp[s] = 1000000
      World.rebuildGrid(w)
      Sim.Abil.run(w)
      Sim.drainEvents(w, function(kind) if kind == "shot" then n = n + 1 end end)
      w.tick = w.tick + 1
    end
    return n
  end
  eq(fires("FXBOLT"), 30, "cooldown 20: 30 casts in 600 ticks")
  eq(fires("FXHASTE"), 45, "+50% lightning haste: 45 casts")
end)

test("effects: a full run with every primitive is deterministic and restores exactly", function()
  local a = fxRun("FXALL", 5)
  while a.status == "running" and a.tick < RUN_LIMIT do Sim.step(a) end
  local b = fxRun("FXALL", 5)
  while b.status == "running" and b.tick < RUN_LIMIT do Sim.step(b) end
  eq(Sim.hash(a), Sim.hash(b), "same seed, same run")
  check(a.status == "won" or a.status == "lost", "the run ends: " .. a.status)
  io.write(("     fx run: status=%s ticks=%d\n"):format(a.status, a.tick))

  local seen, hashes, snaps = {}, {}, {}
  local w = fxRun("FXALL", 6)
  while w.status == "running" and w.tick < RUN_LIMIT do
    if w.tick % 131 == 37 then snaps[w.tick] = Sim.snapshot(w) end
    Sim.step(w)
    if w.tick % 10 == 0 or w.status ~= "running" then hashes[w.tick] = Sim.hash(w) end
    Sim.drainEvents(w, function(kind) seen[kind] = true end)
  end
  for _, k in ipairs({ "shot", "arc", "area", "status", "control", "hit", "death" }) do
    check(seen[k], "event " .. k)
  end
  local final, restores = w.tick, 0
  for t, str in pairs(snaps) do
    local back = assert(Sim.restore(str))
    eq(Sim.snapshot(back), str, "re-snapshot at " .. t)
    local stop = t + 120
    while back.status == "running" and back.tick < stop do
      Sim.step(back)
      local h = hashes[back.tick]
      if h then eq(Sim.hash(back), h, "restored at " .. t .. ", tick " .. back.tick) end
    end
    restores = restores + 1
  end
  check(restores >= 5, "restores: " .. restores)
  local mid = fxRun("FXALL", 6)
  while mid.tick < 400 do Sim.step(mid) end
  local ok, where = sameWorld(mid, assert(Sim.restore(Sim.snapshot(mid))))
  check(ok, "restored world differs: " .. tostring(where))
  eq(final, w.tick, "length")
end)

test("effects: control holds exactly its ticks; slow precedence", function()
  local w = fxRun("FXBOLT")
  local E = Sim.Effect
  local s = World.spawnEnemy(w, 1, 0)
  afterEnemies(w)
  E.applyControl(w, s, 0, 0, 0, 3, 0)
  w.tick = w.tick + 1
  local d0 = w.ent.dist[s]
  act(w, 3)
  eq(w.ent.dist[s], d0, "a 3-tick stun holds the next three enemy phases")
  act(w, 1)
  eq(w.ent.dist[s], d0 - 160, "then the enemy moves")
  local s2 = World.spawnEnemy(w, 1, 64)
  afterEnemies(w)
  E.applyControl(w, s2, 5000, 1, 0, 0, 0)
  w.tick = w.tick + 1
  local d2 = w.ent.dist[s2]
  act(w, 1)
  eq(w.ent.dist[s2], d2 - 80, "a 1-tick slow holds one phase")
  act(w, 1)
  eq(w.ent.dist[s2], d2 - 240, "then full speed")

  local s3 = World.spawnEnemy(w, 1, 128)
  afterEnemies(w)
  E.applyControl(w, s3, 3000, 50, 0, 0, 0)
  E.applyControl(w, s3, 5000, 10, 0, 0, 0)
  eq(w.ent.slowBp[s3], 5000, "the stronger slow wins")
  eq(w.ent.slowUntil[s3], w.tick + 11, "with its own end")
  E.applyControl(w, s3, 5000, 40, 0, 0, 0)
  eq(w.ent.slowUntil[s3], w.tick + 41, "equal strength: the longer")
  E.applyControl(w, s3, 2000, 100, 0, 0, 0)
  eq(w.ent.slowBp[s3], 5000, "a weaker slow is ignored while one holds")
end)

test("effects: modifier stats, caps, the chain floor, durations and eviction", function()
  local r = fxRun("FXRANGE")
  local e = park(r, 1, 65, 0)
  check(fireOnce(r, 1), "+10 range reaches 70")
  check(not fireOnce(fxRun("FXBOLT"), 1), "no target in range without it")
  local e2 = park(r, 1, -28, 0)
  fireOnce(r, 6)
  check(r.ent.rootUntil[e2] > r.tick, "+20% radius: 25 -> 30")
  eq(r.ent.rootUntil[e], 0, "still outside the radius")

  local c = fxRun("FXCRITX")
  park(c, 1, 30, 0)
  local _, hc = fireOnce(c, 1)
  eq(hc[1].amount, 200, "a certain crit at x2")

  local l = fxRun("FXLONG")
  local le = park(l, 1, 30, 0)
  local _, hl = fireOnce(l, 3)
  eq(hl[1].amount, 50, "a periodic modifier leaves the direct hit alone")
  local base = (le - 1) * World.STATUS_SLOTS + 1
  eq(l.st.value[base], 30, "and doubles the tick: 15 x 2")
  eq(l.st.endAt[base], l.tick + 360, "+50% duration")
  local t0 = l.tick
  l.tick = t0 + 5
  fireOnce(l, 3)
  eq(l.st.nextAt[base], t0 + 20, "a refresh keeps the tick phase")
  eq(l.st.endAt[base], l.tick + 360, "and sets a new end")

  local sh = fxRun("FXSHORT")
  local se = park(sh, 1, 30, 0)
  fireOnce(sh, 3)
  check(Sim.Target.hasStatus(sh, se, 1), "a duration cut to nothing still applies")
  sh.tick = sh.tick + 1
  Sim.Status.run(sh)
  check(not Sim.Target.hasStatus(sh, se, 1), "and lasts one tick")
  eq(sh.ent.stDue[se], 0, "nothing left due")

  local cw = fxRun("FXCAP")
  park(cw, 1, 0, -18)
  local near = park(cw, 1, 0, 5)
  local _, hcap = fireOnce(cw, 7)
  eq(#hcap, 1, "the cap holds")
  eq(hcap[1].tgt, idOf(cw, near), "the nearest inside the area, wherever the grid lists it")

  local f = fxRun("FXFLOOR")
  for i = 0, 3 do park(f, 1, 30 + i * 10, 0) end
  local _, hf = fireOnce(f, 2)
  eq(#hf, 4, "every jump of a weak chain hits")
  for i = 1, 4 do eq(hf[i].amount, 1, "for at least 1") end

  local v = fxRun("FXSEVEN")
  local ve = park(v, 1, 30, 0)
  local vb = (ve - 1) * World.STATUS_SLOTS
  local ends = { 50, 40, 60, 40, 70, 80 }
  for p = 1, 6 do Sim.Effect.applyStatus(v, ve, p, 0, ends[p]) end
  Sim.Effect.applyStatus(v, ve, 7, 0, 10)
  eq(v.st.spec[vb + 2], 7, "the entry that ends first goes, ties to the lower entry")
  eq(v.st.spec[vb + 4], 4, "the other one that ends at 40 stays")
end)

test("content: compile rejects abilities that cannot work", function()
  local function rejects(edit, what)
    local c = fxContent({ 1 })
    edit(c)
    local ok, err = pcall(Sim.compile, c)
    check(not ok, what .. " was accepted")
    return err
  end
  rejects(function(c) c.abilities[4].sel[2].param = nil end, "a mark stage without a mark")
  rejects(function(c) c.abilities[4].sel[2].param = 3 end, "a mark stage with two marks")
  rejects(function(c) c.abilities[3].sel[1].param = nil end, "a lacks stage without a status")
  rejects(function(c) c.tower.mods = { { stat = D.M_DAMAGE, tag = 6, value = 100 } } end, "a two-bit modifier tag")
  rejects(function(c) c.abilities[1].range = nil end, "a strike without range")
  rejects(function(c) c.abilities[6].radius = nil end, "an area without radius")
  rejects(function(c) c.abilities[2].jumpRange = nil end, "a chain without jump range")
  rejects(function(c) c.abilities[1].tags = D.TAG_SPELL + D.TAG_FIELD end, "a field tag on a strike")
  local function trig(t) return function(c) c.tower.triggers = { t } end end
  rejects(trig({ on = D.ON_CAST, effect = D.EFF_ECHO, a = 0, b = 5000 }), "an echo without delay")
  rejects(trig({ on = D.ON_CAST, effect = D.EFF_ECHO, a = 10, b = 0 }), "an echo without power")
  rejects(trig({ on = D.ON_HIT, effect = D.EFF_EXTRA, b = 1, c = 0 }), "an extra attack without power")
  rejects(function(c)
    local mods = {}
    for i = 1, World.MOD_MAX + 1 do mods[i] = { stat = D.M_DAMAGE, value = i } end
    c.buffs = { { id = 1, duration = 10, mods = mods } }
  end, "more modifiers than the list holds")
  local c = fxContent({ 1 })
  c.abilities[8].tags = D.TAG_SPELL
  check(Int.hasBit(Sim.compile(c).abilities[8].tags, D.TAG_FIELD), "a field act gets the field tag")
end)

test("content: compile rejects allies that cannot work", function()
  local function base() return fxAlly({ 1, 28 }, TOTEMS, { placeable = 26, quiet = true }) end
  local function rejects(edit, msg)
    local c = base()
    edit(c)
    local ok, err = pcall(Sim.compile, c)
    check(not ok, msg .. ": accepted")
    eq(err, msg, "the rule that fires")
  end
  check(pcall(Sim.compile, base()), "the base content compiles")
  rejects(function(c) abilityById(c, 28).count = 3 end, "a summon outnumbers its cap")
  rejects(function(c) abilityById(c, 28).pet = nil end, "a summon needs a pet")
  rejects(function(c) abilityById(c, 26).ward = nil end, "a placeable needs a ward")
  rejects(function(c) abilityById(c, 20).origin = D.FIRE_ELEM end, "only an area has an origin")
  rejects(function(c) c.wards[1].hpBp = 10001 end, "content field hpBp out of range")
  rejects(function(c) c.wards[5].mods = { { stat = D.M_HASTE, value = 100 } } end,
    "only a totem's modifiers and triggers count")
  rejects(function(c) c.wards[5].elem = D.AIR end, "a placed ward has no element")
  rejects(function(c) c.pets[1].reach = 5 end, "a pet stops beyond its ability's range")
  rejects(function(c) c.tower.placeable = 20 end, "the placeable must be a place act")
  rejects(function(c) c.tower.totems = { 105 } end, "a starting totem needs an element")
  rejects(function(c) c.tower.totems = { 101, 101 } end, "two starting totems share an element")
  rejects(function(c) c.wards[1].kind = c.pets[1].kind end, "duplicate content kind")
  rejects(function(c) c.wards[1].trip = 10 end, "a mine needs both a trip radius and a life once tripped")
  rejects(function(c) c.wards[1].tripLife = 10 end, "a mine needs both a trip radius and a life once tripped")
  rejects(function(c) c.wards[1].trip, c.wards[1].tripLife, c.wards[1].abilities = 10, 5, nil end,
    "a mine needs an ability to hold")
  rejects(function(c) c.wards[4].trip, c.wards[4].tripLife = 20, 40 end, "a mine leaves before its fuse ends")
  local mine = base()
  mine.wards[4].trip, mine.wards[4].tripLife = 20, 41
  check(pcall(Sim.compile, mine), "a fuse one tick shorter than the life")
end)

test("triggers: enemy casts, interrupts and heals", function()
  local w = fxRun("FXCAST")
  local t = w.towerSlot
  local s = park(w, 5, 30, 0)
  local hp = w.ent.hp[t]
  local t0 = w.tick
  act(w, 1)
  eq(w.ent.castEnd[s], t0 + 30, "a caster in position starts its cast")
  act(w, 29)
  eq(w.ent.hp[t], hp, "no attack while casting")
  act(w, 1)
  eq(w.ent.hp[t], hp - 200, "the bolt lands")
  eq(w.ent.castEnd[s], 0, "cast over")
  eq(w.ent.castCd[s], 60, "cast cooldown")

  w.ent.castCd[s] = 0
  act(w, 1)
  check(w.ent.castEnd[s] > 0, "casting again")
  local fired, hits = fireOnce(w, 9)
  check(fired, "interrupt fired")
  eq(#hits, 1, "the interrupt hits")
  eq(hits[1].tgt, idOf(w, s), "on the caster")
  eq(w.ent.castEnd[s], 0, "cast cancelled")
  eq(w.ent.lockUntil[s], w.tick + 61, "locked out for 60 enemy phases")
  eq(w.ent.castCd[s], 60, "cast cooldown starts over")
  w.ent.castCd[s] = 0
  act(w, 1)
  eq(w.ent.castEnd[s], 0, "no cast while locked out")
  check(not fireOnce(w, 9), "no interrupt without a cast")

  -- The cast that ends first, ties by the lower id.
  local a = park(w, 5, 20, 0)
  local b = park(w, 5, 20, 5)
  w.ent.castEnd[a], w.ent.castEnd[b] = w.tick + 20, w.tick + 5
  local _, hb = fireOnce(w, 9)
  eq(hb[1].tgt, idOf(w, b), "the cast that ends first")
  w.ent.castEnd[a], w.ent.castEnd[b] = w.tick + 9, w.tick + 9
  w.ent.lockUntil[b] = 0
  local _, ha = fireOnce(w, 9)
  eq(ha[1].tgt, idOf(w, a), "a tie goes to the lower id")

  -- A stun cancels a cast, a root does not; on a boss either cancels it,
  -- except from an ultimate.
  local c = fxRun("FXCAST")
  local c1 = park(c, 5, 20, 0)
  local c2 = park(c, 5, -20, 0)
  local lich = park(c, 7, 0, 20)
  act(c, 1)
  check(c.ent.castEnd[c1] > 0 and c.ent.castEnd[c2] > 0 and c.ent.castEnd[lich] > 0, "all three cast")
  Sim.Effect.applyControl(c, c1, 0, 0, 0, 20, 0)
  eq(c.ent.castEnd[c1], 0, "a stun cancels the cast")
  Sim.Effect.applyControl(c, c2, 0, 0, 20, 0, 0)
  check(c.ent.castEnd[c2] > 0, "a root does not")
  Sim.Effect.applyControl(c, lich, 0, 0, 0, 20, D.TAG_SPELL + D.TAG_ULT)
  check(c.ent.castEnd[lich] > 0, "an ultimate never stops a boss")
  Sim.Effect.applyControl(c, lich, 0, 0, 20, 0, 0)
  eq(c.ent.castEnd[lich], 0, "a root cancels a boss's cast")
  eq(c.ent.rootUntil[lich], 0, "without rooting it")

  -- A healer casts only when someone in range is hurt, and heals the most
  -- hurt, up to its maximum.
  local h = fxRun("FXCAST")
  local mender = park(h, 6, 20, 0)
  act(h, 1)
  eq(h.ent.castEnd[mender], 0, "nobody hurt: no heal")
  local x = park(h, 1, 30, 0)
  local y = park(h, 1, 35, 0)
  local far = park(h, 1, 20, 40)
  h.ent.hp[x], h.ent.hp[y], h.ent.hp[far] = 200, 100, 10
  act(h, 1)
  check(h.ent.castEnd[mender] > 0, "heal cast started")
  act(h, 30)
  eq(h.ent.hp[y], 300, "the most hurt in range, capped at its maximum")
  eq(h.ent.hp[x], 200, "one heal per cast")
  eq(h.ent.hp[far], 10, "out of range")
end)

test("triggers: echoes, extra attacks, chance draws and the depth cap", function()
  local w = fxRun("FXECHO")
  local s = park(w, 1, 30, 0)
  w.ent.hp[s] = 100000
  local _, hits = fireOnce(w, 1)
  eq(#hits, 1, "the cast hits once now")
  eq(w.delay.n, 1, "one echo waits")
  eq(w.delay.at[1], w.tick + 10, "ten ticks later")
  w.tick = w.tick + 9
  eq(#hitsOf(w, function() Sim.Trigger.runDelays(w) end), 0, "not before its tick")
  w.tick = w.tick + 1
  local echo = hitsOf(w, function() Sim.Trigger.runDelays(w) end)
  eq(#echo, 1, "the echo hits")
  eq(echo[1].amount, 50, "at half power")
  eq(w.delay.n, 0, "an echo does not echo")
  fireOnce(w, 1)
  Sim.Effect.damage(w, w.towerSlot, s, 1000000, 0)
  w.tick = w.tick + 10
  eq(#hitsOf(w, function() Sim.Trigger.runDelays(w) end), 0, "an echo on a dead target fizzles")
  eq(w.delay.n, 0, "and is gone")

  local f = fxRun("FXWIND")
  local e = park(f, 1, 30, 0)
  f.ent.hp[e] = 100000
  local rng = fp(f.rng.s)
  local _, h1 = fireOnce(f, 10)
  eq(#h1, 3, "a swing and two extra attacks")
  for i = 1, 3 do eq(h1[i].amount, 100, "full power") end
  eq(f.trigReady[1], f.tick + 60, "internal cooldown")
  eq(#select(2, fireOnce(f, 10)), 1, "none during the internal cooldown")
  f.tick = f.tick + 60
  eq(#select(2, fireOnce(f, 10)), 3, "extra attacks again")
  eq(fp(f.rng.s), rng, "certain triggers and no crit chance draw nothing")
  local half = fxRun("FXWINDHALF")
  park(half, 1, 30, 0)
  rng = fp(half.rng.s)
  fireOnce(half, 10)
  check(fp(half.rng.s) ~= rng, "a 50% trigger draws")

  local d = fxRun("FXDEPTH")
  local de = park(d, 1, 30, 0)
  d.ent.hp[de] = 100000
  eq(#select(2, fireOnce(d, 1)), 1 + D.TRIGGER_DEPTH, "triggers stop at the depth cap")
  eq(d.cache.trq.n, 0, "the queue is empty after a firing")
end)

test("triggers: counters, resets, keep buffs and zaps", function()
  local m = fxRun("FXMAEL")
  local s = park(m, 1, 30, 0)
  World.rebuildGrid(m)
  local passive = 0
  for _ = 1, 200 do
    m.ent.hp[s] = 100000
    Sim.Abil.run(m)
    Sim.drainEvents(m, function(kind, a, b, x, y, v) if kind == "shot" and v == 11 then passive = passive + 1 end end)
    m.tick = m.tick + 1
  end
  eq(passive, 2, "ten swings fill Maelstrom twice; the passive fires only then")
  eq(m.ctr.value[1], 0, "emptied at its cap")
  Sim.Buff.gain(m, 1, 2)
  m.tick = m.tick + 199
  Sim.Buff.run(m)
  eq(m.ctr.value[1], 2, "kept until it decays")
  m.tick = m.tick + 1
  Sim.Buff.run(m)
  eq(m.ctr.value[1], 0, "decays 200 ticks after the last gain")

  local r = fxRun("FXSURGE")
  local rs = park(r, 1, 30, 0)
  r.ent.hp[rs] = 100000
  local lb = abilityRow(r, 4)
  r.abl.acc[lb] = 500000
  fireOnce(r, 3)
  r.tick = r.tick + 19
  Sim.Status.run(r)
  eq(r.abl.acc[lb], 500000, "no tick yet")
  r.tick = r.tick + 1
  Sim.Status.run(r)
  eq(r.abl.acc[lb], 0, "a Flame Shock tick resets Lava Burst")

  local b = fxRun("FXBUFF")
  check(not fireOnce(b, 13), "no buff with nobody to fight")
  local bs = park(b, 1, 30, 0)
  b.ent.hp[bs] = 100000
  local swing = D.TAG_MELEE + D.TAG_SWING
  local _, hb = fireOnce(b, 10)
  eq(hb[1].crit, 1, "a certain melee crit")
  local fr = buffRow(b, 2)
  check(fr > 0, "a melee crit grants Flurry")
  eq(b.buf.charges[fr], 3, "three charges, none spent by the swing that granted it")
  eq(Sim.Mods.rate(b, swing, D.PHYSICAL), 13000, "Flurry: +30% melee haste")
  Sim.Buff.consume(b, swing)
  Sim.Buff.consume(b, D.TAG_SPELL)
  eq(b.buf.charges[fr], 2, "a swing spends a charge, a spell does not")
  Sim.Buff.consume(b, swing)
  Sim.Buff.consume(b, swing)
  eq(buffRow(b, 2), 0, "the last charge ends it")
  eq(Sim.Mods.rate(b, swing, D.PHYSICAL), 10000, "and its haste")
  local boss = park(b, 4, -30, 0)
  b.ent.hp[boss] = 1000000
  check(fireOnce(b, 13), "the buff ability fires")
  local ar = buffRow(b, 1)
  check(ar > 0, "Ascendance is up")
  local _, hn = fireOnce(b, 10)
  eq(hn[1].tgt, idOf(b, bs), "the swing hits the swarm")
  eq(hn[1].amount, 300, "100 x 2 with the buff x 1.5 crit")
  local hboss = hitsOf(b, function() Sim.Abil.fireAt(b, abilityRow(b, 10), boss, D.BP, 0, 0) end)
  eq(hboss[1].amount, Sim.Effect.reduce(187, 40, 100), "a boss gets a quarter of the bonus: 125 x 1.5, armor 40")
  b.tick = b.buf.endAt[ar]
  Sim.Buff.run(b)
  eq(buffRow(b, 1), 0, "the buff ends")

  local z = fxRun("FXSHIELD")
  eq(z.ctr.value[2], 3, "orbs start full")
  local zs = park(z, 1, 10, 0)
  local ranged = park(z, 3, 40, 0)
  local t0 = z.tick
  act(z, 1)
  eq(z.ent.hp[zs], 250, "a melee hit taken zaps the attacker")
  eq(z.ent.hp[ranged], 3000, "a ranged hit does not")
  eq(z.ctr.value[2], 2, "one orb spent")
  act(z, 40)
  eq(z.ent.hp[zs], 150, "two more zaps")
  eq(z.ctr.value[2], 0, "orbs used up")
  act(z, 20)
  eq(z.ent.hp[zs], 150, "no orb, no zap")
  z.tick = t0 + 139
  Sim.Buff.run(z)
  eq(z.ctr.value[2], 0, "not refilled yet")
  z.tick = t0 + 140
  Sim.Buff.run(z)
  eq(z.ctr.value[2], 3, "refilled 100 ticks after the last orb")
end)

test("triggers: a full run with every trigger is deterministic and restores exactly", function()
  local a = fxRun("FXTRIG", 5)
  while a.status == "running" and a.tick < RUN_LIMIT do Sim.step(a) end
  local b = fxRun("FXTRIG", 5)
  while b.status == "running" and b.tick < RUN_LIMIT do Sim.step(b) end
  eq(Sim.hash(a), Sim.hash(b), "same seed, same run")
  check(a.status == "won" or a.status == "lost", "the run ends: " .. a.status)
  io.write(("     trigger run: status=%s ticks=%d\n"):format(a.status, a.tick))

  local seen, hashes, snaps = {}, {}, {}
  local cover = { delay = false, buff = false, cast = false }
  local w = fxRun("FXTRIG", 6)
  while w.status == "running" and w.tick < RUN_LIMIT do
    if w.tick % 53 == 17 then
      snaps[w.tick] = Sim.snapshot(w)
      if w.delay.n > 0 then cover.delay = true end
      for r = 1, World.BUF_MAX do if w.buf.state[r] ~= 0 then cover.buff = true end end
      for i = 1, w.ent.orderN do if w.ent.castEnd[w.ent.order[i]] > 0 then cover.cast = true end end
    end
    Sim.step(w)
    eq(w.cache.trq.n + w.cache.depth + w.cache.echo, 0, "trigger state between ticks")
    if w.tick % 10 == 0 or w.status ~= "running" then hashes[w.tick] = Sim.hash(w) end
    Sim.drainEvents(w, function(kind) seen[kind] = true end)
  end
  for _, k in ipairs({ "castStart", "cast", "castStop", "interrupt", "heal", "buff" }) do
    check(seen[k], "event " .. k)
  end
  for k, v in pairs(cover) do check(v, "a snapshot with a pending " .. k) end
  local restores = 0
  for t, str in pairs(snaps) do
    local back = assert(Sim.restore(str))
    eq(Sim.snapshot(back), str, "re-snapshot at " .. t)
    local stop = t + 120
    while back.status == "running" and back.tick < stop do
      Sim.step(back)
      local h = hashes[back.tick]
      if h then eq(Sim.hash(back), h, "restored at " .. t .. ", tick " .. back.tick) end
    end
    restores = restores + 1
  end
  check(restores >= 10, "restores: " .. restores)
  local mid = fxRun("FXTRIG", 6)
  while mid.tick < 900 do Sim.step(mid) end
  local ok, where = sameWorld(mid, assert(Sim.restore(Sim.snapshot(mid))))
  check(ok, "restored world differs: " .. tostring(where))

  local v = fxRun("FXECHO")
  v.delay.n, v.delay.row[1], v.delay.at[1] = 1, 40, 5
  local _, err = Sim.restore(Sim.snapshot(v))
  eq(err, "snapshot delayed ability out of range", "a delay on a missing row")
  v.delay.n, v.delay.row[1], v.delay.at[1] = 0, 0, 0
  v.ctr.value[1] = 9
  _, err = Sim.restore(Sim.snapshot(v))
  eq(err, "snapshot counter out of range", "a counter over its cap")
end, nil, 2.5)

---------------------------------------------------------------------------
-- Allies and ultimates

-- The live slots of role, in spawn order.
local function alliesOf(w, role)
  local out = {}
  local ent = w.ent
  for i = 1, ent.orderN do
    local s = ent.order[i]
    if ent.alive[s] and ent.role[s] == role then out[#out + 1] = s end
  end
  return out
end


-- Steps to tick; a step that leaves the tick where it was (a run that
-- ended, a draft waiting for its pick) fails the test.
local function stepTo(w, tick)
  while w.tick < tick do
    local before = w.tick
    Sim.step(w)
    if w.tick == before then
      fail(("stepTo %d: stuck at tick %d, run %s, draft open %d"):format(tick, w.tick, w.status, w.draft.open))
    end
  end
end

local function tough(w, s)
  w.ent.hp[s], w.ent.maxHp[s] = 1000000, 1000000
  return s
end

local function distance(w, a, b)
  local dx, dy = w.ent.x[a] - w.ent.x[b], w.ent.y[a] - w.ent.y[b]
  return Int.isqrt(dx * dx + dy * dy)
end

test("allies: totems drop, act, expire and drop again", function()
  local w = fxRun("FXTOTEM")
  local ent, elem = w.ent, w.elem
  eq(#alliesOf(w, D.ROLE_WARD), 4, "one totem per element")
  eq(w.cache.allyN, 4, "the ally list")
  for e = 1, D.ELEMENTS do
    local s = elem.slot[e]
    check(s > 0 and ent.alive[s] and ent.id[s] == elem.id[e], "element " .. e .. " holds its totem")
    eq(ent.elem[s], e, "its element")
    eq(ent.team[s], World.TEAM_KEEP, "on the keep's team")
    eq(ent.x[s], ent.x[w.towerSlot], "at the tower")
    eq(ent.hp[s], 200000, "10% of the tower's health")
  end
  local fire, earth, air = elem.slot[D.FIRE_ELEM], elem.slot[D.EARTH], elem.slot[D.AIR]
  local fireId, earthId, airId = ent.id[fire], ent.id[earth], ent.id[air]
  check(ownedRow(w, 20, fire) > 0, "Searing Totem owns its bolt")
  check(ownedRow(w, 22, earth) > 0, "Earthbind owns its pulse")
  eq(w.abl.acc[ownedRow(w, 23, air)], 40 * D.BP, "the Capacitor fuse")
  eq(Sim.Mods.rate(w, D.TAG_SPELL, D.NATURE), 11500, "Mana Spring: every cooldown 15% faster")

  local foe = tough(w, park(w, 1, 10, 0))
  local seared, fused = 0, -1
  while fused < 0 and w.tick < 100 do
    local t = w.tick
    Sim.drainEvents(w, function() end)
    Sim.step(w)
    Sim.drainEvents(w, function(k, a, b, x, y, v)
      if k == "hit" and a == fireId then
        seared = seared + 1
        eq(math.floor(v / 2), 60, "Searing Totem: 60% U")
      end
      if k == "area" and b == 23 then fused = t end
    end)
    if t == 0 then eq(ent.slowBp[foe], 5000, "Earthbind slows at once") end
  end
  -- 40 x 10000 bp-ticks at 11500 per tick: ready on the 35th tick.
  eq(fused, 34, "the fuse burns down with haste")
  eq(seared, 2, "Searing Totem: ticks 0 and 27")
  eq(ent.stunUntil[foe], 34 + 61, "a 60-phase stun")

  stepTo(w, 42)
  eq(elem.slot[D.AIR], 0, "the Capacitor expired")
  eq(elem.nextAt[D.AIR], 41 + 400, "it returns 400 ticks later")
  eq(rowCount(w, 23), 0, "its row is freed")
  stepTo(w, 441)
  eq(elem.slot[D.AIR], 0, "not before its redrop tick")
  Sim.step(w)
  local air2 = elem.slot[D.AIR]
  check(air2 > 0 and ent.id[air2] ~= airId, "a fresh Capacitor")
  eq(w.abl.acc[ownedRow(w, 23, air2)], 40 * D.BP, "with a fresh fuse")
  local earth2 = elem.slot[D.EARTH]
  check(ent.id[earth2] ~= earthId, "Earthbind expired at 300 and came back at 320")
  eq(ent.lifeEnd[earth2], 320 + 300, "with a fresh life")

  stepTo(w, 601)
  eq(elem.slot[D.WATER], 0, "Mana Spring expired")
  eq(Sim.Mods.rate(w, D.TAG_SPELL, D.NATURE), 10000, "and its haste with it")
  stepTo(w, 621)
  eq(Sim.Mods.rate(w, D.TAG_SPELL, D.NATURE), 11500, "back with the totem")
  check(ent.id[elem.slot[D.FIRE_ELEM]] ~= fireId, "Searing Totem came back too")
end)

test("allies: Fire Nova bursts at the Fire totem; a dead totem frees its slot", function()
  local w = fxRun("FXTOTEM")
  local ent, elem = w.ent, w.elem
  local fire = elem.slot[D.FIRE_ELEM]
  ent.x[fire] = 50 * 256
  local near = tough(w, park(w, 1, 60, 0))
  tough(w, park(w, 1, -20, 0))
  local fired, hits = fireOnce(w, 24)
  check(fired, "Fire Nova fires")
  eq(#hits, 1, "only around the Fire totem")
  eq(hits[1].tgt, idOf(w, near), "the enemy next to it")
  eq(hits[1].amount, 150, "150% U")
  check(Sim.Effect.damage(w, near, fire, 1000000000, 0), "the totem dies")
  eq(elem.slot[D.FIRE_ELEM], 0, "its slot empties")
  eq(elem.nextAt[D.FIRE_ELEM], w.tick + 20, "it drops again 20 ticks later")
  check(not fireOnce(w, 24), "Fire Nova waits for a Fire totem")
  World.compact(w)
  eq(rowCount(w, 20), 0, "the dead totem's row is freed")
  eq(w.cache.allyN, 3, "and it leaves the ally list")
end)

test("allies: the placeable drops a taunting ward where the player points", function()
  local w = fxRun("FXPLACE")
  local ent = w.ent
  local pr = Sim.Trigger.rowOf(w, w.spec.abilityIndex[26])
  check(pr > 0, "the tower owns the placeable")
  stepTo(w, 5)
  eq(#alliesOf(w, D.ROLE_WARD), 0, "it never fires on its own")
  local placedAt = w.tick
  Sim.queueInput(w, "place", 100 * 256, 0)
  local shots = stepFor(w, "shot")
  local sc = alliesOf(w, D.ROLE_WARD)[1]
  check(sc ~= nil, "dropped on input")
  eq(#shots, 1, "one drop event")
  eq(shots[1].v, 26, "from the placeable")
  eq(ent.x[sc], 80 * 256, "clamped to its range of 80")
  eq(ent.y[sc], 0, "on the line to the point")
  eq(ent.hp[sc], 500000, "25% of the tower's health")
  eq(ent.lifeEnd[sc], placedAt + 300, "for 300 ticks")
  eq(w.abl.acc[pr], 899 * D.BP, "its cooldown starts and runs from the same tick")
  Sim.queueInput(w, "place", -40 * 256, 0)
  Sim.step(w)
  eq(alliesOf(w, D.ROLE_WARD)[1], sc, "the cooldown holds a second drop")
  eq(ent.x[sc], 80 * 256, "the ward stays")

  -- A runner on its ray passes within 30 of the ward.
  local hp = ent.hp[w.towerSlot]
  local foe = World.spawnEnemy(w, 1, 0)
  local taunts = stepFor(w, "taunt")
  eq(#taunts, 1, "taunted on the first pulse in reach")
  eq(ent.tgtSlot[foe], sc, "toward the ward")
  eq(ent.seek[foe], 1, "off its ray")
  for _ = 1, 40 do Sim.step(w) end
  eq(distance(w, foe, sc), ent.radius[foe] + ent.radius[sc], "it walks to the ward")
  check(ent.hp[sc] < 500000, "and attacks it")
  eq(ent.hp[w.towerSlot], hp, "not the tower")

  stepTo(w, placedAt + 301)
  check(not ent.alive[sc] or ent.id[sc] ~= idOf(w, sc), "the ward expired")
  eq(#alliesOf(w, D.ROLE_WARD), 0, "no ward left")
  local d0 = distance(w, foe, w.towerSlot)
  for _ = 1, 20 do Sim.step(w) end
  eq(distance(w, foe, w.towerSlot), d0 - 20 * 160, "it walks straight back to the tower")

  -- A boss is held 60 phases once per drop.
  local b = fxRun("FXPLACE")
  Sim.queueInput(b, "place", 80 * 256, 0)
  Sim.step(b)
  local bw = alliesOf(b, D.ROLE_WARD)[1]
  local boss = World.spawnEnemy(b, 4, 0)
  local t0 = b.tick
  local n = #stepFor(b, "taunt")
  eq(b.ent.tgtEnd[boss], t0 + 61, "a boss is held 60 phases")
  for _ = 1, 100 do n = n + #stepFor(b, "taunt") end
  eq(n, 1, "once per drop, though the ward pulses every 40 ticks")
  check(b.ent.alive[bw], "the ward stands")
  local d1 = distance(b, boss, b.towerSlot)
  for _ = 1, 20 do Sim.step(b) end
  eq(distance(b, boss, b.towerSlot), d1 - 20 * 60, "then it heads for the tower")
end)

test("allies: pets chase, bite, taunt and leave", function()
  local w = fxRun("FXPET")
  local ent = w.ent
  stepTo(w, 3)
  eq(#alliesOf(w, D.ROLE_PET), 0, "no pets with nobody to fight")
  local foe = tough(w, park(w, 1, 40, 0))
  local t0 = w.tick
  Sim.step(w)
  local wolves = alliesOf(w, D.ROLE_PET)
  eq(#wolves, 2, "Feral Spirit: two wolves")
  eq(ent.lifeEnd[wolves[1]], t0 + 300, "for 300 ticks")
  eq(ent.x[wolves[1]], ent.x[w.towerSlot], "at the tower")
  local wolfId = { [ent.id[wolves[1]]] = true, [ent.id[wolves[2]]] = true }
  local bites, bitAt = 0, 0
  while bites == 0 and w.tick < t0 + 100 do
    Sim.drainEvents(w, function() end)
    Sim.step(w)
    Sim.drainEvents(w, function(k, a, b, x, y, v)
      if k == "hit" and wolfId[a] then
        bites = bites + 1
        eq(math.floor(v / 2), 60, "a 60% U bite")
      end
    end)
    bitAt = w.tick
  end
  -- 40 units at 200/256 a tick: within the 4-unit bite after 47 moves.
  eq(bitAt - t0 - 1, 47, "they run to it, then bite")
  check(wolfId[ent.tgtId[foe]], "a bite taunts")
  local hp = ent.hp[w.towerSlot]
  for _ = 1, 40 do Sim.step(w) end
  eq(distance(w, wolves[1], foe), 3 * 256, "they stop at their reach")
  eq(ent.hp[w.towerSlot], hp, "the bitten enemy leaves the tower")
  check(ent.hp[wolves[1]] < 400 or ent.hp[wolves[2]] < 400, "and attacks a wolf")

  local other = tough(w, park(w, 1, -30, 0))
  Sim.Effect.damage(w, wolves[1], foe, 1000000000, 0)
  Sim.step(w)
  eq(ent.tgtSlot[wolves[1]], other, "a wolf retargets at once when its target dies")

  w.abl.acc[ownedRow(w, 28, w.towerSlot)] = 0
  local gone = stepFor(w, "expire")
  eq(#gone, 2, "a new pack replaces the old one past the cap")
  local pack = alliesOf(w, D.ROLE_PET)
  eq(#pack, 2, "two wolves at most")
  check(not wolfId[ent.id[pack[1]]] and not wolfId[ent.id[pack[2]]], "both new")
  local t1 = w.tick - 1
  stepTo(w, t1 + 301)
  eq(#alliesOf(w, D.ROLE_PET), 0, "they leave when their time is up")
  eq(rowCount(w, 27), 0, "with their bite rows")
end)

test("ultimates: once per run, the rank they read and the boss share", function()
  local w = fxRun("FXULTCL")
  local ent = w.ent
  local ur = Sim.Trigger.rowOf(w, w.spec.abilityIndex[29])
  check(ur > 0, "the tower owns its ultimate")
  Sim.queueInput(w, "ult")
  Sim.step(w)
  eq(w.abl.state[ur], World.ABL_ACTIVE, "no enemy: not spent")
  local a = tough(w, park(w, 1, 30, 0))
  local boss = tough(w, park(w, 4, -30, 0))
  w.abl.acc[abilityRow(w, 1)] = 1000000
  w.abl.acc[abilityRow(w, 2)] = 1000000
  w.abl.rank[abilityRow(w, 2)] = 3
  local tower = idOf(w, w.towerSlot)
  local function ultHits()
    local hits = hitsOf(w, function()
      Sim.queueInput(w, "ult")
      Sim.step(w)
    end)
    local out = {}
    for _, h in ipairs(hits) do if h.src == tower then out[h.tgt] = h.amount end end
    return out
  end
  local hits = ultHits()
  eq(hits[idOf(w, a)], 1020, "600% of Chain Lightning at its rank 3")
  eq(hits[idOf(w, boss)], Sim.Effect.reduce(255, 40, 100), "a screen-wide hit deals 25% to a boss")
  eq(w.abl.state[ur], World.ABL_SPENT, "spent")
  eq(next(ultHits()), nil, "once per run")
  local back = assert(Sim.restore(Sim.snapshot(w)))
  eq(back.abl.state[ur], World.ABL_SPENT, "a snapshot keeps it spent")

  local f = fxRun("FXULTFS")
  local fs = tough(f, park(f, 1, 30, 0))
  local fb = tough(f, park(f, 4, -30, 0))
  Sim.queueInput(f, "ult")
  Sim.step(f)
  check(buffRow(f, 3) > 0, "Rage of the Farseer is up")
  local bolt = D.TAG_SPELL + D.TAG_LIGHTNING
  eq(Sim.Mods.rate(f, bolt, D.NATURE), 15000, "+50% haste")
  eq(Sim.Mods.rateUnlimited(f, bolt, D.NATURE), 10000, "none of it outside the ultimate")
  local hs = hitsOf(f, function() Sim.Abil.fireAt(f, abilityRow(f, 1), fs, D.BP, 0, 0) end)
  eq(hs[1].amount, 100, "the bolt is unchanged")
  local hb = hitsOf(f, function() Sim.Abil.fireAt(f, abilityRow(f, 1), fb, D.BP, 0, 0) end)
  -- (1 + 0.25 x 0.5) / 1.5 of 100: a boss takes 25% of the extra damage per second.
  eq(hb[1].amount, Sim.Effect.reduce(75, 40, 100), "a boss hit shrinks by the speed boost")
end)

-- Chain Lightning with an echo and an extra firing of the ability cast.
ns.Content.sets.FXULTREPEAT = fxAlly({ 1, 2 }, nil, { ultimate = 29, quiet = true, triggers = {
  { on = D.ON_CAST, ability = 29, effect = D.EFF_ECHO, a = 10, b = 5000 },
  { on = D.ON_CAST, ability = 29, effect = D.EFF_EXTRA, b = 1, c = 10000 },
} })

test("ultimates: no trigger fires one again, now or later", function()
  local w = fxRun("FXULTREPEAT")
  local ur = Sim.Trigger.rowOf(w, w.spec.abilityIndex[29])
  local a = tough(w, park(w, 1, 30, 0))
  w.abl.acc[abilityRow(w, 1)] = 1000000
  w.abl.acc[abilityRow(w, 2)] = 1000000
  local tower = idOf(w, w.towerSlot)
  local function onA(hits)
    local n = 0
    for _, h in ipairs(hits) do if h.src == tower and h.tgt == idOf(w, a) then n = n + 1 end end
    return n
  end
  eq(onA(hitsOf(w, function()
    Sim.queueInput(w, "ult")
    Sim.step(w)
    eq(w.delay.n, 0, "no echo queued")
    for _ = 1, 30 do Sim.step(w) end
  end)), 1, "one hit: no extra firing, no echo")
  eq(w.abl.state[ur], World.ABL_SPENT, "spent")
  Sim.Trigger.delay(w, w.tick + 1, ur, 0, D.BP, 0)
  eq(onA(hitsOf(w, function() for _ = 1, 3 do Sim.step(w) end end)), 0, "a firing queued on it is dropped")
end)

test("ultimates: Call of the Elements drops, ranks up and bursts every totem", function()
  local w = fxRun("FXULTCE")
  local ent, elem = w.ent, w.elem
  local before = {}
  for e = 1, D.ELEMENTS do before[e] = elem.id[e] end
  local foe = tough(w, park(w, 1, 10, 0))
  local boss = tough(w, park(w, 4, -10, 0))
  Sim.queueInput(w, "ult")
  Sim.step(w)
  local br = buffRow(w, 4)
  check(br > 0, "the buff is up")
  for e = 1, D.ELEMENTS do check(elem.id[e] ~= before[e], "element " .. e .. " dropped fresh") end
  eq(w.cache.rankTo, 4, "totems act at rank 4")
  local fire = elem.slot[D.FIRE_ELEM]
  local sr = ownedRow(w, 20, fire)
  eq(w.abl.rank[sr], 1, "their own rank is unchanged")
  local hs = hitsOf(w, function() Sim.Abil.fireAt(w, sr, foe, D.BP, 0, 0) end)
  eq(hs[1].amount, 123, "Searing Totem at rank 4: 60 x 2.05")
  local hb = hitsOf(w, function() Sim.Abil.fireAt(w, sr, boss, D.BP, 0, 0) end)
  eq(hb[1].amount, Sim.Effect.reduce(75, 40, 100), "a boss gets 25% of the rank bonus")
  local hn = hitsOf(w, function() Sim.Abil.fireAt(w, abilityRow(w, 1), foe, D.BP, 0, 0) end)
  eq(hn[1].amount, 100, "the tower's own bolt is not a totem")

  for e = 1, D.ELEMENTS do before[e] = elem.id[e] end
  w.tick = w.buf.endAt[br]
  local bursts = hitsOf(w, function() Sim.Buff.run(w) end)
  local onFoe, onBoss = 0, 0
  for _, h in ipairs(bursts) do
    if h.tgt == idOf(w, foe) then
      onFoe = onFoe + 1
      eq(h.amount, 307, "a rank-4 Fire Nova: 150 x 2.05")
    elseif h.tgt == idOf(w, boss) then
      onBoss = onBoss + 1
      eq(h.amount, Sim.Effect.reduce(76, 40, 100), "a boss takes 25% of the novas")
    end
  end
  eq(onFoe, 4, "one nova per totem")
  eq(onBoss, 4, "on the boss too")
  eq(buffRow(w, 4), 0, "the buff ended")
  eq(w.cache.rankTo, 0, "totems back at their own rank")
  for e = 1, D.ELEMENTS do check(elem.id[e] ~= before[e], "element " .. e .. " dropped fresh again") end
  local h2 = hitsOf(w, function() Sim.Abil.fireAt(w, ownedRow(w, 20, elem.slot[D.FIRE_ELEM]), foe, D.BP, 0, 0) end)
  eq(h2[1].amount, 60, "Searing Totem at rank 1")
end)

local ALLY_INPUTS = {
  { 150, "place", 30 * 256, 20 * 256 },
  { 420, "ult" },
  { 1300, "place", -20 * 256, -60 * 256 },
  { 1301, "ult" },
}

-- Steps w to its end or limit with ALLY_INPUTS, calling each(w) first.
local function allyRun(w, limit, each)
  local cursor = cursorFor(ALLY_INPUTS, w.tick)
  while w.status == "running" and w.tick < limit do
    if each then each(w) end
    cursor = feed(w, ALLY_INPUTS, cursor)
    Sim.step(w)
  end
  return w
end

test("allies: a full run with totems, pets, a placeable and an ultimate restores exactly", function()
  local a = allyRun(fxRun("FXALLY", 5), RUN_LIMIT)
  local b = allyRun(fxRun("FXALLY", 5), RUN_LIMIT)
  eq(Sim.hash(a), Sim.hash(b), "same seed and inputs, same run")
  check(a.status == "won" or a.status == "lost", "the run ends: " .. a.status)
  io.write(("     ally run: status=%s ticks=%d\n"):format(a.status, a.tick))

  local seen, hashes, snaps = {}, {}, {}
  local cover = { ward = false, pet = false, taunt = false, spent = false, boost = false }
  local w = fxRun("FXALLY", 6)
  local ur = Sim.Trigger.rowOf(w, w.spec.abilityIndex[31])
  allyRun(w, RUN_LIMIT, function(v)
    if v.tick % 47 == 13 then
      snaps[v.tick] = Sim.snapshot(v)
      local ent = v.ent
      for i = 1, ent.orderN do
        local s = ent.order[i]
        if ent.role[s] == D.ROLE_WARD and ent.elem[s] == 0 then cover.ward = true end
        if ent.role[s] == D.ROLE_PET then cover.pet = true end
        if ent.team[s] == World.TEAM_ENEMY and ent.tgtEnd[s] > v.tick then cover.taunt = true end
      end
      if v.abl.state[ur] == World.ABL_SPENT then cover.spent = true end
      if v.cache.rankTo > 0 then cover.boost = true end
    end
    if v.tick % 10 == 0 then hashes[v.tick] = Sim.hash(v) end
    Sim.drainEvents(v, function(kind) seen[kind] = true end)
  end)
  for _, k in ipairs({ "taunt", "expire", "area", "buff" }) do check(seen[k], "event " .. k) end
  for k, v in pairs(cover) do check(v, "a snapshot with " .. k) end
  local restores = 0
  for t, str in pairs(snaps) do
    local back = assert(Sim.restore(str))
    eq(Sim.snapshot(back), str, "re-snapshot at " .. t)
    allyRun(back, t + 120, function(v)
      local h = hashes[v.tick]
      if h then eq(Sim.hash(v), h, "restored at " .. t .. ", tick " .. v.tick) end
    end)
    restores = restores + 1
  end
  check(restores >= 10, "restores: " .. restores)
  local mid = allyRun(fxRun("FXALLY", 6), 700)
  local ok, where = sameWorld(mid, assert(Sim.restore(Sim.snapshot(mid))))
  check(ok, "restored world differs: " .. tostring(where))
end, nil, 3)

---------------------------------------------------------------------------
-- Cards and the draft


-- Deals n offers on draft k's stream, calling fn with each.
local function deals(w, k, n, fn)
  for _ = 1, n do
    if Sim.Draft.open(w, k) then fn(offers(w)) end
    w.draft.open = 0
  end
  Sim.drainEvents(w, function() end)
end

local function hasOffer(list, id, rank)
  for _, o in ipairs(list) do
    if o.id == id and (rank == nil or o.rank == rank) then return true end
  end
  return false
end

local expectedCandidates = T.expectedCandidates

-- Every offer is a candidate, with no repeat and no shared icon.
local function checkOffers(w, list, what)
  local cand = expectedCandidates(w)
  local icons = {}
  for _, o in ipairs(list) do
    check(cand[o.id .. ":" .. o.rank], what .. ": " .. o.id .. ":" .. o.rank .. " is not a candidate")
    check(not icons[o.icon], what .. ": two offers share icon " .. o.icon)
    icons[o.icon] = true
  end
end

test("draft: a run opens on the starters and waits for its pick", function()
  local w = fxRun("FXCARDS")
  local d = w.draft
  eq(d.open, 1, "open at once")
  eq(d.n, 0, "the starter draft")
  local o = offers(w)
  eq(#o, 3, "three starters")
  eq(o[1].id, CARD.CL, "in card order")
  eq(o[3].id, CARD.SEAR, "the totem starter")
  local drafts = {}
  Sim.drainEvents(w, function(k, a, b) if k == "draft" then drafts[#drafts + 1] = { a, b } end end)
  eq(#drafts, 1, "one draft event")
  eq(drafts[1][2], 3, "with its offer count")
  local h = Sim.hash(w)
  for _ = 1, 5 do Sim.step(w) end
  eq(w.tick, 0, "frozen")
  eq(Sim.hash(w), h, "nothing moves")
  eq(w.enemyCount, 0, "no wave yet")
  check(not Sim.queueInput(w, "place", 0, 0), "no other input while drafting")
  check(not Sim.queueInput(w, "pick", 0), "no Skip in the starter draft")
  check(not Sim.queueInput(w, "pick", 4), "no fourth offer")
  check(not Sim.queueInput(w, "pick"), "a pick names its offer")
  check(Sim.queueInput(w, "pick", 1), "a starter")
  local picks = {}
  Sim.drainEvents(w, function() end)
  Sim.step(w)
  Sim.drainEvents(w, function(k, a, b) if k == "pick" then picks[#picks + 1] = { a, b } end end)
  eq(#picks, 1, "one pick event")
  eq(picks[1][1], CARD.CL, "naming the card")
  eq(w.tick, 1, "the run starts")
  eq(d.open, 0, "closed")
  check(ownedRow(w, 2, w.towerSlot) > 0, "Chain Lightning joined the tower")
  check(w.enemyCount > 0, "the first wave comes")
  check(not Sim.queueInput(w, "pick", 1), "no pick without a draft")
end)

test("draft: each wave end opens a draft that freezes the run", function()
  local w = fxRun("FXCARDS")
  Sim.queueInput(w, "pick", 3)
  stepTo(w, 200)
  local d = w.draft
  eq(w.tick, 200, "the first wave ran its 200 ticks")
  eq(d.open, 1, "a draft opens before the second wave")
  eq(d.n, 1, "after wave 1")
  eq(w.wave, 1, "the second wave has not started")
  local h, n = Sim.hash(w), w.enemyCount
  for _ = 1, 5 do Sim.step(w) end
  eq(Sim.hash(w), h, "frozen")
  local ent, t = w.ent, w.towerSlot
  ent.hp[t] = ent.maxHp[t] - 300000
  check(not Sim.queueInput(w, "ult"), "no ultimate while drafting")
  check(Sim.queueInput(w, "pick", 0), "Skip")
  Sim.step(w)
  eq(ent.hp[t], ent.maxHp[t] - 240000, "Skip restores 3% of the tower's health")
  eq(w.wave, 2, "the second wave starts")
  eq(w.tick, 201, "and time runs again")
  check(w.enemyCount >= n, "survivors carry over")
  ent.hp[t] = ent.maxHp[t] - 1000
  stepTo(w, 400)
  Sim.queueInput(w, "pick", 0)
  Sim.step(w)
  eq(ent.hp[t], ent.maxHp[t], "never past the maximum")

  -- One draft per wave end, none after the last wave.
  local r = fxRun("FXCARDS", 3)
  local opened = 0
  while r.status == "running" and r.tick < RUN_LIMIT do
    if r.draft.open == 1 then
      opened = opened + 1
      Sim.queueInput(r, "pick", 1)
    end
    Sim.step(r)
  end
  eq(opened, 8, "the starter draft and seven wave ends")
  eq(r.status, "won", "the run ends")
end)

test("draft: with no card left a wave end offers only Skip", function()
  local w = fxRun("FXDRY")
  eq(w.draft.open, 0, "no starter draft without starter cards")
  stepTo(w, 200)
  eq(w.draft.offerN, 1, "the one card")
  Sim.queueInput(w, "pick", 1)
  while w.tick < 400 and w.status == "running" do Sim.step(w) end
  local d = w.draft
  eq(w.tick, 400, "two waves ran")
  eq(d.open, 1, "a draft opens after wave 2")
  eq(d.offerN, 0, "with no card")
  local h = Sim.hash(w)
  Sim.step(w)
  eq(Sim.hash(w), h, "frozen")
  check(not Sim.queueInput(w, "pick", 1), "no card to take")
  local back = assert(Sim.restore(Sim.snapshot(w)))
  check(Sim.queueInput(back, "pick", 0), "Skip")
  Sim.step(back)
  eq(back.draft.open, 0, "closed")
  eq(back.wave, 3, "the third wave starts")
end)

test("draft: allies leave the tower the rows its cards need", function()
  local w = fxRun("FXCARDS")
  local s = World.spawnAlly(w, D.ROLE_WARD, 25, 0, 0, World.SUB, 100)
  local n = 0
  while Sim.Abil.add(w, w.spec.abilityIndex[37], s, 1) > 0 do n = n + 1 end
  check(n > 40, "the ally took the spare rows: " .. n)
  for _, id in ipairs({ CARD.CL, CARD.WF, CARD.FS, CARD.LB, CARD.FRS, CARD.NOVA, CARD.MAEL }) do own(w, id) end
  for _, a in ipairs({ 2, 10, 3, 4, 5, 24, 11 }) do
    check(ownedRow(w, a, w.towerSlot) > 0, "ability " .. a .. " has its row")
  end
end)

test("draft: offers follow the slot, rank, pick, need, exclusion and icon rules", function()
  local w = fxRun("FXCARDS", 11)
  own(w, CARD.EB, 2)
  eq(w.elem.rank[D.EARTH], 0, "no rank for a totem not owned")
  own(w, CARD.CL)
  local seen = {}
  deals(w, 1, 300, function(o)
    checkOffers(w, o, "after Chain Lightning")
    for _, x in ipairs(o) do seen[x.id .. ":" .. x.rank] = true end
  end)
  check(seen[CARD.CL .. ":2"], "the owned spell comes back as its rank 2")
  check(not seen[CARD.CL .. ":0"], "never as itself")
  check(seen[CARD.WFT .. ":0"], "Windfury Totem while Windfury Weapon is not owned")
  check(not seen[CARD.SURGE .. ":0"], "Lava Surge needs a Shock")
  check(not seen[CARD.MAEL .. ":0"], "Maelstrom needs a melee ability")

  own(w, CARD.WF)
  own(w, CARD.FS)
  own(w, CARD.LO)
  own(w, CARD.LO)
  own(w, CARD.LO)
  own(w, CARD.CL, 2)
  own(w, CARD.CL, 3)
  own(w, CARD.CL, 4)
  seen = {}
  local together = false
  deals(w, 2, 400, function(o)
    checkOffers(w, o, "three spells owned")
    for _, x in ipairs(o) do seen[x.id .. ":" .. x.rank] = true end
    if hasOffer(o, CARD.LB) and hasOffer(o, CARD.SURGE) then together = true end
  end)
  for _, id in ipairs({ CARD.LB, CARD.FRS, CARD.NOVA }) do
    check(not seen[id .. ":0"], "spell slots full: no " .. id)
  end
  check(seen[CARD.EB .. ":0"] and seen[CARD.MAGMA .. ":0"], "totems still come")
  check(not seen[CARD.WFT .. ":0"], "excluded by Windfury Weapon")
  check(not seen[CARD.LO .. ":0"], "Overload picked three times")
  check(seen[CARD.SURGE .. ":0"], "Lava Surge once a Shock is owned")
  check(seen[CARD.MAEL .. ":0"], "Maelstrom once a melee ability is owned")
  check(not seen[CARD.CL .. ":5"] and not seen[CARD.CL .. ":0"], "Chain Lightning at rank 4 leaves the pool")
  check(seen[CARD.WF .. ":2"] and seen[CARD.FS .. ":2"], "other spells rank up")

  -- Lava Burst and Lava Surge share an icon: both eligible, never together.
  local v = fxRun("FXCARDS", 13)
  own(v, CARD.CL)
  own(v, CARD.FS)
  local burst, surge = false, false
  deals(v, 1, 400, function(o)
    checkOffers(v, o, "Lava Burst and Lava Surge eligible")
    if hasOffer(o, CARD.LB) then burst = true end
    if hasOffer(o, CARD.SURGE) then surge = true end
    if hasOffer(o, CARD.LB) and hasOffer(o, CARD.SURGE) then together = true end
  end)
  check(burst and surge, "both are offered")
  check(not together, "never in one offer")

  -- A random run's drafts all follow the rules.
  local r = fxRun("FXCARDS", 12)
  local checked = 0
  while r.status == "running" and r.tick < RUN_LIMIT do
    if r.draft.open == 1 then
      checkOffers(r, offers(r), "draft " .. r.draft.n)
      checked = checked + 1
      Sim.queueInput(r, "pick", 1 + (r.tick + r.draft.n) % r.draft.offerN)
    end
    Sim.step(r)
  end
  eq(checked, 8, "every draft checked")
end)

test("draft: offer weights follow rarity and owned families", function()
  local w = fxRun("FXCARDS", 21)
  own(w, CARD.CL)
  local cand = expectedCandidates(w)
  local total = 0
  for _, v in pairs(cand) do total = total + v end
  check(cand[CARD.FS .. ":0"] == 180 and cand[CARD.NOVA .. ":0"] == 60, "an owned family weighs three times more")
  eq(cand[CARD.FURY .. ":0"], 6, "an Epic card of the family")
  local N = 3000
  local first = {}
  deals(w, 1, N, function(o)
    local k = o[1].id .. ":" .. o[1].rank
    first[k] = (first[k] or 0) + 1
  end)
  for k, v in pairs(cand) do
    local p = v / total
    local got = first[k] or 0
    local sd = math.sqrt(N * p * (1 - p))
    check(math.abs(got - N * p) <= 4 * sd + 2, ("first offer %s: %d, expected %.1f"):format(k, got, N * p))
  end
  for k in pairs(first) do check(cand[k], "first offer " .. k .. " is a candidate") end
end)

test("draft: picks add rows, ranks, stacked modifiers and chances; totems keep their slot's rank", function()
  local w = fxRun("FXCARDS")
  own(w, CARD.CL)
  local cl = ownedRow(w, 2, w.towerSlot)
  eq(w.abl.rank[cl], 1, "a spell starts at rank 1")
  own(w, CARD.CL, 2)
  eq(w.abl.rank[cl], 2, "its Rank card raises it")
  eq(Sim.Draft.rank(w, w.spec.cardIndex[CARD.CL]), 2, "and the card's rank")

  local lo = w.spec.cardIndex[CARD.LO]
  local g = w.spec.cards[lo].triggers[1]
  own(w, CARD.LO)
  eq(w.cache.chance[g], 1000, "Overload: 10% for one pick")
  own(w, CARD.LO)
  eq(w.cache.chance[g], 2000, "20% for two, one roll")
  own(w, CARD.FENGUS)
  own(w, CARD.FENGUS)
  eq(Sim.Mods.sum(w, D.M_DAMAGE, D.TAG_SPELL, D.NATURE), 1200, "a stat counts once per pick")
  local back = assert(Sim.restore(Sim.snapshot(w)))
  eq(back.cache.chance[g], 2000, "chances rebuilt on restore")
  eq(Sim.Mods.sum(back, D.M_DAMAGE, D.TAG_SPELL, D.NATURE), 1200, "modifiers rebuilt on restore")

  local fire = D.FIRE_ELEM
  own(w, CARD.SEAR)
  eq(w.elem.spec[fire], w.spec.wardIndex[101], "Searing takes the Fire slot")
  own(w, CARD.SEAR, 2)
  own(w, CARD.SEAR, 3)
  local s = w.elem.slot[fire]
  eq(w.abl.rank[ownedRow(w, 20, s)], 3, "the live totem acts at the slot's rank")
  own(w, CARD.MAGMA)
  local m = w.elem.slot[fire]
  check(m ~= s and not w.ent.alive[s], "Magma replaces the live Searing totem")
  eq(w.ent.spec[m], w.spec.wardIndex[106], "a Magma totem")
  eq(w.elem.rank[fire], 3, "the slot keeps its rank")
  eq(w.abl.rank[ownedRow(w, 37, m)], 3, "Magma acts at it")
  eq(w.card.picks[w.spec.cardIndex[CARD.SEAR]], 0, "Searing is no longer owned")
  eq(Sim.Draft.rank(w, w.spec.cardIndex[CARD.MAGMA]), 3, "Magma's rank is the slot's")
  local cand = expectedCandidates(w)
  check(cand[CARD.SEAR .. ":0"] and cand[CARD.MAGMA .. ":4"], "Searing can come back; Magma ranks on")
end)

test("draft: a drafted run is deterministic and restores exactly, drafts open or closed", function()
  local function pickOf(w) return 1 + (w.draft.n * 7 + w.tick) % w.draft.offerN end
  local function draftRun(w, limit, each)
    while w.status == "running" and w.tick < limit do
      if each then each(w) end
      if w.draft.open == 1 then Sim.queueInput(w, "pick", pickOf(w)) end
      Sim.step(w)
    end
    return w
  end
  local a, b = draftRun(fxRun("FXCARDS", 5), RUN_LIMIT), draftRun(fxRun("FXCARDS", 5), RUN_LIMIT)
  eq(Sim.hash(a), Sim.hash(b), "same seed, same run")
  io.write(("     draft run: status=%s ticks=%d\n"):format(a.status, a.tick))

  local hashes, snaps, ranks, frozen = {}, {}, 0, 0
  local w = fxRun("FXCARDS", 6)
  draftRun(w, RUN_LIMIT, function(v)
    if v.draft.open == 1 or v.tick % 61 == 7 then snaps[v.tick] = Sim.snapshot(v) end
    if v.draft.open == 1 then
      frozen = frozen + 1
      if v.draft.rank[pickOf(v)] > 0 then ranks = ranks + 1 end
    end
    hashes[v.tick] = Sim.hash(v)
  end)
  eq(frozen, 8, "every draft seen")
  check(ranks > 0, "a Rank card was taken")
  local restores = 0
  for t, str in pairs(snaps) do
    local back = assert(Sim.restore(str))
    eq(Sim.snapshot(back), str, "re-snapshot at " .. t)
    draftRun(back, t + 150, function(v)
      eq(Sim.hash(v), hashes[v.tick], "restored at " .. t .. ", tick " .. v.tick)
    end)
    restores = restores + 1
  end
  check(restores >= 20, "restores: " .. restores)
  local open = fxRun("FXCARDS", 6)
  Sim.queueInput(open, "pick", 2)
  stepTo(open, 200)
  eq(open.draft.open, 1, "a wave draft is open")
  local ok, where = sameWorld(open, assert(Sim.restore(Sim.snapshot(open))))
  check(ok, "restored world differs: " .. tostring(where))
end, nil, 8)

test("content: the tower takes up to 64 of 128 rows; tags and marks run to bit 2^29", function()
  eq(World.ABL_MAX, 128, "ability rows")
  -- fxCards plus n passive talents of one ability each.
  local function withRows(n)
    local c = fxCards()
    for i = 1, n do
      c.abilities[#c.abilities + 1] = { id = 200 + i, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60,
        school = D.NATURE, power = 100, sel = { NEAREST } }
      c.cards[#c.cards + 1] = { id = 9100 + i, kind = D.CARD_TALENT, icon = 9100 + i, abilities = { 200 + i } }
    end
    return c
  end
  local base = Sim.compile(fxCards()).towerRows
  check(base > 0 and base < 64, "base rows: " .. base)
  eq(Sim.compile(withRows(64 - base)).towerRows, 64, "64 tower rows compile")
  local ok, err = pcall(Sim.compile, withRows(65 - base))
  check(not ok and err == "too many tower abilities", "65 tower rows: " .. tostring(err))
  -- With 64 tower rows taken, allies still get the other 64.
  local full = withRows(64 - base)
  full.cards[1].starter, full.tower.hp = 1, 100000
  ns.Content.sets.FXROWS = full
  local okRun, w = pcall(Sim.newRun, { seed = 3, keystone = 1, class = "FXROWS" })
  ns.Content.sets.FXROWS = nil
  check(okRun, tostring(w))
  eq(w.spec.towerRows, 64, "tower rows")
  local used, mine = 0, 0
  for r = 1, w.abl.n do
    if w.abl.state[r] ~= 0 then
      used = used + 1
      if w.abl.owner[r] == w.towerSlot then mine = mine + 1 end
    end
  end
  local s = World.spawnAlly(w, D.ROLE_WARD, 25, 0, 0, World.SUB, 100)
  local n = 0
  while Sim.Abil.add(w, w.spec.abilityIndex[37], s, 1) > 0 do n = n + 1 end
  -- Every row but those the tower's kit and cards may still need.
  eq(n, World.ABL_MAX - used - (64 - mine), "ally rows")
  check(n > 32, "allies get more than half the rows: " .. n)

  local TOP, ALL = D.BIT_TOP, D.BITS_MAX
  eq(TOP, 2 ^ 29, "the top bit")
  eq(ALL, 2 ^ 30 - 1, "every bit")
  eq(D.TAG_LOCAL, 2 ^ 12, "the first class-local tag")
  eq(D.MARK_LOCAL_MAX, 2 ^ 18 - 1, "class-local marks")
  -- The shared marks from the top bit down; 2^24 names none.
  local shared = { "HELD", "STUNNED", "FROZEN", "LOW", "CASTING", false, "BOSS", "WALKING", "CASTER",
    "UNDEAD", "DEMON", "UNHOLY" }
  for i, name in ipairs(shared) do
    if name then eq(D["MARK_" .. name], 2 ^ (30 - i), "MARK_" .. name) end
  end
  for name, v in pairs(D) do
    if name:find("^MARK_") then check(v ~= 2 ^ 24, name .. " is not the unnamed bit") end
  end
  -- Every shared tag is one bit below the class-local ones, and so is every
  -- tag the shared cards, the shared buffs and the Keep name: no class's
  -- local tag can stand for a shared one.
  local function belowLocal(v) return v >= 1 and v < D.TAG_LOCAL end
  local function oneBit(v)
    local b = 1
    while b < v do b = b * 2 end
    return b == v
  end
  local named = 0
  for name, v in pairs(D) do
    if name:match("^TAG_") and name ~= "TAG_LOCAL" then
      named = named + 1
      check(belowLocal(v) and oneBit(v), name .. " is one shared bit: " .. tostring(v))
    end
  end
  eq(named, 12, "shared tags")
  local TAG_FIELDS = { tags = true, tag = true, needs = true, consumeTag = true, rankTag = true, cdTag = true }
  local seen, found = {}, 0
  local function scan(t, where)
    if seen[t] then return end
    seen[t] = true
    for k, v in pairs(t) do
      if type(v) == "table" then
        scan(v, where .. "." .. tostring(k))
      elseif TAG_FIELDS[k] and v ~= 0 then
        found = found + 1
        check(belowLocal(v), where .. "." .. k .. " names a class-local bit: " .. tostring(v))
      end
    end
  end
  scan(ns.Content.shared.cards, "cards")
  scan(ns.Content.shared.buffs, "buffs")
  scan(ns.Content.keepNodes, "keep")
  check(found >= 3, "shared content names tags: " .. found)
  local function compiles(edit)
    local c = fxCards()
    edit(c)
    return pcall(Sim.compile, c)
  end
  local function rejected(edit, what)
    local okc, e = compiles(edit)
    check(not okc, what .. ": accepted")
    return e
  end
  -- The top bit, as a tag and as every kind of filter.
  local okc, spec = compiles(function(c)
    c.abilities[1].tags = D.TAG_SPELL + TOP
    c.abilities[1].vsMark = TOP
    c.tower.mods = { { stat = D.M_DAMAGE, tag = TOP, value = 100 } }
    c.statuses[1].mark = D.MARK_LOCAL_MAX
    c.cards[1].needs = TOP
  end)
  check(okc, "bit 2^29 accepted: " .. tostring(spec))
  eq(spec.abilities[1].tags, D.TAG_SPELL + TOP, "ability tags")
  eq(spec.abilities[1].vsMark, TOP, "vsMark")
  eq(spec.tower.mods[1].tag, TOP, "modifier tag")
  check(Int.hasBit(spec.tower.tags, TOP), "the kit's tags keep bit 2^29")
  -- A card's tags are those of its abilities, the top bit included.
  okc, spec = compiles(function(c) c.abilities[2].tags = D.TAG_SPELL + TOP end)
  check(okc, tostring(spec))
  check(Int.hasBit(spec.cards[spec.cardIndex[CARD.CL]].tags, TOP), "a card's tags keep bit 2^29")
  okc = compiles(function(c)
    c.abilities[2].sel = { { filter = D.F_MARK, score = D.S_NEAREST, param = TOP } }
  end)
  check(okc, "a mark stage on bit 2^29")
  rejected(function(c) c.abilities[1].tags = ALL + 1 end, "tags of 2^30")
  rejected(function(c) c.abilities[1].vsMark = 2 * TOP end, "vsMark of 2^30")
  rejected(function(c) c.tower.mods = { { stat = D.M_DAMAGE, tag = 2 * TOP, value = 100 } } end, "a tag of 2^30")
  rejected(function(c) c.cards[1].needs = 2 * TOP end, "a need of 2^30")
  rejected(function(c)
    c.abilities[2].sel = { { filter = D.F_MARK, score = D.S_NEAREST, param = 2 * TOP } }
  end, "a mark stage of 2^30")
  eq(rejected(function(c) c.statuses[1].mark = D.MARK_UNHOLY end, "a status with a shared mark"),
    "content field mark out of range", "statuses carry class-local marks only")
  eq(rejected(function(c) c.abilities[1].vsMark = D.MARK_STUNNED + 1 end, "two bits"), "vsMark must be a single bit",
    "a filter names one bit")
end)

test("content: compile rejects cards that cannot work", function()
  local function rejects(edit, msg)
    local c = fxCards()
    edit(c)
    local ok, err = pcall(Sim.compile, c)
    check(not ok, msg .. ": accepted")
    eq(err, msg, "the rule that fires")
  end
  local function card(c, id)
    for _, x in ipairs(c.cards) do
      if x.id == id then return x end
    end
  end
  check(pcall(Sim.compile, fxCards()), "the base content compiles")
  rejects(function(c) card(c, CARD.CL).ward = 102 end, "a spell card adds abilities or a totem")
  rejects(function(c) card(c, CARD.SEAR).ward = nil end, "a spell card adds abilities or a totem")
  rejects(function(c) card(c, CARD.LO).ward = 102 end, "only a spell card adds a totem")
  rejects(function(c) card(c, CARD.SEAR).ward = 105 end, "a card's totem needs an element")
  rejects(function(c) card(c, CARD.CL).maxPicks = 2 end, "a spell card is picked once")
  rejects(function(c) card(c, CARD.FENGUS).triggers = { OVERLOAD } end, "a stat card adds modifiers only")
  rejects(function(c) card(c, CARD.LO).abilities = { 3 } end, "a talent's abilities are passive or timed")
  rejects(function(c) card(c, CARD.FS).abilities = { 37 } end, "two owners for one ability")
  rejects(function(c) c.waves[3].at = c.waves[2].at end, "with cards, waves start one at a time")
  rejects(function(c)
    for w = 9, 126 do c.waves[w] = { at = w * 200, groups = {} } end
  end, "too many waves")
  rejects(function(c)
    for i = 1, World.ABL_MAX / 2 do
      c.abilities[#c.abilities + 1] = { id = 200 + i, act = D.ACT_STRIKE, passive = 1, cd = 1, range = 60,
        school = D.NATURE, power = 100, sel = { NEAREST } }
      c.cards[#c.cards + 1] = { id = 9100 + i, kind = D.CARD_TALENT, icon = 9100 + i, abilities = { 200 + i } }
    end
  end, "too many tower abilities")
  rejects(function(c) card(c, CARD.LO).starter = 1 end, "only a spell card starts a run")
  rejects(function(c) card(c, CARD.FS).abilities = { 1 } end, "two owners for one ability")
  rejects(function(c) card(c, CARD.FS).abilities = { 2 } end, "two owners for one ability")
  rejects(function(c) card(c, CARD.EB).ward = 101 end, "two owners for one totem")
  rejects(function(c) c.tower.totems = { 102 } end, "two owners for one totem")
  rejects(function(c) card(c, CARD.FS).starter, card(c, CARD.LB).starter = 1, 1 end,
    "more starters than an offer holds")
  rejects(function(c) card(c, CARD.WFT).excludes = { CARD.WFT } end, "a card excludes itself")
  rejects(function(c) card(c, CARD.WFT).excludes = { 1 } end, "content names an unknown card")
  rejects(function(c) card(c, CARD.LO).needs = D.TAG_LIGHTNING + D.TAG_SHOCK end, "a card's need must be a single bit")
  rejects(function(c) card(c, CARD.FS).id = CARD.CL end, "duplicate card id")
  rejects(function(c)
    c.rules.rarityWeights, c.rules.familyWeight = { 1000, 1000, 1000, 1000 }, 10
    for i = 1, 90 do c.cards[#c.cards + 1] = { id = 9000 + i, kind = D.CARD_STAT, icon = 9000 + i,
      mods = { { stat = D.M_DAMAGE, value = 1 } } } end
  end, "card weights too large")
  local spec = Sim.compile(fxCards())
  local wfc = spec.cards[spec.cardIndex[CARD.WF]]
  eq(wfc.excludeN, 1, "an exclusion goes both ways")
  check(Int.hasBit(spec.cards[spec.cardIndex[CARD.SEAR]].tags, D.TAG_TOTEM), "a totem card has its totem's tags")
  check(not Int.hasBit(spec.tower.tags, D.TAG_SHOCK), "no Shock in the kit")
  local kit = fxCards()
  kit.abilities[#kit.abilities + 1] = { id = 38, act = D.ACT_AREA, cd = 40, radius = 20, school = D.FROST,
    tags = D.TAG_SHOCK, power = 4000 }
  kit.wards[#kit.wards + 1] = { id = 107, kind = 27, hpBp = 1000, life = 400, elem = D.WATER, abilities = { 38 } }
  kit.tower.totems = { 107 }
  check(Int.hasBit(Sim.compile(kit).tower.tags, D.TAG_SHOCK), "a starting totem's tags meet needs")
end)

---------------------------------------------------------------------------
-- Kit cards, timed and ward talents, and the primitives they need

-- The card content plus: a kit card for the tower's bolt (1, which reads
-- the storm mark), a splash strike (40), a strike leaving a two-charge
-- storm mark (41, status 3), a timed cooldown override for Chain
-- Lightning (42, buff 6), a nova at an expiring Fire totem (43), a
-- once-per-drop root added to Earthbind (44), a wave-start buff (7), a
-- boost to Windfury Weapon's chance, a reset on Windfury swings only, and
-- cards for totem life, max health, ultimate buff duration and range.
-- Earthbind has one rank. The second wave is far off, so the run drafts
-- only when a test opens one.
CARD.KIT, CARD.SS, CARD.LASH, CARD.EM, CARD.ELW, CARD.SSR = 403, 17364, 60103, 16166, 16266, 1223031
CARD.RECALL, CARD.BOUND, CARD.SAYGE, CARD.FOCUS = 36936, 1222988, 23768, 16173
CARD.MOXIE, CARD.ZAND, CARD.SONG = 22818, 24425, 15366
local function fxNew()
  local c = fxCards()
  local S, T, ST = D.CARD_SPELL, D.CARD_TALENT, D.CARD_STAT
  local ab = c.abilities
  abilityById(c, 1).vsMark, abilityById(c, 1).vsBp = D.MARK_STORM, 2000
  abilityById(c, 2).tags = D.TAG_SPELL + D.TAG_LIGHTNING + D.TAG_CHAIN
  ab[#ab + 1] = { id = 40, act = D.ACT_STRIKE, cd = 60, range = 20, school = D.FIRE, tags = D.TAG_MELEE,
    power = 20000, splash = 12, splashBp = 5000, sel = { NEAREST } }
  ab[#ab + 1] = { id = 41, act = D.ACT_STRIKE, cd = 160, range = 20, school = D.PHYSICAL, tags = D.TAG_MELEE,
    power = 20000, status = 3, sel = { NEAREST } }
  ab[#ab + 1] = { id = 42, act = D.ACT_BUFF, cd = 900, school = D.NATURE, buff = 6 }
  ab[#ab + 1] = { id = 43, act = D.ACT_AREA, passive = 1, cd = 1, radius = 25, origin = D.ORIGIN_TARGET,
    school = D.FIRE, tags = D.TAG_SPELL, power = 7500 }
  ab[#ab + 1] = { id = 44, act = D.ACT_AREA, cd = 10000, radius = 25, school = D.NATURE, tags = D.TAG_TOTEM,
    rootTicks = 100 }
  c.statuses[3] = { id = 3, duration = 240, school = D.NATURE, mark = D.MARK_STORM, charges = 2 }
  c.buffs[6] = { id = 6, duration = 200, cdTag = D.TAG_CHAIN, cdTo = 30 }
  c.buffs[7] = { id = 7, duration = 200, mods = { { stat = D.M_DAMAGE, value = 2000 } } }
  local cards = c.cards
  for _, x in ipairs(cards) do
    if x.id == CARD.WF then x.triggers = { withChance(WINDFURY, 2000) } end
    if x.id == CARD.EB then x.maxRank = 1 end
  end
  local function add(t) cards[#cards + 1] = t end
  add({ id = CARD.KIT, kind = S, kit = 1, family = 1, icon = 136048, abilities = { 1 } })
  add({ id = CARD.SS, kind = S, family = 2, icon = 132314, abilities = { 41 } })
  add({ id = CARD.LASH, kind = S, family = 2, icon = 236289, abilities = { 40 } })
  add({ id = CARD.EM, kind = T, family = 1, rarity = 4, icon = 136115, needsCard = CARD.CL, abilities = { 42 } })
  add({ id = CARD.ELW, kind = T, family = 2, icon = 135814, maxPicks = 3, needsCard = CARD.WF,
    chanceOf = CARD.WF, chanceBp = 500 })
  add({ id = CARD.SSR, kind = T, family = 2, icon = 237581, needsCard = CARD.SS,
    triggers = { { on = D.ON_CAST, ability = 10, onlyEcho = 1, effect = D.EFF_RESET, a = 41 } } })
  add({ id = CARD.RECALL, kind = T, family = 3, icon = 310733, needs = D.TAG_TOTEM, abilities = { 43 },
    triggers = { { on = D.ON_EXPIRE, elem = D.FIRE_ELEM, effect = D.EFF_EXTRA, a = 43, b = 1, c = 10000 } } })
  add({ id = CARD.BOUND, kind = T, family = 3, icon = 136100, needsCard = CARD.EB, onWard = 102,
    abilities = { 44 } })
  add({ id = CARD.SAYGE, kind = T, icon = 134334, triggers = { { on = D.ON_WAVE, effect = D.EFF_BUFF, a = 7 } } })
  add({ id = CARD.FOCUS, kind = T, family = 3, icon = 136057, maxPicks = 2, needs = D.TAG_TOTEM,
    mods = { { stat = D.M_LIFE, tag = D.TAG_TOTEM, value = 2500 } } })
  add({ id = CARD.MOXIE, kind = ST, icon = 136054, maxPicks = 5, mods = { { stat = D.M_MAX_HP, value = 1000 } } })
  add({ id = CARD.ZAND, kind = T, icon = 132107,
    mods = { { stat = D.M_BUFF_DURATION, tag = D.TAG_ULT, value = 3000 } } })
  add({ id = CARD.SONG, kind = ST, icon = 135934, maxPicks = 3, mods = { { stat = D.M_RANGE_BP, value = 1000 } } })
  c.waves = {
    { at = 0, groups = { { enemy = FX_SWARM, count = 1, every = 1, delay = 0 } } },
    { at = 100000, groups = { { enemy = FX_SWARM, count = 1, every = 1, delay = 0 } } },
  }
  return c
end
ns.Content.sets.FXNEW = fxNew()
do
  local function withMods(mods)
    local c = fxNew()
    c.tower.mods = { NOCRIT[1], mods[1] }
    return c
  end
  local one = fxNew()
  abilityById(one, 40).cap = 1
  ns.Content.sets.FXSPLASHONE = one
  ns.Content.sets.FXSPLASHWIDE = withMods({ { stat = D.M_RADIUS, tag = D.TAG_MELEE, value = 5000 } })
  ns.Content.sets.FXBUFFCUT = withMods({ { stat = D.M_BUFF_DURATION, value = -20000 } })
  ns.Content.sets.FXFRAIL = withMods({ { stat = D.M_MAX_HP, value = -5000 } })
  ns.Content.sets.FXNOHP = withMods({ { stat = D.M_MAX_HP, value = -20000 } })
  local waves = fxNew()
  waves.waves = {}
  for w = 1, 3 do
    waves.waves[w] = { at = (w - 1) * 300, groups = { { enemy = FX_SWARM, count = 4, every = 10, delay = 0 } } }
  end
  ns.Content.sets.FXWAVES = waves
end
ns.Content.sets.FXRANGEBP = fxContent({ 1 }, { { stat = D.M_RANGE, value = 10 }, { stat = D.M_RANGE_BP, value = 1000 } })
ns.Content.sets.FXRANGEFAR = fxContent({ 1 }, { { stat = D.M_RANGE_BP, value = 10000 } })
do
  local function ward(c, id)
    for _, x in ipairs(c.wards) do
      if x.id == id then return x end
    end
  end
  -- The largest tower, longest totem life and longest buff, all raised.
  local huge = fxNew()
  huge.tower.hp = D.MAX_HP
  huge.tower.mods = { NOCRIT[1], { stat = D.M_MAX_HP, value = 5000 } }
  ward(huge, 101).life = D.MAX_TICKS
  huge.buffs[3].duration = D.MAX_TICKS
  ns.Content.sets.FXHUGE = huge
  local earth = fxNew()
  ward(earth, 102).mods = { { stat = D.M_DAMAGE, value = 10000 } }
  ns.Content.sets.FXEARTHDMG = earth
  local fixed = fxNew()
  ward(fixed, 104).fixedLife = 1
  ns.Content.sets.FXFIXED = fixed
  local magma = fxNew()
  for _, x in ipairs(magma.cards) do
    if x.id == CARD.MAGMA then x.maxRank = 2 end
  end
  ns.Content.sets.FXMAGMA2 = magma
end

-- The status entry of spec id on slot s, or 0.
local function statusEntry(w, s, id)
  local p = w.spec.statusIndex[id]
  local base = (s - 1) * World.STATUS_SLOTS
  for k = base + 1, base + World.STATUS_SLOTS do
    if w.st.spec[k] == p then return k end
  end
  return 0
end

-- Fires ability id once from the tower, after the enemy phase, and returns
-- whether it fired, its hit events and its area events.
local function fireEvents(w, id)
  afterEnemies(w)
  World.rebuildGrid(w)
  Sim.drainEvents(w, function() end)
  local fired = Sim.Abil.fire(w, abilityRow(w, id))
  local hits, areas = {}, {}
  Sim.drainEvents(w, function(kind, a, b, x, y, v)
    if kind == "hit" then hits[#hits + 1] = { tgt = b, amount = math.floor(v / 2) } end
    if kind == "area" then areas[#areas + 1] = { id = b, x = x, y = y, radius = v } end
  end)
  return fired, hits, areas
end

local checkCandidates = T.checkCandidates

local function reason(w)
  local _, err = Sim.restore(Sim.snapshot(w))
  return err
end

test("cards: the kit card ranks the tower's attack, takes no slot and weighs no family", function()
  local w = fxRun("FXNEW")
  local kit = w.spec.cardIndex[CARD.KIT]
  eq(w.card.picks[kit], 1, "owned from the start")
  eq(Sim.Draft.rank(w, kit), 1, "at the bolt's rank")
  eq(#offers(w), 3, "the starter draft holds the starters only")
  own(w, CARD.WF)
  local cand = expectedCandidates(w)
  eq(cand[CARD.KIT .. ":2"], 60, "its Rank card, a Common while no other Elemental card is owned")
  eq(cand[CARD.FS .. ":0"], 60, "the kit card does not weigh its family")
  check(not cand[CARD.KIT .. ":0"], "never the card itself")
  checkCandidates(w, "Windfury Weapon owned")
  own(w, CARD.CL)
  cand = expectedCandidates(w)
  eq(cand[CARD.KIT .. ":2"], 180, "an Elemental card triples it")
  check(cand[CARD.FS .. ":0"], "two spells and the kit card leave a slot free")
  checkCandidates(w, "two spells owned")
  local bolt = ownedRow(w, 1, w.towerSlot)
  for rank = 2, 4 do own(w, CARD.KIT, rank) end
  eq(w.abl.rank[bolt], 4, "Rank cards raise the bolt")
  check(not expectedCandidates(w)[CARD.KIT .. ":5"], "up to rank 4")
  own(w, CARD.EB)
  own(w, CARD.SEAR)
  cand = expectedCandidates(w)
  check(not cand[CARD.EB .. ":2"], "a totem with one rank has no Rank card")
  check(cand[CARD.SEAR .. ":2"], "others rank up")
  checkCandidates(w, "top ranks")
  local back = assert(Sim.restore(Sim.snapshot(w)))
  eq(back.card.picks[kit], 1, "restored")
  eq(back.abl.rank[bolt], 4, "with its rank")
  for _, k in ipairs({ 0, 2 }) do
    w.card.picks[kit] = k
    eq(reason(w), "snapshot card out of range", "a kit card owned " .. k .. " times")
  end
  w.card.picks[kit] = 1
  check(reason(w) == nil, "sound again")
end)

test("cards: needed cards, chance boosts and talents that add to a ward", function()
  local w = fxRun("FXNEW")
  own(w, CARD.WF)
  local cand = expectedCandidates(w)
  check(cand[CARD.ELW .. ":0"], "Elemental Weapons once Windfury Weapon is owned")
  for _, id in ipairs({ CARD.EM, CARD.SSR, CARD.BOUND }) do check(not cand[id .. ":0"], id .. " waits for its card") end
  checkCandidates(w, "needs not met")
  own(w, CARD.CL)
  own(w, CARD.SS)
  own(w, CARD.EB)
  cand = expectedCandidates(w)
  for _, id in ipairs({ CARD.EM, CARD.SSR, CARD.BOUND }) do check(cand[id .. ":0"], id .. " once its card is owned") end
  checkCandidates(w, "needs met")

  local g = w.spec.cards[w.spec.cardIndex[CARD.WF]].triggers[1]
  eq(w.cache.chance[g], 2000, "Windfury Weapon: 20%")
  own(w, CARD.ELW)
  eq(w.cache.chance[g], 2500, "+5% for Elemental Weapons")
  own(w, CARD.ELW)
  own(w, CARD.ELW)
  eq(w.cache.chance[g], 3500, "+15% for three picks")
  eq(assert(Sim.restore(Sim.snapshot(w))).cache.chance[g], 3500, "rebuilt on restore")

  local earth = w.elem.slot[D.EARTH]
  own(w, CARD.BOUND)
  eq(rowCount(w, 44), 0, "Earthbound waits for the next Earthbind")
  local foe = tough(w, park(w, 1, 10, 0))
  check(Sim.Effect.damage(w, foe, earth, 1000000000, 0), "the totem dies")
  local roots, earth2 = 0, 0
  -- It drops again at 20 and lives until 320.
  while w.tick < 330 do
    for _, a in ipairs(stepFor(w, "area")) do
      if a.b == 44 then roots = roots + 1 end
    end
    if earth2 == 0 and w.elem.slot[D.EARTH] > 0 then
      earth2 = w.elem.slot[D.EARTH]
      check(ownedRow(w, 44, earth2) > 0 and ownedRow(w, 22, earth2) > 0, "the next Earthbind pulses and roots")
      eq(ownedRow(w, 44, w.towerSlot), 0, "the root never joins the tower")
    end
  end
  check(earth2 > 0, "Earthbind dropped again")
  eq(roots, 1, "one root per drop")
  check(w.ent.rootUntil[foe] > 0, "the enemy beside it was rooted")
end)

test("effects: a splash strikes around its target at a share; the cap keeps the nearest", function()
  local w = fxRun("FXNEW")
  local p = park(w, 1, 15, 0)
  local near = park(w, 1, 20, 8)
  park(w, 1, 28, 0)
  local fired, hits, areas = fireEvents(w, 40)
  check(fired, "Lava Lash fires")
  eq(#hits, 2, "its target and the enemy within 12 of it")
  eq(hits[1].tgt, idOf(w, p), "the target first")
  eq(hits[1].amount, 200, "200% U")
  eq(hits[2].tgt, idOf(w, near), "then the splash")
  eq(hits[2].amount, 100, "at half")
  eq(#areas, 1, "one area event")
  eq(areas[1].x, 15 * 256, "at the target")
  eq(areas[1].radius, 12 * 256, "of radius 12")
  w.ent.hp[p] = 1
  fired, hits = fireEvents(w, 40)
  check(not w.ent.alive[p], "a target that dies")
  eq(#hits, 2, "still splashes")
  eq(hits[2].tgt, idOf(w, near), "around where it stood")

  local solo = fxRun("FXNEW")
  park(solo, 1, 15, 0)
  fired, hits, areas = fireEvents(solo, 40)
  eq(#hits, 1, "alone, the target only")
  eq(#areas, 0, "and no area")

  local one = fxRun("FXSPLASHONE")
  park(one, 1, 15, 0)
  park(one, 1, 20, 8)
  local closest = park(one, 1, 15, -5)
  fired, hits = fireEvents(one, 40)
  eq(#hits, 2, "a cap of one splashes one enemy")
  eq(hits[2].tgt, idOf(one, closest), "the nearest to the target")

  local wide = fxRun("FXSPLASHWIDE")
  park(wide, 1, 15, 0)
  park(wide, 1, 20, 8)
  park(wide, 1, 28, 0)
  fired, hits, areas = fireEvents(wide, 40)
  eq(#hits, 3, "+50% radius reaches 18")
  eq(areas[1].radius, 18 * 256, "and the area shows it")
end)

test("effects: a mark with charges ends with the last hit that reads it", function()
  local w = fxRun("FXNEW")
  local own0 = {}
  for r = 1, w.abl.n do own0[r] = w.abl.state[r] ~= 0 end
  local e = tough(w, park(w, 1, 15, 0))
  fireOnce(w, 41)
  check(Sim.Target.hasMark(w, e, D.MARK_STORM), "Stormstrike marks")
  local k = statusEntry(w, e, 3)
  check(k > 0, "with its status")
  eq(w.st.value[k], 2, "of two charges")
  local _, hits = fireOnce(w, 1)
  eq(hits[1].amount, 120, "a bolt reads the mark: +20%")
  eq(w.st.value[k], 1, "and spends a charge")
  _, hits = fireOnce(w, 2)
  eq(hits[1].amount, 100, "Chain Lightning does not read it")
  eq(w.st.value[k], 1, "and spends nothing")
  afterEnemies(w)
  Sim.drainEvents(w, function() end)
  Sim.Abil.fire(w, abilityRow(w, 1))
  local ended, amount = -1, 0
  Sim.drainEvents(w, function(kind, a, b, x, y, v)
    if kind == "status" and b == 3 then ended = v end
    if kind == "hit" then amount = math.floor(v / 2) end
  end)
  eq(amount, 120, "the second bolt reads it too")
  eq(ended, w.tick, "and ends it at once")
  check(not Sim.Target.hasMark(w, e, D.MARK_STORM), "the mark is gone")
  eq(statusEntry(w, e, 3), 0, "and its entry")
  _, hits = fireOnce(w, 1)
  eq(hits[1].amount, 100, "a third bolt gets nothing")
  fireOnce(w, 41)
  fireOnce(w, 1)
  fireOnce(w, 41)
  k = statusEntry(w, e, 3)
  eq(w.st.value[k], 2, "a refresh restores both charges")
  for _, v in ipairs({ 0, 3 }) do
    w.st.value[k] = v
    eq(reason(w), "snapshot status out of range", v .. " charges left of 2")
  end
  w.st.value[k] = 1
  -- The rows fireOnce added are no pick's: free them before the restore.
  for r = 1, w.abl.n do
    if w.abl.state[r] ~= 0 and not own0[r] then
      for _, f in ipairs(World.ABL_FIELDS) do w.abl[f][r] = 0 end
    end
  end
  check(reason(w) == nil, "one left is sound")
end)

test("buffs: a timed talent, a cooldown override and buff duration modifiers", function()
  local w = fxRun("FXNEW")
  own(w, CARD.CL)
  own(w, CARD.EM)
  check(ownedRow(w, 42, w.towerSlot) > 0, "Elemental Mastery joins the tower on its own cooldown")
  tough(w, park(w, 1, 30, 0))
  local shots = {}
  while w.tick < 1000 do
    local t = w.tick
    for _, s in ipairs(stepFor(w, "shot")) do
      if s.v == 2 then shots[#shots + 1] = t end
    end
  end
  -- Tick 0: Chain Lightning fires, then the buff makes it ready again.
  eq(table.concat(shots, " "),
    "0 1 31 61 91 121 151 181 211 271 331 391 451 511 571 631 691 751 811 871 901 931 961 991",
    "every 30 ticks while the buff lasts, every 60 after; ready when it starts")

  own(w, CARD.ZAND)
  local r = Sim.Buff.apply(w, w.spec.buffIndex[3])
  eq(w.buf.endAt[r], w.tick + 520, "Zandalar: +30% for an ultimate's buff")
  r = Sim.Buff.apply(w, w.spec.buffIndex[7])
  eq(w.buf.endAt[r], w.tick + 200, "not for another")
  local cut = fxRun("FXBUFFCUT")
  r = Sim.Buff.apply(cut, cut.spec.buffIndex[7])
  eq(cut.buf.endAt[r], cut.tick + 1, "a buff cut to nothing lasts a tick")
end)

test("allies: an expiry runs its triggers while the ally stands; the nova centres on it", function()
  local w = fxRun("FXNEW")
  own(w, CARD.CL)
  own(w, CARD.SEAR)
  own(w, CARD.EB)
  own(w, CARD.RECALL)
  check(ownedRow(w, 43, w.towerSlot) > 0, "the nova is a tower row")
  check(not fireOnce(w, 43), "with no target it waits")
  local ent, elem = w.ent, w.elem
  local fire, earth = elem.slot[D.FIRE_ELEM], elem.slot[D.EARTH]
  ent.x[fire] = 50 * 256
  local near = tough(w, park(w, 1, 60, 0))
  tough(w, park(w, 1, 10, 0))
  -- Steps three ticks after s's life is set to end at the next one; returns
  -- the novas and the targets of 75-damage hits.
  local function expire(s)
    local novas, hits = {}, {}
    ent.lifeEnd[s] = w.tick + 1
    for _ = 1, 3 do
      Sim.drainEvents(w, function() end)
      Sim.step(w)
      Sim.drainEvents(w, function(kind, a, b, x, y, v)
        if kind == "area" and b == 43 then novas[#novas + 1] = { x = x, y = y } end
        if kind == "hit" and math.floor(v / 2) == 75 then hits[#hits + 1] = b end
      end)
    end
    return novas, hits
  end
  eq(#expire(earth), 0, "an Earth totem's expiry does not recall")
  local novas, hits = expire(fire)
  eq(#novas, 1, "a Fire totem's does")
  eq(novas[1].x, 50 * 256, "at the totem")
  eq(#hits, 1, "75% U to one enemy")
  eq(hits[1], idOf(w, near), "the one beside it")
  eq(elem.slot[D.FIRE_ELEM], 0, "then the totem leaves")
  while elem.slot[D.FIRE_ELEM] == 0 and w.tick < 100 do Sim.step(w) end
  check(Sim.Effect.damage(w, near, elem.slot[D.FIRE_ELEM], 1000000000, 0), "the next one dies")
  local recalls = 0
  for _ = 1, 3 do
    for _, a in ipairs(stepFor(w, "area")) do
      if a.b == 43 then recalls = recalls + 1 end
    end
  end
  eq(recalls, 0, "a totem that dies does not recall")
end)

test("allies: an ally that left earlier in an expiry pass no longer counts for the next", function()
  -- Earthbind gives +100% damage here. Both totems expire on one tick, the
  -- first owned first; returns the nova's hits.
  local function novaHits(first, second)
    local w = fxRun("FXEARTHDMG")
    own(w, CARD.CL)
    own(w, first)
    own(w, second)
    own(w, CARD.RECALL)
    local ent, elem = w.ent, w.elem
    local fire = elem.slot[D.FIRE_ELEM]
    ent.x[fire] = 50 * 256
    tough(w, park(w, 1, 60, 0))
    ent.lifeEnd[fire] = w.tick + 1
    ent.lifeEnd[elem.slot[D.EARTH]] = w.tick + 1
    local hits, nova = {}, false
    for _ = 1, 3 do
      Sim.drainEvents(w, function() end)
      Sim.step(w)
      Sim.drainEvents(w, function(kind, a, b, x, y, v)
        if kind == "area" then
          nova = b == 43
        elseif kind == "hit" then
          if nova then hits[#hits + 1] = math.floor(v / 2) end
        else
          nova = false
        end
      end)
    end
    return table.concat(hits, " ")
  end
  eq(novaHits(CARD.EB, CARD.SEAR), "75", "Earthbind left first: 75% U")
  eq(novaHits(CARD.SEAR, CARD.EB), "150", "Earthbind still stands: doubled")
end)

test("modifiers: totem life, the tower's max health and range as a share", function()
  local w = fxRun("FXNEW")
  own(w, CARD.CL)
  own(w, CARD.FOCUS)
  own(w, CARD.SEAR)
  local ent, elem = w.ent, w.elem
  local fire = elem.slot[D.FIRE_ELEM]
  eq(ent.lifeEnd[fire], w.tick + 750, "Totemic Focus: +25% life")
  own(w, CARD.FOCUS)
  eq(ent.lifeEnd[fire], w.tick + 750, "a standing totem keeps its life")
  own(w, CARD.EB)
  eq(ent.lifeEnd[elem.slot[D.EARTH]], w.tick + 450, "two picks: +50%")

  local t = w.towerSlot
  ent.hp[t] = ent.maxHp[t] - 500000
  own(w, CARD.MOXIE)
  eq(ent.maxHp[t], 2200000, "+10% max health")
  eq(ent.hp[t], 1700000, "health moves with the maximum")
  own(w, CARD.MOXIE)
  eq(ent.maxHp[t], 2400000, "+20% for two picks")
  eq(ent.hp[t], 1900000, "health follows again")
  eq(assert(Sim.restore(Sim.snapshot(w))).ent.maxHp[t], 2400000, "kept on restore")
  local frail = fxRun("FXFRAIL")
  eq(frail.ent.maxHp[frail.towerSlot], 1000000, "a run starts with its max health modifiers")
  eq(frail.ent.hp[frail.towerSlot], 1000000, "at full health")
  local none = fxRun("FXNOHP")
  eq(none.ent.maxHp[none.towerSlot], 1, "max health never drops below 1")
  eq(none.ent.hp[none.towerSlot], 1, "nor health")
  local fixed = fxRun("FXFIXED")
  own(fixed, CARD.FOCUS)
  own(fixed, CARD.CAP)
  eq(fixed.ent.lifeEnd[fixed.elem.slot[D.AIR]], fixed.tick + 41, "a fixed life ignores Totemic Focus")
  own(fixed, CARD.SEAR)
  eq(fixed.ent.lifeEnd[fixed.elem.slot[D.FIRE_ELEM]], fixed.tick + 750, "another totem's does not")

  local r = fxRun("FXNEW")
  park(r, 1, 64, 0)
  check(not fireOnce(r, 1), "a 60 range misses at 64")
  own(r, CARD.SONG)
  check(fireOnce(r, 1), "Songflower: +10% range reaches 66")
  local function reaches(class, x)
    local v = fxRun(class)
    local e = park(v, 1, 0, 0)
    v.ent.x[e] = x
    return fireOnce(v, 1)
  end
  check(reaches("FXRANGEBP", 77 * 256), "+10, then +10%: 77")
  check(not reaches("FXRANGEBP", 77 * 256 + 1), "not past 77")
  check(reaches("FXRANGEFAR", 99 * 256), "+100% stops below the spawn ring: 99")
  check(not reaches("FXRANGEFAR", 99 * 256 + 1), "not 120")
end)

test("modifiers: max health, ally life and buff duration stop at their limits", function()
  local w = fxRun("FXHUGE")
  local ent, t = w.ent, w.towerSlot
  eq(ent.maxHp[t], D.MAX_HP, "+50% on the largest tower stops at the limit")
  eq(ent.hp[t], D.MAX_HP, "at full health")
  own(w, CARD.MOXIE)
  eq(ent.maxHp[t], D.MAX_HP, "and stays there")
  check(reason(w) == nil, "a sound snapshot")
  own(w, CARD.FOCUS)
  own(w, CARD.SEAR)
  eq(ent.lifeEnd[w.elem.slot[D.FIRE_ELEM]], w.tick + D.MAX_TICKS, "+25% on the longest life stops at the limit")
  own(w, CARD.ZAND)
  local r = Sim.Buff.apply(w, w.spec.buffIndex[3])
  eq(w.buf.endAt[r], w.tick + D.MAX_TICKS, "and +30% on the longest buff")
end)

test("snapshots: restore rejects health out of range and a max health its modifiers do not give", function()
  local w = fxRun("FXNEW")
  own(w, CARD.MOXIE)
  local ent, t = w.ent, w.towerSlot
  local e = park(w, 1, 30, 0)
  check(reason(w) == nil, "sound")
  local max, hp = ent.maxHp[t], ent.hp[t]
  ent.hp[t] = max + 1
  eq(reason(w), "snapshot health out of range", "health above the maximum")
  ent.hp[t] = hp
  ent.maxHp[e], ent.hp[e] = 0, 0
  eq(reason(w), "snapshot health out of range", "no maximum")
  ent.maxHp[e], ent.hp[e] = 100, 100
  check(reason(w) == nil, "sound again")
  ent.maxHp[t], ent.hp[t] = max - 1, max - 1
  eq(reason(w), "snapshot health out of range", "a maximum the modifiers do not give")
end)

test("cards: a totem that replaces another keeps the slot's rank up to its own top rank", function()
  local w = fxRun("FXMAGMA2")
  local elem, F = w.elem, D.FIRE_ELEM
  own(w, CARD.SEAR)
  own(w, CARD.SEAR, 2)
  own(w, CARD.SEAR, 3)
  eq(elem.rank[F], 3, "Searing at rank 3")
  own(w, CARD.MAGMA)
  eq(elem.rank[F], 2, "Magma, top rank 2, takes the slot at rank 2")
  eq(w.abl.rank[ownedRow(w, 37, elem.slot[F])], 2, "and its totem acts at rank 2")
  check(not expectedCandidates(w)[CARD.MAGMA .. ":3"], "with no Rank card past it")
  checkCandidates(w, "Magma at its top rank")
  own(w, CARD.SEAR)
  eq(elem.rank[F], 2, "Searing back keeps rank 2")
  -- A step clears the replaced totems out of the entity order.
  Sim.step(w)
  check(reason(w) == nil, "a sound snapshot")
  own(w, CARD.MAGMA)
  Sim.step(w)
  elem.rank[F] = 3
  eq(reason(w), "snapshot card out of range", "a slot above its card's top rank")
end)

test("triggers: one marked onlyEcho hears only echoes and extra attacks", function()
  local w = fxRun("FXNEW")
  own(w, CARD.WF)
  own(w, CARD.SS)
  own(w, CARD.SSR)
  local wf = w.spec.cards[w.spec.cardIndex[CARD.WF]].triggers[1]
  local e = tough(w, park(w, 1, 10, 0))
  local ss, swing = ownedRow(w, 41, w.towerSlot), ownedRow(w, 10, w.towerSlot)
  afterEnemies(w)
  World.rebuildGrid(w)
  w.cache.chance[wf] = 0
  w.abl.acc[ss] = 100 * D.BP
  Sim.Abil.fireAt(w, swing, e, D.BP, 0, 0)
  eq(w.abl.acc[ss], 100 * D.BP, "a plain swing leaves Stormstrike alone")
  Sim.Abil.fireAt(w, swing, e, D.BP, 1, 0)
  eq(w.abl.acc[ss], 0, "an extra swing resets it")
  w.abl.acc[ss] = 100 * D.BP
  w.cache.chance[wf] = D.BP
  Sim.Abil.fireAt(w, swing, e, D.BP, 0, 0)
  eq(w.abl.acc[ss], 0, "so does a Windfury proc")
end)

test("triggers: a wave start runs its triggers before the wave spawns", function()
  local w = fxRun("FXWAVES")
  own(w, CARD.CL)
  own(w, CARD.SAYGE)
  local sayge = w.spec.buffIndex[7]
  local order = {}
  Sim.drainEvents(w, function() end)
  Sim.step(w)
  Sim.drainEvents(w, function(kind, a) order[#order + 1] = kind == "buff" and kind .. a or kind end)
  local buffAt, spawnAt = 0, 0
  for i, k in ipairs(order) do
    if k == "buff7" and buffAt == 0 then buffAt = i end
    if k == "spawn" and spawnAt == 0 then spawnAt = i end
  end
  check(buffAt > 0 and spawnAt > buffAt, "Sayge's Fortune comes before the first spawn")
  eq(w.buf.endAt[buffRow(w, sayge)], 200, "for 200 ticks from the wave's start")
  -- Wave 1 is cleared after its buff ends, so the draft comes early.
  local guard = 0
  while w.draft.open == 0 and guard < 400 do
    Sim.step(w)
    guard = guard + 1
  end
  eq(w.draft.open, 1, "the draft after wave 1")
  local start = w.tick
  check(start > 200 and start < 300, "wave 1 cleared after the buff, before its 300 ticks: " .. start)
  eq(buffRow(w, sayge), 0, "the buff ended")
  Sim.queueInput(w, "pick", 0)
  Sim.step(w)
  eq(w.wave, 2, "wave 2 starts")
  local r = buffRow(w, sayge)
  check(r > 0, "and the buff with it")
  eq(w.buf.endAt[r], start + 200, "for its own 200 ticks")
end)

test("content: compile rejects kit cards, boosts, ward talents and fields that cannot work", function()
  local function rejects(edit, msg)
    local c = fxNew()
    edit(c)
    local ok, err = pcall(Sim.compile, c)
    check(not ok, msg .. ": accepted")
    eq(err, msg, "the rule that fires")
  end
  local function card(c, id)
    for _, x in ipairs(c.cards) do
      if x.id == id then return x end
    end
  end
  check(pcall(Sim.compile, fxNew()), "the base content compiles")
  rejects(function(c) c.statuses[3].power = 100 end, "a status with charges deals no damage")
  rejects(function(c) c.statuses[3].period = 20 end, "a status with charges deals no damage")
  rejects(function(c) c.statuses[3].charges = 101 end, "content field charges out of range")
  rejects(function(c) abilityById(c, 40).splashBp = nil end, "a splash needs a strike and a power")
  rejects(function(c) abilityById(c, 44).splash, abilityById(c, 44).splashBp = 10, 5000 end,
    "a splash needs a strike and a power")
  rejects(function(c) abilityById(c, 40).origin = D.ORIGIN_TARGET end, "only an area has an origin")
  rejects(function(c) abilityById(c, 43).origin = D.ORIGIN_ALLY + 1 end, "content field origin out of range")
  rejects(function(c) c.tower.mods = { { stat = D.M_MAX_HP, tag = D.TAG_SPELL, value = 1000 } } end,
    "max health has no tag or school")
  rejects(function(c) c.tower.mods = { { stat = D.M_MAX_HP, school = D.FIRE, value = 1000 } } end,
    "max health has no tag or school")
  rejects(function(c) c.buffs[6].cdTag = nil end, "a cooldown override needs a tag")
  rejects(function(c) c.buffs[6].cdTag = D.TAG_CHAIN + D.TAG_SPELL end, "cdTag must be a single bit")
  rejects(function(c) card(c, CARD.SSR).triggers[1].noEcho = 1 end, "a trigger takes echoes or not")
  rejects(function(c) card(c, CARD.SAYGE).triggers[1].elem = D.FIRE_ELEM end, "only an expiry filters on an element")
  local KIT = "a kit card is a spell card of the tower's own abilities"
  rejects(function(c) card(c, CARD.KIT).kind = D.CARD_TALENT end, KIT)
  rejects(function(c) card(c, CARD.KIT).starter = 1 end, KIT)
  rejects(function(c) card(c, CARD.KIT).triggers = { OVERLOAD } end, KIT)
  -- A kit card names a starting totem only, which no other card owns.
  rejects(function(c) card(c, CARD.KIT).abilities, card(c, CARD.KIT).ward = nil, 103 end, "two owners for one totem")
  rejects(function(c) card(c, CARD.KIT).abilities = { 37 } end, "a kit card ranks the tower's abilities")
  rejects(function(c) card(c, CARD.ELW).chanceBp = nil end, "a chance boost needs a card and a value")
  rejects(function(c) card(c, CARD.ELW).chanceOf = nil end, "a chance boost needs a card and a value")
  rejects(function(c) card(c, CARD.ELW).chanceOf = CARD.FS end, "a chance boost needs a card with triggers")
  rejects(function(c) card(c, CARD.ELW).chanceOf = CARD.ELW end, "a card names itself")
  rejects(function(c) card(c, CARD.ELW).needsCard = CARD.ELW end, "a card names itself")
  rejects(function(c) card(c, CARD.ELW).needsCard = 1 end, "content names an unknown card")
  rejects(function(c) card(c, CARD.BOUND).kind = D.CARD_STAT end, "a talent adds abilities to a ward")
  rejects(function(c) card(c, CARD.BOUND).abilities = nil end, "a talent adds abilities to a ward")
  rejects(function(c) card(c, CARD.BOUND).onWard, card(c, CARD.BOUND).maxPicks = nil, 2 end,
    "a talent's abilities are passive or timed")
  rejects(function(c) card(c, CARD.BOUND).onWard = 999 end, "content names an unknown ward")
  rejects(function(c) card(c, CARD.EB).maxRank = 5 end, "content field maxRank out of range")
  rejects(function(c) card(c, CARD.EB).maxRank = 0 end, "content field maxRank out of range")
  rejects(function(c) abilityById(c, 43).passive = nil end, "an area centred on a trigger's target is passive")
  local function onWave(t)
    return function(c) card(c, CARD.SAYGE).triggers[1] = t end
  end
  local ROWLESS = "this event has no ability to repeat"
  rejects(onWave({ on = D.ON_WAVE, onlyEcho = 1, effect = D.EFF_BUFF, a = 7 }), "only an ability's events have echoes")
  rejects(onWave({ on = D.ON_WAVE, effect = D.EFF_EXTRA, b = 1, c = 10000 }), ROWLESS)
  rejects(onWave({ on = D.ON_WAVE, effect = D.EFF_ECHO, a = 20, b = 5000 }), ROWLESS)
  rejects(onWave({ on = D.ON_EXPIRE, effect = D.EFF_EXTRA, b = 1, c = 10000 }), ROWLESS)
  rejects(onWave({ on = D.ON_DOT, effect = D.EFF_EXTRA, b = 1, c = 10000 }), ROWLESS)
  rejects(onWave({ on = D.ON_HIT_TAKEN, effect = D.EFF_ECHO, a = 20, b = 5000 }), ROWLESS)
  rejects(onWave({ on = D.ON_WAVE, effect = D.EFF_ZAP, a = 2, b = 12 }), "a zap needs an enemy target")
  rejects(onWave({ on = D.ON_EXPIRE, effect = D.EFF_ZAP, a = 2, b = 12 }), "a zap needs an enemy target")
  local EXPIRY = "an expiry fires only an area centred on the ally"
  rejects(function(c) card(c, CARD.RECALL).triggers[1].a = 44 end, EXPIRY)
  rejects(function(c) card(c, CARD.RECALL).triggers[1].a = 40 end, EXPIRY)
  local NOSCHOOL = "life and buff duration have no school"
  rejects(function(c) card(c, CARD.FOCUS).mods[1].school = D.FIRE end, NOSCHOOL)
  rejects(function(c) card(c, CARD.ZAND).mods[1].school = D.NATURE end, NOSCHOOL)
  local MAXHP = "max health comes from the tower and its cards"
  rejects(function(c) c.buffs[7].mods = { { stat = D.M_MAX_HP, value = 1000 } } end, MAXHP)
  rejects(function(c) c.wards[3].mods = { { stat = D.M_MAX_HP, value = 1000 } } end, MAXHP)
  rejects(function(c) c.tower.hp = D.MAX_HP + 1 end, "content field hp out of range")
  rejects(function(c) c.wards[1].life = D.MAX_TICKS + 1 end, "content field life out of range")
  rejects(function(c) c.buffs[7].duration = D.MAX_TICKS + 1 end, "content field duration out of range")
  rejects(function(c) c.wards[4].fixedLife = 2 end, "content field fixedLife out of range")

  local spec = Sim.compile(fxNew())
  local wf = spec.cards[spec.cardIndex[CARD.WF]]
  eq(wf.boostN, 1, "Windfury Weapon lists its boost")
  eq(wf.boosts[1], spec.cardIndex[CARD.ELW], "Elemental Weapons")
  local eb = spec.wards[spec.wardIndex[102]]
  eq(eb.cardN, 1, "Earthbind lists the talent that adds to it")
  eq(eb.cards[1], spec.cardIndex[CARD.BOUND], "Earthbound")
  check(Int.hasBit(eb.tags, D.TAG_TOTEM), "a totem has the Totem tag")
  check(Int.hasBit(spec.buffs[spec.buffIndex[3]].tags, D.TAG_ULT), "an ultimate's buff has the Ultimate tag")
  check(not Int.hasBit(spec.buffs[spec.buffIndex[6]].tags, D.TAG_ULT), "another buff does not")
  check(Int.hasBit(spec.pets[1].tags, D.TAG_PET), "a pet has the Pet tag")
end)

---------------------------------------------------------------------------
-- Shared content and the legacy set

test("content: the shared neutral cards and buff, and the legacy set's roster and waves", function()
  local Content = ns.Content
  local shared = Content.shared
  check(shared.enemies == nil and shared.waves == nil and shared.kinds == nil, "no roster in the shared content")
  local legacy = Content.legacy
  eq(#legacy.waves, 20, "the legacy set's waves")
  eq(#legacy.enemies, 10, "the legacy set's roster")
  for name, kind in pairs(Content.legacyKinds) do
    check(kind >= 40 and kind <= 49, name .. " is a legacy kind")
    local found = false
    for _, e in ipairs(legacy.enemies) do found = found or e.kind == kind end
    check(found, name .. " is in the legacy roster")
    check(Content.visual[kind], name .. " has a look")
  end
  eq(#shared.cards, 10, "neutral cards")
  eq(shared.buffs[1].id, 6, "the Sayge buff is id 6")
  eq(#Content.classes, 9, "class keys")
  local seen = {}
  for _, class in ipairs(Content.classes) do
    check(not seen[class], class .. " listed twice")
    seen[class] = true
  end

  -- join makes a new list and leaves both of its own untouched.
  local a, b = { 1, 2 }, { 3 }
  local before = fp({ a, b })
  local j = shared.join(a, b)
  eq(fp(j), fp({ 1, 2, 3 }), "joined")
  check(j ~= a and j ~= b, "a new list")
  eq(fp({ a, b }), before, "inputs unchanged")
  eq(fp(shared.join({}, {})), fp({}), "two empty lists")
  eq(fp(shared.join({ 7 }, {})), fp({ 7 }), "an empty second list")
end)

test("content: every pinned content hash is a listed class's", function()
  local listed = {}
  for _, class in ipairs(ns.Content.classes) do listed[class] = true end
  for _, class in ipairs(sortedKeysAny(CLASS_CONTENT_HASH)) do
    check(listed[class], class .. " is pinned but not a listed class")
  end
end)

T.eachClass("its content hash is pinned", function(class)
  local set = ns.Content.sets[class]
  check(set, class .. " has a set")
  check(CLASS_CONTENT_HASH[class], class .. " has a pinned content hash")
  eq(Sim.contentHash(set), CLASS_CONTENT_HASH[class], class .. "'s content hash")
end)

-- Every table reachable from v, as a set.
local function tablesOf(v, out)
  out = out or {}
  if type(v) == "table" and not out[v] then
    out[v] = true
    for k, item in pairs(v) do
      tablesOf(k, out)
      tablesOf(item, out)
    end
  end
  return out
end

test("content: the legacy set is held fixed and shares no table with the live content", function()
  local Content = ns.Content
  local legacy = Content.legacy
  check(Content.sets[T.LEGACY] == legacy, "registered under its own key")
  eq(Sim.contentHash(legacy), LEGACY_CONTENT_HASH, "the legacy set's content hash")
  local spec = Sim.compile(legacy)
  eq(spec.cardN, 44 + 16 + 4, "44 cards, then 16 tree and 4 Keep nodes")
  eq(spec.enemyN .. " " .. spec.waveN, "10 20", "the legacy roster and its waves")
  for name, kind in pairs(Content.legacyKinds) do
    local found = false
    for _, e in ipairs(legacy.enemies) do found = found or e.kind == kind end
    check(found, name .. " is in its roster")
  end
  -- No table of it is a table of a class set, the shared content, the
  -- roster, the Keep or the fixture.
  local live = {}
  for _, class in ipairs(Content.classes) do tablesOf(Content.sets[class], live) end
  for _, v in ipairs({ Content.shared, Content.roster, Content.keepNodes, Content.fixture }) do tablesOf(v, live) end
  local shared = 0
  for t in pairs(tablesOf(legacy)) do
    if live[t] then shared = shared + 1 end
  end
  eq(shared, 0, "tables shared with the live content")
  -- Not shipped: no file of the TOC is under tests/.
  local f = assert(io.open(root .. "/KeystoneKeep/KeystoneKeep.toc", "rb"))
  local toc = f:read("*a")
  f:close()
  check(not toc:find("legacy", 1, true), "the TOC lists no legacy file")
  -- Every kind it can put on the board and every area it fires has a look.
  check(Content.visual[legacy.tower.kind], "the tower has a look")
  for _, list in ipairs({ legacy.enemies, legacy.wards, legacy.pets }) do
    for _, x in ipairs(list) do check(Content.visual[x.kind], "kind " .. x.kind .. " has a look") end
  end
end)

-- The legacy set, tough: a tower that does not fall and enemies with
-- fifteen times their health, so the fight crowds the tower. The run owns
-- every card at its pick limit; its totems change every 1000 ticks, so
-- each one expires at least once. The waves are the eight short ones of
-- T.TOUGH_WAVES, with the legacy roster they name (T.withToughWaves).

-- The legacy set on the tough waves, its tree and Keep kept, with no
-- point cap.
local function legacyTree()
  local c = deepCopy(ns.Content.legacy)
  c.tower.hp = 2000000
  c.rules.rareDraft, c.rules.pointsPerLevel = nil, nil
  T.withToughWaves(c)
  for _, e in ipairs(c.enemies) do e.hp = e.hp * 15 end
  return c
end
ns.Content.sets.LEGACYTREE = legacyTree()
-- The first ordinary enemy of the tough legacy set's roster.
local LEGACY_SWARMER = T.ordinaryEnemy(ns.Content.sets.LEGACYTREE)

local function legacyTough(ultimate)
  local c = legacyTree()
  -- The tree's gates, ultimates and placeable aside: everything at once.
  c.tree, c.keep = nil, nil
  for _, card in ipairs(c.cards) do card.node = nil end
  c.tower.ultimate = ultimate or 6
  return c
end
ns.Content.sets.LEGACYALL = legacyTough()
ns.Content.sets.LEGACYCOTE = legacyTough(8)
-- By element: Earthbind and Strength; Searing, Magma and Flametongue; Mana
-- Spring and Mana Tide; Capacitor.
local LEGACY_TOTEMS = { { 2484, 8075 }, { 3599, 8190, 8227 }, { 5675, 16190 }, { 192058 } }
local LEGACY_INPUTS = { [400] = { "ult" }, [500] = { "place", 20 * 256, 30 * 256 }, [1700] = { "place", -30 * 256, 0 } }

-- Before tick t's step: the cards, the totems and inputs due, Skip on a
-- draft.
local function legacyStep(w)
  local spec, picks = w.spec, w.card.picks
  if w.tick == 0 and w.draft.open == 1 and w.draft.n == 0 then
    own(w, 421)
    for c = 1, spec.cardN do
      local card = spec.cards[c]
      if card.ward == 0 and card.hidden == 0 then
        while picks[c] < card.maxPicks do own(w, card.id) end
      end
    end
  end
  if w.tick % 1000 == 0 then
    local k = w.tick / 1000
    for _, list in ipairs(LEGACY_TOTEMS) do
      local id = list[1 + k % #list]
      if picks[spec.cardIndex[id]] == 0 then own(w, id) end
    end
  end
  local input = LEGACY_INPUTS[w.tick]
  if input then Sim.queueInput(w, input[1], input[2], input[3]) end
  if w.draft.open == 1 then Sim.queueInput(w, "pick", 0) end
end

local function legacyRun(w, limit, each)
  while w.status == "running" and w.tick < limit do
    if each then each(w) end
    legacyStep(w)
    Sim.step(w)
  end
  return w
end

-- The legacy set with one far-off spawn: the board holds only the enemies
-- a test parks.
local function legacyQuiet()
  local c = legacyTough()
  c.waves = { { at = 0, groups = { { enemy = LEGACY_SWARMER, count = 1, every = 1, delay = 100000 } } } }
  return c
end
ns.Content.sets.LEGACYQUIET = legacyQuiet()

test("allies: a mine waits for an enemy within its trip radius, pulses after its fuse and comes back", function()
  local w = fxRun("LEGACYQUIET")
  local ent, abl = w.ent, w.abl
  own(w, 421)
  own(w, 192058)
  local s = w.elem.slot[D.AIR]
  check(s > 0, "Capacitor Totem dropped")
  local dropped = w.tick
  eq(ent.wait[s], 1, "it waits")
  eq(ent.lifeEnd[s], dropped + 600, "up to 600 ticks")
  local row = 0
  for r = 1, abl.n do
    if abl.state[r] ~= 0 and abl.owner[r] == s then row = r end
  end
  check(row > 0, "it owns its pulse")
  local acc = abl.acc[row]
  local swarmer = 0
  for i = 1, w.spec.enemyN do
    if w.spec.enemies[i].kind == LEGACY_SWARMER then swarmer = i end
  end
  local foe = park(w, swarmer, 41, 0)
  ent.maxHp[foe], ent.hp[foe] = 100000000, 100000000
  for _ = 1, 50 do Sim.step(w) end
  eq(ent.wait[s], 1, "an enemy at 41 does not trip it")
  eq(abl.acc[row], acc, "its rows hold")
  ent.x[foe] = 40 * 256
  w.grid.stale = true
  Sim.step(w)
  local tripped = w.tick - 1
  eq(ent.wait[s], 0, "an enemy at 40 trips it")
  eq(ent.lifeEnd[s], tripped + 41, "it leaves 41 ticks after the trip")
  local pulses = {}
  while w.tick <= tripped + 41 do
    for _, a in ipairs(stepFor(w, "area")) do
      if a.b == 34 then pulses[#pulses + 1] = w.tick - 1 end
    end
    if w.tick == tripped + 20 then
      local snap = Sim.snapshot(w)
      local copy = assert(Sim.restore(snap))
      for _ = 1, 30 do Sim.step(copy) end
      local probe = assert(Sim.restore(snap))
      for _ = 1, 30 do Sim.step(probe) end
      eq(Sim.hash(copy), Sim.hash(probe), "a restore mid-fuse continues the same way")
    end
  end
  eq(table.concat(pulses, " "), tostring(tripped + 40), "one pulse at the end of the fuse")
  check(ent.stunUntil[foe] > w.tick, "it stuns the enemy")
  check(not ent.alive[s], "then the totem leaves")
  eq(w.elem.nextAt[D.AIR], tripped + 41 + 359, "back 400 ticks after the trip")

  -- Nobody near: it stands out its life and leaves without a pulse.
  ent.x[foe] = 90 * 256
  w.grid.stale = true
  stepTo(w, tripped + 401)
  local s2 = w.elem.slot[D.AIR]
  check(s2 > 0 and ent.alive[s2], "dropped again")
  eq(ent.wait[s2], 1, "waiting again")
  local snap = Sim.snapshot(w)
  local copy = assert(Sim.restore(snap))
  eq(copy.ent.wait[s2], 1, "a restore keeps it waiting")
  local again = ent.lifeEnd[s2]
  local n = 0
  while w.tick <= again do
    for _, a in ipairs(stepFor(w, "area")) do
      if a.b == 34 then n = n + 1 end
    end
  end
  eq(n, 0, "no pulse with nobody in reach")
  check(not ent.alive[s2], "it left at the end of its life")
  eq(w.elem.nextAt[D.AIR], again + 359, "and comes back as after a trip")
  while copy.tick < w.tick do Sim.step(copy) end
  eq(Sim.hash(copy), Sim.hash(w), "the restored run matches")

  -- Restore bounds.
  local v = fxRun("LEGACYQUIET")
  own(v, 421)
  own(v, 192058)
  local m = v.elem.slot[D.AIR]
  v.ent.wait[m] = 2
  eq(reason(v), "snapshot mine out of range", "a wait flag other than 0 or 1")
  v.ent.wait[m] = 1
  v.ent.wait[v.towerSlot] = 1
  eq(reason(v), "snapshot mine out of range", "the tower never waits")
  v.ent.wait[v.towerSlot] = 0
  own(v, 2484)
  local eb = v.elem.slot[D.EARTH]
  v.ent.wait[eb] = 1
  eq(reason(v), "snapshot mine out of range", "a ward with no trip radius never waits")
  v.ent.wait[eb] = 0
  check(reason(v) == nil, "the fixed world restores")
end)

-- A mine (106, its pulse 37) as the only totem, its pulse wider than its
-- trip radius, and triggers on the bolt that name the pulse: an extra
-- firing, a later one, a reset, a counter that fires it when full, a zap,
-- and a cooldown override for totems.
local function fxMine()
  local c = fxAlly({ 1 }, { 106 }, { quiet = true, triggers = {
    { on = D.ON_CAST, ability = 1, effect = D.EFF_EXTRA, a = 37, b = 1, c = 10000 },
    { on = D.ON_CAST, ability = 1, effect = D.EFF_LATER, a = 37, b = 5, c = 10000 },
    { on = D.ON_CAST, ability = 1, effect = D.EFF_RESET, a = 37 },
    { on = D.ON_CAST, ability = 1, effect = D.EFF_COUNTER, a = 1, b = 5, c = 37 },
    { on = D.ON_HIT_TAKEN, effect = D.EFF_ZAP, a = 2, b = 37 },
    { on = D.ON_CAST, ability = 1, effect = D.EFF_BUFF, a = 6 },
  } })
  c.abilities[#c.abilities + 1] = { id = 37, act = D.ACT_AREA, cd = 1000, delay = 40, radius = 60,
    school = D.NATURE, tags = D.TAG_TOTEM, power = 5000 }
  c.wards[#c.wards + 1] = { id = 106, kind = 25, hpBp = 1000, life = 600, trip = 40, tripLife = 41,
    elem = D.AIR, abilities = { 37 } }
  c.buffs[6] = { id = 6, duration = 100, cdTag = D.TAG_TOTEM, cdTo = 1 }
  return c
end
ns.Content.sets.FXMINE = fxMine()

test("allies: no trigger fires, resets or hastens a mine that waits", function()
  local w = fxRun("FXMINE")
  local ent, abl = w.ent, w.abl
  local s = w.elem.slot[D.AIR]
  check(s > 0 and ent.wait[s] == 1, "the mine waits")
  local row = 0
  for r = 1, abl.n do
    if abl.state[r] ~= 0 and abl.owner[r] == s then row = r end
  end
  local fuse = abl.acc[row]
  eq(fuse, 40 * D.BP, "its fuse is set")
  local function pulses(fn)
    local n = 0
    Sim.drainEvents(w, function() end)
    fn()
    Sim.drainEvents(w, function(k, a, b) if k == "area" and b == 37 then n = n + 1 end end)
    return n
  end
  -- A totem drops on the tower: an enemy at 55 is in the reach of the bolt
  -- and the pulse, out of the trip radius.
  local foe = tough(w, park(w, 1, 55, 0))
  eq(distance(w, foe, s), 55 * 256, "out of the trip radius")
  local bolts = 0
  eq(pulses(function()
    for _ = 1, 60 do
      for _, h in ipairs(hitsOf(w, function() Sim.step(w) end)) do
        if h.tgt == idOf(w, foe) then bolts = bolts + 1 end
      end
    end
  end), 0, "the triggers leave it alone")
  check(bolts >= 3, "while the bolt fires and casts")
  check(buffRow(w, 6) > 0, "the override is up")
  eq(w.ctr.value[1], 5, "the full counter keeps its charge")
  eq(ent.wait[s] .. " " .. abl.acc[row], "1 " .. fuse, "it still waits, on its whole fuse")
  eq(pulses(function()
    Sim.Trigger.emit(w, D.ON_HIT_TAKEN, 0, 0, foe)
    Sim.Trigger.drain(w)
  end), 0, "a zap leaves it alone")
  eq(w.ctr.value[2], 3, "and spends no charge")
  eq(pulses(function()
    Sim.Trigger.delay(w, w.tick + 1, row, 0, D.BP, 0)
    for _ = 1, 3 do Sim.step(w) end
  end), 0, "a firing queued on its row is dropped")
  -- Tripped, the triggers reach it.
  ent.x[foe] = 20 * 256
  w.grid.stale = true
  Sim.step(w)
  eq(ent.wait[s], 0, "tripped")
  check(pulses(function() for _ = 1, 20 do Sim.step(w) end end) > 0, "the bolt's triggers fire it")
end)

test("determinism: a tough run of the legacy set is deterministic and restores exactly, Call of the Elements and the tree included", function()
  -- The whole tree with Call of the Elements: its later burst and the
  -- wave-start drops.
  local function make(class, seed)
    if class == "LEGACYTREE" then
      return Sim.newRun({ seed = seed, keystone = 1, class = class, nodes = 2 ^ 16 - 1, ult = 12, keep = { 5, 5 } })
    end
    return fxRun(class, seed)
  end
  for _, class in ipairs({ "LEGACYALL", "LEGACYCOTE", "LEGACYTREE" }) do
    local a, b = legacyRun(make(class, 5), 2600), legacyRun(make(class, 5), 2600)
    eq(Sim.hash(a), Sim.hash(b), class .. ": same seed, same run")
    local hashes, snaps = {}, {}
    legacyRun(make(class, 6), 2600, function(v)
      if v.draft.open == 1 or v.tick % 97 == 13 or (v.tick >= 400 and v.tick <= 820 and v.tick % 41 == 0) then
        snaps[v.tick] = Sim.snapshot(v)
      end
      if v.tick % 5 == 0 then hashes[v.tick] = Sim.hash(v) end
      Sim.drainEvents(v, function() end)
    end)
    local restores = 0
    for t, str in pairs(snaps) do
      local back = assert(Sim.restore(str))
      eq(Sim.snapshot(back), str, class .. ": re-snapshot at " .. t)
      legacyRun(back, math.min(t + 150, 2600), function(v)
        if v.tick % 5 == 0 then eq(Sim.hash(v), hashes[v.tick], class .. ": restored at " .. t .. ", tick " .. v.tick) end
        Sim.drainEvents(v, function() end)
      end)
      restores = restores + 1
    end
    check(restores >= 30, class .. ": restores: " .. restores)
  end
end, nil, 11)

-- The legacy tree set with every id but the cards' moved into the block
-- of a class numbered 9, the way a class numbers its own ids: abilities
-- +1..399, statuses +400, buffs +450 (the shared buff keeps its id),
-- counters +500, wards +600, pets +700, kinds +800 (the roster keeps its
-- kinds). Returns the set and the map from its ability ids back to the
-- legacy set's.
local SPARSE = 9000
local function sparseLegacy()
  local c = legacyTree()
  local legacy = ns.Content.legacy
  local sayge = legacy.buffs[#legacy.buffs].id
  local back = {}
  local function ab(id)
    if not id or id == 0 then return id end
    back[SPARSE + id] = id
    return SPARSE + id
  end
  local function st(id) if id and id ~= 0 then return SPARSE + 400 + id end return id end
  local function bf(id)
    if not id or id == 0 or id == sayge then return id end
    return SPARSE + 450 + id
  end
  local function ct(id) if id and id ~= 0 then return SPARSE + 500 + id end return id end
  local function wd(id) if id and id ~= 0 then return SPARSE + 600 + id - 100 end return id end
  local function pt(id) if id and id ~= 0 then return SPARSE + 700 + id - 200 end return id end
  local function kd(k) if k < 40 then return SPARSE + 800 + k end return k end
  local function list(t, f) for i = 1, #(t or {}) do t[i] = f(t[i]) end end
  local function trig(g)
    g.ability, g.status, g.buff = ab(g.ability), st(g.status), bf(g.buff)
    local e = g.effect
    if e == D.EFF_EXTRA or e == D.EFF_RESET or e == D.EFF_LATER then g.a = ab(g.a)
    elseif e == D.EFF_COUNTER then g.a, g.c = ct(g.a), ab(g.c)
    elseif e == D.EFF_BUFF then g.a = bf(g.a)
    elseif e == D.EFF_ZAP then g.a, g.b = ct(g.a), ab(g.b) end
  end
  local function trigs(t) for _, g in ipairs(t or {}) do trig(g) end end
  for _, a in ipairs(c.abilities) do
    a.id, a.buff, a.ward, a.pet, a.rankOf, a.status = ab(a.id), bf(a.buff), wd(a.ward), pt(a.pet), ab(a.rankOf),
      st(a.status)
    for _, stage in ipairs(a.sel or {}) do
      if stage.filter == D.F_LACKS then stage.param = st(stage.param) end
    end
  end
  for _, x in ipairs(c.statuses) do x.id = st(x.id) end
  for _, x in ipairs(c.buffs) do x.id, x.endAbility = bf(x.id), ab(x.endAbility) end
  for _, x in ipairs(c.counters) do x.id = ct(x.id) end
  for _, x in ipairs(c.wards) do
    x.id, x.kind = wd(x.id), kd(x.kind)
    list(x.abilities, ab)
    trigs(x.triggers)
  end
  for _, x in ipairs(c.pets) do
    x.id, x.kind = pt(x.id), kd(x.kind)
    list(x.abilities, ab)
  end
  local t = c.tower
  t.kind, t.placeable, t.ultimate = kd(t.kind), ab(t.placeable), ab(t.ultimate)
  list(t.abilities, ab)
  list(t.totems, wd)
  trigs(t.triggers)
  for _, x in ipairs(c.cards) do
    x.ward, x.onWard = wd(x.ward), wd(x.onWard)
    list(x.abilities, ab)
    trigs(x.triggers)
  end
  for _, x in ipairs(c.tree) do
    x.ultimate, x.onWard = ab(x.ultimate), wd(x.onWard)
    list(x.abilities, ab)
    trigs(x.triggers)
  end
  return c, back
end
local SPARSE_BACK
ns.Content.sets.LEGACYSPARSE, SPARSE_BACK = sparseLegacy()

test("ids: a class's ids anywhere in its block run the same as small ones", function()
  local c = ns.Content.sets.LEGACYSPARSE
  check(c.abilities[1].id > SPARSE and c.wards[1].kind > SPARSE + 800, "the ids moved")
  check(Sim.contentHash(c) ~= Sim.contentHash(ns.Content.sets.LEGACYTREE), "another content")
  local function make(class)
    return Sim.newRun({ seed = 5, keystone = 1, class = class, nodes = 2 ^ 16 - 1, ult = 12, keep = { 5, 5 } })
  end
  -- What a run does, with the sparse ability and kind ids read back as
  -- the small ones.
  local function trace(class, snapAt)
    local out, snap = {}, nil
    local w = legacyRun(make(class), 2600, function(v)
      local function from(id, lo, hi)
        if id and id > SPARSE + lo and id < SPARSE + hi then return id - SPARSE - lo end
        return id
      end
      Sim.drainEvents(v, function(kind, a, b, x, y, val)
        if kind == "shot" or kind == "arc" or kind == "interrupt" then val = SPARSE_BACK[val] or val end
        if kind == "area" then b = SPARSE_BACK[b] or b end
        if kind == "death" or kind == "spawn" or kind == "expire" then b = from(b, 800, 1000) end
        if kind == "status" then b = from(b, 400, 450) end
        if kind == "buff" then a = from(a, 450, 500) end
        out[#out + 1] = table.concat({ kind, tostring(a), tostring(b), tostring(x), tostring(y), tostring(val) }, ":")
      end)
      if v.tick == snapAt then snap = Sim.snapshot(v) end
    end)
    local e = w.ent
    out[#out + 1] = table.concat({ w.status, w.tick, e.hp[w.towerSlot], w.enemyCount, w.abl.n }, ":")
    for i = 1, w.rng.n * 6 do out[#out + 1] = tostring(w.rng.s[i]) end
    return out, w, snap
  end
  local dense = trace("LEGACYTREE")
  local sparse, w, snap = trace("LEGACYSPARSE", 1300)
  check(#dense > 2000, "events: " .. #dense)
  eq(#sparse, #dense, "event count")
  for i = 1, #dense do eq(sparse[i], dense[i], "event " .. i) end
  -- A snapshot of the sparse run restores and continues to the same end.
  local back = assert(Sim.restore(snap))
  eq(Sim.snapshot(back), snap, "re-snapshot")
  legacyRun(back, 2600, function(v) Sim.drainEvents(v, function() end) end)
  eq(Sim.hash(back), Sim.hash(w), "the restored run ends the same")
end)



-- Locale keys assigned more than once, across the locale files the TOC
-- lists or within one; sources is a list of { name, text }.
local function localeDuplicates(sources)
  local seen, dups = {}, {}
  for _, src in ipairs(sources) do
    for line in (src.text .. "\n"):gmatch("([^\n]*)\n") do
      local key = line:match("^%s*L%.([%w_]+)%s*=") or line:match("^%s*L%[%s*[\"']([^\"']+)[\"']%s*%]%s*=")
      if key then
        if seen[key] then dups[#dups + 1] = key .. " in " .. seen[key] .. " and " .. src.name end
        seen[key] = src.name
      end
    end
  end
  return dups
end


test("ids: card ids, ability ids, kinds and locale keys belong to one class", function()
  local Content = ns.Content
  -- The block map covers every class but the Shaman, once each.
  local listed, blocks, n = {}, {}, 0
  for _, class in ipairs(Content.classes) do listed[class] = true end
  for class, k in pairs(CLASS_BLOCK) do
    check(listed[class], class .. " is a class")
    check(not blocks[k], "block " .. k .. " taken twice")
    blocks[k] = true
    n = n + 1
  end
  eq(n, #Content.classes - 1, "every class but the Shaman has a block")
  check(not CLASS_BLOCK.SHAMAN, "the Shaman keeps its ids")

  local real = {}
  for _, class in ipairs(Content.classes) do
    if Content.sets[class] then real[#real + 1] = { class = class, content = Content.sets[class], block = CLASS_BLOCK[class] } end
  end
  check(#real >= 1, "class sets")
  local problems = classSetProblems(real)
  check(#problems == 0, table.concat(problems, "; "))
  local sources = localeSources()
  check(#sources >= 1, "locale files")
  local dups = localeDuplicates(sources)
  check(#dups == 0, "locale keys set twice: " .. table.concat(dups, ", "))

  -- The checks themselves, on the legacy set moved into block 9, with the
  -- roster and the shared neutral cards and buff in place of its own.
  local shared = Content.shared
  local function asClass(c)
    c = deepCopy(c)
    c.enemies, c.waves = Content.roster.enemies, Content.roster.waves
    local nc, nb = #shared.cards, #shared.buffs
    for i = 1, nc do c.cards[#c.cards - nc + i] = shared.cards[i] end
    for i = 1, nb do c.buffs[#c.buffs - nb + i] = shared.buffs[i] end
    return c
  end
  local sparse = asClass(ns.Content.sets.LEGACYSPARSE)
  local function has(list, text)
    for _, p in ipairs(list) do
      if p:find(text, 1, true) then return true end
    end
    return false
  end
  eq(#classSetProblems({ { class = "DRUID", content = sparse, block = 9 } }), 0, "the moved set fits block 9")
  local wrong = classSetProblems({ { class = "WARRIOR", content = sparse, block = 1 } })
  for _, what in ipairs({ "ability 9001", "status 9401", "buff 9451", "counter 9501", "ward 9601", "pet 9701",
    "kind 9801" }) do
    check(has(wrong, "WARRIOR: " .. what .. " outside its block"), what .. " outside block 1")
  end
  check(not has(wrong, "buff 6 "), "the shared buff is no class's")
  local both = classSetProblems({ { class = T.LEGACY, content = asClass(ns.Content.legacy) },
    { class = "DRUID", content = sparse, block = 9 } })
  check(has(both, "card 421 in LEGACY and DRUID"), "a card id in two classes")
  check(not has(both, "card 22817"), "the neutral cards are everyone's")
  check(not has(both, "ability "), "the moved abilities are the Druid's own")
  local twin = asClass(sparse)
  twin.cards = {}
  local twins = classSetProblems({ { class = "DRUID", content = sparse, block = 9 },
    { class = "MAGE", content = twin, block = 9 } })
  check(has(twins, "ability 9001 in DRUID and MAGE"), "an ability id in two classes")
  check(has(twins, "kind 9820 in DRUID and MAGE"), "a ward kind in two classes")
  -- Kind 1, the shared tower, is everyone's.
  local t1, t2 = asClass(sparse), asClass(sparse)
  t2.cards, t2.abilities, t2.wards, t2.pets = {}, {}, {}, {}
  t1.tower.kind, t2.tower.kind = 1, 1
  eq(#classSetProblems({ { class = "DRUID", content = t1, block = 9 }, { class = "MAGE", content = t2, block = 9 } }),
    0, "two classes on the shared tower")
  twin = asClass(sparse)
  twin.wards[1].kind = 45
  twin.cards[#twin.cards + 1] = { id = 22817, kind = D.CARD_STAT, icon = 1 }
  local own = deepCopy(sparse)
  local odd = classSetProblems({ { class = "DRUID", content = twin, block = 9 },
    { class = "MAGE", content = own, block = 7 } })
  check(has(odd, "DRUID: kind 45 in the roster's range"), "a kind in the roster's range")
  check(has(odd, "DRUID: card 22817 is a neutral card's id"), "a neutral card's id")
  local MIXED = ": enemies and waves are not both the roster's"
  check(has(odd, "MAGE" .. MIXED), "a roster of its own")
  -- Enemies and waves: both the roster's, never a copy, never another
  -- set's.
  local roster = Content.roster
  local function rosterProblems(enemies, waves)
    local set = asClass(sparse)
    set.enemies, set.waves = enemies, waves
    return classSetProblems({ { class = "DRUID", content = set, block = 9 } })
  end
  eq(#rosterProblems(roster.enemies, roster.waves), 0, "both the roster's")
  local legacy = Content.legacy
  for _, case in ipairs({ { legacy.enemies, roster.waves, "the legacy set's enemies, the roster's waves" },
    { roster.enemies, legacy.waves, "the roster's enemies, the legacy set's waves" },
    { legacy.enemies, legacy.waves, "both the legacy set's" },
    { deepCopy(roster.enemies), roster.waves, "a copy of the roster's enemies" },
    { roster.enemies, deepCopy(roster.waves), "a copy of the roster's waves" } }) do
    check(has(rosterProblems(case[1], case[2]), "DRUID" .. MIXED), case[3])
  end
  local d = localeDuplicates({ { name = "a", text = "L.CARD_1 = \"x\"\nL.CARD_2 = \"y\"" },
    { name = "b", text = "L[\"CARD_2\"] = \"z\"\n  L.CARD_3 = \"w\"\nL.CARD_3 = \"v\"" } })
  eq(#d, 2, "duplicates found: " .. table.concat(d, ", "))
  eq(d[1], "CARD_2 in a and b", "across files")
  eq(d[2], "CARD_3 in b and b", "within a file")
end)

---------------------------------------------------------------------------
-- Class files

local className, fileExists = T.className, T.fileExists

test("classes: each class has its content, locale, test and doc files, listed in class order", function()
  local Content = ns.Content
  local f = assert(io.open(root .. "/KeystoneKeep/KeystoneKeep.toc", "rb"))
  local toc = f:read("*a")
  f:close()
  local listed = Lint.addonFiles(toc)
  local function positions(fmt)
    local at, out = {}, {}
    for i, rel in ipairs(listed) do at[rel] = i end
    for _, class in ipairs(Content.classes) do out[#out + 1] = at[fmt:format(className(class))] or 0 end
    return out
  end
  local sim = Loader.tocFiles(root)
  for _, fmt in ipairs({ "Content/%s.lua", "Locales/enUS_%s.lua" }) do
    local at = positions(fmt)
    for i, class in ipairs(Content.classes) do
      check(at[i] > 0, fmt:format(className(class)) .. " is listed")
      if i > 1 then eq(at[i], at[i - 1] + 1, fmt:format(className(class)) .. " follows the class before it") end
    end
  end
  local inSim = {}
  for _, rel in ipairs(sim) do inSim[rel] = true end
  for _, class in ipairs(Content.classes) do
    local name, lower = className(class), class:lower()
    check(inSim["Content/" .. name .. ".lua"], name .. "'s content loads with the simulation and is linted")
    check(Lint.CONTENT_GLOBALS["Content/" .. name .. ".lua"] == nil, name .. "'s content reads no global")
    check(fileExists(root .. "/tests/classes/" .. lower .. ".lua"), lower .. "'s test file")
    check(fileExists(root .. "/docs/classes/" .. lower .. ".md"), lower .. "'s doc")
    if Content.sets[class] then
      check(Content.visual[Content.sets[class].tower.kind], name .. "'s tower has a look")
    end
  end
  -- A file left out of the TOC is reported.
  local missing = Lint.unlisted(root, (toc:gsub("Content\\Warrior%.lua\r?\n", "")))
  eq(#missing, 1, "unlisted files: " .. table.concat(missing, ", "))
  eq(missing[1], "Content/Warrior.lua is not listed in the TOC", "the report")
  eq(#Lint.unlisted(root, toc), 0, "every file listed")
end)

test("classes: a class test file that does not load stops the load with its error", function()
  local path = os.tmpname()
  local function write(text)
    local f = assert(io.open(path, "wb"))
    f:write(text)
    f:close()
  end
  write("return { options = { support = { 1 } } }\n")
  eq(T.loadClassFile(path).options.support[1], 1, "a file that loads")
  write("return { options = { support = { 1 } families = {} } }\n")
  local ok, err = pcall(T.loadClassFile, path, "x.lua")
  check(not ok, "a syntax error is reported")
  check(tostring(err):find(path .. ":1:", 1, true), "the file and line: " .. tostring(err))
  write("return 1\n")
  ok, err = pcall(T.loadClassFile, path, "x.lua")
  check(not ok and tostring(err):find("x.lua returns no table", 1, true), "no table: " .. tostring(err))
  os.remove(path)
  check(T.loadClassFile(path) == nil, "no file there")
  check(T.classFile("SHAMAN").options.families, "the Shaman's file")
end)

-- A locale file's keys for the legacy set, as T.localeKeys gives them,
-- all in file: its class and placeable keys, each shown card's name and
-- face (the neutral cards aside), each node's name and face and each
-- branch's name.
local function legacyKeys(file)
  local legacy, keys = ns.Content.legacy, {}
  local function set(k) keys[k] = { text = "x", file = file } end
  set("CLASS_" .. T.LEGACY)
  set("PLACE_" .. T.LEGACY)
  local spec = Sim.compile(legacy)
  local neutral = {}
  for _, c in ipairs(ns.Content.shared.cards) do neutral[c.id] = true end
  for c = 1, spec.cardN do
    local card = spec.cards[c]
    if card.hidden == 0 and not neutral[card.id] then
      set("CARD_" .. card.id)
      set("CARD_" .. card.id .. "_FACE")
    end
  end
  for _, node in ipairs(legacy.tree) do
    set("NODE_" .. T.LEGACY .. "_" .. node.id)
    set("NODE_" .. T.LEGACY .. "_" .. node.id .. "_FACE")
    if node.branch then set("BRANCH_" .. T.LEGACY .. "_" .. node.branch) end
  end
  return keys
end

test("classes: a class's locale file sets only its cards', nodes' and branches' keys", function()
  local file = "x.lua"
  local legacy = ns.Content.legacy
  local keys = legacyKeys(file)
  eq(#T.strayLocaleKeys(T.LEGACY, legacy, keys, file), 0, "the set's own keys")
  check(keys.NODE_LEGACY_16 and keys.BRANCH_LEGACY_3 and keys.CARD_421, "its tree and card keys")
  for _, k in ipairs({ "NODE_LEGACY_99", "NODE_LEGACY_99_FACE", "NODE_LEGACY_17", "BRANCH_LEGACY_7", "BRANCH_LEGACY_0",
    "NODE_WARRIOR_1", "CARD_403_NAME", "CARD_99999", "CARD_" .. ns.Content.shared.cards[1].id }) do
    keys[k] = { text = "x", file = file }
  end
  keys.NODE_LEGACY_98 = { text = "x", file = "Locales/enUS.lua" }
  local stray = T.strayLocaleKeys(T.LEGACY, legacy, keys, file)
  eq(table.concat(stray, " "), "BRANCH_LEGACY_0 BRANCH_LEGACY_7 CARD_" .. ns.Content.shared.cards[1].id
    .. " CARD_403_NAME CARD_99999 NODE_LEGACY_17 NODE_LEGACY_99 NODE_LEGACY_99_FACE NODE_WARRIOR_1", "the strays")
end)

test("classes: addVisuals adds a set's looks and refuses a key that has one", function()
  -- A fresh load, so the shared tables of this run stay untouched, with
  -- the legacy set's looks. The keys lie past every class's id block, so
  -- no class look can hold them.
  local fresh = Loader.load(root)
  T.loadLegacy(fresh)
  local Content = fresh.Content
  local function count(t)
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n
  end
  for _, kind in ipairs({ 1, 2, 3, 4, 20, 28, 30, 40, 46, 49 }) do check(Content.visual[kind], "kind " .. kind) end
  check(Content.areaVisual[4] and Content.areaVisual[36], "the legacy set's area looks")
  local kinds, areas = count(Content.visual), count(Content.areaVisual)
  Content.addVisuals("WARRIOR", { [10800] = { r = 1, g = 2, b = 3, size = 2 } }, { [10001] = { r = 4, g = 5, b = 6 } })
  eq(Content.visual[10800].r, 1, "a new kind")
  eq(Content.areaVisual[10001].b, 6, "a new area")
  Content.addVisuals("WARRIOR", nil, nil)
  local function refused(visuals, areas2, text)
    local ok, err = pcall(Content.addVisuals, "WARRIOR", visuals, areas2)
    check(not ok, "accepted: " .. text)
    check(tostring(err):find(text, 1, true), "message: " .. tostring(err))
  end
  refused({ [10801] = { size = 1 }, [20] = { size = 1 } }, nil, "WARRIOR: kind 20 already has a look")
  refused({ [10801] = { size = 1 }, [10800] = { size = 1 } }, nil, "WARRIOR: kind 10800 already has a look")
  refused(nil, { [10002] = { r = 1 }, [4] = { r = 1 } }, "WARRIOR: ability 4 already has a look")
  refused({ [46] = { size = 1 } }, nil, "kind 46")
  refused({ [10801] = { size = 1 } }, { [10002] = { r = 1 }, [4] = { r = 1 } }, "WARRIOR: ability 4 already has a look")
  check(Content.visual[10801] == nil and Content.areaVisual[10002] == nil, "nothing added from a refused call")
  eq(count(Content.visual), kinds + 1, "kinds")
  eq(count(Content.areaVisual), areas + 1, "areas")
end)

---------------------------------------------------------------------------
-- Phases, queries and limits

-- A boss that calls swarmers, a doubled second wave and a last wave of
-- two bosses, one every 100 ticks, among swarmers.
local FX_CALLER = 9
local FXI_SWARM, FXI_CASTER, FXI_MENDER, FXI_BOSS, FXI_CALLER = 1, 5, 6, 4, 8
local function fxBoss()
  local c = fxTrig({ 1, 9 }, nil, NOCRIT)
  c.enemies[FXI_CALLER] = { kind = FX_CALLER, hp = 30000, armor = 0, radius = 6, speed = 60, damage = 10,
    cooldown = 40, range = 0, flags = D.FLAG_BOSS, castKind = D.CAST_SUMMON, castTicks = 40, castEvery = 200,
    castEnemy = FX_SWARM, castCount = 4 }
  c.waves[2].scale = 20000
  c.waves[3].groups = {
    { enemy = FX_BOSS, count = 2, every = 100, delay = 0 },
    { enemy = FX_SWARM, count = 80, every = 3, delay = 10 },
  }
  return c
end
ns.Content.sets.FXBOSS = fxBoss()
local steep = fxBoss()
steep.rules.keystoneBp = 10000
ns.Content.sets.FXSTEEP = steep
local high = fxBoss()
high.rules.keystoneHighFrom = 3
high.rules.keystoneHighBp = 200
ns.Content.sets.FXHIGH = high
local rare = fxCards()
rare.rules.rareDraft = 1
-- A Rare spell: its Rank card still counts as Common.
rare.cards[4].rarity = 3
ns.Content.sets.FXRARE = rare

-- The live enemies of spec index e, in spawn order.
local function enemiesOf(w, e)
  local ent, out = w.ent, {}
  for i = 1, ent.orderN do
    local s = ent.order[i]
    if ent.alive[s] and ent.team[s] == World.TEAM_ENEMY and ent.spec[s] == e then out[#out + 1] = s end
  end
  return out
end

local function kill(w, s)
  check(Sim.Effect.damage(w, w.towerSlot, s, 1000000000, 0), "the enemy dies")
end

test("keystones: each level adds 10% enemy health, damage and cast power, compounding, up to a cap", function()
  eq(Sim.newRun({ seed = 7, keystone = 1, class = "FXBOSS" }).cache.enemyBp, 10000, "level 1: the content's numbers")
  local w = Sim.newRun({ seed = 7, keystone = 3, class = "FXBOSS" })
  eq(w.cache.enemyBp, 12100, "level 3: 1.1 x 1.1")
  local t = w.towerSlot
  local s = park(w, FXI_SWARM, 30, 0)
  eq(w.ent.hp[s], 363, "health")
  eq(w.ent.maxHp[s], 363, "max health")
  eq(w.ent.damage[s], 7, "damage: 7.26, 7 for this body")
  kill(w, s)

  local c = park(w, FXI_CASTER, 30, 0)
  local hp = w.ent.hp[t]
  act(w, 31)
  eq(w.ent.hp[t], hp - 242, "a bolt")
  local m = park(w, FXI_MENDER, 30, 0)
  local brute = park(w, 2, 35, 0)
  eq(w.ent.maxHp[brute], 2420, "a brute's health")
  w.ent.hp[brute] = 1000
  kill(w, c)
  act(w, 31)
  eq(w.ent.hp[brute], 1605, "a heal")
  check(w.ent.alive[m], "the mender stands")

  Sim.step(w)
  local r = assert(Sim.restore(Sim.snapshot(w)))
  eq(r.cache.enemyBp, 12100, "a restore keeps the level's scale")
  eq(Sim.snapshot(r), Sim.snapshot(w), "and the same world")

  eq(Sim.newRun({ seed = 7, keystone = 7, class = "FXSTEEP" }).cache.enemyBp, 640000, "+100% a level: x64 at 7")
  local top = Sim.newRun({ seed = 7, keystone = 1000, class = "FXSTEEP" })
  eq(top.cache.enemyBp, D.SCALE_MAX, "the cap")
  eq(top.ent.maxHp[World.spawnEnemy(top, FXI_BOSS, 0, nil, 20000)], 40000 * 100, "a wave's scale stays under the cap")

  -- A restore holds the header to the bounds a new run has.
  for _, bad in ipairs({ { "keystone", 0 }, { "keystone", D.KEYSTONE_MAX + 1 }, { "seed", 0 },
    { "seed", D.SEED_MAX + 1 } }) do
    local v = Sim.newRun({ seed = 7, keystone = 3, class = "FXBOSS" })
    v.header[bad[1]] = bad[2]
    local _, err = Sim.restore(Sim.snapshot(v))
    eq(err, "snapshot " .. bad[1] .. " out of range", bad[1] .. " " .. bad[2])
  end
  local edge = Sim.newRun({ seed = D.SEED_MAX, keystone = D.KEYSTONE_MAX, class = "FXBOSS" })
  check(Sim.restore(Sim.snapshot(edge)), "the largest seed and level restore")
end)

test("keystones: above keystoneHighFrom each level adds keystoneHighBp in place of keystoneBp", function()
  local function scale(class, k) return Sim.newRun({ seed = 7, keystone = k, class = class }).cache.enemyBp end
  for k = 1, 3 do eq(scale("FXHIGH", k), scale("FXBOSS", k), "level " .. k .. ": the keystone step") end
  eq(scale("FXHIGH", 3), 12100, "level 3: 1.1 x 1.1")
  eq(scale("FXHIGH", 4), 12342, "level 4: then 2%")
  eq(scale("FXHIGH", 5), 12588, "level 5: 2% again, rounded down")
  eq(scale("FXBOSS", 5), 14641, "content without the rule: 10% at every level")
  local spec = Sim.compile(Sim.contentFor("FXBOSS"))
  eq(spec.keystoneHighFrom, 0, "the rule is off by default")
  eq(spec.keystoneHighBp, 0, "with no step of its own")
  local w = Sim.newRun({ seed = 7, keystone = 5, class = "FXHIGH" })
  local s = park(w, FXI_SWARM, 30, 0)
  eq(w.ent.maxHp[s], Int.bp(300, 12588), "a body's health at level 5")
  Sim.step(w)
  local r = assert(Sim.restore(Sim.snapshot(w)))
  eq(r.cache.enemyBp, 12588, "a restore keeps the level's scale")
end)

test("keystones: the fraction of a hit's scaled damage is one more point for that share of the bodies", function()
  -- The damage of the next count bodies of a swarm, summed, and how many
  -- hit for low and for high.
  local function bodies(w, count, low, high, waveBp)
    local sum, lows, highs = 0, 0, 0
    for i = 1, count do
      local s = World.spawnEnemy(w, FXI_SWARM, 0, nil, waveBp)
      local d = w.ent.damage[s]
      sum = sum + d
      if d == low then lows = lows + 1 elseif d == high then highs = highs + 1 end
      kill(w, s)
      if i % 100 == 0 then World.compact(w) end
    end
    return sum, lows, highs
  end
  -- A swarm body hits for 6: 7.26 at keystone 3.
  local w = Sim.newRun({ seed = 7, keystone = 3, class = "FXBOSS" })
  local sum, lows, highs = bodies(w, 10000, 7, 8)
  eq(lows, 7400, "7 for 74 bodies in 100")
  eq(highs, 2600, "8 for 26 in 100")
  eq(sum, 72600, "7.26 a body")
  -- The wave scale rounds down first: 6 x 1.3 is 7, then 8.47.
  eq(bodies(w, 10000, 8, 9, 13000), 84700, "8.47 a body")

  -- A body keeps its damage through a save.
  local a, b = World.spawnEnemy(w, FXI_SWARM, 0), World.spawnEnemy(w, FXI_SWARM, 64)
  local r = assert(Sim.restore(Sim.snapshot(w)))
  eq(r.ent.damage[a], w.ent.damage[a], "a restored body's damage")
  eq(r.ent.damage[b], w.ent.damage[b], "and the next one's")

  -- Keystone 1 has no fraction, and the cap holds.
  local one = Sim.newRun({ seed = 7, keystone = 1, class = "FXBOSS" })
  local _, sixes = bodies(one, 100, 6, 7)
  eq(sixes, 100, "keystone 1: the content's number")
  local top = Sim.newRun({ seed = 7, keystone = 1000, class = "FXSTEEP" })
  local s = World.spawnEnemy(top, FXI_SWARM, 0, nil, 20000)
  eq(top.ent.damage[s], top.spec.enemies[FXI_SWARM].damage * 100, "damage stays under the cap")
end)

test("waves: a wave's scale multiplies its enemies, on top of the keystone level", function()
  for _, k in ipairs({ { 1, 600 }, { 3, 726 } }) do
    local w = Sim.newRun({ seed = 7, keystone = k[1], class = "FXBOSS" })
    stepTo(w, 300)
    eq(w.wave, 1, "wave 1")
    local before = enemiesOf(w, FXI_SWARM)
    eq(w.ent.maxHp[before[#before]], k[2] / 2, "a wave 1 swarmer at level " .. k[1])
    stepTo(w, 301)
    eq(w.wave, 2, "wave 2")
    local after = enemiesOf(w, FXI_SWARM)
    local s = after[#after]
    eq(w.ent.maxHp[s], k[2], "a wave 2 swarmer at level " .. k[1])
    eq(w.ent.damage[s], Int.bp(6, Int.bp(w.cache.enemyBp, 20000)), "and its damage")
  end
end)

test("summons: a summoner calls its adds beside it wherever it stands; an interrupt stops the call", function()
  local w = fxRun("FXBOSS")
  stepTo(w, 1)
  local t = w.towerSlot
  local s = World.spawnEnemy(w, FXI_CALLER, 2)
  local d0 = w.ent.dist[s]
  eq(d0, w.spec.spawnDist, "the caller stands at the spawn distance")
  Sim.drainEvents(w, function() end)
  local t0 = w.tick
  act(w, 1)
  eq(w.ent.castEnd[s], t0 + 40, "it starts its call at once, far from the tower")
  act(w, 39)
  eq(w.ent.dist[s], d0, "and does not move while it calls")
  local before = #enemiesOf(w, FXI_SWARM)
  act(w, 1)
  local calls, spawned = 0, {}
  Sim.drainEvents(w, function(kind, a, b, x, y, v)
    if kind == "cast" then
      calls = calls + 1
      eq(a, idOf(w, s), "the call is the caller's")
      eq(v, D.CAST_SUMMON, "a summon")
    end
    if kind == "spawn" then spawned[#spawned + 1] = a end
  end)
  eq(calls, 1, "one call")
  eq(#spawned, 4, "four adds")
  eq(#enemiesOf(w, FXI_SWARM), before + 4, "four swarmers more")
  local d = distance(w, s, t)
  local adds = enemiesOf(w, FXI_SWARM)
  local dirs = {}
  for i = #adds - 3, #adds do
    local a = adds[i]
    eq(w.cache.acted[a], w.tick, "an add sits out the phase that called it")
    dirs[#dirs + 1] = w.ent.dir[a]
    eq(w.ent.dist[a], d, "an add at the caller's distance")
    eq(w.ent.x[a], w.ent.x[t] + Int.floorDiv(Int.UX[w.ent.dir[a] + 1] * d, Int.UNIT), "on its ray")
    eq(w.ent.maxHp[a], 300, "at wave 1's scale")
  end
  eq(table.concat(dirs, " "), "6 254 10 250", "rays 4, -4, 8, -8 from the caller's")
  eq(w.ent.castCd[s], 200, "the call's cooldown")
  act(w, 1)
  eq(w.ent.dist[s], d0 - 60, "then it walks on")

  -- In wave 2 the adds come at that wave's scale.
  stepTo(w, 301)
  eq(w.wave, 2, "wave 2")
  check(w.ent.alive[s], "the caller stands")
  w.ent.castEnd[s], w.ent.castCd[s], w.ent.lockUntil[s] = 0, 0, 0
  local n0 = #enemiesOf(w, FXI_SWARM)
  act(w, 41)
  local late = enemiesOf(w, FXI_SWARM)
  eq(#late, n0 + 4, "four adds")
  for i = #late - 3, #late do eq(w.ent.maxHp[late[i]], 600, "at wave 2's scale") end

  local near = World.spawnEnemy(w, FXI_CALLER, 100, 50 * 256)
  act(w, 1)
  check(w.ent.castEnd[near] > 0, "a call within the interrupt's range")
  local n = #enemiesOf(w, FXI_SWARM)
  check(fireOnce(w, 9), "the interrupt fires")
  eq(w.ent.castEnd[near], 0, "and stops the call")
  act(w, 41)
  eq(#enemiesOf(w, FXI_SWARM), n, "no add after the interrupt")

  -- A caller off its ray (a taunt pulled it) calls beside where it stands.
  eq(Int.rayOf(1, 0) .. " " .. Int.rayOf(0, 1) .. " " .. Int.rayOf(-1, 0) .. " " .. Int.rayOf(0, -1), "0 64 128 192",
    "the rays of the four axes")
  eq(Int.rayOf(0, 0), 0, "and of the centre")
  kill(w, s)
  kill(w, near)
  Sim.step(w)
  local off = World.spawnEnemy(w, FXI_CALLER, 0, 60 * 256)
  w.ent.x[off], w.ent.y[off] = w.ent.x[t], w.ent.y[t] + 60 * 256
  w.ent.seek[off] = 1
  local m0 = #enemiesOf(w, FXI_SWARM)
  act(w, 41)
  local called = enemiesOf(w, FXI_SWARM)
  eq(#called, m0 + 4, "four adds")
  local rays = {}
  for i = #called - 3, #called do
    rays[#rays + 1] = w.ent.dir[called[i]]
    check(distance(w, called[i], off) < 12 * 256, "an add beside the caller")
  end
  eq(table.concat(rays, " "), "68 60 72 56", "beside ray 64, where it stands")
  -- A spawn inside a phase reaches later target queries.
  World.rebuildGrid(w)
  World.spawnEnemy(w, FXI_SWARM, 0)
  check(w.grid.stale, "a spawn marks the grid stale")
end)

-- A first wave that fills the world with enemies that never die, then a
-- boss.
local full = fxBoss()
full.enemies[FXI_SWARM].hp, full.enemies[FXI_SWARM].damage = 100000000, 0
full.waves = {
  { at = 0, groups = {
    { enemy = FX_SWARM, count = 1000, every = 1, delay = 0 },
    { enemy = FX_SWARM, count = World.MAX_ENT - 1001, every = 1, delay = 0 },
  } },
  { at = 1100, groups = { { enemy = FX_BOSS, count = 1, every = 1, delay = 0 } } },
}
ns.Content.sets.FXFULL = full

test("waves: a full world holds a wave's spawns, so a boss that cannot spawn yet wins nothing", function()
  local w = Sim.newRun({ seed = 7, keystone = 1, class = "FXFULL" })
  stepTo(w, 1100)
  check(not World.hasRoom(w), "the world is full")
  stepTo(w, 1110)
  eq(w.status, "running", "no win while the boss waits")
  eq(w.sched.left[3], 1, "the boss still to spawn")
  eq(w.sched.remaining, 1, "counted as to come")
  eq(w.cache.bossN, 0, "no boss yet")
  local r = assert(Sim.restore(Sim.snapshot(w)))
  for _, v in ipairs({ w, r }) do
    kill(v, enemiesOf(v, FXI_SWARM)[1])
    -- The step frees the slot; the next one spawns into it.
    Sim.step(v)
    eq(v.cache.bossN, 0, "the slot frees at the end of the step")
    Sim.step(v)
    eq(v.cache.bossN, 1, "a freed slot lets the boss in")
    eq(v.sched.left[3], 0, "spawned")
  end
  eq(Sim.snapshot(r), Sim.snapshot(w), "the restored run spawns it the same way")
end)

test("waves: a wave cleared early brings the next wave and its draft at once", function()
  local w = fxRun("FXWAVES")
  own(w, CARD.CL)
  local guard = 0
  while w.draft.open == 0 and guard < 400 do
    Sim.step(w)
    guard = guard + 1
  end
  local cleared = w.tick
  check(cleared < 300, "the draft after wave 1 opens before its 300 ticks: " .. cleared)
  eq(w.enemyCount, 0, "wave 1 is dead")
  eq(w.shift, 300 - cleared, "the schedule moved by the time saved")
  eq(w.sched.nextAt[2] * 1000 + w.sched.nextAt[3], cleared * 1000 + 600 - w.shift, "the spawns to come with it")
  local r = assert(Sim.restore(Sim.snapshot(w)))
  eq(r.shift, w.shift, "a snapshot keeps the shift")
  for _, v in ipairs({ w, r }) do
    check(Sim.queueInput(v, "pick", 0), "skip")
    Sim.step(v)
    eq(v.wave * 100000 + v.tick, 200000 + cleared + 1, "wave 2 starts on the pick's tick")
    eq(v.enemyCount, 1, "with its first spawn")
  end
  eq(Sim.snapshot(r), Sim.snapshot(w), "the restored run goes on the same way")
  -- The last wave cleared wins; nothing comes after it to pull forward.
  while w.status == "running" and guard < 4000 do
    if w.draft.open == 1 then Sim.queueInput(w, "pick", 0) end
    Sim.step(w)
    guard = guard + 1
  end
  eq(w.status, "won", "won")
  eq(w.wave, 3, "on the last wave")

  -- A survivor keeps the wave's time.
  local s = fxRun("FXWAVES")
  own(s, CARD.CL)
  stepTo(s, 2)
  tough(s, enemiesOf(s, FXI_SWARM)[1])
  guard = 0
  while s.draft.open == 0 and guard < 400 do
    Sim.step(s)
    guard = guard + 1
  end
  eq(s.tick * 10 + s.shift, 3000, "the draft at 300, nothing moved")
  -- An enemy still to spawn keeps it too, even with none left alive.
  local p = fxRun("FXWAVES")
  own(p, CARD.CL)
  p.sched.nextAt[1] = 280
  guard = 0
  while p.draft.open == 0 and guard < 400 do
    Sim.step(p)
    guard = guard + 1
  end
  eq(p.tick * 10 + p.shift, 3000, "a spawn to come holds the schedule")

  -- Restore bounds.
  local v = fxRun("FXWAVES")
  v.shift = -1
  eq(reason(v), "snapshot wave shift out of range", "a negative shift")
  v.shift = 601
  eq(reason(v), "snapshot wave shift out of range", "past the last wave's start")
  v.shift = 600
  check(Sim.restore(Sim.snapshot(v)), "the last wave's start")
  v.shift, v.wave = 0, 4
  eq(reason(v), "snapshot wave out of range", "a wave the content lacks")
  v.wave = -1
  eq(reason(v), "snapshot wave out of range", "a negative wave")
end)

test("bosses: the boss wave ends when its last boss dies, adds or not", function()
  local early = fxRun("FXBOSS")
  stepTo(early, 301)
  local b = park(early, FXI_BOSS, 30, 0)
  eq(early.cache.bossN, 1, "a boss stands")
  kill(early, b)
  eq(early.cache.bossN, 0, "and falls")
  Sim.step(early)
  eq(early.status, "running", "a boss killed before the last wave ends nothing")

  local w = fxRun("FXBOSS")
  stepTo(w, 701)
  eq(w.wave, 3, "the last wave")
  local bosses = enemiesOf(w, FXI_BOSS)
  eq(#bosses, 1, "its first boss")
  eq(w.cache.bossN, 1, "counted")
  kill(w, bosses[1])
  Sim.step(w)
  eq(w.status, "running", "a boss still to come")
  stepTo(w, 801)
  bosses = enemiesOf(w, FXI_BOSS)
  eq(#bosses, 1, "the second boss")
  local r = assert(Sim.restore(Sim.snapshot(w)))
  eq(r.cache.bossN, 1, "a restore counts the live bosses")
  kill(w, bosses[1])
  Sim.step(w)
  eq(w.status, "won", "the last boss's death wins the run")
  check(w.enemyCount > 0, "with adds still standing")
  kill(r, enemiesOf(r, FXI_BOSS)[1])
  Sim.step(r)
  eq(r.status, "won", "the restored run too")
  eq(Sim.snapshot(r), Sim.snapshot(w), "the same world")
end)

test("draft: the rare draft opens on a Rare or better card while one is eligible", function()
  local w = fxRun("FXRARE", 21)
  local plain = fxRun("FXCARDS", 21)
  for _, v in ipairs({ w, plain }) do
    own(v, CARD.CL)
    own(v, CARD.FS)
  end
  local cand = expectedCandidates(w)
  local surge, fury = cand[CARD.SURGE .. ":0"], cand[CARD.FURY .. ":0"]
  check(surge and fury, "two Rare or better candidates")
  check(cand[CARD.FS .. ":2"], "and the Rank card of a Rare spell")
  local function low(o)
    return o.rank > 0 or w.spec.cards[w.spec.cardIndex[o.id]].rarity < D.RARE
  end
  local N, nSurge, second = 2000, 0, 0
  deals(w, 1, N, function(o)
    check((o[1].id == CARD.SURGE or o[1].id == CARD.FURY) and o[1].rank == 0,
      "the first offer is Rare or better: " .. o[1].id .. ":" .. o[1].rank)
    if o[1].id == CARD.SURGE then nSurge = nSurge + 1 end
    if low(o[2]) then second = second + 1 end
  end)
  local p = surge / (surge + fury)
  local sd = math.sqrt(N * p * (1 - p))
  check(math.abs(nSurge - N * p) <= 4 * sd + 2, ("Surge first: %d, expected %.1f"):format(nSurge, N * p))
  check(second > N / 2, "the second offer draws from every card: " .. second)
  local a, b = {}, {}
  local function key(list)
    return function(o)
      for i = 1, #o do list[#list + 1] = o[i].id .. ":" .. o[i].rank end
      list[#list + 1] = "|"
    end
  end
  local lowFirst = 0
  deals(w, 2, 300, function(o)
    key(a)(o)
    if low(o[1]) then lowFirst = lowFirst + 1 end
  end)
  check(lowFirst > 150, "another draft's first offer draws from every card: " .. lowFirst)
  deals(plain, 2, 300, key(b))
  eq(table.concat(a, " "), table.concat(b, " "), "the other drafts deal as without a rare draft")

  own(w, CARD.SURGE)
  own(w, CARD.FURY)
  local dealt = 0
  deals(w, 1, 300, function(o)
    dealt = dealt + 1
    check(low(o[1]), "with no Rare card left the rare draft deals as any other: " .. o[1].id)
  end)
  eq(dealt, 300, "every deal offers a card")
end)

test("content: an enemy's creature type is a client CreatureType id; the roster's are set; the shared shares are bp", function()
  eq(D.CREATURE_BEAST, 1, "Beast")
  eq(D.CREATURE_DEMON, 3, "Demon")
  eq(D.CREATURE_UNDEAD, 6, "Undead")
  eq(D.CREATURE_HUMANOID, 7, "Humanoid")
  eq(D.CREATURE_MAX, 9, "Mechanical, the last")
  local spec = Sim.compile(fxBoss())
  for i = 1, spec.enemyN do eq(spec.enemies[i].creature, 0, "none by default") end
  for _, v in ipairs({ 0, 1, D.CREATURE_MAX }) do
    local c = fxBoss()
    c.enemies[1].creature = v
    eq(Sim.compile(c).enemies[1].creature, v, "creature " .. v .. " kept")
  end
  for _, v in ipairs({ -1, D.CREATURE_MAX + 1 }) do
    local c = fxBoss()
    c.enemies[1].creature = v
    local ok, err = pcall(Sim.compile, c)
    check(not ok and err == "content field creature out of range", "creature " .. v .. ": " .. tostring(err))
  end
  -- Undead: archer and mini-boss; Demon: caster, elite and boss; Beast:
  -- swarmer and runner; Humanoid: bruiser, healer and elite caster.
  local K = ns.Content.legacyKinds
  local want = {
    [K.ARCHER] = D.CREATURE_UNDEAD, [K.MINIBOSS] = D.CREATURE_UNDEAD,
    [K.CASTER] = D.CREATURE_DEMON, [K.ELITE] = D.CREATURE_DEMON, [K.BOSS] = D.CREATURE_DEMON,
    [K.SWARMER] = D.CREATURE_BEAST, [K.RUNNER] = D.CREATURE_BEAST,
    [K.BRUISER] = D.CREATURE_HUMANOID, [K.HEALER] = D.CREATURE_HUMANOID, [K.ELITE_CASTER] = D.CREATURE_HUMANOID,
  }
  -- The fixture on the shared rules and the legacy set's roster and waves.
  local onLegacy = {}
  for k, v in pairs(ns.Content.fixture) do onLegacy[k] = v end
  onLegacy.rules, onLegacy.enemies, onLegacy.waves = ns.Content.shared.rules, ns.Content.legacy.enemies,
    ns.Content.legacy.waves
  spec = Sim.compile(onLegacy)
  eq(spec.enemyN, 10, "roster")
  for i = 1, spec.enemyN do
    local es = spec.enemies[i]
    eq(es.creature, want[es.kind], "kind " .. es.kind)
  end
  local rules = ns.Content.shared.rules
  eq(rules.lowHpBp, 2000, "low health share")
  eq(rules.blockBp, 5000, "blocked share")
  eq(spec.lowHpBp, 2000, "a set's low health share, on the shared rules")
  eq(spec.blockBp, 5000, "a set's blocked share, on the shared rules")
  -- Compile checks both shares are bp, and gives content without them the
  -- shared values.
  spec = Sim.compile(fxBoss())
  eq(spec.lowHpBp, 2000, "low health share by default")
  eq(spec.blockBp, 5000, "blocked share by default")
  for _, field in ipairs({ "lowHpBp", "blockBp" }) do
    for _, v in ipairs({ 0, 3500, 10000 }) do
      local c = fxBoss()
      c.rules[field] = v
      eq(Sim.compile(c)[field], v, field .. " " .. v .. " kept")
    end
    for _, v in ipairs({ -1, 10001 }) do
      local c = fxBoss()
      c.rules[field] = v
      local ok, err = pcall(Sim.compile, c)
      check(not ok and err == "content field " .. field .. " out of range", field .. " " .. v .. ": " .. tostring(err))
    end
  end
end)

test("content: compile rejects summons, wave scales, levels and rare drafts that cannot work", function()
  local function rejects(make, edit, msg)
    local c = make()
    edit(c)
    local ok, err = pcall(Sim.compile, c)
    check(not ok, msg .. ": accepted")
    eq(err, msg, "the rule that fires")
  end
  check(pcall(Sim.compile, fxBoss()), "the base content compiles")
  local ONLY = "a summoner and only a summoner names an enemy and a count"
  rejects(fxBoss, function(c) c.enemies[FXI_CALLER].castEnemy = nil end, ONLY)
  rejects(fxBoss, function(c) c.enemies[FXI_CALLER].castCount = nil end, ONLY)
  rejects(fxBoss, function(c) c.enemies[FXI_CASTER].castEnemy = FX_SWARM end, ONLY)
  rejects(fxBoss, function(c) c.enemies[FXI_CASTER].castCount = 2 end, ONLY)
  rejects(fxBoss, function(c) c.enemies[FXI_CALLER].castTicks = nil end,
    "a caster needs a cast time, a cast cooldown and a power")
  rejects(fxBoss, function(c) c.enemies[FXI_CALLER].castCount = 11 end, "content field castCount out of range")
  rejects(fxBoss, function(c) c.enemies[FXI_CALLER].castEnemy = 99 end, "a summoner names an unknown enemy")
  rejects(fxBoss, function(c) c.enemies[FXI_CALLER].castEnemy = FX_CALLER end, "a summoner calls a summoner or a boss")
  rejects(fxBoss, function(c) c.enemies[FXI_CALLER].castEnemy = FX_BOSS end, "a summoner calls a summoner or a boss")
  rejects(fxBoss, function(c)
    local caster = c.enemies[FXI_CASTER]
    caster.castKind, caster.castPower, caster.castEnemy, caster.castCount = D.CAST_SUMMON, nil, FX_SWARM, 2
    c.enemies[FXI_CALLER].castEnemy = FX_CASTER
  end, "a summoner calls a summoner or a boss")
  rejects(fxBoss, function(c) c.waves[2].scale = 0 end, "content field scale out of range")
  rejects(fxBoss, function(c) c.rules.keystoneBp = 10001 end, "content field keystoneBp out of range")
  rejects(fxBoss, function(c) c.rules.keystoneHighBp = 10001 end, "content field keystoneHighBp out of range")
  rejects(fxBoss, function(c) c.rules.keystoneHighFrom = D.KEYSTONE_MAX + 1 end,
    "content field keystoneHighFrom out of range")
  rejects(fxCards, function(c) c.rules.rareDraft = 8 end, "the rare draft comes after no wave")
  local last = fxCards()
  last.rules.rareDraft = 7
  check(pcall(Sim.compile, last), "the draft after the second-to-last wave can be the rare one")
end)

test("balance: an always-Skip run loses at keystone level 1, a greedy one wins", function()
  local Balance = dofile(root .. "/tests/balance.lua")
  for i = 1, 3 do
    local seed = 1000 + 7919 * i
    local skip = Balance.play(Sim, T.LEGACY, "skip", 1, seed)
    eq(skip.status, "lost", "Skip, seed " .. seed)
    local greedy = Balance.play(Sim, T.LEGACY, "greedy", 1, seed)
    eq(greedy.status, "won", "greedy, seed " .. seed)
  end
  -- A loadout past a level's caps is trimmed as the game trims it.
  local wide = { nodes = 7, ult = 1, keep = { 5, 5 } }
  local at = Balance.loadoutAt(Sim, T.LEGACY, wide, 1)
  eq(at.nodes .. " " .. at.ult .. " " .. at.keep[1] .. " " .. at.keep[2], "3 1 4 0", "nodes 1 and 2, four Keep ranks")
  check(Balance.play(Sim, T.LEGACY, "skip", 1, 1, at).status ~= "running", "the trimmed loadout runs")
  local full = Balance.loadoutAt(Sim, T.LEGACY, wide, 5)
  eq(full.nodes .. " " .. full.keep[1] .. " " .. full.keep[2], "7 5 5", "the whole loadout at level 5")
end)

-- The legacy set's boss-alone sets, one per family, against its end boss
-- (the legacy test measures its one end boss).
local LEGACY_ENDS = T.Balance.endBosses(Sim, ns.Content.legacy)
local LEGACY_BOSS = LEGACY_ENDS[1]
for f = 1, 3 do
  ns.Content.sets["LEGACY_BOSS" .. f] = T.Balance.bossContent(ns.Content.legacy, LEGACY_BOSS, f)
  ns.Content.sets["LEGACY_REAL" .. f] = T.Balance.bossContent(ns.Content.legacy, LEGACY_BOSS, f,
    ns.Content.legacy.tower.hp)
end

test("balance: family pickers by index or name; the auto-placer drops the placeable at the nearest enemy", function()
  local Balance = T.Balance
  local names = T.LEGACY_OPTIONS.families
  eq(table.concat(names, " "), "elemental enhancement restoration", "the legacy set's family names")
  for f = 1, 3 do
    eq(Balance.familyOf("family" .. f), f, "family" .. f)
    eq(Balance.familyOf(names[f], names), f, names[f])
  end
  check(Balance.familyOf("elemental") == nil and Balance.familyOf("family4") == nil, "no such family")
  check(not pcall(Balance.play, Sim, T.LEGACY, "elemental", 1, 1), "a name needs the class's names")
  -- A picker by name plays the same run as by index.
  local a = Balance.play(Sim, T.LEGACY, "family2", 1, 4242)
  local b = Balance.play(Sim, T.LEGACY, "enhancement", 1, 4242, nil, { names = names })
  eq(table.concat(a.picks, " "), table.concat(b.picks, " "), "picks")
  eq(Sim.hash(a.world), Sim.hash(b.world), "the same run")
  for _, p in ipairs(Balance.PICKERS) do check(pcall(Balance.makePicker, p), p .. " is a picker") end

  -- The auto-placer: the nearest enemy, ties to the earlier spawn.
  local w = fxRun("LEGACY_BOSS2", 3)
  Balance.bossBuild(Sim, w, 2, { 324 })
  Sim.step(w)
  local function park(e, x, y)
    local s = World.spawnEnemy(w, e, 0)
    w.ent.x[s], w.ent.y[s], w.ent.speed[s] = x * 256, y * 256, 0
    return s
  end
  park(1, 50, 0)
  local near = park(1, 0, -30)
  park(1, 30, 0)
  check(Balance.autoPlace(Sim, w), "queued")
  local q = w.queue
  eq(q.kind[q.n], Sim.Step.INPUT_CODE.place, "a place input")
  eq(q.a[q.n] .. " " .. q.b[q.n], w.ent.x[near] .. " " .. w.ent.y[near], "at the nearest enemy")
  Sim.step(w)
  check(not Balance.autoPlace(Sim, w), "nothing while the placeable cools down")
  local placed = 0
  for i = 1, w.inputLog.n do if w.inputLog.kind[i] == "place" then placed = placed + 1 end end
  eq(placed, 1, "one place input")
  -- Off by default; on, a run drops its placeable.
  local h = { nodes = 2 ^ 15 + 1, ult = 1 }
  local off = Balance.play(Sim, T.LEGACY, "greedy", 1, 99, h)
  local on = Balance.play(Sim, T.LEGACY, "greedy", 1, 99, h, { place = true })
  local function places(r)
    local n = 0
    for i = 1, r.world.inputLog.n do if r.world.inputLog.kind[i] == "place" then n = n + 1 end end
    return n
  end
  eq(places(off), 0, "no placeable without the auto-placer")
  check(places(on) >= 3, "the auto-placer drops it again and again: " .. places(on))
end)

test("balance: the boss alone dies to each family of the legacy set, at its wave's scale with no affix", function()
  local Balance = T.Balance
  local support = T.LEGACY_OPTIONS.support
  local c = ns.Content.sets.LEGACY_BOSS1
  check(c.tree == nil and c.keep == nil, "no tree or Keep")
  eq(#c.waves, 1, "one wave")
  eq(#c.waves[1].groups, 1, "one group")
  eq(#LEGACY_ENDS, 1, "the legacy set has one end boss")
  eq(c.waves[1].groups[1].enemy, LEGACY_BOSS.kind, "the boss of the legacy set's roster")
  eq(LEGACY_BOSS.kind, ns.Content.legacyKinds.BOSS, "the legacy boss")
  eq(c.waves[1].groups[1].count, 1, "alone")
  eq(c.waves[1].scale, 15700, "the boss wave's scale, no affix on top")
  local ults = {}
  for f = 1, 3 do ults[f] = ns.Content.sets["LEGACY_BOSS" .. f].tower.ultimate end
  eq(table.concat(ults, " "), "6 7 8", "each family's ultimate")
  -- The build: the starter first, spells up to the slots, one card per
  -- slot, the support cards out, spells at rank IV.
  local w = fxRun("LEGACY_BOSS2", 101)
  Balance.bossBuild(Sim, w, 2, support)
  local spec, picks = w.spec, w.card.picks
  local spells, kinds = 0, {}
  for i = 1, spec.cardN do
    local card = spec.cards[i]
    if picks[i] > 0 and card.kit == 0 then
      eq(card.family, 2, card.id .. "'s family")
      if card.kind == D.CARD_SPELL and card.ward == 0 then spells = spells + 1 end
      if card.ward > 0 then
        check(not kinds[card.elem], "one card in slot " .. card.elem)
        kinds[card.elem] = true
      end
    end
  end
  eq(spells, spec.tower.spellSlots, "the spell slots filled")
  eq(picks[spec.cardIndex[8232]], 1, "the starter")
  eq(picks[spec.cardIndex[324]], 0, "Lightning Shield, past the spell slots")
  -- A support card stays out, and the next spell takes its slot.
  local v = fxRun("LEGACY_BOSS2", 101)
  Balance.bossBuild(Sim, v, 2, { 17364 })
  eq(v.card.picks[spec.cardIndex[17364]], 0, "Stormstrike left out as support")
  eq(v.card.picks[spec.cardIndex[324]], 1, "Lightning Shield in its slot")
  eq(picks[spec.cardIndex[408498]], 5, "a talent at its pick limit")
  -- A card is taken only as the draft would offer it: a talent that needs
  -- a tag nothing carries stays out; one that needs the tag of a card
  -- later in card order (the Searing totem's) joins on a later pass.
  local function needing(tag)
    local copy = Balance.bossContent(ns.Content.legacy, LEGACY_BOSS, 2)
    for _, card in ipairs(copy.cards) do
      if card.id == 408498 then card.needs = tag end
    end
    ns.Content.sets.LEGACY_BOSS_NEEDS = copy
    local x = fxRun("LEGACY_BOSS_NEEDS", 101)
    Balance.bossBuild(Sim, x, 2, support)
    ns.Content.sets.LEGACY_BOSS_NEEDS = nil
    return x.card.picks[spec.cardIndex[408498]], x
  end
  eq((needing(2 ^ 20)), 0, "a talent whose tag nothing carries")
  local n, x = needing(16)
  eq(n, 5, "a talent whose tag a later card brings")
  eq(x.card.picks[spec.cardIndex[8075]], 1, "the card that brings it")
  eq(Sim.Draft.rank(w, spec.cardIndex[17364]), 4, "Stormstrike at rank IV")
  eq(Sim.Draft.rank(w, spec.cardIndex[403]), 4, "the base attack at rank IV")
  local medians, margins = {}, {}
  for f = 1, 3 do
    local times, ms = {}, {}
    for i, seed in ipairs(Balance.BOSS_SEEDS) do
      times[i] = Balance.bossAlone(Sim, "LEGACY_BOSS" .. f, f, seed, support)
      check(times[i], "family " .. f .. " kills the boss, seed " .. seed)
      local lost, maxHp
      ms[i], lost, maxHp = Balance.bossMargin(Sim, "LEGACY_REAL" .. f, f, seed, support)
      check(ms[i] and lost > 0 and maxHp == ns.Content.legacy.tower.hp, "the boss hurts the real tower, seed " .. seed)
    end
    medians[f] = Balance.median(times, #Balance.BOSS_SEEDS)
    margins[f] = Balance.median(ms, #Balance.BOSS_SEEDS)
    io.write(("     family %d: %s, median %d ticks, margin %.2f\n"):format(f, table.concat(times, " "), medians[f],
      margins[f]))
  end
  eq(Balance.median(medians, 3), 995, "the legacy set's median")
  eq(math.floor(Balance.median(margins, 3) * 100 + 0.5), 427, "the legacy set's median margin")
  eq(Balance.bossAlone(Sim, "LEGACY_BOSS1", 1, 101, support), Balance.bossAlone(Sim, "LEGACY_BOSS1", 1, 101, support),
    "the same run twice")
  eq(Balance.median({ 3, 1, 2 }, 3), 2, "median of three")
  eq(Balance.median({ 4, 1, 3, 2 }, 4), 2, "the lower middle of four")
  check(Balance.median({ 1, nil, 3 }, 3) == nil, "no median with a missing time")
end)

test("balance: the boss-alone margin is the real tower's health over the health the kill cost it", function()
  local Balance = T.Balance
  -- The fixture against a lone boss that hits the tower in melee; extra(c)
  -- adjusts the content. hp nil: the boss-alone tower that never falls.
  local BOSS = 9
  local function fixtureBoss(hp, armor, extra, real)
    local c = deepCopy(ns.Content.fixture)
    c.cards = {}
    c.tower.hp, c.tower.armor = hp, armor
    c.enemies[#c.enemies + 1] = { kind = BOSS, hp = 4000, armor = 0, radius = 4, speed = 200, damage = 40,
      cooldown = 20, range = 0, flags = D.FLAG_BOSS }
    if extra then extra(c) end
    c.waves = { { scale = 10000, groups = { { enemy = BOSS } } } }
    return Balance.bossContent(c, Balance.bosses(Sim, c)[1], 1, real and hp or nil)
  end
  local function measure(hp, armor, extra)
    ns.Content.sets.FX_MARGIN = fixtureBoss(hp, armor, extra, true)
    local m, lost, maxHp, ticks = Balance.bossMargin(Sim, "FX_MARGIN", 1, 101)
    ns.Content.sets.FX_MARGIN = nil
    return m, lost, maxHp, ticks
  end
  local function alone(extra)
    ns.Content.sets.FX_ALONE = fixtureBoss(800, 40, extra)
    local ticks = Balance.bossAlone(Sim, "FX_ALONE", 1, 101)
    ns.Content.sets.FX_ALONE = nil
    return ticks
  end
  local m, lost, maxHp, ticks = measure(800, 40)
  check(m and lost > 2 * maxHp, "the real tower is topped up and kept standing: lost " .. tostring(lost))
  eq(maxHp, 800, "the real tower's health")
  eq(m, 800 / lost, "its health over the health lost")
  eq(ticks, alone(), "the time to kill as in the boss-alone run, when nothing reads the tower's health")
  local m2, lost2, _, ticks2 = measure(1600, 40)
  eq(ticks2 .. " " .. lost2, ticks .. " " .. lost, "the same run: health alone changes nothing in it")
  eq(m2, 2 * m, "a tower twice as tough with the same damage has twice the margin")
  local m3, lost3 = measure(800, 200)
  check(lost3 < lost and m3 > m, ("more Armor, less health lost and a wider margin: %d < %d"):format(lost3, lost))
  -- Effects sized from the tower's health act as in play: a heal of 1% of
  -- its maximum on each hit taken, a shield of 10% of it recast every 100
  -- ticks, a health cost of 1% of it on each bolt.
  local mh, lostH = measure(800, 40, function(c)
    c.tower.triggers = { { on = D.ON_HIT_TAKEN, effect = D.EFF_HEAL, a = 100 } }
  end)
  check(lostH < lost and lostH > lost / 2 and mh > m,
    ("a small heal saves a little health: %d of %d"):format(lostH, lost))
  local ms, lostS = measure(800, 40, function(c)
    c.buffs = { { id = 1, duration = 100, shield = 1, shieldBp = 1000 } }
    c.abilities[#c.abilities + 1] = { id = 2, act = D.ACT_BUFF, cd = 100, school = D.HOLY, buff = 1 }
    c.tower.abilities[#c.tower.abilities + 1] = 2
  end)
  check(lostS < lost and lostS > lost / 2 and ms > m,
    ("a shield sized from the real tower absorbs a little: %d of %d"):format(lostS, lost))
  local mc, lostC = measure(800, 40, function(c) c.abilities[1].hpCostBp = 100 end)
  check(mc and lostC > lost and mc < m, ("a health cost counts as health lost: %d > %d"):format(lostC, lost))
  -- A strike that kills the boss at once, gated on the tower's health:
  -- the margin run opens the gate, the boss-alone run never does.
  local function finisher(below)
    return function(c)
      c.abilities[#c.abilities + 1] = { id = 2, act = D.ACT_STRIKE, cd = 10, range = 60, school = D.NATURE,
        tags = D.TAG_SPELL, power = 1000000, hpBelow = below, sel = { { filter = D.F_ANY, score = D.S_NEAREST } } }
      c.tower.abilities[#c.tower.abilities + 1] = 2
    end
  end
  eq(alone(finisher(3000)), ticks, "the boss-alone tower never drops under the gate")
  local _, _, _, ticksG = measure(800, 40, finisher(3000))
  check(ticksG < ticks, ("the gate opens on the real tower: %d < %d"):format(ticksG, ticks))
  -- A tower that one hit takes from full to nothing has no margin.
  eq(measure(50, 0), nil, "the tower fell")
end)

test("balance: with its ultimate node, a boss-alone run owns the node's rows; fired at the tower, it waits for the boss", function()
  local Balance = T.Balance
  local war = ns.Content.sets.WARRIOR
  local support = T.classFile("WARRIOR").options.support
  local ULT_BS, BS_PULSE = 1006, 1007
  local node = Balance.ultimateNode(war, 1)
  eq(node.id .. " " .. node.ultimate, "1 " .. ULT_BS, "Arms' ultimate sits on node 1")
  eq(Balance.ultimateNode(war, 3).id, 11, "Protection's on node 11")
  check(Balance.ultimateNode(ns.Content.fixture, 1) == nil, "no tree, no node")
  local warBoss = Balance.bosses(Sim, war)[1]
  local plain = Balance.bossContent(war, warBoss, 1)
  check(plain.tree == nil and plain.tower.ultimate == ULT_BS, "by default the ultimate is the tower's, the tree gone")
  local c = Balance.bossContent(war, warBoss, 1, nil, true)
  eq(#c.tree, 1, "the tree keeps one node")
  check(c.tree[1].id == 1 and c.tree[1].after == nil and c.tower.ultimate == nil, "that node, bought first")
  check(c.keep == nil and #c.waves == 1, "no Keep, the boss alone")
  check(war.tree[1].after == nil and war.tree[2].after ~= nil, "the class's own tree is untouched")
  ns.Content.sets.WARRIOR_NODE1 = c
  ns.Content.sets.WARRIOR_BOSS1 = plain
  -- The default run lacks the node's pulse and fires the ultimate as the
  -- boss appears; the node's run has the pulse and fires at the same time;
  -- fired at the tower, it waits for the boss there, and the pulse then
  -- hits it six times.
  local function watch(set, n, atTower)
    local seen = { pulses = 0, last = 0 }
    local w = Balance.bossRun(Sim, set, 1, 101, support, function(w)
      local log = w.inputLog
      for i = 1, log.n do
        if log.kind[i] == "ult" and not seen.ult then
          seen.ult = log.tick[i]
          for k = 1, w.ent.orderN do
            local s = w.ent.order[k]
            if w.ent.alive[s] and Int.hasBit(w.ent.flags[s], D.FLAG_BOSS) then seen.at = w.ent.dist[s] <= w.ent.stop[s] end
          end
        end
      end
      local r = Sim.Trigger.rowOf(w, w.spec.abilityIndex[BS_PULSE] or 0)
      if r > 0 then
        local acc = w.abl.acc[r]
        if acc > seen.last then seen.pulses = seen.pulses + 1 end
        seen.last = acc
        seen.row = true
      end
    end, n, atTower)
    seen.status = w.status
    return seen
  end
  local a, b, c2 = watch("WARRIOR_BOSS1"), watch("WARRIOR_NODE1", 1), watch("WARRIOR_NODE1", 1, true)
  check(not a.row and a.ult and not a.at, "default: no pulse row, the ultimate before the boss arrives")
  check(b.row and b.ult == a.ult and not b.at, "node: the pulse row, the ultimate at the default time")
  check(c2.row and c2.ult > a.ult and c2.at, "at the tower: the pulse row, the ultimate with the boss there")
  eq(c2.pulses, 6, "six Bladestorm pulses")
  eq(a.status .. " " .. b.status .. " " .. c2.status, "won won won", "all kill the boss")
  ns.Content.sets.WARRIOR_NODE1, ns.Content.sets.WARRIOR_BOSS1 = nil, nil
end)

test("balance: the node's rows and firing at the tower each move the boss-alone numbers", function()
  local Balance = T.Balance
  local legacy = ns.Content.legacy
  local support = T.LEGACY_OPTIONS.support
  local sets, boss = ns.Content.sets, Balance.bosses(Sim, legacy)[1]
  sets.LEGACY_B2 = Balance.bossContent(legacy, boss, 2)
  sets.LEGACY_R2 = Balance.bossContent(legacy, boss, 2, legacy.tower.hp)
  sets.LEGACY_NB2 = Balance.bossContent(legacy, boss, 2, nil, true)
  sets.LEGACY_NR2 = Balance.bossContent(legacy, boss, 2, legacy.tower.hp, true)
  -- Enhancement, seed 101: ticks to kill, then the health the real tower
  -- lost and the ticks of that run.
  local function run(alone, real, node, atTower)
    local t = Balance.bossAlone(Sim, alone, 2, 101, support, node, atTower)
    local _, lost, maxHp, ticks = Balance.bossMargin(Sim, real, 2, 101, support, node, atTower)
    eq(maxHp, legacy.tower.hp, "the real tower")
    return t .. " " .. lost .. " " .. ticks
  end
  -- Node 7 carries the Farseer ultimate and no row of its own, so owning
  -- it gives the default numbers; firing at the tower moves them.
  eq(run("LEGACY_B2", "LEGACY_R2"), "954 216 954", "default")
  eq(run("LEGACY_NB2", "LEGACY_NR2", 7), "954 216 954", "the Farseer ultimate's node")
  eq(run("LEGACY_NB2", "LEGACY_NR2", 7, true), "870 198 880", "the node, fired at the tower")
  eq(run("LEGACY_B2", "LEGACY_R2", nil, true), "870 198 880", "fired at the tower without the node")
  local m, t, node = Balance.nodeMargins(Sim, ns.Content, T.LEGACY, 2, 1, support)
  eq(("%d %d %.4f"):format(node.id, t, m), "7 954 4.6296", "nodeMargins, one seed")
  m, t = Balance.nodeMargins(Sim, ns.Content, T.LEGACY, 2, 1, support, true)
  eq(("%d %.4f"):format(t, m), "870 5.0505", "nodeMargins at the tower")
  check(sets[T.LEGACY .. "_NODE2"].tree[1].id == 7
    and sets[T.LEGACY .. "_NODEREAL2"].tower.hp == legacy.tower.hp, "its two sets")
  sets.LEGACY_B2, sets.LEGACY_R2, sets.LEGACY_NB2, sets.LEGACY_NR2 = nil, nil, nil, nil
  sets[T.LEGACY .. "_NODE2"], sets[T.LEGACY .. "_NODEREAL2"] = nil, nil
  -- The legacy set with a row on node 7: node 11's Maelstrom Rage (melee
  -- hits under the Farseer buff stack Maelstrom and fire its bolt). Owning
  -- the node adds the row, which moves the numbers; fired at the tower,
  -- the ultimate waits for the boss and the row adds nothing.
  local RAGE_NODE, RAGE_BOLT = 11, 17
  local rows = deepCopy(legacy)
  local farseer, rage = rows.tree[7], rows.tree[RAGE_NODE]
  check(farseer.id == 7 and farseer.ultimate > 0 and farseer.abilities == nil and farseer.triggers == nil,
    "node 7: the Farseer ultimate, with no row")
  check(rage.id == RAGE_NODE and rage.abilities[1] == RAGE_BOLT and #rage.triggers == 1, "node 11 and its bolt")
  farseer.abilities, farseer.triggers = { RAGE_BOLT }, deepCopy(rage.triggers)
  sets.LEGACY_ROWS = rows
  sets.LEGACY_ROWS_B2 = Balance.bossContent(rows, boss, 2)
  sets.LEGACY_ROWS_R2 = Balance.bossContent(rows, boss, 2, rows.tower.hp)
  sets.LEGACY_ROWS_NB2 = Balance.bossContent(rows, boss, 2, nil, true)
  sets.LEGACY_ROWS_NR2 = Balance.bossContent(rows, boss, 2, rows.tower.hp, true)
  eq(run("LEGACY_ROWS_B2", "LEGACY_ROWS_R2"), "954 216 954", "a row on node 7: default")
  eq(run("LEGACY_ROWS_NB2", "LEGACY_ROWS_NR2", 7), "964 216 945", "a row on node 7: the node's rows")
  eq(run("LEGACY_ROWS_NB2", "LEGACY_ROWS_NR2", 7, true), "870 198 880", "a row on node 7: the node, at the tower")
  eq(run("LEGACY_ROWS_B2", "LEGACY_ROWS_R2", nil, true), "870 198 880", "a row on node 7: at the tower, no node")
  m, t, node = Balance.nodeMargins(Sim, ns.Content, "LEGACY_ROWS", 2, 1, support)
  eq(("%d %d %.4f"):format(node.id, t, m), "7 964 4.6296", "a row on node 7: nodeMargins, one seed")
  m, t = Balance.nodeMargins(Sim, ns.Content, "LEGACY_ROWS", 2, 1, support, true)
  eq(("%d %.4f"):format(t, m), "870 5.0505", "a row on node 7: nodeMargins at the tower")
  check(#sets.LEGACY_ROWS_NODE2.tree[1].triggers == 1, "the node's set keeps the row")
  for _, suffix in ipairs({ "", "_B2", "_R2", "_NB2", "_NR2", "_NODE2", "_NODEREAL2" }) do
    sets["LEGACY_ROWS" .. suffix] = nil
  end
  check(Balance.nodeMargins(Sim, ns.Content, T.LEGACY, 3, 0, support) == nil, "no seed, no median")
  sets[T.LEGACY .. "_NODE3"], sets[T.LEGACY .. "_NODEREAL3"] = nil, nil
end)

test("balance: tools/bossalone.lua prints the node margins only with node", function()
  local function tool(args)
    local p = io.popen("cd '" .. root:gsub("'", "'\\''") .. "' && " .. T.LUA .. " tools/bossalone.lua " .. args .. " 2>&1")
    local out = p:read("*a")
    p:close()
    return out
  end
  -- The report the tool prints (Balance.bossAloneReport), made here with
  -- one seed and the given options for the set named key; with
  -- reference, the legacy boss's reference is that many ticks while it
  -- runs. The sets it adds are taken off again and the reference put
  -- back, whether it ends or fails.
  local function report(key, withNode, options, reference)
    local sets, had, out = ns.Content.sets, {}, {}
    local refs, kind = T.Balance.BOSS_REFERENCE, ns.Content.legacyKinds.BOSS
    local kept = refs[kind]
    if reference then refs[kind] = reference end
    for k in pairs(sets) do had[k] = true end
    local ok, err = pcall(T.Balance.bossAloneReport, Sim, ns.Content, { key }, function() return options end, 1,
      withNode, function(s) out[#out + 1] = s end)
    refs[kind] = kept
    local added = {}
    for k in pairs(sets) do
      if not had[k] then added[#added + 1] = k end
    end
    for _, k in ipairs(added) do sets[k] = nil end
    check(ok, "the report: " .. tostring(err))
    return table.concat(out)
  end
  -- The tool prints that report for the class it names.
  local rogue = T.classFile("ROGUE").options
  eq(tool("rogue 1"), report("ROGUE", false, rogue), "rogue 1: the report")
  eq(tool("rogue 1 node"), report("ROGUE", true, rogue), "rogue 1 node: the report with the node lines")
  check(tool("rogue 1 nodes"):find("the arguments after the class are a seed count, node and keystone=N", 1, true), "a wrong third argument")
  -- The usage's options may stand where the seed count does.
  check(tool("rogue keystone=1"):find("keystone 1 with its affixes", 1, true), "an option in the seed count's place")
  -- The report's lines, on the legacy set with its own options.
  local plain, node = report(T.LEGACY, false, T.LEGACY_OPTIONS), report(T.LEGACY, true, T.LEGACY_OPTIONS)
  local line = "  enhancement  margin 4.63\n"
  check(plain:find(line, 1, true) and not plain:find("node 7:", 1, true), "without node, the margin line alone")
  check(node:find(line .. (" "):rep(15) .. "node 7: margin 4.63, median 954 ticks; "
    .. "fired at the tower: margin 5.05, median 870 ticks\n", 1, true), "with node, its line")
  -- The legacy set's boss has no reference: no ratio, no mark.
  check(plain:find("  boss kind " .. ns.Content.legacyKinds.BOSS .. ", wave scale 15700 bp, reference none\n", 1, true),
    "the legacy boss: no reference")
  check(not plain:find("s%) x%d") and not plain:find("  past x", 1, true), "no ratio without a reference")
  -- With a reference, each node line reads its two medians against it.
  local withRef = report(T.LEGACY, true, T.LEGACY_OPTIONS, 1000)
  check(withRef:find((" "):rep(15) .. "node 7: margin 4.63, median 954 ticks, x0.95; "
    .. "fired at the tower: margin 5.05, median 870 ticks, x0.87\n", 1, true), "with a reference, the node line's ratios")
  check(T.Balance.BOSS_REFERENCE[ns.Content.legacyKinds.BOSS] == nil, "the legacy boss's reference put back")
  check(node:find("               node 12: ", 1, true), "every family's node line")
  eq(node:gsub("\n               node [^\n]*", ""), plain, "the rest as without node")
end, nil, 12)

test("balance: Balance.bosses: each boss the content's waves bring, at its first wave's scale", function()
  local Balance = T.Balance
  -- The legacy set meets its roster's one boss, at the scale of the wave
  -- that brings it.
  do
    local set = ns.Content.legacy
    local list = Balance.bosses(Sim, set)
    eq(#list, 1, "the legacy set: one boss")
    eq(list[1].kind .. " " .. list[1].scale, ns.Content.legacyKinds.BOSS .. " 15700", "the legacy set's boss and scale")
    eq(Balance.endBoss(Sim, set).kind, list[1].kind, "the legacy set: its end boss")
  end
  -- A roster of three bosses: kind 9 on a wave with no scale and again
  -- later, kind 10 first at 15000, kind 11 on no wave; and an elite.
  local c = deepCopy(ns.Content.fixture)
  c.cards = {}
  for _, k in ipairs({ 9, 10, 11 }) do
    c.enemies[#c.enemies + 1] = { kind = k, hp = 4000, armor = 0, radius = 4, speed = 200, damage = 40,
      cooldown = 20, range = 0, flags = D.FLAG_BOSS }
  end
  c.enemies[#c.enemies + 1] = { kind = 12, hp = 400, armor = 0, radius = 4, speed = 200, damage = 4,
    cooldown = 20, range = 0, flags = D.FLAG_ELITE }
  c.waves = {
    { scale = 12000, groups = { { enemy = 2 }, { enemy = 12 } } },
    { scale = 15000, groups = { { enemy = 2 }, { enemy = 10 } } },
    { groups = { { enemy = 9 } } },
    { scale = 20000, groups = { { enemy = 2 }, { enemy = 10 }, { enemy = 9 } } },
  }
  local list = Balance.bosses(Sim, c)
  eq(#list, 2, "the two bosses a wave brings")
  eq(list[1].kind .. " " .. list[1].scale, "9 10000", "roster order; no scale is 10000")
  eq(list[2].kind .. " " .. list[2].scale, "10 15000", "the first wave that holds it")
  eq(Balance.bossScale(Sim, c), 10000, "the first boss's scale")
  eq(Balance.bossScale(Sim, c, 10), 15000, "a boss by kind")
  check(not pcall(Balance.bossScale, Sim, c, 11), "a boss no wave brings has no scale")
  eq(Balance.endBoss(Sim, c).kind, 10, "the end boss: the last wave's first boss, not the roster's first")
  local alone = Balance.bossContent(c, list[2], 1)
  eq(#alone.waves .. " " .. #alone.waves[1].groups, "1 1", "one wave, one group")
  local g = alone.waves[1].groups[1]
  eq(g.enemy .. " " .. g.count .. " " .. alone.waves[1].scale, "10 1 15000", "that boss alone, at its scale")
  eq(#c.waves, 4, "the content's own waves untouched")
  -- A wave or group field Balance.bosses does not read stops it, so a
  -- boss cannot hide in it.
  c.waves[4].pool = { { groups = { { enemy = 11 } } } }
  local ok, err = pcall(Balance.bosses, Sim, c)
  check(not ok and err == "wave 4: Balance.bosses does not read pool", "a wave field: " .. tostring(err))
  c.waves[4].pool = nil
  c.waves[2].groups[2].alts = { 11 }
  ok, err = pcall(Balance.bosses, Sim, c)
  check(not ok and err == "wave 2 group 2: Balance.bosses does not read alts", "a group field: " .. tostring(err))
  c.waves[2].groups[2].alts = nil
  c.waves[4] = { scale = 20000, groups = { { enemy = 2 } } }
  eq(Balance.endBoss(Sim, c).kind, 9, "no boss on the last wave: the first boss")
  c.waves = { { scale = 12000, groups = { { enemy = 2 } } } }
  check(not pcall(Balance.bosses, Sim, c), "no wave brings a boss")
end)

test("balance: Balance.bosses reads alternatives and pack fields; the end bosses are each last alternative's first boss", function()
  local Balance = T.Balance
  -- Kinds 9, 10 and 11 bosses, 12 an elite. Wave 2 holds boss 11 only in
  -- its second alternative; the last wave's alternatives bring 10, then 9
  -- before 10, then nothing but kind 2, then 10 again.
  local c = deepCopy(ns.Content.fixture)
  c.cards = {}
  for _, k in ipairs({ 9, 10, 11 }) do
    c.enemies[#c.enemies + 1] = { kind = k, hp = 4000, armor = 0, radius = 4, speed = 200, damage = 40,
      cooldown = 20, range = 0, flags = D.FLAG_BOSS }
  end
  c.enemies[#c.enemies + 1] = { kind = 12, hp = 400, armor = 0, radius = 4, speed = 200, damage = 4,
    cooldown = 20, range = 0, flags = D.FLAG_ELITE }
  local function grp(kind, more)
    local t = { enemy = kind, count = 2, every = 10, delay = 0 }
    for k, v in pairs(more or {}) do t[k] = v end
    return t
  end
  c.waves = {
    { at = 0, scale = 11000, groups = { grp(2, { pack = 2, arc = 3, rows = 1 }), grp(12, { turn = 128 }) } },
    { at = 300, scale = 12000, alts = { { groups = { grp(2) } }, { groups = { grp(2), grp(11, { count = 1 }) } } } },
    { at = 600, scale = 15000, alts = {
      { groups = { grp(2), grp(10, { count = 1 }) } },
      { groups = { grp(12), grp(9, { count = 1 }), grp(10, { count = 1 }) } },
      { groups = { grp(2, { pack = 2 }) } },
      { groups = { grp(10, { count = 1 }) } },
    } },
  }
  check(pcall(Sim.compile, c), "the content compiles")
  local list = Balance.bosses(Sim, c)
  eq(#list, 3, "three bosses, one only in an alternative")
  eq(list[1].kind .. " " .. list[1].scale, "9 15000", "kind 9 at the last wave's scale")
  eq(list[2].kind .. " " .. list[2].scale, "10 15000", "kind 10 at the last wave's scale")
  eq(list[3].kind .. " " .. list[3].scale, "11 12000", "kind 11, from its alternative, at its wave's scale")
  local ends = Balance.endBosses(Sim, c)
  eq(#ends .. " " .. ends[1].kind .. " " .. ends[2].kind, "2 10 9", "each alternative's first boss, once, in order")
  eq(ends[1].scale, 15000, "at its scale")
  -- An end boss that a wave before brings too: its first wave's scale in
  -- the boss list, the last wave's as an end boss.
  table.insert(c.waves[1].groups, grp(10, { count = 1 }))
  eq(Balance.bossScale(Sim, c, 10), 11000, "in the boss list, its first wave's scale")
  eq(Balance.endBosses(Sim, c)[1].kind .. " " .. Balance.endBosses(Sim, c)[1].scale, "10 15000",
    "as an end boss, the last wave's")
  table.remove(c.waves[1].groups)
  local ok, err = pcall(Balance.endBoss, Sim, c)
  check(not ok and err == "2 end bosses: measure each of Balance.endBosses", "the one end boss refuses two: "
    .. tostring(err))
  eq(#Balance.groupLists(c.waves[3]) .. " " .. #Balance.groupLists(c.waves[1]), "4 1", "group lists")
  -- One alternative alone with a boss: one end boss.
  c.waves[3].alts = { { groups = { grp(2) } }, { groups = { grp(9, { count = 1 }) } } }
  eq(#Balance.endBosses(Sim, c) .. " " .. Balance.endBosses(Sim, c)[1].kind, "1 9", "one end boss")
  eq(Balance.endBoss(Sim, c).kind, 9, "the one end boss")
  -- None on the last wave: the first boss of the list.
  c.waves[3].alts = { { groups = { grp(2) } }, { groups = { grp(12) } } }
  eq(#Balance.endBosses(Sim, c) .. " " .. Balance.endBosses(Sim, c)[1].kind, "1 11", "no end boss: the first boss")
  -- An alternative's unknown field, or one of its groups', stops it.
  c.waves[2].alts[2].scale = 13000
  ok, err = pcall(Balance.bosses, Sim, c)
  check(not ok and err == "wave 2 alternative 2: Balance.bosses does not read scale", "an alternative field: " .. tostring(err))
  c.waves[2].alts[2].scale = nil
  c.waves[2].alts[2].groups[2].alts = { 11 }
  ok, err = pcall(Balance.bosses, Sim, c)
  check(not ok and err == "wave 2 alternative 2 group 2: Balance.bosses does not read alts", "its group's: " .. tostring(err))
  -- The shared content's end boss is its one boss, as is the legacy
  -- set's; Content.roster's are Ramstein and Aku'mai under pair 1,
  -- Ramstein and Edwin VanCleef under pair 2, Captain Greenskin and
  -- Aku'mai under pair 3, Ramstein and Hogger under pair 4, Captain
  -- Greenskin and Hogger under pair 5, King Gordok and Aku'mai under pair
  -- 6, King Gordok and Edwin VanCleef under pair 7, King Gordok and Hogger
  -- under pair 8, Lord Kazzak and Aku'mai under pair 9, Lord Kazzak and
  -- Edwin VanCleef under pair 10, Lord Kazzak and Hogger under pair 11.
  local rk = ns.Content.roster.kinds
  local names = { T.LEGACY }
  for _, class in ipairs(ns.Content.classes) do names[#names + 1] = class end
  for _, class in ipairs(names) do
    local set = ns.Content.sets[class]
    local e = Balance.endBosses(Sim, set)
    local got = {}
    for i, b in ipairs(e) do got[i] = b.kind .. (b.pairs and (":" .. table.concat(b.pairs, ",")) or "") .. " " .. b.scale end
    if set.enemies == ns.Content.roster.enemies then
      eq(table.concat(got, ", "), ("%d:1,2,4 18055, %d:3,5 18055, %d:6,7,8 18055, %d:9,10,11 18055, "
        .. "%d:1,3,6,9 18055, %d:2,7,10 18055, %d:4,5,8,11 18055"):format(rk.RAMSTEIN, rk.GREENSKIN, rk.GORDOK,
        rk.KAZZAK, rk.AKUMAI, rk.VANCLEEF, rk.HOGGER), class .. "'s end bosses")
    else
      check(set == ns.Content.legacy, class .. " plays the roster")
      eq(table.concat(got, ", "), ns.Content.legacyKinds.BOSS .. " 15700", class .. "'s end boss")
    end
  end
end)

test("balance: a set with two end bosses measures each: endBoss refuses it, nodeMargins needs the boss, the report measures both", function()
  local Balance, sets, roster = T.Balance, ns.Content.sets, ns.Content.roster
  -- The Warrior's set on Content.roster under family pair 1: Ramstein
  -- and Aku'mai.
  local set = Balance.pairContent(sets.WARRIOR, 1)
  sets.FXR_WAR = set
  local options = T.classFile("WARRIOR").options
  local ends = Balance.endBosses(Sim, set)
  eq(#ends .. " " .. ends[1].kind .. " " .. ends[2].kind, "2 " .. roster.kinds.RAMSTEIN .. " " .. roster.kinds.AKUMAI,
    "two end bosses")
  local ok, err = pcall(Balance.endBoss, Sim, set)
  check(not ok and err == "2 end bosses: measure each of Balance.endBosses", "endBoss: " .. tostring(err))
  ok, err = pcall(Balance.nodeMargins, Sim, ns.Content, "FXR_WAR", 1, 1, options.support)
  check(not ok and err == "2 end bosses: measure each of Balance.endBosses", "nodeMargins with no boss: " .. tostring(err))
  -- Against each end boss in turn, nodeMargins measures that boss.
  local got = {}
  for i, boss in ipairs(ends) do
    local m, t, node = Balance.nodeMargins(Sim, ns.Content, "FXR_WAR", 1, 1, options.support, false, boss)
    check(node and m and t, "nodeMargins against kind " .. boss.kind)
    eq(sets.FXR_WAR_NODE1.waves[1].groups[1].enemy, boss.kind, "its boss-alone set holds kind " .. boss.kind)
    got[i] = ("%d %.4f"):format(t, m)
  end
  check(got[1] ~= got[2], "the two end bosses measure apart: " .. got[1] .. ", " .. got[2])
  -- The boss-alone report: one block per end boss, each family measured
  -- against that boss, each block naming its boss's reference.
  local parts = {}
  Balance.bossAloneReport(Sim, ns.Content, { "FXR_WAR" }, function(class)
    eq(class, "FXR_WAR", "the options of the class measured")
    return options
  end, 1, false, function(text) parts[#parts + 1] = text end)
  local out = table.concat(parts)
  check(out:find("^keystone 5, no affix;"), "the header: " .. out)
  local _, blocks = out:gsub("\n  boss kind ", "")
  local _, medians = out:gsub("\n  median of the families: ", "")
  eq(blocks .. " " .. medians, "2 2", "one block per end boss")
  local at = {}
  for i, boss in ipairs(ends) do
    local ref = Balance.BOSS_REFERENCE[boss.kind]
    local head = ("  boss kind %d, wave scale %d bp, reference %d ticks (%.1f s)\n"):format(boss.kind, boss.scale,
      ref, ref / 20)
    at[i] = out:find(head, 1, true)
    check(at[i], "its block: " .. head)
    for f = 1, 3 do
      local alone = sets[("FXR_WAR_BOSS%d_%d"):format(f, boss.kind)]
      eq(alone.waves[1].groups[1].enemy, boss.kind, ("family %d against kind %d"):format(f, boss.kind))
      local t = Balance.bossAlone(Sim, ("FXR_WAR_BOSS%d_%d"):format(f, boss.kind), f, Balance.BOSS_SEEDS[1],
        options.support)
      local line = ("  %-12s %6d   median %6d ticks"):format(options.families[f], t, t)
      local from = out:find(line, at[i], true)
      check(from and (i == #ends or from < out:find(("  boss kind %d,"):format(ends[i + 1].kind), 1, true)),
        "in its block: " .. line)
    end
  end
  check(at[1] < at[2], "in end boss order")
  for name in pairs(sets) do
    if name:find("^FXR_WAR") then sets[name] = nil end
  end
end, nil, 3)

test("balance: a family past x1.5 of its boss's reference is marked and counted, and the report goes on", function()
  local Balance, sets = T.Balance, ns.Content.sets
  sets.FXR_WAR = Balance.pairContent(sets.WARRIOR, 1)
  local options = T.classFile("WARRIOR").options
  local ends = Balance.endBosses(Sim, sets.FXR_WAR)
  local kept = {}
  for k, v in pairs(Balance.BOSS_REFERENCE) do kept[k] = v end
  -- The first end boss's reference 1 tick: every family past it; the
  -- second's far above every time: none; no reference: no ratio, no mark.
  local function report(refs)
    for k in pairs(Balance.BOSS_REFERENCE) do Balance.BOSS_REFERENCE[k] = nil end
    for k, v in pairs(refs) do Balance.BOSS_REFERENCE[k] = v end
    local parts = {}
    local ok, read = pcall(Balance.bossAloneReport, Sim, ns.Content, { "FXR_WAR" }, function() return options end, 1,
      false, function(text) parts[#parts + 1] = text end)
    for k in pairs(Balance.BOSS_REFERENCE) do Balance.BOSS_REFERENCE[k] = nil end
    for k, v in pairs(kept) do Balance.BOSS_REFERENCE[k] = v end
    check(ok, "the report: " .. tostring(read))
    return table.concat(parts), read
  end
  local out, read = report({ [ends[1].kind] = 1, [ends[2].kind] = 1000000 })
  eq(#read .. " " .. read[1].kind .. " " .. read[2].kind, "2 " .. ends[1].kind .. " " .. ends[2].kind, "the read, in order")
  -- The read's median is the median of the three families' times.
  for i, boss in ipairs(ends) do
    local times = {}
    for f = 1, 3 do
      times[f] = Balance.bossAlone(Sim, ("FXR_WAR_BOSS%d_%d"):format(f, boss.kind), f, Balance.BOSS_SEEDS[1],
        options.support)
    end
    eq(read[i].median, Balance.median(times, 3), "the read's median against kind " .. boss.kind)
  end
  eq(read[1].n .. " " .. read[1].past .. " " .. read[2].n .. " " .. read[2].past, "3 3 3 0", "families read and past")
  local _, marks = out:gsub("  past x1%.5\n", "")
  eq(marks, 3, "three marks, all on the first boss")
  check(out:find("x0.00\n", 1, true), "a ratio far under 1, unmarked")
  out, read = report({})
  check(not out:find("s%) x%d") and not out:find("  past x", 1, true) and read[1].past == 0,
    "no reference: no ratio, no mark")
  check(out:find(("  boss kind %d, wave scale %d bp, reference none\n"):format(ends[1].kind, ends[1].scale), 1, true),
    "the block says so")
  check(read[1].median and read[1].median > 0, "the read's median, with no reference")
  for name in pairs(sets) do
    if name:find("^FXR_WAR") then sets[name] = nil end
  end
end, nil, 2)

test("balance: every end boss of every class set has a pinned boss-alone reference, the same within a slot's twins", function()
  local Balance = T.Balance
  local rk = ns.Content.roster.kinds
  local nameOf = {}
  for name, kind in pairs(rk) do nameOf[kind] = name end
  local pinned = {}
  for kind, ticks in pairs(Balance.BOSS_REFERENCE) do
    pinned[#pinned + 1] = kind
    check(type(ticks) == "number" and ticks > 0 and ticks == math.floor(ticks), "kind " .. kind .. ": whole ticks")
  end
  table.sort(pinned)
  -- Every class set plays the roster: its end bosses are the pinned
  -- kinds, no more, no fewer, so a new end boss cannot go unread.
  for _, class in ipairs(ns.Content.classes) do
    local set = ns.Content.sets[class]
    if set then
      local kinds = {}
      for i, b in ipairs(Balance.endBosses(Sim, set)) do kinds[i] = b.kind end
      table.sort(kinds)
      local names = {}
      for i, k in ipairs(kinds) do names[i] = nameOf[k] or tostring(k) end
      eq(table.concat(kinds, " "), table.concat(pinned, " "), class .. "'s end bosses (" .. table.concat(names, ", ")
        .. ") are the pinned ones")
    end
  end
  -- The end bosses of one slot hold rows equal but for their creature
  -- type and that of the adds they call; only the Paladin reads a
  -- creature type, and each of its families stays on one side of the
  -- median against them all, so their references are equal.
  local bySlot = {}
  for _, e in ipairs(ns.Content.roster.enemies) do
    if Balance.BOSS_REFERENCE[e.kind] then
      local key = ("%d %d %d %d"):format(e.hp, e.armor, e.damage, e.castKind or 0)
      bySlot[key] = bySlot[key] or {}
      table.insert(bySlot[key], e.kind)
    end
  end
  for _, kinds in pairs(bySlot) do
    for _, k in ipairs(kinds) do
      eq(Balance.BOSS_REFERENCE[k], Balance.BOSS_REFERENCE[kinds[1]],
        nameOf[k] .. "'s reference, as " .. nameOf[kinds[1]] .. "'s")
    end
  end
end)

test("balance: the boss-alone boss has the health a keystone-5 run gives it on its last wave, with no affix", function()
  local Balance, sets = T.Balance, ns.Content.sets
  eq(Balance.BOSS_KEYSTONE, 5, "keystone 5")
  local set = sets.WARRIOR
  local last = set.waves[#set.waves]
  local run = Sim.newRun({ seed = 101, keystone = 5, class = "WARRIOR" })
  local enemyBp = run.cache.enemyBp
  local rowOf = {}
  for _, e in ipairs(set.enemies) do rowOf[e.kind] = e end
  for _, boss in ipairs(Balance.endBosses(Sim, set)) do
    eq(boss.scale, last.scale, "kind " .. boss.kind .. " at the last wave's scale")
    sets.FXK_ALONE = Balance.bossContent(set, boss, 1)
    local w = Sim.newRun({ seed = 101, keystone = Balance.BOSS_KEYSTONE, class = "FXK_ALONE" })
    Balance.bossBuild(Sim, w, 1, T.classFile("WARRIOR").options.support)
    local hp
    for _ = 1, 2000 do
      Sim.step(w)
      for i = 1, w.ent.orderN do
        local s = w.ent.order[i]
        if w.ent.alive[s] and w.ent.kind[s] == boss.kind then hp = hp or w.ent.maxHp[s] end
      end
      if hp then break end
    end
    sets.FXK_ALONE = nil
    local scale = Int.clamp(Int.bp(enemyBp, last.scale), 1, D.SCALE_MAX)
    eq(hp, Int.clamp(Int.bp(rowOf[boss.kind].hp, scale), 1, D.MAX_HP), "kind " .. boss.kind .. "'s health")
  end
end)

test("lib: T.ordinaryEnemy takes the roster's first enemy with no boss or elite flag", function()
  local c = { enemies = {
    { kind = 50, flags = D.FLAG_ELITE }, { kind = 51, flags = D.FLAG_BOSS }, { kind = 52 }, { kind = 53 } } }
  eq(T.ordinaryEnemy(c), 52, "past an elite and a boss")
  c.enemies[3].flags = D.FLAG_ELITE + D.FLAG_BOSS
  eq(T.ordinaryEnemy(c), 53, "past one with both flags")
  c.enemies[4] = nil
  check(not pcall(T.ordinaryEnemy, c), "a roster with no ordinary enemy")
end)

test("lib: the tough waves bring the legacy roster to a content with a roster of its own", function()
  -- The legacy set with its roster renumbered (kinds 1840 on), its waves
  -- with it: a content of its own that names no legacy kind.
  local own = deepCopy(ns.Content.legacy)
  local map = {}
  for i, e in ipairs(own.enemies) do
    map[e.kind] = 1839 + i
    e.kind = 1839 + i
  end
  for _, e in ipairs(own.enemies) do
    if e.castEnemy then e.castEnemy = map[e.castEnemy] end
  end
  for _, wave in ipairs(own.waves) do
    for _, g in ipairs(wave.groups) do g.enemy = map[g.enemy] end
  end
  check(pcall(Sim.compile, own), "the renumbered content compiles")
  local bare = deepCopy(own)
  bare.waves = deepCopy(T.TOUGH_WAVES)
  local ok, err = pcall(Sim.compile, bare)
  check(not ok and err == "wave group names an unknown enemy", "the tough waves alone name no kind of it: " .. tostring(err))
  local c = T.withToughWaves(deepCopy(own))
  c.rules.rareDraft = nil
  check(pcall(Sim.compile, c), "with the legacy roster they run (no rare draft past the eight waves)")
  eq(fp(c.enemies), fp(ns.Content.legacy.enemies), "the legacy roster, copied")
  check(c.enemies ~= ns.Content.legacy.enemies, "a copy, not the legacy set's table")
  eq(fp(c.waves), fp(T.TOUGH_WAVES), "the tough waves")
  local swarmer = ns.Content.legacyKinds.SWARMER
  local pack = { { at = 0, groups = { { enemy = swarmer, count = 1, every = 1, delay = 0 } } } }
  eq(fp(T.withToughWaves(deepCopy(own), pack).waves), fp(pack), "or the waves given")
  eq(T.ordinaryEnemy(c), swarmer, "its first ordinary enemy is the legacy roster's")
end)

-- The feel measures (tests/feel.lua) on fixtures of their own.
-- FX_FEELBOARD: a board a test stages by hand, with a shield, an ordinary
-- archer and no wave before tick 100000.
local FX_ARCHER = 9
ns.Content.sets.FX_FEELBOARD = (function()
  local c = fxContent({ 1 })
  c.enemies[#c.enemies + 1] = { kind = FX_ARCHER, hp = 300, armor = 0, radius = 2, speed = 100, damage = 5,
    cooldown = 20, range = 30 }
  c.buffs = { { id = 1, duration = 1000, shield = 1, shieldBp = 1000 } }
  c.waves = { { at = 100000, groups = { { enemy = FX_SWARM, count = 1, every = 1, delay = 0 } } } }
  return c
end)()

-- FX_FEELRUN: a whole run of the tower's MELEE strike (10), a damage over
-- time put by a MELEE strike (40), one from a status with the MELEE tag
-- (41), a plain one (3), a shield (42) and the Stoneclaw placeable, on
-- the trigger fixture's waves (casters' and the lich's bolts, an elite,
-- two bosses).
ns.Content.sets.FX_FEELRUN = (function()
  local c = fxAlly({ 3, 10, 40, 41, 42 }, nil, { placeable = 26,
    mods = { { stat = D.M_CRIT, value = -500 }, { stat = D.M_DAMAGE, value = 30000 } } })
  local ab = c.abilities
  ab[#ab + 1] = { id = 40, act = D.ACT_STRIKE, cd = 40, range = 60, school = D.PHYSICAL, tags = D.TAG_MELEE,
    power = 8000, status = 3, sel = { NEAREST } }
  ab[#ab + 1] = { id = 41, act = D.ACT_STRIKE, cd = 50, range = 60, school = D.FIRE, tags = D.TAG_SPELL,
    power = 4000, status = 4, sel = { NEAREST } }
  ab[#ab + 1] = { id = 42, act = D.ACT_BUFF, cd = 100, school = D.HOLY, buff = 6 }
  c.statuses[3] = { id = 3, period = 20, power = 1000, duration = 120, school = D.PHYSICAL }
  c.statuses[4] = { id = 4, period = 20, power = 800, duration = 120, school = D.FIRE, tags = D.TAG_MELEE }
  c.buffs[6] = { id = 6, duration = 100, shield = 1, shieldBp = 5 }
  return c
end)()

-- FX_FEELFAR: a tower that strikes the nearest enemy from 60 and kills
-- it there; FX_FEELNEAR: one that hits only within 10, on a stream of
-- swarmers (the only enemy of its roster) that crowd it.
ns.Content.sets.FX_FEELFAR = (function()
  local c = fxContent({ 1 }, NOCRIT)
  c.abilities[1].cd = 4
  c.abilities[1].power = 60000
  c.waves = { { at = 0, groups = { { enemy = FX_SWARM, count = 60, every = 8, delay = 0 } } } }
  return c
end)()
ns.Content.sets.FX_FEELNEAR = (function()
  local c = fxContent({ 1 }, NOCRIT)
  c.abilities[1].range = 20
  c.abilities[1].power = 20000
  c.abilities[1].cd = 2
  c.enemies = { c.enemies[1] }
  c.waves = { { at = 0, groups = { { enemy = FX_SWARM, count = 120, every = 3, delay = 0 } } } }
  return c
end)()

test("feel: on a staged board, each hit, death and sample counts where its rules put it", function()
  local Feel, World, SUB = T.Feel, Sim.World, Sim.World.SUB
  local Effect, Buff = Sim.Effect, Sim.Buff
  local hurt0, absorb0 = Effect.hurt, Buff.absorb
  -- Stages the board on w and makes the same calls on it, sampling with
  -- sample (nil: none) at three points. Returns what each call returned.
  local function stage(w, sample)
    local ent, t = w.ent, w.towerSlot
    local tx, ty = ent.x[t], ent.y[t]
    local index = {}
    for i = 1, w.spec.enemyN do index[w.spec.enemies[i].kind] = i end
    local function put(kind, d)
      local s = World.spawnEnemy(w, index[kind], 0, 50 * SUB)
      ent.x[s], ent.y[s] = tx + d, ty
      return s
    end
    local e1, e2, e3 = put(FX_SWARM, 10 * SUB), put(FX_SWARM, 28 * SUB + 7), put(FX_SWARM, 28 * SUB + 8)
    local e4, e5, e6 = put(FX_BRUTE, 20 * SUB), put(FX_ELITE, 12 * SUB), put(FX_BOSS, 14 * SUB)
    local e7, e8 = put(FX_ARCHER, 50 * SUB), put(FX_SWARM, 80 * SUB)
    local pet = World.spawnAlly(w, D.ROLE_PET, 30, tx + 5 * SUB, ty, 2 * SUB, 100)
    local out = { hp1 = ent.hp[e1], reduced = Sim.Effect.reduce(1000, ent.armor[e4], w.spec.armorK) }
    local function rec(...) out[#out + 1] = { ... } end
    local function samp() if sample then sample() end end
    samp()
    rec(Sim.Effect.hurt(w, t, e1, ent.hp[e1] + 100, 0))
    rec(Sim.Effect.hurt(w, t, e5, ent.hp[e5] * 3, 0))
    samp()
    rec(Sim.Effect.hurt(w, t, e2, ent.hp[e2], 0))
    rec(Sim.Effect.hurt(w, t, e3, 50, 0))
    rec(Sim.Effect.hurt(w, t, e4, 1000, 0))
    rec(Sim.Effect.hurt(w, t, e6, 500, 0))
    rec(Sim.Effect.hurt(w, t, e8, 40, 0))
    rec(Sim.Effect.hurt(w, e7, e8, 100000, 0))
    rec(Sim.Effect.hurt(w, e4, t, 100, 0))
    rec(Sim.Effect.hurt(w, e7, t, 30, 0))
    rec(Sim.Effect.hurt(w, e3, pet, 20, 0))
    Buff.apply(w, 1, 50)
    rec(Sim.Buff.absorb(w, e4, 80))
    rec(Sim.Effect.hurt(w, t, e7, 100000, 0))
    samp()
    return out
  end
  local function newWorld() return Sim.newRun({ seed = 5, keystone = 1, class = "FX_FEELBOARD" }) end
  local plainW, w = newWorld(), newWorld()
  local plain = stage(plainW, nil)
  local cell = Feel.newCell("FX_FEELBOARD", "staged", 1)
  local sample, detach = Feel.attach(Sim, w, cell)
  check(Effect.hurt ~= hurt0 and Buff.absorb ~= absorb0, "the wrappers in place")
  check(not pcall(Feel.attach, Sim, plainW, Feel.newCell("x", "x", 1)), "one world at a time")
  local got = stage(w, sample)
  detach()
  check(Effect.hurt == hurt0 and Buff.absorb == absorb0, "the originals back")
  -- The wrappers return what the originals return and leave the world
  -- as the originals leave it, a shield's soak included.
  eq(fp(got), fp(plain), "every call returns what it returns unmeasured")
  eq(Sim.hash(w), Sim.hash(plainW), "the same world")
  local r = {}
  for i, v in ipairs(plain) do r[i] = v[2] end
  local left = plain[12][1]
  local soaked = 80 - left
  check(soaked > 0, "the shield soaks")
  eq(r[1], plain.hp1, "a killing blow removes the health left: overkill out")
  eq(r[5], plain.reduced, "Armor applied")
  check(r[5] < 1000, "Armor takes some")
  -- Buckets: 10, 12 and 14 in the first; 20 and 28 + 7/256 in the
  -- second; 28 + 8/256 (28 + 1/32) in the third; 50; 80.
  eq(fp(cell.dmgAll), fp({ r[1] + r[2] + r[6], r[3] + r[5], r[4], r[13], r[7] }), "damage by bucket, every enemy")
  eq(fp(cell.dmgOrd), fp({ r[1], r[3] + r[5], r[4], r[13], r[7] }), "on ordinary ones: no elite, no boss")
  eq(fp(cell.deathAll), fp({ 2, 1, 0, 1, 0 }), "deaths by bucket")
  eq(fp(cell.deathOrd), fp({ 1, 1, 0, 1, 0 }), "ordinary deaths")
  eq(cell.enemySide .. " " .. cell.enemySideDeaths, r[8] .. " 1", "an enemy's kill counts apart")
  eq(cell.unattributed, r[1] + r[2] + r[3] + r[4] + r[5] + r[6] + r[7] + r[13], "a test's own calls: unattributed")
  -- Samples: the tower and the pet never count; 28 + 7/256 is within
  -- 28, 28 + 1/32 is not.
  eq(fp(cell.alive), fp({ [8] = 1, [6] = 1, [3] = 1 }), "enemies alive per sample")
  eq(fp(cell.ring), fp({ [5] = 1, [3] = 1, [2] = 1 }), "enemies within 28 per sample")
  eq(cell.taken .. " " .. cell.absorbed, (130 + soaked) .. " " .. soaked, "taken: health and the shield's soak; the pet's hit out")
  eq(fp(cell.takenCat), fp({ melee = 100 + soaked, ranged = 30 }), "a hit by range at the hit: none melee, some ranged")
  eq(fp(cell.takenKind), fp({ [FX_BRUTE] = 100 + soaked, [FX_ARCHER] = 30 }), "by kind")
  local s = Feel.stats(cell)
  local ord = r[1] + r[3] + r[5] + r[4] + r[13] + r[7]
  local all = ord + r[2] + r[6]
  local function f(v) return ("%.6f"):format(v) end
  eq(f(s.nearDamage), f(100 * (r[1] + r[3] + r[5]) / ord), "the near share of ordinary damage: two buckets")
  eq(f(s.nearDamageAll), f(100 * (r[1] + r[2] + r[6] + r[3] + r[5]) / all), "and of all damage")
  eq(f(s.nearDeaths) .. " " .. f(s.farDeaths), f(200 / 3) .. " " .. f(100 / 3), "ordinary deaths near and far")
  eq(f(s.crowdTicks), f(200 / 3), "samples with 3 or more within 28")
  eq(f(s.aliveMean) .. " " .. s.aliveMedian .. " " .. s.aliveP95 .. " " .. s.aliveMax .. " " .. s.ticks,
    f(17 / 3) .. " 6 8 8 3", "alive mean, median, p95, max and samples")
  eq(s.deaths .. " " .. s.ordDeaths .. " " .. s.enemySideDeaths, "4 3 1", "deaths counted")
  eq(f(s.takenCat.melee) .. " " .. f(s.takenCat.ranged) .. " " .. f(s.takenCat.bolt),
    f(100 * (100 + soaked) / (130 + soaked)) .. " " .. f(100 * 30 / (130 + soaked)) .. " " .. f(0), "taken shares")
  -- Buckets round to 1/16 unit: 28 + 1/32 is the first past 28.
  eq(Feel.bucketOf(16) .. Feel.bucketOf(16.03) .. Feel.bucketOf(16.04) .. Feel.bucketOf(28) .. Feel.bucketOf(28.03)
    .. Feel.bucketOf(28.04) .. Feel.bucketOf(45.004) .. Feel.bucketOf(70) .. Feel.bucketOf(70.1), "112223345",
    "the buckets")
  local m, med, p95, max, n = Feel.histStats({ [1] = 10, [4] = 9, [30] = 1 })
  eq(("%.1f %d %d %d %d"):format(m, med, p95, max, n), "3.8 1 4 30 20", "the histogram's mean, median, p95 and max")
end)

-- FX_FEELRUN's measures over seed 1000 + 7919 with the greedy picker. An
-- independent count from the run's hit, death, absorb and cast events
-- gives the same numbers. The sources: A<ability>:<role> hits, S<status>
-- ticks; m MELEE, d damage over time.
local FEEL_RUN_GOLDEN = table.concat({
  "runs 1 win 100.0000 wave 3.0000",
  "damage 166863 ord 87863 near 75.3252 nearAll 63.6348",
  "melee 62.0833 dot 66.5234 ord 60.6854 62.1115 near 73.0764 unattributed 0.0000",
  "deaths 198 193 all {,1=,174,2=,5,3=,14,4=,5,5=,0,} ord {,1=,173,2=,5,3=,10,4=,5,5=,0,} near 92.2280",
  "alive 31.8499 13 108 127 ticks 5576 crowd 47.2023",
  "taken 112989 absorbed 48387 melee 38.9454 ranged 23.1748 bolt 37.8798",
  "sources A10:tower=70343m A3:tower=15800 A40:tower=33251m A41:tower=14606 S1=25454d S3=4077md S4=3332md",
}, "\n")

test("feel: a whole fixture run's measures", function()
  local Feel = T.Feel
  local cell = Feel.measure(Sim, "FX_FEELRUN", "greedy", 1, { Feel.seed(1) })
  local s = Feel.stats(cell)
  local function f(v) return ("%.4f"):format(v) end
  local keys = {}
  for k in pairs(cell.ab) do keys[#keys + 1] = k end
  table.sort(keys)
  local src = {}
  for i, k in ipairs(keys) do
    local a = cell.ab[k]
    src[i] = ("%s=%d%s%s"):format(k, a.dmg, a.melee and "m" or "", a.dot and "d" or "")
  end
  local got = table.concat({
    "runs " .. s.runs .. " win " .. f(s.winRate) .. " wave " .. f(s.meanWave),
    "damage " .. s.damage .. " ord " .. s.ordDamage .. " near " .. f(s.nearDamage) .. " nearAll " .. f(s.nearDamageAll),
    "melee " .. f(s.melee) .. " dot " .. f(s.meleeDot) .. " ord " .. f(s.meleeOrd) .. " " .. f(s.meleeDotOrd)
      .. " near " .. f(s.meleeNear) .. " unattributed " .. f(s.unattributed),
    "deaths " .. s.deaths .. " " .. s.ordDeaths .. " all " .. fp(cell.deathAll) .. " ord " .. fp(cell.deathOrd)
      .. " near " .. f(s.nearDeaths),
    "alive " .. f(s.aliveMean) .. " " .. s.aliveMedian .. " " .. s.aliveP95 .. " " .. s.aliveMax .. " ticks " .. s.ticks
      .. " crowd " .. f(s.crowdTicks),
    "taken " .. s.taken .. " absorbed " .. s.absorbed .. " melee " .. f(s.takenCat.melee) .. " ranged "
      .. f(s.takenCat.ranged) .. " bolt " .. f(s.takenCat.bolt),
    "sources " .. table.concat(src, " "),
  }, "\n")
  eq(got, FEEL_RUN_GOLDEN, "the fixture run's measures")
end)

-- FX_FEELFUSE: sappers that die with their first attack among swarmers,
-- against a tower that kills some of each before they reach it.
local FX_SAPPER = 9
ns.Content.sets.FX_FEELFUSE = (function()
  local c = fxContent({ 1 }, NOCRIT)
  c.abilities[1].cd = 8
  c.enemies[#c.enemies + 1] = { kind = FX_SAPPER, hp = 120, armor = 0, radius = 3, speed = 120, damage = 20,
    cooldown = 20, range = 0, fuse = 1 }
  c.waves = { { at = 0, groups = {
    { enemy = FX_SAPPER, count = 24, every = 12, delay = 0 },
    { enemy = FX_SWARM, count = 12, every = 25, delay = 5 },
  } } }
  return c
end)()

test("feel: a fuse death counts apart, per run, in no death share", function()
  local Feel = T.Feel
  local Effect, Buff = Sim.Effect, Sim.Buff
  local hurt0, absorb0, explode0 = Effect.hurt, Buff.absorb, Effect.explode
  -- The same run unmeasured, counting its explode and death events.
  local w = Sim.newRun({ seed = Feel.seed(1), keystone = 1, class = "FX_FEELFUSE" })
  local explodes, deaths = 0, 0
  while w.status == "running" and w.tick < 20000 do
    Sim.step(w)
    Sim.drainEvents(w, function(kind, _, b)
      if kind == "explode" then explodes = explodes + 1 end
      if kind == "death" and (b == FX_SAPPER or b == FX_SWARM) then deaths = deaths + 1 end
    end)
  end
  eq(w.status, "won", "the plain run ends")
  check(explodes > 0 and explodes < 24, "some sappers explode, some are killed: " .. explodes)
  local cell = Feel.newCell("FX_FEELFUSE", "greedy", 1)
  local r = Feel.play(Sim, "FX_FEELFUSE", "greedy", 1, Feel.seed(1), nil, nil, cell)
  eq(Sim.hash(r.world), Sim.hash(w), "the measured run is that run")
  check(Effect.hurt == hurt0 and Buff.absorb == absorb0 and Effect.explode == explode0, "the originals back")
  eq(cell.fuseDeaths, explodes, "every explode counted, once")
  local s = Feel.stats(cell)
  eq(s.fuseDeaths, explodes, "in the stats")
  eq(s.deaths + s.fuseDeaths, deaths, "a death is a kill or a fuse's, never both")
  eq(s.deaths, 36 - explodes, "the kills: every other body")
  -- Twice the run: per run, the count doubles.
  Feel.play(Sim, "FX_FEELFUSE", "greedy", 1, Feel.seed(1), nil, nil, cell)
  eq(cell.fuseDeaths .. " " .. cell.runs, 2 * explodes .. " 2", "counted per run")
  eq(Feel.stats(cell).fuseDeaths, 2 * explodes, "the stats hold every run's")
  -- The report (tools/feel.lua's) prints them per run, and the kind by
  -- its number; a cell with none prints no fuse line.
  local function report(c)
    local parts = {}
    Feel.report(Sim, ns.Content, c, nil, nil, {}, {}, function(text) parts[#parts + 1] = text end)
    return table.concat(parts)
  end
  local text = report(cell)
  local line = ("\n  fuse deaths (died with their own attack, in no share above): %.1f/run\n"):format(explodes)
  check(text:find(line, 1, true), "the fuse line, per run: " .. text)
  check(text:find("by kind kind " .. FX_SAPPER .. " ", 1, true), "a fixture kind by its number: " .. text)
  cell.fuseDeaths = 0
  check(not report(cell):find("fuse deaths", 1, true), "no fuse line without one")
  cell.fuseDeaths = 2 * explodes
  -- Staged: an explode on an attached world counts, outside the death
  -- buckets; on another world it does not.
  local staged = Sim.newRun({ seed = 5, keystone = 1, class = "FX_FEELFUSE" })
  local plain = Sim.newRun({ seed = 5, keystone = 1, class = "FX_FEELFUSE" })
  local c2 = Feel.newCell("FX_FEELFUSE", "staged", 1)
  local _, detach = Feel.attach(Sim, staged, c2)
  check(Effect.explode ~= explode0, "the explode wrapper in place")
  local sapper = 0
  for i = 1, staged.spec.enemyN do
    if staged.spec.enemies[i].kind == FX_SAPPER then sapper = i end
  end
  local s1 = Sim.World.spawnEnemy(staged, sapper, 0, 50 * Sim.World.SUB)
  local s2 = Sim.World.spawnEnemy(plain, sapper, 0, 50 * Sim.World.SUB)
  Effect.explode(staged, s1)
  Effect.explode(plain, s2)
  detach()
  check(Effect.explode == explode0, "the original back")
  eq(c2.fuseDeaths, 1, "the attached world's explode")
  eq(fp(c2.deathAll) .. fp(c2.deathOrd), fp({ 0, 0, 0, 0, 0 }) .. fp({ 0, 0, 0, 0, 0 }), "in no death bucket")
  eq(Sim.hash(staged), Sim.hash(plain), "the wrapper leaves the world as the original does")
  eq(Feel.newCell("x", "x", 1).fuseDeaths, 0, "a new cell holds none")
  -- A kind of either roster by its name there.
  local Content = ns.Content
  local fuse = ns.Content.sets.FX_FEELFUSE
  eq(Feel.kindName(Sim, Content, Content.roster.kinds.RAT, fuse), "rat", "a roster kind")
  eq(Feel.kindName(Sim, Content, Content.roster.kinds.AKUMAI, fuse), "akumai", "a roster end boss")
  eq(Feel.kindName(Sim, Content, Content.legacyKinds.BOSS, fuse), "boss", "a legacy roster kind")
  eq(Feel.kindName(Sim, Content, FX_SAPPER, fuse), "kind " .. FX_SAPPER, "another kind by its number")
end)

test("feel: a cast counts where it starts, by kind, and ends interrupted, stopped otherwise or finished", function()
  local Feel, World, SUB = T.Feel, Sim.World, Sim.World.SUB
  local push0 = World.pushEvent
  local w = Sim.newRun({ seed = 3, keystone = 1, class = "FX_FEELBOARD" })
  local cell = Feel.newCell("FX_FEELBOARD", "skip", 1)
  local _, detach = Feel.attach(Sim, w, cell)
  check(World.pushEvent ~= push0, "a wrapper stands in for pushEvent")
  local t = w.towerSlot
  local tx, ty = w.ent.x[t], w.ent.y[t]
  local before = w.events.n
  local pushed = 0
  local function push(kind, a, b, d)
    World.pushEvent(w, kind, a, b, tx + (d or 0), ty, 0)
    pushed = pushed + 1
  end
  -- A bolt started at the edge of the ring finishes.
  push("castStart", 101, D.CAST_BOLT, 28 * SUB + 7)
  push("cast", 101, 0)
  -- One just past the ring is interrupted: its castStop, then the
  -- interrupt that names it.
  push("castStart", 102, D.CAST_BOLT, 28 * SUB + 8)
  push("castStop", 102, 0)
  push("interrupt", 1, 102)
  -- One at the edge of the reach is stopped with no interrupt.
  push("castStart", 103, D.CAST_BOLT, 60 * SUB + 7)
  push("castStop", 103, 0)
  -- A heal just past the reach is stopped; an interrupt that names
  -- another caster leaves it so.
  push("castStart", 104, D.CAST_HEAL, 60 * SUB + 8)
  push("castStop", 104, 0)
  push("interrupt", 1, 999)
  -- A summon is still under way at the end.
  push("castStart", 105, D.CAST_SUMMON, 10 * SUB)
  -- Events with no cast under way change nothing.
  push("interrupt", 1, 104)
  push("cast", 777, 0)
  push("castStop", 778, 0)
  eq(w.events.n, before + pushed, "every event still reaches the run's queue")
  detach()
  check(World.pushEvent == push0, "the original is back")
  local function rec(kind, zone)
    local r = (cell.casts[kind] or {})[zone]
    return r and (r.started .. " " .. r.interrupted .. " " .. r.stopped .. " " .. r.finished) or "none"
  end
  eq(rec(D.CAST_BOLT, 1), "1 0 0 1", "bolts within the ring")
  eq(rec(D.CAST_BOLT, 2), "2 1 1 0", "bolts from the ring to the reach")
  eq(rec(D.CAST_BOLT, 3), "none", "no bolt beyond the reach")
  eq(rec(D.CAST_HEAL, 3), "1 0 1 0", "heals beyond the reach")
  eq(rec(D.CAST_SUMMON, 1), "1 0 0 0", "a summon under way")
  local c = Feel.stats(cell).casts
  eq(Feel.CAST_KINDS[D.CAST_BOLT] .. " " .. Feel.CAST_KINDS[D.CAST_HEAL] .. " " .. Feel.CAST_KINDS[D.CAST_SUMMON],
    "bolts heals summons", "the kinds' names")
  eq(c.all.started, 5, "five casts")
  eq(c.all.interrupted .. " " .. c.all.stopped .. " " .. c.all.finished, "20 40 20", "their shares")
  eq(c[D.CAST_BOLT].all.started, 3, "three bolts")
  eq(c[D.CAST_BOLT][2].interrupted .. " " .. c[D.CAST_BOLT][2].stopped, "50 50", "the middle zone's shares")
  eq(c[D.CAST_HEAL][1].started .. " " .. c[D.CAST_HEAL][1].interrupted, "0 0", "an empty zone reads 0")
  -- A whole run of the legacy set, whose kit holds an interrupt: casts
  -- start, some are interrupted, and no cast ends twice.
  local run = Feel.measure(Sim, T.LEGACY, "family1", 1, { Feel.seed(1) }, { names = T.LEGACY_OPTIONS.families })
  local started, interrupted = 0, 0
  for kind = 1, #Feel.CAST_KINDS do
    for zone = 1, Feel.CAST_ZONES do
      local r = (run.casts[kind] or {})[zone]
      if r then
        started, interrupted = started + r.started, interrupted + r.interrupted
        check(r.stopped >= 0 and r.interrupted + r.stopped + r.finished <= r.started,
          "kind " .. kind .. " zone " .. zone .. ": no more ends than starts")
      end
    end
  end
  check(started > 0, "casts start")
  check(interrupted > 0, "the kit's interrupt stops some")
end)

test("feel: the feel gate holds a melee fixture and fails a ranged one, and measures what Feel.measure does", function()
  local Feel = T.Feel
  eq(Feel.GATE_SEEDS, 8, "eight gate seeds (docs/classes.md)")
  local melee = Feel.gates({ feel = { [1] = "melee" } })[1]
  local ranged = Feel.gates({ feel = { [1] = "ranged" } })[1]
  -- The far tower: every melee limit but the most alive missed.
  local far = Feel.stats(Feel.measure(Sim, "FX_FEELFAR", "family1", 1, Feel.seeds(Feel.GATE_SEEDS)))
  io.write("     far: " .. Feel.summary(far) .. "\n")
  local missed = Feel.judge(far, melee)
  local keys = {}
  for i, line in ipairs(missed) do keys[i] = line:match("^(%a+)") end
  eq(table.concat(keys, " "), "nearDamage nearDeaths crowdTicks aliveMean", "the melee limits the far tower misses")
  eq(#Feel.judge(far, ranged), 0, "it holds the ranged ones")
  local ok, err = pcall(T.feelGate, "FX_FEELFAR", {}, melee)
  check(not ok, "the generic feel gate fails it")
  check(tostring(err):find(table.concat(missed, "; "), 1, true), "on the same limits: " .. tostring(err))
  local loose = Feel.gates({ feel = { [1] = { role = "melee", nearDamage = 0, nearDeaths = 0, crowdTicks = 0,
    aliveMean = 0 } } })[1]
  check(pcall(T.feelGate, "FX_FEELFAR", {}, loose), "and holds it with the limits lowered")
  -- The near tower holds the melee limits and misses the ranged one.
  local near = T.feelGate("FX_FEELNEAR", {}, melee)
  io.write("     near: " .. Feel.summary(near) .. "\n")
  eq(table.concat(Feel.judge(near, ranged), "; "):match("^(%a+)"), "farDeaths", "the near tower misses ranged's")
  -- The gate's run is Feel.measure's with the family picker over the
  -- gate seeds: no auto-placer.
  local gated = T.feelGate("FX_FEELRUN", {}, loose)
  local measured = Feel.stats(Feel.measure(Sim, "FX_FEELRUN", "family1", 1, Feel.seeds(Feel.GATE_SEEDS)))
  eq(fp(gated), fp(measured), "the same stats")
  eq(gated.runs, Feel.GATE_SEEDS, "over the gate seeds")
  local placed = Feel.newCell("FX_FEELRUN", "family1", 1)
  for _, seed in ipairs(Feel.seeds(Feel.GATE_SEEDS)) do
    Feel.play(Sim, "FX_FEELRUN", "family1", 1, seed, nil, { place = true }, placed)
  end
  check(fp(Feel.stats(placed)) ~= fp(gated), "the auto-placer would change them")
end, nil, 5)

-- feelSets: a family's gate plays the set the option names for it, and
-- its line names that set; the other families play the class's own.
test("feel: a feel gate plays the set feelSets names for its family, and its line names the set", function()
  local Feel = T.Feel
  local melee = Feel.gates({ feel = { [1] = "melee" } })[1]
  local seeds = Feel.seeds(Feel.GATE_SEEDS)
  local near = Feel.stats(Feel.measure(Sim, "FX_FEELNEAR", "family1", 1, seeds))
  local far = Feel.stats(Feel.measure(Sim, "FX_FEELFAR", "family1", 1, seeds))
  eq(#Feel.judge(near, melee), 0, "the near set holds the melee limits")
  check(#Feel.judge(far, melee) > 0, "the far set misses them")
  -- The gate's result, its stats or error, and what it wrote.
  local function gate(class, options)
    local out, write0 = {}, io.write
    io.write = function(...)
      for _, v in ipairs({ ... }) do out[#out + 1] = tostring(v) end
    end
    local ok, got = pcall(T.feelGate, class, options, melee)
    io.write = write0
    return ok, got, table.concat(out)
  end
  local ok, s, out = gate("FX_FEELFAR", { feelSets = { [1] = "FX_FEELNEAR" } })
  check(ok, "the far class's gate holds on the near set: " .. tostring(s))
  eq(fp(s), fp(near), "the near set's stats")
  eq(out, ("     keystone 1, %d seeds on FX_FEELNEAR: %s\n"):format(Feel.GATE_SEEDS, Feel.summary(near)),
    "its line names the set")
  ok, s = gate("FX_FEELNEAR", { feelSets = { [1] = "FX_FEELFAR" } })
  check(not ok, "the near class's gate fails on the far set")
  check(tostring(s):find(table.concat(Feel.judge(far, melee), "; "), 1, true), "on the far set's limits: " .. tostring(s))
  ok, s, out = gate("FX_FEELFAR", { feelSets = { [2] = "FX_FEELNEAR" } })
  check(not ok, "a set named for another family leaves family 1 on the class's own")
  eq(out, ("     keystone 1, %d seeds: %s\n"):format(Feel.GATE_SEEDS, Feel.summary(far)), "and its line names none")
  -- Family 2's gate reads family 2's entry.
  local melee2 = Feel.gates({ feel = { [2] = "melee" } })[1]
  local near2 = Feel.stats(Feel.measure(Sim, "FX_FEELNEAR", "family2", 1, seeds))
  ok, s = pcall(T.feelGate, "FX_FEELFAR", { feelSets = { [1] = "FX_FEELFAR", [2] = "FX_FEELNEAR" } }, melee2)
  check(ok, "family 2's gate holds on its own entry's set: " .. tostring(s))
  eq(fp(s), fp(near2), "with that set's stats")
end, nil, 2)

test("feel: a measured run is the run Balance.play plays, for every class, and the wrappers come off after it", function()
  local Balance, Feel = T.Balance, T.Feel
  local Effect, Buff = Sim.Effect, Sim.Buff
  local hurt, absorb = Effect.hurt, Buff.absorb
  -- Each class's first family, and the second of three classes, so that
  -- shields, drains and melee kits all play; then FX_FEELRUN, whose
  -- shield soaks hits whatever the classes' kits hold.
  local cells = {}
  for _, class in ipairs(ns.Content.classes) do cells[#cells + 1] = { class, "family1" } end
  for _, class in ipairs({ "DRUID", "SHAMAN", "PALADIN" }) do cells[#cells + 1] = { class, "family2" } end
  cells[#cells + 1] = { "FX_FEELRUN", "greedy" }
  local absorbed = {}
  for k, cellOf in ipairs(cells) do
    local class, picker = cellOf[1], cellOf[2]
    local names = (T.classOptions[class] or {}).families
    local at = Balance.loadoutAt(Sim, class, { nodes = 0, ult = 0, keep = {} }, 1)
    local seed = Feel.seed(1)
    local plain = Balance.play(Sim, class, picker, 1, seed, at, { names = names })
    local cell = Feel.newCell(class, picker, 1)
    local seen = 0
    local r = Feel.play(Sim, class, picker, 1, seed, at, { names = names, after = function() seen = seen + 1 end }, cell)
    local what = class .. " " .. picker
    eq(Sim.hash(r.world), Sim.hash(plain.world), what .. ": the same final world")
    eq(r.tick .. " " .. r.status, plain.tick .. " " .. plain.status, what .. ": the same end")
    check(Effect.hurt == hurt and Buff.absorb == absorb, what .. ": the originals back")
    check(seen >= r.tick, what .. ": the caller's own after runs every step")
    local ticks = 0
    for _, n in pairs(cell.alive) do ticks = ticks + n end
    eq(ticks, r.tick, what .. ": one sample per tick")
    eq(cell.unattributed, 0, what .. ": every hit attributed")
    local s = Feel.stats(cell)
    check(s.damage > 0 and s.deaths > 0, what .. ": damage and deaths seen")
    absorbed[class] = (absorbed[class] or 0) + s.absorbed
    if k == 1 then
      -- The same run measured again gives the same cell.
      local again = Feel.newCell(class, picker, 1)
      Feel.play(Sim, class, picker, 1, seed, at, { names = names }, again)
      eq(fp(again), fp(cell), what .. ": the same measures")
    end
  end
  check(absorbed.FX_FEELRUN > 0, "a shield soaked a hit in the fixture's run")
  -- A run that raises puts the originals back and passes the error on,
  -- with its traceback.
  local ok, err = pcall(Feel.play, Sim, "SHAMAN", "nosuchpicker", 1, 1, nil, nil, Feel.newCell("SHAMAN", "x", 1))
  check(not ok and tostring(err):find("unknown picker", 1, true), "the error: " .. tostring(err))
  check(Effect.hurt == hurt and Buff.absorb == absorb, "the originals back after an error")
  local function boom() error("boom inside the run") end
  ok, err = pcall(Feel.play, Sim, "SHAMAN", "family1", 1, 1, nil, { start = boom }, Feel.newCell("SHAMAN", "x", 1))
  check(not ok and tostring(err):find("boom inside the run", 1, true)
    and tostring(err):find("stack traceback", 1, true), "an error in the run, with its traceback: " .. tostring(err))
  check(Effect.hurt == hurt and Buff.absorb == absorb, "the originals back after an error in the run")
end, nil, 6)

test("feel: a feel gate test exists for each family a class's feel option marks, and options are checked", function()
  local Feel = T.Feel
  local names = {}
  for _, t in ipairs(T.tests) do names[t.name] = true end
  local registered = 0
  for _, t in ipairs(T.tests) do
    if t.name:find(": feel gate: ", 1, true) then registered = registered + 1 end
  end
  local gates = 0
  for _, class in ipairs(ns.Content.classes) do
    if ns.Content.sets[class] then
      local options = T.classOptions[class]
      local marked = {}
      for _, g in ipairs(Feel.gates(options)) do
        marked[g.family] = g.role
        gates = gates + 1
      end
      for f = 1, 3 do
        local fname = (options.families or {})[f] or ("family" .. f)
        local prefix = class .. ": feel gate: " .. fname .. " holds the "
        local found
        for _, role in ipairs({ "melee", "ranged" }) do
          if names[prefix .. role .. " limits"] then found = role end
        end
        eq(tostring(found), tostring(marked[f]), class .. " family " .. f .. ": a gate test exactly when marked")
      end
      eq(#T.optionProblems(options), 0, class .. ": its options are known")
    end
  end
  eq(registered, gates, "one feel gate test per marked family")
  -- The option.
  eq(#Feel.gates({}) + #Feel.gates(nil), 0, "no option, no gate")
  local g = Feel.gates({ feel = { [3] = "ranged", [1] = { role = "melee", aliveMean = 10 } } })
  eq(#g .. " " .. g[1].family .. g[1].role .. " " .. g[2].family .. g[2].role, "2 1melee 3ranged", "in family order")
  eq(fp(g[1].limits), fp({ nearDamage = 60, nearDeaths = 60, crowdTicks = 40, aliveMean = 10, aliveMax = 250 }),
    "melee's limits, one overridden")
  eq(fp(g[2].limits), fp({ farDeaths = 60, aliveMax = 250 }), "ranged's limits")
  eq(fp(Feel.GATES), fp({ melee = { nearDamage = 60, nearDeaths = 60, crowdTicks = 40, aliveMean = 25, aliveMax = 250 },
    ranged = { farDeaths = 60, aliveMax = 250 } }), "the defaults stay")
  for _, bad in ipairs({ { [4] = "melee" }, { [1] = "tank" }, { [1] = { role = "melee", reach = 28 } },
    { [1] = { role = "ranged", farDeaths = "60" } }, { [1] = 3 }, "melee" }) do
    check(not pcall(Feel.gates, { feel = bad }), "refused: " .. fp(bad))
  end
  -- The limits at their edge pass.
  local edge = { nearDamage = 60, nearDeaths = 60, farDeaths = 60, crowdTicks = 40, aliveMean = 25, aliveMax = 250 }
  eq(#Feel.judge(edge, g[1]) + #Feel.judge(edge, g[2]), 0, "at each limit")
  edge.aliveMax = 251
  eq(table.concat(Feel.judge(edge, g[2]), "; "), "aliveMax 251.0 over 250", "one over the max")
  -- A class option no class test reads stops the registration.
  eq(table.concat(T.optionProblems({ melee = { [1] = true }, feels = {}, families = {} }), "; "),
    "unknown option feels; unknown option melee (the feel gates' option is feel)", "unknown options, sorted")
  local ok, err = pcall(T.registerClass, "NOSUCHCLASS", { melee = { [1] = true } })
  check(not ok and err == "NOSUCHCLASS: unknown option melee (the feel gates' option is feel)",
    "register refuses it first: " .. tostring(err))
  -- The random gate's limit on the roster: 9 of 60 unless a class states
  -- its own.
  eq(T.randomGate({}), 9, "the default limit")
  eq(T.randomGate({ randomGate = 4 }), 4, "a class's own limit")
end)

-- What tools/feel.lua prints for args, its errors included.
local function feelTool(args)
  local p = io.popen("cd '" .. root:gsub("'", "'\\''") .. "' && " .. T.LUA .. " tools/feel.lua " .. args .. " 2>&1")
  local out = p:read("*a")
  p:close()
  return out
end

-- The report's lines are read on the legacy set, which no class file
-- moves: its options mark no family, and its roster has no fuse enemy.
test("feel: tools/feel.lua reports a cell as Feel.stats reads it, a gate line only for a gate, and verifies runs", function()
  local Feel = T.Feel
  local tool = feelTool
  local class, options = T.LEGACY, T.LEGACY_OPTIONS
  -- The first family that no option marks.
  local f
  local marked = {}
  for _, g in ipairs(Feel.gates(options)) do marked[g.family] = true end
  for k = 3, 1, -1 do
    if not marked[k] then f = k end
  end
  check(f ~= nil, "a family no option marks")
  local picker = "family" .. f
  local args = ("%s %s 1 1"):format(class:lower(), picker)
  local names = options.families
  local s = Feel.stats(Feel.measure(Sim, class, picker, 1, { Feel.seed(1) }, { names = names }))
  eq(s.fuseDeaths, 0, "no fuse death on the legacy set")
  local out = tool(args)
  check(out:find(("%s %s (%s), keystone 1, 1 seeds: wins %.0f%%, mean wave %.1f"):format(class, picker,
    names[f], s.winRate, s.meanWave), 1, true), "the cell's line: " .. out)
  check(out:find(("ordinary enemies %.1f%% within 28, MELEE %.1f%%"):format(s.nearDamage, s.meleeOrd), 1, true),
    "the ordinary near damage and its MELEE share: " .. out)
  check(out:find(("all enemies %.1f%% within 28, MELEE %.1f%%"):format(s.nearDamageAll, s.melee), 1, true),
    "the near damage of all: " .. out)
  check(out:find(("; %.1f%% within 28, %.1f%% beyond\n"):format(s.nearDeaths, s.farDeaths), 1, true), "deaths: " .. out)
  check(out:find(("alive per tick: mean %.1f, median %d, p95 %d, max %d; ticks with 3+ within 28: %.1f%%\n"):format(
    s.aliveMean, s.aliveMedian, s.aliveP95, s.aliveMax, s.crowdTicks), 1, true), "density: " .. out)
  check(out:find(("melee %.1f%%, ranged %.1f%%, bolt %.1f%%"):format(s.takenCat.melee, s.takenCat.ranged,
    s.takenCat.bolt), 1, true), "damage taken: " .. out)
  for _, part in ipairs({ "  top sources: ", "  deaths ", "    ordinary " }) do
    check(out:find("\n" .. part, 1, true), "its line " .. part)
  end
  check(not out:find("feel gate", 1, true), "no gate line for a family no option marks")
  check(not out:find("fuse deaths", 1, true), "no fuse line on content without a fuse")
  check(s.casts.all.started > 0, "the legacy set's casters cast")
  check(out:find(("  casts %.1f/run: interrupted %.1f%%, stopped otherwise %.1f%%, finished %.1f%%\n"):format(
    s.casts.all.started, s.casts.all.interrupted, s.casts.all.stopped, s.casts.all.finished), 1, true),
    "the casts line: " .. out)
  check(out:find("\n    bolts ", 1, true), "a line for the bolts")
  -- With a role named, that role's verdict, as Feel.judge reads it.
  for _, role in ipairs({ "melee", "ranged" }) do
    local gate = Feel.gates({ feel = { [f] = role } })[1]
    local missed = Feel.judge(s, gate)
    local line = ("  feel gate (%s): %s\n"):format(role, #missed == 0 and "holds" or ("misses " .. table.concat(missed, "; ")))
    check(tool(args .. " " .. role):find(line, 1, true), role .. "'s verdict line " .. line)
  end
  local v = tool(args .. " verify")
  check(v:find(("verify %s %s L1 seed %d: same\nverify: every measured run matches its plain run\n"):format(class,
    picker, Feel.seed(1)), 1, true), "verify: " .. v)
  check(tool(args .. " check"):find("the fifth argument is verify, melee, ranged or nothing", 1, true),
    "a wrong fifth argument")
end, nil, 2)

-- all plays every class set, in the classes' order, and never the legacy
-- set; keystone 20 keeps each run to a few waves.
test("feel: tools/feel.lua all plays the class sets only", function()
  local want = {}
  for _, class in ipairs(ns.Content.classes) do
    if ns.Content.sets[class] then want[#want + 1] = class end
  end
  check(#want > 0, "a class set")
  local out = feelTool("all greedy 20 1")
  local got = {}
  for class in out:gmatch("(%S+) greedy, keystone 20, 1 seeds: ") do got[#got + 1] = class end
  eq(table.concat(got, " "), table.concat(want, " "), "one cell a class set: " .. out)
  check(not out:find(T.LEGACY, 1, true), "no legacy cell")
end)

-- gate in place of a seed count plays the feel gates' own seeds: on a
-- roster class, Feel.gateSeeds' two seeds of each run threat, which are
-- not the first eight; keystone 20 keeps each run to a few waves.
test("feel: tools/feel.lua gate plays the feel gates' seeds", function()
  local Feel = T.Feel
  local class = ns.Content.classes[1]
  local seeds = Feel.gateSeeds(Sim, class)
  eq(#seeds, Feel.GATE_SEEDS, "the gate's seed count")
  local plain = Feel.seeds(Feel.GATE_SEEDS)
  local differs = false
  for k = 1, #seeds do differs = differs or seeds[k] ~= plain[k] end
  check(differs, "on the roster the gate's seeds are not the first " .. Feel.GATE_SEEDS)
  local function lines(s)
    return ("%s greedy, keystone 20, %d seeds: wins %.0f%%, mean wave %.1f"):format(class, Feel.GATE_SEEDS, s.winRate,
      s.meanWave), ("alive per tick: mean %.1f, median %d, p95 %d, max %d; ticks with 3+ within 28: %.1f%%\n"):format(
      s.aliveMean, s.aliveMedian, s.aliveP95, s.aliveMax, s.crowdTicks)
  end
  local out = feelTool(("%s greedy 20 gate"):format(class:lower()))
  local head, density = lines(Feel.stats(Feel.measure(Sim, class, "greedy", 20, seeds)))
  check(out:find(head, 1, true), "the cell's line on the gate's seeds: " .. out)
  check(out:find(density, 1, true), "its density on the gate's seeds: " .. out)
  local _, plainDensity = lines(Feel.stats(Feel.measure(Sim, class, "greedy", 20, plain)))
  check(density ~= plainDensity, "the first seeds read another density")
end)

-- A family the class's feel option marks prints its gate's verdict
-- unasked, as Feel.judge reads it on the set the gate plays (the one
-- feelSets names for the family, whose name and numbers the tool then
-- prints, else the class's own), and a fuse line exactly when a fuse
-- enemy died with its own attack.
T.eachClass("feel: tools/feel.lua prints each marked family's gate verdict unasked, and a fuse line only for a fuse death",
  function(class)
  local Feel = T.Feel
  local options = T.classOptions[class]
  local gates = ns.Content.sets[class] and Feel.gates(options) or {}
  for _, g in ipairs(gates) do
    local level, picker = options.gateLevel or 1, "family" .. g.family
    local o = feelTool(("%s %s %d 1"):format(class:lower(), picker, level))
    local what = class .. " family " .. g.family
    local set = options.feelSets and options.feelSets[g.family]
    local on = set and (" on " .. set) or ""
    check(o:find("  feel gate (" .. g.role .. ")" .. on .. ": ", 1, true), what .. ": its gate line")
    local s = Feel.stats(Feel.measure(Sim, class, picker, level, { Feel.seed(1) }, { names = options.families }))
    local gs = set and Feel.stats(Feel.measure(Sim, set, picker, level, { Feel.seed(1) }, { names = options.families }))
      or s
    local missed = Feel.judge(gs, g)
    local line = ("  feel gate (%s)%s: %s\n"):format(g.role, on,
      #missed == 0 and "holds" or ("misses " .. table.concat(missed, "; ")))
    check(o:find(line, 1, true), what .. ": its verdict " .. line .. o)
    if set then
      local numbers = ("    %s, 1 seeds: %s\n"):format(set, Feel.summary(gs))
      check(o:find(numbers, 1, true), what .. ": the numbers of the set its gate plays " .. numbers .. o)
      check(not o:find("  feel gate (" .. g.role .. "): ", 1, true), what .. ": no verdict on the class's own set " .. o)
      -- The verdict's source, at the fewest seeds (up to 4) where the
      -- gate judges the class's own set and the named set apart: there
      -- the line is the named set's verdict and not the class set's.
      local verdict = function(stats)
        local m = Feel.judge(stats, g)
        return #m == 0 and "holds" or ("misses " .. table.concat(m, "; "))
      end
      local own, named = Feel.newCell(class, picker, level), Feel.newCell(set, picker, level)
      local atOwn = T.Balance.loadoutAt(Sim, class, { nodes = 0, ult = 0, keep = {} }, level)
      local atNamed = T.Balance.loadoutAt(Sim, set, { nodes = 0, ult = 0, keep = {} }, level)
      local n, vOwn, vNamed
      for k = 1, 4 do
        Feel.play(Sim, class, picker, level, Feel.seed(k), atOwn, { names = options.families }, own)
        Feel.play(Sim, set, picker, level, Feel.seed(k), atNamed, { names = options.families }, named)
        vOwn, vNamed = verdict(Feel.stats(own)), verdict(Feel.stats(named))
        if vOwn ~= vNamed then n = k break end
      end
      check(n ~= nil, what .. ": a seed count of 1-4 where the class's set and " .. set .. " get different verdicts")
      local apart = feelTool(("%s %s %d %d"):format(class:lower(), picker, level, n))
      local want = ("  feel gate (%s) on %s: %s\n"):format(g.role, set, vNamed)
      check(apart:find(want, 1, true), what .. ", " .. n .. " seeds: the named set's verdict " .. want .. apart)
      check(not apart:find(("  feel gate (%s) on %s: %s\n"):format(g.role, set, vOwn), 1, true),
        what .. ", " .. n .. " seeds: not the class set's verdict " .. apart)
      -- The numbers line reads the named set over every seed: pinned at
      -- the fewest seeds from 3 (up to 5) whose numbers differ from the
      -- first seed's alone.
      local first, m = Feel.summary(gs), n
      for k = n + 1, 5 do
        if m >= 3 and Feel.summary(Feel.stats(named)) ~= first then break end
        Feel.play(Sim, set, picker, level, Feel.seed(k), atNamed, { names = options.families }, named)
        m = k
      end
      local numbersAt = Feel.summary(Feel.stats(named))
      check(m >= 3 and numbersAt ~= first, what .. ": a seed count of 3-5 where " .. set
        .. "'s numbers differ from its first seed's")
      local many = m == n and apart or feelTool(("%s %s %d %d"):format(class:lower(), picker, level, m))
      local numbersLine = ("    %s, %d seeds: %s\n"):format(set, m, numbersAt)
      check(many:find(numbersLine, 1, true), what .. ", " .. m .. " seeds: the named set's numbers " .. numbersLine .. many)
      -- With a role named, the verdict is read on the class's own set
      -- against that role's default limits, and the named set is not
      -- played.
      for _, role in ipairs({ "melee", "ranged" }) do
        local r = feelTool(("%s %s %d 1 %s"):format(class:lower(), picker, level, role))
        local missed = Feel.judge(s, Feel.gates({ feel = { [g.family] = role } })[1])
        local line = ("  feel gate (%s): %s\n"):format(role,
          #missed == 0 and "holds" or ("misses " .. table.concat(missed, "; ")))
        check(r:find(line, 1, true), what .. ", " .. role .. ": the class set's verdict " .. line .. r)
        check(not r:find(" on " .. set, 1, true), what .. ", " .. role .. ": no line on " .. set .. " " .. r)
      end
    end
    eq(o:find("  fuse deaths ", 1, true) ~= nil, s.fuseDeaths > 0, what .. ": a fuse line exactly for a fuse death")
    if s.fuseDeaths > 0 then
      check(o:find(("  fuse deaths (died with their own attack, in no share above): %.1f/run\n"):format(s.fuseDeaths),
        1, true), what .. ": its fuse deaths")
    end
  end
end, 2)

---------------------------------------------------------------------------
-- Trees, the Keep and progress

local Progress = Sim.Progress

-- The sum of the nodes' bits.
local function nodeBits(...)
  local v = 0
  for _, id in ipairs({ ... }) do v = v + 2 ^ (id - 1) end
  return v
end
local ALL_NODES = 2 ^ 16 - 1

local function loadout(h)
  h.seed, h.keystone, h.class = h.seed or 7, h.keystone or 1, h.class or T.LEGACY
  return Sim.newRun(h)
end

-- The message fn raises, without its position.
local function why(fn, ...)
  local ok, err = pcall(fn, ...)
  check(not ok, "accepted")
  return (tostring(err):gsub("^[^:]*:%d+: ", ""))
end

local LEGACY_SPEC = loadout({}).spec

test("tree: a run owns its loadout's nodes and Keep ranks from the start; a bad loadout is rejected", function()
  local bare = loadout({})
  local spec, t = bare.spec, bare.towerSlot
  eq(spec.nodeN, 16, "class nodes")
  eq(spec.keepN, 4, "Keep nodes")
  eq(bare.cache.ultimate, 0, "no ultimate before the tree")
  for _, id in ipairs({ 5, 6, 7, 8 }) do eq(rowCount(bare, id), 0, "no row for ability " .. id) end
  eq(bare.ent.maxHp[t], 1000, "the tower's health")
  eq(bare.ent.armor[t], 40, "the tower's Armor")
  for i = 1, spec.nodeN do eq(bare.card.picks[spec.nodes[i].card], 0, "node " .. i .. " not owned") end

  local w = loadout({ nodes = nodeBits(1, 16), ult = 1, keep = { 5, 5 } })
  t = w.towerSlot
  eq(w.cache.ultimate, spec.abilityIndex[6], "Chain Lightning, from node 1")
  eq(rowCount(w, 6), 1, "its row")
  eq(rowCount(w, 5), 1, "the Stoneclaw, from node 16")
  eq(rowCount(w, 7) + rowCount(w, 8), 0, "no other ultimate")
  eq(w.ent.maxHp[t], 1200, "five ranks of +4% health")
  eq(w.ent.hp[t], 1200, "at full health")
  eq(w.ent.armor[t], 55, "five ranks of +3 Armor")
  eq(w.card.picks[spec.nodes[1].card], 1, "node 1 owned once")
  eq(w.card.picks[spec.nodes[2].card], 0, "node 2 not owned")
  eq(w.card.picks[spec.keep[1].card], 5, "a Keep node owned once per rank")
  local f = loadout({ nodes = nodeBits(7), ult = 7, keep = { [2] = 1 } })
  eq(f.cache.ultimate, spec.abilityIndex[7], "Rage of the Farseer, from node 7")
  eq(rowCount(f, 6), 0, "no Chain Lightning")
  eq(rowCount(f, 5), 0, "no Stoneclaw without node 16")
  eq(f.header.keep[1], 0, "a Keep node left out has no rank")
  eq(f.ent.armor[f.towerSlot], 43, "one rank of Armor")
  eq(loadout({ nodes = nodeBits(1, 7) }).cache.ultimate, 0, "owned ultimates wait for a choice")
  -- A node's ability joins the tower; a ward node's joins its ward.
  eq(rowCount(loadout({ nodes = nodeBits(1, 2, 3, 4, 5), keystone = 3 }), 15), 1, "Overcharge on the tower")
  eq(rowCount(loadout({ nodes = nodeBits(7, 8), keystone = 3 }), 39), 0, "Earth's Grasp waits for the Stoneclaw")
  -- Elemental Reach: spell range, and the placeable's haste.
  local reach = loadout({ nodes = nodeBits(1, 2, 3, 4), keystone = 2 })
  eq(Sim.Mods.sum(reach, D.M_RANGE, D.TAG_SPELL, D.NATURE), 10, "+10 spell range")
  eq(Sim.Mods.rate(reach, D.TAG_PLACE, D.NATURE), 15000, "the placeable 50% faster")

  eq(why(loadout, { nodes = nodeBits(2) }), "header node bought out of order", "node 2 alone")
  eq(why(loadout, { nodes = nodeBits(16) }), "header node bought out of order", "the Stoneclaw alone")
  eq(why(loadout, { nodes = nodeBits(1, 2, 3) }), "header nodes cost too much", "5 points at level 1")
  check(loadout({ nodes = nodeBits(1, 2, 3), keystone = 2 }), "5 points at level 2")
  eq(why(loadout, { nodes = nodeBits(17) }), "header names an unknown node", "node 17")
  eq(why(loadout, { nodes = 2 ^ 30 }), "header nodes out of range", "past the last node")
  eq(why(loadout, { nodes = -1 }), "header nodes out of range", "negative")
  eq(why(loadout, { nodes = 0.5 }), "header nodes out of range", "a fraction")
  eq(why(loadout, { nodes = nodeBits(1), ult = 7 }), "header ultimate out of range", "an ultimate not owned")
  eq(why(loadout, { nodes = nodeBits(1, 2), ult = 2 }), "header ultimate out of range", "a node with no ultimate")
  eq(why(loadout, { ult = 40 }), "header ultimate out of range", "an unknown node")
  eq(why(loadout, { ult = -1 }), "header ultimate out of range", "negative")
  eq(why(loadout, { keep = { 6 } }), "header keep out of range", "six ranks of five")
  eq(why(loadout, { nodes = false }), "header nodes out of range", "false nodes")
  eq(why(loadout, { ult = false }), "header ultimate out of range", "a false ultimate")
  eq(why(loadout, { keep = { false, false } }), "header keep out of range", "false ranks")
  eq(why(loadout, { keep = { -1 } }), "header keep out of range", "a negative rank")
  eq(why(loadout, { keep = { 1.5 } }), "header keep out of range", "half a rank")
  eq(why(loadout, { keep = { [5] = 1 } }), "header keep out of range", "a fifth Keep node")
  eq(why(loadout, { keep = { x = 1 } }), "header keep out of range", "a string key")
  eq(why(loadout, { keep = 5 }), "header keep must be a table", "not a table")
end)

ns.Content.sets.LEGACYPLACE = deepCopy(ns.Content.legacy)
for _, t in ipairs(ns.Content.sets.LEGACYPLACE.cards) do
  if t.id == 24425 then t.needs = D.TAG_PLACE end
end

test("draft: a need met by the ultimate or an unlocked placeable holds live and after a restore", function()
  local function offering(w, id)
    own(w, 421)
    local d = w.draft
    d.open, d.n, d.offerN, d.card[1], d.rank[1] = 1, 1, 1, w.spec.cardIndex[id], 0
    return Sim.Draft.valid(w, d.card[1], 0)
  end
  local w = Sim.newRun({ seed = 3, keystone = 1, class = "LEGACY", nodes = nodeBits(1), ult = 1 })
  check(offering(w, 24425), "an ultimate: offered")
  eq(reason(w), nil, "a draft offering it restores")
  local v = Sim.newRun({ seed = 3, keystone = 1, class = "LEGACY" })
  check(not offering(v, 24425), "no ultimate: not offered")
  eq(reason(v), "snapshot offer out of range", "nor restored")
  local p = Sim.newRun({ seed = 3, keystone = 1, class = "LEGACYPLACE", nodes = nodeBits(1, 16) })
  check(offering(p, 24425), "the Stoneclaw unlocked: a card that needs its tag is offered")
  eq(reason(p), nil, "and restores")
  local q = Sim.newRun({ seed = 3, keystone = 1, class = "LEGACYPLACE", nodes = nodeBits(1) })
  check(not offering(q, 24425), "not before")
  eq(reason(q), "snapshot offer out of range", "nor restored")
end)

-- The legacy content with a second Keep node of 20% mitigation a rank.
do
  local c = deepCopy(ns.Content.legacy)
  c.keep[2].mods = { { stat = D.M_MITIGATION, value = 2000 } }
  ns.Content.sets.FXMIT = c
end

test("mitigation: a share of each hit on the tower after Armor, the fraction carried to its next hit", function()
  local function run(keep) return Sim.newRun({ seed = 7, keystone = 1, class = "FXMIT", keep = keep }) end
  local function hit(w, s, amount)
    local t = w.towerSlot
    local before = w.ent.hp[t]
    local died, removed = Sim.Effect.damage(w, s, t, amount, 0)
    check(not died, "the tower stands")
    eq(before - w.ent.hp[t], removed, "the health a hit removes")
    return removed
  end

  local w = run({ 0, 1 })
  local s = park(w, 1, 30, 0)
  eq(w.cache.towerMit, 2000, "one rank: 20% of a hit")
  -- Armor 40 leaves 7 of 10; mitigation owes 1.4 points a hit.
  for i, left in ipairs({ 6, 6, 5, 6, 5 }) do eq(hit(w, s, 10), left, "hit " .. i .. " of 10") end
  eq(w.mitCarry, 0, "nothing owed after five hits: 28 of 35 landed")
  -- A hit of 1: four land, the fifth is removed whole.
  for i = 1, 4 do eq(hit(w, s, 1), 1, "hit " .. i .. " of 1") end
  local events = w.events.n
  eq(hit(w, s, 1), 0, "the fifth is removed whole")
  eq(w.events.n, events, "with no hit event")
  eq(w.mitCarry, 0, "and nothing is owed")

  -- The fraction owed survives a save.
  eq(hit(w, s, 10), 6, "a hit that leaves 0.4 owed")
  eq(w.mitCarry, 4000, "0.4 of a point")
  local r = assert(Sim.restore(Sim.snapshot(w)))
  eq(r.mitCarry, 4000, "restored")
  for i = 1, 4 do eq(hit(r, s, 10), hit(w, s, 10), "the restored run's hit " .. i) end
  local bad = Sim.snapshot(w)
  w.mitCarry = D.BP
  check(not Sim.restore(Sim.snapshot(w)), "a snapshot owing a whole point is rejected")
  w.mitCarry = 0
  check(Sim.restore(bad), "the untouched one restores")

  -- No rank, no mitigation; the ranks add up, to the cap at most.
  local bare = run({})
  local b = park(bare, 1, 30, 0)
  eq(bare.cache.towerMit, 0, "no rank")
  for i = 1, 3 do eq(hit(bare, b, 10), 7, "an unmitigated hit " .. i) end
  eq(bare.mitCarry, 0, "nothing owed without mitigation")
  eq(run({ 0, 3 }).cache.towerMit, 6000, "three ranks")
  eq(run({ 0, 5 }).cache.towerMit, D.MITIGATION_MAX, "the cap")
end)

test("tree: a restore rejects tower abilities its loadout and picks do not give", function()
  local function make()
    local w = loadout({ nodes = nodeBits(1, 2, 3, 4, 5, 7, 16), ult = 1, keystone = 9 })
    own(w, 421)
    return w
  end
  local function row(w, id) return Sim.Trigger.rowOf(w, w.spec.abilityIndex[id]) end
  local function free(w, r)
    for _, f in ipairs(World.ABL_FIELDS) do w.abl[f][r] = 0 end
  end
  local BAD = "snapshot tower abilities out of range"
  eq(reason(make()), nil, "the run as it is restores")
  local w = make()
  w.header.ult = 7
  eq(reason(w), BAD, "another owned ultimate, the old one's row kept")
  w = make()
  w.header.nodes = w.header.nodes - nodeBits(5)
  w.card.picks[w.spec.nodes[w.spec.nodeIndex[5]].card] = 0
  check(row(w, 15) > 0, "Overcharge's row")
  eq(reason(w), BAD, "a node dropped, its ability kept")
  w = make()
  w.header.nodes = w.header.nodes - nodeBits(16)
  w.card.picks[w.spec.nodes[w.spec.nodeIndex[16]].card] = 0
  eq(reason(w), BAD, "the placeable's node dropped, its row kept")
  w = make()
  free(w, row(w, 5))
  eq(reason(w), BAD, "the placeable's node owned, its row gone")
  w = make()
  free(w, row(w, 10))
  eq(reason(w), BAD, "a picked card's ability gone")
  w = make()
  Sim.Abil.add(w, w.spec.abilityIndex[11], w.towerSlot, 1)
  eq(reason(w), BAD, "an ability no pick gives")
  w = make()
  w.abl.ownerId[row(w, 1)] = w.ent.id[w.towerSlot] + 1
  eq(reason(w), BAD, "a row of a past tower")
end)

test("tree: a loadout survives a restore, and a snapshot that breaks it is rejected", function()
  local w = loadout({ nodes = nodeBits(1, 7, 16), ult = 7, keep = { 2, 3 }, keystone = 2 })
  for _ = 1, 40 do
    if w.draft.open == 1 then Sim.queueInput(w, "pick", 0) end
    Sim.step(w)
  end
  local str = Sim.snapshot(w)
  local back = assert(Sim.restore(str))
  eq(Sim.snapshot(back), str, "re-snapshot")
  eq(back.header.nodes, nodeBits(1, 7, 16), "nodes")
  eq(back.header.ult, 7, "ultimate")
  eq(back.header.keep[1] * 10 + back.header.keep[2], 23, "Keep ranks")
  eq(back.cache.ultimate, w.spec.abilityIndex[7], "the run's ultimate")
  local function reason(edit, undo)
    edit()
    local _, err = Sim.restore(Sim.snapshot(w))
    undo()
    return err
  end
  local spec, h, picks = w.spec, w.header, w.card.picks
  eq(reason(function() h.nodes = nodeBits(1, 2, 7, 16) end, function() h.nodes = nodeBits(1, 7, 16) end),
    "snapshot card out of range", "a node the cards do not own")
  eq(reason(function() picks[spec.nodes[2].card] = 1 end, function() picks[spec.nodes[2].card] = 0 end),
    "snapshot card out of range", "a node card the header does not own")
  eq(reason(function() h.nodes = nodeBits(2, 7, 16) end, function() h.nodes = nodeBits(1, 7, 16) end),
    "snapshot node bought out of order", "a node out of order")
  eq(reason(function() h.nodes = 2 ^ 20 + nodeBits(1, 7, 16) end, function() h.nodes = nodeBits(1, 7, 16) end),
    "snapshot names an unknown node", "an unknown node")
  eq(reason(function() h.ult = 12 end, function() h.ult = 7 end), "snapshot ultimate out of range",
    "an ultimate not owned")
  eq(reason(function() h.keep[1] = 3 end, function() h.keep[1] = 2 end), "snapshot card out of range",
    "a Keep rank its card does not own")
  eq(reason(function() h.keep[2] = 6 end, function() h.keep[2] = 3 end), "snapshot keep out of range",
    "a Keep rank past the maximum")
  local t = w.towerSlot
  eq(reason(function() w.ent.armor[t] = 50 end, function() w.ent.armor[t] = 49 end), "snapshot armor out of range",
    "Armor the cards do not give")
  check(Sim.restore(Sim.snapshot(w)), "the run restores again")
end)

test("tree: a card a node opens is offered only once the node is owned", function()
  local spec = LEGACY_SPEC
  local gated = { [16166] = 3, [77756] = 2, [51533] = 9, [1223031] = 10, [16190] = 13 }
  local n = 0
  for c = 1, spec.cardN do
    local card = spec.cards[c]
    if card.gate > 0 then
      n = n + 1
      eq(spec.nodes[card.gate].id, gated[card.id], "card " .. card.id .. "'s node")
    end
  end
  eq(n, 5, "gated cards")
  -- Each gated card's need met: Chain Lightning and Flame Shock, or
  -- Stormstrike, leaving a spell slot free.
  local function seen(nodes, cards, ids)
    local w = loadout({ nodes = nodes, keystone = 4 })
    for _, id in ipairs(cards) do own(w, id) end
    deals(w, 1, 400, function(list)
      checkOffers(w, list, "deal")
      for _, o in ipairs(list) do
        ids[o.id] = true
        check(spec.cards[spec.cardIndex[o.id]].hidden == 0, "a tree card offered")
      end
    end)
    return ids
  end
  local closed, open = {}, {}
  local all = nodeBits(1, 2, 3, 7, 8, 9, 10, 12, 13)
  for _, cards in ipairs({ { 421, 8050 }, { 17364 } }) do
    seen(0, cards, closed)
    seen(all, cards, open)
  end
  for id in pairs(gated) do
    check(not closed[id], id .. " offered without its node")
    check(open[id], id .. " never offered with its node")
  end
end)

local RAGE = { on = D.ON_HIT, tag = D.TAG_MELEE, buff = 1, effect = D.EFF_COUNTER, a = 1, b = 1, c = 11 }
ns.Content.sets.FXRAGE = fxTrig({ 10, 11 }, { RAGE }, NOCRIT)
local LATER = { on = D.ON_CAST, ability = 1, effect = D.EFF_LATER, a = 12, b = 30, c = 5000 }
ns.Content.sets.FXLATER = fxTrig({ 1, 12 }, { LATER }, NOCRIT)

test("triggers: a trigger that names a buff fires only while the buff is up", function()
  local m = fxRun("FXRAGE")
  local s = park(m, 1, 30, 0)
  World.rebuildGrid(m)
  local function swings(n)
    local passive = 0
    for _ = 1, n do
      m.ent.hp[s] = 100000
      Sim.Buff.run(m)
      Sim.Abil.run(m)
      Sim.drainEvents(m, function(kind, a, b, x, y, v) if kind == "shot" and v == 11 then passive = passive + 1 end end)
      m.tick = m.tick + 1
    end
    return passive
  end
  eq(swings(200), 0, "no stacks without the buff")
  eq(m.ctr.value[1], 0, "an empty counter")
  check(Sim.Buff.apply(m, 1) > 0, "the buff is up")
  eq(swings(200), 2, "ten swings fill the counter twice while it lasts")
  Sim.Buff.run(m)
  check(not Sim.Buff.active(m, 1), "the buff has ended")
  local held = m.ctr.value[1]
  eq(swings(100), 0, "no stacks once it ends")
  eq(m.ctr.value[1], held, "the counter holds")
end)

test("triggers: a later firing comes its delay after the event, at its power, choosing its own target", function()
  local w = fxRun("FXLATER")
  local s = park(w, 1, 30, 0)
  local casts, later, last, dmg = {}, {}, 0, {}
  for _ = 1, 260 do
    w.ent.hp[s] = 100000
    local t = w.tick
    Sim.step(w)
    Sim.drainEvents(w, function(kind, a, b, x, y, v)
      if kind == "shot" then
        last = v
        if v == 1 then casts[#casts + 1] = t else later[#later + 1] = t end
      end
      if kind == "hit" and not dmg[last] then dmg[last] = v end
    end)
  end
  eq(table.concat(casts, " "), "0 20 40 60 80 100 120 140 160 180 200 220 240", "Lightning every 20 ticks")
  eq(table.concat(later, " "), "30 50 70 90 110 130 150 170 190 210 230 250", "each fires a bolt 30 ticks on")
  -- Half its power: 5000 of the bolt's 10000, against Lightning's 10000.
  eq(dmg[1], 200, "Lightning's hit")
  eq(dmg[12], 50, "the later bolt's hit")
end)

test("content: compile rejects trees, Keep nodes, Armor and later firings that cannot work", function()
  local function rejects(edit, msg)
    local c = deepCopy(ns.Content.legacy)
    edit(c)
    local ok, err = pcall(Sim.compile, c)
    check(not ok, msg .. ": accepted")
    eq(err, msg, "the rule that fires")
  end
  local function with(t, k, v)
    local c = deepCopy(t)
    c[k] = v
    return c
  end
  check(pcall(Sim.compile, deepCopy(ns.Content.legacy)), "the legacy set compiles")
  rejects(function(c) c.tree[2].after = { 3 } end, "a node comes after an earlier node")
  rejects(function(c) c.tree[2].after = { 2 } end, "a node comes after an earlier node")
  rejects(function(c) c.tree[2].after = { 31 } end, "content field 1 out of range")
  rejects(function(c) c.tree[2].id = 1 end, "duplicate node id")
  rejects(function(c) c.tree[2].id = 31 end, "content field id out of range")
  rejects(function(c) c.tree[2].cost = 0 end, "content field cost out of range")
  rejects(function(c) c.tree[1].ultimate = 99 end, "content names an unknown ability")
  rejects(function(c) c.tree[16].placeable = 2 end, "content field placeable out of range")
  rejects(function(c) c.tower.ultimate = 6 end, "the ultimates come from the tree")
  rejects(function(c) c.tower.placeable = nil end, "a node unlocks the tower's placeable")
  rejects(function(c) c.keep[1].ranks = 11 end, "content field ranks out of range")
  rejects(function(c) c.keep[1].cost = 0 end, "content field cost out of range")
  rejects(function(c) c.keep[2].id = 1 end, "duplicate node id")
  rejects(function(c) c.keep[1].abilities = { 1 } end, "a Keep node adds modifiers only")
  rejects(function(c) c.keep[1].triggers = { { on = D.ON_WAVE, effect = D.EFF_BUFF, a = 1 } } end,
    "a Keep node adds modifiers only")
  local function card(c, id)
    for _, t in ipairs(c.cards) do
      if t.id == id then return t end
    end
  end
  rejects(function(c) card(c, 24425).node = 17 end, "a card names an unknown node")
  rejects(function(c) card(c, 24425).node = 31 end, "content field node out of range")
  rejects(function(c) card(c, 421).node = 2 end, "a starter or kit card is never gated")
  rejects(function(c) card(c, 403).node = 2 end, "a starter or kit card is never gated")
  rejects(function(c) c.rules.pointsPerLevel = 101 end, "content field pointsPerLevel out of range")
  local ARMOR = { stat = D.M_ARMOR, value = 3 }
  rejects(function(c) c.keep[2].mods = { with(ARMOR, "tag", D.TAG_SPELL) } end, "Armor has no tag or school")
  rejects(function(c) c.keep[2].mods = { with(ARMOR, "school", D.FIRE) } end, "Armor has no tag or school")
  rejects(function(c) c.buffs[1].mods = { ARMOR } end, "Armor comes from the tower and its cards")
  rejects(function(c) c.wards[1].mods = { ARMOR } end, "Armor comes from the tower and its cards")
  local MIT = { stat = D.M_MITIGATION, value = 200 }
  rejects(function(c) c.keep[2].mods = { with(MIT, "tag", D.TAG_SPELL) } end, "mitigation has no tag or school")
  rejects(function(c) c.keep[2].mods = { with(MIT, "school", D.FIRE) } end, "mitigation has no tag or school")
  local L = { on = D.ON_CAST, ability = 8, effect = D.EFF_LATER, a = 4, b = 200, c = 10000 }
  local function later(t) return function(c) c.tree[15].triggers = { t } end end
  rejects(later(with(L, "a", 0)), "a later firing needs an ability")
  rejects(later(with(L, "a", 99)), "content names an unknown ability")
  rejects(later(with(L, "b", 0)), "a later firing needs a delay of 1 to 100000 ticks")
  rejects(later(with(L, "b", 100001)), "a later firing needs a delay of 1 to 100000 ticks")
  rejects(later(with(L, "c", 0)), "a later firing needs a power")
  rejects(later(with(L, "c", D.TRIGGER_POWER_MAX + 1)), "a later firing needs a power")
  rejects(later(with(L, "buff", 99)), "content names an unknown buff")
  rejects(later(with(L, "a", 8)), "a trigger fires a manual ability")
  rejects(later(with(L, "a", 5)), "a trigger fires a manual ability")
  rejects(later(with(L, "a", 35)), "a later firing has no target to aim at")
  rejects(later({ on = D.ON_CAST, ability = 8, effect = D.EFF_EXTRA, a = 6, b = 1, c = 10000 }),
    "a trigger fires a manual ability")
  rejects(later({ on = D.ON_CAST, ability = 8, effect = D.EFF_COUNTER, a = 1, b = 1, c = 6 }),
    "a trigger fires a manual ability")
  rejects(later({ on = D.ON_HIT_TAKEN, effect = D.EFF_ZAP, a = 2, b = 5 }), "a trigger fires a manual ability")
  rejects(later({ on = D.ON_WAVE, effect = D.EFF_EXTRA, a = 35, b = 1, c = 10000 }),
    "a wave start has no target to aim at")
  local wave = deepCopy(ns.Content.legacy)
  wave.tree[15].triggers = { { on = D.ON_WAVE, effect = D.EFF_EXTRA, a = 4, b = 1, c = 10000 } }
  check(pcall(Sim.compile, wave), "a wave start fires an area centred on its owner")
  local edge = deepCopy(ns.Content.legacy)
  edge.tree[15].triggers = { with(with(L, "b", 100000), "c", D.TRIGGER_POWER_MAX) }
  edge.keep[1].ranks, edge.tree[16].cost = 10, 100
  check(pcall(Sim.compile, edge), "the longest delay, the strongest power, ten ranks, a 100-point node")
end)

test("progress: milestones pay once per class and level; a win opens the next level", function()
  local spec = LEGACY_SPEC
  local p = Progress.load(nil)
  eq(Progress.claim(p, "LEGACY", 1, 5, false), 0, "wave 5 in progress: nothing survived yet")
  eq(Progress.claim(p, "LEGACY", 1, 6, false), 1, "wave 5 survived")
  eq(Progress.claim(p, "LEGACY", 1, 11, false), 1, "wave 10 survived, wave 5 paid already")
  eq(Progress.claim(p, "LEGACY", 1, 11, false), 0, "nothing twice")
  eq(p.classes.LEGACY.unlocked, 1, "a loss opens nothing")
  eq(p.classes.LEGACY.best, 0, "no win yet")
  eq(Progress.claim(p, "LEGACY", 1, 20, true), 2, "wave 15 and the win")
  eq(p.classes.LEGACY.unlocked, 2, "level 2 opens")
  eq(p.classes.LEGACY.best, 1, "the best win")
  eq(Progress.claim(p, "LEGACY", 1, 20, true), 0, "a second win at level 1 pays nothing")
  eq(p.classes.LEGACY.unlocked, 2, "and opens nothing more")
  eq(Progress.claim(p, "LEGACY", 2, 16, false), 3, "level 2 pays again")
  eq(Progress.claim(p, "LEGACY", 3, 1, true), 4, "a win pays every milestone")
  eq(p.classes.LEGACY.unlocked, 4, "level 4 opens")
  eq(Progress.claim(p, "LEGACY", 1, 20, true), 0, "an older level stays paid")
  eq(p.classes.LEGACY.unlocked, 4, "and opens nothing")
  eq(p.classes.LEGACY.best, 3, "the best win stays")
  local earned, spent = Progress.points(spec, p, "LEGACY")
  eq(earned, 11, "class points")
  eq(spent, 0, "none spent")
  local kEarned, kSpent, top = Progress.keepPoints(spec, p)
  eq(kEarned, 11, "as many Keep points")
  eq(kSpent, 0, "none spent")
  eq(top, 3, "the highest level with a milestone")
  eq(Progress.claim(p, "MAGE", 5, 6, false), 1, "another class")
  eq(Progress.points(spec, p, "MAGE"), 1, "has its own class points")
  eq(Progress.points(spec, p, "LEGACY"), 11, "and leaves the others'")
  kEarned, kSpent, top = Progress.keepPoints(spec, p)
  eq(kEarned, 12, "the Keep counts every class")
  eq(top, 5, "and every class's levels")
  Progress.grant(p, "LEGACY", 3)
  eq(Progress.points(spec, p, "LEGACY"), 14, "granted class points")
  eq(Progress.keepPoints(spec, p), 15, "granted Keep points")
end)

test("progress: nodes are bought in order with points; respec refunds them; a run takes what its level allows", function()
  local spec = LEGACY_SPEC
  local p = Progress.load(nil)
  eq(Progress.whyNot(spec, p, "LEGACY", 1), "points", "no points")
  Progress.grant(p, "LEGACY", 7)
  eq(Progress.whyNot(spec, p, "LEGACY", 2), "after", "node 2 comes after node 1")
  check(not Progress.buy(spec, p, "LEGACY", 2), "not bought")
  check(Progress.buy(spec, p, "LEGACY", 1), "node 1")
  eq(p.classes.LEGACY.ult, 1, "the first ultimate is the choice")
  eq(Progress.whyNot(spec, p, "LEGACY", 1), "owned", "node 1 again")
  check(Progress.buy(spec, p, "LEGACY", 7), "node 7")
  eq(p.classes.LEGACY.ult, 1, "a second ultimate leaves the choice")
  check(Progress.buy(spec, p, "LEGACY", 2), "node 2")
  check(Progress.buy(spec, p, "LEGACY", 16), "node 16")
  eq(Progress.whyNot(spec, p, "LEGACY", 3), "points", "one point left for a 2-point node")
  check(Progress.buy(spec, p, "LEGACY", 12) and not Progress.buy(spec, p, "LEGACY", 13), "the last point")
  local earned, spent = Progress.points(spec, p, "LEGACY")
  eq(spent, 7, "every point spent")
  eq(earned, 7, "of seven")
  -- Level 1 takes 4 points: the chosen ultimate's node 1, the placeable's
  -- node 16, then node 7 in tree order; 2 and 12 wait.
  local h = Progress.header(spec, p, "LEGACY", 1, 5)
  eq(h.nodes, nodeBits(1, 7, 16), "level 1's nodes")
  eq(h.ult, 1, "the chosen ultimate")
  eq(h.seed * 1000 + h.keystone, 5001, "seed and level")
  eq(h.class, "LEGACY", "class")
  check(Sim.newRun(h), "the header runs")
  eq(Progress.header(spec, p, "LEGACY", 2, 5).nodes, nodeBits(1, 2, 7, 12, 16), "level 2 takes every node")
  check(not Progress.chooseUltimate(spec, p, "LEGACY", 2), "a node with no ultimate")
  check(not Progress.chooseUltimate(spec, p, "LEGACY", 40), "an unknown node")
  check(Progress.chooseUltimate(spec, p, "LEGACY", 12), "Call of the Elements")
  h = Progress.header(spec, p, "LEGACY", 1, 5)
  eq(h.ult, 12, "the chosen ultimate goes first at level 1")
  eq(h.nodes, nodeBits(1, 12, 16), "with the placeable, then node 1")
  check(Sim.newRun(h), "that header runs")
  eq(Progress.header(spec, p, "LEGACY", 2, 5).ult, 12, "and the choice at level 2")
  Progress.respec(p, "LEGACY")
  eq(p.classes.LEGACY.nodes, 0, "respec refunds every node")
  eq(p.classes.LEGACY.ult, 0, "and the choice")
  eq(select(2, Progress.points(spec, p, "LEGACY")), 0, "nothing spent")
  check(not Progress.chooseUltimate(spec, p, "LEGACY", 12), "an ultimate no longer owned")
  -- A node whose prerequisite the level leaves out stays out, cheap or not.
  local c = deepCopy(ns.Content.legacy)
  c.tree[3].cost, c.tree[4].cost = 10, 1
  local cheap = Sim.compile(c)
  local q = Progress.load(nil)
  Progress.grant(q, "LEGACY", 20)
  for i = 1, 4 do check(Progress.buy(cheap, q, "LEGACY", i), "node " .. i) end
  eq(Progress.header(cheap, q, "LEGACY", 1, 5).nodes, nodeBits(1, 2), "node 4 waits for node 3")
  eq(Progress.header(cheap, q, "LEGACY", 4, 5).nodes, nodeBits(1, 2, 3, 4), "level 4 takes all four")
  -- A chosen ultimate the level cannot afford gives way to one it takes.
  c = deepCopy(ns.Content.legacy)
  c.tree[12].cost = 10
  local dear = Sim.compile(c)
  q = Progress.load(nil)
  Progress.grant(q, "LEGACY", 11)
  check(Progress.buy(dear, q, "LEGACY", 12) and Progress.buy(dear, q, "LEGACY", 1), "nodes 12 and 1")
  eq(q.classes.LEGACY.ult, 12, "12 is the choice")
  h = Progress.header(dear, q, "LEGACY", 1, 5)
  eq(h.nodes * 100 + h.ult, nodeBits(1) * 100 + 1, "level 1 takes node 1 and its ultimate")
  h = Progress.header(dear, q, "LEGACY", 3, 5)
  eq(h.nodes * 100 + h.ult, nodeBits(1, 12) * 100 + 12, "level 3 takes the choice")
  -- A taken node brings the chain it follows: with no choice, the
  -- placeable comes first with node 1 before it, so node 2 waits.
  q = Progress.load(nil)
  Progress.grant(q, "LEGACY", 6)
  for _, i in ipairs({ 1, 2, 7, 16 }) do check(Progress.buy(spec, q, "LEGACY", i), "node " .. i) end
  q.classes.LEGACY.ult = 0
  h = Progress.header(spec, q, "LEGACY", 1, 5)
  eq(h.nodes * 100 + h.ult, nodeBits(1, 7, 16) * 100 + 1, "the placeable's chain first, then node 7")
end)

test("progress: a claim during the draft after a wave counts that wave survived", function()
  local w = Sim.newRun({ seed = 9, keystone = 1, class = "LEGACY" })
  eq(Progress.waveOf(w), 0, "the starter draft: wave 0")
  check(Sim.queueInput(w, "pick", 1), "starter")
  local guard = 0
  while not (w.draft.open == 1 and w.draft.n == 5) and w.status == "running" and guard < 20000 do
    if w.draft.open == 1 then check(Sim.queueInput(w, "pick", 1), "pick") end
    Sim.step(w)
    guard = guard + 1
  end
  eq(w.draft.n * 100 + w.wave, 505, "the draft after wave 5, wave 5 in progress")
  eq(Progress.waveOf(w), 6, "counts as wave 6")
  local p = Progress.load(nil)
  eq(Progress.claim(p, "LEGACY", 1, Progress.waveOf(w), false), 1, "pays the wave-5 milestone")
  check(Sim.queueInput(w, "pick", 1), "pick")
  Sim.step(w)
  eq(w.draft.open * 100 + Progress.waveOf(w), 6, "after the pick, wave 6 in progress")
end)

test("progress: the Keep spends every class's points within a cap set by the levels reached", function()
  local spec = LEGACY_SPEC
  local p = Progress.load(nil)
  eq(Progress.whyNotKeep(spec, p, 1), "points", "no points")
  Progress.claim(p, "LEGACY", 1, 20, true)
  Progress.claim(p, "MAGE", 1, 6, false)
  for r = 1, 5 do check(Progress.buyKeep(spec, p, 1), "health rank " .. r) end
  eq(Progress.whyNotKeep(spec, p, 1), "max", "five ranks at most")
  eq(Progress.whyNotKeep(spec, p, 2), "points", "five points spent")
  check(not Progress.buyKeep(spec, p, 2), "not bought")
  local h = Progress.header(spec, p, "LEGACY", 1, 5)
  eq(h.keep[1], 4, "level 1 takes 4 ranks")
  eq(h.keep[2], 0, "and none of Armor")
  eq(Progress.header(spec, p, "LEGACY", 2, 5).keep[1], 5, "level 2 takes all five")
  Progress.claim(p, "MAGE", 2, 6, false)
  eq(Progress.header(spec, p, "LEGACY", 1, 5).keep[1], 5, "a milestone at level 2 raises the cap at level 1")
  check(Progress.buyKeep(spec, p, 2), "an Armor rank with the new point")
  eq(Progress.header(spec, p, "LEGACY", 1, 5).keep[2], 1, "taken")
  check(Sim.newRun(Progress.header(spec, p, "LEGACY", 1, 5)), "the header runs")
  Progress.respecKeep(p)
  h = Progress.header(spec, p, "LEGACY", 1, 5)
  eq(h.keep[1] + h.keep[2], 0, "respec refunds every rank")
  eq(Progress.keepPoints(spec, p) - select(2, Progress.keepPoints(spec, p)), 6, "every point back")
end)

test("progress: a damaged or foreign profile loads whole and still makes a valid header", function()
  local spec = LEGACY_SPEC
  local p = Progress.load({
    classes = {
      LEGACY = { unlocked = -3, best = "x", claimed = { [1] = 99, [2] = 3, [0] = 1, x = 1 },
        nodes = 1.5, ult = 31, bonus = -1 },
      MAGE = 5, [3] = {},
    },
    keep = { ranks = { 2, 11, [40] = 1, y = 1 }, bonus = 0.5 },
  })
  local c = p.classes.LEGACY
  eq(c.unlocked, 1, "unlocked")
  eq(c.best, 0, "best")
  eq(c.nodes, 0, "nodes")
  eq(c.ult, 0, "ultimate")
  eq(c.bonus, 0, "bonus")
  eq(c.claimed[2], 3, "a sound milestone kept")
  check(c.claimed[1] == nil and c.claimed[0] == nil and c.claimed.x == nil, "bad milestones dropped")
  check(p.classes.MAGE == nil and p.classes[3] == nil, "bad classes dropped")
  eq(p.keep.ranks[1], 2, "a sound rank kept")
  check(p.keep.ranks[2] == nil and p.keep.ranks[40] == nil and p.keep.ranks.y == nil, "bad ranks dropped")
  eq(p.keep.bonus, 0, "Keep bonus")
  local fresh = Progress.load("garbage")
  check(type(fresh.classes) == "table" and type(fresh.keep.ranks) == "table", "a fresh profile")
  eq(next(Progress.load({ classes = { [{}] = {} } }).classes), nil, "a key that cannot be sorted")
  -- Nodes from other content, or bought out of order: the header skips them.
  local q = Progress.load({ classes = { LEGACY = { nodes = nodeBits(2, 20, 30), ult = 7 } } })
  local h = Progress.header(spec, q, "LEGACY", 1, 9)
  eq(h.nodes, 0, "no node kept")
  eq(h.ult, 0, "no ultimate")
  check(Sim.newRun(h), "the header runs")
  -- Any profile's header fits the content.
  local r = 12345
  local function rand(n)
    r = (r * 16807) % 2147483647
    return r % n
  end
  for _ = 1, 300 do
    local pr = Progress.load({
      classes = { LEGACY = { nodes = rand(65536), ult = rand(17), claimed = { [1 + rand(5)] = rand(16) } } },
      keep = { ranks = { rand(6), rand(6) } },
    })
    local level = 1 + rand(6)
    local hh = Progress.header(spec, pr, "LEGACY", level, 1 + rand(1000))
    eq(Sim.checkLoadout(spec, hh), nil, "header from nodes " .. pr.classes.LEGACY.nodes .. " at level " .. level)
  end
end)

-- A review before the first release found that one damaged key emptied
-- every class, every milestone of a class or every Keep rank, and that a
-- damaged unlocked level put the class back at keystone 1.
test("progress: one damaged key costs its own entry alone, a damaged unlocked level comes back from the best win, and the load returns what it dropped", function()
  local spec = LEGACY_SPEC
  -- Two classes' wins and three Keep ranks, as play saves them.
  local function saved()
    local p = Progress.load(nil)
    for level = 1, 8 do Progress.claim(p, "MAGE", level, 20, true) end
    Progress.claim(p, "LEGACY", 1, 20, true)
    check(Progress.buyKeep(spec, p, 1) and Progress.buyKeep(spec, p, 1) and Progress.buyKeep(spec, p, 2), "Keep ranks")
    return p
  end
  eq(saved().classes.MAGE.unlocked, 9, "eight wins open keystone 9")
  -- { what, the damage, the loss beside it (none: a sound profile), what the load returns as dropped }
  local cases = {
    { "nothing damaged", function() end, function() end, nil },
    { "a class under a key that is no name",
      function(p) p.classes[true], p.classes.LEGACY = 5, nil end,
      function(p) p.classes.LEGACY = nil end,
      { classes = { [true] = 5 } } },
    { "a milestone under a fractional key",
      function(p) p.classes.MAGE.claimed[5.5], p.classes.MAGE.claimed[5] = 15, nil end,
      function(p) p.classes.MAGE.claimed[5] = nil end,
      { classes = { MAGE = { claimed = { [5.5] = 15 } } } } },
    { "a Keep rank under a fractional key",
      function(p) p.keep.ranks[1.5], p.keep.ranks[1] = 2, nil end,
      function(p) p.keep.ranks[1] = nil end,
      { keep = { ranks = { [1.5] = 2 } } } },
    { "a class that is no table",
      function(p) p.classes.LEGACY = "x" end,
      function(p) p.classes.LEGACY = nil end,
      { classes = { LEGACY = "x" } } },
    { "an unlocked level that is no number",
      function(p) p.classes.MAGE.unlocked = "9x" end, function() end,
      { classes = { MAGE = { unlocked = "9x" } } } },
    { "an unlocked level that is missing",
      function(p) p.classes.MAGE.unlocked = nil end, function() end, nil },
    { "an unlocked level damaged after a win at the last keystone",
      function(p) p.classes.MAGE.best, p.classes.MAGE.unlocked = 1000, 0 end,
      function(p) p.classes.MAGE.best, p.classes.MAGE.unlocked = 1000, 1000 end,
      { classes = { MAGE = { unlocked = 0 } } } },
    { "damage in two places",
      function(p) p.classes.MAGE.nodes, p.keep.bonus = 1.5, -1 end, function() end,
      { classes = { MAGE = { nodes = 1.5 } }, keep = { bonus = -1 } } },
    { "a Keep that is no table",
      function(p) p.keep = "x" end, function(p) p.keep = { ranks = {}, bonus = 0 } end, { keep = "x" } },
  }
  for i = 1, #cases do
    local case = cases[i]
    local p, expected = saved(), saved()
    case[2](p)
    case[3](expected)
    local loaded, dropped = Progress.load(p)
    eq(fp(loaded), fp(expected), case[1] .. ": the rest of the profile")
    eq(fp(dropped), fp(case[4]), case[1] .. ": what was dropped")
  end
  eq(select(2, Progress.load("garbage")), "garbage", "a profile that is no table is dropped whole")
end)

test("progress: Keep ranks follow their node's id; a repair fits a profile to its points and content", function()
  local spec = LEGACY_SPEC
  -- Ranks stay on their node when the content moves it or adds one before.
  local p = Progress.load(nil)
  Progress.grant(p, "LEGACY", 10)
  check(Progress.buyKeep(spec, p, 2), "a rank of the second node")
  eq(p.keep.ranks[spec.keep[2].id], 1, "saved under its id")
  local moved = deepCopy(ns.Content.legacy)
  moved.keep = { moved.keep[2], { id = 9, ranks = 5, cost = 1, icon = 135987, mods = { { stat = D.M_ARMOR, value = 1 } } },
    moved.keep[1] }
  local ms = Sim.compile(moved)
  eq(Progress.keepRank(ms, p, 1), 1, "the node moved first keeps its rank")
  eq(Progress.keepRank(ms, p, 2), 0, "a new node starts at 0")
  eq(Progress.keepRank(ms, p, 3), 0, "the other node stays at 0")
  local h = Progress.header(ms, p, "LEGACY", 1, 1)
  eq(h.keep[1] .. " " .. h.keep[2] .. " " .. h.keep[3], "1 0 0", "the header follows")
  check(Progress.buyKeep(ms, p, 3), "a rank bought on the moved content")
  eq(p.keep.ranks[spec.keep[1].id], 1, "lands on its node's id")

  -- A profile edited past its points, with a bit and a Keep node the
  -- content lacks and a rank past its maximum.
  local q = Progress.load({
    classes = { LEGACY = { nodes = ALL_NODES + 2 ^ 20, ult = 7, bonus = 3 } },
    keep = { ranks = { [1] = 7, [2] = 5, [9] = 2 }, bonus = 2 },
  })
  check(Progress.repair(spec, q, "LEGACY"), "the repair changes it")
  local c = q.classes.LEGACY
  local earned, spent = Progress.points(spec, q, "LEGACY")
  eq(earned .. " " .. spent, "3 3", "it spends what it earned")
  eq(c.nodes, nodeBits(1, 2), "the first nodes in tree order stay")
  eq(c.ult, 1, "the ultimate falls back to the first owned one")
  local kEarned, kSpent = Progress.keepPoints(spec, q)
  eq(kEarned .. " " .. kSpent, "2 2", "the Keep spends what it earned")
  eq(q.keep.ranks[1] .. " " .. q.keep.ranks[2], "2 0", "the last ranks go first, past the maximum first")
  eq(q.keep.ranks[9], nil, "an unknown Keep node goes")
  check(not Progress.repair(spec, q, "LEGACY"), "a sound profile stays as it is")
  eq(Sim.checkLoadout(spec, Progress.header(spec, q, "LEGACY", 9, 1)), nil, "its header fits")
  -- With points to spare, a rank past its maximum still goes down to it,
  -- and an ultimate on a node without one moves to an owned ultimate.
  local rich = Progress.load({
    classes = { LEGACY = { nodes = nodeBits(1, 2, 7), ult = 2, bonus = 50 } },
    keep = { ranks = { [1] = 7 }, bonus = 50 },
  })
  check(Progress.repair(spec, rich, "LEGACY"), "repaired")
  eq(rich.keep.ranks[1], 5, "five ranks of five")
  eq(rich.classes.LEGACY.nodes .. " " .. rich.classes.LEGACY.ult, nodeBits(1, 2, 7) .. " 1", "the nodes stay")
  local onlyUlt = Progress.load({ classes = { LEGACY = { nodes = nodeBits(1, 7), ult = 2, bonus = 50 } } })
  check(Progress.repair(spec, onlyUlt, "LEGACY"), "an ultimate alone counts as a change")
  -- Nodes owned without one they come after go, down the chain.
  local orphan = Progress.load({ classes = { LEGACY = { nodes = nodeBits(1, 3, 4, 16), ult = 1, bonus = 50 } } })
  check(Progress.repair(spec, orphan, "LEGACY"), "repaired")
  eq(orphan.classes.LEGACY.nodes, nodeBits(1, 16), "3 lacks 2, 4 lacks 3; 16 comes after 1")
  local lone = Progress.load({ classes = { LEGACY = { nodes = nodeBits(16), bonus = 50 } } })
  check(Progress.repair(spec, lone, "LEGACY"), "repaired")
  eq(lone.classes.LEGACY.nodes, 0, "16 with none of 1, 7, 12")
  -- An ultimate whose node is gone, with no other: none.
  local u = Progress.load({ classes = { LEGACY = { nodes = nodeBits(2), ult = 1, bonus = 0 } } })
  check(Progress.repair(spec, u, "LEGACY"), "repaired")
  eq(u.classes.LEGACY.nodes .. " " .. u.classes.LEGACY.ult, "0 0", "nothing owned, no ultimate")
end)

test("phases: control lands on the target's next phase, whichever step applies it", function()
  -- Before any enemy phase (as from a damage-over-time trigger).
  local w = fxRun("FXBOLT")
  local s = World.spawnEnemy(w, 1, 0)
  Sim.Effect.applyControl(w, s, 0, 0, 0, 1, 0)
  eq(w.ent.stunUntil[s], w.tick + 1, "a 1-tick stun holds this tick's phase")
  local d0 = w.ent.dist[s]
  act(w, 1)
  eq(w.ent.dist[s], d0, "held")
  act(w, 1)
  eq(w.ent.dist[s], d0 - 160, "then it moves")

  -- A zap from an earlier enemy's hit, on an enemy that has not acted yet.
  local z = fxRun("FXZAPSTUN")
  local a = park(z, 1, 10, 0)
  local b = park(z, 1, -10, 0)
  local t0, hp = z.tick, z.ent.hp[z.towerSlot]
  act(z, 1)
  eq(z.ent.stunUntil[a], t0 + 2, "the attacker had acted: its next phase is held")
  eq(z.ent.stunUntil[b], t0 + 1, "the later enemy loses this phase only")
  eq(z.ent.hp[z.towerSlot], hp - 6, "only the first enemy attacked")
  act(z, 1)
  eq(z.ent.hp[z.towerSlot], hp - 12, "the later one attacks on its next phase")

  -- A query in the enemy phase sees the enemies that moved before it.
  local g = fxRun("FXZAPGRID")
  park(g, 1, 10, 0)
  local runner = tough(g, World.spawnEnemy(g, 1, 0))
  g.ent.dist[runner], g.ent.x[runner], g.ent.y[runner] = 3200, 3200, 0
  park(g, 1, -10, 0)
  local onRunner = 0
  for _, h in ipairs(hitsOf(g, function() act(g, 1) end)) do
    if h.tgt == idOf(g, runner) then onRunner = onRunner + 1 end
  end
  eq(onRunner, 1, "the second zap hits the runner that walked into it")
end)

test("bosses: an ultimate's boost reaches damage over time, crits and the elite bonus in part", function()
  local function dotOf(w, s)
    for k = (s - 1) * World.STATUS_SLOTS + 1, s * World.STATUS_SLOTS do
      if w.st.spec[k] == 1 then return w.st.value[k] end
    end
    return 0
  end
  local w = fxRun("FXDOTBOSS")
  local boss = tough(w, park(w, 4, -30, 0))
  local foe = tough(w, park(w, 1, 30, 0))
  Sim.Buff.apply(w, 1)
  Sim.Abil.fireAt(w, abilityRow(w, 3), foe, D.BP, 0, 0)
  Sim.Abil.fireAt(w, abilityRow(w, 3), boss, D.BP, 0, 0)
  eq(dotOf(w, foe), 30, "Flame Shock under +100% damage: 15 x 2 a tick")
  eq(dotOf(w, boss), 18, "a boss gets a quarter of the bonus: 15 + 3")

  local f = fxRun("FXDOTBOSS")
  local fb = tough(f, park(f, 4, -30, 0))
  local fs = tough(f, park(f, 1, 30, 0))
  fireOnce(f, 36)
  eq(dotOf(f, fs), 15, "a screen-wide Flame Shock")
  eq(dotOf(f, fb), 3, "deals 25% to a boss")

  local c = fxRun("FXDOTBOSS")
  local cs = tough(c, park(c, 1, 30, 0))
  Sim.Buff.apply(c, 5)
  local ctx = Sim.Effect.prepare(c, abilityRow(c, 1), D.BP)
  eq(ctx.crit, 10000, "a certain crit")
  eq(ctx.bossCrit, 2500, "a quarter of it against a boss")
  eq(ctx.bossCritMult, 16250, "crit damage: 1.5 plus a quarter of 0.5")
  eq(ctx.bossVsElite, 2500, "elite bonus: a quarter of 100%")
  local _, hits = fireOnce(c, 1)
  eq(hits[1].tgt, idOf(c, cs), "the bolt")
  eq(hits[1].amount, 200, "crits for x2 on others")
end)

test("limits: self resets, wide fields, counters without a target", function()
  local r = fxRun("FXSELFRESET")
  tough(r, park(r, 1, 30, 0))
  World.rebuildGrid(r)
  local shots = 0
  for _ = 1, 10 do
    Sim.Abil.run(r)
    Sim.drainEvents(r, function(kind, a, b, x, y, v) if kind == "shot" and v == 1 then shots = shots + 1 end end)
    r.tick = r.tick + 1
  end
  eq(shots, 10, "a bolt whose own hit resets it is ready every tick")

  local q = fxRun("FXFIELDCOUNT")
  for i = 1, 300 do World.spawnEnemy(q, 1, i % 256) end
  fireOnce(q, 8)
  eq(q.ctr.value[3], 300, "every hit of a field over 300 enemies counts")

  local m = fxRun("FXMAEL")
  local last = park(m, 1, 30, 0)
  m.ent.hp[last] = 1
  m.ctr.value[1] = 4
  fireOnce(m, 10)
  check(not m.ent.alive[last], "the swing kills the last enemy")
  eq(m.ctr.value[1], 5, "a full counter stays full when its bolt has no target")
  tough(m, park(m, 1, 30, 0))
  fireOnce(m, 10)
  eq(m.ctr.value[1], 0, "and fires on the next gain")
end)

test("owners: rows, delays, casts and taunts follow their live source", function()
  -- A dead totem's rows stop at once, before compaction frees them.
  local w = fxRun("FXTOTEM")
  local a20 = w.spec.abilityIndex[20]
  local sear = w.elem.slot[D.FIRE_ELEM]
  local r = ownedRow(w, 20, sear)
  eq(Sim.Trigger.rowOf(w, a20), r, "the Searing totem's row")
  local foe = tough(w, park(w, 1, 20, 0))
  check(Sim.Effect.damage(w, foe, sear, 100000000, 0), "the totem dies")
  eq(Sim.Trigger.rowOf(w, a20), 0, "its row has no live owner")
  check(not Sim.Abil.fireAt(w, r, 0, D.BP, 0, 0), "and does not fire")

  -- A delay goes with its row, so a recycled row never fires it.
  local d = fxRun("FXTOTEM")
  stepTo(d, 3)
  local s = d.elem.slot[D.FIRE_ELEM]
  local tr = abilityRow(d, 1)
  Sim.Trigger.delay(d, d.tick + 50, ownedRow(d, 20, s), 0, 5000, 1)
  Sim.Trigger.delay(d, d.tick + 50, tr, 0, 5000, 1)
  d.ent.lifeEnd[s] = d.tick
  Sim.step(d)
  check(not d.ent.alive[s], "the totem expired")
  eq(d.delay.n, 1, "its delay went with its row")
  eq(d.delay.row[1], tr, "the tower's stays")

  -- A bolt whose target is out of reach when it resolves fizzles.
  local c = fxRun("FXCAST")
  stepTo(c, 1)
  local far, near = park(c, 5, 80, 0), park(c, 5, 0, 30)
  c.ent.castEnd[far], c.ent.castEnd[near] = c.tick, c.tick
  local hp = c.ent.hp[c.towerSlot]
  local how = {}
  Sim.drainEvents(c, function() end)
  act(c, 1)
  Sim.drainEvents(c, function(k, a)
    if k == "castStop" or k == "cast" then how[a] = k end
  end)
  eq(how[idOf(c, far)], "castStop", "the far bolt fizzles")
  eq(how[idOf(c, near)], "cast", "the near one lands")
  eq(c.ent.hp[c.towerSlot], hp - 200, "one bolt's damage")

  -- A taunt holds its ticks from the target's next phase.
  local t = fxRun("FXPLACE")
  Sim.queueInput(t, "place", 40 * 256, 0)
  Sim.step(t)
  local ward = alliesOf(t, D.ROLE_WARD)[1]
  local e1, e2 = park(t, 1, 60, 0), park(t, 1, -60, 0)
  t.cache.acted[e2] = t.tick + 1
  Sim.Effect.applyTaunt(t, e1, ward, 3)
  Sim.Effect.applyTaunt(t, e2, ward, 3)
  eq(t.ent.tgtEnd[e1], t.tick + 3, "before its phase: this phase and two more")
  eq(t.ent.tgtEnd[e2], t.tick + 4, "after its phase: the next three")

  -- Any 32-bit point clamps to the placeable's range.
  local p = fxRun("FXPLACE")
  Sim.queueInput(p, "place", 2147483647, -2147483647)
  Sim.step(p)
  local pw = alliesOf(p, D.ROLE_WARD)[1]
  check(pw ~= nil, "dropped")
  check(distance(p, pw, p.towerSlot) <= 80 * 256, "within range")
  check(p.ent.x[pw] > 0 and p.ent.y[pw] < 0, "toward the point")
end)

test("ultimates: a totem burst reads its radius, power and cap", function()
  -- Returns the hits per enemy of one burst at power, enemies at x = spots.
  local function burst(set, power, spots)
    local w = fxRun(set)
    local foes = {}
    for i, x in ipairs(spots) do foes[i] = tough(w, park(w, 1, x, 0)) end
    afterEnemies(w)
    World.rebuildGrid(w)
    local r = abilityRow(w, 33)
    Sim.drainEvents(w, function() end)
    Sim.Abil.fireAt(w, r, 0, power, 0, 0)
    local count, amount, radius = {}, {}, nil
    for i = 1, #foes do count[i] = 0 end
    Sim.drainEvents(w, function(k, a, b, x, y, v)
      if k == "area" then radius = v end
      if k == "hit" then
        for i, f in ipairs(foes) do
          if b == idOf(w, f) then count[i], amount[i] = count[i] + 1, math.floor(v / 2) end
        end
      end
    end)
    return count, amount, radius
  end
  local n, full, radius = burst("FXBURST", D.BP, { 10, 40 })
  eq(n[1], 4, "one hit from each totem in reach")
  eq(n[2], 0, "out of the 25 radius")
  eq(radius, 25 * 256, "the burst radius")
  n, _, radius = burst("FXBURSTWIDE", D.BP, { 10, 40 })
  eq(n[2], 4, "a radius modifier reaches 50")
  eq(radius, 50 * 256, "and shows it")
  local _, half = burst("FXBURST", 5000, { 10 })
  check(half[1] < full[1] and math.abs(2 * half[1] - full[1]) <= 1, "half power, half damage")
  n = burst("FXBURSTONE", D.BP, { 10, 20 })
  eq(n[1], 4, "a cap of one keeps the nearest")
  eq(n[2], 0, "and no other")
end)

test("snapshot: states step cannot run on are rejected", function()
  local function reason(w)
    local _, err = Sim.restore(Sim.snapshot(w))
    return err
  end
  local v = fxRun("FXTRIG")
  local t = v.towerSlot
  v.ent.castEnd[t] = 5
  eq(reason(v), "snapshot cast out of range", "a casting tower")
  v.ent.castEnd[t] = 0

  local d = v.delay
  d.n, d.row[1], d.at[1], d.tgt[1], d.tgtId[1], d.power[1], d.depth[1] = 1, 1, 5, t, idOf(v, t), 5000, 1
  eq(reason(v), "snapshot delayed target out of range", "a delay aimed at the tower")
  d.tgt[1], d.tgtId[1] = 0, 0
  d.power[1] = 0
  eq(reason(v), "snapshot delayed power out of range", "a delay with no power")
  d.power[1] = D.TRIGGER_POWER_MAX + 1
  eq(reason(v), "snapshot delayed power out of range", "a delay with too much power")
  d.power[1] = 5000
  check(reason(v) == nil, "a sound delay restores")
  d.n, d.row[1], d.at[1], d.power[1], d.depth[1] = 0, 0, 0, 0, 0

  local h = Rng.find(v, Rng.PROC, 0)
  v.rng.purpose[h] = Rng.PURPOSES
  eq(reason(v), "snapshot stream missing", "no PROC stream")
  v.rng.purpose[h] = Rng.PROC

  local e1, e2 = park(v, 1, 10, 0), park(v, 1, 20, 0)
  v.ent.tgtSlot[e1], v.ent.tgtId[e1] = e2, idOf(v, e2)
  eq(reason(v), "snapshot target out of range", "an enemy taunted by an enemy")
  v.ent.tgtSlot[e1], v.ent.tgtId[e1] = t, idOf(v, t)
  eq(reason(v), "snapshot target out of range", "an enemy taunted by the tower")
  v.ent.tgtSlot[e1], v.ent.tgtId[e1] = 0, 0
  check(reason(v) == nil, "the world restores again")

  local p = fxRun("FXPET")
  park(p, 1, 40, 0)
  Sim.step(p)
  Sim.step(p)
  local wolf = alliesOf(p, D.ROLE_PET)[1]
  p.ent.tgtSlot[wolf], p.ent.tgtId[wolf] = p.towerSlot, idOf(p, p.towerSlot)
  eq(reason(p), "snapshot target out of range", "a pet chasing the tower")
  p.ent.tgtSlot[wolf], p.ent.tgtId[wolf] = 0, 0
  check(reason(p) == nil, "the pet world restores")

  -- One field at a time, put back after each check.
  local function bad(w, arr, s, v, msg, what)
    local keep = arr[s]
    arr[s] = v
    eq(reason(w), msg, what)
    arr[s] = keep
  end
  local pe = p.ent
  bad(p, pe.elem, wolf, D.FIRE_ELEM, "snapshot pet out of range", "a pet with an element")
  bad(p, pe.role, wolf, D.ROLE_ENEMY, "snapshot team out of range", "an ally with the enemy role")
  bad(p, pe.lifeEnd, wolf, -1, "snapshot life out of range", "a negative life")
  bad(p, pe.radius, wolf, 0, "snapshot position out of range", "no radius")
  bad(p, pe.speed, wolf, -1, "snapshot position out of range", "a negative speed")
  bad(p, pe.x, wolf, World.REACH + 1, "snapshot position out of range", "out of the arena")
  bad(v, v.ent.role, e1, D.ROLE_WARD, "snapshot enemy out of range", "an enemy with a ward role")
  bad(v, v.abl.state, abilityRow(v, 1), World.ABL_SPENT, "snapshot ability state out of range",
    "a spent row that is not the ultimate")
  local q = v.queue
  q.n, q.kind[1], q.mask[1] = 1, 2, 3
  bad(v, q.a, 1, World.INPUT_LIMIT, "snapshot input out of range", "an input past 32 bits")
  bad(v, q.kind, 1, Sim.Step.INPUT_KINDS + 1, "snapshot input out of range", "an unknown input")
  check(reason(v) == nil, "a sound input restores")
  q.n, q.kind[1], q.mask[1] = 0, 0, 0

  local w = fxRun("FXTOTEM")
  local fire = D.FIRE_ELEM
  bad(w, w.elem.spec, fire, w.spec.wardIndex[102], "snapshot totem slot out of range", "an Earth totem as Fire")
  bad(w, w.elem.rank, fire, 5, "snapshot totem rank out of range", "rank 5")
  bad(w, w.elem.slot, fire, w.towerSlot, "snapshot totem out of range", "the tower as a totem")
  check(reason(w) == nil, "the totem world restores")

  local c = fxRun("FXCARDS")
  bad(c, c.draft.card, 1, 0, "snapshot offer out of range", "an offer of no card")
  bad(c, c.draft.rank, 1, 1, "snapshot offer out of range", "a Rank card to rank 1")
  c.draft.open = 2
  eq(reason(c), "snapshot draft out of range", "a draft neither open nor closed")
  c.draft.open = 1
  bad(c, c.draft, "offerN", 0, "snapshot draft out of range", "an open draft with no offer")
  bad(c, c.draft.card, 1, c.spec.cardIndex[CARD.FS], "snapshot offer out of range", "a starter draft's non-starter")
  bad(c, c.draft.card, 2, c.draft.card[1], "snapshot offer out of range", "one card offered twice")
  local cq = c.queue
  cq.n, cq.kind[1], cq.mask[1] = 1, 2, 3
  eq(reason(c), "snapshot input out of range", "a placement waiting on a draft")
  cq.n, cq.kind[1], cq.mask[1] = 0, 0, 0
  Sim.queueInput(c, "pick", 3)
  Sim.step(c)
  cq.n, cq.kind[1], cq.mask[1] = 1, 4, 1
  eq(reason(c), "snapshot input out of range", "a pick with no draft")
  cq.n, cq.kind[1], cq.mask[1] = 0, 0, 0
  local d = c.draft
  d.open, d.n, d.offerN, d.card[1], d.rank[1] = 1, 1, 1, c.spec.cardIndex[CARD.EB], 2
  eq(reason(c), "snapshot offer out of range", "the Rank card of a totem not owned")
  d.card[1], d.rank[1] = c.spec.cardIndex[CARD.SEAR], 3
  eq(reason(c), "snapshot offer out of range", "a Rank card that skips a rank")
  d.rank[1] = 2
  check(reason(c) == nil, "the owned totem's next rank")
  c.card.picks[c.spec.cardIndex[CARD.FENGUS]] = 5
  d.card[1], d.rank[1] = c.spec.cardIndex[CARD.FENGUS], 0
  eq(reason(c), "snapshot offer out of range", "a stat card at its pick limit")
  c.card.picks[c.spec.cardIndex[CARD.FENGUS]] = 0
  d.offerN, d.card[1], d.rank[1] = 0, 0, 0
  check(reason(c) == nil, "a draft of only Skip")
  d.open, d.n = 0, 0
  local sear = c.spec.cardIndex[CARD.SEAR]
  bad(c, c.card.picks, sear, 2, "snapshot card out of range", "a spell picked twice")
  local fire = D.FIRE_ELEM
  local slot, id = c.elem.slot[fire], c.elem.id[fire]
  c.elem.slot[fire], c.elem.id[fire] = 0, 0
  bad(c, c.elem.spec, fire, 0, "snapshot card out of range", "an owned totem not in its slot")
  bad(c, c.elem.spec, fire, c.spec.wardIndex[106], "snapshot totem slot out of range", "a totem no owned card names")
  c.elem.slot[fire], c.elem.id[fire] = slot, id
  local lo = c.spec.cardIndex[CARD.LO]
  bad(c, c.card.picks, lo, 4, "snapshot card out of range", "a talent past its pick limit")
  bad(c, c.draft, "n", 8, "snapshot draft out of range", "a draft after the last wave")
  check(reason(c) == nil, "the card world restores")
end)

test("allies: a heavier run replays the same events after any restore", function()
  -- Per tick, the events as one string.
  local function record(w, out)
    local parts, n = {}, 0
    Sim.drainEvents(w, function(k, a, b, x, y, v)
      n = n + 1
      parts[n] = k .. " " .. a .. " " .. b .. " " .. x .. " " .. y .. " " .. v
    end)
    out[w.tick] = table.concat(parts, ";")
  end
  -- The inputs, plus the Earth totem killed every 600 ticks: the tower
  -- clears the field before taunted enemies wear it down.
  local function step(w, cursor)
    cursor = feed(w, ALLY_INPUTS, cursor)
    local e = w.elem.slot[D.EARTH]
    if w.tick % 600 == 500 and e > 0 and w.ent.alive[e] then
      Sim.Effect.damage(w, w.towerSlot, e, 100000000, 0)
    end
    Sim.step(w)
    return cursor
  end
  local events, snaps = {}, {}
  local cover = { delay = false, death = false, cap = false }
  local w = fxRun("FXALLY2", 6)
  local cursor = cursorFor(ALLY_INPUTS, 0)
  while w.status == "running" and w.tick < RUN_LIMIT do
    if w.tick % 97 == 40 then snaps[w.tick] = Sim.snapshot(w) end
    for i = 1, w.delay.n do
      if w.abl.owner[w.delay.row[i]] ~= w.towerSlot then cover.delay = true end
    end
    if #alliesOf(w, D.ROLE_PET) == 3 then cover.cap = true end
    cursor = step(w, cursor)
    record(w, events)
    if events[w.tick]:find("death %d+ 21 ") then cover.death = true end
  end
  for k, v in pairs(cover) do check(v, "the run covers " .. k) end
  local restores = 0
  for t, str in pairs(snaps) do
    local back = assert(Sim.restore(str))
    local c = cursorFor(ALLY_INPUTS, back.tick)
    local got = {}
    while back.status == "running" and back.tick < t + 150 do
      c = step(back, c)
      record(back, got)
      eq(got[back.tick], events[back.tick], "events restored at " .. t .. ", tick " .. back.tick)
    end
    restores = restores + 1
  end
  check(restores >= 20, "restores: " .. restores)
end)

---------------------------------------------------------------------------
-- Allocation and budget

-- The fixture and CROWD with a tower that does not fall.
for name, c in pairs({ TOUGH = ns.Content.fixture, CROWDTOUGH = ns.Content.sets.CROWD }) do
  local t = deepCopy(c)
  t.tower.hp = 1000000000
  ns.Content.sets[name] = t
end

local function crowdedWorld(n, class)
  local w = Sim.newRun({ seed = 500, keystone = 1, class = class or "TOUGH" })
  for i = 1, n - 1 do World.spawnEnemy(w, (i % 3) + 1, (i * 53) % 256) end
  return w
end


test("step() allocates no memory", function()
  local w = crowdedWorld(500)
  for _ = 1, 20 do Sim.step(w) end
  local kb = allocatedKB(function() for _ = 1, 1500 do Sim.step(w) end end)
  eq(w.status, "running", "still running")
  check(kb == 0, ("step allocated %.3f KB over 1500 ticks"):format(kb))
  local g = Sim.newRun(header())
  kb = allocatedKB(function() while g.status == "running" do Sim.step(g) end end)
  check(kb == 0, ("a full fixture run allocated %.3f KB"):format(kb))
  local r = assert(Sim.restore(Sim.snapshot(crowdedWorld(400))))
  Sim.queueInput(r, "test", 1, 2)
  kb = allocatedKB(function() Sim.step(r) end)
  check(kb == 0, ("the first step after a restore allocated %.3f KB"):format(kb))
  kb = allocatedKB(function() for _ = 1, 1500 do Sim.step(r) end end)
  check(kb == 0, ("a restored world allocated %.3f KB over 1500 ticks"):format(kb))
end)

test("step() allocates no memory with every effect primitive", function()
  local busy = fxRun("FXALL", 6)
  while busy.tick < 700 do Sim.step(busy) end
  local kb = allocatedKB(function()
    for _ = 1, 400 do if busy.status == "running" then Sim.step(busy) end end
  end)
  check(kb == 0, ("step allocated %.3f KB with every primitive"):format(kb))
end)

test("step() allocates no memory with every trigger", function()
  local busy = fxRun("FXTRIG", 6)
  while busy.tick < 900 do Sim.step(busy) end
  local kb = allocatedKB(function()
    for _ = 1, 600 do if busy.status == "running" then Sim.step(busy) end end
  end)
  check(kb == 0, ("step allocated %.3f KB with every trigger"):format(kb))
  for _, class in ipairs({ "FXLATER", "FXRAGE" }) do
    local w = fxRun(class, 6)
    if class == "FXRAGE" then Sim.Buff.apply(w, 1) end
    while w.tick < 50 do Sim.step(w) end
    kb = allocatedKB(function()
      for _ = 1, 300 do if w.status == "running" then Sim.step(w) end end
    end)
    check(kb == 0, ("step allocated %.3f KB with %s"):format(kb, class))
  end
end)

-- Queuing an input grows the input log, so each tick with an input is
-- measured on its own, after its input is queued.
test("step() allocates no memory with allies and inputs", function()
  local w = allyRun(fxRun("FXALLY", 6), 400)
  local kb = 0
  local cursor = cursorFor(ALLY_INPUTS, w.tick)
  local one = function() Sim.step(w) end
  while w.status == "running" and w.tick < 1500 do
    local nxt = ALLY_INPUTS[cursor] and ALLY_INPUTS[cursor][1] or 1500
    if nxt == w.tick then
      cursor = feed(w, ALLY_INPUTS, cursor)
      kb = kb + allocatedKB(one)
    else
      local stop = math.min(nxt, 1500)
      kb = kb + allocatedKB(function() while w.status == "running" and w.tick < stop do Sim.step(w) end end)
    end
  end
  check(kb == 0, ("step allocated %.3f KB with allies"):format(kb))
end)

test("step() allocates no memory with drafts and picks", function()
  local w = fxRun("FXCARDS", 8)
  local kb = 0
  local one = function() Sim.step(w) end
  while w.status == "running" and w.tick < 1500 do
    if w.draft.open == 1 then Sim.queueInput(w, "pick", 1 + w.tick % w.draft.offerN) end
    kb = kb + allocatedKB(one)
  end
  check(w.draft.n == 7, "drafts ran: " .. w.draft.n)
  check(kb == 0, ("step allocated %.3f KB with drafts"):format(kb))
end, nil, 5.5)

-- Battle Shout's pass at the end of a tick (Enemy.bolsterAll) allocates
-- nothing: a Hunter run at +9, every affix active, its drafts picked,
-- through its first 1500 ticks. A tick rallied a body when an enemy holds
-- more stacks than it did after the last tick; the arrays that remember
-- them are filled ahead, so reading them inside the measure allocates
-- nothing.
test("step() allocates no memory at +9 while Battle Shout rallies the packs", function()
  local w = Sim.newRun({ seed = 1, keystone = 9, class = "HUNTER" })
  check(w.cache.bolMax > 0 and w.cache.rageBp > 0, "Battle Shout and Wild Rage at +9")
  local ent, ENEMY = w.ent, World.TEAM_ENEMY
  local lastId, lastStacks = {}, {}
  for i = 1, World.MAX_ENT do lastId[i], lastStacks[i] = 0, 0 end
  local rallies = 0
  local function ticks()
    while w.status == "running" and w.tick < 1500 and w.draft.open == 0 do
      Sim.step(w)
      local ids, alive, teams, stacks = ent.id, ent.alive, ent.team, ent.bolster
      local rallied = false
      for i = 1, ent.count do
        local id = alive[i] and teams[i] == ENEMY and ids[i] or 0
        local n = id ~= 0 and stacks[i] or 0
        if n > (lastId[i] == id and lastStacks[i] or 0) then rallied = true end
        lastId[i], lastStacks[i] = id, n
      end
      if rallied then rallies = rallies + 1 end
    end
  end
  local one = function() Sim.step(w) end
  local kb = 0
  while w.status == "running" and w.tick < 1500 do
    if w.draft.open == 1 then
      -- Queuing the pick grows the input log, so the tick that takes it is
      -- measured on its own, after it.
      Sim.queueInput(w, "pick", 1 + w.tick % w.draft.offerN)
      kb = kb + allocatedKB(one)
    else
      kb = kb + allocatedKB(ticks)
    end
  end
  eq(w.tick, 1500, "the run stands")
  check(rallies >= 20, "ticks that rallied a body: " .. rallies)
  check(kb == 0, ("step allocated %.3f KB at +9"):format(kb))
end, nil, 0.5)

-- From the last wave on: expiries, drops with ward talents, pets, timed
-- buffs and every card's triggers, with no input or draft.
test("step() allocates no memory with the legacy set's cards", function()
  local w = legacyRun(fxRun("LEGACYALL", 8), 2150)
  local kb = allocatedKB(function()
    for _ = 1, 800 do if w.status == "running" then Sim.step(w) end end
  end)
  check(w.tick >= 2900, "the run went past the Fire totem's expiry: " .. w.tick)
  check(kb == 0, ("step allocated %.3f KB with the legacy set's cards"):format(kb))
  -- The whole tree, from just after Call of the Elements: its later burst,
  -- and two waves of Nature's Swiftness.
  local t = legacyRun(Sim.newRun({ seed = 8, keystone = 1, class = "LEGACYTREE", nodes = ALL_NODES, ult = 12 }), 401)
  kb = 0
  local one = function() Sim.step(t) end
  while t.status == "running" and t.tick < 1000 do
    if t.draft.open == 1 then Sim.queueInput(t, "pick", 0) end
    kb = kb + allocatedKB(one)
  end
  eq(t.tick, 1000, "the tree run stands")
  check(kb == 0, ("step allocated %.3f KB with the whole tree"):format(kb))
end, nil, 3)

-- The reference of every class's tick time test (tests/generic.lua) holds
-- an absolute bound of its own.
test("the legacy set's tick at 500 entities stays under 2 ms", function()
  local w = T.crowdWorld(T.LEGACY, T.LEGACY_OPTIONS)
  local t = 0
  for _ = 1, 4 do
    local t0 = os.clock()
    for _ = 1, 100 do Sim.step(w) end
    t = t + os.clock() - t0
  end
  local per = t * 1000 / 400
  eq(w.cache.trq.dropped, 0, "trigger queue entries dropped")
  eq(w.cache.delayDropped, 0, "delayed actions dropped")
  io.write(("     %.3f ms per tick\n"):format(per))
  check(per < 2, ("%.3f ms per tick is over the 2 ms bound"):format(per))
end, nil, 1)

test("snapshot: a crowded world with slot reuse restores bit-identically", function()
  local function make()
    return crowdedWorld(300, "CROWDTOUGH")
  end
  local EVERY = 37
  local ref = make()
  local hashes, maxFree = {}, 0
  while ref.status == "running" and ref.tick < RUN_LIMIT do
    Sim.step(ref)
    if ref.tick % EVERY == 0 then hashes[ref.tick] = Sim.hash(ref) end
    if ref.ent.freeN > maxFree then maxFree = ref.ent.freeN end
  end
  check(maxFree > 100, "free list depth " .. maxFree)
  local w, restores = make(), 0
  while w.status == "running" and w.tick < RUN_LIMIT do
    if w.tick % EVERY == 0 then
      if hashes[w.tick] then eq(Sim.hash(w), hashes[w.tick], "hash before restore at " .. w.tick) end
      w = assert(Sim.restore(Sim.snapshot(w)))
      restores = restores + 1
    end
    Sim.step(w)
  end
  check(restores > 20, "restores")
  eq(w.tick, ref.tick, "length")
  eq(w.nextId, ref.nextId, "ids")
  eq(Sim.hash(w), Sim.hash(ref), "final hash")
end)

test("budget: 500 live entities", function()
  local w = crowdedWorld(500)
  local live = 0
  for i = 1, w.ent.count do if w.ent.alive[i] then live = live + 1 end end
  eq(live, 500, "live entities at start")
  local ticks = 400
  local t0 = os.clock()
  for _ = 1, ticks do Sim.step(w) end
  local per = (os.clock() - t0) * 1000 / ticks
  live = 0
  for i = 1, w.ent.count do if w.ent.alive[i] then live = live + 1 end end
  local h0 = os.clock()
  for _ = 1, 20 do Sim.hash(w) end
  local hashMs = (os.clock() - h0) * 1000 / 20
  local snap = Sim.snapshot(w)
  io.write(("     %.3f ms per tick, %d live at the end; hash %.2f ms, snapshot %d bytes\n")
    :format(per, live, hashMs, #snap))
  check(live >= 400, "most entities still alive")
  check(per < 2, ("%.3f ms per tick is over the 2 ms bound"):format(per))
end)

-- Every value a Sim function closes over, found through the module tables
-- and the upvalues of their functions. Module-level locals do not show up in
-- the ns tables, so this is the only place where hidden state would appear.
local function closedOverState()
  local seenT, seenF, rows = {}, {}, {}
  local function visit(v, path)
    if type(v) == "table" then
      if seenT[v] then return end
      seenT[v] = true
      for _, k in ipairs(sortedKeysAny(v)) do visit(v[k], path .. "." .. tostring(k)) end
    elseif type(v) == "function" then
      if seenF[v] then return end
      seenF[v] = true
      local i = 1
      while true do
        local name, uv = debug.getupvalue(v, i)
        if not name then break end
        local where = path .. "^" .. name
        if type(uv) == "table" then
          if not seenT[uv] then rows[#rows + 1] = where .. "=" .. fp(uv) end
        elseif type(uv) ~= "function" then
          rows[#rows + 1] = where .. "=" .. fp(uv)
        end
        visit(uv, where)
        i = i + 1
      end
    end
  end
  visit(ns.Sim, "Sim")
  visit(ns.Content, "Content")
  return rows
end

test("no module-level state: runs leave every closed-over value unchanged", function()
  local before = closedOverState()
  check(#before > 20, "upvalues found: " .. #before)
  local a = Sim.newRun(header(8))
  local b = Sim.newRun(header(9))
  local c = 1
  while a.status == "running" do
    c = feed(a, GOLDEN_INPUTS, c)
    Sim.step(a)
    Sim.step(b)
    if a.tick % 200 == 0 then
      b = assert(Sim.restore(Sim.snapshot(b)))
      Sim.hash(a)
    end
    Sim.drainEvents(a, function() end)
  end
  Sim.compile(ns.Content.fixture)
  local after = closedOverState()
  eq(#after, #before, "upvalue count")
  for i = 1, #before do eq(after[i], before[i], "closed-over value") end
end)

---------------------------------------------------------------------------
-- Runner

T.loadEngineTests()
T.loadUiTests()
T.loadClassTests()
os.exit(T.run() and 0 or 1)
