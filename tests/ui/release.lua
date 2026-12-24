-- The test commands /kk grant and /kk unlock: a development copy has them,
-- a released one does not. The intent, the owner's choice: "Only
-- development copies, such as yours". And the zip tools/package.sh builds:
-- its tag, the TOC and the changelog carry one version.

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

local function line(cmd)
  local p = io.popen(cmd)
  local out = p:read("*l")
  p:close()
  return out
end

local function write(path, text)
  local f = assert(io.open(path, "wb"))
  f:write(text)
  f:close()
end

-- Calls body(package, repo) with a scratch clone in repo that holds the
-- tracked files as they stand, which HEAD does not while the pre-commit
-- hook runs. package(tag, version, heading) commits that TOC version and
-- that first changelog heading there, tags the commit, runs the clone's
-- tools/package.sh on the tag, and returns whether it succeeded and the
-- line it printed last.
local function withClone(body)
  local dir = line("mktemp -d")
  local repo = dir .. "/repo"
  local ident = " -c user.name=test -c user.email=test@example.invalid -c commit.gpgSign=false -c tag.gpgSign=false "
  -- A hook's GIT_DIR and GIT_INDEX_FILE would turn every command below on
  -- the real repository, the tag included.
  local clean = "unset $(git rev-parse --local-env-vars); "
  local git = clean .. "git -C " .. quote(repo) .. ident
  local function package(tag, version, heading)
    local toc, log = repo .. "/KeystoneKeep/KeystoneKeep.toc", repo .. "/CHANGELOG.md"
    local tocText, tocHits = T.readFile(toc):gsub("## Version: [^\n]*", "## Version: " .. version, 1)
    local logText, logHits = T.readFile(log):gsub("\n## [^\n]*", "\n## " .. heading, 1)
    eq(tocHits + logHits, 2, "a version line and a changelog heading to set")
    write(toc, tocText)
    write(log, logText)
    shell(git .. "commit -q --no-verify --allow-empty -a -m release")
    shell(git .. "tag " .. tag)
    local out = dir .. "/out"
    local status = os.execute(clean .. quote(repo .. "/tools/package.sh") .. " " .. tag .. " > " .. quote(out) .. " 2>&1")
    return status == 0, line("tail -n 1 " .. quote(out)) or ""
  end
  local ok, err = pcall(function()
    -- Through a copy of the index: git stash create gives nothing while
    -- another shard's test or a git command holds the index's lock.
    local rev = line("cd " .. quote(T.root) .. " && cp \"$(git rev-parse --git-path index)\" " .. quote(dir .. "/index")
      .. " && export GIT_INDEX_FILE=" .. quote(dir .. "/index") .. " && git add -u && git" .. ident
      .. "commit-tree -m copy \"$(git write-tree)\"")
    check(rev, "a commit of the tracked files")
    shell(clean .. "git clone -q --shared --no-checkout --no-tags " .. quote(T.root) .. " " .. quote(repo))
    shell(git .. "checkout -q --detach " .. rev)
    body(package, repo)
  end)
  os.execute("rm -rf " .. quote(dir))
  if not ok then error(err, 0) end
end

test("release: the zip tools/package.sh builds refuses /kk grant and /kk unlock and lists neither", function()
  withClone(function(package, repo)
    local built, said = package("v1.2.3", "1.2.3", "1.2.3: a release")
    check(built, said)
    local copy = repo .. "/dist/copy"
    shell("unzip -q " .. quote(repo .. "/dist/KeystoneKeep.zip") .. " -d " .. quote(copy))
    local c = T.client({ root = copy })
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
end)

test("release: tools/package.sh refuses a tag, a TOC and a changelog that differ, and leaves no zip", function()
  withClone(function(package, repo)
    local function zip()
      return os.execute("test -e " .. quote(repo .. "/dist/KeystoneKeep.zip")) == 0
    end
    check(package("v0.1.0", "0.1.0", "0.1.0"))
    check(zip(), "and leaves its zip")
    for _, case in ipairs({
      { "v0.1.1", "0.1.0", "0.1.1", "KeystoneKeep.toc", "the last release's TOC version" },
      { "v0.1.2", "0.1.2-dev", "0.1.2", "KeystoneKeep.toc", "a TOC version with a suffix" },
      { "v0.1.3", "0.1.3", "Unreleased", "CHANGELOG.md", "a changelog not closed on the version" },
      { "v0.1.4", "0.1.4", "0.1.40", "CHANGELOG.md", "a changelog version that only starts the same" },
      { "v0.2", "0.2", "0.2", "a.b.c", "a version the guild notice cannot read" },
    }) do
      local tag, version, heading, names, what = unpack(case)
      local built, said = package(tag, version, heading)
      check(not built, what .. ": refused")
      check(said:find(names, 1, true), what .. ": names " .. names .. ": " .. said)
      check(not zip(), what .. ": no zip")
    end
  end)
end)
