# Room sheet: Front hall and stairs

A grandfather clock stands against the stair wall. Beside it, the console has a drawer for odds and ends and a low shelf for shoes.

## References

- Josh Weinstein's staff floor plan (downstairs) for where the hall and its stairs sit: one straight flight along the east wall, climbing from the front door toward the kitchen.
- The show, seasons 3 to 8: pink walls, a lilac banister, an arched front door, coats by the door, the mystery closet at the far end.
- The game’s front hall suggested the clock and hall table. See the [tour notes](../../docs/references/fortnite-house-tour.md) for ideas about how to group everyday things near the door.

## Size and shell

- **Room:** 2.4 m west to east by 5.0 m south to north. It fits the rooms round it.
- **Ceiling:** 2.44 m, open over the flight.
- **Walls, floor, skirting:** the house's pink walls and teal carpet from docs/style.md.
- **Openings:**
  - living room arch: west wall, 1.20 m along, 1.80 m wide, 2.10 m high
  - dining room arch: east wall, 0.05 m along, 0.80 m wide, 2.10 m high
  - front door: south wall, 0.70 m along, 1.00 m wide, 2.10 m high, round-topped. The opening is called `front`, so its door is `front door`. It opens onto the front porch (rooms/front-porch), where the app starts. It is the house's entrance (`"entrance": true`): "Doors: All open" in the settings leaves it shut, since you ring the bell and open it yourself. Its outside casing and lining use dark brown trim (`"frame_beyond"`).
- **Stairs:** one straight flight along the east wall, 1.2 m wide, from 1.08 m to 3.96 m along the room, climbing north. 13 risers of 21 cm, up 2.74 m to the stairwell's landing.
- **Banister and closet:** from the house-shell branch, not this pass. The banister runs down the open side of the flight from a newel post at its foot. The closet is the mystery door in the north-west corner (x 0 to 1.2, y 4.4 to 5.0), kept clear.
- **Where it sits in the house:** offset `[4.44, -5.24]` (ground floor). West to the living room, east to the dining room, north to the kitchen wall.

## Layout

Coming in the front door, the stairs are on your right. The door hangs on the east jamb and opens toward the stairs. On the west wall, between the door and the living room arch, is a board of three coat pegs with a coat on each. They are hung close and overlap, as coats on pegs do: the middle peg is longer, so the green coat hangs in front of the other two. The doorbell's chime box hangs on the south wall just east of the door, high over its hinge side, at about 2 m. Its push is outside, on the porch.

The closet door needs the space against the west wall. The console stands along the stair rail instead, with the drawer facing west. Its shallow top holds keys, mail and a potted aloe. The clock sits just beyond the console, where the stair wall is tall enough for the whole case. Its dial faces west across the runner toward the valley landscape.

## Props

