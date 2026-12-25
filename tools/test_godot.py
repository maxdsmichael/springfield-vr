"""Runs the app's own tests (godot/tests/*.tscn) in Godot, without a headset.

    python -m unittest discover tools          local suite: offline checks + test_interact.tscn
    python tools/test_godot.py                 test_interact + full built house in parallel (--jobs 4)
    python tools/test_godot.py --room kitchen  test_interact + one or more comma-separated room slices
    python tools/test_godot.py --pc-detail     exercise the optional PC furnishings, water and weather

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
    'kitchen-hallway': {'kitchen', 'kitchen-hallway', 'basement'},
    'audio': {'tv-room', 'kitchen'},
    'contacts': {'kitchen', 'parents-bathroom'},
    'temperature-touch': {'kitchen'},
    'door-hands': {'garage', 'kitchen-hallway', 'barts-room', 'upstairs-hall'},
    'grips': {'tv-room', 'kitchen', 'front-hall', 'front-porch', 'garage', 'half-bath', 'upstairs-hall', 'parents-bedroom', 'dining-room'},
    'menu': {'tv-room', 'kitchen'},
    'walk-cost': {'living-room', 'front-hall', 'tv-room'},
    'house-time': {'kitchen', 'living-room', 'parents-bedroom'},
    'lamps': {'kitchen', 'dining-room', 'front-porch'},
    'media-power': {'tv-room', 'half-bath'},
    'power': {'kitchen', 'parents-bedroom', 'front-porch', 'front-hall', 'basement', 'garage', 'back-yard'},
    'freezing': {'kitchen', 'front-porch'},
    'ice': {'kitchen', 'front-porch', 'back-yard'},
    'bath-mirror': {'bathroom', 'parents-bathroom'},
    'bath-water': {'bathroom', 'parents-bathroom', 'kitchen'},
    'sink-stop': {'half-bath', 'bathroom', 'parents-bathroom'},
    'plumbing': {'half-bath', 'bathroom', 'parents-bathroom', 'kitchen'},
    'weather': {'front-hall', 'front-porch', 'back-yard', 'kitchen', 'rumpus-room', 'basement', 'barts-room'},
    'climate': {'front-hall', 'front-porch', 'back-yard', 'living-room', 'tv-room', 'kitchen', 'kitchen-hallway', 'garage',
                'basement', 'upstairs-hall', 'bathroom'},
    'hurricane': {'front-porch', 'back-yard', 'garage', 'kitchen', 'living-room', 'tv-room', 'front-hall'},
    'puddle-wakes': {'kitchen', 'basement'},
    'flood': {'front-porch', 'back-yard', 'garage', 'basement'},
    'yard-gusts': {'back-yard', 'kitchen'},
    'leaves': {'front-porch', 'back-yard'},
    'umbrella': {'front-hall'},
    'rain-runoff': {'front-porch', 'back-yard', 'garage', 'living-room', 'front-hall', 'kitchen'},
    'scorch': {'living-room'},
    'lighter-fluid': {'living-room', 'back-yard'},
    'perf-mirror': {'half-bath'},
    'outlines': set(),
    'perf-house': {'kitchen'},
    'perf-carwash': {'garage'},
    'car-washer': {'garage', 'front-porch', 'kitchen'},
    'toaster': {'kitchen'},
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
    data = json.loads(manifest.read_text(encoding='utf-8'))
    rooms = set(data.get('rooms', []))
    if 'moes' in data:
        rooms.add('moes')
    return rooms


def runnable_slices(built: set[str], requested: str = '') -> tuple[list[str], list[str]]:
    """Returns (to_run, skipped) test_house slice names given the currently built rooms."""
    room_files = sorted(p.stem for p in (GODOT / 'tests' / 'rooms').glob('*.gd'))
    all_slices = ['core', 'view', *room_files, 'stairs']
    if 'moes' in built:
        all_slices.append('moes')
    candidates = [s.strip() for s in requested.split(',') if s.strip()] if requested else all_slices
    to_run, skipped = [], []
    for name in candidates:
        needs = SLICE_NEEDS.get(name, {name})
        if needs <= built:
            to_run.append(name)
        else:
            skipped.append(f'{name} (needs {sorted(needs - built)})')
    return to_run, skipped


# The tests run on the game's clock, 72 pictures a second, as fast as this computer can: nobody waits for a door to
# swing. These wait for a recording to end, and a recording always takes its own time.
FAST = ('--fixed-fps', '72')
REAL_CLOCK = {'bathroom', 'core', 'flood', 'lisas-room', 'parents-bathroom', 'perf-media'}


def run_house_slices(slices: list[str], jobs: int = 1, pc_detail: bool = False,
                     real_clock: bool = False) -> tuple[bool, str]:
    # Each slice gets the entire house, including adjacent rooms. Starting it fresh
    # prevents hand state, sleeping bodies and sound cooldowns leaking between tests.
    # Start slow tours early so they can run alongside the shorter checks.
    long = {'door-hands', 'garage', 'kitchen', 'weather', 'core', 'scorch', 'stairs'}
    ordered = sorted(slices, key=lambda name: name not in long)
    media = str(GODOT / 'tests' / 'media')
    logs: list[str] = []
    ok = True

    def _worker(name: str) -> tuple[str, subprocess.CompletedProcess, float]:
        t0 = time.time()
        if name == 'moes':
            res = run_godot('--fixed-fps', '72', '--quit-after', '60000', '--', '--moes',
                            '--run-shot-script', 'res://tests/test_moes.gd',
                            *(['--pc-detail'] if pc_detail else []))
            return name, res, time.time() - t0
        res = run_godot(
            *(() if real_clock or name in REAL_CLOCK else FAST), '--quit-after', '300000',
            'res://tests/test_house.tscn',
            '--', '--media', media, '--room', name,
            *(['--pc-detail'] if pc_detail else []),
            timeout=1800,
        )
        return name, res, time.time() - t0

    with ThreadPoolExecutor(max_workers=max(1, jobs)) as pool:
        futures = [pool.submit(_worker, name) for name in ordered]
        for fut in as_completed(futures):
            label, res, elapsed = fut.result()
            combined = res.stdout + res.stderr
            if label == 'moes':
                passed = 'MOES tests complete, failures=0' in res.stdout and not res.returncode and 'ERROR:' not in combined
                logs.append(f'[moes] {"ok" if passed else "FAILED"} ({elapsed:.1f}s)')
                if not passed:
                    ok = False
                    logs.append(combined[-3000:])
                continue
            errors = [line for line in combined.splitlines() if 'ERROR:' in line or 'FAILED:' in line]
            if label not in ('core', 'view', 'stairs') and f'ROOM TEST {label} ok' not in res.stdout:
                errors.append(f'Missing success report for {label}')
            passed = ('HOUSE TEST ok' in res.stdout) and not errors and res.returncode == 0
            logs.append(f'[{label}] {"ok" if passed else "FAILED"} ({elapsed:.1f}s)')
            if not passed:
                ok = False
                # A verbose test can bury the actual failed check under several rooms of output.
                logs.extend(dict.fromkeys(errors))
                logs.append(f'Godot exited {res.returncode}\n' + res.stdout[-3000:] + res.stderr[-3000:])
    return ok, '\n'.join(logs)


@unittest.skipUnless(READY, 'Godot or its add-ons are not set up')
class GodotTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        result = run_godot('--import')
        if result.returncode or 'SCRIPT ERROR:' in result.stdout + result.stderr:
            raise RuntimeError((result.stdout + result.stderr)[-6000:])

    def test_interact(self):
        result = run_godot(*FAST, '--quit-after', '20000', 'res://tests/test_interact.tscn')
        self.assertIn('INTERACT ok', result.stdout, result.stdout[-3000:] + result.stderr[-3000:])
        self.assertNotIn('SCRIPT ERROR', result.stdout + result.stderr)

    def test_pool(self):
        result = run_godot('-s', 'res://tests/test_pool.gd')
        self.assertIn('POOL tests complete, failures=0', result.stdout, result.stderr[-3000:])
        self.assertEqual(result.returncode, 0)
        self.assertNotIn('SCRIPT ERROR', result.stdout + result.stderr)

    def test_show_voice(self):
        result = run_godot('--quit-after', '20000', 'res://tests/test_show_voice.tscn')
        self.assertIn('SHOW VOICE tests complete, failures=0', result.stdout, result.stdout[-3000:] + result.stderr[-3000:])
        self.assertNotIn('SCRIPT ERROR', result.stdout + result.stderr)

    def test_house(self):
        """Full house physics walkthrough; opt-in during `unittest discover` so routine checks need no furnished house."""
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
    parser.add_argument('--pc-detail', action='store_true', help='exercise the optional desktop PC profile')
    parser.add_argument('--real-clock', action='store_true', help='let every test take its real time, as a headset does')
    args = parser.parse_args(argv)

    if not READY:
        print('SKIP: Godot or godot/addons/godot-xr-tools is not set up (run python tools/setup.py --check)')
        return 0

    imp = run_godot('--import')
    if imp.returncode or 'SCRIPT ERROR:' in imp.stdout + imp.stderr:
        print((imp.stdout + imp.stderr)[-6000:], file=sys.stderr)
        return 1

    t0 = time.time()
    inter = run_godot(*(() if args.real_clock else FAST), '--quit-after', '20000', 'res://tests/test_interact.tscn',
                      *(['--', '--pc-detail'] if args.pc_detail else []))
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

    ok, summary = run_house_slices(slices, jobs=1 if args.room and ',' not in args.room else args.jobs,
                                   pc_detail=args.pc_detail, real_clock=args.real_clock)
    print(summary)
    return 0 if ok else 1


if __name__ == '__main__':
    sys.exit(cli_main())
