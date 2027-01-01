local addonName, ns = ...

-- The tower's 3D model, drawn through Compat/Model.lua. While shown() is
-- true the board leaves the tower's square out; otherwise the square is
-- the tower's look.
--
-- One scene and one actor, made on the first skin to show and reused.
-- The scene sits between the board's low frame and its canvas, so the
-- enemies and the ultimate's ring draw under the model, the keep's allies
-- and the tower's overlay over it, and the window's overlay over
-- everything; it never takes the mouse. The skin's state is resolved
-- once per new tick, from a buff that is up, a card the run owns or the
-- ward that holds an element slot, and the model is loaded and framed
-- only when the display changes. state() tells which of the class's
-- states the model shows, so the tower's badge leaves out what the model
-- already shows.
-- A display that fails to load, loads too slowly or has no box leaves
-- the square showing until the next change.
--
-- Gestures: a skin with attack or cast animations plays one when the
-- tower fires anything but a buff, for the rarest ability among the
-- shots of a render (Impacts.rankOf, then the longest cooldown, then the
-- latest). A gesture lasts GESTURE_SECONDS at speed 1; when the tower's
-- last two such shots came closer than that, it plays faster, up to
-- SPEED_MAX, so that it ends before the next shot. A new gesture starts
-- only once the current one has had its time: a shot that lands earlier
-- starts none.
-- The model stands again HOLD_SECONDS after the gesture's time, both
-- scaled by its speed, unless another gesture replaced it. When the run
-- pauses, a model that gestures stands first and its scene pauses from
-- the next render on, so a paused scene never holds a gesture; on resume
-- nothing replays. settling() asks for the renders a run that does not
-- step owes until then.
--
-- Spell visuals: the rarest ability of a render that has a spell visual
-- kit (Content.spellKit, by class) plays it on the same actor, once,
-- whether or not its shot starts a gesture, and clears it KIT_SECONDS
-- later, or sooner for the kits Content.spellKitMs names; one kit plays
-- at a time, and a gesture without a kit leaves it playing. A pause, a
-- reset, a new world, a hidden board and another actor clear it at
-- once. With the spell-sound mute on, a kit that carries a sound
-- (Content.spellKitSound) is not played. A client without the call, or
-- one that raises on it, plays none.
--
-- The hero, on Forever: a skin's hero entry draws the player's own
-- character, dressed in the outfit the class's best keystone gives
-- (Skin.outfit), or the armour of the outfit the player chose for the
-- class (UI/Outfit.lua), on a scene of its own under a holder frame. A
-- new choice dresses it again at the next render. Each world
-- dresses it afresh: every item's data is requested and waited for, then
-- the unit's model is loaded, undressed and dressed, and the gates (no
-- try-on refused, the model and its geometry ready, every slot read
-- back as the outfit dresses it, or every try-on answered Success where
-- the client has no reader, a settle, a framing) pass before the
-- holder's alpha rises above 0, in syncHero() only. Anything that may
-- have touched the model (a new world, the board hidden, the player's
-- model changing) drops the alpha to 0 at once and dresses it again.
-- While the hero is under way the skin's display neither loads nor
-- shows: the square stands in. Once the hero has failed, the skin's
-- display stands in, or the square without one, and heroStatus() names
-- the step that failed. The client can withhold the player's model for a
-- while, around a loading screen for one, so a failed hero is loaded
-- again after RETRY_SECONDS or at once when the model changes, behind the
-- stand-in, which leaves only when the hero shows. Items' data is not
-- asked for twice: that failure lasts the world. A state that holds
-- shows its display over the hero, loading or shown, which stays dressed
-- under alpha 0. While the hero shows, the hero's own attack and cast
-- play on it.

local Skin = {}
ns.Skin = Skin

