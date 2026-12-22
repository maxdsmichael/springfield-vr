"""The sweeps in tools/check_sweeps.py, tried on a few boxes whose faults are known."""
import contextlib
import io
import json
import struct
import sys
import tempfile
import unittest
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import check_sweeps as cs  # noqa: E402

FACES = {  # each side of a box as four corners (0/1 = low/high on x, y, z), wound to face outwards
    '-x': [(0, 0, 0), (0, 0, 1), (0, 1, 1), (0, 1, 0)], '+x': [(1, 0, 0), (1, 1, 0), (1, 1, 1), (1, 0, 1)],
    '-y': [(0, 0, 0), (1, 0, 0), (1, 0, 1), (0, 0, 1)], '+y': [(0, 1, 0), (0, 1, 1), (1, 1, 1), (1, 1, 0)],
    '-z': [(0, 0, 0), (0, 1, 0), (1, 1, 0), (1, 0, 0)], '+z': [(0, 0, 1), (1, 0, 1), (1, 1, 1), (0, 1, 1)],
}


def box(name: str, lo, hi, without=(), colour: int = 0, parent=None, **extras) -> cs.Part:
    """A box from lo to hi (y up, as the app has it), less the sides named in `without`."""
    lo, hi = np.array(lo, float), np.array(hi, float)
    v, t = [], []
    for side, corners in FACES.items():
        if side in without:
            continue
        n = len(v)
        v += [lo + (hi - lo) * np.array(c) for c in corners]
        t += [(n, n + 1, n + 2), (n, n + 2, n + 3)]
    extras = {'kind': 'prop', 'tag': 'fixed', **extras}
    return cs.Part(name, v, t, extras, parent, colour=np.full(len(t), colour))


def wall(colour: int = 9) -> cs.Part:
    """A wall at x = 0, looking into the room (+x), with the room's floor under it."""
    return box('wall west', (-0.1, 0, -2), (0, 2.4, 2), colour=colour, kind='wall')


def found(findings: list, sweep: str, word: str) -> list:
    return [f for f in findings if f['sweep'] == sweep and word in f['what']]


def floor() -> cs.Part:
    return box('floor', (-1, -0.1, -2), (3, 0, 2), kind='floor')


def bake(folder: str, ink: list | None, lines: list) -> Path:
    """What the build leaves beside a room: ink.glb with an "Ink <name>" for each name in `ink`, and lines files."""
    if ink is not None:
        text = json.dumps({'nodes': [{'name': 'Ink'}] + [{'name': 'Ink ' + n} for n in ink]}).encode()
        (Path(folder) / 'ink.glb').write_bytes(b'glTF' + struct.pack('<III', 2, 20 + len(text), len(text)) + b'JSON' + text)
    for name in lines:
        for end in ('pos', 'other', 'idx'):
            (Path(folder) / ('lines_%s_%s.bin' % (name, end))).write_bytes(b'')
    return Path(folder)


