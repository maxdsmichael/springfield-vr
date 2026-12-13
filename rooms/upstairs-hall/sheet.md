# Room sheet: Upstairs hall

**Status:** built. Furnished, with the linen closet's doors and towels, the side table drawer and photos, the pictures on their nails and the light switch working. The railing at the landing is not this room's (below).

## References

- The show gives the hall pink walls, framed pictures and a red side table on a green rug. The linen closet opens. The stairwell owns the railing.
- The red table keeps the proportions of the original hall table. Its top sits over one sliding drawer and four legs.
- Josh Weinstein's staff floor plan (upstairs): the hall runs west to east through the middle of the floor, with the stairs coming up at its west end.

## Size and shell

- **Room:** 5.84 m west to east by 1.4 m south to north. Checked in the size pass (2026-12-07): a real upstairs hall is 1.0 to 1.2 m wide, so 1.4 m is already generous, and its length is fixed by the parents' bedroom at the west end and Bart's room at the east. Kept. With the linen closet standing 0.42 m out from the north wall, the hall is 0.98 m wide there, a real hall's width.
- **Ceiling:** 2.44 m.
- **Walls, floor, skirting:** the house's pink walls and teal carpet from docs/style.md.
- **Openings:** unchanged by this pass.
  - parents door: a doorway in the west wall, 0.24 m along, 0.90 m wide, 2.03 m high
  - lisas door: a doorway in the north wall, 0.96 m along, 0.90 m wide, 2.03 m high
  - barts door: a doorway in the north wall, 3.96 m along, 0.90 m wide, 2.03 m high
  - stairs: a square opening in the south wall, at its west end, 2.40 m wide, 2.30 m high, to the stairwell and its landing
  - bathroom door: a doorway in the south wall, 3.01 m along, 0.90 m wide, 2.03 m high
  - maggies door: a doorway in the south wall, 4.70 m along, 0.90 m wide, 2.03 m high
- **Doors:** every doorway off the hall to a bedroom or a bathroom has a door, and the room beyond declares it, so it swings into that room and away from the hall (docs/room-spec.md, "Doors"). This room's openings stay plain arches of the same size. The doors are named `upstairs hall door` in each room (`t._holdable("upstairs hall door", "lisas-room")`), and this room's test opens each by its knob on the hall's side.

  | Opening here | Into | Hinge, swing | Lock | Declared in |
  |---|---|---|---|---|
  | parents door | Homer and Marge's bedroom | north end, in, 95° | no | `parents-bedroom` |
  | lisas door | Lisa's room | east end, in, 100° | no | `lisas-room` |
  | barts door | Bart's room | west end, in, 100° | no | `barts-room` |
  | bathroom door | the bathroom | west end, in, 100° | yes, inside | `bathroom` |
  | maggies door | Maggie's room | east end, in, 100° | no | `maggies-room` |
  | stairs | the stairwell | no door: the open side of the landing | | |

- **The railing:** the half wall at the landing is being replaced by a railing ("railings") on another branch, in the stairwell's spec. Not built here; this room leaves the stairwell alone.
- **Where it sits in the house:** offset `[4.44, -1.04, 2.74]` (upstairs, 2.74 m up). West to Homer and Marge's bedroom, north to Lisa's and Bart's rooms, south to the stairwell, the bathroom and Maggie's room.

## Layout

The stairs come up at the west end, on the south side, through the [stairwell](../stairwell/sheet.md). The light switch is on the side of the stair opening, facing west, 1.2 m up: at your right hand as you step off the top stair, and in sight from the landing. (It was on the south wall a little further east, but turned edge-on, so it stood out of the wall and seemed to float; and it was behind you as you came up.) The linen closet is built against the north wall in the 2.1 m between Lisa's and Bart's doors, its two doors opening out into the hall. At the far east end, the end you see as you come up the stairs, the red side table stands against the east wall on a green rug, with three family photos on it and the big family picture above it. Three more pictures hang where there is wall: a sailboat on the north wall by the parents' door, Maggie between the closet and Bart's door, and a landscape on the south wall between the bathroom and Maggie's doors. Two ceiling lamps, one over each half. Every doorway and every door's swing is kept clear: the doors open into the rooms, and nothing stands in front of a doorway (the rug is flat, and walked over).

