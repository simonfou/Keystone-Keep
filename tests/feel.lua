-- Feel measures of headless runs: where the tower side's damage lands,
-- where enemies die, how many stand on the board and what hurts the
-- tower, over runs that Balance.play plays (tests/balance.lua). Shared by
-- tests/generic.lua (the feel gates), tests/run.lua and tools/feel.lua.
-- Called with the Balance table; returns Feel.
--
-- A measured run is Balance.play's own run. For its length, wrappers
-- stand in for Sim.Effect.hurt (every hit, damage over time tick, reflect
-- and enemy attack that removes health), Sim.Buff.absorb (what the
-- tower's shields soak) and Sim.Effect.explode (a fuse enemy dying with
-- its own attack); each calls the original with the same arguments and
-- returns what it returns, and every original is back in place when the
-- run ends, by error too. Attribution reads the caller with debug:
-- an ability hit is Effect.lua's local hit (the ability of the row in
-- cache.ctx), a tick is Status.lua's local runSlot (the status index in
-- its local p), a reflect is Effect.damage called from Trigger.lua, an
-- enemy bolt has Enemy.lua's resolveCast on the stack. What none of them
-- covers counts as unattributed.
--
-- Feel.attach measures a world a test drives itself the same way.
--
-- Tower-side damage is health an Effect.hurt call removes from an enemy
-- when its source is not an enemy: Armor applied, overkill left out. A
-- death counts when such a call reports one. An enemy hurt by an enemy
-- (itself included) counts apart, as enemy-side damage and deaths, in
-- no share; a death that no Effect.hurt call reports is not seen, but
-- for a fuse's: an enemy that dies with its own attack (Effect.explode)
-- counts apart, as a fuse death, in no share, since no hit killed it.
--
-- Enemy casts are read from the events the run pushes: a wrapper stands
-- in for Sim.World.pushEvent the same way. A cast counts where it starts
-- (castStart), by its kind and its caster's distance then: within RING,
-- from RING to CAST_REACH, beyond CAST_REACH. It ends finished (cast),
-- interrupted (a castStop that an interrupt event names: an Interrupt
-- ability stopped it) or stopped otherwise (any other castStop: a stun, a
-- knock, a lockout, a bolt out of reach when it resolves); a cast with
-- none of the three was still under way when its caster died or the run
-- ended, or was a heal that found nobody hurt in reach.
--
-- Distances are arena units from the tower's centre, rounded to 1/16
-- unit (positions on a ray are floored sim units, so an archer stopped at
-- 45 reads 45.004). Buckets are upper-inclusive: 0-16, 16-28, 28-45,
-- 45-70 and beyond 70; within 28 is the first two. An ordinary enemy
-- carries neither the boss nor the elite flag. The board is sampled at
-- the end of every step that moves the tick (draft time left out): every
-- enemy alive counts, bosses and elites included; the tower and its
-- allies do not.

local Balance = ...
local Feel = {}

Feel.RING = 28
Feel.BUCKETS = { 16, 28, 45, 70 }
Feel.BUCKET_NAMES = { "0-16", "16-28", "28-45", "45-70", "70+" }
-- A crowd: this many enemies or more within RING.
Feel.CROWD = 3
-- The far bound of the middle cast zone: the reach of most interrupts.
Feel.CAST_REACH = 60
Feel.CAST_ZONES = 3
-- Cast kinds in report order (Defs.CAST_BOLT, CAST_HEAL, CAST_SUMMON).
Feel.CAST_KINDS = { "bolts", "heals", "summons" }

-- The feel gates' runs: GATE_SEEDS seeds 1000 + 7919 * i (tools/balance.lua's),
-- the first ones in i order, as many of each run threat on content that
-- draws them (Feel.gateSeeds), the family picker, at the class's
-- gateLevel.
Feel.GATE_SEEDS = 8

-- The gates' default limits, by role, in percent where a share. A min
-- limit fails under it, a max limit over it:
--   nearDamage  min share of the damage on ordinary enemies that lands
--               within RING
--   nearDeaths  min share of ordinary enemies that die within RING
--   farDeaths   min share of ordinary enemies that die beyond RING
--   crowdTicks  min share of ticks with CROWD or more enemies within RING
--   aliveMean   min mean of enemies alive per tick
--   aliveMax    max enemies alive at once
Feel.LIMITS = {
  nearDamage = "min", nearDeaths = "min", farDeaths = "min", crowdTicks = "min", aliveMean = "min",
  aliveMax = "max",
}
Feel.GATES = {
  melee = { nearDamage = 60, nearDeaths = 60, crowdTicks = 40, aliveMean = 25, aliveMax = 250 },
  ranged = { farDeaths = 60, aliveMax = 250 },
}
local LIMIT_ORDER = { "nearDamage", "nearDeaths", "farDeaths", "crowdTicks", "aliveMean", "aliveMax" }

