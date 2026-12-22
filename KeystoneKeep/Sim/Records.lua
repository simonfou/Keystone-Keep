local addonName, ns = ...

-- Records between runs: each class's best win, kept whole enough to play
-- it again, and the last runs played. It reads and writes the saved
-- records only; no step of a run depends on it.
--
-- A record is a string in the snapshot's text format (Sim.Snapshot) that
-- opens with "KR": fmt, sim and content, the header the run started from
-- (seed, keystone, class, nodes, ult, the Keep ranks), how it ended
-- (status, wave, tick and the world's hash), its input log, then the
-- checksum of every integer before it. Its sim and content are its rules
-- version: a record plays again only under the simulation version and the
-- class content it was played on.
--
-- store = {
--   best = { [class] = { s = record, verdict = "verified" | "differs" | nil } },
--   endless = { [class] = { s = record, verdict = ... } },
--   recent = { { class, keystone, status, wave, sim, endless }, ... },
-- }
-- verdict is what playing the record again found, kept once found; nil
-- until then. endless holds each class's best Endless run (Sim.Endless),
-- ranked by keystone then wave: the whole run, its win and the Endless
-- after it, which always ends lost. recent lists the last RECENT_MAX
-- runs that ended, newest first, an Endless run's with endless true (nil
-- for any other).

local Sim = ns.Sim
local Int = Sim.Int
local World = Sim.World
local Step = Sim.Step
local Snapshot = Sim.Snapshot
local Defs = Sim.Defs
local count, str, enum = Snapshot.count, Snapshot.str, Snapshot.enum
local len, sub = string.len, string.sub

local Records = {}
Sim.Records = Records

Records.FMT = 1
Records.RECENT_MAX = 5
Records.VERIFIED = "verified"
Records.DIFFERS = "differs"

local VERIFIED, DIFFERS = Records.VERIFIED, Records.DIFFERS
local MAX_CLASS = 32
local MAX_KEEP = 64
local MAX_WAVE = 1000
local MAX_TICK = 100000000
local MAX_LOG = 1000000
-- A saved record longer than this is no record the game wrote.
local MAX_TEXT = 4000000

local function newLog()
  return { n = 0, tick = {}, kind = {}, mask = {}, a = {}, b = {} }
end

-- The order here is the record format: changing it requires a new FMT.
local function codec(r, sink)
  r.fmt = sink:int(r.fmt)
  if r.fmt ~= Records.FMT then error("unsupported record format", 0) end
  r.sim = sink:int(r.sim)
  r.content = sink:int(r.content)
  r.seed = sink:int(r.seed)
  r.keystone = count(sink, r.keystone, Defs.KEYSTONE_MAX)
  r.class = str(sink, r.class, MAX_CLASS)
  r.nodes = sink:int(r.nodes)
  r.ult = sink:int(r.ult)
  r.keepN = count(sink, r.keepN, MAX_KEEP)
  for i = 1, r.keepN do r.keep[i] = sink:int(r.keep[i]) end
  r.status = enum(sink, r.status, World.STATUS_CODE, World.STATUS_NAME, 4)
  if r.status ~= "won" and r.status ~= "lost" then error("record of a run that did not end", 0) end
  r.wave = count(sink, r.wave, MAX_WAVE)
  r.tick = count(sink, r.tick, MAX_TICK)
  r.hash = sink:int(r.hash)
  local log = r.log
  log.n = count(sink, log.n, MAX_LOG)
  local last = 0
  for i = 1, log.n do
    -- Logged in tick order, none after the run's end.
    local t = count(sink, log.tick[i], r.tick)
    if t < last then error("record log out of order", 0) end
    last = t
    log.tick[i] = t
    log.kind[i] = enum(sink, log.kind[i], Step.INPUT_CODE, Step.INPUT_NAME, Step.INPUT_KINDS)
    local m = count(sink, log.mask[i], 3)
    log.mask[i] = m
    local a, b = log.a[i], log.b[i]
    if m == 1 or m == 3 then a = sink:int(a) else a = nil end
    if m >= 2 then b = sink:int(b) else b = nil end
    log.a[i] = a
    log.b[i] = b
  end
end

