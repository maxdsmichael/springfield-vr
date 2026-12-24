# Room sheet: Rumpus room

Built on 2026-12-10. The “As built” section covers changes to the original plan.

The TV den keeps the punching bag in one corner, following [decision D7](../../docs/decisions.md).

## References

- The TheRealJims video stills in `springfield-vr-legacy/reference/video/` (listed in that repo's PLAN.md): `02-20` (seasons 1 to 5: pink walls, green carpet, arches, the hanging punching bag with a face scribbled on it, a lime toy box with dark spots behind it) and `03-16` (a later season: the teal carpet with red X's).
- Every version of the room the TheRealJims video shows, scene by scene, and what repeats between them: [docs/references/therealjims-742.md](../../docs/references/therealjims-742.md) (2026-12-10). The punching-bag scene built here is a one-off; the look that recurs is built-in cupboards round the back window, patterned curtains, a noughts-and-crosses carpet, a small TV and a beanbag.
- Flavia Romaro's 3D build of that recurring version, wall by wall: [docs/references/flavia-romaro-tour.md](../../docs/references/flavia-romaro-tour.md), "Rumpus room".
- Josh Weinstein's staff floor plan: the rumpus room is the back right of the ground floor, behind the garage, with its own north window (one of the three back windows seen from the yard).
- The game has no rumpus room. Clean-room CC0 models (`models/window_curtains.glb`, `models/light_switch.glb`, `models/ceiling_dome.glb`, `models/wall_outlet.glb`, `models/wood_pole.glb`) supply the curtained window, light switch, ceiling dome, outlet and eye-bolt shank.

## Size and shell

