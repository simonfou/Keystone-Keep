local addonName, ns = ...

-- Integer arithmetic for the simulation. Every value is an integer-valued
-- double below 2^53 in magnitude; the helpers below are the only place where
-- "/" appears, and each result is corrected so it is exact.

local Int = {}
ns.Sim.Int = Int

local floor = math.floor
local sqrt = math.sqrt
local byte = string.byte
local len = string.len

local MAX_SAFE = 9007199254740991
Int.MAX_SAFE = MAX_SAFE
Int.MAX_STORED = 2147483647

function Int.isInt(v)
  return type(v) == "number" and v >= -MAX_SAFE and v <= MAX_SAFE and floor(v) == v
end

-- floor(a / b). The float quotient is off by at most one for |a| < 2^52,
-- so a single correction step makes it exact.
function Int.floorDiv(a, b)
  if b == 0 then error("division by zero", 2) end
  local q = floor(a / b)
  local r = a - q * b
  if b > 0 then
    if r < 0 then q = q - 1 elseif r >= b then q = q + 1 end
  else
    if r > 0 then q = q - 1 elseif r <= b then q = q + 1 end
  end
  return q
end
local floorDiv = Int.floorDiv

-- a - floorDiv(a, m) * m: in [0, m) for m > 0.
function Int.floorMod(a, m)
  return a - floorDiv(a, m) * m
end

-- Largest r with r * r <= n, for 0 <= n < 2^53. sqrt is correctly rounded,
-- and the loops fix the last unit.
function Int.isqrt(n)
  if n < 0 then error("isqrt of a negative number", 2) end
  local r = floor(sqrt(n))
  while r * r > n do r = r - 1 end
  while (r + 1) * (r + 1) <= n do r = r + 1 end
  return r
end

function Int.clamp(v, lo, hi)
  if v < lo then return lo end
  if v > hi then return hi end
  return v
end

-- True when the power-of-two bit is set in mask (both non-negative).
function Int.hasBit(mask, bit)
  local q = floorDiv(mask, bit)
  return q - floorDiv(q, 2) * 2 == 1
end

-- Bitwise or of two masks below 2^30.
function Int.bitOr(a, b)
  local out, bit = 0, 1
  while bit <= a or bit <= b do
    local q = floorDiv(a, bit)
    if q - floorDiv(q, 2) * 2 == 1 then
      out = out + bit
    else
      q = floorDiv(b, bit)
      if q - floorDiv(q, 2) * 2 == 1 then out = out + bit end
    end
    bit = bit * 2
  end
  return out
end

-- floor(a * bp / 10000): a value scaled by basis points.
function Int.bp(a, bp)
  return floorDiv(a * bp, 10000)
end

-- Byte-wise string order; the "<" operator on strings follows the locale.
function Int.byteLess(a, b)
  local la, lb = len(a), len(b)
  local n = la
  if lb < n then n = lb end
  for i = 1, n do
    local ca, cb = byte(a, i), byte(b, i)
    if ca ~= cb then return ca < cb end
  end
  return la < lb
end
local byteLess = Int.byteLess

local function keyLess(a, b)
  local ta, tb = type(a), type(b)
  if ta ~= tb then return ta == "number" end
  if ta == "number" then return a < b end
  return byteLess(a, b)
end

-- The only use of pairs in the simulation: keys come back in a fixed order,
-- integers ascending first, then strings in byte order. A key of another
-- kind raises; given odd, a list, it goes there instead, in no fixed order,
-- and the third result counts them.
function Int.sortedKeys(t, odd)
  local keys, n, oddN = {}, 0, 0
  for k in pairs(t) do
    local tk = type(k)
    if tk == "string" or (tk == "number" and Int.isInt(k)) then
      n = n + 1
      keys[n] = k
    elseif odd then
      oddN = oddN + 1
      odd[oddN] = k
    elseif tk == "number" then
      error("non-integer key", 2)
    else
      error("unsupported key type " .. tk, 2)
    end
  end
  table.sort(keys, keyLess)
  return keys, n, oddN
end

