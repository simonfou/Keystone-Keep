local addonName, ns = ...

-- Cards and the draft.
--
-- A run whose content has starter cards opens on the starter draft: every
-- starter card, in card order, and no Skip. After that a draft opens when
-- the next tick starts a wave, so after every wave but the last (in
-- Endless, up to the wave before the enrage's), with only Skip when no
-- card is eligible. An open draft freezes the run: step() applies only
-- the draft's inputs (a pick, a Refresh, a Banish), the pending rally
-- bolsters and death spawns, so an unattended run advances at most one
-- wave.
--
-- An offer is up to rules.offers cards, drawn by weight without
-- replacement from the DRAFT substream of that draft, never two with the
-- same icon. A card's weight is its rarity's, times familyWeight when the
-- run owns a card of its family or of its second family (kit cards aside;
-- a card with two families counts for both). The draft after wave
-- rules.rareDraft draws its first offer among the Rare or better cards
-- (a Rank card counts as Common) when any is eligible. Eligible cards:
--   - a Spell card not owned: a slot card always (it replaces the ward
--     of its slot and keeps the slot's rank, up to its own top rank), a
--     starting slot card included once another card replaced it, a
--     grouped card while its group has a free place, any other only while
--     a spell slot is free;
--   - the Rank card of an owned spell below its top rank (Common, the
--     spell's family and icon), kit cards included: a run owns them from
--     the start, for the Rank cards of the tower's own abilities or of a
--     starting slot ward, and they take no slot; never for the card of a
--     slot ward that grows instead;
--   - a Talent or Stat card below its pick limit, whose needs (a tag, a
--     card) the run owns (a Talent's own abilities join on its first pick;
--     the run's ultimate, and a placeable a node unlocks, count for a tag
--     only in a run that has them); a grouped Talent while its group has
--     a free place;
--   - only once the run owns the tree node a card names, and a non-kit
--     card of the family its needsFamily names; a card bound to a slot
--     only while a ward holds that slot;
--   - and no card excluded by an owned one.
-- An owned slot card always holds its slot: the card a new one replaces,
-- a starting slot card included, is no longer owned, so it offers no Rank
-- card and counts for no needs or exclusions until it is drafted back. So
-- are the cards bound to that slot: their effects leave with the old ward
-- and its pets, and the draft can offer them again for the new one. A
-- card whose ward resets the slot's rank starts it at 1.
-- A grouped card never takes a spell slot, and nothing replaces it: a
-- full group offers no more of its cards.
-- The hidden cards of tree and Keep nodes are never offered, and neither
-- is a banned card or a Rank card of one.
--
-- Refresh and Banish: the run starts with the uses its Keep ranks give
-- (Sim.draftUses), spent in wave drafts only, never in the starter draft.
-- A Refresh deals a whole new draft that shows none of the icons shown
-- just before it; it needs a full draft shown and at least rules.offers
-- other icons among the eligible cards and Rank cards, so it always deals
-- a full draft. A Banish bans offer i's card for the rest of the run (a
-- Rank card bans its spell's later Rank cards; the ranks owned stay),
-- then deals a whole new draft without spending a Refresh: never the
-- banished card's icon, and none of the icons shown just before while at
-- least rules.offers other icons are left; with fewer, it may deal the
-- other shown cards again and be shorter. Either one draws on the
-- draft's own DRAFT substream, after its deal, and leaves the draft open.
-- Within one draft the offer count and the uses left never grow, nor do
-- the other icons left while the draft is full, so what an input needs
-- can only shrink as the draft's earlier inputs apply.
-- A pick that changes the tower's max health changes its health by as
-- much; its Armor follows its modifiers too. Skip restores rules.skipHealBp of the tower's health.

local Sim = ns.Sim
local Int = Sim.Int
local Rng = Sim.Rng
local World = Sim.World
local Defs = Sim.Defs
local Mods = Sim.Mods
local Trigger = Sim.Trigger
local Abil = Sim.Abil
local Ally = Sim.Ally
local Endless = Sim.Endless
local hasBit = Int.hasBit
local bp = Int.bp

local Draft = {}
Sim.Draft = Draft

-- The tower's row of ability spec a, or 0.
local function towerRow(world, a)
  local abl, t = world.abl, world.towerSlot
  for r = 1, abl.n do
    if abl.state[r] ~= 0 and abl.spec[r] == a and abl.owner[r] == t then return r end
  end
  return 0
end

-- The rank of spell card c, or 0 when the run does not own it. An owned
-- slot card holds its slot and has the slot's rank.
function Draft.rank(world, c)
  if world.card.picks[c] == 0 then return 0 end
  local card = world.spec.cards[c]
  if card.ward > 0 then return world.elem.rank[card.elem] end
  local r = towerRow(world, card.abilities[1])
  if r == 0 then return 0 end
  return world.abl.rank[r]
end

local function spellsOwned(world)
  local spec, picks = world.spec, world.card.picks
  local n = 0
  for c = 1, spec.cardN do
    local card = spec.cards[c]
    if picks[c] > 0 and card.kind == Defs.CARD_SPELL and card.ward == 0 and card.kit == 0 and card.group == 0 then
      n = n + 1
    end
  end
  return n
end

-- Whether the run owns a non-kit card of family f, as its first or second.
local function familyOwned(world, f)
  local spec, picks = world.spec, world.card.picks
  for c = 1, spec.cardN do
    local card = spec.cards[c]
    if picks[c] > 0 and card.kit == 0 and (card.family == f or card.family2 == f) then return true end
  end
  return false
end

-- Whether group g holds fewer owned cards than its places.
local function groupFree(world, g)
  local spec, picks = world.spec, world.card.picks
  local n = 0
  for c = 1, spec.cardN do
    if picks[c] > 0 and spec.cards[c].group == g then n = n + 1 end
  end
  return n < spec.tower.groups[g]
end

-- weight times familyWeight when the run owns either of the card's
-- families.
local function familyWeighted(world, card, weight)
  if (card.family > 0 and familyOwned(world, card.family))
    or (card.family2 > 0 and familyOwned(world, card.family2)) then
    return weight * world.spec.familyWeight
  end
  return weight
end

local function tagOwned(world, tag)
  local spec = world.spec
  if hasBit(spec.tower.tags, tag) then return true end
  -- From the header, not the cache: a restore checks offers before it
  -- builds the cache.
  local u = Sim.ultimateOf(spec, world.header)
  if u > 0 and hasBit(spec.abilities[u].tags, tag) then return true end
  local p = spec.tower.placeable
  if p > 0 and spec.placeGated == 1 and hasBit(spec.abilities[p].tags, tag)
    and Sim.ownsPlaceable(spec, world.header) then
    return true
  end
  for c = 1, spec.cardN do
    if hasBit(spec.cards[c].tags, tag) and world.card.picks[c] > 0 then return true end
  end
  return false
end

local function excluded(world, card)
  for i = 1, card.excludeN do
    if world.card.picks[card.excludes[i]] > 0 then return true end
  end
  return false
end

local function weightOf(world, card)
  return familyWeighted(world, card, world.spec.rarityWeight[card.rarity])
end

local function addCand(cand, c, rank, weight)
  local n = cand.n + 1
  cand.n = n
  cand.card[n] = c
  cand.rank[n] = rank
  cand.weight[n] = weight
end

local function eligible(world, c, slotFree)
  local spec = world.spec
  local card = spec.cards[c]
  return card.hidden == 0 and world.card.banned[c] == 0 and world.card.picks[c] < card.maxPicks
    and not excluded(world, card)
    and (card.gate == 0 or world.card.picks[spec.nodes[card.gate].card] > 0)
    and (card.needs == 0 or tagOwned(world, card.needs))
    and (card.needsCard == 0 or world.card.picks[card.needsCard] > 0)
    and (card.needsFamily == 0 or familyOwned(world, card.needsFamily))
    and (card.group == 0 or groupFree(world, card.group))
    and (card.bound == 0 or world.elem.spec[card.bound] > 0)
    and (card.kind ~= Defs.CARD_SPELL or card.ward > 0 or card.group > 0 or slotFree)
end

-- The rank spell card c's Rank card raises it to, or 0 when it has none
-- (a banned card has none).
local function nextRank(world, c)
  local card = world.spec.cards[c]
  if card.kind ~= Defs.CARD_SPELL or card.noRanks == 1 or world.card.banned[c] == 1 then return 0 end
  local rank = Draft.rank(world, c)
  if rank > 0 and rank < card.maxRank then return rank + 1 end
  return 0
end

-- The tower's max health from its modifiers, from 1 to Defs.MAX_HP.
function Draft.maxHealth(world)
  return Int.clamp(Int.bp(world.spec.tower.hp, Defs.BP + Mods.sum(world, Defs.M_MAX_HP, 0, 0)), 1, Defs.MAX_HP)
end

-- The tower's Armor from its modifiers, from 0 to 100000.
function Draft.armor(world)
  return Int.clamp(world.spec.tower.armor + Mods.sum(world, Defs.M_ARMOR, 0, 0), 0, 100000)
end

-- Sets the tower's max health and Armor from its modifiers; its health
-- moves by as much as the maximum did, never below 1.
function Draft.towerHealth(world)
  local ent, t = world.ent, world.towerSlot
  ent.armor[t] = Draft.armor(world)
  local max = Draft.maxHealth(world)
  local hp = ent.hp[t] + max - ent.maxHp[t]
  if hp < 1 then hp = 1 end
  if hp > max then hp = max end
  ent.maxHp[t] = max
  ent.hp[t] = hp
end

-- Whether card c (rank 0) or its Rank card to rank can be offered now. The
-- starter draft offers the starter cards only.
function Draft.valid(world, c, rank)
  local spec = world.spec
  if world.draft.n == 0 then return rank == 0 and spec.cards[c].starter == 1 and world.card.picks[c] == 0 end
  if rank > 0 then return rank == nextRank(world, c) end
  return eligible(world, c, spellsOwned(world) < spec.tower.spellSlots)
end

-- Fills cache.cand with the eligible cards, in card order, each card
-- before its Rank card.
local function candidates(world)
  local spec = world.spec
  local cand = world.cache.cand
  cand.n = 0
  local slotFree = spellsOwned(world) < spec.tower.spellSlots
  for c = 1, spec.cardN do
    local card = spec.cards[c]
    if eligible(world, c, slotFree) then addCand(cand, c, 0, weightOf(world, card)) end
    local rank = nextRank(world, c)
    if rank > 0 then addCand(cand, c, rank, familyWeighted(world, card, spec.rarityWeight[1])) end
  end
  return cand.n
end

local function clearOffers(d)
  for i = 1, World.OFFER_MAX do
    d.card[i] = 0
    d.rank[i] = 0
  end
  d.offerN = 0
end

-- Candidate j's rarity: a Rank card is Common.
local function rarityOf(spec, cand, j)
  if cand.rank[j] > 0 then return 1 end
  return spec.cards[cand.card[j]].rarity
end

-- The weight left on candidates of rarity minR or more.
local function weightFrom(spec, cand, minR)
  local total = 0
  for j = 1, cand.n do
    if rarityOf(spec, cand, j) >= minR then total = total + cand.weight[j] end
  end
  return total
end

-- Draws the offers of draft k from stream h. The rare draft's first offer
-- comes from the Rare or better candidates when any is left.
local function deal(world, h, k)
  local spec, d, cand = world.spec, world.draft, world.cache.cand
  local weight = cand.weight
  local n = 0
  for _ = 1, spec.offers do
    local minR = 1
    if n == 0 and k == spec.rareDraft and weightFrom(spec, cand, Defs.RARE) > 0 then minR = Defs.RARE end
    local total = weightFrom(spec, cand, minR)
    if total == 0 then break end
    local r = Rng.below(world, h, total)
    local j = 1
    while rarityOf(spec, cand, j) < minR or r >= weight[j] do
      if rarityOf(spec, cand, j) >= minR then r = r - weight[j] end
      j = j + 1
    end
    n = n + 1
    d.card[n] = cand.card[j]
    d.rank[n] = cand.rank[j]
    local icon = spec.cards[cand.card[j]].icon
    for i = 1, cand.n do
      if spec.cards[cand.card[i]].icon == icon then weight[i] = 0 end
    end
  end
  d.offerN = n
end

local function opened(world, k)
  local d = world.draft
  d.open = 1
  d.n = k
  World.pushEvent(world, "draft", k, d.offerN, 0, 0, 0)
end

-- Opens the starter draft of a new run. Returns true if it opened.
function Draft.start(world)
  local spec, d = world.spec, world.draft
  clearOffers(d)
  for c = 1, spec.cardN do
    if spec.cards[c].starter == 1 then
      d.offerN = d.offerN + 1
      d.card[d.offerN] = c
    end
  end
  if d.offerN == 0 then return false end
  opened(world, 0)
  return true
end

-- Opens the draft after wave k; with no eligible card it offers only Skip.
-- Returns true if any card was offered.
function Draft.open(world, k)
  local d = world.draft
  clearOffers(d)
  if candidates(world) > 0 then deal(world, Rng.find(world, Rng.DRAFT, k), k) end
  opened(world, k)
  return d.offerN > 0
end

-- Whether icon is the icon of a shown offer.
local function shownIcon(world, icon)
  local spec, d = world.spec, world.draft
  for i = 1, d.offerN do
    if spec.cards[d.card[i]].icon == icon then return true end
  end
  return false
end

-- Scratch for counting distinct icons, up to rules.offers of them: never
-- saved, and reset by every count.
local seen = {}
for i = 1, World.OFFER_MAX do seen[i] = 0 end
local seenN = 0

-- Whether icon is shown by no offer and not counted yet; counts it if so.
local function countNew(world, icon)
  if shownIcon(world, icon) then return false end
  for i = 1, seenN do
    if seen[i] == icon then return false end
  end
  seenN = seenN + 1
  seen[seenN] = icon
  return true
end

-- Whether a refresh can be taken now: an open wave draft that shows
-- rules.offers offers, a Refresh left, and at least rules.offers distinct
-- icons that no shown offer has among the eligible cards and the Rank
-- cards that can come. Reads the world only.
function Draft.canRefresh(world)
  local spec, d = world.spec, world.draft
  if d.open ~= 1 or d.n == 0 or d.refresh <= 0 or d.offerN ~= spec.offers then return false end
  seenN = 0
  local slotFree = spellsOwned(world) < spec.tower.spellSlots
  for c = 1, spec.cardN do
    if (eligible(world, c, slotFree) or nextRank(world, c) > 0) and countNew(world, spec.cards[c].icon) then
      if seenN >= spec.offers then return true end
    end
  end
  return false
end

-- Whether offer i (1 .. offerN) of an open wave draft can be banished now.
function Draft.canBanish(world, i)
  local d = world.draft
  return d.open == 1 and d.n > 0 and d.banish > 0 and Int.isInt(i) and i >= 1 and i <= d.offerN
end

-- Deals a whole new draft in place of the shown one, from the draft's own
-- DRAFT substream: no card with the icon of banished (0: none), and none
-- with a shown offer's icon while at least rules.offers other icons are
-- left among the candidates.
local function redeal(world, banished)
  local spec, d = world.spec, world.draft
  candidates(world)
  local cand = world.cache.cand
  local weight = cand.weight
  seenN = 0
  for j = 1, cand.n do
    local icon = spec.cards[cand.card[j]].icon
    if icon == banished then
      weight[j] = 0
    elseif seenN < spec.offers then
      countNew(world, icon)
    end
  end
  if seenN >= spec.offers then
    for j = 1, cand.n do
      if shownIcon(world, spec.cards[cand.card[j]].icon) then weight[j] = 0 end
    end
  end
  clearOffers(d)
  deal(world, Rng.find(world, Rng.DRAFT, d.n), d.n)
end

-- Spends a Refresh on the open wave draft: deals a new full draft with
-- none of the icons shown. Returns true if it did.
function Draft.refresh(world)
  if not Draft.canRefresh(world) then return false end
  local d = world.draft
  d.refresh = d.refresh - 1
  redeal(world, 0)
  World.pushEvent(world, "refresh", d.n, d.offerN, 0, 0, d.refresh)
  return true
end

-- Spends a Banish on offer i of the open wave draft: its card leaves the
-- run's drafts, and a new draft is dealt. Returns true if it did.
function Draft.banish(world, i)
  if not Draft.canBanish(world, i) then return false end
  local spec, d = world.spec, world.draft
  local c, rank = d.card[i], d.rank[i]
  world.card.banned[c] = 1
  d.banish = d.banish - 1
  redeal(world, spec.cards[c].icon)
  World.pushEvent(world, "banish", spec.cards[c].id, rank, 0, 0, d.banish)
  return true
end

-- At the end of a step: opens a draft when the next tick starts a wave
-- (in Endless, one before the enrage's wave).
function Draft.waveEnd(world)
  local spec = world.spec
  local k = world.wave
  local last = spec.waveN
  if world.endless then last = Endless.enrageWave(spec) - 1 end
  if spec.cardN == 0 or k < 1 or k >= last or Endless.waveAt(spec, k + 1) - world.shift ~= world.tick then return end
  Draft.open(world, k)
end

-- Whether offer i can be taken now (0: Skip, never in the starter draft).
-- A snapshot holds only offers that are still eligible (Snapshot.validate).
function Draft.canPick(world, i)
  local d = world.draft
  return d.open == 1 and Int.isInt(i) and i >= 0 and i <= d.offerN and (i > 0 or d.n > 0)
end

local function take(world, c)
  local spec, picks = world.spec, world.card.picks
  local card = spec.cards[c]
  picks[c] = picks[c] + 1
  if picks[c] > 1 then
    Mods.rebuild(world)
    Trigger.rebuild(world)
    Draft.towerHealth(world)
    return
  end
  if card.ward > 0 then
    local elem, e = world.elem, card.elem
    local old = elem.spec[e]
    if old > 0 then
      -- The replaced card, a starting slot card too, can be drafted again.
      local oc = spec.wardCard[old]
      if oc > 0 then picks[oc] = 0 end
      Ally.dismiss(world, old)
    end
    -- The cards bound to the slot leave with its old ward.
    if spec.anyBound == 1 then
      for k = 1, spec.cardN do
        if spec.cards[k].bound == e then picks[k] = 0 end
      end
    end
    if elem.rank[e] == 0 or spec.wards[card.ward].rankReset == 1 then elem.rank[e] = 1 end
    if elem.rank[e] > card.maxRank then elem.rank[e] = card.maxRank end
    elem.spec[e] = card.ward
    elem.since[e] = world.wave
    Ally.dropOne(world, e)
  elseif card.onPets > 0 then
    Ally.joinPets(world, card)
  elseif card.onWard == 0 then
    for i = 1, card.abilityN do Abil.add(world, card.abilities[i], world.towerSlot, 1) end
  else
    Ally.joinTalent(world, card)
  end
  Mods.rebuild(world)
  Trigger.rebuild(world)
  Draft.towerHealth(world)
end

local function rankUp(world, c)
  local card = world.spec.cards[c]
  if card.ward > 0 then
    local e = card.elem
    if world.elem.spec[e] ~= card.ward then return end
    if world.elem.rank[e] < Defs.MAX_RANK then world.elem.rank[e] = world.elem.rank[e] + 1 end
    Ally.rankTotem(world, e)
    return
  end
  local abl = world.abl
  for i = 1, card.abilityN do
    local r = towerRow(world, card.abilities[i])
    if r > 0 and abl.rank[r] < Defs.MAX_RANK then abl.rank[r] = abl.rank[r] + 1 end
  end
end

local function skip(world)
  local ent, t = world.ent, world.towerSlot
  local before = ent.hp[t]
  local hp = before + bp(ent.maxHp[t], world.spec.skipHealBp)
  if hp > ent.maxHp[t] then hp = ent.maxHp[t] end
  ent.hp[t] = hp
  World.pushEvent(world, "heal", 0, ent.id[t], ent.x[t], ent.y[t], hp - before)
end

-- Takes offer i (0: Skip) and closes the draft. Returns true if it did.
function Draft.pick(world, i)
  if not Draft.canPick(world, i) then return false end
  local d = world.draft
  if i == 0 then
    skip(world)
    World.pushEvent(world, "pick", 0, 0, 0, 0, 0)
  else
    local c, rank = d.card[i], d.rank[i]
    if rank > 0 then rankUp(world, c) else take(world, c) end
    World.pushEvent(world, "pick", world.spec.cards[c].id, rank, 0, 0, 0)
  end
  d.open = 0
  clearOffers(d)
  return true
end
