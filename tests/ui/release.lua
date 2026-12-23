-- The test commands /kk grant and /kk unlock: a development copy has them,
-- a released one does not. The intent, the owner's choice: "Only
-- development copies, such as yours".

local T = ...
local test, eq, check = T.test, T.eq, T.check

local PREFIX = "|cff66bbffKeystone Keep|r: "

local function quote(s)
  return "'" .. s:gsub("'", "'\\''") .. "'"
end

local function shell(cmd)
  eq(os.execute(cmd), 0, cmd)
end

-- What the two commands left in the profile of the class they act on.
local function progress(ns)
  local P = ns.Sim.Progress
  local class = P.class(ns.db.profile, ns.Main.class())
  return ("unlocked %d, points %d, Keep points %d"):format(class.unlocked, class.bonus, ns.db.profile.keep.bonus)
end

-- Types line and returns the one line chat answered.
local function typed(c, line)
  c.takePrinted()
  c.slash(line)
  local said = c.takePrinted()
  eq(#said, 1, line .. ": one line")
  return said[1]
end

test("release: a development copy takes /kk grant and /kk unlock and lists them", function()
  local c = T.client()
  local ns = c.start()
  typed(c, "/kk grant 4")
  typed(c, "/kk unlock 3")
  eq(progress(ns), "unlocked 3, points 4, Keep points 4", "both acted")
  local help = typed(c, "/kk help")
  check(help:find("/kk grant <n>", 1, true), "the help lists /kk grant")
  check(help:find("/kk unlock <n>", 1, true), "the help lists /kk unlock")
end)

-- The released copy is the one git archive makes of the tracked files as
-- they stand: a commit of them that no branch keeps, or HEAD when nothing
-- differs from it. Not HEAD alone, which is the old code while the
-- pre-commit hook runs.
test("release: the copy git archive builds refuses /kk grant and /kk unlock and lists neither", function()
  local function line(cmd)
    local p = io.popen(cmd)
    local out = p:read("*l")
    p:close()
    return out
  end
  local rev = line("git -C " .. quote(T.root) .. " stash create") or "HEAD"
  local dir = line("mktemp -d")
  local ok, err = pcall(function()
    local tar = quote(dir .. "/release.tar")
    shell("git -C " .. quote(T.root) .. " archive --worktree-attributes -o " .. tar .. " " .. rev .. " KeystoneKeep")
    shell("tar -xf " .. tar .. " -C " .. quote(dir))
    local c = T.client({ root = dir })
    local ns = c.start()
    local before = progress(ns)
    local help = PREFIX .. ns.L.SLASH_USAGE
    eq(typed(c, "/kk grant 4"), help, "/kk grant prints the help")
    eq(typed(c, "/kk unlock 3"), help, "/kk unlock prints the help")
    eq(progress(ns), before, "neither changed the profile")
    check(not help:find("/kk grant", 1, true), "the help does not list /kk grant")
    check(not help:find("/kk unlock", 1, true), "the help does not list /kk unlock")
    check(help:find("/kk class <name>", 1, true), "the help still lists /kk class")
  end)
  os.execute("rm -rf " .. quote(dir))
  if not ok then error(err, 0) end
end)
