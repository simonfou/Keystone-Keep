local addonName, ns = ...

-- Fixed tick driver. Runs on the board frame's OnUpdate, so a hidden window
-- stops the run by construction. The simulation never sees frame time: the
-- driver turns elapsed time into whole ticks and the renderer interpolates.

local Driver = {}
ns.Driver = Driver

local MAX_FRAME_SECONDS = 0.25
local MAX_TICKS_PER_FRAME = 3
local TICK_BUDGET_MS = 4
local RENDER_BUDGET_MS = 1
local GOOD_SNAPSHOT_TICKS = 600
local HUD_SECONDS = 0.2
-- A wave's last enemies die on the tick its draft opens, so without this
-- wait the draft covers their death effects before they are seen.
local DRAFT_HOLD_SECONDS = 0.6

local pauses = {}
Driver.pauses = pauses

local world
local tickSeconds = 0.05
local accumulator = 0
local alpha = 1
local dirty = true
local skipRender = false
local goodTick = -1
local hudTimer = 0
-- Whether the last read found the player on a flight; false while the
-- run waits.
local aloft = false
local faultMessage, faultStack
-- The last error the steps' events (1), render (2) and HUD (3) raised, as
-- handed on.
local frameErrors = {}
-- What the window last showed: a change of wave, draft open, Refreshes or
-- Banishes left, or status refreshes it and claims the run's milestones.
local seenWave, seenDraft, seenRefresh, seenBanish, seenStatus
-- Api.time until which the board stays in view over an open draft.
local holdUntil

Driver.lastCostMs = 0
-- Seconds the world on screen has waited on a draft, unpaused: what a
-- Rush's time counts beside its ticks. Set to 0 by setWorld.
Driver.waited = 0

local function stepWorld()
	ns.Sim.step(world)
end

local function onStepError(err)
	faultMessage = tostring(err)
	faultStack = ns.Api.stack()
	return err
end

local function takeGoodSnapshot()
	if not world or Driver.fault or world.status ~= "running" then
		return
	end
	local ok, snap = pcall(ns.Sim.snapshot, world)
	if ok and type(snap) == "string" then
		Driver.lastGood = snap
		goodTick = world.tick
	end
end

function Driver.isPaused()
	return next(pauses) ~= nil
end

function Driver.getWorld()
	return world
end

function Driver.holdsDraft()
	return holdUntil ~= nil
end

function Driver.markDirty()
	dirty = true
end

local function changed()
	dirty = true
	if ns.Window then
		ns.Window.refresh()
	end
end

local function ignoreEvent() end

-- The codex while it counts the world on screen: an invincible run fills
-- none of it.
local function codex()
	return not world.invincible and ns.Codex or nil
end

local function remember(w)
	local d = w.draft
	seenWave, seenDraft, seenRefresh, seenBanish, seenStatus = w.wave, d.open, d.refresh, d.banish, w.status
end

-- Refreshes the window and claims milestones when the run moved on.
local function progressed()
	local d = world.draft
	if world.wave == seenWave and d.open == seenDraft and d.refresh == seenRefresh and d.banish == seenBanish
		and world.status == seenStatus then
		return
	end
	-- Only a draft seen to open waits: setWorld remembers the one a new or
	-- restored world already has open.
	if d.open == 1 and seenDraft == 0 and world.enemyCount == 0 then
		holdUntil = ns.Api.time() + DRAFT_HOLD_SECONDS
	end
	local ended = seenStatus == "running" and world.status ~= "running"
	remember(world)
	if codex() then
		ns.Codex.noteWorld(world)
		if ended then
			ns.Codex.noteEnd(world)
		end
	end
	if ns.Main then
		ns.Main.onProgress(world)
	end
	changed()
end

-- Carries the won run on into Endless: the endless input applies at once
-- (a won world never steps), so the window and the milestones follow it
-- now, and a fault there falls back to a snapshot taken in Endless.
-- Returns whether the run went on.
function Driver.endless()
	if not world or not ns.Sim.queueInput(world, "endless") then
		return false
	end
	takeGoodSnapshot()
	progressed()
	return true
end

function Driver.pause(reason)
	pauses[reason] = true
	changed()
end

-- Resuming realigns interpolation and records a known-good state, because
-- the world is known to be consistent at this point.
function Driver.unpause(reason)
	if not pauses[reason] then
		return
	end
	pauses[reason] = nil
	if not Driver.isPaused() and world then
		accumulator = 0
		ns.Board.capture(world)
		takeGoodSnapshot()
	end
	changed()
end