-- The record of ended world w: its header, how it ended and its log.
function Records.fromWorld(w)
  local h, src = w.header, w.inputLog
  local r = {
    fmt = Records.FMT, sim = h.sim, content = h.content, seed = h.seed, keystone = h.keystone,
    class = h.class, nodes = h.nodes, ult = h.ult, keepN = w.spec.keepN, keep = {},
    status = w.status, wave = w.wave, tick = w.tick, hash = Sim.hash(w), log = newLog(),
  }
  for i = 1, r.keepN do r.keep[i] = h.keep[i] end
  local log = r.log
  log.n = src.n
  for i = 1, src.n do
    log.tick[i], log.kind[i], log.mask[i] = src.tick[i], src.kind[i], src.mask[i]
    log.a[i], log.b[i] = src.a[i], src.b[i]
  end
  return r
end

function Records.encode(r)
  local sink = Snapshot.newWriter("KR")
  codec(r, sink)
  sink:int(Snapshot.digest(sink))
  return table.concat(sink.parts, "", 1, sink.np)
end

-- The record string s holds, or nil and why not: a string that is no
-- record, damaged or edited by hand (its checksum), or of a run that did
-- not end.
function Records.decode(s)
  if type(s) ~= "string" then return nil, "record is not a string" end
  if len(s) < 3 or len(s) > MAX_TEXT or sub(s, 1, 2) ~= "KR" then return nil, "not a record" end
  local sink = Snapshot.newReader(s)
  local r = { keep = {}, log = newLog() }
  local ok, res = pcall(function()
    codec(r, sink)
    local sum = Snapshot.digest(sink)
    if sink:int() ~= sum then return "record checksum mismatch" end
    if sink.pos ~= sink.len + 1 then return "record has trailing data" end
    return nil
  end)
  if not ok then return nil, res end
  if res then return nil, res end
  return r
end

-- Whether record r is of an Endless run: its log carries the win on into
-- Endless. Playing it again checks that input was taken.
function Records.isEndless(r)
  local log = r.log
  for i = 1, log.n do
    if log.kind[i] == "endless" then return true end
  end
  return false
end

-- Replays ------------------------------------------------------------------

-- Starts playing record r again on spec, its class's compiled content: a
-- replay to hand to Records.advance. nil and "rules" when r was played
-- under other rules (another simulation version or other content), nil
-- and DIFFERS when its header starts no run.
function Records.replay(r, spec)
  if r.sim ~= Sim.SIM_VERSION or r.content ~= spec.hash then return nil, "rules" end
  local keep = {}
  for i = 1, r.keepN do keep[i] = r.keep[i] end
  local header = { seed = r.seed, keystone = r.keystone, class = r.class, nodes = r.nodes, ult = r.ult, keep = keep }
  local ok, w = pcall(Sim.newRun, header, spec)
  if not ok then return nil, DIFFERS end
  return { r = r, world = w, cursor = 1 }
end

-- Plays one tick of replay rp: before the step, every logged input of the
-- world's tick in log order, as the run queued them (design.md section 9).
-- Returns nil while the run plays on, else the verdict: VERIFIED when it
-- ended as recorded, with every input taken again, the same status on the
-- same wave at the same tick and the same world hash; DIFFERS otherwise.
-- (The hash holds the wave but r.wave is not hashed: an Endless record
-- ranks by it.) A win the log
-- carries on into Endless at the tick it ended plays on: the next call
-- takes the endless input with that tick's other inputs.
function Records.advance(rp)
  local w, r = rp.world, rp.r
  local log, c = r.log, rp.cursor
  while c <= log.n and log.tick[c] == w.tick do
    if not Sim.queueInput(w, log.kind[c], log.a[c], log.b[c]) then return DIFFERS end
    c = c + 1
  end
  rp.cursor = c
  -- An entry whose tick passed untaken, or a draft no input closes.
  if c <= log.n and log.tick[c] < w.tick then return DIFFERS end
  if w.draft.open == 1 and w.queue.n == 0 then return DIFFERS end
  Sim.step(w)
  if w.status == "running" then
    if w.tick > r.tick then return DIFFERS end
    return nil
  end
  if w.status == "won" and c <= log.n and log.kind[c] == "endless" and log.tick[c] == w.tick then return nil end
  if w.status == r.status and w.wave == r.wave and w.tick == r.tick and rp.cursor > log.n and Sim.hash(w) == r.hash then
    return VERIFIED
  end
  return DIFFERS
