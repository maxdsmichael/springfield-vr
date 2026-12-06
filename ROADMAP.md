# Roadmap

Where the project stands, place by place.

Every room climbs the same five steps. A room is never "done": it is as far up as its sheet has been built and checked. A new idea for a room is a new line on its sheet, and the room drops back to the step that line needs.

| Step | It means |
|---|---|
| **Shell** | Its walls, floor and openings are built at real size, so you can walk through it. Nothing is in it. |
| **Designed** | Its sheet (`rooms/<room>/sheet.md`) says what goes in it and what works, and the sheet is approved. |
| **Furnished** | Everything on the sheet is in the room, at the right size and in the right place. Little or nothing works yet. |
| **Working** | Everything the sheet says you can use, you can: it opens, switches on, picks up, and feels right in the hand. |
| **Headset-checked** | Someone has been through the sheet's checklist wearing a headset since the last change, and its checks pass. |

✅ the step is finished. 🔶 part of it is. Blank: not started.

To take a room, open a [room issue](../../issues/new?template=room.yml) so two people don't build the same one. When a room changes step, its PR updates this file and the table in the [README](README.md).

The order is the house first, then its yards, then the rest of Springfield ([decision D8](docs/decisions.md)).

## The Simpsons' house

Rooms follow Josh Weinstein's staff floor plan ([decision D6](docs/decisions.md)), which settles the final list. Every room's name links to its sheet.

### Downstairs

| Room | Shell | Designed | Furnished | Working | Headset-checked | Next |
|---|:-:|:-:|:-:|:-:|:-:|---|
| [TV room](rooms/tv-room/sheet.md) | ✅ | ✅ | ✅ | ✅ | 🔶 | Other records and books on the shelf |
| [Kitchen](rooms/kitchen/sheet.md) | ✅ | ✅ | ✅ | 🔶 | 🔶 | Sink, dishwasher, stove knobs, insides of the cupboards and the fridge |
| [Living room](rooms/living-room/sheet.md) | ✅ |  |  |  |  | A design sheet |
| [Dining room](rooms/dining-room/sheet.md) | ✅ |  |  |  |  | A design sheet |
| [Front hall and stairs](rooms/front-hall/sheet.md) | ✅ |  |  |  |  | A design sheet; the stairs |
| [Kitchen hallway](rooms/kitchen-hallway/sheet.md) | ✅ |  |  |  |  | A design sheet; the basement stairs |
| [Half bath](rooms/half-bath/sheet.md) | ✅ |  |  |  |  | A design sheet |
| [Rumpus room](rooms/rumpus-room/sheet.md) | ✅ |  |  |  |  | A design sheet. The classic pink version |
| [Garage](rooms/garage/sheet.md) | ✅ |  |  |  |  | A design sheet; the big door; its own colours |
| [Basement](rooms/basement/sheet.md) | ✅ |  |  |  |  | A design sheet; stairs to reach it; its own colours |

### Upstairs

The upstairs rooms are built in place, 2.74 m up, but nothing leads to them until the stairs exist.

| Room | Shell | Designed | Furnished | Working | Headset-checked | Next |
|---|:-:|:-:|:-:|:-:|:-:|---|
| [Upstairs hall](rooms/upstairs-hall/sheet.md) | ✅ |  |  |  |  | A design sheet; the stairs |
| [Homer and Marge's bedroom](rooms/parents-bedroom/sheet.md) | ✅ |  |  |  |  | A design sheet |
| [Bart's room](rooms/barts-room/sheet.md) | ✅ |  |  |  |  | A design sheet |
| [Lisa's room](rooms/lisas-room/sheet.md) | ✅ |  |  |  |  | A design sheet |
| [Maggie's room](rooms/maggies-room/sheet.md) | ✅ |  |  |  |  | A design sheet |
| [Bathroom](rooms/bathroom/sheet.md) | ✅ |  |  |  |  | A design sheet |

### Outside

Not started.

| Place | Next |
|---|---|
| Front yard and driveway | A design sheet |
| Back yard | A design sheet. Includes the treehouse |

## Later: more of Springfield

Each place gets its full room list when someone writes its first sheet.

### The Flanders' house

Not started: living room, kitchen, rumpus room.

### Moe's Tavern

Not started: the bar, the back room.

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
