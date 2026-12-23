"""Things that make music: a toy xylophone, the piano with its bench, sheet music, and a saxophone with its stand and case."""
from math import cos, exp, pi, sin, tau

import bmesh
from mathutils import Matrix, Vector
from mathutils.geometry import interpolate_bezier

from . import draw
from .kit import Prop, X, Y, curve, oblong, pad, soft, turned

FRONT = turned(x=90)                       # a plate drawn flat stands up and looks at -y
SIDE = turned(x=90, z=90)                  # ... at +x
BRASS = ('#E4AC59', 'brass')
CHROME = ('#D3D9DE', 'chrome')
RUBBER = ('#2F333B', 'rubber')


def board(p, at, outline, thick, r, paint, turn=None, holes=(), steps=3, hold=1.2, lip=None):
    """p.slab() for a large calm surface. A narrow frame of faces inside the rounded edge keeps the middle flat, so that
    the light does not swim over it. lip: how far the edges of the holes are rounded, if not to r."""
    bm = bmesh.new()
    rings = []
    for ring in (outline, *holes):
        verts = [bm.verts.new((x, y, -thick / 2)) for x, y in ring]
        rings += [bm.edges.new((verts[i - 1], v)) for i, v in enumerate(verts)]
    flat = bmesh.ops.triangle_fill(bm, edges=rings, use_dissolve=False, use_beauty=True)
    up = bmesh.ops.extrude_face_region(bm, geom=[g for g in flat['geom'] if isinstance(g, bmesh.types.BMFace)])
    for v in up['geom']:
        if isinstance(v, bmesh.types.BMVert):
            v.co.z += thick
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    rim = [e for e in bm.edges if e.is_manifold and e.calc_face_angle(0) > 1.2 and abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-6]
    inner = {(round(x, 2), round(y, 2)) for ring in holes for x, y in ring} if lip is not None else set()
    bored = {e for e in rim if all((round(v.co.x, 2), round(v.co.y, 2)) in inner for v in e.verts)}
    if bored:                                                  # only on top: nobody looks into a hole from below
        rim = [e for e in rim if e not in bored]
        bmesh.ops.bevel(bm, geom=[e for e in bored if e.verts[0].co.z > 0], offset=lip, segments=2, profile=.5, affect='EDGES', clamp_overlap=True)
    bmesh.ops.bevel(bm, geom=rim, offset=min(r, thick * .49), segments=steps, profile=.5, affect='EDGES', clamp_overlap=True)
    bm.normal_update()
    for way in (-1, 1):
        bmesh.ops.inset_region(bm, faces=[f for f in bm.faces if f.normal.z * way > .9999], thickness=hold, use_even_offset=False)
    p.add(bm, at, paint, turn)


# ---------- Maggie's xylophone ----------

BARS = (('#EF0101', 134, 200, 101, 98), ('#F55E00', 54, 116, 99, 96), ('#F5E200', -19, 37, 97, 95),
        ('#82D02F', -87, -35, 95, 94), ('#229BF1', -149, -101, 93, 93), ('#70386E', -200, -163, 91, 92))      # colour, x, half the length, top
RAIL = 60                                  # how far the two rails are from the middle: a bar rests where it does not ring


@draw('maggies-room/xylophone')
def xylophone(p: Prop):
    """A wooden trough on fat wheels. Six bars lie on two rails, each held by two round-headed pins. The pins are sunk into
    the bars: a finger and the mallet land on the flat top of a bar, where the old one was, and the script looks there too."""
    wood, blue, black = '#994F00', '#7290AD', '#000000'
    p.moving = ''
    lo, hi, foot = -175, 168, 24
    side = soft([(lo, 71), (lo, foot), (-86, foot), (-62, foot + 11), (90, foot + 11), (114, foot), (hi, foot), (hi, 71)], [9, 9, 12, 30, 30, 12, 9, 9], 3, True)
    for s in (-1, 1):
        board(p, (0, s * 74.5, 0), side, 13, 4, wood, FRONT)
    for x in (lo + 7, hi - 7):
        board(p, (x, 0, 0), soft([(-69, foot + 2), (69, foot + 2), (69, 69), (-69, 69)], 2, 2, True), 13, 3, wood, SIDE)
    p.box((-3.5, 0, 41), (322, 142, 6), 1, wood)
    wheel = [(0, -7), (24, -7), (28.6, -6.2), (30.6, -3.6), (31, 0), (30.6, 3.6), (28.6, 6.6), (25.4, 7.6), (22.4, 7.3), (20.8, 5.9), (19.8, 4.1), (18.2, 3.4),
             (12, 3.4), (10.8, 4.5), (10.2, 6.3), (9, 7), (0, 7)]
    for x in (-122.5, 150.5):
        for s in (-1, 1):
            out = turned(x=-90 * s)
            p.turn((x, s * 90, 31), wheel, blue, out, 34)
            p.turn((x, s * 90, 31), [(0, 6.5), (7.4, 6.5), (7.4, 8.4), (6.6, 9.9), (4.4, 10.8), (0, 11.2)], black, out, 18)
            p.turn((x, s * 81, 31), [(0, 0), (9, 0), (9, 3), (0, 3)], black, out, 16)

    for k, (colour, a, b, half, top) in enumerate(BARS):
        p.moving = f'bar {k + 1}'
        bores = [[(9.4 * cos(t), s * RAIL + 9.4 * sin(t)) for t in (tau * i / 18 for i in range(18))] for s in (-1, 1)]
        board(p, ((a + b) / 2, 0, (77 + top) / 2), oblong(b - a, 2 * half, 9, 4), top - 77, 5.5, colour, holes=bores, lip=1.2)
        for s in (-1, 1):
            at = ((a + b) / 2, s * RAIL, top)
            p.turn(at, [(9.6, -3.4), (8.8, -2.7), (5, -2.7)], black, n=18)
            p.turn(at, [(6.4, -3), (6.3, -2), (5.3, -1), (3, -.25), (0, 0)], CHROME, n=16)


@draw('maggies-room/xylophone rail front', 'maggies-room/xylophone rail back')
def xylophone_rail(p: Prop):
    """A pale strip that comes through both ends of the trough. A felt cord on it carries the bars."""
    p.box((0, 0, -2.5), (360, 15, 17), 2.5, 0, steps=3)
    p.box((0, 0, 7), (344, 9, 8), 3.4, ('#EFE6D2', 'velvet'), steps=3)


@draw('maggies-room/xylophone mallet')
def xylophone_mallet(p: Prop):
    """A round stick with a thick turned grip, and a rubber ball pushed onto the other end."""
    stick, grip, ball = (('old', i) for i in range(3))         # these paints have no colour in their names
    p.stand((0, 0, 15), X)
    p.turn((0, 0, 0), [(6, -48), (6.2, -30), (6, 10), (5.6, 88)], stick, n=20)
    p.turn((0, 0, 0), soft([(0, -90), (12, -90), (15, -84), (15, -66), (14, -65), (15, -64), (15, -59), (14, -58), (15, -57), (15, -52), (11, -43.5), (6, -43)],
                           [0, 4, 9, .8, .8, .8, .8, .8, .8, 7, 4, 0], 3), grip, n=34)
    neck = [(5.4, 83.4), (7.6, 83.4), (8.4, 84.4), (8.4, 88.4), (8.9, 90)]
    p.turn((0, 0, 0), neck + [(15 * cos(a), 103 + 15 * sin(a)) for a in (pi * (k / 20 - .28) for k in range(16)) if a < pi / 2] + [(0, 118)], ball, n=34)


# ---------- printed music ----------

