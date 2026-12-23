"""Small PCM measurement fixtures. No playback or writes to the game library."""
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
from unittest.mock import patch
import wave

import numpy as np

import sound_check as check


RATE = 8000


def cycle(seconds=1., amplitude=.3):
    # An exact integer number of cycles gives a known continuous join.
    t = np.arange(round(RATE * seconds))
    return amplitude * np.sin(2*np.pi * 125 * t / RATE)


class SoundCheck(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.folder = self.root / 'godot' / 'sounds'
        self.folder.mkdir(parents=True)

    def write(self, name, data):
        p = self.folder / (name + '.wav')
        with wave.open(str(p), 'wb') as f:
            f.setparams((1 if data.ndim == 1 else data.shape[1], 2, RATE, 0, 'NONE', 'NONE'))
            f.writeframes(np.clip(np.rint(32768 * data), -32768, 32767).astype('<i2').tobytes())
        return check.read_wav(p)

    def script(self, text):
        (self.root / 'godot' / 'room.gd').write_text(text, encoding='utf8')

    def issues(self):
        return {(i['file'], i['issue']) for i in check.scan(self.root)['findings']}

    def test_loop_and_jump(self):
        self.script('Sounds.looping("good")\nSounds.looping("step")')
        self.write('good', cycle())
        # Opposite polarity on the two channels must not hide a click.
        bad = cycle()[:-16]
        self.write('step', np.column_stack([bad, -bad]))
        self.assertEqual(self.issues(), {('step.wav', 'seam')})

    def test_levels_and_actual_loop_boundaries(self):
        data = np.r_[cycle(.5, .03), cycle(1.5), cycle(.5, .8)]
        x, rate = self.write('level', data)
        full = check.loop_metrics(x, rate)
        self.assertEqual(len(full['levels_db']), 5)
        alarms = {key for _, key, _ in check.inspect_loop('motor', full)}
        self.assertTrue({'dip', 'swell'} <= alarms)
        actual = check.loop_metrics(x, rate, RATE//2, 2*RATE)
        self.assertFalse(list(check.inspect_loop('motor', actual)))
        self.assertRaises(ValueError, check.loop_metrics, x, rate, 32, len(x)+1)

    def test_late_start_and_clipped_samples(self):
        self.script('Sounds.play("hit", pos)\nSounds.play("loud", pos)')
        self.write('hit', np.r_[np.zeros(800), cycle(.12), np.zeros(40)])
        self.write('loud', cycle(.1, 1.5))
        self.assertIn(('hit.wav', 'late'), self.issues())
        self.assertIn(('loud.wav', 'rail'), self.issues())
        result = check.scan(self.root)['measured']
        self.assertAlmostEqual(result['hit']['delay_ms'], 100.)
        self.assertTrue(result['loud']['flat'])

    def test_cut_tail_and_constant_offset(self):
        self.script('Sounds.play("cut", pos)\nSounds.play("biased", pos)')
        self.write('cut', cycle(.12)[:-16])
        self.write('biased', cycle() + .03)
        self.assertIn(('cut.wav', 'tail'), self.issues())
        self.assertIn(('biased.wav', 'offset'), self.issues())
        self.assertTrue(check.scan(self.root)['measured']['biased']['persistent'])

    def test_alternate_take_is_too_loud(self):
        self.script('Sounds.play("tap", pos)')
        self.write('tap', cycle(.1, .1))
        self.write('tap_take2', cycle(.1, .095))
        self.write('tap_take3', cycle(.1, .5))
        flags = check.scan(self.root)['findings']
        self.assertTrue(any(r['issue'] == 'takes' and 'tap_take3' in r['note'] for r in flags))

    def test_held_sound_needs_two_strong_matching_regions(self):
        wave_data, rate = self.write('held', cycle(.31))
        self.assertGreater(check.held_region(wave_data, rate)['correlation'], .99)
        short = np.r_[np.zeros(1000), cycle(.08), np.zeros(1000)]
        wave_data, rate = self.write('brief', short)
        self.assertLess(check.held_region(wave_data, rate)['correlation'], .97)

    def test_code_paths_and_unavailable_take(self):
        self.script('''# Sounds.play("idle", pos)
Sounds.play("missing", pos)
Sounds.play.bind("tap", pos)
Sounds.play("key", pos)
Sounds.looping("wind" if wet else "snow")
load("res://sounds/lamp.wav")
Sounds.play(variable, pos)
''')
        for name in ('idle', 'tap', 'tap_1', 'tap_3', 'wind', 'snow', 'lamp', 'key_1', 'key_2'):
            self.write(name, np.r_[cycle(.1), np.zeros(40)])
        result = check.scan(self.root)
        self.assertEqual(set(result['loops']), {'wind.wav', 'snow.wav'})
        self.assertTrue({'tap_1', 'key_1', 'key_2', 'lamp'} <= result['uses'].keys())
        self.assertNotIn('tap_3', result['uses'])
        issues = {(r['file'], r['issue']) for r in result['findings']}
        self.assertTrue({('tap.wav', 'shadowed'), ('tap_2', 'missing'), ('missing', 'missing'),
                         ('idle.wav', 'no reference')} <= issues)
        self.assertIn('unresolved', {v for _, v in issues})

    def test_material_and_weather_names_stay_at_their_own_calls(self):
        scripts = {
            'lib/matter.gd': '"glass": {"sound": "glass", "breaks": 4.5, "impact": "tap"}',
            'lib/interact/carried.gd': 'Sounds.play(kind.impact, at)\n'
            'Sounds.play(kind.get("break_cue", "break_" + kind.sound), at)',
            'lib/weather_sounds.gd': 'const BEDS := ["wind"]\n'
            'const SURFACES := ["rain_side", "drip"]\n'
            'Sounds.looping(cue)\nSounds.looping("rain_glass" if cue == "rain_side" else cue)'}
        used, loops, missing, *_ = check.references(
            scripts, {}, {'tap', 'break_glass_1', 'wind', 'rain_glass', 'drip'})
        self.assertFalse(missing)
        self.assertEqual(used['tap'], {'godot/lib/interact/carried.gd:1'})
        self.assertEqual(used['break_glass_1'], {'godot/lib/interact/carried.gd:2'})
        self.assertEqual(loops['wind'], {'godot/lib/weather_sounds.gd:3'})
        self.assertEqual(loops['drip'], {'godot/lib/weather_sounds.gd:4'})

    def test_loop_via_finished_signal_and_phone(self):
        scripts = {
            'behaviours/alarm_clock.gd': '_beeps.stream = Sounds.stream("buzz")\n'
            '_beeps.finished.connect(func(): if ringing: _beeps.play())',
            'behaviours/phone.gd': 'const KEYS := ["star", "0"]\n'
            'beep.stream = load("res://sounds/key_%s.wav" % key)\n'
            'tone = load("res://sounds/dial_tone.wav")\ntone.loop_mode = AudioStreamWAV.LOOP_FORWARD'}
        used, loops, missing, *_ = check.references(scripts, {}, {'key_0', 'buzz', 'dial_tone'})
        self.assertEqual(set(loops), {'buzz', 'dial_tone'})
        self.assertEqual(set(missing), {'key_star'})
        self.assertIn('key_0', used)

    @unittest.skipUnless(shutil.which('ffmpeg'), 'encoding a temporary Ogg requires FFmpeg')
    def test_ogg_keeps_last_samples_of_short_loop(self):
        if b'libvorbis' not in subprocess.check_output(['ffmpeg', '-hide_banner', '-encoders']):
            self.skipTest('FFmpeg lacks the libvorbis encoder')
        # The last 128 frames of this short loop are part of the waveform.
        # Trimming them twice turns an ordinary sine into a jump.
        rate = 44100
        n = 11995
        pcm = .3 * np.sin(2*np.pi * 26 * np.arange(n) / n)
        path = self.folder / 'cloth.ogg'
        subprocess.run(['ffmpeg', '-v', 'error', '-f', 'f32le', '-ar', str(rate), '-ac', '1',
                        '-i', '-', '-c:a', 'libvorbis', '-q:a', '5', str(path)],
                       input=pcm.astype('<f4').tobytes(), check=True)
        skipped = {}
        (_, decoded, actual_rate), = check.recordings([path], skipped)
        self.assertEqual(skipped, {})
        self.assertEqual((len(decoded), actual_rate), (n, rate))
        self.assertGreater(np.corrcoef(decoded[-128:, 0], pcm[-128:])[0, 1], .98)

    def test_ogg_skip_does_not_hide_wav_findings(self):
        self.script('Sounds.play("late", pos)\nSounds.play("unknown", pos)')
        self.write('late', np.r_[np.zeros(1600), cycle(.04)])
        (self.folder / 'unknown.ogg').touch()
        with patch.object(check.shutil, 'which', return_value=None):
            result = check.scan(self.root)
        self.assertIn('FFmpeg', result['skipped']['unknown.ogg'])
        self.assertIn('late', {r['issue'] for r in result['findings']})