end

-- How far replay rp has come, in ticks, and the ticks the record ran.
function Records.progress(rp)
  return rp.world.tick, rp.r.tick
end

-- The store ------------------------------------------------------------------

local function keysOf(t)
  local ok, keys, n = pcall(Int.sortedKeys, t)
  if not ok then return nil, 0 end
  return keys, n
end

local function natural(v, max)
  return Int.isInt(v) and v >= 0 and v <= max
end

-- A saved map of class to { s, verdict }, made whole: an entry that is
-- no such pair is dropped.
local function loadBests(m)
  local out = {}
  if type(m) ~= "table" then return out end
  local keys, n = keysOf(m)
  for i = 1, n do
    local class, e = keys[i], m[keys[i]]
    if type(class) == "string" and type(e) == "table" and type(e.s) == "string" and len(e.s) <= MAX_TEXT then
      local v = e.verdict
      if v ~= VERIFIED and v ~= DIFFERS then v = nil end
      out[class] = { s = e.s, verdict = v }
    end
  end
  return out
end

-- The saved records, made whole: a malformed part starts over. A best
-- record's string is decoded only when it is read.
function Records.load(t)
  if type(t) ~= "table" then t = {} end
  t.best = loadBests(t.best)
  t.endless = loadBests(t.endless)
  local recent = {}
  if type(t.recent) == "table" then
    for i = 1, Records.RECENT_MAX do
      local e = t.recent[i]
      if type(e) ~= "table" or type(e.class) ~= "string" or len(e.class) > MAX_CLASS
        or not natural(e.keystone, Defs.KEYSTONE_MAX) or e.keystone < 1
        or (e.status ~= "won" and e.status ~= "lost") or not natural(e.wave, MAX_WAVE) or not Int.isInt(e.sim)
        or (e.endless ~= nil and (e.endless ~= true or e.status ~= "lost")) then
        break
      end
      recent[i] = { class = e.class, keystone = e.keystone, status = e.status, wave = e.wave, sim = e.sim,
        endless = e.endless }
    end
  end
  t.recent = recent
  return t
end

-- Whether record r takes the place of old, its class's best, whose verdict
-- is verdict: a higher keystone, or the same keystone when old cannot be
-- verified (played under other rules, or found to differ when played
-- again). Until then an unverified best keeps its place (design.md
-- section 9: older records show as unverified until beaten).
local function beats(r, old, verdict)
  if r.keystone ~= old.keystone then return r.keystone > old.keystone end
  return old.sim ~= r.sim or old.content ~= r.content or verdict == DIFFERS
end

-- The same for an Endless run against its class's best Endless, ranked
-- by keystone then wave: an Endless best that cannot be verified gives
-- way to one that reaches its keystone and wave.
local function beatsEndless(r, old, verdict)
  if r.keystone ~= old.keystone then return r.keystone > old.keystone end
  if r.wave ~= old.wave then return r.wave > old.wave end
  return old.sim ~= r.sim or old.content ~= r.content or verdict == DIFFERS
end

-- Notes the ended run of world w in store: first among the recent runs,
-- and, for a win that beats its class's best record (or a class with
-- none, or whose record no longer decodes), as that best, with no verdict
-- yet; an Endless run likewise against the class's best Endless. A win
-- that goes on into Endless is noted twice: at the win, then as the
-- Endless run once that ends. Returns true when it became the best.
function Records.note(store, w)
  local r = Records.fromWorld(w)
  local endless = w.endless or nil
  local recent = store.recent
  for i = Records.RECENT_MAX, 2, -1 do recent[i] = recent[i - 1] end
  recent[1] = { class = r.class, keystone = r.keystone, status = r.status, wave = r.wave, sim = r.sim,
    endless = endless }
  local bests, better = store.best, beats
  if endless then
    bests, better = store.endless, beatsEndless
  elseif r.status ~= "won" then
    return false
  end
  local cur = bests[r.class]
  local old = cur and Records.decode(cur.s)
  if old and not better(r, old, cur.verdict) then return false end
  bests[r.class] = { s = Records.encode(r) }
  return true
end
