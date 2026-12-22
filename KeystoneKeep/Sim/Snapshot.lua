local addonName, ns = ...

-- One schema serves three purposes: writing a snapshot, reading it back, and
-- hashing the world. codec() walks the world in a fixed order and passes
-- every stored value through sink:int(), which emits it (write, hash) or
-- returns the next decoded value (read).
--
-- Text format: "KK" followed by one token per integer. A value is zigzag
-- mapped to n >= 0 and written in base 26, most significant digit first:
-- lowercase letters for leading digits, an uppercase letter for the last.
-- Token order: fmt, sim, content, the world, then the checksum of all
-- previous integers, which equals Sim.hash(world).

local Sim = ns.Sim
local Int = Sim.Int
local Rng = Sim.Rng
local World = Sim.World
local Step = Sim.Step
local Defs = Sim.Defs
local Endless = Sim.Endless
local floorDiv = Int.floorDiv
local byte, char, len, sub = string.byte, string.char, string.len, string.sub
local concat = table.concat

local Snapshot = {}
Sim.Snapshot = Snapshot

local LOWER_A, UPPER_A = 97, 65
local MAX_LOG = 1000000
local MAX_CLASS = 32
local REACH = World.REACH

-- Sinks ----------------------------------------------------------------------

local function checkInt(v)
  if not Int.isInt(v) then error("non-integer value in world state", 3) end
end

local function hashInt(sink, v)
  checkInt(v)
  sink.h1 = Int.hashStep1(sink.h1, v)
  sink.h2 = Int.hashStep2(sink.h2, v)
  sink.count = sink.count + 1
  return v
end

local function newHasher()
  return { int = hashInt, h1 = 0, h2 = 0, count = 0 }
end

local function digest(sink)
  return Int.hashJoin(Int.hashStep1(sink.h1, sink.count), Int.hashStep2(sink.h2, sink.count))
end

Snapshot.newHasher = newHasher
Snapshot.digest = digest

local function encodeInt(sink, v)
  hashInt(sink, v)
  local u
  if v >= 0 then u = v * 2 else u = -v * 2 - 1 end
  local digits, n = sink.digits, 0
  repeat
    local q = floorDiv(u, 26)
    n = n + 1
    digits[n] = u - q * 26
    u = q
  until u == 0
  local parts = sink.parts
  for i = n, 1, -1 do
    local d = digits[i]
    local p = sink.np + 1
    sink.np = p
    if i == 1 then parts[p] = char(UPPER_A + d) else parts[p] = char(LOWER_A + d) end
  end
  return v
end

-- prefix: the two letters the text opens with, "KK" by default.
local function newWriter(prefix)
  local sink = newHasher()
  sink.int = encodeInt
  sink.parts = { prefix or "KK" }
  sink.np = 1
  sink.digits = {}
  return sink
end

local function readInt(sink)
  local pos, s, stop = sink.pos, sink.s, sink.len
  local u = 0
  while true do
    if pos > stop then error("snapshot truncated", 0) end
    local c = byte(s, pos)
    pos = pos + 1
    if c >= LOWER_A and c < LOWER_A + 26 then
      u = u * 26 + (c - LOWER_A)
    elseif c >= UPPER_A and c < UPPER_A + 26 then
      u = u * 26 + (c - UPPER_A)
      break
    else
      error("snapshot has an invalid character", 0)
    end
    if u > Int.MAX_SAFE then error("snapshot value out of range", 0) end
  end
  sink.pos = pos
  local q = floorDiv(u, 2)
  local v
  if u - q * 2 == 0 then v = q else v = -q - 1 end
  hashInt(sink, v)
  return v
end

local function newReader(s)
  local sink = newHasher()
  sink.int = readInt
  sink.s = s
  sink.pos = 3
  sink.len = len(s)
  sink.reading = true
  return sink
end

-- Schema helpers -------------------------------------------------------------

local function count(sink, v, max)
  v = sink:int(v)
  if v < 0 or v > max then error("snapshot count out of range", 0) end
  return v
end

local function bool(sink, v)
  local n = 0
  if v then n = 1 end
  n = sink:int(n)
  if n ~= 0 and n ~= 1 then error("snapshot flag out of range", 0) end
  return n == 1
end

local function str(sink, s, max)
  local n = 0
  if not sink.reading then n = len(s) end
  n = count(sink, n, max)
  local out = {}
  for i = 1, n do
    local c
    if not sink.reading then c = byte(s, i) end
    c = sink:int(c)
    if c < 32 or c > 126 then error("snapshot string out of range", 0) end
    out[i] = char(c)
  end
  return concat(out)
end

local function enum(sink, name, codes, names, n)
  local code = 0
  if not sink.reading then code = codes[name] end
  code = sink:int(code)
  if code < 1 or code > n then error("snapshot code out of range", 0) end
  return names[code]
end

-- The text format and its schema helpers, which Sim.Records writes and
-- reads a record with: a writer opening with its own prefix, a reader
-- past any two-letter prefix, and the count, string and code checks.
Snapshot.newWriter = newWriter
Snapshot.newReader = newReader
Snapshot.count = count
Snapshot.str = str
Snapshot.enum = enum

