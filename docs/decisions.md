# Decisions

Choices the project has made, one line each, newest at the bottom of each section. A decision changes only through a new line that names the one it replaces, after an issue discussing it. Room-specific choices live in that room's sheet.

## How rooms are made

- D1. **Specs are the source of truth.** Each room is one spec file. Scripts rebuild it; nobody hand-edits generated output.
- D2. **New shell, game props.** Walls, floors, openings and trim are built fresh at real human sizes. Furniture and objects come from the game, each resized on its own.
- D3. **A sheet before a room.** A room is designed in a one-page sheet (size, openings, layout, props, interactions, references) before it's built.
- D4. **Regression checks on every build:** real-world size ranges per room, and fixed-camera shots compared with the approved set. Shots are clay renders with no game textures, so they can be committed. (A floor's own picture, drawn by one of our scripts, does show: the rumpus room's carpet, 2026-12-10.)
- D5. **Every prop is its own named object with a tag** (fixed, opens, grabbable) from the start, even before it does anything.
- D6. **Layout canon:** Josh Weinstein's staff floor plan for which rooms go where. Sizes come from real-world references, since that plan isn't to scale.
- D7. **First complete house:** every room on that plan on both floors, including the rumpus room (the TV den, the version the show draws most, with the punching bag kept in a corner; 2026-12-10, replacing "the classic pink version") and the kitchen hallway, plus the garage, the basement (stairs at the end of the kitchen hallway) and a downstairs half bath.
- D8. **Order:** the house, then the back and front yards, then the rest of Springfield.
- D9. **Ideas before PRs.** Rooms and easter eggs start as an issue and get a yes first. Accepted easter eggs are listed in their room's sheet, a few per room, each found by doing something ordinary.
- D10. **People can place things by hand, and the spec is still the truth.** Things moved in Blender are read back into the spec by `tools/pull.py` ([placing-by-hand.md](placing-by-hand.md)). The `.blend` is never the source: it holds game files, and nobody can review it. D1 stands.
- D11. **Solid things can't pass through each other, and the build says so.** Every loose thing is tried against everything else in its room, where it lies and where its drawer carries it. A build with one thing through another fails and names both. Nobody fixes these by eye. Drawer bays are real hollows in their cupboard for the same reason.
- D12. **No GitHub Actions or cloud CI.** All checks, builds and tests run locally (`tools/validate.py`, `unittest`, `tools/test_godot.py`, `tools/build.py`). Why: avoid hosted runner quotas, billing limits and paid CI tiers. (2026-12-08)

## Look

- L1. **The classic show, seasons 3 to 8:** flat colours and even ink lines, written down in [style.md](style.md).
- L2. **Lighting: cartoon palettes first.** Unlit flat colours, with a palette per time of day (day, twilight, night) blended between. Local glows still read as light on the walls: the TV flicker at night, the fridge light in a dark kitchen. Compare palettes against real lights before this is final.

## Running it

