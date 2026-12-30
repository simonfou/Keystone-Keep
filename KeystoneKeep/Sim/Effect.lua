local addonName, ns = ...

-- The damage pipeline and the statuses an ability puts on its targets.
--
-- An ability that fires first calls Effect.prepare, which computes once the
-- parts of a hit that do not depend on the target into the cache's context.
-- Effect.strike then applies them to each target. Stages, floored after
-- each one: base (power of the class unit) x rank -> damage modifiers ->
-- target bonuses -> crit -> boss scale -> stored power -> armor.
--
-- A hit queues the on-hit, on-crit and on-kill triggers, then the death
-- triggers of an enemy it killed; they run after the firing that caused
-- them (Trigger.drain). An enemy's death from any other source (a status
-- tick, a reflect, a fuse) queues its death triggers too. Every enemy
-- death passes through one place (fell), which queues the spawns of an
-- enemy with deathEnemy for the end of the tick (Enemy.splitAll).
--
-- Status debuffs change hits and ticks on their carrier: damage taken
-- joins the target bonuses of a hit and scales a tick, and the Armor they
-- take away joins a hit's armor penetration; a tick ignores only that
-- part. Each scan runs only in content with such a status (spec.any*).
--
-- A hit on the tower takes its damage taken modifiers before Armor, then
-- its shields absorb what they can (Buff.absorb). A keep hit or tick with
-- leech heals the tower a share of the health it removed.
--
-- Control (applyControl and the rest of a hit's control) holds enemy
-- phases. A breakable stun ends on any damage its carrier takes once the
-- firing that landed it is over; a freeze holds an elite half as long
-- and only slows a boss.

local Sim = ns.Sim
local Int = Sim.Int
local Rng = Sim.Rng
local World = Sim.World
local Defs = Sim.Defs
local Tally = Sim.Tally
local Mods = Sim.Mods
local Target = Sim.Target
local Trigger = Sim.Trigger
local Buff = Sim.Buff
local floorDiv = Int.floorDiv
local bp = Int.bp
local hasBit = Int.hasBit

local Effect = {}
Sim.Effect = Effect

local BP = Defs.BP
local CAP = Defs.DAMAGE_CAP
local CTL_BREAKABLE, CTL_FROZEN = Defs.CTL_BREAKABLE, Defs.CTL_FROZEN
local MARK_LOCAL_MAX = Defs.MARK_LOCAL_MAX
local M_DAMAGE = Defs.M_DAMAGE
local TAKEN_TICKS = Defs.TAKEN_TICKS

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

-- Enemy slot s, just dead, leaves the count of the living; one with
-- deathEnemy joins the tick's deaths that spawn, with its ray (its spawn
-- ray, or the ray nearest where it stands once it has left it) and its
-- distance from the tower (at most the spawn distance).
local function fell(world, s, rally)
  local ent = world.ent
  world.enemyCount = world.enemyCount - 1
  if hasBit(ent.flags[s], Defs.FLAG_BOSS) then world.cache.bossN = world.cache.bossN - 1 end
  if rally == 1 and world.cache.bolBp > 0 and not hasBit(ent.flags[s], Defs.FLAG_BOSS)
    and not hasBit(ent.flags[s], Defs.FLAG_ELITE) then
    -- A regular enemy that fell to a hit rallies the pack at the end of the tick.
    local q = world.cache.rally
    local n = q.n + 1
    q.n = n
    q.x[n], q.y[n] = ent.x[s], ent.y[s]
  end
  if world.spec.anyDeathSpawn == 1 then
    local e = ent.spec[s]
    if world.spec.enemies[e].deathEnemy > 0 then
      local t = world.towerSlot
      local x, y = ent.x[s], ent.y[s]
      local dx, dy = x - ent.x[t], y - ent.y[t]
      local dir = ent.dir[s]
      if ent.seek[s] == 1 then dir = Int.rayOf(dx, dy) end
      local q = world.cache.split
      local n = q.n + 1
      q.n = n
      q.id[n] = ent.id[s]
      q.e[n] = e
      q.dir[n] = dir
      q.dist[n] = Int.clamp(Int.isqrt(dx * dx + dy * dy), 0, world.spec.spawnDist)
      q.x[n] = x
      q.y[n] = y
    end
  end
end

