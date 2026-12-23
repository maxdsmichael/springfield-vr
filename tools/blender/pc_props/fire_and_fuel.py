"""Fuel, fire, cans and a revolver: things that one takes in the hand."""
from math import copysign, cos, pi, sin, sqrt, tau

import bmesh
from mathutils import Vector

from . import draw
from .kit import Prop, X, arc, curve, oblong, soft, turned


def bands(p, rings, paints, ends=True):
    """A skin over rings of points that go up, with a paint for each band between two of them. ends: it is closed there."""
    bm = bmesh.new()
    rows = [[bm.verts.new(Vector(q)) for q in ring] for ring in rings]
    for i in range(1, len(rows)):
        for j in range(len(rows[0])):
            bm.faces.new((rows[i - 1][j - 1], rows[i - 1][j], rows[i][j], rows[i][j - 1])).material_index = i - 1
    if ends:
        bm.faces.new(rows[0][::-1])
        bm.faces.new(rows[-1]).material_index = len(rows) - 2
    p.add(bm, faces=lambda f: paints[f.material_index])


def egg(a, b, power, z, n):
    """A level ring between an oval (power 2) and a box."""
    return [(copysign(abs(cos(t)) ** (2 / power), cos(t)) * a, copysign(abs(sin(t)) ** (2 / power), sin(t)) * b, z) for t in (tau * i / n for i in range(n))]


def level(rows, z):
    """The numbers that belong to the height z: between the two rows next to it. The height is the first number of a row."""
    a, b = next((a, b) for a, b in zip(rows, rows[1:]) if z <= b[0])
    return [s + (t - s) * (z - a[0]) / (b[0] - a[0]) for s, t in zip(a, b)]


def wall(rows, side=-1):
    """The skin of a body of egg() rows, for lay(). side: -1 is its front, 1 its back."""
    def skin(x, y, z):
        _, a, b, k = level(rows, y)
        deep = (1 - abs(x / a) ** k) ** (1 / k)
        out = Vector((copysign(abs(x / a) ** (k - 1) / a, x), deep ** (k - 1) / b)).normalized()
        return -side * (x + out.x * z), side * (b * deep + out.y * z), y
    return skin


def lay(p, first, skin):
    """Lays all that was drawn since `first` on a curved skin: its x runs along the skin, y up, and z out of it."""
    p.points[first:] = [Vector(skin(*q)) for q in p.points[first:]]


def ribbed(p, at, rows, many, paint, turn=None):
    """A cap to screw, with broad ribs. rows: (radius, height, depth of the grooves), from the bottom up."""
    at, n = Vector(at), many * 4
    ring = lambda r, z, deep: [Vector(((r - deep * (0, .14, 1, .14)[k % 4]) * cos(tau * k / n), (r - deep * (0, .14, 1, .14)[k % 4]) * sin(tau * k / n), z)) for k in range(n)]
    p.loft([[at + (turn @ q if turn else q) for q in ring(*row)] for row in rows], paint)


def inset(outline, d):
    """The same closed line, d further inside. The outline runs anticlockwise."""
    p = [Vector(q) for q in outline]
    way = [(p[(i + 1) % len(p)] - p[i - 1]).normalized() for i in range(len(p))]
    return [(q.x - w.y * d, q.y + w.x * d) for q, w in zip(p, way)]


def pillow(p, outline, rise, paint, at=(0, 0, 0), turn=turned()):
    """A plate with a swollen edge. rise: (how far inside the outline, height), from its edge up."""
    p.loft([[Vector(at) + turn @ Vector((*q, z)) for q in inset(outline, d)] for d, z in rise], paint)


def screw(p, at, r, paint, slot, turn):
    """A round screw head, with a slot that is really cut."""
    at = Vector(at)
    p.cut(lambda q: q.turn(at, [(0, -.3 * r), (r, -.3 * r), (r, .14 * r), (.84 * r, .36 * r), (.48 * r, .5 * r), (0, .54 * r)], paint, turn, 16),
          lambda q: q.box(at + turn @ Vector((0, 0, .5 * r)), (3 * r, .3 * r, .54 * r), 0, slot, turn))


def pill(w, h, steps=5):
    """A bar with round ends, `w` long. (An oblong with that radius keeps a very short edge at its ends, and that spoils a rounded rim.)"""
    r = h / 2
    return arc((w / 2 - r, 0), r, -90, 90, steps * 2) + arc((r - w / 2, 0), r, 90, 270, steps * 2)


def oblong_at(centre, w, h, r):
    """oblong() around another point."""
    return [(x + centre[0], y + centre[1]) for x, y in oblong(w, h, r)]


FRONT = turned(x=90)                       # drawn flat, and seen from -y: x to the right, y up, z towards the eye
BACK = turned(x=90, z=180)                 # ... from +y
UPRIGHT = turned(y=90)                     # ... from +x, with x downwards
WEST = turned(y=-90)                       # the lathe's axis points to -x


