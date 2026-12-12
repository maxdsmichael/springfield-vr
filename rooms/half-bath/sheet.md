# Room sheet: half bath

**Status:** built (the room, its furniture and everything in it that works: the door and its lock, the toilet's lid, seat and flush, the sink's taps, the towel and the paper roll)

## References

- Josh Weinstein's staff floor plan leaves the half bath out. Decision D7 puts one downstairs; fan layouts put it off the kitchen hallway by the rumpus room, which is where it is.
- The show has no clear look for a downstairs powder room, so it takes the house's pink walls, as the hallway outside has, with a white and teal tiled floor, the classic look of a small American bathroom of the time.
- Real sizes: a toilet's seat is 0.40 to 0.43 m high and its bowl about 0.37 m wide and 0.7 m deep with the tank; a pedestal sink's rim is 0.83 to 0.86 m high; a toilet-paper holder is about 0.65 m up, a little in front of the bowl; a towel ring about 1.1 m up.
- The game has no toilet or bathroom sink; clean-room CC0 models (`models/toilet_bowl.glb`, `models/sink_pedestal.glb`, `models/tp_holder.glb`, `models/wood_pole.glb`) supply the porcelain bowl, fluted pedestal, recessed paper holder and roll, and towel-ring wall rose.

## Size and shell

- **Room:** 1.2 m west to east by 2.0 m south to north, a usual size for a half bath (the smallest are about 0.9 × 1.5 m). Unchanged from the shell.
- **Ceiling:** 2.44 m.
- **Walls, floor, skirting:** the house's pink walls and skirting; 0.2 m floor tiles in off-white and teal (docs/style.md, "Half bath").
- **Openings:** the door from the kitchen hallway in the south wall (0.2 m along, 0.8 m wide, 2.03 m high, round topped); a small window over the toilet in the north wall (0.3 m along, 0.6 m wide, sill at 1.3 m).
- **The door:** a real door (the shared doors part), declared here because it swings into this room, as bathroom doors do. It hangs on the west side, opens up to 95 degrees, and has a thumb-turn lock on this side. The hallway keeps its plain opening, "half bath door", of the same type and size, with no door: nothing in the hallway's spec changes.
- **Where it sits in the house:** offset `[9.08, 4.84]`, ground floor, north of the kitchen hallway and beside the rumpus room.

## Layout

The toilet stands against the north wall under the window, a little west of the middle (0.52 m from the west wall, so the paper holder fits beside it). The pedestal sink is on the east wall, just past the door's swing, with the mirror over it. The towel ring is on the east wall between the sink and the toilet, and the paper holder on the west wall a little in front of the bowl (its roll about 0.2 m in front of the bowl's front edge, within reach when seated), clear of the door's swing. The door swings in along the west side; nothing stands in its way.

## Props

| Prop | Real size | Tag | From |
|---|---|---|---|
| toilet: body (the bowl and its base, one piece) | 0.37 × 0.47 × 0.39, its rim 0.39 up | opens | `models/toilet_bowl.glb` (CC0, contoured porcelain body) |
| toilet: neck | 0.18 × 0.28, from the floor to the tank, behind the bowl | fixed | built from sizes (`add`) |
| toilet: tank and its lid | 0.5 × 0.18, sitting on the neck, top at 0.79 | fixed | built from sizes (`add`) |
| toilet: seat (a ring) and lid | 0.37 × 0.46, seat top 0.41, lid top 0.43 | hinged | built from sizes (`add`) |
| toilet: flush handle | 8 cm lever on the tank's front left | button | built from sizes (`add`) |
| toilet: water | in the bowl, 0.12 m below the rim | moves | built from sizes (`add`) |
| sink: pedestal | 0.17 across, 0.71 high, flaring at the top | opens | `models/sink_pedestal.glb` (CC0, fluted porcelain column) |
| sink: basin (an oval bowl), its floor and drain, and the ledge | 0.48 × 0.40, rim at 0.85 | fixed | built from sizes (`add`: a `ring`, rounds and a box) |
| sink: hot and cold taps, spout | | knobs | built from sizes (`add`) |
| mirror and frame | 0.54 × 0.70, from 1.1 to 1.8 m | fixed | built from sizes (`boxes`) |
| towel ring and its rose | ring 0.16 across, top at 1.21 | fixed | `models/wood_pole.glb` (CC0) chrome rose, ring built from sizes (`add`, a `ring`) |
| hand towel | 0.24 × 0.3 hanging | cloth (rag) | built from sizes |
| paper holder | 0.13 wide, roll 0.12 across, centre at 0.68, 1.08 m from the south wall | opens | `models/tp_holder.glb` (CC0, wall bracket and paper roll) |
| paper roll | | spins | `models/tp_holder.glb` (`paper_roll` mesh, split from the holder) |

## Interactive

