"""Checks for the parts of the pipeline that run locally without Blender or game files:

    python -m unittest discover tools
"""
import ast
import fnmatch
import json
import math
import re
import shutil
import tempfile
import unittest
import wave
import zipfile
from pathlib import Path
from unittest import mock

import game_files
import pull
import validate

HOUSE = b'...RW chunks...picture_bartboat...more...'
ROOM_SOUNDS = Path(__file__).resolve().parent / 'sounds'   # each room's own sound script (tools/sounds/README.md)
GAME_PATH = 'BLES00142/PS3_GAME/USRDIR/spr_hub/spr_hub/zone13.str'


class SourceOnly(unittest.TestCase):
    def test_rejects_accidental_uploads_even_after_force_add(self):
        for name in ('release/House.APK', 'game/PS3_GAME/USRDIR/texture.png', 'build.pck', 'local.json',
                     'Media/Pictures/frame.png', 'out/rooms/floor.png', '.env.local', 'keys/upload.jks',
                     'godot/generated/kitchen/room.glb', 'godot/episodes/my.ogv', 'music/song.wav',
                     'godot/tests/media/music/song.ogg', 'album.mp3', '.github/workflows/test.yml'):
            with self.subTest(name=name):
                self.assertTrue(validate.private_path(name))

    def test_project_inputs_and_test_signals_are_allowed(self):
        for name in ('rooms/kitchen/shots/1-sink.png', 'models/tray.glb', 'godot/sounds/tap.ogg',
                     '.github/pull_request_template.md', '.env.example', *validate.MEDIA_FIXTURES):
            with self.subTest(name=name):
                self.assertFalse(validate.private_path(name))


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


class SoundCredits(unittest.TestCase):
    def test_sound_audit_covers_the_shipped_library(self):
        root = Path(__file__).resolve().parent.parent
        shipped = {path.name for path in (root / 'godot' / 'sounds').iterdir()
                   if path.suffix in ('.ogg', '.wav')}
        audit = (root / 'docs' / 'sound-audit.md').read_text(encoding='utf-8')
        entries = re.findall(r'^\| `([^`]+\.(?:ogg|wav))` \|', audit, re.M)
        self.assertCountEqual(entries, shipped)

    def test_every_sound_is_listed_with_its_source(self):
        sounds = Path(__file__).resolve().parent.parent / 'godot' / 'sounds'
        listed = (sounds / 'README.md').read_text(encoding='utf-8')
        missing = [f.stem for f in sounds.iterdir() if f.suffix in ('.wav', '.ogg') and f'`{f.stem}`' not in listed
                   and not f.stem.startswith('key_')]
        self.assertEqual(missing, [], 'add a row to godot/sounds/README.md saying where each came from')


class SoundsAreRecordings(unittest.TestCase):
    """AGENTS.md rule 9 (decision M4): every sound effect is a credited recording. Only tones that are
    electronic in origin may be made from scratch, and nothing makes a sound while the app runs."""
    ROOT = Path(__file__).resolve().parent.parent
    # The only sounds a script may synthesize: the real things are electronic tones or noise.
    ELECTRONIC = {'tv_static.wav', 'dial_tone.wav', 'key_*.wav', 'alarm_clock_buzz.wav', 'laundry_done.wav'}
    # Scripts that handle sound samples at runtime without making a sound, and why.
    RUNTIME_AUDIO = {
        'lib/sounds.gd': 'decodes the shipped Ogg recordings into samples while the house loads',
        'lib/speaker_feed.gd': 'copies recorded media (a record, the TV) from its bus to the speakers',
    }
    MAKES_SOUND = re.compile(r'AudioStreamGenerator|AudioStreamWAV\.new|load_from_buffer|push_frame|push_buffer')

    def test_every_sound_file_is_credited(self):
        sounds = self.ROOT / 'godot' / 'sounds'
        named = re.findall(r'`([^`\s]+\.(?:wav|ogg))`', (sounds / 'CREDITS.md').read_text(encoding='utf-8'))
        missing = [f.name for f in sorted(sounds.iterdir()) if f.suffix in ('.wav', '.ogg')
                   and not any(fnmatch.fnmatch(f.name, n) for n in named)]
        self.assertEqual(missing, [], 'name each sound file in godot/sounds/CREDITS.md with its source and licence')

    def test_only_electronic_tones_are_synthesized(self):
        scripts = [ROOM_SOUNDS.parent / 'make_sounds.py', *ROOM_SOUNDS.glob('*.py')]
        made = {re.sub(r'\{[^}]*\}', '*', name) for script in scripts
                for name in re.findall(r"\bwrite\(f?'([^']+)'", script.read_text(encoding='utf-8'))}
        self.assertEqual(sorted(made - self.ELECTRONIC), [],
                         'a knock, drop or splash needs a real recording (AGENTS.md rule 9)')

    def test_mechanical_controls_use_recordings(self):
        import kenney_sounds
        from sounds.recordings import house_foley
        self.assertNotIn('interface-sounds', kenney_sounds.PACKS.values())
        controls = {'knob_click', 'knob_chunk', 'mirror_cabinet_open', 'alarm_clock_click',
                    'microwave_open', 'microwave_shut'}
        self.assertTrue({name + '.wav' for name in controls}.issubset({cut[0] for cut in house_foley.CUTS}))
        self.assertFalse((self.ROOT / 'godot/sounds/bottle_pop.wav').exists(),
                         'the old interface layer must not shadow the numbered bottle recording')

    def test_nothing_makes_sound_at_runtime(self):
        godot = self.ROOT / 'godot'
        found = sorted(p.relative_to(godot).as_posix() for p in godot.rglob('*.gd')
                       if p.relative_to(godot).parts[0] not in ('addons', 'generated', '.godot')
                       and self.MAKES_SOUND.search(p.read_text(encoding='utf-8')))
        self.assertEqual([f for f in found if f not in self.RUNTIME_AUDIO], [],
                         'play a credited recording instead of making sound in code (AGENTS.md rule 9)')



class RecordedSounds(unittest.TestCase):
    """Recorded cues must ship with credits and survive a run of the sound generators."""
    def setUp(self):
        import kenney_sounds
        from sounds.recordings import house_foley
        self.sounds = Path(__file__).resolve().parent.parent / 'godot' / 'sounds'
        self.files = [f'{name}.wav' if n == 1 else f'{name}_take{n}.wav'
                      for name, (_, takes) in kenney_sounds.RECIPES.items() for n in range(1, len(takes) + 1)]
        self.files += [f'{name}.ogg' if n == 1 else f'{name}_take{n}.ogg'
                       for name, (_, files) in kenney_sounds.LANDINGS.items() for n in range(1, len(files) + 1)]

        self.files.extend(cut[0] for cut in house_foley.CUTS)
        self.files.extend(house_foley.MIXES)

    def test_every_take_is_there_and_credited(self):
        credits = (self.sounds / 'CREDITS.md').read_text(encoding='utf-8')
        self.assertEqual([f for f in self.files if not (self.sounds / f).exists()], [], 'render the missing recorded cues with their credited recipe')
        self.assertEqual([f for f in self.files if f'`{f}`' not in credits], [], 'list it in godot/sounds/CREDITS.md')
        self.assertTrue((self.sounds / 'kenney-license.txt').exists())
        made = ''.join(f.read_text(encoding='utf-8') for f in [ROOM_SOUNDS.parent / 'make_sounds.py', *ROOM_SOUNDS.glob('*.py')])
        import duck_takes   # the duck's squeezes, cut from a Freesound recording, are takes too
        cut = ['duck_squeak.ogg' if i == 0 else f'duck_squeak_take{i + 1}.ogg' for i in range(len(duck_takes.SQUEEZES))]
        self.assertEqual([f for f in cut if not (self.sounds / f).exists()], [], 'run tools/duck_takes.py')
        stray = [f.name for f in self.sounds.glob('*_take*.*') if f.suffix != '.import' and f.name not in self.files
                 and f.name not in cut and f"write('{f.name}'" not in made]   # a take a sound script makes from scratch is ours
        self.assertEqual(stray, [], 'a take without a recording or synthesis recipe')

    def test_scripts_dont_overwrite_recordings(self):
        made = ''.join(f.read_text(encoding='utf-8') for f in [ROOM_SOUNDS.parent / 'make_sounds.py', *ROOM_SOUNDS.glob('*.py')])
        self.assertEqual([f for f in self.files if f"write('{f}'" in made], [], "recordings must stay outside the electronic tone generator")

    def test_no_peak_above_minus_1_dbfs(self):
        import kenney_sounds
        if kenney_sounds.np is None or not shutil.which('ffmpeg'):
            self.skipTest('needs numpy and ffmpeg')
        all_audio = [f.name for f in self.sounds.iterdir() if f.suffix in ('.wav', '.ogg')]
        loud = {f: round(20 * math.log10(max(kenney_sounds.true_peak(self.sounds / f), 1e-9)), 2) for f in all_audio}
        self.assertEqual({f: db for f, db in loud.items() if db >= -1.0}, {}, 'true peak in dBFS must stay under -1.0')
        self.assertEqual([f for f, db in loud.items() if db < -60.0], [], 'silent or broken audio file in godot/sounds')

    def test_each_car_has_a_horn_of_its_own_and_no_sample_is_missing_in_it(self):
        from sounds.recordings import car
        self.assertEqual(sorted(car.HORNS), ['sedan', 'wagon'])
        parts = ('start.wav', 'hold.wav', 'end.ogg')
        sedan, wagon = ([(self.sounds / f'car_horn_{one}_{part}').read_bytes() for part in parts] for one in ('sedan', 'wagon'))
        for part, a, b in zip(parts, sedan, wagon):
            self.assertNotEqual(a, b, f'both cars have the same {part}')
        for one in ('sedan', 'wagon'):
            with self.subTest(car=one):
                # Sounds.looping() ends a loop one sample before the file does, so the file ends with its first sample once more
                with wave.open(str(self.sounds / f'car_horn_{one}_hold.wav')) as file:
                    data = file.readframes(file.getnframes())
                self.assertEqual(data[:2], data[-2:])
                # and the game puts these two together sample by sample (marges_car.gd), so nothing may compress them
                for part in ('start.wav', 'hold.wav'):
                    self.assertIn('compress/mode=0', (self.sounds / f'car_horn_{one}_{part}.import').read_text(encoding='utf-8'))


