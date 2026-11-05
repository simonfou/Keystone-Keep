# Druid

The Druid's class content (`Content/Druid.lua`, strings in
`Locales/enUS_Druid.lua`, tests in `tests/classes/druid.lua`): a leather
tower that casts Wrath, takes one of three forms at the start of a run
and builds around it: Moonkin Form's Starfire and damage over time, Cat
Form's combo points with a Bear Form that comes on in a crowd, or Tree of
Life's treants, which bloom where they fall. This page holds its kit, its
three families, its tree, the numbers its balance rests on, and where the
content departs from the 1.x spells or simplifies them.

## Kit

- Unit 60 (one rank-1 Wrath). Tower 900 health, Armor 30 (leather), six
  spell slots, the form's starter among them. Ids from block 9.
- **Wrath**, the base attack, is the kit card 5176: 100% Nature at the
  nearest enemy within 60 once a second. Its Rank cards raise it, and
  Hurricane and Tranquility read its rank. The kit card has no family.
- **The cast bar.** Wrath, Starfire, Claw, Ferocious Bite, Rip and
  Swipe share one lane with a 1 s global cooldown (`gcd = 20`). Each
  takes the lane in its priority order (an Eclipse Starfire, Starfire,
  Rip, Ferocious Bite, the form's swing, Wrath last), and Starfire and
  Swipe hold it longer than a second (`busy`). The other spells fire
  beside the lane.
- **Feral Charge** is the interrupt: every 12 s, the casting enemy
  within 60 takes 75%, its cast stops, it cannot start another for 3 s,
  and it is rooted for 4 s.
- **Nature's Grasp** is the placeable, opened by the root node 16: a
  thicket for 16 s, every 60 s, at a clicked point within 80. Every 2 s
  it deals 50% of the unit to every enemy within 16 and roots each one a
  root takes on for 1.5 s. A boss takes the damage; the shared rules
  never root it.
- **The forms** are the three starters and exclude one another: the
  draft offers the other two forms to no build.
- Counters: combo points (9501, 0 to 5, kept through forms, kills and
  waves), Eclipse charges (9502, 0 to 4, all lost 15 s after the last
  gain), Maul's swings (9503) and Lifebloom's stacks (9504).

## Families

| Family | Starter | Ultimate (node) |
| --- | --- | --- |
| Balance | Moonkin Form | Hurricane: 10 s of 200% of Wrath on every enemy each second, their attacks 20% slower (1) |
| Feral | Cat Form | Berserk: 15 s of Primal Bite at the 3 nearest within 16 each second, builders a sure crit and a second point (6) |
| Restoration | Tree of Life | Tranquility: 10 s of blooms every 2 s at the tower and each treant with an enemy near, and treants that sprout (11) |

### Balance

- **Moonkin Form**: +30 Armor and +20% spell damage, and it casts
  **Starfire**: 350% Arcane at the biggest enemy within 60 (an elite or
  a boss first, the healthiest otherwise) every 5 s, holding the cast bar
  2 s.
- **Moonfire** (100% and 30% a second for 12 s) and **Insect Swarm**
  (25% a second for 12 s, its carrier dealing 10% less) each hit the
  biggest enemy and the 4 enemies nearest it within 12, every 8 s.
- **Entangling Roots**: every 15 s, a 15 s root and 15% a second for
  15 s on a melee enemy still walking toward the tower, 20 or more out;
  then any walker; then the nearest enemy 20 or more out, for the damage
  alone.
- **Typhoon**: every 15 s, 100% to every enemy within 20, thrown 25 back
  and slowed by half for 3 s.
- Talents: **Eclipse** (each Wrath that lands stores a charge, 4 at
  most; a charge makes the next Starfire 420% in 1.25 s, ahead of every
  other cast), **Nature's Grace** (a crit from a direct spell makes the
  next 3 s of casts 20% faster), **Improved Starfire** (15% of Starfire
  hits stun 3 s), **Genesis** (+25% periodic damage), **Vengeance**
  (+50% spell crit damage), **Overgrowth** (Roots three times as often,
  its damage doubled).
