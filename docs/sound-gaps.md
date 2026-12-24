# Sound recordings wanted

The [sound audit](sound-audit.md) lists every shipped sound. The toilet, bath drain, duck splash, washer, dryer and paper tear now use credited recordings. The pacifier uses a recorded toy only for its two mouth sounds when local clips are unavailable.

## Could be better

These effects use stand-ins or a mix of other recordings. A clean recording of the object itself would help. Choose **CC0** or **CC BY** and record close to the object, away from music, speech and echoes. Keep the start of the action and the full decay.

Follow the [recording guide](../CONTRIBUTING.md#contributing-a-recording) and [replacement instructions](../godot/sounds/README.md#replacing-one-with-a-recording). Check for a direct WAV reference before changing formats. Update the [credits](../godot/sounds/CREDITS.md), sound index and listening audit together.

| Sound | What it is now | What it should sound like | Search for |
|---|---|---|---|
| `piano_lid_shut` | A real wooden knock, with the strings humming after it: the tails of three real piano notes, laid over the knock | A piano's lid or fallboard slammed: a heavy wooden thud, then the strings ringing softly | `piano lid slam` or `piano fallboard close` |
| `lisa_book_slide` | RPG Audio's `cloth4`: a cloth rub, the nearest Kenney has | A hardback book drawn out along a wooden shelf: a short, soft papery scrape | `book slide shelf` |
| `shower_curtain_rings` | Mostly RPG Audio's `drawKnife3`: a knife drawn from a sheath, with a buckle's chink. Played about three times a second while the curtain moves | Metal curtain rings sliding along a rod: a light scrape with small chinks, under 0.4 s | `shower curtain rings` or `curtain rod rings slide` |
| `chandelier_jingle`, `chandelier_jingle_take2`, and the glass in `mirror_cabinet_shut` and `hutch_glass_shut` | Layered wood and glass contacts. The timing and level approximate each fixture | Crystal drops knocking together; bottles chinking in a cabinet; a glass door pane rattling as it shuts | `crystal chandelier tinkle`, `glass bottles clink` |
| `spin_click`, `dimmer_click`, `mantel_clock_tick`, `laundry_drum` | Real recordings, but all cut from one door latch's clacks (RPG Audio `metalClick` and `metalLatch`) | A ratchet's tick, a dimmer's soft detent, a mantel clock's tick and tock, a washer drum's tick | `ratchet click`, `clock tick tock`, `dimmer switch` |
| `till_key_1` to `till_key_5` | Keys on an antique mechanical register | A 1980s electronic till: a shorter plastic key with a soft stop | `cash register keys` or `electronic till keypad` |
| `slush_pour`, and `knob_click` on its valve | A soda fountain slowed down, with a rotary switch for the paddle | Frozen drink folding into a cup, and the lever springing back | `slush machine dispense` or `slushie pour` |
| `knob_click` and `knob_chunk` in the plant's vending machine | A rotary switch for the key, and an old radio's selector, played slower, for the works | A big plastic key, then a motor turning a coil and a heavy clunk with nothing falling | `vending machine button` or `vending machine mechanism` |
| `knob_chunk`, `car_indicator_on` and `toaster_ding` in the love tester at Moe's | An old radio's selector for the grip, a car's relay for the lamps, and a toaster's bell | A sprung handle squeezed on an old fairground machine, big relays switching its lamps, and its bell struck once | `strength tester machine` or `penny arcade machine bell` |
| `car_wiper_out` and `car_wiper_back` | Real wipers from inside a Volvo. You hear the thump at each turn but not the blades | Rubber blades rubbing over a wet windscreen, a soft swish each way with the thump at each end | `windshield wipers wet interior` |
| `car_gear_1` to `car_gear_3` | The lever of a modern Honda, between the seats | A lever at the steering column of a 1970s American car: a loose metal clunk for each place | `column shifter` or `automatic gear lever old car` |
| `car_horn_start`, `car_horn_hold` and `car_horn_end` | One long press on the horn of a small modern car | The deeper horn of a big old American car, held for some seconds | `old car horn long` |
| `drive_bump_1` and `drive_bump_2` | Holes in the road, heard in a quiet modern car. Low, and with road noise in them | A kerb or a pothole from inside an old soft car: a clear thump, then a rattle | `car pothole interior` or `suspension thump` |
| `skateboard_push_1` and `skateboard_push_2` | Two strokes taken from a ride, with the wheels under them | A shoe scuffing over asphalt, close and alone, in four takes | `skateboard push foot` or `shoe scuff asphalt` |
| `skateboard_scrape_1` to `skateboard_scrape_3` | Three separate drags of the tail, half a second to a little over a second long | One long even drag of three seconds or more, which could loop | `skateboard tail drag` |
| `skateboard_grass_1` to `skateboard_grass_3` | Hands running through grass, over the soft bumps of a rolling lawn mower | A skateboard or a scooter that rolls from pavement onto short grass and stops within a metre or two, close, without voices | `skateboard grass` or `scooter wheels on lawn` |

The playable piano uses [Salamander Grand Piano recordings](../godot/sounds/CREDITS.md#salamander-grand-piano-scoremux). The phone's tones, the TV's static, the alarm clock's beep and the laundry buzzer are synthesized on purpose.
