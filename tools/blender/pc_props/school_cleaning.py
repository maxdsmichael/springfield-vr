"""What keeps the school clean and safe: the mirrors and towel holders of the washrooms, the bins, the mop and its bucket, the fire
extinguishers, and the box with the lost things."""
from math import cos, exp, pi, sin, tau

import bmesh
import bpy
import numpy as np
from mathutils import Vector

from . import draw
from .kit import Prop, X, Y, arc, curve, oblong, soft, turned

FRONT = turned(x=90)                       # a plate drawn flat stands up and looks at -y
RUBBER = ('#33363D', 'rubber')
CHROME = ('#C9CDD2', 'chrome')
IRON = ('#33363D', 'iron')


def skin(p, rings, paints, caps=(True, True), closed=False):
    """A skin over rings of points, as the kit's loft(), but with a paint for each band between two rings."""
    bm = bmesh.new()
    rows = [[bm.verts.new(q) for q in ring] for ring in rings]
    pairs = list(zip(rows, rows[1:])) + ([(rows[-1], rows[0])] if closed else [])
    for k, (a, b) in enumerate(pairs):
        for j in range(len(a)):
            bm.faces.new((a[j - 1], a[j], b[j], b[j - 1])).material_index = k
    if caps[0] and not closed:
        bm.faces.new(rows[0][::-1])
    if caps[1] and not closed:
        bm.faces.new(rows[-1]).material_index = len(pairs) - 1
    p.add(bm, faces=lambda f: paints[f.material_index])


