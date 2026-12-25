# Springfield VR for PC

This branch holds the separate Windows town. The standalone house stays in its own checkout. Use the local build instructions for the house assets and tools. Build the rooms with `python tools/build.py`. The town uses its own plan in the generated manifest, the scene `res://town/main.tscn` and the user folder `SpringfieldTownPC`.

## Start on foot

Run `python tools/play_town.py --desktop`. For PC VR, connect the headset to the PC, start the OpenXR runtime and run `python tools/play_town.py --vr`. The launchers accept `--check` to check the files without starting Godot. Only the VR launcher requests OpenXR. If the headset fails to initialize, the VR session exits. The desktop launcher works without a headset.

The first load builds the city and prepares the room materials. Start outside number 742. Walk along Evergreen Terrace or take the sedan from the street. Approach a public entrance to open the door. The power plant is on the north side of Summit Drive, between Industrial Way and Foundry Road. Look for the yellow sign on the fence to the left of the guard booth. At Christmas the sign moves overhead and the gate gets a red bow. Inside, pass the time clock and visitor desk. Turn left through the gap in the yellow railing, then right towards the striped doors of Sector 7G.

At the console, match the three green lights to the yellow ones. Core and Coolant click into position. Roll Flow until the last row lines up, then press Start. The scope follows your wrist. Press Vent for another round. Return through the gap in the rail and follow the red runner to Burns’ office. Look left between the two pairs of columns for the monitor wall. The nine pictures are static. The desk phones and donut box are fixed, but you can take the lunch pail, lift the mugs and open the drawers.

| Destination key | Stop | Something to try |
| --- | --- | --- |
| 1 | 742 Evergreen Terrace | In a storm, check the round gauge above the basement laundry sink and listen for the sump pump. |
| 2 | Flanders | Carry a cocoa mug from the parlour. Look for a red vent behind the garage. |
| 3 | Milhouse | Pull the duck forward off the collector shelf. |
| 4 | Springfield Elementary | Open the upper drawer of the teacher’s desk and take the ruler. |
| 5 | Kwik-E-Mart | Walk behind the checkout, ring up a sale and fill a mug at the Squishee machine. |
| 6 | Moe’s Tavern and King Toot’s | Play pool on the left or walk along the storefront to the right and try the alto sax inside King Toot’s. |
| 7 | Power plant | Match the green columns to yellow with the three dials, press Start and take the runner to the office. |
| 8 | Burns Manor | Walk through the gallery and lift a cup in the reception room. |
| 0 | First Church | Read the sign to the right of the front walk. Press O to play the organ. |

## Behind number 744

From the pavement, walk around the left side of the garage and turn right onto the back lawn. Follow the brick steps down to the [Shelter-ini](../rooms/flanders-shelter/sheet.md). Push the door in by the knob.

Try the light switch and the little television. Reach down to either bench to sit. On desktop, stand close, aim at a seat and scroll up for extra reach. Look on the shelves for a souvenir of the comet.

At the cooler, hold the blue pad until you hear a glug. On desktop, aim at the pad and hold **Q**. Take the cup and try the warm tap on the right.

## Change the signs

Find the school sign left of the front walk and the church sign on the right. Try reading both during a hurricane.

Stand within arm's reach. On desktop, hold the left mouse button over the middle of the glass and look up until it stays open. In VR, grab the lower rail and lift it. The glass swings out towards you. Give it room.

Take a letter and let go against a slot. If the slot is full, the letters swap places. Miss and the letter goes back. The little bins along the bottom have spare letters and numbers. Put a letter back in the bins to remove it. On desktop, scroll to adjust your reach.

Pull the cover down to close it. Each sign remembers your changes for each message, even when the weather changes or you play the intro. Tidy or leaving the game restores the original words.

## First Church

Walk under the porch and the oak doors swing open. Go down the centre aisle and grab the top of a pew armrest to sit. In VR you can also reach down to a red cushion. Move the stick or press a movement key to stand in the aisle again.

Try a night visit. The sign, porch and hanging lamps go dark together when the district loses power. Press F8 again to bring them back.

With [clips from your own episodes](audio-and-clips.md), lay a hand on the open book on the pulpit to hear a piece of a sermon. Touch it again to end it. On desktop, aim at the page and click or press **Q**. It also ends when you leave the church. The founder's monument in Town Square works the same way. The tablet in front and the one behind it each have their own story.

### Play the pipe organ

Run `python tools/play_town.py --organ` to start seated. Add `--vr` to start beside the bench in PC VR.

The bench is on the right of the raised platform. Grip the cushion to sit. On desktop press **0**, wait for the church to appear, then press **O**. Start with the lower keyboard. Hold a chord while you pull out **II - I** on the right. It adds the upper keyboard's stops to the same keys. Try closing the shutters while you hold that chord.

