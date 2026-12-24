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

To take a room, open a [room issue](../../issues/new?template=room.yml) so two people don't build the same one. When a room changes step, its PR changes the tick in this file and runs `python tools/roadmap.py`, which updates the counts here and the copy in the [README](README.md).

The order is the house first, then its yards, then the rest of Springfield ([decision D8](docs/decisions.md)).

## Every place

Click a place to open or close it. The line beside each name is what its tables add up to; `python tools/roadmap.py` rewrites those lines and the copy in the README.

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
<summary><b>Moe's Tavern</b> — 4 rooms: 4 shells</summary>

| Room | Shell | Designed | Furnished | Working | Headset-checked | Next |
|---|:-:|:-:|:-:|:-:|:-:|---|
| [The bar](rooms/moes/sheet.md) | ✅ | 🔶 | 🔶 | 🔶 |  | Try the [pool table](docs/pool.md) with both controllers. Check reach, stroke speed and sound. |
| Landing | ✅ | 🔶 |  | 🔶 |  |  |
| Office | ✅ | 🔶 | 🔶 | 🔶 |  |  |
| Men's room | ✅ | 🔶 | 🔶 | 🔶 |  |  |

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

## The app itself

- [x] First-visit controls on the porch, with a guide you can reopen, height adjustment and a return to the start.
- [x] Measure a release on Quest 3 with the TV playing, and exercise water, weather and movement. [Repeat the tour](docs/quest-testing.md) before changing performance defaults.
- [ ] Finish [the listening audit](docs/sound-audit.md) in the headset. Check force, distance, room boundaries and repeated strikes.

Work that isn't a room:

- [x] Build the furnished rooms locally from the player's PS3 game folder or ZIP
- [x] Time-of-day palettes: day, twilight, night ([decision L2](docs/decisions.md))
- [x] Seasons and weather with rain, shelter, gutters, storms, snow and [outdoor sounds](docs/architecture.md#weather-and-the-sky)
- [x] [Autumn leaves](docs/architecture.md#autumn-leaves) that fall from the trees, gather in piles and rustle underfoot
- [x] Gather [autumn leaves](docs/architecture.md#autumn-leaves) with a rake or leaf blower. Collect them in the metal can or burn a pile down to ash.
- [ ] Rework the yard trees and shrubs. Give each planting a distinct silhouette, visible forked branches, gaps between sprays of leaves and smaller outer twigs. Check the close view from the hammock, front walk and treehouse as well as the view from the street.
- [x] Snow builds up across the lawns, paths and driveway. Clear a path with the shovel or Mr. Plow snow blower and watch a blizzard fill it back in.
- [x] Doors between rooms that open and close, with knobs and locks (`"door"` on an opening, [room-spec.md](docs/room-spec.md)). Every upstairs bedroom and bathroom has one
- [x] Stairs between floors, built from a room spec ([room-spec.md](docs/room-spec.md#stairs)). The stick walks you up them ([decision R7](docs/decisions.md)). The front hall has the first flight
- [x] Openings wider than an arch (`"type": "square"`), and holes in floors and ceilings for stairwells
- [x] Stairs down to the basement from the kitchen hallway, with a 1.05 m passage beside them and a 0.90 m landing
- [x] Banisters: `railings` in a room spec ([room-spec.md](docs/room-spec.md))
- [ ] Stairs with a turn or a landing
- [x] Fingers that wrap round whatever is held, as far as its width lets them: a glass, a handset ([interactions.md](docs/interactions.md))
- [ ] The hand turns to suit what it takes (fingers round a glass, not along it), and settles onto doors and handles as it does onto loose things
- [x] Bart's and Lisa's rooms felt small in the headset: they are now as wide as the plan draws them, with their first furniture blocked out
- [x] The other upstairs rooms get their basic furniture
- [ ] The gym gets the parts it lacks: a button, a knob, a swinging thing, cloth and a tap ([interactions.md](docs/interactions.md))
- [x] Colours for rooms that are not pink: sampled from the show into [docs/style.md](docs/style.md) (rumpus room, basement; the garage's are provisional)
- [x] Drawers and sliding doors, things that spin, lamps with pull chains, and pitched notes: shared parts every room uses ([interactions.md](docs/interactions.md))
- [ ] Tested and tuned on PC VR
- [x] Show clips: many things answer you with a moment from the show, such as the front door, the phones, the toaster, the bedside clock, the car radio, the Kwik-E-Mart till and the church pulpit. The clips are cut from your own episodes with `python tools/media.py clips`. [The guide](docs/audio-and-clips.md#2-show-clips) lists everything that answers and how to get the clips. The project holds only a fingerprint of each clip, which nobody can play back.