-- Everything after the fmt, sim and content tokens. The order here is the
-- save format: changing it requires a new FMT.
local function codec(w, sink)
  local h = w.header
  h.seed = sink:int(h.seed)
  h.keystone = sink:int(h.keystone)
  h.class = str(sink, h.class, MAX_CLASS)
  h.nodes = sink:int(h.nodes)
  h.ult = sink:int(h.ult)
  local keepN = w.spec.keepN
  if sink:int(keepN) ~= keepN then error("snapshot keep out of range", 0) end
  h.keep = h.keep or {}
  for i = 1, keepN do h.keep[i] = sink:int(h.keep[i]) end

  w.tick = sink:int(w.tick)
  w.status = enum(sink, w.status, World.STATUS_CODE, World.STATUS_NAME, 4)
  w.wave = sink:int(w.wave)
  w.shift = sink:int(w.shift)
  w.nextId = sink:int(w.nextId)
  w.towerSlot = sink:int(w.towerSlot)
  w.enemyCount = sink:int(w.enemyCount)
  w.testSum = sink:int(w.testSum)
  w.testLast = sink:int(w.testLast)
  w.mitCarry = sink:int(w.mitCarry)
  w.woundN = sink:int(w.woundN)
  w.woundUntil = sink:int(w.woundUntil)
  w.woundCarry = sink:int(w.woundCarry)

  local MAX = World.MAX_ENT
  local ent = w.ent
  ent.count = count(sink, ent.count, MAX)
  local top = count(sink, ent.top, MAX)
  ent.top = top
  local freeN = count(sink, ent.freeN, top)
  ent.freeN = freeN
  for i = 1, freeN do ent.free[i] = count(sink, ent.free[i], top) end
  local orderN = count(sink, ent.orderN, top)
  ent.orderN = orderN
  for i = 1, orderN do ent.order[i] = count(sink, ent.order[i], top) end
  -- A freed slot holds only zeros, so only live slots and the tower's are
  -- written: their fields, the control columns only in content that sets
  -- them (spec.anyCtl), then their used status entries: spec, end, next
  -- tick, value and, only in content with a stacking status, stacks (1 on
  -- every used entry otherwise).
  local fields = World.ENT_FIELDS
  local ctl, cf = w.spec.anyCtl == 1, World.ENT_CTL_FIELDS
  local bol = w.spec.anyBolster == 1
  local st, sf = w.st, World.ST_FIELDS
  local SLOTS = World.STATUS_SLOTS
  local stacked = w.spec.anyStacks == 1
  local stacks = st.stacks
  for slot = 1, top do
    local alive = bool(sink, ent.alive[slot])
    ent.alive[slot] = alive
    if alive or slot == w.towerSlot then
      for f = 1, World.ENT_FIELD_COUNT do
        local arr = ent[fields[f]]
        arr[slot] = sink:int(arr[slot])
      end
      if ctl then
        for f = 1, World.ENT_CTL_FIELD_COUNT do
          local arr = ent[cf[f]]
          arr[slot] = sink:int(arr[slot])
        end
      end
      if bol then ent.bolster[slot] = sink:int(ent.bolster[slot]) end
      local base = (slot - 1) * SLOTS
      local used = 0
      if not sink.reading then
        for k = base + 1, base + SLOTS do
          if st.spec[k] ~= 0 then used = used + 1 end
        end
      end
      used = count(sink, used, SLOTS)
      local k = base
      for _ = 1, used do
        local prev = k
        if not sink.reading then
          k = k + 1
          while st.spec[k] == 0 do k = k + 1 end
        end
        k = base + count(sink, k - base, SLOTS)
        if k <= prev then error("snapshot status entries out of order", 0) end
        for f = 1, 4 do
          local arr = st[sf[f]]
          arr[k] = sink:int(arr[k])
        end
        if stacked then
          stacks[k] = sink:int(stacks[k])
        elseif sink.reading then
          stacks[k] = 1
        end
      end
    end
  end

  local abl, af = w.abl, World.ABL_FIELDS
  abl.n = count(sink, abl.n, World.ABL_MAX)
  for r = 1, abl.n do
    local state = sink:int(abl.state[r])
    abl.state[r] = state
    if state ~= 0 then
      for f = 2, World.ABL_FIELD_COUNT do
        local arr = abl[af[f]]
        arr[r] = sink:int(arr[r])
      end
    end
  end
  -- The action lane, only in content that has one.
  if w.spec.anyLane == 1 then
    w.laneAt = sink:int(w.laneAt)
    w.laneTgt = sink:int(w.laneTgt)
    w.laneTgtId = sink:int(w.laneTgtId)
  end

  -- A used buff row's absorb only in content with a shield, its stacks
  -- only in content with a stacking buff (1 on every used row otherwise).
  local buf, bf = w.buf, World.BUF_FIELDS
  local shielded, bstacked = w.spec.anyShield == 1, w.spec.anyBuffStacks == 1
  for r = 1, World.BUF_MAX do
    local state = sink:int(buf.state[r])
    buf.state[r] = state
    if state ~= 0 then
      for f = 2, World.BUF_FIELD_COUNT do
        local arr = buf[bf[f]]
        arr[r] = sink:int(arr[r])
      end
      if shielded then buf.absorb[r] = sink:int(buf.absorb[r]) end
      if bstacked then
        buf.stacks[r] = sink:int(buf.stacks[r])
      elseif sink.reading then
        buf.stacks[r] = 1
      end
    end
  end

  local ctr = w.ctr
  for c = 1, w.spec.counterN do
    ctr.value[c] = sink:int(ctr.value[c])
    ctr.last[c] = sink:int(ctr.last[c])
  end

  local delay, df = w.delay, World.DELAY_FIELDS
  delay.n = count(sink, delay.n, World.DELAY_MAX)
  for i = 1, delay.n do
    for f = 1, World.DELAY_FIELD_COUNT do
      local arr = delay[df[f]]
      arr[i] = sink:int(arr[i])
    end
  end

  local ready = w.trigReady
  for i = 1, w.spec.triggerN do ready[i] = sink:int(ready[i]) end

  -- A filled slot's wave of taking it only in content with a slot that
  -- grows.
  local elem, grow = w.elem, w.spec.anyGrow == 1
  for e = 1, Defs.ELEMENTS do
    local sp = sink:int(elem.spec[e])
    elem.spec[e] = sp
    if sp ~= 0 then
      elem.rank[e] = sink:int(elem.rank[e])
      elem.slot[e] = sink:int(elem.slot[e])
      elem.id[e] = sink:int(elem.id[e])
      elem.nextAt[e] = sink:int(elem.nextAt[e])
      if grow then elem.since[e] = sink:int(elem.since[e]) end
    end
  end

  local picks = w.card.picks
  for c = 1, w.spec.cardN do picks[c] = sink:int(picks[c]) end
  local d = w.draft
  d.open = sink:int(d.open)
  d.n = sink:int(d.n)
  d.offerN = count(sink, d.offerN, World.OFFER_MAX)
  for i = 1, d.offerN do
    d.card[i] = sink:int(d.card[i])
    d.rank[i] = sink:int(d.rank[i])
  end
  -- The draft uses left and the banned cards, only in content with draft
  -- uses.
  if w.spec.anyDraftUse == 1 then
    d.refresh = sink:int(d.refresh)
    d.banish = sink:int(d.banish)
    local banned = w.card.banned
    for c = 1, w.spec.cardN do banned[c] = sink:int(banned[c]) end
  end

  local sched = w.sched
  sched.remaining = sink:int(sched.remaining)
  for g = 1, w.spec.groupN do
    sched.left[g] = sink:int(sched.left[g])
    sched.nextAt[g] = sink:int(sched.nextAt[g])
  end
  -- Each wave's picked alternative only in content with alternatives, for
  -- the waves that have them, and each wave's last direction only in
  -- content with a relative direction.
  local wspec = w.spec
  if wspec.anyAlts == 1 then
    for k = 1, wspec.waveN do
      if wspec.waveAlts[k] > 0 then sched.pick[k] = sink:int(sched.pick[k]) end
    end
  end
  if wspec.anyTurn == 1 then
    for k = 1, wspec.waveN do sched.lastDir[k] = sink:int(sched.lastDir[k]) end
  end

  local r = w.rng
  r.n = count(sink, r.n, Rng.MAX_STREAMS)
  for i = 1, r.n do
    r.purpose[i] = sink:int(r.purpose[i])
    r.index[i] = sink:int(r.index[i])
  end
  for i = 1, r.n * 6 do r.s[i] = sink:int(r.s[i]) end

  local q = w.queue
  q.n = count(sink, q.n, World.QUEUE_MAX)
  for i = 1, q.n do
    q.kind[i] = sink:int(q.kind[i])
    q.mask[i] = sink:int(q.mask[i])
    q.a[i] = sink:int(q.a[i])
    q.b[i] = sink:int(q.b[i])
  end

  local log = w.inputLog
  log.n = count(sink, log.n, MAX_LOG)
  for i = 1, log.n do
    log.tick[i] = sink:int(log.tick[i])
    log.kind[i] = enum(sink, log.kind[i], Step.INPUT_CODE, Step.INPUT_NAME, Step.INPUT_KINDS)
    local m = sink:int(log.mask[i])
    log.mask[i] = m
    local a, b = log.a[i], log.b[i]
    if m == 1 or m == 3 then a = sink:int(a) else a = nil end
    if m >= 2 then b = sink:int(b) else b = nil end
    log.a[i] = a
    log.b[i] = b
  end
