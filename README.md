# Keystone Keep

A World of Warcraft addon: a Warcraft-themed, survivor-style tower defense
auto-battler for downtime such as flights, waiting for a group or fishing. One
tower stands in the middle of the arena, enemies come from every edge, and
upgrades come from a card draft at the end of each wave. The tower fights on
its own; your decisions are the build. That is a choice about every 20
seconds, and the run holds until you pick. A win takes about ten minutes, or
about two flights; landing pauses the run, and it waits for your next flight,
queue or quiet moment.

## Status

It runs on WoW Forever (1.60.x), the only
client of the first release: `KeystoneKeep.toc` lists interface 16001 only,
and a Classic Era client shows the addon as out of date.

## Install

1. Download `KeystoneKeep.zip` from the latest release on the
   [releases page](https://github.com/simonfou/Keystone-Keep/releases/latest)
   and unpack it. Do not use the green Code button's Download ZIP: it is a
   development copy.
2. Copy the `KeystoneKeep` folder inside it into the client's addons folder:
   `World of Warcraft/_forever_/Interface/AddOns/`.
   The result is `.../AddOns/KeystoneKeep/KeystoneKeep.toc`.
3. Start the game and enable Keystone Keep in the AddOns list at character
   selection.

To update, replace the folder with the new one.

## Playing

Open the window with the round button on the minimap's edge, which can be
dragged around it, or with `/kk` (`/keystonekeep` works too). A key can do the
same: bind one in the Keystone Keep section of the game's key bindings. Taking
off on a flight path opens the window as well, once a flight; a run in progress
waits on its pause menu until Resume. The run also pauses in combat (unless
you choose Play on in the options), when the window is hidden, and on landing,
a loading screen, a group invite, a ready check, going AFK and death. While you walk, the window turns half see-through
unless the mouse is over it, and the run plays on.

- **A run** is 20 waves of about 30 seconds. After each wave you pick one of
  three cards or Skip. Waves 5, 10 and 15 open on a lesser boss and wave 20
  on an end boss. The run you leave is saved and picks up where it stopped,
  also after a `/reload` or a logout.
- **Nine classes**: Warrior, Paladin, Hunter, Rogue, Priest, Shaman, Mage,
  Warlock and Druid. Each has its own kit, three families of cards to draft, a
  talent tree with three ultimates and a placeable, and a tower whose Armor
  follows its armour type. Pick the class on the setup screen or with
  `/kk class <name>`. [docs/classes.md](docs/classes.md) lists them.
- **Keystone levels** are the difficulty. A win unlocks the next level of the
  class, and any unlocked level can be replayed. Each level up to +5 adds
  about 8% enemy health and damage, and each level above it about 2.5%; +1
  and +2 play 10% weaker enemies, as the way in.
  From +6 affixes name what makes a level harder: Fortified (+6), Mortal
  Wound and Battle Shout (+7), Tyrannical (+8) and Wild Rage (+9).
- **Talents and The Keep**: runs pay points at waves 5, 10 and 15 and at the
  win. They buy a class's talent tree and The Keep, the account-wide tree
  that works for every class: Fortitude (2% health a rank) and Stoneskin
  (2% less damage a rank), 5 ranks each, and Refresh and Banish, 3 ranks
  each. Refresh deals a new draft; Banish removes an offered card from the
  run. Each rank gives one use a run. The power stays small: the game stays
  hard.
- **Rush**: an unranked run of 10 waves, 15 seconds apart, about 4 minutes.
  Press Rush on the setup screen or on a ranked run's pause menu and pick one
  of the class's three ultimates; the placeable is yours from the start, and
  your talents and The Keep do not count. It pays no points, unlocks no level,
  posts nothing and enters no leaderboard; the codex counts it, and with it
  the codex and Start achievements. Its end screen
  shows your time and the class's fastest Rush. It is saved apart, so your
  ranked run waits unchanged.
- **Endless**: any win can go on into Endless from its end screen, with the
  same run and build, against waves that keep growing until an enrage at
  wave 50 ends it. Endless pays no points. A won run waits on its victory
  screen, with Endless on offer, through a `/reload` or a logout.
- **Leaderboard**: your own best win and best Endless run with each class,
  each replayed to verify it. The Friends tab shows your friends' best runs
  the same way, once you check **Share best scores with friends** in Options
  (off at install). A friend, from your friends list or Battle.net, shows
  after you were in the game at the same time, both with the option checked
  and a version after 0.1.2.
  The Guild tab ranks the guild members who share: best keystone, class, best
  Endless run and your own rank. **Share best scores with my guild** is on at
  install, also after an update; turn it off in Options. Your copy plays your
  two best runs again before it sends their score; members' copies do not
  play them again, so a modified addon can send any score.
- **Codex**: every card, enemy, boss and affix, unseen until a run shows it,
  then picked, killed or beaten. Hover one to see how it fights or what its
  ranks do, and your kills, runs and wins with it.
- **Achievements**: forty-nine goals reached once for good: eight easy ones
  for your first runs, none before your third run ends, seven of which
  give your hero starter shoulders together; wins at keystone
  +5 and +10 to +15 with each class, at +7 with each armour type, parts of
  the codex completed, and Endless waves reached. They unlock the hero's
  outfits (22), each class's second dungeon set among them, and the pieces of
  its tier 1 set.
- **Your hero on the main menu**: it stands under the class, dressed as in a
  run, and follows the class and outfit arrows.
- **Impacts**: each hit of the tower's abilities shows on the enemy it lands
  on, as a short flat animation of the game's own spell art: a beam of light
  under Moonfire, a slash and blood under a blade, a burst over its area where
  a Hunter's trap goes off. At most six show at once, the rarest ability's
  first; they make no sound.
- **Projectiles**: each ranged attack flies from the tower to its target,
  drawn flat from the game's own spell art: the spell's missile where the
  game has one (an arrow, a fireball, a frostbolt, a shuriken, a hammer),
  else a small bolt of its school.
- **Options** (the gear left of Pause, or `/kk settings`): mutes the chat post
  of a new personal best (`/kk mute` and `/kk unmute` do the same; where the
  game refuses the post, as in a guild whose chat is linked to Discord, a
  **Brag** button on the end screen sends it), and the
  spell sounds, with the hero's cast visuals that carry one. **In combat**
  chooses what a fight does: **Hide** (at install) hides the window and pauses
  the run; **Fade** keeps it up, faint and with clicks passing through, the run
  paused and `/kk` closing it; **Play on** lets the run go on, the window faint
  until your mouse is over it and taking your clicks. Reset progress… erases
  all your progress after a confirmation and keeps your settings.

Other commands: `/kk new` starts a run, `/kk reset` restores the window's
size and position, `/kk perf` prints the addon's frame cost, `/kk state`
prints the window's state in a few chat lines, for a screenshot when the
window shows something wrong.

The design brief is in [docs/design.md](docs/design.md).

## Layout

- `KeystoneKeep/` is the addon folder that goes into `Interface/AddOns/`.
  - `Core/`, `Compat/`: the addon shell, and the only code that touches
    the game's globals, events and CVars; the UI creates and drives its
    own frames.
  - `Sim/`, `Content/`: the simulation, pure Lua 5.1 with no game API.
  - `Locales/`, `UI/`: strings and presentation.
- `tests/`: headless tests for the simulation, every class and the UI
  (on a mock client).
- `tools/`: development scripts.

## Tests

The simulation runs outside the game with a stock Lua 5.1 interpreter (the
language version the game client embeds):

    lua-5.1 tests/run.lua

The release tests also build the zip, with `git` and `unzip`.

`tools/test.sh` runs the same suite in parallel shards, then the tests of
`tools/gamebridge.py`, which need Python 3. Ctrl-C stops them all.

The tests start `lua-5.1` and `luac-5.1`. Where they have other names,
`KK_LUA` and `KK_LUAC` give them. On Debian and Ubuntu, whose package is
`lua5.1`:

    KK_LUA=lua5.1 KK_LUAC=luac5.1 tools/test.sh

A newer Lua (5.2 and later) is not a substitute: code that only runs there
can break in game.

Each push runs the suite on GitHub (`.github/workflows/tests.yml`).

## Development

`tools/link.sh` links `KeystoneKeep/` into a client's AddOns folder, so that
a `/reload` in game picks up edits:

    KK_WOW_DIR=/path/to/World\ of\ Warcraft tools/link.sh            # Classic Era (development only, untested)
    KK_WOW_DIR=/path/to/World\ of\ Warcraft tools/link.sh _forever_  # Forever

The install root can also be written once to `tools/local.conf` as
`KK_WOW_DIR=<path>`; git ignores that file. The script refuses to replace a
real folder. If the client does not follow the link, copy the folder instead
before each `/reload`.

Steam installed as a Flatpak runs the game in a sandbox with its own home
directory, so a link to a folder in the real home directory leads nowhere.
Grant the addon folder once, read-only, from the repository root, then quit
and restart Steam:

    flatpak override --user --filesystem="$PWD/KeystoneKeep:ro" com.valvesoftware.Steam

Lua errors show in game after `/console scriptErrors 1`.

A checkout, linked or copied, is a development copy: it also takes the test
commands `/kk grant <n>` (talent points), `/kk unlock <n>` (keystone levels)
and `/kk invincible`. A released copy, built by `tools/package.sh`
([Releasing](#releasing)), has none of them and does not list them:
`git archive` stamps the commit's hash into `Core/Namespace.lua`. GitHub's
Download ZIP is stamped the same way. Zipping a checkout's folder would ship
the commands.

`/kk invincible` is for testing the chat line of a new best
(docs/design.md, section 6). The tower takes no damage for the rest of the
ranked run in progress, or for a new run of the class and level chosen when
there is none. Its win posts the line a real one would, to the real guild,
party or say chat chosen, when its keystone is above the class's best; the
command says which, or why nothing will be posted. The run keeps nothing: no
points, best, record, achievement or codex entry, so the same class can be
used again for the next channel.

### Typing test lines into the game

`tools/gamebridge.py` is a development aid for in-game checks on KDE Plasma
under Wayland. During a session the player starts, it types filtered chat
lines (`/run`, `/script`, `/dump`, `/kk`, `/reload`, `/console scriptErrors`)
into the running client through the desktop's RemoteDesktop portal and
captures the game window after each one. It needs Python 3 with
`python3-dbus` and `gi`, libX11, Spectacle, wl-clipboard and `luac-5.1`
(or the name in `KK_LUAC`).

    tools/gamebridge.py start        # KDE asks to Allow keyboard control
    tools/gamebridge.py send '/run print("hello")'
    tools/gamebridge.py stop

Only Return, Control and v are ever pressed, and never a pointer. Any other
key, or a pointer move or button over the game window, from the player, or the game losing the
keyboard, ends the session at once; so do 2 idle minutes and 10 minutes in
all. `GAMEBRIDGE_OUT` sets where captures and the transcript go (by default
beside the session's socket, outside the working copy),
`GAMEBRIDGE_STATE` where the session keeps its socket. The line filter is
tested headless: `python3 -m unittest tests/gamebridge_test.py`.

The filter refuses the protected calls seen in test lines, such as
`CopyToClipboard`, but cannot list them all. Any other protected call from a
typed line shows a "blocked from an action only available to the Blizzard UI"
popup; click Ignore (Disable reloads the interface).

## Releasing

A version is a plain `a.b.c`, and one release carries the same one in three
places: the `## Version` line of `KeystoneKeep.toc`, the first heading of
`CHANGELOG.md`, and the tag, which puts a `v` before it.

- **Nothing else in the TOC's version.** The guild's version notice compares
  the leading `a.b.c` only: `0.1.0-beta.1` reads the same as `0.1.0`, and
  `v0.1.0` or `1.0` turns the notice off.
- **Every build handed out gets a new version**, a hotfix included. A run
  stopped by an error stays stopped until the version changes.
- **The version changes only in the commit that is released.** A copy with a
  higher one tells the guild that an update is out. Until then, new changelog
  entries go under a `## Unreleased` heading above the last version.

To release:

1. Set the TOC's version, name the changelog's first heading after it, and
   commit.
2. Tag that commit: `git tag v0.1.0`.
3. Build the zip: `tools/package.sh v0.1.0`. It writes
   `dist/KeystoneKeep.zip`, the addon folder alone, from the tagged commit
   and not from the working tree. It refuses a tag that the TOC or the
   changelog contradicts. It needs `unzip`.
4. Publish: push `main` and the tag, create the GitHub release from the zip
   and the store text, and upload the same zip to the addon's CurseForge
   project (id in the TOC's `X-Curse-Project-ID`) with its API token. The
   upload starts CurseForge's review of the file, and its answer names the
   file's id.

[docs/store.md](docs/store.md) holds the text for a release page or an addon
site.

## Licence

MIT, see [LICENSE](LICENSE).
