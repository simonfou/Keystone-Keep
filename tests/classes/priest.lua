-- The Priest's tests: options for the generic class tests, and its own
-- tests. See docs/classes.md and docs/classes/priest.md.

local T = ...
local ns, Sim, D = T.ns, T.Sim, T.D
local check, eq, own = T.check, T.eq, T.own

-- Ids the tests read, from Content/Priest.lua.
local SMITE, PENANCE_BOLT, PENITENCE_VOLLEY, SEAR_PULSE = 5001, 5020, 5006, 5010
local ULT_HALO, HALO_RETURN = 5007, 5008
local PAIN, HOLY_NOVA, HOLY_FIRE, CHASTISE, TENDRIL_GRIP, DOMINATE = 5021, 5040, 5041, 5042, 5004, 5064
local FOCUS_BUFF, PENITENCE_BUFF = 5450, 5452
local C_PENANCE, C_PAIN, C_STARSHARDS, C_NOVA, C_CHASTISE, C_MIND_BLAST = 402174, 589, 10797, 15237, 1277331, 8092
local C_SHADOWGUARD, C_FEEDBACK, C_MENDING, C_SHADOWFORM, C_INNER_FOCUS = 18137, 13896, 401859, 15473, 14751
local C_HOLY_FIRE, C_SEARING, C_REACH, C_MIND_CONTROL, C_FLASH = 14914, 14909, 27789, 605, 1277455
local FLASH = 5045
local World, Abil, Buff = Sim.World, Sim.Abil, Sim.Buff

