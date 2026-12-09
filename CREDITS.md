# Credits and licences

Springfield VR is an unofficial fan project, not affiliated with or endorsed by Fox, Disney, Gracie Films or Electronic Arts. *The Simpsons* and everything in it belong to their owners.

## Models in this repo

Each model in `models/` is listed in `models/models.json` with its creator, page and licence. The build refuses models without one. Only licences that allow sharing and changing a model are accepted (CC BY 4.0, CC0).

| Model | Creator | Licence | Used for |
|---|---|---|---|
| [Three-cushion family sofa](tools/blender/make_sofa.py) | Springfield VR contributors | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | the TV room couch, drawn from sizes in 2,032 triangles |
| [Revolver](tools/blender/make_revolver.py) | Springfield VR contributors | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | Homer's revolver, in the dresser in his bedroom |
| [Alto saxophone](tools/blender/make_hero_models.py) | Springfield VR contributors | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | Lisa's saxophone, in its stand in her bedroom |
| [Rubber duck](tools/blender/make_hero_models.py) | Springfield VR contributors | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | the rubber duck on the bath rim in Homer and Marge's bathroom |
| [Ceramic mug and bowl](tools/blender/make_hero_models.py) | Springfield VR contributors | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | the mugs and cereal bowls in the kitchen wall cupboards |
| [Piano sheet music folio](tools/blender/make_hero_models.py) | Springfield VR contributors | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | the open sheet music folio on the living-room piano |
| [Garage tools, saws and trash can](tools/blender/make_hero_models.py) | Springfield VR contributors | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | the combination spanner, spirit level, locking tape measure, carpenter's hand saws and galvanized trash can |
| [Lighter fluid, grill lighter, saucepan and soap bar](tools/blender/make_hero_models.py) | Springfield VR contributors | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | the squeezable BBQ lighter fluid, piezo lighter, kitchen saucepan and bathroom soap bars |
| [Dishwasher and oven cavity](tools/blender/make_kitchen_models.py) | Springfield VR contributors | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | the hollow under-counter dishwasher and oven with sliding wire racks |
| [House fixtures, lamps, windows, table and bathware](tools/blender/make_cleanroom_models.py) | Springfield VR contributors | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | clean-room light switches, wall outlets, ceiling domes, air vents, floor lamps, window frames with curtains, hall side table, toilet bowl, sink pedestal and toilet-paper holder |

These candidates are outside the build. Check the source, creator and current licence before adding one.

| Model | Creator | Licence |
|---|---|---|
| [Simpsons Kitchen](https://sketchfab.com/3d-models/806d662602a74361ba33c896281bf594) | Prams | CC BY 4.0 |
| [Simpsons Radio](https://sketchfab.com/3d-models/440b14e81d294f9ab1520c46d1d77536) | Bjarne Stokhof | CC BY 4.0 |
| [The Simpson's TV](https://sketchfab.com/3d-models/97bf00ffd982411ba3e2a60d67e828ba) | Drawnah | CC BY 4.0 |

## Sounds in this repo

Every sound in `godot/sounds/` is listed in [its README](godot/sounds/README.md), and every recording, with what was cut from it, in [its CREDITS.md](godot/sounds/CREDITS.md). Most of the clicks, knocks, thuds and creaks, and the landing sounds, are from Kenney's [RPG Audio](https://kenney.nl/assets/rpg-audio), [Impact Sounds](https://kenney.nl/assets/impact-sounds) and [Interface Sounds](https://kenney.nl/assets/interface-sounds) ([CC0](https://creativecommons.org/publicdomain/zero/1.0/); their licence notes are in `godot/sounds/kenney-license.txt`), breaking glass is [Glass Break](https://opengameart.org/content/glass-break) by Till Behrend (CC0), and running water is [Faucet water into sink](https://commons.wikimedia.org/wiki/File:Faucet_water_into_sink.ogg) by stephan (public domain). The living-room piano's notes are from the [Salamander Grand Piano V3](https://archive.org/details/SalamanderGrandPianoV3) by Alexander Holm ([CC BY 3.0](https://creativecommons.org/licenses/by/3.0/); licence text in `godot/sounds/salamander-license.txt`), with its SFZ mapping by kinwie, converted to a SoundFont by ScoreMux and cut into single notes by `tools/salamander_notes.py`. The rubber duck's squeezes are cut from [ruber duck big 1](https://freesound.org/people/ermfilm/sounds/130014/) by ermfilm ([CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)) by `tools/duck_takes.py`. The rest are made from scratch by `tools/make_sounds.py` and the room scripts in `tools/sounds/`.

## Default TV channels in this repo

When you have no converted episodes of your own, the TV plays a plain-text Channel 1 setup card (`tools/make_tv_setup_card.py`, CC0) and three short Public Domain film excerpts in `godot/episodes/`: Ub Iwerks' *Fiddlesticks* (1930), George A. Romero's *Night of the Living Dead* theatrical trailer (1968), and NASA's *Apollo 11* Saturn V liftoff film (1969). Full sources, rights notes and timestamps are in [godot/episodes/CREDITS.md](godot/episodes/CREDITS.md), and instructions for converting your own episodes are in [media-template/episodes/README.md](media-template/episodes/README.md).

## Made for this project

- The sounds in `godot/sounds/` that aren't recordings: TV static, the phone's tones, the music box and xylophone notes, buzzers and the sounds still waiting for a recording ([docs/sound-gaps.md](docs/sound-gaps.md)), made from scratch by `tools/make_sounds.py` and `tools/sounds/`.
- `godot/textures/phone_keypad.png`: the phone's keypad, drawn from scratch by `tools/draw_keypad.py`.

## Not in this repo: you supply these

- Game files from your own copy of *The Simpsons Game* (2007). See [docs/game-files.md](docs/game-files.md).
- Your own episodes and music.

## Software

| | Licence |
|---|---|
| [Godot Engine](https://godotengine.org) | MIT |
| [Godot XR Tools](https://github.com/GodotVR/godot-xr-tools) 4.5.2 (hand models CC0) | MIT |
| [Godot OpenXR Vendors](https://github.com/GodotVR/godot_openxr_vendors) 5.2.0 | MIT |
| [Blender](https://www.blender.org) (used to build; its licence doesn't cover what you make with it) | GPL |
