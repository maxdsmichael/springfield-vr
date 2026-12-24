# Room sheet: Homer and Marge's bathroom

**Built.** The bathroom has a tub and shower, a vanity with a mirror cabinet, a toilet, a linen shelf and a laundry hamper.

## References

- Josh Weinstein's staff floor plan: the back row upstairs is three rooms of about the same width, their bathroom, Lisa's room and Bart's room. Theirs is the back left corner, over the TV room, and opens off their bedroom.
- The show's upstairs bathroom: a tub with a shower curtain on a rail, a toilet, a mirror cabinet, a rubber duck. The show never settles its colours, so this one takes the house's pink walls with the half bath's white and teal tiled floor (docs/style.md, "Half bath"), the classic look of an American bathroom of the time.
- Real sizes: an alcove tub is 1.52 × 0.76 m and about 0.5 m high, its inside about 0.4 m deep; a shower rail is about 1.95 m up; a toilet's seat is 0.40 to 0.43 m high; a mirror cabinet is about 0.5 m wide, 0.7 m tall and 0.12 to 0.15 m deep, its middle about 1.5 m up; a rubber duck is about 0.1 m long.
- The game supplies the two wall roses for the spout and shower rail, a wall outlet, a carafe for the pill bottle and a small kitchen box for the toothpaste.
- The basin, mat, linen shelf, hamper and goldfish picture are original CC0 models made with `tools/blender/make_bathroom.py`. The colours and these furnishings are our interpretation of the room.

## Size and shell

