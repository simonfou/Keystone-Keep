# Rogue

The Rogue's class content (`Content/Rogue.lua`, strings in
`Locales/enUS_Rogue.lua`, tests in `tests/classes/rogue.lua`): a leather
tower that builds combo points with fast melee strikes, spends them on
finishers, coats its blades in poison and opens every wave from Stealth.

## Kit

- Unit 60: one rank-1 Sinister Strike. Tower 1000 health, Armor 30, 10%
  dodge, three spell slots and four one-card slots. Ids from block 4.
- Sinister Strike, the base attack, is the kit card 1752: a 100% melee
  strike every 0.8 s at the nearest enemy within 20, +1 combo point. With
  no enemy in reach the strike is a 60% Throw at range 60 that takes the
  weakest enemy standing at range first. The Throw gives no point, rolls
  no poison and spends no Stealth. The kit card also owns Eviscerate, so
  its Rank cards raise the strike, the Throw and Eviscerate together, and
  Killing Spree ranks with it. The kit card has no family: its Rank cards
  weigh the same for every build.
- Combo points: the counter 4501, 0 to 5, kept through kills and waves.
  Builders (Sinister Strike, Mutilate, Fan of Knives, Gouge, Backstab,
  Hemorrhage) carry the class-local builder tag; openers give their own
  points; Shuriken Toss gives one per enemy hit, and Precision one per
  Throw.
- Finishers spend every point (`spendAll`) at 5. The slot's finisher
  comes first in a tick (priority 9); Eviscerate is the free fallback
  (priority 12): 600% at 5 points at the healthiest enemy in reach, and
  100% more per point above the cost, which only Flawless Execution
  opens. A melee finisher with no enemy in reach keeps the points.
- Stealth is a kit property: a tower trigger gives the Stealth buff at
  every wave start (one charge, 30 s). The next melee strike spends it; a
  builder that spends it is a sure crit. With an opener in the Opener
  slot, the opener takes that strike (openers come first in a tick and
  need Stealth); with the slot empty, the first Sinister Strike crits.
  Vanish, Cutthroat and Endless Dance give Stealth back.
- Kick is the interrupt: every 12 s, the casting enemy within 60 whose
  cast ends soonest takes 25%, its cast is stopped, and it cannot start
  another for 5 s. It does not use the strike's turn.
- Distract is the placeable, opened by the root node 16: a decoy for 6 s,
  every 40 s, at a clicked point within 60. Every 10 ticks it holds every
  enemy within 24 in place and disarms it (a slow and an attack slow of
  100%, halved on a boss by the shared rule) and marks every one but a
  boss as behind, for Backstab.
- The slots, one card each; a new card of a slot replaces the one there,
  which the draft can offer again:

  | Slot | Element | Cards |
  | --- | --- | --- |
  | Finisher | Earth | Slice and Dice, Rupture, Envenom, Between the Eyes, Expose Armor, Kidney Shot |
  | Main-hand poison | Fire | Deadly Poison, Instant Poison, Occult Poison |
  | Off-hand poison | Air | Crippling Poison, Mind-numbing Poison |
  | Opener | Water | Garrote, Cheap Shot, Ambush, Sap |

  Every slot starts empty but the one the starter fills. The poison and
  opener cards belong to their family for draft weighting, and every
  family may draft them.
- Poisons: each slotted poison is a hit trigger on melee hits (the
  strikes, both Mutilate hits, Fan of Knives, the openers, Riposte aside)
  with its own chance, read through the class-local poison tag, which
  Improved Poisons, Envenom and Venom raise. The proc is a passive row
  aimed at the enemy hit.
- Statuses that can stand together on one enemy: Deadly Poison or Occult
  Poison, Crippled or Mind-numbed, Garrote or Rupture, Hemorrhage and
  Expose Armor, five of the six entries.

## Families

| Family | Starter | Ultimate (node) |
| --- | --- | --- |
| Assassination | Deadly Poison | Venom: 5 doses of Deadly Poison on every enemy, then 20 s of +50% poison damage and a poison on every melee hit (1) |
| Combat | Blade Flurry | Killing Spree: 25 strikes over 5 s, each 150% of Sinister Strike at a new enemy at any range (6) |
| Subtlety | Ambush | Shadow Dance: for 15 s, an Ambush strike beside each Sinister Strike (11) |

- Assassination: Deadly Poison (40% per hit, one dose of 20% Nature a
  second, up to 5, 12 s, each dose refreshing it), Instant Poison (30%
  per hit, 100% Nature), Crippling Poison (30% per hit, a 50% slow for
  12 s and 10% more damage taken), Mind-numbing Poison (20% per hit,
  casts 40% slower), Mutilate (two 100% hits, +20% on a poisoned enemy,
  +2 points, every 6 s), Fan of Knives (80% to the 16 nearest within 48
  every 4 s, once one stands there, +1 point), Envenom (finisher: 300%
  Nature at the most-dosed enemy within 60, 25% more per dose, the doses
  spent; then poisons proc 22.5% more for 6 s), Garrote (opener: a caster
  mid-cast first, else the healthiest within 60; a 3 s silence, a bleed
  of 40% a second for 18 s, +1 point); talents Vile Poisons (+20% poison
  damage), Improved Poisons (+10% poison chance), Seal Fate (+1 point on
  a builder crit), Cold Blood (the next finisher a sure crit, every
  15 s).