class RoomSounds(unittest.TestCase):
    """Each room's sound script in tools/sounds runs, using make_sounds' helpers, and is never taken for a test."""
    def test_room_sound_scripts_are_not_tests(self):
        self.assertFalse((ROOM_SOUNDS / '__init__.py').exists(), 'tools/sounds must not be a package: unittest would look inside')
        self.assertEqual([f.name for f in ROOM_SOUNDS.glob('test*.py')], [], 'a sound script named test*.py looks like a test')

    def test_only_electronic_files_can_be_written(self):
        import make_sounds
        shipped = make_sounds.OUT
        expected = {'dial_tone.wav', 'tv_static.wav', 'alarm_clock_buzz.wav', 'laundry_done.wav'}
        expected.update(f'key_{key}.wav' for key in [*range(10), 'star', 'hash'])
        with tempfile.TemporaryDirectory() as out, mock.patch.object(make_sounds, 'OUT', Path(out)), \
                mock.patch.object(make_sounds, 'WRITTEN', []):
            with self.assertRaises(ValueError):
                make_sounds.write('knob_click.wav', [0.0])
            make_sounds.main()
            self.assertEqual(make_sounds.ELECTRONIC, expected)
            self.assertCountEqual(make_sounds.WRITTEN, expected)
            self.assertEqual({p.name for p in Path(out).iterdir()}, expected)
            for name in expected:
                self.assertTrue((Path(out) / name).read_bytes() == (shipped / name).read_bytes(), name)


