local addonName, ns = ...

-- The damage pipeline and the statuses an ability puts on its targets.
--
-- An ability that fires first calls Effect.prepare, which computes once the
-- parts of a hit that do not depend on the target into the cache's context.
-- Effect.strike then applies them to each target. Stages, floored after
-- each one: base (power of the class unit) x rank -> damage modifiers ->
-- target bonuses -> crit -> boss scale -> armor.
--
-- A hit queues the on-hit, on-crit and on-kill triggers, then the death
-- triggers of an enemy it killed; they run after the firing that caused
-- them (Trigger.drain). An enemy's death from any other source (a status
-- tick, a reflect) queues its death triggers too.

local Sim = ns.Sim
local Int = Sim.Int
local Rng = Sim.Rng
local World = Sim.World
local Defs = Sim.Defs
local Mods = Sim.Mods
local Target = Sim.Target
local Trigger = Sim.Trigger
local floorDiv = Int.floorDiv
local bp = Int.bp
local hasBit = Int.hasBit

local Effect = {}
Sim.Effect = Effect

local BP = Defs.BP
local CAP = Defs.DAMAGE_CAP
local MARK_LOCAL_MAX = Defs.MARK_LOCAL_MAX

local function capped(v)
  if v > CAP then return CAP end
  return v
end
Effect.capped = capped

-- Damage taken after reduction DR = A / (A + K), rounded in favour of the
-- target, never below 1.
function Effect.reduce(amount, armor, k)
  if armor <= 0 then return amount end
  local taken = amount - floorDiv(amount * armor + armor + k - 1, armor + k)
  if taken < 1 then taken = 1 end
  return taken
end

-- Applies amount from slot src to slot tgt after armor; crit is 0 or 1 and
-- only travels to the presentation. Returns true if tgt died. Queues no
-- trigger: see Effect.damage.
function Effect.hurt(world, src, tgt, amount, crit)
  local ent = world.ent
  local taken = Effect.reduce(amount, ent.armor[tgt], world.spec.armorK)
  local hp = ent.hp[tgt] - taken
  local tx, ty = ent.x[tgt], ent.y[tgt]
  World.pushEvent(world, "hit", ent.id[src], ent.id[tgt], tx, ty, taken * 2 + crit)
  if hp > 0 then
    ent.hp[tgt] = hp
    return false
  end
  ent.hp[tgt] = 0
  ent.alive[tgt] = false
  World.pushEvent(world, "death", ent.id[tgt], ent.kind[tgt], tx, ty)
  if tgt == world.towerSlot then
    world.status = "lost"
  elseif ent.team[tgt] == World.TEAM_ENEMY then
    world.enemyCount = world.enemyCount - 1
    if hasBit(ent.flags[tgt], Defs.FLAG_BOSS) then world.cache.bossN = world.cache.bossN - 1 end
  else
    Sim.Ally.died(world, tgt)
  end
  return true
end

-- Queues the death triggers of slot tgt, which has just died, when it is
-- an enemy.
function Effect.died(world, tgt)
  if world.spec.anyDeath == 1 and world.ent.team[tgt] == World.TEAM_ENEMY then
    Trigger.emit(world, Defs.ON_DEATH, 0, 0, tgt, 0)
  end
end

-- Effect.hurt, then the death triggers of an enemy it killed. Returns
-- true if tgt died.
function Effect.damage(world, src, tgt, amount, crit)
  local died = Effect.hurt(world, src, tgt, amount, crit)
  if died then Effect.died(world, tgt) end
  return died
end

-- The value of power (bp of the class unit) at a rank.
function Effect.ranked(world, power, rank, rankBp)
  local v = bp(world.spec.unit, power)
  if rank > 1 then v = bp(v, BP + rankBp * (rank - 1)) end
  return capped(v)
end

-- The rank row r acts at: its own, the rank of the ability it reads
-- (rankOf; 1 when that one is not owned) or its fixed rank.
local function rankOf(world, r, as)
  if as.fixedRank > 0 then return as.fixedRank end
  if as.rankOf > 0 then
    local rr = Trigger.rowOf(world, as.rankOf)
    if rr == 0 then return 1 end
    return world.abl.rank[rr]
  end
  return world.abl.rank[r]
end

