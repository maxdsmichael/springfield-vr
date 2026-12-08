# How it works

## The pipeline

```
your game file ──import_game.py──▶ out/game.blend            (once)
                                        │
rooms/<room>/spec.json ──build_room.py──▶ out/rooms/<room>/   room.blend, room.glb, report.json, shots/
models/*.glb ──────────────┘            │
                                bake_ink.py
                                        ▼
                               godot/generated/<room>/      room.glb, ink.glb, lines_*.bin
house.json ──────────build.py──▶ godot/generated/house.json  rooms to load, where you start, where rooms and openings are
```

`tools/pull.py` goes the other way for places only: it reads what a person moved in `room.blend` back into the spec ([placing-by-hand.md](placing-by-hand.md)). `report.json` notes where the build put each thing, so a pull can tell what moved.

`python tools/build.py` runs all of it. The Blender steps run in the background (`blender -b`). Then `tools/check.py` compares the result with the spec's size ranges and the approved shots.

- **ps3_stream.py** reads the player's SToc archives. **ps3_house.py** reads the terrain geometry and maps it into the coordinates used by the room specs. **ps3_textures.py** decodes the palette and picture textures with Pillow. **blender/import_game.py** packs the result into one local Blender mesh. Builds reuse it while the archives and reader are unchanged.
- **build_room.py** makes the room: a new shell (walls with openings, floor, ceiling, skirting) at real sizes, and each prop cut out of the game mesh (or loaded from `models/`), resized, turned and placed. It writes custom properties on every object, which travel into the GLB as glTF extras:

  | Extra | Values | Used by |
  |---|---|---|
  | `kind` | `wall`, `floor`, `ceiling`, `beyond`, `trim`, `sky`, `prop`, `part` | collision rules in `house.gd` |
  | `tag` | `fixed`, `opens`, `grabbable`, `moves` | `moves` parts get their own outline and hand collision |
  | `solid` | `true` / `false` | `false` means no body collision (rugs) |
  | `closed` | `true` / `false` | `true` means hands meet one solid box instead of the exact shape |
| `behaviour` | a script name | `house.gd` starts `godot/behaviours/<name>.gd` |

- **bake_ink.py** precomputes the outlines, so the headset does no edge-finding. There are two kinds: an *ink hull* (a welded, smooth copy of everything, drawn inflated and inside-out to make silhouettes) and *lines* (every crease of 30° or more and every open edge, as quads the line shader widens to a fixed number of pixels). Moving parts get their own set, in their own space.

## The app

```
main.gd ── Settings (settings.gd) ── the menu (menu.gd)
   ├── House (house.gd) ── rooms, collision, ink, behaviours (behaviours/*.gd)
   ├── Grabber (lib/interact/grabber.gd) ── what each hand holds
   └── Player (player.gd) ── head, hands, body (Godot XR Tools)
```

- **main.gd** builds the rest, applies settings, opens the menu, and handles the reset button.
- **house.gd** loads every room listed in `generated/house.json`, makes the materials flat, adds collision from the extras, hangs outlines on moving parts, and starts behaviours.
- **lib/room_view.gd** draws only the rooms you can see, and lets the rooms nobody is near rest (below).
- **lib/sound_walls.gd** muffles sounds through doors, walls and floors (below, "Sound through walls").
- **player.gd** builds the XR Tools rig. Collision hands stop at surfaces. Leaning lets your real body pass through furniture but not walls. It also does "Find my floor".
- **lib/doorways.gd** opens and shuts every door in a doorway at once, for the "Doors" setting ([interactions.md](interactions.md), "Doors").

### The settings panel