class Validate(unittest.TestCase):
    def test_split_can_adjust_a_door_edge_before_capping(self):
        spec = json.loads((validate.ROOMS / 'dining-room' / 'spec.json').read_text(encoding='utf-8'))
        cabinet = next(p for p in spec['props'] if p['name'] == 'hutch')
        door = next(part for part in cabinet['split'] if part.get('hinge'))
        problems = validate.Problems()
        validate.check_prop(problems, 'hutch', cabinet, validate.load_models(), spec)
        self.assertEqual(list(problems), [])
        door['grow']['by'] = [1, 2]
        validate.check_prop(problems, 'hutch', cabinet, validate.load_models(), spec)
        self.assertTrue(any('grow needs' in p for p in problems))

    def test_drawer_front_has_one_tray_and_distinct_surround(self):
        spec = json.loads((validate.ROOMS / 'kitchen' / 'spec.json').read_text(encoding='utf-8'))
        cabinet = next(c for c in spec['cupboards'] if 'drawer_front' in c)
        original = cabinet.copy()
        with tempfile.TemporaryDirectory() as rooms, mock.patch.object(validate, 'ROOMS', Path(rooms)):
            kitchen = Path(rooms) / 'kitchen'
            kitchen.mkdir()
            for change in ({'drawer_front': 'missing'}, {'drawers': 2}, {'drawer_knobs': True},
                           {'surround': original['drawer_front']}):
                with self.subTest(change=change):
                    cabinet.clear()
                    cabinet.update(original, **change)
                    (kitchen / 'spec.json').write_text(json.dumps(spec), encoding='utf-8')
                    problems = validate.check_room('kitchen', validate.load_models())
                    self.assertTrue(any('drawer_front' in p for p in problems), problems)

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
        with tempfile.TemporaryDirectory() as directory, mock.patch.object(build, 'GENERATED', Path(directory)):
            for room in ('gym', 'living-room', 'tv-room'):
                folder = build.GENERATED / room
                folder.mkdir()
                for asset in ('room.glb', 'ink.glb'):
                    (folder / asset).touch()
                build.write_house_manifest(house)
                manifest = json.loads((build.GENERATED / 'house.json').read_text())
                detail = json.loads((build.GENERATED / 'pc_detail' / 'detail.json').read_text())
                self.assertEqual('tv-room' in detail['props'], room == 'tv-room')
                self.assertEqual(manifest['gym']['room'], 'gym')
                if room == 'gym':
                    self.assertEqual(manifest['rooms'], ['gym'])
                    self.assertEqual(manifest['spawn'], manifest['gym']['spawn'])
                elif room == 'living-room':
                    self.assertEqual(manifest['rooms'], ['living-room'])
                else:
                    self.assertEqual(manifest['rooms'], ['tv-room', 'living-room'])
                    self.assertEqual(detail['props']['tv-room']['couch'], ['sofa', 270])
                    self.assertEqual(detail['fittings']['tv-room']['tv screen'], 'glass')
                    self.assertEqual(detail['fittings']['tv-room']['moving tone arm'], 'pickup')
                    self.assertEqual(detail['floors']['tv-room'], ['carpet', 0])
                    self.assertTrue((build.GENERATED / 'pc_detail' / 'fittings.glb').is_file())
                    self.assertEqual((build.GENERATED / 'pc_detail' / 'sofa.glb').read_bytes(),
                                     (build.MODELS / 'pc_sofa.glb').read_bytes())


    def test_too_many_drawers_are_reported(self):
        spec = json.loads((validate.ROOMS / 'gym' / 'spec.json').read_text(encoding='utf-8'))
        with tempfile.TemporaryDirectory() as rooms, mock.patch.object(validate, 'ROOMS', Path(rooms)):
            (Path(rooms) / 'gym').mkdir()
            self.assertEqual(self.check(spec, rooms), [])
            spec['cupboards'][0]['drawers'] = 4   # a base unit with doors: 64 cm of drawers in 87 cm
            spec['cupboards'][2]['drawers'] = 9   # the chest: drawers 7 cm tall
            problems = self.check(spec, rooms)
        self.assertTrue(any('base' in p and 'no room for the doors' in p for p in problems), problems)
        self.assertTrue(any('chest' in p and 'under 8 cm' in p for p in problems), problems)

    def test_drawer_bars_require_drawers_and_a_single_pull_style(self):
        for options, valid in [({'drawers': 3, 'drawer_bars': True}, True),
                               ({'drawer_bars': True}, False),
                               ({'drawers': 3, 'drawer_bars': 1}, False),
                               ({'drawers': 3, 'drawer_bars': True, 'drawer_knobs': True}, False)]:
            with self.subTest(options=options):
                problems = validate.Problems()
                validate.check_drawer_rows(problems, options, 'bench')
                self.assertEqual(not problems, valid)

    def test_side_by_side_drawers_have_room_for_their_sides(self):
        spec = json.loads((validate.ROOMS / 'gym' / 'spec.json').read_text(encoding='utf-8'))
        chest = spec['cupboards'][2]
        with tempfile.TemporaryDirectory() as rooms, mock.patch.object(validate, 'ROOMS', Path(rooms)):
            (Path(rooms) / 'gym').mkdir()
            chest.update(drawer_widths=[[1, 2, 1], [1, 1], [1, 1]], drawer_knobs=True)
            self.assertEqual(self.check(spec, rooms), [])
            for invalid in (None, [[1]], [[], [1], [1]], [[0], [1], [1]], [[1, 8], [1], [1]], [1, 2, 3]):
                with self.subTest(widths=invalid):
                    chest['drawer_widths'] = invalid
                    self.assertTrue(any('drawer' in p for p in self.check(spec, rooms)))

    @staticmethod
    def check(spec: dict, rooms: str) -> list:
        (Path(rooms) / 'gym' / 'spec.json').write_text(json.dumps(spec), encoding='utf-8')
        return list(validate.check_room('gym', validate.load_models()))

    def test_a_spin_is_checked(self):
        spec = json.loads((validate.ROOMS / 'gym' / 'spec.json').read_text(encoding='utf-8'))
        wheel = next(prop for prop in spec['props'] if prop['name'] == 'wheel')
        problems = validate.Problems()
        validate.check_prop(problems, 'wheel', wheel, validate.load_models(), spec)
        self.assertEqual(list(problems), [])
        part = next(q for q in wheel['add'] if 'spin' in q)
        part['spin'] = {'axis': [0, 0, 0], 'speed': 2}
        part['name'] = 'wheel'
        validate.check_prop(problems, 'wheel', wheel, validate.load_models(), spec)
        self.assertTrue(any('spin needs "axis"' in p for p in problems))
        self.assertTrue(any('a part that spins must be a "moving " part' in p for p in problems))

    def test_grow_by_each_axis(self):
        spec = json.loads((validate.ROOMS / 'living-room' / 'spec.json').read_text(encoding='utf-8'))
        piano = next(prop for prop in spec['props'] if prop['name'] == 'piano')
        problems = validate.Problems()
        validate.check_prop(problems, 'piano', piano, validate.load_models(), spec)
        self.assertEqual(list(problems), [])   # "by": [1, 1, 0.452] squashes its top
        piano['grow']['by'] = [1, 0.5]
        validate.check_prop(problems, 'piano', piano, validate.load_models(), spec)
        self.assertTrue(any('grow needs' in p for p in problems))

    def test_backdrops_and_doors_on_parts_are_checked(self):
        spec = json.loads((validate.ROOMS / 'kitchen-hallway' / 'spec.json').read_text(encoding='utf-8'))
        self.assertEqual(validate.check_room('kitchen-hallway', validate.load_models()), [])
        back = spec['openings'][0]               # no room has a backdrop any more, so give an open arch one
        back['backdrop'] = 'sky'
        back['open'] = True                      # a backdrop is for an opening into nothing yet
        door = next(prop for prop in spec['props'] if prop['name'] == 'basement door')
        leaf, knob = door['add'][0], door['add'][1]
        leaf['hinge']['door'] = 200              # further open than it can go
        knob['on'] = 'moving basement door knob beyond'   # a part that doesn't move
        with tempfile.TemporaryDirectory() as rooms, mock.patch.object(validate, 'ROOMS', Path(rooms)):
            (Path(rooms) / 'kitchen-hallway').mkdir()
            (Path(rooms) / 'kitchen-hallway' / 'spec.json').write_text(json.dumps(spec), encoding='utf-8')
            problems = list(validate.check_room('kitchen-hallway', validate.load_models()))
        self.assertTrue(any('"backdrop"' in p for p in problems), problems)
        self.assertTrue(any('hinge needs' in p for p in problems), problems)
        self.assertTrue(any('"on" names' in p for p in problems), problems)

    def test_a_ring_is_checked(self):
        spec = json.loads((validate.ROOMS / 'gym' / 'spec.json').read_text(encoding='utf-8'))
        wheel = json.loads(json.dumps(next(prop for prop in spec['props'] if prop['name'] == 'wheel')))
        ring = {'name': 'towel ring', 'shape': 'ring', 'axis': [1, 0, 0], 'hole': 0.8, 'box': [[0.1, 1, 1], [0.12, 1.2, 1.2]], 'colour': '#D9E2E8'}
        wheel['add'] = [ring]
        problems = validate.Problems()
        validate.check_prop(problems, 'wheel', wheel, validate.load_models(), spec)
        self.assertEqual(list(problems), [])
        wheel['add'] = [dict(ring, hole=1.5), {k: v for k, v in ring.items() if k != 'axis'} | {'name': 'other'}]
        validate.check_prop(problems, 'wheel', wheel, validate.load_models(), spec)
        self.assertTrue(any('"hole" is how much' in p for p in problems), problems)
        self.assertTrue(any('needs "axis"' in p for p in problems), problems)

    def test_a_star_is_checked(self):
        spec = json.loads((validate.ROOMS / 'gym' / 'spec.json').read_text(encoding='utf-8'))
        wheel = json.loads(json.dumps(next(prop for prop in spec['props'] if prop['name'] == 'wheel')))
        star = {'name': 'star', 'shape': 'star', 'axis': [0, 0, 1], 'box': [[0.1, 1, 1], [0.2, 1.1, 1.005]], 'colour': '#F2C230'}
        wheel['add'] = [star]
        problems = validate.Problems()
        validate.check_prop(problems, 'wheel', wheel, validate.load_models(), spec)
        self.assertEqual(list(problems), [])
        wheel['add'] = [{k: v for k, v in star.items() if k != 'axis'}, dict(star, name='holed', hole=0.5)]
        validate.check_prop(problems, 'wheel', wheel, validate.load_models(), spec)
        self.assertTrue(any('a "round", a "ring" or a "star" needs "axis"' in p for p in problems), problems)
        self.assertTrue(any('"hole" is how much' in p for p in problems), problems)

    def test_dots_on_a_box_are_checked(self):
        spec = json.loads((validate.ROOMS / 'basement' / 'spec.json').read_text(encoding='utf-8'))
        self.assertEqual(validate.check_room('basement', validate.load_models()), [])
        board = next(b for b in spec['boxes'] if 'dots' in b)
        board['dots'] = {'step': 0.01, 'size': 0.02, 'colour': '#1A1010'}   # dots bigger than the gaps between them
        with tempfile.TemporaryDirectory() as rooms, mock.patch.object(validate, 'ROOMS', Path(rooms)):
            (Path(rooms) / 'basement').mkdir()
            (Path(rooms) / 'basement' / 'spec.json').write_text(json.dumps(spec), encoding='utf-8')
            problems = list(validate.check_room('basement', validate.load_models()))
        self.assertTrue(any('"dots" is' in p for p in problems), problems)

    def test_a_bath_tap_is_checked(self):
        spec = json.loads((validate.ROOMS / 'bathroom' / 'spec.json').read_text(encoding='utf-8'))
        taps = next(prop for prop in spec['props'] if prop['name'] == 'bath taps')
        problems = validate.Problems()
        validate.check_prop(problems, 'bath taps', taps, validate.load_models(), spec)
        self.assertEqual(list(problems), [])     # "fills": 45, a plug in
        for wrong in (0, -5, True, '45'):        # not a number of seconds over 0
            problems = validate.Problems()
            validate.check_prop(problems, 'bath taps', dict(taps, tap=dict(taps['tap'], fills=wrong)), validate.load_models(), spec)
            self.assertTrue(any('"fills": seconds' in p for p in problems), (wrong, problems))

    def test_a_prop_is_checked_whole_with_its_parts(self):
        import check
        spec = {'checks': {'ceiling': [2.4, 2.5], 'whole': {'tub': {'x': [1.45, 1.6]}}}}
        report = {'ceiling': 2.44, 'props': {'tub': {'size': [0.05, 0.05, 0.05], 'whole': [1.52, 0.76, 0.5], 'at': [0, 0, 0]}}}
        self.assertEqual(check.check_sizes(spec, report), [])
        report['props']['tub']['whole'][0] = 0.9
        self.assertTrue(any('tub with its parts is 0.90 m along x' in p for p in check.check_sizes(spec, report)))
        spec['checks']['whole'] = {'bath': {'x': [1.45, 1.6]}}
        problems = validate.Problems()
        with tempfile.TemporaryDirectory() as rooms, mock.patch.object(validate, 'ROOMS', Path(rooms)):
            (Path(rooms) / 'r').mkdir()
            (Path(rooms) / 'r' / 'spec.json').write_text(json.dumps(dict(spec, room='r', props=[])), encoding='utf-8')
            problems = validate.check_room('r', {})
        self.assertTrue(any('checks.whole names "bath"' in p for p in problems), problems)

    def test_stairs_too_steep_to_walk_are_reported(self):
        models = validate.load_models()
        spec = json.loads((validate.ROOMS / 'front-hall' / 'spec.json').read_text(encoding='utf-8'))
        self.assertEqual(validate.check_room('front-hall', models), [])
        spec['stairs'][0]['box'][0][1] += 1.0   # the same climb in a metre less
        with tempfile.TemporaryDirectory() as rooms, mock.patch.object(validate, 'ROOMS', Path(rooms)):
            (Path(rooms) / 'front-hall').mkdir()
            (Path(rooms) / 'front-hall' / 'spec.json').write_text(json.dumps(spec), encoding='utf-8')
            self.assertTrue(any('too steep' in p for p in validate.check_room('front-hall', models)))

    @staticmethod
    def altered(room: str, change) -> list:
        """What validate says of a room after `change` has altered its spec."""
        spec = json.loads((validate.ROOMS / room / 'spec.json').read_text(encoding='utf-8'))
        change(spec)
        with tempfile.TemporaryDirectory() as rooms:
            shutil.copytree(validate.ROOMS / room, Path(rooms) / room)
            (Path(rooms) / room / 'spec.json').write_text(json.dumps(spec), encoding='utf-8')
            with mock.patch.object(validate, 'ROOMS', Path(rooms)):
                return list(validate.check_room(room, validate.load_models()))

    def test_a_room_without_a_size_is_named_and_not_a_crash(self):
        for room in ('front-hall', 'garage'):   # props beside a wall, and joints cut in the floor: both are measured by the size
            said = self.altered(room, lambda spec: spec.pop('size'))
            self.assertTrue(any('size is [width east-west' in p for p in said), said)

    def test_banister_bars_stand_clear_of_the_side_of_the_stairs(self):
        def move(spec):
            rail = next(r for r in spec['railings'] if r['name'] == 'banister')
            rail['from'][0] = rail['to'][0] = spec['stairs'][0]['box'][0][0] + 0.015
        self.assertTrue(any('flicker' in p for p in self.altered('front-hall', move)))

    def test_nothing_hangs_inside_a_wall(self):
        def sink(spec):
            next(p for p in spec['props'] if p['name'] == 'boys tap poster')['at']['y'] = 8.122
        self.assertTrue(any('the wall hides it' in p for p in self.altered('school-commons', sink)))

        def push(y):   # the hall's picture, 5 cm into the west wall
            def change(spec):
                next(p for p in spec['props'] if p['name'] == 'valley picture')['at'].update(x=-0.05, y=y)
            return change
        self.assertTrue(any('inside the west wall' in p for p in self.altered('front-hall', push(3.632))))
        self.assertFalse(any('hides it' in p for p in self.altered('front-hall', push(2.1))))   # in the archway it is seen

    def test_cupboard_colours_are_checked(self):
        # Bart's desk repaints its cupboard in the room's desk colours; a part or a colour the room hasn't is reported.
        models = validate.load_models()
        self.assertEqual(validate.check_room('barts-room', models), [])
        spec = json.loads((validate.ROOMS / 'barts-room' / 'spec.json').read_text(encoding='utf-8'))
        desk = next(c for c in spec['cupboards'] if 'colours' in c)
        desk['colours'] = {'shelf': next(iter(desk['colours'].values())), 'door': 'nope'}
        with tempfile.TemporaryDirectory() as rooms:
            shutil.copytree(validate.ROOMS / 'barts-room', Path(rooms) / 'barts-room')
            (Path(rooms) / 'barts-room' / 'spec.json').write_text(json.dumps(spec), encoding='utf-8')
            with mock.patch.object(validate, 'ROOMS', Path(rooms)):
                problems = [p for p in validate.check_room('barts-room', models) if '"colours" repaints' in p]
        self.assertTrue(any('"shelf"' in p for p in problems), problems)
        self.assertTrue(any('"nope"' in p for p in problems), problems)

    def test_a_game_picture_on_a_part_is_checked(self):
        spec = json.loads((validate.ROOMS / 'gym' / 'spec.json').read_text(encoding='utf-8'))
        wheel = json.loads(json.dumps(next(prop for prop in spec['props'] if prop['name'] == 'wheel')))
        panel = {'name': 'panel', 'shape': 'box', 'box': [[0.1, 1, 1], [0.103, 1.3, 1.2]], 'colour': '#E8E2D0',
                 'game_texture': 'shelves_simpsons_noesisdupname_017', 'crop': [[0, 0], [0.66, 0.39]]}
        wheel['add'] = [panel, dict(panel, name='either', game_texture=['shelves_simpsonsmaggie', 'shelves_simpsons_noesisdupname_017'])]
        problems = validate.Problems()
        validate.check_prop(problems, 'wheel', wheel, validate.load_models(), spec)
        self.assertEqual(list(problems), [])
        wheel['add'] = [dict(panel, shape='round', axis=[1, 0, 0]),                       # a picture goes on a box
                        dict(panel, name='other', game_texture='Picture Maggie'),          # a texture's name
                        {k: v for k, v in panel.items() if k != 'game_texture'} | {'name': 'bare'},   # a crop of nothing
                        dict(panel, name='upside', crop=[[0.5, 0], [0.2, 1]])]             # left past right
        validate.check_prop(problems, 'wheel', wheel, validate.load_models(), spec)
        self.assertEqual(sum('"game_texture" is the name' in p for p in problems), 2, problems)
        self.assertEqual(sum('"crop" goes with' in p for p in problems), 2, problems)


