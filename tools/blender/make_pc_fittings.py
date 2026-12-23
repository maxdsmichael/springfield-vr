"""Build the CC0 PC furniture library. Run blender -b -P tools/blender/make_pc_fittings.py.

Measurements are in millimetres from the corresponding room or hinge origin.
Each moving piece stays separate. All of its finishes use one surface. The
first UV set carries roughness and transmitted light except on the TV glass.
"""
import sys
from math import cos, sin, pi, tau, sqrt, copysign, exp
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).parent))
from make_hero_models import clear_scene, export_glb, lathe, make_mat, srgb_to_linear, sweep_tube
from make_pc_detail import pad, piping
from pc_props.kit import oblong, soft

X = Matrix.Rotation(pi / 2, 3, 'Y')
FRONT = Matrix.Rotation(pi / 2, 3, 'X')
BRASS = '#E4AC59'
GOLD = '#FFE2A0'
INK = '#231B38'
STEEL = '#B3C8DE'
PEARL = '#EFF0EB'
TEAL = '#4995AD'
PLUM = '#693067'


class Part:
    def __init__(self, name):
        self.name = name
        self.points, self.polys, self.colours, self.finish = [], [], [], []
        self.rotation = Matrix.Identity(3)
        self.offset = Vector()

    def frame(self, origin=(0, 0, 0), rotation=Matrix.Identity(3)):
        self.rotation, self.offset = rotation, Vector(origin)

    def add(self, bm, at, colour, gloss, rotation=None, glow=0):
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        bm.verts.index_update()
        start = len(self.points)
        self.polys.extend([[v.index + start for v in f.verts] for f in bm.faces])
        shift = self.rotation @ Vector(at) + self.offset
        turn = self.rotation @ rotation if rotation else self.rotation
        rgba = srgb_to_linear(colour)
        for v in bm.verts:
            self.points.append(turn @ v.co + shift)
            self.colours.append(rgba)
            self.finish.append((1 - gloss, 1 - glow))
        bm.free()

    def box(self, at, size, r, colour, gloss=.44, rotation=None, segments=3):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1)
        for v in bm.verts:
            v.co *= Vector(size)
        if r:
            bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(min(size)*.495, r),
                            segments=segments, profile=.5, affect='EDGES')
        self.add(bm, at, colour, gloss, rotation)

    def turn(self, at, profile, colour, gloss=.5, rotation=None, n=48, glow=0):
        bm = bmesh.new()
        lathe(bm, profile, Vector(), sides=n)
        self.add(bm, at, colour, gloss, rotation, glow)

    def ball(self, at, radius, colour, gloss=.45, n=32, glow=0):
        profile = [(radius*sin(pi*i/16), -radius*cos(pi*i/16)) for i in range(17)]
        self.turn(at, profile, colour, gloss, n=n, glow=glow)

    def cushion(self, at, size, rolls, colour, deform=None, turn=None, steps=(22, 22, 12)):
        bm = bmesh.new()
        pad(bm, (0, 0, 0), size, rolls, steps, deform)
        self.add(bm, at, colour, .19, turn)

    def seam(self, at, size, r, colour, rotation=None):
        path = []
        for i in range(96):
            t = i * tau / 96
            path.append((r*cos(t)+copysign(size[0]/2-r, cos(t)),
                         r*sin(t)+copysign(size[1]/2-r, sin(t)), 0))
        bm = bmesh.new()
        piping(bm, path, (0, 0, 1))
        self.add(bm, at, colour, .23, rotation)

    def wire(self, path, r, colour, gloss=.55, n=12, glow=0):
        bm = bmesh.new()
        sweep_tube(bm, list(map(Vector, path)), [r]*len(path), n, True, True)
        self.add(bm, (0, 0, 0), colour, gloss, glow=glow)

    def band(self, at, radius, z, w, colour, rotation=None, n=48):
        profile = [(radius + w*cos(i*tau/8), z + w*sin(i*tau/8)) for i in range(9)]
        self.turn(at, profile, colour, .72, rotation, n)

    def loft(self, rings, colour, gloss=.4, glow=0, closed=False):
        # Rings run counterclockwise around the part, from bottom to top.
        last = len(self.points)
        n = len(rings[0])
        for i, ring in enumerate(rings):
            start = len(self.points)
            self.points.extend(self.rotation @ Vector(v) + self.offset for v in ring)
            self.colours.extend([srgb_to_linear(colour)] * n)
            self.finish.extend([(1 - gloss, 1 - glow)] * n)
            if i or closed:
                prev = start - n if i else last + n*(len(rings)-1)
                for j in range(n):
                    k = (j + 1) % n
                    self.polys.append((prev+j, prev+k, start+k, start+j))

    def skin(self, rings, colour, gloss=.4):
        # A closed body over rings with the same number of points each.
        bm = bmesh.new()
        rows = [[bm.verts.new(v) for v in ring] for ring in rings]
        for a, b in zip(rows, rows[1:]):
            for j in range(len(a)):
                bm.faces.new((a[j-1], a[j], b[j], b[j-1]))
        bm.faces.new(rows[0][::-1])
        bm.faces.new(rows[-1])
        self.add(bm, (0, 0, 0), colour, gloss)

    def save(self, picture=False):
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata([v * .001 for v in self.points], [], self.polys)
        mesh.update()
        mesh.materials.append(paint)
        colors = mesh.color_attributes.new('Paint', 'FLOAT_COLOR', 'POINT')
        for i, c in enumerate(self.colours):
            colors.data[i].color = c
        uv = mesh.uv_layers.new(name='Picture' if picture else 'Finish')
        for loop in mesh.loops:
            i = loop.vertex_index
            p = self.points[i]
            uv.data[loop.index].uv = (.5 + p.y/608, .5 + p.z/428) if picture else self.finish[i]
        # Keep the straight sides of the cabinet straight under specular light.
        normals = [Vector() for _ in mesh.vertices]
        for p in mesh.polygons:
            p.use_smooth = True
            w = p.normal * sqrt(p.area)
            for i in p.vertices:
                normals[i] += w
        mesh.normals_split_custom_set_from_vertices([v.normalized() for v in normals])
        bpy.context.scene.collection.objects.link(bpy.data.objects.new(self.name, mesh))


def bezel(x, width, height):
    def bend(u):
        return copysign(abs(u)**.46, u)
    return [(x, width*bend(cos(i*tau/96)), height*bend(sin(i*tau/96))) for i in range(96)]


