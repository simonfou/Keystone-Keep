# Mage

The Mage's class content (`Content/Mage.lua`, strings in
`Locales/enUS_Mage.lua`): an artillery caster that sets up a state
(Arcane Charges, burns, chills and freezes), then cashes it in.

## Kit

- Unit 30: one rank-1 Shoot. Tower 1000 health, Armor 40, four spell
  slots.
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
- The Armor slot (the Earth element slot) holds one card: Frost Armor or
  Mage Armor. A new one replaces the other, which the draft can offer
  again. Its ward is a state with a hidden look. The run starts with the
  slot empty.
- Arcane Charges are a counter of 0 to 4. Arcane Blast and Arcane
  Explosion add to them and Arcane Power fills them; they empty 300 ticks
  after the last gain.

## Families

| Family | Starter | Ultimate (node) |
| --- | --- | --- |
| Arcane | Arcane Missiles | Arcane Power, +50% spell damage for 15 s and full charges (1) |
| Fire | Fireball | Combustion, every Fire hit crits for 12 s, Pyroblast 4 times as fast (6) |
| Frost | Frostbolt | Blizzard, a storm over the field for 8 s, then a 4 s freeze (11) |

- **Arcane:** Arcane Missiles (5 missiles of 85%, each on its own
  target), Arcane Blast, Arcane Explosion, Arcane Wrath (the toughest
  enemy), Missile Barrage, Arcane Instability, Mage Armor.
- **Fire:** Fireball and Pyroblast (a hit and a burn), Fire Blast, Blast
  Wave, Critical Mass, Impact, Frostfire Bolt.
- **Frost:** Frostbolt and Frost Blast (chills), Ice Lance, Frost Nova,
  Cone of Cold, Frostbite, Frost Armor, Frozen Orb, Cold Snap.
- A chill is a slow from an ability with the class's chill tag
  (Frostbolt, Frost Blast, Frostfire Bolt, Cone of Cold, the Blizzard
  storm and the Frozen Orb). Frostbite rolls on each chill hit.
- Frost Nova and Blast Wave are ring clears around the tower, radius 24.
  Frost Nova also waits for an enemy its freeze can take, which a boss
  is not. At low keystones few enemies live long enough to come that
  close, so both fire rarely there; they earn their place when packs
  reach the tower.
- Frostfire Bolt is a Fire spell by school, a Fire card with Frost as its
  second family; its chill and Frost tags give it to Frostbite and Cold
  Snap.

## Tree

- Arcane: nodes 1-5; Fire: 6-10; Frost: 11-15; the root 16 after any
  ultimate. Costs 1, 2, 2, 3, 3 down a branch, 2 for the root.
- Nodes 2, 3, 7, 8, 13 and 14 open a card for the draft: Arcane Wrath,
  Presence of Mind, Living Bomb, Frostfire Bolt, Frozen Orb and Cold
  Snap.
- Node 4, Improved Counterspell: Counterspell every 15 s, and a 4 s stun
  on the caster it counters.
- Nodes 5 and 10 lengthen Arcane Power to 20 s and Combustion to 16 s,
  each through its own buff's tag.
- Node 9, Improved Fire Blast: range 65, every 5 s.
- Node 12, Ring of Frost+: every 45 s, radius 18.
- Node 15, Blizzard+, is to lengthen the final freeze to 6 s.

## Not built yet

These wait for an engine feature; the tree keeps their nodes with their
costs.

- Cards: Arcane Barrage, Clearcasting, Presence of Mind, Wand Expertise,
  Mana Shield; Heating Up, Ignite, Scorch, Flamestrike, Living Bomb, Fire
  Power, Fire Ward; Blizzard (the spell), Shatter, Fingers of Frost,
  Winter's Chill, Ice Barrier.
- The Ward slot (Mana Shield, Fire Ward, Ice Barrier).
- Nodes 3 and 7 open cards not built yet; node 15 holds nothing yet.
  Their faces state what they are to give, so buying one gives nothing
  for now; node 3 still gates nodes 4 and 5, and node 7 nodes 8 to 10.
- Arcane Charges add no damage yet (+15% Arcane damage each), do not fade
  15 s after the first charge, and Arcane Power does not hold them.
- `tests/classes/mage.lua` lists each with the feature it waits for.

## Departures from the common rules and the design

- **Frozen is a stun for now.** Every freeze (Ring of Frost, Frost Nova,
  Frostbite, the Blizzard freeze) is a plain stun, so elites freeze for
  the full time. Ice Lance's x3 and its first target read the Stunned
  mark, which a stun from Impact or Improved Counterspell also gives.
- **Missile Barrage** only finishes Arcane Missiles' cooldown: 40% of
  Arcane Blast hits, 20% of the hits of Fireball, Frostbolt, Frost Blast,
  Frostfire Bolt and Arcane Wrath. Missiles keep their 0.5 s cadence, and
  Arcane Power does not speed them up.
- **Arcane Missiles** is a cast and four later firings 0.5 s apart, each
  choosing its own target, rather than a channel.
- **Arcane Explosion** adds a charge on a third of its hits, by chance,
  rather than one per three enemies hit.
- **Ring of Frost** holds at most 10 enemies a pulse, not 10 over its
  life.
- **Frozen Orb** is a pet that seeks the nearest enemy, flying 90 units in
  6 s and pulsing 85% and a chill within 12 each second, rather than a
  straight flight at the thickest pack.
- **Arcane Barrage, Blast Wave and Impact** are ordinary pool cards, not
  tree-gated, so each branch keeps five nodes.
- **Combustion on a boss:** an ultimate's buff gives a boss a quarter of
  its crit chance, so the boss is not crit every time.
- **The Blizzard storm** is a field pulse that fires each second while
  the ultimate's buff is up, so a longer buff (Spirit of Zandalar) also
  gives more pulses.
- **Rank cards:** Frost Nova, Frost Armor and Mage Armor have none,
  since nothing in them scales.
- **Frost Armor** answers melee hits on the tower: a retaliation card,
  left out of the boss-alone build. It stays a Frost card for the draft.
- **Counterspell** counters the cast that ends first, as every interrupt
  does.
- **Statuses on one enemy:** Fireball's burn, Pyroblast's burn and the
  ring's catch, at most three of the six entries.
