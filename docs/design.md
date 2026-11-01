# Keystone Keep — design brief

Status: draft. Settled decisions first, open points at the end.

## 1. Concept

A World of Warcraft addon: a Warcraft-themed, survivor-style tower defense
mini-game, made for downtime — flights, waiting for a group, fishing.

- One tower in the centre of a small patch of terrain.
- Enemies arrive from every edge.
- Upgrades come from a card draft at the end of every wave.
- The tower fights on its own (auto-battler); the player's decisions are the
  build, plus a few active interactions (section 4).
- The game is meant to be hard. Progression comes from keystone levels:
  no difficulty that adapts to the player, no catch-up, and only small,
  capped power from the talent trees (section 6).

## 2. Target clients

| Client | Role | Version |
| --- | --- | --- |
| WoW Forever (`_forever_`, product `wowf`) | Target | 1.60.x: Mainline-family client (Retail 12.x UI and API, game type `camelot`, alias `forever`) running a 1.x ruleset; Midnight's addon restrictions, secret values included, apply |
| Classic Era (`_classic_era_`) | Supported through release 1 at least; development and test client | 1.15.x |

- Addon folder and TOC: `KeystoneKeep/KeystoneKeep.toc`, title "Keystone
  Keep". One unsuffixed TOC lists both interface numbers:
  `## Interface: 11509, 16001`. There are no per-client TOC files and no
  game-type load conditions; the client is identified at runtime. Forever's
  live number is confirmed at launch with `/dump select(4, GetBuildInfo())`.
- Every difference between the clients is handled in one compatibility layer
  (section 10). A test that passes on Classic Era does not prove Forever: a
  feature counts as working on a client only once it has run there, and every
  release is smoke-tested on both.
- Forever uses rulesets (Normal, PvP, Roleplay, Roleplay PvP; Hardcore later)
  instead of chosen realms. Friends on the same ruleset can probably reach
  each other by whisper; friends on other rulesets only through Battle.net.
  Forever trial and Veteran accounts cannot send addon messages. Same-ruleset
  reach and cross-faction addon messages: verify in game.

## 3. Sessions, pause and window behaviour

- **Triggers**: starting a flight, a slash command and a key binding. There
  is no queue trigger: neither client has a Dungeon Finder. A run can be
  opened at any time.
- **Trigger behaviour**: each trigger is set to Off, Prompt or Open. A flight
  with a run in progress opens the window paused; one click resumes. With no
  run in progress, a flight shows a prompt for about 10 s.
- **Pause/resume anywhere.** The full run state is written to
  SavedVariables, so a run survives landing, `/reload` and logout, and can
  resume on the next flight or while fishing.
- **Resume is always the player's action**: a paused run never resumes on
  its own. A paused run opens on a pause menu: Resume, Restart, Main menu.
  No client event reports that the game window lost focus. Besides combat,
  the run pauses on landing, while the window is hidden or the game menu is
  open, on a loading screen, a group invite, a ready check, AFK and death.
- **One run per account**: progression and the run in progress are
  account-wide, so a paused run resumes on any character of the account.
  Starting a new run abandons the current one, recorded as a loss at its
  current wave. Each client keeps its own saved data: progress made on
  Classic Era does not carry over to Forever.
- **Combat**: entering combat (`PLAYER_REGEN_DISABLED`) pauses the run and
  hides the window. After combat the window comes back paused; one click or
  key resumes. A setting fades it to about 20% with clicks passing through,
  instead of hiding it.
- **Fade while moving**: while the player moves and the mouse is not over the
  window, the window turns semi-transparent. It stays opaque on a flight
  (`UnitOnTaxi`) and on mouse-over.
- **Window**: about 40% of the screen height by default, resizable between
  about 25% and 75%, left-middle, drawn below Blizzard's panels and dialogs.
  It never takes keyboard focus, so the player can fish or chat while it is
  open. Escape keeps its usual job (stop a cast, clear the target) and does
  not close the window.

## 4. Gameplay

