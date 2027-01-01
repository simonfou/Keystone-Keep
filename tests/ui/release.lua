-- The test commands /kk grant, /kk unlock and /kk invincible: a development
-- copy has them, a released one does not. The intent, the owner's choice:
-- "Only development copies, such as yours". The friends' scores: a released
-- copy has them, off until the player turns them on; the intent, the
-- owner's choice: "Open friends' scores in the next version". The version
-- in the options: the intent, the owner's, is that the options show the
-- addon's version number, and that a development copy says it is one. And
-- the zip tools/package.sh builds: its tag, the TOC and the changelog carry
-- one version.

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

-- Logs in, plays a run of /kk invincible for a moment and logs out: the
-- saved variables it leaves.
local function invincibleSaved()
  local c = T.client()
  c.start()
  c.slash("/kk invincible")
  c.frame(0.05)
  c.fire("PLAYER_LOGOUT")
  local saved = c.env.KeystoneKeepDB
  eq(type(saved.invincibleRun), "string", "the invincible run is saved")
  return saved
end

test("release: a development copy takes /kk grant, /kk unlock and /kk invincible, lists them and resumes its invincible run", function()
  local c = T.client()
  local ns = c.start()
  typed(c, "/kk grant 4")
  typed(c, "/kk unlock 3")
  eq(progress(ns), "unlocked 3, points 4, Keep points 4", "both acted")
  local help = typed(c, "/kk help")
  check(help:find("/kk grant <n>", 1, true), "the help lists /kk grant")
  check(help:find("/kk unlock <n>", 1, true), "the help lists /kk unlock")
  check(help:find("/kk invincible", 1, true), "the help lists /kk invincible")
  typed(c, "/kk invincible")
  check(ns.Main.runInProgress(), "/kk invincible starts a run")
  local again = T.client({ saved = invincibleSaved() }).start()
  check(again.Main.runInProgress(), "a saved one is resumed")
end)