- Tree-gated: **Sunfire** (node 2: every 8 s, 100% and 10% a second for
  12 s on the densest pack's target and every enemy within 10 of it) and
  **Starfall** (node 3: every 30 s, 10 s of stars, two a second, each
  100% at a random enemy within 60 and 40% within 8 of it).

### Feral

- **Cat Form**: +30% damage, and three swings on the cast bar while an
  enemy stands within 20: **Claw** (120%, a combo point), **Ferocious
  Bite** (750% at five points, all spent, at the healthiest enemy in
  reach) and, in Bear Form, **Swipe** (70% to the 3 nearest within 16,
  holding the cast bar 1.5 s). With no enemy in reach, Wrath takes the
  cast bar.
- **Bear Form** is automatic: it comes on once 4 enemies stand within
  16, holds while 3 do, and gives 25% less damage taken. Each form holds
  at least 2 s. In Bear Form the Cat Form strikes (Claw, Bite, Rake,
  Rip, Shred) wait.
- Every builder that fires gives a point: Claw, Rake, Pounce, Primal
  Bite, Shred, Berserk's bites.
- **Rake**: every 6 s, 50% and a bleed of 30% a second for 9 s, an enemy
  in reach without it first. **Rip**: five points into a bleed of 150% a
  second for 12 s on an elite or a boss in reach without one; Ferocious
  Bite takes the points otherwise. **Pounce**: every 10 s, a 2 s stun and
  a bleed of 10% a second for 18 s on the farthest enemy 25 to 60 out
  that stands still and a stun takes on. **Primal Bite**: 300% every
  6 s, an elite or a boss in reach first.
- **Lacerate** puts a stacking bleed (10% a second a stack, 15 s, 5
  stacks) on every enemy Swipe hits; **Maul** answers every third Swipe
  with 300% at an elite or the nearest in reach.
- Talents: **Frenzied Regeneration** (each finisher heals the tower 3%
  of its maximum health), **Rend and Tear** (+20% melee damage to
  bleeding enemies), **Blood Frenzy** (a builder crit gives a second
  point), **Furor** (a 70% Swipe to the 6 nearest within 16 as Bear Form
  starts, 2 points as Cat Form comes back).
- Tree-gated: **Shred** (node 7: 135% every 5 s at the nearest in reach,
  225% at a rooted or stunned one, which it takes first) and **Bash**
  (node 8: every 30 s, a stun at a caster mid-cast in reach, else the
  healthiest in reach a stun takes on; with Brutal Impact on the card,
  Bash stuns 5 s, Pounce 1 s longer and Feral Charge comes back 4 s
  sooner).

### Restoration

- **Tree of Life** summons a treant every 8 s while fewer than 2 stand
  (40 health, 20 s of life, a 25% bite every second at the nearest
  enemy). A treant that wilts or falls blooms: 150% Nature to every enemy
  within 12 of it.
- **Force of Nature**: three treants every 30 s, of their own kind and
  cap.
- **Thorns**: each melee hit on the tower or a treant answers with 30%
  Nature.
- **Rejuvenation** seeds the ally (the tower or a treant) with the most
  enemies within 16 every 4 s; 12 s later the ally with the most enemies
  around it then blooms 150% within 16. **Wild Growth**: every 10 s, 100%
  within 16 of each of the 3 allies with the most enemies around them.
  **Swiftmend**: every 8 s, 200% within 16 of the best one.
- Talents: **Naturalist** (+15% pet damage, 3 picks), **Gift of Nature**
  (+30% bloom damage, 3 picks), **Living Spirit** (treants +40% health,
  +25% life), **Earthmother** (heals over time 33% faster),
  **Nature's Swiftness** (a bloom's hit roots every enemy within 12 of
  its target for 3 s, every 20 s at most).
- Tree-gated: **Lifebloom** (node 12: a stack every 6 s; the third
  blooms 300% within 16 of the tower) and **Efflorescence** (node 14:
  every 15 s, 8 s of 30% a second within 14 of the treant with the most
  enemies around it).

## Tree

Root + 5 nodes per branch, costs 1, 2, 2, 3, 3; the placeable node 16
(cost 2) opens after any ultimate.

