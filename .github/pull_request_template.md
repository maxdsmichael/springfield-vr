## What this changes

<!-- One or two sentences. For a room: which room, and what's new in it. -->

## Checklist

- [ ] `python tools/validate.py` passes with the intended files staged
- [ ] `python -m unittest discover tools` passes
- [ ] Built with `python tools/build.py` (if you have the game files), and the size checks pass
- [ ] Ran `python tools/test_godot.py` for the built house and listed skipped or failed checks below
- [ ] Checked support at rest, full travel, contact from either hand, release, tidy and nearby doorways
- [ ] Reviewed `python tools/check_sweeps.py --sweep attached,travel,outline` for changed geometry
- [ ] If the shots changed on purpose, the new ones are approved and committed, and I say why below
- [ ] No game files, episodes, or music or screenshots of the show or game anywhere in this PR (other music: CC0 or CC BY, credited in its album folder)
- [ ] Any new model is in `models/models.json` with its creator, page and a CC BY 4.0 or CC0 licence, and in CREDITS.md
- [ ] New sounds have a source URL, creator, CC0 or CC BY terms, edit notes, action index and listening audit
- [ ] No builds, keys, hosted workflows, generated rooms, personal media or raw logs in any commit
- [ ] No personal paths, addresses or names in code or docs
- [ ] Doesn't undo anything in docs/decisions.md (or links the issue where that was agreed)

## Shots that changed, and why

<!-- e.g. "2-tv-to-couch: the lamp moved 30 cm south so it no longer clips the couch". Delete if none. -->

## What you tried and what still needs checking

<!-- Reproduction steps, contact, audio through walls, comfort, unresolved findings and skipped checks. -->

## Quest 3 release performance

<!-- Follow docs/quest-testing.md for runtime changes. Report pending if hardware is unavailable. -->

| Run | Hz and scale | Video and weather | Frames and seconds | FPS | Late frames | Worst ms and step |
|---|---|---|---|---|---|---|
| Before | | | | | | |
| After | | | | | | |