-- Applies amount from slot src to slot tgt after armor (tgt's own, or
-- the armor given); crit is 0 or 1 and only travels to the presentation.
-- Returns true if tgt died, then the health it removed. Queues no
-- trigger: see Effect.damage. A ward or pet an undying buff spares keeps
-- 1 health; one that bursts runs its expiry triggers before it falls.
function Effect.hurt(world, src, tgt, amount, crit, armor)
  local ent = world.ent
  local taken = Effect.reduce(amount, armor or ent.armor[tgt], world.spec.armorK)
  local before = ent.hp[tgt]
  local hp = before - taken
  local tx, ty = ent.x[tgt], ent.y[tgt]
  World.pushEvent(world, "hit", ent.id[src], ent.id[tgt], tx, ty, taken * 2 + crit)
  if ent.team[tgt] == World.TEAM_ENEMY then Tally.removed(world, hp > 0 and taken or before) end
  if hp > 0 then
    ent.hp[tgt] = hp
    if world.spec.anyBreak == 1 and hasBit(ent.ctlBits[tgt], CTL_BREAKABLE) and world.cache.fresh[tgt] == 0 then
      Effect.breakStun(world, tgt)
    end
    return false, taken
  end
  if world.spec.anyAllyDeath == 1 and ent.team[tgt] == World.TEAM_KEEP and tgt ~= world.towerSlot then
    if Sim.Ally.undying(world, tgt) then
      ent.hp[tgt] = 1
      return false, before - 1
    end
    Sim.Ally.burst(world, tgt)
  end
  ent.hp[tgt] = 0
  ent.alive[tgt] = false
  World.pushEvent(world, "death", ent.id[tgt], ent.kind[tgt], tx, ty)
  if tgt == world.towerSlot then
    world.status = "lost"
  elseif ent.team[tgt] == World.TEAM_ENEMY then
    fell(world, tgt, 1)
  else
    Sim.Ally.died(world, tgt)
  end
  return true, before
end

-- Queues the death triggers of slot tgt, which has just died, when it is
-- an enemy.
function Effect.died(world, tgt)
  if world.spec.anyDeath == 1 and world.ent.team[tgt] == World.TEAM_ENEMY then
    Trigger.emit(world, Defs.ON_DEATH, 0, 0, tgt, 0)
  end
end

-- Enemy slot s explodes: it dies where it stands, with an explode event
-- before its death event, as any enemy death (its death triggers queue,
-- and its death spawns join the tick's).
function Effect.explode(world, s)
  local ent = world.ent
  local x, y = ent.x[s], ent.y[s]
  ent.hp[s] = 0
  ent.alive[s] = false
  World.pushEvent(world, "explode", ent.id[s], ent.kind[s], x, y)
  World.pushEvent(world, "death", ent.id[s], ent.kind[s], x, y)
  fell(world, s, 0)
  Effect.died(world, s)
end

-- An enemy's hit of amount from slot src on the tower: its damage taken,
-- its Armor, its mitigation, then its shields. Mitigation removes its
-- share of what Armor left, in whole points: the fraction is carried to
-- the tower's next hit, so that the share holds over a run even on hits
-- of a few points, and a hit may be removed whole. A hit that mitigation
-- or the shields take whole removes no health and has no hit event. The
-- shields it empties break once the rest has landed, unless it killed the
-- tower; they stay listed as this hit's breaks until the next one
-- (Buff.brokeBy).
local function towerHit(world, src, amount)
  local cache, ent, t = world.cache, world.ent, world.towerSlot
  cache.brokeN = 0
  local taken = cache.towerTaken
  if taken ~= BP then amount = capped(bp(amount, taken)) end
  amount = Effect.reduce(amount, ent.armor[t], world.spec.armorK)
  local mit = cache.towerMit
  if mit > 0 then
    local owed = world.mitCarry + amount * mit
    local off = floorDiv(owed, BP)
    world.mitCarry = owed - off * BP
    amount = amount - off
    if amount <= 0 then return false, 0 end
  end
  local left = amount
  if world.spec.anyShield == 1 then left = Buff.absorb(world, src, amount) end
  local died, removed = false, 0
  if left > 0 then died, removed = Effect.hurt(world, src, t, left, 0, 0) end
  if left < amount then Buff.breaks(world, src, amount, died) end
  return died, removed
end

-- Effect.hurt, then the death triggers of an enemy it killed (for the
-- tower, towerHit in content with damage taken modifiers or shields; an
-- invincible one takes nothing, like a hit its shields take whole).
-- Returns true if tgt died, then the health it removed.
function Effect.damage(world, src, tgt, amount, crit)
  if tgt == world.towerSlot then
    if world.invincible then return false, 0 end
    if world.spec.anyGuard == 1 then return towerHit(world, src, amount) end
  end
  local died, removed = Effect.hurt(world, src, tgt, amount, crit)
  if died then Effect.died(world, tgt) end
  return died, removed
end

-- The tower heals amount, never past its maximum, with a heal event from
-- itself.
function Effect.healTower(world, amount)
  local ent, t = world.ent, world.towerSlot
  if amount <= 0 or not ent.alive[t] then return end
  local wn = world.woundN
  if wn > 0 then
    if world.woundUntil <= world.tick then
      world.woundN = 0
    else
      -- The cut takes stepBp per stack of what heals; the part of a point
      -- it leaves over carries to the next heal.
      local owed = world.woundCarry + amount * (BP - wn * world.cache.woundBp)
      amount = floorDiv(owed, BP)
      world.woundCarry = owed - amount * BP
      if amount <= 0 then return end
    end
  end
  local before, top = ent.hp[t], ent.maxHp[t]
  local hp = before + amount
  if hp > top then hp = top end
  if hp == before then return end
  ent.hp[t] = hp
  World.pushEvent(world, "heal", ent.id[t], ent.id[t], ent.x[t], ent.y[t], hp - before)
end

-- The absorb cap shield buff b gets from ability row r (0: none, as a
-- trigger or a shield effect applies it): shieldBp of the tower's base
-- health, plus its own shieldPower at the rank of its shieldRank ability
-- or, for a shield without one, the row's power at its rank (a rank boost
-- included either way), scaled by the shield modifiers on the buff's
-- tags; 0 to DAMAGE_CAP.
function Effect.shieldCap(world, r, b)
  local spec = world.spec
  local bs = spec.buffs[b]
  local v = bp(spec.tower.hp, bs.shieldBp)
  if bs.shieldPower > 0 then
    -- Rank 1 when it names no ability, or that ability is not owned.
    local rank, rankBp = 1, 0
    if bs.shieldRank > 0 then
      local rr = Trigger.rowOf(world, bs.shieldRank)
      if rr > 0 then
        local as = spec.abilities[bs.shieldRank]
        rank, rankBp = Effect.rankAt(world, rr, as), as.rankBp
      end
    end
    v = v + Effect.ranked(world, bs.shieldPower, rank, rankBp)
  elseif r > 0 then
    local as = spec.abilities[world.abl.spec[r]]
    if as.power > 0 then
      local rank = Effect.rankAt(world, r, as)
      v = v + Effect.ranked(world, as.power, rank, as.rankBp)
    end
  end
  local m = Mods.sum(world, Defs.M_SHIELD, bs.tags, 0)
  if m ~= 0 then v = bp(v, BP + m) end
  if v < 0 then v = 0 end
  return capped(v)
