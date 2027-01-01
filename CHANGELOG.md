# Changelog

Versions follow the `## Version` line of `KeystoneKeep/KeystoneKeep.toc`, and
each release's tag is its version after a `v`. The save format, the simulation
rules and the content are versioned separately inside the addon.

## 0.1.4: a Guild tab, easy first achievements and a hero on the menu

### Added

- A Guild tab on the Leaderboard: the guild members who share, ranked by best
  keystone, with class, best Endless run and your own rank, twelve to a page.
  Scores heard are saved, so the tab is filled with nobody online.
- **Share best scores with my guild**, in Options and the game's settings. It
  is **on** at first, also after this update: your guild's copies get your
  best win and best Endless run's score. Turn it off to send, keep and see
  nothing. Friends' sharing is unchanged.
- Before it sends, your copy plays your two best runs again, a little each
  frame and never in combat, so a score edited by hand is not sent. Members'
  copies do not play them again: a modified addon can claim any score.
- Eight easy achievements on a new Start tab: finish 3 runs, win one, kill 12
  bosses and 5,000 enemies, complete 75 codex entries, spend 10 points in The
  Keep and finish a run with 3 classes. None is earned before your third run
  ends. Earning all seven gives your hero starter shoulders.
- Your hero stands on the main menu, between the class and the outfit,
  dressed as in a run. It follows the class and outfit arrows. A window you
  never resized opens a little taller on a small screen to make room for it.

### Changed

- 33 cards are worded more plainly, such as Clearcasting: "10% chance a
  spell has no cooldown". Many gain a second line that says when they act.
  Cards that add up when picked again now start with a plus sign. Numbers and
  effects are unchanged.

### Fixed

- A new best the game refuses to post by itself (Say outdoors, or a guild
  whose chat is linked to Discord) now gets a **Brag** button on the victory
  screen: one click posts it. A refusal on one channel no longer stops posts
  to the others, and another addon being blocked no longer counts as one.
- Your hero no longer turns into the class's stand-in creature (a water
  elemental for a Mage) for the rest of a run when the game is not ready to
  give your character's model, such as after a portal. Your hero comes back
  once the model is ready.

## 0.1.3: friends' best scores, Rush and Codex stats

### Added

- Codex stats: hover a killed enemy or boss to see its health, Armor, hits,
  abilities and time to the tower at your keystone, and a card to see its
  numbers at every rank. The Codex now counts your kills, and your runs and
  wins with each card and affix. Kills and runs from before this version
  were not counted, so those counts say since which day they count.
- Rush: an unranked run of 10 waves, 15 seconds apart, about 4 minutes. Press
  Rush on the setup screen or on a ranked run's pause menu and pick one of the
  class's three ultimates. You have the placeable from the start, the first
  card of the fourth draft is Rare or better, and talents and The Keep do not
  count. It pays no points, posts nothing and enters no leaderboard. Its end
  screen shows your time and the class's fastest Rush. A paused ranked run
  stays as it is.
- A rank up card says what grows, from what to what, in place of "+1 rank",
  and how much of your damage the spell did over the last 3 waves. Its
  tooltip gives the change in damage and the other spells it raises. The
  draft's cards are wider, so that line is shown whole. The spell's note
  gives its numbers at the new rank too.
- A card for a slot you already filled says what it replaces and the rank
  you keep, with its numbers, its note's too, at that rank.
- Friends' best scores: the Leaderboard has a Friends tab with each friend's
  best win and best Endless run, which your copy plays again to verify. It is
  off until you check "Share best scores with friends" in Options. A friend,
  from your friends list or Battle.net, shows once you both have this
  version, both have the option checked and are in the game at the same time.
  If a friend stays missing, `/kk state` says what was sent and heard.
- The options show the addon's version under their title.

### Changed

- The counters under your hero (combo points, charges, shards, orbs) are now
  large icons with their number, side by side just below its boots, with a
  gold edge when full. They replace the rows of small squares. The Warrior's
  Rage bar is larger too. Hovering them opens the same tooltip as the hero.
- The borders in the Codex are thin edges, and their colour no longer fills
  the corners around an enemy's or boss's round portrait.
