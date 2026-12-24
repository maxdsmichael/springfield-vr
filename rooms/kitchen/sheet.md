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
- **Openings:** the TV room arch on the west wall (3.3 m along, 1.2 m wide); the window over the sink on the north wall (1.46 m along, 0.97 m wide, sill at 1.06 m); the hallway arch on the east wall (0.25 m along, 1.0 m wide); the dining room arch on the south wall (2.9 m along, 1.2 m wide).
- **Where it sits in the house:** offset `[4.44, 0]`, east of the TV room.

## Layout

Counters run along the north wall, from 0.7 m in (so the TV room arch opens onto clear floor) to the north-east corner, then down the east wall to the fridge. The sink is under the window, the dishwasher to its left, the stove to its right. The table stands a little west of the middle with four chairs and the high chair, so the fridge door swings clear of the east chair: doors are solid, and a chair in the way would stop it. The display cabinet is on the south wall, the clock on the west wall.

## Props

| Prop | Real size | Tag | From |
|---|---|---|---|
| counters, base and wall cupboards | counter top at 0.91 m, 0.62 m deep; hollow carcasses with interior shelves; 20 doors that open to a right angle | fixed / opens | built from sizes |
| blue mug, yellow mug, two cereal bowls, cereal box | inside `wall left` and `wall right` cupboards | grabbable (vessels / cardboard) | CC0 `.glb` models (`models/mug.glb`, `models/bowl.glb`) and box |
| six-pack of beer, milk carton, OJ carton, ice cream tub | stocked on the fridge and freezer shelves | carry the pack or take one bottle | stocked by `fridge.gd`, `six_pack.gd` and `bottle.gd` |
| table | 1.2 × 1.2 × 0.75 | fixed | game |
| four chairs, high chair | seat about 0.45 | grabbable | game |
| fridge | 0.8 × 0.82 × 2.05; capped cabinet shell and capped doors with moulded inner liners, gaskets and retainer bars | opens | game + `fridge.gd` |
| dishwasher | 0.6 × 0.62 × 0.87: a hollow steel tub, a door that folds down flat, two wire racks on slides, a start button on the control strip | opens (`dishwasher`) | CC0 `.glb` model (`models/dishwasher.glb`) |
| stove | 1.3 high | opens (`stove`) | game + 4 cel-shaded gas flame crowns |
| oven | the inside of the stove: a hollow enamel cavity 0.65 × 0.5 × 0.52, a heating element on its floor, two wire racks on slides | opens (`oven`) | CC0 `.glb` model (`models/oven.glb`) |
| range hood | 0.76 × 0.5 × 0.12 | fixed (`range_hood`) | game + front work-light and exhaust blower push buttons |
| window and curtains | 1.16 m frame | gather either curtain | game frame and cloth with an [original corn print](../../godot/textures/corn.svg) |
| wall phone | 0.24 m tall | lift the receiver and press the keys | [wall phone model](../../models/models.json) |
| sunburst clock | 0.35 m tall | hands follow local time | game |
| paper towel | 0.30 m wide | pull off a sheet, then wipe a spill with the folded towel | game roll and a procedural sheet |
| saucepan, kitchen lighter | on east and north-east counters | grabbable (`vessel` / `grill_lighter`) | CC0 `.glb` models (`models/saucepan.glb`, `models/grill_lighter.glb`) |
| sink and tap | 0.8 wide; basins 30 cm front to back and 20 cm deep; straight centered spout 38 cm over their floor | opens | game sink, made deeper; straight pivoting spout and mirrored wrist-lever handles drawn from sizes |
| display cabinet | 0.9 × 0.4 × 1.9 | opens | game doors, pulls and drawer front, with a fitted tray |
| hanging lamp (the orange dome over the table), hanging fruit basket | | fixed, swing when struck | game, shade recoloured |
| toaster, dish rack, blender, coffee maker and its pot | | grabbable | game |
| microwave | its door, inlaid 12-key membrane touchpad, recessed VFD glass readout, mechanical door-release bar and spinning turntable; solid between its shell and its cavity | opens (`microwave`) | game + five solid fillers, a back on its door, flush control panel (`textures/microwave_pad.png`), liner and turntable |

The game's counters and cupboards are about twice as wide as real ones for their height, so they are drawn from sizes instead.

**Cupboards, fitted as a kitchen fitter would.** Every door opens to a right angle and no further, about the outer corner of its hinge edge, so no door turns into its neighbour. Where the north run meets the east run, both corner doors hang from the end away from the corner, and each run has a plain filler strip in the corner (8 cm below, 6 cm above): the corner is a blind block with two flat faces. The east runs have a 5 cm filler beside the fridge, and the sink unit 3 cm at each end, so no knob meets the fridge, the dishwasher door or the stove. The east base run has four doors and the east wall run five, all hung from their south end. Behind every gap between two doors is a stile, so the inside never shows between them.

**Dishwasher and oven.** The dishwasher is a model, not the game's block: its door turns down about its bottom edge to lie flat 13 cm off the floor, and its racks slide out over it. The oven is a model set inside the game's stove, behind the stove's own door. In both, a rack comes out only while the door lies wide open, and while a rack is out the door stops against it: push the rack in and the door lifts (`oven.gd` keeps them apart for both). The microwave's and the oven's doors, hollow trays in the game, are closed at the back (`cap` on the part), so nothing shows through an open door. Things on a counter sit 5 mm above it, so their bases don't flicker through the top.

## Interactive

**Display cabinet behind the table.** Pull either knob to swing that glass door out up to 100°. The three plates, four glasses and vase come off the shelves. The original two pulls below open one hollow drawer. Tidying puts everything back and closes it.

