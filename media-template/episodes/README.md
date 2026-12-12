# Put Your Own Episodes on the TV

The TV in the TV room plays episodes from your own collection. Because the project cannot distribute copyrighted show episodes, the app ships only a plain-text Channel 1 setup card and three short Public Domain film clips (`godot/episodes/`, credited in `godot/episodes/CREDITS.md`) until you copy your own episodes over.

## 1. Point `local.json` at Your Episode Folder

Run setup once and enter the folder where your video files (`.mkv`, `.mp4`, `.avi`, or `.m4v`) live:

```bash
python tools/setup.py
```

Each filename just needs an `SxxExx` season/episode code anywhere in its name (for example `S03E12 Radio Bart.mkv` or `The.Simpsons.S04E09.Mr.Plow.mp4`).

## 2. Convert & Install Episodes

Godot plays **Ogg Theora (`.ogv`)**. `tools/media.py` converts your episodes to `480x360` Theora video and mono Vorbis audio (roughly 160 MB per typical episode, varying with content and duration). It caches conversions in `out/episodes/`, replaces stale or lower-resolution versions on the next sync and copies them into place:

### On a Quest 3 (plugged in over USB)

```bash
# Specific episodes:
python tools/media.py episodes S02E03 S03E12 S04E17

# Two random episodes from each of Seasons 1–9 (~800 MB):
python tools/media.py episodes --per-season 2

# Every episode of Seasons 1–9 (~9 GB):
python tools/media.py episodes --all
```

### On a Local PC (PC VR or desktop testing, no Quest needed)

Add `--pc` to copy converted `.ogv` files directly into Godot's local user data folder (`%APPDATA%\Godot\app_userdata\Springfield VR\episodes\` on Windows, `~/.local/share/godot/app_userdata/Springfield VR/episodes/` on Linux, or `~/Library/Application Support/Godot/app_userdata/Springfield VR/episodes/` on macOS):

```bash
python tools/media.py episodes --pc S02E03 S03E12
```

## 3. Where Episodes Start

While it installs episodes, `tools/media.py` also finds each one's opening by its sound (fingerprints in `tools/openings.json`, never audio) and copies a `starts.json` alongside them. The settings panel's **Episodes start** then picks where the TV starts an episode: **After the opening** (the default), **At the couch gag** (long gags like the circus play in full), or **With the opening**. An episode with a scene before its opening plays that scene first, then jumps over the opening. A one-off opening that still ends with the usual credits shot is skipped as well, and plays in full at the couch gag setting. Ones with no regular opening (most Halloween specials) start at the beginning.

To see where every episode's opening is, without installing anything:

```bash
python tools/media.py starts
```

It prints each episode's opening, couch gag and show start, and keeps them in `out/episodes/starts.json`.

Each episode also gets a glow track (`S03E02.glow`, a few tens of kB): the picture's average colour, twelve times a second. At night the TV's light on the room follows it: it jumps at a cut, goes blue-white on a bright shot and dims on a dark one. Episodes without one light the room a steady blue. To add tracks for episodes already on the headset, made from your own files (add `--pc` for a PC install):

```bash
python tools/media.py glow
```

## 4. Naming Custom `.ogv` Files Yourself

If you drop `.ogv` files directly into the `episodes/` folder, name them `S<season>E<episode> <Optional Title>.ogv`:

- `S02E03 Treehouse of Horror.ogv` -> the readout on top of the TV displays **`SEASON 2`** / **`TREEHOUSE OF HORROR`**.
- The top TV knob cycles **Seasons**; the bottom TV knob (and the couch remote's yellow `CH ▲` / `CH ▼` buttons) cycles **Episodes**.
