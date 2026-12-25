local addonName, ns = ...

-- Repairs the saved tables of Sim.Progress and Sim.Records in place, one
-- entry at a time. Each function takes the malformed part out and returns
-- dropped with that part added: a table shaped like the one it came from
-- that holds only what was taken out, or nil while nothing was. The addon
-- keeps it in the saved data (Core/Namespace.lua, setAside).

local Sim = ns.Sim
local Int = Sim.Int

local Saved = {}
Sim.Saved = Saved

function Saved.whole(v, min, max)
  return Int.isInt(v) and v >= min and v <= max
end

function Saved.drop(dropped, key, v)
  if v == nil then return dropped end
  dropped = dropped or {}
  dropped[key] = v
  return dropped
end

-- Makes t[key] a whole number from min to max, else fallback.
function Saved.number(dropped, t, key, min, max, fallback)
  local v = t[key]
  if Saved.whole(v, min, max) then return dropped end
  t[key] = fallback
  return Saved.drop(dropped, key, v)
end

-- Makes t[key] a table that holds sound entries only. sound(k, v) returns
-- whether entry k stays and, when it repaired v in place, what it took out
-- of it. An entry whose key cannot be sorted goes without asking.
function Saved.map(dropped, t, key, sound)
  local m = t[key]
  if type(m) ~= "table" then
    t[key] = {}
    return Saved.drop(dropped, key, m)
  end
  local out
  local odd = {}
  local keys, n, oddN = Int.sortedKeys(m, odd)
  for i = 1, oddN do
    out = Saved.drop(out, odd[i], m[odd[i]])
    m[odd[i]] = nil
  end
  for i = 1, n do
    local k = keys[i]
    local stays, part = sound(k, m[k])
    if stays then
      out = Saved.drop(out, k, part)
    else
      out = Saved.drop(out, k, m[k])
      m[k] = nil
    end
  end
  return Saved.drop(dropped, key, out)
end
