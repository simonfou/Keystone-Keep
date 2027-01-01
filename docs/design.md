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
| Classic Era (`_classic_era_`) | Not a target (decision of 2026-11-05): no test effort; the compatibility code stays, and the TOC no longer lists its interface | 1.15.x |

- Addon folder and TOC: `KeystoneKeep/KeystoneKeep.toc`, title "Keystone
  Keep". One unsuffixed TOC lists the Forever interface number only:
  `## Interface: 16001`. There are no per-client TOC files and no
  game-type load conditions; the client is identified at runtime. Forever
  1.60.1 reports interface 16001 and `WOW_PROJECT_ID` 18; Classic Era
  1.15.9 reports 11509 and 2.
- Every difference between the clients is handled in one compatibility layer
  (section 10). A test that passes on Classic Era does not prove Forever: a
  feature counts as working on a client only once it has run there, and every
  release is smoke-tested on Forever.
- Forever uses rulesets (Normal, PvP, Roleplay, Roleplay PvP; Hardcore later)
  instead of chosen realms. Friends on the same ruleset can probably reach
  each other by whisper; friends on other rulesets only through Battle.net.
  Forever trial and Veteran accounts cannot send addon messages. Same-ruleset
  reach and cross-faction addon messages: verify in game.

## 3. Sessions, pause and window behaviour

- **Triggers**: starting a flight, a slash command, a minimap button and a
  key binding. There is no queue trigger: neither client has a Dungeon
  Finder. A run can be opened at any time.
- **Minimap button**: a round button with the addon's icon on the
  minimap's edge, at its lower left until the player moves it. A click
  does what `/kk` does; a drag slides it along the edge, and the angle it
  stops at is saved, in whole degrees.
- **Key binding**: one entry, "Open or close Keystone Keep", in a Keystone
  Keep section of the game's key bindings list. It does what `/kk` does and
  has no key until the player gives it one.
- **Trigger behaviour**: a flight's take-off opens the window, once a
  flight. With a run in progress it opens paused on the pause menu; one
  click resumes. A won run that waits opens on its victory screen. With no
  run it opens on the setup screen. A take-off in combat opens it when
  combat ends, or at once with Play on (Combat, below). No event names the
  take-off: the addon reads `UnitOnTaxi`
  for a few seconds after the player loses control and after a flight
  map's `TakeTaxiNode`. A setting for each trigger (Off, Prompt or Open)
  is not built.
- **Pause/resume anywhere.** The full run state is written to
  SavedVariables, so a run survives landing, `/reload` and logout, and can
  resume on the next flight or while fishing. A won run is kept the same
  way: it comes back to its victory screen, what it earned still listed,
  until Endless takes it on or a new run or another class drops it. A lost
  run, and an Endless run that ended, are not kept.
