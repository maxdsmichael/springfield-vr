# Room sheet: Basement

The basement has a laundry, a workbench, shelves for spare supplies and a short bowling mat beside the stairs. Keep the lane clear along the centre beam so you can carry a basket to the washer.

## References

- Decision D7: a basement, reached by stairs at the end of the kitchen hallway. The show's basement is an unfinished one: bare walls, a furnace, a washer and dryer, Homer's workbench, junk in boxes, and a bare bulb on a chain.
- The game has no basement. The original machines use reshaped boxes and parts built from sizes. Sixteen more models, including the utility tub, water heater, storage rack and bowling set, come from `tools/blender/make_basement.py`.
- Real sizes: a washer or dryer is 0.69 m (27 in) wide, about 0.7 m deep and 0.91 m to its top, with a control panel up to about 1.15 m; a top-loader's tub opening is about 0.45 m; a dryer door about 0.5 m across, its middle about 0.5 m up. An upright gas furnace is about 0.6 to 0.8 m wide and 1.4 to 1.5 m tall, with its plenum and ducts above. A workbench is 0.86 to 0.92 m high, 0.6 m deep and 1.5 to 1.8 m long. A claw hammer is about 0.3 m long. A bare bulb hangs 5 to 10 cm below its holder.

## Size and shell

- **Room:** 9.77 m west to east by 4.6 m south to north. The kitchen hallway's room widened it from 8.84 m to reach under the hallway as far as the stairs.
- **Ceiling:** 2.44 m.
- **Walls, floor, skirting:** the show's slate-blue walls, a grey-mauve concrete floor and a dark teal boarded ceiling, sampled from S08E18 (docs/style.md, "Basement"). The beam is the show's orange wooden joist, the posts dark wood.
- **Openings:** none. The only way in is the stairs.
- **Where it sits in the house:** offset `[0, 0, -2.74]`, 2.74 m below the ground floor, under the TV room, the kitchen and the west part of the kitchen hallway.

## Layout

The stairs come down along the east wall from the north (x 9.08 to 9.77, y 0.66 to 4.0), with their banister on the west side, so you step off at the south-east corner facing south. The bare bulb hangs just west of the foot of the stairs, its chain at hand height as you step off. A wooden beam runs down the middle of the ceiling from the west wall to the stairs on three posts, the last at the foot of the stairs, so it never crosses the flight.

The laundry takes the north-west corner. A shelf for detergent and towels sits above the machines, clear of the washer lid. The folded washing sits between the two dryer controls so you can reach straight in to press the button or turn the dial. The deep sink is next to the dryer. The furnace, hot water tank and steel rack continue along the north wall. Joists meet the main beam on either side and stop before the stairwell.

The workbench faces north. A stool stands in front of it and two loose boards stand beside it. Two small oak kegs and a crate share the far corner with the boxes. The bowling mat runs south from the shelves, between the last two posts. The ball starts at the shelf end.

## Props

