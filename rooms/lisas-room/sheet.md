# Room sheet: Lisa's room

**Status:** built (the room, its furniture and everything in it that works: the door, the books that come out of the bookcase, the globe, the chest's drawers, the bedside lamp and the saxophone that plays at your mouth)

## References

- The original plan called for a bed, a desk, a bookshelf with removable books and a saxophone.
- Josh Weinstein's staff floor plan: the back row upstairs is three rooms of about the same width, their bathroom, Lisa's room and Bart's room.
- The show, seasons 3 to 8: Lisa's bed against the wall under her pictures, a bookcase full of books, her saxophone and its case, a music stand, a desk; her jazz pictures (Bleeding Gums Murphy) on the wall.
- The game's own Lisa's room, which supplies almost everything: the bed, the bedside table and lamp, the bookcase with its books and globe, the saxophone case, the music stand, the vanity (her desk here) and its bench, the window with its curtains, the rug and her three pictures. It has no saxophone, only the case.
- Real sizes: a twin bed is about 1.0 × 2.0 m; a bedside table 0.5–0.6 m high; a child's desk 0.58–0.65 m high with a seat about 0.38 m; a bookcase about 0.3–0.4 m deep; an alto saxophone about 0.65–0.7 m long, its bell about 0.13 m across; a music stand's desk about 1.1–1.2 m up.

## Size and shell

- **Room:** 3.3 m west to east by 4.0 m south to north (kept from the size pass, 2026-12-07): a good size for a child's room (3 × 3.5 m or more).
- **Ceiling:** 2.44 m.
- **Walls, floor, skirting:** the house's pink walls and teal carpet (docs/style.md). The furniture keeps the game's own colours; the chest of drawers is painted from the room's `colours` (lilac with purple drawers and yellow pulls, like the door).
- **Openings:**
  - upstairs hall: a doorway in the south wall, 1.96 m along, 0.90 m wide, 2.03 m high, with a real door (the shared doors part), round-topped like the arch, purple with brass-yellow knobs. It hangs from its east end and swings into the room, up to 100°, along the east wall: nothing stands in its sweep (the bed starts 1.9 m from the south wall, the jazz picture hangs above it).
  - window: in the north wall, 0.40 m along, 1.20 m wide, sill at 0.90 m, 1.20 m high. It sits west of the middle so its curtains end before the bedside table and the bed's headboard (they stood in front of the window's corner when it was 1.6 m wide).
- **Where it sits in the house:** offset `[3.44, 0.6, 2.74]` (upstairs, 2.74 m up). South to the upstairs hall. The back middle, over the kitchen and the TV room.

## Layout

The bed is in the north-east corner, its head against the window wall and its side against the east wall, with her pony picture over it. The bedside table and its lamp stand between the bed and the window, clear of the curtains; the chest of drawers is centred under the window, lower than the sill. The west wall is her music corner: the bookcase at its south end, the saxophone case leaning beside it, and the saxophone in its stand next to the music stand, which faces into the room so you play facing the bookcase. Her desk and its bench are at the north end of the west wall. The Jazz Fest poster is on the south wall, west of the door, and the Bleeding Gums Murphy picture on the east wall, between the door and the bed. The rug lies in the middle, between the music corner and the bed: its west edge is clear of the saxophone stand's foot and the desk bench.

## Props