- **Class chosen at run start**: one of the nine classes of the client
  (Warrior, Paladin, Hunter, Rogue, Priest, Shaman, Mage, Warlock, Druid).
  The class sets the tower's archetype, its card pool and its ultimates. The
  Shaman's pool holds three build families, one per classic talent tree
  (section 7).
- **Spells follow Forever's kit first**; Retail spells fill in where it falls
  short. An invented spell is allowed only to fill a gap or fix a major
  calibration problem.
- **Card draft** at the end of every wave: pick one of three cards, or Skip
  for a small fixed reward. An open draft freezes the run until the player
  chooses, so an unattended run advances at most one wave.
- **Ultimate, once per run**: a class spell with a large effect, chosen
  before the run among those unlocked. Each family's ultimate is the first
  node of its class-tree branch (section 6). It never skips a boss: bosses
  take reduced damage from it. Endless starts with a fresh charge.
- **Other active interactions** (talent-gated):
  - reroll and banish tokens for the card draft (The Keep);
  - a placeable totem or ward with a long cooldown, which slows or taunts
    enemies (class tree).
  - Not in release 1: clicking an elite to make it the priority target, and
    a resource bar spent on a small cooldown spell.
- **Tower and enemies**: each tower ability has a cooldown, a range and a
  targeting rule (by default, the enemy closest to the tower). Enemies walk
  at the tower and attack in melee, from range, or with interruptible casts;
  elites and bosses add one or two mechanics. Damage reduction is shown as
  Armor. The run is lost when the tower's health reaches 0.

## 5. Run structure: the Mythic+ model

- **Official run**: about 20 waves ending on a boss. Waves are timed (about
  30 s) and survivors carry over, so pressure builds on a weak build; elite
  packs and a mini-boss come along the way. The boss wave ends only when the
  boss or the tower dies. A run lasts about 11 minutes, two or three flights.
- **Keystone levels**: one ladder per class. A win unlocks the next level,
  and any unlocked level can be replayed. Each level adds about 10% enemy
  health and damage, compounding. Level 1 is an on-ramp won within a few
  attempts; the game turns hard from about level 4-5.
- **Affixes**: Mythic+ affixes in tower-defense form (Fortified, Tyrannical,
  Bolstering, Raging, Sanguine, Teeming), fixed per keystone level from a
  data table — for example Fortified from level 2, a behaviour affix from 4,
  Tyrannical from 7, a second behaviour affix from 10.
- **Endless**: any win opens it. The same run continues after the boss dies,
  with the same build; the official result is saved at the kill.
  - Drafts continue; each wave adds about 6% enemy health and damage,
    compounding; a boss comes every 10 waves; the level's affixes stay. An
    enrage from a fixed wave ends any run, which keeps every number within
    the simulation's integer range.
  - Endless grants **no progression points**; only official runs do.
  - Endless achievements may unlock **cosmetic** rewards (tower skins).
- **Seed**: each run draws a fresh random seed, stored with the run.
  Replaying a level draws a new one.

## 6. Progression

Two trees, bought with points from official runs:

- **Class tree**: one per class, one branch per build family. Each branch
  opens with its family's ultimate, priced so that the first official run
  pays for it; deeper nodes add advanced cards and mechanics, upgrade the
  ultimate, and hold the class's placeable active. It mostly adds options
  rather than raw power.
- **The Keep** (the account tree): nodes that work for every class — health,
  Armor (damage reduction), a fourth card per draft, reroll and banish
  tokens.
- **Power stays small and capped**: maxed trees are worth about 2-3 keystone
  levels (a full Keep gives about +20% health and 10% damage reduction).
  Above that, only the build and the player's choices climb the ladder.
- **Points** are paid once per class and keystone level, at milestones:
  waves 5, 10 and 15, and the win. A milestone already claimed pays nothing.
  Usable points are capped by what a replay can check: class-tree points by
  the run's keystone level, Keep points by the player's highest level on any
  class; points beyond the cap stay banked. Respec is free between runs.

Reasons to keep playing besides talents:

- **Achievements unlock tower skins** (cosmetic only).
- The highest keystone level, tracked per class.
- New classes to level.
- A **codex** to complete: one entry per card, enemy, boss and affix, from
  unseen to seen, then picked or killed.

