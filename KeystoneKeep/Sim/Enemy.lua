local addonName, ns = ...

-- Enemies: each walks its ray straight at the tower, stops at its stop
-- distance and attacks its target on its cooldown: the tower, or the ally
-- that taunted it. A stunned enemy does nothing; a rooted one cannot move
-- but still attacks once in place; a slow scales its speed.
--
-- A caster starts a cast when its cast cooldown is over and it is not
-- locked out: a summoner wherever it stands, instead of moving, any other
-- caster once in position, instead of attacking. A bolt or heal caster
-- with castFrom also starts one on its approach, instead of moving, once
-- it stands within castFrom of its target (the tower: its distance along
-- its ray). While it casts it neither moves nor attacks; the cast resolves
-- castTicks later unless something cancels it (Effect.interruptCast),
-- and it then walks on. A bolt hits the caster's target; a heal restores
-- the most hurt enemy within castRange, and a healer with nobody hurt in
-- range walks on, or attacks once in position; a summon calls castCount
-- enemies of its castEnemy kind on the rays beside the caster's, at its
-- distance from the tower and at the current wave's scale. Bolts and
-- heals scale with the keystone level like enemy damage. Enemy actions
-- never read the grid; a move marks it stale for the keep's queries in
-- the same phase.
--
-- A weakened enemy's attacks and bolts deal less (its strongest weakenBp
-- status), and a cast slowed when it starts takes longer (its strongest
-- castSlowBp status). An attack slow lengthens the cooldown an attack
-- starts by its share; at 10000 (disarmed) the enemy holds its attack.
-- The kind of a stun clears once the enemy acts free of it.
--
-- A melee hit on the tower may be dodged (no damage) or blocked (blockBp
-- of it lands): one PROC draw in spawn order, only when the outcome is
-- uncertain. Ranged attacks and bolts are never avoided; in content with
-- ranged hit-taken triggers they run those triggers at once. A melee hit
-- on a ward or a pet runs the ally-hit triggers at once.
--
-- An enemy with fuse dies with its first attack, once that attack has
-- resolved and its triggers have run, whatever it did (Effect.explode).
-- An enemy with deathEnemy, however it dies, spawns deathCount enemies of
-- that kind where it fell, at the end of the tick (Enemy.splitAll).

local Sim = ns.Sim
local Int = Sim.Int
local World = Sim.World
local Defs = Sim.Defs
local Effect = Sim.Effect
local Trigger = Sim.Trigger
local Rng = Sim.Rng
local Buff = Sim.Buff
local Endless = Sim.Endless
local floorDiv = Int.floorDiv
local bp = Int.bp

local Enemy = {}
Sim.Enemy = Enemy

-- The ray of the k-th add beside ray dir: 4, -4, 8, -8 ... steps away.
local function besideRay(dir, k)
  local off = 4 * floorDiv(k + 1, 2)
  if Int.floorMod(k, 2) == 0 then off = -off end
  return Int.floorMod(dir + off, 256)
end

-- Wild Rage (Raging): a regular or elite enemy at or under the low mark
-- hits rageBp harder; an end boss never does.
local function raging(world, s)
  local cache, ent = world.cache, world.ent
  return cache.rageBp > 0 and ent.hp[s] * Defs.BP <= ent.maxHp[s] * world.spec.lowHpBp
    and not Int.hasBit(ent.flags[s], Defs.FLAG_BOSS)
end
Enemy.raging = raging

