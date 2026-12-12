# Room sheet: Front hall and stairs

**Status:** built (first furnished pass). The front door opens on its hinge and its deadbolt turns, the doorbell rings ding-dong from its push outside on the porch, and the jackets come off their pegs. The banister and the closet come from the house-shell branch.

## References

- Josh Weinstein's staff floor plan (downstairs) for where the hall and its stairs sit: one straight flight along the east wall, climbing from the front door toward the kitchen.
- The show, seasons 3 to 8: pink walls, a lilac banister, an arched front door, coats by the door, the mystery closet at the far end.
- The game's own front hall (game x -9 to -3, y -13 to -2): shows a little wooden table beside the front door, a sideboard, a grandfather clock and a green rug. Only the table's layout is kept, rebuilt as a clean-room model (`models/hall_side_table.glb`, CC0).

## Size and shell

- **Room:** 2.4 m west to east by 5.0 m south to north. It fits the rooms round it.
- **Ceiling:** 2.44 m, open over the flight.
- **Walls, floor, skirting:** the house's pink walls and teal carpet from docs/style.md.
- **Openings:**
  - living room arch: west wall, 1.20 m along, 1.80 m wide, 2.10 m high
  - dining room arch: east wall, 0.05 m along, 0.80 m wide, 2.10 m high
  - front door: south wall, 0.70 m along, 1.00 m wide, 2.10 m high, round-topped. The opening is called `front`, so its door is `front door`. It opens onto the front porch (rooms/front-porch), where the app starts. It is the house's entrance (`"entrance": true`): "Doors: All open" in the settings leaves it shut, since you ring the bell and open it yourself. Its frame's outside faces are the porch's white trim (`"frame_beyond"`).
- **Stairs:** one straight flight along the east wall, 1.2 m wide, from 1.08 m to 3.96 m along the room, climbing north. 13 risers of 21 cm, up 2.74 m to the stairwell's landing.
- **Banister and closet:** from the house-shell branch, not this pass. The banister runs down the open side of the flight from a newel post at its foot. The closet is the mystery door in the north-west corner (x 0 to 1.2, y 4.4 to 5.0), kept clear.
- **Where it sits in the house:** offset `[4.44, -5.24]` (ground floor). West to the living room, east to the dining room, north to the kitchen wall.

## Layout

Coming in the front door, the stairs are on your right. The door hangs on its west side and swings into the hall, toward the west wall. On that wall, between the door and the living room arch, is a board of three coat pegs with a coat on each. They are hung close and overlap, as coats on pegs do: the middle peg is longer, so the green coat hangs in front of the other two. The doorbell's chime box hangs on the south wall just east of the door, high over its latch side, at about 2 m. Its push is outside, on the porch. The side table stands against the west wall between the living room arch and the closet: it is only 36 cm wide, because the arch's frame comes to 3.07 m and the closet door sweeps the wall from 3.5 m on. That leaves 7 cm between the table and the closet door's edge, at any angle.

## Props

