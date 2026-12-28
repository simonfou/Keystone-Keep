local addonName, ns = ...

-- Content: its canonical hash, and the compiler that checks it and turns it
-- into the read-only spec a world runs on. Content distances are in arena
-- units and become 1/256 units here; ids become array indices.

local Sim = ns.Sim
local Int = Sim.Int
local World = Sim.World
local Defs = Sim.Defs
local Snapshot = Sim.Snapshot
local Rng = Sim.Rng

local SUB = World.SUB
local MAX_ID = 1000000
-- Card ids and icons are spell ids and file ids, larger than other ids.
local MAX_CARD_ID = 2147483646
-- Offer weights per rarity, Common to Epic.
local RARITY_WEIGHTS = { 60, 28, 10, 2 }
-- An ability's power with what its cost adds, in bp of the class unit.
local POWER_MAX = 10000000
-- A chain's bounces, the length of its scratch list.
local CHAIN_MAX = 16
-- A lane member's busy time: at the slowest haste (10%), ten times this
-- stays within the lane's restore bound.
local LANE_BUSY_MAX = 10000
-- A keep buff's stacks.
local BUFF_STACK_MAX = 10
-- A drop's lead in ticks, the live wards of one drop's spec, and the
-- centres of an Area on the allies.
local LEAD_MAX = 200
local WARD_CAP_MAX = 8
local ALLIES_MAX = 16

-- Canonical hash of the simulation content: keys in byte order, integers
-- only. Presentation data (names, icons, colours) is not part of it. The
-- stream and its digest are Snapshot's hasher's (Snapshot.newHasher,
-- Snapshot.digest), with its two lanes and count held in locals rather
-- than a sink's fields: see Int.hashSteps for why.
function Sim.contentHash(content)
  local hashSteps, byte = Int.hashSteps, string.byte
  local h1, h2, count = 0, 0, 0
  local function int(v)
    local s1, s2 = hashSteps(h1, h2, v)
    if not s1 then error("non-integer value in world state", 3) end
    h1, h2, count = s1, s2, count + 1
  end
  local function walk(v)
    local tv = type(v)
    if tv == "number" then
      int(1)
      int(v)
    elseif tv == "string" then
      int(2)
      local n = string.len(v)
      int(n)
      for i = 1, n do int(byte(v, i)) end
    elseif tv == "table" then
      local keys, n = Int.sortedKeys(v)
      int(3)
      int(n)
      for i = 1, n do
        local k = keys[i]
        local item = v[k]
        if type(item) == "string" then error("content values must be integers", 0) end
        walk(k)
        walk(item)
      end
    else
      error("content holds a " .. tv, 0)
    end
  end
  walk(content)
  return Snapshot.digest({ h1 = h1, h2 = h2, count = count })
end

local function need(t, key, lo, hi)
  local v = t[key]
  if not Int.isInt(v) or v < lo or v > hi then
    error("content field " .. key .. " out of range", 0)
  end
  return v
end

local function opt(t, key, lo, hi, default)
  if t[key] == nil then return default end
  return need(t, key, lo, hi)
end

local function listCount(t)
  local n = 0
  if t == nil then return 0 end
  while t[n + 1] ~= nil do n = n + 1 end
  return n
end

-- Maps each entry's id to its index; ids must be unique.
local function indexById(list, n, what, maxId)
  local index = {}
  for i = 1, n do
    local id = need(list[i], "id", 1, maxId or MAX_ID)
    if index[id] then error("duplicate " .. what .. " id", 0) end
    index[id] = i
  end
  return index
end

-- A filter on tags or marks names one bit (0: no filter).
local function oneBit(v, what)
  if v == 0 then return 0 end
  local b = 1
  while b < v do b = b * 2 end
  if b ~= v then error(what .. " must be a single bit", 0) end
  return v
end

-- A status with charges is a mark that hits spend (see Effect.hit), so it
-- carries no damage over time and no stacks. A pool status holds an
-- amount its ticks share out (EFF_POOL fills it), so it has a period, a
-- duration that holds a tick, and no power, charges or stacks. The
-- debuff fields (damage taken, Armor, weaken, cast slow) are read only
-- in content that has one, behind the spec's any* flags.
local function compileStatus(spec, t)
  local p = {
    id = t.id,
    period = opt(t, "period", 0, 100000, 0),
    power = opt(t, "power", 0, 1000000, 0),
    rankBp = opt(t, "rankBp", 0, 100000, 3500),
    duration = need(t, "duration", 1, Defs.MAX_TICKS),
    school = opt(t, "school", 0, 7, 0),
    mark = opt(t, "mark", 0, Defs.MARK_LOCAL_MAX, 0),
    charges = opt(t, "charges", 0, 100, 0),
    stackCap = opt(t, "stackCap", 1, Defs.STACK_MAX, 1),
    -- Stacks an entry gains after each of its own ticks, up to its cap,
    -- with its end and value kept (a damage-over-time that builds up).
    growStacks = opt(t, "growStacks", 0, Defs.STACK_MAX, 0),
    pool = opt(t, "pool", 0, 1, 0),
    -- Damage taken per stack by the carrier's hits or ticks of a school
    -- and a tag (0: any).
    takenBp = opt(t, "takenBp", -10000, 100000, 0),
    takenSchool = opt(t, "takenSchool", 0, 7, 0),
    takenTag = oneBit(opt(t, "takenTag", 0, Defs.BIT_TOP, 0), "a status's taken tag"),
    takenDot = opt(t, "takenDot", Defs.TAKEN_ALL, Defs.TAKEN_HITS, Defs.TAKEN_ALL),
    -- The share of the carrier's Armor gone, per stack; the share its
    -- attacks and bolts lose, and the share its casts take longer (the
    -- strongest entry of each counts).
    armorDown = opt(t, "armorDown", 0, Defs.BP, 0),
    weakenBp = opt(t, "weakenBp", 0, Defs.BP, 0),
    castSlowBp = opt(t, "castSlowBp", 0, 100000, 0),
    -- Tags its ticks carry with the periodic tag, for modifiers and
    -- triggers.
    tags = opt(t, "tags", 0, Defs.BITS_MAX, 0),
    -- unique: one carrier at a time (a Strike applying it waits); keep:
    -- never evicted.
    unique = opt(t, "unique", 0, 1, 0),
    keep = opt(t, "keep", 0, 1, 0),
    -- The share of the health its ticks remove that heals the tower.
    leechBp = opt(t, "leechBp", 0, Defs.BP, 0),
  }
  if p.charges > 0 and (p.period > 0 or p.power > 0) then error("a status with charges deals no damage", 0) end
  if p.leechBp > 0 and p.power == 0 and p.pool == 0 then error("a leech needs a status that deals damage", 0) end
  if p.charges > 0 and p.stackCap > 1 then error("a status with charges has no stacks", 0) end
  -- Only a hit's mark spends a charge: a charged status changes no damage
  -- taken and no Armor, which every hit would read without spending.
  if p.charges > 0 and (p.takenBp ~= 0 or p.armorDown > 0) then
    error("a status with charges changes no damage taken or Armor", 0)
  end
  if p.growStacks > 0 and (p.stackCap < 2 or p.period == 0) then
    error("a status that builds up stacks and ticks", 0)
  end
  if p.pool == 1 then
    if p.period == 0 then error("a pool needs a period", 0) end
    if p.power > 0 or p.charges > 0 or p.stackCap > 1 then error("a pool has no power, charges or stacks", 0) end
    if p.duration < p.period then error("a pool's duration holds no tick", 0) end
  end
  if p.takenBp == 0 and (p.takenSchool > 0 or p.takenTag > 0 or p.takenDot > 0) then
    error("a damage taken filter needs a share", 0)
  end
  -- At its cap of stacks, a share stays within 1000% either way, so the
  -- shares of six entries keep every damage product below 2^53.
  local taken = p.takenBp * p.stackCap
  if taken > 100000 or taken < -100000 then error("a damage taken share too large", 0) end
  if Int.hasBit(p.tags, Defs.TAG_FIELD) then error("only a field act carries the field tag", 0) end
  p.tickTags = Int.bitOr(p.tags, Defs.TAG_PERIODIC)
  if p.stackCap > 1 then spec.anyStacks = 1 end
  if p.takenBp ~= 0 then spec.anyTaken = 1 end
  if p.armorDown > 0 then
    spec.anyArmorDown = 1
    spec.anyPen = 1
  end
  if p.weakenBp > 0 then spec.anyWeaken = 1 end
  if p.castSlowBp > 0 then spec.anyCastSlow = 1 end
  if p.keep == 1 then spec.anyKeep = 1 end
  if p.leechBp > 0 then spec.anyLeech = 1 end
  return p
end

local function statusIndex(spec, id)
  if id == 0 then return 0 end
  local p = spec.statusIndex[id]
  if not p then error("content names an unknown status", 0) end
  return p
end

local function refIndex(index, id, what)
  if id == 0 then return 0 end
  local i = index[id]
  if not i then error("content names an unknown " .. what, 0) end
  return i
end

