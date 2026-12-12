# Room tests

Each room can have its own test here, `<room>.gd`. `tests/test_house.gd` runs every one, in name order, after its own tests, in the real house with fake hands.

A room test is a script with one function, `run(t)`. `t` is the house test, so you can use what it uses:

- `t.check("what should be true", ok)` counts a failure when `ok` is false.
- `t._holdable("moving oven door", "kitchen")` finds a part's holdable (a Hinge, Door, Slide, Spin, Knob or Carried thing) in that room. The room is optional, but give it: two rooms may have parts of the same name. A loose box or prop is found by its body's name, `"Loose " + name`.
- `t._button("moving toaster lever", "kitchen")` finds a part's push button, and `await t._press(button)` pushes it home with a fingertip and lifts off.
- A fingertip anywhere: set `PushButton.fake_tips = [[point, point]]`, wait a few frames, and set it back to `[]`. Buttons, touch points (a light switch's plate, the phone's keys) and the piano's keys all feel it. `living-room.gd` touches its light switch this way.
- `t._behaviour("lamp (desk lamp)")` finds a prop's behaviour: its name is the behaviour, then the prop's name in brackets.
- `t._go(t.left, point)` moves a hand there, `t._grip(t.left, true)` squeezes it, `t._frames(30)` waits.
- A thing in the hand stops at walls, shut lids and drawn curtains, as in the headset (docs/interactions.md, "Things are physical"): take it round them, as a player would. `t._carry(t.left, point)` is `_go` for a shortcut through walls (carried from the patio to the fireplace): what the hand holds comes along.
- `t._swing(t.left, door, at, 60)` takes the hand, holding a hinge or a spin at `at` (where it held it shut), round its line to 60 degrees open. `t._pull(t.left, drawer, at, 0.2)` moves the hand holding a drawer at `at` 20 cm along its line.
- `await` each of those that moves or waits.
- `t.app` is the app (`t.app.house`, `t.app.grabber`), and `t.left`, `t.right` are the two hands.

Points are in Godot's axes, not a spec's: x east, y up, and north is -z, in house metres (your room's `offset` is already added). Take them from the parts rather than typing them: `door.knobs[0].global_position`, `drawer.part.global_position`, `lamp_part.global_position`.

`door-hands.gd` is not a room. It takes a few doors and hinged parts from several rooms through what a person does with them (pull, push, walk round, let go mid-swing, an open hand), with the player's real hands, and checks that nothing kicks or snags. Run it alone with `--room door-hands`. `menu.gd` is not a room either: it checks the settings panel fits its screen, and the "Doors: All open" setting (`--room menu`). Nor is `audio.gd`: it checks how sounds are muffled through walls, doors and floors, and prints what that costs a frame (`--room audio`). Nor is `signs.gd`: it checks the show-off picket signs (`lib/picket_signs.gd`), off by default, pulled from over the shoulder (`--room signs`). Nor is `perf-mirror.gd`: it checks that each mirror reflects only while its glass is in view, and prints what a mirror, its lipstick and its steam cost (`--room perf-mirror`).

The `perf-` scripts are not rooms either. Each times one part of the house and prints `PERF` lines, to compare a change before and after, and checks that the faster way still does what the slower one did:

- `perf-carwash.gd` times washing Marge's car and carrying the garden hose. It checks that the washed spot comes clean, the paint beside it stays dirty, and every mask cell the paint shader reads round the spot was washed (`--room perf-carwash`).
- `perf-media.gd` times the house's sounds and the TV room's media. It checks that a speaker with nothing playing does no work, and one that plays is fed (`--room perf-media`).
- `perf-interact.gd` times what the Grabber, buttons and cloth do each frame. It checks that the quick ways give the slow ways' answers (`--room perf-interact`).
- `perf-house.gd` checks that a mesh put in a room after its paint list was made is painted with the room, and one taken out is left alone. It also checks that what is at a doorway (each threshold) is merged into its room's batch, and that each doorway draws that batch (`--room perf-house`).

Afterwards the house test lets go of everything, brings the hands back and tidies the house. `kitchen.gd` is a short example.

To run just your room's test (about a minute): `godot --headless --xr-mode off --path godot res://tests/test_house.tscn -- --media <full path>/godot/tests/media --room <room>`. Give a few with commas, `--room tv-room,upstairs-hall`, to run them one after another in name order, as the whole house test does. Leave the player standing at the start when your test is done: the next room's test expects it.
