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

## Replacing one with a recording

A real recording usually sounds better than a made one. To swap one in:

1. Use only **CC0** or **CC BY** recordings (or your own). Nothing from the show or the game.
2. Save it as `<name>.ogg` here, mono, trimmed, under 100 KB if you can. It is used in place of the `.wav`.
3. Change its row above: who made it, the link, the licence. For CC BY, add the same line to [CREDITS.md](../../CREDITS.md).

To add a new sound, add the file and a row. A name with no file is silent, so code can ask for a sound before anyone has made it.
