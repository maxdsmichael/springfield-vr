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

- **Two ways to hold portable things (`Carried`, loose `Cloth` rags/garments, tape-measure blade):**
  - **Trigger = temporary hold.** Squeeze the index trigger on a holdable to take it temporarily, and let go of the trigger to drop or throw it immediately. While a hand is holding an item purely by this temporary trigger pinch, `pulling_trigger(hand)` and `trigger_analog(hand)` return `false` / `0.0`, so picking up a drill, remote, spray bottle, lighter or revolver by its trigger to move or toss it never fires it by accident.
  - **Grip = latch hold.** Click the side grip on the same hold area and the portable item latches onto your hand (`HandGrabber.is_latched(hand)`): you can relax your fingers completely while carrying it around the house, and pull the trigger freely to operate any tool. Click grip a second time to unlatch and set it down (or release an unbroken initial grip squeeze mid-whip at `>= 2.15 m/s` to throw naturally). Clicking grip while holding an item temporarily by trigger upgrades the hold into a latch.
  - **World-anchored fixtures never latch.** Doors, cupboards, drawers, knobs, wheels, curtains on rails, pull chains and the slingshot pouch (`can_latch() == false`) stay momentary on both grip and trigger so your hand is never left tethered to a wall when you walk away.
  - Choose **Comfort → Picking things up**. **Click grip** is the default. With **Hold either**, hold grip or trigger to carry and release to drop. With **Click either**, click either button to take an item and click again to drop it.
- A hand holds one thing. Small loose things pass from hand to hand; long tools (`>= 0.30 m`) and heavy props (`>= 2.5 kg`) let the second hand grab on too (`Carried.second_holder`), steering between both hands and more than halving the weight lag.
- The hand you see locks onto the thing and moves with it until you let go (decision R6).
- **Keep the point the player grabbed.** The controller moves the object from that point. Only the visible hand adjusts. A tape should slide straight out of its rack, even if you took it by a corner. Leave the offset in `Carried` alone when a behaviour hears `taken`.
- **Fit the skin of each hand.** When the player loads, `godot/lib/grip_fit.gd` samples the visible hand as the fingers bend. At pickup, `FingerWrap.fit_carried` uses those samples to seat the palm and close each finger up to contact. The thumb opposes the fingers and stays there when you lift your real thumb. The hand you see slides into its hold in three or four pictures. On release its fingers open as softly as they closed, and it glides back to your real hand in a tenth of a second (`FingerWrap.glide`). The way back belongs to your real hand, so a fast hand is not trailed. If the open fingers would sweep through a bar on the way, the hand swings round it. From something fixed the hand itself goes back first to where it took hold, for nothing was in its way there. If it still hangs under a lid while your real hand goes off, it comes loose as soon as there is room for it at your real hand, and nothing between the two: push on into a shut door, and it stays on your side. Whatever moves the hand between two steps of the physics uses `Hands.put`, which takes its model along. Otherwise one picture shows it somewhere else. The hold itself is there at once, and so is what the hand feels. The fit runs once per pickup. `FingerWrap.fit_handle` does the same for a round handle, such as the love tester's grip or an arm of the teddy bear.
- **Fixed things are held by what is drawn of them.** The box round a drawer or a car's hood is mostly air. So `godot/lib/grip_drawn.gd` looks at the triangles near the hand. A knob, a dial or a small pull is pinched. A long bar is wrapped. The lip of a lid goes between the thumb and the fingers. On a flat face the palm or the fingertips lie on it. Each finger then shuts until its skin meets the drawing. A door's face behind a bar stops a finger too. As it takes hold, the hand you see goes no further than 20 cm to its place, and turns no more than about a quarter from your own. If you then turn your wrist and hold on, that adds to it. A bar that lies across your hand is pinched, not wrapped, if that turns it less. Where every hold would turn it further, or put it on the other side of a wall, your hand stays as you hold it: it only moves until it lies on the thing. If the thing has a pull, a finger must end up at that pull, or the hand does not move at all. A hand that reaches down to a low knob turns only as far as the pinch needs, and keeps the rest of its slant. A tool's shaft is held the same way, because the hull its physics has stands off it. Nothing has to be listed for a new handle: draw it, and the hand finds it. The triangles are made ready as the house loads. They take about 30 MB of memory for the light house, and about 380 MB with the PC's fine drawings. A kind that sets its own place for the hand (`grip_at`: a steering wheel) keeps it.
- A hand wraps around a glass or a narrow handle. It pinches the nearest reachable edge of a book or tape. It rests against a broad face on furniture. The rules use the object's collision shapes, including a shelved tape whose collision is temporarily off. A hull can bridge gaps in a handle or chair. Check both hands on the actual prop before trusting a new shape.
- To check a grip, run `python tools/test_godot.py --room kitchen,tv-room,perf-interact`. The kitchen test checks the hand mesh against the clear glass from 12 directions per hand. On Quest, also try lifting it from the rack, passing it across and pouring. Watch the thumb and fingertips through the far wall of the glass. `--room grips` takes one of every kind of fixture and tool, and measures how far each finger is off the drawing and how deep in it. `godot/tests/rooms/grips.gd` says how to list one thing, or to take pictures of every grip.
- Reach is measured from your real hand and from the hand you see. If it looks like it touches, it touches.
- Squeezing a moment early still takes hold, for half a second. After that a shut hand takes nothing, so walking into a door with a fist doesn't grab it.
- **A thing smaller than a hand needs a squeeze begun on it.** A pull chain's ball, a lever, a lipstick (`Holdable.small()`: its box fits in a 10 cm ball) is taken only by a squeeze that begins on it, or at most 0.25 s before (`SMALL_WINDOW`): a hand that shuts as it arrives still takes it. A hand already shut that brushes past does not catch it. This covers taps, dials, knobs and levers too.
- **A hand a thing was taken out of does not snatch it back.** Passing a thing to the other hand spends the first hand's squeeze, even if it only just shut.

Everything about how grabbing *feels* is in this one file: how hard to squeeze, how near, how forgiving. Tune it there, never in a behaviour.

The Grabber looks for something to take for every open hand, every frame. So it does this cheaply. It looks only at holdables that are awake (`Holdable.awake()`): one in a resting room is never near a hand, since a hand wakes the room it is in and every room next to it. One on a loose thing (a tissue box's tissue, a tape measure's tang) rests with the room the thing came from, but the thing may have been carried far from there. So it is looked at while that thing is awake. It works out where the hand reaches from once a frame, not once for each thing. Then a quick test, `far_from`, passes over everything clearly out of reach, and only the few things near a hand are measured exactly (`reach_from`). The quick test never passes over a thing a hand could take, so grabbing feels the same. Cloth is measured to its nearest point, and has hundreds of them, so it measures all of a hand's reach points in one pass over them. The hand's skeleton and its bones are found once and kept (`Hands.skeleton`), not searched for on every ask.

A behaviour can pass a hand from one thing to another with `app.grabber.take(hand, thing)` and `app.grabber.release(hand)`. A sleeve sliding out of the album does this: the hand holds the sleeve-in-its-pocket, and when it comes free, the loose sleeve.

A held thing that does something when you pull the trigger asks `app.grabber.pulling_trigger(hand)` (or `app.grabber.trigger_analog(hand)` for variable-speed analog tools like the cordless drill and garden hose nozzle), and any held tool with a thumb lock, safety, or direction switch asks `app.grabber.pressing_thumb(hand)` (the controller's top thumb face button `A`/`X`, or `B` on the right hand), so every single-handed tool can be latched comfortably with grip and operated with one hand, and no behaviour reads a controller itself. Tests swap in fakes with `app.grabber.grip`, `app.grabber.trigger_hold`, `app.grabber.trigger` and `app.grabber.thumb` (or legacy `app.grabber.squeeze`).

An open, empty hand feels a small tick when something comes within reach. A hand pointing at the menu takes nothing.

## Holdables

`godot/lib/interact/holdable.gd` is the base. A holdable is a small node added as a child of the part it moves.

| It has | Meaning |
|---|---|
| `part` | what moves, and what the hand locks onto. Default: the node it was added to |
| `within` | how near a hand must be to take it, in metres. Default 0.08 |
| `enabled` | switch it off and hands pass it over |
| `priority` | where several things are in reach, the highest is taken; then the nearest |
| `measure`, `allowed` | a behaviour's own reach and rule for it, as functions: "this far from the tone arm", "only while the lid is up" |
| `holder` | the hand holding it, or nothing. Only the Grabber sets this |
| `reach(point)` | how far a point is from it. Default: from the box around the part |
| `can_take(hand)` | may this hand take it now? Override for rules like "only while the lid is up" |
| `far_from(point, spread)` | the Grabber's quick first test: is this thing surely out of reach? It measures to a ball round the box `reach` uses (`_reach_frame` and `_reach_box`). A kind that measures `reach` to something else says so there, or the Grabber may pass it over |
| `reach_from(points)` | how near the nearest of a hand's reach points comes to it: what the Grabber measures. Default: `distance` for each point. A kind that can do all the points in one go for less overrides it, with the same answer |

| It sends | When |
|---|---|
| `taken(hand)` | a hand took hold |
| `released(hand)` | the hand let go. Not sent when it passes to the other hand: then `taken` comes again |
| `hit(by, at, speed)` | something struck it: a thrown thing, a shot |

These names are a promise to everyone's behaviours. Changing one is a project decision (see [decisions.md](decisions.md)), not a tidy-up.

Each kind of holdable extends the base and moves its part while `holder` is set. The kinds, in the order they are being built:

| Kind | What it does | Switched on by | Adds |
|---|---|---|---|
| Hinge | swings about a line, between limits, on a real physics joint. Nearly shut, it closes itself and latches. One with `stays` set moves only in a hand, and a knock does nothing to it: a tap's spout | `"hinge"` on a moving part in the spec; every cupboard door has one | `opened`, `shut`. For its sounds: `unlatched`, as it leaves its latch, and `shutting`, `lead` seconds before it is home |
| Carried | a loose thing, pushed toward the hand by physics (R5), keeps its speed when thrown. Frozen where the room put it until first taken or struck | the tag `grabbable` on a prop or a box; a behaviour adds one to a body it makes itself | sends `hit` to what it strikes |
| Knob | twists against a spring and clicks to the next position. One with two stops (a tap handle) turns with the hand instead. One with stops and `ticks` ticks softly (`knob_click`) and buzzes the hand at each of that many even steps, and still turns smoothly: a volume knob. `share()` is how far it is from its first stop to its second, 0 to 1 | `"knob"` on a moving part in the spec | `turned(steps)` |
| FlipSwitch | flick the tip up or down with a finger, or grip it and drag. It snaps across centre and springs back if released early | the behaviour calls `build` with a pivot, tip, tilt and Grabber | `flipped(down, hand)` |
| Cloth | real cloth (a soft body): hangs in folds, gives to hands and thrown things, can be taken by any spot. A `curtain` hangs on rings that slide along its rail: pushed or pulled aside it gathers there in even folds and stays. The rings hold its top edge and the row of points under it. As two rings come closer, that row steps to the room and to the wall in turn, so the cloth between them has room to fold and hangs still (`Cloth._hang_by_rings`). It steps further to the wall than to the room, so a hand pressed on the folds is in front of them. The bit in your hand slips up to 4 cm to hang in its own fold (`Cloth._in_its_fold`). It hangs 5 cm off what is behind it, so a hand knocks it back, and it stops the hand there. It faces into its room, toward the middle of the room's floor, so a curtain hung behind a deep pelmet (the living room's bay) still knows which side the room is. A `rag` comes off when taken or knocked. Its mesh is updated from the physics only while it moves: asleep, it costs nothing to draw (`Cloth._draw_if_moved`) | `"cloth"` on a moving part in the spec | `drawn`: a curtain's rings slid along its rail (`behaviours/shower_curtain.gd` makes each ring that slides heard, where it is) |

