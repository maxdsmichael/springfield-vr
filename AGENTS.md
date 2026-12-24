# Notes for coding agents

You're working on Springfield VR, a free fan-made VR walkthrough of the Simpsons' house. People send pull requests here, often written with an agent. Read this, then [CONTRIBUTING.md](CONTRIBUTING.md) and [docs/architecture.md](docs/architecture.md), before changing anything. Before touching anything a hand does, read [docs/interactions.md](docs/interactions.md).

## Rules

1. **Never add game files, episodes, or music or images of the show or game to the repo.** Other music is fine under CC0 or CC BY: put the album in `godot/music/<album>/` with a `CREDITS.md` that names each track, its creator, source and licence. That includes extracted textures, renders with game textures, and screenshots. The build's own comparison shots are plain clay and are fine. If a task seems to need any of these, stop and say so.
2. **Specs are the source of truth.** A room is `rooms/<room>/spec.json`. To change a room, change its spec and run `python tools/build.py <room>`. Never edit `out/` or `godot/generated/`.
3. **Check what you change.** Run `python tools/validate.py` and `python -m unittest discover tools`. The second includes the basic interaction tests when Godot is set up. With Blender and local game files, run `python tools/build.py`, then `python tools/test_godot.py` for the whole house. Inspect `python tools/check_sweeps.py --sweep attached,travel,outline` for geometry changes. Report failures and skips. Never approve shots (`--approve`) to make a check pass unless the user asked for the visual change. Review the old and new clay views together.
4. **Keep decisions.** [docs/decisions.md](docs/decisions.md) lists choices the project has made. Don't undo one as a side effect. If a task conflicts with one, say so.
5. **Reuse before writing.** Godot XR Tools handles movement, turning, pointing and hand poses. `godot/lib/hands.gd` has the shared hand helpers, and `godot/lib/interact/` has grabbing itself. A behaviour never reads the squeeze or decides what a hand takes: the Grabber does (docs/interactions.md).
6. **Models need a licence.** A new model goes in `models/` with an entry in `models/models.json` (creator, URL, CC BY 4.0 or CC0). No licence, no model.
7. **Nothing personal.** No local paths, server addresses, usernames or personal notes in code, comments or docs. That includes "approved by" or "asked for by" with a person's name: write the decision, not who made it. Machine-specific settings go in `local.json` (git-ignored) through `tools/setup.py`.
8. **No GitHub Actions or cloud CI.** All checks, builds and tests run locally (`python tools/validate.py`, `python -m unittest discover tools`, `python tools/test_godot.py`, `python tools/build.py`). Don't add or rely on `.github/workflows/` or other hosted CI services.
9. **Sound effects are real recordings.** Every sound effect is a recording of the real thing, with its creator, source and licence (CC0 or CC BY) in `godot/sounds/CREDITS.md`. Only tones that are electronic in origin (beeps, buzzers, dial tones, an alarm's buzz, TV static) may be synthesized, and those are listed there too. No code makes a sound at runtime. A knock, a drop, a splash or a squeak is never made from scratch: if there is no recording yet, leave the sound silent and list it in `docs/sound-audit.md`. `tools/test_tools.py` checks this.

## Before sharing

Review the complete change, including binary files, new dependencies and earlier commits. Stage only project files by name. Run `python tools/validate.py` again after staging so its Git index check sees new files. Keep builds, signing keys, personal media, extracted artwork, tracking data and local notes out of every commit. Review recording credits, the sound index and listening audit together. Use [the release tour](docs/quest-testing.md), restore headset sensing and remove the test markers you created.

## Performance

The Quest 3 has 13.9 ms for each frame at 72 Hz, for everything: drawing, scripts and physics. These rules come from a measured audit of the whole house.

1. **Measure on the headset, in a release build, before and after.** Debug APKs run GDScript with extra checks and stutter about seven times more. Run the benchmark tour (`godot/tests/bench.gd`: start with `--bench`, or put an empty file named `bench` in the app's files folder on the Quest) and put its numbers in the commit message. Desktop numbers don't count.
2. **Idle costs nothing.** No `_process` or `_physics_process` that runs forever. Turn it on when something starts (held, switched on, flowing, in view) and off when it stops.
3. **Never scan the whole house in a frame.** No `get_nodes_in_group` or tree walk in a tick. Keep a short list of what is near or awake, or react to a signal.
4. **Simulations are budgeted.** GDScript is roughly 100 times slower than C++. A simulation touches only active cells, runs at a low rate and sleeps when settled. Water is conserved: litres leave only by evaporating or down a drain, and both are recorded in the ledger (`godot/lib/water_drain.gd`). Save time by sleeping and merging, never by deleting water.
5. **Nothing new happens during play.** Loading a file, compiling a shader or making dozens of nodes when you cross a doorway or first touch something is a visible hitch. Load at boot (or on a thread), share `Shader` resources as statics, and add every new material or shader to the warm-up in `house.gd`.
6. **Every mesh, surface and material is a draw call,** and every outlined part adds two more. Share materials instead of making one per object, use MultiMesh for repeats, and don't spawn a mesh for each puff or droplet.
7. **Change only what changed.** Don't repaint a room every tick, don't rebuild a mesh or re-upload a texture unless it changed, and don't make Arrays, Dictionaries or lambdas in hot loops.
8. **Spread bursts, and add hysteresis.** Showing or waking many things happens over several frames. Standing on a threshold flips nothing back and forth.
9. **One feature per commit, with its benchmark numbers,** so a slowdown can be found and undone.

## Where things are

| Task | Look at |
|---|---|
| Room layout, sizes, props, colours | `rooms/<room>/spec.json`, format in `docs/room-spec.md` |
| How a room is built | `tools/blender/build_room.py` |
| Placing things by hand in Blender | `tools/pull.py`, described in `docs/placing-by-hand.md` |
| Ink outlines | `tools/blender/bake_ink.py`, `godot/shaders/ink.gdshader`, `godot/shaders/line.gdshader` |
| Collision, loading rooms, starting behaviours | `godot/house.gd` |
| The player, hands, leaning, floor height | `godot/player.gd` |
| Settings panel | `godot/settings.gd`, `godot/menu.gd`, `godot/shaders/menu_sky.gdshader`; "Doors: All open" is `godot/lib/doorways.gd` |
| Grabbing, hinges, carrying | `godot/lib/interact/`, described in `docs/interactions.md` |
| TV, record player, fridge | `godot/behaviours/` |
| How far sounds carry, muffling through walls | `godot/lib/sounds.gd`, `godot/lib/sound_walls.gd` |
| Colours and line weights | `docs/style.md` |
| What things are made of, on the PC | `rooms/stuff.json`, `tools/stuff.py`, described in `docs/materials.md` |
| Props drawn again for the PC | `tools/blender/pc_props/`, `tools/pc_props.py`, described in `docs/pc-props.md` |

## Coordinates

Specs use the room's own frame: metres, origin at the inside south-west corner at floor level, **x east, y north, z up**. Godot is Y-up: a room point (x, y, z) is (x, z, -y) in Godot, so north is -Z. Behaviours that store measured points keep them in their prop's own Godot frame, so the prop can move without the numbers changing.

## Style

Plain, readable code. Explain *why* in comments. Write docs in short sentences for a non-programmer reader.
