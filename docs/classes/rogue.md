# Rogue

The Rogue's class content (`Content/Rogue.lua`, strings in
`Locales/enUS_Rogue.lua`, tests in `tests/classes/rogue.lua`): a leather
tower that builds combo points with melee strikes at its wall, spends
them on finishers, coats its blades in poison and opens every wave from
Stealth. It runs on `Content.roster` (the Scourge and the murlocs,
[enemies.md](../enemies.md)) with its rules, under which a Skip heals
nothing: every enemy walks into contact, and its ranged damage is the
casts it makes on its way in. This page holds its kit, its three
families, its tree, the numbers its balance rests on, and where the
content departs from the 1.x spells or simplifies them.

## Kit

- Unit 40. Tower 2400 health, Armor 30, 5% dodge (a rogue's Agility),
  three spell slots and four one-card slots. Ids from block 4.
- **Sinister Strike**, the base attack of every family, and Eviscerate
  are the kit card 1752: a 100% melee strike every 0.8 s at the nearest
  enemy within 20, +1 combo point. With no enemy within 20 the tower
  waits: nothing fires in the strike's place, and no ranged attack
  fills the time an enemy takes to walk in. Its Rank cards raise the
  strike and Eviscerate 35% a rank, and Killing Spree ranks with it.
- **Fan of Knives**, the ring clear, is the second kit card, 409240:
  45% to the 16 nearest enemies within 20 every 2 s, once one stands
  there, +1 point a cast. Its Rank cards raise it 70% a rank. Every
  family owns it from the start, so each clears the ring from wave 1.
- Combo points: the counter 4501, 0 to 5, kept through kills and waves.
  Builders (Sinister Strike, Fan of Knives, Mutilate, Gouge, Backstab,
  Hemorrhage) carry the class-local builder tag; Garrote, Cheap Shot and
  Ambush give their own points; Shuriken Toss gives one per enemy hit.
  Sap gives none.
- Finishers spend every point (`spendAll`) at 5. The slot's finisher
  comes first in a tick (priority 9); Eviscerate is the free fallback
  (priority 12): 600% at 5 points at the healthiest enemy within 20, and
  100% more per point above the cost, which only Flawless Execution
  opens. A finisher with no enemy it may take keeps the points.
- Stealth is a kit property: a tower trigger gives the Stealth buff at
  every wave start (one charge, 30 s). The next strike that breaks
  Stealth spends it: every melee strike of the kit and the cards (a
  class-local tag), but not Riposte, Sap or an ultimate's strikes. A
  builder that spends it is a sure crit. With an opener in the Opener
  slot, the opener takes that strike (openers come first in a tick,
  priority 2, and need Stealth); with the slot empty, the first strike
  crits. Vanish, Cutthroat, Shadow Dance (as it starts) and Endless
  Dance (as it ends) give Stealth back.
- **Kick** is the interrupt: every 10 s, the casting enemy within 60
  whose cast ends soonest takes 25%, its cast is stopped, and it cannot
  start another for 5 s. It does not use the strike's turn.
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
  raise. The proc is a passive row aimed at the enemy the hit landed on.
  The two stacking poisons share the main hand, so Deadly Poison stands
  beside Instant, Crippling or Mind-numbing Poison.

### Reach

- Every MELEE strike reaches 20, Fan of Knives 20, and Blade Flurry's
  extra hit lands within 8 of its target: within 28 of the tower. The
  class's tests hold every MELEE attack, its splash included, to 28.
- Beyond 28 the tower acts only on a reason the board shows. Kick and
  Improved Kick's lockout reach a caster mid-cast within 60 (its cast
  bar shows). **Between the Eyes**, a thrown finisher, takes a caster
  mid-cast within 60 first, else an elite or a boss (its frame shows);
  with neither, the points go to Eviscerate. **Sap** takes a caster
  mid-cast within 60, else an elite, from Stealth. Distract is placed by
  hand. Shuriken Toss reaches 24, inside the ring.