-- What the set does not hold yet, and the engine feature each part waits
-- for. A card listed with `now` is in the set, with that part only.
local pending = {
  { card = 1309969, name = "Power in Light",
    waits = "mark modifiers (damage against marked targets), on the PENANCE tag and on Ultimate Penitence's "
      .. "volleys (PENITENCE tag): two modifiers" },
  { card = 17, name = "Power Word: Shield", waits = "shields" },
  { card = 431622, name = "Divine Aegis", waits = "shields and their break event" },
  { card = 402000, name = "Soul Warding", waits = "shields" },
  { card = 14531, name = "Martyrdom", waits = "shields and their break event" },
  { card = 1277455, name = "Confounding Flash", now = "the stun", waits = "status debuffs (+25% Holy damage taken)" },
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
  -- The racial spells' tooltips are to name the race.
  { card = 1277331, name = "Chastise's race note", now = "the card", waits = "a locale key for a tooltip note" },
  { card = 10797, name = "Starshards' race note", now = "the card", waits = "a locale key for a tooltip note" },
  { card = 18137, name = "Shadowguard's race note", now = "the card", waits = "a locale key for a tooltip note" },
  { card = 13896, name = "Feedback's race note", now = "the card", waits = "a locale key for a tooltip note" },
  { card = 1277455, name = "Confounding Flash's race note", now = "the card",
    waits = "a locale key for a tooltip note" },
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

-- The Priest on a tower that does not fall and never crits, with no wave
-- before tick 100000: the tests park the enemies they need and fire rows
-- by hand.
local AIM = content({ { at = 100000, groups = { { enemy = K.SWARMER, count = 1, every = 1, delay = 0 } } } }, 1000)
AIM.tower.mods = { { stat = D.M_CRIT, value = -10000 } }
ns.Content.sets.PRIEST_AIM = AIM

local function aimRun(nodes, ult)
  return Sim.newRun({ seed = 11, keystone = 1, class = "PRIEST_AIM", nodes = bits(nodes or {}), ult = ult or 0 })
end

-- Spawns an enemy of content kind standing still at (x, y) arena units.
local function park(w, kind, x, y)
  local e = 0
  for i = 1, w.spec.enemyN do
    if w.spec.enemies[i].kind == kind then e = i end
  end
  local s = World.spawnEnemy(w, e, 0)
  w.ent.x[s], w.ent.y[s] = x * World.SUB, y * World.SUB
  w.ent.dist[s], w.ent.speed[s] = 0, 0
  w.grid.stale = true
  return s
end

-- Fires the tower's row of ability id by hand. Returns whether it fired,
-- its first target, and by enemy slot the hits it dealt and their damage.
local function fire(w, id)
  Sim.drainEvents(w, function() end)
  local fired, first = Abil.fire(w, T.ownedRow(w, id, w.towerSlot))
  local byId, n, dmg = {}, {}, {}
  Sim.drainEvents(w, function(kind, a, b, x, y, v)
    if kind == "hit" then
      local h = byId[b] or { 0, 0 }
      h[1], h[2] = h[1] + 1, h[2] + math.floor(v / 2)
      byId[b] = h
    end
  end)
  for s = 1, w.ent.count do
    local h = byId[w.ent.id[s]]
    if w.ent.team[s] == World.TEAM_ENEMY and h then n[s], dmg[s] = h[1], h[2] end
  end
  return fired, first, n, dmg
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

    { "Penance seeks the pain mark over a nearer unmarked enemy", function()
      local w = aimRun()
      own(w, C_PENANCE)
      own(w, C_PAIN)
      local far = park(w, K.SWARMER, 50, 0)
      local _, first = fire(w, PAIN)
      eq(first, far, "Shadow Word: Pain on the only enemy")
      local near = park(w, K.SWARMER, 20, 0)
      _, first = fire(w, PENANCE_BOLT)
      eq(first, far, "the marked enemy, not the nearer one")
      w.ent.x[far] = 80 * World.SUB
      w.grid.stale = true
      _, first = fire(w, PENANCE_BOLT)
      eq(first, near, "the marked one out of range: the nearest")
    end },

    { "Ultimate Penitence's volley deals three Penance bolts", function()
      local w = aimRun({ 1 }, 1)
      own(w, C_PENANCE)
      local s = park(w, K.SWARMER, 30, 0)
      local _, _, _, bolt = fire(w, PENANCE_BOLT)
      Buff.apply(w, w.spec.buffIndex[PENITENCE_BUFF])
      local fired, _, n, volley = fire(w, PENITENCE_VOLLEY)
      check(fired and n[s] == 1, "one volley hit")
      check(bolt[s] > 0 and math.abs(volley[s] - 3 * bolt[s]) <= 2,
        ("a volley of %.0f against a bolt of %.0f"):format(volley[s] or 0, bolt[s] or 0))
    end },

    { "Holy Reach's nova spares an enemy inside Holy Nova's ring", function()
      local w = aimRun()
      own(w, C_NOVA)
      own(w, C_HOLY_FIRE)
      own(w, C_REACH)
      local near, far = park(w, K.SWARMER, 10, 0), park(w, K.SWARMER, 50, 0)
      local _, a = fire(w, HOLY_FIRE)
      local _, b = fire(w, HOLY_FIRE)
      check(a == near and b == far, "both burn")
      local _, _, n = fire(w, HOLY_NOVA)
      eq(n[near], 1, "the burning enemy within 20: Holy Nova alone")
      eq(n[far], 1, "the burning enemy beyond: Holy Reach's nova")
    end },

    { "Searing Light casts at most one free nova per tick", function()
      local w = aimRun({ 6 }, 6)
      own(w, C_NOVA)
      own(w, C_HOLY_FIRE)
      for _ = 1, 3 do own(w, C_SEARING) end
      for i = 1, 24 do park(w, K.SWARMER, 6 + i % 12, i - 12) end
      check(Abil.ultimate(w, T.ownedRow(w, ULT_HALO, w.towerSlot)), "Halo burns every enemy at once")
      local nova = T.ownedRow(w, HOLY_NOVA, w.towerSlot)
      local perTick, total, most = {}, 0, 0
      run(w, w.tick + 400, function(kind, a, b, x, y, v, tick)
        if kind == "area" and b == HOLY_NOVA then
          perTick[tick] = (perTick[tick] or 0) + 1
          total = total + 1
          if perTick[tick] > most then most = perTick[tick] end
        end
      end, function(x)
        -- Holy Nova's own casts kept out: every nova counted is free.
        x.abl.acc[nova] = 300 * 10000
      end)
      check(total > 0, "the burn casts free novas")
      eq(most, 1, "free novas in one tick at most")
    end },

    { "Confounding Flash stuns the 8 nearest within 30 that a stun takes", function()
      local w = aimRun()
      own(w, C_FLASH)
      local boss = park(w, K.BOSS, 5, 0)
      local pack = {}
      for i = 1, 10 do pack[i] = park(w, K.SWARMER, 0, 8 + 2 * i) end
      local out = park(w, K.SWARMER, -32, 0)
      check(fire(w, FLASH), "fires")
      local held = 0
      for i = 1, 10 do
        if w.ent.stunUntil[pack[i]] >= w.tick + 60 then held = held + 1 end
      end
      eq(held, 8, "swarmers stunned")
      check(w.ent.stunUntil[pack[9]] <= w.tick and w.ent.stunUntil[pack[10]] <= w.tick, "the nearest 8")
      check(w.ent.stunUntil[boss] <= w.tick, "the boss is skipped")
      check(w.ent.stunUntil[out] <= w.tick, "beyond 30: untouched")
    end },

    { "Mind Control holds the healthiest enemy but never a boss", function()
      local w = aimRun({ 11, 12, 13 }, 11)
      own(w, C_MIND_CONTROL)
      local boss = park(w, K.BOSS, 20, 0)
      local fired, first = fire(w, DOMINATE)
      check(not fired and first == 0, "a boss alone: it waits")
      local g = park(w, K.SWARMER, 30, 0)
      check(w.ent.hp[boss] > w.ent.hp[g], "the boss has the most health")
      fired, first = fire(w, DOMINATE)
      check(fired and first == g, "the swarmer, not the boss")
      check(w.ent.stunUntil[g] >= w.tick + 200, "held 10 s")
    end },

    { "Returning Light hits every enemy again 20 ticks after Halo", function()
      local w = newRun({ 6, 7, 8, 9, 10 }, 6)
      own(w, C_NOVA)
      local halo, back = {}, {}
      run(w, 400, function(kind, a, b, x, y, v, tick)
        if kind == "area" and b == ULT_HALO then halo[#halo + 1] = tick end
        if kind == "area" and b == HALO_RETURN then back[#back + 1] = tick end
      end, function(x)
        if x.tick == 100 then Sim.queueInput(x, "ult") end
      end)
      eq(#halo, 1, "Halo once")
      eq(#back, 1, "and back once")
      eq(back[1], halo[1] + 20, "20 ticks later")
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
