"""The living-room piano's notes, cut from the Salamander Grand Piano by tools/salamander_notes.py: every key
has a note within a semitone, every note is there and credited, and the notes are at the right pitch."""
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
                 and f.stem not in {sn.name_of(r) for r in sn.recorded()} and f.stem != 'piano_lid_shut']
        self.assertEqual(stray, [], 'a piano note that tools/salamander_notes.py no longer makes')

    def test_notes_are_in_tune(self):
        """The pitch of a few notes, from their spectrum. A real piano is tuned a little sharp at the top and
        flat at the bottom (stretched, as the ear likes it), so C7 may be a quarter of a semitone sharp."""
        if sn.np is None or not shutil.which('ffmpeg'):
            self.skipTest('needs numpy and ffmpeg')
        np = sn.np
        for root, within in ((45, 15), (57, 15), (60, 15), (69, 15), (72, 15), (84, 15), (96, 35)):   # A2 to C7: lower notes' fundamentals are too weak to measure
            raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', str(SOUNDS / f'{sn.name_of(root)}.ogg'), '-f', 'f32le', '-'],
                                 capture_output=True, check=True).stdout
            x = np.frombuffer(raw, dtype=np.float32)[int(0.1 * sn.RATE):int(1.1 * sn.RATE)]   # past the hammer's thump
            spectrum = np.abs(np.fft.rfft(x * np.hanning(len(x)), 16 * len(x)))
            hz = np.fft.rfftfreq(16 * len(x), 1 / sn.RATE)
            want = 440 * 2 ** ((root - 69) / 12)
            near = (hz > want * 0.94) & (hz < want * 1.06)   # the strongest peak within a semitone
            got = hz[near][np.argmax(spectrum[near])]
            cents = 1200 * math.log2(got / want)
            self.assertLess(abs(cents), within, f'{sn.name_of(root)}: {got:.1f} Hz, {cents:+.0f} cents from {want:.1f} Hz')
            # and that peak is the note itself, not a lone overtone: it stands well above the spectrum's floor
            self.assertGreater(spectrum[near].max(), 20 * np.median(spectrum[(hz > 20) & (hz < 4000)]))


if __name__ == '__main__':
    unittest.main()