INK = ('#2B2527', 'paper')
# The two clefs as strokes of a pen: right, up, width of the nib. The unit is the space between two lines of the staff.
TREBLE = [(-.1, -.55, .1), (-.48, .02, .22), (-.15, .62, .34), (.5, .62, .4), (.98, -.1, .42), (.62, -.85, .3), (-.2, -1.05, .22), (-1.05, -.6, .34),
          (-1.38, .3, .48), (-1, 1.3, .5), (-.25, 2.15, .42), (.38, 2.95, .42), (.58, 3.7, .34), (.32, 4.35, .16), (-.02, 4.05, .26), (-.16, 3.3, .28),
          (.02, 1.8, .2), (.28, -.4, .2), (.44, -1.75, .2), (.22, -2.45, .2), (-.25, -2.6, .16)]
BASS = [(-1.04, .05, .12), (-.86, .62, .18), (-.2, .98, .26), (.5, .72, .48), (.82, 0, .58), (.62, -.9, .46), (0, -1.8, .26), (-.95, -2.45, .08)]


class Pen:
    """Draws flat ink on a page. page(a, b) is the place of a point that lies a to the right and b up, just off the paper."""

    def __init__(self, p, page, paint=INK):
        self.p, self.page, self.paint = p, page, paint

    def shape(self, *faces):
        bm = bmesh.new()
        for points in faces:                        # each one anticlockwise
            bm.faces.new([bm.verts.new(self.page(a, b)) for a, b in points])
        bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=1e-4)
        self.p.add(bm, paint=self.paint)

    def line(self, a, b, c, d, w):
        s = Vector((d - b, a - c)).normalized() * w / 2
        self.shape([(a - s.x, b - s.y), (a + s.x, b + s.y), (c + s.x, d + s.y), (c - s.x, d - s.y)])

    def dot(self, a, b, r, high=None, tilt=0, n=14):
        ring = [(r * cos(t), (high or r) * sin(t)) for t in (tau * k / n for k in range(n))]
        self.shape([(a + x * cos(tilt) - y * sin(tilt), b + x * sin(tilt) + y * cos(tilt)) for x, y in ring])

    def stroke(self, points, a, b, size, steps=4):
        line = curve(points, steps)
        rim = []
        for i, q in enumerate(line):
            way = (line[min(i + 1, len(line) - 1)] - line[max(i - 1, 0)]).xy.normalized() * q.z / 2
            rim.append([(a + size * (q.x + k * way.y), b + size * (q.y - k * way.x)) for k in (-1, 1)])
        self.shape(*[[u[0], u[1], v[1], v[0]] for u, v in zip(rim, rim[1:])])

    def note(self, a, b, r, stem, w, up=True, hollow=False):
        """A tilted head and its stem. Answers where the stem ends."""
        if hollow:
            ring = []
            for t in (tau * i / 24 for i in range(25)):
                two = [(r * wide * cos(t), r * high * sin(t)) for wide, high in ((1, .72), (.78, .34))]
                ring.append([(a + x * .93 - y * .37, b + x * .37 + y * .93) for x, y in two])
            self.shape(*[[u[1], u[0], v[0], v[1]] for u, v in zip(ring, ring[1:])])
        else:
            self.dot(a, b, r, r * .72, .38, 18)
        side = a + (r * .95 - w / 2) * (1 if up else -1)
        self.line(side, b + (r * .3 if up else -r * .3), side, stem, w)
        return side, stem


@draw('sheet_music')
def sheet_music(p: Prop):
    """An open book of piano music: cloth boards with a round spine, a few leaves that bend into the fold, and a brass rod."""
    cover, paper, ink, gold = '#7A2432', '#FAF5E6', '#241C1C', '#D8AC3A'
    lean = Matrix.Rotation(-8 * pi / 180, 3, 'Y')

    def fall(d):
        """The leaves dive into the fold."""
        return 2 - 3.6 * exp(-(d - 3) / 4.6)

    p.moving = ''
    p.slab(lean @ Vector((0, 0, 111)), [(-5.4, -10), (-7.4, -7), (-8.2, -3), (-8.2, 3), (-7.4, 7), (-5.4, 10), (-3, 10), (-3, -10)], 222, 1, cover, lean, steps=3)
    p.tube([lean @ Vector((1.2, 0, z)) for z in (7, 215)], 2, (gold, 'brass'), n=12)
    for z in (7, 215):
        p.ball(lean @ Vector((1.2, 0, z)), 3, (gold, 'brass'), n=14)
    for side in (-1, 1):
        p.moving = 'folio front' if side < 0 else ''               # in the living room the left half turns
        leaf = lean @ Matrix.Rotation(-5 * side * pi / 180, 3, 'Z')
        flat = leaf @ SIDE
        edge = [(9, 0), (169, 0), (169, 222), (9, 222)]
        board(p, leaf @ Vector((-4, 0, 0)), soft([(y * side, z) for y, z in edge[::side]], [0, 7, 7, 0], 4, True), 4, 1.5, cover, flat)
        frame = [(y * side, z) for y, z in ((20, 11), (158, 11), (158, 211), (20, 211))]
        p.tube([leaf @ Vector((-5.9, y, z)) for y, z in soft(frame, 9, 4, True)], .9, gold, n=6, closed=True)
        for deep, out, low in ((2.5, 163, 5), (1.25, 162, 5.4), (0, 161, 5.8)):
            across = sorted(side * d for d in (3, 4.4, 6, 8, 10.5, 14, 20, out))
            p.sheet([[leaf @ Vector((fall(abs(y)) - deep, y, z)) for y in across] for z in (low, 222 - low)], paper, thick=1.1)

        pen = Pen(p, lambda a, b, leaf=leaf: leaf @ Vector((fall(abs(a)) + .12, a, b)), ink)
        left, right = (-150, -18) if side < 0 else (18, 150)
        if side < 0:                                               # the title, too small to read
            for a, b, z, w in ((-118, -98, 197.5, 4.6), (-94, -71, 197.5, 4.6), (-67, -50, 197.5, 4.6), (-104, -87, 188.2, 2.4), (-84, -64, 188.2, 2.4)):
                pen.shape([(x + (a + b) / 2, y + z) for x, y in oblong(b - a, w, w / 2, 3)])
        for system, low in enumerate((114, 24)):
            for k in range(5):
                pen.line(left, low + 4.8 * k, right, low + 4.8 * k, .9)
                pen.line(left, low + 34 + 4.8 * k, right, low + 34 + 4.8 * k, .9)
            for a in (left, (left + right) / 2, right):
                pen.line(a, low - .45, a, low + 53.65, 1.1)
            pen.stroke(TREBLE, left + 8.4, low + 38.8, 4.8)
            pen.dot(left + 8.4 - 2, low + 38.8 - 10.4, 1.6)
            pen.stroke(BASS, left + 8, low + 14.4, 4.8)
            pen.dot(left + 8 - 3.8, low + 14.2, 1.7)
            for b in (12, 16.8):
                pen.dot(left + 14.6, low + b, .9, n=10)
            ends = []
            for at, step in zip((.17, .3, .43, .58, .72, .85), (2, 4, 6, 5, 4, 2) if side < 0 else (4, 5, 7, 6, 4, 1)):
                b = low + 34 + (step + system) % 7 * 2.4
                ends.append(pen.note(left + (right - left) * at, b, 3.2, b + 15.5, 1.1))
            for one, two in (ends[0:2], ends[3:5]):
                pen.shape([(one[0] - .55, one[1] - 2.4), (two[0] + .55, two[1] - 2.4), (two[0] + .55, two[1] + .4), (one[0] - .55, one[1] + .4)])
            for at in (.22, .64):
                b = low + 4.8 + system * 2.4
                pen.note(left + (right - left) * at, b, 3.2, b + 14, 1.1)


