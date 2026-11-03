# Rogue

The Rogue's class content (`Content/Rogue.lua`, strings in
`Locales/enUS_Rogue.lua`, tests in `tests/classes/rogue.lua`): a leather
tower that builds combo points with fast melee strikes, spends them on
finishers, coats its blades in poison and opens every wave from Stealth.
This page holds its kit, its three families, its tree, the numbers its
balance rests on, and where the content departs from the 1.x spells or
simplifies them.

## Kit

- Unit 40. Tower 1000 health, Armor 30, 5% dodge (a rogue's Agility),
  three spell slots and four one-card slots. Ids from block 4.
- Sinister Strike, the base attack, is the kit card 1752: a 125% melee
  strike every 0.8 s at the nearest enemy within 20, +1 combo point. With
  no enemy in reach the strike is a 115% Throw at range 60 that takes the
  weakest enemy standing at range first. The Throw gives no point, rolls
  no poison and spends no Stealth. The kit card also owns Eviscerate, so
  its Rank cards raise the strike, the Throw and Eviscerate together, and
  Killing Spree ranks with it. The kit card has no family: its Rank cards
  weigh the same for every build.
- Combo points: the counter 4501, 0 to 5, kept through kills and waves.
  Builders (Sinister Strike, Mutilate, Fan of Knives, Gouge, Backstab,
  Hemorrhage) carry the class-local builder tag; Garrote, Cheap Shot and
  Ambush give their own points; Shuriken Toss gives one per enemy hit,
  and Precision one per Throw. Sap gives none.
- Finishers spend every point (`spendAll`) at 5. The slot's finisher
  comes first in a tick (priority 9); Eviscerate is the free fallback
  (priority 12): 750% at 5 points at the healthiest enemy in reach, and
  125% more per point above the cost, which only Flawless Execution
  opens. A melee finisher with no enemy in reach keeps the points.
- Stealth is a kit property: a tower trigger gives the Stealth buff at
  every wave start (one charge, 30 s). The next strike that breaks
  Stealth spends it: every melee strike of the kit and the cards (a
  class-local tag), but not the Throw, Riposte, Sap or an ultimate's
  strikes. A builder that spends it is a sure crit. With an opener in the
  Opener slot, the opener takes that strike (openers come first in a
  tick, priority 2, and need Stealth); with the slot empty, the first
  Sinister Strike crits. Vanish, Cutthroat, Shadow Dance (as it starts)
  and Endless Dance (as it ends) give Stealth back.
- Kick is the interrupt: every 10 s, the casting enemy within 60 whose
  cast ends soonest takes 25%, its cast is stopped, and it cannot start
  another for 5 s. It does not use the strike's turn.
- Distract is the placeable, opened by the root node 16: a decoy for 6 s,
  every 40 s, at a clicked point within 60. Every 10 ticks it holds every
  enemy within 24 in place and disarms it (a slow and an attack slow of
  100%, halved on a boss by the shared rule) and marks every one but a
  boss as behind for 11 ticks, past the next pulse, for Backstab.
- The slots, one card each; a new card of a slot replaces the one there,
  which the draft can offer again:

  | Slot | Element | Cards |
  | --- | --- | --- |
  | Finisher | Earth | Slice and Dice, Rupture, Envenom, Between the Eyes, Expose Armor, Kidney Shot |
  | Main-hand poison | Fire | Deadly Poison, Occult Poison |
  | Off-hand poison | Air | Instant Poison, Crippling Poison, Mind-numbing Poison |
  | Opener | Water | Garrote, Cheap Shot, Ambush, Sap |

  Every slot starts empty but the one the starter fills. The poison and
  opener cards belong to their family for draft weighting, and every
  family may draft them.
- Poisons: each slotted poison is a hit trigger on melee hits (the
  strikes, both Mutilate hits, Fan of Knives, the openers, Killing Spree's
  strikes; Riposte aside) with its own chance, read through the
  class-local poison tag, which Improved Poisons, Envenom and Venom
  raise. The proc is a passive row aimed at the enemy hit, at any
  distance. The two stacking poisons share the main hand, so Deadly
  Poison stands beside Instant, Crippling or Mind-numbing Poison.

## Families

| Family | Starter | Ultimate (node) |
| --- | --- | --- |
| Assassination | Deadly Poison | Venom: 5 doses of Deadly Poison on every enemy, then 20 s of +50% poison damage and a poison on every melee hit (1) |
| Combat | Blade Flurry | Killing Spree: 25 strikes over 5 s, each 150% of Sinister Strike at an enemy the last four did not strike, at any range (6) |
| Subtlety | Ambush | Shadow Dance: Stealth at once, then for 15 s an Ambush strike beside each Sinister Strike (11) |

- Assassination: Deadly Poison (40% per hit, one dose of 40% Nature a
  second, up to 5, 12 s, each dose refreshing it), Instant Poison (30%
  per hit, 100% Nature), Crippling Poison (30% per hit, a 50% slow for
  12 s and 10% more damage taken), Mind-numbing Poison (20% per hit,
  casts 40% slower for 12 s), Mutilate (two 125% hits, +20% on a
  poisoned enemy, +2 points, every 6 s), Fan of Knives (a common card:
  100% to the 16 nearest within 48 every 3 s, once one stands there, +1
  point), Envenom (finisher: 600% Nature at the most-dosed enemy within
  60, 25% more per dose, the doses spent; then poisons proc 22.5% more
  for 6 s), Garrote (opener: a caster mid-cast first, else the healthiest
  within 60; a 3 s silence, a bleed of 40% a second for 18 s, +1 point);
  talents Vile Poisons (+20% poison damage), Improved Poisons (+10%
  poison chance), Seal Fate (+1 point when a builder's firing crits, once
  a firing), Cold Blood (the next finisher that deals a hit, Eviscerate,
  Envenom or Between the Eyes, a sure crit, every 15 s; the buff waits
  15 s).
- Combat: Blade Flurry (on its own once two enemies stand within 20:
  15 s of 20% faster strikes, every 30 s; Sinister Strike, Eviscerate,
  Mutilate, Backstab, Hemorrhage and Killing Spree's strikes each hit one
  more enemy within 28 of the target), Slice and Dice (finisher while its
  buff is down or ends within 3 s: 30% faster strikes for 21 s), Riposte
  (+10% dodge; a dodged melee hit within 20 answers with 200% and a 4 s
  disarm, at most every 2 s), Between the Eyes (finisher: 1000% at a
  caster mid-cast first, else the farthest enemy within 60, and a 5 s
  stun), Expose Armor (finisher: the healthiest elite or boss in reach not
  exposed yet ignores all of its Armor for 30 s), Cheap Shot (opener: a
  4 s stun on a caster mid-cast or the healthiest enemy a stun would
  hold, +2 points), Gouge (25% and a 4 s stun that any hit breaks, a
  caster mid-cast in reach first, +1 point, every 10 s); talents
  Aggression (+6% Sinister Strike and Eviscerate), Hack and Slash (5% of
  Sinister Strikes strike twice), Deflection (+5% dodge), Weapon
  Expertise (+1 Blade Flurry target), Improved Kick (Kick every 8 s, a
  7 s lockout), Precision (+50% Throw damage, +1 point per Throw).
- Subtlety: Ambush (opener: 500% with +30% crit chance at the healthiest
  enemy within 60, +1 point), Backstab (225%, doubled on a held or
  distracted enemy, which it takes first, +1 point, every 4 s),
  Hemorrhage (140%; its target takes 15% more from melee hits for 15 s,
  the healthiest in reach without it first, +1 point, every 6 s),
  Shuriken Toss (100% to the 5 nearest within 60, +1 point per enemy
  hit, every 4 s), Vanish (Stealth again while it is down, every 15 s),
  Rupture (finisher: a bleed of 40% a second for 16 s on the healthiest
  elite or boss in reach without one; a lesser enemy is left to
  Eviscerate), Sap (from Stealth: a 25 s stun that any hit breaks, one
  enemy at a time, the healthiest unpoisoned enemy within 60 that a stun
  would hold; it keeps Stealth and gives no point); talents Premeditation
  (+2 points per opener), Improved Ambush (+15% Ambush crit chance),
  Cutthroat (15% of Backstabs give Stealth), Quietus (+15% melee damage
  on enemies at 20% health or less, three picks), Serrated Blades (30% of
  Armor ignored by melee hits, +30% Rupture damage), Preparation (Vanish
  readies every builder).
- Openers are Garrote, Cheap Shot and Ambush: they carry the class-local
  opener tag that Premeditation and Initiative answer and that their
  draft gate reads. Sap shares the Opener slot and the opener's timing
  but not the tag, as 1.x Sap awarded no combo point.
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
  the Shadow Dance strike and the trigger that gives Stealth as the dance
  starts.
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
    second, up to 5, 12 s, each dose +4% Nature damage taken.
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
    Hemorrhage, at most once per 4 ticks (bleeds on two enemies that tick
    together count once).
  - Initiative: +1 point per opener, +1 per Ambush crit.
- Shadow Dance's strike is an Ambush (its rank, its crit chance, Improved
  Ambush) but no opener: Premeditation and Initiative answer the Ambush
  card alone, and the dance's strikes, like Killing Spree's, spend no
  Stealth, so the Stealth the dance gives goes to the slotted opener or
  to the first Sinister Strike.