| Node | Balance | Feral | Restoration |
| --- | --- | --- | --- |
| 1st (ultimate) | 1 Hurricane | 6 Berserk | 11 Tranquility |
| 2nd | 2 Sunfire (card) | 7 Shred (card) | 12 Lifebloom (card) |
| 3rd | 3 Starfall (card) | 8 Bash (card) | 13 Grove Guardians |
| 4th | 4 Lunar Eclipse | 9 Shifting Power | 14 Efflorescence (card) |
| 5th | 5 Eye of the Storm | 10 Berserk Mastery | 15 Improved Tranquility |

- **Hurricane** (1): a Field pulse every second for 10 s, 200% of Wrath
  at its rank on every enemy, attacks 20% slower for 25 ticks.
- **Lunar Eclipse** (4): each Starfire gives the next 2 Wraths +30%
  crit (a buff with 2 charges spent by Wrath).
- **Eye of the Storm** (5): Hurricane lasts 15 s and slows what it hits
  by 30%.
- **Berserk** (6): for 15 s, Primal Bite at its rank (rank 1 when not
  owned) at the 3 nearest within 16 every second; builders are a sure
  crit and give a second point.
- **Shifting Power** (9): each change of form makes Primal Bite ready.
- **Berserk Mastery** (10): Berserk lasts 20 s and its bites take up to
  5 enemies.
- **Tranquility** (11): for 10 s, every 2 s, 150% of Wrath within 16 of
  the tower and of every treant with an enemy near; a treant sprouts
  every 2 s while fewer than 2 of its kind stand.
- **Grove Guardians** (13): every treant summoned from then on taunts
  the enemies within 16 for 20 s as it arrives; treants standing when
  the node is taken keep their abilities until they go.
- **Improved Tranquility** (15): Tranquility lasts 14 s, 7 pulses, and
  each pulse also roots for 1 s.

## Balance numbers

Measured headless at keystone 1, 30 seeds per picker
(`tools/balance.lua`), and with `tools/bossalone.lua`:

| Picker | Keystone 1 | Keystone 5 |
| --- | --- | --- |
| greedy | 100% | 0%, wave 14.3 |
| balance | 87% | 0%, wave 14.6 |
| feral | 80% | 0%, wave 13.8 |
| restoration | 97% | 0%, wave 16.8 |
| always Skip | 0%, dies at waves 12-13 (mean 12.6) | 0%, wave 10.0 |

- Greedy and always-Skip both take Moonkin Form, the first starter in
  card order.
- Boss alone, against the real tower: Balance margin 1.70 (time x0.91
  the reference), Feral 1.76 (x0.88), Restoration 1.70 (x0.70); median
  1.70. No family needed a scaler. The boss-alone build leaves out
  Thorns (retaliation).
- Share of the damage Wrath deals in normal play at keystone 1 (10 seeds
  per picker): about 17% for greedy, 16% for Balance, 53% for Feral,
  49% for Restoration. Feral's melee reaches 20 while a third of the
  roster stops at 45, so Wrath carries it at range.
- The tick at 500 entities: about 0.55 ms headless, 1.25 times the
  Shaman's.
- Every non-tree ability fires in greedy and family runs at keystone 1;
  with the tree owned, the node cards, the ultimates and their parts
  fire too. Nature's Grasp fires on player input only.

## Implementation defaults

Choices the 1.x spells leave open, as the content makes them:

- Combo points stay through forms, kills and waves; Eclipse charges go
  15 s after the last one gained.
- Bear Form comes on at 4 enemies within 16 and holds while 3 stand
  there; each form holds at least 2 s (a 2 s lock after each shift).
- Starfire, Moonfire and Insect Swarm take the biggest enemy (an elite
  or a boss first); Sunfire takes the densest pack; Starfall's stars
  fall at random.
- Entangling Roots takes a melee enemy still walking, then any walker,
  then the nearest enemy 20 or more out; Pounce takes the farthest
  standing enemy a stun takes on.
