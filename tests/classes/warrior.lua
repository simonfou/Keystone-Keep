-- The Warrior's tests: options for the generic class tests, its own tests,
-- and the cards and nodes still waiting for an engine feature. See
-- docs/classes.md.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local World, Draft, Ally, Buff = Sim.World, Sim.Draft, Sim.Ally, Sim.Buff
local eq, check, own = T.eq, T.check, T.own

local SUB = World.SUB

-- Ability, buff, counter and ward ids from Content/Warrior.lua.
local HEROIC, THROW, INTERCEPT, BS_PULSE = 1001, 1002, 1003, 1007
local EXECUTE, BS_REND, WHIRLWIND, RAGING_BLOW = 1014, 1019, 1021, 1028
local ENRAGE_BUFF, RAGE, W_BATTLE, W_BERSERKER = 1454, 1501, 1602, 1603
-- Shared enemies: a swarmer (melee) and a caster.
local SWARMER, CASTER = 1, 5

-- The Warrior on a single wave far away: tests park the enemies they
-- need.
local function set()
  local c = T.deepCopy(ns.Content.sets.WARRIOR)
  c.rules.rareDraft, c.rules.pointsPerLevel = nil, nil
  c.waves = { { at = 100000, groups = { { enemy = c.enemies[SWARMER].kind, count = 1, every = 1, delay = 0 } } } }
  return c
end
ns.Content.sets.WARRIOR_TEST = set()

-- A run with the given starter owned, so no draft is open.
local function run(starter, header)
  local h = header or {}
  h.seed, h.keystone, h.class = 7, 1, "WARRIOR_TEST"
  local w = Sim.newRun(h)
  own(w, starter or 1680)
  return w
end

-- Parks a still enemy of shared enemy e at dist arena units from the
-- tower, with health enough to outlast the test.
local function park(w, e, dist)
  local s = World.spawnEnemy(w, e, 0, dist * SUB)
  local ent = w.ent
  ent.speed[s] = 0
  ent.hp[s], ent.maxHp[s] = 1000000, 1000000
  w.grid.stale = true
  return s
end

-- Steps w ticks times and counts what fired, by ability id (shots and
-- areas; an interrupt shows as a shot), and the hits the tower took (key
-- "taken").
local function watch(w, ticks)
  local n, tower = {}, w.ent.id[w.towerSlot]
  for _ = 1, ticks do
    Sim.step(w)
    Sim.drainEvents(w, function(kind, a, b, x, y, v)
      local k
      if kind == "shot" then k = v end
      if kind == "area" then k = b end
      if kind == "hit" and b == tower then k = "taken" end
      if k then n[k] = (n[k] or 0) + 1 end
    end)
  end
  return n
end

local function rage(w) return w.ctr.value[w.spec.counterIndex[RAGE]] end

-- The draft's eligible candidates now, as { ["id:rank"] = weight }, read
-- without drawing an offer; the draft is left as it was.
local function cands(w)
  local d, spec = w.draft, w.spec
  local k, offers = d.n, spec.offers
  spec.offers = 0
  Draft.open(w, 1)
  spec.offers = offers
  d.open, d.n, d.offerN = 0, k, 0
  Sim.drainEvents(w, function() end)
  local out, got = {}, w.cache.cand
  for i = 1, got.n do out[spec.cards[got.card[i]].id .. ":" .. got.rank[i]] = got.weight[i] end
  return out
end

-- Any candidate of card id, at any rank.
local function offered(c, id)
  for k in pairs(c) do
    if k:match("^" .. id .. ":") then return true end
  end
  return false
end

