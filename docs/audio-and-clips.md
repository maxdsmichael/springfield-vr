# Audio and Show Clip Cues

How sound effects, music, and show-dialogue easter eggs work in Springfield VR without committing copyrighted media to the repository.

## 1. Built-in Sound Effects (`godot/sounds/`)

- Use a recording of the real object under CC0 or CC BY 4.0. List it in [the sound index](../godot/sounds/README.md) and credit its creator, source and licence in [CREDITS.md](../godot/sounds/CREDITS.md). Only electronic tones such as dial tones or beeps may be synthesized.
- **Headroom rule:** No sound file may peak above `-1.0 dBFS` (`tools/test_tools.py::AudioQuality`). Keep clean dynamic headroom so spatial 3D mixing and wall muffling (`godot/lib/sound_walls.gd`) never clip on the Quest 3 speakers.

## 2. Show Clip Cues (`rooms/<room>/clips.json`)

For the living-room piano, see [The singing bench](songbooks.md#the-singing-bench). This cue checks a second fingerprint near the end of the song so the performance stays in time with the keys.

The three phones, Lisa's saxophone and Maggie's pacifier can play short excerpts from your own episodes. Without matching files they use their built-in sounds. Only the matching information goes in `rooms/<room>/clips.json`. A cue holds about eight seconds of Chromaprint hashes, usually 43 integers. The audio stays on your devices.

The bedside phone uses the first folder with numbered Ogg files in this order.

1. `clips/parents-bedroom/phone` for an optional set of your own.
2. `clips/tv-room/phone` for the usual calls.
3. `clips/kitchen/phone` if only the wall phone has calls.

Each pickup plays the next available call. Use `#` and `*` to move forward and back through groups of ten. Dial `0` for the tenth call. With no clips, the receiver plays the dial tone. The bedroom shares files in place, so an existing downstairs installation works without another transfer.

Each [pacifier cue](../rooms/maggies-room/clips.json) locates a complete pair of sounds. The two taps in [squeaky.gd](../godot/behaviours/squeaky.gd) follow that recording. Keep the cue order and tap timings together. Test with either episode by itself, both episodes and an empty media folder. The pair plays only at the mouth and stops when you lower or release the pacifier. A drop uses the usual surface sound.

### Making a New Cue

1. Point `episodes` in `local.json` at your folder of episode videos (`python tools/setup.py`).
2. Generate and self-verify the cue:

```bash
python tools/media.py cue S02E08 4:31.5 18 "Bart's dare announcement"
```

`media.py cue` fingerprints the 8-second window at `4:31.5`, immediately scans the whole episode to confirm it locks onto the exact timestamp within `0.4 s`, warns if a second spot in the episode sounds dangerously similar, and prints the JSON line to paste into `rooms/<room>/clips.json`.

### Checking Cues Before Opening a PR

- **Without episode files (every builder):** `python tools/validate.py` checks every `rooms/*/clips.json` offline—verifying episode codes (`S01E03`), duration bounds (`0.5..120 s`), non-empty notes, non-degenerate ~8 s Chromaprint byte lengths (`35..55` `uint32`s), and duplicate fingerprints.
- **With episode files:** Run `python tools/media.py verify` (or `python tools/media.py verify tv-room`) to confirm every cue resolves cleanly with a strong margin.

### Installing Cut Clips, Episodes, and Music

- ** onto a Quest 3 over USB:**
  ```bash
  python tools/media.py episodes --per-season 2
  python tools/media.py music "My Album"
  python tools/media.py clips
  ```
- **Onto your local PC (for PC VR or desktop dev without a Quest plugged in):**
  Add `--pc` to install directly into Godot's local `app_userdata/Springfield VR/` folder:
  ```bash
  python tools/media.py episodes --pc S03E02
  python tools/media.py music --pc "My Album"
  python tools/media.py clips --pc
  ```
