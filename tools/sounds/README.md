# Household recordings and electronic signals

For a physical sound, ship a real recording with its creator, source, edits and CC0 or CC BY licence in the [audio credits](../../godot/sounds/CREDITS.md). Update the [index](../../godot/sounds/README.md) and [listening audit](../../docs/sound-audit.md). If the recording is missing, leave the effect silent and list the gap.

[house_foley.py](recordings/house_foley.py) cuts appliance and control sounds from local recordings. It accepts Freesound high-quality previews named by sound ID. Use `--only` to select IDs and `--output` for a listening folder. Players need only the finished cues.

[car.py](recordings/car.py), [engine.py](recordings/engine.py) and [skateboard.py](recordings/skateboard.py) cut the sounds of the car, its engine and the board. `car.py` and `engine.py` need numpy. Give each one the folder with the original Freesound files. [lawn.py](recordings/lawn.py) cuts the board on grass. It takes the folder with the Freesound previews. A file keeps its downloaded name, which starts with its sound ID.

Run `python tools/make_sounds.py` to rebuild the telephone tones, TV and radio static, clock alarm and laundry buzzer. The generator rejects every other filename. Room scripts here produce just the two appliance signals. Tests rebuild all 16 files in a temporary directory and compare them with the shipped sounds.