- **settings.gd** lists the settings: each has a name, its choices, a default and a `group`. The choices are saved between launches. To add a setting, add it there with a group; main.gd's `_apply_settings` (or the setting's own code) makes it do something.
- **menu.gd** draws the panel. It is an ordinary 2D screen, 1440 by 1040 pixels, which Godot XR Tools shows in the room (Viewport2Din3D): 1.2 m wide, a metre in front of you and a little below your eyes, drawn over the room so furniture never cuts through it. You point with the right hand's laser and pull the trigger. The laser stops where it meets the panel and is drawn over it, and a ring marks the spot. Pointed away from the panel, the laser is dark, and walls and furniture hide it like anything else. Nothing on the panel moves by itself, so it is drawn again only when something changes: the laser moves or clicks, or a value or the message changes.
- The look is the cartoon's, drawn in code with no pictures: a blue sky with soft clouds (`shaders/menu_sky.gdshader`), the title in chunky yellow letters, and boxes, tags and buttons with thick ink outlines and round corners, in the house's colours ([style.md](style.md), "Settings panel"). A button the laser is on turns orange and swells a little; clicked, it sinks into its shadow.
- The settings come in boxes by group, the first half of the boxes in the left column. Values too long for their box are written smaller. Names wrap onto a second line.
- **The font** is one setting, `FONT` at the top of menu.gd. It is empty for now, which means Godot's own font, made bolder. To use a cartoon font, put its file (OFL or CC0, with its licence beside it) in `godot/fonts/` and give its path there. Fonts that would suit, all OFL on Google Fonts and not in the repo yet: Lilita One (chunky and round, for titles and buttons), Titan One (fatter still, for the title) and Comic Neue Bold (comic hand lettering, for the rest).
- `godot/tests/rooms/menu.gd` checks that every button is whole on the panel with room to spare, every value fits its box and every name fits on two lines. Add a setting and run it: `--room menu`.

### Drawing only what can be seen

The whole house is loaded at once, but the headset draws only what you could see. This is the "rooms and portals" way games do it.

- `tools/build.py` writes a `layout` into `generated/house.json`: a box for each room, from its floor up to the floor above, and a box round each opening two rooms share. An opening is an arch, a square opening, a doorway (with the door that can shut it), or the hole over a flight of stairs. It comes from the room specs: an `open` opening that meets one in the next room (as `tools/validate.py` checks), and each room's `floor_holes`. It also has a box round each window.
- Each frame, `RoomView` finds the room your eye is in. It looks through each of that room's openings that is in view. The room beyond is drawn, the view is narrowed to that opening, and it looks on through that room's openings, and so on. So from the front hall you see up the stairs into the stairwell and the upstairs hall, and from the kitchen hallway down into the basement.
- A shut door stops the view. Of the room behind it, only what is in the doorway is drawn: the door, its frame and outlines, the walls round it.
- Windows look out. Where the house bends round, you can see another room's outside wall through a window (from the stairwell window, the bathroom's; from the rumpus room's east window, the garage's). So when a window is in view, every room whose box is in the view through it, out beyond its wall, is drawn too. Only the part of that box out past the window's wall counts, and only if it lines up with the window's opening as seen from the eye. So the bedroom over the living room is not drawn because you look out of a living room window. The view does not go on in through that room's own windows: each window has a sky panel just outside it, so you can't see in.
- What comes into view is drawn that same frame. What goes out of view stays drawn for half a second, then is put away 200 things a frame. So one big change, like stepping to the foot of the stairs, does not make one slow frame, and a head moving back and forth at the edge of a doorway costs nothing.
- A room that isn't drawn is still there. Its things work, its collision is the same, and nothing is unloaded. Things are hidden by putting them on no render layer, so their own `visible` is left alone (the Outlines setting uses that).
- A thing that can leave its room is drawn with the room it lies in now, not the room it started in. That is every loose thing and every rag (the oven rag, the coats in the front hall, the towels). A holdable says whether it can leave its room with `roams()` (docs/interactions.md). While it is in a hand, flying or rolling, it is always drawn. Once it lies still again, it is drawn with the room it came to rest in. What a behaviour makes for you to carry (a record, a torn piece of paper) is always drawn.
- The front porch, outside the front door, is a room like the others (an outdoor room: docs/room-spec.md, "Outdoors"). Its one opening is the front door, so from the porch the hall is drawn only through the open door, and from the hall the porch only through it. Its windows are the house's seen from outside, and are not looked through. Through a window of the house, from inside, the porch is drawn as any room is. The porch's box is bigger than its yard: it reaches across the street and past the yard's sides, so a head leaning out, or a camera in the street, is still on the porch and not outside every room.
- Outside every room (lost through a wall), everything is drawn. A house built before the layout existed has none, and then everything is drawn too: run `python tools/build.py <any room>` to write it. A layout written before windows were in it has none, and then other rooms' outside walls don't show through windows: build any room again.
- The dev shot and the desktop window work out the view from their own camera, so a shot from anywhere shows what you would see there. The dev shot prints a `SHOT` line with the draw calls and the rooms drawn.

