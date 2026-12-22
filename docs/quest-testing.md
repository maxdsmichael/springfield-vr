# Checking a Quest 3 release

Use the Quest export preset, your own signing key and **Export With Debug** cleared. Keep the APK and every furnished build on your own devices. Run the same tour before and after a runtime change. Keep the headset still and unworn during the automated tour. The app moves the viewpoint by itself.

## First visit

1. Launch normally. On the first visit, wait for the porch and Controls. Check the bell, door and panel from a comfortable standing height. Point with the right hand and select **Start exploring**. Open **Left Menu → Controls** to replay the guide.
2. Check stick motion stops while the panel is open. In **Comfort**, switch between snap and smooth turning. Check the speed arrows work only in Smooth. Start a floor check and switch to House to cancel it. Change a setting, close the panel and relaunch. The setting should persist and the welcome should stay closed. Hold Y for one second and check the porch has clear foot space.
3. Try a slow head turn, both hands on a prop, a dropped item, a fully opened drawer and a return through a doorway. Compare hand and object knocks on different surfaces. Close a door between you and the TV. Check the voice location, level and muffling. Try **House → Tidy the house**. Click the same spot twice to cancel. Confirm once on the other side, then check **Return to porch** leaves moved objects in place.
4. When both destinations are built, choose **House → Start at Moe's**. Check that you stay in the house until you quit and reopen the app. Check the pool table and **Return to entry**. Choose **Start at 742** and relaunch to return home. Each launch loads one location. A tour uses the house regardless of this preference unless you also select a different destination with a marker.

## Recording a walk

Quest saves a local one-second summary in `logs/perf_latest.log` inside the app files folder. The last eight dated sessions sit beside it. Match the device clock to the recording. Compare room, weather, menu, eye target, draw count, FPS, worst interval and the count at or above 18.5 ms (`late`). Hiding Dev stats keeps the summary running. A recording can cost time and its frame rate can differ from the app's. The app log cannot measure compositor repeats.

When a second has a late frame, `late72` counts intervals over 20.83 ms, the same threshold as the 72 Hz tour. `worst_t` is the time of its longest interval in seconds since the app timer started. `near` names a recent action such as tuning the TV. It helps locate a moment in the recording. It cannot establish the cause by itself. `sound_us` is the peak time the sound walls took during that second. The clock marks the end of the sampling window.