-- Two-lane checksum over a stream of integers. Each lane is a multiplicative
-- hash modulo a prime below 2^31, so every intermediate stays below 2^48.
local P1, G1 = 2147483647, 48271
local P2, G2 = 2147483629, 40692
Int.HASH_P1, Int.HASH_G1, Int.HASH_P2, Int.HASH_G2 = P1, G1, P2, G2

function Int.hashStep1(h, v)
  return Int.floorMod(h * G1 + Int.floorMod(v, P1) + 1, P1)
end

function Int.hashStep2(h, v)
  return Int.floorMod(h * G2 + Int.floorMod(v, P2) + 3, P2)
end

-- hashStep1(h1, v) and hashStep2(h2, v) in one call, for lanes as those
-- return them (0 <= h < P), and nil when v is not an integer (Int.isInt).
-- The content hash runs it on each of a class set's 80,000 or so integers
-- in the frame that first opens the window, so it calls no helper on the
-- common path: v in [0, P2) is its own residue in both lanes, and a lane's
-- sum stays below 2^48, where the float quotient's floor is exact, so "%"
-- (a - floor(a / m) * m) gives floorMod's number. The two corrections are
-- floorDiv's own step, for a sum past that bound.
function Int.hashSteps(h1, h2, v)
  if type(v) ~= "number" or v < -MAX_SAFE or v > MAX_SAFE or v % 1 ~= 0 then return nil end
  local m1, m2 = v, v
  if v < 0 or v >= P2 then m1, m2 = Int.floorMod(v, P1), Int.floorMod(v, P2) end
  local a, b = h1 * G1 + m1 + 1, h2 * G2 + m2 + 3
  local s1, s2 = a % P1, b % P2
  if s1 < 0 then s1 = s1 + P1 elseif s1 >= P1 then s1 = s1 - P1 end
  if s2 < 0 then s2 = s2 + P2 elseif s2 >= P2 then s2 = s2 - P2 end
  return s1, s2
end

-- Combines both lanes into one integer below 2^52.
function Int.hashJoin(h1, h2)
  return h1 * 2097152 + Int.floorMod(h2, 2097152)
end

-- The direction (0..255) whose unit vector points closest to (dx, dy),
-- the lower one on ties; 0 for (0, 0).
function Int.rayOf(dx, dy)
  local best, top = 0, Int.UX[1] * dx + Int.UY[1] * dy
  for k = 2, 256 do
    local dot = Int.UX[k] * dx + Int.UY[k] * dy
    if dot > top then best, top = k - 1, dot end
  end
  return best
end

