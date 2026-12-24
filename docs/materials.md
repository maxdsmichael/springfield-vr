# What things are made of

On the PC, wood has a grain, mugs have a glaze and steel is brushed. The Quest draws the same models in plain colours. The colours still come from the specs ([style.md](style.md)). This page adds only what you see from close by.

## How it works

1. `rooms/stuff.json` lists the **stuffs**: oak, china, brass, carpet and so on. Each one names a drawn pattern and some numbers.
2. `tools/stuff_tiles/` draws the patterns. They are made from numbers, in Python. There are no photographs.
3. `tools/stuff.py` copies every built room to `godot/generated/pc_detail/rooms/`. It skips a room where nothing changed. It finds each separate piece of a part: a leg, a seat, a rail. It lays the grain along the longest side of the piece and cuts every piece from another place in the wood. It writes that into the corners of the copy.
4. `godot/lib/pc_stuff.gd` shows it, with `godot/shaders/pc_stuff.gdshaderinc`.

`tools/build.py` does step 2 and 3 for you.

## Give a part another stuff

See what a room has now:

    python tools/stuff.py --list kitchen

Then write what differs in `rooms/<room>/stuff.json`:

    {
     "table": "pine",
     "chair *": {"#994F00": "leather", "*": "pine"},
     "door frame": "painted_wood/y"
    }

- The name on the left is a part, or a pattern with `*`. A part's own name goes before a pattern. The first pattern that fits is used.
- A part with more than one paint can have a stuff for each colour. You can also use the name of the paint, as `--list` shows it.
- `/x`, `/y` or `/z` turns the grain along that side of the part. Here y is up and z is towards the south.

What a room does not say comes from `rooms/stuff.json`: first `paints` (the name of the paint), then `matter` (the `material` in the room's spec), then `kinds_of_part`.

The furniture that is drawn for the PC (`tools/blender/make_pc_fittings.py`) has its list in `rooms/stuff-fittings.json`.

Run `python tools/stuff.py <room>` and open the project again.

## Moe's bar

The bar comes from one large model in which the light is painted into the colours. That copy is for the Quest. For the PC `tools/blender/tavern.py` writes a second file, `tavern.glb`, with the plain colours and the name of each thing in the model. `rooms/stuff-tavern.json` says what each thing is made of, by that name. The PC lights this copy with the lamps of the room. Lamps, signs and the coloured panes keep their glow.

## Things made in code

The town, the instruments and the street furniture are drawn by scripts. A table beside the colours says what each colour is painted on:

    const MADE := {OAK: "oak", BRASS: "brass", INK: "iron"}

    var b := Solids.new()
    b.made = MADE          # before you draw anything
    b.box(...)

- It works with `town/exteriors/batch.gd`, `town/exteriors/solids.gd` and `town/streetscape/mesh_builder.gd`.
- A darker or lighter shade of a colour counts as that colour. A colour that is not in the table stays plain.
- A box, a rod, a lathe and a tube find their own grain. Each one is a new piece of wood.
- A single face keeps its place in the frame, so many faces make one thing. Write `"oak/y"` if the grain runs up.
- With `MeshBuilder`, call `piece()` after a shape of your own quads.
- Does one colour stand for two things? Draw the second one with another table.

Three things find their own pattern and need no table:

- **Lawns, walks and verges** read the grass and the concrete by their place in the town. The blades stay small, near and far.
- **Floors** of wood, tile and carpet are drawn in `pc_floor.gdshader`. The planks in the picture and the grain run the same way.
- **Arbours and boards among the plants** show sawn wood where `town/flora/growth.gd` marks them `SAWN`. Leaves and stems stay plain.

A behaviour that makes a mesh in one paint calls `Stuff.whole(part, "oak/y")`. A behaviour that changes a colour during play calls `Stuff.follow(paint, colour)`.

`godot/tests/town/materials.gd` checks the tables.

## The numbers of a stuff

| Name | What it does |
|---|---|
| `tile`, `size` | the pattern, and how many metres one sheet of it covers, along and across the grain |
| `end` | the pattern on a sawn end |
| `relief` | how deep the pattern is, 1 as drawn |
| `tone` | how much the pattern lightens and darkens the colour |
| `hue` | how much the dark grain keeps the colour of the paint, 0 to 1 |
| `toss` | how much one piece differs from the next |
| `boards` | the width of a board in metres, for a wall that is modelled in one piece |
| `rough`, `gloss` | how dull it is, and how much the pattern changes that |
| `specular`, `metal`, `coat` | highlights from the lamps, bare metal, a layer of lacquer |
| `polish` | how much it mirrors the window and the ceiling |
| `sheen` | the soft light on the edge of cloth |

## Rules

- **Fine and crisp, never blotchy.** A pattern is lines, pores, threads or tooth. A soft cloud as wide as a hand looks like paper that got wet.
- **Draw to size.** Heights are in metres. A thread is about half a millimetre, a pore of oak a tenth.
- **Low contrast.** From two metres a thing has its plain colour from the spec. The pattern is a reward for coming close.
- **Even on average.** A pattern must not make a thing lighter or darker.
- **Polished things stay clean.** Glazed clay and enamel have no visible pattern in their gloss. They are drawn deeper, with a small `relief`, because the picture cannot hold such shallow slopes.
- **Nothing glitters from across the room.** The shader makes lacquer duller on a round edge that is only a few pixels wide. It cannot help a lacquered line three pixels wide. Give such a line a stuff without `coat`, and make edges round over their whole width.
- **`plain` stays the first stuff.** The shaders read number 0 as "nothing to see".
- **Few stuffs.** Use one that exists before you add one. Each new pattern is 1.3 MB on the graphics card.
