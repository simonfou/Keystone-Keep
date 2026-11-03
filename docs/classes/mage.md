# Mage

The Mage's class content (`Content/Mage.lua`, strings in
`Locales/enUS_Mage.lua`, tests in `tests/classes/mage.lua`): an artillery
caster that sets up a state (Arcane Charges, burns, chills and freezes),
then cashes it in. This page holds its kit, its three families, its tree,
the numbers its balance rests on, and where the content departs from the
1.x spells or simplifies them.

## Kit

- Unit 30: one rank-1 Shoot. Four spell slots. Ids from block 7.
- Tower 800 health, Armor 20: cloth, below the shared 1000 and 40. The
  class has no heal; its defence is control (freezes, slows, a lockout)
  and the Ward slot's shields.
- Shoot, the base attack, is the kit card 5019: a wand shot of 100% every
  0.5 s at range 60, Physical, so no school card boosts it. The run owns
  its card from the start and drafts its Rank cards.
- Counterspell is the interrupt: every 20 s, range 60, a 10 s lockout and
  no damage. It carries no Spell tag, so no spell card reads or hastens
  it.
- Ring of Frost is the placeable, opened by the root node 16: a ring of
  radius 14 at a clicked point within 60, for 10 s, every 60 s. Every
  0.25 s it catches the enemies inside that it has not caught yet, at
  most 10 a pulse: a 3 s freeze, then a 50% slow for 4 s more. The catch
  is a status that outlasts the ring, so each enemy is caught once.
- **Arcane Charges** are a counter of 0 to 4: +15% Arcane damage each.
  An Arcane Blast hit adds one, an Arcane Explosion hit one time in
  three, and Arcane Power fills them. They empty 300 ticks after the gain
  that lifted them from 0, so charges built in a row fade together.
  Arcane Power holds them while it is up, and their 300 ticks count from
  its last tick. Arcane Barrage spends them all.
