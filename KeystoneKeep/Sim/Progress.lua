local addonName, ns = ...

-- Progress between runs: milestone points, the class trees and the Keep,
-- unlocked keystone levels, and the header a new run starts from. It reads
-- and writes the saved profile only; no step of a run depends on it.
--
-- profile = {
--   classes = { [class] = { unlocked, best, claimed = { [level] = bits },
--                           nodes, ult, bonus } },
--   keep = { ranks = { [id] = rank }, bonus },
-- }
-- unlocked is the highest keystone level open to the class, best its
-- highest win (0: none), nodes the tree nodes bought (the sum of
-- 2^(id - 1)), ult the node whose ultimate the next run takes, bonus
-- points granted outside runs. Keep ranks are keyed by Keep node id, so
-- they stay on their node when the content adds or moves one. Functions
-- that take a Keep node take its index into spec.keep.
--
-- A milestone (waves 5, 10 and 15 survived, and the win) pays one class
-- point and one Keep point, once per class and keystone level. A win opens
-- the next level. A run spends at most rules.pointsPerLevel class points
-- per keystone level, and Keep points up to as many per level of the run's
-- level or, when higher, of the highest level at which any class has
-- claimed a milestone; points beyond either cap stay banked. Under the
-- class cap a run takes the chosen ultimate's node first, then the
-- placeable's, then the rest in tree order. Respec is free.

local Sim = ns.Sim
local Int = Sim.Int

local Progress = {}
Sim.Progress = Progress

-- Milestone bits: waves 5, 10 and 15 survived, then the win.
Progress.MILESTONES = { 5, 10, 15 }
Progress.MILESTONE_N = 3
Progress.WIN = 8
local BITS = { 1, 2, 4, 8 }
local LEVEL_MAX = Sim.Defs.KEYSTONE_MAX

local function natural(v, max)
  return Int.isInt(v) and v >= 0 and v <= max
end

-- The table's keys in order, or nil when one cannot be sorted.
local function keysOf(t)
  local ok, keys, n = pcall(Int.sortedKeys, t)
  if not ok then return nil, 0 end
  return keys, n
end

local function loadClass(c)
  if not natural(c.unlocked, LEVEL_MAX) or c.unlocked < 1 then c.unlocked = 1 end
  if not natural(c.best, LEVEL_MAX) then c.best = 0 end
  if not natural(c.nodes, 1073741823) then c.nodes = 0 end
  if not natural(c.ult, 30) then c.ult = 0 end
  if not natural(c.bonus, 100000) then c.bonus = 0 end
  local claimed = {}
  if type(c.claimed) == "table" then
    local keys, n = keysOf(c.claimed)
    for i = 1, n do
      local k = keys[i]
      if natural(k, LEVEL_MAX) and k >= 1 and natural(c.claimed[k], 15) then claimed[k] = c.claimed[k] end
    end
  end
  c.claimed = claimed
end

-- The saved profile, made whole: a missing or malformed part starts over.
function Progress.load(p)
  if type(p) ~= "table" then p = {} end
  if type(p.classes) ~= "table" or not keysOf(p.classes) then p.classes = {} end
  local keys, n = keysOf(p.classes)
  for i = 1, n do
    local k = keys[i]
    local c = p.classes[k]
    if type(k) ~= "string" or type(c) ~= "table" then
      p.classes[k] = nil
    else
      loadClass(c)
    end
  end
  if type(p.keep) ~= "table" then p.keep = {} end
  local ranks = {}
  if type(p.keep.ranks) == "table" then
    local rk, rn = keysOf(p.keep.ranks)
    for i = 1, rn do
      local k = rk[i]
      if natural(k, Sim.Defs.NODE_MAX) and k >= 1 and natural(p.keep.ranks[k], 10) then ranks[k] = p.keep.ranks[k] end
    end
  end
  p.keep.ranks = ranks
  if not natural(p.keep.bonus, 100000) then p.keep.bonus = 0 end
  return p
