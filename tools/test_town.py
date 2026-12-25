"""Offline checks for the PC entry point and the generated street plan."""
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

import play_town
import media
import town
from config import ROOT, ROOMS


class TownTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.plan = town.street_plan(ROOMS)
        cls.lots = cls.plan['lots']
        cls.index = {parcel['id']: parcel for parcel in cls.lots}

    def test_intro_guards(self):
        with TemporaryDirectory() as folder:
            dest = Path(folder)
            with patch.object(media, 'pc_userdata_dir', return_value=dest), \
                    patch.object(media, 'episode_files', return_value={'S03E03': Path('example.mkv')}), \
                    patch.object(media, 'fingerprint', return_value=[]):
                with self.assertRaisesRegex(SystemExit, 'film speed'):
                    media.intro([])
                self.assertFalse((dest / 'opening').exists())
                old = dest / 'opening' / 'intro.ogg'
                old.parent.mkdir()
                old.write_bytes(b'personal recording')
                with self.assertRaisesRegex(SystemExit, 'already exists'):
                    media.intro([])
                self.assertEqual(old.read_bytes(), b'personal recording')

    def test_footprints(self):
        self.assertEqual(len(self.index), len(self.lots))
        self.assertEqual(len(self.lots), 260)
        all_blocks = {town.block(x,z) for x in range(len(town.XS)-1)
                      for z in range(len(town.ZS)-1)}
        self.assertEqual(len(all_blocks), 42)
        self.assertEqual(all_blocks - {lot['block'] for lot in self.lots}, {'C4','G5'})
        for i, lot in enumerate(self.lots):
            x, z, w, d = lot['rect']
            self.assertAlmostEqual(lot['roof_area'], w*d)
            for other in self.lots[:i]:
                a, b, width, depth = other['rect']
                self.assertTrue(x+w <= a or a+width <= x or z+d <= b or b+depth <= z,
                                (lot['id'], other['id']))

    def test_roof_runs(self):
        for lot in self.lots:
            if lot['id'] == 'home':
                continue  # 742 has its own physical gutters and sump.
            self.assertAlmostEqual(lot['outlet'][0], lot['grate'][0])
            self.assertGreater(abs(lot['outlet'][0] - lot['entry'][0]), 1.5)
            self.assertAlmostEqual(abs(lot['street'] - lot['grate'][2]), 3.28)
            self.assertIn(lot['street'], self.plan['roads']['zs'])

    def test_walnut_storefronts(self):
        bar = self.index['moes']
        shop = self.index['king-toots']
        self.assertNotIn('row-16', self.index)
        x, z, w, d = bar['rect']
        tavern = json.loads((ROOMS/'moes'/'spec.json').read_text(encoding='utf8'))
        store = json.loads((ROOMS/'king-toots'/'spec.json').read_text(encoding='utf8'))
        # The two outer wall faces touch. Neither shop has a side entrance.
        self.assertAlmostEqual(shop['rect'][0] - (x+w), tavern['wall_thickness'] + store['wall_thickness'])
        self.assertAlmostEqual(z+d, shop['entry'][2])
        town.turn_tavern(tavern)
        for lot, spec in ((bar, tavern), (shop, store)):
            self.assertTrue(lot['special'])
            street, = [op for op in spec['openings'] if op.get('open') and op['wall'] != 'north']
            self.assertEqual(street['wall'], 'south')
            self.assertAlmostEqual(lot['entry'][0], lot['rect'][0]+street['from']+street['width']/2)
            self.assertAlmostEqual(lot['entry'][2], z+d)
        rear, = [op for op in tavern['openings'] if op['wall'] == 'north']
        self.assertEqual(rear['name'], 'rest rooms')
        self.assertAlmostEqual(x+rear['from']+rear['width']/2, bar['entry'][0])
        self.assertEqual(sum(op['wall'] == 'west' for op in tavern['openings']), 3)

    def test_office_link(self):
        plant = json.loads((ROOMS/'plant'/'spec.json').read_text(encoding='utf8'))
        opening = next(op for op in plant['openings'] if op['wall'] == 'north')
        door = self.index['plant-office']['entry']
        self.assertEqual(plant['offset'][0]+opening['from']+opening['width']/2, door[0])
        self.assertAlmostEqual(self.index['plant']['rect'][1]-door[2], .12)
        self.assertEqual(plant['offset'][2], door[1])

    def test_commons_link(self):
        # One doorway through two walls: the same place, width and height on both sides.
        ways = {}
        for room, wall in (('school', 'east'), ('school-commons', 'west')):
            spec = json.loads((ROOMS/room/'spec.json').read_text(encoding='utf8'))
            opening = next(op for op in spec['openings'] if op['wall'] == wall and op.get('open'))
            south = spec['offset'][1] + opening['from']
            ways[room] = [round(n, 6) for n in (south, opening['width'], opening['height'], spec['offset'][2])]
        self.assertEqual(ways['school'], ways['school-commons'])
        x, _, width, _ = self.index['school']['rect']
        self.assertAlmostEqual(self.index['school-commons']['rect'][0] - (x+width), .12)

    def test_classroom_from_a_pupils_seat(self):
        school = json.loads((ROOMS/'school'/'spec.json').read_text(encoding='utf8'))
        boxes = {part['name']: part['box'] for part in school['boxes']}
        props = {part['name']: part for part in school['props']}
        # Every pupil faces west. Left is south (the yard), right is north (the cubbies).
        self.assertLess(boxes['chalkboard slate'][1][0], boxes['teacher desk top'][0][0])
        for i in range(1, 10):
            seat = boxes[f'student bench {i} seat']
            desk = boxes[f'student desk {i} top']
            self.assertLess(desk[1][0], seat[0][0])
            self.assertAlmostEqual(desk[0][1] + desk[1][1], seat[0][1] + seat[1][1])
            self.assertLess(boxes['teacher desk top'][1][0], desk[0][0])
            self.assertLess(seat[1][0], boxes['classroom rear wall'][0][0])
        front = boxes['chalkboard slate'][0][0]
        hall = boxes['classroom north wall upper'][0][1]
        windows = [op for op in school['openings'] if op['type'] == 'window']
        self.assertEqual(sum(op['wall'] == 'south' and op['from'] > front for op in windows), 3)
        self.assertFalse(any(op['wall'] == 'east' and op['from'] < hall for op in windows))
        door = props['classroom front door']['add'][0]
        self.assertIn('hinge', door)
        self.assertAlmostEqual(door['box'][1][1], hall, delta=.01)
        self.assertAlmostEqual(props['classroom wall clock']['at']['y'], hall, delta=.03)
        for part in school['boxes']:
            lo, hi = part['box']
            if part.get('wall') and hi[0] > front and lo[1] <= hall < hi[1]:
                self.assertNotEqual(part.get('surface'), 'glass', part['name'])

    def test_separate_destinations(self):
        house = json.loads((ROOT/'house.json').read_text(encoding='utf8'))
        self.assertFalse(set(house['rooms']) & set(town.PLACES))
        self.assertEqual({lot['id'] for lot in self.lots if lot['special']}, set(town.NAMES))
        for vr in (False, True):
            with patch.object(play_town, 'godot', return_value='godot'):
                args = play_town.command(vr)
            self.assertIn('res://town/main.tscn', args)
            self.assertEqual(args[args.index('--xr-mode')+1], 'on' if vr else 'off')
            self.assertIn('--pc-detail', args)
            self.assertEqual('--require-xr' in args, vr)
            self.assertNotIn('--perf-log', args)
            self.assertNotIn('--christmas', args)
            with patch.object(play_town, 'godot', return_value='godot'):
                holiday = play_town.command(vr, christmas=True)
            self.assertIn('--christmas', holiday[holiday.index('--') + 1:])
            self.assertEqual('--require-xr' in holiday, vr)

    def test_store_fixtures_do_not_share_space(self):
        # The room build only tests loose things. The store has a lot of fixed ones.
        spec = json.loads((ROOMS/'kwik'/'spec.json').read_text(encoding='utf8'))
        solid = {b['name']: b['box'] for b in spec['boxes'] + spec['cupboards']
                 if not b.get('decoration') and 'skirting' not in b['name']}
        for prop in spec['props']:
            fit, at = prop.get('fit', {}), prop['at']
            if prop['tag'] == 'fixed' and set(fit) == set('xyz') and prop.get('solid', True):
                wide, deep = (fit['y'], fit['x']) if prop.get('rot', 0) % 180 else (fit['x'], fit['y'])
                low = at['z']['bottom'] if 'z' in at else 0
                solid[prop['name']] = [[at['x']-wide/2, at['y']-deep/2, low], [at['x']+wide/2, at['y']+deep/2, low+fit['z']]]
        # garden.gd draws the beer case itself, in front of its plinth and lining.
        solid['cold beer case'] = [[13.05, 5.04, 0], [13.98, 8.99, 2.57]]
        def piece(name):   # parts of one fitting are joined on purpose
            return ' '.join(name.split()[:2])
        clash = [(a, b) for a, p in solid.items() for b, q in solid.items() if a < b and piece(a) != piece(b)
                 and all(min(p[1][i], q[1][i]) - max(p[0][i], q[0][i]) > .004 for i in range(3))]
        self.assertEqual(clash, [])

    def test_town_media_and_runtime_are_separate(self):
        project = (ROOT/'godot'/'project.godot').read_text(encoding='utf8')
        self.assertIn('config/use_custom_user_dir=true', project)
        self.assertIn('config/custom_user_dir_name="SpringfieldTownPC"', project)
        self.assertEqual(media.pc_userdata_dir().name, 'SpringfieldTownPC')
        self.assertNotIn('app_userdata', media.pc_userdata_dir().parts)
        self.assertIn('openxr/enabled=false', project)