local tests = {
  { "the stance slot starts in Battle Stance, and Berserker Stance replaces it for good", function()
    local w = run()
    eq(w.card.picks[w.spec.cardIndex[2457]], 1, "Battle Stance owned from the start")
    eq(w.elem.spec[D.EARTH], w.spec.wardIndex[W_BATTLE], "and holding the slot")
    check(Ally.liveTotem(w, D.EARTH) > 0, "standing")
    local c = cands(w)
    check(not offered(c, 2457), "Battle Stance has no Rank card")
    check(c["2458:0"], "Berserker Stance on offer")
    local old = Ally.liveTotem(w, D.EARTH)
    own(w, 2458)
    check(not w.ent.alive[old], "Battle Stance left")
    eq(w.elem.spec[D.EARTH], w.spec.wardIndex[W_BERSERKER], "Berserker Stance holds the slot")
    check(Ally.liveTotem(w, D.EARTH) > 0, "and stands")
    c = cands(w)
    check(not offered(c, 2457), "Battle Stance never comes back")
    check(not offered(c, 2458), "nor Berserker Stance again")
    Sim.step(w)
    local _, err = Sim.restore(Sim.snapshot(w))
    check(err == nil, "a sound snapshot (" .. tostring(err) .. ")")
  end },

  { "Rage: 4 per Heroic Strike, 2 per Throw, capped at 100", function()
    local w = run()
    park(w, SWARMER, 14)
    local n = watch(w, 200)
    check((n[HEROIC] or 0) >= 6, "Heroic Strike swings at an enemy in reach")
    eq(n[THROW], nil, "and the Throw waits")
    eq(n.taken, nil, "an enemy short of the ring deals nothing")
    eq(rage(w), 4 * n[HEROIC], "4 Rage a swing")
    w = run()
    park(w, SWARMER, 40)
    n = watch(w, 200)
    eq(n[HEROIC], nil, "no swing out of reach")
    check((n[THROW] or 0) >= 6, "the Throw instead")
    eq(rage(w), 2 * n[THROW], "2 Rage a Throw")
    watch(w, 2000)
    eq(rage(w), 100, "capped")
  end },

  { "Rage: 1 per melee hit taken, 10 per Intercept, none from ranged hits", function()
    local w = run()
    park(w, SWARMER, 10)
    local n = watch(w, 200)
    check((n.taken or 0) >= 5, "an enemy at the ring hits the tower")
    eq(rage(w), 4 * n[HEROIC] + n.taken, "1 Rage a hit")
    w = run()
    park(w, CASTER, 40)
    n = watch(w, 400)
    check((n[INTERCEPT] or 0) >= 1, "Intercept stops the caster")
    check((n.taken or 0) >= 1, "whose attacks reach the tower")
    eq(rage(w), 2 * (n[THROW] or 0) + 10 * n[INTERCEPT], "10 Rage an Intercept, none from its hits")
  end },

  { "Whirlwind waits for a second enemy in its circle", function()
    local w = run(1680)
    park(w, SWARMER, 14)
    local n = watch(w, 300)
    eq(n[WHIRLWIND], nil, "one enemy: no Whirlwind")
    park(w, SWARMER, 18)
    n = watch(w, 200)
    check((n[WHIRLWIND] or 0) >= 1, "two: it spins")
  end },

  { "Raging Blow strikes only while Enraged", function()
    local w = run()
    own(w, 12317)
    own(w, 402911)
    park(w, SWARMER, 14)
    local n = watch(w, 300)
    eq(n[RAGING_BLOW], nil, "not without Enrage")
    Buff.apply(w, w.spec.buffIndex[ENRAGE_BUFF])
    n = watch(w, 20)
    eq(n[RAGING_BLOW], 1, "at once with it")
  end },

  { "Execute waits for an enemy at 20% health or less", function()
    local w = run(772)
    own(w, 20662)
    local s = park(w, SWARMER, 14)
    local n = watch(w, 200)
    eq(n[EXECUTE], nil, "not on a healthy enemy")
    w.ent.hp[s] = 150000
    n = watch(w, 20)
    eq(n[EXECUTE], 1, "at once on a low one")
  end },

  { "Bladestorm pulses six times, eight and Rending with Unending Storm", function()
    local w = run(1680, { nodes = 1, ult = 1 })
    park(w, SWARMER, 30)
    park(w, SWARMER, 50)
    Sim.queueInput(w, "ult")
    local n = watch(w, 300)
    eq(n[BS_PULSE], 6, "six pulses")
    eq(n[BS_REND], nil, "no Rend without the node")
    w = run(1680, { nodes = 31, ult = 1 })
    park(w, SWARMER, 30)
    Sim.queueInput(w, "ult")
    n = watch(w, 300)
    eq(n[BS_PULSE], 8, "eight with Unending Storm")
    eq(n[BS_REND], 8, "each one Rending")
  end },
}

return {
  options = {
    -- The enemies standing when the ultimate is cast stay standing, so
    -- the ring stays full for Challenging Shout's counter-strikes and the
    -- runs last their length.
    step = function(w)
      if w.tick == 400 then
        local ent = w.ent
        for i = 1, ent.orderN do
          local s = ent.order[i]
          if ent.alive[s] and ent.team[s] == T.Sim.World.TEAM_ENEMY then ent.hp[s], ent.maxHp[s] = 1000000, 1000000 end
        end
      end
    end,
    -- Revenge and Improved Revenge answer hits on the tower: retaliation.
    support = { 6572, 12797 },
    families = { "arms", "fury", "protection" },
  },
  tests = tests,
  -- The cards and nodes the class design holds that wait for an engine
  -- feature, and what the built cards leave out until then.
  pending = {
    { item = "Rage costs on every spender, Rage lost at a wave's end, Execute spending all Rage",
      waitsFor = "counter costs and wave-end counter loss" },
    { item = "Anger Management 12296, Unbridled Wrath 12322, Raging Blows 1310315",
      waitsFor = "counter costs (Rage only matters once spenders cost it)" },
    { item = "node 9: Berserker Rage 18499", waitsFor = "counter costs" },
    { item = "Battle Stance: 5 Rage off Overpower and Execute", waitsFor = "counter costs" },
    { item = "Sweeping Strikes 12292, Cleave 20569", waitsFor = "cleave effect" },
    { item = "node 8: Gore Drinker 1323967", waitsFor = "heal effect" },
    { item = "Victory Rush: its heal", waitsFor = "heal effect" },
    { item = "Raging Blow: its cooldown cut", waitsFor = "cooldown cut effect" },
    { item = "node 14: Last Stand 12975", waitsFor = "heal effect, attack slow" },
    { item = "Deep Wounds 12834", waitsFor = "damage pool" },
    { item = "Weaponmaster Mace 12284", waitsFor = "armor penetration" },
    { item = "Sunder Armor 7386", waitsFor = "status stacks, armor reduction" },
    { item = "Mortal Strike: bleeds deal more on its target", waitsFor = "mark modifiers" },
    { item = "Overpower: +25% crit chance", waitsFor = "per-ability crit chance" },
    { item = "Defensive Stance 71, Shield Block 2565, Shield Specialization 12298", waitsFor = "block, damage taken" },
    { item = "Revenge after a block (now 15% of hits taken)", waitsFor = "block" },
    { item = "Berserker Stance, Recklessness, Unchained Fury: damage taken", waitsFor = "damage taken modifier" },
    { item = "Taunt 355", waitsFor = "pull" },
    { item = "Challenging Shout: pull and silence", waitsFor = "pull, silence" },
    { item = "Thunder Clap: attack slow", waitsFor = "attack slow" },
    { item = "Mocking Banner: Armor", waitsFor = "ward armor" },
  },
}
