"""Checks for the parts of the pipeline that run without Blender or game files. CI runs these:

    python -m unittest discover tools
"""
import json
import tempfile
import unittest
import zipfile
from pathlib import Path
from unittest.mock import patch

import game_files
import validate

HOUSE = b'...RW chunks...picture_bartboat...more...'
GAME_PATH = 'BLES00142/PS3_GAME/USRDIR/spr_hub/spr_hub/zone13.str'


class GameFiles(unittest.TestCase):
    def setUp(self):
        self.dir = Path(tempfile.mkdtemp())

    def make_zip(self, name='BLES00142.zip', member=GAME_PATH, data=HOUSE) -> Path:
        path = self.dir / name
        with zipfile.ZipFile(path, 'w') as z:
            z.writestr(member, data)
            z.writestr('BLES00142/PS3_GAME/PARAM.SFO', b'sfo')
        return path

    def make_folder(self, member=GAME_PATH) -> Path:
        f = self.dir / 'unzipped' / member
        f.parent.mkdir(parents=True)
        f.write_bytes(HOUSE)
        return f

    def test_zip(self):
        found = game_files.find(self.make_zip())
        self.assertEqual(found.kind, 'ps3')
        self.assertEqual(found.read(), HOUSE)

    def test_download_folder_with_zip_and_extras(self):
        self.make_zip()
        (self.dir / 'cover.jpg').write_bytes(b'jpg')
        self.assertEqual(game_files.find(self.dir).member, GAME_PATH)

    def test_unzipped_folder_at_any_level(self):
        f = self.make_folder()
        for level in (self.dir / 'unzipped', f.parents[3], f.parents[1], f):   # BLES00142's parent, PS3_GAME, spr_hub, the file
            self.assertEqual(game_files.find(level).read(), HOUSE, level)

    def test_gamehub_copy_is_the_fallback(self):
        self.make_folder('BLES00142/PS3_GAME/USRDIR/gamehub/gamehub/zone13.str')
        self.assertIn('gamehub', game_files.find(self.dir).where)

    def test_copy_out_of_zip(self):
        dest = game_files.find(self.make_zip()).copy_to(self.dir / 'out' / 'zone13.str')
        self.assertEqual(dest.read_bytes(), HOUSE)

    def test_wrong_file_with_right_name(self):
        with self.assertRaises(game_files.NotFound):
            game_files.find(self.make_zip(data=b'some other level'))

    def test_unfinished_download(self):
        broken = self.dir / 'half.zip'
        broken.write_bytes(self.make_zip().read_bytes()[:20])
        with self.assertRaisesRegex(game_files.NotFound, 'still downloading'):
            game_files.find(broken)

    def test_disc_image_is_explained(self):
        (self.dir / 'game.iso').write_bytes(b'iso')
        with self.assertRaisesRegex(game_files.NotFound, 'encrypted'):
            game_files.find(self.dir / 'game.iso')
        with self.assertRaisesRegex(game_files.NotFound, 'encrypted'):
            game_files.find(self.dir)

    def test_fbx_export(self):
        fbx = self.dir / 'Interior.fbx'
        fbx.write_bytes(b'fbx')
        self.assertEqual(game_files.find(fbx).kind, 'fbx')


class Roadmap(unittest.TestCase):
    def test_summaries_and_readme_match_the_tables(self):
        import roadmap
        self.assertEqual(roadmap.main(check=True), 0, 'run: python tools/roadmap.py')


class PublicShots(unittest.TestCase):
    def test_approved_pngs_have_only_image_chunks(self):
        import check
        for path in validate.ROOMS.glob('*/shots/*.png'):
            with self.subTest(shot=path.relative_to(validate.ROOMS)):
                data = path.read_bytes()
                self.assertTrue(check.public_png(data) == data, 'strip private PNG metadata before committing')


class Validate(unittest.TestCase):
    def test_example_room_is_valid(self):
        self.assertEqual(validate.check_room('tv-room', validate.load_models()), [])

    def test_mistakes_are_reported(self):
        spec = json.loads((validate.ROOMS / 'tv-room' / 'spec.json').read_text(encoding='utf-8'))
        spec['props'][0]['tag'] = 'wobbly'
        spec['props'][1]['colur'] = '#FFFFFF'
        spec['openings'][0]['wall'] = 'up'
        problems = validate.Problems()
        for prop in spec['props'][:2]:
            validate.check_prop(problems, prop['name'], prop, validate.load_models(), spec)
        self.assertTrue(any('tag must be' in p for p in problems))
        self.assertTrue(any('unknown key "colur"' in p for p in problems))

    def test_public_asset_paths_and_camera_names(self):
        self.assertTrue(validate.safe_name('1-front-door'))
        self.assertFalse(validate.safe_name('shots/front-door'))
        self.assertFalse(validate.safe_name('con'))
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / 'model.glb').touch()
            self.assertTrue(validate.local_asset(root, 'model.glb', {'.glb'}))
            self.assertFalse(validate.local_asset(root, str(root / 'model.glb'), {'.glb'}))
            self.assertFalse(validate.local_asset(root, 'model.glb', {'.png'}))


class PartialBuild(unittest.TestCase):
    def test_manifest_only_loads_rooms_built_in_this_checkout(self):
        import build
        house = json.loads((validate.ROOT / 'house.json').read_text())
        with tempfile.TemporaryDirectory() as directory, patch.object(build, 'GENERATED', Path(directory)):
            for room in ('gym', 'living-room', 'tv-room'):
                folder = build.GENERATED / room
                folder.mkdir()
                for asset in ('room.glb', 'ink.glb'):
                    (folder / asset).touch()
                build.write_house_manifest(house)
                manifest = json.loads((build.GENERATED / 'house.json').read_text())
                self.assertEqual(manifest['gym']['room'], 'gym')
                if room == 'gym':
                    self.assertEqual(manifest['rooms'], ['gym'])
                    self.assertEqual(manifest['spawn'], manifest['gym']['spawn'])
                elif room == 'living-room':
                    self.assertEqual(manifest['rooms'], ['living-room'])
                else:
                    self.assertEqual(manifest['rooms'], ['tv-room', 'living-room'])


class ClipCues(unittest.TestCase):
    def test_cue_is_found_in_a_noisy_copy(self):
        import random
        import media
        rng = random.Random(7)
        episode = [rng.getrandbits(32) for _ in range(2000)]
        cue = episode[700:743]
        noisy = [value ^ (1 << rng.randrange(32)) for value in episode]   # one bit off in every value
        start, differ = media.find_start(cue, noisy)
        self.assertAlmostEqual(start, 700 * media.STEP)
        self.assertLessEqual(differ, media.MATCH)

    def test_unrelated_audio_is_rejected(self):
        import random
        import media
        rng = random.Random(8)
        _, differ = media.find_start([rng.getrandbits(32) for _ in range(43)],
                                     [rng.getrandbits(32) for _ in range(2000)])
        self.assertGreater(differ, media.MATCH)


if __name__ == '__main__':
    unittest.main()