| Action | VR | Desktop |
|---|---|---|
| Play | Press with the same pointing fingers as the piano. Slide or lift to release. | Click or drag across the keys. Drag with the right button to look around. |
| Great, lower keyboard | 61 keys from C2 to C7 | `Z S X D C V G B H N J M ,` from C to C, including sharps |
| Swell, upper keyboard | 61 keys from C2 to C7 | `Q 2 W 3 E R 5 T 6 Y 7 U I` from C to C. Left and right arrows shift both rows by an octave. |
| Pedals | Nudge the left stick sideways to move the green mark, then hold forward to sound the pedal. You can also touch the pedals. | Choose with `[` and `]` and hold Space, or click individual pedals. |
| Expression | Move the right stick up or down, or grip the striped shoe and lift or lower your hand. | Up and down arrows or click the shoe. |
| Change stops | Pull out to add, push in to remove. A short grip toggles. | Click a knob. |
| Leave | Right B | **O** or **Esc**. Backspace releases all notes without standing. |

The four numbered buttons below the manuals recall combinations from quiet to full. Press **SET** and then a number to store the current stops for this visit. **GC** pushes all the stops in. Press **1** to get a sound again. You can also use number pad 1–4 and 0. **WIND** controls the blower. Watch the gauge as the reservoir empties. The motor and desk lights also need district power.

