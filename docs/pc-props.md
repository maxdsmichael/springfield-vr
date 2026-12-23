# Props drawn for the PC

The Quest shows light models. The PC can show more, so it has its own drawings of the props: round curves, soft edges
that catch the light, real thickness, and the small parts that show how a thing is made.

A drawing is a short Python function in `tools/blender/pc_props/`. The build runs it in Blender and puts the result in
the PC's copy of the room. No model file is added to the repository. The old model still gives the size, the grips, the
collision, the weight and the paints. So a hand, a game script and the Quest notice nothing.

## Commands

| What you want | Command |
|---|---|
| See a prop before and after | `python tools/pc_props.py preview trash_can kitchen/fridge` |
| See only the old shape | `python tools/pc_props.py preview --old wrench` |
| Look closely at one spot (x, y, z and how far around it, in millimetres) | `python tools/pc_props.py preview wrench --near 0,20,5,15` |
| Check a drawing in every room that uses it | `python tools/pc_props.py check trash_can` |
| Read the sizes and the paints of the old shape's pieces, in millimetres | `python tools/pc_props.py parts dishwasher` |
| See which rooms use a model, and how | `python tools/pc_props.py uses trash_can` |
| Put the drawings in the game | `python tools/pc_props.py bake garage` |

The pictures are in `out/pc_props/`. The top row is the old shape, and the next row is the new one, from the same four
sides. A prop with a door or a lid is also shown without its moving parts. **Bright red is the back of a face.** The
game does not show it, so there is a hole at that place.

## A drawing

```python
@draw('trash_can')
def trash_can(p: Prop):
    """A galvanised can: pressed ribs, a rolled rim and two wire handles."""
    p.turn((0, 0, 0), soft([(0, 0), (150, 0), (170, 300), (166, 300), (147, 6), (0, 6)], 3), '#9DA6AE')
    p.tube(curve([(-30, -168, 250), (-28, -190, 245), (28, -190, 245), (30, -168, 250)]), 4, ('#C9CDD2', 'chrome'))
```

- **Name.** A model of `models/models.json`: then the drawing is in that model's own frame, and it serves every room
  that uses the model. Or `room/part`, for one prop of one room, in that part's own frame. `room/part` wins. Several
  names can share one function.
- **Measures** are millimetres. z is up. `p.lo`, `p.hi`, `p.size` and `p.mid` are the box of the old shape.
- **Paints.** A colour of the old model (`'#9DA6AE'`, see `p.paints`) stays the paint of the room, so a room that gives
  the prop another colour still does. A new colour names its stuff too: `('#C9CDD2', 'chrome')`. The stuffs are in
  `rooms/stuff.json`. Some old paints have no colour in their name, such as `cap moving oven door` on the closed back of
  that door. `('old', 4)` is the paint of surface 4 of the old part.
- **The prop's entry** in the room is `p.prop`. A model that a room paints in one colour has `'colour' in p.prop`. Use
  that when the painted one is another kind of thing, such as a child's ball made from the bowling ball.
- **Stretched props.** `p.scale` says how much bigger the room shows the model along each axis.
- **Turned props.** A prop that stands at an angle in its room is easier to draw straight:
  `lo, hi = p.stand(turn=turned(z=30))` turns everything that comes after it, and answers the old box in that frame.

`tools/blender/pc_props/kit.py` lists everything a drawing can use: `box`, `turn` (the lathe), `ball`, `tube`, `slab` (a
plate cut along an outline), `stack` (a body whose outline changes with the height), `sheet` (cloth, paper, a leaf),
`loft`, `cushion`, `seam`, `screw`,
`text`, `cut` (bores and openings), `melt` (one soft body, such as a toy animal), and `soft`, `curve`, `arc` and `oblong`
for the lines. `keep`, `smooth` and `bevel` start from the old shape.

## Doors, lids and handsets