end

-- Public entry points --------------------------------------------------------

local function header3(w, sink)
  local h = w.header
  h.fmt = sink:int(h.fmt)
  h.sim = sink:int(h.sim)
  h.content = sink:int(h.content)
end

function Snapshot.hash(w)
  local sink = newHasher()
  header3(w, sink)
  codec(w, sink)
  return digest(sink)
end

function Snapshot.write(w)
  local sink = newWriter()
  header3(w, sink)
  codec(w, sink)
  local sum = digest(sink)
  sink:int(sum)
  return concat(sink.parts, "", 1, sink.np)
end

-- Whether every stream a run draws from is there, in Endless those of
-- its waves and drafts too (Endless.start).
local function hasStreams(w)
  for p = Rng.DRAFT, Rng.PICK do
    if Rng.find(w, p, 0) == 0 then return false end
  end
  local spec = w.spec
  local last, drafts = spec.waveN, spec.waveN - 1
  if w.endless then
    last = Endless.enrageWave(spec) - 1
    drafts = last - 1
  end
  for wave = 1, last do
    if Rng.find(w, Rng.SPAWN, wave) == 0 then return false end
    if spec.cardN > 0 and wave <= drafts and Rng.find(w, Rng.DRAFT, wave) == 0 then return false end
  end
  return true
