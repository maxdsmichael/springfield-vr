# Room sheet: Living room

**Status:** built. Furnished, with the piano, the lamp's pull chain, the photos and poker, the curtains, the switch and the clock working.

## References

- Josh Weinstein's staff floor plan (downstairs): the fireplace on the west wall, the piano in the front-left corner by the bay.
- The show, seasons 3 to 8: the upright piano Lisa plays, the fireplace with family photos on the mantel, pink walls and teal carpet.
- The game's own living room, which supplies the props. The standing lamp is the TV room's lamp, turned round.

## Size and shell

- **Room:** 4.2 m west to east by 5.0 m south to north, about 21 m².
- **Ceiling:** 2.44 m.
- **South wall (street side)** has a 2.2 m wide, 1.5 m tall bay with the game's curtains and pelmet. The sill is 0.6 m up and projects 0.46 m beyond the house. The center pane stays fixed. Pulls on the angled sides open them outward.
- **West wall:** the fireplace in the middle, the side window (1.2 m wide, sill at 0.9 m) at its north end.
- **North wall:** the arch to the TV room, 1.8 m by 2.1 m.
- **East wall:** the arch to the front hall, 1.8 m by 2.1 m. The light switch is just north of it.
- **Offset:** `[0, -5.24]` (ground floor). North to the TV room, east to the front hall.

## Layout

The piano stands against the west wall in the south-west corner, beside the bay, facing east, with its bench in front. Its top is level with the mantel, 1.2 m up. The fireplace is in the middle of the west wall, with three family photos and a mantel clock on the mantel (Marge, the aunts, the clock, Lisa, each a hand's width apart) and two more photos on top of the piano. The fire tools stand under the side window. The armchair is in the north-west, turned to face the fireplace, with the standing lamp arching over it from the corner. The ceiling lamp is in the middle of the room. There is no sofa: the couch is in the TV room, and one here would block the way from the front hall to the TV room.

## Props

| Prop | Real size | Tag | From |
|---|---|---|---|
| Upright piano | 1.5 m wide, 0.62 m deep, 1.2 m tall, keys at 0.72 m | opens | the game's living room, redrawn to a real upright's size: squeezed in depth and its top squashed down (`grow`) |
| Piano keys, 88 | 1.32 m of keyboard, white keys 25.5 mm wide, 16 cm deep | opens | drawn by `behaviours/piano.gd`; the game's keys are taken off |
| Piano lid (fallboard), key cheeks and music ledge | 1.33 m wide | opens | drawn from sizes |
| Sheet music folio | 0.31 m wide, 0.185 m tall | grabbable (paper, `has_place`) | `models/sheet_music.glb` (CC0): raised vector staves and public-domain minuet notation; replaces the game's blurry squashed sheet music |
| Piano bench | 0.76 m long, 0.38 m deep, 0.5 m tall | grabbable (wood, 11 kg) | the game's living room; heavy enough to lag one-handed and lift cleanly with two hands |
| Fireplace with mantel | 1.45 m wide, 1.2 m tall | fixed | the game's living room |
| Mantel clock (tambour) | 0.24 m wide, 0.28 m tall | fixed | drawn from sizes; the game has none |
| Five family photos | 0.24 to 0.26 m tall | grabbable | the game's living room (mantel and piano top) |
| Fire tools stand, with a loose poker & hearth logs | 0.75 m tall, poker 0.53 m | fixed (`fireplace`) / grabbable | the game's living room + split oak logs in the firebox |
| Mantel lighter | 0.22 m long | grabbable (`grill_lighter`) | `models/grill_lighter.glb` (CC0) on the mantel beside the clock |
| Armchair | 0.92 m wide, 0.95 m tall | fixed (`couch`) | the game's living room; pat the seat cushion to sit facing the hearth |
| Standing lamp | 1.6 m tall | fixed | the game's lamp (the TV room's), turned round |
| Lamp pull chain | 2.5 cm ball | moves | drawn from sizes |
| Bay curtains and pelmet | 3.0 m wide, 2.25 m tall | opens | draw aside to reach the brass pulls |
| Ceiling lamp | 0.45 m across | fixed | the game's living room |
| Light switch | 11.5 cm plate | moves | the game's house |

## Interactive