| Door | a Hinge in a doorway, taken by a knob or by its free edge while open. It clicks when it latches, stops the walking body while shut, and is pushed aside by it while open. A thumb-turn lock keeps it shut (`godot/lib/interact/door.gd`) | `"door"` on an opening in the spec | `opened`, `shut`, `locked()` |
| DoorKnocker | a heavy brass knocker ring riding in local space on an entrance `Door` leaf: lift up to 80 degrees and release to drop under gravity onto its strike stud with a knock and rebound (`godot/lib/interact/door_knocker.gd`) | `"entrance": true` on a doorway door | `lift_to()` |

| Slide | runs in a straight line on a real physics joint: a drawer, a sliding closet door. Taken anywhere that shows, it follows the hand along its line only, keeps a little speed when let go, and stops at either end with a soft knock. Nearly shut, it closes itself and stays. Loose things lying in it ride along (`godot/lib/interact/slide.gd`) | `"slide"` on a moving part in the spec; every cupboard drawer has one | `opened`, `shut`. `opens_at` makes `opened` come earlier, so that a sound can start with the movement |

| Spin | turns freely about one line, round and round, on a real physics joint: a mobile, a paper roll, a drum, a globe, a fan. A hand turns it, and let go it spins on at the hand's speed, slowing by its drag. A brush of a hand or a thrown thing pushes it. Stopped, it sleeps and costs nothing (`godot/lib/interact/spin.gd`) | `"spin"` on a moving part in the spec | `spun(speed)`, `stopped`, `angle()`, `speed()` |

| Swinging | a body on a joint that hangs from its top or stands on its foot: a ceiling lamp, a hanging basket, the leaves of a plant. Hands and thrown things set it swinging, a hand can take it and bend it aside, and it settles back by itself | `"swings"` on a prop or a moving part in the spec | |

Four more things a kind of holdable can say about itself (`holdable.gd`):

- `locks_hand`: the hand you see locks onto the part. Cloth sets it false: the hand carries the cloth along instead.
- `grip_at(hand)` places the visible hand on a fixture. It also gives a fallback for a carried object when the hand has no mesh.
- `touches(point, near)` checks whether the thing is within `near` metres of a point. The fingers close by it where there is nothing drawn to hold, and round a kind that sets its own `grip_at`. The default is the box round the part. A Carried thing uses its physics shape.
- `let_pass(hand, body)` and `clear_passed(body)`: for a kind whose body hands can bump (a drawer, a leaf, a latched door). The hand that holds it must not also push it, and goes on passing through until it is clear of the whole part.

A Carried thing also tells a behaviour `moving()`: how fast it was going one physics step ago, which is how hard it struck whatever it has just touched (the physics has already slowed it by then). The `squeaky` behaviour squeaks louder for a harder landing with it.

If a thing is switched off (`enabled = false`) while a hand holds it, the Grabber lets go of it. A glass that breaks in your hand does this.

Holdables and buttons in a room nobody is near rest: they do no work each frame until you come near or the room comes into view (`godot/lib/room_view.gd`, described in [architecture.md](architecture.md)). A thing you have moved never rests. A thing in flight wakes the room it is in and the one it flies into, so a thrown thing presses a button in a room nobody is near. So a kind of holdable must not count on running every frame while its room is far away: what happens there must be done by physics or by a signal.

A kind of holdable that can leave its room says so, so it is drawn where it is and not only when its room is (`holdable.gd`):

- `roams()`: true for a thing that can be carried out of its room. Carried things and rags say true. Curtains, hinges, doors, drawers, knobs, spins and swinging things stay put on a joint or a rail, and say false.
- `seen()`: the node whose meshes draw it (a loose thing's room mesh, a rag's cloth).
- `where()` and `heading(seconds)`: where it is now, and where it will be that soon, going as it goes.
- `lies_still()`: not in a hand, and not flying, falling or rolling. A rag has no body to say it has stopped, so the house also watches `where()` for a moment before it counts the rag as at rest.

**Buttons** are not held, so they are not holdables. `PushButton` (`godot/lib/interact/push_button.gd`) is a part a fingertip pushes in: a hand coming near points its finger by itself, the button goes in as far as your real finger pushes, and it clicks once when nearly home. A spec switches one on with `"button"`. The fingertips are worked out once a frame for every button and touch point (`PushButton.tips()`), and a button with no fingertip or moving thing near it does nothing that frame. A behaviour finds it with `PushButton.on(part)`, listens to `pressed` and `let_up`, and sets `stays` for one that stays in (the TV's ON, the toaster's lever).

For a button you press again to release, set `push_to_release` as well. Both range hood switches work this way. The cap rests halfway in. Lifting the finger clear lets the next press reach the catch. Holding your finger there cannot cause a second click.

The garage door button also responds to a knock on its wide plate. Both contacts use `knock` so a single tumbling object cannot start the motor and immediately stop it again. For half a second the button ignores repeat hits from that object. Another object or your finger can press as soon as the spring returns.

**Anything can press anything pressable.** This is one rule, in `PushButton`, and no prop has a case of its own. A button reads what is on its face, never who or what it is:

