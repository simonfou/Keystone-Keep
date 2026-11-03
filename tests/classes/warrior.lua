-- The Warrior's tests: options for the generic class tests, its own tests,
-- and the cards and nodes still waiting for an engine feature. See
-- docs/classes.md.

local T = ...
local Sim, D, ns = T.Sim, T.D, T.ns
local World, Draft, Ally, Buff, Mods = Sim.World, Sim.Draft, Sim.Ally, Sim.Buff, Sim.Mods
local eq, check, own = T.eq, T.check, T.own

local SUB = World.SUB

-- Ability, buff, counter and ward ids from Content/Warrior.lua.
local HEROIC, THROW, INTERCEPT, BS_PULSE = 1001, 1002, 1003, 1007
local OVERPOWER, EXECUTE, SD_EXECUTE, BS_REND = 1013, 1014, 1017, 1019
local WHIRLWIND, LEAP_STRIKE, RAGING_BLOW = 1021, 1027, 1028
local ENRAGE_BUFF, DW_BUFF, RAGE, W_BATTLE = 1454, 1456, 1501, 1602
-- Shared enemies: a swarmer (melee), an archer and a caster.
local SWARMER, ARCHER, CASTER = 1, 4, 5

-- The Warrior on a single wave far away: tests park the enemies they
-- need.
local function set()
  local c = T.deepCopy(ns.Content.sets.WARRIOR)
  c.rules.rareDraft, c.rules.pointsPerLevel = nil, nil
  c.waves = { { at = 100000, groups = { { enemy = c.enemies[SWARMER].kind, count = 1, every = 1, delay = 0 } } } }
  return c
end
ns.Content.sets.WARRIOR_TEST = set()
-- Three short waves of two swarmers.
do
  local c = set()
  local g = { { enemy = c.enemies[SWARMER].kind, count = 2, every = 1, delay = 0 } }
  c.waves = { { at = 200, groups = g }, { at = 1400, groups = g }, { at = 2600, groups = g } }
  ns.Content.sets.WARRIOR_WAVES = c
end

-- A run with the given starter owned, so no draft is open.
local function run(starter, header)
  local h = header or {}
  h.seed, h.keystone, h.class = 7, 1, "WARRIOR_TEST"
  local w = Sim.newRun(h)
  own(w, starter or 1680)
  return w
end

-- Parks a still enemy of shared enemy e at dist arena units from the
-- tower (at angle a, 0 by default), with health enough to outlast the
-- test.
local function park(w, e, dist, a)
  local s = World.spawnEnemy(w, e, a or 0, dist * SUB)
  local ent = w.ent
  ent.speed[s] = 0
  ent.hp[s], ent.maxHp[s] = 1000000, 1000000
  w.grid.stale = true
  return s
end

