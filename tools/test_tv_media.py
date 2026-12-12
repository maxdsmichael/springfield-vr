"""The TV's default public-domain channels are credited, small, and accompanied by a user setup guide."""
import json
import random
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / 'tools'))
import media  # noqa: E402
TV_SCRIPT = (ROOT / 'godot' / 'behaviours' / 'tv.gd').read_text(encoding='utf-8')


class EpisodeCache(unittest.TestCase):
    def test_picture_size_and_source_age(self):
        with tempfile.TemporaryDirectory() as tmp:
            source = Path(tmp) / 'source.mp4'
            source.touch()
            dest = Path(tmp) / 'test.ogv'
            self.assertFalse(media.episode_cache_fresh(dest, source))
            for size, expected in [((320, 240), False), ((480, 360), True)]:
                picture = b''.join(n.to_bytes(3, 'big') for n in size)
                dest.write_bytes(b'OggS\x80theora' + bytes(7) + picture + bytes(22))
                self.assertEqual(media.episode_cache_fresh(dest, source), expected)
            media.os.utime(dest, (1, 1))
            self.assertFalse(media.episode_cache_fresh(dest, source))

    def test_failed_replacement_preserves_previous_video(self):
        with tempfile.TemporaryDirectory() as tmp, mock.patch.object(media, 'OUT', Path(tmp)):
            dest = Path(tmp) / 'episodes' / 'S01E01.ogv'
            dest.parent.mkdir()
            dest.write_bytes(b'previous video')
            source = Path(tmp) / 'source.mp4'
            source.touch()
            partial = dest.with_suffix('.part.ogv')
            partial.touch()
            with mock.patch.object(subprocess, 'run', side_effect=subprocess.CalledProcessError(1, 'ffmpeg')):
                with self.assertRaises(subprocess.CalledProcessError):
                    media.convert(('S01E01', source))
            self.assertEqual(dest.read_bytes(), b'previous video')
            self.assertFalse(partial.exists())


class DefaultTVChannels(unittest.TestCase):
    def test_every_default_channel_is_credited_and_compact(self):
        match = re.search(r'DEFAULT_EPISODES := "res://([^"]+)"', TV_SCRIPT)
        self.assertIsNotNone(match, 'tv.gd must define DEFAULT_EPISODES')
        folder = ROOT / 'godot' / match.group(1)
        clips = sorted(f for f in folder.iterdir() if f.suffix.lower() == '.ogv')
        self.assertGreaterEqual(len(clips), 4, f'expected setup card + 3 PD clips in {folder}')
        credits = (folder / 'CREDITS.md').read_text(encoding='utf-8')
        uncredited = [c.name for c in clips if f'`{c.name}`' not in credits]
        self.assertEqual(uncredited, [], f'credit every default .ogv in {folder}/CREDITS.md')
        total_mb = sum(c.stat().st_size for c in clips) / (1024 * 1024)
        self.assertLess(total_mb, 8.0, f'keep built-in default TV clips compact (< 8 MB total, got {total_mb:.2f} MB)')

    def test_episodes_template_guide_exists(self):
        guide = ROOT / 'media-template' / 'episodes' / 'README.md'
        self.assertTrue(guide.is_file(), 'missing media-template/episodes/README.md')
        text = guide.read_text(encoding='utf-8')
        self.assertIn('media.py episodes', text)
        self.assertIn('--pc', text)


