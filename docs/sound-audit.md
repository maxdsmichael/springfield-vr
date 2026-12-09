# Sound audit and sourcing list

This is a source and code inventory for the shipped sound effects. Keep means the sound fits its use on paper or has a suitable direct recording. Replace marks a synthesized or approximate sound where a better recording is wanted. Ear checks on Quest are still open. The [credits](../godot/sounds/CREDITS.md) link to the source of every newly edited take. The TV and record player also accept local media, so those files depend on the installation.

## What plays in the house

| Action | Where the sound comes from | What to listen for |
|---|---|---|
| Rap the front door, then the wood wall beside it | The door keeps its three original wood knocks. The wall uses those same takes at the point the knuckles cross the wall. | A gentle tap is quieter than a hard rap. Pulling back, sliding a hand along the surface and resting on it are quiet. |
| Rap the oven, fridge or dishwasher | The appliance body and its metal panels use three recorded knuckle impacts on a metal enclosure. The oven door inherits the stove material. | A short, hollow metal response. The timer bell belongs to the timer. |
| Pat the couch, armchair or bed | Three recorded pillow-on-couch impacts play at the contact. A hard prop landing on the upholstery also gets a damped impact. | The cloth taps are about 7 dB below the metal taps at the same speed. |
| Tap a ceramic basin or a hard plastic appliance casing | Ceramic uses three individual taps on a cup. Plastic uses three taps on containers. Glass keeps the light glass takes. | A small transient with the material's own decay. Very light touches stay quiet. |
| Lower and release the toaster | The lever catches and the spring releases at the lever. The toaster's own timer bell follows the release. | The recording starts at the strike and keeps the bell's decay. |
| Use the microwave | Buttons beep at the panel. The fan runs at the cavity. The completion signal plays there at the end of the timer. Opening the door mid-run stops the fan. | The microwave signal and the toaster bell are different recordings. The microwave's error feedback uses an appliance beep. |

The chandelier now uses three short glass contacts at their recorded pitches. The glass-front hutch and bathroom cabinet close with wood first and a much quieter rattle. The toilet seat closes with plastic against ceramic.

A hand, a held prop and a thrown prop use the surface at the contact point. Rap a wall with a wood block, move to the oven, then try the couch with the same block. The wall uses the front-door recordings, the oven uses metal taps, and the couch absorbs the strike. Soft objects also damp the surface they hit. A glass object can still shatter after a hard impact.

Tile, carpet, concrete and the lawn have their own surface assignments. Windows have clear glass panes. A fridge shelf has a different response from its liner. The piano keys, toy xylophone bars, hanging frames and punching bag keep their own contact sounds. Their surrounding furniture follows its material.

## Continuous recordings

Times are seconds of distinct audio before playback wraps at normal speed. The edits overlap the end with the start. Godot loops them in the audio mixer while the prop runs. This avoids a gap while waiting for the next frame.

| Sound and location | Previous | Current |
|---|---:|---:|
| Microwave motor inside the cavity | 1.0 | 16.7 |
| Extractor fan above the stove | 1.0 | 19.9 |
| Blender motor on the appliance | 1.0 | 23.7 |
| Gas flame at the lit burner (between them when several burn) | 1.0 | 12.4 |
| Drill motor on the tool | 0.43 | 7.9 |
| Wheels on the moving skateboard | 0.8 | 25.7 |
| Fire at the hearth or barbecue coals | 8.8 | 35.2 |
| Running water at the splash point | about 3 | 16.8 |

The dishwasher pump (11.8 s), garage opener (7.6 s) and boil (6.9 s) already used recordings. The six-second washer and dryer cycles are still synthesized. The phone dial tone, alarm clock and TV static have intentionally sustained or repeating signals. The clock tick and doorbell are discrete events.

For a headset check, keep a motor or tap running through two full wraps, then stop it mid-cycle. Listen at the prop and from the doorway. Try two-handed alternating taps on wood, then use the same motion on the oven and couch. The automated checks cover the contact, sound choice and loop settings. Listening on Quest remains open.

## Shopping list