end

-- Whether the tower's rows are those a new run and its picks give it: its
-- kit, the placeable when owned, the run's ultimate, and the abilities of
-- every owned card that adds its own to the tower, once each.
local function towerRowsMatch(w)
  local spec, h, picks = w.spec, w.header, w.card.picks
  local want = {}
  for a = 1, spec.abilityN do want[a] = 0 end
  local tower = spec.tower
  for i = 1, tower.abilityN do want[tower.abilities[i]] = want[tower.abilities[i]] + 1 end
  if Sim.ownsPlaceable(spec, h) then want[tower.placeable] = want[tower.placeable] + 1 end
  local u = Sim.ultimateOf(spec, h)
  if u > 0 then want[u] = want[u] + 1 end
  for c = 1, spec.cardN do
    local card = spec.cards[c]
    if picks[c] > 0 and card.kit == 0 and card.ward == 0 and card.onWard == 0 and card.onPets == 0 then
      for k = 1, card.abilityN do want[card.abilities[k]] = want[card.abilities[k]] + 1 end
    end
  end
  local abl, t = w.abl, w.towerSlot
  for r = 1, abl.n do
    if abl.state[r] ~= 0 and abl.owner[r] == t then
      local a = abl.spec[r]
      if abl.ownerId[r] ~= w.ent.id[t] then return false end
      want[a] = want[a] - 1
    end
  end
  for a = 1, spec.abilityN do
    if want[a] ~= 0 then return false end
  end
  return true
end

-- Whether every live ward and pet holds only rows its drops or summons
-- can give it: its own abilities and those of the owned talents that add
-- to it, each no more often than they list it (a full row table can leave
-- some out).
local function wardRowsFit(w)
  local spec, picks, ent, abl = w.spec, w.card.picks, w.ent, w.abl
  local left = {}
  for a = 1, spec.abilityN do left[a] = 0 end
  local function give(list, n)
    for k = 1, n do left[list[k]] = left[list[k]] + 1 end
  end
  for i = 1, ent.orderN do
    local s = ent.order[i]
    local role = ent.role[s]
    if role == Defs.ROLE_WARD or role == Defs.ROLE_PET then
      local as = role == Defs.ROLE_WARD and spec.wards[ent.spec[s]] or spec.pets[ent.spec[s]]
      give(as.abilities, as.abilityN)
      for k = 1, as.cardN do
        local c = as.cards[k]
        if picks[c] > 0 then give(spec.cards[c].abilities, spec.cards[c].abilityN) end
      end
      local fits = true
      for r = 1, abl.n do
        if abl.state[r] ~= 0 and abl.owner[r] == s and abl.ownerId[r] == ent.id[s] then
          local a = abl.spec[r]
          left[a] = left[a] - 1
          if left[a] < 0 then fits = false end
        end
      end
      if not fits then return false end
      for a = 1, spec.abilityN do left[a] = 0 end
    end
  end
  return true
end

-- The schedule step() can run on: a wave's alternative picked exactly
-- once it has started, among those of the run's family pair when the
-- wave's alternatives list pairs, each group's spawns left a whole
-- number of packs up to its count, all of them for an alternative not
-- picked yet and none for one passed over, the spawns to come their sum
-- over the waves without alternatives and the picked ones, and every
-- last direction a ray.
local function badSchedule(w)
  local spec, sched = w.spec, w.sched
  for k = 1, spec.waveN do
    local n, a = spec.waveAlts[k], sched.pick[k]
    if k > w.wave then n = 0 end
    if (n == 0 and a ~= 0) or (n > 0 and (a < 1 or a > n)) then return "snapshot wave alternative out of range" end
    local altPair = spec.waveAltPair[k]
    if n > 0 and altPair ~= nil and altPair[a] ~= 0 and altPair[a] ~= w.pair then
      return "snapshot wave alternative out of range"
    end
    if sched.lastDir[k] < 0 or sched.lastDir[k] > 255 then return "snapshot wave direction out of range" end
  end
  local sum = 0
  for g = 1, spec.groupN do
    local left, count, a = sched.left[g], World.groupFull(w, g), spec.groupAlt[g]
    if left < 0 or left > count or Int.floorMod(left, spec.groupPack[g]) ~= 0 then
      return "snapshot schedule out of range"
    end
    if a > 0 then
      local p = sched.pick[spec.groupWave[g]]
      if (p == 0 and left ~= count) or (p > 0 and p ~= a and left ~= 0) then return "snapshot schedule out of range" end
      if p == a then sum = sum + left end
    else
      sum = sum + left
    end
  end
  if sched.remaining ~= sum then return "snapshot schedule out of range" end
  return nil