@draw('lighter_fluid')
def lighter_fluid(p: Prop):
    """A squeeze bottle: a blown body with a waist, a film label sunk between two bumpers, a flame on both sides, and a ribbed cap with
    a spout. lighter_fluid.gd shows the level as a straight bar at x 40.8. It runs in the channel of the sight strip."""
    yellow, red, orange, gold, white, tip, hole, cream = '#F7CA18', '#D93829', '#F77F1E', '#FFE438', '#F5F2E8', '#E23B2B', '#1E1A1C', '#FFF4C8'
    n = 60
    foot = [(1.7, 27, 12, 2.6), (1.5, 29.4, 13.8, 2.6), (0, 32.4, 16.2, 2.7), (0, 34.6, 18, 2.7), (.6, 36.8, 19.8, 2.8), (2.4, 38.9, 21.5, 2.9), (5.6, 40.3, 22.6, 3), (9.6, 40.8, 23, 3),
            (20.6, 40.8, 23, 3), (22.4, 40.6, 22.8, 3), (23.4, 40, 22.3, 3)]
    label = [tuple(q) for q in curve([(23.6, 40.1, 22.4, 3), (44, 39.7, 22.2, 3), (64, 38.4, 21.6, 3), (84, 37.5, 21.1, 3), (102, 38.2, 21.5, 3), (114, 39.4, 22.1, 3), (124.4, 40.1, 22.4, 3)], 2)]
    label = sorted(label + [tuple(level(label, z)) for z in (27, 28.4, 119.6, 121)])
    shoulder = [(124.6, 40, 22.3, 3), (125.6, 40.6, 22.8, 3), (127.4, 40.7, 22.9, 3), *(tuple(q) for q in curve([(131, 40.3, 22.7, 3), (138, 38.4, 22, 2.8), (146, 34.6, 20.9, 2.6), (154, 28.8, 19.2, 2.35),
                (161, 22.4, 17.3, 2.15), (166.4, 17.6, 15.9, 2.05), (169.6, 15.4, 15.1, 2)], 2)), (170.2, 15.2, 15.2, 2), (170.8, 16.4, 16.4, 2), (172.2, 16.4, 16.4, 2), (172.8, 15, 15, 2), (175, 15, 15, 2)]
    rows = foot + label + shoulder
    paints = []
    for a, b in zip(rows, rows[1:]):
        z = (a[0] + b[0]) / 2
        paints.append(yellow if z < 23.6 or z > 124.4 or 27 < z < 28.4 or 119.6 < z < 121 else red)
    bands(p, [egg(a, b, k, z, n) for z, a, b, k in rows], paints)

    # The flame, printed thick on the label.
    big = curve([(3, 108.5), (5.4, 98), (10.4, 87), (15.2, 75), (17, 62), (15, 49.6), (8.6, 41.2), (0, 38.6), (-8.6, 41), (-15.2, 48.6), (-17.4, 60), (-17, 72), (-18.4, 86.6)], 4)
    big += curve([(-18.4, 86.6), (-13, 81), (-9.6, 76.4), (-8.2, 84), (-5, 94), (-.6, 102), (3, 108.5)], 4)[1:-1]
    small = curve([(.6, 89), (2.4, 79), (6.6, 68), (8.6, 57), (6.4, 47.4), (0, 43.4), (-6.4, 47.2), (-8.6, 56.4), (-6.8, 67), (-2.4, 77), (.6, 89)], 4)[:-1]
    for side in (-1, 1):
        for outline, high, paint in ((big, 1.2, orange), (small, 2.2, gold)):
            first = len(p.points)
            p.slab((0, 0, high / 2 - .5), [tuple(q) for q in outline], high + 1, .5, paint)
            lay(p, first, wall(label, side))

    # The sight strip: a straight rail over the waist, with a channel and a scale.
    p.slab((38.6, 0, 74.2), pill(107.6, 18, 6), 7, 1.3, cream, UPRIGHT, holes=[pill(101.6, 8.8, 4)])
    p.slab((39.4, 0, 74.2), pill(103, 10, 3), 2, 0, cream, UPRIGHT)
    for k in range(5):
        p.box((42, -6.6, 25.8 + 96.75 * (k + .5) / 5), (.7, 2.8, 1.8), .3, red)
    if not p.prop.get('behaviour'):                           # in the shop no script shows the level: it is full
        p.slab((40.6, 0, 74.2), pill(96.8, 6.8, 3), 2.2, .5, orange, UPRIGHT)

    ribbed(p, (0, 0, 0), [(15, 173.4, 0), (16.6, 173.4, 0), (17, 174, 0), (17, 175.4, 0), (16.9, 176.4, 1.3), (16.6, 187, 1.3), (16.4, 188.6, .3), (15.8, 189.6, 0), (14.6, 190.4, 0)], 18, white)
    p.turn((0, 0, 0), [(14.8, 190.3), (12.4, 191.2), (9.8, 192.4), (8.3, 194.4), (7.5, 197.2), (5.4, 206.4), (5.2, 208)], white, n=32)
    p.turn((0, 0, 0), [(4.6, 206.6), (5.3, 206.6), (5.6, 207.2), (5.6, 208.8), (5.3, 209.8), (4.3, 213.4), (3.8, 214.6), (3, 215), (2.1, 214.9), (1.7, 214.4), (1.6, 213.6), (1.6, 209), (0, 209)],
           [tip] * 8 + [hole] * 4, n=24)


