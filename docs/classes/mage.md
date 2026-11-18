# Mage

The Mage's class content (`Content/Mage.lua`, strings in
`Locales/enUS_Mage.lua`, tests in `tests/classes/mage.lua`): an artillery
caster that wands the approach, clears its ring with Arcane Explosion,
and builds a state (Arcane Charges, burns, chills and freezes) to cash
in. It runs on the shared neutral cards and on the roster of the Scourge
and the murlocs (`Content/Roster.lua`) with its rules, every enemy of
which ends in contact with the tower. This page holds its kit, its three
families, its tree, the numbers its balance rests on, and where the
content departs from the 1.x spells or simplifies them.

## Kit

- Unit 30: one rank-1 Shoot. Four spell slots. Ids from block 7.
- Tower 870 health, Armor 20: cloth, the least Armor of the classes.
  Every roster enemy reaches the tower and a hit costs at least 1
  health, so the health is what the waves wear down. The class has no
  heal; its defence is control (freezes, slows, a lockout) and the Ward
  slot's shields.
- **Base attack, every family: Shoot**, the kit card 5019: 100% Physical
  at the nearest enemy within 60 every 0.5 s, a wand, so no school card
  boosts it. The run owns its card from the start and drafts its Rank
  cards. It reaches every enemy on its way in.
- With no enemy within 60, no attack fires: Shoot, the three starters
  and every spell the draft adds that strikes, chains, drops or blasts
  wait for a target in reach, Arcane Explosion for one within 24 and
  Counterspell for a cast. What needs no target fires while any enemy
  lives, in reach or not: the Ward slot's shields, Presence of Mind,
  Cold Snap and the Frozen Orb, which then chases the nearest enemy.
- **Arcane Explosion, the ring clear of every family**: the kit card
  1449, owned from the start: 140% Arcane to every enemy within 24 of the
  tower every 3 s. It builds no Arcane Charge. Its rank-1 hit kills a
  wave-1 forager (32 health) at once: 42. A wave-1 skeleton (38 health,
  Armor 25) takes 33 a hit and falls to the second.
- **Counterspell** is the interrupt: every 20 s, range 60, a 10 s lockout
  and no damage. It carries no Spell tag, so no spell card reads or
  hastens it. The bolts and heals the roster starts on its way in (from
  50 to 58 out) are in reach; a summoner casts where it stands. The
  cooldown is its limit (shares under Balance numbers).
- Ring of Frost is the placeable, opened by the root node 16: a ring of
  radius 14 at a clicked point within 60, for 10 s, every 60 s. Every
  0.25 s it catches the enemies inside that it has not caught yet, at
  most 10 a pulse: a 3 s freeze, then a 50% slow for 4 s more. The catch
  is a status that outlasts the ring, so each enemy is caught once.
- **Arcane Charges** are a counter of 0 to 4: +15% Arcane damage each.
  An Arcane Blast hit adds one and Arcane Power fills them. They empty 15
  s after the gain that lifted them from 0, so charges built in a row
  fade together. Arcane Power holds them while it is up, and their 15 s
  count from its last tick. Arcane Barrage spends them all.
