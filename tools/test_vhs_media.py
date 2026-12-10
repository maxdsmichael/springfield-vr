"""VHS Season 1-10 box-art tooling and non-scraped community setup guide tests."""
import tempfile
import unittest
from pathlib import Path

import media

ROOT = Path(__file__).resolve().parent.parent


class VHSMediaTests(unittest.TestCase):
    def test_vhs_template_guide_lists_sources_and_cli(self):
        guide = ROOT / 'media-template' / 'vhs' / 'README.md'
        self.assertTrue(guide.is_file(), 'missing media-template/vhs/README.md')
        text = guide.read_text(encoding='utf-8')
        self.assertIn('media.py vhs', text)
        self.assertIn('--pc', text)
        for domain in ('theposterdb.com', 'mediux.pro', 'vhscollector.com', 'themoviedb.org'):
            self.assertIn(domain, text)

    def test_vhs_season_pattern_matches_seasons_1_to_10(self):
        cases = {
            'S01': 1,
            's04_cover': 4,
            'Simpsons Season 9': 9,
            'Season_10_VHS': 10,
            'S10': 10,
        }
        for stem, expected in cases.items():
            m = media.VHS_SEASON.search(stem)
            self.assertIsNotNone(m, f'should match {stem}')
            self.assertEqual(int(m.group(1)), expected)
        for reject in ('S00', 'S11', 'Season 12'):
            self.assertIsNone(media.VHS_SEASON.search(reject), f'should not match {reject}')

    def test_format_vhs_cover_outputs_512x288_png(self):
        from PIL import Image
        with tempfile.TemporaryDirectory() as tmp:
            src = Path(tmp) / 'Season 6.jpg'
            Image.new('RGB', (400, 600), (240, 190, 30)).save(src)
            dst = Path(tmp) / 'out' / 'S06.png'
            media.format_vhs_cover(src, dst)
            self.assertTrue(dst.is_file())
            with Image.open(dst) as out_im:
                self.assertEqual(out_im.size, (512, 288))


if __name__ == '__main__':
    unittest.main()