- **Frozen:** every freeze (Ring of Frost, Frost Nova, Frostbite, the
  Blizzard freeze, Ice Barrier's break) is a stun that marks its target
  Frozen while it holds. On an elite it holds half its time. A boss is
  never stunned: a freeze slows it by 25% for its time instead and
  cancels its cast. Ice Lance and Shatter read the Frozen mark; a stun
  from Impact or Improved Counterspell does not give it.
- **The Armor slot** (the Earth element slot) holds one card: Frost Armor
  or Mage Armor. A new one replaces the other, which the draft can offer
  again. The run starts with the slot empty.
- **The Ward slot** (the Water element slot) holds one of Mana Shield,
  Fire Ward and Ice Barrier, by the same rule. Each casts a shield of 15%
  of the tower's health (120 at 800) every 30 s, lasting 30 s, which
  takes hits on the tower before its health does. One shield holds at a
  time: a new card's shield waits until the replaced card's shield runs
  out or breaks.
  - Mana Shield: its break bursts within 24 of the tower for 250% plus
    everything it absorbed.
  - Fire Ward: half of each melee hit it takes burns the attacker.
  - Ice Barrier: +3% Frost damage while it holds; its break freezes every
    enemy within 30 of the tower for 3 s.
- The slots' wards are states with a hidden look, not tokens on the
  board.

## Families

| Family | Starter | Ultimate (node) |
| --- | --- | --- |
| Arcane | Arcane Missiles | Arcane Power, +50% spell damage for 15 s, full and held charges (1) |
| Fire | Fireball | Combustion, every Fire hit crits for 12 s, Pyroblast 4 times as fast (6) |
| Frost | Frostbolt | Blizzard, a storm over the field for 8 s, then a 4 s freeze (11) |

### Arcane

- Arcane Missiles: the cast and four more missiles 1 s apart, each of
  95% on its own nearest target, every 5 s.
- Arcane Blast: 125% and a charge, every 2 s.
- Arcane Barrage: 165% on the nearest enemy, every 6 s, then one more
  enemy within 20 for each charge it spends.
- Arcane Explosion: 85% within 24, every 3 s; each hit adds a charge one
  time in three.
- Missile Barrage: 40% of Arcane Blast hits and 20% of the hits of
  Fireball, Frostbolt, Frost Blast, Frostfire Bolt and Arcane Wrath ready
  Arcane Missiles.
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
- Heating Up (needs Pyroblast): each crit of Fireball, Scorch or Frostfire
  Bolt and each Fire Blast hit takes 2.5 s off Pyroblast's cooldown, at
  most three times between two Pyroblasts.
- Ignite: each Fire spell crit pools 40% of its damage into a burn over
  the next 4 s.
- Critical Mass: +6% Fire crit chance, up to 3 picks.
- Fire Power: +3% Fire damage per burn on the target, up to 4 burns
  (Fireball's, Pyroblast's, Ignite, Living Bomb's).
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
- Shatter: +50% crit chance against Frozen enemies.
- Fingers of Frost: 15% of chill hits grant two Ice Lances, within 15 s,
  that treat their target as Frozen.
- Winter's Chill (needs Cone of Cold): each hit of Frostbolt and Frost
  Blast, and each Ice Lance on Fingers of Frost, adds a stack (up to 5,
  for 15 s); Cone of Cold deals +10% per stack on its target and clears
  them.
- Frost Armor (Armor slot): +20 Armor; melee hits on the tower chill the
  attacker by 30% and slow its attacks by 25%, for 5 s.
- Ice Barrier (Ward slot).
- Frozen Orb (node 13): every 30 s, an orb that chases the nearest enemy
  for 6 s, pulsing 85% and a 40% chill within 12 each second.
- Cold Snap (node 14): every 30 s, every Frost spell on cooldown is ready.

A chill is a slow from an ability with the class's chill tag: Frostbolt,
Frost Blast, Frostfire Bolt, Cone of Cold, Blizzard (the spell and the
storm) and the Frozen Orb. Frostbite and Fingers of Frost roll on each
chill hit.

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

## Balance

Measured with `tools/balance.lua` and `tools/bossalone.lua` at the numbers
above:

- Keystone 1, 30 seeds: always-Skip loses every run, at wave 11; greedy
  wins 100%, random 97%; the Arcane, Fire and Frost pickers 100%, 97% and
  100%. Keystone 5: greedy 20%, random 17%, the family pickers 10-23%.
- Boss alone (keystone 7): margins 1.17 (Arcane), 1.14 (Fire) and 0.76
  (Frost), median 1.14; times x0.82, x0.82 and x1.19 the reference.
- The tick at 500 entities: about x1.7 the Shaman's.
- The boss-alone build leaves out Frost Armor, Fire Ward (retaliation),
  Mana Shield and Ice Barrier (defence). Arcane Explosion comes last in
  the Arcane card order, so that build takes Arcane Wrath.
- Frost is the slowest family on a boss alone: Frost Nova never reaches
  one, and a freeze only slows it, so Ice Lance hits it at x1 outside
  Fingers of Frost.

## Departures from the 1.x spells

- **Arcane Missiles** is a cast and four later firings 1 s apart, each
  choosing its own target, rather than a channel.
- **Missile Barrage** only finishes Arcane Missiles' cooldown; Arcane
  Power does not speed the missiles up.
- **Arcane Explosion** adds a charge on a third of its hits, by chance,
  rather than one per three enemies hit.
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
- **Counterspell** counters the cast that ends first, as every interrupt
  does.
- **Polymorph** is not a card.

## Statuses on one enemy

An enemy holds six status entries. The Fire family can bring seven to one
target: Fireball's and Pyroblast's burns, Ignite, Fire Vulnerability,
Living Bomb's burn and its blast's, and the ring's catch. All seven at
once needs a second bomb's blast on a bombed target inside a ring. Frost
uses two: Winter's Chill and the ring's catch.
