local addonName, ns = ...

-- Client identification and feature detection. The client key only selects
-- per-client data; every API is still detected before use.

local Client = {}
ns.Client = Client

local _G = _G
local warnings = {}
local warned = {}

-- Warnings are stored as locale keys and printed at PLAYER_LOGIN, once the
-- string table and the chat frame both exist.
function Client.warn(key, ...)
	local id = key .. ":" .. table.concat({ ... }, ",")
	if warned[id] then
		return
	end
	warned[id] = true
	warnings[#warnings + 1] = { key = key, n = select("#", ...), ... }
end

function Client.reportWarnings()
	for i = 1, #warnings do
		local w = warnings[i]
		ns.Api.print(string.format(ns.L[w.key], unpack(w, 1, w.n)))
	end
	for i = #warnings, 1, -1 do
		warnings[i] = nil
	end
end

-- Resolves a dotted path such as "C_Timer.After" from the global table.
function Client.lookup(path)
	local value = _G
	for part in string.gmatch(path, "[^%.]+") do
		if type(value) ~= "table" then
			return nil
		end
		value = value[part]
	end
	if value == _G then
		return nil
	end
	return value
end

function Client.getFunction(path)
	local value = Client.lookup(path)
	if type(value) == "function" then
		return value
	end
	return nil
end

function Client.has(path)
	return Client.lookup(path) ~= nil
end

-- A secret value becomes nil: "unknown, keep the current state".
local issecretvalue = _G.issecretvalue
function Client.unsecret(value)
	if issecretvalue and issecretvalue(value) then
		return nil
	end
	return value
end

local function identify()
	local getBuildInfo = Client.getFunction("GetBuildInfo")
	local version, build, interface
	if getBuildInfo then
		local _
		version, build, _, interface = getBuildInfo()
	end
	Client.version = version or "?"
	Client.build = build or "?"
	Client.interface = type(interface) == "number" and interface or 0

	local i = Client.interface
	if i >= 11500 and i <= 11999 then
		Client.key = "classic_era"
	elseif i >= 16000 and i <= 16999 then
		Client.key = "forever"
	else
		Client.key = "unknown"
		Client.warn("UNKNOWN_CLIENT", tostring(i))
	end
end

identify()
