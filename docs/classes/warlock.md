# Warlock

The Warlock's class content (`Content/Warlock.lua`, strings in
`Locales/enUS_Warlock.lua`, tests in `tests/classes/warlock.lua`): a
caster that wins over time, through damage-over-time effects, demons and
soul shards spent on its hardest spells. This page holds its kit, its
three families, its tree, the numbers its balance rests on, and where the
content departs from the 1.x spells or simplifies them.

## Kit

- Unit 90: one rank-1 Shadow Bolt. Three spell slots. Ids from block 8.
- Tower 800 health, Armor 20: cloth, below the shared 1000 and 40. Its
  sustain is leech (Death Coil, Siphon Life) and its defence the demons
  that hold enemies off the tower.
- Shadow Bolt, the base attack, is the kit card 686: 100% Shadow at the
  nearest enemy every 1.5 s, range 60. The run owns its card from the
  start and drafts its Rank cards. It carries the Shadow Bolt tag
  (Pandemic) and the Destruction tag (Ruin).
- Death Coil is the interrupt: every 15 s, range 60, 90% Shadow, a 3 s
  stun on the caster, and the tower heals all it deals.
- Exhaustion is the placeable, opened by the root node 16: cursed ground
  of radius 20 at a clicked point within 80, for 12 s, every 60 s. Every
  0.5 s it slows the enemies inside by 50% and marks them for 12 ticks;
  a marked enemy that dies gives a soul shard.
- **Soul shards** are a counter in tenths, 0 to 50 (5 shards), kept for
  the whole run. Every enemy death gives a tenth; a Drain Soul kill gives
  a whole shard (two with Soul Harvest), and so does a death in
  Exhaustion's ground. Seed of Corruption, Shadowburn and Soul Fire cost
  one shard; Hand of Gul'dan one to three. A spender waits until it can
  pay.
- **The Demon slot** (the Earth element slot) holds one demon card: Imp,
  Voidwalker, Succubus, Felhunter or Felguard, or Demonic Sacrifice. A
  new card replaces the one there, which the draft can offer again; the
  replaced demon leaves the board. A demon that falls comes back 10 s
  later. The run starts with the slot empty.
- **The Curse slot** (the Fire element slot) holds Curse of the Elements
  or Curse of Recklessness; **the Bane slot** (the Water element slot)
  holds Bane of Agony or Bane of Havoc. Same rule: one at a time, a
  replaced card can be drafted back.
- The slots' wards are states with a hidden look, not tokens on the
  board. A slot's Rank cards reach its demon's attacks and its spell,
  the demon already standing included.
- **The demons** fight within a leash of the tower (40 for the Imp and
  the Voidwalker, 50 for the others) and are struck only when they taunt.
  Each goes for a branded enemy first, then the nearest; the Succubus
  first hunts an archer or a caster, the Felhunter a caster.

## Families

| Family | Starter | Ultimate (node) |
| --- | --- | --- |
| Affliction | Corruption | Bane of Doom: every enemy Doomed, 30 Corruption ticks at once 5 s later (1) |
| Demonology | Summon Imp | Inferno: 200% Fire on the field and a 2 s stun as an Infernal rises for 30 s (6) |
| Destruction | Immolate | Hellfire: 10 s of 300% of an Immolate tick a second, for 10% of the tower's health (11) |

### Affliction

- Corruption: 160% Shadow over 12 s (four ticks), at the nearest enemy
  that lacks it, a new enemy every 1.5 s. It waits while every enemy in
  range has it, so a refresh never cuts a running Corruption short.
- Bane of Agony (Bane slot): six ticks over 24 s that build up, one stack
  then two then three (17, 34, 51, 51, 51, 51 at rank I), 290% in all, at
  the healthiest enemy that lacks it.
- Siphon Life: 240% Shadow over 30 s; each tick heals the tower by 75% of
  its damage.
- Drain Soul: 30% Shadow every second at the weakest enemy within 50,
  three times as hard under 20% health. Its kill gives a soul shard.
- Wrack: every 12 s, six ticks of 50% Shadow over 6 s at the enemy
  carrying the most of the tower's damage-over-time effects; while it
  runs, its target takes 20% more from the tower's ticks (not from its
  hits). Wrack's own ticks are among them, so it deals 360% in all.
