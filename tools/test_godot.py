"""Runs the app's own tests (godot/tests/*.tscn) in Godot, without a headset.

    python -m unittest discover tools      runs these with the other tests
    python tools/test_godot.py             just these

The standalone interaction test needs only Godot and its add-ons. The house test also needs both furnished rooms.
"""
import json
import os
import subprocess
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from config import GODOT, godot, load_local  # noqa: E402

READY = bool(load_local().get('godot') or os.environ.get('GODOT')) and (GODOT / 'addons' / 'godot-xr-tools').is_dir()


def run_godot(*args: str, timeout: int = 600) -> subprocess.CompletedProcess:
    return subprocess.run([godot(), '--headless', '--xr-mode', 'off', '--path', str(GODOT), *args],
                          stdin=subprocess.DEVNULL, capture_output=True, text=True, encoding='utf-8', errors='replace', timeout=timeout)


@unittest.skipUnless(READY, 'Godot or its add-ons are not set up')
class GodotTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        result = run_godot('--import')
        if result.returncode or 'SCRIPT ERROR:' in result.stdout + result.stderr:
            raise RuntimeError((result.stdout + result.stderr)[-6000:])

    def test_house(self):
        """The real house, driven by fake hands: the record player, the fridge, loose things, a TV knob."""
        manifest = GODOT / 'generated' / 'house.json'
        if not manifest.is_file() or not {'tv-room', 'kitchen'} <= set(json.loads(manifest.read_text())['rooms']):
            self.skipTest('the furnished TV room and kitchen have not both been built')
        # The house test now runs for about ten minutes, every room's own test in turn. The frame limit only
        # ends a test that broke before it could quit; headless Godot draws about 145 frames a second.
        result = run_godot('--quit-after', '300000', 'res://tests/test_house.tscn', '--', '--media', str(GODOT / 'tests' / 'media'), timeout=2400)
        self.assertIn('HOUSE TEST ok', result.stdout, result.stdout[-3000:] + result.stderr[-3000:])
        self.assertNotIn('SCRIPT ERROR', result.stdout + result.stderr)

    def test_interact(self):
        result = run_godot('--quit-after', '20000', 'res://tests/test_interact.tscn')   # the limit ends a test that broke before it could quit
        self.assertIn('INTERACT ok', result.stdout, result.stdout[-3000:] + result.stderr[-3000:])
        self.assertNotIn('SCRIPT ERROR', result.stdout + result.stderr)


if __name__ == '__main__':
    unittest.main()
