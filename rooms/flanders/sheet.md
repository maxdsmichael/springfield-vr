# Room sheet: Flanders house

**Status:** built

Clean-room ground floor of the tidy suburban neighbour house west of 742 Evergreen Terrace: a welcoming entry vestibule, a warm honey-oak and sage parlour with hearth, built-in bookcases and grandfather clock, and a connected mint-sage country kitchen and breakfast nook joined by a central cased archway and pass-through serving hatch.

## References

- Classic suburban Craftsman parlour and country kitchen proportions (1980s/1990s North American two-storey suburban home, tidy domestic interior).
- [docs/style.md](../../docs/style.md) and `rooms/front-porch/spec.json` for the sage exterior harmony (`#8FA668`) translated indoors as warm buttermilk plaster (`#EAE3CE`), polished walnut trim (`#7A4B2A`), honey-oak floors (`#C49358`) and mint-sage cabinetry (`#DCE6C8` / `#9BB574`).

## Size and shell

- **Room:** `7.0` m west to east by `9.0` m south to north (`63.0` m²), one whole building floor subdivided by collidable internal partition walls.
- **Ceiling:** `3.0` m, accented by three exposed dark-oak ceiling beams (`z = 2.86..3.00` m).
- **Walls, floor, skirting:** `wall_thickness` `0.06` m; warm buttermilk walls (`#EAE3CE`), walnut skirting (`0.10` m high by `0.015` m deep, `#7A4B2A`), honey-oak wood floor (`#C49358`), ivory ceiling (`#F6F2E6`).
- **Openings:**
  - `street`: `"wall": "south"`, `"type": "square"`, `"from": 2.5`, `"width": 2.0`, `"height": 2.3`, `"open": true` (centered at `x = 3.5` m, no door leaf, threshold and foyer corridor `x = 2.3..4.7, y = 0.0..2.2` m unobstructed).
  - All other outer shell walls remain solid so the exterior street renderer owns facade glazing.
- **Where it sits:** `offset` `[-9.5, -5.48, -0.34]`, immediately west of the Simpsons' front yard along Evergreen Terrace.

## Layout

Room coordinates in metres from the inside south-west floor corner (`x` east, `y` north, `z` up):

- **South-east entry vestibule (`x = 4.6..7.0, y = 0.0..2.36`):** framed by a half-height collidable pony wall (`y = 2.36..2.48, x = 5.55..7.00, z = 0.0..1.12`) with an oak cap ledge, turned colonnade post and transom header (`z = 2.60..3.00`) that keeps sightlines open into the parlour. Holds the wall light switch (`x = 4.78`), an oak shoe bench with sage cushion, a south-wall coat peg rail with hanging cloth garments, and the east-wall entry console (`x = 6.815, y = 1.48`) with sorted mail, keys, aloe plant and neatly aligned sneakers below.
- **Tidy suburban living room / parlour (`x = 0.0..7.0, y = 0.0..5.20`):** anchored on the west wall by a brick-and-slate fireplace (`y = 1.85..3.45`) with oak mantel shelf (`z = 1.24`), chimney breast (`x = 0.0..0.26`) and eye-level landscape painting, flanked by twin built-in oak bookcases (`y = 0.36..1.72` and `y = 3.58..4.94`, `z = 0.0..2.17`) with working base cupboards and eye-level shelves of hardcover books. A forest-sage 3-cushion sofa (`x = 2.50, y = 2.75`, facing west), honey-oak coffee table (`x = 1.15..1.67, y = 2.15..3.35, z = 0.46`), side table and gooseneck floor lamp form the seating conversation zone, leaving a straight `2.0` m+ clear promenade from the street entrance north to the kitchen archway. Along the east parlour wall (`x = 6.43..6.99, y = 2.67..4.86`) stand a drawer-and-door oak sideboard under an eye-level arched plate rack and a ticking longcase grandfather clock.
- **Internal parlour-to-kitchen partition (`y = 5.20..5.32, z = 0.0..3.00`):** full-height collidable wall (`0.12` m thick) pierced by a central walnut-cased archway (`x = 2.55..4.45`, `1.90` m wide by `2.35` m high, aligned with the street entrance) and an east serving hatch (`x = 5.05..6.30, z = 0.96..1.92`) over a `0.36` m deep oak counter sill (`z = 0.92..0.96`).
- **Country kitchen & sunny breakfast nook (`x = 0.0..7.0, y = 5.32..9.00`):** L-shaped mint-sage fitted kitchen along the north (`x = 3.10..6.99, y = 8.36..8.99`) and east (`x = 6.35..6.99, y = 5.86..8.36`) walls with working shelved base and wall cupboards, three-drawer cutlery bank, under-counter dishwasher, porcelain basin sink, mosaic tile backsplash and four-burner cream stove. Opposite, in the north-west corner (`x = 0.02..2.55, y = 6.35..8.96`), an L-shaped oak banquette with mustard cushions, trestle breakfast table (`z = 0.76`) and two movable stools sit beneath an eye-level arched wall shelf.

