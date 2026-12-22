# Springfield VR for PC

This branch holds the separate Windows town. The standalone house stays in its own checkout. Use the local build instructions for the house assets and tools. Build the rooms with `python tools/build.py`. The town uses its own plan in the generated manifest, the scene `res://town/main.tscn` and the user folder `SpringfieldTownPC`.

## Start on foot

Run `python tools/play_town.py --desktop`. For PC VR, connect the headset to the PC, start the OpenXR runtime and run `python tools/play_town.py --vr`. The launchers accept `--check` to check the files without starting Godot. Only the VR launcher requests OpenXR. If the headset fails to initialize, the VR session exits. The desktop launcher works without a headset.

The first load builds the city and prepares the room materials. Start outside number 742. Walk along Evergreen Terrace or take the sedan from the street. Approach a public entrance to open the door. At the plant follow the yellow line to the opening in the rail. Turn left for 7G. Return to the aisle and turn east for the red carpet to the office.

| Destination key | Stop | Something to try |
| --- | --- | --- |
| 1 | 742 Evergreen Terrace | In a storm, check the round gauge above the basement laundry sink and listen for the sump pump. |
| 2 | Flanders | Carry a cocoa mug from the parlour. |
| 3 | Milhouse | Pull the duck forward off the collector shelf. |
| 4 | Springfield Elementary | Open the upper drawer of the teacher’s desk and take the ruler. |
| 5 | Kwik-E-Mart | Walk behind the checkout, ring up a sale and fill a mug at the Squishee machine. |
| 6 | Moe’s Tavern | Take a shot at the existing pool table. |
| 7 | Power plant | Match the green columns to yellow with the three dials, press Start and take the runner to the office. |
| 8 | Burns Manor | Walk through the gallery and lift a cup in the reception room. |

## Inside Springfield Elementary

