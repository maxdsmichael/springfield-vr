# Room sheet: kitchen

**Status:** built (the room, its shelved cupboards stocked with mugs, bowls and cereal, the stocked fridge with pourable and breakable malt bottles, the sink with hand-diverting running water, the igniting four-burner gas stove and range hood, the local-time sunburst clock, the toaster and the flush-touchpad microwave)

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
| dishwasher, stove | 0.87 and 1.3 high | opens (`stove` on stove) | game + 4 cel-shaded gas flame crowns and amber oven cavity |
| range hood | 0.76 × 0.5 × 0.12 | fixed (`range_hood`) | game + front work-light and exhaust blower push buttons |
| window frame and curtains, sunburst clock, paper towel | | fixed (`mantel_clock` on sunburst clock) | game + real local-time clock hands |
| saucepan, kitchen lighter | on east and north-east counters | grabbable (`vessel` / `grill_lighter`) | CC0 `.glb` models (`models/saucepan.glb`, `models/grill_lighter.glb`) |
| sink and tap | 0.8 wide; basins 30 cm front to back and 20 cm deep; spout 38 cm over their floor | opens | game sink, made deeper; spout and handles drawn from sizes |
| display cabinet | 0.9 × 0.4 × 1.9 | fixed | game |
| hanging lamp (the orange dome over the table), hanging fruit basket | | fixed, swing when struck | game, shade recoloured |
| toaster, dish rack, blender, coffee maker and its pot | | grabbable | game |
| microwave | its door, inlaid 12-key membrane touchpad, recessed VFD glass readout, mechanical door-release bar and spinning turntable | opens (`microwave`) | game + flush control panel (`textures/microwave_pad.png`), liner and turntable |

The game's counters and cupboards are about twice as wide as real ones for their height, so they are drawn from sizes instead. Things on a counter sit 5 mm above it, so their bases don't flicker through the top.

## Interactive

The fridge and cupboard doors swing open onto hollow shelved interiors. The wall cupboards hold two ceramic mugs (`models/mug.glb`), two ceramic bowls (`models/bowl.glb`) and a cereal box; the mugs and bowls are vessels that hold water or poured drinks. Opening the fridge lights its warm interior bulb and reveals shelves stocked with milk, orange juice, ice cream in the freezer, and four cold amber malt bottles (`bottle.gd`). You can flick or pinch a bottle's crown cap off (`bottle_pop` + `bottle_fizz`), sip from it, pour amber liquid into a glass or onto the counter/floor, throw it to shatter into an amber puddle proportional to how much liquid remained (dry shards if empty), or smash it while holding the neck to keep a jagged broken-bottle weapon in your hand. The lamp and the fruit basket swing when struck. The plates and cup in the dish rack and the salt and pepper on the stove can be carried and thrown. The curtains and the rag on the oven door are cloth, and wiping a puddle with the rag dries it up. A light switch by the dining room arch darkens the room. The sink's two taps run water that spreads across the whole basin floor with cel-shaded ripples before rising and draining; putting a VR hand under the running stream physically intercepts it on your palm, patters with cool droplet haptics, washes soot off a singed hand, and cascades a diverted stream off your tilted fingertips. Puddles poured on a counter clamp to its surface and drip over the edge onto the floor. Turning the stove's four front dials sparks and ignites cel-shaded blue/orange gas burner crowns (`stove.gd`): holding a hand in a flame singes your cartoon yellow fingers with a temporary charcoal soot smudge and rising smoke wisps, water-filled vessels (`saucepan`, mugs, bowls) heat up and boil with steam, flammable props scorch, and the back dial lights the warm amber oven cavity. The range hood above has push buttons for its under-hood work light and exhaust blower (`range_hood.gd`), which pulls stove smoke upward. The west-wall sunburst clock ticks to the user's real local time. The toaster's lever latches and pops back up with `toaster_pop`. The countertop blender (`blender.gd`) spins a vibrant cel smoothie vortex (`blender_run`) from its front button or one-handed trigger/thumb while held. The drip coffee maker (`coffee_maker.gd`) percolates a dark-roast stream (`#33190D`) with rising steam directly into its removable glass `coffee pot` `Vessel`, which pours into mugs. The under-counter dishwasher (`dishwasher.gd`) swings its front door down 80° to glide out the lower wire dish rack, enforces a door interlock, and runs a hot-water wash cycle (`dishwasher_run`) that cleans items placed inside. The wall-mounted `paper towel` roll (`paper_roll.gd`) unrolls and tears full-width (`0.26 m`) paper-towel sheets that rapidly wipe up water puddles. The microwave features a flush inlaid 3D 12-key membrane touchpad (`1..9`, `STOP`, `0`, `START/+5s`), a green VFD readout recessed behind the control glass (`0.4 mm` proud of its dark window, never floating in front of the door), and a mechanical `DOOR` release push-bar below the keypad. The glass, mugs, bowls, bottles and plates break when thrown hard.

## Checks

- Counter tops between 0.89 and 0.93 m. Table 0.73 to 0.77 m high. Fridge 1.9 to 2.2 m.
- Four cameras: from the TV room arch looking east, from the hallway arch to the sink, from the sink to the table, from the dining room arch to the stove.

## Open questions

- The wall phone and the corn-cob pattern on the curtains are missing: the game's kitchen has neither.