local function compileAbility(spec, t)
  local as = {
    id = t.id,
    act = need(t, "act", Defs.ACT_STRIKE, Defs.ACTS),
    passive = opt(t, "passive", 0, 1, 0),
    manual = opt(t, "manual", 0, 1, 0),
    idle = opt(t, "idle", 0, 1, 0),
    lockTicks = opt(t, "lockTicks", 0, 100000, 0),
    buff = refIndex(spec.buffIndex, opt(t, "buff", 0, MAX_ID, 0), "buff"),
    ward = refIndex(spec.wardIndex, opt(t, "ward", 0, MAX_ID, 0), "ward"),
    pet = refIndex(spec.petIndex, opt(t, "pet", 0, MAX_ID, 0), "pet"),
    count = opt(t, "count", 1, 16, 1),
    petCap = opt(t, "petCap", 1, 16, 16),
    rankOf = refIndex(spec.abilityIndex, opt(t, "rankOf", 0, MAX_ID, 0), "ability"),
    fixedRank = opt(t, "fixedRank", 0, 4, 0),
    origin = opt(t, "origin", 0, Defs.ORIGIN_ALLY, Defs.ORIGIN_OWNER),
    -- An Area on the allies: how many of them get it, and whether the
    -- tower is one of the candidates.
    allies = opt(t, "allies", 1, ALLIES_MAX, 1),
    withTower = opt(t, "withTower", 0, 1, 0),
    -- A drop: ticks of its target's walk it lands ahead of it, and the
    -- live wards of its spec it keeps.
    lead = opt(t, "lead", 0, LEAD_MAX, 0),
    wardCap = opt(t, "wardCap", 1, WARD_CAP_MAX, 1),
    -- A summon that only tops its pets up to petCap, its cooldown running
    -- only while they are fewer.
    refill = opt(t, "refill", 0, 1, 0),
    delay = opt(t, "delay", 0, 100000, 0),
    tauntTicks = opt(t, "tauntTicks", 0, 100000, 0),
    cd = need(t, "cd", 1, 100000),
    range = opt(t, "range", 0, 140, 0) * SUB,
    minRange = opt(t, "minRange", 0, 140, 0) * SUB,
    school = need(t, "school", 1, 7),
    tags = opt(t, "tags", 0, Defs.BITS_MAX, 0),
    power = opt(t, "power", 0, 1000000, 0),
    rankBp = opt(t, "rankBp", 0, 100000, 3500),
    status = statusIndex(spec, opt(t, "status", 0, MAX_ID, 0)),
    slowBp = opt(t, "slowBp", 0, 10000, 0),
    slowTicks = opt(t, "slowTicks", 0, 100000, 0),
    rootTicks = opt(t, "rootTicks", 0, 100000, 0),
    stunTicks = opt(t, "stunTicks", 0, 100000, 0),
    jumps = opt(t, "jumps", 1, 16, 1),
    jumpRange = opt(t, "jumpRange", 0, 140, 0) * SUB,
    falloff = opt(t, "falloff", 0, 10000, 0),
    radius = opt(t, "radius", 0, 140, 0) * SUB,
    cap = opt(t, "cap", 0, World.MAX_ENT, World.MAX_ENT),
    vsMark = oneBit(opt(t, "vsMark", 0, Defs.BIT_TOP, 0), "vsMark"),
    vsBp = opt(t, "vsBp", -10000, 100000, 0),
    splash = opt(t, "splash", 0, 140, 0) * SUB,
    splashBp = opt(t, "splashBp", 0, 10000, 0),
    -- Stacks its status gains per application; a status a hit removes
    -- from a target that survives, before its own status lands.
    stacks = opt(t, "stacks", 1, Defs.STACK_MAX, 1),
    consume = statusIndex(spec, opt(t, "consume", 0, MAX_ID, 0)),
    -- Hit bonuses: a share of the target's Armor ignored, crit chance, an
    -- elite bonus, and a sure crit against a target with the critMark mark.
    pierceBp = opt(t, "pierceBp", 0, Defs.BP, 0),
    critBp = opt(t, "critBp", -10000, 10000, 0),
    eliteBp = opt(t, "eliteBp", -10000, 100000, 0),
    critMark = oneBit(opt(t, "critMark", 0, Defs.BIT_TOP, 0), "critMark"),
    -- Per point a firing spends above its cost: bp of the class unit added
    -- to its status's power, ticks added to that status's duration, and
    -- ticks added to each control duration it sets.
    statusPerPoint = opt(t, "statusPerPoint", 0, 1000000, 0),
    durationPerPoint = opt(t, "durationPerPoint", 0, 100000, 0),
    controlPerPoint = opt(t, "controlPerPoint", 0, 100000, 0),
    -- The pass a timed row fires in each tick: below 8 before the others,
    -- above 8 after them.
    prio = opt(t, "prio", 1, 15, Defs.PRIO_NORMAL),
    -- Gates: a firing needs this buff up, or waits while that one is up
    -- until it ends within buffLeft ticks; a count of enemies within
    -- crowdRadius (an Area's own area without one) from minTargets to
    -- maxTargets (-1: no maximum), or with crowdElite an elite or boss
    -- among them (needed when no count is set); the tower's health at most
    -- hpBelow bp of its maximum (0: no gate).
    needBuff = refIndex(spec.buffIndex, opt(t, "needBuff", 0, MAX_ID, 0), "buff"),
    noBuff = refIndex(spec.buffIndex, opt(t, "noBuff", 0, MAX_ID, 0), "buff"),
    buffLeft = opt(t, "buffLeft", 0, Defs.MAX_TICKS, 0),
    minTargets = opt(t, "minTargets", 0, 64, 0),
    maxTargets = opt(t, "maxTargets", 0, 64, -1),
    crowdRadius = opt(t, "crowdRadius", 0, 140, 0) * SUB,
    crowdElite = opt(t, "crowdElite", 0, 1, 0),
    hpBelow = opt(t, "hpBelow", 0, 10000, 0),
    -- The ability of the same owner that the row loop fires when this row
    -- is ready and does not fire: a passive one, or a timed one that then
    -- fires only in this row's place.
    orElse = refIndex(spec.abilityIndex, opt(t, "orElse", 0, MAX_ID, 0), "ability"),
    -- A cost on a counter: a firing needs the counter at cost or more (and
    -- under below, when set), and spends cost plus whole costStep steps up
    -- to costMax, or with spendAll up to all the counter holds; perPoint
    -- adds power per point spent above the cost, and perUnit makes a
    -- Summon's count one per whole cost spent.
    ctr = refIndex(spec.counterIndex, opt(t, "ctr", 0, MAX_ID, 0), "counter"),
    cost = opt(t, "cost", 0, Defs.MAX_HP, 0),
    spendAll = opt(t, "spendAll", 0, 1, 0),
    costStep = opt(t, "costStep", 1, Defs.MAX_HP, 1),
    perPoint = opt(t, "perPoint", 0, 100000, 0),
    perUnit = opt(t, "perUnit", 0, 1, 0),
    below = opt(t, "below", 0, Defs.MAX_HP, 0),
    -- A chain with jumpCtr bounces jumpsPer more times per point that
    -- counter holds, up to the chain list's length.
    jumpCtr = refIndex(spec.counterIndex, opt(t, "jumpCtr", 0, MAX_ID, 0), "counter"),
    jumpsPer = opt(t, "jumpsPer", 1, CHAIN_MAX, 1),
    -- A member of the tower's action lane, which stays closed busy ticks
    -- after it fires (0: the tower's gcd, resolved in checkRows).
    lane = opt(t, "lane", 0, 1, 0),
    busy = opt(t, "busy", 0, LANE_BUSY_MAX, 0),
    -- A channelling member: its target's death ends the busy time early.
    channel = opt(t, "channel", 0, 1, 0),
    -- A second buff whose being up holds a firing (no window).
    noBuff2 = refIndex(spec.buffIndex, opt(t, "noBuff2", 0, MAX_ID, 0), "buff"),
    -- A health cost: hpCostBp of the tower's maximum health (hpCostOf 1:
    -- of its current health), paid once the act is done (hpCostKill 1:
    -- only when its first target still stands); with hpFloorBp, a gate
    -- that holds the firing while paying would leave the tower under that
    -- share of its maximum.
    hpCostBp = opt(t, "hpCostBp", 0, Defs.BP, 0),
    hpCostOf = opt(t, "hpCostOf", 0, 1, 0),
    hpCostKill = opt(t, "hpCostKill", 0, 1, 0),
    hpFloorBp = opt(t, "hpFloorBp", 0, Defs.BP, 0),
    -- The share of the health its hits remove that heals the tower.
    leechBp = opt(t, "leechBp", 0, Defs.BP, 0),
    -- Stored power: a counter whose points each hit adds as flat damage
    -- after the damage modifiers, emptied by the firing.
    addCounter = refIndex(spec.counterIndex, opt(t, "addCounter", 0, MAX_ID, 0), "counter"),
    -- What a hit does besides: knock pushes the enemy that many units
    -- away from the tower; atkSlowBp and atkSlowTicks slow its attacks
    -- (10000: none while it lasts); with breakable its stun ends on any
    -- damage, with freeze it is a freeze.
    knock = opt(t, "knock", 0, 140, 0) * SUB,
    atkSlowBp = opt(t, "atkSlowBp", 0, Defs.BP, 0),
    atkSlowTicks = opt(t, "atkSlowTicks", 0, 100000, 0),
    breakable = opt(t, "breakable", 0, 1, 0),
    freeze = opt(t, "freeze", 0, 1, 0),
    -- An Area whose inner bound is that ability's radius, as its radius
    -- modifiers leave it.
    minRangeOf = refIndex(spec.abilityIndex, opt(t, "minRangeOf", 0, MAX_ID, 0), "ability"),
    gated = 0, areaCrowd = 0,
    selN = 0, selFilter = {}, selScore = {}, selParam = {}, selNomark = {}, selHold = {}, selBuff = {},
    -- The one stage of an Area, a Field or a Buff: the condition its
    -- targets and its crowd count pass (every enemy for any other act);
    -- areaAll 1 while it lets every enemy through.
    areaFilter = Defs.F_ANY, areaParam = 0, areaNomark = 0, areaHold = 0, areaAll = 1,
  }
  if as.range >= spec.spawnDist then error("an ability reaches past the spawn ring", 0) end
  as.costMax = opt(t, "costMax", as.cost, Defs.MAX_HP, as.cost)
  local cost = as.cost > 0 or as.costMax > 0 or as.below > 0 or as.spendAll == 1
  local perPoint = as.perPoint > 0 or as.statusPerPoint > 0 or as.durationPerPoint > 0 or as.controlPerPoint > 0
  if as.ctr == 0 and (cost or t.costStep ~= nil or perPoint or as.perUnit == 1) then
    error("a cost needs a counter", 0)
  end
  local st = as.status > 0 and spec.statuses[as.status] or nil
  if as.statusPerPoint > 0 and not (st and st.power > 0) then
    error("status power per point needs a damage-over-time status", 0)
  end
  if as.durationPerPoint > 0 and not st then error("status ticks per point need a status", 0) end
  local ctl = as.slowTicks
  if as.rootTicks > ctl then ctl = as.rootTicks end
  if as.stunTicks > ctl then ctl = as.stunTicks end
  if as.atkSlowTicks > ctl then ctl = as.atkSlowTicks end
  if as.controlPerPoint > 0 and ctl == 0 then error("control per point needs control", 0) end
  as.pointStatus = 0
  if as.statusPerPoint > 0 or as.durationPerPoint > 0 or as.controlPerPoint > 0 then as.pointStatus = 1 end
  if as.ctr > 0 then
    local cap = spec.counters[as.ctr].cap
    if not cost then error("an ability's counter needs a cost or a bound", 0) end
    -- Spending all reaches the cap at most, which bounds the checks below.
    if as.spendAll == 1 then
      if t.costMax ~= nil then error("a cost that spends all takes no costMax", 0) end
      if as.cost > cap then error("a cost is above its counter's cap", 0) end
      as.costMax = cap
    end
    if as.costMax > cap or as.below > cap then error("a cost is above its counter's cap", 0) end
    if as.below > 0 and as.below <= as.cost then error("a cost leaves its bound no room", 0) end
    if perPoint and as.costMax == as.cost and as.spendAll == 0 then
      error("power per point needs a cost range", 0)
    end
    -- A cost modifier may lower the cost to 0, so with spendAll every
    -- point up to the cap can count.
    local points = as.costMax - as.cost
    if as.spendAll == 1 then points = cap end
    if as.power + as.perPoint * points > POWER_MAX then error("power per point too large", 0) end
    if st and st.power + as.statusPerPoint * points > 1000000 then error("status power per point too large", 0) end
    if st and st.duration + as.durationPerPoint * points > Defs.MAX_TICKS then
      error("status ticks per point too large", 0)
    end
    if ctl + as.controlPerPoint * points > 100000 then error("control per point too large", 0) end
    if as.perPoint > 0 and as.act ~= Defs.ACT_STRIKE and as.act ~= Defs.ACT_CHAIN and as.act ~= Defs.ACT_AREA
      and as.act ~= Defs.ACT_FIELD and as.act ~= Defs.ACT_INTERRUPT and as.act ~= Defs.ACT_TOTEMS then
      error("power per point needs an ability that hits", 0)
    end
    if as.perUnit == 1 then
      if as.act ~= Defs.ACT_SUMMON or as.cost < 1 then error("a count per unit needs a summon and a cost", 0) end
      if as.count * Int.floorDiv(as.costMax, as.cost) > as.petCap then error("a summon outnumbers its cap", 0) end
    end
  end
  if as.jumpCtr > 0 and (as.act ~= Defs.ACT_CHAIN or as.jumpRange < 1) then
    error("counter jumps need a chain with a jump range", 0)
  end
  if as.jumpCtr == 0 and t.jumpsPer ~= nil then error("jumps per point need a counter", 0) end
  if as.busy > 0 and as.lane == 0 then error("a busy time needs a lane", 0) end
  if as.channel == 1 and as.lane == 0 then error("a channel needs a lane", 0) end
  if as.channel == 1 and as.act ~= Defs.ACT_STRIKE and as.act ~= Defs.ACT_CHAIN and as.act ~= Defs.ACT_INTERRUPT then
    error("a channel needs a target", 0)
  end
  if as.lane == 1 and (as.passive == 1 or as.manual == 1) then error("a lane member is timed", 0) end
  if as.buffLeft > 0 and as.noBuff == 0 then error("a buff window needs a buff to wait on", 0) end
  if as.maxTargets >= 0 and as.minTargets > as.maxTargets then error("a crowd's minimum is above its maximum", 0) end
  local crowd = as.minTargets > 0 or as.maxTargets >= 0 or as.crowdElite == 1
  if crowd and as.crowdRadius == 0 and as.act ~= Defs.ACT_AREA then error("a crowd count needs a radius", 0) end
  if as.crowdRadius > 0 and not crowd then error("a crowd radius needs a count", 0) end
  -- An Area with no crowd radius counts the enemies its own area holds.
  if crowd and as.crowdRadius == 0 then as.areaCrowd = 1 end
  if as.needBuff > 0 or as.noBuff > 0 or as.noBuff2 > 0 or as.hpBelow > 0 or as.hpFloorBp > 0
    or as.crowdRadius > 0 then
    as.gated = 1
  end
  local act = as.act
  local hits = act == Defs.ACT_STRIKE or act == Defs.ACT_CHAIN or act == Defs.ACT_AREA or act == Defs.ACT_FIELD
    or act == Defs.ACT_INTERRUPT or act == Defs.ACT_TOTEMS
  if as.hpCostBp == 0 and (as.hpCostOf > 0 or as.hpCostKill > 0 or as.hpFloorBp > 0) then
    error("a health cost's options need a cost", 0)
  end
  if as.hpCostKill == 1 and act ~= Defs.ACT_STRIKE and act ~= Defs.ACT_CHAIN and act ~= Defs.ACT_INTERRUPT then
    error("a cost on survival needs a target", 0)
  end
  if as.leechBp > 0 then
    if not hits then error("a leech needs an ability that hits", 0) end
    spec.anyLeech = 1
  end
  if as.addCounter > 0 and not hits then error("stored power needs an ability that hits", 0) end
  if (as.atkSlowBp > 0) ~= (as.atkSlowTicks > 0) then error("an attack slow needs a strength and a duration", 0) end
  if (as.breakable == 1 or as.freeze == 1) and as.stunTicks == 0 then
    error("a breakable stun or a freeze needs a stun", 0)
  end
  if not hits and (as.lockTicks > 0 or as.knock > 0 or as.atkSlowTicks > 0) then
    error("control needs an ability that hits", 0)
  end
  -- An Interrupt locks out the cast it stops, as a kick does (aimed at an
  -- enemy that is not casting, it only hits); any other act's hit locks
  -- out its target whether it casts or not.
  as.silence = 0
  if act ~= Defs.ACT_INTERRUPT then as.silence = as.lockTicks end
  as.more = 0
  if as.silence > 0 or as.knock > 0 or as.atkSlowTicks > 0 then as.more = 1 end
  as.ctlBits = 0
  if as.breakable == 1 then as.ctlBits = as.ctlBits + Defs.CTL_BREAKABLE end
  if as.freeze == 1 then as.ctlBits = as.ctlBits + Defs.CTL_FROZEN end
  if as.atkSlowTicks > 0 then spec.anyAtkSlow = 1 end
  if as.breakable == 1 then spec.anyBreak = 1 end
  if as.atkSlowTicks > 0 or as.ctlBits > 0 then spec.anyCtl = 1 end
  if as.minRangeOf > 0 then
    if act ~= Defs.ACT_AREA then error("only an area reads another's radius", 0) end
    if as.minRange > 0 then error("an area takes one inner bound", 0) end
  end
  if act == Defs.ACT_BUFF and as.buff == 0 then error("a buff ability needs a buff", 0) end
  if as.idle == 1 and act ~= Defs.ACT_BUFF then error("only a buff fires with no enemy alive", 0) end
  if act == Defs.ACT_PLACE and as.ward == 0 then error("a placeable needs a ward", 0) end
  if act == Defs.ACT_DROP and as.ward == 0 then error("a drop needs a ward", 0) end
  if act ~= Defs.ACT_DROP and (t.lead ~= nil or t.wardCap ~= nil) then error("a lead and a ward cap need a drop", 0) end
  if act == Defs.ACT_DROP and t.manual == 1 then error("a drop is never manual", 0) end
  if as.origin ~= Defs.ORIGIN_ALLY and (t.allies ~= nil or t.withTower ~= nil) then
    error("allies and the tower need an area on the allies", 0)
  end
  if as.refill == 1 and act ~= Defs.ACT_SUMMON then error("a refill needs a summon", 0) end
  if act == Defs.ACT_SUMMON and as.pet == 0 then error("a summon needs a pet", 0) end
  if as.count > as.petCap then error("a summon outnumbers its cap", 0) end
  if as.origin > 0 and act ~= Defs.ACT_AREA then error("only an area has an origin", 0) end
  if as.origin == Defs.ORIGIN_TARGET and as.passive == 0 then
    error("an area centred on a trigger's target is passive", 0)
  end
  if as.splash > 0 and (act ~= Defs.ACT_STRIKE or as.splashBp < 1) then
    error("a splash needs a strike and a power", 0)
  end
  -- A cap of 0 waits for the targets M_CAP adds.
  if as.cap == 0 and act ~= Defs.ACT_AREA and as.splash == 0 then error("a cap of 0 needs an area or a splash", 0) end
  if as.stacks > 1 and not (st and st.stackCap > 1) then error("stacks need a stacking status", 0) end
  if st and st.pool == 1 then error("a pool status fills from a pool effect", 0) end
  if st and st.unique == 1 and (act ~= Defs.ACT_STRIKE or as.splash > 0) then
    error("a unique status comes from a strike without a splash", 0)
  end
  if as.consume > 0 and (act == Defs.ACT_BUFF or act == Defs.ACT_PLACE or act == Defs.ACT_SUMMON
    or act == Defs.ACT_DROP) then
    error("a consume needs an ability that hits", 0)
  end
  if as.pierceBp > 0 then spec.anyPen = 1 end
  as.unique = 0
  if st and st.unique == 1 then as.unique = 1 end
  if (act == Defs.ACT_STRIKE or act == Defs.ACT_CHAIN or act == Defs.ACT_INTERRUPT or act == Defs.ACT_PLACE
    or act == Defs.ACT_DROP) and as.range < 1 then
    error("a targeted ability needs a range", 0)
  end
  if act == Defs.ACT_TOTEMS and as.power > 0 and as.radius < 1 then error("a totem burst needs a radius", 0) end
  if act == Defs.ACT_PLACE then as.manual = 1 end
  if act == Defs.ACT_AREA and as.radius < 1 then error("an area needs a radius", 0) end
  if act == Defs.ACT_AREA and as.minRange >= as.radius then error("an area's minRange leaves it no room", 0) end
  if as.jumps > 1 and as.jumpRange < 1 then error("a chain needs a jump range", 0) end
  -- Screen-wide damage is what the boss scale keys on.
  local field = Int.hasBit(as.tags, Defs.TAG_FIELD)
  if act == Defs.ACT_FIELD and not field then as.tags = as.tags + Defs.TAG_FIELD end
  if act ~= Defs.ACT_FIELD and field then error("only a field act carries the field tag", 0) end
  local n = listCount(t.sel)
  local picks = as.act == Defs.ACT_STRIKE or as.act == Defs.ACT_CHAIN or as.act == Defs.ACT_DROP
  if picks and n == 0 then error("a targeted ability needs a selector", 0) end
  if n > 3 then error("at most three selector stages", 0) end
  -- An Area or a Field takes one stage, as a filter on whom it hits and
  -- counts; a Buff one, as the filter of its crowd count. No score is read
  -- and no buff skips it. No other act reads a stage.
  local area = as.act == Defs.ACT_AREA or as.act == Defs.ACT_FIELD
  if n > 0 and not area and not picks then
    if as.act ~= Defs.ACT_BUFF then error("this act reads no selector", 0) end
    if as.crowdRadius == 0 then error("a buff's filter stage needs a crowd radius", 0) end
    area = true
  end
  if area and n > 1 then error("an area has one filter stage at most", 0) end
  for k = 1, n do
    local stage = t.sel[k]
    local filter = need(stage, "filter", Defs.F_ANY, Defs.FILTERS)
    local marked = filter == Defs.F_MARK or filter == Defs.F_NOMARK
    -- A status id, or a mark bit.
    local param = opt(stage, "param", 0, marked and Defs.BIT_TOP or MAX_ID, 0)
    if filter == Defs.F_LACKS then
      if param == 0 then error("a lacks stage needs a status", 0) end
      param = statusIndex(spec, param)
    elseif marked then
      if param == 0 then error("a mark stage needs a mark", 0) end
      oneBit(param, "a mark stage's mark")
    end
    local score
    if area then
      score = opt(stage, "score", Defs.S_NEAREST, Defs.SCORES, Defs.S_NEAREST)
    else
      score = need(stage, "score", Defs.S_NEAREST, Defs.SCORES)
    end
    -- Marks counts the status entries that carry a class-local mark.
    if score == Defs.S_MARKS and (filter ~= Defs.F_MARK or param > Defs.MARK_LOCAL_MAX) then
      error("a marks score needs a mark stage on a class-local mark", 0)
    end
    local buff = refIndex(spec.buffIndex, opt(stage, "buff", 0, MAX_ID, 0), "buff")
    if area and buff > 0 then error("an area's filter stage names no buff", 0) end
    -- A second condition, both of which must hold: the enemy lacks the
    -- nomark bit, and with hold 1 a root or stun would take on it now.
    local nomark = oneBit(opt(stage, "nomark", 0, Defs.BIT_TOP, 0), "a stage's nomark")
    local hold = opt(stage, "hold", 0, 1, 0)
    if nomark > 0 and filter == Defs.F_MARK and nomark == param then
      error("a stage needs and refuses one mark", 0)
    end
    if hold == 1 and filter == Defs.F_MARK
      and (param == Defs.MARK_HELD or param == Defs.MARK_STUNNED or param == Defs.MARK_BOSS) then
      error("a hold stage takes no held enemy and no boss", 0)
    end
    as.selFilter[k] = filter
    as.selScore[k] = score
    as.selParam[k] = param
    as.selNomark[k] = nomark
    as.selHold[k] = hold
    as.selBuff[k] = buff
    if area then
      as.areaFilter, as.areaParam, as.areaNomark, as.areaHold = filter, param, nomark, hold
      if filter ~= Defs.F_ANY or nomark > 0 or hold == 1 then as.areaAll = 0 end
    end
  end
  as.selN = n
  return as
end

-- A modifier with a counter (ctr) counts its value once per point the
-- counter holds when it is read; only the stats read as an ability fires
-- may, so no cached value goes stale, and value x cap stays within the
-- bound of any modifier.
local CTR_STATS = { [Defs.M_DAMAGE] = true, [Defs.M_CRIT] = true, [Defs.M_CRIT_MULT] = true, [Defs.M_VS_ELITE] = true }

local function compileMods(spec, list)
  local mods, n = {}, listCount(list)
  for i = 1, n do
    local m = list[i]
    local mod = {
      stat = need(m, "stat", 1, Defs.MOD_STATS),
      tag = oneBit(opt(m, "tag", 0, Defs.BIT_TOP, 0), "a modifier tag"),
      school = opt(m, "school", 0, 7, 0),
      value = need(m, "value", -100000, 100000),
      ctr = refIndex(spec.counterIndex, opt(m, "ctr", 0, MAX_ID, 0), "counter"),
      -- Against targets carrying this mark only; with each, once per entry
      -- carrying it (perStack: once per stack of those entries), at most
      -- each times.
      mark = oneBit(opt(m, "mark", 0, Defs.BIT_TOP, 0), "a modifier mark"),
      each = opt(m, "each", 0, Defs.STACK_MAX * World.STATUS_SLOTS, 0),
      perStack = opt(m, "perStack", 0, 1, 0),
    }
    if mod.mark > 0 then
      if mod.stat ~= Defs.M_DAMAGE and mod.stat ~= Defs.M_CRIT then
        error("a mark modifier is a damage or crit chance modifier", 0)
      end
      if mod.ctr > 0 then error("a mark modifier does not scale with a counter", 0) end
      local v = mod.value
      if v < 0 then v = -v end
      if mod.each > 1 then v = v * mod.each end
      if v > 100000 then error("a mark modifier too large", 0) end
      spec.markModN = spec.markModN + 1
      if spec.markModN > World.MARK_MOD_MAX then error("too many mark modifiers", 0) end
      spec.anyMarkMod = 1
    elseif mod.each > 0 then
      error("a count per entry needs a mark", 0)
    end
    if mod.perStack == 1 and mod.each == 0 then error("a count per stack needs each", 0) end
    if mod.stat == Defs.M_ARMOR_PEN then spec.anyPen = 1 end
    if mod.stat == Defs.M_CAP then
      spec.anyCap = 1
      if mod.value > 0 then
        spec.capModN = spec.capModN + 1
        spec.capMods[spec.capModN] = mod
      end
    end
    if mod.stat == Defs.M_CHANCE then
      -- A trigger's chance is read by its chance tag alone.
      if mod.tag == 0 or mod.school ~= 0 then error("a chance modifier needs a tag and no school", 0) end
      spec.anyChance = 1
      spec.chanceTagN = spec.chanceTagN + 1
      spec.chanceTags[spec.chanceTagN] = mod.tag
    end
    if mod.ctr > 0 then
      if not CTR_STATS[mod.stat] then error("only a damage, crit or elite modifier scales with a counter", 0) end
      local v = mod.value
      if v < 0 then v = -v end
      if v * spec.counters[mod.ctr].cap > 100000 then error("a counter-scaled modifier too large", 0) end
    end
    if mod.stat == Defs.M_MAX_HP and (mod.tag ~= 0 or mod.school ~= 0) then
      error("max health has no tag or school", 0)
    end
    if mod.stat == Defs.M_ARMOR and (mod.tag ~= 0 or mod.school ~= 0) then
      error("Armor has no tag or school", 0)
    end
    -- The tower's defence is read once per enemy attack, from every source.
    local stat = mod.stat
    if stat == Defs.M_TAKEN or stat == Defs.M_BLOCK or stat == Defs.M_DODGE then
      if mod.tag ~= 0 or mod.school ~= 0 then error("damage taken, block and dodge have no tag or school", 0) end
      if stat == Defs.M_TAKEN then spec.anyTowerTaken = 1 else spec.anyAvoid = 1 end
    end
    if stat == Defs.M_MITIGATION then
      if mod.tag ~= 0 or mod.school ~= 0 then error("mitigation has no tag or school", 0) end
      spec.anyMitigation = 1
    end
    if stat == Defs.M_SHIELD and mod.school ~= 0 then error("a shield modifier has no school", 0) end
    if stat == Defs.M_LEECH then spec.anyLeech = 1 end
    if (mod.stat == Defs.M_LIFE or mod.stat == Defs.M_BUFF_DURATION) and mod.school ~= 0 then
      error("life and buff duration have no school", 0)
    end
    -- A pet's leash, speed, max health and Armor read its tags alone; the
    -- last three are rewritten on every live pet when a source changes.
    -- Each must reach some pet, checked once the pets are compiled.
    if stat == Defs.M_LEASH or stat == Defs.M_MOVE or stat == Defs.M_PET_HP or stat == Defs.M_PET_ARMOR then
      if mod.school ~= 0 then error("a pet modifier has no school", 0) end
      if stat ~= Defs.M_LEASH then spec.anyPetMods = 1 end
      spec.petModN = spec.petModN + 1
      spec.petMods[spec.petModN] = mod
    end
    mods[i] = mod
  end
  return mods, n
end

-- Max health and Armor are set at the start of a run and after each pick,
-- so only the tower and its cards may change them.
local function noMaxHp(mods, n)
  for i = 1, n do
    if mods[i].stat == Defs.M_MAX_HP then error("max health comes from the tower and its cards", 0) end
    if mods[i].stat == Defs.M_ARMOR then error("Armor comes from the tower and its cards", 0) end
  end
end

-- Whether shield b has a cap whoever applies it: a base share or its own
-- power.
local function ownCap(b)
  return b.shieldBp > 0 or b.shieldPower > 0
end

local function compileBuff(spec, t)
  local b = {
    id = t.id,
    duration = need(t, "duration", 1, Defs.MAX_TICKS),
    charges = opt(t, "charges", 0, 1000, 0),
    consumeTag = oneBit(opt(t, "consumeTag", 0, Defs.BIT_TOP, 0), "consumeTag"),
    ultimate = opt(t, "ultimate", 0, 1, 0),
    rankTo = opt(t, "rankTo", 0, 4, 0),
    rankTag = oneBit(opt(t, "rankTag", 0, Defs.BIT_TOP, 0), "rankTag"),
    endAbility = refIndex(spec.abilityIndex, opt(t, "endAbility", 0, MAX_ID, 0), "ability"),
    cdTo = opt(t, "cdTo", 0, 100000, 0),
    cdTag = oneBit(opt(t, "cdTag", 0, Defs.BIT_TOP, 0), "cdTag"),
    tags = opt(t, "tags", 0, Defs.BITS_MAX, 0),
    -- A block or a dodge (its event) that spends a charge.
    spendOn = opt(t, "spendOn", 0, Defs.ON_EVENTS, 0),
    -- Stacks one more each time it is applied while up, up to stackCap.
    stackCap = opt(t, "stackCap", 1, BUFF_STACK_MAX, 1),
    -- A shield on the tower: its cap's share of the tower's base health,
    -- its own power (bp of the class unit) at the rank of the ability
    -- shieldRank names, the share of its cap it holds when applied, and
    -- the counter that receives what it absorbs.
    shield = opt(t, "shield", 0, 1, 0),
    shieldBp = opt(t, "shieldBp", 0, Defs.BP, 0),
    shieldPower = opt(t, "shieldPower", 0, 1000000, 0),
    shieldRank = refIndex(spec.abilityIndex, opt(t, "shieldRank", 0, MAX_ID, 0), "ability"),
    shieldFill = opt(t, "shieldFill", 1, Defs.BP, Defs.BP),
    store = refIndex(spec.counterIndex, opt(t, "store", 0, MAX_ID, 0), "counter"),
    -- Marks the abilities that spend its charges count as their targets
    -- carrying ("treat as frozen").
    marks = opt(t, "marks", 0, Defs.BITS_MAX, 0),
    -- Wards and pets whose tags carry this bit keep 1 health while it is up.
    undyingTag = oneBit(opt(t, "undyingTag", 0, Defs.BIT_TOP, 0), "undyingTag"),
  }
  if b.undyingTag > 0 then spec.anyAllyDeath = 1 end
  if b.marks > 0 then
    if b.consumeTag == 0 then error("buff marks need a consume tag", 0) end
    spec.anyBuffMarks = 1
  end
  if b.spendOn ~= 0 and b.spendOn ~= Defs.ON_BLOCK and b.spendOn ~= Defs.ON_DODGE then
    error("a buff spends on a block or a dodge", 0)
  end
  if b.spendOn > 0 and b.charges == 0 then error("a buff that spends on an event needs charges", 0) end
  if b.shield == 1 then
    if b.charges > 0 or b.consumeTag > 0 or b.stackCap > 1 then error("a shield has no charges and no stacks", 0) end
    if b.shieldRank > 0 and b.shieldPower == 0 then error("a shield's rank needs its own power", 0) end
    spec.anyShield = 1
  elseif b.shieldBp > 0 or b.shieldPower > 0 or b.shieldRank > 0 or t.shieldFill ~= nil or b.store > 0 then
    error("shield fields need a shield", 0)
  end
  if b.stackCap > 1 then spec.anyBuffStacks = 1 end
  if b.rankTo > 0 and b.rankTag == 0 then error("a rank boost needs a tag", 0) end
  if b.cdTo > 0 and b.cdTag == 0 then error("a cooldown override needs a tag", 0) end
  -- Buff duration modifiers read the buff's tags; an ultimate's buff
  -- carries the ultimate tag.
  if b.ultimate == 1 and not Int.hasBit(b.tags, Defs.TAG_ULT) then b.tags = b.tags + Defs.TAG_ULT end
  b.mods, b.modN = compileMods(spec, t.mods)
  noMaxHp(b.mods, b.modN)
  -- An ultimate buff's rows count in part against a boss; a mark row
  -- would need that share in every hit.
  for i = 1, b.modN do
    if b.mods[i].mark > 0 then error("a keep buff has no mark modifier", 0) end
    -- At its cap of stacks a modifier stays within the bound of any one.
    local v = b.mods[i].value * b.stackCap
    if v > 100000 or v < -100000 then error("a stacking buff's modifier too large", 0) end
  end
  return b
end

-- A counter's cap is at most 1000, or MAX_HP for a store (a counter that
-- holds an amount rather than charges). waveBp scales it at each wave
-- start; with fade its decay counts from the gain that lifted it from 0;
-- while its hold buff is up it neither decays nor drops on a spend.
local function compileCounter(spec, t)
  local store = opt(t, "store", 0, 1, 0)
  local top = 1000
  if store == 1 then top = Defs.MAX_HP end
  local c = {
    id = t.id,
    store = store,
    cap = need(t, "cap", 1, top),
    start = opt(t, "start", 0, top, 0),
    decay = opt(t, "decay", 0, 100000, 0),
    refill = opt(t, "refill", 0, 100000, 0),
    waveBp = opt(t, "waveBp", 0, Defs.BP, Defs.BP),
    fade = opt(t, "fade", 0, 1, 0),
    hold = refIndex(spec.buffIndex, opt(t, "hold", 0, MAX_ID, 0), "buff"),
  }
  if c.start > c.cap then error("a counter starts above its cap", 0) end
  if c.fade == 1 and c.decay == 0 then error("a fading counter needs a decay", 0) end
  return c
