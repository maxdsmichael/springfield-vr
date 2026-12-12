# Each room's own sounds

For a recorded effect, ship the finished cue with its creator, source and CC0 or CC BY license in [the audio credits](../../godot/sounds/CREDITS.md). [The household edit script](recordings/house_foley.py) documents the source times, levels and loop overlaps for the kitchen, wheel and contact sounds. It only needs the source files when editing those cues.

Only a tone that is electronic in origin (a beep, a buzzer, a dial tone, TV static) may be made here (AGENTS.md rule 9). A knock, a drop, a splash or a squeak is always a recording; `tools/test_tools.py` holds the list of made tones.

`python tools/make_sounds.py` makes the shared sounds, then runs every script here, in name order. Name yours for its room: `tools/sounds/<room>.py`.
A script starts with `sys.path.insert(0, str(Path(__file__).resolve().parent.parent))` so it can `from make_sounds import write, click, tones, bell, after, note`, then writes its sounds with `write('<room>_<what>.wav', ...)`. Write each file's name out in full like that, not built up from pieces: the sound credits test (`tools/test_tools.py`) looks for it there. The helpers are `click`, `snow`, `tones`, `bell`, `after`, `note` and `creak`; each says what it makes.
A sound now cut from a real recording (`tools/kenney_sounds.py`) is marked `replaced('<name>.wav', ...)` instead of `write`: it is no longer written, so running the script can't overwrite the recording, but it is still made, so the sounds after it keep their random numbers and come out the same.
Name each sound for its room or thing, so two rooms never clash, and use a fixed `random.Random(seed)`, so the files come out the same every time.
Don't name a script `test*.py`: `python -m unittest discover tools` would try to run it.
List each new sound in your room's sheet; the lead adds it to `godot/sounds/README.md`.