- Rip takes only an elite or a boss without its bleed; Ferocious Bite
  takes the healthiest enemy in reach; Maul and Primal Bite an elite or
  a boss first.
- Tree of Life refills its treants to 2 every 8 s; Tranquility's sprouts
  refill to 2 of their own kind; Force of Nature's three come every 30 s
  whatever stands.
- Rejuvenation, Wild Growth, Swiftmend and Tranquility pick the allies
  with the most enemies within 16 and wait while none has one;
  Efflorescence picks among the treants alone.
- Nature's Swiftness fires at most once every 20 s.

## Departures from the 1.x spells

- **Moonkin Form casts Starfire.** A spell card adds an ability, and a
  form of mods alone would leave Balance's signature spell a separate
  draft. Moonkin Form keeps the 1.x form's armour (+30 Armor) and adds
  +20% spell damage; Eclipse and Improved Starfire need it.
- **The forms are starters, not stances.** The tower takes one form for
  the whole run; Bear Form is the one shift, automatic, inside Cat Form.
  Combo points stay through the shift.
- **Bear Form** gives 25% less damage taken rather than armour: a buff
  cannot add Armor.
- **Frenzied Regeneration** turns combo points into health, 3% of the
  tower's maximum a finisher, rather than rage into health in Bear Form.
- **Brutal Impact** rides on the Bash card: its duration modifier on
  Pounce also lengthens Pounce's bleed (18 s to 27 s), since a duration
  modifier stretches both control and status.
- **Berserk** gives every builder a sure crit and a second point; a
  form's minimum time stays 2 s.
- **Blooms damage enemies; none heals an ally.** Treants, Rejuvenation,
  Wild Growth, Swiftmend, Lifebloom, Efflorescence and Tranquility deal
  Nature damage around the allies they would heal. Rejuvenation blooms
  at the ally with the most enemies when it ripens, not the one it
  seeded. Swiftmend consumes no heal over time.
- **Treants** carry no taunt of their own: with one, Restoration's
  treants held the boss and the tower lost almost no health to it.
  Grove Guardians gives the taunt as a node.
- **Wild Growth** takes 3 allies, not 5, and **Swiftmend** deals 200%:
  with the boss in every ally's area, 5 areas hit it five times.
- **Improved Tranquility** gives 7 pulses over 14 s.
- **Typhoon** is a pool card of the Balance family, not a tree node.
- **Moonfire and Insect Swarm** hit 5 enemies, and Moonfire comes back
  every 8 s: a single-target damage over time left Balance with no
  answer to swarms.
- **Thorns** answers the attacker for 30% Nature, the tower's and the
  treants' melee hits alike.
- **Nature's Grasp** is a placeable thicket, not a buff on the tower.
- **Where the cards come from.** Forever's own druid spells and talents:
  Berserk, Wild Growth, Primal Bite, Lacerate, Shifting Power, Genesis,
  Gift of the Earthmother, Living Spirit and Rend and Tear. The rune
  spells both clients' data holds: Eclipse, Sunfire, Starfall,
  Lifebloom, Efflorescence, Force of Nature and Tree of Life. From later
  expansions, with no 1.x or Forever counterpart: Typhoon (a knockback
  for Balance) and Grove Guardians (the treants' taunt). Lunar Eclipse,
  Eye of the Storm and Berserk Mastery are the tree's own nodes. Every
  other card is a 1.x spell or talent.

## Statuses on one enemy

An enemy holds six status entries; a stack adds no entry. Balance can
put four on one enemy (Moonfire, Insect Swarm, Entangling Roots,
Sunfire), Feral four (Rake, Rip, Pounce, Lacerate). The tough run, which
owns every card, sees no eviction.

## Open questions

- Feral's melee reaches 20, and Wrath deals about half of its damage:
  enemies that stop at 45 are out of its reach.
- At keystone 5 no picker wins (waves 13.8-16.8 on average).
- Restoration kills the boss at x0.70 the reference time, near the
  spread's lower bound (x0.67).
- Moonkin Form owns Starfire; a separate Starfire card would free the
  starter for the form alone.
- Typhoon and Grove Guardians have no 1.x or Forever counterpart.
