# Each room's own sounds

`python tools/make_sounds.py` makes the shared sounds, then runs every script here, in name order. Name yours for its room: `tools/sounds/<room>.py`.
A script starts with `sys.path.insert(0, str(Path(__file__).resolve().parent.parent))` so it can `from make_sounds import write, click, tones, bell, after, note`, then writes its sounds with `write('<room>_<what>.wav', ...)`. Write each file's name out in full like that, not built up from pieces: the sound credits test (`tools/test_tools.py`) looks for it there. The helpers are `click`, `snow`, `tones`, `bell`, `after`, `note` and `creak`; each says what it makes.
Name each sound for its room or thing, so two rooms never clash, and use a fixed `random.Random(seed)`, so the files come out the same every time.
Don't name a script `test*.py`: `python -m unittest discover tools` would try to run it.
List each new sound in your room's sheet; the lead adds it to `godot/sounds/README.md`.