Draw the whole prop, with its moving parts in their place. Each shape goes to the part that it lies on: a hinge on the
door moves with the door. When that guess is wrong, say it before the shape: `p.moving = 'door'` for the part with
"door" in its name, `p.moving = ''` for the prop itself, and `p.moving = None` to let the kit guess again. An opening
needs an inside. The last row of the picture shows it.

## Style

The goal is a modern cartoon game: simple, clean and solid, and good to look at from 20 cm away in a headset.

- **Outline first.** Someone must know the thing from its shadow. Keep the chunky, friendly shape that the old prop has,
  and make it rounder and clearer. Do not make it realistic, thin or busy.
- **No corners in a curve.** A circle, a tube and a shoulder look round. The kit picks enough sides if you do not say `n`.
- **No knife edges.** Every edge has a small radius that catches the light: 0.5 to 1 mm on sheet metal and paper card,
  1 to 3 mm on plastic, china and wood, 5 mm and more on cushions.
- **Real thickness.** A cup has a wall and a rim, a lampshade has an inside, a cloth has a hem, a plate has a foot.
- **Show how it is made.** Pick the three to six details that belong to this thing: a seam, a rolled rim, feet, screws,
  a hinge, a knob with a pointer, slots that are really cut, a cable with its grip, piping, stitches, a joint in the wood.
- **Big, medium, small.** One large shape, two or three medium ones, a few small ones. Leave large calm surfaces.
- **Few clean colours.** The old paints, and at most two or three new ones. No dirt, no rust, no scratches, no noise.
  The game adds the pattern of the stuff (wood grain, weave, brushed metal) by itself.
- **No trade names,** and no words that the old prop does not have.

The TV, the stereo, the beds and the toaster were drawn earlier in `tools/blender/make_pc_fittings.py`. They set the level.

## Rules

1. **Same size.** The new shape fills the old box, within a few millimetres. Handles, spouts, knobs, holes and hinges
   stay at their place, because hands and scripts use them.
2. **Same inside.** A cup, a pot or a basin keeps the shape of its inside. The water in it was measured there.
3. **Our own shapes.** Draw from how the real thing is made. Never copy points of a game model into a drawing.
4. **Letters and pictures** stay. Use `p.keep('#colour')` for a printed face, or `p.text` for the same words.
5. **Not too much.** `check` says when a drawing has more triangles than its size needs.
6. **Scripts that build a shape themselves** win over a drawing. A prop whose script cuts a hole in it when the game
   starts keeps that shape, and the log says so. Draw the shape with its hole and set `p.over_code = True` to show the
   drawing instead.
7. **Room for what moves.** The racks of an oven or a dishwasher come out right over the open door. The inside of such a door
   lies no further in than the old one did, so sink a liner or a soap box into it.

## Parts that a game script builds

Some parts are not models. A script builds them from boxes, rods and balls when the game starts: a plug, a record, the
seats of a car. The tools for these are different:

- `godot/lib/soft_shapes.gd` rounds every plain box, rod and ball on the PC. The scripts ask for nothing.
- A part that needs a real shape has a drawing in `godot/lib/pc_shapes/`. There is one file for each family of things.
  `cords.gd` is the short example, and `drawn.gd` has the helpers.

```gdscript
if Settings.pc_detail:
	load("res://lib/pc_shapes/cords.gd").plug(look, cord_color)
```

- **Load it only on the PC.** Use `load()` behind the check, never `preload()`. Then the Quest does not read the file.
- **The script keeps its part.** `dress(part, "steel")` gives an existing part a new shape. Its name, place, pivot, paint
  and collision stay, so the script can move, hide or tint it as before.
- **Draw it at the start, once.** Copies share one mesh. Nothing is drawn during play.
- **A thing in a town file** is drawn in that file, with the same tools (`godot/town/exteriors/solids.gd` and `batch.gd`).
  See "Things made in code" in [materials.md](materials.md).
