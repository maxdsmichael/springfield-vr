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
house.json ──────────build.py──▶ godot/generated/house.json  rooms to load, where you start, where rooms and openings are
```

`tools/pull.py` goes the other way for places only: it reads what a person moved in `room.blend` back into the spec ([placing-by-hand.md](placing-by-hand.md)). `report.json` notes where the build put each thing, so a pull can tell what moved.

`python tools/build.py` runs all of it. The Blender steps run in the background (`blender -b`). Then `tools/check.py` compares the result with the spec's size ranges and the approved shots.

- **ps3_stream.py** reads the player's SToc archives. **ps3_house.py** reads the terrain geometry and maps it into the coordinates used by the room specs. **ps3_textures.py** decodes the palette and picture textures with Pillow. **blender/import_game.py** packs the result into one local Blender mesh. Builds reuse it while the archives and reader are unchanged.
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
- **lib/room_view.gd** draws only the rooms you can see, and lets the rooms nobody is near rest (below).
- **player.gd** builds the XR Tools rig. Collision hands stop at surfaces. Leaning lets your real body pass through furniture but not walls. It also does "Find my floor".
- **lib/doorways.gd** opens and shuts every door in a doorway at once, for the "Doors" setting ([interactions.md](interactions.md), "Doors").

### The settings panel

- **settings.gd** lists the settings: each has a name, its choices, a default and a `group`. The choices are saved between launches. To add a setting, add it there with a group; main.gd's `_apply_settings` (or the setting's own code) makes it do something.
- **menu.gd** draws the panel. It is an ordinary 2D screen, 1440 by 1040 pixels, which Godot XR Tools shows in the room (Viewport2Din3D): 1.2 m wide, a metre in front of you and a little below your eyes, drawn over the room so furniture never cuts through it. You point with the right hand's laser and pull the trigger. The laser stops where it meets the panel and is drawn over it, and a ring marks the spot. Pointed away from the panel, the laser is dark, and walls and furniture hide it like anything else. Nothing on the panel moves by itself, so it is drawn again only when something changes: the laser moves or clicks, or a value or the message changes.
- The look is the cartoon's, drawn in code with no pictures: a blue sky with soft clouds (`shaders/menu_sky.gdshader`), the title in chunky yellow letters, and boxes, tags and buttons with thick ink outlines and round corners, in the house's colours ([style.md](style.md), "Settings panel"). A button the laser is on turns orange and swells a little; clicked, it sinks into its shadow.
- The settings come in boxes by group, the first half of the boxes in the left column. Values too long for their box are written smaller. Names wrap onto a second line.
- **The font** is one setting, `FONT` at the top of menu.gd. It is empty for now, which means Godot's own font, made bolder. To use a cartoon font, put its file (OFL or CC0, with its licence beside it) in `godot/fonts/` and give its path there. Fonts that would suit, all OFL on Google Fonts and not in the repo yet: Lilita One (chunky and round, for titles and buttons), Titan One (fatter still, for the title) and Comic Neue Bold (comic hand lettering, for the rest).
- `godot/tests/rooms/menu.gd` checks that every button is whole on the panel with room to spare, every value fits its box and every name fits on two lines. Add a setting and run it: `--room menu`.

### Drawing only what can be seen

The whole house is loaded at once, but the headset draws only what you could see. This is the "rooms and portals" way games do it.

- `tools/build.py` writes a `layout` into `generated/house.json`: a box for each room, from its floor up to the floor above, and a box round each opening two rooms share. An opening is an arch, a square opening, a doorway (with the door that can shut it), or the hole over a flight of stairs. It comes from the room specs: an `open` opening that meets one in the next room (as `tools/validate.py` checks), and each room's `floor_holes`. It also has a box round each window.
- Each frame, `RoomView` finds the room your eye is in. It looks through each of that room's openings that is in view. The room beyond is drawn, the view is narrowed to that opening, and it looks on through that room's openings, and so on. So from the front hall you see up the stairs into the stairwell and the upstairs hall, and from the kitchen hallway down into the basement.
- A shut door stops the view. Of the room behind it, only what is in the doorway is drawn: the door, its frame and outlines, the walls round it.
- Windows look out. Where the house bends round, you can see another room's outside wall through a window (from the stairwell window, the bathroom's; from the rumpus room's east window, the garage's). So when a window is in view, every room whose box is in the view through it, out beyond its wall, is drawn too. Only the part of that box out past the window's wall counts, and only if it lines up with the window's opening as seen from the eye. So the bedroom over the living room is not drawn because you look out of a living room window. The view does not go on in through that room's own windows: each window has a sky panel just outside it, so you can't see in.
- What comes into view is drawn that same frame. What goes out of view stays drawn for half a second, then is put away 200 things a frame. So one big change, like stepping to the foot of the stairs, does not make one slow frame, and a head moving back and forth at the edge of a doorway costs nothing.
- A room that isn't drawn is still there. Its things work, its collision is the same, and nothing is unloaded. Things are hidden by putting them on no render layer, so their own `visible` is left alone (the Outlines setting uses that).
- A thing that can leave its room is drawn with the room it lies in now, not the room it started in. That is every loose thing and every rag (the oven rag, the coats in the front hall, the towels). A holdable says whether it can leave its room with `roams()` (docs/interactions.md). While it is in a hand, flying or rolling, it is always drawn. Once it lies still again, it is drawn with the room it came to rest in. What a behaviour makes for you to carry (a record, a torn piece of paper) is always drawn.
- The front porch, outside the front door, is a room like the others (an outdoor room: docs/room-spec.md, "Outdoors"). Its one opening is the front door, so from the porch the hall is drawn only through the open door, and from the hall the porch only through it. Its windows are the house's seen from outside, and are not looked through. Through a window of the house, from inside, the porch is drawn as any room is. The porch's box is bigger than its yard: it reaches across the street and past the yard's sides, so a head leaning out, or a camera in the street, is still on the porch and not outside every room.
- Outside every room (lost through a wall), everything is drawn. A house built before the layout existed has none, and then everything is drawn too: run `python tools/build.py <any room>` to write it. A layout written before windows were in it has none, and then other rooms' outside walls don't show through windows: build any room again.
- The dev shot and the desktop window work out the view from their own camera, so a shot from anywhere shows what you would see there. The dev shot prints a `SHOT` line with the draw calls and the rooms drawn.

**Rooms that rest.** A room that isn't drawn, and that your eye and hands are not in or next to, rests: its holdables and buttons stop their work each frame. They start again the moment you come near or the room comes into view, in the same frame, so nothing you look at has been resting. Rooms go to rest one a frame, so that is never a slow frame either. A thing you have moved never rests: a rag you carry out of the kitchen goes on following your hand when the kitchen rests. A thing in flight wakes the room it is in and the room it is about to fly into, so a button struck by something thrown works even where nobody is near. A loose thing set moving in a resting room wakes itself: its body is told it is asleep while its room rests, and the body says when anything sets it moving. Behaviours keep running everywhere, because some keep time: a record playing, a tap left running, a clock. Water and vessels keep running too.

`python -m unittest discover tools` checks the layout (`HouseLayout`), and `godot/tests/test_house.gd` (`_room_view`) checks that a far room is not drawn, that a room behind a door is drawn once the door opens, that a room out of view is put away after half a second, that other rooms' outside walls show through windows, that a room is awake in the first frame it is drawn, that a resting room wakes when a hand comes in, that a room over or under a window's room does not show through the window, and that the kitchen's rag carried to the front hall stays drawn, follows the hand, and is drawn with the front hall once dropped there. The garage's own test throws the tape measure at the door button while nobody is in the garage.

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
| 14 `MOVING` | drawers, wheels, hanging lamps, pictures on their nails | hands, loose things |
| 16 `HINGED` | doors, lids and cupboard doors on hinges | loose things. Not hands: a door turns out of a hand's way itself. A latched one is on `HAND_WORLD` too |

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

`tv.gd` is the worked example for fingertip buttons and shared knobs. `record_player.gd` shows how a behaviour passes a sleeve or disc from a pocket to the shared Grabber. The interaction tests exercise both behaviours.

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
- To log pose heights, frame times and media filenames, pass `-- --diagnostics` on PC or put an empty file named `diagnostics` beside the Quest's episodes folder and restart. On Quest, read the log with `adb logcat -s godot`. Remove the marker and restart when finished. Review logs for personal details before sharing them.
- With diagnostics on, a `POSE` line every second gives head height, hand heights and frame rate, and where the frame went: `slowest_ms` (the slowest frame that second), `physics_ms` (a physics step), `draws` (draw calls), `rooms` (how many rooms are drawn) and `awake` (how many are not resting). If the frame rate drops, the one that grew is the place to look.
