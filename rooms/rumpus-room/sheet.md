# Room sheet: Rumpus room

**Status:** built (first pass: the punching bag, the toy box with its toys, the window with yellow curtains, the light)

The classic pink version (decision D7), from the approved bullets (2026-12-06).

## References

- The TheRealJims video stills in `springfield-vr-legacy/reference/video/` (listed in that repo's PLAN.md): `02-20` (seasons 1 to 5: pink walls, green carpet, arches, the hanging punching bag with a face scribbled on it, a lime toy box with dark spots behind it) and `03-16` (a later season: the teal carpet with red X's).
- Josh Weinstein's staff floor plan: the rumpus room is the back right of the ground floor, behind the garage, with its own north window (one of the three back windows seen from the yard).
- The game has no rumpus room. Clean-room CC0 models (`models/window_curtains.glb`, `models/light_switch.glb`, `models/ceiling_dome.glb`, `models/wall_outlet.glb`, `models/wood_pole.glb`) supply the curtained window, light switch, ceiling dome, outlet and eye-bolt shank.

## Size and shell

- **Room:** 4.4 m west to east by 4.4 m south to north, about 19 m², a real family room's size. Unchanged from the shell.
- **Ceiling:** 2.44 m.
- **Walls, floor, skirting:** the rumpus room's own colours, sampled from the show into docs/style.md ("Rumpus room"): violet-pink walls, a green carpet.
- **Openings:**
  - hallway arch: west wall, 0.76 m along, 1.00 m wide, 2.10 m high (matches the kitchen hallway's "rumpus room arch")
  - window: north wall, 1.35 m along, 1.70 m wide, sill at 0.80 m, 1.40 m high. The same size and height as the TV room's, so the three back windows match. (The shell had it 1.6 m wide with the sill at 0.9 m.)
  - side window: east wall, 1.40 m along, 1.60 m wide, sill at 0.90 m, 1.20 m high. The shell's window, kept as it was: bare, without curtains (the bullets dress one window).
- **Where it sits in the house:** offset `[10.52, 2.44]` (ground floor). West to the kitchen hallway, south to the garage (solid wall), north and east are outside.

## Layout

Walk in through the arch from the hallway, facing east: the punching bag hangs straight ahead in the middle of the room's south half (centre 2.6 m east, 1.3 m north), its scribbled face looking at you. Behind it, against the east wall, is the toy box, as in the show. The window with its yellow curtains is in the middle of the north wall. A second window, bare, is in the east wall north of the toy box. The light switch is on the west wall just north of the arch, at 1.2 m; the ceiling lamp is in the middle of the ceiling's north half, clear of the bag's rope.

## Props

| Prop | Real size | Tag | From |
|---|---|---|---|
| punching bag | bag 0.38 across × 1.0 long, foot 0.55 off the floor, a red leather band round its top 8.5 cm deep; a red rope 3.6 cm thick, 0.77 m long, tied to an eye bolt in a 9 cm plate on the ceiling | fixed, swings | built from sizes round `models/wood_pole.glb` (CC0, the eye bolt's shank); the plate is a box and stays still |
| toy box | 0.48 deep × 0.86 long × 0.52 high with its lid; walls 2 cm, floor 0.2 m up | opens (lid) | built from sizes: walls are `boxes`, the lid and spots added to `models/wall_outlet.glb` (CC0) behind the box |
| four wooden blocks | 8 cm cubes, red, yellow, blue, orange | grabbable, wood | built from sizes (`boxes`) |
| rubber ball | 16 cm, red | grabbable, rubber | built from sizes (an added loose part) |
| window frame and yellow curtains | 2.5 wide, 1.68 tall | opens (cloth) | `models/window_curtains.glb` (CC0) |
| ceiling lamp | 0.4 across | fixed (lamp) | `models/ceiling_dome.glb` (CC0) |
| light switch | 0.115 high | moves | `models/light_switch.glb` (CC0) |

The bag and box are drawn from sizes because the game has neither. Real heavy bags are 0.35 to 0.4 m across and 0.9 to 1.2 m long; toy chests about 0.9 × 0.45 × 0.5 m.

## Interactive

- **Punching bag** (`behaviours/punching_bag.gd`, on the shared swinging part: `"swings": "down"`). Punch it, slap it or throw something at it: it swings on its rope with a dull thump, louder the harder it was hit, and swings on for several seconds before it settles. It is heavy: a hard punch knocks it out about 20 degrees at most and the fist sinks into it for a moment instead of shoving it on (a hand would otherwise push it as if it weighed nothing), and a thrown block barely moves it. Take hold of it and pull it aside; let go and it swings back. It thumps from the physics telling it something touched it, as the dining room's chandelier jingles, so it costs nothing while it hangs still.
- **Toy box** (`behaviours/toy_box.gd`, on a shared hinge). Lift the lid by its front edge: its hinge creaks, and it opens up to 85 degrees, upright beside the wall, and stays where you leave it. Let it down nearly shut and it closes itself with a hollow thud. Inside are four wooden blocks and a rubber ball, loose things to take out and throw; the ball bounces.
- **Curtains:** the two yellow curtains are cloth on their rail: push them, or take a hem and draw them aside, and they stay.
- **Light switch:** a fingertip on it darkens the room, and the ceiling lamp goes out with it.
- **Tidy the room** puts the blocks and the ball back in the box, shuts the lid, stills the bag, spreads the curtains and turns the light on.

## Easter eggs

None. (The bag's scribbled face is from the show's own drawing of it.)

## Checks

- Ceiling 2.4 to 2.5 m. The bag's ceiling plate's top 2.43 to 2.45 m. The room test checks the bag itself (0.3 to 0.45 m across, 0.9 to 1.2 m long, foot 0.4 to 0.7 m up) and its rope (0.7 to 0.85 m long, 2.5 to 5 cm thick, its top in the eye bolt, the eye under the plate). Window and curtains 2.4 to 2.6 m wide. Ceiling lamp 0.3 to 0.5 m. Light switch 0.10 to 0.13 m. Toy box sides' top 0.44 to 0.52 m.
- Four cameras: from the hallway arch looking east at the bag; from the north-east corner back to the arch; from the south-west corner to the window; across the bag to the toy box.
- Test: `godot/tests/rooms/rumpus-room.gd`. Fake hands punch the bag hard (it swings 5 to 40 degrees, thumps, settles), take it and pull it aside (it swings back), lift the toy box lid (creak, stops at 85 degrees off the wall, stays up), take each toy out and set it on the carpet, let the lid down (it shuts with a thud), throw a block at the bag (it is struck and thumps), drop the ball (it bounces), draw both curtains, work the light switch, and tidy the room.
- Dev shots in the app, looked at and right (not in git): from the arch; the toy box open with its toys; a hand on the bag; a fingertip on the light switch with the room dark; the window and curtains.

## Open questions

- **The carpet.** The season 1 to 5 still shows a plain green carpet, which is built. The teal carpet with red X's in a navy grid is from a later season (the `03-16` still). Want the X's? They would need a drawn floor or a rug.
- **More arches.** The show's room opens through arches to other spaces; here the only arch is the hallway's, because the garage is south (a solid wall in the garage's spec) and the yard north and east. A second arch would mean a matching opening in the kitchen hallway or the garage, which this branch may not change. Want one (say a second arch into the hallway further north)?
- **The room is bare, as the bullets are.** The same still also shows a framed Marge portrait, a wall planter with a plant, and a block left on the floor. Add them?
- **The east window.** The shell's east window is kept, bare. The show's room seems to have one window. Take it out, or dress it with curtains too? (The TV room uses the game's only window of that kind; the game's other curtained window, on the west wall of its TV room, is a different style, with tie-backs.)
- **The north window's size.** It was made 1.7 m wide with its sill at 0.8 m (the shell had 1.6 m and 0.9 m), the same as the TV room's, so the three back windows match. It is an outside wall, so no neighbour changes. Fine?

## Sounds

- `punching_bag_thump`: a fist on the heavy bag, a deep dull boom with a leather slap. Now a Kenney recording (`godot/sounds/CREDITS.md`), in three takes.
- `toy_box_creak`: the toy box lid's hinge, a short dry creak. Now a Kenney recording (`godot/sounds/CREDITS.md`).
- `toy_box_shut`: the lid coming down, a hollow wooden thud and a rattle of toys. Now a Kenney recording (`godot/sounds/CREDITS.md`).