- **Piano** (`behaviours/piano.gd`). The game's keys are taken off and 88 real keys drawn in their place: 52 white, 36 black, A0 to C8, 1.32 m from cheek to cheek, a little bigger than a real piano's 1.22 m so a fingertip finds a key more easily. A fingertip pushed into a key plays its note and holds the key down until it lifts; the note rings while the key is down and dies away when it comes up (no sustain pedal); resting on a key plays nothing. Each note is the nearest of 30 recorded notes (every third key of a real grand piano), pitched a semitone up or down at most, played dry without extra synthetic room reverb (the Salamander samples already carry natural decay, and `SoundWalls` muffles them across rooms). An open cream **sheet music folio** (`models/sheet_music.glb`) stands on the music ledge above the fallboard and can be lifted off and placed back (with an optional local `sheet_music.png` override). With a [local songbook](../../docs/songbooks.md), open it or tap PLAY to move the keys. Play along or follow the words. Without a roll, fold it shut and open it again on its ledge, and the piano plays the family's song from your episodes (`clips/living-room/piano`), the next time the second piece. Shutting it, lifting it off or pressing a key ends the song. The **piano bench** (11 kg) is movable with weight lag or two-handed carrying. Something thrown onto the keys plays the one it lands on. When the roll is idle and both hands are away, the keys rest.
- **Piano lid** (the fallboard). It lifts on a hinge. Let go below upright, it falls shut with a thud and a hum from the strings, louder for a harder fall; lifted past upright, it stays open. With it shut the keys play nothing. Tidying stands it open again.
- **Standing lamp.** Hook a finger over the ball on the chain under the shade and pull it down about 4 cm: the lamp lights. Pull again: it goes out. A finger only resting on the ball does nothing, as with every pull chain in the house.
- **Bay curtains.** Cloth: a hand pushes them and rests on them, and taken by the hem they draw along the rail and stay.
- **Photos, fireplace and armchair.** All five photos, the mantel lighter and the poker can be picked up. Lighting the mantel lighter one-handed and touching the hearth logs ignites a crackling living-room fire (`behaviours/fireplace.gd`) that bathes the room in warm amber light and showers ember sparks when poked with the iron poker. Reaching down and patting the armchair cushion sits you comfortably by the fire (`behaviours/couch.gd`). The armchair is a chair that moves: take it by its arm or its back and drag it, slowly, for it weighs 25 kg. Patting its cushion sits you wherever it stands. Tidying puts everything back and extinguishes the hearth. With [clips from your own episodes](../../docs/audio-and-clips.md), somebody sings before each new fire, a few seconds after it catches, until you put it out.
- **Light switch** by the front hall arch: a fingertip on the plate darkens the room and the ceiling lamp, and lights them again.
- **Mantel clock** (`behaviours/mantel_clock.gd`). Its hands show the real time, and it ticks softly once a second.

"Tidy the room" in the settings puts the photos and poker back, stands the piano lid open, draws the curtains back and switches the lights on.

## Easter eggs

None yet.

## Checks

- Ceiling 2.4–2.5 m. Piano 1.4–1.6 m wide, 0.58–0.66 m deep, 1.1–1.3 m tall (a real upright). Bench 0.7–0.8 m long, 0.45–0.55 m tall. Fireplace 1.35–1.55 m wide, 1.1–1.3 m tall. Armchair 0.85–1.05 m tall. Standing lamp 1.5–1.7 m. Bay curtains 2.8–3.2 m wide, 2.1–2.4 m tall. Light switch plate 10–13 cm.
- Shots: from the front hall arch to the fireplace, from the bay to the TV room arch, from the north-west corner to the piano, and from the piano to the front hall arch.
- Test: `godot/tests/rooms/living-room.gd` plays keys, checks the piano sleeps with no hand near, drops the lid, pulls the lamp chain, carries a photo and the poker, knocks a photo over, touches the switch with a fingertip, reads the clock, pushes and draws both bay curtains, and checks "Tidy the room" puts back the photos, the poker, the lid, the lights and the curtains.

## Open questions

- The lamp's pull chain wants a finger hooked over its ball and pulled down about 4 cm, as every pull chain in the house does. Check in the headset that this is easy to find; if not, a shorter `travel` would do it, for every chain.
- There is no sofa. Should one go along the east wall, south of the front hall arch?

## Sounds

- `piano_a0` to `piano_c8`: the piano's notes, every third key, from a real grand piano (the Salamander Grand Piano, CC BY 3.0). Cut by tools/salamander_notes.py. Each key plays the nearest, a semitone up or down at most.
- `piano_lid_shut`: the piano lid falling shut, a wooden knock and the strings humming. The knock is a Kenney recording, and the strings' hum is the tails of three low notes of the piano's own recording (`godot/sounds/CREDITS.md`).
- `mantel_clock_tick`: the mantel clock's quiet tick. Now a Kenney recording (`godot/sounds/CREDITS.md`).
