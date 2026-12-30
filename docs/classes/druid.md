# Druid

The Druid's class content (`Content/Druid.lua`, strings in
`Locales/enUS_Druid.lua`, tests in `tests/classes/druid.lua`): a leather
tower that casts Wrath, takes one of three starters at the start of a
run and builds around it: Moonkin Form's Starfire and damage over time,
Feral's combo points in Cat Form with a Bear Form that comes on in a
crowd, or Tree of Life's treants, which hold what they bite and bloom
where they fall. It runs on the shared neutral cards and on the roster
of the murlocs, the Scourge, the Defias, the gnolls and kobolds, the
ogres and the demons, two families a run (`Content/Roster.lua`) with its
rules, every enemy of which ends in contact with the tower. This page
holds its kit, its three families, its tree, the numbers its balance
rests on, and where the content departs from the 1.x spells or
simplifies them.

## Kit

- Unit 60 (one rank-1 Wrath). Tower 1225 health, Armor 30 (leather),
  six spell slots, the form's starter among them. Ids from block 9.
- **Base attacks.** Balance and Restoration cast **Wrath**, the kit card
  5176: 100% Nature at the nearest enemy within 60 once a second.
  Feral's is **Claw** in Cat Form (90% at the nearest within 20), and
  **Swipe** in Bear Form (70% to the 6 nearest within 16). A form casts
  nothing: from the first enemy on, Cat Form holds a buff for the rest
  of the run that keeps Wrath back, and with nothing within 20 a Feral
  tower waits. Wrath's Rank cards raise the base attack, Wrath or Claw
  (Claw reads Wrath's rank), and Hurricane and Tranquility read its
  rank. In a Feral run the kit card and its Rank cards read as Claw (see
  Card text and ability rows). The kit card has no family.
- **A node ultimate is the one cast a form makes.** A Feral run whose
  tree holds Hurricane or Tranquility as its ultimate casts it in Cat or
  Bear Form when the player calls it: the ultimate is the player's own
  call, and a form that refused it would leave the run's ultimate dead.
  No other spell fires in a form; a test plays whole Feral runs and
  counts none.
- **Ring clear by wave 3.** Balance: Moonkin Form's Typhoon (70% within
  20, thrown 25 back, every 7 s). Feral: Bear Form's Swipe, which comes
  on by itself once 4 enemies stand within 16. Restoration: the
  starter's treants hold the packs out at the ring and bloom where
  they fall, and the drafted Rejuvenation, Wild Growth and Swiftmend are
  areas within 16 of the tower when it holds the most enemies.
