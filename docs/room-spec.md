# Room spec format

Each room is one file, `rooms/<room>/spec.json`. The build reads only this file, so everything about a room lives here. `tools/validate.py` enforces this format strictly and names any unknown key. `rooms/tv-room/spec.json` is a complete example.

## Coordinates

Metres. The origin is the room's **inside south-west corner at floor level**. **x runs east, y north, z up.** Walls are named by the side they're on: `north`, `south`, `east`, `west`.

## Top level

| Key | Required | Meaning |
|---|---|---|
| `room` | yes | the folder name, e.g. `"tv-room"` |
| `about` | | a sentence for readers |
| `pc_meshes` | | Optional map from a prop or moving part to a drawing in `models/pc_fittings.glb`. For instance, `"tv screen": "glass"` keeps the moving screen and its picture. The drawing uses the part's local origin. On either car, `"washer-tank"` adds the bottle, level and cap inside the car's own frame. The painted body and its dirt stay in place. In the kitchen, `"toaster"` and `"toast-lever"` keep the original push target, with a dial on the case and a lift on the lever. |
| `pc_edges_mm` | | Optional map from prop name to edge radius in millimetres. Blender rounds suitable solid corners on a separate PC copy. Trim, doors and fitted cabinets get a small radius too. Thin faces keep their shape. A prop with its own [drawing](pc-props.md) takes that instead. |
| `size` | yes | `[width east-west, depth north-south]` of the inside of the room |
| `ceiling` | yes | ceiling height |
| `wall_thickness` | yes | usually `0.12` |
| `skirting` | yes | `{"height": 0.10, "depth": 0.015}` |
| `offset` | | `[x, y]`: where the room's south-west corner is in the house. Default `[0, 0]`. A third number is the height of its floor, for a room on another floor: upstairs is `2.74`, the basement `-2.74` |
| `colours` | yes | `wall`, `skirting`, `floor`, `ceiling`, `sky` (through windows), `beyond` (the placeholder behind arches), as `#RRGGBB`. Add `floor2` with `floor_tiles`, `cabinet`, `kick`, `door`, `knob` with `cupboards`, `door`, `knob` with a door in a doorway, and `railing` with `railings`. `threshold` paints the floor through the wall of an open opening (default `floor`). An outdoor room's windows need `trim` |
| `floor_surface` | | What the floor is made of: `carpet`, `concrete`, `ceramic`... It sets what hands, loose objects and the skateboard's wheels hear on it and on its thresholds, how the room echoes, and what the PC version draws: planks on wood, a nap on carpet. Defaults to wood, so say it for every other floor. Outdoors the doorsills are always concrete. |
| `wall_surface` | | Wall finish used for room reflections. Defaults to painted plaster. Use a surface such as `ceramic` for tile. Furnishings in front of the wall contribute their own materials. |
| `floor_tiles` | | tile size for a chequered floor in `floor` and `floor2` |
| `floor_joints` | | `{"x": [...], "y": [...], "width": 0.014, "apron": 0.14}`: poured-concrete saw-cut expansion joints in `joint` and an optional south doorway apron in `apron` across a monolithic `floor` slab |
| `floor_picture` | | a picture laid across the whole floor, its top edge north: a patterned carpet. A file in the room folder, drawn by a script of ours (`tools/draw_rumpus_carpet.py`). Never the game's or the show's own |
| `openings` | yes | windows, arches and square openings, and doors in them, below |
| `stairs` | | flights of stairs going up from this room, below |
| `floor_holes` | | `[[[x, y], [x, y]], ...]`: rectangles left out of the floor, where stairs come up from the room below |
| `textures` | | redrawn pictures, below |
| `props` | yes | furniture and everything else, below |
| `boxes`, `cupboards`, `railings` | | built-in furniture drawn from sizes, below |
| `outdoors` | | the room is outside: a porch or a yard, below |
| `cameras` | yes | the fixed comparison shots, below |
| `checks` | yes | real-world size ranges, below |

Colours come from [style.md](style.md). Don't invent new ones for a single room.

Use `surface` on a prop, part, fitted box or flight of stairs to set its impact sound. It takes a material name such as `wood`, `metal`, `glass` or `cloth`, or one of `concrete`, `carpet` and `grass`. Tiles use `ceramic`. A part inherits the prop's surface unless it has its own. Use `material` to set the weight and bounce of a loose object as well.

## Openings

```json
{"name": "window", "wall": "north", "type": "window", "from": 0.9, "width": 1.7, "sill": 0.8, "height": 1.4}
{"name": "kitchen arch", "wall": "east", "type": "arch", "from": 3.3, "width": 1.2, "height": 2.1, "open": true}
```

`from` is the distance along the wall from its west end (north and south walls) or its south end (east and west walls). A window shows sky behind it. An arch has a half-round top. `"type": "square"` is an opening with a flat top, as wide as you like: a stairwell, a garage door. Until the room beyond it is built, an arch or a square opening shows a plain alcove; set `"open": true` once the next room exists. The alcove reaches 1.5 m past the wall, so where another room's wall stands right behind it, or for a door to a yard that isn't built, give the opening `"backdrop": "<colour>"` instead: a flat panel in that colour (`"sky"`, say) just inside this room's own wall, with nothing beyond. An open opening must meet one of the same type, width and height in the room beyond, through the two walls; `tools/validate.py` says so if it doesn't.

An arch or a square opening can have a `sill` too: a doorway up a step, its floor that far above this room's floor. The wall below it stays, and the floor through the wall is at the sill. It must meet the room beyond at that room's floor. The front porch's front door has one: the porch's lawn is two steps below the hall.

Each room lays the floor through its own wall. Outside a shut door you would see a strip of the room's floor, so a yard can lay it all: `"threshold": "through"` on the yard's opening and `"threshold": "beyond"` on the room's. The back door does this.

`"frame": {"colour": "trim", "clear": [0.976, 1.35, 1.997], "leaf": 0.045}` on an open arch draws the frame on this side of it when the door is a prop of the room beyond. It has a casing on this face of the wall, a lining through both walls, and a stop and a sill board at the end of the lining. `clear` is what that door leaves free: its width, how high its round head begins, and its height. `leaf` is how far into that room the shut door hangs, in metres from its wall. An opening with a `"door"` makes its own frame.

