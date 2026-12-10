# Credits and licences

Springfield VR is an unofficial fan project, not affiliated with or endorsed by Fox, Disney, Gracie Films or Electronic Arts. *The Simpsons* and everything in it belong to their owners.

## Models in this repo

Each model in `models/` is listed in `models/models.json` with its creator, page and licence. The build refuses models without one. Only licences that allow sharing and changing a model are accepted (CC BY 4.0, CC0).

| Model | Creator | Licence | Used for |
|---|---|---|---|
| [Sofa, from 'The Simpsons'](https://sketchfab.com/3d-models/30b0f334fc47410586018026ec1d2c49) | AiCherry | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | the TV room couch, resized and painted brown |

These are checked and cleared for use, but not used yet:

| Model | Creator | Licence |
|---|---|---|
| [Simpsons Kitchen](https://sketchfab.com/3d-models/806d662602a74361ba33c896281bf594) | Prams | CC BY 4.0 |
| [Simpsons Radio](https://sketchfab.com/3d-models/440b14e81d294f9ab1520c46d1d77536) | Bjarne Stokhof | CC BY 4.0 |
| [The Simpson's TV](https://sketchfab.com/3d-models/97bf00ffd982411ba3e2a60d67e828ba) | Drawnah | CC BY 4.0 |

## Sounds in this repo

Every sound in `godot/sounds/` is listed in [its README](godot/sounds/README.md), and every recording, with what was cut from it, in [its CREDITS.md](godot/sounds/CREDITS.md). Most of the clicks, knocks, thuds and creaks, and the landing sounds, are from Kenney's [RPG Audio](https://kenney.nl/assets/rpg-audio), [Impact Sounds](https://kenney.nl/assets/impact-sounds) and [Interface Sounds](https://kenney.nl/assets/interface-sounds) ([CC0](https://creativecommons.org/publicdomain/zero/1.0/); their licence notes are in `godot/sounds/kenney-license.txt`), breaking glass is [Glass Break](https://opengameart.org/content/glass-break) by Till Behrend (CC0), and running water is [Faucet water into sink](https://commons.wikimedia.org/wiki/File:Faucet_water_into_sink.ogg) by stephan (public domain). The rest are made from scratch by `tools/make_sounds.py` and the room scripts in `tools/sounds/`.

## Made for this project

- `rooms/tv-room/textures/sailboat.png`: the sailboat painting, redrawn from plain shapes by `tools/draw_sailboat.py`.
- The sounds in `godot/sounds/` that aren't recordings: TV static, the phone's tones, the musical notes, buzzers and the sounds still waiting for a recording ([docs/sound-gaps.md](docs/sound-gaps.md)), made from scratch by `tools/make_sounds.py` and `tools/sounds/`.
- `godot/textures/phone_keypad.png`: the phone's keypad, drawn from scratch by `tools/draw_keypad.py`.

## Layout and furnishing references

Work by other people that we studied and built on. None of their files are in this repo; our written notes on them are.

- **Josh Weinstein** (writer and showrunner on the show): his hand-drawn staff floor plan is our canon for which rooms go where ([decision D6](docs/decisions.md)).
- **TheRealJims**, [Simpsons Mysteries – 742 Evergreen Terrace](https://www.youtube.com/watch?v=PKQ6CmIDV1g) ([youtube.com/@TheRealJims](https://www.youtube.com/@TheRealJims)): their walk through the house's contradictions across the seasons is where we learned which layout questions exist and how to settle them, including the half bath by the rumpus room off the kitchen hallway and the basement stairs at the end of that hallway, and every version of the rumpus room. Notes: [docs/references/therealjims-742.md](docs/references/therealjims-742.md).
- **Flavia Romaro**, [The Simpsons 3D House Tour](https://www.youtube.com/watch?v=VFC-RYqhno8) ([youtube.com/@flaviaromaro](https://www.youtube.com/@flaviaromaro)): their 3D model of the house is a reference for which room joins which and what furniture sits where. Notes: [docs/references/flavia-romaro-tour.md](docs/references/flavia-romaro-tour.md).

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