- A class test plays two whole runs of each family and holds every
  strike on an enemy beyond 28 to a caster mid-cast, an elite or a boss,
  Kick's aside (it stops the cast before it strikes): 2.4% to 2.8% of the
  attacks land beyond 28 there.

## Families

| Family | Starter | Ultimate (node) |
| --- | --- | --- |
| Assassination | Deadly Poison | Venom: 5 doses of Deadly Poison on every enemy, then 20 s of +50% poison damage and a poison on every melee hit (1) |
| Combat | Blade Flurry | Killing Spree: 25 strikes over 5 s, each 150% of Sinister Strike at an enemy in reach the last four did not strike (6) |
| Subtlety | Ambush | Shadow Dance: Stealth at once, then for 15 s an Ambush strike beside each Sinister Strike (11) |

Every family's ring clear is the kit's Fan of Knives; Subtlety adds
Shuriken Toss. The starters bring the family's state: the poison in the
main hand, the cleave, the opener.

- Assassination: Deadly Poison (40% per hit, one dose of 40% Nature a
  second, up to 5, 12 s, each dose refreshing it; 70% more a rank),
  Instant Poison (50% per hit, 150% Nature), Crippling Poison (30% per
  hit, a 50% slow for 12 s and 10% more damage taken), Mind-numbing
  Poison (20% per hit, casts 40% slower for 12 s), Mutilate (two 125%
  hits, +20% on a poisoned enemy, +2 points, every 6 s), Envenom
  (finisher: 600% Nature at the most-dosed enemy within 20, 25% more per
  dose, the doses spent; then poisons proc 22.5% more for 6 s), Garrote
  (opener: a caster mid-cast within 20 first, else the healthiest within
  20; a 3 s silence, a bleed of 40% a second for 18 s, +1 point);
  talents Vile Poisons (+40% poison damage), Improved Poisons (+20%
  poison chance), Seal Fate (+1 point when a builder's firing crits, once
  a firing), Cold Blood (the next finisher that deals a hit, Eviscerate,
  Envenom or Between the Eyes, a sure crit, every 15 s; the buff waits
  15 s).
- Combat: Blade Flurry (on its own once two enemies stand within 20:
  15 s of 20% faster strikes, every 30 s; Sinister Strike, Eviscerate,
  Mutilate, Backstab, Hemorrhage and Killing Spree's strikes each hit one
  more enemy within 8 of the target), Slice and Dice (finisher while its
  buff is down or ends within 3 s: 30% faster strikes for 21 s), Riposte
  (+5% dodge; a dodged melee hit within 20 answers with 200% and a 4 s
  disarm, at most every 2 s), Between the Eyes (finisher: 1000% and a
  5 s stun, at a caster mid-cast within 60, else an elite or a boss),
  Expose Armor (finisher: the healthiest elite or boss in reach not
  exposed yet ignores all of its Armor for 30 s), Cheap Shot (opener: a
  4 s stun on a caster mid-cast within 20 or the healthiest enemy there
  a stun would hold, +2 points), Gouge (25% and a 4 s stun that any hit
  breaks, a caster mid-cast in reach first, +1 point, every 10 s);
  talents Aggression (+6% Sinister Strike and Eviscerate), Hack and
  Slash (5% of Sinister Strikes strike twice), Deflection (+5% dodge),
  Weapon Expertise (+1 Blade Flurry target), Improved Kick (Kick every
  8 s, a 7 s lockout), Precision (+5% melee damage).