local UNIT = 256
-- The display's scene: its side and how far its bottom edge lies under
-- the tower's centre, in arena units. A standing body fills the scene's
-- height, so its feet rest near the tower's bottom edge (the tower look's
-- radius, 8), and a larger side grows the model upward only.
local SIZE_UNITS = 42
local FOOT_UNITS = 10
local RAISE_UNITS = SIZE_UNITS / 2 - FOOT_UNITS
-- The hero's room: its camera stands this many times as far as its box
-- asks, on a scene as many times the display's side, so the body draws
-- at the size it has on the display's scene with room around it. The box
-- is smaller than the body the client draws: framed from it alone, the
-- boots fell past the scene's bottom edge and the bow reached a side, in
-- game. The scene reaches past every edge of the board (200 units on a
-- side), which clips its children: the client cuts a visual at its scene's
-- rectangle, and a scene edge inside the board showed in game as a
-- straight cut around Whirlwind and Fan of Knives.
local HERO_ROOM = 5.5
local HERO_SIZE_UNITS = SIZE_UNITS * HERO_ROOM
-- How far the hero's scene's centre stands over the tower's. Its soles
-- then draw about 14 units under the tower's centre (an in-game capture
-- at room 1.4, 2.5 over the scene's bottom edge then): where they stood
-- before the scene grew, when its bottom edge cut them at 10. A wider
-- room keeps them there, since the camera scales with the scene.
local HERO_RAISE_UNITS = 13.1
-- The hero's reference for the ability rows: the top the scene had at
-- room 1.4. The scene now reaches higher and the rows are drawn over it,
-- so widening the room for the cast visuals does not push them up.
local HERO_TOP_UNITS = HERO_RAISE_UNITS + SIZE_UNITS * 1.4 / 2
local LOAD_SECONDS = 2
-- The longest gap between two polls a load's wait counts: renders stop
-- while the window is hidden.
local POLL_GAP = 0.25
local STAND = 0
-- A gesture's length at speed 1, the fastest it plays, and how long its
-- last frame holds before the model stands, in seconds at speed 1. The
-- speed leaves SPEED_MARGIN of the gap between two shots spare, so that
-- a shot a frame early on a steady rhythm still finds the gesture done.
-- SCALE_SPEED false plays every gesture at speed 1.
local GESTURE_SECONDS = 1.0
local SPEED_MAX = 1.5
local SPEED_MARGIN = 0.1
local HOLD_SECONDS = 0.5
local SCALE_SPEED = true
Skin.SOUND_VARIABLE = "KEYSTONEKEEP_SPELL_SOUND_MUTED"
Skin.GESTURE_SECONDS, Skin.SPEED_MAX, Skin.SPEED_MARGIN = GESTURE_SECONDS, SPEED_MAX, SPEED_MARGIN
Skin.HOLD_SECONDS, Skin.SCALE_SPEED = HOLD_SECONDS, SCALE_SPEED
-- The most shots kept for a render. A crowd brings up to 30 in one tick, and
-- a finishing move can come last: a lower cap would lose the rarest.
local PENDING_MAX = 48
-- How long a spell visual kit plays before it is cleared: a one-shot cast
-- kit ended by about 2.2 s in game, and the client still names it after.
-- Content.spellKitMs gives a kit a time of its own.
local KIT_SECONDS = 3
Skin.KIT_SECONDS = KIT_SECONDS

-- The hero's waits, in seconds of renders: its items' data, the unit's
-- model, and the settle after dressing (at least, at most). A try-on
-- that waits on data is tried again every REDRESS_GAP.
local ITEM_SECONDS = 6
local UNIT_SECONDS = 3
-- Seconds of renders a failed hero's stand-in shows before the next try.
local RETRY_SECONDS = 5
local SETTLE_MIN = 0.5
local SETTLE_MAX = 3
local REDRESS_GAP = 0.5

-- The steps a hero fails at: its items' data, the unit's model, a try-on
-- refused (or a dress call that raised), the settle, the framing.
Skin.FAILED_ITEMS, Skin.FAILED_UNIT, Skin.FAILED_TRY_ON, Skin.FAILED_SETTLE, Skin.FAILED_FRAMING = 1, 2, 3, 4, 5
local FAILED_ITEMS, FAILED_UNIT, FAILED_TRY_ON = Skin.FAILED_ITEMS, Skin.FAILED_UNIT, Skin.FAILED_TRY_ON
local FAILED_SETTLE, FAILED_FRAMING = Skin.FAILED_SETTLE, Skin.FAILED_FRAMING

-- The armour slots, in the order keystones 1 to 8 earn the set's pieces;
-- keystone PRESTIGE earns the prestige weapon, and a best above it
-- dresses as PRESTIGE. The tier 1 pieces, of the slots in TIER1_SLOTS,
-- unlock with the achievements (UI/Achievements.lua), in that order.
Skin.SLOTS = { "wrist", "waist", "feet", "hands", "legs", "shoulder", "chest", "head" }
local SLOTS = Skin.SLOTS
local SLOT_N = #SLOTS
Skin.PRESTIGE = SLOT_N + 1
local PRESTIGE = Skin.PRESTIGE
Skin.TIER1_SLOTS = { "feet", "hands", "legs", "shoulder", "chest", "head" }
-- Each slot's INVSLOT, read back once dressed.
local INVSLOT = { head = 1, shoulder = 3, chest = 5, waist = 6, legs = 7, feet = 8, wrist = 9, hands = 10 }
local MAIN_HAND, OFF_HAND = 16, 17
local MAIN_NAME, OFF_NAME = "MAINHANDSLOT", "SECONDARYHANDSLOT"
-- The slots read back empty on a dressed hero when its outfit leaves
-- them bare: the head, the shoulders, and the shirt, back and tabard no
-- outfit holds.
local BARE = { INVSLOT.head, INVSLOT.shoulder, 4, 15, 19 }
local EMPTY = {}

local min, floor = math.min, math.floor

local board, canvas
local scene, actor
local shown = false
local loading = false
local waited, polledAt = 0, 0