Use dry, close, mono-friendly CC0 or CC BY recordings. Keep the contributor, source URL and licence with each file. For repeated impacts, ask for three distinct takes at each strength, with a little silence on either side. For loops, capture a long uninterrupted stretch with natural variation and keep start and stop sounds in separate files if available.

| Search for or record | What the build has now |
|---|---|
| Wood, glass, metal, plastic, cloth, paper and ceramic impacts at soft and hard strengths | Wood, metal, plastic, cloth and ceramic each have three hand takes. Glass has light takes and three breaks. Books and rubber still share a generic soft impact. A tile floor and a concrete slab need their own heavier taps. |
| Wood front-door knock and mechanical two-note doorbell | The wood knock is the reference for the house. The chime still uses two synthesized notes. |
| Handheld lighter flick, separate flame hiss and fireplace crackle | Recorded flicks and a hearth loop are in this branch. A sustained close flame hiss would help distinguish the flame from the click. |
| Upright piano, fallboard and lamp pull chain | The playable piano has soft and hard CC0 layers. The fallboard is a combination of recorded wood and strings. Source a real fallboard and a pull chain. |
| Record player dust cover and stylus landing | Both use quiet recorded impacts as stand-ins. A dry lid-close and a close-miked stylus landing would replace them. |
| Dishwasher latch, fridge hum, microwave door and running fan | The dishwasher pump and refrigerator doors have direct recordings. The microwave fan and keypad now use appliance recordings. Source the fridge compressor, dishwasher latch and microwave door. |
| Water into water, steel and a cup, dripping, shower and drain | Running water and simmering boil have direct recordings. Source the impacts, pour, washing-up sounds and draining separately. |
| Coffee machine gurgle and rocker | The coffee maker currently shares the tap stream. Source a drip brewer filling its pot and the rocker switch. |
| Toaster lowering, release and ding | The timer bell now comes from a recorded toaster oven. The lever and release still use edited mechanical recordings. |
| Garage door opener, relay and button | The opener loop is a real recording. Source its relay/button and impact at each end of travel. |
| Drill from slow to full speed and biting into wood, tape pull and retract, saw and clamp | The drill uses a recorded motor segment driven by the trigger. The running section is now 7.9 s. Source the separate sound of the bit biting into wood. Tape sounds are stand-ins. Saw and clamp need their own recordings. |
| Hose spray, perfume spritz and squeeze-bottle stream | The hose shares the running-water stream. Source the nozzle opening, sustained spray on grass and nozzle closing. |
| Rubber squeak, bath plop, toilet flush/refill, washer, dryer, sax, skateboard and paper tear | The duck already has 15 recorded squeezes. The other cues still use synthesis or generic effects. |

## Packaged effects

The table covers all 269 .ogg and .wav files in godot/sounds. The [resource index](../godot/sounds/README.md) describes the game actions that use them.

