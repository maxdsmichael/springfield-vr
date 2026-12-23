# Room sheet: Bart's room

**Status:** furnished (2026-12-07). Bed, desk with drawers, toy box with a falling lid, posters and a skateboard that rolls.

## References

- Josh Weinstein's staff floor plan for where the room sits.
- The show: a kid's room with a red-and-wood bed under the window, a desk, posters (Krusty above all), a skateboard on the floor.
- The game's own Bart's room, which supplies most of the props (bed, bedside table, bookshelf, chair, desk lamp, corkboard, Krusty poster, poster frames, bat, tank, slingshot).

## Size and shell

- **Room:** 3.3 m west to east by 4.0 m south to north. On Weinstein's plan the back row is three rooms of about the same width: their bathroom, Lisa's room, Bart's room. At 2.8 m it felt small in the headset (walkthrough, 2026-12-06). 3.3 x 4.0 m is a good kid's room (3 x 3.5 m or more); kept in the size pass (2026-12-07).
- **Ceiling:** 2.44 m.
- **Walls, floor, skirting:** the house's pink walls and teal carpet from docs/style.md, until this room's own colours are sampled from the show.
- **Openings:**
  - upstairs hall: a doorway in the south wall, 1.42 m along, 0.90 m wide, 2.03 m high, with a real door (the shared doors part), round-topped like the arch, purple (`hall door`, the same purple as Bart's closet door and Lisa's drawers) with brass-yellow knobs (`hall knob`, like Bart's closet knob) that stand out against the door and the pink walls, in a frame of the skirting colour. It hangs from its west end and swings into the room, up to 100°, away from the closet. It makes `upstairs hall door`, `upstairs hall knob`, `upstairs hall knob beyond` (the hall's side) and `upstairs hall frame`. Added in the size pass (2026-12-07): the opening was a plain arch called `door`. The closet door is the same purple and knob colour, so the two doors side by side match.
  - window: a window in the north wall, 0.85 m along, 1.60 m wide, sill at 0.90 m, 1.20 m high
- **Where it sits in the house:** offset `[6.98, 0.6, 2.74]` (upstairs, 2.74 m up). South to the upstairs hall. The back right corner, over the kitchen and its hallway; its window looks over the back yard.

## Layout

Room coordinates, metres from the inside south-west corner.

- **North wall:** the bed under the window, head to the west, 2.05 m long. The toy box stands at the bed's foot (x 2.14 to 2.6), its lid hinged along the bed side.
- **West wall:** the bedside table by the bed's head, the Krusty poster south of it, the rocket picture above the bed's head.
- **South wall:** the bookshelf west of the hall door, clear of the door's 100° swing. The closet in the south-east corner, as before.
- **East wall:** the desk (y 1.48 to 2.78), north of the closet door's swing, with the chair in front of it, the desk lamp on it, the corkboard above it. The RAD poster above the toy-box corner, the bat leaning in the north-east corner.
- **Floor:** the skateboard in the middle, lying east to west, on its wheels.

The middle of the room, between the hall door and the window, stays open to walk.

## Props

| Prop | Real size | Tag | From |
|---|---|---|---|
| Bed | 2.05 m long, 1.05 m wide, 0.95 m tall at the head | fixed | game |
| Bedside table, with what stands on it | 0.53 m wide | fixed | game |
| Bookshelf, with its books and toys | 1.12 m wide, 0.36 m deep | fixed | game (its tank, slingshot and bat taken off it) |
| Desk: two pedestals of three drawers and a middle drawer, a wooden top | 0.65 m deep, 1.34 m long, top 0.755 m | built in | spec `cupboards` with `colours` |
| Comic book, in the north pedestal's top drawer | 26 x 17 cm | grabbable | spec box |
| Chair | 0.5 m deep, 0.48 m wide, 0.86 m tall | grabbable (wood, 6.0 kg) | game, narrowed to a kid's chair |
| Desk lamp, with a push button on its base | 0.5 m tall | lamp | game, button added |
| Corkboard | 1.1 m wide | fixed | game |
| Krusty poster | 0.95 m tall | fixed | game |
| Rocket picture | 0.7 m tall | fixed | game: the rocket picture from the game's own Bart's room (`house_prop_bb_pi`), turned to face east |
| Wide poster frame, blank for now (`textures/poster_blank.png`) | 0.9 m wide | fixed | game frame; waiting for a real poster |
| Toy box, red with a blue lid and yellow stars (`star` parts) | 0.46 x 0.82 m, 0.49 m tall shut | opens | spec parts |
| Tank, slingshot, rubber ball, in the toy box | 0.3 m, 0.24 m, 15 cm | grabbable | game, game, spec |
| Bat | 0.62 m | grabbable | game |
| Skateboard, red with a yellow stripe, white wheels | 0.8 x 0.2 m | grabbable | spec parts |

The game's toy car (a flat cut-out) and football (half a ball) were left out. The dresser and curtains are still missing.

## Interactive

- Use the switch by the door to turn the ceiling lamp on and off. The desk lamp has its own switch.