- Subtlety: Ambush (opener: 500% with +30% crit chance at the healthiest
  enemy within 20, +1 point), Backstab (225%, doubled on a held or
  distracted enemy, which it takes first, +1 point, every 4 s),
  Hemorrhage (140%; its target takes 15% more from melee hits for 15 s,
  the healthiest in reach without it first, +1 point, every 6 s),
  Shuriken Toss (150% to the 8 nearest within 24 every 1.5 s, once one
  stands there, +1 point per enemy hit), Vanish (Stealth again while it
  is down, every 15 s), Rupture (finisher: a bleed of 40% a second for
  16 s on the healthiest elite or boss in reach without one; a lesser
  enemy is left to Eviscerate), Sap (from Stealth: a 25 s stun that any
  hit breaks, one enemy at a time, a caster mid-cast within 60 first,
  else an elite, unpoisoned and one a stun would hold; it keeps Stealth
  and gives no point); talents Premeditation (+2 points per opener),
  Improved Ambush (+15% Ambush crit chance), Cutthroat (15% of Backstabs
  give Stealth), Quietus (+15% melee damage on enemies at 20% health or
  less, three picks), Serrated Blades (30% of Armor ignored by melee
  hits, +30% Rupture damage), Preparation (Vanish readies every
  builder).
- Openers are Garrote, Cheap Shot and Ambush: they carry the class-local
  opener tag that Premeditation and Initiative answer and that their
  draft gate reads. Sap shares the Opener slot and the opener's timing
  but not the tag, as 1.x Sap awarded no combo point.
- The cards that answer one card are offered only to a run that owns
  it: Improved Kidney Shot (Kidney Shot), Weapon Expertise (Blade
  Flurry), Improved Ambush (Ambush), Cutthroat (Backstab), Preparation
  (Vanish), Thousand Cuts (Rupture). Vile Poisons and Improved Poisons
  need a poison and an Assassination run.
- Bosses take a quarter of each ultimate's area and field damage and of
  Shadow Dance's extra; a boss is never stunned, so Kidney Shot, Cheap
  Shot, Sap and Gouge pass it over, and Distract only slows it by half
  (the shared rules).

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

No tree nodes, keystone 1, with `tools/balance.lua`'s pickers on 60
seeds (i = 2001-2060) and on the 240 seeds i = 2001-2240, since one
window of 60 seeds varies by about 6 points either way (tuned on
i = 1-100); `tools/feel.lua` on 20 (i = 1-20) and `tools/bossalone.lua`
(5 seeds):

| Picker | Wins, i = 2001-2060 | Wins, i = 2001-2240 | Alive mean / max | Damage taken a run |
| --- | --- | --- | --- | --- |
| greedy | 27% | 23% | | |
| random | 35% | 36% | | |
| assassination | 40% | 43% | 23.8 / 88 | 2365 |
| combat | 57% | 62% | 24.0 / 107 | 2202 |
| subtlety | 58% | 65% | 22.7 / 98 | 1949 |
| always Skip | 0 of 60, at wave 15 (41) or 16 (19) | 0 of 240, at wave 14 (1), 15 (182), 16 (55) or 17 (2) | | |

- The greedy picker takes the first starter in card order, Deadly
  Poison, then the highest-scored card of any family: its runs mix the
  three families' cards and rank Fan of Knives less often than a family
  run.
- Runs are lost late: of the families' 87 losses on i = 2001-2060, 64
  come on wave 19 or 20, the other 23 on 15 to 18.
- Always-Skip holds the ring on Fan of Knives at rank I, but its Skips
  heal nothing and Ras Frostwhisper leads wave 10 with 2750 health and
  blows of 48: its tower's health runs out at wave 15 or 16, where
  nearly every drafting run reaches wave 17 or later.
- The generic Skip and greedy gate does not run (`noSkipGate`): the
  greedy picker wins about 25% of its runs, under the gate's 16 of 24.
  The class's own test holds instead that always-Skip loses the first 8
  seeds, the greedy picker wins at least 3 of 24 and each family at
  least 2 of 12.
- Where the damage lands (`tools/feel.lua`, 20 seeds from i = 1):
  Assassination puts 99.6% of its damage on ordinary enemies within 28
  (Fan of Knives 52.7%, Sinister Strike 15.7%, Eviscerate 9.4%, Deadly
  Poison 8.7%, Envenom 5.7%); Combat 98.7% (Fan of Knives 47.9%,
  Sinister Strike 26.8%, Eviscerate 15.5%, Between the Eyes 5.0%);
  Subtlety 97.9% (Fan of Knives 39.3%, Shuriken Toss 23.9%, Eviscerate
  14.9%, Sinister Strike 13.9%). Every MELEE hit lands within 28.
