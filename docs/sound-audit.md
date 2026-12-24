# Sound audit and sourcing list

This is a source and code inventory for the shipped sound effects. Keep means the sound fits its use on paper or has a suitable direct recording. Replace marks a synthesized or approximate sound where a better recording is wanted. Ear checks on Quest are still open. The [credits](../godot/sounds/CREDITS.md) link to the source of every newly edited take. The TV and record player also accept local media, so those files depend on the installation.

## Shelter water cooler

For a listening check, run the PC town with `--run-shot-script res://tests/town/shelter.gd --tap-view`. Each pair of knocks hits the same two spots at 18, 9, 4.5 and 0 litres. Use `--pour-view` to hear a pour and a bubble.

Tap the side with a knuckle, or aim at it and tap Q on desktop. Halfway through the jug, alternate above and below the line. Listen for the hollow ring above it, a short thud below and a blend right at the line. Keep tapping the same spot as the level falls. The ring gets lower as the air space grows. The thud gets lighter as the water drains. Lift the jug, tip it sideways and try both sides again. Check the balance and location in the headset.

Keep `cooler_glug`. It is a recording of a bubble in a water cooler. The edited take has one distinct low glug. From a full jug, tap the blue button briefly. Only the pour should sound. Hold it until a large bubble leaves the neck. Listen for the glug there, separate from the stream hitting the cup. Release the button and watch the bubble finish rising. Check the balance in the headset.

On PC, pour the same stream onto tile from one inch, ten inches and ten feet. Listen for more spray as the drop gets longer. Open the tap further at a fixed height. The sound should fill out and deepen. Listen for one splash as the stream establishes itself. A trickle should tick on a dry tile, then plop when it hits standing water. Check the balance with the cooler bubble in the headset.

## Town seasons

The film uses the existing outdoor recordings, including rain, winter wind
and thunder. The wipers of the film's own cars are silent. `car_wiper_wet_out` and
`car_wiper_wet_back` have the rub on the glass as well as the thump, so they
could be used there.

The sky bursts are silent. A distant outdoor fireworks recording with a
clear licence is still needed. Listen from the square and behind closed
windows once one is available.

## The parks

The fountain, the drinking fountains, the ducks and the playground are
silent. Wanted, with a clear licence: a tiered stone fountain close up, a
thin spout into a basin, a few quiet ducks on a pond, a swing's chain in
light wind, and steps on a wooden boardwalk.

## Signs of life in town

The pigeons take off, the lawn sprinklers turn and the ducks paddle in silence.
We still need recordings of pigeon wings clapping as they take off, an
oscillating lawn sprinkler on grass, a mallard and washing flapping on a line.

## Tyres and wheels

A wheel in a puddle plays the recorded hand splashes. A locked tyre plays
`drive_skid` on a dry road. Tyres on snow and spray from a wet road are silent.
So is the bump when the sedan hits something: you feel it in both hands. We
still need recordings of a car on packed snow, a car passing on a wet street
and a slow bump against a car's body.

## The car and the board

These sounds were chosen by measuring them and looking at pictures of them. Only some of them have been heard. The board plays its own, `godot/town/vehicle/engine_voice.gd` plays the engine, and `godot/town/vehicle/family_car.gd` most of the others. `drive_gravel`, the turn signal, the parking brake, the window cranks and `car_key_in` still wait for their code.

