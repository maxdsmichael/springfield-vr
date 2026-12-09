# Put Custom VHS Box Art on Seasons 1–10

Next to the TV in the TV room stands a 1990s walnut 10-slot VHS tower holding **Seasons 1–10** on colour-shelled VHS cassettes. Slide any Season tape into the motorized VCR on top of the TV and the rollers pull it in, drop it onto the spindle, and tune the TV to that Season (with working **REW**, **PLAY/PAUSE**, **FF**, and **EJECT** buttons).

Out of the box, each cassette wears a classic 1990s ruled T-120 home-recorded sticker label (`SEASON 1` – `SEASON 10`). Because the project cannot distribute copyrighted show artwork, you can drop in your own season box art locally with `tools/media.py`.

## 1. Where to Find High-Resolution VHS Slipcase & Season Art

The project never scrapes artwork automatically. Good community-curated sites where you can download matching Season 1–10 covers or real 1990s VHS scans yourself:

- **ThePosterDB** (`https://theposterdb.com`) — uniform matching Season 1–10 poster sets by community artists.
- **MediUX** (`https://mediux.pro`) — coordinated season posters and retro home-video sets.
- **VHSCollector** (`https://vhscollector.com`) — real 1990s *Fox Video* VHS slipcase front/back scans.
- **TMDB (The Movie Database)** (`https://www.themoviedb.org/tv/456-the-simpsons/seasons`) — clean per-season key art in every language.
- **r/PlexPosters** (`https://www.reddit.com/r/PlexPosters/`) — fan-made retro 1990s VHS slipcase templates.

## 2. Name & Install Your Covers

Put your downloaded `.jpg`, `.jpeg`, `.png`, or `.webp` covers in any folder, with the season number in each filename (for example `S01.jpg`, `S02.png`, `Season 3.jpg`, ..., `S10.jpg`), then run:

### On a Quest 3 (plugged in over USB)

```bash
python tools/media.py vhs "C:/path/to/your/vhs-covers"
```

### On a Local PC (PC VR or desktop testing)

```bash
python tools/media.py vhs --pc "C:/path/to/your/vhs-covers"
```

`tools/media.py vhs` formats each cover cleanly to `S01.png` – `S10.png` (cached in `out/vhs/`) and installs them into `vhs/` on your Quest or local Godot user folder.