## Props

| Prop | Real size | Tag | From |
|---|---|---|---|
| Ceiling lamp & kitchen dome | 0.40 m across | fixed (`lamp`) | `models/ceiling_dome.glb` |
| Light switch | 0.074 × 0.017 × 0.115 m | moves (`light_switch`) | `models/light_switch.glb` |
| Entry console, mail, keys, aloe & sneakers | 0.33 × 0.94 × 0.78 m | fixed / grabbable | `models/entry_console.glb`, `letters.glb`, `house_keys.glb`, `potted_aloe.glb`, `sneaker.glb` |
| Coat peg rail with green cardigan & pink shirt | 0.86 × 0.10 × 0.80 m | fixed / cloth (`rag`) | `models/wall_box.glb` + spec pegs & cloth garments |
| Parlour sofa | 0.80 × 2.05 × 0.81 m | fixed (`couch`) | `models/sofa.glb` |
| Reading floor lamp | 0.78 × 0.64 × 1.60 m | fixed (`lamp`) | `models/floor_lamp.glb` + stem push button |
| Parlour coffee table, cocoa mugs, sugar pot & biscuit plate | 0.52 × 1.20 × 0.46 m | fixed / grabbable | spec boxes + `models/mug.glb`, `sugar_pot.glb`, `dessert_plate.glb` |
| Brick fireplace, mantel flowers, urn & landscape | 0.66 × 1.70 × 3.00 m | fixed / grabbable | spec boxes + `models/buffet_flowers.glb`, `sugar_pot.glb`, `valley_print.glb` |
| Twin built-in oak bookcases, hardcover books & hymnal folio | 0.38 × 1.36 × 2.17 m each | cupboards / grabbable | spec `cupboards` + `boxes` + `models/sheet_music.glb` |
| Parlour sideboard, arched plate rack, platter & mugs | 0.56 × 1.41 × 2.00 m | cupboards / grabbable | spec `cupboards` + `models/plate_rack.glb`, `tea_tray.glb`, `bowl.glb`, `mug.glb` |
| Grandfather clock | 0.30 × 0.48 × 2.01 m | fixed (`mantel_clock`) | `models/longcase_clock.glb` + spec clock hands |
| Country kitchen cupboards, drawers, sink, dishwasher & stove | 3.89 × 3.13 × 2.22 m | cupboards / fixed | spec `cupboards` & `boxes` + `models/vanity_sink.glb`, `dishwasher.glb` |
| Serving-hatch berry pie, saucepan & counter tableware | 0.08 to 0.34 m | grabbable | `models/berry_pie.glb`, `saucepan.glb`, `folded_towels.glb`, `soap_bar.glb`, `mug.glb`, `bowl.glb` |
| Breakfast nook banquette, table, stools & place settings | 2.50 × 2.60 × 0.88 m | fixed / grabbable | spec `boxes` + `models/shop_stool.glb`, `dessert_plate.glb`, `dessert_spoon.glb`, `buffet_flowers.glb`, `linen_shelf.glb` |