end

local function compileTrigger(spec, t)
  local g = {
    on = need(t, "on", 1, Defs.ON_EVENTS),
    tag = oneBit(opt(t, "tag", 0, Defs.BIT_TOP, 0), "a trigger tag"),
    ability = refIndex(spec.abilityIndex, opt(t, "ability", 0, MAX_ID, 0), "ability"),
    status = refIndex(spec.statusIndex, opt(t, "status", 0, MAX_ID, 0), "status"),
    chance = opt(t, "chance", 0, 10000, 10000),
    icd = opt(t, "icd", 0, 100000, 0),
    noEcho = opt(t, "noEcho", 0, 1, 0),
    onlyEcho = opt(t, "onlyEcho", 0, 1, 0),
    elem = opt(t, "elem", 0, Defs.ELEMENTS, 0),
    buff = refIndex(spec.buffIndex, opt(t, "buff", 0, MAX_ID, 0), "buff"),
    -- 1: the buff filter reads the window an ability gate reads (up, not
    -- on the buff's end tick) instead of active.
    buffUp = opt(t, "buffUp", 0, 1, 0),
    -- An enemy target that carries this mark bit; the causing ability's
    -- school, or the ticking status's (0: any).
    mark = oneBit(opt(t, "mark", 0, Defs.BIT_TOP, 0), "a trigger mark"),
    school = opt(t, "school", 0, 7, 0),
    -- The tag bit the chance modifiers read (0: the tag filter's), on any
    -- event: a proc family's own tag, apart from what it listens to.
    chanceTag = oneBit(opt(t, "chanceTag", 0, Defs.BIT_TOP, 0), "a trigger chance tag"),
    effect = need(t, "effect", 1, Defs.EFFECTS),
    -- A hit-taken trigger that also hears ranged attacks and bolts.
    ranged = opt(t, "ranged", 0, 1, 0),
    a = opt(t, "a", 0, MAX_ID, 0),
    b = opt(t, "b", 0, MAX_ID, 0),
    -- A tag bit for a cut or a reset that names no ability.
    c = opt(t, "c", 0, Defs.BIT_TOP, 0),
  }
  if g.noEcho == 1 and g.onlyEcho == 1 then error("a trigger takes echoes or not", 0) end
  if g.chanceTag == 0 then g.chanceTag = g.tag end
  if g.elem > 0 and g.on ~= Defs.ON_EXPIRE then error("only an expiry filters on an element", 0) end
  local e, on = g.effect, g.on
  local cTag = g.a == 0 and (e == Defs.EFF_CUT or (e == Defs.EFF_RESET and g.b > 0))
  if cTag then
    g.c = oneBit(g.c, "a cut or reset tag")
  elseif g.c > MAX_ID then
    error("content field c out of range", 0)
  end
  local death = on == Defs.ON_DEATH
  if g.ranged == 1 and on ~= Defs.ON_HIT_TAKEN then error("only a hit taken comes from range", 0) end
  if g.buffUp == 1 and g.buff == 0 then error("a trigger read while a buff is up needs a buff", 0) end
  if g.buffUp == 1 and on == Defs.ON_BREAK then error("a break trigger hears its shield's break", 0) end
  if on == Defs.ON_BREAK and g.buff > 0 and spec.buffs[g.buff].shield == 0 then
    error("a break trigger's buff is a shield", 0)
  end
  -- A hit taken, a block, a dodge, a break and a hit on an ally are aimed
  -- at the attacker.
  local taken = on == Defs.ON_HIT_TAKEN or on == Defs.ON_BREAK or on == Defs.ON_BLOCK or on == Defs.ON_DODGE
    or on == Defs.ON_ALLY_HIT
  if on == Defs.ON_ALLY_HIT then spec.anyAllyHit = 1 end
  if g.mark > 0 and (on == Defs.ON_WAVE or on == Defs.ON_EXPIRE) then
    error("a mark filter needs an enemy target", 0)
  end
  if g.school > 0 and (taken or on == Defs.ON_WAVE or on == Defs.ON_EXPIRE or death) then
    error("a school filter needs an ability or a status", 0)
  end
  -- A status names the ticking status, or one the dead enemy carried.
  if g.status > 0 and on ~= Defs.ON_DOT and not death then error("a status filter needs a tick or a death", 0) end
  -- Filters that could never match together: a cast that aims at nobody
  -- carries no mark, and a named ability or status has its own school.
  -- The effects that need the enemy the event aims at never act on such
  -- a cast either.
  local aimed = e == Defs.EFF_ZAP or e == Defs.EFF_STATUS or e == Defs.EFF_LATER_AT or e == Defs.EFF_CLEAVE
  if (g.mark > 0 or aimed) and on == Defs.ON_CAST and g.ability > 0 then
    local act = spec.abilities[g.ability].act
    if act ~= Defs.ACT_STRIKE and act ~= Defs.ACT_CHAIN and act ~= Defs.ACT_INTERRUPT and act ~= Defs.ACT_DROP then
      if g.mark > 0 then error("a mark filter needs a cast with a target", 0) end
      error("this effect needs a cast with a target", 0)
    end
  end
  -- A status tick, a hit taken, a wave start, an expiry and a death come
  -- from no ability row: no ability or ability tag to match, never an
  -- echo, and nothing to echo or repeat. A tick's tag filter reads its
  -- status's tags, an expiry's the ally's own (checked once every ward
  -- and pet is known).
  local rowless = on == Defs.ON_DOT or taken or on == Defs.ON_WAVE or on == Defs.ON_EXPIRE or death
  if rowless and (g.ability > 0 or (g.tag > 0 and on ~= Defs.ON_DOT and on ~= Defs.ON_EXPIRE)) then
    error("this event has no ability to match", 0)
  end
  -- A tick carries the periodic tag and its status's tags.
  if g.tag > 0 and on == Defs.ON_DOT then
    local carried = false
    for i = 1, spec.statusN do
      local sp = spec.statuses[i]
      if sp.period > 0 and Int.hasBit(sp.tickTags, g.tag) and (g.status == 0 or g.status == i) then carried = true end
    end
    if not carried then error("no status tick carries this tag", 0) end
  end
  if g.school > 0 and g.ability > 0 and spec.abilities[g.ability].school ~= g.school then
    error("a school filter differs from its ability's", 0)
  end
  if g.school > 0 and on == Defs.ON_DOT and g.status > 0 and spec.statuses[g.status].school ~= g.school then
    error("a school filter differs from its status's", 0)
  end
  if rowless and g.onlyEcho == 1 then error("only an ability's events have echoes", 0) end
  if rowless and (e == Defs.EFF_ECHO or ((e == Defs.EFF_EXTRA or e == Defs.EFF_CLEAVE) and g.a == 0)) then
    error("this event has no ability to repeat", 0)
  end
  if e == Defs.EFF_ECHO then
    if g.a < 1 or g.a > 100000 then error("an echo needs a delay of 1 to 100000 ticks", 0) end
    if g.b < 1 or g.b > Defs.TRIGGER_POWER_MAX then error("an echo needs a power", 0) end
  elseif e == Defs.EFF_EXTRA then
    g.a = refIndex(spec.abilityIndex, g.a, "ability")
    if g.b < 1 or g.b > 8 then error("extra attacks: 1 to 8", 0) end
    if g.c < 1 or g.c > Defs.TRIGGER_POWER_MAX then error("extra attacks need a power", 0) end
  elseif e == Defs.EFF_COUNTER then
    g.a = refIndex(spec.counterIndex, g.a, "counter")
    g.c = refIndex(spec.abilityIndex, g.c, "ability")
    if g.a == 0 then error("a counter effect needs a counter", 0) end
  elseif e == Defs.EFF_RESET then
    g.a = refIndex(spec.abilityIndex, g.a, "ability")
    -- With no ability: the causing row (b 0), or the tower's row with the
    -- tag c that has the most cooldown left (b 1) or the longest base
    -- cooldown still cooling (b 2).
    if g.a > 0 and (g.b ~= 0 or g.c ~= 0) then error("a reset names an ability or a mode", 0) end
    if g.a == 0 and g.b > 2 then error("a reset mode is 0 to 2", 0) end
    if g.a == 0 and g.b == 0 then
      if g.c ~= 0 then error("a reset names an ability or a mode", 0) end
      if on ~= Defs.ON_HIT and on ~= Defs.ON_CRIT and on ~= Defs.ON_KILL and on ~= Defs.ON_CAST then
        error("a reset of the causing ability needs an ability's event", 0)
      end
    end
  elseif e == Defs.EFF_BUFF then
    g.a = refIndex(spec.buffIndex, g.a, "buff")
    if g.a == 0 then error("a buff effect needs a buff", 0) end
    -- No row gives a trigger's shield a cap: it needs one of its own.
    if spec.buffs[g.a].shield == 1 and not ownCap(spec.buffs[g.a]) then
      error("a trigger's shield needs a cap of its own", 0)
    end
  elseif e == Defs.EFF_ZAP then
    g.a = refIndex(spec.counterIndex, g.a, "counter")
    g.b = refIndex(spec.abilityIndex, g.b, "ability")
    if g.a == 0 or g.b == 0 then error("a zap needs a counter and an ability", 0) end
  elseif e == Defs.EFF_LATER then
    g.a = refIndex(spec.abilityIndex, g.a, "ability")
    if g.a == 0 then error("a later firing needs an ability", 0) end
    if g.b < 1 or g.b > 100000 then error("a later firing needs a delay of 1 to 100000 ticks", 0) end
    if g.c < 1 or g.c > Defs.TRIGGER_POWER_MAX then error("a later firing needs a power", 0) end
  elseif e == Defs.EFF_SPEND then
    g.a = refIndex(spec.counterIndex, g.a, "counter")
    if g.a == 0 then error("a spend needs a counter", 0) end
  elseif e == Defs.EFF_READY then
    g.a = refIndex(spec.counterIndex, g.a, "counter")
    g.c = refIndex(spec.abilityIndex, g.c, "ability")
    if g.a == 0 or g.b < 1 or g.c == 0 then error("a ready effect needs a counter, a gain and an ability", 0) end
    if spec.abilities[g.c].passive == 1 then error("a ready effect needs a timed ability", 0) end
  elseif e == Defs.EFF_CUT then
    g.a = refIndex(spec.abilityIndex, g.a, "ability")
    if g.b < 1 or g.b > 100000 then error("a cut needs 1 to 100000 ticks", 0) end
    if g.a > 0 then
      if spec.abilities[g.a].passive == 1 then error("a cut needs a timed ability", 0) end
      g.c = refIndex(spec.counterIndex, g.c, "counter")
    end
  elseif e == Defs.EFF_HEAL then
    if g.a < 1 or g.a > Defs.BP then error("a heal needs 1 to 10000 bp", 0) end
  elseif e == Defs.EFF_CLEAVE then
    g.a = refIndex(spec.abilityIndex, g.a, "ability")
    if g.b < 1 or g.b > 140 then error("a cleave needs a radius of 1 to 140", 0) end
    g.b = g.b * SUB
    if g.c < 1 or g.c > Defs.TRIGGER_POWER_MAX then error("a cleave needs a power", 0) end
  elseif e == Defs.EFF_STATUS then
    g.a = refIndex(spec.statusIndex, g.a, "status")
    if g.a == 0 then error("a status effect needs a status", 0) end
    if spec.statuses[g.a].pool == 1 or spec.statuses[g.a].unique == 1 then
      error("a status effect puts no pool and no unique status", 0)
    end
    -- Put again by its own tick, a status would refresh its end forever
    -- (growStacks builds one up instead).
    if on == Defs.ON_DOT and g.status == g.a then error("a status's own tick does not put it again", 0) end
    -- The ability whose row gives the status its rank and tags (0: the
    -- causing row's).
    g.b = refIndex(spec.abilityIndex, g.b, "ability")
  elseif e == Defs.EFF_SPREAD then
    g.a = refIndex(spec.statusIndex, g.a, "status")
    if g.a == 0 then error("a spread needs a status", 0) end
    if spec.statuses[g.a].pool == 1 or spec.statuses[g.a].unique == 1 then
      error("a spread copies no pool and no unique status", 0)
    end
    if g.b < 1 or g.b > CHAIN_MAX then error("a spread reaches 1 to 16 enemies", 0) end
    if g.c < 1 or g.c > 140 then error("a spread needs a radius of 1 to 140", 0) end
    g.c = g.c * SUB
    if not death then error("only a death spreads a status", 0) end
  elseif e == Defs.EFF_LATER_AT then
    g.a = refIndex(spec.abilityIndex, g.a, "ability")
    if g.a == 0 then error("a later firing needs an ability", 0) end
    if g.b < 1 or g.b > 100000 then error("a later firing needs a delay of 1 to 100000 ticks", 0) end
    if g.c < 1 or g.c > Defs.TRIGGER_POWER_MAX then error("a later firing needs a power", 0) end
  elseif e == Defs.EFF_POOL then
    g.a = refIndex(spec.statusIndex, g.a, "status")
    if g.a == 0 or spec.statuses[g.a].pool == 0 then error("a pool effect needs a pool status", 0) end
    if g.b < 1 or g.b > Defs.TRIGGER_POWER_MAX then error("a pool effect needs a share", 0) end
    -- c 0 keeps the larger of what is left and the new amount, c 1 adds.
    if g.c > 1 then error("a pool effect keeps the larger or adds", 0) end
    -- A hit's amount, on a target the hit left standing.
    if on ~= Defs.ON_HIT and on ~= Defs.ON_CRIT then error("a pool fills from a hit or a crit", 0) end
  elseif e == Defs.EFF_REFLECT then
    if g.b < 1 or g.b > Defs.TRIGGER_POWER_MAX then error("a reflect needs a share", 0) end
    if on ~= Defs.ON_HIT_TAKEN and on ~= Defs.ON_BLOCK and on ~= Defs.ON_DODGE and on ~= Defs.ON_ALLY_HIT then
      error("only a hit taken, a block, a dodge or a hit on an ally reflects", 0)
    end
  elseif e == Defs.EFF_SHIELD then
    g.a = refIndex(spec.buffIndex, g.a, "buff")
    if g.a == 0 or spec.buffs[g.a].shield == 0 or not ownCap(spec.buffs[g.a]) then
      error("a shield effect needs a shield with a cap of its own", 0)
    end
    if g.b < 1 then error("a shield effect needs an amount", 0) end
  end
  -- A wave start aims at nobody, so no area centred on a target, and an
  -- expiry at the ally leaving: only an area centred on that ally fits it.
  -- A death aims at an enemy that is gone: only what works from where it
  -- fell fits it (a spread, a cleave, an area centred on it).
  if (on == Defs.ON_WAVE or on == Defs.ON_EXPIRE or death) and e == Defs.EFF_ZAP then
    error("a zap needs an enemy target", 0)
  end
  if (on == Defs.ON_WAVE or on == Defs.ON_EXPIRE) and e == Defs.EFF_CLEAVE then
    error("a cleave needs an enemy target", 0)
  end
  if (on == Defs.ON_WAVE or on == Defs.ON_EXPIRE or death) and (e == Defs.EFF_STATUS or e == Defs.EFF_LATER_AT) then
    error("this effect needs a live enemy target", 0)
  end
  if death and e == Defs.EFF_EXTRA and spec.abilities[g.a].origin ~= Defs.ORIGIN_TARGET
    and spec.abilities[g.a].act ~= Defs.ACT_SUMMON and spec.abilities[g.a].act ~= Defs.ACT_BUFF then
    error("a death fires only an area centred on the enemy, a summon or a buff", 0)
  end
  if on == Defs.ON_WAVE and e == Defs.EFF_EXTRA and spec.abilities[g.a].origin == Defs.ORIGIN_TARGET then
    error("a wave start has no target to aim at", 0)
  end
  if on == Defs.ON_EXPIRE and e == Defs.EFF_EXTRA and spec.abilities[g.a].origin ~= Defs.ORIGIN_TARGET then
    error("an expiry fires only an area centred on the ally", 0)
  end
  -- Quiet: fires no ability, so a death at the depth limit may still
  -- queue it.
  if g.ranged == 1 then spec.anyRanged = 1 end
  g.quiet = 0
  if e == Defs.EFF_BUFF or e == Defs.EFF_SPEND or e == Defs.EFF_READY or e == Defs.EFF_CUT
    or e == Defs.EFF_RESET or e == Defs.EFF_HEAL or e == Defs.EFF_SPREAD or e == Defs.EFF_SHIELD
    or (e == Defs.EFF_COUNTER and g.c == 0) then
    g.quiet = 1
  end
  return g
end

-- Appends the triggers of one owner to spec.triggers; returns their
-- indices.
local function compileTriggers(spec, list)
  local out, n = {}, listCount(list)
  for i = 1, n do
    local g = spec.triggerN + 1
    if g > World.TRIG_MAX then error("too many triggers", 0) end
    spec.triggerN = g
    spec.triggers[g] = compileTrigger(spec, list[i])
    out[i] = g
  end
  return out, n
end

-- Bitwise or of two tag masks.
local function orBits(a, b)
  local out, bit = 0, 1
  while bit <= Defs.BIT_TOP do
    if Int.hasBit(a, bit) or Int.hasBit(b, bit) then out = out + bit end
    bit = bit * 2
  end
  return out
end

local function abilityList(spec, list, what)
  local out, n = {}, listCount(list)
  for i = 1, n do
    local a = spec.abilityIndex[list[i]]
    if not a then error(what .. " names an unknown ability", 0) end
    out[i] = a
  end
  return out, n
end

local function compileWard(spec, t)
  local w = {
    id = t.id,
    kind = need(t, "kind", 1, 100000),
    hpBp = need(t, "hpBp", 1, 10000),
    radius = opt(t, "radius", 1, 50, 2) * SUB,
    life = opt(t, "life", 0, Defs.MAX_TICKS, 0),
    fixedLife = opt(t, "fixedLife", 0, 1, 0),
    elem = opt(t, "elem", 0, Defs.ELEMENTS, 0),
    redrop = opt(t, "redrop", 1, 100000, 20),
    trip = opt(t, "trip", 0, 140, 0) * SUB,
    tripLife = opt(t, "tripLife", 0, Defs.MAX_TICKS, 0),
    -- Its Armor, in bp of the tower's base Armor.
    armorBp = opt(t, "armorBp", 0, 100000, 0),
    -- 1: killed, it runs its expiry triggers while it still stands.
    burst = opt(t, "burst", 0, 1, 0),
    -- For a slot ward: 1 when a card that puts it in its slot sets the
    -- slot's rank to 1; with growWaves, the slot's rank then grows by 1
    -- every growWaves waves it holds the slot.
    rankReset = opt(t, "rankReset", 0, 1, 0),
    growWaves = opt(t, "growWaves", 0, 100, 0),
  }
  if (w.rankReset == 1 or w.growWaves > 0) and (w.elem == 0 or w.life > 0 or w.trip > 0) then
    error("a rank reset or growth needs a slot ward that stands until replaced", 0)
  end
  if w.growWaves > 0 and w.rankReset == 0 then error("a slot's growth starts from a rank reset", 0) end
  if w.growWaves > 0 then spec.anyGrow = 1 end
  if w.burst == 1 then spec.anyAllyDeath = 1 end
  w.abilities, w.abilityN = abilityList(spec, t.abilities, "a ward")
  if (w.trip > 0) ~= (w.tripLife > 0) then
    error("a mine needs both a trip radius and a life once tripped", 0)
  end
  if w.trip > 0 and w.abilityN == 0 then error("a mine needs an ability to hold", 0) end
  -- A mine trips only on an enemy its abilities could take: they share one
  -- area condition (every enemy for an unfiltered one or a strike), and it
  -- is the trip's.
  w.tripFilter, w.tripParam, w.tripNomark, w.tripHold = Defs.F_ANY, 0, 0, 0
  for i = 1, w.abilityN do
    local as = spec.abilities[w.abilities[i]]
    if w.trip > 0 and as.delay >= w.tripLife then
      error("a mine leaves before its fuse ends", 0)
    end
    if w.trip > 0 then
      if i == 1 then
        w.tripFilter, w.tripParam, w.tripNomark, w.tripHold = as.areaFilter, as.areaParam, as.areaNomark, as.areaHold
      elseif as.areaFilter ~= w.tripFilter or as.areaParam ~= w.tripParam or as.areaNomark ~= w.tripNomark
        or as.areaHold ~= w.tripHold then
        error("a mine's abilities share one filter", 0)
      end
    end
  end
  w.mods, w.modN = compileMods(spec, t.mods)
  noMaxHp(w.mods, w.modN)
  w.triggers, w.triggerN = compileTriggers(spec, t.triggers)
  if w.elem == 0 and (w.modN > 0 or w.triggerN > 0) then
    error("only a totem's modifiers and triggers count", 0)
  end
  -- Its tags, for life modifiers and card needs: given, those of its
  -- abilities, and the totem tag for a totem.
  local tags = opt(t, "tags", 0, Defs.BITS_MAX, 0)
  for i = 1, w.abilityN do tags = orBits(tags, spec.abilities[w.abilities[i]].tags) end
  if w.elem > 0 then tags = orBits(tags, Defs.TAG_TOTEM) end
  w.tags = tags
  -- Talents that add abilities to each drop (compileCards).
  w.cards, w.cardN = {}, 0
  return w
end

local function compilePet(spec, t)
  local p = {
    id = t.id,
    kind = need(t, "kind", 1, 100000),
    hp = need(t, "hp", 1, Defs.MAX_HP),
    radius = opt(t, "radius", 1, 50, 2) * SUB,
    speed = need(t, "speed", 1, 25600),
    reach = need(t, "reach", 1, 140) * SUB,
    life = opt(t, "life", 0, Defs.MAX_TICKS, 0),
    -- 1: killed, it runs its expiry triggers while it still stands.
    burst = opt(t, "burst", 0, 1, 0),
    -- With a leash, it takes only enemies within that many units of the
    -- tower (0: any), and with none walks back to the tower.
    leash = opt(t, "leash", 0, 140, 0) * SUB,
    -- 1: it keeps a live target until that dies or leaves the leash, and
    -- does not pick again every RETARGET_TICKS.
    stay = opt(t, "stay", 0, 1, 0),
    -- Its Armor's share of the tower's base Armor, before the pet Armor
    -- modifiers.
    armorBp = opt(t, "armorBp", 0, 100000, 0),
  }
  if p.burst == 1 then spec.anyAllyDeath = 1 end
  p.abilities, p.abilityN = abilityList(spec, t.abilities, "a pet")
  -- Its tags, for modifiers, card needs and the cards that add to pets:
  -- given, those of its abilities and the pet tag.
  local tags = orBits(opt(t, "tags", 0, Defs.BITS_MAX, 0), Defs.TAG_PET)
  for i = 1, p.abilityN do
    local as = spec.abilities[p.abilities[i]]
    if as.range > 0 and as.range < p.reach then error("a pet stops beyond its ability's range", 0) end
    tags = orBits(tags, as.tags)
  end
  p.tags = tags
  -- Its selector: up to three stages of a condition each (filter, param,
  -- nomark, hold), the first that any enemy passes winning; it takes the
  -- nearest of those. Without one, every enemy passes.
  local n = listCount(t.sel)
  if n > 3 then error("at most three selector stages", 0) end
  p.selFilter, p.selParam, p.selNomark, p.selHold = { Defs.F_ANY }, { 0 }, { 0 }, { 0 }
  for k = 1, n do
    local stage = t.sel[k]
    local filter = need(stage, "filter", Defs.F_ANY, Defs.FILTERS)
    local marked = filter == Defs.F_MARK or filter == Defs.F_NOMARK
    local param = opt(stage, "param", 0, marked and Defs.BIT_TOP or MAX_ID, 0)
    if filter == Defs.F_LACKS then
      if param == 0 then error("a lacks stage needs a status", 0) end
      param = statusIndex(spec, param)
    elseif marked then
      if param == 0 then error("a mark stage needs a mark", 0) end
      oneBit(param, "a mark stage's mark")
    end
    if (stage.score ~= nil and stage.score ~= Defs.S_NEAREST) or stage.buff ~= nil then
      error("a pet takes the nearest enemy and no buff skips its stages", 0)
    end
    p.selFilter[k] = filter
    p.selParam[k] = param
    p.selNomark[k] = oneBit(opt(stage, "nomark", 0, Defs.BIT_TOP, 0), "a stage's nomark")
    p.selHold[k] = opt(stage, "hold", 0, 1, 0)
  end
  if n == 0 then n = 1 end
  p.selN = n
  -- The cards whose abilities join it (compileCards).
  p.cards, p.cardN = {}, 0
  return p
end

local function compileCard(spec, t)
  local c = {
    id = t.id,
    kind = need(t, "kind", 1, Defs.CARD_KINDS),
    family = opt(t, "family", 0, Defs.FAMILIES, 0),
    family2 = opt(t, "family2", 0, Defs.FAMILIES, 0),
    needsFamily = opt(t, "needsFamily", 0, Defs.FAMILIES, 0),
    group = opt(t, "group", 0, Defs.GROUP_MAX, 0),
    rarity = opt(t, "rarity", 1, Defs.RARITIES, 1),
    icon = need(t, "icon", 1, MAX_CARD_ID),
    maxPicks = opt(t, "maxPicks", 1, 16, 1),
    starter = opt(t, "starter", 0, 1, 0),
    needs = oneBit(opt(t, "needs", 0, Defs.BIT_TOP, 0), "a card's need"),
    needsCard = refIndex(spec.cardIndex, opt(t, "needsCard", 0, MAX_CARD_ID, 0), "card"),
    ward = refIndex(spec.wardIndex, opt(t, "ward", 0, MAX_ID, 0), "ward"),
    elem = 0,
    kit = opt(t, "kit", 0, 1, 0),
    maxRank = opt(t, "maxRank", 1, Defs.MAX_RANK, Defs.MAX_RANK),
    chanceOf = refIndex(spec.cardIndex, opt(t, "chanceOf", 0, MAX_CARD_ID, 0), "card"),
    chanceBp = opt(t, "chanceBp", 0, 10000, 0),
    onWard = refIndex(spec.wardIndex, opt(t, "onWard", 0, MAX_ID, 0), "ward"),
    -- A tag bit: its abilities join the pets whose tags carry it.
    onPets = oneBit(opt(t, "onPets", 0, Defs.BIT_TOP, 0), "a card's pet tag"),
    -- A slot (an element code): the card is owned only while the ward that
    -- held that slot when it was picked still holds it.
    bound = opt(t, "bound", 0, Defs.ELEMENTS, 0),
    -- The tree node that opens the card for the draft (an id until
    -- compileTree), and the node a hidden card stands for.
    gate = opt(t, "node", 0, Defs.NODE_MAX, 0),
    treeNode = 0, keepNode = 0, hidden = 0, noRanks = 0,
    boosts = {}, boostN = 0,
  }
  c.abilities, c.abilityN = abilityList(spec, t.abilities, "a card")
  c.mods, c.modN = compileMods(spec, t.mods)
  c.triggers, c.triggerN = compileTriggers(spec, t.triggers)
  local spell = c.kind == Defs.CARD_SPELL
  if spell and (c.abilityN > 0) == (c.ward > 0) then error("a spell card adds abilities or a totem", 0) end
  if c.kit == 1 and (not spell or c.starter == 1 or c.triggerN > 0) then
    error("a kit card is a spell card of the tower's own abilities", 0)
  end
  if (c.chanceOf > 0) ~= (c.chanceBp > 0) then error("a chance boost needs a card and a value", 0) end
  if c.onWard > 0 and (c.kind ~= Defs.CARD_TALENT or c.abilityN == 0) then
    error("a talent adds abilities to a ward", 0)
  end
  if c.onPets > 0 and (c.kind ~= Defs.CARD_TALENT or c.abilityN == 0 or c.onWard > 0) then
    error("a talent adds abilities to pets", 0)
  end
  -- What a bound card adds leaves with its slot's ward: rows on that
  -- ward or on its pets, never on the tower.
  if c.bound > 0 then
    if spell or c.kit == 1 or c.starter == 1 or c.group > 0 then
      error("a bound card is a talent or a stat card of the draft", 0)
    end
    if c.abilityN > 0 and c.onPets == 0 and (c.onWard == 0 or spec.wards[c.onWard].elem ~= c.bound) then
      error("a bound card's abilities join its slot's ward or pets", 0)
    end
    spec.anyBound = 1
  end
  if c.ward > 0 then
    if not spell then error("only a spell card adds a totem", 0) end
    c.elem = spec.wards[c.ward].elem
    if c.elem == 0 then error("a card's totem needs an element", 0) end
  end
  if spell and c.maxPicks > 1 then error("a spell card is picked once", 0) end
  if c.kind == Defs.CARD_STAT and (c.abilityN > 0 or c.triggerN > 0) then error("a stat card adds modifiers only", 0) end
  -- A talent's own abilities join the tower: passive ones, or timed ones
  -- (a buff or a summon on its own cooldown). A talent picked once, a
  -- tree node among them, may own a timed row of any act but Place. Those
  -- a talent adds to a ward act on that ward.
  if not spell and c.onWard == 0 and c.onPets == 0 then
    local once = c.kind == Defs.CARD_TALENT and c.maxPicks == 1
    for i = 1, c.abilityN do
      local as = spec.abilities[c.abilities[i]]
      if once then
        if as.act == Defs.ACT_PLACE then error("a talent owns no placeable", 0) end
      elseif as.passive == 0 and as.act ~= Defs.ACT_BUFF and as.act ~= Defs.ACT_SUMMON then
        error("a talent's abilities are passive or timed", 0)
      end
    end
  end
  if c.starter == 1 and not spell then error("only a spell card starts a run", 0) end
  -- The starter draft and the kit come before any node or family could
  -- count.
  if (c.gate > 0 or c.needsFamily > 0) and (c.starter == 1 or c.kit == 1) then
    error("a starter or kit card is never gated", 0)
  end
  if c.family2 > 0 and (c.family == 0 or c.family2 == c.family) then
    error("a second family needs a first one and differs from it", 0)
  end
  -- A grouped card takes a place of its group instead of a spell slot,
  -- and is never replaced.
  if c.group > 0 then
    if c.group > spec.tower.groupN then error("a card names an unknown group", 0) end
    if not (spell or (c.kind == Defs.CARD_TALENT and c.maxPicks == 1)) then
      error("a grouped card is a spell or a talent picked once", 0)
    end
    if c.kit == 1 or c.starter == 1 or c.ward > 0 then error("a grouped card is no kit, starter or slot card", 0) end
  end
  -- Tags, for the draft's needs: given, or those of what the card adds.
  if t.tags ~= nil then
    c.tags = need(t, "tags", 0, Defs.BITS_MAX)
  else
    local tags = 0
    for i = 1, c.abilityN do tags = orBits(tags, spec.abilities[c.abilities[i]].tags) end
    if c.ward > 0 then tags = orBits(tags, spec.wards[c.ward].tags) end
    c.tags = tags
  end
  return c
end

-- Compiles the cards (the content's, then those of the tree) and checks
-- that each ability and totem has one owner.
local function compileCards(spec, list)
  local tower = spec.tower
  -- Ward and pet abilities belong to their allies.
  local owned = {}
  for w = 1, spec.wardN do
    for k = 1, spec.wards[w].abilityN do owned[spec.wards[w].abilities[k]] = true end
  end
  for p = 1, spec.petN do
    for k = 1, spec.pets[p].abilityN do owned[spec.pets[p].abilities[k]] = true end
  end
  local function own(a)
    if owned[a] then error("two owners for one ability", 0) end
    owned[a] = true
  end
  for i = 1, tower.abilityN do own(tower.abilities[i]) end
  if tower.placeable > 0 then own(tower.placeable) end
  if tower.ultimate > 0 then own(tower.ultimate) end
  for i = 1, spec.nodeN do
    if spec.nodes[i].ultimate > 0 then own(spec.nodes[i].ultimate) end
  end
  local tags = 0
  for i = 1, tower.abilityN do tags = orBits(tags, spec.abilities[tower.abilities[i]].tags) end
  if tower.placeable > 0 and spec.placeGated == 0 then tags = orBits(tags, spec.abilities[tower.placeable].tags) end
  if tower.ultimate > 0 then tags = orBits(tags, spec.abilities[tower.ultimate].tags) end
  spec.wardCard = {}
  for w = 1, spec.wardN do spec.wardCard[w] = 0 end
  for i = 1, tower.totemN do spec.wardCard[tower.totems[i]] = -1 end
  spec.cards = {}
  local starters, most = 0, 0
  local rows = tower.abilityN
  if tower.placeable > 0 then rows = rows + 1 end
  -- One ultimate per run.
  if tower.ultimate > 0 or spec.ultimateN > 0 then rows = rows + 1 end
  local kit = {}
  for i = 1, tower.abilityN do kit[tower.abilities[i]] = true end
  for i = 1, spec.cardN do
    local c = compileCard(spec, list[i])
    if c.needsCard == i or c.chanceOf == i then error("a card names itself", 0) end
    if c.kit == 1 then
      -- The kit's abilities belong to the tower; the card only ranks them.
      for k = 1, c.abilityN do
        if not kit[c.abilities[k]] then error("a kit card ranks the tower's abilities", 0) end
      end
    else
      for k = 1, c.abilityN do own(c.abilities[k]) end
      -- Abilities a talent adds to a ward or to pets take ally rows.
      if c.onWard == 0 and c.onPets == 0 then rows = rows + c.abilityN end
    end
    if c.onWard > 0 then
      local w = spec.wards[c.onWard]
      w.cardN = w.cardN + 1
      w.cards[w.cardN] = i
    end
    if c.ward > 0 then
      local owner = spec.wardCard[c.ward]
      -- A kit card takes a starting totem, which no other card may name.
      if c.kit == 1 and owner == 0 then error("a kit card's totem is a starting totem", 0) end
      if owner > 0 or (owner < 0 and c.kit == 0) then error("two owners for one totem", 0) end
      spec.wardCard[c.ward] = i
    end
    starters = starters + c.starter
    spec.cards[i] = c
  end
  -- A starting totem's tags count for good, but those of one a kit card
  -- names count through that card, only while its ward holds the slot.
  for i = 1, tower.totemN do
    if spec.wardCard[tower.totems[i]] < 0 then
      local w = spec.wards[tower.totems[i]]
      for k = 1, w.abilityN do tags = orBits(tags, spec.abilities[w.abilities[k]].tags) end
    end
  end
  -- The ultimate tag counts only through the run's ultimate, which the
  -- draft reads from the run: the kit can hold an ability that only an
  -- ultimate fires.
  if Int.hasBit(tags, Defs.TAG_ULT) then tags = tags - Defs.TAG_ULT end
  tower.tags = tags
  for w = 1, spec.wardN do
    if spec.wardCard[w] < 0 then spec.wardCard[w] = 0 end
  end
  -- Cards that add to another card's trigger chance.
  for i = 1, spec.cardN do
    local x = spec.cards[i].chanceOf
    if x > 0 then
      local target = spec.cards[x]
      if target.triggerN == 0 then error("a chance boost needs a card with triggers", 0) end
      target.boostN = target.boostN + 1
      target.boosts[target.boostN] = i
    end
  end
  if starters > World.OFFER_MAX then error("more starters than an offer holds", 0) end
  -- Rows the tower may need at once; allies share the rest.
  if 2 * rows > World.ABL_MAX then error("too many tower abilities", 0) end
  spec.towerRows = rows
  -- Exclusions go both ways.
  local excl = {}
  for i = 1, spec.cardN do excl[i] = {} end
  for i = 1, spec.cardN do
    local ex = list[i].excludes
    for k = 1, listCount(ex) do
      local x = refIndex(spec.cardIndex, need(ex, k, 1, MAX_CARD_ID), "card")
      if x == i then error("a card excludes itself", 0) end
      excl[i][x] = true
      excl[x][i] = true
    end
  end
  for i = 1, spec.cardN do
    local out, n = {}, 0
    for x = 1, spec.cardN do
      if excl[i][x] then
        n = n + 1
        out[n] = x
      end
    end
    spec.cards[i].excludes, spec.cards[i].excludeN = out, n
  end
  for r = 1, Defs.RARITIES do
    if spec.rarityWeight[r] > most then most = spec.rarityWeight[r] end
  end
  -- Every card and its rank card at the top weight stay in one draw.
  if 2 * spec.cardN * most * spec.familyWeight > Rng.MAX_BELOW then error("card weights too large", 0) end
end

-- A ward's pets: every pet spec that its own Summon abilities, or those
-- of the talents that add to it, name, in spec order, distinct. They leave
-- with it when a card replaces it in its slot. A slot ward that stays
-- until replaced (an element and no life) never taunts: enemies would
-- attack a ward that holds a slot for good.
local function slotWards(spec)
  for w = 1, spec.wardN do
    local ws = spec.wards[w]
    local summons = {}
    local function scan(list, n)
      for i = 1, n do
        local as = spec.abilities[list[i]]
        if as.act == Defs.ACT_SUMMON then summons[as.pet] = true end
        if ws.elem > 0 and ws.life == 0 and as.tauntTicks > 0 then error("a slot ward never taunts", 0) end
      end
    end
    scan(ws.abilities, ws.abilityN)
    for i = 1, ws.cardN do
      local card = spec.cards[ws.cards[i]]
      scan(card.abilities, card.abilityN)
    end
    ws.pets, ws.petN = {}, 0
    for p = 1, spec.petN do
      if summons[p] then
        ws.petN = ws.petN + 1
        ws.pets[ws.petN] = p
      end
    end
  end
end

-- The cards that add abilities to pets, listed on each pet spec in card
-- order: those whose pet tag the pet's tags carry. Such a card reaches a
-- pet, from whose reach its abilities can act; a bound card reaches only
-- pets of its slot's wards, which leave with the ward that held it. A
-- bound card's slot has a ward, and a card gated on a bound card is bound
-- to that slot too, so it leaves with the card it needs. The cards of a
-- slot ward that grows have no Rank cards.
local function bindCards(spec)
  local function slotPet(e, p)
    for w = 1, spec.wardN do
      local ws = spec.wards[w]
      if ws.elem == e then
        for i = 1, ws.petN do
          if ws.pets[i] == p then return true end
        end
      end
    end
    return false
  end
  for c = 1, spec.cardN do
    local card = spec.cards[c]
    if card.onPets > 0 then
      local reached = false
      for p = 1, spec.petN do
        local ps = spec.pets[p]
        if Int.hasBit(ps.tags, card.onPets) then
          reached = true
          for k = 1, card.abilityN do
            local as = spec.abilities[card.abilities[k]]
            if as.range > 0 and as.range < ps.reach then error("a pet stops beyond its ability's range", 0) end
          end
          if card.bound > 0 and not slotPet(card.bound, p) then error("a bound card's pets are its slot's", 0) end
          ps.cardN = ps.cardN + 1
          ps.cards[ps.cardN] = c
        end
      end
      if not reached then error("a card's pet tag no pet carries", 0) end
    end
    if card.bound > 0 then
      local held = false
      for w = 1, spec.wardN do
        if spec.wards[w].elem == card.bound then held = true end
      end
      if not held then error("a bound card's slot has no ward", 0) end
    end
    local gating = card.needsCard
    if gating > 0 and spec.cards[gating].bound > 0 and card.bound ~= spec.cards[gating].bound then
      error("a card gated on a bound card is bound to its slot", 0)
    end
    if card.ward > 0 and spec.wards[card.ward].growWaves > 0 then card.noRanks = 1 end
  end
end

-- The class tree and the Keep. A node the run owns acts as a talent card
-- picked once (a Keep node: once per rank), so its modifiers, triggers and
-- abilities join the run; these hidden cards follow the content's own and
-- are never offered. A tree node may also unlock an ultimate or the
-- tower's placeable, and open cards for the draft (a card's node). Returns
-- the card list compileCards reads.
local function compileTree(spec, content)
  local list = {}
  for i = 1, spec.cardN do list[i] = content.cards[i] end
  local n = spec.cardN
  local function hidden(t, maxPicks)
    n = n + 1
    if n > World.CARD_MAX then error("too many cards", 0) end
    list[n] = {
      id = -n, kind = Defs.CARD_TALENT, icon = need(t, "icon", 1, MAX_CARD_ID), maxPicks = maxPicks,
      abilities = t.abilities, mods = t.mods, triggers = t.triggers, onWard = t.onWard, onPets = t.onPets, tags = 0,
    }
    spec.cardIndex[-n] = n
    return n
  end
  local function bitOf(id)
    local bit = 1
    for _ = 2, id do bit = bit * 2 end
    return bit
  end
  spec.nodeN = listCount(content.tree)
  spec.nodes, spec.nodeIndex = {}, {}
  spec.ultimateN, spec.placeGated = 0, 0
  for i = 1, spec.nodeN do
    local t = content.tree[i]
    local id = need(t, "id", 1, Defs.NODE_MAX)
    if spec.nodeIndex[id] then error("duplicate node id", 0) end
    local node = {
      id = id,
      bit = bitOf(id),
      branch = opt(t, "branch", 0, Defs.FAMILIES, 0),
      cost = need(t, "cost", 1, 100),
      ultimate = refIndex(spec.abilityIndex, opt(t, "ultimate", 0, MAX_ID, 0), "ability"),
      placeable = opt(t, "placeable", 0, 1, 0),
      after = {}, afterN = listCount(t.after),
    }
    -- Bought after any one of these, all earlier in the tree.
    for k = 1, node.afterN do
      local j = spec.nodeIndex[need(t.after, k, 1, Defs.NODE_MAX)]
      if not j then error("a node comes after an earlier node", 0) end
      node.after[k] = j
    end
    if node.ultimate > 0 then
      spec.abilities[node.ultimate].manual = 1
      spec.ultimateN = spec.ultimateN + 1
    end
    if node.placeable == 1 then
      if spec.tower.placeable == 0 then error("a node unlocks the tower's placeable", 0) end
      spec.placeGated = 1
    end
    node.card = hidden(t, 1)
    spec.nodeIndex[id] = i
    spec.nodes[i] = node
  end
  if spec.ultimateN > 0 and spec.tower.ultimate > 0 then error("the ultimates come from the tree", 0) end
  spec.keepN = listCount(content.keep)
  spec.keep = {}
  -- Whether a Keep node gives draft uses (refresh or banish per rank).
  spec.anyDraftUse = 0
  for i = 1, spec.keepN do
    local t = content.keep[i]
    local k = {
      id = need(t, "id", 1, Defs.NODE_MAX),
      ranks = need(t, "ranks", 1, 10),
      cost = need(t, "cost", 1, 100),
      refresh = opt(t, "refresh", 0, 10, 0),
      banish = opt(t, "banish", 0, 10, 0),
    }
    if k.refresh > 0 or k.banish > 0 then spec.anyDraftUse = 1 end
    for j = 1, i - 1 do
      if spec.keep[j].id == k.id then error("duplicate node id", 0) end
    end
    if listCount(t.abilities) > 0 or listCount(t.triggers) > 0 then error("a Keep node adds modifiers only", 0) end
    k.card = hidden(t, k.ranks)
    spec.keep[i] = k
  end
  spec.cardN = n
  return list
end

-- Who holds each ability's rows: for each ability, the list of its
-- holders (n of them), each coded index * HOLDER + kind: kind 1 the tower
-- (its kit, placeable and ultimates, and the cards that add to it; index
-- 0), 2 a ward (with the talents that add to it) and 3 a pet, with the
-- ward or pet index. An empty list for an ability nothing holds.
local HOLDER = 4

local function abilityHolders(spec)
  local holders = {}
  for a = 1, spec.abilityN do holders[a] = { n = 0 } end
  local function hold(a, kind, idx)
    local list, code = holders[a], idx * HOLDER + kind
    for i = 1, list.n do
      if list[i] == code then return end
    end
    list.n = list.n + 1
    list[list.n] = code
  end
  local tower = spec.tower
  for i = 1, tower.abilityN do hold(tower.abilities[i], 1, 0) end
  if tower.placeable > 0 then hold(tower.placeable, 1, 0) end
  if tower.ultimate > 0 then hold(tower.ultimate, 1, 0) end
  for i = 1, spec.nodeN do
    if spec.nodes[i].ultimate > 0 then hold(spec.nodes[i].ultimate, 1, 0) end
  end
  for c = 1, spec.cardN do
    local card = spec.cards[c]
    if card.kit == 0 then
      for k = 1, card.abilityN do
        if card.onWard > 0 then
          hold(card.abilities[k], 2, card.onWard)
        elseif card.onPets > 0 then
          for p = 1, spec.petN do
            if Int.hasBit(spec.pets[p].tags, card.onPets) then hold(card.abilities[k], 3, p) end
          end
        else
          hold(card.abilities[k], 1, 0)
        end
      end
    end
  end
  for w = 1, spec.wardN do
    local ward = spec.wards[w]
    for k = 1, ward.abilityN do hold(ward.abilities[k], 2, w) end
  end
  for p = 1, spec.petN do
    local pet = spec.pets[p]
    for k = 1, pet.abilityN do hold(pet.abilities[k], 3, p) end
  end
  return holders
end

local function holds(list, code)
  for i = 1, list.n do
    if list[i] == code then return true end
  end
  return false
end

-- Whether every holder of an ability (list) is the tower or a slot ward,
-- and there is one.
local function towerSide(spec, list)
  local ok = list.n > 0
  for i = 1, list.n do
    local kind, idx = Int.floorMod(list[i], HOLDER), Int.floorDiv(list[i], HOLDER)
    if not (kind == 1 or (kind == 2 and spec.wards[idx].elem > 0)) then ok = false end
  end
  return ok
end

-- Every shield holds something once applied: the fill share of the
-- smallest cap it can get (rank 1, no shield modifier) is at least 1. A
-- shield applied by a Buff act takes its cap from the act's power unless
-- it has its own power, and then the act has none.
local function checkShields(spec)
  local hp, unit, bp = spec.tower.hp, spec.unit, Int.bp
  for i = 1, spec.buffN do
    local b = spec.buffs[i]
    if b.shield == 1 and ownCap(b) and bp(bp(hp, b.shieldBp) + bp(unit, b.shieldPower), b.shieldFill) == 0 then
      error("a shield's fill share of its cap is nothing", 0)
    end
  end
  for i = 1, spec.abilityN do
    local as = spec.abilities[i]
    local b = as.act == Defs.ACT_BUFF and spec.buffs[as.buff]
    if b and b.shield == 1 then
      if b.shieldPower > 0 and as.power > 0 then
        error("a shield with its own power takes none from the act", 0)
      elseif not ownCap(b) then
        if as.power == 0 then error("a shield needs a base share, its own power or the act's", 0) end
        if bp(bp(unit, as.power), b.shieldFill) == 0 then error("a shield's fill share of its cap is nothing", 0) end
      end
    end
  end
end

-- The row pipeline's checks, once every holder and manual flag is known:
-- a priority and the action lane only on abilities that the tower or its
-- slot wards alone hold; no gate, cost or fallback on a manual ability; a
-- fallback is a non-manual ability with no fallback of its own, fired
-- without a target, for a timed row, and every holder of the row holds it
-- too. A lane member's busy time defaults to the tower's gcd. A drop is
-- timed and held by the tower or its slot wards alone: its lead runs
-- along a ray from the tower.
local function checkRows(spec)
  local holders = abilityHolders(spec)
  spec.anyPrio = 0
  spec.anyStandIn = 0
  spec.anyLane = 0
  local gcd = spec.tower.gcd
  for a = 1, spec.abilityN do
    local as, list = spec.abilities[a], holders[a]
    if as.prio ~= Defs.PRIO_NORMAL then
      spec.anyPrio = 1
      if not towerSide(spec, list) then error("only the tower's and its slot wards' abilities take a priority", 0) end
    end
    if as.lane == 1 then
      spec.anyLane = 1
      if as.manual == 1 then error("a lane member is timed", 0) end
      if not towerSide(spec, list) then error("only the tower's and its slot wards' abilities join the lane", 0) end
      if as.busy == 0 then as.busy = gcd end
      if as.busy == 0 then error("a lane member needs a busy time or a gcd", 0) end
    end
    if as.act == Defs.ACT_DROP then
      if as.manual == 1 then error("a drop is never manual", 0) end
      if not towerSide(spec, list) then error("only the tower and its slot wards drop wards", 0) end
    end
    if as.manual == 1 and (as.gated == 1 or as.areaCrowd == 1 or as.orElse > 0) then
      error("a manual ability has no gate and no fallback", 0)
    end
    if as.manual == 1 and as.ctr > 0 then error("a manual ability has no cost", 0) end
    local e = as.orElse
    if e > 0 then
      local fb = spec.abilities[e]
      if as.passive == 1 then error("only a timed ability has a fallback", 0) end
      if fb.manual == 1 or fb.orElse > 0 then
        error("a fallback is not manual and has no fallback of its own", 0)
      end
      if fb.origin == Defs.ORIGIN_TARGET then error("a fallback has no target to aim at", 0) end
      local ok = list.n > 0
      for i = 1, list.n do
        if not holds(holders[e], list[i]) then ok = false end
      end
      if not ok then error("a fallback belongs to the ability's own owner", 0) end
      if fb.passive == 0 then spec.anyStandIn = 1 end
    end
  end
  if gcd > 0 and spec.anyLane == 0 then error("a gcd needs a lane member", 0) end
  -- An inner bound read from another ability: one with a radius, inside
  -- this area's.
  for a = 1, spec.abilityN do
    local as = spec.abilities[a]
    if as.minRangeOf > 0 then
      local of = spec.abilities[as.minRangeOf]
      if of.radius < 1 then error("an inner bound names an ability with a radius", 0) end
      if of.radius >= as.radius then error("an area's minRange leaves it no room", 0) end
    end
  end
  spec.anyWaveBp = 0
  for c = 1, spec.counterN do
    if spec.counters[c].waveBp < Defs.BP then spec.anyWaveBp = 1 end
  end
end

-- The run's ultimate ability from its header: the chosen node's, else the
-- tower's own; 0 for none.
function Sim.ultimateOf(spec, h)
  if h.ult > 0 then
    local i = spec.nodeIndex[h.ult]
    if i then return spec.nodes[i].ultimate end
    return 0
  end
  return spec.tower.ultimate
end

-- Whether header h owns node i.
function Sim.ownsNode(spec, h, i)
  return Int.hasBit(h.nodes, spec.nodes[i].bit)
end

-- Whether a run of header h has the tower's placeable: always, unless a
-- tree node unlocks it, then only with such a node.
function Sim.ownsPlaceable(spec, h)
  if spec.tower.placeable == 0 then return false end
  if spec.placeGated == 0 then return true end
  for i = 1, spec.nodeN do
    if spec.nodes[i].placeable == 1 and Sim.ownsNode(spec, h, i) then return true end
  end
  return false
end

-- The Refresh and Banish uses a run with header h starts with: per kind,
-- the sum over Keep nodes of the node's rank times its uses per rank. h
-- is a header Sim.checkLoadout accepts.
function Sim.draftUses(spec, h)
  local refresh, banish = 0, 0
  for i = 1, spec.keepN do
    local k, r = spec.keep[i], h.keep[i]
    refresh = refresh + r * k.refresh
    banish = banish + r * k.banish
  end
  return refresh, banish
end

-- Why a header's tree and Keep do not fit the content, or nil: only nodes
-- the content has, each after one of its earlier nodes, costing at most
-- rules.pointsPerLevel points per keystone level (when set); Keep ranks
-- within their maximum; an ultimate from an owned node.
function Sim.checkLoadout(spec, h)
  if not Int.isInt(h.nodes) or h.nodes < 0 or h.nodes >= 1073741824 then return "header nodes out of range" end
  local known, cost = 0, 0
  for i = 1, spec.nodeN do
    local node = spec.nodes[i]
    if Sim.ownsNode(spec, h, i) then
      known = known + node.bit
      cost = cost + node.cost
      if node.afterN > 0 then
        local ok = false
        for k = 1, node.afterN do
          if Sim.ownsNode(spec, h, node.after[k]) then ok = true end
        end
        if not ok then return "header node bought out of order" end
      end
    end
  end
  if known ~= h.nodes then return "header names an unknown node" end
  if spec.pointsPerLevel > 0 and cost > spec.pointsPerLevel * h.keystone then return "header nodes cost too much" end
  if type(h.keep) ~= "table" then return "header keep out of range" end
  for i = 1, spec.keepN do
    local r = h.keep[i]
    if not Int.isInt(r) or r < 0 or r > spec.keep[i].ranks then return "header keep out of range" end
  end
  if not Int.isInt(h.ult) or h.ult < 0 then return "header ultimate out of range" end
  if h.ult > 0 then
    local i = spec.nodeIndex[h.ult]
    if not i or spec.nodes[i].ultimate == 0 or not Sim.ownsNode(spec, h, i) then
      return "header ultimate out of range"
    end
  end
  return nil
end

-- Converts content into a read-only spec.
function Sim.compile(content)
  local spec = { hash = Sim.contentHash(content) }
  -- Whether any modifier changes a trigger's chance, and any trigger
  -- listens to a death: without them, neither costs anything.
  spec.anyChance = 0
  spec.anyDeath = 0
  -- Statuses and damage modifiers: each scan or column runs only in
  -- content that uses it, so the others pay nothing.
  spec.anyStacks, spec.anyTaken, spec.anyArmorDown, spec.anyWeaken, spec.anyCastSlow = 0, 0, 0, 0, 0
  spec.anyKeep, spec.anyPen, spec.anyCap, spec.anyMarkMod, spec.markModN = 0, 0, 0, 0, 0
  -- The tower's defence: shields, stacking buffs, damage taken, block and
  -- dodge, ranged hit-taken triggers, health costs and leech.
  spec.anyShield, spec.anyBuffStacks, spec.anyTowerTaken, spec.anyAvoid = 0, 0, 0, 0
  spec.anyMitigation = 0
  spec.anyRanged, spec.anyLeech = 0, 0, 0
  -- Enemies that cast on their approach (castFrom), that spawn others
  -- where they die (deathEnemy) and that die with their first attack
  -- (fuse).
  spec.anyCastFrom, spec.anyDeathSpawn, spec.anyFuse = 0, 0, 0
  -- Control: attack slows, breakable stuns and freezes (with the saved
  -- columns they need), and marks keep buffs grant.
  spec.anyCtl, spec.anyAtkSlow, spec.anyBreak, spec.anyBuffMarks = 0, 0, 0, 0
  -- Allies: hits on them, deaths that burst or spare them, pet speed and
  -- health modifiers, slots that grow (with the saved column they need)
  -- and cards bound to a slot.
  spec.anyAllyHit, spec.anyAllyDeath, spec.anyPetMods, spec.anyGrow, spec.anyBound = 0, 0, 0, 0, 0
  -- The chance modifiers' tags, checked against the triggers at the end,
  -- and the cap modifiers that raise a cap, checked against the abilities.
  spec.chanceTags, spec.chanceTagN = {}, 0
  spec.capMods, spec.capModN = {}, 0
  -- The pet modifiers, checked against the pets they reach.
  spec.petMods, spec.petModN = {}, 0
  local rules = content.rules
  spec.armorK = need(rules, "armorK", 1, 100000)
  spec.spawnDist = need(rules, "spawnRadius", 1, 140) * SUB
  spec.unit = need(content, "unit", 1, 100000)
  spec.offers = opt(rules, "offers", 1, World.OFFER_MAX, 3)
  spec.skipHealBp = opt(rules, "skipHealBp", 0, 10000, 300)
  spec.familyWeight = opt(rules, "familyWeight", 1, 10, 3)
  -- Enemy health and damage per keystone level above 1, compounding.
  spec.keystoneBp = opt(rules, "keystoneBp", 0, 10000, 1000)
  -- Each level above keystoneHighFrom adds keystoneHighBp in place of
  -- keystoneBp (keystoneHighFrom 0: every level adds keystoneBp).
  spec.keystoneHighFrom = opt(rules, "keystoneHighFrom", 0, Defs.KEYSTONE_MAX, 0)
  spec.keystoneHighBp = opt(rules, "keystoneHighBp", 0, 10000, 0)
  -- The step into a keystone level in bp, in place of the rule above where
  -- the table names the level: a level whose affixes are its pressure takes 0.
  spec.keystoneSteps = {}
  local steps = rules.keystoneSteps
  if steps ~= nil then
    if type(steps) ~= "table" then error("content field keystoneSteps out of range", 0) end
    local levels, levelN = Int.sortedKeys(steps)
    for i = 1, levelN do
      local level = levels[i]
      if not Int.isInt(level) or level < 2 or level > Defs.KEYSTONE_MAX then
        error("keystoneSteps level out of range", 0)
      end
      spec.keystoneSteps[level] = need(steps, level, 0, 10000)
    end
  end
  -- The share of a level's enemy scale that the level keeps, in bp, for the
  -- levels the table names. No other level reads it.
  spec.keystoneEase = {}
  local ease = rules.keystoneEase
  if ease ~= nil then
    if type(ease) ~= "table" then error("content field keystoneEase out of range", 0) end
    local levels, levelN = Int.sortedKeys(ease)
    for i = 1, levelN do
      local level = levels[i]
      if not Int.isInt(level) or level < 1 or level > Defs.KEYSTONE_MAX then
        error("keystoneEase level out of range", 0)
      end
      spec.keystoneEase[level] = need(ease, level, 1, 10000)
    end
  end
  -- Affixes: rows active from a keystone level up. At most one row per
  -- (kind, who), so two rows of one kind never multiply.
  spec.anyBolster = 0
  spec.affixN = listCount(rules.affixes)
  if spec.affixN > Defs.AFFIX_MAX then error("too many affixes", 0) end
  spec.affixes = {}
  local affixSeen = {}
  for i = 1, spec.affixN do
    local row = rules.affixes[i]
    local a = { id = need(row, "id", 1, Defs.AFFIX_MAX), kind = need(row, "kind", 1, Defs.AFFIX_RAGE), from = need(row, "from", 1, Defs.KEYSTONE_MAX) }
    if affixSeen["id" .. a.id] then error("duplicate affix id", 0) end
    affixSeen["id" .. a.id] = true
    if a.kind == Defs.AFFIX_SCALE then
      a.who = need(row, "who", Defs.AFFIX_REGULAR, Defs.AFFIX_BOSSES)
      a.hpBp = need(row, "hpBp", 0, 10000)
      a.dmgBp = need(row, "dmgBp", 0, 10000)
    end
    if a.kind == Defs.AFFIX_WOUND then
      -- Healing the tower gets stepBp less per stack; the stacks together
      -- never cut below nothing, so healing stays within 0..100%.
      a.stepBp = need(row, "stepBp", 1, 10000)
      a.stacks = need(row, "stacks", 1, 15)
      a.ticks = need(row, "ticks", 1, 1200)
      if a.stepBp * a.stacks > Defs.BP then error("wound cuts more than all healing", 0) end
    end
    if a.kind == Defs.AFFIX_BOLSTER then
      -- A regular enemy's death gives each regular enemy within radius one
      -- stack of bp more health and melee damage, up to stacks.
      a.bp = need(row, "bp", 1, 2000)
      a.stacks = need(row, "stacks", 1, 10)
      a.radius = need(row, "radius", 1, 140) * SUB
      spec.anyBolster = 1
    end
    if a.kind == Defs.AFFIX_RAGE then
      -- A regular or elite enemy at or under the low mark (rules.lowHpBp)
      -- hits and bolts bp harder; end bosses are spared.
      a.bp = need(row, "bp", 1, 10000)
    end
    local key = a.kind * 10 + (a.who or 0)
    if affixSeen[key] then error("two affixes of one kind and target", 0) end
    affixSeen[key] = true
    spec.affixes[i] = a
  end
  -- The draft (after that wave; 0: none) whose first offer is Rare or
  -- better when the pool has one.
  spec.rareDraft = opt(rules, "rareDraft", 0, 1000, 0)
  -- Tree points a run may spend per keystone level (0: no cap).
  spec.pointsPerLevel = opt(rules, "pointsPerLevel", 0, 100, 0)
  -- The health share (bp) at or below which an enemy carries the low
  -- mark, and the share (bp) of a blocked hit that lands.
  spec.lowHpBp = opt(rules, "lowHpBp", 0, 10000, 2000)
  spec.blockBp = opt(rules, "blockBp", 0, 10000, 5000)
  -- Run threats: how many the run's seed draws one of (0: none). A wave
  -- group may then list its count under each threat (counts).
  spec.threatN = opt(rules, "threats", 0, World.THREAT_MAX, 0)
  -- Family pairs: how many the run's seed draws one of (0: none). A wave's
  -- alternative may then list the pair it belongs to (pair), and a group
  -- its kind under each pair (enemies).
  spec.pairN = opt(rules, "pairs", 0, World.PAIR_MAX, 0)
  spec.rarityWeight = {}
  local weights = rules.rarityWeights or RARITY_WEIGHTS
  for r = 1, Defs.RARITIES do spec.rarityWeight[r] = need(weights, r, 1, 1000) end

  -- Every id map first: abilities, wards and pets name each other.
  spec.statusN = listCount(content.statuses)
  spec.statusIndex = indexById(content.statuses, spec.statusN, "status")
  spec.buffN = listCount(content.buffs)
  spec.buffIndex = indexById(content.buffs, spec.buffN, "buff")
  spec.counterN = listCount(content.counters)
  if spec.counterN > World.CTR_MAX then error("too many counters", 0) end
  spec.counterIndex = indexById(content.counters, spec.counterN, "counter")
  spec.abilityN = listCount(content.abilities)
  spec.abilityIndex = indexById(content.abilities, spec.abilityN, "ability")
  spec.wardN = listCount(content.wards)
  spec.wardIndex = indexById(content.wards, spec.wardN, "ward")
  spec.petN = listCount(content.pets)
  spec.petIndex = indexById(content.pets, spec.petN, "pet")
  spec.cardN = listCount(content.cards)
  if spec.cardN > World.CARD_MAX then error("too many cards", 0) end
  spec.cardIndex = indexById(content.cards, spec.cardN, "card", MAX_CARD_ID)

  spec.statuses = {}
  for i = 1, spec.statusN do spec.statuses[i] = compileStatus(spec, content.statuses[i]) end
  -- Counters first: a buff's counter-scaled modifiers read their caps.
  spec.counters = {}
  for i = 1, spec.counterN do spec.counters[i] = compileCounter(spec, content.counters[i]) end
  spec.buffs = {}
  for i = 1, spec.buffN do spec.buffs[i] = compileBuff(spec, content.buffs[i]) end
  spec.abilities = {}
  for i = 1, spec.abilityN do spec.abilities[i] = compileAbility(spec, content.abilities[i]) end

  local t = content.tower
  spec.tower = {
    kind = need(t, "kind", 1, 100000),
    hp = need(t, "hp", 1, Defs.MAX_HP),
    armor = need(t, "armor", 0, 100000),
    radius = need(t, "radius", 1, 50) * SUB,
    x = need(t, "x", -100, 100) * SUB,
    y = need(t, "y", -100, 100) * SUB,
    abilityN = listCount(t.abilities),
    abilities = {},
    spellSlots = opt(t, "spellSlots", 0, 8, 3),
    -- The ticks the action lane stays closed after a member fires, for a
    -- member with no busy time of its own (0: none).
    gcd = opt(t, "gcd", 0, LANE_BUSY_MAX, 0),
  }
  local tower = spec.tower
  tower.mods, tower.modN = compileMods(spec, t.mods)
  if tower.abilityN == 0 then error("the tower needs a base attack", 0) end
  tower.abilities = abilityList(spec, t.abilities, "the tower")
  spec.triggerN = 0
  spec.triggers = {}
  tower.triggers, tower.triggerN = compileTriggers(spec, t.triggers)
  spec.wards = {}
  for i = 1, spec.wardN do spec.wards[i] = compileWard(spec, content.wards[i]) end
  spec.pets = {}
  for i = 1, spec.petN do spec.pets[i] = compilePet(spec, content.pets[i]) end
  for i = 1, spec.abilityN do
    local as = spec.abilities[i]
    if (as.act == Defs.ACT_PLACE or as.act == Defs.ACT_DROP) and spec.wards[as.ward].elem > 0 then
      error("a placed ward has no element", 0)
    end
  end
  tower.placeable = refIndex(spec.abilityIndex, opt(t, "placeable", 0, MAX_ID, 0), "ability")
  if tower.placeable > 0 and spec.abilities[tower.placeable].act ~= Defs.ACT_PLACE then
    error("the placeable must be a place act", 0)
  end
  tower.ultimate = refIndex(spec.abilityIndex, opt(t, "ultimate", 0, MAX_ID, 0), "ability")
  if tower.ultimate > 0 then spec.abilities[tower.ultimate].manual = 1 end
  -- Totems the tower starts with: at most one per element.
  tower.totems, tower.totemN = {}, listCount(t.totems)
  for i = 1, tower.totemN do
    local w = refIndex(spec.wardIndex, t.totems[i], "ward")
    local e = spec.wards[w].elem
    if e == 0 then error("a starting totem needs an element", 0) end
    for j = 1, i - 1 do
      if spec.wards[tower.totems[j]].elem == e then error("two starting totems share an element", 0) end
    end
    tower.totems[i] = w
  end
  -- Card groups: the places of each.
  tower.groups, tower.groupN = {}, listCount(t.groups)
  if tower.groupN > Defs.GROUP_MAX then error("too many card groups", 0) end
  for i = 1, tower.groupN do tower.groups[i] = need(t.groups, i, 1, Defs.GROUP_MAX) end
  local cards = compileTree(spec, content)
  compileCards(spec, cards)
  slotWards(spec)
  bindCards(spec)
  -- The tree's gates: a node id becomes its index.
  for i = 1, spec.cardN do
    local c = spec.cards[i]
    if c.gate > 0 then
      local j = spec.nodeIndex[c.gate]
      if not j then error("a card names an unknown node", 0) end
      c.gate = j
    end
  end
  for i = 1, spec.nodeN do
    local c = spec.cards[spec.nodes[i].card]
    c.treeNode, c.hidden = i, 1
  end
  -- A trigger never fires a manual ability (the player's alone, the
  -- ultimate once per run; a drop at a point is one), nor cuts its
  -- cooldown, and a later firing has no target for an area centred on
  -- one.
  for g = 1, spec.triggerN do
    local tr = spec.triggers[g]
    local e = tr.effect
    local fired = 0
    if e == Defs.EFF_EXTRA or e == Defs.EFF_LATER or e == Defs.EFF_CUT or e == Defs.EFF_CLEAVE
      or e == Defs.EFF_LATER_AT then
      fired = tr.a
    end
    if e == Defs.EFF_COUNTER then fired = tr.c end
    if e == Defs.EFF_ZAP then fired = tr.b end
    if tr.on == Defs.ON_DEATH then spec.anyDeath = 1 end
    -- An expiry's tag filter reads the ally's tags: some ward or pet
    -- carries it.
    if tr.on == Defs.ON_EXPIRE and tr.tag > 0 then
      local carried = false
      for i = 1, spec.wardN do
        if Int.hasBit(spec.wards[i].tags, tr.tag) then carried = true end
      end
      for i = 1, spec.petN do
        if Int.hasBit(spec.pets[i].tags, tr.tag) then carried = true end
      end
      if not carried then error("no ward or pet carries this tag", 0) end
    end
    if fired > 0 then
      local as = spec.abilities[fired]
      if as.manual == 1 then error("a trigger fires a manual ability", 0) end
      if e == Defs.EFF_LATER and as.origin == Defs.ORIGIN_TARGET then
        error("a later firing has no target to aim at", 0)
      end
    end
  end
  -- A chance modifier must reach a trigger: one whose chance tag is its
  -- tag.
  for i = 1, spec.chanceTagN do
    local tag, hit = spec.chanceTags[i], false
    for g = 1, spec.triggerN do
      if spec.triggers[g].chanceTag == tag then hit = true end
    end
    if not hit then error("a chance modifier matches no trigger", 0) end
  end
  spec.chanceTags, spec.chanceTagN = nil, nil
  -- A cap of 0 needs a cap modifier that can raise it: one that matches
  -- the ability's tags and school.
  for i = 1, spec.abilityN do
    local as = spec.abilities[i]
    if as.cap == 0 then
      local raised = false
      for j = 1, spec.capModN do
        local m = spec.capMods[j]
        if (m.tag == 0 or Int.hasBit(as.tags, m.tag)) and (m.school == 0 or m.school == as.school) then raised = true end
      end
      if not raised then error("a cap of 0 needs a cap modifier that raises it", 0) end
    end
  end
  spec.capMods, spec.capModN = nil, nil
  -- A pet modifier reaches some pet: one whose tags carry its tag (0: any
  -- pet), and with a leash for a leash modifier. An undying buff's tag is
  -- some ward's or pet's.
  for i = 1, spec.petModN do
    local m, reached = spec.petMods[i], false
    for p = 1, spec.petN do
      local ps = spec.pets[p]
      if (m.tag == 0 or Int.hasBit(ps.tags, m.tag)) and (m.stat ~= Defs.M_LEASH or ps.leash > 0) then
        reached = true
      end
    end
    if not reached then error("a pet modifier reaches no pet", 0) end
  end
  spec.petMods, spec.petModN = nil, nil
  for i = 1, spec.buffN do
    local u, carried = spec.buffs[i].undyingTag, false
    if u > 0 then
      for w = 1, spec.wardN do
        if Int.hasBit(spec.wards[w].tags, u) then carried = true end
      end
      for p = 1, spec.petN do
        if Int.hasBit(spec.pets[p].tags, u) then carried = true end
      end
      if not carried then error("no ward or pet carries the undying tag", 0) end
    end
  end
  for i = 1, spec.keepN do
    local c = spec.cards[spec.keep[i].card]
    c.keepNode, c.hidden = i, 1
  end
  checkRows(spec)
  checkShields(spec)
  -- A hit on the tower takes the long path only with damage taken
  -- modifiers, mitigation or shields.
  spec.anyGuard = 0
  if spec.anyShield == 1 or spec.anyTowerTaken == 1 or spec.anyMitigation == 1 then spec.anyGuard = 1 end
  -- Every modifier that can be active at once must fit the list: the
  -- tower's, every card's, the largest totem of each element and the
  -- largest BUF_MAX buffs (a buff is active once at most).
  local most = tower.modN
  for i = 1, spec.cardN do most = most + spec.cards[i].modN end
  for e = 1, Defs.ELEMENTS do
    local m = 0
    for i = 1, spec.wardN do
      local w = spec.wards[i]
      if w.elem == e and w.modN > m then m = w.modN end
    end
    most = most + m
  end
  local taken = {}
  for _ = 1, World.BUF_MAX do
    local pick = 0
    for i = 1, spec.buffN do
      if not taken[i] and (pick == 0 or spec.buffs[i].modN > spec.buffs[pick].modN) then pick = i end
    end
    if pick == 0 then break end
    taken[pick] = true
    most = most + spec.buffs[pick].modN
  end
  if most > World.MOD_MAX then error("too many modifiers", 0) end

  spec.enemies = {}
  spec.enemyN = listCount(content.enemies)
  for i = 1, spec.enemyN do
    local e = content.enemies[i]
    local es = {
      kind = need(e, "kind", 1, 100000),
      hp = need(e, "hp", 1, Defs.MAX_HP),
      armor = need(e, "armor", 0, 100000),
      radius = need(e, "radius", 1, 50) * SUB,
      speed = need(e, "speed", 1, 25600),
      damage = need(e, "damage", 0, 1000000),
      cooldown = need(e, "cooldown", 1, 100000),
      range = need(e, "range", 0, 140) * SUB,
      flags = opt(e, "flags", 0, Defs.FLAG_ELITE + Defs.FLAG_BOSS, 0),
      creature = opt(e, "creature", 0, Defs.CREATURE_MAX, 0),
      castKind = opt(e, "castKind", 0, Defs.CAST_SUMMON, 0),
      castTicks = opt(e, "castTicks", 0, 100000, 0),
      castEvery = opt(e, "castEvery", 0, 100000, 0),
      castPower = opt(e, "castPower", 0, 1000000, 0),
      castRange = opt(e, "castRange", 0, 140, 0) * SUB,
      castEnemy = opt(e, "castEnemy", 0, 100000, 0),
      castCount = opt(e, "castCount", 0, 10, 0),
      castFrom = opt(e, "castFrom", 0, 140, 0) * SUB,
      deathEnemy = opt(e, "deathEnemy", 0, 100000, 0),
      deathCount = opt(e, "deathCount", 0, 10, 0),
      fuse = opt(e, "fuse", 0, 1, 0),
    }
    local summon = es.castKind == Defs.CAST_SUMMON
    if es.castKind > 0 and (es.castTicks < 1 or es.castEvery < 1 or (es.castPower < 1 and not summon)) then
      error("a caster needs a cast time, a cast cooldown and a power", 0)
    end
    if es.castKind == Defs.CAST_HEAL and es.castRange < 1 then error("a healer needs a cast range", 0) end
    if summon ~= (es.castEnemy > 0) or summon ~= (es.castCount > 0) then
      error("a summoner and only a summoner names an enemy and a count", 0)
    end
    -- A bolt or heal caster may cast on its approach, from at most the
    -- spawn ring; a summoner already casts wherever it stands.
    if es.castFrom > 0 then
      if es.castKind == 0 then error("an approach cast needs a bolt or a heal", 0) end
      if summon then error("a summoner casts wherever it stands, with no approach cast", 0) end
      if es.castFrom > spec.spawnDist then error("an approach cast starts beyond the spawn ring", 0) end
      spec.anyCastFrom = 1
    end
    if (es.deathEnemy > 0) ~= (es.deathCount > 0) then
      error("a death spawn names an enemy and a count", 0)
    end
    if es.deathEnemy > 0 then spec.anyDeathSpawn = 1 end
    if es.fuse == 1 then spec.anyFuse = 1 end
    -- The shared marks its spec gives it: Undead or Demon (both Unholy),
    -- and Caster for any cast.
    local marks = 0
    if es.creature == Defs.CREATURE_UNDEAD then marks = Defs.MARK_UNDEAD + Defs.MARK_UNHOLY end
    if es.creature == Defs.CREATURE_DEMON then marks = Defs.MARK_DEMON + Defs.MARK_UNHOLY end
    if es.castKind > 0 then marks = marks + Defs.MARK_CASTER end
    es.marks = marks
    spec.enemies[i] = es
  end
  -- A summoner calls an enemy that neither summons nor is a boss.
  for i = 1, spec.enemyN do
    local es = spec.enemies[i]
    if es.castEnemy > 0 then
      local k = es.castEnemy
      es.castEnemy = 0
      for j = 1, spec.enemyN do
        if spec.enemies[j].kind == k then es.castEnemy = j end
      end
      if es.castEnemy == 0 then error("a summoner names an unknown enemy", 0) end
      local add = spec.enemies[es.castEnemy]
      if add.castKind == Defs.CAST_SUMMON or Int.hasBit(add.flags, Defs.FLAG_BOSS) then
        error("a summoner calls a summoner or a boss", 0)
      end
    end
  end
  -- A death spawn is an enemy that is no boss, spawns nothing where it
  -- dies and summons nothing that does: one level, no chain, and no cycle
  -- through a summoner.
  for i = 1, spec.enemyN do
    local es = spec.enemies[i]
    if es.deathEnemy > 0 then
      local k = es.deathEnemy
      es.deathEnemy = 0
      for j = 1, spec.enemyN do
        if spec.enemies[j].kind == k then es.deathEnemy = j end
      end
      if es.deathEnemy == 0 then error("a death spawn names an unknown enemy", 0) end
      local add = spec.enemies[es.deathEnemy]
      if Int.hasBit(add.flags, Defs.FLAG_BOSS) then error("a death spawn is a boss", 0) end
      -- Its own deathEnemy, a kind or already an index, is 0 only without.
      if add.deathEnemy > 0 then error("a death spawn spawns on its own death", 0) end
      -- Its castEnemy is already an index (the summoners resolved above).
      if add.castKind == Defs.CAST_SUMMON and spec.enemies[add.castEnemy].deathEnemy > 0 then
        error("a death spawn summons an enemy that spawns on its death", 0)
      end
    end
  end
  -- Every content kind names one look: tower, wards, pets and enemies.
  local kinds, kindN = { spec.tower.kind }, 1
  local function addKind(k)
    kindN = kindN + 1
    kinds[kindN] = k
  end
  for i = 1, spec.wardN do addKind(spec.wards[i].kind) end
  for i = 1, spec.petN do addKind(spec.pets[i].kind) end
  for i = 1, spec.enemyN do addKind(spec.enemies[i].kind) end
  for i = 2, kindN do
    for j = 1, i - 1 do
      if kinds[i] == kinds[j] then error("duplicate content kind", 0) end
    end
  end

  spec.waveN = listCount(content.waves)
  -- One spawn stream per wave and, with cards, one draft stream per wave end.
  if 2 * spec.waveN + 5 > Rng.MAX_STREAMS then error("too many waves", 0) end
  spec.waveAt, spec.waveScale = {}, {}
  spec.groupN = 0
  spec.groupWave, spec.groupEnemy, spec.groupCount, spec.groupEvery, spec.groupAt = {}, {}, {}, {}, {}
  -- Packs: bodies per spawn event, the half-width of their arc in rays,
  -- bodies per row, and the turn from the previous event of the wave (-1:
  -- the event draws its direction). spec.anyPack: some group sets one of
  -- them; spec.anyTurn: some group sets a turn.
  spec.groupPack, spec.groupArc, spec.groupRows, spec.groupTurn = {}, {}, {}, {}
  spec.anyPack, spec.anyTurn = 0, 0
  -- Alternatives: per wave, their number (0: none) and its first and last
  -- group; per group, its alternative (0: a wave without any).
  -- spec.lastAltWave: the last wave with alternatives (0: none).
  spec.waveAlts, spec.waveG1, spec.waveG2, spec.groupAlt = {}, {}, {}, {}
  spec.anyAlts, spec.lastAltWave = 0, 0
  -- Per wave whose alternatives list pairs (nil for any other wave): each
  -- alternative's pair (0: every pair), and per pair the alternatives
  -- that belong to it, in list order, their number as n.
  spec.waveAltPair, spec.wavePairAlts = {}, {}
  -- Per group, its count under each run threat (nil: count under all).
  spec.groupThreatCount = {}
  -- Per group, its enemy under each family pair (nil: its enemy under
  -- all; groupEnemy is then 0).
  spec.groupPairEnemy = {}
  -- Per group, whether it spawns bosses (under every pair alike).
  local groupBoss = {}
  -- The index of the enemy of that kind; raises when none has it. Every
  -- group asks it under each family pair, so it reads a map built once
  -- instead of scanning the enemies: kinds are unique (checked above).
  local enemyByKind = {}
  for i = 1, spec.enemyN do enemyByKind[spec.enemies[i].kind] = i end
  local function enemyOf(kind)
    local e = enemyByKind[kind]
    if e == nil then error("wave group names an unknown enemy", 0) end
    return e
  end
  local function isBoss(e) return Int.hasBit(spec.enemies[e].flags, Defs.FLAG_BOSS) end
  -- Compiles one group of wave w (alternative alt) starting at tick at.
  local function addGroup(w, alt, at, grp)
    if grp.pair ~= nil then error("a group names a pair", 0) end
    local n = spec.groupN + 1
    spec.groupN = n
    spec.groupWave[n] = w
    spec.groupAlt[n] = alt
    -- A group names its enemy, or its enemy under each family pair
    -- (enemies, one kind a pair): the run spawns its pair's. The kinds of
    -- one group are all bosses or none, so a group is a boss group under
    -- every pair or under none.
    if grp.enemies ~= nil then
      if grp.enemy ~= nil then error("a group names both enemy and enemies", 0) end
      if spec.pairN == 0 then error("a group names enemies in content without pairs", 0) end
      if type(grp.enemies) ~= "table" or listCount(grp.enemies) ~= spec.pairN then
        error("a group's enemies are not one a pair", 0)
      end
      local list = {}
      for p = 1, spec.pairN do
        list[p] = enemyOf(need(grp.enemies, p, 1, 100000))
        if isBoss(list[p]) ~= isBoss(list[1]) then error("a group's enemies mix bosses and other enemies", 0) end
      end
      spec.groupEnemy[n] = 0
      spec.groupPairEnemy[n] = list
      groupBoss[n] = isBoss(list[1])
    else
      local e = enemyOf(need(grp, "enemy", 1, 100000))
      spec.groupEnemy[n] = e
      groupBoss[n] = isBoss(e)
    end
    -- A group may list its count under each run threat (counts, one
    -- whole number of packs a threat, 0 allowed); count is then its count
    -- in content without threats, and may be 0. Content without threats
    -- ignores counts: the group spawns its count.
    spec.groupCount[n] = need(grp, "count", grp.counts ~= nil and 0 or 1, 1000)
    spec.groupEvery[n] = need(grp, "every", 1, 100000)
    spec.groupAt[n] = at + need(grp, "delay", 0, 100000)
    local pack = opt(grp, "pack", 1, World.MAX_ENT, 1)
    if pack > World.MAX_ENT - 1 then error("a pack is larger than the world", 0) end
    if Int.floorMod(spec.groupCount[n], pack) ~= 0 then error("a group's count is not a whole number of packs", 0) end
    local rows = opt(grp, "rows", 1, pack, pack)
    -- The back row starts at most as far out as a spawn ring can lie.
    local back = Int.floorDiv(pack + rows - 1, rows) - 1
    if spec.spawnDist + back * World.PACK_ROW_STEP > World.SPAWN_MAX then
      error("a pack's back row starts outside the arena", 0)
    end
    spec.groupPack[n] = pack
    spec.groupRows[n] = rows
    spec.groupArc[n] = opt(grp, "arc", 0, World.PACK_ARC_MAX, 0)
    spec.groupTurn[n] = opt(grp, "turn", 0, 255, -1)
    if grp.pack ~= nil or grp.rows ~= nil or grp.arc ~= nil or grp.turn ~= nil then spec.anyPack = 1 end
    if spec.groupTurn[n] >= 0 then spec.anyTurn = 1 end
    if grp.counts ~= nil and spec.threatN > 0 then
      if type(grp.counts) ~= "table" or listCount(grp.counts) ~= spec.threatN or grp.counts[spec.threatN + 1] ~= nil then
        error("a group's counts are not one a threat", 0)
      end
      local list = {}
      for t = 1, spec.threatN do
        list[t] = need(grp.counts, t, 0, 1000)
        if Int.floorMod(list[t], pack) ~= 0 then error("a group's count is not a whole number of packs", 0) end
      end
      spec.groupThreatCount[n] = list
    end
    -- A boss group spawns at least one boss in every run, under each
    -- threat, in whichever wave it sits. A run is won once its last wave's
    -- boss groups have spawned and died, so an empty one there would end
    -- the run at once; an empty one in an earlier wave would leave a boss
    -- wave without its boss.
    if groupBoss[n] then
      local list = spec.groupThreatCount[n]
      if list == nil and spec.groupCount[n] == 0 then error("a boss group spawns no boss", 0) end
      for t = 1, list and spec.threatN or 0 do
        if list[t] == 0 then error("a boss group spawns no boss", 0) end
      end
    end
  end
  -- A group that turns from the previous event of its wave needs an event
  -- that always comes first: a group listed before it in its set, whose
  -- first event is due no later than its own and which spawns under every
  -- run threat (a count above 0 under each). Spawns run in group order
  -- and a full world holds every later group, so that group's first event
  -- always comes before this one's.
  local function checkTurns(g1, g2)
    for g = g1, g2 do
      if spec.groupTurn[g] >= 0 then
        local before = false
        for h = g1, g - 1 do
          local spawns = spec.groupCount[h] > 0
          local list = spec.groupThreatCount[h]
          if list ~= nil then
            spawns = true
            for t = 1, spec.threatN do
              if list[t] == 0 then spawns = false end
            end
          end
          if spawns and spec.groupAt[h] <= spec.groupAt[g] then before = true end
        end
        if not before then error("a relative direction has no event before it", 0) end
      end
    end
  end
  local last = 0
  for w = 1, spec.waveN do
    local wave = content.waves[w]
    -- A pair belongs to an alternative, never to a wave.
    if wave.pair ~= nil then error("a wave names a pair", 0) end
    local at = need(wave, "at", last, 10000000)
    if spec.cardN > 0 and w > 1 and at == last then error("with cards, waves start one at a time", 0) end
    last = at
    spec.waveAt[w] = at
    -- The wave's enemy health and damage, in bp.
    spec.waveScale[w] = opt(wave, "scale", 1, 100000, 10000)
    spec.waveG1[w] = spec.groupN + 1
    spec.waveAlts[w] = 0
    if wave.alts ~= nil then
      -- Alternative group sets: one of them is the wave, picked as it
      -- starts. The wave's start and scale are theirs.
      if wave.groups ~= nil then error("a wave lists both groups and alternatives", 0) end
      if type(wave.alts) ~= "table" then error("a wave's alternatives are not a list", 0) end
      local altN = listCount(wave.alts)
      -- The list is read up to its first gap, so an entry after one would
      -- be dropped: none may follow it, up to one place past the most
      -- alternatives a wave holds.
      for a = altN + 2, World.ALT_MAX + 1 do
        if wave.alts[a] ~= nil then error("a wave's alternatives leave a gap", 0) end
      end
      if altN < 2 or altN > World.ALT_MAX then error("a wave's alternatives are 2 to 16", 0) end
      local altPair, paired = {}, false
      for a = 1, altN do
        local set = wave.alts[a]
        if type(set) ~= "table" or (set.groups ~= nil and type(set.groups) ~= "table") then
          error("an alternative holds no group", 0)
        end
        if set.at ~= nil or set.scale ~= nil then error("an alternative sets its wave's start or scale", 0) end
        -- An alternative may belong to one family pair; without pair it
        -- belongs to every pair.
        altPair[a] = 0
        if set.pair ~= nil then
          if spec.pairN == 0 then error("an alternative names a pair in content without pairs", 0) end
          altPair[a] = need(set, "pair", 1, spec.pairN)
          paired = true
        end
        local n = listCount(set.groups)
        if n == 0 then error("an alternative holds no group", 0) end
        local g1 = spec.groupN + 1
        for g = 1, n do addGroup(w, a, at, set.groups[g]) end
        checkTurns(g1, spec.groupN)
      end
      if paired then
        local lists = {}
        for p = 1, spec.pairN do
          local list = { n = 0 }
          for a = 1, altN do
            if altPair[a] == 0 or altPair[a] == p then
              list.n = list.n + 1
              list[list.n] = a
            end
          end
          if list.n == 0 then error("a wave holds no alternative for some pair", 0) end
          lists[p] = list
        end
        spec.waveAltPair[w] = altPair
        spec.wavePairAlts[w] = lists
      end
      spec.waveAlts[w] = altN
      spec.anyAlts = 1
      spec.lastAltWave = w
    else
      for g = 1, listCount(wave.groups) do addGroup(w, 0, at, wave.groups[g]) end
      checkTurns(spec.waveG1[w], spec.groupN)
    end
    spec.waveG2[w] = spec.groupN
  end
  -- With a boss in the last wave, the run is won when the last wave's
  -- bosses are dead, whatever else stands. With alternatives there, the
  -- picked one's bosses; spec.altBossN counts each alternative's.
  spec.bossGroupN, spec.bossGroups, spec.altBossN = 0, {}, {}
  if spec.waveN > 0 then
    for a = 1, spec.waveAlts[spec.waveN] do spec.altBossN[a] = 0 end
  end
  for g = 1, spec.groupN do
    if spec.groupWave[g] == spec.waveN and groupBoss[g] then
      spec.bossGroupN = spec.bossGroupN + 1
      spec.bossGroups[spec.bossGroupN] = g
      local a = spec.groupAlt[g]
      if a > 0 then spec.altBossN[a] = spec.altBossN[a] + 1 end
    end
  end
  if spec.rareDraft >= spec.waveN and spec.rareDraft > 0 then error("the rare draft comes after no wave", 0) end
  return spec
end
