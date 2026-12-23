# Keystone Keep

A World of Warcraft addon: a Warcraft-themed, survivor-style tower defense
mini-game for downtime such as flights, waiting for a group or fishing. One
tower stands in the middle of the arena, enemies come from every edge, and
upgrades come from a card draft at the end of each wave.

## Status

Early development, not released yet.

Nine classes are built on one deterministic simulation: Warrior,
Paladin, Hunter, Rogue, Priest, Shaman, Mage, Warlock and Druid. Each
has its own kit, three families of cards to draft, a talent tree with
three ultimates and a placeable, and a tower whose Armor follows its
armour type and whose health sets how hard the class is. The setup screen picks the class (or
`/kk class <name>`). [docs/classes.md](docs/classes.md) lists the classes,
and `docs/classes/` describes each one.

Any win can go on into Endless from its end screen: the same run and
build against waves that keep growing until an enrage ends it. The win
waits there through a `/reload` or a logout.

The setup screen's Leaderboard lists the player's own best win and best
Endless run with each class and plays each again to verify it. Records
are not exchanged with friends yet: that waits for a test between two
clients in game.

The setup screen's Codex lists every card, enemy, boss and affix,
unseen until a run shows it, then picked, killed or beaten.

Its Achievements list forty-one goals reached once for good: wins at
keystone +5 and +10 to +15 with each class, at +7 with each armour type,
parts of the codex completed, and Endless waves reached (wave 30 with
each class, the enrage at wave 50, wave 30 at +10 or higher). On Forever
they unlock the hero's outfits, each class's second dungeon set among
them, and the pieces of its tier 1 set.

Target client: WoW Forever (1.60.x), the only client of the first release.
`KeystoneKeep.toc` lists interface 16001 only. The Classic Era (1.15.x)
compatibility code stays in the addon but is no longer tested or listed as
compatible; a Classic Era client shows the addon as out of date.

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

`tools/test.sh` runs the same suite in parallel shards.

The interpreter is named `lua5.1` on some systems. A newer
Lua (5.2 and later) is not a substitute: code that only runs there can break
in game.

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

In game: the round button on the minimap's edge, or `/kk`, toggles the
window; drag the button to move it around the minimap. `/kk new` starts
a run, `/kk reset` restores the window's size and position, `/kk perf`
prints the addon's frame cost, `/kk state` prints the window's state in
a few chat lines, for a screenshot when the window shows something
wrong.
Taking off on a flight path opens the window, once a flight; a run in
progress waits on its pause menu until Resume.
On WoW Forever, the gear left of the window's Pause button opens the
addon's options, where a checkbox mutes the chat post of a new personal
best, and a second one mutes the spell sounds (below); `/kk settings` opens
the same settings in the game's settings panel, and `/kk mute` and
`/kk unmute` do the same for the chat mute from chat. At the bottom of the
options, Reset progress… erases all your progress (unlocks, talents,
achievements, records, the codex and the run in progress) after a
confirmation whose Reset everything button works three seconds after it
shows. Your settings stay, and the chat post of a new best stays quiet until
a win beats your best from before the reset. `/kk reset` still only puts the
window back.

On WoW Forever, the tower's hero, or the creature shown in its place (a
Druid's form, or a hero that cannot load), also plays the cast visual of the
spell the tower fires (the game's own spell visual kit, once, for three seconds
at most; buffs, the base attack and abilities with no visual play none). A
second mute under the chat one, in the addon's options and in the game's
settings, leaves out every visual whose kit carries a sound.

### Typing test lines into the game

`tools/gamebridge.py` is a development aid for in-game checks on KDE Plasma
under Wayland. During a session the player starts, it types filtered chat
lines (`/run`, `/script`, `/dump`, `/kk`, `/reload`, `/console scriptErrors`)
into the running client through the desktop's RemoteDesktop portal and
captures the game window after each one. It needs Python 3 with
`python3-dbus` and `gi`, libX11, Spectacle, wl-clipboard and `luac-5.1`.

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

## Licence

MIT, see [LICENSE](LICENSE).