end

-- The status entries of slot s, its range in world.st.
local function entries(s)
  local base = (s - 1) * World.STATUS_SLOTS
  return base + 1, base + World.STATUS_SLOTS
end

-- The Armor of tgt with pen bp of it ignored (at most all of it).
function Effect.armorAfter(world, tgt, pen)
  local a = world.ent.armor[tgt]
  if pen <= 0 or a <= 0 then return a end
  if pen > BP then pen = BP end
  return a - bp(a, pen)
end

-- The share of enemy s's Armor its statuses take away: armorDown per
-- stack, summed.
function Effect.armorDown(world, s)
  local st, specs = world.st, world.spec.statuses
  local stSpec, stacks = st.spec, st.stacks
  local total = 0
  local first, last = entries(s)
  for k = first, last do
    local p = stSpec[k]
    if p > 0 and specs[p].armorDown > 0 then total = total + specs[p].armorDown * stacks[k] end
  end
  return total
end

-- The damage enemy s takes from a hit (excluded TAKEN_TICKS) or a tick
-- (excluded TAKEN_HITS) of school with tags: takenBp per stack of every
-- entry whose school and tag match (0: any) and that is not for the
-- excluded kind only.
function Effect.taken(world, s, school, tags, excluded)
  local st, specs = world.st, world.spec.statuses
  local stSpec, stacks = st.spec, st.stacks
  local total = 0
  local first, last = entries(s)
  for k = first, last do
    local p = stSpec[k]
    if p > 0 then
      local sp = specs[p]
      local v = sp.takenBp
      if v ~= 0 and sp.takenDot ~= excluded and (sp.takenSchool == 0 or sp.takenSchool == school)
        and (sp.takenTag == 0 or hasBit(tags, sp.takenTag)) then
        total = total + v * stacks[k]
      end
    end
  end
  return total
end

-- The strongest of a status field (weakenBp, castSlowBp) over enemy s's
-- entries.
function Effect.strongest(world, s, field)
  local stSpec, specs = world.st.spec, world.spec.statuses
  local best = 0
  local first, last = entries(s)
  for k = first, last do
    local p = stSpec[k]
    if p > 0 and specs[p][field] > best then best = specs[p][field] end
  end
  return best
end

-- Empties status entry k of slot tgt, with a status event whose end is
-- the current tick.
local function clearEntry(world, tgt, k)
  local st = world.st
  local p = st.spec[k]
  st.spec[k] = 0
  st.endAt[k] = 0
  st.nextAt[k] = 0
  st.value[k] = 0
  st.stacks[k] = 0
  local ent = world.ent
  World.pushEvent(world, "status", ent.id[tgt], world.spec.statuses[p].id, ent.x[tgt], ent.y[tgt], world.tick)
end

-- Removes status p from tgt, if it has it.
function Effect.removeStatus(world, tgt, p)
  local stSpec = world.st.spec
  local first, last = entries(tgt)
  for k = first, last do
    if stSpec[k] == p then
      clearEntry(world, tgt, k)
      return
    end
  end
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

-- The rank row r acts at with an active rank boost on its tags.
function Effect.rankAt(world, r, as)
  local rank = rankOf(world, r, as)
  local cache = world.cache
  if cache.rankTo > rank and hasBit(as.tags, cache.rankTag) then rank = cache.rankTo end
  return rank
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