class GamePictures(unittest.TestCase):
    """Where one of the game's own pictures goes on an added box (tools/picture_map.py, "game_texture")."""

    def test_the_picture_faces_into_the_room(self):
        import picture_map
        size = [5.84, 1.4]   # the upstairs hall
        self.assertEqual(picture_map.front([[5.808, 0.685, 1.3], [5.811, 1.105, 1.55]], size), ([-1, 0, 0], [0, 0, 1]))   # east wall
        self.assertEqual(picture_map.front([[4.185, 0.029, 1.22], [4.425, 0.032, 1.56]], size), ([0, 1, 0], [0, 0, 1]))   # south wall
        self.assertEqual(picture_map.front([[1, 0.5, 0.7], [1.3, 0.7, 0.702]], size), ([0, 0, 1], [0, 1, 0]))             # lying flat
        self.assertEqual(picture_map.right_of([-1, 0, 0], [0, 0, 1]), [0, -1, 0])   # facing east at it, your right is south

    def test_a_crop_is_upright_from_the_top_left(self):
        import picture_map
        corners = picture_map.crop_corners([[0, 0], [0.66, 0.39]])
        self.assertEqual(corners, {'bl': (0, 0.61), 'br': (0.66, 0.61), 'tl': (0, 1), 'tr': (0.66, 1)})
        for got, want in zip(picture_map.uv_at(corners, 0.5, 0.5), (0.33, 0.805)):
            self.assertAlmostEqual(got, want)

    def test_a_picture_stored_on_its_side_comes_out_as_the_game_shows_it(self):
        # The game's Maggie picture: a quad on a wall, its texture turned a quarter turn (corners and UVs from the game).
        import picture_map
        points = [(-8.93, -4.75, 1.87), (-8.93, -4.33, 2.55), (-8.93, -4.33, 1.87), (-8.93, -4.75, 2.55)]
        uvs = [(0.998, 1.022), (-0.002, -0.022), (0.998, -0.022), (-0.002, 1.022)]
        corners = picture_map.game_corners(points, uvs, (-1, 0, 0))
        self.assertEqual(corners, {'bl': (0.998, -0.022), 'br': (0.998, 1.022), 'tl': (-0.002, -0.022), 'tr': (-0.002, 1.022)})

    def test_a_picture_is_never_mirrored(self):
        # The game's landscape: the same wall, but its faces wound the other way. Read from either side, it comes
        # out the same, the right way round.
        import picture_map
        points = [(-8.93, -12.31, 1.65), (-8.93, -11.73, 2.47), (-8.93, -11.73, 1.65), (-8.93, -12.31, 2.47)]
        uvs = [(0, 0), (1, 1), (1, 0), (0, 1)]
        upright = {'bl': (0, 0), 'br': (1, 0), 'tl': (0, 1), 'tr': (1, 1)}
        self.assertEqual(picture_map.game_corners(points, uvs, (-1, 0, 0)), upright)
        self.assertEqual(picture_map.game_corners(points, uvs, (1, 0, 0)), upright)

    def test_only_the_part_the_game_shows_is_used(self):
        # The game's sailboat: the left 0.656 of a sheet that also holds a portrait.
        import picture_map
        points = [(-8.94, -1.11, 1.98), (-8.94, -0.05, 2.69), (-8.94, -0.05, 1.98), (-8.94, -1.11, 2.69)]
        uvs = [(0.656, 0), (0, 1), (0, 0), (0.656, 1)]
        self.assertEqual(picture_map.game_corners(points, uvs, (-1, 0, 0)), {'bl': (0, 0), 'br': (0.656, 0), 'tl': (0, 1), 'tr': (0.656, 1)})