local function scaled(world, as, base, rank, power, dmg)
  local v = Effect.ranked(world, base, rank, as.rankBp)
  if power ~= BP then v = capped(bp(v, power)) end
  if dmg ~= 0 then v = capped(bp(v, BP + dmg)) end
  if v < 0 then v = 0 end
  return v
end

-- The boss's part of a boosted value: its plain value plus BOSS_ULT_SHARE
-- of the boost.
local function share(boosted, plain)
  return plain + bp(boosted - plain, Defs.BOSS_ULT_SHARE)
end

-- Fills the hit context for ability row r. power scales the ability's own
-- power (10000: as written; an echo at half damage passes 5000). A cost
-- with perPoint adds that much to the ability's power per point the
-- firing spends above its cost (cache.over).
--
-- While an ultimate buff or a rank boost is up, a boss gets only
-- BOSS_ULT_SHARE of the boost: with B = (damage boost) x (speed boost), a
-- hit on a boss deals (1 + share x (B - 1)) / B of a boosted hit, so the
-- boss takes that share of the extra damage per second. Crit chance, crit
-- damage and the elite bonus from an ultimate's buff count for that share
-- against a boss.
function Effect.prepare(world, r, power)
  local abl = world.abl
  local cache = world.cache
  local as = world.spec.abilities[abl.spec[r]]
  local ctx = cache.ctx
  local tags, school = as.tags, as.school
  local real = rankOf(world, r, as)
  local rank = real
  if cache.rankTo > rank and hasBit(tags, cache.rankTag) then rank = cache.rankTo end
  ctx.row = r
  ctx.src = abl.owner[r]
  ctx.school = school
  ctx.tags = tags
  ctx.rank = rank
  ctx.realRank = real
  local own = as.power
  if as.perPoint > 0 then own = own + as.perPoint * cache.over end
  local base = scaled(world, as, own, rank, power, Mods.sum(world, Defs.M_DAMAGE, tags, school))
  local bossBase = base
  if cache.limited or rank ~= real then
    -- With S the speed boost and s the share: (plain + s (base S - plain)) / S
    -- = plain (1 - s) / S + s base, floored term by term.
    local plain = scaled(world, as, own, real, power, Mods.sumUnlimited(world, Defs.M_DAMAGE, tags, school))
    local speed = floorDiv(Mods.rate(world, tags, school) * BP, Mods.rateUnlimited(world, tags, school))
    bossBase = floorDiv(plain * (BP - Defs.BOSS_ULT_SHARE), speed) + bp(base, Defs.BOSS_ULT_SHARE)
    if bossBase < 0 then bossBase = 0 end
  end
  ctx.base = base
  ctx.bossBase = bossBase
  ctx.crit = Defs.BASE_CRIT + Mods.sum(world, Defs.M_CRIT, tags, school)
  ctx.critMult = Defs.BASE_CRIT_MULT + Mods.sum(world, Defs.M_CRIT_MULT, tags, school)
  ctx.vsMark = as.vsMark
  ctx.vsBp = as.vsBp
  ctx.vsElite = Mods.sum(world, Defs.M_VS_ELITE, tags, school)
  ctx.bossCrit, ctx.bossCritMult, ctx.bossVsElite = ctx.crit, ctx.critMult, ctx.vsElite
  if cache.limited then
    ctx.bossCrit = share(ctx.crit, Defs.BASE_CRIT + Mods.sumUnlimited(world, Defs.M_CRIT, tags, school))
    ctx.bossCritMult = share(ctx.critMult,
      Defs.BASE_CRIT_MULT + Mods.sumUnlimited(world, Defs.M_CRIT_MULT, tags, school))
    ctx.bossVsElite = share(ctx.vsElite, Mods.sumUnlimited(world, Defs.M_VS_ELITE, tags, school))
  end
  ctx.status = as.status
  ctx.durationBp = Mods.sum(world, Defs.M_DURATION, tags, school)
  ctx.tauntTicks = as.tauntTicks
  ctx.slowBp = as.slowBp
  ctx.slowTicks = as.slowTicks
  ctx.rootTicks = as.rootTicks
  ctx.stunTicks = as.stunTicks
  return ctx
end