-- A bolstered enemy's hit: its damage times (1 + stacks x bp), a point more
-- for the share of the bodies the fraction names (the spawn's rule). Wild
-- Rage joins the same product.
local function bolstered(world, s, dmg, stacks)
  local cache = world.cache
  local f1 = Defs.BP + stacks * cache.bolBp
  local f2 = raging(world, s) and Defs.BP + cache.rageBp or Defs.BP
  local raw = dmg * f1 * f2
  local den = Defs.BP * Defs.BP
  local out = floorDiv(raw, den)
  if Int.floorMod(world.ent.id[s] * 7919 + 4111, Defs.BP) * Defs.BP < raw - out * den then out = out + 1 end
  return out
end

-- Enemy s's damage after its weaken.
local function weakened(world, s, dmg)
  local w = Effect.strongest(world, s, "weakenBp")
  if w > 0 then dmg = bp(dmg, Defs.BP - w) end
  return dmg
end

-- The tick a cast of es that enemy s starts now ends.
local function castEndOf(world, s, es, tick)
  local t = es.castTicks
  if world.spec.anyCastSlow == 1 then
    local slow = Effect.strongest(world, s, "castSlowBp")
    if slow > 0 then t = bp(t, Defs.BP + slow) end
  end
  return tick + t
end

-- The enemy within range of slot s with the lowest health share (in
-- 1/2^20), ties by spawn order, s included; 0 when nobody in range is hurt.
local function mostHurt(world, s, range)
  local ent = world.ent
  local order, alive, team, hp, maxHp = ent.order, ent.alive, ent.team, ent.hp, ent.maxHp
  local ex, ey = ent.x, ent.y
  local x, y = ex[s], ey[s]
  local r2 = range * range
  local SHARE = 1048576
  local ENEMY = World.TEAM_ENEMY
  local best, bestShare = 0, SHARE
  -- Health first: most enemies in a scan are unhurt.
  for i = 1, ent.orderN do
    local o = order[i]
    if hp[o] < maxHp[o] and alive[o] and team[o] == ENEMY then
      local dx, dy = ex[o] - x, ey[o] - y
      if dx * dx + dy * dy <= r2 then
        local share = floorDiv(hp[o] * SHARE, maxHp[o])
        if share < bestShare then best, bestShare = o, share end
      end
    end
  end
  return best
end

local DODGED, BLOCKED = 2, 1

-- How the tower meets a melee hit: 0 it lands, BLOCKED or DODGED. Dodge
-- takes the low draws, block the next ones; nothing is drawn when the
-- outcome is sure.
local function avoidRoll(world)
  local cache = world.cache
  local dodge, block = cache.towerDodge, cache.towerBlock
  if dodge + block <= 0 then return 0 end
  if dodge == 0 and block >= Defs.BP then return BLOCKED end
  local r = Rng.below(world, cache.hProc, Defs.BP)
  if r < dodge then return DODGED end
  if r < dodge + block then return BLOCKED end
  return 0
end

-- A hit from range landed on the tower: its ranged hit-taken triggers run
-- at once.
local function rangedTaken(world, s, dmg)
  local cache = world.cache
  cache.rangedHit = 1
  Trigger.emit(world, Defs.ON_HIT_TAKEN, 0, 0, s, dmg)
  cache.rangedHit = 0
  Trigger.drain(world)
end

-- Resolves the cast of slot s at its target tg, which it reaches from
-- stopD, or from castFrom when that is farther. A bolt whose target is
-- now out of reach (a broken taunt, a new one) fizzles. Returns true if
-- the tower died.
local function resolveCast(world, s, es, tg, stopD)
  local ent = world.ent
  ent.castEnd[s] = 0
  ent.castCd[s] = es.castEvery
  if es.castKind == Defs.CAST_SUMMON then
    World.pushEvent(world, "cast", ent.id[s], 0, ent.x[s], ent.y[s], es.castKind)
    local t = world.towerSlot
    local dx, dy = ent.x[s] - ent.x[t], ent.y[s] - ent.y[t]
    local d = Int.clamp(Int.isqrt(dx * dx + dy * dy), 0, world.spec.spawnDist)
    -- Rays 4, -4, 8, -8 ... away from the caster's: its spawn ray, or the
    -- ray nearest where it stands once it has left it.
    local dir = ent.dir[s]
    if ent.seek[s] == 1 then dir = Int.rayOf(dx, dy) end
    for k = 1, es.castCount do
      local a = World.spawnEnemy(world, es.castEnemy, besideRay(dir, k), d, Endless.scaleAt(world.spec, world.wave))
      -- Called mid-phase, an add runs its first phase next tick.
      if a > 0 then world.cache.acted[a] = world.tick + 1 end
    end
    return false
  end
  local cache = world.cache
  local scale = cache.dmgReg
  if Int.hasBit(es.flags, Defs.FLAG_ELITE) or Int.hasBit(es.flags, Defs.FLAG_BOSS) then scale = cache.dmgBig end
  local power = bp(es.castPower, scale)
  if es.castKind == Defs.CAST_BOLT then
    if cache.rageBp > 0 and raging(world, s) then power = bp(power, Defs.BP + cache.rageBp) end
    if world.spec.anyWeaken == 1 then power = weakened(world, s, power) end
    local dx, dy = ent.x[tg] - ent.x[s], ent.y[tg] - ent.y[s]
    local reach = stopD
    if es.castFrom > reach then reach = es.castFrom end
    if Int.isqrt(dx * dx + dy * dy) > reach + World.SUB then
      World.pushEvent(world, "castStop", ent.id[s], 0, ent.x[s], ent.y[s], ent.lockUntil[s])
      return false
    end
    World.pushEvent(world, "cast", ent.id[s], ent.id[tg], ent.x[s], ent.y[s], es.castKind)
    if tg ~= world.towerSlot then
      Effect.damage(world, s, tg, power, 0)
      return false
    end
    if Effect.damage(world, s, tg, power, 0) then return true end
    if world.spec.anyRanged == 1 then
      rangedTaken(world, s, power)
    elseif world.cache.trq.n > 0 then
      Trigger.drain(world)
    end
    return false
  end
  local h = mostHurt(world, s, es.castRange)
  if h > 0 then
    World.pushEvent(world, "cast", ent.id[s], ent.id[h], ent.x[s], ent.y[s], es.castKind)
    local before = ent.hp[h]
    local hp = before + power
    if hp > ent.maxHp[h] then hp = ent.maxHp[h] end
    ent.hp[h] = hp
    World.pushEvent(world, "heal", ent.id[s], ent.id[h], ent.x[h], ent.y[h], hp - before)
  end
  return false
end

-- Whether slot s starts a cast now: a summoner wherever it stands, any
-- other caster once in position.
local function startsCast(world, s, es, tick)
  local ent = world.ent
  if es.castKind == 0 or ent.castCd[s] > 0 or ent.lockUntil[s] > tick then return false end
  if es.castKind == Defs.CAST_HEAL and mostHurt(world, s, es.castRange) == 0 then return false end
  return true
end

-- Whether slot s, short of its stop distance stopD from its target tg,
-- starts a cast on its approach now: within castFrom of tg (the tower:
-- along its ray; once it has left its ray: straight), and free to cast.
local function startsApproach(world, s, es, tg, stopD, tick)
  local ent = world.ent
  local d = ent.dist[s]
  if ent.seek[s] == 1 then
    local dx, dy = ent.x[tg] - ent.x[s], ent.y[tg] - ent.y[s]
    d = Int.isqrt(dx * dx + dy * dy)
  end
  if d <= stopD or d > es.castFrom then return false end
  return startsCast(world, s, es, tick)
end

-- Walks every live enemy in spawn order: finish or hold a cast, else start
-- one where it stands (a summoner, or a caster on its approach) or move,
-- then cast or attack once in position. An enemy on its ray walks it to the
-- tower. A taunted enemy walks straight at its taunt source and attacks it;
-- once the taunt ends it walks straight at the tower. A melee hit on the
-- tower runs the hit-taken triggers at once, and its block or dodge
-- triggers after them; a dodged hit is no hit taken. Stops as soon as
-- the tower dies.
function Enemy.act(world)
  local ent = world.ent
  local specs = world.spec.enemies
  local order, alive, team = ent.order, ent.alive, ent.team
  local dist, stop, speed, dir, cd = ent.dist, ent.stop, ent.speed, ent.dir, ent.cd
  local castEnd, castCd = ent.castEnd, ent.castCd
  local seek, tgtSlot, tgtId, tgtEnd = ent.seek, ent.tgtSlot, ent.tgtId, ent.tgtEnd
  local ex, ey = ent.x, ent.y
  local stunUntil, rootUntil, slowUntil, slowBp = ent.stunUntil, ent.rootUntil, ent.slowUntil, ent.slowBp
  local UX, UY, UNIT = Int.UX, Int.UY, Int.UNIT
  local acted, grid = world.cache.acted, world.grid
  local tick = world.tick
  local phase = tick + 1
  local weaken = world.spec.anyWeaken == 1
  local avoid = world.spec.anyAvoid == 1
  local ranged = world.spec.anyRanged == 1
  local ctl = world.spec.anyCtl == 1
  local atkSlow = world.spec.anyAtkSlow == 1
  local allyHit = world.spec.anyAllyHit == 1
  local approach = world.spec.anyCastFrom == 1
  local fuses = world.spec.anyFuse == 1
  local ctlBits, atkSlowBp, atkSlowUntil = ent.ctlBits, ent.atkSlowBp, ent.atkSlowUntil
  local BP = Defs.BP
  local trq = world.cache.trq
  local t = world.towerSlot
  local tx, ty = ex[t], ey[t]
  for i = 1, ent.orderN do
    local slot = order[i]
    if alive[slot] and team[slot] == World.TEAM_ENEMY then
      acted[slot] = phase
      if stunUntil[slot] <= tick then
        if ctl and ctlBits[slot] ~= 0 then ctlBits[slot] = 0 end
        local tg, stopD = t, stop[slot]
        if seek[slot] == 1 then
          local src = tgtSlot[slot]
          if src > 0 and tgtEnd[slot] > tick and alive[src] and ent.id[src] == tgtId[slot] then
            tg = src
            if ent.range[slot] > 0 then stopD = ent.range[slot] else stopD = ent.radius[src] + ent.radius[slot] end
          end
        end
        local ce = castEnd[slot]
        local es = specs[ent.spec[slot]]
        if ce > 0 then
          if ce <= tick and resolveCast(world, slot, es, tg, stopD) then return end
        else
          if castCd[slot] > 0 then castCd[slot] = castCd[slot] - 1 end
          if es.castKind == Defs.CAST_SUMMON and startsCast(world, slot, es, tick) then
            castEnd[slot] = castEndOf(world, slot, es, tick)
            World.pushEvent(world, "castStart", ent.id[slot], es.castKind, ex[slot], ey[slot], castEnd[slot])
          elseif approach and es.castFrom > 0 and startsApproach(world, slot, es, tg, stopD, tick) then
            castEnd[slot] = castEndOf(world, slot, es, tick)
            World.pushEvent(world, "castStart", ent.id[slot], es.castKind, ex[slot], ey[slot], castEnd[slot])
          else
            local sp = 0
            if rootUntil[slot] <= tick then
              sp = speed[slot]
              if slowUntil[slot] > tick then sp = bp(sp, Defs.BP - slowBp[slot]) end
            end
            local d = dist[slot]
            if sp > 0 then grid.stale = true end
            if seek[slot] == 1 then
              d = World.seek(ent, slot, ex[tg], ey[tg], stopD, sp)
              dist[slot] = d
            elseif d > stopD and sp > 0 then
              d = d - sp
              if d < stopD then d = stopD end
              dist[slot] = d
              local k = dir[slot] + 1
              ex[slot] = tx + floorDiv(UX[k] * d, UNIT)
              ey[slot] = ty + floorDiv(UY[k] * d, UNIT)
            end
            if d <= stopD then
              if startsCast(world, slot, es, tick) then
                castEnd[slot] = castEndOf(world, slot, es, tick)
                World.pushEvent(world, "castStart", ent.id[slot], es.castKind, ex[slot], ey[slot], castEnd[slot])
              else
                local c = cd[slot]
                local slowA = 0
                if atkSlow and atkSlowUntil[slot] > tick then slowA = atkSlowBp[slot] end
                if c > 0 then
                  cd[slot] = c - 1
                elseif slowA < BP then
                  local melee = ent.range[slot] == 0
                  if not melee then
                    World.pushEvent(world, "shot", ent.id[slot], ent.id[tg], ex[slot], ey[slot], 0)
                  end
                  cd[slot] = ent.cooldown[slot] - 1
                  if slowA > 0 then cd[slot] = cd[slot] + bp(ent.cooldown[slot], slowA) end
                  local dmg = ent.damage[slot]
                  local stacks = ent.bolster[slot]
                  if stacks > 0 or world.cache.rageBp > 0 then dmg = bolstered(world, slot, dmg, stacks) end
                  if weaken then dmg = weakened(world, slot, dmg) end
                  local how = 0
                  if avoid and melee and tg == t then how = avoidRoll(world) end
                  if how == DODGED then
                    World.pushEvent(world, "avoid", ent.id[slot], DODGED, tx, ty, dmg)
                    Trigger.emit(world, Defs.ON_DODGE, 0, 0, slot, dmg)
                    Buff.spendOn(world, Defs.ON_DODGE)
                    Trigger.drain(world)
                  else
                    local landed = dmg
                    if how == BLOCKED then
                      landed = bp(dmg, world.spec.blockBp)
                      World.pushEvent(world, "avoid", ent.id[slot], BLOCKED, tx, ty, dmg)
                    end
                    if Effect.damage(world, slot, tg, landed, 0) and tg == t then return end
                    if tg == t and melee and world.cache.woundMax > 0 then
                      -- Every melee hit that was not dodged adds a stack and
                      -- renews the lapse of all of them.
                      if world.woundN < world.cache.woundMax and world.woundUntil > tick then world.woundN = world.woundN + 1
                      elseif world.woundUntil <= tick then world.woundN = 1 end
                      world.woundUntil = tick + world.cache.woundTicks
                    end
                    if tg == t then
                      if melee then
                        Trigger.emit(world, Defs.ON_HIT_TAKEN, 0, 0, slot, landed)
                        if how == BLOCKED then
                          Trigger.emit(world, Defs.ON_BLOCK, 0, 0, slot, dmg)
                          Buff.spendOn(world, Defs.ON_BLOCK)
                        end
                        Trigger.drain(world)
                      elseif ranged then
                        rangedTaken(world, slot, landed)
                      elseif trq.n > 0 then
                        Trigger.drain(world)
                      end
                    elseif melee and allyHit then
                      Trigger.emit(world, Defs.ON_ALLY_HIT, 0, 0, slot, landed)
                      Trigger.drain(world)
                    end
                  end
                  -- A fuse goes off once its attack has resolved, unless
                  -- that attack's triggers killed it first.
                  if fuses and es.fuse == 1 and alive[slot] then
                    Effect.explode(world, slot)
                    Trigger.drain(world)
                  end
                end
              end
            end
          end
        end
      end
    end
  end
end

-- The tick's queued rallies: each adds one bolster stack to every regular
-- enemy within bolRadius of the rally's point, below the
-- bolMax cap, and raises its health by a share of its own. Elites and end
-- bosses are never bolstered.
function Enemy.bolsterAll(world)
  local q = world.cache.rally
  local n = q.n
  if n == 0 then return end
  local cache, ent = world.cache, world.ent
  local r2, max, step = cache.bolRadius * cache.bolRadius, cache.bolMax, cache.bolBp
  local bolster, maxHp, hp = ent.bolster, ent.maxHp, ent.hp
  for i = 1, n do
    local x, y = q.x[i], q.y[i]
    for k = 1, ent.orderN do
      local s = ent.order[k]
      if ent.alive[s] and ent.team[s] == World.TEAM_ENEMY and bolster[s] < max
        and not Int.hasBit(ent.flags[s], Defs.FLAG_BOSS) and not Int.hasBit(ent.flags[s], Defs.FLAG_ELITE) then
        local dx, dy = ent.x[s] - x, ent.y[s] - y
        if dx * dx + dy * dy <= r2 then
          bolster[s] = bolster[s] + 1
          -- The gain is a share of the body's health, a point more for the
          -- share of the bodies its fraction names, as at the spawn.
          local raw = maxHp[s] * step
          local gain = floorDiv(raw, Defs.BP)
          if Int.floorMod(ent.id[s] * 7919 + 4111, Defs.BP) < raw - gain * Defs.BP then gain = gain + 1 end
          local top = Defs.MAX_HP - maxHp[s]
          if gain > top then gain = top end
          maxHp[s] = maxHp[s] + gain
          hp[s] = hp[s] + gain
        end
      end
    end
  end
  q.n = 0
end

-- The spawns of the tick's deaths, in the order they died: deathCount
-- enemies of the dead enemy's deathEnemy kind on the rays 4, -4, 8, -8
-- ... beside its ray, at its distance from the tower, at the current
-- wave's scale, as many as the world has room for, each death's after a
-- split event. Runs once the tick's phases are over and its dead slots
-- are freed (and while a draft holds the run, after its inputs), so no
-- list a phase walks ever meets them; a run already over spawns nothing.
function Enemy.splitAll(world)
  local q = world.cache.split
  local n = q.n
  if n == 0 then return end
  local spec, ent = world.spec, world.ent
  local specs = spec.enemies
  local scale = Endless.scaleAt(spec, world.wave)
  local running = world.status == "running"
  for i = 1, n do
    if running then
      local es = specs[q.e[i]]
      local add, c = es.deathEnemy, es.deathCount
      local room = ent.freeN + World.MAX_ENT - ent.top
      if c > room then c = room end
      World.pushEvent(world, "split", q.id[i], c, q.x[i], q.y[i], specs[add].kind)
      for k = 1, c do World.spawnEnemy(world, add, besideRay(q.dir[i], k), q.dist[i], scale) end
    end
    q.id[i], q.e[i], q.dir[i], q.dist[i], q.x[i], q.y[i] = 0, 0, 0, 0, 0, 0
  end
  q.n = 0
end