- **Room:** 3.2 m west to east by 4.0 m south to north. Kept from the size pass (2026-12-07): it sits over the TV room, flush with its west and north walls.
- **Ceiling:** 2.44 m.
- **Walls, floor, skirting:** the house's pink walls and skirting; 0.2 m floor tiles in off-white and teal, as the half bath's. Off-white wall tiles round the tub, up to 1.75 m, with a teal band on top.
- **Openings:**
  - parents bedroom: a doorway in the south wall, 1.00 m along, 0.90 m wide, 2.03 m high, with a real door (the shared doors part), round-topped, purple (`hall door`) with brass-yellow knobs (`hall knob`), in a frame of the skirting colour. It hangs from its west end and swings into the bathroom, up to 100°, and has a thumb-turn lock on this side. It makes `parents bedroom door`, `parents bedroom knob`, `parents bedroom knob beyond` (the bedroom's side), `parents bedroom lock` and `parents bedroom frame`. Unchanged from the size pass; the bedroom keeps its plain opening, `bathroom door`.
  - window: in the west wall, 1.20 m along, 0.80 m wide, sill at 1.20 m, 0.80 m high.
- **Where it sits in the house:** offset `[0, 0.6, 2.74]` (upstairs, 2.74 m up). South to Homer and Marge's bedroom.

## Layout

The door swings in beside the blue robe. The toilet faces west, 0.80 m from the south wall. The vanity sits farther along the same wall, centred under the mirror at 2.20 m. A teal splashback runs behind the basin. Three globes above the mirror switch on with the ceiling lamp.

The tub fills the north-west alcove. Its short east wall carries the taps, spout and end of the rail. The curtain hangs 5 cm inside the front edge, with its hem below the rim. The duck and soap sit on the rim. The arched shelf and hamper fit beside the alcove. The mat lies flat in front of the tub, leaving the middle of the room clear.

On the opposite wall from the vanity, an aloe sits on the window sill under a gold valance. Two towels hang between the window and the tub.

## Props

| Prop | Real size | Tag | From |
|---|---|---|---|
| tub | 1.52 × 0.76, rim 0.50 high (its front 8 cm thick), inside 1.30 × 0.60 × 0.40 deep (about 300 litres) | opens | built from sizes (`add` boxes), on a game tap handle (the spout's rose) |
| tub's spout, shower diverter pin, shower head, hot and cold taps, drain lever | taps 6 cm across, 0.77 m up on the tub wall; shower head at 1.68 m | knobs / slide | built from sizes (`add`) |
| tub wall and wall tiles | 0.12 thick, tiles to 1.75 m | fixed | built from sizes (`boxes`) |
| shower rail and curtain | rail 1.52 long at 1.95 m; curtain 1.46 wide, hem at 0.42 m, 8 cm below the rim | cloth (curtain) | built from sizes, on the game's other tap handle (the rail's rose) |
| toilet | as the half bath's: body 0.37 × 0.47, seat top 0.41, tank top 0.79 | opens | the half bath's toilet, turned to face west (`models/toilet_bowl.glb` and `add` parts) |
| paper roll and goldfish picture | frame 0.52 across, centre 1.50 up | unrolls / grabbable | shared paper roll and `fish_picture.glb` |
| vanity and oval sink | counter 1.14 wide and 0.54 deep, rim 0.865 up | opens / taps | shared two-door cupboard and `vanity_sink.glb` |
| toothbrushes, hand soap, clean washcloths and cleaner | brushes 0.19 long | grabbable | pole handles, soap bar, folded towels and bottle |
| bath mat | 1.18 × 0.66, 0.01 thick | fixed | `bath_mat.glb` |
| towels and robe | rail 1.39 up, peg 1.72 up | cloth | the house's towels and coat cut |
| linen shelf | 0.96 wide, 0.31 deep, bottom 1.12 up | fixed | `linen_shelf.glb` |
| folded towels, bubble bath, bath salts and flowers | bath towels 0.37 wide | grabbable | folded towels, bottles and dining room flowers |
| laundry hamper | 0.60 wide, 0.44 deep, rim 0.62 up | opens | `laundry_hamper.glb` with a hinged lid |
| mirror cabinet | 0.50 wide, 0.70 tall, 0.145 deep, from 1.15 to 1.85 m | opens | built from sizes (`add`), beside the game's wall outlet |
| hairspray | 0.05 across, 0.21 tall with its cap and nozzle | grabbable, metal | a two-tone can made from the pole model with a cap and nozzle |
| shaving cream | 0.056 across, 0.19 tall with its push cap; its spout points out of the cabinet | grabbable, metal | built from sizes (a teal can: the clean-room pole model, cut to size, with a shoulder, a white push cap and a spout with a dark hole) |
| pill bottle | 0.04 across, 0.09 tall | grabbable, plastic | game carafe, with a lid |
| toothpaste | 0.035 × 0.17 lying down | grabbable, plastic | game kitchen box, stretched, with a cap |
| rubber duck | 0.14 × 0.10 × 0.10 | grabbable, rubber | CC0 `.glb` model (`models/rubber_duck.glb`, smooth sculpted duck with wings, bill and eyes) |

## Interactive

- **Vanity.** The hot tap is on the left. Each handle turns a quarter turn. The sink drains as it fills and works independently of the bath. Both toothbrushes come out of the holder. The soap lifts off its dish. Open either cupboard door to get the cleaner or washcloths.
- **Laundry.** Pull either towel off the rail or the robe off the peg. Lift the knob on the hamper lid. Both stacks of folded towels, the bubble bath, salts and flowers lift off the shelf.
- **Beside the toilet.** Take the end of the paper and pull it out into the room. The round picture comes off the wall.
- **Door** (shared doors part). Take a knob and swing it; it latches shut with a click. Turn the thumb-turn a quarter on the inside and the shut door won't open.
- **Shower curtain** (cloth, a `curtain`; behaviour `shower_curtain` for its sound). Take it by its hem and draw it along the rail, or brush it aside with a hand: it slides on its rings and gathers there, and stays. Each ring is heard from its own place, and only while it slides (`curtain_ring_slide`, `curtain_ring_clink`, and `curtain_ring_scrape` under them): the kids' bathroom's curtain behaviour and sounds. It hangs across the tub at the start and after "Tidy the room", so the taps are behind it, as in a real bathroom: draw it first. It gives way to loose things: a hand within reach of the duck (or anything else loose) takes that, not the curtain, though its fingertip is in the cloth.
- **Bath taps and overhead shower** (behaviour `tap`, with a plug in, `"fills": 28`, as the kids' bathroom's tub, a pull-up shower diverter pin, and a drain lever). Turn the mirrored left hot (red, counter-clockwise) or right cold (blue, clockwise) handle on the tub wall: water runs from the spout into the tub, more the further you turn. Pull up the chrome diverter pin on the spout nose to send the water out of the overhead shower head in an angled multi-jet spray cone; shutting both taps drops the pin back down. The tub keeps its water and fills three quarters full in under half a minute full on, settling just under the brim instead of spilling. Turn a handle back and the water stays, seeping past the plug only very slowly.
- **Drain lever** (a knob with two stops, on the tub's end under the spout). Turn it over: it pulls the plug with a clunk and a gurgle, and the tub empties over about half a minute (`"drain": 0.2`). Turn it back to put the plug in and fill the tub again.
- **Toilet lid, seat and flush** (behaviour `toilet`, as the half bath's: the same prop, turned to face west). Lift the lid by its front; only then the seat. Push the handle down: the water swirls down a whirlpool with a rush and fills again with a hiss. Its spec is in rooms/half-bath/sheet.md. With [clips from your own episodes](../../docs/audio-and-clips.md), somebody in the kids' shower loses his cold water and is heard through the wall.
- **Mirror cabinet, hairspray & slippery soap bar** (`behaviours/mirror_cabinet.gd`, `mirror.gd`, `spray_bottle.gd`, `soap_bar.gd`). Take the mirrored door by its knob or its free edge and swing it open, up to 110° (`mirror_cabinet_open`): its mirror face renders a live zero-lag 3D planar stereo reflection that swings across the room with the door and steams up when the hot bath tap runs! Inside: Marge's blue `hairspray` can, Homer's teal `shaving cream`, a pill bottle and a tube of toothpaste. Taken in the hand, a can stands upright in the fist with its nozzle pointing forward, so the index finger lies on its push cap. Pull the trigger (or press the thumb button) and it sprays from the hole in its nozzle, the way the nozzle points, for as long as you hold it (`spray_mist`). The hairspray gives a fine mist that fades within half a metre, fogs the mirror and puts out a small flame. The shaving cream gives a rope of thick white foam that lands and piles up where it falls: in an open palm (then it rides on that hand), in the tub, on the floor (`lib/smears.gd`). It stays a minute and a half, then sinks away. The other palm rubbed over it, a towel or a tissue wipes it off; the running tap or shower rinses it away, and so does a hand held under one. On the tub's front rim beside the duck rests a pink `soap bar` (`models/soap_bar.glb`) that lathers under water and shoots out of a squeezing wet hand (`soap_slip`). Swung back nearly shut, the cabinet door closes itself (`mirror_cabinet_shut`).
- **Rubber duck** (a carried thing, rubber; behaviour `rubber_duck`). Picking it up to carry or place it is quiet; pull the trigger while holding it (or squeeze harder) and it squashes a little and lets out a squeak. Throw it and it squeaks once or twice as it bounces on the floor (the second bounce softer), never while merely rolling. Drop it in the bath water: it bobs up, rights itself and floats, its bottom 3 cm under the surface, and goes down with the water as the tub drains. It does no work while it lies still. After it is let go or knocked it asks four times a second whether it is in some water (any vessel), until it comes to rest. At rest in a dry tub, it waits for the tub to say its water has risen. Floating, it works each physics step only until it has sat nearly still on the water for half a second; then it is set exactly upright at its 3 cm draft (a few millimetres from where it bobbed), stays put with nothing running, and waits for the water to rise or fall a centimetre, something to strike it, or a hand.
- **Tidy the room** shuts and unlocks the door, draws the curtain and turns off both pairs of taps. It empties the tub, closes the drain and clears the foam. The seat and lids close, the bowl settles and the paper winds back. The cabinets close, the toiletries and duck return, the linen shelf refills and the towels and robe hang up again.

## Easter eggs

None.

## Checks

- The size checks cover the vanity, basin, towel rail, mat, shelf and hamper. The hand test runs both basin taps separately from the tub, lifts each brush, retrieves washcloths from the cupboard, opens the hamper, takes the robe and one towel, unrolls the paper and checks that tidying puts everything back.
- With all their parts (`whole`): the tub 1.45 to 1.60 m long and 0.72 to 0.80 m deep; the mirror cabinet 0.12 to 0.20 m deep and 0.60 to 0.80 m tall; the shower rail 1.45 to 1.60 m long.
- Toilet body 0.37 to 0.42 m high and 0.34 to 0.40 m wide (along the wall), its top 0.38 to 0.41 m off the floor. Rubber duck 0.10 to 0.16 m long, 0.07 to 0.11 m high, its top 0.55 to 0.62 m up on the rim. Hairspray 0.04 to 0.07 m across and 0.16 to 0.22 m tall. Shaving cream 0.05 to 0.08 m across (with its spout) and 0.16 to 0.21 m tall. Pill bottle 0.07 to 0.11 m tall.
- Four cameras look in from the doorway, across to the tub, towards the toilet and vanity and back towards the door.
- The room test, `godot/tests/rooms/parents-bathroom.gd`, works the door and its lock from inside; the toilet's lid, seat and flush; draws the curtain aside by its hem and listens for its rings; fills the tub from each tap, checks it keeps its water, then drains it with the lever and listens for the clunk and gurgle; fills it to the brim with a tap on and checks its overflow brings it down and nothing spills; opens the mirror cabinet, takes out the hairspray and shuts it again; takes the hairspray out again and checks its mist leaves the hole in its nozzle, the way it points, while the trigger is held; squirts shaving foam into an open palm and checks it lands there, piles up and rides on the hand, then rubs it off with the other palm; checks foam in the tub under the spout washes away when the tap runs, and foam at the far end stays; squeezes and throws the duck and listens for its squeaks, checks it stops watching for water once it lies still on the floor, drops it into a half-full tub and checks it floats upright on the surface, goes down with the water, settles and stops working, lies on the bottom of the empty tub waiting with nothing running, and floats up again as it fills; takes it off the water and floats it again; with the curtain hanging, takes the duck from the rim five ways (fingers north, north and nearer the room, down, south, west) and checks the curtain stays, then takes the curtain a little way off; then runs "Tidy the room" and checks everything is back, the pill bottle and toothpaste too, and the foam gone. The upstairs hall's test opens this room's door from the bedroom's side.

## Open questions

- The show's own colours for this bathroom, if a clean frame is ever found: they would replace the half bath's.
- The tub fills many times as fast as a real one, so it fills while you watch. A slower one would be truer but dull.
- A vessel keeps no more than it holds: a full cup or basin with water still pouring in spills a trickle over its brim, and stops a moment after the pouring does (a small change to the shared lib/vessel.gd, for every cup and basin). A tub never gets that far: its overflow keeps it under the brim. Vessel also says `level_changed` each time its water rises or falls a centimetre, so the duck can wait without working (another small, additive change to the same file).
- The clay shot from by the toilet (`2-tub`) shows a few short gaps in the ink along the tub's rim and the alcove wall's corner. They come from Blender's Freestyle lines in the clay render only: the app draws its own baked lines, and they are whole there.

## Sounds

The drain, lever and rubber duck use [recordings](../../godot/sounds/CREDITS.md). The mirror cabinet's (`mirror_cabinet_open`, `mirror_cabinet_shut`) and the shower curtain's (`curtain_ring_slide`, `curtain_ring_clink`, `curtain_ring_scrape`) are the kids' bathroom's; the toilet's are the half bath's.

| Sound | What it is |
|---|---|
| `duck_squeak` and `duck_squeak_take2` to `_take15` | the rubber duck squeezed: fifteen real squeezes of a rubber duck, one picked at random each time (a recording by ermfilm, CC BY 4.0: `godot/sounds/CREDITS.md`, cut by `tools/duck_takes.py`). Letting go makes no sound of its own |
| `duck_plop` | the duck dropped into the bath water |
| `drain_lever` | a bath's drain lever turned over: a metal clunk (behaviour `tap`, any bath) |
| `drain_gurgle` | a bath's water going down the drain (behaviour `tap`, any bath) |