| Prop | Real size | Tag | From |
|---|---|---|---|
| front door | leaf 1.0 × 2.1, plain coral arch, violet knobs, thumb-turn deadbolt, one-way viewer and a silver-toned eagle knocker | opens | the shared doors part |
| coat rack | board 1.07 m long, 10 cm tall, at 1.62 m; pegs 6.5 cm long (the middle one 11.5 cm), 31 cm apart, with a flat round end | fixed | built from sizes (`models/wall_box.glb`, CC0, painted wood, is the board) |
| brown jacket, green coat, red jacket | 50, 46 and 36 cm wide (a man's, a woman's, a boy's); hems at 0.95, 0.86 and 1.2 m | cloth (rags) drawn as coats | built from sizes |
| console | 0.94 m long, 0.33 m deep, 0.776 m high | fixed, drawer slides | original model with a shared drawer |
| grandfather clock | 2.01 m high, 0.48 m wide | fixed, working dial, swinging pendulum and hourly chime | original case with the shared clock mechanism |
| mail, keys, aloe and two sneakers | plant 38.5 cm high | grabbable | original models |
| valley landscape | 84 × 52 cm | grabbable | original model |
| striped runner | 0.62 × 2.24 m | fixed, walked over | original model |
| red umbrella | 94 cm tall, 1.16 m across the open ribs | grabbable | `models/umbrella.glb` (CC0) on a small wooden shelf beside the coats |
| doorbell chime | 28 × 15 cm box at about 2 m, with two brass tubes hanging under it (22 and 28 cm long) and a steel plunger between their tops, in a dark coil | opens | built from sizes (`models/wall_box.glb`, CC0, painted off-white, is the box) |
| mitten rail | 38 cm wide, 1.59 m above the floor | fixed, two wearable mittens | Wooden rail with brass pegs below the doorbell chime |
| banister, closet | | fixed / opens | house-shell branch |

The eight original models come from `tools/blender/make_hall.py`.

## Interactive

- **Mittens** (`behaviours/mittens.gd`). Grip either mitten to put it on. The hand is free to open the door or scoop snow. Grip either empty peg to put it back. Tidying returns both mittens.

- Turn the long hand to set the time throughout the house. The pendulum swings once across the case each second. The brass weights stay put.
- Pull the drawer by its brass handle. The keys, mail, plant and shoes lift off separately. Lift the ring and shake it. Both keys and the fob should swing separately and rest on the table when dropped. The front door still locks with the thumb-turn.
- Turn the clock through twelve. Count twelve strokes at noon or midnight and one at one o’clock. Knock the brass weights and compare their metal notes with the wooden case.
- Take the valley picture down and let go near its place to hang it again.
- **Umbrella** (`behaviours/umbrella.gd`). Grip the handle with either hand. Step clear of the wall and pull the trigger once to open it. Tilt the pole to move the dry spot. Pull again to fold it. Let go by its shelf to put it away. Tidy returns it folded.

- **Front door**. It starts unlocked. Push the left knob from the porch or pull from the hall. The east hinge stops at 96 degrees, clear of the bottom stair. The thumb-turn locks the shut door and the knob rattles. Tidy shuts and unlocks it. Bring one eye up to the small viewer above the knocker to see the porch. Its dark outside face keeps the reverse view private. The ring still lifts to 80 degrees and falls onto the stud with a recorded knock and a haptic pulse.
- **Doorbell chime** (`behaviours/door_chime.gd`). Two brass tubes hang under the box: tube 1, the short one on the west, is the high note; tube 2, the long one, the low note. Strike either with a fingertip, a knuckle or something in your hand, or throw a thing at it, and it rings its own note, louder the harder. It rings on and dies away; a fingertip laid on it while it rings stops it. A thing thrown at the box itself rings nothing.
- **Doorbell** (`behaviours/doorbell.gd`). The push is outside, on the porch (see its sheet). It drives the chime's plunger, which you can watch: pushed in, the plunger shoots across and strikes tube 1, "ding"; let out, its spring throws it back into tube 2, "dong", like a real two-note chime. Hold it in and you hear only the ding. A thing thrown at the button rings it. The sound comes from the tubes, here in the hall, and reaches the porch through the door. Neither behaviour does anything between strikes. With [clips from your own episodes](../../docs/audio-and-clips.md), somebody in the hall answers the bell or a knock, once, and then keeps quiet for two minutes. Hard knocking and five quick rings have answers of their own. Opening the door silences them.
- **Jackets** (shared cloth, `"cloth": "rag"` with a `"rail"` and `"look": "coat"` or `"shirt"`). Each hooks its collar directly onto its wooden peg shaft behind the peg's round wooden end-cap, with sloped shoulders draping downward and back toward the wall below the rack board, and a coat or short-sleeved jacket drawn on its front: a collar, lapels, three buttons, sleeves and pockets. Take one anywhere and it comes off with the hand; let go, it drops to the floor. Hold its collar back against the peg and let go to hang it up again, or knocked hard it falls off. "Tidy the room" hangs them back.

## Easter eggs

None.

## Checks

- Ceiling 2.4 to 2.5 m. Side table 0.68 to 0.80 m high. Doorbell chime 24 to 32 cm wide. Coat rack 0.9 to 1.1 m long.
- Six cameras cover the entrance, the view back from the closet, the coats, the doorbell, the console and the clock dial.
- The room test turns the minute hand, checks the pendulum, opens the drawer and checks clearance as the closet swings.

## Open questions

- The jackets are still flat sheets in outline: the cloth part now draws a coat on them (`"look": "coat"`, a small shared change), but their edges are straight, with no shoulders or sleeves standing out. Whose jackets they are (Homer's brown, Marge's green, Bart's red) is a guess.
- The three jackets are soft bodies, simulated every physics frame, as all cloth is. On the PC, taking their soft bodies out changed the physics time by less than the noise (about 0.4 ms a frame either way, so well under 0.05 ms each). Not yet measured on the Quest.
- The clay shots are drawn by Blender's line finder, which sometimes draws the east wall's hidden bottom edge through the side of the stairs (a stray line or two dashes on the wall under the stairs). It isn't in the app, whose lines are baked from the meshes.
- The closet door opens up to 95 degrees about its west edge onto a hollow coat-closet interior (`"shelves": 0`), stopping cleanly before meeting the west wall or its skirting.
- The runner lies on the same teal carpet as the other downstairs rooms.

## Sounds

- `umbrella_open` and `umbrella_close` play at the pole as the spring moves. The hand feels the latch click home.

- `doorbell_ding`: tube 1's note, G5. One bar of a real two-bar door chime, struck (godot/sounds/CREDITS.md).
- `doorbell_dong`: tube 2's note, E5, a little under four semitones lower. The same chime's other bar.