- **Resume is always the player's action**: a paused run never resumes on
  its own. A paused run opens on a pause menu: Resume, Restart, Main menu,
  Rush (a ranked run's only; section 5), Abandon run. Restart, Abandon run and the setup screen's Start run while
  a run is in progress ask once, inside the window (no Blizzard dialog),
  before the run is lost; the milestones and points it claimed stay.
  Cancel goes back with nothing changed, and the question goes with the
  window, a resume or a reload. The end and fault screens and `/kk new` do
  not ask. The menus scale down with the window, so their buttons stay on
  the board at its smallest size. No client event reports that the game
  window lost focus.
  Besides combat (Play on excepted), the run pauses on landing, while the
  window is hidden or the game menu is open, on a loading screen, a group invite, a ready
  check, AFK and death. No event names a landing: the addon reads `UnitOnTaxi`
  while the run plays. Where Forever keeps the AFK flag from addons, as it
  can in a dungeon or a raid, going AFK does not pause.
- **The main menu is a home of tiles.** The setup screen keeps the run's
  setup on top (class, keystone level, affixes, best win, ultimate, Start
  run and Rush, and Back beside them while a run is in progress) and holds,
  under it,
  one tile for each section, three to a row by order: an icon, a name, an
  optional line of state and an optional dot, with a tooltip. A click opens
  the section's screen, built on that first click, with a title and a Back
  to the home. A section lives in its own file and registers once with
  `ns.Menu.register` (`UI/Menu.lua` lists the fields); a section not built
  yet registers nothing and shows no tile. The orders are Talents 10,
  Achievements 20, Codex 30, Leaderboard 50 and Options 90, which shows on
  Forever only. Rush (order 60) is a section without a tile, opened by the
  Rush buttons (section 5). An Appearance section (order 40) is not built:
  the outfit is chosen on the setup screen (section 8). Endless has no tile: it is a
  button on the
  victory screen. The pause menu, the end screen and the draft are not
  sections.
- **The hero stands on the main menu**, on Forever: between the class line
  and the outfit line, the class on the menu dressed as its run would dress
  it (section 8, the tower's hero), in the same body, idle. It follows the
  class arrows, the outfit arrows and the player's model; during a run it
  shows the run's class, and the paused run keeps its own hero. Its place
  is 72 to 120 units high: what the window leaves over the menu at the
  scale its width allows, and the menu scales down, to 70% at least, to
  hold 72. In a window too small for that, the menu has no place for it.
  The body takes 88% of the place's height, so tall helmets stay clear of
  the class line. The figure shows only once fully dressed, so the place is
  empty for a moment after each arrow click; after 1 s without one the
  class's icon stands in until the figure is ready. A refused figure is
  asked again 5 s later, or at once when the model changes, and no creature
  display ever stands in here. Nothing in the menu moves meanwhile.
  `/kk state` names the figure's state.
- **One run and one Rush per account**: progression, the ranked run in
  progress and the Rush in progress are account-wide, so a paused run
  resumes on any character of the account. Starting a new run abandons the
  current one: it is dropped, with no loss recorded; the milestones and
  points it claimed stay. The Rush (section 5) is saved apart: starting,
  playing or ending one never drops or changes the ranked run, and a new
  Rush replaces only a Rush. One is on screen at a time; Main menu from a
  Rush saves it and goes back to the ranked run. Each client keeps
  its own saved data: progress made on
  Classic Era does not carry over to Forever.
- **Combat**: a setting, "In combat", says what entering combat
  (`PLAYER_REGEN_DISABLED`) does; it is read as the fight starts.
  - **Hide** (at install) pauses the run and hides the window. After
    combat the window comes back paused; one click resumes.
  - **Fade** pauses the run and fades the window to 20% with clicks passing
    through; it takes no mouse until combat ends, so `/kk` or its key
    binding closes it. One click resumes after combat.
  - **Play on** neither pauses, hides nor closes: a run that plays goes on,
    a paused one stays paused and Resume works, and `/kk`, the key, the
    minimap button, a new run and a take-off act as outside combat. The
    window is at 20% except under the mouse, where it is opaque; it takes
    clicks as usual, so the game behind it gets none. The other pauses
    still apply.

  Not built: a key that resumes.
- **Fade while moving**: while the player moves (`IsPlayerMoving`) and the
  mouse is not over the window, the window fades to 50% and the run plays
  on. It stays opaque on a flight (`UnitOnTaxi`) and on mouse-over.
- **Window**: about 40% of the screen height by default, or up to 47%
  where that is under 480 units, so that a small screen shows the menu's
  figure at its usual text size; resizable between about 25% and 75%,
  left-middle, drawn below Blizzard's panels and dialogs.
  It never takes keyboard focus, so the player can fish or chat while it is
  open. Escape keeps its usual job (stop a cast, clear the target) and does
  not close the window.

## 4. Gameplay

- **Class chosen at run start**: one of the nine classes of the client
  (Warrior, Paladin, Hunter, Rogue, Priest, Shaman, Mage, Warlock, Druid),
  picked with arrows on the setup screen; the last one chosen is
  remembered. A run in progress keeps its class until it ends or is
  abandoned; choosing another class after it ends drops its end screen.
  The class sets the tower's archetype, base attack, card pool, interrupt,
  placeable and ultimates. Each class has three build families, one per
  classic talent tree (section 7).
- **Spells follow Forever's kit first.** Where it falls short, spell rows
  that both clients hold but Forever does not teach (rune and NPC spells)
  come next, then Retail spells. An invented spell is allowed only to fill
  a gap or fix a major calibration problem.
- **Card draft** at the end of every wave: pick one of three cards, or Skip
  for a small fixed reward. An open draft freezes the run until the player
  chooses, so an unattended run advances at most one wave. Departure: on
  the contact roster a Skip gives nothing, since every body that reaches
  the tower costs health and a heal on each Skip carries a tower that
  never drafts a wave or two further ([enemies.md](enemies.md#the-rules));
  the Skip button reads plain "Skip", where a set whose Skip heals reads
  its heal ("Skip: heal 3%").
  - The starter draft names the run's threat under its title, in
    outlined orange letters ("Threat: Swarms"), and the answer it asks
    of the tower on the line below ("Hit many at once"), before the
    starter is chosen (section 5); its title names the run's two
    families ("Defias and the Scourge"). The title's words stay along
    the board's top edge as the run's title through every wave, in
    outlined letters under the enemies, and step under an end boss's
    strip; the threat's name ("Threat: Swarms") stays right under them,
    in its outlined orange letters, and hides with them.
- **Slots**: 6 active slots for most classes, typed slots included (Seal, pet,
  Finisher, Poison, Opener, Aura, Armor, Ward, Demon, Curse, Bane). The
  Shaman has 3 spell slots plus 4 element totem slots, the Druid 6 spell
  slots with its form's starter among them, and the Warrior 5 spell slots
  and no typed one. The base attack, the interrupt and the placeable take
  no slot.
  - A card drafted for a full one-card slot (a Seal, a totem of that
    element) replaces the card there and keeps its rank, up to the new
    card's last one; a new Hunter beast starts at rank I. A Druid form
    stays for the whole run, and so does a Warrior stance, which comes
    with its family's starter and is never drafted.
  - Once every Spell slot is full, no new Spell card is offered.
- **Ranks**: every spell has 4 ranks within a run. Its Spell card gives
  rank 1; three Rank cards, generated from data, raise it. A few spells
  stop at rank 1 where a rank would raise no number.
  - A Rank card says what the rank does, not "+1 rank": each number it
    raises, from the old value to the new one, the new one in green, in
    the unit the spell's own card uses. The numbers are read from the
    compiled data. A part the spell card does not print is named
    ("Judgement" for the Seals). What a finisher gains per point above
    its cost is one of those numbers: where the line has no room, the
    tooltip gives it.
  - Its third line is the spell's share of the run's damage over the last
    3 waves, so the player can judge whether the rank is worth taking.
    While no wave was counted, as after a reload, the spell's note shows
    there instead.
  - The tooltip adds the same change in damage before bonuses, the other
    spells the run owns that the rank raises too, "Nothing else changes"
    and the note.
  - A note's numbers follow the rank as well: those the rank raises show
    at the rank the card gives, in green.
  - A Spell card for a slot already taken says what it replaces and the
    rank the slot keeps, or that it is now rank I (a Hunter beast, or a
    one-rank card over a higher rank), and gives its numbers at that
    rank.
- **Ultimate, once per run**: a class spell with a large effect, chosen
  before the run among those unlocked. Each family's ultimate is the first
  node of its class-tree branch (section 6). It scales from the build: it
  reads the current rank of one owned spell (rank 1 when that spell is not
  owned), and the global damage cards apply; no ultimate deals a flat
  number. It never skips a boss (boss rule below). Endless starts with a
  fresh charge.
- **Interrupt**: every class has one built in, with no slot and a cooldown
  of 10-20 s. It fires on its own, only at an enemy casting within its
  range, aiming at the cast that ends soonest. Cards can add more.
- **Placeable**: every class has one (section 7), dropped at a point clicked
  with either mouse button, within range, on a long cooldown. It sits in the
  class tree's root node (section 6), whose icon stands in the board's bottom
  right corner and shows the wait.
- **Other active interactions**: Refresh and Banish, two Keep nodes of 3
  ranks, each rank giving one use per run, spent in wave drafts only.
  Refresh deals a new full draft that leaves out the cards shown. Banish
  takes an offered card out of the run's drafts for the rest of the run
  (a Rank card: no more ranks of that spell) and deals a new draft,
  without spending a Refresh.
  - In the draft panel they are two icons beside Skip, the uses left in
    each corner. They are hidden in the starter draft and when neither the
    run nor the profile has a rank of the node, and greyed, with the reason in the tooltip,
    when the run took no rank, none is left, a Refresh lacks enough other
    cards, or no card is offered.
  - Refresh takes one click. Banish arms first: the offers turn red, Skip
    reads Cancel, and the next card clicked is banished. Banish, Cancel,
    Refresh, a right click, the panel hiding or the window closing disarms
    it, spending nothing.
  - After a Refresh, a Banish or a click that disarms, clicks on the draft
    wait for the new draft and 0.4 s, so a double click never takes a card
    of it, nor skips or refreshes after a Cancel.
  - Not in release 1: clicking an elite to make it the priority target, and
    a resource bar spent on a small cooldown spell.
- **Hidden counters**: Rage, combo points, soul shards, Maelstrom and the
  like are spent by the tower on its own. Any counter of 5 or less shows as
  a read-only icon under the hero, just below its boots, with the number
  held at its bottom right: the icon of the card or node that fills the
  counter (an ability's, where no one card does), its edge gold once full.
  The icons stand side by side in one centred row; Rage shows as a wide bar
  there. They are large enough to read at a glance (21 px on a 432 by 480
  window at 1.2 px a unit), so an enemy behind one is partly hidden. A
  counter that starts above 0 (Lightning Shield's orbs, Shadowguard's
  charges) shows only once its card is owned. The state badge has a black
  edge and a thin gold line. Hovering the tower or its counters names its
  state, then each shown counter with its value over its cap and one line on
  what it does.
- **Tower and enemies**: each tower ability has a cooldown, a range and a
  targeting rule (by default, the enemy closest to the tower). Hits are
  instant; the presentation draws a ranged ability's bolt in flight, on
  Forever its spell's missile or its school's ([classes.md](classes.md#missiles)),
  and none for a strike at arm's length. Damage reduction is
  shown as Armor. The run is lost when the tower's health reaches 0.

Enemies ([enemies.md](enemies.md)):

- **The contact rule**: every enemy walks to the tower and fights in
  contact; none holds a range. An enemy may cast on its way in (a bolt or
  a heal from a set distance, a summon from anywhere) and still ends in
  contact. Every bolt or heal on approach starts within 58 of the tower,
  so a range-60 interrupt reaches it; a melee-range interrupt reaches the
  casts made at contact.
- **Melee and ranged towers**: a melee family fights with a melee base
  attack, and its enemies die at the tower. Durability (health, Armor,
  sustain), not reach, is the lever that lets a melee tower hold the same
  place as a ranged one. A ranged family kills on approach, and what
  reaches it hurts. Headless feel gates hold a family to its role: a melee
  family lands most of its damage, and kills most enemies, within 28 of
  the tower; a ranged family's default gate asks 60% of its kills beyond
  28. Departure: on the contact roster the 14 ranged families (the three
  Hunter, Priest, Mage and Warlock families, Elemental and Balance) clear
  their ring close in, and each class's tests lower the limit to what its
  family holds, from 3% beyond 28 (the three Priest families and Balance)
  to 30% (a Mage family); each class's tests state its own numbers.
- **Variety comes from mechanics and numbers, not from range**: swarmers
  in packs from wave 1, runners, bruisers, shooters and casters that cast
  on approach, healers, a sapper that dies with its own first hit,
  splitters that die into adds, and summoners. Elites and bosses add one
  or two of these mechanics. A swarm body hits for little, so damage taken
  grows with the number of bodies that arrive, and area damage matters.
- **Families and names**: enemies come in creature families: the
  murlocs, the Scourge, the Defias Brotherhood, the gnolls and kobolds,
  the ogres and the demons of the Burning Legion. A run meets two of
  them, the family pair its seed draws. Each enemy has its own name in
  the addon's strings and the creature type of its creature.

Combat rules shared by every class:

- **Who enemies attack**: the tower, or an ally that taunted them; a melee
  pet's bite counts as a taunt. Other allies (totems, wards, pets) are never
  attacked.
- **Retaliation is support only**: damage dealt when enemies hit the
  tower never carries a family. Each family must kill a lone boss mostly
  with its own damage; a headless "boss alone" report measures every
  family against each end boss its roster can bring, at keystone 5,
  against the median of every class's families. Effects that turn Armor,
  max health or a shield into damage read the class's base values only,
  never The Keep or Stat cards.
- **Crits**: 5% base chance for x1.5 damage. Direct hits can crit;
  damage-over-time ticks never do.
- **Control**: when a root, stun or freeze ends, the enemy is immune to all
  three for 2 s. Frozen is a stun with its own tag: no move, attack or cast;
  it lasts half as long on an elite. A breakable stun (Gouge, Sap) ends on
  the next damage it takes. An interrupt locks out only the cast it
  stops; a silence locks out casting whether or not the enemy is casting.
- **Bosses and control**: a boss is never stunned, frozen, rooted or knocked
  back, but each of these still interrupts its cast unless it comes from
  an ultimate. A freeze also slows a boss by 25%. A taunt holds a boss 3 s at
  most, and a slow or an attack slow on a boss is halved. A card that breaks
  this rule says so on its face.
- **Bosses and ultimates**: screen-wide damage deals 25% to a boss. During
  a buff ultimate, a hit on a boss gets a quarter of the bonus. Control from
  an ultimate never stops a boss.
- **Health costs** are small and guarded, so no spell can lose a run on its
  own: Hellfire costs 10% of current health once, never below 1; Shadow
  Word: Death's backlash is 5% of max health and never fires when it would
  take the tower below 10%.

## 5. Run structure: the Mythic+ model

- **Official run**: 20 waves. Waves are timed (about 30 s, and a wave
  cleared early brings the next one at once) and survivors carry over, so
  pressure builds on a weak build. A wave is a few packs, not a stream.
  When a wave's draft opens with no enemy alive, the board stays in view
  for 0.6 s, so the last deaths show, and then the draft panel opens. The
  run is already frozen then. The starter draft, a draft that opens with
  enemies alive and a restored run's open draft do not wait.
  Waves 5, 10 and 15 open on a lesser boss (an elite), wave 20 on an end
  boss. The last wave ends only when its end boss or the tower dies. A run
  lasts about 11 minutes, two or three flights.
- **No known script**: each wave lists alternatives (three, four on wave
  20), and the run's seed draws one as the wave starts. Two runs do not
  bring the same waves, and the end boss, one of two, is not known until
  it walks in. The draw reads the seed alone, never the build or how fast
  a wave fell, so a run still replays and resumes bit for bit. Enemies and
  lesser bosses may come back on a later wave, with that wave's scale and
  a larger escort. No run follows a named dungeon's sequence.
- **One threat per run**: the seed also draws one of four threats
  (swarms, casters, sappers, brutes), never tied to the keystone level.
  From wave 3 to wave 19, wave 10 aside, every wave leans towards it:
  more of the enemies whose answer it asks for (area damage, an
  interrupt or a kill order, a kill before contact, Armor cuts and
  single-target damage), fewer of the others. The theme is known from
  the starter draft; the waves are not
  ([enemies.md](enemies.md#run-threats)).
- **Keystone levels**: one ladder per class. A win unlocks the next level,
  and any unlocked level can be replayed. Each level up to 5 adds about
  8% enemy health and damage, and each level above 5 about 2.5%,
  compounding. Levels 1 and 2 play 90% of that: they are the way in, and
  an Endless run after a win there is eased with them. Level 1 is an
  on-ramp won within a few attempts, and level 2 is not yet a hard level.
  From level 3 the ladder is hard by pressure, never by a wall: a class's
  main build, played with what its points buy, is meant to win about two
  runs in five at 3, three in ten at 4, one in
  five at 5, and about 15%, 10%, 7% and 5% at levels 6 to 9. By level 5
  the Keep and the build's own branch are full, and a level above it
  buys only nodes of the other branches, hence the smaller step there.
  From level 6 the affixes take the place of that step: levels 6 to 9
  each name what makes them harder and take no hidden step, and levels
  above 9 keep the 2.5% step. The affix sizes put the nine main builds'
  median on those four targets (15.8%, 9.6%, 5.6% and 5.0% on 480 fresh
  seeds a class). Single classes still miss their band, the Warrior
  most: well over it from level 7.
- **Affixes**: Mythic+ affixes in tower-defense form, fixed per keystone
  level from a data table (`rules.affixes`: a row is active from its level
  up). The schedule: none from +1 to +5; Fortified
  at +6 (regular enemies, +3% health and damage); Mortal Wound (each melee
  hit on the tower cuts its healing 9% more, up to 10 stacks) and
  Bolstering, shown as Battle Shout (+2% health and plain-attack damage a stack,
  up to 5), at +7; Tyrannical (elites and bosses, +6% health and damage)
  at +8; Raging, shown as Wild Rage (+40% damage under the low mark), at
  +9. Sanguine and Teeming are not in the set.
- **Endless**: any win opens it. The same run continues after the boss dies,
  with the same build; the official result is saved at the kill.
  - Drafts continue; each wave adds about 6% enemy health and damage,
    compounding; a boss comes every 10 waves; the level's affixes stay. An
    enrage from a fixed wave ends any run, which keeps every number within
    the simulation's integer range.
  - Endless grants **no progression points**; only official runs do.
  - The Refresh and Banish uses left carry over into Endless; none is
    refilled.
  - Endless achievements may unlock **cosmetic** rewards (tower skins):
    each class's Survivor, Endless wave 30 with it, unlocks its second
    dungeon set as an outfit (sections 6 and 8).
  - Built: a win's end screen offers Endless after the next level (or
    after Restart), with its rules on the button's tooltip. The offer
    outlives a `/reload` or a logout (section 3), and one click runs it,
    with no Resume to press after it. Its waves replay the last ten
    official waves in turn, each drawn again from that wave's
    alternatives, so a lesser boss opens waves 25, 35 and 45 and an end
    boss waves 30 and 40. Each lasts as long as wave 20's gap,
    and one cleared early brings the next at once; enemies still coming
    from the wave it replays give way to its own. The scale starts from
    wave 20's and adds 6% a wave. The enrage at wave 50, 30 waves past
    the last, ends the run as lost. A draft follows each Endless wave up
    to wave 48, and the run's title names the Endless wave. Endless
    claims no milestone; once it ends, its end screen names the wave it
    fell on and the run is kept as the class's best Endless when it
    beats it (section 9). These numbers are engine constants
    (`Sim/Endless.lua`), not content, so Endless changed no official run,
    no content hash and no rules version. Its waves count for the
    achievements as the run reaches them (section 6), and the end screen
    names each step the run earned, its win's included.
- **Seed**: each run draws a fresh random seed, stored with the run.
  Replaying a level draws a new one, and with it other waves.
- **Rush**: an unranked short run of about 4 minutes, for a short flight or
  for a player who wants to click more often. Its button stands beside
  Start run on the setup screen and on a ranked run's pause menu, and reads
  Resume Rush while one is saved. It plays the class chosen on the setup
  screen, which a ranked run in progress keeps (section 4).
  - 10 waves, 15 s apart, drawn from the first ten official waves; lesser
    bosses open waves 5 and 10, and clearing wave 10 wins.
  - The player picks one of the class's three ultimates and has its
    placeable from the start. Talents and The Keep do not count. The first
    card of the fourth draft is Rare or better.
  - No keystone level. Enemy health and damage are set per class
    (`Content/Rush.lua`), so that a player who stays in one family wins
    about three Rushes in five (`tools/rush.lua`).
  - It pays no points, unlocks no level or outfit, posts nothing in chat,
    changes no best win and enters no leaderboard. The codex counts it, and
    with it the achievements for parts of the codex completed and the Start
    tab's goals (section 6), which together give starter shoulders.
  - Its end screen shows the time taken, card picks included and pauses
    not, and the class's fastest Rush won, with Rush again first.
  - Its content is a set of its own, derived from the class's and hashed
    apart, so tuning a Rush changes no official content hash, saved run or
    record. A saved Rush that no longer loads is dropped.

## 6. Progression

Two trees, bought with points from official runs:

- **Class tree**: one per class, one branch per build family. Each branch
  opens with its family's ultimate, priced so that the first official run
  pays for it; deeper nodes add advanced cards and mechanics and upgrade the
  ultimate. A shared root node holds the class's placeable: bought once, it
  opens after any one ultimate node. The tree mostly adds options rather
  than raw power.
- **The Keep** (the account tree): nodes that work for every class —
  Fortitude (health) and Stoneskin (damage reduction), 5 ranks each;
  Refresh and Banish, 3 ranks each, one use per run a rank; all at 1 point
  a rank, taken in that order under the run's Keep cap. A fourth card per
  draft is planned and not built.
- **Power stays small and capped**: maxed trees are worth about 2-3 keystone
  levels (a full Keep gives +10% health and 10% damage reduction).
  Above that, only the build and the player's choices climb the ladder.
- **Points** are paid once per class and keystone level, at milestones:
  waves 5, 10 and 15, and the win. A milestone already claimed pays nothing.
  Usable points are capped by what a replay can check: class-tree points by
  the run's keystone level, Keep points by the player's highest level on any
  class; points beyond the cap stay banked.
- **One Talents screen** shows both trees: the class tree left of a
  divider and The Keep in a column right of it, each with its own points
  line and its own Respec. Respec is free and needs no confirmation, since
  every point can be bought back. Buying or a respec during a run changes
  the profile only: the run keeps its loadout, and the change applies from
  the next run.

Reasons to keep playing besides talents:

- **Achievements** (`Content.achievements`, `UI/Achievements.lua`):
  goals a profile reaches once for good, forty-nine of them on a panel of
  five tabs. The first, Start, holds eight easy goals for a new player's
  first runs: Back for More (finish 3 runs, won or lost), The Keep Stands
  (win a run at any keystone), Boss Hunter (kill 12 lesser or end
  bosses), Page Turner (complete 75 codex entries), Crowd Control (kill
  5,000 enemies), Home Improvement (spend 10 points in The Keep),
  Altoholic (finish a run with 3 classes) and First Steps (earn the other
  seven). None of them is earned before the third finished run; until
  then a count already reached reads "After run 3". A finished run is one
  won or lost, a Rush included, as the codex counts its class's kit
  cards; a save from before those counts has one won run for each level a
  class won. They come in any order, and the panel opens on Start until
  all eight are earned, then on Classes. Several earned in one run share
  one line of its end screen. First Steps gives every class its armour
  type's starter shoulders (section 8). Each class has an Adept (a win at keystone +5 with it), a
  Champion of six steps (wins at +10 to +15) and a Survivor (Endless
  wave 30 with it, at any keystone); each armour type a Veteran (a win
  at +7 with any class of that type); the codex has eight (100 and 220
  entries completed, every entry, every card of one class, every
  neutral card, every enemy, every boss, every affix beaten); Endless
  two more, with any class (Until the Enrage, holding out to the enrage
  at wave 50; Endless Master, wave 30 at keystone +10 or higher). They
  are the only path that unlocks the tower's cosmetic rewards (section
  8): an Adept its class's outfit, a Veteran its armour type's, a
  Survivor its class's second dungeon set, each Champion step one piece
  of the class's tier 1 set. The steps earned are kept for the account
  (`db.achievements`: each achievement's steps by id, an id this
  version does not know kept) and never fall, nor does the codex, except
  by the player's own reset (section 9). The Endless ones count
  the furthest Endless wave each class reached at each keystone, kept
  as `db.endlessWaves` as the run reaches it (the Leaderboard's best
  Endless ranks by keystone first, so it may hold a shorter run). They
  are weighed silently at login, so a profile keeps what its bests, codex
  and Endless waves already reach; after a Keep purchase, which names in
  the chat what it reaches and its reward; and after each step of a run,
  Endless included, which names each step it earned in the chat and on
  its end screen.
- The highest keystone level, tracked per class.
- New classes to level.
- A **codex** to complete: one entry per card, enemy, boss and affix, from
  unseen to seen, then picked or killed. A card is seen when a draft
  offers it and picked once a run owns it, so a class's kit cards are
  picked from its first run. An enemy or a boss is seen when it appears on
  the board and killed when it dies there, except by its own explosion: a
  sapper that bursts on the tower is seen, not killed. An affix is seen
  when a run is played at a keystone it is active at, and beaten when such
  a run is won. An unseen entry shows a question mark and no name; a seen
  one its icon or portrait in grey; a completed one in colour with a gold
  border. Only the run played in the window counts: the leaderboard's
  replays add nothing. The codex is account-wide, kept in the saved data,
  and its tile on the home counts the entries completed over the total.

  An entry's tooltip also gives stats. An enemy or a boss shows how it
  fights once killed: creature type, a boss's waves, health and Armor, hit,
  cast, death spawn and time to the tower, the numbers of a 20-wave run at
  the keystone of the ranked run on screen, or else at the one the class's
  next run starts at. Health and hits are a range over the waves it comes
  in, before the tower's Armor, blocks and dodges; Rush and Endless scales
  are not shown. A card seen or picked shows each number its rank raises,
  at every rank, in percent and in damage before bonuses. The player's
  history takes the place of the state once there is one: kills (a boss's
  kills of the times met), a picked card's runs and wins, a beaten affix's
  runs won. Kills count in every run played in the window; runs count only
  as they end, won or lost, never abandoned ones, and the end of an Endless
  run does not count its won run again. The counts are kept beside the
  states; a codex saved before them says from which day each one counts.

**Brag** (WoW Forever only): when a run sets a new personal best (a win
at a keystone above the class's best), the addon posts one line in
guild, party or say chat, chosen in its settings; guild by default. The
line reads "[Keystone Keep] New personal best: keystone +4 cleared with
the Warrior. Beat that." and claims nothing else. It is on from install.
One checkbox in the game's settings, under AddOns, mutes it: muted, the
addon sends no line to any chat channel, by any path, and prints none of
the brag's own notes; its other lines in the player's own chat window
(points earned, a level unlocked) stay. The checkbox's default is
muted, so the panel's Defaults button can only mute. Nothing is posted
on a loss, on a replay of a level already won, for a run marked
unranked or stopped by an error, or when the player is not in the guild
or group chosen; no other channel is then tried. At most one line goes
out per run end and per class and level. A development copy's
`/kk invincible` run, whose tower takes no damage, posts its win by the
same rules but keeps nothing (no points, best, record, achievement or
codex entry), so it can be won again for the next channel and takes no
real first best's line. The same checkbox, the channel
and the version notice's switch sit in the addon's own options panel,
which a gear left of the window's Pause button opens; it pauses the run,
and closing it shows what it covered, so the run goes on only on Resume.
The same panel holds the spell-sound mute, under the chat one and in the
game's settings too: off at install; the settings panel's Defaults button turns it on, and
saved data that does not load keeps it on. Muted, the hero leaves out the cast
visuals whose kit carries a sound (Content.spellKitSound). The visuals
themselves are presentation only (Content/SpellKits.lua, outside the hashed
content): the cast kit of the spell visual of the card that lists the
ability, played on the hero's actor (or the creature display standing in
for it) on Forever only, by UI/Skin.lua through Compat/Model.lua, its
particles at half size, on a scene wider than the board so that no scene
edge cuts them, cleared after three seconds (Content.spellKitMs ends
Whirlwind's and Fan of Knives' sooner) and on a pause, a reset, a hidden board or a new
world. No precast kit is used: their sounds loop.
The same hits show on the board, on Forever only too: UI/Impacts.lua draws
each strike of the tower's as flat pictures of the client's spell textures
on the enemy it hits (Content.impactOf, Content.impactMelee and
Content.impactSchool, also in Content/SpellKits.lua), six impacts at most,
the rarest ability's first, with no sound and no 3D scene
([classes.md](classes.md#impacts)). So does what flies there:
Content.missileOf and Content.missileSchool name the missile UI/Bolts.lua
draws, flat too and silent, in place of a tracer ([classes.md](classes.md#missiles)).
The options panel also has a tile on the main menu's home, which opens it
as a screen with a Back to the home. Both places write the same saved
settings and each shows a change made in the other. `/kk settings` opens the game's settings; `/kk mute` and
`/kk unmute` work from chat. The game
can refuse a line an addon sends by itself: Say outdoors, and Guild when
the guild's chat is linked to Discord. Then that channel takes no more
lines by itself until the next login or `/reload` (the others still do),
and the run's end screen gets a **Brag** button, first in its menu, whose
tooltip names the chosen chat: the click sends the line, which the game
can take as the player's own act. Once sent, the button stays, greyed, so
that no other button moves under the pointer. The next run drops a line
not sent. A block naming another addon is not a refusal. Saved
data that does not load (too large to load, damaged, or from a newer
version of the addon) keeps the brag muted for the session. Fresh data
that replaces data too large or damaged is saved muted, so the brag
stays muted in later sessions until the player unmutes it; data from a
newer version keeps the mute value it holds and mutes each session that
reads it. A saved channel other than guild, party or say mutes the
brag, so no line goes to a channel the player did not choose. Two
limits remain: a saved-variables file that is deleted reads as a new
install, so the brag is on again; and a mute set since the last logout
or `/reload` is lost if the client crashes, since saved variables are
written only then.

**Version notice** (WoW Forever only): the addon's version is the
leading a.b.c of the TOC's `## Version` field; without one the notice
stays silent. A few seconds after the first loading screen of a session,
in a guild, the addon sends that version to the guild's copies of the
addon: one addon message under its own prefix, `KeystoneKeep`, on the
guild channel only, which no chat window shows. A message is read only
from the guild channel, under that prefix, as a strict a.b.c (at most 16
characters, a up to 99, b and c up to 999); anything else, and the
player's own echo, is ignored.

- A newer version prints "Keystone Keep 0.2.0 is available; this is
  0.1.0." in the player's own chat window, once per session at most.
  The newest version heard is saved with the server's time, and the
  next login prints the line again while that version is newer than the
  installed one and was heard within three days; otherwise it is
  dropped.
- An equal version does nothing, whoever sent it.
- An older version schedules one reply with this version after a random
  1 to 5 seconds. The reply is dropped when anyone sends a version equal
  to or newer than this one meanwhile, and an older version heard within
  10 seconds of such a message counts as answered: it gets no reply.
  Every send, the login's included, goes through one throttle: one
  attempt per 10 seconds, whatever the client answers, and a refused or
  throttled send is dropped, never retried. No timer, no reply.

So N players online cannot set off a loop: a reply only ever follows a
strictly older version and carries a strictly newer one, so the versions
along any chain of replies rise, and a chain holds at most D + 1
messages, D being the number of distinct versions online newer than the
newcomer's. After one login, only the n members running a newer version
send. Whoever hears a version at or above its own takes the older ones
heard in the next 10 seconds as answered, so a reply that crosses an
answer does not re-arm the reply that answer cancelled. While every
message arrives within 2.5 seconds, no member sends more than once after
one login, so the guild sends at most 1 + n messages, and at most 1 + D
when messages arrive faster than the delays spread. A second send from
one member would need, 10 seconds after its first, an older version from
a member that heard the first and did not count it as an answer, and
every link of the chain below that one meets the same wall down to the
login. With slower delivery, L seconds, every send still falls within D
x (5 + L) seconds of the login and each newer member sends once per 10
seconds at most: at most 1 + n x (1 + floor(D x (5 + L) / 10)) messages.
A checkbox in the addon's settings, on from install, turns the notice
off: off, the addon sends, answers and prints nothing. It is independent
of the brag's mute, which governs what other players see in chat; this
message is invisible to them. A value that is not a boolean, fresh
settings that replace damaged or too-large saved data, and saved data
that did not load read as off, as the brag reads muted. Defaults turns
it on. The notice works only while the settings panel that holds its
switch is registered.

## 7. Content rollout

1. **MVP** (internal): the Shaman alone, placeholders allowed, to validate
   the idea, the mechanics and the feel.
2. **Release 1**: the complete, fully working game — all nine classes and
   every mechanic: both trees, keystones and affixes, Endless, pause/resume,
   triggers, combat pause, own records with their replay check, codex,
   achievements and skins. There is no Shaman-only release. Not in the
   first release: the friends leaderboard (section 9) and the other
   not-built parts marked in this brief.

**Enemy rosters**: the roster of the murlocs, the Scourge, the Defias,
the gnolls and kobolds, the ogres and the demons follows the contact
rule (section 4), and the nine classes run on it. It is the only roster
the addon ships; a run meets two of its families
([enemies.md](enemies.md)).

**The nine classes**, three families each, after the classic talent trees:

| Class | Archetype | Families | Ultimates | Placeable | Interrupt |
| --- | --- | --- | --- | --- | --- |
| Warrior | Melee keep. Rage from hits dealt and taken. Locks casters out on their way in. | Arms, Fury, Protection | Bladestorm, Recklessness, Challenging Shout | Mocking Banner (taunt) | Intercept (15 s) |
| Paladin | Holy melee. One Seal changes every swing; Judgement throws it at range. | Holy, Protection, Retribution | Holy Wrath, Templar's Bulwark, Avenging Wrath | Light's Hammer (slow) | Hammer of Justice (15 s) |
| Hunter | Damage far from the tower: longest reach, pet, hawks, traps. | Beast Mastery, Marksmanship, Survival | Bestial Wrath, Rapid Fire, Wildfire Bomb | Frost Trap (slow) | Scatter Shot (12 s) |
| Rogue | Poison on every hit, a Stealth opener each wave, slotted finishers. | Assassination, Combat, Subtlety | Venom, Killing Spree, Shadow Dance | Distract (root and disarm) | Kick (10 s) |
| Priest | Two schools that feed each other: channels, shields that burst, novas. | Discipline, Holy, Shadow | Ultimate Penitence, Halo, Mind Sear | Void Tendrils (root and taunt) | Silence (20 s) |
| Shaman | Four element totems, bouncing lightning, melee hits turned into bolts. | Elemental, Enhancement, Restoration | Chain Lightning, Rage of the Farseer, Call of the Elements | Stoneclaw Totem (taunt) | Earth Shock (12 s) |
| Mage | Sets up a state (Charges, Ignite, Frozen), then cashes it in. | Arcane, Fire, Frost | Arcane Power, Combustion, Blizzard | Ring of Frost (freeze) | Counterspell (20 s) |
| Warlock | Kills become soul shards. DoTs jump on death. A demon to swap or sacrifice. | Affliction, Demonology, Destruction | Bane of Doom, Inferno, Hellfire | Exhaustion (slow, shard on death) | Death Coil (20 s) |
| Druid | The shapeshifter: one form per run; Feral shifts Cat and Bear on its own. | Balance, Feral, Restoration | Hurricane, Berserk, Tranquility | Nature's Grasp (root field) | Feral Charge (12 s) |

Each family has to win by killing; none is a healing or defense build.
Class rules beyond the table:

- **Warrior**: the only class that silences the whole field, bosses
  spared (Challenging Shout). Execute is an Arms card.
- **Paladin**: the base attack is a melee Holy Strike (reach 24), and
  Judgement, at range 60 every 8 s, is its reach. Exorcism hits any enemy
  and always crits Undead and Demons.
- **Hunter**: beasts are draft cards; a new beast replaces the pet. Survival
  is traps first, melee counter-blows second. Multi-Shot is in the kit as
  every family's ring clear, and the traps are thrown under the enemies
  at the wall.
- **Rogue**: every family drafts the poisons; only Assassination gets the
  poison boosters. Every Rogue starts each wave in Stealth, whose first
  strike crits; an opener card can replace it. Combo points are one counter
  on the tower, kept through kills (the Feral Druid's too).
- **Priest**: Smite is every build's base attack, and Holy Nova is in the
  kit as every family's ring clear. Cards built on Priest racial spells
  are open to every Priest; their tooltips name the race that has the
  spell in the game.
- **Mage**: Shoot (a wand) is every build's base attack, and Arcane
  Explosion is in the kit as every family's ring clear. Frost Armor is
  worn from the start.
- **Warlock**: Rain of Fire falls around the tower from the kit, every
  family's ring clear. One demon at a time. Demonic Sacrifice follows
  Forever's rule: a new Summon cancels the buff, and with Demonic Pact
  owned only a new Summon of the sacrificed demon does.
- **Druid**: one form per run. Feral shifts on its own, Cat with 2 or fewer
  enemies in melee and Bear with 4 or more; only Cat spends combo points.
  As in 1.x, a shift drops what the form built: Bear starts with no combo
  point and holds none, and Cat comes back with no Swipe toward Maul.
  Restoration kills with treants that hold enemies and blooms (heals over
  time that burst into Nature damage), with Thorns as support.

**The Shaman**, the MVP class. Lightning Bolt is the base attack, Earth
Shock the interrupt, and Stoneclaw Totem, a taunting decoy, the placeable.

- **Elemental**: Chain Lightning bounces through packs and Lightning
  Overload casts it again; Flame Shock marks targets for Lava Burst.
  Ultimate: a Chain Lightning through every enemy on the field.
- **Enhancement**: Windfury Weapon swings at the contact ring, and Maelstrom
  turns melee hits into free Lightning Bolts at a caster mid-cast, else
  an elite or a boss. Ultimate: Rage of the Farseer, Forever's own talent:
  every cooldown and swing timer of the tower, its totems and its pets runs
  50% faster for 20 s.
- **Restoration**: the totem family, not a healing or defense build. Fire
  totems and Fire Nova kill the waves, Earth and Air totems hold enemies in
  the fire, and Water totems are tempo: Mana Spring makes every cooldown run
  15% faster, Mana Tide gives short bursts of +100%. Ultimate: Call of the
  Elements, every owned totem at top rank for 20 s, then each one bursts in
  a Fire Nova.

Classes, cards, enemies, affixes, talents and achievements are **data**:
classes are built from shared effect, targeting and status primitives, and a
class that needs a new primitive adds it for every class.
[effects.md](effects.md) describes them.

**Release 1 content budget**, a starting point:

- About 13 authored cards per family (a starter, 6 Spell cards, 4 Talent
  cards, 2 tree-gated cards), plus 3 generated Rank cards per spell and 10
  neutral cards any class can draw (world buffs and consumables).
- Class tree: the root node plus 5 nodes per branch, 16 per class. The
  Keep: 4 nodes (about 12 planned).
- Enemies: the roles of section 4 (swarmer, runner, bruiser, shooter,
  caster, healer, sapper, splitter, summoner), filled by creature
  families. A family pair brings 10 regular enemies, 5 lesser bosses and
  2 end bosses, a light half and a heavy half of two families; the
  murlocs, the Scourge, the Defias, the gnolls and kobolds, the ogres
  and the demons make eleven pairs, and each creature family added
  widens the pairs a run draws from.
- Forty-nine achievements (section 6) and 22 skins: two outfits of its
  own per class and one per armour type (section 8).

Later, unplanned: a traditional tower defense mode on the same simulation.

## 8. Visuals

- Warcraft only.
- Cards and spells use the client's own icons (`Interface\Icons\...`) and
  enemies and summoned creatures its creature portraits, so the addon
  ships no art of its own.
  Content data references icons and any other client file by FileDataID,
  with the path as a comment: Forever's file index drops the names of
  files outside `Interface\`, so loading those by path is expected to
  fail there.
- **Tower skins** as 3D models in a `ModelScene`, one actor per model, set
  with `SetModelByCreatureDisplayID` (a display ID from the content data) or
  `SetModelByFileID`. On Classic Era 1.15.9 and Forever 1.60.1 both loads
  work, the scene clips its models to its rectangle and fades with its
  parent's alpha. A bare scene needs its own camera, framed from the
  actor's bounding box (`GetActiveBoundingBox`): a fixed camera crops a
  large model and blurs a world doodad. A `PlayerModel` (`SetDisplayInfo`,
  `SetUnit`) frames itself but ignores its parent's alpha, so a fading
  window would have to set `SetModelAlpha` itself, and on Forever again
  after every change of the parent's alpha, which resets the model to
  opaque. Display IDs come from CreatureDisplayInfo, checked against both
  builds (the Shaman totems 4587-4590 share their model file in both). 2D
  textures are the fallback.
- **The tower's hero** on Forever: the player's own character (its race
  and sex) on an actor of its own scene (`SetModelByUnit("player")`).
  A race that cannot play the chosen class there (Forever's
  `CharBaseInfo`, build 71542) shows as a race of the player's faction
  that can, passed as the call's seventh argument (`Content.heroRaces`,
  `Skin.heroRace`): an Undead Hunter or Shaman is an Orc, an Undead
  Druid a Tauren. The Warrior never changes; an unknown race or faction,
  or a client that refuses the argument, shows the player's own. The
  hero is undressed and dressed by the addon (`Undress`, `TryOn("item:<id>")`)
  in the played class's outfit. The board and the main menu (section 3) each
  have one of their own, loaded by the same steps (`UI/Hero.lua`). The outfit follows the class's best
  keystone won: a starting look of white vendor pieces of its armour
  type with a plain weapon, head and shoulders bare (once First Steps is
  earned, section 6, the shoulders are its armour type's starter piece:
  Bright Mantle, Rugged Spaulders, Glimmering Mail Pauldrons or Jouster's
  Pauldrons, until a dungeon, tier 1 or outfit piece replaces it); one
  piece of its
  dungeon set per keystone, in the order wrist, waist, feet, hands,
  legs, shoulder, chest, head; the prestige weapon (a dungeon drop or a
  class quest reward, of the same kind as the plain one) from keystone
  9; then each piece of Forever's own tier 1 set of the class that its
  Champion achievement unlocked (section 6), one a step from a win at
  keystone 10 to one at 15 in the order feet, hands, legs, shoulder,
  chest, head, over the dungeon set's piece of its slot. Forever's tier
  1 has six pieces, none for the wrists or the waist, which keep the
  dungeon set's; a class's role variants of it share one look. A win
  names on the end screen the piece it earned, a tier 1 piece under its
  Champion step. Only items the client holds records for can draw, after a
  load request: every piece's data is requested and waited for before
  the model is touched, and the hero shows only once no try-on was
  refused, the model and its geometry are ready, every slot reads back
  as the outfit dresses it (`GetItemTransmogInfo`: each worn slot holds
  an appearance; the head and shoulders while the outfit leaves them
  bare, and the shirt, back and tabard, hold none) or, on a client
  without that reader, every try-on answered Success, and the framing
  took. Until then the 2D square stands in; once a step fails, the
  class's creature display stands in, or the 2D square for the Druid out
  of form, which has none. The client can withhold the player's model
  for a while, around a loading screen for one: a refused load is asked
  again within the unit's wait, and a failed hero is loaded again 5 s of
  renders later, or at once when the player's model changes, behind the
  stand-in until it shows. Items' data is not asked for twice, so that
  failure lasts the world. `/kk state` names the hero's state and the
  step a failure stopped at, through the later tries too.
  A board hidden or the player's model changing (gear, a mount, a form)
  drops the hero to alpha 0 at once and dresses it again before it
  shows. The gates tell that a slot holds an item, not which one: a
  try-on that answers Success yet draws nothing on a client without the
  reader passes them, and so does a body back in the player's own gear
  that leaves every slot read as bare empty. A Druid form's display
  shows over the hero, while it loads too. Later outfits (the later
  tier sets) are rewards of later modes, one more slot-keyed table of
  item ids each; the second dungeon set is Endless's (next item).
- **Tower skins** on Forever: twenty-two outfits the hero can wear in
  place of the keystone's (`Content.outfits`). Each class has two of
  its own: its rank 13 honour set in the player's faction's version
  (Field Marshal's for the Alliance, Warlord's for the Horde, the
  Alliance one for a player of neither), and its second dungeon set in
  Forever's own copy, eight pieces, the same for both factions (Battlegear
  of Heroism, Soulforge Armor, Beastmaster Armor, Darkmantle Armor,
  Vestments of the Virtuous, The Five Thunders, Sorcerer's Regalia,
  Deathmist Raiment, Feralheart Raiment); each armour type has one any
  class of that type wears, a Scholomance set (Necropile Raiment,
  Cadaverous Garb, Bloodmail Regalia, Deathbone Guardian). An outfit
  dresses every armour slot from its pieces, bare where it has none,
  and the weapon stays the keystone's; the hero's gates are the same.
  Every piece has a valid server-sent record (build 71542) and an
  appearance row. The achievements unlock them (section 6): a class's
  honour set with its Adept, a win at keystone +5 with it; its second
  dungeon set with its Survivor, Endless wave 30 with it; a shared one
  with its armour type's Veteran, a win at +7 with any class of that
  type. Run setup shows the outfit under the class, with arrows
  over the keystone's and each unlocked outfit and a tooltip naming the
  achievement that unlocks each. The choice is
  saved per class (`settings.outfits`, by key); a locked or unknown one
  dresses the keystone's outfit and stays saved, and a new choice
  dresses the hero again at the next frame. A run that unlocks an
  outfit names it on the end screen, under its achievement.
- **Gestures**: the tower's model, hero or creature, plays its attack or
  cast animation (`SetAnimation`) when the tower fires anything but a
  buff, for the rarest ability among the shots of one frame, by the rank
  the impacts use ([classes.md](classes.md#impacts)), then the longest
  cooldown, then the latest; its cast visual is the rarest one's that has
  one. On Forever 1.60.1 a gesture plays once and then holds its last
  frame until animation 0, so the pacing comes first: a gesture is never
  restarted before it had its time, never left held, and follows the
  tower's rhythm where it can. Its time is 1 s at speed 1; when the
  tower's last two shots came closer, it plays faster, up to 1.5 times,
  with a tenth of the gap to spare; a shot that lands within it starts
  no gesture; and the model stands half a second after it, both scaled
  by the speed. The speed is the client's optional `animSpeed`
  argument: a client that raises on it gets the plain call, and no speed
  again. A pause of the run stands a gesture first and pauses the scene
  from the next frame, so a paused scene never holds one; the end screen
  and a draft let it finish and stand.
- **Cards carry their own text**: each card holds its face name, tooltip
  and icon FileDataID, and uses an icon Forever has. A spell id is
  only an optional reference for a tooltip link: many Forever ids are
  missing from Classic Era, and one id can name different spells across
  eras.
- **Readability**: icon first; a card name of at most 18 characters, three
  words only when it is the spell's own Forever name; one face line of
  about 40 characters led by a number or a sign (a Rank card's line, at
  most 42, may name a part first); one frame per card kind
  (Spell, Rank, Talent, Stat); a draft never shows two cards with the same
  icon. The name and icon of each ability the tower fires show above it for
  1 s, and the tower art changes with each form or Seal. Blizzard font
  objects above a size floor; no Unicode symbols (they render blank).
- **Enemy tokens**: an enemy of the roster is its creature's round
  portrait on a ring in its role's colour; an enemy whose look names no
  creature is a square. At the default window the portrait is at least
  16 or 20 units wide for a regular enemy (by role), 28 for a lesser
  boss and 44 for an end boss, and the ring 1.25 to 1.4 times that;
  lesser and end bosses wear the client's elite and winged dragon frames
  (docs/classes.md, Looks). A run's waves and bosses come from its seed,
  so the board tells them as they arrive, never before: a lesser or end
  boss is named in a line under the tower as it spawns, larger for an
  end boss, and a wave of alternatives is announced as it starts. A
  sapper that reaches the tower bursts in scarlet, and a splitter's adds
  appear over a disc in their colour.
- **The keep's creatures** (a Hunter's beasts and hawk, a Warlock's
  demons, a Druid's treants, a Shaman's spirit wolves) are tokens like the
  enemies, all in one silver ring that no enemy has. Each draws beside its
  place, so the enemy it bites and its fellows still show, moves only as it
  walks, and passes under the hero, never over. Totems, traps and the Arcane
  Orb stay coloured discs.
- **Health bars** over elites, lesser bosses and end bosses, and an end
  boss's health on a strip along the board's top edge. Regular enemies
  have none: a wave can hold hundreds.
- **States at a glance**: a stunned, rooted or slowed enemy looks it for
  as long as the state lasts, and a mine shows whether it waits or burns
  its fuse. Under those states, an enemy Wild Rage drives at the low mark
  is red and one Battle Shout rallied to three stacks or more is green. A
  short area flash alone is easy to miss.
- **Affixes in the window**: the setup panel and the starter draft name
  the level's affixes, and hovering the window's title lists the run's
  with each one's rule. Their icons follow the title on its bar where the
  window leaves the widest title its whole room, all of them or none: the
  icons never cut the wave count short. The tower's health bar shows
  Mortal Wound's icon and stack count while its stacks stand. Each is set
  when what it shows changes, never on a frame that changes nothing.
- **Language**: English only.

## 9. Integrity and leaderboard

The goal is to discourage cheating among friends. Full prevention is not
possible: SavedVariables and the addon code are both plain text, and a
modified addon can send any score.

- **Deterministic simulation**: the run's seed plus the recorded player
  inputs (cards picked, refreshes and banishes, ultimate timing…) fully
  determine a run. Pause/resume needs this anyway.
  - A replay starts from the header and, before each step, queues every
    logged input of the world's tick in log order; every entry is taken
    again. The inputs of one draft share its tick, at most 32 of them
    (the queue's size), the 32nd only a Skip.
  - A run resumed from a save continues its own log after its last entry,
    never from the first entry of its tick.
  - The Refresh and Banish uses come from the header's Keep ranks, so a
    replay checks each one it applies.
- **Checksum** over the saved state: a run whose saved data was edited by
  hand is flagged.
- **Replay verification** of friends' best scores, and of the player's own
  records: each one is re-simulated headless, in short slices spread over
  frames. It runs while the leaderboard is open (the two runs the guild
  waits for also with it closed), never in combat, and
  only on each friend's best scores. Each record is verified once; the
  verdict is cached.
- **Leaderboard menu** in the addon: the player's own records (highest
  keystone per class, best Endless ranked by keystone level then wave,
  recent runs) and friends' best scores, each marked verified or
  unverified. The guild's page lists the scores members sent, which the
    reader's copy does not verify.
  - The own records' keystone part, opened from the setup panel. Each
    class's best win is kept whole enough to play again (its
    header, how it ended, the world's hash at the end and its input log,
    under a checksum) with the last five runs that ended; a run the player
    abandons, or one that stopped on an error, is not kept. A row shows
    the class's best keystone and its state: Verified, Checking (with its
    percent), Not checked yet, Replay differs, Older rules (won under an
    earlier rules version), Unverified (a win the profile holds from before
    runs were kept) or No win yet. Rows rank the records under the current
    rules first, then those that cannot be verified, then classes with no
    win; within each, the higher keystone first. The verifier plays one
    record at a time, at most 50 ticks a frame and fewer once 2 ms have
    passed; its verdict is saved with the record, so a record plays again
    once. A kept best that is not a win is Replay differs without
    playing: a replay checks only that a run ends as recorded.
  - The Endless column: each class's best Endless run is kept whole the
    same way (the win and the Endless after it), ranked by keystone level
    then wave, and played again after the class's best win. Its cell
    shows the keystone and the wave it fell on (+3 w31) in its state's
    colour, and the row's tooltip names it with its state; a kept record
    that holds no Endless run is Replay differs. Rows of the same best
    keystone in the same group rank by their best Endless. The recent
    runs mark an Endless run's line. A replay also checks the wave
    recorded, which an Endless record ranks by.
  - The Friends page, a second tab beside the own records ("Mine"): the
    player's best win and best Endless over every class, then each
    friend's, in the same columns and ranks, up to thirteen rows and the
    count of the rest. The row's tooltip names the class of each run. A
    friend's runs play again after the player's own, by this copy and
    never by the friend's word: Verified is the only proof of a score. A
    record made to break the replay is Replay differs, and is no fault to
    report. The page says so while the option is off, and names what a
    friend needs while none has answered.
  - The Guild page, a third tab: the player's best win and best Endless
    over every class, then one row a member who shares, ranked by best
    keystone then best Endless, twelve to a page, with the player's own
    rank. Its columns are the member, the best keystone, the class of
    that win and the Endless run. It never says Verified: the reader's copy
    did not play these runs. A score under another rules version is listed
    last, in grey, and its tooltip names the version.
- **Reset**: the Options panel's Reset progress… (WoW Forever, never a
  slash command: `/kk reset` only puts the window back) erases, after a
  question in the window whose Reset everything button works three seconds
  after it shows, the run in progress, the Rush in progress and the fastest
  Rush times, the profile, the records (best wins,
  Endless bests and recent runs, so the leaderboard and its Endless column
  start empty), the furthest Endless waves, the
  achievements and the codex, and keeps the settings, the window, the
  version notice's memory and the scores friends and guild members sent. The brag must not
  announce a "new best" the guild knows was beaten: `db.resetBest` keeps, per class, the highest of
  the best keystone before the reset and the value from earlier resets, and
  the brag posts only a win above it. The leaderboard and the achievements
  never read it. A reset is local and unrecorded: no rank or stat carries
  over, so it adds no power and needs no check.
- **Rules versions**: records are ranked per rules version, like a Mythic+
  season. A new version starts only when a change alters outcomes; older
  records show as unverified until beaten.
  - The rules version is the simulation version (`SIM_VERSION`), with the
    class content's hash: a record plays again only under both as they
    were. A best that cannot be verified (other rules, or a replay that
    differs) gives way to a win at its keystone or above; a verified or
    unchecked one only to a higher keystone.
- **Audience**: the friends list plus Battle.net friends on the same game,
  and the player's guild, which gets one-message summaries only.
- **Friends' messaging**: addon whispers and Battle.net game data. Off by
  default and toggled in settings: "Share best scores with friends", in the Options
  panel and the game's settings, which Defaults turns off, as does saved
  data that does not load. A score is sent only on a new personal best or
  to a friend who asks, and friends' scores are requested only when the
  leaderboard opens.
  - Two messages (UI/Friends.lua) under a prefix of their own,
    `KeystoneKeepFr`, to one friend at a time: a request, and a part of a
    run's record. The answer to a request is the player's best win and
    best Endless run over every class, whole, so there is no score without
    the run that proves it. A best found to differ is not sent.
  - Only friends are written to, answered and read, and only while the
    option is on; a player who appears offline on Battle.net sends
    nothing. Each friend is asked once an opening and once a minute at
    most, sooner only when one who had not answered starts to take part,
    and answered at most once in ten seconds. The messages leave eight at
    once, then one a second, under the client's allowance of ten and one a
    second.
  - A record is taken only when it decodes, is of its kind and of a class
    this copy has, and is no longer than an honest run (8,000 characters,
    200,000 ticks). The scores of the last fifty friends heard are kept in
    the saved data; one who is no longer a friend is not shown.
  - Read from the client's code and not yet seen in game: how a whisper's
    sender writes a Forever surname and its ruleset realm (Api.nameKey
    takes each form as one), and Battle.net game data between rulesets.

  The brag (section 6) is a plain chat line, not part of this messaging,
  and has its own switch. The version notice (section 6) is a guild addon
  message that carries the version alone, on from install with its own
  switch; it is not part of this messaging either.
- **Guild scores** (UI/Guild.lua): on from install, for an update from
  0.1.3 too, with its own switch, "Share best scores with my guild", in
  the Options panel, the game's settings and, while off, a button on the
  Guild page. Defaults turns it on; saved data that does not load leaves it
  off. Off, nothing is sent, answered, kept from what arrives or shown.
  - Before sending, a copy plays its own best win and best Endless run
    again (the verifier above, also with the window closed, never in
    combat) and sends only what verified, with the values read from the
    record. A run under earlier rules that was never checked is not sent.
    Nobody plays a member's run.
  - One message under its own prefix, `KeystoneKeepGd`, on the guild
    channel only: a random number for the account, mixed with the guild's,
    and for each of the two runs its rules version, class, keystone (wave
    for Endless) and the record's hash. A second message, an ask, carries
    nothing.
  - A copy sends once a login, after a random 0 to 10 seconds, once after a
    new best and once on joining another guild. Opening the Guild page
    asks once, unless an ask was answered in the last five minutes, and at
    most once a minute. A copy answers after a random 0 to 3 seconds, at
    most once a minute. A player who appears offline on Battle.net neither
    asks nor sends.
  - Heard scores are saved by the game's number for the guild
    (`C_Club.GetGuildClubId`) and the sender: 200 members a guild, the last
    five guilds, dropped after 30 days without news. While the game gives
    no number, nothing is sent and what is heard is held in memory. One
    account has one save: two of its characters in one guild make one row,
    under the last heard, and a character in another guild has that guild's
    list.
  - A member the guild roster no longer lists is hidden, once the roster
    is seen to know the player's own name as the channel writes it.
  - Limit: the check catches a score edited by hand in the saved file. It
    does not catch a modified addon or a script, which can send any score.
    Friends' scores keep the stricter check, a replay by the reader.
  - Not yet seen in game: that a guild addon message arrives between two
    clients. If it does not, the page stays at the player's own row.
    `/kk state` tells what was sent and heard.
- **Open before it was seen in game**: releases up to 0.1.2 kept the
  friends' scores closed until a test between two clients. The owner then
  chose to open them without that test, so two real clients have not been
  seen to exchange scores yet.
  - What can fail is the delivery, and a friend's row is then missing: the
    player's own records, the brag and the version notice share no message
    with it. A player who appears offline is known only by the client's
    word for it: were it wrong, their copy would answer friends who also
    take part.
  - To see it work: two friends on the same rules version turn the option
    on, hold a win (+1 is enough) and open the leaderboard's Friends tab at
    the same time. It works when each reads the other's row Verified, since
    that verdict is one machine's replay ending on the hash the other
    machine recorded. `/kk state` tells what was sent and heard when a row
    is missing.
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
   Endless wave, the Endless enrage wave, point payouts and prices, the
   trees' power caps, every card's numbers. The values above are starting
   points for play and headless balance runs; the affix sizes of levels 6
   to 9 are read against the ladder's targets (section 5).
2. Release 1's content budget (section 7) is a starting point; each class
   branch is trimmed to 5 nodes.
3. To confirm in game: addon messages across factions and rulesets.
4. Enemy families beyond the murlocs, the Scourge, the Defias, the
   gnolls and kobolds, the ogres and the demons, and whether the boss
   pools depend on the keystone level. A run's seed draws the two families it mixes,
   one of the roster's family pairs
   ([enemies.md](enemies.md#how-a-run-is-drawn)); each family added
   brings new pairs.
5. To check in Forever's kit at launch: the ultimates taken from outside it
   (Bladestorm, Avenging Wrath, Mind Sear, and Retail's Wildfire Bomb,
   Killing Spree, Shadow Dance, Ultimate Penitence and Halo); spells whose
   place in the kit is unconfirmed (the Shaman's Rockbiter, Flametongue and
   Frostbrand Weapon, the Hunter's Aspect of the Beast, Aspect of the Viper,
   Aspect of the Falcon and Black Arrow, the Priest's Shadowfiend), which
   get cards if they exist; how Call Pet, Tame Beast and Frost Blast are
   learned.