def television():
    tv = Part('cabinet')
    # The two shell halves meet at a thin recessed parting line.
    tv.box((-3, 0, 386), (355, 892, 578), 32, '#A56191', segments=6)
    tv.box((175, 0, 386), (20, 886, 572), 9, '#67375F')
    tv.box((206, 0, 386), (54, 900, 586), 26, '#B870A2', segments=7)
    tv.box((-212, -50, 382), (175, 532, 391), 56, '#734671', segments=6)
    tv.box((-298, -50, 382), (12, 409, 277), 6, '#573057')
    for j in range(15):
        for h in (336, 432):
            tv.box((-304, -225+25*j, h), (3, 10, 78), 1.4, INK, segments=2)
    for side in (-1, 1):
        for j in range(12):
            tv.box((-132+17*j, 446*side, 545), (8, 3, 103), 1.4, '#522B52', segments=2)
        tv.box((-35, 446*side, 188), (183, 4, 60), 2, '#884B7C')
        for j in range(3):
            tv.box((-35, 448*side, 172+16*j), (142, 3, 7), 1, '#522B52')
    for x in (-133, 196):
        for y in (-377, 351):
            tv.turn((x, y, 0), [(0, 0), (15, 0), (18, 3), (31, 85), (35, 91), (35, 106), (0, 106)], '#593264')
            tv.band((x, y, 0), 19, 12, 2, BRASS, n=32)

    tv.frame((0, -57.6, 385.9))
    for profile, color in [
        ([(229, 342, 248), (237, 341, 247), (245, 337, 243), (250, 331, 237),
          (251, 326, 232), (248, 317, 226), (243, 310, 220), (229, 306, 217)], '#763E71'),
        ([(249, 322, 229), (252, 320, 228), (252, 317, 226), (249, 315, 224)], '#CE89B5'),
        ([(246, 315, 225), (247, 311, 222), (243, 306, 218), (237, 301, 212), (227, 300, 211)], INK)
    ]:
        tv.loft([bezel(*p) for p in profile], color, .58, closed=True)
    tube = Part('glass')
    tube.loft([bezel(19.5-39*(i/24)**2, 304*i/24, 214*i/24) for i in range(24, 0, -1)], PEARL)
    tube.polys.append(list(range(len(tube.points)-96, len(tube.points))))
    tube.save(picture=True)
    tv.frame()
    tv.box((238, 355, 386), (22, 158, 520), 11, '#BE80AF')
    tv.box((249, 355, 224), (9, 126, 148), 4, '#593C71')
    tv.box((253, 355, 224), (6, 114, 135), 3, INK)
    for i in range(8):
        tv.box((258, 302.5+15*i, 224), (15, 7, 135), 3.4, '#5687B7', .52)
    for z, r, ticks in [(556.4, 46, 13), (438.3, 46, 13), (346.5, 32, 9)]:
        at = (249, 355, z)
        tv.turn(at, [(0, -2), (r+6, -2), (r+6, 1), (r+4, 4), (r, 4), (r, 2), (0, 2)], '#523859', .42, X)
        tv.band(at, r+4, 3, 1.35, '#F0BB8A', X)
        for j in range(ticks):
            t = (j/(ticks-1) - .5)*1.36*pi
            tv.box((250, 355+(r+10)*sin(t), z+(r+10)*cos(t)), (2, 2.6, 7 if j%2 == 0 else 4),
                   .8, INK, .35, Matrix.Rotation(-t, 3, 'X'), 2)
    # Deck and face aligned with the working transport. The slot flap, display,
    # tape and labelled transport buttons are supplied by the VCR behaviour.
    tv.frame((165.8, -182, 748.75), Matrix.Rotation(-.077, 3, 'Z'))
    tv.box((-154, 138, -23), (292, 520, 91), 9, '#545292')
    tv.box((-5, 138, -23), (5, 512, 84), 2, '#6865AA')
    tv.box((-2, 0, 0), (1, 207, 33), .45, '#25213F')
    tv.box((3, 0, 22), (14, 199, 13), 3, '#322D60')
    tv.box((1, 0, -39), (10, 197, 30), 4, INK)
    for i in range(7):
        tv.box((6, 48+5*i, -39), (1, 2, 11), .45, '#5F6295')
    for i in range(9):
        tv.box((-92, 273+12*i, 22.5), (98, 5, 2), 1, INK)
    for y in (194, 277):
        tv.box((8, y, -22), (12, 62, 44), 6, '#29204D')
    tv.frame()
    dome = [(99*cos(i*pi/40), 784+67*sin(i*pi/40)) for i in range(20)] + [(0, 851)]
    tv.turn((23, -41, 0), [(0, 771), (103, 771), (105, 772), (106, 774), (106, 781), (105, 783),
                           (102, 784)] + dome, '#362158', .52, n=80)
    tv.band((23, -41, 0), 100, 783, 2, '#655A96', n=80)
    for y, z in [(-71, 844), (-10, 818)]:
        tv.ball((23, y, z), 23, '#362158', .58)
    tv.save()

    for name, size in [('tuner', 45), ('volume', 31)]:
        dial = Part(name)
        base, end = (-27, 5) if name == 'tuner' else (-13, 11)
        dial.turn((0, 0, 0), [(0, base), (size-4, base), (size, base+4), (size, end-4),
                              (size-2, end-1), (size-5, end), (0, end)], '#456F9E', .55, X, 64)
        dial.band((0, 0, 0), size-5, end, 1.4, '#9BC6DC', X)
        for i in range(28):
            t = i*tau/28
            dial.box(((base+end)/2, size*cos(t), size*sin(t)), (end-base-9, 2.3, 2.3), 1, '#719CCA', segments=1)
        if name == 'tuner':
            dial.box((14, 0, 0), (26, 21, 79), 8, '#6299C2', .56, segments=5)
            dial.box((27, 0, 24), (1.8, 5, 20), .8, GOLD)
        else:
            dial.box((11.6, 0, 15), (2, 6, 28), 1, PEARL)
        dial.save()
    key = Part('key')
    key.box((0, 0, 0), (27, 50, 37), 9, '#39285E', .55, segments=5)
    key.box((13, 0, 0), (3, 35, 22), 1.4, '#665396')
    key.save()


def stereo():
    s = Part('console')
    for bottom, h in [(0, 51), (446, 56), (758, 42)]:
        s.box((0, 6, bottom+h/2), (1400, 354, h), 12, '#8C436F', segments=5)
        s.box((0, -169, bottom+12), (1380, 6, 5), 2.4, '#632E58')
        s.box((0, -170, bottom+h-9), (1380, 4, 3), 1.4, '#BC698E')
    for x in (-654, 654):
        for y in (-117, 137):
            at = (x, y, 0)
            for lo, h in [(51, 395), (502, 256)]:
                profile = [(0, 0), (39, 0), (44, .02), (44, .055), (36, .08),
                           (32, .11), (27, .19), (29, .26), (39, .36), (44, .44), (45, .5)]
                s.turn(at, [(r, lo+t*h) for r, t in profile]
                       + [(r, lo+(1-t)*h) for r, t in profile[-2::-1]], '#752263', .46, n=32)
                for z in [lo + .1*h, lo + .9*h]:
                    s.band(at, 33, z, 3, '#BD6192', n=24)
            s.turn(at, [(0, 797), (34, 797), (34, 806), (22, 815), (0, 815)], PLUM, n=32)
            s.ball((x, y, 846), 43, '#8E246E', .6)
    for x in (-49, 259):
        s.box((x, 7, 248), (29, 334, 397), 5, '#793A6D')
    # Recessed face. Leave the runtime display and the moving keys exposed.
    s.box((-131.5, 4.5, 849), (495, 347, 98), 10, '#378192', .55, segments=5)
    s.box((-131.5, -169, 844), (480, 4, 3), 1, '#235369')
    s.box((-7.5, -168, 863), (191, 2, 32), .9, '#1E424C')
    for x in (-332, -277, -221, -164):
        at = (x, -169, 864)
        s.turn(at, [(0, -2), (17, -2), (17, 1), (16, 3), (0, 3)], '#193743', .44, FRONT, 32)
        if x != -164:
            s.turn(at, [(0, 2), (13, 2), (13, 10), (11, 12), (0, 12)], STEEL, .69, FRONT, 32)
            s.box((x, -181, 870), (2, 1.3, 8), .6, INK)
        for j in range(-3, 4):
            t = j*.62
            s.box((x+20*sin(t), -169, 864+20*cos(t)), (1.6, 1, 3.8), .4, PEARL, .3,
                  Matrix.Rotation(t, 3, 'Y'), 1)
    for x in (-89, -34, 21.5, 79):
        s.turn((x, -169, 823), [(0, -2), (16, -2), (16, 1), (15, 3), (0, 3)], INK, .44, FRONT, 32)
    s.box((-247, -169, 823), (170, 6, 14), 2, '#B0C6CB')
    s.box((-247, -172, 823), (157, 2, 6), .9, '#1A3141')
    for i in range(13):
        s.box((-313+i*11, -173, 823), (1.6, 1, 5 if i%3 == 0 else 3), .45, GOLD, segments=1)
    s.box((-212, -174, 823), (3, 1.7, 10), .8, '#FF755D')

    platter = (-164.3, 5.5, 0)
    s.turn(platter, [(0, 897), (145, 897), (148, 900), (148, 907), (145, 910),
                     (141, 911), (0, 911)], '#313244', .32, n=96)
    s.band(platter, 147, 906, 1.7, STEEL, n=96)
    for radius in (48, 52, 83, 119, 133, 138):
        s.band(platter, radius, 911, .65, '#484858', n=96)
    for i in range(72):
        t = i*tau/72
        s.box((-164.3+144*cos(t), 5.5+144*sin(t), 909.8), (4, 5, .8), 0,
              GOLD if i%6 == 0 else STEEL, .7, Matrix.Rotation(t, 3, 'Z'))
    s.turn(platter, [(0, 910), (12, 910), (12, 912), (3.4, 913), (3.4, 920), (2.7, 922), (0, 922)], STEEL, .8)
    s.turn((68.1, 111.3, 0), [(0, 897), (24, 897), (24, 902), (20, 906), (19, 915), (0, 915)], INK)
    s.band((68.1, 111.3, 0), 20, 905, 2, BRASS)
    s.save()

    for name in ('push', 'dial'):
        button = Part(name)
        button.turn((0, 0, 0), [(0, -5), (12, -5), (13, -4), (13, 3),
                                (12, 4.5), (11, 4.8), (0, 4.8)], PEARL, .6, FRONT, 36)
        button.band((0, 0, 0), 12.7, 1, .65, STEEL, FRONT, 36)
        if name == 'dial':
            button.box((0, -4.9, 6), (2.2, 1, 9), .46, INK)
        button.save()

    arm = Part('pickup')
    arm.turn((38.7, 105.1, -4), [(0, 0), (17, 0), (17, 19), (14, 22), (0, 22)], STEEL, .73)
    arm.band((38.7, 105.1, 0), 16, 15, 1, BRASS)
    arm.wire([(38.7, 105, 9), (37, 88, 9), (29, 64, 10), (2, 1, 12),
              (-2, -12, 12), (-4, -24, 12), (-4, -40, 12), (0, -102, 10)], 5, STEEL, .78, 20)
    arm.box((0, -103, 8), (22, 42, 14), 4, INK)
    arm.box((0, -112, 1), (14, 19, 6), 2, '#E3574E')
    arm.wire([(0, -111, 0), (-.5, -113.4, -3.7)], 1, GOLD)
    arm.wire([(7, -97, 9), (21, -103, 10), (28, -115, 14)], 2, STEEL)
    arm.save()