| File | Verdict |
|---|---|
| `alarm_clock_buzz.wav` | Keep. Deliberately synthesized tone, static or dramatic effect. |
| `alarm_clock_click.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `blender_run.wav` | Recorded Freesound edit. CC0. |
| `bottle_fizz.wav` | Replace. Currently synthesized or approximate. |
| `bottle_pop.wav` | Legacy recording. The corresponding gameplay cue has numbered takes. |
| `bottle_pop_1.ogg` | Keep. Direct CC0 recording edited for playback. |
| `break_glass.ogg` | Legacy recording. The corresponding gameplay cue has numbered takes. |
| `break_glass_1.ogg` | Keep. Direct CC0 recording edited for playback. |
| `break_glass_2.ogg` | Keep. Direct CC0 recording edited for playback. |
| `break_glass_3.ogg` | Keep. Direct CC0 recording edited for playback. |
| `car_horn.wav` | Replace. Currently synthesized or approximate. |
| `chandelier_jingle.wav` | Layered CC0 material recordings. A recording of the complete fixture is still wanted. |
| `chandelier_jingle_take2.wav` | Layered CC0 material recordings. A recording of the complete fixture is still wanted. |
| `dial_tone.wav` | Keep. Deliberately synthesized tone, static or dramatic effect. |
| `dimmer_click.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `dishwasher_run.wav` | Keep. Direct CC0 recording edited for playback. |
| `door_creak.wav` | Keep. Previously credited recording or layered recording. |
| `door_creak_take2.wav` | Keep. Previously credited recording or layered recording. |
| `door_creak_take3.wav` | Keep. Previously credited recording or layered recording. |
| `door_knock.wav` | Keep. Layered CC0 wood-panel knock recording. |
| `door_knock_take2.wav` | Keep. Layered CC0 wood-panel knock recording. |
| `door_knock_take3.wav` | Keep. Layered CC0 wood-panel knock recording. |
| `door_latch.wav` | Keep. Previously credited recording or layered recording. |
| `door_latch_take2.wav` | Keep. Previously credited recording or layered recording. |
| `door_latch_take3.wav` | Keep. Previously credited recording or layered recording. |
| `door_rattle.wav` | Keep. Previously credited recording or layered recording. |
| `door_slam.wav` | Keep. Previously credited recording or layered recording. |
| `door_slam_take2.wav` | Keep. Previously credited recording or layered recording. |
| `door_unlatch.wav` | Keep. Previously credited recording or layered recording. |
| `door_unlatch_take2.wav` | Keep. Previously credited recording or layered recording. |
| `doorbell_ding.wav` | Replace. Currently synthesized or approximate. |
| `doorbell_dong.wav` | Replace. Currently synthesized or approximate. |
| `drain_gurgle.wav` | Replace. Currently synthesized or approximate. |
| `drain_lever.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `drill_whir.wav` | Recorded Freesound edit. CC0. |
| `dryer_run.wav` | Replace. Currently synthesized or approximate. |
| `duck_plop.wav` | Replace. Currently synthesized or approximate. |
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
| `fireball_boom.wav` | Keep. Deliberately synthesized tone, static or dramatic effect. |
| `fluid_squirt.wav` | Replace. Currently synthesized or approximate. |
| `fridge_door_close.ogg` | Keep. Direct CC0 recording edited for playback. |
| `fridge_door_open.ogg` | Keep. Direct CC0 recording edited for playback. |
| `garage_door_clunk.wav` | Keep. Previously credited recording or layered recording. |
| `garage_door_hum.wav` | Keep. Direct CC0 recording edited for playback. |
| `garage_door_thud.wav` | Keep. Previously credited recording or layered recording. |
| `hand_sizzle.wav` | Replace. Currently synthesized or approximate. |
| `hood_fan.wav` | Recorded Freesound edit. CC0. |
| `hose_rewind.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `hutch_door_shut.wav` | Keep. Previously credited recording or layered recording. |
| `hutch_glass_shut.wav` | Layered CC0 material recordings. A recording of the complete fixture is still wanted. |
| `key_0.wav` | Keep. Deliberately synthesized tone, static or dramatic effect. |
| `key_1.wav` | Keep. Deliberately synthesized tone, static or dramatic effect. |
| `key_2.wav` | Keep. Deliberately synthesized tone, static or dramatic effect. |
| `key_3.wav` | Keep. Deliberately synthesized tone, static or dramatic effect. |
| `key_4.wav` | Keep. Deliberately synthesized tone, static or dramatic effect. |
| `key_5.wav` | Keep. Deliberately synthesized tone, static or dramatic effect. |
| `key_6.wav` | Keep. Deliberately synthesized tone, static or dramatic effect. |
| `key_7.wav` | Keep. Deliberately synthesized tone, static or dramatic effect. |
| `key_8.wav` | Keep. Deliberately synthesized tone, static or dramatic effect. |
| `key_9.wav` | Keep. Deliberately synthesized tone, static or dramatic effect. |
| `key_hash.wav` | Keep. Deliberately synthesized tone, static or dramatic effect. |
| `key_star.wav` | Keep. Deliberately synthesized tone, static or dramatic effect. |
| `microwave_key.wav` | Recorded Freesound edit. CC0. |
| `knock_concrete_1.ogg` | Recorded concrete knuckle tap. CC0. |
| `knock_concrete_2.ogg` | Recorded concrete fist thump. CC0. |
| `knock_metal_1.ogg` | Recorded Freesound edit. CC0. |
| `knock_metal_2.ogg` | Recorded Freesound edit. CC0. |
| `knock_metal_3.ogg` | Recorded Freesound edit. CC0. |
| `knock_cloth_1.ogg` | Recorded Freesound edit. CC BY 4.0. |
| `knock_cloth_2.ogg` | Recorded Freesound edit. CC BY 4.0. |
| `knock_cloth_3.ogg` | Recorded Freesound edit. CC BY 4.0. |
| `knock_ceramic_1.ogg` | Recorded Freesound edit. CC0. |
| `knock_ceramic_2.ogg` | Recorded Freesound edit. CC0. |
| `knock_ceramic_3.ogg` | Recorded Freesound edit. CC0. |
| `knock_plastic_1.ogg` | Recorded Freesound edit. CC0. |
| `knock_plastic_2.ogg` | Recorded Freesound edit. CC0. |
| `knock_plastic_3.ogg` | Recorded Freesound edit. CC0. |
| `knob_chunk.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `knob_click.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `lamp_click.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `land_glass.ogg` | Legacy recording. The corresponding gameplay cue has numbered takes. |
| `land_glass_1.ogg` | Keep. Direct CC0 recording edited for playback. |
| `land_glass_2.ogg` | Keep. Direct CC0 recording edited for playback. |
| `land_glass_3.ogg` | Keep. Direct CC0 recording edited for playback. |
| `land_glass_take2.ogg` | Legacy recording. The corresponding gameplay cue has numbered takes. |
| `land_glass_take3.ogg` | Legacy recording. The corresponding gameplay cue has numbered takes. |
| `land_metal.ogg` | Keep. Previously credited recording or layered recording. |
| `land_metal_take2.ogg` | Keep. Previously credited recording or layered recording. |
| `land_metal_take3.ogg` | Keep. Previously credited recording or layered recording. |
| `land_plastic.ogg` | Keep. Previously credited recording or layered recording. |
| `land_plastic_take2.ogg` | Keep. Previously credited recording or layered recording. |
| `land_plastic_take3.ogg` | Keep. Previously credited recording or layered recording. |
| `land_soft.ogg` | Keep. Previously credited recording or layered recording. |
| `land_soft_take2.ogg` | Keep. Previously credited recording or layered recording. |
| `land_soft_take3.ogg` | Keep. Previously credited recording or layered recording. |
| `land_wood.ogg` | Keep. Previously credited recording or layered recording. |
| `land_wood_take2.ogg` | Keep. Previously credited recording or layered recording. |
| `land_wood_take3.ogg` | Keep. Previously credited recording or layered recording. |
| `laundry_done.wav` | Keep. Deliberately synthesized tone, static or dramatic effect. |
| `laundry_drum.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `laundry_shut.wav` | Keep. Previously credited recording or layered recording. |
| `lighter_click.wav` | Legacy synthesized fallback. The recorded numbered takes have priority. |
| `lighter_click_1.ogg` | Keep. Direct CC0 recording edited for playback. |
| `lighter_click_2.ogg` | Keep. Direct CC0 recording edited for playback. |
| `lighter_click_3.ogg` | Keep. Direct CC0 recording edited for playback. |
| `lisa_book_shelve.wav` | Keep. Previously credited recording or layered recording. |
| `lisa_book_slide.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `lisa_globe_tick.wav` | Keep. Previously credited recording or layered recording. |
| `mantel_clock_tick.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `microwave_ding.wav` | Recorded Freesound edit. CC0. |
| `microwave_hum.wav` | Recorded Freesound edit. CC0. |
| `mirror_cabinet_open.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `mirror_cabinet_shut.wav` | Layered CC0 material recordings. A recording of the complete fixture is still wanted. |
| `needle_drop.ogg` | Replace with a recording of the actual part. Current recorded stand-in. |
| `note_music_box.wav` | Optional upgrade. A dedicated recorded instrument would add a natural attack. |
| `pacifier_squeak.wav` | Replace. Currently synthesized or approximate. |
| `paper_rustle.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `paper_tear.wav` | Replace. Currently synthesized or approximate. |
| `piano_a0.ogg` | Legacy CC BY grand piano bank. The lid recipe uses three note tails. |
| `piano_a1.ogg` | Legacy CC BY grand piano bank. The lid recipe uses three note tails. |
| `piano_a2.ogg` | Legacy CC BY grand piano bank. The lid recipe uses three note tails. |
| `piano_a3.ogg` | Legacy CC BY grand piano bank. The lid recipe uses three note tails. |
| `piano_a4.ogg` | Legacy CC BY grand piano bank. The lid recipe uses three note tails. |
| `piano_a5.ogg` | Legacy CC BY grand piano bank. The lid recipe uses three note tails. |
| `piano_a6.ogg` | Legacy CC BY grand piano bank. The lid recipe uses three note tails. |
| `piano_a7.ogg` | Legacy CC BY grand piano bank. The lid recipe uses three note tails. |
| `piano_c1.ogg` | Legacy CC BY grand piano bank. The lid recipe uses three note tails. |
| `piano_c2.ogg` | Legacy CC BY grand piano bank. The lid recipe uses three note tails. |
| `piano_c3.ogg` | Legacy CC BY grand piano bank. The lid recipe uses three note tails. |
| `piano_c4.ogg` | Legacy CC BY grand piano bank. The lid recipe uses three note tails. |
| `piano_c5.ogg` | Legacy CC BY grand piano bank. The lid recipe uses three note tails. |
| `piano_c6.ogg` | Legacy CC BY grand piano bank. The lid recipe uses three note tails. |
| `piano_c7.ogg` | Legacy CC BY grand piano bank. The lid recipe uses three note tails. |
| `piano_c8.ogg` | Legacy CC BY grand piano bank. The lid recipe uses three note tails. |
| `piano_ds1.ogg` | Legacy CC BY grand piano bank. The lid recipe uses three note tails. |
| `piano_ds2.ogg` | Legacy CC BY grand piano bank. The lid recipe uses three note tails. |
| `piano_ds3.ogg` | Legacy CC BY grand piano bank. The lid recipe uses three note tails. |
| `piano_ds4.ogg` | Legacy CC BY grand piano bank. The lid recipe uses three note tails. |
| `piano_ds5.ogg` | Legacy CC BY grand piano bank. The lid recipe uses three note tails. |
| `piano_ds6.ogg` | Legacy CC BY grand piano bank. The lid recipe uses three note tails. |
| `piano_ds7.ogg` | Legacy CC BY grand piano bank. The lid recipe uses three note tails. |
| `piano_fs1.ogg` | Legacy CC BY grand piano bank. The lid recipe uses three note tails. |
| `piano_fs2.ogg` | Legacy CC BY grand piano bank. The lid recipe uses three note tails. |
| `piano_fs3.ogg` | Legacy CC BY grand piano bank. The lid recipe uses three note tails. |
| `piano_fs4.ogg` | Legacy CC BY grand piano bank. The lid recipe uses three note tails. |
| `piano_fs5.ogg` | Legacy CC BY grand piano bank. The lid recipe uses three note tails. |
| `piano_fs6.ogg` | Legacy CC BY grand piano bank. The lid recipe uses three note tails. |
| `piano_fs7.ogg` | Legacy CC BY grand piano bank. The lid recipe uses three note tails. |
| `piano_lid_shut.wav` | Keep. Previously credited recording or layered recording. |
| `picture_knock.wav` | Legacy recording. The corresponding gameplay cue has numbered takes. |
| `picture_knock_1.ogg` | Keep. Direct CC0 recording edited for playback. |
| `picture_knock_2.ogg` | Keep. Direct CC0 recording edited for playback. |
| `picture_knock_3.ogg` | Keep. Direct CC0 recording edited for playback. |
| `punching_bag_thump.wav` | Keep. Previously credited recording or layered recording. |
| `punching_bag_thump_take2.wav` | Keep. Previously credited recording or layered recording. |
| `punching_bag_thump_take3.wav` | Keep. Previously credited recording or layered recording. |
| `record_lid_down.ogg` | Replace with a recording of the actual part. Current recorded stand-in. |
| `revolver_shot.wav` | Replace. Currently synthesized or approximate. |
| `sax_note.wav` | Replace. Currently synthesized or approximate. |
| `shower_curtain_rings.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `skateboard_roll.wav` | Recorded Freesound edit. CC0. |
| `slide_knock.wav` | Keep. Previously credited recording or layered recording. |
| `slide_knock_take2.wav` | Keep. Previously credited recording or layered recording. |
| `slide_shut.wav` | Keep. Previously credited recording or layered recording. |
| `slide_shut_take2.wav` | Keep. Previously credited recording or layered recording. |
| `slingshot_twang.wav` | Replace. Currently synthesized or approximate. |
| `soap_slip.wav` | Replace. Currently synthesized or approximate. |
| `spin_click.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `spray_mist.wav` | Replace. Currently synthesized or approximate. |
| `stove_burn.wav` | Recorded Freesound edit. CC0. |
| `stove_ignite.wav` | Replace. Currently synthesized or approximate. |
| `stove_tick.wav` | Replace. Currently synthesized or approximate. |
| `tape_chunk.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `tape_tick.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `tape_zip.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `toaster_down.wav` | Keep. Previously credited recording or layered recording. |
| `toaster_ding.wav` | Recorded Freesound edit. CC0. |
| `toaster_pop.wav` | Keep. Previously credited recording or layered recording. |
| `toilet_clack.wav` | Layered CC0 material recordings. A recording of the complete fixture is still wanted. |
| `toilet_flush.wav` | Replace. Currently synthesized or approximate. |
| `toilet_refill.wav` | Replace. Currently synthesized or approximate. |
| `toy_box_creak.wav` | Keep. Previously credited recording or layered recording. |
| `toy_box_shut.wav` | Keep. Previously credited recording or layered recording. |
| `toy_chest_creak.wav` | Keep. Previously credited recording or layered recording. |
| `toy_chest_thud.wav` | Keep. Previously credited recording or layered recording. |
| `tv_static.wav` | Keep. Deliberately synthesized tone, static or dramatic effect. |
| `upright_102_hard.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_102_soft.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_105_hard.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_105_soft.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_108_hard.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_108_soft.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_21_hard.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_21_soft.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_24_hard.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_24_soft.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_27_hard.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_27_soft.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_30_hard.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_30_soft.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_33_hard.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_33_soft.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_36_hard.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_36_soft.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_39_hard.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_39_soft.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_42_hard.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_42_soft.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_45_hard.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_45_soft.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_48_hard.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_48_soft.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_51_hard.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_51_soft.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_54_hard.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_54_soft.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_57_hard.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_57_soft.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_60_hard.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_60_soft.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_63_hard.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_63_soft.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_66_hard.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_66_soft.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_69_hard.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_69_soft.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_72_hard.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_72_soft.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_75_hard.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_75_soft.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_78_hard.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_78_soft.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_81_hard.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_81_soft.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_84_hard.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_84_soft.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_87_hard.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_87_soft.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_90_hard.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_90_soft.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_93_hard.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_93_soft.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_96_hard.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_96_soft.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_99_hard.ogg` | Keep. Playable CC0 upright piano layer. |
| `upright_99_soft.ogg` | Keep. Playable CC0 upright piano layer. |
| `vcr_eject.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `vcr_insert.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `vcr_latch.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `vice_grip.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `washer_run.wav` | Replace. Currently synthesized or approximate. |
| `water_boil.wav` | Keep. Direct CC0 recording edited for playback. |
| `water_run.ogg` | Recorded Freesound edit. CC0. |
| `xylophone_c5.wav` | Optional upgrade. A dedicated recorded instrument would add a natural attack. |
