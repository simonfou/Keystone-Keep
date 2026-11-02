-- The Priest's tests: options for the generic class tests, and its own
-- tests. See docs/classes.md and docs/classes/priest.md.

local T = ...
local ns, Sim, D = T.ns, T.Sim, T.D
local check, eq, own = T.check, T.eq, T.own

-- Ids the tests read, from Content/Priest.lua.
local SMITE, PENANCE_BOLT, PENITENCE_VOLLEY, SEAR_PULSE = 5001, 5020, 5006, 5010
local HOLY_NOVA, CHASTISE, TENDRIL_GRIP = 5040, 5042, 5004
local FOCUS_BUFF = 5450
local C_PENANCE, C_PAIN, C_STARSHARDS, C_NOVA, C_CHASTISE, C_MIND_BLAST = 402174, 589, 10797, 15237, 1277331, 8092
local C_SHADOWGUARD, C_FEEDBACK, C_MENDING, C_SHADOWFORM, C_INNER_FOCUS = 18137, 13896, 401859, 15473, 14751

-- What the set does not hold yet, and the engine feature each part waits
-- for. A card listed with `now` is in the set, with that part only.
local pending = {
  { card = 1309969, name = "Power in Light", waits = "mark modifiers (damage against marked targets)" },
  { card = 17, name = "Power Word: Shield", waits = "shields" },
  { card = 431622, name = "Divine Aegis", waits = "shields and their break event" },
  { card = 402000, name = "Soul Warding", waits = "shields" },
  { card = 14531, name = "Martyrdom", waits = "shields and their break event" },
  { card = 1277455, name = "Confounding Flash", waits = "status debuffs (+25% Holy damage taken)" },
  { card = 1309950, name = "Contagion", waits = "the death event and status spread" },
  { card = 15257, name = "Shadow Weaving", waits = "status stacks, trigger-applied statuses, damage-taken debuffs" },
  { card = 1309595, name = "Shadow Word: Death", waits = "health costs" },
  { card = 1310076, name = "Early Demise", waits = "Shadow Word: Death (health costs)" },
  { card = 15286, name = "Vampiric Embrace", waits = "leech" },
  { card = 1277331, name = "Chastise", now = "the strike and stun",
    waits = "cooldown cuts: Holy Words, -2 s per Smite and -1 s per Holy Nova" },
  { card = 18137, name = "Shadowguard", now = "melee attackers only",
    waits = "tower hits from ranged attacks and bolts" },
  { card = 401859, name = "Prayer of Mending", now = "melee attackers only",
    waits = "tower hits from ranged attacks and bolts" },
  { card = 402174, name = "Penance", now = "its own tempo",
    waits = "the action lane: Penance and Mind Flay share one channel, Penance first" },
  { card = 15407, name = "Mind Flay", now = "its own tempo", waits = "the action lane, as Penance" },
  { node = 1, name = "Ultimate Penitence", now = "the volleys", waits = "shields: a full shield on cast" },
  { node = 3, name = "Crystalline Reflection", waits = "shields" },
}

-- The Priest on a tower that does not fall, with the given waves (the
-- tough waves by default) and every enemy's health times hpX.
local function content(waves, hpX)
  local c = T.deepCopy(ns.Content.sets.PRIEST)
  c.tower.hp = 2000000
  c.rules.rareDraft, c.rules.pointsPerLevel = nil, nil
  c.waves = T.deepCopy(waves or T.TOUGH_WAVES)
  for _, e in ipairs(c.enemies) do e.hp = e.hp * (hpX or 1) end
  return c
end

local K = ns.Content.shared.kinds
-- A steady pack of hardy swarmers and two casters, then the boss's wave.
local PACK = {
  { at = 0, groups = {
    { enemy = K.SWARMER, count = 12, every = 10, delay = 0 },
    { enemy = K.CASTER, count = 2, every = 40, delay = 20 },
  } },
  { at = 1500, groups = { { enemy = K.BOSS, count = 1, every = 1, delay = 0 } } },
}
ns.Content.sets.PRIEST_CASE = content(PACK, 1000)

local function bits(ids)
  local n = 0
  for _, id in ipairs(ids) do n = n + 2 ^ (id - 1) end
  return n
end

local function newRun(nodes, ult)
  return Sim.newRun({ seed = 11, keystone = 1, class = "PRIEST_CASE", nodes = bits(nodes or {}), ult = ult or 0 })
end