- R1. **Two targets from one project:** standalone Quest 3 (no network needed, at least 72 frames a second) and PC VR.
- R2. **Controls are Godot XR Tools**, the standard community kit: stick walking, snap or smooth turning, collision hands, a laser-pointer settings panel.
- R3. **Your real floor is the floor.** The app never lifts or lowers you to follow furniture. "Find my floor" and a height knob correct a headset whose floor level is off.
- R4. **Leaning:** furniture blocks your body only while you walk with the stick, so you can lean over things. Walls always block.
- R5. **Things in the hand aren't glued to it.** Physics pushes a held thing toward your hand, so it stops at furniture and walls, and the hand you see stays on it. Dropped or thrown things keep their speed and spin. It stops there even when your real hand goes on through the wall: it never jumps through to your hand, and with your hand 80 cm off, it is let go on your side. Only when the house moves you (sitting, standing, a ladder, back to the start) does what you hold come along through walls. (2026-12-11, interactions.md, "Things are physical".)
- R6. **Hands take hold of what they grab.** On a knob, a lid or a record, the hand you see locks onto the part where it was and moves with it until you let go. To hold what is drawn, not the air beside it, it first goes up to 20 cm to its place on a fixed part and turns up to about a quarter. (2026-12-24, interactions.md, "Fixed things are held by what is drawn of them".)
- R7. **Stairs are the one place the app moves you up and down.** Push the stick at a flight and your view glides up a smooth slope over the steps, at walking speed, with no jolt at each step and no teleport. Everywhere else R3 holds: furniture never lifts you. (2026-12-06. This narrows R3; it does not replace it.)
- R8. **Sitting on a couch is the other place the app lowers you.** Squeeze a hand on a seat cushion and the view fades to black, then back with you sitting there: eyes 1.15 m over the floor, facing the room's TV. It is the same whether you really sit or stand, because you can't walk into a couch to sit down. It is measured as you sit, and again if you then sit down or get up for real and your head stays at its new height for 1.5 s (a fade). The stick or a step away in your real room stands you up again, with a fade, in front of the couch. Why: a showcase ends on the couch with the TV on, and walking into the couch box was impossible. (2026-12-07. This narrows R3 as R7 does; it does not replace it.)
- R9. **Fixed handholds let tracked hands move the body.** This adds an exception to R7 while you grip a climbing board. Pull down to rise, let go to fall. The body stays solid, movement speed is capped, and letting go adds no throw. At the top, letting go with your head above the floor ahead lifts you onto it in a short eased move (a mantle), because in VR your legs can't step you up. (2026-12-12.)
- R10. **Keep nearby detail and budget for the worst view.** On Quest 3 keep the 1.2 eye scale (2016 × 2112), quality filtering and sharpening. Use fixed low foveation, 2× MSAA on Quest, distance ranges on small props and outlines, and the window tiers. With four samples the headset sometimes reduced the submitted image during crossings. Keep real rooms up close and visible live screens at a distance. PC VR keeps its runtime eye size. An earlier tour missed expensive views when the unattended headset was tilted. With full pose correction, a release build in night rain reached only 57.4 FPS facing the house from the treehouse with the menu open. With the changes that view reached 72 FPS. The whole route still had occasional late frames. Test both the normal tour and the [night walk](quest-testing.md) before spending that time on more detail. (2026-12-12, revises the original unlimited distance choice to protect R1.)

## Interactions

How this works is in [interactions.md](interactions.md).

