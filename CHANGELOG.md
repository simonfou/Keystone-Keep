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
- Triggers and enemy casts (simulation rules 3, save format 3): enemies that
  cast bolts at the keep or heal each other, and a built-in interrupt that
  locks the caster out; triggers on hit, crit, kill, cast, damage-over-time
  tick and hit taken, run in order after the action that caused them, with
  chances, internal cooldowns and a depth cap; delayed echoes, extra
  attacks, cooldown resets, counters that fire an ability at their cap, and
  zaps that spend a counter; keep buffs with modifiers, charges and a boss
  share of their bonus. The enemy grid is rebuilt only when a query needs
  it.
- Allies and the ultimate (simulation rules 4, save format 4): totems in
  four element slots that the tower drops again after they expire or die,
  with their own abilities, auras and triggers; a placeable ward dropped at
  a point the player picks; taunts that pull enemies off their ray to the
  ward or pet that taunted them; summoned pets that chase and bite; a
  manual ultimate fired once per run. Abilities can burst from a totem,
  start on a fuse, read another ability's rank or a fixed one, and buffs
  can raise a tag's rank and fire an ability when they end. A boss takes a
  quarter of what an ultimate adds, speed included.
- Cards and the draft (simulation rules 5, save format 5): Spell, Rank,
  Talent and Stat cards defined as data; a starter draft, then a draft at
  each wave end that freezes the run until a pick or Skip (only Skip when
  no card is eligible); offers weighted
  by rarity and owned families, never two with the same icon; spell slots,
  pick limits, tag needs and exclusions; Rank cards for owned spells; totem
  cards that replace the totem of their element and keep its rank; card
  modifiers and trigger chances that stack per pick.
