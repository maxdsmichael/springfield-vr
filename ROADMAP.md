# Roadmap

Where the project stands, place by place. Each room goes through four steps:

1. **Open:** nobody has started it.
2. **Sheet:** designed in `rooms/<room>/sheet.md` (size, layout, props, what works), and the sheet is approved.
3. **First pass:** built and walkable. The furniture is in, but little or nothing works yet.
4. **Done:** everything on the sheet works, and its checks pass.

To take a room, open a [room issue](../../issues/new?template=room.yml) so two people don't build the same one. When a room changes step, its PR updates this file.

The order is the house first, then its yards, then the rest of Springfield ([decision D8](docs/decisions.md)).

## The Simpsons' house

Rooms follow Josh Weinstein's staff floor plan ([decision D6](docs/decisions.md)), which settles the final list.

### Downstairs

| Room | Step | Waiting on |
|---|---|---|
| TV room | Done | Later: detuning rabbit ears, phone, curtains that open |
| Kitchen | First pass | Fridge, cupboard doors, sink, small things to pick up |
| Living room | Open | |
| Dining room | Open | |
| Front hall and stairs | Open | |
| Kitchen hallway | Open | |
| Half bath | Open | |
| Rumpus room | Open | The classic pink version |
| Garage | Open | |
| Basement | Open | Stairs from the end of the kitchen hallway |

### Upstairs

| Room | Step | Waiting on |
|---|---|---|
| Upstairs hall | Open | |
| Homer and Marge's bedroom | Open | |
| Bart's room | Open | |
| Lisa's room | Open | |
| Maggie's room | Open | |
| Bathroom | Open | |

### Outside

| Place | Step | Waiting on |
|---|---|---|
| Front yard and driveway | Open | |
| Back yard | Open | Includes the treehouse |

## Later: more of Springfield

Each place gets its full room list when someone writes its first sheet.

### The Flanders' house

| Room | Step |
|---|---|
| Living room | Open |
| Kitchen | Open |
| Rumpus room | Open |

### Moe's Tavern

| Room | Step |
|---|---|
| The bar | Open |
| The back room | Open |

## The app itself

Work that isn't a room:

- [ ] Build the house straight from the game's `zone13.str`, so nobody needs to export an FBX first
- [ ] Time-of-day palettes: day, twilight, night ([decision L2](docs/decisions.md))
- [ ] Doors between rooms that open and close
- [ ] Tested and tuned on PC VR
- [ ] Show clips for easter eggs, cut from the player's own episodes. The repo holds only a cue (episode, start, end) and a short audio fingerprint that finds the spot in any copy, since DVD, streaming and PAL copies are timed differently. A fingerprint can't be played back. Missing episode: no clip, and the egg falls back quietly.