class Surface(unittest.TestCase):
    def test_a_plate_flush_in_a_wall_flickers(self):
        plate = box('plate', (-0.02, 1.0, 0.0), (0, 1.2, 0.2), colour=1)   # its front in the wall's own plane
        hits = found(cs.sweep_surface('test', cs.Room([wall(), plate])), 'surface', 'same plane')
        self.assertEqual(len(hits), 1, hits)
        self.assertAlmostEqual(hits[0]['numbers']['shared_m2'], 0.04, places=3)

    def test_the_same_colour_does_not_flicker(self):
        plate = box('plate', (-0.02, 1.0, 0.0), (0, 1.2, 0.2), colour=9)
        self.assertEqual(found(cs.sweep_surface('test', cs.Room([wall(), plate])), 'surface', 'same plane'), [])

    def test_a_shut_box_against_a_wall_is_fine(self):
        cupboard = box('cupboard', (0, 0.5, 0), (0.3, 1.0, 0.5), colour=1)   # back to back with the wall, both hidden
        self.assertEqual(cs.sweep_surface('test', cs.Room([wall(), cupboard])), [])

    def test_a_channel_with_its_back_on_the_wall(self):
        # The front hall's peg rail: a box with no front, so its back, lying in the wall's plane, shows.
        rail = box('rail', (0, 1.6, 0), (0.025, 1.7, 1.0), without=('+x',), colour=1)
        got = cs.sweep_surface('test', cs.Room([wall(), rail]))
        self.assertEqual(len(found(got, 'surface', 'back to back')), 1, got)
        self.assertEqual(len(found(got, 'surface', 'open at the back')), 1, got)

    def test_a_box_with_no_back_standing_free(self):
        open_box = box('crate', (1, 0, 0), (1.4, 0.4, 0.4), without=('-x',), colour=1)
        floor = box('floor', (-1, -0.1, -2), (3, 0, 2), kind='floor')
        got = found(cs.sweep_surface('test', cs.Room([floor, open_box])), 'surface', 'open at the back')
        self.assertEqual(len(got), 1, got)
        shut = box('crate', (1, 0, 0), (1.4, 0.4, 0.4), colour=1)
        self.assertEqual(cs.sweep_surface('test', cs.Room([floor, shut])), [])

    def test_one_sided_and_open_is_see_through(self):
        open_box = box('crate', (1, 0, 0), (1.4, 0.4, 0.4), without=('-x',), colour=1, closed=True)
        got = found(cs.sweep_surface('test', cs.Room([open_box])), 'surface', 'see-through from behind')
        self.assertEqual(len(got), 1, got)

    def test_a_sheet_standing_off_a_wall_is_paper_thin(self):
        only = ('-x', '-y', '+y', '-z', '+z')   # one face left: a sheet with no thickness
        sheet = box('cutout', (0.25, 0, 0.5), (0.25, 1.0, 1.0), without=only, colour=3)   # 25 cm out: you can lean and look behind it
        self.assertEqual(len(found(cs.sweep_surface('test', cs.Room([wall(), floor(), sheet])), 'surface', 'paper-thin')), 1)
        saw = box('saw', (0.02, 1.5, 0.5), (0.02, 1.6, 0.9), without=only, colour=3)   # hung 2 cm off: seen edge on, it is not there
        self.assertEqual(len(found(cs.sweep_surface('test', cs.Room([wall(), floor(), saw])), 'surface', 'paper-thin')), 1)
        label = box('label', (0.002, 1.5, 0.5), (0.002, 1.6, 0.9), without=only, colour=3)   # lying on the wall, as a label does
        self.assertEqual(cs.sweep_surface('test', cs.Room([wall(), floor(), label])), [])

    def test_a_thing_you_carry_is_looked_at_from_all_sides(self):
        # Its open back is against the wall. Fixed there, nobody sees in. Taken off the wall, anybody does.
        fixed = box('case', (0, 1, 0), (0.2, 1.3, 0.4), without=('-x',), colour=1)
        self.assertEqual(found(cs.sweep_surface('test', cs.Room([wall(), fixed])), 'surface', 'open at the back'), [])
        carried = box('case', (0, 1, 0), (0.2, 1.3, 0.4), without=('-x',), colour=1, tag='grabbable')
        self.assertEqual(len(found(cs.sweep_surface('test', cs.Room([wall(), carried])), 'surface', 'open at the back')), 1)

    def test_a_hollow_door_shows_when_open(self):
        # Shut, the door's open back is against its cupboard. Swung open, anyone can see into it.
        carcass = box('cupboard', (0, 0, 0), (0.5, 0.6, 0.4), colour=1)
        door = box('cupboard door 1', (0, 0, 0.4), (0.5, 0.6, 0.42), without=('-z',), colour=2, tag='moves',
                   hinge=[0, -0.4, 0.6, 0, -0.4, 0], swing=[0, 100])   # Blender's axes: the line x = 0, y = -0.4 (z = 0.4 here), top to bottom
        got = found(cs.sweep_surface('test', cs.Room([carcass, door])), 'surface', 'when open')
        self.assertEqual(len(got), 1, got)


