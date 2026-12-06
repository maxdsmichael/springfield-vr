# Room sheet: Stairwell and landing

**Status:** draft (the shell is built; nothing is in it yet)

This sheet is a starting point. The size and the openings are what the shell is built with, so the whole house can be walked. Everything else is for whoever takes the room.

## References

None yet. Add an episode name and timestamp for a clean view of the top of the stairs.

## Size and shell

- **Room:** 2.4 m west to east by 2.88 m south to north. It is the part of the upstairs that sits over the front hall's stairs.
- **Ceiling:** 2.44 m.
- **Walls, floor, skirting:** the house's pink walls and teal carpet from docs/style.md, until this room's own colours are sampled from the show.
- **Floor:** the east half is a hole, 1.2 m wide and the whole length of the room, where the flight comes up. The west half is the landing.
- **Openings:**
  - hall opening: a square opening in the north wall, the whole 2.40 m width, 2.30 m high
  - window: a window in the south wall, 0.60 m along, 1.20 m wide, sill at 0.90 m, 1.20 m high
- **Where it sits in the house:** offset `[4.44, -4.16, 2.74]` (upstairs, 2.74 m up). North to the upstairs hall. Over the north part of the front hall; the flight itself is in the front hall's spec.

## Layout

The stairs arrive at the north end of the hole and you step off into the upstairs hall. The landing beside them is a dead end that looks over the stairs. A half wall 0.9 m high runs along the hole, so nobody walks or leans off the landing. A china cabinet at the top of the stairs.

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
- Two camera spots for now: from the landing, and from the top of the stairs looking down.

## Open questions

- On the show the landing has a railing with balusters, not a half wall. It needs to stay solid to the body (a box with `"wall": true`), or leaning over it drops you down the stairwell.
- Skirting runs along the walls over the hole, where there is no floor.
- The top of the stairs does not look like the show yet (headset walkthrough, 2026-12-06): compare it with a still before the banister is built.
