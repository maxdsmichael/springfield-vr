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
  | `tag` | `fixed`, `opens`, `grabbable`, `moves` | `moves` parts get hand collision that travels with them (and their own outline: see bake_ink.py) |
  | `solid` | `true` / `false` | `false` means no body collision (rugs) |
  | `closed` | `true` / `false` | `true` means hands meet one solid box instead of the exact shape |
| `behaviour` | a script name | `house.gd` starts `godot/behaviours/<name>.gd` |

- **bake_ink.py** precomputes the outlines, so the headset does no edge-finding. There are two kinds: an *ink hull* (a welded, smooth copy of everything, drawn inflated and inside-out to make silhouettes) and *lines* (every crease of 30° or more and every open edge, as quads the line shader widens to a fixed number of pixels). The builder flags floor edges that meet a wall or a level doorway and the concealed rim of a stairwell. The bake skips those lines and leaves flush threshold boxes out of the ink hull. The floor still outlines the actual opening above the stairs. Only the immutable room shell and unscripted fixed scenery share the room's static `Ink` and `lines_pos.bin`. One structural rule in `bake_ink.py` (`moves`, `own_outline`) gives **every** part with a shared interaction (`hinge`, `slide`, `spin`, `knob`, `button`, `cloth`, `swings`), tagged `moves` or `grabbable`, named `"moving ..."`, or belonging anywhere inside a scripted (`behaviour`) prop its own local-space outline pair hung directly as children of that `MeshInstance3D` in `house.gd::_add_ink()` — with no GDScript string-grepping or per-prop special cases. And for solid opaque meshes created at runtime in code (`MeshInstance3D.new()`), `House.ensure_outline()` (run before `RoomView.begin()` and hooked to `SceneTree.node_added`) automatically attaches a child silhouette (plus 12-edge box lines for `BoxMesh`es) directly under the mesh unless it uses an FX shader/unshaded/transparent material or `no_ink` metadata. `godot/tests/rooms/outlines.gd` (`--room outlines`) verifies both built and runtime meshes across every room.

## The app

```
main.gd ── Settings (settings.gd) ── the menu (menu.gd)
   ├── House (house.gd) ── rooms, collision, ink, behaviours (behaviours/*.gd)
   ├── Grabber (lib/interact/grabber.gd) ── what each hand holds
   └── Player (player.gd) ── head, hands, body (Godot XR Tools)
```

- **main.gd** builds the rest, applies settings, opens the menu, and handles the reset button. If an external `house.pck` sits next to the executable or inside the user folder, `main.gd` mounts it before building the house.
- **house.gd** loads every room listed in `generated/house.json`, swaps in any user `.glb` overrides from `media/models/`, makes the materials flat, paints any user wall portraits or posters from `media/pictures/` onto the front canvas of the matching frames listed in `godot/pictures_catalog.json` (splitting the photo quad from the wooden frame so frames stay flat-lit wood), adds collision from the extras, hangs each baked outline on its part (`_add_ink`, the one place this is done: whatever the bake gave its own outline carries it), and starts behaviours. It also keeps the house's one time (below).
- **lib/room_view.gd** draws only the rooms you can see, and lets the rooms nobody is near rest (below).
- **lib/sound_walls.gd** muffles sounds through doors, walls and floors (below, "Sound through walls").
- **player.gd** builds the XR Tools rig. Collision hands stop at surfaces. Leaning lets your real body pass through furniture but not walls. It also does "Find my floor". On a flight of stairs it holds you still when the stick is let go: XR Tools' "stop on slope" pulls a standing body into the slope, which carried you up the flight like an escalator, so that pull is on only while the stick is pushed, and what speed you had on the slope is dropped the moment you let go (`_hold_on_stairs`). The stairs part of `godot/tests/test_house.gd` (`--room stairs`) walks half way up and half way down every flight in the house, lets go, and checks you have not moved a millimetre five seconds later, and that the stick still climbs from there.
- **lib/doorways.gd** opens and shuts every door in a doorway at once, for the "Doors" setting ([interactions.md](interactions.md), "Doors").
- **lib/perf_hud.gd** shows optional Compact or Detailed dev stats. Quest walks keep one local performance summary per second, including when the card is hidden. The tour leaves the walk log alone. See [Measuring performance on Quest](quest-testing.md).

### The settings panel

The first VR visit to a furnished house opens Controls after tracking settles and the player faces the porch door. Closing that guide stores the welcome flag with the settings. Left Menu returns to the last settings tab used during this session. Controls reopens the guide without replacing that choice. All four tabs use the same XR Tools pointer and [screen scene](../godot/menu_screen.tscn). Stick locomotion pauses until the panel closes. Automated tours, tests and the gym bypass the welcome.

- **settings.gd** lists the settings: each has a name, its choices, a default and a `group`. The choices are saved between launches. To add a setting, give it a group and a short help line. Then main.gd's `_apply_settings` (or the setting's own code) makes it do something.
- **menu.gd** draws the panel on a 1440 by 1240 pixel screen. Godot XR Tools shows it in the room with Viewport2Din3D. It is 1.2 m wide, a metre ahead and a little below your eyes. Furniture cannot cut through it. Point the right hand's laser and pull the trigger. The panel follows height changes so the laser stays on the arrow as you tap. A ring marks where it meets the panel. Point away and the laser darkens. Walls and furniture can hide it then. During XR startup the hidden panel draws its pages to prepare the text and icons. Opening the menu takes priority. During play it redraws when the hovered button, a setting, a tab or a message changes.
- The look is the cartoon's, drawn in code with no pictures: a blue sky with soft clouds (`shaders/menu_sky.gdshader`), the title in chunky yellow letters, and boxes, tags and buttons with thick ink outlines and round corners, in the house's colours ([style.md](style.md), "Settings panel"). A button the laser is on turns orange and swells a little; clicked, it sinks into its shadow. The laser ring is a small quad on the menu. Pointing across one button moves the ring without redrawing the 1440 × 1240 panel. Entering a different button, clicking or changing text updates the panel.
- House, Comfort and Picture & sound each show a group of settings. Controls shows the guide. The 90 px arrows line up across rows. The message area reserves two lines so the pointer target stays put. Each setting has a small drawing in [menu_icon.gd](../godot/lib/menu_icon.gd). Changing the wording leaves the saved keys and choice order intact.
- **Find my floor** samples both controllers every physics tick. The countdown updates once a second. Only a successful result applies and saves a new calibration. Closing the panel, switching tabs or choosing a different setting cancels the measurement.
- **Tidy the house** uses a second click in a different spot. A double click cancels. Switching tabs, leaving or changing a setting clears the pending confirmation.
- **The font** is one setting, `FONT` at the top of menu.gd. It is empty for now, which means Godot's own font, made bolder. To use a cartoon font, put its file (OFL or CC0, with its licence beside it) in `godot/fonts/` and give its path there. Fonts that would suit, all OFL on Google Fonts and not in the repo yet: Lilita One (chunky and round, for titles and buttons), Titan One (fatter still, for the title) and Comic Neue Bold (comic hand lettering, for the rest).
- **House → House lights** switches every room light at once: wall switches, the dimmer, ceiling lamps, the chandelier and the lamps by beds and chairs. Each goes through its own behaviour's `set_lights` (main.gd `_set_lights`), so levers and bulbs match, quietly, and rooms that rest are switched too. An unplugged lamp stays dark. The TV, stove, range hood lamp, fridge, fire and candles are not room lights and are left alone.
- `godot/tests/rooms/menu.gd` clicks through all tabs, checks the size of each button and value, moves the height arrows with the laser and exercises floor calibration and tidy confirmation. Run `python tools/test_godot.py --room menu` after a menu change.

