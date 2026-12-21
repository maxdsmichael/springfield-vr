"""Offline checks for the PC entry point and the generated street plan."""
import json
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

    def test_office_link(self):
        plant = json.loads((ROOMS/'plant'/'spec.json').read_text(encoding='utf8'))
        opening = next(op for op in plant['openings'] if op['wall'] == 'north')
        door = self.index['plant-office']['entry']
        self.assertEqual(plant['offset'][0]+opening['from']+opening['width']/2, door[0])
        self.assertAlmostEqual(self.index['plant']['rect'][1]-door[2], .12)
        self.assertEqual(plant['offset'][2], door[1])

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

    def test_town_media_and_runtime_are_separate(self):
        project = (ROOT/'godot'/'project.godot').read_text(encoding='utf8')
        self.assertIn('config/use_custom_user_dir=true', project)
        self.assertIn('config/custom_user_dir_name="SpringfieldTownPC"', project)
        self.assertEqual(media.pc_userdata_dir().name, 'SpringfieldTownPC')
        self.assertNotIn('app_userdata', media.pc_userdata_dir().parts)
        self.assertIn('openxr/enabled=false', project)