- Combat: Blade Flurry (on its own once two enemies stand within 20:
  15 s of 20% faster strikes that each hit one more enemy, every 30 s),
  Slice and Dice (finisher while its buff is down or ends within 3 s:
  30% faster strikes for 21 s), Riposte (+10% dodge; a dodged melee hit
  answers with 150% and a 4 s disarm, at most every 2 s), Between the
  Eyes (finisher: 810% at a caster mid-cast first, else the farthest
  enemy within 60, and a 5 s stun), Expose Armor (finisher: the
  healthiest elite or boss in reach not exposed yet ignores all of its
  Armor for 30 s), Cheap Shot (opener: a 4 s stun on a caster mid-cast
  or the healthiest enemy a stun would hold, +2 points), Gouge (25% and a
  4 s stun that any hit breaks, a caster mid-cast in reach first, +1
  point, every 10 s); talents Aggression (+6% Sinister Strike and
  Eviscerate), Hack and Slash (5% of Sinister Strikes strike twice),
  Deflection (+5% dodge), Weapon Expertise (+1 Blade Flurry target),
  Improved Kick (Kick every 10 s, a 7 s lockout), Precision (+25% Throw
  damage, +1 point per Throw).
- Subtlety: Ambush (opener: 350% with +30% crit chance at the healthiest
  enemy within 60, +1 point), Backstab (150%, doubled on a held or
  distracted enemy, which it takes first, +1 point, every 5 s),
  Hemorrhage (110%; its target takes 15% more from melee hits for 15 s,
  the healthiest in reach without it first, +1 point, every 6 s),
  Shuriken Toss (80% to the 5 nearest within 60, +1 point per enemy hit,
  every 6 s), Vanish (Stealth again while it is down, every 20 s),
  Rupture (finisher: a bleed of 40% a second for 16 s on the healthiest
  in reach without one), Sap (opener: a 25 s stun that any hit breaks,
  one enemy at a time, the healthiest unpoisoned enemy within 60 that a
  stun would hold; it keeps Stealth); talents Premeditation (+2 points
  per opener), Improved Ambush (+15% Ambush crit chance), Cutthroat (15%
  of Backstabs give Stealth), Quietus (+15% melee damage on enemies at
  20% health or less, three picks), Serrated Blades (30% of Armor
  ignored by melee hits, +30% Rupture damage), Preparation (Vanish
  readies every builder).
- Bosses take a quarter of each ultimate's area and field damage and of
  Shadow Dance's extra; a boss is never stunned, so Kidney Shot, Cheap
  Shot, Sap and Gouge pass it over, and Distract only slows it by half
  (the shared rules).
- The boss stays a melee enemy: every family meets it in reach.

## Tree

- Assassination: nodes 1-5; Combat: 6-10; Subtlety: 11-15; the root 16
  (Distract) after any ultimate. Costs 1, 2, 2, 3, 3 down each branch,
  2 for the root.
- An ultimate's node owns the ultimate's parts: node 1 the Venom field
  and the trigger that fires it, node 6 the Killing Spree strike, node 11
  the Shadow Dance strike.
- Nodes that open cards for the draft: 2 (Occult Poison), 3 (Kidney Shot
  and Improved Kidney Shot), 4 (Ruthlessness and Lethality), 7
  (Adrenaline Rush), 8 (Flawless Execution), 9 (Relentless Strikes), 13
  (Thousand Cuts), 14 (Initiative).
- Nodes 5, 10 and 15 raise their ultimate: Lingering Venom (the field
  takes its 5 doses again 10 s after Venom starts, newcomers included),
  Spree Mastery (Killing Spree lasts 7 s: 35 strikes), Endless Dance
  (Shadow Dance lasts 20 s and ends with a free Vanish). Node 12,
  Improved Distract, widens the decoy to 32 and makes distracted enemies
  take 10% more from the tower's hits.
- The node cards:
  - Occult Poison (main hand): 30% per hit, a dose of 10% Nature a
    second, up to 5, each dose +4% Nature damage taken.
  - Kidney Shot (finisher): a 6 s stun on a caster mid-cast in reach,
    else the healthiest enemy in reach a stun would hold, every 20 s;
    Improved Kidney Shot: +10% damage to stunned enemies.
  - Ruthlessness: 60% of finishers leave 1 point. Lethality: +30% builder
    crit damage.
  - Adrenaline Rush (Epic): twice the strike speed for 15 s, every 60 s,
    once three enemies stand within 20 or an elite or boss does.
  - Flawless Execution: finishers fire at 4 points with 5 points' power.
  - Relentless Strikes: each finisher takes 1 s off every builder's
    cooldown.
  - Thousand Cuts (Epic): each Rupture tick takes 0.1 s off Backstab and
    Hemorrhage, at most once per 4 ticks.
  - Initiative: +1 point per opener, +1 per Ambush crit.

