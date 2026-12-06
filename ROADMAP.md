# Roadmap

Where the project stands, place by place. Each room goes through five steps:

1. **Open:** nobody has started it.
2. **Shell:** its walls, floor and openings are built from a draft sheet, so the house can be walked through. Nothing is in it.
3. **Sheet:** designed in `rooms/<room>/sheet.md` (size, layout, props, what works), and the sheet is approved.
4. **First pass:** the furniture is in, but little or nothing works yet.
5. **Done:** everything on the sheet works, and its checks pass.

To take a room, open a [room issue](../../issues/new?template=room.yml) so two people don't build the same one. When a room changes step, its PR updates this file.

The order is the house first, then its yards, then the rest of Springfield ([decision D8](docs/decisions.md)).

## The Simpsons' house

Rooms follow Josh Weinstein's staff floor plan ([decision D6](docs/decisions.md)), which settles the final list. Every room's name links to its sheet.

### Downstairs

| Room | Step | Waiting on |
|---|---|---|
| [TV room](rooms/tv-room/sheet.md) | Done | Later: other records and books on the shelf |
| [Kitchen](rooms/kitchen/sheet.md) | First pass | Sink, dishwasher, stove knobs, insides of the cupboards and the fridge; its check pictures approved |
| [Living room](rooms/living-room/sheet.md) | Shell | A sheet |
| [Dining room](rooms/dining-room/sheet.md) | Shell | A sheet |
| [Front hall and stairs](rooms/front-hall/sheet.md) | Shell | A sheet; the stairs (see below) |
| [Kitchen hallway](rooms/kitchen-hallway/sheet.md) | Shell | A sheet; the basement stairs |
| [Half bath](rooms/half-bath/sheet.md) | Shell | A sheet |
| [Rumpus room](rooms/rumpus-room/sheet.md) | Shell | A sheet. The classic pink version |
| [Garage](rooms/garage/sheet.md) | Shell | A sheet; the big door; its own colours |
| [Basement](rooms/basement/sheet.md) | Shell | A sheet; stairs to reach it; its own colours |

### Upstairs

The upstairs rooms are built in place, 2.74 m up, but nothing leads to them until the stairs exist.

| Room | Step | Waiting on |
|---|---|---|
| [Upstairs hall](rooms/upstairs-hall/sheet.md) | Shell | A sheet; the stairs |
| [Homer and Marge's bedroom](rooms/parents-bedroom/sheet.md) | Shell | A sheet |
| [Bart's room](rooms/barts-room/sheet.md) | Shell | A sheet |
| [Lisa's room](rooms/lisas-room/sheet.md) | Shell | A sheet |
| [Maggie's room](rooms/maggies-room/sheet.md) | Shell | A sheet |
| [Bathroom](rooms/bathroom/sheet.md) | Shell | A sheet |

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
- [ ] Stairs between floors: where they run, how they are built from a spec, and how the body climbs them ([decision R3](docs/decisions.md) says the app never lifts you, so this needs a decision first)
- [ ] Openings wider than an arch (the garage door), and openings in floors and ceilings (stairwells)
- [ ] Colours for rooms that are not pink: sampled from the show into [docs/style.md](docs/style.md)
- [ ] Tested and tuned on PC VR
- [x] Show clips for easter eggs, cut from the player's own episodes (`tools/media.py clips`). The repo holds only a cue: the episode, how long to play, and an audio fingerprint of the clip's start that finds it in any copy, including PAL ones. A fingerprint can't be played back.
