# Fire

There is one fire in the house. A candle, a gas ring, the grill, a pile of leaves and a burning curtain all follow the same rules, in every room, in the yards and in every season. Nobody marks a prop as burnable. A thing burns because of what it is made of.

## How it behaves

- **Heat builds up where a flame touches.** A quick pass leaves a small scorch. Hold the flame there, and the spot smokes, catches and burns by itself.
- **A burning patch is a flame like any other.** It heats what it touches, what is above it and what it can see. That is how fire crosses a doorway, a yard or a street. No thing lights up all at once.
- **Walls, doors and lids stop it.** So do metal, stone, glass and tiles. They take soot and never burn. The soot is thin, so you can still read an enamel sign after a fire.
- **What is burnt stays burnt** until you choose Tidy. Paper, cloth and leaves are eaten away, and your hand closes on what is left. Wood, furniture and roofs turn black and stay standing, so you never fall through a burnt floor.
- **Water cools and wets the place it reaches.** A wet patch does not catch before its water has boiled away. After rain, everything under the open sky stays wet for three minutes. A stream goes through a curtain or a hedge and leaves some of its water there. Each litre is used once, and the water ledger counts what is held, dried and turned to steam.
- **Fires go on without you.** What burns is worked out for every fire, near or far. Only the drawing has a limit: with many fires you see the flames that look biggest from where you stand.
- **Appliances are safe where they stand.** The grill, the fireplace, the stove, the candles and the furnace can burn for ever and light nothing around them. Put something in their flames, and it burns.

## What is made of what

`godot/lib/fuel.gd` holds one table. Each material says how hot it must get, how fast it warms, how long a patch burns, how strongly, and how much water stays on it.

| Material | Flame from a hand lighter lights it in about | A patch burns for | It ends as |
|---|---|---|---|
| paper, dry leaves | 1 second | 4 to 5 s | nothing |
| cloth | 2 to 3 s | 9 s | nothing |
| foliage (living plants) | 4 s | 14 s | black twigs |
| carpet, cushions, picture frames | 4 to 7 s | 40 to 70 s | black |
| wood | 9 s | 130 s | black |
| roof shingles | 13 s | 200 s | black |
| plastic, rubber | 20 to 30 s | 60 to 120 s | black |
| metal, glass, tiles, stone, brick, plaster, soil, grass, anything unknown | never | | soot |

The fire asks what a surface is made of in this order: the `burns` key, the `surface` or `material` of the part or the body, then the part's kind, its name and its paint. A room's build writes `wood` on each wall and trim whose spec names nothing, so there the name and the paint come first. Walls and trims are often drawn in one piece with many paints. There the paint at the place that the flame touches comes first, so a steel door between wooden ones does not burn. `Matter.surface()` is a different question: it names a sound, and calls anything unknown wood.

To change one part, give it `"burns"` in its room's spec ([room-spec.md](room-spec.md)). A body made in code has the meta `burns`. To add a material, add a line to the table.

## Where flames come from

| Source | Flame, high × wide | Heat | Close to it | Script |
|---|---|---|---|---|
| Candle | 3.6 × 1.7 cm | 0.06 kW | 32 kW/m² | `behaviours/candlestick.gd` |
| Hand lighter | 4.2 × 1.7 cm | 0.1 kW | 50 | `behaviours/grill_lighter.gd` |
| Stove ring | 5 × 13 cm | 2 kW at full | 30 × the dial | `behaviours/stove.gd` |
| Oven, toaster | no flame | | 7 and 11 | `stove.gd`, `toaster.gd` |
| Grill coals | 17 × 42 cm | 4 kW | 30 | `behaviours/barbecue.gd` |
| Fireplace logs | 30 × 30 cm | 12 kW | 30 | `behaviours/fireplace.gd` |
| Furnace, four burners | 8.8 × 5 cm each | 0.8 kW each | 30, only with its door open | `behaviours/furnace.gd` |
| Lighter fluid, each spot | 10 × 4 cm | 2 to 5 kW | 36 | `behaviours/lighter_fluid.gd`, `lib/fluid_trail.gd` |
| Leaves, each 24 cm square | up to 90 cm for a whole heap | grows with the heap | 30 | `lib/leaf_fire.gd`, `lib/burn_leaves.gd` |
| Flame jet | along the jet | 10 kW | 130 | `behaviours/scorchbug.gd` |
| Anything that burns, each patch | with its material and size | the table above | 50 | `lib/blaze.gd` |

