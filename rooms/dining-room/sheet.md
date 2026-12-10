# Room sheet: Dining room

**Status:** built (first pass, 2026-12-06; checker fixes 2026-12-07, two rounds): the table and six chairs, the china hutch, the chandelier and the candlesticks are in, and everything the approved bullets name works. The tablecloth is redrawn sharp, the carafe is a square decanter, and the candles are cream. The carafe's stopper and the candles are fixed in place: taken by them, the whole thing comes up.

## References

- Josh Weinstein's staff floor plan (downstairs) for where the room sits: off the front hall, through to the kitchen.
- The show, seasons 3 to 8: a long table with a cloth and tall wooden chairs, a china cabinet, a hanging lamp over the table, pink walls and teal carpet like the halls.
- The game's own dining room, which supplies the table and its cloth, the six chairs and the rug. Its brass candlesticks stand in a wall niche in the game's version of the room.

## Size and shell

- **Room:** 3.2 m west to east by 5.0 m south to north, as the shell was built: it fits between the front hall and the garage, under the kitchen. Narrow for a table and a hutch, so the hutch stands on the short north wall (below).
- **Ceiling:** 2.44 m.
- **Walls, floor, skirting:** the house's pink walls and teal carpet from docs/style.md, as the game's dining room has them.
- **Openings (unchanged):**
  - kitchen arch: north wall, 0.26 m along, 1.20 m wide, 2.10 m high
  - front hall arch: west wall, 0.05 m along, 0.80 m wide, 2.10 m high
  - window: south wall, 0.80 m along, 1.60 m wide, sill at 0.80 m, 1.40 m high
- **Where it sits in the house:** offset `[7.08, -5.24]` (ground floor). North to the kitchen, west to the front hall. No doors: both openings are arches, so no neighbour's spec changes.

## Layout

The table runs north to south down the middle (centre at x 1.6, y 2.35), on the pink rug, with two chairs on each long side and one at each end. That leaves about 0.75 m to walk on each side of the chairs, from the front hall arch in the south-west corner to the kitchen arch in the north-west. The chandelier hangs over the middle of the table, its candles 0.9 m above the cloth. The china hutch stands on the north wall east of the kitchen arch, where it faces down the table and keeps both walkways clear. The candlesticks stand on the table. The dimmer is on the west wall beside the front hall arch, at switch height.

## Props

