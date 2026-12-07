# Placing things by hand

You don't have to type coordinates. Build the room, move things in Blender with the mouse, and one command writes the new places into the room's spec.

The spec is still the source of truth (decision D1). Blender is only a way to edit it. The `.blend` file is never committed, and the next build replaces it.

## The loop

```
python tools/build.py <room>      makes out/rooms/<room>/room.blend
                                  open it in Blender, move things, save (Ctrl+S)
python tools/pull.py <room>       writes what you moved into rooms/<room>/spec.json
python tools/build.py <room>      rebuilds from the spec, and checks sizes and shots
```

You can't leave a thing stuck through another. The build checks every loose thing against every solid thing, and fails with a line like `revolver passes through dresser west drawer 2`. A thing in a drawer is also tried with the drawer pulled out. Touching is fine.

`pull.py` prints one line for each thing it changed, and one for each thing it had to leave alone. It rewrites only the numbers that changed, so `git diff` shows exactly what you did. Running it twice does no harm.

## In Blender

- The ceiling is drawn as wires, so you can look down into the room.
- Walls, floors, doors and cupboards can't be selected. They are built from sizes; change those in the spec.
- Click a prop and press **G** to move it. **G** then **Z** moves it straight up or down. **G** then **Shift+Z** slides it along the floor.
- **R** then **Z** turns it about the upright axis.
- **S** makes it bigger or smaller.
- To put a thing exactly on a surface, turn on snapping (the magnet, set to Face) and drag it there.
- The game's textures are in this file. Don't share it, and don't post screenshots of it (rule 1 in [CONTRIBUTING.md](../CONTRIBUTING.md)).

## What a pull can carry

| You did this in Blender | The spec gets |
|---|---|
| Moved a prop | a new `at` |
| Moved a prop along the wall it is `flush` to | a new `at`, still `flush` |
| Moved a prop off its wall | `x` and `y` in place of `flush` |
| Turned a prop about the upright axis | a new `rot` |
| Scaled a prop evenly | a new `fit` |
| Moved a prop that has doors, knobs or other parts | a new `at`, and every point of its parts moved with it |
| Moved or stretched a box (`boxes`) | a new `box` |

What it can't carry, because a spec can't say it:

- **A tilt.** Props only turn about the upright axis. A thing that should lie down is modelled lying down, as the revolver is.
- **A stretch along one axis of a prop.** Change its `fit` in the spec.
- **Turning or resizing a prop that has parts.** Its doors and knobs are measured in the room, so move it, or change the numbers in the spec.
- **Anything new.** A thing must be in the spec before it is in the room. Add it with a rough place, build, then move it. The example below does this.
- **Things that lie on what you moved.** Moving a table doesn't move the cup on it. Select both and move them together.

## Example: a revolver in Homer's dresser

This is how the revolver in `rooms/parents-bedroom` was placed.

1. **A model.** `models/revolver.glb`, listed in `models/models.json` with its licence. This one is drawn by a script (`tools/blender/make_revolver.py`); a CC0 or CC BY model from elsewhere works the same way.
2. **A rough entry in the spec**, anywhere easy to find. This puts it 0.9 m up, above the dresser:

   ```json
   {"name": "revolver", "tag": "grabbable", "material": "metal",
    "source": {"model": "revolver"}, "fit": {"x": 0.21}, "colour": "#8E9499",
    "at": {"x": 1.7, "y": 0.25, "z": {"bottom": 0.9}}}
   ```

3. **Build:** `python tools/build.py parents-bedroom`.
4. **Move it.** Open `out/rooms/parents-bedroom/room.blend`. Click the revolver. **G**, **Z**, and bring it down onto the bottom of the dresser's second drawer. **R**, **Z**, and turn it a little, so it looks dropped in and not laid out. Save.
5. **Pull:** `python tools/pull.py parents-bedroom` prints

   ```
   revolver: rot 25, at {"x": 1.709, "y": 0.269, "z": {"bottom": 0.369}}
   ```

6. **Build again.** A loose thing lying in a drawer when the room loads rides out with it, so nothing more is needed: no code, and nothing in the spec says "in the drawer".
7. **Look at it** without a headset. This opens only that drawer and takes a picture from above it:

   ```
   godot --xr-mode off --path godot -- --shot C:/somewhere/drawer.png --eye 1.75,-4.25,3.75 --look 1.72,-4.8,3.1 --open --only "dresser west drawer 2"
   ```

   Points are in house coordinates: the room's `offset` added to room metres.
8. **Finish it** like any change to a room: a size range in the spec's `checks`, a line in the room's sheet, and a check in the room's test (`godot/tests/rooms/parents-bedroom.gd`) that it rides out with its drawer.

A person and a coding agent can take turns on the same room. Both end up editing the same spec, so neither undoes the other.
