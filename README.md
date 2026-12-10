# Springfield VR

Walk around the Simpson family's house in VR, drawn the way the classic show looks: flat colours and ink outlines. You can switch on the TV and flip through your own episodes, or take a record out of its sleeve and play it on the record player.

This is a source project for Quest 3 and PC VR. Choose your own PS3 game folder or ZIP and build the furnished rooms on your computer. You can also try the practice room or contribute a room design without owning the game. [Quick start](#quick-start)

<p align="center">
  <img src="rooms/tv-room/shots/1-couch-to-tv.png" width="49%" alt="The TV room seen from the couch: the TV with rabbit ears, a plant, and the stereo shelf under the window">
  <img src="rooms/tv-room/shots/2-tv-to-couch.png" width="49%" alt="The TV room seen from the TV: the couch, the floor lamp and the picture above the couch">
</p>

<p align="center"><em>The TV room as the build's check renders draw it. In the app, the props wear their textures from your copy of the game.</em></p>

> **Unofficial fan project.** Not affiliated with or endorsed by Fox, Disney, Gracie Films or Electronic Arts. *The Simpsons* and everything in it belong to their owners. This project is free, will stay free, and asks for nothing in return.
>
> **This repo contains no game files and no episodes.** The house is built on your computer from **your own copy** of *The Simpsons Game* (2007). The TV and record player play **your own** media files. See [docs/game-files.md](docs/game-files.md).

## Goals

- **Everything works.** The bar is like *Half-Life: Alyx*. If something looks like you could pick it up, open it or switch it on, you should be able to, and it should feel right in your hands. Gravity of it, all of that.
- **The show's house, at real size.** The classic look of seasons 3 to 8, laid out like the show's floor plan and built at the size of a real house, so it feels like standing in it. The PS3 game is built to be a video game, so just putting the game world into VR feels really off scale wise.
- **Easter eggs!** You find them by doing ordinary things: picking up the phone, opening a drawer, looking under the couch. A few per room, each one something the family really has in the show. Not a house covered in references ala the Flanders' vacation house covered in little easter egg post-it notes.
- **Share only assets you have permission to contribute.** Use your own work or models under CC BY 4.0 or CC0. Game files, episode clips and music stay on the player's machine.
- **Comfortable on a Quest 3.** Standalone, at a steady frame rate, and easy to spend an hour in.
- **Free forever.** No "buy me a cup of coffee" link when you boot it up, I don't have a patreon or anything. This is just for fun!

## Where it stands

Click a place to open or close it.

<!-- status:start -->

<details open>
<summary><b>The Simpsons' house</b> — 18 rooms: 18 shells, 17 designed, 17 furnished, 17 working</summary>

Rooms follow Josh Weinstein's staff floor plan ([decision D6](docs/decisions.md)), which settles the final list. Every room's name links to its sheet.

**Downstairs**

| Room | Shell | Designed | Furnished | Working | Headset-checked | Next |
|---|:-:|:-:|:-:|:-:|:-:|---|
| [TV room](rooms/tv-room/sheet.md) | ✅ | ✅ | ✅ | ✅ | 🔶 | Other records and books on the shelf |
| [Kitchen](rooms/kitchen/sheet.md) | ✅ | ✅ | ✅ | ✅ | 🔶 | Headset walkthrough. Open: wall phone, corn-cob pattern on curtains |
| [Living room](rooms/living-room/sheet.md) | ✅ | ✅ | ✅ | ✅ |  | Headset walkthrough. Open: piano height, a sofa |
| [Dining room](rooms/dining-room/sheet.md) | ✅ | ✅ | ✅ | ✅ |  | Headset walkthrough. Open: the bare east wall, rug |
| [Front hall and stairs](rooms/front-hall/sheet.md) | ✅ | ✅ | ✅ | ✅ |  | Headset walkthrough. Open: coats read as flat sheets |
| [Kitchen hallway](rooms/kitchen-hallway/sheet.md) | ✅ | ✅ | ✅ | ✅ |  | Headset walkthrough. Open: the hall is too narrow for the basement stairs |
| [Half bath](rooms/half-bath/sheet.md) | ✅ | ✅ | ✅ | ✅ |  | Headset walkthrough. Open: a real toilet model |
| [Rumpus room](rooms/rumpus-room/sheet.md) | ✅ | ✅ | ✅ | ✅ |  | Headset walkthrough. Open: carpet X's, one arch |
| [Garage](rooms/garage/sheet.md) | ✅ | ✅ | ✅ | ✅ |  | Headset walkthrough. Open: bring it forward under Maggie's room |
| [Basement](rooms/basement/sheet.md) | ✅ | ✅ | ✅ | ✅ |  | Headset walkthrough. Open: sampled concrete colours |

**Upstairs**

The stairs in the front hall lead up to them.

| Room | Shell | Designed | Furnished | Working | Headset-checked | Next |
|---|:-:|:-:|:-:|:-:|:-:|---|
| [Upstairs hall](rooms/upstairs-hall/sheet.md) | ✅ | ✅ | ✅ | ✅ |  | Headset walkthrough. Open: redrawn pictures |
| [Stairwell and landing](rooms/stairwell/sheet.md) | ✅ |  | 🔶 |  |  | Banisters are in. A sheet; the unused strip over the front door |
| [Homer and Marge's bedroom](rooms/parents-bedroom/sheet.md) | ✅ | ✅ | ✅ | ✅ |  | Headset walkthrough. Open: armchair, ceiling light |
| [Homer and Marge's bathroom](rooms/parents-bathroom/sheet.md) | ✅ | ✅ | ✅ | ✅ |  | Headset walkthrough. Open: a washbasin |
| [Bart's room](rooms/barts-room/sheet.md) | ✅ | ✅ | ✅ | ✅ |  | Headset walkthrough. Open: curtains, ceiling light |
| [Lisa's room](rooms/lisas-room/sheet.md) | ✅ | ✅ | ✅ | ✅ |  | Headset walkthrough. Open: her own colours, cloth curtains |
| [Maggie's room](rooms/maggies-room/sheet.md) | ✅ | ✅ | ✅ | ✅ |  | Headset walkthrough. Open: toy shelves, nursery colours |
| [Bathroom](rooms/bathroom/sheet.md) | ✅ | ✅ | ✅ | ✅ |  | Headset walkthrough |

</details>

<details>
<summary><b>The Simpsons' yards</b> — 2 places: 2 shells, 2 designed, 2 furnished, 2 working</summary>

| Place | Shell | Designed | Furnished | Working | Headset-checked | Next |
|---|:-:|:-:|:-:|:-:|:-:|---|
| [Front yard and driveway](rooms/front-porch/sheet.md) | ✅ | ✅ | ✅ | ✅ |  | Headset walkthrough |
| [Back yard](rooms/back-yard/sheet.md) | ✅ | ✅ | ✅ | ✅ |  | Headset walkthrough. Includes Bart's treehouse and Homer's barbecue |

</details>

<details>
<summary><b>The Flanders' house</b> — 3 rooms: not started</summary>

Next door. It gets its full room list when someone writes its first sheet.

| Room | Shell | Designed | Furnished | Working | Headset-checked | Next |
|---|:-:|:-:|:-:|:-:|:-:|---|
| Living room |  |  |  |  |  |  |
| Kitchen |  |  |  |  |  |  |
| Rumpus room |  |  |  |  |  |  |

</details>

<details>
<summary><b>Moe's Tavern</b> — 2 rooms: not started</summary>

| Room | Shell | Designed | Furnished | Working | Headset-checked | Next |
|---|:-:|:-:|:-:|:-:|:-:|---|
| The bar |  |  |  |  |  |  |
| The back room |  |  |  |  |  |  |

</details>

<details>
<summary><b>Kwik-E-Mart</b> — 2 rooms: not started</summary>

| Room | Shell | Designed | Furnished | Working | Headset-checked | Next |
|---|:-:|:-:|:-:|:-:|:-:|---|
| The shop |  |  |  |  |  |  |
| The back room and the roof |  |  |  |  |  |  |

</details>

<details>
<summary><b>Springfield Elementary</b> — 5 rooms: not started</summary>

| Room | Shell | Designed | Furnished | Working | Headset-checked | Next |
|---|:-:|:-:|:-:|:-:|:-:|---|
| Bart's classroom |  |  |  |  |  |  |
| Lisa's classroom |  |  |  |  |  |  |
| Principal Skinner's office |  |  |  |  |  |  |
| The cafeteria |  |  |  |  |  |  |
| The playground |  |  |  |  |  |  |

</details>

<details>
<summary><b>The power plant</b> — 3 rooms: not started</summary>

| Room | Shell | Designed | Furnished | Working | Headset-checked | Next |
|---|:-:|:-:|:-:|:-:|:-:|---|
| Sector 7-G |  |  |  |  |  |  |
| Mr Burns's office |  |  |  |  |  |  |
| The break room |  |  |  |  |  |  |

</details>

<details>
<summary><b>The rest of Springfield</b> — 4 rooms: not started</summary>

Places are added here as people propose them. Each gets its own block once it has a sheet.

| Room | Shell | Designed | Furnished | Working | Headset-checked | Next |
|---|:-:|:-:|:-:|:-:|:-:|---|
| Evergreen Terrace, the street |  |  |  |  |  |  |
| Krusty Burger |  |  |  |  |  |  |
| The Android's Dungeon |  |  |  |  |  |  |
| Town hall and the square |  |  |  |  |  |  |

</details>

<!-- status:end -->

✅ the step is finished. 🔶 part of it is. Blank: not started.

A room is never "done". It is as far up these steps as its sheet has been built and checked, and a new idea for it is a new line on its sheet. What each step means, and the yards and the rest of Springfield, are in [ROADMAP.md](ROADMAP.md). To help, see [CONTRIBUTING.md](CONTRIBUTING.md).

## How this is being built

I expect most will use an LLM coding assistant, or, just vibe code it. That is fine, however, I am still trying to approach it intelligently. I looked heavily toward how *Half-Life: Alyx* has their world set up. That game, and others, set the bar imo for what a living, interactable world feels like, including some smart ways to set up how physics, and object interaction work. So monkey see, monkey do.

I have some coding experience, but not game dev, and certainly not VR. So I look toward those with wisdom. If you have a legitimate better way to approach things, make an issue, or a fork, or what-have-you. If you're a real VR dev, with many lessons learned, and you want to contribute to this, I will certainly listen to feedback or better ways to do anything!

## What you need

- For the furnished house, your own copy of *The Simpsons Game* (2007, PS3), as a readable game folder or a ZIP of that folder. [Game file requirements](docs/game-files.md)
- [Python](https://www.python.org) 3.10 or newer, with Pillow (`pip install pillow`)
- [Blender](https://www.blender.org) 4.2 or newer
- [Godot](https://godotengine.org/download) 4.7
- For the Quest: Godot's Android export setup ([guide](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html)) and `adb`

## Quick start

```
git clone https://github.com/maxdsmichael/springfield-vr
cd springfield-vr
python -m pip install pillow
python "Build house.pyw"
```

Works on **Windows, macOS, and Linux**. On Windows you can also double-click **Build house.pyw** after installing the tools above. Click **Folder…** or **ZIP…**, choose your PS3 game files, and click **Build house**. Blender and Godot are detected automatically in standard install locations (including `/Applications` on macOS); if one is not found, use **Browse…** to select it. The first build downloads two Godot add-ons. The furniture and textures are read locally.

When the build finishes, open `godot/project.godot` in Godot:

- **Quest (Windows, macOS, Linux):** use Project → Export → Quest. Plug in the headset and install with `adb install out/springfield-vr.apk`.
- **PC VR (Windows, Linux):** press Play with your headset connected (SteamVR, Meta Link, or Linux OpenXR such as Monado/WiVRn/ALVR).

**First build without game files.** Run `python tools/get_addons.py`, then `python tools/setup.py`. Skip the game prompt and run `python tools/build.py --clean` to build the entire 19-room house with procedural clean-room furniture, working appliances and blank wooden picture frames (or `python tools/build.py gym` for the practice room alone). With a furnished house already built, start Godot with `--path godot -- --gym` to enter the gym.

### Your episodes, music and wall pictures

```
python "Populate media.pyw"                      # desktop window to sync pictures, episodes, VHS covers and music
python tools/media.py pictures [game_or_folder]  # extracts or copies the 22 framed house portraits & posters
python tools/media.py episodes S03E02 S05E10     # converts and copies episodes (loose or season folders, S01–S10 titles)
python tools/media.py music "Album Folder Name"  # copies one album
```

The episode and music folders are set with `tools/setup.py` (or chosen directly in **Populate media.pyw**). On a PC, the app reads media from `./media/` beside the executable (if present) or its user folder (`%APPDATA%\Godot\app_userdata\Springfield VR\` on Windows, `~/.local/share/godot/app_userdata/Springfield VR/` on Linux, `~/Library/Application Support/Godot/app_userdata/Springfield VR/` on macOS). Wall pictures dropped into `media/pictures/` (see `media-template/pictures/README.md`) and custom `.glb` models in `media/models/` replace the house's default art and props at launch without rebuilding the app.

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

The piano in the living room plays the [Salamander Grand Piano V3](https://archive.org/details/SalamanderGrandPianoV3) by Alexander Holm, licensed [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). Its SFZ mapping is by kinwie. ScoreMux converted it to a SoundFont, and `tools/salamander_notes.py` cut it into the notes the game plays. What was changed is in [godot/sounds/CREDITS.md](godot/sounds/CREDITS.md).