def moved(p, drawing, place, step=0.0):
    """Draws things on a board of their own, and then takes each point to its place: around a bottle, or back behind a wall. For flat
    things that must bend, step says how wide the strips are that their faces are cut into along x."""
    board = p._empty()
    drawing(board)
    for first, last, _ in board.units:
        bm, polys = bmesh.new(), board.polys[first:last]
        verts = {i: bm.verts.new(board.points[i]) for i in dict.fromkeys(i for poly in polys for i in poly)}
        given = list(dict.fromkeys(board.given[first:last]))
        for poly, paint in zip(polys, board.given[first:last]):
            bm.faces.new([verts[i] for i in poly]).material_index = given.index(paint)
        if step:
            xs = [v.co.x for v in bm.verts]
            for k in range(int(min(xs) // step) + 1, int(max(xs) // step) + 1):
                bmesh.ops.bisect_plane(bm, geom=[*bm.verts, *bm.edges, *bm.faces], plane_co=(k * step, 0, 0), plane_no=(1, 0, 0), dist=1e-3)
        for v in bm.verts:
            v.co = place(v.co)
        p.add(bm, faces=lambda f: given[f.material_index])


# ---------- the washrooms ----------

@draw('washroom_mirror')
def washroom_mirror(p: Prop):
    """Bevelled glass in a frame of rolled steel: a round bead outside, a lip that holds the glass on its seal, and a cap with two screws
    over each corner. mirror.gd draws the reflection on the glass, as far as the bevel. The glints show when it does not."""
    steel, glass = p.paints
    ring = lambda i, y: [(x, y, 310 + z) for x, z in oblong(1100 - 2 * i, 620 - 2 * i, max(30 - i, 5), 8)]
    bead = [(1, 0), (0, -1), (0, -13), *arc((8, -14), 7.6, 180, 270, 6), (11, -21.6), (12.4, -21), (13, -19.6), (13.2, -18.4), (14, -17.8), (18.6, -17.8), (20, -17), (20.6, -15.6), (20.4, -11), (12, -11), (12, 0)]
    p.loft([ring(i, y) for i, y in bead], steel, closed=True)
    p.slab((0, -3, 310), oblong(1084, 604, 18, 4), 4, 0, steel, FRONT)                                     # the back plate
    p.slab((0, -12, 310), oblong(1028, 548, 4, 3), 4, 0, glass, FRONT)
    p.loft([ring(19, -11.2), ring(36, -13.95)], glass, caps=False)
    p.tube(ring(21, -12.4), 1.3, RUBBER, 6, closed=True, ref=(0, 1, 0))
    for x, z, long, wide in ((-330, 430, 250, 34), (-268, 440, 190, 12), (300, 190, 210, 14), (356, 186, 250, 30)):
        p.slab((x, -14, z), oblong(long, wide, wide / 2, 4), .8, 0, ('#DDF2F7', 'glass'), FRONT @ turned(z=52))
    for a, b in ((1, 1), (-1, 1), (-1, -1), (1, -1)):
        corner = [(472, 310.8), *arc((520, 280), 30.8, 90, 0, 8), (550.8, 232), (537, 232), *arc((520, 280), 17, 0, 90, 5), (472, 297)]
        p.slab((0, -17.6, 310), soft([(a * x, b * z) for x, z in corner], [2.4, *[0] * 9, 2.4, 2.4, *[0] * 6, 2.4], 2, closed=True), 11, 1.5, steel, FRONT)
        for x, z, turn in ((488, 303.6, 20), (543.6, 248, 65)):
            p.screw((a * x, -23, 310 + b * z), 4.2, steel, FRONT @ turned(z=turn * a * b))


@draw('towel_dispenser')
def towel_dispenser(p: Prop):
    """A wall holder for a roll of paper: a plate with a beaded edge, a hood bent from one sheet with two pressed ribs, cheeks that carry
    the roll on two hubs, and a strip with teeth to tear at. The room hangs a loose sheet in front of the roll, 216 mm wide."""
    cream, teal, white = p.paints
    white, card = (white, 'paper'), ('#C39A66', 'cardboard')
    ring = lambda i, y: [(x, y, 107.5 + z) for x, z in oblong(300 - 2 * i, 215 - 2 * i, 30 - i, 8)]
    p.loft([ring(i, y) for i, y in ((0, 0), (0, -5), (.8, -7.6), (2.6, -9.4), (5, -10), (7.4, -9.4), (9, -7.8), (10.4, -6.8), (13, -6.6))], cream)
    for x, z, turn in ((-116, 203, 30), (116, 203, 80), (-104, 22, 10), (104, 22, 55)):
        p.screw((x, -6.6, z), 5, CHROME, FRONT @ turned(z=turn))

    # The hood: the line that the sheet follows from the wall over the roll to its rolled front edge, with the way out of each point.
    y0, z0, end = -88, 110, pi * 166 / 180
    line = [(y, z0 + 84, 0, 1, 1) for y in (-6, -34, -62)]
    for k in range(14):
        a = pi / 2 + (end - pi / 2) * k / 13
        line.append((y0 + 84 * cos(a), z0 + 84 * sin(a), cos(a), sin(a), min(1, max(0, (13.4 - k) / 4)) ** .5))
    for t in (.7, 1.4, 2.1, 2.8, 3.4):
        line.append((y0 + 81 * cos(end) + 3 * cos(end + t), z0 + 81 * sin(end) + 3 * sin(end + t), cos(end + t), sin(end + t), .1))
    half = [(142.8, -13), (142.8, -4), (141.8, -1.4), (139.4, -.2), (134, 0), (119, 0), (116, .5), (113.6, 1.8), (110.4, 1.8), (108, .5), (105, 0), (40, 0)]
    p.sheet([[(x, y + c * d * (k if d < 0 else 1), z + s * d * (k if d < 0 else 1)) for x, d in [(-x, d) for x, d in half] + half[::-1]] for y, z, c, s, k in line], cream, -2.4)      # the rows go down, so its back lies inside
    p.turn((0, y0 + 84 * cos(2.55), z0 + 84 * sin(2.55)), [(9.6, -1), (9.6, .8), (8.8, 1.8), (7, 2.2), (6.4, 1.6), (0, 1.6)], CHROME, turned(x=56), 26)     # the lock
    p.box((0, y0 + 85.8 * cos(2.55), z0 + 85.8 * sin(2.55)), (7.4, 1.9, .6), 0, IRON, turned(x=56))
    teeth = [(-108, 0), *[(-108 + 4.5 * k, -9 if k % 2 else -5) for k in range(49)], (108, 0)]
    p.slab((0, -164.6, 128.6), teeth, 1.4, 0, CHROME, turned(x=82))

    for side in (-1, 1):
        cheek = [(-6, z0 - 50), (-6, z0 + 80), *[(y0 + 80 * cos(t), z0 + 80 * sin(t)) for t in (pi * k / 180 for k in range(90, 271, 8))], (y0 + 20, z0 - 80)]
        p.slab((side * 134, 0, 0), [(y, z) for y, z in cheek], 11, 2.6, teal, turned(x=90, z=90))
        p.turn((side * 139, y0, z0), [(24, 0), (24, 1.4), (22.6, 2.6), (18, 3), (17, 4.4), (16.4, 6.6), (12, 8.6), (0, 9.4)], CHROME, turned(y=side * 90), 36)
        p.turn((side * 129, y0, z0), [(30, 0), (30, 3), (28, 5), (20, 6), (18.8, 9), (18.4, 30), (0, 30)], teal, turned(y=-side * 90), 32)
    # The roll on its cardboard core, and the torn edge that waits behind the loose sheet.
    p.turn((0, y0, z0), [(20, -109), (22, -109), (22.4, -107.6), (34, -107.6), (34.6, -109), (46, -109), (46.6, -107.8), (58, -108.6), (59.2, -107.4),
                         (59.2, 107.4), (58, 108.6), (46.6, 107.8), (46, 109), (34.6, 109), (34, 107.6), (22.4, 107.6), (22, 109), (20, 109)], white, X, 56)
    p.turn((0, y0, z0), [(18.6, -110), (20.4, -110), (20.4, 110), (18.6, 110)], card, X, 24)
    torn = [(-108 + 6 * k, 86 + (3.4 if k % 2 else 0)) for k in range(37)]
    p.sheet([[(x, -146.4, low) for x, low in torn], [(x, -146.6, 98) for x, _ in torn], [(x, -146.7, 110) for x, _ in torn]], white, .8)


# ---------- the bins ----------

def crumpled(p, at, r, seed, paint, faces=420):
    """A sheet of paper that a hand screwed up: a ball, folded along straight creases from six sides, with the edge of the sheet over it
    in two places. It is folded finely first and then thinned out. That leaves flat fields, and the creases stay where they are."""
    dice = np.random.default_rng(seed)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=6, radius=1)
    q = np.array([v.co for v in bm.verts])
    tip = (1 + 5 ** .5) / 2
    ways = np.array([(0, 1, tip), (0, -1, tip), (1, tip, 0), (-1, tip, 0), (tip, 0, 1), (-tip, 0, 1)]) / (1 + tip * tip) ** .5
    ways = ways @ np.linalg.qr(dice.normal(size=(3, 3)))[0]
    fold = lambda way, times: np.abs((q @ way * times + dice.uniform(0, 2)) % 2 - 1) - .5
    out = 1 + sum(deep * fold(way, times) for way, deep, times in zip(ways, (.16, .16, .16, .15, .13, .11), (1.3, 1.7, 2.1, 2.6, 3.2, 3.9)))
    for way in ways[:2]:
        out += .07 * (q @ way > dice.uniform(-.1, .4) + .12 * fold(ways[4], 2.2))
    q *= out[:, None]
    q *= r / np.abs(q).max(axis=0).mean()
    for v, co in zip(bm.verts, q):
        v.co = co
    mesh = bpy.data.meshes.new('ball')
    bm.to_mesh(mesh)
    bm.free()
    ob = bpy.data.objects.new('ball', mesh)
    bpy.context.scene.collection.objects.link(ob)
    ob.modifiers.new('fewer', 'DECIMATE').ratio = faces / len(mesh.polygons)
    bm = bmesh.new()
    bm.from_mesh(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh())
    bpy.data.objects.remove(ob)
    bm.normal_update()
    bmesh.ops.split_edges(bm, edges=[e for e in bm.edges if e.is_manifold and e.calc_face_angle(0) > .28])
    p.add(bm, at, paint)


def paper_plane(p, at, turn, paper):
    """Folded from one sheet, 150 mm long: a keel, two wings, and the corners that were folded in first."""
    place = lambda *rows: [[Vector(at) + turn @ Vector(q) for q in row] for row in rows]
    for s in (-1, 1):
        p.sheet(place([(75, s * 1.4, .4), (75, s * .9, 0)], [(-75, s * 45, 10), (-75, s * 2.6, 0)]), paper, .8)
        p.sheet(place([(75, s * .9, 0), (75, s * .5, -2)], [(-75, s * 2.6, 0), (-75, s * .5, -26)]), paper, .8)
        p.sheet(place([(73, s * 1.4, 1.5), (73, s * .9, 1.2)], [(-22, s * 22, 6.4), (-22, s * 2.4, 1.2)]), paper, .7)


def carton(p, at, turn, card, blue, pinch=0.0):
    """A small milk carton: a box with a blue band, two sides that lean together, two that fold in under them, and the crimped fin.
    at: its middle. pinch: how far a hand squeezed it."""
    def ring(w, d, z, r=2.5, dent=1.0):
        """An oblong with a point in the middle of each side."""
        a, b, r = w / 2, d / 2, min(r, d / 2 - .1)
        line = [(a, 0), (a, b - r), (a - r * .3, b - r * .3), (a - r, b), (0, b)]
        line += [(-x, y) for x, y in line[-2::-1]]
        line += [(x, -y) for x, y in line[-2:0:-1]]
        out = []
        for x, y in line:
            y *= 1 - pinch * exp(-((z - 40) / 20) ** 2)
            out.append(Vector(at) + turn @ Vector((x * dent if abs(y) < .01 else x, y, z - 40 - pinch * z / 9)))
        return out
    hand = (32, 42, 52, 62) if pinch else ()
    skin(p, [ring(54, 54, 0), ring(58, 58, 2), ring(58, 58, 14), ring(58, 58, 28), *[ring(58, 58, z) for z in hand], ring(58, 58, 69), ring(57, 29, 84, 2, .62), ring(56, 4, 96, 1.6, .9)],
         [card, card, blue, card, *[card] * len(hand), blue, blue], (True, False))
    skin(p, [ring(w, d, z, 1.4) for w, d, z in ((56, 3.4, 95), (56, 3.4, 98), (55, 2.4, 99), (56, 3.4, 100), (56, 3.4, 106.6), (54, 1.6, 108))], [card] * 5)


def bin_body(p, outside, inside, collar, sign):
    """A moulded round bin: a foot, rings that stiffen the wall, a collar that is turned over and hangs free of the wall, and three times
    the sign that says what goes in."""
    wall = lambda z: 131 + 35 * z / 440
    ring = lambda z: [(wall(z + a) + b, z + a) for a, b in ((-6.4, 0), (-3, 1.6), (0, 3), (3, 1.6), (6.4, 0))]
    p.turn((0, 0, 0), [(0, 7), (112, 7), (115, 1.4), (118, 0), (126, 0), (130, 1.6), (131.4, 5), (132, 17), *ring(64), *ring(392), *ring(412), (wall(478), 478)], outside, n=72)
    p.turn((0, 0, 0), [(166, 466), (170, 461), (177, 461), (179.4, 462.2), (180, 465), (180, 480), *arc((172, 482), 8, 0, 90, 4), (168, 490), *arc((168, 485.6), 4.4, 90, 180, 2), (163, 478)], collar, n=72)
    p.turn((0, 0, 0), [(163.2, 480), (150, 318), (146, 306), (0, 306)], inside, n=72)
    for k in range(3):
        a = tau * k / 3 - pi / 2
        moved(p, sign, lambda q: Vector((cos(a + q.x / 150), sin(a + q.x / 150), 0)) * (wall(240 + q.y) + q.z) + Vector((0, 0, 240 + q.y)), 12)


def in_bin(q):
    """What lies in the bin leans on its wall and does not go through it."""
    most = 147.5 + 13 * max(0, q.z - 318) / 162
    far = Vector((q.x, q.y)).length
    return Vector((q.x * most / far, q.y * most / far, q.z)) if far > most else q


@draw('school_bin')
def school_bin(p: Prop):
    """The bin for paper: what the classes screwed up this week, and a plane that will not fly again."""
    grey, dark, collar, paper, shade = p.paints

    def sheet_sign(q):                                                         # a sheet of paper with a folded corner and three lines
        line = lambda wide, x, y: [(x + a, y + b) for a, b in oblong(wide, 6, 2.9, 3)]
        q.slab((0, 0, 0), soft([(30, -42), (30, 20), (8, 42), (-30, 42), (-30, -42)], [6, 0, 0, 6, 6], 4, closed=True), 3.6, .9, collar, holes=[line(38, 0, -26), line(38, 0, -10), line(18, -10, 6)], steps=1)
        q.slab((0, 0, .7), [(9, 40), (28, 21), (9, 21)], 4.4, .9, collar, steps=1)
    bin_body(p, grey, dark, collar, sheet_sign)

    def paper_heap(q):
        for k, (x, y, z, r) in enumerate([(-65, 35, 365, 60), (60, -50, 352, 60), (45, 70, 385, 62), (-35, -70, 342, 57), (102, 14, 330, 46), (-100, -38, 322, 44), (6, -4, 326, 58), (-28, 108, 326, 44)]):
            crumpled(q, (x, y, z), r, k + 4, shade if k in (1, 5) else paper)
        paper_plane(q, (-20, -46, 418), turned(x=24, y=38, z=128), paper)
    moved(p, paper_heap, in_bin)


@draw('school_bin_green')
def school_bin_green(p: Prop):
    """The bin for cartons, after lunch."""
    green, dark, collar, paper, blue = p.paints
    card, sky = (paper, 'card'), (blue, 'card')

    def carton_sign(q):                                                        # a carton from its side: the fin, the roof and the box
        q.slab((0, 0, 0), soft([(25, -42), (25, 14), (15, 32), (-15, 32), (-25, 14), (-25, -42)], [5, 3, 0, 0, 3, 5], 4, closed=True), 3.6, .9, collar, holes=[[(x, y + 12) for x, y in oblong(41, 4, 1.9, 3)]], steps=1)
        q.slab((0, 38, 0), oblong(32, 8, 2.4, 3), 3.6, .9, collar, steps=1)
    bin_body(p, green, dark, collar, carton_sign)

    def lunch(q):
        for x, y, z, turn, pinch in ((45, 70, 362, turned(x=50, y=20, z=30), 0), (62, -48, 336, turned(x=-68, y=10, z=100), .35), (-62, 32, 344, turned(x=35, y=-60, z=0), .45), (-34, -72, 330, turned(x=80, y=20, z=-30), 0),
                                     (4, 0, 312, turned(x=80, z=70), .3), (108, 14, 322, turned(x=20, z=10), 0), (-104, -28, 318, turned(y=20, z=50), 0), (-24, 110, 322, turned(x=-14, z=80), 0), (92, 96, 318, turned(x=70, z=40), 0),
                                     (10, -112, 318, turned(x=16, y=8, z=5), 0), (-92, 84, 316, turned(x=80, z=-40), 0)):
            carton(q, (x, y, z), turn, card, sky, pinch)
        q.tube(curve([(30, 40, 372), (12, 14, 404), (-2, -6, 429), (-10, -14, 434), (-22, -16, 434), (-44, -14, 430)], 4), 3, ('#E06754', 'plastic'), 10, caps=False)
    moved(p, lunch, in_bin)


# ---------- the mop and its bucket ----------

def cord(p, path, r, turns, paint, n=10):
    """Thick yarn: two strands that wind around each other, tight where the socket holds them, with a blunt end. Where a strand lies
    inside the other one it has no skin."""
    path, side, gone, strands = [Vector(q) for q in path], None, 0, ([], [])
    long = sum((b - a).length for a, b in zip(path, path[1:]))
    bm, inside = bmesh.new(), set()
    for i, q in enumerate(path):
        way = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        side = (side - way * side.dot(way) if side else way.orthogonal()).normalized()
        up = way.cross(side)
        gone += (q - path[i - 1]).length if i else 0
        fat = r * min(1, .7 + .9 * gone / long)
        t = tau * turns * gone / long
        apart = (side * cos(t) + up * sin(t)) * fat * .4
        for small, on in ((1, 0),) if i < len(path) - 1 else ((1, 0), (.8, .24), (.4, .36)):
            for strand, away in zip(strands, (apart, -apart)):
                strand.append([bm.verts.new(q + way * fat * on + away + (side * cos(b) + up * sin(b)) * fat * .6 * small) for b in (tau * j / n for j in range(n))])
                inside |= {v for v in strand[-1] if (v.co - q - way * fat * on + away).length < fat * .56 * small}
    for strand in strands:
        for low, high in zip(strand, strand[1:]):
            for j in range(n):
                skin_ = low[j - 1], low[j], high[j], high[j - 1]
                if not inside.issuperset(skin_):
                    bm.faces.new(skin_)
        bm.faces.new(strand[-1])
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
    p.add(bm, paint=paint)


@draw('mop')
def mop(p: Prop):
    """A string mop: thick cotton yarn in two layers, held by a plastic socket with a screw, on a wooden handle with a cap that has an
    eye to hang it by."""
    wood, coral, yarn = p.paints
    p.turn((0, 0, 0), [(11, 200), (11.6, 300), (12, 500), (12, 1000), (11.4, 1200), (11, 1318)], wood, n=24)
    ribs = [q for z in (1308, 1316, 1324) for q in ((13, z - 2.6), (13.8, z - 1.4), (13.8, z + 1.4), (13, z + 2.6))]
    p.turn((0, 0, 0), [(10.6, 1298), (12.6, 1298.4), (13.4, 1300), (13.4, 1303), *ribs, (12.8, 1334), (11, 1340), (7, 1343.4), (0, 1344)], coral, n=24)
    p.tube([(10.6 * cos(tau * k / 28), 0, 1354.4 + 10.6 * sin(tau * k / 28)) for k in range(28)], 5, coral, 12, closed=True, ref=(0, 1, 0))

    line = [(24, 119, 0), (30, 118, 0), (33, 120.4, 0), (34, 125, 0), (34, 131, 0), (33.4, 134, 0), (31.6, 135.6, 0), (31, 138, 0), (30.8, 142, 0), (30, 147, 1), (26, 180, 1), (25, 185, 0), (24.8, 189, 0),
            (25.6, 191, 0), (25.8, 197, 0), (24.8, 199, 0), (22.6, 200.4, 0), (22, 206, 0), (21.8, 226, 0), (20.4, 231.4, 0), (17, 234.6, 0), (13, 235, 0), (10.6, 233, 0)]
    p.loft([[((r - 1.7 * flute * (.5 + .5 * cos(pi * k / 2))) * cos(tau * k / 72), (r - 1.7 * flute * (.5 + .5 * cos(pi * k / 2))) * sin(tau * k / 72), z) for k in range(72)] for r, z, flute in line], coral, caps=False)
    p.screw((0, -21.6, 214), 6.4, CHROME, FRONT)

    dice = np.random.default_rng(11)
    for many, top, low, thick, shift, steps in ((21, 19, 101, 9.8, 0, 4), (14, 9, 74, 9.6, .5, 3)):
        for k in range(many):
            a = tau * (k + shift + dice.uniform(-.2, .2)) / many
            far, sway, full = low * dice.uniform(.93, 1), dice.uniform(-.2, .2), dice.uniform(-.05, .07)
            drape = []
            for t, out, z in ((0, 0, 144), (.2, .1, 122), (.46, .47, 90), (.72, .8, 54), (.92, .97, 22), (1, 1, thick)):
                b = a + sway * t * t
                r = top + (far - top) * (out + full * sin(pi * t))
                drape.append((r * cos(b), r * sin(b), z))
            cord(p, curve(drape, steps), thick, steps * .62 + dice.uniform(-.2, .2), yarn)


def sieve(p, place, paint, slots=14, thick=2.6):
    """The wall of a sieve, with a ring of long slots that have round ends. place(angle, height from 0 to 1, how far out) says where a
    point goes."""
    bm = bmesh.new()
    each, half = tau / slots, tau / slots * .2
    low = [(half * cos(a), .13 - .055 * sin(a)) for a in (pi - pi * k / 4 for k in range(5))]              # the round end below, from left to right
    outside, inside = {}, {}
    def spot(a, up):
        key = round(a / each * 1000) % (slots * 1000), round(up * 1e4)
        if key not in outside:
            outside[key], inside[key] = bm.verts.new(place(a, up, 0)), bm.verts.new(place(a, up, -thick))
        return key
    def patch(*corners):
        bm.faces.new([outside[k] for k in corners])
        bm.faces.new([inside[k] for k in reversed(corners)])
    for k in range(slots):
        mid = k * each
        under, over = [spot(mid + a, up) for a, up in low], [spot(mid + a, 1 - up) for a, up in low]
        foot, head = [spot(mid + a, 0) for a, _ in low], [spot(mid + a, 1) for a, _ in low]
        for i in range(4):
            patch(foot[i], foot[i + 1], under[i + 1], under[i])
            patch(over[i], over[i + 1], head[i + 1], head[i])
        ring = [*under, *over[::-1]]
        for a, b in zip(ring, ring[1:] + ring[:1]):
            bm.faces.new((outside[a], outside[b], inside[b], inside[a]))
        for a, b in ((mid + half, mid + each / 2), (mid + each / 2, mid + each - half)):                   # the bar to the next slot
            ups = (0, low[0][1], 1 - low[0][1], 1)
            for one, two in zip(ups, ups[1:]):
                patch(spot(a, one), spot(b, one), spot(b, two), spot(a, two))
    p.add(bm, paint=paint)


@draw('mop_bucket')
def mop_bucket(p: Prop):
    """The caretaker's bucket: a moulded tub with a rolled rim and a lip to pour from, a sieve of sheet steel that hangs over the rim to
    wring the mop in, a wire bail with a grip, and four casters."""
    yellow, dark, steel = p.paints
    wall = lambda z: (z - 60) / 8                                              # how far the side stands out at a height

    def ring(g, z):
        """The tub's outline, g wider than its bottom. The end at -x has points in the middle too: there it bulges into the lip."""
        line = oblong(340 + 2 * g, 250 + 2 * g, 70 + g, 10)
        line[22:22] = [(-170 - g, y) for y in (40, 28, 18, 0, -18, -28, -40)]
        lip = 8 * max(0, min(1, (z - 215) / 85)) ** 2
        return [(x - lip * exp(-(y / 24) ** 4) * (x < -160 - g), y, z - lip * .5 * exp(-(y / 24) ** 4) * (x < -160 - g) * (z > 290)) for x, y in line]
    rib = [(wall(z + a) + b, z + a) for z in (232, 250) for a, b in ((-6, 0), (-2.6, 1.8), (0, 3), (2.6, 1.8), (6, 0))]
    p.loft([ring(g, z) for g, z in [(-13, 55), (-8, 56), (-4.6, 60), (wall(84) - 4, 84), (wall(90), 90), *rib,
                                    (wall(295), 295), (37, 295.6), (41, 298.4), (42.4, 303), (41.8, 309), (38, 314), (33, 316), (28, 314), (24.6, 309), (23.6, 300),
                                    (wall(94) - 6, 94), (-6, 80), (-11, 73), (-20, 70)]], yellow)

    def slippery(q):                                                           # the sign that needs no words: a wet floor, and somebody slips
        sign = [(-52, -38), (52, -38), (0, 52)]
        q.slab((0, 0, 0), soft(sign, 14, 4, closed=True), 3.6, .7, dark, holes=[soft([(x * .78, y * .78 - 1) for x, y in sign], 8, 3, closed=True)], steps=1)
        q.slab((-9, 17, 0), oblong(11, 11, 5.4, 3), 3, 0, dark)
        for k, (one, two, w) in enumerate((((-5, 9), (4, -8), 9), ((3, -7), (22, -5), 6.4), ((4, -8), (15, -20), 6.4), ((-4, 7), (10, 12), 5), ((-5, 6), (-17, -3), 5), ((-22, -25), (22, -25), 3.6))):
            one, two = Vector(one), Vector(two)
            way = two - one
            q.slab((*((one + two) / 2), 0), oblong(way.length + w, w, w / 2 - .1, 3), 3 + k * .3, 0, dark, turned(z=np.degrees(np.arctan2(way.y, way.x))))       # no two at one height, or they flicker
    for s in (-1, 1):
        moved(p, slippery, lambda q: Vector((-s * q.x, s * (125 + wall(162 + q.y) + q.z), 162 + q.y)))
        p.slab((0, s * 166, 316), soft([(-30, -18), (30, -18), (13, 18), (-13, 18)], [0, 0, 11, 11], 5, closed=True), 11, 2.4, yellow, FRONT)       # the ear for the bail
        p.turn((0, s * 171, 322), [(9, -1), (9, 1.4), (7.4, 2.4), (0, 2.4)], steel, Y if s > 0 else FRONT, 14)
        for z, wide in ((130, 24), (165, 16), (200, 24), (235, 16)):
            p.box((-20 * s, s * (119.6 + wall(z)), z), (wide, 2.4, 2.6), 0, dark, turned(x=-7 * s))                        # how full it is
    p.tube(soft([(0, -160, 322), (0, -177, 322), (0, -177, 459), (0, 177, 459), (0, 177, 322), (0, 160, 322)], [0, 9, 42, 42, 9, 0], 6), 5, steel, 10)
    grip = [(12.6 - 1.4 * cos(tau * k / 6), -44 + 88 * k / 24) for k in range(25)]
    p.turn((0, 0, 459), [(5, -57), (12, -57), (13.6, -55), (13.6, -52), (11.4, -48), *grip, (11.4, 48), (13.6, 52), (13.6, 55), (12, 57), (5, 57)], dark, Y, 18)

    sieve(p, lambda a, up, out: Vector((116 + (78 * (.62 + .38 * up) + out) * cos(a), (92 * (.62 + .38 * up) + out) * sin(a), 216 + 100 * up)), steel)
    p.slab((116, 0, 217.4), [(48.6 * cos(tau * k / 28), 57.4 * sin(tau * k / 28)) for k in range(28)], 2.6, 0, steel, holes=[
        [(x * 26 + 7 * cos(t), y * 32 + 7 * sin(t)) for t in (tau * j / 12 for j in range(12))] for x, y in [(0, 0)] + [(cos(tau * k / 6), sin(tau * k / 6)) for k in range(6)]])
    p.loft([[(116 + (78 + g) * cos(tau * k / 48), (92 + g) * sin(tau * k / 48), z) for k in range(48)] for g, z in
            ((.6, 311), (1.8, 318), (4, 321.6), (9, 322), (10.8, 325), (9, 328), (4, 327), (0, 323), (-3.2, 316), (-4.4, 309))], steel, caps=False)
    for turn, reach, x in ((turned(), 212.4, 0), (turned(z=90), 167.6, 98), (turned(z=-90), 167.6, 98)):
        strap = soft([(reach - 71 if x else reach - 17, 329.6), (reach - 36, 327) if x else (reach - 12, 329.6), (reach - 20, 319.4) if x else (reach - 8, 329.6), (reach + 2.6, 319.4 if x else 329.6), (reach + 2.6, 300), (reach + 5, 293)], [0, 12, 12, 6, 6, 0] if x else [0, 0, 0, 8, 6, 0], 4)
        p.sheet([[Vector((x, 0, 0)) + turn @ Vector((far, w, z)) for w in (15, -15)] for far, z in strap], steel, 2.6)
        for w in (-8, 8):
            p.turn(Vector((x, 0, 0)) + turn @ Vector((reach - (64 if x else 12), w, 329.2)), [(3.6, 0), (3, 1.6), (0, 2.4)], steel, n=10)

    for x, y, turn in ((120, 85, 8), (-120, 85, -14), (120, -85, 196), (-120, -85, 168)):
        p.stand((x, y, 0), turned(z=turn))
        p.turn((0, 3, 22.5), [(13.6, -8), (18.6, -10), (21.6, -7.6), (22.5, -3.6), (22.5, 3.6), (21.6, 7.6), (18.6, 10), (13.6, 8)], dark, X, 24)
        for s in (-1, 1):
            side = X if s > 0 else turned(y=-90)
            p.turn((0, 3, 22.5), [(14.8, 7), (14.2, 9), (12.4, 5.6), (6.6, 6.2), (6, 9.6), (0, 9.6)], steel, side, 16)
            p.slab((s * 12.2, 0, 0), [(-15, 48.6), *arc((3, 22.5), 8.4, 190, 350, 6), (18, 48.6)], 2.6, 0, steel, turned(x=90, z=90))
            p.turn((s * 13.4, 3, 22.5), [(5.6, 0), (5.6, 3), (4.6, 4), (0, 4)], steel, side, 6)
        p.slab((0, 1.5, 48.6), oblong(26, 32, 5, 3), 3, 0, steel)
        p.turn((0, 0, 0), [(11, 49.6), (14.6, 50.6), (14.6, 52.6), (11.4, 53.4), (11.4, 58)], steel, n=18)
    p.stand()


# ---------- the fire extinguisher ----------

def channel(p, path, wide, deep, thick, paint):
    """A strip of sheet steel pressed into a channel that is open below, along (x, z) points in the plane through the bottle. Its far end
    is drawn in to a round nose."""
    path, rows = [Vector(q) for q in path], []
    bm = bmesh.new()
    for i, q in enumerate(path):
        way = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        left = len(path) - 1 - i
        w, d = wide / 2 * (1, .97, .88, .66)[max(0, 3 - left)], deep * (1, .9, .74, .56)[max(0, 3 - left)]
        outer = [(-w, -d), *arc((-w + 4, -4), 4, 180, 90, 4), *arc((w - 4, -4), 4, 90, 0, 4), (w, -d)]
        inner = [(max(-w + thick, min(w - thick, a)), min(b, -thick)) for a, b in outer]
        inner[0], inner[-1] = (-w + thick, -d), (w - thick, -d)
        rows.append([[bm.verts.new((q.x - way.y * b, -79.5 - a, q.y + way.x * b)) for a, b in line] for line in (outer, inner)])
    for (o, i), (o2, i2) in zip(rows, rows[1:]):
        for k in range(1, len(o)):
            bm.faces.new((o[k - 1], o[k], o2[k], o2[k - 1]))
            bm.faces.new((i[k], i[k - 1], i2[k - 1], i2[k]))
        for k in (0, -1):
            bm.faces.new((o[k], i[k], i2[k], o2[k]))
    for o, i in (rows[0], rows[-1]):
        for k in range(1, len(o)):
            bm.faces.new((o[k - 1], o[k], i[k], i[k - 1]))
    p.add(bm, paint=paint)


@draw('fire_extinguisher')
def fire_extinguisher(p: Prop):
    """A powder extinguisher: a pressed bottle on a rubber foot, a valve with a carrying handle and a squeeze lever, a pin with its ring
    and seal, a gauge, a hose in a clip, and a label that says it all without a word. It hangs in two spring clips on the wall."""
    dark, red, cream = p.paints
    seal, green = ('#E8B23A', 'plastic'), ('#5E9E5A', 'paper')
    round_the_bottle = lambda q: Vector((sin(q.x / 66) * (66 + q.z), -79.5 - cos(q.x / 66) * (66 + q.z), q.y))

    p.moving = ''                                                              # what stays on the wall
    p.slab((0, -1.8, 250), oblong(70, 300, 14, 5), 3.6, 1.2, dark, FRONT)
    p.slab((0, -4.4, 250), oblong(26, 210, 12, 5), 4, 1.8, dark, FRONT)
    for z in (118, 382):
        p.turn((0, -3.6, z), [(0, 0), (9, 0), (9, 1), (7.6, 1.6), (0, 1.6)], CHROME, FRONT, 20)
        p.screw((0, -5.2, z), 5.4, CHROME, FRONT)
    for z in (141, 341):
        clip = [(76, -77.4), (73.4, -76.6), (70.6, -73.6), *[(69.4 * cos(a), -79.5 + 69.4 * sin(a)) for a in (.13 + (pi - .26) * k / 26 for k in range(27))], (-70.6, -73.6), (-73.4, -76.6), (-76, -77.4)]
        out = [(Vector(q) - Vector((0, -79.5))).normalized() for q in clip]
        p.sheet([[(x + n.x * bead, y + n.y * bead, z + up) for (x, y), n in zip(clip, out)] for up, bead in ((-11, 0), (-6.5, 0), (-3.4, 1.8), (3.4, 1.8), (6.5, 0), (11, 0))], dark, 2)
        for x in (-20, 20):
            p.turn((x, -12.6, z), [(4.4, -1), (4, 1), (2.4, 2.2), (0, 2.6)], CHROME, FRONT, 14)

    p.moving = 'extinguisher'
    dome = [(66 * cos(t), 342 + 65 * sin(t)) for t in (1.262 * k / 12 for k in range(13))]
    p.turn((0, -79.5, 0), [(0, 9), (50, 9), (56, 5.6), (61, 5), (65.4, 6.4), (67.6, 10), (67.8, 28), (67.4, 33), (65.6, 34.6), (64, 34)], dark)
    p.turn((0, -79.5, 0), [(65.6, 30), (66, 34), (66, 52), (66.9, 53.4), (66.9, 56), (66, 57.4), (66, 337.4), (66.9, 338.6), (66.9, 341), *dome, (19.4, 406), (18.6, 410), (18.6, 416)], red)
    # The label is printed on flat paper and wrapped around.
    def label(q):
        bar = lambda x, y, wide, tall, up, paint: q.slab((x, y, up / 2), oblong(wide, tall, tall * .48, 3), up, 0, paint)
        q.slab((0, 268, .3), oblong(232, 134, 9, 4), .6, 0, cream)
        bar(0, 322, 206, 15, 1.1, red)
        bar(0, 322, 96, 5, 1.6, cream)
        flame = soft([(0, -10), (6, -8.4), (8.4, -2), (6, 4), (3.4, 1.4), (1.6, 11), (-4, 4), (-7.6, -1), (-6.4, -8)], [3, 4, 3, 1, 1, .6, 3, 4, 4], 3, closed=True)
        can = [(-6, -10), (6, -10), (6, 3), (2.4, 6), (2.4, 9), (5, 9), (5, 11), (-2, 11), (-2, 6), (-6, 3)]
        bolt = [(3, 11), (-6, -2), (-.6, -2), (-3, -11), (6, 2.4), (.8, 2.4)]
        for x, sign in ((-32, flame), (0, can), (32, bolt)):
            q.slab((x, 296, .55), oblong(27, 27, 5, 3), 1.1, 0, red)
            q.slab((x, 296, .8), sign, 1.6, 0, cream)
        for k, wide in enumerate((62, 74, 54, 68)):
            q.slab((-42, 270 - 13 * k, .55), oblong(7.2, 7.2, 3.5, 3), 1.1, 0, red)
            bar(-33 + wide / 2, 270 - 13 * k, wide, 4.6, 1.1, dark)
        for s in (-1, 1):
            for k, wide in enumerate((40, 46, 36, 46, 42, 30, 44)):
                bar(s * 84, 302 - 12.6 * k, wide, 3.4, 1.1, dark)
    moved(p, label, round_the_bottle, 7.4)

    p.turn((0, -79.5, 0), [(0, 405), (21, 405), (23.6, 406.6), (23.6, 414.4), (21, 416), (0, 416)], CHROME, n=6)
    p.turn((0, -79.5, 0), [(18, 414), (23, 416), (26, 420), (26, 443), (24.6, 447), (21, 449.4), (15, 450), (13, 452), (13, 460), (0, 460)], dark, n=32)
    p.turn((0, -79.5, 0), [(5, 452), (5, 482)], CHROME, n=14)
    channel(p, curve([(-14, 456), (20, 459), (64, 461), (98, 456.6), (112, 452), (121, 447)], 4), 25, 13, 2.4, dark)
    channel(p, curve([(-17, 481), (-8, 487), (20, 493), (64, 502), (98, 509), (110, 510), (119, 508)], 4), 19, 14, 2.4, dark)
    cheek = soft([(-22, 441), (28, 441), (32, 462), (30, 480), (12, 482), (0, 492), (-18, 492), (-24, 480)], [2, 2, 4, 5, 5, 6, 8, 4], 4, closed=True)
    for s in (-1, 1):
        p.slab((0, -79.5 + s * 12.4, 0), cheek, 2.8, .9, dark, FRONT, steps=1)
        side = FRONT if s < 0 else Y
        p.turn((-10, -79.5 + s * 13.6, 481), [(5.4, -.6), (5, 1.4), (3, 2.8), (0, 3.2)], CHROME, side, 16)
    p.tube([(21, -99, 470.6), (21, -61, 470.6)], 2.4, CHROME, 10)                                   # the pin, its ring and the seal
    p.ball((21, -99.6, 470.6), 4, CHROME, 12)
    p.tube([(21 + 11.4 * sin(tau * k / 26), -101.4 - 1.6 * cos(tau * k / 26), 460 + 11.4 * cos(tau * k / 26)) for k in range(26)], 1.7, CHROME, 8, closed=True, ref=(0, 1, 0))
    p.tube(curve([(21, -101.6, 448), (30, -99, 440), (42, -94.4, 441), (47, -93.6, 452), (46, -92, 463), (40, -84, 465.6)], 5), 1.3, seal, 8)
    p.box((33.6, -99, 438.6), (13, 3, 8), 1.2, seal, turned(y=20))

    p.tube([(0, -100, 439), (0, -106, 439)], 7, CHROME, 14)                                           # the gauge
    p.turn((0, -104.4, 439), [(0, 0), (13, 0), (15.2, 1.2), (15.6, 3), (15.6, 7), (15, 8.6), (13.8, 9), (12.8, 8.4), (12.4, 7), (0, 7)], [CHROME] * 8 + [cream], FRONT, 32)
    for start, stop, paint in ((55, 125, green), (-20, 50, red), (130, 200, red)):
        p.slab((0, -111.6, 439), arc((0, 0), 11.2, start, stop, 7) + arc((0, 0), 8, stop, start, 7), .8, 0, paint, FRONT)
    p.slab((0, -112.2, 439), [(1.3, -4), (.3, 9.6), (-.3, 9.6), (-1.3, -4)], .8, 0, dark, FRONT)
    p.turn((0, -112, 439), [(0, 0), (2.4, 0), (2, 1), (0, 1.2)], dark, FRONT, 12)

    hose = curve([(-38, -79.5, 438), (-58, -79.8, 440), (-82, -82, 430), (-97, -85, 398), (-101, -88, 330), (-100, -90, 250), (-94, -91.4, 190), (-87, -91.5, 158)], 6)
    p.tube(hose, 8, dark, 14, ref=(0, 1, 0))
    p.turn((-20, -79.5, 437.6), [(12, 0), (12, 6), (9.4, 7), (9.4, 9), (10.6, 10), (10.6, 22), (9.8, 23), (7, 23)], CHROME, turned(y=-90), 18)
    p.turn((-85, -91.5, 0), [(0, 116), (7, 114), (10.4, 108), (13.8, 96.6), (15, 95), (16, 96.4), (15.4, 104), (12.6, 120), (11.6, 128), (12.6, 129), (12.6, 131.6), (11.4, 132.6), (11.4, 134.6),
                             (12.4, 135.6), (12.4, 138), (11.2, 139), (11.2, 154), (12.6, 155.4), (12.6, 159.6), (11.4, 161), (0, 161)], dark, n=22)
    p.turn((0, -79.5, 0), [(65, 165), (67.2, 165.6), (67.8, 167), (67.8, 177), (67.2, 178.4), (65, 179)], CHROME)                    # the clip for the hose
    grip = [(-90 + r * cos(t), -91.4 + r * sin(t)) for r, way in ((10.6, 1), (8.2, -1)) for t in (pi + .14 + way * (.8 + (tau - 1.6) * k / 16) for k in range(17))]
    p.slab((0, 0, 172), grip, 12, .5, CHROME, steps=1)
    p.box((-74, -90, 172), (15, 7, 9), .8, CHROME, turned(z=8))

    p.tube(curve([(77, -92.6, 447), (75, -94, 434), (75, -93.4, 424), (77, -92, 421), (79, -93.4, 424), (79, -94, 434)], 4), .9, cream, 6)       # who looked after it, and when
    p.slab((77, -93, 393), soft([(-16, -31), (16, -31), (16, 22), (9, 31), (-9, 31), (-16, 22)], 3, 3, closed=True), 1.2, 0, (cream, 'card'), turned(x=90, z=4), holes=[[(3 * cos(t), 25 + 3 * sin(t)) for t in (tau * k / 10 for k in range(10))]])
    for k in range(4):
        p.box((77 - .3, -93.9, 406 - 9 * k), (24 - 5 * (k % 2), 1, 2.6), 0, dark, turned(z=4))
    p.moving = None


# ---------- the lost things ----------

def folded(p, lo, hi, paints, top=lambda x, y: 0, wide=16, long=12):
    """One layer of folded cloth: round where it is folded, at the front, at the back and at the sides. top(x, y) raises or lowers what one
    sees of it. paints(y) says which colour the wool has there, so a stripe goes across."""
    (x0, y0, z0), (x1, y1, z1) = lo, hi
    thick, mid, corner = (z1 - z0) / 2, (z0 + z1) / 2, 34
    bends = [(1 - cos(a), sin(a)) for a in (pi / 2 * k / 5 for k in range(1, 5))]
    ys = [(y0 + thick * far, up) for far, up in bends]
    ys += [(y0 + thick + (y1 - y0 - 2 * thick) * k / long, 1) for k in range(long + 1)]
    ys += [(y1 - thick * far, up) for far, up in reversed(bends)]
    rings = []
    for y, up in ys:
        near = min(y - y0, y1 - y, corner)
        cut = corner - (corner ** 2 - (corner - near) ** 2) ** .5
        a, b, t = x0 + cut, x1 - cut, thick * up
        line = [(b - t + t * cos(e), mid + t * sin(e)) for e in (pi * k / 8 - pi / 2 for k in range(9))][1:]
        line += [(b - t + (a - b + 2 * t) * k / wide, mid + t) for k in range(1, wide)]
        line += [(a + t - t * cos(e), mid + t * sin(e)) for e in (pi / 2 - pi * k / 8 for k in range(9))]
        rings.append([(x, y, z + top(x, y) * up * max(0, min(1, (z - mid) / t))) for x, z in line])
    skin(p, rings, [paints((a[0][1] + b[0][1]) / 2) for a, b in zip(rings, rings[1:])])


def bobble_hat(p, at, turn, wool, fluff):
    """A knitted hat with a turned-up edge, sagged a little because no head is in it, and its bobble."""
    place = lambda a, r, z: Vector(at) + turn @ Vector((cos(a) * r * (1 + .03 * cos(2 * a + .5)), sin(a) * r, z - 5 * max(0, z / 128) * (1 + cos(a - 2.4))))
    p.loft([[place(a, r - 2.6 * rib * (k % 3 == 0), z) for k, a in enumerate(tau * k / 120 for k in range(120))] for r, z, rib in
            ((76, 3, 0), (82, 0, .8), (86.4, 3.6, 1), (88, 11, 1), (88, 24, 1), (86, 34, 1), (81.6, 38.4, .7), (75, 36, 0))], wool, caps=False)
    crown = [(83.4 * cos(t) ** .86, 30 + 93 * sin(t)) for t in (1.5 * k / 11 for k in range(12))]
    p.loft([[place(a, r - 3.6 * min(1, r / 40) * abs(cos(10 * a)) ** 3, z) for a in (tau * k / 80 for k in range(80))] for r, z in crown], wool)
    # The bobble: a ball of cut yarn ends, evenly spread by the golden angle, no two of the same length.
    dice, bm, heart = np.random.default_rng(3), bmesh.new(), Vector(at) + turn @ Vector((3, -2, 138))
    for k in range(120):
        up = 1 - 2 * (k + .5) / 120
        a, flat = k * pi * (3 - 5 ** .5), (1 - up * up) ** .5
        way = (Vector((cos(a) * flat, sin(a) * flat, up)) + Vector(dice.normal(0, .07, 3))).normalized()
        side, long = way.orthogonal().normalized(), dice.uniform(26, 31)
        over = way.cross(side)
        rows = [[bm.verts.new(heart + way * far + (side * cos(t) + over * sin(t)) * r) for t in (tau * j / 5 + k for j in range(5))] for far, r in ((12, 2.6), (long - 6, 4.9), (long - 1, 3.4))]
        for low, high in zip(rows, rows[1:]):
            for j in range(5):
                bm.faces.new((low[j - 1], low[j], high[j], high[j - 1]))
        bm.faces.new(rows[-1])
    p.add(bm, paint=fluff)
    p.ball(heart, 18, fluff, 12)


def scarf(p, wool, cream):
    """It comes from under the hat, goes over the edge of the tub and hangs down in front: eight ribs, two stripes and a fringe."""
    inside = curve([(46, 217), (2, 217), (-38, 238), (-82, 308), (-126, 353), (-164, 369.6), (-196, 372.4), (-211, 370.4), (-219.6, 362), (-223, 348), (-223.6, 331)], 3)
    line = [Vector(q) for q in inside] + [Vector((-223.6, 331 - 11.5 * k)) for k in range(1, 20)]
    bow = lambda far, down: 5 * down * sin(2.2 * far + 1.1)                     # it does not hang flat
    rings, paints = [], []
    for i, q in enumerate(line):
        way = (line[min(i + 1, len(line) - 1)] - line[max(i - 1, 0)]).normalized()
        out, down = Vector((0, way.y, -way.x)), max(0, 331 - q.y) / 216 * (q.x < -200)
        wide = 98 - 8 * exp(-((q.x + 200) / 40) ** 2) + 9 * down
        x = 122 + 46 * i / (len(line) - 1) + 3 * sin(i / 4)
        ring = []
        for j in range(25):
            far = 2 * j / 24 - 1
            rib = 0 if j in (0, 24) else 2.4 if j % 3 == 0 else 5.4
            ring.append(Vector((x + wide / 2 * far, q.x, q.y)) + out * (rib + bow(far, down) + 1.6 * sin(3 * far + i / 5)))
        ring += [Vector((x + wide / 2 * far, q.x, q.y)) + out * (bow(far, down) - 4.6) for far in (.9, .3, -.3, -.9)]
        rings.append(ring)
        if i:
            z = (q.y + line[i - 1].y) / 2
            paints.append(cream if q.x < -220 and (262 < z < 285 or 181 < z < 204.5) else wool)
    skin(p, rings, paints)
    for k in range(6):
        far = 2 * (k + .5) / 6 - 1
        x, y, swing = 168 + 51 * far, -223.6 - bow(far, 1), 2 * far + k % 2 * 2 - 1
        cord(p, curve([(x, y, 118), (x + swing, y, 106), (x + 2 * swing, y, 94), (x + 2.4 * swing, y, 87)], 2), 6, .9, wool)


def boot(p, at, turn, rubber, cream):
    """A child's rubber boot, most of it seen from its sole: lugs under the ball of the foot and the heel, and a strip around the edge."""
    foot = curve([(-4, -117), (18, -110), (34, -88), (38, -62), (33, -30), (28, 0), (29, 25), (22, 43), (0, 50), (-22, 43), (-29, 25), (-27, 0), (-31, -30), (-38, -60), (-35, -88), (-24, -110)], 2, closed=True)
    place = lambda q: Vector(at) + turn @ Vector(q)
    flat = lambda grow, z: [place((x * (1 + grow / 36), y + (grow if y > 0 else -grow) * min(1, abs(y) / 40), z)) for x, y in foot]
    p.loft([flat(-5, 0), flat(-1, .6), flat(1.4, 3), flat(1.8, 9), flat(1.4, 15), flat(-1, 17)], cream)

    def lugs(q):
        for y, wide in ((-101, 38), (-87, 58), (-73, 64), (-59, 64), (-45, 58), (18, 46), (32, 42)):
            w = wide * .22
            for s in (-1, 1):
                q.slab((s * wide * .25, y + 2, -1), [(-w, -3.6 - s * 2.4), (w, -3.6 + s * 2.4), (w, 3.6 + s * 2.4), (-w, 3.6 - s * 2.4)], 5, 1, rubber, steps=1)
    moved(p, lugs, place)

    rows = [flat(-1.4, 14), flat(-.6, 18), flat(-.6, 30), flat(-2.4, 32)]
    for z, wide, front, back, own in ((40, 37, 113, 48, .3), (50, 36, 107, 47.6, .55), (59, 34.6, 97, 47, .75), (67, 33.4, 83, 46.6, .9), (75, 32.6, 67, 46.4, 1), (84, 32.4, 55, 46.4, 1), (96, 32.6, 48, 46.6, 1), (120, 33.4, 45, 47, 1), (205, 37, 45, 50, 1)):
        ring = []
        for k, (x, y) in enumerate(foot):                                      # from the shape of the sole to the oval of the leg
            a = tau * k / len(foot) - pi / 2
            c, d = (abs(v) ** .84 * (1 if v > 0 else -1) for v in (cos(a), sin(a)))
            ring.append(place(Vector((x * wide / 38, y * (front / 117 if y < 0 else back / 50), z)).lerp(Vector((wide * c, d * (front if d < 0 else back), z)), own)))
        rows.append(ring)
    p.loft(rows, rubber)


def toy_ball(p, at, r, turn, tones, cap):
    """A rubber ball with eight fields and a cap at each end."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=32, v_segments=14, radius=r)
    for f in bm.faces:
        x, y, z = f.calc_center_median()
        f.material_index = 2 if abs(z) > r * .88 else int((np.arctan2(y, x) % tau) / tau * 8) % 2
    p.add(bm, at, turn=turn, faces=lambda f: (*tones, cap)[f.material_index])


@draw('lost_box')
def lost_box(p: Prop):
    """The blue box of the lost property notice, with this week's things in it: a jumper, somebody's jeans, a bobble hat, a scarf, one
    boot and a ball."""
    blue, deep, green, coral, cream, yellow = p.paints
    leaf, rose, white, sun = (green, 'knit'), (coral, 'knit'), (cream, 'knit'), (yellow, 'knit')

    out, into = (lambda z: 30 * z / 340), (lambda z: 2 + 20 * (z - 100) / 265)
    p.loft([[(x, y, z) for x, y in oblong(540 + 2 * g, 340 + 2 * g, 40 + g, 9)] for g, z in
            [(-12, 0), (-4, 0), (-1, 2), (.6, 7), (out(52) - 2.6, 52), (out(58), 58), (out(300), 300), (29.4, 334), (31, 338.6), (39, 339.4), (41, 337), (41.6, 333), (43.6, 332), (45.4, 334),
             (45.8, 340), (45.6, 357), (43.6, 362.6), (39, 365.2), (31, 365.2), (26, 363), (22.6, 358), (into(340), 340), (into(116), 116), (-2, 106), (-10, 100.6), (-20, 100)]], blue)
    for s in (-1, 1):
        p.tube(soft([(s * 288, -58, 295), (s * 326.4, -58, 295), (s * 326.4, 58, 295), (s * 288, 58, 295)], [0, 18, 18, 0], 5), 9.6, deep, 13, ref=(0, 0, 1))
        for y in (-58, 58):
            p.slab((s * 297, y, 295), oblong(40, 40, 10, 4), 6, 2, deep, turned(y=s * 84.9))

    # The jumper: folded twice, its neck away from us, one sleeve over the front.
    stripes = lambda y: white if -36 < y < -14 or 8 < y < 30 else leaf
    folded(p, (-239, -129, 99), (49, 139, 172), lambda y: leaf, wide=2, long=3)
    folded(p, (-233, -125, 168), (43, 135, 240), lambda y: leaf, wide=2, long=3)
    neck = lambda x, y: ((x + 95) / 62) ** 2 + ((y - 84) / 38) ** 2
    folded(p, (-236, -129, 234), (46, 134, 297), stripes, lambda x, y: 5 * sin(x / 37 + 1) * cos(y / 41 + x / 90) - 5 - 17 * max(0, min(1, 1.35 - neck(x, y))), 18, 20)
    collar = []
    for k in range(120):
        a, rib = tau * k / 120, 1.5 * (k % 3 == 0)
        mid, side = Vector((-95 + 57 * cos(a), 84 + 33 * sin(a), 290.6 + 3 * sin(a))), Vector((cos(a), sin(a), 0))
        collar.append([mid + side * (11 - rib * .6) * cos(e) + Vector((0, 0, (7 - rib) * sin(e) + 4 * cos(e) * -1)) for e in (tau * j / 8 for j in range(8))])
    p.loft(collar, leaf, closed=True)
    arm = curve([(-14, 88, 270), (12, 58, 292), (2, 10, 303), (-36, -38, 304), (-82, -72, 301), (-116, -88, 296)], 3)

    def tube_of_wool(q, way, w, t, n, rib=0.0):
        """One ring of a flat sleeve. Its points lie close together where it bends, or evenly if it has ribs."""
        side = way.cross(Vector((0, 0, 1))).normalized()
        turns = [b if rib else np.arctan2(t * sin(b), w * cos(b)) for b in (tau * j / n for j in range(n))]
        return [q + side * (w - rib * (j % 3 == 0)) * cos(a) + Vector((0, 0, (t - rib * (j % 3 == 0)) * sin(a))) for j, a in enumerate(turns)]
    ways = [(arm[min(i + 1, len(arm) - 1)] - arm[max(i - 1, 0)]).normalized() for i in range(len(arm))]
    skin(p, [tube_of_wool(q, way, (22, 31, 37)[i] if i < 3 else 42 - .9 * i, 14 - .1 * i, 20) for i, (q, way) in enumerate(zip(arm, ways))], [white if i in (6, 7, 10, 11) else leaf for i in range(len(arm) - 1)])
    p.loft([tube_of_wool(arm[-1] + ways[-1] * far, ways[-1], 27 + grow, 11 + grow, 54, 1.9) for far, grow in ((-4, -2), (-2, 2), (1, 3.2), (24, 2.6), (27, 1), (27.6, -2), (22, -3.4))], leaf)

    jeans = (deep, 'denim')
    folded(p, (70, -100, 99), (250, 150, 158), lambda y: jeans, wide=2, long=2)
    folded(p, (74, -97, 154), (246, 147, 213), lambda y: jeans, lambda x, y: 2 * sin(x / 30) * cos(y / 33), 5, 6)
    bobble_hat(p, (160, 66, 208), turned(x=-9, y=-3), sun, white)
    scarf(p, rose, white)
    boot(p, (242, -134, 314), turned(x=205, y=27, z=-4), ('#E58B3A', 'rubber'), (cream, 'rubber'))
    toy_ball(p, (-232, 132, 306), 46, turned(x=-24, y=-32), ((cream, 'rubber'), (coral, 'rubber')), (yellow, 'rubber'))

    def picture(q):                                                            # somebody has drawn what the box is for
        paper, crayon = (cream, 'paper'), (coral, 'paper')
        q.slab((0, 0, .5), soft([(-76, -56), (76, -56), (76, 56), (-76, 56)], 2, 2, closed=True), 1, 0, paper)
        mitten = soft([(-42, -34), (-12, -34), (-12, -8), (0, 6), (4, 18), (-3, 22), (-13, 12), (-13, 26), (-22, 38), (-34, 38), (-43, 26)], [2, 2, 4, 5, 5, 5, 3, 8, 8, 8, 8], 4, closed=True)
        q.slab((-4, 0, .9), mitten, 1.8, 0, crayon)
        for y in (-29, -21):
            q.slab((-31, y, 1.3), oblong(24, 3, 1.4, 2), 2.6, 0, paper)
        q.tube([(x, y, 1.2) for x, y in curve([(20, 14), (25, 27), (38, 32), (51, 25), (52, 11), (42, 1), (37, -8), (37, -16)], 3)], 3.4, (blue, 'paper'), 8)
        q.ball((37, -29, 1.2), (4.4, 4.4, 3.4), (blue, 'paper'), 12)
        for s in (-1, 1):
            q.slab((s * 70, 51, 1.6), [(-17, -7), (17, -7), (15.6, -3.5), (17, 0), (15.6, 3.5), (17, 7), (-17, 7), (-15.6, 3.5), (-17, 0), (-15.6, -3.5)], .9, 0, (yellow, 'paper'), turned(z=-s * 42))
    slope = turned(x=95.05, y=3)
    moved(p, picture, lambda q: Vector((-108, -170 - out(186), 186)) + slope @ q)