class Travel(unittest.TestCase):
    def door(self):
        # Hinged on the line x = 0, z = 0.42, swinging out towards +z.
        return box('cupboard door 1', (0, 0, 0.4), (0.5, 0.6, 0.42), colour=2, tag='moves', hinge=[0, -0.42, 0.6, 0, -0.42, 0], swing=[0, 100])

    def test_a_door_swings_clear(self):
        carcass = box('cupboard', (0, 0, 0), (0.5, 0.6, 0.4), colour=1)
        self.assertEqual(cs.sweep_travel('test', cs.Room([carcass, self.door()])), [])

    def test_a_door_swings_through_a_thing_in_its_way(self):
        carcass = box('cupboard', (0, 0, 0), (0.5, 0.6, 0.4), colour=1)
        post = box('post', (0.1, 0, 0.6), (0.2, 0.6, 0.7), colour=3)
        got = cs.sweep_travel('test', cs.Room([carcass, self.door(), post]))
        self.assertEqual([f['numbers']['through'] for f in got], ['post'], got)
        self.assertGreater(got[0]['numbers']['depth_m'], cs.SKIN)

    def test_a_door_swings_through_a_knob_smaller_than_the_gaps_between_its_points(self):
        carcass = box('cupboard', (0, 0, 0), (0.5, 0.6, 0.4), colour=1)
        for x, y, z in ((0.3, 0.31, 0.6), (0.11, 0.07, 0.55), (0.2, 0.44, 0.75), (0.07, 0.2, 0.83)):   # all inside the quarter turn it sweeps
            knob = box('knob', (x, y, z), (x + 0.015, y + 0.015, z + 0.015), colour=3)
            got = cs.sweep_travel('test', cs.Room([carcass, self.door(), knob]))
            self.assertEqual([f['numbers']['through'] for f in got], ['knob'], (x, y, z))
        beside = box('knob', (0.3, 0.31, 1.0), (0.315, 0.325, 1.015), colour=3)   # past the door's reach
        self.assertEqual(cs.sweep_travel('test', cs.Room([carcass, self.door(), beside])), [])

    def test_a_tall_door_swings_through_a_small_thing(self):
        door = box('hall door', (0, 0, 0), (0.8, 2.0, 0.04), colour=2, tag='moves', hinge=[0, -0.04, 2.0, 0, -0.04, 0], swing=[0, 90])
        vase = box('vase', (0.3, 0.93, 0.3), (0.35, 0.98, 0.35), colour=3)
        self.assertEqual([f['numbers']['through'] for f in cs.sweep_travel('test', cs.Room([door, vase]))], ['vase'])

    def test_a_door_whose_lining_is_sunk_in_its_cabinet(self):
        # A fridge door: its lining sits inside the cabinet when shut, in front of a shelf. Coming out is not passing through.
        cabinet = box('fridge', (0, 0, 0), (0.5, 0.6, 0.4), without=('+z',), colour=1)
        shelf = box('fridge shelf', (0, 0.3, 0), (0.5, 0.32, 0.3), colour=4, parent=cabinet, kind='part')
        door = self.door()
        lining = box('door lining', (0.1, 0.1, 0.3), (0.4, 0.5, 0.4), colour=3, parent=door, kind='part')
        self.assertEqual(cs.sweep_travel('test', cs.Room([cabinet, shelf, door, lining])), [])
        long_shelf = box('fridge shelf', (0, 0.3, 0), (0.5, 0.32, 0.38), colour=4, parent=cabinet, kind='part')   # this one the lining cuts through
        got = cs.sweep_travel('test', cs.Room([cabinet, long_shelf, door, lining]))
        self.assertEqual([f['numbers']['through'] for f in got], ['fridge shelf'], got)

    def test_two_doors_that_meet_when_both_are_open(self):
        # Side by side, hinged on the same post, each fine alone: wide open they stand in the same place.
        left = box('left door 1', (-0.5, 0, 0.4), (0, 0.6, 0.42), colour=2, tag='moves', hinge=[0, -0.42, 0, 0, -0.42, 0.6], swing=[0, 90])
        right = self.door()
        got = cs.sweep_travel('test', cs.Room([left, right]))
        self.assertEqual(len(got), 1, got)
        self.assertIn('wide open', got[0]['what'])

    def test_a_drawer_pulled_through_a_thing(self):
        drawer = box('drawer', (0, 0.3, 0), (0.4, 0.4, 0.4), colour=1, tag='moves', slide=[0, -1, 0, 0.3, 0.0])   # out towards +z
        stool = box('stool', (0.1, 0.25, 0.5), (0.3, 0.45, 0.6), colour=2)
        got = cs.sweep_travel('test', cs.Room([drawer, stool]))
        self.assertEqual([f['numbers']['through'] for f in got], ['stool'], got)


