# Interactions

How hands take hold of things, and how things act on each other. Read this before writing a behaviour or changing how grabbing feels.

The rule: **grabbing is written once.** A room's spec says what a part is (a door, a loose thing). Shared parts make it work. A behaviour only adds what is special about its prop.

```
The Grabber             the only code that reads the squeeze and decides what a hand takes
   │
Holdables               small shared parts, one file each: a hinge, a carried thing, a knob, a slide
   │  signals: taken, released, hit, ...
Behaviours              what is special about one prop: "needle down, play the track"
```

## The Grabber

`godot/lib/interact/grabber.gd` (the class is `HandGrabber`, because XR Tools already has a `Grabber`). There is one, at `app.grabber`.

- When a hand squeezes (grip or trigger), it takes the **nearest holdable within reach**.
- A hand holds one thing. A thing is held by one hand.
- The hand you see locks onto the thing and moves with it until you let go (decision R6).
- Reach is measured from your real hand and from the hand you see. If it looks like it touches, it touches.
- Squeezing a moment early still takes hold, for half a second. After that a shut hand takes nothing, so walking into a door with a fist doesn't grab it.

Everything about how grabbing *feels* is in this one file: how hard to squeeze, how near, how forgiving. Tune it there, never in a behaviour.

A behaviour can pass a hand from one thing to another with `app.grabber.take(hand, thing)` and `app.grabber.release(hand)`.

## Holdables

`godot/lib/interact/holdable.gd` is the base. A holdable is a small node added as a child of the part it moves.

| It has | Meaning |
|---|---|
| `part` | what moves, and what the hand locks onto. Default: the node it was added to |
| `within` | how near a hand must be to take it, in metres. Default 0.08 |
| `enabled` | switch it off and hands pass it over |
| `holder` | the hand holding it, or nothing. Only the Grabber sets this |
| `reach(point)` | how far a point is from it. Default: from the box around the part |
| `can_take(hand)` | may this hand take it now? Override for rules like "only while the lid is up" |

| It sends | When |
|---|---|
| `taken(hand)` | a hand took hold |
| `released(hand)` | the hand let go |
| `hit(by, at, speed)` | something struck it: a thrown thing, a shot |

These names are a promise to everyone's behaviours. Changing one is a project decision (see [decisions.md](decisions.md)), not a tidy-up.

Each kind of holdable extends the base and moves its part while `holder` is set. The kinds, in the order they are being built:

| Kind | What it does | Switched on by | Adds |
|---|---|---|---|
| Hinge | swings about an edge, between limits, on a real physics joint | the tag `opens` on a part | `opened`, `shut` |
| Carried | a loose thing, pushed toward the hand by physics (R5), keeps its speed when thrown | the tag `grabbable` | sends `hit` to what it strikes |
| Knob | twists, with clicks | a `moving` part named in the spec | `turned` |
| Slide | moves along a line | a behaviour | `moved` |

`godot/house.gd` gives parts their holdable from the tag (`HOLDABLES`). So a cupboard door works because the spec says it is one. Nobody writes code for it.

## Things are physical

Anything can push anything (decision I3). A door hangs on a real hinge, so a thrown bottle or your elbow can swing it. A thing you carry is pushed toward your hand, not glued to it, so it stops at a shelf or a wall (R5).

Physics layers, in `godot/lib/layers.gd`:

| Layer | What's on it | What it bumps into |
|---|---|---|
| 1 `WORLD` | walls, floors, ceilings, the ground | (nothing: it stands still) |
| 2 `FURNITURE` | one box per prop | (nothing) |
| 12 `HAND_WORLD` | the exact shape of everything fixed | (nothing) |
| 13 `ITEMS` | loose things | `WORLD`, `HAND_WORLD`, `ITEMS`, `MOVING` |
| 14 `MOVING` | doors and other things on a joint | `ITEMS`, `HANDS` |
| 18 `HANDS` | the hands you see (XR Tools' own layer) | `HAND_WORLD`, `MOVING` |

A door doesn't bump into walls or other doors: its joint's limits stop it, which is cheaper and can't jam. Layers 14 and 18 are named but not yet used. The first hinge will prove this table in the headset; if it has to change, change it here too.

## What a behaviour still does

Only what no other prop does. It listens to signals and never reads the squeeze:

```gdscript
func setup(prop: Node3D, main: Node) -> void:
	var door := prop.find_child("moving fridge door", true, false)
	var hinge: Holdable = door.find_children("*", "Holdable", false, false)[0]
	hinge.released.connect(func(_hand): click.play())
```

If two props need the same motion, it belongs in a holdable, not in both behaviours.

## Moving the old behaviours over

The fridge, the TV and the record player were written before this. Each still reads the squeeze itself. They move over one at a time, so the app keeps working and each change can be checked on its own:

1. Hinge: the fridge doors and the kitchen cupboards.
2. Carried: lifted out of the record player.
3. Knob: lifted out of the TV.
4. The record player's lid, tone arm, album and pockets.

Until a prop has moved, leave its grabbing as it is. Don't write a new behaviour the old way.

### What must still work after each step

Check these in the headset. They describe the app before the move.

**Fridge**
- Take either door anywhere and swing it. It turns on the side away from the handle, up to about 115°.
- It stays where you leave it. Nearly shut, it closes itself with a click.
- The hand you see stays on the door while you hold it.

**TV**
- The ON button goes in and stays in. OFF pops it back out. A button moves by as far as your real finger pushes.
- Your finger points by itself as it nears a button.
- Squeeze at a knob and twist your wrist: the knob strains, then clicks to the next position. Letting go early springs it back.

**Record player**
- Take the album off its stand. Hold it, take its open edge with the other hand: pull and a sleeve slides out, lift and the cover opens like a book.
- A sleeve or disc slides in its pocket, comes free most of the way out, and stays peeking out if let go earlier. Lined up with an empty pocket, it goes back in.
- A carried thing stops at the shelf and the wall, and the hand you see stays on it. Let go while moving and it flies on.
- Lift the lid. A disc let go over the platter sits on it. The tone arm let go over the record plays from where the needle lands.
- The four right-hand buttons: previous, play / pause, stop, next.
- "Tidy the room" in the menu puts everything back.

## Testing without a headset

- `python tools/test_godot.py` moves fake hands and checks what the Grabber takes. `python -m unittest discover tools` runs it too, when Godot is set up. Add a check there for every new kind of holdable.
- **The gym** (`rooms/gym/`) is a small test room with one of each part. It isn't part of the house and loads alone:
  - on a PC: `godot --path godot -- --gym`
  - on the Quest: put an empty file called `gym` in the app's folder on the headset, beside `episodes` and `music`. Remove it to get the house back.

  When you add a kind of holdable, add one to the gym.
