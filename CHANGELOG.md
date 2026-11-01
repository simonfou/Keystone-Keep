# Changelog

Versions follow the `## Version` line of `KeystoneKeep/KeystoneKeep.toc`. The
save format, the simulation rules and the content are versioned separately
inside the addon.

## Unreleased

### Added

- Addon shell: one TOC for Classic Era and Forever, client detection by
  interface number, and a compatibility layer that wraps every game API the
  addon uses.
- Account-wide saved data with a schema version.
- Game window: movable and resizable, drawn below Blizzard's panels, never
  takes keyboard focus; hides and pauses in combat and comes back paused.
- Pause menu (Resume, Restart, Main menu); a paused run never resumes on its
  own.
- Fixed-tick driver at 20 ticks per second with capped catch-up; a Lua error
  during a tick stops the run and keeps its last good state.
- Board drawn from pooled textures, interpolated between ticks.
- The run in progress is saved at logout and restored paused at login.
- Slash commands `/kk`, `/kk new`, `/kk reset` and `/kk perf`.
- MIT licence.
- Effect system core (simulation rules 2, save format 2): abilities defined
  as data, with cooldowns that haste shortens exactly; a damage pipeline with
  ranks, modifiers, target bonuses, crits, the boss scale and armor; target
  selectors, chains, areas and field-wide hits; statuses with damage over
  time and marks; slows, roots and stuns with an immunity window and boss
  rules; separate random streams for crits and procs.