class Openings(unittest.TestCase):
    """tools/openings.json: where the TV finds each episode's opening (media.py starts)."""

    def test_templates_are_fingerprints_with_sane_marks(self):
        for o in json.loads(media.OPENINGS.read_text(encoding='utf-8'))['openings']:
            # Chromaprint gives a value every 0.124 s, less its last 2.7 s or so: 27 for the 6 s credits shot.
            self.assertIn(len(media.unpack(o['credits_fingerprint'])), range(20, 40), o['name'])
            self.assertTrue(5 < o['show'] - o['credits'] < 10, f'{o["name"]}: the credits shot lasts about 6.5 s')
            if 'couch' in o:
                frames = len(media.unpack(o['opening_fingerprint']))
                self.assertTrue(o['couch'] - 4 < frames * media.STEP < o['couch'], f'{o["name"]}: the opening runs to the couch')
                self.assertTrue(o['couch'] < o['credits'] < o['show'], o['name'])

    def test_an_opening_is_found_among_other_sound(self):
        rnd = random.Random(7)
        template = [rnd.getrandbits(32) for _ in range(300)]
        heard = [v ^ (1 << rnd.randrange(32)) for v in template]   # the same sound, a little different
        values = [rnd.getrandbits(32) for _ in range(101)] + heard + [rnd.getrandbits(32) for _ in range(200)]
        lag, seconds = media.align(template, values)
        self.assertEqual(lag, 101)
        self.assertGreater(seconds, 0.9 * len(template) * media.STEP)
        self.assertLess(media.align(template, [rnd.getrandbits(32) for _ in range(600)])[1],
                        media.OPENING_SHARE * len(template) * media.STEP, 'unrelated sound is no opening')

    def test_a_one_off_opening_is_skipped_by_its_credits_near_the_start(self):
        rnd = random.Random(8)

        def noise(n):
            return [rnd.getrandbits(32) for _ in range(n)]
        credits = noise(27)
        known = {'name': 'full', 'couch': 66.0, 'credits': 72.0, 'show': 78.5, '_opening': noise(500), '_credits': credits}
        with mock.patch.object(media, 'fingerprint', return_value=noise(150) + credits + noise(2300)):
            found = media.episode_starts(Path('one-off.mkv'), [known])
        self.assertEqual(found['opening'], 'one-off')
        self.assertEqual(found['couch'], 0.0, 'with no couch gag known, the couch setting plays it all')
        self.assertAlmostEqual(found['show'], 150 * media.STEP + 6.5, places=1)
        # Credits a minute or more in may follow a cold open: without its opening, that episode starts at 0.
        with mock.patch.object(media, 'fingerprint', return_value=noise(1000) + credits + noise(1400)):
            self.assertIsNone(media.episode_starts(Path('cold-open.mkv'), [known]))


@unittest.skipUnless(shutil.which('ffmpeg'), 'needs ffmpeg')
class GlowTrack(unittest.TestCase):
    """media.glow_track: the picture's average colour, GLOW_RATE times a second, for the TV's light on the room."""

    def test_a_cut_from_black_to_white_shows_in_the_track(self):
        with tempfile.TemporaryDirectory() as tmp:
            video = Path(tmp) / 'S01E01.ogv'
            subprocess.run(['ffmpeg', '-v', 'error', '-f', 'lavfi', '-i', 'color=black:s=64x48:r=24:d=0.5',
                            '-f', 'lavfi', '-i', 'color=white:s=64x48:r=24:d=0.5',
                            '-filter_complex', 'concat=n=2:v=1:a=0', '-c:v', 'libtheora', str(video)], check=True)
            track = media.glow_track(video, video.with_suffix('.glow')).read_bytes()
        self.assertEqual(len(track), 3 * media.GLOW_RATE, 'one RGB triple per sample, one second')
        samples = [track[i:i + 3] for i in range(0, len(track), 3)]
        half = media.GLOW_RATE // 2
        self.assertTrue(all(max(s) < 30 for s in samples[:half - 1]), samples)
        self.assertTrue(all(min(s) > 220 for s in samples[half + 1:]), samples)
        tv_rate = re.search(r'const GLOW_RATE := (\d+)', TV_SCRIPT)
        self.assertEqual(int(tv_rate.group(1)) if tv_rate else None, media.GLOW_RATE, 'tv.gd reads tracks at the same rate')


if __name__ == '__main__':
    unittest.main()
