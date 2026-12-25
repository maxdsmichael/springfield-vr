# Santa’s Route

Use the [PC town](town-pc.md) with its usual built rooms. On Mac, open **Santa’s Route.command**. From a shell use `python tools/play_town.py --desktop --christmas`. On a PC with OpenXR running, use `python tools/play_town.py --vr --christmas`. Add `--check` to check the town files. Launching the town without `--christmas` leaves the outing unloaded.

Mayor Quimby promised a present under every tree. Now he needs Homer to deliver six of them. Choose **Okay, but only if I keep the suit.** or **Later**. You can dress for the job, walk to number 744 and drive the pink sedan across town. There's no timer. Go in any order, take a detour, or do the whole thing on foot.

| Action | Desktop | PC VR |
| --- | --- | --- |
| Get the phone out or put it away | P with empty hands. Esc or a click outside puts it away too. | Click either thumbstick with empty hands. Tap the screen with the opposite index finger. |
| Review older texts | Drag the conversation or use the mouse wheel or trackpad. | Drag with the opposite index finger. |
| Pick a destination | Click a street in a message or a place in **Stops**, then **Go**. | Tap the street or stop, then tap **Go**. |
| Drive | Stand beside the front left door and press E. Drive with WASD, stop and press E to leave. | Open the driver’s door by hand or press X beside it. Centre the left stick, then drive with it. Stop and press X to leave. |
| Open the trunk | Stand close behind the parked sedan. Click the gold handle above the plate. | Squeeze the gold handle with either hand. |
| Pick a gift | Aim at the box and hold the left mouse button as you walk. Scroll to adjust your reach. | Check the name tag. Hold the trigger to carry, or click grip to latch. You can steady a gift with your second hand. |
| Hand it over | Move the box over the person’s open hand and release the mouse button. | Release the trigger over their palm, or click grip again if latched. |

## SpringBell

Tap Mayor Quimby’s banner to open the conversation. Swipe up or wait to dismiss it. A number on Messages and a blue dot beside his name show that you still have an unread text. On a headset, click a thumbstick to check the phone when you feel the buzz.

Send **Okay, but only if I keep the suit.** to take the job and put on the suit. **Later** puts the phone away and leaves the invitation in Messages. After the tax refund joke, let Homer finish typing and tap the blue send arrow. The mayor sends **744 Evergreen Terrace**. Tap it to preview the walk, then tap **Go** to use that destination. Back returns to the conversation without changing your route.

The tags match the six people you meet. Ned Flanders is next door, Rev. Lovejoy is at First Church and Lenny is at the security gate on the north side of Summit Drive. Look for the red bow below the yellow Christmas arch. Lenny meets you outside. Walk through the gate to reach Sector 7G. Lisa, Moe and Apu wait outside the school, tavern and Kwik-E-Mart.

The round button below the glass opens the apps. The left chevron goes back, and the down chevron puts the phone away. The corner clock follows town time. The wallpaper changes from day through sunset to night.

- **Messages** lists people who have texted you, newest first. Incoming messages stay on the left and yours stay on the right. Scroll back to reread a line. Replies arrive even if you switch apps or pocket the phone. Completed addresses stay in the thread with a check.
- **Stops** lists the suggested drive from Ned to Apu, Lenny, Moe, Lisa and Reverend Lovejoy. Choose any remaining stop to preview it in Maps. Tap **Go** to change destinations. Completed stops show a check. After the last delivery you can review each visit.
- **Maps** marks the player, parked sedan, house numbers and streets. Close to a house, follow the dotted path on foot. Tap **mi** or **km** in Maps or Find Car to change units. On the vent, tap the round speed reading. SpringBell remembers this choice between visits. Imperial matches the sedan’s speedometer.
- **Weather** shows local conditions and active warnings. Tap the banner for details, swipe it up or let it slide away. The Weather icon on the mounted map lets you reopen the warning. **Back to Maps** returns to the same route.
- **Find Car** shows the pink sedan and distance back to its trunk.
- **Wardrobe** changes the Santa outfit. The option to end an unfinished route asks for confirmation.

The home screen offers Messages, Weather and Find Car before you accept. The other three apps appear when you agree to help.

## In the car

The dashboard stays clear of pop-up directions. Open the driving guide for controls. The front door swings as you get in and out. If you’re already holding it, you control the swing. The driver gets out on the left when there’s room. A blocked exit makes the game check for another clear place to stand.