end

local function inputArg(v)
  return v > -World.INPUT_LIMIT and v < World.INPUT_LIMIT
end

-- Rejects decoded values that step() could not run on.
function Snapshot.validate(w)
  local ent, spec = w.ent, w.spec
  local h = w.header
  if h.seed < 1 or h.seed > Defs.SEED_MAX then return "snapshot seed out of range" end
  if h.keystone < 1 or h.keystone > Defs.KEYSTONE_MAX then return "snapshot keystone out of range" end
  if w.endless then
    -- An Endless run's next wave is due from now to one Endless wave on.
    local e = Endless.enrageWave(spec)
    if w.wave < spec.waveN or w.wave > e then return "snapshot wave out of range" end
    local nextAt = Endless.waveAt(spec, w.wave + 1) - w.shift
    if w.wave < e and (nextAt < w.tick or nextAt > w.tick + Endless.waveAt(spec, e) - Endless.waveAt(spec, e - 1)) then
      return "snapshot wave shift out of range"
    end
  else
    if w.wave < 0 or w.wave > spec.waveN then return "snapshot wave out of range" end
    if w.shift < 0 or (spec.waveN > 0 and w.shift > spec.waveAt[spec.waveN]) or (spec.waveN == 0 and w.shift > 0) then
      return "snapshot wave shift out of range"
    end
  end
  local bad = badSchedule(w)
  if bad then return bad end
  local t = w.towerSlot
  if t < 1 or t > ent.top or ent.team[t] ~= World.TEAM_KEEP then return "snapshot has no tower" end
  for i = 1, ent.orderN do
    local slot = ent.order[i]
    if slot < 1 or not ent.alive[slot] then return "snapshot order is inconsistent" end
    local role, sp = ent.role[slot], ent.spec[slot]
    if ent.team[slot] == World.TEAM_ENEMY then
      if role ~= Defs.ROLE_ENEMY then return "snapshot enemy out of range" end
      if ent.dir[slot] < 0 or ent.dir[slot] > 255 then return "snapshot direction out of range" end
      if sp < 1 or sp > spec.enemyN then return "snapshot enemy out of range" end
      if ent.seek[slot] ~= 0 and ent.seek[slot] ~= 1 then return "snapshot seek out of range" end
    elseif ent.team[slot] ~= World.TEAM_KEEP then
      return "snapshot team out of range"
    elseif slot == t then
      if role ~= Defs.ROLE_TOWER then return "snapshot tower out of range" end
    elseif role == Defs.ROLE_WARD then
      if sp < 1 or sp > spec.wardN then return "snapshot ward out of range" end
      if ent.elem[slot] ~= spec.wards[sp].elem then return "snapshot ward element out of range" end
      -- A ward with neither a life nor a trip stands until replaced.
      local ws = spec.wards[sp]
      if ws.life == 0 and ws.trip == 0 and ent.lifeEnd[slot] ~= 0 then return "snapshot life out of range" end
      -- Its Armor is its share of the tower's base Armor.
      if ent.armor[slot] ~= Int.bp(spec.tower.armor, ws.armorBp) then return "snapshot ward armor out of range" end
    elseif role == Defs.ROLE_PET then
      if sp < 1 or sp > spec.petN then return "snapshot pet out of range" end
      -- Its speed, max health and Armor are checked against its spec and
      -- modifiers once they are rebuilt (Sim.restore).
      if ent.elem[slot] ~= 0 then return "snapshot pet out of range" end
    else
      return "snapshot team out of range"
    end
    if ent.wait[slot] ~= 0 and (ent.wait[slot] ~= 1 or role ~= Defs.ROLE_WARD or spec.wards[sp].trip == 0) then
      return "snapshot mine out of range"
    end
    if ent.tgtSlot[slot] < 0 or ent.tgtSlot[slot] > ent.top then return "snapshot target out of range" end
    -- Attack slows and stun kinds sit on enemies only; an attack slow is
    -- 0 to 10000, and a stun's kind 0 to 3, held while the stun holds the
    -- current tick's phase or ends there (it clears when the enemy next
    -- acts free of it).
    local slowA, bits = ent.atkSlowBp[slot], ent.ctlBits[slot]
    if ent.team[slot] ~= World.TEAM_ENEMY then
      if slowA ~= 0 or ent.atkSlowUntil[slot] ~= 0 or bits ~= 0 then return "snapshot control out of range" end
    elseif slowA < 0 or slowA > Defs.BP or ent.atkSlowUntil[slot] < 0 or bits < 0 or bits > 3
      or (bits ~= 0 and w.status == "running" and ent.stunUntil[slot] < w.tick) then
      return "snapshot control out of range"
    end
    if ent.lifeEnd[slot] < 0 then return "snapshot life out of range" end
    if ent.maxHp[slot] < 1 or ent.hp[slot] > ent.maxHp[slot] then return "snapshot health out of range" end
    -- Moves and distances stay inside the arena's integer range.
    if ent.radius[slot] < 1 or ent.stop[slot] < 0 or ent.range[slot] < 0 or ent.speed[slot] < 0
      or ent.radius[slot] > REACH or ent.stop[slot] > REACH or ent.range[slot] > REACH or ent.speed[slot] > REACH
      or ent.x[slot] < -REACH or ent.x[slot] > REACH or ent.y[slot] < -REACH or ent.y[slot] > REACH then
      return "snapshot position out of range"
    end
  end
  for i = 1, w.rng.n do
    local p = w.rng.purpose[i]
    if p < 1 or p > Rng.PURPOSES then return "snapshot stream out of range" end
  end
  if not hasStreams(w) then return "snapshot stream missing" end
  local q = w.queue
  for i = 1, q.n do
    if q.kind[i] < 1 or q.kind[i] > Step.INPUT_KINDS or q.mask[i] < 0 or q.mask[i] > 3
      or not inputArg(q.a[i]) or not inputArg(q.b[i]) then
      return "snapshot input out of range"
    end
  end
  -- While a draft is open only picks, refreshes and banishes wait in the
  -- queue, and none of them otherwise.
  local code = Step.INPUT_CODE
  local pick, refresh, banish = code.pick, code.refresh, code.banish
  for i = 1, q.n do
    local k = q.kind[i]
    if k == code.endless then return "snapshot input out of range" end
    if (k == pick or k == refresh or k == banish) ~= (w.draft.open == 1) then return "snapshot input out of range" end
  end
  local log = w.inputLog
  for i = 1, log.n do
    if not inputArg(log.a[i] or 0) or not inputArg(log.b[i] or 0) then return "snapshot input out of range" end
  end
  local SLOTS = World.STATUS_SLOTS
  for k = 1, ent.top * SLOTS do
    local p = w.st.spec[k]
    if p < 0 or p > spec.statusN then return "snapshot status out of range" end
    -- A status with charges holds the charges left; any other a value
    -- within the damage cap, and every used entry 1 to its cap of stacks.
    local sp = p > 0 and spec.statuses[p] or nil
    local value, stacks = w.st.value[k], w.st.stacks[k]
    if not sp then
      if stacks ~= 0 then return "snapshot status stacks out of range" end
    else
      if sp.charges > 0 and (value < 1 or value > sp.charges) then return "snapshot status out of range" end
      if value < 0 or value > Defs.DAMAGE_CAP then return "snapshot status value out of range" end
      if stacks < 1 or stacks > sp.stackCap then return "snapshot status stacks out of range" end
    end
  end
  local abl = w.abl
  for r = 1, abl.n do
    if abl.state[r] ~= 0 then
      if abl.state[r] ~= World.ABL_ACTIVE
        and not (abl.state[r] == World.ABL_SPENT and abl.spec[r] == Sim.ultimateOf(spec, w.header)) then
        return "snapshot ability state out of range"
      end
      if abl.spec[r] < 1 or abl.spec[r] > spec.abilityN then return "snapshot ability out of range" end
      if abl.owner[r] < 1 or abl.owner[r] > ent.top then return "snapshot ability owner out of range" end
      if abl.rank[r] < 1 or abl.rank[r] > 4 then return "snapshot ability rank out of range" end
    end
  end
  if w.laneAt < 0 or w.laneAt > w.tick + World.LANE_MAX then return "snapshot lane out of range" end
  if w.laneTgt < 0 or w.laneTgt > ent.top or w.laneTgtId < 0 or (w.laneTgt == 0) ~= (w.laneTgtId == 0) then
    return "snapshot lane target out of range"
  end
  local buf = w.buf
  for r = 1, World.BUF_MAX do
    if buf.state[r] ~= 0 then
      if buf.state[r] ~= 1 then return "snapshot buff state out of range" end
      if buf.spec[r] < 1 or buf.spec[r] > spec.buffN then return "snapshot buff out of range" end
      if buf.charges[r] < 0 then return "snapshot buff charges out of range" end
      for q = 1, r - 1 do
        if buf.state[q] ~= 0 and buf.spec[q] == buf.spec[r] then return "snapshot buff appears twice" end
      end
      -- A shield holds 0 to the damage cap, any other buff nothing; a used
      -- row 1 to its stackCap stacks.
      local bs = spec.buffs[buf.spec[r]]
      local a = buf.absorb[r]
      if a < 0 or a > Defs.DAMAGE_CAP or (bs.shield == 0 and a ~= 0) then return "snapshot buff absorb out of range" end
      if buf.stacks[r] < 1 or buf.stacks[r] > bs.stackCap then return "snapshot buff stacks out of range" end
    elseif buf.absorb[r] ~= 0 or buf.stacks[r] ~= 0 then
      return "snapshot buff out of range"
    end
  end
  for c = 1, spec.counterN do
    local v = w.ctr.value[c]
    if v < 0 or v > spec.counters[c].cap then return "snapshot counter out of range" end
  end
  local d = w.delay
  for i = 1, d.n do
    local r = d.row[i]
    if r < 1 or r > abl.n or abl.state[r] == 0 then return "snapshot delayed ability out of range" end
    local dt = d.tgt[i]
    if dt < 0 or dt > ent.top then return "snapshot delayed target out of range" end
    if dt > 0 and ent.alive[dt] and ent.id[dt] == d.tgtId[i] and ent.team[dt] ~= World.TEAM_ENEMY then
      return "snapshot delayed target out of range"
    end
    if d.power[i] < 1 or d.power[i] > Defs.TRIGGER_POWER_MAX then return "snapshot delayed power out of range" end
    if d.depth[i] < 0 or d.depth[i] > Defs.TRIGGER_DEPTH then return "snapshot delayed depth out of range" end
  end
  for i = 1, ent.orderN do
    local s = ent.order[i]
    local enemy = ent.team[s] == World.TEAM_ENEMY
    if ent.castEnd[s] > 0 and (not enemy or spec.enemies[ent.spec[s]].castKind == 0) then
      return "snapshot cast out of range"
    end
    -- A live target must be on the other side: an enemy's taunt source is an
    -- ally, a pet's target an enemy.
    local g = ent.tgtSlot[s]
    if g > 0 and ent.alive[g] and ent.id[g] == ent.tgtId[s] then
      local other = ent.team[g] == World.TEAM_ENEMY
      if enemy and (other or g == t) then return "snapshot target out of range" end
      if not enemy and not other then return "snapshot target out of range" end
    end
  end
  local elem = w.elem
  for e = 1, Defs.ELEMENTS do
    local sp = elem.spec[e]
    -- A slot holds the ward of an owned card, or a starting totem no card
    -- names, and a slot that starts filled is never empty.
    local first = 0
    for i = 1, spec.tower.totemN do
      if spec.wards[spec.tower.totems[i]].elem == e then first = spec.tower.totems[i] end
    end
    if sp == 0 and first > 0 then return "snapshot totem slot out of range" end
    if sp ~= 0 then
      if sp < 1 or sp > spec.wardN or spec.wards[sp].elem ~= e then return "snapshot totem slot out of range" end
      local owner = spec.wardCard[sp]
      if (owner == 0 and sp ~= first) or (owner > 0 and w.card.picks[owner] == 0) then
        return "snapshot totem slot out of range"
      end
      if elem.rank[e] < 1 or elem.rank[e] > 4 then return "snapshot totem rank out of range" end
      -- The wave its ward took it: none to come; a ward that grows has
      -- the rank the waves since give it.
      if elem.since[e] < 0 or elem.since[e] > w.wave then return "snapshot totem wave out of range" end
      if spec.wards[sp].growWaves > 0 and elem.rank[e] ~= Sim.Ally.grownRank(w, e) then
        return "snapshot totem rank out of range"
      end
      local s = elem.slot[e]
      if s < 0 or s > ent.top then return "snapshot totem out of range" end
      if s > 0 and not (ent.alive[s] and ent.id[s] == elem.id[e] and ent.role[s] == Defs.ROLE_WARD
        and ent.elem[s] == e and ent.spec[s] == sp) then
        return "snapshot totem out of range"
      end
    end
  end
  local load = Sim.checkLoadout(spec, w.header)
  if load then return "snapshot " .. string.sub(load, 8) end
  for c = 1, spec.cardN do
    local card, k = spec.cards[c], w.card.picks[c]
    -- A kit card of the tower's abilities stays owned; a starting slot
    -- card is owned while its ward holds the slot, as any slot card.
    if k < 0 or k > card.maxPicks or (card.kit == 1 and card.ward == 0 and k ~= 1) then
      return "snapshot card out of range"
    end
    -- Tree and Keep cards are the header's loadout.
    if card.treeNode > 0 and k ~= (Sim.ownsNode(spec, w.header, card.treeNode) and 1 or 0) then
      return "snapshot card out of range"
    end
    if card.keepNode > 0 and k ~= w.header.keep[card.keepNode] then return "snapshot card out of range" end
    -- An owned slot card holds its slot, at no more than its top rank; a
    -- card bound to a slot is owned only while a ward holds it.
    if k > 0 and card.ward > 0 and (elem.spec[card.elem] ~= card.ward or elem.rank[card.elem] > card.maxRank) then
      return "snapshot card out of range"
    end
    if k > 0 and card.bound > 0 and elem.spec[card.bound] == 0 then return "snapshot card out of range" end
  end
  -- A live ward of an element is the one its slot holds: a drop replaces
  -- the slot's last one.
  for i = 1, ent.orderN do
    local s = ent.order[i]
    local e = ent.elem[s]
    if ent.role[s] == Defs.ROLE_WARD and e > 0 and (elem.slot[e] ~= s or elem.id[e] ~= ent.id[s]) then
      return "snapshot totem out of range"
    end
  end
  for g = 1, spec.tower.groupN do
    local n = 0
    for c = 1, spec.cardN do
      if w.card.picks[c] > 0 and spec.cards[c].group == g then n = n + 1 end
    end
    if n > spec.tower.groups[g] then return "snapshot card group out of range" end
  end
  if not towerRowsMatch(w) then return "snapshot tower abilities out of range" end
  if not wardRowsFit(w) then return "snapshot ward abilities out of range" end
  local d = w.draft
  if d.open ~= 0 and d.open ~= 1 then return "snapshot draft out of range" end
  -- The uses left are the header's at most, all of them before the first
  -- wave draft; each Banish spent banned one card a draft showed.
  local rMax, bMax = Sim.draftUses(spec, h)
  if d.refresh < 0 or d.refresh > rMax or d.banish < 0 or d.banish > bMax
    or (d.n == 0 and (d.refresh ~= rMax or d.banish ~= bMax)) then
    return "snapshot draft uses out of range"
  end
  local bannedN = 0
  for c = 1, spec.cardN do
    local b = w.card.banned[c]
    if (b ~= 0 and b ~= 1) or (b == 1 and spec.cards[c].hidden ~= 0) then return "snapshot banned out of range" end
    bannedN = bannedN + b
  end
  if bannedN ~= bMax - d.banish then return "snapshot banned out of range" end
  -- Only Skip is offered when no card is eligible, never in the starter draft.
  local lastDraft = spec.waveN - 1
  if w.endless then lastDraft = Endless.enrageWave(spec) - 2 end
  if d.n < 0 or (d.n > 0 and d.n > lastDraft) or (d.open == 0 and d.offerN > 0)
    or (d.open == 1 and d.n == 0 and d.offerN == 0) then
    return "snapshot draft out of range"
  end
  for i = 1, d.offerN do
    local c, rank = d.card[i], d.rank[i]
    if c < 1 or c > spec.cardN or not Sim.Draft.valid(w, c, rank) then return "snapshot offer out of range" end
    for j = 1, i - 1 do
      if spec.cards[d.card[j]].icon == spec.cards[c].icon then return "snapshot offer out of range" end
    end
  end
  -- A queued refresh or banish is one the draft allows; checked once the
  -- offers are.
  for i = 1, q.n do
    local k = q.kind[i]
    if (k == refresh and (q.mask[i] ~= 0 or not Sim.Draft.canRefresh(w)))
      or (k == banish and (q.mask[i] ~= 1 or not Sim.Draft.canBanish(w, q.a[i]))) then
      return "snapshot input out of range"
    end
  end
  return nil
