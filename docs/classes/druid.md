# Druid

The Druid's class content (`Content/Druid.lua`, strings in
`Locales/enUS_Druid.lua`, tests in `tests/classes/druid.lua`): a leather
tower that casts Wrath, takes one of three forms at the start of a run
and builds around it: Moonkin Form's Starfire and damage over time, Cat
Form's combo points with a Bear Form that comes on in a crowd, or Tree of
Life's treants, which hold what they bite and bloom where they fall. It
runs on the shared rules and neutral cards and on the roster of the
Scourge and the murlocs (`Content/Roster.lua`), every enemy of which
ends in contact with the tower. This page holds its kit, its three families, its tree, the numbers its balance
rests on, and where the content departs from the 1.x spells or simplifies
them.

## Kit

- Unit 60 (one rank-1 Wrath). Tower 2000 health, Armor 30 (leather),
  six spell slots, the form's starter among them. Ids from block 9.
- **Base attacks.** Balance and Restoration cast **Wrath**, the kit card
  5176: 100% Nature at the nearest enemy within 60 once a second.
  Feral's is **Claw** in Cat Form (90% at the nearest within 20), and
  **Swipe** in Bear Form (70% to the 6 nearest within 16). A form casts
  nothing: from the first enemy on, Cat Form holds a buff that keeps
  Wrath back, and with nothing within 20 a Feral tower waits. Wrath's
  Rank cards raise the base attack, Wrath or Claw (Claw reads Wrath's
  rank, said on the kit card's note), and Hurricane and Tranquility read
  its rank. The kit card has no family.
- **Ring clear by wave 3.** Balance: Moonkin Form's Typhoon (100% within
  20, thrown 25 back, every 7 s). Feral: Bear Form's Swipe, which comes
  on by itself once 4 enemies stand within 16. Restoration: none from
  the starter; its treants hold the packs out at the ring, and the
  drafted Rejuvenation, Wild Growth and Swiftmend are areas within 16 of
  the tower when it holds the most enemies.
- **The cast bar.** Wrath, Starfire, Claw, Ferocious Bite, Rip and
  Swipe share one lane with a 1 s global cooldown (`gcd = 20`). Each
  takes the lane in its priority order (an Eclipse Starfire, Starfire,
  Rip, Ferocious Bite, the form's swing, Wrath last), and Starfire and
  Swipe hold it longer than a second (`busy`). The other spells fire
  beside the lane.
- **Feral Charge** is the interrupt: every 12 s, the casting enemy
  within 60 takes 75%, its cast stops, it cannot start another for 3 s,
  and it is rooted for 4 s. A boss is only interrupted. Every cast the
  roster starts on its way in (from 50 to 58 out) is within its reach;
  its 75% hit is its fallback damage.
- **Nature's Grasp** is the placeable, opened by the root node 16: a
  thicket for 16 s, every 60 s, at a clicked point within 80. Every 2 s
  it deals 50% of the unit to every enemy within 16 and roots each one a
  root takes on for 1.5 s. A boss takes the damage; the shared rules
  never root it.
- **The forms** are the three starters and exclude one another: once a
  run holds one, the draft never offers the other two.
- Counters: combo points (9501, 0 to 5, kept through forms, kills and
  waves), Eclipse charges (9502, 0 to 4, all lost 15 s after the last
  gain), Swipes toward Maul (9503) and Lifebloom's stacks (9504).

## Families

| Family | Starter | Ultimate (node) |
| --- | --- | --- |
| Balance | Moonkin Form | Hurricane: 10 s of 200% of Wrath on every enemy each second, their attacks 20% slower (1) |
| Feral | Cat Form | Berserk: 15 s of Primal Bite at the 3 nearest within 16 each second, builders a sure crit and a second point (6) |
| Restoration | Tree of Life | Tranquility: 10 s of blooms every 2 s at the tower and each treant with an enemy near, and treants that sprout (11) |

### Balance

- **Moonkin Form**: +30 Armor, +20% spell damage and +5% spell crit, and
  it casts
  **Starfire**: 350% Arcane at the biggest enemy within 60 (an elite or
  a boss first, the healthiest otherwise) every 5 s, holding the cast bar
  2 s, and **Typhoon**: every 7 s, 100% to every enemy within 20, thrown
  25 back and slowed by half for 3 s.
- **Moonfire** (100% and 30% a second for 12 s) and **Insect Swarm**
  (25% a second for 12 s, its carrier dealing 10% less) each hit the
  biggest enemy and the 4 enemies nearest it within 12, every 8 s.
- **Entangling Roots**: every 15 s, a 15 s root and 15% a second for
  15 s on the nearest enemy still walking toward the tower that a root
  takes on, 20 or more out; then the nearest enemy 20 or more out, for
  the damage alone.
- Talents: **Eclipse** (each Wrath that lands stores a charge, 4 at
  most; a charge makes the next Starfire 420% in 1.25 s, ahead of every
  other cast), **Nature's Grace** (a crit from a direct spell makes the
  next 3 s of casts 20% faster), **Improved Starfire** (15% of Starfire
  hits stun 3 s), **Genesis** (+25% periodic damage), **Vengeance**
  (+50% spell crit damage), **Overgrowth** (Roots three times as often,
  so three enemies rooted at once, and its damage doubled).
