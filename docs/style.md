# Style guide

The look is the classic show, seasons 3 to 8: flat colours and even ink lines. Every room follows this page. To change a value, change it here and in every room spec that uses it, in the same PR.

## Colours

| Where | Colour | Note |
|---|---|---|
| Interior walls (TV room, living room, halls) | `#E98FB0` | the show's pink; the game's walls are more salmon |
| Skirting board | `#C96A93` | a darker step of the wall colour |
| Carpet | `#2F8C74` | teal-green |
| Ceiling | `#F3B9CC` | a lighter step of the wall colour |
| Couch | `#7A3A1C` | classic brown |
| Sky through windows | `#8FC9F0` | also the sky over the front porch |
| Ink lines | `#1A1010` | near-black with a little warmth, never pure black |

### Front porch

| Where | Colour | Note |
|---|---|---|
| Outside walls | `#E89D93` | dusty salmon with a darker chimney |
| Trim and sashes | `#704025` | brown, including gutters |
| Front door | `#E77B60` | plain coral leaf under a dark `#663419` arch |
| Knobs and plates | `#885689` and `#CEABC6` | knob on the left as seen from the porch |
| Lawn | `#62BD78` | continuous around the house |
| Sky | `#8FC9F0` | soft white clouds |
| Step, walk, sidewalk, driveway | `#ACADC1` | cool concrete with a `#C6C6D7` kerb |
| Street | `#696B8B` | lavender grey asphalt |
| Shrubs | `#387C37` | lighter tips and dark green shade |
| Roof and window hoods | `#86502C` and `#90532F` | warm browns |
| Porch lamp | `#D9B44A` | brass with `#FFF2B8` glass |
| Garage door | `#F2B39A` | pale salmon with a dark outside plate |

Keep the daylight reflection blue at street distance. Let it fade as you approach so you can see into the room. At night the room lamps shine through.

### Weather and night

Keep the deep blue at night. A few stars have four short points. The others are small dots. Their brightness changes slowly. Give the sun eight short rays. Ink both edges of the crescent. A soft glow surrounds the moon. The sky colours below are the starting colours in `sky_cel.gdshader` before the time and weather mix.

| Where | Colour | Note |
|---|---|---|
| Night | `#1C264D` to `#0A0F29` | Horizon to overhead |
| Stars | `#FFF0C7` to `#CCE6FF` | Warm cream to cool white |
| Moon | `#FFF5BD` | Glow in pale blue `#BFD6FF` |
| Sun | `#FF8533` to `#FFE847` | Low sun to midday |
| Overcast | `#BDCFDE` to `#4F638A` | Two banks with scalloped edges, darker in a storm |
| Snow on grass | `#B3CFED` and `#EDF7FF` | Blue shade and a bright top |

In town, light and shade are different colours at every hour. The sunny side is warm, the shade is blue or violet. At night the lamps are the only warm thing. A lightning flash lights the edges of the clouds. It does not whiten the sky. The bolt is white with an ink line on both sides.

### Fire

Every fire in the house is drawn the same way, from a candle to a burning fence. A flame is flat colour in three layers, one inside the other, with rounded sides and one point. The ink goes round the whole fire and not round each flame in it. Smoke is a trail of puffs with one outline.

| Where | Colour | Note |
|---|---|---|
| Flame | `#FFE857`, `#FF8F1C`, `#F54C0D` | core, body and rim |
| Gas flame | `#C7F0FF`, `#339EFF`, `#1F57E6` | the same three; a candle and a lighter have a blue foot |
| Embers and sparks | `#FFDB66`, `#FF8C1A`, `#DB3D0A`, `#73170A` | from young to dying; the second and third are also the glowing edge of burning paper and cloth |
| Coals and their ash | `#2B211F`, `#615954` | in the hearth |
| Burnt wood, paper and cloth | `#A85C25`, `#592E17`, `#181113` | singed, brown and black towards the fire |
| Ash and soot | `#4F474C` | where wood has burnt right down, and on what cannot burn |
| Smoke | `#4C474F` | paler from paper and leaves, `#221E21` from plastic and rubber |
| Steam | `#F2F7FF` | |
| Light on the walls | `#FF8A29` | |
| Ink | `#1A1010` | the Outlines setting takes it off flames and smoke too |

### Autumn leaves

Keep the hedges green. Give each tree a different mix of gold `#FFCB49`, orange `#ED7233`, red `#D8462D` and brown `#97512C`. Match the fallen leaves to the tree above them.