def loudspeaker():
    s = Part('speaker')
    s.box((0, 9, 275), (308, 307, 550), 16, '#8C186D', segments=5)
    s.box((0, -142, 275), (293, 15, 530), 7, '#561951')
    s.box((0, 163, 206), (164, 6, 106), 3, PLUM)
    for x in (-40, 40):
        s.turn((x, 166, 206), [(0, -5), (18, -5), (17, 4), (12, 9), (0, 9)],
               INK if x < 0 else '#C13F54', .5, Matrix.Rotation(-pi/2, 3, 'X'), 32)
    for x, z, r in [(-2, 138, 119), (65, 360, 62), (-81, 485, 41)]:
        at = (x, -148, z)
        s.turn(at, [(0, -3), (r, -3), (r+3, 1), (r+2, 5), (r, 7),
                    (r*.8, 7), (r*.73, 4), (0, 4)], INK, .38, FRONT, 64)
        s.band(at, r, 6, 1.9, '#B58769', FRONT, 64)
        s.band(at, .79*r, 8, r*.064, '#413948', FRONT, 64)
        s.turn(at, [(0, 5), (.75*r, 5), (.75*r, 10), (.70*r, 10.5), (.56*r, 7),
                    (.32*r, 5.5), (0, 5.5)], '#635266', .33, FRONT, 64)
        s.turn(at, [(0, 5), (.32*r, 5), (.30*r, 8), (.26*r, 10),
                    (.17*r, 13), (0, 14)], '#2D243A', .52, FRONT)
        for i in range(6):
            a = (i+.5)*tau/6
            c = (x+r*.91*cos(a), -155, z+r*.91*sin(a))
            s.turn(c, [(0, -2), (2.6, -2), (2.6, .6), (2, 1.5), (0, 1.5)], STEEL, .7, FRONT, 12)
            s.box((c[0], -156.4, c[2]), (3, .6, .8), 0, INK)
    s.save()


def pleats(part, bottom, top, height, silk, trim, folds):
    # Each fold rolls out, then pinches at the hem. The lining can be seen
    # from the floor and keeps the brass supports dark when the bulb is lit.
    def row(radius, z, depth):
        pts = []
        for i in range(folds*6):
            angle = i*tau/(folds*6)
            r = radius + depth*cos(folds*angle)
            pts.append((r*cos(angle), r*sin(angle), z))
        return pts
    cloth = [(bottom-6, 0, 0), (bottom-6, 8, 1), (bottom-8, 15, 5),
             (bottom*.68+top*.32-9, height*.3, 6), (top+1, height-16, 4),
             (top, height-8, 1), (top, height, 0)]
    rings = [row(*level) for level in cloth]
    part.loft(rings, silk, .24, .74)
    for i in range(len(rings) * len(rings[0])):
        row_index, fold = divmod(i, len(rings[0]))
        lit = (.49, .54, .63, .91, .64, .55, .50)[row_index]
        part.finish[i - len(rings)*len(rings[0])] = (.76, 1 - lit * (.89+.11*cos(tau*fold/6)))
    # The lining bends in with the cloth and stays behind its deepest folds,
    # so no fold comes through it.
    part.loft([row(radius-depth-3, z, 0) for radius, z, depth in reversed(cloth)], '#FFDCA0', .15, .94)
    for z, radius in [(5, bottom-6), (height-5, top)]:
        part.band((0, 0, 0), radius-1, z, 6, trim, n=80)
        part.band((0, 0, 0), radius+4, z, 1.4, GOLD, n=80)


def lamps():
    base = Part('standard')
    at = (-60.7, -217.3, 0)
    base.turn(at, [(0, 0), (183, 0), (192, 2), (198, 7), (200, 16), (197, 23),
                   (190, 28), (174, 31), (161, 42), (143, 51), (116, 58), (70, 63),
                   (42, 68), (31, 78), (27, 95), (25, 108), (16, 115), (16, 1380),
                   (21, 1384), (22, 1412), (18, 1420), (0, 1420)], PLUM, .53, n=64)
    for radius, z, w in [(192, 25, 3), (26, 98, 4), (17, 132, 3), (17, 1340, 3), (22, 1390, 3)]:
        base.band(at, radius, z, w, BRASS)
    base.save()
    arm = Part('crook')
    arm.ball((-95, -252, 59), 53, TEAL, .5, 48)
    arm.turn((-95, -252, -8), [(0, 0), (25, 0), (28, 4), (28, 28), (0, 28)], TEAL)
    arm.turn((-95, -252, 59), [(0, 45), (25, 45), (25, 51), (20, 56), (0, 56)], BRASS, .65, X)
    curve = [(-95, -252, 59), (-56, -115, 59), (-45, -86, 61), (-39, -77, 70)]
    for i in range(25):
        t = pi*i/24
        curve.append((-3-37*cos(t), 59-131*cos(t), 83+90*sin(t)))
    curve.append((34, 190, -71))
    arm.wire(curve, 18, '#4399A2', .52, 24)
    arm.turn((34, 190, 0), [(0, -175), (25, -175), (31, -163), (31, -88),
                            (67, -78), (111, -74), (114, -68), (113, -61), (108, -55),
                            (39, -53), (35, -49), (28, -33), (18, -27), (0, -27)], '#A94031')
    arm.band((34, 190, 0), 29, -38, 4, BRASS)
    arm.save()
    shade = Part('shade')
    shade.frame((0, 0, -143.5))
    pleats(shade, 192, 109, 287, '#E65A31', '#A43329', 24)
    shade.save()
    bulb = Part('bulb')
    bulb.ball((0, 0, 0), 35, '#FFF3CB', .64, 48, 1)
    bulb.save()
    knob = Part('pull')
    knob.ball((0, 0, 0), 12.5, BRASS, .76)
    knob.band((0, 0, 0), 12.5, 0, .9, GOLD, n=24)
    knob.save()
    cord = Part('chain')
    cord.wire([(0, 0, -82.5), (0, 0, 82.5)], 1, '#935D3B', n=8)
    for i in range(20):
        cord.turn((0, 0, -78+i*8.1), [(0, -2.6), (2, -1.9), (2.7, 0),
                                     (2, 1.9), (0, 2.6)], BRASS, .7, n=10)
    cord.save()
    fixture = Part('dome')
    fixture.turn((0, 0, 0), [(0, 9), (31, 12), (72, 19), (119, 33), (155, 50), (180, 69),
                             (199, 92), (205, 107), (204, 120), (0, 120)], '#FFE4B0', .48, n=80, glow=.94)
    fixture.turn((0, 0, 0), [(0, 105), (200, 105), (211, 109), (215, 115), (215, 122), (207, 128),
                             (199, 132), (201, 138), (218, 146), (225, 152), (225, 162.4), (0, 162.4)],
                 '#A8704D', .58, n=80)
    fixture.band((0, 0, 0), 214, 117, 3, GOLD, n=80)
    fixture.band((0, 0, 0), 221, 150, 3.6, BRASS, n=80)
    fixture.turn((0, 0, 0), [(0, 0), (10, 1), (14, 6), (23, 9), (25, 14), (0, 14)], BRASS, .68)
    fixture.save()


