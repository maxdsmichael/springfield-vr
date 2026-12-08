# Room sheet: kitchen

**Status:** built (the room, its shelved cupboards stocked with mugs, bowls and cereal, the stocked fridge with pourable and breakable malt bottles, the sink and water puddles, the toaster and the working microwave)

## References

- Josh Weinstein's staff floor plan (downstairs, top right) for where the room sits.
- The show, seasons 3 to 8: lavender walls, a yellow and green chequered floor, orange cupboards with purple doors and blue counters, the round table with a blue cloth, the green fridge, the corn-cob curtains over the sink.
- The game's own kitchen, which supplies the loose furniture.

## Size and shell

- **Room:** 4.4 m west to east by 4.6 m south to north, a common size for an eat-in kitchen, and the same depth as the TV room beside it.
- **Ceiling:** 2.44 m.
- **Walls, floor, skirting:** lavender walls, 0.3 m floor tiles in yellow and green.
- **Openings:** the TV room arch on the west wall (3.3 m along, 1.2 m wide); the window over the sink on the north wall (1.32 m along, 1.2 m wide, sill at 1.05 m); the hallway arch on the east wall (0.25 m along, 1.0 m wide); the dining room arch on the south wall (2.9 m along, 1.2 m wide).
- **Where it sits in the house:** offset `[4.44, 0]`, east of the TV room.

## Layout

Counters run along the north wall, from 0.7 m in (so the TV room arch opens onto clear floor) to the north-east corner, then down the east wall to the fridge. The sink is under the window, the dishwasher to its left, the stove to its right. The table stands a little west of the middle with four chairs and the high chair, so the fridge door swings clear of the east chair: doors are solid, and a chair in the way would stop it. The display cabinet is on the south wall, the clock on the west wall.

## Props

| Prop | Real size | Tag | From |
|---|---|---|---|
| counters, base and wall cupboards | counter top at 0.91 m, 0.62 m deep; hollow carcasses with interior shelves | fixed / opens | built from sizes |
| blue mug, yellow mug, two cereal bowls, cereal box | inside `wall left` and `wall right` cupboards | grabbable (vessels / cardboard) | CC0 `.glb` models (`models/mug.glb`, `models/bowl.glb`) and box |
| four malt beer bottles, milk carton, OJ carton, ice cream tub | stocked on the fridge and freezer shelves | grabbable (breakable bottles / cartons) | spawned by `fridge.gd` and `bottle.gd` |
| table | 1.2 × 1.2 × 0.75 | fixed | game |
| four chairs, high chair | seat about 0.45 | grabbable | game |
| fridge | 0.8 × 0.82 × 2.05 | opens | game |
| dishwasher, stove | 0.87 and 1.3 high | opens | game |
| range hood, window frame and curtains, clock, paper towel | | fixed | game |
| sink and tap | 0.8 wide; basins 30 cm front to back and 20 cm deep; spout 38 cm over their floor | opens | game sink, made deeper; spout and handles drawn from sizes |
| display cabinet | 0.9 × 0.4 × 1.9 | fixed | game |
| hanging lamp (the orange dome over the table), hanging fruit basket | | fixed, swing when struck | game, shade recoloured |
| toaster, dish rack, blender, coffee maker and its pot | | grabbable | game |
| microwave | its door, start button, glowing readout and spinning turntable | opens (`microwave`) | game + runtime liner, turntable and start button |

The game's counters and cupboards are about twice as wide as real ones for their height, so they are drawn from sizes instead. Things on a counter sit 5 mm above it, so their bases don't flicker through the top.

## Interactive

The fridge and cupboard doors swing open onto hollow shelved interiors. The wall cupboards hold two ceramic mugs (`models/mug.glb`), two ceramic bowls (`models/bowl.glb`) and a cereal box; the mugs and bowls are vessels that hold water or poured drinks. Opening the fridge lights its warm interior bulb and reveals shelves stocked with milk, orange juice, ice cream in the freezer, and four cold amber malt bottles (`bottle.gd`). You can flick or pinch a bottle's crown cap off (`bottle_pop` + `bottle_fizz`), sip from it, pour amber liquid into a glass or onto the counter/floor, throw it to shatter into an amber puddle proportional to how much liquid remained (dry shards if empty), or smash it while holding the neck to keep a jagged broken-bottle weapon in your hand. The lamp and the fruit basket swing when struck. The plates and cup in the dish rack and the salt and pepper on the stove can be carried and thrown. The curtains and the rag on the oven door are cloth, and wiping a puddle with the rag dries it up. A light switch by the dining room arch darkens the room. The sink's two taps run water that spreads across the whole basin floor with cel-shaded ripples before rising and draining, and puddles poured on a counter clamp to its surface and drip over the edge onto the floor. The stove's dials turn. The toaster's lever can be pushed with a fingertip or pinched and pulled down, latches, and pops back up with a bell chime (`toaster_pop`). The microwave door opens onto a warm cavity and glass turntable; shut the door and press its start button to add 5 seconds per press (up to 30 s) on the digital readout, spinning any carried item placed inside to a magnetron hum (`microwave_hum`) until it finishes with `microwave_ding` (opening the door pauses it; metal trips a spark safety cut-out). The glass, mugs, bowls, bottles and plates break when thrown hard.

## Checks

- Counter tops between 0.89 and 0.93 m. Table 0.73 to 0.77 m high. Fridge 1.9 to 2.2 m.
- Four cameras: from the TV room arch looking east, from the hallway arch to the sink, from the sink to the table, from the dining room arch to the stove.

## Open questions

- The wall phone and the corn-cob pattern on the curtains are missing: the game's kitchen has neither.
