# Contributing

Thanks for helping build the house. Most changes are one of these:

- **A new room**, or more props in an existing one: a spec and a design sheet. No code needed.
- **A new behaviour**: something a prop does, like the TV or the record player. One GDScript file.
- **An easter egg**: pitched first, then built like any other behaviour.
- **A fix** to the pipeline or the app.

Rooms and easter eggs start as an issue ([room](../../issues/new?template=room.yml), [easter egg](../../issues/new?template=easter-egg.yml)), so ideas get a yes before anyone spends a weekend building them. [ROADMAP.md](ROADMAP.md) shows which rooms are open.

Using Claude, Codex or another coding agent is welcome. Point it at [AGENTS.md](AGENTS.md) first, and review what it made the same way you'd review your own work.

## Ground rules

1. **No game files, episodes, or music or screenshots of the show or game in the repo.** Other music may come in under CC0 or CC BY, in `godot/music/<album>/` with a `CREDITS.md` that names each track, its creator, source and licence. Not in commits, not in PR descriptions. The house is built from each person's own copy. The comparison shots the build makes are plain clay with no game textures, so they're fine to commit. Link to reference pictures in your room sheet instead of adding them.
2. **Models need a licence that allows sharing and changing them** (CC BY 4.0 or CC0), listed in `models/models.json` with creator and URL. `tools/validate.py` rejects anything else.
3. **Free forever.** No paid builds, no early access, no donation-locked features. That is what keeps a fan project alive.
4. **Specs are the source of truth.** Change `rooms/<room>/spec.json` and rebuild. Never hand-edit anything in `out/` or `godot/generated/`.
5. **One room per PR.** When a shared doorway moves, include the matching opening in the neighbouring room in the same PR. Name both rooms and check the passage from both sides.
6. **Never share a built app.** The `.apk` or PC build holds the game's models and textures from your own copy. Don't attach one to an issue, a PR or a release, here or anywhere else. Everyone builds their own.

7. **Keep the interaction consistent.** Read [the hand rules](docs/interactions.md). Use the shared Grabber, contacts, surfaces, sound paths and haptics. Cover either hand, a second hand, release, reset and movement across a doorway. A prop needs support at rest, clearance throughout its motion and collision that matches the visible shape.
8. **Keep the frame budget.** No per-frame house searches, busy idle props, avoidable uploads or new synchronous loads during play. Use existing room visibility and warm-up. Check the worst view and the first touch. A quiet room at rest cannot establish walking performance.
9. **Keep checks independent.** No hosted workflows. Leave thresholds, expected results and licence checks intact. Explain an intentional visual change next to its clay comparison. Never include personal paths, raw headset logs, signing material, private media or recordings of the show in a report.

## Local checks

Run from the project root. For tests, install Pillow and NumPy. Use `python tools/setup.py --check` to see which local tools are available.

```sh
python tools/validate.py
python -m unittest discover tools
python tools/roadmap.py --check
git diff --check
```

For a practice room without game files, run `python tools/get_addons.py`, then `python tools/setup.py`, skip the game prompt and run `python tools/build.py gym`. This is a developer exercise. The house comes from [your PS3 copy](docs/game-files.md).

For the furnished house, rebuild the affected rooms as you work. Before submitting a shared change, run the full build and the real-time interaction suite.

```sh
python tools/build.py
python tools/test_godot.py
python tools/check_sweeps.py --sweep attached,travel,outline
```

Review the sweep findings against the actual meshes and behaviour. For example, a door and rack can appear to cross when tested independently. Exercise the interlock in both directions. A warning disappearing because a handle can no longer move far enough is a regression. Report any skipped room, missing tool or unresolved finding. Stage the intended files by name and run `python tools/validate.py` again. It checks the Git index, including files added by force. Inspect the whole diff and commit history too. A filename check cannot tell who owns a picture.

For runtime changes, include [Quest release measurements](docs/quest-testing.md) before and after, or mark headset testing outstanding so a maintainer can run it before merging. Include numbers in the commit message. A reviewer should be able to reproduce the change, its sound and its cost without your personal files.

Everyone here follows the [code of conduct](CODE_OF_CONDUCT.md). To report a security problem, see [SECURITY.md](SECURITY.md).

## Contributing a recording

Use an original recording released under CC0 or CC BY, or a single recording under either licence with a stable source page. Listen for speech, music and unwanted background sounds. Supply the edited cue, creator, source URL, licence, attribution and edit notes in [the credits](godot/sounds/CREDITS.md). Update the [action index](godot/sounds/README.md) and [listening audit](docs/sound-audit.md). A fresh checkout must play the cue offline without a library download, account or audio pack.

