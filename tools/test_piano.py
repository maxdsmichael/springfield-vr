"""The living-room piano's notes, cut from the Salamander Grand Piano by tools/salamander_notes.py: every key
has a note within a semitone, every note is there and credited, and every note is at its key's pitch."""
import math
import re
import shutil
import subprocess
import unittest
from pathlib import Path

import salamander_notes as sn

ROOT = Path(__file__).resolve().parent.parent
SOUNDS = ROOT / 'godot' / 'sounds'


class PianoNotes(unittest.TestCase):
    def test_every_key_has_a_note_near_it(self):
        for key in range(21, 109):   # A0 to C8, the piano's 88 keys
            root = sn.nearest(key)
            self.assertIn(root, sn.recorded())
            self.assertLessEqual(abs(key - root), 1, f'key {key} would be pitched {key - root} semitones')
            self.assertTrue((SOUNDS / f'{sn.name_of(root)}.ogg').exists(), f'run tools/salamander_notes.py: {sn.name_of(root)}')
        self.assertEqual(sn.name_of(60), 'piano_c4')
        self.assertEqual(sn.name_of(63), 'piano_ds4')

    def test_the_game_maps_keys_as_the_script_does(self):
        code = (ROOT / 'godot' / 'behaviours' / 'piano.gd').read_text(encoding='utf-8')
        for name, value in (('LOWEST_NOTE', sn.LOWEST), ('HIGHEST_NOTE', sn.HIGHEST), ('NOTE_STEP', sn.STEP)):
            found = re.search(rf'const {name} := (\d+)', code)
            self.assertIsNotNone(found, f'piano.gd has no {name}')
            self.assertEqual(int(found[1]), value, name)
        self.assertIn('"c", "cs", "d", "ds", "e", "f", "fs", "g", "gs", "a", "as", "b"', code)

    def test_notes_are_credited_and_the_licence_is_there(self):
        credits = (SOUNDS / 'CREDITS.md').read_text(encoding='utf-8')
        listed = (SOUNDS / 'README.md').read_text(encoding='utf-8')
        for root in sn.recorded():
            self.assertIn(f'`{sn.name_of(root)}`', listed)
        self.assertIn('Salamander Grand Piano', credits)
        self.assertIn('https://creativecommons.org/licenses/by/3.0/', credits)
        self.assertTrue((SOUNDS / 'salamander-license.txt').exists())
        stray = [f.name for f in SOUNDS.glob('piano_*.*') if f.suffix in ('.ogg', '.wav')
                 and f.stem not in {sn.name_of(r) for r in sn.recorded()} and f.stem not in ('piano_lid_shut', 'piano_lid_shut_soft')]
        self.assertEqual(stray, [], 'a piano note that tools/salamander_notes.py no longer makes')

    @staticmethod
    def decoded(root):
        raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', str(SOUNDS / f'{sn.name_of(root)}.ogg'), '-f', 'f32le', '-'],
                             capture_output=True, check=True).stdout
        return sn.np.frombuffer(raw, dtype=sn.np.float32).astype(sn.np.float64)

    def test_every_note_is_in_tune(self):
        """All 30 saved notes, A0 to C8, measured as tools/salamander_notes.py tuned them (cents_off: the
        strongest partial). Some recordings were well out (C8 99 cents sharp, A0 24 flat), so this catches
        the tuning being lost."""
        if sn.np is None or not shutil.which('ffmpeg'):
            self.skipTest('needs numpy and ffmpeg')
        for root in sn.recorded():
            cents = sn.cents_off(self.decoded(root), root)
            self.assertLess(abs(cents), 5, f'{sn.name_of(root)} is {cents:+.0f} cents off')

    def test_fundamentals_are_in_tune(self):
        """A second, plainer look at the notes whose fundamental is strong enough to measure (A2 up to C8,
        the top ones included): the strongest peak within a semitone of the key, over the first 0.3 s."""
        if sn.np is None or not shutil.which('ffmpeg'):
            self.skipTest('needs numpy and ffmpeg')
        np = sn.np
        for root in (45, 57, 60, 69, 72, 84, 93, 96, 99, 102, 105, 108):
            x = self.decoded(root)[int(0.01 * sn.RATE):int(0.3 * sn.RATE)]
            spectrum = np.abs(np.fft.rfft(x * np.hanning(len(x)), 64 * len(x)))
            hz = np.fft.rfftfreq(64 * len(x), 1 / sn.RATE)
            want = 440 * 2 ** ((root - 69) / 12)
            near = (hz > want * 0.94) & (hz < want * 1.06)
            got = hz[near][np.argmax(spectrum[near])]
            cents = 1200 * math.log2(got / want)
            self.assertLess(abs(cents), 10, f'{sn.name_of(root)}: {got:.1f} Hz, {cents:+.0f} cents from {want:.1f} Hz')
            # and that peak is the note itself, not a lone overtone: it stands well above the spectrum's floor
            self.assertGreater(spectrum[near].max(), 20 * np.median(spectrum[(hz > 20) & (hz < 4000)]))


if __name__ == '__main__':
    unittest.main()
