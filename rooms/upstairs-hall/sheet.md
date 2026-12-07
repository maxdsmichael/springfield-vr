# Room sheet: Upstairs hall

**Status:** draft (the shell is built; nothing is in it yet)

This sheet is a starting point. The size and the openings are what the shell is built with, so the whole house can be walked. Everything else is for whoever takes the room.

## References

None yet. Add an episode name and timestamp for a clean view of the room.

## Size and shell

- **Room:** 5.84 m west to east by 1.4 m south to north. Checked in the size pass (2026-12-07): a real upstairs hall is 1.0 to 1.2 m wide, so 1.4 m is already generous, and its length is fixed by the parents' bedroom at the west end and Bart's room at the east. Kept.
- **Ceiling:** 2.44 m.
- **Walls, floor, skirting:** the house's pink walls and teal carpet from docs/style.md, until this room's own colours are sampled from the show.
- **Openings:**
  - parents door: a doorway in the west wall, 0.24 m along, 0.90 m wide, 2.03 m high (it was 0.25, a centimetre off the bedroom's side of it)
  - lisas door: a doorway in the north wall, 0.96 m along, 0.90 m wide, 2.03 m high
  - barts door: a doorway in the north wall, 3.96 m along, 0.90 m wide, 2.03 m high
  - stairs: a square opening in the south wall, at its west end, 2.40 m wide, 2.30 m high, to the stairwell and its landing
  - bathroom door: a doorway in the south wall, 3.01 m along, 0.90 m wide, 2.03 m high
  - maggies door: a doorway in the south wall, 4.70 m along, 0.90 m wide, 2.03 m high
- **Doors:** every doorway off the hall to a bedroom or a bathroom has a door now, and the room beyond declares it, so it swings into that room and away from the hall (docs/room-spec.md, "Doors"). This room's openings stay plain arches of the same size. The doors are named `upstairs hall door` in each room (`t._holdable("upstairs hall door", "lisas-room")`), and this room's test opens each by its knob on the hall's side (`godot/tests/rooms/upstairs-hall.gd`).

  | Opening here | Into | Hinge, swing | Lock | Declared in |
  |---|---|---|---|---|
  | parents door | Homer and Marge's bedroom | north end, in, 95° | no | `parents-bedroom` |
  | lisas door | Lisa's room | east end, in, 100° | no | `lisas-room` |
  | barts door | Bart's room | west end, in, 100° | no | `barts-room` |
  | bathroom door | the bathroom | west end, in, 100° | yes, inside | `bathroom` |
  | maggies door | Maggie's room | east end, in, 100° | no | `maggies-room` |
  | stairs | the stairwell | no door: the open side of the landing | | |

- **Where it sits in the house:** offset `[4.44, -1.04, 2.74]` (upstairs, 2.74 m up). Runs west to east through the middle of the floor. West to Homer and Marge's bedroom, north to Lisa's and Bart's rooms, south to the bathroom and Maggie's room.

## Layout

The stairs come up at its west end, on the south side, through the [stairwell](../stairwell/sheet.md), which has the landing that looks over them. Framed pictures and a side table along the wall.

## Props

None yet.

| Prop | Real size | Tag | From |
|---|---|---|---|

## Interactive

Nothing yet.

## Easter eggs

None yet.

## Checks

- Ceiling 2.4 to 2.5 m.
- Two camera spots for now: from the south-west corner and from the north-east corner. Add two more once there is furniture.

## Open questions

- None about the shell. The stairwell's sheet has the railing, and the empty strip of the upper floor over the front door.
- The doors swing into the rooms, so the hall stays clear. All six upstairs doors are the same purple with yellow knobs (changed from lavender with mauve knobs after a check: the knobs did not show). On the show the kids' doors may differ. Sample them from a still.

## Shared files

- `tools/test_godot.py`: the house test's frame limit goes from 40,000 to 150,000 and its time limit from 600 s to 1500 s (a new `timeout` argument to `run_godot`, 600 s by default for the other tests). With every merged room's own test it now runs about ten minutes, longer than the old limits. Nothing else changes; the lead should keep the larger numbers when merging other branches.