| Prop | Real size | Tag | From |
|---|---|---|---|
| stairs and banister | 14 steps, 2.74 m rise; the banister stands 5 mm in from the flight's open side | fixed | built by the kitchen hallway's room (spec `stairs`, `railings`) |
| bare bulb (`ceiling light`), holder, socket, pull chain | holder 0.11 across; bulb 7 × 12 cm; chain to 1.95 m | fixed, lamp | game ceiling lamp made small (holder); the rest from sizes (`add`) |
| washer (top-loader) | 0.69 × 0.7, top at 0.91, panel to 1.17 | opens | a game box (its foot); the rest from sizes (`add`) |
| washer lid, drum, agitator, dial, start button | lid 0.59 × 0.56; drum 0.44 across | hinge, spin, knob, button | built from sizes |
| dryer (front-loader) | 0.69 × 0.7, top at 0.91, panel to 1.17 | opens | a game box (its back); the rest from sizes |
| dryer door, drum and vanes, dial, start button | door 0.51 across; drum 0.42 across, 0.52 deep | hinge, spin, knob, button | built from sizes |
| furnace, plenum, ducts | 0.75 × 0.68 × 1.45; plenum to 1.75; trunk 0.5 × 0.3 along the ceiling, 8.9 long | fixed | a game box (its cabinet); the rest from sizes |
| workbench top, legs, shelf | 1.8 × 0.66, top at 0.91 | fixed | `worktop.glb` on rails and legs |
| workbench drawers | 0.46 × 0.58 × 0.85 | three open drawers | `cupboards` with `drawer_bars` and 37.5 cm of travel |
| tape measure | 8.6 cm wide, top drawer | grabbable | `tape_measure.glb` with pull-out tape and thumb lock |
| shop rags and sample tin | middle and bottom drawers | grabbable | `folded_towels.glb` and `paint_tin.glb` |
| pegboard | 1.6 × 0.75, holes 7.5 cm apart | fixed | `dots` in the board surface and a frame with hooks in `tool_hooks.glb` |
| hammer and wrench | 30.75 cm and 24.5 cm | grabbable, metal | `bench_hammer.glb` and `wrench.glb` |
| screwdrivers | 23.3 cm | grabbable, metal | `flat_driver.glb` and `cross_driver.glb` |
| ruler | 30 cm, marks every 5 mm, supported on the hammer’s row above the screwdriver handles | grabbable, wood | `bench_rule.glb` |
| box big, box small, box tall, box under bench | 0.42 to 0.55 wide, 1.5 to 2.5 kg | grabbable, paper | game boxes, coloured cardboard, with taped tops (added and joined) |
| beam and three posts | 0.12 × 0.2 beam; 0.1 posts, wooden | fixed (walls) | built from sizes |
| sink and taps | 78 cm wide | fixed, two turning handles | original tub with the shared tap |
| storm gauge | 28 cm across, centred 1.56 m above the floor | fixed | `round_plate.glb` with a live dial |
| steel rack | 1.85 m tall | fixed | original rack with bins, towels, paint and crates |
| water heater | upright, beside the furnace | fixed | wall elbow clears the overhead trunk |
| gooseneck lamp | 26 mm push button on the base | switches independently | `work_light.glb` with the shared lamp behaviour |
| spirit level | 48 cm long | grabbable, metal | same aluminium rails and three live vials as the garage |
| practice set | 3.1 m mat, 21 cm ball, six pins | fixed mat, loose pins and ball | original models |

## Interactive

- Turn either tap and fill a cup at the sink. The tub drains. The kegs can be carried, and the bottles move with their crate.
- Above the sink, watch the blue rain needle move first. The red needle follows as water reaches the downpipes. The green lamp between them shows whether the house has power.
- Press the cream button on the lamp base to light the worktop. Press it again to switch off. Listen for a different click each way.
- Roll the level about its long edge to check the centre bubble stays put. Tip one end up and the bubble follows. The vial at one end reads vertical and the other reads 45°. Set the level down anywhere.
- Roll the purple ball down the mat. The six pins can be picked up, stood on end and knocked down. Use “Tidy the room” to set up another round. It also turns off the taps and bench lamp.

- **Washer** (shared hinge and spin, behaviour `laundry`). Lift the lid by its front lip; it stays where you leave it, and shuts with a clunk. Reach in and take the drum by its rim: it turns with the hand round the blue agitator, ticking, and runs on a little when let go. Twist the dial: it clicks round from setting to setting. Press the red button with the lid down: the drum turns by itself, sloshing and humming, for six seconds, then the buzzer. Lift the lid mid-run and it stops; press the button with the lid up and it only gives a short buzz. With the lid up it stands in front of the dial, as a real top-loader's lid rests against its backsplash, so shut it to reach the dial.
- **Dryer** (the same). The round door swings out on its west side, up to 120 degrees. The drum, with its two vanes, turns with a hand on its rim; the dial clicks; the button runs it, tumbling, while the door is shut.
- **Bare bulb** (behaviour `lamp`). Hook a finger over the little ball and pull: the bulb goes out and the basement goes dark; pull again and it lights. It is the room's light (it has "ceiling" in its name). The basement has no wall switch.
- Pull a silver handle with one hand and lift the contents with the other. The top drawer has a locking tape measure. Pull out the tape by its metal end and press the lock to hold it there. The other drawers hold shop rags and a small paint tin.
- **Gas furnace** (`behaviours/furnace.gd`). Swing open the hinged sheet-metal lower burner door (`moving furnace burner door`) to reveal the dark firebox and four roaring blue-and-orange cel gas burner ribbons (`Fire.GROUP`).
- Lift the hammer off both pegs above the lamp, slide the wrench off its pin or take either screwdriver or the ruler. Release a tool near its support to hang it again.
- **Cardboard boxes** can be picked up, carried and thrown: paper, light (1.5 to 2.5 kg), landing dead. They aren't stacked: a box taken from under another would leave the top one standing in the air until something knocked it.
- The cardboard boxes use `cap` to close the missing faces. The furnace has a west side and a floor. The dryer's west side reaches its back. Each drum turns on a short shaft that joins it to its machine.
- **Tidy the room:** the lid and door shut, the drums stop and turn back, the machines stop, the drawers shut with the tape measure back in, the tools hang on their pegs again, the boxes go back, and the bulb comes on.