function Feel.seed(i) return 1000 + 7919 * i end

-- The first n gate seeds.
function Feel.seeds(n)
  local out = {}
  for i = 1, n do out[i] = Feel.seed(i) end
  return out
end

-- The feel gates' seeds for content set: on content that draws run
-- threats, the first GATE_SEEDS / threatN seeds (rounded down) of each
-- threat in i order, so that every threat weighs alike; otherwise the
-- first GATE_SEEDS. That makes GATE_SEEDS seeds when threatN divides it,
-- fewer otherwise (6 of 8 with three threats). On content that draws
-- family pairs too (two or more), a seed is taken only while its pair has
-- fewer than its share: those seeds over the pairs rounded down, and one
-- more for the first pairs to reach it while the remainder lasts. So the
-- pairs' counts differ by one at most: n seeds read each of up to n pairs
-- once at least, and n distinct pairs of more. Raises when the first
-- GATE_SCAN seeds hold too few.
Feel.GATE_SCAN = 1000
function Feel.gateSeeds(Sim, set)
  local n = Feel.GATE_SEEDS
  local spec = Sim.compile(Sim.contentFor(set))
  local pairN = spec.pairN or 0
  if spec.threatN == 0 and pairN <= 1 then return Feel.seeds(n) end
  local threatN = math.max(spec.threatN, 1)
  local want = math.floor(n / threatN)
  local total = want * threatN
  local share = pairN > 1 and math.floor(total / pairN) or total
  local over = pairN > 1 and total % pairN or 0
  local per, perPair, out, i = {}, {}, {}, 0
  for t = 1, threatN do per[t] = 0 end
  for p = 1, math.max(pairN, 1) do perPair[p] = 0 end
  while #out < total do
    if i == Feel.GATE_SCAN then
      for t = 1, threatN do
        if per[t] < want and pairN <= 1 then error(("no seed draws threat %d in the first %d"):format(t, i), 0) end
      end
      error(("too few seeds of some threat and pair in the first %d"):format(i), 0)
    end
    i = i + 1
    local seed = Feel.seed(i)
    local t = spec.threatN > 0 and Sim.World.threatOf(spec, seed) or 1
    local p = pairN > 1 and Sim.World.pairOf(spec, seed) or 1
    if per[t] < want and (perPair[p] < share or perPair[p] == share and over > 0) then
      if perPair[p] == share then over = over - 1 end
      per[t] = per[t] + 1
      perPair[p] = perPair[p] + 1
      out[#out + 1] = seed
    end
  end
  return out
end

local function hasBit(v, b) return math.floor(v / b) % 2 == 1 end

local function inc(t, k, v) t[k] = (t[k] or 0) + (v or 1) end

local function bucketOf(d)
  d = math.floor(d * 16 + 0.5) / 16
  for i, top in ipairs(Feel.BUCKETS) do
    if d <= top then return i end
  end
  return #Feel.BUCKETS + 1
end
Feel.bucketOf = bucketOf

local function zeros() return { 0, 0, 0, 0, 0 } end

-- An empty cell: what Feel.play adds its runs to.
function Feel.newCell(class, picker, level)
  return {
    class = class, picker = picker, level = level,
    runs = 0, wins = 0, waveSum = 0, tickSum = 0, results = {},
    -- damage by the target's distance bucket at the hit: on every enemy,
    -- on ordinary ones; MELEE-tagged direct hits and MELEE damage over
    -- time (a status with the tag or put by an ability with it)
    dmgAll = zeros(), dmgOrd = zeros(), meleeDist = zeros(),
    meleeAll = 0, meleeOrd = 0, meleeDotAll = 0, meleeDotOrd = 0, unattributed = 0,
    -- per source key: { id, dot, melee, role, dmg }
    ab = {},
    -- deaths by distance bucket: every enemy, ordinary ones
    deathAll = zeros(), deathOrd = zeros(),
    -- enemies hurt by enemies: damage and deaths
    enemySide = 0, enemySideDeaths = 0,
    -- enemies that died with their own attack (a fuse)
    fuseDeaths = 0,
    -- per tick: enemies alive, enemies within RING (value -> ticks)
    alive = {}, ring = {},
    -- damage the tower takes (health removed and shield absorbed) by
    -- category (melee, ranged, bolt) and by enemy kind
    taken = 0, absorbed = 0, takenCat = {}, takenKind = {}, killers = {},
    -- enemy casts: casts[kind][zone] = { started, interrupted, stopped,
    -- finished }
    casts = {},
  }
end

-- The cast zone of a distance: 1 within RING, 2 up to CAST_REACH, 3
-- beyond, rounded as bucketOf rounds.
local function castZoneOf(d)
  d = math.floor(d * 16 + 0.5) / 16
  if d <= Feel.RING then return 1 end
  if d <= Feel.CAST_REACH then return 2 end
  return 3
end
Feel.castZoneOf = castZoneOf

-- The record of cell for casts of kind started in zone.
local function castRecord(cell, kind, zone)
  local byKind = cell.casts[kind]
  if not byKind then
    byKind = {}
    cell.casts[kind] = byKind
  end
  local rec = byKind[zone]
  if not rec then
    rec = { started = 0, interrupted = 0, stopped = 0, finished = 0 }
    byKind[zone] = rec
  end
  return rec
end

local function upvalue(fn, name)
  local i = 1
  while true do
    local n, v = debug.getupvalue(fn, i)
    if not n then return nil end
    if n == name then return v end
    i = i + 1
  end
end

local function onStack(fn, name, lo, hi)
  for l = lo, hi do
    local i = debug.getinfo(l, "fn")
    if not i then return false end
    if (fn and i.func == fn) or (not fn and i.name == name) then return true end
  end
  return false
end

-- What the static attribution of a world's spec needs: per ability, its
-- id and MELEE tag; per status, its id and whether it counts as MELEE.
local function specInfo(Sim, spec)
  local D = Sim.Defs
  local ab, st = {}, {}
  for a, as in ipairs(spec.abilities) do
    ab[a] = { id = as.id, melee = hasBit(as.tags or 0, D.TAG_MELEE), status = as.status or 0 }
  end
  for p, sp in ipairs(spec.statuses or {}) do
    local melee = hasBit(sp.tags or 0, D.TAG_MELEE)
    for a = 1, #ab do
      if ab[a].status == p and ab[a].melee then melee = true end
    end
    st[p] = { id = sp.id, melee = melee }
  end
  return { ab = ab, st = st }
end

local cur

-- The wrappers for one Sim; install() puts them in place and returns the
-- function that puts the originals back.
local function wrappers(Sim)
  local World, Effect, Buff, D = Sim.World, Sim.Effect, Sim.Buff, Sim.Defs
  local SUB = World.SUB
  local HIT_FN = upvalue(Effect.strike, "hit")
  local RUNSLOT_FN = upvalue(Sim.Status.run, "runSlot")
  local RESOLVE_FN = upvalue(Sim.Enemy.act, "resolveCast")
  local origHurt, origAbsorb, origExplode = Effect.hurt, Buff.absorb, Effect.explode
  local origPush = World.pushEvent

  local function distOf(w, s)
    local ent, t = w.ent, w.towerSlot
    local dx, dy = ent.x[s] - ent.x[t], ent.y[s] - ent.y[t]
    return math.sqrt(dx * dx + dy * dy) / SUB
  end

  -- Called from a wrapper: level 2 is the wrapper, 3 its caller.
  local function enemyCategory(w, src)
    if onStack(RESOLVE_FN, "resolveCast", 3, 8) then return "bolt" end
    if w.ent.range[src] > 0 then return "ranged" end
    return "melee"
  end

  -- The tower side's source of a hurt call: a key and its record fields.
  local function keepSource(w, src)
    local caller = debug.getinfo(3, "fS")
    local fn, source = caller and caller.func, caller and caller.short_src or "?"
    local info = cur.info
    if fn == HIT_FN or (not HIT_FN and source:match("Effect%.lua$")) then
      local a = w.abl.spec[w.cache.ctx.row]
      local ai = info.ab[a]
      if ai then
        local role = w.ent.role[src]
        local roleName = role == D.ROLE_TOWER and "tower" or role == D.ROLE_PET and "pet"
          or role == D.ROLE_WARD and "ward" or ("role" .. tostring(role))
        return "A" .. ai.id .. ":" .. roleName, ai.id, false, ai.melee, roleName
      end
    elseif fn == RUNSLOT_FN or (not RUNSLOT_FN and source:match("Status%.lua$")) then
      local p
      local i = 1
      while true do
        local n, v = debug.getlocal(3, i)
        if not n then break end
        if n == "p" then p = v end
        i = i + 1
      end
      local si = p and info.st[p]
      if si then return "S" .. si.id, si.id, true, si.melee, "dot" end
    elseif fn == Effect.damage then
      local up = debug.getinfo(4, "S")
      if up and up.short_src:match("Trigger%.lua$") then return "reflect", 0, false, false, "reflect" end
    end
    return "unattributed", 0, false, false, "?"
  end

  local function hurt(w, src, tgt, amount, crit, armor)
    if not cur or cur.w ~= w then return origHurt(w, src, tgt, amount, crit, armor) end
    local ent = w.ent
    local tgtTeam, srcTeam = ent.team[tgt], ent.team[src]
    local towerSide = tgtTeam == World.TEAM_ENEMY and srcTeam ~= World.TEAM_ENEMY
    local key, id, dot, melee, role, cat
    if towerSide then
      key, id, dot, melee, role = keepSource(w, src)
    elseif srcTeam == World.TEAM_ENEMY and tgtTeam ~= World.TEAM_ENEMY then
      cat = enemyCategory(w, src)
    end
    local flags = ent.flags[tgt] or 0
    local died, removed = origHurt(w, src, tgt, amount, crit, armor)
    local c = cur.cell
    if tgtTeam == World.TEAM_ENEMY and not towerSide then
      c.enemySide = c.enemySide + removed
      if died then c.enemySideDeaths = c.enemySideDeaths + 1 end
    elseif towerSide then
      local ord = not hasBit(flags, D.FLAG_BOSS) and not hasBit(flags, D.FLAG_ELITE)
      local b = bucketOf(distOf(w, tgt))
      c.dmgAll[b] = c.dmgAll[b] + removed
      if ord then c.dmgOrd[b] = c.dmgOrd[b] + removed end
      if melee then
        c.meleeDist[b] = c.meleeDist[b] + removed
        if dot then
          c.meleeDotAll = c.meleeDotAll + removed
          if ord then c.meleeDotOrd = c.meleeDotOrd + removed end
        else
          c.meleeAll = c.meleeAll + removed
          if ord then c.meleeOrd = c.meleeOrd + removed end
        end
      end
      if key == "unattributed" then c.unattributed = c.unattributed + removed end
      local a = c.ab[key]
      if not a then
        a = { id = id, dot = dot, melee = melee, role = role, dmg = 0 }
        c.ab[key] = a
      end
      a.dmg = a.dmg + removed
      if died then
        c.deathAll[b] = c.deathAll[b] + 1
        if ord then c.deathOrd[b] = c.deathOrd[b] + 1 end
      end
    elseif srcTeam == World.TEAM_ENEMY and tgt == w.towerSlot then
      inc(c.takenCat, cat, removed)
      inc(c.takenKind, ent.kind[src], removed)
      c.taken = c.taken + removed
      if died then cur.killer = ent.kind[src] .. "/" .. cat end
    end
    return died, removed
  end

  local function absorb(w, src, amount)
    local left = origAbsorb(w, src, amount)
    if cur and cur.w == w and w.ent.team[src] == World.TEAM_ENEMY and amount > left then
      local c = cur.cell
      local soaked = amount - left
      inc(c.takenCat, enemyCategory(w, src), soaked)
      inc(c.takenKind, w.ent.kind[src], soaked)
      c.taken = c.taken + soaked
      c.absorbed = c.absorbed + soaked
    end
    return left
  end

  local function explode(w, s)
    if cur and cur.w == w then cur.cell.fuseDeaths = cur.cell.fuseDeaths + 1 end
    return origExplode(w, s)
  end

  -- Enemy casts, from the run's own events. An interrupt's castStop comes
  -- just before its interrupt event, which names the caster as b.
  local function pushEvent(w, kind, a, b, x, y, v)
    if cur and cur.w == w then
      if kind == "castStart" then
        local t = w.towerSlot
        local dx, dy = x - w.ent.x[t], y - w.ent.y[t]
        local rec = castRecord(cur.cell, b, castZoneOf(math.sqrt(dx * dx + dy * dy) / SUB))
        rec.started = rec.started + 1
        cur.casting[a] = rec
      elseif kind == "cast" then
        local rec = cur.casting[a]
        if rec then
          rec.finished = rec.finished + 1
          cur.casting[a] = nil
        end
      elseif kind == "castStop" then
        local rec = cur.casting[a]
        if rec then
          rec.stopped = rec.stopped + 1
          cur.casting[a] = nil
          cur.stopId, cur.stopRec = a, rec
        end
      elseif kind == "interrupt" then
        if cur.stopRec and cur.stopId == b then
          cur.stopRec.stopped = cur.stopRec.stopped - 1
          cur.stopRec.interrupted = cur.stopRec.interrupted + 1
        end
        cur.stopId, cur.stopRec = nil, nil
      end
    end
    return origPush(w, kind, a, b, x, y, v)
  end

  return function()
    Effect.hurt, Buff.absorb, Effect.explode, World.pushEvent = hurt, absorb, explode, pushEvent
    return function()
      Effect.hurt, Buff.absorb, Effect.explode, World.pushEvent = origHurt, origAbsorb, origExplode, origPush
    end
  end
end

-- Measures world w into cell from now on: puts the wrappers in place and
-- returns sample(), which adds the board as it stands to the per-tick
-- counts, and detach(), which puts the originals back. One world at a
-- time: attaching another while one is attached raises.
function Feel.attach(Sim, w, cell)
  if cur then error("feel: a world is already attached", 0) end
  local World = Sim.World
  local ENEMY = World.TEAM_ENEMY
  -- Within RING as bucketOf rounds: under RING + 1/32 unit.
  local RING2 = (Feel.RING * World.SUB + World.SUB / 32) ^ 2
  cur = { w = w, cell = cell, info = specInfo(Sim, w.spec), casting = {} }
  local restore = wrappers(Sim)()
  local function sample()
    local ent, t = w.ent, w.towerSlot
    local tx, ty = ent.x[t], ent.y[t]
    local alive, ring = 0, 0
    for i = 1, ent.orderN do
      local s = ent.order[i]
      if ent.alive[s] and ent.team[s] == ENEMY then
        alive = alive + 1
        local dx, dy = ent.x[s] - tx, ent.y[s] - ty
        if dx * dx + dy * dy < RING2 then ring = ring + 1 end
      end
    end
    inc(cell.alive, alive)
    inc(cell.ring, ring)
  end
  local function detach()
    if cur and cur.w == w then
      restore()
      cur = nil
    end
  end
  return sample, detach
end

-- Plays one run with Balance.play (the same arguments) and adds what it
-- shows to cell. Returns Balance.play's result; an error inside the run
-- comes out with its traceback.
function Feel.play(Sim, class, pickerName, keystone, seed, loadout, opts, cell)
  local sample, detach, killer
  local sampled = 0
  local o = {}
  for k, v in pairs(opts or {}) do o[k] = v end
  local innerStart, innerAfter = o.start, o.after
  o.start = function(w)
    sample, detach = Feel.attach(Sim, w, cell)
    if innerStart then innerStart(w) end
  end
  o.after = function(w)
    if w.tick ~= sampled then
      sampled = w.tick
      sample()
    end
    if innerAfter then innerAfter(w) end
  end
  local ok, r = xpcall(function() return Balance.play(Sim, class, pickerName, keystone, seed, loadout, o) end,
    function(e) return debug.traceback(tostring(e), 2) end)
  killer = cur and cur.killer
  if detach then detach() end
  if not ok then error(r, 0) end
  cell.runs = cell.runs + 1
  if r.status == "won" then cell.wins = cell.wins + 1 end
  if r.status == "lost" then inc(cell.killers, killer or "?") end
  cell.waveSum = cell.waveSum + r.wave
  cell.tickSum = cell.tickSum + r.tick
  cell.results[#cell.results + 1] = r.status == "won" and "W" or tostring(r.wave)
  return r
end

-- A cell of class with pickerName at keystone level over the seeds
-- listed, with tools/balance.lua's default loadout (no nodes, no
-- ultimate, no Keep ranks) and opts as Balance.play takes them.
function Feel.measure(Sim, class, pickerName, level, seeds, opts)
  local cell = Feel.newCell(class, pickerName, level)
  local at = Balance.loadoutAt(Sim, class, { nodes = 0, ult = 0, keep = {} }, level)
  for _, seed in ipairs(seeds) do Feel.play(Sim, class, pickerName, level, seed, at, opts, cell) end
  return cell
end

local function sum(t)
  local s = 0
  for _, v in pairs(t) do s = s + v end
  return s
end

local function pct(a, b)
  if b == 0 then return 0 end
  return 100 * a / b
end

-- Mean, median, 95th percentile and max of a histogram {value = ticks};
-- a percentile is the least value whose cumulative ticks reach that
-- share of all ticks.
function Feel.histStats(h)
  local keys, n, s = {}, 0, 0
  for v, k in pairs(h) do
    keys[#keys + 1] = v
    n = n + k
    s = s + v * k
  end
  table.sort(keys)
  local function q(p)
    local acc = 0
    for _, v in ipairs(keys) do
      acc = acc + h[v]
      if acc >= p * n then return v end
    end
    return keys[#keys] or 0
  end
  return n > 0 and s / n or 0, q(0.5), q(0.95), keys[#keys] or 0, n
end

-- What a cell's numbers come to; shares in percent, 0 when nothing was
-- there to share.
function Feel.stats(cell)
  local s = {}
  local dAll, dOrd = sum(cell.dmgAll), sum(cell.dmgOrd)
  s.damage, s.ordDamage = dAll, dOrd
  s.nearDamage = pct(cell.dmgOrd[1] + cell.dmgOrd[2], dOrd)
  s.nearDamageAll = pct(cell.dmgAll[1] + cell.dmgAll[2], dAll)
  s.melee = pct(cell.meleeAll, dAll)
  s.meleeDot = pct(cell.meleeAll + cell.meleeDotAll, dAll)
  s.meleeOrd = pct(cell.meleeOrd, dOrd)
  s.meleeDotOrd = pct(cell.meleeOrd + cell.meleeDotOrd, dOrd)
  s.meleeNear = pct(cell.meleeDist[1] + cell.meleeDist[2], sum(cell.meleeDist))
  s.unattributed = pct(cell.unattributed, dAll)
  local nAll, nOrd = sum(cell.deathAll), sum(cell.deathOrd)
  s.deaths, s.ordDeaths = nAll, nOrd
  s.deathAll, s.deathOrd = {}, {}
  for b = 1, 5 do
    s.deathAll[b] = pct(cell.deathAll[b], nAll)
    s.deathOrd[b] = pct(cell.deathOrd[b], nOrd)
  end
  s.nearDeaths = pct(cell.deathOrd[1] + cell.deathOrd[2], nOrd)
  s.farDeaths = nOrd > 0 and 100 - s.nearDeaths or 0
  s.aliveMean, s.aliveMedian, s.aliveP95, s.aliveMax, s.ticks = Feel.histStats(cell.alive)
  local crowd = 0
  for v, k in pairs(cell.ring) do
    if v >= Feel.CROWD then crowd = crowd + k end
  end
  s.crowdTicks = pct(crowd, s.ticks)
  s.runs = cell.runs
  s.winRate = pct(cell.wins, cell.runs)
  s.meanWave = cell.runs > 0 and cell.waveSum / cell.runs or 0
  s.taken, s.absorbed = cell.taken, cell.absorbed
  s.enemySide, s.enemySideDeaths = cell.enemySide, cell.enemySideDeaths
  s.fuseDeaths = cell.fuseDeaths
  -- casts[kind][zone] and casts[kind].all, casts.all: started, and the
  -- shares of them interrupted, stopped otherwise and finished.
  local function share(rec)
    return { started = rec.started, interrupted = pct(rec.interrupted, rec.started),
      stopped = pct(rec.stopped, rec.started), finished = pct(rec.finished, rec.started) }
  end
  local function add(into, rec)
    for _, k in ipairs({ "started", "interrupted", "stopped", "finished" }) do into[k] = into[k] + rec[k] end
  end
  local none = { started = 0, interrupted = 0, stopped = 0, finished = 0 }
  local every = { started = 0, interrupted = 0, stopped = 0, finished = 0 }
  s.casts = {}
  for kind = 1, #Feel.CAST_KINDS do
    local total = { started = 0, interrupted = 0, stopped = 0, finished = 0 }
    local out = {}
    for zone = 1, Feel.CAST_ZONES do
      local rec = (cell.casts[kind] or {})[zone] or none
      out[zone] = share(rec)
      add(total, rec)
    end
    out.all = share(total)
    add(every, total)
    s.casts[kind] = out
  end
  s.casts.all = share(every)
  s.takenCat = {}
  for _, k in ipairs({ "melee", "ranged", "bolt" }) do s.takenCat[k] = pct(cell.takenCat[k] or 0, cell.taken) end
  return s
end

-- The feel gates a class's options set, in family order: { family, role,
-- limits }, limits being the role's GATES row with the option's own
-- values over it. options.feel = { [f] = role or { role = role, <limit>
-- = value, ... } }, f 1 to 3, role "melee" or "ranged", each limit one of
-- LIMITS. A family it does not list has no gate. Raises on anything else.
function Feel.gates(options)
  local out = {}
  local feel = options and options.feel
  if feel == nil then return out end
  if type(feel) ~= "table" then error("feel: a table of families", 0) end
  for f in pairs(feel) do
    if f ~= 1 and f ~= 2 and f ~= 3 then error("feel: family " .. tostring(f) .. " is not 1, 2 or 3", 0) end
  end
  for f = 1, 3 do
    local entry = feel[f]
    if entry ~= nil then
      if type(entry) == "string" then entry = { role = entry } end
      if type(entry) ~= "table" then error("feel: family " .. f .. " is a role or a table", 0) end
      local base = Feel.GATES[entry.role]
      if not base then error("feel: family " .. f .. "'s role " .. tostring(entry.role) .. " is not melee or ranged", 0) end
      local limits = {}
      for k, v in pairs(base) do limits[k] = v end
      for k, v in pairs(entry) do
        if k ~= "role" then
          if not Feel.LIMITS[k] then error("feel: family " .. f .. ": no limit named " .. tostring(k), 0) end
          if type(v) ~= "number" then error("feel: family " .. f .. "'s " .. k .. " is not a number", 0) end
          limits[k] = v
        end
      end
      out[#out + 1] = { family = f, role = entry.role, limits = limits }
    end
  end
  return out
end

local UNIT = { nearDamage = "%", nearDeaths = "%", farDeaths = "%", crowdTicks = "%", aliveMean = "", aliveMax = "" }

-- The limits of gate that the stats s miss, as lines, in LIMIT_ORDER.
function Feel.judge(s, gate)
  local out = {}
  for _, k in ipairs(LIMIT_ORDER) do
    local limit = gate.limits[k]
    if limit then
      local v = s[k]
      if Feel.LIMITS[k] == "min" and v < limit then
        out[#out + 1] = ("%s %.1f%s under %s%s"):format(k, v, UNIT[k], tostring(limit), UNIT[k])
      elseif Feel.LIMITS[k] == "max" and v > limit then
        out[#out + 1] = ("%s %.1f%s over %s%s"):format(k, v, UNIT[k], tostring(limit), UNIT[k])
      end
    end
  end
  return out
end

-- A kind's name in a report: its name in Content.roster.kinds or, when
-- the legacy test set is loaded, Content.legacyKinds, lowercased; any
-- other kind by its number and, on a boss or an elite of content's
-- roster, that flag. A list content lacks is passed over.
function Feel.kindName(Sim, Content, k, content)
  local lists = { Content.roster.kinds, Content.legacyKinds }
  for i = 1, 2 do
    for name, v in pairs(lists[i] or {}) do
      if v == k then return name:lower() end
    end
  end
  for _, e in ipairs(content.enemies) do
    if e.kind == k then
      local flags = e.flags or 0
      if Sim.Int.hasBit(flags, Sim.Defs.FLAG_BOSS) then return ("kind %d (boss)"):format(k) end
      if Sim.Int.hasBit(flags, Sim.Defs.FLAG_ELITE) then return ("kind %d (elite)"):format(k) end
    end
  end
  return "kind " .. tostring(k)
end

local function pctText(a, b)
  if b == 0 then return "-" end
  return ("%.1f%%"):format(100 * a / b)
end

local function sortedBy(t, value)
  local keys = {}
  for k in pairs(t) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b)
    local va, vb = value(t[a]), value(t[b])
    if va ~= vb then return va > vb end
    return tostring(a) < tostring(b)
  end)
  return keys
end

-- tools/feel.lua's report of a cell (that file lists its lines), Content
-- being the namespace's: names, the class's family names; gate, the feel
-- gate whose verdict it adds, or nil; ability and status, the names of
-- the class's abilities and statuses by id (an id with none prints as its
-- key); write takes each piece of text.
function Feel.report(Sim, Content, cell, names, gate, ability, status, write)
  local s = Feel.stats(cell)
  local content = Content.sets[cell.class]
  local runs = cell.runs
  local w = write
  local function kindOf(k) return Feel.kindName(Sim, Content, k, content) end
  w(("\n%s %s%s, keystone %d, %d seeds: wins %.0f%%, mean wave %.1f [%s]\n"):format(cell.class, cell.picker,
    names and Balance.familyOf(cell.picker, names) and (" (" .. names[Balance.familyOf(cell.picker, names)] .. ")")
      or "", cell.level, runs, s.winRate, s.meanWave, table.concat(cell.results, " ")))
  w(("  damage %.0f/run: ordinary enemies %.1f%% within %d, MELEE %.1f%% (+DoT %.1f%%); "
    .. "all enemies %.1f%% within %d, MELEE %.1f%% (+DoT %.1f%%); MELEE damage within %d %.1f%%%s\n"):format(
    s.damage / runs, s.nearDamage, Feel.RING, s.meleeOrd, s.meleeDotOrd, s.nearDamageAll, Feel.RING, s.melee,
    s.meleeDot, Feel.RING, s.meleeNear, s.unattributed > 0 and (", unattributed %.1f%%"):format(s.unattributed) or ""))
  local top = {}
  for i, key in ipairs(sortedBy(cell.ab, function(a) return a.dmg end)) do
    if i > 5 then break end
    local a = cell.ab[key]
    local nm = key == "reflect" and "reflect" or key == "unattributed" and "unattributed"
      or (a.dot and status[a.id] or ability[a.id]) or key
    local tags = {}
    if a.melee then tags[#tags + 1] = "MELEE" end
    if a.role ~= "tower" and a.role ~= "dot" then tags[#tags + 1] = a.role end
    top[#top + 1] = ("%s%s %s"):format(nm, #tags > 0 and (" (" .. table.concat(tags, ", ") .. ")") or "",
      pctText(a.dmg, s.damage))
  end
  w("  top sources: " .. table.concat(top, "; ") .. "\n")
  local function buckets(t)
    local out = {}
    for b = 1, 5 do out[b] = ("%s %.1f%%"):format(Feel.BUCKET_NAMES[b], t[b]) end
    return table.concat(out, ", ")
  end
  w(("  deaths %.1f/run: all %s\n"):format(s.deaths / runs, buckets(s.deathAll)))
  w(("    ordinary %s; %.1f%% within %d, %.1f%% beyond\n"):format(buckets(s.deathOrd), s.nearDeaths, Feel.RING,
    s.farDeaths))
  w(("  alive per tick: mean %.1f, median %d, p95 %d, max %d; ticks with %d+ within %d: %.1f%%\n"):format(
    s.aliveMean, s.aliveMedian, s.aliveP95, s.aliveMax, Feel.CROWD, Feel.RING, s.crowdTicks))
  local kinds = {}
  for i, k in ipairs(sortedBy(cell.takenKind, function(v) return v end)) do
    if i > 5 then break end
    kinds[#kinds + 1] = ("%s %s"):format(kindOf(k), pctText(cell.takenKind[k], cell.taken))
  end
  w(("  damage taken %.0f/run (absorbed %s): melee %.1f%%, ranged %.1f%%, bolt %.1f%%; by kind %s\n"):format(
    cell.taken / runs, pctText(cell.absorbed, cell.taken), s.takenCat.melee, s.takenCat.ranged, s.takenCat.bolt,
    #kinds > 0 and table.concat(kinds, ", ") or "-"))
  local killers = {}
  for _, k in ipairs(sortedBy(cell.killers, function(v) return v end)) do
    local kind, cat = k:match("^(%d+)/(.+)$")
    killers[#killers + 1] = ("%s/%s x%d"):format(kind and kindOf(tonumber(kind)) or k, cat or "?",
      cell.killers[k])
  end
  if #killers > 0 then w("  killing blows in lost runs: " .. table.concat(killers, ", ") .. "\n") end
  if s.enemySide > 0 or s.enemySideDeaths > 0 then
    w(("  enemies hurt by enemies: damage %.0f/run, deaths %.1f/run\n"):format(s.enemySide / runs,
      s.enemySideDeaths / runs))
  end
  if s.fuseDeaths > 0 then
    w(("  fuse deaths (died with their own attack, in no share above): %.1f/run\n"):format(s.fuseDeaths / runs))
  end
  if s.casts.all.started > 0 then
    w(("  casts %.1f/run: interrupted %.1f%%, stopped otherwise %.1f%%, finished %.1f%%\n"):format(
      s.casts.all.started / runs, s.casts.all.interrupted, s.casts.all.stopped, s.casts.all.finished))
    local zoneNames = { ("within %d"):format(Feel.RING), ("%d-%d"):format(Feel.RING, Feel.CAST_REACH),
      ("beyond %d"):format(Feel.CAST_REACH) }
    for kind, name in ipairs(Feel.CAST_KINDS) do
      local c = s.casts[kind]
      if c.all.started > 0 then
        local zones = {}
        for zone = 1, Feel.CAST_ZONES do
          local z = c[zone]
          if z.started > 0 then
            zones[#zones + 1] = ("%s %.1f (interrupted %.1f%%, stopped otherwise %.1f%%)"):format(zoneNames[zone],
              z.started / runs, z.interrupted, z.stopped)
          end
        end
        w(("    %s %.1f/run: %s\n"):format(name, c.all.started / runs, table.concat(zones, "; ")))
      end
    end
  end
  if gate then
    local missed = Feel.judge(s, gate)
    w(("  feel gate (%s): %s\n"):format(gate.role, #missed == 0 and "holds" or ("misses " .. table.concat(missed, "; "))))
  end
end

-- One line of the numbers the gates read.
function Feel.summary(s)
  return ("damage on ordinary enemies within %d %.1f%%; ordinary deaths within %d %.1f%%, beyond %.1f%%; "
    .. "ticks with %d+ within %d %.1f%%; alive mean %.1f, max %d; wins %.0f%%")
    :format(Feel.RING, s.nearDamage, Feel.RING, s.nearDeaths, s.farDeaths, Feel.CROWD, Feel.RING, s.crowdTicks,
      s.aliveMean, s.aliveMax, s.winRate)
end

return Feel