## Interactive

- **Serving-hatch berry pie & coffee-table cocoa service** (`Carried`). Reachable directly on the pass-through hatch sill (`x = 5.68, y = 5.26, z = 0.961`) from either room, and on the parlour coffee table (`x = 1.32..1.50, y = 2.38..3.12, z = 0.461`): ceramic mugs (`Vessel`), sugar pot, biscuit plate and lattice berry pie can be picked up, carried across zones and set down.
- **Built-in cupboards & cutlery drawers** (`Hinge`, `Slide`). All parlour bookcase doors, sideboard doors and drawer, and kitchen base/wall cupboards and three-drawer unit open smoothly up to 90° with clear swing arcs; pulling open the top kitchen drawer reveals a grabbable wooden recipe card box (`x = 5.54, y = 8.63, z = 0.640`), and opening the upper north kitchen cupboard reveals grabbable ceramic crockery (`z = 1.449`).
- **Eye-level hardcover books, framed art & coat pegs** (`Carried`, `Cloth`). Six hardcover books on the eye-level west bookcase shelves (`z = 1.201` and `z = 1.641`), the valley landscape above the mantel (`has_place`), and the soft-body green cardigan and pink collared shirt on the entry coat pegs (`z = 1.66`) can be taken in hand and returned.
- **Parlour sofa, lamps, light switch & grandfather clock** (`behaviours/couch.gd`, `lamp.gd`, `light_switch.gd`, `mantel_clock.gd`). Pat a sofa cushion to sit facing the hearth; press the floor-lamp stem button or touch the entry wall switch to toggle lighting; grab the grandfather clock's minute hand at eye level (`z = 1.63`) to set house time.

## Easter eggs

None.

## Checks

- Ceiling `2.95–3.05` m. Parlour sofa `1.95–2.15` m long, `0.72–0.92` m deep, `0.75–0.92` m tall. Grandfather clock `0.28–0.33` m deep, `0.45–0.51` m wide, `1.96–2.06` m tall. Reading floor lamp `1.52–1.68` m tall. Entry console `0.90–0.98` m long, `0.74–0.81` m tall.
- Tops: coffee table `0.44–0.48` m, fireplace mantel shelf `1.22–1.27` m, serving hatch sill `0.94–0.98` m, north kitchen counter `0.89–0.93` m, breakfast table `0.74–0.78` m.
- Five fixed comparison cameras: from the street threshold looking north through the parlour and central archway into the kitchen; from the north-west parlour corner across the hearth, coffee table and sofa toward the entry; from the east parlour sideboard looking west at the fireplace and bookcases; from the kitchen looking south-west across the breakfast nook and archway; and from the breakfast nook looking east across the fitted kitchen and serving hatch.

## Headset walkthrough

- Walk straight in from the south street opening (`x = 2.5..4.5, y = 0.0`) along the clear foyer runner into the parlour and on through the `1.90` m central archway into the kitchen and breakfast nook.
- Touch the entry light switch (`x = 4.78, y = 0.01, z = 1.20`), lift the keys or mail from the console, take a cloth garment off the coat peg, pull a book from the west bookcase, pat the sofa to sit by the hearth, press the floor-lamp button, lift the berry pie off the serving hatch (`x = 5.68, y = 5.26, z = 0.961`), and open the kitchen cupboards and top drawer (`recipe card box`).
- Trigger **Tidy the house** and verify every loose item, garment, cupboard door and drawer returns cleanly.

## Open questions

- Exterior facade windows remain owned by the shared street renderer; once exterior window coordinates are frozen, optional interior curtains can be aligned without cutting outer walls.