On desktop your free hands ride the rim as it turns. In VR you can take the wheel or use the stick. Try the ignition key, gear lever, visor remote, air vent, glove box and radio while parked.

- Twist **WIPERS** below **WASH** or hold it and scroll with the mouse. **AUTO** waits through flurries and speeds up in a blizzard. **LOW** and **HIGH** run steadily. **OFF** finishes the current sweep and parks the blades. **WASH** sprays the glass, runs twice and returns to your setting.
- With the ignition on, turn **HEAT** toward red. The **MODE** dial sweeps from face vents through face and feet, floor, floor and windshield, to windshield defrost. The last two settings send half or all of the heated air to the windscreen. **AIR** adjusts the vents independently.
- Switch the headlights on as the sun sets. Watch the instruments light up.
- On a keyboard, use **,** and **.** for the left and right indicators. Tap the same key to cancel, or straighten after a turn.
- When parked, push the red triangle below the radio or press **V**. The switch, both dash arrows and the exterior lamps flash together. The hazards keep working after you get out. Press again when you're ready to leave.

When you stand close to a parked family car, the glass can reflect your clothes and a gift in your hands. This uses a single 256 × 256 portrait shared between the cars, capped at 18 updates per second. It sleeps while you’re seated or out of range. It needs a working house mirror for the avatar parts.

The phone clips to the left air vent while you drive an active route. The map follows your heading while driving. The blue line runs down the road centre and the dots lead from the kerb to the person. The next turn shows its distance and street, with a second arrow for the turn after that. If you miss a turn the phone finds a route from the new street. The map returns to north up on foot.

## Glass and airflow

The live weather and car systems own this effect. The phone warning and radio cannot write to the glass. The recorded player moves the dashboard controls in the same way as a driver.

- The mode dial in `lib/car_dashboard.gd` has five detents. The last two select a windshield share of 0.5 or 1.0.
- The cabin has air of its own (`lib/climate/cabin.gd`). It reads the ignition, the two dials, the doors, the driver and the weather. Mist and frost on the inside of each pane are what that air leaves there. `lib/car_wash.gd` only draws them.
- Snow that lands on the screen lies while the glass is below freezing and melts when the heater has warmed it.
- The houses and the town's buildings work the same way: `lib/climate/house_air.gd` and `lib/climate/town_air.gd`. A warm home frosts its windows in the blizzard. A warehouse with no heating takes only a thin scatter.
- [Heat, damp and frost](climate.md) has the rules, the real timings and the list of unheated buildings.
- On the drive Homer's three turns keep his screen clear. Left alone it would frost at the rim 43 seconds after the storm arrives. House windows start to frost about half a minute after it arrives.
- A scene that begins in the middle of an evening calls `weather.climate.finish()` for the air and `cabin.settle()` for a car that is already warm.

## The two holiday presets

When KUDD or KBBL has no personal programming, the Christmas route looks in the local media folder under `christmas/` for the corresponding recording. In an editor checkout you can also put them under `media/christmas/` at the root. These are real performances from *Christmas With the Chorus* by the U.S. Army Band and Chorus. The source pages identify their U.S. public-domain status. Keep the files out of Git.

