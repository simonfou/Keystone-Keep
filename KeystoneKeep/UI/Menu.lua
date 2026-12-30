local addonName, ns = ...

-- The main menu's registry. The setup screen is the menu's home: the
-- run's setup on top and, under it, one tile for each registered section,
-- three to a row, sorted by order. A click on a tile opens the section's
-- panel, which Menu builds on that first click and gives a title and a
-- Back to the home. A section lives in its own file and registers once:
--
--   ns.Menu.register({
--     id = "achievements",        -- the panel's name, unique
--     order = 20,                 -- the tile's place, unique; 10 Talents,
--                                 -- 20 Achievements, 30 Codex, 40
--                                 -- Appearance, 50 Leaderboard, 60 Rush
--                                 -- (no tile), 90 Options
--     label = "ACHIEVEMENTS",     -- the L key of the tile's name and the
--                                 -- panel's title
--     icon = 134063,              -- a file id or path
--     tip = "ACHIEVEMENTS_TIP",   -- optional: the L key of the tooltip's
--                                 -- text, or a function returning its lines
--     width = 280, height = 320,  -- optional: the panel's size in units
--                                 -- (these are the defaults)
--     build = function(p) end,    -- fills the panel once; p has p.title
--                                 -- and p.back already
--     refresh = function(p) end,  -- fills it with the state, at each show
--     shown = function() end,     -- optional: false hides the tile
--     enabled = function() end,   -- optional: false greys the tile and
--                                 -- keeps it from opening the section
--     status = function() end,    -- optional: the tile's line of text
--     badge = function() end,     -- optional: a short text or number in a
--                                 -- dot on the tile's corner; nil, false
--                                 -- and 0 show none
--   })
--
-- A section that is not built yet registers nothing and shows no tile.
-- Menu.refresh() redraws the home after a section's state changed. The
-- panel helpers a section builds with are Panels.label, button,
-- iconButton and showTooltip.

local Menu = {}
ns.Menu = Menu

local floor, ceil, min = math.floor, math.ceil, math.min

local COLUMNS = 3
local TILE_W, TILE_H, TILE_GAP = 84, 54, 6
local TILE_ICON = 24
local BADGE = 14
local TITLE_TOP = -10
local BACK_W, BACK_BOTTOM = 72, 6

local FIELDS = { "id", "order", "label", "icon", "build", "refresh" }

local byId = {}
local sorted
local tiles = {}