# ---------- the piano and its bench ----------

BLUE = '#283DB3'


def turned_leg(p, x, y, low, high, r, n, fine):
    """A leg from the lathe: a round foot, a swelling with a ring at each end, and a vase under the square block."""
    foot = [(.68, 0), (.9, .018), (.96, .048), (.86, .08), (.66, .095)]
    ring = [(.66, .1), (.84, .108), (.84, .124), (.66, .133)]
    swelling = [(.62, .15), (.7, .35), (.87, .59), (.93, .67), (.8, .706)]
    collar = [(.8, .714), (1, .724), (1.05, .743), (1, .762), (.78, .772)]
    vase = [(.72, .785), (.85, .82), (1, .875), (1, .92), (.86, .958), (.76, .975)]
    line = [(0, 0)] + [q for part in (foot, ring, swelling, collar, vase) for q in curve(part, fine)] + [(.76, 1), (0, 1)]
    p.turn((x, y, low), [(a * r, b * (high - low)) for a, b in line], BLUE, n=n)


@draw('living-room/piano bench')
def piano_bench(p: Prop):
    """A bench with a buttoned velvet cushion on a lid. The music lies in the box under it."""
    light, velvet = '#7DCCEE', '#D64F90'
    for x in (-158, 158):
        for y in (-345, 345):
            turned_leg(p, x, y, 0, 288, 22, 26, 2)
            p.box((x, y, 322), (44, 44, 76), 4, BLUE, steps=3)
    for s in (-1, 1):
        for half, at, turn in ((326, (s * 163, 0, 0), SIDE), (139, (0, s * 350, 0), FRONT)):
            low = [(half * (1 - k / 6), 300 + 16 * sin(pi * k / 12) ** .7) for k in range(1, 12)]
            board(p, at, [(-half, 360), (-half, 300), *low[::-1], (half, 300), (half, 360)], 20, 3, BLUE, turn)
    p.stack((0, 0, 0), [(357, 366, 746, 12), (366, 372, 752, 15), (374, 380, 760, 19), (398, 380, 760, 19)], light, 2.5)
    p.stack((0, 0, 0), [(397, 371, 751, 15), (403, 371, 751, 15)], BLUE)
    p.stack((0, 0, 0), [(401.5, 380, 760, 19), (416, 380, 760, 19), (427, 369, 749, 14)], light, 2.5)

    buttons = [(x, y) for x in (-74, 74) for y in (-261, -87, 87, 261)]

    def tufts(q, n):
        up = max(n.z, 0)
        q.z += up * (13 * (1 - (q.x / 180) ** 2) * (1 - (q.y / 367) ** 4) - 2)
        for x, y in buttons:
            a, b = q.x - x, q.y - y
            r = max((a * a + b * b) ** .5, .1)
            q.z -= up * (21 * exp(-(r / 24) ** 2) + 7 * abs((a * a - b * b) / r ** 2) ** 8 * exp(-(r / 60) ** 2))

    bm = bmesh.new()
    pad(bm, (0, 0, 0), (358, 732, 104), (44, 44, 36), (36, 72, 12), tufts)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_center_median().z < -36], context='FACES')      # it goes on in the lid
    p.add(bm, (0, 0, 437), velvet)
    p.seam((0, 0, 429), (361, 735), 44, velvet)
    for x, y in buttons:
        p.turn((x, y, 477), [(12, 0), (12, 3.5), (10, 6), (5.5, 7.6), (0, 8)], velvet, n=20)
    for y in (-230, 230):
        p.box((-189, y, 400), (3, 60, 30), 1, BRASS)
        p.tube([(-190, y - 30, 400), (-190, y + 30, 400)], 3, BRASS, n=10)


def panel(p, x, frame, fields, low, high):
    """A front made as a joiner makes it: a frame, and in each opening a raised field with sloping edges."""
    y0, y1, z0, z1 = frame
    holes = [[(b, low), (a, low), (a, high), (b, high)] for a, b in fields]
    board(p, (x - 9, 0, 0), [(y0, z0), (y1, z0), (y1, z1), (y0, z1)], 18, 3.5, BLUE, SIDE, holes)
    for a, b in fields:
        w, h = b - a - 5, high - low - 5
        p.stack((x - 17, (a + b) / 2, (low + high) / 2), [(0, w, h, 3), (3, w, h, 3), (12, w - 56, h - 56, 2)], BLUE, 1.6, SIDE)


def caster(p, x, y):
    """A swivel plate, a fork that trails a little, and a fat wheel."""
    wheel, metal = '#555BCB', '#7583E7'
    p.box((x, y, 81), (62, 54, 7), 2.5, metal, steps=3)
    p.turn((x, y, 0), [(0, 64), (17, 64), (19, 67), (19, 72), (15, 78), (0, 78)], metal, n=24)
    for s in (-1, 1):
        p.slab((x, y + s * 20, 0), soft([(-22, 33), (-9, 20), (5, 33), (15, 70), (-15, 70)], [14, 14, 20, 3, 3], 4, True), 5, 1.6, metal, FRONT, steps=3)
        p.turn((x - 9, y + s * 22, 33), [(0, 0), (8, 0), (8, 2.4), (6, 4.6), (0, 5.2)], metal, turned(x=-90 * s), n=16)
    half = [(0, 15), (11, 15), (13, 12), (22, 11), (26, 14), (30, 13), (32.6, 8)]         # the hub, the hollow face and the round tyre
    p.turn((x - 9, y, 33), [(a, -b) for a, b in half] + [(33, 0)] + half[::-1], wheel, Y, n=30)


