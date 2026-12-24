"""Offline piano installer checks. No episode, model, network or GPU needed."""
from array import array
import json
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

import media
import piano_duet as duet


class TestPianoDuet(unittest.TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.folder = Path(tmp.name)
        self.clip = self.folder / '1.ogg'
        self.clip.write_bytes(b'placeholder for the matched clip')
        self.cue = json.loads((media.ROOMS / 'living-room/clips.json').read_text(encoding='utf-8'))['piano'][0]

    def test_wrong_ending_does_not_install(self):
        heard = media.unpack(self.cue['fingerprint']) + [0]*340
        with patch.object(media, 'fingerprint', return_value=heard), patch.object(duet, 'cut') as cut:
            self.assertIsNone(duet.prepare(self.clip, self.clip, self.cue, {}, 'auto', media))
            cut.assert_not_called()

    def test_pal_clock(self):
        # Simulate a locally sped-up copy. Without the extra fraction of a second
        # no complete eight-second reference window fits after resampling.
        calls = []

        def probe(args, data=None):
            if data is None:
                seconds = float(args[args.index('-t')+1])
                return bytes(round(seconds*duet.RATE)*2)
            calls.append(len(data))
            return bytes(172)

        with patch.object(duet, 'ffmpeg', side_effect=probe):
            duet.align(self.clip, 5, 23.976/25, self.cue, media.unpack, media.find_start)
        self.assertEqual(set(calls), {16*duet.RATE})

    def test_two_seats_preserve_the_performance(self):
        # Use a short sample vector and a shorter test clock to cover every crossfade.
        with patch.object(duet, 'RATE', 1000), patch.object(duet, 'harmony', side_effect=ImportError):
            original = array('f', [.125, -.22] * 21500)
            left, right = duet.seats(original)
        for t, fraction in [(1, 1), (4, 0), (11, .5), (15, 0), (19, 1), (25, .5), (42, .5)]:
            self.assertEqual(left[t*1000], original[t*1000] * fraction)
        self.assertLess(max(abs(a-l-r) for a, l, r in zip(original, left, right)), 1e-6)

    def test_roll_requires_local_signal(self):
        levels, filtered = duet.key_bands([0.] * 800)
        self.assertFalse(any(filtered))
        self.assertFalse(list(duet.gestures(levels)))
        with self.assertRaises(ValueError):
            duet.roll([])
        self.assertTrue(duet.roll([(100, 700, 50)]).startswith(b'MThd'))

    def test_gpu_failure_cache_and_damage(self):
        weights = self.folder / 'test.pt'
        weights.write_bytes(b'not loaded')
        settings = dict(deformer_python='unused', deformer_model=str(weights))

        def separate(_input, _folder, model):
            if model:
                raise subprocess.CalledProcessError(1, 'GPU unavailable')
            return (b'case', b'left', b'right'), b'roll'

        with patch.dict(duet.MODELS, {duet.digest(weights): 'test'}), \
                patch.object(duet, 'decode', return_value=b''), \
                patch.object(duet, 'split', side_effect=separate) as split, \
                patch.object(duet, 'encode', side_effect=lambda p, x: p.write_bytes(x)):
            files = duet.build_take(self.clip, settings, 'auto')
            self.assertEqual(split.call_count, 2)
            self.assertEqual(files[-1].name, 'take.json')
            index = json.loads(files[-1].read_text())
            self.assertEqual(index['method'], 'filter')
            self.assertEqual(index['mix'], duet.digest(self.clip))
            for f in files[:-1]:
                self.assertEqual(index[f.name], duet.digest(f))
            duet.build_take(self.clip, {}, 'auto')
            self.assertEqual(split.call_count, 2)
            files[2].write_bytes(b'incomplete')
            duet.build_take(self.clip, {}, 'auto')
            self.assertEqual(split.call_count, 3)
            self.assertEqual(files[2].read_bytes(), b'left')
            self.clip.write_bytes(b'another transfer')
            duet.build_take(self.clip, {}, 'auto')
            self.assertEqual(split.call_count, 4)

    def test_piano_only_sync_sends_marker_last(self):
        with patch.object(media, 'OUT', self.folder), \
                patch.object(media, 'episode_files', return_value={}), \
                patch.object(media, 'run_adb') as adb, \
                patch.object(duet, 'prepare', side_effect=lambda p, *_: [p.parent/'bench'/n for n in
                             (duet.ROLL, *duet.PARTS, duet.INDEX)]):
            media.clips(['--piano-only'])
            paths = [c.args[-1] for c in adb.call_args_list if c.args[0] == 'push']
        self.assertTrue(paths[0].endswith('/living-room/piano/1.ogg'))
        self.assertTrue(paths[-1].endswith('/bench/take.json'))
        self.assertEqual(len(paths), 6)


    def test_download_must_match_before_replacing_cache(self):
        import get_deformer
        import io
        archive = self.folder / 'source.zip'
        archive.write_bytes(b'previous')
        with patch('urllib.request.urlopen', return_value=io.BytesIO(b'wrong revision')):
            with self.assertRaises(ValueError):
                get_deformer.fetch('https://example.invalid/', archive, get_deformer.ARCHIVE_SHA)
        self.assertEqual(archive.read_bytes(), b'previous')

    def test_unsupported_card_does_not_download(self):
        import get_deformer
        with patch('shutil.which', return_value='nvidia-smi'), \
                patch('subprocess.check_output', return_value='7.5, 4096\n'), \
                patch.object(get_deformer, 'fetch') as fetch:
            with self.assertRaises(ValueError):
                get_deformer.install({})
            fetch.assert_not_called()

    def test_upstream_only_after_consent_and_in_separate_environment(self):
        import get_deformer
        settings = {}
        with patch.dict(get_deformer.os.environ, LOCALAPPDATA=str(self.folder)), \
                patch('shutil.which', return_value='nvidia-smi'), \
                patch('shutil.disk_usage') as usage, \
                patch('subprocess.check_output', return_value='12.0, 16303\n'), \
                patch.object(get_deformer, 'fetch') as fetch, \
                patch('venv.create', side_effect=lambda p, **kw: p.mkdir()), \
                patch('subprocess.run') as install, \
                patch.object(get_deformer, 'configure') as link:
            usage.return_value.free = 25 * 1024**3
            get_deformer.install(settings)
            self.assertEqual(fetch.call_count, 2)
            self.assertEqual(install.call_count, 2)
            link.assert_called_once()
            for call in install.call_args_list:
                self.assertTrue(call.args[0][0].is_relative_to(self.folder))
                self.assertIn('--isolated', call.args[0])