Try a light tap, a hard hit, repeated hits, a quiet hand resting in contact and an object striking the same surface. Listen at the contact point, across the room and through a closed door. For loops, check the seam and the stop. Only electronic signals such as dial tones qualify for synthesis. The [sound rules](docs/decisions.md#media-and-rights) apply to generated code too.

## Adding a room

For a first contribution, pick a draft sheet in the house section of [the roadmap](ROADMAP.md). Search open room issues and name the room in your proposal. A sheet with measurements, references and the neighbouring doorways can be reviewed without Blender, a headset or game files. To try the build tools first, follow the [practice room instructions](#local-checks).

1. **Write a sheet.** Copy [docs/room-sheet-template.md](docs/room-sheet-template.md) to `rooms/<room>/sheet.md`. It lists the room's size, openings, layout, props and anything interactive, with links to references. Open a draft PR with just the sheet if you'd like feedback before building.
2. **Write the spec.** `rooms/<room>/spec.json`, in the format in [docs/room-spec.md](docs/room-spec.md). `rooms/tv-room/spec.json` is a complete example. Use real-world sizes: 2.44 m ceilings, 2.03 m doors, 0.45 m seats.
3. **Find the props in the game house.** Each game prop is picked by boxes in the game's own coordinates. Open `out/game.blend` in Blender to find them (see "Finding a prop" in docs/room-spec.md).
4. **Add the room to `house.json`** and give it an `offset` that puts it in its place in the house.
5. **Build:** `python tools/build.py <room>`. It checks the spec, builds, and checks sizes. Fix whatever it reports.
6. **Look at it**, both in the shots in `out/rooms/<room>/shots/` and in the headset if you can.
7. **Approve the shots:** `python tools/check.py <room> --approve` copies them into `rooms/<room>/shots/`. Commit them with the spec.
8. **Open the PR** using the template.

## Changing an existing room

To move things with the mouse and not by typing numbers, see [docs/placing-by-hand.md](docs/placing-by-hand.md): build, move things in Blender, and `python tools/pull.py <room>` writes the new places into the spec.

Build it, then check it. If the shots change, the check fails and tells you which ones. If the change was intended, approve the new shots and say so in the PR, so reviewers can compare the old and new pictures in the diff.

## Adding a behaviour

A behaviour is a script in `godot/behaviours/<name>.gd` that brings one prop to life. A prop gets it with `"behaviour": "<name>"` in its spec. See "Behaviours" in [docs/architecture.md](docs/architecture.md). Grabbing, doors and carrying are shared parts, so a behaviour doesn't write its own: see [docs/interactions.md](docs/interactions.md). Shared hand helpers are in `godot/lib/hands.gd`. Reuse Godot XR Tools before writing your own movement, grabbing or menus.

## Easter eggs

1. **Pitch it** with the [easter egg issue form](../../issues/new?template=easter-egg.yml): where it is, how you find it, and what it needs.
2. **If it fits**, it goes into the room's sheet, under "Easter eggs". The sheet is the list, so anyone can see when a room is getting crowded.
3. **Then build it** like any behaviour, and link the issue in the PR.

What fits:

- **You find it by doing something ordinary**: answering the phone, opening a drawer, looking under the couch. Not by hunting for a glowing object.
- **It's something the family has in the show, even if only once, kept where they would really keep it.** Everyday things are out in the open. The rest is put away: Homer's revolver is in a drawer, not on the coffee table.
- **A few per room.** The house should feel lived in, not covered in references.
- **It's made of things the repo can hold**: modelled, drawn or recorded by you, or CC BY / CC0. Nothing taken from the show or the game. Don't record impressions of the cast's voices either; those voices belong to the actors.

An egg that needs a moment from the show itself, like a line of dialogue, uses a **clip cue** instead of the clip. `python tools/media.py cue S01E03 8:51.2 17` makes one from your own copy of the episode: its code, how many seconds to play, and an audio fingerprint of the first few seconds, which finds the start in anyone's copy. Cues go in the room's `clips.json` (see "Show clips" in [docs/room-spec.md](docs/room-spec.md)). The repo holds the cue, never the clip.

## Code style

- Write for the next reader, who may be a person or an agent. Names say what things are. Comments say why, and what isn't obvious from the code.
- Python: standard library first; Pillow is the only extra. Blender scripts use only `bpy`, `bmesh` and `mathutils`.
- GDScript: typed where Godot can infer it, tabs for indentation, one class per file.
- Nothing about one person's computer goes in the repo: no paths, server addresses, or names. Those belong in `local.json`, which git ignores.
- Every PR must pass `python tools/validate.py` and `python -m unittest discover tools` locally before opening (plus `python tools/test_godot.py --room <room>` for any room or behaviour you changed). The project does not use GitHub Actions or cloud CI.

## Decisions

Project-wide choices (the look, the controls, how rooms are made) are logged in [docs/decisions.md](docs/decisions.md). To change one, open an issue first. A change that quietly undoes a logged decision will be asked to go back.
