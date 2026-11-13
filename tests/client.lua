-- A headless stand-in for the game client, for the UI tests: frames,
-- buttons, textures and font strings with the methods the addon calls
-- (any other method raises, as a missing API does in game), anchors
-- resolved to rectangles with each region's scale, scripts, events, slash
-- commands, saved variables, a clock and a cursor. tests/lib.lua loads it
-- with T and returns Client.new as T.client.
--
-- Client.new(opts) gives a client c; opts.saved is the KeystoneKeepDB
-- table the client starts with, opts.screenW and opts.screenH the size of
-- UIParent (1920 by 1080 by default). c.loadAddon() loads every file the TOC
-- lists, the Sim and Content ones under the simulation's sandbox, and
-- returns the addon's ns; c.load(rel, ns) loads one file into ns.
-- c.click(b, mouseButton) raises on a button that is hidden, disabled or
-- not registered for that mouse button (RegisterForClicks; the left
-- button's by default), as the client delivers no such click.
-- c.calls[name] counts the calls of the widget methods that cost the most
-- per frame (COUNTED), on every region; c.resetCalls() zeroes them.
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
-- then c.race as the race file, then an id.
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

local T = ...
local Loader = T.Loader

local Client = {}

local SCREEN_W, SCREEN_H = 1920, 1080

local H_PART = { TOPLEFT = "LEFT", LEFT = "LEFT", BOTTOMLEFT = "LEFT", TOP = "CENTER", CENTER = "CENTER",
  BOTTOM = "CENTER", TOPRIGHT = "RIGHT", RIGHT = "RIGHT", BOTTOMRIGHT = "RIGHT" }
local V_PART = { TOPLEFT = "TOP", TOP = "TOP", TOPRIGHT = "TOP", LEFT = "CENTER", CENTER = "CENTER",
  RIGHT = "CENTER", BOTTOMLEFT = "BOTTOM", BOTTOM = "BOTTOM", BOTTOMRIGHT = "BOTTOM" }

-- The font objects the addon may use, with the height of one line of
-- each in pixels at scale 1 (Forever's font sizes).
local FONTS = {
  GameFontNormal = 12, GameFontNormalSmall = 10, GameFontNormalLarge = 16,
  GameFontHighlight = 12, GameFontHighlightSmall = 10, GameFontHighlightLarge = 16,
  GameFontDisableSmall = 10, NumberFontNormalSmall = 10,
}
local TEMPLATES = { UIPanelButtonTemplate = true, UIPanelCloseButton = true }
local EVENTS = {
  ADDON_LOADED = true, PLAYER_LOGIN = true, PLAYER_LOGOUT = true, PLAYER_ENTERING_WORLD = true,
  PLAYER_REGEN_DISABLED = true, PLAYER_REGEN_ENABLED = true,
}
local LAYERS = { BACKGROUND = true, BORDER = true, ARTWORK = true, OVERLAY = true, HIGHLIGHT = true }
local COUNTED = { "SetPoint", "SetSize", "SetWidth", "SetAlpha", "SetColorTexture", "SetVertexColor",
  "SetTexture", "SetText", "Show", "Hide", "SetAtlas", "SetPortraitTextureFromCreatureDisplayID" }
-- The atlases every mock client has, with Forever's sizes (UiTextureAtlasMember, build 70888, the
-- -c60 members).
local ATLASES = {
  ["ui-hud-unitframe-target-portraiton-boss-gold"] = { width = 100, height = 100 },
  ["ui-hud-unitframe-target-portraiton-boss-gold-winged"] = { width = 110, height = 90 },
}

local function noop() end

-- GeoBox of the CreatureModelData rows of these creature displays,
-- build 70790.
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
}
local SCENE_METHODS = { "SetCameraPosition", "SetCameraOrientationByYawPitchRoll", "SetCameraFieldOfView",
  "SetCameraNearClip", "SetCameraFarClip", "SetLightVisible", "SetLightType", "SetLightDirection",
  "SetLightAmbientColor", "SetLightDiffuseColor", "SetPaused" }
