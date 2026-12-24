# Room sheet: kids' bathroom

**Status:** built (the room, its furniture and everything in it that works: the door and its lock, the tub's taps filling the tub, the shower curtain, the toilet's lid, seat and flush, the sink's taps and the mirror cabinet)

## References

- The show, seasons 3 to 8: the kids' upstairs bathroom has teal tiled walls, a white tub with a shower curtain across it, the toilet beside it and a pedestal sink with a mirror cabinet over it.
- Josh Weinstein's staff floor plan for where it sits: upstairs at the front, between the stairwell and Maggie's room.
- Real sizes: a standard alcove tub is 1.52 m (60") long, 0.76 m (30") wide and 0.36 to 0.48 m high, and fills the wall between two walls; a toilet seat is 0.40 to 0.43 m high, its centre at least 0.38 m from anything beside it; a pedestal sink's rim is 0.83 to 0.86 m high; a medicine cabinet is about 0.4 to 0.6 m wide, 0.6 to 0.75 m high and 0.1 to 0.15 m deep, its bottom a little over 1.1 m up; a shower rod is about 2 m up.
- The game has no tub, toilet or bathroom sink. The toilet and sink pedestal use the half bath's CC0 models. The game supplies two small wall plates (a kitchen tap handle and the doorbell's plate) and a little bottle (the dining room's carafe, made small).

## Size and shell

- **Room:** 1.6 m west to east by 3.96 m south to north (unchanged from the size pass). A kids' bathroom is about 1.5 × 2.5 m or more; 1.6 m takes a tub across the south end, and the depth leaves room for the toilet and sink along one wall and clear floor inside the door.
- **Ceiling:** 2.44 m.
- **Walls, floor, skirting:** teal tile to 1.2 m round the room and to 1.9 m round the tub, with a darker bullnose cap on top and a dark teal cove along the floor (over the house's skirting); the house's pink walls above; 0.15 m floor tiles in off-white and teal (docs/style.md, "Kids' bathroom"). The tiles are thin boxes on the walls, thinner than the skirting.
- **Openings (unchanged):**
  - upstairs hall: the doorway in the north wall, 0.37 m along, 0.90 m wide, 2.03 m high, with a real round-topped door (the shared doors part) declared here, purple with yellow knobs, hung from its west end, swinging into the room up to 100°, with a thumb-turn lock on this side.
  - window: in the south wall over the tub, 0.40 m along, 0.80 m wide, sill at 1.20 m, 0.80 m high.
- **Where it sits in the house:** offset `[7.08, -5.24, 2.74]`. North to the upstairs hall; the stairwell to the west and Maggie's room to the east.

## Layout

The tub runs wall to wall across the south end, under the window, with the shower curtain on a rod just inside its front wall, its hem hanging into the tub below the rim, so water stays in. Its taps, spout and shower head are on the west end wall. Along the west wall, going north: the toilet (facing east, its centre 1.25 m from the south wall, 0.48 m clear of the tub), then the pedestal sink (centre 2.3 m) with the mirror cabinet over it. The door swings in along the north end of the west side (it sweeps the floor north of y 3.06 and east of x 0.2): nothing stands there, and the east side of the room is clear floor.

## Props

| Prop | Real size | Tag | From |
|---|---|---|---|
| tub (front, back, ends, bottom, drain) | 1.58 × 0.76 × 0.43; inside 1.42 × 0.60, 0.37 deep | fixed | built from sizes (`boxes`) |
| bath taps: spout, pull-up diverter pin, hot and cold handles, shower arm and head | handles 6.6 cm across at 0.7 m, spout at 0.5 m, shower head at 1.9 m | knobs / slide | game wall plate (a kitchen tap handle); the rest built from sizes (`add`) |
| shower curtain and rod | curtain 1.54 wide, from 0.3 to 1.96 m, hanging 3 cm in from the inside of the tub's front wall; rod at 2.0 m | cloth (curtain) | game flange (the doorbell's plate); rod and curtain built from sizes |
| toilet: body, neck, tank, seat, lid, handle, water | body 0.37 wide, seat top 0.41, tank top 0.79 | opens | the half bath's toilet, turned to face east (`models/toilet_bowl.glb` and sizes) |
| sink: pedestal, oval basin, ledge, taps, spout | 0.48 × 0.40, rim at 0.85 | opens | the half bath's sink, against the west wall (`sink_pedestal` and sizes) |
| mirror cabinet: box, two shelves' worth of things, door, mirror, pull | 0.50 wide × 0.65 high × 0.15 deep, from 1.15 to 1.80 m | opens | built from sizes; the pill bottle on its bottom shelf is the game's carafe, small and amber |
| wall tile, cap and cove | | fixed | built from sizes (`boxes`, walls) |

The toilet and the sink are the half bath's own props, moved and turned by a script, so all three toilets in the house behave alike (`godot/behaviours/toilet.gd`, unchanged).

## Interactive

- **Door** (shared doors part). Take the inside knob and swing it into the room; it latches shut with a click. Turn the thumb-turn a quarter and the shut door won't open.
- **Tub taps and overhead shower** (behaviour `tap`, with a plug in, `"fills": 25`, and a pull-up shower diverter pin). Turn the mirrored left hot (red, counter-clockwise) or right cold (blue, clockwise) handle on the west wall over the tub: water runs from the spout into the tub, more the further you turn, and the tub fills nearly full in about 25 seconds (full on), settling just under the brim instead of spilling. Pull up the chrome diverter pin on the spout nose to send the stream up to the overhead shower head in an angled multi-jet spray; shutting both taps drops the pin back down. Half on, it fills slower to the same level. Shut the taps and the water stays, seeping past the plug only very slowly (half in about 12 minutes).
- **Shower curtain** (cloth, a curtain on rings; behaviour `shower_curtain`). It hangs across the tub just inside its front wall, the hem below the rim, facing into the room. Take it by its hem and pull, or push it with a hand: it slides along the rod and gathers there. Each ring is heard from its own place, and only while it slides: single ticks over a soft scrape when drawn slowly, a quick run when pulled. Drawn aside, a hand reaches into the tub; drawn across, the curtain stops it.
- **Toilet.** Lift the lid, then the seat. Push the front handle down to flush. The red lever on the north side of the tank controls the swirl. Sweep a finger down towards Australia or up towards the USA, or grip the tip and move it. The lever snaps across centre with a click, reversing the swirl even during a flush. Let go early and it springs back. Pushing straight in does nothing. Tidying resets it to the USA. With [clips from your own episodes](../../docs/audio-and-clips.md), a flush takes the cold water from somebody in the parents' shower, and he is heard through the wall. Flush again within 20 seconds and he gets angrier, four times; then the shower is empty for some minutes.
- **Sink taps** (behaviour `tap`, as the half bath's). Turn the hot or cold handle: water runs into the oval basin, which drains when you shut it.
- **Mirror cabinet** (a hinge and behaviour `mirror_cabinet`). Take the door by its edge or its pull: it comes off its magnet catch with a soft click and swings open on its south side, up to 110°, showing two shelves with toothpaste, a cold cream jar, a bottle of mouthwash and a pill bottle (all fixed). Bring it back nearly shut: it closes itself and the catch snaps it home with a click and a little rattle of the bottles.
- **Tidy the room:** the door shuts and unlocks, the toilet's lid and seat close and its water is still, the taps are off and the tub and sink empty, the curtain hangs across the tub again and the cabinet shuts.

## Easter eggs

- **USA / Australia Coriolis flush switch** (*Bart vs. Australia*, S06E16): steel toggle box on the north side of the toilet tank with public-domain USA (top) and Australian (bottom) flag plaques that reverses the toilet flush swirl direction when flipped.

## Checks

- Toilet body 0.37 to 0.42 m high and 0.34 to 0.40 m wide (along y, as it faces east); its top 0.38 to 0.41 m off the floor. Sink pedestal 0.68 to 0.74 m high. The tub's front 0.38 to 0.48 m high.
- Four cameras: from the doorway down the room to the tub; from beside the tub back to the door, with the sink and mirror cabinet; from the east side across the west wall (toilet, sink, cabinet); from beside the sink to the tub and the side of the toilet.
- The room test, `godot/tests/rooms/bathroom.gd`, works the door and its lock, the toilet's lid, seat and flush, both sink taps on and off, draws the shower curtain by its hem (listening for its rings), turns both tub taps full on and checks the tub fills and keeps its water once shut, swings the mirror cabinet open and shut (listening for its catch), then runs "Tidy the room" and checks everything is back.

## Open questions

- A toilet-paper roll and a towel rail: not in the approved bullets, so not built. The half bath's paper roll (behaviour `paper_roll`) and hand towel (a cloth rag on a ring) could be copied here as they are.
- A light switch and a ceiling light: not in the bullets either. The room is lit with the house.
- The tub's plug: it is always in. A plug on a chain to pull, letting the tub drain fast, would be a small addition to the tap behaviour.
- The colours (teal tile, yellow curtain, pink walls above the tile) are picked to the show's look, not sampled from frames; the show's own frames should replace them (docs/style.md, "Kids' bathroom").
- The tub is built from boxes, square inside. A model of a real tub (CC0, with a licence entry), with a rounded inside and a rolled rim, would look better; the parents' bathroom could share it.
- The things in the cabinet are fixed. Loose ones (a toothbrush cup, a bottle) would be a small addition.

## Sounds

All three are recordings of the real things (`godot/sounds/CREDITS.md`). The toilet's (`toilet_flush`, `toilet_refill`, `toilet_clack`) are the half bath's, the running water is the shared `water_run`, and the door's are the doors part's.

| Sound | What it is |
|---|---|
| `mirror_cabinet_shut` | the mirror cabinet's door shutting: a light touch, then a dull thud |
| `mirror_cabinet_open` | the catch letting go as the door opens: a soft little click |
| `curtain_ring_slide`, `curtain_ring_clink` | one metal ring of the shower curtain sliding a little way along the rod, and running up against the next |
| `curtain_ring_scrape` | the soft scrape under those ticks, as long as rings slide |