| Prop | Real size | Tag | From |
|---|---|---|---|
| bed | 1.05 × 2.05, headboard posts 1.09 high | fixed | game |
| bedside table | 0.42 × 0.45 × 0.56 | fixed | game, drawn taller to a real height |
| bedside lamp | 0.27 across, 0.42 high, on the table; a pull chain under its shade | lamp | game shade and base, chain built from sizes (`add`) |
| chest of drawers | 0.86 × 0.46 × 0.80, three drawers | drawers | built from sizes (`cupboards`) |
| bookcase | 1.08 × 0.38 × 1.55, five shelves | opens | game |
| eight books on its top shelf | 0.14–0.21 high | slide | game, split from the bookcase |
| seven books on its bottom shelf | about 0.13 high | grabbable (paper) | game, split from the bookcase |
| globe on its top shelf | 0.16 across | spins | game, split from the bookcase |
| saxophone case | 0.31 × 0.32 × 0.64, leaning by the bookcase | grabbable (plastic, 2.6 kg) | game |
| saxophone | 0.71 long, bell 0.16 across | grabbable (metal, 1.5 kg) | CC0 curved `.glb` model (`models/saxophone.glb`): the game has none |
| saxophone stand | 0.26 × 0.26 foot, a cup and a post | fixed | built from sizes (`boxes`) |
| music stand | desk 1.15 m up | grabbable (metal, 2.2 kg) | game |
| desk | 1.1 × 0.58, top 0.64 m up (a child's desk) | fixed | game (the vanity table, without its mirror) |
| desk bench | 0.45 × 0.45, seat 0.40 m up | grabbable (wood, 5.5 kg) | game (the vanity's bench) |
| window frame and curtains | 1.66 × 1.48 over the 1.2 × 1.2 m window, pelmet above the 2.10 m lintel | fixed | game |
| rug | 1.25 × 1.9, a dusty rose | fixed, walked over | game, repainted |
| pony picture, Bleeding Gums Murphy picture, Jazz Fest poster | 0.55, 0.42 and 0.6 wide | fixed | game |
| light switch | 0.115 high, on the south wall west of the door | moves (`light_switch`) | game |

The game's furniture comes in its own proportions; each piece is fitted to a real size. The bedside table is stretched upward (the game's is a low box with a very tall lamp), and the lamp is a prop of its own so it sits at a real size on top. The vanity loses its tall mirror, which would have stood across the window. The saxophone comes from `models/saxophone.glb` (CC0, built by `tools/blender/make_hero_models.py`), a smooth alto saxophone laid out from real ones: a conical brass body and bow, a flared bell with a rolled rim and a dark interior, a curved neck, an ebonite mouthpiece with its reed and ligature, and full keywork with rods, a wire guard and mother-of-pearl touches. The game piece it starts from (the empty shelf by the game's vanity) is thrown away.

## Interactive

- **Door** (shared doors part). Take a knob and swing it in; it opens to 100° along the east wall and latches shut with a click.
- **Books on the top shelf** (shared slides, behaviour `bookcase`). Take a book by its spine and pull: it comes out of the shelf toward you, up to 15 cm, with a soft papery scrape for as long as it slides, as when you pull one to read its title. Push it back nearly home and it closes itself with a soft knock.
- **Books on the bottom shelf** (loose parts, behaviour `bookcase`). Take one and draw it out (the same scrape): it comes right out, and you can carry it, drop it or throw it (paper, so it lands softly). Let it go within a few centimetres of its gap and it goes back in with a soft knock.
- **Globe** (shared spin). Take it by its side and turn it: it turns with your hand, ticking softly, and spun hard it runs on and slows to a stop. With [clips from your own episodes](../../docs/audio-and-clips.md), turn it at least half way round and let it come to rest: you hear about the other half of the world. Touch it to stop that.
- **Chest of drawers** (cupboard drawers, shared slides). Each drawer pulls out three quarters of its depth and closes itself when pushed nearly shut.
- **Bedside lamp** (behaviour `lamp`). Hook a finger over the little brass ball under the shade and pull down: it clicks and the shade glows. Pull again and it goes out. It does not light the room (it is not a ceiling lamp).
- **Light switch** (behaviour `light_switch`). On the south wall beside the door; flick it with a fingertip to switch the room's light off and on.
- **Saxophone** (a grabbable prop, behaviour `saxophone`). Lift it out of its stand and raise it to your mouth, mouthpiece first (within about 13 cm of your mouth). Pull the trigger and it plays a note from its bell, with a small buzz in the hand. Keep the trigger pulled and it goes on through a short blues line, a note every half second; let go of the trigger, or take it away from your mouth, and the note dies away. Each new pull plays the next note of the line, so you can play it in your own time. Holding it by the trigger alone, it plays as soon as it is at your mouth. Away from the mouth the trigger does nothing. With her solos from the show's opening cut from your own episodes (`clips.json`, docs/audio-and-clips.md), each pull plays the next solo instead, faded in and out, never two at once. The behaviour never reads the controller: it asks the Grabber (`HandGrabber.pulling_trigger`, docs/interactions.md). It does no work while nobody holds it.
- **Tidy the room:** the door shuts, the books slide home and the loose ones go back in their gaps, the globe stops where it started, the drawers shut, the lamp goes out and the saxophone goes back in its stand.

## Easter eggs

None.

## Checks

- Bed 0.95 to 1.15 m wide and 1.95 to 2.15 m long, its top (the headboard posts) 0.9 to 1.2 m. Bookcase 1.45 to 1.65 m tall. Saxophone 0.65 to 0.78 m long. Bedside table 0.52 to 0.62 m, its lamp's top 0.9 to 1.05 m. Chest 0.78 to 0.82 m. Desk (with the things on it) 0.72 to 0.80 m. Bench 0.37 to 0.43 m. Music stand 1.05 to 1.25 m.
- Four cameras: from the doorway across to the music corner and the window; from the north-east corner back to the door; close on the bookcase and the saxophone; from the south-west corner to the bed.
- The room test, `godot/tests/rooms/lisas-room.gd`, swings the door to its stop, pulls a top-shelf book out and pushes it home, takes a bottom-shelf book out and puts it back in its gap, turns the globe, pulls a drawer of the chest, switches the lamp on and off by its chain, and carries the saxophone to the mouth: silent away from the mouth or without the trigger, a note when the trigger is pulled at the mouth, more notes while it stays pulled, silence when it is let go, a note again on a new pull, silence when taken from the mouth; then, with two of the app's own sounds standing in for solos, each pull plays the next solo, faded, and without them the blues line comes back. It listens for the scrape, the knock, the globe's ticks and the notes, then tidies the room and checks everything is back.

## Open questions

- The game's rug is a hot pink that was the brightest thing in the room, so it is repainted a dusty rose (`#C9779F`, docs/style.md).
- The room's colours are the house's pink and teal. Compare the room with a reference still before changing the palette.
- The curtains are the game's tied-back drapes, fixed. They could be cloth like the kitchen's, but tied back they would lose their shape.
- A wall light switch sits beside the door on the south wall (`behaviours/light_switch.gd`) and dims/lights the room.
- The game's vanity drawers are drawn on, not real drawers. A desk drawer that slides would need a new box behind each front.
- The dresser from the blockout became the chest of drawers under the window; the blockout's "vanity under the window" became the desk on the west wall, since its mirror would stand across the window.

## Sounds

New sounds. `sax_note` is a recording of an alto saxophone and `lisa_book_slide` one of a book on wood; the other two are Kenney recordings (`godot/sounds/CREDITS.md`):

| Sound | What it is |
|---|---|
| `sax_note` | the saxophone's note, an alto sax's C4; the behaviour plays its blues line from it |
| `lisa_book_slide` | a book sliding along a shelf, out or in: a soft papery scrape as a loop, heard only while the book moves and softer when it moves slowly |
| `lisa_book_shelve` | a book of either shelf back in its place: a short scrape and a soft knock |
| `lisa_globe_tick` | the globe's axle ticking as it turns, softer than the shared ratchet |

Shared sounds used: the doors part's latch and creak, the drawers' `slide_knock` and `slide_shut` (the chest; a top-shelf book pulled as far as it goes gives the knock too), `lamp_click`, and `land_soft` and `land_metal` for a dropped book or saxophone.