- Seed of Corruption: a shard for a seed on the healthiest enemy without
  one, every 10 s. After 6 s, or when its host dies first, it bursts for
  120% Shadow within 15 and leaves Corruption on everything it hits.
- Curse of the Elements (Curse slot): cursed enemies take 15% more
  damage, every school.
- Pandemic: Shadow Bolt and Drain Soul crits deal x2 instead of x1.5.
- Nightfall (needs Corruption): 4% of Corruption ticks loose a free
  Shadow Bolt at their carrier.
- Soul Siphon (needs Drain Soul): +12% Drain Soul per damage-over-time
  effect on its target, up to 5.
- Grim Reach (needs Corruption): a Corrupted enemy's death passes its
  Corruption, with the time it had left, to the nearest enemy within 25
  that lacks one; never onto a boss.
- Swift Corruption (node 2, needs Corruption): Corruption 10% stronger and
  a new enemy every second.
- Soul Harvest (node 3, needs Drain Soul): a Drain Soul kill gives a
  second shard.

### Demonology

- Summon Imp: 40% Fire every second at range 30, within 40 of the tower.
  It never taunts, so no enemy strikes it.
- Summon Voidwalker: 800 health and twice the tower's Armor; Torment
  taunts up to 12 enemies within 20 for 5 s, every 15 s, and it hits for
  30%.
- Summon Succubus: hunts the archers and casters, 70% Shadow lash and a
  3 s taunt.
- Summon Felhunter: hunts the casters; Spell Lock every 12 s at range 40,
  a 3 s lockout, and a 40% bite.
- Demonic Sacrifice (Demon slot, needs a demon): the demon is consumed for
  +15% damage, for as long as the card holds the slot.
- Searing Pain: 40% Fire every second at the nearest enemy.
- Hand of Gul'dan: every 10 s, one to three shards, a Wild Imp per shard
  (12 s, 30% Fire every second at range 35) and a burst of 80% Shadow at
  the nearest enemy and within 12 of it.
- Demonic Brand (needs Searing Pain): Searing Pain brands what it hits for
  10 s; the brand holds three demon hits, each adding 60% of the class
  unit.