- Tree-gated: **Sunfire** (node 2: every 8 s, 100% and 10% a second for
  12 s on the densest pack's target and every enemy within 10 of it) and
  **Starfall** (node 3: every 30 s, 10 s of stars, two a second, each
  100% at a random enemy within 60 and 40% within 8 of it).

### Feral

- **Cat Form**: +30% melee damage (the strikes and the bleeds they
  put), +100% tower health, and three swings on the cast bar while an
  enemy stands within 20: **Claw** (90% at Wrath's rank, a combo point),
  **Ferocious Bite** (750% at five points, all spent, at the healthiest
  enemy in reach) and, in Bear Form, **Swipe** (70% to the 6 nearest
  within 16, holding the cast bar 1.5 s). No Wrath: with no enemy in
  reach the cast bar waits. The draft never offers Cat Form the other
  families' cards that cast, or that raise casts alone: Moonfire, Insect Swarm, Entangling Roots,
  Nature's Grace, Vengeance, Sunfire, Starfall, Force of Nature,
  Rejuvenation, Wild Growth, Swiftmend, Lifebloom and Efflorescence.
- **Bear Form** is automatic: it comes on once 4 enemies stand within
  16, holds while 3 do, and gives 25% less damage taken. Each form holds
  at least 2 s. In Bear Form the Cat Form strikes (Claw, Bite, Rake,
  Rip, Shred) wait.
- Every builder that fires gives a point: Claw, Rake, Pounce, Primal
  Bite, Shred, Berserk's bites.
- **Rake**: every 6 s, 50% and a bleed of 30% a second for 9 s, an enemy
  in reach without it first. **Rip**: five points into a bleed of 150% a
  second for 12 s on an elite or a boss in reach without one; Ferocious
  Bite takes the points otherwise. **Pounce**, a leap: every 6 s, a 2 s
  stun and a bleed of 30% a second for 18 s on an enemy on its way in,
  25 to 60 out, that a stun takes on: a caster mid-cast first (the stun
  stops its cast), then a caster, then the healthiest. **Primal Bite**:
  300% every 6 s, an elite or a boss in reach first.
- **Lacerate** and **Maul** are Bear Form's, on Swipe: Lacerate puts a
  stacking bleed (10% a second a stack, 15 s, 5 stacks) on each enemy a
  Swipe hits, and Maul answers every third Swipe with 300% at an elite or
  the nearest in reach.
- Talents: **Frenzied Regeneration** (each finisher heals the tower 3%
  of its maximum health), **Rend and Tear** (+20% melee damage to
  bleeding enemies), **Blood Frenzy** (a builder crit gives a second
  point), **Furor** (2 points as each wave starts and as Cat Form comes
  back, and a 70% Swipe to the 6 nearest within 16 as Bear Form starts).
- Tree-gated: **Shred** (node 7: 135% every 5 s at the nearest in reach,
  225% at a rooted or stunned one, which it takes first) and **Bash**
  (node 8: every 30 s, a stun at a caster mid-cast in reach, else the
  healthiest in reach a stun takes on; with Brutal Impact on the card,
  Bash stuns 5 s, Pounce 1 s longer and Feral Charge comes back 4 s
  sooner).

### Restoration

- **Tree of Life** summons a treant every 8 s while fewer than 2 stand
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
  crit and give a second point.
- **Shifting Power** (9): each change of form makes Primal Bite ready.
- **Berserk Mastery** (10): Berserk lasts 20 s and its bites take up to
  5 enemies.
- **Tranquility** (11): for 10 s, every 2 s, 150% of Wrath at its rank
  within 16 of the tower and of every treant with an enemy near; a
  treant sprouts every 2 s while fewer than 3 of its kind stand.
- **Grove Guardians** (13): every treant summoned from then on taunts
  every enemy within 16 for 20 s as it arrives, a boss for 3 s; treants
  standing when the node is taken keep their abilities until they go.
- **Improved Tranquility** (15): Tranquility lasts 14 s, 7 pulses, and
  each pulse also roots for 1 s.
- Tranquility's pulses are blooms: Gift of Nature raises them and
  Nature's Swiftness hears them, once every 20 s at most.

## Balance numbers

No tree nodes, on the roster, measured with `tools/balance.lua` (30
seeds), `tools/feel.lua` (20 seeds at keystone 1) and
`tools/bossalone.lua` (5 seeds):

| Picker | Keystone 1 | Keystone 3 (24 seeds) | Keystone 5 |
| --- | --- | --- | --- |
| greedy | 97% | 92% | 0%, wave 18.6 |
| balance | 87% | | 3%, wave 18.1 |
| feral | 70% | | 13%, wave 18.3 |
| restoration | 87% | | 0%, wave 15.5 |
| always Skip | 83%, every loss at wave 20 | 0%, every loss at wave 20 | 0%, wave 17.8 |

- The greedy and always-Skip pickers take the first starter in card
  order, Moonkin Form.
- Every roster enemy ends in contact, and most hit for 2 to 4; a hit
  of 2 costs 1 whatever the Armor or Bear Form's 25% less taken, so the
  tower's health is what the waves wear down. At 900 health every
  picker lost every run (waves 15 to 17); at 1400 Feral won 2 of 8.
- The draft's worth shows at the end bosses: at keystone 1 a tower that
  skips every draft outlives the twenty waves on 25 seeds of 30, at
  keystone 3 on none, so the skip gate runs at keystone 3.
- Feel at keystone 1 (`tools/feel.lua`, the family pickers):

| | Balance | Feral | Restoration |
| --- | --- | --- | --- |
| Damage on ordinary enemies within 28 | 77% | 96% | 61% |
| Ordinary deaths within 28 | 87% | 99% | 67% |
| Ticks with 3+ within 28 | 64% | 69% | 41% |
| Alive per tick: mean, p95, max | 26.7, 63, 112 | 32.5, 84, 189 | 21.2, 47, 93 |
| Damage taken a run | 1718 | 3920 | 1599 |
| Top sources | Typhoon 47%, Eclipse Starfire 13%, Starfire 13%, Wrath 10% | Swipe 67%, Bite 6%, Primal Bite 5%, Furor 4%, Maul 4% | treants' bites 24%, Wrath 22%, Thorns 17%, Swiftmend 11% |

- Feral holds the melee limits; Balance the ranged ones with a far-death
  limit of 3% (its share beyond 28 is 13%): Typhoon clears the ring and
  most of its kills fall there. Restoration fits neither role and has
  no gate.
- Claw deals under 4% of Feral's damage: once 4 enemies stand within 16
  the tower is in Bear Form, and on the roster that is most of a wave.
  Wrath fires in no Feral run.
- Boss alone at keystone 7, against the real tower (Cat Form's doubled
  health included): Ramstein, Balance margin 4.83 (time x0.79 the
  reference), Feral 4.76 (x0.98), Restoration 4.04 (x0.71); Aku'mai,
  Balance 5.42 (x0.75), Feral 5.03 (x0.97), Restoration 4.02 (x0.67).
  Every margin sits over the 2.6 band: the margin scales with the
  tower's health, which the waves need. No family needed a scaler. The
  boss-alone build leaves out Thorns (retaliation) and Frenzied
  Regeneration (defence).
- The tick at 500 entities: about 0.89 ms headless, 1.24 times the
  Shaman's.
- Every non-tree ability fires in greedy and family runs at keystone 1;
  with the tree owned, the node cards, the ultimates and their parts
  fire too. Nature's Grasp fires on player input only.

## Design decisions applied

- **Tree trim** (5 nodes per branch): Typhoon leaves the Balance branch
  and comes with Moonkin Form, Balance's ring clear.
- **The boss stays melee**: Feral's strikes and Restoration's treants
  and tower blooms rely on a boss that walks to the wall.
- **No single-target scaler**: every family passes the boss-alone
  measure without one, Restoration included (its tower-centred bloom of
  radius 16 and elite-first treants are not applied).
- **One-card simplifications**: Berserk keeps the 2 s form minimum;
  blooms deal damage and heal no ally; Rejuvenation blooms at the best
  ally when it ripens; Swiftmend consumes nothing; Improved Tranquility
  gives 7 pulses over 14 s.
- **Feral forms**: the tower shifts on its own, Bear Form at 4 enemies
  within 16 and Cat Form at 2 or fewer, with no change at 3; combo
  points and bleeds carry over; only Cat Form spends points.
- **Restoration kills with the grove**: treants that hold enemies, and
  blooms, with Thorns as support.
- **Tower**: leather Armor 30, and 2000 health against the roster's
  contact chip damage; Cat Form doubles it, since Feral takes every hit
  in contact.

## Implementation defaults

Choices the 1.x spells leave open, as the content makes them:

- Combo points stay through forms, kills and waves; Eclipse charges go
  15 s after the last one gained.
- Bear Form's crowd is counted within 16 of the tower's centre every
  half second; each form holds at least 2 s (a 2 s lock after each
  shift).
- Starfire, Moonfire and Insect Swarm take the biggest enemy (an elite
  or a boss first); Sunfire takes the densest pack; Starfall's stars
  fall at random.
- Entangling Roots takes the nearest walker a root takes on, then the
  nearest enemy 20 or more out; Pounce takes a caster mid-cast, then a
  caster, then the healthiest enemy 25 to 60 out, each one a stun takes
  on.
- Rip takes only an elite or a boss without its bleed; Ferocious Bite
  takes the healthiest enemy in reach; Maul and Primal Bite an elite or
  a boss first; Rake an enemy in reach without its bleed first.
- A treant walks 240 sub-units a tick, bites the nearest enemy in reach
  and holds it while the treant stands, unless it is a boss.
- Tree of Life refills its treants to 2 every 8 s; Force of Nature's
  three come every 30 s whatever stands; Tranquility's sprouts refill to
  3 of their own kind, so the grove holds 8 treants at most (2 + 3 + 3).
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
  Combo points stay through the shift.
- **Bear Form** gives 25% less damage taken rather than armour: a buff
  cannot add Armor.
- **Cat Form's +30%** stands for the form's attack power: it raises the
  melee strikes and the bleeds they put. Its +100% health stands for the
  form's survival in contact, where every Feral hit is taken.
- **A form casts nothing**: no Wrath in Cat or Bear Form, and the draft
  keeps the other families' casting cards from Cat Form. Wrath's Rank
  cards raise Claw instead.
- **Claw** deals 90%, near the 1.x Claw's weight beside Wrath.
- **Swipe** takes the 6 nearest, not 3: the roster's packs fill the
  ring, and Bear Form is Feral's ring clear.
- **Furor** gives its 2 points at each wave start as well as on the
  shift back to Cat Form, as the 1.x talent's energy comes with the
  shift into Cat Form a druid makes at each pull.
- **Pounce** comes every 6 s, and its bleed is the heavy one, 30% a
  second for 18 s, twice Rake's, as the 1.x Pounce Bleed outweighs Rake.
  With no stealth to open from, the cooldown is what paces it. It is a
  leap at an enemy on its way in, 25 to 60 out, the one MELEE attack
  that reaches past 28.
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
- **A treant never holds a boss**: with a hold on the boss, Restoration's
  treants kept it from the tower for most of the fight (a boss-alone
  margin over 60). Grove Guardians' taunt reaches a boss, 3 s per
  treant.
- **Treants**: 40 health and a 25% bite, 2 at most from Tree of Life.
- **Tranquility** sprouts a treant each pulse up to 3 of its own, so
  that with Tree of Life's and Force of Nature's the grove stays at 8.
- **Wild Growth** takes 3 allies, not 5, and **Swiftmend** deals 200%:
  with the boss in every ally's area, 5 areas hit it five times.
- **Naturalist** is +15% a pick, 3 picks.
- **Moonfire and Insect Swarm** hit 5 enemies, and Moonfire comes back
  every 8 s: a single-target damage over time left Balance with no
  answer to swarms.
- **Typhoon** deals 100% every 7 s and comes with Moonkin Form, not as
  a card: the roster's packs reach the ring every few seconds.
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
