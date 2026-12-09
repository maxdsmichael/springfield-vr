# Sound audit and sourcing list

This is a source and code inventory for the shipped sound effects. Keep means the sound fits its use on paper or has a suitable direct recording. Replace marks a synthesized or approximate sound where a better recording is wanted. Ear checks on Quest are still open. The [credits](../godot/sounds/CREDITS.md) link to the source of every newly edited take. The TV and record player also accept local media, so those files depend on the installation.

## Shopping list

Use dry, close, mono-friendly CC0 or CC BY recordings. Keep the contributor, source URL and licence with each file. For repeated impacts, ask for three distinct takes at each strength, with a little silence on either side. For loops, capture a few seconds of steady sound and keep start and stop sounds in separate files if available.

| Search for or record | What the build has now |
|---|---|
| Wood, glass, metal, plastic, cloth, paper and ceramic impacts at soft and hard strengths | Wood, metal, plastic and soft impacts already vary. Glass has several light takes and three breaks. Separate book, cloth and ceramic recordings and hard glass impacts still need sourcing. |
| Wood front-door knock and mechanical two-note doorbell | The current chime uses two synthesized notes. The hand knock is review card 1. |
| Handheld lighter flick, separate flame hiss and fireplace crackle | Recorded flicks and a hearth loop are in this branch. A sustained close flame hiss would help distinguish the flame from the click. |
| Upright piano, fallboard and lamp pull chain | The playable piano has soft and hard CC0 layers. The fallboard is a combination of recorded wood and strings. Source a real fallboard and a pull chain. |
| Record player dust cover and stylus landing | Both use quiet recorded impacts as stand-ins. A dry lid-close and a close-miked stylus landing would replace them. |
| Dishwasher latch, fridge hum, microwave door and running fan | The dishwasher pump and refrigerator doors have direct recordings. Source the fridge compressor, dishwasher latch and microwave parts. |
| Water into water, steel and a cup, dripping, shower and drain | Running water and simmering boil have direct recordings. Source the impacts, pour, washing-up sounds and draining separately. |
| Coffee machine gurgle and rocker | Source coffee dripping into a pot and the latch of its switch. |
| Toaster lowering, release and ding | The existing mechanical and bell combination is an edited stand-in. Direct captures need three short takes. |
| Garage door opener, relay and button | The opener loop is a real recording. Source its relay/button and impact at each end of travel. |
| Drill from slow to full speed and biting into wood, tape pull and retract, saw and clamp | The drill uses a recorded motor segment driven by the trigger. Get longer holds at several speeds and a drill bite. Tape sounds are stand-ins. Saw and clamp need their own recordings. |
| Hose spray, perfume spritz and squeeze-bottle stream | Source dry recordings of the nozzle starts, sustained spray and stops. |
| Rubber squeak, bath plop, toilet flush/refill, washer, dryer, sax, skateboard and paper tear | The duck already has 15 recorded squeezes. The other cues still use synthesis or generic effects. |

## Packaged effects

The table covers every .ogg and .wav in godot/sounds. The [resource index](../godot/sounds/README.md) describes the game actions that use them.

| File | Verdict |
|---|---|
| `alarm_clock_buzz.wav` | Keep. Deliberately synthesized tone, static or dramatic effect. |
| `alarm_clock_click.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `blender_run.wav` | Replace. Currently synthesized or approximate. |
| `bottle_fizz.wav` | Replace. Currently synthesized or approximate. |
| `bottle_pop.wav` | Legacy recording. The corresponding gameplay cue has numbered takes. |
| `bottle_pop_1.ogg` | Keep. Direct CC0 recording edited for playback. |
| `break_glass.ogg` | Legacy recording. The corresponding gameplay cue has numbered takes. |
| `break_glass_1.ogg` | Keep. Direct CC0 recording edited for playback. |
| `break_glass_2.ogg` | Keep. Direct CC0 recording edited for playback. |
| `break_glass_3.ogg` | Keep. Direct CC0 recording edited for playback. |
| `car_horn.wav` | Replace. Currently synthesized or approximate. |
| `chandelier_jingle.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `chandelier_jingle_take2.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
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
| `drill_whir.wav` | Keep. Direct CC0 recording edited for playback. |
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
| `fire_crackle.wav` | Keep. Direct CC0 recording edited for playback. |
| `fireball_boom.wav` | Keep. Deliberately synthesized tone, static or dramatic effect. |
| `fluid_squirt.wav` | Replace. Currently synthesized or approximate. |
| `fridge_door_close.ogg` | Keep. Direct CC0 recording edited for playback. |
| `fridge_door_open.ogg` | Keep. Direct CC0 recording edited for playback. |
| `garage_door_clunk.wav` | Keep. Previously credited recording or layered recording. |
| `garage_door_hum.wav` | Keep. Direct CC0 recording edited for playback. |
| `garage_door_thud.wav` | Keep. Previously credited recording or layered recording. |
| `hand_sizzle.wav` | Replace. Currently synthesized or approximate. |
| `hood_fan.wav` | Replace. Currently synthesized or approximate. |
| `hose_rewind.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `hutch_door_shut.wav` | Keep. Previously credited recording or layered recording. |
| `hutch_glass_shut.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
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
| `microwave_ding.wav` | Keep. Previously credited recording or layered recording. |
| `microwave_hum.wav` | Replace. Currently synthesized or approximate. |
| `mirror_cabinet_open.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `mirror_cabinet_shut.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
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
| `skateboard_roll.wav` | Replace. Currently synthesized or approximate. |
| `slide_knock.wav` | Keep. Previously credited recording or layered recording. |
| `slide_knock_take2.wav` | Keep. Previously credited recording or layered recording. |
| `slide_shut.wav` | Keep. Previously credited recording or layered recording. |
| `slide_shut_take2.wav` | Keep. Previously credited recording or layered recording. |
| `slingshot_twang.wav` | Replace. Currently synthesized or approximate. |
| `soap_slip.wav` | Replace. Currently synthesized or approximate. |
| `spin_click.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `spray_mist.wav` | Replace. Currently synthesized or approximate. |
| `stove_burn.wav` | Replace. Currently synthesized or approximate. |
| `stove_ignite.wav` | Replace. Currently synthesized or approximate. |
| `stove_tick.wav` | Replace. Currently synthesized or approximate. |
| `tape_chunk.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `tape_tick.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `tape_zip.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
| `toaster_down.wav` | Keep. Previously credited recording or layered recording. |
| `toaster_ding.wav` | Keep. Layered CC0 metallic timer-bell chime. |
| `toaster_pop.wav` | Keep. Previously credited recording or layered recording. |
| `toilet_clack.wav` | Replace with a recording of the actual part. Current recorded stand-in. |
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
| `water_run.ogg` | Keep. Public-domain running-water recording. |
| `xylophone_c5.wav` | Optional upgrade. A dedicated recorded instrument would add a natural attack. |
