# Springfield Elementary

Built for the PC town. Headset review is pending.

## References

The pale raised entry, round clock and repeated plum window frames follow the early school views in the [gallery](https://simpsons.fandom.com/wiki/Springfield_Elementary_School/Gallery). The upper storey is scenery. Compare season 3 episode 23 at 04:30 and season 6 episode 21 at 16:59 and 17:23 for the teaching wall, red chairs, pale green paint and high windows. See also the [location article](https://simpsons.fandom.com/wiki/Springfield_Elementary_School).

The classic opening shows the tiered ensemble, orange paneling, blue floor, and a short exit passage at 35–44 seconds. The shot does not show which corridor the doors open onto. The west wing gives the room daylight and a direct route to the main hall.

The offices and the cubby corridor are our own design. They follow how a small school works, not a set from the show.

## Size and shell

The room measures 22 m east to west and 15 m south to north. Its ceiling is 4 m high. Door and furniture clearances set the walking scale. The room offset is `[-139, -5, -0.34]` in house coordinates.

- The south opening starts 10 m along the wall. It is 2 m wide and 2.3 m high.
- The north opening starts 10 m along the wall. It is 2 m wide and 2.3 m high.

## Layout

Follow the lockers to the rear playground. The double blue doors past the west lockers lead to the music room. Across the hall, walk through the oak doors and turn right into the fourth grade classroom.

Compare the classroom scenes in [Kamp Krusty](https://www.simpsonsarchive.com/episodes/8F24.html) (season 4, episode 1). The bell, clock, switch, bulletin board and low bookcase with the globe go on the corridor side.

Sit at a desk facing west. The teacher’s desk and chalkboard are ahead. The three red windows on the left look south over trees in the front yard. The back wall is solid, with a map and the art and science tables. The door on the right leads to the cubby corridor. The opening camera enters through the middle window and turns towards the board.

The general office is just inside the front doors on the west side. A hatch with a wooden shutter faces the entrance, so whoever sits there sees who comes in. The office door is beside it. The principal’s office is behind the general office. Visitors pass the first room to reach the second.

The oak double doors opposite the music room lead to the cubby corridor. It runs along the north side of the classroom, with two windows onto the playground. The doors start shut and swing into the main hall, leaving the turn into class clear. An open doorway at the east end, at y 12.25 to 14.25, leads into [the commons wing](../school-commons/sheet.md).

The narrow door by the playground exit goes to the upper storey. It is for staff and stays shut.

| Room | x | y | Way in |
|---|---|---|---|
| Hall | 8.80–13.20 | 0–15 | street and playground doors, 2.0 m |
| Classroom | 13.32–22 | 0–11.48 | one hall door, 1.02 m |
| Music room | 0–8.68 | 4.12–15 | blue double doors |
| General office | 3.86–8.68 | 0–4 | 1.0 m door |
| Principal’s office | 0–3.74 | 0–4 | 1.0 m door |
| Cubby corridor | 13.32–22 | 11.60–15 | oak double doors, 2.0 m |

A folded paper boat marks the sign of each room in the new block, in a colour of its own.

## What each new room is for

**General office.** The clerk’s desk stands under the hatch, with the phone, the in-tray and a drawer for the keys. Files, staff post and the waiting bench share the north wall, clear of the door. Announcements and copying are done at the counter under the west window. The health corner has a cot, a curtain, a first aid cupboard, a sight test and a height chart. Painted feet show where to stand for the test.

**Principal’s office.** The desk faces the visitors and has the window beyond them. The top drawer holds what was taken away in class. The rows of books are drawn round solid blocks. The red and the blue book at the end of the middle shelf are real ones.

**Cubby corridor.** Twelve bays, one to a child, each with a peg, a seat and a shoe shelf. The names run from the east end. The boats on the wall and the drawings belong to the same twelve children. Under the windows are a bench for changing shoes, the lost property box and a trough of beans. The river on the floor leads east, to where the wing will be.

The sign script `godot/town/wayfinding/wayfinding.gd` draws everything printed or painted: notices, charts, books, names, the river and the seedlings. The clay views do not show it.

## Props

| Object | Size check in metres | Tag | Source |
|---|---|---|---|
| chalk eraser | x 0.05–0.065, y 0.15–0.17 | grabbable | wall_box |
| chalkboard slate | y 6.5–6.7, z 1.5–1.6 | fixed | room geometry |
| stair door | y 0.88–0.92, z 2.1–2.18 | fixed | room geometry |
| hatch counter | x 0.58–0.62, y 1.55–1.65 | fixed | room geometry |
| hall locker pair | y 1.15–1.25, z 1.78–1.86 | fixed | room geometry |
| classroom cupboard | y 2.35–2.45, z 0.85–0.91 | fixed | room geometry |
| office desk top | top z 0.74–0.78 | fixed | room geometry |
| principal desk top | top z 0.74–0.79 | fixed | room geometry |
| cubby seat | top z 0.38–0.42 | fixed | room geometry |
| hall and office loudspeakers | two at 3.0, one at 2.4 above the floor | fixed | room geometry |

The classroom saxophone stands on the reading shelf, in a wooden cradle of our own. The film sees its bell through the front window, so it keeps that place and size. Its solid shape is one rounded block. The cradle fits close round the bow and holds it up. A new horn model must keep its size and origin, or the cradle must change with it.

## Interactive

Move the mail at the entrance. Try the chalk eraser, teacher’s ruler and locker doors. Try both handles of the blue doors and walk between the risers. Pull the hatch shutter down to its counter and push it up again. Open the oak doors with a hand on either side of the gap. Return through the playground.

- **Hatch:** ring the two brass tubes with a finger. Pick up the visitor book.
- **Announcements** (`behaviours/microphone.gd`): take the microphone from the counter under the west window and pull the trigger. It clicks. With [clips from your own episodes](../../docs/audio-and-clips.md), the next announcement comes from the wooden loudspeakers in the hall and the office. Pull again, or put it back, to cut it off.
- **Office phone** (`behaviours/phone.gd`): pick up the handset on the clerk's desk. It has the dial tone, or calls for the school from your own episodes. Hang up and the next pickup brings the next call.
- **Office:** lift the handset for the dial tone. Open the desk and file drawers. Play the six chime bars, turn the dials on their box and crank the copier. Throw the paper ball in the bin.
- **Health corner:** draw the curtain, sit on the cot and open the first aid cupboard by its knob.
- **Principal:** sit on any of the three chairs, or drag them. Open the top drawer. Take the red or the blue book out.
- **Corridor:** take a coat by its collar and hang it up again. Look through the lost property box. Sit on the bench. The switch by the doors turns the school’s lights.
- **Classroom.** Open the green door, reach the switch and spin the globe on the bookcase. Lift the saxophone out of its cradle and let go of it over the cradle to put it back. At your mouth it plays while you pull the trigger. With your own episodes it starts with its concert solo, then plays Lisa's.

## Checks

The room has 15 inspection views in [the spec](spec.json). Model sources and licences are in the [catalogue](../../models/models.json).

## Headset walkthrough

Cross the opening both ways and try the listed objects at arm’s length. Sit at both desks and stand up again. Check the wall joins from a low angle and compare both eyes. Repeat in rain.