### How sharp the headset draws

- On a Quest, each eye's picture is 1.2 times the headset's own size: 2016 by 2112 pixels on a Quest 3 (`main.gd`, `EYE_SCALE`). Ink lines and text are sharper for it. PC VR keeps the size its runtime picks: SteamVR may already scale it up for your graphics card, and 1.2 on top has not been measured there.
- Quest uses fixed low foveation (level 1). The centre stays sharp. The foveation level stays steady when the load changes. Quest uses two edge samples per pixel (2× MSAA) in place of four. This leaves more time for full-resolution rendering. The runtime can still lower the submitted resolution under load.
- The headset's compositor filters the picture at its quality setting (supersampling `2`) and sharpens it (sharpening `2`). Both are in `project.godot`, and `main.gd` sets them again (`_configure_quest_xr`).
- At a distance, small items and outlines use 80% of their built visibility ranges (`House.distance_lod` 0.8). Only meshes with their own ink can disappear independently. A pre-baked room outline keeps its matching mesh. Parts under 22 cm with their own ink draw to 6 m and their outlines to 4.4 m. Small loose items draw to 11.2 m. Windows use the distance tiers below. This keeps nearby interactions detailed even when several rooms line up.
- [Decision R10](decisions.md) records the night-rain walk that exposed the cost of drawing the entire house through distant windows. The tour compensates for the full headset pose, including pitch and roll, and measures elapsed time between application frames.
- On Quest the app requests [sustained high CPU performance](https://docs.godotengine.org/en/stable/classes/class_openxrinterface.html#class-openxrinterface-method-set-cpu-level) when the session gains focus. The request helps when several rooms wake up at a doorway. GPU scheduling stays automatic. Compare warmed-up runs and watch battery and frame timing.
- These defaults need no settings migration. Use `walkthrough base` for the lawn, patio, treehouse and menu. Use `walkthrough unlimited` to compare the previous distance and foveation settings.

### Drawing only what can be seen

The whole house is loaded at once, but the headset draws only what you could see. This is the "rooms and portals" way games do it.

- `tools/build.py` writes a `layout` into `generated/house.json`: a box for each room, from its floor up to the floor above, and a box round each opening two rooms share. An opening is an arch, a square opening, a doorway (with the door that can shut it), or the hole over a flight of stairs. It comes from the room specs: an `open` opening that meets one in the next room (as `tools/validate.py` checks), and each room's `floor_holes`. It also has a box round each window.
- Each frame, `RoomView` finds the room your eye is in. It looks through each of that room's openings that is in view. The room beyond is drawn, the view is narrowed to that opening, and it looks on through that room's openings, and so on. So from the front hall you see up the stairs into the stairwell and the upstairs hall, and from the kitchen hallway down into the basement.
- A shut door stops the view. Of the room behind it, only what is in the doorway is drawn: the door, its frame and outlines, the walls round it.
- Windows look out. Where the house bends round, you can see another room's outside wall through a window (from the stairwell window, the bathroom's; from the rumpus room's east window, the garage's). So when a window is in view, every room whose box is in the view through it, out beyond its wall, is drawn too. Only the part of that box out past the window's wall counts, and only if it lines up with the window's opening as seen from the eye. So the bedroom over the living room is not drawn because you look out of a living room window. The view does not go on in through that room's own windows: each window has a sky panel just outside it, so you can't see in.
- From a yard you do see in. The house's windows there are clear holes (docs/room-spec.md, "Outdoors"). A window opens on a yard when the middle of its outside face is in the yard's box, or a wall's thickness short of it. Every window opening carries a lightweight `window_glass.gdshader` quad (`pane_surface`, shared with both the indoor room and the outdoor yard in `RoomView`) that draws Simpsons-style diagonal white-ribbon + black-ink glass streaks, a subtle sash-edge glass sheen, and a per-eye ray-traced **3D Stereoscopic Interior Mapping** virtual room (room shell colours, skirting board, up to 4 auto-extracted hero furniture blocks, `#1A1010` corner ink lines, and live room light / TV glow / time-of-day `tint`). The game uses three distance tiers.
  1. **Close (`<= 2.8 m`):** draws the full 1:1 room plus up to 2 interior portal hops behind it (`interior_a = 0`, clear cartoon glass).
  2. **Mid (`2.8..6.8 m`):** draws only the window's own room (no 2nd/3rd-hop arch chaining; indoor `Holdable`/`PushButton` workers stay asleep) while `window_glass.gdshader` cross-fades smoothly to 3D Interior Mapping across `5.0..6.6 m`.
  3. **Far (`> 6.8 m`, a window seen at a steep slant from more than `4.6 m`, or a 2nd-storey window whose sill is more than `1.38 m` over the eye):** `RoomView` culls the 3D interior room completely (`0` interior meshes/outlines, recorded in `view.impostor_rooms`) while the 2-triangle `window_glass.gdshader` quad renders the stereoscopic 3D virtual room on the building facade — cutting the street-view cost of a full 21-room house from ~950 meshes / 488,000 triangles down to ~116 meshes / 14,012 triangles.
  A room with a TV that is on is "live" (`RoomView.set_live`), and the set tells where its screen faces. Where the screen can be seen, through a window in front of it and from in front of it, the room is drawn as itself at any distance and that window's glass doesn't fade to its painted room with distance; the slant and high-sill tiers still apply, since no screen can be made out through them. From the mid tier a live room next to the window's room shows through their opening when that is in front of its screen too (the TV room behind the living room). Behind the screen nothing changes: the rumpus room's set faces away from its back window, so switching it on costs nothing in the back yard, and from the yard's west corner, behind the TV room's set, the TV room is the painted room. Measured from the back yard 9 m out with both sets on, that is about 170 more draw calls (312 against 141 with both off; 412 when every live room was drawn from everywhere), and nothing while they are off.
  The shader fades and the room visibility limits must agree. The glass finishes fading at 6.6 m, before the room is put away at 6.8 m. `godot/tests/rooms/front-porch.gd` checks these thresholds and checks the unlimited comparison separately. The TV room tests cover both a running screen and an idle one.