-- Steps w until tick limit, skipping every draft and calling each(w)
-- before every step; on(kind, a, b, x, y, v, tick) hears every event.
local function run(w, limit, on, each)
  while w.status == "running" and w.tick < limit do
    if w.draft.open == 1 then Sim.queueInput(w, "pick", 0) end
    if each then each(w) end
    local tick = w.tick
    Sim.step(w)
    Sim.drainEvents(w, function(kind, a, b, x, y, v)
      if on then on(kind, a, b, x, y, v, tick) end
    end)
  end
end

-- The ticks at which ability id fired (shot and area events), in order.
local function firings(w, limit, id, each)
  local out = {}
  run(w, limit, function(kind, a, b, x, y, v, tick)
    if (kind == "shot" and v == id) or (kind == "area" and b == id) then
      if out[#out] ~= tick then out[#out + 1] = tick end
    end
  end, each)
  return out
end

local function valid(w, id, rank)
  local n = w.draft.n
  if n == 0 then w.draft.n = 1 end
  local ok = Sim.Draft.valid(w, w.spec.cardIndex[id], rank or 0)
  w.draft.n = n
  return ok
end

local ALL = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16 }

return {
  options = {
    -- Shadowguard and Prayer of Mending answer hits on the tower:
    -- retaliation.
    support = { C_SHADOWGUARD, C_MENDING },
    families = { "discipline", "holy", "shadow" },
  },
  pending = pending,
  tests = {
    { "two Aura places stand beside the four spell slots", function()
      local w = newRun(ALL, 1)
      own(w, C_PENANCE)
      for _, id in ipairs({ C_PAIN, C_STARSHARDS, C_NOVA }) do own(w, id) end
      check(not valid(w, C_MIND_BLAST), "four spells fill the spell slots")
      check(valid(w, C_SHADOWGUARD) and valid(w, C_SHADOWFORM), "an Aura still fits")
      own(w, C_SHADOWGUARD)
      own(w, C_SHADOWFORM)
      check(not valid(w, C_FEEDBACK) and not valid(w, C_MENDING), "two Auras fill the group")
      check(valid(w, C_SHADOWGUARD, 2), "an Aura spell still ranks up")
    end },

    { "Penance fires its three bolts 20 ticks apart, every 10 s", function()
      local w = newRun()
      own(w, C_PENANCE)
      local t = firings(w, 640, PENANCE_BOLT)
      check(#t >= 9, "bolts: " .. #t)
      for k = 0, 2 do
        local c = t[1 + 3 * k]
        eq(t[2 + 3 * k], c + 20, "cast " .. k .. ": second bolt")
        eq(t[3 + 3 * k], c + 40, "cast " .. k .. ": third bolt")
        if k > 0 then eq(c, t[1 + 3 * (k - 1)] + 200, "cast " .. k .. " ten seconds after the one before") end
      end
    end },

    { "Inner Focus arms three sure crits on every third Penance cast", function()
      local w = newRun()
      own(w, C_PENANCE)
      own(w, C_INNER_FOCUS)
      local casts, arms, ends = {}, {}, {}
      local last = -100
      run(w, 1300, function(kind, a, b, x, y, v, tick)
        if kind == "shot" and v == PENANCE_BOLT and tick > last + 100 then
          casts[#casts + 1] = tick
          last = tick
        elseif kind == "buff" and a == FOCUS_BUFF then
          if b == 1 then arms[#arms + 1] = tick else ends[#ends + 1] = tick end
        end
      end)
      check(#casts >= 6, "casts: " .. #casts)
      eq(arms[1], casts[3], "the third cast arms it")
      eq(arms[2], casts[6], "the sixth cast arms it")
      -- Its charges go to the cast's two later bolts and the next cast's
      -- first.
      eq(ends[1], casts[4], "the third charge goes to the next cast")
    end },

    { "Ultimate Penitence volleys 5 times, 7 with Lasting Penitence", function()
      for _, case in ipairs({ { nodes = { 1 }, volleys = 5 }, { nodes = { 1, 2, 3, 4, 5 }, volleys = 7 } }) do
        local w = newRun(case.nodes, 1)
        own(w, C_PENANCE)
        local t = firings(w, 400, PENITENCE_VOLLEY, function(x)
          if x.tick == 100 then Sim.queueInput(x, "ult") end
        end)
        eq(#t, case.volleys, "volleys with nodes " .. table.concat(case.nodes, ","))
        eq(t[#t] - t[1], 20 * (case.volleys - 1), "one volley a second")
      end
    end },

    { "Mind Sear pulses 6 times, 8 with Dark Inspiration", function()
      for _, case in ipairs({ { nodes = { 11 }, pulses = 6 }, { nodes = { 11, 12, 13, 14, 15 }, pulses = 8 } }) do
        local w = newRun(case.nodes, 11)
        own(w, 15407)
        local t = firings(w, 400, SEAR_PULSE, function(x)
          if x.tick == 100 then Sim.queueInput(x, "ult") end
        end)
        eq(#t, case.pulses, "pulses with nodes " .. table.concat(case.nodes, ","))
      end
    end },

    { "Void Tendrils roots and taunts the pack but never the boss", function()
      local w = newRun({ 1, 16 }, 1)
      own(w, C_NOVA)
      local ent, boss = w.ent, 0
      local rooted, taunted, placed = 0, 0, false
      run(w, 2600, function(kind, a, b)
        if kind == "control" and b == 2 then rooted = rooted + 1 end
        if kind == "taunt" then taunted = taunted + 1 end
      end, function(x)
        if boss == 0 and x.cache.bossN > 0 then
          for s = 1, ent.count do
            if ent.alive[s] and ent.team[s] == Sim.World.TEAM_ENEMY
              and Sim.Int.hasBit(x.spec.enemies[ent.spec[s]].flags, D.FLAG_BOSS) then boss = s end
          end
        end
        if boss > 0 and ent.alive[boss] then
          check(ent.rootUntil[boss] <= x.tick + 1, "the boss is never rooted")
          check(ent.tgtSlot[boss] == 0 or ent.tgtSlot[boss] == x.towerSlot, "the boss is never taunted")
          -- At the tower once the boss is near: the pack stands there too.
          local dx, dy = ent.x[boss] - ent.x[x.towerSlot], ent.y[boss] - ent.y[x.towerSlot]
          if not placed and dx * dx + dy * dy < (30 * 256) ^ 2 then
            placed = Sim.queueInput(x, "place", ent.x[x.towerSlot], ent.y[x.towerSlot])
          end
        end
      end)
      check(placed, "the tendrils dropped beside the boss")
      check(rooted > 0 and taunted > 0, ("the pack is held: %d roots, %d taunts"):format(rooted, taunted))
    end },

    { "Divine Hymn readies Holy Nova and Chastise as each wave starts", function()
      local waves = {
        { at = 0, groups = { { enemy = K.SWARMER, count = 6, every = 10, delay = 0 } } },
        { at = 700, groups = { { enemy = K.SWARMER, count = 6, every = 10, delay = 0 } } },
      }
      ns.Content.sets.PRIEST_HYMN = content(waves, 1000)
      for _, case in ipairs({ { nodes = { 6, 7, 8 }, ready = false }, { nodes = { 6, 7, 8, 9 }, ready = true } }) do
        local w = Sim.newRun({ seed = 11, keystone = 1, class = "PRIEST_HYMN", nodes = bits(case.nodes), ult = 6 })
        own(w, C_NOVA)
        own(w, C_CHASTISE)
        local fired = {}
        run(w, 702, function(kind, a, b, x, y, v, tick)
          if tick == 700 and ((kind == "shot" and v == CHASTISE) or (kind == "area" and b == HOLY_NOVA)) then
            fired[kind == "shot" and CHASTISE or HOLY_NOVA] = true
          end
        end, function(x)
          -- Both on cooldown as the wave starts.
          if x.tick == 700 then
            for _, id in ipairs({ CHASTISE, HOLY_NOVA }) do x.abl.acc[T.ownedRow(x, id, x.towerSlot)] = 300 * 10000 end
          end
        end)
        eq(fired[CHASTISE] == true, case.ready, "Chastise at the wave's start, nodes " .. table.concat(case.nodes, ","))
        eq(fired[HOLY_NOVA] == true, case.ready, "Holy Nova at the wave's start, nodes " .. table.concat(case.nodes, ","))
      end
      ns.Content.sets.PRIEST_HYMN = nil
    end },

    { "the pending list names what the set lacks", function()
      local set = ns.Content.sets.PRIEST
      local cards, nodes = {}, {}
      for _, c in ipairs(set.cards) do cards[c.id] = true end
      for _, n in ipairs(set.tree) do nodes[n.id] = n end
      for _, p in ipairs(pending) do
        check(p.waits and p.name, "a pending entry says what it waits for")
        if p.card then
          eq(cards[p.card] == true, p.now ~= nil, p.name .. " is in the set only in part")
        else
          local n = nodes[p.node]
          check(n, p.name .. " has its node")
          if not p.now then
            check(not n.abilities and not n.mods and not n.triggers and not n.ultimate,
              p.name .. " is a stub: its cost and place only")
          end
        end
      end
    end },
  },
}