end

-- The class's state, created on first use.
function Progress.class(p, class)
  local c = p.classes[class]
  if not c then
    c = { unlocked = 1, best = 0, claimed = {}, nodes = 0, ult = 0, bonus = 0 }
    p.classes[class] = c
  end
  return c
end

local function bitCount(v)
  local n = 0
  for i = 1, 4 do
    if Int.hasBit(v, BITS[i]) then n = n + 1 end
  end
  return n
end

-- Class points a class has earned, and the highest level it claimed a
-- milestone at.
local function classEarned(c)
  local keys, n = keysOf(c.claimed)
  local total, top = c.bonus, 0
  for i = 1, n do
    local bits = c.claimed[keys[i]]
    total = total + bitCount(bits)
    if bits > 0 and keys[i] > top then top = keys[i] end
  end
  return total, top
end

-- Class points the class has earned and spent.
function Progress.points(spec, p, class)
  local c = Progress.class(p, class)
  local earned = classEarned(c)
  local spent = 0
  for i = 1, spec.nodeN do
    if Int.hasBit(c.nodes, spec.nodes[i].bit) then spent = spent + spec.nodes[i].cost end
  end
  return earned, spent
end

-- The rank bought of Keep node i.
function Progress.keepRank(spec, p, i)
  return p.keep.ranks[spec.keep[i].id] or 0
end

