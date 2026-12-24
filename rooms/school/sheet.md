# Room sheet: Springfield Elementary (ground floor)

**Status:** built (entry hall, north-south locker corridor, furnished east classroom, delineated principal office door, playground portal)

## References

- Classic seasons 3 to 8 elementary school interiors: Season 3, "Bart's Friend Falls in Love" and "Separate Vocations" (the chequered main corridor, steel student lockers, drinking fountain, trophy case and classroom chalkboards); Season 5, "Sweet Seymour Skinner's Baadasssss Song" (the waiting bench and frosted-transom oak door outside Principal Skinner's office).
- Entirely original cartoon architecture built from procedural spec boxes, cupboards and clean-room CC0 models (`models/models.json`). No game files, extracted textures or show images are used.

## Size and shell

- **Room:** 22.0 m west to east by 15.0 m south to north (`size: [22, 15]`). One whole ground-floor building footprint divided by full-height collidable internal partitions (`"wall": true`).
- **Ceiling:** 4.0 m (`wall_thickness: 0.06`).
- **Walls, floor, skirting:** warm institutional cream plaster (`#EFE5CE`) above sage-green schoolhouse wainscoting (`#8FB09A`) and dark oak dado trim (`#6E4726`), dark oak skirting (`#6D4C33`), and 0.50 m chequered buff and sage vinyl floor tiles (`#EAE1CA` and `#CBD6C3`).
- **Openings:**
  - `street`: south wall, `from: 10.0`, `width: 2.0`, `height: 2.3`, `"type": "square"`, `"open": true`, centered in the 22.0 m south wall with no door leaf and an unobstructed entrance vestibule.
  - `playground`: north wall, `from: 10.0`, `width: 2.0`, `height: 2.3`, `"type": "square"`, `"open": true`, centered in the 22.0 m north wall at the far end of the main corridor.
  - All other outer walls remain solid so the town exterior renderer can place external facade windows.
- **Where it sits in town:** `offset: [-139, -5, -0.34]`, linking the south street to the north schoolyard playground.

## Layout

Stepping north through the `street` portal (`x: 10.0..12.0, y: 0.0`) places you in a 4.40 m-wide central entry hall and corridor (`x: 8.80..13.20`) running straight through to the `playground` opening (`x: 10.0..12.0, y: 15.0`).

- **Entry hall and Principal's Office facade (`y: 0.0..5.4`):** Flanking the entrance on the south pier stands the tall oak hall clock (`x = 9.30`). To the left on the west corridor wall (`x = 8.80`) stand the oak waiting bench (`y: 0.50..1.90`), a framed landscape print above it, the closed Principal's Office oak door (`y: 2.20..3.24`) with dark-oak casing, brass kickplate, brass doorknob and frosted overhead transom window, and a velvet-backed school trophy case (`y: 3.55..5.15`). To the right (`x = 13.20`) sit the visitor reception console, hall trash can and the rear classroom doorway (`y: 1.80..2.90`).
- **Principal's Office door sign panel (for Lead):** The upper face of the closed Principal's Office door carries a clean, unobstructed ivory plaque panel (`principal door sign panel`, `x: 8.836..8.846, y: 2.40..3.04, z: 1.36..1.74`). Its exposed east face lies at `x = 8.846`, centered at `[8.846, 2.72, 1.55]` (`0.64 m` wide along `y`, `0.38 m` high along `z`, facing east `+x`).
- **Mid-corridor lockers and playground connection (`y: 5.4..15.0`):** Steel-blue student lockers line the west wall (`y: 5.55..11.30`), including a working two-door locker unit (`y: 5.55..6.75`) holding a sneaker and homework. Opposite on the east corridor wall are a cork bulletin board with pinned flyers and a porcelain wall drinking fountain (`y: 6.15..6.85`). Closed doors at `y: 12.20..13.24` on both corridor walls keep the unbuilt north-west classroom and north-east staff room closed while framing a clear approach to the `playground` exit.
- **Furnished east classroom (`x: 13.32..22.00, y: 0.00..11.48`):** Reached from the entry hall via the open rear doorway (`y: 1.80..2.90`) or the front classroom doorway (`y: 9.20..10.22`, fitted with an interactive oak door starting open at 85 degrees). Six two-student maple desks with steel legs face the 5.80 m slate-green north chalkboard (`x: 14.70..20.50`), alphabet banner, wall clock and pull-down geography map. The teacher's desk stands at the front-west (`x: 14.80..16.45, y: 9.20..10.00`) with a three-drawer pedestal, spinning world globe, gooseneck task lamp, lesson folio and red mug. Along the east and south walls sit a working four-door supply cupboard, a biology nature table with a pony skeleton and aloe plant, a low library bookshelf, a reading beanbag and a music-corner alto saxophone.

## Props

| Prop | Real size | Tag | From |
|---|---|---|---|
| `chalk eraser` | 0.16 × 0.056 × 0.042 m | grabbable (wood + felt) | `models/wall_box.glb` (CC0) grip + joined felt pad on the chalk ledge at `[17.20, 11.395, 0.901]` |
| `chalk box` | 0.14 × 0.07 × 0.054 m | grabbable (paper) | built from sizes on the chalk ledge at `[18.12, 11.40, 0.901]` |
| `classroom globe` | 0.23 × 0.26 × 0.34 m | opens (`spin`) | `models/wall_box.glb` (CC0) base + spinning globe and continents on the teacher's desk |
| `teacher mug` | 0.11 × 0.09 × 0.105 m | grabbable (ceramic, vessel) | `models/mug.glb` (CC0), painted apple-red on the teacher's desk |
| `lesson book` / `student workbook` | 0.32 × 0.21 × 0.04 m | grabbable (paper) | `models/sheet_music.glb` (CC0) on the teacher's and front student desks |
| `teacher ruler` | 0.30 × 0.04 × 0.01 m | grabbable (wood) | `models/bench_rule.glb` (CC0) inside the top teacher desk drawer |
| `classroom front door` | 1.00 × 0.035 × 2.21 m | opens (`Door` hinge) | `models/air_vent.glb` (CC0) host + oak door and brass knobs, open 85° at start |
| `hall locker pair` | 0.42 × 1.20 × 1.82 m | opens (2 doors, 2 shelves) | built-in `cupboards` with `locker sneaker` and `locker homework` inside |
| `classroom cupboard` | 0.55 × 2.40 × 0.88 m | opens (4 doors, 1 shelf) | built-in `cupboards` with `art smocks`, `tempera paint` and `paint water bowl` |
| `teacher desk pedestal` | 0.50 × 0.70 × 0.72 m | opens (3 drawers) | built-in `cupboards` under the teacher's oak desktop |
| `biology skeleton` / `biology plant` | 0.34 × 0.58 × 0.42 m | fixed / grabbable | `models/pony_skeleton.glb` and `models/potted_aloe.glb` (CC0) on the science table |
| `reading beanbag` / `music saxophone` | 0.90 m / 0.76 m | fixed | `models/beanbag_chair.glb` and `models/saxophone.glb` (CC0) in the south-east corner |
| `reception console` / `hall clock` | 0.94 m / 2.01 m | fixed | `models/entry_console.glb` and `models/longcase_clock.glb` (CC0) in the entry foyer |
| `hall ceiling lamp 1..3`, `classroom ceiling lamp 1..4`, switches | 0.40 m / 0.115 m | fixed / moves | `models/ceiling_dome.glb` and `models/light_switch.glb` (CC0), behaviours `lamp` and `light_switch` |

## Interactive

- **Chalk eraser and chalk box:** Reach to the chalkboard ledge (`z = 0.90 m`, `[17.20, 11.395, 0.901]`) to pick up the wooden-backed felt chalk eraser or the box of chalk, carry them between desks, or toss them across the classroom.
- **Teacher's desk and spinning globe:** Pull open any of the three drawers on the teacher's desk to find the 30 cm wooden ruler inside the top drawer, slap or turn the world globe to set it spinning on its axle, and pick up the apple-red ceramic mug or open lesson book.
- **Hallway lockers and classroom cupboards:** Swing open the two working corridor locker doors (`x = 9.22, y: 5.55..6.75`) to grab the blue canvas sneaker or stack of homework, and open the four east classroom cupboard doors to reach the folded art smocks and tempera paint tin.
- **Classroom door and room lighting:** Swing and latch the front classroom door (`y: 9.20..10.22`) by either brass knob, or tap the entry hall and classroom light switches (`z = 1.20 m`) to toggle the ceiling domes.

## Easter eggs

None yet.

## Checks

- Ceiling between 3.95 and 4.05 m.
- Key sizes and surface heights: chalk ledge top 0.88 to 0.92 m, teacher's desk top 0.74 to 0.78 m, student desks 0.66 to 0.70 m, supply counter top 0.89 to 0.93 m, waiting bench seat 0.43 to 0.47 m, chalk eraser 0.15 to 0.17 m long.
- Six comparison cameras:
  1. `1-street-to-entry-hall`: inside the south entrance looking north past the Principal's Office door and lockers to the playground opening.
  2. `2-principal-office-door`: across the entry foyer framing the waiting bench, Principal's Office door (with its clear sign panel) and trophy case.
  3. `3-playground-back-to-street`: from the north playground vestibule looking south down the locker corridor.
  4. `4-classroom-rear-to-chalkboard`: from the rear classroom doorway looking north-east across the student desks to the chalkboard and teacher's desk.
  5. `5-chalkboard-and-eraser`: close view of the teacher's desk, spinning globe and chalk eraser on the chalkboard ledge.
  6. `6-classroom-front-to-reading-corner`: from beside the chalkboard looking south-east over the desks, science table, supply cupboards and reading corner.

## Headset walkthrough

- Walk in through `street` (`x: 10..12, y: 0`), inspect the Principal's Office door and clear sign panel on the left, and continue straight out through `playground` (`x: 10..12, y: 15`) and back.
- Open both working hallway lockers, lift out the sneaker and homework, then enter the east classroom and walk freely up and down every student desk aisle.
- Pick up the `chalk eraser` and `chalk box` from the chalkboard ledge, spin the `classroom globe`, open the teacher's top drawer to take the `teacher ruler`, swing and latch the front classroom door, and use Tidy the house to verify everything resets cleanly.

## Open questions

- Principal Skinner's office (`x: 0.0..8.68, y: 0.0..7.44`) and the two north rooms are sealed behind full-height partitions until their own interior milestones are scheduled. Lead can attach the Principal's Office sign directly to the clear plaque face at `[8.846, 2.72, 1.55]`.
