# Room sheet: Garage

Marge parks inside. Homer's sedan faces the door from the drive. Both have working controls and washable paint.

## References

- [The house gallery](https://simpsons.fandom.com/wiki/742_Evergreen_Terrace/Gallery#Garage) and [Marge's wagon](https://simpsons.fandom.com/wiki/Orange_Station_Wagon) are the visual references. The [car generator](../../tools/blender/make_sedan.py) builds both original models. The pegboard, workbench and hose come from the local game import.
- [Homer's sedan](https://simpsons.fandom.com/wiki/Pink_Sedan) lives in [the front yard](../front-porch/sheet.md). The garage stays 5.6 m wide so you can still carry a tool around the car.

## Size and shell

- **Room:** 5.6 m west to east by 5.84 m south to north, as the shell was. **Ceiling:** 2.44 m.
- Pale grey walls and a poured concrete floor with expansion joints lead to the slotted drain.
- **Openings:**
  - kitchen hallway: west wall, 4.04 m along, 0.90 m wide, 2.03 m high, an arch, with the house door in it. The door belongs to this room: it swings into the garage (hinged north, up to 85 degrees, where it stands along the west wall), so the hallway keeps its plain opening of the same type and size. Lavender like the hallway's doors, with a pink frame (the hallway's trim colour), so the hallway side matches.
  - driveway: south wall, 0.35 m along, 4.90 m wide (a 16 ft double door), 2.13 m high, square, open. It leads straight out onto the driveway, which belongs to the front yard (`rooms/front-porch`, `outdoors.also`). No sky panel and no painted street stand in it. The big door shuts it (`"shutter": "garage door opener"`): shut, the garage draws nothing of the yard and the yard nothing of the garage but the door itself; up, each is drawn through the doorway when you look that way.
- **Where it sits in the house:** offset `[11.12, -3.64]` (ground floor). West to the kitchen hallway, north to the rumpus room. South and east are outside.

## Layout

Marge's car stands nose in, a little west of middle (x 1.3 to 3.3, y 0.25 to 5.15), its tailgate a quarter metre from the big door. The house door is in the west wall by the car's front wheel; the wall button for the big door is just south of it, at 1.25 m. The garden-tool rack hangs on the west wall beside the car, the steel shelves stand in the south-west corner.

The snow blower stands at the east end of the shutter. Along the east wall are the hose, the workbench and a red five-drawer chest. The top drawer holds the sockets. The pegboard hangs on the north wall over a ledge for the leaf blower. The bulb hangs above the walkway and the opener above the car.

The big door runs in two tracks: straight up beside the doorway, round a bend of 0.2 m, then straight back under the ceiling. Up, it lies flat at 2.31 to 2.36 m, from the wall back to 2.37 m, clear of the car's roof (1.45 m) and the bench's top shelf (2.0 m), and short of the opener.

## Props

| Prop | Real size | Tag | From |
|---|---|---|---|
| marges car | 4.92 × 1.94 × 1.53 including rack | fixed | Original orange wagon. Four side doors, hood and liftgate each have a separate hinge. The rear glass and latch lift with the gate. The lamps stay on the body. |
| big door | 4.99 × 2.16, four sections | moves (behaviour garage_door) | salmon panels with inner ribs, an inside handle and a dark outside plate on the bottom section |
| door tracks, opener, rail | opener 0.36 × 0.46 × 0.18 | fixed | built from sizes |
| wall button | plate 0.084 × 0.124, 14 mm proud of the wall, red button 4 cm | fixed, button | one solid added box for the plate, let 2 mm into the wall; button added on its face |
| workbench | 1.9 long, 0.72 deep, top at 0.9, backboard and shelf to 2.0 | fixed | game, capped. Its face vice is parts: `moving vice jaw` (a slide, 11 cm out, moved only by the handle), `moving vice handle` (a knob of two whole turns between stops, anticlockwise opens, rides on the jaw) and `vice screw`, which is fixed in the jaw and rides with it, running back through the bench's front. `drill peg` is a peg in the backboard under the drill's handle |
| screwdriver, big screwdriver | 0.39 and 0.49 long | grabbable, metal | game, off the bench's backboard (wall clips stay mounted on the backboard) |
| drill | 0.3 × 0.56 high | grabbable, plastic, 1.4 kg | game, off the backboard, where it hangs by its handle on `drill peg` |
| pegboard | 1.2 × 0.75 | fixed | Game board with a pair of short pegs under the shoulders of the wrench and straight pegs for the saws |
| hammer | 0.34 long | grabbable, metal, 0.6 kg | game, off its two pegboard hooks |
| level | 0.48 long | grabbable, metal, 0.48 kg (`spirit_level`) | `models/spirit_level.glb` (CC0) with aluminium rails and live horizontal, vertical and 45° vials |
| tape measure | 0.086 across | grabbable, plastic, 0.38 kg (`tape_measure`) | `models/tape_measure.glb` (CC0): pullable steel blade, thumb lock, and spring retraction with haptics + CHUNK |
| small saw, big saw | 0.45 and 0.64 long, 16 and 22 mm thick at the handle | grabbable, metal, 0.4 and 0.7 kg | `models/hand_saw.glb` (CC0, built by `tools/blender/make_hero_models.py`): a steel blade with 40 teeth and both faces (each tooth its own triangle and the body a fan from the heel, so the app's ink draws only its outline), a closed wooden handle with a grip hole and three brass rivets. Each hangs by its grip hole on a short straight peg |
| wrench | 0.235 long | grabbable, metal, 0.35 kg | `models/wrench.glb` (CC0): forged chrome combination spanner with 15° open jaw and 12-point ring |
| steel shelves & four cardboard boxes | 1.2 × 0.4 × 1.8 shelves; 4 boxes (3.8–6.8 kg) | fixed shelves; grabbable paper boxes | built from sizes |
| garden tool rack and tools | 1.4 wide | fixed rail, four loose tools | Original `yard_rack` model. The two rakes, broom and shovel hang head up on rubber saddles |
| leaf blower | 0.91 long | grabbable, 2.3 kg | Original `leaf_blower` model with a handle, trigger, intake grille and nozzle |
| snow blower | 0.586 wide | grabbable, 14 kg | Mr. Plow walk-behind with a red pickup cab, amber beacon, yellow plow wings and a rotating auger and a swivelling chute |
| tool chest | 1.02 wide, 0.934 high | sliding drawers | Built from sizes. The power cord, paint tins, socket rail and wooden rack come from `tools/blender/make_garage.py` |
| trash can | 0.41 across, 0.56 high | grabbable, metal, 6.5 kg | `models/trash_can.glb` (CC0): open hollow corrugated galvanized-steel trash can with side handles |
| garage lighter and spare fluid | 0.24 long lighter, 0.215 high bottle | grabbable | Third shelf |
| workshop clock | 0.28 across | fixed (`mantel_clock`) | round wall clock showing real local time |
| garden hose | 0.8 high coil | fixed | game, whole. The prop itself is the tap on the wall. Parts: `hose loop 1`, `hose loop 2`, `hose loop 3` (outer to inner), `hose tail` (the run from the coil to the nozzle), `hose nozzle` (loose, metal) and `moving hose tap` (the tap's handle, a knob of half a turn) |
| ceiling bulb | ceiling plate 0.1 across, socket 9 cm, bulb 7 cm, chain to 1.93 m | fixed (lamp) | a small game block made flat for the plate; socket, brass, bulb and chain added, each touching the next from the ceiling down |

## Interactive

- **The big door** (`behaviours/garage_door.gd`). Press the red button by the house door or the one just left of the shutter as you face it from the driveway. You hear the switch at your hand and the motor overhead. The sections turn the corner one at a time to lie flat under the ceiling. A clunk marks the top and a thud marks the bottom. A full trip takes eight seconds. Either button stops a moving door. The next press reverses it. Close the wagon's liftgate before lowering the shutter. Tidying shuts the door.
- **Out to the driveway**. The big door opens onto the level apron. The drive slopes down to the lawn. When the shutter is closed the yard is hidden from the garage.
- **The house door** swings into the garage by either knob (shared doors part), latches when let go nearly shut, and opens up to 85 degrees, where it stands along the west wall clear of the car.
- **Tools and hooks:** the hammer, spirit level, tape measure, both saws and the combination spanner come off the pegboard, the two screwdrivers and the drill off the bench's backboard, and the leaf rake, garden rake, yard broom and shovel off the west-wall rack—leaving every metal hook, clip and peg mounted on its board. Bringing any tool back to its hook and letting go hangs it back on the hook with a clink (`has_place`), and "Tidy the room" hangs them all back. Leave a rake lying and tread on its head: the handle comes up and knocks you. Swinging a held rake into your own head does the same. With [clips from your own episodes](../../docs/audio-and-clips.md), a groan follows, the next of the row each time.
- **Spirit level** (`behaviours/spirit_level.gd`): three glowing acrylic spirit vials (horizontal level, vertical plumb, 45° mitre) whose air bubbles glide smoothly toward whichever end is tilted higher, sleeping at zero cost once settled.
- **Locking tape measure** (`behaviours/tape_measure.gd`): hold the case in one hand and pinch either the metal end-tang OR any point along the extended yellow steel ribbon with the other hand to pull hand-over-hand out to the full 2.5 m (ticking every 4.5 cm). Tap the controller's top thumb button (`A`/`X`/`B`) one-handed (or pull trigger / touch the 3D red slider) to click the lock IN or OUT; unlock and the coil spring rushes the blade back into your palm with accelerating Quest-resonant VCM haptics and a weighty two-stage `tape_chunk` CHUNK.
- **Autumn leaves** gather under a rake, broom or shovel. Squeeze the handheld blower's trigger to scatter them. Lay the metal trash can on its side and rake leaves into the opening. Tip it upside down in the yard to empty it. The patio lighter can start a slow, smoky fire in a pile or the can. In the game, lighter fluid makes it burn hotter and water puts it out. Tidy clears the ash.
- **Winter weather** adds Flurries, Snow, Blizzard and Snowed in. Hold the trigger and push the Mr. Plow blower from the garage apron down the drive and across the lawn. Twist the red chute with your free hand to aim. The auger throws snow out of the mouth and the motor slows under load. Snow sticks to walls and windows. The shovel leaves a narrower track. A blizzard fills tracks fastest. Snowed in builds the deepest cover, with a bank at the front door.
- **Heavy props**. Use both hands to steady the snow blower, trash can or boxes.
- **Drill** (`behaviours/workbench.gd`): the drill hangs by its handle on a peg. Taken, its handle lies in the fist beside the palm, fingers round the front of the handle and the first finger in the trigger guard, the same in either hand. It is felt as six pieces (bit and chuck, handle, barrel, guard upright, guard bar, trigger), so fingers close on the handle and not on a lump round the whole drill. One six-sided sleeve spins round the game's chuck and hides it. The forward/reverse selector is a bolt through the barrel that stands out on the side it is pushed to. The trigger sets the speed and the pitch of `drill_whir`; the thumb button flips the direction; the spinning bit unscrews the TV room air vent.
- **Vice** (`behaviours/workbench.gd`): only the handle moves the jaw. Two turns wind it 11 cm out; winding back brings it in. Winding in on a loose thing between the jaws grips it: it leaves the hand, stands frozen against the bench's jaw, no hand can take it, and the handle turns no further in (cue `vice_grip`). Winding out 3 mm lets it go. Tidying lets go and shuts the vice.
- **Garden hose**. Take the nozzle, turn on the tap and squeeze the trigger to increase pressure. The hose pays out through the doorway to reach the sedan. Return the nozzle to wind it in.
- **Hoods and cargo**. Lift from the small chrome lip above either grille. The pink car's trunk opens the same way above the rear plate. Raise the garage door before lifting the wagon's rear handle. The garage door waits for the gate to latch. Release near the top to let the supports take the weight. Grip the panel again to lower it.
- **Wash**. Follow the muddy run-off and the edge of the suds. The four doors, two lids, two sides, nose, roof and rear body finish separately. The last traces come off together at 91 percent of the exposed surface. Each section gets a flash and a higher note. The last one earns a double blink of the lamps. Blow dry the wet panel or leave it to dry. The washer key gives the windscreen two passes.
- **Weather**. The car reads the house weather when present. For a standalone check append `--weather rain`, `--weather storm` or `--weather snow` after Godot's `--`. Rain beads on the glass. Frost and snow wash away. The raised shutter lets weather reach the back of the wagon.
- **From the seat**. Open the left front door past 20 degrees and take the driver's seat. Press the horn pad or the chrome light button. The wagon has a floor shifter. The sedan has a column shift. Both are trim.
- **Radio**. Turn up the left knob and twist the right one. The needle and the hiss guide you to the signal. A preset also turns the radio on. [KBBL](https://simpsonswiki.com/wiki/KBBL_Radio) is at 102.5 FM. The dial positions for [KUDD](https://simpsonswiki.com/wiki/KUDD_Radio) at 96.3 and [KJAZZ](https://simpsonswiki.com/wiki/KJAZZ) at 90.5 are our choices. Each station goes round: a song, talk, a song, an advertisement. Its time runs on while you listen elsewhere, and both cars hear the same. Press a station's key again for the next piece. Two weak voices lie in the static, near 93.4 and 99.4, and speak only while the needle stands there.
- **Music**. `clips.json` holds fingerprints. With your own episodes set up, run `python tools/media.py clips --pc` for PC or `python tools/media.py clips` for the connected Quest. Both cars use the same `clips/garage/kbbl`, `clips/garage/kudd` and `clips/garage/kjazz` folders for the songs. Talk is in the same names with `-talk`, advertisements in those with `-ads`, and the weak voices in `clips/garage/between`. The radio evens out how loud the pieces are. You can put your own numbered Ogg, MP3 or WAV files there. Empty stations give static.
- **The bulb:** hook a finger over its pull chain's ball and pull down: it clicks, the bulb goes out and the garage goes dark. Pull again and it lights the garage. It is the room's light (`ceiling` in its name); the garage has no wall switch.

## Easter eggs

Look for the name on the blower, the crooked spice rack and the empty clip on the socket rail. With [clips from your own episodes](../../docs/audio-and-clips.md), pick up the spice rack to hear about such racks. Pick it up again to stop. Check the [plates](https://simpsonswiki.com/wiki/License_plates_in_The_Simpsons) on both cars. Listen between stations in a storm, especially if you remember [‘Round Springfield](https://simpsonswiki.com/wiki/KJAZZ).

## Checks

- Ceiling 2.4 to 2.5 m. Car 1.8 to 2.0 wide, 4.7 to 5.1 long, 1.35 to 1.55 high. Workbench 0.6 to 0.8 deep, 1.5 to 2.2 long, 1.8 to 2.1 high with its backboard. Pegboard 1.0 to 1.4 wide. Wrench 0.18 to 0.3 long. Barbecue 0.85 to 1.05 high. Tool rack 1.4 to 1.7 high. Bulb plate 0.08 to 0.14 across. Button plate 0.1 to 0.14 high.
- Eleven cameras: from the house door toward the big door, from the big door toward the north-west, from the north end by the pegboard toward the south-west, from the walkway toward the workbench, the pegboard from the front and from the side (hooks meeting the board), the door button, the bulb from below, the vice with the hose's tap, the drill on its peg from the side, and the hose on its tap from the front.
- Test: `godot/tests/rooms/garage.gd`. It runs the big door in 2 seconds instead of 8 (the behaviour's `seconds`), so the house test stays short. A fake fingertip presses the wall button: the door starts up and hums, stops when pressed again, comes back down and shuts with the hum off; pressed again it runs all the way up, where the test checks it lies flat between 2.05 and 2.4 m, reaches over 2 m back, stays clear of the car's roof and short of the opener. The tape measure, thrown at the button, presses it and starts the door down; tidying shuts it. A hand opens the house door by its knob and lets it latch; opened to its limit it stays clear of the car and the north wall. Each of the nine tools is taken, carried off its wall, dropped, checked for its material, and put back by tidying. The bulb's chain darkens and lights the garage.
- The test also checks: the yard is not drawn through the shut door and is through the open one, from both sides; the shut door stops the stick walk and the open one lets you out and down the drive to -0.34 m; the pegboard's tools hang within 12 mm of the board; the saws are 12 to 30 mm thick; the steering wheel is inside the car's body; the lamps are the car's own lenses; the button's plate is proud of the wall; one turn of the vice's handle winds its jaw half way; the vice grips a screwdriver, holds it against a hand, and lets go when unwound; the drill is six pieces, rests within 3 mm of its peg, lies beside the palm, and its sleeve holds the game's chuck; the hose's nozzle is the one on the wall, pays out and hides tail and loops, gives no water with the tap shut, sprays one smooth arc (under 6 degrees a step) that lands on the drive with the Water at its end, and winds back to three loops when hung up; carried over the car to its far side, no point of the hose is inside the car's box, and none is under the floor.

The garage test grips, raises, releases and shuts all four lids. It checks both directions of the garage door interlock and the floor inside each cargo space. It also turns the tuner with a simulated wrist, runs the two blowers, sits in both cars and sprays them from outside. The normal test uses the phone's short tone if there are no local stations.

## Sounds

| Name | What it is | Made by |
|---|---|---|
| `garage_door_hum` | the opener running while the door moves | [mrmccormack, CC0](../../godot/sounds/CREDITS.md) |
| `garage_door_thud` | the door meeting the floor | Kenney recording (godot/sounds/CREDITS.md) |
| `garage_door_clunk` | the door reaching the top, then the opener's relay clicking off | Kenney recording (godot/sounds/CREDITS.md) |
| `tape_tick`, `tape_zip`, `tape_chunk` | the tape measure's spring ticks, steel-blade retraction zip, and final tang CHUNK | Kenney recordings (godot/sounds/CREDITS.md) |
