# Room sheet: Kitchen hallway

**Status:** built (two doors, the walled stairs down, the broom closet, the light)

## References

- The show's "mystery hallway" east of the kitchen: pink walls and the basement door. In the show (season 8, "Homer vs. the Eighteenth Amendment") the basement door is one plain door in a solid pink wall, with a dark, shut-in stairwell behind it: no railing and no open well on the ground floor. No reference shows a back door in this hall.
- Clean-room CC0 models (`models/light_switch.glb`, `models/wall_outlet.glb`, `models/ceiling_dome.glb`, `models/air_vent.glb`, `models/wood_pole.glb`) supply the light switch, outlet, ceiling lamp, air vent and wooden handles for the broom and mop.

## Size and shell

- **Room:** 1.2 m west to east by 4.6 m south to north. **Ceiling:** 2.44 m.
- **Walls, floor, skirting:** pink walls (#E98FB0), darker pink skirting, the house's teal carpet.
- **Openings:**
  - kitchen arch: west wall, 0.25 m along, 1.00 m wide, 2.10 m high
  - garage door: east wall, 0.40 m along, 0.90 m wide, 2.03 m high. A plain opening here: its door swings into the garage, so the garage declares it.
  - rumpus room arch: east wall, 3.20 m along, 1.00 m wide, 2.10 m high
  - half bath door: north wall, 0.20 m along, 0.80 m wide, 2.03 m high. A plain opening here: its door swings into the half bath, so the half bath declares it.
  - The south wall is plain wall. There is no back door: the dining room is right behind it, and the yard is reached elsewhere.
- **Floor hole:** 0.69 × 2.56 m along the west wall (y 1.44 to 4.0), over the basement stairs.
- **Where it sits in the house:** offset `[9.08, 0]`. West to the kitchen, east to the garage and the rumpus room, north to the half bath, south to the dining room. The hall has no outside wall.

## Layout

The stairs down run along the west wall, top at the north end by the half bath, going south. They are shut in from floor to ceiling by one wall, 6 cm thick, that turns the corner: across their south end and along their east side (a box with a `plan`, so no line shows at the corner). Its south end stands on the floor at the edge of the hole, so nothing of it shows from below. A 0.45 m walkway is left beside them. The basement door is the only way in. Its frame (boxes: a header, a west jamb, a thin east casing) is set between the west wall and the stairwell's east wall, across the head of the flight, so you turn west off the landing, open it, and go down facing south. It swings south, over the head of the flight, and opens up to 85 degrees, where it stands against the west wall with its far knob just off it. The show's door swings out into the hall. Ours can't: the landing is only 0.54 m deep, and the half bath door is there.

The broom closet is a narrow tall cupboard (0.29 × 0.25 m inside) built from boxes in the south-west corner. Its side panel stops 3 mm from the door's hinge edge. The broom and the mop stand in it.

The light switch is on the west wall between the kitchen arch and the stairwell's south wall, the ceiling lamp in the middle of the ceiling over the walkway.

**The stairs and the basement.** The flight itself is in `rooms/basement/spec.json`, built by this room: the stairs (14 steps, 2.74 m rise), a banister, and a ceiling light with a pull chain at their foot. The basement was widened from 8.84 to 9.77 m so it reaches under the hallway as far as the stairs. Nothing else in the basement was touched.

## Props

| Prop | Real size | Tag | From |
|---|---|---|---|
| basement door | 0.63 × 2.01, a knob on a neck each side (a real one is 0.76 to 0.81) | opens (a door that is a part) | built from sizes, lavender like the kitchen's doors; hangs from the air vent prop over it |
| broom closet door | 0.28 × 2.07 | opens (a door that is a part) | built from sizes, lavender; hangs from the outlet prop |
| broom | 1.3 long, bristles 0.18 wide | grabbable, wood | `models/wood_pole.glb` (CC0) handle, head added and joined |
| mop | 1.28 long, round string head | grabbable, wood | `models/wood_pole.glb` (CC0) handle, head and collar added and joined |
| light switch | 0.115 high | moves | `models/light_switch.glb` (CC0) |
| outlet | 0.115 high | fixed | `models/wall_outlet.glb` (CC0) |
| ceiling lamp | 0.32 across | fixed | `models/ceiling_dome.glb` (CC0) |
| air vent | 0.3 wide, over the basement door | fixed | `models/air_vent.glb` (CC0) |
| stairwell wall | 6 cm thick, floor to ceiling, L-shaped | fixed, solid to the body | built from sizes (one of `boxes` with `"wall": true` and a `plan`), with a skirting of the same shape on the hall side |

The two doors that aren't in openings are parts of host props (a hinge with `"door"`), so they are real doors: knobs, latching, and they stop the body. Their hosts (outlet, air vent) are just things on the wall.

## Interactive

- Both doors open by the knob with the shared doors part and latch when let go nearly shut. The basement door opens onto the stairs.
- The broom and mop come out of the closet in a hand, carried as one thing with their heads, and land as wood. "Tidy the room" stands them back in the closet.
- A fingertip on the light switch darkens the hallway and the ceiling lamp goes out with it.
- Walking: shut, the basement door stops you at the top; open, you walk down the flight to the basement floor and back up.
- The basement light's pull chain switches the basement's lights.

Dev shots of things in use (basement door open to its limit against the west wall, broom closet open, walking down the stairs, a fingertip on the light switch) were taken in the app and look right; they are not in git.

## Sounds

None new. The shared door latch and creak, wood landing, lamp click and knob click cover everything here.

## Easter eggs

None yet.

## Checks

- Ceiling 2.4 to 2.5 m. Broom 1.2 to 1.45 m long, mop 1.15 to 1.4 m, ceiling lamp 0.25 to 0.45 m across, light switch 0.10 to 0.13 m high.
- Six cameras: from the kitchen arch, from the half bath, down the basement stairs from inside the stairwell, across to the broom closet, along the stairwell wall from the south end, and at the south end's plain wall.
- In the room's own shots the stair hole shows white: the basement isn't drawn in a one-room shot.
- Test: `godot/tests/rooms/kitchen-hallway.gd`. Fake hands open each door by its knob (the basement door too, before the walk down the stairs), take out the broom and mop, and touch the light switch. It also checks that the basement door at its limit stays off the west wall, that the room has no stair rail and no back door, that the stairwell wall stands from floor to ceiling round the south end and east side of the stairs and meets the door's jamb and header with no gap, that the stick walks the walkway end to end and the wall stops the body from the walkway and from the kitchen arch end, that the broom and mop are wood, and that tidying puts them back in the closet.
- The test's fake fingertip presses the light switch through a small shared change: `godot/lib/touch_points.gd` (the light switch and the phone's points) now also feels `PushButton.fake_tips`, as buttons do. So the app's `--hand` dev shot flips a light switch too.

## Open questions

- The hall is too narrow for real sizes: it is 1.2 m wide inside. The flight takes the west 0.69 m (a real one is 0.9 m or more) and leaves a 0.45 m walkway (a real hall is 0.9 m or more); the basement door is 0.63 m and swings over the head of the flight. The player gets through all of them. The real fix is a wider hall (move the garage and the rumpus room about 1 m east), which changes the neighbours' offsets, so it is not done here. Worth doing?
- The walkway beside the stairwell is now 0.45 m wide between two full-height walls for 2.6 m. The body gets through, but it is tight. Widening the hall would fix it.
- The show's basement door is arched and red-brown; ours is flat-topped and lavender like the house's other doors.
- Does the broom closet stay? No reference shows one. It is a slim cupboard in the corner because there's no room behind any wall (the neighbours' walls stand right behind this room's). Fine, or should it be bigger once the hall is wider?
- The wall phone by the arch (optional) isn't built.
