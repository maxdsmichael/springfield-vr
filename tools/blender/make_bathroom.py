"""Original CC0 bathroom fittings. Run blender -b --python tools/blender/make_bathroom.py."""
import math
import sys
from pathlib import Path

import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).parent))
from make_dining import save
from make_hall import disc, panel
from make_hero_models import add_box, lathe, sweep_tube


def band(bm, lower, upper, colour):
    for i in range(len(lower)):
        bm.faces.new((lower[i-1], lower[i], upper[i], upper[i-1])).material_index = colour


def vanity():
    bm = bmesh.new()
    # A single porcelain casting. Follow the rolled edge of the counter into
    # the oval bowl so hands, the water and the strainer all fit the hollow.
    angles = [i * math.tau / 40 for i in range(40)]

    def deck(inset, z):
        def corner(t, half):
            return math.copysign(half - .036, t) + (.036 - inset) * t
        return [bm.verts.new((corner(math.cos(a), .27), corner(math.sin(a), .57), z))
                for a in angles]

    def oval(x, y, z):
        return [bm.verts.new((-.04 + x * math.cos(a), y * math.sin(a), z)) for a in angles]

    previous = deck(.012, 0)
    bm.faces.new(previous).material_index = 1
    for ring, colour in [(deck(.012, .096), 1), (deck(0, .104), 0), (deck(0, .137), 0),
                         (deck(.005, .146), 0), (deck(.014, .15), 0),
                         (oval(.191, .245, .15), 0), (oval(.176, .23, .155), 0),
                         (oval(.165, .218, .15), 0), (oval(.155, .209, .062), 1),
                         (oval(.142, .195, .039), 1), (oval(.116, .165, .025), 1)]:
        band(bm, previous, ring, colour)
        previous = ring
    bm.faces.new(previous).material_index = 1
    # The outlet is above the bowl, clear of the rotating handles on either side.
    lathe(bm, [(0, .149), (.041, .149), (.041, .158), (.026, .169), (0, .169)],
          Vector((.185, 0, 0)), sides=16, mat_idx=2)
    curve = [(.185, .164), (.185, .245), (.179, .272), (.161, .289), (.135, .294),
             (.077, .294), (.053, .289), (.037, .273), (.034, .247)]
    sweep_tube(bm, [Vector((x, 0, z)) for x, z in curve], [.022] + [.018] * 8,
               sides=12, ref_normal=Vector((0, 1, 0)), cap_start=True, cap_end=True, mat_idx=2)
    lathe(bm, [(0, .234), (.021, .234), (.021, .253), (0, .253)],
          Vector((.034, 0, 0)), sides=16, mat_idx=3)
    save('vanity_sink', bm, ['#FFF7E4', '#E5DAC9', '#C9D1D6', '#8796AE'])


def bath_mat():
    bm = bmesh.new()
    # One closed rug. The scallops, stripes and flower share edges, with no
    # extra layers to shimmer when viewed from across the tiles.
    angles = [i * math.tau / 96 for i in range(96)]

    def outline(radius, height, lobes=16, wave=.012, stretch=1.78):
        ring = []
        for a in angles:
            r = radius + wave * math.cos(lobes * a)
            ring.append(bm.verts.new((r * math.cos(a) * stretch, r * math.sin(a), height)))
        return ring

    previous = outline(.32, 0)
    bm.faces.new(previous)
    for edge, colour in [(outline(.32, .008), 0), (outline(.303, .011), 0),
                         (outline(.278, .011), 1), (outline(.258, .011), 2),
                         (outline(.24, .011), 1), (outline(.18, .011, 8, 0, 1), 3),
                         (outline(.128, .011, 8, .041, 1), 3), (outline(.054, .011, 8, 0, 1), 2)]:
        band(bm, previous, edge, colour)
        previous = edge
    bm.faces.new(previous).material_index = 1
    save('bath_mat', bm, ['#733D83', '#FFB443', '#FFF2C2', '#AB78C9'])


