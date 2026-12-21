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

The playable piano uses [Salamander Grand Piano recordings](../godot/sounds/CREDITS.md#salamander-grand-piano-scoremux). The phone's tones, the TV's static, the alarm clock's beep and the laundry buzzer are synthesized on purpose.