### Spec of a laundry machine (behaviour `laundry`)

`godot/behaviours/laundry.gd` needs three parts on the prop: one with a `spin` (the drum), one with a `hinge` (the lid or door), one with a `button` (start). The drum's own parts (agitator, vanes, the drum's floor or back) ride on it with `"on"`. The run sound is `<prop name>_run`, so a prop named `washer` plays `washer_run`; the drum turns at 5 radians a second for a washer, 3.5 for a dryer, 4 for anything else.

## Easter eggs

**Globex Hardware Dept.** Look beside the box on the bottom shelf of the workbench. The grey and lilac prop is a nod to *You Only Move Twice*. Its little red and cream inventory plate reads **GLOBEX** on either side. The tag and its number, **08-02**, are our own addition.

## Checks

- Washer and dryer 0.66 to 0.72 m wide (the washer's flattened foot 0.6 to 0.68); dryer's body 0.85 to 0.95 m high. Furnace cabinet 1.3 to 1.6 m. Workbench top 0.86 to 0.94 m off the floor. Bulb holder 8 to 14 cm across. Hammer 0.28 to 0.34 m, wrench 0.2 to 0.28 m. Boxes 0.45 to 0.65 m wide and 0.35 to 0.55 m tall.
- Nine cameras cover both corners, the stairs, the laundry machines, workbench, furnace, utility sink, storage rack and bowling set.
- The room test turns a tap, checks water in the sink and rolls the ball into the pins. It tests both lamp clicks and their light, all three vials, five tools coming off and going back, and a two-handed pickup from each drawer. Tidying must reset them.
- The room test, `godot/tests/rooms/basement.gd`, works each machine's dial, lid or door, drum and button by hand (a refused start while open, a run stopped by a hand opening the lid or door, a whole run to the buzzer), listens for the clunk, ticks, rumble and buzz, pulls the bulb's chain twice, slides the top drawer out with the tape measure in it, carries the hammer and a box, then tidies and checks it all went back. The stairs are walked by the kitchen hallway's test.

## Open questions

- The room's own colours are sampled (docs/style.md, "Basement"). The washer, dryer, furnace and boxes are still picked: neither sampled episode shows them clearly. The workbench comes from a season 2 episode, outside the 3 to 8 range, because no later one in the search showed it.
- The six-pin set is an original addition. A full-size games table would block the path to the laundry.
- The water heater’s gauge is decorative.
- A hinge follows a hand a little behind it, more so for a big lid like the washer's (the shared hinge sets only its turn, and the joint takes some of it). It catches up in a fraction of a second; noticed while writing the test, not changed here.
- Looking up the stairwell from the foot of the stairs, the kitchen hallway's stairwell (pink walls, and the basement door at the top) shows above the basement ceiling. That is the hallway itself, seen up the opening: the well is lined from the basement ceiling (2.44) to the hallway floor (2.74) on all four sides. In the build's check shot 3 the banister's upper balusters, seen end-on, draw as a dark zigzag; the app draws them cleanly.
- The well in the basement ceiling is as long as the flight (y 0.66 to 4.0), but the hole in the hallway floor above it starts at y 1.44. A lid in the ceiling colour (`stairwell lid`, a box just under the hallway floor) closes the top of the well south of the hole, so looking up from the stairs you see ceiling there, not a black patch.
- The ceiling bulb lights the whole room. The bench lamp has its own button.

## Sounds

Only the cycle buzzer comes from `tools/sounds/basement.py`. The washer, dryer, latches and drums use [recordings](../../godot/sounds/CREDITS.md).

| Sound | What it is |
|---|---|
| `washer_run` | the washer running: a motor's hum under water sloshing back and forth, six seconds |
| `dryer_run` | the dryer running: a motor's hum under clothes thudding as the drum turns, six seconds |
| `laundry_done` | the end-of-cycle buzzer (played short and higher when a start is refused) |
| `laundry_shut` | the washer's lid or the dryer's door shutting |
| `laundry_drum` | a soft tick as a drum is turned by hand |