def end_table():
    t = Part('nightstand')
    for x in (-191, 196):
        for y in (-156, 154):
            t.turn((x, y, 0), [(0, 0), (21, 0), (24, 4), (27, 20), (29, 48),
                               (28, 72), (24, 85), (22, 302), (26, 320), (0, 320)], '#834A84', n=28)
    t.box((2, -2, 56), (446, 368, 30), 8, '#945E94')
    t.box((2, -2, 374), (450, 370, 134), 11, '#995F99')
    t.box((-223, -4, 377), (15, 326, 98), 7, PLUM)
    t.box((-231, -4, 377), (17, 312, 86), 8, '#BC78AC')
    t.turn((-237, -4, 377), [(0, -1), (21, -1), (19, 4), (13, 6), (17, 10),
                              (18, 15), (14, 20), (0, 22)], BRASS, .6, X.transposed())
    t.box((2, -2, 452.5), (486, 402, 27), 9, '#B58CC4', segments=5)
    for center, w, h, color in [(-115, 69, 179, '#49799A'), (-62, 32, 195, '#AD4665'), (-21, 44, 177, BRASS)]:
        t.box((-111, center, 71+h/2), (154, w, h), 5, color)
        for z in (88, 55+h):
            t.box((-188, center, z), (2, w-3, 4), 1, GOLD)
    t.frame((95, 62, 466))
    t.turn((0, 0, 0), [(0, 0), (73, 0), (77, 6), (77, 15), (70, 20), (67, 30),
                        (75, 148), (72, 166), (63, 183), (48, 196), (29, 203), (0, 206)], '#A45532')
    t.turn((0, 0, 0), [(0, 144), (75, 144), (75, 159), (71, 173), (58, 188), (41, 198),
                        (24, 202), (12, 206), (10, 353), (0, 353)], '#2463AF', .66)
    for r, z in [(75, 14), (75, 145), (16, 207)]:
        t.band((0, 0, 0), r, z, 3, BRASS)
    t.ball((0, 0, 264), 22, '#28549A')
    t.ball((0, 0, 363), 32, '#FFF1C6')
    t.frame((95, 62, 749))
    pleats(t, 155, 100, 234.5, '#BC61AD', '#963E85', 28)
    for i in range(3):              # what holds it. The shade of the standard lamp hangs on a plate instead
        a = tau*i/3
        t.wire([(0, 0, 205.5), (100*cos(a), 100*sin(a), 227.5)], 2.5, BRASS)
    t.frame()
    telephone(t)
    t.save()


def telephone(t):
    """A soft shell on a flat base, with two saddles for the handset. The keys, the cord and
    the hands have their places already: see TV_STUB and TV_END in pc_shapes/records.gd."""
    green, dark, middle = '#6AA77D', '#41765B', Vector((-49.5, -79.5, 592))    # the middle of the resting grip

    def slope(z):                   # the front lies 5 mm behind the plate of the keys
        return -163.1 + (z-529.3)*1.401

    # Each level: height, front, half its width. The back draws in as far as the sides. The line around the middle parts shell and base.
    levels = soft([(468, -190, 56), (468, -208, 74), (484, -208.5, 74.5), (484.5, -207, 73), (486.5, -207, 73),
                   (487, -208.5, 74.5), (496.5, -209, 74), (572, slope(572), 57), (572, slope(572)+24, 33)],
                  [0, 5, 0, 0, 0, 0, 14, 9, 0], 5)
    shell = []
    for z, a, y in levels:
        b = y - 53
        lean = .135 * min(1, max(0, (z-497)/60))        # the top falls away under the grip, so that fingers fit there
        shell.append([(x+(a+b)/2, q-79.5, z - lean*(x+(b-a)/2)) for x, q in oblong(b-a, 2*y, .3*y, 7)])
    t.skin(shell, green, .45)
    for x in (-180, -4):
        for y in (-134, -25):
            t.turn((x, y, 466), [(0, -1), (11, -1), (12, 1), (12, 4), (0, 4)], INK, .2, n=24)

    # The saddles have the shape of the grip, one millimetre away from it.
    bed = [(middle.x + s*22.5*abs(cos(a))**.8, middle.z - 19.5*sin(a)**.8)
           for s, a in [(-1, k*pi/20) for k in range(3, 11)] + [(1, k*pi/20) for k in range(9, 2, -1)]]
    saddle = soft([(-93, 545), (-93, 584), (bed[0][0]-1, 584), *bed, (bed[-1][0]+1, 584), (-6, 584), (-6, 545)],
                  [0, 9, 3, *[0]*len(bed), 3, 9, 0], 5)
    for y in (-123, -36):
        t.skin([[(middle.x + (x-middle.x)*k, y+q, 545 + (z-545)*k) for x, z in saddle]
                for q, k in ((-9.5, .88), (-9, .93), (-7.5, .97), (-5, .995), (-2, 1), (2, 1), (5, .995), (7.5, .97), (9, .93), (9.5, .88))], green, .45)
    for y in (-98, -61):            # the handset holds these two pins down
        t.turn((middle.x, y, 560), [(0, 0), (7, 0), (7, 5.5), (6, 7), (4.4, 7.4), (4.4, 11.4), (3, 12.8), (0, 13)], STEEL, .8, n=20)

    # The handset is one sweep: a cup, a bend, the grip, and the same again.
    def ring(y, z, way, wide, deep, square):
        out = Vector((0, cos(way), sin(way)))
        return [Vector((wide*copysign(abs(cos(a))**square, cos(a)), y, z)) + out*deep*copysign(abs(sin(a))**square, sin(a))
                for a in (k*tau/40 for k in range(40))]
    half = [ring(108, z, 0, r, r, 1) for z, r in ((-35, 25), (-34, 28.6), (-24, 28.4), (-14, 27.8))]
    for k in range(11):
        way, s = k*pi/20, k/10
        s = s*s*(3-2*s)
        half.append(ring(74+34*cos(way), -8+34*sin(way), way, 27.4-5.9*s, 27.4-8.9*s, 1-.2*s))
    half += [ring(y, 26, pi/2, 21.5, 18.5, .8) for y in (56, 24)]
    phone = Part('receiver')
    phone.skin(half + [[Vector((v.x, -v.y, v.z)) for v in row] for row in reversed(half)], green, .5)
    for y in (-108, 108):
        # A cap to unscrew, with a dish and holes for the sound.
        phone.turn((0, y, 0), [(0, -42.4), (12, -42.6), (22, -43.6), (27, -44.8), (30, -45), (32.4, -44.2), (33.8, -42.4),
                              (34, -40), (34, -35), (33.4, -32.6), (31.6, -31.4), (27, -31), (0, -31)], dark, .5)
        for j in range(9):
            a = j*tau/9
            phone.turn((17*cos(a), y+17*sin(a), -43.2), [(0, -.4), (2.2, -.4), (2.5, .5), (0, .5)], INK, .23, n=12)
    phone.save()