* The left jamb carries Great and Swell stops. The right has the pedals, couplers and a tremulant for the Swell. **I - P** and **II - P** bring the respective keyboards onto the pedals. Two routes to the same pipe share one attack.
* Connect a MIDI keyboard or pedalboard before pressing **MIDI**. Channels 1, 2 and 3 play Great, Swell and pedals. Pedal notes run from 36 to 67. Controller 11 moves the expression shoe, 120 and 123 release all notes. Program numbers 0–3 recall the combinations. Press MIDI again to disconnect.
* The seven [recorded registrations](../godot/sounds/CREDITS.md#church-organ) cover 145 sampled notes on two instruments. Nearby notes share a recording at a different speed. Octaves, the quint and the sub bass borrow pipes. Each sample keeps its own attack, sustaining loop and key release. Key speed does not change the volume.

### Let the organ play

Put a Standard MIDI File named `recital.mid` in the `organ` folder of your private media library. On Windows the default is `%APPDATA%\SpringfieldTownPC\organ\recital.mid`. Restart the town to load a new file. The book shows the title when a playable score is present. You can always play the organ by hand.

With clips of your own in `clips/church/organ`, a hymn sheet stands above the book. Touch it and the congregation joins in from the pews. Touch it again, press any key or touch the stop page to end the hymn. The sheet stops the recital first, and nobody sings while the wind is off.

Run `python tools/play_town.py --organ-play` for an automatic performance. Add `--vr` for PC VR. On an ordinary visit, sit at the console and press **Enter** or the right controller's **A** button to start, pause or resume. You can also click or grip the left page. The right page stops the music. **Backspace** stops it and releases your own notes too.

Play along or stand up to listen from the pews. The music pauses in the settings panel and during the intro. At the end, or when you stop or leave the church, the stops and expression return to their previous settings.

For your own arrangements, use format 0 or 1 with ticks per quarter note. Keep the file under 1 MB. Channels 1 and 2 play notes 36–96 on the Great and Swell. Channel 3 plays notes 36–67 on the pedals. Use program changes 0–3 to recall the four combinations and controller 11 to move the expression shoe. The player follows tempo changes across tracks and ignores other instruments on channels 4–16.

## Inside Springfield Elementary

Press **4** for the school. Walk past the principal’s office and the west lockers. Turn left at the blue double doors and follow the concert posters into the music room. Both doors swing into the locker hall. Press **[** to arrive facing the conductor’s stand.

The oak double doors opposite the music room open onto the cubby corridor. Walk along it to the commons, where the school eats, reads and puts on plays. The yard doors lead to the playground, and from there back to the hall. The kitchen, the reading room and the toilets open off the same route. The wing’s taps, sinks and toilets are on the school’s own water meter.

The rehearsal and saxophone solo in the opening take place in this room.

## Behind the counter

From the front doors, turn right and walk around the yellow end of the counter. Enter a price in cents. The customer and clerk displays show the same amount. Press CASH to release the drawer. Push it back in until it catches. The next number starts a new sale. CLEAR resets the amount. The cash insert stays in the drawer.

The frozen drink machine is on the customer side, on the island between the checkout and the coolers. Hold one of the two mugs beside it, or the one on the checkout, upright under a spout and push the rim gently against its paddle. Pull back to stop. Try the second flavour before the first reaches the fill line. Both spouts draw on the shop meter. F8 cuts power to the register and dispenser. It leaves the tray where it was. With clips of your own, the clerk speaks after the till has rung.

## Seasons

Click **Seasons** or press **F10** on desktop. You can also start with `python tools/play_town.py --seasons`. In the headset, open the settings panel and choose **Seasons**. Pick a scene and the streets change straight away. Choose **Walk here** to explore it. **Play Intro** films that same town. **Classic intro** borrows a clear summer day for one showing. **Clear day** resets the town itself.

Try these trips.

- Take the sedan down a tree-lined street in **Autumn**. Switch to **Winter** for bare branches, snowy roofs and tyre tracks. The faint ruts in the lanes are scenery. The tracks behind your own wheels are real and new snow fills them. The iron lids in the street stay bare, because it is warm below. You can still shovel snow at home.
- Drive through the same street in **Autumn** with some speed. The dead leaves fly up behind the wheels and sink back to the road. A slow car leaves them alone.
- Drive through a puddle in **Spring** or a **Hurricane**. The faster you go, the wider the splash. The water leaves the tyre as a sheet and tears into drops. After the rain the street dries slowly, and your tyres still throw spray. Roll the skateboard along the wet front walk and it leaves a thinner line.
- Look at the school sign on **Halloween**. Try a **Blizzard** and read it again. In a **Hurricane**, watch the wind change, then check the street drains. Storms have lightning flashes.
- Walk from the porch to the square at dusk. **Christmas** brings firs, **Hanukkah** brings nine lights and **Festive** mixes the two. Switch a district off and its lights go out. Look above the shops after dark on **July 4th**.
- Look for signs of life. In spring and summer butterflies and bees visit the flowers, and on summer nights fireflies light up over the lawns. Sparrows sit on the wires, dark flocks wheel over the roofs and pigeons peck on the square. Walk up to a squirrel and it winds its way up the nearest oak. Chimneys smoke on cold mornings, leaves gather at the kerbs in autumn and the washing comes in before it gets wet. In the evening the porch lamps and the windows light up one by one.
- Mix the four controls freely. Choose winter to unlock snow. Decorations stay up when the weather changes. The holiday selection lasts for the session.

## Play Intro

Put down anything you’re holding and get out of the car. On desktop, press **F9** or free the mouse with **Esc** and click **Play Intro**. In the headset, choose **Play Intro** in the settings panel. The town fades to black, the opening plays, and you return to where you stood. The weather, the clock and anything you left moving wait for you.

| | Desktop | Headset |
| --- | --- | --- |
| Pause or resume | Space | A |
| Change the scene | F10 or Seasons | Y or point at Seasons |
| Explore the shot | F or Explore | Point at Explore |
| Fly while paused | WASD, Q down, E up, Shift for speed | Left stick |
| Look around while paused | Drag the picture | Right stick |
| Return to the shot | F or Reset view | Point at Reset view |
| Start over | R | Point at the button and pull the trigger |
| Leave | Esc or F9 | B |
| Sit back in the middle, or bring the screen in front of you | | X |
| Change between the ride and the flat screen | | Point at **Screen** or **Ride** and pull the trigger |

The controls hide after a few seconds. Move the mouse to see them again. In the headset, pull the trigger.

Choose **Seasons** during the opening to change the season, weather, time or decorations while the music continues. The changes last for this showing, including replays. The town's own streets keep their water and snow. The first song keeps playing. **Done** closes the picker. The desktop weather shortcuts F1 through F7 also work.

**Explore** pauses on the current shot. The props, weather and music wait while you fly the camera. Press **H** for a clear view on desktop and again to bring back the controls. **Resume** returns to the shot and carries on from the same moment. On the ride the left stick flies your cloud where you look, and the right stick lifts it. On the cinema screen only the picture moves. Esc or B closes the picker first, then returns a moved camera to the shot, then leaves the film.

Play Intro and F9 start with the current season, hour, weather and holiday. The remix borrows the town's outdoor sounds. Both versions use the same controls.

### On a wide monitor

The film keeps its height and shows more at the sides, up to 32:9. A 16:9 frame hides mistakes there, so check the sides when you change a shot. Things must drive, roll or float into the frame and out of it. Nothing may appear or vanish inside a shot. A low camera needs open ground: the plough leaves a gap in the snowbank where the film looks along the kerb (`LOW_SHOT` in `godot/town/weather/winter.gd`). Move the gap if you move that shot. While the film runs, the front windows show the house's real rooms from across the street (`"film"` in `WINDOW_TIERS`, `godot/lib/room_view.gd`).

### In a headset

You ride through the film on a small cloud. It goes where the film's camera goes. Turn your head and lean as you like: the town is there all the way round.

These rules keep it easy on the stomach. Keep them when you change a shot:

- The cloud never turns, tips or rolls. It has one heading for each piece of the film. The next piece starts behind a short blink.
- Starts and stops are soft.
- Your eyes stay at least 1 m above the ground, and clear of walls and cars.
- The cloud stays still around you.
- You can look up and behind you. Nothing may come through a ceiling or a wall. In the shop, the second bag drops in from above the picture. On the ride it jumps from the checkout instead.

`PIECES` in `godot/town/opening/ride.gd` lists where the pieces start. `SHIFT` moves the cloud aside where the film's camera is too near to something.

For the flat screen, choose **Screen** on the bar. The game remembers your choice. The screen stays in one place and never moves your view. It is drawn once for each film frame, and your own view draws only the cinema.

### Classic intro

For the matching soundtrack run `python tools/media.py intro` with your own S03E03 in the configured episode folder. You can also pass `--folder` and the folder containing the episode. The tool checks the opening and credits, then installs only the sound in the PC town's local user folder. It leaves an existing intro recording alone.

To use another recording, put `intro.ogg`, `intro.mp3` or `intro.wav` (or the same with the name `soundtrack`) in a folder named `opening` in the `SpringfieldTownPC` user folder, or in the folder you pass with `--media`. It must start on the first frame. The film lasts about 78.6 seconds and follows the sound. Keep the recording out of the repository.

A file named `intro` takes priority. The older `opening/soundtrack.wav` must match the film within half a frame. Without a recording you can still watch the opening.

The clouds are our own drawings. The town's sky, the opening and the cinema use the same picture. Change them in `tools/draw_clouds.py`, then run `python tools/draw_clouds.py`.

### Music for a remix

For a different recording on a particular preset, put a file such as `halloween.ogg` beside the regular one. The names are `spring`, `summer`, `fall`, `winter`, `halloween`, `christmas`, `hanukkah`, `holidays`, `july4`, `night`, `blizzard` and `hurricane`. All three file types work. Custom combinations and presets without a recording use `intro`, then `soundtrack` if needed. Only one recording plays.

## Desktop

For a winter delivery run with the pink sedan, see [Santa’s Route](santas-route.md). Start it with `python tools/play_town.py --desktop --christmas` or use `--vr` for a headset.

Press **/** for the control guide. Press it again to tuck it away. Press **H** to hide or restore the entire display.

- Look with the mouse and walk with WASD. Shift runs. H hides the hints. Esc frees the pointer. Click the window to take it back.
- Hold Space or the right mouse button to aim. Release on a valid landing to travel. The number keys above the letters jump to the stops in the table.
- Hold the left mouse button to grab. Scroll for reach or to turn a held dial. F uses a held item. Q presses a button.
- At the table, hold C on the cloth behind the white ball. Hold the left button for the back hand. Move sideways to aim, draw back and stroke forward. Release both to reset the stance.
- Press E by the sedan to enter. Steer with A and D, accelerate with W and brake or reverse with S. Stop before using E to leave. R returns the car to the start. The body squats, dips and leans on its springs. Your seat stays level.
- In the family cars, hold the **WIPERS** dial and scroll to **OFF**, **AUTO**, **LOW** or **HIGH**. AUTO waits through flurries, starts in steady snow or rain and speeds up in a blizzard or storm. **WASH** runs two sweeps and returns to your setting. Use **,** or **.** for the indicators. Use the red triangle under the radio or **V** for the hazards.
- In the detailed family cars, start the engine, turn **HEAT** toward red and move **MODE** clockwise to the windshield symbol for defrost. The previous position splits airflow between the floor and glass. **AIR** still aims the dash vents.
- Tab shows the meters. F1 clears the sky. F2 brings rain, F3 a storm, F4 snow and F7 a hurricane. F5 switches day and night. F6 selects twilight. F8 toggles the nearest building’s district power.

## Headset

Use the house movement, turn and grip controls. With the right hand free, hold A to aim and release to travel. B cycles through the destinations and A confirms. At the sedan use left X to get in or out. Centre the left stick, then use it to drive. Right B resets the car while driving.

The PC profile requests the highest supported rate among 90, 80 and 72 Hz when the runtime allows it. Measure both eyes in the active headset mode. Measure the school from its hall, the playground and the commons stage, where it draws the most. Check the 7G lettering, manor glass, curb runoff and car controls at close range. Check head turns, controller reach, teleport fades, the pool stance and entry and exit comfort. Take the whole intro ride, sitting and standing. A desktop run cannot assess these.

### On a weaker PC

The settings panel has one more row in the town, under **Picture & sound**: **Picture detail**. Everybody starts with High, which is the town as it was made. The change comes at once, with one long frame of about a tenth of a second. The choice is saved.

- **Medium** draws each eye at 85 % of its width and height, reads the sun's shadow with fewer samples and leaves out the contact shade. Outdoors it is hard to tell from High. Indoors the thin dark edges in the corners and round the furniture are gone. The mirrors of a family car are drawn half as often.
- **Low** draws each eye at 70 %. The sun has two shadow maps in half the size instead of four, and they end at 62 m instead of 110 m. In a headset at 72, 80 or 90 Hz the physics takes one step to a frame instead of two, as on the Quest. If the runtime does not say its rate, it stays at two. The mirrors of a family car are still grey glass.

Measured on a desktop PC with an RTX 5070 Ti at 4,032 × 2,112 pixels, the three steps in turns. Other programs used the PC too. So the card's time is the lowest tenth of what was measured, and the main thread's is the middle one. The main thread is the scripts, the physics and the drawing's own work on the processor. In another run the card's times were within 7 % of these, and the main thread took up to 2 ms longer.

| | Card: High | Medium | Low | Main thread: High | Medium | Low |
| --- | --- | --- | --- | --- | --- | --- |
| Front lawn | 6.6 ms | 4.2 ms | 3.3 ms | 4.8 ms | 4.8 ms | 3.9 ms |
| Kitchen | 8.3 ms | 5.5 ms | 4.1 ms | 5.7 ms | 5.4 ms | 4.7 ms |
| Living room | 7.8 ms | 5.1 ms | 3.9 ms | 4.0 ms | 3.9 ms | 3.4 ms |
| Back yard | 6.9 ms | 4.6 ms | 3.8 ms | 5.2 ms | 5.6 ms | 5.2 ms |
| Shop street | 5.9 ms | 3.8 ms | 3.2 ms | 3.3 ms | 3.0 ms | 2.8 ms |
| Inside the shop | 8.2 ms | 5.4 ms | 4.0 ms | 3.5 ms | 3.3 ms | 2.7 ms |
| Tavern | 7.7 ms | 4.9 ms | 3.9 ms | 3.6 ms | 3.2 ms | 2.8 ms |
| Night storm | 4.5 ms | 3.2 ms | 2.8 ms | 3.4 ms | 3.8 ms | 3.2 ms |

Medium helps only the card. Low also spares the processor: one physics step instead of two, and up to three in ten of the draw calls, because the sun draws two shadow maps instead of four.

A frame at 72 Hz has 13.9 ms. A card such as an RTX 3060 does about 40 % of the work of this one, and a processor such as a Ryzen 5 3600 about half in one thread. These two shares are estimates. By them Medium takes 8 to 14 ms of the card and up to 14 ms of the processor, and Low 7 to 11 and up to 12. So on such a PC, try Low first. Nobody has tried any of this on a weaker PC or in a headset.

In a headset the size is a share of what the runtime asks for, so a size you choose in the runtime's own app still counts. The engine's sharper scaling (FSR) does not work there, because it cannot write into the headset's pictures.

The steps are in `godot/town/picture_detail.gd`.

### Check desktop frame times

Build the town first. From the project folder run the following command with the Godot executable on your path. Leave the window open until the check finishes.

```sh
godot --path godot --xr-mode off --disable-vsync --rendering-method forward_plus --rendering-driver vulkan --audio-driver Dummy res://town/main.tscn -- --pc-detail --run-shot-script res://tests/town/views.gd --frame-check
```

The check takes 160 samples after 36 warmup frames at each of 21 fixed views. It writes timing lines to the console and saves no pictures. The camera uses one 4,032 × 2,112 image, 2× MSAA, high sun shadow filtering and 180 physics ticks per second. Compare runs on the same PC with other builds and tests closed.

Read `BENCH` for frame intervals in milliseconds. At 90 Hz the budget is 11.11 ms. `over90` counts intervals over that budget. Read `SAMPLE` for median draw and primitive counts. `gpu95` is the 95th percentile of viewport GPU time in milliseconds. A zero may mean the counter is unavailable. Confirm performance separately in both eyes on the headset.

## What the town simulates

Every site has a supply meter, a sanitary connection, power and a route from roof to street drain. The original home uses its own gutters. Other roofs use their footprints and a delayed flow calculation. Nearby gutters show the computed flow. The water balance continues at a distance. Supply, sewage and stormwater have separate ledgers.

At home, watch the gauge above the laundry sink as a shower ends. The blue needle shows rainfall in millimetres per hour. It drops to zero while the red needle still shows water coming down the gutters in litres per second. Melting snow moves only the red needle. The green light goes out when the power fails. At the plant, look above the red wheel by the tanks for the same gauge with a larger runoff scale. On desktop, press Tab for exact figures at the nearest building.

Background buildings have closed exteriors. Their connections do not imply equipped rooms. The school has offices, a classroom, a music room, a cubby corridor and a commons wing with a stage and a kitchen. The houses along the street share their porches, roofs and trim with 742. The upper storeys, most of the estate and the industrial works beyond the rear fence are scenery. The two red reactor buildings and the cooling towers stand beyond 7G and the executive office. Snow builds up on the tower rims and melts with the icicles in town. The plant console is a lunch puzzle. There is one drivable car and no moving traffic.

## Number 742 in the town

The trees and hedges at 742 are the same plants as next door. The treehouse oak and the two hammock trees keep their own trunks, because things hang from them. In winter they are bare. Hit one with a snowball and its snow comes down.

Rain and snow lie on the roofs, the doors, the letter box, the treehouse and the car in the drive as they do all over the town. When you are snowed in, the walk and the drive look like the ones next door until you shovel them.

Walls get wet from the rain that hits them. The wind drives it at one side of a house, and the far side stays dry until the wind turns. The water runs down from the eaves in drips. The longer it rains, the more drips there are and the longer they get. Every shower draws its own. A light rain never soaks a wall through.

The puddles are not random. `puddle_at()` in `godot/town/seasons/landscape.gd` tells you how deep the water is at any spot, so a splash can land where a puddle is drawn. Its numbers have to match the ones in the street and pavement shaders. The film uses it too. Each puddle a wheel hits there is seen and heard, in every showing at the same moment. The crown of a road, the middle of a crossing and iron lids stay clear of them.

## The mirrors of the family cars

Sit in the pink sedan or the orange wagon, and its three mirrors show what is behind it. They work by day, at night, in rain and in snow. The two outside are a little round, so they show more, as on a real car. Nobody in the car: they are still, grey glass. The Quest always has the still glass.

`godot/town/vehicle/rear_view.gd` takes a small picture for each mirror, from where the mirror has your eye. It takes one picture a frame at the most, in turns, and only for mirrors you can see. The shader lays the picture on the glass for each eye, flat and 12 metres away.

A picture costs by what is in it, not by its size. So a mirror leaves out what is too small to miss: sparrows, goods in shop windows, street signs and flower beds. Window frames, fences and street furniture end at about 100 metres. The sun in the mirrors throws no shadows. With them a picture would cost a third more.

Measured twice from the driver's seat, in the sedan in five streets and in both cars in two streets by day, at night, in rain and in snow, on a desktop PC with an RTX 5070 Ti in a window of 1,280 × 720 pixels, in six or seven rounds with and without. High takes 0.5 to 0.8 ms of the card and 0.2 to 0.5 ms of the main thread in each frame. Medium takes 0.3 to 0.4 ms and 0.1 to 0.2 ms. Low takes nothing. Nobody has tried the mirrors in a headset.

## The hills

The town rises and falls by up to about five metres. No street is steeper than nine in a hundred. Evergreen Terrace, the school, the square, the shops on Walnut Street, the plant and the manor stay level, because the intro is filmed there and because their doors, yards and cars were measured on the flat.

Each park has a script of its own in `godot/town/parks/`: `village.gd` for Market Square, `roses.gd` for the Rose Gardens, `foundry.gd` for Foundry Park and `hall.gd` for the lawns beside the Town Square. They are laid out with the walks, borders, seats and lamps in `garden.gd`. Fountains, ponds, swings and lamp glass are one mesh for each park and move in `lively.gdshader`, so they cost no script time. The rain garden in Foundry Park fills in a long storm. Ponds and fountains freeze in snow. Park lamps come on at dusk and go out with their district’s power.

Each building stands on a level pad, a step above its own walk. Between pads the lawn slopes. Where two pads are too close for a lawn you could mow, there is a low stone wall with a pale coping. It turns a corner where two yards meet, ends in a square pier, and never crosses a front walk. Each front walk is one even ramp from the doorstep to the pavement.

Walk, teleport and drive anywhere the ground is not too steep. The sedan leans with the road and bumps gently over a kerb. In the headset your view stays upright while the cabin leans. A drop or a wall stops the car. Something small that slips through the lawn is laid back on top.

The streets carry the rain away. The roadway sinks a little between its kerbs and drops a little more at the edge, and that edge is the gutter. Roof water reaches it at the foot of the building's own plot and never runs uphill to get there. From the gutter it goes down the grate. Melting snow takes the same way, so the gutters and the river pipes also run in a thaw.

Kerbs turn every corner on a curve. Each corner has two ramps with a dimpled panel, one for each crossing, and the kerb stands between them. The water, the snow banks and the tyre tracks follow the same curve. What you drop in the street rolls down into the gutter and stays there. Your feet and the car's wheels ride a short slope over the kerb instead.

## The river valley

The street names tell you what lies outside the town. A river comes down from the hills in the north-east. It runs beside the Eastern Bypass, under the bridge and along Riverfront Drive. Then it fills the reservoir beside Reservoir Drive. North of Summit Drive are meadows, farms and mountains.

You cannot walk out there. A low rail follows the edge of the town. The streets end at a guard rail with a flower bed, at a field gate or at an overlook with a bench and a telescope. A lamp stands at every rail and overlook. The bridge is closed, because its painters are half way across.

The water shows the sky of the hour. In a storm it rises, turns brown and hurries, and the clouds come down over the mountains. The pipes in the bank are where the street drains let out, so they pour while it rains. In snow the clouds come down as well, the edges freeze and loose ice drifts by.

The land is worked out in `godot/town/valley/shape.gd`. The course of the river is one list of points there. Move a point and the banks, the reeds, the stones and the water follow. The lawns stop on the edge of the town, and the bank is tucked under them. Nothing in the valley runs every frame.

## The light

The light follows the hour. Dawn is pink and hazy, noon is clear, the late sun is low and gold, and the night is blue with moonlight from one side. The colours of each hour are the `HOURS` table in `godot/town/sky/daylight.gd`. A line in it gives the light from above, from the side and from below, the sun or moon, and the colour and thickness of the air far off. The town blends between two lines.

Rooms do not take this light. A flat box of room light stands in each one, so an hour can change outdoors without changing the kitchen. A new building you can walk into needs a box too. Rooms in the house plan get one by themselves. Others are listed in `daylight.gd`.

After dark every lamp post, park lantern, front door and shop window throws a pool of light. The pools grow slowly at dusk and fade at dawn. The shops switch on one after another. All of these lights go out with their district. When lightning trips the power at 742, the whole town goes dark with it. A breaker you turn on with F8 meanwhile only counts once the supply is back. At 742 the pools follow the porch, living room and dining room switches.

Under rain cloud and at night there is no shadow map at all. That saves about a millisecond a frame. The moon brightens its own side of the sky instead.

By day, the things inside a town room cast a shadow only while you are near: they stop 12.5 m from the room and start again at 10 m, a few in each frame. The walls and floor always cast. Before, the shadows of the school's chairs and books made up half of all draw calls at the street corner beside it, and nobody could see them there.

What stands indoors where the sun cannot reach it is left out of the sun's shadow maps, however near you are. It is in the shade already, so its shadow would change nothing. The town works this out once at the start, for eleven parts of the day, from the openings of each room. Walls, the doors to the outside, cars, curtains and anything you have moved always cast. The light of the lamps does not change by it, and lightning still sees everything.

## Local checks

For the plant alone, run these scripts with the desktop Godot executable. The site check needs the town build. It checks the valley surface under both floors, the window linings in daylight and at night, the entrance, the perimeter and runoff. The bench tests check the instrument states, hand clearance, desk access and office geometry.

```
--headless --xr-mode off --path godot --script res://tests/town/works_site.gd
--headless --xr-mode off --path godot --script res://tests/town/console/console.gd
--headless --xr-mode off --path godot --script res://tests/town/office/office.gd
```

Use the normal validation and unit tests. For a town check run the desktop Godot executable from the repository root with these arguments, replacing the last script and option for each row.

```
--headless --xr-mode off --path godot --fixed-fps 72 res://town/main.tscn -- --pc-detail --run-shot-script res://tests/town/travel/route.gd --route-pool
```

| Script under `res://tests/town/` | Option | Check |
| --- | --- | --- |
| `travel/route.gd` | `--route-pool` | Street clearances, jumps, walk and teleport through the doors and back, then a pool shot |
| `terrain.gd` | | Steepest street, level places, roof water running downhill, and flat meshes laid over the hills without gaps |
| `materials.gd` | | What the town's shapes are made of: every corner knows its place in its piece, also in a copy and on a slope, and every table names a stuff that exists. Prints how many corners carry it |
| `walls.gd` | | What hangs on the outside of the buildings: ice only under a gutter, no gutter inside the works, no two window rooms in one plane, no two painted ends in one plane, no daylight behind a gutter and no long bare wall |
| `standing.gd` | | Every drawn piece and every solid in town: nothing floats, the far bank and its farms included, no step or front walk is too steep, no lawn is a cliff, and no garden wall stops beside a drop. Add `--grades` to skip the slow search for floating pieces |
| `parks.gd` | | Every walk and worn path in the three parks is clear down the middle and along both sides, and has no steps. Also that the blossom bed hides the tavern from 742, lamps and their reflections follow night and power, the picnic waits for dry grass, and the water freezes |
| `valley.gd` | | The bank meets the lawns without a gap, the river keeps to its course, the walls round the town, rain in the river and the outfalls, clouds over the mountains in snow, lamps that follow the night and the power, and nothing running every frame |
| `ground_under.gd` | | Solid ground everywhere outdoors round 742 and its neighbours, and every join between the lot, the street and next door can be walked over |
| `picture_detail.gd` | | What each step of Picture detail leaves out, and that High gives everything back, also after lightning, another hour and tidying |
| `room_shadows.gd` | | Things in a town room cast no shadow while you are far, and all do again when you come near, a few in each frame. The sun stays out of the rooms you do not see: one unseen mesh throws the shadow of the house. None of it falls on the inside of the garage door. What the sun cannot reach in the house is left out, and casts again once you take it |
| `home_seam.gd` | | The ground, paint, snow and garden of 742 match next door at every join. In a window it also compares pictures of them. Add `--pictures "<folder>"` to keep those |
| `drains.gd` | | Every gutter runs downhill to an inlet, inlets keep clear of crossings, drives and walks, crossings meet a dropped kerb, and no rain goes missing |
| `wetness.gd` | | Streets get wet and dry in their own time, a thaw runs off through the gutters, puddles keep off crowns, crossings and gutters, the wind picks the walls that get wet, the clock stops, and rain is heard all over town |
| `hills.gd` | | Landing, standing, sitting, driving and dropping things on slopes |
| `interact.gd` | `--walk-plant` | Walk from the kerb through the booth to the office, turn a dial, match the panel, test its power supply and reach the desk. Also tests grips, the sedan and street furniture. |
| `services.gd` | | Hookups, local outages, storm runoff and water balance |
| `shelter.gd` | | Walk from 744 to the shelter and back, open the door from each side, sit, try the supplies, lights and TV, and walk on the roof. In a window, add `--views` and an existing private folder for six inspection views. |
| `marquees.gd` | | Glass covers, sightlines, mouse and two-hand lettering, spare type, seasonal changes, church lights and pews |
| `organ.gd` | | Two keyboards, 32 pedals, stop grips, power, combinations, MIDI and the bench |
| `recital.gd` | | MIDI timing, damaged files and a quiet startup. Add `--organ-play --media "<private folder>"` with a score in `organ/recital.mid` to test both pages, playing along, the pews and the final release. |
| `seasons.gd` | | All twelve presets, the desktop and laser menus, classic playback, sound, driving and a simulated cinema. Use a window and add `--views` with an existing private folder to save pictures. |
| `season_landscape.gd` | | Trees, roofs, streets and ground cover |
| `flora.gd` | | Plants stand on the ground, clear of walls and front walks, and follow the season. Where they stand needs a window, so leave out `--headless` |
| `life.gd` | | Which creatures are out in each season, hour and weather, how many, none inside a building, ducks on the water, and nothing running when they have gone |
| `festivals.gd` | | Decorations, mounting points, lights and power |
| `daylight.gd` | | The sun and moon never jump while they shine, no hour or weather is black, every room keeps its own light, lamps go dark with their district, and clouds and lightning give the light back |
| `wheels.gd` | | Turning wheels, snow tracks, spray and splashes, in play and in the film, and the sedan's springs. Use a window to check where the marks lie, and add `--views` with an existing private folder to save pictures. |
| `squalls.gd` | | Storms, shelter, repeatability, pausing and restoration |
| `play_intro.gd` | `--media "<empty folder outside the repository>"` | Starting, pausing, starting over, leaving and being refused, with everything put back. The frame at 16:9, 21:9 and 32:9, and each half frame of the headset's ride. Needs a window, so leave out `--headless`. Without `--media` it skips the sound |
| `mirror_steps.gd` | | Moves the eye by a tenth of a millimetre before all nine mirrors, by day and at night: nothing in the glass may change places. Needs a window, so leave out `--headless` |
| `drive/mirrors.gd` | | What stands behind a family car is in its mirrors on the right side and upright. They take turns, Medium takes half as many pictures and Low none, and nothing runs when you are out of the car. In a window it reads the glass itself |
| `register.gd` | | Keypad, display limits, power loss, release, closing and reset |
| `shop.gd` | | Door bell and doors, till sounds, machine hum and power loss |
| `show_voices.gd` | | The till, the plant console, the monument, the pulpit and the hymn sheet with a borrowed test clip: the real sound first, one voice at a time, turns, stopping, power loss and tidying. Without clips nobody speaks, but the monument is still heard under a hand. Add `--media "<empty folder>"` to leave out your own |
| `slush/check.gd` | | Vessel contact, mixing, metered volume, power loss and cut-off |
| `surfaces.gd` | `--spots "100,1.3,7;100,1.3,0" --radius 7` | Search nearby, front-facing triangles for overlap. Check each clear sample in motion. A blocked sample can still show from a different angle. |

For windowed checks with `--pc-detail`, put `--rendering-method forward_plus --rendering-driver vulkan` before the scene path to avoid black trees and overly dark nights.

Check the engine log for script errors as well as the final totals. Use a private folder outside the repository for local inspection captures. Never commit footage, game files, media or generated rooms.