- Unholy Power (needs a demon card or Hand of Gul'dan): +20% demon damage.
- Master Demonologist (same need): +10% damage, tower and demons.
- Improved Imp (needs the Imp): +30% Firebolt, and while the Imp holds the
  slot each melee hit on the tower burns its attacker for 16% Fire.
- Summon Felguard (node 7, Demon slot): 700 health; a 60% cleave on its
  target and one more enemy within 8, and every 10 s a charge on the
  nearest enemy within 50 for 30% and a 3 s stun.
- Demonic Knowledge (node 9): +15% spell damage, unless Demonic Sacrifice
  holds the slot.

### Destruction

- Immolate: 60% Fire and a burn of 100% over 15 s, every 2.5 s, at the
  nearest enemy that is not burning, else the nearest.
- Conflagrate (needs Immolate): 240% Fire on the healthiest burning enemy,
  every 8 s; it eats the Immolate.
- Shadowburn: a shard for 300% Shadow on the healthiest enemy under 20%
  health, every 8 s. The shard comes back when it kills, or when that
  enemy dies within 8 s.
- Soul Fire: a shard for 800% Fire on the toughest elite, else the
  toughest enemy, every 15 s.
- Rain of Fire: every 10 s, dropped on the thickest pack within 60: 30%
  Fire within 15 each second for 8 s.
- Bane of Havoc (Bane slot): the toughest enemy, elites first, takes 20%
  more damage until it dies; one enemy at a time.
- Curse of Recklessness (Curse slot): -67% Armor on cursed enemies, 40 of
  the roster's 60.
- Ruin: Destruction spell crits deal x2. Shadow Bolt and Searing Pain are
  Destruction spells.
- Aftermath (needs Immolate): +20% Immolate, hit and burn; each hit slows
  50% for 5 s.
- Improved Shadow Bolt: a Shadow Bolt crit makes its target take 20% more
  Shadow damage from hits for 12 s.
- Pyroclasm (needs Soul Fire or Rain of Fire): every Soul Fire hit and a
  quarter of Rain of Fire's stun for 3 s.
- Incinerate (node 12): 80% Fire every 2 s, +25% on a burning enemy.
- Shadow and Flame (node 13, needs Conflagrate): Conflagrate puts a fresh
  Immolate back and gives +10% Shadow damage for 20 s; Shadowburn gives
  +10% Fire damage for 20 s, and its shard comes back whenever its target
  dies, its 8 s window stretched to 80 s.

## Tree

- Affliction: nodes 1-5; Demonology: 6-10; Destruction: 11-15; the root
  16 after any ultimate. Costs 1, 2, 2, 3, 3 down a branch, 2 for the
  root. Each branch is its ultimate and four nodes after it.
- Nodes 2, 3, 7, 9, 12 and 13 open a card for the draft: Swift
  Corruption, Soul Harvest, Summon Felguard, Demonic Knowledge,
  Incinerate and Shadow and Flame.
- Node 4, Malevolence: +5% crit chance for Shadow spells.
- Node 5, Doomguard: the first enemy to die while Doomed calls a
  Doomguard for 20 s: 80% Shadow every 1.5 s at range 50, at Corruption's
  rank. At most one call per 10 s.
- Node 8, Fel Domination: a fallen demon comes back after 3 s.
- Node 10, Greater Infernal: the Infernal stays 45 s, its Immolation
  reaches 20.
- Node 14, Fire and Brimstone: +25% crit chance for Conflagrate.
- Node 15, Burning Hellfire: Hellfire also puts Immolate on every enemy
  it burns.
- The ultimates run at the rank of the family's core: Doom and the
  Doomguard at Corruption's, Inferno and the Infernal at Shadow Bolt's,
  Hellfire at Immolate's. A boss takes a quarter of an ultimate's damage
  and no stun.
- Doom is kept: no other status evicts it from a crowded enemy.
- Inferno calls the Infernal first, while the field still holds
  enemies, so it rises even when the meteor clears the field. The
  Infernal: 1500 health, Immolation of 40% Fire within 15 every second,
  and a 120% slam that taunts for 3 s.

## Implementation defaults

- Rank cards: Corruption, Agony, Siphon Life, Drain Soul, Wrack, Seed of
  Corruption, Searing Pain, Hand of Gul'dan, Immolate, Conflagrate,
  Shadowburn, Soul Fire, Rain of Fire, Incinerate and the demons (through
  the Demon slot) have them. Demonic Sacrifice, both curses and Bane of
  Havoc have none: nothing in them scales with rank. A card that takes a
  slot cuts the slot's rank to its own top rank.
- The selectors: the pure damage-over-time spells (Corruption, Agony,
  Siphon Life, Seed) only seek an enemy that lacks theirs, so a refresh
  never restarts Agony's build-up; Immolate falls back on the nearest
  enemy, so it keeps its hit.
- Drain Soul's under-20% bonus and Shadowburn's target use the shared low
  health line (20%).
- Death Coil's horror is its stun.
- Hand of Gul'dan's Wild Imps appear at the tower.
- Exhaustion's "dies inside" is a death within 12 ticks of standing
  inside the ground.
- Hellfire's health cost is 10% of the tower's current health.
- Drain Soul is a strike every second that picks the weakest enemy again
  each time, rather than a channel.
- The Felguard's Intercept is a 3 s stun at range 50 with no charge
  across the board.
- The Doomguard comes on the first death of a Doomed enemy, whatever
  killed it.
- Soul shards are kept in tenths, so that a death's tenth and a kill's
  whole shard share one counter.

## Simplifications

- **Demonic Sacrifice** is a Demon-slot card that gives a uniform +15%
  damage for as long as it holds the slot, whichever demon it consumed.
  The per-demon buffs and the Pact clause are dropped.
- **Bane of Havoc** is +20% damage taken by its target, from every
  source, rather than a copy of the damage dealt to other enemies.
- **Demonic Knowledge** is always on while no Sacrifice holds the slot,
  rather than scaling with the demon's stats.
- **The tree** keeps five nodes a branch: Lasting Doom, Amplify Curse,
  Soul Link and Decimation are cut; Demonic Pact's node holds Fel
  Domination instead, since the Pact clause it would build on is
  dropped; Curse of Recklessness is a pool card of the Destruction
  family rather than a node.
- **Curse of Recklessness** keeps its Armor reduction only; the attack
  power it gives the enemy is dropped.
- **Malevolence** and **Fire and Brimstone** are mechanics on their nodes,
  not cards.
- **Hellfire** is a pulse the node owns, gated on the ultimate's buff, so
  a longer buff gives more pulses.
- **Aftermath**'s +20% reaches both Immolate's hit and its burn, the same
  total as +50% on the hit alone; its daze is a 50% slow on every hit.
- **Demonic Brand** comes from its talent card on Searing Pain, not from a
  spell of its own.
- **Shadow and Flame**'s shard refund is Shadowburn's own, over a longer
  window, rather than a second refund on the cast: a target under 20%
  health that outlives 80 s gives none back.
- **Siphon Life** heals the tower by three quarters of its damage rather
  than all of it, which keeps Affliction's boss-alone margin within the
  spread of the other families.
- **Life Tap and Dark Pact** are not cards: the game has no mana for
  them to trade.
- **Drain Life and Fear** are not cards, by choice: the engine could
  hold both (Drain Life as a leech strike, Fear as a stun that breaks on
  damage), but the kit and Affliction already cover leech (Death Coil,
  Siphon Life) and control (Death Coil, Exhaustion).

## Borrowed from later expansions

- **Summon Felguard** and **Incinerate**: the Felguard's Forever spell
  (427733) is on no skill line, so the card stands on its own; Incinerate
  (412758) is a learnable Forever spell.
- **Hand of Gul'dan** and the Wild Imps: Demonology needs a soul shard
  spender and a field of small demons, which no 1.x Demonology spell
  gives.
- **Seed of Corruption**: Affliction's only spell that spreads its
  effect over a pack.
- **The Bane slot and its naming**: Bane of Agony and Bane of Havoc
  (1225228, in Forever's data) split the banes from the curses, so that
  a run holds one of each.
- **Shadow and Flame**'s Immolate refresh and shard refund, and
  **Conflagrate** keeping its Immolate only through it.
- **Bane of Doom**'s naming and the Doomguard its death calls: the 1.x
  Curse of Doom only deals its damage.

## Balance

Measured with `tools/balance.lua` (no tree nodes, 30 seeds a level) and
`tools/bossalone.lua` (5 seeds) at the numbers above:

| Picker | Keystone 1 | Keystone 5 | Keystone 10 |
| --- | --- | --- | --- |
| greedy | 90%, wave 19.8 | 27%, wave 14.9 | 0%, wave 3.3 |
| affliction | 80%, wave 19.9 | 13%, wave 14.3 | 0%, wave 3.3 |
| demonology | 93%, wave 19.5 | 30%, wave 18.1 | 0%, wave 4.6 |
| destruction | 100% | 43%, wave 19.4 | 0%, wave 2.2 |
| always Skip | 0%, dies at wave 11 | 0%, wave 9.0 | |

- Boss alone, against the real tower: Affliction margin 1.63 (time x1.38
  the reference), Demonology 1.30 (x0.99), Destruction 1.47 (x1.07);
  median 1.47. No family needed a scaler. Affliction is the slowest on a
  boss and leans on Siphon Life's heal to outlast it.
- Immolate's 2.5 s cadence and Searing Pain's 40% are sized there: at
  2 s and 50%, Destruction won 85% and Demonology 50% of keystone-5 runs,
  well above every other class, with keystone 1 unchanged.
- The greedy picker takes the first starter in card order, Corruption,
  so its runs are Affliction runs with a wider mix of cards.
- Every non-tree ability fires in greedy and family runs at keystone 1;
  with the tree owned, the node cards, the ultimates and their parts fire
  too, the Infernal and the Doomguard included.
- Improved Imp is a support card, left out of the boss-alone build: its
  Fire Shield only burns melee attackers at the tower.
- The tick at 500 entities: about 1.6-1.7 times the Shaman's.

## Statuses on one enemy

An enemy holds six status entries. Affliction brings up to six to one
target: Corruption, Agony, Siphon Life, Wrack, a Seed and a curse. With
Exhaustion's mark, Havoc or Vulnerability a seventh evicts the entry that
ends first; Havoc and Doom are kept, so they are never the ones evicted.