## Props

| Prop | Real size | Tag | From |
|---|---|---|---|
| Linen closet: two sides, a header and a casing | 1.0 m wide, 0.42 m deep, to the ceiling; opening 0.84 × 2.05 m | fixed (walls) | built from sizes (`boxes`) |
| Linen closet doors, two | 0.42 × 2.04 m each, knobs 1.0 m up | opens | drawn from sizes: doors like a doorway's (`"door"` in their hinges), purple with yellow knobs like the other upstairs doors |
| Shelves, four | 0.84 × 0.40 m, tops at 0.45, 0.85, 1.25, 1.65 m | fixed | built from sizes |
| Folded towels, sheet and blanket | bath towels 0.33 × 0.27 × 0.05 m, hand towels 0.26 × 0.22 × 0.04 m | fixed; three grabbable (cloth) | built from sizes |
| Laundry hamper on the closet floor | 0.38 × 0.30 × 0.40 m | fixed | the game's upstairs waste bin, painted wicker |
| Side table | 0.55 × 0.40 m, 0.72 m tall | opens | built from sizes, with a round pull and an open tray |
| Green rug | 1.3 × 0.9 m | fixed, walked over | the game's doormat, made rug-sized and painted green |
| Family photos, three | 0.18 to 0.20 m tall | grabbable | the game's living room photos (Marge, Lisa twice). The game drew the piano one with no back: it is closed (`cap`), so it isn't see-through from behind in a hand |
| Family picture frame | 0.52 × 0.35 m | opens (tilts) | frame and mat from sizes; on the panel, the game's own family portrait (the top left of its sheet of family pictures: `shelves_simpsonsmaggie` in the PS3 files, `shelves_simpsons_noesisdupname_017` in the FBX export) |
| Three more picture frames | landscape 0.34 × 0.44, sailboat 0.43 × 0.32, Maggie 0.27 × 0.38 m | opens (tilts) | frames and mats from sizes, each shaped to its picture; on the panels, the game's own paintings (`picture_landscap`, `picture_bartboat`, `picture_maggie`) |
| Ceiling lamps, two | 0.32 m across | fixed | the game's ceiling lamps |
| Light switch | 11.5 cm plate | moves | the game's house |

## Interactive

- **Linen closet doors.** Take either by its knob and swing it out into the hall, up to 110°. It stays where you leave it. It clicks gently shut or thumps if slammed (the shared doors part, `godot/lib/interact/door.gd`). Shut, it stops you walking into it.
- **Towels.** The top towel of each bath towel stack and the top hand towel come off the shelves: loose things made of cloth, light and soft, that land with a soft thump (`land_soft`). The rest of the linen is fixed.
- **Side table drawer.** Pull the dark red knob. The drawer slides 23 cm into the hall. Push it nearly closed and it draws itself shut. The framed photos stay on the top.
- **Family photos.** All three photos on the side table can be picked up and carried. A photo hit by something thrown tilts or falls. As in the living room.
- **Pictures on nails** (`godot/behaviours/wall_picture.gd`). Each picture hangs on a nail: a hinge whose line runs out of the wall through the nail, 20° either side of level. Knock one with a hand or hit it with something thrown, and it knocks on the wall (`picture_knock`) and tilts, and stays crooked. A hand's bump knocks once, however long the hand slides across the frame. Take its frame and turn it, and it stays where you leave it: straighten it, or tilt it on purpose. It never latches, so it is never frozen and anything can knock it; at rest it sleeps and costs nothing. The pictures can't be taken off the wall: the photos on the table are the ones to carry.
- **Light switch** at the top of the stairs: a fingertip on the plate darkens the hall and both ceiling lamps, and lights them again.

