# Where the recorded sounds came from

Most of the house's clicks, knocks, thuds and creaks are cut from three free sound packs by [Kenney](https://kenney.nl). RPG Audio and Impact Sounds are recordings. Interface Sounds is a pack of sounds for menus and buttons: we use only its switch clicks, which are very short and clean and may be made rather than recorded, so they are listed as "could be better" in [docs/sound-gaps.md](../../docs/sound-gaps.md). (Its `click_` sounds are plainly made blips, so none is used.)

| Pack | Page |
|---|---|
| RPG Audio | https://kenney.nl/assets/rpg-audio |
| Impact Sounds | https://kenney.nl/assets/impact-sounds |
| Interface Sounds | https://kenney.nl/assets/interface-sounds |

All three are [CC0](https://creativecommons.org/publicdomain/zero/1.0/): anyone may use them for anything, and credit isn't required. We credit Kenney anyway. The packs' own licence notes are in [kenney-license.txt](kenney-license.txt). Only the sounds below are in the repo, already edited, not the packs.

## How they were edited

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
| `door_creak.wav` | RPG Audio `creak1.ogg` (0.14 to 0.62 s, at 0.9 speed) | -7 dB |
| `door_creak_take2.wav` | RPG Audio `creak2.ogg` (0.3 to 0.8 s, at 0.85 speed) | -7 dB |
| `door_creak_take3.wav` | RPG Audio `creak1.ogg` (0.32 to 0.64 s, at 0.8 speed) | -7 dB |
| `door_latch.wav` | RPG Audio `doorClose_4.ogg` (0.08 to 0.56 s) | -3 dB |
| `door_latch_take2.wav` | RPG Audio `doorClose_2.ogg` (0 to 0.48 s) | -3 dB |
| `door_latch_take3.wav` | RPG Audio `doorClose_1.ogg` (0.11 to 0.48 s) | -3 dB |
| `door_unlatch.wav` | RPG Audio `doorOpen_1.ogg` (0.06 to 0.34 s) | -8 dB |
| `door_unlatch_take2.wav` | RPG Audio `doorOpen_2.ogg` (0.12 to 0.38 s) | -8 dB |
| `door_slam.wav` | RPG Audio `doorClose_3.ogg` (0 to 0.62 s) + Impact Sounds `impactWood_heavy_001.ogg` (8 ms in, -2 dB) + RPG Audio `metalLatch.ogg` (0.03 to 0.14 s, 45 ms in, -8 dB) | +1 dB |
| `door_slam_take2.wav` | RPG Audio `doorClose_1.ogg` (0.11 to 0.50 s, at 0.88 speed) + Impact Sounds `impactWood_heavy_003.ogg` (6 ms in, -2 dB) + RPG Audio `metalLatch.ogg` (0.03 to 0.14 s, 40 ms in, -8 dB) | +1 dB |
| `door_rattle.wav` | RPG Audio `metalClick.ogg` (0.07 to 0.38 s, at 0.85 speed) | -4 dB |
| `door_knock.wav` | Impact Sounds `impactWood_medium_001.ogg` (0 to 0.18 s) + Impact Sounds `impactPlank_medium_000.ogg` (0 to 0.22 s, at 1.08 speed, 5 ms in, -6 dB) | -2 dB |
| `door_knock_take2.wav` | Impact Sounds `impactWood_medium_002.ogg` (0 to 0.18 s) + Impact Sounds `impactPlank_medium_002.ogg` (0 to 0.22 s, at 1.04 speed, 5 ms in, -6 dB) | -2 dB |
| `door_knock_take3.wav` | Impact Sounds `impactWood_medium_004.ogg` (0 to 0.18 s) + Impact Sounds `impactPlank_medium_003.ogg` (0 to 0.22 s, at 1.12 speed, 4 ms in, -6 dB) | -2 dB |
| `knob_chunk.wav` | Interface Sounds `switch_003.ogg` (0 to 0.1 s) | -4 dB |
| `knob_click.wav` | Interface Sounds `switch_002.ogg` (0 to 0.09 s) | -6 dB |
| `lamp_click.wav` | Interface Sounds `switch_002.ogg` (0 to 0.22 s) | -6 dB |
| `spin_click.wav` | RPG Audio `metalClick.ogg` (0.266 to 0.31 s: its second, bright clack) | -8 dB |
| `slide_knock.wav` | Impact Sounds `impactWood_light_002.ogg` (0 to 0.15 s) | -4 dB |
| `slide_knock_take2.wav` | Impact Sounds `impactWood_light_004.ogg` (0 to 0.15 s) | -4 dB |
| `slide_shut.wav` | Impact Sounds `impactWood_medium_002.ogg` + RPG Audio `metalLatch.ogg` (0.038 to 0.08 s, 20 ms in, -8 dB) | -2 dB |
| `slide_shut_take2.wav` | Impact Sounds `impactWood_medium_004.ogg` + RPG Audio `metalLatch.ogg` (0.038 to 0.08 s, at 0.9 speed, 25 ms in, -8 dB) | -2 dB |
| `toaster_down.wav` | Impact Sounds `impactTin_medium_002.ogg` + RPG Audio `metalClick.ogg` (0.07 to 0.2 s, -4 dB) | -4 dB |
| `toaster_pop.wav` | RPG Audio `metalLatch.ogg` (0.03 to 0.24 s, -2 dB) + Impact Sounds `impactTin_medium_002.ogg` (0 to 0.16 s, 6 ms in, -4 dB) | -3 dB |
| `bottle_pop.wav` | Impact Sounds `impactGlass_light_001.ogg` (0 to 0.14 s, at 1.25 speed, -4 dB) + RPG Audio `metalLatch.ogg` (0.035 to 0.11 s, at 1.45 speed, 6 ms in, -2 dB) + Interface Sounds `open_002.ogg` (0 to 0.12 s, 12 ms in, -6 dB) | -3 dB |
| `laundry_shut.wav` | Impact Sounds `impactTin_medium_000.ogg` + RPG Audio `metalLatch.ogg` (15 ms in, -10 dB) | +0 dB |
| `laundry_drum.wav` | RPG Audio `metalClick.ogg` (0.084 to 0.15 s: its first clack, at 0.9 speed) | -14 dB |
| `mirror_cabinet_open.wav` | Interface Sounds `switch_006.ogg` (0 to 0.08 s) | -10 dB |
| `shower_curtain_rings.wav` | RPG Audio `drawKnife3.ogg` (0.08 to 0.38 s) + RPG Audio `beltHandle1.ogg` (-8 dB) | -6 dB |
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
| `lisa_book_slide.wav` | RPG Audio `cloth4.ogg` (0 to 0.25 s, at 0.9 speed) | -8 dB |
| `lisa_book_shelve.wav` | RPG Audio `bookPlace2.ogg` | -4 dB |
| `lisa_globe_tick.wav` | Impact Sounds `impactGeneric_light_001.ogg` (0 to 0.04 s, at 1.3 speed) | -12 dB |
| `piano_lid_shut.wav` | Impact Sounds `impactWood_heavy_003.ogg` + the strings humming (5 ms in, -7 dB): the tails of our piano notes `piano_a2.ogg`, `piano_ds3.ogg` and `piano_fs3.ogg` from 0.4 s in, past the hammers, mixed and faded (Salamander Grand Piano, below) | +0 dB |
| `mantel_clock_tick.wav` | RPG Audio `metalLatch.ogg` (0.038 to 0.07 s, at 1.15 speed) | -4 dB |
| `alarm_clock_click.wav` | Interface Sounds `switch_007.ogg` (0 to 0.09 s) | -4 dB |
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

The duck's fifteen squeezes, `duck_squeak.ogg` and `duck_squeak_take2.ogg` to `duck_squeak_take15.ogg`, are cut from [ruber duck big 1](https://freesound.org/people/ermfilm/sounds/130014/) by ermfilm on Freesound, licensed [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). [tools/duck_takes.py](../../tools/duck_takes.py) cut them from Freesound's high-quality preview of it (Ogg, 48 kHz mono): each squeeze from 15 ms before it starts to its end, faded out over its last 40 ms, set to a peak of -9 dBFS, and saved as Ogg Vorbis. The recording itself is not in the repo.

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
| `picture_knock_1.ogg`, `picture_knock_2.ogg`, `picture_knock_3.ogg`, `land_glass_1.ogg`, `land_glass_2.ogg`, `land_glass_3.ogg`, `record_lid_down.ogg`, `needle_drop.ogg` | [Kenney Impact Sounds](https://kenney.nl/assets/impact-sounds). The lid and stylus use quiet recorded stand-ins. |

## Household recordings

These edits use Freesound's high-quality previews. Each cue is trimmed, mixed to mono and levelled. The microwave completion cue also filters out the low motor rumble underneath its bell. Continuous sounds overlap at the loop seam. The [edit list](../../tools/sounds/recordings/house_foley.py) gives the source times and levels. The game ships the finished cues.

| Files | Recording and creator | License |
|---|---|---|
| `toaster_ding.wav` | [Toaster oven timer and ding.wav](https://freesound.org/people/sethlind/sounds/265022/) by sethlind | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `microwave_ding.wav` | [microwave.wav](https://freesound.org/people/Eirikr/sounds/185883/) by Eirikr | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `microwave_key.wav`, `microwave_hum.wav` | [Microwave oven (Open / Close + Operating sounds)](https://freesound.org/people/Breviceps/sounds/457029/) by Breviceps | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `hood_fan.wav` | [Operate the extractor hood](https://freesound.org/people/edhutschek/sounds/214354/) by edhutschek | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `blender_run.wav` | [Immersion Blender Mixing Tomato Sauce and Vegetables](https://freesound.org/people/MLVF2020/sounds/809281/) by MLVF2020 | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `stove_burn.wav` | [Gas stovetop.wav](https://freesound.org/people/sethlind/sounds/264990/) by sethlind | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `skateboard_roll.wav` | [skate board rolling](https://freesound.org/people/bruno.auzet/sounds/836284/) by bruno.auzet | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `drill_whir.wav` | [Electric drill](https://freesound.org/people/Throndronis/sounds/799512/) by Throndronis | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `fire_crackle.wav` | [Fireplace wood crackling](https://freesound.org/people/Sadiquecat/sounds/707262/) by Sadiquecat | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `water_run.ogg` | [Running Water Into Metal Sink Basin](https://freesound.org/people/JakIsDead/sounds/171377/) by JakIsDead | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `knock_metal_1.ogg`, `knock_metal_2.ogg`, `knock_metal_3.ogg` | [Knuckles Hitting a Metal Box](https://freesound.org/people/bassimat/sounds/863059/) by bassimat | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `knock_cloth_1.ogg`, `knock_cloth_2.ogg`, `knock_cloth_3.ogg` | [Falling on ground 1.wav](https://freesound.org/people/studiobonk/sounds/648514/) by studiobonk | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `knock_ceramic_1.ogg`, `knock_ceramic_2.ogg`, `knock_ceramic_3.ogg` | [Tapping of nails on ceramic cup](https://freesound.org/people/Penny_1527/sounds/849319/) by Penny_1527 | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `knock_plastic_1.ogg`, `knock_plastic_2.ogg` | [PLASTIC_TAPPING_44100](https://freesound.org/people/stevielematt/sounds/707823/) by stevielematt | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `knock_plastic_3.ogg` | [Plastic Container Tap](https://freesound.org/people/Foxfire-/sounds/844254/) by Foxfire- | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `doorbell_ding.ogg`, `doorbell_dong.ogg` | [Door_chime.wav](https://freesound.org/people/wjauch/sounds/610096/) by wjauch: a real two-bar wall chime from about 1995. One bar each, at its recorded pitch (G5, then E5). Bar 1 rings on under bar 2's strike, so the ding's ring after that is bar 1's own tone picked out of the recording, and the dong has bar 1's tone notched out (`door_chime` in the edit list) | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `fluid_ignite.ogg` | [lighterfluid02.wav](https://freesound.org/people/edwin_p_manchester/sounds/2016/) by edwin_p_manchester | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `fluid_squirt_1.ogg`, `fluid_squirt_2.ogg`, `fluid_squirt_3.ogg`, `fluid_squirt_loop.wav`, `fluid_glug_1.ogg`, `fluid_glug_2.ogg` | [Water Squirt Single Long.mp3](https://freesound.org/people/belanhud/sounds/537919/) by belanhud | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `fluid_empty_1.ogg`, `fluid_empty_2.ogg`, `fluid_empty_3.ogg`, `fluid_empty_4.ogg` | [Squeezy Sniffy Bottle](https://freesound.org/people/jhumbucker/sounds/193819/) by jhumbucker | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |

The same [edit script](../../tools/sounds/recordings/house_foley.py) mixes the following credited CC0 recordings. It retains their recorded pitches.

| Files | Recorded layers |
|---|---|
| `hutch_glass_shut.wav` | Kenney wood drawer knock followed by a quieter Kenney glass tap |
| `mirror_cabinet_shut.wav` | Kenney wood door and latch followed by a quieter Kenney glass tap |
| `chandelier_jingle.wav`, `chandelier_jingle_take2.wav` | Three Kenney light glass contacts in two different sequences |
| `toilet_clack.wav` | stevielematt's plastic tap followed by a quieter ceramic tap by Penny_1527 |

## Salamander Grand Piano (ScoreMux)

The playable living-room piano's 30 `piano_*.ogg` notes (and the three low-note tails in the lid-slam recipe) come from the [Salamander Grand Piano V3](https://archive.org/details/SalamanderGrandPianoV3) by Alexander Holm, a Yamaha C5 grand recorded note by note. The [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) licence text is in [salamander-license.txt](salamander-license.txt).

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

The remaining synthesized cues listed in the index are made from scratch by [tools/make_sounds.py](../../tools/make_sounds.py) or a room's script in [tools/sounds/](../../tools/sounds/README.md). Which ones, and why they are still made, is in [README.md](README.md).

The concrete takes are by newagesoup under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). Both are mono excerpts with trimmed tails and adjusted gain. `knock_concrete_1.ogg` uses [knuckles on concrete](https://freesound.org/people/newagesoup/sounds/369123/). `knock_concrete_2.ogg` uses [a fist on concrete](https://freesound.org/people/newagesoup/sounds/369080/).