@draw('living-room/piano')
def piano(p: Prop):
    """An upright: two thick sides with curved arms on turned legs, framed fronts, a keybed, three pedals, a hinged top with a
    cloth on it. The room adds the lid and the music shelf, and the script the keys."""
    p.moving = ''
    top = '#229BF1'
    # The sides, each from one thick board: the case, the arm and the toe that the leg stands on.
    arm = curve([(310, 690), (306, 722), (291, 744), (267, 757), (247, 771), (238, 793), (230, 817), (210, 834), (182, 840)], 5)
    side = (soft([(12, 1160), (-254, 1160), (-254, 84), (310, 84), (310, 152), (238, 164), (12, 146), (12, 586), (226, 560), (310, 560), (310, 690)],
                 [0, 6, 6, 14, 12, 30, 50, 46, 30, 10, 0], 6) + [tuple(q) for q in arm[1:]] + soft([(182, 840), (12, 840), (12, 1160)], 12, 4)[1:-1])
    for s in (-1, 1):
        board(p, (0, s * 696.5, 0), side, 57, 9, BLUE, FRONT, steps=4)
        p.stack((-121, s * 724, 640), [(0, 200, 940, 3), (2, 200, 940, 3), (6, 172, 912, 2)], BLUE, 1.4, turned(x=-90 * s))
        turned_leg(p, 269, s * 696.5, 160, 562, 29, 30, 3)
        for x in (-208, 268):
            caster(p, x, s * 696.5)

    # The fronts above and below the keys, and the board behind them.
    thirds = ((-640, -238), (-208, 208), (238, 640))
    panel(p, 12, (-669, 669, 836, 1150), thirds, 876, 1122)
    panel(p, 12, (-669, 669, 176, 640), thirds, 212, 596)
    p.box((-12, 0, 620), (16, 1330, 1060), 0, BLUE)
    p.box((-244, 0, 620), (12, 1330, 1060), 1, BLUE)
    for y in (-450, -150, 150, 450):
        p.box((-252, y, 620), (16, 60, 1060), 3, BLUE, steps=3)
    p.box((-121, 0, 92), (250, 1330, 14), 2, BLUE)

    # The rail at the bottom, with a slot for each pedal.
    slots = [[(y + a, b + 130) for a, b in oblong(30, 40, 9, 4)][::-1] for y in (-62, 0, 62)]
    board(p, (6, 0, 0), [(-669, 85), (669, 85), (669, 182), (-669, 182)], 34, 7, BLUE, SIDE, slots)
    p.box((-10, 0, 130), (3, 190, 60), 0, ('#1C1A20', 'dull_plastic'))
    for y in (-62, 0, 62):
        edge = curve([(-66, 7.5), (-20, 8), (0, 10), (20, 15.5), (36, 17.5), (48, 13), (53, 0)], 4)
        p.slab((55, y, 130), [(a, -b) for a, b in edge] + [(a, b) for a, b in edge[-2::-1]], 11, 4.8, BRASS, turned(y=9), steps=4)

    # The keybed, and behind the keys the rail that carries the lid. One line, pulled along the whole width.
    bed = soft([(-10, 628), (222, 628), (233, 640), (233, 688), (226, 697), (62, 697), (62, 727), (65, 730), (65, 757), (60, 767), (14, 841), (-10, 841)],
               [0, 10, 10, 6, 5, 0, 0, 2, 4, 6, 6, 0], 4, True)
    board(p, (0, 0, 0), bed, 1336, 1, BLUE, FRONT, hold=4)
    p.box((235, 0, 674), (12, 1334, 68), 4.5, BLUE, steps=3)
    p.tube([(233, -667, 634), (233, 667, 634)], 7, BLUE, n=14, caps=False)
    p.box((62.5, 0, 728), (4, 1326, 8), 1.6, ('#B3263B', 'velvet'), steps=3)
    p.tube([(68.5, -650, 763.5), (68.5, 650, 763.5)], 3.6, BRASS, n=12)

    # The music shelf rests on two brackets, and a leaning board holds the book.
    for y in (-150, 150):
        p.slab((0, y, 0), soft([(10, 938), (10, 884), (22, 886), (40, 916), (92, 929), (92, 938)], [0, 0, 6, 26, 5, 0], 5, True), 15, 2.5, BLUE, FRONT, steps=3)
    rest = turned(y=-7.5) @ SIDE
    board(p, (66, 0, 1002), soft([(-186, -57), (186, -57), (186, 56), (-186, 56)], [2, 2, 40, 40], 6, True), 9, 3, BLUE, rest)

    # The top is a folded board. A cornice carries it.
    p.stack((0, 0, 0), [(1134, 270, 1452, 6, -121), (1142, 274, 1460, 8, -119), (1150, 276, 1464, 8, -118),
                        (1160, 294, 1484, 10, -109), (1168, 296, 1488, 10, -108)], BLUE, 2)
    for x0, x1 in ((-310, -152.5), (-149.5, 40)):
        board(p, ((x0 + x1) / 2, 0, 1181.5), oblong(x1 - x0, 1500, 7, 4), 29, 6.5, top, steps=4)
    for y in (-600, 600):
        for x in (-168, -134):
            p.box((x, y, 1196), (30, 74, 1.6), .5, BRASS)
        p.tube([(-151, y - 37, 1196.4), (-151, y + 37, 1196.4)], 3, BRASS, n=10)

    # The cloth, drawn flat first: right, and forwards from the edge of the top. Its lines run round the hanging end.
    cream, lime = ('#FFFBD0', 'linen'), ('#A9C219', 'linen')

    def cloth(y, s):
        bend = 7
        if s < 0:
            return Vector((38 + s, y, 1200))
        if s < bend * pi / 2:
            return Vector((38 + bend * sin(s / bend), y, 1200 - bend * (1 - cos(s / bend))))
        fall = s - bend * pi / 2
        return Vector((45 + (2.2 * sin(y / 34) + 1.2 * sin(y / 15 + 1)) * fall / 120, y, 1193 - fall))

    quarter = (0, 1.5, 3, 5, 8, 12, 17, 23, 30, 38, 46, 55, 64, 73, 82, 90)
    left = [(-1, b) for b in (-346, -250, -120, -20)] + [(-cos(pi * k / 180), sin(pi * k / 180)) for k in quarter]
    way = left + [(-a, b) for a, b in left[-2::-1]]
    bm, grid, share = bmesh.new(), [], (0, .02, .04, .06, .085, .12, .2, .35, .55, .79, .86, .93, 1)
    for k in share:
        grid.append([bm.verts.new(cloth(356 * k * a, 134 * k * b if b >= 0 else b)) for a, b in way])
    for i in range(1, len(share)):
        for j in range(1, len(way)):
            bm.faces.new((grid[i][j - 1], grid[i][j], grid[i - 1][j], grid[i - 1][j - 1])).material_index = share[i] > .8
    bmesh.ops.dissolve_degenerate(bm, edges=list(bm.edges), dist=.01)
    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=.01)
    bmesh.ops.solidify(bm, geom=list(bm.faces), thickness=1.8)
    p.add(bm, faces=lambda f: lime if f.material_index else cream)
    p.tube([cloth(355 * a, 134 * b if b >= 0 else b) - Vector((0, 0, 1)) for a, b in way], 2.2, lime, n=8)


@draw('living-room/moving piano lid')
def piano_lid(p: Prop):
    """The board that falls over the keys. It has a rolled front edge, and a brass line on the side that you see when it is open."""
    line = soft([(-76.5, 10), (-76.5, -6), (36, -7), (50, -10), (58, -20), (72, -19), (77, -6), (74, 10)], [3, 3, 20, 14, 8, 9, 12, 9], 5, True)
    board(p, (0, 0, 0), line, 1334, 2, 0, FRONT, hold=3)
    p.tube([(x - 21, y, -7) for x, y in oblong(84, 1270, 12, 4)], .9, BRASS, n=6, closed=True)
    for y in (-600, 600):
        p.turn((64, y, -19.5), [(0, -3), (5.5, -3), (7, -1.6), (7, 1), (0, 1)], RUBBER, n=16)


@draw('living-room/piano music ledge')
def piano_ledge(p: Prop):
    """A narrow shelf with a lip that keeps the music from sliding off."""
    board(p, (0, 0, 0), soft([(-46.5, -200), (47, -200), (47, 200), (-46.5, 200)], [0, 14, 14, 0], 5, True), 10, 3.4, 0)
    p.box((47.2, 0, 2.4), (6, 372, 13), 2.8, 0, steps=3)


@draw('living-room/piano key block south', 'living-room/piano key block north')
def piano_key_block(p: Prop):
    """The thin block between the last key and the arm. Its front is lower: there the edge of the closed lid comes down."""
    board(p, (0, 0, 0), soft([(-77, -22.5), (77, -22.5), (77, 6), (57, 10), (40, 22.5), (-77, 22.5)], [2, 4, 8, 14, 16, 2], 5, True), 5, 1.6, 0, FRONT)


# ---------- Lisa's things ----------

CASE = soft([(18, 0), (54, 96), (113, 305), (181, 607), (47, 607), (-47, 378), (-172, 366), (-181, 292), (-134, 196), (-124, 100), (-122, 0)],
            [56, 200, 300, 52, 60, 24, 50, 70, 80, 120, 48], 7, True)               # the outline of the case: across, up


def case_ring(inset):
    """The outline of the case, that much further in."""
    out = []
    for i, q in enumerate(CASE):
        way = (Vector(CASE[(i + 1) % len(CASE)]) - Vector(CASE[i - 1])).normalized()
        out.append((q[0] - way.y * inset, q[1] + way.x * inset))
    return out


