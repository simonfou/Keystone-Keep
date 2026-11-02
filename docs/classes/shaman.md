# Shaman

The Shaman's class content (`Content/Shaman.lua`, strings in
`Locales/enUS_Shaman.lua`).

## Kit

- Unit 90: one rank-1 Lightning Bolt. Tower 1000 health, Armor 40, three
  spell slots.
- Lightning Bolt, the base attack, is the kit card 403: the run owns it
  from the start and drafts its Rank cards.
- Earth Shock is the interrupt.
- Stoneclaw Totem is the placeable, opened by the root node 16.
- Four element slots (Earth, Fire, Water, Air) hold one totem each. A
  totem card replaces the slot's totem and keeps the slot's rank up to its
  own top rank.

## Families

| Family | Starter | Ultimate (node) |
| --- | --- | --- |
| Elemental | Chain Lightning | Chain Lightning, one bolt on every enemy (1) |
| Enhancement | Windfury Weapon | Rage of the Farseer, +50% speed for 20 s (7) |
| Restoration | Searing Totem | Call of the Elements, every totem at rank IV, then a burst (12) |

## Tree

- Elemental: nodes 1-6; Enhancement: 7-11; Restoration: 12-15; the root
  16 after any ultimate.
- Nodes 2, 3, 9, 10 and 13 open a card for the draft.

## Departures from the common rules

- The Shaman keeps its own small ids (abilities 1-39, wards 101-109, pet
  201, kinds 20-30) rather than an id block.
- Its Elemental branch has six nodes; the other classes take five per
  branch.
- Lightning Shield's zaps answer hits on the tower: a retaliation card,
  left out of the boss-alone build.