-- A hit that got the bonus of a class-local mark bit spends one charge of
-- the first status entry carrying it that has charges; the entry ends with
-- its last charge (a status event with the current tick as its end). A
-- shared mark is no status, so nothing spends it.
local function spendMark(world, tgt, bits)
  local st = world.st
  local stSpec, stValue = st.spec, st.value
  local specs = world.spec.statuses
  local SLOTS = World.STATUS_SLOTS
  local base = (tgt - 1) * SLOTS
  for k = base + 1, base + SLOTS do
    local p = stSpec[k]
    if p > 0 then
      local sp = specs[p]
      if sp.charges > 0 and hasBit(sp.mark, bits) then
        local left = stValue[k] - 1
        stValue[k] = left
        if left <= 0 then
          stSpec[k] = 0
          st.endAt[k] = 0
          st.nextAt[k] = 0
          stValue[k] = 0
          local ent = world.ent
          World.pushEvent(world, "status", ent.id[tgt], sp.id, ent.x[tgt], ent.y[tgt], world.tick)
        end
        return
      end
    end
  end
end

-- Whether a hit with these tags takes the boss scale: screen-wide or an
-- ultimate's own.
local function wide(tags)
  return hasBit(tags, Defs.TAG_FIELD) or hasBit(tags, Defs.TAG_ULT)
end

-- The damage part of a hit on tgt, from the prepared context. A boss takes
-- its own share of the context's boosts.
local function hit(world, ctx, tgt)
  local ent = world.ent
  local flags = ent.flags[tgt]
  local boss = hasBit(flags, Defs.FLAG_BOSS)
  local amount, critChance, critMult, vsElite = ctx.base, ctx.crit, ctx.critMult, ctx.vsElite
  if boss then
    amount, critChance, critMult, vsElite = ctx.bossBase, ctx.bossCrit, ctx.bossCritMult, ctx.bossVsElite
  end
  local amp = 0
  local vsMark = ctx.vsMark
  local marked = vsMark > 0 and Target.hasMark(world, tgt, vsMark)
  if marked then amp = amp + ctx.vsBp end
  if flags > 0 and vsElite ~= 0 then amp = amp + vsElite end
  if amp ~= 0 then amount = capped(bp(amount, BP + amp)) end
  local crit = 0
  if Rng.roll(world, world.cache.hCrit, critChance) then
    crit = 1
    amount = capped(bp(amount, critMult))
  end
  if boss and wide(ctx.tags) then amount = bp(amount, Defs.BOSS_FIELD_SCALE) end
  if amount < 1 then amount = 1 end
  local died = Effect.hurt(world, ctx.src, tgt, amount, crit)
  local r = ctx.row
  Trigger.emit(world, Defs.ON_HIT, r, 0, tgt, amount)
  if crit == 1 then Trigger.emit(world, Defs.ON_CRIT, r, 0, tgt, amount) end
  if died then
    Trigger.emit(world, Defs.ON_KILL, r, 0, tgt, amount)
    Effect.died(world, tgt)
  end
  -- The charge goes once the hit's triggers are queued: they read the
  -- target as the hit found it.
  if marked and vsMark <= MARK_LOCAL_MAX then spendMark(world, tgt, vsMark) end
  return died
end

-- Puts status spec p on tgt for duration ticks, with value per tick (for
-- a status with charges, the charges left). A status already there is
-- refreshed in place; otherwise it takes an empty entry, or the one that
-- ends first (ties: the lower entry).
function Effect.applyStatus(world, tgt, p, value, duration)
  local st, ent = world.st, world.ent
  local sp = world.spec.statuses[p]
  local SLOTS = World.STATUS_SLOTS
  local base = (tgt - 1) * SLOTS
  local stSpec, stUntil, stNext, stValue = st.spec, st.endAt, st.nextAt, st.value
  local tick = world.tick
  local untilT = tick + duration
  local k = 0
  for i = base + 1, base + SLOTS do
    if stSpec[i] == p then k = i end
  end
  if k > 0 then
    stUntil[k] = untilT
    stValue[k] = value
  else
    for i = base + SLOTS, base + 1, -1 do
      if stSpec[i] == 0 then k = i end
    end
    if k == 0 then
      k = base + 1
      for i = base + 2, base + SLOTS do
        if stUntil[i] < stUntil[k] then k = i end
      end
    end
    stSpec[k] = p
    stUntil[k] = untilT
    stValue[k] = value
    if sp.period > 0 then stNext[k] = tick + sp.period else stNext[k] = 0 end
    World.pushEvent(world, "status", ent.id[tgt], sp.id, ent.x[tgt], ent.y[tgt], untilT)
  end
  local due = untilT
  if sp.period > 0 and stNext[k] < due then due = stNext[k] end
  local cur = ent.stDue[tgt]
  if cur == 0 or due < cur then ent.stDue[tgt] = due end