- **Desk drawers.** Each of the seven drawers slides out three quarters of its depth and pulls itself shut when pushed nearly closed (built-in cupboard drawers). The comic book in the north pedestal's top drawer rides out with it and can be taken out and read.
- **Toy box** (`behaviours/toy_chest.gd`). Lift the lid by its front edge: it creaks. Push it back past upright (86°) and it tips back to rest against its stop at 100°, leaning a little over the bed's foot, clear of the footboard (seen in a dev shot, 2026-12-07). Let go lower, or knock it, and it falls shut, faster and faster, with a hollow thud and a rattle of toys, louder the further it fell. It works only while the lid falls.
- **Toys & Slingshot** (`behaviours/slingshot.gd`). The tank, the wooden Y-fork slingshot and the yellow rubber ball lie loose in the box. Hold the slingshot in one hand and tap its top thumb button to pop a glossy bouncy marble into the leather pouch (or load the rubber ball or any small loose prop), draw the surgical-rubber bands back with your off-hand against progressive stretch ticks, and release to launch (`slingshot_twang`).
- **Bat** (`behaviours/bat.gd`). Leaning in the corner; swung one-handed or two-handed into a ball or loose prop, it transfers crisp batting momentum with a wooden home-run crack and resonant handle shock.
- **Bedside clock** (`behaviours/mantel_clock.gd`). Ticks to the user's real local time.
- **Skateboard** (`behaviours/skateboard.gd`). Pick it up and carry it like anything. Set it down moving, or let go of it low as your hand swings along its length, and it rolls on along its length, rumbling, slowing gently until it stops or hits something. Its wheels grip sideways, so pushed across it barely moves. Upside down or on its edge it is a plank of wood and slides to a stop. It does nothing while it lies still. The wheels turn as it rolls.
- **Desk lamp.** Press the red button on its base: the shade glows. Press again: off. It doesn't light the room.
- **Krusty poster** (`behaviours/knock_answer.gd`). Tap it with a knuckle: it sounds like paper. With [clips from your own episodes](../../docs/audio-and-clips.md), it says its next line, and a second tap stops it. With the lights out it tells another story.
- **Bat.** Grabbable, leaning in the corner.
- **Closet.** Its door swings up to 95 degrees onto a hollow shelved closet interior (`"shelves": 1`).

The room test is `godot/tests/rooms/barts-room.gd`: it pulls the drawers and takes the comic, lifts and drops the lid, pushes it open, knocks it shut, takes out each toy, carries, drops, swings and lets go of, rolls, pushes and flips the skateboard, takes the bat, switches the lamp and opens the closet, then tidies the room and checks it all went home.

## Easter eggs

None yet.

## Checks

- Ceiling 2.4 to 2.5 m. Bed 1.9 to 2.15 m long and 0.95 to 1.15 m wide. Bookshelf 1.0 to 1.2 m wide and 1.8 to 2.3 m tall. Bedside table 0.7 to 1.0 m tall. Chair 0.42 to 0.58 m deep and wide, 0.8 to 0.95 m tall. Skateboard 0.75 to 0.85 m long, 18 to 23 cm wide, 7 to 11 cm tall. Bat 0.55 to 0.7 m. Slingshot 20 to 30 cm. Tank 25 to 35 cm.
- Desk top 0.72 to 0.78 m up; toy box top 0.44 to 0.5 m.
- Shots: from the door, from the north-east corner, from the south-west corner, and from the window to the door.

## Open questions

- The window still needs curtains.
- The wide poster frame is still blank (`textures/poster_blank.png`): the game's house has no other picture of Bart's to put in it (its Bart's room has only the Krusty poster, the rocket and a small framed Krusty photo). The game's "Grand Theft Scratchy" poster (`mob_gtsposter01`) would suit it, but it is in the game's Springfield streets, not its house, so the build can't read it yet. Possible references for the blank frame include a skate halfpipe photo, CC0 (commons.wikimedia.org/wiki/File:Skate_Halfpipe_ISPO_2014_Munich_(02).jpg, 4032 x 2342, 5.6 MB); Apollo 17's night launch, NASA, public domain (commons.wikimedia.org/wiki/File:Apollo_17_The_Last_Moon_Shot_Edit1.jpg, 1024 x 816, 0.35 MB); Atlantis lifting off on STS-132, NASA, public domain (commons.wikimedia.org/wiki/File:Space_Shuttle_Atlantis_launches_from_KSC_on_STS-132_side_view.jpg, 3424 x 2739, 3.8 MB).
- The game's dresser is not built: there is no wall left for it without crowding the door.
- The colours of the desk and toy box are from memory of the show. Sample them from a still.
- The rumpus room has its own toy box behaviour (`toy_box.gd`, a lid that stays open, with creak and thud). This room's `toy_chest.gd` adds a lid that falls. The two could become one behaviour with a "falls" switch.

## Sounds

- `toy_chest_creak`: the toy box lid's old hinge creaking as it lifts. Now a Kenney recording (`godot/sounds/CREDITS.md`).
- `toy_chest_thud`: the lid landing shut, a hollow wooden thud and toys rattling inside. Now a Kenney recording (`godot/sounds/CREDITS.md`).
- `skateboard_roll`: a short loop of hard little wheels rumbling over the floor, played over and over while the board rolls. See the [wheel recording](../../godot/sounds/CREDITS.md#household-recordings).
