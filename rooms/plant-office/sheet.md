# Room sheet: plant-office

**Status:** draft (spec written, ready for the lead to add to the shared manifest and build)

One whole floor of the power plant's executive office block: the plant manager's office, with a visitor anteroom
between the street door and the office proper. Entirely original clean-room architecture and dressing: no game
geometry, no show captures, no logos, no character likenesses.

## References

- Original design. The look aims at a classic cartoon "intimidating boss office": a long walk from the door,
  a desk far too big, tall glowing windows behind it like stage lights. No pasted images; colours are flat
  cartoon fills in the palette written into the spec (provisional until docs/style.md gains this building's page).

## Size and shell

- **Room:** 12 m west to east by 10 m south to north: one building floor, divided inside by a full-height
  partition into an anteroom (south, 3 m deep) and the manager's office (north, 6.9 m deep).
- **Ceiling:** 4.40 m, for the oversized, imposing scale. Two dark coffer beams cross the office at 4.15 m.
- **Wall thickness:** 0.06 m. Floor is dark hardwood; walls deep sage green; skirting and woodwork dark walnut.
- **Openings:** one, named `street`: a square opening, 2.0 m wide by 2.3 m high, centred in the south wall
  (`from` 5.0), `open: true`, no door leaf. It opens south to the industrial corridor; the approach is kept
  unobstructed. All other outer walls are solid; the exterior renderer adds the outside windows.
- **Where it sits:** offset `[179, -125.88, -0.34]`. The lead owns `house.json`; this room is not added there here.

## Layout

- **Anteroom (y 0 to 3.0):** reception desk (working drawer and cupboard doors) west of the door axis with a
  typist stool behind it and a ledger, a date stamp and a stack of letters on top; a waiting bench with a
  crimson cushion and a side table with a potted plant east of the door; a framed valley print at eye height
  on the east wall; air vent and wall outlet low on the south wall; light switch beside the street opening.
- **Partition (y 3.0, full height):** a 3.2 m gap centred on the door axis, framed by two stone columns.
- **The office (y 3.12 to 10):** a crimson runner leads from the street door between two more stone columns to
  the signature desk: a 3.4 m walnut slab with a green leather top on two drawer pedestals, a high crimson-backed
  chair behind it silhouetted against the middle of three tall faux windows. The windows are dressed panels on
  the north wall (glowing panes, dark frames, crimson drapes and pelmets) that read as stage lighting; the real
  exterior windows are the exterior artist's. Two credenzas with doors and a drawer sit under the outer windows,
  each carrying a little cooling-tower desk model you can pick up. Along the west wall, three tall four-drawer
  records chests. On the east wall, a framed output chart of rising bars; two crimson guest chairs face the desk;
  a gooseneck floor lamp with a push button stands at the desk's east end.

## Props

| Prop | Real size | Tag | From |
|---|---|---|---|
| reception desk | 2.0 × 0.65 × 0.98 m | opens (drawer + 2 doors) | built from sizes (`cupboards`) |
| desk slab + leather top + pedestals | 3.4 × 1.3 × 0.84 m | fixed / opens (4 drawers) | boxes + `cupboards` |
| records chest south/middle/north | 0.6 × 0.75 × 1.32 m each | opens (4 drawers each) | `cupboards` |
| credenza west/east | 1.0 × 0.6 × 0.82 m | opens (2 doors + drawer) | `cupboards` |
| floor lamp | 1.6 m tall | fixed, lamp | models/floor_lamp.glb (CC0) |
| ceiling lamp south/north | 0.55 m domes | fixed, lamp | models/ceiling_dome.glb (CC0) |
| light switch | 0.115 m | moves, light_switch | models/light_switch.glb (CC0) |
| valley print | 0.84 m wide | grabbable, has_place | models/valley_print.glb (CC0) |
| office plant | 0.39 m | grabbable | models/potted_aloe.glb (CC0) |
| inbox letters | 0.22 m | grabbable | models/letters.glb (CC0) |
| coffee mug | 0.095 m, vessel | grabbable | models/mug.glb (CC0) |
| memo folder, visitor ledger, date stamp, tower models, typist stool | hand-sized to 0.46 m | grabbable | boxes |
| columns, faux windows, drapes, output chart, beams, runner | room-scale dressing | fixed / decoration | boxes (batched) |

## Interactive

- **Floor lamp** (`behaviour: lamp`): press the red push button on the switch block at (8.18, 8.02, 1.00) and the
  shade and bulb light. Same assembly as the gym's known-good floor lamp, translated.
- **Light switch** (`behaviour: light_switch`) at (7.30, 0.03, 1.20) beside the street opening: flips the room's
  lights; both ceiling domes follow it.
- **Working drawers and doors** via the shared cupboard parts: reception desk, both desk pedestals (drawers open
  north toward the chair with 7 cm clearance), both credenzas, and twelve records-chest drawers on the west wall.
- **Grabbables** with clear surfaces: memo folder and coffee mug on the desk leather (top 0.84 m), ledger, stamp
  and letters on the reception desk (top 0.98 m), two cooling-tower models on the credenza tops (0.82 m), the
  typist stool, the office plant and the valley print (snaps back to its nail, `has_place`).

## Easter eggs

None yet; propose by issue first.

## Checks

- Ceiling 4.35–4.45 m. Desk leather top 0.82–0.86 m; reception desk 0.96–1.00 m; records chests 1.30–1.34 m;
  credenzas 0.80–0.84 m; waiting table 0.53–0.57 m. Floor lamp 1.5–1.7 m tall; valley print 0.80–0.88 m wide.
- Six cameras: up the runner from the street door; the manager's view back to the door; across the anteroom;
  the reception desk; the records wall; a close-up over the desk top.

## Headset walkthrough

- Enter through the street opening, walk the runner to the desk and back out; the approach stays clear.
- Press the lamp button, flip the light switch, open every drawer and door, carry the mug and folder, throw a
  tower model, hang the valley print back on its nail.
- Not yet run: this room still needs the lead's `house.json` entry, a build, and shots approved.

## Open questions

- Palette is provisional; move it into docs/style.md when this building gets its page.
- The corridor south of the street opening is another contributor's; the opening is declared `open` and must
  meet a 2.0 × 2.3 square opening in that room's north wall.
