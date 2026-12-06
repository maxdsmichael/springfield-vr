# Springfield VR

Walk around the Simpson family's house in VR, drawn the way the classic show looks: flat colours and ink outlines. You can switch on the TV and flip through your own episodes, or take a record out of its sleeve and play it on the record player.

It runs standalone on a Meta Quest 3, or on a PC with a VR headset. Built with [Godot](https://godotengine.org) and [Godot XR Tools](https://github.com/GodotVR/godot-xr-tools).

<p align="center">
  <img src="rooms/tv-room/shots/1-couch-to-tv.png" width="49%" alt="The TV room seen from the couch: the TV with rabbit ears, a plant, and the stereo shelf under the window">
  <img src="rooms/tv-room/shots/2-tv-to-couch.png" width="49%" alt="The TV room seen from the TV: the couch, the floor lamp and the picture above the couch">
</p>

<p align="center"><em>The TV room as the build's check renders draw it. In the app, the props wear their textures from your copy of the game.</em></p>

> **Unofficial fan project.** Not affiliated with or endorsed by Fox, Disney, Gracie Films or Electronic Arts. *The Simpsons* and everything in it belong to their owners. This project is free, will stay free, and asks for nothing in return.
>
> **This repo contains no game files and no episodes.** The house is built on your computer from **your own copy** of *The Simpsons Game* (2007). The TV and record player play **your own** media files. See [docs/game-files.md](docs/game-files.md).

## Goals

- **Everything works.** The bar is *Half-Life: Alyx*. If something looks like you could pick it up, open it or switch it on, you should be able to, and it should feel right in your hands.
- **The show's house, at real size.** The classic look of seasons 3 to 8, laid out like the show's floor plan and built at the size of a real house, so it feels like standing in it.
- **Easter eggs, but not too many.** You find them by doing ordinary things: picking up the phone, opening a drawer, looking under the couch. A few per room, each one something the family has in the show, kept where they would keep it. Not a house covered in references.
- **Nothing copyrighted in the repo.** Everything contributed is your own work, or under a licence that allows it (CC BY or CC0). Anything from the show or the game comes from the player's own copy.
- **Comfortable on a Quest 3.** Standalone, at a steady frame rate, and easy to spend an hour in.
- **Free forever.**

## Status

- **TV room:** done, with a working TV, record player, phone and light switch.
- **Kitchen:** first pass. The fridge and cupboards open, and the small things can be picked up and thrown.
- **Every other room of the house:** a shell. The walls, floors and openings are built, so you can walk the whole ground floor. Nothing is in them yet.

The rest of the house, the yards, and then more of Springfield are in [ROADMAP.md](ROADMAP.md), with what each room is waiting on. Contributions are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md).

## What you need

- Your own copy of *The Simpsons Game* (2007) and the house exported from it (see [docs/game-files.md](docs/game-files.md))
- [Python](https://www.python.org) 3.10 or newer, with Pillow (`pip install pillow`)
- [Blender](https://www.blender.org) 4.2 or newer
- [Godot](https://godotengine.org/download) 4.7
- For the Quest: Godot's Android export setup ([guide](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html)) and `adb`

## Quick start

```
git clone https://github.com/maxdsmichael/springfield-vr
cd springfield-vr
python tools/get_addons.py      # downloads Godot XR Tools and the OpenXR vendor plugin
python tools/setup.py           # asks where your game files, Blender and Godot are
python tools/build.py           # builds the house from your game files
```

Then open `godot/project.godot` in Godot:

- **PC VR:** press Play with your headset connected (SteamVR or Meta Link).
- **Quest:** use Project → Export → Quest. Plug in the headset and install with `adb install out/springfield-vr.apk`.

### Your episodes and music

```
python tools/media.py episodes S03E02 S05E10     # converts and copies these episodes to the Quest
python tools/media.py music "Album Folder Name"  # copies one album
```

The episode and music folders are set with `tools/setup.py`. On a PC, the app reads them from its user folder instead (on Windows that's `%APPDATA%\Godot\app_userdata\Springfield VR\episodes` and `...\music`). The TV wants episode files named like `S03E02`.

## Controls

| | |
|---|---|
| Left stick | walk |
| Right stick | turn (snap or smooth, see settings) |
| Left menu button | settings (point with the right hand, pull the trigger) |
| Hold Y for one second | back to the start |
| Grip or trigger | take hold of things: knobs, records, the lid, the tone arm |
| Fingertip | push buttons |

If you seem too tall or too short, open settings and choose **Find my floor**. The proper fix is the floor level in the Quest's own boundary settings.

## How it fits together

```
your game files ─▶ tools/build.py (Blender) ─▶ godot/generated/ ─▶ Godot app ─▶ Quest or PC
                         ▲
               rooms/<room>/spec.json  (the source of truth for each room)
```

Every room is a JSON spec: its size, walls, openings, colours, and which props go where. The build cuts each prop out of the game's house, resizes it to real-world size and places it in a clean new shell. Nobody edits the generated files by hand. See [docs/architecture.md](docs/architecture.md) and [docs/room-spec.md](docs/room-spec.md).

| Folder | What's in it |
|---|---|
| `rooms/` | one folder per room: `spec.json`, its design sheet, approved comparison shots, redrawn textures |
| `models/` | freely licensed models used by rooms, with their credits in `models.json` |
| `tools/` | the build pipeline (Python, and Blender scripts in `tools/blender`) |
| `godot/` | the app: `main.gd`, the player, the house loader, and prop behaviours in `godot/behaviours` |
| `docs/` | how everything works, the style guide and the project's decisions |

## Credits and licence

The code and docs written for this project are [MIT](LICENSE). That doesn't cover *The Simpsons*, the game files or media you supply, or the third-party models and software in [CREDITS.md](CREDITS.md), which keep their own licences.