def case_side(x, z):
    """How far the padded side stands out at a place: flat in the middle, round towards the rim, nothing outside of it."""
    q, near, inside = Vector((x, z)), 99, False
    for i, b in enumerate(CASE):
        a, b = Vector(CASE[i - 1]), Vector(b)
        inside ^= (a.y > z) != (b.y > z) and x < a.x + (b.x - a.x) * (z - a.y) / (b.y - a.y)
        near = min(near, (q - a.lerp(b, min(1, max(0, (q - a).dot(b - a) / (b - a).length_squared)))).length)
    return 23 + (900 - (30 - min(near, 30)) ** 2) ** .5 if inside else 0


@draw('lisas-room/sax case')
def sax_case(p: Prop):
    """A padded bag in the shape of the horn. A zip runs all the way round, and webbing frames two flat pockets on each side."""
    cloth, grey, black = '#555BCB', '#8A9197', '#000000'
    p.stand(turn=turned(z=47))
    edge = [(0, 23), (2, 34), (8, 43.4), (17, 50), (25, 52.6), (30, 53), (31.5, 53)]          # further in, further out
    p.loft([[(x, y * s, z) for x, z in case_ring(d)] for s, line in ((1, edge[::-1]), (-1, edge)) for d, y in line], cloth)
    tape = [(0, 20), (1.6, 19.4), (2.2, 17.5), (2.2, 5), (.4, 4), (.4, -4), (2.2, -5), (2.2, -17.5), (1.6, -19.4), (0, -20)]
    p.loft([[(x, y, z) for x, z in case_ring(-d)] for d, y in tape], grey, caps=False)
    p.tube([(x, 0, z) for x, z in case_ring(-1)], 2.4, black, n=6, closed=True)
    out = turned(y=-67)                                                                  # the slope of the neck, where the slider waits
    p.box(Vector((-6, 0, 478)) + out @ Vector((0, 0, 3.5)), (17, 15, 7), 2.5, grey, out, steps=3)
    p.slab(Vector((-6, 0, 478)) + out @ Vector((-20, 0, 5)), oblong(32, 11, 5), 3, 1.2, grey, out, holes=[[(x + 8, y) for x, y in oblong(9, 5, 2.4, 3)]], steps=3)
    for s in (-1, 1):
        p.tube([(x, s * 22.6, z) for x, z in case_ring(-.6)], 2.8, cloth, n=8, closed=True)
        for outline, r in (([(-104, 117), (-45, 109), (-45, 142), (-32, 217), (-17, 281), (-8, 320), (-66, 345), (-146, 342), (-154, 292), (-108, 196)],
                            [16, 9, 60, 99, 99, 9, 30, 34, 60, 70]),
                           ([(-29, 107), (32, 98), (84, 287), (13, 314), (-2, 278), (-15, 216), (-29, 140)], [9, 16, 12, 9, 99, 99, 60])):
            board(p, (0, s * 53, 0), soft(outline, r, 5, True), 12, 5, cloth, FRONT)
        for path, wide in (([(-124.5, 110), (47, 84)], 10), ([(-37, 100), (-37, 142), (-23, 220), (-9, 281), (2, 325)], 12),
                           ([(-96, 371), (-58, 354), (2, 328), (108, 288)], 10)):
            line, rows = curve(path, 28 // (len(path) - 1)), []
            for i, q in enumerate(line):
                way = (line[min(i + 1, len(line) - 1)] - line[max(i - 1, 0)]).normalized()
                across = Vector((way.y, -way.x)) * wide / 2
                out = max(case_side(q.x, q.y), 22)
                rows.append([(q.x + across.x * a, s * (out + b), q.y + across.y * a) for a, b in ((-1, -1), (-1, 3), (-.8, 4.4), (.8, 4.4), (1, 3), (1, -1))])
            p.loft(rows, grey)
        # The latch of the bigger pocket.
        slant = turned(x=90) @ turned(z=-13)
        p.slab((-34, s * 60, 260), oblong(24, 50, 6), 6, 2.4, grey, slant, steps=3)
        p.slab((-34, s * 63.4, 260), oblong(13, 36, 5), 4, 1.6, grey, slant, steps=3)
        # A soft handle that hangs between two round fittings.
        bow = curve([(95, s * 57, 349), (120, s * 57, 341), (146, s * 49, 320), (166, s * 38, 291), (177, s * 28, 258), (179, s * 24, 224), (173, s * 28, 191),
                     (161, s * 36, 163), (146, s * 45, 137), (128, s * 53, 113), (108, s * 57, 102), (84, s * 58, 108), (58, s * 58, 128), (34, s * 57, 145)], 3)
        p.tube(bow, 6.5, cloth, n=12)
        p.tube(bow[10:26], [7, 9.6, *[10.5] * 12, 9.6, 7], cloth, n=14)
        for x, z in ((95, 349), (34, 145)):
            p.turn((x, s * 53, z), [(0, 0), (20, 0), (20, 6.8), (18.8, 8), (17, 8.4), (16, 11.4), (12.6, 14.4), (7, 16.2), (0, 16.8)], grey, turned(x=-90 * s), n=28)
        p.slab((124, s * 56, 581), oblong(26, 32, 6), 7, 2.4, grey, turned(x=90) @ turned(z=-15), steps=3)
    top = curve([(124, -56.5, 578), (127, -57.5, 604), (130, -55, 624), (133, -44, 634), (133, 0, 635.5),
                 (133, 44, 634), (130, 55, 624), (127, 57.5, 604), (124, 56.5, 578)], 5)
    p.tube(top, 9, cloth, n=12, flat=.34)
    p.tube(top[16:25], [8, 10.4, *[11] * 5, 10.4, 8], cloth, n=16, flat=.46)
    p.slab((150, 0, 447), oblong(60, 24, 6), 8, 3, grey, turned(y=90 - 14) @ turned(z=90), steps=3)


def knob(p, at, r, height, paint, turn, lobes=8):
    """A clamping knob for a thumb and two fingers."""
    edge = [(r * (1 + .07 * cos(lobes * a)) * cos(a), r * (1 + .07 * cos(lobes * a)) * sin(a)) for a in (tau * k / (lobes * 6) for k in range(lobes * 6))]
    p.slab(at, edge, height, height * .22, paint, turn, steps=3)


@draw('lisas-room/music stand')
def music_stand(p: Prop):
    """A bent metal desk with a rolled edge, on a rod that slides in a tube. Three legs with rubber feet carry it."""
    purple, light, paper = '#8C5399', '#A2C4EC', ('#FBF6DC', 'paper')
    # The desk, from the front edge of its lip over the fold to the top. It narrows at its round corners.
    bend = [Vector(q) for q in soft([(206, 862), (140, 796), (-162, 1145)], [0, 13, 0], 6)]
    far = [0]
    for a, b in zip(bend, bend[1:]):
        far.append(far[-1] + (b - a).length)
    corner = [32 * (1 - cos(pi / 2 * k / 7)) for k in range(8)]
    rows = []
    for at in sorted({*corner, *(far[-1] - c for c in corner), *far[1:-1]}):
        k = next(i for i in range(1, len(far)) if far[i] >= at - 1e-6)
        x, z = bend[k - 1].lerp(bend[k], (at - far[k - 1]) / (far[k] - far[k - 1]))
        half = 229 + (32 ** 2 - max(0, 32 - min(at, far[-1] - at)) ** 2) ** .5
        rows.append([(x, half * u, z) for u in (-1, -.5, 0, .5, 1)])
    p.sheet(rows, purple, thick=3)
    p.tube([row[0] for row in rows] + [row[-1] for row in rows[::-1]], 4, purple, n=10, closed=True)

    # Everything that lies on the desk or behind it: to the right, up the slope, out towards the reader.
    slope = Matrix(((0, -.654, .7565), (1, 0, 0), (0, .7565, .654)))
    fold = Vector((140, 0, 796))

    def on(a, b, c):
        return fold + slope @ Vector((a, b, c))

    for a in (-150, 150):
        p.tube([on(a, b, -4) for b in (50, 70, 400, 420)], 6, purple, n=10, flat=.5, ref=(0, 1, 0))
    p.slab(on(0, 200, -6), oblong(130, 96, 16), 7, 2.5, purple, slope, steps=3)
    for a in (-46, 46):
        for b in (172, 228):
            p.screw(on(a, b, -9), 6, CHROME, slope @ turned(x=180))
    for s in (-1, 1):
        p.slab((7, s * 17, 906), soft([(-2, -23), (30, -4), (0, 30), (-23, 2)], [16, 2, 2, 16], 5, True), 8, 2, purple, FRONT, steps=3)
    p.turn((7, 0, 906), [(0, -13), (16, -13), (17, -12), (17, 12), (16, 13), (0, 13)], purple, Y, n=28)
    p.turn((7, 0, 906), [(0, 21), (10, 21), (10, 23), (7, 26), (0, 27)], CHROME, turned(x=90), n=20)
    p.turn((7, 0, 906), [(0, 20), (6, 20), (6, 30), (0, 30)], CHROME, Y, n=14)
    knob(p, (7, 35, 906), 15, 13, purple, Y)

    # The rod, the collar with its clamp, and the tube.
    p.turn((7, 0, 0), [(0, 560), (14, 560), (14, 893), (11, 899), (0, 900)], purple, n=28)
    p.turn((8, 0, 0), soft([(13, 578), (24.5, 578), (24.5, 611), (19, 616), (13, 616)], [0, 3, 6, 3, 0], 4), purple, n=36)
    p.turn((8, 0, 576), [(0, 20), (7, 20), (7, 40), (0, 40)], CHROME, Y, n=16)
    knob(p, (8, 43, 576), 15.5, 14, purple, Y)
    p.turn((8, 0, 0), soft([(0, 188), (18, 188), (26, 194), (29, 203), (29, 222), (25, 229), (25, 570), (26.5, 573), (26.5, 584), (24, 588), (0, 588)],
                           [0, 5, 6, 6, 5, 5, 2, 2, 2, 2, 0], 3), light, n=36)
    for x, y in ((203, 146), (-203, 123), (10, -243)):
        way = Vector((x - 8, y, 0)).normalized()
        path = [Vector((8, 0, 212)) + way * 14, Vector((8, 0, 210)) + way * 30, Vector((8, 0, 198)) + way * 46,
                Vector((x, y, 12)).lerp(Vector((8, 0, 210)), .55), Vector((x, y, 10))]
        p.tube(curve(path, 6), 10, purple, n=16)
        p.tube([Vector((8, 0, 212)) + way * 18, Vector((8, 0, 208)) + way * 37], 14, purple, n=20)
        slant = (path[4] - path[3]).normalized()
        p.tube([path[4] - slant * 32, path[4] - slant * 28, path[4] - slant * 2, path[4] + slant * 6], [11.5, 13, 13, 11], RUBBER, n=16)

    # Three loose sheets lean against each other. The one in front has the notes that Lisa practises.
    def lift(a, b, c):
        return c + 9 * max(0, (a - b * .2 + 40) / 120) ** 3 * max(0, (b - 150) / 170) ** 2           # the free corner curls

    for left, low, wide, c, tilt in ((-90, 27, 190, 1.5, 1.2), (-122, 44, 191, 3.4, -.8), (-185, 5, 215, 5.4, 0)):
        turn = Matrix.Rotation(tilt * pi / 180, 2)
        spots = [[turn @ Vector((wide * u / 8 - wide / 2, 320 * v / 10 - 160)) + Vector((left + wide / 2, low + 160)) for u in range(9)] for v in range(11)]
        p.sheet([[on(q.x, q.y, lift(q.x, q.y, c)) for q in row] for row in spots], paper, thick=1)
    pen = Pen(p, lambda a, b: on(a, b, lift(a, b, 5.55)))
    left, wide = -169, 184
    for top in (270, 180, 90):
        for k in range(3):
            pen.line(left - 1.2, top - 17 * k, left + wide + 1.2, top - 17 * k, 2.4)
        for a in (left, left + wide):
            pen.line(a, top + 1.2, a, top - 35.2, 2.4)
    pen.note(left + wide * .19, 237, 8.6, 285, 2.6)
    pen.note(left + wide * .63, 243.5, 8.6, 275, 2.6, hollow=True)
    a, b = pen.note(left + wide * .19, 130, 8.6, 171, 2.6)
    pen.stroke([(0, -2.7, 5.4), (4, -10, 4.5), (9, -18, 3.5), (9.5, -26, 1)], a + .5, b, 1)
    one, two = pen.note(left + wide * .52, 134, 8.6, 172, 2.6), pen.note(left + wide * .665, 147, 8.6, 186, 2.6)
    pen.shape([(one[0] - 1.3, one[1] - 5), (two[0] + 1.3, two[1] - 5), (two[0] + 1.3, two[1] + 1.5), (one[0] - 1.3, one[1] + 1.5)])
    pen.note(left + wide * .6, 73, 8.6, 41, 2.6, up=False)
    pen.note(left + wide * .83, 74, 8.6, 104, 2.6)


# ---------- the saxophone ----------

def facing(out, along=(0, 0, 1)):
    """A turn for something drawn flat: its z looks along `out`, and its x lies as near to `along` as it can."""
    out, along = Vector(out).normalized(), Vector(along)
    along = (along - out * out.dot(along)).normalized()
    return Matrix((along, out.cross(along), out)).transposed()


@draw('saxophone')
def saxophone(p: Prop):
    """An alto. The body is one long cone that bends into a wide bell. Cups on rods close its holes, and the fingers of the
    right side have pearls. The tip of the mouthpiece and the bell keep their places: the script plays there."""
    brass, key, leather, black, pearl = '#E8B83A', '#C9952A', '#5A3A10', '#1E1A1A', '#F4F1E6'
    up, east, north = Vector((0, 0, 1)), Vector((1, 0, 0)), Vector((0, 1, 0))

    def wall(z):                                               # the radius of the body
        return 14.5 + (690 - z) * .0355

    def away(turn):                                            # degrees from the player's right, round towards the bell
        return Vector((cos(turn * pi / 180), sin(turn * pi / 180), 0))

    def spot(turn, z, off=0):                                  # a place on the body, or that far from it
        return away(turn) * (wall(z) + off) + up * z

    # The body and the bow.
    bow = [(52 - 52 * cos(a), 115.5 - 60 * sin(a), 35 + .8 * a) for a in (pi * k / 20 for k in range(21))]
    line = [(0, 690, 14.5), (0, 155, wall(155)), *bow, (104, 160, 38.4)]
    p.tube([(0, y, z) for y, z, _ in line], [r for _, _, r in line], brass, n=32, caps=False)

    # The bell, as rings around its middle line: up its outside, over the rolled rim, and down its inside into the dark.
    def flare(d):
        return 88 - .02 * d - 34 * (1 - exp(-d / 46)) - 10 * (1 - exp(-d / 6))

    rings = [(d + 5, flare(d), brass) for d in (289, 175, 115, 82, 60, 44, 31, 21, 14, 9, 5.5, 2.8, 0)]
    rings += [(2.8 - 3.3 * sin(a), 88.3 + 3.3 * cos(a), key) for a in (pi * k / 180 for k in range(-60, 201, 37))]
    for i, d in enumerate((1.4, 4, 8, 13.5, 21, 31, 44, 62, 86, 118, 160)):
        t = max(0, (i - 3) / 7) ** .8
        tone = '#%02X%02X%02X' % tuple(round(a + (b - a) * t) for a, b in ((201, 30), (149, 18), (42, 6)))
        rings.append((d + 5, flare(d) - 1.6, (tone, 'brass') if t else key))
    bm, rows = bmesh.new(), []
    for deep, r, _ in rings:
        lean = max(172 - deep, 0)
        middle, across = Vector((0, 104 + .0004024 * lean ** 2, 452 - deep)), Vector((0, 1, -.0008048 * lean)).normalized()
        rows.append([bm.verts.new(middle + (east * cos(a) + across * sin(a)) * r) for a in (tau * k / 48 for k in range(48))])
    for i in range(1, len(rows)):
        for k in range(48):
            bm.faces.new((rows[i - 1][k - 1], rows[i - 1][k], rows[i][k], rows[i][k - 1])).material_index = i
    bm.faces.new(rows[-1]).material_index = len(rows) - 1
    p.add(bm, faces=lambda f: rings[f.material_index][2])

    # Ferrules over the joints, a plate that guards the bow, and the brace between the body and the bell.
    for y, z, r, half in ((0, 151, wall(151), 6), (104, 157, 38.3, 6), (0, 683, 14.7, 11)):
        edge = [(r - 2, half), (r + 2.9, half - .2), (r + 4, half - 2), (r + 2.3, half - 3.8)]
        p.turn((0, y, z), [(a, -b) for a, b in edge] + edge[::-1], key, n=round(r * .45) + 13)
    p.tube([(0, 52 + 88 * cos(a), 115.5 + 95.9 * sin(a)) for a in (pi * k / 180 for k in range(222, 319, 12))],
           [6, 11.5, 14, 14.4, 14.4, 14.4, 14, 11.5, 6], key, n=14, flat=.14)
    p.turn((0, 44.6, 318), [(11 + 2.8 * cos(a), 2.8 * sin(a)) for a in (tau * k / 9 for k in range(10))], key, X, n=22)
    for y0, y1, s in ((26.5, 33, 1), (62, 56, -1)):
        p.tube([(0, y0, 318), (0, y1, 318)], [3.6, 2.4], key, n=12, caps=False)
        p.turn((0, y0, 318), [(9.5, -1.6), (9.5, .8), (8.6, 1.9), (4.8, 2.9), (3.4, 4.6)], key, turned(x=-90 * s), n=16)

    def rod(a, b, r=2.7, paint=key, caps=True):
        p.tube([a, b], r, paint, n=10, caps=caps)

    def post(at, foot, axis=(0, 0, 0)):                        # holds a rod: a round foot, a stem, and a ball around the rod
        out = Vector((at.x - axis[0], at.y - axis[1], 0))
        far = out.length
        line = [(5, foot - 2), (5, foot + .7), (2.7, foot + 1.6), (2.6, far - 2.9), (4.1, far - .5), (3.4, far + 2.4), (0, far + 4)]
        p.turn(Vector((axis[0], axis[1], at.z)), line, key, facing(out), n=10)

    def touch(at, out, along, half, wide, corner=None):        # where a finger presses
        p.slab(at + Vector(out).normalized() * 1.7, oblong(2 * half, 2 * wide, corner or wide, 3), 3.6, 1.3, key, facing(out, along), steps=2)

    def cup(foot, out, r, arm, lift=0, end=2.4):
        """A key on its hole: the rim of the hole, a leather pad, and a round cup with a low dome. `arm` leads from there to
        a rod, or it gets thin and ends in a touch. Answers the top of the cup."""
        out = Vector(out).normalized()
        turn, n, h = facing(out), 16 if r < 11 else 20 if r < 16 else 24, 2.6 + lift
        p.turn(foot, [(r - 2, -r * .5), (r - 2, 2.6)] + [(0, 2.6)] * bool(lift), [brass, leather], turn, n)      # dark inside, if it stands open
        line = [(0, h), (r - .6, h), (r - .6, h + 1.3), (r + .4, h + 1.5), (r + .4, h + 3), (r - 1.4, h + 4.2)]
        top = h + 4.6 + r * .06
        if r > 11:
            line += [(r * .76, h + 3.4), (r * .55, top - .5)]
        line.append((0, top))
        p.turn(foot, line, [leather] * 2 + [key] * len(line), turn, n)
        crown = foot + out * top
        p.tube([crown - out * 2.6, crown + out * .4, *arm], [2, 2.8] + [3] * (len(arm) - 1) + [end], key, n=10, caps=False)
        return crown

    # The neck with its cork, the ring of the octave key around its foot, and the key's arm over its back.
    neck = interpolate_bezier(Vector((0, 0, 688)), Vector((0, 3, 761.5)), Vector((0, -47.1, 762.3)), Vector((0, -84, 759.1)), 17)
    width = [13.4 - 3.7 * k / 16 for k in range(17)]
    blow = (neck[-1] - neck[-2]).normalized()
    p.tube(neck[:14], width[:14], brass, n=24, caps=False)
    p.tube(neck[12:], [10.4, 11.5, 11.5, 11.5, 11.5], ('#D8A468', 'cork'), n=24, caps=False)
    p.turn((0, 0, 707.2), [(11, -3.8), (17, -3.8), (18.2, -2.4), (18.2, 2.4), (17, 3.8), (11, 3.8)], key, n=26)

    def crest(k, off):                                         # over the back of the neck
        way = (neck[k + 1] - neck[k - 1]).normalized()
        return neck[k] + Vector((0, way.z, -way.y)) * (width[k] + off)

    p.tube([(0, 15.4, 707)] + [crest(k, 4.2) for k in range(3, 12)], [3.6] * 9 + [2.6], key, n=12, flat=.6)
    pip = facing(crest(11, 1) - neck[11])
    p.turn(crest(11, 0), [(4.8, -3), (4.8, 1.2)], brass, pip, 14)
    p.turn(crest(11, 0), [(0, 1), (6.2, 1), (7, 2), (7, 3.4), (5.6, 5), (0, 6)], key, pip, 16)

    # The mouthpiece: a round shank, and a beak that slopes down to a thin tip. The reed lies flat under it. Seen from
    # above the tip is an arc, as on a real one. So its middle is the end of the saxophone, and that is what the script holds
    # to the mouth: along a straight lip any corner could be the end.
    shank, over = neck[-1] - blow * 14, Vector((0, blow.z, -blow.y))

    def bowed(d, x):                                           # how far along the beak a point beside its middle lies
        return d - 1.7 * (x / 8.2) ** 2 * min(1, max(0, (d - 70) / 13))

    rings = []
    for d, w, top, low in ((0, 11.4, 11.4, -11.4), (.6, 13.2, 13.2, -13.2), (2.4, 14.2, 14.2, -14.2), (6, 14.2, 14.2, -14.2), (7.4, 13.4, 13.4, -13.4),
                           (22, 13.4, 13.4, -13.2), (46, 13.4, 13.4, -13), (52, 13.3, 12.8, -12.9), (58.5, 12.8, 10, -12.8), (67, 11.8, 5, -12.5),
                           (76, 10.6, -.4, -12.1), (83, 9.4, -5, -11.8), (86, 8.2, -7.6, -11.5), (86.8, 6.6, -9, -11.2)):
        flat, ring = 1 + .5 * min(1, max(0, (d - 16) / 8)), []
        for a in (tau * k / 26 for k in range(26)):
            high = max(-1, sin(a) * (flat if sin(a) < 0 else 1))
            ring.append(shank + blow * bowed(d, w * cos(a)) + east * w * cos(a) + over * ((top + low) / 2 + (top - low) / 2 * high))
        rings.append(ring)
    p.loft(rings, black)
    reed = []
    for d, w, low, thick in ((24, 5.4, 13, 1.6), (25.4, 7.4, 13, 2.8), (40, 7.6, 13, 3.2), (54, 7.9, 12.8, 2.8), (68, 8.1, 12.4, 1.8),
                             (80, 7.8, 11.9, 1), (85.4, 6.6, 11.5, .7), (86.6, 4.6, 11.4, .6)):
        reed.append([shank + blow * bowed(d, w * cos(a)) + east * w * cos(a) - over * (low + thick * max(sin(a), 0) ** .7 - .3 * (sin(a) < .01)) for a in (pi * k / 10 for k in range(11))])
    p.loft(reed, pearl)
    band = [(13, 28.4), (15.9, 28.5), (16.7, 30), (15.3, 31.8)]
    p.turn(shank - over * .6, band + [(a, 76 - b) for a, b in band[::-1]], key, facing(blow), 26)
    p.box(shank + blow * 38 - over * 17, (15, 13, 5.4), 1.6, key, facing(over, blow), steps=2)
    for d in (34, 42):
        screw = shank + blow * d - over * 17.4
        rod(screw - east * 9, screw + east * 11, 1.9)
        p.turn(screw + east * 10, [(0, 0), (3.8, 0), (4.8, .8), (4.8, 3.2), (3.8, 4), (0, 4.2)], key, facing(east), 14)

    # The two rows for the fingers. The cups stand open, and the pearls sit on their edges.
    def rail(z):
        return Vector((wall(z) + 7.2, 14 + (655 - z) * .0275, z))

    for z, r, shell, aside in ((606, 9.2, 0, 0), (571, 10.8, 7.6, 3), (536, 10.8, 5, 1), (497, 13.2, 8, 5), (452, 15, 8, 6),
                               (388, 17.2, 0, 0), (341, 18.8, 8.4, 12), (291, 20, 8.4, 13), (238, 21.2, 8.4, 14)):
        crown = cup(Vector((wall(z), 0, z)), east, r, [rail(z)], 2)
        p.tube([rail(z + k) for k in (-7.4, -6.4, 6.4, 7.4)], [2.6, 3.9, 3.9, 2.6], key, n=10, caps=False)
        if shell:
            line = [(0, -2.6), (shell, -2.6), (shell + .5, .8), (shell - .7, 1.7), (shell * .6, 2.4), (0, 2.9)]
            p.turn(crown - north * aside, line, [key, key, key, pearl, pearl], facing(east), 18)
    for top, low in ((645, 424), (412, 206)):
        rod(rail(top - 5), rail(low + 5), caps=False)            # a post hides each end
        for z in (top - 5, low + 5):
            post(rail(z), wall(z))

    # Three long rods up the back, from the touches beside the right hand to the small cups by the neck.
    for turn, low, top, at, z, r in ((-48, 456, 656, -30, 650, 8.5), (-60, 418, 608, -96, 602, 9.5), (-72, 379, 551, -100, 545, 10)):
        rod(spot(turn, low, 7.2), spot(turn, top, 7.2))
        cup(spot(at, z), away(at), r, [spot(turn, z, 7.2)])
        touch(spot(-58, low + 17, 9), away(-58), up, 17, 5.4)
        post(spot(turn, top - 18, 7.2), wall(top - 18))

    # The left hand: three keys for the palm, a rest and a lever for the thumb, and the table for the little finger.
    for turn, z, r, to, low in ((95, 604, 8.5, 150, 550), (112, 636, 8, 173, 568), (165, 660, 7.5, 197, 592)):
        arm = interpolate_bezier(spot(turn, z, 6), spot(turn * .8 + to * .2, z - 12, 12.5), spot(turn * .3 + to * .7, low + 24, 12.5), spot(to, low, 9.5), 7)
        cup(spot(turn, z), away(turn), r, arm[1:], end=1)
        touch(arm[-1], away(to) + up * .12, up - away(to + 90) * .24, 15, 6.4)
    line = [(10.4, -4), (10.4, 1), (9.4, 2), (8.6, 2), (8.6, 4), (7.4, 5.4), (0, 6.2)]
    p.turn(spot(-118, 508), line, [key] * 3 + [black] * 3, facing(away(-118)), 16)
    touch(spot(-128, 527, 5.4), away(-128) + up * .2, away(-38), 10.4, 6)
    rod(spot(-138, 525, 6), spot(-138, 700, 5.2))
    for z in (545, 660):
        post(spot(-138, z, 6), wall(z))
    for z, half in ((417, 13.5), (403.5, 11.5), (390, 11.5), (376.5, 11.5)):
        touch(spot(128, z, 14.6), away(128), away(38), half, 6, 3)
        rod(spot(126, z, 9.5), spot(128, z, 16), 2.2)
    for turn, high, low in ((108, 366, 222), (126, 352, 205)):
        rod(spot(turn, 424, 9.5), spot(turn, low, 9.5))
        for z in (423, high, low + 8):
            post(spot(turn, z, 9.5), wall(z))
    cup(spot(100, 502), away(100), 13.5, [rail(513)])

    # The low notes: two touches with a roller between them, a cup on the body, one on the bow and three on the bell.
    for z in (196, 178):
        touch(spot(-10, z, 9.4), away(-10), away(80), 12.4, 6.6, 3)
    rod(spot(-32, 187, 10.6), spot(12, 187, 10.6), 2.7, pearl)
    cup(spot(-66, 186), away(-66), 17.8, [spot(-17, 194, 11)], end=1.4)
    cup(Vector((35.4, 18, 77)), east, 20.5, [Vector((44.5, 7.5, 126)), spot(-9, 177, 11)], end=1.4)
    cup(Vector((-38.5, 104, 176)), -east, 19.5, [Vector((-40, 64, 198)), spot(126, 210, 9.5)])
    hinge, bell = Vector((36.2, 74, 0)), (0, 104, 0)
    for z, wide, r in ((214, 39.3, 22.2), (274, 40.6, 23.2)):
        cup(Vector((wide, 104, z)), east, r, [hinge + up * z], 2)
        rod(Vector((54.5, 91, z)), Vector((54.5, 117, z)), 2.4)
        p.turn(Vector((53.4, 104, z)), [(0, -1.8), (5.6, -1.8), (6.4, -.8), (6.4, 2.2), (5, 3.6), (0, 4)], key, facing(east), 14)
    rod(hinge + up * 188, hinge + up * 300, caps=False)
    for z in (188, 300):
        post(hinge + up * z, 39.5, bell)
    loop = [Vector((54.5, 104 + 13 * sin(a), 244 + 13 * cos(a) + (51 if cos(a) > 0 else -51))) for a in (pi * (k + .5) / 9 for k in range(18))]
    p.tube(loop, 2.7, key, n=10, closed=True)
    for z in (180, 308):
        post(Vector((54.5, 104, z)), 39.5, bell)

    # At the back, the hook for the right thumb and the ring for the strap.
    hook = interpolate_bezier(spot(-90, 322, -5), spot(-90, 324, 20), spot(-90, 340, 22), spot(-90, 352, 13), 9)
    p.tube(hook, 5.6, key, n=12, flat=.62)
    p.turn(spot(-90, 437, 9), [(8 + 2.4 * cos(a), 2.4 * sin(a)) for a in (tau * k / 9 for k in range(10))], key, X, 18)
