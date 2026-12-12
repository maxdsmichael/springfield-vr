# Audio and Show Clip Cues

How sound effects, music, and show-dialogue easter eggs work in Springfield VR without committing copyrighted media to the repository.

## 1. Built-in Sound Effects (`godot/sounds/`)

- **License & credits:** Every `.wav` or `.ogg` in `godot/sounds/` must be CC0 or CC BY 4.0 and listed in `godot/sounds/README.md` (checked by `tools/test_tools.py`), or synthesized locally by a script in `tools/sounds/` or `tools/make_sounds.py`.
- **Headroom rule:** No sound file may peak above `-1.0 dBFS` (`tools/test_tools.py::AudioQuality`). Keep clean dynamic headroom so spatial 3D mixing and wall muffling (`godot/lib/sound_walls.gd`) never clip on the Quest 3 speakers.

## 2. Show Clip Cues (`rooms/<room>/clips.json`)

Some props play short clips from *The Simpsons* when the player has their own episode files: the TV room desk phone plays lines, and Lisa's saxophone plays her solos from the opening (one per blow, `rooms/lisas-room/clips.json`). Without the files they fall back to their own sounds. The repository **never** holds show audio. Instead, `rooms/<room>/clips.json` stores **Chromaprint audio-fingerprint cues** (~8 seconds of 32-bit perceptual sub-band hashes, `43` integers).

A Chromaprint fingerprint cannot be turned back into audio; it only locates the start timestamp inside the player's own video file, regardless of DVD/Blu-ray/PAL intro timing differences.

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
