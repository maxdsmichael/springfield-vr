# Your records

Keep your music and pictures in a personal folder outside this repository. Open **Populate media.pyw**, choose an album folder and sync it to the Quest or PC. You can also set a music folder in `tools/setup.py` and run `python tools/media.py music "My Album"`. Add `--pc` for the PC user folder.

The player chooses the first album folder by name and plays MP3, OGG or WAV tracks in name order. Use names like `1-01 Opening.ogg`, `1-02 Next.ogg` and `2-01 Closing.ogg` to put tracks on two discs. You can also use one subfolder per disc. Without a disc number the tracks go on disc one.

## Optional artwork

Put JPG or PNG files beside the tracks, using these base names. The player uses plain colours where a picture is missing.

| Part | Names |
|---|---|
| Foldout cover | `front`, `back`, `inside-left`, `inside-right` |
| Paper sleeves | `sleeve1-a`, `sleeve1-b`, `sleeve2-a`, `sleeve2-b` |
| Round labels | `disc1`, `disc2` |

Hold the album in one hand and pull a sleeve out with the other. Slide out the record, raise the lid, centre the disc on the spindle and lower the tone arm. A PC sync updates matching files and leaves other files in the destination alone.
