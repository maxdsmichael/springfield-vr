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
| Sky through windows | `#8FC9F0` | until the yard exists |
| Ink lines | `#1A1010` | near-black with a little warmth, never pure black |

### Half bath

| Where | Colour | Note |
|---|---|---|
| Floor tiles | `#F4F1E6` and `#7FC4C9` | off-white and teal, 0.2 m; the walls are the house's pink |
| Toilet, sink | `#F4F1E6` | the same off-white as the tiles |
| Taps, towel ring, paper holder | `#C9D1D6` | chrome |
| Mirror | `#BFE3EE` | in a pale gold frame, `#F2E3B8` |

Provisional, like the rest: the show never shows this room clearly.

### Basement

| Where | Colour | Note |
|---|---|---|
| Walls | `#A9B0AE` | grey concrete block, a little cool |
| Skirting | `#868D8C` | a darker step of the wall |
| Floor | `#8E8B84` | bare concrete, warmer than the walls |
| Ceiling | `#BCA987` | the undersides of the joists, bare wood |
| Beam, posts | `#5F6A72` | painted steel |
| Workbench, banister | `#C8924A`, `#B98A55` | plain pine |
| Washer, dryer | `#F2F0E8` | appliance white, with `#4C5A61` control panels |
| Furnace | `#7D8B86` | grey-green, with `#B4BCC0` galvanised ducts |
| Cardboard boxes | `#C49A5A`, `#B88D4F` | two shades, with `#E0C27E` tape |

Provisional: picked to read as an unfinished basement next to the house's pink rooms, not yet sampled from clean frames of the show.

Props keep the game palette's colours unless a spec repaints them. These picks are provisional. Samples from clean season 3–8 frames should replace them, and a PR doing that is welcome.

## Lines

The app draws two kinds of line (`godot/shaders/ink.gdshader`, `godot/shaders/line.gdshader`):

- **Silhouettes** around every object. They grow with distance up to 4 m, then stop, so small far-away things don't turn into blobs.
- **Edge lines** on every corner of 30° or more and every open edge, a fixed width on screen.

The default is "Medium" (silhouette 0.0035 per metre, edge lines 2 px). The settings panel offers Off, Thin, Medium and Thick. Hands are drawn three times heavier, because at arm's length the room's width vanishes.

## Shading

- Flat: no gradients, gloss or textures on walls and floors.
- For now a weak sun gives each wall a slightly different shade, so corners read. Lighting per time of day is a later phase (see decisions).

## Shapes and sizes

- Interior doors and arches have half-round tops.
- Real-world sizes for everything a body touches or passes: 2.44 m ceilings, 2.03 m door leaves, 0.45 m seats, switches at 1.2 m. Your own height comes from the headset; there is no house-size slider.
- Cartoon proportions stay where they're part of the look (fat door frames, the chunky TV), as long as those sizes hold.
