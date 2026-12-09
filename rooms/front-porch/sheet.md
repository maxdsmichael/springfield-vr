# Room sheet: Front porch

**Status:** built (first pass). The app starts here. You ring the bell, open the front door from outside, and walk into the house.

## References

- The show, seasons 3 to 8, the opening and the many shots of the family at the front door: a salmon house front, white trim, an arched brown door, a hedge each side, a walk straight down to the sidewalk.
- Josh Weinstein's staff floor plan (downstairs and upstairs), for where the front windows fall.
- The game has no house front. It has only the inside and the ground pieces, so the porch is built from sizes.

## Size and shell

- **Room:** 10.28 m west to east by 8.0 m south to north. It is the width of the house front, and reaches from the far side of the street to the house.
- **Ground:** the lawn is two 17 cm steps below the house floor (offset z -0.34). A step at the door brings you up level with the hall.
- **Walls:** only the north wall, which is the house front seen from outside. No ceiling and no floor: the ground is a lawn sheet, with our own sky dome over it (`textures/sky.png`, drawn by `tools/draw_sky.py`).
- **Colours:** docs/style.md, "Front porch".
- **Openings:** the front door's doorway (north wall, 5.14 m along, 1.0 m wide, 2.1 m high, round-topped, its sill at 0.34 m), and the front windows of the rooms behind: the bay window, the dining room, and upstairs the bedroom, the landing, the bathroom and Maggie's room. Their glass is the sky colour, set at the back of the hole, so from inside the house the windows look as they always did.
- **Where it sits in the house:** offset `[0, -13.48, -0.34]`. Its one doorway is the front door into the front hall.

## Layout

The front step is 2.4 m wide and 1.8 m deep, at the door. Two steps go down from it to the front walk, which runs straight to the sidewalk. The kerb and the street are beyond, and a hedge across the street. Hedges run down each side of the yard, and shrubs stand under the two front windows. The porch light hangs west of the door, and the bell push is east of it, by the latch. The roof is a low gable, its ridge running east to west. To the east, Maggie's room hangs over the driveway, and the garage door is set back under it.

The driveway is east of the east hedge, 4.9 m wide, from the sidewalk to the garage door. It is level with the lawn for its first 2.2 m, rises 34 cm over the next 4 m (a `slope` box), and its last 1.72 m, the apron, is level with the garage floor. It is part of this yard (`outdoors.also`): you walk on it, and from it round by the sidewalk to the front walk. The garage door itself is the garage's (`rooms/garage`): this room builds only the wall round the doorway.

## Props

| Prop | Real size | Tag | From |
|---|---|---|---|
| doorbell push | plate 7.6 × 11.6 cm, 14 mm proud of the wall, centre 1.2 m above the step; button 3.4 cm round | fixed, the button pushes in | one solid brass box for the plate, the button on its face |
| porch light | 14 × 14 × 26 cm lantern on a wall plate, about 2.3 m up | fixed | built from sizes |
| front step, walk, sidewalk, kerb, street, hedges, shrubs | | fixed | built from sizes |
| roofs, garage front, Maggie's overhang | | fixed | built from sizes |

## Interactive

- **Doorbell** (`behaviours/doorbell.gd`). Push the button with a fingertip: the chime box inside the front hall rings "ding" as it goes in and "dong" as it comes out. You hear it through the door. A thing thrown at the button rings it too.
- **Front door** (the front hall's door). It is not locked at the start. Take it by its outside knob and push: it swings into the hall. It is the house's entrance (`Door.entrance`), so a setting that opens every door leaves this one for you.
- **Start.** You start on the front step, 1.2 m from the door (a metre from the wall), a little to the bell's side, facing the door. The bell push is about 1.06 m off: a lean or a half step. "Back to start" brings you here. A dev shot with no `--eye` is taken from here.

## Easter eggs

None.

## Checks

- Ceiling (the eave height) 5.5 to 5.8 m. Doorbell plate 8 to 14 cm tall. Front step's top 0.32 to 0.36 m.
- Eight cameras: the start, looking at the door; from the sidewalk, the whole front; close on the doorbell; from the west lawn across to the door; up the driveway from the sidewalk to the garage doorway; the drive's slope and apron from the lawn by the house; up at Maggie's overhang from the driveway; north along the garage's east wall from beside the apron.

## Open questions

- The colours are picked by eye, not sampled from frames of the show.
- There is no show reference for the step or the porch roof. The roof is a plain gable, its shape a guess.
- Maggie's overhang is drawn from outside as a front and an east side, which runs back over the garage roof as far as her room does; behind that the upper storey has an east wall to the end of the roof. The garage's east wall runs its whole length to the ground, then steps in along the rumpus room. Nothing is built for the back of the house: no one can stand there. The garage's front has a real doorway, into the garage.
- From inside Maggie's room, her window shows the porch's sky-coloured glass, as before.
- From outside, the door frame's lining is white, not the hall's pink.
- The bell is about 1.06 m from the start: a lean or a half step. To have it right at hand, start closer (house.json, "spawn"), but then the door fills the view.
- The menu's "open all doors" should skip `Door.entrance`.
- No trees, no neighbours' houses, no cars. The yard is closed only by the lip of the ground under the house: you stop at the kerb, and at the yard's sides, and can't walk into the street.
- The porch's box for what is drawn (`outdoors.view`) reaches across the street and 1.5 m past each side of the yard. A head leaning out past that, under Maggie's overhang by the garage, is outside every room, and the app draws every room for that moment.
- The front door has no window. On the show it has a small one near the top.
