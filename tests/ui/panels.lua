-- UI/Panels.lua on a stub addon table.

local T = ...
local Loader, Sim, ns = T.Loader, T.Sim, T.ns
local test, eq, check = T.test, T.eq, T.check

test("strings: a card's note shows under its face, and only the class's own cards take one", function()
  local L = setmetatable({ CARD_7_NOTE = "Racial: Night Elf" }, { __index = function(_, key) return key end })
  local uns = { L = L }
  assert(loadfile(T.root .. "/KeystoneKeep/UI/Panels.lua"))(Loader.ADDON, uns)
  eq(uns.Panels.cardNote(7), "Racial: Night Elf", "a card with a note")
  check(uns.Panels.cardNote(8) == nil, "a card without one shows nothing extra")
  local keys = T.localeKeys()
  local file = "Locales/enUS_Shaman.lua"
  local copy = {}
  for k, v in pairs(keys) do copy[k] = v end
  local own = Sim.compile(ns.Content.shaman).cards[1].id
  copy["CARD_" .. own .. "_NOTE"] = { text = "x", file = file }
  copy.CARD_99999_NOTE = { text = "x", file = file }
  eq(table.concat(T.strayLocaleKeys("SHAMAN", ns.Content.shaman, copy, file), " "), "CARD_99999_NOTE",
    "a note on the class's own card is no stray; one on a card it lacks is")
end)