-- snapshot: the string the world came from, if any; kept as the fallback
-- for a fault before the first good snapshot since the world was loaded.
function Driver.setWorld(newWorld, snapshot)
	world = newWorld
	Driver.fault = nil
	Driver.lastGood = snapshot
	Driver.waited = 0
	goodTick = -1
	holdUntil = nil
	accumulator = 0
	alpha = 1
	frameErrors[1], frameErrors[2], frameErrors[3] = nil, nil, nil
	tickSeconds = 1 / (ns.Sim.TICK_RATE or 20)
	ns.Board.reset()
	if world then
		-- What the world pushed before it reached the board (a new run's
		-- setup, a replayed or restored world's past) is no news to show.
		if world.events then
			ns.Sim.drainEvents(world, ignoreEvent)
		end
		-- The codex reads that past from the world's state instead.
		if codex() then
			ns.Codex.noteWorld(world)
		end
		remember(world)
		ns.Board.capture(world)
		if not snapshot then
			takeGoodSnapshot()
		end
	end
	changed()
end

function Driver.markFaulted(message, tick, stack)
	Driver.fault = {
		message = message,
		tick = tick,
		stack = stack,
		version = ns.version,
	}
	if world then
		if ns.Sim and ns.Sim.fault then
			ns.Sim.fault(world)
		else
			world.status = "faulted"
		end
	end
	changed()
end

local function render(w, a)
	if skipRender and not dirty then
		skipRender = false
		return
	end
	local t0 = ns.Api.profileMs()
	ns.Board.render(w, a)
	local renderCost = ns.Api.profileMs() - t0
	skipRender = renderCost > RENDER_BUDGET_MS
	dirty = false
end

-- Each step's events, a frame's render and its HUD run guarded: an error
-- there is kept for /kk state and handed to the client's error handler,
-- and the frame goes on. Each part hands a message once until it raises
-- another, so an error in every frame shows once.
local renderAlpha = 1

local function onFrameEvent(kind, a, b, x, y, v)
	ns.Board.onEvent(kind, a, b, x, y, v)
	if codex() then
		ns.Codex.onEvent(kind, a, b)
	end
end

-- Each step's events reach the board before the next step runs: no event
-- marks where a step ends, and the board tells an area's hits from the
-- next step's burns by it.
local function drainStep()
	ns.Board.newStep()
	ns.Sim.drainEvents(world, onFrameEvent)
end

local function renderFrame()
	render(world, renderAlpha)
end

local function hudFrame()
	ns.Window.updateHud()
end

local function guard(part)
	return function(err)
		local msg = tostring(err)
		if msg ~= frameErrors[part] then
			frameErrors[part] = msg
			if ns.Window and ns.Window.reportError then
				ns.Window.reportError(msg, ns.Api.stack())
			else
				ns.Api.reportError(msg)
			end
		end
		return err
	end
end
local onEventsError, onRenderError, onHudError = guard(1), guard(2), guard(3)

-- Whether the player landed since the last read. No event names a landing,
-- and whether UnitOnTaxi is already false at PLAYER_CONTROL_GAINED was
-- never seen in game: so it is read while the run plays, which also covers
-- a run resumed after a /reload on a flight.
local function landed()
	local was = aloft
	aloft = ns.Api.onTaxi()
	return was and not aloft
end

local function onUpdate(_, elapsed)
	if not world then
		return
	end
	local now = ns.Api.time()
	ns.Board.setTime(now)
	if holdUntil and now >= holdUntil then
		holdUntil = nil
		changed()
	end

	-- The pause set is checked before any time is accounted.
	-- A paused run renders when its view changed, while the tower's model
	-- loads, so the model shows, and while it settles, so a gesture stands
	-- and its scene pauses; the render after the load ends takes the
	-- square and the badge out.
	if next(pauses) ~= nil or world.status ~= "running" then
		accumulator = 0
		-- A landing while the run waits must not stop it after Resume.
		aloft = false
		local Skin = ns.Skin
		local loading = Skin and Skin.loading and Skin.loading()
		if dirty or loading or (Skin and Skin.settling and Skin.settling()) then
			renderAlpha = 1
			xpcall(renderFrame, onRenderError)
			if loading and not Skin.loading() then
				dirty = true
			end
		end
		return
	end

	if world.draft.open == 1 then
		Driver.waited = Driver.waited + math.min(elapsed, MAX_FRAME_SECONDS)
	end

	local t0 = ns.Api.profileMs()
	if elapsed > MAX_FRAME_SECONDS then
		-- A stutter or a long hitch: drop the frame rather than catch up.
		accumulator = 0
	else
		accumulator = accumulator + elapsed
	end

	local ticks = 0
	while accumulator >= tickSeconds and ticks < MAX_TICKS_PER_FRAME do
		if ticks > 0 and ns.Api.profileMs() - t0 > TICK_BUDGET_MS then
			break
		end
		ns.Board.capture(world)
		local tick = world.tick
		faultMessage, faultStack = nil, nil
		local ok = xpcall(stepWorld, onStepError)
		accumulator = accumulator - tickSeconds
		ticks = ticks + 1
		if not ok then
			Driver.markFaulted(faultMessage, tick, faultStack)
			ns.Api.print(string.format(ns.L.FAULT_REPORT, tick, faultMessage or "?"))
			return
		end
		xpcall(drainStep, onEventsError)
		if world.status ~= "running" or world.draft.open ~= seenDraft then
			break
		end
	end
	if accumulator >= tickSeconds then
		-- The backlog is discarded: the run slows down, it never fast-forwards.
		accumulator = accumulator % tickSeconds
	end

	if ticks > 0 then
		if world.tick - goodTick >= GOOD_SNAPSHOT_TICKS then
			takeGoodSnapshot()
		end
		progressed()
	end

	alpha = accumulator / tickSeconds
	renderAlpha = alpha
	xpcall(renderFrame, onRenderError)
	Driver.lastCostMs = ns.Api.profileMs() - t0

	hudTimer = hudTimer + elapsed
	if hudTimer >= HUD_SECONDS then
		hudTimer = 0
		if landed() then
			Driver.pause("user")
		else
			xpcall(hudFrame, onHudError)
		end
	end
end

function Driver.attach(frame)
	frame:SetScript("OnUpdate", onUpdate)
end
