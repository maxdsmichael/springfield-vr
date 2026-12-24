# Audio and Show Clip Cues

How sound effects, music, and show-dialogue easter eggs work in Springfield VR without committing copyrighted media to the repository.

## 1. Built-in Sound Effects (`godot/sounds/`)

- Use a recording of the real object under CC0 or CC BY 4.0. List it in [the sound index](../godot/sounds/README.md) and credit its creator, source and licence in [CREDITS.md](../godot/sounds/CREDITS.md). Only electronic tones such as dial tones or beeps may be synthesized.
- **Headroom rule:** No sound file may peak above `-1.0 dBFS` (`tools/test_tools.py::AudioQuality`). Keep clean dynamic headroom so spatial 3D mixing and wall muffling (`godot/lib/sound_walls.gd`) never clip on the Quest 3 speakers.

## 2. Show Clips

Many things answer you with a short moment from the show. The moments come from your own episodes. None of them are in this project. Without them, everything still works and makes its usual sound.

### What Answers Now

You always start it. First comes the real sound of the thing, then the voice. Each time you hear the next moment. For a thing you touch, touch it again to stop it. Some things then stay quiet for a few minutes.

In the house:

- **Front door.** Ring the bell or knock. Somebody answers from inside. Ring five times quickly and the bell gets stuck.
- **Phones.** Pick up the kitchen, TV room or bedside phone, or press a number. Dial 911 for the police.
- **Toaster.** Push the lever down with no bread in it.
- **Microwave.** Give it a longer time. Now and then somebody waits beside it.
- **Bottles and cans.** Opening a single bottle gives just the pop. Open three within two minutes for a song. Try a toast or empty the pack.
- **Record player.** There is one more record, on a stand of its own.
- **Piano.** Shut the sheet music and open it again, or press Play. The [songbook](songbooks.md) explains how to prepare the voices on the bench from your own episode.
- **Fireplace.** Light a new fire.
- **Rumpus room bear.** Hold it and squeeze the trigger. Hold it to your chest for a song.
- **Bedside clock.** Push the bar on top. The clock beeps twice, then the radio comes on. Push again to snooze.
- **Poster over Bart's bed.** Knock on it. Try it with the lights out too.
- **Lisa's saxophone and Maggie's pacifier.** Lift them to your mouth. The saxophone needs the trigger.
- **Shower.** Flush a toilet in the house. Somebody shouts from the shower of another bathroom.
- **Car radio.** Tune it to one of the three stations.
- **Rake.** Tread on its head when it lies on the ground.
- **Barbecue.** Light it, or drop its lid.
- **Treehouse.** Knock on its boards from outside.
- **Hammock.** Lie down in it. Get up to stop.
- **Lisa's globe.** Give it a good turn and let it come to rest.
- **Mobile over the crib.** Give it a long spin. Somebody sings when its own tune is over.
- **Fridge.** Open both doors wide by hand. Touch a door to stop.
- **Crooked spice rack.** Pick it up from the bench in the garage.

In the town on a PC:

- **The neighbours' doors and the mansion's.** Ring the bell. Try Milhouse's late at night too.
- **Kwik-E-Mart till.** Ring up a sale.
- **Kwik-E-Mart drink machine.** Fill a cup to the top.
- **School office microphone.** Take it and pull the trigger. The loudspeakers answer.
- **School office phone.** Pick it up. The calls are for the school.
- **School stage microphone.** Hold it to your mouth and keep the trigger pulled.
- **Saxophones in the school and the music shop.** Play them like Lisa's. Each has a moment of its own, then her solos.
- **Power plant.** Push your card into the punch clock. Use the desk in the control room. Open the can in the break room. Push a key on the vending machine there.
- **Moe's love tester.** Squeeze the grip and hold on until the lamps settle and the bell rings. Squeeze again to stop it.
- **Moe's telephone.** Pick it up from the bar, or press a number. It never rings by itself.
- **Church.** Lay a hand on the open book on the pulpit, or touch the hymn sheet at the organ.
- **Monument in the town square.** Lay a hand on one of its two tablets.
- **Shelter under the neighbours' lawn.** Pick up the little piece of comet.

Machines need power. A power cut stops them.

### How to Get the Clips