- **Frozen:** every freeze (Ring of Frost, Frost Nova, Frostbite, the
  Blizzard freeze, Ice Barrier's break) is a stun that marks its target
  Frozen while it holds. On an elite it holds half its time. A boss is
  never stunned: a freeze slows it by 25% for its time instead and
  cancels its cast. Ice Lance and Shatter read the Frozen mark; a stun
  from Impact or Improved Counterspell does not give it.
- **The Armor slot** (the Earth element slot) holds one card: Frost Armor
  or Mage Armor. **It starts with Frost Armor**, the armor spell every
  1.x Mage wears (its kit card 168): melee hits on the tower chill the
  attacker by 30% and slow its attacks by 25%, for 5 s. Mage Armor
  replaces it, and the draft can offer Frost Armor back.
- **The Ward slot** (the Water element slot) holds one of Mana Shield,
  Fire Ward and Ice Barrier, by the same rule, and starts empty. Each
  casts a shield of 15% of the tower's health (130 at 870) every 30 s,
  lasting 30 s, which takes hits on the tower before its health does.
  One shield holds at a time: a new card's shield waits until the
  replaced card's shield runs out or breaks.
  - Mana Shield: its break bursts within 24 of the tower for 250% plus
    everything it absorbed.
  - Fire Ward: half of each melee hit it takes burns the attacker.
  - Ice Barrier: +3% Frost damage while it holds; its break freezes every
    enemy within 30 of the tower for 3 s.
- The slots' wards are states with a hidden look, not tokens on the
  board.

## Families

Every family is ranged: Shoot and its spells reach 60, and Arcane
Explosion holds the ring.

| Family | Starter | Ring clear | Ultimate (node) |
| --- | --- | --- | --- |
| Arcane | Arcane Missiles | Arcane Explosion (kit) | Arcane Power, +50% spell damage for 15 s, full and held charges (1) |
| Fire | Fireball | Arcane Explosion (kit); Flamestrike, Blast Wave when drafted | Combustion, every Fire hit crits for 12 s, Pyroblast 4 times as fast (6) |
| Frost | Frostbolt | Arcane Explosion (kit); Blizzard, Cone of Cold, Frost Nova when drafted | Blizzard, a storm over the field for 8 s, then a 4 s freeze (11) |

### Arcane

- Arcane Missiles: the cast and four more missiles 1 s apart, each of
  40% on its own nearest target, every 5 s.
- Arcane Blast: 125% and a charge, every 2 s.
- Arcane Barrage: 165% on the nearest enemy, every 6 s, then one more
  enemy within 20 for each charge it spends.
- Missile Barrage (needs Arcane Missiles, and Arcane Blast or one of the
  bolts): 40% of Arcane Blast hits and
  20% of the hits of Fireball, Frostbolt, Frost Blast, Frostfire Bolt
  and Arcane Wrath ready Arcane Missiles.
- Clearcasting: a spell the tower casts is ready again at once, 10% of
  the time. The pulses of Flamestrike, Blizzard, the Frozen Orb and the
  Blizzard storm are not casts: it never readies them.
- Arcane Instability: +2% spell damage and crit chance, up to 3 picks.
- Wand Expertise: +25% Shoot damage, and 5% of Shoot hits finish the
  cooldown of the spell cast with the most time left.
- Mage Armor (Armor slot): -10% Arcane spell cooldowns.
- Mana Shield (Ward slot).
- Arcane Wrath (node 2): 800% on the toughest enemy, every 6 s.
- Presence of Mind (node 3): every 15 s, the cooling spell cast with the
  longest full cooldown is ready.

### Fire

- Fireball: 185% and a burn of 40% over 4 s, every 2 s.
- Pyroblast: 1100% and a burn of 150% over 6 s, every 8 s, at the
  toughest elite first, then the toughest enemy.
- Fire Blast: 290%, every 6 s, range 50.
- Scorch: 100%, every 1.5 s; each hit adds a stack of Fire Vulnerability
  (+3% Fire damage taken, up to 5 stacks, for 30 s).
- Flamestrike: every 10 s, dropped on the thickest pack within 60: 210%
  within 16 as it lands, then 42% there each second for 8 s.
- Blast Wave: 290% within 24 and a 50% slow for 6 s, every 10 s.
- Heating Up (needs Pyroblast, and Fireball, Scorch, Fire Blast or
  Frostfire Bolt): each crit of Fireball, Scorch or
  Frostfire Bolt and each Fire Blast hit takes 2.5 s off Pyroblast's
  cooldown, at most three times between two Pyroblasts.
- Ignite: each Fire spell crit pools 40% of its damage into a burn over
  the next 4 s.
- Critical Mass (needs a Fire spell): +6% Fire crit chance, up to 3
  picks.
- Fire Power (needs one of the burns): +3% Fire damage per burn on the
  target, up to 4 burns (Fireball's, Pyroblast's, Ignite, Living
  Bomb's).
- Impact: 10% of Fire spell hits stun for 2 s.
- Fire Ward (Ward slot).
- Living Bomb (node 7): every 8 s, a burn of 10% a second for 4 s on the
  nearest enemy without one; then the bomb explodes there for 250% within
  12, and the blast burns the enemies it hits for 40% over 4 s. A target
  that dies first explodes where it falls, at once. One that dies in the
  bomb's last tick, after its last burn tick and before the blast, does
  not explode: its burn has ended, and the blast does not go off on a
  dead target. The burn ends as the blast comes so that a blast that
  kills its own target does not explode it again.
- Frostfire Bolt (node 8, also a Frost card): 140% Fire and a 40% chill,
  every 2.5 s.

### Frost

- Frostbolt: 175% and a 40% chill for 9 s, every 2 s.
- Frost Blast: 60% and the same chill, every 0.8 s.
- Ice Lance: 90%, every 1 s, at a Frozen enemy first; x3 against one.
- Cone of Cold: 190% on the nearest enemy and every enemy within 16 of
  it, a 50% slow for 3 s, every 8 s.
- Blizzard: every 12 s, dropped on the thickest pack within 60: 50% and a
  40% chill within 20 each second for 8 s.
- Frost Nova: a 3 s freeze within 24, every 20 s. It waits for an enemy
  its freeze can take, so it never fires at a boss alone.
- Frostbite: 15% of chill hits freeze for 2 s. On a boss the freeze is
  the boss's 25% slow.
- Shatter (needs a freeze the run keeps: Frost Nova, Frostbite,
  Fingers of Frost, the Ring of Frost or the Blizzard storm): +50% crit
  chance against Frozen enemies. Ice Barrier's break freezes too, but
  another shield can take its slot, so it does not open Shatter.
- Fingers of Frost (needs Ice Lance and a chill): 15% of chill hits
  grant two Ice Lances, within 15 s, that treat their target as Frozen.
- Winter's Chill (needs Cone of Cold, and Frostbolt, Frost Blast or
  Fingers of Frost): each hit of Frostbolt and Frost Blast, and each
  Ice Lance on Fingers of Frost, adds a stack (up to 5,
  for 15 s); Cone of Cold deals +10% per stack on its target and clears
  them.
- Frost Armor (Armor slot, from the start; see the kit).
- Ice Barrier (Ward slot).
- Frozen Orb (node 13): every 30 s, an orb that chases the nearest enemy
  for 6 s, pulsing 85% and a 40% chill within 12 each second.
- Cold Snap (node 14): every 30 s, every Frost spell on cooldown is ready.

A chill is a slow from an ability with the class's chill tag: Frostbolt,
Frost Blast, Frostfire Bolt, Cone of Cold, Blizzard (the spell and the
storm) and the Frozen Orb. Frostbite and Fingers of Frost roll on each
chill hit.

A card whose effect rests on another spell is offered only once the run
owns a spell that makes it act (the needs in brackets above), so that no
drafted card waits for the rest of its run.

## Tree

- Arcane: nodes 1-5; Fire: 6-10; Frost: 11-15; the root 16 after any
  ultimate. Costs 1, 2, 2, 3, 3 down a branch, 2 for the root. Each
  branch is its ultimate and four nodes after it.
- Nodes 2, 3, 7, 8, 13 and 14 open a card for the draft: Arcane Wrath,
  Presence of Mind, Living Bomb, Frostfire Bolt, Frozen Orb and Cold
  Snap.
- Node 4, Improved Counterspell: Counterspell every 15 s, and a 4 s stun
  on the caster it counters.
- Nodes 5 and 10 lengthen Arcane Power to 20 s and Combustion to 16 s,
  each through its own buff's tag.
- Node 9, Improved Fire Blast: range 65, every 5 s.
- Node 12, Ring of Frost+: every 45 s, radius 18.
- Node 15, Blizzard+: the storm's final freeze lasts 6 s.

## Feel gates

Each family's feel gate (`tools/feel.lua`, `docs/classes.md`) is the
ranged one, with a far-death limit of its own: Arcane 24%, Fire 30%,
Frost 29%, under the share of ordinary kills beyond 28 that the family
pickers read on 20 seeds (i = 1-20): Arcane 29.6%, Fire 38.5%, Frost
39.7%. Frost clears its limit by 10.7 points, Fire by 8.5 and Arcane by
5.6: Arcane Missiles at 40% leave more of the Arcane family's kills to
Arcane Explosion at the ring. The role's default of 60% is out of reach on a
roster that ends in contact: Shoot kills on the approach, but every
enemy that lives walks to the tower, and Arcane Explosion kills it
there. The other ranged limits are the role's.

## Balance numbers

Keystone 1, no tree nodes, nothing bought, on the roster.

### The balance gate

The balance gate ([classes.md](../classes.md#the-balance-gate),
`tools/gate.sh`) on its windows: the rows read on i = 36001-36240 (the
scripts on its first 120), the value picker's table learned from 1920
random runs on i = 37001-38920, the spread table from 1920 on
i = 39001-40920. The tower's health, Arcane Explosion's power and Arcane
Missiles' were tuned on i = 23001-23240, with tables from
i = 21001-22920 and 30001-31920; i = 36001-36240 also served one tuning
read: with Arcane Missiles at 50%, the Arcane opener read 53.8% there.
Wins of 240:

| Row | Reads | Wins |
| --- | --- | --- |
| G1 careless | random | 8 (3.3%) |
| G2 value picker | value: table, spread table, mean | 97 (40.4%), 99 (41.2%), mean 40.8% |
| G3 themes | value with Arcane Missiles, Fireball, Frostbolt forced | 95 (39.6%), 115 (47.9%), 97 (40.4%) |
| G4 floor | always Skip | 0: every loss on waves 8-14, the median on 10 |
| G5 scripts and rules, of 120 | arcane, fire, frost, greedy, breadth | 1, 0, 0, 0, 4 |
| G6 no prescribed build | the value picker's 307 wins pooled | 306 distinct card sets (99.7%), mean Jaccard 0.37, 99.3% with two cards or more of another family |
| G7 forced starters | the G3 rows | each at most 50% |

- The class is placed: every row passes, the mean of the two tables is
  within 35-45%, no starter forced reads over 50%, and the two tables
  lie 0.8 points apart.
- The value picker opens Frostbolt in every run. Its wave picks fall
  42.0% in the starter's family, 36.7% in another family, 13.0% on
  neutral cards and 8.4% on kit Rank cards; the random picker's 37.9%,
  38.6%, 17.2% and 6.3%.
- Cards in 80% or more of the wins under every forced starter: Mana
  Shield.
- Health after waves 3, 6 and 9 (a run ended before counts 0): always
  Skip 88.3%, 48.9%, 24.0%; random 93.7%, 78.6%, 73.7%; the value picker
  95.4%, 88.5%, 87.0%. The random picker's and the value picker's
  losses end on wave 11 at the median.
- The value picker drafts by a table of what each card was worth to
  random runs, so a player who knows the cards may win more.
- The recipe, from the repo root:
  `KK_GATE_LUA=luajit KK_GATE_JOBS=4 tools/gate.sh MAGE <outdir> report=36001 learn=37001 runs=1920 spread=39001`.

### Runs

`tools/balance.lua`'s pickers on i = 4001-4060 (60 seeds), not used to
tune:

| Picker | Wins | Losses by wave |
| --- | --- | --- |
| greedy | 3% | 10 (18), 11 (39), 20 (1) |
| random | 0% | 10 (12), 11 (45), 19 (1), 20 (2) |
| arcane | 2% | 10 (25), 11 (34) |
| fire | 0% | 10 (20), 11 (35), 12 (1), 15 (1), 18 (1), 19 (1), 20 (1) |
| frost | 2% | 10 (7), 11 (48), 17 (1), 20 (3) |
| always Skip | 0% | 10 (60) |

- The greedy and always-Skip pickers take the first starter in card
  order, Arcane Missiles. A family script takes its family's cards in
  card order, whatever they are worth.
- What drafting is worth: a tower that skips every draft keeps a rank-I
  Shoot, Arcane Missiles, Arcane Explosion and Frost Armor. They hold
  the swarm, but its Skips heal nothing and Ras Frostwhisper leads wave
  10 with 2750 health and blows of 48: its health runs out there. Over
  i = 1-100, 99 always-Skip runs end on wave 10 and one on wave 9.
- The suite's gate on the roster: always-Skip loses the first 8 seeds,
  on wave 10, and the random picker wins at most 9 of the first 60
  (`randomGate`).
- Boss alone (`tools/bossalone.lua`, keystone 7, 5 seeds), median ticks
  to kill Ramstein and Aku'mai: Arcane 1556 and 1399, Fire 1325 and
  1259, Frost 1902 and 1789 (1.31 and 1.23 times the reference, inside
  its 1.5 spread). The margins against the boss's health: Arcane 0.78
  and 0.96, Fire 1.14 and 1.28, Frost 0.73 and 0.81. The boss-alone run
  is not tuned: it reads the tower's 870 health against the end boss's
  damage. Frost is the slowest family on a boss alone: Frost Nova never
  reaches one, and a freeze only slows it, so Ice Lance hits it at x1
  outside Fingers of Frost.
- The boss-alone build leaves out Fire Ward (retaliation), Mana Shield
  and Ice Barrier (defence); Frost Armor holds the Armor slot from the
  start in every build.
- Feel (`tools/feel.lua`, the family pickers, 20 seeds, i = 1-20). The
  family pickers' runs end near wave 11:

| | Arcane | Fire | Frost |
| --- | --- | --- | --- |
| Damage on ordinary enemies within 28 | 62.2% | 54.7% | 53.4% |
| Ordinary deaths within 28 | 70.4% | 61.5% | 60.3% |
| Ticks with 3+ within 28 | 24.8% | 19.8% | 18.7% |
| Alive per tick: mean, max | 15.8, 60 | 15.7, 69 | 15.7, 64 |
| Damage taken a run (absorbed) | 1185 (26.2%) | 1106 (21.3%) | 1003 (13.3%) |
| Top sources | Shoot 40%, Arcane Explosion 37%, Arcane Missiles 14%, Arcane Blast 4%, Mana Shield's burst 2% | Shoot 38%, Arcane Explosion 31%, Fireball 11%, Scorch 5%, Flamestrike 5% | Shoot 38%, Arcane Explosion 29%, Frostbolt 12%, Ice Lance 7%, Frost Blast 5% |

- The kit (Shoot and Arcane Explosion) deals 67-76% of every family's
  damage over the runs, which end near wave 11.
- Arcane Explosion fires every 3 s while an enemy stands within 24: from
  wave 3 on its gaps read a median of 57 to 60 ticks and at most 60 in
  every family (i = 1-20).
- What Counterspell stops, in share of the casts started (i = 1-20, 20
  runs a family): the 20 s cooldown is the limit, since every cast the
  roster starts on its way in is in reach.

| Casts started | Arcane | Fire | Frost |
| --- | --- | --- | --- |
| On the way in (beyond 15) | 14.0% | 14.2% | 14.0% |
| At the tower (within 15) | 25.7% | 23.8% | 28.1% |
| Summons | 6.9% | 7.6% | 8.2% |

## Departures from the 1.x spells

- **Arcane Explosion is in the kit**, every family's ring clear: in 1.x
  every Mage learns it, at no talent. It deals 140% within 24 every 3
  s, so that its rank-1 hit kills a wave-1 forager. Measured on the
  gate's windows report i = 23001-23240, tables from i = 21001-22920
  and 30001-31920, with Arcane Missiles at 50%: at 85% (25 a hit) the
  always-Skip floor (G4) held only from 1100 health, where the value
  picker read 60.8% (the mean of its two tables). It builds no Arcane
  Charge (1.x has none): with a charge a third of its hits, Arcane
  Explosion at 85% and Arcane Missiles at 95%, the Arcane opener read
  77.9% forced at 900 health on the same windows, and 60.8% without.
- **Arcane Missiles** is a cast and four later firings 1 s apart, each
  choosing its own target, rather than a channel. Each missile deals
  40%: at 95%, with Arcane Explosion at 85%, the Arcane opener read
  73.3% forced at 1000 health (report i = 23001-23240), over G7's 50%,
  and 41.7% at 50% with the same Explosion. With Arcane Explosion at
  140%, 870 health and the conditional cards offered only once they can
  act, it read 45.8% at 50% on i = 23001-23240 and 53.8% on
  i = 36001-36240, and 37.5% and 39.6% at 40%.
- **Frost Armor starts in the Armor slot**, the armor spell every 1.x
  Mage keeps up, and gives no Armor: its chill on melee attackers is
  its part, and the tower keeps cloth's Armor 20.
- **Missile Barrage** only finishes Arcane Missiles' cooldown; Arcane
  Power does not speed the missiles up.
- **Clearcasting** (the Arcane Concentration talent) readies the spell
  again, since there is no mana to save.
- **Wand Expertise** (the Wand Specialization talent) adds the cooldown
  finish to the wand damage.
- **Presence of Mind** is a card that fires every 15 s on its own.
- **Mana Shield** spends no mana: it is a shield whose break bursts for
  what it absorbed.
- **Fire Ward** takes every hit, not Fire damage only, and burns back the
  melee hits: the roster's hits carry no school.
- **The Ward slot's shields** come back every 30 s, Fire Ward's and Ice
  Barrier's cooldown, and Mana Shield's with them.
- **Ice Barrier's** break freezes the enemies within 30 of the tower.
- **Ring of Frost** holds at most 10 enemies a pulse, not 10 over its
  life.
- **Frozen Orb** is a pet that seeks the nearest enemy, flying 90 units in
  6 s, rather than a straight flight at the thickest pack.
- **Arcane Barrage, Blast Wave and Impact** are ordinary pool cards, not
  tree-gated, so each branch keeps five nodes.
- **Combustion on a boss:** an ultimate's buff gives a boss a quarter of
  its crit chance, so the boss is not crit every time.
- **The Blizzard storm** is a field pulse that fires each second while
  the ultimate's buff is up, so a longer buff (Spirit of Zandalar) also
  gives more pulses. Its pulses are chills.
- **Rank cards:** Frost Nova and the Armor slot's cards have none:
  nothing in them scales with rank. The Ward slot's cards have none
  either: their shields are a share of the tower's health, and Mana
  Shield's burst stays flat so that a rank in the slot does not favour
  one of the three shields.
- **Counterspell** reaches 60, the 1.x spell 30 yards: the roster casts
  from 50 and 58 on its way in. It counters the cast that ends first, as
  every interrupt does.
- **Polymorph** is not a card.

## Statuses on one enemy

An enemy holds six status entries. The Fire family can bring seven to one
target: Fireball's and Pyroblast's burns, Ignite, Fire Vulnerability,
Living Bomb's burn and its blast's, and the ring's catch. All seven at
once needs a second bomb's blast on a bombed target inside a ring. Frost
uses two: Winter's Chill and the ring's catch.