- **A loose thing presses with its real shape.** Rays from behind the button's face find the side of the thing that is on it, so a book laid flat over a small button presses it, and a corner beside it does not. Only things in a hand or on the move are asked (`Carried.astir`), so a room full of things at rest costs nothing.
- **A thing in your hand presses as a finger does.** It rests on the face, stopped there like at any surface (R5), and the button goes in by as far as your real hand pushes on (`Carried.real`).
- **A thing that strikes it knocks it home.** `Holdable.strike` tells `PushButton.struck` of every hit in the house, after the prop's own `hit()`. A button that is not already `down` and has the striker on its face is pressed, and is seen to go in for a moment. So a prop needs no `hit()` of its own for its buttons.
- **A press comes at the face from in front.** A fingertip that slides in from the side, or comes up from behind, already past the face, moves nothing until it has been out in front of the button.
- **The hand that holds a thing presses none of that thing's buttons.** The other hand does (a remote). Nor does a hand that is taking the thing. The fingertip of the hand it was taken from must be lifted out in front of a button before it can press it. And a fingertip's click on a button that rides on a loose thing is told 0.12 s late (`TAKE_WAIT`): if that hand has shut on the thing by then (`HandGrabber.taking`), it was taking it, and the click is dropped. The button still goes in and the hand still feels the click at once.
- **Touch points** (`godot/lib/touch_points.gd`: a light switch, a keypad key) are pressed by a thing's real shape too, as near as a fingertip must come. A thing has no fingertip to aim, so being near is not enough. A thing in a hand presses when the hand has pushed it on at least 1 cm toward the point, past where something stopped it, and has slowed to a push (under 0.3 m/s; `Carried.pushed_toward`); a thing that strikes right there, thrown or swung, presses too (`TouchPoints.struck`). Carried past a keypad, or lifted off it, it presses nothing. One push is one touch: the thing stays on the point until it is well clear of it, and while it is on one, its knocks are not also told to the prop as hits (`Holdable.strike` asks `TouchPoints.on_point`), so pushing harder or rattling on the wall is not a second press.
- **A row of keys that are not buttons** (the piano's) asks `PushButton.things_on_keys(top, length, depth, keys)`. It gives the underside of each moving thing over each key, as a row of fingertips would be.

A button that is pulled, not pushed, sets `by_grab`: only a hand that takes its grip works it, and fingers or things passing do nothing. A lamp's pull chain is one.

A piece of a prop becomes a Carried thing of its own with `"loose": true` in its split (plates in a rack, shakers on the stove). Its other plain pieces stay fixed to it: the Carried body takes their shapes too, so a hand that takes a decanter by its stopper or a candlestick by its candle lifts the whole thing.

**What things are made of.** Every Carried thing has a material (`"material"` in the spec, `godot/lib/matter.gd`): it sets how heavy it is, how much it bounces, how it slides, what it sounds like when it lands, and whether it breaks. The table there is one line for each material; to change how every glass in the house feels, change the glass line. A thing over 1.5 kg lags behind the hand, more the heavier it is. Heavier still, it also hangs below the hand and is slower to follow and to turn (`Carried._heft`): a 6 kg chair hangs about 2.5 cm, the 14 kg grill about 7 cm, and 20 kg or more 10 cm. A second hand takes most of that back. A landing usually sounds like the surface it hits. On hard surfaces sheet steel clangs and glass clinks. A faster glass drop clatters. Grass and rugs muffle an intact landing. Where the grill's steel leg and rubber wheel come down together, you hear the steel.

**Chairs move.** Every chair, stool and armchair in the house is a loose thing with a real chair's weight: a wooden dining chair 6 kg, a stool 4 to 5.5 kg, an armchair 22 to 25 kg. The couch and the beds stay put. An armchair you can sit in (behaviour `couch`) is taken by its arm or its back; a hand patting its cushion sits you, wherever it has been dragged, as long as it stands upright and still, and while you sit in it no hand can pull it from under you. `t._movable_chair` in `godot/tests/test_house.gd` checks a chair: its weight, that it rests still and sleeps on the floor where it stood, and that "Tidy the house" brings it back.

**Breaking.** A material with `breaks` (glass, ceramic) shatters when it lands, or is struck, faster than that many metres a second. The thing vanishes, chips of its colour fly on and lie where they land (`godot/lib/interact/shards.gd`), and it sends `broke`. A thing in your hand lands no harder than the hand moves: catching up with the hand does not break it. "Tidy the house" makes it whole again.

**Going back.** A loose part of a prop (`has_place`) goes back into its place when let go near it, and sends `put_back`: the pot into the coffee maker, a plate into the rack. Only loose things taller than 40 cm stop the walking body; smaller ones on the floor are walked through, so nothing trips or lifts you.

**Seats.** A seat is a spot that takes whatever is set down on it: `Carried.add_seat(on, at, across)`, with `at` in the frame of the node it is on. A loose thing let go within `across` of it, the right way up or nearly (within about 40 degrees), and not thrown, is stood level, lowered onto whatever is under it, and frozen there, as on its shelf. It stays until a hand takes it or something knocks it. Tipped further than that it is being poured out, and falls as it will. A stove's four burners are seats (`stove.gd`), so a pot set down on a grate does not rock on its bars and tip over.

**A thing in a thing.** A loose part of a loose prop sits in it (the pot in the coffee maker). It rides along until a hand takes it, or until its seat strikes something hard. A hand right on it takes it; anywhere else takes the prop.

**A thing in a drawer.** A loose thing on a drawer floor rides with that drawer. The hand can take it once its near edge clears the cabinet. This keeps a hand on the counter from picking up an item through the wood. As the fingers close around the item, the hand can clear the drawer without driving it down into the next row. The item itself still touches the drawer. Put it down inside any open drawer and it rides there. **Tidy the house** closes the drawers and restores their original contents.

A behaviour with a motion nobody else has uses a plain `Holdable` with its own `measure` and `allowed`, and moves the part itself while it is held. The record player's tone arm, the album's opening edge and things sliding in pockets work this way (`_grip` in `record_player.gd`). If a second prop needs the same motion, it becomes a kind of its own.

`godot/house.gd` gives parts their holdable from what the spec says (`_add_interactions`). So a cupboard door works because the spec says it is one. Nobody writes code for it. The format is in [room-spec.md](room-spec.md).

## Things are physical

Anything can push anything (decision I3). A door hangs on a real hinge, so a thrown bottle or your elbow can swing it. A thing you carry is pushed toward your hand, not glued to it, so it stops at a shelf or a wall (R5).

A thing in your hand that is up against another loose thing pushes it no faster than your hand moves, plus half a metre a second (`Carried.NUDGES`). It doesn't jump to your hand through that thing either (`LEFT_BEHIND`). So a broom pulled out of the closet past the mop in front of it pushes the mop out and lets it fall. Why: a held thing chases your hand as fast as it must to close the gap in one step. Held back by the mop while your hand went on, the broom used to shove it at up to 12 m/s and fling it down the hall.

A thing in your hand never goes through a wall, a floor, a shut door or furniture, even when your real hand does:

- Caught on something and more than `LEFT_BEHIND` (25 cm, more for heavy things) behind your hand, a held thing jumps to your hand. It doesn't when the straight way from its middle to where your hand has it goes into a wall, a floor or fixed furniture, or anything else that stops hands: a shut door or lid, a drawn curtain (`WORLD` and `HAND_WORLD`; `Carried._walled_off`: one ray, asked only when it would jump). It stays on your side, pushed up against it, and the hand you see stays on it.
- Bring your hand back and it follows again.
- Push on until your real hand is 80 cm from where you hold the thing (`Carried.LETS_GO`), and the wall has it: your hand lets go, the thing falls on your side, and the hand you see goes back to your real hand. The 80 cm is measured at your grip, not at the thing's middle, so a mop caught by its head while your wrist turns stays in your hand.
- Heavy things and things held in two hands follow the same rule. When it lets go, both hands let go.
- When the house moves you, rather than your hand moving, what you hold comes along, walls or none: sitting down, standing up, sitting again (`_reseat`), being sent back to the start (`spawn`), and being pulled up a ladder. Each of these sets `Player.moved_at`, and for two physics steps after it (`Carried.JUST_MOVED`) a held thing jumps to your hand as before. Walking with the stick is your own move: a thing caught on a door frame as you walk stays behind, and past 80 cm it is let go. A snap turn is your own move too: a hand swung into a wall by the turn is a hand in the wall.

Why: a held thing used to jump to your hand wherever your hand was, so a hand that went through a wall took the thing with it. That is how a mop ended up down the basement stairs.

Physics layers, in `godot/lib/layers.gd`:

| Layer | What's on it | What it bumps into |
|---|---|---|
| 1 `WORLD` | walls, floors, ceilings, the ground | (nothing: it stands still) |
| 2 `FURNITURE` | one box per prop | (nothing) |
| 3 `STEPS` | the slope over a flight of stairs, for the body | (nothing) |
| 4 `DOORS` | doors in doorways, for the body (they are on `HINGED` too) | (nothing) |
| 12 `HAND_WORLD` | the exact shape of everything fixed | (nothing) |
| 13 `ITEMS` | loose things | `WORLD`, `HAND_WORLD`, `ITEMS`, `MOVING`, `HINGED` |
| 14 `MOVING` | drawers, wheels, hanging lamps, pictures on their nails: things on a joint that hands bump | `ITEMS`, `HANDS` |
| 16 `HINGED` | doors, lids and cupboard doors on a hinge. Latched, also `HAND_WORLD` | `ITEMS` |
| 18 `HANDS` | the hands you see (XR Tools' own layer) | `HAND_WORLD`, `MOVING` |

A door knocks loose whatever it swings into, and pushes it: a chair left in front of the fridge is shoved aside. It strikes the thing as fast as its face moves there: slowly by the hinge, fast at the free edge. So a glass standing just behind a cupboard's glass door is nudged as the door opens, and stays whole.

**Hands and doors** (decision I7). The hand you see never bumps into a door, a lid or a cupboard door as a physics body. It used to, and a light door hit by a hand that had jumped into it (letting go, or catching up with your real hand) was flung open and slammed back. Now:

- **A latched door is a wall** to hands. It is on `HAND_WORLD` while it is frozen, and only then.
- **Held, it follows your hand round its hinge**, as before. The hand you see stays on it.
- **An open hand pushes it.** Each step a door near a hand looks at the hand's three balls (the ones cloth feels, `Hands.add_pusher`) and turns just far enough to keep them out of it, at the speed your real hand goes round the hinge. So a gentle palm nudges a door gently. A push by the hinge counts as if it were 35 cm out, so it can't fling the door.
- **A hand that has just let go pushes nothing** until it is back out on the side it held the door from. Pushed past its stop, your hand may be right through the door; drawing it back doesn't drag the door shut. A ball that jumps into the door (more than 10 cm in one step) is the same.
- **Let go, a door swings on no faster than your hand was going.** A hand that stopped and let go leaves the door where it is.
- **Through a shut door, the hand you see stays on your side** of it, against it, until your real hand comes back (`Player`, `THROUGH_DOOR`).
- **A hole in a leaf is air.** `Hinge.hole` is a way right through it: a car's window, as far as it is wound down. A hand goes through that and neither pushes the door nor raps on it. The rim still counts as the door.
- **What rides on a door** (its knobs, the lock, a cupboard's handle, a dryer's window) is part of its body, so it moves and is solid with the door.
- **Paired cabinet pulls.** `Hinge.set_pull` gives each glass door its own knob. With the doors shut, a palm on a knob takes its door even if the fingertip crosses the seam or reaches the dishes. The frame is still a handhold. Opening the door returns the dishes to normal reach.
- **Costs nothing at rest.** Each step the player looks for doors within 30 cm of each hand you see (`Player._feel_hinges`) and tells them (`Hinge.feel`). Only those wake to watch the balls. A door near a hand is never in a resting room (`godot/lib/room_view.gd`): a hand wakes the room it is in and every room next to it, and a door always belongs to one of the two rooms it joins. The garage's test checks this: its house door rests, then a hand comes to the knob and takes it.

A picture on its nail turns about a line that runs out of its face, not along it. It can't be flung, so hands still bump it the old way, on `MOVING`.

A door doesn't bump into walls or other doors: its joint's limits stop it, which is cheaper and can't jam. A latched door is frozen: it costs nothing and only a hand opens it. A hinge that is latched, or standing open at rest, does no work each frame: its body sleeps, and a hand or a thrown thing that pushes it wakes it. A drawer is the same: it doesn't bump into its own cupboard, its joint stops it, and shut or at rest it does no work.

### Doors

A door in a doorway is a `Door` (`godot/lib/interact/door.gd`): a Hinge with a few things more, all from the spec ([room-spec.md](room-spec.md), "Doors"). A door that isn't in a room's wall (one across the head of a flight, a closet built from boxes) is a part with `"door"` in its hinge, and its knobs ride on it ([room-spec.md](room-spec.md), "Split parts"): it is the same `Door`.

- **Taken by its knob.** A hand within reach of either knob takes it, and the hand you see goes onto the knob, where your real hand is (`Door.grip_at`); reaching for a shut door, its fingers met the face 7 cm short. While it stands open, its free edge is a handle too. A hand on the thumb-turn takes the thumb-turn.
- **It and the body.** The door is also on the `DOORS` layer, which the walking body always feels. Shut and latched, it stops you like a wall, and you can't lean through it. Open, it is a body on a joint, so walking into it pushes it aside (XR Tools pushes what it bumps), and swung into you it stops at you. You are never shut in: it can't latch while you stand in its way. Pulled toward where you stand, a held door stops at you: it never shoves you, which would slide your view. Only a body on the door's own floor counts: standing a floor below its swing does not stop it.
- **Knocking.** A rap on a door knocks: `door_knock`, louder for a harder rap, with a tick in the hand, and the door says `knocked(how_hard)`. Your real hand goes on through a shut door while the hand you see stops at it, so a rap is one of the hand's three balls coming onto the face from in front at 0.6 m/s or more. Slower is a touch. That ball is then in the door or through it: drawing the hand back is no second knock, and it can rap again only once it is back out on the side it came from. A ball that arrives without being seen coming (a snap turn) knocks nothing. A ball where a grab would take the door (within 15 cm of a knob, or on the edge of an open door) is a hand reaching for it, and the hand that holds the door never knocks it. A thing in the hand, or thrown, that strikes the door knocks too (its `hit`). A latched door is frozen, so a knock never moves it.
- **Sounds.** `door_unlatch` as a hand takes a shut door's knob and draws the bolt back, `door_latch` when it latches (quiet when eased shut, fuller when swung firmly), `door_slam` when swung hard into its frame, `door_rattle` when the knob of a locked door is tried, and `knob_chunk` when the thumb-turn reaches either stop.
- **The lock** is a `Knob` with two stops, `[0, 90]`, riding on the door. Turned past halfway, `locked()` is true, and a shut door won't open: the hand holds the knob and nothing moves. Unlocked while the hand is still on it, the door comes with the hand at once.
- **Tidy the house** puts it back at its `start` angle, unlocked.
- **"Doors: All open"** in the settings swings every door in a doorway open to its stop, at an even speed; "All shut" swings them shut again, each clicking home (`godot/lib/doorways.gd`). It counts every door hung in a room's wall and the basement door at the head of its stairs, but not the front door, closet doors, cupboards, lids, mirror cabinets or the fridge. The front door is the way in: you ring the bell and open it yourself, so it stays as it is. A locked door is unlocked first, then opened; shutting them all leaves them unlocked. A door in a hand is left alone, and one taken mid-swing stops there. A door that would swing into you stops short of you, so it never shoves you or shuts you in. The choice is saved: next time the doors start open. "Tidy the house" shuts the doors and then, if the setting says All open, opens them again at once. What rooms are drawn follows by itself, because the room view looks at each door's angle every frame.
- **What it tells a behaviour or a room test.** `opened` and `shut`, as every hinge. `angle()` is how far open it is, in radians, and `set_angle(radians)` puts it there at once. `locked()` says whether the lock holds it, `lock` is the thumb-turn (a `Knob`, or null), and `knobs` are its two knobs. `entrance` is true for the front door (`"entrance": true` in its spec): the way into the house, which the player opens himself. Anything that swings every door open (a setting, a test) leaves it shut. A room test finds it with `t._holdable("<opening> door", "<room>")`.

### Things that spin

A part with `"spin"` in the spec is a `Spin` (`godot/lib/interact/spin.gd`): a body on a hinge joint with no limits, so it turns round and round about one line ([room-spec.md](room-spec.md)).

- **A hand turns it.** Taken anywhere, it turns so the place the hand took follows the hand round the line. A hand right on the line (within 3 cm) holds it still. The hand you see rides round with it.
- **Let go, it spins on** at the speed the hand was turning it, up to five turns a second, and slows by its `drag` and a little friction until it stops.
- **Pushed.** A hand brushing it or a thrown thing striking it pushes it round, as it would push a door. It doesn't bump into walls or its own prop: its joint holds it in place.
- **What it tells a behaviour.** `spun(speed)` each time it is set spinning (let go turning, or pushed while still), in radians a second, plus for counter-clockwise about its axis. `stopped` when it comes to rest. `angle()` is how far it has turned since the room was built, counting whole turns (a paper roll that has unrolled three turns says three times `TAU`), and `speed()` how fast it turns now. A music box that plays while the mobile turns listens to `spun` and `stopped`; a paper roll reads `angle()` while it turns. `spin_at(speed)` sets it going without a hand, as a motor would.
- **Sound.** With a `click`, it plays that sound at each of twelve ratchet teeth in a turn: tick-tick slowly, a buzz when fast (`spin_click` is the shared one).
- **Costs nothing at rest.** Stopped, its body sleeps and it does no work each frame. Anything that pushes it wakes it.
- **Parts riding on it** (`"on"` in the spec) turn with it and are part of its body: a hand takes the mobile by the sun hanging from its arm, or brushes it round by it.
- **Tidy the house** puts it back as it was built, still.

### Water

On PC, lower a fingertip to the wet floor and sweep sideways. The first touch sends out a ring. A faster hand throws up spray and leaves a longer wake. Try dropping a saucepan, dragging it by the handle or rolling the bowling ball across the puddle. The wash follows the moving contact and fades when it stops. Water across the basement grate behaves the same way. The crests and droplets draw water that is still part of the spill. They add no water and carry none to a dry spot.

A spill stays until you wipe it with a torn paper towel or loose rag, use **Tidy the house**, or leave the game. Choose **House → Spills → Dry over time** to let existing and future puddles dry. The game saves this choice.

- **Vessel** measures the opening and the depth. As you tilt it, liquid above the low rim pours out. An open pot can dump in a fraction of a second. A bottle has to let air back in through its neck, so it takes a few seconds. A cap keeps it sealed. Each centimetre of level change tells a floating toy to move.
- **VesselIce** runs on the detailed PC house. Plain water in a portable dish freezes in the powered, shut freezer or outdoors in winter. A little stored cold protects it when the door opens or the power goes out. Heat melts ice before warming water. The freezer runs on a shorter clock than a real kitchen. A timer checks changing contents five times a second and stops when settled. Moving or filling the dish, moving a fridge door, changing season or losing power wakes it.
- A vessel owns all its water, including the ice. Only `free_water()` can pour or be drunk. The drain summary reports `frozen_vessel_litres` as part of `active_vessel_litres`. The two have the same weight. The PC mugs and bowls measure each fill against the inside of the Blender model.
- **Loose ice** is available on PC. Grip the middle of a frozen mug's opening and lift straight up. Stop short and the ice settles back. Grip the side to carry the mug instead. Once clear of the rim, the block can change hands, slide on a table or float in a pan. It melts faster in your hand, in hot water or in a warm oven. Up to eight blocks can be loose at once. Any more stay in their dishes until a slot opens.
- The drain summary counts detached blocks under `loose_ice_litres`. Drops from them count under `falling_litres` until they land. A dish moved out of the way will miss the drop. Blocks and snow melting on a flame count under `melting_litres` until they turn to steam or run off.
- **Water** follows the stream past hands and props into the next vessel or onto a surface. A tap at full flow gives 0.42 litres per second. A wide mouth can release much more. The sound at the lip depends on the opening. The impact sound follows the surface it hits.
- A small stream at one edge can run off there. A larger pool can reach several edges together. Each fall can fill a cup below it. Settled spills stop spreading until disturbed. The water ledger counts what is left and what was wiped, drained or evaporated.
- Each open sink has a strainer. The last film of water swirls into it as the tap shuts off.
- In the detailed PC house, a hot line takes about two seconds to warm up at full flow. Open both taps and the water mixes in proportion to their settings. The hot line cools between uses. A mug catches some of the spray and carries its warmth with it. The rest keeps falling into the bath. Each shower samples its 23 jets in turn so it only needs one stream calculation per physics step.
- The PC baths fill to three quarters in the time given in the room spec. Only water above the overflow opening goes down that pipe. The plug drains faster under a full bath. The ledger measures the actual supply, including the water in a towel under `active_cloth_litres`. Wringing a towel transfers that water back to a bowl, bath or floor. It counts as wiped away only when you tidy up.
- The three PC washbasins have push stoppers. A closed basin holds water up to the small slot below the taps. The ledger lists its upper drain separately as `sink_overflow`. Hands and towels can use the standing water even with both taps off.
- On PC each toilet has two vessels, the tank and the bowl. Both count towards `active_vessel_litres`. To balance a flush, compare changes in stored water and drains against `cistern_supply_litres`. That figure only counts fresh water from the valve. A jug pours its own contents into an open tank. Water over the standpipe goes to the bowl, where a blockage can send it over the rim and onto the tiles.
- **Behaviour `tap`** (`godot/behaviours/tap.gd`) joins them: knobs with stops set the flow from a spout, over basins. A sink, a bath or a garden tap is the same few lines of spec ([room-spec.md](room-spec.md)). A bath's basin has a plug in (`"fills"`): each litre that falls in counts for many (`Vessel.gain`), so it fills in under a minute. While the taps run, its overflow takes more away the fuller it is, so it settles just under the brim; once they are shut the water stays, seeping past the plug only very slowly (`tap.SEEPS`: half in about 12 minutes). A bath may have a drain lever too: turned over, it pulls the plug with a clunk (`drain_lever`) and a gurgle (`drain_gurgle`), and the bath empties (`"drain"`); turned back, the plug is in again.

A stream that could fall into several vessels falls into the smallest: the cup standing in the sink, not the sink.

### Lamps

**Behaviour `lamp`** (`godot/behaviours/lamp.gd`) is a lamp any room can have, from its spec alone ([room-spec.md](room-spec.md), "Lamps"). Each press of one of its buttons switches it. A pull chain is a button too, one that goes down a long way and springs back, with its cord riding on its ball. The chain is `by_grab`: a hand takes the ball (a squeeze begun on it) and pulls it down, and that is one click. A fingertip coming down over the ball, a hand brushing past, or the hand going back up after a pull, move nothing. A room test pulls it by taking `chain.grip` in a fake hand at `chain.part`, moving that hand by `chain._into * chain.travel`, and letting go. Lit, its shade and bulb are drawn with `godot/shaders/glow.gdshader`: unshaded, so they stay bright when the room goes dark, like the TV picture. Each is its own colour in the room's light, pushed toward the lamplight that comes through it. That light takes the cloth's colour (`lamp.through`): a red shade glows a warm red and a cream one cream, never white. Nothing is lit for real (House.light explains why). A lamp with `ceiling` in its name also switches its room's lights with `house.light(room, on)`, and follows them: House sends `lit(room, on)` whenever a room's lights change, so the room's light switch puts the lamp out and the lamp's chain turns the switch over. Other lamps ignore the room's lights. A room with a dimmer instead of a switch (behaviour `dimmer`, below) turns its lights down in steps with `house.dim(room, level)`; any level above off counts as on, so its ceiling lamp stays lit until the last step. The lamp does nothing between presses: no work each frame (its buttons watch for fingertips, as every button does). A `grabbable` lamp with a cord (the TV room's, the living room's) is carried anywhere: within the cord's reach the plug stays in; further, it comes out and the lamp goes out. Its cord is worked out only while the lamp or its plug is in a hand or moving.

### Dimmers

**Behaviour `dimmer`** (`godot/behaviours/dimmer.gd`) is a round knob on the wall that turns a room's lights down in steps ([room-spec.md](room-spec.md), "Lamps"). The knob is a `Knob` with two stops: it turns with the hand and stays where it is left. The turn between the stops is shared into four steps; each step it passes ticks (`dimmer_click`) and paints the room darker with `house.dim`. At the far stop the lights are off, and the room's ceiling lamp goes out. "Tidy the house" turns it back to full. It does no work each frame: it listens to the knob's `turned`.

### Volume

A TV and a record player each have a volume knob: a Knob with two stops and `ticks`. Each `SpeakerFeed` has a volume on its out bus (`feed.loudness(db)`); at or below `SpeakerFeed.SILENT` (-60 dB) it is muted. `SpeakerFeed.volume_from(knob)` turns a knob into decibels: as the room starts it plays as recorded (0 dB), clockwise to its stop is 6 dB louder, and anticlockwise it fades evenly to silent at its other stop. "Tidy the house" puts it back as recorded.

### The TV's remote

On PC, grip the remote in either hand. The buttons turn up toward your thumb. Nudge that hand's stick up or down once per channel. Nudge left or right for volume and hold to repeat. Pull the trigger for power after you've picked it up. The matching button sinks and you feel a click. The other hand can still press the keys.

The stick in the hand holding the remote takes a break from walking or turning. The other stick keeps its usual job. You can change channels while seated. Centre the stick after you let go or pass the remote to get movement back. Opening the menu pauses the thumb controls.

`RemoteControl` (`godot/lib/remote_control.gd`) puts buttons on a Carried thing: `RemoteControl.make(thing, layout, house, words)`. Each button is a `PushButton` riding on it, pressed by a fingertip of the other hand, on the button itself (8 mm from its middle). Taking it, holding it and passing it from hand to hand press nothing: the hand that holds it presses none of its buttons, and a finger sliding across it is no press (the rule for all buttons, above). The trigger of the hand holding it presses the first button (power), once per pull, through `app.grabber.pulling_trigger`, but only a pull that starts after the remote has been in that hand for 0.4 s (`SETTLE`): a hand closing on it shuts its grip and then its trigger, and that is taking it. Each press clicks and sends `pressed(key)`. The TV makes one on the `tv remote` lying in its room, with power, channel up and down, and volume up and down. It answers from up to 6 m away, as its own knobs do: a channel button switches it on, or steps the episode; a volume button turns its volume knob by one tick's worth.

Its buttons are drawn under the remote, so they move with it. Each is a chunky cap with its mark moulded on top: the power sign, an arrow, a plus or a minus. They all share one material, their colours being in their meshes, and each stands 4.5 mm proud and goes in 3.5 mm, so you see which one you pressed. The words POWER, CH and VOL are printed beside them (`Label3D`), drawn only within 1.5 m. The body itself is a model, `models/tv_remote.glb` (`tools/blender/make_hero_models.py`). While nobody holds it, the remote does no work each frame: a hand taking it wakes it, and it sleeps again when let go. Like every button in a room, its buttons rest while nobody is near the TV room: carry the remote far from it and its buttons do nothing until you come back.

### Sitting

**Behaviour `couch`** (`godot/behaviours/couch.gd`) lets you sit (decision R8). From the couch's own shape it finds the seat (the low, flat part along its front) and shares it into cushions about 0.5 m wide. Each cushion is a plain Holdable that never locks the hand, at priority -1, so a remote lying on the arm is taken first. Taking one calls `app.player.sit(eye, facing, stand)`:

- The view fades out (`Player.SIT_FADE`, 0.3 s), the walking body is switched off, so the couch can't push you, and you are moved so your eyes are at the seat's eye point, 1.15 m over the floor and 0.2 m in front of where the back rises. You face the room's TV if it has one in front of you (`screen_middle()`), or straight out of the couch. Then it fades in.
- Your real head still moves the view, so you can lean to the arm.
- Push the stick, or move your head 0.65 m across the floor from where you sat, and you stand up: a fade, and you are on the floor 0.35 m in front of the seat, at the height you stood at before.
- Snap turning does nothing while you sit.
- Anything in your hand comes with you. The hand moves with you, and a held thing left behind in the couch's arm comes to the hand (`Carried.LEFT_BEHIND`), even through the arm: sitting is the house moving you, not your hand going through it (`Player.moved_at`, "Things are physical"). So you can pick up the remote first and then sit.

The seated height is the same however tall you are and whether you sit or stand in your real room. It is measured as you sit, from how high the headset is. If you then sit down for real (or get up for real), your head stays well away from the seat's eye height: 0.25 m or more (`Player.RESEAT_DROP`), with your head still over the seat (within 0.3 m across the floor). After 1.5 s of that (`RESEAT_STILL`), the view fades and your eyes are put back at the seat's. A quick duck does not count, and nor does leaning out to the arm or a table. Sit down for real first and the view never needs it.

### Climbing

A fixed box tagged `"climb": true` can be taken like any other holdable. After the Grabber locks the visible hand to it, an XR Tools movement provider (`ClimbMovement`, `godot/lib/interact/climb_movement.gd`) uses the tracked controller to pull the body in the opposite direction. The latest held rung leads while two hands are on the ladder. Let both go and gravity resumes. Climbing uses body collisions, limits how fast a pull can move you and adds no launch velocity when you let go.

The top of a climb is different, because in VR your legs can't step you up onto a ledge. Let go of the last hold with your head above a floor just ahead of you, and your feet no more than 0.6 m under it (`MANTLE_RISE`), and you are lifted onto that floor in 0.35 s: up first, then across, eased at both ends (a mantle). It looks straight ahead of where you face, then to the sides (you may be looking at a side grip), for a spot wide enough to stand on, and it only goes if your body has room all the way there, so a railing or a wall in between rules it out. Let go lower down and you still fall. Let go of a rail while you stand on a floor and nothing happens. The check runs once, as you let go; nothing runs while you climb or stand.

The treehouse has grips beside the landing opening that reach about 1 m above the deck, like the rails of a real ladder. One pull on one, from the shoulder to the hip, brings your feet near the deck; let go and you are stood on it. To climb down, stand on the landing with your back to the edge, take a grip, push it away (your body goes back over the edge) and up, then go down the rungs. Sit on the hammock using the same fade as a couch. The fabric keeps still while you sit.

### Hanging lantern

Take the camping lantern by its handle. It comes off the ceiling clip with its light and ink. Pull the trigger while holding it by grip to switch it off or back on. Drop it away from its clip and it lands like any other metal prop. Release it near the clip and it goes back to swaying. "Tidy the house" hangs it up and lights it.

`Carried` handles the grab, drop and return. The breeze moves the frozen body around the handle only while it hangs. One small light travels with the globe. The fixed wood near the hanger uses `lantern_wood.gdshader` to draw soft shadows from the four bars, hoop and cap, with a warm fill for reflected light. It projects from the moving globe in both eyes. Other props receive light without casting shadows. There is no shadow map.

### Cords

`Cord` (`godot/lib/cord.gd`) draws a curly cord between two things: a tight coil at rest that stretches and sags as its ends part. `cord.join(phone, point, handset, point, colour)`, each point in that node's own frame. It is drawn, not simulated: it pulls on nothing.

### Sounds

`Sounds.play("toaster_ding", at)` (`godot/lib/sounds.gd`) plays `godot/sounds/toaster_ding.ogg` or `.wav` once, at that place. A name with no file is silent, so a behaviour can ask for a sound before anyone has made one. Landing and breaking sounds are named for the material: `land_glass`, `break_glass`. Every file, where it came from and how to replace one with a better recording is in [godot/sounds/README.md](../godot/sounds/README.md).

`Sounds.note("note_music_box", at, 4)` plays one recorded note as another, that many semitones up (or down, below 0), so a xylophone or a music box needs one sample. `note_music_box` is C5. The piano has a real recording for every third key (`piano_c4` is middle C) and plays each key with the nearest, a semitone up or down at most (`behaviours/piano.gd`), because a piano note pitched far sounds thin and wrong. `Sounds.play` takes a `pitch` too (1 as recorded, 2 an octave up), after `loud`.

Sounds fall off with distance (`Sounds.REACH`, or `Sounds.CARRY` for the few made to carry), and walls, doors and floors muffle them (`lib/sound_walls.gd`, architecture.md, "Sound through walls"). A behaviour needs to do nothing for that. A 3D sound of its own (an `AudioStreamPlayer3D` it makes) is muffled too; left at Godot's default reach (`unit_size` 10, no falloff in a house) it gets `Sounds.REACH`, and one that sets its own `unit_size` keeps it. On a bus of its own, the bus is sent through the walls of the room the sound is in, so give a bus of your own to one room's sounds. A plain `AudioStreamPlayer` (not 3D) is heard everywhere, as it is.

Use recorded sounds for physical actions. Add the creator, source, licence and edit notes to the [credits](../godot/sounds/CREDITS.md). Only the listed electronic signals can come from the [tone generator](../tools/sounds/README.md).

### Hits

Anything that strikes something calls `Holdable.strike(body, by, at, speed)` with the physics body it touched. A carried thing does this by itself when it lands faster than a gentle touch, and gives the point of its own shape that touched, not its middle, so the key or button under that point is the one struck. A shot would do the same.

- If the body belongs to a holdable (a door, a loose thing), that holdable sends `hit`.
- If it belongs to a fixed prop, the prop's behaviour is told, if it has a `hit(by, at, speed)` function. A hit on a part goes to its prop.
- A carried thing that lands on a touch point has touched it (`TouchPoints.struck`), and that is its press: the hit is then not told to the prop as well.
- Last, any button the striker landed on is knocked home (`PushButton.struck`, above).

So a TV that changes channel when shot is one small function in `tv.gd`, with no knowledge of guns.

A bare hand rapping something (a knuckle, a fingertip, the palm) plays the struck surface's knock (`lib/surface_knocks.gd`) and tells no behaviour. A part that sounds for itself sets the meta `voices_contact` (no house knock) and `knocked`, a function taking the point and the speed, which the rap calls: the door chime's tubes (`behaviours/door_chime.gd`).

With PC detail on, a rap on tile feels sharp and a pat on a towel feels soft. A spill or soaked towel leaves the hand or the end of a prop damp for a few seconds. A blow in standing water makes rings where it lands. Tap a mug as you fill it to hear the note drop. Only liquid ripples. Pick up a hot pan of water for a longer low pulse, or a frozen drink or a loose piece of ice for a short high one. The grip stays the same.

Hands pass through loose things so small things stay easy to pick up. Building blocks marked `swattable` are an exception. Sweep an empty hand sideways into a block to knock it loose. Approach slowly to take it. Doors do feel hands: they turn out of their way (above).

### The hall clock and keys

The grandfather clock counts the hour using the same house time as the mantel clock. Noon and midnight each have twelve strokes. Knock each brass weight separately, then tap the wood beside it. The weights sound at the point of contact. The deeper hourly sound comes from behind the dial.

The Grabber holds the key ring. Two keys and a fob swing on separate ball joints. When a dropped bunch comes to rest on a rigid, level surface, the game checks its lowest point against the surface. It corrects any sinking by moving all four pieces together. Try taking it in the other hand after it settles.

### Mittens and snowballs

Two red mittens hang below the chime by the front door. Grip either one with an empty hand. It slips on and leaves that hand free. Grip either empty peg with a mittened hand to hang it back up. Tidying returns both.

Hold the trigger in snow to pack a ball. Your thumb and fingers close around it. Turn your palm up to see it, then swing and release. This works with bare hands too.

### The umbrella

The folded umbrella stands by the front door. Take the handle in either hand. Press that hand's trigger once to open it and again to close it. If the ribs would hit the door frame, the hand gives a short pulse. Move into the open and try again.

The Grabber holds the pole like any other carried prop. `behaviours/umbrella.gd` follows the trigger edge and swaps the folded shape for the open canopy. Tilt the rim into the wind. Lean out to hear the open rain again. Hold it over a bucket to keep new rain out. Tidying folds it and returns it to its stand.

### Wind through the kitchen window

On PC choose **Hurricane** under **Weather**. This brings lightning flashes and thunder. In the first band, take the rail over the kitchen sink and raise the lower pane. Hold a mug under the spray just inside the sill. Lower the pane to stop the spray. Leave it up through the lull and watch the wind change direction. The front windows now face the rain.

In the back yard, set the empty sand bucket in an open spot. A gust can roll it along the lawn. Try it again with plenty of water in the bucket, or hold it by hand. The three blocks, the dog's bowl and the chew bone can move too. Choose **Clear** to stop the wind. Use **Tidy the house** to put the toys back.

### The basement during a hurricane

On PC, look for the round grate on the floor in front of the laundry sink. Choose **Hurricane**. Watch the water rise behind the slots. The green light turns amber when the pump starts. During a close strike the pump stops. Water can spread over the concrete while the power is out. The lights may blink on briefly. The pump waits for steady power.

Try leaving the laundry basket over the grate once the floor is wet. The pump can empty the well but the puddle stays above it. Lift the basket to let the water run back. **Clear** stops the storm and restores power. **Tidy the house** clears the spill and returns the basket. If the hurricane is still going, the well can fill again.

### Downpipes

In rain, put a hand in the stream just above a small grate. The water should run off your fingers and pulse the controller. Leave an upright mug there and take your hand away. The mug continues filling. Water that goes into the mug must be deducted from the amount reaching the street drain. Test this with the rain-runoff room check.

## What a behaviour still does

Only what no other prop does. It listens to signals and never reads the squeeze:

```gdscript
func setup(prop: Node3D, main: Node) -> void:
	var door := prop.find_child("moving fridge door", true, false)
	var hinge: Hinge = door.find_children("*", "Hinge", false, false)[0]
	hinge.shut.connect(click.play)
```

If two props need the same motion, it belongs in a holdable, not in both behaviours.

What a behaviour draws itself (a stand, shelves) gets the house's ink with `app.house.outline(mesh)` and `app.house.box_lines(parent, box)`.

A behaviour with a `tidy()` function is told when the menu's "Tidy the house" is used. One with `hit(by, at, speed)` is told when something strikes its prop.

### When the lights go out

With PC detail on, a nearby lightning strike cuts the power for ten seconds. The lights come back briefly and go dark again. The wall switches, dimmers and hood buttons stay where you leave them. Try turning one off during the blackout. The camping lantern still works.

The toaster pops up early. The microwave forgets its cooking time but the door still opens. The bedside clock keeps its alarm setting. The stove's gas rings keep burning and the oven gradually cools. Turn the oven dial to off before starting it again. The blender and coffee maker need a fresh press.

The washer picks up where it stopped if its lid stayed shut. The dishwasher waits for a closed door. Press Start to continue drying. The garage door stops in its tracks and the next press raises it. The doorbell releases its plunger once. You can still tap either chime by hand.

The stereo needle stays in its groove. Press Play after power returns. A tape halfway in or out finishes moving, then waits. The TV stays off.

For room behaviours, add `supply_changed(powered: bool)` to handle a cut and a steady return. The house connects it during setup. Check `app.house.appliances_on` before starting a motor. Lamps follow `mains_changed` so they also catch the brief flicker. Run `python tools/test_godot.py --pc-detail --room power,media-power,house-time` to check both kinds.

### Adding something new: a checklist

Before a prop is called done, run `python tools/check_sweeps.py <room>` and go through the per-prop list in [architecture.md](architecture.md), "Sweeps".

1. Can the spec already say it? A door is a `hinge`, a drawer is a `slide` (or a cupboard's `drawers`), a tap handle is a `knob` with `turns`, a lever is a `button` with a long `travel`, a wheel or a fan is a `spin`. Then there is no code to write.
2. If it needs a behaviour, it listens to signals and never reads the squeeze.
3. If it is a motion a second prop will want, make it a kind of holdable in `godot/lib/interact/`, with a check in `godot/tests/test_interact.gd` and one in the gym.
4. Add what a hand does with it to `godot/tests/test_house.gd`, and a line under "What must still work" below.
5. Look at it from where a player would stand (`--shot`, below), then in the headset. A test that passes is not a look.

## How the old behaviours were moved over

The fridge, the TV and the record player were written before this, and each read the squeeze itself. They moved over one at a time:

1. Hinge: the fridge doors and the kitchen cupboards. *(done)*
2. Carried: every `grabbable` prop in the house. *(done; the record player's own copy goes in step 4)*
3. Knob: lifted out of the TV. *(done)*
4. The record player: its lid is a Hinge, the album, sleeves and discs are Carried, and the tone arm and pockets are plain Holdables. *(done)*

No behaviour reads the squeeze any more. Don't write a new one that does.

### What must still work

Check these in the headset after changing anything about grabbing. They describe how the props felt before the move, and `godot/tests/test_house.gd` walks through most of them with fake hands.

**TV room** (`godot/tests/rooms/tv-room.gd`)
- Take the TV's volume knob and twist your wrist clockwise: louder. Anticlockwise it ticks down to silent at its stop. It stays where you leave it. The record player's volume knob works the same on the records.
- The remote lies on the couch's south arm. Pick it up. Press its buttons with a fingertip of the other hand: power, channel up and down, volume up and down. Each clicks, and the set's volume knob turns with the volume buttons. Pull the trigger of the hand holding it: power. Drop it: it lands and lies still.
- Squeeze a hand on a couch cushion: the view fades and you sit there, eyes 1.15 m up, facing the TV, the remote's place in reach. Push the stick, or walk away in your real room: you stand up in front of the couch.

**Fridge**
- Take either door anywhere and swing it. It turns on the side away from the handle, up to about 115°.
- It stays where you leave it. Nearly shut, it closes itself with a click.
- The hand you see stays on the door while you hold it.

**TV**
- The ON button goes in and stays in. OFF pops it back out. A button moves by as far as your real finger pushes.
- Your finger points by itself as it nears a button.
- Squeeze at a knob and twist your wrist: the knob strains, then clicks to the next position. Letting go early springs it back.
- Sound comes from the set's small speaker, quieter as you walk away. The menu's "TV speaker" changes how it sounds.
- The box on top shows the season and the episode. The menu's "TV and record displays" switches it off.
- Switched off, the picture collapses to a line, then a dot.
- Take the plug from the wall outlet: the set goes off and ON does nothing. Push the plug back into the outlet and it works again. The cord pulls the plug from your hand at its full length.
- Swing an antenna: the picture tears and fills with snow, and stays so. Near its middle the antenna catches there and the picture is clear.
- Sweep a hand through the air between an antenna's bends: it meets nothing. Only the wire you see stops it (`Hinge.as_wire`).

**Phone**
- Lift the handset: a clip or the dial tone plays from it, faint at arm's length and clear at your ear. Put it back and it hangs up. Let it go anywhere on or in the phone, a little off the cradle, and it drops into the cradle and hangs up too. It never ends up inside the phone.
- Pass the handset from hand to hand, then drop it on the phone from above: it lands on the phone, not in it.
- The handset comes off its cradle cleanly and stays steady in your hand. In a hand it passes through its own phone, so the cradle it lies in never catches it (`phone.gd`, as a record and its stand). In the TV room that includes the side table, which is one piece with the phone. Everything else still stops it, a lamp or a table beside it too, so nothing stands in the way from the cradle to your ear (`tests/phone_lift.gd`).
- The kitchen's wall phone hangs between the fridge and the hallway arch. Its handset hangs on the arch side, where there is room. Take it by the middle or either end, with either hand, and turn it to your ear on the way up: it stays steady in your hand and never reaches the fridge. Turn it right round while it still hangs against the wall, and the wall stops its far end, as it would stop a real one.
- All twelve keys are on the phone's face: up the sloping front of a desk phone, upright on the wall phone. Press one: its tone, then its clip. With no clip for that key, the dial tone.
- A curly cord joins the handset to the phone, and stretches wherever you carry it.
- The bedside keypad clears the pink housing all the way to the bottom row. The phone uses [local calls](audio-and-clips.md) from the bedroom first, then the TV room, then the kitchen. Lifting the receiver clears the lamp and pull chain.
- Both drawers on each bedside table pull toward the foot of the bed. The clock, lamps and phone stay on their tops.

**Kitchen**
- The plates and the cup come out of the dish rack, and the salt and pepper off the stove. They can be thrown.
- Bat the hanging lamp or the fruit basket: it swings, and settles in about ten seconds. Its black outlines swing with it.
- The plant in the TV room: each leaf moves by itself and springs back, and the whole plant sways a little.
- The pot comes out of the coffee maker. Take the coffee maker by its top and the pot rides along; throw it and the pot flies out.
- A cup dropped on the floor lands dead; walk over it and nothing lifts you. A chair is heavy in the hand: it hangs a little low and lags. The grill in one hand hangs lower and swings round slowly; take it with both hands and it comes up.
- Look between the two shut fridge doors, including from the side. You should see the frame. Open just the freezer and the lower shelf should stay out of reach.
- In the detailed PC house put a half-full mug of water in the top compartment and shut it for twelve seconds. Try the same in the lower compartment. Turn both mugs over and look for a stream only from the lower one. Put the frozen one upright indoors and try again after it thaws.
- Try lifting the frozen block from the top. Pass it between hands, hold it above an empty bowl and move the bowl away before a drop arrives. Put a small piece in a pan of cool water and watch it bob. Try it again in hot water and compare how fast the block shrinks. A hand that has just held melting ice makes a softer tap.
- Lift the red six-pack by the handle and shut the fridge. Take one bottle by the neck with your other hand. Check that you get the one under your palm, even with a finger on its neighbour. Put it upright in an empty pocket. An occupied pocket should block it. Turn the pack upside down to empty it. Tidy as the bottles land and check that all six return intact.
- Press a hand on a curtain, drawn or gathered, open or as a fist: the curtain is knocked back and the hand rests on it. No cloth comes out in front of the hand, and the hand does not go through. The hand carries three balls that only cloth feels (`godot/lib/pusher.gd`), and a curtain keeps them from pinning it against the wall, which would squeeze it out past the hand (`Cloth._keep_off`).
- Brush a hand along a curtain, or take it and pull: it draws along its rail, gathers, and stays there. Hold the gathered curtain still after a fast pull: its free edge swings back once, and nothing flickers beside your hand. Let go of it: within two seconds its folds hang straight and it is quite still. "Tidy the house" spreads it again. It never swings through the wall or the window.
- The rag lies over the oven door's bar and hangs down both sides of it. Take it, or knock it: it comes off and lies where it lands. "Tidy the house" hangs it back.
- Turn a tap handle, with your hand held any way: water runs, more the further you turn, and turning it back shuts it off. Every sink, tub and shower follows the mirrored US convention: hot (red) on the left turning counter-clockwise, cold (blue) on the right turning clockwise. In the kitchen the handles are wrist levers well to each side of a tall centered straight-ahead spout: a hand on one takes it, never the spout, and a glass or pot fits under the spout with room to spare. Take the spout and swing it left or right: the water goes with it across either basin, and the spout stays where you leave it. Knocking the spout does not move it. It fills the sink, which drains. A glass under it fills briskly, and pours when tipped. Put a hand or any solid thing (a tilted plate, an upside-down cup, an open door) in a falling stream and the water sheets downhill to its edge and runs off; your other hand or another prop held under that run-off deflects it again in a chain (`Water.MAX_DEFLECTIONS`), into an offset mug, the sink, or onto the floor. Tear off a paper towel and wipe up the spill on the floor.
- Take the glass out of the dish rack: the hand is on the glass, with its fingers round it. A shaker is held tighter than a glass.
- A glass or a plate thrown hard breaks into chips. Set down gently it doesn't, and neither does one that bumps the counter in your hand. "Tidy the house" makes it whole.
- Push the toaster's lever down. It stays down, then pops up with a ding. On PC, pinch the ridged blue dial and twist clockwise for a longer cycle. There are seven marks. Change it mid-cycle to adjust the remaining time. Look through the slots to see the lift move and the wires warm up. Lift either slice by its crust. Let go above a free slot with the rack up to put it back. Only the bread inside browns. Run a second cycle for darker toast. A power cut leaves each slice as brown as it got. Pick up the warm case for a longer pulse. A power cut releases the lift without the bell and the wires fade to dark.
- The stove's dials turn and the microwave's door swings.

**Half bath**
- In PC mode, press the silver cap in the washbasin. Run a tap until water reaches the little overflow under the spout. Turn the tap off, dip a hand or a towel and press the cap again to drain it. A grip on the cap works too.
- Try the blue valve under the toilet tank. Turn clockwise and flush twice. The first flush empties the tank. The next press clicks. Lift the porcelain cover, turn the valve back and watch the orange float rise. Hold the float up to stop the refill or down to keep water running through the standpipe. Release the cover near the rim to seat it.
- Drop a short piece of toilet paper through the seat and flush. Now try a folded kitchen paper towel. It can block the trap and send water onto the tiles. Reach into the bowl to pull it out. The level drops and you can wipe the floor. These controls also work in both upstairs bathrooms on PC.
- Lift the toilet's lid by its front: it stays up. Only then can the seat be taken; lift it, lower it, then the lid. Each clacks shut.
- Push the flush handle down: a rush, the water swirls and sinks, then fills again with a hiss. Pressing again mid-flush does nothing.
- Take the end of the paper and pull gently: it comes out and the roll turns. Tug sharply: it tears and the hand holds a loose piece. Spin the roll: paper unrolls.

**Basement**
- Press the cream switch on the red lamp. The bench lights up even with the ceiling bulb off.
- Tip the level to send the middle bubble uphill. Roll it around the long rail and that bubble should stay centred. Stand it on end to use the plumb vial or tilt it 45° for the diagonal vial.
- Lift the hammer, wrench, screwdrivers or ruler off the board. Let go by the matching hook to hang a tool back up.
- Pull any of the three silver handles. Use the other hand to take the tape measure, shop rags or small paint tin. The drawer hides its contents from your grip when shut.
- Lift the washer's lid by its front, or swing the dryer's round door open: each stays where you leave it, and shuts with a clunk.
- Take a drum by its rim and move the hand round: it turns, ticking, and runs on a little when let go.
- Twist a dial: it clicks round. Press the red button with the lid or door shut: the drum turns by itself and rumbles for six seconds, then the buzzer. Open up mid-run and it stops; press it while open and it only buzzes.

**Kids' bathroom**
- On PC, grip the metal stopper on the floor of the tub. You should see the grate and hear water run out. Grip it again to close it. Let a hot shower run, then turn it cold. Wipe the mist off the cabinet. The mirror next door should still be clear.
- Turn the tub's mirrored hot (left, counter-clockwise) or cold (right, clockwise) handle (on the west wall over the tub): water runs from the spout and the tub fills, rising a good way in a few seconds and settling just under the brim in about 25 seconds. Pull up the diverter pin on the spout nose to send the stream out of the overhead shower head; shut the taps off and the diverter drops back down while the bath water stays, going down only slowly.
- Take the shower curtain by its hem and pull it along, or push it aside with a hand: it slides on its rod, and you hear each ring that slides: single ones when slow, a run of them when fast. Drawn aside, a hand reaches into the tub.
- Take the mirror cabinet's door by its edge: it comes off its catch with a click and swings open on the shelves. Bring it back nearly shut: it closes itself and snaps home.
- The toilet and the sink work as the half bath's.
- Flick the red lever on the side of the tank down towards Australia or up towards the USA. You can also grip the tip and move it. The swirl reverses even during a flush. Poking straight in leaves the setting alone.

**Homer and Marge's bathroom**
- In PC mode, run a hot shower. Hold a mug under one side of the spray. Wipe the mirror with your palm, then try a dry towel. Let the steam fill the patch again. Stop the tap and watch the glass slowly clear as the bath cools.
- Take the coral or lilac towel by the grip. Dip an end in the tub and lift it clear. The cloth darkens, gets heavier and drips. Squeeze the trigger over the tub to wring it out. Try wiping a large spill with a soaked towel, then wring it out and wipe again. A wet towel leaves more mist on the mirror than a dry one.
- Draw the shower curtain along its rail by its hem, or brush it aside: its rings rattle and it gathers at the wall. A hand by the duck on the rim takes the duck, not the curtain.
- Turn a mirrored bath tap (hot on the left counter-clockwise, cold on the right clockwise): water runs into the tub (or out of the overhead shower head when the spout's diverter pin is pulled up), which fills in under half a minute, settles just under the brim and keeps its water. Turn the drain lever on the tub's end: a clunk, a gurgle, and it empties.
- Turn either tap under the mirror. Water runs into the oval sink and drains away. Lift either toothbrush out of its hole. Open the cupboard below and take out the washcloths.
- Pull the mirror cabinet open above the sink. Take the hairspray, shaving cream, pills or toothpaste off the shelves. Swing it back until it clicks shut.
- Pull a towel from the rail or the robe from its peg behind the door. Lift the hamper lid by the knob below the linen shelf.
- Pull the end of the toilet paper to unroll it. The round goldfish picture lifts off the wall.
- Take the rubber duck off the tub's rim: handling it gently is quiet. Pull the trigger while holding it to squeeze it: it squashes and squeaks (one of fifteen real takes). Throw it: it squeaks once or twice as it bounces on the floor. Drop it in the bath water: it bobs up and floats, upright, and goes down with the water as it drains.

**Stairs**
- Push the stick at the foot of the front hall's stairs: you glide up to the upstairs hall, with no jolts, and back down the same way. The side and the back of the stairs stop you like a wall.
- Upstairs, the banister of the landing stops you: you can't walk or lean off it into the stairwell. A hand rests on its rail and feels each baluster.
- The closet door at the far end of the front hall swings open like a cupboard's.

**Lamps**
- Press a lamp's button, or take its pull chain's ball in your hand and pull down: it clicks, and its shade and bulb glow. The chain springs back. Press or pull again and it goes out.
- A ceiling lamp's chain darkens and lights the whole room, as a light switch does. A lit lamp stays bright in a dark room.
- Throw something at the chain or the button: it works it. At the shade: nothing. "Tidy the house" puts each lamp back as it started.
- Switch on the living room's standing lamp at night: its red shade glows a warm red, brightest by the bulb, not white.
- Take the standing lamp by its pole and carry it into the room: its plug stays in. Carry it across the room: the plug comes out and the lamp goes out.

**Dimmer**
- Take the dining room's dimmer knob and twist anticlockwise: it ticks at each step and the room gets darker. Right round, the lights and the chandelier go out. Back clockwise, they come up again. "Tidy the house" turns it back to full.

**Doors**
- Take a door by its knob and swing it: it follows the hand and stops at its `max`. Let go nearly shut and it closes itself with a click.
- Swing it slowly and quickly. It stays quiet until the wood meets the frame. Swing it shut hard to hear a slam. Throw something at an open door and it swings.
- Walk into a shut door: it stops you. Walk into an open one: it gives way.
- Turn the thumb-turn a quarter: the shut door won't open, and its knob rattles. Turn it back and it opens. "Tidy the house" shuts and unlocks it.
- Reach for a knob: the hand you see closes on the knob itself, not on the door's face short of it.
- Pull a door toward you, push it away, walk it round, let go mid-swing: it never kicks, slams back into your hand, or flies off faster than your hand moved it. Draw your hand back after letting go: the door stays.
- Push an open door with an open hand: it swings away at the speed of your hand. Push a shut one: the hand you see stops at it and stays on your side.
- Pull a door toward where you stand: it stops at you, and your view doesn't slide.
- In the settings, set Doors to All open: every door in a doorway swings open, the locked bathroom ones too, and the rooms behind them show. Closets stay shut, and so does the front door. Hold one door and set All shut: the rest shut, the held one stays in your hand.
- The same for a cupboard door, the fridge, a mirror cabinet and a toy box lid.

**Drawers**
- Take a drawer by its front and pull: it comes out with the hand, along its line only, and stops at its end with a soft knock. Let go while pulling and it runs on a little.
- What lies in it comes out with it. Take that out, drop it back in: it lies there, and goes in with the drawer.
- Push it nearly shut and let go: it closes itself with a bump. A hand resting on top of the chest doesn't take the drawer under it.
- "Tidy the house" shuts every drawer and puts back what was in it.

**Things that spin**
- Take the gym's wheel by its rim and move the hand round: it turns with the hand, and ticks. Let go while turning and it spins on, then slows and stops.
- Slap it, or throw something at it: it spins. A hand held on its middle holds it still.
- "Tidy the house" puts it back still, its stripe where it started.

**Maggie's room**
- Take the mobile over the crib by anything hanging from it and turn it, or slap it round: a lullaby plays on a music box, as fast as it turns, and slows and stops with it.
- Tap a xylophone bar with a fingertip, or strike it with the little mallet: it rings, the long bar lowest.
- Set a block on top of the little tower: it stays. Sweep an empty hand or another block through the tower and it falls.
- Pull any of the seven changing table drawers by a knob. Hold one open while you take a teether with your other hand. Put it in another drawer and slide it shut.
- Lift the pacifier to your mouth to hear a pair of sucks and feel two taps. Lower it or let go to stop. It stays quiet on pickup. A drop makes just the usual contact sound.
- Press the big star above the shelf. All four stars light up together, even with the ceiling lamp off.
- Roll the small ball into the pins, squeeze the duck or stack the play shapes.

**Front hall**
- Push the doorbell outside the front door, on the porch: inside, above the door, the chime's plunger strikes its short tube, "ding", as the button goes in, and its long tube, "dong", as it comes out. You hear it through the door.
- Rap either of the chime's tubes with a knuckle or a fingertip, or strike it with something you hold: it rings its own note, louder the harder. Lay a fingertip on it and it stops.
- Push the left knob from the porch. The front door swings into the hall toward the stairs. It starts unlocked.
- Close the front door and bring one eye up to the peephole from the hall to see the yard. The glass looks dark from the step.
- Take a jacket off its peg by the front door: it comes away in the hand and drops to the floor. "Tidy the house" hangs it back.
- Touch the light switch beside the front door, under the chime: the hall goes dark and its ceiling lamp goes out. Touch it again: both come back.
- At night (Time of day), touch the second switch beside it: the porch light outside goes out and the front yard is a shade darker. Touch it again: both come back. The TV room's switch by the patio door does the same for the back light and the back yard.
- Every room has a ceiling lamp or a lamp that lights it, and a switch, chain or knob to put it out: the bathrooms, the bedrooms and the landing too.

**Garage**
- Open either car's left front door and grab the seat. Press the horn or the light switch. WASH sprays the windshield and runs the wipers twice.
- On PC each car starts with three washes. Look for the amber LOW light beside WASH. An empty bottle leaves the wipers working. Try that in the rain on the driveway and again in the garage.
- Lift the hood and twist the blue cap with the white windshield on it. Tip a kitchen mug into the hole and watch the blue strip rise. Look down the neck for the same waterline. Halfway up is 300 mL, enough for five washes. Twist the cap back. A full bottle holds ten washes. Leave a cup under the passenger side to catch the overflow or the next wash. A folded kitchen towel above the cup catches the drops first. Try the paper under melting ice, too.
- On PC, turn the light switch to see the instrument lights. Turn the vent dial and watch the slats move. Pull down the glove compartment lid and try standing a mug in one of the two rings.
- Turn the left radio knob for power and volume. Twist the right knob to move the needle. Press a station key to tune in directly. A weak signal hisses. The [garage sheet](../rooms/garage/sheet.md) explains how to load your own music.
- Lift the chrome lip above either grille or above the sedan's rear plate. Open the garage door before lifting the wagon's rear handle. The shutter stays up until the gate latches. Let go near full height to leave a lid supported. Grip it again and lower it to the catch.
- Turn on the hose tap and sweep the jet along the paint and glass. Follow the muddy edges. Each clean section sparkles and plays a note. The lamps blink twice when the car is clean. Open the shutter to reach the back of the wagon and the sedan outside.
- Grip a blower and use the trigger for speed. The handheld one also dries the cars. In Autumn, sweep with the head of the broom, either rake or the shovel. Lay the metal can on its side and push the rim into a pile. Turn it upright to keep the leaves or upside down to spill them. Try the patio lighter on a pile and listen for the crackle.
- In Winter, select Flurries, Snow, Blizzard or Snowed in. Open the shutter. Hold the Mr. Plow blower by its handles, squeeze the trigger and walk it down the drive. The motor labours as the auger bites. With your free hand, grab the red chute and twist your wrist to aim left, straight ahead or right. Feel the ticks as it turns. Lift the intake clear and listen for the change.
- Carry the skateboard outside and roll it down the drive in Snow, then along the front walk in Storm. The wheels turn with the ground and leave thin tracks. Snow stops it sooner. Tip the barbecue onto its wheels and pull it the same way. Lift either one and the wheels run on for a moment.
- Cross from the drive onto the grass or shovel a path across the patio. The same track should continue across the edge. Leave it for a while to see falling snow fill it back in.
- Choose Snowed in for a deep bank at the front door. Open the door from inside. Sweep the bank away with either hand or use the shovel. Dig the centre down below knee height to walk out.
- Put on one mitten. Pack a ball in each hand. Check the fingers from both sides, then throw at the window and the wall beside it. Look for the spray, listen for the different thuds and watch the snow slowly slip away. The blower leaves the same marks.
- Face the garage from the driveway. Push the red button to the left of the shutter. Stop it with the button inside and use the outside button to reverse it.
- Grab the lower rail of a house window. Lift it and let go. Throw through the gap or hit the glass above it. Pull the rail down to close it.
- Tap a tree trunk, then hit it hard with a snowball. Watch snow drop from the branches and gradually settle on them again.
- Press the red button by the house door: the opener hums and the big door goes up its tracks, bending round onto the ceiling, and stops flat overhead with a clunk. Press again: it comes down and stops with a thud. Pressed while it moves, it stops; the next press sends it back. Throw something at the button: it presses it. "Tidy the house" shuts the door.
- The tools come off the pegboard and the bench's backboard in the hand; "Tidy the house" hangs them back.

**Lisa's room**
- Take a book on the top shelf by its spine and pull: it slides out toward you and stops; push it back and it closes itself. Take a book from the bottom shelf: it comes right out; let it go at its gap and it goes back in.
- Turn the globe: it ticks round and spins on.
- Take the saxophone, lift its mouthpiece to your mouth and pull the trigger: a note, and more while you keep pulling. Let go of the trigger, or lower it, and it stops. Away from your mouth the trigger does nothing.

**Upstairs hall**
- Pull the knob on the red table, then close the drawer with the other hand. The photos should stay on top. Tidying closes the drawer.
- Take a linen closet door by its knob: it swings out into the hall and stays; nearly shut, it clicks shut. The top towels come off the shelves and drop softly.
- Knock a picture on the wall, or throw something at it: it knocks and hangs crooked. Take its frame and turn it level: it stays level. "Tidy the house" hangs every picture straight (behaviour `wall_picture`).

**Light switches**
- Touch one with a fingertip, or throw something at it: the room goes dark, or light again. The TV picture stays bright. The plate turns over, outline and all. Its click is soft, under the room's own sound.

**Record player**
- Take the album off its stand. Hold it, take its open edge with the other hand: pull and a sleeve slides out, lift and the cover opens like a book.
- A sleeve or disc slides in its pocket, comes free most of the way out, and stays peeking out if let go earlier. Lined up with an empty pocket, it goes back in.
- A carried thing stops at the shelf and the wall, and the hand you see stays on it. Push your real hand on through the wall: the thing stays on your side, and once your hand is 80 cm off, it is let go there. Let go while moving and it flies on.
- Lift the lid. A disc let go over the platter sits on it. The tone arm let go over the record plays from where the needle lands.
- The four right-hand buttons: previous, play / pause, stop, next.
- The left speaker plays the record's left side and the right speaker its right side. Stand between them, then walk up to one.
- The strip over the buttons shows the track's number and name, and rolls a long name past.
- With songs from your episodes, a second album stands on the right speaker. Pull its disc out by the edge that shows. Turn it over for the other six songs.
- "Tidy the house" in the menu puts everything back.

## Urinals at Moe’s

Press a handle down with a fingertip or grip it and pull down. A full stroke
opens that bowl’s valve once. Holding the lever down won’t run more water.
Release it and it springs back. The two bowls work independently.

Each flush sends 1.9 litres under the rim. At load time the urinal traces
paths down the porcelain to the grate. Water travels along those paths,
wets fingers in its way and reaches the drain after the bend. The water
ledger counts it in transit until it arrives. The rinse stops processing
once the last water drains.

## Pool at Moe’s

The felt, the back of the cue and the movable balls are Holdables. The Grabber gives the hands to the table one at a time. The bridge steadies the aim, and the speed of the back hand sets the stroke. Both grips finish at impact. Buttons at either end and the six pocket rims use PushButton. See [playing pool](pool.md).

## Testing without a headset

- `python tools/test_godot.py` runs two tests in Godot, and `python -m unittest discover tools` runs them too when Godot is set up:
  - `godot/tests/test_interact.gd` checks each shared part alone, with fake hands in real physics. Add a check there for every new kind of holdable.
  - `godot/tests/test_house.gd` drives the built house: it lifts the record lid, pulls a sleeve from the album and a disc from the sleeve, plays it, opens the fridge, lifts a chair and turns a TV knob. Add to it when a behaviour gains something a hand does. Then it runs each room's own test, `godot/tests/rooms/<room>.gd` ([how to write one](../godot/tests/rooms/README.md)): that is where a room's own doors, drawers and buttons are walked through. `door-hands.gd` there is not a room: it pushes and pulls a few doors, a cupboard and a lid with the player's real hands, and checks nothing kicks or snags (`--room door-hands` runs it alone). Nor is `menu.gd`: it checks the settings panel fits its screen and "Doors: All open" (`--room menu`).
- **The tests run on the game's clock,** 72 pictures a second and as fast as the computer can. So a door that swings for two seconds costs the test only a moment. Rooms that wait for a recording to end take their real time: they are in `REAL_CLOCK` in `tools/test_godot.py`. Use `--real-clock` to run all of them in real time before a release.
- **A pause in a behaviour counts physics steps.** Write `Engine.get_physics_frames()` and `PAUSE * Engine.physics_ticks_per_second`, as `push_button.gd` does. `Time.get_ticks_msec()` is the clock on the wall. It runs on while the game waits, and a fast test does not get past it.
- **The gym** (`rooms/gym/`) is a small test room: two cupboards (hinges), a block and a brick to carry and throw, three steps up to a platform, a floor lamp with a push button, a ceiling lamp with a pull chain, a chest of three drawers (slides) with a block in the top one, a wheel on the west wall that spins, and a door with a lock in its south wall, which opens outward onto an alcove. `test_interact.gd` loads the built gym to check its door, its drawers and its wheel, so build the gym (`python tools/build.py gym`) after changing how doors, drawers or spinning parts are built. It should have one of each shared part, and still lacks a knob, a swinging thing, cloth and a tap. It isn't part of the house and loads alone:
  - on a PC: `godot --path godot -- --gym`
  - on the Quest: put an empty file called `gym` in the app's folder on the headset, beside `episodes` and `music`. Remove it to get the house back.

  When you add a kind of holdable, add one to the gym.
- **A picture from any spot**, with every door swung open if you like: `godot --xr-mode off --path godot -- --shot C:/somewhere/shot.png --eye 1.5,0.6,1.6 --look 1.5,3,1 --open`. Points are in house coordinates, like a spec's cameras; for upstairs, add 2.74 to the heights. `--open` also pulls every drawer most of the way out, and sets everything that spins turning. `--only "west drawer 2"` with it opens only the parts with that in their name: one drawer of a chest, to see into it. `--taps` turns every tap on, `--after 2` waits two seconds first, and `--gym` shows the gym. `--hold 5.63,4.3,0.97` puts the right hand at that point and squeezes, so you see how it holds what is there; `--turn 90,0,0` turns the hand first. `--hand 1.5,1.4,1.93` puts it there open instead, with its index fingertip on the point: a button, a pull chain or a light switch the fingertip is in is pushed, and stays pushed for the picture. With `--to 5,1.3,0` the hand then moves there over a second: how a hand pushes a curtain. `--sit 3.7,1.25,0.3` sits you on the couch seat nearest that point, and the picture is from your eyes there (leave out `--eye`, give `--after 2`, and `--look` to aim it). Put `--hold` before `--sit` to sit with the thing in your hand, or after it to sit and then take it. `--pull` pulls the right hand's trigger once, after `--to`: held, the remote switches the TV on. `--doors` opens every door in a doorway, as the setting does.
- **A picture of the settings panel**: add `--menu`, and the panel opens where the headset would put it for an eye at `--eye` looking toward `--look`. `--hover 0.7,0.4` points the right hand's laser at that spot on it (0 to 1 across, 0 to 1 down), so the picture shows what the laser lights up. `--near 0.75` takes the picture from that many metres in front of the panel, straight on. `--panel C:/somewhere/panel.png` also saves the panel's own flat picture, pixel for pixel. Add `--position -20000,-20000` before the `--` so the window opens off-screen.