-- Control ticks with duration modifiers d (bp): never below 1 tick and
-- never past Defs.MAX_TICKS; none stays none.
local function stretched(ticks, d)
  if ticks <= 0 then return ticks end
  local v = bp(ticks, BP + d)
  if v < 1 then return 1 end
  if v > Defs.MAX_TICKS then return Defs.MAX_TICKS end
  return v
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
  local spec = world.spec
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
  -- Stored power: the counter's points, added to each hit as they are
  -- once every scaling step is done (hit), emptied once the firing is
  -- done (Abil.fireAt).
  ctx.flat = 0
  if as.addCounter > 0 then ctx.flat = world.ctr.value[as.addCounter] end
  ctx.base = base
  ctx.bossBase = bossBase
  local critBp, eliteBp = as.critBp, as.eliteBp
  ctx.crit = Defs.BASE_CRIT + Mods.sum(world, Defs.M_CRIT, tags, school) + critBp
  ctx.critMult = Defs.BASE_CRIT_MULT + Mods.sum(world, Defs.M_CRIT_MULT, tags, school)
  ctx.vsMark = as.vsMark
  ctx.vsBp = as.vsBp
  ctx.vsElite = Mods.sum(world, Defs.M_VS_ELITE, tags, school) + eliteBp
  ctx.bossCrit, ctx.bossCritMult, ctx.bossVsElite = ctx.crit, ctx.critMult, ctx.vsElite
  if cache.limited then
    ctx.bossCrit = share(ctx.crit, Defs.BASE_CRIT + Mods.sumUnlimited(world, Defs.M_CRIT, tags, school) + critBp)
    ctx.bossCritMult = share(ctx.critMult,
      Defs.BASE_CRIT_MULT + Mods.sumUnlimited(world, Defs.M_CRIT_MULT, tags, school))
    ctx.bossVsElite = share(ctx.vsElite, Mods.sumUnlimited(world, Defs.M_VS_ELITE, tags, school) + eliteBp)
  end
  ctx.status = as.status
  ctx.durationBp = Mods.sum(world, Defs.M_DURATION, tags, school)
  ctx.tauntTicks = as.tauntTicks
  ctx.slowBp = as.slowBp
  ctx.slowTicks = as.slowTicks
  ctx.rootTicks = as.rootTicks
  ctx.stunTicks = as.stunTicks
  ctx.consume = as.consume
  ctx.stacks = as.stacks
  ctx.critMark = as.critMark
  ctx.ctlBits = as.ctlBits
  local more = as.more
  ctx.more = more
  if more == 1 then
    ctx.lockTicks, ctx.knock = as.silence, as.knock
    ctx.atkSlowBp, ctx.atkSlowTicks = as.atkSlowBp, as.atkSlowTicks
  end
  ctx.stPower, ctx.stTicks = 0, 0
  if as.pointStatus == 1 then
    -- What the points spent above the cost add to the status and control.
    local over = cache.over
    ctx.stPower = as.statusPerPoint * over
    ctx.stTicks = as.durationPerPoint * over
    local ctl = as.controlPerPoint * over
    if ctx.slowTicks > 0 then ctx.slowTicks = ctx.slowTicks + ctl end
    if ctx.rootTicks > 0 then ctx.rootTicks = ctx.rootTicks + ctl end
    if ctx.stunTicks > 0 then ctx.stunTicks = ctx.stunTicks + ctl end
    if more == 1 and ctx.atkSlowTicks > 0 then ctx.atkSlowTicks = ctx.atkSlowTicks + ctl end
  end
  -- Duration modifiers stretch control as they stretch statuses.
  local d = ctx.durationBp
  if d ~= 0 then
    ctx.slowTicks = stretched(ctx.slowTicks, d)
    ctx.rootTicks = stretched(ctx.rootTicks, d)
    ctx.stunTicks = stretched(ctx.stunTicks, d)
    if more == 1 then ctx.atkSlowTicks = stretched(ctx.atkSlowTicks, d) end
  end
  ctx.pen = 0
  if spec.anyPen == 1 then ctx.pen = Mods.sum(world, Defs.M_ARMOR_PEN, tags, school) + as.pierceBp end
  -- The modifiers against marked targets that match the ability.
  local n = 0
  if spec.anyMarkMod == 1 then
    local mm = cache.mmods
    for i = 1, mm.n do
      local t, sc = mm.tag[i], mm.school[i]
      if (t == 0 or hasBit(tags, t)) and (sc == 0 or sc == school) then
        n = n + 1
        ctx.mmStat[n], ctx.mmMark[n], ctx.mmEach[n], ctx.mmValue[n] = mm.stat[i], mm.mark[i], mm.each[i], mm.value[i]
        ctx.mmPerStack[n] = mm.perStack[i]
      end
    end
  end
  ctx.mmN = n
  ctx.leech = 0
  if spec.anyLeech == 1 then
    local v = as.leechBp + Mods.sum(world, Defs.M_LEECH, tags, school)
    if v > 0 then ctx.leech = v end
  end
  ctx.marks = 0
  if spec.anyBuffMarks == 1 then ctx.marks = Buff.marksFor(world, tags) end
  -- Whether a hit reads more than the plain pipeline.
  ctx.extra = 0
  if n > 0 or ctx.critMark > 0 or spec.anyPen == 1 or spec.anyTaken == 1 or ctx.marks > 0 then ctx.extra = 1 end
  return ctx