Press **4** for the school. Walk past the principal’s office and the west lockers. Turn left at the blue double doors and follow the concert posters into the music room. Both doors swing into the locker hall. Press **[** to arrive facing the conductor’s stand.

The oak double doors opposite the music room open onto the cubby corridor. Walk along it to the commons, where the school eats, reads and puts on plays. The yard doors lead to the playground, and from there back to the hall. The kitchen, the reading room and the toilets open off the same route. The wing’s taps, sinks and toilets are on the school’s own water meter.

The rehearsal and saxophone solo in the opening take place in this room.

## Behind the counter

From the front doors, turn right and walk around the yellow end of the counter. Enter a price in cents. The customer and clerk displays show the same amount. Press CASH to release the drawer. Push it back in until it catches. The next number starts a new sale. CLEAR resets the amount. The cash insert stays in the drawer.

The frozen drink machine is on the customer side, on the island between the checkout and the coolers. Hold one of the two mugs beside it, or the one on the checkout, upright under a spout and push the rim gently against its paddle. Pull back to stop. Try the second flavour before the first reaches the fill line. Both spouts draw on the shop meter. F8 cuts power to the register and dispenser. It leaves the tray where it was.

## Play Intro

Put down anything you’re holding and get out of the car. On desktop, press **F9** or free the mouse with **Esc** and click **Play Intro**. In the headset, choose **Play Intro** in the settings panel. The town fades to black, the opening plays, and you return to where you stood. The weather, the clock and anything you left moving wait for you.

| | Desktop | Headset |
| --- | --- | --- |
| Pause or resume | Space | A |
| Start over | R | Point at the button and pull the trigger |
| Leave | Esc or F9 | B |
| Recentre the screen | | X |

The controls hide after a few seconds. Move the mouse or point at the screen to see them again.

In the headset the opening plays on a flat cinema screen that stays in one place, so your head is always free to turn. The film's camera never moves your view. The screen is drawn once for each film frame and your own view draws only the cinema.

The opening is silent unless you supply a recording. Put `intro.ogg`, `intro.mp3` or `intro.wav` in a folder named `opening` in the `SpringfieldTownPC` user folder, or in the folder you pass with `--media`. It must start on the first frame. The film lasts about 78.6 seconds and follows the sound. Keep the recording out of the repository.

Running from the project also supports the earlier `opening/soundtrack.wav` if its length matches the film within half a frame. A file named `intro` takes priority. Exported builds ignore the earlier filename.

The clouds are our own drawings. The town's sky, the opening and the cinema use the same picture. Change them in `tools/draw_clouds.py`, then run `python tools/draw_clouds.py`.

## Desktop

- Look with the mouse and walk with WASD. Shift runs. H hides the hints. Esc frees the pointer. Click the window to take it back.
- Hold Space or the right mouse button to aim. Release on a valid landing to travel. The number keys above the letters jump to the stops in the table.
- Hold the left mouse button to grab. Scroll for reach or to turn a held dial. F uses a held item. Q presses a button.
- At the table, hold C on the cloth behind the white ball. Hold the left button for the back hand. Move sideways to aim, draw back and stroke forward. Release both to reset the stance.
- Press E by the sedan to enter. Steer with A and D, accelerate with W and brake or reverse with S. Stop before using E to leave. R returns the car to the start.
- Tab shows the meters. F1 clears the sky. F2 brings rain, F3 a storm, F4 snow and F7 a hurricane. F5 switches day and night. F6 selects twilight. F8 toggles the nearest building’s district power.

## Headset

Use the house movement, turn and grip controls. With the right hand free, hold A to aim and release to travel. B cycles through the destinations and A confirms. At the sedan use left X to get in or out. Centre the left stick, then use it to drive. Right B resets the car while driving.

The PC profile requests the highest supported rate among 90, 80 and 72 Hz when the runtime allows it. Measure both eyes in the active headset mode. Measure the school from its hall, the playground and the commons stage, where it draws the most. Check the 7G lettering, manor glass, curb runoff and car controls at close range. Check head turns, controller reach, teleport fades, the pool stance and entry and exit comfort. A desktop run cannot assess these.

## What the town simulates

Every site has a supply meter, a sanitary connection, power and a route from roof to street drain. The original home uses its own gutters. Other roofs use their footprints and a delayed flow calculation. Nearby channels show the computed flow. The water balance continues at a distance. Supply, sewage and stormwater have separate ledgers.

At home, watch the gauge above the laundry sink as a shower ends. The blue needle shows rainfall in millimetres per hour. It drops to zero while the red needle still shows water coming down the gutters in litres per second. The green light goes out when the power fails. At the plant, look above the red wheel by the tanks for the same gauge with a larger runoff scale. On desktop, press Tab for exact figures at the nearest building.

Background buildings have closed exteriors. Their connections do not imply equipped rooms. The school has offices, a classroom, a music room, a cubby corridor and a commons wing with a stage and a kitchen. The houses along the street share their porches, roofs and trim with 742. The upper storeys and most of the estate and industrial works are scenery. The plant console is a lunch puzzle. There is one drivable car and no moving traffic.

## Local checks

Use the normal validation and unit tests. For a town check run the desktop Godot executable from the repository root with these arguments, replacing the last script and option for each row.

```
--headless --xr-mode off --path godot --fixed-fps 72 res://town/main.tscn -- --pc-detail --run-shot-script res://tests/town/travel/route.gd --route-pool
```

| Script under `res://tests/town/` | Option | Check |
| --- | --- | --- |
| `travel/route.gd` | `--route-pool` | Street clearances, jumps, walk and teleport through the doors and back, then a pool shot |
| `interact.gd` | `--walk-plant` | Simulated grips, console, plant walk, sedan and street furniture |
| `services.gd` | | Hookups, local outages, storm runoff and water balance |
| `play_intro.gd` | `--media "<empty folder outside the repository>"` | Starting, pausing, starting over, leaving and being refused, with everything put back. Needs a window, so leave out `--headless`. Without `--media` it skips the sound |
| `register.gd` | | Keypad, display limits, power loss, release, closing and reset |
| `shop.gd` | | Door bell and doors, till sounds, machine hum and power loss |
| `slush/check.gd` | | Vessel contact, mixing, metered volume, power loss and cut-off |
| `surfaces.gd` | `--spots "100,1.3,7;100,1.3,0" --radius 7` | Search nearby, front-facing triangles for overlap. Check each clear sample in motion. A blocked sample can still show from a different angle. |

Check the engine log for script errors as well as the final totals. Use a private folder outside the repository for local inspection captures. Never commit footage, game files, media or generated rooms.