@draw('soda_can')
def soda_can(p: Prop):
    """A drawn can: a domed foot, a neck spun in to the lid, the lid folded over its edge, and a tab on a rivet over the
    mouth. soda_can.gd lays a dark opening over that mouth when somebody pulls the tab, so both keep their place."""
    red, cream, metal, dark = '#C93428', '#F5F2E8', '#CED6DC', '#4E545C'
    n = 48
    outside = [(0, 10.4, metal), (16, 7.4, metal), (20.8, 3.6, metal), (22.4, .9, metal), (23.8, 0, metal), (25.3, .5, metal), (26.8, 2.1, metal),
               (29.8, 6.6, metal), (32, 10.4, metal), (32.8, 12.6, metal), (33, 14.6, cream), (33, 21.6, red), (33, 24, cream), (33, 25, red), (33, 95, cream), (33, 96, red),
               (33, 98.4, cream), (33, 104.8, metal), (32.7, 106.8, metal), (31.6, 109.8, metal), (29.8, 113.2, metal), (28.3, 115.8, metal), (27.8, 117.4, metal),
               (28.6, 118.6, metal), (29.2, 119.8, metal), (29.1, 121, metal), (28.5, 121.8, metal), (27.6, 122, metal), (26.8, 121.7, metal), (26.3, 120.8, metal),
               (25.6, 116.4, metal), (24.9, 114.9, metal), (23.9, 114.5, metal), (23, 115.2, metal), (22.3, 117, metal), (21.4, 117.4, metal)]
    p.turn((0, 0, 0), [(r, z) for r, z, _ in outside], [paint for *_, paint in outside[:-1]], n=n)

    # The print on both sides: bubbles that rise. Two are rings with a gleam.
    for side in (0, pi):
        bm = bmesh.new()
        on = lambda x, z: bm.verts.new((33.12 * sin(side + x / 33), -33.12 * cos(side + x / 33), z))

        def dot(x, z, r, many=5):
            rows = [[on(x - r * cos(pi * k / many), z + up * r * sin(pi * k / many)) for up in (-1, 1)] for k in range(many + 1)]
            for (a, b), (c, d) in zip(rows, rows[1:]):
                bm.faces.new((a, c, d, b))
        for x, z, r, many in ((-5, 45, 9, 28), (6.4, 61, 5.6, 20)):
            ring = [[on(x + k * cos(t), z + k * sin(t)) for t in (tau * i / many for i in range(many))] for k in (r - 1.7, r)]
            for i in range(many):
                bm.faces.new((ring[0][i - 1], ring[1][i - 1], ring[1][i], ring[0][i]))
            dot(x - .36 * r, z + .36 * r, .2 * r)
        for x, z, r in ((-3.6, 66, 2.4), (3.4, 73.6, 1.8), (9.4, 47, 1.9), (-1.6, 79.4, 1.2)):
            dot(x, z, r)
        p.add(bm, paint=cream)

    # The panel of the lid, with the scored line of the mouth and a hollow for the finger under the tab.
    mouth = [(10 + 9.6 * cos(t), 8.8 * sin(t)) for t in (tau * k / 32 for k in range(32))]

    def marks(q):
        q.tube([(x, y, 117.5) for x, y in mouth], .55, dark, 6, closed=True)
        q.ball((-14, 0, 119.3), (7, 7.6, 3.4), metal, 24)
    p.cut(lambda q: q.turn((0, 0, 0), [(0, 114.6), (21.4, 114.6), (21.4, 117.4), (0, 117.4)], metal, n=n), marks)
    bead = curve([(20.4, 0), (18, 9.4), (10, 13), (-4, 11), (-18.4, 9.6), (-20.4, 0), (-18.4, -9.6), (-4, -11), (10, -13), (18, -9.4)], 3, closed=True)
    p.tube([(x, y, 117.2) for x, y in bead], .75, metal, 6, closed=True)

    # The tab: a plate with a curled edge, its ring over the hollow and its nose on the mouth.
    edge = curve([(7, 0), (6, 4.2), (2, 7), (-6, 7.7), (-13.4, 6.6), (-16.6, 0), (-13.4, -6.6), (-6, -7.7), (2, -7), (6, -4.2)], 3, closed=True)
    eye = curve([(-4.4, 0), (-5.8, 4.2), (-10, 5.2), (-13.4, 3.6), (-14.4, 0), (-13.4, -3.6), (-10, -5.2), (-5.8, -4.2)], 3, closed=True)
    p.slab((0, 0, 119.2), [tuple(q) for q in edge], 1, 0, metal, holes=[[tuple(q) for q in eye]])
    p.tube([(x, y, 119.3) for x, y in edge], 1, metal, 8, closed=True)
    p.tube([(x, y, 119.3) for x, y in eye], .7, metal, 6, closed=True)
    p.turn((0, 0, 0), [(3.4, 117), (3, 119.9), (2.6, 120.6), (1.6, 121), (0, 121.1)], metal, n=20)