def beds():
    # Start each bed at the foot, with the headboard on +Y. Each room
    # has its own turn, bolster height and familiar quilt colours.
    sets = [
        ('single', 0, 1050, 2050, 1091, 425, '#B85A87', '#375FD2', '#268F99', '#695DBE'),
        ('oak', 90, 1050, 2050, 951, 418, '#A44726', '#BD8FC6', '#E87A4A', '#C7CC52'),
        ('double', -90, 1650, 2150, 1120, 564, '#BC7A7D', '#FF9214', '#FFAC57', '#ECE8FC')
    ]
    for name, angle, wide, long, high, z, wood, cover, fold, linen in sets:
        bed = Part(name)
        bed.frame(rotation=Matrix.Rotation(angle*pi/180, 3, 'Z'))
        w, h = wide/2, long/2
        head = h-77
        # The familiar crown and arched foot are visible even from the hall.
        def crown(p, n):
            t = p.x / (w-72)
            rise = (107 if name == 'double' else 84) * (1-t*t)
            if name != 'oak':
                rise -= 31 * cos(2*pi*t)
            p.z += (p.z / board + .5) * rise

        def arch(p, n):
            p.z += (p.z / z + .5) * (88 if name == 'double' else 40) * (1-(p.x / (w-27))**2)

        board = high - (220 if name == 'single' else 153)
        bed.cushion((0, head, board/2), (wide-143, 77, board), (25, 14, 22), wood,
                    crown, steps=(52, 10, 16))
        bed.cushion((0, -h+32, z/2), (wide-54, 63, z), (25, 15, 25), wood,
                    arch, steps=(44, 10, 14))
        for side in (-1, 1):
            x = (w-70)*side
            if name == 'single':
                bed.turn((x, head, 0), [(0, 0), (44, 0), (44, high-212),
                         (54, high-207), (54, high-194), (0, high-194)], wood)
                bed.turn((x, head, high), [(0, -197), (32, -197), (59, -166),
                         (66, -144), (62, -110), (44, -65), (12, -9), (0, 0)], '#456EC2')
                continue
            bed.turn((x, head, 0), [(0, 0), (49, 0), (53, 7), (52, high-175),
                     (60, high-155), (60, high-142), (45, high-132), (37, high-115),
                     (0, high-115)], wood, n=40)
            if name == 'double':
                bed.turn((x, head, high), [(0, -216), (54, -216), (65, -200), (65, -173),
                         (56, -149), (48, -111), (0, -111)], '#545ABC', n=40)
            bed.band((x, head, 0), 58, high-148, 4, BRASS, n=40)
            bed.ball((x, head, high-67), 67, '#AE66BB' if name == 'double' else wood, .46, 40)
        bed.box((0, -33, 105), (wide-92, long-146, 167), 34, wood)
        bed.cushion((0, -36, (z+117)/2), (wide-82, long-149, z-117), (55, 48, 40), fold)
        bed.seam((0, -36, z-33), (wide-84, long-151), 52, linen)

        def drape(p, n):
            # Wide rolling folds on top, hanging waves near the tucked edge.
            p.z += (5*cos(p.x*.014 + sin(p.y*.019)) + 3*cos(p.y*.025))*max(0, n.z)
            p.x += n.x * (7*sin(.023*p.y) + 5*cos(.053*p.y)) * (.6 - p.z/450)

        bed.cushion((0, -208, z-98), (wide-26, long-556, 287), (55, 63, 71), cover,
                    drape, steps=(38, 48, 14))
        bed.cushion((0, h-446, z+31), (wide-55, 202, 63), (41, 58, 30), fold,
                    steps=(30, 16, 10))
        bed.wire([(-w+59, h-535, z+47), (w-59, h-535, z+47)], 4, linen)

        def tuck(p, n):
            t = (p.x/272)**2
            # A plump centre, with two short creases near the side hems.
            p.y += n.y * (29*(1-t) - t*13*exp(-((abs(p.z)-55)/19)**2))
            p.z += 7*cos(p.x*.022)*n.z

        for x in ([-323, 323] if name == 'double' else [0]):
            turn = Matrix.Rotation(-.3, 3, 'X')
            bed.cushion((x, h-224, z+170), (563, 202, 376), (89, 94, 102),
                        linen, tuck, turn, (36, 16, 30))
            bed.seam((x, h-224, z+170), (560, 374), 91, linen, turn @ FRONT)
        bed.save()


def reading_chairs():
    for key, angle, green, hem, height in [('club', -45, '#238052', '#46A565', 950),
                                          ('easy', 180, '#55AF59', '#8BCE65', 900)]:
        chair = Part(key)
        chair.frame(rotation=Matrix.Rotation(angle*pi/180, 3, 'Z'))
        chair.cushion((0, 0, 119), (868, 634, 228), (67, 70, 45), green)
        chair.cushion((0, 226, height/2), (862, 212, height), (197, 98, 216), green,
                      steps=(36, 18, 36))
        for x in (-365, 365):
            chair.cushion((x, -49, 286), (170, 564, 562), (84, 45, 115), green)
            chair.seam((x, -297, 286), (153, 519), 72, hem, FRONT)
        chair.cushion((0, -66, 279), (578, 504, 140), (56, 60, 41), green)
        chair.seam((0, -66, 311), (576, 502), 56, hem)
        chair.cushion((0, 129, 588), (589, 140, 482), (89, 69, 92), green,
                      turn=Matrix.Rotation(-.16, 3, 'X'))
        for x in (-139, 139):
            chair.ball((x, 64, 608), 17, hem)
        chair.save()


def tables():
    t = Part('breakfast')
    for x in (-350, 350):
        for y in (-347, 347):
            t.turn((x, y, 0), [(0, 0), (40, 0), (47, 7), (47, 19), (38, 27),
                                (33, 64), (46, 281), (52, 314), (57, 344), (44, 381),
                                (42, 694), (0, 694)], '#A35832', n=32)
            t.band((x, y, 0), 44, 24, 3, BRASS, n=32)

    def ring(r, z, flare, wave):
        row = []
        for i in range(192):
            angle = i*tau/192
            fold = .7*cos(16*angle)+.3*cos(24*angle+.4)
            radius = r+flare*fold
            row.append((radius*cos(angle), radius*sin(angle), z+wave*sin(8*angle)))
        return row

    t.turn((0, 0, 0), [(0, 704), (563, 704), (586, 720), (588, 746), (0, 746)], '#9B5431', n=96)
    t.loft([ring(586, 340, 14, 11), ring(583, 437, 14, 7), ring(584, 610, 10, 4),
            ring(589, 709, 5, 0), ring(591, 722, 3, 0), ring(586, 739, 2, 0),
            ring(573, 748, 1, 0), ring(560, 750, 0, 0)], '#7576C4', .19)
    t.polys.append(list(range(len(t.points)-192, len(t.points))))
    t.loft([ring(587, 340, 14, 11), ring(588, 345, 14, 11), ring(587, 354, 14, 11)],
           '#A8A8E5', .23)
    t.loft([ring(585, 726, 3, 0), ring(581, 615, 10, 4), ring(582, 340, 14, 11),
            ring(587, 340, 14, 11)], '#625EA6', .21)
    t.save()
    d = Part('supper')
    for x in (-369, 369):
        for y in (-751, 751):
            d.turn((x, y, 0), [(0, 0), (41, 0), (44, 7), (43, 22), (30, 40), (27, 87),
                                (37, 269), (46, 305), (46, 326), (41, 335), (39, 735),
                                (0, 735)], '#99522A', n=32)
            d.band((x, y, 0), 42, 26, 3, BRASS, n=24)
    d.cushion((0, 0, 557), (908, 1736, 386), (44, 47, 32), '#FAD693')
    d.seam((0, 0, 394), (910, 1738), 45, '#CC8953')
    d.seam((0, 0, 402), (910, 1738), 45, '#FFE6A9')
    d.save()


