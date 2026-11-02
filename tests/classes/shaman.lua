-- The Shaman's tests: options for the generic class tests, and its own
-- tests. See docs/classes.md. The Shaman's card, totem and tree tests
-- live with the core tests in tests/run.lua.

local T = ...

return {
  options = {
    quiet = {
      -- Call of the Elements' drop puts every totem down fresh; a drop
      -- shows no event of its own (the core tests check the fresh ids).
      [3] = "the drop shows as new totems only",
    },
    -- The Chain Lightning ultimate's tree nodes act on the enemies it
    -- hits, so they need enemies that live through it.
    step = function(w)
      if w.tick == 400 then
        local ent = w.ent
        for i = 1, ent.orderN do
          local s = ent.order[i]
          if ent.alive[s] and ent.team[s] == T.Sim.World.TEAM_ENEMY then ent.hp[s], ent.maxHp[s] = 1000000, 1000000 end
        end
      end
    end,
    -- Lightning Shield answers hits on the tower: retaliation.
    support = { 324 },
    families = { "elemental", "enhancement", "restoration" },
  },
  tests = {},
}