## Balance

No tree nodes, measured with `tools/balance.lua` (40 seeds at keystones
1 and 5) and `tools/bossalone.lua` (5 seeds):

| Picker | Keystone 1 | Keystone 5 |
| --- | --- | --- |
| greedy | 83% | 8%, wave 14.9 |
| assassination | 80% | 15%, wave 15.3 |
| combat | 93% | 18%, wave 17.4 |
| subtlety | 95% | 8%, wave 15.8 |
| always Skip | 0%, dies at waves 12-16 (mean 14.8) | 0%, wave 10.0 |

- The greedy picker takes the first starter in card order, Deadly
  Poison, so its runs are Assassination runs with a wider mix of cards.
- Assassination rests on Fan of Knives: its poisons work on melee hits,
  and Fan of Knives is the one card of the family that reaches the
  archers and casters standing at 45. Its runs that never draft it lose
  most of the time, so it is a common card.
- Boss alone, against the real tower: Assassination margin 2.33 (time
  x0.67 the reference), Combat 2.02 (x0.75), Subtlety 1.52 (x0.87);
  median 2.02. No family needed a scaler. The boss-alone build leaves
  out Riposte (retaliation) and Deflection (defence).
- The kit alone (Sinister Strike, the Throw and Eviscerate at rank IV,
  no family card) holds the boss to a margin of 0.67 at time x1.60.
