# Room sheet: Living room

**Status:** built. Furnished, with the piano, the lamp's pull chain, the photos and poker, the curtains, the switch and the clock working.

## References

- Josh Weinstein's staff floor plan (downstairs): the fireplace on the west wall, the piano in the front-left corner by the bay.
- The show, seasons 3 to 8: the upright piano Lisa plays, the fireplace with family photos on the mantel, pink walls and teal carpet.
- The game's own living room, which supplies the props. The standing lamp is the TV room's lamp, turned round.

## Size and shell

- **Room:** 4.2 m west to east by 5.0 m south to north, about 21 m².
- **Ceiling:** 2.44 m.
- **South wall (street side):** the bay window, 2.2 m wide and 1.5 m tall, sill at 0.6 m, with the game's bay curtains and pelmet. The bay is flat for now (an open question).
- **West wall:** the fireplace in the middle, the side window (1.2 m wide, sill at 0.9 m) at its north end.
- **North wall:** the arch to the TV room, 1.8 m by 2.1 m.
- **East wall:** the arch to the front hall, 1.8 m by 2.1 m. The light switch is just north of it.
- **Offset:** `[0, -5.24]` (ground floor). North to the TV room, east to the front hall.

## Layout

The piano stands against the west wall in the south-west corner, beside the bay, facing east, with its bench in front. The fireplace is in the middle of the west wall, with three family photos and a mantel clock on the mantel and two more photos on top of the piano. The fire tools stand under the side window. The armchair is in the north-west, turned to face the fireplace, with the standing lamp arching over it from the corner. The ceiling lamp is in the middle of the room. There is no sofa: the couch is in the TV room, and one here would block the way from the front hall to the TV room.

## Props

All from the game, cut out of its living room by box, except the mantel clock, the piano's keys and lid, and the lamp's pull chain, which are drawn from sizes.

| Prop | Real size | Tag |
|---|---|---|
| Upright piano | 1.5 m wide, 0.73 m deep, 1.6 m tall (keys at 0.72 m) | opens |
| Piano bench | 0.76 m long, 0.38 m deep, 0.5 m tall | fixed |
| Fireplace with mantel | 1.45 m wide, 1.2 m tall | fixed |
| Mantel clock (tambour) | 0.24 m wide, 0.28 m tall | fixed |
| Five family photos | 0.24 to 0.26 m tall | grabbable |
| Fire tools stand, with a loose poker | 0.75 m tall, poker 0.53 m | fixed / grabbable |
| Armchair | 0.92 m wide, 0.95 m tall | fixed |
| Standing lamp with pull chain | 1.6 m tall | fixed |
| Bay curtains and pelmet | 3.0 m wide, 2.25 m tall | opens |
| Ceiling lamp | 0.45 m across | fixed |
| Light switch | 11.5 cm plate | moves |

## Interactive

- **Piano** (`behaviours/piano.gd`). The game's keys are taken off and 88 real keys drawn in their place: 52 white, 36 black, A0 to C8. A fingertip pushed into a key plays its note and holds the key down until it lifts; resting on a key plays nothing. Each note is pitched from the nearest of three recorded Cs (C2, C4, C6). Something thrown onto the keys plays the one it lands on.
- **Piano lid** (the fallboard). It lifts on a hinge. Let go below upright, it falls shut with a thud and a hum from the strings, louder for a harder fall; lifted past upright, it stays open. With it shut the keys play nothing. Tidying stands it open again.
- **Standing lamp.** Pull the chain under the shade (push it down): the lamp lights. Pull again: it goes out.
- **Bay curtains.** Cloth: a hand pushes them and rests on them, and taken by the hem they draw along the rail and stay.
- **Photos and poker.** All five photos and the poker can be picked up. A photo hit by something thrown tilts or falls. Tidying puts them back.
- **Light switch** by the front hall arch: darkens the room and the ceiling lamp, and lights them again.
- **Mantel clock** (`behaviours/mantel_clock.gd`). Its hands show the real time, and it ticks softly once a second.

"Tidy the room" in the settings puts the photos and poker back, stands the piano lid open, draws the curtains back and switches the lights on.

## Easter eggs

None yet.

## Checks

- Ceiling 2.4–2.5 m. Piano 1.4–1.6 m wide, 0.6–0.8 m deep, 1.4–1.7 m tall. Bench 0.7–0.8 m long, 0.45–0.55 m tall. Fireplace 1.35–1.55 m wide, 1.1–1.3 m tall. Armchair 0.85–1.05 m tall. Standing lamp 1.5–1.7 m. Bay curtains 2.8–3.2 m wide, 2.1–2.4 m tall. Light switch plate 10–13 cm.
- Shots: from the front hall arch to the fireplace, from the bay to the TV room arch, from the north-west corner to the piano, and from the piano to the front hall arch.
- Test: `godot/tests/rooms/living-room.gd` plays keys, drops the lid, pulls the lamp chain, carries a photo and the poker, knocks a photo over, works the switch and reads the clock.

## Open questions

- The piano is 1.6 m tall, with its keys at 0.72 m: the game's proportions. A real upright is about 1.2 m tall. Shrink it?
- The bay window is flat: should it bow out?
- There is no sofa. Should one go along the east wall, south of the front hall arch?

## Sounds

- `piano_c2`: a low piano C, for the bottom keys. Made by tools/sounds/living-room.py.
- `piano_c6`: a high piano C, for the top keys. Made by tools/sounds/living-room.py.
- `piano_lid_shut`: the piano lid falling shut, a wooden knock and the strings humming. Made by tools/sounds/living-room.py.
- `mantel_clock_tick`: the mantel clock's quiet tick. Made by tools/sounds/living-room.py.

The middle keys use the existing `note_piano` (C4).
