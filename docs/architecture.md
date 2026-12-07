# How it works

## The pipeline

```
your game file ──import_game.py──▶ out/game.blend            (once)
                                        │
rooms/<room>/spec.json ──build_room.py──▶ out/rooms/<room>/   room.blend, room.glb, report.json, shots/
models/*.glb ──────────────┘            │
                                bake_ink.py
                                        ▼
                               godot/generated/<room>/      room.glb, ink.glb, lines_*.bin
house.json ──────────build.py──▶ godot/generated/house.json  rooms to load, where you start
```

`tools/pull.py` goes the other way for places only: it reads what a person moved in `room.blend` back into the spec ([placing-by-hand.md](placing-by-hand.md)). `report.json` notes where the build put each thing, so a pull can tell what moved.

`python tools/build.py` runs all of it. The Blender steps run in the background (`blender -b`). Then `tools/check.py` compares the result with the spec's size ranges and the approved shots.

- **import_game.py** reads the house from your game file into one mesh, coloured from the game's 64×64 palette texture.
- **build_room.py** makes the room: a new shell (walls with openings, floor, ceiling, skirting) at real sizes, and each prop cut out of the game mesh (or loaded from `models/`), resized, turned and placed. It writes custom properties on every object, which travel into the GLB as glTF extras:

  | Extra | Values | Used by |
  |---|---|---|
  | `kind` | `wall`, `floor`, `ceiling`, `beyond`, `trim`, `sky`, `prop`, `part` | collision rules in `house.gd` |
  | `tag` | `fixed`, `opens`, `grabbable`, `moves` | `moves` parts get their own outline and hand collision |
  | `solid` | `true` / `false` | `false` means no body collision (rugs) |
  | `closed` | `true` / `false` | `true` means hands meet one solid box instead of the exact shape |
| `behaviour` | a script name | `house.gd` starts `godot/behaviours/<name>.gd` |

- **bake_ink.py** precomputes the outlines, so the headset does no edge-finding. There are two kinds: an *ink hull* (a welded, smooth copy of everything, drawn inflated and inside-out to make silhouettes) and *lines* (every crease of 30° or more and every open edge, as quads the line shader widens to a fixed number of pixels). Moving parts get their own set, in their own space.

## The app

```
main.gd ── Settings (settings.gd) ── the menu (menu.gd)
   ├── House (house.gd) ── rooms, collision, ink, behaviours (behaviours/*.gd)
   ├── Grabber (lib/interact/grabber.gd) ── what each hand holds
   └── Player (player.gd) ── head, hands, body (Godot XR Tools)
```

- **main.gd** builds the rest, applies settings, opens the menu, and handles the reset button.
- **house.gd** loads every room listed in `generated/house.json`, makes the materials flat, adds collision from the extras, hangs outlines on moving parts, and starts behaviours.
- **player.gd** builds the XR Tools rig. Collision hands stop at surfaces. Leaning lets your real body pass through furniture but not walls. It also does "Find my floor".

### Collision layers

Defined in `godot/lib/layers.gd`:

| Layer | What's on it | Who feels it |
|---|---|---|
| 1 `WORLD` | walls, floors, ceilings (exact), the ground slab | the body, always |
| 2 `FURNITURE` | one box per prop | the body, only while walking with the stick |
| 3 `STEPS` | the unseen slope over a flight of stairs | the body, always: it walks up it |
| 4 `DOORS` | doors in doorways | the body, always: a shut one stops it like a wall |
| 12 `HAND_WORLD` | the exact shape of everything (one box for `closed` things) | hands, and things you carry |
| 13 `ITEMS` | loose things (records, sleeves) | other items, doors |
| 14 `MOVING` | doors and lids on hinges, drawers | hands, loose things |

See "Things are physical" in [interactions.md](interactions.md).

## Behaviours

Grabbing, hinges and carrying are shared parts, described in [interactions.md](interactions.md). Read that first: a behaviour adds only what is special about its prop.

A behaviour is a script that brings one prop to life. Put it in `godot/behaviours/<name>.gd`, and give the prop `"behaviour": "<name>"` in its spec:

```gdscript
extends Node3D

var app: Node      # main.gd: app.hands, app.head, app.house, app.grabber
var prop: Node3D   # the prop, with its split parts as children


func setup(the_prop: Node3D, main: Node) -> void:
	prop = the_prop
	app = main
	var lid := prop.find_child("moving lid", true, false) as Node3D
	# ...


func tidy() -> void:   # optional: "Tidy the room" in the menu puts things back
	pass
```

- Find parts by name with `find_child`. They are the `split` parts in the spec.
- Keep measured points in the prop's own frame, and turn them into world positions with `prop.global_transform * point`.
- Use `godot/lib/hands.gd` for anything a hand does: fingertips, poses, taking hold of a part. `godot/lib/touch_points.gd` handles simple touch buttons (a test's fingertips in `PushButton.fake_tips` touch them too, as they push buttons), and `godot/lib/media.gd` finds the user's own files.
- For sound that comes out of a thing, use `godot/lib/speaker_feed.gd`: play on its bus and it is heard from the spots you gave it, split left and right between two. For glowing text on a thing, use `godot/lib/readout.gd`.
- A behaviour with a `hit(by, at, speed)` function is told when something thrown strikes its prop. A behaviour with `tidy()` is told when the player tidies the room.
- `house.light(room, on)` darkens or lights a whole room (the light switch uses it). `house.dim(room, level)` turns it part way down, from 1 (full) to 0 (as dark as off): the dimmer knob uses it.
- Outlines for things a behaviour makes itself: give them `app.house.ink_material` and add them to `app.house.ink_nodes`, so the Outlines setting covers them.

`tv.gd` (push buttons and spring-loaded knobs) and `record_player.gd` (picking things up, pockets, hinges) are the worked examples. Both were written before the shared parts and still do their own grabbing; they are being moved over (see interactions.md). Don't copy that part.

## Coordinates

| | x | y | z |
|---|---|---|---|
| Room specs, Blender | east | north | up |
| Godot (glTF) | east | up | south |

A room point (x, y, z) is Godot (x, z, -y).

## Testing without a headset

- `python tools/test_godot.py` checks the Grabber with fake hands.
- `godot --headless --xr-mode off --path godot --quit-after 300` runs the app for a few seconds and prints its log: script errors, what the TV and record player found, and frame times.
- Putting a file called `autostart` in the episodes or music folder switches the TV on, or puts a record on, at launch. The log then shows them playing.
- On the Quest, `adb logcat -s godot` shows the same log. A `POSE` line every second gives head height, hand heights and frame rate.
