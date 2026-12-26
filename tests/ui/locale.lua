-- Missing strings: every key the UI asks for is set by a locale file. A
-- key the locale table lacks shows as the key itself in game, so nothing
-- else would catch one.

local T = ...
local Sim, ns, Lint = T.Sim, T.ns, T.Lint
local test, eq, check = T.test, T.eq, T.check

-- The key families the UI builds at run time: a literal prefix joined to
-- a class, an id, a status, a content kind or a run threat. Each one's
-- keys are listed below (ENEMY_, the roster's names, by the test after
-- the class check).
local BUILT = { CLASS_ = true, PLACE_ = true, BRANCH_ = true, NODE_ = true, CARD_ = true, KEEP_ = true, STATUS_ = true,
  ABILITY_ = true, ENEMY_ = true, LOOK_ = true, THREAT_NAME_ = true, THREAT_ANSWER_ = true, AFFIX_ = true,
  PIP_ = true, HEROSTATE_ = true, OUTFIT_ = true, SCHOOL_ = true }
local STATUSES = { "running", "paused", "lost", "won", "faulted" }

-- The keys the UI shows for class: its name, placeable and three branch
-- names, every draft card's name and face, every node's name and face,
-- every Keep node's name and face, the abilities named apart
-- (Content.towerAbility), every card look's name and face
-- (Content.cardLook), the name and line of each counter the tower shows
-- (Content.pips) and the name of each tower state (Content.towerState), the
-- name of each outfit its hero may wear (Content.outfits; a class outfit
-- in each faction's version), the run statuses, the name and answer of each run
-- threat its content draws, and for each family pair it draws the starter
-- draft's title and the pair's own threat words (Content.pairLines), and the
-- name and tooltip of each affix its rules declare.
local function classKeys(class, content)
  local spec = Sim.compile(content)
  local keys = { "CLASS_" .. class, "BRANCH_" .. class .. "_1", "BRANCH_" .. class .. "_2", "BRANCH_" .. class .. "_3" }
  if spec.tower.placeable > 0 then keys[#keys + 1] = "PLACE_" .. class end
  for c = 1, spec.cardN do
    local card = spec.cards[c]
    if card.hidden == 0 then
      keys[#keys + 1] = "CARD_" .. card.id
      keys[#keys + 1] = "CARD_" .. card.id .. "_FACE"
    end
  end
  for i = 1, spec.nodeN do
    keys[#keys + 1] = "NODE_" .. class .. "_" .. spec.nodes[i].id
    keys[#keys + 1] = "NODE_" .. class .. "_" .. spec.nodes[i].id .. "_FACE"
  end
  for i = 1, spec.keepN do
    keys[#keys + 1] = "KEEP_" .. spec.keep[i].id
    keys[#keys + 1] = "KEEP_" .. spec.keep[i].id .. "_FACE"
  end
  for id in pairs(ns.Content.towerAbility[class] or {}) do keys[#keys + 1] = "ABILITY_" .. class .. "_" .. id end
  for id in pairs(ns.Content.cardLook[class] or {}) do
    keys[#keys + 1] = "LOOK_" .. class .. "_" .. id
    keys[#keys + 1] = "LOOK_" .. class .. "_" .. id .. "_FACE"
  end
  for _, e in ipairs(ns.Content.pips[class] or {}) do
    keys[#keys + 1] = "PIP_" .. class .. "_" .. e.ctr
    keys[#keys + 1] = "PIP_" .. class .. "_" .. e.ctr .. "_TIP"
  end
  for _, e in ipairs(ns.Content.towerState[class] or {}) do
    keys[#keys + 1] = "HEROSTATE_" .. class .. "_" .. (e.buff or e.card or e.kind)
  end
  for _, o in ipairs(ns.Content.outfits) do
    if o.class == class and o.faction then
      for faction in pairs(o.faction) do keys[#keys + 1] = "OUTFIT_" .. o.key .. "_" .. faction end
    elseif o.class == class or o.armour and o.armour == ns.Content.classArmour[class] then
      keys[#keys + 1] = "OUTFIT_" .. o.key
    end
  end
  for _, status in ipairs(STATUSES) do keys[#keys + 1] = "STATUS_" .. status end
  for t = 1, spec.threatN do
    keys[#keys + 1] = "THREAT_NAME_" .. t
    keys[#keys + 1] = "THREAT_ANSWER_" .. t
  end
  for a = 1, spec.affixN do
    keys[#keys + 1] = "AFFIX_" .. spec.affixes[a].id
    keys[#keys + 1] = "AFFIX_" .. spec.affixes[a].id .. "_TIP_FMT"
  end
  if spec.pairN > 1 then
    for p = 1, spec.pairN do
      local lines = assert(ns.Content.pairLines[p], class .. ": no starter words for family pair " .. p)
      keys[#keys + 1] = lines.title
      for t = 1, spec.threatN do
        if lines.threat and lines.threat[t] then
          keys[#keys + 1] = "THREAT_NAME_" .. lines.threat[t]
          keys[#keys + 1] = "THREAT_ANSWER_" .. lines.threat[t]
        end
      end
    end
  end
  return keys, spec
end

-- What one source file asks the locale table for: the literal keys it
-- reads (L.KEY, L["KEY"], a warning key), and the literal prefixes of the
-- keys it builds. Comments are skipped.
local function readsOf(src)
  local code, literals = Lint.strip(src)
  local keys, prefixes = {}, {}
  for key in code:gmatch("%f[%w_]L%.([%a_][%w_]*)") do keys[#keys + 1] = key end
  local at = {}
  for _, lit in ipairs(literals) do at[lit.pos] = lit end
  local pos = 1
  while true do
    local s, e = code:find("%f[%w_]L%[%s*", pos)
    if not s then break end
    local lit = at[e + 1]
    if lit and src:match("^[\"']" .. lit.text:gsub("%p", "%%%0") .. "[\"']%s*%]", e + 1) then
      keys[#keys + 1] = lit.text
    end
    pos = e + 1
  end
  for _, lit in ipairs(literals) do
    local after = lit.pos + #lit.text + 2
    if lit.text:match("^%u[%u_]*_$") and src:match("^%s*%.%.", after) then prefixes[#prefixes + 1] = lit.text end
  end
  for _, lit in ipairs(literals) do
    if src:sub(1, lit.pos - 1):match("[%.:]warn%(%s*$") then keys[#keys + 1] = lit.text end
  end
  return keys, prefixes
end

-- The addon's files outside Sim, Content and Locales, from the TOC.
local function shellFiles()
  local out = {}
  for _, rel in ipairs(Lint.addonFiles(T.readFile(T.root .. "/KeystoneKeep/KeystoneKeep.toc"))) do
    if rel:match("^UI/") or rel:match("^Core/") or rel:match("^Compat/") then out[#out + 1] = rel end
  end
  return out
end

test("strings: every string the UI shows for a class is set by a locale file", function()
  local set = T.localeKeys()
  local classes = 0
  for _, class in ipairs(ns.Content.classes) do
    local content = ns.Content.sets[class]
    if content then
      classes = classes + 1
      local keys, spec = classKeys(class, content)
      check(spec.tower.placeable > 0, class .. " has a placeable")
      local missing = {}
      for _, key in ipairs(keys) do
        if not set[key] then missing[#missing + 1] = key end
      end
      eq(table.concat(missing, " "), "", class .. ": keys no locale file sets")
    end
  end
  eq(classes, #ns.Content.classes, "every class has a set")
  for _, key in ipairs({ "ULTIMATE", "RANK_CHANGE_FMT", "SCHOOL_1", "SCHOOL_2", "SCHOOL_3", "SCHOOL_4",
    "SCHOOL_5", "SCHOOL_6", "SCHOOL_7", "SKIP_FMT", "SKIP", "DRAFT_STARTER", "DRAFT_RARE" }) do
    check(set[key], key .. " is set")
  end
end)

test("strings: a class's file sets an ability's own name only for the abilities Content.towerAbility names", function()
  local keys = T.localeKeys()
  local file = "Locales/enUS_Druid.lua"
  local content = ns.Content.sets.DRUID
  eq(table.concat(T.strayLocaleKeys("DRUID", content, keys, file), " "), "", "the Druid's file")
  check(keys.ABILITY_DRUID_9041 and keys.ABILITY_DRUID_9041.file == file, "Claw's own name is the Druid's")
  local copy = {}
  for k, v in pairs(keys) do copy[k] = v end
  -- Moonfire, an ability of the class that reads its card; an id of no
  -- ability; the Warrior's Intercept, another class's entry.
  for _, k in ipairs({ "ABILITY_DRUID_9023", "ABILITY_DRUID_99999", "ABILITY_WARRIOR_1003" }) do
    copy[k] = { text = "x", file = file }
  end
  eq(table.concat(T.strayLocaleKeys("DRUID", content, copy, file), " "),
    "ABILITY_DRUID_9023 ABILITY_DRUID_99999 ABILITY_WARRIOR_1003", "the strays")
end)

test("strings: every enemy look drawn as a token has its name, and no other kind has one", function()
  local set = T.localeKeys()
  local tokens, names = {}, {}
  for kind, v in pairs(ns.Content.visual) do
    if v.display and kind >= T.ROSTER_KINDS[1] and kind <= T.ROSTER_KINDS[2] then tokens[#tokens + 1] = kind end
  end
  for key in pairs(set) do
    local kind = tonumber(key:match("^ENEMY_(%d+)$") or "")
    if kind then names[#names + 1] = kind end
  end
  table.sort(tokens)
  table.sort(names)
  eq(table.concat(names, " "), table.concat(tokens, " "), "the ENEMY_ names are the enemy token looks' kinds")
  for _, kind in ipairs(tokens) do
    local text = set["ENEMY_" .. kind].text
    check(type(text) == "string" and #text > 0 and #text <= 20, ("ENEMY_%.0f: a name of 1 to 20 characters"):format(kind))
  end
  check(set.BOSS_NAME_FMT, "BOSS_NAME_FMT is set")
end)

-- A Keep node's name and face, within a card's limits: Keep nodes compile
-- to hidden cards, which the class tests' card check skips.
local KEEP_NAME_MAX, KEEP_FACE_MAX = 18, 42

test("strings: every Keep node's name and face fit a card's limits", function()
  local set = T.localeKeys()
  -- The fixture with the Keep.
  local withKeep = {}
  for k, v in pairs(ns.Content.fixture) do withKeep[k] = v end
  withKeep.keep = ns.Content.keepNodes
  local spec = Sim.compile(withKeep)
  check(spec.keepN >= 4, "the Keep's nodes: " .. spec.keepN)
  for i = 1, spec.keepN do
    local id = spec.keep[i].id
    local name, face = set["KEEP_" .. id], set["KEEP_" .. id .. "_FACE"]
    check(name and face, "KEEP_" .. id .. " has a name and a face")
    eq(name.file, "Locales/enUS.lua", "KEEP_" .. id .. "'s file")
    check(#name.text >= 1 and #name.text <= KEEP_NAME_MAX,
      ("KEEP_%.0f: name %q is empty or over %d characters"):format(id, name.text, KEEP_NAME_MAX))
    check(#face.text <= KEEP_FACE_MAX,
      ("KEEP_%.0f: face %q is over %d characters"):format(id, face.text, KEEP_FACE_MAX))
    check(face.text:match("^[%d%+%-]"), ("KEEP_%.0f: face %q starts with a number or a sign"):format(id, face.text))
  end
end)

test("strings: no UI, Core or Compat file reads a key that no locale file sets", function()
  local set = T.localeKeys()
  local files = shellFiles()
  check(#files >= 7, "the shell files: " .. #files)
  local missing, unknown, reads = {}, {}, 0
  for _, rel in ipairs(files) do
    local keys, prefixes = readsOf(T.readFile(T.root .. "/KeystoneKeep/" .. rel))
    reads = reads + #keys
    for _, key in ipairs(keys) do
      if not set[key] then missing[#missing + 1] = rel .. ": " .. key end
    end
    for _, prefix in ipairs(prefixes) do
      if not BUILT[prefix] and prefix ~= "SLASH_" then unknown[#unknown + 1] = rel .. ": " .. prefix end
    end
  end
  check(reads > 100, "keys read: " .. reads)
  eq(table.concat(missing, ", "), "", "keys no locale file sets")
  eq(table.concat(unknown, ", "), "", "built keys of a family the class check does not list")
end)

test("strings: the read scan finds each kind of read and skips comments", function()
  local src = table.concat({
    'local L = ns.L',
    'print(L.ONE, ns.L.TWO)',
    'f(L["THREE"], L[ \'FOUR\' ])',
    '-- L.NOT_A_READ',
    'g(L["NODE_" .. class .. "_" .. id], L[key])',
    'Client.warn("FIVE", path)',
    'local s = "L.NOT_EITHER"',
  }, "\n")
  local keys, prefixes = readsOf(src)
  table.sort(keys)
  eq(table.concat(keys, " "), "FIVE FOUR ONE THREE TWO", "the keys read")
  eq(table.concat(prefixes, " "), "NODE_", "the prefixes built")
end)