`"shutter": "<prop>"` on an open square opening says the opening leads straight outdoors, with no other room's wall behind it, and that a prop of this room shuts it: the garage's roll-up door. The yard whose ground lies outside it (its floor or one of its `also` rectangles) becomes the room next door. The prop's behaviour must have `shut()`, true when nothing can be seen through the opening, and `prop`: while it is shut, neither side draws the other, only the door itself, and the far side rests. Whether the body can pass is the behaviour's business (`godot/behaviours/garage_door.gd` stands a block in the doorway). Sound does not know about it: it passes as through an open arch.

### Doors

```json
{"name": "bathroom", "wall": "south", "type": "square", "from": 1.0, "width": 0.82, "height": 2.03, "open": true,
 "door": {"hinge": "west", "opens": "in", "max": 100, "start": 0, "lock": true}}
```

`"door"` on a `square` or an `arch` opening hangs a real door in it. A square opening gets a flat-topped door, an arch a round-topped one. A square door without front door fittings can use `"steel": true` for a metal slab with riveted straps on both faces, like the shelter door. The build makes:

- **A frame**: a casing 7 cm wide round the opening on both faces of the wall, and a lining inside it, in the room's `skirting` colour.
- **The door**, on a hinge (docs/interactions.md, "Doors"), in the `door` colour. It sits flush with the face it opens toward, so it swings clear of its frame.
- **A round knob on each face**, 0.95 m up, 6.5 cm from its free edge, in the `knob` colour. A hand takes the door by a knob, or by its free edge while it stands open.
- **With `"lock": true`, a thumb-turn** 15 cm above the knob on this room's side: upright is open, a quarter turn is locked. A locked door that is shut stays shut. Use it for the front door's deadbolt and the bathrooms.

| Key | Meaning |
|---|---|
| `hinge` | the end of the opening it hangs from: `west` or `east` on a north or south wall, `south` or `north` on an east or west wall |
| `opens` | `in` (default): it swings into this room. `out`: into the room beyond |
| `max` | how far it opens, in degrees. Default 100, at most 160, where it would meet the wall |
| `start` | how far open it stands at the start and after "Tidy the house", in degrees. Default 0, shut |
| `lock` | `true` for a thumb-turn lock on this room's side |
| `colour`, `knob`, `frame` | which of the room's `colours` to paint the door, its knobs and its frame. Default `door`, `knob`, `skirting` |
| `frame_beyond` | Casing colour on the other face of the wall |
| `plate` | Colour of a tall metal knob plate. This moves both knobs 10.6 cm in from the free edge. |
| `peephole` | Height of the eye opening in metres. An inward opening entrance gets a plain leaf, a tapered sightline and one-way glass above the knocker. |
| `entrance` | `true` for the way into the house: the front door. The player opens it himself, so a setting that swings every door open leaves it shut (`Door.entrance`). Its frame's lining is in `frame_beyond`, and it gets a sill board across the doorway on the outside |

The door belongs to the room whose spec declares it, and "this room's side" is that room's. The room beyond keeps a plain opening of the same size, without a `door`; `tools/validate.py` checks the two match. A door that opens `out` swings into the room beyond, so keep the floor there clear of props. The doorway runs through both rooms' walls, which stand back to back, and the frame lines all of it. Until the room beyond is built, the door opens onto the plain alcove, and `open` means what it always does: the door doesn't change it.

Names: an opening called `bathroom` makes `bathroom frame`, the door itself `bathroom door`, its knobs `bathroom knob` and `bathroom knob beyond`, and `bathroom lock`. So call the opening for the room beyond, as the example does: an opening called `bathroom door` would make a door called `bathroom door door`. The gym's is called `gym`, so its door is `gym door`. A room test finds it with `t._holdable("bathroom door", "<your room>")`; it is a `Door` (docs/interactions.md, "Doors").

## Stairs

```json
"stairs": [{"name": "stairs", "box": [[1.2, 1.08], [2.4, 3.96]], "up": "north", "rise": 2.74, "steps": 13}]
```

One straight flight. `box` is its footprint on this room's floor, `[[x, y], [x, y]]`. `up` is the wall it climbs toward. `rise` is how high it climbs: `2.74` reaches the floor above. `steps` is how many risers it has, about one for every 0.2 m of rise. The last riser lands on the floor above, so a flight of 13 has 12 treads. `colour` paints the whole flight in one of the room's colours: the porch's concrete front steps.

The build makes three things from this:

- **The steps**: a solid block you see, and that hands and dropped things feel. Treads in the `floor` colour, risers in `skirting`, the sides in `wall`.
- **The slope**: an unseen ramp over the noses of the steps, which only the body feels. Push the stick at the flight and you glide up it ([decision R7](decisions.md)). It may be no steeper than 42 degrees; `tools/validate.py` says so if it is.
- **The hole**: for a flight that rises higher than the ceiling, this room's ceiling is left open over the whole footprint, and lined up to the floor above. A few steps up to a platform (the gym's) leave the ceiling whole.

The room above needs the same rectangle in its own `floor_holes`, in its own coordinates, and an opening to walk out through at the top. `rooms/front-hall` and `rooms/stairwell` are the worked example. For stairs down to a basement, put the flight in the basement's spec and the hole in the floor of the room above it. The ground the app lays under the whole house, level with the ground floor, is left open over such a flight, so the body can walk down it. `rooms/kitchen-hallway` and `rooms/basement` are the worked example. The hole needs to be long enough for a head: about 2.7 m of a flight that drops 2.74 m.

Not built yet: handrails and banisters, a turn or a landing part way up, and steps you can see between.

## Outdoors

For a sunken courtyard in the PC town, use `"outdoors": {"sky": "town", "walls": ["west", "east", "north"]}`. The floor stays inside the room and the town supplies the sky. The garden steps at 744 also have an opening in the town lawn and ground.

```json
"outdoors": {"walls": ["north"], "sky": "textures/sky.png", "radius": 25,
             "view": [[-1.5, -8.4], [11.78, 8.0]],
             "house": [[[-0.24, 8.0], [10.52, 20.5]]],
             "roofs": [{"name": "roof", "box": [[-0.64, 7.6], [12.12, 16.4]], "eave": 5.64, "ridge": 9.4, "colour": "roof"}]}
```

A room outside the house: a porch, a yard. `rooms/front-porch` is the example. It has no ceiling and no skirting. Of its four walls only those in `walls` are built: the house's own walls, seen from outside. `ceiling` is how high they stand.