class HouseLayout(unittest.TestCase):
    """The rooms and openings the app uses to draw only what can be seen (godot/lib/room_view.gd)."""
    def test_leaves_use_the_crowns_and_driveway_from_the_room_specs(self):
        import build
        yards = build.house_layout(['front-porch', 'back-yard'])['leaf_yards']
        trees = {t['name']: t['crown'] for yard in yards.values() for t in yard['trees']}
        self.assertEqual(len(trees), 5)
        low, high = trees['treehouse oak']
        for got, expected in zip(low + high, [5.15, 5.18, -16.38, 11.65, 7.89, -10.88]):
            self.assertAlmostEqual(got, expected)
        drive, = [p for p in yards['front-porch']['paths'] if p['up']]
        self.assertEqual(drive['up'], 'north')
        toe, slope, apron = yards['front-porch']['drive']
        self.assertEqual(slope, drive['box'])
        self.assertAlmostEqual(slope[0][2], apron[1][2])
        self.assertAlmostEqual(slope[1][2], toe[0][2])
        self.assertAlmostEqual(slope[0][1], toe[1][1])
        self.assertAlmostEqual(slope[1][1], apron[1][1])
        self.assertAlmostEqual((slope[1][1] - slope[0][1]) / (slope[1][2] - slope[0][2]), .044)
        self.assertFalse(build.house_layout(['kitchen']).get('leaf_yards'))

    def test_driveway_grass_meets_both_edges_and_carries_the_garage_drain(self):
        import driveway
        spec = json.loads((validate.ROOMS / 'front-porch' / 'spec.json').read_text(encoding='utf-8'))
        boxes = {b['name']: b['box'] for b in spec['boxes']}
        across, along = driveway.profile(spec)
        lo, hi = boxes['driveway slope']
        self.assertEqual([across[0][1], across[-1][1]], [0, 0])
        for (a, scale), (b, next_scale) in zip(across, across[1:]):
            self.assertGreater(b, a)
            self.assertLess(hi[2] * abs(next_scale - scale) / (b - a), math.tan(math.radians(30)))
        for x in [lo[0], hi[0]]:
            self.assertEqual(driveway.sample(across, x), 1)
            for _, y, z in (lo, hi):
                self.assertAlmostEqual(driveway.sample(along, y), z)
        low, high = boxes['garage roof sump']
        for x in (low[0], high[0]):
            for y in (low[1], high[1]):
                ground = driveway.sample(across, x) * driveway.sample(along, y)
                self.assertLessEqual(low[2], ground)
                self.assertGreater(high[2], ground)
        self.assertAlmostEqual(boxes['garage roof outlet'][0][2] - high[2], .178)

    def test_leaves_only_hit_the_hedge_in_the_playable_yard(self):
        import build
        hedge = {'at': [1, 2], 'to': [2, 2], 'size': [1, 1, 1]}
        row = dict(hedge, skyline=True, at=[21, 2], to=[23, 2])
        layout = build.leaf_layout({'plantings': [hedge, row]}, 0, 0, 0)
        self.assertEqual(len(layout['plants']), 1)
        self.assertLess(layout['plants'][0][1][0], 3)

    def test_weather_uses_the_same_pitched_roofs_and_cutouts_as_the_yard(self):
        import build
        layout = build.house_layout(['back-yard', 'front-porch'])
        roofs = {r['name']: r for r in layout['roofs']}
        garage = roofs['garage roof']
        self.assertEqual(garage['axis'], 'north')
        self.assertAlmostEqual(sum(point[0] for point in garage['box']) / 2, 13.92)
        self.assertAlmostEqual(garage['cut'][0][1][2], garage['box'][1][2])
        tree = roofs['treehouse pitched roof']
        self.assertEqual(tree['room'], 'back-yard')
        low, high = tree['box']
        for value, expected in zip(low + high, [6.74, 4.66, -16.40, 10.06, 5.26, -13.59]):
            self.assertAlmostEqual(value, expected)
        wing = roofs['rumpus wing roof']
        self.assertEqual(len(wing['cut']), 1)
        self.assertAlmostEqual(wing['cut'][0][0][2], -4.84)
        self.assertTrue(all(low[1] == high[1] for low, high in layout['paving']))

    def test_stair_portals_require_a_matching_open_ceiling_and_landing(self):
        import build
        with tempfile.TemporaryDirectory() as temp:
            rooms = Path(temp)
            for name, z in [('cellar', -3), ('hall', 0), ('landing', 3)]:
                spec = {'size': [4, 4], 'offset': [0, 0, z], 'ceiling': 2.5, 'openings': []}
                if name == 'landing':
                    spec['floor_holes'] = [[[1, 1], [3, 3]]]
                else:
                    spec['stairs'] = [{'rise': 3, 'box': [[2, 2], [4, 4]]}]
                (rooms / name).mkdir()
                (rooms / name / 'spec.json').write_text(json.dumps(spec), encoding='utf-8')
            with mock.patch.object(build, 'ROOMS', rooms):
                layout = build.house_layout(['cellar', 'hall', 'landing'])
            self.assertEqual(layout['portals'], [{'rooms': ['hall', 'landing'], 'box': [[2, 2.5, -3], [3, 3, -2]]}])

    def test_rooms_and_openings(self):
        import build
        rooms = json.loads((validate.ROOT / 'house.json').read_text(encoding='utf-8'))['rooms']
        layout = build.house_layout(rooms)
        self.assertEqual(sorted(layout['rooms']), sorted(rooms))
        joined = {tuple(sorted(p['rooms'])): p for p in layout['portals']}
        self.assertIn(('kitchen', 'tv-room'), joined)                              # an arch
        self.assertEqual(joined[('barts-room', 'upstairs-hall')]['door'], ['barts-room', 'upstairs hall door'])   # a doorway, with its door
        self.assertIn(('front-hall', 'stairwell'), joined)                         # up the front stairs, through the floor hole
        self.assertIn(('basement', 'kitchen-hallway'), joined)                     # down to the basement
        for p in layout['portals']:   # every opening is a real box, between two rooms
            low, high = p['box']
            self.assertTrue(all(h > l for l, h in zip(low, high)), p)
        windows = [w for w in layout['windows'] if w['room'] == 'stairwell']   # a window, through its wall
        self.assertEqual(len(windows), 1)
        low, high = windows[0]['box']   # Godot (x, z, -y): the stairwell's south wall runs from house y -5.24 out to -5.36
        self.assertAlmostEqual(low[1], 2.74 + 0.9)   # the sill, 0.9 above the upstairs floor
        self.assertAlmostEqual(high[1], 2.74 + 0.9 + 1.2)
        self.assertAlmostEqual(-low[2], -5.24)
        self.assertAlmostEqual(-high[2], -5.36)
        self.assertEqual(sum(1 for w in layout['windows'] if w['room'] == 'living-room'), 2)
        self.assertEqual(list(layout['yards']), ['front-porch', 'back-yard'])   # the outdoor rooms: their ground, where the slab is opened
        (yx0, yfloor, yz0), (yx1, _, yz1) = layout['yards']['front-porch']
        (vx0, vfloor, vz0), (vx1, _, vz1) = layout['rooms']['front-porch']   # its box: wherever an eye can be
        self.assertEqual((yfloor, vfloor), (-0.34, -0.34))
        self.assertAlmostEqual(vz0, yz0)                     # not past the house front, into the rooms behind it
        self.assertLess(vx0, yx0 - 1.0)                      # a head leaning out over the yard's sides
        self.assertGreater(vx1, yx1 + 1.0)
        self.assertGreater(vz1, yz1 + 3.0)                   # and the street, a few metres back from the kerb

    def test_the_floor_of_a_doorway_is_laid_once(self):
        with tempfile.TemporaryDirectory() as rooms, mock.patch.object(validate, 'ROOMS', Path(rooms)):
            for room in ('tv-room', 'back-yard'):
                shutil.copytree(validate.ROOT / 'rooms' / room, Path(rooms) / room)
            laid = lambda: [p for p in validate.check_neighbours(['tv-room', 'back-yard']) if 'laid twice' in p]
            self.assertEqual(laid(), [])
            path = Path(rooms) / 'tv-room' / 'spec.json'
            path.write_text(path.read_text(encoding='utf-8').replace(', "threshold": "beyond"', ''), encoding='utf-8')
            self.assertTrue(laid())

    def test_no_thin_band_crosses_the_back_of_the_house(self):
        # A 3 cm strip in the wall's own colour is no moulding: from afar it is only a line that breaks up and flickers.
        spec = json.loads((validate.ROOMS / 'back-yard' / 'spec.json').read_text(encoding='utf-8'))
        self.assertEqual([b['name'] for b in spec['boxes'] if b['colour'] == 'wall' and b['box'][1][1] - b['box'][0][1] < 0.05], [])

    def test_no_roof_reaches_into_a_room(self):
        rooms = json.loads((validate.ROOT / 'house.json').read_text(encoding='utf-8'))['rooms']
        self.assertEqual([p for p in validate.check_neighbours(rooms) if ' roof ' in p], [])
        yard = {'offset': [0, 0, -0.34], 'outdoors': {}}
        room = {'offset': [1, 1, 2.74], 'size': [2, 2], 'ceiling': 2.44}   # upstairs: inside from 2.74 to 5.18
        roof = {'box': [[0, 0], [4, 4]], 'eave': 2.98, 'ridge': 3.68}      # a low one, from 2.64 to 3.34 at its ridge
        self.assertEqual([round(n, 2) for n in validate.roof_in_room(yard, roof, room)], [2, 2, 0.6])
        roof['cut'] = [[[0, 0], [3, 2.5]]]                                 # left out over most of the room: its north strip is still in it
        self.assertEqual([round(n, 2) for n in validate.roof_in_room(yard, roof, room)], [2, 0.5, 0.42])
        roof['cut'] = [[[0, 0], [3, 3]]]                                   # left out over all of it
        self.assertIsNone(validate.roof_in_room(yard, roof, room))
        roof.update(eave=5.64, ridge=9.4, cut=[])                          # the house roof, from 5.30 up: on the ceiling
        self.assertIsNone(validate.roof_in_room(yard, roof, room))

    def test_an_outdoor_view_stops_at_the_house(self):
        spec = json.loads((validate.ROOMS / 'front-porch' / 'spec.json').read_text(encoding='utf-8'))
        spec['outdoors']['view'] = [[-1.5, -8.4], [11.78, 9.0]]   # past the north wall: into the house
        with tempfile.TemporaryDirectory() as rooms:
            shutil.copytree(validate.ROOMS / 'front-porch', Path(rooms) / 'front-porch')
            (Path(rooms) / 'front-porch' / 'spec.json').write_text(json.dumps(spec), encoding='utf-8')
            with mock.patch.object(validate, 'ROOMS', Path(rooms)):
                problems = [p for p in validate.check_room('front-porch', {}) if '"view"' in p]
        self.assertTrue(problems)

    def test_grabbable_prop_rejects_primitive_slop(self):
        spec = json.loads((validate.ROOMS / 'lisas-room' / 'spec.json').read_text(encoding='utf-8'))
        sax = next(p for p in spec['props'] if p['name'] == 'saxophone')
        sax['add'] = [
            {'name': f'ball {i}', 'shape': 'ball', 'box': [[0.7, 1.5, 0.1 + i * 0.02], [0.74, 1.54, 0.14 + i * 0.02]], 'colour': '#E8B83A'}
            for i in range(12)
        ]
        with tempfile.TemporaryDirectory() as rooms:
            shutil.copytree(validate.ROOMS / 'lisas-room', Path(rooms) / 'lisas-room')
            (Path(rooms) / 'lisas-room' / 'spec.json').write_text(json.dumps(spec), encoding='utf-8')
            with mock.patch.object(validate, 'ROOMS', Path(rooms)):
                models = json.loads((validate.MODELS / 'models.json').read_text(encoding='utf-8'))
                problems = [p for p in validate.check_room('lisas-room', models) if 'too many "add" shapes' in p]
        self.assertEqual(len(problems), 1)


class ApprovedShots(unittest.TestCase):
    def test_an_approved_shot_keeps_no_local_path(self):
        import check
        from PIL import Image, PngImagePlugin
        with tempfile.TemporaryDirectory() as folder:
            built, approved = Path(folder) / 'built', Path(folder) / 'approved'
            built.mkdir()
            approved.mkdir()
            notes = PngImagePlugin.PngInfo()
            notes.add_text('File', 'C:\\Somewhere\\room.blend')
            Image.new('RGB', (4, 3), (200, 100, 50)).save(built / 'shot.png', pnginfo=notes)
            check.approve_shot(built / 'shot.png', approved)
            with Image.open(approved / 'shot.png') as shot:
                self.assertNotIn('File', shot.info)
                self.assertEqual(shot.getpixel((1, 1)), (200, 100, 50))
            self.assertNotIn(b'room.blend', (approved / 'shot.png').read_bytes())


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


