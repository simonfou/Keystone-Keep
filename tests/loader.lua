-- Loads the Sim and Content chunks the way the client does: in TOC order,
-- each called with (addonName, ns), but under a whitelist environment so a
-- builtin the determinism rules forbid raises instead of working headless.

local Loader = {}

Loader.ADDON = "KeystoneKeep"
Loader.SECTION = "# Sim and Content"

function Loader.tocFiles(root)
  local path = root .. "/KeystoneKeep/KeystoneKeep.toc"
  local f = assert(io.open(path, "rb"))
  local text = f:read("*a")
  f:close()
  local files, inSection = {}, false
  for line in (text .. "\n"):gmatch("([^\n]*)\n") do
    line = line:gsub("\r$", "")
    if inSection then
      if line:match("^%s*$") then break end
      if not line:match("^#") then
        files[#files + 1] = (line:gsub("\\", "/"))
      end
    elseif line:sub(1, #Loader.SECTION) == Loader.SECTION then
      inSection = true
    end
  end
  assert(#files > 0, "no files under '" .. Loader.SECTION .. "' in the TOC")
  return files
end

local function strict(name, t, sandbox)
  return setmetatable(t, {
    sandbox = sandbox,
    __index = function(_, k)
      error(("'%s%s' is not allowed in the simulation"):format(name, tostring(k)), 2)
    end,
    __newindex = function(_, k)
      error(("write to '%s%s' is not allowed in the simulation"):format(name, tostring(k)), 2)
    end,
  })
end

-- Globals the simulation may read; the lint uses the same list.
Loader.ALLOWED_GLOBALS = {
  math = true, string = true, table = true,
  type = true, error = true, pairs = true, pcall = true,
}
Loader.ALLOWED_MATH = { floor = true, ceil = true, abs = true, min = true, max = true, sqrt = true, huge = true }
Loader.ALLOWED_STRING = { byte = true, char = true, sub = true, len = true }
Loader.ALLOWED_TABLE = { concat = true, sort = true }

-- Every string indexes the full string library through the shared string
-- metatable, so s:format() would get past the environment. The guard looks
-- at the environment of the function doing the lookup: sandboxed code gets
-- the whitelist only, the test harness keeps the whole library.
function Loader.guardStringMethods()
  local mt = getmetatable("")
  local lib = mt.__index
  if type(lib) ~= "table" then return end
  local allowed = Loader.ALLOWED_STRING
  mt.__index = function(_, k)
    local caller = getmetatable(getfenv(2))
    if type(caller) == "table" and caller.sandbox and not allowed[k] then
      error(("'string.%s' (as a string method) is not allowed in the simulation"):format(tostring(k)), 2)
    end
    return lib[k]
  end
end

function Loader.makeEnv()
  Loader.guardStringMethods()
  local m, s, t = {}, {}, {}
  for k in pairs(Loader.ALLOWED_MATH) do m[k] = math[k] end
  for k in pairs(Loader.ALLOWED_STRING) do s[k] = string[k] end
  for k in pairs(Loader.ALLOWED_TABLE) do t[k] = table[k] end
  local env = {
    math = strict("math.", m),
    string = strict("string.", s),
    table = strict("table.", t),
    type = type, error = error, pairs = pairs, pcall = pcall,
  }
  return strict("", env, true)
end

function Loader.loadFixture(root, ns, env)
  local chunk, err = loadfile(root .. "/tests/fixture.lua")
  if not chunk then error(err, 0) end
  setfenv(chunk, env or Loader.makeEnv())
  chunk(Loader.ADDON, ns)
end

-- Returns a fresh ns with every Sim and Content chunk loaded.
function Loader.load(root)
  local ns = {}
  local files = Loader.tocFiles(root)
  for _, rel in ipairs(files) do
    local path = root .. "/KeystoneKeep/" .. rel
    local chunk, err = loadfile(path)
    if not chunk then error(err, 0) end
    setfenv(chunk, Loader.makeEnv())
    chunk(Loader.ADDON, ns)
  end
  -- The tests' own class set; it never ships in the addon folder.
  Loader.loadFixture(root, ns)
  return ns, files
end

return Loader
