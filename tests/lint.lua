-- Determinism lint for Sim/ and Content/: a bytecode scan of every global
-- access, plus source greps for idioms that behave differently across runs,
-- locales or clients. A format check covers every Lua file in the TOC.
-- Each check returns a list of problems; empty means clean.
-- Called with the repository root and the Lua 5.1 compiler, quoted for a
-- shell.

local LUAC = select(2, ...)
local Loader = dofile((...) .. "/tests/loader.lua")

local Lint = {}

local function shellQuote(s)
  return "'" .. s:gsub("'", "'\\''") .. "'"
end

local function readFile(path)
  local f = assert(io.open(path, "rb"))
  local text = f:read("*a")
  f:close()
  return text
end

-- Replaces comments and string literals with spaces, keeping newlines so
-- line numbers still match. Also returns every string literal as
-- { pos = position of its opening quote or bracket, text = source text }.
function Lint.strip(src)
  local out, literals, i, n = {}, {}, 1, #src
  local function blank(a, b)
    out[#out + 1] = (src:sub(a, b):gsub("[^\n]", " "))
  end
  while i <= n do
    local c = src:sub(i, i)
    if c == "-" and src:sub(i, i + 1) == "--" then
      local eq = src:match("^%[(=*)%[", i + 2)
      local stop
      if eq then
        local _, e = src:find("]" .. eq .. "]", i, true)
        stop = e or n
      else
        stop = (src:find("\n", i, true) or (n + 1)) - 1
      end
      blank(i, stop)
      i = stop + 1
    elseif c == '"' or c == "'" then
      local j = i + 1
      while j <= n do
        local d = src:sub(j, j)
        if d == "\\" then j = j + 2
        elseif d == c then break
        else j = j + 1 end
      end
      literals[#literals + 1] = { pos = i, text = src:sub(i + 1, j - 1) }
      out[#out + 1] = c .. c
      blank(i + 2, j)
      i = j + 1
    elseif c == "[" and src:match("^%[=*%[", i) then
      local eq = src:match("^%[(=*)%[", i)
      local _, e = src:find("]" .. eq .. "]", i, true)
      e = e or n
      literals[#literals + 1] = { pos = i, text = src:sub(i + #eq + 2, e - #eq - 2) }
      out[#out + 1] = '""'
      blank(i + 2, e)
      i = e + 1
    else
      out[#out + 1] = c
      i = i + 1
    end
  end
  return table.concat(out), literals
end

local FORBIDDEN_WORDS = {
  "tostring", "tonumber", "collectgarbage", "require", "next", "ipairs",
  "getfenv", "setfenv", "loadstring", "loadfile", "dofile", "rawget", "rawset",
  "rawequal", "unpack", "select", "setmetatable", "getmetatable", "newproxy",
  "coroutine", "debug", "os", "io", "print", "random", "randomseed",
  "fastrandom", "securerandom", "format", "_G", "goto",
}

local STRING_METHODS = { "format", "rep", "lower", "upper", "find", "match", "gmatch", "gfind", "gsub", "reverse", "dump" }

local LIBS = {
  math = Loader.ALLOWED_MATH,
  string = Loader.ALLOWED_STRING,
  table = Loader.ALLOWED_TABLE,
}

local function lineOf(text, pos)
  local line = 1
  for _ in text:sub(1, pos - 1):gmatch("\n") do line = line + 1 end
  return line
end

local function bytecodeGlobals(path, allowed, problems, rel)
  local p = io.popen(LUAC .. " -p -l " .. shellQuote(path) .. " 2>&1")
  local listing = p:read("*a")
  p:close()
  if not listing:find("GETGLOBAL", 1, true) and not listing:find("main <", 1, true) then
    problems[#problems + 1] = rel .. ": " .. LUAC .. " listing failed: " .. listing
    return
  end
  for line, op, name in listing:gmatch("%[(%d+)%]%s+([GS]ETGLOBAL)[^;\n]*;%s*([%w_]+)") do
    if op == "SETGLOBAL" then
      problems[#problems + 1] = ("%s:%s: sets global '%s'"):format(rel, line, name)
    elseif not allowed[name] then
      problems[#problems + 1] = ("%s:%s: reads global '%s'"):format(rel, line, name)
    end
  end
end

local function sourceChecks(rel, src, problems)
  local code = Lint.strip(src)
  local isInt = rel == "Sim/Int.lua"
  local function report(pos, msg)
    problems[#problems + 1] = ("%s:%d: %s"):format(rel, lineOf(code, pos), msg)
  end

  for pos in code:gmatch("()#") do report(pos, "'#' length operator") end
  for pos in code:gmatch("()%^") do report(pos, "'^' operator") end
  if not isInt then
    for pos in code:gmatch("()/") do report(pos, "'/' outside Int.lua (use Int.floorDiv)") end
    for pos in code:gmatch("()%%") do report(pos, "'%' outside Int.lua (use Int.floorMod)") end
  end
  -- Splitting on ".." also finds literals such as ".5" and "x..0.5".
  for pos, tok in code:gmatch("()([%w_%.]+)") do
    for piece in (tok .. ".."):gmatch("(.-)%.%.+") do
      if (piece:match("^%d") or piece:match("^%.%d")) and piece:find("[%.eExX]") then
        report(pos, "non-integer or hex literal '" .. piece .. "'")
      end
    end
  end
  -- "<" on strings follows the locale (strcoll), and so does table.sort
  -- without a comparator.
  for pos in code:gmatch("()[\"'][\"']%s*[<>]") do report(pos, "string comparison with '<' or '>' (use Int.byteLess)") end
  for pos in code:gmatch("()[<>]=?%s*[\"'][\"']") do report(pos, "string comparison with '<' or '>' (use Int.byteLess)") end
  for pos in code:gmatch("()%f[%w_]table%.sort%f[^%w_]") do
    local args = code:match("^table%.sort%s*(%b())", pos)
    local inner = args and args:sub(2, -2):gsub("%b()", ""):gsub("%b{}", ""):gsub("%b[]", "")
    if not (inner and inner:find(",", 1, true)) then
      report(pos, "table.sort without a comparator")
    end
  end
  for _, w in ipairs(FORBIDDEN_WORDS) do
    for pos in code:gmatch("()%f[%w_]" .. w .. "%f[^%w_]") do
      report(pos, "forbidden name '" .. w .. "'")
    end
  end
  for _, m in ipairs(STRING_METHODS) do
    for pos in code:gmatch("():%s*" .. m .. "%s*[%(\"'{]") do
      report(pos, "string method ':" .. m .. "'")
    end
  end
  for lib, allowed in pairs(LIBS) do
    for pos, rest in code:gmatch("()%f[%w_]" .. lib .. "%f[^%w_]([^\n]?[%w_]*)") do
      local member = rest:match("^%.([%w_]+)$")
      if not member then
        report(pos, "'" .. lib .. "' used other than as " .. lib .. ".<name> (aliasing)")
      elseif not allowed[member] then
        report(pos, "'" .. lib .. "." .. member .. "' is not allowed")
      end
    end
  end

  -- A field named pairs (t.pairs, or the key of pairs = in a table) is
  -- not the global.
  local pairsCount = 0
  for pos in code:gmatch("()%f[%w_]pairs%f[^%w_]") do
    local field = code:sub(pos - 1, pos - 1) == "." or code:find("^pairs%s*=[^=]", pos) ~= nil
    if not field then
      pairsCount = pairsCount + 1
      local before = code:sub(1, pos)
      local lastFn
      for name in before:gmatch("function%s+([%w_%.:]+)") do lastFn = name end
      if not isInt or lastFn ~= "Int.sortedKeys" then
        report(pos, "pairs outside Int.sortedKeys")
      end
    end
  end
  return pairsCount
end

Lint.sourceChecks = sourceChecks
Lint.bytecodeGlobals = bytecodeGlobals

-- A Sim or Content file listed outside the TOC section still loads in the
-- client, but the headless loader and this lint would never see it.
function Lint.tocPlacement(text, files)
  local listed, problems = {}, {}
  for _, rel in ipairs(files) do listed[rel] = true end
  for line in (text .. "\n"):gmatch("([^\n]*)\n") do
    local rel = line:gsub("\r$", ""):gsub("^%s+", ""):gsub("%s+$", ""):gsub("\\", "/")
    local dir = rel:lower():match("^([%a]+)/")
    if (dir == "sim" or dir == "content") and not listed[rel] then
      problems[#problems + 1] = "TOC lists " .. rel .. " outside '" .. Loader.SECTION .. "'"
    end
  end
  return problems
end

-- Content files read no global at all: a class set is data, with its
-- arithmetic through ns.Sim.Int and its loops on while t[i]. The shared
-- content alone raises errors: Content.addVisuals, and shared.check,
-- through which a content file refuses its own tables as it loads.
Lint.CONTENT_GLOBALS = { ["Content/Shared.lua"] = { error = true } }

-- The Lua files of a directory under the addon folder, sorted by name.
function Lint.listDir(root, dir)
  local p = io.popen("ls -1 " .. shellQuote(root .. "/KeystoneKeep/" .. dir) .. " 2>/dev/null")
  local out = {}
  for name in p:read("*a"):gmatch("[^\n]+") do
    if name:match("%.lua$") then out[#out + 1] = dir .. "/" .. name end
  end
  p:close()
  table.sort(out, function(a, b) return a < b end)
  return out
end

-- A Sim, Content or Locales file on disk that the TOC does not list never
-- loads in the client, and a class file missing there escapes this lint.
function Lint.unlisted(root, tocText)
  local listed, problems = {}, {}
  for _, rel in ipairs(Lint.addonFiles(tocText)) do listed[rel] = true end
  for _, dir in ipairs({ "Sim", "Content", "Locales" }) do
    for _, rel in ipairs(Lint.listDir(root, dir)) do
      if not listed[rel] then problems[#problems + 1] = rel .. " is not listed in the TOC" end
    end
  end
  return problems
end

-- root: repository root. Returns problems, filesChecked.
function Lint.run(root)
  local problems, pairsTotal = {}, 0
  local files = Loader.tocFiles(root)
  for _, rel in ipairs(files) do
    local path = root .. "/KeystoneKeep/" .. rel
    local allowed = Loader.ALLOWED_GLOBALS
    if rel:match("^Content/") then allowed = Lint.CONTENT_GLOBALS[rel] or {} end
    bytecodeGlobals(path, allowed, problems, rel)
    pairsTotal = pairsTotal + sourceChecks(rel, readFile(path), problems)
    if not rel:match("^Sim/") and not rel:match("^Content/") then
      problems[#problems + 1] = rel .. ": listed under Sim and Content but lives elsewhere"
    end
  end
  if pairsTotal ~= 1 then
    problems[#problems + 1] = ("expected exactly one pairs call (Int.sortedKeys), found %d"):format(pairsTotal)
  end
  local toc = readFile(root .. "/KeystoneKeep/KeystoneKeep.toc")
  for _, p in ipairs(Lint.tocPlacement(toc, files)) do problems[#problems + 1] = p end
  for _, p in ipairs(Lint.unlisted(root, toc)) do problems[#problems + 1] = p end
  return problems, #files
end

-- In the Classic Era client, string.format raises an error when %d gets a
-- value outside the signed 32-bit range, where lua-5.1 prints it, so
-- integers are formatted with %.0f, exact up to 2^53, and the other integer
-- conversions are held to the same rule.
-- Locale strings are checked whole; the space flag is left out of the
-- match, so prose such as "20% off" is not taken for a conversion.
-- Elsewhere only a literal template of a format call is checked, since a
-- literal passed to find, match or gsub is a pattern, where %d is a digit
-- class. Templates built by concatenation or passed in a variable are not
-- seen.
local function integerConversion(text)
  return text:gsub("%%%%", ""):match("%%[-+#0]*%d*%.?%d*[cdiouxX]")
end

-- An opening parenthesis right after a name, ')', ']' or a string starts a
-- call's arguments; after a keyword or an operator it groups an expression.
local GROUPING_KEYWORDS = {}
for _, w in ipairs({ "and", "or", "not", "return", "in", "then", "do", "else", "elseif", "until", "if", "while" }) do
  GROUPING_KEYWORDS[w] = true
end

local function isCallParen(code, open)
  local before = code:sub(1, open - 1)
  local word = before:match("([%w_]+)%s*$")
  if word then return not GROUPING_KEYWORDS[word] end
  return before:match("[%)%]\"']%s*$") ~= nil
end

function Lint.formatChecks(rel, src, problems)
  local code, literals = Lint.strip(src)
  local function check(lit)
    local conv = lit and integerConversion(lit.text)
    if conv then
      local where = ("%s:%d: "):format(rel, lineOf(code, lit.pos))
      problems[#problems + 1] = where .. "integer conversion '" .. conv .. "' in a format string (use %.0f)"
    end
  end
  if rel:match("^Locales/") then
    for _, lit in ipairs(literals) do check(lit) end
    return
  end
  local byPos = {}
  for _, lit in ipairs(literals) do byPos[lit.pos] = lit end
  -- In x:format("..."), x is the template and the literal an argument.
  for start, pos in code:gmatch("()%f[%w_]format%s*%(%s*()[\"']") do
    if not code:sub(1, start - 1):match(":%s*$") then check(byPos[pos]) end
  end
  for open, pos in code:gmatch("()%(%s*()[\"'][\"']%s*%)%s*:%s*format%f[^%w_]") do
    if not isCallParen(code, open) then check(byPos[pos]) end
  end
end

-- Every Lua file a TOC lists, in load order.
function Lint.addonFiles(text)
  local files = {}
  for line in (text .. "\n"):gmatch("([^\n]*)\n") do
    local rel = line:gsub("\r$", ""):gsub("^%s+", ""):gsub("%s+$", ""):gsub("\\", "/")
    if not rel:match("^#") and rel:match("%.lua$") then files[#files + 1] = rel end
  end
  return files
end

-- root: repository root. Returns problems, filesChecked.
function Lint.runFormats(root)
  local problems = {}
  local files = Lint.addonFiles(readFile(root .. "/KeystoneKeep/KeystoneKeep.toc"))
  for _, rel in ipairs(files) do
    Lint.formatChecks(rel, readFile(root .. "/KeystoneKeep/" .. rel), problems)
  end
  return problems, #files
end

return Lint