- **Room:** 4.4 m west to east by 4.4 m south to north, about 19 m², a real family room's size. Unchanged from the shell.
- **Ceiling:** 2.44 m.
- **Walls, skirting:** the rumpus room's own violet-pink, as in docs/style.md ("Rumpus room").
- **Floor:** the noughts-and-crosses carpet: teal, a navy grid of four squares by four (1.1 m each), pink X's and purple O's. Drawn from plain shapes by a script, as the sailboat painting is. Replaces the plain green.
- **Openings:**
  - hallway arch: west wall, 0.76 m along, 1.00 m wide, 2.10 m high (matches the kitchen hallway's "rumpus room arch")
  - window: north wall, 1.35 m along, 1.70 m wide, sill at 0.80 m, 1.40 m high. The same size and height as the TV room's, so the three back windows match. (The shell had it 1.6 m wide with the sill at 0.9 m.)
  - side window: east wall, 1.40 m along, 1.60 m wide, sill at 0.90 m, 1.20 m high. The shell's window, kept as it was: bare, without curtains (the bullets dress one window).
- **Where it sits in the house:** offset `[11.12, 2.44]` (ground floor). West to the kitchen hallway, south to the garage (solid wall), north and east are outside.

## Layout

Distances are from the room's south-west corner: east, then north.

Walk in through the arch from the hallway, facing east. The den is the north half of the room; the bag has the south-east corner to itself.

- **North wall:** built-in lilac cupboards, floor to ceiling and 0.45 m deep, fill the wall either side of the window (0 to 1.35 m and 3.05 to 4.4 m east). Between them, under the window, a window seat 0.5 m high with a green cushion and cupboard doors below. Clover-print curtains on the window.
- **TV:** on a low orange table with splayed legs in front of the window seat, centre 2.2 m east, 3.3 m north, screen facing south into the room.
- **Green armchair:** facing the TV, centre 1.7 m east, 1.9 m north, clear of the arch.
- **Beanbag:** red-orange, beside the armchair, centre 2.9 m east, 2.2 m north.
- **Punching bag:** hanging in the south-east corner, centre 3.5 m east, 0.9 m north, its scribbled face toward the arch. That is 0.9 m from both walls, room for its swing (about 0.6 m at its hardest).
- **Toy box:** against the south wall, 1.5 to 2.36 m east, 1.14 m clear of the bag's centre (it was on the east wall, where the bag would now hit it).
- **South wall, above the toy box:** a dartboard, a poster frame and a portrait frame, as on the wall behind the armchair in the show. The frames are filled under the project's art rules, not copied from the show.
- **On the carpet:** a football and a teddy bear near the beanbag.
- The light switch stays on the west wall just north of the arch, at 1.2 m. The ceiling lamp moves to the middle of the room (2.2, 2.2), clear of the bag's rope.

## Props

| Prop | Real size | Tag | From |
|---|---|---|---|
| punching bag | bag 0.38 across × 1.0 long, foot 0.55 off the floor, a red leather band round its top 8.5 cm deep; a red rope 3.6 cm thick, 0.77 m long, tied to an eye bolt in a 9 cm plate on the ceiling | fixed, swings | built from sizes round `models/wood_pole.glb` (CC0, the eye bolt's shank); the plate is a box and stays still |
| toy box | 0.48 deep × 0.86 long × 0.52 high with its lid; walls 2 cm, floor 0.2 m up | opens (lid) | built from sizes: walls are `boxes`, the lid and spots added to `models/wall_outlet.glb` (CC0) behind the box |
| four wooden blocks | 8 cm cubes, red, yellow, blue, orange | grabbable, wood | built from sizes (`boxes`) |
| rubber ball | 16 cm, red | grabbable, rubber | built from sizes (an added loose part) |
| window frame and curtains | 2.5 wide, 1.68 tall | opens (cloth) | the game's window frame with pink alcove curtains |
| built-in cupboards (two banks) | each 1.35 wide × 0.45 deep × 2.44 high; 3 hollow shelves behind 3 hinged doors | opens (doors) | built from sizes (`cupboards`), doors on the shared hinge |
| window seat | 1.7 wide × 0.45 deep × 0.5 high, cushion 8 cm | fixed; its four doors open into a hollow bay | built from sizes |
| TV | 0.6 wide × 0.45 high × 0.4 deep, rabbit-ear aerial | opens (TV) | the game's TV scaled to two thirds, facing south |
| TV table | 0.9 wide × 0.45 deep × 0.4 high, orange, splayed legs | fixed | built from sizes |
| green armchair | 0.9 wide × 0.9 deep × 0.9 high, seat at 0.42 | grabbable, cloth, 22 kg | game armchair recoloured green |
| beanbag | 0.9 across × 0.6 high | grabbable, cloth, 4 kg | built from sizes |
| football | 0.28 long | grabbable, rubber | built from sizes |
| teddy bear | 0.3 tall | grabbable, soft | built from sizes |
| dartboard | 0.45 across, centre 1.73 m up | fixed | built from sizes |
| two picture frames | poster 0.6 × 0.41, portrait 0.3 × 0.4 | fixed, on nails | game picture frames |
| ceiling lamp | 0.4 across | fixed (lamp) | game |
| light switch | 0.115 high | moves | `models/light_switch.glb` (CC0) |

The bag and box are drawn from sizes because the game has neither. Real heavy bags are 0.35 to 0.4 m across and 0.9 to 1.2 m long; toy chests about 0.9 × 0.45 × 0.5 m.

## Interactive

- **Punching bag** (`behaviours/punching_bag.gd`, on the shared swinging part: `"swings": "down"`). Punch it, slap it or throw something at it: it swings on its rope with a dull thump, louder the harder it was hit, and swings on for several seconds before it settles. It is heavy: a hard punch knocks it out about 20 degrees at most and the fist sinks into it for a moment instead of shoving it on (a hand would otherwise push it as if it weighed nothing), and a thrown block barely moves it. Take hold of it and pull it aside; let go and it swings back. It thumps from the physics telling it something touched it, as the dining room's chandelier jingles, so it costs nothing while it hangs still.
- **Toy box** (`behaviours/toy_box.gd`, on a shared hinge). Lift the lid by its front edge: its hinge creaks, and it opens up to 85 degrees, upright beside the wall, and stays where you leave it. Let it down nearly shut and it closes itself with a hollow thud. Inside are four wooden blocks and a rubber ball, loose things to take out and throw; the ball bounces.
- **TV** (the TV room's `tv` behaviour): switch it on and it plays one of your own episodes, as the TV room's does (decision M2).
- **Cupboards and window seat:** every door opens on the shared hinge. Most are empty; two hold board-game boxes and spare blocks to find.
- **Football and teddy bear:** loose things to pick up and throw; the bear at the bag is the obvious thing to do.
- **Teddy bear** (`behaviours/teddy_bear.gd`). Squeeze it with the trigger and it gives in the hand. With [clips from your own episodes](../../docs/audio-and-clips.md), it also says its next line, quietly. Held against your chest for three seconds it takes a longer one. Let go and it is silent.
- **Curtains:** the two clover curtains are cloth on their rail: push them, or take a hem and draw them aside, and they stay.
- **Light switch:** a fingertip on it darkens the room, and the ceiling lamp goes out with it.
- **Tidy the room** puts the football and the bear back on the carpet, shuts the cupboards, turns the TV off, puts the blocks and the ball back in the box, shuts the lid, stills the bag, spreads the curtains and turns the light on.

## Easter eggs

None. (The bag's scribbled face is from the show's own drawing of it.)

## Checks

The checks below are the first pass's. The den adds, when built: cupboards 2.4 to 2.5 m high and 0.4 to 0.5 m deep; window seat top 0.45 to 0.55 m; TV table top 0.35 to 0.45 m; armchair seat 0.4 to 0.45 m; beanbag 0.8 to 1.0 m across; dartboard centre 1.70 to 1.76 m; the bag at least 0.85 m from each wall and from the toy box; a clear 0.9 m path from the arch to the TV. Cameras move to: from the arch; armchair to TV; TV back to the armchair and south wall; the bag's corner. The test adds: switch the TV on and off, open and shut a cupboard and the window seat, throw the bear at the bag.

- Ceiling 2.4 to 2.5 m. The bag's ceiling plate's top 2.43 to 2.45 m. The room test checks the bag itself (0.3 to 0.45 m across, 0.9 to 1.2 m long, foot 0.4 to 0.7 m up) and its rope (0.7 to 0.85 m long, 2.5 to 5 cm thick, its top in the eye bolt, the eye under the plate). Window and curtains 2.4 to 2.6 m wide. Ceiling lamp 0.3 to 0.5 m. Light switch 0.10 to 0.13 m. Toy box sides' top 0.44 to 0.52 m.
- Four cameras: from the hallway arch looking east at the bag; from the north-east corner back to the arch; from the south-west corner to the window; across the bag to the toy box.
- Test: `godot/tests/rooms/rumpus-room.gd`. Fake hands punch the bag hard (it swings 5 to 40 degrees, thumps, settles), take it and pull it aside (it swings back), lift the toy box lid (creak, stops at 85 degrees off the wall, stays up), take each toy out and set it on the carpet, let the lid down (it shuts with a thud), throw a block at the bag (it is struck and thumps), drop the ball (it bounces), draw both curtains, work the light switch, and tidy the room.
- Dev shots in the app, looked at and right (not in git): from the arch; the toy box open with its toys; a hand on the bag; a fingertip on the light switch with the room dark; the window and curtains.

## As built

Built 2026-12-10. These differ from the sheet above:

- **The TV table, armchair and beanbag sit a little further south:** the table's middle is at y 3.2, the armchair's at y 1.75, the beanbag's at y 2.1. The window seat's doors need room to swing.
- **The window seat has four doors,** not two, for the same reason.
- **The cupboards and the window seat open into real hollow bays** (`"shelves": 3` in the two floor-to-ceiling cupboards, `"shelves": 0` in the window seat), ready for board games and spare blocks.
- **The curtains are plain pink, with no clover print.** Curtains are real cloth, and cloth is one colour for now. The print waits for cloth that can carry a picture.
- **The TV is the game's own set at two thirds the size.** The CC BY model was not tried.
- **The poster is wider than it is tall** (0.6 by 0.41 m). It is one of the game's own framed pictures, and the portrait is one of the game's oval ones.
- **The east window is bare,** as the open question below says.
- **The football, the dartboard and the carpet** are drawn from plain shapes. The carpet's picture is made by `tools/draw_rumpus_carpet.py`.

## Open questions

- **The east window's curtains.** The east window stays in place. It is bare now. Give it the same clover curtains as the north window?
- **Darts.** The dartboard is fixed for now. Three darts that can be thrown and stick would need a new behaviour. Want them?
- **Later-season extras.** Seasons 15 on add wall shelves of books, a rocking horse and an easel. Left out to keep the room walkable; say if any should come in.

Settled 2026-12-10 by the TV den decision: the carpet (noughts and crosses), more arches (no: the den scenes show an ordinary wall), the bare room (now furnished), the north window's size (kept, it suits the window seat).

## Sounds

- `punching_bag_thump`: a fist on the heavy bag, a deep dull boom with a leather slap. Now a Kenney recording (`godot/sounds/CREDITS.md`), in three takes.
- `toy_box_creak`: the toy box lid's hinge, a short dry creak. Now a Kenney recording (`godot/sounds/CREDITS.md`).
- `toy_box_shut`: the lid coming down, a hollow wooden thud and a rattle of toys. Now a Kenney recording (`godot/sounds/CREDITS.md`).
