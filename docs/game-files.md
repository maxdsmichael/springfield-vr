# Your game files

Springfield VR builds the house from **your own copy** of *The Simpsons Game* (2007, PlayStation 3). The repo holds no game files, and none of the build's output from them is ever committed. How you get your copy is up to you; it should be one you're entitled to use.

## What setup looks for

The house interior is one archive among the game's files:

```
PS3_GAME/USRDIR/spr_hub/spr_hub/zone13.str     the Springfield hub, zone 13 (about 4 MB)
PS3_GAME/USRDIR/gamehub/gamehub/zone13.str     an identical copy
```

`python tools/setup.py` asks where your copy is. Point it at whatever you have, and it finds the archive:

| You have | Point at |
|---|---|
| a download folder with the game's zip and some extra files in it | the folder |
| the game's zip (for example `BLES00142.zip`) | the zip. It is read in place, so nothing is unzipped |
| an unzipped game folder | that folder, or any folder inside it (`PS3_GAME`, `USRDIR`, ...) |
| just the archive | `zone13.str` |
| an FBX export of the house | the `.fbx` file |

It checks that the archive really holds the house (by a texture only the house has), then copies that one file to `out/game/zone13.str`. Builds read only that copy. To see what it would find without changing anything, run `python tools/game_files.py <path>`.

**Not supported:**

- **Disc images (`.iso`).** PS3 disc images are encrypted, and this project does not decrypt them. Use a game folder (one with `PS3_GAME/USRDIR` inside), or a zip of one.
- **7z and RAR archives.** Unpack them first with [7-Zip](https://www.7-zip.org), then point setup at the folder.

Different regions of the game (the European `BLES00142`, the American release) have the same folder layout. If yours doesn't work, open an issue with the region, file type and error message. Replace personal folder names and network addresses before posting.

## Reading the archive: work in progress

`zone13.str` is an EA "SToc" stream file holding RenderWare-style models and textures. **Turning it into a mesh isn't written yet.** It's the project's most useful open task. Until it lands, the build uses an **FBX export of the house interior**, made from the same game with community tools, which setup asks for as `house_fbx`. The room specs pick props by their position in that export. When the reader lands, `tools/blender/import_game.py` gains a second input, and the specs' game boxes get re-measured once if the coordinates differ.

If you know these formats and want to help, start with `tools/blender/import_game.py` and this page. Readers must work from the user's own files. Never commit extracted data, even for tests.