The eye target (`rt`) is the requested size. For a live USB test also save `adb logcat -v threadtime -s VrApi:I` locally and filter by the game process ID (`adb shell pidof org.springfieldvr.app`). Another app can print its own line in the same second. Compare [Meta's scale factor](https://developers.meta.com/vr/documentation/unity/ts-logcat-stats/) (`SF`) with the requested 1.20. Look for falling scale, stale frames and long GPU times near the matching clock time. A one-second sample can miss a brief dip.

Files flush every four seconds and on pause. A forced stop can lose the last few seconds. The ordinary summary omits coordinates and media names. Explicit diagnostics can include them. Review any log before sharing. Running a benchmark leaves the walk log intact.

## Automated tour

Connect by USB, authorize adb and check `adb devices`. Use the default server on port 5037. Install in place with `adb install -r out/springfield-vr.apk` if that is your local export path. If signing keys differ, stop and check the key. Uninstalling can erase the player's media.

The app folder is `/sdcard/Android/data/org.springfieldvr.app/files/`. Check for existing markers and save any previous `bench.log` you need. An empty file named `bench` in that folder triggers the house tour **on every launch**. Put the word `weather` in it to add rain, storms, snow and blowing leaves. For a TV comparison, repeat with an empty `episodes/autostart` file and your own converted video.

To replay the difficult views, put `walkthrough base` in `bench`. It uses summer rain at night with the doors shut and lights off. It faces the house from the lawn, treehouse and patio and moves a pointer over the menu. Try `walkthrough unlimited base` to compare full interiors, unlimited prop ranges, four edge samples and dynamic foveation with the current defaults. Keep the same media and saved settings. The route compensates for a headset resting at an angle.

For a fridge check, put `fridge base` in `bench`. Keep video autostart off. Compare the same view with the doors shut, opening the lower door, both open, the freezer alone, and both shut again. The close view pops a bottle cap. The actions happen a second into each step, after the arrival frames.

Put `nursery base` in `bench` for Maggie's room. The tour looks in from the door, opens the seven drawers together and lifts the pacifier to the mouth. Check `BENCH nursery` for `drawers=7`, `held=true` and a positive beat count. With matching clips installed, `pairs` counts recordings started. With no clips it stays at zero and you should hear two soft rubber squeaks per pair.

Put `upstairs base` in `bench` to look into the hall drawer and both bedside tables, then lift the pink receiver, dial 5 and hang up. Look for one hall drawer and four bedside drawers open. The `BENCH upstairs` line reports the number of available calls. Expect `pickup=true`, `key=true` and `seated=true`. With a call installed in slot 5, expect `answered=true`. With that slot empty, the key should give a dial tone and `answered=false`.

Put `bathrooms base` in `bench` for the parents' vanity, running sink and a view 16 cm from the mirror. The last step flicks the red lever twice during a flush in the kids' bathroom. Check the four timing lines and look for `water=true mirror=true`, `close=true` and `flips=2 usa=true` on the `BENCH bathrooms` lines.

For the cost of room reflections, compare `bathrooms base dry` with `bathrooms base` in separate launches of the same release. Repeat with `base dry` and `base` for the house tour. Add a `moes` marker to repeat the last pair at the pool table. Check `BENCH acoustics` for the survey count and bypass state. The dry pass bypasses the reflection effects alone. Both runs still follow door motion and muffle sound through walls. Compare frame intervals and listen for audio breakup as well. The walk log’s `sound_us` covers script work only. The audio mixer runs separately.

Put `workbench base` in `bench` for a close look at the basement. The tour switches on the task lamp, pulls out the three drawers and tips the level in a tracked hand. Check `BENCH workbench` for `lit=true drawers=3 held=true` and bubble travel close to `-1.00..1.00`. Compare the workbench, tool drawers and spirit level frames separately. The ordinary house tour views the bench from across the room.

For a repeatable interaction check, put `interactions base` in `bench`. Leave `episodes/autostart` absent. The tour runs the kitchen tap and holds a glass under it. The other hand sweeps through the flow and turns the cold handle shut. Check that `BENCH stream` shows a positive `palm_frames` count and that `held`, `filled`, `turned` and `shut` are all true.

The Android export limits Godot's worker pool to two threads. Six repeated glass and tap tests on a Quest 3 went from 14 intervals over 20.83 ms to zero with that one change. The worst physics sample fell from 25.8 to 7.6 ms. Desktop keeps its normal thread count. When testing a different limit, repeat the two-handed step and check video startup as well. The pool also prepares TV episodes.

The same tour changes TV channels, inserts a tape, watches the grill flare at arm's length and changes the sky from the treehouse. Check that `BENCH video` reports playback after each tune and the flare is visible with sound playing. Compare like runs with the same episode files and Episode start setting. The burst of static gives a worker time to open the video and seek to the selected start. Check the speaker, picture and glow all follow the last channel when you turn a knob quickly. Ejecting a tape during the snow must leave the deck silent.

Use `base weather` for the full house and extra outdoor checks, including a walk towards the house, the view back from the treehouse and the patio flare. For a shorter check, `crossings base` starts in Bart's room and covers the doorways and stairs with all doors open. Walks include the jump from the preceding view. The `early` column counts how many late intervals fell in the first half-second of each walk. Run the full tour as well as the difficult views before changing a rendering default.

The last two house views cover the cars. In `sedan_bay` the hood rises a second into the view. In `wagon_gate` both cars have their hoods and cargo spaces open and the garage shutter is up. Compare the earlier `view_garage` step for the original view with everything shut.

Compare `water_taps` with `water_spill`. All the taps stay on while 1.5 litres spill in the kitchen. A lower peak physics time can still leave the spill active for longer. Look at late intervals across the whole step. In a manual check, leave a bath running, walk away, then return and put a hand in the stream. The level must keep rising with the plug closed. The stream should respond as soon as the hand enters.

For a night lighting check, set rain at twilight and watch the porch from the lawn. Move sideways and check that the glint moves on the wet ground while the light stays under the bulb. Turn off the lamp and check that both disappear. Look back from the treehouse and walk towards the windows. Water on the glass should stay visible as the rooms behind it change detail.

With the app closed and the markers in place, launch from the headset or use the commands below. The proximity override is only for an unattended tour.

```sh
adb shell am broadcast -a com.oculus.vrpowermanager.prox_close
adb shell am start -a android.intent.action.MAIN -c com.oculus.intent.category.VR -n org.springfieldvr.app/com.godot.game.GodotAppLauncher
adb shell pidof -s org.springfieldvr.app
```

Use the number from the last command in place of `PID` in `adb logcat --pid=PID -s godot:I VrApi:I`. Wait for **BENCH done**. Save the log locally. Check the process and tour because the shared copy of `bench.log` can still show the last run. **Even on failure**, close the app, remove only the markers you created and restore proximity sensing. Restore any saved log.

```sh
adb shell am force-stop org.springfieldvr.app
adb shell am broadcast -a com.oculus.vrpowermanager.automation_disable
```

For each marker you added, use `adb shell rm -f /sdcard/Android/data/org.springfieldvr.app/files/bench` with the matching name (`bench`, `moes` or `episodes/autostart`). Check the next launch goes to the saved destination. Keep personal filenames and tracking details out of public reports.

## Reading the numbers

- Check **BENCH level** for the actual refresh rate, eye target and scale. **BENCH video** reports dimensions and play position without the filename. Confirm the position advances and `defaults=false` when testing personal media.
- At 72 Hz one refresh takes 13.89 ms. The tour counts an app interval above 1.5 refreshes (20.83 ms) as one late frame. A total of 72.0 FPS can still include spikes. These are application timings. Compositor drops and discomfort require separate checks.
- Report measured seconds, frame count, average FPS, worst interval, late count and the affected steps. Report the first half-second of stationary views separately via `arrive_ms` (worst) and `arrive_drops` (count). Include these when checking how it feels to open a menu. Walks include their transitions. Weather gets its own total. A GPU counter of zero means unavailable.
- Repeat a close result with the same settings, workload and video. Check the TV view, stairs, running taps, spill, mirrors and yard. Keep the 72 Hz target and report regressions before merging. Never judge headset comfort from a desktop run.