Mix pointed lobes with narrower blades. Give them a little curl, a dark brown ink edge, a stalk and a few fine veins. Keep the fold visible from either side as a leaf turns. Rain darkens the colour.

### Half bath

| Where | Colour | Note |
|---|---|---|
| Floor tiles | `#F4F1E6` and `#7FC4C9` | off-white and teal, 0.2 m; the walls are the house's pink |
| Toilet, sink | `#F4F1E6` | the same off-white as the tiles |
| Taps, towel ring, paper holder | `#C9D1D6` | chrome |
| Mirror | `#BFE3EE` | in a pale gold frame, `#F2E3B8` |

Provisional, like the rest: the show never shows this room clearly.

### Rumpus room

Sampled from a season 1 to 5 frame of the room (the punching bag in front of the toy box), then brightened by the same step that takes that frame's pink to the house's own pink (×1.18), because video frames come out darker than the show's paint.

| Where | Colour | Sampled | Note |
|---|---|---|---|
| Walls | `#E889B8` | `#C5749C` | a little more violet than the house's pink |
| Skirting | `#CE748F` | `#AF6279` | |
| Carpet | `#2F8C74` | | the house's teal, with a noughts-and-crosses pattern: a navy grid `#1F3A6B`, pink crosses `#E889B8`, purple noughts `#8E63B8`. Picked, not sampled. It was green, `#077240`, before the room became the TV den |
| Built-in cupboards | `#C77BD0`, knobs and kick `#8E63B8` | | lilac and purple, as the upstairs chest of drawers. Picked |
| Armchair | `#4FA35A` | | green. Picked |
| Beanbag | `#D9502B` | | red-orange. Picked |
| TV table | `#E0672B` | | orange. Picked |
| Curtains | `#CE748F` | | the skirting's pink |
| Window seat cushion | `#579121` | | the toy box base's green |
| Ceiling | `#F2BED8` | | a lighter step of the walls |
| Punching bag | `#94CAB7` | `#7DAB9B` | pale grey-green |
| Its rope and straps | `#8C221E` | `#771D19` | dark red |
| Toy box | `#75BF1B`, base `#579121` | `#63A217`, `#4A7B1C` | lime green |
| Toy box spots | `#496136` | `#3E522E` | dark olive |

### Garage

| Where | Colour | Note |
|---|---|---|
| Walls | `#B9B6C8` | plain pale grey with a little lavender, after the game's garage; no pink here |
| Skirting | `#9C99AD` | a darker step of the wall colour |
| Concrete floor | `#B2AEA4` | monolithic poured concrete slab with `#7E7B73` saw-cut control joints and `#98948B` doorway threshold apron (no chequered grid) |
| Ceiling | `#CFCDD8` | a lighter step of the wall colour |
| Big door | `#F2B39A` | salmon sections with `#D3CAB1` ribs, `#7E848A` tracks and `#5A6066` opener |
| Steel shelves, boxes | `#8E9499`, `#C49A62` | grey steel, cardboard |

Provisional: picked from the game's garage and real concrete, not yet sampled from clean frames of the show.

### Basement