You need your own episodes as video files, with names like `S03E02`. You also need Python and [FFmpeg](https://ffmpeg.org/).

1. Put the episodes in one folder.
2. Open a terminal in the project folder. Run `python tools/setup.py` and give it that folder when it asks for your episodes.
3. For the PC, run `python tools/media.py clips --pc`. For the Quest, plug it in with a USB cable and run `python tools/media.py clips`.
4. Start the game again. It looks for clips only when it starts.

The tool finds each moment in your episodes by its sound and cuts it out. It tells you which episodes are missing. The things that need those skip that moment. Run the same command again when you have more episodes, or a newer version of this project. It cuts only what is new.

The clips stay on your devices. Please don't share them.

### More About Some of Them

The bedside phone uses the first folder with numbered Ogg files in this order.

1. `clips/parents-bedroom/phone` for the bedroom's own calls.
2. `clips/tv-room/phone` for the usual calls.
3. `clips/kitchen/phone` if only the wall phone has calls.

Each pickup plays the next available call. Use `#` and `*` to move forward and back through groups of ten. Dial `0` for the tenth call. With no clips, the receiver plays the dial tone. If the bedroom's own calls are not cut, it shares the files downstairs in place, without another transfer.

The calls were cut at many different times, so some files are louder than others. A phone plays them all about equally loud.

Each [pacifier cue](../rooms/maggies-room/clips.json) locates a complete pair of sounds. The two taps in [squeaky.gd](../godot/behaviours/squeaky.gd) follow that recording. Keep the cue order and tap timings together. Test with either episode by itself, both episodes and an empty media folder. The pair plays only at the mouth and stops when you lower or release the pacifier. A drop uses the usual surface sound.

### How a Cue Works

The project holds no sound from the show, only a cue for each clip in `rooms/<room>/clips.json`: the episode, the length and a fingerprint of about eight seconds of sound (Chromaprint, usually 43 numbers). Nobody can play a fingerprint back.

Places without a room of their own, such as [the church](../rooms/church/clips.json) and [the town square](../rooms/town-square/clips.json), have a folder with only a `clips.json`. The tools treat it like any other.

### Giving a Thing a Voice

[show_voice.gd](../godot/lib/show_voice.gd) does the work for a thing that talks. One voice plays one group of clips.

```gdscript
const ShowVoice := preload("res://lib/show_voice.gd")
var voice: ShowVoice

voice = ShowVoice.on(prop, "kitchen/toaster")   # in setup
voice.rest = 300.0                              # quiet for five minutes after the last clip

Sounds.play("toaster_down", at)                 # the real sound comes first
voice.say(0.4)                                  # the voice 0.4 s later
```

- `say` plays the next clip. It gives back `false` when there is none, or when it is too soon.
- `toggle` is for a thing you touch. The first touch starts a clip, the next one stops it.
- `stop` fades out in a quarter of a second. Call `tidy` from the behaviour's own `tidy`.
- Set `powered` for a machine. Without power it is silent.
- `began` and `ended` tell when a clip starts and stops.
- Use `through` for a player you already have, and `shared` for many things alike, such as the bottles.
- The next clip is read ahead on a worker thread. Only one clip of a group is in memory.
- Two voices in one room do not talk at once. The newer one fades out the older one. Voices in other rooms, or more than 9 m away, talk on.

The tests have no episodes, so `has_clips` is `false` there and the thing must do what it always did. To test the voice, lend it a file from `godot/tests/media` with `voice.lend([...])`.

### Making a New Cue

1. Point `episodes` in `local.json` at your folder of episode videos (`python tools/setup.py`).
2. Generate and self-verify the cue:

```bash
python tools/media.py cue S02E08 4:31.5 18 "Bart's dare announcement"
```

`media.py cue` fingerprints the 8-second window at `4:31.5`, immediately scans the whole episode to confirm it locks onto the exact timestamp within `0.4 s`, warns if a second spot in the episode sounds dangerously similar, and prints the JSON line to paste into `rooms/<room>/clips.json`.

Two fields say how the clip is finished:

- `"fade": 0.05` is the fade at the end, in seconds. Use more where music goes on. A cue with this field also gets a fade in of 0.01 s and the same loudness as the others (-20 LUFS, by one change of volume, never by compression).
- `"voice": true` takes only the centre channel, where the speech is. Add `--voice` to the command for this. Use it for somebody who speaks, not for songs or broadcasts. An episode without a centre channel gives the whole mix.

Older cues have neither field. They are cut exactly as before.

Listen to the end of the new clip. A length that is a little short loses the last word, and no check notices that. Add 0.3 s and cut it again.

### Checking Cues Before Opening a PR

- **Without episode files (every builder):** `python tools/validate.py` checks every `rooms/*/clips.json` offline—verifying episode codes (`S01E03`), duration bounds (`0.5..120 s`), non-empty notes, non-degenerate ~8 s Chromaprint byte lengths (`35..55` `uint32`s), and duplicate fingerprints.
- **With episode files:** Run `python tools/media.py verify` (or `python tools/media.py verify tv-room`) to confirm every cue resolves cleanly with a strong margin.

### Installing Cut Clips, Episodes, and Music

- **Onto a Quest 3 over USB:**
  ```bash
  python tools/media.py episodes --per-season 2
  python tools/media.py music "My Album"
  python tools/media.py clips
  ```
- **Onto your local PC (for PC VR or desktop dev without a Quest plugged in):**
  Add `--pc` to install into the game's own folder, `%APPDATA%\SpringfieldTownPC` on Windows:
  ```bash
  python tools/media.py episodes --pc S03E02
  python tools/media.py music --pc "My Album"
  python tools/media.py clips --pc
  ```
