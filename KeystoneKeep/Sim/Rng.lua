local addonName, ns = ...

-- MRG32k3a (L'Ecuyer 1999) with the stream and substream jumps of the
-- RngStreams package. Every step is exact in doubles: products stay below
-- 2^53 and the reductions go through Int.floorMod.

local Sim = ns.Sim
local Int = Sim.Int
local floorDiv = Int.floorDiv
local floorMod = Int.floorMod

local Rng = {}
Sim.Rng = Rng

local M1, M2 = 4294967087, 4294944443
local A12, A13N = 1403580, 810728
local A21, A23N = 527612, 1370589
Rng.M1, Rng.M2 = M1, M2

-- Purposes. A run owns eight consecutive RngStreams streams, one per purpose
-- (the eighth is reserved); the index within a purpose selects a substream
-- (2^76 draws apart). Crits and procs draw from their own streams, so a crit
-- roll never shifts a proc roll.
Rng.SPAWN, Rng.DRAFT, Rng.AFFIX, Rng.COMBAT = 1, 2, 3, 4
Rng.CRIT, Rng.PROC, Rng.PICK = 5, 6, 7
Rng.PURPOSES = 8
Rng.MAX_STREAMS = 256
Rng.MAX_BELOW = 2097152

-- Transition matrices raised to 2^76 and 2^127, row-major, from RngStreams.
Rng.A1P76 = {
  82758667, 1871391091, 4127413238,
  3672831523, 69195019, 1871391091,
  3672091415, 3528743235, 69195019,
}
Rng.A2P76 = {
  1511326704, 3759209742, 1610795712,
  4292754251, 1511326704, 3889917532,
  3859662829, 4292754251, 3708466080,
}
Rng.A1P127 = {
  2427906178, 3580155704, 949770784,
  226153695, 1230515664, 3580155704,
  1988835001, 986791581, 1230515664,
}
Rng.A2P127 = {
  1464411153, 277697599, 1610723613,
  32183930, 1464411153, 1022607788,
  2824425944, 32183930, 2093834863,
}
Rng.A1 = { 0, 1, 0, 0, 0, 1, M1 - A13N, A12, 0 }
Rng.A2 = { 0, 1, 0, 0, 0, 1, M2 - A23N, 0, A21 }

-- Advances the six words at s[off + 1 .. off + 6]; returns z in [1, M1].
function Rng.nextZ(s, off)
  local p1 = floorMod(A12 * s[off + 2] - A13N * s[off + 1], M1)
  s[off + 1] = s[off + 2]
  s[off + 2] = s[off + 3]
  s[off + 3] = p1
  local p2 = floorMod(A21 * s[off + 6] - A23N * s[off + 4], M2)
  s[off + 4] = s[off + 5]
  s[off + 5] = s[off + 6]
  s[off + 6] = p2
  if p1 > p2 then return p1 - p2 end
  return p1 - p2 + M1
end
local nextZ = Rng.nextZ

-- (a * b) mod m for 0 <= a, b < 2^32, split so no product reaches 2^49.
local function mulMod(a, b, m)
  local ah = floorDiv(a, 65536)
  local al = a - ah * 65536
  local t = floorMod(ah * b, m)
  return floorMod(t * 65536 + al * b, m)
end
Rng.mulMod = mulMod

function Rng.matMul(a, b, m)
  local c = {}
  for i = 0, 2 do
    for j = 1, 3 do
      local v = 0
      for k = 1, 3 do
        v = floorMod(v + mulMod(a[i * 3 + k], b[(k - 1) * 3 + j], m), m)
      end
      c[i * 3 + j] = v
    end
  end
  return c
end

function Rng.matVec(a, v, m)
  local r = {}
  for i = 0, 2 do
    local acc = 0
    for k = 1, 3 do
      acc = floorMod(acc + mulMod(a[i * 3 + k], v[k], m), m)
    end
    r[i + 1] = acc
  end
  return r
end

function Rng.matPow(a, n, m)
  local result = { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
  local base = a
  while n > 0 do
    local half = floorDiv(n, 2)
    if n - half * 2 == 1 then result = Rng.matMul(result, base, m) end
    base = Rng.matMul(base, base, m)
    n = half
  end
  return result
end

-- Six words jumped ahead by `streams` * 2^127 + `substreams` * 2^76 steps.
function Rng.jump(words, streams, substreams)
  local v1 = { words[1], words[2], words[3] }
  local v2 = { words[4], words[5], words[6] }
  if streams > 0 then
    v1 = Rng.matVec(Rng.matPow(Rng.A1P127, streams, M1), v1, M1)
    v2 = Rng.matVec(Rng.matPow(Rng.A2P127, streams, M2), v2, M2)
  end
  if substreams > 0 then
    v1 = Rng.matVec(Rng.matPow(Rng.A1P76, substreams, M1), v1, M1)
    v2 = Rng.matVec(Rng.matPow(Rng.A2P76, substreams, M2), v2, M2)
  end
  return { v1[1], v1[2], v1[3], v2[1], v2[2], v2[3] }
end

local DEFAULT_SEED = { 12345, 12345, 12345, 12345, 12345, 12345 }

-- Run seed s owns RngStreams streams 8s .. 8s + 7 from the package default
-- seed, so runs never share a stream and nearby seeds are unrelated.
-- The words of stream 8s, the first the run owns.
function Rng.firstWords(seed)
  return Rng.jump(DEFAULT_SEED, seed * Rng.PURPOSES, 0)
end

-- first: optional, Rng.firstWords(seed). The jump to stream 8s costs about
-- 34 matrix squarings, and a run adds dozens of streams; jumps of one
-- matrix commute and are exact, so the words are the same either way.
function Rng.streamWords(seed, purpose, index, first)
  return Rng.jump(first or Rng.firstWords(seed), purpose - 1, index)
end

function Rng.newState()
  return { n = 0, purpose = {}, index = {}, s = {} }
end

-- Not for use inside step(): creating a stream allocates. first: optional,
-- Rng.firstWords(world.header.seed), as for streamWords.
function Rng.addStream(world, purpose, index, first)
  local r = world.rng
  if Rng.find(world, purpose, index) ~= 0 then error("duplicate stream", 2) end
  if r.n >= Rng.MAX_STREAMS then error("too many streams", 2) end
  local w = Rng.streamWords(world.header.seed, purpose, index, first)
  local n = r.n + 1
  r.n = n
  r.purpose[n] = purpose
  r.index[n] = index
  local off = (n - 1) * 6
  for i = 1, 6 do r.s[off + i] = w[i] end
  return n
end

function Rng.find(world, purpose, index)
  local r = world.rng
  for h = 1, r.n do
    if r.purpose[h] == purpose and r.index[h] == index then return h end
  end
  return 0
end

-- Uniform integer in [0, n), exact for 1 <= n <= 2^21.
function Rng.below(world, h, n)
  local z = nextZ(world.rng.s, (h - 1) * 6)
  return floorDiv((z - 1) * n, M1)
end

-- A roll that succeeds with chance bp out of 10000. Draws only when the
-- outcome is uncertain, so a forced or impossible roll leaves the stream as
-- it is.
function Rng.roll(world, h, bp)
  if bp <= 0 then return false end
  if bp >= 10000 then return true end
  return Rng.below(world, h, 10000) < bp
end