@unittest.skipUnless(shutil.which('ffmpeg') and shutil.which('ffprobe'), 'needs ffmpeg')
class ClipCutting(unittest.TestCase):
    """The cutter, on made tones: 440 Hz stands for the voice, 3000 Hz for the music beside it."""
    @classmethod
    def setUpClass(cls):
        cls.dir = Path(tempfile.mkdtemp())
        cls.addClassCleanup(shutil.rmtree, cls.dir)

    def made(self, name: str, tones: str, layout: str, seconds: float = 6) -> Path:
        import subprocess
        path = self.dir / name
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'lavfi', '-i', f"aevalsrc=exprs='{tones}':c={layout}:s=48000:d={seconds}",
                        '-c:a', 'flac', str(path)], check=True, stdin=subprocess.DEVNULL)
        return path

    def surround(self, name: str, voice: float, music: float) -> Path:
        v, m = f'{voice}*sin(2*PI*440*t)', f'{music}*sin(2*PI*3000*t)'
        return self.made(name, '|'.join([m, m, v, '0', m, m]), '5.1(side)')

    def cut(self, source: Path, item: dict, seconds: float = 2.0) -> list[float]:
        import array
        import subprocess
        import media
        clip = self.dir / 'cut.ogg'
        media.cut_clip(source, clip, 1.0, seconds, item)
        raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', str(clip), '-ar', '16000', '-f', 'f32le', '-'], capture_output=True,
                             check=True, stdin=subprocess.DEVNULL).stdout
        return list(array.array('f', raw))

    @staticmethod
    def tone(samples: list[float], hz: float) -> float:
        """How strong one tone is in the middle of the clip."""
        part = samples[8000:24000]
        s = sum(x * math.sin(2 * math.pi * hz * i / 16000) for i, x in enumerate(part))
        c = sum(x * math.cos(2 * math.pi * hz * i / 16000) for i, x in enumerate(part))
        return 2 * math.hypot(s, c) / len(part)

    def test_a_voice_comes_from_the_centre_alone(self):
        film = self.surround('film.mka', 0.2, 0.2)
        alone, mixed = self.cut(film, {'voice': True}), self.cut(film, {'fade': 0.05})
        self.assertGreater(self.tone(alone, 440), 0.05)
        self.assertLess(self.tone(alone, 3000), self.tone(alone, 440) / 100)
        self.assertGreater(self.tone(mixed, 3000), self.tone(mixed, 440) / 2)

    def test_without_a_centre_a_voice_is_cut_from_the_mix(self):
        old = self.made('old.mka', '.1*sin(2*PI*440*t)|.1*sin(2*PI*3000*t)', 'stereo')
        heard = self.cut(old, {'voice': True})
        self.assertGreater(self.tone(heard, 440), 0.03)
        self.assertGreater(self.tone(heard, 3000), 0.03)

    def test_whisper_and_shout_come_out_alike_and_peaks_stay_low(self):
        import media
        levels = [self.tone(self.cut(self.surround(f'{i}.mka', loud, 0), {'voice': True}), 440) for i, loud in enumerate((0.02, 0.9))]
        self.assertAlmostEqual(20 * math.log10(levels[0] / levels[1]), 0.0, delta=0.3)
        self.assertAlmostEqual(20 * math.log10(levels[0]), media.LOUDNESS + 3.7, delta=1.0)   # a sine's peak lies about 3.7 dB above its LUFS
        # One loud click in a quiet voice: turned up only until the click is as loud as it may be.
        click = self.made('click.mka', '.02*sin(2*PI*440*t)+if(between(t\\,2\\,2.002)\\,.9\\,0)', 'mono')
        self.assertLess(20 * math.log10(max(map(abs, self.cut(click, {'fade': 0.05})))), media.PEAK + 0.5)

    def test_both_ends_fade(self):
        film = self.surround('ends.mka', 0.3, 0)
        def peak(part): return max(map(abs, part))
        plain, long = self.cut(film, {'voice': True}), self.cut(film, {'voice': True, 'fade': 1.0})
        self.assertAlmostEqual(len(plain) / 16000, 2.0, delta=0.01)
        full = peak(plain[8000:24000])
        self.assertLess(peak(plain[:16]), full * 0.3)          # the first millisecond
        self.assertGreater(peak(plain[240:480]), full * 0.8)   # up again after 15
        self.assertLess(peak(plain[31984:32000]), full * 0.3)
        self.assertGreater(peak(plain[30400:31100]), full * 0.8)
        self.assertAlmostEqual(peak(long[23900:24100]) / peak(long[8000:12000]), 0.5, delta=0.1)   # half way down

    def test_older_cues_are_cut_as_they_always_were(self):
        import media
        with mock.patch.object(media.subprocess, 'run') as run:
            media.cut_clip(Path('film.mkv'), Path('1.ogg'), 271.5, 17.0, {'episode': 'S02E08', 'seconds': 17.0, 'fingerprint': 'x'})
        run.assert_called_once_with(
            ['ffmpeg', '-v', 'error', '-y', '-ss', '271.500', '-t', '17.0', '-i', 'film.mkv', '-map', '0:a:0', '-ac', '1',
             '-c:a', 'libvorbis', '-q:a', '2', '1.ogg'], check=True, stdin=media.subprocess.DEVNULL)
        self.assertEqual(media.cue_stamp({'episode': 'S02E08', 'seconds': 17, 'fingerprint': 'x', 'note': 'n'}),
                         {'episode': 'S02E08', 'seconds': 17.0, 'fingerprint': 'x'})

    def test_clips_of_a_place_with_no_room_sheet_are_cut_and_verified(self):
        import subprocess
        import media
        if 'chromaprint' not in subprocess.run(['ffmpeg', '-v', 'error', '-muxers'], capture_output=True, text=True).stdout:
            self.skipTest('this ffmpeg has no chromaprint')
        episodes = self.dir / 'episodes'
        episodes.mkdir()
        # A tune with no repeats, so that its fingerprint has one place.
        tune = '.3*sin(2*PI*t*(300+40*floor(mod(t*t\\,17))))'
        made = self.made('tune.mka', '|'.join([tune, tune, tune, '0', tune, tune]), '5.1(side)', 40)
        episode = Path(shutil.move(made, episodes / 'Show S01E01 A tune.mkv'))
        values = media.fingerprint(episode, 12.0, media.CUE_SECONDS)
        cue = {'episode': 'S01E01', 'seconds': 3.0, 'fingerprint': media.pack(values), 'note': 'A tune', 'voice': True}
        church = self.dir / 'rooms' / 'church'
        church.mkdir(parents=True)
        (church / 'clips.json').write_text(json.dumps({'about': 'x', 'organ': [cue]}), encoding='utf-8')
        with mock.patch.object(media, 'ROOMS', self.dir / 'rooms'), mock.patch.object(media, 'OUT', self.dir / 'out'), \
             mock.patch.object(media, 'folder', return_value=episodes), mock.patch('builtins.print') as printed, \
             mock.patch.object(media, 'pc_userdata_dir', return_value=self.dir / 'pc'):
            media.verify([])
            media.verify(['church'])
            media.clips(['--pc'])
        self.assertIn('church organ 1: OK S01E01 at 0:12', str(printed.call_args_list))
        self.assertTrue((self.dir / 'pc' / 'clips' / 'church' / 'organ' / '1.ogg').is_file())
        # Between two values of the fingerprint the start is still found to a hundredth or two.
        for start in (12.0, 15.31, 21.777):
            values = media.fingerprint(episode, start, media.CUE_SECONDS)
            near, _ = media.find_start(values, media.fingerprint(episode))
            self.assertAlmostEqual(media.exact_start(episode, values, near), start, delta=0.021)


class PropDrawings(unittest.TestCase):
    def test_every_drawing_is_of_a_prop_that_exists(self):
        root = Path(__file__).resolve().parent
        def names(value):  # a prop's moving parts have names of their own, deeper in the spec
            if isinstance(value, dict):
                yield from [value['name']] if isinstance(value.get('name'), str) else []
                value = value.values()
            for inner in value if not isinstance(value, (str, int, float, type(None))) else []:
                yield from names(inner)
        def fitted(cupboard):  # the parts of a cupboard, which the build names itself (build_fitted in build_room.py)
            if cupboard['box'][0][2] < 0.05 and not cupboard.get('closet'):
                yield f"{cupboard['name']} kick"
            rows = cupboard.get('drawer_widths', [[1]] * cupboard.get('drawers', 0))
            for part, count in (('drawer', sum(map(len, rows))), ('door', cupboard.get('doors', 0))):
                yield from (f"{cupboard['name']} {part} {n}" for n in range(1, count + 1))
        parts = set()
        for path in (root.parent / 'rooms').glob('*/spec.json'):
            spec = json.loads(path.read_text(encoding='utf-8'))
            made = [name for cupboard in spec.get('cupboards', []) for name in fitted(cupboard)]
            parts.update(f'{path.parent.name}/{name}' for name in [*names(spec), *made])
        self.assertIn('garage/tool chest drawer 5', parts)
        for wrong in ('garage/tool chest drawer 6', 'garage/tool chest door 1', 'garage/tool chest kicks'):
            self.assertNotIn(wrong, parts)
        seen = {}
        for path in (root / 'blender' / 'pc_props').glob('*.py'):
            marks = [mark for node in ast.walk(ast.parse(path.read_text(encoding='utf-8')))
                     for mark in getattr(node, 'decorator_list', []) if getattr(mark, 'func', None) and mark.func.id == 'draw']
            for name in [ast.literal_eval(arg) for mark in marks for arg in mark.args]:
                with self.subTest(module=path.stem, name=name):
                    self.assertNotIn(name, seen)
                    seen[name] = path.stem
                    self.assertTrue(name in parts or (root.parent / 'models' / f'{name}.glb').is_file())
        self.assertTrue(seen)


