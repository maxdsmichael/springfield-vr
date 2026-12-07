# Room sheet: Kitchen hallway

**Status:** built (first pass: three doors, the stairs down, the broom closet, the light)

## References

- The show's "mystery hallway" east of the kitchen: pink walls, the back door to the yard, the basement door, a broom closet.
- The game's house supplies the light switch, outlet, ceiling lamp, air vent and the poles the broom and mop are made from.

## Size and shell

- **Room:** 1.2 m west to east by 4.6 m south to north. **Ceiling:** 2.44 m.
- **Walls, floor, skirting:** pink walls (#E98FB0), darker pink skirting, the house's teal carpet.
- **Openings:**
  - kitchen arch: west wall, 0.25 m along, 1.00 m wide, 2.10 m high
  - garage door: east wall, 0.40 m along, 0.90 m wide, 2.03 m high. A plain opening here: its door swings into the garage, so the garage declares it.
  - rumpus room arch: east wall, 3.20 m along, 1.00 m wide, 2.10 m high
  - half bath door: north wall, 0.20 m along, 0.80 m wide, 2.03 m high. A plain opening here: its door swings into the half bath, so the half bath declares it.
  - back yard: south wall, 0.40 m along, 0.76 m wide, 2.03 m high, square, with the back door (hinged east, opens in, 95 degrees). Behind it is a flat sky panel (`"backdrop": "sky"`): the yard isn't built, and the dining room's wall stands right behind this one.
- **Floor hole:** 0.69 × 2.62 m along the west wall (y 1.38 to 4.0), over the basement stairs.
- **Where it sits in the house:** offset `[9.08, 0]`. West to the kitchen, east to the garage and the rumpus room, north to the half bath, south to the dining room. The hall has no outside wall.

## Layout

The stairs down run along the west wall, top at the north end by the half bath, going south. A railing on their east side and across their foot leaves a 0.45 m walkway beside them. The basement door stands in a frame of its own (boxes: header and jambs) across the head of the flight, so you turn west off the landing, open it, and go down facing south.

The broom closet is a narrow tall cupboard (0.29 × 0.25 m inside) built from boxes in the south-west corner, beside the back door. The broom and the mop stand in it.

The light switch is on the west wall by the kitchen arch, the ceiling lamp in the middle of the ceiling over the walkway.

**The stairs and the basement.** The flight itself is in `rooms/basement/spec.json`, built by this room: the stairs (14 steps, 2.74 m rise), a banister, and a ceiling light with a pull chain at their foot. The basement was widened from 8.84 to 9.77 m so it reaches under the hallway as far as the stairs. Nothing else in the basement was touched.

## Props

| Prop | Real size | Tag | From |
|---|---|---|---|
| back door | 0.76 × 2.03 | opens (a doorway's door) | built from sizes, cream |
| basement door | 0.63 × 2.01, a knob each side | opens (a door that is a part) | built from sizes; hangs from the air vent prop over it |
| broom closet door | 0.28 × 2.07 | opens (a door that is a part) | built from sizes; hangs from the outlet prop |
| broom | 1.3 long, bristles 0.18 wide | grabbable, wood | game pole made thin, head added and joined |
| mop | 1.28 long, round string head | grabbable, wood | game pole, head and collar added and joined |
| light switch | 0.115 high | moves | game |
| outlet | 0.115 high | fixed | game |
| ceiling lamp | 0.32 across | fixed | game |
| air vent | 0.3 wide, over the basement door | fixed | game |
| stair railings | 0.9 high | fixed | built from sizes |

The two doors that aren't in openings are parts of host props (a hinge with `"door"`), so they are real doors: knobs, latching, and they stop the body. Their hosts (outlet, air vent) are just things on the wall.

## Interactive

- All three doors open by the knob with the shared doors part and latch when let go nearly shut. The basement door opens onto the stairs; the back door onto the sky panel.
- The broom and mop come out of the closet in a hand, carried as one thing with their heads, and land as wood.
- The light switch darkens the hallway and the ceiling lamp goes out with it.
- Walking: shut, the basement door stops you at the top; open, you walk down the flight to the basement floor and back up.
- The basement light's pull chain switches the basement's lights.

Dev shots of things in use (back door open onto the sky, broom closet open, walking down the stairs) were taken in the app and look right; they are not in git.

## Sounds

None new. The shared door latch and creak, wood landing, lamp click and knob click cover everything here.

## Easter eggs

None yet.

## Checks

- Ceiling 2.4 to 2.5 m. Broom 1.2 to 1.45 m long, mop 1.15 to 1.4 m, ceiling lamp 0.25 to 0.45 m across, light switch 0.10 to 0.13 m high.
- Five cameras: from the kitchen arch, from the half bath, down the basement stairs, across to the broom closet, at the back door.
- In the room's own shots the stair hole shows white: the basement isn't drawn in a one-room shot.
- Test: `godot/tests/rooms/kitchen-hallway.gd`.

## Open questions

- The hall is too narrow for a proper stairwell: the flight takes the west 0.69 m and leaves a 0.45 m walkway. The real fix is a wider hall (move the garage and the rumpus room about 1 m east). Worth doing?
- The back door is in the south wall, where the dining room is. It opens onto a sky panel for now. Where should the yard be?
- The broom closet is a slim cupboard in the corner because there's no room behind any wall (the neighbours' walls stand right behind this room's). Fine, or should it be bigger once the hall is wider?
- The wall phone by the arch (optional) isn't built.