- **The ground** is the room's `floor` colour, out to the sky all round, except where the house stands: `house` lists those rectangles, in this room's metres. It has one edge, round the house, so no ink lines cross the lawn.
- **The sky** is half a ball, `radius` metres round the room's middle, painted inside with the picture `sky` (in the room's folder; `tools/draw_sky.py` draws the porch's). It is drawn unlit, has no outline and no collision. Put the picture's sky colour the same as the app's background, `#8FC9F0`, and no seam shows.
- **Windows** in its walls are the house's windows seen from outside: a frame and sill in the room's `trim` colour, round a clear hole. Give each the same place and size as the window of the room behind it, so the two holes meet. Then the glass is clear both ways: from outside you see into the room, and from inside you see the yard. The rooms' own sky panels out there would stand in the yard, so the app hides them. Where no room's window stands right behind one (the porch's landing window: the stairwell's wall is a metre further back), the build puts glass in the room's `sky` colour at the back of the hole instead, and you don't see in. The build checks the other rooms automatically. Use `"divided": true` on the front or back for a crossed sash. On the front, `"bay": 0.46` projects the three outer lights by 46 cm under a dome in the `hood` colour. Keep the inner opening aligned to its room.
- **View**: where an eye can be, `[[x, y], [x, y]]` in this room's metres: the room and more, but not past the house walls in `walls`. You walk only on the room's own floor, but a head leans out over its edge, and a dev shot stands in the street. This is the room's box for drawing only what can be seen (godot/lib/room_view.gd): from outside every room's box, every room is drawn. Leave it out and it is the room itself.
- **Roofs**: each is a gable roof over `box`, `[[x, y], [x, y]]`: two slopes from `eave` height at its south and north edges up to a ridge along its middle at `ridge` height, closed at both ends. In `colour`; the ends are the room's `wall` colour, or `ends`. A roof is solid to hands and drawn whenever its yard is, so no part of it may reach into a room; `tools/validate.py` says so if it does. Where a low roof runs into the house's taller walls, leave that piece out with `cut`: rectangles in the same form as `box`. The roof is closed along the cut, and its slopes stay whole. The rumpus wing leaves space for Bart’s room. The garage uses `"axis": "north"` to face its gable toward the street. The optional `verge` is its overhang in metres. Include it in any cut along the front edge. The optional `loft` gives the width of the square four-light window in the `attic` colour. The rain map follows the same ridge and cuts.
- Everything else is the same: `boxes` for steps, walks and hedges (a box with `"wall": true` is solid to the body), `stairs` up to a front step, props, openings.
- An outdoor room a step or two below the house floor (a third number in `offset` between 0 and -1) has its own ground: the app leaves its safety ground under the house open over it, so you stand on the lawn. The edge of that safety ground, a step high, keeps you in the yard. The porch is `[0, -13.48, -0.34]`: two steps of 17 cm down from the hall.
- **Also**: more of the yard, beside the room's own floor: `"also": [[[x, y], [x, y]], ...]`, rectangles in this room's metres. The app leaves its safety ground open over each, so you walk there on the yard's ground, and an eye there is in the yard, as in `view`. The porch's driveway, east of the lawn and up to the garage door, is two of them. Build what stands there with `boxes`, as anywhere.
- **A slope** rises toward the wall named by `"slope"`, from the low corner's height to the high corner's height. On a fixed prop, `"park": {"slope": "driveway slope", "grade": 0.085}` gives the name of a northbound ramp and the rise per metre already in the model. The builder fits the parts in the measured pose, then rotates the whole assembly onto the ramp.
- **Driveway edges.** The northbound `driveway slope` joins `driveway` at the sidewalk and `driveway apron` at the garage. Its `verges` give `west` and `east` as `[total width, level width]` in metres. The level strip follows the concrete. The rest of the grass curves down to the lawn. Leave at least twice the full rise for this curve. Hands, feet, snow and fallen leaves follow the same surface. Optional `panels` gives the column and row counts for saw cuts in the `joint` colour.
- **Seamless walls & batched boxes**: abutting static architectural wall blocks (`"colour": "wall", "wall": true`) fuse automatically with the room's shell walls so coplanar faces dissolve without fake butt-joint lines. Fixed boxes sharing `"batch": "<group name>"` (all `"wall": true` or all `"decoration": true`) combine into a single mesh (such as multi-tone treehouse wall planks or bolt heads). `"climb": true` marks a fixed handhold rung that hands can grip to climb while the body capsule slides smoothly past; `"decoration": true` marks visual-only trim with no collision shapes.

### Plantings and hammocks

Set `"skyline": true` on a row of foliage beyond the playable yard. These distant crowns use fewer triangles. They have no effect on blowing leaves.

A `plantings` entry gives its `name`, `at` position `[x, y]`, `size` as `[width, depth, foliage height]`, and three `foliage` colours from the room's palette. Add `to` for the far `[x, y]` end of a hedge. Add `bark` and a positive `bottom` to give a tree a swept trunk and raise its multi-lobe crown. A custom tree can give `branches`, a list of paths with knots `[[x, y, z], radius]` measured from its base. Only the timber has collision; smooth organic crowns get an outer cartoon silhouette without internal facet lines.

A `hammocks` entry gives a `name`, two 3D tie points in `ends`, the fabric's `width` and `sag` in metres, a list of `fabric` colours for the stripes and a `rope` colour. Grabbing the middle of the fabric seats you in it.

## Props

```json
{"name": "floor lamp", "tag": "fixed",
 "source": {"game": [[[-10.45, -3.25, 0.9], [-8.98, -2.2, 2.85]]]},
 "fit": {"z": 1.6}, "rot": 301, "at": {"x": 3.45, "y": 0.48}}
```