- **Door** (shared doors part). Take a knob and swing it; it latches shut with a click. Turn the thumb-turn a quarter on the inside and the shut door won't open.
- **Toilet lid and seat** (hinges, behaviour `toilet`). Lift the lid by its front edge and it stays up, leaning on the tank (97 degrees: it goes no further, so it never passes into the tank). The seat lies under the lid, so a hand gets at it only once the lid is well up (60 degrees); lift it too. With the lid only part way up, the seat stops just under it, not through it. The lid comes down only onto a lowered seat. Each clacks when it shuts.
- **Flush** (behaviour `toilet`). Push the handle down with a finger (a button with 3 cm of travel). A rush of water: a curved cel-shaded spiral whirlpool funnel and aerated rim-jet foam wash open in the bowl and deepen, the water swirling round faster and faster as it goes down the siphon; then the bowl fills again with a hiss and expanding refill rings, slowing to a stop. Pressing again mid-flush does nothing. About six seconds in all.
- **Taps** (behaviour `tap`, as the kitchen sink's). Turn the mirrored left hot (red, counter-clockwise) or right cold (blue, clockwise) handle: water runs from the spout into the oval basin, more the further you turn, and the basin drains when you turn it off.
- **Hand towel** (cloth, a rag on the ring's lower bar). Take it, or knock it: it comes off and lies where it lands. "Tidy the room" hangs it back.
- **3D stereo mirror & steam fogging** (`behaviours/mirror.gd`). Reflects your yellow VR hands, head silhouette and held props in zero-lag 3D stereo; running the hot tap steams up the glass, and wiping with a hand, towel or torn paper clears streaks in the condensation and erases lipstick drawings.
- **Slippery soap bar** (`behaviours/soap_bar.gd`, `models/soap_bar.glb`). Sits on the sink ledge; wets and lathers under running water, and shoots out of your fist with a cartoon `soap_slip` FWOOP when squeezed or waved briskly while wet!
- **Paper roll** (shared spin, behaviour `paper_roll`). A short end of paper hangs from the roll, over the top on the side facing the room. Spin the roll and paper unrolls (spun the other way, it rolls back up). Take the end and pull gently: the paper comes out with your hand and the roll turns to let it go. A sharp tug (faster than about 1 m a second) or pulling it past a metre tears it: your hand holds a loose piece of paper, and a short end hangs again. A few torn pieces can lie about; the oldest goes after eight. "Tidy the room" clears them.
- **Tidy the room:** the door shuts and unlocks, the lid and seat close, the water is still, the taps are off, the towel goes back on its ring, the roll is as it was and the torn paper is gone.

### Spec of a toilet (behaviour `toilet`, for the bathrooms upstairs)

The behaviour is `godot/behaviours/toilet.gd`. It needs four parts on the prop, by name; copy the half bath's `toilet` prop and move it:

- `moving toilet lid`: a `hinge` along the back of the bowl, opening up (its line runs east to west for a toilet facing south: the part turns counter-clockwise looking from the line's second point back to its first). Open all the way, it leans on the tank: the tank lid's front is 6 cm behind the hinge, which allows 97 degrees. Further, or a hinge nearer the tank, and the lid goes into the tank: half a lid shows above it and half on its front.
- `moving toilet seat`: the same, just under the lid's line and 2.5 cm in front of it, so the two don't overlap when both are up; 95 degrees. A `ring` with `hole` about 0.64 makes it a seat.
- `moving toilet handle`: a `button` pushed down, `"push": [0, 0, -1]`, with a long `travel` (0.03): the flush lever.
- `moving toilet water`: a flat `round` with a `mark`, lying in the bowl. Its mark is what shows the swirl. The behaviour draws the whirlpool under it, as wide as the water, so keep the water a little way down a bowl that narrows below it.

The body is `models/toilet_bowl.glb`, standing on the floor. Everything else on the prop (the neck, the tank and its lid) is plain `add` boxes; the tank sits on the neck. `godot/tests/toilet_shape.gd` checks all of this for each toilet. Sounds: `toilet_flush`, `toilet_refill`, `toilet_clack`.

## Easter eggs

None.

## Checks

- Toilet body 0.37 to 0.42 m high and 0.34 to 0.40 m wide, standing on the floor; its top 0.38 to 0.41 m off the floor. Sink pedestal 0.68 to 0.74 m high. Paper holder 0.11 to 0.14 m wide.
- Four cameras: from the doorway to the toilet; from beside the toilet back to the door; from the south-west corner to the sink and mirror; from the north-east corner to the paper holder and the side of the toilet.
- The room test, `godot/tests/rooms/half-bath.gd`, works the door and its lock, the lid and seat (and the seat under a half-lifted lid), the flush, both taps on and off, the towel and the paper roll (spun and rolled back by a hand, pulled, torn by a tug and by pulling past a metre) with a hand, listens for the clacks, flush, refill, rustle and tear, then runs "Tidy the room" and checks everything is back.

## Open questions

- The show's own downstairs bathroom, if one is ever seen clearly: its colours would replace these.
- A light switch and a ceiling light: not in the approved list, so not built. The room is lit with the house.
- The hallway's matching opening stays a plain doorway. If the hallway's spec ever declares a door there too, one of the two must go (validate says so).

## Sounds

Made by `tools/sounds/half-bath.py`, except `toilet_clack` and `paper_rustle`, which are now Kenney recordings (`godot/sounds/CREDITS.md`).

| Sound | What it is |
|---|---|
| `toilet_flush` | the handle's knock, then a rush of water that glugs down the drain |
| `toilet_refill` | the cistern filling: a hiss under a rising whistle, and the valve's knock |
| `toilet_clack` | the lid or the seat dropping shut on the bowl |
| `paper_rustle` | paper coming off the roll, every 8 cm |
| `paper_tear` | the paper torn off |