| Prop | Real size | Tag | From |
|---|---|---|---|
| table, with its cloth | 0.95 × 1.8 × 0.75 | fixed | game, drawn at a real six-seat size (the game's is 3.8 m long). The cloth's picture is redrawn by `tools/draw_tablecloth.py`, with fewer, wider and bolder waves in its hem, on a square picture, so they stay sharp on the shorter table and its short ends |
| six chairs | 0.44 × 0.46, 0.95 tall | grabbable (wood) | game, widened: the game's are tall and thin |
| rug | 2.1 × 3.2 | fixed, walked over | game |
| china hutch, top | 1.15 wide, 0.38 deep, 1.3 tall; capped body and capped wood door frames fitted with translucent glass panes | opens | game: the top of the glass-fronted display cabinet (the kitchen uses the whole one), repainted purple and blue |
| china hutch, cupboard below | 1.15 × 0.47 × 0.8, one drawer, two doors opening onto a hollow shelved interior with a centre stile | opens | built from sizes (`cupboards`), in the game sideboard's purple and blue |
| plates (three standing, three stacked), four glasses, a vase, a bowl | real sizes | grabbable (ceramic, glass) | game (the stacked plates are drawn) |
| carafe | 0.1 × 0.1 body, 0.24 tall with its stopper | grabbable (glass) | the game's square bottle from the cabinet, with a neck and a round stopper drawn on: a square decanter |
| two candlesticks | 0.33 tall with the candle | grabbable (metal) | game; the game's dark purple candles are drawn again in cream, so they read across the room |
| chandelier | 0.5 across, hangs to 1.64 m | fixed, swings | built from sizes round the game's small ceiling cup |
| dimmer | 8 × 11 cm plate, 4 cm knob | fixed, knob turns | the game's switch plate, its toggle replaced by a knob |

The game's cabinet held a radio, jars and a tin; they are taken out, so the hutch holds only china and glass. Its square bottle became the carafe.

## Interactive

- **Chairs.** Grabbable, like the kitchen's: take one by the seat or the back and pull it out from the table, or lift and carry it. It is heavy and lags a little. Tidying puts them back.
- **China hutch** (`behaviours/hutch.gd`, door glass and sounds). The two glazed upper doors have closed backs, solid meeting stiles and translucent glass panes (`hutch door glass`), and swing out on their hinges (up to 100°, so the east one stops short of the east wall); below them, the drawer slides out and the two lower cupboard doors open (up to 95°) onto a hollow interior with a shelf and centre stile. The plates, glasses, carafe (by its body, neck or stopper), vase, bowl and stacked plates inside can be taken out and carried; thrown hard, or dropped from high up, the china and glass break into chips. Let go near its place, a piece goes back. A glass door shuts with a knock and a chink of glass, a cupboard door with a dull knock. Tidying shuts everything and makes the china whole.
- **Chandelier** (`behaviours/chandelier.gd`, built on `lamp.gd`). It is the room's light, lit at the start, its four candle bulbs glowing. Bat it with a hand or throw something at it (the room test throws a candlestick) and it swings on its chain with a jingle of glass, then settles.
- **Dimmer** (`behaviours/dimmer.gd`). A round knob on the wall. Twist it anticlockwise: it turns with the hand and stays where left, and every quarter of its half turn ticks and darkens the room a step (`House.dim`). At the far stop the lights and the chandelier are off. Back clockwise, they come up again. Tidying turns it back to full.
- **Candlesticks.** Grabbable brass: lift one, carry it, set it down. Taken by the candle, the whole candlestick comes up; the candle is fixed in it.

## Checks

- Ceiling 2.4 to 2.5 m. Table 0.73 to 0.77 m high, 0.9 to 1.0 m wide, 1.7 to 1.9 m long. Chair 0.9 to 1.0 m tall. Hutch top 1.1 to 1.3 m wide and 1.2 to 1.4 m tall, the whole hutch 2.05 to 2.2 m high, its counter at 0.82 to 0.85 m. Candlestick 0.28 to 0.38 m. Carafe 0.15 to 0.2 m (its body). Dimmer plate 0.1 to 0.13 m tall.
- The chandelier is checked by the room test, since the build's size check sees only the game's ceiling cup: its arms 0.45 to 0.6 m across, its foot 1.55 to 1.75 m off the floor (0.9 m over the cloth).
- Five cameras: from the front hall arch to the kitchen arch, from the kitchen arch to the window, from the window to the hutch, from the north-east corner to the front hall arch, and close on the hutch.

## Open questions

- The hutch reuses the top of the game's display cabinet, which also stands whole in the kitchen. Repainted, it reads as a different piece, but it is the same shape. A different cabinet could be drawn from sizes instead.
- The rug is not in the bullets; it is the game's own rug from under its dining table, and is kept. Remove it if unwanted.
- Not built, beyond the bullets: the game's still-life painting with its picture light, and its sideboard with the vase of flowers and the tea set, would fill the long east wall. Curtains on the window.
- The chandelier's bulbs stay at full glow while the dimmer turns the room down (they only go out at off). Dimming the glow too would be a small change to the lamp.

## Sounds

| Sound | What it is | Made by |
|---|---|---|
| `dimmer_click` | the dimmer knob passing a step: a small soft tick | Kenney recording (godot/sounds/CREDITS.md) |
| `chandelier_jingle` | the chandelier knocked: its glass drops jingling | Kenney recording (godot/sounds/CREDITS.md) |
| `hutch_glass_shut` | a glass door of the hutch shutting: a light knock and a chink of glass | Kenney recording (godot/sounds/CREDITS.md) |
| `hutch_door_shut` | a cupboard door of the hutch shutting: a dull knock and its catch | Kenney recording (godot/sounds/CREDITS.md) |

Reused: `knob_click` (a hutch door's catch as it opens), `slide_knock` and `slide_shut` (the drawer), `land_wood`, `land_metal`, `land_glass` and `break_glass` (chairs, candlesticks and china).