end

-- The first enemy phase that control applied now holds (Target.nextPhase).
local nextPhase = Target.nextPhase

-- Cancels the cast of enemy s, if it is casting: its cast cooldown starts
-- over and, for lockTicks > 0, it cannot start another cast for that many
-- of its phases. Returns true if a cast was cancelled.
function Effect.interruptCast(world, s, lockTicks)
  local ent = world.ent
  if ent.castEnd[s] == 0 then return false end
  local untilT = nextPhase(world, s) + lockTicks
  ent.castEnd[s] = 0
  ent.castCd[s] = world.spec.enemies[ent.spec[s]].castEvery
  if lockTicks > 0 and untilT > ent.lockUntil[s] then ent.lockUntil[s] = untilT end
  World.pushEvent(world, "castStop", ent.id[s], 0, ent.x[s], ent.y[s], ent.lockUntil[s])
  return true
end

local CTL_SLOW, CTL_ROOT, CTL_STUN = 1, 2, 3
Effect.CTL_SLOW, Effect.CTL_ROOT, Effect.CTL_STUN = CTL_SLOW, CTL_ROOT, CTL_STUN

-- Control holds enemy phases: N ticks of it hold the target's next N
-- phases (from this tick's if it has not acted yet), and its end tick
-- (slowUntil, rootUntil, stunUntil, immuneUntil, lockUntil) is the first
-- phase it no longer holds.
-- A root or stun takes only on an enemy that is neither held nor immune;
-- when it ends, the enemy is immune to both for CC_IMMUNE_TICKS. A stun
-- cancels a cast. A boss is never rooted or stunned, but either one still
-- cancels its cast unless it comes from an ultimate (tags), and slows on a
-- boss are halved.
function Effect.applyControl(world, tgt, slowBp, slowTicks, rootTicks, stunTicks, tags)
  local ent = world.ent
  local nextT = nextPhase(world, tgt)
  local boss = hasBit(ent.flags[tgt], Defs.FLAG_BOSS)
  local id, x, y = ent.id[tgt], ent.x[tgt], ent.y[tgt]
  if slowTicks > 0 and slowBp > 0 then
    if boss then slowBp = bp(slowBp, Defs.BOSS_SLOW_SCALE) end
    local untilT = nextT + slowTicks
    local active = ent.slowUntil[tgt] > nextT
    local cur = ent.slowBp[tgt]
    if not active or slowBp > cur or (slowBp == cur and untilT > ent.slowUntil[tgt]) then
      ent.slowBp[tgt] = slowBp
      ent.slowUntil[tgt] = untilT
      World.pushEvent(world, "control", id, CTL_SLOW, x, y, untilT)
    end
  end
  if rootTicks <= 0 and stunTicks <= 0 then return end
  if boss then
    if not hasBit(tags, Defs.TAG_ULT) then Effect.interruptCast(world, tgt, 0) end
    return
  end
  if ent.immuneUntil[tgt] > nextT or ent.rootUntil[tgt] > nextT or ent.stunUntil[tgt] > nextT then return end
  if stunTicks > 0 then
    Effect.interruptCast(world, tgt, 0)
    local untilT = nextT + stunTicks
    ent.stunUntil[tgt] = untilT
    ent.immuneUntil[tgt] = untilT + Defs.CC_IMMUNE_TICKS
    World.pushEvent(world, "control", id, CTL_STUN, x, y, untilT)
  else
    local untilT = nextT + rootTicks
    ent.rootUntil[tgt] = untilT
    ent.immuneUntil[tgt] = untilT + Defs.CC_IMMUNE_TICKS
    World.pushEvent(world, "control", id, CTL_ROOT, x, y, untilT)
  end
end

-- Enemy tgt attacks src (an ally, or the tower) for the next ticks enemy
-- phases, leaving its ray for good. The latest taunt wins; a boss is held
-- BOSS_TAUNT_TICKS at most, and the source that taunted it last cannot
-- taunt it again.
function Effect.applyTaunt(world, tgt, src, ticks)
  local ent = world.ent
  local sid = ent.id[src]
  local nextT = nextPhase(world, tgt)
  local untilT = nextT + ticks
  if hasBit(ent.flags[tgt], Defs.FLAG_BOSS) then
    if ent.tgtId[tgt] == sid then return end
    if ticks > Defs.BOSS_TAUNT_TICKS then untilT = nextT + Defs.BOSS_TAUNT_TICKS end
  end
  ent.tgtSlot[tgt] = src
  ent.tgtId[tgt] = sid
  ent.tgtEnd[tgt] = untilT
  ent.seek[tgt] = 1
  World.pushEvent(world, "taunt", ent.id[tgt], sid, ent.x[tgt], ent.y[tgt], untilT)
end

-- A damage-over-time value per tick: the status's power at rank, with the
-- damage modifiers dmg.
local function dotValue(world, sp, rank, dmg)
  local v = Effect.ranked(world, sp.power, rank, sp.rankBp)
  if dmg ~= 0 then v = capped(bp(v, BP + dmg)) end
  return v
end

-- Puts status p on tgt from an ability with these tags, acting at rank
-- (its own rank realRank) with durationBp from its duration modifiers.
-- Against a boss, a damage-over-time value takes the boss's share of an
-- ultimate's boost (no speed part: haste does not speed up its ticks) and
-- the boss scale.
local function putStatus(world, tgt, p, tags, rank, realRank, durationBp)
  local sp = world.spec.statuses[p]
  local value = 0
  if sp.power > 0 then
    local dotTags = tags
    if not hasBit(dotTags, Defs.TAG_PERIODIC) then dotTags = dotTags + Defs.TAG_PERIODIC end
    value = dotValue(world, sp, rank, Mods.sum(world, Defs.M_DAMAGE, dotTags, sp.school))
    if hasBit(world.ent.flags[tgt], Defs.FLAG_BOSS) then
      if world.cache.limited or rank ~= realRank then
        value = share(value, dotValue(world, sp, realRank,
          Mods.sumUnlimited(world, Defs.M_DAMAGE, dotTags, sp.school)))
      end
      if wide(tags) then value = bp(value, Defs.BOSS_FIELD_SCALE) end
    end
    if value < 1 then value = 1 end
  end
  if sp.charges > 0 then value = sp.charges end
  local duration = sp.duration
  if durationBp ~= 0 then duration = bp(duration, BP + durationBp) end
  if duration < 1 then duration = 1 end
  Effect.applyStatus(world, tgt, p, value, duration)
end

-- Puts status p on enemy tgt for a trigger, as ability row r would (its
-- rank, rank boost, tags and duration modifiers); with r 0, at rank 1
-- with the periodic tag and the status's school.
function Effect.statusFrom(world, r, tgt, p)
  if r == 0 then
    local tags = Defs.TAG_PERIODIC
    putStatus(world, tgt, p, tags, 1, 1, Mods.sum(world, Defs.M_DURATION, tags, world.spec.statuses[p].school))
    return
  end
  local cache = world.cache
  local as = world.spec.abilities[world.abl.spec[r]]
  local tags = as.tags
  local real = rankOf(world, r, as)
  local rank = real
  if cache.rankTo > rank and hasBit(tags, cache.rankTag) then rank = cache.rankTo end
  putStatus(world, tgt, p, tags, rank, real, Mods.sum(world, Defs.M_DURATION, tags, as.school))
end

-- One prepared hit on tgt: damage, then the ability's status, control and
-- taunt if the target survived. Returns true if tgt died.
function Effect.strike(world, ctx, tgt)
  if not world.ent.alive[tgt] then return false end
  if ctx.base > 0 and hit(world, ctx, tgt) then return true end
  local p = ctx.status
  if p > 0 then putStatus(world, tgt, p, ctx.tags, ctx.rank, ctx.realRank, ctx.durationBp) end
  if ctx.slowTicks > 0 or ctx.rootTicks > 0 or ctx.stunTicks > 0 then
    Effect.applyControl(world, tgt, ctx.slowBp, ctx.slowTicks, ctx.rootTicks, ctx.stunTicks, ctx.tags)
  end
  if ctx.tauntTicks > 0 then Effect.applyTaunt(world, tgt, ctx.src, ctx.tauntTicks) end
  return false
end