-- The visible lines of the options panel that name a version, on Forever,
-- for the addon in root (nil: the working copy) at the TOC version given.
local function versionLines(root, version)
  local c = T.client({ root = root, settings = true })
  c.env.GetBuildInfo = function() return "1.60.1", "71619", "Dec 22 2026", 16001 end
  c.tocVersion = version
  local ns = c.start()
  c.slash("/kk")
  c.click(T.gear(c))
  local out = {}
  for _, r in ipairs(ns.Panels.frames.options.children) do
    if r.kind == "FontString" and r:IsVisible() and (r.text or ""):find("^Version ") then out[#out + 1] = r.text end
  end
  return table.concat(out, " | ")
end

test("release: a development copy's options show its version and say it is a development copy", function()
  eq(versionLines(nil, "0.1.2"), "Version 0.1.2 (development copy)", "the version line")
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

test("release: the zip tools/package.sh builds refuses /kk grant, /kk unlock and /kk invincible, lists none and drops a saved invincible run", function()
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
    eq(typed(c, "/kk invincible"), help, "/kk invincible prints the help")
    eq(progress(ns), before, "none changed the profile")
    check(not ns.Main.runInProgress(), "no run started")
    check(not help:find("/kk grant", 1, true), "the help does not list /kk grant")
    check(not help:find("/kk unlock", 1, true), "the help does not list /kk unlock")
    check(not help:find("/kk invincible", 1, true), "the help does not list /kk invincible")
    check(help:find("/kk class <name>", 1, true), "the help still lists /kk class")
    local resumed = T.client({ root = copy, saved = invincibleSaved() }).start()
    check(not resumed.Main.runInProgress(), "a development copy's invincible run is not resumed")
    eq(resumed.db.invincibleRun, nil, "nor kept")
  end)
end)

test("release: the zip tools/package.sh builds has the friends' scores, and sends nothing of them until the player checks the option", function()
  withClone(function(package, repo)
    local built, said = package("v1.2.3", "1.2.3", "1.2.3: a release")
    check(built, said)
    local copy = repo .. "/dist/copy"
    shell("unzip -q " .. quote(repo .. "/dist/KeystoneKeep.zip") .. " -d " .. quote(copy))
    local c = T.client({ root = copy, settings = true })
    c.env.GetBuildInfo = function() return "1.60.1", "71619", "Dec 22 2026", 16001 end
    c.env.issecretvalue = function() return false end
    c.friends = { { name = "Tobin Hale", guid = "Player-1-1", connected = true } }
    local ns = c.start()
    c.slash("/kk")
    c.click(ns.Menu.tile("records"))
    c.click(ns.Panels.frames.records.tabs[2])
    c.advance(3)
    c.addonMessage("KeystoneKeepFr", "1A", "WHISPER", "Tobin Hale")
    c.advance(3)
    eq(#c.sent, 0, "messages sent before the option is checked, asked by a friend")
    c.click(T.gear(c))
    c.click(ns.Panels.frames.options.friends)
    c.click(ns.Panels.frames.options.back)
    eq(ns.Panels.current(), "records", "back on the Leaderboard")
    c.advance(3)
    eq(#c.sent, 1, "messages sent once it is checked")
    local s = c.sent[1]
    eq(("%s %s %s %s"):format(s.prefix, s.text, s.chatType, s.target), "KeystoneKeepFr 1A WHISPER Tobin Hale", "it asks the friend")
  end)
end)

test("release: the zip tools/package.sh builds shows its release number alone in the options", function()
  withClone(function(package, repo)
    local built, said = package("v1.2.3", "1.2.3", "1.2.3: a release")
    check(built, said)
    local copy = repo .. "/dist/copy"
    shell("unzip -q " .. quote(repo .. "/dist/KeystoneKeep.zip") .. " -d " .. quote(copy))
    local version = T.readFile(copy .. "/KeystoneKeep/KeystoneKeep.toc"):match("## Version: ([^\r\n]*)")
    eq(versionLines(copy, version), "Version 1.2.3", "the version line")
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

-- The owner's ask: release 0.1.3 with friends' scores open, off at install.
-- The newest released changelog section is the TOC's version (entries since
-- then wait under "Unreleased", as the README's release steps say), and the
-- README and the store text say the option is off at install.
test("release: the TOC and the changelog's newest released section carry one version, and the README and store text say friends' scores are off at install", function()
  local version = T.readFile("KeystoneKeep/KeystoneKeep.toc"):match("## Version: ([^\r\n]*)")
  local changelog = T.readFile("CHANGELOG.md"):gsub("\n## Unreleased\n", "\n")
  local heading = changelog:match("\n## ([^\n]*)")
  eq(heading:match("^[^: ]+"), version, "the newest released changelog section")
  check(T.readFile("CHANGELOG.md"):find("Share best scores with friends", 1, true), "the changelog names the option")
  check(T.readFile("README.md"):find("(off at install)", 1, true), "the README says it is off at install")
  check(T.readFile("docs/store.md"):find("which is off at first", 1, true), "the store text says it is off at first")
end)

-- The owner's ask: the release checks that the README and the store text
-- match what 0.1.4 ships: the Guild tab with sharing on at install, the
-- easy early achievements with starter shoulders, the hero on the main
-- menu and the Brag button.
test("release: the README and store text name the Guild tab sharing on at install, the easy achievements, the hero on the menu and the Brag button", function()
  local readme, store = T.readFile("README.md"), T.readFile("docs/store.md")
  check(readme:gsub("%s+", " "):find("is on at install", 1, true), "the README says guild sharing is on at install")
  check(store:find("is on at first", 1, true), "the store text says guild sharing is on at first")
  for _, text in ipairs({ readme, store }) do
    check(text:find("Guild tab", 1, true), "the Guild tab")
    check(text:find("starter shoulders", 1, true), "the starter shoulders")
    check(text:find("Brag", 1, true), "the Brag button")
    check(text:find("main menu", 1, true), "the hero on the main menu")
  end
end)
