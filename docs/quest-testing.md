# Checking a Quest 3 release

Use the Quest export preset, your own signing key and **Export With Debug** cleared. Keep the APK and every furnished build on your own devices. Run the same tour before and after a runtime change. Keep the headset still and unworn during the automated tour. The app moves the viewpoint by itself.

## First visit

1. Launch normally. On the first visit, wait for the porch and Controls. Check the bell, door and panel from a comfortable standing height. Point with the right hand and select **Start exploring**. Open **Left Menu → Controls** to replay the guide.
2. Check stick motion stops while the panel is open. In **Comfort**, switch between snap and smooth turning. Check the speed arrows work only in Smooth. Start a floor check and switch to House to cancel it. Change a setting, close the panel and relaunch. The setting should persist and the welcome should stay closed. Hold Y for one second and check the porch has clear foot space.
3. Try a slow head turn, both hands on a prop, a dropped item, a fully opened drawer and a return through a doorway. Compare hand and object knocks on different surfaces. Close a door between you and the TV. Check the voice location, level and muffling. Try **House → Tidy the house**. Click the same spot twice to cancel. Confirm once on the other side, then check **Return to porch** leaves moved objects in place.

## Automated tour

Connect by USB, authorize adb and check `adb devices`. Use the default server on port 5037. Install in place with `adb install -r out/springfield-vr.apk` if that is your local export path. If signing keys differ, stop and check the key. Uninstalling can erase the player's media.

The app folder is `/sdcard/Android/data/org.springfieldvr.app/files/`. Check for existing markers and save any previous `bench.log` you need. An empty file named `bench` in that folder triggers the house tour **on every launch**. Put the word `weather` in it to add rain, storms, snow and blowing leaves. For a TV comparison, repeat with an empty `episodes/autostart` file and your own converted video.

With the app closed and the markers in place, launch from the headset or use the commands below. The proximity override is only for an unattended tour.

```sh
adb shell am broadcast -a com.oculus.vrpowermanager.prox_close
adb shell monkey -p org.springfieldvr.app -c android.intent.category.LAUNCHER 1
adb shell cat /sdcard/Android/data/org.springfieldvr.app/files/bench.log
```

Wait for **BENCH done**. Save the log locally. **Even on failure**, close the app, remove the markers you created and restore proximity sensing. Leave any pre-existing files alone.

```sh
adb shell am force-stop org.springfieldvr.app
adb shell rm -f /sdcard/Android/data/org.springfieldvr.app/files/bench
adb shell rm -f /sdcard/Android/data/org.springfieldvr.app/files/episodes/autostart
adb shell am broadcast -a com.oculus.vrpowermanager.automation_disable
```

Check the next launch goes to the porch. Keep personal filenames and tracking details out of public reports.

## Reading the numbers

- Check **BENCH level** for the actual refresh rate, eye target and scale. **BENCH video** reports dimensions and play position without the filename. Confirm the position advances and `defaults=false` when testing personal media.
- At 72 Hz one refresh takes 13.89 ms. The tour counts an app interval above 1.5 refreshes (20.83 ms) as one late frame. A total of 72.0 FPS can still include spikes. These are application timings. Compositor drops and discomfort require separate checks.
- Report measured seconds, frame count, average FPS, worst interval, late count and the affected steps. Report the first half-second of stationary views separately via `arrive_ms`. Walks include their transitions. Weather gets its own total. A GPU counter of zero means unavailable.
- Repeat a close result with the same settings, workload and video. Check the TV view, stairs, running taps, spill, mirrors and yard. Keep the 72 Hz target and report regressions before merging. Never judge headset comfort from a desktop run.
