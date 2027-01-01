# Store text

The text for a release page or an addon site. Its facts follow the README's
Playing section: a change there changes them here. The paragraphs are not
wrapped, because a GitHub release page keeps every line break.

## Summary

A survivor-style tower defense auto-battler for flights, group queues and fishing. The tower fights, you choose: pick a class, draft a card after each wave and hold the keep for 20 waves. Landing pauses the run.

## Description

**Keystone Keep is a tower defense auto-battler to play while you wait.** Your hero holds a tower in the middle of the arena, and enemies come from every edge. The tower fights on its own. Your part is the build: after each wave, pick one of three cards. That is a choice about every 20 seconds, and the run holds until you pick.

**What is in it**

- Runs of 20 waves of about 30 seconds, with a lesser boss on waves 5, 10 and 15 and an end boss on wave 20. The waves change from run to run.
- Nine classes, each with its own abilities, three families of cards and a talent tree.
- Keystone levels: a win unlocks the next, harder one for that class. Affixes start at +6.
- The Keep, a small set of permanent upgrades shared by all your classes.
- Rush: an unranked run of 10 fast waves, about 4 minutes, beside your ranked run. No points and no leaderboard: it times your run.
- Endless: take a winning build further, until the enrage at wave 50.
- A codex to fill, 49 achievements (eight easy ones for your first runs, which give your hero starter shoulders) and 22 outfits for your hero, who also stands on the main menu.
- A leaderboard of your own best runs, of your guild's, and of your friends' if you both choose to share them.

**Made for downtime**

- A win takes about ten minutes, or about two flights. Landing pauses the run, and it waits for your next flight, queue or quiet moment.
- The window opens when you take off on a flight path. The minimap button, `/kk` or a key you bind opens it any time.
- It turns half see-through while you walk, unless your mouse is over it.
- It hides and pauses in combat. By an option it stays up faint and lets your clicks through, or lets you play on while you fight. It also pauses when you land, get a group invite or a ready check, go AFK or die.
- A run in progress is saved: it comes back after a `/reload` or a logout.

**What it sends**

- A new personal best posts one line in guild chat. The options turn it off or move it to party or say; `/kk mute` turns it off too. Where the game refuses the post, as in a guild whose chat is linked to Discord, a Brag button on the victory screen sends it on your click.
- The addon tells your guild's copies of it which version you run: once per login, and in answer to an older copy. That is how you hear that a newer one is out. No chat window shows these messages, and the options turn them off.
- Only if you check "Share best scores with friends" in the options, which is off at first: opening the Leaderboard asks your friends in the game, from your friends list and Battle.net, for their best runs, and yours go to those who checked it too. No chat window shows these messages either.
- "Share best scores with my guild" is on at first, also after an update; the options turn it off, and the options or the Guild tab turn it back on. While on, your guild's copies of the addon get your best keystone and class and your best Endless run (keystone, class, wave), each with the rules version and a fingerprint of the run, plus a random number that tells your characters' rows apart from other players'. No chat window shows these messages. Members' copies do not play your runs again, so a modified addon can claim any score.

**Requirements**: WoW Forever (1.60.x). No other addon is needed.

Free and open source under the MIT licence. Source code and bug reports: https://github.com/simonfou/Keystone-Keep