| Prop | Real size | Tag | From |
|---|---|---|---|
| front door | leaf 1.0 × 2.1, round top, brown, brass knobs, thumb-turn deadbolt, and outdoor spread-wing brass eagle door knocker | opens | the shared doors part |
| coat rack | board 1.07 m long, 10 cm tall, at 1.62 m; pegs 6.5 cm long (the middle one 11.5 cm), 31 cm apart, with a flat round end | fixed | built from sizes (`models/wall_box.glb`, CC0, painted wood, is the board) |
| brown jacket, green coat, red jacket | 50, 46 and 36 cm wide (a man's, a woman's, a boy's); hems at 0.95, 0.86 and 1.2 m | cloth (rags) drawn as coats | built from sizes |
| red umbrella | 94 cm tall, 1.16 m across the open ribs | grabbable | `models/umbrella.glb` (CC0) on a small wooden shelf beside the coats |
| side table | 0.36 × 0.32 × 0.74 | fixed | `models/hall_side_table.glb` (CC0), painted wood |
| doorbell chime | 28 × 15 cm box at about 2 m, with two brass tubes hanging under it (22 and 28 cm long) and a steel plunger between their tops, in a dark coil | opens | built from sizes (`models/wall_box.glb`, CC0, painted off-white, is the box) |
| banister, closet | | fixed / opens | house-shell branch |

## Interactive

- **Umbrella** (`behaviours/umbrella.gd`). Grip the handle with either hand. Step clear of the wall and pull the trigger once to open it. Tilt the pole to move the dry spot. Pull again to fold it. Let go by its shelf to put it away. Tidy returns it folded.

- **Front door** (shared doors part + `lib/interact/door_knocker.gd`). It is not locked at the start. On its outdoor upper arched panel hangs the Simpsons' brass spread-wing eagle door knocker: lift the brass ring up to 80 degrees and let go to rap the strike stud with a wood-and-brass knock and haptic thump. Take the door by either knob, the outside one from the porch, and swing it: it opens into the hall up to 100 degrees, which stops it short of the coats. Nearly shut, it latches with a click; swung hard, it creaks. Turn the thumb-turn above the knob a quarter and the shut door stays shut: the knob rattles. "Tidy the room" shuts and unlocks it.
- **Doorbell chime** (`behaviours/door_chime.gd`). Two brass tubes hang under the box: tube 1, the short one on the west, is the high note; tube 2, the long one, the low note. Strike either with a fingertip, a knuckle or something in your hand, or throw a thing at it, and it rings its own note, louder the harder. It rings on and dies away; a fingertip laid on it while it rings stops it. A thing thrown at the box itself rings nothing.
- **Doorbell** (`behaviours/doorbell.gd`). The push is outside, on the porch (see its sheet). It drives the chime's plunger, which you can watch: pushed in, the plunger shoots across and strikes tube 1, "ding"; let out, its spring throws it back into tube 2, "dong", like a real two-note chime. Hold it in and you hear only the ding. A thing thrown at the button rings it. The sound comes from the tubes, here in the hall, and reaches the porch through the door. Neither behaviour does anything between strikes.
- **Jackets** (shared cloth, `"cloth": "rag"` with a `"rail"` and `"look": "coat"` or `"shirt"`). Each hooks its collar directly onto its wooden peg shaft behind the peg's round wooden end-cap, with sloped shoulders draping downward and back toward the wall below the rack board, and a coat or short-sleeved jacket drawn on its front: a collar, lapels, three buttons, sleeves and pockets. Take one anywhere and it comes off with the hand; let go, it drops to the floor. Hold its collar back against the peg and let go to hang it up again, or knocked hard it falls off. "Tidy the room" hangs them back.

## Easter eggs

None.

## Checks

- Ceiling 2.4 to 2.5 m. Side table 0.68 to 0.80 m high. Doorbell chime 24 to 32 cm wide. Coat rack 0.9 to 1.1 m long.
- Four cameras: from by the coats in the south-west corner up the hall; from the far end of the hall back to the front door; from the living room arch to the coats and the door; from the middle of the hall to the front door, the doorbell and the chime.

## Open questions

- The jackets are still flat sheets in outline: the cloth part now draws a coat on them (`"look": "coat"`, a small shared change), but their edges are straight, with no shoulders or sleeves standing out. Whose jackets they are (Homer's brown, Marge's green, Bart's red) is a guess.
- The three jackets are soft bodies, simulated every physics frame, as all cloth is. On the PC, taking their soft bodies out changed the physics time by less than the noise (about 0.4 ms a frame either way, so well under 0.05 ms each). Not yet measured on the Quest.
- The clay shots are drawn by Blender's line finder, which sometimes draws the east wall's hidden bottom edge through the side of the stairs (a stray line or two dashes on the wall under the stairs). It isn't in the app, whose lines are baked from the meshes. The second camera stands 5 cm further east, where it doesn't happen.
- The closet door opens up to 95 degrees about its west edge onto a hollow coat-closet interior (`"shelves": 0`), stopping cleanly before meeting the west wall or its skirting.
- The game's hall also has an orange sideboard with blue doors, a grandfather clock, a potted plant and a green rug on an orange floor. None of them fits beside the closet door's swing, and the bullets didn't ask for them. The floor stays the house's teal carpet; the game's is orange.
- The front door has no window. On the show it has a small one near the top.

## Sounds

- `umbrella_open` and `umbrella_close` play at the pole as the spring moves. The hand feels the latch click home.

- `doorbell_ding`: tube 1's note, G5. One bar of a real two-bar door chime, struck (godot/sounds/CREDITS.md).
- `doorbell_dong`: tube 2's note, E5, a little under four semitones lower. The same chime's other bar.
