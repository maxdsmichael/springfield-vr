# Room sheet: Homer and Marge's bedroom

**Status:** built (the furniture, the bedside lamps, the alarm clock, the bedside phone, the dresser's and the vanity's drawers, the closet's sliding doors and the curtains all work)

Approved as bullets by Max on 2026-12-06: a bed, bedside tables with lamps that switch on, an alarm clock with a button, a dresser with drawers that slide out, closet doors, Marge's vanity, cloth curtains.

## References

- Josh Weinstein's staff floor plan (upstairs) for where the room sits: the front of the house, at the west end, beside their bathroom.
- The show, seasons 3 to 8: the bed with its headboard against the wall between two bedside tables with lamps, Homer's alarm clock on his side, Marge's vanity with its round mirror.
- The game's own bedroom, which supplies the bed, the bedside tables and lamps, the vanity's mirror and stool, the things on the vanity, the hairbrush and the pelmets over the windows.

## Size and shell

- **Room:** 4.2 m west to east by 5.6 m south to north, 23.5 m². A master bedroom is about 4 x 4.5 m or more, so this is right; it sits over the living room (same west, south and east walls) and runs on over the TV room's south end. Kept from the size pass (2026-12-07).
- **Ceiling:** 2.44 m.
- **Walls, floor, skirting:** the house's pink walls and teal carpet from docs/style.md. The furniture keeps the game's own colours: blue carcasses (`cabinet` #4F6AA8, `kick` #3B4F80), orange drawer fronts (`door` #D9782A) and navy knobs (`knob` #2C3A63), sampled from the game's dresser and vanity.
- **Openings** (unchanged from the size pass):
  - upstairs hall: a doorway in the east wall, 4.44 m along, 0.90 m wide, 2.03 m high, with a real door (the shared doors part), round-topped like the arch, purple (`hall door`) with brass-yellow knobs (`hall knob`), in a frame of the skirting colour. It hangs from its north end and swings into the room, up to 95° (100° would bring its knob to the north wall). It makes `upstairs hall door`, `upstairs hall knob`, `upstairs hall knob beyond` (the hall's side) and `upstairs hall frame`. Wide open it lies along the north wall, east of the vanity.
  - bathroom door: a doorway in the north wall, 1.00 m along, 0.90 m wide, 2.03 m high. Its door is declared by their bathroom and swings into it, so this side keeps a plain arch.
  - window: a window in the south wall (the front of the house), 1.30 m along, 1.60 m wide, sill at 0.90 m, 1.20 m high.
  - side window: a west window 0.40 m along, 1.20 m wide and 1.20 m high, with its sill at 0.90 m. The opening and its curtains sit south of the chimney.
- **Where it sits in the house:** offset `[0, -5.24, 2.74]` (upstairs, 2.74 m up). East to the upstairs hall, north to their bathroom. The west end of the floor, at the front, over the living room.

## Layout

The bed's head is against the east wall (the hall wall), between the two bedside tables, so neither window is behind it and the curtains hang free. Homer's table is the north one, nearer the door, with the alarm clock; Marge's is the south one, with the phone in the corner by the bed and the wall, and her lamp pushed to the table's south edge. The double dresser stands under the front window, low enough (0.81 m) to clear the sill. Marge's vanity is on the north wall between the bathroom doorway and the hall door, which swings open past its east end with 10 cm to spare. The closet fills the north-west corner: 0.62 m deep, its doorway 2.15 m wide along the west wall, north of the side window. The floor between the bed's foot and the closet is clear, so you walk in from the hall, past the vanity, to the bathroom or round the bed.

## Props

| Prop | Real size | Tag | From |
|---|---|---|---|
| bed | 1.65 × 2.15 m over its frame (a queen mattress), mattress top 0.56 m, posts 1.12 m | fixed | game, made a real size |
| bedside table north (Homer's), with its lamp | table 0.45 × 0.55 × 0.59, lamp 0.62 tall | opens (the lamp) | game |
| bedside table south (Marge's) | 0.45 × 0.55 × 0.59 | fixed | game |
| bedside lamp south | 0.38 across, 0.62 tall, at the table's south edge | opens | game (its dresser lamp) |
| bedside phone | 0.23 × 0.18 × 0.14 with its handset, on Marge's table, in the corner by the bed and the wall | opens | the clean-room pink desk phone (`models/toy_phone.glb`, CC0); the game's bedroom has none |
| alarm clock | 0.14 × 0.08 × 0.09, on Homer's table | opens | built from sizes; the game has none |
| dresser | two chests of three drawers side by side, 1.54 × 0.52 × 0.81 | opens | built from sizes, in the game dresser's colours |
| socks, undershirt (in the dresser's top drawers) | 0.10 × 0.07 × 0.05, 0.27 × 0.24 × 0.04 | grabbable | built from sizes |
| revolver (in the west dresser's second drawer, under the socks) | 0.21 long, lying on its side | grabbable | a model drawn from sizes (`models/revolver.glb`); placed by hand ([docs/placing-by-hand.md](../../docs/placing-by-hand.md)) |
| hairbrush (on the dresser) | 0.22 long | grabbable | game |
| vanity | 1.19 × 0.47, top at 0.75 m; two pedestals of three drawers and a shallow middle drawer over the knee space | opens | built from sizes, in the game vanity's colours |
| vanity mirror | 0.70 across | fixed | game |
| vanity stool | seat 0.46 m | grabbable | game |
| perfume, tissue box, lipstick (on the vanity), comb (in its middle drawer) | 0.12, 0.12, 0.078 tall | grabbable | game; the lipstick (a dark case, a gold sleeve and a loose cap) and the comb built from sizes |
| closet | 2.15 m wide doorway, 0.62 m deep, two sliding doors 1.1 × 2.03 | opens | walls built from sizes; its casing is the game's picture frame from over the bed, stretched |
| clothes in the closet: three green dresses, three white shirts, a rail and a shelf | | fixed | built from sizes |
| front curtains, side curtains, each under a pelmet | panels 0.50 and 0.40 wide, rod to just below the sill | opens (cloth) | the game's pelmets; the curtains drawn from sizes |

The game's bedroom is about one and a half times real size, and its furniture is fat for its height. The bed, tables and lamps are fitted to real sizes on each axis. The game dresser's and vanity's drawers are only drawn on, so both are drawn from sizes in the game's colours, where every drawer is a real one. Things on a top sit on it, not in it.

## Interactive

- **Bedside lamps** (behaviour `lamp`): a little brass ball hangs on a chain under each shade, on the side toward the pillows, about 0.78 m up. Hook a finger over it and pull down: it clicks, and the shade and bulb glow. Pull again and it goes out. Something thrown at the chain works it too.
- **Alarm clock** (behaviour `alarm_clock`, `godot/behaviours/alarm_clock.gd`): red figures on its dark face show the real time, as "7:05", facing the pillows. Push the cream bar on top: it clicks and the alarm goes off, beep-beep-beep-beep, the figures flashing. Push it again while it rings and it snoozes: it goes quiet, the face says "ZZZ" for a moment, and a minute later it rings again. Left alone it gives up after 20 seconds. Something thrown at the bar pushes it. "Tidy the room" quiets it and forgets the snooze.
- **Bedside phone** (behaviour `phone`, the same as the TV room's and the kitchen's): a pink desk phone on Marge's table, its keys facing the pillows. Lift the handset: it picks up, and it plays the dial tone, as there are no clips for this room. Its curly cord stretches after it. Press a key: its tone, then the dial tone again. Put the handset back on its cradle and it hangs up. Let it go anywhere on or in the phone and it drops back into its cradle and hangs up too. The lamp stands at the table's south edge and the phone in the corner by the bed and the wall, so the handset comes straight up to your ear, whether you sit on the bed's edge beside the table or stand beside it, and the lamp's shade and chain stay well clear. Taken by the end nearer you as you sit, its far end swings toward the lamp on the way up, and still passes 3 cm clear of the shade. Show clips can be added in `rooms/parents-bedroom/clips.json`, under `phone` ([room-spec.md](../../docs/room-spec.md), "Show clips"); they play from `clips/parents-bedroom/phone`. "Tidy the room" hangs it up.
- **Dresser and vanity drawers** (cupboards with `drawers`, the shared slide part): take a drawer by its front and pull; it comes out three quarters of its depth and stays, and pushed nearly shut it closes itself with a bump. Homer's socks and undershirt lie in the dresser's top drawers and Marge's comb in the vanity's middle drawer; they ride out with the drawer and can be taken out. So does the revolver, in the west dresser's second drawer.
- **Closet** (two `slide` parts): each door slides along the closet's front, past the other, up to 1 m: the south one north, the north one south. A hand takes it anywhere. Behind them the dresses and shirts hang on the rail. The casing round the doorway keeps the walking body out of the closet.
- **Curtains** (cloth `curtain`): two at each window, hanging from under a pelmet to just below the sill and above the dresser. Push them, or take a hem and draw them aside: they gather on their rail and stay. "Tidy the room" hangs them straight.
- **Things to pick up:** the vanity stool, the perfume (glass: it breaks if thrown down hard), the tissue box, the lipstick, the comb, the hairbrush, the socks and the undershirt. "Tidy the room" puts them all back, whole.
- **Hall door:** the shared door, unchanged from the size pass. Its swing is kept clear: the vanity ends 10 cm short of it wide open, and the north bedside table is out of its reach.

## Easter eggs

- **Homer's revolver** (`behaviours/revolver.gd`, asked for by Max on 2026-12-07): in the west dresser's second drawer, under his socks. Grabbing it seats the pistol grip upright in your palm; tapping the holding hand's top thumb button spins and reloads the 6-shot cylinder with metallic ratchet clicks, and pulling the trigger fires a pop shot (`revolver_shot` + 3D cel muzzle star + 25 m physics ray). Shooting the TV downstairs switches it ON or steps to the next channel, just like Homer!
- **Marge's 3D vanity mirror, ruby lipstick, tissue box & perfume atomizer** (`behaviours/mirror.gd`, `lipstick.gd`, `tissue_box.gd`, `spray_bottle.gd`): the round vanity mirror renders a zero-lag 3D planar stereo reflection of your yellow VR hands, head silhouette and held props; Marge's `lipstick` has a cap the other hand pulls off (it goes back on when let go near its place). Cap off, pull the trigger while holding it: the case twists (`knob_click`) and the red stick winds up out of the gold sleeve; again, it winds down, and putting the cap back on winds it down too. Its tip drawn across the mirror's glass draws red strokes on the mirror; drawn along the vanity top, a wall or anything else that stays put, it leaves a red line there (`lib/smears.gd`). Pinching the `tissue box` top slot pulls out a fluttering `Loose tissue` that wipes lipstick or puddles clean; a palm rubbed over a mark wipes it too. Pull the trigger (or press the thumb button) while holding Marge's glass `perfume` and it sprays a fine mist out of the end of its thin nozzle tube, away from its squeeze bulb, for as long as you hold it (`spray_mist`); in a tracked hand it stands with that tube pointing forward.

## Checks

- Bed 2.0 to 2.3 m long, 1.5 to 1.8 m wide, 1.0 to 1.3 m to the top of its posts. Bedside tables with Homer's lamp 1.1 to 1.35 m, Marge's table 0.55 to 0.65 m, her lamp 0.55 to 0.7 m. The bedside phone 0.18 to 0.26 m wide, 0.15 to 0.22 m deep, 0.11 to 0.16 m tall with its handset. Dresser top 0.78 to 0.86 m, vanity top 0.72 to 0.78 m, stool 0.40 to 0.50 m, mirror 0.6 to 0.8 m, hairbrush 0.18 to 0.28 m long. Ceiling 2.4 to 2.5 m.
- Four camera spots: from the dresser looking north-east over the bed to the vanity and the hall door; from by the hall door looking south-west to the dresser, the windows and the closet; from by the closet looking east at the bed between its tables; from the bed's foot looking north-west at the closet and the vanity.
- The room's test (`godot/tests/rooms/parents-bedroom.gd`) pulls both lamp chains, sets the alarm off, snoozes it and lets the snooze run out, checks the bedside phone's keys lie on its sloping face, lifts its handset to your ear sitting on the bed's edge (taken by its middle and by its near end), standing beside the table and standing by the lamp (in the hand all the way, touching nothing, 3 cm or more from the lamp's shade and chain), dials a key and hangs up, lets it go inside the phone (it drops back into its cradle), pulls drawers of the dresser and the vanity (and what lies in them rides out), slides both closet doors, takes and draws a curtain, takes the lipstick's cap off, winds the stick up (not with the cap on), draws on the vanity mirror and along the vanity top, puts the cap back on, and wipes both with a tissue; checks the perfume's mist leaves the end of its nozzle tube; picks up the stool and the small things, throws the perfume, swings the hall door wide past the vanity, and tidies.

## Open questions

- The game's bedroom also has a purple armchair, framed pictures of the children over the bed and a waste bin by the vanity. The bullets don't name them, so they aren't built. The south-west corner, by the dresser and the side window, has room for the armchair.
- No ceiling light or light switch: the bullets name none, and the bedside lamps glow without lighting the room (as every lamp does).
- The closet doors are the upstairs doors' purple, so they read as doors rather than furniture. The show's closet, if it is ever seen clearly, may say otherwise.

## Sounds

| Name | What it is | Made by |
|---|---|---|
| `alarm_clock_buzz` | the alarm's beeper: four short beeps and a pause, one second, looped while it rings | tools/sounds/parents-bedroom.py |
| `alarm_clock_click` | the snooze bar's plastic click | Kenney recording (godot/sounds/CREDITS.md) |

The lamps use the shared `lamp_click`, the drawers and closet doors the shared `slide_knock` and `slide_shut`, and the perfume the shared `break_glass`. The phone uses the phone's own sounds, as every phone does: the dial tone, its key tones and the cradle's clunk.
