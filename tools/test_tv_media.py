"""The TV's default public-domain channels are credited, small, and accompanied by a user setup guide."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TV_SCRIPT = (ROOT / 'godot' / 'behaviours' / 'tv.gd').read_text(encoding='utf-8')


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


if __name__ == '__main__':
    unittest.main()
