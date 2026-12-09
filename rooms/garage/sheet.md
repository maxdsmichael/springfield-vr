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
  - driveway: south wall, 0.35 m along, 4.90 m wide (a 16 ft double door), 2.13 m high, square, open. It leads straight out onto the driveway, which belongs to the front yard (`rooms/front-porch`, `outdoors.also`). No sky panel and no painted street stand in it. The big door shuts it (`"shutter": "garage door opener"`): shut, the garage draws nothing of the yard and the yard nothing of the garage but the door itself; up, each is drawn through the doorway when you look that way.
- **Where it sits in the house:** offset `[10.52, -3.64]` (ground floor). West to the kitchen hallway (and the dining room's east wall, back to back), north to the rumpus room. South and east are outside.

## Layout

Marge's car stands nose in, a little west of middle (x 1.3 to 3.3, y 0.25 to 5.15), its tailgate a quarter metre from the big door. The house door is in the west wall by the car's front wheel; the wall button for the big door is just south of it, at 1.25 m. The garden-tool rack hangs on the west wall beside the car, the steel shelves stand in the south-west corner.

Along the east wall: the hose on its tap near the big door, the workbench (y 2.2 to 4.1) with its backboard, and the barbecue in the north-east corner. The pegboard hangs on the north wall east of the car, over the walkway between the car and the bench (1.55 m wide). The bulb hangs over that walkway, the opener on the ceiling over the car.

The big door runs in two tracks: straight up beside the doorway, round a bend of 0.2 m, then straight back under the ceiling. Up, it lies flat at 2.31 to 2.36 m, from the wall back to 2.37 m, clear of the car's roof (1.45 m) and the bench's top shelf (2.0 m), and short of the opener.

## Props

| Prop | Real size | Tag | From |
|---|---|---|---|
| marges car | 4.9 × 1.95 × 1.45 (a 1980s wagon is 4.8 to 5.0 long) | fixed | game, squeezed narrower and lower than the game draws it. A closed body: its underside is capped (`cap`), two axles join the wheels to it, blocks behind the door handles and the tail lights join those to it, an upright centre bar joins the three grille bars to the nose, and a pad under each of two tailgate strips joins it to the tailgate. Its red tail-light lenses in the rear bumper and its headlight lenses are parts (`car tail lights`, `car head lights`) |
| big door | 4.99 × 2.16, four sections | moves (behaviour garage_door) | built from sizes, off-white, a rib on each section and a handle |
| door tracks, opener, rail | opener 0.36 × 0.46 × 0.18 | fixed | built from sizes |
| wall button | plate 0.084 × 0.124, 14 mm proud of the wall, red button 4 cm | fixed, button | one solid added box for the plate, let 2 mm into the wall; button added on its face |
| workbench | 1.9 long, 0.72 deep, top at 0.9, backboard and shelf to 2.0 | fixed | game, capped. Its face vice is parts: `moving vice jaw` (a slide, 11 cm out, moved only by the handle), `moving vice handle` (a knob of two whole turns between stops, anticlockwise opens, rides on the jaw) and `vice screw`, which is fixed in the jaw and rides with it, running back through the bench's front. `drill peg` is a peg in the backboard under the drill's handle |
| screwdriver, big screwdriver | 0.39 and 0.49 long | grabbable, metal | game, off the bench's backboard (wall clips stay mounted on the backboard) |
| drill | 0.3 × 0.56 high | grabbable, plastic, 1.4 kg | game, off the backboard, where it hangs by its handle on `drill peg` |
| pegboard | 1.2 × 0.75, with fixed metal hooks | fixed | game, capped at the back. Every hook reaches the board, and the board is on the wall. The tape's hook, the spanner's hook and the two saw pegs are added; the rest are the game's |
| hammer | 0.34 long | grabbable, metal, 0.6 kg | game, off its two pegboard hooks |
| level | 0.48 long | grabbable, wood, 0.48 kg (`spirit_level`) | `models/spirit_level.glb` (CC0): yellow/aluminium I-beam carpenter's level with three working air-bubble vials |
| tape measure | 0.086 across | grabbable, plastic, 0.38 kg (`tape_measure`) | `models/tape_measure.glb` (CC0): pullable steel blade, thumb lock, and spring retraction with haptics + CHUNK |
| small saw, big saw | 0.45 and 0.64 long, 16 and 22 mm thick at the handle | grabbable, metal, 0.4 and 0.7 kg | `models/hand_saw.glb` (CC0, built by `tools/blender/make_hero_models.py`): a steel blade with 40 teeth and both faces (each tooth its own triangle and the body a fan from the heel, so the app's ink draws only its outline), a closed wooden handle with a grip hole and three brass rivets. Each hangs by its grip hole on a short straight peg |
| wrench | 0.235 long | grabbable, metal, 0.35 kg | `models/wrench.glb` (CC0): forged chrome combination spanner with 15° open jaw and 12-point ring |
| steel shelves & four cardboard boxes | 1.2 × 0.4 × 1.8 shelves; 4 boxes (3.8–6.8 kg) | fixed shelves; grabbable paper boxes | built from sizes |
| garden tool rack & four yard tools | 1.18 wide rack; leaf rake, garden rake, yard broom, shovel | fixed rack & pegs; grabbable wood tools (1.4–2.2 kg) | game, split so all four tools come off the pegs and hang back on them. A small lug on each of the leaf rake's two pegs is what its neck rests against |
| trash can | 0.41 across, 0.56 high | grabbable, metal, 6.5 kg | `models/trash_can.glb` (CC0): open hollow corrugated galvanized-steel trash can with side handles |
| barbecue & barbecue lid | 0.95 high, lid 2.2 kg | grabbable, metal, 14.0 kg (`barbecue`) | game, physically hollow open kettle bowl with charcoal briquette bed + loose domed lid |
| lighter fluid 1 & 2, garage lighter | 0.215 high bottles; 0.24 long clicker lighter | grabbable, plastic (`lighter_fluid`, `grill_lighter`) | `models/lighter_fluid.glb` & `models/grill_lighter.glb` (CC0) on shelf 3 |
| workshop clock | 0.28 across | fixed (`mantel_clock`) | round wall clock showing real local time |
| garden hose | 0.8 high coil | fixed | game, whole. The prop itself is the tap on the wall. Parts: `hose loop 1`, `hose loop 2`, `hose loop 3` (outer to inner), `hose tail` (the run from the coil to the nozzle), `hose nozzle` (loose, metal) and `moving hose tap` (the tap's handle, a knob of half a turn) |
| ceiling bulb | ceiling plate 0.1 across, socket 9 cm, bulb 7 cm, chain to 1.93 m | fixed (lamp) | a small game block made flat for the plate; socket, brass, bulb and chain added, each touching the next from the ceiling down |

## Interactive

- **The big door** (behaviour `garage_door`, `godot/behaviours/garage_door.gd`). Press the red button by the house door: the opener hums and the door goes up its tracks, section by section round the bend, to lie flat overhead. It stops at the top with a clunk and the hum stops. Press again: it comes down and settles with a thud. Press while it moves and it stops; the next press sends it the other way. A thrown thing that hits the button or its plate presses it. Nothing stops it: hands and things in its way are passed through. Eight seconds end to end, easing in and out. "Tidy the room" shuts it at once. It does no work while it stands still. Why sections: a door in one piece, its foot in the side tracks and its top in the ceiling tracks, sweeps through the back of the car as it tips; sections bend round the corner and stay close to the track.
- **Out to the driveway:** with the door up you walk out under it, across a level apron and down the drive to the lawn's level, and round by the sidewalk to the front walk. While any of the door hangs in the doorway it stops the body: a block as big as the shut door rides up with its bottom edge. From the garage looking out, the open door adds 1 room, 77 things and 3,376 triangles to what is drawn (the garage test prints it as GARAGE DOOR VIEW). Sound is not muffled by the shut door: the sound walls take the doorway for an open arch.
- **The house door** swings into the garage by either knob (shared doors part), latches when let go nearly shut, and opens up to 85 degrees, where it stands along the west wall clear of the car.
- **Tools and hooks:** the hammer, spirit level, tape measure, both saws and the combination spanner come off the pegboard, the two screwdrivers and the drill off the bench's backboard, and the leaf rake, garden rake, yard broom and shovel off the west-wall rack—leaving every metal hook, clip and peg mounted on its board. Bringing any tool back to its hook and letting go hangs it back on the hook with a clink (`has_place`), and "Tidy the room" hangs them all back.
- **Spirit level** (`behaviours/spirit_level.gd`): three glowing acrylic spirit vials (horizontal level, vertical plumb, 45° mitre) whose air bubbles glide smoothly toward whichever end is tilted higher, sleeping at zero cost once settled.
- **Locking tape measure** (`behaviours/tape_measure.gd`): hold the case in one hand and pinch either the metal end-tang OR any point along the extended yellow steel ribbon with the other hand to pull hand-over-hand out to the full 2.5 m (ticking every 4.5 cm). Tap the controller's top thumb button (`A`/`X`/`B`) one-handed (or pull trigger / touch the 3D red slider) to click the lock IN or OUT; unlock and the coil spring rushes the blade back into your palm with accelerating Quest-resonant VCM haptics and a weighty two-stage `tape_chunk` CHUNK.
- **Open-bowl kettle barbecue & *Treehouse of Horror I* fireball** (`behaviours/barbecue.gd`, `lighter_fluid.gd`, `grill_lighter.gd`): both the galvanized trash can and the kettle barbecue use compound 8-wall open hollow colliders so tossed items drop straight inside onto the coals (and the domed `barbecue lid` lifts off separately). Squeeze a yellow `lighter fluid` bottle one-handed to squirt an arcing stream onto the charcoal briquettes, then click the piezo `garage lighter` one-handed to ignite: a light squirt lights steady glowing cooking coals (`fire_crackle`), while soaking the coals (`>= 0.18 L`) unleashes Homer's iconic *Treehouse of Horror I* (S02E03) towering cel-shaded mushroom-cloud fireball (`fireball_boom`) and flashes the night sky nuclear orange!
- **Heavy movable props:** the four cardboard boxes on the steel shelves (3.8–6.8 kg), the galvanized steel trash can (6.5 kg), and the kettle barbecue (14 kg) can all be picked up—lagging behind one hand and lifting responsively when grabbed with both hands.
- **Drill** (`behaviours/workbench.gd`): the drill hangs by its handle on a peg. Taken, its handle lies in the fist beside the palm, fingers round the front of the handle and the first finger in the trigger guard, the same in either hand. It is felt as six pieces (bit and chuck, handle, barrel, guard upright, guard bar, trigger), so fingers close on the handle and not on a lump round the whole drill. One six-sided sleeve spins round the game's chuck and hides it. The forward/reverse selector is a bolt through the barrel that stands out on the side it is pushed to. The trigger sets the speed and the pitch of `drill_whir`; the thumb button flips the direction; the spinning bit unscrews the TV room air vent.
- **Vice** (`behaviours/workbench.gd`): only the handle moves the jaw. Two turns wind it 11 cm out; winding back brings it in. Winding in on a loose thing between the jaws grips it: it leaves the hand, stands frozen against the bench's jaw, no hand can take it, and the handle turns no further in (cue `vice_grip`). Winding out 3 mm lets it go. Tidying lets go and shuts the vice.
- **Garden hose** (`behaviours/garden_hose.gd`): the coil on the wall is the hose. A short lead joins the inner loop to the tap's spout. Take the nozzle and the hose pays out behind it: first the tail, then the loops one at a time from the outside, each hidden as it leaves the hook, 6.2 m in all. What is out sags and lies on the floor; through the big door it runs through the doorway. At full length it holds the nozzle back. It does not wind back while held. Let go of the nozzle at its place and it hangs up, and the hose winds back at 4 m a second (cue `hose_rewind`). No water comes until the tap's handle is turned. The thumb button shuts and opens the nozzle; the trigger gives more. The stream is one tube along the true arc in 40 steps, ending where it lands; a `Water` starts there (puddles, filling, a hand in the stream cuts it short). The paid-out hose, the stream and the Water hang under the nozzle's body so they are drawn outside the garage too. It goes round the fixed things that stand on the floor (the car, the workbench with its vice): pulled tight it bends round their corners, slack it drops to the floor there. The hose is drawn, not simulated: it does not go round loose things (the barbecue, the trash can), and it runs to a nozzle left on the car's roof by the straight way.
- **Marge's station wagon** (`behaviours/marges_car.gd`): grab the driver's door/seat on the west side to sit behind the wheel facing north; press the steering-wheel horn pad (`moving car horn`) to blast `car_horn`, and pull the chrome dashboard headlight knob (`moving car headlights`) to light twin cel front headlight beams and ruby rear taillights.
- **The car's wheel and lamps:** the steering wheel, horn pad and headlight knob are inside the cabin, behind the windshield (the test checks 16 points of the rim against the closed body). The headlight knob lights the car's own lenses, front and back; nothing is hung on the body for a lamp.
- **The bulb:** hook a finger over its pull chain's ball and pull down: it clicks, the bulb goes out and the garage goes dark. Pull again and it lights the garage. It is the room's light (`ceiling` in its name); the garage has no wall switch.

Dev shots of things in use, taken in the app and looked at (not in git): the door part way up and all the way up from beside the car, the door shut from the north end, a hand holding the hammer on the pegboard, a finger pulling the chain with the room dark, the house door open from both sides.

## Easter eggs

None.

## Checks

- Ceiling 2.4 to 2.5 m. Car 1.8 to 2.0 wide, 4.7 to 5.1 long, 1.35 to 1.55 high. Workbench 0.6 to 0.8 deep, 1.5 to 2.2 long, 1.8 to 2.1 high with its backboard. Pegboard 1.0 to 1.4 wide. Wrench 0.18 to 0.3 long. Barbecue 0.85 to 1.05 high. Tool rack 1.4 to 1.7 high. Bulb plate 0.08 to 0.14 across. Button plate 0.1 to 0.14 high.
- Eleven cameras: from the house door toward the big door, from the big door toward the north-west, from the north end by the pegboard toward the south-west, from the walkway toward the workbench, the pegboard from the front and from the side (hooks meeting the board), the door button, the bulb from below, the vice with the hose's tap, the drill on its peg from the side, and the hose on its tap from the front.
- Test: `godot/tests/rooms/garage.gd`. It runs the big door in 2 seconds instead of 8 (the behaviour's `seconds`), so the house test stays short. A fake fingertip presses the wall button: the door starts up and hums, stops when pressed again, comes back down and shuts with the hum off; pressed again it runs all the way up, where the test checks it lies flat between 2.05 and 2.4 m, reaches over 2 m back, stays clear of the car's roof and short of the opener. The tape measure, thrown at the button, presses it and starts the door down; tidying shuts it. A hand opens the house door by its knob and lets it latch; opened to its limit it stays clear of the car and the north wall. Each of the nine tools is taken, carried off its wall, dropped, checked for its material, and put back by tidying. The bulb's chain darkens and lights the garage.
- The test also checks: the yard is not drawn through the shut door and is through the open one, from both sides; the shut door stops the stick walk and the open one lets you out and down the drive to -0.34 m; the pegboard's tools hang within 12 mm of the board; the saws are 12 to 30 mm thick; the steering wheel is inside the car's body; the lamps are the car's own lenses; the button's plate is proud of the wall; one turn of the vice's handle winds its jaw half way; the vice grips a screwdriver, holds it against a hand, and lets go when unwound; the drill is six pieces, rests within 3 mm of its peg, lies beside the palm, and its sleeve holds the game's chuck; the hose's nozzle is the one on the wall, pays out and hides tail and loops, gives no water with the tap shut, sprays one smooth arc (under 6 degrees a step) that lands on the drive with the Water at its end, and winds back to three loops when hung up; carried over the car to its far side, no point of the hose is inside the car's box, and none is under the floor.

## Open questions

- `tools/check_sweeps.py garage` still says: the leaf rake's fan is a single sheet with no back (the game's: it is drawn from both sides, and needs a modelled rake to have thickness); the vice's screw "passes through" the bench's front (it runs in its hole there, which the game's bench does not have cut); the three hose loops and the nozzle "join nothing" at one end (the loops are the game's closed rings, the lead to the tap is drawn in the app, and the nozzle's tip is free); the barbecue's bowl is open (it is a bowl).

- Only Marge's car: the room is 5.6 m wide, a little narrow for two cars (6 m or more). Widen it east (only the outside is there), and add Homer's car?
- The colours are from the game's garage, not sampled from the show. Is there a clean frame of the garage from the show to sample?
- The shut big door does not muffle sound between the garage and the drive: the sound walls do not know a `shutter`.
- A wall light switch by the house door, as well as the chain? The bullets give the room only the chain.

## Sounds

| Name | What it is | Made by |
|---|---|---|
| `garage_door_hum` | the opener's motor and chain while the door moves, a one-second loop | tools/sounds/garage.py |
| `garage_door_thud` | the door meeting the floor | Kenney recording (godot/sounds/CREDITS.md) |
| `garage_door_clunk` | the door reaching the top, then the opener's relay clicking off | Kenney recording (godot/sounds/CREDITS.md) |
| `tape_tick`, `tape_zip`, `tape_chunk` | the tape measure's spring ticks, steel-blade retraction zip, and final tang CHUNK | Kenney recordings (godot/sounds/CREDITS.md) |