- Share of the damage the kit deals (Sinister Strike, the Throw,
  Eviscerate, Kick) in normal play at keystone 1 (30 seeds per picker):
  about 62% for greedy, 68% for Assassination, 82% for Combat, 66% for
  Subtlety; the Throw alone 37-51%. Combat's cards mostly raise the kit
  (Slice and Dice, Blade Flurry, Aggression, Hack and Slash, Precision),
  as the 1.x Combat tree does; Between the Eyes deals about 15%.
- The tick at 500 entities: 0.65 ms headless, about 1.55 times the
  Shaman's.
- Every non-tree ability fires in greedy and family runs at keystone 1;
  with the tree owned, the node cards, the ultimates and their parts
  fire too (Adrenaline Rush and Thousand Cuts, Epic node cards, are
  drafted in few runs). Distract fires on player input only.

## Departures from the 1.x spells

- **The kit's numbers.** Sinister Strike deals 125% of the unit and the
  Throw 115%, and Eviscerate 750% at 5 points (125% a point), against
  100%, 60% and 600% for a 1.x-like rogue. A melee tower waits for its
  enemies at the wall, where they hit it, and a third of the roster
  stops at 45, out of reach; casters' bolts deal most of the damage the
  tower takes. Measured with the family cards at their numbers above
  (40 seeds at keystone 1, greedy / Assassination / Combat / Subtlety):
  115% 83 / 80 / 93 / 95%; a 100% Throw 75 / 78 / 93 / 88%, 110% 75 /
  78 / 93 / 90%; 100%, 60% and 600% for the three 55 / 50 / 35 / 45%,
  and always-Skip then dies at wave 10.9. Assassination's runs that never
  draft Fan of Knives have no other answer to the casters but the Throw;
  at 125% the strike kills a swarmer in one hit through wave 9.
- **The tower** has the mail towers' 1000 health with leather's Armor 30
  and 5% dodge: against melee hits it stands for 1369 health (the mail
  tower 1400), against bolts and arrows for 1300. Riposte and Deflection
  raise the dodge to 20% for a Combat build: 1625 against melee hits. At
  900 health and 10% dodge (1300 against melee, 1170 against bolts) the
  pickers won 75 / 78 / 93 / 90% (greedy / Assassination / Combat /
  Subtlety, 40 seeds) against 83 / 80 / 93 / 95%.
- **Kick** comes back every 10 s with a 5 s lockout, as in 1.x. Improved
  Kick takes 2 s off it and adds a 7 s lockout from a second row that
  fires with Kick, rather than a 2 s silence.