| Where | Colour | Note |
|---|---|---|
| Walls | `#607B98` | slate blue: sampled, S08E18 (Homer's brewery under the house); `#5C6E91` in another shot of it |
| Skirting | `#4E6380` | a darker step of the wall (the show's basement has none) |
| Floor, stair treads | `#5F535F` | grey-mauve concrete: sampled, S08E18; the cellar steps there are `#57505B` |
| Ceiling | `#17393C` | dark teal boards between the joists: sampled, S08E18 |
| Beam | `#D07B1E` | the orange wooden joist: sampled, S08E18 (`#8C3D00` on its shaded underside) |
| Posts | `#422A01` | dark wooden post: sampled, S08E18 |
| Banister | `#934E04` | the wooden stairs: sampled, S08E18 |
| Workbench top | `#54260A` | sampled, S02E09 (Homer's spice rack) |
| Workbench legs, drawers | `#762017` | the red table frame: sampled, S02E09 |
| Pegboard | `#782A15` | sampled, S02E09, with dark holes (`#2A100A`) |
| Washer, dryer | `#F2F0E8` | appliance white, with `#4C5A61` control panels: picked, not sampled |
| Furnace | `#7D8B86` | grey-green, with `#B4BCC0` galvanised ducts: picked, not sampled |
| Cardboard boxes | `#C49A5A`, `#B88D4F` | two shades, with `#E0C27E` tape: picked, not sampled |

Sampled from clean frames of the episodes named (the median of a patch of flat colour, no lines): S08E18 "Homer vs. the Eighteenth Amendment", where Homer brews beer in the basement, and S02E09 "Itchy & Scratchy & Marge", the one clear look at his workbench and pegboard. Season 2 is outside the 3-8 range and drawn a little dimmer, but no later episode in the search showed the bench. Neither episode shows the laundry or the furnace clearly, so those stay picked.

### Lisa's room

| Where | Colour | Note |
|---|---|---|
| Rug | `#C9779F` | a dusty rose; the game's hot pink outshone everything in the room |
| Chest of drawers | `#C77BD0` and `#8E63B8` | lilac with purple drawers, the door's purple |

### Kids' bathroom

| Where | Colour | Note |
|---|---|---|
| Wall tile | `#6CC6BE` | teal, to 1.2 m round the room and 1.9 m round the tub; the walls above are the house's pink |
| Tile cap and cove | `#3E9E98` | a darker teal: the bullnose row on top of the tiles, and the cove along the floor |
| Floor tiles | `#F4F1E6` and `#5FB8B0` | off-white and teal, 0.15 m |
| Tub, toilet, sink, cabinet | `#F4F1E6` | off-white; the inside of the tub `#E4E0D3` |
| Shower curtain | `#F2D45C` | yellow |
| Taps, rod, shower head | `#C9D1D6` | chrome, as the half bath's |

Provisional too: picked to the show's look (teal tile, a pedestal sink), not sampled from frames yet.

### TV room additions

| Where | Colour | Note |
|---|---|---|
| TV volume knob | `#3F8FD9` | blue, with an off-white mark `#F4F1E6` |
| TV remote | `#3B3640` | dark plum plastic; its infrared window `#7A1E2A`, its words POWER, CH, VOL off-white `#F4F1E6` |
| Remote buttons | `#E0402B`, `#F2D45C`, `#80C4C9` | power red, channel yellow, volume teal (the shower curtain's yellow, the tiles' teal); the marks on them ink, the power sign off-white |

Picked, not sampled.

Props keep the game palette's colours unless a spec repaints them. These picks are provisional. Samples from clean season 3–8 frames should replace them, and a PR doing that is welcome.

### Settings panel

The panel (`godot/menu.gd`) uses the house's own colours, the family's yellow and the ink.

| Where | Colour | Note |
|---|---|---|
| Title, buttons | `#FED90F` | the family's yellow |
| Button the laser is on | `#FF9B3D` | orange, so it shows clearly |
| Button being clicked, "Use your hands" tag | `#E0672B` | the kitchen cupboards' orange |
| Active tab, "Move & turn" tag | `#2F8C74` | the carpet's teal |
| "Pick things up" tag | `#8E63B8` | the doors' purple |
| "Find your way" tag, Tidy | `#E98FB0` | the walls' pink |
| Boxes | `#FFF4D6` | cream; values sit on `#FFFDF5` |
| Sky | `#459EED` to `#9ED6FA` | top to bottom, with white clouds shaded `#CCE0F7` underneath |
| Outlines and shadows | `#1A1010` | the ink, 6 pixels; each box and button has a hard ink shadow below it |

## Lines

The app draws two kinds of line (`godot/shaders/ink.gdshader`, `godot/shaders/line.gdshader`):

- **Silhouettes** around every object. They grow with distance up to 4 m, then stop, so small far-away things don't turn into blobs.
- **Edge lines** on every corner of 30° or more and every open edge, a fixed width on screen.

The default is "Medium" (silhouette 0.0035 per metre, edge lines 2 px). The settings panel offers Off, Thin, Medium and Thick. Hands are drawn three times heavier, because at arm's length the room's width vanishes.

## Shading

- Flat: no gradients, gloss or textures on walls and floors.
- A weak sun gives each wall a slightly different shade so corners read. The house palette follows the time of day. Overcast skies cool the light.

## Shapes and sizes

- Interior doors and arches have half-round tops.
- Real-world sizes for everything a body touches or passes: 2.44 m ceilings, 2.03 m door leaves, 0.45 m seats, switches at 1.2 m. Your own height comes from the headset; there is no house-size slider.
- Cartoon proportions stay where they're part of the look (fat door frames, the chunky TV), as long as those sizes hold.
