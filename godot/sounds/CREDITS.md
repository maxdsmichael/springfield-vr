# Where the recorded sounds came from

## Church organ

The [Versilian Community Sample Library](https://github.com/sgossner/VCSL/tree/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Aerophones/Edge-blown%20Aerophones) is released under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). Thanks to Sam Gossner and Versilian Studios LLC.

* Simon Dalzell of Ivy Audio recorded Pipe Organ in winter 2015–16. The quiet and loud manuals became `organ_diapason.wav` and `organ_chorus.wav`. The two pedal registrations became `organ_bass.wav` and `organ_bombarde.wav`. The motor is from Rode_Blower in the same set, `organ_blower.wav`.
* Versilian Studios' Renaissance Organ 8-foot, 4-foot and Full became `organ_wood.wav`, `organ_flute.wav` and `organ_plenum.wav`.
* `organ_stops.wav` contains four switch actions from [Church Organ Stops, Multi, A.wav](https://freesound.org/people/InspectorJ/sounds/330621/) by InspectorJ ([www.jshaw.co.uk](https://www.jshaw.co.uk)) of Freesound.org, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Cut from the [high-quality Ogg preview](https://cdn.freesound.org/previews/330/330621_5121236-hq.ogg), trimmed, filtered, faded and levelled.

`tools/organ_notes.py` mixes the recordings down to mono, removes rumble, resamples to 32 kHz and balances the levels. It packs the 145 recorded attacks, matched loops and corresponding key releases into seven banks. The blower has its own loop. The filenames are internal names for registrations. Several recordings contain more than one rank.

## Pool at Moe's

Each cue is a cut from a Freesound recording. The [editing script](../../tools/sounds/recordings/pool.py) sets the in and out points, mono conversion, 55 Hz high-pass filter, fades and peak levels. The sound ID names the local HQ preview. The roll uses MP3 with a 1150 Hz low-pass filter and a crossfade for looping. The other cuts use Ogg. The sources use [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) except for the roll and the return.

| Files | Recording and creator | Licence |
|---|---|---|
| `pool_cue_1.ogg`, `pool_cue_2.ogg` | [Pool Ball Strike](https://freesound.org/people/ChloePieterse/sounds/763603/) by ChloePieterse | CC0 |
| `pool_ball_1.ogg` | [billiard ball clack](https://freesound.org/people/Za-Games/sounds/539854/) by Za-Games | CC0 |
| `pool_ball_2.ogg`, `pool_ball_3.ogg` | [pool ball hits pool ball](https://freesound.org/people/Hankof/sounds/655629/) by Hankof | CC0 |
| `pool_rail.ogg` | [pool-ball-bounce-off-rail](https://freesound.org/s/42364/) by mccarthy@bedmas.com | CC0 |
| `pool_pocket.ogg` | [B_1 pool ball falling](https://freesound.org/people/Yarmonics/sounds/441857/) by Stuart Bowditch for Yarmonics | CC0 |
| `pool_break.ogg` | [Pool_Table_Break](https://freesound.org/people/AmberdeMeillon/sounds/443052/) by AmberdeMeillon | CC0 |
| `pool_return.ogg` | [pool ball rolling through the mechanism](https://freesound.org/people/cameronmusic/sounds/138403/) by cameronmusic | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) |
| `pool_roll.ogg` | [ae.Billiard Ball Rolling](https://freesound.org/people/Bunyi/sounds/45804/) by Bunyi | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |

## The Kwik-E-Mart

These are cuts of eight Freesound recordings. The [shop edit list](../../tools/sounds/recordings/shop.py) names each source by its ID, with the in and out points, mono mix, rumble filter, gain and fades. The high-quality Ogg previews play at their original pitch, except the drink pour. The game slows that a little as it plays, because ice is thicker than soda. The join of each motor loop sits where the two ends hold the same level.

| Files | Recording and creator | Licence |
|---|---|---|
| `shop_door_open_1.ogg`, `shop_door_open_2.ogg`, `shop_door_close_1.ogg`, `shop_door_close_2.ogg` | [autoslidingdoors01.aiff](https://freesound.org/people/klangfabrik/sounds/195905/) by klangfabrik | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `shop_bell_1.ogg`, `shop_bell_2.ogg`, `shop_bell_3.ogg` | [Shop door bell.wav](https://freesound.org/people/775noise/sounds/494565/) by 775noise | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `till_key_1.ogg`, `till_key_2.ogg`, `till_key_3.ogg`, `till_key_4.ogg`, `till_key_5.ogg` | [Antique Cash Register](https://freesound.org/people/sound_and_fury/sounds/878692/) by sound_and_fury | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `till_open_1.ogg`, `till_open_2.ogg`, `till_open_3.ogg`, `till_shut_1.ogg`, `till_shut_2.ogg` | [cash register old antique open close drawer with bell ring various combinations.wav](https://freesound.org/people/kyles/sounds/452572/) by kyles | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `slush_motor.ogg` | [Ice and Slushie Machine](https://freesound.org/people/motherisopod/sounds/859821/) by motherisopod | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `slush_pour.ogg` | [sodamachine](https://freesound.org/people/MAGS1330/sounds/832250/) by MAGS1330 | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `cooler_hum.ogg` | [grocery store fridge mechanical sound, spaceship ambient droning](https://freesound.org/people/tlalexander/sounds/609830/) by tlalexander | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `vending_hum.ogg` | [Vending Machine Hum.wav](https://freesound.org/people/doom.blu/sounds/636034/) by doom.blu | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |

## The town and the teddy bear

These are cuts of seven Freesound recordings, made from Freesound's high-quality previews. The [town edit list](../../tools/sounds/recordings/town.py) names each source by its ID, with the in and out points, mono mix, rumble filter, gain and fades. The bear's highs are turned down a little, because the microphone lay in the filling. The relay uses one microphone of its pair. The game plays the relay a little lower or higher for each lamp.

| Files | Recording and creator | Licence |
|---|---|---|
| `monument_palm_1.ogg`, `monument_palm_2.ogg`, `monument_palm_3.ogg` | [Hand thumps on wall](https://freesound.org/people/lreeve/sounds/862895/) by lreeve. Three soft hits | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `bear_squeeze_1.ogg`, `bear_squeeze_2.ogg`, `bear_squeeze_3.ogg`, `bear_release_1.ogg`, `bear_release_2.ogg` | [08. Relleno de oso.wav](https://freesound.org/people/lemigoga/sounds/427719/) by lemigoga. Five pieces of its rustles | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `school_bell.ogg` | [School Bell - Fire Bell.wav](https://freesound.org/people/Dave%20Welsh/sounds/523317/) by Dave Welsh. The fourth ring, with its hum | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `vending_key_1.ogg`, `vending_key_2.ogg`, `vending_key_3.ogg` | [Vending Machine Buttons](https://freesound.org/people/vhschool2019/sounds/716931/) by vhschool2019. Three keys going down | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `vending_works.ogg` | [Vending Machine.wav](https://freesound.org/people/ecodios/sounds/120005/) by ecodios. Cut from 3.296 to 5.920 s, mixed to mono, high-pass at 120 Hz, levelled and faded | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) |
| `tester_relay.ogg` | [A relay switch being activated.](https://freesound.org/people/bassmosphere/sounds/384698/) by bassmosphere | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `tester_bell.ogg` | [satt_pc1f113_longbell.wav](https://freesound.org/people/relwin/sounds/171071/) by relwin | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |

## The car and the board

These are cuts of 25 Freesound recordings. 17 are made from the original files. The wipers, the gear lever, the two horns, the two bumps and the rolls on wood and on carpet are made from Freesound's high-quality previews. The [car edit list](../../tools/sounds/recordings/car.py), the [engine edit list](../../tools/sounds/recordings/engine.py) and the [board edit list](../../tools/sounds/recordings/skateboard.py) name each source by its ID, with the in and out points, filters, gain and fades. Every cut is mono, filtered, levelled and faded at its end. The board cuts use one microphone of each stereo pair. The loops overlap at their joins. The pitch is as recorded, but the two horns are played lower. The three takes on grass come from two more recordings, in Freesound's compressed previews, by the [lawn edit list](../../tools/sounds/recordings/lawn.py). Two of them are played lower. The table says what else we changed.

| Files | Recording and creator | Our edits | Licence |
|---|---|---|---|
| `drive_start.ogg`, `drive_idle.wav`, `drive_stop.ogg` | [Chevrolet Impala (1980) RPM variations outside 4 mics](https://freesound.org/people/YannSauvin/sounds/779211/) by YannSauvin | Two of its four microphones mixed, treble turned down, exhaust bangs limited in the start. The loop overlaps by 100 ms. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `drive_exhaust_690.wav`, `drive_exhaust_738.wav`, `drive_exhaust_830.wav`, `drive_exhaust_910.wav`, `drive_exhaust_1000.wav`, `drive_exhaust_1110.wav`, `drive_exhaust_1245.wav`, `drive_exhaust_1355.wav`, `drive_exhaust_1480.wav`, `drive_exhaust_1610.wav`, `drive_exhaust_1780.wav`, `drive_exhaust_1995.wav`, `drive_exhaust_2140.wav`, `drive_exhaust_2350.wav`, `drive_exhaust_gas_910.wav`, `drive_exhaust_gas_1000.wav`, `drive_exhaust_gas_1110.wav`, `drive_exhaust_gas_1245.wav`, `drive_exhaust_gas_1355.wav`, `drive_exhaust_gas_1480.wav`, `drive_exhaust_gas_1610.wav`, `drive_exhaust_gas_1780.wav`, `drive_exhaust_gas_1960.wav`, `drive_exhaust_gas_2140.wav`, `drive_exhaust_gas_2340.wav`, `drive_motor_690.wav`, `drive_motor_738.wav`, `drive_motor_830.wav`, `drive_motor_910.wav`, `drive_motor_1000.wav`, `drive_motor_1110.wav`, `drive_motor_1245.wav`, `drive_motor_1355.wav`, `drive_motor_1480.wav`, `drive_motor_1610.wav`, `drive_motor_1780.wav`, `drive_motor_1995.wav`, `drive_motor_2140.wav`, `drive_motor_2350.wav`, `drive_exhaust_rise_1.wav`, `drive_exhaust_rise_2.wav`, `drive_exhaust_rise_3.wav`, `drive_motor_rise_1.wav`, `drive_motor_rise_2.wav`, `drive_motor_rise_3.wav`, `drive_exhaust_fall_1.wav`, `drive_exhaust_fall_2.wav`, `drive_exhaust_fall_3.wav`, `drive_motor_fall_1.wav`, `drive_motor_fall_2.wav`, `drive_motor_fall_3.wav` | [Chevrolet Impala (1980) RPM variations outside 4 mics](https://freesound.org/people/YannSauvin/sounds/779211/) by YannSauvin | Cut into whole turns of the engine. The microphone at the tailpipe and the one at the engine stay apart. The loops are brought to one speed each and to one loudness and tone from one to the next. In the loops with an open throttle steady cycles are given the tone of the real open throttle. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `drive_road.wav` | [Interior Prius driving_some suspension bumps.wav](https://freesound.org/people/buddhafish/sounds/327712/) by buddhafish | High-pass at 55 Hz. The loop overlaps by 300 ms. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `drive_bump_1.ogg`, `drive_bump_2.ogg` | [Geo Prizm interior takeoff and drive around 2](https://freesound.org/people/jhumbucker/sounds/193781/) by jhumbucker | Cut at 44.15 and 47.32 s. High-pass at 90 Hz, twice, against the hum of the engine. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `drive_gravel.wav` | [auto car driving on gravel ext deep bassy.flac](https://freesound.org/people/kyles/sounds/637162/) by kyles | High-pass at 45 Hz. The loop overlaps by 250 ms. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `drive_skid.ogg` | [Henkilöauto, tulo asfaltilla, jarrutus / A car approaching on asphalt, braking, tyres screeching, Dodge Charger 471 V8](https://freesound.org/people/YleArkisto/sounds/244782/) by YleArkisto | High-pass at 420 Hz, which removes the engine. | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `car_wiper_wet_out.ogg`, `car_wiper_wet_back.ogg` | [Car Windshield Wipers](https://freesound.org/people/kev_durr/sounds/349188/) by kev_durr | Two later strokes of the same blades as in the dry pair, cut at 18.80 and 19.70 s, without their treble. One microphone, high-pass at 160 Hz, steep low-pass at 1.2 kHz. Compressed more, and limited by 4 dB, so that they turn softly. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `car_wiper_dry_out.ogg`, `car_wiper_dry_back.ogg` | [Car Windshield Wipers](https://freesound.org/people/kev_durr/sounds/349188/) by kev_durr | Cut at 4.76 and 3.88 s. One microphone, high-pass at 110 Hz. Lightly compressed and limited by 4 dB, so that the rubbing is nearer to the thump. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `car_indicator_on.ogg`, `car_indicator_off.ogg` | [Turn Signal on 1979 Mercury Zephyr Sedan](https://freesound.org/people/j_soundeffects/sounds/635999/) by j_soundeffects | High-pass at 420 Hz. | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `car_key_in.ogg` | [Key in Ignition on 1979 Mercury Zephyr Sedan](https://freesound.org/people/j_soundeffects/sounds/635992/) by j_soundeffects | High-pass at 140 Hz. | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `car_key_turn.ogg` | [Key Turn on 1979 Mercury Zephyr Sedan](https://freesound.org/people/j_soundeffects/sounds/635993/) by j_soundeffects | High-pass at 140 Hz. | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `car_parking_brake_on.ogg`, `car_parking_brake_off.ogg` | [Parking Brake Apply/Release on 1979 Mercury Zephyr Sedan](https://freesound.org/people/j_soundeffects/sounds/636001/) by j_soundeffects | High-pass at 90 and 70 Hz. | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `car_window_crank_1.ogg`, `car_window_crank_2.ogg`, `car_window_crank_3.ogg`, `car_window_crank_4.ogg` | [Window Down/Up on 1979 Mercury Zephyr Sedan](https://freesound.org/people/j_soundeffects/sounds/635978/) by j_soundeffects | High-pass at 1 kHz, which removes the hum. Each cut swells in and out. | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `car_gear_1.ogg`, `car_gear_2.ogg` | [Column Gear Select Up (mono).wav](https://freesound.org/people/E-Audio/sounds/118243/) by E-Audio | High-pass at 60 Hz. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `car_gear_3.ogg` | [Column Gear Select Down (mono).wav](https://freesound.org/people/E-Audio/sounds/118242/) by E-Audio | High-pass at 60 Hz. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `car_horn_sedan_start.wav`, `car_horn_sedan_hold.wav`, `car_horn_sedan_end.ogg` | [car-horn.wav](https://freesound.org/people/krissyeliot/sounds/125520/) by krissyeliot | The second press, begun, held and let go. Played 4.35 semitones lower. High-pass at 60 Hz. The held part loops with a 100 ms overlap. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `car_horn_wagon_start.wav`, `car_horn_wagon_hold.wav`, `car_horn_wagon_end.ogg` | [truck pickup horn honk aggressive annoyed various2 +engine idling.wav](https://freesound.org/people/kyles/sounds/450820/) by kyles | The first press, in the same three parts. Played 4.75 semitones lower. High-pass at 200 Hz, which takes most of the engine. The held part loops with a 100 ms overlap. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `car_hood_open.ogg`, `car_hood_shut.ogg` | [Classic Car Ford Mustang Bonnet Open And Close.wav](https://freesound.org/people/mincedbeats/sounds/630546/) by mincedbeats | High-pass at 60 and 45 Hz. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `car_trunk_open.ogg`, `car_trunk_shut.ogg` | [Car Trunk.wav](https://freesound.org/people/Tokyoshowdown/sounds/264892/) by Tokyoshowdown | High-pass at 80 and 60 Hz. The slam is limited by 6 dB. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `car_door_open.ogg`, `car_door_shut_1.ogg`, `car_door_shut_2.ogg`, `car_door_shut_3.ogg` | [auto old station wagon ext door close slam sweet heavy rattle chunky various.wav](https://freesound.org/people/kyles/sounds/450765/) by kyles | High-pass between 40 and 70 Hz. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `skateboard_push_1.ogg`, `skateboard_push_2.ogg` | [Skateboard ride ollie then stop lift board.wav](https://freesound.org/people/visionear/sounds/540777/) by visionear | Two whole pushes, cut at 3.41 and 4.69 s, with the wheels under them. High-pass at 45 Hz. The hum of the wheels round 500 Hz is turned down by 6 dB, the shoe above 1.5 kHz and the weight below 150 Hz are turned up. Limited by 2 dB. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `skateboard_push_3.ogg`, `skateboard_push_4.ogg` | [BPS-SKATEBOARDING RIDING-City Street-Pushing-Fast-Long Strides-1.wav](https://freesound.org/people/bspiller5/sounds/478165/) by bspiller5 | Two whole pushes, cut at 22.34 and 9.41 s. The same, with the hum round 700 Hz turned down by 14 dB. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `skateboard_lift.ogg` | [Skateboard ride ollie then stop lift board.wav](https://freesound.org/people/visionear/sounds/540777/) by visionear | High-pass at 130 Hz. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `skateboard_joint_1.ogg`, `skateboard_joint_2.ogg`, `skateboard_joint_3.ogg`, `skateboard_joint_4.ogg` | [Skateboarding down the sidewalk on a mellow hill](https://freesound.org/people/Rh1nobot/sounds/737439/) by Rh1nobot | High-pass at 140 Hz. | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `skateboard_land_1.ogg`, `skateboard_land_2.ogg`, `skateboard_land_3.ogg` | [BPS-SKATEBOARDING GRINDS-Slides-Concrete Ledge-Multiple Lands-1.wav](https://freesound.org/people/bspiller5/sounds/478164/) by bspiller5 | High-pass at 50 Hz. The low tones below 260 Hz of [655372](https://freesound.org/people/21100495/sounds/655372/) by 21100495 are laid under it. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `skateboard_tail.ogg`, `skateboard_scrape_1.ogg`, `skateboard_scrape_2.ogg`, `skateboard_scrape_3.ogg` | [skateboard grinding on concreate slab.wav](https://freesound.org/people/21100495/sounds/655372/) by 21100495 | High-pass at 60 and 80 Hz. The tail has the click of [478164](https://freesound.org/people/bspiller5/sounds/478164/) by bspiller5 over it. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `skateboard_slap_1.ogg`, `skateboard_slap_3.ogg`, `skateboard_slap_4.ogg`, `skateboard_slap_b_1.ogg`, `skateboard_slap_b_2.ogg`, `skateboard_slap_b_3.ogg`, `skateboard_slap_b_4.ogg` | [skateboard grinding on concreate slab.wav](https://freesound.org/people/21100495/sounds/655372/) by 21100495, and the click from [BPS-SKATEBOARDING GRINDS-Slides-Concrete Ledge-Multiple Lands-1.wav](https://freesound.org/people/bspiller5/sounds/478164/) by bspiller5 | High-pass at 45 and 50 Hz. The click above 1100 Hz is laid over it. The two hardest ones are limited by 2 dB. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `skateboard_slap_2.ogg` | [BPS-SKATEBOARDING GRINDS-Slides-Concrete Ledge-Multiple Lands-1.wav](https://freesound.org/people/bspiller5/sounds/478164/) by bspiller5, and the weight from [skateboard grinding on concreate slab.wav](https://freesound.org/people/21100495/sounds/655372/) by 21100495 | High-pass at 50 Hz. The low tones below 260 Hz are laid under it. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `skateboard_roll_street.wav` | [BPS-SKATEBOARDING RIDING-City Street-Pushing-Fast-Long Strides-1.wav](https://freesound.org/people/bspiller5/sounds/478165/) by bspiller5 | High-pass at 80 Hz. The loop overlaps by 800 ms. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `skateboard_roll_wood.wav` | [Skateboard rolling down wooden bridge.wav](https://freesound.org/people/Bruno_Garcez/sounds/243762/) by Bruno_Garcez | Cut from 47 to 53 s, high-pass at 80 Hz. It gets softer as the board slows down, and that is evened out. The loop overlaps by 800 ms. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `skateboard_roll_carpet.wav` | [Luggage_rolling4.wav](https://freesound.org/people/schaft/sounds/275173/) by schaft | A stand-in: the wheels of a suitcase on a carpet. Two passages, from 45.3 and from 53.05 s, laid over each other. Right microphone, high-pass at 170 Hz, twice, and low-pass at 1.8 kHz against the ticking of the case. The loop overlaps by 800 ms. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `skateboard_grass_1.ogg`, `skateboard_grass_2.ogg`, `skateboard_grass_3.ogg` | [Hands running through grass 21100214.wav](https://freesound.org/people/werrie.f_/sounds/594510/) by werrie.f_, and under it [Rolling lawn mower (SoundAction 169)](https://freesound.org/people/alexarje/sounds/863147/) by alexarje | Cut from Freesound's compressed previews and laid over each other. The hands: right microphone, high-pass at 300 Hz, up to 3 semitones lower, softer and duller toward the end. The mower: only the tones below 300 Hz, high-pass at 55 Hz. | The hands [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/), the mower [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |

## Household effects

The [Kenney](https://kenney.nl) effects come from two packs of physical recordings.

| Pack | Page |
|---|---|
| RPG Audio | https://kenney.nl/assets/rpg-audio |
| Impact Sounds | https://kenney.nl/assets/impact-sounds |

Both are [CC0](https://creativecommons.org/publicdomain/zero/1.0/): anyone may use them for anything, and credit isn't required. We credit Kenney anyway. The packs' own licence notes are in [kenney-license.txt](kenney-license.txt). Only the sounds below are in the repo, already edited, not the packs.

## Basement flame effect

| Files | Recording | Licence |
|---|---|---|
| `scorchbug_roar.ogg`, `scorchbug_tail.ogg` | [Hot air balloon burner](https://freesound.org/people/YannSauvin/sounds/778358/) by YannSauvin. The [offline edit](../../tools/sounds/recordings/scorchbug.py) layers three cuts at different pitches, overlaps the loop and keeps the recorded cutoff separate. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |

## Snow blower and leaf fires

The [seasonal edit list](../../tools/sounds/recordings/seasonal.py) trims the high-quality Freesound previews, filters rumble, mixes to mono and levels the cuts. The starter fades under the engine. The engine and leaf loops overlap at their joins.

| Cue | Recording | Licence |
|---|---|---|
| `snow_start.ogg`, `snow_engine.ogg` | [Snowblower_start_run2.wav](https://freesound.org/people/DCElliott/sounds/381453/) by DCElliott | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) |
| `snow_glass.ogg` | [FX_SNOWBALL_HITS_WINDOW_OUTSIDE.wav](https://freesound.org/people/Olichite/sounds/238895/) by Olichite, trimmed and filtered | [CC0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `snow_wall.ogg` | [Snowball to wall.wav](https://freesound.org/people/juskiddink/sounds/65926/) by juskiddink, trimmed and filtered | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `snow_pack.ogg`, `snow_scoop.ogg` | [sfx_snow_crush-01.wav](https://freesound.org/people/bajko/sounds/378049/) by bajko, two filtered cuts | [CC0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `snow_shed.ogg` | [Snow falling from the trees 2-12-2010.mp3](https://freesound.org/people/Barbamiz/sounds/116136/) by Barbamiz, trimmed and filtered | [CC0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `leaf_burn.ogg` | [The sound of wind blowing and burning leaves in a Vermont forest](https://freesound.org/people/River_flowers/sounds/720878/) by River_flowers | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |

## How the Kenney packs were edited

[tools/kenney_sounds.py](../../tools/kenney_sounds.py) makes every file below from the packs, so its list of recipes is the exact record. To change one, edit its recipe and run `python tools/kenney_sounds.py <folder with the unzipped packs>`. For each one it:

- cuts the stretch of each recording given below (in seconds of the recording), mixed down to mono;
- plays it slower or faster where a speed is given (0.9 is a little lower and longer, as a tape played slow);
- fades it in and out, so it starts and stops without a click, and cuts off the silence before and after;
- mixes the layers of a sound, each starting where given and that many dB under the first, each first brought to its own peak;
- sets the result's loudness against the landing sounds (the `land_*` files, as Kenney recorded them), so a door shutting is no louder than a plate landing. "Level" below is that difference, in dB. The game turns some down again as it plays them. Peaks in the saved file, including estimated peaks between samples, stay below -1 dBFS. A sharp sound is turned down until it fits;
- saves it as a 16-bit mono .wav at 44.1 kHz.

The landing sounds themselves (`land_*.ogg`) are Kenney's recordings as they are, only mixed down to mono (Ogg Vorbis, 44.1 kHz) and turned down as far as the loudest peak among each material's takes needs, all of that material's takes alike. "Level" for them is how far that was.

A name with `_take2`, `_take3` is another take of the same sound: `Sounds.play` picks one at random each time ([lib/sounds.gd](../lib/sounds.gd)), so a door doesn't make exactly the same noise every time.

## The files

| File | Made from | Level |
|---|---|---|
| `door_knock.wav` | Impact Sounds `impactWood_medium_001.ogg` (0 to 0.18 s) + Impact Sounds `impactPlank_medium_000.ogg` (0 to 0.22 s, at 1.08 speed, 5 ms in, -6 dB) | -2 dB |
| `door_knock_take2.wav` | Impact Sounds `impactWood_medium_002.ogg` (0 to 0.18 s) + Impact Sounds `impactPlank_medium_002.ogg` (0 to 0.22 s, at 1.04 speed, 5 ms in, -6 dB) | -2 dB |
| `door_knock_take3.wav` | Impact Sounds `impactWood_medium_004.ogg` (0 to 0.18 s) + Impact Sounds `impactPlank_medium_003.ogg` (0 to 0.22 s, at 1.12 speed, 4 ms in, -6 dB) | -2 dB |
| `slide_knock.wav` | Impact Sounds `impactWood_light_002.ogg` (0 to 0.15 s) | -4 dB |
| `slide_knock_take2.wav` | Impact Sounds `impactWood_light_004.ogg` (0 to 0.15 s) | -4 dB |
| `slide_shut.wav` | Impact Sounds `impactWood_medium_002.ogg` + RPG Audio `metalLatch.ogg` (0.038 to 0.08 s, 20 ms in, -8 dB) | -2 dB |
| `slide_shut_take2.wav` | Impact Sounds `impactWood_medium_004.ogg` + RPG Audio `metalLatch.ogg` (0.038 to 0.08 s, at 0.9 speed, 25 ms in, -8 dB) | -2 dB |
| `toaster_down.wav` | Impact Sounds `impactTin_medium_002.ogg` + RPG Audio `metalClick.ogg` (0.07 to 0.2 s, -4 dB) | -4 dB |
| `toaster_pop.wav` | RPG Audio `metalLatch.ogg` (0.03 to 0.24 s, -2 dB) + Impact Sounds `impactTin_medium_002.ogg` (0 to 0.16 s, 6 ms in, -4 dB) | -3 dB |
| `laundry_shut.wav` | Impact Sounds `impactTin_medium_000.ogg` + RPG Audio `metalLatch.ogg` (15 ms in, -10 dB) | +0 dB |
| `laundry_drum.wav` | RPG Audio `metalClick.ogg` (0.084 to 0.15 s: its first clack, at 0.9 speed) | -14 dB |
| `dimmer_click.wav` | RPG Audio `metalClick.ogg` (0.266 to 0.3 s, at 1.3 speed) | -10 dB |
| `hutch_door_shut.wav` | Impact Sounds `impactWood_medium_003.ogg` + RPG Audio `metalClick.ogg` (0.266 to 0.31 s, 30 ms in, -8 dB) | -3 dB |
| `garage_door_thud.wav` | Impact Sounds `impactPlank_medium_001.ogg` (0 to 0.3 s) + Impact Sounds `impactMetal_heavy_001.ogg` (10 ms in, -4 dB) | +2 dB |
| `garage_door_clunk.wav` | Impact Sounds `impactMetal_heavy_002.ogg` + RPG Audio `metalLatch.ogg` (250 ms in, -12 dB) | +0 dB |
| `tape_tick.wav` | RPG Audio `metalClick.ogg` (0.266 to 0.295 s, at 1.45 speed) | -11 dB |
| `tape_zip.wav` | RPG Audio `drawKnife3.ogg` (0.06 to 0.34 s, at 1.25 speed) | -7 dB |
| `tape_chunk.wav` | Impact Sounds `impactGeneric_light_000.ogg` (0 to 0.14 s, at 0.88 speed) + RPG Audio `metalLatch.ogg` (0.035 to 0.14 s, at 0.95 speed, 3 ms in, -1 dB) + Impact Sounds `impactMetal_light_001.ogg` (0 to 0.16 s, at 1.1 speed, 6 ms in, -3 dB) | +0 dB |
| `hose_rewind.wav` | RPG Audio `beltHandle1.ogg` (0 to 0.45 s, at 0.92 speed) + RPG Audio `clothBelt2.ogg` (0 to 0.50 s, at 0.88 speed, 80 ms in, -3 dB) + Impact Sounds `impactSoft_medium_001.ogg` (0 to 0.22 s, 260 ms in, -5 dB) | -4 dB |
| `vice_grip.wav` | Impact Sounds `impactMetal_medium_003.ogg` (0 to 0.20 s, at 0.86 speed) + RPG Audio `metalClick.ogg` (0.084 to 0.15 s, at 0.82 speed, 12 ms in, -3 dB) + Impact Sounds `impactWood_light_003.ogg` (0 to 0.12 s, 4 ms in, -6 dB) | -2 dB |
| `vcr_insert.wav` | Impact Sounds `impactGeneric_light_001.ogg` (0 to 0.10 s, at 0.95 speed) + RPG Audio `beltHandle2.ogg` (0.02 to 0.42 s, at 1.18 speed, 30 ms in, -3 dB) + RPG Audio `drawKnife2.ogg` (0.06 to 0.34 s, at 0.85 speed, 50 ms in, -8 dB) | -4 dB |
| `vcr_eject.wav` | RPG Audio `metalLatch.ogg` (0.035 to 0.12 s, at 1.08 speed, -3 dB) + RPG Audio `beltHandle1.ogg` (0.02 to 0.38 s, at 1.22 speed, 25 ms in, -2 dB) + Impact Sounds `impactGeneric_light_003.ogg` (0 to 0.12 s, 260 ms in, -4 dB) | -3 dB |
| `vcr_latch.wav` | Impact Sounds `impactGeneric_light_000.ogg` (0 to 0.12 s, at 0.84 speed) + RPG Audio `metalLatch.ogg` (0.03 to 0.16 s, at 0.92 speed, 18 ms in, -1 dB) + RPG Audio `metalClick.ogg` (0.266 to 0.31 s, at 1.05 speed, 65 ms in, -5 dB) | -2 dB |
| `paper_rustle.wav` | RPG Audio `bookFlip3.ogg` | -10 dB |
| `mitten_rub.wav` | RPG Audio `cloth4.ogg` (0 to 0.25 s, at 0.9 speed) | -8 dB |
| `lisa_book_shelve.wav` | RPG Audio `bookPlace2.ogg` (from 0.07 s: its knock, without the scrape before it) | -12 dB |
| `lisa_globe_tick.wav` | Impact Sounds `impactGeneric_light_001.ogg` (0 to 0.04 s, at 1.3 speed) | -12 dB |
| `punching_bag_thump.wav` | Impact Sounds `impactPunch_heavy_002.ogg` | -1 dB |
| `punching_bag_thump_take2.wav` | Impact Sounds `impactPunch_heavy_000.ogg` | -1 dB |
| `punching_bag_thump_take3.wav` | Impact Sounds `impactPunch_heavy_003.ogg` | -1 dB |
| `toy_box_creak.wav` | RPG Audio `creak3.ogg` (0.04 to 0.32 s) | -6 dB |
| `toy_box_shut.wav` | Impact Sounds `impactWood_medium_000.ogg` + Impact Sounds `impactGeneric_light_003.ogg` (40 ms in, -10 dB) | -1 dB |
| `toy_chest_creak.wav` | RPG Audio `creak2.ogg` (0 to 0.3 s) | -6 dB |
| `toy_chest_thud.wav` | Impact Sounds `impactWood_heavy_002.ogg` + Impact Sounds `impactWood_light_001.ogg` (40 ms in, -8 dB) + Impact Sounds `impactGeneric_light_002.ogg` (90 ms in, -8 dB) | +0 dB |
| `picture_knock.wav` | Impact Sounds `impactWood_light_000.ogg` + Impact Sounds `impactWood_light_003.ogg` (70 ms in, -7 dB) | -2 dB |
| `drain_lever.wav` | Impact Sounds `impactMetal_medium_001.ogg` + RPG Audio `metalClick.ogg` (0.07 to 0.2 s, -6 dB) | -3 dB |
| `land_glass.ogg` | Impact Sounds `impactGlass_light_000.ogg` | as recorded, -2.7 dB for its peaks |
| `land_glass_take2.ogg` | Impact Sounds `impactGlass_light_001.ogg` | as recorded, -2.7 dB |
| `land_glass_take3.ogg` | Impact Sounds `impactGlass_light_002.ogg` | as recorded, -2.7 dB |
| `land_metal.ogg` | Impact Sounds `impactMetal_light_002.ogg` | as recorded, -3 dB for its peaks |
| `land_metal_take2.ogg` | Impact Sounds `impactMetal_light_001.ogg` | as recorded, -3 dB |
| `land_metal_take3.ogg` | Impact Sounds `impactMetal_light_004.ogg` | as recorded, -3 dB |
| `land_plastic.ogg` | Impact Sounds `impactGeneric_light_000.ogg` | as recorded, -0.2 dB for its peaks |
| `land_plastic_take2.ogg` | Impact Sounds `impactGeneric_light_003.ogg` | as recorded, -0.2 dB |
| `land_plastic_take3.ogg` | Impact Sounds `impactGeneric_light_004.ogg` | as recorded, -0.2 dB |
| `land_soft.ogg` | Impact Sounds `impactSoft_medium_000.ogg` | as recorded, -6 dB (a soft thing lands quietly) |
| `land_soft_take2.ogg` | Impact Sounds `impactSoft_medium_002.ogg` | as recorded, -6 dB |
| `land_soft_take3.ogg` | Impact Sounds `impactSoft_medium_003.ogg` | as recorded, -6 dB |
| `land_wood.ogg` | Impact Sounds `impactWood_medium_000.ogg` | as recorded, -0.7 dB for its peaks |
| `land_wood_take2.ogg` | Impact Sounds `impactWood_medium_001.ogg` | as recorded, -0.7 dB |
| `land_wood_take3.ogg` | Impact Sounds `impactWood_medium_003.ogg` | as recorded, -0.7 dB |

## Other recordings

| File | Made from | Licence |
|---|---|---|
| `break_glass.ogg` | [Glass Break](https://opengameart.org/content/glass-break) by Till Behrend: its first second, mixed down to mono | CC0 |

## The rubber duck

The duck's fifteen squeezes, `duck_squeak.ogg` and `duck_squeak_take2.ogg` to `duck_squeak_take15.ogg` (`duck_squeak*.ogg`), are cut from [ruber duck big 1](https://freesound.org/people/ermfilm/sounds/130014/) by ermfilm on Freesound, licensed [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). [tools/duck_takes.py](../../tools/duck_takes.py) cut them from Freesound's high-quality preview of it (Ogg, 48 kHz mono): each squeeze from 15 ms before it starts to its end, faded out over its last 40 ms, set to a peak of -9 dBFS, and saved as Ogg Vorbis. The recording itself is not in the repo.

## Headset review recordings

These sources are [CC0](https://creativecommons.org/publicdomain/zero/1.0/). The short effects and loops are trimmed from the creators’ public previews, mixed to mono, high-pass filtered and peak matched. The loops use a crossfade at the seam. Exact cuts and levels are in [the preparation script](../../tools/sounds/recordings/prepare.py).

| Game files | Original |
|---|---|
| `lighter_click_1.ogg`, `lighter_click_2.ogg`, `lighter_click_3.ogg` | [Lighter](https://freesound.org/people/Colonnades/sounds/792724/) by Colonnades |
| `dishwasher_run.wav` | [Dishwasher (loop)](https://freesound.org/people/NickTayloe/sounds/790481/) by NickTayloe |
| `fridge_door_open.ogg`, `fridge_door_close.ogg` | [Open fridge + fridge interior + close fridge](https://freesound.org/people/Breviceps/sounds/458402/) by Breviceps |
| `water_boil.wav` | [Water boiling inside electric kettle 2](https://freesound.org/people/FOSSarts/sounds/740167/) by FOSSarts |
| `garage_door_hum.wav` | [MrM_GarageDoorOpen](https://freesound.org/people/mrmccormack/sounds/116604/) by mrmccormack |
| `bottle_pop_1.ogg` | [Beer bottle - Pop and cling](https://freesound.org/people/ldezem/sounds/386169/) by ldezem |
| `break_glass_1.ogg`, `break_glass_2.ogg`, `break_glass_3.ogg` | [Glass Bottle Breaking](https://freesound.org/people/IENBA/sounds/607910/) by the IENBA Animation and Video Games class of 2021 |
| `land_sheet_metal_1.ogg`, `land_sheet_metal_2.ogg`, `land_sheet_metal_3.ogg` | [071616 Metal lid drops](https://freesound.org/people/thaighaudio/sounds/350809/) by thaighaudio: three single impacts cut before the lid rebounds |
| `land_sheet_metal_4.ogg` | [Dropping sheet metal](https://freesound.org/people/SamsterBirdies/sounds/587442/) by SamsterBirdies: the louder of its two drops |
| `picture_knock_1.ogg`, `picture_knock_2.ogg`, `picture_knock_3.ogg`, `land_glass_1.ogg`, `land_glass_2.ogg`, `land_glass_3.ogg`, `record_lid_down.ogg`, `needle_drop.ogg` | [Kenney Impact Sounds](https://kenney.nl/assets/impact-sounds). The lid and stylus use quiet recorded stand-ins. |

## Household recordings

The following [CC0 recordings](https://creativecommons.org/publicdomain/zero/1.0/) keep the mechanical sounds separate from any electronic tones. The [edit list](../../tools/sounds/recordings/house_foley.py) trims the high-quality previews, folds them to mono, removes low rumble and fades the tails. The receiver, wall switches and rotary controls use light peak limiting.

- ThunderQuads recorded [Phone Pickup](https://freesound.org/people/ThunderQuads/sounds/467199/) and [Phone Hangup](https://freesound.org/people/ThunderQuads/sounds/467200/). `phone_lift.ogg` keeps the hook release and `phone_seat.ogg` keeps the receiver landing in the cradle.
- dr19 recorded [light switch flick on off](https://freesound.org/people/dr19/sounds/361371/). The first and last pairs give `wall_on_1.ogg`, `wall_off_1.ogg`, `wall_on_2.ogg` and `wall_off_2.ogg`.
- se2001 recorded [Lamp Switch On and Off](https://freesound.org/people/se2001/sounds/503135/). The two throws give `lamp_click.wav` and `lamp_off.ogg`.

These edits use Freesound's high-quality previews. Each cue is trimmed, mixed to mono and levelled. The microwave completion cue also filters out the low motor rumble underneath its bell. Continuous sounds overlap at the loop seam. The [edit list](../../tools/sounds/recordings/house_foley.py) gives the source times and levels. The game ships the finished cues.

The two pouring loops and six surface impacts below use the listed excerpts at 24 kHz mono. Each joins the last 70 ms to the start with an equal-power crossfade.

| Files | Recording and creator | License |
|---|---|---|
| `sax_note.ogg` | [Alto Sax C4](https://freesound.org/people/totalaj/sounds/584382/) by totalaj: an alto saxophone's C4 at concert pitch, kept at its recorded pitch. Lisa's saxophone plays its blues line from it | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `toaster_ding.wav` | [Toaster oven timer and ding.wav](https://freesound.org/people/sethlind/sounds/265022/) by sethlind | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `microwave_ding.wav` | [microwave.wav](https://freesound.org/people/Eirikr/sounds/185883/) by Eirikr | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `knob_click.wav` | [switch.wav](https://freesound.org/people/samchitto/sounds/693942/) by samchitto. One multimeter detent, 0.202 to 0.290 s. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `knob_chunk.wav` | [Old radio switch.wav](https://freesound.org/people/eneibol/sounds/369964/) by eneibol. One firm turn, 0.872 to 1.086 s. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `alarm_clock_click.wav` | [Alarm clock, hit snooze button.wav](https://freesound.org/people/SpliceSound/sounds/218296/) by SpliceSound. One press, 2.669 to 2.840 s. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `mirror_cabinet_open.wav` | [Magnetic latch cupboard door](https://freesound.org/people/wlabarron/sounds/509112/) by wlabarron. Opening catch, 0.155 to 0.578 s. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `microwave_open.wav`, `microwave_shut.wav` | [Microwave oven](https://freesound.org/people/Breviceps/sounds/457029/) by Breviceps. Release at 29.031 to 29.640 s and closing latch at 31.663 to 32.380 s. Both cut after the beeps, at the recorded pitch. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `microwave_key.wav`, `microwave_hum.wav` | [Microwave oven (Open / Close + Operating sounds)](https://freesound.org/people/Breviceps/sounds/457029/) by Breviceps | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `leaf_blower.wav` | [Leaf Blower.wav](https://freesound.org/people/Kiano.ow/sounds/594138/) by Kiano.ow. Steady motor and air, mono, 300 ms overlap at the wrap and gentle peak limiting. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `hood_fan.wav` | [Operate the extractor hood](https://freesound.org/people/edhutschek/sounds/214354/) by edhutschek | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `blender_run.wav` | [Immersion Blender Mixing Tomato Sauce and Vegetables](https://freesound.org/people/MLVF2020/sounds/809281/) by MLVF2020 | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `stove_burn.wav` | [Gas stovetop.wav](https://freesound.org/people/sethlind/sounds/264990/) by sethlind | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `skateboard_roll.wav` | [skate board rolling](https://freesound.org/people/bruno.auzet/sounds/836284/) by bruno.auzet. Steady roll from 100.8 to 122.7 s with a 100 ms overlap. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `drill_whir.wav` | [Electric drill](https://freesound.org/people/Throndronis/sounds/799512/) by Throndronis | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `fire_crackle.wav` | [Fireplace wood crackling](https://freesound.org/people/Sadiquecat/sounds/707262/) by Sadiquecat | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `water_run.ogg` | [Running Water Into Metal Sink Basin](https://freesound.org/people/JakIsDead/sounds/171377/) by JakIsDead | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `cooler_glug.ogg` | [Glugjug_01.wav](https://freesound.org/people/Department64/sounds/607781/) by Department64. Water cooler bubble from 0.04 to 0.60 s of the HQ preview, mixed to mono, gain adjusted and ends faded. | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `jug_air_1.ogg`, `jug_air_2.ogg`, `jug_air_3.ogg` | [Drumming water jug](https://freesound.org/people/giddster/sounds/414459/) by giddster. Three 390 ms knocks from the HQ preview at 0.386, 17.619 and 18.763 s. Mono, low rumble cut, gain adjusted and ends faded. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `jug_water_1.ogg`, `jug_water_2.ogg`, `jug_water_3.ogg` | [Plastic Bottle - Bonks and Donks](https://freesound.org/people/JelloApocalypse/sounds/802605/) by JelloApocalypse. Three short side taps from the HQ preview at 1.539, 1.849 and 6.370 s. Mono, low rumble cut, gain adjusted and ends faded. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `pour_neck.wav` | [Gallon Bottle Pouring into Sink](https://freesound.org/people/megashroom/sounds/391489/) by megashroom, 5.30–9.24 s | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `pour_wide.wav` | [Water Pouring Out of Bucket](https://freesound.org/people/Breviceps/sounds/508178/) by Breviceps, 7.89–9.80 s | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `water_cloth.wav` | [Water On cloth](https://freesound.org/people/BillyPalmer/sounds/431120/) by BillyPalmer, 0.11–0.94 s | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `water_glass.wav` | [Pouring water fast into a glass](https://freesound.org/people/PlayPauseAndRewind/sounds/120527/) by PlayPauseAndRewind, 0.28–1.51 s | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `water_pan.wav` | [Water Pour Small Pan](https://freesound.org/people/Rudmer_Rotteveel/sounds/699581/) by Rudmer_Rotteveel, 0.14–2.24 s | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `water_soil.wav` | [Watering Plant](https://freesound.org/people/om.satalkar/sounds/739415/) by om.satalkar, 4.15–8.35 s | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `water_stone.wav` | [Water - Pouring on the ground, in a jar](https://freesound.org/people/Vrymaa/sounds/770039/) by Vrymaa, 2.17–6.16 s | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `drip_stone_1.ogg`, `drip_stone_2.ogg`, `drip_stone_3.ogg` | [Water Dripping on Concrete](https://freesound.org/people/Elements-Library/sounds/683772/) by Elements-Library. Three 150 ms drops from the HQ preview at 2.016, 2.976 and 5.197 s. Mono, high-pass filter, gain and fades. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `drip_pool_1.ogg`, `drip_pool_2.ogg`, `drip_pool_3.ogg` | [sfx_water_drops.wav](https://freesound.org/people/bajko/sounds/387904/) by bajko. Three 140 ms drops from the HQ preview at 0.078, 1.999 and 3.442 s. Mono, high-pass filter, gain and fades. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `water_wood.wav` | [Water on Wood_1-2](https://freesound.org/people/lucaslara/sounds/154457/) by lucaslara, 0.65–6.40 s | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `knock_metal_1.ogg`, `knock_metal_2.ogg`, `knock_metal_3.ogg` | [Knuckles Hitting a Metal Box](https://freesound.org/people/bassimat/sounds/863059/) by bassimat | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `knock_cloth_1.ogg`, `knock_cloth_2.ogg`, `knock_cloth_3.ogg` | [Falling on ground 1.wav](https://freesound.org/people/studiobonk/sounds/648514/) by studiobonk | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `door_unlatch.wav`, `door_unlatch_take2.wav`, `door_latch.wav`, `door_slam.wav` | [Wooden door opening and closing](https://freesound.org/people/sethlind/sounds/265006/) by sethlind. Two short handle turns, the door settling in its frame and a firm slam. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `door_latch_take2.wav`, `door_latch_take3.wav`, `door_slam_take2.wav`, `door_rattle.wav` | [Door opening and shutting inside](https://freesound.org/people/SarahAGGross/sounds/736902/) by SarahAGGross. Two wood closures, a slam and a handle jiggle. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `drop_glass_1.ogg`, `drop_glass_2.ogg`, `drop_glass_3.ogg` | [thin_glass](https://freesound.org/people/j1987/sounds/829240/) by j1987. Three individual tumbler drops on a hard counter, trimmed and faded. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `break_ceramic.ogg` | [Ceramic cup shatters on tile floor](https://freesound.org/people/geraldfiebig/sounds/524999/) by geraldfiebig. The first impact and scattering pieces, faded after the last bounce. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `knock_ceramic_1.ogg`, `knock_ceramic_2.ogg`, `knock_ceramic_3.ogg` | [Tapping of nails on ceramic cup](https://freesound.org/people/Penny_1527/sounds/849319/) by Penny_1527 | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `knock_plastic_1.ogg`, `knock_plastic_2.ogg` | [PLASTIC_TAPPING_44100](https://freesound.org/people/stevielematt/sounds/707823/) by stevielematt | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `knock_plastic_3.ogg` | [Plastic Container Tap](https://freesound.org/people/Foxfire-/sounds/844254/) by Foxfire- | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `doorbell_ding.ogg`, `doorbell_dong.ogg` | [Door_chime.wav](https://freesound.org/people/wjauch/sounds/610096/) by wjauch: a real two-bar wall chime from about 1995. One bar each, at its recorded pitch (G5, then E5). Bar 1 rings on under bar 2's strike, so the ding's ring after that is bar 1's own tone picked out of the recording, and the dong has bar 1's tone notched out (`door_chime` in the edit list) | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `fluid_ignite.ogg` | [lighterfluid02.wav](https://freesound.org/people/edwin_p_manchester/sounds/2016/) by edwin_p_manchester | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `fluid_squirt_1.ogg`, `fluid_squirt_2.ogg`, `fluid_squirt_3.ogg`, `fluid_squirt_loop.wav`, `fluid_glug_1.ogg`, `fluid_glug_2.ogg` | [Water Squirt Single Long.mp3](https://freesound.org/people/belanhud/sounds/537919/) by belanhud | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `fluid_empty_1.ogg`, `fluid_empty_2.ogg`, `fluid_empty_3.ogg`, `fluid_empty_4.ogg` | [Squeezy Sniffy Bottle](https://freesound.org/people/jhumbucker/sounds/193819/) by jhumbucker | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |

## Recordings that replaced made sounds

These replaced effects that used to be synthesized (AGENTS.md rule 9). They are edited like the household recordings above, from Freesound's high-quality previews, by the same [edit list](../../tools/sounds/recordings/house_foley.py). Each cut starts on its transient and has the loudness of the sound it replaced. Notes:

- The knocker is a brass knocker on a wooden front door, so the door's body is in the recording.
- Nobody has recorded an inflatable bop bag or a spring-pole reflex ball. The bop bag uses a punched inflatable mattress, a slapped wet plastic sheet and a struck beach ball. The reflex ball uses a punched speed bag.
- The xylophone is an orchestral xylophone's written C5, which sounds C6, as a xylophone's does. The music box note sounds C6, whatever its file name says. Both play at their recorded pitch.

| Files | Recording and creator | License |
|---|---|---|
| `door_knocker_1.ogg`, `door_knocker_2.ogg`, `door_knocker_3.ogg`, `door_knocker_4.ogg` | [180604 Door knocks, brass knocker, foley.flac](https://freesound.org/people/TRP/sounds/570995/) by TRP | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `beanbag_plop_1.ogg`, `beanbag_plop_2.ogg` | [Sitting Down in a BeanBag Chair](https://freesound.org/people/IESP/sounds/340067/) by IESP | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) |
| `bop_hit_1.ogg` | [air_mattress_bump.wav](https://freesound.org/people/j1987/sounds/532130/) by j1987 | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `bop_hit_2.ogg` | [wet_plastic_slap.wav](https://freesound.org/people/j1987/sounds/532140/) by j1987 | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `bop_hit_3.ogg` | [Beach Ball.wav](https://freesound.org/people/190204/sounds/656884/) by 190204 | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `reflex_hit_1.ogg`, `reflex_hit_2.ogg` | [punches on a speed bag 2 edit](https://freesound.org/people/Luisa_Sanchez/sounds/816827/) by Luisa_Sanchez | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `duck_plop_1.ogg` | [Object Drops In Water.wav](https://freesound.org/people/danhelbling/sounds/272392/) by danhelbling | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `duck_plop_2.ogg` | [small plop.wav](https://freesound.org/people/kgatto/sounds/240278/) by kgatto | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `puddle_splash_1.ogg`, `puddle_splash_2.ogg`, `puddle_splash_3.ogg` | [moving around in water- woosh, splash](https://freesound.org/people/morganveilleux/sounds/390006/) by morganveilleux. Three separate hand splashes, trimmed and levelled. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `stove_tick_1.ogg`, `stove_tick_2.ogg`, `stove_tick_3.ogg` | [Gas Cooker Igniting](https://freesound.org/people/iainmccurdy/sounds/697229/) by iainmccurdy | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `stove_ignite_1.ogg`, `stove_ignite_2.ogg` | [Flame of gas stove](https://freesound.org/people/AppleCorey/sounds/689189/) by AppleCorey | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `soap_slip_1.ogg`, `soap_slip_2.ogg`, `soap_slip_3.ogg` | [Squelching Noises](https://freesound.org/people/septalium1/sounds/583831/) by septalium1 | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `slingshot_twang_1.ogg`, `slingshot_twang_2.ogg`, `slingshot_twang_3.ogg` | [Plucking an Elastic Band](https://freesound.org/people/dsebeste/sounds/355041/) by dsebeste | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `revolver_shot_1.ogg`, `revolver_shot_2.ogg`, `revolver_shot_3.ogg` | [Weapon_Revolver_Shots_Stereo.wav](https://freesound.org/people/Nox_Sound/sounds/541818/) by Nox_Sound | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `paper_tear_1.ogg` | [tear off perforated toilet paper sound effect](https://freesound.org/people/Garuda1982/sounds/561500/) by Garuda1982 | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `paper_tear_2.ogg` | [Toilet Paper Ripping - Sound Pack](https://freesound.org/people/haratman/sounds/404497/) by haratman | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `toilet_flush.ogg` | [sfx: toilet flush and refill](https://freesound.org/people/chromakei/sounds/400394/) by chromakei | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `toilet_refill.ogg` | [Toilet Tank Fill.wav](https://freesound.org/people/Fuzzy_Pause/sounds/348807/) by Fuzzy_Pause | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `drain_gurgle.ogg` | [Emptying the Bath Gurgle](https://freesound.org/people/swiftoid/sounds/184304/) by swiftoid | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `sump_inflow.ogg` | [water running drain loop](https://freesound.org/people/soundofsong/sounds/841983/) by soundofsong. Mono edit from 13.25 to 27.90 s with a 350 ms crossfade. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `sump_motor.wav` | [Dripping Water and Sump Pump.wav](https://freesound.org/people/Ted_Erski/sounds/534287/) by Ted_Erski. Mono, 24 kHz, 4.62 to 6.28 seconds. Filtered and levelled with the switch click softened. A 150 ms crossfade returns to the running pump at 0.48 s. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `sump_tail.ogg` | [Water Going Down the Drain and Drips.wav](https://freesound.org/people/ProductionNow/sounds/223050/) by ProductionNow. First 2.31 seconds, mixed to mono, filtered, levelled and faded. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `washer_run.ogg` | [Maytag Dependable Care washing machine (pitman) Agitation (Lid Open)](https://freesound.org/people/sniffinfersounds/sounds/845412/) by sniffinfersounds | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `dryer_run.ogg` | [dryer_running.wav](https://freesound.org/people/joedeshon/sounds/117423/) by joedeshon | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `crown_cap_1.ogg` | [Beer Bottle Opening](https://freesound.org/people/mixtus/sounds/329806/) by mixtus. Trimmed to 1.290–1.840 s, shortened the pause between the puff and the pop, and cut before the cap landed. Mono, short fade and peak limiting. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `crown_cap_2.ogg` | [Opening Beer Bottle with Opener](https://freesound.org/people/Kate_is_yellow/sounds/708205/) by Kate_is_yellow. Cut the snap at 1.279–1.640 s, omitting the later metal clinks. Mono, short fade and peak limiting. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `bottle_fizz.ogg` | [fizzing](https://freesound.org/people/odilonmarcenaro/sounds/238564/) by odilonmarcenaro | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `hand_sizzle_1.ogg` | [FryPanSizlzLongRelease.aif](https://freesound.org/people/Mirors_/sounds/81205/) by Mirors_ | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) |
| `hand_sizzle_2.ogg` | [Sizzle / Acid Burn](https://freesound.org/people/bottles/sounds/382313/) by bottles | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `fireball_boom_1.ogg` | [gas_fire_catch.wav](https://freesound.org/people/themfish/sounds/45809/) by themfish | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `fireball_boom_2.ogg` | [Fire-Bottle_AUDIO.mp3](https://freesound.org/people/RedVulpus/sounds/457209/) by RedVulpus | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `fireball_surge_1.ogg`, `fireball_surge_2.ogg` | [Gas catching](https://freesound.org/people/themfish/sounds/45809/) by themfish, [fire bottle](https://freesound.org/people/RedVulpus/sounds/457209/) by RedVulpus, [gas stove](https://freesound.org/people/sethlind/sounds/264990/) by sethlind and [wood fire](https://freesound.org/people/Sadiquecat/sounds/707262/) by Sadiquecat. [Offline edits](../../tools/sounds/recordings/house_foley.py) layer the pitched gas and bottle takes with a filtered rush and fading crackles, then limit the peaks. | themfish and both mixes [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), other sources [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `spray_mist_1.ogg` | [Windowcleaner Spray 02](https://freesound.org/people/Rudmer_Rotteveel/sounds/536410/) by Rudmer_Rotteveel | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `spray_mist_2.ogg`, `spray_mist_3.ogg` | [Spray Bottle Variations](https://freesound.org/people/el_boss/sounds/669919/) by el_boss | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `pacifier_squeak.ogg` | [Green Toy Pig, Squeaking, A.wav](https://freesound.org/people/InspectorJ/sounds/439520/) by InspectorJ (www.jshaw.co.uk) of Freesound.org | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `xylophone_c5.ogg` | [Xylophone - C5 (Xylo_Medium_C5_ff_01_far.wav)](https://freesound.org/people/sgossner/sounds/374700/) by sgossner | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `note_music_box.ogg` | [C2.aif](https://freesound.org/people/UbikPhonik/sounds/177951/) by UbikPhonik | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |

The same [edit script](../../tools/sounds/recordings/house_foley.py) mixes the following credited CC0 recordings. It keeps their recorded pitches.

| Files | Recorded layers |
|---|---|
| `toilet_clack.wav` | stevielematt's plastic tap followed by a quieter ceramic tap by Penny_1527 |

## The house's small mechanisms

These are cuts of ten Freesound recordings, made from Freesound's high-quality previews. The [edit list](../../tools/sounds/recordings/house_foley.py) names each source by its ID, with the in and out points, filters, peak and fades. Every cut is mono, freed of low rumble and faded at its end. The pitch is as recorded, except the chandelier's.

| Files | Recording and creator | Our edits | Licence |
|---|---|---|---|
| `piano_lid_shut.ogg`, `piano_lid_shut_soft.ogg` | [Baldwin Upright Piano Lid Open Close](https://freesound.org/people/C_Sander/sounds/528280/) by C_Sander | The lid dropped, cut from 5.05 to 7.45 s, and let down by hand, cut from 13.90 to 16.2 s. After each clap, the strings are the same recording without its highs, raised by 8 and 4 dB. A limiter holds the hard clap down by 3 dB. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `lisa_book_slide.wav` | [Drag_Book_Wood_3N.wav](https://freesound.org/people/SholeColtis/sounds/683413/) by SholeColtis | A loop of 2.9 s. The book's one slide rubs evenly from 0.33 to 0.70 s. The loop is 36 pieces of that, 0.06 to 0.13 s each, in mixed order and evened out, and the slide's three small catches, once each. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `curtain_ring_slide_1.wav`, `curtain_ring_slide_2.wav`, `curtain_ring_slide_3.wav`, `curtain_ring_slide_4.wav`, `curtain_ring_slide_5.wav`, `curtain_ring_slide_6.wav`, `curtain_ring_slide_7.wav`, `curtain_ring_slide_8.wav`, `curtain_ring_slide_9.wav`, `curtain_ring_clink_1.wav`, `curtain_ring_clink_2.wav`, `curtain_ring_clink_3.wav`, `curtain_ring_clink_4.wav`, `curtain_ring_scrape.wav` | [moving curtains in bathroom 2](https://freesound.org/people/FOSSarts/sounds/740460/) by FOSSarts | Thirteen ticks out of its one slow drag, 0.04 to 0.08 s each, and a loop of 1 s made of the soft scrape between them, evened out. One microphone of the pair, high-pass at 300 Hz. Saved as plain WAV: that is lossless, and so short a sound is no bigger that way. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `chandelier_knock_1.ogg`, `chandelier_knock_2.ogg`, `chandelier_knock_3.ogg`, `chandelier_knock_4.ogg` | [Metal surface hit](https://freesound.org/people/draftcraft/sounds/434331/) by draftcraft, over [Brass Lamp Hitting Mallet.wav](https://freesound.org/people/sweet_niche/sounds/617601/) by sweet_niche | Four blows with a wooden handle on an old metal lamp, cut at 14.8, 13.0, 11.4 and 2.1 s. Under each, 6 dB softer, a mallet on a brass lamp, cut at 0.1, 1.7, 10.4 and 3.1 s. High-pass at 180 and 250 Hz, and the brass has a low-pass at 2200 Hz. All three semitones lower. | Both [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `chandelier_sway_1.ogg`, `chandelier_sway_2.ogg`, `chandelier_sway_3.ogg` | [lamp-noises.aif](https://freesound.org/people/toefur/sounds/280249/) by toefur | Three short rattles of a lamp, cut at 41.7, 47.7 and 12.0 s. High-pass at 180 Hz. Three semitones lower. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `hutch_glass_shut_1.ogg`, `hutch_glass_shut_2.ogg`, `hutch_glass_shut_3.ogg` | [door wood cabinet with inlaid glass open close clicks3.flac](https://freesound.org/people/kyles/sounds/452214/) by kyles | Three closings, cut at 6.7, 14.5 and 11.8 s. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `mirror_cabinet_shut.ogg` | [MedicineCabinet_OpenClose.aif](https://freesound.org/people/kbnevel/sounds/119843/) by kbnevel | The second action, cut from 3.63 to 4.25 s. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `spin_click_1.ogg`, `spin_click_2.ogg`, `spin_click_3.ogg`, `spin_click_4.ogg`, `spin_click_5.ogg` | [ratchet.wav](https://freesound.org/people/gnuchoi/sounds/417637/) by gnuchoi | Five single ticks. High-pass at 250 Hz. Limited. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `mantel_clock_tick_1.ogg`, `mantel_clock_tick_2.ogg` | [Antique Clock Ticking then Strikes Once](https://freesound.org/people/iainmccurdy/sounds/646411/) by iainmccurdy | One tick at 4.57 s and one tock at 3.77 s, 0.08 s each. One microphone of the pair, high-pass at 180 Hz. | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |

## Weather and the neighbourhood

These are edits of real recordings from Freesound. The [editing script](../../tools/sounds/recordings/weather.py) lists the cuts, filters and gain. We used the high-quality Ogg previews at the original pitch. We trimmed the recordings, filtered rumble, adjusted levels and limited peaks. Long recordings have an equal-power crossfade at the join. Short sounds have faded ends. Sounds tied to a spot are mixed to mono so the game can place them.

The [leaf edits](../../tools/sounds/recordings/leaves.py) use six different moments in two recordings. Each is trimmed to one movement, mixed to mono, filtered and faded at both ends.

| File | Freesound recording | Creator | Licence |
|---|---|---|---|
| `rain_open.ogg` | [rain medium on group with leaves soft splatty campground lowcut.flac](https://freesound.org/people/kyles/sounds/451153/) | kyles | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `rain_storm.ogg` | [Ambience, Rain, Heavy, B.wav](https://freesound.org/people/InspectorJ/sounds/321172/) | [InspectorJ](https://www.jshaw.co.uk/) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `rain_leaves.ogg` | [Rain close up on leaves](https://freesound.org/people/gyzhor/sounds/874301/) | gyzhor | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `rain_wood.ogg` | [(2023-07-26 05.41) Pölzau, 18th century farmer house in Styra - Rain partly falling on the wooden roof (Olympus LS-14)](https://freesound.org/people/Yulathh/sounds/767876/) | Yulathh | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `rain_glass.ogg` | [Rain_Hitting_Window_3](https://freesound.org/people/SignatureSoundsOrg/sounds/869845/) | SignatureSoundsOrg | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `rain_nylon.ogg` | [Rain_Hitting_Umbrella](https://freesound.org/people/SignatureSoundsOrg/sounds/871123/) | SignatureSoundsOrg | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `nylon_tap_1.wav` | [Rain_Hitting_Umbrella](https://freesound.org/people/SignatureSoundsOrg/sounds/871123/) | SignatureSoundsOrg | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `nylon_tap_2.wav` | [Rain_Hitting_Umbrella](https://freesound.org/people/SignatureSoundsOrg/sounds/871123/) | SignatureSoundsOrg | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `nylon_tap_3.wav` | [Rain_Hitting_Umbrella](https://freesound.org/people/SignatureSoundsOrg/sounds/871123/) | SignatureSoundsOrg | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `nylon_tap_4.wav` | [Rain_Hitting_Umbrella](https://freesound.org/people/SignatureSoundsOrg/sounds/871123/) | SignatureSoundsOrg | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `nylon_tap_5.wav` | [Rain_Hitting_Umbrella](https://freesound.org/people/SignatureSoundsOrg/sounds/871123/) | SignatureSoundsOrg | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `nylon_tap_6.wav` | [Rain_Hitting_Umbrella](https://freesound.org/people/SignatureSoundsOrg/sounds/871123/) | SignatureSoundsOrg | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `nylon_tap_7.wav` | [Rain_Hitting_Umbrella](https://freesound.org/people/SignatureSoundsOrg/sounds/871123/) | SignatureSoundsOrg | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `nylon_tap_8.wav` | [Rain_Hitting_Umbrella](https://freesound.org/people/SignatureSoundsOrg/sounds/871123/) | SignatureSoundsOrg | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `rain_gutter.ogg` | [Rain Gutter Close](https://freesound.org/people/DaniloSFX/sounds/672718/) | DaniloSFX | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `leaf_rustle_1.ogg` | [Rustling of dry leaves](https://freesound.org/people/SpinOpel/sounds/771130/) | SpinOpel | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `leaf_rustle_2.ogg` | [crush dry leaves sound effect](https://freesound.org/people/Garuda1982/sounds/528853/) | Garuda1982 | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `leaf_rustle_3.ogg` | [Rustling of dry leaves](https://freesound.org/people/SpinOpel/sounds/771130/) | SpinOpel | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `leaf_rustle_4.ogg` | [crush dry leaves sound effect](https://freesound.org/people/Garuda1982/sounds/528853/) | Garuda1982 | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `leaf_rustle_5.ogg` | [Rustling of dry leaves](https://freesound.org/people/SpinOpel/sounds/771130/) | SpinOpel | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `leaf_rustle_6.ogg` | [crush dry leaves sound effect](https://freesound.org/people/Garuda1982/sounds/528853/) | Garuda1982 | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `wind_leaves.ogg` | [wind trees 130910_11.wav](https://freesound.org/people/klankbeeld/sounds/207244/) | [klankbeeld](https://freesound.org/people/klankbeeld/) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `wind_winter.ogg` | [swirling winter wind gusty grains sand.flac](https://freesound.org/people/kyles/sounds/454213/) | kyles | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `suburb_day.ogg` | [AMB_Ext_Residential_Day_Stereo_003.wav](https://freesound.org/people/conleec/sounds/149934/) | conleec | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `crickets.ogg` | [Crickets At Night - Clean sound](https://freesound.org/people/Defelozedd94/sounds/522298/) | Defelozedd94 | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `rain_drip_1.ogg` | [Water Dripping on Wood (off mic)](https://freesound.org/people/Elements-Library/sounds/683783/) | Elements-Library | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `rain_drip_2.ogg` | [Water Dripping on Wood (off mic)](https://freesound.org/people/Elements-Library/sounds/683783/) | Elements-Library | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `rain_drip_3.ogg` | [Water Dripping on Wood (off mic)](https://freesound.org/people/Elements-Library/sounds/683783/) | Elements-Library | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `umbrella_open.ogg` | [umbrella open 1](https://freesound.org/people/funkysandwich/sounds/870210/) | funkysandwich | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `umbrella_close.ogg` | [Umbrella Closing Using a Button](https://freesound.org/people/OpenWindow_2023_Group_14/sounds/708341/) | Liora Caplan, OpenWindow_2023_Group_14 | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `thunder_near_1.ogg` | [Thunder, Very Close, No Rain, C.wav](https://freesound.org/people/InspectorJ/sounds/321654/) | [InspectorJ](https://www.jshaw.co.uk/) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `thunder_near_2.ogg` | [peal of thunder close](https://freesound.org/people/bastipictures/sounds/243778/) | bastipictures | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `thunder_far_1.ogg` | [Distant Thunder Clap_Gentle.wav](https://freesound.org/people/mikala_oidua/sounds/347562/) | mikala_oidua | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `thunder_far_2.ogg` | [Distant Thunder 4](https://freesound.org/people/Fission9/sounds/581125/) | Fission9 | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `birds_1.ogg` | [cardinal.wav](https://freesound.org/people/misternormmedia/sounds/572420/) | misternormmedia | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `birds_2.ogg` | [Northern Cardinal Closeup](https://freesound.org/people/itinerantmonk108/sounds/737543/) | itinerantmonk108 | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `birds_3.ogg` | [Colorado Bend State Park close cardinal and vireo at 0629 stereo](https://freesound.org/people/southbysowhat/sounds/862816/) | southbysowhat | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |

## Salamander Grand Piano (ScoreMux)

The playable living-room piano's 30 `piano_*.ogg` notes come from the [Salamander Grand Piano V3](https://archive.org/details/SalamanderGrandPianoV3) by Alexander Holm, a Yamaha C5 grand recorded note by note. The [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) licence text is in [salamander-license.txt](salamander-license.txt).

How it got here:

1. Alexander Holm recorded it, and released it with 16 strengths of each note, as 24-bit FLAC files.
2. kinwie mapped it as an SFZ instrument: [sfzinstruments/SalamanderGrandPiano](https://github.com/sfzinstruments/SalamanderGrandPiano), commit `3382bf9496bba2486f5ab0de55a264d1dfc38404`.
3. ScoreMux converted that to a SoundFont (`SalamanderGrand.sf2`): 16-bit, 48 kHz stereo. It kept 4 of the 16 strengths, looped each note's tail under a fitted fading envelope, and left out the release sounds.
4. [tools/salamander_notes.py](../../tools/salamander_notes.py) cut our notes from that SoundFont. The SoundFont is not in the repo. For each note, the script:
   - takes the medium-loud strength (the third of the four: velocity 73 to 100);
   - plays it as a SoundFont player would, its looped tail and fading envelope included, so a note can last longer than its recording;
   - mixes it to mono;
   - cuts the silence before the hammer strikes;
   - tunes it to its key. A few recordings were out: C8 was nearly a semitone sharp, A7 about a third of one, and A0 and C1 about a quarter of one flat. The script measures each note's pitch and plays it that much higher or lower, as a tape would;
   - fades the end out gently. A note lasts 3.5 s up to A2, 3 s up to A4, 2.5 s up to D#6 and 2 s above;
   - evens out the loudness: a few recordings were struck harder than their neighbours (up to about 6 dB), so each note is set onto a smooth curve across the keyboard;
   - sets them all, by one amount, so middle C is about as loud as the landing sounds (the loudest note peak stays under -1 dBFS);
   - saves it as Ogg Vorbis, mono, 48 kHz.

## Concrete impacts

The concrete takes are by newagesoup under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). Both are mono excerpts with trimmed tails and adjusted gain. `knock_concrete_1.ogg` uses [knuckles on concrete](https://freesound.org/people/newagesoup/sounds/369123/). `knock_concrete_2.ogg` uses [a fist on concrete](https://freesound.org/people/newagesoup/sounds/369080/).

## Electronic tones, made from scratch

Every other sound here is a recording (AGENTS.md rule 9). These few are made by [tools/make_sounds.py](../../tools/make_sounds.py) or a room's script in [tools/sounds/](../../tools/sounds/README.md), because the real things are electronic tones or noise. They are ours, under the repo's MIT licence. `tools/test_tools.py` keeps this list closed.

| Files | What the real thing is |
|---|---|
| `dial_tone.wav` | The phone's dial tone: two exact tones, 350 and 440 Hz |
| `key_*.wav` | The phone's touch-tone keys: two exact tones per key |
| `tv_static.wav` | Television snow and radio tuning static |
| `alarm_clock_buzz.wav` | The clock radio's electronic alarm beep |
| `laundry_done.wav` | The washer's and dryer's electric buzzer |
