# Keystone Keep — design brief

Status: draft. Settled decisions first, open points at the end.

## 1. Concept

A World of Warcraft addon: a Warcraft-themed, survivor-style tower defense
mini-game, made for downtime — flights, dungeon queues, waiting for a group,
fishing.

- One tower in the centre of a small patch of terrain.
- Enemies arrive from every edge.
- Upgrades come from a card draft offered on a timer.
- The tower fights on its own (auto-battler); the player's decisions are the
  build, plus a few active interactions (section 4).
- The game is meant to be hard. Progression comes from difficulty tiers,
  not from runs getting easier.

## 2. Target client

| Client | Role | Version |
|---|---|---|
| WoW Forever (`_forever_`, product `wowf`) | Target | 1.60.x (Classic-family 1.x client) |
| Classic Era (`_classic_era_`) | Development and testing until Forever is playable | 1.15.x |

- The `.toc` lists one interface number per client. Forever's number is read
  in game with `/dump select(4, GetBuildInfo())`.
- Every call into the game API goes through one compatibility layer, so an
  API difference between Forever and Classic Era is fixed in one place.
- Forever runs one large realm per ruleset (PvP, PvE, RP), so friends share a
  realm. Cross-faction addon messages are probably blocked: verify in game.

## 3. Sessions, pause and window behaviour

- **Triggers**: starting a flight, joining a dungeon queue, and a slash
  command. A run can be opened at any time.
- **Pause/resume anywhere.** The full run state is written to
  SavedVariables, so a run survives landing, `/reload` and logout, and can
  resume on the next flight or while fishing.
- **Combat**: entering combat (`PLAYER_REGEN_DISABLED`) pauses the run and
  hides or fades the window.
- **Fade while moving**: while the player moves (`PLAYER_STARTED_MOVING` /
  `PLAYER_STOPPED_MOVING`) and the mouse is not over the window, the window
  turns semi-transparent. It stays opaque on a flight (`UnitOnTaxi`) and on
  mouse-over.
- **Window**: medium-sized, resizable, never full screen. It never takes
  keyboard focus, so the player can fish or chat while it is open.

## 4. Gameplay

- **Class chosen at run start**: one of the nine classes of the client
  (Warrior, Paladin, Hunter, Rogue, Priest, Shaman, Mage, Warlock, Druid).
  The class sets the tower's archetype, its card pool and its ultimate.
- **Card draft** on a fixed interval.
- **Ultimate, once per run**: a class spell with a large effect (for
  example, Shaman: Bloodlust or a screen-wide Chain Lightning). Unlocked
  through the class talent tree.
- **Other active interactions** (candidates, all optional and
  talent-gated):
  - reroll or banish tokens for the card draft;
  - a placeable totem or ward with a long cooldown, which slows or taunts
    enemies;
  - clicking an elite to make it the priority target;
  - a resource bar (rage or mana style) spent on a small cooldown spell.

## 5. Run structure: the Mythic+ model

- **Official run**: fixed length, about 20 waves ending on a boss.
- **Keystone levels**: winning a run unlocks the next level. Each level adds
  difficulty and Mythic+ style **affixes** (Fortified, Tyrannical,
  Bolstering, Sanguine…).
- **Endless**: after a win, the player may keep the same build and keep
  going until the tower falls.
  - Endless grants **no progression points**; only official runs do.
  - Endless achievements may unlock **cosmetic** rewards (tower skins).

## 6. Progression

Two tracks:

- **Class tree**: class points, earned from official runs played with that
  class. Class-specific talents: the ultimate, the archetype's mechanics.
- **Account tree**: account points, earned from official runs with any
  class. Base stats shared by every class: health, defense, shared utility
  spells.

Reasons to keep playing besides talents:

- **Achievements unlock tower skins** (cosmetic only).
- The highest keystone level, tracked per class.
- New classes to level.
- A card codex to complete.

## 7. Content rollout

1. **First release**: one class (Shaman), and every mechanic in place: both
   trees, keystones and affixes, Endless, pause/resume, triggers, fade and
   combat pause, leaderboard, achievements and skins.
2. **Second release**: the other eight classes, with basic content each.

Classes, cards, enemies, affixes, talents and achievements are **data**:
adding a class means adding data files, not new code.

## 8. Visuals

- Warcraft only.
- Cards, enemies and spells use the client's own icons
  (`Interface\Icons\...`), so the addon ships no art of its own.
- **Tower skins** as 3D models in a model frame (`PlayerModel` /
  `ModelScene`, `SetDisplayInfo`), for example a totem, an arcane crystal or
  a guard tower. Feasibility on the 1.x client is still to be confirmed in
  game; 2D textures are the fallback.

## 9. Integrity and leaderboard

The goal is to discourage cheating among friends. Full prevention is not
possible: SavedVariables and the addon code are both plain text, and a
modified addon can send any score.

- **Deterministic simulation**: a seeded RNG plus the recorded player inputs
  (cards picked, ultimate timing…) fully determine a run. Pause/resume needs
  this anyway.
- **Checksum** over the saved state: a run whose saved data was edited by
  hand is flagged.
- **Replay verification** of friends' best scores: each one is re-simulated
  headless, in short slices spread over frames. It runs only while the
  leaderboard is open, never in combat, and only on each friend's best
  scores.
- **Leaderboard menu** in the addon: highest keystone per class, best
  Endless wave.
- **Messaging**: addon messages (whisper, guild). Off by default and toggled
  in settings. A score is sent only on a new personal best, and friends'
  scores are requested only when the leaderboard opens.
- **First release ships silent**: the protocol is designed and implemented
  but disabled until it has been tested in game.

## 10. Architecture constraints

- **Simulation and presentation are separate.** The simulation is pure
  Lua 5.1 with no WoW API calls, testable outside the game with `lua-5.1`.
  The presentation layer reads the simulation state and draws it.
- The simulation advances on a **fixed tick**, independent of frame rate.
  Replay and resume depend on this.
- **Frame and texture pools** for enemies and projectiles: a wave can hold
  hundreds of entities.
- Game API access goes only through the compatibility layer (section 2).
- Content is data (section 7).

## 11. Open points

1. Exact run length (waves, seconds per wave) and draft interval: tune
   through play.
2. Trigger behaviour: open the window automatically, or show a small prompt.
3. Display name of the account tree (candidates: Legacy, Renown).
4. The Shaman's first-release content: archetype, card pool, ultimate.
5. The addon folder and `.toc` name. WoW addon folders conventionally have
   no spaces: `KeystoneKeep`.