## Simplifications

- Finishers fire at 5 points with the 5-point values on their cards;
  their per-point parts (Eviscerate's power, Rupture's length, Kidney
  Shot's and Between the Eyes' stuns) count only the points above the
  cost, so they matter only with Flawless Execution, whose 4-point
  finishers keep 5-point power.
- Envenom is 300% and a quarter more per dose on its target (a mark
  modifier), which spends the doses: 675% at 5 doses, the design's 135%
  per dose. It does not spend Occult Poison's doses.
- Envenom's poison bonus is a flat +22.5% chance for 6 s (the design's
  x1.75 on Deadly Poison's 30%, for 20 + 20 x 5 ticks).
- Expose Armor ignores all of an enemy's Armor (60 is the most any enemy
  has), the design's 12 Armor per point at 5 points.
- Riposte and Deflection give dodge, the tower's one avoidance roll,
  rather than parry.
- Kick takes the casting enemy the act finds; Improved Kick's 2 s
  silence is a 7 s lockout from a second row that fires with Kick.
- Shadow Dance is an Ambush strike at Ambush's rank beside each Sinister
  Strike, dealing Ambush's part above the strike (250%), rather than
  every strike becoming the slotted opener.
- Lingering Venom re-doses the field 10 s after Venom starts.
- Fan of Knives hits the 16 nearest enemies within 48.
- Ambush deals 350%, not the card table's 250%: one opener a wave is the
  Subtlety starter's whole damage from Stealth.
- Killing Spree strikes are not melee strikes from the kit: they roll
  poisons and cleave with Blade Flurry, as the design asks, through the
  melee tag.
- Cold Blood makes the next finisher a sure crit rather than the next
  strike: on Eviscerate, as in the 1.x rotation.
- Puncturing Wounds is not built: Lethality takes its place beside
  Ruthlessness on node 4.
- Gouge and Sap are cards the design names only as answers; Blind,
  Evasion, Sprint and Wound Poison are not cards.
- Quietus reads the shared low-health mark (20%), not 35%.
- Improved Distract's damage is a mark modifier on the behind mark.

## Departures from the design

Each one is measured (see Balance); the design comes first.

- One Poison slot, here two: a main hand (Deadly, Instant, Occult) and an
  off hand (Crippling, Mind-numbing), as 1.x rogues poisoned both
  weapons. With one slot, every Crippling or Mind-numbing pick replaced
  Deadly Poison, and greedy runs ended the boss wave with no damage
  poison: greedy 53% to 67% with this change alone (30 seeds).
- The tower: the design's leather tower has 900 health and Armor 30;
  here 1000 and 30 with 10% dodge (a rogue's Agility). At 900 and 5%
  greedy lost two of the three gate seeds on the boss wave after losing a quarter of
  its health to wave 10's miniboss and elite caster.
- Deadly Poison 30% per hit and 13% a dose a second, here 40% and 20%;
  Instant Poison 20% and 65%, here 30% and 100%; Fan of Knives 50%, here
  80%; Mutilate's hits 80%, here 100%; Shuriken Toss 60%, here 80%;
  Rupture 25% a second, here 40%. Most of the Throw-heavy runs spent their
  strikes at range, and these cards added little at the design's values.
- Aggression +10%, here +6% (the 1.x talent's three ranks); Precision
  +50% Throw damage, here +25%: Combat won 100% of its runs, and its
  boss-alone margin stood over 2.6.
- Eviscerate takes the healthiest enemy in reach, not the nearest: a 600%
  finisher spent on a swarmer left the miniboss standing.
- The Throw takes the weakest enemy standing at range first, as the
  Warrior's does: aimed at the nearest, it left the archers and casters
  of the ranged waves alive.

## Balance

No tree nodes, measured with `tools/balance.lua` (30 seeds at
keystone 1) and `tools/bossalone.lua` (5 seeds):

| Picker | Keystone 1 |
| --- | --- |
| greedy | 77% |
| assassination | 63% |
| combat | 87% |
| subtlety | 73% |
| always Skip | 0%, dies at wave 16.7 |

- The greedy picker takes the first starter in card order, Deadly
  Poison, so its runs are Assassination runs with a wider mix of cards.
  Its losses fall on the boss wave, after waves 10 and 15 (a miniboss or
  elite with an elite caster) cost it most of its health.
- Assassination stands below its share: its poisons work on melee hits,
  and against the ranged waves most of its attacks are Throws.
- Boss alone, against the real tower: Assassination margin 1.89 (time
  x0.85), Combat 2.53 (x0.67), Subtlety 1.89 (x0.80); median 1.89. No
  family needed a scaler.
- The tick at 500 entities takes about 0.69 ms headless, 1.6 times the
  Shaman's 0.43 ms.