- **Two poison slots**, as 1.x rogues poisoned both weapons: the main
  hand takes the stacking poisons (Deadly, Occult), the off hand the
  others (Instant, Crippling, Mind-numbing). With one slot, every other
  poison replaced Deadly Poison.
- **Poisons are stronger** than their 1.x ranks: Deadly Poison procs on
  40% of hits for 40% a dose a second, Instant Poison on 30% for 100%.
  Most of a run's attacks are Throws, which never poison.
- **Strikes:** Fan of Knives 100% every 3 s, Mutilate 125% a hit,
  Backstab 225% every 4 s, Hemorrhage 140%, Shuriken Toss 100% every
  4 s, Ambush 500%, Between the Eyes 1000%, Envenom 600%, Riposte 200%
  and Rupture 40% a second, sized so that each family's own cards carry
  its runs beside a kit that must reach the casters.
- **Vanish** comes back every 15 s, not every 5 minutes: a wave lasts
  30 s.
- **Aggression** is +6%, the 1.x talent's three ranks; **Precision** adds
  50% Throw damage and a point per Throw (no hit chance to raise).
- **Finishers** fire at 5 points with the 5-point values on their cards;
  their per-point parts (Eviscerate's power, Rupture's length, Kidney
  Shot's and Between the Eyes' stuns) count only the points above the
  cost, so they matter only with Flawless Execution, whose 4-point
  finishers keep 5-point power.
- **Eviscerate** takes the healthiest enemy in reach, not the nearest: a
  finisher spent on a swarmer left the miniboss standing. **Rupture**
  takes elites and bosses only, for the same reason: a bleed on a
  swarmer outlives its target.
- **The Throw** takes the weakest enemy standing at range first, as the
  Warrior's does.
- **Envenom** deals 600% and a quarter more per dose on its target (a
  mark modifier), which spends the doses: 1350% at 5 doses. It does not
  spend Occult Poison's doses. Its poison bonus is a flat +22.5% chance
  for 6 s.
- **Expose Armor** ignores all of an enemy's Armor (60 is the most any
  enemy has) for 30 s, rather than 12 Armor a point: the engine has no
  stacks per combo point.
- **Riposte and Deflection** give dodge, the tower's one avoidance roll,
  rather than parry.
- **Cold Blood** makes the next finisher that deals a hit a sure crit
  (Eviscerate, Envenom, Between the Eyes), rather than the next
  offensive ability: on a finisher, as in the 1.x rotation, and never
  spent on Slice and Dice, Expose Armor, Kidney Shot or Rupture.
- **Blade Flurry** carries each melee strike to one more enemy within 28
  of its target: within 16 it barely ever found one. Fan of Knives, an
  area already, keeps its 16 targets.
- **Kick** takes the casting enemy the act finds.
- **Shadow Dance** gives Stealth as it starts, so the slotted opener
  fires once, then adds an Ambush strike at Ambush's rank beside each
  Sinister Strike, dealing Ambush's part above the strike (375%), rather
  than every strike becoming the slotted opener.
- **Killing Spree** strikes are melee strikes: they roll poisons and
  cleave with Blade Flurry.
- **Lingering Venom** re-doses the field 10 s after Venom starts.
- **Fan of Knives** hits the 16 nearest enemies within 48.
- **Quietus** reads the shared low-health mark (20%), not 35%.
- **Improved Distract's** damage is a mark modifier on the behind mark.
- **Gouge and Sap** are cards: breakable stuns that hold through their
  own firing. **Puncturing Wounds** is not built: Lethality takes its
  place beside Ruthlessness on node 4. **Blind, Evasion, Sprint and Wound
  Poison** are not cards.
- **Killing Spree, Shadow Dance and Envenom** come from later
  expansions, as the Combat and Subtlety capstones and the poisoner's
  cash-in; **Fan of Knives, Shuriken Toss and Between the Eyes** from the
  rune spells the clients' data holds. Every other card is a 1.x spell or
  talent.

## Statuses on one enemy

An enemy holds six status entries; a dose adds a stack, not an entry.
The ones that can stand together on an elite are Deadly Poison or Occult
Poison, Crippled or Mind-numbed, Garrote, Rupture, Hemorrhage and Expose
Armor; Distract's behind mark, Sap's and Killing Spree's mark come on
top in a few cases, and the entry that ends first then gives way. The
tough run, which owns every card, sees about one eviction.
