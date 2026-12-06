# Sounds

Every sound effect in the app, and where it came from. Code asks for a sound by name
(`Sounds.play("toaster_pop", where)`, [lib/sounds.gd](../lib/sounds.gd)) and gets `<name>.ogg`, or else `<name>.wav`.

All of them so far are made from scratch by [tools/make_sounds.py](../../tools/make_sounds.py), so they are ours, under the repo's MIT licence.

| Sound | What it is | Made by |
|---|---|---|
| `break_glass` | Glass or china shattering | make_sounds.py |
| `dial_tone` | The phone's dial tone | make_sounds.py |
| `key_0` … `key_9`, `key_star`, `key_hash` | The phone's touch-tone keys | make_sounds.py |
| `knob_click`, `knob_chunk` | A switch, a door catch, a knob clicking round | make_sounds.py |
| `land_glass`, `land_metal`, `land_plastic`, `land_soft`, `land_wood` | Something of that material landing ([lib/matter.gd](../lib/matter.gd)) | make_sounds.py |
| `toaster_down`, `toaster_pop` | The toaster's lever catching, then popping up with a ding | make_sounds.py |
| `tv_static` | Snow on the television | make_sounds.py |
| `water_run` | Running water. It loops | make_sounds.py |

## Replacing one with a recording

A real recording usually sounds better than a made one. To swap one in:

1. Use only **CC0** or **CC BY** recordings (or your own). Nothing from the show or the game.
2. Save it as `<name>.ogg` here, mono, trimmed, under 100 KB if you can. It is used in place of the `.wav`.
3. Change its row above: who made it, the link, the licence. For CC BY, add the same line to [CREDITS.md](../../CREDITS.md).

To add a new sound, add the file and a row. A name with no file is silent, so code can ask for a sound before anyone has made it.