end

-- Adds the bonuses of the marked-target modifiers to a hit on tgt: amp
-- (damage bp) and chance (crit bp). A modifier with each counts once per
-- entry carrying its class-local mark (with perStack, once per stack of
-- those entries), at most each times; a shared mark counts once, and so
-- does a mark a keep buff grants the hit (ctx.marks).
local function markBonus(world, ctx, tgt, amp, chance)
  local granted = ctx.marks
  for i = 1, ctx.mmN do
    local m, each = ctx.mmMark[i], ctx.mmEach[i]
    local n = 0
    if each > 0 and m <= MARK_LOCAL_MAX then
      local entries, stacks = Target.markCount(world, tgt, m)
      n = entries
      if ctx.mmPerStack[i] == 1 then n = stacks end
      if n > each then n = each end
    elseif Target.hasMark(world, tgt, m) then
      n = 1
    end
    if n == 0 and granted > 0 and hasBit(granted, m) then n = 1 end
    if n > 0 then
      if ctx.mmStat[i] == M_DAMAGE then
        amp = amp + ctx.mmValue[i] * n
      else
        chance = chance + ctx.mmValue[i] * n
      end
    end
  end
  return amp, chance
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
        if left <= 0 then clearEntry(world, tgt, k) end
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
-- its own share of the context's boosts. Stored power joins after the
-- boss scale: no modifier, target bonus, crit or boss scale changes it
-- (absorbed damage never feeds damage modifiers).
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
  local marked = false
  if vsMark > 0 then
    marked = (ctx.marks > 0 and hasBit(ctx.marks, vsMark)) or Target.hasMark(world, tgt, vsMark)
  end
  if marked then amp = amp + ctx.vsBp end
  if flags > 0 and vsElite ~= 0 then amp = amp + vsElite end
  local extra = ctx.extra == 1
  local spec = world.spec
  if extra then
    if ctx.mmN > 0 then amp, critChance = markBonus(world, ctx, tgt, amp, critChance) end
    if spec.anyTaken == 1 then amp = amp + Effect.taken(world, tgt, ctx.school, ctx.tags, TAKEN_TICKS) end
    -- A sure crit draws nothing.
    local cm = ctx.critMark
    if cm > 0 and ((ctx.marks > 0 and hasBit(ctx.marks, cm)) or Target.hasMark(world, tgt, cm)) then
      critChance = BP
    end
  end
  if amp ~= 0 then amount = capped(bp(amount, BP + amp)) end
  local crit = 0
  if Rng.roll(world, world.cache.hCrit, critChance) then
    crit = 1
    amount = capped(bp(amount, critMult))
  end
  if boss and wide(ctx.tags) then amount = bp(amount, Defs.BOSS_FIELD_SCALE) end
  if ctx.flat > 0 then amount = capped(amount + ctx.flat) end
  if amount < 1 then amount = 1 end
  local armor = nil
  if extra and spec.anyPen == 1 then
    local pen = ctx.pen
    if spec.anyArmorDown == 1 then pen = pen + Effect.armorDown(world, tgt) end
    armor = Effect.armorAfter(world, tgt, pen)
  end
  local died, removed = Effect.hurt(world, ctx.src, tgt, amount, crit, armor)
  if ctx.leech > 0 and removed > 0 then Effect.healTower(world, bp(removed, ctx.leech)) end
  local r = ctx.row
  if r > 0 then Tally.hit(world, world.abl.spec[r], removed) end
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

-- Puts status spec p on tgt for duration ticks, with value per tick and
-- per stack (for a status with charges, the charges left; for a pool,
-- what it holds), adding stacks (1 by default) up to its stackCap. A
-- status already there is refreshed in place: the new value and end, its
-- stacks added (for one that builds up, its stacks set to those applied),
-- the same tick phase. Otherwise it takes an empty entry,
-- or evicts the one that ends first (ties: the lower entry) among those
-- that are not keep; with every entry keep, nothing is applied. Returns
-- the entry, or 0 when nothing was applied.
function Effect.applyStatus(world, tgt, p, value, duration, stacks)
  local st, ent = world.st, world.ent
  local specs = world.spec.statuses
  local sp = specs[p]
  local SLOTS = World.STATUS_SLOTS
  local base = (tgt - 1) * SLOTS
  local stSpec, stUntil, stNext, stValue, stStacks = st.spec, st.endAt, st.nextAt, st.value, st.stacks
  local tick = world.tick
  local untilT = tick + duration
  local n = stacks or 1
  local cap = sp.stackCap
  local k = 0
  for i = base + 1, base + SLOTS do
    if stSpec[i] == p then k = i end
  end
  if k > 0 then
    stUntil[k] = untilT
    stValue[k] = value
    if cap > 1 then
      -- A status that builds up starts over from the stacks applied.
      if sp.growStacks == 0 then n = stStacks[k] + n end
      if n > cap then n = cap end
      stStacks[k] = n
    end
  else
    for i = base + SLOTS, base + 1, -1 do
      if stSpec[i] == 0 then k = i end
    end
    if k == 0 then
      if world.spec.anyKeep == 1 then
        for i = base + 1, base + SLOTS do
          if specs[stSpec[i]].keep == 0 and (k == 0 or stUntil[i] < stUntil[k]) then k = i end
        end
        if k == 0 then return 0 end
      else
        k = base + 1
        for i = base + 2, base + SLOTS do
          if stUntil[i] < stUntil[k] then k = i end
        end
      end
    end
    if n > cap then n = cap end
    stSpec[k] = p
    stUntil[k] = untilT
    stValue[k] = value
    stStacks[k] = n
    world.cache.tally.from[k] = 0
    if sp.period > 0 then stNext[k] = tick + sp.period else stNext[k] = 0 end
    World.pushEvent(world, "status", ent.id[tgt], sp.id, ent.x[tgt], ent.y[tgt], untilT)
  end
  local due = untilT
  if sp.period > 0 and stNext[k] < due then due = stNext[k] end
  local cur = ent.stDue[tgt]
  if cur == 0 or due < cur then ent.stDue[tgt] = due end
  return k