end

-- The class a snapshot names: the string after fmt, sim, content, seed and
-- keystone, decoded by a reader of its own so the checksum is untouched.
local function peekClass(s)
  local pre = newReader(s)
  for _ = 1, 5 do pre:int() end
  return str(pre, nil, MAX_CLASS)
end

-- compile(h, class) returns the compiled content for a header and the
-- class it names, or nil, err.
function Snapshot.read(s, compile)
  if type(s) ~= "string" then return nil, "snapshot is not a string" end
  if len(s) < 3 or sub(s, 1, 2) ~= "KK" then return nil, "not a snapshot" end
  local sink = newReader(s)
  local ok, res, err = pcall(function()
    local h = { fmt = sink:int(), sim = sink:int(), content = sink:int() }
    if h.fmt ~= Sim.FMT then return nil, "unsupported snapshot format" end
    if h.sim ~= Sim.SIM_VERSION then return nil, "snapshot from another simulation version" end
    local spec, cerr = compile(h, peekClass(s))
    if not spec then return nil, cerr end
    local w = World.alloc(spec, h)
    codec(w, sink)
    w.endless = spec.waveN > 0 and Rng.find(w, Rng.SPAWN, spec.waveN + 1) ~= 0
    -- The run's threat and family pair read the seed, which the codec has
    -- just decoded.
    local seed = w.header.seed
    if Int.isInt(seed) and seed >= 1 and seed <= Defs.SEED_MAX then
      w.threat = World.threatOf(spec, seed)
      w.pair = World.pairOf(spec, seed)
    end
    local sum = digest(sink)
    local stored = sink:int()
    local bad = Snapshot.validate(w)
    if bad then return nil, bad end
    if stored ~= sum then return nil, "snapshot checksum mismatch" end
    if sink.pos ~= sink.len + 1 then return nil, "snapshot has trailing data" end
    return w
  end)
  if not ok then return nil, res end
  return res, err
end
