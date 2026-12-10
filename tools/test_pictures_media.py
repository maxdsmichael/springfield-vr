"""Unit tests for tools/episode_titles.py, tools/media.py picture extraction, and godot/pictures_catalog.json."""
import json
from pathlib import Path
import sys
from tempfile import TemporaryDirectory
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))
from config import ROOMS, ROOT  # noqa: E402
from episode_titles import SEASONS_1_TO_10, parse_episode_code  # noqa: E402
import media  # noqa: E402


class EpisodeTitleParserTests(unittest.TestCase):
    def test_standard_and_plex_patterns(self):
        self.assertEqual(parse_episode_code(Path("The.Simpsons.S03E02.1080p.mkv")), "S03E02")
        self.assertEqual(parse_episode_code(Path("simpsons_s4e12_monorail.mp4")), "S04E12")
        self.assertEqual(parse_episode_code(Path("Simpsons - 5x02 - Cape Feare.avi")), "S05E02")
        self.assertEqual(parse_episode_code(Path("08x23.mp4")), "S08E23")

    def test_season_folder_and_compact_numbering(self):
        self.assertEqual(parse_episode_code(Path("Season 4/17 - Last Exit.mkv")), "S04E17")
        self.assertEqual(parse_episode_code(Path("S02/Episode 03.mp4")), "S02E03")
        self.assertEqual(parse_episode_code(Path("302 - Washington.mp4")), "S03E02")
        self.assertEqual(parse_episode_code(Path("1023 - Tokyo.mkv")), "S10E23")
        # Must not misread video codecs or resolutions as compact season/episode numbers
        self.assertIsNone(parse_episode_code(Path("720 - test clip.mp4")))
        self.assertIsNone(parse_episode_code(Path("264 - sample.mkv")))

    def test_loose_episode_titles_seasons_1_to_10(self):
        self.assertEqual(sum(len(v) for v in SEASONS_1_TO_10.values()), 226)
        self.assertEqual(parse_episode_code(Path("Simpsons Roasting on an Open Fire.mp4")), "S01E01")
        self.assertEqual(parse_episode_code(Path("Treehouse of Horror.mkv")), "S02E03")
        self.assertEqual(parse_episode_code(Path("Treehouse of Horror V (720p).mkv")), "S06E06")
        self.assertEqual(parse_episode_code(Path("Marge vs. the Monorail.mp4")), "S04E12")
        self.assertEqual(parse_episode_code(Path("Who Shot Mr. Burns (Part Two).mp4")), "S07E01")
        self.assertEqual(parse_episode_code(Path("Homer's Enemy.mkv")), "S08E23")
        self.assertEqual(parse_episode_code(Path("Thirty Minutes Over Tokyo.mp4")), "S10E23")


class PicturesCatalogAndExtractorTests(unittest.TestCase):
    def test_catalog_entries_match_room_specs(self):
        catalog_path = ROOT / "godot" / "pictures_catalog.json"
        self.assertTrue(catalog_path.is_file())
        entries = json.loads(catalog_path.read_text(encoding="utf-8"))
        self.assertGreaterEqual(len(entries), 20)
        seen_slots = set()
        for entry in entries:
            slot = entry["slot"]
            self.assertNotIn(slot, seen_slots)
            seen_slots.add(slot)
            room_spec_path = ROOMS / entry["room"] / "spec.json"
            self.assertTrue(room_spec_path.is_file(), f"missing room {entry['room']}")
            spec = json.loads(room_spec_path.read_text(encoding="utf-8"))
            all_names = {p["name"] for p in spec.get("props", [])}
            for p in spec.get("props", []):
                for part in p.get("add", []) + p.get("split", []):
                    all_names.add(part["name"])
            self.assertIn(entry["node"], all_names, f"node {entry['node']} missing in {entry['room']}")

    def test_custom_folder_and_uv_quad_warp(self):
        try:
            from PIL import Image
        except ImportError:
            self.skipTest("Pillow not installed")

        with TemporaryDirectory() as tmp:
            tdir = Path(tmp)
            src = tdir / "custom_in"
            out = tdir / "cache_out"
            src.mkdir()
            # Create a custom JPG for tv_room_sailboat
            im = Image.new("RGB", (96, 64), (40, 120, 210))
            im.save(src / "tv_room_sailboat.jpg", format="JPEG")
            built = media.extract_pictures(src, out)
            self.assertEqual([p.name for p in built], ["tv_room_sailboat.png"])
            with Image.open(built[0]) as loaded:
                self.assertEqual(loaded.size, (96, 64))

            # Test 90-degree rotated UV quad warp (like picture_maggie stored sideways in PS3 archives)
            sideways = Image.new("RGBA", (128, 64), (0, 0, 0, 255))
            # Paint top-of-portrait at left edge (u ~ 0.0) in red, bottom-of-portrait at right edge (u ~ 1.0) in green
            for y in range(64):
                for x in range(32):
                    sideways.putpixel((x, y), (220, 20, 20, 255))
                for x in range(96, 128):
                    sideways.putpixel((x, y), (20, 220, 40, 255))
            corners = {"bl": [0.99, 0.01], "br": [0.99, 0.99], "tl": [0.01, 0.01], "tr": [0.01, 0.99]}
            upright = media._warp_game_picture(sideways, corners)
            # Top center of upright output should be red; bottom center should be green!
            top_px = upright.getpixel((upright.width // 2, 4))
            bot_px = upright.getpixel((upright.width // 2, upright.height - 5))
            self.assertGreater(top_px[0], 180)
            self.assertLess(top_px[1], 60)
            self.assertGreater(bot_px[1], 180)
            self.assertLess(bot_px[0], 60)


if __name__ == "__main__":
    unittest.main()