end

-- Pool status p on live enemy tgt gains amount for its duration: a new
-- entry holds it; one already there keeps the larger of what is left and
-- amount (add 0) or adds it (add 1, at most DAMAGE_CAP), with a new end
-- and the same tick phase.
function Effect.fillPool(world, tgt, p, amount, add)
  local stSpec, stValue = world.st.spec, world.st.value
  local first, last = entries(tgt)
  local value = amount
  for k = first, last do
    if stSpec[k] == p then
      local left = stValue[k]
      if add == 1 then
        value = left + amount
      elseif left > amount then
        value = left
      end
    end
  end
  Effect.applyStatus(world, tgt, p, capped(value), world.spec.statuses[p].duration)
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

local CTL_SLOW, CTL_ROOT, CTL_STUN, CTL_ATTACK, CTL_LOCK = 1, 2, 3, 4, 5
Effect.CTL_SLOW, Effect.CTL_ROOT, Effect.CTL_STUN = CTL_SLOW, CTL_ROOT, CTL_STUN
Effect.CTL_ATTACK, Effect.CTL_LOCK = CTL_ATTACK, CTL_LOCK

-- A movement slow of slowBp on tgt until untilT: the strongest wins, at
-- equal strength the longer.
local function slowTo(world, tgt, slowBp, untilT, nextT)
  local ent = world.ent
  local cur = ent.slowBp[tgt]
  if ent.slowUntil[tgt] <= nextT or slowBp > cur or (slowBp == cur and untilT > ent.slowUntil[tgt]) then
    ent.slowBp[tgt] = slowBp
    ent.slowUntil[tgt] = untilT
    World.pushEvent(world, "control", ent.id[tgt], CTL_SLOW, ent.x[tgt], ent.y[tgt], untilT)
  end
end

