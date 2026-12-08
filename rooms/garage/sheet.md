# Room sheet: Garage

**Status:** built (first pass: the big door on its button, Marge's car, the workbench and pegboard with tools to take, shelves, the bare bulb on its chain, the house door)

## References

- The show's garage: Marge's pink station wagon, Homer's workbench, a bare bulb, concrete floor and plain walls. No pink here.
- The game's garage supplies the car, the workbench (with screwdrivers, a drill and a vice), the pegboard (hammer, level, tape measure, two saws), the garden-tool rack, the kettle barbecue and the coiled hose.

## Size and shell

- **Room:** 5.6 m west to east by 5.84 m south to north, as the shell was. **Ceiling:** 2.44 m.
- **Walls, floor, skirting:** the garage's own colours in docs/style.md ("Garage"): pale grey walls, a concrete floor in 1.4 m slabs of two greys.
- **Openings:**
  - kitchen hallway: west wall, 4.04 m along, 0.90 m wide, 2.03 m high, an arch, with the house door in it. The door belongs to this room: it swings into the garage (hinged north, up to 85 degrees, where it stands along the west wall), so the hallway keeps its plain opening of the same type and size. Lavender like the hallway's doors, with a pink frame (the hallway's trim colour), so the hallway side matches.
  - driveway: south wall, 0.35 m along, 4.90 m wide (a 16 ft double door), 2.13 m high, square. Behind it is a flat sky panel (`"backdrop": "sky"`) with a painted street on it (boxes in the wall's thickness: lawn either side of the driveway, the kerb, the street, a lawn and a hedge across it). The yard isn't built.
- **Where it sits in the house:** offset `[10.52, -3.64]` (ground floor). West to the kitchen hallway (and the dining room's east wall, back to back), north to the rumpus room. South and east are outside.

## Layout

Marge's car stands nose in, a little west of middle (x 1.3 to 3.3, y 0.25 to 5.15), its tailgate a quarter metre from the big door. The house door is in the west wall by the car's front wheel; the wall button for the big door is just south of it, at 1.25 m. The garden-tool rack hangs on the west wall beside the car, the steel shelves stand in the south-west corner.

Along the east wall: the hose on its tap near the big door, the workbench (y 2.2 to 4.1) with its backboard, and the barbecue in the north-east corner. The pegboard hangs on the north wall east of the car, over the walkway between the car and the bench (1.55 m wide). The bulb hangs over that walkway, the opener on the ceiling over the car.

The big door runs in two tracks: straight up beside the doorway, round a bend of 0.2 m, then straight back under the ceiling. Up, it lies flat at 2.31 to 2.36 m, from the wall back to 2.37 m, clear of the car's roof (1.45 m) and the bench's top shelf (2.0 m), and short of the opener.

## Props

| Prop | Real size | Tag | From |
|---|---|---|---|
| marges car | 4.9 × 1.95 × 1.45 (a 1980s wagon is 4.8 to 5.0 long) | fixed | game, squeezed narrower and lower than the game draws it |
| big door | 4.99 × 2.16, four sections | moves (behaviour garage_door) | built from sizes, off-white, a rib on each section and a handle |
| door tracks, opener, rail | opener 0.36 × 0.46 × 0.18 | fixed | built from sizes |
| wall button | plate 0.08 × 0.12, red button 4 cm | fixed, button | game picture frame for the plate, button added |
| workbench | 1.9 long, 0.72 deep, top at 0.9, backboard and shelf to 2.0 | fixed | game |
| screwdriver, big screwdriver | 0.39 and 0.49 long | grabbable, metal | game, off the bench's backboard (wall clips stay mounted on the backboard) |
| drill | 0.3 × 0.56 high | grabbable, plastic, 1.4 kg | game, off the backboard |
| pegboard | 1.2 × 0.75, with real fixed metal hooks | fixed | game, with all pegboard hooks kept on the board when tools come off |
| hammer | 0.34 long | grabbable, metal, 0.6 kg | game, off its two pegboard hooks |
| level | 0.48 long | grabbable, wood, 0.48 kg (`spirit_level`) | `models/spirit_level.glb` (CC0): yellow/aluminium I-beam carpenter's level with three working air-bubble vials |
| tape measure | 0.086 across | grabbable, plastic, 0.38 kg (`tape_measure`) | `models/tape_measure.glb` (CC0): pullable steel blade, thumb lock, and spring retraction with haptics + CHUNK |
| small saw, big saw | 0.47 and 0.65 long | grabbable, metal | game, off their pegboard hooks |
| wrench | 0.235 long | grabbable, metal, 0.35 kg | `models/wrench.glb` (CC0): forged chrome combination spanner with 15° open jaw and 12-point ring |
| steel shelves & four cardboard boxes | 1.2 × 0.4 × 1.8 shelves; 4 boxes (3.8–6.8 kg) | fixed shelves; grabbable paper boxes | built from sizes |
| garden tool rack & four yard tools | 1.18 wide rack; leaf rake, garden rake, yard broom, shovel | fixed rack & pegs; grabbable wood tools (1.4–2.2 kg) | game, split so all four tools come off the pegs and hang back on them |
| trash can | 0.41 across, 0.56 high | grabbable, metal, 6.5 kg | `models/trash_can.glb` (CC0): open hollow corrugated galvanized-steel trash can with side handles |
| barbecue & barbecue lid | 0.95 high, lid 2.2 kg | grabbable, metal, 14.0 kg (`barbecue`) | game, physically hollow open kettle bowl with charcoal briquette bed + loose domed lid |
| lighter fluid 1 & 2, garage lighter | 0.215 high bottles; 0.24 long clicker lighter | grabbable, plastic (`lighter_fluid`, `grill_lighter`) | `models/lighter_fluid.glb` & `models/grill_lighter.glb` (CC0) on shelf 3 |
| workshop clock | 0.28 across | fixed (`mantel_clock`) | round wall clock showing real local time |
| garden hose | 0.8 high coil | fixed | game, less the middle loop of its three (1,888 faces, not 2,464) |
| ceiling bulb | ceiling plate 0.1 across, socket 6 cm, bulb 7 cm, chain to 1.93 m | fixed (lamp) | a small game block made flat for the plate (8 faces; the game's ceiling lamp made small was 400); socket, bulb and chain added |

## Interactive

- **The big door** (behaviour `garage_door`, `godot/behaviours/garage_door.gd`). Press the red button by the house door: the opener hums and the door goes up its tracks, section by section round the bend, to lie flat overhead. It stops at the top with a clunk and the hum stops. Press again: it comes down and settles with a thud. Press while it moves and it stops; the next press sends it the other way. A thrown thing that hits the button or its plate presses it. Nothing stops it: hands and things in its way are passed through. Eight seconds end to end, easing in and out. "Tidy the room" shuts it at once. It does no work while it stands still. Why sections: a door in one piece, its foot in the side tracks and its top in the ceiling tracks, sweeps through the back of the car as it tips; sections bend round the corner and stay close to the track.
- **The house door** swings into the garage by either knob (shared doors part), latches when let go nearly shut, and opens up to 85 degrees, where it stands along the west wall clear of the car.
- **Tools and hooks:** the hammer, spirit level, tape measure, both saws and the combination spanner come off the pegboard, the two screwdrivers and the drill off the bench's backboard, and the leaf rake, garden rake, yard broom and shovel off the west-wall rack—leaving every metal hook, clip and peg mounted on its board. Bringing any tool back to its hook and letting go hangs it back on the hook with a clink (`has_place`), and "Tidy the room" hangs them all back.
- **Spirit level** (`behaviours/spirit_level.gd`): three glowing acrylic spirit vials (horizontal level, vertical plumb, 45° mitre) whose air bubbles glide smoothly toward whichever end is tilted higher, sleeping at zero cost once settled.
- **Locking tape measure** (`behaviours/tape_measure.gd`): hold the case in one hand and pinch either the metal end-tang OR any point along the extended yellow steel ribbon with the other hand to pull hand-over-hand out to the full 2.5 m (ticking every 4.5 cm). Tap the controller's top thumb button (`A`/`X`/`B`) one-handed (or pull trigger / touch the 3D red slider) to click the lock IN or OUT; unlock and the coil spring rushes the blade back into your palm with accelerating Quest-resonant VCM haptics and a weighty two-stage `tape_chunk` CHUNK.
- **Open-bowl kettle barbecue & *Treehouse of Horror I* fireball** (`behaviours/barbecue.gd`, `lighter_fluid.gd`, `grill_lighter.gd`): both the galvanized trash can and the kettle barbecue use compound 8-wall open hollow colliders so tossed items drop straight inside onto the coals (and the domed `barbecue lid` lifts off separately). Squeeze a yellow `lighter fluid` bottle one-handed to squirt an arcing stream onto the charcoal briquettes, then click the piezo `garage lighter` one-handed to ignite: a light squirt lights steady glowing cooking coals (`fire_crackle`), while soaking the coals (`>= 0.18 L`) unleashes Homer's iconic *Treehouse of Horror I* (S02E03) towering cel-shaded mushroom-cloud fireball (`fireball_boom`) and flashes the night sky nuclear orange!
- **Heavy movable props:** the four cardboard boxes on the steel shelves (3.8–6.8 kg), the galvanized steel trash can (6.5 kg), and the kettle barbecue (14 kg) can all be picked up—lagging behind one hand and lifting responsively when grabbed with both hands.
- **Cordless power drill & bench vice** (`behaviours/workbench.gd`): grabbing the drill off the backboard seats its pistol handle in your palm; analog index trigger controls variable chuck speed, pitch-shifted `drill_whir` whine and VCM motor torque, while the holding hand's top thumb button clicks the 3D cross-bolt between forward and reverse one-handed (and unscrews the TV room air vent's mounting screws!). Turning the steel T-bar crank on the front of the bench opens and closes the vice jaw.
- **Spraying garden hose** (`behaviours/garden_hose.gd`): twist open the red east-wall spigot wheel and grab the solid brass nozzle (tethered by an 8-segment 4.6 m flexible green rubber hose) to spray an arcing ballistic cel water jet across the garage or driveway—feeding a real `Water` stream that diverts off your VR fingers, fills buckets/pots/mugs, washes soot off singed hands, and splashes puddles!
- **Marge's station wagon** (`behaviours/marges_car.gd`): grab the driver's door/seat on the west side to sit behind the wheel facing north; press the steering-wheel horn pad (`moving car horn`) to blast `car_horn`, and pull the chrome dashboard headlight knob (`moving car headlights`) to light twin cel front headlight beams and ruby rear taillights.
- **The bulb:** hook a finger over its pull chain's ball and pull down: it clicks, the bulb goes out and the garage goes dark. Pull again and it lights the garage. It is the room's light (`ceiling` in its name); the garage has no wall switch.

Dev shots of things in use, taken in the app and looked at (not in git): the door part way up and all the way up from beside the car, the door shut from the north end, a hand holding the hammer on the pegboard, a finger pulling the chain with the room dark, the house door open from both sides.

## Easter eggs

None.

## Checks

- Ceiling 2.4 to 2.5 m. Car 1.8 to 2.0 wide, 4.7 to 5.1 long, 1.35 to 1.55 high. Workbench 0.6 to 0.8 deep, 1.5 to 2.2 long, 1.8 to 2.1 high with its backboard. Pegboard 1.0 to 1.4 wide. Wrench 0.18 to 0.3 long. Barbecue 0.85 to 1.05 high. Tool rack 1.4 to 1.7 high. Bulb plate 0.08 to 0.14 across. Button plate 0.1 to 0.14 high.
- Four cameras: from the house door toward the big door, from the big door toward the north-west, from the north end by the pegboard toward the south-west, and from the walkway toward the workbench.
- Test: `godot/tests/rooms/garage.gd`. It runs the big door in 2 seconds instead of 8 (the behaviour's `seconds`), so the house test stays short. A fake fingertip presses the wall button: the door starts up and hums, stops when pressed again, comes back down and shuts with the hum off; pressed again it runs all the way up, where the test checks it lies flat between 2.05 and 2.4 m, reaches over 2 m back, stays clear of the car's roof and short of the opener. The tape measure, thrown at the button, presses it and starts the door down; tidying shuts it. A hand opens the house door by its knob and lets it latch; opened to its limit it stays clear of the car and the north wall. Each of the nine tools is taken, carried off its wall, dropped, checked for its material, and put back by tidying. The bulb's chain darkens and lights the garage.

## Open questions

- Only Marge's car: the room is 5.6 m wide, a little narrow for two cars (6 m or more). Widen it east (only the outside is there), and add Homer's car?
- The colours are from the game's garage, not sampled from the show. Is there a clean frame of the garage from the show to sample?
- The big door opens onto a painted street on a flat panel, as the back door does. Where should the driveway really go once the front yard is built?
- The game's barbecue, hose and garden-tool rack are there as set dressing and do nothing. Should any of them work (the barbecue's lid, the hose)?
- A wall light switch by the house door, as well as the chain? The bullets give the room only the chain.

## Sounds

| Name | What it is | Made by |
|---|---|---|
| `garage_door_hum` | the opener's motor and chain while the door moves, a one-second loop | tools/sounds/garage.py |
| `garage_door_thud` | the door meeting the floor | Kenney recording (godot/sounds/CREDITS.md) |
| `garage_door_clunk` | the door reaching the top, then the opener's relay clicking off | Kenney recording (godot/sounds/CREDITS.md) |
| `tape_tick`, `tape_zip`, `tape_chunk` | the tape measure's spring ticks, steel-blade retraction zip, and final tang CHUNK | Kenney recordings (godot/sounds/CREDITS.md) |
