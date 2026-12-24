# Room sheet: plant (power plant ground floor, Sector 7G)

**Status:** built (first pass, awaiting lead integration into house.json and a build)

## References

- Entirely original clean-room cartoon design: a generic 1970s industrial control floor. No show frames, game files, logos or named characters are used or referenced. Props are the repo's own CC0 models (`models/models.json`) and procedural spec boxes only.

## Size and shell

- **Room:** 32 m west to east by 30 m south to north, one whole building floor. Interior partitions are collidable `"wall": true` boxes, 0.2 m thick and 3 m tall, so the 5.8 m industrial ceiling reads over them.
- **Ceiling:** 5.8 m. **Wall thickness:** 0.06 m. **Offset:** `[161, -156, -0.34]` (street level, two steps below the house datum, like the porch).
- **Floor:** poured concrete (`floor_surface: concrete`) with saw-cut `floor_joints` and a south doorway apron, as the garage.
- **Openings:**
  - `street`, south wall, square, **2.0 wide x 2.3 high, centred** (`from` 15.0), `open`, no door leaf. The entrance stays unobstructed.
  - `office`, north wall, square, 2.0 wide x 2.3 high, `from` 23.0, `open`, no door: the way through to the executive office room next door (built separately).
- **Colours:** a plant palette picked to the show's flat look (sage-green walls, grey concrete, teal consoles, safety yellow, warning red); provisional like the garage's, logged in the spec.

## Layout

Five zones, reading as one coherent route from the street door to the 7G console and on to the office:

1. **Entrance lobby** (x 10-22, y 0-6.8, between two partition walls): yellow-and-ink chevron jambs round the street door, a steel security desk with a sign-in clipboard and a loose punch card, a wooden waiting bench, a punch clock and a dotted card rack on the west partition, two safety posters on the east partition.
2. **Central corridor** (x ~11-19, y 6.8-27): painted yellow guide lines on the concrete run from the lobby to the console bay; a yellow-and-ink hazard strip marks the tank hall edge; pendant dome lights and cable trays overhead; a louvered return vent and a duplex outlet on the east wall.
3. **West tank hall** (x 0-10.5, y 4-24), the industrial sightline: two 4.6 m sickly-green boiler tanks with risers into the ceiling, a steam header and drop pipes along the west wall, feed pipes across to both tanks, two waste drums, and a spinnable feedwater valve wheel on a steel pipe-chase pillar. Guard railings (safety yellow) run along the corridor edge with a walk-in gap at y 14-15.5.
4. **East break and utility stretch** (x 22-32, y 5-17): a partition screen wall carries a cork bulletin board with pinned notes on one face and a two-door breaker cabinet on the other; behind it a break nook with a pedestal table, two shop stools, a soda can, a counter with a mug and an outlet, a tall red-door snack cabinet, a carriable trash bin, and a four-door locker run with a shelf inside each.
5. **Sector 7G operator bay** (x 3.7-12.3, y 23.4-27.5) and the **office approach**: see below. A crimson runner, a raised crimson pediment and two dark-wood pilasters with potted aloes dress the north office doorway. The lane north of the console (y 27.5-30) stays clear the whole way from the corridor to the office opening.

### The 7G console (the hero)

An original wraparound U, open to the south, in teal with cream worktops: a 6 m main desk (y 26.5-27.1) with a tall back upstand, and two wings running south to y 23.4. The upstand carries 18 batched indicator lights (red, green, amber, blue) in two clusters at standing eye height, with four more on each wing upstand facing the operator. Centred on the upstand is the **master panel** (cream, 2.4 x 0.85 m): two clicking dials, a smooth flow knob with 8 ticks (0-120 degrees), a big static boiler gauge with a red needle mark, a green start button, an amber vent button, a fat red scram button, and a long-travel klaxon lever. Personal clutter: a blue sheet-metal lunch pail and a blue ceramic mug (a real vessel) on the desk, a gooseneck work light and a little framed valley print on the wings, a dark anti-fatigue mat and a loose metal shop stool inside the U, and a two-drawer pedestal (bar pulls) under the desk. A big yellow warning sign panel with ink frame and abstract black glyph blocks hangs on the north wall over the bay.

## Props

