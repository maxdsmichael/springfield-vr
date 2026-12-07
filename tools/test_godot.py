"""Runs the app's own tests (godot/tests/*.tscn) in Godot, without a headset.

    python -m unittest discover tools      runs these with the other tests
    python tools/test_godot.py             just these

Skipped when Godot or its add-ons aren't set up (tools/setup.py, tools/get_addons.py), as on CI.
"""
import subprocess
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from config import GODOT, load_local  # noqa: E402

READY = bool(load_local().get('godot')) and (GODOT / 'addons' / 'godot-xr-tools').is_dir()


def run_godot(*args: str, timeout: int = 600) -> subprocess.CompletedProcess:
    return subprocess.run([load_local()['godot'], '--headless', '--xr-mode', 'off', '--path', str(GODOT), *args],
                          stdin=subprocess.DEVNULL, capture_output=True, text=True, encoding='utf-8', errors='replace', timeout=timeout)


@unittest.skipUnless(READY, 'Godot or its add-ons are not set up')
class GodotTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        run_godot('--import')   # so Godot knows about scripts added since it last ran

    @unittest.skipUnless((GODOT / 'generated' / 'house.json').exists(), 'no built house (tools/build.py)')
    def test_house(self):
        """The real house, driven by fake hands: the record player, the fridge, loose things, a TV knob."""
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