- KUDD uses [Joy to the World](https://commons.wikimedia.org/wiki/File:Joy_To_The_World.ogg) as `joy.ogg`.
- KBBL uses [Angels We Have Heard on High](https://commons.wikimedia.org/wiki/File:U.S._Army_Band_-_Angels_We_Have_Heard_on_High.ogg) as `angels.ogg`.

After the fourth delivery, tune to KBBL at 102.5 FM before pulling away. The storm waits while you play pool or sit in the parked car. SpringBell warns you just after you pull away, or about 55 metres from the stop if you walk. The next turn stays visible below the banner. About six seconds later the weather changes, even if you never open the warning. Manual weather choices still take precedence. The car’s heater and airflow settings are up to you. The radio waits another seven seconds. If your local library contains the existing [clock-radio cue 6](../rooms/parents-bedroom/clips.json), the DJ breaks in once and the volume comes back up when the report ends. For a longer local report with the reply and laugh, put the cut in `clips/christmas/radio/6.wav` in your media folder. The car uses it in preference to the bedroom cue. The tax refund reaction uses `clips/christmas/reaction/1.wav`. Missing clips leave these moments quiet. The scripted recording skips both voice clips and checks the two exact recordings before pressing their presets.

## On foot

Park before taking a gift. Lift the lid and read the tags on the boxes resting on the trunk floor. On desktop the hand reaches further for the back row, then draws the box closer. On foot, the pink car icon marks where you parked. The trunk lid closes as you walk away. Each person takes only their own gift. Dropping one early or offering it to someone else puts it back in the trunk. Wait a moment to hear their reply in a speech bubble. Check the phone for things to try nearby. The suit switch is in **Wardrobe**. Check a bathroom mirror at 742 for the full outfit.

Look back at your prints in the snow. They fill with new snow and clear as the path melts or gets shovelled.

The first delivery starts the afternoon clock. As presents reach their owners the sun sinks, street lamps come on and Christmas lights glow. The clock pauses in the menu. Set the time yourself to take over. Replaying the route resets the clock to afternoon.

## Optional stars

Each activity counts once, after its gift arrives. Come back for missed stars after the last delivery. Tap the completed stops in **Stops** for clues.

| Stop | Gift | Try this |
| --- | --- | --- |
| Next door at 744 | Cocoa mix | Pick up a cocoa mug in the parlour. |
| First Church | Sheet music for Rev. Lovejoy | Play a note on the pipe organ. Use O at the bench on desktop. |
| Springfield Elementary | Sax reeds for Lisa | Lift the glass on the changeable sign. |
| Moe’s Tavern | Cue chalk for Moe | Take a shot on the pool table. |
| Power plant | Donuts for Lenny | Follow the yellow line to 7G and turn a puzzle dial. |
| Kwik-E-Mart | A scarf for Apu | Enter a price in cents at the till and press CASH. |

The trip saves locally in `user://santa-route-v1.json` in the town profile. It remembers the invitation, gifts, stars, destination, conversation history, unread texts, reply times and outfit. Each visit starts back at 742. In **Wardrobe**, **End route** asks before clearing an unfinished list. After the sixth gift, answer the last text in **Messages**. Choose **Deliver again** in **Wardrobe** when you want a fresh list.

## Local cast

The project uses the current Character Studio previews. Copy the Studio’s local `media/models/homer_studio.glb` into the same relative location here. The optional head is adapted from [Homer Simpson Fan Art Sculpt by johnlabrada3D](https://sketchfab.com/3d-models/homer-simpson-fan-art-sculpt-28747276e0cb44a49ca6b1e6a8246d53) under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Studio reduces the mesh and restores the paint. The costume fits the head to the tracked mirror view and shades the lip. Without the local file the suit uses the existing mirror face.

To refresh the six visitors, including three local fittings made with the adult rig, set `CREATOR` to the root of an imported Character Studio checkout. From this tree, use the configured Godot executable in place of `godot` if needed.

```sh
mkdir -p godot/media/guests
godot --headless --xr-mode off --path "$CREATOR/godot" --script "$PWD/tools/holiday_guests.gd" -- "$PWD/godot/media/guests"
```

The exporter uses the creator’s dressed meshes and two coarser versions. Only visual nodes are copied. It does not edit the creator's scripts, wardrobe or saved residents. A snowman with an open mitten stands in for any missing local guest. Keep all private art, baked scenes and review pictures out of Git.

## Winter outfits

The Santa hat, pointed beard and fur collar follow the supplied winter model sheet. The beard rests against the chin and flexes over the coat on a nod. The hat tip swings when you turn. The painted head blinks and glances at the outfit. As you reach for a door the shoulder advances, the coat turns and the elbow compresses the modeled sleeve folds. The car glass and room mirrors use the same arm pose. Check the mirror in the half bath at 742. Lisa’s fluted knit cap follows her hair, with a pom, a two-button coat and mittens. Ned wears a scarf over a wool jacket. Lenny keeps his purple suspenders over a sweater. Lovejoy wears a lined robe with a shirt and tie. Nearby guests look between you and the gift. The head and eyes rest beyond the close view. The local guest exporter keeps these changes separate from the Character Studio wardrobe.

## Play the whole outing

Run from the project root using an imported town and the local guest scenes. Substitute the path to your Godot executable if needed.

```sh
godot --xr-mode off --fixed-fps 36 --path godot res://town/main.tscn -- --pc-detail --christmas --run-shot-script res://tests/town/santa_longplay.gd
```

This desktop run starts a fresh in-memory round. It uses simulated head and hand poses, replies to the texts, opens their actual addresses in Maps, takes each labelled box and releases it over a waiting palm. The driver uses the left door and drives every stretch of road. From the Kwik-E-Mart the car goes north on Industrial Way to Summit Drive. After visiting the plant it continues east to Foundry Road and turns south toward Moe’s. He glances at SpringBell’s warning, then lets the banner slide away. Once the storm hits, the left hand steers while the right turns up the heat and selects defrost. Both hands return to the wheel before the bulletin. A second, smaller turn takes the temperature to hot. There are short cuts between the street and the activities. The route starts in daylight, heads west at sunset and ends at the church after dark. Homer replies to Marge from outside the church.

The longer route brushes the sedan’s windshield before the first drive. After the handoff at the gate it visits security, works the three dials in Sector 7G and climbs to the office. The accelerated clock holds on the walk to the console so the next drive still catches sunset. The climate continues to run. To use the short console visit instead, change the script to `res://tests/town/santa_play.gd`.

Keep the fixed rate so every frame has two physics steps. Add `--rehearse` after the script path to shorten pauses and foot travel during tests. Add `--uhd` to render at 3840 × 2160 with larger phone and dialogue textures even on a smaller display. The script prints chapter frames and stops if a grip, handoff, drive, arrival or star fails. It never reads or writes the player’s route.

## Local checks

```sh
godot --headless --xr-mode off --path godot --script res://tests/town/vehicle/check.gd
godot --headless --xr-mode off --path godot --fixed-fps 72 --script res://tests/town/vehicle/wheel_skin.gd
godot --headless --xr-mode off --path godot --fixed-fps 72 --script res://tests/town/vehicle/hazards.gd
godot --headless --xr-mode off --path godot --fixed-fps 72 --script res://tests/town/vehicle/heater.gd
godot --headless --xr-mode off --path godot --fixed-fps 72 --script res://tests/town/vehicle/demister.gd
godot --headless --xr-mode off --path godot --script res://tests/town/vehicle/car_snow.gd
godot --headless --xr-mode off --path godot --script res://tests/climate/physics.gd
godot --headless --xr-mode off --path godot --quit-after 300000 res://tests/test_house.tscn -- --media tests/media --room climate
godot --headless --xr-mode off --path godot --fixed-fps 72 res://town/main.tscn -- --pc-detail --run-shot-script res://tests/town/climate.gd
godot --headless --xr-mode off --path godot --fixed-fps 36 --script res://tests/town/vehicle/cabin_heat.gd -- --pc-detail
godot --headless --xr-mode off --path godot --fixed-fps 72 --script res://tests/town/vehicle/wipers.gd -- --pc-detail
godot --headless --xr-mode off --path godot --fixed-fps 72 --script res://tests/town/vehicle/window_reflection.gd -- --pc-detail
godot --headless --xr-mode off --path godot --fixed-fps 72 --script res://tests/town/snow_steps.gd
godot --headless --xr-mode off --path godot --fixed-fps 72 --script res://tests/town/christmas_broadcast.gd
godot --headless --xr-mode off --path godot --script res://tests/town/works_site.gd
godot --headless --xr-mode off --path godot --script res://tests/town/exteriors/power_station.gd
godot --headless --xr-mode off --path godot --script res://tests/town/christmas_route.gd
godot --headless --xr-mode off --path godot --script res://tests/town/christmas_phone.gd
godot --headless --xr-mode off --max-fps 72 --path godot res://tests/town/christmas_parcels.tscn
godot --headless --xr-mode off --path godot --fixed-fps 72 -- --pc-detail --run-shot-script res://tests/town/christmas_costume.gd
godot --headless --xr-mode off --path godot --fixed-fps 72 res://town/main.tscn -- --pc-detail --christmas --run-shot-script res://tests/town/christmas.gd
```

The town test moves the player between stops and hands over all six boxes with the desktop grab controls. It checks wrong gifts, replies, activity signals, sunset, night lighting and replay. It uses a temporary round. For pictures run the town test in a desktop window, remove `--headless`, use the PC renderer and append `--views` with an existing local output folder. On a headset check thumbstick use with either hand, screen reach, road visibility, movement comfort and frame time.
