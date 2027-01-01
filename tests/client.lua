-- A headless stand-in for the game client, for the UI tests: frames,
-- buttons, textures and font strings with the methods the addon calls
-- (any other method raises, as a missing API does in game), anchors
-- resolved to rectangles with each region's scale, scripts, events, slash
-- commands, saved variables, a clock and a cursor. tests/lib.lua loads it
-- with T and returns Client.new as T.client.
--
-- Client.new(opts) gives a client c; opts.saved is the KeystoneKeepDB
-- table the client starts with, opts.root the folder whose KeystoneKeep/
-- it loads (the repository by default), opts.screenW and opts.screenH the size of
-- UIParent (1920 by 1080 by default). c.loadAddon() loads every file the TOC
-- lists, the Sim and Content ones under the simulation's sandbox, and
-- returns the addon's ns; c.load(rel, ns) loads one file into ns.
-- c.click(b, mouseButton) raises on a button that is hidden, disabled or
-- not registered for that mouse button (RegisterForClicks; the left
-- button's by default), as the client delivers no such click.
-- c.drag(f, path) drags frame f with the left button, which f must have
-- registered (RegisterForDrag): OnDragStart with the cursor at path's
-- first position ({ x, y } in UIParent's pixels), a frame at each, then
-- OnDragStop. c.hold(f, path) holds the left button down on frame f the
-- same way: OnMouseDown, the frames, OnMouseUp. Both run atEnd, if given,
-- before the button is let go; a frame it hides gets neither OnDragStop
-- nor OnMouseUp, as the page on StartMoving below says of the first. One
-- that no longer takes the mouse gets neither here: what the client does
-- then was never seen in game.
--
-- The mouse: a frame takes it once EnableMouse(true) ran or it got a mouse
-- script (MOUSE_SCRIPTS), as the client documents, and a button from the
-- start; EnableMouse(false) takes it away. c.click, c.drag, c.mouseDown,
-- c.hold and c.hover raise on a frame that does not take it, as the
-- client delivers it nothing. c.takesMouse(f) lists the visible frames
-- under f, f included, that take it. IsMouseOver is the frame's rectangle
-- against the cursor alone, as the client's is.
--
-- StartMoving and StartSizing (from "BOTTOMRIGHT" only, within
-- SetResizeBounds) raise on a frame not made movable or resizable; the
-- frame then follows the cursor's travel at every c.frame until
-- StopMovingOrSizing. As in the client, the frame loses its anchors to
-- one on the screen, and StopMovingOrSizing leaves it anchored by the
-- point that lies nearest the same point of the screen
-- (addonstudio.org/wiki/WoW:API_Frame_StartMoving). While a frame is
-- sized, OnSizeChanged runs on it and on each frame under it whose size
-- changed; no other change of size runs it.
--
-- c.compartment() clicks the addon's entry in the client's addon
-- compartment: Blizzard's AddonCompartment.lua calls the global function
-- the TOC's AddonCompartmentFunc names, with the addon's name and the
-- mouse button's.
-- c.keyBindings() lists the entries of the addon's Bindings.xml as the
-- client's key bindings list shows them (Forever's Keybindings.lua and
-- BindingUtil.lua): { action, section, name }, the section being the
-- category or the global string it names, the name the global
-- BINDING_NAME_<action> or the action itself. c.pressBinding(action)
-- presses the key bound to one: its script runs once, as the key goes
-- down.
-- Minimap (none with opts.noMinimap) is a frame the size of Forever's,
-- 198 by 198, where Forever's minimap cluster puts it at UIParent's top
-- right. GameTooltip keeps SetOwner's anchor in anchor. A
-- CheckButton's click flips its checked state before its OnClick runs,
-- as the client's does; SetHitRectInsets keeps its insets in hitInsets.
-- c.calls[name] counts the calls of the widget methods that cost the most
-- per frame (COUNTED), on every region, and c.callsOf(r, name) those on
-- region r alone; c.resetCalls() zeroes them.
--
-- A ModelScene (none with opts.noModelScene: CreateFrame raises) logs
-- every model call it and its actors take in log, as { method, args... },
-- and keeps the last arguments of each in last; c.modelCalls counts them
-- all. An actor's SetModelByCreatureDisplayID fails for the displays in
-- c.badDisplays; IsLoaded answers false to the first c.loadFrames polls
-- after it; GetActiveBoundingBox answers the display's box in c.boxes,
-- as six numbers or, with c.boxForm "vectors" or "fields", as two
-- vectors with GetXYZ only or with x, y and z only. UnitFactionGroup
-- answers c.faction, then a localized name; UnitRace a localized name,
-- then c.race as the race file, then c.raceID (1 by default).
--
-- The player's character on an actor (the tower's hero):
-- SetModelByUnit(unit, ...) sets actor.unit and actor.worn = "player"
-- (the player's own gear) and answers true, or c.unitAnswer ("nothing":
-- no value; "secret": c.SECRET); it answers false with c.unitFails and
-- raises with c.unitRaises. IsLoaded answers false to the first
-- c.unitLoadFrames polls after it. Undress() sets worn to {}.
-- TryOn("item:<id>", hand) answers 3 (DataPending) and wears nothing for
-- an item whose data is not in; else the answer c.tryOnAnswer[id] gives
-- (a value, or a list taken one per call, the last kept), by default
-- c.tryOnDefault (0): 1, 2 and 3 wear nothing, "silent" and "silentok"
-- wear nothing and answer no value or 0, "nothing" and "secret"
-- wear it and answer no value or c.SECRET, any other value wears it and
-- is answered. An item goes in its hand's slot (MAINHANDSLOT 16,
-- SECONDARYHANDSLOT 17) or in c.itemSlot[id] (c.fitOutfits fills it
-- from the skins' heroes), the main hand of an item in c.rangedSlot in
-- 18; worn[slot] = id, and a body still in the player's gear keeps
-- worn.player. IsGeoReady (none with opts.noGeo) answers true from the
-- c.geoFrames + 1th poll after the last change of dress, never with
-- c.geoStuck. GetItemTransmogInfo(slot) (none with opts.noReadback)
-- answers { appearanceID = id } for a worn slot, nil for an empty one or
-- one in c.readbackNil; with c.readbackPlayer, a slot the player's own
-- gear holds (every slot of a body in it, every slot not tried on of a
-- body partly in it) answers { appearanceID = 77777 }. A unit's
-- GetActiveBoundingBox answers c.unitBox
-- (a human's by default; false: nothing). c.unitActors lists the actors
-- that took a unit. c.followModel("player") (and UNIT_MODEL_CHANGED fired
-- for it, with c.followUnit) puts every unit actor back in the player's
-- gear. c.heroProblem(expected) tells what is wrong when a unit actor
-- shows (its scene visible at an effective alpha above 0) without
-- wearing exactly expected (slot -> id), with its geometry not ready, or
-- in the player's own gear.
--
-- C_Item (none with opts.noItems): RequestLoadItemDataByID counts in
-- c.itemRequests and puts the item's data in c.itemDelay[id] (0.2 by
-- default) seconds later, never for c.itemNever[id];
-- IsItemDataCachedByID (none with opts.noCachedCheck) and
-- GetItemNameByID (c.itemNames[id] or "Item <id>") answer once it is in.
-- c.itemCalls counts every C_Item call.
--
-- SetPortraitTextureFromCreatureDisplayID (none with opts.noPortrait)
-- puts r.portrait on a texture r and counts in c.calls; a texture's
-- SetAtlas sets r.atlas to the name it is given, for the atlases in
-- c.atlases (keyed in lower case, as the client matches names in any
-- case: each { width, height }; Forever's elite frames by default, and a
-- test may replace the table), and C_Texture.GetAtlasInfo answers them. A
-- texture holds one image: a file, a colour, a portrait or an atlas, and
-- setting one clears the others. Argument types, layers and sublevels
-- are checked as the client checks them; SetAtlas also refuses an atlas
-- the client lacks, which the client would only fail to draw.
--
-- geterrorhandler gives a handler that counts in c.handled and appends
-- each message to c.errors once a test installed it (c.recordErrors()),
-- otherwise to T.handedErrors, which fails the running test. With
-- opts.scriptErrors every script, event, slash command and timer runs as
-- the client runs it: an error stops there, goes to the handler (counted
-- in c.clientReports) and the caller goes on; c.scriptDepth counts the
-- scripts running. With opts.inject, c.inject counts, while armed, each
-- widget method a file of the addon calls and that inject.filter() (nil:
-- any) lets through, in inject.n, its "file:line method" in inject.sites;
-- the call numbered inject.target raises "KK-INJECTED <n> <method>" and
-- sets inject.fired to that text. c.fieldProblems() lists every region
-- field the mock keeps its own state under that holds a value of another
-- kind.
--
-- Chat: every entry point that posts a line (C_ChatInfo.SendChatMessage,
-- the global of the same name, C_ChatInfo.SendAddonMessage and
-- C_BattleNet.SendGameData) appends { api, text, chatType } to c.sent, on
-- every client; an addon message, and game data to a Battle.net friend's
-- game account, add their prefix and target. SendAddonMessage raises with
-- c.addonRaise, else answers c.addonResult (Enum.SendAddonMessageResult,
-- Success 0 by default) and calls c.onAddonSend(prefix, text, chatType,
-- target) when set; SendGameData does the same, with chatType "BN".
-- RegisterAddonMessagePrefix keeps the prefix in c.prefixes and answers
-- 0, or 1 for a prefix registered already, 2 for a bad one, c.prefixResult
-- when set; it raises with c.prefixRaise. c.addonMessage(prefix, text,
-- channel, sender) fires CHAT_MSG_ADDON as the client does. During the
-- C_ChatInfo send, c.chatForbid fires ADDON_ACTION_FORBIDDEN and
-- c.chatBlock ADDON_ACTION_BLOCKED for the addon, and c.chatRefuse makes
-- it raise. It also refuses, as the game does, a line sent outside a
-- button's click to Say when c.indoors is not set, and to Guild when
-- c.guildLinked is (the guild's chat linked to Discord); such a line keeps
-- refused = true in c.sent. The rules are other addon authors' reports from
-- the live game (github.com/Stanzilla/WoWUIBugs/issues/904,
-- github.com/Spotnick2/AltStable/issues/677); that a button's click counts
-- is one report (github.com/heyaapl/GuildAchieves/pull/3), and others saw
-- some clicks refused. c.onChatSend(text, chatType), if set, runs inside
-- the call, for what happens while a line goes out. C_ChatInfo.InChatMessagingLockdown answers c.chatLockdown,
-- IsInGuild c.inGuild, C_Club.GetGuildClubId c.guildClub (nil by default:
-- the client names no guild), C_GuildInfo.MemberExistsByName reads the set
-- c.guildRoster (nil: no answer), IsInGroup c.inGroup for the home category
-- (LE_PARTY_CATEGORY_HOME, 1) or no category. c.EVENTS is the set of
-- events a frame may register.
--
-- Friends, none by default: c.friends lists the characters on the friends
-- list, { name, guid, connected } as GetFriendInfoByIndex answers them;
-- c.bnFriends the Battle.net friends, { battleTag, games } with games the
-- game accounts signed in, { gameAccountID, clientProgram, wowProjectID,
-- isOnline, playerGuid }. BNGetInfo answers c.bnAccount third, and
-- C_BattleNet.GetAccountInfoByID c.appearOffline for it. c.gameData(
-- prefix, text, gameAccountID) fires BN_CHAT_MSG_ADDON as the client does.
--
-- Flights: UnitOnTaxi("player") answers c.onTaxi == true. TakeTaxiNode
-- (the call a flight map makes when the player picks a destination)
-- appends its slot to c.taxiTaken; c.takeTaxi(slot) calls it through the
-- global, as the flight map does, so a hook on it runs.
-- hooksecurefunc(name, fn) runs fn after the global function name, with
-- its arguments, and raises for a name that holds no function.
--
-- UnitIsAFK("player") answers c.afk == true, and IsPlayerMoving
-- c.moving == true.
--
-- C_Timer.After (none with opts.noTimer) queues its function on the
-- mock's clock: c.frame(elapsed) runs every timer due once the clock has
-- moved; c.advance(seconds, step) runs frames until seconds have passed.
-- GetServerTime (none with opts.noServerTime) answers c.serverTime plus
-- the clock's whole seconds. GetAddOnMetadata answers c.tocVersion for
-- the Version field ("test" by default: no version number). UnitName
-- answers c.playerName and c.playerSurname for "player".
--
-- With opts.settings the client has the game's settings panel, Settings:
-- c.panel.categories lists each vertical-list category (name, id,
-- registered as an AddOn category, its settings), c.panel.settings maps
-- each variable to its proxy setting (varType, label, default, GetValue,
-- SetValue, SetValueToDefault), c.panel.controls lists each checkbox and
-- dropdown (kind, setting, tooltip, options, parent, predicate) and
-- c.panel.opened the ids OpenToCategory opened (it raises with
-- c.settingsOpenFails). Arguments are checked as the client checks them,
-- a setting's setter runs only for a value that differs from its getter's
-- and is of the setting's type, and a variable registers once.
-- c.settingsDefaults(id) is the panel's Defaults button for category id,
-- or for every category when id is nil: each setting with a default is
-- set to it, a setting with a nil default is left. While
-- c.settingsRaise names a function of Settings, that function raises.
--
-- Without options the mock resolves every rectangle afresh on each read.
-- With opts.lazyRects it lays regions out as Forever 1.60 did in game on
-- 2026-12-22, when the pause menu of a window first shown after a
-- /reload drew nothing (IsRectValid false, GetRect no value) until the
-- window was anchored again. A region is laid out at the end of a frame,
-- or when its rectangle is read, once it or an ancestor was anchored,
-- sized or given a new scale, or moved with StopMovingOrSizing (a drag
-- ends there); a SetScale to the scale it has lays nothing out. A region
-- laid out with no rectangle keeps none, whatever happens later to a
-- region it is anchored to that is not its ancestor: the client draws
-- nothing of it and c.click refuses its buttons. A region laid out with
-- a rectangle follows every region it is anchored to. Inferred, not read:
-- a region other than a font string has no rectangle without a size or
-- two opposite anchors (the board, which has neither until the window's
-- first show, is the only region the menu hung from).

local T = ...
local Loader = T.Loader

local Client = {}

local SCREEN_W, SCREEN_H = 1920, 1080

local H_PART = { TOPLEFT = "LEFT", LEFT = "LEFT", BOTTOMLEFT = "LEFT", TOP = "CENTER", CENTER = "CENTER",
  BOTTOM = "CENTER", TOPRIGHT = "RIGHT", RIGHT = "RIGHT", BOTTOMRIGHT = "RIGHT" }
local V_PART = { TOPLEFT = "TOP", TOP = "TOP", TOPRIGHT = "TOP", LEFT = "CENTER", CENTER = "CENTER",
  RIGHT = "CENTER", BOTTOMLEFT = "BOTTOM", BOTTOM = "BOTTOM", BOTTOMRIGHT = "BOTTOM" }

-- The anchor points, in the order a tie between two is settled.
local POINTS = { "TOPLEFT", "TOP", "TOPRIGHT", "LEFT", "CENTER", "RIGHT", "BOTTOMLEFT", "BOTTOM", "BOTTOMRIGHT" }
-- Where point lies on the rectangle l, b, w, h.
local function spot(point, l, b, w, h)
  local hp, vp = H_PART[point], V_PART[point]
  return l + (hp == "LEFT" and 0 or hp == "CENTER" and w / 2 or w),
    b + (vp == "BOTTOM" and 0 or vp == "CENTER" and h / 2 or h)
end

-- The font objects the addon may use, with the height of one line of
-- each in pixels at scale 1 (Forever's font sizes).
local FONTS = {
  GameFontNormal = 12, GameFontNormalSmall = 10, GameFontNormalLarge = 16,
  GameFontHighlight = 12, GameFontHighlightSmall = 10, GameFontHighlightLarge = 16,
  GameFontDisableSmall = 10, NumberFontNormalSmall = 10, GameFontNormalLargeOutline = 16,
  GameFontNormalOutline = 12,
}
-- What GetFont answers for a font string of each font: Friz Quadrata's
-- file, and the font's flags ("" for none). GameFontNormalLargeOutline's
-- is SystemFont_Shadow_Large_Outline's and GameFontNormalOutline's is
-- SystemFont_Shadow_Med1_Outline's (Fonts.xml): outline NORMAL, which the
-- client reads back as OUTLINE.
local FONT_FILE = "Fonts\\FRIZQT__.TTF"
local FONT_FLAGS = { GameFontNormalLargeOutline = "OUTLINE", GameFontNormalOutline = "OUTLINE" }
local TEMPLATES = { UIPanelButtonTemplate = true, UIPanelCloseButton = true, UICheckButtonTemplate = true,
  UIRadioButtonTemplate = true }
local EVENTS = {
  ADDON_LOADED = true, PLAYER_LOGIN = true, PLAYER_LOGOUT = true, PLAYER_ENTERING_WORLD = true,
  PLAYER_REGEN_DISABLED = true, PLAYER_REGEN_ENABLED = true, PLAYER_GUILD_UPDATE = true,
  ADDON_ACTION_FORBIDDEN = true, ADDON_ACTION_BLOCKED = true, SAVED_VARIABLES_TOO_LARGE = true,
  UNIT_MODEL_CHANGED = true, CHAT_MSG_ADDON = true, BN_CHAT_MSG_ADDON = true,
  PLAYER_CONTROL_LOST = true, PLAYER_CONTROL_GAINED = true,
  LOADING_SCREEN_ENABLED = true, PARTY_INVITE_REQUEST = true, PLAYER_DEAD = true, PLAYER_FLAGS_CHANGED = true,
  READY_CHECK = true,
}
-- The scripts that make a frame take the mouse when set.
local MOUSE_SCRIPTS = { OnEnter = true, OnLeave = true, OnMouseDown = true, OnMouseUp = true, OnClick = true,
  OnDragStart = true, OnDragStop = true }
local LAYERS = { BACKGROUND = true, BORDER = true, ARTWORK = true, OVERLAY = true, HIGHLIGHT = true }
-- The blend modes and wrap modes the client knows (the strings of its
-- executable, on Forever and Classic Era).
local BLENDS = { DISABLE = true, BLEND = true, ALPHAKEY = true, ADD = true, MOD = true }
local WRAPS = { CLAMP = true, REPEAT = true, MIRROR = true, CLAMPTOBLACK = true, CLAMPTOBLACKADDITIVE = true,
  CLAMPTOWHITE = true }
local COUNTED = { "SetPoint", "SetSize", "SetWidth", "SetHeight", "SetAlpha", "SetColorTexture", "SetVertexColor",
  "SetTexture", "SetTexCoord", "SetDesaturated", "SetBlendMode", "SetText", "Show", "Hide", "SetAtlas",
  "SetPortraitTextureFromCreatureDisplayID", "SetFont" }
-- The atlases every mock client has, with Forever's sizes (UiTextureAtlasMember, build 70888: the
-- -c60 members of the elite frames, the 1x members of the settings gear).
local ATLASES = {
  ["ui-hud-unitframe-target-portraiton-boss-gold"] = { width = 100, height = 100 },
  ["ui-hud-unitframe-target-portraiton-boss-gold-winged"] = { width = 110, height = 90 },
  ["gm-icon-settings"] = { width = 40, height = 40 },
  ["gm-icon-settings-hover"] = { width = 40, height = 40 },
}

local function noop() end

-- GeoBox of the CreatureModelData rows of these creature displays'
-- models, the same in builds 70790 and 71542 for the first thirteen;
-- the rest read from build 71542.
local BOXES = {
  [4588] = { -0.89700078964, -0.85283696651, -0.23764196038, 0.92208856344, 0.96625226736, 1.46582758427 },
  [14584] = { -1.95296704769, -0.57557100058, -0.02153299935, 2.40619802475, 0.50916802883, 2.8306388855 },
  [16031] = { -3.35885167122, -7.21631193161, -0.22996124625, 1.16163158417, 7.16737365723, 6.7306933403 },
  [892] = { -2.71795201302, -0.86242687702, -0.04487223923, 1.05086278915, 0.58074557781, 1.47118353844 },
  [2281] = { -1.77626669407, -1.05972504616, -0.02234483883, 1.68342399597, 0.97693866491, 1.89316964149 },
  [2289] = { -1.53310501575, -0.92128574848, -0.07204398513, 1.77530431747, 0.85995972157, 1.85940146446 },
  [8571] = { -2.80540776253, -0.93281543255, -0.04487223551, 1.03433918953, 0.61772286892, 1.47118353844 },
  [864] = { -1.45546257496, -1.3177280426, -0.08035267889, 1.37830042839, 1.27769994736, 3.35168933868 },
  [15374] = { -0.97828859091, -1.65176844597, -0.00135932583, 0.88493412733, 1.64945888519, 3.96455550194 },
  [15375] = { -0.97828859091, -1.65176844597, -0.00135929568, 0.88493412733, 1.64945888519, 2.91912293434 },
  [14541] = { -3.17184138298, -3.15974164009, -0.31336665154, 3.15446996689, 3.16656804085, 3.99208235741 },
  [14542] = { -3.14699602127, -3.1353738308, -0.499314785, 3.1292116642, 3.14083433151, 4.33814573288 },
  [14554] = { -1.43494439125, -0.8853238225, -0.01364412718, 1.97914886475, 0.90242362022, 2.90508794785 },
  [165] = { -2.25667977333, -0.63441032171, 0.00169391732, 1.5867446661, 0.66541838646, 1.70278167725 },
  [704] = { -1.15695297718, -0.45210400224, -0.02809300087, 1.78358197212, 0.45203000307, 2.0954079628 },
  [838] = { -1.60811686516, -1.23132348061, -0.0808596313, 0.91967988014, 1.24399018288, 2.22608757019 },
  [1336] = { -5.36415624619, -2.95276927948, 0.04020152986, 2.50169658661, 2.59487104416, 5.19834661484 },
  [12168] = { -4.19222974777, -2.3429350853, -0.02287321538, 3.61927032471, 2.32849955559, 4.35388755798 },
  [525] = { -1.04100894928, -1.6808270216, 0.36620718241, 1.04388582706, 1.68463432789, 3.04342103004 },
  [5908] = { -0.46973791718, -0.56320512295, -0.01299019158, 0.38214719296, 0.55768430233, 2.10492134094 },
  [2684] = { -0.65310448408, -0.59358477592, -0.01545871235, 0.38849532604, 0.48158875108, 2.05590486526 },
}
local SCENE_METHODS = { "SetCameraPosition", "SetCameraOrientationByYawPitchRoll", "SetCameraFieldOfView",
  "SetCameraNearClip", "SetCameraFarClip", "SetLightVisible", "SetLightType", "SetLightDirection",
  "SetLightAmbientColor", "SetLightDiffuseColor", "SetPaused" }
local ACTOR_METHODS = { "SetUseCenterForOrigin", "SetPosition", "SetYaw", "SetAnimation",
  "SetSpellVisualKit", "SetParticleOverrideScale" }

function Client.new(opts)
  opts = opts or {}
  local c = {
    time = 0, cursorX = 0, cursorY = 0, inCombat = false,
    screenW = opts.screenW or SCREEN_W, screenH = opts.screenH or SCREEN_H,
    frames = {}, regions = {}, printed = {},
    created = { frames = 0, textures = 0, fonts = 0 },
  }
  local env = setmetatable({}, { __index = _G })
  env._G = env
  c.env = env

  -- Regions: what textures, font strings and frames share.
  local Region = {}
  Region.__index = Region

  local function region(kind, parent, proto)
    local r = setmetatable({ kind = kind, parent = parent, shown = true, points = {}, alpha = 1, scale = 1,
      children = {} }, proto)
    if parent then parent.children[#parent.children + 1] = r end
    c.regions[#c.regions + 1] = r
    return r
  end

  -- With opts.lazyRects, r and its descendants wait for their next
  -- layout (laidOut nil).
  local lazy = opts.lazyRects
  local function relayout(r)
    if not lazy then return end
    r.laidOut = nil
    for _, child in ipairs(r.children) do relayout(child) end
  end
  -- Sets r's explicit size, laying it out again when it changed.
  local function resize(r, w, h)
    if w ~= r.w or h ~= r.h then
      r.w, r.h = w, h
      relayout(r)
    end
  end

  function Region:IsShown() return self.shown end
  function Region:IsVisible()
    local r = self
    while r do
      if not r.shown then return false end
      r = r.parent
    end
    return true
  end

  -- The client's error handler, and how the client runs a script.
  c.handled, c.clientReports, c.scriptDepth = 0, 0, 0
  local function handler(msg)
    c.handled = c.handled + 1
    local list = c.errors or T.handedErrors
    list[#list + 1] = tostring(msg)
  end
  function c.recordErrors()
    c.errors = {}
    return c.errors
  end
  local function run(fn, ...)
    if not opts.scriptErrors then return fn(...) end
    c.scriptDepth = c.scriptDepth + 1
    local ok, err = pcall(fn, ...)
    c.scriptDepth = c.scriptDepth - 1
    if not ok then
      c.clientReports = c.clientReports + 1
      handler(err)
    end
  end
  c.runScript = run

  local function fire(r, script, ...)
    local fn = r.scripts and r.scripts[script]
    if fn then run(fn, r, ...) end
  end

  -- Runs OnShow or OnHide on r and every descendant that changed with it.
  local function visibilityChanged(r, script)
    fire(r, script)
    for _, child in ipairs(r.children) do
      if child.shown and child.scripts then visibilityChanged(child, script) end
    end
  end

  function Region:Show()
    if self.shown then return end
    local before = self:IsVisible()
    self.shown = true
    if not before and self:IsVisible() and self.scripts then visibilityChanged(self, "OnShow") end
  end
  function Region:Hide()
    if not self.shown then return end
    local before = self:IsVisible()
    self.shown = false
    if before and self.scripts then visibilityChanged(self, "OnHide") end
  end

  local function relative(self, rel)
    if rel == nil then return self.parent end
    if type(rel) == "string" then return env[rel] end
    return rel
  end

  local function setPoint(self, point, a, b, x, y)
    if not H_PART[point] then error("SetPoint: bad anchor " .. tostring(point), 2) end
    local rel, relPoint
    if type(a) == "number" then
      rel, relPoint, x, y = self.parent, point, a, b
    else
      rel = relative(self, a)
      if type(b) == "string" then
        relPoint = b
      else
        relPoint, x, y = point, b, x
      end
    end
    if not H_PART[relPoint] then error("SetPoint: bad relative anchor " .. tostring(relPoint), 2) end
    if rel == self then error("SetPoint: a region anchored to itself", 2) end
    local p = { point = point, rel = rel, relPoint = relPoint, x = x or 0, y = y or 0 }
    relayout(self)
    for i, q in ipairs(self.points) do
      if q.point == point then
        self.points[i] = p
        return
      end
    end
    self.points[#self.points + 1] = p
  end
  Region.SetPoint = setPoint
  function Region:ClearAllPoints()
    self.points = {}
    relayout(self)
  end
  function Region:SetAllPoints(rel)
    rel = relative(self, rel)
    self.points = {}
    setPoint(self, "TOPLEFT", rel, "TOPLEFT", 0, 0)
    setPoint(self, "BOTTOMRIGHT", rel, "BOTTOMRIGHT", 0, 0)
  end
  function Region:GetPoint(i)
    local p = self.points[i or 1]
    if not p then return nil end
    return p.point, p.rel, p.relPoint, p.x, p.y
  end
  function Region:SetSize(w, h) resize(self, w, h) end
  function Region:SetWidth(w) resize(self, w, self.h) end
  function Region:SetHeight(h) resize(self, self.w, h) end
  function Region:SetAlpha(a) self.alpha = a end
  function Region:GetAlpha() return self.alpha end

  -- The rectangle a region's anchors and size give, as left, bottom,
  -- width, height on the screen: its offsets and size count in its own
  -- effective scale. nil when its anchors do not fix it.
  local rect
  local function place(r, depth)
    depth = (depth or 0) + 1
    if depth > 50 then error("anchor loop", 0) end
    local s = r:GetEffectiveScale()
    local left, right, cx, top, bottom, cy
    for _, p in ipairs(r.points) do
      local rl, rb, rw, rh = rect(p.rel, depth)
      if not rl then return nil end
      local ax, ay = spot(p.relPoint, rl, rb, rw, rh)
      ax, ay = ax + p.x * s, ay + p.y * s
      local h, v = H_PART[p.point], V_PART[p.point]
      if h == "LEFT" then left = ax elseif h == "RIGHT" then right = ax else cx = ax end
      if v == "BOTTOM" then bottom = ay elseif v == "TOP" then top = ay else cy = ay end
    end
    local w, h = (r.w or 0) * s, (r.h or 0) * s
    if lazy and r.kind ~= "FontString" then w, h = r.w and r.w * s, r.h and r.h * s end
    if left and right then w = right - left
    elseif not w then return nil
    elseif left then right = left + w
    elseif right then left = right - w
    elseif cx then left = cx - w / 2
    else return nil end
    if bottom and top then h = top - bottom
    elseif not h then return nil
    elseif bottom then top = bottom + h
    elseif top then bottom = top - h
    elseif cy then bottom = cy - h / 2
    else return nil end
    return left, bottom, w, h
  end
  rect = function(r, depth)
    if r == c.UIParent then return 0, 0, c.screenW, c.screenH end
    if not lazy then return place(r, depth) end
    if r.laidOut == false then return nil end
    local l, b, w, h = place(r, depth)
    if r.laidOut == nil then r.laidOut = l ~= nil end
    return l, b, w, h
  end
  c.rect = rect

  -- The bottom of font string f's text on the screen. The mock gives a
  -- font string no height from its text, where the client gives it its
  -- lines' height: f's text ends a line of its font under its top, and
  -- a font string that hangs by its TOP from another's BOTTOM sits that
  -- other's line lower, down the whole chain.
  function c.textBottom(f)
    local _, b = rect(f)
    local r = f
    while r.kind == "FontString" do
      b = b - r.lineHeight * r:GetEffectiveScale()
      local pt = r.points[1]
      if #r.points ~= 1 or pt.point ~= "TOP" or pt.relPoint ~= "BOTTOM" then break end
      r = pt.rel
    end
    return b
  end

  -- Sizes and positions read back in the region's own scale.
  function Region:GetWidth()
    local _, _, w = rect(self)
    return w and w / self:GetEffectiveScale() or self.w or 0
  end
  function Region:GetHeight()
    local _, _, _, h = rect(self)
    return h and h / self:GetEffectiveScale() or self.h or 0
  end
  function Region:GetCenter()
    local l, b, w, h = rect(self)
    if not l then return nil end
    local s = self:GetEffectiveScale()
    return (l + w / 2) / s, (b + h / 2) / s
  end
  function Region:GetEffectiveScale()
    local s, r = 1, self
    while r do
      s = s * r.scale
      r = r.parent
    end
    return s
  end

  function Region:IsMouseOver()
    local l, b, w, h = rect(self)
    return l ~= nil and c.cursorX >= l and c.cursorX <= l + w and c.cursorY >= b and c.cursorY <= b + h
  end

  function Region:GetEffectiveAlpha()
    local a, r = 1, self
    while r do
      a = a * r.alpha
      r = r.parent
    end
    return a
  end

  -- Textures.
  local Texture = setmetatable({}, { __index = Region })
  Texture.__index = Texture
  local function numbers(what, ...)
    for i = 1, select("#", ...) do
      if type((select(i, ...))) ~= "number" then error(what .. ": argument " .. i .. " is not a number", 3) end
    end
  end
  local function sublevel(what, sub)
    if sub ~= nil and (type(sub) ~= "number" or sub ~= math.floor(sub) or sub < -8 or sub > 7) then
      error(what .. ": sublevel out of range", 3)
    end
  end
  -- What a texture shows: one image at a time.
  local function image(t, file, color, portrait, atlas)
    t.file, t.color, t.portrait, t.atlas = file, color, portrait, atlas
  end
  function Texture:SetColorTexture(r, g, b, a)
    numbers("SetColorTexture", r, g, b)
    if a ~= nil then numbers("SetColorTexture", a) end
    image(self, nil, { r, g, b, a })
  end
  function Texture:SetTexture(file, wrapH, wrapV)
    if file ~= nil and type(file) ~= "number" and type(file) ~= "string" then error("SetTexture: bad file", 2) end
    if wrapH ~= nil and not WRAPS[wrapH] or wrapV ~= nil and not WRAPS[wrapV] then
      error("SetTexture: bad wrap mode", 2)
    end
    image(self, file)
    self.wrapH, self.wrapV = wrapH, wrapV
  end
  function Texture:GetTexture() return self.file end
  function Texture:SetAtlas(name, useAtlasSize)
    if type(name) ~= "string" then error("SetAtlas: the atlas is not a string", 2) end
    local info = c.atlases[name:lower()]
    if not info then error("SetAtlas: no atlas " .. name, 2) end
    image(self, nil, nil, nil, name)
    if useAtlasSize then resize(self, info.width, info.height) end
  end
  function Texture:SetDesaturated(on) self.desaturated = on end
  function Texture:SetDrawLayer(layer, sub)
    if not LAYERS[layer] then error("SetDrawLayer: bad layer " .. tostring(layer), 2) end
    sublevel("SetDrawLayer", sub)
    self.layer, self.sublevel = layer, sub
  end
  -- The client's alpha argument defaults to 1.
  function Texture:SetVertexColor(r, g, b, a)
    numbers("SetVertexColor", r, g, b)
    if a ~= nil then numbers("SetVertexColor", a) end
    self.vertex = { r, g, b, a or 1 }
  end
  function Texture:SetTexCoord(...)
    local n = select("#", ...)
    if n ~= 4 and n ~= 8 then error("SetTexCoord: takes 4 or 8 coordinates", 2) end
    numbers("SetTexCoord", ...)
    self.texCoord = { ... }
  end
  function Texture:SetBlendMode(mode)
    if not BLENDS[mode] then error("SetBlendMode: bad mode " .. tostring(mode), 2) end
    self.blendMode = mode
  end
  Texture.SetSnapToPixelGrid, Texture.SetTexelSnappingBias = noop, noop

  -- Font strings.
  local FontString = setmetatable({}, { __index = Region })
  FontString.__index = FontString
  function FontString:SetText(text) self.text = text end
  function FontString:GetText() return self.text end
  function FontString:SetTextColor(r, g, b) self.textColor = { r, g, b } end
  FontString.SetJustifyH, FontString.SetJustifyV = noop, noop
  -- wrap: false once SetWordWrap(false) asks for one line.
  function FontString:SetWordWrap(on) self.wrap = on end
  -- The font's file, size in px and flags; SetFont replaces all three, and
  -- lineHeight follows the size.
  function FontString:GetFont() return self.fontFile, self.lineHeight, self.fontFlags end
  function FontString:SetFont(file, height, flags)
    if type(file) ~= "string" then error("SetFont: the file is not a string", 2) end
    if type(height) ~= "number" or height <= 0 then error("SetFont: bad height " .. tostring(height), 2) end
    if flags ~= nil and type(flags) ~= "string" then error("SetFont: the flags are not a string", 2) end
    self.fontFile, self.lineHeight, self.fontFlags = file, height, flags or ""
    return true
  end

  FontString.SetDrawLayer = Texture.SetDrawLayer

  -- Frames and buttons.
  local Frame = setmetatable({}, { __index = Region })
  Frame.__index = Frame
  local Button = setmetatable({}, { __index = Frame })
  Button.__index = Button

  function Frame:CreateTexture(name, layer, template, sub)
    if layer and not LAYERS[layer] then error("CreateTexture: bad layer " .. tostring(layer), 2) end
    sublevel("CreateTexture", sub)
    local t = region("Texture", self, Texture)
    t.layer, t.sublevel = layer, sub
    c.created.textures = c.created.textures + 1
    return t
  end
  function Frame:CreateFontString(name, layer, font)
    if font and not FONTS[font] then error("CreateFontString: unknown font " .. tostring(font), 2) end
    local f = region("FontString", self, FontString)
    f.font, f.lineHeight = font, font and FONTS[font]
    if font then f.fontFile, f.fontFlags = FONT_FILE, FONT_FLAGS[font] or "" end
    c.created.fonts = c.created.fonts + 1
    return f
  end
  function Frame:SetScript(script, fn)
    self.scripts[script] = fn
    if fn and MOUSE_SCRIPTS[script] then self.mouse = true end
  end
  function Frame:GetScript(script) return self.scripts[script] end
  function Frame:HookScript(script, fn)
    local before = self.scripts[script]
    self.scripts[script] = function(...)
      if before then before(...) end
      fn(...)
    end
  end
  function Frame:SetScale(s)
    if s ~= self.scale then
      self.scale = s
      relayout(self)
    end
  end
  function Frame:GetScale() return self.scale end
  function Frame:SetFrameLevel(n) self.level = n end
  -- A frame not given a level stands one above its parent.
  function Frame:GetFrameLevel()
    if self.level then return self.level end
    return self.parent and self.parent.GetFrameLevel and self.parent:GetFrameLevel() + 1 or 0
  end
  function Frame:SetFrameStrata(s) self.strata = s end
  function Frame:EnableMouse(on) self.mouse = on and true or false end
  function Frame:IsMouseEnabled() return self.mouse == true end
  function Frame:GetChildren()
    local out = {}
    for _, child in ipairs(self.children) do
      if child.scripts then out[#out + 1] = child end
    end
    return unpack(out)
  end
  function Frame:SetResizeBounds(a, b, x, y) self.bounds = { a, b, x, y } end
  function Frame:RegisterEvent(event)
    if not EVENTS[event] then error("RegisterEvent: unknown event " .. tostring(event), 2) end
    self.events[event] = true
  end
  Frame.SetClampedToScreen, Frame.SetDontSavePosition = noop, noop
  function Frame:SetMovable(on) self.movable = on and true or false end
  function Frame:SetResizable(on) self.resizable = on and true or false end

  -- The frame that follows the cursor, whether it is sized, and its
  -- rectangle and the cursor's position when it began; nil while none does.
  local held
  local function grab(f, sizing)
    local l, b, w, h = rect(f)
    held = { frame = f, sizing = sizing, l = l, b = b, w = w, h = h, x = c.cursorX, y = c.cursorY }
  end
  -- Anchors f by point alone to the same point of the screen, for the
  -- rectangle l, b, w, h.
  local function pin(f, point, l, b, w, h)
    local s = f:GetEffectiveScale()
    local x, y = spot(point, l, b, w, h)
    local sx, sy = spot(point, 0, 0, c.screenW, c.screenH)
    f.points = {}
    setPoint(f, point, c.UIParent, point, (x - sx) / s, (y - sy) / s)
  end
  -- Sizes f to w by h, then runs OnSizeChanged where the size changed.
  local function sizeTo(f, w, h)
    local watched = {}
    for _, g in ipairs(c.frames) do
      if g.scripts.OnSizeChanged and c.under(g, f) then
        watched[#watched + 1] = { g, g:GetWidth(), g:GetHeight() }
      end
    end
    resize(f, w, h)
    for _, was in ipairs(watched) do
      local g, gw, gh = was[1], was[1]:GetWidth(), was[1]:GetHeight()
      if gw ~= was[2] or gh ~= was[3] then fire(g, "OnSizeChanged", gw, gh) end
    end
  end
  local function follow()
    local f, l, b, w, h = held.frame, held.l, held.b, held.w, held.h
    local dx, dy = c.cursorX - held.x, c.cursorY - held.y
    if not held.sizing then return pin(f, "TOPLEFT", l + dx, b + dy, w, h) end
    local s, top, lim = f:GetEffectiveScale(), b + h, f.bounds or {}
    w = math.max(lim[1] or 0, math.min(lim[3] or math.huge, (w + dx) / s))
    h = math.max(lim[2] or 0, math.min(lim[4] or math.huge, (h - dy) / s))
    pin(f, "TOPLEFT", l, top - h * s, w * s, h * s)
    sizeTo(f, w, h)
  end
  function Frame:StartMoving()
    if not self.movable then error("StartMoving: the frame is not movable", 2) end
    grab(self, false)
  end
  function Frame:StartSizing(point)
    if not self.resizable then error("StartSizing: the frame is not resizable", 2) end
    if point ~= "BOTTOMRIGHT" then error("StartSizing: the mock sizes from BOTTOMRIGHT only", 2) end
    grab(self, true)
  end
  function Frame:StopMovingOrSizing()
    if not held or held.frame ~= self then return relayout(self) end
    follow()
    held = nil
    local l, b, w, h = rect(self)
    local nearest, least
    for _, point in ipairs(POINTS) do
      local x, y = spot(point, l, b, w, h)
      local sx, sy = spot(point, 0, 0, c.screenW, c.screenH)
      local d = (x - sx) ^ 2 + (y - sy) ^ 2
      if not least or d < least then nearest, least = point, d end
    end
    pin(self, nearest, l, b, w, h)
  end
  function Frame:RegisterForDrag(...)
    local list = {}
    for i = 1, select("#", ...) do
      local name = select(i, ...)
      if type(name) ~= "string" then error("RegisterForDrag: argument " .. i .. " is not a string", 2) end
      list[i] = name
    end
    self.drags = list
  end
  Frame.SetClipsChildren = noop
  function Frame:SetHitRectInsets(l, r, t, b)
    numbers("SetHitRectInsets", l, r, t, b)
    self.hitInsets = { l, r, t, b }
  end

  function Button:SetText(text) self.text = text end
  function Button:GetText() return self.text end
  function Button:SetEnabled(on) self.enabled = on and true or false end
  function Button:Enable() self.enabled = true end
  function Button:Disable() self.enabled = false end
  function Button:IsEnabled() return self.enabled end
  -- The clicks the button takes, as the client names them ("LeftButtonUp",
  -- "RightButtonUp", "AnyUp"...); a new button takes the left button's.
  function Button:RegisterForClicks(...)
    local list = {}
    for i = 1, select("#", ...) do
      local name = select(i, ...)
      if type(name) ~= "string" then error("RegisterForClicks: argument " .. i .. " is not a string", 2) end
      list[i] = name
    end
    self.clicks = list
  end
  Button.SetNormalTexture, Button.SetHighlightTexture, Button.SetPushedTexture = noop, noop, noop
  Button.SetNormalFontObject, Button.SetHighlightFontObject, Button.SetDisabledFontObject = noop, noop, noop

  local CheckButton = setmetatable({}, { __index = Button })
  CheckButton.__index = CheckButton
  function CheckButton:SetChecked(on) self.checked = on and true or false end
  function CheckButton:GetChecked() return self.checked end

  c.calls = {}
  -- By region, then by method; weak, so it holds no region.
  local callsOn
  function c.resetCalls()
    for _, name in ipairs(COUNTED) do c.calls[name] = 0 end
    callsOn = setmetatable({}, { __mode = "k" })
  end
  function c.callsOf(r, name)
    local own = callsOn[r]
    return own and own[name] or 0
  end
  c.resetCalls()
  for _, proto in ipairs({ Region, Texture, FontString, Frame, Button }) do
    for _, name in ipairs(COUNTED) do
      local fn = rawget(proto, name)
      if fn then
        proto[name] = function(self, ...)
          c.calls[name] = c.calls[name] + 1
          local own = callsOn[self]
          if not own then
            own = {}
            callsOn[self] = own
          end
          own[name] = (own[name] or 0) + 1
          return fn(self, ...)
        end
      end
    end
  end

  -- Model scenes and their actors.
  c.badDisplays, c.loadFrames, c.boxForm, c.modelCalls = {}, 1, "numbers", 0
  c.boxes = setmetatable({}, { __index = BOXES })
  c.faction, c.race = "Alliance", "Human"
  local ModelScene = setmetatable({}, { __index = Frame })
  ModelScene.__index = ModelScene
  local Actor = {}
  Actor.__index = Actor

  local function logCall(obj, name, ...)
    obj.log[#obj.log + 1] = { name, ... }
    obj.last[name] = { ... }
    c.modelCalls = c.modelCalls + 1
  end
  for _, name in ipairs(SCENE_METHODS) do
    ModelScene[name] = function(self, ...) logCall(self, name, ...) end
  end
  for _, name in ipairs(ACTOR_METHODS) do
    Actor[name] = function(self, ...) logCall(self, name, ...) end
  end
  function ModelScene:CreateActor()
    logCall(self, "CreateActor")
    local a = setmetatable({ scene = self, log = self.log, last = {}, polls = 0 }, Actor)
    self.actors[#self.actors + 1] = a
    return a
  end
  function Actor:SetModelByCreatureDisplayID(display)
    logCall(self, "SetModelByCreatureDisplayID", display)
    self.display, self.polls, self.unit = display, 0, nil
    self.ok = not c.badDisplays[display]
    return self.ok
  end
  function Actor:IsLoaded()
    logCall(self, "IsLoaded")
    self.polls = self.polls + 1
    return self.ok == true and self.polls > (self.unit and c.unitLoadFrames or c.loadFrames)
  end

  -- Items' data.
  c.items, c.itemRequests, c.itemDelay, c.itemNever, c.itemNames, c.itemCalls = {}, {}, {}, {}, {}, 0
  local function itemIn(id)
    local t = c.items[id]
    return t ~= nil and c.time >= t
  end

  -- The player's character.
  c.SECRET = setmetatable({}, { __tostring = function() return "secret" end })
  c.unitLoadFrames, c.unitBox, c.geoFrames, c.unitActors = 1, { -0.425, -0.55, 0, 0.425, 0.55, 2.1 }, 1, {}
  c.itemSlot, c.rangedSlot, c.tryOnAnswer, c.tryOnDefault, c.readbackNil = {}, {}, {}, 0, {}
  local HANDS = { MAINHANDSLOT = 16, SECONDARYHANDSLOT = 17 }
  function Actor:SetModelByUnit(unit, ...)
    logCall(self, "SetModelByUnit", unit, ...)
    if c.unitRaises then error("SetModelByUnit failed", 2) end
    if c.raceArgRaises and select("#", ...) >= 6 then error("SetModelByUnit: too many arguments", 2) end
    if type(unit) ~= "string" then error("SetModelByUnit: the unit is not a string", 2) end
    if not self.unitActor then
      self.unitActor = true
      c.unitActors[#c.unitActors + 1] = self
    end
    self.unit, self.display, self.polls, self.geoPolls, self.worn = unit, nil, 0, 0, "player"
    self.ok = not c.unitFails
    if c.unitFails then return false end
    if c.unitAnswer == "nothing" then return end
    if c.unitAnswer == "secret" then return c.SECRET end
    return true
  end
  function Actor:Undress()
    logCall(self, "Undress")
    self.worn, self.geoPolls = {}, 0
  end
  function Actor:ResetNextHandSlot()
    logCall(self, "ResetNextHandSlot")
  end
  function Actor:TryOn(link, hand)
    logCall(self, "TryOn", link, hand)
    if type(link) ~= "string" then error("TryOn: the item is not a link", 2) end
    local id = tonumber(link:match("^item:(%d+)$"))
    if not id then error("TryOn: a bad link " .. link, 2) end
    if hand ~= nil and not HANDS[hand] then error("TryOn: a bad hand " .. tostring(hand), 2) end
    if not self.unit then error("TryOn: no unit's model", 2) end
    self.geoPolls = 0
    if not itemIn(id) then return 3 end
    local answer = c.tryOnAnswer[id]
    if type(answer) == "table" then
      local first = answer[1]
      if #answer > 1 then table.remove(answer, 1) end
      answer = first
    end
    if answer == nil then answer = c.tryOnDefault end
    if answer == 1 or answer == 2 or answer == 3 then return answer end
    if answer == "silent" then return end
    if answer == "silentok" then return 0 end
    local slot = hand and HANDS[hand] or c.itemSlot[id]
    if not slot then error("TryOn: no slot known for item " .. id, 2) end
    if slot == 16 and c.rangedSlot[id] then slot = 18 end
    if self.worn == "player" then self.worn = { player = true } end
    self.worn[slot] = id
    if answer == "nothing" then return end
    if answer == "secret" then return c.SECRET end
    return answer
  end
  if not opts.noGeo then
    function Actor:IsGeoReady()
      logCall(self, "IsGeoReady")
      self.geoPolls = (self.geoPolls or 0) + 1
      return not c.geoStuck and self.geoPolls > c.geoFrames
    end
  end
  if not opts.noReadback then
    function Actor:GetItemTransmogInfo(slot)
      logCall(self, "GetItemTransmogInfo", slot)
      local worn = self.worn
      if c.readbackPlayer and (worn == "player" or type(worn) == "table" and worn.player and worn[slot] == nil) then
        return { appearanceID = 77777 }
      end
      local id = type(worn) == "table" and worn[slot]
      if not id or c.readbackNil[slot] then return nil end
      return { appearanceID = id }
    end
  end

  function c.followModel(unit)
    if unit ~= "player" then return end
    for _, a in ipairs(c.unitActors) do
      if a.unit then a.worn, a.geoPolls = "player", 0 end
    end
  end

  -- What is wrong with a unit actor that shows, or nil.
  function c.heroProblem(expected)
    for i, a in ipairs(c.unitActors) do
      local scene = a.scene
      if scene:IsVisible() and scene:GetEffectiveAlpha() > 0 then
        local worn = a.worn
        if type(worn) ~= "table" then return ("actor %d shows in %s's gear"):format(i, tostring(worn)) end
        if worn.player then return ("actor %d shows partly in the player's gear"):format(i) end
        for slot, id in pairs(expected) do
          if worn[slot] ~= id then
            return ("actor %d shows slot %d holding %s, not %d"):format(i, slot, tostring(worn[slot]), id)
          end
        end
        for slot, id in pairs(worn) do
          if expected[slot] == nil then return ("actor %d shows slot %s holding %s"):format(i, tostring(slot), id) end
        end
        if not opts.noGeo and (c.geoStuck or (a.geoPolls or 0) <= c.geoFrames) then
          return ("actor %d shows before its geometry is ready"):format(i)
        end
      end
    end
    return nil
  end

  -- c.itemSlot from the slots Skin.outfit gives each hero of skins at
  -- every best, with its whole tier 1 unlocked, and with each version of
  -- every outfit's pieces worn.
  function c.fitOutfits(Skin, skins, outfits)
    local ids, hands, slots = {}, {}, {}
    local fit = function(hero, best, wear, tier1)
      for i = 1, Skin.outfit(hero, best, ids, hands, slots, wear, tier1) do
        if not hands[i] then c.itemSlot[ids[i]] = slots[i] end
      end
    end
    local tier1 = {}
    for _, slot in ipairs(Skin.TIER1_SLOTS) do tier1[slot] = true end
    for _, skin in pairs(skins) do
      if skin.hero then
        for best = 0, Skin.PRESTIGE do fit(skin.hero, best) end
        fit(skin.hero, Skin.PRESTIGE, nil, tier1)
        for _, o in ipairs(outfits or {}) do
          for _, wear in pairs(o.faction or { o.pieces }) do fit(skin.hero, 0, wear) end
        end
      end
    end
  end

  -- The slots and items hero's outfit at best puts on the mock's actor,
  -- in wear's pieces when given, with the tier 1 slots of tier1 unlocked.
  function c.outfitWorn(Skin, hero, best, wear, tier1)
    local ids, hands, slots, out = {}, {}, {}, {}
    for i = 1, Skin.outfit(hero, best, ids, hands, slots, wear, tier1) do
      local slot = slots[i]
      if slot == 16 and not hands[i] and c.rangedSlot[ids[i]] then slot = 18 end
      out[slot] = ids[i]
    end
    return out
  end
  local function vector(x, y, z)
    if c.boxForm == "fields" then return { x = x, y = y, z = z } end
    return { GetXYZ = function() return x, y, z end }
  end
  function Actor:GetActiveBoundingBox()
    logCall(self, "GetActiveBoundingBox")
    local b
    if self.unit then
      b = self.ok and c.unitBox
    else
      b = self.ok and c.boxes[self.display]
    end
    if not b then return nil end
    if c.boxForm == "numbers" then return b[1], b[2], b[3], b[4], b[5], b[6] end
    return vector(b[1], b[2], b[3]), vector(b[4], b[5], b[6])
  end

  local function createFrame(kind, name, parent, template)
    if kind == "ModelScene" and opts.noModelScene then error("CreateFrame: unknown frame type ModelScene", 2) end
    if kind ~= "Frame" and kind ~= "Button" and kind ~= "CheckButton" and kind ~= "ModelScene" then
      error("CreateFrame: unexpected type " .. tostring(kind), 2)
    end
    if template and not TEMPLATES[template] then error("CreateFrame: unknown template " .. tostring(template), 2) end
    if parent == nil then parent = c.UIParent end
    local proto = ({ Button = Button, CheckButton = CheckButton, ModelScene = ModelScene })[kind] or Frame
    local f = region(kind, parent, proto)
    if kind == "ModelScene" then f.log, f.last, f.actors = {}, {}, {} end
    if kind == "CheckButton" then f.checked = false end
    if kind == "Button" or kind == "CheckButton" then f.mouse = true end
    f.scripts, f.events, f.enabled, f.template = {}, {}, true, template
    c.frames[#c.frames + 1] = f
    c.created.frames = c.created.frames + 1
    if name then env[name] = f end
    return f
  end

  c.UIParent = region("Frame", nil, Frame)
  c.UIParent.scripts, c.UIParent.events = {}, {}
  c.UIParent.w, c.UIParent.h = c.screenW, c.screenH

  local tooltip = createFrame("Frame", "GameTooltip")
  tooltip.shown = false
  function tooltip:SetOwner(owner, anchor) self.owner, self.anchor, self.lines = owner, anchor, {} end
  function tooltip:GetOwner() return self.owner end
  function tooltip:SetText(text) self.title = text end
  function tooltip:AddLine(text) self.lines[#self.lines + 1] = text end
  local menu = createFrame("Frame", "GameMenuFrame")
  menu.shown = false
  c.tooltip, c.gameMenu = tooltip, menu
  -- Forever's Minimap.xml: a 198 by 198 Minimap centred in a 215 by 226
  -- container whose top sits 30 below the top of a 256-wide cluster at
  -- UIParent's top right, 10 right of the cluster's centre.
  if not opts.noMinimap then
    c.minimap = createFrame("Frame", "Minimap", c.UIParent)
    c.minimap:SetSize(198, 198)
    c.minimap:SetPoint("CENTER", c.UIParent, "TOPRIGHT", -256 / 2 + 10, -30 - 226 / 2)
  end

  -- A seeded generator for the run seeds the addon draws.
  local state = 1
  function c.seedRandom(n) state = n end
  local mathCopy = setmetatable({
    random = function(a, b)
      state = (state * 1103515245 + 12345) % 2147483648
      return a + state % (b - a + 1)
    end,
  }, { __index = math })

  env.math = mathCopy
  env.UIParent = c.UIParent
  env.CreateFrame = createFrame
  env.GetTime = function() return c.time end
  env.InCombatLockdown = function() return c.inCombat end
  env.UnitOnTaxi = function(unit) return unit == "player" and c.onTaxi == true end
  env.IsPlayerMoving = function() return c.moving == true end
  env.UnitIsAFK = function(unit) return unit == "player" and c.afk == true end
  c.taxiTaken = {}
  env.TakeTaxiNode = function(slot) c.taxiTaken[#c.taxiTaken + 1] = slot end
  function c.takeTaxi(slot) env.TakeTaxiNode(slot) end
  env.hooksecurefunc = function(name, fn)
    local f = env[name]
    if type(f) ~= "function" then error("hooksecurefunc: " .. tostring(name) .. " is not a function", 2) end
    if type(fn) ~= "function" then error("hooksecurefunc: the hook is not a function", 2) end
    local function pack(...) return { n = select("#", ...), ... } end
    env[name] = function(...)
      local out = pack(f(...))
      fn(...)
      return unpack(out, 1, out.n)
    end
  end
  env.SlashCmdList = {}
  -- Timers run on the mock's clock: c.frame runs each one due, in the
  -- order of its due time, then of its creation.
  c.timers, c.timerCount = {}, 0
  if not opts.noTimer then
    env.C_Timer = {
      After = function(seconds, fn)
        if type(seconds) ~= "number" or seconds ~= seconds or seconds < 0 then error("C_Timer.After: bad delay", 2) end
        if type(fn) ~= "function" then error("C_Timer.After: not a function", 2) end
        c.timerCount = c.timerCount + 1
        c.timers[#c.timers + 1] = { due = c.time + seconds, n = c.timerCount, fn = fn }
      end,
    }
  end
  env.geterrorhandler = function() return handler end
  env.debugprofilestop = function() return c.time * 1000 end
  env.debugstack = function() return "stack" end
  env.GetCursorPosition = function() return c.cursorX, c.cursorY end
  env.UnitFactionGroup = function() return c.faction, c.faction and "Localized " .. c.faction end
  c.raceID = 1
  env.UnitRace = function() return c.race and "Localized " .. c.race, c.race, c.raceID end
  env.GetBuildInfo = function() return "1.15.9", "70576", "Nov 1 2026", 11509 end
  c.tocVersion = "test"
  env.C_AddOns = { GetAddOnMetadata = function(_, field) return field == "Version" and c.tocVersion or nil end }
  env.date = os.date
  c.serverTime = 1800000000
  if not opts.noServerTime then
    env.GetServerTime = function() return c.serverTime + math.floor(c.time) end
  end
  c.playerName, c.playerSurname = "Tester", "Mock"
  env.UnitName = function(unit)
    if unit == "player" then return c.playerName, c.playerSurname end
    return nil
  end
  c.atlases = setmetatable({}, { __index = ATLASES })
  env.C_Texture = {
    GetAtlasInfo = function(name)
      if type(name) ~= "string" then error("GetAtlasInfo: the atlas is not a string", 2) end
      local info = c.atlases[name:lower()]
      if not info then return nil end
      return { width = info.width, height = info.height, leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0,
        bottomTexCoord = 1, tilesHorizontally = false, tilesVertically = false, file = 1 }
    end,
  }
  if not opts.noPortrait then
    env.SetPortraitTextureFromCreatureDisplayID = function(t, display)
      if type(t) ~= "table" or getmetatable(t) ~= Texture then
        error("SetPortraitTextureFromCreatureDisplayID: not a texture", 2)
      end
      if type(display) ~= "number" or display ~= math.floor(display) or display <= 0 then
        error("SetPortraitTextureFromCreatureDisplayID: bad display " .. tostring(display), 2)
      end
      c.calls.SetPortraitTextureFromCreatureDisplayID = c.calls.SetPortraitTextureFromCreatureDisplayID + 1
      image(t, nil, nil, display)
    end
  end
  if not opts.noItems then
    env.C_Item = {
      RequestLoadItemDataByID = function(id)
        c.itemCalls = c.itemCalls + 1
        if type(id) ~= "number" then error("RequestLoadItemDataByID: the item is not a number", 2) end
        c.itemRequests[id] = (c.itemRequests[id] or 0) + 1
        if c.items[id] == nil and not c.itemNever[id] then c.items[id] = c.time + (c.itemDelay[id] or 0.2) end
      end,
      GetItemNameByID = function(id)
        c.itemCalls = c.itemCalls + 1
        if itemIn(id) then return c.itemNames[id] or ("Item " .. id) end
        return nil
      end,
    }
    if not opts.noCachedCheck then
      env.C_Item.IsItemDataCachedByID = function(id)
        c.itemCalls = c.itemCalls + 1
        return itemIn(id)
      end
    end
  end
  env.print = function(msg) c.printed[#c.printed + 1] = msg end
  env.KeystoneKeepDB = opts.saved
  c.EVENTS = EVENTS

  -- Chat.
  c.sent = {}
  local function sent(api, text, chatType)
    c.sent[#c.sent + 1] = { api = api, text = text, chatType = chatType }
  end
  local function addonSend(api, prefix, text, chatType, target)
    if type(prefix) ~= "string" or #prefix > 16 then error(api .. ": bad prefix", 3) end
    if type(text) ~= "string" or #text > 255 then error(api .. ": bad text", 3) end
    sent(api, text, chatType)
    c.sent[#c.sent].prefix, c.sent[#c.sent].target = prefix, target
    if c.addonRaise then error(api .. ": refused", 3) end
    local result = c.addonResult
    if c.onAddonSend then c.onAddonSend(prefix, text, chatType, target) end
    return result
  end
  env.C_ChatInfo = {
    SendChatMessage = function(text, chatType)
      sent("C_ChatInfo.SendChatMessage", text, chatType)
      if c.chatForbid or c.chatBlock or c.chatRefuse then c.sent[#c.sent].refused = true end
      if c.chatForbid then c.fire("ADDON_ACTION_FORBIDDEN", Loader.ADDON, "C_ChatInfo.SendChatMessage") end
      if c.chatBlock then c.fire("ADDON_ACTION_BLOCKED", Loader.ADDON, "C_ChatInfo.SendChatMessage") end
      if c.chatRefuse then error("SendChatMessage: refused", 2) end
      if not c.clicking and ((chatType == "SAY" and not c.indoors) or (chatType == "GUILD" and c.guildLinked)) then
        c.sent[#c.sent].refused = true
        c.fire("ADDON_ACTION_BLOCKED", Loader.ADDON, "UNKNOWN()")
      end
      if c.onChatSend then c.onChatSend(text, chatType) end
    end,
    SendAddonMessage = function(prefix, text, chatType, target)
      if chatType == "WHISPER" and type(target) ~= "string" then error("SendAddonMessage: no target", 2) end
      return addonSend("C_ChatInfo.SendAddonMessage", prefix, text, chatType, target)
    end,
    RegisterAddonMessagePrefix = function(prefix)
      if c.prefixRaise then error("RegisterAddonMessagePrefix: refused", 2) end
      if type(prefix) ~= "string" or prefix == "" or #prefix > 16 then return 2 end
      if c.prefixResult ~= nil then return c.prefixResult end
      if c.prefixes[prefix] then return 1 end
      c.prefixes[prefix] = true
      return 0
    end,
    InChatMessagingLockdown = function() return c.chatLockdown == true end,
  }
  env.SendChatMessage = function(text, chatType) sent("SendChatMessage", text, chatType) end
  c.prefixes, c.addonResult = {}, 0
  env.Enum = {
    SendAddonMessageResult = { Success = 0, AddonMessageThrottle = 3, NotInGroup = 5, ChannelThrottle = 8,
      AddOnMessageLockdown = 11, TargetOffline = 12 },
    RegisterAddonMessagePrefixResult = { Success = 0, DuplicatePrefix = 1, InvalidPrefix = 2, MaxPrefixes = 3 },
  }
  -- An addon message as the client delivers it.
  function c.addonMessage(prefix, text, channel, sender)
    c.fire("CHAT_MSG_ADDON", prefix, text, channel, sender, "", 0, 0, "", 0)
  end
  function c.gameData(prefix, text, gameAccountID)
    c.fire("BN_CHAT_MSG_ADDON", prefix, text, "WHISPER", gameAccountID)
  end
  c.friends, c.bnFriends, c.friendsAsked = {}, {}, 0
  env.GetNormalizedRealmName = function() return "Mockrealm" end
  env.C_FriendList = {
    IsLegacyFriendSystemEnabled = function() return true end,
    ShowFriends = function() c.friendsAsked = c.friendsAsked + 1 end,
    GetNumFriends = function() return #c.friends end,
    GetFriendInfoByIndex = function(i) return c.friends[i] end,
  }
  c.bnAccount, c.appearOffline = 1, false
  env.BNET_CLIENT_WOW, env.WOW_PROJECT_ID = "WoW", 20
  env.BNGetNumFriends = function() return #c.bnFriends end
  env.BNGetInfo = function() return nil, "Tester#1234", c.bnAccount end
  env.C_BattleNet = {
    GetFriendAccountInfo = function(i)
      local f = c.bnFriends[i]
      return f and { battleTag = f.battleTag, bnetAccountID = 100 + i } or nil
    end,
    GetFriendNumGameAccounts = function(i) return c.bnFriends[i] and #c.bnFriends[i].games or 0 end,
    GetFriendGameAccountInfo = function(i, j) return c.bnFriends[i] and c.bnFriends[i].games[j] or nil end,
    GetAccountInfoByID = function(id) return id == c.bnAccount and { appearOffline = c.appearOffline } or nil end,
    SendGameData = function(gameAccountID, prefix, text)
      if type(gameAccountID) ~= "number" then error("SendGameData: no game account", 2) end
      return addonSend("C_BattleNet.SendGameData", prefix, text, "BN", gameAccountID)
    end,
  }
  env.IsInGuild = function() return c.inGuild == true end
  env.C_Club = { GetGuildClubId = function() return c.inGuild and c.guildClub or nil end }
  env.C_GuildInfo = { MemberExistsByName = function(name)
    if c.guildRoster == nil then return nil end
    return c.guildRoster[name] == true
  end }
  env.LE_PARTY_CATEGORY_HOME = 1
  env.IsInGroup = function(category) return c.inGroup == true and (category == nil or category == 1) end

  -- The game's settings panel (Blizzard_Settings_Shared).
  if opts.settings then
    local panel = { categories = {}, settings = {}, controls = {}, opened = {} }
    c.panel = panel
    local function valueOf(v)
      if type(v) == "function" then return v() end
      return v
    end
    local Setting = {}
    Setting.__index = Setting
    function Setting:GetVariable() return self.variable end
    function Setting:GetVariableType() return self.varType end
    function Setting:GetName() return self.label end
    function Setting:GetValue() return self.getValue() end
    function Setting:GetDefaultValue() return valueOf(self.default) end
    function Setting:ApplyValue(value)
      if self.getValue() ~= value then
        if type(value) ~= self.varType then
          error(("SetValue '%s' requires '%s' type, not '%s' type."):format(self.label, self.varType, type(value)), 2)
        end
        self.setValue(value)
      end
    end
    function Setting:SetValue(value) self:ApplyValue(value) end
    function Setting:SetValueToDefault()
      local default = valueOf(self.default)
      if default == nil then return false end
      self:ApplyValue(default)
      return true
    end
    local Control = {}
    Control.__index = Control
    function Control:SetParentInitializer(parent, predicate) self.parent, self.predicate = parent, predicate end
    local nextId = 0
    local function category(cat)
      for _, x in ipairs(panel.categories) do
        if x == cat then return x end
      end
      error("not a settings category", 3)
    end
    local function control(kind, cat, setting, options, tooltip)
      category(cat)
      if getmetatable(setting) ~= Setting then error(kind .. ": not a setting", 3) end
      local ctl = setmetatable({ kind = kind, category = cat, setting = setting, options = options, tooltip = tooltip },
        Control)
      panel.controls[#panel.controls + 1] = ctl
      return ctl
    end
    env.Settings = {
      VarType = { Boolean = "boolean", String = "string", Number = "number" },
      Default = { True = true, False = false },
      RegisterVerticalLayoutCategory = function(name)
        if type(name) ~= "string" then error("RegisterVerticalLayoutCategory: the name is not a string", 2) end
        nextId = nextId + 1
        local cat = { name = name, id = nextId, registered = false, settings = {} }
        function cat:GetID() return self.id end
        function cat:GetName() return self.name end
        panel.categories[#panel.categories + 1] = cat
        return cat, { category = cat }
      end,
      RegisterProxySetting = function(cat, variable, variableType, name, defaultValue, getValue, setValue)
        category(cat)
        if variableType == nil then
          assert(defaultValue ~= nil, "RegisterProxySetting: no type and no default")
          variableType = type(valueOf(defaultValue))
        end
        if type(valueOf(name)) ~= "string" then error("RegisterProxySetting: the name is not a string", 2) end
        if type(variable) ~= "string" then error("RegisterProxySetting: the variable is not a string", 2) end
        if type(variableType) ~= "string" then error("RegisterProxySetting: the variable type is not a string", 2) end
        if defaultValue ~= nil and type(valueOf(defaultValue)) ~= variableType then
          error("RegisterProxySetting: the default's type is not the variable type", 2)
        end
        if type(getValue) ~= "function" or type(setValue) ~= "function" then
          error("RegisterProxySetting: the getter or the setter is not a function", 2)
        end
        if panel.settings[variable] then error("RegisterProxySetting: " .. variable .. " is registered already", 2) end
        local setting = setmetatable({ variable = variable, varType = variableType, label = valueOf(name),
          default = defaultValue, getValue = getValue, setValue = setValue, category = cat }, Setting)
        panel.settings[variable] = setting
        cat.settings[#cat.settings + 1] = setting
        return setting
      end,
      CreateCheckbox = function(cat, setting, tooltip)
        if getmetatable(setting) == Setting and setting.varType ~= "boolean" then
          error("CreateCheckbox: the setting is not a boolean", 2)
        end
        return control("checkbox", cat, setting, nil, tooltip)
      end,
      CreateDropdown = function(cat, setting, options, tooltip)
        if options == nil then error("CreateDropdown: no options", 2) end
        return control("dropdown", cat, setting, options, tooltip)
      end,
      CreateControlTextContainer = function()
        local container = { data = {} }
        function container:Add(value, label, tip)
          local d = { text = label, label = label, tooltip = tip, value = value }
          self.data[#self.data + 1] = d
          return d
        end
        function container:GetData() return self.data end
        return container
      end,
      RegisterAddOnCategory = function(cat)
        category(cat)
        if cat.registered then error("RegisterAddOnCategory: registered already", 2) end
        cat.registered = true
      end,
      OpenToCategory = function(id)
        if c.settingsOpenFails then error("OpenSettingsPanel: refused", 2) end
        panel.opened[#panel.opened + 1] = id
      end,
    }
    for name, fn in pairs(env.Settings) do
      if type(fn) == "function" then
        env.Settings[name] = function(...)
          if c.settingsRaise == name then error(name .. ": refused", 2) end
          return fn(...)
        end
      end
    end
    function c.settingsDefaults(id)
      local list = {}
      for _, cat in ipairs(panel.categories) do
        if id == nil or cat.id == id then
          for _, s in ipairs(cat.settings) do list[#list + 1] = s end
        end
      end
      for _, s in ipairs(list) do s:SetValueToDefault() end
      return #list
    end
  end

  function c.load(rel, ns)
    local chunk = assert(loadfile((opts.root or T.root) .. "/KeystoneKeep/" .. rel))
    if rel:match("^Sim/") or rel:match("^Content/") then
      setfenv(chunk, Loader.makeEnv())
    else
      setfenv(chunk, env)
    end
    chunk(Loader.ADDON, ns)
  end

  function c.loadAddon()
    local ns = {}
    local toc = T.readFile((opts.root or T.root) .. "/KeystoneKeep/KeystoneKeep.toc")
    for _, rel in ipairs(T.Lint.addonFiles(toc)) do c.load(rel, ns) end
    -- Always the working copy's: opts.root may be an unpacked release,
    -- which holds the addon folder alone.
    Loader.loadFixture(T.root, ns)
    c.ns = ns
    return ns
  end

  -- Sends event to every frame registered for it, in creation order.
  function c.fire(event, ...)
    if event == "UNIT_MODEL_CHANGED" and c.followUnit then c.followModel(...) end
    for _, f in ipairs(c.frames) do
      if f.events[event] then run(f.scripts.OnEvent, f, event, ...) end
    end
  end

  -- Loads the addon and logs in, as the client does at startup.
  function c.start()
    local ns = c.loadAddon()
    c.fire("ADDON_LOADED", Loader.ADDON)
    c.fire("PLAYER_LOGIN")
    c.fire("PLAYER_ENTERING_WORLD")
    return ns
  end

  -- One rendered frame of elapsed seconds: every visible frame's OnUpdate.
  function c.frame(elapsed)
    c.time = c.time + elapsed
    if held then follow() end
    for _, f in ipairs(c.frames) do
      local fn = f.scripts.OnUpdate
      if fn and f:IsVisible() then run(fn, f, elapsed) end
    end
    local due, keep = {}, {}
    for _, t in ipairs(c.timers) do
      if t.due <= c.time then due[#due + 1] = t else keep[#keep + 1] = t end
    end
    if #due > 0 then
      c.timers = keep
      table.sort(due, function(a, b)
        if a.due ~= b.due then return a.due < b.due end
        return a.n < b.n
      end)
      for _, t in ipairs(due) do run(t.fn) end
    end
    if lazy then
      for _, r in ipairs(c.regions) do
        if r.laidOut == nil then rect(r) end
      end
    end
  end

  -- Frames of step seconds (0.1 by default) until seconds have passed.
  function c.advance(seconds, step)
    step = step or 0.1
    local n = math.floor(seconds / step + 0.5)
    for _ = 1, n do c.frame(step) end
  end

  -- Types a slash command into the chat box.
  function c.slash(line)
    local cmd, rest = line:match("^(%S+)%s*(.-)$")
    cmd = cmd:lower()
    for key, fn in pairs(env.SlashCmdList) do
      local i = 1
      while env["SLASH_" .. key .. i] do
        if env["SLASH_" .. key .. i] == cmd then return run(fn, rest) end
        i = i + 1
      end
    end
    error("no slash command " .. cmd, 2)
  end

  -- Whether button b takes a click of mouseButton ("LeftButton",
  -- "RightButton"...): its RegisterForClicks list names it or "AnyUp".
  local function takes(b, mouseButton)
    for _, name in ipairs(b.clicks or { "LeftButtonUp" }) do
      if name == mouseButton .. "Up" or name == "AnyUp" then return true end
    end
    return false
  end

  -- Raises, naming what, when frame f does not take the mouse.
  local function needsMouse(f, what)
    if not f.mouse then error(what .. " a frame that does not take the mouse: " .. tostring(f.text or f.kind), 3) end
  end

  -- A click on button b, which must be on screen and enabled, with
  -- mouseButton (the left one by default), which b must take: the client
  -- delivers no other.
  function c.click(b, mouseButton)
    mouseButton = mouseButton or "LeftButton"
    if not b:IsVisible() then error("click on a button that is not shown: " .. tostring(b.text), 2) end
    if not b.enabled then error("click on a disabled button: " .. tostring(b.text), 2) end
    needsMouse(b, "click on")
    if lazy and not rect(b) then error("click on a button the client does not draw: " .. tostring(b.text), 2) end
    if not takes(b, mouseButton) then error(mouseButton .. " click on a button that does not take it", 2) end
    if b.kind == "CheckButton" then b.checked = not b.checked end
    local fn = b.scripts.OnClick
    if fn then
      c.clicking = true
      run(fn, b, mouseButton, false)
      c.clicking = false
    end
  end

  -- The cursor moved through each position of path, one frame of 0.05 s
  -- at each.
  local function moveCursor(path)
    for _, p in ipairs(path) do
      c.cursorX, c.cursorY = p[1], p[2]
      c.frame(0.05)
    end
  end

  -- A drag of frame f with the left button, along path.
  function c.drag(f, path, atEnd)
    if not f:IsVisible() then error("drag of a frame that is not shown", 2) end
    local registered = false
    for _, name in ipairs(f.drags or {}) do
      if name == "LeftButton" then registered = true end
    end
    if not registered then error("drag of a frame that does not take the left button's", 2) end
    needsMouse(f, "drag of")
    c.cursorX, c.cursorY = path[1][1], path[1][2]
    local fn = f.scripts.OnDragStart
    if fn then run(fn, f, "LeftButton") end
    moveCursor(path)
    if atEnd then atEnd() end
    fn = f.scripts.OnDragStop
    if fn and f:IsVisible() and f.mouse then run(fn, f) end
  end

  -- The mouse pressed on frame f.
  function c.mouseDown(f, mouseButton)
    if not f:IsVisible() then error("mouse down on a frame that is not shown", 2) end
    needsMouse(f, "mouse down on")
    local fn = f.scripts.OnMouseDown
    if fn then run(fn, f, mouseButton or "LeftButton") end
  end

  -- The left button held down on frame f along path, then let go: the
  -- release goes to f wherever the cursor is.
  function c.hold(f, path, atEnd)
    c.cursorX, c.cursorY = path[1][1], path[1][2]
    c.mouseDown(f)
    moveCursor(path)
    if atEnd then atEnd() end
    local fn = f.scripts.OnMouseUp
    if fn and f:IsVisible() and f.mouse then run(fn, f, "LeftButton") end
  end

  function c.compartment()
    local toc = T.readFile((opts.root or T.root) .. "/KeystoneKeep/KeystoneKeep.toc")
    run(env[toc:match("## AddonCompartmentFunc: ([%w_]+)")], Loader.ADDON, "LeftButton")
  end

  -- Raises on a file that is not a list of <Binding> elements, each with
  -- a name, a category and a script.
  function c.keyBindings()
    local text = T.readFile((opts.root or T.root) .. "/KeystoneKeep/Bindings.xml"):gsub("<!%-%-.-%-%->", "")
    local inner = text:match("^%s*<Bindings>(.*)</Bindings>%s*$")
    if not inner then error("Bindings.xml: no <Bindings> element", 2) end
    local out = {}
    local rest = inner:gsub("<Binding%s+([^<>]*)>([^<>&]*)</Binding>", function(attributes, script)
      local a = {}
      local left = attributes:gsub('(%w+)="([^"]*)"%s*', function(k, v) a[k] = v return "" end)
      if left ~= "" or not a.name or not a.category then error("Bindings.xml: bad attributes " .. attributes, 0) end
      local fn = assert(loadstring("local keystate = ... " .. script, "=" .. a.name))
      setfenv(fn, env)
      local section, name = env[a.category], env["BINDING_NAME_" .. a.name]
      out[#out + 1] = { action = a.name, script = fn, name = name or a.name,
        section = type(section) == "string" and section or a.category }
      return ""
    end)
    if rest:match("%S") then error("Bindings.xml: not a <Binding>: " .. rest, 2) end
    return out
  end

  function c.pressBinding(action)
    for _, b in ipairs(c.keyBindings()) do
      if b.action == action then return run(b.script, "down") end
    end
    error("no binding " .. tostring(action), 2)
  end

  -- The pointer entering frame f.
  function c.hover(f)
    needsMouse(f, "hover of")
    local fn = f.scripts.OnEnter
    if fn then run(fn, f) end
    fn = f.scripts.OnLeave
    if fn then run(fn, f) end
  end

  -- The visible buttons whose label is text.
  function c.buttons(text)
    local out = {}
    for _, f in ipairs(c.frames) do
      if f.kind == "Button" and f.text == text and f:IsVisible() then out[#out + 1] = f end
    end
    return out
  end

  -- The one visible button labelled text; raises unless exactly one shows.
  function c.button(text)
    local list = c.buttons(text)
    if #list ~= 1 then error(("%d buttons labelled %s"):format(#list, tostring(text)), 2) end
    return list[1]
  end

  -- Whether r is f or lies under it.
  local function under(r, f)
    while r do
      if r == f then return true end
      r = r.parent
    end
    return false
  end
  c.under = under

  -- The visible frames that take the mouse, of f and those under it.
  function c.takesMouse(f)
    local out = {}
    for _, g in ipairs(c.frames) do
      if g.mouse and g:IsVisible() and under(g, f) then out[#out + 1] = g end
    end
    return out
  end

  -- The visible textures under f placed by a single centre anchor: the
  -- board's entities and effects.
  function c.drawn(f)
    local n = 0
    for _, r in ipairs(c.regions) do
      if r.kind == "Texture" and under(r, f) and r:IsVisible() and #r.points == 1 and r.points[1].point == "CENTER" then
        n = n + 1
      end
    end
    return n
  end

  -- The messages printed to chat since the last call.
  function c.takePrinted()
    local out = c.printed
    c.printed = {}
    return out
  end

  -- The fields the mock keeps a region's state under, each with a check
  -- of the value it holds.
  local function plain(v) return type(v) == "table" and getmetatable(v) == nil end
  local function isRegion(v) return type(v) == "table" and type(rawget(v, "children")) == "table" end
  local function list(v, item)
    if not plain(v) then return false end
    local n = 0
    for k in pairs(v) do
      if type(k) ~= "number" then return false end
      n = n + 1
    end
    for i = 1, n do
      if v[i] == nil or (item and not item(v[i])) then return false end
    end
    return true
  end
  local function map(v, value)
    if not plain(v) then return false end
    for k, x in pairs(v) do
      if type(k) ~= "string" or type(x) ~= value then return false end
    end
    return true
  end
  local function optional(...)
    local kinds = { ... }
    return function(v)
      if v == nil then return true end
      for _, kind in ipairs(kinds) do
        if type(v) == kind then return true end
      end
      return false
    end
  end
  local function optionalPlain(v) return v == nil or plain(v) end
  local function anchor(p)
    return plain(p) and H_PART[p.point] ~= nil and H_PART[p.relPoint] ~= nil and type(p.x) == "number"
      and type(p.y) == "number" and (p.rel == nil or isRegion(p.rel))
  end
  local function number(v) return type(v) == "number" end
  local FIELDS = {
    kind = function(v) return type(v) == "string" end,
    parent = function(v) return v == nil or isRegion(v) end,
    shown = function(v) return type(v) == "boolean" end,
    points = function(v) return list(v, anchor) end,
    alpha = number, scale = number,
    children = function(v) return list(v, isRegion) end,
    w = optional("number"), h = optional("number"), laidOut = optional("boolean"),
    level = optional("number"), strata = optional("string"),
    mouse = optional("boolean"), movable = optional("boolean"), resizable = optional("boolean"),
    bounds = function(v) return v == nil or list(v, number) end,
    scripts = function(v) return v == nil or map(v, "function") end,
    events = function(v) return v == nil or map(v, "boolean") end,
    enabled = optional("boolean"), template = optional("string"),
    text = optional("string", "number"), textColor = optionalPlain, wrap = optional("boolean"),
    font = optional("string"), lineHeight = optional("number"),
    file = optional("string", "number"), color = optionalPlain, portrait = optional("number"),
    atlas = optional("string"), desaturated = optional("boolean"), layer = optional("string"),
    sublevel = optional("number"), vertex = optionalPlain, texCoord = optionalPlain,
    checked = optional("boolean"), hitInsets = function(v) return v == nil or list(v, number) end,
    clicks = function(v) return v == nil or list(v, function(x) return type(x) == "string" end) end,
    drags = function(v) return v == nil or list(v, function(x) return type(x) == "string" end) end,
    log = function(v) return v == nil or list(v, plain) end, last = optionalPlain,
    actors = function(v) return v == nil or list(v) end,
  }
  c.FIELDS = FIELDS

  -- Every region field of FIELDS holding a value of another kind, as
  -- "<kind> <index>.<field> holds <type>".
  function c.fieldProblems()
    local out = {}
    for i, r in ipairs(c.regions) do
      for name, ok in pairs(FIELDS) do
        local v = rawget(r, name)
        if not ok(v) then out[#out + 1] = ("%s %d.%s holds %s"):format(tostring(r.kind), i, name, type(v)) end
      end
    end
    table.sort(out)
    return out
  end

  -- Fault injection: every widget method on the mock's prototypes counts
  -- when the addon calls it directly (a call through pcall comes from C
  -- and does not count).
  if opts.inject then
    local inj = { armed = false, n = 0, target = 0, sites = {} }
    c.inject = inj
    local prefix = "@" .. T.root .. "/KeystoneKeep/"
    local function wrap(proto)
      local names = {}
      for name, fn in pairs(proto) do
        if type(fn) == "function" and name:match("^%u") then names[#names + 1] = name end
      end
      for _, name in ipairs(names) do
        local fn = proto[name]
        proto[name] = function(...)
          if inj.armed then
            local info = debug.getinfo(2, "Sl")
            if info and info.source:sub(1, #prefix) == prefix and (not inj.filter or inj.filter()) then
              inj.n = inj.n + 1
              inj.sites[inj.n] = info.source:sub(#prefix + 1) .. ":" .. tostring(info.currentline) .. " " .. name
              if inj.n == inj.target then
                inj.fired = ("KK-INJECTED %d %s"):format(inj.n, name)
                error(inj.fired, 2)
              end
            end
          end
          return fn(...)
        end
      end
    end
    for _, proto in ipairs({ Region, Texture, FontString, Frame, Button, CheckButton, ModelScene, Actor }) do wrap(proto) end
  end

  return c
end

return Client
