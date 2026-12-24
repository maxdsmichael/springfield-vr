# Sound recordings wanted

The [sound audit](sound-audit.md) lists every shipped sound. The toilet, bath drain, duck splash, washer, dryer and paper tear now use credited recordings. The pacifier uses a recorded toy only for its two mouth sounds when local clips are unavailable.

## Could be better

These effects use stand-ins or a mix of other recordings. A clean recording of the object itself would help. Choose **CC0** or **CC BY** and record close to the object, away from music, speech and echoes. Keep the start of the action and the full decay.

Follow the [recording guide](../CONTRIBUTING.md#contributing-a-recording) and [replacement instructions](../godot/sounds/README.md#replacing-one-with-a-recording). Check for a direct WAV reference before changing formats. Update the [credits](../godot/sounds/CREDITS.md), sound index and listening audit together.

| Sound | What it is now | What it should sound like | Search for |
|---|---|---|---|
| `dimmer_click`, `laundry_drum` | Real recordings, but both cut from one door latch's clacks (RPG Audio `metalClick`) | A dimmer's soft detent, a washer drum's tick | `dimmer switch` or `washing machine drum turn by hand` |
| `till_key_1` to `till_key_5` | Keys on an antique mechanical register | A 1980s electronic till: a shorter plastic key with a soft stop | `cash register keys` or `electronic till keypad` |
| `slush_pour`, and `knob_click` on its valve | A soda fountain slowed down, with a rotary switch for the paddle | Frozen drink folding into a cup, and the lever springing back | `slush machine dispense` or `slushie pour` |
| `knob_chunk` in the love tester at Moe's | An old radio's selector for the grip | A sprung handle squeezed on an old fairground machine | `strength tester machine` or `hand grip squeak` |
| `car_horn_start`, `car_horn_hold`, `car_horn_end` | A film sound of 1951, repaired: its clicks are taken out and its hiss is turned down | The two-tone horn of an American car of the 1970s, held for five seconds and let go, outdoors and close | `car horn long 1970s` |
| `curtain_ring_slide_1` to `curtain_ring_slide_9`, `curtain_ring_clink_1` and `curtain_ring_clink_2` | Single ticks cut out of two quick pulls of a whole curtain. The other rings are still softly behind each | One metal ring drawn slowly along a rail by hand, then two rings that meet, close and dry | `curtain ring slide` or `shower curtain ring metal rod` |
| `curtain_ring_slide_1` to `curtain_ring_slide_9`, `curtain_ring_clink_1` and `curtain_ring_clink_2` | Ticks cut out of two quick pulls of a whole curtain, with the other rings softly behind each. Slides 7 to 9 are scrapes of several rings at once | One metal ring drawn slowly along a rail by hand, then two rings that meet, close and dry | `curtain ring slide` or `shower curtain ring metal rod` |
| `curtain_ring_clink_1` to `curtain_ring_clink_4` | Four hard knocks out of one slow drag of a curtain. That two rings meet there is a guess | Two metal curtain rings that meet, close and dry | `curtain rings clink` or `shower curtain ring metal rod` |
| `chandelier_knock_1` to `chandelier_knock_4`, `chandelier_sway_1` to `chandelier_sway_3` | An old metal lamp struck with a wooden handle, laid over a mallet on a brass lamp, then the rattle of a third lamp. All are played lower | A brass chandelier with candle bulbs, batted by hand, that swings on its chain and settles | `brass chandelier hit` or `hanging lamp swing rattle` |
| `skateboard_scrape_1` to `skateboard_scrape_3` | Three separate drags of the tail, half a second to a little over a second long | One long even drag of three seconds or more, which could loop | `skateboard tail drag` |
| `skateboard_push_1` to `skateboard_push_4` | Pushes cut out of two rides, with their wheels under them | Single pushes of a slowly rolling board, the microphone at the foot, so that the shoe and the weight stand far above the wheels | `skateboard push foot` |
| `skateboard_roll_carpet` | The wheels of a suitcase on a carpet | A skateboard rolling over a carpet in a room, close, for ten seconds or more, without pushes or voices | `skateboard on carpet` or `wheels rolling on carpet` |
| `skateboard_grass_1` to `skateboard_grass_3` | Hands running through grass, over the soft bumps of a rolling lawn mower | A skateboard or a scooter that rolls from pavement onto short grass and stops within a metre or two, close, without voices | `skateboard grass` or `scooter wheels on lawn` |

The playable piano uses [Salamander Grand Piano recordings](../godot/sounds/CREDITS.md#salamander-grand-piano-scoremux). The phone's tones, the TV's static, the alarm clock's beep and the laundry buzzer are synthesized on purpose.