- I1. **One Grabber decides what each hand holds.** Behaviours never read the squeeze themselves. How grabbing feels is tuned in that one place.
- I2. **Shared parts, switched on by the spec.** A hinge, a carried thing, a knob and a slide are each written once. A part gets one from its tag; a behaviour adds only what is special about its prop.
- I3. **Things are physical: anything can push anything.** Doors hang on real hinges, so a thrown thing can swing one. Anything struck gets a `hit`.
- I4. **XR Tools' pickable is not used for holding.** It freezes a thing while it is held, which breaks R5. R2 still stands for walking, turning, hands and the menu.
- I6. **Hands pass through loose things and take them; they don't shove them.** Small things stay easy to pick up. Doors do feel hands.
- I7. **Hands don't bump into doors; a door turns out of a hand's way.** The hand you see and a door, a lid or a cupboard door never touch as physics bodies. A latched one is a wall to hands; an open one turns itself just far enough to keep an open hand out, no faster than the hand. Why: as two bodies, a hand that jumped into a light door (letting go, catching up with your real hand) flung it open and slammed it back into the hand. (2026-12-07. This narrows I3 and I6; it does not replace them. Pictures on their nails are still bumped the old way.)
- I8. **An empty hand can knock building blocks over.** This narrows I6 for toy blocks marked `swattable`. Slow reaches still pass through so a hand can pick up a single block. (2026-12-12)
- I5. **The names holdables send (`taken`, `released`, `hit` and each kind's own) are a promise.** Renaming or removing one is a decision, with a new line here.

## Town

- T1. **Town houses share one set of building rules.** Roof slopes, eaves, porches, front doors, trim and drives read the same numbers, in `godot/town/exteriors/grammar.gd`. A house stays itself through its width, the way its roof runs, its colours, its fence and its tree. A garage stands beside or behind the house, never across the front. Why: with numbers of their own, the neighbours' fronts looked like shops beside 742. (2026-12-21)
- T2. **A landmark gets a corner of its own.** The church stands well clear of the school, so it does not fill the classroom windows. Check what a new landmark blocks from inside the buildings near it, not only from the street. (2026-12-21)
- T3. **Trees and fences end a view.** Look down a street or across a garden and something stands there: a group of trees, a gate or a landmark. That makes the town feel larger than an open lawn does. Planting never hides a sign, a front door or a crossing, and keeps 1.3 m clear on each side of a front walk. (2026-12-21)
- T4. **The town has one night.** Yards from the standalone house take the town's light and do not darken a second time. (2026-12-21)
- T5. **The town has hills, and the filmed places are level.** Streets climb at most nine in a hundred. The intro's streets and landmarks stay at the old height, so its cameras and cars need no changes. A building stands on a level pad. A big drop between two pads gets a stone wall with a coping, not a steep bank. (2026-12-21)
- T6. **Rain leaves by the street gutters.** Water does not cross a lawn or a walk in a channel of its own. It runs along the kerb, downhill, to a grate. (2026-12-21)
- T7. **The driver's view stays upright.** The car pitches and rolls with the road, and the cabin moves around you. A tilted horizon makes people ill. (2026-12-21)
- T8. **The land round the town follows the street names.** The river runs along the Eastern Bypass and Riverfront Drive and fills the reservoir beside Reservoir Drive. The hills are north of Summit Drive. Nobody can walk there, so it is drawn cheaply and is not solid. (2026-12-22)
- T9. **Shade has a colour.** The town takes its fill light from the sky, by hour: blue from above, the horizon's colour from the side, a little off the ground from below. No shade is grey or black, and a night is blue and readable. Rooms keep the light they had. Change the light in `godot/town/sky/daylight.gd`, never a paint, to make an hour brighter. (2026-12-22)
- T10. **Lightning is drawn, and gentle.** The clouds stay, lit along their edges, with an inked bolt. The sky never goes white. One pulse to a strike, seconds apart: never more than three flashes in a second. (2026-12-22)
- T11. **Mist and frost come from the air, never from a script.** The air outdoors, in each room, in each building and in each car has a temperature and holds water. What shows on glass is what that air leaves there. No scene, alert or report sets it. To change it, change something real: the weather, the heating, the power, a door or a dial. Heat and damp run twenty times faster than the wall clock, by one factor for everything. See [climate.md](climate.md). (2026-12-24)
- T12. **Snow and ice are what the weather leaves, never a number that eases.** What falls is decided by the air: powder, snow, wet snow, sleet or rain. Snow lies as deep as it has fallen, on the ground and on each part of a family car. It melts with the heat that reaches it, and water that is still there in a frost becomes ice. Mass is counted: snow leaves by melting, by the brush, by the wipers or by the wind, and nothing deletes it. A scene that is picked whole still begins with the snow of the days before, so it looks as it was drawn. A forecast that changes in its own time keeps what lies, and the new air builds on it or thaws it. On a car, snow lies where the slope of the body lets it, and it ends in a rounded shoulder and never in a wall. See [climate.md](climate.md). (2026-12-24)

## Media and rights

- M1. **Your own files only.** The house is built from your own copy of the game; the TV and record player play your own media from the headset's storage. The repo holds none of it.
- M2. **TV:** episodes copied onto the headset (Ogg Theora), a random one when switched on, knobs for season and episode.
- M3. **Free forever.** No paid builds, early access or donation-locked features.
- M4. **Sound effects are real recordings.** Each one is a recording of the real thing under CC0 or CC BY, credited in `godot/sounds/CREDITS.md`. Only tones that are electronic in origin (beeps, buzzers, dial tones, an alarm's buzz, TV static) may be synthesized. No code makes a sound at runtime. Why: made knocks, drops and splashes sounded fake in the headset. (2026-12-11)
