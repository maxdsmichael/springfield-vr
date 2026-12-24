# Room sheet: Milhouse house

**Status:** built

Clean-room ground floor of the Van Houten split-ranch suburban residence east along Evergreen Terrace: a distinctive mid-century slatted entry foyer, indoor frontage planter bay and mudroom gallery opening into a lived-in family TV lounge and breakfast-bar dinette, connected directly through a wide cased interior doorway to a vibrant kid's bedroom packed with eye-level displays, toys and working play sets.

## References

- Mid-century North American suburban split-ranch domestic interiors (1970s/1980s teak screen dividers, indoor brick-and-wood planter bays, peninsula breakfast bars and colour-blocked kid's bedrooms).
- [docs/style.md](../../docs/style.md) flat cartoon palette conventions translated into a distinct Van Houten palette: cool periwinkle-lavender plaster (`#D8DFEE`), slate-indigo skirting and trim (`#4A5D80`), warm teak wood floors (`#B68456`), retro coral upholstery (`#E06348`), and primary cobalt, mustard, crimson, teal and lime accents in the kid's bedroom.

## Size and shell

- **Room:** `10.0` m west to east by `10.0` m south to north (`100.0` m²), one whole building floor subdivided into four coherent zones by collidable internal partition walls.
- **Ceiling:** `3.0` m, articulated with mid-century exposed teak ceiling beams (`z = 2.86..3.00` m).
- **Walls, floor, skirting:** `wall_thickness` `0.06` m; cool periwinkle walls (`#D8DFEE`), deep slate-indigo skirting (`0.10` m high by `0.015` m deep, `#4A5D80`), warm teak hardwood floor (`#B68456`), crisp cool-white ceiling (`#EDF1F8`).
- **Openings:**
  - `street`: `"wall": "south"`, `"type": "square"`, `"from": 4.0`, `"width": 2.0`, `"height": 2.3`, `"open": true` (centered at `x = 5.0` m, no door leaf, threshold and foyer corridor `x = 3.6..6.4, y = 0.0..3.2` m unobstructed).
  - All other outer shell walls remain solid so the exterior street renderer owns facade glazing.
- **Where it sits:** `offset` `[34, -7, -0.34]`, further east along Evergreen Terrace.

## Layout

Room coordinates in metres from the inside south-west floor corner (`x` east, `y` north, `z` up):

- **Distinctive frontage, slatted entry foyer & mudroom (`x = 0.0..10.0, y = 0.0..2.48`):**
  - Central entry hall (`x = 3.26..6.74`) leads straight north from the `street` doorway over a woven runner (`x = 5.0, y = 1.45`), with the room's wall light switch at `x = 6.28` on the south wall.
  - To the west (`x = 0.0..3.26, y = 0.0..2.48`), a collidable foyer pier (`y = 0.0..1.45`) and three vertical mid-century teak screen fins (`y = 1.62..2.32`) frame an indoor frontage planter bay (`x = 0.25..2.95, y = 0.04..0.52, z = 0.48`) planted with potted aloes and flowers behind a burnt-orange beanbag lounge chair and side table.
  - To the east (`x = 6.74..10.0, y = 0.0..2.36`), a cased mudroom opening (`y = 1.05..2.36`) leads to a shoe bench, umbrella stand, askew canvas sneakers on the floor, an eye-level coat rail with soft-body red windbreaker and blue raincoat, and an entry console holding a retro pink desk phone, stamped mail and house keys.
- **Lived-in family TV lounge (`x = 0.0..5.40, y = 2.48..6.50`):** coral-terracotta 3-cushion family sofa (`x = 3.05, y = 4.30`, facing west), gooseneck floor lamp (`x = 2.75, y = 5.78`), and low teak coffee table (`x = 1.62..2.18, y = 3.70..4.90, z = 0.42`) carrying a TV remote, pop-top soda can and ceramic snack bowl. Opposite against the west wall (`x = 0.0..0.56, y = 2.85..5.65`) stands a mid-century teak media credenza with working cupboards and drawers, a 1980s portable CRT TV, folded throw blanket, flower vase and eye-level framed valley print.
- **Breakfast-bar dinette & kitchenette (`x = 0.0..5.40, y = 6.50..10.0`):** separated from the lounge by a half-height collidable peninsula wall (`x = 0.0..3.30, y = 6.50..6.62, z = 0.0..0.92`) topped by a teak overhang breakfast bar (`z = 0.96`) with two movable barstools, mugs and a berry pie, leaving a `2.04` m wide open passage (`x = 3.36..5.40`). Along the north wall (`x = 0.40..4.88, y = 9.36..9.98`) sit working base and wall cupboards, three drawers, under-counter dishwasher, porcelain sink, saucepan, dish-soap jug and tea tray, facing a teak dinette table (`x = 0.85..2.25, y = 7.50..8.50, z = 0.75`).
- **Connected kid's bedroom (`x = 5.52..10.0, y = 2.48..10.0`):** enclosed by full-height collidable partition walls (`x = 5.40..5.52` and `y = 2.36..2.48`) and entered through a wide `1.50` m by `2.30` m cased doorway (`y = 3.85..5.35`).
  - **Eye-level walls (`z = 1.15..2.00` m):** north-wall 3D constellation star shadowbox mural above the cobalt-and-coral single bed; east-wall pegboard pinboard with colour cards above the two-pedestal homework desk, plus an arched two-tier collector shelf (`y = 3.60, z = 1.18..1.94`) holding a squeaky rubber duck, trophy pin, soda can, swattable display cubes and ceramic bowl; west-wall ratchet spin prize wheel (`y = 3.18, z = 1.40`), round goldfish porthole frame (`y = 5.82, z = 1.56`), four-tier colour-blocked book cubby (`y = 6.35..7.55`) with eye-level storybooks and music folio, and retro bowling sign (`y = 8.65, z = 1.55`); south-wall wooden height chart (`x = 6.20..6.52`) beside a hollow double-door wardrobe (`x = 7.30..8.90`).
  - **Play & study zones:** central play rug and molded orange play table (`x = 7.25, y = 4.65, z = 0.42`) with stackable swattable wooden toy blocks; homework desk (`x = 9.30..9.98, y = 5.08..6.76, z = 0.755`) with working red gooseneck task lamp, ruler, pencil mug and a comic book inside the top drawer; north-east hinged star toy box (`x = 8.15..9.05, y = 9.42..9.94`), spring-pole reflex speed-ball (`x = 9.48, y = 9.38`) and working three-pin mini bowling set (`x = 8.45, y = 7.15..8.95`).

## Props

| Prop | Real size | Tag | From |
|---|---|---|---|
| Ceiling lamps (foyer/lounge, dinette, kid's bedroom) | 0.38 to 0.44 m across | fixed (`lamp`) | `models/ceiling_dome.glb` |
| Light switch | 0.074 × 0.017 × 0.115 m | moves (`light_switch`) | `models/light_switch.glb` |
| Mudroom console, toy phone, mail, keys, coat rail & sneakers | 0.33 × 0.94 × 0.78 m | fixed / grabbable / cloth | `models/entry_console.glb`, `toy_phone.glb`, `letters.glb`, `house_keys.glb`, `wall_box.glb`, `sneaker.glb`, `umbrella.glb` |
| Frontage planter bay, beanbag chair & side table | 2.70 × 0.48 × 0.48 m | fixed / grabbable (`couch`) | spec `boxes` + `models/potted_aloe.glb`, `buffet_flowers.glb`, `beanbag_chair.glb`, `hall_side_table.glb` |
| Family sofa & lounge floor lamp | 0.81 × 2.10 × 0.83 m | fixed (`couch`, `lamp`) | `models/sofa.glb`, `floor_lamp.glb` |
| Teak coffee table, TV remote, soda can & snack bowl | 0.56 × 1.20 × 0.42 m | fixed / grabbable | spec `boxes` + `models/tv_remote.glb`, `soda_can.glb`, `bowl.glb` |
| Teak media credenza, portable CRT TV, throw & valley print | 0.56 × 2.80 × 0.62 m | cupboards / fixed / grabbable | spec `cupboards` + `models/portable_tv.glb`, `folded_towels.glb`, `valley_print.glb` |
| Breakfast-bar peninsula, barstools, kitchenette & dinette | 4.88 × 3.50 × 2.22 m | cupboards / grabbable | spec `cupboards` & `boxes` + `models/shop_stool.glb`, `dishwasher.glb`, `vanity_sink.glb`, `berry_pie.glb`, `saucepan.glb`, `soap_jug.glb`, `tea_tray.glb` |
| Kid's single bed, bedside chest, clock & constellation mural | 1.24 × 2.11 × 1.12 m | fixed / cupboards / grabbable | spec `boxes` & `cupboards` + `models/wall_box.glb` (`star` reliefs, `mantel_clock`) |
| Homework desk, red task lamp, pegboard, ruler & drawer comic | 0.68 × 1.68 × 0.755 m | cupboards / fixed / grabbable | spec `cupboards` & `boxes` (`dots`) + `models/work_light.glb`, `bench_rule.glb`, `mug.glb` |
| Eye-level collector shelf, squeaky duck, trophy pin & cubes | 0.31 × 0.96 × 0.76 m | fixed / grabbable | `models/linen_shelf.glb`, `rubber_duck.glb` (`rubber_duck`), `practice_pin.glb`, `soda_can.glb`, `bowl.glb` + `swattable` boxes |
| Eye-level prize wheel, goldfish frame, bowling sign & book cubby | 0.36 × 1.20 × 1.72 m | fixed / spin / grabbable | `models/round_plate.glb` (`spin`), `fish_picture.glb`, `bowling_sign.glb`, `sheet_music.glb` + spec `boxes` |
| Molded play table & stackable toy blocks | 0.68 × 0.54 × 0.42 m | fixed / grabbable (`swattable`) | `models/rumpus_table.glb` + spec `swattable` blocks |
| Star toy box, reflex speed-ball, bowling alley & wardrobe | 0.90 × 0.52 × 0.52 m | opens / swings / grabbable | spec `boxes` & `cupboards` + `models/wall_outlet.glb` (`toy_box`), `reflex_bag.glb`, `practice_mat.glb`, `practice_ball.glb` (`bowling`), `practice_pin.glb`, `storage_tote.glb` |

## Interactive

- **Play-table building blocks & collector-shelf toys** (`Carried`, `swattable`, `behaviours/rubber_duck.gd`). On the central bedroom play table (`x = 7.08..7.42, y = 4.50..4.74, z = 0.421..0.582`), four wooden blocks can be stacked or swatted over with an open hand; on the eye-level collector shelf (`x = 9.83, y = 3.36, z = 1.314`), picking up and squeezing the yellow rubber duck squashes it and plays real rubber-duck squeaks.
- **Ratchet spin wheel, reflex speed-ball, star toy box & mini bowling** (`Spin`, `Swinging`, `behaviours/toy_box.gd`, `bowling.gd`). Spin or slap the cobalt-and-gold wheel on the west bedroom wall (`x = 5.59, y = 3.18, z = 1.40`) to hear its ratchet teeth click; bat the spring-pole reflex bag (`x = 9.48, y = 9.38`); lift the star toy box lid (`z = 0.48`) to grab the bouncy rubber ball inside (`x = 8.60, y = 9.68, z = 0.062`); or roll the purple bowling ball (`x = 8.45, y = 7.28, z = 0.007`) down the runner into the three striped pins.
- **Homework desk drawers, task lamp & wardrobe** (`Slide`, `Hinge`, `behaviours/lamp.gd`). Press the cream button on the red gooseneck desk lamp (`x = 9.79, y = 6.436, z = 0.787`) to light the study desk; slide open the six desk drawers to uncover a grabbable comic book in the north top drawer (`x = 9.63, y = 6.51, z = 0.540`); open the hollow double-door wardrobe (`x = 7.30..8.90, y = 2.48..3.04`) to reach the toy storage tote and folded pyjamas.
- **Domestic lounge, mudroom & breakfast-bar props** (`Carried`, `Cloth`, `behaviours/couch.gd`, `light_switch.gd`). Lift the house keys (`x = 9.79, y = 1.60, z = 0.777`), TV remote (`x = 1.92, y = 3.96, z = 0.421`), breakfast berry pie (`x = 1.70, y = 6.54, z = 0.961`) or cloth coats, and pat either the coral sofa or burnt-orange beanbag chair to sit.

## Easter eggs

None.

## Checks

- Ceiling `2.95–3.05` m. Family sofa `2.00–2.20` m long, `0.74–0.94` m deep, `0.75–0.92` m tall. Play table `0.64–0.72` m wide, `0.39–0.45` m tall. Lounge floor lamp `1.52–1.68` m tall. Reflex speed-ball `0.74–0.82` m tall. Squeaky duck `0.11–0.16` m long.
- Tops: lounge coffee table `0.40–0.44` m, breakfast bar counter `0.94–0.98` m, kitchenette counter `0.89–0.93` m, study desk top `0.73–0.78` m, star toy box front `0.45–0.51` m.
- Six fixed comparison cameras: from the street threshold looking north across the slatted foyer into the lounge, dinette and bedroom doorway; from the lounge corner across the sofa, coffee table and media credenza; from the dinette looking south across the breakfast bar toward the frontage planter bay; from the bedroom doorway across the play table, collector shelf, homework desk and constellation bed; from the north-west bed corner looking south-east across the toys, bowling alley, desk and wardrobe; and close on the eye-level collector shelf, pegboard and desk.

## Headset walkthrough

- Enter through the south street opening (`x = 4.0..6.0, y = 0.0`), inspect the west slatted screen and planter bay and the east mudroom console, and flip the south-wall light switch (`x = 6.28, y = 0.01, z = 1.20`).
- Walk into the family lounge to pick up the TV remote or soda can off the coffee table (`z = 0.421`), sit on the coral sofa, and continue past the breakfast bar (`z = 0.96`) into the kitchenette.
- Cross through the `1.50` m doorway (`x = 5.46, y = 3.85..5.35`) into the kid's bedroom: swat and restack the blocks on the play table (`x = 7.25, y = 4.65, z = 0.421`), squeeze the rubber duck from the eye-level shelf (`x = 9.83, y = 3.36, z = 1.314`), spin the prize wheel (`x = 5.59, y = 3.18, z = 1.40`), switch on the red desk lamp, pull open the north desk drawer for the comic book, lift the star toy box lid, bat the reflex bag and roll the bowling ball into the pins.
- Use **Tidy the house** and confirm all blocks, pins, drawers, cupboard doors and loose props reset cleanly.

## Open questions

- Exterior facade windows remain owned by the shared street renderer so outer shell walls stay solid apart from the centered south street opening.