- **Close-range VR depth cues (`door_panels` + `HandShadow`).** Doorway doors (`build_room.py` `door_slab`) carve manifold bevelled Colonial panels into both faces so `bake_ink.py` bakes crisp double-ring cartoon ink lines at eye and knuckle height on both sides of the front door and interior doors. In addition, `Player` projects a soft cel-tinted `HandShadow` (`godot/lib/hand_shadow.gd`) onto any solid door, wall, window pane or counter within `0..20 cm` of either VR hand, tightening and darkening smoothly as knuckles approach contact.
- What comes into view is drawn that same frame. What goes out of view stays drawn for half a second, then is put away 350 things a frame. A room or doorway that comes back within that half second costs nothing, so a head moving back and forth at the edge of a doorway costs nothing. The loose things lying in the room are held with it.
- Within 60 cm of an open doorway, `RoomView` also looks as if your eye were already through it, and switches on what it would see from there, a few hundred things a frame. So by the time you step through, the rooms ahead are drawn already, and stepping through is not one slow frame. What it switched on and you never saw is put away half a second later. It does not look past a shut door.
- While your head is still (it moved less than 3 mm and turned less than a quarter of a degree since the last look) and no door crossed shut or open, `RoomView` keeps its last look instead of working it out again.
- A room that isn't drawn is still there. Its things work, its collision is the same, and nothing is unloaded. Things are hidden by putting them on no render layer, so their own `visible` is left alone (the Outlines setting uses that).
- A thing that can leave its room is drawn with the room it lies in now, not the room it started in. That is every loose thing and every rag (the oven rag, the coats in the front hall, the towels). A holdable says whether it can leave its room with `roams()` (docs/interactions.md). While it is in a hand, flying or rolling, it is always drawn. Once it lies still again, it is drawn with the room it came to rest in. A loose thing that rides on another (the coffee pot in its maker, the lid on the barbecue) is switched on its own, not with the thing it rides on: carried off, it stays drawn when the room it came from goes out of view. What a behaviour makes for you to carry (a record, a torn piece of paper) is always drawn.
- The front porch, outside the front door, is a room like the others (an outdoor room: docs/room-spec.md, "Outdoors"). Its indoor doorway is the front door, so from the porch the hall is drawn only through the open door, and from the hall the porch only through it. Its windows are the house's seen from outside: from the porch, the rooms behind them are drawn while they are in view. Through a window of the house, from inside, the porch is drawn as any room is. The porch's box is bigger than its yard: it reaches across the street and past the yard's sides, so a head leaning out, or a camera in the street, is still on the porch and not outside every room.
- The west path joins the yards where their extra walkable strips overlap. Looking along the path shows the other garden through the opening ahead. The view from the street still stops at the house.
- Outside every room (lost through a wall), everything is drawn. A house built before the layout existed has none, and then everything is drawn too: run `python tools/build.py <any room>` to write it. A layout written before windows were in it has none, and then other rooms' outside walls don't show through windows: build any room again.
- The dev shot and the desktop window work out the view from their own camera, so a shot from anywhere shows what you would see there. The dev shot prints a `SHOT` line with the draw calls and the rooms drawn.

**Rooms that rest.** A room that isn't drawn, and that your eye and hands are not in or next to, rests: its holdables and buttons stop their work each frame. A room you look into, or your eye or a hand is in, starts again in the same frame, so nothing you look at has been resting. A room that is only next to one you are in wakes one a frame, so stepping through a doorway into a big room doesn't wake all its neighbours in one frame; a hand that reaches into one is in it, and wakes it at once. Rooms go to rest one a frame, once nothing has wanted them for half a second, so a head or a hand at the edge of a room doesn't wake and rest it over and over. A thing you have moved never rests: a rag you carry out of the kitchen goes on following your hand when the kitchen rests. A thing in flight wakes the room it is in and the room it is about to fly into, so a button struck by something thrown works even where nobody is near. A loose thing set moving in a resting room wakes itself: its body is told it is asleep while its room rests, and the body says when anything sets it moving. Behaviours keep running everywhere, because some keep time: a record playing, a tap left running, a clock. Water and vessels keep running too. The Grabber only looks at holdables that are awake (`Holdable.awake()`), and at those riding on a loose thing whose carrier is awake, so resting rooms cost it nothing. A floor water sheet that is out of sight and out of reach steps every 0.2 s instead of every 0.05 s, and sends no new picture. A settled spill sleeps until more water, a drain, a wiper or a flame disturbs it. With **Dry over time** on, it dries every half second. The ledger counts runoff, evaporation and the water absorbed by a towel.

`python -m unittest discover tools` checks the layout (`HouseLayout`), and `godot/tests/test_house.gd` (`_room_view`) checks that a far room is not drawn, that a room behind a door is drawn once the door opens, that a room out of view is put away after half a second, that other rooms' outside walls show through windows, that a room is awake in the first frame it is drawn, that a resting room wakes when a hand comes in, that a room over or under a window's room does not show through the window, that from the front lawn the living room is drawn through its bay window with nothing standing in the window, that looking at the street only the porch is drawn, that what draws a loose thing is switched by that thing alone, and that the kitchen's rag carried to the front hall stays drawn, follows the hand, and is drawn with the front hall once dropped there. The garage's own test throws the tape measure at the door button while nobody is in the garage.

### Sound through walls

**Room reflections.** During the build, `tools/blender/room_acoustics.py` samples 7,776 directions in each furnished interior. Pairs of rays run along each axis from a grid of points inside the room. Each patch contributes its first visible material to an estimate of the exposed surface areas. Furniture covers what is behind it. The average clear spans include obstructions. Volume comes from the room dimensions and ceiling height. Moving a sofa during play does not repeat the survey.

The build puts the results in `house.json` under `acoustics`. Rebuild every room once after updating. Older rooms without surveys and places outside stay dry. The tavern survey includes the optional local scenery before it is merged. The booth cushions, glazed tiles and other large surfaces use inferred finishes where a study supplies only colours.

