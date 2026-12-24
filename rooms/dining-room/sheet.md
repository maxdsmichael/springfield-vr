# Room sheet: Dining room

The table is set for dessert. A berry pie sits between two candles. Tea is ready on the sideboard, and there are spare cups on the rack opposite.

## References

- Josh Weinstein's staff floor plan (downstairs) for where the room sits: off the front hall, through to the kitchen.
- The show, seasons 3 to 8: a long table with a cloth and tall wooden chairs, a china cabinet, a hanging lamp over the table, pink walls and teal carpet like the halls.
- The game's own dining room, which supplies the table and its cloth, the six chairs and the rug. Its brass candlesticks stand in a wall niche in the game's version of the room.
- [Raccoonyx’s Fortnite tour, 5:39 to 6:30](https://www.youtube.com/watch?v=Xz12D2zDzSc&t=339s) for the grouping of dishes, tea service, flowers and picture light. See the [room-by-room notes](../../docs/references/fortnite-house-tour.md).

## Size and shell

- **Room:** 3.2 m west to east by 5.0 m south to north, as the shell was built: it fits between the front hall and the garage, under the kitchen. Narrow for a table and a hutch, so the hutch stands on the short north wall (below).
- **Ceiling:** 2.44 m.
- **Walls, floor, skirting:** the house's pink walls and teal carpet from docs/style.md, as the game's dining room has them.
- **Openings (unchanged):**
  - kitchen arch: north wall, 0.26 m along, 1.20 m wide, 2.10 m high
  - front hall arch: west wall, 0.05 m along, 0.80 m wide, 2.10 m high
  - bay window on the south wall, 0.80 m along, 1.60 m wide, sill at 0.80 m, 1.40 m high. The center pane stays fixed. The two angled sides open outward.
- **Where it sits in the house:** offset `[7.08, -5.24]` (ground floor). North to the kitchen, west to the front hall. No doors: both openings are arches, so no neighbour's spec changes.

## Layout

The table runs north to south on the rug, centred at x 1.6, y 2.35. The chandelier hangs 0.9 m above the cloth. The china hutch faces down the table from the north wall. The dimmer is beside the front hall arch.

The direct walk between arches is on the west. The arched rack projects 20 cm into the room and leaves the hall wall intact. On the east there is about 38 cm between the sideboard and the chair backs. Its doors hinge at the outer ends so they swing past the chairs. The centre is for drawers. The south window has a pair of yellow curtains.

## Props

| Prop | Real size | Tag | From |
|---|---|---|---|
| table, with its cloth | 0.91 × 1.74 × 0.75 | fixed | game, sized for six. The span filter skips four loose chair rungs. `tools/draw_tablecloth.py` redraws the hem with wider waves so it stays sharp on the short ends |
| six chairs | 0.44 × 0.46, 0.95 tall | grabbable (wood) | game, widened: the game's are tall and thin |
| high chair and teething ring | 48 cm wide chair, 12 cm ring | grabbable | original chair with a loose rubber ring on the tray |
| sugar pot | 15 cm tall | grabbable as one | original model with a fixed lid |
| rug | 2.1 × 3.2 | fixed, walked over | game |
| china hutch, top | 1.15 wide, 0.38 deep, 1.3 tall; capped body and capped wood door frames fitted with translucent glass panes | opens | game: the top of the glass-fronted display cabinet (the kitchen uses the whole one), repainted purple and blue |
| china hutch, cupboard below | 1.15 × 0.47 × 0.8, one drawer, two doors opening onto a hollow shelved interior with a centre stile | opens | built from sizes (`cupboards`), in the game sideboard's purple and blue |
| plates (three standing, three stacked), four glasses, a vase, a bowl | real sizes | grabbable (ceramic, glass) | game (the stacked plates are drawn) |
| carafe | 0.1 × 0.1 body, 0.24 tall with its stopper | grabbable (glass) | the game's square bottle from the cabinet, with a neck and a round stopper drawn on: a square decanter |
| two candlesticks | 0.33 tall with the candle | grabbable (metal) | game; the game's dark purple candles are drawn again in cream, so they read across the room |
| chandelier | 0.5 across, hangs to 1.64 m | fixed, swings | built from sizes round the game's small ceiling cup |
| dimmer | 8 × 11 cm plate, 4 cm knob | fixed, knob turns | the game's switch plate, its toggle replaced by a knob |
| six place settings | 23 cm plates, folded napkins and dessert spoons | grabbable | original tableware |
| berry pie in its dish | 29 cm across | grabbable as one | original model |
| sideboard | 2.26 m wide across the top | opens | built from sizes to suit the aisle |
| flowers and vase | 40 cm tall | grabbable as one | original model |
| tea service | 27 cm wide tray, two 9.5 cm tall cups | grabbable together or separately | original tray, game teapot and shared mugs |
| still life and picture light | 1.12 m wide frame | grabbable frame, fixed light | game picture and lamp mount, with a hood, bulb and pull chain built from sizes |
| arched plate rack | 1 m wide | fixed | original rack and flower platter, game stand and mills, shared cups and bowl |
| curtains | either side of the 1.6 m window | pull aside | original scalloped valance over two cloth panels |

The ten original models come from `tools/blender/make_dining.py`. The game's cabinet also held a radio, jars and a tin. Those have been taken out so the hutch holds only china and glass. Its square bottle became the carafe.

## Interactive

- Pick up a spoon or plate at any seat. Carry the pie to the sideboard. Its dish and crust stay together.
- The pink high chair waits by the window so all six chairs fit at the table. Carry the high chair with its blue ring or take the ring off the tray. The striped sugar pot beside the tea service stays closed.
- Carry the tray by its rim or handles. The pot and cups ride along. Lift one off, then let go near its spot to put it back. The cups can hold water from the kitchen tap. The teapot is sealed. `behaviours/tea_tray.gd` seats all three on the tray.
- Pull out the top drawer for spare linens. Open the cupboards at either end for serving bowls.
- Pull the brass ball under the picture lamp to switch it on or off. It has its own switch so it can stay lit when the dimmer turns the chandelier off. Lift the picture and let go near its place to hang it up again.
- Draw the curtains along the window. Tidying spreads them again and sets the table.

- **Chairs.** Grabbable, like the kitchen's: take one by the seat or the back and pull it out from the table, or lift and carry it. It is heavy and lags a little. Tidying puts them back.
- **China hutch** (`behaviours/hutch.gd`, door glass and sounds). Pull the brass knob on either side of the 5 mm gap between the doors to open that side. The two glazed upper doors have closed backs, solid meeting stiles and translucent glass panes (`hutch door glass`), and swing out on their hinges (up to 100°, so the east one stops short of the east wall); below them, the drawer slides out and the two lower cupboard doors open (up to 95°) onto a hollow interior with a shelf and centre stile. The plates, glasses, carafe (by its body, neck or stopper), vase, bowl and stacked plates inside can be taken out and carried; thrown hard, or dropped from high up, the china and glass break into chips. Let go near its place, a piece goes back. A glass door shuts with a knock and a chink of glass, a cupboard door with a dull knock. Tidying shuts everything and makes the china whole.
- **Chandelier** (`behaviours/chandelier.gd`, built on `lamp.gd`). It is the room's light, lit at the start, its four candle bulbs glowing. Bat it with a hand or with something in the hand, or throw something at it (the room test strikes it with a candlestick and throws one), and it swings on its chain with a knock on its brass, louder the harder it was struck. While it swings widely its arms and cups rattle softly each time it swings back. Then it settles.
- **Dimmer** (`behaviours/dimmer.gd`). A round knob on the wall. Twist it anticlockwise: it turns with the hand and stays where left, and every quarter of its half turn ticks and darkens the room a step (`House.dim`). At the far stop the lights and the chandelier are off. Back clockwise, they come up again. Tidying turns it back to full.
- **Candlesticks.** Grabbable brass: lift one, carry it, set it down. Taken by the candle, the whole candlestick comes up; the candle is fixed in it.

## Checks

- Ceiling 2.4 to 2.5 m. Table 0.73 to 0.77 m high, 0.9 to 1.0 m wide, 1.7 to 1.9 m long. Chair 0.9 to 1.0 m tall. Hutch top 1.1 to 1.3 m wide and 1.2 to 1.4 m tall, the whole hutch 2.05 to 2.2 m high, its counter at 0.82 to 0.85 m. Candlestick 0.28 to 0.38 m. Carafe 0.15 to 0.2 m (its body). Dimmer plate 0.1 to 0.13 m tall.
- The chandelier is checked by the room test, since the build's size check sees only the game's ceiling cup: its arms 0.45 to 0.6 m across, its foot 1.55 to 1.75 m off the floor (0.9 m over the cloth).
- Eight cameras cover the views from both arches, the window and the north-east corner, plus close views of the hutch, sideboard, plate rack and high chair.

## Open questions

- The hutch reuses the top of the game's display cabinet, which also stands whole in the kitchen. Repainted, it reads as a different piece, but it is the same shape. A different cabinet could be drawn from sizes instead.
- The chandelier's bulbs stay at full glow while the dimmer turns the room down (they only go out at off). Dimming the glow too would be a small change to the lamp.

## Sounds

| Sound | What it is | Made by |
|---|---|---|
| `dimmer_click` | the dimmer knob passing a step: a small soft tick | Kenney recording (godot/sounds/CREDITS.md) |
| `chandelier_knock` | the chandelier struck: a knock on its brass | recordings of an old metal lamp and a brass one, struck (godot/sounds/CREDITS.md) |
| `chandelier_sway` | the chandelier rattling each time it swings back, softer and softer | recording of a lamp (godot/sounds/CREDITS.md) |
| `hutch_glass_shut` | a glass door of the hutch shutting: a light knock and a rattle | recording of a cabinet door with glass (godot/sounds/CREDITS.md) |
| `hutch_door_shut` | a cupboard door of the hutch shutting: a dull knock and its catch | Kenney recording (godot/sounds/CREDITS.md) |

Reused: `knob_click` (a hutch door's catch as it opens), `slide_knock` and `slide_shut` (the drawer), `land_wood`, `land_metal`, `land_glass` and `break_glass` (chairs, candlesticks and china).
