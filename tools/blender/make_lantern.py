"""CC0 camping lantern and matching ceiling clip. Run with blender -b --python tools/blender/make_lantern.py."""
import math
from pathlib import Path
import sys

import bmesh
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from make_rumpus_models import clear_scene, finish_and_export, lathe_axis, lathe_z, make_mat, sweep_tube


def wire(bm, points, radius, paint=0):
    sweep_tube(bm, [Vector(p) for p in points], [radius] * len(points), sides=8, mat_idx=paint,
               ref_normal=Vector((0, 1, 0)))


def lantern():
    clear_scene()
    bm = bmesh.new()
    iron, red, brass, globe = range(4)
    paints = [make_mat('iron', '#343043'), make_mat('enamel', '#DE3829'),
              make_mat('brass', '#FFB43C'), make_mat('mantle', '#FFDE79')]

    # Rolled foot, fuel tank, wick adjuster and brass burner.
    lathe_z(bm, [(0, 0), (.085, 0), (.091, .005), (.091, .013), (0, .013)], sides=16)
    lathe_z(bm, [(0, .011), (.089, .011), (.089, .021), (.081, .047), (.062, .058),
                 (.052, .059), (0, .059)], sides=16, mat_idx=red)
    lathe_axis(bm, [(0, 0), (0, .009), (.012, .009), (.014, .015), (.023, .015), (.026, .012),
                    (.026, 0)], Vector((.054, -.054, .034)), Vector((1, -1, 0)), sides=12, mat_idx=brass)
    lathe_z(bm, [(0, .057), (.061, .057), (.066, .063), (.066, .071), (0, .071)], sides=16, mat_idx=brass)
    lathe_z(bm, [(0, .069), (.052, .069), (.063, .085), (.068, .108), (.066, .135),
                 (.054, .201), (.055, .212), (0, .212)], sides=16, mat_idx=globe)

    # Four stays and a guard hoop. The lighting shader projects the same shapes onto nearby wood.
    for i in range(4):
        a = (i + .5) * math.pi / 2
        wire(bm, [(r * math.cos(a), r * math.sin(a), z)
                  for r, z in [(.075, .040), (.080, .077), (.080, .175), (.075, .218)]], .0045)
    lathe_z(bm, [(.074, .114), (.080, .111), (.083, .114), (.080, .117), (.074, .114)],
            sides=20, mat_idx=brass)

    # Flared cap, dark vent and rain hat.
    lathe_z(bm, [(0, .207), (.084, .207), (.088, .211), (.088, .218), (.056, .230),
                 (.048, .240), (0, .240)], sides=16, mat_idx=red)
    lathe_z(bm, [(0, .238), (.044, .238), (.044, .256), (0, .256)], sides=16)
    lathe_z(bm, [(0, .254), (.054, .254), (.054, .260), (.032, .272), (.020, .274),
                 (0, .274)], sides=16, mat_idx=red)
    for side in (-1, 1):
        lathe_axis(bm, [(0, 0), (0, .012), (.024, .012), (.028, .009), (.028, 0)],
                   Vector((side * .078, 0, .215)), Vector((side, 0, 0)), sides=12, mat_idx=brass)
    arc = [math.pi * i / 16 for i in range(17)]
    wire(bm, [(.096, 0, .215)] + [(.096 * math.cos(a), 0, .283 + .090 * math.sin(a))
                                    for a in arc] + [(-.096, 0, .215)], .007)
    finish_and_export('camp_lantern', bm, paints)


def hanger():
    clear_scene()
    bm = bmesh.new()
    paints = [make_mat('iron', '#343043'), make_mat('brass', '#FFB43C')]
    # The little spring clip opens down so a hand can take the bail straight out.
    lathe_z(bm, [(0, .014), (.009, .014), (.009, .282), (0, .282)], sides=12)
    lathe_z(bm, [(0, .275), (.018, .275), (.020, .289), (.049, .299), (.055, .306),
                 (.055, .322), (0, .322)], sides=16, mat_idx=1)
    lathe_z(bm, [(0, .012), (.018, .012), (.018, .031), (.012, .043), (0, .043)], sides=12, mat_idx=1)
    for side in (-1, 1):
        wire(bm, [(0, side * .008, .019), (0, side * .014, .010), (0, side * .014, 0)], .004)
    finish_and_export('lantern_hanger', bm, paints)


if __name__ == '__main__':
    lantern()
    hanger()
