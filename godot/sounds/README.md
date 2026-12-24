# Sounds

Every sound effect in the app, and where it came from. Code asks for a sound by name
(`Sounds.play("toaster_pop", where)`, [lib/sounds.gd](../lib/sounds.gd)) and gets `<name>.ogg`, or else `<name>.wav`.
New sound families use `<name>_1`, `<name>_2`, and so on. The older `_take2` families still play. `Sounds.play` avoids repeating the previous take whenever a family has a choice.

Kenney's [RPG Audio and Impact Sounds](CREDITS.md) supply many of the physical recordings. The household controls use recordings of rotary switches, catches and appliance doors. The piano uses [Salamander Grand Piano V3](https://archive.org/details/SalamanderGrandPianoV3) recordings via ScoreMux under CC BY 3.0.
See the [credits](CREDITS.md) for sources and edits, the [listening audit](../../docs/sound-audit.md) for each file and [sound gaps](../../docs/sound-gaps.md) for stand-ins. The only sounds made from scratch are the electronic signals listed below.

## Pool

The cue uses `pool_cue_1` and `pool_cue_2`. The first hard hit on a rack plays `pool_break`. Other contacts use `pool_ball_1`, `pool_ball_2` and `pool_ball_3`. A cushion plays `pool_rail`. The quiet `pool_roll` follows the moving balls across the felt. A ball falling in plays `pool_pocket` at that pocket and `pool_return` under the bed. These are [Freesound recordings](CREDITS.md#pool-at-moes).

## The Kwik-E-Mart

The doors of the store and the power plant share one pair of recordings. The bell belongs to the store. The coolers, vending machines and frozen drink machine hum only while you are inside and the store has power ([town/grocer/hum.gd](../town/grocer/hum.gd)). The drink valve clicks with `knob_click`. See the [credits](CREDITS.md#the-kwik-e-mart).

| Sound | What it is | Playback | Recorded by |
|---|---|---|---|
| `shop_door_open_1`, `shop_door_open_2` | Automatic sliding doors opening | Once | [klangfabrik](https://freesound.org/people/klangfabrik/sounds/195905/), CC0 1.0 |
| `shop_door_close_1`, `shop_door_close_2` | The same doors closing, with the thump as they meet | Once | [klangfabrik](https://freesound.org/people/klangfabrik/sounds/195905/), CC0 1.0 |
| `shop_bell_1`, `shop_bell_2`, `shop_bell_3` | The bell over a shop door | Once as the store doors open | [775noise](https://freesound.org/people/775noise/sounds/494565/), CC0 1.0 |
| `till_key_1`, `till_key_2`, `till_key_3`, `till_key_4`, `till_key_5` | A key going down on an antique cash register | Once per key | [sound_and_fury](https://freesound.org/people/sound_and_fury/sounds/878692/), CC0 1.0 |
| `till_open_1`, `till_open_2`, `till_open_3` | An antique till drawer springing out, with its bell | Once on CASH | [kyles](https://freesound.org/people/kyles/sounds/452572/), CC0 1.0 |
| `till_shut_1`, `till_shut_2` | The same drawer pushed home | Once | [kyles](https://freesound.org/people/kyles/sounds/452572/), CC0 1.0 |
| `slush_motor` | A frozen drink machine running in a gas station | 27.5 s loop | [motherisopod](https://freesound.org/people/motherisopod/sounds/859821/), CC0 1.0 |
| `slush_pour` | A soda fountain pouring | 3.9 s loop, slowed for ice | [MAGS1330](https://freesound.org/people/MAGS1330/sounds/832250/), CC0 1.0 |
| `cooler_hum` | A grocery store fridge | 29.8 s loop | [tlalexander](https://freesound.org/people/tlalexander/sounds/609830/), CC0 1.0 |
| `vending_hum` | A vending machine | 18 s loop | [doom.blu](https://freesound.org/people/doom.blu/sounds/636034/), CC0 1.0 |

## The town and the teddy bear

See the [credits](CREDITS.md#the-town-and-the-teddy-bear).

| Sound | What it is | Playback | Recorded by |
|---|---|---|---|
| `monument_palm_1`, `monument_palm_2`, `monument_palm_3` | A hand laid on a wall | Once as a hand touches a tablet of the monument | [lreeve](https://freesound.org/people/lreeve/sounds/862895/), CC0 1.0 |
| `bear_squeeze_1`, `bear_squeeze_2`, `bear_squeeze_3` | The filling of a stuffed bear, moved | Once per squeeze | [lemigoga](https://freesound.org/people/lemigoga/sounds/427719/), CC0 1.0 |
| `bear_release_1`, `bear_release_2` | The same filling, softer | Once as the bear springs back | [lemigoga](https://freesound.org/people/lemigoga/sounds/427719/), CC0 1.0 |
| `school_bell` | An old electric school bell, one ring with its hum | Once, soon after you come into the school | [Dave Welsh](https://freesound.org/people/Dave%20Welsh/sounds/523317/), CC0 1.0 |
| `vending_key_1`, `vending_key_2`, `vending_key_3` | A key going down on a vending machine | Once per key | [vhschool2019](https://freesound.org/people/vhschool2019/sounds/716931/), CC0 1.0 |
| `vending_works` | The motor in a vending machine | Once, 2.6 s | [ecodios](https://freesound.org/people/ecodios/sounds/120005/), CC BY 3.0 |
| `tester_relay` | A relay switching | Once per lamp of the love tester, a little higher with each row | [bassmosphere](https://freesound.org/people/bassmosphere/sounds/384698/), CC0 1.0 |
| `tester_bell` | The bell of a pinball machine, one stroke | Once or three times with the love tester's verdict | [relwin](https://freesound.org/people/relwin/sounds/171071/), CC0 1.0 |

## The car and the board

The board plays its sounds, `town/vehicle/engine_voice.gd` plays the engine, and `town/vehicle/family_car.gd` most of the others. `drive_gravel`, the turn signal, the parking brake, the window cranks and `car_key_in` still wait for their code. Only some of them have been listened to. The third column says how each one is meant to play. See the [credits](CREDITS.md#the-car-and-the-board) and the [listening audit](../../docs/sound-audit.md#the-car-and-the-board).

Sounds that start with `drive_` belong to the moving car. Sounds that start with `car_` also fit a parked one.

| Sound | What it is | Playback | Recorded by |
|---|---|---|---|
| `drive_start` | A 1980 Chevrolet Impala starting. The starter turns, the engine catches and settles | Once | [YannSauvin](https://freesound.org/people/YannSauvin/sounds/779211/), CC0 1.0 |
| `drive_idle` | The same engine at idle, 735 turns a minute | 7.8 s loop | [YannSauvin](https://freesound.org/people/YannSauvin/sounds/779211/), CC0 1.0 |
| `drive_exhaust_690`, `drive_exhaust_738`, `drive_exhaust_830`, `drive_exhaust_910`, `drive_exhaust_1000`, `drive_exhaust_1110`, `drive_exhaust_1245`, `drive_exhaust_1355`, `drive_exhaust_1480`, `drive_exhaust_1610`, `drive_exhaust_1780`, `drive_exhaust_1995`, `drive_exhaust_2140`, `drive_exhaust_2350` | The tailpipe of the 1980 Impala, a foot that hardly touches the gas. The number is the turns a minute | 3 to 4 s loops | [YannSauvin](https://freesound.org/people/YannSauvin/sounds/779211/), CC0 1.0 |
| `drive_exhaust_gas_910`, `drive_exhaust_gas_1000`, `drive_exhaust_gas_1110`, `drive_exhaust_gas_1245`, `drive_exhaust_gas_1355`, `drive_exhaust_gas_1480`, `drive_exhaust_gas_1610`, `drive_exhaust_gas_1780`, `drive_exhaust_gas_1960`, `drive_exhaust_gas_2140`, `drive_exhaust_gas_2340` | The same tailpipe with the throttle open | 3 to 4 s loops | [YannSauvin](https://freesound.org/people/YannSauvin/sounds/779211/), CC0 1.0 |
| `drive_motor_690`, `drive_motor_738`, `drive_motor_830`, `drive_motor_910`, `drive_motor_1000`, `drive_motor_1110`, `drive_motor_1245`, `drive_motor_1355`, `drive_motor_1480`, `drive_motor_1610`, `drive_motor_1780`, `drive_motor_1995`, `drive_motor_2140`, `drive_motor_2350` | The engine itself at the same speeds: fan, belts, valves | 3 to 4 s loops | [YannSauvin](https://freesound.org/people/YannSauvin/sounds/779211/), CC0 1.0 |
| `drive_exhaust_rise_1`, `drive_exhaust_rise_2`, `drive_exhaust_rise_3`, `drive_motor_rise_1`, `drive_motor_rise_2`, `drive_motor_rise_3` | The throttle torn open at idle, at the pipe and at the engine | Once | [YannSauvin](https://freesound.org/people/YannSauvin/sounds/779211/), CC0 1.0 |
| `drive_exhaust_fall_1`, `drive_exhaust_fall_2`, `drive_exhaust_fall_3`, `drive_motor_fall_1`, `drive_motor_fall_2`, `drive_motor_fall_3` | The foot off the gas: the engine falls back to idle | Once | [YannSauvin](https://freesound.org/people/YannSauvin/sounds/779211/), CC0 1.0 |
| `drive_stop` | The same engine switched off | Once | [YannSauvin](https://freesound.org/people/YannSauvin/sounds/779211/), CC0 1.0 |
| `drive_road` | Tyres on a road, heard inside a car | 5.7 s loop | [buddhafish](https://freesound.org/people/buddhafish/sounds/327712/), CC0 1.0 |
| `drive_gravel` | A car rolling over gravel, heard outside | 4.3 s loop | [kyles](https://freesound.org/people/kyles/sounds/637162/), CC0 1.0 |
| `drive_bump_1` | Wheels over a low edge, heard inside an old small car | Once, over the road loop | [jhumbucker](https://freesound.org/people/jhumbucker/sounds/193781/), CC0 1.0 |
| `drive_bump_2` | Wheels over a kerb, heard inside an old small car | Once, over the road loop | [jhumbucker](https://freesound.org/people/jhumbucker/sounds/193781/), CC0 1.0 |
| `drive_skid` | Locked tyres screeching until the car stands | Once | [YleArkisto](https://freesound.org/people/YleArkisto/sounds/244782/), CC BY 4.0 |
| `car_wiper_wet_out`, `car_wiper_wet_back` | A windscreen wiper rubbing over wet glass, and a soft thump as it turns. In rain, and after the washer has sprayed. Two strokes of the dry pair's blades without their treble | Once per sweep | [kev_durr](https://freesound.org/people/kev_durr/sounds/349188/), CC0 1.0 |
| `car_wiper_dry_out`, `car_wiper_dry_back` | The same on dry glass, where the rubber squeaks: the washer's bottle is empty and it does not rain | Once per sweep | [kev_durr](https://freesound.org/people/kev_durr/sounds/349188/), CC0 1.0 |
| `car_indicator_on`, `car_indicator_off` | The two clicks of a turn signal relay | Once per click | [j_soundeffects](https://freesound.org/people/j_soundeffects/sounds/635999/), CC BY 4.0 |
| `car_key_in` | A key sliding into the ignition | Once | [j_soundeffects](https://freesound.org/people/j_soundeffects/sounds/635992/), CC BY 4.0 |
| `car_key_turn` | The key turning | Once | [j_soundeffects](https://freesound.org/people/j_soundeffects/sounds/635993/), CC BY 4.0 |
| `car_parking_brake_on`, `car_parking_brake_off` | A parking brake pressed over its ratchet, and springing back | Once | [j_soundeffects](https://freesound.org/people/j_soundeffects/sounds/636001/), CC BY 4.0 |
| `car_gear_1`, `car_gear_2`, `car_gear_3` | A gear lever at the steering column moving one place | Once per place | E-Audio, [up](https://freesound.org/people/E-Audio/sounds/118243/) and [down](https://freesound.org/people/E-Audio/sounds/118242/), CC0 1.0 |
| `car_window_crank_1`, `car_window_crank_2`, `car_window_crank_3`, `car_window_crank_4` | A window rubbing as it is cranked down | One after another while the crank turns | [j_soundeffects](https://freesound.org/people/j_soundeffects/sounds/635978/), CC BY 4.0 |
| `car_horn_sedan_start`, `car_horn_sedan_hold`, `car_horn_sedan_end` | The pink sedan's horn pressed, held and let go | Once, 1.3 s loop, once. The game joins the first two, so both are imported uncompressed | [krissyeliot](https://freesound.org/people/krissyeliot/sounds/125520/), CC0 1.0 |
| `car_horn_wagon_start`, `car_horn_wagon_hold`, `car_horn_wagon_end` | The station wagon's horn, a pickup's, pressed, held and let go | Once, 1.1 s loop, once. Imported like the sedan's | [kyles](https://freesound.org/people/kyles/sounds/450820/), CC0 1.0 |
| `car_door_open` | An old station wagon's door unlatching | Once | [kyles](https://freesound.org/people/kyles/sounds/450765/), CC0 1.0 |
| `car_door_shut_1`, `car_door_shut_2`, `car_door_shut_3` | The same door shut softly, normally and hard | Once, chosen by speed | [kyles](https://freesound.org/people/kyles/sounds/450765/), CC0 1.0 |
| `car_hood_open`, `car_hood_shut` | An old Ford Mustang's hood unlatching and falling shut | Once | [mincedbeats](https://freesound.org/people/mincedbeats/sounds/630546/), CC0 1.0 |
| `car_trunk_open`, `car_trunk_shut` | A trunk lid unlatching and falling shut | Once | [Tokyoshowdown](https://freesound.org/people/Tokyoshowdown/sounds/264892/), CC0 1.0 |
| `skateboard_push_1`, `skateboard_push_2`, `skateboard_push_3`, `skateboard_push_4` | A push of a rolling board: the shoe scrapes back, and the weight comes onto the board again | Once per push | [visionear](https://freesound.org/people/visionear/sounds/540777/) and [bspiller5](https://freesound.org/people/bspiller5/sounds/478165/), CC0 1.0 |
| `skateboard_roll_street` | Skateboard wheels on a street | 4.3 s loop | [bspiller5](https://freesound.org/people/bspiller5/sounds/478165/), CC0 1.0 |
| `skateboard_roll_wood` | Skateboard wheels on planks, for the wooden floors in town: the music shop and the office | 5.2 s loop | [Bruno_Garcez](https://freesound.org/people/Bruno_Garcez/sounds/243762/), CC0 1.0 |
| `skateboard_roll_carpet` | Small wheels on carpet, for a board on carpet and rugs. A stand-in: a suitcase pulled over a carpet | 5 s loop | [schaft](https://freesound.org/people/schaft/sounds/275173/), CC0 1.0 |
| `skateboard_grass_1`, `skateboard_grass_2`, `skateboard_grass_3` | A board rolling into a lawn and stopping, slow to fast. Stand-ins: hands in grass over a rolling lawn mower | Once, chosen by how long it still rolls | [werrie.f_](https://freesound.org/people/werrie.f_/sounds/594510/), CC0 1.0, and [alexarje](https://freesound.org/people/alexarje/sounds/863147/), CC BY 4.0 |
| `skateboard_joint_1`, `skateboard_joint_2`, `skateboard_joint_3`, `skateboard_joint_4` | One pair of wheels clicking over a joint in the pavement | Once per pair of wheels | [Rh1nobot](https://freesound.org/people/Rh1nobot/sounds/737439/), CC BY 4.0 |
| `skateboard_land_1`, `skateboard_land_2`, `skateboard_land_3` | A board landing on concrete, soft to hard | Once, chosen by speed | [bspiller5](https://freesound.org/people/bspiller5/sounds/478164/), CC0 1.0, with the weight of [21100495](https://freesound.org/people/21100495/sounds/655372/), CC0 1.0 |
| `skateboard_tail` | The tail of a board knocking on concrete | Once | [21100495](https://freesound.org/people/21100495/sounds/655372/), CC0 1.0, with the click of [bspiller5](https://freesound.org/people/bspiller5/sounds/478164/), CC0 1.0 |
| `skateboard_slap_1`, `skateboard_slap_3`, `skateboard_slap_4` | The tail of a board, held in a hand, slapped on the ground: a light tap, a slap, a hard slap | Once, chosen by speed | [21100495](https://freesound.org/people/21100495/sounds/655372/), CC0 1.0, with the click of [bspiller5](https://freesound.org/people/bspiller5/sounds/478164/), CC0 1.0 |
| `skateboard_slap_2` | The same, a tap | Once, chosen by speed | [bspiller5](https://freesound.org/people/bspiller5/sounds/478164/), CC0 1.0, with the weight of [21100495](https://freesound.org/people/21100495/sounds/655372/), CC0 1.0 |
| `skateboard_slap_b_1`, `skateboard_slap_b_2`, `skateboard_slap_b_3`, `skateboard_slap_b_4` | Another recording of each of the four strengths | Once, chosen by speed, in turn with the first row | [21100495](https://freesound.org/people/21100495/sounds/655372/), CC0 1.0, with the click of [bspiller5](https://freesound.org/people/bspiller5/sounds/478164/), CC0 1.0 |
| `skateboard_scrape_1`, `skateboard_scrape_2`, `skateboard_scrape_3` | The tail dragging over concrete | One after another while braking | [21100495](https://freesound.org/people/21100495/sounds/655372/), CC0 1.0 |
| `skateboard_lift` | A board rattling as a hand picks it up | Once | [visionear](https://freesound.org/people/visionear/sounds/540777/), CC0 1.0 |

## Weather and the neighbourhood

The six [dry leaf cuts](../../tools/sounds/recordings/leaves.py) play as `leaf_rustle`. Three have a broad swish and three have a sharper crackle.

The [weather credits](CREDITS.md#weather-and-the-neighbourhood) link to the original Freesound recordings and licences. Each loop below is one continuous recording. The time shown is the length after the join. The [edit script](../../tools/sounds/recordings/weather.py) only needs the sources to remake the edits.

| Sound | What it is | Playback | Recorded by |
|---|---|---|---|
| `rain_open` | Steady outdoor rain at a campground | 95 s loop | kyles, CC0 1.0 |
| `rain_storm` | Heavy rain in a Florida storm | 79 s loop | InspectorJ, CC BY 4.0 |
| `rain_leaves` | Close drops on leaves | 75 s loop | gyzhor, CC0 1.0 |
| `rain_wood` | Rain striking a wooden farmhouse roof | 83 s loop | Yulathh, CC BY 4.0 |
| `rain_glass` | Rain hitting a window | 78 s loop | SignatureSoundsOrg, CC0 1.0 |
| `rain_nylon` | Rain recorded under an open umbrella | 88 s loop | SignatureSoundsOrg, CC0 1.0 |
| `nylon_tap_1` | A drop on the canopy, cut outside the loop | Once | SignatureSoundsOrg, CC0 1.0 |
| `nylon_tap_2` | A drop on the canopy, cut outside the loop | Once | SignatureSoundsOrg, CC0 1.0 |
| `nylon_tap_3` | A drop on the canopy, cut outside the loop | Once | SignatureSoundsOrg, CC0 1.0 |
| `nylon_tap_4` | A drop on the canopy, cut outside the loop | Once | SignatureSoundsOrg, CC0 1.0 |
| `nylon_tap_5` | A drop on the canopy, cut outside the loop | Once | SignatureSoundsOrg, CC0 1.0 |
| `nylon_tap_6` | A drop on the canopy, cut outside the loop | Once | SignatureSoundsOrg, CC0 1.0 |
| `nylon_tap_7` | A drop on the canopy, cut outside the loop | Once | SignatureSoundsOrg, CC0 1.0 |
| `nylon_tap_8` | A drop on the canopy, cut outside the loop | Once | SignatureSoundsOrg, CC0 1.0 |
| `rain_gutter` | Rain hitting a metal gutter | 37 s loop | DaniloSFX, CC0 1.0 |
| `leaf_rustle_1` | Dry leaves swishing in a park | Once | [SpinOpel](https://freesound.org/people/SpinOpel/sounds/771130/), CC0 1.0 |
| `leaf_burn` | Leaves crackling at the pile or inside the can | 13.93 s loop | [River_flowers](https://freesound.org/people/River_flowers/sounds/720878/), CC0 1.0 |
| `snow_start` | Snow blower cord and engine catch | Once | [DCElliott](https://freesound.org/people/DCElliott/sounds/381453/), CC BY 3.0 |
| `snow_engine` | Running snow blower, slowing under load | 10.4 s loop | [DCElliott](https://freesound.org/people/DCElliott/sounds/381453/), CC BY 3.0 |
| `snow_glass` | Packed snow striking glass | Once per hit or short burst | [Olichite](https://freesound.org/people/Olichite/sounds/238895/), CC0 |
| `snow_wall` | Packed snow striking a solid surface | Once per hit or short burst | [juskiddink](https://freesound.org/people/juskiddink/sounds/65926/), CC BY 4.0 |
| `snow_pack` | Squeezing a handful into a ball | Once | [bajko](https://freesound.org/people/bajko/sounds/378049/), CC0 |
| `snow_scoop` | Brushing, digging and dropping snow | Once per stroke or landing | [bajko](https://freesound.org/people/bajko/sounds/378049/), CC0 |
| `snow_shed` | Snow falling off a tree | Once per shake | [Barbamiz](https://freesound.org/people/Barbamiz/sounds/116136/), CC0 |
| `leaf_rustle_2` | Dry leaves crackling as they crush | Once | [Garuda1982](https://freesound.org/people/Garuda1982/sounds/528853/), CC0 1.0 |
| `leaf_rustle_3` | Dry leaves swishing in a park | Once | [SpinOpel](https://freesound.org/people/SpinOpel/sounds/771130/), CC0 1.0 |
| `leaf_rustle_4` | Dry leaves crackling as they crush | Once | [Garuda1982](https://freesound.org/people/Garuda1982/sounds/528853/), CC0 1.0 |
| `leaf_rustle_5` | Dry leaves swishing in a park | Once | [SpinOpel](https://freesound.org/people/SpinOpel/sounds/771130/), CC0 1.0 |
| `leaf_rustle_6` | Dry leaves crackling as they crush | Once | [Garuda1982](https://freesound.org/people/Garuda1982/sounds/528853/), CC0 1.0 |
| `wind_leaves` | Gusts through poplar leaves | 55 s loop | klankbeeld, CC BY 4.0 |
| `wind_winter` | Gusts of winter wind | 87 s loop | kyles, CC0 1.0 |
| `suburb_day` | Birds and distant traffic on a residential street | 92 s loop | conleec, CC0 1.0 |
| `crickets` | Summer crickets in a garden at night | 85 s loop | Defelozedd94, CC0 1.0 |
| `rain_drip_1` | Single drop on wood | Once | Elements-Library, CC0 1.0 |
| `rain_drip_2` | Single drop on wood | Once | Elements-Library, CC0 1.0 |
| `rain_drip_3` | Single drop on wood | Once | Elements-Library, CC0 1.0 |
| `umbrella_open` | Umbrella opening | Once | funkysandwich, CC0 1.0 |
| `umbrella_close` | Umbrella snapping shut at the press of a button | Once | Liora Caplan, OpenWindow_2023_Group_14, CC BY 4.0 |
| `thunder_near_1` | Close crack of thunder | Once | InspectorJ, CC BY 4.0 |
| `thunder_near_2` | Close peal of thunder | Once | bastipictures, CC0 1.0 |
| `thunder_far_1` | Distant rolling thunder | Once | mikala_oidua, CC0 1.0 |
| `thunder_far_2` | Distant thunderclap and rumble | Once | Fission9, CC0 1.0 |
| `birds_1` | Male cardinal calling | Once | misternormmedia, CC0 1.0 |
| `birds_2` | Northern cardinal song | Once | itinerantmonk108, CC0 1.0 |
| `birds_3` | Cardinal and vireo calls | Once | southbysowhat, CC0 1.0 |

## Recordings

| Sound | What it is | From |
|---|---|---|
| `organ_diapason`, `organ_chorus`, `organ_bass`, `organ_bombarde`, `organ_blower` | Great, pedals and wind motor | VCSL Pipe Organ, Simon Dalzell of Ivy Audio and Versilian Studios, CC0 |
| `organ_wood`, `organ_flute`, `organ_plenum` | Swell, three registrations | VCSL Renaissance Organ, Versilian Studios, CC0 |
| `organ_stops` | Drawknobs and pistons | InspectorJ, Church Organ Stops, Multi, A, CC BY 4.0 |
| `door_latch`, `door_latch_take2`, `door_latch_take3` | Wood settling in the frame, louder with speed | sethlind and SarahAGGross, CC0 |
| `door_unlatch`, `door_unlatch_take2` | The handle turns on the side you take | sethlind, CC0 |
| `door_slam`, `door_slam_take2` | A hard slam and the frame's short resonance | sethlind and SarahAGGross, CC0 |
| `door_rattle` | Trying the locked handle | SarahAGGross, CC0 |
| `door_knock`, `door_knock_take2`, `door_knock_take3` | Knuckles rapping on a wooden door panel ([lib/interact/door.gd](../lib/interact/door.gd)) | Kenney, Impact Sounds |
| `knob_chunk` | Firm switch stops, including the TV channel selector and door thumb-turn, and the grip of the love tester | Recorded radio switch, Freesound, CC0 |
| `knob_click` | Small rotary steps, buttons, hutch doors, washer cap and toaster dial | Recorded multimeter dial, Freesound, CC0 |
| `phone_lift`, `phone_seat` | The receiver releases the hook and settles back into the cradle | ThunderQuads on Freesound, CC0 |
| `wall_on_1`, `wall_on_2`, `wall_off_1`, `wall_off_2` | Each wall toggle alternates two takes in each direction | dr19 on Freesound, CC0 |
| `lamp_click`, `lamp_off` | The lamp mechanism switching on and off. Each garage opener button also uses the short on click at its face. | se2001 on Freesound, CC0 |
| `spin_click_1`, `spin_click_2`, `spin_click_3`, `spin_click_4`, `spin_click_5` | A ratchet's tick as something that spins passes each of its teeth ([lib/interact/spin.gd](../lib/interact/spin.gd)) | gnuchoi, CC0 ([CREDITS.md](CREDITS.md)) |
| `slide_knock`, `slide_knock_take2`, `slide_shut`, `slide_shut_take2` | A drawer or a sliding door knocking softly at the end of its run, and bumping home with a little catch ([lib/interact/slide.gd](../lib/interact/slide.gd)) | Kenney, Impact Sounds and RPG Audio |
| `land_glass`, `land_metal`, `land_plastic`, `land_soft`, `land_wood`, and each one's `_take2` and `_take3` (`land_glass_take2`, `land_glass_take3`, `land_metal_take2`, `land_metal_take3`, `land_plastic_take2`, `land_plastic_take3`, `land_soft_take2`, `land_soft_take3`, `land_wood_take2`, `land_wood_take3`) | Something of that material landing ([lib/matter.gd](../lib/matter.gd)) | Kenney, Impact Sounds |
| `drop_glass_1`, `drop_glass_2`, `drop_glass_3` | Glassware landing hard enough to clatter but staying intact | j1987, CC0 |
| `break_ceramic` | China smashing on tile | geraldfiebig, CC0 |
| `break_glass` | Legacy glass break. The numbered takes play in the house. | [Glass Break](https://opengameart.org/content/glass-break) by Till Behrend, CC0 |
| `toy_chest_creak`, `toy_chest_thud` | Bart's toy chest: its lid's hinge creaking, and the lid landing with the toys rattling ([sheet](../../rooms/barts-room/sheet.md)) | Kenney, RPG Audio and Impact Sounds |
| `laundry_shut`, `laundry_drum` | The basement: the washer lid or dryer door shutting, a drum's soft tick ([sheet](../../rooms/basement/sheet.md)) | Kenney, Impact Sounds and RPG Audio |
| `mirror_cabinet_open` | Cabinet catch and furnace door release | Recorded magnetic cupboard catch, Freesound, CC0 |
| `mirror_cabinet_shut` | Bathroom cabinet closing | kbnevel, CC0 ([CREDITS.md](CREDITS.md)) |
| `curtain_ring_slide_1`, `curtain_ring_slide_2`, `curtain_ring_slide_3`, `curtain_ring_slide_4`, `curtain_ring_slide_5`, `curtain_ring_slide_6`, `curtain_ring_slide_7`, `curtain_ring_slide_8`, `curtain_ring_slide_9` | One ring of a shower curtain or stage curtain sliding a little way along its rail ([behaviours/shower_curtain.gd](../behaviours/shower_curtain.gd)) | FOSSarts, CC0 ([CREDITS.md](CREDITS.md)) |
| `curtain_ring_clink_1`, `curtain_ring_clink_2`, `curtain_ring_clink_3`, `curtain_ring_clink_4` | Two of those rings meeting | FOSSarts, CC0 ([CREDITS.md](CREDITS.md)) |
| `curtain_ring_scrape` | The soft scrape under those ticks, as long as rings slide. A loop | FOSSarts, CC0 ([CREDITS.md](CREDITS.md)) |
| `dimmer_click`, `hutch_door_shut` | The dining room: the dimmer, the hutch's lower doors shutting ([sheet](../../rooms/dining-room/sheet.md)) | Kenney, RPG Audio and Impact Sounds |
| `chandelier_knock_1`, `chandelier_knock_2`, `chandelier_knock_3`, `chandelier_knock_4` | The dining room's brass chandelier struck | draftcraft over sweet_niche, CC0 ([CREDITS.md](CREDITS.md)) |
| `chandelier_sway_1`, `chandelier_sway_2`, `chandelier_sway_3` | The same lamp rattling as it swings | toefur, CC0 ([CREDITS.md](CREDITS.md)) |
| `hutch_glass_shut_1`, `hutch_glass_shut_2`, `hutch_glass_shut_3` | The hutch's glass doors shutting | kyles, CC0 ([CREDITS.md](CREDITS.md)) |
| `garage_door_clunk`, `garage_door_thud`, `tape_chunk`, `tape_tick`, `tape_zip`, `hose_rewind`, `vice_grip` | The garage door stopping at the top and landing on the floor; the tape measure ticking out, zipping back, and chunking home; the garden hose winding back onto its bracket and the bench vice clamping a workpiece ([sheet](../../rooms/garage/sheet.md)) | Kenney, RPG Audio and Impact Sounds |
| `vcr_insert`, `vcr_eject`, `vcr_latch` | The TV room's slot-loading VCR drawing a VHS cassette in, seating it on the reel spindles, and ejecting it ([behaviours/vcr.gd](../behaviours/vcr.gd)) | Kenney, RPG Audio and Impact Sounds |
| `paper_rustle`, `toilet_clack` | The half bath: the paper roll pulled, a toilet seat or lid clacking down ([sheet](../../rooms/half-bath/sheet.md)) | Kenney paper and Freesound plastic and ceramic recordings, CC0 |
| `lisa_book_shelve`, `lisa_globe_tick` | A book pushed home, the globe ticking round ([sheet](../../rooms/lisas-room/sheet.md)) | Kenney, RPG Audio and Impact Sounds |
| `lisa_book_slide` | A book sliding along its shelf, as a loop | SholeColtis, CC0 ([CREDITS.md](CREDITS.md)) |
| `mitten_rub` | A mitten pulled on, or hung back on its peg ([behaviours/mittens.gd](../behaviours/mittens.gd)) | Kenney, RPG Audio |
| `mantel_clock_tick_1`, `mantel_clock_tick_2` | The mantel clock's tick and tock, played in turn ([sheet](../../rooms/living-room/sheet.md)). The front hall's tall clock plays them lower | iainmccurdy, CC BY 4.0 ([CREDITS.md](CREDITS.md)) |
| `piano_lid_shut`, `piano_lid_shut_soft` | The piano's lid falling shut, or let down by a hand, and its strings ringing after it | C_Sander, CC0 ([CREDITS.md](CREDITS.md)) |
| `piano_a0`, `piano_c1`, `piano_ds1`, `piano_fs1`, `piano_a1`, `piano_c2`, `piano_ds2`, `piano_fs2`, `piano_a2`, `piano_c3`, `piano_ds3`, `piano_fs3`, `piano_a3`, `piano_c4`, `piano_ds4`, `piano_fs4`, `piano_a4`, `piano_c5`, `piano_ds5`, `piano_fs5`, `piano_a5`, `piano_c6`, `piano_ds6`, `piano_fs6`, `piano_a6`, `piano_c7`, `piano_ds7`, `piano_fs7`, `piano_a7`, `piano_c8` | The living-room piano's 30 recorded notes across A0–C8. | [Salamander Grand Piano V3](https://archive.org/details/SalamanderGrandPianoV3) by Alexander Holm, CC BY 3.0, through ScoreMux's SoundFont ([CREDITS.md](CREDITS.md)) |
| `drain_lever` | The big bathroom: the bath's drain lever ([sheet](../../rooms/parents-bathroom/sheet.md)) | Kenney, RPG Audio and Impact Sounds |
| `alarm_clock_click` | The snooze bar pressing down | Recorded digital clock button, Freesound, CC0 |
| `punching_bag_thump`, `punching_bag_thump_take2`, `punching_bag_thump_take3`, `toy_box_creak`, `toy_box_shut` | The rumpus room: the punching bag hit, the toy box lid ([sheet](../../rooms/rumpus-room/sheet.md)) | Kenney, RPG Audio and Impact Sounds |
| `picture_knock` | The upstairs hall: a picture frame knocked against the wall ([sheet](../../rooms/upstairs-hall/sheet.md)) | Kenney, Impact Sounds |
| `lighter_click_1`, `lighter_click_2`, `lighter_click_3` | Three recorded ignition takes | Freesound, CC0 |
| `toaster_down`, `toaster_pop`, `toaster_ding` | Lever latch, spring release and the recorded timer bell at the toaster | Kenney mechanisms and sethlind's CC0 toaster recording |
| `toaster_pop`, `laundry_shut`, `garage_door_clunk` | Metal latch release, light catch and firm close at the front and rear of both cars | Kenney, RPG Audio and Impact Sounds, CC0 |
| `microwave_open`, `microwave_shut` | The latch releasing by hand or eject bar, then closing, even during an outage | Recorded microwave door, Freesound, CC0 |
| `microwave_ding`, `microwave_key`, `microwave_hum` | Completion signal, keypad beep and running motor | Freesound, CC0 |
| `knock_concrete_1`, `knock_concrete_2` | Knuckle and fist against concrete | newagesoup, CC0 |
| `knock_metal_1`, `knock_metal_2`, `knock_metal_3` | Knuckles on a metal enclosure | bassimat, CC0 |
| `doorbell_ding`, `doorbell_dong` | The front hall's door chime: each of its two tubes, struck, ringing on ([sheet](../../rooms/front-hall/sheet.md)) | wjauch's CC0 recording of a real two-bar wall chime, one bar each |
| `knock_cloth_1`, `knock_cloth_2`, `knock_cloth_3` | A pillow striking couch upholstery | studiobonk, CC BY 4.0 |
| `knock_ceramic_1`, `knock_ceramic_2`, `knock_ceramic_3` | Taps on a ceramic cup | Penny_1527, CC0 |
| `knock_plastic_1`, `knock_plastic_2`, `knock_plastic_3` | Taps on plastic containers | stevielematt and Foxfire-, CC0 |
| `leaf_blower` | Seven seconds of the handheld blower running, looped at the motor. The trigger controls speed. | Kiano.ow, CC0 |
| `blender_run`, `stove_burn`, `hood_fan`, `skateboard_roll`, `water_run` | Blender motor, gas flame, kitchen extractor, rolling wheels and running water | Freesound, CC0 |
| `pour_neck`, `pour_wide` | At the vessel mouth, a bottle glug or an open pour | Freesound, CC0 |
| `water_cloth`, `water_soil`, `water_stone`, `water_wood` | At the landing point, fabric and carpet, earth and lawn, tile and stone, wood | Freesound, CC0 |
| `drip_stone_1`, `drip_stone_2`, `drip_stone_3` | Individual drops on concrete, stone and tile. Wood uses `rain_drip`. | Elements-Library on Freesound, CC0 |
| `drip_pool_1`, `drip_pool_2`, `drip_pool_3` | Individual drops landing in standing water. | bajko on Freesound, CC0 |
| `water_glass`, `water_pan` | Filling a cup or metal pot. A steel sink uses `water_run`. | Freesound, CC0 |
| `cooler_glug` | Air enters the neck of the shelter cooler as the water runs out. | [Department64](https://freesound.org/people/Department64/sounds/607781/), CC BY 4.0 |
| `jug_air_1`, `jug_air_2`, `jug_air_3` | Resonant knocks above the waterline of the cooler jug | [giddster](https://freesound.org/people/giddster/sounds/414459/), CC0 |
| `jug_water_1`, `jug_water_2`, `jug_water_3` | Short plastic taps below the waterline, pitched down with the weight of the water | [JelloApocalypse](https://freesound.org/people/JelloApocalypse/sounds/802605/), CC0 |
| `dishwasher_run`, `water_boil`, `garage_door_hum`, `drill_whir`, `fire_crackle` | Appliance, tool and hearth loops | Freesound, CC0 |
| `fridge_door_open`, `fridge_door_close` | The opening seal and closing latch | Freesound, CC0 |
| `picture_knock_1`, `picture_knock_2`, `picture_knock_3`, `land_glass_1`, `land_glass_2`, `land_glass_3` | Quiet frame taps and light glass clinks | Kenney Impact Sounds, CC0 |
| `record_lid_down`, `needle_drop` | Lid closing and stylus landing | Kenney Impact Sounds, CC0 stand-ins |
| `bottle_pop_1`, `break_glass_1`, `break_glass_2`, `break_glass_3` | Recorded pop for the soda can and the cartoon bottle gag, plus three glass breaks | Freesound, CC0 |
| `land_sheet_metal_1`, `land_sheet_metal_2`, `land_sheet_metal_3`, `land_sheet_metal_4` | The grill or its lid landing. On PC a hard saucepan drop uses just the first hit from each of three lid drops as `pan_clang` ([lib/matter.gd](../lib/matter.gd)). | thaighaudio and SamsterBirdies on Freesound, CC0 |
| `fluid_squirt_1`, `fluid_squirt_2`, `fluid_squirt_3`, `fluid_squirt_loop`, `fluid_glug_1`, `fluid_glug_2` | Squeezing a filled lighter-fluid bottle (short bursts and continuous stream) and the wet suck-back glug when releasing a still-filled bottle ([behaviours/lighter_fluid.gd](../behaviours/lighter_fluid.gd)) | belanhud on Freesound, CC0 |
| `fluid_empty_1`, `fluid_empty_2`, `fluid_empty_3`, `fluid_empty_4` | Squeezing an empty plastic lighter-fluid bottle: four hollow air-puff and plastic rebound takes ([behaviours/lighter_fluid.gd](../behaviours/lighter_fluid.gd)) | jhumbucker on Freesound, CC0 |
| `fluid_ignite` | Volatile lighter-fluid flash transient layered into coal, hearth and mid-air flame ignition ([behaviours/barbecue.gd](../behaviours/barbecue.gd), [behaviours/fireplace.gd](../behaviours/fireplace.gd)) | edwin_p_manchester on Freesound, CC BY 4.0 |
| `door_knocker_1`, `door_knocker_2`, `door_knocker_3`, `door_knocker_4` | The front door's brass knocker striking its plate, with the wooden door behind it ([lib/interact/door_knocker.gd](../lib/interact/door_knocker.gd)) | TRP on Freesound, CC0 |
| `beanbag_plop_1`, `beanbag_plop_2` | Sitting down in a bean bag ([behaviours/beanbag.gd](../behaviours/beanbag.gd)) | IESP on Freesound, CC BY 3.0 |
| `bop_hit_1`, `bop_hit_2`, `bop_hit_3`, `reflex_hit_1`, `reflex_hit_2` | The rumpus room's bop bag punched (an inflatable mattress, wet plastic and a beach ball struck) and the reflex ball punched (a speed bag) ([behaviours/bop_bag.gd](../behaviours/bop_bag.gd)) | j1987, 190204 and Luisa_Sanchez on Freesound, CC0 and CC BY 4.0 |
| `duck_plop_1`, `duck_plop_2`, `drain_gurgle` | The rubber duck dropped into the bath and the bath draining | danhelbling, kgatto and swiftoid on Freesound, CC0 and CC BY 4.0 |
| `sump_inflow` | Water rising under the basement grate and spilling through its slots on PC | soundofsong on Freesound, CC0 |
| `sump_motor` | Float switch and running basement pump on PC | Ted_Erski on Freesound, CC0 |
| `sump_tail` | Last water and drips in the pipe when the pump empties the well on PC | ProductionNow on Freesound, CC0 |
| `puddle_splash_1`, `puddle_splash_2`, `puddle_splash_3` | PC hands and props entering water, spills and the first surge of a pour. Wheels that hit a puddle, in play and in the opening. Movement across the surface fades in a continuous wash from `water_stone`. | morganveilleux on Freesound, CC0 |
| `stove_tick_1`, `stove_tick_2`, `stove_tick_3`, `stove_ignite_1`, `stove_ignite_2`, `hand_sizzle_1`, `hand_sizzle_2` | A gas stove's spark, its burner catching, and a sizzle on a hot pan | iainmccurdy, AppleCorey, Mirors_ and bottles on Freesound, CC0 and CC BY |
| `fireball_boom_1`, `fireball_boom_2` | Gas and alcohol vapour catching with a whoomph, behind `fluid_ignite` ([behaviours/barbecue.gd](../behaviours/barbecue.gd)) | themfish and RedVulpus on Freesound, CC BY 4.0 and CC0 |
| `fireball_surge_1`, `fireball_surge_2` | Large barbecue fireball only. Gas catches behind `fluid_ignite`, rolls into a low rush and trails off in crackles as the smoke lifts. | themfish, RedVulpus, sethlind and Sadiquecat on Freesound, CC BY 4.0 and CC0 |
| `scorchbug_roar`, `scorchbug_tail` | The basement [Globex prop](../behaviours/scorchbug.gd) has a recorded burst that settles into a sustained rush. The brief cutoff plays on release. | YannSauvin on Freesound, CC0 |
| `soap_slip_1`, `soap_slip_2`, `soap_slip_3`, `spray_mist_1`, `spray_mist_2`, `spray_mist_3` | A wet soap bar squelching out of the hand, a soaked towel patted firmly on PC, and a spray bottle's trigger spritz. The PC windshield jets use the same spritz. | septalium1, Rudmer_Rotteveel and el_boss on Freesound, CC0 |
| `slingshot_twang_1`, `slingshot_twang_2`, `slingshot_twang_3`, `revolver_shot_1`, `revolver_shot_2`, `revolver_shot_3` | An elastic band released; a revolver fired | dsebeste and Nox_Sound on Freesound, CC0 |
| `toilet_flush`, `toilet_refill`, `paper_tear_1`, `paper_tear_2` | The toilet flushing and its tank refilling, a sheet torn off the roll | chromakei, Fuzzy_Pause, Garuda1982 and haratman on Freesound, CC0 and CC BY 4.0 |
| `washer_run`, `dryer_run` | The washer agitating and the dryer tumbling, one six-second run each ([sheet](../../rooms/basement/sheet.md)) | sniffinfersounds and joedeshon on Freesound, CC BY 4.0 |
| `crown_cap_1`, `crown_cap_2` | Opening a glass beer bottle. The two recordings alternate, with only the air in the take. | mixtus and Kate_is_yellow on Freesound, CC0 |
| `bottle_fizz` | Soda foaming after it is opened | odilonmarcenaro on Freesound, CC BY 4.0 |
| `pacifier_squeak`, `xylophone_c5`, `note_music_box` | Two soft beats at the mouth only when no [pacifier clips](../../rooms/maggies-room/clips.json) are installed. The xylophone sounds C6 at its lowest. The mobile plays a music box. | InspectorJ, sgossner and UbikPhonik on Freesound, CC0 and CC BY 4.0 |
| `duck_squeak`, `duck_squeak_take2`, `duck_squeak_take3`, `duck_squeak_take4`, `duck_squeak_take5`, `duck_squeak_take6`, `duck_squeak_take7`, `duck_squeak_take8`, `duck_squeak_take9`, `duck_squeak_take10`, `duck_squeak_take11`, `duck_squeak_take12`, `duck_squeak_take13`, `duck_squeak_take14`, `duck_squeak_take15` | The rubber duck squeezed, cut by [duck_takes.py](../../tools/duck_takes.py) | ermfilm on Freesound, CC BY 4.0 |
| `sax_note` | Lisa's saxophone: one alto sax C4, which her blues line plays higher and lower ([behaviours/saxophone.gd](../behaviours/saxophone.gd)) | totalaj on Freesound, CC0 |

## Still made from scratch

Only tones that are electronic in origin are made (AGENTS.md rule 9), and `tools/test_tools.py` keeps the list closed.

| Sound | What it is | Made by | Why it's made |
|---|---|---|---|
| `dial_tone` | The phone's dial tone. It loops | make_sounds.py | The real thing is two exact tones (350 + 440 Hz) |
| `key_0` … `key_9`, `key_star`, `key_hash` | The phone's touch-tone keys | make_sounds.py | The real thing is two exact tones per key |
| `tv_static` | TV and car radio tuning static | make_sounds.py | TV static is noise, so made noise is right |
| `alarm_clock_buzz` | The clock radio's alarm beeping ([sheet](../../rooms/parents-bedroom/sheet.md)) | [parents-bedroom.py](../../tools/sounds/parents-bedroom.py) | A clock radio's alarm really is an electronic beep |
| `laundry_done` | The washer's or dryer's buzzer ([sheet](../../rooms/basement/sheet.md)) | [basement.py](../../tools/sounds/basement.py) | An electric buzzer really is a plain tone |

## Replacing one with a recording

A real recording usually sounds better than a made one. To swap one in:

1. Use Freesound or another source that releases the recording under **CC0** or **CC BY**. For your own recording, choose one of those licenses. Commit the edited cue so the game works from a checkout without downloading packs.
2. Trim one-shots to the action and mix them to mono. For a loop, keep a long, uninterrupted take and overlap its ends. A sound cut from Kenney's packs goes in the recipes in
   [tools/kenney_sounds.py](../../tools/kenney_sounds.py), which also sets its loudness to match the others. Anything else:
   save it as `<name>.ogg` here, under 100 KB if you can; it is used in place of the `.wav`.
3. Add the cut to the recording recipes. Only the listed electronic signals can be written by the [tone generator](../../tools/make_sounds.py).
4. Move its row above, and say where it came from in [CREDITS.md](CREDITS.md). For CC BY, add the same line to the
   repo's [CREDITS.md](../../CREDITS.md).

Some code loads a `.wav` by its full path rather than through `Sounds`, so these must stay `.wav` files (or the code must
change): `knob_click` (record player, TV), `knob_chunk` (TV), `tv_static` (TV), `dial_tone`
and the `key_` tones (phone). The shared loop player accepts WAV and Ogg.

To add a new sound, add the file and a row. A name with no file is silent, so code can ask for a sound before anyone has made it.