class Attached(unittest.TestCase):
    def test_a_peg_short_of_its_board_floats(self):
        board = box('pegboard', (0, 1, 0), (0.02, 2, 1), colour=1)   # on the wall
        peg = box('peg', (0.025, 1.5, 0.5), (0.085, 1.51, 0.51), colour=2)   # 5 mm short
        got = found(cs.sweep_attached('test', cs.Room([wall(), board, peg])), 'attached', 'floats')
        self.assertEqual([f['part'] for f in got], ['peg'], got)
        self.assertAlmostEqual(got[0]['numbers']['gap_m'], 0.005, places=3)

    def test_a_peg_in_its_board_is_fine(self):
        board = box('pegboard', (0, 1, 0), (0.02, 2, 1), colour=1)
        touching = box('peg', (0.02, 1.5, 0.5), (0.08, 1.51, 0.51), colour=2)
        pushed_in = box('peg 2', (0.01, 1.7, 0.5), (0.08, 1.71, 0.51), colour=2)   # its end is inside the board
        self.assertEqual(cs.sweep_attached('test', cs.Room([wall(), board, touching, pushed_in])), [])

    def test_a_group_that_only_holds_on_to_itself_floats(self):
        # A wall light in two parts that touch each other, both 30 mm off the wall.
        plate = box('light plate', (0.03, 1.5, 0.5), (0.04, 1.6, 0.6), colour=1)
        shade = box('light shade', (0.04, 1.5, 0.5), (0.12, 1.6, 0.6), colour=2)
        got = cs.sweep_attached('test', cs.Room([wall(), floor(), plate, shade]))
        self.assertEqual([(f['part'], f['numbers']['together_with']) for f in got], [('light plate', ['light shade'])], got)
        self.assertAlmostEqual(got[0]['numbers']['gap_m'], 0.03, places=3)
        on_the_wall = box('light plate', (0, 1.5, 0.5), (0.04, 1.6, 0.6), colour=1)
        self.assertEqual(cs.sweep_attached('test', cs.Room([wall(), floor(), on_the_wall, shade])), [])

    def test_a_thing_hanging_on_a_hook_that_is_short_of_its_board(self):
        board = box('pegboard', (0, 1, 0), (0.02, 2, 1), colour=1)
        hook = box('hook', (0.03, 1.5, 0.5), (0.09, 1.51, 0.51), colour=2)   # 10 mm short
        tape = box('tape measure', (0.05, 1.44, 0.47), (0.08, 1.5, 0.53), colour=3, tag='grabbable')   # hangs on the hook
        got = cs.sweep_attached('test', cs.Room([wall(), floor(), board, hook, tape]))
        self.assertEqual([(f['part'], f['numbers']['nearest_fixed']) for f in got], [('hook', 'pegboard')], got)

    def test_a_door_in_its_frame_is_not_floating(self):
        # 3 mm clear of its lining all round and 10 mm off the floor, as the build hangs them; its knob rides on it.
        ground = box('floor', (-1, -0.1, -2), (3, 0, 2), kind='floor')
        post = box('door lining', (0.5, 0, 0.9), (0.6, 2.1, 0.997), colour=1)
        door = box('hall door', (0.52, 0.01, 1.0), (0.56, 2.0, 1.8), colour=2, tag='moves', hinge=[0.52, -1.0, 0, 0.52, -1.0, 2.0], swing=[0, 90])
        knob = box('hall door knob', (0.56, 1.0, 1.7), (0.6, 1.05, 1.75), colour=3, parent=door, kind='part')
        self.assertEqual(cs.sweep_attached('test', cs.Room([ground, post, door, knob])), [])
        shelf = box('shelf', (0.52, 0.01, 1.0), (0.56, 2.0, 1.8), colour=2)   # the same slab with no hinge is just floating
        self.assertEqual([f['part'] for f in cs.sweep_attached('test', cs.Room([ground, post, shelf]))], ['shelf'])

    def test_a_cord_must_join_at_both_ends(self):
        tv = box('tv', (0, 0, 0), (0.5, 0.5, 0.5), colour=1)   # against the wall, as is the socket's far end
        socket = box('socket', (2.0, 0, 0), (2.02, 0.1, 0.1), colour=3)
        floor = box('floor', (-1, -0.1, -2), (3, 0, 2), kind='floor')
        cord = box('tv cord', (0.5, 0.05, 0.05), (1.5, 0.06, 0.06), colour=2)   # leaves the TV, stops half a metre short
        got = found(cs.sweep_attached('test', cs.Room([wall(), floor, tv, socket, cord])), 'attached', 'one end joins nothing')
        self.assertEqual([f['part'] for f in got], ['tv cord'], got)
        whole = box('tv cord', (0.5, 0.05, 0.05), (2.0, 0.06, 0.06), colour=2)
        self.assertEqual(cs.sweep_attached('test', cs.Room([wall(), floor, tv, socket, whole])), [])