- The store text, the README and the addon list now call Keystone Keep a
  tower defense auto-battler and say how it plays: the tower fights on its
  own, you make a choice about every 20 seconds and the run holds until you
  pick. A win takes about ten minutes, or about two flights, and landing
  pauses the run. The game itself does not change.
- Light's Vigil has no rank ups: a rank raised nothing it does. Records set
  with earlier rules now read as such on the Paladin, and a Paladin run saved
  by an earlier version cannot be continued.

## 0.1.2: pets that fight, an easier +1 and the placeable's icon

### Changed

- The Hunter's pets go out to fight: the wolf, the drafted beasts and the
  hawks head for enemies as soon as they appear, instead of waiting beside
  the hero, and stay on one until it dies. The wolf's bite now holds its
  enemy on the wolf. A hawk flies three times faster and its dive reaches
  across the arena. Pets and hawks hit a little over half as hard. At
  keystone +1 a run that opens with Explosive Trap is about as hard to win as
  before; one that opens with Summon Hawk or Aimed Shot is won less often.
  Bestial Swiftness makes the beast 50% faster and doubles its damage, instead
  of 30% faster with more range.
- Keystone +1 and +2 are easier: enemies there have 10% less health, damage
  and cast power, and so do Endless runs that follow a win at those levels.
  Levels +3 and up are unchanged.
- The simulation rules change with it: a run in progress cannot be resumed
  after the update, and the best wins recorded before it read "Older rules"
  until you win them again. Talent points, unlocked levels and achievements
  stay.
- The Priest's Void Tendrils and the Mage's Ring of Frost show their own
  spells' icons, in the talent tree and during a run, instead of a gear and a
  shadow doll.

### Added

- The placeable has its own icon in the board's bottom right corner, for every
  class: in colour with a gold edge when ready, grey with a shrinking dark part
  and the seconds while it waits.
- A right click on the board places the placeable, as a left click does.
- Play on, a choice that lets a run go on during combat: the window is faint
  until your mouse is over it, then takes your clicks. The combat checkbox is
  now "In combat", with Hide (the default), Fade and Play on; a box you had
  ticked reads as Fade.

### Fixed

- A shot or spell that deals no damage as it lands flies to its target like
  every other: Serpent Sting's and Concussive Shot's arrows, a curse, a
  silence. A trap no longer sends a stray bolt at a burning enemy.
- The creatures that fight for you move smoothly: one that crosses the hero
  passes behind in a straight line instead of whipping around, and a hawk no
  longer hops as it leaves the hero. A hawk or treant alone stays close to the
  enemy it bites.

## 0.1.1: window fade, pet portraits and a key binding

### Added

- The window turns half see-through while you walk with the mouse elsewhere,
  and the run plays on. It stays opaque on a flight and under the mouse.
- An option, off by default, keeps the window up in combat instead of hiding
  it: faint, with your clicks passing through to the game. The run still
  pauses, and `/kk` closes the window.
- A key binding that opens and closes the window: bind a key in the Keystone
  Keep section of the game's key bindings.

### Changed

- The creatures that fight for you show their portraits on the board, in a
  silver ring, instead of a plain disc: the Hunter's wolf, boar, gorilla,
  wind serpent, core hound and hawks, the Warlock's demons, the Druid's
  treants and the Shaman's spirit wolves. Each stands beside the enemy it
  bites rather than on top of it.

### Fixed

- The minimap button no longer comes back stuck to the cursor when the
  minimap hides while you drag it: it stays where you had it, and keeps that
  spot after a `/reload`.
- An area spell's impact shows only on the enemies the spell hit, no longer
  on an enemy a pet bites, or a pet an enemy strikes, just after it.
- A window hidden while you drag or resize it, as combat does, no longer
  comes back stuck to the cursor: it stays where you had it, and keeps that
  place and size after a `/reload`.
- A damaged entry in the saved progress or records costs that entry alone, no
  longer every class's progress or every best win. A damaged unlocked level
  comes back from the class's best win, and what is dropped stays in the saved
  file until you reset your progress.
