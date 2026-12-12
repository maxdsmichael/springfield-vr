"""Runs the app's own tests (godot/tests/*.tscn) in Godot, without a headset.

    python -m unittest discover tools          fast local suite: offline checks + test_interact.tscn (< 15 s)
    python tools/test_godot.py                 test_interact + full built house in parallel (--jobs 4)
    python tools/test_godot.py --room kitchen  test_interact + one or more comma-separated room slices (~20 s)

Set SPRINGFIELD_FULL_TESTS=1 to include the full house physics walkthrough inside `unittest discover`.
On a partial build (only some rooms in godot/generated/house.json), unbuilt rooms are skipped cleanly.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor, as_completed
import json
import os
import subprocess
import sys
import time
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from config import GODOT, godot, load_local  # noqa: E402

READY = bool(load_local().get('godot') or os.environ.get('GODOT')) and (GODOT / 'addons' / 'godot-xr-tools').is_dir()

# Multi-room slices in godot/tests/test_house.gd and tests/rooms/*.gd, mapped to the built rooms they need.
SLICE_NEEDS = {
    'core': {'tv-room', 'kitchen'},
    'view': {'tv-room', 'kitchen', 'dining-room', 'front-hall', 'front-porch', 'garage', 'half-bath', 'upstairs-hall'},
    'stairs': {'front-hall', 'upstairs-hall', 'stairwell'},
    'audio': {'tv-room', 'kitchen'},
    'door-hands': {'garage', 'kitchen-hallway', 'barts-room', 'upstairs-hall'},
    'menu': {'tv-room', 'kitchen'},
    'walk-cost': {'living-room', 'front-hall', 'tv-room'},
    'house-time': {'kitchen', 'living-room', 'parents-bedroom'},
    'weather': {'front-hall', 'front-porch', 'back-yard', 'kitchen', 'rumpus-room', 'basement', 'barts-room'},
    'leaves': {'front-porch', 'back-yard'},
    'umbrella': {'front-hall'},
    'rain-runoff': {'front-porch', 'back-yard', 'garage', 'living-room', 'front-hall'},
    'scorch': {'living-room'},
    'lighter-fluid': {'living-room', 'back-yard'},
    'perf-mirror': {'half-bath'},
    'outlines': set(),
    'signs': set(),
    'perf-house': {'kitchen'},
    'perf-carwash': {'garage'},
    'perf-media': {'tv-room', 'living-room'},
    'perf-interact': {'kitchen', 'bathroom', 'parents-bathroom', 'front-hall'},
    'back-yard': {'back-yard', 'tv-room', 'kitchen', 'lisas-room', 'barts-room', 'half-bath', 'rumpus-room'},
}


def run_godot(*args: str, timeout: int = 900) -> subprocess.CompletedProcess:
    return subprocess.run(
        [godot(), '--headless', '--xr-mode', 'off', '--path', str(GODOT), *args],
        stdin=subprocess.DEVNULL,
        capture_output=True,
        text=True,
        encoding='utf-8',
        errors='replace',
        timeout=timeout,
    )


def built_rooms() -> set[str]:
    manifest = GODOT / 'generated' / 'house.json'
    if not manifest.is_file():
        return set()
    return set(json.loads(manifest.read_text(encoding='utf-8')).get('rooms', []))


def runnable_slices(built: set[str], requested: str = '') -> tuple[list[str], list[str]]:
    """Returns (to_run, skipped) test_house slice names given the currently built rooms."""
    room_files = sorted(p.stem for p in (GODOT / 'tests' / 'rooms').glob('*.gd'))
    all_slices = ['core', 'view', *room_files, 'stairs']
    candidates = [s.strip() for s in requested.split(',') if s.strip()] if requested else all_slices
    to_run, skipped = [], []
    for name in candidates:
        needs = SLICE_NEEDS.get(name, {name})
        if needs <= built:
            to_run.append(name)
        else:
            skipped.append(f'{name} (needs {sorted(needs - built)})')
    return to_run, skipped


def shard_slices(slices: list[str], jobs: int) -> list[list[str]]:
    if jobs <= 1 or len(slices) <= 1:
        return [slices]
    # Balance heavier multi-room slices ('core', 'view') into their own shards first.
    heavy = [s for s in slices if s in ('core', 'view')]
    rest = [s for s in slices if s not in ('core', 'view')]
    buckets: list[list[str]] = [[] for _ in range(min(jobs, len(slices)))]
    for idx, s in enumerate(heavy + rest):
        buckets[idx % len(buckets)].append(s)
    return [b for b in buckets if b]


def run_house_slices(slices: list[str], jobs: int = 1) -> tuple[bool, str]:
    shards = shard_slices(slices, jobs)
    media = str(GODOT / 'tests' / 'media')
    logs: list[str] = []
    ok = True

    def _worker(batch: list[str]) -> tuple[list[str], subprocess.CompletedProcess, float]:
        t0 = time.time()
        res = run_godot(
            '--quit-after', '300000',
            'res://tests/test_house.tscn',
            '--', '--media', media, '--room', ','.join(batch),
            timeout=1800,
        )
        return batch, res, time.time() - t0

    with ThreadPoolExecutor(max_workers=len(shards)) as pool:
        futures = [pool.submit(_worker, b) for b in shards]
        for fut in as_completed(futures):
            batch, res, elapsed = fut.result()
            label = ','.join(batch)
            combined = res.stdout + res.stderr
            passed = ('HOUSE TEST ok' in res.stdout) and ('SCRIPT ERROR' not in combined) and res.returncode == 0
            logs.append(f'[{label}] {"ok" if passed else "FAILED"} ({elapsed:.1f}s)')
            if not passed:
                ok = False
                logs.append(res.stdout[-3000:] + res.stderr[-3000:])
    return ok, '\n'.join(logs)


@unittest.skipUnless(READY, 'Godot or its add-ons are not set up')
class GodotTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        result = run_godot('--import')
        if result.returncode or 'SCRIPT ERROR:' in result.stdout + result.stderr:
            raise RuntimeError((result.stdout + result.stderr)[-6000:])

    def test_interact(self):
        result = run_godot('--quit-after', '20000', 'res://tests/test_interact.tscn')
        self.assertIn('INTERACT ok', result.stdout, result.stdout[-3000:] + result.stderr[-3000:])
        self.assertNotIn('SCRIPT ERROR', result.stdout + result.stderr)

    def test_house(self):
        """Full house physics walkthrough; opt-in during `unittest discover` so fast checks stay < 15 s."""
        if os.environ.get('SPRINGFIELD_FULL_TESTS') != '1':
            self.skipTest('fast mode; run `python tools/test_godot.py` (or `--room <room>`) for house physics')
        built = built_rooms()
        slices, _skipped = runnable_slices(built)
        if not slices:
            self.skipTest('no testable rooms have been built in godot/generated/house.json yet')
        jobs = max(1, min(4, os.cpu_count() or 1))
        ok, summary = run_house_slices(slices, jobs=jobs)
        self.assertTrue(ok, summary)


def cli_main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--room', default='', help='comma-separated room/slice names (e.g. kitchen,tv-room,core)')
    parser.add_argument('--jobs', type=int, default=max(1, min(4, os.cpu_count() or 1)),
                        help='parallel headless Godot workers for house slices (default: up to 4)')
    parser.add_argument('--interact-only', action='store_true', help='run only test_interact.tscn')
    args = parser.parse_args(argv)

    if not READY:
        print('SKIP: Godot or godot/addons/godot-xr-tools is not set up (run python tools/setup.py --check)')
        return 0

    imp = run_godot('--import')
    if imp.returncode or 'SCRIPT ERROR:' in imp.stdout + imp.stderr:
        print((imp.stdout + imp.stderr)[-6000:], file=sys.stderr)
        return 1

    t0 = time.time()
    inter = run_godot('--quit-after', '20000', 'res://tests/test_interact.tscn')
    if 'INTERACT ok' not in inter.stdout or 'SCRIPT ERROR' in inter.stdout + inter.stderr:
        print(inter.stdout[-3000:] + inter.stderr[-3000:], file=sys.stderr)
        return 1
    print(f'[interact] ok ({time.time() - t0:.1f}s)')
    if args.interact_only:
        return 0

    built = built_rooms()
    if not built:
        print('SKIP house: no rooms built in godot/generated/house.json yet (run python tools/build.py)')
        return 0

    slices, skipped = runnable_slices(built, args.room)
    if skipped:
        print('Skipping unbuilt slices:', ', '.join(skipped))
    if not slices:
        print(f'ERROR: none of requested slices {args.room!r} can run with built rooms {sorted(built)}', file=sys.stderr)
        return 1

    ok, summary = run_house_slices(slices, jobs=1 if args.room and ',' not in args.room else args.jobs)
    print(summary)
    return 0 if ok else 1


if __name__ == '__main__':
    sys.exit(cli_main())