def cistern():
    """One drawing for all three toilets. The underside of the tank is the datum.
    Valve, float and porcelain cover have their own pivots for the hands."""
    def lip(x, y, radius, z):
        points = []
        for q, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
            for k in range(9):
                a = (q + k/8) * pi/2
                points.append((sx*(x-radius) + radius*cos(a), sy*(y-radius) + radius*sin(a), z))
        return points

    china, shadow, sky = '#F4F1E6', '#A8A6B6', '#538BBC'
    rubber, navy = '#3C344B', '#323D60'
    shell = Part('cistern')
    # A continuous rolled edge. Give the exposed inside a cool glaze.
    shell.loft([lip(*row) for row in [
        (239, 79, 22, 0), (246, 86, 26, 3), (249, 89, 27, 8), (250, 90, 28, 14),
        (250, 90, 28, 361), (249, 89, 27, 366), (246, 86, 24, 369),
        (242, 82, 20, 370), (238, 78, 18, 369), (235, 75, 15, 365),
        (234, 74, 14, 359)]], china, .49)
    shell.loft([lip(*row) for row in [(234, 74, 14, 359), (234, 74, 14, 22),
                                        (230, 70, 11, 15), (224, 64, 10, 13)]], '#D2DFE1', .36)
    shell.box((0, 0, 7), (477, 157, 14), 5, china, .48)
    # Sediment line, glazed foot and two brass fasteners.
    shell.loft([lip(234.4, 74.4, 14, 262), lip(233.6, 73.6, 14, 263),
                lip(233.6, 73.6, 14, 266), lip(234.4, 74.4, 14, 267)], '#ABC9D5', .4)
    for x in (-82, 82):
        shell.turn((x, 22, 14), [(0, 0), (13, 0), (12, 3), (0, 3)], rubber, n=20)
        shell.turn((x, 22, 17), [(0, 0), (9, 0), (9, 4), (7, 6), (0, 6)], BRASS, .77, n=6)
        shell.box((x, 22, 23), (10, 2, .5), .2, INK)
    # Fill column, overflow standpipe and a bent little rubber refill hose.
    shell.turn((-150, 0, 14), [(0, 0), (24, 0), (24, 13), (14, 17), (13, 292), (22, 295),
                               (22, 314), (18, 319), (0, 319)], '#638199', .51, n=32)
    shell.band((-150, 0, 0), 22, 320, 2.2, navy)
    shell.turn((-150, 0, 328), [(0, 0), (20, 0), (18, 6), (10, 9), (0, 9)], sky, .55)
    shell.turn((40, 12, 14), [(0, 0), (22, 0), (22, 8), (16, 12), (16, 271), (18, 273),
                               (18, 281), (16, 283), (12, 283), (12, 244), (0, 244)], PEARL, .42)
    shell.turn((40, 12, 267), [(0, 0), (12.2, 0), (12.2, 1), (0, 1)], INK, .16, n=24)
    shell.wire([(-139+179*sin(t*pi/2), 12*t, 316+34*sin(t*pi)-31*t*t) for t in
                (i/28 for i in range(29))], 5, rubber)
    shell.turn((117, -14, 14), [(0, 0), (39, 0), (39, 14), (36, 17), (0, 17)], rubber)
    shell.turn((117, -14, 31), [(0, 0), (38, 0), (39, 4), (35, 7), (14, 7), (10, 12), (0, 12)], '#D65958')
    shell.save()

    lid = Part('cistern-cap')
    lid.box((0, 0, .75), (520, 195, 28.5), 12, china, .57, segments=6)
    lid.box((0, 0, -13), (508, 184, 4), 1.9, shadow)
    lid.save()

    bob = Part('cistern_float')
    bob.turn((0, 0, 0), [(15, -21), (36, -21), (40, -17), (41, -13), (41, 13),
                          (38, 19), (35, 21), (16, 21), (15, 18), (15, -21)], '#F5A03C', .48)
    bob.band((0, 0, 0), 41, 0, 1.5, '#A05534', n=32)
    bob.save()

    feed = Part('cistern_feed')
    # Wall escutcheon and compression fittings. Front lies along -Y.
    feed.turn((0, 111, 0), [(0, 0), (41, 0), (41, 3), (38, 6), (23, 10), (16, 10),
                            (14, 7), (0, 7)], STEEL, .86, FRONT)
    feed.band((0, 111, 0), 34, 7, 1.3, '#7787A4', FRONT)
    feed.turn((0, 110, 0), [(0, 0), (10, 0), (10, 170), (19, 172), (20, 201),
                            (12, 206), (9, 228), (0, 228)], STEEL, .81, FRONT, n=32)
    for y in (-53, -98):
        feed.turn((0, y, 0), [(0, 0), (17, 0), (19, 2), (19, 12), (17, 14), (0, 14)], BRASS, .77, FRONT, n=6)
    feed.turn((0, -76, 0), [(0, 0), (15, 0), (15, 19), (17, 22), (17, 28), (0, 28)], STEEL, .78, n=16)
    feed.wire([(16*t*t, -76+68*(3*t*t-2*t**3), 26+136*t) for t in
               (i/32 for i in range(33))], 8, '#7F92AC', .7)
    for x, y, z in [(0, -76, 25), (16, -8, 150)]:
        feed.turn((x, y, z), [(0, 0), (14, 0), (16, 2), (16, 13), (12, 16), (0, 16)], STEEL, .8, n=8)
        feed.band((x, y, 0), 13.2, z+14, 1.2, INK, n=16)
    feed.save()

    key = Part('cistern_key')
    key.box((0, 0, 0), (83, 18, 36), 8.8, navy, .64, segments=5)
    key.box((0, -3, 0), (81, 17, 33), 8.3, '#3B85CC', .67, segments=5)
    key.turn((0, -10, 0), [(0, 0), (12, 0), (11, 3), (8, 4), (0, 4)], '#DEE7E6', .79, FRONT, n=32)
    key.box((0, -14, 0), (12, 1, 2.5), .46, '#425071')
    for s in (-1, 1):
        key.box((25*s, -11.5, 0), (17, 1, 4), .48, PEARL)
        for z in (-7, 7):
            key.box((25*s, -11.3, z), (19, 1, 1.5), .45, '#265591')
    key.save()