class OutlineAndSmall(unittest.TestCase):
    def lid(self) -> cs.Part:
        return box('lid', (0, 0, 0), (0.3, 0.02, 0.3), tag='moves', hinge=[0, 0, 0, 1, 0, 0], swing=[0, 90])

    def test_a_part_that_moves_with_no_outline_of_its_own(self):
        with tempfile.TemporaryDirectory() as folder:
            got = cs.sweep_outline('test', [self.lid()], bake(folder, [], []))
            self.assertEqual(len(found(got, 'outline', 'has no outline of its own')), 1, got)
            self.assertEqual(cs.sweep_outline('test', [self.lid()], bake(folder, ['lid'], ['lid'])), [])

    def test_a_moving_part_with_an_ink_hull_but_no_lines(self):
        with tempfile.TemporaryDirectory() as folder:
            got = cs.sweep_outline('test', [self.lid()], bake(folder, ['lid'], []))
            self.assertEqual(len(found(got, 'outline', 'no lines were baked')), 1, got)

    def test_what_rides_on_a_moving_part_however_far_up(self):
        # A knob on a pane on a door of a cabinet. The bake gives each its own outline; if it had not, each would be named.
        cabinet = box('cabinet', (0, 0, 0), (0.5, 0.6, 0.4))
        door = box('cabinet door 1', (0, 0, 0.4), (0.5, 0.6, 0.42), tag='moves', parent=cabinet, kind='part', hinge=[0, -0.42, 0.6, 0, -0.42, 0], swing=[0, 100])
        pane = box('pane', (0.1, 0.1, 0.42), (0.4, 0.5, 0.425), parent=door, kind='part')
        knob = box('pane knob', (0.2, 0.3, 0.425), (0.22, 0.32, 0.44), parent=pane, kind='part')
        parts = [cabinet, door, pane, knob]
        moving = ['cabinet door 1', 'pane', 'pane knob']
        with tempfile.TemporaryDirectory() as folder:
            self.assertEqual(cs.sweep_outline('test', parts, bake(folder, moving, moving)), [])
            self.assertEqual(cs.sweep_outline('test', parts, bake(folder, moving + ['cabinet'], moving + ['cabinet'])), [])   # a fixed prop may have its own too
        with tempfile.TemporaryDirectory() as folder:
            got = cs.sweep_outline('test', parts, bake(folder, moving[:2], moving[:2]))
            self.assertEqual([(f['part'], f['numbers']['reason']) for f in got], [('pane knob', 'rides on cabinet door 1')], got)

    def test_an_outline_left_over_for_a_part_that_is_gone(self):
        with tempfile.TemporaryDirectory() as folder:
            got = cs.sweep_outline('test', [self.lid()], bake(folder, ['lid', 'old lid'], ['lid']))
            self.assertEqual([f['part'] for f in got], ['old lid'], got)

    def test_small_things_a_hand_takes(self):
        knob = box('knob', (0, 1, 0), (0.03, 1.03, 0.03), tag='grabbable')
        chair = box('chair', (1, 0, 0), (1.5, 0.9, 0.5), tag='grabbable')
        got = cs.sweep_small('test', [knob, chair])
        self.assertEqual([f['part'] for f in got], ['knob'], got)

    def test_a_button_smaller_than_its_hit_area(self):
        button = box('moving button', (0, 1, 0), (0.01, 1.02, 0.02), tag='moves', button=[-1.0, 0.0, 0.0, 0.006])
        got = found(cs.sweep_small('test', [button]), 'small', 'hit area is bigger')
        self.assertEqual(len(got), 1, got)
        self.assertAlmostEqual(got[0]['numbers']['press_radius_m'], 0.02)

    def test_a_mistyped_sweep_is_refused(self):
        with self.assertRaises(SystemExit), contextlib.redirect_stderr(io.StringIO()) as said:
            cs.main(['--sweep', 'travle'])
        self.assertIn('no such sweep: travle', said.getvalue())