class Pull(unittest.TestCase):
    """Placing by hand: what was moved in Blender goes into the spec's text, and nothing else changes."""
    SPEC = """{
  "room": "den", "offset": [10, 20, 2.74],
  "boxes": [
    {"name": "shelf", "box": [[0, 0, 1.0], [1.0, 0.3, 1.04]], "colour": "wood"}
  ],
  "props": [
    {"name": "lamp", "tag": "fixed", "source": {"game": [[[-1, -1, 0], [1, 1, 2]]]},
     "fit": {"z": 1.6}, "at": {"y": 2.0, "flush": "west"}},
    {"name": "gun", "tag": "grabbable", "source": {"model": "revolver"}, "colour": "#8E9499",
     "fit": {"x": 0.2}, "rot": 350, "at": {"x": 1.0, "y": 1.0, "z": {"centre": 0.5}}},
    {"name": "tv", "tag": "opens", "source": {"game": [[[5, 5, 0], [6, 6, 1]]]}, "fit": {"z": 1.2}, "at": {"x": 3.0, "y": 0.5},
     "split": [{"name": "moving knob", "box": [[2.9, 0.4, 0.5], [3.0, 0.45, 0.6]], "knob": {"axis": [1, 0, 0]}}]}
  ]
}
"""
    PLACED = {'shelf': [10.5, 20.15, 3.74], 'lamp': [10.22, 22.0, 2.74], 'gun': [11.0, 21.0, 3.2], 'tv': [13.0, 20.5, 2.74],
              'ceiling': [10, 20, 2.74]}

    def now(self, **moved) -> dict:
        still = {name: {'at': list(at), 'rot': [0, 0, 0], 'scale': [1, 1, 1], 'lo': list(at), 'hi': list(at)}
                 for name, at in self.PLACED.items()}
        for name, change in moved.items():
            still[name].update(change)
        return still

    def pulled(self, **moved) -> tuple[dict, list, str]:
        edits, notes = pull.plan(json.loads(self.SPEC), self.PLACED, self.now(**moved))
        text = pull.rewrite(self.SPEC, pull.located(self.SPEC, edits)) if edits else self.SPEC
        spec = json.loads(text)
        return {x['name']: x for x in spec['props'] + spec['boxes']}, notes, text

    def test_nothing_moved_changes_nothing(self):
        self.assertEqual(pull.plan(json.loads(self.SPEC), self.PLACED, self.now()), ([], []))

    def test_only_the_moved_numbers_change(self):
        _, _, text = self.pulled(gun={'at': [11.3, 21.0, 3.2]})
        changed = [(a, b) for a, b in zip(self.SPEC.splitlines(), text.splitlines()) if a != b]
        self.assertEqual(len(self.SPEC.splitlines()), len(text.splitlines()))
        self.assertEqual(changed, [(self.SPEC.splitlines()[9], '     "fit": {"x": 0.2}, "rot": 350, "at": {"x": 1.3, "y": 1.0, "z": {"centre": 0.5}}},')])

    def test_along_its_wall_stays_flush_and_off_it_does_not(self):
        got, _, _ = self.pulled(lamp={'at': [10.22, 22.4, 2.74]})
        self.assertEqual(got['lamp']['at'], {'y': 2.4, 'flush': 'west'})
        got, notes, _ = self.pulled(lamp={'at': [10.9, 22.4, 2.74]})
        self.assertEqual(got['lamp']['at'], {'x': 0.9, 'y': 2.4})
        self.assertIn('no longer flush', notes[0])

    def test_turned_scaled_and_lifted(self):
        # Turned 30 degrees and half as big again, the box round it now reaches from these corners.
        got, _, _ = self.pulled(gun={'rot': [0, 0, 30], 'scale': [1.5, 1.5, 1.5], 'at': [11.0, 21.0, 3.3],
                                     'lo': [10.8, 20.9, 3.3], 'hi': [11.3, 21.2, 3.4]})
        self.assertEqual(got['gun']['rot'], 20)
        self.assertEqual(got['gun']['fit'], {'x': 0.3})
        self.assertEqual(got['gun']['at'], {'x': 1.05, 'y': 1.05, 'z': {'bottom': 0.56}})

    def test_a_first_turn_is_written_before_at(self):
        _, _, text = self.pulled(lamp={'rot': [0, 0, 90], 'lo': [10.0, 21.8, 2.74], 'hi': [10.4, 22.2, 4.34]})
        self.assertIn('"fit": {"z": 1.6}, "rot": 90, "at": {"x": 0.2, "y": 2.0}}', text)

    def test_parts_move_with_their_prop_but_it_cannot_be_turned(self):
        got, _, _ = self.pulled(tv={'at': [13.5, 20.5, 2.74]})
        self.assertEqual(got['tv']['at'], {'x': 3.5, 'y': 0.5})
        self.assertEqual(got['tv']['split'][0]['box'], [[3.4, 0.4, 0.5], [3.5, 0.45, 0.6]])
        self.assertEqual(got['tv']['split'][0]['knob'], {'axis': [1, 0, 0]})      # a direction, not a point
        self.assertEqual(got['tv']['source'], {'game': [[[5, 5, 0], [6, 6, 1]]]})  # the game's own coordinates
        got, notes, text = self.pulled(tv={'rot': [0, 0, 90]})
        self.assertEqual(text, self.SPEC)
        self.assertIn('not turned or resized', notes[0])

    def test_a_box_moves_and_stretches(self):
        got, _, _ = self.pulled(shelf={'at': [10.5, 20.15, 3.94], 'scale': [2, 1, 1]})
        self.assertEqual(got['shelf']['box'], [[-0.5, 0.0, 1.2], [1.5, 0.3, 1.24]])

    def test_what_a_spec_cannot_say_is_named_and_left(self):
        _, notes, text = self.pulled(gun={'rot': [40, 0, 0]}, ceiling={'at': [10, 20, 3.0]})
        self.assertEqual(text, self.SPEC)
        self.assertEqual(len(notes), 2)
        self.assertIn('tilted', notes[0])
        self.assertIn('built from sizes', notes[1])

    def test_pulling_twice_is_the_same_as_once(self):
        moved = {'gun': {'at': [11.3, 21.0, 3.2]}}
        edits, _ = pull.plan(json.loads(self.SPEC), self.PLACED, self.now(**moved))
        once = pull.rewrite(self.SPEC, pull.located(self.SPEC, edits))
        self.assertEqual(pull.rewrite(once, pull.located(once, edits)), once)


class Stuffs(unittest.TestCase):
    """What things are made of on the PC (docs/materials.md)."""
    @classmethod
    def setUpClass(cls):
        try:
            import stuff
        except ImportError:
            raise unittest.SkipTest('needs numpy and Pillow')
        cls.stuff = stuff
        cls.sheets = {name: stuff.draw((name, size))[0] for name, size in {
            (look[key], tuple(look['size']) if key == 'tile' else (look['size'][1],) * 2)
            for look in stuff.shared()['stuffs'].values() for key in ('tile', 'end') if key in look}}

    def test_every_rule_names_a_stuff(self):
        base = self.stuff.shared()
        lists = [base['paints'], base['matter'], base['kinds_of_part'], {'otherwise': base['otherwise']}]
        lists += [json.loads(f.read_text(encoding='utf-8')) for f in [*self.stuff.ROOMS.glob('*/stuff.json'), self.stuff.ROOMS / 'stuff-fittings.json']]
        for rules in lists:
            for part, rule in rules.items():
                for name in rule.values() if isinstance(rule, dict) else [rule]:
                    stuff, _, axis = name.partition('/')
                    self.assertIn(stuff, base['stuffs'], part)
                    self.assertIn(axis, ('', 'x', 'y', 'z'), part)

    def test_a_carpet_floor_is_drawn_as_carpet(self):
        for file in self.stuff.ROOMS.glob('*/spec.json'):
            if json.loads(file.read_text(encoding='utf-8')).get('floor_surface') == 'carpet':
                for part in ('floor', 'threshold somewhere'):
                    rule = self.stuff.pick(self.stuff.table(file.parent.name), part)
                    if not isinstance(rule, dict):   # that one goes by paint
                        self.assertIn(rule, ('carpet', None), f'{file.parent.name}: {part}')

    def test_patterns_repeat_and_keep_the_colour(self):
        for name, sheet in self.sheets.items():
            with self.subTest(name):
                sheet = sheet * 127.5      # as steps of the picture, the slopes made as deep as it can hold
                sheet[..., :2] /= max(self.stuff.np.abs(sheet[..., :2]).max() / 127.5, 1e-6)
                self.assertLess(abs(sheet[..., 2].mean()), 3, 'it makes things lighter or darker')
                for axis in (0, 1):    # the step over the edge is no bigger than the biggest step inside
                    steps = self.stuff.np.abs(sheet - self.stuff.np.roll(sheet, 1, axis)).mean(axis=(1 - axis, 2))
                    self.assertLess(steps[0], steps[1:].max() * 1.1 + 2, 'a seam where it repeats')

    def test_only_a_changed_room_is_dressed_again(self):
        stuff, made = self.stuff, []
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            (root / 'den').mkdir()
            (root / 'pc' / 'rooms').mkdir(parents=True)
            (root / 'pc' / 'detail.json').write_text('{"edges": {"den": {"lid": "box"}}}')
            (root / 'pc' / 'den.glb').write_bytes(b'round')

            def dress(room, source, target, *more):
                made.append(target.name)
                target.write_bytes(source.read_bytes())

            with mock.patch.multiple(stuff, GENERATED=root, OUT=root, FOLDER=root / 'pc', dress=dress):
                for change in (lambda: (root / 'den' / 'room.glb').write_bytes(b'one'), lambda: None,
                               lambda: (root / 'den' / 'room.glb').write_bytes(b'two'),
                               lambda: (root / 'pc' / 'den.glb').write_bytes(b'rounder'),
                               lambda: (root / 'pc' / 'rooms' / 'den-edges.glb').unlink()):
                    change()
                    made.append('|')
                    stuff.dress_room('den')
        both = 'den.glb den-edges.glb'
        self.assertEqual(' '.join(made), f'| {both} | | {both} | {both} | {both}')

    def test_grain_runs_along_a_leg(self):
        leg = self.stuff.np.array([[x, y, z] for x in (0, .04) for y in (0, .7) for z in (0, .03)], float)
        self.assertAlmostEqual(abs(self.stuff.frame(leg, None)[0] @ [0, 1, 0]), 1)
        lean = leg @ self.stuff.np.array([[.8, -.6, 0], [.6, .8, 0], [0, 0, 1]])
        self.assertAlmostEqual(abs(self.stuff.frame(lean, None)[0] @ [.6, .8, 0]), 1, 2)
        self.assertAlmostEqual(self.stuff.frame(leg, 0)[0] @ [1, 0, 0], 1)