"Tidy the room" in the settings shuts the drawer and closet doors, puts the towels back on their stacks and the photos on the table, hangs every picture level, and switches the lights on.

## Easter eggs

None.

## Checks

- Ceiling 2.4 to 2.5 m. Side table top 0.40 m deep by 0.55 m wide, 0.72 m up. Linen shelves: the second's top 0.8 to 0.9 m up, the top one's 1.6 to 1.7 m. Photos 0.16 to 0.26 m tall. Rug 1.1 to 1.5 m by 0.7 to 1.0 m. Light switch plate 10 to 13 cm. Ceiling lamps 0.25 to 0.45 m across.
- Shots: from the top of the stairs down the hall to the side table; from the east end back to the stairs; the linen closet; the side table and the family picture; the west end with the sailboat.
- Test: `godot/tests/rooms/upstairs-hall.gd` opens every upstairs door by its knob, then swings both closet doors open and shut (they latch, and opened wide they stay in the hall), checks the three towels are loose cloth, carries one out of the closet and drops it on the floor, opens and closes the drawer with opposite hands, checks the frames stay in place, carries a photo and throws it from the hand at another, which tilts or falls, takes a towel off its shelf and throws it from the hand at the landscape (it tilts with a knock, and stays crooked), straightens it by hand and tilts it by hand, brushes Maggie's picture with an open hand (it tilts with one knock, and the hand never takes it), touches the light switch, and checks "Tidy the room" puts it all back.

## Open questions

- The family photos on the table are the game's Marge photo and two of its Lisa photos (its other photos are too wide for the table). Swap one for a redrawn Bart or Homer?
- The frames show the game's own pictures, taken from your game when the room is built (`game_texture` on the panel, docs/room-spec.md). Open: the sailboat is the same painting as the TV room's. The game's own upstairs hall has one picture of its own, a portrait of a man in a top hat (`sim_potrait01`), which could take the sailboat's place.
- The linen closet stands out from the north wall, as a built-in cupboard. A real one would be set into the wall, which would take 0.42 m out of Lisa's or Bart's room. Keep it standing out?
- On the show the kids' doors may differ from the hall's purple. Sample them from a still. (From the size pass.)

## Shared files

- `tools/test_godot.py`: the house test's frame limit goes from 40,000 to 150,000 and its time limit from 600 s to 1500 s (a new `timeout` argument to `run_godot`, 600 s by default for the other tests). From the size pass; this pass leaves it alone.
- `tools/blender/build_room.py` and `docs/room-spec.md`: a `grabbable` box takes `material` and `mass` like a prop (it used to be wood whatever the spec said). The folded towels are cloth boxes. A small change in the build (the box's object is kept, and a loop copies the two keys onto it: 5 lines in, 2 out), one sentence in the doc; boxes without them are built as before. This room's test checks the towels are cloth.
- `godot/behaviours/wall_picture.gd`: new, for pictures on nails. Any room can use it: a prop with `"behaviour": "wall_picture"` whose pictures are `moving ` parts with a hinge out of the wall. A hand you see that bumps a frame knocks it once (the hand itself pushes it round).
- `docs/interactions.md`: an "Upstairs hall" list under "What must still work".
- `tools/blender/build_room.py`, `tools/picture_map.py` (new), `tools/validate.py`, `tools/test_tools.py` and `docs/room-spec.md`: `game_texture` (and `crop`) on an added box shows one of the game's own pictures on its front. A box without it is built as before.

## Sounds

- `picture_knock`: a framed picture knocking against the wall when struck, a dull wooden tap and a softer one as it bounces back. Now a Kenney recording (`godot/sounds/CREDITS.md`).

The drawer uses `slide_knock` and `slide_shut`. The closet doors use the shared door sounds (`door_unlatch`, `door_latch`, `door_slam`), the towels `land_soft`, the photos `land_wood`, and the switch `knob_click`.
