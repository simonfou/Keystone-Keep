-- Scripted players for headless balance runs: a picker chooses a draft
-- offer, and a run fires the ultimate once a boss stands and uses no other
-- active. Shared by tests/run.lua and tools/balance.lua.
--
-- Pickers:
--   skip         the first starter, then always Skip
--   random       any card offer, uniformly (its own generator, by seed)
--   greedy       the card that fits the run best: Rank cards and cards of
--                the families it owns, then rarity
--   elemental, enhancement, restoration
--                that family's starter, then the Rank cards of its spells
--                and of the base attack, its cards, neutral cards, another
--                family only when nothing else is offered

local Balance = {}

Balance.LIMIT = 40000
Balance.FAMILIES = { elemental = 1, enhancement = 2, restoration = 3 }
Balance.PICKERS = { "skip", "random", "greedy", "elemental", "enhancement", "restoration" }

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

-- A picker is function(w, state) -> offer index (0: Skip); state is the
-- run's own table.
local function makePicker(name)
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
      return best(w, function(card, rank)
        if rank > 0 then return 6 + 2 * fam[card.family] end
        local s = 2 * card.rarity
        if card.family > 0 then s = s + 3 * fam[card.family] else s = s + 2 end
        return s
      end)
    end
  end
  local family = Balance.FAMILIES[name]
  if not family then error("unknown picker " .. name) end
  return function(w)
    if w.draft.n == 0 then return starter(w, family) end
    return best(w, function(card, rank)
      -- Rank cards of the family's spells and of the base attack first.
      if rank > 0 and (card.family == family or card.kit == 1) then return 30 end
      if card.family == family then return 20 + 2 * card.rarity end
      if card.family == 0 then return 10 + 2 * card.rarity end
      return card.rarity
    end)
  end
end
Balance.makePicker = makePicker

-- The part of a loadout { nodes, ult, keep } a run at keystone level
-- takes, trimmed as the game trims a profile's (Sim.Progress.header).
-- keep holds ranks in content order.
function Balance.loadoutAt(Sim, class, loadout, level)
  local spec = Sim.compile(Sim.contentFor(class))
  local P = Sim.Progress
  local p = P.load(nil)
  local c = P.class(p, class)
  c.nodes, c.ult = loadout.nodes or 0, loadout.ult or 0
  for i = 1, spec.keepN do p.keep.ranks[spec.keep[i].id] = (loadout.keep or {})[i] end
  local h = P.header(spec, p, class, level, 1)
  return { nodes = h.nodes, ult = h.ult, keep = h.keep }
end

-- Plays one run to its end, with loadout's nodes, ult and keep if given.
-- Returns { status, wave, tick, hp, picks }, picks being the card ids
-- taken (Rank cards as "id:rank").
function Balance.play(Sim, class, pickerName, keystone, seed, loadout)
  local h = { seed = seed, keystone = keystone, class = class }
  if loadout then h.nodes, h.ult, h.keep = loadout.nodes, loadout.ult, loadout.keep end
  local w = Sim.newRun(h)
  local picker = makePicker(pickerName)
  local state = { r = 1 + seed % 2147483646 }
  local picks = {}
  local ult = false
  local noop = function() end
  while w.status == "running" and w.tick < Balance.LIMIT do
    if w.draft.open == 1 then
      local i = picker(w, state)
      if i > 0 then
        local card, rank = w.spec.cards[w.draft.card[i]], w.draft.rank[i]
        picks[#picks + 1] = rank > 0 and (card.id .. ":" .. rank) or tostring(card.id)
      end
      Sim.queueInput(w, "pick", i)
    elseif not ult and w.cache.bossN > 0 then
      ult = Sim.queueInput(w, "ult")
    end
    Sim.step(w)
    Sim.drainEvents(w, noop)
  end
  return { status = w.status, wave = w.wave, tick = w.tick, hp = w.ent.hp[w.towerSlot], picks = picks, world = w }
end

return Balance
