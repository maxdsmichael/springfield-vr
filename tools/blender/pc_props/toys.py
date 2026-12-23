"""Toys: a bath duck, a teddy bear, a tank, a telephone, a bat, a slingshot and a skateboard."""
import math
from math import cos, pi, sin, tau

import bmesh
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

from . import draw
from .kit import Prop, X, Y, arc, curve, oblong, soft, turned


def facing(out, up=(0, 0, 1)):
    """The turn of something that is drawn flat with z outwards: it looks along `out`, and its y points up."""
    z = Vector(out).normalized()
    x = Vector(up).cross(z).normalized()
    return Matrix((x, z.cross(x), z)).transposed()


def skin(p: Prop):
    """The surface of what is drawn so far, to lay an eye, a seam or a wing on it: a function that shoots a ray at it
    and answers (point, way out)."""
    tree = BVHTree.FromPolygons(p.points, p.polys)

    def hit(start, way):
        at, out = tree.ray_cast(Vector(start), Vector(way))[:2]
        return at, out if out.dot(Vector(way)) < 0 else -out
    return hit


def moulded(p: Prop, at, paint, bend, n=24, rows=12, full=2.0, only=None):
    """A ball of radius 1 that `bend` gives another shape: it gets x, y, z of a point and answers its place.
    full: 2 is a ball, 3 a cushion with fuller edges. only: the part of the ball that anybody can see."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=n, v_segments=rows, radius=1)
    if only:
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if not only(*f.calc_center_median())], context='FACES')
    for v in bm.verts:
        x, y, z = v.co
        k = ((x * x + y * y) ** (full / 2) + abs(z) ** full) ** (-1 / full)
        v.co = bend(x * k, y * k, z * k)
    p.add(bm, at, paint)


def patch(p: Prop, hit, at, look, outline, heights, paint, rise=lambda q: 1):
    """Something soft that lies on a skin: a wing, a paw's pad. outline: its points in a plane at `at`, turned by `look`.
    They fall on the skin along that plane's z. heights: from the rim to the middle, (share of the outline, how high).
    rise: how much of that height a point of the plane gets."""
    middle, way, rings = sum((Vector(q) for q in outline), Vector((0, 0))) / len(outline), look @ Vector((0, 0, -1)), []
    for share, high in heights:
        spots = [middle + (Vector(q) - middle) * share for q in outline]
        rings.append([hit(Vector(at) + look @ q.to_3d(), way)[0] - way * high * rise(q) for q in spots])
    p.loft(rings, paint)


@draw('rubber_duck')
def rubber_duck(p: Prop):
    """One soft vinyl body, a smiling bill in two halves, wings with three feathers, and the squeaker in its foot."""
    yellow, gold, orange, black, white = '#FED90F', '#F2BE0C', '#F07824', '#1A1010', '#FFFFFF'

    def body(q):
        q.turn((-3, 0, 0), soft([(0, .6), (27, .6), (37, 7), (42.8, 20), (42.8, 34), (36, 49), (20, 58), (0, 60)], 14), yellow, n=44, oval=(1.12, 1))
        q.ball((17, 0, 33), (29.4, 35, 27), yellow, 32)                                  # the chest
        q.tube(curve([(-10, 0, 32), (-30, 0, 36), (-47, 0, 46), (-56.6, 0, 56.6), (-59.4, 0, 63.4)], 4),
               [33, 32.4, 31.5, 30.4, 29, 27.2, 25, 22.8, 20.6, 18.6, 16.8, 15.2, 13.8, 12.6, 11.5, 10.6, 10], yellow, 28)
        q.ball((-59.4, 0, 63.4), 10, yellow, 20)
        q.tube([(8, 0, 40), (22, 0, 64)], [28, 23], yellow, 28)
        q.ball((24, 0, 70.2), (30.4, 28.8, 30.4), yellow, 36)
    p.melt(body, yellow, 3, 9, 3730)
    lay = skin(p)

    # The bill: the mouth climbs to the cheeks, and that is the smile.
    mouth = lambda x, y: 60.6 + 6 * y * y + 2.6 * max(x, 0) ** 3
    seen = lambda x, y, z: x > -.35
    moulded(p, (47, 0, 0), orange, lambda x, y, z: (27.4 * x, 20.6 * y, mouth(x, y) + z * (10 - 3.4 * x if z > 0 else 2)), 22, 12, 2.4, seen)
    moulded(p, (47, 0, -1.4), orange, lambda x, y, z: (23 * x, 17 * y, mouth(x, y) + z * (.4 if z > 0 else 5.4)), 18, 10, 2.3, seen)
    bill = skin(p)
    for side in (-1, 1):
        at, out = bill((61, side * 7, 100), (0, 0, -1))
        p.ball(at, (2.2, 1.1, .5), ('#A94A10', 'rubber'), 8, facing(out, (1, -side * .5, 0)))   # a nostril

        at, out = lay((43 + 38, side * 42, 82), (-38, -21 * side, -6))
        look = facing(out)
        p.turn(at, [(5.6, -1), (5.4, .8), (4.2, 1.8), (2.3, 2.4), (0, 2.6)], black, look, 20, (1, 1.25))
        p.turn(at + look @ Vector((2 * side, 2.8, 1.7)), [(2.1, -.4), (1.6, .6), (0, 1)], white, look, 12, (1, 1.12))

        # A wing: a pillow with three feather tips, laid on the side of the body.
        wing = curve([(15.5, 33), (8, 41.5), (-10, 46.5), (-30, 50.5), (-42.5, 53), (-43, 49), (-32, 43), (-38, 41), (-37.5, 37.5),
                      (-26, 34), (-29, 31.5), (-27.5, 28), (-12, 24), (6, 25)], 3, closed=True)
        patch(p, lay, (0, side * 90, 0), Matrix(((1, 0, 0), (0, 0, side), (0, 1, 0))), wing,
              ((.97, -3), (1, 3), (.95, 7), (.8, 10.8), (.5, 13.2), (.05, 14)), gold, lambda q: min(1, .3 + (16 - q.x) / 50))
    p.turn((-4, 0, 1), [(9, -.6), (8.8, .9), (7.6, 1.4), (4.6, 1.3), (4, .7), (0, .7)], [gold, gold, gold, gold, black], turned(x=180), 20)


@draw('barts-room/bat')
def bat(p: Prop):
    """Turned from one piece of ash: a long barrel, a thin neck and a knob. A star is burnt into the barrel, and cloth
    tape is wound around the handle."""
    wood, burnt, cloth = '#A56E1D', ('#5E3510', 'timber'), ('#DDD4C6', 'linen')
    p.stand((102.1, 74.6, 0), turned(y=22.6, z=216.4))                        # it leans on the wall, its barrel down
    line = curve([(38, 34), (37.6, 66), (36.4, 108), (33, 200), (28, 300), (22.4, 400), (18.4, 490), (15.6, 560), (14.4, 604), (16, 618),
                  (23, 628.5), (30, 636), (32.6, 645), (30.4, 654.5), (23, 660.6)], 4)
    wide = lambda z: next(a[0] + (b[0] - a[0]) * (z - a[1]) / (b[1] - a[1]) for a, b in zip(line, line[1:]) if a[1] <= z <= b[1])

    def at(angle, z, out):
        return (wide(z) + out) * cos(angle), (wide(z) + out) * sin(angle), z
    end = [(0, 7.5), (3, 7.6), (4, 8.6), (5, 7.6), (14, 7.9), (24, 9.8), (31.4, 14.4), (36, 22)]      # the pit of the lathe's point
    p.turn((0, 0, 0), [*end, *line, (12, 662.6), (0, 662.8)], wood, n=48)

    for z, high in ((424, 5), (414, 1.6)):
        p.turn((0, 0, 0), [(wide(z) - .3, z), (wide(z) + .15, z + .3), (wide(z + high) + .15, z + high - .3), (wide(z + high) - .3, z + high)], burnt, n=48)
    star = lambda k, r, i, n: (k * r * sin(tau * i / n) * (1 if i % 2 else .45), k * r * cos(tau * i / n) * (1 if i % 2 else .45))
    for rings in ([[(k * 17 * sin(tau * i / 40), k * 32 * cos(tau * i / 40)) for i in range(40)] for k in (1, .93)],
                  [[star(k, 13, i, 10) for i in range(10)] for k in (1, .75, .5, .25, .01)]):
        p.loft([[at(pi + x / 33, 176 - z, .35) for x, z in ring] for ring in rings], burnt, caps=False)

    # The tape goes around from the knob down. Each turn lies on the last one, so its upper edge stands up, where a person
    # who looks down at the bat sees it. That edge is grey from many hands.
    n, pitch, low, high = 28, 15, 441, 617
    for paint, side in ((cloth, ((0, 0), (0, .3), (.15, .5), (.88, 1.8), (.94, 1.8))), (('#8F8474', 'linen'), ((.94, 1.8), (1, 1.4), (1, 0)))):
        rows = []
        for up, lift in side:
            spots = ((i, low + min(max((i / n - 1 + up) * pitch, 0), high - low)) for i in range(n * round((high - low) / pitch + 1) + 1))
            rows.append([at(tau * i / n, z, .2 + lift) for i, z in spots])
        p.sheet(rows, paint)
    for z in (438, 611):                                                      # one last turn holds each end
        p.turn((0, 0, 0), soft([(wide(z) - .5, z), (wide(z) + 2.2, z), (wide(z + 9) + 2.2, z + 9), (wide(z + 9) - .5, z + 9)], .8, 2), cloth, n=32)


@draw('barts-room/skateboard')
def skateboard(p: Prop):
    """Layers of maple, pressed so that nose and tail turn up, and two cast trucks. A truck is a base plate and a hanger
    that rocks between two rubber rings on a slanting bolt, so the board steers when you lean. skateboard.gd lays the grip
    tape on it, 12.8 mm up: the top stays flat there, and only the stripe and the bolts look out of it."""
    red, stripe = ('old', 1), ('old', 4)
    maple, glue, steel = ('#E3BE84', 'maple'), ('#B58850', 'maple'), ('#C9CDD2', 'steel')

    # The deck: its outline once for each layer, a little smaller at the edges. The two ends rise.
    end = [(300 + 100 * sin(pi / 44 * k) ** .9, 100 * cos(pi / 44 * k) ** .9) for k in range(1, 22)]
    half = [(400, 0), *end[::-1], (300, 100), (270, 100), (-270, 100), (-300, 100), *((-x, y) for x, y in end), (-400, 0)]
    m, n = len(half) - 1, 2 * len(half) - 2
    ring = half + [(x, -y) for x, y in half[-2:0:-1]]
    layers = [(12, -3, red), (5, -3, red), (1.4, -2, red), (0, .2, red), (0, 2, maple), (0, 2.7, glue), (0, 4.5, maple), (0, 5.2, glue), (0, 7, maple),
              (0, 7.7, glue), (0, 9.2, maple), (1.2, 11.6, red), (4.6, 12.5, red), (12, 12.5, red)]
    bm, rows, paints = bmesh.new(), [], {}
    for way, z, _ in layers:
        rows.append([bm.verts.new((max(-300, min(x, 300)) * way / 100 + x * (1 - way / 100), y * (1 - way / 100),
                                   z + 10.8 * (max(0, abs(x) - 300) / 100) ** 1.7)) for x, y in ring])
    for low, high, (_, _, paint) in zip(rows, rows[1:], layers[1:]):
        for j in range(n):
            paints[bm.faces.new((low[j - 1], low[j], high[j], high[j - 1]))] = paint
    for row in (rows[0], rows[-1]):                       # across, from one edge to the other
        for j in range(m):
            bm.faces.new(dict.fromkeys((row[j], row[j + 1], row[(n - j - 1) % n], row[-j])))
    bm.normal_update()

    def paint(f):
        x = f.calc_center_median().x
        return paints.get(f, red) if paints.get(f, red) != red else ('old', 2) if x > 300 else ('old', 3) if x < -300 else red
    p.add(bm, faces=paint)
    p.slab((0, 0, 13), oblong(600, 30, 15), 2, .8, stripe)
    zigzag = [(-150, 6), (-30, 34), (-18, 8), (62, 30), (150, -6), (30, -34), (18, -8), (-62, -30)]
    p.slab((0, 0, -3.1), soft(zigzag, 3, 2, closed=True), .8, .2, stripe)

    for way, grey in ((1, ('old', 5)), (-1, ('old', 6))):
        p.stand((220 * way, 0, 0), turned(z=0 if way > 0 else 180))           # x points to the near end of the board
        bolts = [(x, y) for x in (-26.5, 26.5) for y in (-20.5, 20.5)]
        for x, y in bolts:
            p.screw((x, y, 12), 4.8, steel)
            p.turn((x, y, -17), [(0, 0), (4.4, 0), (5.2, .8), (5.2, 5), (0, 5)], steel, n=6)
        p.slab((0, 0, -5.5), oblong(80, 60, 10), 5, 1, stripe)              # a soft pad, so that the bolts do not rattle
        p.stack((0, 0, 0), [(-14, 62, 42, 8), (-10.5, 74, 54, 8), (-8, 74, 54, 8)], grey, 1.2)
        p.turn((25, 0, -22), [(0, 0), (6, 0), (7.6, 1.4), (10.5, 9), (0, 9)], grey)                # the cup that the hanger's nose sits in

        way = Vector((-.36, 0, -.93)).normalized()
        lean, top = facing(way, (0, 1, 0)), Vector((-4, 0, -13))

        def hanger(q):
            q.tube([(0, -61, -40), (0, 61, -40)], 7.6, grey, 24)
            q.turn(top + way * 9.6, [(0, 0), (12, 0), (13, 3), (12, 6.4), (0, 6.4)], grey, lean)
            for y in (-1, 1):
                q.tube([(0, y * 46, -39.6), (-7, y * 5, -26)], [5.6, 8], grey, 20)
            q.tube([(-4, 0, -36), (8, 0, -31), (25, 0, -17)], [9, 8.4, 5], grey, 20)
        p.melt(hanger, grey, 2.4, 3, 3000)
        for t in (1, 16.4):
            p.turn(top + way * t, soft([(0, 0), (9, 0), (10.6, 4.3), (9, 8.6), (0, 8.6)], 2, 2), stripe, lean)
        p.turn(top + way * 25, [(0, 0), (10, 0), (10, 1.4), (6.4, 1.5), (6.4, 5.6), (3.6, 5.7), (3.6, 7.4), (2.6, 8.2), (0, 8.2)], steel, lean, 18)
        p.tube([(0, -106, -40), (0, 106, -40)], 4, steel, 14)
        for y in (-1, 1):
            p.turn((0, y * 101.5, -40), [(0, -2.6), (6, -2.6), (7, -1.8), (7, 1.8), (6, 2.6), (0, 2.6)], steel, turned(x=90), 6)
    p.stand()


@draw('barts-room/wheel 1', 'barts-room/wheel 2', 'barts-room/wheel 3', 'barts-room/wheel 4')
def wheel(p: Prop):
    """Poured plastic with round lips on a ball bearing. The print on both sides shows that it spins."""
    cream, print_, steel, rubber = ('old', 0), ('old', 1), ('#C9CDD2', 'steel'), ('#2E2D33', 'rubber')
    face = [(4, 15.2), (5.6, 15.2), (5.6, 14.6), (9.2, 14.6), (9.4, 15.2), (11, 15.2), (11, 14), (12, 14), (13.4, 16.2), (20.6, 17.8)]
    kinds = [steel, steel, rubber, steel, steel, steel, cream, cream, cream]
    lip = arc((21, 11), 7, 90, 0, 7)
    half = [(0, 15.2), *face, *lip]
    paints = [steel, *kinds, *[cream] * len(lip)]
    p.turn((0, 0, 0), [(r, -h) for r, h in half] + half[::-1], paints + [cream] + paints[::-1], Y, 40)
    for side in (-1, 1):
        rows = []
        for share in (0, 1):
            row = []
            for i in range(29):
                a, r = tau * (.08 + .72 * i / 28), 15 + share * (5.4 - 4.6 * i / 28)
                row.append((-side * r * sin(a), side * (16.65 + (r - 15) * .222), r * cos(a)))
            rows.append(row)
        p.sheet(rows, print_)


@draw('barts-room/slingshot')
def slingshot(p: Prop):
    """A forked branch, sawn off at three ends, with the stump of a twig. Strips of an old bicycle tube are wound around
    the arms, below the places where slingshot.gd ties the band."""
    wood, sawn, ring, strip = '#994F00', '#E8CB88', ('#C08E48', 'pine'), '#43464C'
    p.stand((-2, 1.2, 0), turned(z=-29.2))                                    # the fork lies along x
    left = curve([(-1, 0, 62), (-7, 0, 78), (-17, 0, 90.5), (-28.5, 0, 105), (-37.6, 0, 119), (-42.6, 0, 129.4)], 3)
    right = curve([(1, 0, 62), (7, 0, 78), (16.5, 0, 89.5), (28, 0, 103.6), (40.4, 0, 117.5), (48.3, 0, 127.6)], 3)
    foot = curve([(.6, 0, .4), (0, 0, 10), (-.8, 0, 28), (.6, 0, 48), (0, 0, 74)], 3)[::-1]
    twig = [Vector((25.5, -2.4, 96)), Vector((31.4, -8.2, 91.2))]
    ends = [(line[-1], (line[-1] - line[-2]).normalized(), r) for line, r in ((left, 8.8), (right, 8.8), (foot, 10.4), (twig, 4.3))]

    def branch(q):
        for line, (at, way, _), r in zip((left, right, foot, twig), ends, (
                [9.8, 10, 10.1, 10, 9.7, 9.4, 9.2, 9, 8.9, 8.8, 8.8, 8.7, 8.6, 8.7, 9, 9], [9.8, 10, 10.1, 10, 9.7, 9.4, 9.2, 9, 8.9, 8.8, 8.8, 8.7, 8.6, 8.7, 9, 9],
                [10.6, 10, 9.6, 9.2, 9, 8.9, 8.9, 9, 9.4, 9.8, 10.2, 10.5, 10.6], [5.8, 4.6])):
            q.tube([*line, at + way * 7], [*r, r[-1]], wood, 24)
        q.ball((0, 0, 82), (6, 7, 7), wood)                                   # wood grows into the fork

    def saws(q):
        for at, way, r in ends:
            q.box(at + way * 10, (r * 2.6, r * 2.6, 20), 0, sawn, facing(way, (0, 1, 0)))
    p.cut(lambda q: q.melt(branch, wood, 2.7, 3, 3300), saws, .4)
    for at, way, r in ends:
        for share in (.3, .62):                           # it grew for years
            p.turn(at + way * .12, [(r * share + .35, 0), (r * share - .35, 0)], ring, facing(way, (0, 1, 0)), 20)
    for at, way in (((-33.3, 0, 113.2), (-.55, 0, .835)), ((36.6, 0, 113.4), (.67, 0, .74))):
        wound = [(9.2 + 1.7 * sin(pi * k / 4), 3.3 * (turn + k / 4 - 2)) for turn in range(4) for k in range(5 if turn == 3 else 4)]
        p.turn(at, [(8, -6.6), *wound, (8, 6.6)], strip, facing(way, (0, 1, 0)), 20)


@draw('rumpus-room/teddy bear')
def teddy_bear(p: Prop):
    """Sewn from plush and stuffed: a seam pulls the head and the tummy in along the middle. Glass eyes, an embroidered
    nose and mouth, and pads on the paws. It sits and looks along -y."""
    fur, cream, thread, glass = ('old', 1), ('old', 9), ('#5E3A1C', 'knit'), ('#231815', 'plastic')
    pillow = ((1, -2), (1, .6), (.93, 2), (.72, 3.2), (.4, 3.8), (.04, 4))

    def seamed(x, y, z, wide):
        """A point of the ball, moved closer to the seam in the middle, where the thread pulls the fabric in."""
        a = math.atan2(x, -y)
        half = 0 if abs(a) < pi / 2 else math.copysign(pi, a)                  # the seam goes on down the back
        a = math.copysign((abs(a - half) * 2 / pi) ** 1.5 * pi / 2, a - half) + half
        r = (x * x + y * y) ** .5
        x, y = r * sin(a), -r * cos(a)
        return Vector((x, y, z)) * (1 - .045 * math.exp(-(x * wide / 3) ** 2))

    def tummy(x, y, z):
        x, y, z = seamed(x, y, z, 86)
        return x * (86 - 13 * z), y * (74 - 11 * z) - 4 * (1 - z * z), z * 88

    def head(x, y, z):
        x, y, z = seamed(x, y, z, 72)
        return x * (74 - 5 * z), y * (66 - 3 * z), z * 66
    moulded(p, (0, 0, 9), fur, tummy, 40, 22, 2.15)
    moulded(p, (0, -2, 142), ('old', 2), head, 40, 22, 2.1)
    p.ball((0, 68, -46), 16, fur, 18)                                         # the tail

    for side, arm, leg, ear in ((-1, 5, 7, 3), (1, 6, 8, 4)):
        # An ear is a bowl: fur outside, cream inside. Its lower half is sewn into the head.
        rim = [*arc((22, 4.4), 4.2, -20, 170, 5), (17, 3.4)]
        p.turn((side * 56, 4, 203), [(0, -13), (13, -11.6), (21.6, -6.4), (25, 0), *rim, (12, .8), (6, -.6), (0, -1)],
               [('old', ear)] * (3 + len(rim)) + [cream] * 3, facing((side * .26, -1, .1)), 32)

        way = Vector((side * .42, -.5, -.62)).normalized()                     # from the shoulder to the paw
        look = facing(way)
        moulded(p, (side * 90, -21, 37), ('old', arm), lambda x, y, z: look @ Vector((x * (27 + 3.4 * z), y * (27 + 3.4 * z) + 5 * z * z, z * 52)), 26, 16, 2.4)
        moulded(p, (side * 46, -82, -43), ('old', leg), lambda x, y, z: (side * (x * (31 + 3.6 * z) + 2 * z), -z * 48, y * (32 + 4.4 * z) + 2 * z), 28, 16, 2.9)
    lay = skin(p)

    def pad(at, way, rx, ry, up=(0, 0, 1)):
        patch(p, lay, at, facing(way, up), [(rx * cos(tau * k / 20), ry * sin(tau * k / 20)) for k in range(20)], pillow, cream)
    for side in (-1, 1):
        pad((side * 111, -140, 11), (side * .1, -1, -.1), 15.5, 17)
        pad((side * 48, -200, -50), (0, -1, 0), 17.5, 14.5)
        for x, z, r in ((-17.5, -28, 5.6), (0, -22, 6.2), (17.5, -28, 5.6)):   # three toes
            pad((side * 48 + x, -200, z), (0, -1, 0), r, r)

        at, out = lay((side * 27, -200, 157), (0, 1, 0))
        look = facing(out)
        p.turn(at, [(8, -1.5), (8, 1), (7, 3.2), (4.4, 4.9), (0, 5.5)], glass, look, 18)

    # The face. The muzzle has two cheeks, and the thread under the nose holds them together.
    moulded(p, (0, -62, 124), cream, lambda x, y, z: (x * (33 - 5 * z), y * 27 * (1 - .07 * math.exp(-(x * 9) ** 2) * (z < .2)), z * 25), 32, 18, 2.1)
    face = skin(p)
    at, out = face((0, -200, 137), (0, 1, 0))
    look = facing(out)
    moulded(p, at, thread, lambda x, y, z: look @ Vector((x * (10 + 4 * y), y * 7.6, 3.6 * z)), 20, 10, 2.5)
    for line in ([(0, 130), (0, 124), (0, 117)], [(0, 117.4), (-5, 112.4), (-12, 111.6), (-18.6, 115)], [(0, 117.4), (5, 112.4), (12, 111.6), (18.6, 115)]):
        p.tube([face((x, -200, z), (0, 1, 0))[0] for x, z in curve(line, 4)], 1.5, thread, 6)
    for k in range(12):                                                       # the last seam was closed by hand
        z = -46 + 11 * k
        p.tube([face((side * 5, -200, z + side * 1.6), (0, 1, 0))[0] for side in (-1, 1)], 1.1, thread, 6)


@draw('toy_phone')
def toy_phone(p: Prop):
    """A desk telephone: a shell on a flat base, with a parting line between them, a cradle with two saddles, and chrome
    pins that the handset holds down. phone.gd lays a picture of the keys on the plate and draws the cord. Where nothing
    works the phone, both are drawn here."""
    pink, mint, chrome, black, cream = '#DF86B8', '#94B4A8', '#CED6DC', '#2A262C', ('#F1E7D3', 'plastic')
    works = 'behaviour' in p.prop

    p.moving = ''
    slope = lambda z: -84.5 + (z - 56.5) / math.tan(math.radians(22.5))       # the front, as steep as the plate
    levels = [(4, -99, 95, 103), (8, -102, 98, 106), (18.6, -102, 98, 106), (19, -100.4, 96.4, 104.4), (21.4, -100.4, 96.4, 104.4), (21.8, -102, 98, 106),
              (31, -98.6, 97, 104.6), (56.5, slope(56.5), 92.6, 96.4), (96, slope(96), 84, 84), (102, slope(102), 72, 78)]
    p.stack((0, 0, 0), [(z, b - a, 2 * y, 27 if z < 90 else 24, (a + b) / 2) for z, a, b, y in levels], pink, 5, steps=7)
    for x in (-72, 68):
        for y in (-74, 74):
            p.turn((x, y, 0), [(0, 0), (11, 0), (12.5, 1.5), (12, 6)], black, n=18)
    saddle = soft([(28, 122.2), (37, 120.8), (46, 120.4), (55, 120.8), (64, 122.2), (73, 97), (19, 97)], [5, 9, 9, 9, 5, 0, 0], 3, True)
    for side in (-1, 1):
        p.loft([[(46 + (x - 46) * k, side * 63 + y, 97 + (z - 97) * k) for x, z in saddle]
                for y, k in ((-11, .8), (-10, .92), (-7, .99), (0, 1), (7, .99), (10, .92), (11, .8))], pink)
        p.turn((46, side * 45, 97), [(8.4, 0), (8.4, 5.4), (7.2, 6.4), (5.8, 6.6), (5.6, 21.4), (4.2, 23.6), (0, 24.2)], chrome, n=16)

    p.box((-95, 0, 40), (24, 52, 5), 2, pink, turned(y=-64))                  # a holder for the card with the number
    p.box((-97.1, 0, 41), (15, 44, 1), .4, cream, turned(y=-64))

    look = turned(y=-22.5)
    plate = Vector((-38.3, 0, 75.55))
    p.slab(plate + look @ Vector((0, 0, 2.6)), oblong(105, 99, 9, 4), 6, 2.4, pink, look, holes=[oblong(94.4, 88.4, 4, 2)], steps=3)
    p.moving = 'keypad'
    p.slab(plate, oblong(94, 88, 4), 9, .8, mint, look)
    if not works:
        for i in range(12):
            at = plate + look @ Vector((32.4 - i // 3 * 21.6, (1 - i % 3) * 27, 4.5))
            p.turn(at, [(10.4, 0), (8.2, .7)], black, look, 18)
            p.turn(at, [(8.8, .4), (8.8, 3.2), (7.8, 4.3), (0, 3.8)], cream, look, 18)

    p.moving = 'handset'
    looks = {side: facing((0, side * .26, -.966)) for side in (-1, 1)}        # the caps look down and a little out

    def handset(q):
        line = curve([(46, y, 140.2 - 4.4 * (y / 74) ** 2 - (3 if abs(y) > 90 else 0)) for y in (-102, -84, -56, -28, 0, 28, 56, 84, 102)], 3)
        q.tube(line, [14.6 + 2.2 * abs(k - 12) / 12 for k in range(25)], pink, 36)
        for side in looks:
            q.turn((46, side * 99.5, 124), [(0, -22.6), (12, -21.4), (20.6, -16.4), (25.6, -7), (27, 4), (27, 18), (0, 18)], pink, looks[side], 48)
    p.melt(handset, pink, 2.8, 8, 3800)
    for side, look in looks.items():                                          # an ear cap and a mouth cap, with holes for the sound
        at = Vector((46, side * 99.5, 124))
        p.turn(at, [(26, 12.6), (27.6, 12.8), (28.2, 14), (28, 20), (27.2, 21.8), (25.4, 22.9), (21, 23.2), (10, 21.4), (0, 21.2)], black, look, 32)
        for k in range(7):
            x, y = (11 * cos(tau * k / 6), 11 * sin(tau * k / 6)) if k < 6 else (0, 0)
            p.turn(at + look @ Vector((x, y, 21.9 if k < 6 else 21.4)), [(2, 0), (.1, 0)], ('#0C0A0E', 'plastic'), look, 8)
    if not works:
        way = curve([(24, 103, 118), (8, 108, 103), (-5, 116, 72), (-10, 118.4, 38), (-6, 116, 17), (6, 104, 12)], 12)
        coil, turns = [], 0
        for a, b in zip(way, way[1:]):
            look = facing(b - a, (0, 1, 0))
            for k in range(3):
                turns += (b - a).length / 3 / 7
                coil.append(a.lerp(b, k / 3) + look @ Vector((4.4 * cos(tau * turns), 4.4 * sin(tau * turns), 0)))
        p.tube(coil, 1.8, pink, 5)


@draw('barts-room/tank')
def tank(p: Prop):
    """A plastic tank for the sand pit, moulded in a few colours: rubber tracks around four wheels, a sprocket and an idler,
    a turret with a hatch, and a gun with a real bore. It stands askew in the room, its gun points to -x."""
    sand, dark, grey, pink, blue = '#E8CB88', '#43464C', '#65696F', '#DCAF92', '#4B5C7C'
    spin = turned(z=20.5)
    p.stand(spin @ Vector((0, -7.7, 0)), spin)
    flat = turned(x=90)                                                       # a side view, cut out and as thick as the thing is wide

    # The hull
    p.slab((0, 0, 0), [(-46, 14), (103, 14), (121, 29), (121, 44), (-62, 44), (-79, 33), (-66, 26)], 62, 2.5, sand, flat)
    p.stack((0, 0, 0), [(41, 196, 121, 5, 28), (58.7, 170.5, 112.5, 5, 40.2), (62.6, 162, 107, 4, 42)], sand, 2.6)
    p.slab((29, 0, 42), oblong(198, 129, 7), 4, 1.6, sand)
    p.box((87, -23, 64.6), (23, 32, 5), 1.6, pink)                            # the driver's way out, and the grille over the engine
    for y in (-32, -14):
        p.tube([(74.6, y - 3.4, 65.6), (74.6, y + 3.4, 65.6)], 1.8, pink, 8)
    p.tube(soft([(92, -28, 66), (92, -28, 70), (92, -18, 70), (92, -18, 66)], 2, 2), 1.1, grey, 6)
    p.slab((87, 22, 63), oblong(29, 34, 4), 2, .6, dark)
    for k in range(5):
        p.box((76.6 + 5.2 * k, 22, 64.4), (2.8, 31, 2.8), .9, sand, turned(y=-25))
    p.box((-52.6, 16.7, 54), (12, 12.4, 8), 1.6, sand)                        # the small gun beside the driver
    p.box((-58.6, 16.7, 53.4), (2, 10, 6.6), .6, blue)
    p.turn((-58, 16.7, 53.2), [(2.4, 0), (2.4, 7.4), (1.9, 8), (1.2, 8), (1.1, 5), (.1, 5)], [sand] * 3 + [dark] * 2, turned(y=-90), 12)

    # A track is laid around the wheels: 32 links, each with a cleat.
    way = soft([(-44, 1.8), (103, 1.8), (136.6, 27), (125, 40), (-62, 40), (-76, 27)], [16, 16, 15, 12, 12, 15], 6, closed=True)
    way = [Vector(q) for q in way + way[:1]]
    links = []
    whole = sum((b - a).length for a, b in zip(way, way[1:]))
    for i in range(32):
        for k, high in ((0, 0), (.24, 0), (.36, 1.8), (.88, 1.8)):
            left = (i + k) * whole / 32
            for a, b in zip(way, way[1:]):
                if left <= (b - a).length:
                    break
                left -= (b - a).length
            out = Vector((b.y - a.y, a.x - b.x)).normalized()
            at = a + (b - a).normalized() * left
            links.append([(at + out * h, y) for y, h in ((-13, high), (13, high), (14.3, high - 1.4), (14.3, -3.4), (-14.3, -3.4), (-14.3, high - 1.4))])
    guard = curve([(-58, 43.8), (-66, 43), (-74, 38.8), (-80.5, 33), (-86, 26.6)], 2)
    guard = soft(guard + [q + Vector((2.2, -2.4)) for q in guard[::-1]], 1.2, 2, closed=True)
    for side in (-1, 1):
        p.slab((0, side * 47.6, 0), guard, 33, 1, sand, flat)
        p.loft([[(q.x, side * 46.2 + y, q.y) for q, y in ring] for ring in links], dark, closed=True)
        for x, z, r in ((-24.9, 19.7, 15.6), (11.2, 19.7, 15.6), (47.4, 19.7, 15.6), (83.5, 19.7, 15.6), (-61.6, 26.6, 10.6), (119.6, 26.4, 11.4)):
            p.turn((x, side * 54, z), [(0, -14), (r, -14), (r, 0), (r - .8, 1), (r * .8, 1), (r * .76, -2), (r * .42, -1), (r * .36, 2.4), (r * .26, 3.4), (0, 3.6)],
                   [dark] * 4 + [grey] * 5, turned(x=-90 * side), 24 if r > 12 else 16)
        for x in range(-36, 115, 25):
            p.turn((x, side * 58.9, 47.4), [(1.9, -.6), (1.7, .7), (1, 1.3), (0, 1.5)], sand, turned(x=-76.5 * side), 8)
        p.turn((0, side * 59.4, 55), [(0, 0), (2.4, 0), (3.4, .9), (3.4, 60.8), (2.4, 61.7), (0, 61.7)], pink, X, 16)
        for x in (12.2, 51.4):                                                # straps hold a rolled tarpaulin
            p.turn((x - 2.7, side * 59.4, 55), [(3, 0), (4.4, .5), (4.4, 4.9), (3, 5.4)], sand, X, 16)

    # The turret
    p.stack((0, 0, 0), [(61, 78, 92, 17, 28), (66, 76, 90, 17, 28.4), (87.6, 55, 60, 13, 29.4), (90.6, 52, 57, 12, 29.4)], sand, 3, steps=5)
    p.box((6, 0, 91.6), (7.4, 54, 5.6), 1.8, sand)
    p.turn((-9.5, 0, 76.5), [(0, -26.8), (4.6, -26.8), (5.4, -26.2), (5.6, -25.2), (9.4, -25.2), (11.2, -24.4), (11.8, -22.6),
                                (11.8, 22.6), (11.2, 24.4), (9.4, 25.2), (5.6, 25.2), (5.4, 26.2), (4.6, 26.8), (0, 26.8)], pink, Y, 28)
    p.turn((-19, 0, 78.6), [(7, -2), (7, 6), (6, 7.6), (4.1, 8), (4.1, 46), (3.3, 48), (2.9, 121), (4.2, 121.6), (4.2, 124.6), (3.2, 125.4),
                            (3.2, 126.6), (5.4, 127.2), (5.8, 128.6), (5.8, 131), (4.2, 132), (4.2, 134.4), (5.8, 135.4), (5.8, 141.4),
                            (5.2, 142.4), (3.4, 142.4), (3.2, 134), (0, 134)],
           [pink] * 3 + [sand] * 16 + [dark] * 2, facing((-1, 0, .075), (0, 1, 0)), 16)
    p.turn((34.5, -8, 90), [(16.6, -1), (17.4, .6), (17.4, 6.4), (16.2, 8.6), (14, 9), (0, 9)], pink, n=32)
    p.turn((34.5, -8, 98), [(14.6, 0), (14.6, 1.6), (13.4, 3), (8, 4.6), (0, 5.2)], sand, n=32)
    for k in range(6):                                                        # windows, so that the commander can look around
        a = tau * (k + .5) / 6
        p.box((34.5 + 17 * cos(a), -8 + 17 * sin(a), 93.6), (2.4, 7, 3), .6, blue, turned(z=math.degrees(a)))