## 7. Content rollout

1. **MVP** (internal): the Shaman alone, placeholders allowed, to validate
   the idea, the mechanics and the feel.
2. **Release 1**: the complete, fully working game — all nine classes and
   every mechanic: both trees, keystones and affixes, Endless, pause/resume,
   triggers, fade and combat pause, records and the friends leaderboard,
   codex, achievements and skins. There is no Shaman-only release.

**The Shaman**: three families after its classic talent trees.

- **Elemental**. Ultimate: a Chain Lightning through every enemy on the
  field.
- **Enhancement**. Ultimate: Rage of the Farseer, Forever's own talent —
  the tower and totems attack and cast 50% faster for 20 s.
- **Restoration**: the totem family, not a healing or defense build; it
  boosts totems such as Magma and Fire Nova. Ultimate: every totem at top
  rank for 20 s, then each one bursts in a Fire Nova.

Classes, cards, enemies, affixes, talents and achievements are **data**:
classes are built from shared effect, targeting and status primitives, and a
class that needs a new primitive adds it for every class. All nine classes
are designed before the effect system is built, so the primitives cover them.

Later, unplanned: a traditional tower defense mode on the same simulation.

## 8. Visuals

- Warcraft only.
- Cards, enemies and spells use the client's own icons
  (`Interface\Icons\...`), so the addon ships no art of its own. Content data
  references icons and any other client file by FileDataID, with the path as
  a comment: Forever's file index drops the names of files outside
  `Interface\`, so loading those by path is expected to fail there.
- **Tower skins** as 3D models: `PlayerModel:SetDisplayInfo(displayID)`, or
  a `ModelScene` actor with `SetModelByCreatureDisplayID` or
  `SetModelByFileID`. Both clients document this API; which display IDs each
  client holds, and whether models follow the window's fade, are still to be
  checked in game. 2D textures are the fallback.
- **Readability**: icon first; a card name of at most 2 words and one effect
  line led by a number; Blizzard font objects above a size floor; no Unicode
  symbols (they render blank).
- **Language**: English only.

## 9. Integrity and leaderboard

The goal is to discourage cheating among friends. Full prevention is not
possible: SavedVariables and the addon code are both plain text, and a
modified addon can send any score.

- **Deterministic simulation**: the run's seed plus the recorded player
  inputs (cards picked, ultimate timing…) fully determine a run. Pause/resume
  needs this anyway.
- **Checksum** over the saved state: a run whose saved data was edited by
  hand is flagged.
- **Replay verification** of friends' best scores: each one is re-simulated
  headless, in short slices spread over frames. It runs only while the
  leaderboard is open, never in combat, and only on each friend's best
  scores. Each record is verified once; the verdict is cached.
- **Leaderboard menu** in the addon: the player's own records (highest
  keystone per class, best Endless ranked by keystone level then wave,
  recent runs) and friends' best scores, each marked verified or unverified.
- **Rules versions**: records are ranked per rules version, like a Mythic+
  season. A new version starts only when a change alters outcomes; older
  records show as unverified until beaten.
- **Audience**: the friends list plus Battle.net friends on the same game.
  The guild is opt-in and gets one-message summaries only.
- **Messaging**: addon whispers and Battle.net game data, plus guild addon
  messages once the guild is opted in. Off by default and toggled in
  settings. A score is sent only on a new personal best, and
  friends' scores are requested only when the leaderboard opens.
- **Enabled only once tested**: the protocol stays disabled until a test
  between two clients passes in game, which also compares replay hashes
  across machines. Until then the leaderboard shows the player's own records
  only, and the replay verifier re-simulates the player's own best runs.
  Release 1 ships only once this test has passed; a second player on Classic
  Era is enough to run it.
- **Limits**: SavedVariables are written only at logout, `/reload`,
  disconnect and quit, so a crash loses, and killing the game rewinds,
  everything since the last write. Replay verification proves that a run
  follows from its record, not that its talent build was earned, hence the
  point caps (section 6). The checksum is public tamper evidence without a
  secret salt, since addon code is readable.

## 10. Architecture constraints

- **Simulation and presentation are separate.** The simulation is pure
  Lua 5.1 that uses only Lua builtins, testable outside the game with
  `lua-5.1`. The presentation layer reads the simulation state, draws it, and
  turns player actions into inputs.
- **Compatibility layer**: the only code that knows the two clients differ.
  It owns every game global, `C_` namespace, event registration and CVar,
  plus any widget method that differs between the clients; the UI uses frame
  creation and methods on its own frames. The client is identified by
  interface number range (115xx Classic Era, 160xx Forever), every API is
  detected before use, a missing one disables only the feature that needs it,
  and calls that can return secret values on Forever are guarded.
- **Integer-only simulation state**: every number the simulation stores,
  saves or hashes is an integer (fixed point), and content numbers are
  authored as integers. The client writes SavedVariables numbers with 16
  significant digits, which changes many fractional values.
- **Nothing platform-dependent reaches the simulation**: no transcendental
  math and no `^`, no number formatting or parsing, no `pairs()`/`next`
  order, no locale-dependent string comparison; every ordering ends on a
  unique integer id. A lint and the headless test loader enforce this.
- **Integers are formatted with `%.0f`**: in the Classic Era client,
  `string.format` raises an error when `%d` gets a value outside the signed
  32-bit range, where `lua-5.1` prints it; `%.0f` prints integers exactly up
  to 2^53. The lint keeps integer conversions out of locale strings and
  literal format templates.
- **Own random generator**: the simulation carries its own seeded PRNG, its
  state part of the run, and never calls `math.random`: the client's
  generator is not `lua-5.1`'s and addons cannot seed it (Classic Era has no
  `math.randomseed`), so headless tests would pass and the game would
  diverge. Separate streams per purpose keep the build from changing which
  enemies a wave sends.
- **Fixed tick**: the simulation advances on a fixed tick, independent of
  frame rate, never reads a clock, and applies inputs at tick boundaries.
  Catch-up after a stutter is capped, so a run never fast-forwards; a hidden
  window stops it.
- **Exact resume**: a paused run is saved as a full snapshot with a checksum
  and continues bit-identically to an uninterrupted run. This holds because
  the state is integers; headless tests restore at many ticks and compare.
  All mutable state lives in one world value, never in modules, so a replay
  can run beside a paused live run. Saved data is one account-wide
  SavedVariables table.
- **Faults**: a Lua error during a tick stops the run and keeps the last good
  snapshot and the input log; a faulted run is never ranked, sent or paid.
- **Versions**: the addon, the save format, the simulation rules and the
  content are versioned separately. Content splits into what the simulation
  reads and what only the presentation shows; the content hash covers the
  first part only, so a text or icon fix never invalidates records.
- **Frame budget**: the client's AddOn performance monitor can offer to
  disable an addon that takes too much frame time, so per-frame work, replay
  slices and tick catch-up are bounded by measured time.
- **Combat safety**: frames stay insecure and never anchor to protected
  Blizzard frames; no secure templates, no replaced Blizzard functions (hooks
  only), no UIPanelWindows, no StaticPopupDialogs, no UIDropDownMenu,
  settings through the Settings API, no SetPropagateKeyboardInput. The
  window can then show, hide, fade and move in combat.
- **Pooled textures** for enemies and projectiles: a wave can hold hundreds
  of entities.
- **Data, not code**: content (section 7), towers, their positions and the
  spawn geometry are run data. The arena lives in simulation units, so the
  window's size and shape never reach the simulation.

## 11. Open points

1. Tuning: wave count and timing, the scaling per keystone level and per
   Endless wave, the Endless enrage wave, affix values and schedule, point
   payouts and prices, the trees' power caps. The values above are starting
   points for play and headless balance runs.
2. The other eight classes: archetype, families, ultimates, signature
   mechanics and placeable active, designed together before the effect
   system.
3. Release 1's content budget for nine classes: cards, enemies, bosses, tree
   nodes, achievements and skins.
4. To confirm in game: Forever's live interface number, addon messages
   across factions and rulesets, and 3D model support.