@draw('grill_lighter')
def grill_lighter(p: Prop):
    """Two moulded halves that meet in a fine line, a window on the fuel, a catch on top, a trigger in its guard, and a steel wand with
    a vented nozzle. grill_lighter.gd lights a flame at x 240 on the wand's axis."""
    red, dark, steel, gun, amber = '#E23D2E', '#26242A', '#D2DADF', '#4A5058', '#F2A428'
    rows = [tuple(q) for q in curve([(5, 1.6, 12.6, 16.6, 2), (5.8, 5.2, 8.8, 20, 2), (9, 8.8, 4.4, 24, 2.1), (14, 10.9, 1.7, 26.9, 2.3), (21, 12.3, .3, 29, 2.4), (30, 12.9, 0, 30.2, 2.4), (41, 12.9, .9, 31, 2.4),
            (52, 12.4, 3.4, 32, 2.4), (62, 11.7, 7.2, 33.2, 2.4), (72, 11.1, 10.6, 34.3, 2.4), (84, 10.8, 12.3, 34.8, 2.4), (96, 10.8, 12, 34.5, 2.4), (107, 10.6, 11.2, 33.5, 2.3), (115, 10.3, 11, 32, 2.1), (120, 10, 11, 31, 2)], 2)]

    def slice_(x, w, low, high, k, n=36):
        half, ring = (high - low) / 2, []
        for i in range(n):
            t = tau * (i + .5) / n
            ring.append((x, copysign(abs(cos(t)) ** (2 / k), cos(t)) * w, (low + high) / 2 + copysign(abs(sin(t)) ** (2 / k), sin(t)) * half))
            if i in (n // 4 - 1, 3 * n // 4 - 1):             # the line where the halves meet: a groove over the back and along the belly
                up = 1 if i < n // 2 else -1
                ring += [(x, .5 * up, (low + high) / 2 + up * half), (x, 0, (low + high) / 2 + up * max(half - .7, .2)), (x, -.5 * up, (low + high) / 2 + up * half)]
        return ring

    def side(x, z):                                           # how far out the handle is at that place
        _, w, low, high, k = level(rows, x)
        return w * (1 - abs((z - (low + high) / 2) / ((high - low) / 2)) ** k) ** (1 / k)
    p.tube([(.2 + 5.2 * cos(t), 6.8 * sin(t), 14.6) for t in (tau * k / 28 for k in range(28))], 2.1, red, 12, closed=True, ref=(0, 0, 1))

    for s, turn in ((-1, FRONT), (1, BACK)):                   # the window on the fuel
        at, tilt = Vector((45, s * (side(45, 16.4) - .6), 16.4)), turned(y=-4) @ turn
        p.slab(at, pill(21.6, 11), 4, 1, dark, tilt, holes=[pill(15.8, 5.2, 4)])
        pillow(p, pill(16.6, 6, 4), [(0, -1), (0, .5), (.6, 1.1), (1.6, 1.4), (2.4, 1.45)], amber, at=at, turn=tilt)
    screws = []
    for x, z in ((20, 15), (66, 21.5), (109, 21.5)):           # three screws hold the halves, sunk in the wall, all from one side
        lean = Vector((side(x - 1, z) - side(x + 1, z), 2, side(x, z - 1) - side(x, z + 1))).normalized()
        turn = lean.to_track_quat('Z', 'X').to_matrix()
        at = Vector((x, side(x, z), z))
        screws.append((at - lean * 1.6, turn @ turned(z=25 + 3 * x)))
    p.cut(lambda q: bands(q, [slice_(*row) for row in rows], [red] * len(rows)), lambda q: [q.turn(at, [(0, 0), (3.3, 0), (3.3, 4), (0, 4)], red, turn, 20) for at, turn in screws], .4)
    for at, turn in screws:
        screw(p, at, 2.8, gun, dark, turn)

    p.slab((84, 0, 34.4), pill(23, 9.4), 2.8, .8, dark)                                                    # the catch
    p.slab((84, 0, 35.4), soft([(-7, -1), (-6.4, 1.6), (-2.4, 3.7), (3.4, 3.3), (6.6, 1), (7, -1)], [0, 1.4, 2, 2, 1.4, 0], 3, closed=True), 6.6, 1, dark, FRONT)
    for k in range(4):
        x = -3.6 + 2.4 * k
        p.tube([(84 + x, -2.7, 38.9 - .12 * k), (84 + x, 2.7, 38.9 - .12 * k)], .55, dark, 6)

    p.tube(curve([(113, 0, 14), (112.4, 0, 8.8), (108, 0, 4.6), (100, 0, 2.4), (90, 0, 1.8), (78, 0, 1.8), (69, 0, 2.7), (62, 0, 5.2), (56, 0, 9.4)], 4), 3.6, dark, 12, flat=.5, ref=(0, 1, 0))
    p.slab((0, 0, 0), soft([(91.4, 14), (88.8, 10.9), (87.5, 8), (88.7, 4.7), (86.2, 4.3), (82.8, 6.8), (81, 10), (80.4, 14)], [0, 3, 4, .8, 1.4, 4, 3, 0], 3, closed=True), 6.4, 1.6, dark, FRONT)

    p.turn((0, 0, 21), [(0, 118.4), (9.8, 118.4), (10.4, 119), (10.4, 121.6), (9.6, 122.2), (9.6, 123.2), (10.2, 123.8), (10.2, 126), (9.4, 126.6), (9.4, 127.6), (9.9, 128.2), (9.7, 130), (8.6, 131.5), (6.6, 132), (5, 132)], dark, X, 32)
    p.turn((0, 0, 21), [(5.2, 131), (5.2, 135.6), (4.7, 136.1), (4.7, 137), (5.2, 137.5), (5.2, 222)], steel, X, 24)

    def sleeve(q):
        q.turn((0, 0, 21), [(4.7, 221), (5.7, 221), (6.1, 221.5), (6.1, 223.4), (5.7, 223.9), (5.7, 235.8), (6.1, 236.3), (6.1, 239.2), (5.6, 240), (5, 240), (4.7, 239.6), (4.7, 221)], gun, X, 28)

    def vents(q):
        for k in range(5):
            a = tau * k / 5 + pi / 2
            q.slab((229.8, 5.6 * cos(a), 21 + 5.6 * sin(a)), pill(8, 3, 3), 3, 0, dark, turned(x=a * 180 / pi - 90))
    p.cut(sleeve, vents)
    p.turn((0, 0, 21), [(4.9, 222), (4.4, 223), (4.4, 233), (3.4, 234.4), (0, 234.4)], dark, X, 20)
    p.turn((0, 0, 21), [(1.9, 234), (1.9, 237.4), (1.4, 238), (.8, 238), (.7, 236), (0, 236)], steel, X, 12)


@draw('scorchbug')
def scorchbug(p: Prop):
    """A flame thrower that looks like an ant: a gas bottle on two rubber grips, a finned neck, and a big nozzle with a bell mouth. The
    printed name on its sides stays as it is, in a frame. scorchbug.gd breathes the fire from the middle of the mouth, at x 230."""
    ink, plum, shade, lilac, light, red = '#231D33', '#48405B', '#766988', '#A59AB3', '#D5D0DD', '#D6112C'
    axis, n = Vector((0, 0, 137)), 36

    # The bottle: a pressed dome, a rolled band where it is welded on, an end cap with six bolts, and the cap to fill it.
    p.turn(axis, [*((38 * cos(pi / 14 * k), -195 - 33 * sin(pi / 14 * k)) for k in range(7, -1, -1)), (38, -192), (38, 50)], lilac, X, n)
    p.turn(axis, [(37, -197), (38.6, -196.6), (39.2, -195.2), (39.2, -187.8), (38.6, -186.4), (37, -186)], light, X, n)
    p.turn(axis, [(37, 49), (38.6, 49.3), (39.2, 50.6), (39.2, 60), (38.4, 64), (35.8, 67.6), (31, 70), (12, 70)], light, X, n)
    for k in range(6):
        a = tau * (k + .5) / 6
        p.turn(axis + Vector((70, 28 * cos(a), 28 * sin(a))), [(3.6, -1), (3.6, 1.6), (3, 2.4), (0, 2.7)], shade, X, 8)
    ribbed(p, axis + Vector((-222, 0, 0)), [(18.4, -3, 0), (18.4, .4, 0), (16.6, 1, 0), (16.4, 1.8, 1.4), (16, 5.6, 1.4), (15.2, 7, .3), (13.4, 8, 0), (11, 8, 0), (10, 7, 0)], 12, shade, WEST)

    # The neck with its cooling fins, and the nozzle with real slots.
    fins = [(r, x + 12 * k) for k in range(4) for r, x in [(14, 86.2), (19.4, 86.8), (20.6, 89.4), (19.4, 92), (14, 92.6)]]
    p.turn(axis, [(22, 69), (22, 74.4), (20.6, 76.6), (14, 78.6), *fins, (14, 134), (20.6, 136.4), (24, 139.6), (24, 146)], shade, X, 24)

    def drum(q):
        q.turn(axis, [(0, 143.6), (30, 143.6), (35, 144.8), (38, 147.8), (39, 152), (39, 158), (39, 206), (39, 216), (38.2, 217.4), (24, 217.4), (24, 172), (0, 172)], lilac, X, 40)       # 40 sides: each slot sits in the middle of one, so its rim stays clean

    def slots(q):
        for k in range(8):
            a = tau * (k + .5) / 8
            q.slab(axis + Vector((182, 38.5 * cos(a), 38.5 * sin(a))), pill(36, 9, 3), 12, 0, ink, turned(x=a * 180 / pi - 90))
    p.cut(drum, slots, .6)
    p.turn(axis, [(36, 217), (38.2, 217.6), (39, 219), (39, 224.6), (38, 228), (35.4, 230), (31.4, 229.2), (24, 221.6), (19.6, 217.6), (18, 213), (18, 176), (0, 176)],
           [light] * 9 + [ink] * 2, X, 40)
    p.turn(axis, [(7.4, 176), (7.4, 196), (6.6, 197.4), (4.6, 206), (3.6, 207), (2.4, 206.6), (2.2, 200), (0, 200)], [shade] * 6 + [ink], X, 12)

    def grip(line, left, right):
        """A rubber sleeve with room for three fingers, between a saddle under the bottle and a foot. line: its middle, from the foot up."""
        rows, rings = [(q.y, q.x) for q in curve(line, 4)], []
        for z in (8, 15, *(26.2 + 3.4 * k for k in range(-1, 18)), 92, 101):
            _, x = level(rows, z)
            lean = (level(rows, min(z + 2, 102))[1] - level(rows, max(z - 2, 8))[1]) / 4       # it leans back
            tilt = lean * min(1, max(0, (z - 10) / 16))                                         # ... and stands flat on the foot
            wide = 17 * sqrt(1 + lean ** 2) * sqrt(1 + tilt ** 2) / (1 + lean * tilt)
            across = Vector((1, 0, -tilt)).normalized()
            hold = 2 * cos(tau * (z - 24.5) / 20.4) if 20 < z < 86 else 1
            rings.append([Vector((x, y, z)) + across * (a + (hold * a / wide if a > 0 else 0)) for a, y, _ in egg(wide, 15.6, 2.5, 0, 20)])
        p.loft(rings, plum)
        p.stack((line[0][0], 0, 0), [(0, 52, 38, 10), (7, 52, 38, 10), (12, 43, 33, 12)], plum, 1.6, steps=3)
        saddle = []
        for turn in (-45, -44, -41, -34, -18, 0, 18, 34, 41, 44, 45):
            a, less = turn * pi / 180, {45: 9, 44: 5, 41: 1.6}.get(abs(turn), 0)
            edge = [(left + less, 37), (left + less, 40.2), (left + less + 1.4, 41.2), (right - less - 1.4, 41.2), (right - less, 40.2), (right - less, 37)]
            saddle.append([axis + Vector((x, r * sin(a), -r * cos(a))) for x, r in edge])
        p.loft(saddle, shade)
        for x in (left + 9, right - 9):
            for turn in (-33, 33):
                a = turn * pi / 180
                p.turn(axis + Vector((x, 41 * sin(a), -41 * cos(a))), [(3.4, -.6), (3.2, .6), (2, 1.6), (0, 2)], light, turned(x=180 + turn), 10)
    grip([(-152, 8), (-157, 22), (-160.9, 34), (-164, 49), (-166.4, 64), (-167.6, 80), (-168, 102)], -198, -108)
    grip([(49, 8), (39, 22), (30.7, 34), (24.4, 49), (19.6, 64), (17, 80), (16, 102)], -14, 46)

    # The trigger in its guard.
    p.tube([(x, 0, z) for x, z in curve([(-152, 72), (-140, 69.4), (-126, 71.6), (-117.6, 80), (-116, 92), (-116.6, 101)], 3)], 5.4, shade, 8, flat=.42, ref=(0, 1, 0))
    p.slab((0, 0, 0), soft([(-147, 101), (-146.4, 92), (-143, 84.6), (-136.4, 79.6), (-134.6, 81.6), (-137.6, 87), (-138, 94), (-136, 101)], [0, 6, 6, 1.4, 1.4, 6, 6, 0], 3, closed=True), 9, 2, red, FRONT)

    # The name: the old printed face, in a frame, with real screws over the printed ones.
    p.keep(where=lambda c: abs(abs(c.y) - 39) < .05 and 115 < c.z < 159 and -128 < c.x < 16)
    for side, turn in ((-1, FRONT), (1, BACK)):
        p.slab((-56, side * 33.8, 137), oblong(150, 50, 10, 3), 13, 1.8, plum, turn, holes=[oblong(140, 40, 7, 3)])
        for x in (-120, 8):
            screw(p, (x, side * 39, 137), 3.2, light, ink, turn)


@draw('revolver')
def revolver(p: Prop):
    """A swing-out revolver: a forged frame around a fluted drum with six chambers, a round barrel with a rib and a blade to aim, a rod under
    it, and a steel grip between two walnut plates. It lies on its side, so z is its thickness."""
    steel, dark, brass, walnut = '', ('#26272C', 'iron'), ('#C9973F', 'brass'), ('#633A24', 'mahogany')
    bore, axle = Vector((0, 31, 0)), Vector((0, 21.5, 0))

    # One frame: the window for the drum, the strap over it, and the core of the grip.
    outline = soft([(30, 8), (30, 41), (25, 45.4), (-38, 45.4), (-46, 42), (-53, 33), (-56, 20), (-57.4, 6), (-61, -8), (-71.6, -40), (-85.4, -74), (-82.4, -81.4), (-56, -86), (-50.6, -82), (-45, -62), (-34, -32), (-26, -8), (-20, -3.6), (22, -3.6)],
                   [4, 4, 4, 3, 8, 9, 10, 10, 16, 40, 5, 6, 5, 5, 30, 30, 9, 6, 6], 4, closed=True)
    p.slab((0, 0, 0), outline, 15, 3, steel, holes=[oblong_at((-12.4, 21.5), 51.4, 40.4, 5)], steps=3)
    p.turn(axle, [(0, -53.6), (7, -53.2), (12.4, -50.8), (16.2, -46.6), (17.8, -41.6), (17.8, -39.4), (17.2, -38.6), (0, -38.6)], steel, X, 40)

    def drum(q):
        q.turn(axle, [(0, -36.4), (16.4, -36.4), (18.2, -35.8), (19, -34), (19, -16), (19, 9.6), (18.4, 11.4), (16.8, 12.2), (0, 12.2)], steel, X, 48)

    def bores(q):
        for k in range(6):
            a, b = pi / 2 + tau * k / 6, pi / 2 + tau * (k + .5) / 6
            q.turn(axle + Vector((0, 9.6 * sin(a), 9.6 * cos(a))), [(0, 2), (4.3, 2), (4.3, 14), (0, 14)], dark, X, 16)
            q.turn(axle + Vector((0, 22.6 * sin(b), 22.6 * cos(b))), [(0, -17), (2.6, -16.4), (4.6, -14.4), (5.7, -11), (5.7, 14), (0, 14)], steel, X, 18)
            q.slab(axle + Vector((-29, 19 * sin(a), 19 * cos(a))), oblong(6.4, 3.6, 1.4, 2), 3, 0, steel, turned(x=-a * 180 / pi))
    p.cut(drum, bores, .5)
    for k in range(6):
        a = pi / 2 + tau * k / 6
        p.turn(axle + Vector((0, 9.6 * sin(a), 9.6 * cos(a))), [(3.9, 1), (3.9, 5), (3.2, 8), (1.8, 10), (0, 10.6)], brass, X, 12)
        p.turn(axle + Vector((0, 9.6 * sin(a), 9.6 * cos(a))), [(5, -36), (5, -38.2), (0, -38.2)], brass, X, 14)

    # The barrel, its rib with the blade, and the rod that pushes the cases out.
    p.turn(bore, [(0, 24), (10.4, 24), (10.4, 32.4), (9.6, 33.8), (8.8, 34.4), (8.8, 117), (9.6, 118), (9.6, 127), (9, 129), (7.6, 130), (6, 129.6), (5, 128.4), (4.6, 126), (4.6, 96), (0, 96)], [steel] * 12 + [dark] * 2, X, 36)
    p.slab((0, 0, 0), soft([(24, 36), (24, 43.6), (110, 43.6), (118, 46.2), (124.4, 46.4), (127, 42), (127, 36)], [0, 1.4, 6, 3, 1.6, 1, 0], 3, closed=True), 5, 1, steel)
    p.slab((0, 0, 0), soft([(26, 10), (64, 10), (72, 15), (75.6, 27), (26, 27)], [0, 8, 8, 0, 0], 4, closed=True), 11.6, 3.6, steel, steps=3)
    p.turn((0, 16.6, 0), [(0, 60), (3.4, 60), (3.4, 90), (4.8, 91), (4.8, 94), (4.2, 94.6), (4.2, 95.6), (4.8, 96.2), (4.8, 98.6), (4.2, 99.2), (4.2, 100.2), (4.8, 100.8), (4.8, 103), (3.6, 105), (0, 105)], steel, X, 20)

    # The hammer with a rough spur, the notch to aim over, the trigger and its guard.
    p.slab((0, 0, 0), soft([(-42, 34), (-41, 46), (-43, 50), (-49, 51.4), (-54, 54.6), (-59, 58), (-61.4, 55.4), (-56.4, 49.4), (-52.4, 42), (-48, 32)], [0, 2, 3, 5, 5, 1.6, 1.6, 6, 6, 0], 4, closed=True), 7.4, 1.6, steel)
    for k in range(4):
        x, y = -52.4 - 2.1 * k, 54.1 + 1.25 * k
        p.tube([(x, y, -2.8), (x, y, 2.8)], .7, steel, 6)
    p.slab((-34, 45, 0), [(-4.4, -2), (4.4, -2), (4.4, 3.2), (1.3, 3.2), (1.3, 1.2), (-1.3, 1.2), (-1.3, 3.2), (-4.4, 3.2)], 7, .7, steel, turned(y=90))
    p.tube([(*q, 0) for q in curve([(23.6, -1), (23, -13), (17.6, -25), (7, -32.4), (-6, -33), (-17, -27), (-23.4, -16), (-26, -4)], 5)], 3.9, steel, 12, flat=.44, ref=(0, 0, 1))
    p.slab((0, 0, 0), soft([(2, 0), (-1.6, -8), (-1, -15), (3.8, -23.2), (-4.8, -18), (-8.6, -9), (-8, 0)], [0, 9, 9, 2, 9, 9, 0], 5, closed=True), 6.4, 1.8, steel)

    # The walnut plates: along the grip, how far their front and back edges lie from its middle, and how high they stand.
    top, down = Vector((-39.6, 2.4)), Vector((-.322, -.947))
    front = Vector((-down.y, down.x))
    plate = [(-2.4, 3, 8.6), (-1.4, 6.4, 10), (.6, 9.4, 11.2), (4, 12, 12), (10, 13.4, 12.4), *((s, 13.6 + .8 * sin(pi * (s - 18) / 58), 12.6) for s in (18, 29, 40, 51, 62, 72)), (78, 13.9, 12.4), (81.4, 12.8, 11.8), (83.4, 10.6, 10.6), (84.4, 7.6, 9)]
    for side, turn in ((1, turned()), (-1, turned(x=180))):
        rings = []
        for s, half, high in plate:
            c = top + down * s
            for_ = [(cos(pi * k / 14), sin(pi * k / 14)) for k in range(15)]
            rings.append([Vector((*(c + front * half * copysign(abs(u) ** .8, u)), side * (6 + (high - 6) * w ** .55))) for u, w in for_] + [Vector((*(c - front * half), side * 5)), Vector((*(c + front * half), side * 5))])
        p.loft(rings, walnut)
        for s, r in ((13, 4.6), (55, 3.4)):
            at = top + down * s
            p.turn((*at, side * 12.4), [(r + 1, -1), (r + 1, .1), (r + .4, .5), (r, .3), (0, .3)], brass, turn, 20)
            if r < 4:
                screw(p, (*at, side * 12.6), 2.8, steel, dark, turn)
    for x, y in ((22, 3), (-27, -.6)):                            # the screws of the side plate
        screw(p, (x, y, 7.5), 2.4, steel, dark, turned(z=35))
    p.slab((-50, 9, -8.4), oblong(9, 12, 3.4), 4, 1.4, steel)      # the catch that lets the drum swing out


@draw('soap_jug')
def soap_jug(p: Prop):
    """A blown jug: a panel between two bumpers, a handle that flows into the body, a hollow behind it for the knuckles, a wide screw cap,
    and a thick badge with three bubbles that stand out of it."""
    coral, blue, sun, foam, shine = '#EC6042', '#3863A1', '#FFE263', '#FBFFEB', ('#BFE0F2', 'plastic')
    n = 72
    rows = [(3.4, 58, 32, 2.6), (3, 65, 39, 2.6), (.4, 69, 43, 2.7), (0, 72, 46, 2.7), (.6, 77, 50, 2.8), (3.6, 83, 55.4, 2.9), (9, 88.6, 60, 3), (16, 91.6, 62.6, 3), (22, 92, 63, 3), (31, 92, 63, 3), (33.6, 91.6, 62.6, 3),
            (36, 90.2, 61.3, 3), (38.6, 89.8, 61, 3), *((z, 89.8, 61, 3) for z in (60, 85, 110, 135, 160)), (170, 89.8, 61, 3), (172.6, 90.2, 61.3, 3), (175, 91.6, 62.6, 3), (177.6, 92, 63, 3), (182, 92, 63, 3),
            *(tuple(q) for q in curve([(188, 91, 62.4, 2.95), (200, 85.4, 58.8, 2.8), (213, 76, 53.4, 2.6), (226, 64.4, 47.2, 2.4), (238, 53, 41.4, 2.2), (248, 43.6, 37.2, 2.1), (256, 37.4, 35, 2), (260.6, 35.4, 34.8, 2)], 2)),
            (261.4, 37.2, 37.2, 2), (265, 37.2, 37.2, 2), (266, 35, 35, 2), (270, 35, 35, 2)]

    front = [(z, a, b * (1 + .06 * (k - 2)), k) for z, a, b, k in rows]      # the back is an oval, the front is flatter and carries the badge

    def ring(z, a, b, k):
        knuckles = max(0, 1 - ((z - 172) / 66) ** 2) ** 2 * 10
        return [(x - (knuckles * max(0, 1 - (y / 42) ** 2) ** 2 if x > 0 else 0), y, z) for x, y, z in egg(a, b, min(k, 2.4), z, n)[:n // 2 + 1] + egg(a, b * (1 + .06 * (k - 2)), k, z, n)[n // 2 + 1:]]
    bands(p, [ring(*row) for row in rows], [coral] * len(rows))

    line = curve([(24, 229, 27), (46, 240, 19), (67, 244.4, 14.8), (89, 244, 13.3), (108, 237.6, 13), (120, 223, 13), (124, 202, 13), (124, 172, 13), (123.4, 143, 13), (118.4, 121, 13), (107, 106, 13.6), (91, 98, 17), (68, 95, 26)], 4)
    p.tube([(x, 0, z) for x, z, _ in line], [r for *_, r in line], coral, 22, ref=(0, 1, 0), caps=False)

    ribbed(p, (0, 0, 0), [(35.4, 268.4, 0), (38.6, 268.4, 0), (39.6, 269.4, 0), (39.6, 274, 0), (39.2, 275.8, 2), (38.4, 313, 2), (38.2, 316.4, .4), (37.6, 319.4, 0), (35.8, 322.9, 0), (33, 324.6, 0), (30.6, 325, 0),
                          (29, 324.2, 0), (28, 322.4, 0), (25.4, 321.6, 0)], 22, blue)

    # The badge stands on the skin, and its face is nearly flat. Its rows: how far inside the outline, how far from the skin to the face, and how high above the face.
    skin, face = wall(front), lambda x: 71.6 - 2.6 * (x / 68) ** 2
    oval = [(68 * cos(tau * k / 64), 109 + 58 * sin(tau * k / 64)) for k in range(64)]
    badge = []
    for d, up, more in ((0, -.3, 0), (0, .1, 0), (.3, .72, 0), (.9, .9, 0), (2, 1, 0), (3.6, 1, .5), (5, 1, .2), (5.9, 1, -.7), (7.4, 1, -1), (20, 1, -1), (38, 1, -1), (52, 1, -1)):
        badge.append([Vector((x, -(1 - up) * -skin(x, z, 0)[1] - up * face(x) - more, z)) for x, z in inset(oval, d)])
    p.loft(badge, sun)
    first = len(p.points)
    for x, y, r in ((-18, 98, 25), (23, 126, 19), (-17, 145, 10)):
        high = lambda q: r * .32 * sqrt(max(0, 1 - (q / r) ** 2)) - 1
        p.turn((x, y, 0), [(r, -3), *((r * s, high(r * s)) for s in (1, .97, .88, .74, .54, .3, 0))], foam)
        arch = [(x + .66 * r * cos(t), y + .66 * r * sin(t), high(.66 * r) + .1) for t in (1.75 + 1.1 * k / 8 for k in range(9))]
        p.tube(arch, [r * .085 * w for w in (.25, .62, .86, .97, 1, .97, .86, .62, .25)], shine, 8, flat=.5, ref=(0, 1, 0))
    lay(p, first, lambda x, y, z: (x, -face(x) - z, y))
