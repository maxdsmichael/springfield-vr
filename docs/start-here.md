# Start here

A one-page map of the code after the big overhaul. Read it first, then [AGENTS.md](../AGENTS.md). The long docs have the details.

## What there is now

There is one code base with two looks.

- **The Quest house.** Light models, for a headset without a PC. It is judged only on the headset, in a release build.
- **The PC build.** The same house plus the whole town, with redrawn props, materials, weather, water, fire and seasons. It runs on a desktop or in PC VR.

`Settings.pc_detail` in `godot/settings.gd` is the switch. It is true only on a computer that was started with `--pc-detail`. Each look saves its own settings file. Heavy PC-only files are loaded with `load()` behind this switch, never with `preload()`, so that the Quest does not read them.

| To do this | Run |
|---|---|
| Set the paths on a new computer | `python tools/setup.py` |
| Build the rooms | `python tools/build.py` |
| Walk through the PC build | `python tools/play_town.py --desktop` (or `--vr`) |
| Check the files without starting | `python tools/play_town.py --check` |

Git does not hold `out/`, `godot/generated/`, `godot/addons/` or `local.json`. They are made by the setup and the build, or copied from a computer that has them. Never edit `out/` or `godot/generated/` by hand. Never commit them: they hold parts of the owner's own game files.

## Where things are

| You want to change | Look at | The big rule |
|---|---|---|
| A room | `rooms/<room>/spec.json` | The spec is the truth. Then build the room. |
| How the house starts | `godot/house.gd` | New shaders and materials join the warm-up there. |
| How the town starts | `godot/town/main.gd` | Each part of the town has its own folder in `godot/town/`. |
| You, the player | `godot/player.gd` | Built on Godot XR Tools. |
| Grabbing | `godot/lib/interact/` | Only the Grabber reads the squeeze. See [interactions.md](interactions.md). |
| What a thing does | `godot/behaviours/` | It sleeps when nothing happens. |
| How a prop looks on the PC | `godot/lib/pc_shapes/` | The size stays, so that the hand still fits. See [pc-props.md](pc-props.md). |
| Wood, paint, cloth, metal | `tools/stuff.py` | See [materials.md](materials.md). |
| Sounds | `godot/lib/sounds.gd`, `godot/sounds/` | Real recordings only, with a credit. |
| Settings and the panel | `godot/settings.gd`, `godot/menu.gd` | An option is one entry in `OPTIONS`. |

More depth: [architecture.md](architecture.md) for the house, [town-pc.md](town-pc.md) for the town, [decisions.md](decisions.md) for choices that stay.

## How we work

1. Each task gets its own branch and its own worktree. Two writers never change the same file at the same time.
2. Look for something that exists before you write something new. Take the smallest change that works.
3. Write a check that fails first. Then make it pass.
4. Look at pictures of the result yourself. Then let somebody look who did not build it.
5. Say plainly what you did not run and what is not good yet.
6. One feature for each commit. Push and merge only when the owner says yes.
7. The smallest things get the most care: a hand that closes round a handle, a wheel that stands on the ground, a sound that fits its action.

The checks:

```
python tools/validate.py
python -m unittest discover tools
python tools/test_godot.py --room bathroom
python tools/test_godot.py --pc-detail
```

The second line covers the street plan of the town too. A test of the town itself is a script in `godot/tests/town/`: [town-pc.md](town-pc.md) shows how to start one with `--run-shot-script`.

A window of the PC build needs `--rendering-method forward_plus --rendering-driver vulkan` on Windows. Without it trees and nights look black.

## Not in this branch yet

This work is still in motion. It is on local branches and will join later.

| Work | Shared files it changes |
|---|---|
| Family cars that you drive by hand | `player.gd`, `settings.gd`, `house.gd`, `town/main.gd`, `lib/interact/` |
| The new skateboard, new car bodies, new sound levels | the same files, and `lib/grip_fit.gd` |
| Moments from the owner's own episodes | `player.gd`, `lib/hands.gd`, `lib/finger_wrap.gd`, `lib/grip_fit.gd`, `town/main.gd` |

So put new work into new files. Keep a change to one of these shared files down to one small hook. Then the branches join without a fight.

## If you build a character

This is what exists today. It is a map, not a design.

- **The body.** `player.gd` is an `XROrigin3D` with the XR Tools body, two controllers and two hands. You see no body, arms or face when you look down.
- **The hands.** XR Tools' low-poly hands, with one finger hidden by `godot/lib/four_fingers.gd`. The skin is a shader material for each hand: `hand_skins`, with the parameter `skin_color`. The colour comes from the constant `HAND_COLOR`.
- **The mirrors.** `_build_reflected_avatars()` in `godot/behaviours/mirror.gd` already builds a simple figure of you: a round head with ears and dark hair, a neck, a white shirt and your live hands. You see it only in a mirror. Its skin also comes from `HAND_COLOR`. This is the natural first place for a character.
- **Clothes.** Winter mittens can be put on (`godot/behaviours/mittens.gd`, `godot/lib/winter_mitten.gd`). The mirror swaps the reflected hand for them.
- **Hand size matters.** `lib/grip_fit.gd` and `lib/finger_wrap.gd` fit the fingers to every handle and prop by the real hand mesh. Change the colour freely. Changing the shape or size of the hand means that every grip must be checked again.
- **Saving.** Settings are saved as a choice from a list of values (`godot/settings.gd`). There is no saved character yet.
- **Speed.** Load and build everything at the start. Add new shaders to `_prewarm_shaders()` in `house.gd`. A mirror redraws the figure, so each extra mesh and outline is paid for again there.
- **Tests that notice.** `godot/tests/rooms/bath-mirror.gd`, `bathroom.gd`, `parents-bathroom.gd`, `perf-mirror.gd` and `door-hands.gd`.

There is no body, no walking animation, no face, no voice and no figure of another person.

Ask the owner before you copy a character of the show. Rule 1 in AGENTS.md forbids models and images taken from the show or the game. Shapes that you draw yourself are fine.
