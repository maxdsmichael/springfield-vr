# Springfield VR

Ring the doorbell. Walk into the living room and play a few notes on the piano. Carry a record to the turntable, slide it out of its sleeve and lower the needle. Walk upstairs while it plays and listen to the sound change behind each door.

Springfield VR is a free, unofficial walkthrough of the Simpson family's house for **standalone Quest 3 and PC VR**. The current build covers 18 indoor spaces and both yards. Build it locally from **your own readable PS3 copy of The Simpsons Game (2007)**. This repository distributes source and credited project assets. Everyone keeps their furnished build and personal media private.

**[Build the house](#quick-start)** · [First visit and controls](#controls) · [Add your media](#your-episodes-music-and-wall-pictures) · [Contribute](CONTRIBUTING.md) · [Roadmap](ROADMAP.md)

<p align="center">
  <img src="rooms/tv-room/shots/1-couch-to-tv.png" width="49%" alt="The TV room seen from the couch: the TV with rabbit ears, a plant, and the stereo shelf under the window">
  <img src="rooms/tv-room/shots/2-tv-to-couch.png" width="49%" alt="The TV room seen from the TV: the couch, the floor lamp and the picture above the couch">
</p>

<p align="center"><em>The TV room as the build's check renders draw it. In the app, the props wear their textures from your copy of the game.</em></p>

> **Unofficial fan project.** Not affiliated with or endorsed by Fox, Disney, Gracie Films or Electronic Arts. *The Simpsons* and everything in it belong to their owners. This project is free, will stay free, and asks for nothing in return.
>
> Game files, furnished builds, episodes and records stay on the player's machine. See [what setup reads](docs/game-files.md).

## Goals

- **Make every action feel physical.** A drawer has weight, a stop and room to open. A hand lands on the handle. Cups can be filled, tipped, dropped and put back. Both hands, nearby objects and walls should agree about where contact happens.
- **Keep the classic look at arm's length.** Aim for the colours and silhouettes of seasons 3–8, stable ink in both eyes and a believable house at real scale. Check the backs, undersides, hinges and reflections people can inspect in VR.
- **Let people hear what they touch.** A knuckle on wood, metal and cloth should sound different. Play a credited recording at the point of contact, respond to force, vary repeated hits and muffle the right sources through doors, walls and floors. [Sound audit](docs/sound-audit.md)
- **Protect comfort.** Target 72 Hz on Quest 3, about 13.9 ms for drawing, physics and scripts together. Check movement, mirrors, water, weather and media in a release build on the headset. Record the slow frames too. Include the [rainy treehouse and menu route](docs/quest-testing.md) along with the house tour.
- **Reward curiosity.** Let people discover a few surprises through ordinary actions. Build depth into familiar rooms before filling shelves with new props.
- **Free forever.** No paywalls, paid builds, donation prompts or locked features. Contribute only work we can share, with its licence and credits.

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
| [Kitchen](rooms/kitchen/sheet.md) | ✅ | ✅ | ✅ | ✅ | 🔶 | Try the wall phone and gather the corn-print curtains over the sink. |
| [Living room](rooms/living-room/sheet.md) | ✅ | ✅ | ✅ | ✅ |  | Headset walkthrough. Open: piano height, a sofa |
| [Dining room](rooms/dining-room/sheet.md) | ✅ | ✅ | ✅ | ✅ |  | Check the sideboard drawers and carry a cup from the plate rack to the table. |
| [Front hall and stairs](rooms/front-hall/sheet.md) | ✅ | ✅ | ✅ | ✅ |  | Headset walkthrough. Open: coats read as flat sheets |
| [Kitchen hallway](rooms/kitchen-hallway/sheet.md) | ✅ | ✅ | ✅ | ✅ |  | Headset walkthrough of the wider passage and landing |
| [Half bath](rooms/half-bath/sheet.md) | ✅ | ✅ | ✅ | ✅ |  | Check the light switch, toilet seat, lid and flush handle. |
| [Rumpus room](rooms/rumpus-room/sheet.md) | ✅ | ✅ | ✅ | ✅ |  | Headset walkthrough. Open: carpet X's, one arch |
| [Garage](rooms/garage/sheet.md) | ✅ | ✅ | ✅ | ✅ |  | Headset walkthrough. Open: bring it forward under Maggie's room |
| [Basement](rooms/basement/sheet.md) | ✅ | ✅ | ✅ | ✅ |  | Headset walkthrough. Open: sampled concrete colours |

**Upstairs**

The stairs in the front hall lead up to them.

| Room | Shell | Designed | Furnished | Working | Headset-checked | Next |
|---|:-:|:-:|:-:|:-:|:-:|---|
| [Upstairs hall](rooms/upstairs-hall/sheet.md) | ✅ | ✅ | ✅ | ✅ |  | Headset walkthrough. Open: redrawn pictures |
| [Stairwell and landing](rooms/stairwell/sheet.md) | ✅ |  | 🔶 |  |  | Banisters are in. A sheet; the unused strip over the front door |
| [Homer and Marge's bedroom](rooms/parents-bedroom/sheet.md) | ✅ | ✅ | ✅ | ✅ |  | Check the bedside lamps and ceiling light. Find room for the armchair. |
| [Homer and Marge's bathroom](rooms/parents-bathroom/sheet.md) | ✅ | ✅ | ✅ | ✅ |  | Try the sink, vanity cupboards, towels and hamper. Check the mirror up close. |
| [Bart's room](rooms/barts-room/sheet.md) | ✅ | ✅ | ✅ | ✅ |  | Check the desk and ceiling lights. Curtains are still missing. |
| [Lisa's room](rooms/lisas-room/sheet.md) | ✅ | ✅ | ✅ | ✅ |  | Headset walkthrough. Open: her own colours, cloth curtains |
| [Maggie's room](rooms/maggies-room/sheet.md) | ✅ | ✅ | ✅ | ✅ |  | Try the seven drawers and the star light. Listen for the pacifier pair only at your mouth. |
| [Kids' bathroom](rooms/bathroom/sheet.md) | ✅ | ✅ | ✅ | ✅ |  | Flick the red switch both ways during a flush. |

</details>

<details>
<summary><b>The Simpsons' yards</b> — 2 places: 2 shells, 2 designed, 2 furnished, 2 working</summary>

| Place | Shell | Designed | Furnished | Working | Headset-checked | Next |
|---|:-:|:-:|:-:|:-:|:-:|---|
| [Front yard and driveway](rooms/front-porch/sheet.md) | ✅ | ✅ | ✅ | ✅ |  | Check the bay windows from the street, the driveway slope and the view through the peephole from inside. |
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

## Helping out

A useful first contribution can be a measured clearance, an original sound recording, a reproducible bug or a better hand interaction. Start with [CONTRIBUTING.md](CONTRIBUTING.md) and the [project decisions](docs/decisions.md). Agent-assisted work gets the same review, local tests and asset checks as any other contribution.

## What you need

- For the furnished house, your own copy of *The Simpsons Game* (2007, PS3), as a readable game folder or a ZIP of that folder. [Game file requirements](docs/game-files.md)
- [Python](https://www.python.org) 3.10 or newer, with Pillow and NumPy for the full checks
- [Blender](https://www.blender.org) 4.2 or newer
- [Godot](https://godotengine.org/download) 4.7
- For the Quest: Godot's Android export setup ([guide](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html)) and `adb`

## Quick start

```
git clone https://github.com/maxdsmichael/springfield-vr
cd springfield-vr
python -m pip install pillow numpy
python "Build house.pyw"
```

Works on **Windows, macOS, and Linux**. On Windows you can also double-click **Build house.pyw** after installing the tools above. Click **Folder…** or **ZIP…**, choose your PS3 game files, and click **Build house**. Blender and Godot are detected automatically in standard install locations (including `/Applications` on macOS); if one is not found, use **Browse…** to select it. The first build downloads two Godot add-ons. The furniture and textures are read locally.

Open `godot/project.godot` in Godot and let the first import finish.

- **Quest 3** — Connect over USB and authorize the computer. Use Project → Export → Quest with your local Android setup. For performance testing export a signed release with **Export With Debug** cleared. Install your own output with `adb install -r out/springfield-vr.apk` if you chose that path. Keep the same signing key when updating so the installed app and its data can stay together.
- **PC VR** — With an OpenXR runtime and headset connected, press Play. Quest 3 is the measured target. PC VR testing and feedback are welcome.

The first start loads rooms, sounds and shaders. Give it time to finish. To check setup, run `python tools/setup.py --check`. Contributors without the game can work on tests and room sheets or use the isolated [practice room](CONTRIBUTING.md#local-checks).

### Your episodes, music and wall pictures

Try the TV's [short demo channels](godot/episodes/CREDITS.md) first. Personal media is optional. Use **Populate media.pyw** to pick local folders. The TV uses a 4:3 picture, so the converter makes 480 × 360 Theora video with mono Vorbis audio and a small screen-glow track. Install FFmpeg first. [Episode setup](media-template/episodes/README.md) · [Record sleeves and track order](media-template/albums.md) · [Wall pictures](media-template/pictures/README.md)

```
python "Populate media.pyw"                      # desktop window to sync pictures, episodes, VHS covers and music
python tools/media.py pictures [game_or_folder]  # extracts or copies the 22 framed house portraits & posters
python tools/media.py episodes S03E02 S05E10     # converts and copies episodes (loose or season folders, S01–S10 titles)
python tools/media.py music "Album Folder Name"  # copies one album
```

The episode and music folders are set with `tools/setup.py` (or chosen directly in **Populate media.pyw**). On a PC, the app reads media from `./media/` beside the executable (if present) or its user folder (`%APPDATA%\Godot\app_userdata\Springfield VR\` on Windows, `~/.local/share/godot/app_userdata/Springfield VR/` on Linux, `~/Library/Application Support/Godot/app_userdata/Springfield VR/` on macOS). Wall pictures dropped into `media/pictures/` (see `media-template/pictures/README.md`) and custom `.glb` models in `media/models/` replace the house's default art and props at launch without rebuilding the app.

## Controls

You start on the front porch facing the door. On the first VR visit, point with the right controller and pull the trigger to choose **Start exploring**. Try the bell to the right of the door, then hold the knob and push inward. The guide is always available under **Left Menu → Controls**.

For a [first walkthrough](docs/first-walkthrough.md), try filling a glass in the kitchen, playing a record and listening from the patio. The checklist covers each room and what to report if something feels off.

| Control | Default action |
|---|---|
| Left stick | Walk |
| Right stick | Snap turn by 30°. Choose 45° or smooth turning under **Comfort**. |
| Side grip | Click to carry a loose item and click again to drop it. Hold for a door, drawer or dial. |
| Trigger | Hold a loose item temporarily, use what you carry, or select a menu button with the right pointer. |
| Fingertip | Press switches, keys and buttons. |
| Left Menu | Open or close settings. Movement pauses while choosing. |
| Hold Y for one second | Return to the porch. |

Point with the right controller and pull the trigger. Choose **Resume** or press left Menu to return to the house. Your settings stay on this device.

| Tab | What you can do |
|---|---|
| **House** | Change the time, season, weather, interior doors and lights. **Return to porch** moves you without tidying. **Tidy the house** asks before putting things away and clearing spills. |
| **Comfort** | Set turning, walking speed, how you pick things up and your height. To correct a floor mismatch, choose **Find my floor** and rest a controller on the floor for six seconds. Close the menu or switch tabs to cancel. |
| **Picture & sound** | Adjust outlines, TV sound, episode starting points and the displays on the TV and record player. Turn on frame timing here too. |
| **Controls** | Revisit the porch guide. The pickup instructions follow your current grip setting. |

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