def washer():
    """A moulded washer bottle in the space ahead of the coolant bottle.
    The pivot is behind the mouth so the cap swings clear without coming off.
    The two sight strips scale together from the bottom mark."""
    milk, cream, shadow = '#E6E4D4', '#FFF5DE', '#ACAAB0'
    blue, navy, rubber = '#259DE2', '#175190', '#312D40'
    steel, dark, gold = '#BFC3D2', '#65627B', '#FFC244'
    tank = Part('washer-tank')
    # Cradle, lower lip and folded mounting ears on the outside rail.
    tank.box((0, 0, 7), (194, 237, 16), 6, dark)
    tank.box((0, 0, 17), (190, 231, 18), 6, rubber)
    # Skin the shell and mould seam around the opening. A solid box here
    # would hide the water as soon as the level fell past the shoulder.
    def shell(z, inset=0):
        return [(67*sx + (24-inset)*cos(t), 88*sy + (24-inset)*sin(t), z)
                for i, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1)))
                for t in ((i+j/13)*pi/2 for j in range(14))]

    def mouth(z):
        return [(43*cos(tau*i/56), 21+43*sin(tau*i/56), z) for i in range(56)]

    edges = [j*pi/12 for j in range(7)]
    lower = [shell(35.5-24*cos(t), 24-24*sin(t)) for t in edges]
    upper = [shell(164.5+24*sin(t), 24-24*cos(t)) for t in edges]
    tank.loft([mouth(11.5)] + lower + upper + [mouth(188.5)], milk, .37)
    tank.loft([shell(96.5), shell(98, -1.5), shell(100, -1.5)], shadow)
    tank.loft([shell(100, -1.5), shell(101, -1.5), shell(102.5)], cream)
    for y in (-79, 79):
        tank.box((101, y, 49), (65, 31, 9), 3, dark)
        tank.box((129, y, 68), (8, 31, 46), 3, steel)
        tank.turn((125, y, 77), [(0,-6), (7,-6), (8,-5), (8,0), (0,0)], dark, .66, X, 6)
        tank.box((84, y, 89), (18, 20, 137), 6, shadow)
    # Front and passenger side gauges recessed inside dark bezels.
    for side in (False, True):
        tank.frame((91, 0, 0) if side else (0, 112, 0),
                   Matrix.Rotation(-pi/2 if side else 0, 3, 'Z'))
        tank.box((0, 2, 99), (53, 10, 154), 5, cream)
        tank.box((0, 7, 99), (32, 5, 145), 2, shadow)
        tank.box((0, 9, 99), (23, 4, 137), 2, rubber)
        for i in range(11):
            span = 14 if i % 5 == 0 else 8
            tank.box((14+span/2, 8, 34+13*i), (span, 2, 3), .8, navy if i else '#D74D35', segments=1)
        tank.box((-14, 8, 43), (4, 3, 21), 1, '#E46441')
    tank.frame()
    # Small pump, wiring boot, clipped feed hose. Keep the filler hollow.
    tank.turn((-89, -55, 0), [(0,21), (17,21), (20,27), (20,106), (16,111),
                             (16,130), (8,130), (8,139), (0,139)], dark, n=24)
    for z in (35, 99):
        tank.band((-89, -55, 0), 20, z, 2.4, steel, n=24)
    tank.wire([(-89,-55,137), (-88,-55,159), (-83,-60,183), (-75,-79,193),
               (-68,-115,192), (-69,-228,182), (-71,-340,173), (-73,-350,168),
               (-92,-372,147), (-117,-382,140), (-145,-382,135)], 5, rubber)
    tank.box((-63,-93,189), (25,10,16), 2, dark)
    tank.box((-45,-84,190), (10,12,8), 2, steel)
    tank.turn((0, 21, 0), [(43,184), (68,184), (68,188), (63,192), (54,196),
                           (53,213), (57,214), (57,220), (55,222), (47,222),
                           (45,220), (45,190), (43,190), (43,184)], cream, .46, n=56)
    tank.turn((0, 21, 0), [(42,189), (45,189), (45,218), (44,218),
                           (42,210), (42,189)], rubber, n=56)
    # The liner and both outside sight glasses share the same zero and span.
    tank.turn((0, 21, 0), [(0,30), (43,30), (43,189), (42,189), (42,32), (0,32)],
              '#485A77', .22, n=56)
    tank.turn((0, 21, 0), [(0,32), (41.9,32), (41.9,33), (0,33)], '#272C46', n=56)
    for i in range(11):
        major = i % 5 == 0
        z = 34 + 13*i
        h = 1 if major else .47
        tank.turn((0, 21, 0), [(42,z-h), (42,z+h), (41.6,z+h), (41.6,z-h), (42,z-h)],
                  '#FFC85C' if major else '#829BBC', n=56)
    tank.band((0, 21, 0), 54, 205, 2, shadow)
    tank.band((0, 21, 0), 55, 216, 2, blue)
    tank.turn((0, -55, 0), [(0,181), (24,181), (24,199), (17,206),
                            (17,221), (14,223), (0,223)], shadow, n=32)
    tank.save()

    level = Part('washer-level')
    for side in (False, True):
        level.frame((91, 0, 0) if side else (0, 112, 0),
                    Matrix.Rotation(-pi/2 if side else 0, 3, 'Z'))
        level.box((0, 11, 65), (18, 4, 130), 1.6, '#24C5F5', .62)
        level.box((5, 13, 65), (2, 1, 127), .4, '#AEF5FF', .75, segments=1)
        level.box((0, 13, 128), (18, 2, 4), 1, '#E3FFFF')
    level.save()

    cap = Part('washer-cap')
    cap.box((0, 28, 8), (35, 72, 13), 6, navy)
    cap.turn((0, 0, 0), [(0,0), (19,0), (20,3), (20,15), (16,18), (0,18)], blue, n=32)
    cap.turn((0, 0, 0), [(0,17), (10,17), (10,20), (7,22), (0,22)], steel, .76, n=24)
    cap.box((0, 0, 22), (12, 2, 1), .5, dark, segments=1)
    cap.frame((0, 76, 0))
    cap.turn((0,0,0), [(0,-1), (57,-1), (60,1), (61,4), (61,14),
                       (59,18), (52,21), (0,21)], blue, .48, n=64)
    cap.band((0,0,0), 59, 2, 2, navy, n=56)
    cap.band((0,0,0), 47, 21, 1.4, navy, n=56)
    for i in range(36):
        a = tau*i/36
        cap.box((61*cos(a),61*sin(a),9), (4,5,12), 1.8, navy if i%3 == 0 else blue,
                .47, Matrix.Rotation(a,3,'Z'), segments=2)
    cap.box((0, 65, 12), (42, 33, 14), 6, gold)
    for y in (65, 71, 77):
        cap.box((0, y, 19), (28, 2, 2), .8, '#FFED83', segments=2)
    # Raised windshield and three fans of spray, readable without lettering.
    cap.wire([(-22,16,22),(-31,-4,22),(-15,-8,22),(0,-9,22),(15,-8,22),
              (31,-4,22),(22,16,22),(0,12,22),(-22,16,22)], 2.0, cream)
    cap.wire([(0,12,22),(-14,1,22)], 2.1, cream)
    for x in (-22, 0, 22):
        cap.wire([(x*.29,-14,22), (x*.5,-21,22), (x*.8,-24,22)], 1.9, cream)
        cap.ball((x, -30 if x else -33, 22), 2.6, cream, n=10)
    cap.save()