-- Generated by tools/gen_unitvec.lua; entry k + 1 is direction k.
Int.UNIT = 65536
Int.UX = {
  65536, 65516, 65457, 65358, 65220, 65043, 64827, 64571,
  64277, 63944, 63572, 63162, 62714, 62228, 61705, 61145,
  60547, 59914, 59244, 58538, 57798, 57022, 56212, 55368,
  54491, 53581, 52639, 51665, 50660, 49624, 48559, 47464,
  46341, 45190, 44011, 42806, 41576, 40320, 39040, 37736,
  36410, 35062, 33692, 32303, 30893, 29466, 28020, 26558,
  25080, 23586, 22078, 20557, 19024, 17479, 15924, 14359,
  12785, 11204, 9616, 8022, 6424, 4821, 3216, 1608,
  0, -1608, -3216, -4821, -6424, -8022, -9616, -11204,
  -12785, -14359, -15924, -17479, -19024, -20557, -22078, -23586,
  -25080, -26558, -28020, -29466, -30893, -32303, -33692, -35062,
  -36410, -37736, -39040, -40320, -41576, -42806, -44011, -45190,
  -46341, -47464, -48559, -49624, -50660, -51665, -52639, -53581,
  -54491, -55368, -56212, -57022, -57798, -58538, -59244, -59914,
  -60547, -61145, -61705, -62228, -62714, -63162, -63572, -63944,
  -64277, -64571, -64827, -65043, -65220, -65358, -65457, -65516,
  -65536, -65516, -65457, -65358, -65220, -65043, -64827, -64571,
  -64277, -63944, -63572, -63162, -62714, -62228, -61705, -61145,
  -60547, -59914, -59244, -58538, -57798, -57022, -56212, -55368,
  -54491, -53581, -52639, -51665, -50660, -49624, -48559, -47464,
  -46341, -45190, -44011, -42806, -41576, -40320, -39040, -37736,
  -36410, -35062, -33692, -32303, -30893, -29466, -28020, -26558,
  -25080, -23586, -22078, -20557, -19024, -17479, -15924, -14359,
  -12785, -11204, -9616, -8022, -6424, -4821, -3216, -1608,
  0, 1608, 3216, 4821, 6424, 8022, 9616, 11204,
  12785, 14359, 15924, 17479, 19024, 20557, 22078, 23586,
  25080, 26558, 28020, 29466, 30893, 32303, 33692, 35062,
  36410, 37736, 39040, 40320, 41576, 42806, 44011, 45190,
  46341, 47464, 48559, 49624, 50660, 51665, 52639, 53581,
  54491, 55368, 56212, 57022, 57798, 58538, 59244, 59914,
  60547, 61145, 61705, 62228, 62714, 63162, 63572, 63944,
  64277, 64571, 64827, 65043, 65220, 65358, 65457, 65516,
}
Int.UY = {
  0, 1608, 3216, 4821, 6424, 8022, 9616, 11204,
  12785, 14359, 15924, 17479, 19024, 20557, 22078, 23586,
  25080, 26558, 28020, 29466, 30893, 32303, 33692, 35062,
  36410, 37736, 39040, 40320, 41576, 42806, 44011, 45190,
  46341, 47464, 48559, 49624, 50660, 51665, 52639, 53581,
  54491, 55368, 56212, 57022, 57798, 58538, 59244, 59914,
  60547, 61145, 61705, 62228, 62714, 63162, 63572, 63944,
  64277, 64571, 64827, 65043, 65220, 65358, 65457, 65516,
  65536, 65516, 65457, 65358, 65220, 65043, 64827, 64571,
  64277, 63944, 63572, 63162, 62714, 62228, 61705, 61145,
  60547, 59914, 59244, 58538, 57798, 57022, 56212, 55368,
  54491, 53581, 52639, 51665, 50660, 49624, 48559, 47464,
  46341, 45190, 44011, 42806, 41576, 40320, 39040, 37736,
  36410, 35062, 33692, 32303, 30893, 29466, 28020, 26558,
  25080, 23586, 22078, 20557, 19024, 17479, 15924, 14359,
  12785, 11204, 9616, 8022, 6424, 4821, 3216, 1608,
  0, -1608, -3216, -4821, -6424, -8022, -9616, -11204,
  -12785, -14359, -15924, -17479, -19024, -20557, -22078, -23586,
  -25080, -26558, -28020, -29466, -30893, -32303, -33692, -35062,
  -36410, -37736, -39040, -40320, -41576, -42806, -44011, -45190,
  -46341, -47464, -48559, -49624, -50660, -51665, -52639, -53581,
  -54491, -55368, -56212, -57022, -57798, -58538, -59244, -59914,
  -60547, -61145, -61705, -62228, -62714, -63162, -63572, -63944,
  -64277, -64571, -64827, -65043, -65220, -65358, -65457, -65516,
  -65536, -65516, -65457, -65358, -65220, -65043, -64827, -64571,
  -64277, -63944, -63572, -63162, -62714, -62228, -61705, -61145,
  -60547, -59914, -59244, -58538, -57798, -57022, -56212, -55368,
  -54491, -53581, -52639, -51665, -50660, -49624, -48559, -47464,
  -46341, -45190, -44011, -42806, -41576, -40320, -39040, -37736,
  -36410, -35062, -33692, -32303, -30893, -29466, -28020, -26558,
  -25080, -23586, -22078, -20557, -19024, -17479, -15924, -14359,
  -12785, -11204, -9616, -8022, -6424, -4821, -3216, -1608,
}