-- Keep points earned (every class's milestones) and spent, and the
-- highest level any class claimed a milestone at.
function Progress.keepPoints(spec, p)
  local earned, top = p.keep.bonus, 0
  local keys, n = keysOf(p.classes)
  for i = 1, n do
    local e, t = classEarned(p.classes[keys[i]])
    earned = earned + e - p.classes[keys[i]].bonus
    if t > top then top = t end
  end
  local spent = 0
  for i = 1, spec.keepN do spent = spent + Progress.keepRank(spec, p, i) * spec.keep[i].cost end
  return earned, spent, top
end

-- The wave a claim on world counts as in progress: its wave, or the next
-- one while the draft after a wave is open, since that wave is survived.
function Progress.waveOf(world)
  local d = world.draft
  if d.open == 1 and d.n > 0 then return world.wave + 1 end
  return world.wave
end

-- Claims the milestones a run at keystone level has reached: wave is the
-- wave in progress (Progress.waveOf), won whether the run is won. Returns
-- the class points it paid (the Keep is paid as many).
function Progress.claim(p, class, level, wave, won)
  local c = Progress.class(p, class)
  local bits = c.claimed[level] or 0
  local paid = 0
  for i = 1, Progress.MILESTONE_N do
    local b = BITS[i]
    if (wave > Progress.MILESTONES[i] or won) and not Int.hasBit(bits, b) then
      bits = bits + b
      paid = paid + 1
    end
  end
  if won and not Int.hasBit(bits, Progress.WIN) then
    bits = bits + Progress.WIN
    paid = paid + 1
  end
  c.claimed[level] = bits
  if won then
    if level >= c.unlocked and level < LEVEL_MAX then c.unlocked = level + 1 end
    if level > c.best then c.best = level end
  end
  return paid
end

-- Whether the class owns tree node i (an index into spec.nodes).
function Progress.owns(spec, c, i)
  return Int.hasBit(c.nodes, spec.nodes[i].bit)
end

local function afterMet(spec, nodes, i)
  local node = spec.nodes[i]
  if node.afterN == 0 then return true end
  for k = 1, node.afterN do
    if Int.hasBit(nodes, spec.nodes[node.after[k]].bit) then return true end
  end
  return false
end

-- Why node i cannot be bought now, or nil.
function Progress.whyNot(spec, p, class, i)
  local c = Progress.class(p, class)
  if Progress.owns(spec, c, i) then return "owned" end
  if not afterMet(spec, c.nodes, i) then return "after" end
  local earned, spent = Progress.points(spec, p, class)
  if earned - spent < spec.nodes[i].cost then return "points" end
  return nil
end

-- Buys node i. Returns true if it did. A first ultimate becomes the
-- class's choice.
function Progress.buy(spec, p, class, i)
  if Progress.whyNot(spec, p, class, i) then return false end
  local c = Progress.class(p, class)
  c.nodes = c.nodes + spec.nodes[i].bit
  if c.ult == 0 and spec.nodes[i].ultimate > 0 then c.ult = spec.nodes[i].id end
  return true
end

-- Chooses the owned ultimate node with this id for the next runs.
function Progress.chooseUltimate(spec, p, class, id)
  local c = Progress.class(p, class)
  local i = spec.nodeIndex[id]
  if not i or spec.nodes[i].ultimate == 0 or not Progress.owns(spec, c, i) then return false end
  c.ult = id
  return true
end

-- Refunds every node of the class tree.
function Progress.respec(p, class)
  local c = Progress.class(p, class)
  c.nodes = 0
  c.ult = 0
end

-- Why Keep node i cannot take another rank, or nil.
function Progress.whyNotKeep(spec, p, i)
  if Progress.keepRank(spec, p, i) >= spec.keep[i].ranks then return "max" end
  local earned, spent = Progress.keepPoints(spec, p)
  if earned - spent < spec.keep[i].cost then return "points" end
  return nil
end

function Progress.buyKeep(spec, p, i)
  if Progress.whyNotKeep(spec, p, i) then return false end
  p.keep.ranks[spec.keep[i].id] = Progress.keepRank(spec, p, i) + 1
  return true
end

function Progress.respecKeep(p)
  p.keep.ranks = {}
end

-- Fits the class and the Keep to the content and to the points they
-- earned, for a profile edited by hand or content whose costs went up:
-- drops node bits the tree lacks, nodes owned without one they come after,
-- and Keep ranks of nodes it lacks or past their maximum, then the last
-- nodes in tree order while the class spent more than it earned, and the
-- last Keep ranks while the Keep did.
-- An ultimate that is no longer owned falls back to the first owned one.
-- Returns true if it changed anything.
function Progress.repair(spec, p, class)
  local c = Progress.class(p, class)
  local before, ultBefore, ranksBefore = c.nodes, c.ult, {}
  local keys, n = keysOf(p.keep.ranks)
  for i = 1, n do ranksBefore[keys[i]] = p.keep.ranks[keys[i]] end
  local known = 0
  for i = 1, spec.nodeN do
    if Progress.owns(spec, c, i) then known = known + spec.nodes[i].bit end
  end
  c.nodes = known
  -- A node owned without one it comes after (content that moved it): a
  -- run never takes it, so its points come back.
  for i = 1, spec.nodeN do
    if Progress.owns(spec, c, i) and not afterMet(spec, c.nodes, i) then c.nodes = c.nodes - spec.nodes[i].bit end
  end
  local earned, spent = Progress.points(spec, p, class)
  for i = spec.nodeN, 1, -1 do
    if spent <= earned then break end
    if Progress.owns(spec, c, i) then
      c.nodes = c.nodes - spec.nodes[i].bit
      spent = spent - spec.nodes[i].cost
    end
  end
  local u = spec.nodeIndex[c.ult]
  if c.ult ~= 0 and not (u and spec.nodes[u].ultimate > 0 and Progress.owns(spec, c, u)) then
    c.ult = 0
    for i = 1, spec.nodeN do
      if c.ult == 0 and spec.nodes[i].ultimate > 0 and Progress.owns(spec, c, i) then c.ult = spec.nodes[i].id end
    end
  end
  local ranks = {}
  for i = 1, spec.keepN do
    local k = spec.keep[i]
    local r = p.keep.ranks[k.id]
    if r then ranks[k.id] = r > k.ranks and k.ranks or r end
  end
  p.keep.ranks = ranks
  local kEarned, kSpent = Progress.keepPoints(spec, p)
  for i = spec.keepN, 1, -1 do
    local k = spec.keep[i]
    while kSpent > kEarned and (ranks[k.id] or 0) > 0 do
      ranks[k.id] = ranks[k.id] - 1
      kSpent = kSpent - k.cost
    end
  end
  local changed = c.nodes ~= before or c.ult ~= ultBefore
  for i = 1, n do
    if ranks[keys[i]] ~= ranksBefore[keys[i]] then changed = true end
  end
  return changed
end

-- Points granted outside runs, for testing: as many class and Keep points.
function Progress.grant(p, class, n)
  local c = Progress.class(p, class)
  c.bonus = Int.clamp(c.bonus + n, 0, 100000)
  p.keep.bonus = Int.clamp(p.keep.bonus + n, 0, 100000)
end

-- Opens the class's keystone levels up to level, for testing.
function Progress.unlock(p, class, level)
  local c = Progress.class(p, class)
  level = Int.clamp(level, 1, LEVEL_MAX)
  if level > c.unlocked then c.unlocked = level end
end

-- The bits and cost of taking owned node i on top of nodes: i itself and,
-- when no node it follows is taken, the cheapest owned chain to one (the
-- first on a tie). nil when no owned chain leads to it. A node follows
-- only earlier nodes, so a chain never repeats one.
local function chain(spec, c, nodes, i)
  local node = spec.nodes[i]
  if Int.hasBit(nodes, node.bit) then return 0, 0 end
  if not Progress.owns(spec, c, i) then return nil end
  if afterMet(spec, nodes, i) then return node.bit, node.cost end
  local bits, cost
  for k = 1, node.afterN do
    local b, n = chain(spec, c, nodes, node.after[k])
    if b and (not cost or n < cost) then bits, cost = b, n end
  end
  if not bits then return nil end
  return bits + node.bit, cost + node.cost
end

-- The header of a new run at keystone level. Nodes: the chosen ultimate's
-- node, then the placeable's, then the rest in tree order, each with the
-- chain it needs while the whole fits the level's class-point cap. The
-- ultimate: the chosen one when its node is taken, else the first taken
-- node's. Keep ranks, in order, while they fit the Keep cap.
function Progress.header(spec, p, class, level, seed)
  local c = Progress.class(p, class)
  local nodes, cost = 0, 0
  local cap = spec.pointsPerLevel * level
  local function take(i)
    local bits, n = chain(spec, c, nodes, i)
    if bits and bits > 0 and (spec.pointsPerLevel == 0 or cost + n <= cap) then
      nodes = nodes + bits
      cost = cost + n
    end
  end
  local u = spec.nodeIndex[c.ult]
  if u and spec.nodes[u].ultimate > 0 then take(u) end
  for i = 1, spec.nodeN do
    if spec.nodes[i].placeable == 1 then take(i) end
  end
  for i = 1, spec.nodeN do take(i) end
  local ult = 0
  if u and spec.nodes[u].ultimate > 0 and Int.hasBit(nodes, spec.nodes[u].bit) then ult = c.ult end
  for i = 1, spec.nodeN do
    local node = spec.nodes[i]
    if ult == 0 and node.ultimate > 0 and Int.hasBit(nodes, node.bit) then ult = node.id end
  end
  local _, _, top = Progress.keepPoints(spec, p)
  local keepCap = spec.pointsPerLevel * (top > level and top or level)
  local keep, used = {}, 0
  for i = 1, spec.keepN do
    local r = 0
    local want = Progress.keepRank(spec, p, i)
    while r < want and r < spec.keep[i].ranks
      and (spec.pointsPerLevel == 0 or used + spec.keep[i].cost <= keepCap) do
      r = r + 1
      used = used + spec.keep[i].cost
    end
    keep[i] = r
  end
  return { seed = seed, keystone = level, class = class, nodes = nodes, keep = keep, ult = ult }
end

return Progress
