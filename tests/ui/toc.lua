-- The header of KeystoneKeep.toc. Only the game client acts on these
-- lines, and a wrong one raises no error there: the addon does not load,
-- loses the player's progress at each reload, tells the guild no version,
-- or shows an entry that does nothing. Each test does with its line what
-- the client does with it, on the mock client.

local T = ...
local test, eq, check, deepCopy = T.test, T.eq, T.check, T.deepCopy

-- The interface number Forever 1.60.1 reports, the only one the TOC lists
-- (docs/design.md, section 2).
local FOREVER = 16001

-- The value of the line "## <field>: <value>", trailing spaces included:
-- tools/package.sh compares the version with them.
local function header(field)
  local toc = T.readFile(T.root .. "/KeystoneKeep/KeystoneKeep.toc")
  local value, n = nil, 0
  for line in toc:gmatch("[^\r\n]+") do
    local key, rest = line:match("^## ([%w%-]+): *(.*)$")
    if key == field then value, n = rest, n + 1 end
  end
  eq(n, 1, "lines '## " .. field .. ":' in the TOC")
  return value
end

-- A client on that interface, or on the one given, its player in a guild.
local function client(interface)
  local c = T.client({ settings = true })
  c.env.GetBuildInfo = function() return "1.60.1", "71619", "Dec 22 2026", interface or FOREVER end
  c.inGuild = true
  return c
end

test("toc: Interface is the number Forever reports, which the addon takes for Forever", function()
  local interface = header("Interface")
  eq(interface, tostring(FOREVER), "the TOC's Interface")
  eq(client(tonumber(interface)).loadAddon().Client.key, "forever", "the client the addon sees on interface " .. interface)
end)

test("toc: Version is a plain a.b.c, told whole to the guild after login", function()
  local version = header("Version")
  local c = client()
  c.tocVersion = version
  local ns = c.start()
  c.advance(ns.VersionCheck.LOGIN_DELAY + 1)
  eq(#c.sent, 1, "messages to the guild from version '" .. version .. "'")
  eq(c.sent[1].text, version, "the version told")
end)

test("toc: SavedVariables names the table that brings the progress back after a reload", function()
  local function unlocked(ns)
    return ns.Sim.Progress.class(ns.db.profile, ns.Main.class()).unlocked
  end
  local c = client()
  local ns = c.start()
  c.slash("/kk unlock 3")
  eq(unlocked(ns), 3, "the keystone level before the reload")
  c.fire("PLAYER_LOGOUT")
  -- The client saves the globals the line names and no other.
  local c2 = client()
  for name in header("SavedVariables"):gmatch("[^, ]+") do
    c2.env[name] = deepCopy(c.env[name])
  end
  eq(unlocked(c2.start()), 3, "the keystone level after it")
end)

test("toc: IconTexture is the icon the minimap button draws", function()
  local icon = header("IconTexture")
  local c = client()
  local button = c.start().MinimapButton.frame
  local files, drawn = {}, false
  for _, r in ipairs(c.regions) do
    if r.kind == "Texture" and r.parent == button and r.file then
      files[#files + 1] = r.file
      drawn = drawn or r.file == icon
    end
  end
  check(drawn, "the TOC's icon is " .. icon .. ", the button draws " .. table.concat(files, ", "))
end)

test("toc: AddonCompartmentFunc names a function the addon defines", function()
  local name = header("AddonCompartmentFunc")
  local c = client()
  eq(type(c.env[name]), "nil", "the global " .. name .. " before the addon loads")
  c.start()
  eq(type(c.env[name]), "function", "the global " .. name .. " once it has")
end)
