# Credits and licences

Springfield VR is an unofficial fan project, not affiliated with or endorsed by Fox, Disney, Gracie Films or Electronic Arts. *The Simpsons* and everything in it belong to their owners.

## Models in this repo

Each model in `models/` is listed in `models/models.json` with its creator, page and licence. The build refuses models without one. Only licences that allow sharing and changing a model are accepted (CC BY 4.0, CC0).

| Model | Creator | Licence | Used for |
|---|---|---|---|
| [Sofa, from 'The Simpsons'](https://sketchfab.com/3d-models/30b0f334fc47410586018026ec1d2c49) | AiCherry | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | the TV room couch, resized and painted brown |

These candidates are outside the build. Check the source, creator and current licence before adding one.

| Model | Creator | Licence |
|---|---|---|
| [Simpsons Kitchen](https://sketchfab.com/3d-models/806d662602a74361ba33c896281bf594) | Prams | CC BY 4.0 |
| [Simpsons Radio](https://sketchfab.com/3d-models/440b14e81d294f9ab1520c46d1d77536) | Bjarne Stokhof | CC BY 4.0 |
| [The Simpson's TV](https://sketchfab.com/3d-models/97bf00ffd982411ba3e2a60d67e828ba) | Drawnah | CC BY 4.0 |

## Made for this project

- `rooms/tv-room/textures/sailboat.png`: the sailboat painting, redrawn from plain shapes by `tools/draw_sailboat.py`.
- `godot/sounds/*.wav`: knob clicks, TV static, the dial tone and the key tones, made from scratch by `tools/make_sounds.py`.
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