class FurnishedClearance(unittest.TestCase):
    """Check real meshes where available. Leave every finding in the standalone sweep report."""

    def test_yard_paving_has_one_top_line_per_edge(self):
        yards = [room for room in ('front-porch', 'back-yard') if (cs.GENERATED / room / 'lines_pos.bin').exists()]
        if not yards:
            self.skipTest('build a yard to check its paving outlines')
        for room in yards:
            spec = json.loads((cs.ROOT / 'rooms' / room / 'spec.json').read_text(encoding='utf-8'))
            ox, oy, oz = spec['offset']
            rims = {}
            for b in spec['boxes']:
                (x, y, z), (right, far, top) = b['box']
                if b.get('surface') != 'concrete' or z != 0 or top > 0.04 or b.get('tag', 'fixed') != 'fixed':
                    continue
                corners = [(x, -y), (x, -far), (right, -far), (right, -y)]
                for a, end in zip(corners, corners[1:] + corners[:1]):
                    pair = tuple(sorted((a, end)))
                    rims[pair] = max(top, rims.get(pair, 0.0))
            self.assertTrue(rims)
            # Four strip vertices in Godot space, two copies at each end.
            found = {pair: [] for pair in rims}
            data = (cs.GENERATED / room / 'lines_pos.bin').read_bytes()
            for quad in struct.iter_unpack('<12f', data):
                x, h, z, _, _, _, xx, hh, zz = quad[:9]
                a, end = (round(x - ox, 4), round(z + oy, 4)), (round(xx - ox, 4), round(zz + oy, 4))
                pair = tuple(sorted((a, end)))
                if pair in rims and max(h, hh) < oz + 0.05:
                    found[pair].append((round(h - oz, 4), round(hh - oz, 4)))
            for pair, height in rims.items():
                with self.subTest(room=room, edge=pair):
                    self.assertEqual(found[pair], [(height, height)])

    def test_moving_parts_clear_the_room(self):
        built = sorted(cs.GENERATED.glob('*/room.glb'))
        if not built:
            self.skipTest('build the rooms to check their moving parts')
        # These parts are coupled. Godot tests their permitted joint positions
        # in the room tests, while a mesh sweep moves them independently.
        paired = {
            'kitchen': [('oven door', 'oven rack 1'), ('oven door', 'oven rack 2'),
                        ('dishwasher door', 'dishwasher rack upper'), ('dishwasher door', 'dishwasher rack lower')],
            # The liftgate only opens under the fully raised shutter. The
            # garage test sweeps both motions, including each section's rib.
            'garage': [('car liftgate', 'garage door section ' + section)
                       for section in ('2', '2 rib', '3', '3 rib', '4')],
            'school-commons': [('oven door', 'oven rack 1'), ('oven door', 'oven rack 2'),
                               ('dishwasher door', 'dishwasher rack upper'), ('dishwasher door', 'dishwasher rack lower'),
                               ('toilet lid', 'toilet seat')],
            **{room: [('toilet lid', 'toilet seat')] for room in ('bathroom', 'half-bath', 'parents-bathroom')},
        }
        for path in built:
            room = path.parent.name
            with self.subTest(room=room):
                issues = []
                for hit in cs.sweep_room(room, only=('travel',)):
                    facts = hit['numbers']
                    moving = facts.get('with_part', '')
                    other = facts.get('through', '').removesuffix(' wide open')
                    # The vice spindle slides into its mounting in the workbench.
                    if (room, moving, other) == ('garage', 'vice screw', 'workbench'):
                        continue
                    if any({moving, other} == {'moving ' + a, 'moving ' + b} for a, b in paired.get(room, [])):
                        continue
                    issues.append(hit['part'] + ' ' + hit['what'])
                self.assertEqual(issues, [])


if __name__ == '__main__':
    unittest.main()
