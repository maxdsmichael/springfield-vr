# Room sheet: school commons wing

**Status:** the shell is built. Models and furniture follow. Not joined to the town yet. Headset review is pending.

One storey added to the school's east side: somewhere to eat, meet, read, wash and put on a play.

## References

None from the show. This wing is our own design. No episode, picture, floor plan, set or sign was used or copied. Sizes come from how small one-storey schools are built.

## Size and shell

- **Room:** 18.0 m west to east by 11.6 m south to north, inside.
- **Ceiling:** 3.8 m in the commons, with three timber beams. 3.0 m over the corridor, reading room, toilets and kitchen, so the small rooms feel small and the big one opens up.
- **Where it sits:** offset `[-116.88, 2.6, -0.34]` in house coordinates. The west doorway meets a matching opening in the school's east wall.
- **Floor:** the wing's own cream chequer in the corridor and commons. Teal carpet in the reading room. Tiles in the toilets and kitchen.

| Space | West to east | South to north | Area |
|---|---|---|---|
| Corridor | 0–6.60 | 4.40–6.90 | 16.5 m² |
| Reading room | 0–6.60 | 0–4.28 | 28.2 m² |
| Girls' toilets | 0–3.24 | 7.02–11.60 | 14.8 m² |
| Boys' toilets | 3.36–6.60 | 7.02–11.60 | 14.8 m² |
| Commons | 6.72–18 | 0–11.60, less the two below | 90 m² |
| Kitchen | 13.60–18 | 0–4.60 | 20.2 m² |
| Stage, 0.6 m up | 15.20–18 | 4.72–11.60 | 19.3 m² |

| Way through | Where | Clear width |
|---|---|---|
| Garden doors, the first south opening | south wall, from 8.0 | 2.0 m |
| Yard doors | north wall, from 8.0 | 2.0 m |
| To the school | west wall, from 4.65 | 2.0 m |
| Corridor to commons, open | partition at 6.60, from 4.65 | 2.0 m |
| Reading room door | partition at 4.28, from 5.0 | 1.05 m |
| Toilet entries, no door, screened from view | partition at 6.90, from 0.35 and 5.15 | 1.06 m |
| Kitchen door | partition at 13.48, from 3.27 | 1.02 m |
| Servery | partition at 13.48, from 0.8, counter 0.96 m up | 2.0 m |
| Stage steps | from 14.3, climbing east | 1.2 m |

The corridor is 2.5 m wide. Nothing on its walls stands out more than 0.3 m. Two doors stay shut: the classroom's side door, seen from the reading room, and the kitchen's delivery door to the service yard.

## Colours

| Where | Colour |
|---|---|
| Walls | `#EBDDB4` |
| Painted band, tiles and river | `#4F8C94` |
| Stage | `#B9824E` |
| Skirting, as in the front block | `#6D4C33` |
| Reading room | `#E8B23A` |
| Girls | `#E06754` |
| Boys | `#3F6FA8` |
| Kitchen | `#5E9E5A` |

**One idea ties it together:** folded paper boats. A river is painted along the commons' west wall and boats sail on it. Each room has a boat in its own colour over its door, and its door frame matches, so a child who can't read yet can still find the way.

## Layout

The day runs in one direction. Collect a tray by the garden doors, pass the servery, sit down, drop the rubbish by the yard doors and go out to play. The stage closes the far end of the commons and is the first thing you see from the school's hall. The hoop is on the solid west wall, away from the windows. The way between the garden and yard doors, 8 to 10 m along, stays clear.

- **Reading room:** a story corner with a round rug and beanbags under the west window. A table by the east window. The issue desk by the door, so nobody leaves without passing it. Low shelves where small children sit, tall ones on the wall with no window.
- **Toilets:** two stalls for girls, one stall and two urinals for boys. Two basins and one mirror each. A screen stops the view from the corridor.
- **Kitchen:** washing up and the range along the north wall, a preparation counter under the window, the servery counter to the west. The work table stands in the middle with 1 m or more on the sides people use.
- **Stage:** curtains hang 0.9 m back, which leaves a front strip for one person and a microphone.

## Props

| Prop | Real size | Tag | From |
|---|---|---|---|
| lunch table, 2 | 3.0 × 1.5 × 0.7 m with its benches | fixed | models/lunch_table |
| school chair | 0.42 × 0.45 × 0.7 m, seat 0.38 m | grabbable | models/school_chair |
| low shelves | 0.95 m high | fixed | built from sizes |
| tall shelves | 1.5 m high | fixed | built from sizes |
| index drawers | 6 drawers | opens | built from sizes |
| basins | rim 0.75 m | opens | models/vanity_sink |
| range and hood | top 0.92 m | opens | models/school_range |
| servery counter | top 0.96 m | fixed | built from sizes |
| hoop | rim 2.44 m up, 0.45 m across | fixed | models/wall_hoop |
| lectern | 1.12 m | fixed | built from sizes |

## Interactive

Nothing here has a script of its own. Everything uses what the house already has.

- **Doors:** the reading room, kitchen and stall doors swing by the knob or the free edge.
- **Taps, flushes and paper:** `tap`, `toilet`, `urinal` and `paper_roll`. All water goes down their drains. One `mirror` in each toilet room.
- **Range and dishwasher:** `stove` and `dishwasher`. Two tubs by the dishwasher have taps.
- **Stage curtains:** cloth. Take hold and draw them along.
- **Lights:** four lamps, with switches by the school doorway and the garden doors.
- **Carry and throw:** balls, trays, milk, lunch boxes, books, chairs and pans.

## Checks

- Ceiling 3.75–3.85 m, stage 0.58–0.62 m, servery counter 0.94–0.98 m.
- Twelve camera spots in [the spec](spec.json). They stand at 1.6 m and sit at 1.2 m, and cover every space.

## Headset walkthrough

Not done yet. To do:

- Walk the loop: corridor, commons, yard doors, and back through the garden doors.
- Open every door both ways. Check that the body passes each one.
- Turn on every tap, flush every toilet and tear off paper in both rooms.
- Climb the steps, draw both curtains, and look back from the stage.
- Shoot at the hoop from the painted line. Carry a tray with a carton on it from the servery to a table.
- Read the frame time from the garden doors, the stage and the reading room.

## Open questions

- The school's wing has no sound of its own yet. Which recordings should it have?
