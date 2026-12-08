# Room sheet: Maggie's room

**Status:** built (the nursery and everything in it that works: the mobile and its lullaby, the xylophone and its mallet, the blocks, the pacifier; a clean changing pad and a curtained window; the door is the upstairs size pass's)

## References

- Josh Weinstein's staff floor plan for where the room sits: the front of the house, upstairs, beside the kids' bathroom.
- The show, seasons 3 to 8: Maggie's crib with a mobile over it, her building blocks, her pacifier (red, always in her mouth), a toy xylophone in some episodes. The walls are the house's pink until this room's own colours are sampled from clean frames.
- The game's nursery, which supplies the crib, the mobile, the changing table, the xylophone, and the little ring that became the pacifier's handle.
- Real sizes: a full-size crib is about 1.37 × 0.74 m inside, its side rails about 0.9 to 1.0 m up; a changing table is 0.9 to 1.0 m high; a toy xylophone is about 0.4 m long; a pacifier's shield is 4 to 5 cm across; a child's building block is 4 to 6 cm.

## Size and shell

- **Room:** 2.56 m west to east by 3.96 m south to north, 10.1 m². A nursery or small kid's room is about 3 × 3 m. Unchanged from the upstairs size pass.
- **Ceiling:** 2.44 m.
- **Walls, floor, skirting:** the house's pink walls and teal carpet from docs/style.md, until this room's own colours are sampled from the show.
- **Openings:**
  - upstairs hall: a doorway in the north wall, 0.22 m along, 0.90 m wide, 2.03 m high, with a real door (the shared doors part), round-topped like the arch, purple (`hall door`) with brass-yellow knobs (`hall knob`), in a frame of the skirting colour. It hangs from its east end and swings into the room, up to 100°. It makes `upstairs hall door`, `upstairs hall knob`, `upstairs hall knob beyond` (the hall's side) and `upstairs hall frame`. Unchanged; nothing stands in its swing (the room test checks).
  - window: a window in the south wall, 0.50 m along, 1.60 m wide, sill at 0.90 m, 1.20 m high. It has the game's window frame (the TV room's, made to fit), with a rod and pale yellow curtains of real cloth hung either side.
- **Where it sits in the house:** offset `[8.92, -5.24, 2.74]` (upstairs, 2.74 m up). North to the upstairs hall. The front right, over the dining room, reaching 1.2 m past the east end of the hall, over the garage.
- **Over the garage:** the south-east corner, about 1.2 × 1.6 m, has nothing under it today (see Open questions). Nothing in the room depends on it.

## Layout

The crib stands along the east wall in the north-east corner, away from the window and clear of the door, with the mobile hung from the ceiling over its middle. The changing table stands against the west wall by the window, the pacifier on its shelf top beside the cup and the safety pins. The xylophone lies on the floor under the window, its long bar to the east, so someone kneeling at it facing the window has the low notes on the left; its mallet lies in front of it. The blocks are in the middle of the floor: a tower of three and three more loose round it. The door swings in along the north-west corner; nothing stands there.

## Props

| Prop | Real size | Tag | From |
|---|---|---|---|
| crib | 0.74 × 1.37 × 1.05 (rails about 0.95 up, mattress 0.33) | fixed | game, resized |
| mobile: string, bar, fish and duck | 1.0 m from the ceiling, its lowest at 1.44 m | spins | game |
| mobile: cross arm, threads, a sun and a ring | arm 0.36 m | ride on the mobile | built from sizes (`add`, `on`) |
| changing table | 0.5 × 1.3 × 0.9 | fixed | game (two drawers, cup, safety pins) |
| changing pad | 0.47 × 0.8 × 0.13, a soft roll down each long side, its top 0.88 up | fixed (part of the changing table) | built from sizes (`add`): the game's pad is crumpled, with a torn-looking rim, so it is thrown away (`remove`) |
| window frame and curtains | 2.35 × 0.14 × 1.44 | opens (the curtains are cloth) | game, the TV room's, resized, curtains recoloured pale yellow |
| xylophone on wheels | 0.40 × 0.20 × 0.10 | fixed | game |
| xylophone bars | six, 0.18 to 0.20 m long | buttons | game, split |
| xylophone mallet | 0.21 m, a 3 cm red head | grabbable (wood) | built from sizes |
| pacifier | shield 4.6 cm, 7 cm with its ring | grabbable (rubber) | game ring (red), shield and teat built from sizes |
| six blocks | 6 cm cubes, 0.05 kg | grabbable (wood) | built from sizes (`boxes`): the game's blocks are hollow shells of loose faces |

## Interactive

- **Mobile** (shared spin, behaviour `mobile`). Take it by anything hanging from it and turn it, or slap it round, or brush it with a hand: it turns about its string, and spins on when let go, slowing over about ten seconds. As it turns, a lullaby plays on a music box's tines (Brahms' Lullaby, out of copyright), note by note: like a real music box, the tune goes as fast as the mobile turns, slows as it slows and stops where it stops; spun again, it carries on. Six beats of the tune to a turn. It does no work while still.
- **Xylophone** (push buttons, behaviour `xylophone`). Tap a bar with a fingertip: it dips and rings. C, D, E, F, G and A from the long bar to the short one. Strike a bar with the mallet: it rings, louder the harder. A block thrown onto a bar plays it. No work each frame.
- **Mallet** (carried). Pick it up by its handle; it is light, and stops at the floor and the toy.
- **Blocks** (carried). Light wooden cubes. Set one on top of another and it stays; build the tower up. A hand passes through loose things (decision I6), so the tower is knocked down with another block in the hand, or one thrown at it: it tumbles.
- **Pacifier** (carried, behaviour `squeaky`). Take it: it squeaks, as a squeezed rubber toy does (taking hold is the squeeze: behaviours never read the trigger). Throw or drop it: it bounces, and squeaks as it lands, softer for a gentle drop. `squeaky` plays `<prop name>_squeak`, so another room's rubber duck can use it with a `rubber_duck_squeak` of its own.
- **Door** (shared doors part, from the upstairs size pass): opens by its knobs, latches shut.
- **Tidy the room:** the mobile stops where it was built and its tune starts again from the top, the blocks build their tower again, the pacifier goes back on the changing table and the mallet beside the xylophone, and the door shuts.