def linen_shelf():
    bm = bmesh.new()
    # The two end boards curve down past the lower shelf like brackets.
    arch = [(.48 * math.cos(i * math.pi / 24), .62 + .135 * math.sin(i * math.pi / 24))
            for i in range(25)]
    panel(bm, [(-.48, .11), (.48, .11)] + arch, .122, .15, 0)
    for x in (-.46, .46):
        # A quarter circle on the underside, then the round shoulder at the top.
        points = [(.122, 0)] + [(-.15 + .23 * math.cos(i * math.pi / 16),
                                 .1 * math.sin(i * math.pi / 16)) for i in range(9)]
        points += [(-.15, .56), (-.14, .596), (-.11, .62), (.122, .62)]
        before = len(bm.verts)
        panel(bm, points, -x - .02, -x + .02, 1)
        bmesh.ops.rotate(bm, verts=list(bm.verts)[before:], cent=Vector(),
                         matrix=Matrix.Rotation(math.pi / 2, 3, 'Z'))
    for z in (.105, .372):
        add_box(bm, (-.44, -.15, z), (.44, .122, z + .028), 1)
        add_box(bm, (-.44, -.157, z), (.44, -.15, z + .028), 2)
    save('linen_shelf', bm, ['#E39752', '#FFCC79', '#BF6542'])


def hamper():
    bm = bmesh.new()
    # Leave the inside open down to the floor. The folded cloth liner and
    # wicker bands are faces of the same shell, so a dropped towel fits inside.
    lathe(bm, [(0, 0), (.237, 0), (.246, .015), (.246, .051), (.238, .055),
               (.252, .235), (.254, .26), (.261, .35), (.263, .375),
               (.275, .53), (.295, .53), (.3, .555), (.3, .605), (.289, .62),
               (.263, .62), (.25, .6), (.223, .053), (0, .053)],
          Vector(), sides=32, scale_xy=(1, .74))
    for face in bm.faces:
        p = face.calc_center_median()
        radius = math.hypot(p.x, p.y / .74)
        if p.z >= .53:
            face.material_index = 3 if .55 < p.z < .60 else 2
        elif p.z < .055 or radius < .237:
            face.material_index = 0
        elif .235 < p.z < .26 or .35 < p.z < .375:
            face.material_index = 2
        else:
            face.material_index = 1
    save('laundry_hamper', bm, ['#95503B', '#D98448', '#FFCD7E', '#63C6BF'])


def fish_picture():
    bm = bmesh.new()
    # A porthole, looking south. Keep the picture in shallow relief inside its rim.
    lathe(bm, [(0, 0), (.266, 0), (.28, .011), (.28, .039), (.266, .052),
               (.239, .052), (.228, .039), (.228, .016), (0, .016)], Vector(), sides=40)
    for f in bm.faces:
        p = f.calc_center_median()
        f.material_index = 2 if p.xy.length < .225 else int(p.z > .04)
    bmesh.ops.rotate(bm, verts=bm.verts[:], cent=Vector(), matrix=Matrix.Rotation(math.pi / 2, 3, 'X'))
    panel(bm, [(-.084, -.012), (-.175, .056), (-.161, -.021),
               (-.182, -.083), (-.09, -.044)], -.022, -.015, 3)
    panel(bm, [(-.06, .039), (-.019, .095), (.069, .036)], -.022, -.015, 3)
    disc(bm, (.014, -.021, -.022), (.126, .005, .086), 4, 28)
    disc(bm, (.07, -.027, .008), (.037, .002, .036), 5)
    disc(bm, (.081, -.03, .01), (.013, .002, .015), 6, 12)
    panel(bm, [(-.01, -.025), (-.067, -.011), (-.057, -.055), (-.03, -.064)], -.03, -.025, 3)
    for x, z, r in [(.151, .039, .019), (.122, .097, .03), (.07, .157, .016)]:
        disc(bm, (x, -.019, z), (r, .004, r), 5, 16)
    save('fish_picture', bm, ['#A45239', '#FFCA58', '#48BBC0', '#E75D3C', '#FFAA2D', '#FFF8DF', '#442A48'])


if __name__ == '__main__':
    vanity()
    bath_mat()
    linen_shelf()
    hamper()
    fish_picture()
