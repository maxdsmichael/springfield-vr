# Room sheet: mansion

**Status:** draft (spec written, ready for the lead to add to the shared manifest and build)

The ground floor of the old mansion on the hill: a double-height entry hall with a grand marble stair up to a
gallery, a finished reception room in the west wing, and a library in the east wing. Entirely original
clean-room architecture and dressing: no game geometry, no show captures, no logos, no character likenesses.
The estate approach outside the street opening is the exterior artist's.

## References

- Original design. The aim is the classic cartoon "old money" interior: burgundy walls over ivory wainscot,
  chequered marble, gilded rails, and one theatrical painted vista facing the gallery. Palette is flat cartoon
  fills written into the spec (provisional until docs/style.md gains this building's page), deliberately
  contrasting the plant office's sage-and-walnut scheme.

## Size and shell

- **Room:** 22 m west to east by 17 m south to north: one building floor, divided by two full-height
  partitions at x 7 and x 15 into reception (west), entry hall (centre) and library (east). Each partition has
  a 3 m wide, 3 m high cased gap; the library gets a second gap at its north end.
- **Ceiling:** 5.60 m. Floor is 0.7 m chequered marble (ivory and dark green); walls deep burgundy; skirting,
  trim and ceiling ivory.
- **Wall thickness:** 0.06 m.
- **Openings:** one, named `street`: a square opening, 2.0 m wide by 2.3 m high, centred in the south wall
  (`from` 10.0), `open: true`, no door leaf, approach kept unobstructed. All other outer walls solid; the
  exterior renderer adds the outside windows.
- **Where it sits:** offset `[-136, 85, -0.34]`. The lead owns `house.json`; this room is not added there here.

## Layout

- **Entry hall (x 7–15):** a crimson runner from the street door to a grand six-step marble stair (rise 1.2 m)
  onto a gallery landing guarded by gilded railings. Facing the landing, high on the north wall, the signature
  view: a huge gold-framed painted vista of sunlit hills — best seen from the gallery, and visible over the
  stair from the front door. A gilded chandelier hangs over the hall. Twin ivory plinths with brass urns flank
  the entrance; a longcase clock (working hands, weights and pendulum) and a console with the day's mail stand
  against the east partition; ivory wainscot lines the hall at hand height.
- **Reception (west wing):** a full-height chimney breast on the west wall with a slate hearth, two split logs
  in the firebox and an ivory mantel carrying a vase of flowers; a burgundy three-cushion sofa you can sit on
  faces the fire over a woven rug, flanked by two velvet armchairs; a low tea table is laid with a tea tray,
  two cups that ride the tray, a sugar pot, a dessert plate and a berry pie; a sideboard with doors and a
  drawer under an arched plate rack with a display plate; a writing desk with two working drawers, a stool,
  an inkwell and stationery under a framed valley print; a gooseneck floor lamp with a push button.
- **Library (east wing):** two tall built-up bookcases with colour-banded book rows on the east wall, a legged
  reading table with an atlas and a red ledger, a velvet reading chair, a trophy cabinet with two gold cups on
  top, a three-drawer map chest with a potted plant, and a goldfish picture on the north wall.

## Props

| Prop | Real size | Tag | From |
|---|---|---|---|
| grand stair + gallery landing | 3 × 4.9 m, rise 1.2 m | walkable | `stairs` + wall box + 7 `railings` |
| couch | 2.1 m sofa | fixed, couch | models/sofa.glb (CC0) |
| grandfather clock | 2.01 m | fixed, grandfather_clock | models/longcase_clock.glb (CC0), front-hall assembly translated |
| floor lamp | 1.6 m | fixed, lamp | models/floor_lamp.glb (CC0), gym assembly translated |
| light switch | 0.115 m | moves, light_switch | models/light_switch.glb (CC0) |
| ceiling lamp hall / reception / library | 0.6 m domes | fixed, lamp | models/ceiling_dome.glb (CC0) |
| tea tray + tea cup south/north | 0.27 m tray | grabbable, tea_tray | models/tea_tray.glb + mug.glb (CC0) |
| sugar pot, dessert plate, berry pie, mantel flowers, display plate | hand-sized | grabbable | CC0 models |
| hall console + mail | 0.94 m console | fixed / grabbable | entry_console.glb + letters.glb (CC0) |
| valley print, goldfish picture | 0.84 / 0.52 m | grabbable, has_place | CC0 models |
| sideboard, writing desk, trophy cabinet, map chest | counter-height | opens | built from sizes (`cupboards`) |
| urns, logs, trophy cups, inkwell, stationery, atlas, red ledger, stool | hand-sized to 6 kg | grabbable | boxes |
| chandelier, vista mural, wainscot, book rows, runner | room-scale dressing | decoration (batched) | boxes |

## Interactive

- **Sit by the fire** (`behaviour: couch`): squeeze a hand on a sofa cushion to sit facing the hearth; stick or
  stepping away stands you up.
- **Tea service** (`behaviour: tea_tray`): the tray at (4.15, 8.50, 0.46) carries `tea cup south` and
  `tea cup north`; lift a cup off, or carry the whole tray with the cups riding it.
- **Floor lamp** (`behaviour: lamp`): red push button on the switch block at (5.73, 10.52, 1.00).
- **Light switch** (`behaviour: light_switch`) at (12.30, 0.03, 1.20): switches all three ceiling domes.
- **Grandfather clock** (`behaviour: grandfather_clock`): take the minute hand and turn it to set the house
  time; knock the brass weights.
- **Working doors and drawers** via shared cupboard parts: sideboard, writing desk, trophy cabinet, map chest.
- **Grabbables** on clear surfaces: logs in the firebox, urns on the plinths, trophies, books, pictures
  (both `has_place`), mail, stationery, inkwell and stool.

## Easter eggs

None yet; propose by issue first.

## Checks

- Ceiling 5.55–5.65 m. Tea table 0.44–0.48 m; sideboard 0.96–1.00 m; reading table 0.76–0.80 m; gallery landing
  1.18–1.22 m; trophy cabinet 0.98–1.02 m. Couch 2.0–2.2 m wide; clock 1.9–2.1 m tall; tray 0.25–0.29 m.
- Six cameras: entrance up to the gallery; the signature view back south from the landing; the reception
  hearth; a close-up of the tea table; the library from its arch; the clock and console across the hall.

## Headset walkthrough

- Enter from the street, walk the runner, climb the stair, lean on the gallery rail, take in the vista, and
  come back down; the entrance stays clear.
- Sit on the sofa and stand up; carry the tray with cups; press the lamp button; flip the switch; set the
  clock; open every cupboard door and drawer; hang both pictures back; throw a log and tidy the house.
- Not yet run: this room still needs the lead's `house.json` entry, a build, and shots approved.

## Open questions

- Palette is provisional; move it into docs/style.md when this building gets its page.
- The estate approach south of the street opening is the exterior artist's; the opening is declared `open` and
  must meet a 2.0 × 2.3 square opening in that room's north wall.
- The stair rails stand inside the flight footprint per docs/room-spec.md; check their look on the build.
