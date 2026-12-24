# The player piano

Put your own Standard MIDI files in the `songbooks` folder beside `music`. Restart the house. Put the book on its ledge and leave the keyboard lid up. Fold the cover shut and open it again, or tap **Play** on the open book. You can play with either hand while the keys move.

Use the bottom corners to choose a tune. Tap the top outside corners to turn a spread. Play starts there. A red dot follows the printed notes and the book turns the pages. **Play** also pauses and resumes. **Stop**, shutting the book or lifting it from the ledge releases the automatic keys. Tidy puts the first tune back without playing it.

On a book with a recording, **Duet** plays the recording and moves the keys in time. **Keys** plays the same roll with the piano's own samples. Switch at any point to hear the same passage. A plain MIDI file has a title in place of printed music.

On desktop, stand close and look at the open book. **Enter** plays or pauses, **Backspace** stops, and **Page Up** and **Page Down** choose a tune. Comma and period pick **Duet** and **Keys**. On a book without a recording they turn the pages.

## The singing bench

Choose your own episode folder in **Populate media**. Choose **Audio clips only** to skip the TV conversions. **Populate & Sync** also prepares the piano when you do include TV episodes. Restart the game after the sync.

With S09E04, setup checks both ends of the passage against two sound fingerprints. It puts fast PAL copies back in time. Open the book and press Play. The strings sound inside the upright. Two voices sit above the loose bench. Carry it across the room while the singers are still going. The piano stays put.

**Automatic** works offline with Python and FFmpeg with Chromaprint. Setup listens for steady piano tones, sends those to the case and puts the remaining sound at the bench. The estimated keys move silently under the recording. You can still play your own notes. Install NumPy for a better split on shared lines. It compares the harmony with each singer's solo lines in that same clip. Otherwise both seats share those lines. There is some bleed either way.

**Quick spatial** always uses this filter. **Original mix** keeps the moving keys and plays the whole clip at the piano. The complete mix also covers a missing stem or an interrupted update. Without the matching episode you can still play by hand and load your own rolls.

To do just this song on a PC, run the following. Leave off `--pc` to sync to a connected headset. `--no-push` prepares the files locally without installing them.

```
python tools/media.py clips --piano-only --pc
```

The installer caches the cut and checks that the parts belong together. It writes private files under `clips/living-room/piano` in the media folder. Only setup does the separation. No episode, performance, model, lyrics or pages belong in the repository.

### Optional DeFormer

For a suitable NVIDIA computer, choose **Get DeFormer** and confirm the optional download. The next episode sync installs DeFormer-S and [PyTorch](https://pytorch.org/get-started/previous-versions/) in a separate environment under the local cache. This downloads several GB. Allow 12 GiB free for setup. Only the tools and weights travel over the network. The command line option is `python tools/setup.py --get-deformer`.

If you already use [DeFormer](https://github.com/facebookresearch/DeFormer), choose **Link existing** instead. Pick its Python executable and the official [S or M checkpoint](https://huggingface.co/facebook/DeFormer). The next sync checks them and saves their locations in the ignored local settings. The command line equivalent is below.

```
python tools/setup.py --deformer "<python executable>" "<checkpoint file>"
python tools/media.py clips --piano-only --pc
```

Automatic tries the linked model when CUDA supports bfloat16 and reports at least 8 GiB free. Actual memory use varies. The separate worker reads only the short stereo cut. It runs one window at a time and decodes the piano, keys and vocal parts. If it cannot finish, setup tries the quick filter. Use `--piano-mode filter` or `--piano-mode mix` to choose directly. The explicit `--piano-mode cpu` tries the linked model without a GPU and can take a long time.

DeFormer by Or Tal and Yossi Adi, Meta, has [CC BY-NC 4.0 terms](https://creativecommons.org/licenses/by-nc/4.0/) for the code and checkpoints. The optional adapter changes inference batch sizes and which outputs are decoded. Neither the package nor the weights ship with the game. The license covers DeFormer itself. It grants no rights to TV audio.

## Bring your own pages

Give each illustrated tune its own folder under `songbooks`. The folders appear in name order. Loose MIDI files follow them.

- `roll.mid` holds the piano performance. Use a type 0 or 1 file with ticks per quarter note. Keep it under 1 MiB. The piano takes note presses and releases from A0 to C8. It skips channel 10 for drums. Write holds into the note lengths.
- `duet.ogg` is optional. Put the first sound at the same time as in the MIDI file, including any silence at the start.
- For an illustrated copy of the piano duet, add `"episode": "S09E04"` to `book.json`. The original local book named `01-days` also works. Your roll and pages replace the automatic key estimates. Keep the same 43-second clock.
- `1.png`, `2.png` and so on are pairs of left and right pages. Leave room for the lower tabs. On the left they are previous tune, play or pause, and stop. On the right they are duet, keys and next tune. Without a recording, the first two go back and forward a spread.
- `book.json` holds a list called `marks`. Each entry gives the time in milliseconds, the page number starting at zero, and how far across and down the page to put the dot, from 0 to 1. Put the marks in time and page order. The first mark of each left page sets the start of that spread. Use an even page count. The first 64 pages per instrument load at startup. Other rolls still play.
- On the PC town organ, `organ/recital.mid` comes first, then the other MIDI files in `organ`. To share a piano book with the organ set `"organ": true` in its `book.json`. An optional `organ.mid` can give it its own registration and pedal part. The manuals use channels 1 and 2, the pedals use 3. The church can have its own `organ-1.png`, `organ-2.png` and so on. Grip or click the bottom outside corners or press Page Up and Page Down to choose a tune. The left page plays or pauses. The right stops.

Keep all these files in your private media folder. The local check runs with a built living room and your media folder.

```
godot --headless --xr-mode off --path godot -- --run-shot-script res://tests/songbook.gd --media <folder>
```