| Key | Meaning |
|---|---|
| `name` | lower case, digits, spaces and dashes; unique in the room. Becomes the object's name in Blender and Godot |
| `tag` | `fixed` (never moves), `opens` (has moving parts), `moves` (its behaviour moves the whole prop: a light switch's plate), or `grabbable` (can be picked up, carried and thrown: see [interactions.md](interactions.md)). A `boxes` entry can be `grabbable` too |
| `material` | what a `grabbable` prop is made of: `wood` (default), `metal`, `sheet_metal`, `glass`, `ceramic`, `plastic`, `rubber`, `paper` or `cloth`. It sets weight, bounce and grip (`godot/lib/matter.gd`). `sheet_metal` (the kettle grill and its lid) rings out when it lands on anything hard, instead of sounding like what it fell on |
| `mass` | kilograms, when the weight worked out from the material and size is wrong |
| `swattable` | Set to `true` on a grabbable building block in `boxes` so a sweep of an empty hand knocks it over. |
| `has_place` | `true` when a standalone `grabbable` prop hangs on a hook or stands in a home slot (a wrench on a pegboard, sheet music on a piano): released near where it started, it snaps back onto its place |
| `source` | where the geometry comes from. `{"game": [boxes], "min_span": m}`: every loose part of the game house whose centre is inside one of the boxes (game coordinates, `[[low x, y, z], [high x, y, z]]`); `min_span` skips parts smaller than that. Or `{"model": "sofa", "keep": ratio}`: a model from `models/models.json` (`CC0` or `CC BY 4.0`), optionally thinned to that share of its faces. Models with `"coloured": true` in `models/models.json` keep their own multi-material palette unless `"colour"` overrides it |
| `fit` | target size in metres along `x`, `y` and/or `z`, measured before `rot`. One axis keeps proportions; several stretch to each, and any axis not given takes their average scale |
| `rot` | degrees anticlockwise, seen from above |
| `silhouette` | `true` keeps the outer ink outline and skips sharp edge lines. Use it when the triangles of a smooth curved prop leave streaks on its surface. |
| `at` | placement of the prop's bottom centre. `x`, `y` in room metres; `"flush": "<wall>"` pushes it against that wall instead (2 cm short of it for floor-standing things). `z` is `"floor"` (default), `"ceiling"`, `{"bottom": m}` or `{"centre": m}` |
| `colour` | paint the whole prop one colour. Required for models, which have no textures |
| `solid` | `false` for flat things you walk over, like rugs: no body collision |
| `closed` | `true` for a shut, box-like thing (fridge, stove, speaker): hands meet it as one solid box. The exact shape is a hollow shell, and a hand that gets inside one is trapped. Leave it out for anything you reach into. Boxes and cupboard carcasses are always closed |
| `cap` | `"#3A3540"`, on a game prop or a `split` part: close its shell. Planar and gently-curved holes get a flat face in this colour, facing outwards, while coplanar outer/inner ring pairs (a door frame round a window, or a microwave's front rim round its cavity) are bridged as an annulus so the window or cavity stays open. Flat sheets stay sheets, and wild 3D saddle cutouts are skipped rather than stretched into diagonal webs. On a thing you can carry (a `grabbable` prop or a `loose` part), a cap across the bottom, in the plane it stands on, is set 2 mm up into it, so it doesn't flicker with a counter it is put down on. Do not set `cap` on an unsplit vessel you reach into (a mug, pot or barbecue bowl) |
| `behaviour` | the script in `godot/behaviours/` that runs this prop |
| `grow` | `{"box": [[...],[...]], "about": [x,y,z], "by": 1.15}`: enlarge the part of the prop inside the box (room metres, as placed), away from the point `about`. A `by` under 1 shrinks it toward that point. `by` can be `[x, y, z]`, one factor along each axis: `[1, 1, 0.45]` squashes the top of the living room's piano down to a real upright's height and keeps its width. The size checks measure the prop as grown |
| `split` | parts of the prop that become their own objects, below |
| `add` | parts made new, where the game's shape won't do, below |
| `vessel` | it holds water, below. On a prop or on a part |
| `tap` | for a prop whose behaviour is `tap`: where its water comes out and collects, below |
| `note` | a sentence explaining something unusual about this prop |

### Split parts

A behaviour often needs part of a prop as its own object: a knob that turns, a lid that lifts, a screen to draw on. Parts become children of the prop.

```json
"split": [
  {"name": "tv screen", "swatch": [0.38, 0.43], "project": true, "colour": "#28332F"},
  {"name": "moving tv knob top", "box": [[0.565, 2.60, 0.505], [0.635, 2.71, 0.605]]}
]
```

A part takes the faces that match: `box` (room metres, faces wholly inside), `swatch` (the UV spot of the palette colour the faces use), or both. `"any": [{...}, {...}]` takes faces matching any one of several such choices. `"pieces": true` makes the box take whole loose pieces whose centre is inside it instead, for a part that sits among others (the phone's handset lies between the prongs of its cradle). `"pieces": "whole"` takes only pieces that lie wholly inside, and both work with `any` of several boxes. **A part whose name starts with `moving ` is something the app moves**: it gets its own outline, which travels with it, and its own collision for hands. Its origin is its centre, which is the axis a knob turns on. **`hinge` makes a moving part a door or a lid** that hands and thrown things can swing: `"hinge": {"line": [[x,y,z],[x,y,z]], "max": 115}`. `line` is two points on the hinge, in room metres. The part opens by turning counter-clockwise about the line, looking from the second point back to the first (so for a line going up: counter-clockwise seen from above). To open the other way, swap the two points. `max` is how far it opens, in degrees; `min` (default 0) lets it go the other way too. **`knob` makes a moving part a knob** that clicks from position to position when a hand twists it: `"knob": {"axis": [1, 0, 0]}`. `axis` is the direction it turns about, in room axes; `detent` (default 30) is the degrees between positions. `project` lays a picture flat across the part (used for the TV screen), and `colour` repaints it.

A split part can have its own `grow`. This runs after the split and before `cap`. In the china cabinets it draws the two meeting edges apart by a few millimetres without moving the other door or the shelves.

For a sloping panel, give its `hinge` a `tilt` in degrees around the room's east axis. For example, the wagon's rear window leans forward at `-20`. This aligns the face a hand pushes with the glass. The mesh and hinge line stay in their original closed positions.

**`slide` makes a moving part a drawer or a sliding door** that runs in a straight line: `"slide": {"axis": [0, -1, 0], "max": 0.3}`. `axis` is the way it opens, in room axes; `max` is how far, in metres. A hand takes it anywhere on it and it follows the hand along that line only; nearly shut, it closes itself. `inside` (default 0) is how many metres of it, along the axis, are hidden in the furniture while it is shut: hands take only what shows, so a hand on top of a dresser doesn't grab the drawer under it. Hands and loose things feel each loose piece of the part as a box of its own (up to 12 pieces; more, and one box round it all), so a drawer made of a front, two sides, a back and a bottom is open at the top and things can lie in it. A loose thing lying in it when the room loads rides along until a hand takes it out. A sliding closet door is a flat part with a sideways `axis` and `max` about its own width. For drawers in built-in furniture, use `drawers` on a cupboard instead (below).

**`"wheel": true` makes a part of a loose prop a wheel.** Give it to a `split` or an `add` part of a `grabbable` prop: the skateboard's four wheels, the barbecue's two, the snow blower's two. The part turns as far as the ground passes under it. Lift the prop and the wheel runs on for a moment. Outdoors it leaves a track in snow and throws water from a puddle. The axle is the part's thin side, so the wheel must be round and thinner than it is tall. An added one is `"round"` or a `"ring"`, with its `axis` along x or y. Two wheels in line share one track.

**`spin` makes a moving part turn freely about a line**, round and round with no stops: a baby's mobile, a toilet-paper roll, a washer's drum, a globe, a ceiling fan: `"spin": {"axis": [1, 0, 0]}`. `axis` is the line it turns about, in room axes, through the part's middle; give the part a `"pivot": [x, y, z]` (room metres) to put the line through another point. `drag` (default 0.5) is how quickly it slows: spun hard and let go, a 0.5 runs on for about seven seconds, a 2 for about two, a 0.1 for about twenty. `click` is a sound played each time it passes one of twelve ratchet teeth in a turn (`"click": "spin_click"`, the shared one); leave it out for a thing that turns silently. A hand takes it anywhere on it and turns it by moving round the line; let go, it spins on at the hand's speed. A hand or a thrown thing knocking it pushes it round. Parts added after it ride on the prop, not on it, so a wheel's mark is drawn with `mark` on a `round`, and a fixed hub cap in front of it stays still. A part with `"on": "<the spinning part>"` rides on it instead, and is part of it: it turns with it, and a hand takes it, or pushes it round, by that part too (the arm, threads and toys hanging from Maggie's mobile). The gym's wheel is the worked example:

```json
{"name": "moving wheel", "shape": "round", "axis": [1, 0, 0], "box": [[0.07, 2.23, 1.08], [0.1, 2.67, 1.52]], "colour": "#E0672B", "mark": "#F4F1E6",
 "spin": {"axis": [1, 0, 0], "drag": 0.4, "click": "spin_click"}}
```

Three more things a part can be (one of them, or a hinge, a slide, a spin, or a knob):

- **`"loose": true`** makes it a thing of its own that can be picked up and thrown, like a `grabbable` prop: a plate in the dish rack, a shaker on the stove. Use it with `pieces`. It takes `material` and `mass` like a prop. A loose part of a `grabbable` prop sits in it and rides along until a hand takes it (the pot in the coffee maker). Any other part of a `grabbable` prop (not `loose`, not `moving `) is fixed to it and goes where it goes: a hand that takes it by that part takes the whole thing (the dining room's decanter by its stopper, a candlestick by its candle).
- **`"swings": "down"`** hangs it from the middle of its top, to swing when a hand or a thrown thing strikes it. **`"swings": "up"`** stands it on the middle of its foot, to spring back upright (the plant's leaves). The part must be a `moving ` part. A whole prop can have `swings` too (a ceiling lamp). Three optional keys go with it: `"pivot": [x, y, z]` is the point it turns about, in room metres (a leaf turns where its stalk meets the stem); `"span"` is how far it swings, in degrees (default 70); `"on": "<part name>"` fixes it to another swinging part of the same prop instead of to the room, so the leaves ride on a stem that sways a little itself.
- **`"cloth": "curtain"`** or **`"cloth": "rag"`** replaces it with real cloth of the same size and colour, hung by its top edge. A curtain stays hung. A rag comes off when a hand takes it or something knocks it. The part must be a `moving ` part and a flat upright sheet; its drawn folds are redrawn on the cloth.

Smaller things a part can have:

- **`"button": {"push": [x, y, z]}`** makes a moving part a button a fingertip pushes in. `push` is the way it goes in, in room axes. `travel` is how far, in metres (default 0.012). A long travel makes a lever (the toaster's is 0.04). To swing a handle around a fixed collar, give the part a `pivot` point in room coordinates. Travel is measured at the centre of the handle. The prop's behaviour says what a press does.
- **`"turns": [0, 90]`** inside a `knob` gives it two stops, in degrees either side of where it starts: a tap handle. Between them it turns with the hand, and stays where you leave it. Without `turns` a knob clicks round from position to position.
- **`"ticks": 10`** inside a `knob` with `turns` makes it tick softly each time it passes one of that many even steps between its stops, and buzz the hand a little. It still turns smoothly in between. A volume knob has it.
- **`"on": "<part name>"`** on cloth hangs it on another moving part of the prop, so it goes where that part goes: the rag on the oven door. On any other part (not one that swings) it names a part with a `hinge`, a `slide`, a `spin` or a `knob` listed before it, and the part rides on that one: a knob on a door, a handle on a drawer, a lever blade on a tap hub.
- **`"door"` in a `hinge`** (`"hinge": {"line": ..., "max": 100, "door": 0}`) makes the part a door like a doorway's (`godot/lib/interact/door.gd`): it stops the walking body while shut, clicks when it latches, thumps when slammed, and a hand takes it by a knob or by its free edge while it stands open. Its knobs are parts riding on it with `"on"`. The number is how far open it stands at the start, in degrees. Use it for a door that isn't in a room's wall: the kitchen hallway's basement door stands across the head of the stairs, and its broom closet is built from boxes.
- **`"rail": [[x, y, z], [x, y, z]]`** on a rag is the bar it lies over, as a box in room metres. The rag is folded over the top of that bar and hangs down both sides. Without it, it hangs from its own top edge.
- **`"look": "corn"`** on a curtain prints golden ears and green husks on the cloth. The pattern folds up with the panel.
- **`"look": "coat"` or `"shirt"`** on a rag draws a collar, lapels, buttons and sleeves on the front. A shirt has short cuffs and a narrower body below them. Hold the garment's collar against its peg when you let go to hang it back up.
- **`"vessel": {}`** makes a part or a prop hold water: a cup, a bowl. Its shape is measured from its mesh. If its mouth doesn't face up as the game has it, say which way it faces, in room axes: `{"mouth": [0, 0, -1]}` for a glass standing upside down in a rack.
- **`"cap": "#A1B2C3"`** closes the holes in the part itself, as a prop's `cap` does for a whole prop: for a door the game drew as a hollow tray, whose inside shows from behind once it stands open. Faces of the part that lie in the plane of the new back, back to back with it (a window pane in the bottom of a door's recess), are moved 2 mm in from it, so the two don't flicker. The kitchen's microwave and oven doors have one.
- **`"hole": {"box": [[x, y, z], [x, y, z]], "axis": [x, y, z]}`** cuts an oval hole right through the part: the window in the patio door. The hole fills the box and looks along the axis. The box must pass right through the part.
- **`"remove": true`** throws the matching faces away: the game's own version of something the spec makes better with `add`.

### Added parts

```json
"add": [{"name": "moving stove dial 1", "shape": "round", "axis": [0, -1, 0], "box": [[2.607, 3.990, 0.862], [2.653, 4.018, 0.908]],
         "colour": "#3F8FD9", "mark": "#F4F1E6", "knob": {"axis": [0, 1, 0]}}]
```

A part the game never had, or drew too roughly to use. Keep `add` for simple carpentry or interactive controls (at most 10 added shapes on a `grabbable` prop, 22 on a fixed/opening fixture); model curved or detailed hero props as a `.glb` in `models/` instead of stacking primitives in `spec.json`. On a `grabbable` prop, a plain added part (not a `moving ` part, and nothing a hand or water uses) is joined into the prop itself, so it is carried, lands and is felt as one thing: the kitchen hallway's broom is a game pole with an added head. `shape` is `box`, `ball`, `round` (a short cylinder whose flat face looks along `axis`), `ring` (a round with a hole through it, also looking along `axis`: a towel ring, a toilet seat), or `star` (a flat five-pointed star looking along `axis`, one point up, or north if it lies flat: the stars on Bart's toy box). A ring's `hole` is how much of its width the hole takes, 0.6 if you leave it out. It fills `box`, in room metres, in `colour`. A `round` can have a `mark`: a stripe from its middle to its rim in that colour, so a dial is seen to turn. An added part can be anything a split part can: a `knob`, a `button`, a `hinge`, `loose`.

**A `box` can show one of the game's own pictures** on its front, taken from your game files when the room is built (nothing of the game's goes in the repo):

```json
{"name": "moving picture landscape picture", "shape": "box", "box": [[4.185, 0.029, 1.22], [4.425, 0.032, 1.56]], "colour": "#E8E2D0",
 "game_texture": "picture_landscap", "on": "moving picture landscape"}
```

`game_texture` is the game texture's name, or enough of it to pick it out. The front is the box's thin side that faces the middle of the room, so a panel on any wall faces into the room, upright (a box lying flat shows it on top, its top to the north). The rest of the box keeps `colour`. It shows the part of the texture the game itself shows, the way round the game shows it: half of a sheet of two pictures, a picture stored on its side turned upright, never mirrored. Make the box the shape the game shows the picture, or it is stretched. `crop` shows another part of the texture instead: `[[left, top], [right, bottom]]`, as shares of its width and height from its top-left corner, for one picture out of a sheet of several (the hall's family portrait is the top left of the game's `shelves_simpsonsmaggie`). A picture with different names in the PS3 files and in an FBX export of them takes a list of names, and the first one found is used: `["shelves_simpsonsmaggie", "shelves_simpsons_noesisdupname_017"]`. Without that picture in your game files, the part stays plain `colour` and the build says so. The maths is in `tools/picture_map.py`. To find a picture, open `out/game.blend` in Blender and look through its images.

### Taps

```json
{"name": "sink", "behaviour": "tap",
 "tap": {"spout": [1.875, 4.268, 0.945], "basins": [[[1.547, 4.176, 0.826], [1.919, 4.374, 0.916]]]},
 "split": [{"name": "moving tap hot", "box": [[1.86, 4.38, 0.93], [1.92, 4.43, 0.96]], "knob": {"axis": [0, 0, 1], "turns": [0, 90]}}]}
```

`spout` is the point the water falls from. Each of `basins` is a box-shaped hollow that catches it and drains; add `"round": true` and they are oval instead, the oval that fits the box (a washbasin), and their water is drawn oval. Add `"fills": 45` and the basins have a plug in, as a bath does: a full stream fills them nearly to the brim in about that many seconds (a real tap would take half an hour), they settle just under the brim instead of spilling (half on, they fill slower to the same level), and once the taps are shut the water stays, seeping away only very slowly. The kids' bathroom's tub is the example. The handles are the parts named `moving tap ...`, each a knob with `turns`. A part named `moving spout` with a `hinge` is a spout that swings, and the water comes from wherever it points: give it a `min` below 0 and a `max` above, so it goes both ways from where the game drew it. Turn a handle and water runs into whatever is under the spout: a `vessel`, a basin, or the floor, where it leaves a puddle that dries. All in room metres. How the water works is in [interactions.md](interactions.md).

A bath can also have a drain lever (`rooms/parents-bathroom` has one):

```json
"tap": {"spout": [1.345, 3.62, 0.585], "basins": [[[0.1, 3.32, 0.1], [1.4, 3.92, 0.495]]], "fills": 60, "drain": 0.2}
```

A part named `moving drain ...` with a `knob` that has `turns` is the drain lever, and it needs `fills`: shut, as it starts, the plug is in; turned past halfway, it clunks, gurgles if there is water, and the basins drain, `drain` of their water each second (1 if you leave it out; 0.2 empties a bath in about half a minute). `drain` goes only with a drain lever. Without one, a bath's plug is always in. A bath with an overhead shower head can also set `"shower": [x, y, z]` in `tap` alongside a pull-up `moving shower diverter` (`slide`): pulling the diverter pin up sends the running stream out of the shower head instead of the low tub spout, and shutting both taps lets the pin drop back down.

### Lamps

For a portable light, copy `lantern hanger` and `treehouse lantern` from [the back yard](../rooms/back-yard/spec.json). Keep both at the same x and y. Put the hanger's bottom 0.322 m below the ceiling and the lantern's bottom 0.69 m below it. Keep their sizes so the handle fits the clip. The lantern uses `"tag": "grabbable"`, `"has_place": true` and `"behaviour": "lantern"`. Leave space beside the walking route for its swing.

```json
{"name": "ceiling lamp", "tag": "fixed", "behaviour": "lamp", "source": {"game": [[[-13.8, -0.3, 3.3], [-12.8, 0.7, 3.75]]]}, "fit": {"x": 0.4}, "at": {"x": 1.5, "y": 1.4, "z": "ceiling"},
 "add": [{"name": "moving pull chain", "shape": "ball", "box": [[1.4875, 1.3875, 1.95], [1.5125, 1.4125, 1.975]], "colour": "#C9A43A", "button": {"push": [0, 0, -1], "travel": 0.045}},
         {"name": "moving pull chain cord", "shape": "box", "box": [[1.4985, 1.3985, 1.975], [1.5015, 1.4015, 2.3]], "colour": "#C9A43A"}]}
```

A prop with `"behaviour": "lamp"` lights up and goes out. No new keys: it is all in the part names.

- **What switches it:** every part with a `button`. A push button is an ordinary one. A **pull chain** is a little `ball` with a button pushed down, `"push": [0, 0, -1]`, and a long `travel`, about 0.045: a hand takes the ball and pulls it down, and it springs back. Fingers brushing it move nothing.
- **The chain above the ball** is a part named like the button with ` cord` after it (`moving pull chain` and `moving pull chain cord`), a thin `box` up to the lamp. It goes down with the ball.
- **What glows:** every part with `shade` or `bulb` in its name (`lamp shade`, `moving bulb`). With none, the whole prop glows.
- **A ceiling lamp:** a lamp with `ceiling` in its name is the room's light. It starts on, and switches the whole room's lights, as a light switch does. The room's light switch, if it has one, switches the lamp too, and each follows the other. Any other lamp starts off, and stays as it is when the room goes dark.
- **A lamp outdoors** (the porch light, the back light) is its yard's light, as a ceiling lamp is a room's. It starts on. After dark the yard is a shade darker with it off; by day it changes nothing.
- **A switch in another room:** `"switches": "front-porch"` on a light switch makes it turn that room's lights instead of its own. The porch light's switch is inside, in the front hall, beside the hall's own.

How it works is in [interactions.md](interactions.md). The gym has a floor lamp with a push button and a ceiling lamp with a pull chain. It has no dimmer: the dining room's is the example below.

**A dimmer** in place of a light switch is a prop with `"behaviour": "dimmer"` and one part with a `knob` that has `turns`: `"knob": {"axis": [1, 0, 0], "turns": [0, 180]}`. At 0, where it starts, the lights are full; turned to the other stop, they are off, in four steps between. The dining room has one, on the game's switch plate.

### Trays

A loose tray with `"behaviour": "tea_tray"` carries what stands on it. Nothing else goes in the spec: each loose thing whose foot is on the tray rides along, comes away in the hand and goes back to its place.

### Couches and TVs

A prop with `"behaviour": "couch"` can be sat on. Nothing else goes in the spec: the seats are found from its shape (the low part along its front is the seat). Squeeze a hand on a cushion to sit there. How it works is in [interactions.md](interactions.md), "Sitting".

A TV (`"behaviour": "tv"`) takes two more parts, both optional:

- **`moving tv knob volume`**, a part with a `knob` that has `turns` (and `ticks`): its volume. As the room starts, it plays as recorded. Clockwise to its stop is louder; anticlockwise to its other stop is silent. A record player's `moving record knob volume` is the same.
- **`tv remote`**, a `grabbable` prop or `loose` part anywhere in the same room, lying with its front end at -x and its top flat: its remote control. The TV room's is the `tv_remote` model. The buttons and their words are put on its top by the TV.

```json
{"name": "moving tv knob volume", "shape": "round", "axis": [1, 0, 0], "box": [[0.573, 2.623, 0.314], [0.598, 2.688, 0.379]],
 "colour": "#3F8FD9", "mark": "#F4F1E6", "knob": {"axis": [1, 0, 0], "turns": [-45, 225], "ticks": 10}}
{"name": "tv remote", "tag": "grabbable", "material": "plastic", "source": {"model": "tv_remote"}, "fit": {"x": 0.2}, "at": {"x": 3.66, "y": 0.839, "z": {"bottom": 0.522}}}
```

### Placing a prop by hand

`at`, `rot` and `fit` don't have to be typed. Give a prop a rough place, build, move it in Blender, and `python tools/pull.py <room>` writes where you put it into the spec: see [placing-by-hand.md](placing-by-hand.md).

### Finding a prop in the game house

Open `out/game.blend` (made by the first build) in Blender. Click a piece of the prop and read its location. Turn on Edit Mode and select the prop's vertices to see their range. The box only needs to contain each wanted part's **centre**, so be generous, but don't swallow parts of neighbouring props. If a box catches too much, `tools/build.py` will show it in the shots and the size checks.

## Redrawn textures

```json
"textures": {"picture_bartboat": "textures/sailboat.png"}
```

This replaces every game texture whose name contains the key with a file from the room folder, for a game texture that is wrong or unreadable (a sky panel, a tablecloth's pattern). Make the file with a script in `tools/`. Never commit the game's own texture. Don't redraw the game's pictures and posters as made-up art: the house keeps the game's own. To put one of the game's own pictures where the game has none, use `game_texture` on an added box ("Added parts", above), or take the game's own picture as the prop's `source`.

## Show clips

Clips from the show for a room's easter eggs live next to its spec, in `rooms/<room>/clips.json`, as cues:

```json
{
  "about": "what these are for",
  "phone": [
    {"episode": "S01E03", "seconds": 17.0, "fingerprint": "3yiq...", "note": "Moe's prank call, season 1"}
  ]
}
```

Each list is one group, named for the behaviour that plays it. A cue's place in the list is its slot number, starting at 1. Make a cue with `python tools/media.py cue <episode> <start> <seconds>`, from your own copy. `python tools/media.py clips` finds every cue's start in the player's own episode, cuts the clip, and copies it to the headset as `clips/<room>/<group>/<slot>.ogg`. A player without that episode simply doesn't get that clip, so a behaviour must cope with missing slots.

## Built-in furniture

```json
"boxes": [{"name": "counter top", "box": [[0, 0, 0.88], [2.4, 0.62, 0.92]], "colour": "counter"}],
"cupboards": [{"name": "sink unit", "box": [[0, 0, 0], [1.2, 0.6, 0.88]], "face": "north", "doors": 2}],
"railings": [{"name": "banister", "from": [1.15, 0.05, 0], "to": [1.15, 2.83, 0], "height": 0.9}]
```

`boxes` are plain blocks in a colour from `colours`. A `"tag": "grabbable"` box is a loose thing, and takes `material` and `mass` like a prop: the upstairs hall's folded towels are cloth boxes. A box with `"wall": true` is part of the building: a half wall, a pillar. The body can't lean through it, as it can over furniture. A wall that turns a corner is one box with a `"plan": [[x, y], ...]`: its outline seen from above, corner by corner, with `box` the box round it (`rooms/kitchen-hallway`'s stairwell wall). Two boxes meeting at the corner would show a line where they meet; one shape doesn't, and hands and the body meet its exact shape. `"dots": {"step": 0.075, "size": 0.012, "colour": "#2A100A"}` covers a box's two broad faces with a grid of little squares, `size` across and `step` apart: the holes in a pegboard (`rooms/basement`). They are part of the box's own mesh, so they cost almost nothing to draw. `cupboards` get a carcass, a recessed kick board if they stand on the floor, and `doors` across their `face` side. Each door swings on its own hinge, with no behaviour needed (see [interactions.md](interactions.md)). Give a cupboard `"shelves": n` (`0` for an empty hollow cupboard, `1` or more for interior shelves) to hollow out its carcass behind the doors so hands can reach inside and loose things can stand on its shelves. A cupboard with `"closet": true` is a closet in a wall: no kick board, and its knob at hand height. Build the wall round it from boxes with `"wall": true`.

A cupboard door turns about the outer corner of its hinge edge. So up to a right angle it stays inside its own width of the face: it can't turn into its carcass or into the door beside it. A hollow cupboard has a stile behind each gap between two doors, so you can't see in between them. Three keys fit doors the way a kitchen fitter does, where the plain rule would have them meet something:

- `"swing": 90` is how far its doors open, in degrees (110 if you leave it out). Past 90 a door leans over its neighbour, so use 90 wherever another door, a fridge or an oven door stands beside it.
- `"hinges": ["low", "low", "high", "high"]` says which end each door hangs from: `low` is its west end (its south end on an east or west face). Without it doors pair up, hinges outside. Two doors hung back to back (a `high` then a `low`) have their knobs facing each other when both stand open, so avoid that order.
- `"filler": [0.03, 0.08]` leaves that many metres of plain face at the low and the high end, and the doors share what is left: the filler strip by a corner, a fridge or a dishwasher. Where two runs meet in a corner, hang both corner doors by the end away from the corner, and give each run a filler there. Then check with `python tools/check_sweeps.py <room> --sweep travel`.

`railings` are banisters: a handrail on square balusters, between two newel posts with a ball on top, in the colour `railing`. `from` and `to` are the two ends of its foot, `[x, y, z]`. `height` is how far the rail's top is above the foot, 0.9 m if you leave it out. A banister is solid to the body like a wall, and hands feel each baluster.

For one up a flight of stairs, start the foot at the floor where the flight starts and end it one riser below the floor above, so the balusters stand in the treads. Give it 0.9 m plus one riser as its height. Where the rail would pass the room's ceiling it is cut off, and the balusters beyond run up to the ceiling.

`"drawers": n` gives a cupboard that many rows from the top. Each row has one drawer by default. The rows fill the face unless the cupboard also has doors. With doors, each row is 16 cm tall and the doors fill the space below. Each drawer has a front in the `door` colour, a pull in `knob` and an open box in `cabinet`. The box runs as deep as the carcass allows, up to 50 cm. It slides out three quarters of its depth and closes itself when pushed nearly shut.

Give every visible drawer its own hollow and slide. Match the fronts and pulls in the furnished room, including drawers painted on the source model. Check the texture as well as the clay views.

For a single drawer with its original pulls, set `"drawers": 1` and name the split part in `drawer_front`. Include the pulls in that part. Align the back of its front board with the cupboard face to within 2 mm. The builder sizes the tray and cuts the opening to fit. An optional `surround` names the separate flat panel behind it. Its single palette colour carries over to the rim of the opening. See the kitchen's `display base`.

Use `"drawer_bars": true` for workshop pulls. Each bar has two posts and a 32 mm gap for fingers. All three pieces move with the drawer. Choose one style of pull per cupboard.

For side-by-side drawers, give `drawer_widths` one list per row. The numbers are proportions. Maggie's changing table uses `"drawers": 3, "drawer_widths": [[1, 1.7, 1], [1, 1], [1, 1]]`. That makes seven drawers, with a wider one in the middle of the top row. Allow at least 10 cm per slot. Numbering starts at `<cupboard> drawer 1` and runs from low to high x or y across each row, then down. Set `"drawer_knobs": true` for round pulls. Fronts wider than 59 cm get two knobs on the same drawer.

```json
{"name": "dresser", "box": [[0.2, 2.5, 0.0], [1.2, 3.0, 0.8]], "face": "south", "drawers": 3}
{"name": "desk pedestal", "box": [[2.0, 0.1, 0.0], [2.4, 0.7, 0.72]], "face": "east", "drawers": 1, "doors": 1}
```

A cupboard is painted in the room's `cabinet`, `kick`, `door` and `knob` colours. `"colours"` repaints any of those four in other colours of the room's, for furniture that isn't the kitchen units: `"colours": {"cabinet": "desk", "door": "desk drawer", "knob": "desk knob"}` makes a desk beside a closet.

`"closet": true` with one door is a closet in a wall. Its box fills the hole in the wall, and the door laps 5 mm over the wall round it. Where the hole ends in the corner of the room, the door stops short of the other wall's skirting. The rim behind the door has the wall's colour, so no dark crack shows beside it.

To put something in a drawer, make it a `grabbable` box or prop and place it on the drawer's bottom, inside the carcass: it rides out with the drawer. The gym's chest has a block in its top drawer.

## Cameras and checks

```json
"cameras": [{"name": "1-couch-to-tv", "eye": [3.4, 1.75, 1.15], "look": [0.3, 2.3, 0.8]}],
"checks": {"ceiling": [2.4, 2.5], "sizes": {"tv": {"z": [1.0, 1.5]}}, "tops": {"counter top": [0.88, 0.94]}}
```

Each camera renders a shot on every build, compared with the approved one in `rooms/<room>/shots/`. Use about four, covering the room from different sides. The build also checks, with nothing to write in the spec, that **no loose thing passes through another solid thing**: a `grabbable` prop or box may touch what it lies on, or sink 4 mm into it, and no more. A thing lying in a drawer is tried again with the drawer pulled right out, so it must clear the drawer above. The build fails with a line like `revolver passes through dresser west drawer 2`. Move the thing (by typing, or [by hand](placing-by-hand.md)) until it passes.

`checks` lists real-world ranges the build must stay inside: `sizes` per prop and axis, and `tops` for how high a thing's top is off the floor. `sizes` measures the prop itself (a carried thing with the parts joined into it). A prop that is mostly `add` parts round a small game piece, like a tub drawn round a tap's wall rose, is measured with all its parts by `whole`: `"whole": {"tub": {"x": [1.45, 1.6]}}`.