-- The class's states for the current world: buff, card or ward index
-- (false when the state is not of that kind), the element slot that ward
-- holds (0 for the other kinds), display and zoom.
local stateN = 0
local stateBuff, stateCard, stateDisplay, stateZoom = {}, {}, {}, {}
local stateWard, stateElem = {}, {}
local baseDisplay, baseZoom
-- The state the display wanted stands for (0: the skin's own display).
local wantState = 0

local lastWorld, lastTick
-- The display wanted, and the one the actor holds framed.
local want, wantZoom
local framed
-- What the scene was last given.
local sceneVisible, sceneAlpha, sceneScale, scenePaused

-- The skin's animations, the shots fired since the last render (source
-- entity id and ability content id, oldest first), the actor animated,
-- when its gesture started, the speed it plays at and whether it plays
-- or holds, not yet stood. shotAt is when the tower's last shot worth a
-- gesture landed (nil before one), pauseOwed whether a scene's pause
-- waits for the render after a stand.
local animAttack, animCast
local pendSrc, pendAbility, pendN = {}, {}, 0
local animActor
local animAt, animSpeed, animating = 0, 1, false
local shotAt
local pauseOwed = false

-- The spell visual kit the tower's cast plays on its actor, one at a time:
-- the actor, when it ends (renders' time) and whether it carries a sound,
-- all nil while none plays.
local kitActor, kitUntil, kitSound

-- Clears the kit that plays, if one does.
local function stopKit()
	if kitActor then
		ns.Model.clearKit(kitActor)
	end
	kitActor, kitUntil, kitSound = nil, nil, nil
end

-- The hero: its holder, scene and actor, made on the first hero to dress
-- and reused. heroState is "none", "items" (waiting for the items' data),
-- "unit" (the unit's model loading), "dress" (dressed, settling),
-- "shown" or "failed". The outfit: item ids, "item:<id>" links, the hand
-- each takes (nil: wherever it goes) and the slot read back; and the
-- slots of BARE it leaves empty.
local holder, heroScene, heroActor
local heroState = "none"
-- The step a failed hero stopped at (one of the Skin.FAILED_* below), 0
-- while none failed.
local heroFailed = 0
local heroN, heroBareN = 0, 0
local heroId, heroLink, heroHand, heroSlot, heroBare = {}, {}, {}, {}, {}
-- The tier 1 slots the class has unlocked, then those its run's win
-- would unlock: heroStart's, filled again at each start.
local heroTier1 = {}
local heroZoom, heroAttack, heroCast
-- The race id the hero's unit loads as, nil for the player's own.
local heroRace
local heroWaited, heroPolledAt, heroDressedAt = 0, 0, 0
-- Whether the client took the current load of the unit's model.
local heroTaken = false
-- Whether the last dress waits on data, whether every try-on of it
-- answered Success, and whether the next render dresses again.
local heroPending, heroSure, heroRedress = false, false, false
-- Whether the hero shows this render, and what the holder and the scene
-- were last given.
local heroOn = false
local heroVisible, heroAlpha, heroScale, heroPaused = false, 0, nil, nil

local function now()
	local Api = ns.Api
	return Api and Api.time() or 0
end

local function heroClient()
	local Client = ns.Client
	return Client ~= nil and Client.key == "forever"
end

-- The First Steps achievement's shoulders, by armour type: Bright Mantle,
-- Rugged Spaulders, Glimmering Mail Pauldrons, Jouster's Pauldrons.
local STARTER_SHOULDERS = { CLOTH = 4661, LEATHER = 5254, MAIL = 6388, PLATE = 8163 }

-- Fills ids, hands and slots with the outfit hero gives at best: slot k
-- of SLOTS from the tier 1 set when unlocked, a set of slots
-- (Achievements.tier1), holds it, else from the earned set when best >= k,
-- else from the starting look (none: bare), then the prestige weapon when
-- best reaches PRESTIGE, else the plain one, its main hand then its off
-- hand. wear, an outfit's pieces keyed by slot (UI/Outfit.lua), dresses
-- every armour slot in their place instead, bare where it has none; the
-- weapon stays best's. gift, an item, fills the shoulders the hero's look
-- would leave bare. Returns how many. A best that is no number reads as 0.
-- Pure.
function Skin.outfit(hero, best, ids, hands, slots, wear, unlocked, gift)
	if type(best) ~= "number" or best ~= best then
		best = 0
	end
	best = floor(best)
	if best < 0 then
		best = 0
	elseif best > PRESTIGE then
		best = PRESTIGE
	end
	local start, set, tier1 = hero.start or EMPTY, hero.set or EMPTY, hero.tier1 or EMPTY
	unlocked = unlocked or EMPTY
	local n = 0
	for k = 1, SLOT_N do
		local slot = SLOTS[k]
		local id
		if wear then
			id = wear[slot]
		elseif unlocked[slot] and tier1[slot] then
			id = tier1[slot]
		elseif best >= k then
			id = set[slot]
		else
			id = start[slot] or slot == "shoulder" and gift or nil
		end
		if id then
			n = n + 1
			ids[n], hands[n], slots[n] = id, nil, INVSLOT[slot]
		end
	end
	local weapon = best >= PRESTIGE and hero.prestige or hero.plain
	local main = weapon and weapon.main
	if main then
		local off = weapon.off
		n = n + 1
		ids[n], hands[n], slots[n] = main, off and MAIN_NAME or nil, MAIN_HAND
		if off then
			n = n + 1
			ids[n], hands[n], slots[n] = off, OFF_NAME, OFF_HAND
		end
	end
	return n
end

-- The race id a hero of class shows for a player of raceID and faction
-- ("Alliance" or "Horde"): nil, the player's own character, when raceID
-- can play the class; else the race of the player's faction that stands
-- for it (Content.heroRaces). nil too for a class, race or faction the
-- content does not know, so the hero never goes missing for it. Pure.
function Skin.heroRace(class, raceID, faction)
	local races = ns.Content and ns.Content.heroRaces
	local can = races and races.canPlay and races.canPlay[class]
	if type(can) ~= "table" or type(raceID) ~= "number" then
		return nil
	end
	for i = 1, #can do
		if can[i] == raceID then
			return nil
		end
	end
	local known = races.known
	local isKnown = false
	for i = 1, type(known) == "table" and #known or 0 do
		isKnown = isKnown or known[i] == raceID
	end
	if not isKnown then
		return nil
	end
	local stand = races.stand and races.stand[class]
	return type(stand) == "table" and type(faction) == "string" and stand[faction] or nil
end

-- The class's hero entry, or nil.
local function heroOf(class)
	local skins = ns.Content and ns.Content.skins
	local skin = skins and skins[class]
	return skin and skin.hero
end

-- The item a class's hero earns at keystone level: the set's piece of
-- that slot, or the prestige main hand at PRESTIGE. nil off Forever.
function Skin.rewardItem(class, level)
	if not heroClient() then
		return nil
	end
	local hero = heroOf(class)
	if not hero or type(level) ~= "number" then
		return nil
	end
	if level >= 1 and level <= SLOT_N then
		local set = hero.set
		return set and set[SLOTS[level]]
	end
	if level == PRESTIGE then
		local weapon = hero.prestige
		return weapon and weapon.main
	end
	return nil
end

-- The item of a class's hero's tier 1 piece of slot; nil off Forever.
function Skin.tier1Item(class, slot)
	if not heroClient() then
		return nil
	end
	local hero = heroOf(class)
	local tier1 = hero and hero.tier1
	return tier1 and tier1[slot]
end

-- The class's best keystone as the saved progress holds it; 0 without
-- one.
local function bestOf(class)
	local Main = ns.Main
	local best = Main and Main.best and Main.best(class)
	return type(best) == "number" and best or 0
end

-- The holder's alpha to 0, at once: nothing the hero holds shows.
local function heroDim()
	heroOn = false
	stopKit()
	if holder and heroAlpha ~= 0 then
		holder:SetAlpha(0)
		heroAlpha = 0
	end
	-- The display is resolved again, for the fallback.
	lastTick = nil
end

local function heroHide()
	heroDim()
	if heroVisible then
		heroScene:Hide()
		holder:Hide()
		heroVisible = false
	end
end

-- The holder and the scene shown, at alpha 0: a hidden scene may not
-- load its model.
local function heroUnhide()
	if not heroVisible then
		holder:Show()
		heroScene:Show()
		heroVisible = true
	end
end

local function heroStop()
	heroHide()
	heroState, heroN, heroFailed = "none", 0, 0
	heroAttack, heroCast = nil, nil
end

-- Gives the hero up at step (a FAILED_* value), until the next try.
local function heroFail(step)
	heroHide()
	heroState, heroFailed = "failed", step
	heroWaited, heroPolledAt = 0, now()
end

-- Whether a load of the current world's hero is under way, the first or
-- one after a failure.
local function heroBusy()
	return heroState == "items" or heroState == "unit" or heroState == "dress"
end

-- Starts dressing class's hero for a world of keystone: requests every
-- item of its outfit, and those a win of keystone would earn, the set's
-- piece or weapon and the tier 1 pieces it would unlock, for the end
-- screen to name.
local function heroStart(class, hero, keystone)
	if not hero or not heroClient() then
		return
	end
	local Model, Api = ns.Model, ns.Api
	if not Model or not Api or not Api.canLoadItems() then
		return
	end
	if not holder then
		holder, heroScene, heroActor = Model.newHero(board)
		if not holder then
			return
		end
		local level = board:GetFrameLevel() + 2
		holder:SetFrameLevel(level)
		holder:SetAllPoints(board)
		heroScene:SetFrameLevel(level)
		heroScene:Hide()
		holder:Hide()
		heroVisible, heroAlpha = false, 0
	end
	local best = bestOf(class)
	local Outfit, Achievements = ns.Outfit, ns.Achievements
	local wear = Outfit and Outfit.wear(class, Api.playerFaction())
	local unlocked = Achievements and Achievements.tier1(class, heroTier1)
	local gift = Achievements and Achievements.gift("shoulder")
		and STARTER_SHOULDERS[ns.Content.classArmour[class]] or nil
	local n = Skin.outfit(hero, best, heroId, heroHand, heroSlot, wear, unlocked, gift)
	if n == 0 then
		return
	end
	for i = 1, n do
		heroLink[i] = "item:" .. heroId[i]
		Api.requestItem(heroId[i])
	end
	heroN = n
	local m = 0
	for k = 1, #BARE do
		local slot, held = BARE[k], false
		for i = 1, n do
			if heroSlot[i] == slot then
				held = true
			end
		end
		if not held then
			m = m + 1
			heroBare[m] = slot
		end
	end
	heroBareN = m
	if type(keystone) == "number" and keystone > best then
		local reward = Skin.rewardItem(class, keystone)
		if reward then
			Api.requestItem(reward)
		end
	end
	if Achievements and hero.tier1 then
		for slot in pairs(Achievements.tier1By(class, keystone, heroTier1)) do
			local id = hero.tier1[slot]
			if id then
				Api.requestItem(id)
			end
		end
	end
	heroZoom, heroAttack, heroCast = hero.zoom, hero.attack, hero.cast
	heroRace = Skin.heroRace(class, Api.playerRaceID(), Api.playerFaction())
	heroState, heroWaited, heroPolledAt, heroRedress, heroFailed = "items", 0, now(), false, 0
end

-- Seconds of renders the hero's current step has waited.
local function heroWait()
	local t = now()
	heroWaited = heroWaited + min(t - heroPolledAt, POLL_GAP)
	heroPolledAt = t
	return heroWaited
end

local function heroDress()
	local result, sure = ns.Model.dress(heroActor, heroLink, heroHand, heroN)
	if result == "failed" then
		heroFail(FAILED_TRY_ON)
		return
	end
	heroPending, heroSure, heroRedress, heroDressedAt = result == "pending", sure, false, heroWaited
end

-- Whether the dressed hero wears its whole outfit: every slot read back
-- and the bare ones empty, or, on a client without the reader, every
-- try-on answered Success.
local function heroWorn()
	local worn = ns.Model.wears(heroActor, heroSlot, heroN, heroBare, heroBareN)
	if worn == nil then
		return heroSure
	end
	return worn
end

-- One render of the hero's load, while it is under way.
local function heroStep()
	local Model = ns.Model
	if heroState == "items" then
		local Api = ns.Api
		for i = 1, heroN do
			if not Api.itemCached(heroId[i]) then
				if heroWait() >= ITEM_SECONDS then
					heroFail(FAILED_ITEMS)
				end
				return
			end
		end
		heroUnhide()
		heroState, heroWaited, heroPolledAt = "unit", 0, now()
		heroTaken = Model.loadUnit(heroActor, heroRace)
	elseif heroState == "unit" then
		if heroTaken and Model.loaded(heroActor) then
			heroState, heroWaited, heroPolledAt = "dress", 0, now()
			heroDress()
		elseif heroWait() >= UNIT_SECONDS then
			heroFail(FAILED_UNIT)
		elseif not heroTaken then
			-- A refusal says the model is not ready yet, as a slow load does.
			heroTaken = Model.loadUnit(heroActor, heroRace)
		end
	elseif heroState == "dress" then
		if heroRedress then
			heroWaited, heroPolledAt = 0, now()
			heroDress()
			return
		end
		local waited = heroWait()
		if heroPending then
			if waited - heroDressedAt >= REDRESS_GAP then
				heroDress()
			end
		elseif waited - heroDressedAt >= SETTLE_MIN and Model.ready(heroActor) and heroWorn() then
			if Model.frameHero(heroScene, heroActor, (heroZoom or 1) * HERO_ROOM) then
				-- The stand-in of an earlier failure leaves at this render.
				heroState, heroFailed, lastTick = "shown", 0, nil
			else
				heroFail(FAILED_FRAMING)
			end
			return
		end
		if heroState == "dress" and waited >= SETTLE_MAX then
			heroFail(FAILED_SETTLE)
		end
	end
end

-- The board hidden: whatever the hero wears is dressed again before it
-- shows.
local function onBoardHide()
	stopKit()
	if heroState == "shown" or heroState == "dress" then
		heroDim()
		heroState, heroRedress = "dress", true
		heroWaited, heroPolledAt = 0, now()
	end
end

-- The player's model changed (gear, a mount, a form): the hero's unit
-- model is loaded and dressed again before it shows.
function Skin.onUnitModel(unit)
	if unit ~= "player" then
		return
	end
	if heroState == "unit" or heroState == "dress" or heroState == "shown"
		or (heroState == "failed" and heroFailed ~= FAILED_ITEMS) then
		heroDim()
		heroState, heroWaited, heroPolledAt = "items", 0, now()
	end
end

-- A skin or state's display for the player's faction and race.
local function displayOf(entry, faction, race)
	local byFaction, byRace = entry.faction, entry.race
	return byRace and race and byRace[race] or byFaction and faction and byFaction[faction] or entry.display
end

-- Reads the class's skin for world into the state lists, and starts
-- dressing its hero.
local function compile(world)
	stateN = 0
	baseDisplay, baseZoom = nil, 1
	animAttack, animCast = nil, nil
	shotAt = nil
	heroStop()
	local header = world.header
	local skins = ns.Content and ns.Content.skins
	local skin = header and skins and skins[header.class]
	if not skin then
		return
	end
	animAttack, animCast = skin.attack, skin.cast
	heroStart(header.class, skin.hero, header.keystone)
	local Api = ns.Api
	local faction = Api and Api.playerFaction()
	local race = Api and Api.playerRace()
	baseDisplay, baseZoom = displayOf(skin, faction, race), skin.zoom or 1
	local states, spec = skin.states, world.spec
	if not states or not spec then
		return
	end
	local wardIndex, wards = spec.wardIndex, spec.wards
	for i = 1, #states do
		local s = states[i]
		local b = s.buff and spec.buffIndex and spec.buffIndex[s.buff]
		local c = s.card and spec.cardIndex and spec.cardIndex[s.card]
		-- A ward counts only where it holds an element slot.
		local w = s.ward and wardIndex and wardIndex[s.ward]
		local e = w and wards[w].elem or 0
		if e == 0 then
			w = nil
		end
		if b or c or w then
			stateN = stateN + 1
			stateBuff[stateN], stateCard[stateN] = b or false, c or false
			stateWard[stateN], stateElem[stateN] = w or false, e
			stateDisplay[stateN] = displayOf(s, faction, race)
			stateZoom[stateN] = s.zoom or skin.zoom or 1
		end
	end
end

local function resolve(world)
	local Sim = ns.Sim
	local Buff = world.buf and Sim and Sim.Buff
	local picks = world.card and world.card.picks
	-- The ward holding each element slot: it stays while the slot's totem
	-- or pet falls and comes back.
	local held = world.elem and world.elem.spec
	for i = 1, stateN do
		local b, c, w = stateBuff[i], stateCard[i], stateWard[i]
		if (b and Buff and Buff.left(world, b) > 0) or (c and picks and picks[c] > 0)
			or (w and held and held[stateElem[i]] == w) then
			return stateDisplay[i], stateZoom[i], i
		end
	end
	return baseDisplay, baseZoom, 0
end

-- A new display wanted: shown at once if the actor holds it, else loaded.
local function change()
	loading = false
	stopKit()
	if not want then
		shown = false
		return
	end
	if want == framed then
		shown = true
		return
	end
	if not scene then
		local Model = ns.Model
		if Model then
			scene, actor = Model.newScene(board)
		end
		if not scene then
			shown = false
			return
		end
		scene:SetFrameLevel(board:GetFrameLevel() + 2)
		scene:Hide()
		sceneVisible = false
	end
	framed = nil
	if not ns.Model.load(actor, want) then
		shown = false
		return
	end
	loading = true
	waited, polledAt = 0, now()
end

-- While a load runs: frame the model once it is in, or give up after
-- LOAD_SECONDS of renders.
local function poll()
	local Model = ns.Model
	if Model.loaded(actor) then
		loading = false
		local box = Model.box(actor)
		if box and Model.frame(scene, actor, box, wantZoom) then
			framed = want
			shown = true
		else
			shown = false
		end
		return
	end
	local t = now()
	waited = waited + min(t - polledAt, POLL_GAP)
	polledAt = t
	if waited >= LOAD_SECONDS then
		loading = false
		shown = false
	end
end

-- Centred on the tower, raised so the model stands on it.
local function anchor(s, world, scale, size, raise)
	local px = size * UNIT * scale
	s:SetSize(px, px)
	local slot, ent = world.towerSlot, world.ent
	local x = slot and ent.x and ent.x[slot] or 0
	local y = slot and ent.y and ent.y[slot] or 0
	s:SetPoint("CENTER", board, "CENTER", x * scale, (y + raise * UNIT) * scale)
end

-- The scene shows while the model does, and while it loads at alpha 0:
-- a hidden scene may not load its model. It leaves the tower to the hero
-- while the hero shows.
local function sync(world, scale, paused)
	local visible = (shown or loading) and not heroOn
	if visible ~= sceneVisible then
		sceneVisible = visible
		if visible then
			scene:Show()
		else
			scene:Hide()
		end
	end
	if not visible then
		return
	end
	local alpha = 0
	if shown then
		local Tower = ns.Tower
		alpha = Tower and Tower.alpha() or 1
	end
	if alpha ~= sceneAlpha then
		scene:SetAlpha(alpha)
		sceneAlpha = alpha
	end
	if scale ~= sceneScale then
		sceneScale = scale
		anchor(scene, world, scale, SIZE_UNITS, RAISE_UNITS)
	end
	if paused ~= scenePaused then
		ns.Model.pause(scene, paused)
		scenePaused = paused
	end
end

-- The hero's scene stands on the tower with room around the body; the
-- holder's alpha is the tower's while the hero shows, else 0.
local function syncHero(world, scale, paused)
	if heroVisible then
		if scale ~= heroScale then
			heroScale = scale
			anchor(heroScene, world, scale, HERO_SIZE_UNITS, HERO_RAISE_UNITS)
		end
		if paused ~= heroPaused then
			ns.Model.pause(heroScene, paused)
			heroPaused = paused
		end
	end
	local alpha = 0
	if heroOn then
		local Tower = ns.Tower
		alpha = Tower and Tower.alpha() or 1
	end
	if alpha ~= heroAlpha then
		holder:SetAlpha(alpha)
		heroAlpha = alpha
	end
end

-- Whether an ability of that rank (Impacts.rankOf) and cooldown is picked
-- over the best so far (bestRank nil: none). On equal ranks the cooldown
-- still tells: most triggered and point-spending abilities share one rank,
-- such as a rare Execute and the Sweeping Strikes that follow each blow.
local function rarer(rank, cd, bestRank, bestCd)
	return not bestRank or rank > bestRank or (rank == bestRank and cd >= bestCd)
end

-- The tower's shots since the last render start a gesture on target:
-- the rarest ability's, attack for a melee ability, cast otherwise, once
-- the current gesture has had its time. Without one, the model stands
-- once the gesture and its hold have had theirs.
local function animate(world, n, target, attack, cast)
	local t = now()
	if kitUntil and t >= kitUntil then
		stopKit()
	end
	local spec = world.spec
	local index = spec and spec.abilityIndex
	if n > 0 and index then
		local slot, ent = world.towerSlot, world.ent
		local tower = slot and ent and ent.id and ent.id[slot]
		-- A buff is neither a strike nor a cast at anything: it starts
		-- nothing, and the model keeps what it plays.
		local Sim = ns.Sim
		local Defs = Sim.Defs
		local rankOf = ns.Impacts.rankOf
		local anim, animRank, animCd, kit, kitRank, kitCd
		-- The kits are Forever's own numbers: another client plays none.
		local kits = heroClient() and ns.Content and ns.Content.spellKit
		kits = kits and world.header and kits[world.header.class]
		for i = 1, n do
			if pendSrc[i] == tower then
				local a = index[pendAbility[i]]
				local as = a and spec.abilities[a]
				if as and as.act ~= Defs.ACT_BUFF then
					local gesture = Sim.Int.hasBit(as.tags, Defs.TAG_MELEE) and attack or cast
					local rank, cd = rankOf(as), as.cd
					if gesture and rarer(rank, cd, animRank, animCd) then
						anim, animRank, animCd = gesture, rank, cd
					end
					-- The kit is the rarest kit-bearing cast's, whether or not
					-- its shot starts a gesture.
					local k = kits and kits[pendAbility[i]]
					if k and rarer(rank, cd, kitRank, kitCd) then
						kit, kitRank, kitCd = k, rank, cd
					end
				end
			end
		end
		if kit then
			local sounds, ms = ns.Content.spellKitSound, ns.Content.spellKitMs
			local sound = sounds and sounds[kit] == true
			if not (sound and Skin.soundMuted()) then
				-- playKit clears the kit the actor held first.
				kitActor, kitUntil, kitSound = nil, nil, nil
				if ns.Model.playKit(target, kit) then
					kitActor, kitUntil, kitSound = target, t + (ms and ms[kit] and ms[kit] / 1000 or KIT_SECONDS), sound
				end
			end
		end
		if anim then
			local gap = shotAt and t - shotAt
			shotAt = t
			if not animating or t - animAt >= GESTURE_SECONDS / animSpeed then
				local speed = 1
				if SCALE_SPEED and gap then
					local room = gap * (1 - SPEED_MARGIN)
					speed = room > 0 and GESTURE_SECONDS / room or SPEED_MAX
					if speed > SPEED_MAX then
						speed = SPEED_MAX
					elseif speed < 1 then
						speed = 1
					end
				end
				animSpeed = ns.Model.animate(target, anim, speed) or 1
				animAt, animating = t, true
				return
			end
		end
	end
	if animating and t - animAt >= (GESTURE_SECONDS + HOLD_SECONDS) / animSpeed then
		ns.Model.animate(target, STAND)
		animating = false
	end
end

-- The board puts its low frame one level over it and the canvas three:
-- the scene takes the level between.
function Skin.create(c, b)
	canvas, board = c, b
	if type(b.HookScript) == "function" then
		b:HookScript("OnHide", onBoardHide)
	end
end

-- Keeps the shots and areas fired, to animate the model at the next
-- render; the tower's are told apart there.
function Skin.onEvent(kind, a, b, x, y, v)
	local id
	if kind == "shot" or kind == "interrupt" then
		id = v
	elseif kind == "area" then
		id = b
	else
		return
	end
	if id and id > 0 and pendN < PENDING_MAX then
		pendN = pendN + 1
		pendSrc[pendN], pendAbility[pendN] = a, id
	end
end

-- The outfit chosen changed: the next render reads the world afresh, and
-- its hero dresses again.
function Skin.restyle()
	lastWorld = nil
	local Driver = ns.Driver
	if Driver and Driver.markDirty then
		Driver.markDirty()
	end
end

function Skin.reset()
	lastWorld, lastTick = nil, nil
	want, wantZoom, wantState = nil, nil, 0
	stateN, baseDisplay = 0, nil
	animAttack, animCast = nil, nil
	-- An actor kept for the next display stands: a gesture holds its last
	-- frame.
	if animating and animActor then
		ns.Model.animate(animActor, STAND)
	end
	stopKit()
	pendN, animAt, animSpeed, animating = 0, 0, 1, false
	shotAt, pauseOwed = nil, false
	animActor = nil
	shown, loading = false, false
	if scene then
		sceneVisible = false
		sceneScale = nil
		scene:Hide()
	end
	heroStop()
	heroScale, heroPaused = nil, nil
end

-- towerPx is nil while the tower is not on the board.
function Skin.render(world, scale, towerPx)
	if not board then
		return
	end
	if world ~= lastWorld then
		lastWorld, lastTick = world, nil
		compile(world)
	end
	if heroState == "failed" and heroFailed ~= FAILED_ITEMS and heroWait() >= RETRY_SECONDS then
		heroState, heroWaited, heroPolledAt = "items", 0, now()
	end
	if heroBusy() then
		heroStep()
	end
	local tick = world.tick
	if tick ~= lastTick then
		lastTick = tick
		local display, zoom, state
		if towerPx then
			display, zoom, state = resolve(world)
		end
		wantState = state or 0
		-- No fallback display loads while the hero shows or is under way
		-- for the first time; a retry keeps the stand-in.
		if (heroState == "shown" or heroBusy() and heroFailed == 0) and wantState == 0 then
			display = nil
		end
		if display ~= want then
			want, wantZoom = display, zoom
			change()
		end
	end
	local n = pendN
	pendN = 0
	if not scene and not holder then
		return
	end
	if loading then
		poll()
	end
	heroOn = heroState == "shown" and wantState == 0 and towerPx ~= nil
	local Driver = ns.Driver
	local paused = Driver and Driver.isPaused() or false
	local target, attack, cast
	if heroOn then
		target, attack, cast = heroActor, heroAttack, heroCast
	elseif shown then
		target, attack, cast = actor, animAttack, animCast
	end
	-- The actor left stands: a gesture holds its last frame.
	if target ~= animActor then
		stopKit()
		if animating and animActor then
			ns.Model.animate(animActor, STAND)
		end
		animActor, animating = target, false
	end
	-- A pause stands a gesture first, and the scenes pause from the next
	-- render: a paused scene would hold the gesture's frame.
	local pauseNow = paused
	if paused then
		stopKit()
	end
	if paused and animating then
		ns.Model.animate(animActor, STAND)
		animating, pauseNow = false, false
	end
	pauseOwed = paused and not pauseNow
	if scene then
		sync(world, scale, pauseNow)
	end
	if holder then
		syncHero(world, scale, pauseNow)
	end
	if target and not paused then
		animate(world, n, target, attack, cast)
	end
end

-- Whether the spell visuals that carry a sound are left out: muted
-- unless the player left it off and that can be read (no saved data, data
-- that did not load this session, or another client than Forever reads as
-- muted).
function Skin.soundMuted()
	local s, state = ns.db and ns.db.settings, ns.state
	return not heroClient() or not state or state.savedUnread ~= false or state.dbNewer == true
		or type(s) ~= "table" or s.spellSoundMuted ~= false
end

-- Sets the spell-sound mute; a kit with a sound that plays stops at once.
-- Unmuting is refused while the saved data did not load, as the brag's.
function Skin.setSoundMuted(muted)
	local s, state = ns.db and ns.db.settings, ns.state
	if not heroClient() or type(s) ~= "table" or type(muted) ~= "boolean" or not state then
		return false
	end
	if not muted and (state.savedUnread ~= false or state.dbNewer) then
		return false
	end
	s.spellSoundMuted = muted
	if muted and kitSound then
		stopKit()
	end
	if ns.Window then
		ns.Window.optionsChanged()
	end
	return true
end

function Skin.shown()
	return shown or heroOn
end

-- Whether a model load is under way: it needs renders to finish, the run
-- paused or not.
function Skin.loading()
	return loading or heroBusy()
end

-- Whether the model needs renders while the run does not step: a gesture
-- plays or holds, a scene's pause waits for the render after a stand, or a
-- spell visual kit waits for its time to clear.
function Skin.settling()
	return animating or pauseOwed or kitUntil ~= nil
end

-- The hero's state for /kk state: "none" (no hero for this world),
-- "loading", "shown" or "failed", and the step it failed at (a FAILED_*
-- value; 0 unless it failed). A retry still answers "failed".
function Skin.heroStatus()
	if heroBusy() and heroFailed == 0 then
		return "loading", 0
	end
	if heroFailed ~= 0 then
		return "failed", heroFailed
	end
	return heroState, heroFailed
end

-- The buff, card and ward indices (false where the state is not of that
-- kind) of the class's state whose display the model shows, or nil while
-- it shows the skin's own display, loads another or does not show.
function Skin.state()
	if not shown or framed ~= want or wantState == 0 then
		return nil
	end
	return stateBuff[wantState], stateCard[wantState], stateWard[wantState]
end

-- How far above the tower's centre the ability rows' reference stands, at
-- scale: HERO_TOP_UNITS while the hero shows (not its scene's own top,
-- which is higher), else the display's scene top.
function Skin.top(scale)
	if heroOn then
		return HERO_TOP_UNITS * UNIT * scale
	end
	return (RAISE_UNITS + SIZE_UNITS / 2) * UNIT * scale
end

-- The player's model changing, on Forever only: the hero dresses again.
if ns.events and heroClient() then
	ns.events.UNIT_MODEL_CHANGED = function(unit)
		Skin.onUnitModel(unit)
	end
end