local ACTOR_METHODS = { "SetUseCenterForOrigin", "SetPosition", "SetYaw", "SetAnimation" }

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

  function Region:IsShown() return self.shown end
  function Region:IsVisible()
    local r = self
    while r do
      if not r.shown then return false end
      r = r.parent
    end
    return true
  end

  local function fire(r, script, ...)
    local fn = r.scripts and r.scripts[script]
    if fn then fn(r, ...) end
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
    for i, q in ipairs(self.points) do
      if q.point == point then
        self.points[i] = p
        return
      end
    end
    self.points[#self.points + 1] = p
  end
  Region.SetPoint = setPoint
  function Region:ClearAllPoints() self.points = {} end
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
  function Region:SetSize(w, h) self.w, self.h = w, h end
  function Region:SetWidth(w) self.w = w end
  function Region:SetHeight(h) self.h = h end
  function Region:SetAlpha(a) self.alpha = a end
  function Region:GetAlpha() return self.alpha end

  -- The rectangle a region's anchors and size give, as left, bottom,
  -- width, height on the screen: its offsets and size count in its own
  -- effective scale. nil when its anchors do not fix it.
  local function rect(r, depth)
    if r == c.UIParent then return 0, 0, c.screenW, c.screenH end
    depth = (depth or 0) + 1
    if depth > 50 then error("anchor loop", 0) end
    local s = r:GetEffectiveScale()
    local left, right, cx, top, bottom, cy
    for _, p in ipairs(r.points) do
      local rl, rb, rw, rh = rect(p.rel, depth)
      if not rl then return nil end
      local hp, vp = H_PART[p.relPoint], V_PART[p.relPoint]
      local ax = rl + (hp == "LEFT" and 0 or hp == "CENTER" and rw / 2 or rw) + p.x * s
      local ay = rb + (vp == "BOTTOM" and 0 or vp == "CENTER" and rh / 2 or rh) + p.y * s
      local h, v = H_PART[p.point], V_PART[p.point]
      if h == "LEFT" then left = ax elseif h == "RIGHT" then right = ax else cx = ax end
      if v == "BOTTOM" then bottom = ay elseif v == "TOP" then top = ay else cy = ay end
    end
    local w, h = (r.w or 0) * s, (r.h or 0) * s
    if left and right then w = right - left
    elseif left then right = left + w
    elseif right then left = right - w
    elseif cx then left = cx - w / 2
    else return nil end
    if bottom and top then h = top - bottom
    elseif bottom then top = bottom + h
    elseif top then bottom = top - h
    elseif cy then bottom = cy - h / 2
    else return nil end
    return left, bottom, w, h
  end
  c.rect = rect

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
  function Texture:SetTexture(file)
    if file ~= nil and type(file) ~= "number" and type(file) ~= "string" then error("SetTexture: bad file", 2) end
    image(self, file)
  end
  function Texture:GetTexture() return self.file end
  function Texture:SetAtlas(name, useAtlasSize)
    if type(name) ~= "string" then error("SetAtlas: the atlas is not a string", 2) end
    local info = c.atlases[name:lower()]
    if not info then error("SetAtlas: no atlas " .. name, 2) end
    image(self, nil, nil, nil, name)
    if useAtlasSize then self.w, self.h = info.width, info.height end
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
  function Texture:SetTexCoord(...) self.texCoord = { ... } end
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
    c.created.fonts = c.created.fonts + 1
    return f
  end
  function Frame:SetScript(script, fn)
    self.scripts[script] = fn
  end
  function Frame:GetScript(script) return self.scripts[script] end
  function Frame:HookScript(script, fn)
    local before = self.scripts[script]
    self.scripts[script] = function(...)
      if before then before(...) end
      fn(...)
    end
  end
  function Frame:SetScale(s) self.scale = s end
  function Frame:GetScale() return self.scale end
  function Frame:SetFrameLevel(n) self.level = n end
  -- A frame not given a level stands one above its parent.
  function Frame:GetFrameLevel()
    if self.level then return self.level end
    return self.parent and self.parent.GetFrameLevel and self.parent:GetFrameLevel() + 1 or 0
  end
  function Frame:SetFrameStrata(s) self.strata = s end
  function Frame:EnableMouse(on) self.mouse = on end
  function Frame:SetResizeBounds(a, b, x, y) self.bounds = { a, b, x, y } end
  function Frame:RegisterEvent(event)
    if not EVENTS[event] then error("RegisterEvent: unknown event " .. tostring(event), 2) end
    self.events[event] = true
  end
  Frame.SetMovable, Frame.SetResizable, Frame.SetClampedToScreen, Frame.SetDontSavePosition = noop, noop, noop, noop
  Frame.RegisterForDrag, Frame.StartMoving, Frame.StartSizing, Frame.StopMovingOrSizing = noop, noop, noop, noop
  Frame.SetClipsChildren = noop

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

  c.calls = {}
  function c.resetCalls()
    for _, name in ipairs(COUNTED) do c.calls[name] = 0 end
  end
  c.resetCalls()
  for _, proto in ipairs({ Region, Texture, FontString, Frame, Button }) do
    for _, name in ipairs(COUNTED) do
      local fn = rawget(proto, name)
      if fn then
        proto[name] = function(...)
          c.calls[name] = c.calls[name] + 1
          return fn(...)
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
    self.display, self.polls = display, 0
    self.ok = not c.badDisplays[display]
    return self.ok
  end
  function Actor:IsLoaded()
    logCall(self, "IsLoaded")
    self.polls = self.polls + 1
    return self.ok == true and self.polls > c.loadFrames
  end
  local function vector(x, y, z)
    if c.boxForm == "fields" then return { x = x, y = y, z = z } end
    return { GetXYZ = function() return x, y, z end }
  end
  function Actor:GetActiveBoundingBox()
    logCall(self, "GetActiveBoundingBox")
    local b = self.ok and c.boxes[self.display]
    if not b then return nil end
    if c.boxForm == "numbers" then return b[1], b[2], b[3], b[4], b[5], b[6] end
    return vector(b[1], b[2], b[3]), vector(b[4], b[5], b[6])
  end

  local function createFrame(kind, name, parent, template)
    if kind == "ModelScene" and opts.noModelScene then error("CreateFrame: unknown frame type ModelScene", 2) end
    if kind ~= "Frame" and kind ~= "Button" and kind ~= "ModelScene" then
      error("CreateFrame: unexpected type " .. tostring(kind), 2)
    end
    if template and not TEMPLATES[template] then error("CreateFrame: unknown template " .. tostring(template), 2) end
    if parent == nil then parent = c.UIParent end
    local f = region(kind, parent, kind == "Button" and Button or kind == "ModelScene" and ModelScene or Frame)
    if kind == "ModelScene" then f.log, f.last, f.actors = {}, {}, {} end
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
  function tooltip:SetOwner(owner) self.owner = owner self.lines = {} end
  function tooltip:GetOwner() return self.owner end
  function tooltip:SetText(text) self.title = text end
  function tooltip:AddLine(text) self.lines[#self.lines + 1] = text end
  local menu = createFrame("Frame", "GameMenuFrame")
  menu.shown = false
  c.tooltip, c.gameMenu = tooltip, menu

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
  env.SlashCmdList = {}
  env.C_Timer = { After = function(_, fn) fn() end }
  env.debugprofilestop = function() return c.time * 1000 end
  env.debugstack = function() return "stack" end
  env.GetCursorPosition = function() return c.cursorX, c.cursorY end
  env.UnitFactionGroup = function() return c.faction, c.faction and "Localized " .. c.faction end
  env.UnitRace = function() return c.race and "Localized " .. c.race, c.race, 1 end
  env.GetBuildInfo = function() return "1.15.9", "70576", "Nov 1 2026", 11509 end
  env.C_AddOns = { GetAddOnMetadata = function(_, field) return field == "Version" and "test" or nil end }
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
  env.print = function(msg) c.printed[#c.printed + 1] = msg end
  env.KeystoneKeepDB = opts.saved

  function c.load(rel, ns)
    local chunk = assert(loadfile(T.root .. "/KeystoneKeep/" .. rel))
    if rel:match("^Sim/") or rel:match("^Content/") then
      setfenv(chunk, Loader.makeEnv())
    else
      setfenv(chunk, env)
    end
    chunk(Loader.ADDON, ns)
  end

  function c.loadAddon()
    local ns = {}
    local toc = T.readFile(T.root .. "/KeystoneKeep/KeystoneKeep.toc")
    for _, rel in ipairs(T.Lint.addonFiles(toc)) do c.load(rel, ns) end
    c.ns = ns
    return ns
  end

  -- Sends event to every frame registered for it, in creation order.
  function c.fire(event, ...)
    for _, f in ipairs(c.frames) do
      if f.events[event] then f.scripts.OnEvent(f, event, ...) end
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
    for _, f in ipairs(c.frames) do
      local fn = f.scripts.OnUpdate
      if fn and f:IsVisible() then fn(f, elapsed) end
    end
  end

  -- Types a slash command into the chat box.
  function c.slash(line)
    local cmd, rest = line:match("^(%S+)%s*(.-)$")
    cmd = cmd:lower()
    for key, fn in pairs(env.SlashCmdList) do
      local i = 1
      while env["SLASH_" .. key .. i] do
        if env["SLASH_" .. key .. i] == cmd then return fn(rest) end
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

  -- A click on button b, which must be on screen and enabled, with
  -- mouseButton (the left one by default), which b must take: the client
  -- delivers no other.
  function c.click(b, mouseButton)
    mouseButton = mouseButton or "LeftButton"
    if not b:IsVisible() then error("click on a button that is not shown: " .. tostring(b.text), 2) end
    if not b.enabled then error("click on a disabled button: " .. tostring(b.text), 2) end
    if not takes(b, mouseButton) then error(mouseButton .. " click on a button that does not take it", 2) end
    local fn = b.scripts.OnClick
    if fn then fn(b, mouseButton, false) end
  end

  -- The mouse pressed on frame f.
  function c.mouseDown(f, mouseButton)
    if not f:IsVisible() then error("mouse down on a frame that is not shown", 2) end
    local fn = f.scripts.OnMouseDown
    if fn then fn(f, mouseButton or "LeftButton") end
  end

  -- The pointer entering frame f.
  function c.hover(f)
    local fn = f.scripts.OnEnter
    if fn then fn(f) end
    fn = f.scripts.OnLeave
    if fn then fn(f) end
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

  return c
end

return Client