## Easter eggs

None.

## Checks

- Crib 0.70 to 0.80 m wide, 1.30 to 1.45 m long, its top 0.95 to 1.10 m up. Mobile 0.9 to 1.1 m long. Changing table 1.1 to 1.4 m long, its top 0.85 to 0.95 m up. Window frame and curtains 2.2 to 2.5 m wide and 1.3 to 1.6 m high, its top 2.15 to 2.3 m up. Xylophone 0.35 to 0.45 m long. Pacifier 3.5 to 6 cm across. Mallet 0.18 to 0.24 m. A block's top 6 cm up.
- Four cameras: from the south-west corner to the door and the crib; from beside the crib to the window, the blocks and the changing table; from the doorway to the crib and the mobile; from the crib down to the xylophone under the window.
- The room test, `godot/tests/rooms/maggies-room.gd`, turns the mobile by the sun on its arm and listens to the tune, sets it spinning and stopping, brushes it round with a hand; plays each xylophone bar with a fingertip, strikes a bar with the mallet in a hand, throws a block down onto one from a hand; builds the tower a block higher and knocks it down with another; squeezes and drops the pacifier; checks nothing stands in the door's swing; then tidies the room and checks it is all back: every block, the pacifier and the mallet where the room put them, and the tower three blocks high.

## Open questions

- The garage below starts 1.6 m back from the front of the house, so this room's south-east corner overhangs the driveway. On Weinstein's plan the garage comes forward to the front (or past it). Bring the garage forward (its offset y to -5.24 and its depth to 7.44 m, its house door then 5.64 m along its west wall), or keep the overhang as a cantilever?
- The changing table's two drawers are the game's painted fronts and don't open. Making them slide (a `cupboards` changing table with `drawers`, or splitting the game's fronts) is beyond the approved bullets.
- The room is plain: the game also has three toy shelves, framed pictures, a pull-along phone, a nappy pail and its own wall pictures. Max to say which, if any, to add. The show's nursery colours (sampled from clean frames) would replace the house pink.
- The game's blocks have letters on them, but are hollow shells of loose faces, so the blocks are plain coloured cubes drawn from sizes. Letters drawn on them would be a texture job.
- A light switch and a ceiling light: not in the approved list, so not built. The room is lit with the house.

## Sounds

All made by `tools/sounds/maggies-room.py`. The mobile's tune plays the shared `note_music_box`, pitched.

| Sound | What it is |
|---|---|
| `xylophone_c5` | a toy xylophone bar, C5: a hard little knock and a short bright ring. The other bars play it pitched up |
| `pacifier_squeak` | a squeezed rubber toy: a reedy squeak that slides up and sighs back down |
