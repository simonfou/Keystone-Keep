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
- The Shaman: its kit (Lightning Bolt and Earth Shock), 34 class cards
  across Elemental, Enhancement and Restoration, 10 neutral cards, three
  ultimates (Chain Lightning, Rage of the Farseer, Call of the Elements) and
  Stoneclaw Totem as the placeable, with their names and card faces in the
  locale table. New primitives for them: splash hits, marks
  with charges, timed talents, cooldown overrides, buff and totem duration
  modifiers, max health and range-share modifiers, totem expiry triggers and
  wave-start triggers.
- Enemies, waves and keystone levels (simulation rules 6): a roster of
  swarmers, runners, bruisers, archers, casters, healers, elites, an elite
  caster, a mini-boss and a boss, the last two calling adds as they walk;
  20 waves of 30 s with a scale per wave; keystone levels that add 10% enemy
  health, damage and cast power each, compounding; the boss wave won once
  the boss dies; a draft after the mini-boss wave that opens on a Rare or
  better card. `tools/balance.lua` plays scripted pickers headless and
  reports win rates per keystone level.
- The Shaman's class tree and The Keep (simulation rules 7, save format 6):
  16 tree nodes across Elemental, Enhancement and Restoration, each branch
  opening with its ultimate, five nodes that open cards for the draft and
  one that unlocks Stoneclaw Totem; two Keep nodes shared by every class
  (+4% health and +3 Armor per rank, five ranks each). A run's header
  carries its loadout, checked against the content and the keystone level.
  Milestones (waves 5, 10 and 15 survived, and the win) pay class and Keep
  points once per class and level, a win opens the next level, and respec
  is free. New primitives: Armor modifiers, triggers that wait for a keep
  buff, and later firings. `tools/balance.lua` takes a loadout.
- Playable Shaman runs in the window: a setup screen (class, keystone level
  picker, ultimate, free points), the class tree and The Keep with tooltips,
  buy and respec; the draft screen (starter spells, rank cards, rarity
  colours, Skip); a HUD with wave, keystone level, the placeable's cooldown
  and the ultimate button; a click on the board drops Stoneclaw Totem. Area
  flashes, hit sparks, casting enemies tinted, totems fanned around the
  tower. Milestones are claimed as the run reaches them; a win offers the
  next level. Test commands `/kk grant <n>` and `/kk unlock <n>`.
- A run's nodes: the chosen ultimate's first, then the placeable's, then
  the rest in tree order, so a capped level keeps both.
- A wave cleared before its 30 s are up brings the draft and the next wave
  at once, and the spawns still to come move as much earlier (simulation
  rules 8, save format 7). Stoneclaw Totem comes back every 30 s, 20 s
  with Elemental Reach.
- The menus hide the board behind them, their buttons sit under the hint
  however many lines it takes, and the end screen counts a run's points
  across a reload.
- Mines (simulation rules 9, save format 8): a ward that waits for an
  enemy within its trip radius, its abilities on hold, then starts them
  and leaves a set time later. Capacitor Totem is one: it trips when an
  enemy comes within 40, stuns within 40 at the end of its 2 s fuse, and
  comes back 20 s after it tripped.
- Sturdier progress and content checks (simulation rules 10):
  - a restore rejects tower abilities that the run's loadout and picks do
    not give;
  - Keep ranks are saved by node id, so they stay on their node when the
    Keep gains or reorders nodes;
  - a profile spent past its points, or holding nodes the content lacks,
    is fitted back to its content and points on first use;
  - content is rejected when a starter or kit card waits for a tree node,
    a trigger fires a manual ability, or a later firing names an area
    centred on a target;
  - a header field set to false is rejected rather than read as 0.
- Spirit of Zandalar is offered only to a run that has an ultimate, and
  Maelstrom Rage fires its own bolt without Maelstrom Weapon.
- `tools/balance.lua` trims a loadout to each keystone level's point caps,
  as the game does, instead of stopping.
- Triggers, mines and saved drafts (simulation rules 11):
  - a run saved while its draft offers a card that needs the ultimate
    restores;
  - no trigger fires the ultimate or the placeable again, by an echo, an
    extra firing of the cast or a firing already queued;
  - a waiting mine is out of every trigger's reach, and a cooldown
    override leaves its fuse alone;
  - when a tree node unlocks the placeable, a card that needs its tag
    waits for that node;
  - a profile drops a node it holds without one it comes after;
  - content is rejected when a full counter or a zap names a manual
    ability, a mine leaves before its fuse ends, or a wave start fires an
    area centred on a target.