`lib/room_reverb.gd` uses estimated absorption for mid and high frequencies. The Eyring equation gives a target time for a 60 dB decay. The room controls Godot’s native reverb, including its level and brightness. The effect has a minimum decay, so the shortest rooms also get a much quieter return. The dry path keeps its original level. PC detail adds two short stereo reflections timed from measured clear spans. Quest uses just the shared reverb. A rack of pool balls shares one chain on its source room. The wall filter and volume follow the reflections, so closing the door muffles the remaining tail too.

An arch or stair opening always lets some energy escape. A swinging door exposes its projected opening up to 90 degrees. A shutter exposes a fraction of its opening as it rises. Only rooms touching a changed opening update their decay. Updates stop once the effect settles. The direct path still uses the separate 20 degree threshold below. The model approximates energy lost into the next room. It does not simulate multiple bounces through the doorway or a different reflection pattern at each head position.

The room builder marks walls, floors and ceilings with their structural kind. Godot collects their fixed triangles when it loads a room, including meshes under fixed groups. Sound uses those faces at their actual positions. The Quest renderer uses their opaque surfaces and leaves extra clearance at openings for stereo. An artist can rename a mesh without changing how it blocks sight or sound.

The listener and each emitter occupy one physical room. An open door or arch lets sound into the next room. A shut door, solid wall or floor muffles it. A staircase connects levels only where the upper floor hole meets the lower stair opening. Inside a room, a fixed partition can muffle one speaker while another stays clear. Speaker effects and volume knobs still apply. These rules live in `lib/room_occluder.gd` and `lib/sound_walls.gd`.

