# Room sheet: TV room

**Status:** built. The first room, which set the quality bar and proved the pipeline.

## References

- Josh Weinstein's staff floor plan (downstairs, top left) for where the room sits.
- The show, seasons 3 to 8: brown couch facing the TV, the sailboat picture above the couch, a floor lamp with an orange shade, pink walls, teal-green carpet, an oval rug, a purple TV with rabbit ears and a set-top box.
- The game's own TV room, which supplies the props.

## Size and shell

- **Room:** 4.2 m west to east by 4.6 m south to north, about 19 m², the size of a real family room.
- **Ceiling:** 2.44 m.
- **North wall (backyard side):** a window 1.7 m wide and 1.4 m tall, sill at 0.8 m, with the game's frame and yellow curtains. East of it, the glazed wooden patio door (`solid: false` frame so only the hinged leaf stops the body when shut, swinging wide open into the TV room for unobstructed walking onto the backyard patio).
- **East wall:** an arch to the kitchen, 1.2 m wide and 2.1 m tall, at its north end.
- **South wall:** a wide arch to the living room, 1.8 m by 2.1 m, in the middle.
- **West wall:** solid.
- **Offset:** `[0, 0]`. This room is the origin of the house.

## Layout

The TV stands against the west wall, facing east, with the couch on the east side facing it and the oval rug between them. The stereo shelf with the record player is under the north window, between the two speakers. The floor lamp and the side table with the phone are at the couch's south end, and the magazine rack at its north end. The plant is in the north-west corner and the walker near the rug. The two oval portraits hang on the west wall north of the TV, because the window, curtains and patio door fill the north wall.

## Props

All from the game except the couch (`models/sofa.glb`, CC0-1.0, built by `tools/blender/make_sofa.py`): it matches the show (round back, three buttons, three cushions) in 2,032 triangles and is painted the style guide's brown.

| Prop | Real size | Tag |
|---|---|---|
| TV with rabbit ears and set-top box | 0.9 m wide, about 1.2 m tall with the ears | opens |
| Couch | 2.1 m long, 0.8 m deep, 0.83 m tall | fixed |
| Sailboat picture, the game's own | 0.9 m wide, centre 1.6 m up | grabbable |
| Oval rug | 2.6 m by 1.8 m | fixed |
| Stereo shelf with record player, books and records | 1.4 m wide | fixed |
| Two speakers | 0.55 m tall | fixed |
| Floor lamp | 1.6 m tall | fixed |
| Side table with lamp and phone | 0.5 m wide | fixed |
| Magazine rack, plant, walker, portraits, ceiling light, vent, switch, outlets, doormat | real sizes | fixed / grabbable |

The record player is enlarged 15% (spec `grow`), because as cut from the game a real 30 cm record overhung it.

The TV's speaker grille is squashed to 72% of its height (spec `grow`), to make room for the volume knob above it. The stereo shelf's fourth game knob is the record player's volume knob.

## Interactive

- **TV** (`behaviours/tv.gd`). The left button on the set-top box turns the set on and stays in; the right one turns it off. The top knob changes season and the bottom one changes episode: hold and twist, and the knob strains, then gives way with a chunk. Turning on plays a random episode of yours, starting after the opening titles, with a moment of snow between channels.
- **TV volume.** A blue knob with a white mark, above the speaker grille. As the room starts it plays as recorded. Clockwise is louder; anticlockwise it ticks down to silent at its stop. It stays where it is left.
- **TV remote.** A chunky 80s remote, dark plum plastic with rounded edges and a red infrared window at its front end, lying on the couch's south arm (`models/tv_remote.glb`). It has five raised buttons, each marked: power (red, round), channel up and down (yellow arrows), and volume up and down (teal plus and minus), with POWER, CH and VOL printed beside them. Press them with a fingertip of the other hand, or pull the trigger of the hand holding it for power. It works anywhere in the room.
- **Couch** (`behaviours/couch.gd`). Squeeze a hand on a cushion to sit there, facing the TV (decision R8). The south cushion has the remote by it. Push the stick or walk away to stand up. The last shot of a showcase: sit, pick up the remote, turn the TV on.
- **Record player** (`behaviours/record_player.gd`). The album is a gatefold standing in the shelf's bottom right compartment. Take it out, open it, and slide a sleeve out of its pocket, then the disc out of the sleeve. Lift the lid, put the disc on the platter and swing the tone arm onto it. Where the needle lands picks the track. Three touch buttons on the front step and pause. The shelf's fourth knob is the volume, as on the TV. A "now playing" stand on the shelf top holds whatever you prop on it. With songs cut from your episodes (`clips/tv-room/record`), one more album stands on the right speaker, with a sleeve and label of our own drawing: six songs a side, and you turn the record over for the others. "Tidy the room" in the settings puts it all back.

- **Phone** (`behaviours/phone.gd`). The green desk phone on the side table. Lift the handset to pick up and hear the next show clip in turn, or a dial tone if you have none; press a key for a particular one (1 is the first). The voice is faint until the handset is at your ear. Put the handset back to hang up. A curly cord joins the handset to the phone. The keypad is drawn from scratch (`tools/draw_keypad.py`), since the game's phone has a plain panel there.
- **High wall air vent** (`behaviours/air_vent.gd`). Mounted on the east wall by two slotted steel screws; touching each screw with the garage's spinning cordless drill (or twisting a screwdriver) backs them out until the metal grille pops off the wall onto a dynamic body, revealing the dark duct recess behind it. Also, shooting the TV with Homer's revolver switches the TV on or steps to the next channel!

Later: rabbit ears that detune the picture, curtains that open, and a "These Things I Believe" sleeve to find.

## Easter eggs

- **Moe's prank calls** on the phone, slots 1 to 4: four calls from season 1, cut from your own episodes (`clips.json`).

## Checks

- Ceiling 2.4–2.5 m. TV 0.85–0.95 m wide. Couch 2.0–2.2 m long and 0.75–1.05 m tall. Patio door 2.2–2.4 m. Floor lamp 1.5–1.7 m. Plant 1.0–1.2 m. Light switch plate 10–13 cm.
- Seated on the south cushion: eyes 1.15 m up, the whole TV in view, the remote in reach. Sitting down for real afterwards puts the eyes back at 1.15 m. The remote picked up first comes with you onto the middle cushion and still works. `godot/tests/rooms/tv-room.gd` checks this.
- Shots: from the couch to the TV, from the TV to the couch, from the living-room arch to the window, and from the patio door to the kitchen arch.

## Open questions

From a headset walkthrough (2026-12-06):

- Plant: something about taking hold of a leaf was not right, and was left for later. What was wrong is not yet known.
