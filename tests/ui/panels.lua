-- UI/Panels.lua on a stub addon table.

local T = ...
local Loader, Sim, ns = T.Loader, T.Sim, T.ns
local test, eq, check = T.test, T.eq, T.check

test("strings: a card's note shows under its face, and only the class's own cards take one", function()
  local L = setmetatable({ CARD_7_NOTE = "Racial: Night Elf" }, { __index = function(_, key) return key end })
  local uns = { L = L }
  assert(loadfile(T.root .. "/KeystoneKeep/UI/Menu.lua"))(Loader.ADDON, uns)
  assert(loadfile(T.root .. "/KeystoneKeep/UI/Panels.lua"))(Loader.ADDON, uns)
  eq(uns.Panels.cardNote(7), "Racial: Night Elf", "a card with a note")
  check(uns.Panels.cardNote(8) == nil, "a card without one shows nothing extra")
  -- A locale file with the legacy set's first card, a note on it and one
  -- on a card it lacks.
  local file = "x.lua"
  local legacy = ns.Content.legacy
  local own = Sim.compile(legacy).cards[1].id
  local keys = {}
  for _, k in ipairs({ "CARD_" .. own, "CARD_" .. own .. "_FACE", "CARD_" .. own .. "_NOTE", "CARD_99999_NOTE" }) do
    keys[k] = { text = "x", file = file }
  end
  eq(table.concat(T.strayLocaleKeys(T.LEGACY, legacy, keys, file), " "), "CARD_99999_NOTE",
    "a note on the class's own card is no stray; one on a card it lacks is")
end)