-- Steps w ticks times and counts what fired, by ability id (shots and
-- areas; an interrupt shows as a shot), the hits the tower took (key
-- "taken"), the casts interrupts stopped ("stopped"), and the shots of
-- ability id at each target id (key "at", when given).
local function watch(w, ticks, at)
  local n, tower = { on = {} }, w.ent.id[w.towerSlot]
  for _ = 1, ticks do
    Sim.step(w)
    Sim.drainEvents(w, function(kind, a, b, x, y, v)
      local k
      if kind == "shot" then k = v end
      if kind == "shot" and v == at then n.on[b] = (n.on[b] or 0) + 1 end
      if kind == "area" then k = b end
      if kind == "hit" and b == tower then k = "taken" end
      if kind == "interrupt" then k = "stopped" end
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
  { "the stance slot starts in Battle Stance, a kit card with no Rank cards", function()
    local w = run()
    eq(w.card.picks[w.spec.cardIndex[2457]], 1, "Battle Stance owned from the start")
    eq(w.elem.spec[D.EARTH], w.spec.wardIndex[W_BATTLE], "and holding the slot")
    check(Ally.liveTotem(w, D.EARTH) > 0, "standing")
    check(not offered(cands(w), 2457), "Battle Stance has no Rank card")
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

  { "Overpower is drafted only with Rend, has +25% crit chance, and opens only on Rended enemies", function()
    local w = run(1680)
    check(not offered(cands(w), 11585), "no Overpower without Rend")
    own(w, 772)
    check(cands(w)["11585:0"], "Overpower on offer with Rend")
    local tags = w.spec.abilities[w.spec.abilityIndex[OVERPOWER]].tags
    local base = Mods.sum(w, D.M_CRIT, tags, D.PHYSICAL)
    own(w, 11585)
    eq(Mods.sum(w, D.M_CRIT, tags, D.PHYSICAL) - base, 2500, "+25% crit chance on Overpower")
    eq(Mods.sum(w, D.M_CRIT, D.TAG_MELEE, D.PHYSICAL), base, "and on Overpower alone")
    park(w, SWARMER, 14)
    local n = watch(w, 1200)
    check((n[OVERPOWER] or 0) >= 3, "Overpower opens on the Rended enemy")
    -- Owned without Rend (the draft never allows it), it never opens.
    w = run(1680)
    own(w, 11585)
    park(w, SWARMER, 14)
    n = watch(w, 2000)
    check((n[HEROIC] or 0) >= 60, "Heroic Strike swings")
    eq(n[OVERPOWER], nil, "no Overpower on an enemy without Rend")
  end },

  { "Weaponmaster is one weapon per run: the axe and the sword exclude each other", function()
    local w = run(772, { nodes = 3 })
    local c = cands(w)
    check(c["12700:0"] and c["12281:0"], "both on offer with the node")
    own(w, 12700)
    c = cands(w)
    check(c["12700:0"], "the axe again, up to its picks")
    check(not offered(c, 12281), "no sword with the axe")
    w = run(772, { nodes = 3 })
    own(w, 12281)
    c = cands(w)
    check(c["12281:0"], "the sword again, up to its picks")
    check(not offered(c, 12700), "no axe with the sword")
    check(not offered(cands(run(772)), 12700), "neither without the node")
  end },

  { "Death Wish fires once per wave, at the wave's start", function()
    local w = Sim.newRun({ seed = 7, keystone = 1, class = "WARRIOR_WAVES" })
    own(w, 1680)
    own(w, 12328)
    local starts, wishes, wave = {}, {}, w.wave
    while w.status == "running" and w.tick < 4000 do
      if w.draft.open == 1 then Sim.queueInput(w, "pick", 0) end
      Sim.step(w)
      if w.wave ~= wave then starts[#starts + 1], wave = w.tick, w.wave end
      Sim.drainEvents(w, function(kind, a, b)
        if kind == "buff" and a == DW_BUFF and b == 1 then wishes[#wishes + 1] = w.tick end
      end)
    end
    eq(w.status, "won", "the three waves cleared")
    eq(#starts, 3, "three wave starts")
    eq(#wishes, 3, "one Death Wish a wave")
    for i = 1, 3 do eq(wishes[i], starts[i], "Death Wish at wave " .. i .. "'s start") end
  end },

  { "Improved Intercept leaps on a timer of its own, and Intercept keeps its cooldown for casts", function()
    local function go(improved)
      local w = run()
      if improved then own(w, 20504) end
      park(w, ARCHER, 40)
      park(w, CASTER, 44)
      return watch(w, 1200)
    end
    local plain, imp = go(false), go(true)
    check((plain.stopped or 0) >= 2, "Intercept stops casts")
    eq(plain[LEAP_STRIKE], nil, "no leap without the card")
    check((imp[LEAP_STRIKE] or 0) >= 4, "the leap, every 10 s")
    check((imp.stopped or 0) >= plain.stopped, "as many casts stopped with the card")
  end },

  { "Sudden Death answers melee hits, never a Bladestorm pulse", function()
    local w = run(772, { nodes = 7, ult = 1 })
    own(w, 29725)
    -- One enemy in reach takes the swings, so no Throw flies; the others
    -- stand out of reach, where only the pulses hit them.
    local near = w.ent.id[park(w, SWARMER, 14)]
    for k = 0, 7 do park(w, SWARMER, 50, k * 32) end
    Sim.queueInput(w, "ult")
    local n = watch(w, 2000, SD_EXECUTE)
    check((n[BS_PULSE] or 0) == 6, "six pulses over the far enemies")
    local far = 0
    for id, k in pairs(n.on) do if id ~= near then far = far + k end end
    check((n.on[near] or 0) >= 3, "Sudden Death Executes the enemy in reach")
    eq(far, 0, "and never one only a pulse hit")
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
    { item = "Execute: +3% of the unit per extra Rage point spent", waitsFor = "counter costs (per point)" },
    { item = "Charge only while Rage is below 20", waitsFor = "counter costs (below)" },
    { item = "One ability per 20-tick global cooldown, proc windows first (Overpower, Revenge, Victory Rush), "
      .. "then slot order; Overpower's 100-tick window", waitsFor = "action lane (tower gcd)" },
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
    { item = "Defensive Stance 71, Shield Block 2565, Shield Specialization 12298", waitsFor = "block, damage taken" },
    { item = "Revenge after a block (now 15% of hits taken)", waitsFor = "block" },
    { item = "Berserker Stance 2458 (+5% crit, 10% more damage taken: no difference from Battle Stance without it)",
      waitsFor = "damage taken modifier" },
    { item = "Recklessness, Unchained Fury: damage taken", waitsFor = "damage taken modifier" },
    { item = "Taunt 355", waitsFor = "pull" },
    { item = "node 12: Shield Bash 1672 (an interrupt at the ring: casters stop at 45 until pulled)", waitsFor = "pull" },
    { item = "Challenging Shout: pull and silence", waitsFor = "pull, silence" },
    { item = "Thunder Clap: attack slow", waitsFor = "attack slow" },
    { item = "Mocking Banner: Armor", waitsFor = "ward armor" },
  },
}