Each keeps its own fuel, controls, colour, sound and feel. It hands the shared fire a `Flame` record (`lib/flame.gd`) and says what water does to it (`douse_at`).

**The grill's mushroom cloud** is a show and no fire. It adds no heat and lights nothing. The coals under it are the grill's only fire, before, during and after the cloud. Put them out while it still rises, and they stay out.

Electric things that only glow, such as candle-shaped lamps, chimney smoke, headlights and lightning are no fire either.

## How it is built

| File | Job |
|---|---|
| `lib/fire.gd` | the front door: what everything else calls (`Fire.light`, `Fire.wet`, `Fire.heat`, `Fire.spawn_puff`) |
| `lib/flame.gd` | one flame |
| `lib/fuel.gd` | what a surface is made of |
| `lib/burn_skin.gd` | what is remembered of one thing: small patches with heat, water, fuel left and char. `burn_weave.gd` is the same for cloth and `burn_leaves.gd` for leaves |
| `lib/blaze.gd` | the fire itself |
| `lib/blaze_view.gd` | flames, smoke, sparks, light on the walls and crackle, from fixed pools |
| `lib/scorch_patch.gd` | the finest small marks, 40 at most, only for the eye |

**Flames take turns.** A flame has up to twelve turns a second. In its turn it looks along a few rays and gives the heat of the time since its last one. There is a limit to all turns together: 360 a second on Quest and 2,880 on a PC. With more flames than that each comes round less often, with more heat each time, so a big fire goes on at the same speed.

**It costs nothing while nothing burns.** With no flame, no hot patch and no ember in the air, the Blaze and its view do not run. A patch exists only from the moment heat or water reaches it. The furnace behind its shut door does not count.

**The picture is not the state.** Flames, smoke, sparks and lamps come from pools (`POOL` in `blaze_view.gd`). What finds no place in them still burns. Damage is painted from the patches, on a second skin over the thing, so two houses that share a mesh do not share a burn.

**Layers.** Fire meets `HAND_WORLD`, loose and moving things, doors, cloth, and `FUEL`: solids that only a flame needs, such as leaves on a tree. Give a new solid that layer when hands must not feel it.

## Adding something

- **A prop that can burn:** do nothing. Name its material in the spec, as for its sound.
- **A new flame:** make a `Fire.Flame`, set where it is, how big and how strong, and call `Fire.light` and `Fire.put_out`. Give its owner a `douse_at(at, radius, litres)` that returns the litres it used. List its own bodies in `own`, so that it does not burn its own stand.
- **Something hot without a flame:** `Fire.heat(hit, flux, seconds, across)` for heat over time, `Fire.blaze.strike(...)` for a blow, `Fire.blaze.throw(...)` for a hot bit that flies.
- **Something that waits for a flame** (coals, a wick): `Fire.waits(self, true)`, and its `kindle(flame)` is called when one comes. It returns whether that flame was near enough.
- **Water:** `Fire.wet(at, normal, radius, litres, body, shape)` returns what the place took. The rest is still yours to put somewhere.

## Checks

`python tools/test_godot.py --room fire,fire-spread,fire-sources,fire-view,scorch,leaves,lighter-fluid`

- `fire`: paper lit by a flame, carried through a doorway, lights a coat. The first is put out, the second burns on. Again with wet paper, with a shut door, and with a thin sheet of steel. Water in a hedge. Things that scripts make: a tissue, a record cover.
- `fire-spread`: a fence, a leaf pile beside it, a wet break, embers, fires in rooms nobody sees, spent fuel, Tidy.
- `fire-sources`: every source in the table heats, is put out by water, and is safe in its place. The mushroom cloud, and water during it.
- `fire-view`: more fires than the pools can draw.