- **The cast bar.** (The simulation's action lane; the board draws no bar
  for it.) Wrath, Starfire, Claw, Ferocious Bite, Rip and
  Swipe share one lane with a 1 s global cooldown (`gcd = 20`). Each
  takes the lane in its priority order (an Eclipse Starfire, Starfire,
  Rip, Ferocious Bite, the form's swing, Wrath last), and Starfire and
  Swipe hold it longer than a second (`busy`). The other spells fire
  beside the lane.
- **Feral Charge** is the interrupt: every 12 s, the casting enemy
  within 60 takes 75%, its cast stops, its cast cooldown starts over (4
  to 12 s on the roster, which outlasts the row's 3 s lockout), and it is
  rooted for 4 s. A boss is only interrupted. Every cast the
  roster starts on its way in (from 50 to 58 out) is within its reach.
  It fires only at a caster mid-cast: with none, it waits, and its 75%
  lands on the casters it stops alone. The 12 s cooldown is what limits
  it.
- **Bear Form's shift and hold** are kit abilities, named Bear Form on
  the tower's ability rows. Both wait on Cat Form's hold, so only Cat
  Form shifts.
- **Nature's Grasp** is the placeable, opened by the root node 16: a
  thicket for 16 s, every 60 s, at a clicked point within 80. Every 2 s
  it deals 50% of the unit to every enemy within 16 and roots each one a
  root takes on for 1.5 s. A boss takes the damage; the shared rules
  never root it.
- **The starters**, Moonkin Form, Feral and Tree of Life, exclude one
  another: once a run holds one, the draft never offers the other two.
- Counters: combo points (9501, 0 to 5, Cat Form's: kept through kills
  and waves, dropped as Bear Form starts, none in Bear Form), Eclipse
  charges (9502, 0 to 4, all lost 15 s after the last gain), Swipes
  toward Maul (9503, dropped as Cat Form comes back) and Lifebloom's
  stacks (9504).

## Families

| Family | Starter | Ultimate (node) |
| --- | --- | --- |
| Balance | Moonkin Form | Hurricane: 10 s of 200% of Wrath on every enemy each second, their attacks 20% slower (1) |
| Feral | Feral (Cat Form, Bear Form in a crowd) | Berserk: 15 s of Primal Bite at the 3 nearest within 16 each second, builders a sure crit and a second point (6) |
| Restoration | Tree of Life | Tranquility: 10 s of blooms every 2 s at the tower and each treant with an enemy near, and treants that sprout (11) |

### Balance

- **Moonkin Form**: +30 Armor, +20% spell damage and +5% spell crit, and
  it casts **Starfire**: 200% Arcane at the biggest enemy within 60 (an
  elite or a boss first, the healthiest otherwise) every 5 s, holding
  the cast bar 2 s, and **Typhoon**: every 7 s, 70% to every enemy
  within 20, thrown 25 back and slowed by half for 3 s. Its Rank cards
  raise Starfire 75% a rank (650% at IV) and Typhoon 65% (207% at IV).
- **Moonfire** (100% and 30% a second for 12 s) and **Insect Swarm**
  (25% a second for 12 s, its carrier dealing 10% less) each hit the
  biggest enemy and the 4 enemies nearest it within 12, every 8 s.
- **Entangling Roots**: every 15 s, a 15 s root and 15% a second for
  15 s on the nearest enemy still walking toward the tower that a root
  takes on, 20 or more out; then the nearest enemy 20 or more out, for
  the damage alone.
- Talents: **Eclipse** (each Wrath that lands stores a charge, 4 at
  most; a charge makes the next Starfire 240% in 1.25 s, ahead of every
  other cast, 75% more a rank of Moonkin Form), **Nature's Grace** (a
  crit from a direct spell makes the next 3 s of casts 20% faster),
  **Improved Starfire** (15% of Starfire
  hits stun 3 s), **Genesis** (+25% periodic damage), **Vengeance**
  (+50% spell crit damage), **Overgrowth** (Roots three times as often,
  so three enemies rooted at once, and its damage doubled).
- Tree-gated: **Sunfire** (node 2: every 8 s, 100% and 10% a second for
  12 s on the densest pack's target and every enemy within 10 of it) and
  **Starfall** (node 3: every 30 s, 10 s of stars, two a second, each
  100% at a random enemy within 60 and 40% within 8 of it).

### Feral

- **Feral**, the starter (card 768, Cat Form's icon): a cat alone, a
  bear in a crowd. The tower takes Cat Form as the first enemy comes and
  Bear Form in a crowd (below). +30% melee damage (the strikes and the
  bleeds they put), +30% tower health, and three swings on the cast bar
  while an enemy stands within 20: **Claw** (90% at Wrath's rank, a
  combo point), **Ferocious Bite** (150% a point, from three points, all
  spent, 750% at five, at the healthiest enemy in reach) and, in Bear
  Form, **Swipe** (70% to the 6 nearest within 16, holding the cast bar
  1.5 s). **Maul** answers every third Swipe of one Bear Form with 300%
  at an elite or the nearest in reach. No Wrath: with no enemy in reach
  the cast bar waits. The card's face reads "no casts", and the kit card
  reads as Claw, since Wrath's Rank cards raise it; Feral's own Rank
  cards raise Bite, Swipe and Maul, and its note names them ("Bite
  150%/pt; Bear: 70% Swipe, Maul").
  The draft never offers Feral the other families' cards that cast,
  or that raise casts alone: Moonfire, Insect Swarm, Entangling Roots,
  Nature's Grace, Vengeance, Sunfire, Starfall, Force of Nature,
  Rejuvenation, Wild Growth, Swiftmend, Lifebloom and Efflorescence.
- **Bear Form** is automatic: it comes on once 4 enemies stand within
  16, holds while 3 do, and gives 25% less damage taken. The hold is
  read as the form is half a second from its end, every 1.5 s, and the
  shift and the hold fire ahead of the swing, so that on a tick they
  share the model plays the swing. Each form holds at least 2 s. In
  Bear Form the Cat Form strikes (Claw, Bite, Rake, Rip, Shred) wait.
- **A shift drops what the form built**, as a 1.x shift does: as Bear
  Form starts the combo points go to 0, and as Cat Form comes back so
  do the Swipes toward Maul. Bear Form holds no point: Pounce, Primal
  Bite and Berserk's bites still fire in it, and their points (Blood
  Frenzy's and Berserk's second one included) are spent at once, as is
  Furor's gain at a wave start. The tick Bear Form ends is Cat Form's,
  for these spends as for the ability gates: Cat Form comes back with
  what every builder gains on it (a Claw, a Rake, a Pounce, a Primal
  Bite) and with Furor's gain at a wave that starts on it, plus Furor's
  2 points for the shift. The shift back fires on an empty field
  too, so every return drops the Swipes, starts the 2 s lock and gives
  Furor's points. Bleeds stay on their enemies. The pips on the tower
  show the drop on the tick of the shift.
- Every builder that fires in Cat Form gives a point: Claw, Rake,
  Pounce, Primal Bite, Shred, Berserk's bites.
- **Rake**: every 6 s, 50% and a bleed of 30% a second for 9 s, an enemy
  in reach without it first. **Rip**: every point from three into a bleed
  of 30% a second each for 12 s (150% a second at five) on the healthiest
  enemy in reach without one, an elite or a boss first; Ferocious Bite
  takes the points once every enemy in reach bleeds from it.
  **Pounce**, a leap: every 6 s, a 2 s
  stun and a bleed of 30% a second for 18 s on an enemy on its way in,
  25 to 60 out, that a stun takes on: a caster mid-cast first (the stun
  stops its cast), then a caster, then the healthiest. **Primal Bite**:
  300% every 6 s, an elite or a boss in reach first.
- **Lacerate** is Bear Form's, on Swipe: a stacking bleed (10% a second
  a stack, 15 s, 5 stacks) on each enemy a Swipe hits.
- Talents: **Frenzied Regeneration** (each finisher heals the tower 3%
  of its maximum health), **Rend and Tear** (+20% melee damage to
  bleeding enemies), **Blood Frenzy** (a builder crit gives a second
  point), **Furor** (2 points as Cat Form comes back and as each wave
  starts in Cat Form, and a 70% Swipe to the 6 nearest within 16 as Bear
  Form starts).
- Tree-gated: **Shred** (node 7: 135% every 5 s at the nearest in reach,
  225% at a rooted or stunned one, which it takes first) and **Bash**
  (node 8: every 30 s, a stun at a caster mid-cast in reach, else the
  healthiest in reach a stun takes on; with Brutal Impact on the card,
  Bash stuns 5 s, Pounce 1 s longer and Feral Charge comes back 4 s
  sooner).

### Restoration

- **Tree of Life**: +105% tower health, and it summons a treant every
  8 s while fewer than 2 stand
  (40 health, 20 s of life, a 25% bite every second at the nearest
  enemy). A treant holds the enemies it bites while it stands: a held
  enemy walks to it and fights it.
  A boss is bitten but never held. A treant that wilts or falls blooms:
  150% Nature to every enemy within 12 of it.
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
  at its rank on every enemy, attacks 20% slower for 25 ticks (10% on a
  boss).
- **Lunar Eclipse** (4): each Starfire gives the next 2 Wraths +30%
  crit (a buff with 2 charges spent by Wrath).
- **Eye of the Storm** (5): Hurricane lasts 15 s and slows what it hits
  by 30%.
- **Berserk** (6): for 15 s, Primal Bite at its rank (rank 1 when not
  owned) at the 3 nearest within 16 every second; builders are a sure
  crit and give a second point, in Cat Form.
- **Shifting Power** (9): each change of form makes Primal Bite ready.
- **Berserk Mastery** (10): Berserk lasts 20 s and its bites take up to
  5 enemies.
- **Tranquility** (11): for 10 s, every 2 s, 150% of Wrath at its rank
  within 16 of the tower and of every treant with an enemy near; a
  treant sprouts every 2 s, 1 of its kind at most.
- **Grove Guardians** (13): every treant summoned from then on taunts
  the 3 nearest enemies within 16 for 20 s as it arrives, a boss for
  3 s; treants standing when the node is taken keep their abilities
  until they go.
- **Improved Tranquility** (15): Tranquility lasts 14 s, 7 pulses, and
  each pulse also roots for 1 s.
- Tranquility's pulses are blooms: Gift of Nature raises them and
  Nature's Swiftness hears them, once every 20 s at most.

## Card text and ability rows

- Every card face and note is 36 characters at most, the limit a class
  test holds for every card string, the Rank cards' names, the node names
  and the ability rows' own names. The limit keeps each inside one line
  of the draft, with room for wide letters; the client cuts a longer line
  short, and the card's tooltip shows it in full. A node's face is the tree
  tooltip's text, which wraps, and keeps its length. A Rank card's line
  is made from the data, and UI tests hold it to 42 characters and measure
  it against the card with the letter widths read in the game.
- The face test builds every card face and note from the data, and fails
  on a card string it does not build. Where a face has no room, a note
  carries the rest: Eclipse's Starfire, Rip's target, Pounce's leap and
  Cat Form point, Nature's Swiftness's 20 s. The
  numbers no card string carries (Ferocious Bite's and Rip's three
  points, Swipe's 6 within 16, Maul's 300% every third Swipe, Bear
  Form's 4 and 3 within 16, Typhoon's 20 and Rejuvenation's 16) stand on
  this page, and a class test reads them here from the data.
- **The kit card reads as Claw in a Feral run.** While Feral is owned,
  the kit card 5176 and its Rank cards read as the base attack they
  rank: the name Claw, Claw's icon (132140), the face "90% within 20
  every 1 s, +1 point" and the note "Each rank +35% Claw, 185% at IV"
  (`Content.cardLook`, strings `LOOK_DRUID_5176`), in the draft and its
  tooltips. A Rank card's line gives Claw's numbers in the face's place.
  Its id, numbers and ranks stay Wrath's card's. Balance and
  Restoration, and a run before its starter, read Wrath, a card with no
  note. A UI test plays
  a whole Feral run on the mock client and finds no "Wrath" in any text
  it shows.
- The ability rows above the tower name an ability after the card that
  lists it (`UI/Labels.lua`), unless `Content.towerAbility` gives it a
  name and icon of its own. The starters' spells have their own:
  - Feral: Claw, Ferocious Bite, Swipe and Maul read their names, the
    shift back to Cat Form and Cat Form's hold read Cat Form, each with
    its spell's icon. No row reads Feral. Bear Form's shift and hold, kit
    abilities, read Bear Form, and Feral Charge its own name.
  - Moonkin Form: Starfire and Eclipse Starfire read their names, with
    Starfire's icon, and Typhoon its own, with the later expansions'
    Typhoon icon. No row reads Moonkin Form.
  - Tree of Life: the summon and the bloom read Tree of Life. Neither is
    a spell of its own in the client's data, so neither has a name or an
    icon apart from the starter's.
- Every other ability reads the card, tree node or placeable that lists
  it, with its icon: Rake, Rip, Pounce, Lacerate, Primal Bite, Shred and
  Bash their cards; Improved Starfire's stun reads Improved
  Starfire, Furor's Swipe Furor, Berserk's call and bites Berserk, and
  the placeable's thicket Nature's Grasp. Wrath, the base attack, the
  thicket's pulse and the treants' swings have no row.
- A class test holds every Druid ability's row, its name and icon, or
  that it has none. Others play three Feral runs with Berserk called
  once a boss stands, on the tougher Feral tower of the Feral feel gate
  (see Balance numbers), and a Moonkin Form run with Eclipse: no row
  reads Feral or Moonkin Form.

## Balance numbers

These readings were taken before keystone 1 was eased to 90% of the
ladder's enemy strength (rules version 44) and are held to the ladder's
limits. The nine classes' readings on the eased level are in
[classes.md](../classes.md#the-balance-gate).

Keystone 1, no tree nodes, nothing bought, on the roster.

The balance gate ([classes.md](../classes.md#the-balance-gate),
`tools/gate.sh druid <outdir>`) on its default windows: the rows read on
i = 23001-23240 (the scripts on its first 120), the value picker's table
learned from 1920 random runs on i = 21001-22920, the spread table from
1920 on i = 30001-31920. Wins of 240:

| Row | Reads | Wins |
| --- | --- | --- |
| G1 careless | random | 0 (0.0%) |
| G2 value picker | value: table, spread table, mean | 87 (36.2%), 98 (40.8%), mean 38.5% |
| G3 themes | value with Moonkin Form, Feral, Tree of Life forced | 87 (36.2%), 89 (37.1%), 90 (37.5%) |
| G4 floor | always Skip | 0: every loss on waves 8-14, the median on 11.5 |
| G5 scripts and rules, of 120 | balance, feral, restoration, greedy, breadth | 0, 0, 3, 0, 9 |
| G6 no prescribed build | the 266 wins of the value picker and the forced starters | 253 distinct card sets (95.1%), mean Jaccard 0.33, 128 (48.1%) with two cards or more of another family; 86 of the 87 wins opened by Moonkin Form (98.9%) |
| G7 forced starters | each at most 50% | 36.2%, 37.1%, 37.5% |

- Every row passes on this window, and the mean of the two tables,
  38.5%, is within 35-45%; the two tables lie 4.6 points apart. G8
  prints "not read": 53 to 66 runs a threat. The class is placed on the
  wide windows (below).
- G6's third part, two cards or more of another family in 90% of the
  wins, reads 48.1% on all the wins. A form is a family by
  construction. Moonkin Form's wins hold them in 86 of 87; Tree of
  Life's in 42 of 90, since its wins are a Restoration build (its heals,
  its treants and the form's health); Feral's in 0 of 89, since Cat Form
  casts nothing and the draft keeps the other families' casting cards
  from it. The part is held on Moonkin Form's wins alone, the class's
  `gate` test option (`crossOn = { 1 }`), and the tool's G6 line reads
  pass under it on this window. What it protects holds on the class: no
  script written in advance wins (G5), and sets that cross families win
  under two forms.
- Each form's tower: Moonkin Form 1225 health at Armor 60, Feral 1592
  at Armor 30, Tree of Life 2511 at Armor 30. Each form is placed by its
  own health: the tower's sets Moonkin Form, the Feral card's bonus
  Feral, the Tree of Life card's bonus Tree of Life, since no opener can
  draft another's form.
- The value picker opens Moonkin Form in every run, so its G2 row and
  the forced Moonkin Form row are the same runs. Its wave picks fall
  29.1% in the starter's family, 47.3% in another family, 21.5% on
  neutral cards and 2.1% on kit Rank cards; the random picker's 53.6%,
  26.1%, 17.5% and 2.9%. It takes what the starter family's script would
  take in 23.8% of its wave drafts, the random picker in 33.6%.
- Health after waves 3, 6 and 9 (a run ended before counts 0): always
  Skip 88.1%, 67.3%, 46.0%; random 87.5%, 70.7%, 57.7%; the value picker
  89.2%, 78.5%, 71.0%. The random picker's losses end on wave 15 at the
  median, the value picker's on 20.
- Cards in at least 80% of the value picker's wins under every starter:
  none. Under Moonkin Form: Swiftmend, Mol'dar's Moxie, Eclipse,
  Moonfire; under Feral: Rend and Tear, Primal Bite, Furor, Mol'dar's
  Moxie, Frenzied Regeneration, Pounce; under Tree of Life:
  Rejuvenation, Earthmother, Force of Nature.
- The value picker drafts by a table of what each card was worth to
  random runs, so a player who knows the cards may win more.

**Placement.** The class is placed on the wide windows
([classes.md](../classes.md#the-balance-gate)) by its mean, and three
of its rows read outside a bound there. `tools/gate.sh druid <outdir>
report=101001 n=1920 learn=103001 runs=3840 spread=107001` reads the
value picker at 878 and 734 wins of 1920 for its two tables (45.7% and
38.2%, mean 42.0%), the forced forms at 45.7% (Moonkin Form), 48.8%
(Feral) and 51.4% (Tree of Life), and G8's cells (value, both tables)
at 54.4% on Swarms, 28.0% on Casters, 45.0% on Zombies and 40.3% on
Brutes. The same command with `report=161001` reads a mean of 43.2%,
the forms at 46.9%, 50.4% and 50.5%, Swarms 57.4%, Casters 24.4% and
Brutes 44.0%; with `report=171001`, a mean of 43.5%, the forms at
46.1%, 50.8% and 49.2%, Swarms 59.4%, Casters 23.5% and Brutes 45.8%.

- G7 fails on each of the three windows, by 0.4 to 1.4 points: Tree of
  Life on the first, Feral and Tree of Life on the second, Feral on the
  third. The three forms sit at the 50% line.
- The Casters cell reads under G8's floor of 25% on the second and third
  windows, and the G8 line reads fail there.
- G6 fails on each of the three windows by its distinct-set part: 2135
  distinct card sets of 2800 wins (76.2%), 2220 of 2838 (78.2%) and 2158
  of 2806 (76.9%), under 95%. Its cross-family part, held on Moonkin
  Form's wins, passes on each (878 of 878, 899 of 900, 885 of 885).
- G8's line on the starters reads, on all three windows, each form the
  best or within 5 points of the best on some threat, and none the best
  on every threat: Moonkin Form leads on Swarms, Feral on Casters, Tree
  of Life on Zombies.

### Runs

`tools/feel.lua` on 20 seeds (i = 1-20):

| Picker | Wins, i = 1-20 | Mean wave | Alive mean / max | Damage taken a run |
| --- | --- | --- | --- | --- |
| greedy | 0% | 15.8 | 23.6 / 115 | 1237 |
| balance | 0% | 15.2 | 23.0 / 107 | 1249 |
| feral | 5% | 12.1 | 19.8 / 93 | 1907 |
| restoration | 5% | 15.9 | 20.6 / 107 | 2513 |

- The greedy and always-Skip pickers take the first starter in card
  order, Moonkin Form.
- A family script loses nearly every run: it takes its family's cards
  in card order, whatever they are worth.
- Every roster enemy ends in contact, and most hit for 2 to 4; a hit
  of 2 costs 1 whatever the Armor or Bear Form's 25% less taken, so the
  tower's health is what the waves wear down, and the end bosses decide
  the run. A Skip heals nothing on the roster's rules.
- What drafting is worth: a tower that skips every draft keeps Moonkin
  Form's rank-I Starfire and Typhoon. Typhoon holds the swarm, but Ras
  Frostwhisper (wave 10; Gilnid where the Defias hold the heavy half,
  Hamhock where the ogres do, Lord Banehollow where the demons do) and
  the waves after him wear the tower down, and the run ends on wave 11
  or 12 (11 in 52 of i = 1-100, 12 in 48, `tools/balance.lua skip,random
  1 100 DRUID`), where 68 of the random picker's 100 runs reach wave 12
  or later. Moonkin Form's casts start low and climb steeply with their
  Rank cards, so the draft's ranks carry Balance through the end boss.
  The suite's gate runs at keystone 1: always-Skip loses each of its 8
  seeds, on waves 11 to 13; the random picker wins 9 of the first 60,
  at most 21 (`randomGate`).
- Each family's ring clear kills a wave-1 forager (28 health at +1) and a
  wave-1 skeleton (34 health, Armor 25) in one rank-1 hit: Typhoon deals
  50 (40 through the skeleton's Armor), Swipe 54 (43), the bloom 90 (72).
- Feel (`tools/feel.lua`, the family pickers, i = 1-20):

| | Balance | Feral | Restoration |
| --- | --- | --- | --- |
| Damage on ordinary enemies within 28 | 77% | 95% | 72% |
| Ordinary deaths within 28 | 87% | 98% | 78% |
| Ticks with 3+ within 28 | 58% | 55% | 48% |
| Alive per tick: mean, max | 23.0, 107 | 19.8, 93 | 20.6, 107 |
| Damage taken a run | 1249 | 1907 | 2513 |
| Top sources | Typhoon 50%, Starfire 14%, Wrath 13%, Eclipse Starfire 10%, Moonfire 6% | Swipe 58%, Furor 9%, Claw 7%, Maul 7%, Bite 7% | Wrath 25%, treants' bites 21%, Thorns 14%, Swiftmend 11%, treants' blooms 10% |

- Feral's runs end near wave 12 on its tower (12.1 on average here),
  before the crowded waves the melee limits are about, and its alive
  mean reads 19.8, under even its alive limit of 22. Its feel gate plays
  a tougher Feral tower (`feelSets`): the class's set with the tower at
  1750 health and the Feral card's +100% health, a Feral tower of 3500,
  and nothing else changed. There Feral wins 50% of its runs
  (i = 1-20) and holds the melee limits: damage on ordinary enemies
  within 28 95.2%, ordinary deaths within 28 98.4%, ticks with 3+ within
  28 61.1%, every share by 21 points or more, and the alive mean 26.8
  (28.2 on 40 seeds, 27.7 on the gate's 8).
- Feral's alive limit is 22, under the melee role's 25. The alive mean
  is a count of enemies, not a share, and its limit sits 4 or more under
  the 20-seed reading (4.8 here). It also sits under nearly every draw
  of 8 seeds, so that a change to which seeds the gate reads does not
  cross it: over i = 1-100 the alive mean reads 29.1, and of 10,000
  draws of 8 of those seeds the lowest 1 in 100 read 23.05 or less.
- Balance holds the ranged limits with a far-death limit of 3%: its
  share beyond 28 is 13.2%, 10.2 points over on these 20 seeds (12.4%,
  9.4 over, on 40). Typhoon clears the ring and most of its kills fall
  there, and on a roster that ends in contact the default 60% is out of
  its reach. On 40 seeds Balance's far share clears its limit by less
  than the 10 points a share's limit is tuned to clear.
- Restoration has no feel gate. Its treants walk out and hold enemies
  where they meet them, and 22% of its kills fall beyond 28: too many
  for the melee role, too few for the ranged one, and its alive mean
  (20.6) is under the melee limit. It is a support family that fights
  through its allies, which neither role describes.
- Starfire, Moonfire and Insect Swarm take the biggest enemy (an elite
  or a boss first); Sunfire takes the densest pack; Starfall's stars
  fall at random.
- Entangling Roots takes the nearest walker a root takes on, then the
  nearest enemy 20 or more out; Pounce takes a caster mid-cast, then a
  caster, then the healthiest enemy 25 to 60 out, each one a stun takes
  on.
- Rip takes an elite or a boss without its bleed, then the healthiest
  enemy in reach without it; Ferocious Bite takes the healthiest enemy
  in reach; Maul and Primal Bite an elite or
  a boss first; Rake an enemy in reach without its bleed first.
- A treant walks 240 sub-units a tick, bites the nearest enemy in reach
  and holds it while the treant stands, unless it is a boss.
- Tree of Life refills its treants to 2 every 8 s; Force of Nature's
  three come every 30 s whatever stands; Tranquility's sprouts refill to
  1 of their own kind, so the grove holds 6 treants at most (2 + 3 + 1).
- Rejuvenation, Wild Growth, Swiftmend and Tranquility pick the allies
  with the most enemies within 16 and wait while none has one;
  Efflorescence picks among the treants alone.
- Nature's Swiftness fires at most once every 20 s.

## Departures from the 1.x spells

- **Moonkin Form casts Starfire.** A starter is a spell card with an
  ability, and a form of modifiers alone would leave Balance's signature
  spell a separate draft, so Starfire is no card of its own. Moonkin
  Form keeps the 1.x form's armour (+30 Armor, on the card's note) and
  adds +20% spell damage and +5% spell crit, standing for Moonkin Aura;
  Eclipse and Improved Starfire need it.
- **The forms are starters, not stances.** The tower takes one form for
  the whole run; Bear Form is the one shift, automatic, inside Cat Form.
- **Ferocious Bite and Rip from three points.** The 1.x finishers spend
  from one point, but a shift drops the points, and a Cat Form stretch
  between two crowds builds few. From three, a finisher waits for a
  stretch's points and spends them at once (Bite 150% a point, Rip 30%
  a second a point), rather than firing at every point.
- **Bear Form** gives 25% less damage taken rather than armour: a buff
  cannot add Armor.
- **Feral's +30%** stands for Cat Form's attack power: it raises the
  melee strikes and the bleeds they put. Its +30% health stands for the
  forms' survival in contact, where every Feral hit is taken: a Feral
  tower has 1592 health at Armor 30, beside the plate Warrior's 1955 at
  Armor 70, and takes 1907 a run in runs that end on wave 12.1 on
  average, where Balance takes 1249 over 15.2 waves (`tools/feel.lua`,
  i = 1-20).
- **A form casts nothing**: no Wrath in Cat or Bear Form, and the draft
  keeps the other families' casting cards from Feral. Wrath's Rank
  cards raise Claw instead, and in a Feral run the kit card reads as
  Claw. A node ultimate from another branch is the
  exception (see Kit).
- **Claw** deals 90%, near the 1.x Claw's weight beside Wrath.
- **Swipe** takes the 6 nearest, not 3: the roster's packs fill the
  ring, and Bear Form is Feral's ring clear.
- **Furor** gives its 2 points at each wave start in Cat Form as well as
  on the shift back to Cat Form, as the 1.x talent's energy comes with
  the shift into Cat Form a druid makes at each pull.
- **Pounce** comes every 6 s, and its bleed is the heavy one, 30% a
  second for 18 s, twice Rake's, as the 1.x Pounce Bleed outweighs Rake.
  With no stealth to open from, the cooldown is what paces it. It is a
  leap at an enemy on its way in, 25 to 60 out, the one MELEE attack
  of the tower's own that reaches past 28. It fires in Bear Form too, as
  Primal Bite does, and there gives no point.
- **Frenzied Regeneration** is an added card, Feral's one defensive
  pick: it turns combo points into health, 3% of the tower's maximum a
  finisher, rather than rage into health in Bear Form.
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
- **No Regrowth card**: Restoration's heals are Rejuvenation, Wild
  Growth, Swiftmend, Lifebloom and Tranquility, all of them blooms.
- **A treant never holds a boss**: with a hold on the boss,
  Restoration's treants keep it from the tower (`tools/bossalone.lua
  druid` then reads no health lost against any end boss, where
  Restoration's margin reads 14.95 against a heavy one and 11.62 against
  a light one as built). Grove Guardians' taunt reaches a boss, 3 s per
  treant.
- **Treants**: 40 health and a 25% bite, 2 at most from Tree of Life.
- **Tranquility** sprouts a treant each pulse up to 1 of its own, so
  that with Tree of Life's and Force of Nature's the grove stays at 6.
- **Wild Growth** takes 3 allies, not 5, and **Swiftmend** deals 200%:
  with the boss in every ally's area, 5 areas hit it five times.
- **Naturalist** is +15% a pick, 3 picks.
- **Moonfire and Insect Swarm** hit 5 enemies, and Moonfire comes back
  every 8 s: a single-target damage over time left Balance with no
  answer to swarms.
- **Typhoon** deals 70% every 7 s and comes with Moonkin Form, not as a
  card at 50% every 20 s: the roster's packs reach the ring every few
  seconds.
- **Starfire** deals 200% at rank I, not 350%, and Moonkin Form's casts
  gain 75% a rank (Typhoon 65%), not 35%: the casts start low and climb
  with their Rank cards, so the draft carries Balance. With Starfire at
  250% (Eclipse's Starfire 300%), the value picker that opens Moonkin
  Form wins 62 of i = 20001-20120, where it wins 46 at 200%, with the
  balance gate's value table for both (`tools/gate.lua play druid
  valueS<k> 20001 120 <outdir> table=<the default gate's
  DRUID-T1920-21001.txt>`, read with `tools/gate.lua summary`).
  Eclipse's Starfire keeps its 20% over Starfire (240%).
- **Tree of Life** gives the tower 105% more health, which the rune spell
  does not. The family's damage comes late, through its treants, so on a
  roster whose Skip heals nothing the bodies that reach the tower wear it
  down first: with a treant every 8 s, the value picker that opens Tree
  of Life wins none of i = 20001-20120 without the health, 1 with 30%
  more and 48 with 105%, with the same command and table for the
  three. It is the sturdiest form: 2511 health, against Feral's 1592
  and Moonkin Form's 1225.
- **Thorns** answers the attacker for 30% Nature, the tower's and the
  treants' melee hits alike.
- **Nature's Grasp** is a placeable thicket, not a buff on the tower; it
  deals a fixed 50% of the unit, whatever Wrath's rank.

## Borrowed from later expansions

- **Typhoon** (a knockback for Balance, cast by Moonkin Form) and
  **Grove Guardians** (the treants' taunt) have no 1.x or Forever
  counterpart.
- **Eclipse, Sunfire, Starfall, Lifebloom, Efflorescence, Force of
  Nature and Tree of Life** are rune spells both clients' data holds, not
  spells a 1.x druid learns: they give Balance its area spells and
  Restoration its grove.
- **Berserk, Wild Growth, Primal Bite, Lacerate, Shifting Power,
  Genesis, Gift of the Earthmother, Living Spirit and Rend and Tear** are
  the Forever client's own spells and talents, not later expansions'.
- Lunar Eclipse, Eye of the Storm and Berserk Mastery are the tree's own
  nodes. Every other card is a 1.x spell or talent.

## Statuses on one enemy

An enemy holds six status entries; a stack adds no entry. Balance can
put four on one enemy (Moonfire, Insect Swarm, Entangling Roots,
Sunfire), Feral four (Rake, Rip, Pounce, Lacerate). The tough run owns
every card; its step lets Wrath through Cat Form's hold for 3 s of every
15 s.