def toaster():
    """Enamel shell, two open wells, moving bread lift and shade dial.
    The appliance already sits at thirty degrees to the backsplash. Its
    push button has a separate origin at the centre of the blue paddle."""
    lavender, blue, steel = '#A69ADC', '#5A799A', '#CDD7E8'
    ink, dark, rubber = '#43464C', '#363442', '#30253F'
    yaw = Matrix.Rotation(pi / 6, 3, 'Z')

    def rim(w, d, r, height, cx=0, cy=0):
        points = []
        for corner, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
            for j in range(13):
                a = (corner + j / 12) * pi / 2
                points.append((cx + sx*(w/2-r) + r*cos(a), cy + sy*(d/2-r) + r*sin(a), height))
        return points

    body = Part('toaster')
    body.frame(rotation=yaw)
    for x in (-52, 52):
        for y in (-122, 122):
            body.turn((x, y, 0), [(0,0), (9,0), (11,2), (11,8), (9,10), (0,10)], rubber, n=20)
            body.band((x, y, 0), 11, 5, .7, ink, n=20)
    body.box((0, 0, 14), (138, 296, 17), 8, blue, .41, segments=5)
    body.box((0, 0, 21), (145, 302, 6), 3, dark)
    # The rolled outer wall curls back over the top to the two-piece deck.
    body.loft([rim(*p) for p in [
        (140, 295, 15, 19), (148, 302, 17, 20), (153, 305, 20, 24),
        (155, 306, 21, 29), (155, 306, 21, 101), (154, 305, 21, 111),
        (152, 303, 20, 119), (149, 300, 19, 127), (144, 296, 18, 135),
        (138, 290, 17, 142), (131, 283, 16, 147), (124, 275, 15, 151),
        (118, 266, 14, 153.5), (111, 258, 12, 153.5), (107, 254, 10, 152),
        (104, 251, 8, 150), (104, 251, 8, 148)]], lavender, .65)
    for height, hue in ((29, '#8178B5'), (31, '#D6CEFF')):
        body.loft([rim(155.6, 306.6, 21, height), rim(155.6, 306.6, 21, height+1.2)], hue)
    # Only a narrow border sits over the openings. Clear the deck between
    # the rims so the lift and the glowing wires remain visible from above.
    for side in (-1, 1):
        x = 22 * side
        body.loft([rim(54, 253, 7, 149, 27*side), rim(54, 253, 7, 150.5, 27*side),
                   rim(36, 231, 7, 150.5, x), rim(34, 229, 6, 149, x),
                   rim(33, 228, 6, 146, x)], steel, .85)
        body.loft([rim(33, 228, 6, 146, x), rim(33, 228, 6, 36, x),
                   rim(.1, .1, .04, 35, x)], '#342638', .29)
        for sign in (-1, 1):
            # The ribbon folds back on itself inside the slot.
            ribbon = []
            for j in range(31):
                ribbon.append((x + sign*15.4, -103 + j*6.85, 138 if j % 2 else 66))
            body.wire(ribbon, .86, '#733038', .42, n=6, glow=1)
            for j in range(7):
                y = -96 + 32*j
                body.wire([(x + sign*17, y, 139), (x + sign*12, y, 133),
                           (x + sign*11, y, 120), (x + sign*11, y, 59),
                           (x + sign*15, y, 42)], .85, '#99A1B7', .81, n=7)
        for y in (-119, 119):
            body.turn((x, y, 150), [(0,0), (2.4,0), (2,1.4), (0,1.4)], ink, n=12)
            body.box((x, y, 151.5), (2.5, .6, .25), .1, steel, segments=1)
        # Side vents, an inset end-panel line and a rolled crumb drawer.
        for j in range(9):
            body.box((side*77.55, 71+j*5, 49), (1, 2.5, 19), .49, ink, segments=2)
        for y in (-119, 119):
            body.wire([(side*xp, y, z) for xp, z in [(77.65,33), (77.65,102),
                       (77.1,111), (76,119), (74.5,127), (72,135), (69,142),
                       (65,147), (62,151), (59,153), (55,153.5)]], .76, '#8177B0', n=7)
    body.box((0, 148, 15), (108, 4, 11), 2, dark)
    body.box((0, 151, 15), (96, 4, 9), 2, steel)
    body.box((0, 154, 15), (38, 6, 6), 2, blue)
    body.box((0, -153, 75), (22, 3, 82), 1.4, '#8074A8')
    body.box((0, -154.6, 75), (17, 1.8, 79), .84, '#252237')
    for x in (-7.2, 7.2):
        body.box((x, -155.5, 75), (1.15, 1, 72), .46, STEEL)
    # Seven tactile stops with a larger centre mark. The window glows
    # alongside the elements and the dial can be read without tiny type.
    for j in range(-3, 4):
        a = j * pi / 5
        body.ball((-41-21*sin(a), -153.5, 67+21*cos(a)), 1.75 if j == 0 else 1.25, dark, n=8)
    body.turn((-41, -153, 67), [(0,0), (17,0), (18,1), (17,3), (0,3)], ink, .47, FRONT)
    body.turn((41, -153, 68), [(0,0), (9,0), (9,2), (7,3), (0,3)], steel, .77, FRONT)
    body.turn((41, -156, 68), [(0,0), (6,0), (6,1), (4,3), (0,4)], '#B6441D', .63, FRONT, glow=1)
    body.save()

    paddle = Part('toast-lever')
    paddle.frame(rotation=yaw)
    paddle.box((-.9, 7, 0), (12, 17, 8), 2, steel, .81)
    paddle.box((-.9, -1.6, 0), (49.5, 13, 18), 5, blue, .48, segments=6)
    paddle.box((-.9, -7.8, 0), (36, 1.5, 6), .74, '#446182')
    for i in range(-2, 3):
        paddle.box((-.9, i*1.52-1.6, 9), (34, .86, 1.2), .4, '#89A9CA', segments=2)
    paddle.save()

    lift = Part('toast-lift')
    lift.frame(yaw @ Vector((-.86, 160.18, -105.02)), yaw)
    lift.box((0, -130, 103), (8, 43, 8), 2, ink)
    lift.box((0, -109, 97), (49, 5, 5), 2, steel)
    for side in (-1, 1):
        x = side * 22
        for offset in (-6, 6):
            lift.box((x+offset, 0, 97), (3, 219, 6), 1.4, STEEL, .8)
        for y in range(-100, 101, 20):
            lift.box((x, y, 100), (18, 2.5, 2.5), 1, steel, .8, segments=2)
    lift.save()

    dial = Part('toast-dial')
    dial.turn((0, 0, 0), [(0,0), (14,0), (15,1), (15,10), (14,12),
                          (12,13), (0,13)], blue, .52)
    dial.band((0, 0, 0), 13.8, 12, .72, steel)
    for j in range(26):
        a = j*tau/26
        dial.box((15*cos(a), 15*sin(a), 6), (1.5, 1.6, 8), .7, '#829DBC',
                 .49, Matrix.Rotation(a, 3, 'Z'), segments=2)
    dial.box((0, 7, 13.5), (2.6, 10, 1.6), .7, GOLD)
    dial.save()


def bread():
    """One slice, centre at the grip. The curved crown clears the two wire guides."""
    part = Part('bread-slice')
    # Outline of a sandwich loaf. Start at the bottom and roll over
    # the shoulder, with a small tuck where the dough rose over the tin.
    half = [(0,-56), (36,-56), (42,-55.5), (46,-54), (48,-51), (49,-47),
            (49,17), (49.6,22), (50.8,24), (54.2,26), (56.4,29), (57,33),
            (56.6,37), (55,41), (51.5,45), (46,49), (38,52), (28,54.8),
            (18,56.5), (8,57.2), (0,57.5)]
    outline = half + [(-y,z) for y,z in half[-2:0:-1]]

    def contour(x, scale):
        return [(x, y*scale, z*scale) for y,z in outline]

    part.loft([contour(x,s) for x,s in [(-8,.958), (-7.7,.98), (-6.9,.995),
              (-5,1), (4,1), (6.9,.995), (7.7,.98), (8,.958)]], '#BB6329', .13)
    for face in (-1, 1):
        def pair(x, s, x2, s2, colour):
            rings = [contour(x*face,s), contour(x2*face,s2)]
            part.loft(rings if face > 0 else rings[::-1], colour, .08)
        pair(8, .958, 8.1, .92, '#E89743')
        pair(8.1, .92, 8.2, .89, '#F8BE6E')
        pair(8.2, .89, 8.2, .005, '#FFE3A6')
        last = len(part.points) - (1 if face > 0 else 2)*len(outline)
        indices = list(range(last, last+len(outline)))
        part.polys.append(indices if face > 0 else indices[::-1])
        # A few uneven crumb pockets, with a lighter rolled edge.
        for y,z,r in [(-33,24,3), (25,-9,2.2), (11,32,2.7), (-20,-38,2.3),
                      (32,-28,1.1), (-9,10,1.4), (15,28,1.2), (-26,26,1),
                      (4,-15,2), (-33,-7,1.7), (33,18,2), (5,42,1.5)]:
            centre = (face*8.2, y*face, z)
            part.turn(centre, [(0,0), (r,0), (r,.23), (.74*r,.37), (0,.37)],
                      '#EAC07D', .07, X if face > 0 else X.transposed(), n=9)
    part.save()


def main():
    global paint
    clear_scene()
    paint = make_mat('Paint', '#FFFFFF')
    tree = paint.node_tree
    color = tree.nodes.new('ShaderNodeVertexColor')
    color.layer_name = 'Paint'
    bsdf = next(n for n in tree.nodes if n.type == 'BSDF_PRINCIPLED')
    tree.links.new(color.outputs['Color'], bsdf.inputs['Base Color'])
    television()
    stereo()
    loudspeaker()
    lamps()
    end_table()
    beds()
    reading_chairs()
    tables()
    cistern()
    washer()
    toaster()
    bread()
    export_glb('pc_fittings.glb')


if __name__ == '__main__':
    main()