-- Control holds enemy phases: N ticks of it hold the target's next N
-- phases (from this tick's if it has not acted yet), and its end tick
-- (slowUntil, rootUntil, stunUntil, immuneUntil, lockUntil, atkSlowUntil)
-- is the first phase it no longer holds.
-- A root or stun takes only on an enemy that is neither held nor immune;
-- when it ends, the enemy is immune to both for CC_IMMUNE_TICKS. A stun
-- cancels a cast. A boss is never rooted or stunned, but either one still
-- cancels its cast unless it comes from an ultimate (tags), and slows on a
-- boss are halved.
-- bits (Defs.CTL_*, 0 when nil) is the stun's kind, kept on the enemy
-- while it lasts: a breakable stun ends on any damage (Effect.breakStun)
-- after the firing that landed it and the triggers that firing caused
-- (cache.fresh), and a freeze holds an elite for half its ticks (at
-- least 1) and, on a boss, slows it by FREEZE_BOSS_SLOW for its ticks
-- instead.
function Effect.applyControl(world, tgt, slowBp, slowTicks, rootTicks, stunTicks, tags, bits)
  local ent = world.ent
  local nextT = nextPhase(world, tgt)
  local flags = ent.flags[tgt]
  local boss = hasBit(flags, Defs.FLAG_BOSS)
  if slowTicks > 0 and slowBp > 0 then
    if boss then slowBp = bp(slowBp, Defs.BOSS_SLOW_SCALE) end
    slowTo(world, tgt, slowBp, nextT + slowTicks, nextT)
  end
  if rootTicks <= 0 and stunTicks <= 0 then return end
  bits = bits or 0
  local frozen = stunTicks > 0 and hasBit(bits, CTL_FROZEN)
  if boss then
    if frozen then slowTo(world, tgt, Defs.FREEZE_BOSS_SLOW, nextT + stunTicks, nextT) end
    if not hasBit(tags, Defs.TAG_ULT) then Effect.interruptCast(world, tgt, 0) end
    return
  end
  if ent.immuneUntil[tgt] > nextT or ent.rootUntil[tgt] > nextT or ent.stunUntil[tgt] > nextT then return end
  local id, x, y = ent.id[tgt], ent.x[tgt], ent.y[tgt]
  if stunTicks > 0 then
    if frozen and hasBit(flags, Defs.FLAG_ELITE) then
      stunTicks = floorDiv(stunTicks, 2)
      if stunTicks < 1 then stunTicks = 1 end
    end
    Effect.interruptCast(world, tgt, 0)
    local untilT = nextT + stunTicks
    ent.stunUntil[tgt] = untilT
    ent.immuneUntil[tgt] = untilT + Defs.CC_IMMUNE_TICKS
    if world.spec.anyCtl == 1 then ent.ctlBits[tgt] = bits end
    if hasBit(bits, CTL_BREAKABLE) then
      -- Held through the rest of the firing that landed it.
      local cache = world.cache
      if cache.fresh[tgt] == 0 then
        cache.fresh[tgt] = 1
        cache.freshN = cache.freshN + 1
        cache.freshList[cache.freshN] = tgt
      end
    end
    World.pushEvent(world, "control", id, CTL_STUN, x, y, untilT)
  else
    local untilT = nextT + rootTicks
    ent.rootUntil[tgt] = untilT
    ent.immuneUntil[tgt] = untilT + Defs.CC_IMMUNE_TICKS
    World.pushEvent(world, "control", id, CTL_ROOT, x, y, untilT)
  end
end

-- Damage ended the breakable stun of enemy s: the stun holds none of its
-- phases from its next one, its immunity follows from there, and its kind
-- clears. A stun already over only clears its kind.
function Effect.breakStun(world, s)
  local ent = world.ent
  ent.ctlBits[s] = 0
  local nextT = nextPhase(world, s)
  if ent.stunUntil[s] <= nextT then return end
  ent.stunUntil[s] = nextT
  ent.immuneUntil[s] = nextT + Defs.CC_IMMUNE_TICKS
  World.pushEvent(world, "control", ent.id[s], CTL_STUN, ent.x[s], ent.y[s], nextT)
end

-- Enemy tgt's attacks slowed by slowBp (halved on a boss) for ticks of
-- its phases: the strongest wins, at equal strength the longer. At
-- 10000 it makes no attack while it lasts.
function Effect.applyAtkSlow(world, tgt, slowBp, ticks)
  local ent = world.ent
  if hasBit(ent.flags[tgt], Defs.FLAG_BOSS) then slowBp = bp(slowBp, Defs.BOSS_SLOW_SCALE) end
  local nextT = nextPhase(world, tgt)
  local untilT = nextT + ticks
  local cur = ent.atkSlowBp[tgt]
  if ent.atkSlowUntil[tgt] <= nextT or slowBp > cur or (slowBp == cur and untilT > ent.atkSlowUntil[tgt]) then
    ent.atkSlowBp[tgt] = slowBp
    ent.atkSlowUntil[tgt] = untilT
    World.pushEvent(world, "control", ent.id[tgt], CTL_ATTACK, ent.x[tgt], ent.y[tgt], untilT)
  end
end

-- A hit with a lockout on enemy s: its cast, if any, is cancelled, and it
-- cannot start another for lockTicks of its phases, casting or not. An
-- ultimate's (tags) leaves a boss alone.
function Effect.silence(world, s, lockTicks, tags)
  local ent = world.ent
  if hasBit(tags, Defs.TAG_ULT) and hasBit(ent.flags[s], Defs.FLAG_BOSS) then return end
  if Effect.interruptCast(world, s, lockTicks) then return end
  local untilT = nextPhase(world, s) + lockTicks
  if untilT > ent.lockUntil[s] then
    ent.lockUntil[s] = untilT
    World.pushEvent(world, "control", ent.id[s], CTL_LOCK, ent.x[s], ent.y[s], untilT)
  end
end

-- Knocks enemy s knock units away from the tower, at most to the spawn
-- ring: along its ray, or once it has left it along the line from the
-- tower; the knock cancels its cast. A boss never moves: the knock only
-- cancels its cast, unless it comes from an ultimate (tags).
function Effect.knockBack(world, s, knock, tags)
  local ent = world.ent
  if hasBit(ent.flags[s], Defs.FLAG_BOSS) then
    if not hasBit(tags, Defs.TAG_ULT) then Effect.interruptCast(world, s, 0) end
    return
  end
  local t = world.towerSlot
  local tx, ty = ent.x[t], ent.y[t]
  local far = world.spec.spawnDist
  local d, nd, dx, dy = ent.dist[s], 0, 0, 0
  if ent.seek[s] == 1 then
    dx, dy = ent.x[s] - tx, ent.y[s] - ty
    d = Int.isqrt(dx * dx + dy * dy)
  end
  nd = d + knock
  if nd > far then nd = far end
  if nd > d then
    if ent.seek[s] == 1 and d > 0 then
      ent.x[s] = tx + floorDiv(dx * nd, d)
      ent.y[s] = ty + floorDiv(dy * nd, d)
    else
      local k = ent.dir[s] + 1
      ent.x[s] = tx + floorDiv(Int.UX[k] * nd, Int.UNIT)
      ent.y[s] = ty + floorDiv(Int.UY[k] * nd, Int.UNIT)
    end
    ent.dist[s] = nd
    world.grid.stale = true
    World.pushEvent(world, "knock", ent.id[s], 0, ent.x[s], ent.y[s], nd)
  end
  Effect.interruptCast(world, s, 0)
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

-- A damage-over-time value per tick: power at rank, with the damage
-- modifiers dmg.
local function dotValue(world, power, rankBp, rank, dmg)
  local v = Effect.ranked(world, power, rank, rankBp)
  if dmg ~= 0 then v = capped(bp(v, BP + dmg)) end
  return v
end

-- Puts status p on tgt from an ability with these tags, acting at rank
-- (its own rank realRank) with durationBp from its duration modifiers,
-- adding stacks; addPower (bp of the class unit) and addTicks are what
-- the points spent add to its power and duration. The damage modifiers
-- read the ability's tags with the periodic tag and the status's tags.
-- Against a boss, a damage-over-time value takes the boss's share of an
-- ultimate's boost (no speed part: haste does not speed up its ticks) and
-- the boss scale.
local function putStatus(world, tgt, p, tags, rank, realRank, durationBp, stacks, addPower, addTicks, source)
  local sp = world.spec.statuses[p]
  local value = 0
  if sp.power > 0 then
    local dotTags = tags
    if sp.tags > 0 then
      dotTags = Int.bitOr(dotTags, sp.tickTags)
    elseif not hasBit(dotTags, Defs.TAG_PERIODIC) then
      dotTags = dotTags + Defs.TAG_PERIODIC
    end
    local power = sp.power + addPower
    value = dotValue(world, power, sp.rankBp, rank, Mods.sum(world, Defs.M_DAMAGE, dotTags, sp.school))
    if hasBit(world.ent.flags[tgt], Defs.FLAG_BOSS) then
      if world.cache.limited or rank ~= realRank then
        value = share(value, dotValue(world, power, sp.rankBp, realRank,
          Mods.sumUnlimited(world, Defs.M_DAMAGE, dotTags, sp.school)))
      end
      if wide(tags) then value = bp(value, Defs.BOSS_FIELD_SCALE) end
    end
    if value < 1 then value = 1 end
  end
  if sp.charges > 0 then value = sp.charges end
  local duration = sp.duration + addTicks
  if durationBp ~= 0 then duration = bp(duration, BP + durationBp) end
  if duration < 1 then duration = 1 end
  local k = Effect.applyStatus(world, tgt, p, value, duration, stacks)
  if k > 0 then world.cache.tally.from[k] = source end
end

-- Puts status p on enemy tgt for a trigger, as ability row r would (its
-- rank, rank boost, tags and duration modifiers); with r 0, at rank 1
-- with the periodic tag and the status's school.
function Effect.statusFrom(world, r, tgt, p)
  if r == 0 then
    local tags = Defs.TAG_PERIODIC
    putStatus(world, tgt, p, tags, 1, 1, Mods.sum(world, Defs.M_DURATION, tags, world.spec.statuses[p].school), 1, 0, 0, 0)
    return
  end
  local cache = world.cache
  local as = world.spec.abilities[world.abl.spec[r]]
  local tags = as.tags
  local real = rankOf(world, r, as)
  local rank = real
  if cache.rankTo > rank and hasBit(tags, cache.rankTag) then rank = cache.rankTo end
  putStatus(world, tgt, p, tags, rank, real, Mods.sum(world, Defs.M_DURATION, tags, as.school), 1, 0, 0,
    world.abl.spec[r])
end

-- One prepared hit on tgt: damage, then if the target survived the
-- status it consumes leaves, and the ability's status, control (with its
-- lockout, attack slow and knock) and taunt land. Returns true if
-- tgt died.
function Effect.strike(world, ctx, tgt)
  if not world.ent.alive[tgt] then return false end
  if (ctx.base > 0 or ctx.flat > 0) and hit(world, ctx, tgt) then return true end
  if ctx.consume > 0 then Effect.removeStatus(world, tgt, ctx.consume) end
  local p = ctx.status
  if p > 0 then
    putStatus(world, tgt, p, ctx.tags, ctx.rank, ctx.realRank, ctx.durationBp, ctx.stacks, ctx.stPower, ctx.stTicks,
      ctx.row > 0 and world.abl.spec[ctx.row] or 0)
  end
  if ctx.slowTicks > 0 or ctx.rootTicks > 0 or ctx.stunTicks > 0 then
    Effect.applyControl(world, tgt, ctx.slowBp, ctx.slowTicks, ctx.rootTicks, ctx.stunTicks, ctx.tags, ctx.ctlBits)
  end
  if ctx.more == 1 then
    if ctx.lockTicks > 0 then Effect.silence(world, tgt, ctx.lockTicks, ctx.tags) end
    if ctx.atkSlowTicks > 0 then Effect.applyAtkSlow(world, tgt, ctx.atkSlowBp, ctx.atkSlowTicks) end
    if ctx.knock > 0 then Effect.knockBack(world, tgt, ctx.knock, ctx.tags) end
  end
  if ctx.tauntTicks > 0 then Effect.applyTaunt(world, tgt, ctx.src, ctx.tauntTicks) end
  return false
end