class ProgramDefaults(unittest.TestCase):
    def test_default_paths_cover_macos_and_linux(self):
        import config
        blender = [p.replace('\\', '/') for p in config.default_paths('blender')]
        godot = [p.replace('\\', '/') for p in config.default_paths('godot')]
        adb = [p.replace('\\', '/') for p in config.default_paths('adb')]
        self.assertTrue(any(p.endswith('/Applications/Blender.app/Contents/MacOS/Blender') for p in blender))
        self.assertTrue(any(p.endswith('/Applications/Godot.app/Contents/MacOS/Godot') for p in godot))
        self.assertTrue(any(p.endswith('Library/Android/sdk/platform-tools/adb') for p in adb))
        self.assertTrue(any(p.endswith('Android/Sdk/platform-tools/adb') for p in adb))

    def test_windows_portable_editor_skips_the_console_wrapper(self):
        import config
        with tempfile.TemporaryDirectory() as folder, mock.patch.object(config.sys, 'platform', 'win32'), \
             mock.patch.object(config.Path, 'home', return_value=Path(folder)):
            tools = Path(folder) / 'Tools' / 'Godot'
            tools.mkdir(parents=True)
            editor = tools / 'Godot_v4.7.2-stable_win64.exe'
            wrapper = tools / 'Godot_v4.7.2-stable_win64_console.exe'
            editor.touch()
            wrapper.touch()
            options = config.default_paths('godot')
            self.assertIn(str(editor), options)
            self.assertNotIn(str(wrapper), options)

    def test_invalid_program_leaves_saved_paths_untouched(self):
        import setup
        args = mock.Mock(build_house='game', blender='absent/blender', godot='')
        with mock.patch.object(setup, 'select_source'), mock.patch.object(setup, 'load_local', return_value={}), \
             mock.patch.object(setup, 'save_local') as save, self.assertRaisesRegex(SystemExit, 'blender executable'):
            setup.build_house(args)
        save.assert_not_called()

    def test_optional_editor_can_be_cleared_for_a_room_build(self):
        import build
        import get_addons
        import setup
        args = mock.Mock(build_house='game', blender=setup.sys.executable, godot='')
        settings = {'godot': 'old/location', 'episodes': 'keep'}
        with mock.patch.object(setup, 'select_source'), mock.patch.object(setup, 'load_local', return_value=settings), \
             mock.patch.object(setup, 'save_local') as save, mock.patch.object(get_addons, 'install'), \
             mock.patch.object(build, 'main', return_value=0):
            self.assertEqual(setup.build_house(args), 0)
        saved = save.call_args.args[0]
        self.assertNotIn('godot', saved)
        self.assertEqual(saved['episodes'], 'keep')

    def test_setup_guess_uses_default_paths(self):
        import setup
        target = '/Applications/Godot.app/Contents/MacOS/Godot'
        with mock.patch.dict(setup.os.environ, {'GODOT': ''}), \
             mock.patch.object(setup.shutil, 'which', side_effect=lambda p: target if p.replace('\\', '/') == target else None):
            self.assertEqual(setup.guess('godot', ['godot', 'godot4']), target)

    def test_macos_app_bundle_resolves_to_binary(self):
        import setup
        tmp = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, tmp)
        binary = tmp / 'Blender.app' / 'Contents' / 'MacOS' / 'Blender'
        binary.parent.mkdir(parents=True)
        binary.write_bytes(b'bin')
        self.assertEqual(setup.resolve_executable('blender', str(tmp / 'Blender.app')), str(binary))


class ClipCuesAndTestShards(unittest.TestCase):
    def _valid_fp(self, seed: int = 100, count: int = 43) -> str:
        import base64
        import struct
        vals = [((seed + i * 2654435761) & 0xFFFFFFFF) for i in range(count)]
        return base64.b64encode(struct.pack(f'<{count}I', *vals)).decode()

    def _problems(self, data) -> list[str]:
        p = validate.Problems()
        validate.check_clips_data(p, data, 'rooms/tv-room/clips.json')
        return list(p)

    def test_valid_clips_json_passes(self):
        data = {'about': 'Show clips.', 'phone': [
            {'episode': 'S01E03', 'seconds': 17.0, 'fingerprint': self._valid_fp(1), 'note': 'Prank call'}
        ]}
        self.assertEqual(self._problems(data), [])

    def test_rejects_bad_episode_degenerate_length_empty_note_and_duplicates(self):
        import base64
        import struct
        fp = self._valid_fp(7)
        zeros = base64.b64encode(struct.pack('<43I', *([0] * 43))).decode()
        too_long = self._valid_fp(9, count=90)
        self.assertTrue(self._problems({'phone': [{'episode': '1x03', 'seconds': 10, 'fingerprint': fp, 'note': 'x'}]}))
        self.assertTrue(self._problems({'phone': [{'episode': 'S01E03', 'seconds': 10, 'fingerprint': fp, 'note': '  '}]}))
        self.assertTrue(self._problems({'phone': [{'episode': 'S01E03', 'seconds': 10, 'fingerprint': zeros, 'note': 'x'}]}))
        self.assertTrue(self._problems({'phone': [{'episode': 'S01E03', 'seconds': 10, 'fingerprint': too_long, 'note': 'x'}]}))
        self.assertTrue(self._problems({'phone': [
            {'episode': 'S01E03', 'seconds': 10, 'fingerprint': fp, 'note': 'first'},
            {'episode': 'S01E03', 'seconds': 12, 'fingerprint': fp, 'note': 'dup'},
        ]}))

    def test_voice_and_fade_are_checked(self):
        cue = {'episode': 'S01E03', 'seconds': 2.0, 'fingerprint': self._valid_fp(5), 'note': 'A short line'}
        self.assertEqual(self._problems({'till': [dict(cue, voice=True, fade=0.5)]}), [])
        for wrong in ({'voice': 'yes'}, {'fade': True}, {'fade': 0}, {'fade': 1.5}, {'loud': 3}):
            with self.subTest(wrong=wrong):
                self.assertEqual(len(self._problems({'till': [dict(cue, **wrong)]})), 1)

    def test_a_place_with_only_clips_is_checked(self):
        with tempfile.TemporaryDirectory() as tmp, mock.patch.object(validate, 'ROOMS', Path(tmp)), \
             mock.patch.object(validate, 'check_index'), mock.patch.object(validate, 'check_models'), \
             mock.patch('builtins.print') as printed:
            church = Path(tmp) / 'church'
            church.mkdir()
            cue = {'episode': 'S07E04', 'seconds': 9.0, 'fingerprint': self._valid_fp(6), 'note': 'A long hymn'}
            (church / 'clips.json').write_text(json.dumps({'organ': [cue]}), encoding='utf-8')
            for rooms in ([], ['church']):
                self.assertEqual(validate.main(rooms), 0)
            (church / 'clips.json').write_text(json.dumps({'organ': [dict(cue, note='')]}), encoding='utf-8')
            for rooms in ([], ['church']):
                self.assertEqual(validate.main(rooms), 1)
            self.assertIn('rooms/church/clips.json', str(printed.call_args_list))

    def test_find_start_ranked_and_stamp_invalidation(self):
        import media
        ep = [((i * 1103515245 + 12345) & 0xFFFFFFFF) for i in range(400)]
        cue_vals = [v ^ 0x00010001 for v in ep[120:163]]   # 2 bits flipped per word (~6.25% bit difference)
        sec, differ, _sec2, diff2 = media.find_start_ranked(cue_vals, ep)
        self.assertAlmostEqual(sec, 120 * media.STEP, places=4)
        self.assertLess(differ, 0.1)
        self.assertGreater(diff2, 0.3)

        tmp = Path(tempfile.mkdtemp())
        try:
            clip = tmp / '1.ogg'
            clip.write_bytes(b'ogg')
            item = {'episode': 'S01E03', 'seconds': 17.0, 'fingerprint': self._valid_fp(3)}
            self.assertFalse(media.clip_cache_fresh(clip, item))
            media.write_clip_stamp(clip, item)
            self.assertTrue(media.clip_cache_fresh(clip, item))
            for edited in (dict(item, seconds=19.5), dict(item, voice=True), dict(item, fade=0.05)):
                self.assertFalse(media.clip_cache_fresh(clip, edited))
        finally:
            shutil.rmtree(tmp)

    def test_partial_build_slice_filtering(self):
        import test_godot
        to_run, skipped = test_godot.runnable_slices({'kitchen', 'tv-room'})
        self.assertIn('core', to_run)
        self.assertIn('kitchen', to_run)
        self.assertIn('tv-room', to_run)
        self.assertNotIn('garage', to_run)
        self.assertNotIn('stairs', to_run)
        self.assertTrue(any(s.startswith('garage') for s in skipped))
        route = {'kitchen', 'kitchen-hallway', 'basement'}
        self.assertIn('kitchen-hallway', test_godot.runnable_slices(route)[0])
        for missing in ('kitchen', 'basement'):
            self.assertNotIn('kitchen-hallway', test_godot.runnable_slices(route - {missing})[0])


if __name__ == '__main__':
    unittest.main()