**Rooms that rest.** A room that isn't drawn, and that your eye and hands are not in or next to, rests: its holdables and buttons stop their work each frame. They start again the moment you come near or the room comes into view, in the same frame, so nothing you look at has been resting. Rooms go to rest one a frame, so that is never a slow frame either. A thing you have moved never rests: a rag you carry out of the kitchen goes on following your hand when the kitchen rests. A thing in flight wakes the room it is in and the room it is about to fly into, so a button struck by something thrown works even where nobody is near. A loose thing set moving in a resting room wakes itself: its body is told it is asleep while its room rests, and the body says when anything sets it moving. Behaviours keep running everywhere, because some keep time: a record playing, a tap left running, a clock. Water and vessels keep running too.

`python -m unittest discover tools` checks the layout (`HouseLayout`), and `godot/tests/test_house.gd` (`_room_view`) checks that a far room is not drawn, that a room behind a door is drawn once the door opens, that a room out of view is put away after half a second, that other rooms' outside walls show through windows, that a room is awake in the first frame it is drawn, that a resting room wakes when a hand comes in, that a room over or under a window's room does not show through the window, and that the kitchen's rag carried to the front hall stays drawn, follows the hand, and is drawn with the front hall once dropped there. The garage's own test throws the tape measure at the door button while nobody is in the garage.

### Sound through walls

Sounds are heard through the house the way they would be. In your own room a sound is as it was. In the next room, through an open arch or doorway, it is a little quieter and a little duller. Behind a shut door it is clearly muffled. Through a wall or a floor only a low murmur comes, and only if it was loud: a TV turned up downstairs is a bass rumble in Lisa's room; turned down, it is hardly there at all. This is `lib/sound_walls.gd` (`SoundWalls`, at `house.walls`).

- It uses the same layout as the view: the rooms, the openings between them with the doors that shut them, and the windows. Two rooms whose boxes meet across a wall or a floor (within 0.5 m, overlapping at least 0.3 m both other ways) can also hear each other straight through it.
- Each step between two rooms takes some decibels away and brings a low-pass filter down by some octaves (halvings of 20 kHz):

  | Step | Quieter | Duller | Low-pass alone |
  |---|---|---|---|
  | an arch or square opening | 4 dB | 0.7 octave | about 12 kHz |
  | the hole over a flight of stairs | 6 dB | 1 octave | 10 kHz |
  | a doorway, door open | 5 dB | 0.8 octave | 11.5 kHz |
  | a doorway, door shut | 16 dB | 4 octaves | 1.25 kHz |
  | straight through a wall | 28 dB | 5 octaves | 625 Hz |
  | through a wall with a window in it | 22 dB | 4.5 octaves | 880 Hz |
  | through a floor or ceiling | 26 dB | 6 octaves | 310 Hz |

  A door between shut and 20 degrees open is in between, in step. A wall or floor two rooms share over less than 6 m² lets less through, up to 10 dB less. Along a way through several rooms the steps add up; the filter never goes below 150 Hz.