- Rooms, doors, stair openings and windows come from the shared layout. Neighbouring room volumes identify candidate boundaries. A wall or floor transmission path requires a structural face at the boundary or a window in it.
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
- The doors are the doors in doorways and the basement door at the head of the basement stairs. That one belongs to a prop, not to a doorway, but it stands across the opening over the stairs (found the way "Doors: All open" finds it, `lib/doorways.gd`): shut, the washer and dryer behind it are muffled as behind any shut door; open, they come up the stairs.
- The way sound takes from a room to your ears is the one that takes least away: a shortest path over the rooms (Dijkstra). It is worked out only when your head goes into another room or a door opens or shuts, not every frame. A door that is moving (swinging, in a hand, opened by the settings) is followed every frame, so the first sound as it opens is already let through. One more door a frame is looked at in turn, which catches one put somewhere at once.
- In an interior wall seam, the listener stays on the side they entered. In a doorway too: while your head is in the doorway, you hear as from the room you came from until you are clearly in the next. Outside the house, the nearest room is heard through its exterior wall, window or door.
- Every room has its own audio bus, `Walls <room>`, with a low-pass filter and an Amplify effect on it, just after Master. Every 3D sound plays through the bus of the room it is in. When the ways change, each room's Amplify is turned down and its filter brought down to match, gliding over about 0.15 s, so a door opening sweeps the sound open. The volume is the Amplify effect's, not the bus's own: Godot jumps a bus's volume from one mix to the next, which on a loud steady sound (the washer, the TV) can be heard as zipper noise, but the Amplify effect slides across each mix. The bus of the room you are in is at full volume with its filter off.
- A sound enters its room bus when it starts. Moving a source updates its room even while it is silent. Within the listener’s room, a fixed partition filters each obstructed emitter before its normal speaker effects.
- A sound on a bus of its own (the TV's and record player's speakers, whose volume is their knob, or the piano's) keeps its bus; the last bus on its way to Master is sent through its room's walls instead. So a knob and the walls add up: turned down 24 dB downstairs is about -65 dB upstairs.
- Sounds also fall off with distance indoors: `Sounds.REACH` (2.2 m) is as loud as before within 1.5 m, then 6 dB quieter each time the distance doubles. A few sounds made to be heard round the house carry further (`Sounds.CARRY`: the doorbell, the washer's buzzer).
- The porch is a room like the others, joined to the front hall by the front door. Wind and street recordings keep playing on a single bus as you walk around the house. It follows the clearest garden. Individual sounds still travel from their own positions. Windows count as wall, a little thinner (glass).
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

### Weather and the sky

Open **The house** beside **Time of day**. **Season** starts on **Auto**. It uses the local calendar. Winter starts in December, spring in March, summer in June and autumn in September. Pick any season to keep it all year. **Weather** starts on **Clear**. Choose **Cloudy**, **Rain** or **Storm**. Winter also offers **Flurries**, **Snow**, **Blizzard** and **Snowed in**. Leaving winter clears snow. The PC detail setting adds **Hurricane** in every season. Both Storm and Hurricane bring flashes of lightning and thunder.

On PC, `lib/storm_front.gd` moves two bands of heavy rain across town in two minutes. The eye lasts ten seconds. The sky brightens, the wind drops and the rain goes quiet. Then it comes back from the other side. Changing the season leaves the storm clock alone. Tree crowns turn yellow-green in spring, regain their usual green in summer, turn red and gold in autumn and cool to blue-green in winter.

On PC a lightning flash uses the windows' daylight lamps. The windows facing the bolt cast the brightest blue light. A strike within 560 metres cuts the power. `House.set_mains` updates lights and appliances together, then paints the rooms in view. The lights flicker back on from 0.38 to 1.05 seconds. The supply settles at ten seconds. Changing to clear weather or tidying cancels the trip, even during the flicker. See [what keeps running and what needs a fresh press](interactions.md#when-the-lights-go-out).

The PC rain field holds up to 13,500 drops in one batch. The same gust moves the cloud banks, bends the treetops, drives streaks toward the glass and pushes rain rings across the paving. All the moving crowns in each yard share one surface. In a hurricane the shelter check also samples the roof map upwind. Both eyes and the rain that lands in a bucket use those same heights. `lib/yard_gusts.gd` checks three loose toys at a time. Walls and fences shelter them. A hand, a seat or enough water in a bucket keeps the wind from moving it.

The window skies and yard domes share a line of sight, a sun and a moon. The house clock moves them. Local midnight advances the moon and checks the season. The moon follows the real one: its age counts from a known new moon (6 January 2000, 18:14 UTC) in months of 29.53 days. It waxes lit on the right and wanes lit on the left, as seen from the north, with a little light even at its thinnest.

- `lib/weather.gd` sets the wind, light and rainfall. A storm flash lights the sky and briefly lifts the ambient light when you stand in a yard or a room with a window; in a windowless room it stays dark. The weather's share of the ambient light is added as an offset, so a share set by anything else stays. The thunder waits one second for each 343 metres to the strike.
- `lib/rain_cover.gd` reads the rooms and pitched roofs once. A height map keeps rain and snow out. A second test follows the [umbrella](interactions.md#the-umbrella) along the wind. The sound, the falling drops and water collection use the same shelter.
- `lib/precipitation.gd` draws one batch of 1,780 drops in Rain or 2,700 in Storm. The wet street and paths stay in view with the yard, even through windows. Winter brings 365, 980 or 2,310 flakes. Heavier falls bring stronger wind and more frost around each pane. Beads and frost fade with distance.
- `lib/drive_snow.gd` lays one blanket across both lawns, the sloping drive, the walks, the patio and the street. The snow thins under eaves and follows the ground beyond the garden. A grid stores the ground height and shelter. Its points spread farther apart in the distance. Hands and tools cut into nearby samples. A second value holds snow thrown on top. Fresh cover fills the tracks up to 2.4, 6.2, 11.5 or 42 cm. Snowed in starts with about 1.15 m against the front door and builds to 1.40 m. Only the high bank resists walking. When the bank changes, a small set of blocks on the landing follows the cleared path.
- `lib/snow_hand.gd` offers the Grabber a handful of snow only at the surface or below it. Releasing a packed ball sends it off at the speed of the hand. `lib/snow_play.gd` checks the path of each ball and each clump from the blower against the glass, walls and trees. One batch draws the flying snow. Another draws the marks as they slide and melt.
- `lib/branch_snow.gd` coats the upward faces of each tree. A hit shakes loose a share of that tree's snow. Falling clumps start at points on those same faces. Only flying snow tests the full outline of the branches.
- `lib/window_sash.gd` moves the lift rail on flat windows, shortens the glass collision shape and clears the frost or rain from the gap. The living and dining room bays use `lib/bay_window.gd`. The porch frame locates one fixed picture window and two outward swinging sides. Each side has its own pull, hinge and glass. The glass, collision and weather move together. An open window lets more outside sound through.
- `lib/weather_sounds.gd` keeps the outdoor mix on one bus and follows the clearest yard. Opening a door changes what you hear. Where the yard overlaps a room, the room wins. Wind drives taps on each nearby pane. Try the kitchen sink and the corner of the rumpus room. The treehouse has rain on the boards above, leaves to one side and a few drips. Summer nights have crickets. Spring and summer days have birds. Autumn brings rustling leaves and winter a quieter wind.
- `lib/umbrella_rain.gd` checks shelter at both ears. The outside rain reaches the exposed ear first. The soft drum stays at the centre of the rim. Individual drops land on the curved fabric and follow its tilt. Two reusable 3D players share eight recorded drops. Under an eave only the exposed panels make new taps.
- Clear and Cloudy put the weather tick to sleep once the sound fades and the pipes empty. The audio server keeps playing the beds. A timer wakes the next bird. A change of daylight updates the mix. Autumn still has a breeze: the leaves' own timer moves the wind on.
- The beds follow the same day, dawn, dusk and night weights as the house's colours. Dawn brings a chorus of the garden birds over the waking street. Dusk brings their evening song and summer's first crickets. Spring nights have a few slower crickets under a light breeze. In Local time or the 15-minute cycle they cross over as the sky changes, never at a set hour.
- Each weather loop starts once, at a random point, while the house warms up behind black. Starting a long recording part way in costs the Quest most of a frame. After that no loop is stopped. One that has been silent for two seconds pauses, and later plays on from where it was. A window's taps, a gutter and the treehouse each switch on a little nearer than they switch off, so standing at the edge doesn't flicker them.

### Where the rain goes

In a PC hurricane, `lib/window_rain.gd` tracks raised sashes and open casements. The inward wind and the area of the opening determine the rain caught by each gap. On a bay, the swinging pane shields part of the opening depending on which way the wind blows. A shared stream feeds the rain into the water simulation in small batches. `window_rain_litres` records this supply separately from the gutters and from rain falling directly into outdoor vessels. Closing the window cuts off the spray. The water already inside stays there.

The PC hurricane can also back up the storm line under the laundry. Only rain that made it past the downspouts can enter the well. Above 40 mm an hour over the roof, up to 0.95 litres a second can branch off. The rest goes on to the street. The well holds 2.4 litres. Its float starts the pump at 1.55 litres and clears a smaller last trickle after a short wait.

During a power cut the pump stops. The well can then overflow onto the concrete. The branch stops adding water when five litres are already on that slab. A basket across the slots blocks flow between the slab and the well. Once the power holds, the pump empties the well and the floor drains back into it. With drying off, the last thin film stays on the floor and goes to sleep.

The grate plays a recording of running water. A trickle under the cover grows louder as the well fills, then swells when water spills through the slots. Only flow from the storm line drives that sound. It fades when the grate is covered or the flow stops. The electric motor and splashes in the puddle play independently.

When the pump empties the well, the motor winds down and the last water can be heard in the pipe. A short pump run leaves a softer gurgle. Cutting power with water still in the well skips that sound. Tidy silences both.

`WaterDrain.summary` includes the well in `active_surface_litres`. Its share is `sump_litres`. The flow through the branch is `basement_inlet_litres`, already counted in roof rain. The pump reports only water it sends away. Use `python tools/test_godot.py --pc-detail --room flood` to check the balance, power cut, obstruction, evaporation and reset.

Run `python tools/test_godot.py --pc-detail --room hurricane,yard-gusts,weather,rain-runoff,umbrella` to check the two bands, the shelter map, open and closed windows, a mug catching spray, the wet and dry bucket and the return to clear weather.

One millimetre of rain on a square metre gives a litre. Every fifth of a second `lib/rain_runoff.gd` collects the rain that fell on the five guttered roofs. It counts overlaps only once and leaves out roof cutouts. The water takes a second in the gutters, 0.6 seconds in the downpipes and two seconds underground to the street grate. A blocked drain holds the water until it can take it. The line empties even after the rain stops. Each roof receives its share of the footprint. While a hand or object is under an outlet, the same water solver as a tap takes over that fall. Water landing in the grate continues through the buried line. Only water caught in a vessel or deflected elsewhere leaves the batch. Empty outlets share a single mesh.

Use `WaterDrain.summary(tree)` to read litres. `roof_rain_litres` equals the amount at the street drain plus `roof_transit_litres`. Transit is already part of `falling_litres`. Open vessels catch their own share through the exposed mouth. `caught_rain_litres` records it before any vessel multiplier. Rain that hits a flame counts in both `steam_rain_litres` and evaporation. Only the cooling effect runs 36 times faster so exposed coals go out in seconds. The indoor fireplace stays dry. Individual streaks and the paving sheen are visual. Snow depth is separate from the liquid water totals.

Run `python tools/test_godot.py --room weather,umbrella,rain-runoff,menu` to check the settings, sounds, shelter and water. The benchmark tour has a weather pass, which runs when the word `weather` is in the `bench` file (or with `-- --bench --bench-weather` on a PC). It compares the same lawn in clear weather, in rain and under a moving umbrella. It also visits the kitchen sink, the rumpus room, the treehouse, a yard storm and a snowy lawn, and compares the front walk clear and with autumn leaves. It runs once, after the tour or after the last detail level, never once per level. The tour and every level start in clear summer weather. For a short desktop comparison, start Godot with `--xr-mode off --path godot -- --bench --weather-only`. Check the full release tour on Quest 3 at 72 Hz before judging the cost.

### The town's hills

`town/terrain/terrain.gd` holds the height of every point in the PC town. It is worked out once, before anything is built. The heights are measured from the street outside 742.

- **Ask it, don't assume a level.** `height(x, z)` is the lawn and the walks. `ground(x, z)` is what you stand on, with the roadway sunk between its kerbs. `gradient` and `normal` give the slope.
- **Corners and kerbs come from one place.** `terrain.gd` plans each rounded corner in `turns`, and `_sunk` says how deep the road and the walk lie at any point. The drawn streets, the collision and the gutters all read these. `collider()` is the ground as drawn, with a real step at each kerb. `ramps()` closes that step with a slope on the layer that only feet and wheels touch.
- **Three ways to follow the land.** A building stands on its own level pad, so its parts use `lot.floor`. A single thing, such as a lamp or a bench, is lifted by the height under its foot. A wide flat mesh is laid out flat and passed through `drape`, which lifts its corners and cuts only the triangles that cross a fold in the land.
- **A new building** gets its pad from its `lots` entry. A place that must stay level goes in `PINNED` (level at the old height) or `LEVEL` (level, but it may be raised).
- **Shaders** read a small picture of the heights, sent by `publish`. Include `town/terrain/ground.gdshaderinc` to use it.
- **Collision** is made from the same heights. It is a thin skin, so `house.gd` keeps a net far below that lays small fallen things back on the ground.

The car reads the ground under each wheel and leans to match. It feels the hills that way and not by collision. Everything else it bumps into as before.

### Autumn leaves

Select Autumn under Season. The five trees change colour. Each has a finite supply of leaves. Most start on the ground. The rest tumble down in the wind. A gust lifts a few loose leaves near you. Walking through them kicks some up with a rustle at your feet. Rain makes them darker, quieter and harder to lift.

Piles survive changes of weather and season during a visit. **Tidy the house** restores the original scatter and refills the branches. Starting a new visit does the same.

Run `python tools/build.py` to include `leaf_yards` in the house layout. It comes from plantings, paving, slopes and obstacles in the room specs. `lib/leaf_ground.gd` checks nearby footprints. Leaves slide round the trunk and brush along a hedge or fence. They can pass under the canopy. Each tree uses one batch of copies.

`lib/autumn_leaves.gd` groups settled leaves in 24 cm squares. Adding a leaf raises the pile a little less with each layer. A timer checks the wind and footsteps every 0.16 seconds. Only flying leaves get a frame update, at most 40 at a time. Two 3D players share six recorded rustles. The timer and flight both stop outside autumn.

While a yard is visible its trees shed a leaf every half second to two seconds, sooner in a gust. Larger blades lift more slowly. A fast leaf can skip before it settles. Each batch has fixed bounds that expand if a leaf travels farther.

The garage can carries up to 96 leaves in one batch. Lay it on its side to scoop a pile. Turn it over in the yard to empty it. `lib/leaf_fire.gd` checks nearby flames against the pile or the open can. Up to four fires can share three batches for flames, drifting smoke and ash. Each consumes actual leaves. The recorded crackle follows the can and grows louder with lighter fluid. Water can put the fire out.

#### Connecting yard tools

After the house and weather have loaded, use `app.weather.leaves` or look up `get_tree().get_first_node_in_group(&"autumn_leaves")` once. Use world positions in metres. These calls return zero outside autumn.

- `sweep(from, to, radius)` moves a round contact along the ground. Pass the previous and current tool head centres. It returns how many leaves moved. The radius is capped at 1 m. A stroke longer than 2 m is ignored.
- `blow(origin, direction, reach, strength, delta)` pushes a widening stream from the nozzle. Pass the forward vector, reach up to 5 m, power from 0 to 1 and the physics step in seconds. It returns how many leaves took off this step. Keep calling while running to push leaves already in flight.
- `count_near(point, radius)` counts settled leaves within up to 6 m of a ground point. A stroke can move the same leaf several times. To measure progress, count what is left in the patch. The field's `amount` includes leaves in flight and in the can. It excludes leaves still on the branches and those that have burned.

Run `python tools/test_godot.py --room leaves,weather` to check the rake, wind, burning pile, can, frost, snow cover and wet paving through windows. Add `weather` to the `bench` file for the release tour. The weather pass compares the clear summer walk (`weather:clear_walk`) with five seconds of blowing leaves (`weather:autumn_leaves`). Its last six views check a pile as it lights, a blade cutting through a blizzard, flurries through the kitchen window, the wet street on approach to the living-room window, snow seen through the TV-room arch and repeated snowball hits on the front bay.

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


func tidy() -> void:   # optional: "Tidy the house" in the menu puts things back
	pass
```

- Find parts by name with `find_child`. They are the `split` parts in the spec.
- Keep measured points in the prop's own frame, and turn them into world positions with `prop.global_transform * point`.
- Use `godot/lib/hands.gd` for anything a hand does: fingertips, poses, taking hold of a part, and `godot/lib/haptics.gd` (`Haptics`) for shaped Quest 3 TruTouch haptic waveforms (ticks, clacks, spring strain, coil snaps and thuds). `godot/lib/touch_points.gd` handles simple touch buttons (a test's fingertips in `PushButton.fake_tips` touch them too, as they push buttons), and `godot/lib/media.gd` finds the user's own files.
- For sound that comes out of a thing, use `godot/lib/speaker_feed.gd`: play on its bus and it is heard from the spots you gave it, split left and right between two. Set `feed.source` to the player and call `feed.wake()` when you start or resume it. The feed sleeps by itself while that player is stopped or paused, so a speaker that plays nothing costs nothing. For glowing text on a thing, use `godot/lib/readout.gd`.
- A behaviour with a `hit(by, at, speed)` function is told when something thrown strikes its prop. A behaviour with `tidy()` is told when the player tidies the room.
- `house.light(room, on)` darkens or lights a whole room (the light switch uses it). A yard has a light too (the porch light): with it off, the yard is a shade darker after dark. `house.dim(room, level)` turns it part way down, from 1 (full) to 0 (as dark as off): the dimmer knob uses it. `house.set_time_of_day(mode)` shifts the house between `"day"`, `"twilight"` and `"night"` palettes (decision L2), and `house.set_glow(room, source, colour)` adds subtle local appliance spill (the CRT TV, an open fridge, a lit microwave) in darkened rooms. The TV's spill follows the picture when the episode has a glow track beside it (`tools/media.py glow`), painting the room again only while it is drawn and its light has changed enough to see. Watertight room shells and closed boxes use `CULL_BACK` so only visible faces are rasterized.
- **Windows take the light too.** Painting a room also sets its window glass (`House.window_light`): the glints and sheen catch the light on the side you look from, so they don't shine white in the dark. Once a room's lamps light it brighter than outdoors (dusk, night), its glass glows warm lamplight seen from outside, and seen from inside it faintly mirrors the lit room and dims the view out. Only the lamps count: a TV's flicker or an open fridge doesn't make the glass glow. The glow lies fully over the painted room far off, but only lightly over the real room drawn close up, so that stays readable. By day, or with the room's lights off, the glass is clear, and from inside its glints stay white in the daylight. It is all worked out when the time of day or a light changes, never per frame. `godot/tests/rooms/house-time.gd` checks it.
- Outlines for things a behaviour makes itself: `app.house.outline(mesh)` gives a mesh its silhouette and `app.house.box_lines(mesh, box)` a box's edge lines. Both hang the outline on the mesh, so it goes where the mesh goes, and the Outlines setting covers it. Never add an outline beside the thing it outlines.
- A behaviour that moves or hides a part the build made must find it by name (`find_child("piano keys")`), or the part must be named "moving ..." in the spec: that is how the bake knows to give it its own outline. Parts found by a pattern (`find_child("moving tap*")`, `begins_with("moving book")`) are not known to the bake by that, so they must be named "moving ...": `godot/tests/rooms/outlines.gd` reads the behaviours for such lookups and fails if a part one finds has no outline of its own.
- **The house's one time.** `app.house.time_dict()` is the time every clock shows: `{"hour", "minute", "second"}`, the real time where you are until a clock is set. `app.house.set_time(hour, minute)` sets it for the whole house, and the `time_set` signal tells every clock to show it at once. `House.time_text(time)` writes it as a clock with figures does ("7:05"). The clocks with hands (`mantel_clock.gd`), the alarm clock and the microwave's idle display all read it, and the sky follows it when Time of day is "local". Each of them can set it: take a clock's minute hand and turn it; on the alarm clock, hold the bar in and turn the knob on its side (five minutes a click; turned alone it sets the alarm); on the microwave, punch four digits and START (1-2-3-0 is half past twelve; a cooking time is three digits at most). After a cook the microwave says END for four seconds, or until its door is opened, and then it is a clock again. "Tidy the house" puts it back to the real time. A new clock reads the same: never the system clock itself. `godot/tests/rooms/house-time.gd` checks it (`--room house-time`). The hall clock counts the hour at the dial. A strike on a brass weight makes a separate metal note. The wood around it keeps its own knock.
- **Scorch marks.** A lighter or candle within 3.5 cm of a surface leaves a small singe. Hold it still to grow and darken the mark, or move it to draw a trail. The flamethrower heats the first surface it reaches. Its footprint widens with distance, up to a 24.5 cm radius. Its outer flames can catch nearby objects. Burning lighter fluid marks the surface under it. Gas rings, logs, coals and burning leaves heat the underside of things above them. A hot oven toasts the whole item.
- **Where a burn lands.** `Fire.scorch_mark` checks what a wick touches. `Fire.scorch_hit` takes an existing ray hit. Both find the visible face on the struck object. Flat patches share one disc. At an edge or bend, `lib/scorch_patch.gd` fits the mark to the mesh. The mark moves with its parent. The shader grows the burn without rebuilding the mesh. Wood and paper go brown then black. Glass, metal and ceramic collect grey soot. Water prevents new marks and stops existing ones from growing.
- **Limits and cleanup.** The house reuses the oldest of 40 solid marks. A curtain or rag can also hold four spots in its own weave, so they fold with it. The dishwasher cleans the objects inside it. Tidy clears the marks and undoes oven darkening. `godot/tests/rooms/scorch.gd` checks placement against the visible triangles throughout the house. Kitchen and basement tests exercise cloth, cooking, washing and the actual jet.

`tv.gd` is the worked example for fingertip buttons and shared knobs. `record_player.gd` shows how a behaviour passes a sleeve or disc from a pocket to the shared Grabber. The interaction tests exercise both behaviours.

## Coordinates

| | x | y | z |
|---|---|---|---|
| Room specs, Blender | east | north | up |
| Godot (glTF) | east | up | south |

A room point (x, y, z) is Godot (x, z, -y).

## Sweeps

`python tools/check_sweeps.py` looks for the faults a walk through the house would find, before anyone has to walk it. It reads what the app loads (`godot/generated/<room>/room.glb` and the outline files beside it), every built room, upstairs too. It changes nothing and never fails a build: it prints a list for each room, and `--json <file>` writes the same list with its measurements. Name rooms to sweep only those; `--sweep travel` runs one sweep (a name it does not know is an error, not an empty list); `--top 5` prints the worst five of each.

| Sweep | What it reports | How it tells |
|---|---|---|
| `surface` | A part open at the back, paper-thin, or drawn one-sided and seen from behind. Faces of two parts in the same plane (they flicker). | A line is drawn back from each face: if nothing stands behind it within 30 cm, or anywhere in its own prop, its back can be seen. A flat sheet is hidden only by what it lies on (within 5 mm): further off, its edge shows it has no thickness. A thing a hand can carry is turned over, so only the thing itself hides its backs, not the shelf or board it is on. Doors, lids and drawers are looked at again wide open, when a hollow door shows. Two faces within 1 mm of one plane that overlap, in different colours, flicker if both can be seen. |
| `travel` | What every hinged door and lid and every drawer passes through on its way open: its neighbour's door, a knob, the fridge, a box on the counter. | The part is moved through its whole travel in small steps (3 degrees for a hinge, 2 cm for a drawer). It is tried both ways round: points every 2 cm over the moving part against the faces of what stands near, and points every 2 cm over what stands near against the moving part's own faces. The second finds things smaller than the gaps between the first's points (a 15 mm knob). A point that starts clear of a face, crosses it and goes on more than 4 mm behind it, still over the thing, has passed through. Each is also tried against its neighbours standing wide open. |
| `attached` | A piece, or a group of pieces, that is joined to nothing fixed (a brake light off the car, a peg short of its board, a bulb and its socket hanging under their ceiling rose), and a cord, rail or rod with an end that joins nothing. | Touching is within 2 mm, or one pushed into the other. Starting from the walls, floor and ceiling, whatever touches them is fixed, then whatever touches that, and so on. What is never reached floats: alone, or as a group that only holds on to itself. A group with a part the app moves in it (a door in its frame, a drawer) may stand 12 mm clear. |
| `outline` | A part the app moves, or one riding on it however far up, that has no outline of its own, so its lines stay behind in the room's fixed ink. An outline left over for a part that is gone. | `ink.glb` is read as the truth for which parts carry their own outline (the bake's rule, above, is not repeated here). Every part with a shared interaction, tagged `moves` or that a hand can carry, and everything under one, must have its `Ink <name>` there and its `lines_<name>_*.bin`. It also reads each behaviour for parts it moves itself, and lists behaviours that make meshes with no outline, to look through. `godot/tests/rooms/outlines.gd` asks the same of the running app. |
| `small` | Things a hand can take that are smaller than a hand, buttons whose hit area is bigger than they are, and carried things with touch buttons. | The Grabber takes whatever is within 8 cm of a squeezing hand, so a small thing has a zone round it far bigger than itself. |

Things lying through each other at rest are the build's own test (decision D11, `find_overlaps` in `build_room.py`); the travel sweep only repeats what the build wrote in `report.json`.

What it can't see: anything a behaviour makes while the app runs (the TV's cord, the piano's own keys and their lines, the remote's buttons) is not in `room.glb`. Nor does it move what only a behaviour moves (the garage door's sections, the toaster's lever). Those still need the checklist below and a look. A travel finding's depth is how far a point got behind the face it crossed, not how deep the two things overlap.

What is left out on purpose, so the list stays short enough to use: walls, floors and ceilings are one-sided on purpose; cloth is a sheet on purpose; two faces of the same flat colour can't be seen to flicker; two shut boxes back to back hide each other; a door's hinge edge always turns a little way into what it hangs on; a point that starts resting on a face says nothing about passing through it, and a door's lining that starts sunk in its cabinet is not passing through it when it comes out; a piece under 15 mm across, and less than 20 cm² of bare back, are not reported; a door's own knob is how a hand is meant to take it.

`tools/test_check_sweeps.py` tries each sweep on a few boxes with known faults (a plate flush in a wall, a box with no back, a sheet standing off a wall, a peg 5 mm short of its board, a hook short of its board with a tape hanging on it, a door with a post or a 15 mm knob in its way, a knob two steps up a moving door).

**The checklist for every prop.** Whatever is asked for is built whole and in the world. Before a prop is called done:

- Both ends attached: a cord goes into the thing and its plug into the socket; a peg meets its board, and the board its wall.
- Looked at from all sides, open and shut: nothing see-through, hollow or flickering from behind, beside or below.
- Its sound comes from the thing itself, not from the air or the player's head.

## Testing without a headset

- `python tools/test_godot.py` checks the Grabber with fake hands.
- `godot --headless --xr-mode off --fixed-fps 72 --path godot res://tests/test_house.tscn -- --media <full path>/godot/tests/media --room walk-cost` prints what coming up to the piano costs (`godot/tests/rooms/walk-cost.gd`, lines starting `WALK COST`). The stick walks the body from the front hall into the piano bench, to the fireplace, and across the TV room. Then the head walks, as your real legs do, into the bench and on into the piano's case, and stands there. The hands play the piano's keys, turn about with the same run 40 cm over them. Each frame's physics step and the rest of the frame are timed, with how many loose bodies are awake. It also counts what is on to be drawn from the bench, looking each way and leaning over the piano as far as through the wall. Its checks compare the lower quarter of the times, so another program on the machine does not fail them. It can't time the headset's drawing. `tools/test_godot.py` runs it only once it has a `walk-cost` entry in `SLICE_NEEDS` (living-room, front-hall, tv-room).
- Probes time one part of the house before and after a change. They check nothing; compare their numbers. Run each with `godot --headless --xr-mode off --path godot -- --run-shot-script res://tests/<probe>.gd`:
  - `hands_probe.gd` (add `--fixed-fps 72`): what the player's body and hands cost each physics step, in open floor, at a wall, through doorways and on the stairs (`HANDS PROBE` lines). Add `--probe open,wall,doors,stairs,bench,frame` after the script's path to run only some of the walks.
  - `view_probe.gd`: what `RoomView` costs a frame on the benchmark tour's walks: the look, the draw and the rest (`VIEWPROBE` lines).
  - `water_perf_probe.gd`: what spilt and running water costs a physics tick, with the water ledger.
- The benchmark tour (`godot/tests/bench.gd`) accepts space-separated level names in the Quest `bench` file. On PC use `-- --bench --bench-levels base,old-base`. Compare one setting at a time and repeat the base run on the warm headset. `sweep` runs every level. Only a headset can measure the XR settings. See [the testing guide](quest-testing.md) for the night, weather and doorway routes.
- `godot --headless --xr-mode off --path godot --quit-after 300` runs the app for a few seconds and prints its log: script errors, what the TV and record player found, and frame times.
- Putting a file called `autostart` in the episodes or music folder switches the TV on, or puts a record on, at launch. The log then shows them playing.
- To log pose heights, frame times and media filenames, pass `-- --diagnostics` on PC or put an empty file named `diagnostics` beside the Quest's episodes folder and restart. On Quest, read the log with `adb logcat -s godot`. Remove the marker and restart when finished. Review logs for personal details before sharing them.
- With diagnostics on, a `POSE` line every second gives head height, hand heights and frame rate, and where the frame went: `slowest_ms` (the slowest frame that second), `physics_ms` (a physics step), `draws` (draw calls), `rooms` (how many rooms are drawn) `awake` (how many are not resting), `sound_us` (the most the sound walls took in a frame, in microseconds) and, on a Quest headset, `gpu_ms` from Meta's OpenXR performance metrics extension. When OpenXR runs on a Quest 3, main projection layer quality sharpening and quality supersampling (`OpenXRFbCompositionLayerSettingsExtension`) are switched on so cartoon ink lines stay crisp in the headset compositor ("How sharp the headset draws", above). If the frame rate drops, the number that grew is the place to look.