local function sortedList()
	if not sorted then
		sorted = {}
		for _, s in pairs(byId) do
			sorted[#sorted + 1] = s
		end
		table.sort(sorted, function(a, b)
			if a.order ~= b.order then
				return a.order < b.order
			end
			return a.id < b.id
		end)
	end
	return sorted
end

-- Adds a section. A missing field or an id already taken is a mistake in
-- the section's file and raises at load; an order already taken does not
-- (the tiles then fall back on the id), and the shared test names it.
function Menu.register(def)
	assert(type(def) == "table", "Menu.register: a table")
	for _, field in ipairs(FIELDS) do
		assert(def[field] ~= nil, "Menu.register: no " .. field)
	end
	assert(type(def.id) == "string" and def.id ~= "setup" and def.id ~= "draft", "Menu.register: id " .. tostring(def.id))
	assert(byId[def.id] == nil, "Menu.register: id taken: " .. def.id)
	assert(type(def.order) == "number", "Menu.register: order is a number")
	assert(type(def.build) == "function" and type(def.refresh) == "function", "Menu.register: build and refresh are functions")
	byId[def.id] = def
	sorted = nil
end

-- Every registered section, tile shown or not, by order.
function Menu.list()
	local out = {}
	for i, s in ipairs(sortedList()) do
		out[i] = s
	end
	return out
end

local function visible(s)
	return s.shown == nil or s.shown() and true or false
end

-- The sections whose tile shows now, by order.
function Menu.visible()
	local out = {}
	for _, s in ipairs(sortedList()) do
		if visible(s) then
			out[#out + 1] = s
		end
	end
	return out
end

-- The tooltip's lines: the text of the tip's L key, or the lines its
-- function returns.
function Menu.tipLines(s)
	local tip = s.tip
	local texts = tip == nil and {} or type(tip) == "function" and tip() or { ns.L[tip] }
	local out = {}
	for i, text in ipairs(texts) do
		out[i] = { text = text, r = 1, g = 1, b = 1 }
	end
	return out
end

---------------------------------------------------------------------------
-- The home's tiles

local function onTileEnter(self)
	local s = self.kkSection
	ns.Panels.showTooltip(self, ns.L[s.label], Menu.tipLines(s))
end

local function newTile(parent, s)
	local Panels = ns.Panels
	local t = CreateFrame("Button", nil, parent)
	t:SetSize(TILE_W, TILE_H)
	t.kkSection = s
	t.back = t:CreateTexture(nil, "BACKGROUND")
	t.back:SetAllPoints(t)
	t.back:SetColorTexture(0.1, 0.1, 0.1, 0.8)
	t:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	t.icon = t:CreateTexture(nil, "ARTWORK")
	t.icon:SetSize(TILE_ICON, TILE_ICON)
	t.icon:SetPoint("TOP", t, "TOP", 0, -5)
	t.icon:SetTexture(s.icon)
	t.name = Panels.label(t, "GameFontNormalSmall")
	t.name:SetPoint("TOP", t.icon, "BOTTOM", 0, -2)
	t.status = Panels.label(t, "GameFontDisableSmall")
	t.status:SetPoint("BOTTOMLEFT", t, "BOTTOMLEFT", 3, 4)
	t.status:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT", -3, 4)
	t.status:SetWordWrap(false)
	t.badge = CreateFrame("Frame", nil, t)
	t.badge:SetSize(BADGE, BADGE)
	t.badge:SetPoint("CENTER", t, "TOPRIGHT", -4, -4)
	t.badge.dot = t.badge:CreateTexture(nil, "BACKGROUND")
	t.badge.dot:SetAllPoints(t.badge)
	t.badge.dot:SetColorTexture(0.85, 0.1, 0.1, 1)
	t.badge.number = Panels.label(t.badge, "NumberFontNormalSmall")
	t.badge.number:SetPoint("CENTER", t.badge, "CENTER", 0, 0)
	t:SetScript("OnClick", function()
		Menu.open(s.id)
	end)
	t:SetScript("OnEnter", onTileEnter)
	t:SetScript("OnLeave", ns.Panels.hideTooltip)
	return t
end

-- The height the home's tile grid takes for n tiles.
function Menu.gridHeight(n)
	local rows = ceil(n / COLUMNS)
	return rows > 0 and rows * TILE_H + (rows - 1) * TILE_GAP or 0
end

-- Lays the tiles of the sections shown now out in grid, a frame of fixed
-- width whose top the home places, and fills them; returns their count.
-- Each row is centred, so a row of one or two sits in the middle.
function Menu.drawGrid(grid)
	local L = ns.L
	local list = Menu.visible()
	for _, t in pairs(tiles) do
		t:Hide()
	end
	local n = #list
	for i, s in ipairs(list) do
		local t = tiles[s.id]
		if not t then
			t = newTile(grid, s)
			tiles[s.id] = t
		end
		local row, col = floor((i - 1) / COLUMNS), (i - 1) % COLUMNS
		local inRow = min(COLUMNS, n - row * COLUMNS)
		local left = (COLUMNS - inRow) * (TILE_W + TILE_GAP) / 2
		t:ClearAllPoints()
		t:SetPoint("TOPLEFT", grid, "TOPLEFT", left + col * (TILE_W + TILE_GAP), -row * (TILE_H + TILE_GAP))
		t.name:SetText(L[s.label])
		t.status:SetText(s.status and s.status() or "")
		local on = s.enabled == nil or s.enabled() and true or false
		t:SetEnabled(on)
		t.icon:SetDesaturated(not on)
		if on then
			t.name:SetTextColor(1, 0.82, 0)
		else
			t.name:SetTextColor(0.5, 0.5, 0.5)
		end
		local badge = s.badge and s.badge()
		if badge ~= nil and badge ~= false and badge ~= 0 and badge ~= "0" then
			t.badge.number:SetText(tostring(badge))
			t.badge:Show()
		else
			t.badge:Hide()
		end
		t:Show()
	end
	return n
end

-- The width of the tile grid.
function Menu.gridWidth()
	return COLUMNS * TILE_W + (COLUMNS - 1) * TILE_GAP
end

-- The tile of section id, once the home has drawn it.
function Menu.tile(id)
	return tiles[id]
end

-- Redraws the home when it shows.
function Menu.refresh()
	local Panels = ns.Panels
	if Panels and Panels.current() == "setup" then
		Panels.refresh()
	end
end

---------------------------------------------------------------------------
-- The sections' panels

-- Goes back to what the section was opened from: the options panel the
-- title bar's gear opened closes over what it covered; any other section
-- returns to the home.
function Menu.back()
	local Window = ns.Window
	if Window.options then
		Window.closeOptions()
	else
		ns.Panels.open("setup")
	end
end

-- Opens section id's panel from the home.
function Menu.open(id)
	assert(byId[id], "Menu.open: no section " .. tostring(id))
	ns.Panels.open(id)
end

-- The panel of section id, built on the first call: the frame, its title
-- and Back, then the section's own build. A build that raises leaves no
-- half-built panel behind: the frame is dropped from Panels.frames and
-- hidden, the error goes on to the caller (Window.refresh hands it on and
-- shows its fallback), and the next call builds the panel afresh.
function Menu.panel(id)
	local s = byId[id]
	if not s then
		return nil
	end
	local Panels = ns.Panels
	local p = Panels.frames[id]
	if p then
		return p
	end
	p = Panels.newPanel(id, s.width, s.height)
	local ok, err = pcall(function()
		p.title = Panels.label(p, "GameFontNormalLarge")
		p.title:SetPoint("TOP", p, "TOP", 0, TITLE_TOP)
		p.back = Panels.button(p, BACK_W, Menu.back)
		p.back:SetPoint("BOTTOM", p, "BOTTOM", 0, BACK_BOTTOM)
		s.build(p)
	end)
	if not ok then
		p:Hide()
		Panels.frames[id] = nil
		error(err, 0)
	end
	return p
end

-- Fills section id's panel for showing: its title and Back, then the
-- section's refresh.
function Menu.refreshPanel(id)
	local s, L = byId[id], ns.L
	local p = ns.Panels.frames[id]
	p.title:SetText(L[s.label])
	p.back:SetText(L.BACK)
	s.refresh(p)
end