- Feel, the same seeds: deaths within 28 are 100.0% (Assassination),
  99.7% (Combat), 98.7% (Subtlety), and ticks with three enemies or more
  within 28 50.9%, 47.9%, 42.7%. The feel gates hold every family to
  the melee role, with an alive mean limit of 18, not 25, and a limit of
  32% on the ticks with three or more within 28, not 40%: Fan of Knives
  clears the ring every 2 s, so the board holds 22 to 24 enemies on
  average and the ring holds three for fewer ticks than the default
  limits expect. The crowd shares clear 32% by 10.7 points or more; the
  alive means clear 18 by 4.7 to 6.0.
- Beyond 28 (two whole runs a family, i = 201-202): 2.4% to 2.8% of the
  tower's attacks, every one at a caster mid-cast, an elite or a boss,
  or Kick at a cast.
- Boss alone, against the real tower: margins 4.35 to 7.16 (boss kind
  65: Assassination 7.16, Combat 4.55, Subtlety 4.55; kind 66: 6.86,
  5.56, 4.35), against the reference's 1.59: a tower sized for the swarm. The
  boss-alone build leaves out Riposte (retaliation) and Deflection
  (defence).
- The kit's Fan of Knives fires 8 to 10 times in wave 1 of a run whose
  only pick is the starter (the class test prints it).

## Departures from the 1.x spells