| Prop | Real size | Tag | From |
|---|---|---|---|
| boiler tank a / b | ~1.3 x 1.55 x 4.6 h | fixed | models/hot_water_tank.glb (CC0), green repaint |
| tank risers | 0.26 dia x 1.6 | fixed | models/wood_pole.glb (CC0), steel repaint |
| steam header, drops, feed pipes | 0.3-0.4 square runs | fixed | spec boxes |
| waste drum a / b | 0.92 h | fixed | models/trash_can.glb (CC0), repainted |
| feedwater valve | 0.44 wheel | opens (spin) | models/round_plate.glb (CC0) + added wheel |
| punch clock | 0.3 x 0.45 | fixed | models/wall_box.glb (CC0) + clock face |
| master panel | 2.4 x 0.85 | opens | models/wall_box.glb (CC0) + 8 added controls |
| console drawers | 1.2 wide, 2 drawers | opens | cupboard, drawer_bars |
| breaker cabinet / snack cabinet / shift lockers | 2 m tall runs | opens | cupboards with shelves |
| operator stool, break stools | 0.62 seat | grabbable | models/shop_stool.glb (CC0) |
| lunch pail | 0.35 x 0.22 x 0.24 | grabbable | spec box, sheet metal |
| console mug, counter mug | 0.10 h, vessels | grabbable | models/mug.glb (CC0) |
| soda can | 0.12 h | grabbable | models/soda_can.glb (CC0) |
| punch card, sign-in clipboard | palm-size, paper | grabbable | spec boxes |
| break bin | 0.8 h | grabbable | models/trash_can.glb (CC0) |
| work light, valley print, aloes, pendant domes, vent, outlets | real sizes | fixed | CC0 models |

## Interactive

All through existing shared systems; **no new behaviours**:

- **Console drawers** (cupboard `drawers: 2`, bar pulls): slide south inside the U, self-close.
- **Breaker cabinet, snack cabinet, shift lockers**: hinged cupboard doors with shelves behind them (`swing: 90` where doors neighbour).
- **Master panel**: `knob` dials (detent clicks), a `knob` with `turns`+`ticks`, three `button` pushes (scram has a longer 2 cm travel), and a 4.5 cm-travel klaxon lever.
- **Feedwater valve**: a `spin` wheel with ratchet clicks, like the gym's wheel, reached through the railing gap.
- **Grabbables**: lunch pail, two mugs (vessels), soda can, punch card, clipboard, break bin, three stools; all rest on real surfaces with clearance.

## Easter eggs

None yet; pitched separately per CONTRIBUTING.

## Checks

- Ceiling 5.7-5.9; console worktop 0.76-0.80; security desk 0.98-1.02; break table 0.76-0.80; counter 0.92-0.96; bench 0.44-0.48.
- Tanks 4.4-4.8 tall; panel 0.8-0.9; valve plate 0.14-0.18; stool 0.58-0.66; punch clock 0.4-0.5.
- Seven cameras: up the corridor from the street door, the lobby desk, across the railing to the tanks, the operator's view of the panel, the long diagonal to the sector sign, the break nook, and the runner to the office.

## Headset walkthrough

- In at the `street` door, through the lobby (take the punch card off the desk), north up the guide lines; left through the railing gap to spin the valve wheel; back to the corridor, into the U from the south, work the panel, open the drawers, lift the lunch pail; out and round the east wing, along the clear north lane over the crimson runner and through the `office` opening. Detour: break nook cupboards and lockers.
- Try each knob, button, lever, drawer, door and grabbable; let go, throw, and "Tidy the house".
- Frame rate: PC VR target 90 Hz, floor 72. Decoration boxes are batched (`console lights`, `sector sign`, `floor lines`, `door stripes`, `bulletin`, `posters`, `cable trays`) so the dressing adds few draw calls. Not yet headset-measured; lead to run the tour after the first build.

## Open questions

- Palette is picked, not sampled; happy to adjust to a shared plant palette once more plant rooms exist.
- The `office` opening assumes the executive office spec declares the matching 2.0 x 2.3 square through both 0.06 walls at the same floor height.
- Shot approval and `house.json` entry are the lead's; build may want small nudges where model proportions differ from the estimates here (valve plate seating, aloe size).
