# Sounds that still need a real recording

Most of the house's sounds are now real recordings from Kenney's free packs ([godot/sounds/CREDITS.md](../godot/sounds/CREDITS.md)). These are still made from scratch, because Kenney has nothing like them. Each needs a recording that is **CC0** (best) or **CC BY** (then the maker is credited in [CREDITS.md](../CREDITS.md)). Nothing from the show or the game.

[freesound.org](https://freesound.org) has most of these. Sign in, search for the words given, and in the filters on the left tick **Creative Commons 0** under "License". Prefer a clean, close, dry recording (no music, no talking, no echoey room) that is longer than needed: we cut it.

When one is found, it goes in as `godot/sounds/<name>.ogg` (or, for the two that loop as a `.wav`, as a `.wav`), mono, trimmed to the length given, with its maker, link and licence in `godot/sounds/CREDITS.md` and its row moved in `godot/sounds/README.md`. Mark it `replaced(...)` in the script that made it, so the script can't write over it.

| Sound | What it should sound like | Length | Search for |
|---|---|---|---|
| `toilet_flush` | A toilet flushing: the handle's click, the rush of water, then the swirl dying away | 2.5 to 3 s | `toilet flush` |
| `toilet_refill` | The tank refilling after a flush: a steady hiss of water rising in pitch, ending with the valve shutting | 3 to 4 s | `toilet tank refill` or `cistern filling` |
| `drain_gurgle` | Bath water going down the plughole: gurgling and glugging | about 2.5 s | `bath drain gurgle` |
| `duck_plop` | A small toy dropped into a bath: a light plop and splash | 0.2 to 0.4 s | `small object water plop` |
| `washer_run` | A top-loading washer agitating: a motor hum with the water sloshing back and forth. It plays for about 6 s and stops when the lid opens | about 6 s | `washing machine agitate top loader` |
| `dryer_run` | A tumble dryer running: a motor hum with clothes thudding softly round the drum | about 6 s | `clothes dryer tumbling` |
| `garage_door_hum` | A garage door opener running: a motor droning with the chain rattling along its rail. It loops, so a steady middle part, and it must stay a `.wav` | about 1 to 2 s that loops cleanly | `garage door opener motor` |
| `skateboard_roll` | Urethane skateboard wheels rolling on a floor: a steady rumble with small clicks at the seams. It is played over and over while the board rolls | about 1 s | `skateboard rolling` |
| `pacifier_squeak` | A small rubber toy squeezed: a short squeak | 0.2 to 0.3 s | `squeaky toy squeeze` |
| `duck_squeak` (and its takes), `duck_release` | A rubber duck squeezed: a squeak going up, then back down as it is let go; then a softer one as its air comes back in. One recording could serve this and `pacifier_squeak`. Now a careful made one (tools/sounds/parents-bathroom.py). Without signing in: OpenGameArt's "Squeak toy sounds" (CC0) and "Skweaks" (CC BY 3.0, rubber squeaks); with a Freesound login, several CC0 rubber duck recordings | about 0.3 s | `rubber duck squeak` |
| `paper_tear` | A sheet of toilet paper torn off along its perforation: a short, soft rip | about 0.3 s | `toilet paper tear` |
| `sax_note` | One sustained alto saxophone note at C4 (middle C), clean, with no backing. The game plays it higher and lower for Lisa's blues line, so one clear note at that pitch is what matters | 1.5 to 2 s | `alto saxophone single note` |
| `doorbell_ding`, `doorbell_dong` | A two-tone door chime: a small hammer striking a high metal bar ("ding", as the button goes in), then a lower one ("dong", as it comes out). Best both from one recording, cut in two | each about 2 s of ring | `doorbell ding dong chime` |

## Could be better

These have a sound, but not the right one yet. The same rules apply to a replacement; a sound cut from Kenney's packs now is
made by `tools/kenney_sounds.py`, so to swap one, save the recording as `godot/sounds/<name>.ogg`, take its recipe out of
that script, delete its `.wav`, and move its row in `godot/sounds/CREDITS.md` to "Other recordings".

| Sound | What it is now | What it should sound like | Search for |
|---|---|---|---|
| `piano_lid_shut` | A real wooden knock, with the strings humming after it still made from scratch (plain sine waves) | A piano's lid or fallboard slammed: a heavy wooden thud, then the strings ringing softly | `piano lid slam` or `piano fallboard close` |
| `lisa_book_slide` | RPG Audio's `cloth4`: a cloth rub, the nearest Kenney has | A hardback book drawn out along a wooden shelf: a short, soft papery scrape | `book slide shelf` |
| `shower_curtain_rings` | Mostly RPG Audio's `drawKnife3`: a knife drawn from a sheath, with a buckle's chink. Played about three times a second while the curtain moves | Metal curtain rings sliding along a rod: a light scrape with small chinks, under 0.4 s | `shower curtain rings` or `curtain rod rings slide` |
| `knob_click`, `knob_chunk`, `lamp_click`, `mirror_cabinet_open`, `alarm_clock_click` | Interface Sounds' `switch_` clicks: very short and clean, from a pack for menus and buttons, so perhaps made rather than recorded | A real wall switch, knob, lamp pull chain, magnet catch and plastic snooze bar | `light switch click`, `rotary knob click`, `lamp pull chain`, `cabinet magnet catch` |
| `chandelier_jingle`, `chandelier_jingle_take2`, and the glass in `mirror_cabinet_shut` and `hutch_glass_shut` | Interface Sounds' `glass_` chimes, nearly pure tones: perhaps made rather than recorded | Crystal drops knocking together; bottles chinking in a cabinet; a glass door pane rattling as it shuts | `crystal chandelier tinkle`, `glass bottles clink` |
| `spin_click`, `dimmer_click`, `mantel_clock_tick`, `laundry_drum` | Real recordings, but all cut from one door latch's clacks (RPG Audio `metalClick` and `metalLatch`) | A ratchet's tick, a dimmer's soft detent, a mantel clock's tick and tock, a washer drum's tick | `ratchet click`, `clock tick tock`, `dimmer switch` |

Also not a gap, but could be better: the piano's three sample notes (`note_piano`, `piano_c2`, `piano_c6`) are made from plain sine waves. A real, soft upright piano recorded at C2, C4 and C6 would sound far better. Search `piano single note c4` (and c2, c6), CC0; a pack of single notes from one piano, by one recordist, is ideal. The phone's tones, the TV's static, the alarm clock's beep, the laundry buzzer, the music box and the xylophone are made on purpose: those are electronic or nearly pure tones in real life too.