The fridge and cupboard doors swing open onto hollow shelved interiors. The wall cupboards hold two ceramic mugs (`models/mug.glb`), two ceramic bowls (`models/bowl.glb`) and a cereal box; the mugs and bowls are vessels that hold water or poured drinks. Opening the fridge lights its warm interior bulb and reveals shelves stocked with milk, orange juice, ice cream in the freezer, and a six-pack of cold amber beer. Take it by the red handle, or lift one bottle by the neck. Both hands work. Put an upright bottle back into any empty pocket. The pack gets lighter as you empty it. Tip it upside down and the bottles fall out. You can flick or pinch a bottle's crown cap off (`crown_cap`), sip from it, pour amber liquid into a glass or onto the counter/floor, throw it to shatter into an amber puddle proportional to how much liquid remained (dry shards if empty), or smash it while holding the neck to keep a jagged broken-bottle weapon in your hand. The lamp and the fruit basket swing when struck. The plates and cup in the dish rack and the salt and pepper on the stove can be carried and thrown. The two sink curtains carry an original corn print that gathers with the folds. The curtains and the rag on the oven door are cloth, and wiping a puddle with the rag dries it up. A light switch by the dining room arch darkens the room. The sink's mirrored quarter-turn wrist-lever taps (hot red on the left turning counter-clockwise forward, cold blue on the right turning clockwise forward) run water from the centered straight-ahead spout (`0.42 L/s` full on, pivoting `-58°..+58°` left or right across either bowl) that spreads across the whole basin floor with cel-shaded ripples before rising and draining, or pools on the stainless-steel middle divider between the two bowls and splits into two streams cascading into both basins at once; putting a VR hand under the running stream physically intercepts it right on your visible 4-finger hand mesh, patters with cool droplet haptics, washes soot off a singed hand, and cascades a diverted stream off your tilted fingertips. Puddles poured on a counter clamp to its surface and drip over the edge onto the floor. Turning the stove's four front dials sparks and ignites cel-shaded blue/orange gas burner crowns (`stove.gd`): holding a hand in a flame singes your cartoon yellow fingers with a temporary charcoal soot smudge and rising smoke wisps, water-filled vessels (`saucepan`, mugs, bowls) heat up and boil with steam, flammable props scorch, and the back dial switches the oven on: its element glows orange at once, the cavity takes about 20 seconds to get hot and a minute to cool, and what is left inside gets hot with it (water in a mug or a pan warms and steams, paper, wood and cloth scorch, a hand laid on the element is singed). The range hood above has push buttons for its under-hood work light and exhaust blower (`range_hood.gd`), which pulls stove smoke upward. The west-wall sunburst clock ticks to the user's real local time. The toaster's lever is the game's whole lever, knob and stem: it runs 5 cm straight down its slot, latches near the bottom, and two seconds later pops back up with its ding (`toaster_pop`). The countertop blender (`blender.gd`) spins a vibrant cel smoothie vortex (`blender_run`) from its front button or one-handed trigger/thumb while held. The drip coffee maker (`coffee_maker.gd`) is switched by the rocker switch the game drew on its front, which lights up while it brews. Coffee (`#33190D`) drips from the underside of the filter basket straight down into the glass `coffee pot` standing under it, a `Vessel` that pours into mugs; with the pot taken away it drips onto the warming plate. The under-counter dishwasher (`dishwasher.gd`) has a door a hand folds down flat and two wire racks a hand pulls out over it; things set in a rack ride with it. Door shut, its button runs a hot-water wash cycle (`dishwasher_run`) that cleans what lies inside. It runs only with the door shut: opening the door part way through holds the wash (the lamp goes amber) and shutting it carries on; the button stops it. Its sound comes from the tub. The oven's racks slide out over its open door the same way, and its element glows when the back dial is on. A hand takes the tap's spout by its arm and swings it over either basin. The wall-mounted `paper towel` roll (`paper_roll.gd`) unrolls and tears full-width (`0.26 m`) paper-towel sheets that rapidly wipe up water puddles. The microwave features a see-through smoked glass door window (closed around its frame bezel at the back so nothing shows through an open door, while letting you watch items spin inside the warm lit cavity), a flush inlaid 3D 12-key membrane touchpad (`1..9`, `STOP`, `0`, `START/+5s`), a green VFD readout recessed behind the control glass (`0.4 mm` proud of its dark window, never floating in front of the door), and a mechanical `DOOR` release push-bar below the keypad. The glass, mugs, bowls, bottles and plates break when thrown hard.

## Checks

- Counter tops between 0.89 and 0.93 m. Table 0.73 to 0.77 m high. Fridge 1.9 to 2.2 m.
- Twelve cameras. Four cover the room: from the TV room arch looking east, from the hallway arch to the sink, from the sink to the table, from the dining room arch to the stove. Eight stand where the 2026-12-08 review looked: the dishwasher, the oven, the counter corner, the wall cupboards, the microwave, the sink and tap, the toaster's lever, the coffee maker.
- `godot/tests/rooms/kitchen.gd` checks the cupboard doors' swing, the corner doors wide open, the dishwasher's door and racks, the oven's racks and element, that the microwave is shut in on every side, the spout taken by its arm, the saucepan set down on each burner, the dishwasher held by its open door and carrying on, a handle running the water and the stream leaving the nozzle wherever the spout is swung, the oven warming up and heating what is in it, the brewer's rocker and where its coffee leaves the basket, the toaster's lever going straight down and popping up with its snap and a bell that rings on after it (`toaster_ding`; until that is recorded, the doorbell's bell an octave up), and the microwave's door, START key and clock.

- Check the corn print as you gather each curtain. Lift the wall phone receiver to your ear and listen for the dial tone to stop when you hang up.
