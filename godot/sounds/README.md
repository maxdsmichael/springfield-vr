# Sounds

Every sound effect in the app, and where it came from. Code asks for a sound by name
(`Sounds.play("toaster_pop", where)`, [lib/sounds.gd](../lib/sounds.gd)) and gets `<name>.ogg`, or else `<name>.wav`.

Most are made from scratch by [tools/make_sounds.py](../../tools/make_sounds.py), so they are ours, under the repo's MIT licence. A room's own sounds are made by its script in [tools/sounds/](../../tools/sounds/README.md). The rest are recordings that are [CC0](https://creativecommons.org/publicdomain/zero/1.0/) or in the public domain.

| Sound | What it is | From |
|---|---|---|
| `break_glass` | Glass or china shattering | [Glass Break](https://opengameart.org/content/glass-break) by Till Behrend, CC0: its first second, mixed down to mono |
| `dial_tone` | The phone's dial tone | make_sounds.py |
| `door_creak`, `door_latch`, `door_rattle` | A door's hinge creaking as it swings fast, its latch clicking shut, and a locked door's knob being tried ([lib/interact/door.gd](../lib/interact/door.gd)) | make_sounds.py |
| `key_0` … `key_9`, `key_star`, `key_hash` | The phone's touch-tone keys | make_sounds.py |
| `knob_click`, `knob_chunk` | A switch, a door catch, a knob clicking round | make_sounds.py |
| `lamp_click` | A lamp's switch or pull chain: click-clack (`behaviours/lamp.gd`) | make_sounds.py |
| `land_glass`, `land_metal`, `land_plastic`, `land_soft`, `land_wood` | Something of that material landing ([lib/matter.gd](../lib/matter.gd)) | [Kenney's Impact Sounds](https://kenney.nl/assets/impact-sounds), CC0: `impactGlass_light_000`, `impactMetal_light_002`, `impactGeneric_light_000`, `impactSoft_medium_000` (6 dB quieter), `impactWood_medium_000`, each mixed down to mono |
| `note_music_box` | One note of a music box, C5. Played higher or lower for the other notes (`Sounds.note`) | make_sounds.py |
| `note_piano` | One soft piano note, middle C (C4). Played higher or lower for the other notes (`Sounds.note`) | make_sounds.py |
| `toaster_down`, `toaster_pop` | The toaster's lever catching, then popping up with a ding | make_sounds.py |
| `slide_knock`, `slide_shut` | A drawer or a sliding door knocking softly at the end of its run, and bumping home with a little catch ([lib/interact/slide.gd](../lib/interact/slide.gd)) | make_sounds.py |
| `spin_click` | A ratchet's tick as something that spins passes each of its teeth: a tick-tick turning slowly, a buzz turning fast ([lib/interact/spin.gd](../lib/interact/spin.gd)) | make_sounds.py |
| `tv_static` | Snow on the television | make_sounds.py |
| `water_run` | Running water. It loops | [Faucet water into sink](https://commons.wikimedia.org/wiki/File:Faucet_water_into_sink.ogg) by stephan, from PDSounds, public domain: three seconds of it, its end faded into its start so it loops, mono |
| `skateboard_roll`, `toy_chest_creak`, `toy_chest_thud` | Bart's room's sounds: see the Sounds list on [its sheet](../../rooms/barts-room/sheet.md) | [tools/sounds/barts-room.py](../../tools/sounds/barts-room.py) |
| `dryer_run`, `laundry_done`, `laundry_drum`, `laundry_shut`, `washer_run` | The basement's sounds: see the Sounds list on [its sheet](../../rooms/basement/sheet.md) | [tools/sounds/basement.py](../../tools/sounds/basement.py) |
| `mirror_cabinet_open`, `mirror_cabinet_shut`, `shower_curtain_rings` | The kids' bathroom's sounds: see the Sounds list on [its sheet](../../rooms/bathroom/sheet.md) | [tools/sounds/bathroom.py](../../tools/sounds/bathroom.py) |
| `chandelier_jingle`, `dimmer_click`, `hutch_door_shut`, `hutch_glass_shut` | The dining room's sounds: see the Sounds list on [its sheet](../../rooms/dining-room/sheet.md) | [tools/sounds/dining-room.py](../../tools/sounds/dining-room.py) |
| `doorbell_ding`, `doorbell_dong` | The front hall's sounds: see the Sounds list on [its sheet](../../rooms/front-hall/sheet.md) | [tools/sounds/front-hall.py](../../tools/sounds/front-hall.py) |
| `garage_door_clunk`, `garage_door_hum`, `garage_door_thud` | The garage's sounds: see the Sounds list on [its sheet](../../rooms/garage/sheet.md) | [tools/sounds/garage.py](../../tools/sounds/garage.py) |
| `paper_rustle`, `paper_tear`, `toilet_clack`, `toilet_flush`, `toilet_refill` | The half bath's sounds: see the Sounds list on [its sheet](../../rooms/half-bath/sheet.md) | [tools/sounds/half-bath.py](../../tools/sounds/half-bath.py) |
| `lisa_book_shelve`, `lisa_book_slide`, `lisa_globe_tick`, `sax_note` | Lisa's room's sounds: see the Sounds list on [its sheet](../../rooms/lisas-room/sheet.md) | [tools/sounds/lisas-room.py](../../tools/sounds/lisas-room.py) |
| `mantel_clock_tick`, `piano_c2`, `piano_c6`, `piano_lid_shut` | The living room's sounds: see the Sounds list on [its sheet](../../rooms/living-room/sheet.md) | [tools/sounds/living-room.py](../../tools/sounds/living-room.py) |
| `pacifier_squeak`, `xylophone_c5` | Maggie's room's sounds: see the Sounds list on [its sheet](../../rooms/maggies-room/sheet.md) | [tools/sounds/maggies-room.py](../../tools/sounds/maggies-room.py) |
| `drain_gurgle`, `drain_lever`, `duck_plop`, `duck_squeak` | Homer and Marge's bathroom's sounds: see the Sounds list on [its sheet](../../rooms/parents-bathroom/sheet.md) | [tools/sounds/parents-bathroom.py](../../tools/sounds/parents-bathroom.py) |
| `alarm_clock_buzz`, `alarm_clock_click` | Homer and Marge's bedroom's sounds: see the Sounds list on [its sheet](../../rooms/parents-bedroom/sheet.md) | [tools/sounds/parents-bedroom.py](../../tools/sounds/parents-bedroom.py) |
| `punching_bag_thump`, `toy_box_creak`, `toy_box_shut` | The rumpus room's sounds: see the Sounds list on [its sheet](../../rooms/rumpus-room/sheet.md) | [tools/sounds/rumpus-room.py](../../tools/sounds/rumpus-room.py) |
| `picture_knock` | The upstairs hall's sounds: see the Sounds list on [its sheet](../../rooms/upstairs-hall/sheet.md) | [tools/sounds/upstairs-hall.py](../../tools/sounds/upstairs-hall.py) |

## Replacing one with a recording

A real recording usually sounds better than a made one. To swap one in:

1. Use only **CC0** or **CC BY** recordings (or your own). Nothing from the show or the game.
2. Save it as `<name>.ogg` here, mono, trimmed, under 100 KB if you can. It is used in place of the `.wav`.
3. Change its row above: who made it, the link, the licence. For CC BY, add the same line to [CREDITS.md](../../CREDITS.md).

To add a new sound, add the file and a row. A name with no file is silent, so code can ask for a sound before anyone has made it.