- The doors are the doors in doorways, the back door, and the basement door at the head of the basement stairs. That one belongs to a prop, not to a doorway, but it stands across the opening over the stairs (found the way "Doors: All open" finds it, `lib/doorways.gd`): shut, the washer and dryer behind it are muffled as behind any shut door; open, they come up the stairs.
- The way sound takes from a room to your ears is the one that takes least away: a shortest path over the rooms (Dijkstra). It is worked out only when your head goes into another room or a door opens or shuts, not every frame. A door that is moving (swinging, in a hand, opened by the settings) is followed every frame, so a creak as it starts to open is already let through; one more door a frame is looked at in turn, which catches one put somewhere at once.
- Outside every room (with your head through a wall, or past the garage's far end), the nearest room is heard through its outside wall: glass if it has a window, or through a door in that wall (the back door) if that lets more through. The rest of the house comes through that room. (Just beyond the back door is the dining room's box, so there you are in the dining room.)
- Every room has its own audio bus, `Walls <room>`, with a low-pass filter and an Amplify effect on it, just after Master. Every 3D sound plays through the bus of the room it is in. When the ways change, each room's Amplify is turned down and its filter brought down to match, gliding over about 0.15 s, so a door opening sweeps the sound open. The volume is the Amplify effect's, not the bus's own: Godot jumps a bus's volume from one mix to the next, which on a loud steady sound (the washer, the TV) can be heard as zipper noise, but the Amplify effect slides across each mix. The bus of the room you are in is at full volume with its filter off.
- A sound finds its room as it starts. One in a doorway counts as in whichever of the two rooms hears it better, so a latch clicks as it should on your side of the door. Each sound is looked at every 18 frames, playing or not, and one carried into another room plays through that room's bus from then on. One seen to have stopped is watched every physics step, before the sounds' own, so when it starts again (the alarm clock, the phone's beep, the skateboard's rumble) it is put in the room it is in now before its first sound goes out.
- A sound on a bus of its own (the TV's and record player's speakers, whose volume is their knob, or the piano's) keeps its bus; the last bus on its way to Master is sent through its room's walls instead. So a knob and the walls add up: turned down 24 dB downstairs is about -65 dB upstairs.
- Sounds also fall off with distance indoors: `Sounds.REACH` (2.2 m) is as loud as before within 1.5 m, then 6 dB quieter each time the distance doubles. A few sounds made to be heard round the house carry further (`Sounds.CARRY`: the doorbell, the washer's buzzer).
- The porch is a room like the others, joined to the front hall by the front door. Windows count as wall, a little thinner (glass).
- What it costs is in the `POSE` line (`sound_us`, the most it took in a frame that second). On a PC, with the house's own 38 sounds, it is about 12 µs a frame standing still. The audio test adds 120 more sounds, which soon stop and are then watched every physics step: with them it is about 18-20 µs a frame standing still and about 27 µs walking from room to room with a door swinging. Working the ways out again takes about 20-30 µs.

`godot/tests/rooms/audio.gd` (`--room audio`) checks a sound in your own room, through an open arch, behind a shut door and then with it open (noticed the next frame, gliding, on the Amplify and not the bus's own volume), from upstairs, the TV's knob turned down and up heard from Lisa's room, a sound carried to another room, a stopped sound carried and started again, the basement behind its shut and open door, a room heard from outside every room, and what it costs.

### Collision layers

Defined in `godot/lib/layers.gd`:

| Layer | What's on it | Who feels it |
|---|---|---|
| 1 `WORLD` | walls, floors, ceilings (exact), the ground slab | the body, always |
| 2 `FURNITURE` | one box per prop | the body, only while walking with the stick |
| 3 `STEPS` | the unseen slope over a flight of stairs | the body, always: it walks up it |
| 4 `DOORS` | doors in doorways | the body, always: a shut one stops it like a wall |
| 12 `HAND_WORLD` | the exact shape of everything (one box for `closed` things) | hands, and things you carry |
| 13 `ITEMS` | loose things (records, sleeves) | other items, doors |
| 14 `MOVING` | drawers, wheels, hanging lamps, pictures on their nails | hands, loose things |
| 16 `HINGED` | doors, lids and cupboard doors on hinges | loose things. Not hands: a door turns out of a hand's way itself. A latched one is on `HAND_WORLD` too |

See "Things are physical" in [interactions.md](interactions.md).

## Behaviours

Grabbing, hinges and carrying are shared parts, described in [interactions.md](interactions.md). Read that first: a behaviour adds only what is special about its prop.

A behaviour is a script that brings one prop to life. Put it in `godot/behaviours/<name>.gd`, and give the prop `"behaviour": "<name>"` in its spec:

```gdscript
extends Node3D

var app: Node      # main.gd: app.hands, app.head, app.house, app.grabber
var prop: Node3D   # the prop, with its split parts as children


func setup(the_prop: Node3D, main: Node) -> void:
	prop = the_prop
	app = main
	var lid := prop.find_child("moving lid", true, false) as Node3D
	# ...


func tidy() -> void:   # optional: "Tidy the room" in the menu puts things back
	pass
```

- Find parts by name with `find_child`. They are the `split` parts in the spec.
- Keep measured points in the prop's own frame, and turn them into world positions with `prop.global_transform * point`.
- Use `godot/lib/hands.gd` for anything a hand does: fingertips, poses, taking hold of a part, and `godot/lib/haptics.gd` (`Haptics`) for shaped Quest 3 TruTouch haptic waveforms (ticks, clacks, spring strain, coil snaps and thuds). `godot/lib/touch_points.gd` handles simple touch buttons (a test's fingertips in `PushButton.fake_tips` touch them too, as they push buttons), and `godot/lib/media.gd` finds the user's own files.
- For sound that comes out of a thing, use `godot/lib/speaker_feed.gd`: play on its bus and it is heard from the spots you gave it, split left and right between two. For glowing text on a thing, use `godot/lib/readout.gd`.
- A behaviour with a `hit(by, at, speed)` function is told when something thrown strikes its prop. A behaviour with `tidy()` is told when the player tidies the room.
- `house.light(room, on)` darkens or lights a whole room (the light switch uses it). `house.dim(room, level)` turns it part way down, from 1 (full) to 0 (as dark as off): the dimmer knob uses it. `house.set_time_of_day(mode)` shifts the house between `"day"`, `"twilight"` and `"night"` palettes (decision L2), and `house.set_glow(room, source, colour)` adds subtle local appliance spill (the CRT TV, an open fridge, a lit microwave) in darkened rooms. Watertight room shells and closed boxes use `CULL_BACK` so only visible faces are rasterized.
- Outlines for things a behaviour makes itself: give them `app.house.ink_material` and add them to `app.house.ink_nodes`, so the Outlines setting covers them.

`tv.gd` is the worked example for fingertip buttons and shared knobs. `record_player.gd` shows how a behaviour passes a sleeve or disc from a pocket to the shared Grabber. The interaction tests exercise both behaviours.

## Coordinates

| | x | y | z |
|---|---|---|---|
| Room specs, Blender | east | north | up |
| Godot (glTF) | east | up | south |

A room point (x, y, z) is Godot (x, z, -y).

## Testing without a headset

- `python tools/test_godot.py` checks the Grabber with fake hands.
- `godot --headless --xr-mode off --path godot --quit-after 300` runs the app for a few seconds and prints its log: script errors, what the TV and record player found, and frame times.
- Putting a file called `autostart` in the episodes or music folder switches the TV on, or puts a record on, at launch. The log then shows them playing.
- To log pose heights, frame times and media filenames, pass `-- --diagnostics` on PC or put an empty file named `diagnostics` beside the Quest's episodes folder and restart. On Quest, read the log with `adb logcat -s godot`. Remove the marker and restart when finished. Review logs for personal details before sharing them.
- With diagnostics on, a `POSE` line every second gives head height, hand heights and frame rate, and where the frame went: `slowest_ms` (the slowest frame that second), `physics_ms` (a physics step), `draws` (draw calls), `rooms` (how many rooms are drawn) `awake` (how many are not resting), `sound_us` (the most the sound walls took in a frame, in microseconds) and, on a Quest headset, `gpu_ms` from Meta's OpenXR performance metrics extension. When OpenXR runs on a Quest 3, main projection layer quality sharpening (`OpenXRFbCompositionLayerSettingsExtension`) is switched on so cartoon ink lines stay crisp in the headset compositor. If the frame rate drops, the number that grew is the place to look.