- When several abilities fire at once, the hero shows the rarest one's gesture
  and cast visual: a finishing move such as Eviscerate, a triggered ability or
  an ultimate no longer loses to a more common spell.
- At a low frame rate, a burning enemy no longer shows the impact of an area
  spell that did not hit it, and none of that spell's missiles flies at it.

## 0.1.0: first release

The first release, for WoW Forever (1.60.x, interface 16001) only. The
Classic Era compatibility code stays in the addon but is not tested and not
listed in the TOC.

### Added

- The game: one tower in the middle of the arena, enemies from every edge,
  and a card draft after each wave. A run is 20 waves of about 30 seconds,
  with a lesser boss on waves 5, 10 and 15 and an end boss on wave 20. The
  waves, the end boss and one of four run threats (swarms, casters,
  sappers, brutes) are drawn from the run's seed, so no two runs bring the
  same waves.
- Nine classes: Warrior, Paladin, Hunter, Rogue, Priest, Shaman, Mage,
  Warlock and Druid. Each has its own kit, three families of cards, a talent
  tree with three ultimates, a placeable, and an Armor that follows its
  armour type.
- Cards and the draft: a starter draft, then one of three cards or Skip
  after each wave. Spell, Rank, Talent and Stat cards, weighted by rarity
  and owned families. After a cleared wave, the board stays in view for
  0.6 s before the draft opens, so the last deaths show.
- Keystone levels: a win unlocks the next level of the class, and any
  unlocked level can be replayed. Each level up to +5 adds about 8% enemy
  health and damage, and each level above it about 2.5%, compounding.
  Affixes from +6: Fortified (+3% regular enemy health and damage), Mortal
  Wound and Battle Shout (+7), Tyrannical (+6% elite and boss health and
  damage, +8) and Wild Rage (+9).
- Talents and The Keep: points paid at waves 5, 10 and 15 and at the win.
  The Keep, shared by every class, has Fortitude (+2% health a rank) and
  Stoneskin (2% less damage a rank) over 5 ranks each, and Refresh and
  Banish over 3 ranks each, one use a run a rank. Refresh deals a new
  draft; Banish removes an offered card for the rest of the run.
- Endless: any win can go on from its end screen against waves that keep
  growing, with a boss every 10 waves, until the enrage at wave 50. It pays
  no points.
- Leaderboard of the player's own best win and best Endless run with each
  class, each replayed to verify it. Records are not exchanged with friends.
- Codex of every card, enemy, boss and affix, and 41 achievements, which
  unlock the hero's 22 outfits, each class's second dungeon set and the
  pieces of its tier 1 set.
- The tower's hero, or a creature in its place, with the cast visual of the
  spell it fires, and a mute for visuals that carry a sound.
- Each strike of the tower shows on the enemy it hits as a short, silent
  animation of the spell's own kind: a beam of light for Moonfire, slashes
  and blood for blades, a column of fire where an Explosive Trap or a
  Flamestrike lands. Six show at once, the rarest ability's first. The
  ground Flamestrike leaves burning is cracked and glows until it goes out.
- The tower's ranged attacks fly to the enemy they hit: arrows, fireballs,
  frostbolts, shurikens and hammers for the spells that have a missile in
  the game, a small bolt of its school for any other.
- Options (the gear beside Pause, or `/kk settings`): a mute for the chat post
  of a new personal best, a mute for spell sounds, and Reset progress…,
  which erases all progress after a confirmation.
- A window that is movable and resizable, never takes keyboard focus, and
  pauses and hides in combat. Taking off on a flight opens it, once a flight.
  A run in progress is saved at logout and restored paused at login; a won
  run comes back to its victory screen, with Endless still on offer.
- A run in progress stops on its pause menu, until Resume, on landing, a
  loading screen, a group invite, a ready check, going AFK and death.
- The minimap button and the commands `/kk`, `/kk new`, `/kk reset`,
  `/kk perf`, `/kk state`, `/kk class <name>`, `/kk settings`, `/kk mute` and
  `/kk unmute`.
- A version notice that tells the player once a session when a guild
  member's copy of the addon is newer.
- MIT licence.
