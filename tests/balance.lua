-- Scripted players for headless balance runs: a picker chooses a draft
-- offer, and a run fires the ultimate once a boss stands and, with the
-- auto-placer, drops the placeable at the enemy nearest the tower each
-- time it is ready. Shared by tests/lib.lua, tests/run.lua,
-- tests/generic.lua, tests/feel.lua and the tools/balance.lua,
-- tools/bossalone.lua, tools/feel.lua and tools/gate.lua tools.
--
-- Pickers:
--   skip         the first starter, then always Skip
--   random       any card offer, uniformly (its own generator, by seed)
--   greedy       the card that fits the run best: Rank cards and cards of
--                the families it owns (a Rank card of the kit counts
--                with the family it owns most), then rarity
--   family1, family2, family3
--                that family's starter, then the Rank cards of its spells
--                and of the kit, its cards, neutral cards, another
--                family only when nothing else is offered. A class's
--                family names (its test options' families) work as well:
--                elemental, enhancement and restoration for the Shaman.
--   breadth      a random starter, then a random one of the offers it does
--                not own yet (not a Rank card), else any random offer;
--                never Skip
--   value        the offer a value table rates highest (Balance.valuePicker,
--                opts.values of Balance.play); never Skip
--   valueS1, valueS2, valueS3
--                that family's starter, then as value
--
-- The value table is a card-value table learned from logged random runs
-- (Balance.learnValues): how much more a run reached when it took an
-- offer than when it was offered it and took another, on a graded
-- outcome (the wave reached, WIN_OUTCOME for a win). tools/gate.lua logs
-- the runs, learns the tables and reads the gate rows from them.

local Balance = {}

Balance.LIMIT = 40000
Balance.PICKERS = { "skip", "random", "greedy", "family1", "family2", "family3" }

-- The family index a picker name stands for, or nil: familyN, or a name
-- in names (a class's family names, in family order).
function Balance.familyOf(name, names)
  local n = tonumber(name:match("^family(%d)$") or "")
  if n and n >= 1 and n <= 3 then return n end
  for i, other in ipairs(names or {}) do
    if other == name then return i end
  end
  return nil
end

local function familyCounts(w)
  local spec, picks = w.spec, w.card.picks
  local n = { [0] = 0, 0, 0, 0 }
  for c = 1, spec.cardN do
    local card = spec.cards[c]
    if picks[c] > 0 and card.kit == 0 then n[card.family] = n[card.family] + picks[c] end
  end
  return n
end

-- The offer with the highest score(card, rank), first on ties; 0 when
-- every score is below 0 or nothing is offered.
local function best(w, score)
  local d, spec = w.draft, w.spec
  local pick, top = 0, -1
  for i = 1, d.offerN do
    local s = score(spec.cards[d.card[i]], d.rank[i])
    if s > top then pick, top = i, s end
  end
  return pick
end

local function starter(w, family)
  local d, spec = w.draft, w.spec
  for i = 1, d.offerN do
    if spec.cards[d.card[i]].family == family then return i end
  end
  return 1
end

-- The family picker's score of an offer in a wave draft (the highest
-- wins, the first on ties): the Rank cards of the family's spells and of
-- the kit, then the family's cards, neutral cards, another
-- family's cards, each by rarity.
function Balance.familyScore(family, card, rank)
  if rank > 0 and (card.family == family or card.kit == 1) then return 30 end
  if card.family == family then return 20 + 2 * card.rarity end
  if card.family == 0 then return 10 + 2 * card.rarity end
  return card.rarity
end

-- The next number of a picker's generator (state.r), the one the random
-- picker draws from.
local function nextRand(state)
  state.r = (state.r * 16807) % 2147483647
  return state.r
end

-- The key an offer of the open draft goes by in draft logs and value
-- tables: the card id, "<id>:R" for a Rank card.
function Balance.offerKey(w, i)
  local id = tostring(w.spec.cards[w.draft.card[i]].id)
  if w.draft.rank[i] > 0 then return id .. ":R" end
  return id
end

-- The value picker of a value table (key -> value, the starter draft's
-- keys as "S:<key>"): the offer with the highest value, the first on
-- ties, never Skip. A wave draft's unknown key counts 0; a starter
-- draft's unknown key counts a value under 0.001 drawn from the run's
-- generator, so that a table that never saw a starter still opens with
-- some starter. With family, the starter draft takes that family's
-- starter instead (the value picker's own rule when none is offered).
function Balance.valuePicker(values, family)
  return function(w, state)
    local d, spec = w.draft, w.spec
    if family and d.n == 0 then
      for i = 1, d.offerN do
        if spec.cards[d.card[i]].family == family then return i end
      end
    end
    if d.offerN == 0 then return 0 end
    local pick, top = 0, nil
    for i = 1, d.offerN do
      local key = Balance.offerKey(w, i)
      if d.n == 0 then key = "S:" .. key end
      local v = values[key]
      if v == nil and d.n == 0 then v = (nextRand(state) % 1000) / 1e6 end
      v = v or 0
      if top == nil or v > top then pick, top = i, v end
    end
    return pick
  end
end

-- breadth: a random starter, then a random one of the offers not owned
-- yet (not a Rank card), else any random offer. The first draw is made
-- in every draft, so that the generator moves the same way whichever
-- offers the run owns.
local function breadth(w, state)
  local d = w.draft
  if d.offerN == 0 then return 0 end
  local i = 1 + nextRand(state) % d.offerN
  if d.n == 0 then return i end
  local new = {}
  for j = 1, d.offerN do
    if d.rank[j] == 0 and w.card.picks[d.card[j]] == 0 then new[#new + 1] = j end
  end
  if #new == 0 then return i end
  return new[1 + state.r % #new]
end

-- A picker is function(w, state) -> offer index (0: Skip); state is the
-- run's own table. names: the class's family names, if any; values: the
-- value table the value pickers read.
local function makePicker(name, names, values)
  if name == "skip" then
    return function(w)
      if w.draft.n == 0 then return 1 end
      return 0
    end
  elseif name == "random" then
    return function(w, state)
      state.r = (state.r * 16807) % 2147483647
      local n = w.draft.offerN
      if n == 0 then return 0 end
      return 1 + state.r % n
    end
  elseif name == "greedy" then
    return function(w)
      local fam = familyCounts(w)
      -- A Rank card of the kit serves every family: it counts with the
      -- family the run owns most.
      local most = fam[1]
      if fam[2] > most then most = fam[2] end
      if fam[3] > most then most = fam[3] end
      return best(w, function(card, rank)
        if rank > 0 and card.family == 0 then return 6 + 2 * most end
        if rank > 0 then return 6 + 2 * fam[card.family] end
        local s = 2 * card.rarity
        if card.family > 0 then s = s + 3 * fam[card.family] else s = s + 2 end
        return s
      end)
    end
  elseif name == "breadth" then
    return breadth
  end
  local forced = name:match("^valueS(%d)$")
  if name == "value" or forced then
    forced = tonumber(forced)
    if forced and (forced < 1 or forced > 3) then error("unknown picker " .. name) end
    if type(values) ~= "table" then error("picker " .. name .. " needs a value table") end
    return Balance.valuePicker(values, forced)
  end
  local family = Balance.familyOf(name, names)
  if not family then error("unknown picker " .. name) end
  return function(w)
    if w.draft.n == 0 then return starter(w, family) end
    return best(w, function(card, rank) return Balance.familyScore(family, card, rank) end)
  end
end
Balance.makePicker = makePicker

-- The part of a loadout { nodes, ult, keep, top } a run at keystone level
-- takes, trimmed as the game trims a profile's (Sim.Progress.header).
-- keep holds ranks in content order; top (default 0) is the highest
-- keystone level at which the profile has claimed a milestone, which
-- raises the Keep's cap to that level's when it is above the run's, and
-- is recorded as a claim of the class at that level.
function Balance.loadoutAt(Sim, class, loadout, level)
  local spec = Sim.compile(Sim.contentFor(class))
  local P = Sim.Progress
  local p = P.load(nil)
  local c = P.class(p, class)
  c.nodes, c.ult = loadout.nodes or 0, loadout.ult or 0
  if (loadout.top or 0) > 0 then c.claimed[loadout.top] = 1 end
  for i = 1, spec.keepN do p.keep.ranks[spec.keep[i].id] = (loadout.keep or {})[i] end
  local h = P.header(spec, p, class, level, 1)
  return { nodes = h.nodes, ult = h.ult, keep = h.keep }
end

-- The enemy nearest the tower (ties: the earlier in spawn order), or 0.
local function nearestEnemy(Sim, w)
  local ent, t = w.ent, w.towerSlot
  local best, bestD = 0, 0
  for i = 1, ent.orderN do
    local s = ent.order[i]
    if ent.alive[s] and ent.team[s] == Sim.World.TEAM_ENEMY then
      local dx, dy = ent.x[s] - ent.x[t], ent.y[s] - ent.y[t]
      local d = dx * dx + dy * dy
      if best == 0 or d < bestD then best, bestD = s, d end
    end
  end
  return best
end

-- The auto-placer: queues the placeable at the nearest enemy when its row
-- is ready. Returns true if it queued.
function Balance.autoPlace(Sim, w)
  local p = w.spec.tower.placeable
  if p == 0 then return false end
  local r = Sim.Trigger.rowOf(w, p)
  if r == 0 or w.abl.state[r] ~= Sim.World.ABL_ACTIVE or w.abl.acc[r] > 0 then return false end
  local s = nearestEnemy(Sim, w)
  if s == 0 then return false end
  return Sim.queueInput(w, "place", w.ent.x[s], w.ent.y[s])
end

-- Whether an elite enemy stands on the field.
local function eliteStands(Sim, w)
  local ent = w.ent
  for i = 1, ent.orderN do
    local s = ent.order[i]
    if ent.alive[s] and ent.team[s] == Sim.World.TEAM_ENEMY and Sim.Int.hasBit(ent.flags[s], Sim.Defs.FLAG_ELITE) then
      return true
    end
  end
  return false
end

-- The family a run steers to: N for picker familyN (or a family name),
-- otherwise the family of the most owned non-kit shown cards of a family
-- (the lowest on a tie), 0 when there is none.
local function steeredFamily(w, pickerName, names)
  local f = Balance.familyOf(pickerName, names)
  if f then return f end
  local spec, picks = w.spec, w.card.picks
  local n = { 0, 0, 0 }
  for c = 1, spec.cardN do
    local card = spec.cards[c]
    if picks[c] > 0 and card.kit == 0 and card.hidden == 0 and card.family > 0 then
      n[card.family] = n[card.family] + 1
    end
  end
  local best, top = 0, 0
  for k = 1, 3 do
    if n[k] > top then best, top = k, n[k] end
  end
  return best
end

-- The value a good wave offer reaches in a value table: the value at two
-- thirds of its wave keys, sorted (the bottom of its top third).
local goodOf = setmetatable({}, { __mode = "k" })
local function goodValue(values)
  local g = goodOf[values]
  if g then return g end
  local list = {}
  for k, v in pairs(values) do
    if type(k) == "string" and k:sub(1, 2) ~= "S:" and type(v) == "number" then list[#list + 1] = v end
  end
  table.sort(list)
  g = #list > 0 and list[math.max(1, math.ceil(#list * 2 / 3))] or 0
  goodOf[values] = g
  return g
end

-- The spending policy of opts.spend, in an open wave draft. Returns
-- "banish", i, "refresh" or nil.
-- A value picker with its table (values) spends by the table, as it
-- picks: while the best offer is under a good offer's value
-- (goodValue), it banishes the lowest-valued offer that is neither a
-- Rank card nor a kit card (the first on a tie) while a Banish is left,
-- else it refreshes while a Refresh is left. An unknown key counts 0.
-- Any other picker: with F the family the run steers to, banish the
-- first card of another family (not a Rank card or a kit card, and of
-- neither of F's families) while a Banish is left; else refresh while a
-- Refresh is left and no offer is good: a Rank card of a card of F or of
-- a kit card, or a card of F as its first or second family.
function Balance.spendChoice(w, pickerName, names, values)
  local d, spec = w.draft, w.spec
  if d.n == 0 then return nil end
  if values and pickerName:match("^value") then
    local best, worst, wj
    for j = 1, d.offerN do
      local v = values[Balance.offerKey(w, j)] or 0
      if best == nil or v > best then best = v end
      if d.rank[j] == 0 and spec.cards[d.card[j]].kit == 0 and (worst == nil or v < worst) then worst, wj = v, j end
    end
    if best == nil or best >= goodValue(values) then return nil end
    if d.banish > 0 and wj then return "banish", wj end
    if d.refresh > 0 then return "refresh" end
    return nil
  end
  local F = steeredFamily(w, pickerName, names)
  if F == 0 then return nil end
  if d.banish > 0 then
    for j = 1, d.offerN do
      local card = spec.cards[d.card[j]]
      if d.rank[j] == 0 and card.kit == 0 and card.family > 0 and card.family ~= F and card.family2 ~= F then
        return "banish", j
      end
    end
  end
  if d.refresh > 0 then
    for j = 1, d.offerN do
      local card = spec.cards[d.card[j]]
      if d.rank[j] > 0 and (card.family == F or card.kit == 1) then return nil end
      if d.rank[j] == 0 and (card.family == F or card.family2 == F) then return nil end
    end
    return "refresh"
  end
  return nil
end

-- Plays one run to its end, with loadout's nodes, ult and keep if given.
-- The ultimate fires once, as soon as an end boss stands; with
-- opts.ultFrom = N, also as soon as an elite stands from wave N on.
-- opts: place (true: the auto-placer drops the placeable), ultFrom, names
-- (the class's family names), spend (true: spend the run's Refresh and Banish
-- uses by Balance.spendChoice, one draft input a step, before each pick;
-- a refused one falls through to the pick), start(w) (called once with
-- the new world) and after(w) (called after each step and its events),
-- which watch the run and must not change it, values (the value table of
-- the value pickers), spec (the compiled set the run plays when it is not
-- the class's ranked one, as a Rush's), log (true: the run keeps its draft log and its
-- health trace) and endless (true: a win goes on into Endless, where the
-- ultimate fires once more as it does in the official run). Returns
-- { status, wave, tick, hp, picks, refreshes, banishes, world, wonAt },
-- wonAt being the tick a win ended on (nil for none), picks the card ids
-- taken (Rank cards as "id:rank") and refreshes and banishes the uses
-- spent; with log, also drafts, one { n, pick, keys } per pick in draft
-- order (n the draft number, 0 the starter draft; pick the offer index
-- taken, 0 a Skip; keys each offer's Balance.offerKey), and health, by
-- wave, the tower's health in percent of its maximum (rounded down) as
-- the draft after that wave opens (wave 0: the starter draft).
function Balance.play(Sim, class, pickerName, keystone, seed, loadout, opts)
  opts = opts or {}
  local ultFrom = opts.ultFrom
  local h = { seed = seed, keystone = keystone, class = class }
  if loadout then h.nodes, h.ult, h.keep = loadout.nodes, loadout.ult, loadout.keep end
  local w = Sim.newRun(h, opts.spec)
  local picker = makePicker(pickerName, opts.names, opts.values)
  local after = opts.after
  if opts.start then opts.start(w) end
  local state = { r = 1 + seed % 2147483646 }
  local picks = {}
  local drafts, health
  if opts.log then drafts, health = {}, {} end
  local ult = false
  local noop = function() end
  local wonAt
  while w.status == "running" and w.tick < Balance.LIMIT do
    local left
    if health and w.draft.open == 1 and health[w.wave] == nil then
      health[w.wave] = math.floor(100 * w.ent.hp[w.towerSlot] / w.ent.maxHp[w.towerSlot])
    end
    if w.draft.open == 1 then
      local kind, j
      if opts.spend then kind, j = Balance.spendChoice(w, pickerName, opts.names, opts.values) end
      -- A draft input taken waits for the step, which must spend a use (a
      -- draft does not advance the tick); a refused one falls through to
      -- the pick.
      if kind and Sim.queueInput(w, kind, j) then
        left = w.draft.refresh + w.draft.banish
      else
        local i = picker(w, state)
        if drafts then
          local keys = {}
          for j = 1, w.draft.offerN do keys[j] = Balance.offerKey(w, j) end
          drafts[#drafts + 1] = { n = w.draft.n, pick = i, keys = keys }
        end
        if i > 0 then
          local card, rank = w.spec.cards[w.draft.card[i]], w.draft.rank[i]
          picks[#picks + 1] = rank > 0 and (card.id .. ":" .. rank) or tostring(card.id)
        end
        Sim.queueInput(w, "pick", i)
      end
    else
      if not ult and (w.cache.bossN > 0 or (ultFrom and w.wave >= ultFrom and eliteStands(Sim, w))) then
        ult = Sim.queueInput(w, "ult")
      end
      if opts.place then Balance.autoPlace(Sim, w) end
    end
    Sim.step(w)
    if left and w.draft.refresh + w.draft.banish >= left then error("a draft input spent no use", 0) end
    Sim.drainEvents(w, noop)
    if after then after(w) end
    if w.status == "won" and wonAt == nil then
      wonAt = w.tick
      -- Endless takes its input at once and runs on.
      if opts.endless and Sim.queueInput(w, "endless") then ult = false end
    end
  end
  local refresh, banish = Sim.draftUses(w.spec, w.header)
  return {
    status = w.status, wave = w.wave, tick = w.tick, hp = w.ent.hp[w.towerSlot], picks = picks,
    refreshes = refresh - w.draft.refresh, banishes = banish - w.draft.banish, world = w,
    drafts = drafts, health = health, wonAt = wonAt,
  }
end

---------------------------------------------------------------------------
-- Draft logs, value tables and the gate's measures (tools/gate.lua).

-- The outcome a value table learns on: the wave a run ended on, and
-- WIN_OUTCOME, one past the last of the 20 waves, for a win. PRIOR shrinks
-- each mean toward the mean outcome of all the runs with that many
-- pseudo-runs, so that a key seen a few times stays near 0.
Balance.WIN_OUTCOME = 21
Balance.VALUE_PRIOR = 10

function Balance.outcome(status, wave)
  if status == "won" then return Balance.WIN_OUTCOME end
  return wave
end

-- A run's draft log line: "<i> <status> <wave> <draft> ...", one
-- "<n>/<pick>/<key>,<key>,..." a draft (Balance.play's drafts). i is the
-- run's seed index.
function Balance.logLine(i, r)
  local parts = {}
  for k, e in ipairs(r.drafts) do parts[k] = e.n .. "/" .. e.pick .. "/" .. table.concat(e.keys, ",") end
  return ("%d %s %d %s"):format(i, r.status, r.wave, table.concat(parts, " "))
end

-- The run a log line describes: { i, status, wave, drafts }; nil for a
-- line that is not one.
function Balance.parseLogLine(line)
  local fields = {}
  for f in line:gmatch("%S+") do fields[#fields + 1] = f end
  local i, wave = tonumber(fields[1] or ""), tonumber(fields[3] or "")
  if not i or not wave or not fields[2] then return nil end
  local drafts = {}
  for k = 4, #fields do
    local n, pick, keys = fields[k]:match("^(%d+)/(%d+)/(.*)$")
    if not n then return nil end
    local list = {}
    for key in keys:gmatch("[^,]+") do list[#list + 1] = key end
    drafts[#drafts + 1] = { n = tonumber(n), pick = tonumber(pick), keys = list }
  end
  return { i = i, status = fields[2], wave = wave, drafts = drafts }
end

-- The value table of runs (each { status, wave, drafts }, as a log line
-- reads): for every key offered, effect = (sum of y picked + PRIOR m) /
-- (times picked + PRIOR) - (sum of y offered and not picked + PRIOR m) /
-- (times not picked + PRIOR), y a run's outcome and m the mean outcome of
-- the runs; a starter draft's keys go as "S:<key>". Returns the rows,
-- sorted by effect, then key, both descending, each { key, effect, value,
-- picked, notPicked }, value being the effect rounded to 4 decimals (the
-- number the table's text holds, which the value pickers read, so that a
-- table read back from its text plays as the one learned); then m and the
-- number of runs.
function Balance.learnValues(runs)
  local pickedY, pickedN, otherY, otherN = {}, {}, {}, {}
  local keys, seen = {}, {}
  local count, total = 0, 0
  for _, r in ipairs(runs) do
    local y = Balance.outcome(r.status, r.wave)
    count, total = count + 1, total + y
    for _, e in ipairs(r.drafts) do
      for j, k in ipairs(e.keys) do
        local key = e.n == 0 and ("S:" .. k) or k
        if not seen[key] then seen[key], keys[#keys + 1] = true, key end
        if j == e.pick then
          pickedN[key], pickedY[key] = (pickedN[key] or 0) + 1, (pickedY[key] or 0) + y
        else
          otherN[key], otherY[key] = (otherN[key] or 0) + 1, (otherY[key] or 0) + y
        end
      end
    end
  end
  if count == 0 then error("no runs to learn from", 0) end
  local mean, prior = total / count, Balance.VALUE_PRIOR
  local rows = {}
  for _, key in ipairs(keys) do
    local a = ((pickedY[key] or 0) + prior * mean) / ((pickedN[key] or 0) + prior)
    local b = ((otherY[key] or 0) + prior * mean) / ((otherN[key] or 0) + prior)
    local effect = a - b
    rows[#rows + 1] = {
      key = key, effect = effect, value = tonumber(("%.4f"):format(effect)),
      picked = pickedN[key] or 0, notPicked = otherN[key] or 0,
    }
  end
  table.sort(rows, function(x, y)
    if x.effect ~= y.effect then return x.effect > y.effect end
    return x.key > y.key
  end)
  return rows, mean, count
end

-- A value table's text: one line "<key> <effect, 4 decimals> <picked>
-- <not picked>" a row, in row order.
function Balance.tableText(rows)
  local out = {}
  for k, r in ipairs(rows) do out[k] = ("%s %.4f %.0f %.0f\n"):format(r.key, r.effect, r.picked, r.notPicked) end
  return table.concat(out)
end

-- The value table (key -> value) a table's text holds: each line's first
-- two fields.
function Balance.parseTable(text)
  local t = {}
  for line in text:gmatch("[^\n]+") do
    local k, v = line:match("^(%S+)%s+(%S+)")
    if k then t[k] = tonumber(v) end
  end
  return t
end

-- The value table of learned rows (Balance.learnValues).
function Balance.valuesOf(rows)
  local t = {}
  for _, r in ipairs(rows) do t[r.key] = r.value end
  return t
end

-- The cards of a compiled set by id, as a log key names them.
function Balance.cardsById(spec)
  local t = {}
  for c = 1, spec.cardN do t[tostring(spec.cards[c].id)] = spec.cards[c] end
  return t
end

local function keyCard(byId, key)
  local rank = key:sub(-2) == ":R"
  return byId[rank and key:sub(1, -3) or key], rank
end

-- What the gate reads from one logged run (a parsed log line), byId being
-- Balance.cardsById: { starter = the starter key taken (nil: none),
-- family = its family, set = the non-Rank card ids taken (id -> true),
-- mix = the wave picks by kind { same, other, neutral, kit } (same: of
-- the starter's family; kit: a kit card's Rank card), agree and drafts =
-- the wave drafts in which the pick is the one the starter family's
-- picker would take from the same offers, out of the wave drafts with
-- offers, and byFamily = the non-Rank, non-kit cards taken per family }.
function Balance.readRun(byId, rec)
  local out = { set = {}, mix = { same = 0, other = 0, neutral = 0, kit = 0 }, agree = 0, drafts = 0, byFamily = {} }
  for _, e in ipairs(rec.drafts) do
    local key = e.pick > 0 and e.keys[e.pick] or nil
    local card, rank
    if key then card, rank = keyCard(byId, key) end
    if e.n == 0 then
      if key then out.starter, out.family = key, card and card.family end
    elseif #e.keys > 0 and out.family then
      local top, best = -1, 0
      for j, k in ipairs(e.keys) do
        local c, r = keyCard(byId, k)
        if not c then error("no card " .. k .. " in the set", 0) end
        local s = Balance.familyScore(out.family, c, r and 1 or 0)
        if s > top then best, top = j, s end
      end
      out.drafts = out.drafts + 1
      if best == e.pick then out.agree = out.agree + 1 end
    end
    if card then
      if not rank then
        out.set[key] = true
        if card.kit == 0 and card.family > 0 then out.byFamily[card.family] = (out.byFamily[card.family] or 0) + 1 end
      end
      if e.n > 0 then
        local m = out.mix
        if card.kit == 1 then m.kit = m.kit + 1
        elseif card.family == 0 then m.neutral = m.neutral + 1
        elseif card.family == out.family then m.same = m.same + 1
        else m.other = m.other + 1 end
      end
    end
  end
  return out
end

-- Whether a read run (Balance.readRun) holds at least n non-Rank cards of
-- one family other than its starter's (neutral and kit cards not
-- counted).
function Balance.crossesFamilies(run, n)
  for f, k in pairs(run.byFamily) do
    if f ~= run.family and k >= n then return true end
  end
  return false
end

-- The Jaccard index of two sets (key -> true): shared over either; 1 for
-- two empty sets.
function Balance.jaccard(a, b)
  local both, either = 0, 0
  for k in pairs(a) do
    either = either + 1
    if b[k] then both = both + 1 end
  end
  for k in pairs(b) do
    if not a[k] then either = either + 1 end
  end
  if either == 0 then return 1 end
  return both / either
end

-- The mean Jaccard index over every pair of a list of sets; nil for
-- fewer than two.
function Balance.meanJaccard(sets)
  local sum, n = 0, 0
  for i = 1, #sets do
    for j = i + 1, #sets do
      sum, n = sum + Balance.jaccard(sets[i], sets[j]), n + 1
    end
  end
  if n == 0 then return nil end
  return sum / n
end

-- A set's text: its keys sorted, comma-separated, so that equal sets read
-- the same.
function Balance.setText(set)
  local keys = {}
  for k in pairs(set) do keys[#keys + 1] = k end
  table.sort(keys)
  return table.concat(keys, ",")
end

-- The number of different sets in a list of sets.
function Balance.distinctSets(sets)
  local seen, n = {}, 0
  for _, s in ipairs(sets) do
    local text = Balance.setText(s)
    if not seen[text] then seen[text], n = true, n + 1 end
  end
  return n
end

-- The keys present in at least share (0-1) of a list of sets, sorted;
-- nil for an empty list.
function Balance.coreOf(sets, share)
  if #sets == 0 then return nil end
  local count = {}
  for _, s in ipairs(sets) do
    for k in pairs(s) do count[k] = (count[k] or 0) + 1 end
  end
  local out = {}
  for k, n in pairs(count) do
    if n >= share * #sets then out[#out + 1] = k end
  end
  table.sort(out)
  return out
end

-- The median of a list of numbers: the middle one, or the mean of the two
-- middle ones for an even count; nil for an empty list.
function Balance.trueMedian(values)
  local t = {}
  for i, v in ipairs(values) do t[i] = v end
  if #t == 0 then return nil end
  table.sort(t)
  local m = math.floor((#t + 1) / 2)
  if #t % 2 == 1 then return t[m] end
  return (t[m] + t[m + 1]) / 2
end

-- Whether 100 a / an <= 100 b / bn + c (rates in percent of win counts,
-- c in points), on integers, so that a threshold is met or missed
-- exactly.
function Balance.rateAtMost(a, an, b, bn, c)
  return 100 * a * bn <= 100 * b * an + c * an * bn
end

-- Whether 100 a / an >= 100 b / bn + c, as rateAtMost.
function Balance.rateAtLeast(a, an, b, bn, c)
  return 100 * a * bn >= 100 * b * an + c * an * bn
end

-- G3's floor for each forced starter, in percent, unless a class's gate
-- rules set one of its own.
Balance.G3_FLOOR = 20

-- G8, the gate's report cells split by run threat (reported, not gated).
-- A threat's cells are read once it has at least G8_RUNS report runs; it
-- then holds when every value cell is G8.valueMin-valueMax%, every random
-- cell at most randomMax% and every skip median end wave skipMin-skipMax.
Balance.G8_RUNS = 200
Balance.G8 = { valueMin = 25, valueMax = 60, randomMax = 10, skipMin = 8, skipMax = 14 }

-- What the gate holds a level to, in percent: random's most wins (G1), the
-- value picker's band (G2) and its placed reading, each forced starter's
-- most (G7) and the threat and pair cells' limits (G8, G9).
Balance.TARGET = { randomMax = 10, valueMin = 30, valueMax = 50, placedMin = 35, placedMax = 45, starterMax = 50,
  distinct = 95,
  g8 = Balance.G8 }
-- A level the rules ease (keystoneEase) is the way in, not yet hard: a
-- planned player with nothing bought is meant to win most runs there, a
-- careless one some of them. Twice the wins repeat more card sets, so
-- distinct, the percent of G6's wins whose set is its own, is lower.
Balance.EASED_TARGET = { randomMax = 35, valueMin = 60, valueMax = 95, placedMin = 80, placedMax = 90, starterMax = 95,
  distinct = 90, g8 = { valueMin = 60, valueMax = 95, randomMax = 35, skipMin = 8, skipMax = 14 } }

function Balance.target(spec, keystone)
  return spec.keystoneEase[keystone] and Balance.EASED_TARGET or Balance.TARGET
end

-- The report's cells by a draw on each run's seed (its threat or its
-- family pair): drawOf(i) is run i's, 1 to n, and what names the draw in
-- an error. Returns the rows (threatCells describes them) and whether
-- every draw has at least least runs.
local function drawCells(cells, n, drawOf, what, least)
  local rows, of = {}, {}
  for t = 1, n do
    rows[t] = { n = 0, random = 0, values = {}, value = 0, valueN = 0, forced = {}, ends = {} }
    for k = 1, #cells.values do rows[t].values[k] = 0 end
    for f = 1, #cells.forced do rows[t].forced[f] = 0 end
  end
  local function rowOf(i)
    if of[i] == nil then
      local t = drawOf(i)
      if rows[t] == nil then error(("run %d: %s %s out of 1-%d"):format(i, what, tostring(t), n), 0) end
      of[i] = t
    end
    return rows[of[i]]
  end
  for _, r in ipairs(cells.random) do
    local row = rowOf(r.i)
    row.n = row.n + 1
    if r.status == "won" then row.random = row.random + 1 end
  end
  for k, cell in ipairs(cells.values) do
    for _, r in ipairs(cell) do
      local row = rowOf(r.i)
      row.valueN = row.valueN + 1
      if r.status == "won" then
        row.values[k] = row.values[k] + 1
        row.value = row.value + 1
      end
    end
  end
  for f, cell in ipairs(cells.forced) do
    for _, r in ipairs(cell) do
      local row = rowOf(r.i)
      if r.status == "won" then row.forced[f] = row.forced[f] + 1 end
    end
  end
  for _, r in ipairs(cells.skip) do
    local row = rowOf(r.i)
    if r.status ~= "won" then row.ends[#row.ends + 1] = r.wave end
  end
  local read = n > 0
  for t = 1, n do
    rows[t].median = Balance.trueMedian(rows[t].ends)
    if rows[t].n < least then read = false end
  end
  return rows, read
end

-- The report's cells by threat. cells: random, skip, values (the value
-- cells, one a table), forced (valueS1 to valueS3), each a list of runs
-- { i, status, wave }; threatN: the set's threats; threatOf(i): run i's
-- threat, 1 to threatN. Returns per threat t { n, random, values (wins a
-- value cell), value (their sum), valueN (n times the value cells),
-- forced (wins a forced cell), ends (the skip losses' end waves), median
-- }, and whether every threat has G8_RUNS runs.
function Balance.threatCells(cells, threatN, threatOf)
  return drawCells(cells, threatN, threatOf, "threat", Balance.G8_RUNS)
end

-- G9, the report's cells by family pair (reported, not gated): as
-- threatCells, per pair, pairOf(i) being run i's pair, 1 to pairN; read
-- once every pair has G9_RUNS runs. A pair's row holds by G8's limits
-- (Balance.threatHolds).
Balance.G9_RUNS = 200
function Balance.pairCells(cells, pairN, pairOf)
  return drawCells(cells, pairN, pairOf, "pair", Balance.G9_RUNS)
end

local function pct(a, n)
  if n == 0 then return "-" end
  return ("%.1f%%"):format(100 * a / n)
end

-- The gate report's two G9 lines from pairCells' rows and read: per
-- pair, its report runs, random's and value's wins and skip's median end
-- wave, the value cells' spread and whether every pair holds G8's
-- limits; then, for information, each forced starter's wins per pair and
-- the best on each (Balance.starterTarget).
function Balance.pairLines(rows, read, g)
  g = g or Balance.G8
  local holds, top, low = true, nil, nil
  local parts = {}
  for p, r in ipairs(rows) do
    holds = holds and Balance.threatHolds(r, g)
    if r.valueN > 0 then
      local v = 100 * r.value / r.valueN
      top, low = math.max(top or v, v), math.min(low or v, v)
    end
    parts[#parts + 1] = ("pair %d n %d: random %d/%d %s, value %d/%d %s, skip median end wave %s"):format(p, r.n,
      r.random, r.n, pct(r.random, r.n), r.value, r.valueN, pct(r.value, r.valueN),
      r.median and ("%.1f"):format(r.median) or "-")
  end
  local verdict
  if not read then
    verdict = ("not read: under %d runs a pair"):format(Balance.G9_RUNS)
  else
    verdict = holds and "pass" or "FAIL"
  end
  local first = ("G9 pairs (reported, not gated): %s; value spread %s points; value %d-%d%%, random at most %d%%, skip median end wave %d-%d on every pair: %s\n")
    :format(table.concat(parts, "; "), top and ("%.1f"):format(top - low) or "-", g.valueMin, g.valueMax, g.randomMax,
      g.skipMin, g.skipMax, verdict)
  local target, best = Balance.starterTarget(rows)
  parts = {}
  for p, r in ipairs(rows) do
    local cells, names = {}, {}
    for f = 1, 3 do cells[f] = ("valueS%d %d/%d %s"):format(f, r.forced[f], r.n, pct(r.forced[f], r.n)) end
    for k, f in ipairs(best[p]) do names[k] = "valueS" .. f end
    parts[#parts + 1] = ("pair %d: %s, best %s"):format(p, table.concat(cells, ", "), table.concat(names, " and "))
  end
  local second = ("G9 starters by pair (information): %s; each starter the best or within 5 points of it on a pair, none the best on every pair: %s\n")
    :format(table.concat(parts, "; "), target and "yes" or "no")
  return first .. second
end

-- Whether threat row r holds the limits g (default G8's).
function Balance.threatHolds(r, g)
  g = g or Balance.G8
  return r.valueN > 0 and Balance.rateAtLeast(r.value, r.valueN, 0, 1, g.valueMin)
    and Balance.rateAtMost(r.value, r.valueN, 0, 1, g.valueMax)
    and r.n > 0 and Balance.rateAtMost(r.random, r.n, 0, 1, g.randomMax)
    and r.median ~= nil and r.median >= g.skipMin and r.median <= g.skipMax
end

-- The starter target read literally, for information: every forced
-- starter is the best or within 5 points of the best on at least one
-- threat, and none is the best on every threat. Returns it and, per
-- threat, the best starters' indices.
function Balance.starterTarget(rows)
  local best, near, onAll = {}, {}, {}
  local starters = rows[1] and #rows[1].forced or 0
  for f = 1, starters do near[f], onAll[f] = false, true end
  for t, r in ipairs(rows) do
    local top = 0
    for f = 1, starters do top = math.max(top, r.forced[f]) end
    best[t] = {}
    for f = 1, starters do
      if r.forced[f] == top then best[t][#best[t] + 1] = f else onAll[f] = false end
      if r.n > 0 and Balance.rateAtLeast(r.forced[f], r.n, top, r.n, -5) then near[f] = true end
    end
  end
  local ok = starters > 0
  for f = 1, starters do
    if not near[f] or onAll[f] then ok = false end
  end
  return ok, best
end

-- A class's gate rules (the gate option of its test options), checked:
--   floors   { [family] = percent }: G3's floor for that family's forced
--            starter in place of G3_FLOOR, a whole percent 0-100
--   crossOn  { family, ... }: G6's cross-family part is gated on the wins
--            whose starter is of these families, and only reported on the
--            others' (without it, gated on every win)
-- Returns { floors = { [family] = percent }, crossOn = { [family] = true }
-- or nil }; nil rules are none. Raises on a key or a value it does not
-- take, so that a misspelt rule cannot leave a row read as written.
function Balance.gateRules(rules)
  local out = { floors = {} }
  if rules == nil then return out end
  if type(rules) ~= "table" then error("gate: the rules are a table", 0) end
  local function family(f, where)
    if f ~= 1 and f ~= 2 and f ~= 3 then error(("gate.%s: no family %s"):format(where, tostring(f)), 0) end
    return f
  end
  for k, v in pairs(rules) do
    if k == "floors" then
      if type(v) ~= "table" then error("gate.floors: a table { [family] = percent }", 0) end
      for f, pct in pairs(v) do
        family(f, "floors")
        if type(pct) ~= "number" or pct ~= math.floor(pct) or pct < 0 or pct > 100 then
          error(("gate.floors[%d]: a whole percent 0-100, not %s"):format(f, tostring(pct)), 0)
        end
        out.floors[f] = pct
      end
    elseif k == "crossOn" then
      if type(v) ~= "table" or #v == 0 then error("gate.crossOn: a list of families", 0) end
      out.crossOn = {}
      for i, f in pairs(v) do
        if type(i) ~= "number" or i < 1 or i > #v or i ~= math.floor(i) then
          error("gate.crossOn: a list of families", 0)
        end
        if out.crossOn[family(f, "crossOn")] then error(("gate.crossOn: family %d twice"):format(f), 0) end
        out.crossOn[f] = true
      end
    else
      error("gate: unknown rule " .. tostring(k), 0)
    end
  end
  return out
end

---------------------------------------------------------------------------
-- Boss alone: how long each family takes to kill the boss on its own.

-- Keystone level of the boss-alone run: the last level before the
-- affixes, which start at 6 (docs/design.md, "Keystone levels"). The boss
-- stands at the scale of the wave that brings it, with no affix on top.
Balance.BOSS_KEYSTONE = 5
-- The keystone tools/bossalone.lua measures at when it is asked for another
-- level (nil: BOSS_KEYSTONE). Only a report: the pinned references stay at
-- BOSS_KEYSTONE.
Balance.bossKeystone = nil
Balance.BOSS_SEEDS = { 101, 202, 303, 404, 505 }
-- The reference each family's time is read against, per end boss of
-- Content.roster (keyed by kind): the median, over every family of the
-- nine classes, of the family's median ticks to kill that boss alone
-- (tools/bossalone.lua all 5 prints it as "the read"). It is fixed here,
-- so that one class's tuning never moves another's reference. A family
-- past BOSS_SPREAD times it is reported, never failed. A boss with no
-- entry is measured with no reference.
Balance.BOSS_REFERENCE = {
  [65] = 1071, [82] = 1071, [116] = 1071, [133] = 1071, -- Ramstein, Captain Greenskin, King Gordok, Lord Kazzak
  [66] = 1037, [83] = 1037, [100] = 1037, -- Aku'mai, Edwin VanCleef, Hogger
}
Balance.BOSS_SPREAD = 1.5
-- The boss-alone tower's health: enough that no boss kills it, so the run
-- measures the time to kill the boss.
Balance.BOSS_TOWER_HP = 2000000
-- The margin run (Balance.bossMargin) keeps the class's real tower
-- standing: whenever its health ends a step under MARGIN_FLOOR_BP of its
-- maximum, it gets back half its maximum, counted as lost. Gates within a
-- step see the health the step left, so an hpBelow gate above the floor
-- opens as in play; one at or under it opens only when a step's damage
-- takes the tower that low.
Balance.MARGIN_FLOOR_BP = 1000
-- The fields of a wave, of a wave's alternative and of a group that
-- Balance.bosses reads: it raises on any other, so that a wave format it
-- does not know cannot hide a boss from it. An alternative's pair is
-- read as no restriction, and a group's enemies as each of its kinds:
-- the bosses are those of every pair.
Balance.WAVE_FIELDS = { at = true, scale = true, groups = true, alts = true }
Balance.ALT_FIELDS = { groups = true, pair = true }
Balance.GROUP_FIELDS = {
  enemy = true, count = true, every = true, delay = true, pack = true, rows = true, arc = true, turn = true,
  counts = true, enemies = true,
}

-- Group g's kind under family pair p: its enemy, or enemies[p] when it
-- names one kind a pair.
local function kindUnder(g, p)
  if g.enemies ~= nil then return g.enemies[p] end
  return g.enemy
end

-- Whether group g brings kind under some pair.
local function brings(g, kind)
  if g.enemies == nil then return g.enemy == kind end
  for _, k in ipairs(g.enemies) do
    if k == kind then return true end
  end
  return false
end

-- A wave's group lists: its groups, or each of its alternatives' groups
-- in alternative order.
local function groupLists(wave)
  if wave.alts == nil then return { wave.groups or {} } end
  local out = {}
  for a, set in ipairs(wave.alts) do out[a] = set.groups or {} end
  return out
end
Balance.groupLists = groupLists

local function checkGroups(groups, where)
  for j, g in ipairs(groups) do
    for k in pairs(g) do
      if not Balance.GROUP_FIELDS[k] then
        error(("%s group %d: Balance.bosses does not read %s"):format(where, j, tostring(k)), 0)
      end
    end
  end
end

local function checkWaves(content)
  for i, wave in ipairs(content.waves) do
    for k in pairs(wave) do
      if not Balance.WAVE_FIELDS[k] then error(("wave %d: Balance.bosses does not read %s"):format(i, tostring(k)), 0) end
    end
    if wave.alts == nil then
      checkGroups(wave.groups or {}, ("wave %d"):format(i))
    else
      for a, set in ipairs(wave.alts) do
        for k in pairs(set) do
          if not Balance.ALT_FIELDS[k] then
            error(("wave %d alternative %d: Balance.bosses does not read %s"):format(i, a, tostring(k)), 0)
          end
        end
        checkGroups(set.groups or {}, ("wave %d alternative %d"):format(i, a))
      end
    end
  end
end

-- The bosses of a content's own roster that its waves bring, in roster
-- order: { kind, scale }, kind an enemy with the boss flag, scale in bp
-- the scale of the first of the content's waves that holds it, in its
-- groups or in any of its alternatives, under any family pair (10000
-- when the wave sets none). The boss-alone run reads Balance.endBosses
-- instead, which puts each end boss at the last wave's scale. A boss no
-- wave holds is left out. Raises when none is left, and on a wave,
-- alternative or group field outside WAVE_FIELDS, ALT_FIELDS and
-- GROUP_FIELDS.
function Balance.bosses(Sim, content)
  checkWaves(content)
  local out = {}
  for _, e in ipairs(content.enemies) do
    if Sim.Int.hasBit(e.flags or 0, Sim.Defs.FLAG_BOSS) then
      local scale
      for _, wave in ipairs(content.waves) do
        for _, groups in ipairs(groupLists(wave)) do
          for _, g in ipairs(groups) do
            if not scale and brings(g, e.kind) then
              scale = wave.scale or 10000
            end
          end
        end
      end
      if scale then out[#out + 1] = { kind = e.kind, scale = scale } end
    end
  end
  if #out == 0 then error("no wave holds a boss") end
  return out
end

-- The run's end bosses among Balance.bosses: the first boss of each of
-- the last wave's group lists (its groups, or each of its alternatives
-- in turn), in group order, each boss once, in the order they first
-- come; the first of the list when the last wave brings none. On
-- content that declares family pairs, a list's first boss under each
-- pair it belongs to (every pair, or its alternative's pair), pair by
-- pair, and each boss found lists those pairs in order (pairs). Each
-- end boss stands at the last wave's scale (10000 when it sets none),
-- where every pair it lists meets it, even when a wave before brings it
-- under another pair; the first of the list keeps its own wave's.
function Balance.endBosses(Sim, content)
  local list = Balance.bosses(Sim, content)
  local last = content.waves[#content.waves]
  local pairN = content.rules and content.rules.pairs or 0
  local out, seen = {}, {}
  for a, groups in ipairs(last and groupLists(last) or {}) do
    local own = last.alts and last.alts[a].pair
    for p = 1, math.max(pairN, 1) do
      local found
      if own == nil or own == p then
        for _, g in ipairs(groups) do
          local kind = kindUnder(g, p)
          for _, b in ipairs(list) do
            if not found and b.kind == kind then found = b end
          end
        end
      end
      if found and not seen[found.kind] then
        seen[found.kind] = true
        found.scale = last.scale or 10000
        out[#out + 1] = found
      end
      if found and pairN > 0 then
        found.pairs = found.pairs or {}
        local has = false
        for _, q in ipairs(found.pairs) do
          if q == p then has = true end
        end
        if not has then
          found.pairs[#found.pairs + 1] = p
          table.sort(found.pairs)
        end
      end
    end
  end
  if #out == 0 then out[1] = list[1] end
  return out
end

-- The run's one end boss (Balance.endBosses). Raises when the content
-- has several, so that no caller measures one of them for all.
function Balance.endBoss(Sim, content)
  local ends = Balance.endBosses(Sim, content)
  if #ends > 1 then
    error(("%d end bosses: measure each of Balance.endBosses"):format(#ends), 0)
  end
  return ends[1]
end

-- The scale in bp of the first wave that holds the content's boss of
-- that kind (nil: its first boss), as Balance.bosses reads it; the
-- boss-alone run's scale is Balance.endBosses'.
function Balance.bossScale(Sim, content, kind)
  for _, b in ipairs(Balance.bosses(Sim, content)) do
    if kind == nil or b.kind == kind then return b.scale end
  end
  error("no wave holds the boss " .. tostring(kind))
end

local function copy(v)
  if type(v) ~= "table" then return v end
  local t = {}
  for k, item in pairs(v) do t[k] = copy(item) end
  return t
end

-- Content played under family pair p alone, for the tools: a copy of
-- content whose rules declare no pairs, each group naming its kind under
-- p (enemy in place of enemies), and each wave whose alternatives list
-- pairs keeping only p's (those listing p or none), in list order, none
-- listing a pair. A run of seed s on the copy plays as a run of seed s on
-- content that drew p: the same threat, the same alternative on every
-- wave (renumbered where the alternatives list pairs), the same spawns,
-- the same drafts. Its content hash is its own. Raises on content without
-- pairs, on p outside 1 to its pairs, and on a wave that holds one
-- alternative for p: the copy's wave would hold groups, and a wave
-- without alternatives draws nothing as it starts, so its spawns would
-- not be content's.
function Balance.pairContent(content, p)
  local n = content.rules and content.rules.pairs or 0
  if n == 0 then error("the content declares no family pairs", 0) end
  if type(p) ~= "number" or p ~= math.floor(p) or p < 1 or p > n then
    error(("pair %s is not 1 to %d"):format(tostring(p), n), 0)
  end
  local c = copy(content)
  c.rules.pairs = nil
  local function project(groups)
    for _, g in ipairs(groups or {}) do
      if g.enemies ~= nil then g.enemy, g.enemies = g.enemies[p], nil end
    end
  end
  for w, wave in ipairs(c.waves) do
    if wave.alts == nil then
      project(wave.groups)
    else
      local kept, listed = {}, false
      for _, set in ipairs(wave.alts) do
        if set.pair ~= nil then listed = true end
        if set.pair == nil or set.pair == p then
          set.pair = nil
          project(set.groups)
          kept[#kept + 1] = set
        end
      end
      if listed and #kept < 2 then
        error(("wave %d holds one alternative for pair %d"):format(w, p), 0)
      end
      wave.alts = kept
    end
  end
  return c
end

-- A copy of content whose rules.affixes are rows (a list of affix rows,
-- as Content/Roster.lua declares them; nil or empty: none). Rows may carry
-- a keystoneSteps table that replaces the rules' own; without one the
-- content's stands. The copy's content hash is its own, so its runs never
-- mix with the content's in an outdir, and its cells are the content's
-- seed for seed where no affix is active.
function Balance.affixContent(content, rows)
  if type(rows) ~= "table" then error("affix rows must be a table", 0) end
  local c = copy(content)
  local list = {}
  for i, row in ipairs(rows) do list[i] = copy(row) end
  c.rules.affixes = list
  if rows.keystoneSteps ~= nil then c.rules.keystoneSteps = copy(rows.keystoneSteps) end
  return c
end

-- The tree node family f's ultimate sits on: the first node of branch f
-- with an ultimate, or nil.
function Balance.ultimateNode(content, f)
  for _, node in ipairs(content.tree or {}) do
    if node.branch == f and node.ultimate then return node end
  end
  return nil
end

-- The boss-alone content of a class's set for family f: the tree and the
-- Keep gone, every card open, the family's ultimate the tower's own, a
-- tower of hp health (by default BOSS_TOWER_HP, which does not fall), and
-- one wave of boss alone at its scale, boss being one of the set's
-- Balance.bosses. With withNode, the tree keeps the
-- node the family's ultimate sits on, alone and bought first, so a run
-- that owns it (bossAlone's and bossMargin's node) takes the ultimate
-- from it with the node's own rows.
function Balance.bossContent(content, boss, f, hp, withNode)
  local c = copy(content)
  local node = Balance.ultimateNode(content, f)
  c.tree, c.keep = nil, nil
  for _, card in ipairs(c.cards) do card.node = nil end
  if withNode and node then
    c.tree = { copy(node) }
    c.tree[1].after = nil
  else
    c.tower.ultimate = node and node.ultimate
  end
  c.tower.hp = hp or Balance.BOSS_TOWER_HP
  c.rules.rareDraft, c.rules.pointsPerLevel = nil, nil
  c.waves = { { at = 0, scale = boss.scale, groups = { { enemy = boss.kind, count = 1, every = 1, delay = 0 } } } }
  return c
end

local function ownCard(Sim, w, c, rank)
  local d = w.draft
  d.open, d.offerN, d.card[1], d.rank[1] = 1, 1, c, rank or 0
  if not Sim.Draft.pick(w, 1) then error("could not take card " .. w.spec.cards[c].id) end
end

-- Gives w family f's build: its starter, then its cards in card order
-- (spells up to the spell slots, one card per slot, talents at their pick
-- limit), every spell and the base attack at their top rank (at most
-- IV). A card is taken only when the draft could offer it to the build so
-- far (Draft.valid: its needs, gate and excludes); card order is passed
-- over again until a pass takes nothing, so a card whose tag a later card
-- brings still joins. support: card ids left out.
function Balance.bossBuild(Sim, w, f, support)
  local spec, picks, d = w.spec, w.card.picks, w.draft
  local skip = {}
  for _, id in ipairs(support or {}) do skip[id] = true end
  local D = Sim.Defs
  local slots = {}
  local order = {}
  for c = 1, spec.cardN do
    local card = spec.cards[c]
    if card.starter == 1 and card.family == f then table.insert(order, 1, c) else order[#order + 1] = c end
  end
  -- Past the starter draft, so Draft.valid judges a card as a later
  -- draft would.
  local draftN = d.n
  local function valid(c)
    if d.n == 0 and spec.cards[c].starter == 0 then d.n = 1 end
    return Sim.Draft.valid(w, c, 0)
  end
  local taken = true
  while taken do
    taken = false
    for _, c in ipairs(order) do
      local card = spec.cards[c]
      if card.hidden == 0 and card.kit == 0 and card.family == f and not skip[card.id] and valid(c) then
        if card.kind == D.CARD_SPELL and card.ward > 0 then
          if not slots[card.elem] then
            slots[card.elem] = true
            ownCard(Sim, w, c)
            taken = true
          end
        else
          ownCard(Sim, w, c)
          taken = true
          while valid(c) do ownCard(Sim, w, c) end
        end
      end
    end
  end
  d.n = draftN
  for c = 1, spec.cardN do
    local card = spec.cards[c]
    if card.kind == D.CARD_SPELL and picks[c] > 0 then
      for r = 2, math.min(card.maxRank, 4) do ownCard(Sim, w, c, r) end
    end
  end
end

-- Whether a boss stands at the tower: alive and done walking to it.
local function bossAtTower(Sim, w)
  local ent = w.ent
  for i = 1, ent.orderN do
    local s = ent.order[i]
    if ent.alive[s] and Sim.Int.hasBit(ent.flags[s], Sim.Defs.FLAG_BOSS) and ent.dist[s] <= ent.stop[s] then
      return true
    end
  end
  return false
end

-- Runs the boss-alone set named class against family f's build, with the
-- ultimate fired as soon as the boss stands and the auto-placer on, until
-- the run ends or LIMIT; after(w) runs after each step. node: the id of a
-- tree node the run owns and takes its ultimate from (nil: none). With
-- atTower, the ultimate waits until the boss stands at the tower, so that
-- a pulse with a radius reaches it. Returns the world.
function Balance.bossRun(Sim, class, f, seed, support, after, node, atTower)
  local h = { seed = seed, keystone = Balance.bossKeystone or Balance.BOSS_KEYSTONE, class = class }
  if node then h.nodes, h.ult = 2 ^ (node - 1), node end
  local w = Sim.newRun(h)
  Balance.bossBuild(Sim, w, f, support)
  local ult = false
  local noop = function() end
  while w.status == "running" and w.tick < Balance.LIMIT do
    if not ult and w.cache.bossN > 0 and (not atTower or bossAtTower(Sim, w)) then ult = Sim.queueInput(w, "ult") end
    Balance.autoPlace(Sim, w)
    Sim.step(w)
    Sim.drainEvents(w, noop)
    if after then after(w) end
  end
  return w
end

-- Ticks the boss takes to die on its own against family f of the set
-- named class (made by bossContent with its default tower), with the
-- ultimate fired as soon as the boss stands and the auto-placer on; nil
-- if it outlives LIMIT. node: the ultimate node a set made withNode
-- keeps; atTower: as for bossRun.
function Balance.bossAlone(Sim, class, f, seed, support, node, atTower)
  local w = Balance.bossRun(Sim, class, f, seed, support, nil, node, atTower)
  if w.status ~= "won" then return nil end
  return w.tick
end

-- The boss-alone margin of family f against the set named class, made by
-- bossContent with the class's real tower health: the same build and
-- boss as bossAlone, with the tower kept standing (MARGIN_FLOOR_BP). Its
-- heals, shields sized from its health, health costs and hpBelow gates
-- then work as in play. The margin is the time the boss would need to
-- kill the tower, at the net health per tick it lost, over the time the
-- run took to kill the boss: the tower's maximum health over the health
-- the kill cost it, topped-up health included; math.huge when it lost
-- none. Returns the margin, the health lost, the tower's maximum health
-- and the ticks to kill; nil if the boss outlives LIMIT or the tower
-- falls between two top-ups. node and atTower: as for bossAlone.
function Balance.bossMargin(Sim, class, f, seed, support, node, atTower)
  local topped = 0
  local w = Balance.bossRun(Sim, class, f, seed, support, function(w)
    local t = w.towerSlot
    local maxHp = w.ent.maxHp[t]
    if w.status == "running" and w.ent.hp[t] * 10000 < maxHp * Balance.MARGIN_FLOOR_BP then
      local add = math.floor(maxHp / 2)
      w.ent.hp[t] = w.ent.hp[t] + add
      topped = topped + add
    end
  end, node, atTower)
  if w.status ~= "won" then return nil end
  local t = w.towerSlot
  local maxHp = w.ent.maxHp[t]
  local lost = topped + maxHp - w.ent.hp[t]
  if lost <= 0 then return math.huge, lost, maxHp, w.tick end
  return maxHp / lost, lost, maxHp, w.tick
end

-- Family f of class against the boss with the tree node its ultimate sits
-- on owned, over the first seedN of BOSS_SEEDS: the median ticks to kill
-- (bossAlone) and the median margin against the class's real tower
-- (bossMargin), with the ultimate fired as soon as the boss stands, or
-- with atTower once it stands at the tower, against boss (one of the
-- set's Balance.bosses; nil: its one end boss, Balance.endBoss, which
-- raises on a set with several). Content is the namespace's (its
-- sets); it adds two sets there, <class>_NODE<f> and
-- <class>_NODEREAL<f>. Returns the median margin, the median
-- ticks and the node; nil when no node of the family holds an ultimate.
function Balance.nodeMargins(Sim, Content, class, f, seedN, support, atTower, boss)
  local content = Content.sets[class]
  local node = Balance.ultimateNode(content, f)
  if not node then return nil end
  boss = boss or Balance.endBoss(Sim, content)
  local aloneSet, realSet = class .. "_NODE" .. f, class .. "_NODEREAL" .. f
  Content.sets[aloneSet] = Balance.bossContent(content, boss, f, nil, true)
  Content.sets[realSet] = Balance.bossContent(content, boss, f, content.tower.hp, true)
  local margins, times = {}, {}
  for i = 1, seedN do
    local seed = Balance.BOSS_SEEDS[i]
    times[i] = Balance.bossAlone(Sim, aloneSet, f, seed, support, node.id, atTower)
    margins[i] = Balance.bossMargin(Sim, realSet, f, seed, support, node.id, atTower)
  end
  return Balance.median(margins, seedN), Balance.median(times, seedN), node
end

-- The median of a list of numbers (the lower middle one for an even
-- count); nil when a value is nil or the list is empty.
function Balance.median(values, n)
  local t = {}
  for i = 1, n do
    if values[i] == nil then return nil end
    t[i] = values[i]
  end
  if n == 0 then return nil end
  table.sort(t, function(a, b) return a < b end)
  return t[math.floor((n + 1) / 2)]
end

-- tools/bossalone.lua's report (that file describes it) for the class
-- sets named in classes, Content being the namespace's: seedN seeds per
-- family, the node lines with withNode. optionsOf(class) gives a class's
-- test options (families, support); write takes each piece of text. The
-- bosses are each set's Balance.endBosses, each read against its
-- BOSS_REFERENCE entry. It adds the sets it measures with to
-- Content.sets, each named after its class. Returns the read: per end
-- boss kind, in the order first measured, { kind, median, n, past }: the
-- median of the n family medians measured against it (a family with no
-- median, one of its seeds past LIMIT, counts as the slowest; nil when
-- that is the median),
-- and how many of them lie past BOSS_SPREAD times its reference.
function Balance.bossAloneReport(Sim, Content, classes, optionsOf, seedN, withNode, write)
  local function ticks(t) return t and ("%d ticks (%.1f s)"):format(t, t / 20) or "none" end
  -- A margin: none lost when the tower lost no health; - when there is
  -- none (a seed's boss outlives LIMIT or the tower falls between two
  -- top-ups).
  local function margin(m)
    if m == nil then return "-" end
    if m == math.huge then return "none lost" end
    return ("%.2f"):format(m)
  end
  if Balance.bossKeystone and Balance.bossKeystone ~= Balance.BOSS_KEYSTONE then
    write(("keystone %d with its affixes; the references below are the keystone %d medians, shown for comparison, past x%.1f reported\n")
      :format(Balance.bossKeystone, Balance.BOSS_KEYSTONE, Balance.BOSS_SPREAD))
  else
    write(("keystone %d, no affix; each end boss's reference is its pinned median, past x%.1f reported\n")
      :format(Balance.BOSS_KEYSTONE, Balance.BOSS_SPREAD))
  end
  local read, byKind = {}, {}
  for _, class in ipairs(classes) do
    local options = optionsOf(class)
    local names = options.families or {}
    local hp = Content.sets[class].tower.hp
    write(("\n%s, tower %d health, Armor %d\n"):format(class, hp, Content.sets[class].tower.armor or 0))
    local bosses = Balance.endBosses(Sim, Content.sets[class])
    for _, boss in ipairs(bosses) do
      local ref = Balance.BOSS_REFERENCE[boss.kind]
      local r = byKind[boss.kind]
      if not r then
        r = { kind = boss.kind, times = {}, n = 0, past = 0 }
        byKind[boss.kind] = r
        read[#read + 1] = r
      end
      local medians = {}
      local marginLines = {}
      local suffix = #bosses > 1 and ("_" .. boss.kind) or ""
      write(("  boss kind %d, wave scale %d bp%s, reference %s\n"):format(boss.kind, boss.scale,
        boss.pairs and (", pairs " .. table.concat(boss.pairs, ", ")) or "", ticks(ref)))
      for f = 1, 3 do
        local set = class .. "_BOSS" .. f .. suffix
        Content.sets[set] = Balance.bossContent(Content.sets[class], boss, f)
        local real = class .. "_REAL" .. f .. suffix
        Content.sets[real] = Balance.bossContent(Content.sets[class], boss, f, hp)
        local times = {}
        local cells = {}
        local margins = {}
        for i = 1, seedN do
          times[i] = Balance.bossAlone(Sim, set, f, Balance.BOSS_SEEDS[i], options.support)
          cells[i] = times[i] and ("%6d"):format(times[i]) or "     -"
          margins[i] = Balance.bossMargin(Sim, real, f, Balance.BOSS_SEEDS[i], options.support)
        end
        local mm = Balance.median(margins, seedN)
        marginLines[f] = ("  %-12s margin %s%s"):format(names[f] or ("family" .. f), margin(mm),
          (mm and mm < 1) and "  the real tower falls first" or "")
        if withNode then
          local parts = {}
          for k, atTower in ipairs({ false, true }) do
            local m2, t2, node = Balance.nodeMargins(Sim, Content, class, f, seedN, options.support, atTower, boss)
            if not node then break end
            parts[k] = ("%s: margin %s, median %s ticks%s"):format(
              atTower and "fired at the tower" or ("node %d"):format(node.id),
              margin(m2), t2 and ("%d"):format(t2) or "-",
              t2 and ref and (", x%.2f"):format(t2 / ref) or "")
          end
          marginLines[f] = marginLines[f] .. "\n" .. ("%-15s"):format("") ..
            (#parts > 0 and table.concat(parts, "; ") or "no ultimate node")
        end
        local m = Balance.median(times, seedN)
        medians[f] = m
        r.n = r.n + 1
        r.times[r.n] = m or math.huge
        local ratio, flag = "", ""
        if ref then
          local x = (m or math.huge) / ref
          if m then ratio = (" x%.2f"):format(x) end
          if x > Balance.BOSS_SPREAD then
            flag = ("  past x%.1f"):format(Balance.BOSS_SPREAD)
            r.past = r.past + 1
          end
        end
        write(("  %-12s %s   median %s ticks (%s s)%s%s\n"):format(names[f] or ("family" .. f),
          table.concat(cells, " "), m and ("%6d"):format(m) or "     -", m and ("%.1f"):format(m / 20) or "-",
          ratio, flag))
      end
      local m = Balance.median(medians, 3)
      write(("  median of the families: %s ticks\n"):format(m and ("%d"):format(m) or "-"))
      for f = 1, 3 do write(marginLines[f] .. "\n") end
    end
  end
  write("\nthe read, per end boss: the median of the families measured\n")
  for _, r in ipairs(read) do
    local m = Balance.median(r.times, r.n)
    if m == math.huge then m = nil end
    r.median, r.times = m, nil
    local ref = Balance.BOSS_REFERENCE[r.kind]
    write(("  kind %d: %s over %d families, reference %s, %d past x%.1f\n"):format(r.kind, ticks(m), r.n,
      ticks(ref), r.past, Balance.BOSS_SPREAD))
  end
  return read
end

return Balance
