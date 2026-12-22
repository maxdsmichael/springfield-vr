# Your game files

Open `Build house.pyw`. Choose **Folder…** for your readable PS3 copy of *The Simpsons Game* (2007), or **ZIP…** for a ZIP containing the same files. Click **Build house**. You can select the outer game folder, `PS3_GAME`, or `USRDIR`. Setup looks inside the ZIP in place.

The furnished rooms use furniture and textures from your copy. The project's room specs supply the walls, layout, dimensions and interactions. Each player builds their own house. Keep the local build, textures, models and apps off GitHub.

The kitchen build uses the Duff Beer print from your game's keg for the six-pack and all six bottles. Rebuild the kitchen to update an existing house. If the print is missing, the fridge keeps the plain six-pack. A personal `bottle_label.png` in the app's files folder still replaces the bottle wraps.

## What setup reads

Setup finds the house and its shared colour palette in these two archives:

```
PS3_GAME/USRDIR/spr_hub/spr_hub/zone13.str
PS3_GAME/USRDIR/spr_hub/spr_hub.str
```

It also recognises the matching pair under `USRDIR/gamehub`. Keep the folder layout intact. A loose `zone13.str` alone is missing the palette. Disc images, encrypted files, 7z and RAR are outside the reader's supported input formats.

Blender builds the rooms on your machine. Python and Pillow read the selected archives and textures. On the first build, setup downloads the project's two pinned Godot add-ons. Your selected paths stay in the ignored `local.json`. Imported data stays in the ignored build folders. Keep the game folder or ZIP available for later builds.

## Command line

With Python, Pillow and Blender installed, run `python tools/setup.py --build-house "path to your game"`. Pass `--blender` or `--godot` followed by the executable path if needed. To configure optional media, use `python tools/setup.py`. It also accepts an existing one-mesh house FBX with its textures beside it. After setup, use `python tools/build.py tv-room` to rebuild one room.

The tested PS3 release is the European BLES00142 edition, though setup checks archive contents rather than a file hash so other regions and rips with the same folder layout work too. If another edition fails, include its region, the input type and the error message in an issue. Remove personal paths and leave game files off the issue.