Each file has its own line under [Packaged effects](#packaged-effects). Start with the weak ones: `drive_road` and the three drags. Then the new ones: both bumps, the wet wipers, the gear lever, the horn, the four pushes and `skateboard_roll_carpet`. Listen to each loop for five rounds. A stone, a tick or a dip that comes round again is a fault. Let the engine go slowly from idle to full gas and back. Listen for the places where one loop takes over from the next.

## School and church signs

The glass hinge, catch and press-in letters are silent. We still need
recordings of a hinged sign case and plastic type clicking into slots.
Loose type uses the usual plastic contact sounds.

## Urinals at Moe's

Both valves currently share the recorded `toilet_flush.ogg` with the toilets.
Each bowl plays it at the porcelain through the men's room bus, without a
cistern refill. Compare the tail inside with the door closed and open. From
the landing, closing the door should make the flush quieter and duller.
Listen for any tank sounds that would warrant a dedicated flush valve take.

## Pool at Moe's

Try a soft cut, a hard break, a bank and a scratch. Listen for the initial crack at the rack, separate impacts moving apart and the return coming from below. The roll on open cloth should fade away as the white slows.

| File | Listening check |
|---|---|
| `pool_cue_1.ogg` | Keep. CC0. Cue tip at the white. |
| `pool_cue_2.ogg` | Keep. CC0. Alternate cue strike. |
| `pool_break.ogg` | Keep. CC0. Rack impact without the cue lead-in. |
| `pool_ball_1.ogg` | Keep. CC0. Single clack. |
| `pool_ball_2.ogg` | Keep. CC0. Isolated second contact. |
| `pool_ball_3.ogg` | Keep. CC0. Quieter ball contact. |
| `pool_rail.ogg` | Keep. CC0. A dull rebound at the rail. |
| `pool_pocket.ogg` | Keep. CC0. Ball dropping in. |
| `pool_return.ogg` | Keep. CC BY 3.0. Return mechanism under the bed. |
| `pool_roll.ogg` | Keep. CC BY 4.0. Ball rolling on the cloth between the cue strike and first impact. |

## The Kwik-E-Mart

Walk in from the street and stand still. Listen for one bell over the sliding doors, then the coolers around the walls. Step back into the doorway and wait. The bell should stay quiet until you leave and return. Fill a cup at the frozen drink machine and stop halfway. Ring up 2.99, press CASH and push the drawer home. Press F8 for a power cut. Every hum should stop together. These cuts were chosen from spectrograms and measured levels, so an ear check on speakers and on a headset is still open.

| File | Listening check |
|---|---|
| `shop_door_open_1.ogg` | Keep. CC0. Automatic sliding doors opening. The motor runs for as long as the doors move. |
| `shop_door_open_2.ogg` | Keep. CC0. Automatic sliding doors opening. The motor runs for as long as the doors move. |
| `shop_door_close_1.ogg` | Keep. CC0. The same doors closing, with the thump as they meet. The thump lands as the two panes touch. |
| `shop_door_close_2.ogg` | Keep. CC0. The same doors closing, with the thump as they meet. The thump lands as the two panes touch. |
| `shop_bell_1.ogg` | Keep. CC0. The bell over a shop door. One ring for each visit. Waiting in the doorway does not repeat it. |
| `shop_bell_2.ogg` | Keep. CC0. The bell over a shop door. One ring for each visit. Waiting in the doorway does not repeat it. |
| `shop_bell_3.ogg` | Keep. CC0. The bell over a shop door. One ring for each visit. Waiting in the doorway does not repeat it. |
| `till_key_1.ogg` | Keep. CC0. A key going down on an antique cash register. Short and dry, with a different take each time. |
| `till_key_2.ogg` | Keep. CC0. A key going down on an antique cash register. Short and dry, with a different take each time. |
| `till_key_3.ogg` | Keep. CC0. A key going down on an antique cash register. Short and dry, with a different take each time. |
| `till_key_4.ogg` | Keep. CC0. A key going down on an antique cash register. Short and dry, with a different take each time. |
| `till_key_5.ogg` | Keep. CC0. A key going down on an antique cash register. Short and dry, with a different take each time. |
| `till_open_1.ogg` | Keep. CC0. An antique till drawer springing out, with its bell. The bell keeps its full decay. An open drawer does not ring again. |
| `till_open_2.ogg` | Keep. CC0. An antique till drawer springing out, with its bell. The bell keeps its full decay. An open drawer does not ring again. |
| `till_open_3.ogg` | Keep. CC0. An antique till drawer springing out, with its bell. The bell keeps its full decay. An open drawer does not ring again. |
| `till_shut_1.ogg` | Keep. CC0. The same drawer pushed home. Heavier than a kitchen drawer. |
| `till_shut_2.ogg` | Keep. CC0. The same drawer pushed home. Heavier than a kitchen drawer. |
| `slush_motor.ogg` | Keep. CC0. A frozen drink machine running in a gas station. A low steady note at the machine. No swell or dip at the join. |
| `slush_pour.ogg` | Keep. CC0. A soda fountain pouring. Starts and stops with the paddle. The note rises as the cup fills. |
| `cooler_glug.ogg` | Keep. CC BY 4.0. One bubble from a water cooler, heard at the neck of the shelter jug. |
| `drip_pool_1.ogg` | Keep. CC0. Single drop in standing water. |
| `drip_pool_2.ogg` | Keep. CC0. Single drop in standing water. |
| `drip_pool_3.ogg` | Keep. CC0. Single drop in standing water. |
| `drip_stone_1.ogg` | Keep. CC0. Drop on bare concrete. |
| `drip_stone_2.ogg` | Keep. CC0. Drop on bare concrete. |
| `drip_stone_3.ogg` | Keep. CC0. Drop on bare concrete. |
| `jug_air_1.ogg` | Keep. CC0. Hollow tap on a nearly empty water jug. |
| `jug_air_2.ogg` | Keep. CC0. Second jug knock. |
| `jug_air_3.ogg` | Keep. CC0. Third jug knock. |
| `jug_water_1.ogg` | Keep. CC0. Short plastic bottle tap. |
| `jug_water_2.ogg` | Keep. CC0. Second short bottle tap. |
| `jug_water_3.ogg` | Keep. CC0. Third short bottle tap. |
| `cooler_hum.ogg` | Keep. CC0. A grocery store fridge. Quiet enough to talk over. Three places start at different points. |
| `vending_hum.ogg` | Keep. CC0. A vending machine. Only clear within a few steps of the machines. Also the love tester at Moe's, while its lamps climb. |

## What plays in the house

Lift each receiver and pass it between hands. The hook releases once at the base. The dial tone travels with the receiver. A gentle return should give one solid landing and end the tone. Drop it away from the cradle to hear the ordinary impact instead. Try each light switch twice in both directions. Each throw should be quieter than a nearby appliance. A held finger stays quiet, as do the menu's light settings.

| Action | Where the sound comes from | What to listen for |
|---|---|---|
| Lift each hood and rear lid, then close it gently and firmly | Kenney's metal latch and tin release, tin catch and heavier metal stop. | Listen for one release at the catch. Regripping a supported lid should stay quiet. Check that a firm close has more weight. |
| Open a bedroom door slowly, then shut it gently and firmly | Two recorded handle turns, three wood catches and two slams. | The handle sounds on the side you take. Travel stays quiet. Only a hard close slams. |
| Rap the front door, then the wood wall beside it | The door keeps its three original wood knocks. The wall uses those same takes at the point the knuckles cross the wall. | A gentle tap is quieter than a hard rap. Pulling back, sliding a hand along the surface and resting on it are quiet. |
| Rap the oven, fridge or dishwasher | The appliance body and its metal panels use three recorded knuckle impacts on a metal enclosure. The oven door inherits the stove material. | A short, hollow metal response. The timer bell belongs to the timer. |
| Pat the couch, armchair or bed | Three recorded pillow-on-couch impacts play at the contact. A hard prop landing on the upholstery also gets a damped impact. | The cloth taps are about 7 dB below the metal taps at the same speed. |
| Drop the glass from the kitchen rack onto tile | Three full glass drops for a firm landing. Light contacts keep the short clinks. | Try 10 cm, 85 cm and 1.5 m. The first two should sound different. The last should break once. A rug muffles an intact landing. |
| Tap a ceramic basin or a hard plastic appliance casing | Ceramic uses three individual taps on a cup. Plastic uses three taps on containers. Glass keeps the light glass takes. | A small transient with the material's own decay. Very light touches stay quiet. |
| Lower and release the toaster | The lever catches and the spring releases at the lever. The toaster's own timer bell follows the release. | The recording starts at the strike and keeps the bell's decay. |
| Drop the grill or its lid | Sheet metal rings, so the grill and its lid play their own recorded clang when they land on the patio or anything hard, not the surface's knock. | The 14 kg grill and the 2.7 kg lid both clang. On the grass, a rug or a bed the soft landing wins. |
| Use the microwave | Each successful door release and closure plays its own recording at the latch. The keypad, fan and completion signal have separate takes. | Pull the handle, then try the bar. Check for one release and a lower closing clunk. Repeat during a blackout. The keypad should stay silent. A powered fault uses its appliance beep alone. |

The chandelier knocks where it is struck, and rattles softly 0.3 s later if that set it swinging. Bat it gently and hard. The glass-front hutch and the bathroom cabinet now play recordings of such things. Nobody has listened to these three yet. The toilet seat closes with plastic against ceramic.

A hand, a held prop and a thrown prop use the surface at the contact point. Rap a wall with a wood block, move to the oven, then try the couch with the same block. The wall uses the front-door recordings, the oven uses metal taps, and the couch absorbs the strike. Soft objects also damp the surface they hit. A glass object can still shatter after a hard impact.

Tile, carpet, concrete and the lawn have their own surface assignments. Windows have clear glass panes. A fridge shelf has a different response from its liner. The piano keys, toy xylophone bars, hanging frames and punching bag keep their own contact sounds. Their surrounding furniture follows its material.

With PC detail on, tap a plastic counter with a dry hand. Rinse the hand or pat a soaked towel and try again. Listen for the wet plastic slap (`bop_hit_2`). A damp hand or the last wet spot on a loose prop softens taps for 3.5 seconds. Drop a block in a spill and then beside it. A tabletop film gives a small splash (`puddle_splash_1`). A firm hit in deeper water gives the fullest splash (`puddle_splash_3`). Sweep a fingertip through a large spill, drag a pan or roll a ball. The wash should follow motion and die away at rest. The same corner still sounds muffled on dry wood, without a second splash.

Tap an empty mug, then fill it and tap its side again. Listen for a lower, quieter note and watch the ripples. Set a metal pan on kitchen tile and then on a rug. Only the first should ring. Hold it upside down under the tap. Listen for the water hitting the pan above the quieter sink. Pull the pan clear and the sink returns to full volume.

## Continuous recordings

Times are seconds of distinct audio before playback wraps at normal speed. The edits overlap the end with the start. Godot loops them in the audio mixer while the prop runs. This avoids a gap while waiting for the next frame.

| Sound and location | Previous | Current |
|---|---:|---:|
| Microwave motor inside the cavity | 1.0 | 16.7 |
| Handheld leaf blower at full trigger | 1.0 | 7.0 |
| Extractor fan above the stove | 1.0 | 19.9 |
| Blender motor on the appliance | 1.0 | 23.7 |
| Gas flame at the lit burner (between them when several burn) | 1.0 | 12.4 |
| Drill motor on the tool | 0.43 | 6.2 |
| Wheels on the moving skateboard | 0.8 | 25.7 |
| Fire at the hearth or barbecue coals | 8.8 | 35.2 |
| Running water at the splash point | about 3 | 16.8 |

The dishwasher pump (11.8 s), garage opener (7.6 s) and boil (6.9 s) already used recordings. The six-second washer and dryer runs are now recordings too. The phone dial tone, alarm clock and TV static have intentionally sustained or repeating signals. The clock tick and doorbell are discrete events.

For a headset check, keep a motor or tap running through two full wraps, then stop it mid-cycle. Listen at the prop and from the doorway. Try two-handed alternating taps on wood, then use the same motion on the oven and couch. The automated checks cover the contact, sound choice and loop settings. Listening on Quest remains open.

## Listening to the weather

The [weather credits](../godot/sounds/CREDITS.md#weather-and-the-neighbourhood) list the field recordings. The [sound index](../godot/sounds/README.md#weather-and-the-neighbourhood) gives each loop length. Outdoor ambience is stereo. Rain on a particular surface is mono so it can come from that spot.

Listen through two full repeats in each place on the headset. The longest repeat is 95 seconds.

- Keep the open umbrella still. Lean left and listen for the soft drum to shift right. Reverse the lean. Turn your head at the rim. The open rain should reach the ear outside first. Listen for small taps from different parts of the cloth.
- Move your head and the umbrella together. The drum should stay centred. Poke half the canopy out from under the porch. Listen for drops on the exposed side. Tip it away and close it. Neither action should cause a sudden jump in level.
- Sit in the treehouse. Listen for the roof above, leaves outside and individual drips landing on wood.
- Move between the kitchen window and the rumpus room window. Listen for changes with the wind. Check the front door open and shut, then listen from upstairs and the basement.
- Listen for the delay between lightning and thunder in a storm. Steady rain should have no thunder.
- Scatter dry leaves in autumn. Listen for a short swish or crackle where the leaves move. The [park rustles](https://freesound.org/people/SpinOpel/sounds/771130/) and [dry leaf crackles](https://freesound.org/people/Garuda1982/sounds/528853/) should vary without a separate shoe thump.
- Listen at noon and after dark in summer. Check for a quieter winter and wind in the autumn leaves.

## Shopping list

Ice breaking free of a mug still needs a recording. A loose block uses the existing contact sound of the surface it hits. Listen for the difference between a hard counter and a rug. A dedicated ice clink would help at close range.

Use dry, close, mono-friendly CC0 or CC BY recordings. Keep the contributor, source URL and licence with each file. For repeated impacts, ask for three distinct takes at each strength, with a little silence on either side. For loops, capture a long uninterrupted stretch with natural variation and keep start and stop sounds in separate files if available.

| Search for or record | What the build has now |
|---|---|
| Wood, glass, metal, plastic, cloth, paper and ceramic impacts at soft and hard strengths | Wood, metal, plastic, cloth and ceramic each have three hand takes. Glass has light taps, three intact drops and three breaks. China has its own break. Books and rubber still share a generic soft impact. A tile floor and a concrete slab need their own heavier taps. |
| Wood front-door knock and mechanical two-note doorbell | The wood knock is the reference for the house. The brass knocker is a recording. The chime's two tubes use one bar each of a real two-bar chime, struck by the plunger or by hand. |
| Handheld lighter flick, separate flame hiss and fireplace crackle | Recorded flicks and a hearth loop are in this branch. A sustained close flame hiss would help distinguish the flame from the click. |
| Upright piano and lamp pull chain | The playable piano has soft and hard CC0 layers. Its lid plays two recordings of an upright piano's lid, dropped and let down by hand. Source a pull chain. |
| Record player dust cover and stylus landing | Both use quiet recorded impacts as stand-ins. A dry lid-close and a close-miked stylus landing would replace them. |
| Dishwasher latch and fridge hum | The dishwasher pump, refrigerator doors and microwave door have direct recordings. Source the fridge compressor and dishwasher latch. The microwave spark effect has no separate recording yet. |
| Water and spills | The opening and impact have separate recordings. The eight new loops use mono 24 kHz cuts with a 70 ms crossfade. Check transitions, balance and muffling on Quest. Deep water, washing up, the shower and the last sink gurgle still need dedicated takes. For a stream deflected by skin, plastic, rubber or paper, the first impact stays silent until we have those recordings. |
| PC bathrooms | Listen for a steady impact at the middle of the spray. The little bath uses the recorded drain lever click and bath gurgle. The spray hiss, wet cloth twist and towel landing in water still need recordings. Leave these layers silent until recorded. |
| PC impacts | A firm pat on a saturated towel uses a quiet recorded squelch over the cloth. Listen for one squeeze. A close recording of a wet towel pat would be better. Listen for a light metal tap when setting the saucepan down and a fuller clang when dropping it on tile. The three lid takes stand in for the pan. Mug taps use the ceramic takes at different pitches. The slosh inside the cup and loose ice rattling against its walls still need recordings. Those layers are silent. |
| PC street gutters | A grate borrows the recorded pit inflow of the laundry sump, and a kerb spout borrows the rain gutter. Listen for both to swell and fade as you walk past in a storm. The stream along the kerb itself is silent. Wanted: a shallow stream running along a concrete kerb, that stream falling through a street grate, and a thin spout of roof water landing in it. Each should loop. |
| PC laundry sump | Cut the power while pumping. The motor stops and the rising water burbles. Sweep a hand through the overflow to hear a separate splash. Restore power and listen as the well empties. The motor winds down and the last water gurgles away under the grate. A power cut mid-cycle should have no empty-pipe sound. The float clicks once when the motor starts. Listen for a continuous motor under the running water. |
| School commons | A ball on the hoop’s ring, a ball through its cord net and the desk globe turning on its stand still need recordings. Leave them silent until then. |
| PC river | The storm outfalls in the bank share the recorded drain, and only while it rains. A slow river, water round a pier, reeds in the wind and river ice still need recordings. Those layers are silent. |
| PC windshield wash | Listen for a short recorded spray on a wet pass and silence from the jets on an empty pass. The washer cap shares the recorded knob click. The filler uses the cup recording. Dedicated cap, filler and jet recordings would be closer. The pump and drips pattering on a paper towel still need recordings. Those layers are silent. |
| PC toilets and washbasins | Close the blue valve and flush. Listen for the flush without the refill. Reopen it and lift the float to cut the hiss short. A blocked bowl gurgles when cleared. The stopper shares the bath lever and gurgle recordings. Separate takes for the pop-up cap, dry flush handle, long slow refill and overflow trickle are still wanted. |
| Coffee machine gurgle and rocker | The coffee maker currently shares the tap stream. Source a drip brewer filling its pot and the rocker switch. |
| Shelter cooler push pads | The stream and the jug are audible. The two pads stay silent until there is a recording of a spring-loaded dispenser button. |
| Backyard hammock | Lying down and getting up are silent. A close recording of somebody settling into a canvas hammock, with its ropes, would fit. |
| Toaster lowering, release and ding | The timer bell comes from a recorded toaster oven. The lever and release use edited mechanical recordings. Listen for the shared knob click on the PC browning dial. A power cut should release the spring without a ding. A dedicated recording of the ratchet is still wanted. |
| Garage door opener, relay and button | Listen for one switch click at the pressed button indoors or out, then the motor overhead. Source a dedicated garage button and relay recording. |
| Drill from slow to full speed and biting into wood, tape pull and retract, saw and clamp | The drill uses a steady-state recorded motor segment driven directly by the analog trigger with instant torque and low-RPM feathering (6.2 s loop). Source the separate sound of the bit biting into wood. Tape sounds are stand-ins. Saw and clamp need their own recordings. |
| Hose spray, perfume spritz and squeeze-bottle stream | The squeeze bottle now uses direct recordings for short squirts, sustained squeeze stream, wet release suck-back and empty plastic puffs. The hose shares the running-water stream; source nozzle open/close and perfume spritz. |
| Sax and skateboard | The squeaks, plops, flush, refill, washer, dryer and paper tear are recordings now. The sax uses totalaj's recorded alto C4, pitched for the melody. A real bop bag and a spring-pole reflex ball would replace the stand-ins. |

## Packaged effects

The table lists recordings in `godot/sounds`. The [resource index](../godot/sounds/README.md) describes the game actions that use them.

| File | Verdict |
|---|---|
| `alarm_clock_buzz.wav` | Keep. Electronic signal. |
| `alarm_clock_click.wav` | Keep. Recorded snooze button on a plastic alarm clock. |
| `beanbag_plop_1.ogg` | Keep. CC BY 3.0 recording of sitting down in a bean bag. |
| `beanbag_plop_2.ogg` | Keep. CC BY 3.0 recording of sitting down in a bean bag. |
| `bear_release_1.ogg` | Not heard yet. The filling of a stuffed bear, as the bear springs back. CC0. |
| `bear_release_2.ogg` | Not heard yet. The filling of a stuffed bear, as the bear springs back. CC0. |
| `bear_squeeze_1.ogg` | Not heard yet. The filling of a stuffed bear, as you squeeze it. CC0. |
| `bear_squeeze_2.ogg` | Not heard yet. The filling of a stuffed bear, as you squeeze it. CC0. |
| `bear_squeeze_3.ogg` | Not heard yet. The filling of a stuffed bear, as you squeeze it. CC0. |
| `birds_1.ogg` | Keep. Male cardinal calling. CC0 1.0. |
| `birds_2.ogg` | Keep. Northern cardinal song. CC0 1.0. |
| `birds_3.ogg` | Keep. Cardinal and vireo calls. CC0 1.0. |
| `blender_run.wav` | Recorded Freesound edit. CC0. |
| `bop_hit_1.ogg` | Keep for now. CC0 and CC BY 4.0 recordings of an inflatable mattress, wet plastic and a beach ball struck. A real bop bag would be better. |
| `bop_hit_2.ogg` | Keep for now. CC0 and CC BY 4.0 recordings of an inflatable mattress, wet plastic and a beach ball struck. A real bop bag would be better. |
| `bop_hit_3.ogg` | Keep for now. CC0 and CC BY 4.0 recordings of an inflatable mattress, wet plastic and a beach ball struck. A real bop bag would be better. |
| `bottle_fizz.ogg` | Soda cans only. CC BY 4.0 recording of a drink fizzing. |
| `bottle_pop_1.ogg` | A real cap pop for the soda can and cartoon bottle gag. |
| `car_door_open.ogg` | Not heard yet. A knock before a door slam. That it is the latch opening is a guess. CC0. |
| `car_door_shut_1.ogg` | Not heard yet. The door of an old station wagon, pushed shut. CC0. |
| `car_door_shut_2.ogg` | Not heard yet. The same door shut normally. CC0. |
| `car_door_shut_3.ogg` | Not heard yet. The same door slammed. Listen for the rattle. CC0. |
| `car_gear_1.ogg` | Not heard yet. A lever at the steering column goes up one place. CC0. |
| `car_gear_2.ogg` | Not heard yet. The same lever, one place further. CC0. |
| `car_gear_3.ogg` | Not heard yet. The same lever goes down. CC0. |
| `car_hood_open.ogg` | Not heard yet. The latch of a Mustang hood. The hood swinging up is silent. CC0. |
| `car_hood_shut.ogg` | Not heard yet. The Mustang hood falls shut. CC0. |
| `car_horn_end.ogg` | Not heard yet. The same horn let go, with a little of the room after it. CC0. |
| `car_horn_hold.wav` | Heard: a good horn, but it crackled. The clicks of the old film are gone now. Not heard again yet. Two steady tones, 320 and 382 Hz. CC0. |
| `car_horn_start.wav` | Not heard yet. The horn of a 1951 Plymouth begins. Its attack is from a second, shorter press. Listen for the place where one goes over into the other, a tenth of a second in. CC0. |
| `car_indicator_off.ogg` | Not heard yet. The louder click of the relay. CC BY 4.0. |
| `car_indicator_on.ogg` | Not heard yet. The softer click of the relay. That it is the lamp going on is a guess. CC BY 4.0. |
| `car_key_in.ogg` | Not heard yet. A key slides into the lock of a 1979 car. CC BY 4.0. |
| `car_key_turn.ogg` | Not heard yet. The key turns. Two clicks. CC BY 4.0. |
| `car_parking_brake_off.ogg` | Not heard yet. The brake springs back. CC BY 4.0. |
| `car_parking_brake_on.ogg` | Not heard yet. Ten clicks of the ratchet. CC BY 4.0. |
| `car_trunk_open.ogg` | Not heard yet. A trunk lock lets go. CC0. |
| `car_trunk_shut.ogg` | Not heard yet. The lid falls shut with a short rattle. CC0. |
| `car_window_crank_1.ogg` | Not heard yet. A soft rub. Only the part above the hum of the car is left. CC BY 4.0. |
| `car_window_crank_2.ogg` | Not heard yet. A second piece of the same rub. CC BY 4.0. |
| `car_window_crank_3.ogg` | Not heard yet. A third piece of the same rub. CC BY 4.0. |
| `car_window_crank_4.ogg` | Not heard yet. A fourth piece, from the window going up. CC BY 4.0. |
| `car_wiper_dry_back.ogg` | Heard: harsh, and right for dry glass only. The blades rub back and turn with a thump. Which way is which is a guess. CC0. |
| `car_wiper_dry_out.ogg` | Heard: harsh, and right for dry glass only. CC0. |
| `car_wiper_wet_back.ogg` | Not heard yet. Another stroke of the same blade, the same way as `car_wiper_wet_out`. Listen whether out and back sound like one wiper that goes to and fro. CC0. |
| `car_wiper_wet_out.ogg` | Not heard yet. A small car's wiper in the rain, from inside. The hiss above 1.5 kHz is the blade. What is left below it is the car and the motor. Listen with the engine on whether the hiss is loud enough, and whether one stroke goes over into the next. CC0. |
| `chandelier_jingle_1.ogg` | Not heard yet. A crystal chandelier, knocked. CC BY 4.0. |
| `chandelier_jingle_2.ogg` | Not heard yet. A crystal chandelier, knocked. CC BY 4.0. |
| `chandelier_jingle_3.ogg` | Not heard yet. A crystal chandelier, knocked. CC BY 4.0. |
| `chandelier_jingle_4.ogg` | Not heard yet. A crystal chandelier, knocked. CC BY 4.0. |
| `car_wiper_back.ogg` | Not heard yet. The blades rub back over the glass and turn with a thump. Which way is which is a guess. CC0. |
| `car_wiper_out.ogg` | Not heard yet. The blades rub over the glass and turn with a thump. Listen whether the rub is loud enough. CC0. |
| `chandelier_knock_1.ogg` | Not heard yet. A blow on an old metal lamp, over a mallet on a brass one. CC0. |
| `chandelier_knock_2.ogg` | Not heard yet. A blow on an old metal lamp, over a mallet on a brass one. CC0. |
| `chandelier_knock_3.ogg` | Not heard yet. A blow on an old metal lamp, over a mallet on a brass one. CC0. |
| `chandelier_knock_4.ogg` | Not heard yet. A blow on an old metal lamp, over a mallet on a brass one. CC0. |
| `chandelier_sway_1.ogg` | Not heard yet. The short rattle of a lamp, 0.3 s after the knock. CC0. |
| `chandelier_sway_2.ogg` | Not heard yet. The short rattle of a lamp, 0.3 s after the knock. CC0. |
| `chandelier_sway_3.ogg` | Not heard yet. The short rattle of a lamp, 0.3 s after the knock. CC0. |
| `crown_cap_1.ogg` | Beer bottle. Clean pop from a CC0 recording. Cut before the cap bounced. |
| `crown_cap_2.ogg` | Beer bottle. Shorter metal snap from a second CC0 recording. Both takes play without a separate fizz. |
| `curtain_ring_clink_1.wav` | Not heard yet. A hard knock out of a slow drag of a curtain, for two rings that meet. That they met there is a guess. CC0. |
| `curtain_ring_clink_2.wav` | Not heard yet. A hard knock out of a slow drag of a curtain, for two rings that meet. That they met there is a guess. CC0. |
| `curtain_ring_clink_3.wav` | Not heard yet. A hard knock out of a slow drag of a curtain, for two rings that meet. That they met there is a guess. CC0. |
| `curtain_ring_clink_4.wav` | Not heard yet. A hard knock out of a slow drag of a curtain, for two rings that meet. That they met there is a guess. CC0. |
| `curtain_ring_scrape.wav` | Not heard yet. The soft scrape between the ticks of the same drag, as a loop. CC0. |
| `curtain_ring_slide_1.wav` | Not heard yet. A curtain ring ticking along a rod, out of the same drag. CC0. |
| `curtain_ring_slide_2.wav` | Not heard yet. A curtain ring ticking along a rod, out of the same drag. CC0. |
| `curtain_ring_slide_3.wav` | Not heard yet. A curtain ring ticking along a rod, out of the same drag. CC0. |
| `curtain_ring_slide_4.wav` | Not heard yet. A curtain ring ticking along a rod, out of the same drag. CC0. |
| `curtain_ring_slide_5.wav` | Not heard yet. A curtain ring ticking along a rod, out of the same drag. CC0. |
| `curtain_ring_slide_6.wav` | Not heard yet. A curtain ring ticking along a rod, out of the same drag. CC0. |
| `curtain_ring_slide_7.wav` | Not heard yet. A curtain ring ticking along a rod, out of the same drag. CC0. |
| `curtain_ring_slide_8.wav` | Not heard yet. A curtain ring ticking along a rod, out of the same drag. CC0. |
| `curtain_ring_slide_9.wav` | Not heard yet. A curtain ring ticking along a rod, out of the same drag. CC0. |
| `break_ceramic.ogg` | A ceramic cup breaking on kitchen tile. CC0. |
| `break_glass.ogg` | Legacy recording. The corresponding gameplay cue has numbered takes. |
| `break_glass_1.ogg` | Keep. Direct CC0 recording edited for playback. |
| `break_glass_2.ogg` | Keep. Direct CC0 recording edited for playback. |
| `break_glass_3.ogg` | Keep. Direct CC0 recording edited for playback. |
| `car_horn.ogg` | Keep. CC0 recording of a 1985 car's horn. |
| `crickets.ogg` | Keep. Summer crickets in a garden at night. CC0 1.0. |
| `dial_tone.wav` | Keep. Electronic signal. |
| `dimmer_click.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `dishwasher_run.wav` | Keep. Direct CC0 recording edited for playback. |
| `door_knock.wav` | Keep. Layered CC0 wood-panel knock recording. |
| `door_knock_take2.wav` | Keep. Layered CC0 wood-panel knock recording. |
| `door_knock_take3.wav` | Keep. Layered CC0 wood-panel knock recording. |
| `door_knocker_1.ogg` | Keep. CC0 recording of a brass knocker on a wooden front door. Louder with a harder swing, and heard through the house. |
| `door_knocker_2.ogg` | Keep. CC0 recording of a brass knocker on a wooden front door. Louder with a harder swing, and heard through the house. |
| `door_knocker_3.ogg` | Keep. CC0 recording of a brass knocker on a wooden front door. Louder with a harder swing, and heard through the house. |
| `door_knocker_4.ogg` | Keep. CC0 recording of a brass knocker on a wooden front door. Louder with a harder swing, and heard through the house. |
| `door_latch.wav` | Wooden door recording, trimmed and faded. CC0. |
| `door_latch_take2.wav` | Wooden door recording, trimmed and faded. CC0. |
| `door_latch_take3.wav` | Wooden door recording, trimmed and faded. CC0. |
| `door_rattle.wav` | Wooden door recording, trimmed and faded. CC0. |
| `door_slam.wav` | Wooden door recording, trimmed and faded. CC0. |
| `door_slam_take2.wav` | Wooden door recording, trimmed and faded. CC0. |
| `door_unlatch.wav` | Wooden door recording, trimmed and faded. CC0. |
| `door_unlatch_take2.wav` | Wooden door recording, trimmed and faded. CC0. |
| `drive_bump_1.ogg` | Not heard yet. A small bump, heard inside an old small car. By calculation it stands about 6 dB over the engine and the road at 20 km/h. The one before it did not stand out. CC0. |
| `drive_bump_2.ogg` | Not heard yet. A hard bump in the same car, a little louder. By calculation it is still 10 dB softer than a door shut with care. CC0. |
| `drive_exhaust_1000.wav` | Not heard yet. The tailpipe with hardly any gas, 1000 turns a minute. CC0. |
| `drive_exhaust_1110.wav` | Not heard yet. The tailpipe with hardly any gas, 1110 turns a minute. CC0. |
| `drive_exhaust_1245.wav` | Not heard yet. The tailpipe with hardly any gas, 1245 turns a minute. CC0. |
| `drive_exhaust_1355.wav` | Not heard yet. The tailpipe with hardly any gas, 1355 turns a minute. CC0. |
| `drive_exhaust_1480.wav` | Not heard yet. The tailpipe with hardly any gas, 1480 turns a minute. CC0. |
| `drive_exhaust_1610.wav` | Not heard yet. The tailpipe with hardly any gas, 1610 turns a minute. CC0. |
| `drive_exhaust_1780.wav` | Not heard yet. The tailpipe with hardly any gas, 1780 turns a minute. CC0. |
| `drive_exhaust_1995.wav` | Not heard yet. The tailpipe with hardly any gas, 1995 turns a minute. CC0. |
| `drive_exhaust_2140.wav` | Not heard yet. The tailpipe with hardly any gas, 2140 turns a minute. CC0. |
| `drive_exhaust_2350.wav` | Not heard yet. The tailpipe with hardly any gas, 2350 turns a minute. CC0. |
| `drive_exhaust_690.wav` | Not heard yet. The tailpipe with hardly any gas, 690 turns a minute. CC0. |
| `drive_exhaust_738.wav` | Not heard yet. The tailpipe with hardly any gas, 738 turns a minute. CC0. |
| `drive_exhaust_830.wav` | Not heard yet. The tailpipe with hardly any gas, 830 turns a minute. CC0. |
| `drive_exhaust_910.wav` | Not heard yet. The tailpipe with hardly any gas, 910 turns a minute. CC0. |
| `drive_exhaust_fall_1.wav` | Not heard yet. The engine falls back to idle, take 1, at the tailpipe. CC0. |
| `drive_exhaust_fall_2.wav` | Not heard yet. The engine falls back to idle, take 2, at the tailpipe. CC0. |
| `drive_exhaust_fall_3.wav` | Not heard yet. The engine falls back to idle, take 3, at the tailpipe. CC0. |
| `drive_exhaust_gas_910.wav` | Not heard yet. The tailpipe with the throttle open, 910 turns a minute. CC0. |
| `drive_exhaust_gas_1000.wav` | Not heard yet. The tailpipe with the throttle open, 1000 turns a minute. CC0. |
| `drive_exhaust_gas_1110.wav` | Not heard yet. The tailpipe with the throttle open, 1110 turns a minute. CC0. |
| `drive_exhaust_gas_1245.wav` | Not heard yet. The tailpipe with the throttle open, 1245 turns a minute. CC0. |
| `drive_exhaust_gas_1355.wav` | Not heard yet. The tailpipe with the throttle open, 1355 turns a minute. CC0. |
| `drive_exhaust_gas_1480.wav` | Not heard yet. The tailpipe with the throttle open, 1480 turns a minute. CC0. |
| `drive_exhaust_gas_1610.wav` | Not heard yet. The tailpipe with the throttle open, 1610 turns a minute. CC0. |
| `drive_exhaust_gas_1780.wav` | Not heard yet. The tailpipe with the throttle open, 1780 turns a minute. CC0. |
| `drive_exhaust_gas_1960.wav` | Not heard yet. The tailpipe with the throttle open, 1960 turns a minute. CC0. |
| `drive_exhaust_gas_2140.wav` | Not heard yet. The tailpipe with the throttle open, 2140 turns a minute. CC0. |
| `drive_exhaust_gas_2340.wav` | Not heard yet. The tailpipe with the throttle open, 2340 turns a minute. CC0. |
| `drive_exhaust_rise_1.wav` | Not heard yet. The throttle torn open, take 1, at the tailpipe. CC0. |
| `drive_exhaust_rise_2.wav` | Not heard yet. The throttle torn open, take 2, at the tailpipe. CC0. |
| `drive_exhaust_rise_3.wav` | Not heard yet. The throttle torn open, take 3, at the tailpipe. CC0. |
| `drive_gravel.wav` | Not heard yet. Tyres on gravel, heard outside. Listen for single stones that come round again. CC0. |
| `drive_idle.wav` | Not heard yet. The same engine at idle. Listen for a steady beat over several rounds. CC0. |
| `drive_motor_1000.wav` | Not heard yet. The engine itself, 1000 turns a minute. CC0. |
| `drive_motor_1110.wav` | Not heard yet. The engine itself, 1110 turns a minute. CC0. |
| `drive_motor_1245.wav` | Not heard yet. The engine itself, 1245 turns a minute. CC0. |
| `drive_motor_1355.wav` | Not heard yet. The engine itself, 1355 turns a minute. CC0. |
| `drive_motor_1480.wav` | Not heard yet. The engine itself, 1480 turns a minute. CC0. |
| `drive_motor_1610.wav` | Not heard yet. The engine itself, 1610 turns a minute. CC0. |
| `drive_motor_1780.wav` | Not heard yet. The engine itself, 1780 turns a minute. CC0. |
| `drive_motor_1995.wav` | Not heard yet. The engine itself, 1995 turns a minute. CC0. |
| `drive_motor_2140.wav` | Not heard yet. The engine itself, 2140 turns a minute. CC0. |
| `drive_motor_2350.wav` | Not heard yet. The engine itself, 2350 turns a minute. CC0. |
| `drive_motor_690.wav` | Not heard yet. The engine itself, 690 turns a minute. CC0. |
| `drive_motor_738.wav` | Not heard yet. The engine itself, 738 turns a minute. CC0. |
| `drive_motor_830.wav` | Not heard yet. The engine itself, 830 turns a minute. CC0. |
| `drive_motor_910.wav` | Not heard yet. The engine itself, 910 turns a minute. CC0. |
| `drive_motor_fall_1.wav` | Not heard yet. The engine falls back to idle, take 1, at the engine. CC0. |
| `drive_motor_fall_2.wav` | Not heard yet. The engine falls back to idle, take 2, at the engine. CC0. |
| `drive_motor_fall_3.wav` | Not heard yet. The engine falls back to idle, take 3, at the engine. CC0. |
| `drive_motor_rise_1.wav` | Not heard yet. The throttle torn open, take 1, at the engine. CC0. |
| `drive_motor_rise_2.wav` | Not heard yet. The throttle torn open, take 2, at the engine. CC0. |
| `drive_motor_rise_3.wav` | Not heard yet. The throttle torn open, take 3, at the engine. CC0. |
| `drive_road.wav` | Not heard yet. Tyres heard inside a modern car. A deep rumble, thin on small speakers. CC0. |
| `drive_skid.ogg` | Not heard yet. An old Dodge brakes hard. The screech lasts 2.6 seconds. CC BY 4.0. |
| `drive_start.ogg` | Not heard yet. A 1980 Impala starts. Listen for the starter before the engine catches. Two bangs in the exhaust are held back. CC0. |
| `drive_stop.ogg` | Not heard yet. The same engine dies. CC0. |
| `drop_glass_1.ogg` | Glass landing on a hard counter. CC0. |
| `drop_glass_2.ogg` | Glass landing on a hard counter. CC0. |
| `drop_glass_3.ogg` | Glass landing on a hard counter. CC0. |
| `doorbell_ding.ogg` | Recorded Freesound edit. CC0. |
| `doorbell_dong.ogg` | Recorded Freesound edit. CC0. |
| `drain_gurgle.ogg` | Keep. CC0 recording of a bath draining. A backed-up sink should gurgle once when the sewer can take its water again. |
| `drain_lever.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `drill_whir.wav` | Recorded Freesound edit. CC0. |
| `dryer_run.ogg` | Keep. CC BY 4.0 recording of a clothes dryer running. |
| `duck_plop_1.ogg` | Keep. CC0 and CC BY 4.0 recordings of a small object dropped into water. |
| `duck_plop_2.ogg` | Keep. CC0 and CC BY 4.0 recordings of a small object dropped into water. |
| `duck_squeak.ogg` | Keep. Recorded CC BY rubber-duck squeeze. |
| `duck_squeak_take10.ogg` | Keep. Recorded CC BY rubber-duck squeeze. |
| `duck_squeak_take11.ogg` | Keep. Recorded CC BY rubber-duck squeeze. |
| `duck_squeak_take12.ogg` | Keep. Recorded CC BY rubber-duck squeeze. |
| `duck_squeak_take13.ogg` | Keep. Recorded CC BY rubber-duck squeeze. |
| `duck_squeak_take14.ogg` | Keep. Recorded CC BY rubber-duck squeeze. |
| `duck_squeak_take15.ogg` | Keep. Recorded CC BY rubber-duck squeeze. |
| `duck_squeak_take2.ogg` | Keep. Recorded CC BY rubber-duck squeeze. |
| `duck_squeak_take3.ogg` | Keep. Recorded CC BY rubber-duck squeeze. |
| `duck_squeak_take4.ogg` | Keep. Recorded CC BY rubber-duck squeeze. |
| `duck_squeak_take5.ogg` | Keep. Recorded CC BY rubber-duck squeeze. |
| `duck_squeak_take6.ogg` | Keep. Recorded CC BY rubber-duck squeeze. |
| `duck_squeak_take7.ogg` | Keep. Recorded CC BY rubber-duck squeeze. |
| `duck_squeak_take8.ogg` | Keep. Recorded CC BY rubber-duck squeeze. |
| `duck_squeak_take9.ogg` | Keep. Recorded CC BY rubber-duck squeeze. |
| `fire_crackle.wav` | Recorded Freesound edit. CC0. |
| `fireball_boom_1.ogg` | Keep. CC BY 4.0 and CC0 recordings of gas and vapour catching alight. |
| `fireball_boom_2.ogg` | Keep. CC BY 4.0 and CC0 recordings of gas and vapour catching alight. |
| `fireball_surge_1.ogg` | Keep. Large barbecue fireball. Recorded gas, vapour and burning wood. Check the initial impact beside the grill on Quest. |
| `fireball_surge_2.ogg` | Keep. Lower gas rush and a different stretch of crackle. Check the muffled tail behind the patio door on Quest. |
| `fluid_empty_1.ogg` | Recorded Freesound edit. CC0. |
| `fluid_empty_2.ogg` | Recorded Freesound edit. CC0. |
| `fluid_empty_3.ogg` | Recorded Freesound edit. CC0. |
| `fluid_empty_4.ogg` | Recorded Freesound edit. CC0. |
| `fluid_glug_1.ogg` | Recorded Freesound edit. CC0. |
| `fluid_glug_2.ogg` | Recorded Freesound edit. CC0. |
| `fluid_ignite.ogg` | Recorded Freesound edit. CC BY 4.0. |
| `fluid_squirt_1.ogg` | Recorded Freesound edit. CC0. |
| `fluid_squirt_2.ogg` | Recorded Freesound edit. CC0. |
| `fluid_squirt_3.ogg` | Recorded Freesound edit. CC0. |
| `fluid_squirt_loop.wav` | Recorded Freesound edit. CC0. |
| `fridge_door_close.ogg` | Keep. Direct CC0 recording edited for playback. |
| `fridge_door_open.ogg` | Keep. Direct CC0 recording edited for playback. |
| `garage_door_clunk.wav` | Keep. Previously credited recording or layered recording. |
| `garage_door_hum.wav` | Keep. Direct CC0 recording edited for playback. |
| `garage_door_thud.wav` | Keep. Previously credited recording or layered recording. |
| `hand_sizzle_1.ogg` | Keep. CC BY 3.0. On PC, listen for one quiet hiss as a snowball puts out the logs. |
| `hand_sizzle_2.ogg` | Keep. CC BY 3.0 and CC0 recordings of a sizzle. |
| `hutch_glass_shut_1.ogg` | Not heard yet. A wooden cabinet door with glass, shutting. Listen whether you hear the glass. CC0. |
| `hutch_glass_shut_2.ogg` | Not heard yet. A wooden cabinet door with glass, shutting. Listen whether you hear the glass. CC0. |
| `hutch_glass_shut_3.ogg` | Not heard yet. A wooden cabinet door with glass, shutting. Listen whether you hear the glass. CC0. |
| `leaf_blower.wav` | Real blower motor and air. Listen through two wraps at full power and release it to hear the coast down. CC0. |
| `hood_fan.wav` | Recorded Freesound edit. CC0. |
| `hose_rewind.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `hutch_door_shut.wav` | Keep. Previously credited recording or layered recording. |
| `key_0.wav` | Keep. Electronic signal. |
| `key_1.wav` | Keep. Electronic signal. |
| `key_2.wav` | Keep. Electronic signal. |
| `key_3.wav` | Keep. Electronic signal. |
| `key_4.wav` | Keep. Electronic signal. |
| `key_5.wav` | Keep. Electronic signal. |
| `key_6.wav` | Keep. Electronic signal. |
| `key_7.wav` | Keep. Electronic signal. |
| `key_8.wav` | Keep. Electronic signal. |
| `key_9.wav` | Keep. Electronic signal. |
| `key_hash.wav` | Keep. Electronic signal. |
| `key_star.wav` | Keep. Electronic signal. |
| `knob_chunk.wav` | Recorded rotary selector from an old radio. Check firm switch stops and TV channel steps. |
| `knob_click.wav` | Recorded multimeter detent. Also stands in for small plastic buttons. Check quick repeated turns. |
| `knock_ceramic_1.ogg` | Recropped to an actual cup tap. The former cut contained only room noise. CC0. |
| `knock_ceramic_2.ogg` | Restored the start of the cup tap. CC0. |
| `knock_ceramic_3.ogg` | Recorded Freesound edit. CC0. |
| `knock_cloth_1.ogg` | Recorded Freesound edit. CC BY 4.0. |
| `knock_cloth_2.ogg` | Recorded Freesound edit. CC BY 4.0. |
| `knock_cloth_3.ogg` | Recorded Freesound edit. CC BY 4.0. |
| `knock_concrete_1.ogg` | Recorded concrete knuckle tap. CC0. |
| `knock_concrete_2.ogg` | Recorded concrete fist thump. CC0. |
| `knock_metal_1.ogg` | Recorded Freesound edit. CC0. |
| `knock_metal_2.ogg` | Recorded Freesound edit. CC0. |
| `knock_metal_3.ogg` | Recorded Freesound edit. CC0. |
| `knock_plastic_1.ogg` | Recorded Freesound edit. CC0. |
| `knock_plastic_2.ogg` | Recorded Freesound edit. CC0. |
| `knock_plastic_3.ogg` | Recorded Freesound edit. CC0. |
| `lamp_click.wav` | Keep. Recorded lamp switch engaging. Also stands in for the push buttons on both sides of the garage. |
| `lamp_off.ogg` | Keep. The return stroke on the same switch. |
| `mantel_clock_tick_1.ogg` | Recut, and not heard since. A mantel clock's tick. The first cut was boomy and had an echo. CC BY 4.0. |
| `mantel_clock_tick_2.ogg` | Recut, and not heard since. The same clock's tock. The first cut was boomy and had an echo. CC BY 4.0. |
| `mitten_rub.wav` | Recorded cloth rub. Check for one swish at the peg when putting on or returning a mitten. CC0. |
| `monument_palm_1.ogg` | Not heard yet. A hand on a concrete wall. That it is the flat hand was judged from its spectrum. CC0. |
| `monument_palm_2.ogg` | Not heard yet. A hand on a concrete wall. That it is the flat hand was judged from its spectrum. CC0. |
| `monument_palm_3.ogg` | Not heard yet. A hand on a concrete wall. That it is the flat hand was judged from its spectrum. CC0. |
| `phone_lift.ogg` | Keep. Recorded landline receiver lifting off the hook. |
| `phone_seat.ogg` | Keep. The same receiver returning to its cradle. |
| `piano_lid_shut.ogg` | Not heard yet. An upright piano's lid, dropped. Listen for the strings after the clap. CC0. |
| `piano_lid_shut_soft.ogg` | Not heard yet. The same lid, let down by hand. It should land clearly softer than the drop. CC0. |
| `school_bell.ogg` | Not heard yet. An electric school bell. It rings once, three seconds after you come into the school. Listen whether it startles. CC0. |
| `spin_click_1.ogg` | Not heard yet. One tick of a ratchet. CC0. |
| `spin_click_2.ogg` | Not heard yet. One tick of a ratchet. CC0. |
| `spin_click_3.ogg` | Not heard yet. One tick of a ratchet. CC0. |
| `spin_click_4.ogg` | Not heard yet. One tick of a ratchet. CC0. |
| `spin_click_5.ogg` | Not heard yet. One tick of a ratchet. CC0. |
| `tester_bell.ogg` | Not heard yet. The bell of a pinball machine, for the love tester at Moe's. Listen to three strokes in a row. CC0. |
| `tester_relay.ogg` | Not heard yet. One relay for all the lamps of the love tester at Moe's, a little higher with each row. CC0. |
| `vending_key_1.ogg` | Not heard yet. A key of a vending machine going down. CC0. |
| `vending_key_2.ogg` | Not heard yet. A key of a vending machine going down. CC0. |
| `vending_key_3.ogg` | Not heard yet. A key of a vending machine going down. CC0. |
| `vending_works.ogg` | Not heard yet. The motor in the plant's vending machine. Its end is a short fade, because the recording stops there. CC BY 3.0. |
| `wall_on_1.ogg` | Keep. Recorded wall toggle engaging. |
| `wall_on_2.ogg` | Keep. Second throw on the same toggle. |
| `wall_off_1.ogg` | Keep. Recorded return stroke. |
| `wall_off_2.ogg` | Keep. Second return stroke. |
| `land_glass.ogg` | Legacy recording. The corresponding gameplay cue has numbered takes. |
| `land_glass_1.ogg` | Keep. Direct CC0 recording edited for playback. |
| `land_glass_2.ogg` | Keep. Direct CC0 recording edited for playback. |
| `land_glass_3.ogg` | Keep. Direct CC0 recording edited for playback. |
| `land_glass_take2.ogg` | Legacy recording. The corresponding gameplay cue has numbered takes. |
| `land_glass_take3.ogg` | Legacy recording. The corresponding gameplay cue has numbered takes. |
| `land_metal.ogg` | Keep. Previously credited recording or layered recording. |
| `land_metal_take2.ogg` | Keep. Previously credited recording or layered recording. |
| `land_metal_take3.ogg` | Keep. Previously credited recording or layered recording. |
| `land_sheet_metal_1.ogg` | Keep. Direct CC0 metal lid drop. The cut ends before the first bounce. |
| `land_sheet_metal_2.ogg` | Keep. Direct CC0 metal lid drop. The cut ends before the first bounce. |
| `land_sheet_metal_3.ogg` | Keep. Direct CC0 metal lid drop. The cut ends before the first bounce. |
| `land_sheet_metal_4.ogg` | Keep. Direct CC0 recording of sheet metal dropping, edited for playback. |
| `land_plastic.ogg` | Keep. Previously credited recording or layered recording. |
| `land_plastic_take2.ogg` | Keep. Previously credited recording or layered recording. |
| `land_plastic_take3.ogg` | Keep. Previously credited recording or layered recording. |
| `land_soft.ogg` | Keep. Previously credited recording or layered recording. |
| `land_soft_take2.ogg` | Keep. Previously credited recording or layered recording. |
| `land_soft_take3.ogg` | Keep. Previously credited recording or layered recording. |
| `land_wood.ogg` | Keep. Previously credited recording or layered recording. |
| `land_wood_take2.ogg` | Keep. Previously credited recording or layered recording. |
| `land_wood_take3.ogg` | Keep. Previously credited recording or layered recording. |
| `laundry_done.wav` | Keep. Electronic signal. Lower, it is the love tester's buzzer at Moe's. |
| `laundry_drum.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `laundry_shut.wav` | Keep. Previously credited recording or layered recording. |
| `leaf_rustle_1.ogg` | Keep. Dry leaves swishing in a park. CC0 1.0. |
| `leaf_burn.ogg` | Keep. Recorded leaf fire, CC0 1.0. Listen for a low crackle on dry leaves, a louder rush on soaked leaves and silence after dousing. Walk round the can and check the sound follows it. |
| `skateboard_grass_1.ogg` | Not heard yet. A slow board stops in grass. A stand-in: hands in grass over a rolling mower. A real board on a lawn is still wanted. CC0 and CC BY 4.0. |
| `skateboard_grass_2.ogg` | Not heard yet. The same at a middle speed. The brightest of the three, so listen for hiss. CC0 and CC BY 4.0. |
| `skateboard_grass_3.ogg` | Not heard yet. The same, fast, with a longer run. CC0 and CC BY 4.0. |
| `skateboard_joint_1.ogg` | Not heard yet. One pair of wheels over a joint. CC BY 4.0. |
| `skateboard_joint_2.ogg` | Not heard yet. A second joint. CC BY 4.0. |
| `skateboard_joint_3.ogg` | Not heard yet. A third joint. CC BY 4.0. |
| `skateboard_joint_4.ogg` | Not heard yet. A fourth joint. CC BY 4.0. |
| `skateboard_land_1.ogg` | Not heard yet. A soft landing on concrete. CC0. |
| `skateboard_land_2.ogg` | Not heard yet. A middle landing. CC0. |
| `skateboard_land_3.ogg` | Not heard yet. A hard landing. It ends before the board slides. CC0. |
| `skateboard_lift.ogg` | Not heard yet. Small knocks as the board is picked up. CC0. |
| `skateboard_push_1.ogg` | Not heard yet. A whole push, recorded at the board: a shoe scrapes, with the wheels under it. It replaces a shoe alone, which sounded like a sneeze. CC0. |
| `skateboard_push_2.ogg` | Not heard yet. A second push from the same ride. CC0. |
| `skateboard_push_3.ogg` | Not heard yet. A push from another ride, on a street. The weight comes back onto the board near its end. CC0. |
| `skateboard_push_4.ogg` | Not heard yet. A second push from that ride. Listen in all four whether the wheels in them are too loud over the board's own roll. CC0. |
| `skateboard_roll_carpet.wav` | Not heard yet. A stand-in for a board on carpet and rugs: the wheels of a suitcase on a real carpet. Listen whether it sounds of wheels and not of a case, and whether its ticks and thumps come round again. A real board on carpet is still wanted. CC0. |
| `skateboard_roll_street.wav` | Not heard yet. Wheels on a street. Short, so listen for its return. CC0. |
| `skateboard_roll_wood.wav` | Heard, and good. A board rolls over the planks of a bridge. For real wooden floors: the music shop and the office in town. Listen for its return after five seconds. CC0. |
| `skateboard_scrape_1.ogg` | Not heard yet. A long drag. It rattles more than it hisses. CC0. |
| `skateboard_scrape_2.ogg` | Not heard yet. A middle drag with a clear knock in it. CC0. |
| `skateboard_scrape_3.ogg` | Not heard yet. A short, even drag. CC0. |
| `skateboard_slap_1.ogg` | Not heard yet. A light tap of the tail on the ground. CC0. |
| `skateboard_slap_2.ogg` | Not heard yet. A tap. CC0. |
| `skateboard_slap_3.ogg` | Not heard yet. A slap. CC0. |
| `skateboard_slap_4.ogg` | Not heard yet. A hard slap. CC0. |
| `skateboard_slap_b_1.ogg` | Not heard yet. A light tap of the tail on the ground, its second recording. CC0. |
| `skateboard_slap_b_2.ogg` | Not heard yet. A tap, its second recording. CC0. |
| `skateboard_slap_b_3.ogg` | Not heard yet. A slap, its second recording. CC0. |
| `skateboard_slap_b_4.ogg` | Not heard yet. A hard slap, its second recording. CC0. |
| `skateboard_tail.ogg` | Not heard yet. The tail touches, then knocks. CC0. |
| `snow_start.ogg` | Keep. Snow blower starter, CC BY 3.0. One pull from rest. Feather the trigger to check for retriggering. |
| `snow_engine.ogg` | Keep. Snow blower running, CC BY 3.0. Listen through two joins, take a pass through snow, then release and listen for the coast to silence. |
| `snow_glass.ogg` | Snowball on a window, CC0. Compare from inside and out. Aim a steady stream at the same pane and check the spacing of the thuds. |
| `snow_wall.ogg` | Snowball on brick, CC BY 4.0. Throw at siding beside the window and check that the glass resonance stops. |
| `snow_pack.ogg` | Crush in hand, CC0. Check that each hand gets one crunch when it closes on snow. |
| `snow_scoop.ogg` | Short scrape through snow, CC0. Dig with the shovel and both hands. Check silence at rest. |
| `snow_shed.ogg` | Snow falling from a tree, CC0. Compare a tap with a hard hit and listen for a quieter response on the bare tree. |
| `leaf_rustle_2.ogg` | Keep. Dry leaves crackling as they crush. CC0 1.0. |
| `leaf_rustle_3.ogg` | Keep. Dry leaves swishing in a park. CC0 1.0. |
| `leaf_rustle_4.ogg` | Keep. Dry leaves crackling as they crush. CC0 1.0. |
| `leaf_rustle_5.ogg` | Keep. Dry leaves swishing in a park. CC0 1.0. |
| `leaf_rustle_6.ogg` | Keep. Dry leaves crackling as they crush. CC0 1.0. |
| `lighter_click_1.ogg` | Keep. Direct CC0 recording edited for playback. |
| `lighter_click_2.ogg` | Keep. Direct CC0 recording edited for playback. |
| `lighter_click_3.ogg` | Keep. Direct CC0 recording edited for playback. |
| `lisa_book_shelve.wav` | Keep. Previously credited recording or layered recording. |
| `lisa_book_slide.ogg` | Keep. A book dragged over wood. It was far too loud. At arm's length it is now 10 dB softer, and 16 dB softer when drawn slowly. CC0. |
| `lisa_globe_tick.wav` | Keep. Previously credited recording or layered recording. |
| `microwave_ding.wav` | Recorded Freesound edit. CC0. |
| `microwave_hum.wav` | Recorded Freesound edit. CC0. |
| `microwave_key.wav` | Recorded Freesound edit. CC0. |
| `microwave_open.wav` | Keep. A microwave door unlatching after the final keypad beep was cut away. |
| `microwave_shut.wav` | Keep. The same microwave closing, with the natural rattle of the housing. |
| `mirror_cabinet_open.wav` | Keep. A magnetic cupboard catch releasing. Also used for the furnace door. |
| `mirror_cabinet_shut.ogg` | Not heard yet. A medicine cabinet. Check that it is the shutting, not the opening. CC0. |
| `needle_drop.ogg` | Replace with a recording of the actual part. Current recorded stand-in. |
| `note_music_box.ogg` | Keep. CC BY 4.0 recording of a music box note, C6. |
| `pacifier_squeak.ogg` | Keep as a quiet two-beat fallback at the mouth when no episode clips match. Check that pickup, knocks and drops never trigger this CC BY 4.0 rubber toy recording. |
| `paper_rustle.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `paper_tear_1.ogg` | Keep. CC0 and CC BY 4.0 recordings of toilet paper torn off the roll. |
| `paper_tear_2.ogg` | Keep. CC0 and CC BY 4.0 recordings of toilet paper torn off the roll. |
| `organ_bass.wav` | Quiet pedal. Listen for the octave in the lowest notes. |
| `organ_blower.wav` | Real wind motor. Check the loop and the balance under a single flute. |
| `organ_bombarde.wav` | Full pedal registration. Check the low end with both manuals coupled. |
| `organ_chorus.wav` | Loud Great registration. Check that long chords hold across the loop. |
| `organ_diapason.wav` | Quiet Great registration. Check short and held notes. |
| `organ_flute.wav` | Renaissance 4-foot. Check the attack against the 8-foot. |
| `organ_plenum.wav` | Full Renaissance registration. Check releases with the shutters closed. |
| `organ_stops.wav` | Four recorded switch actions. Check level at the bench. No separate pedal thumps or key clacks yet. |
| `organ_wood.wav` | Renaissance 8-foot. Listen to a single note as the shutters move. |
| `piano_a0.ogg` | Legacy CC BY grand piano bank. |
| `piano_a1.ogg` | Legacy CC BY grand piano bank. |
| `piano_a2.ogg` | Legacy CC BY grand piano bank. |
| `piano_a3.ogg` | Legacy CC BY grand piano bank. |
| `piano_a4.ogg` | Legacy CC BY grand piano bank. |
| `piano_a5.ogg` | Legacy CC BY grand piano bank. |
| `piano_a6.ogg` | Legacy CC BY grand piano bank. |
| `piano_a7.ogg` | Legacy CC BY grand piano bank. |
| `piano_c1.ogg` | Legacy CC BY grand piano bank. |
| `piano_c2.ogg` | Legacy CC BY grand piano bank. |
| `piano_c3.ogg` | Legacy CC BY grand piano bank. |
| `piano_c4.ogg` | Legacy CC BY grand piano bank. |
| `piano_c5.ogg` | Legacy CC BY grand piano bank. |
| `piano_c6.ogg` | Legacy CC BY grand piano bank. |
| `piano_c7.ogg` | Legacy CC BY grand piano bank. |
| `piano_c8.ogg` | Legacy CC BY grand piano bank. |
| `piano_ds1.ogg` | Legacy CC BY grand piano bank. |
| `piano_ds2.ogg` | Legacy CC BY grand piano bank. |
| `piano_ds3.ogg` | Legacy CC BY grand piano bank. |
| `piano_ds4.ogg` | Legacy CC BY grand piano bank. |
| `piano_ds5.ogg` | Legacy CC BY grand piano bank. |
| `piano_ds6.ogg` | Legacy CC BY grand piano bank. |
| `piano_ds7.ogg` | Legacy CC BY grand piano bank. |
| `piano_fs1.ogg` | Legacy CC BY grand piano bank. |
| `piano_fs2.ogg` | Legacy CC BY grand piano bank. |
| `piano_fs3.ogg` | Legacy CC BY grand piano bank. |
| `piano_fs4.ogg` | Legacy CC BY grand piano bank. |
| `piano_fs5.ogg` | Legacy CC BY grand piano bank. |
| `piano_fs6.ogg` | Legacy CC BY grand piano bank. |
| `piano_fs7.ogg` | Legacy CC BY grand piano bank. |
| `picture_knock.wav` | Legacy recording. The corresponding gameplay cue has numbered takes. |
| `picture_knock_1.ogg` | Keep. Direct CC0 recording edited for playback. |
| `picture_knock_2.ogg` | Keep. Direct CC0 recording edited for playback. |
| `picture_knock_3.ogg` | Keep. Direct CC0 recording edited for playback. |
| `punching_bag_thump.wav` | Keep. Previously credited recording or layered recording. |
| `punching_bag_thump_take2.wav` | Keep. Previously credited recording or layered recording. |
| `punching_bag_thump_take3.wav` | Keep. Previously credited recording or layered recording. |
| `rain_drip_1.ogg` | Keep. Single drop on wood. CC0 1.0. |
| `rain_drip_2.ogg` | Keep. Single drop on wood. CC0 1.0. |
| `rain_drip_3.ogg` | Keep. Single drop on wood. CC0 1.0. |
| `rain_glass.ogg` | Keep. Rain hitting a window. CC0 1.0. |
| `rain_gutter.ogg` | Keep. Rain hitting a metal gutter. CC0 1.0. |
| `rain_leaves.ogg` | Keep. Close drops on leaves. CC0 1.0. |
| `rain_nylon.ogg` | Keep. Rain recorded under an open umbrella. CC0 1.0. |
| `nylon_tap_1.wav` | Keep. Close umbrella impact 1 from the field recording. CC0 1.0. |
| `nylon_tap_2.wav` | Keep. Close umbrella impact 2 from the field recording. CC0 1.0. |
| `nylon_tap_3.wav` | Keep. Close umbrella impact 3 from the field recording. CC0 1.0. |
| `nylon_tap_4.wav` | Keep. Close umbrella impact 4 from the field recording. CC0 1.0. |
| `nylon_tap_5.wav` | Keep. Close umbrella impact 5 from the field recording. CC0 1.0. |
| `nylon_tap_6.wav` | Keep. Close umbrella impact 6 from the field recording. CC0 1.0. |
| `nylon_tap_7.wav` | Keep. Close umbrella impact 7 from the field recording. CC0 1.0. |
| `nylon_tap_8.wav` | Keep. Close umbrella impact 8 from the field recording. CC0 1.0. |
| `rain_open.ogg` | Keep. Steady outdoor rain at a campground. CC0 1.0. |
| `rain_storm.ogg` | Keep. Heavy rain in a Florida storm. CC BY 4.0. |
| `rain_wood.ogg` | Keep. Rain striking a wooden farmhouse roof. CC BY 4.0. |
| `record_lid_down.ogg` | Replace with a recording of the actual part. Current recorded stand-in. |
| `reflex_hit_1.ogg` | Keep for now. CC0 recording of a speed bag punched. A real spring-pole reflex ball would be better. |
| `reflex_hit_2.ogg` | Keep for now. CC0 recording of a speed bag punched. A real spring-pole reflex ball would be better. |
| `revolver_shot_1.ogg` | Keep. CC0 recording of a revolver fired. |
| `revolver_shot_2.ogg` | Keep. CC0 recording of a revolver fired. |
| `revolver_shot_3.ogg` | Keep. CC0 recording of a revolver fired. |
| `sax_note.ogg` | Recorded Freesound edit. CC0. |
| `scorchbug_roar.ogg` | Keep. Recorded balloon burner, CC0. Listen for one strong start and an even roar over two loop joins. Check the balance on Quest. |
| `scorchbug_tail.ogg` | Keep. The same burner shutting off, CC0. A quick second burst cuts the tail short. Dousing or dropping the prop should be silent. |
| `skateboard_roll.wav` | Recorded wheels at a steady roll. Quiet start removed, 100 ms crossfade. CC0. |
| `slide_knock.wav` | Keep. Previously credited recording or layered recording. |
| `slide_knock_take2.wav` | Keep. Previously credited recording or layered recording. |
| `slide_shut.wav` | Keep. Previously credited recording or layered recording. |
| `slide_shut_take2.wav` | Keep. Previously credited recording or layered recording. |
| `slingshot_twang_1.ogg` | Keep. CC0 recording of an elastic band plucked and released. |
| `slingshot_twang_2.ogg` | Keep. CC0 recording of an elastic band plucked and released. |
| `slingshot_twang_3.ogg` | Keep. CC0 recording of an elastic band plucked and released. |
| `soap_slip_1.ogg` | Keep. CC0 recording of wet squelches. |
| `soap_slip_2.ogg` | Keep. CC0 recording of wet squelches. |
| `soap_slip_3.ogg` | Keep. CC0 recording of wet squelches. |
| `spray_mist_1.ogg` | Keep. CC0 recordings of a spray bottle's trigger. |
| `spray_mist_2.ogg` | Keep. CC0 recordings of a spray bottle's trigger. |
| `spray_mist_3.ogg` | Keep. CC0 recordings of a spray bottle's trigger. |
| `stove_burn.wav` | Recorded Freesound edit. CC0. |
| `stove_ignite_1.ogg` | Keep. CC0 recording of a gas burner catching. |
| `stove_ignite_2.ogg` | Keep. CC0 recording of a gas burner catching. |
| `stove_tick_1.ogg` | Keep. CC BY 4.0 recording of a gas cooker's spark igniter. |
| `stove_tick_2.ogg` | Keep. CC BY 4.0 recording of a gas cooker's spark igniter. |
| `stove_tick_3.ogg` | Keep. CC BY 4.0 recording of a gas cooker's spark igniter. |
| `suburb_day.ogg` | Keep. Birds and distant traffic on a residential street. CC0 1.0. |
| `sump_inflow.ogg` | Keep. Water running in a drain, recorded by soundofsong. CC0 1.0. Check the loop from the grate and the basement stairs. |
| `sump_motor.wav` | Keep. Ted_Erski recorded a sump pump starting and running. CC0 1.0. Listen through three wraps for a second click. |
| `sump_tail.ogg` | Keep. ProductionNow recorded water draining from a tub and dripping into the pipe. CC0 1.0. The last drops should be quieter than the motor. |
| `tape_chunk.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `tape_tick.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `tape_zip.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `thunder_far_1.ogg` | Keep. Distant rolling thunder. CC0 1.0. |
| `thunder_far_2.ogg` | Keep. Distant thunderclap and rumble. CC0 1.0. |
| `thunder_near_1.ogg` | Keep. Close crack of thunder. CC BY 4.0. |
| `thunder_near_2.ogg` | Keep. Close peal of thunder. CC0 1.0. |
| `toaster_ding.wav` | Recorded Freesound edit. CC0. |
| `toaster_down.wav` | Keep. Previously credited recording or layered recording. |
| `toaster_pop.wav` | Keep. Previously credited recording or layered recording. |
| `toilet_clack.wav` | Layered CC0 material recordings. A recording of the complete fixture is still wanted. |
| `toilet_flush.ogg` | Keep. CC0 recording of a toilet flushing. |
| `toilet_refill.ogg` | Keep. CC BY 4.0 recording of a toilet tank refilling. |
| `toy_box_creak.wav` | Keep. Previously credited recording or layered recording. |
| `toy_box_shut.wav` | Keep. Previously credited recording or layered recording. |
| `toy_chest_creak.wav` | Keep. Previously credited recording or layered recording. |
| `toy_chest_thud.wav` | Keep. Previously credited recording or layered recording. |
| `tv_static.wav` | Keep. Electronic signal. |
| `umbrella_close.ogg` | Keep. Umbrella snapping shut at the press of a button. CC BY 4.0. |
| `umbrella_open.ogg` | Keep. Umbrella opening. CC0 1.0. |
| `vcr_eject.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `vcr_insert.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `vcr_latch.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `vice_grip.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `washer_run.ogg` | Keep. CC BY 4.0 recording of a top-loading washer agitating. |
| `water_boil.wav` | Keep. Direct CC0 recording edited for playback. |
| `water_run.ogg` | Recorded Freesound edit. CC0. |
| `pour_neck.wav` | Bottle or can. A low glug at the opening. CC0. |
| `pour_wide.wav` | Open rim. The steady rush without the bucket being moved. CC0. |
| `water_cloth.wav` | Dry cloth. Quieter on fabric and carpet. CC0. |
| `water_glass.wav` | Filling a glass or cup. CC0. |
| `water_pan.wav` | Filling a metal pan. CC0. |
| `water_soil.wav` | Splash on soil, also used for grass. CC0. |
| `puddle_splash_1.ogg` | Keep. Light hand sweep in water, CC0. |
| `puddle_splash_2.ogg` | Keep. A second, fuller hand splash, CC0. |
| `puddle_splash_3.ogg` | Keep. Forceful splash with the last droplets left in, CC0. |
| `water_stone.wav` | Pour onto stone and concrete. Also used on tile. CC0. |
| `water_wood.wav` | Pour onto a wooden floor or table. CC0. |
| `wind_leaves.ogg` | Keep. Gusts through poplar leaves. CC BY 4.0. |
| `wind_winter.ogg` | Keep. Gusts of winter wind. CC0 1.0. |
| `xylophone_c5.ogg` | Keep. CC0 recording of an orchestral xylophone bar, sounding C6. |