Measures in this section are on i = 1-100 at keystone 1, the window
the numbers were tuned on (greedy / Assassination / Combat / Subtlety
wins; always-Skip's mean ending wave), with Blade Flurry's extra hit
within 14 of its target; at 8 the kit wins 28 / 44 / 60 / 50%.

- **Fan of Knives is in the kit**, for every family: a 1.x rogue has no
  area attack, but a melee tower whose enemies all walk into it needs
  one, and Deadly Poison and Ambush, two of the three starters, are
  slot cards, which add no ability beside their ward. It is a light,
  fast clear: 45% every 2 s. The same damage every 3 s (67.5%) won
  14 / 23 / 63 / 50% against 30 / 44 / 62 / 50%. The first converted
  kit (100% every 3 s, a 2000-health tower, the 1.x-sized poisons) won
  0 / 1 / 36 / 1%, with always-Skip at wave 15.8: a clear that one-shots
  a swarmer leaves the poisons and the Rank cards nothing to add.
- **No Throw.** Sinister Strike has no fallback: with no enemy in reach
  the tower waits. The roster walks every enemy into contact, so the
  strike finds one within a few seconds of each spawn.
- **The tower** has 2400 health with leather's Armor 30 and 5% dodge:
  it stands in the swarm, where every body that reaches it costs at
  least 1 health a hit and a Skip heals nothing. Ras Frostwhisper, at
  wave 10, took 300 to 450 of it a run in the tuning runs.
- **Rank cards** raise Fan of Knives and Deadly Poison's doses 70% a
  rank, twice the default 35%: a run that drafts them outgrows one that
  never does, while the starter's rank I holds an always-Skip run to
  wave 15.3. At 45% a rank for Fan of Knives, from 50% at rank I, the
  families won 46 / 63 / 50% and always-Skip reached wave 16.1, a
  quarter of its runs to wave 17.
- **Poisons are stronger** than their 1.x ranks: Instant Poison procs on
  50% of hits for 150%, Vile Poisons gives 40% and Improved Poisons 20%.
  At 30% for 100%, 20% and 10%, on a kit with Fan of Knives at 50%
  and no faster Rank cards, Assassination won 18% of its runs, against
  35% with these numbers.
- **Kick** reaches 60, not melee range: it stops casts on the approach,
  where every roster caster starts its casts (none starts one within
  28). Against Kick at 20 (i = 1-100): Kicks a run 24 / 28 / 24 against
  9 / 11 / 9 (Assassination / Combat / Subtlety), casts stopped 27 /
  31 / 26% against 14 / 18 / 14%, bolt damage taken a run 355 / 345 /
  374 against 452 / 457 / 484 (20 seeds), wins 44 / 62 / 50% against
  34 / 52 / 44%. Kick comes back every 10 s with a 5 s lockout, as in
  1.x. Improved Kick takes 2 s off it and adds a 7 s lockout from a
  second row that fires with Kick, rather than a 2 s silence.
- **Between the Eyes and Sap** reach 60, at a caster mid-cast or an
  elite (Sap) or a boss (Between the Eyes): a thrown finisher and a sap
  on a target whose cast bar or frame shows on the board. The other
  openers, Envenom and the ultimates' strikes take enemies within 20.
- **Precision** gives 5% more melee damage, the 1.x talent's 5% more
  melee hits: the tower has no hit chance to raise.
- **Shuriken Toss** is Subtlety's second ring clear: 150% to the 8
  nearest within 24 every 1.5 s. Its 1.x-era rune throws at range; here
  it stays inside the ring.
- **Blade Flurry** carries each melee strike to one more enemy within 8
  of its target, so the extra hit lands within 28 of the tower. Fan of
  Knives, an area already, keeps its 16 targets.
- **Riposte** gives 5% dodge, Deflection 5%: a Combat build dodges 15%.
- **Two poison slots**, as 1.x rogues poisoned both weapons: the main
  hand takes the stacking poisons (Deadly, Occult), the off hand the
  others (Instant, Crippling, Mind-numbing).
- **Strikes:** Mutilate 125% a hit, Backstab 225% every 4 s, Hemorrhage
  140%, Ambush 500%, Between the Eyes 1000%, Envenom 600%, Riposte 200%
  and Rupture 40% a second.
- **Vanish** comes back every 15 s, not every 5 minutes: a wave lasts
  30 s.
- **Aggression** is +6%, the 1.x talent's three ranks.
- **Finishers** fire at 5 points with the 5-point values on their cards;
  their per-point parts (Eviscerate's power, Rupture's length, Kidney
  Shot's and Between the Eyes' stuns) count only the points above the
  cost, so they matter only with Flawless Execution, whose 4-point
  finishers keep 5-point power.
- **Eviscerate** takes the healthiest enemy in reach, not the nearest: a
  finisher spent on a swarmer left the miniboss standing. **Rupture**
  takes elites and bosses only, for the same reason: a bleed on a
  swarmer outlives its target.
- **Envenom** deals 600% and a quarter more per dose on its target (a
  mark modifier), which spends the doses: 1350% at 5 doses. It does not
  spend Occult Poison's doses. Its poison bonus is a flat +22.5% chance
  for 6 s.
- **Expose Armor** ignores all of an enemy's Armor for 30 s, rather than
  12 Armor a point: the engine has no stacks per combo point.
- **Riposte and Deflection** give dodge, the tower's one avoidance roll,
  rather than parry.
- **Cold Blood** makes the next finisher that deals a hit a sure crit
  (Eviscerate, Envenom, Between the Eyes), rather than the next
  offensive ability: on a finisher, as in the 1.x rotation, and never
  spent on Slice and Dice, Expose Armor, Kidney Shot or Rupture.
- **Kick** takes the casting enemy the act finds.
- **Shadow Dance** gives Stealth as it starts, so the slotted opener
  fires once, then adds an Ambush strike at Ambush's rank beside each
  Sinister Strike, dealing Ambush's part above the strike (400%), rather
  than every strike becoming the slotted opener.
- **Killing Spree** strikes are melee strikes in reach: they roll
  poisons and cleave with Blade Flurry.
- **Lingering Venom** re-doses the field 10 s after Venom starts.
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
tough run, which owns every card, sees two evictions.
