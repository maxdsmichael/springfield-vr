"""Mugs, bowls, plates and spoons."""
from math import atan2, copysign, cos, hypot, pi, radians, sin, sqrt, tau

import bmesh
from mathutils import Vector

from . import draw
from .kit import Piece, Prop, arc, curve, oblong, soft, turned

BARE = ('#E6D8C2', 'clay')                  # a pot stands on this ring in the kiln, so it has no glaze there
EAST = turned(x=90, z=90)                   # drawn flat, it stands up and looks along +x: x becomes y, y becomes z
# The inside of the mug and of the bowl, from the rim down to the middle of the floor. These two lines have to stay: the water was measured there.
MUG = [(34.7, 84), (34.3, 50), (33.6, 22), (33.2, 16), (32.3, 13.2), (30.6, 11.1), (28, 9.9), (24, 9.2), (20, 9), (0, 9)]
BOWL = [(68.5, 62), (66.7, 54), (62.8, 43), (56.6, 32), (47.9, 22), (38.7, 15.4), (28.6, 11.5), (17, 10.1), (0, 10)]


def bands(*parts):
    """One line for the lathe out of (paint, points) parts: the line, and the paint of each step along it."""
    return [q for _, part in parts for q in part], [paint for paint, part in parts for _ in part][1:]


def lip(r, z, wide, high, start=-10, stop=190, steps=10):
    """A round lip: an oval around (r, z), from the outer wall over the top to the inner wall."""
    return [(r + wide * cos(a), z + high * sin(a)) for a in (radians(start + (stop - start) * k / steps) for k in range(steps + 1))]


def ease(a, b, x):
    """0 up to a, 1 from b on, and a soft slope between them."""
    k = max(0, min(1, (x - a) / (b - a)))
    return k * k * (3 - 2 * k)


def ear(p, wall, line, wide, thick, root, paint, n=16, between=30):
    """A handle that grows out of a round wall. line: its middle as (out, up) points, from the wall round to the wall. wide, thick: half of its
    oval section. root: how far it spreads into the wall. These three are pairs: at the first and at the last end. wall(z): the radius there."""
    way, far = [Vector(q) for q in line], [0]
    for a, b in zip(way, way[1:]):
        far.append(far[-1] + (b - a).length)

    def at(s):
        i = next((i for i in range(1, len(far)) if far[i] >= s), len(far) - 1)
        return way[i - 1].lerp(way[i], (s - far[i - 1]) / (far[i] - far[i - 1]))

    def foot(r):                                    # a quarter round between the wall and the handle: (way from the wall, how much wider)
        return [(-.14, r + 3), *((r * (1 - sin(radians(a))), r * (1 - cos(radians(a)))) for a in (90, 78, 62, 44, 24, 0))]
    stops = foot(root[0]) + [(root[0] + (far[-1] - sum(root)) * k / between, 0) for k in range(1, between)]
    stops += [(far[-1] - s, more) for s, more in foot(root[1])[::-1]]
    rings = []
    for s, more in stops:
        k = s / far[-1]
        c, t, near = at(s), (at(s + .4) - at(s - .4)).normalized(), min(s, far[-1] - s)
        w, h, free = wide[0] + (wide[1] - wide[0]) * k + more, thick[0] + (thick[1] - thick[0]) * k, ease(0, 1.6 * root[k > .5], near)
        ring = []
        for a in (tau * j / n for j in range(n)):
            y = w * cos(a)
            q = Vector((c.x - t.y * (h + more) * sin(a), y, c.y + t.x * (h + more) * sin(a)))
            if free < 1:                            # near the wall a ring follows the wall
                z = c.y + copysign(h / abs(t.x) + more, t.x) * sin(a)
                q = Vector((sqrt(wall(z) ** 2 - y * y) + near * abs(t.x), y, z)).lerp(q, free)
            ring.append(q)
        rings.append(ring)
    p.loft(rings, paint, caps=False)


def through(points, steps=10):
    """A soft line through (place, height) points, as a function: the height at a place. steps=1: straight from point to point."""
    line = curve(points, steps)

    def at(x):
        a, b = next(((a, b) for a, b in zip(line, line[1:]) if x <= b.x), line[-2:])
        return a.y + (b.y - a.y) * max(0, min(1, (x - a.x) / (b.x - a.x)))
    return at


def on_wall(wall, side, z):
    """A place for badge() on a round wall. wall(z): its radius. side: where round it, in degrees. z: how high."""
    lean = wall(z + .5) - wall(z - .5)
    up = 1 / sqrt(1 + lean * lean)

    def spot(u, v, out):
        high = z + v * up
        r, a = wall(high) + out * up, radians(side) + u / wall(z)
        return Vector((r * cos(a), r * sin(a), high - out * lean * up))
    return spot


def skin(p, rings, paint):
    """As p.loft(), for rings that end in a line or in one point: points at the same place become one."""
    bm = bmesh.new()
    rows = [[bm.verts.new(q) for q in ring] for ring in rings]
    for a, b in zip(rows, rows[1:]):
        for j in range(len(a)):
            bm.faces.new((a[j - 1], a[j], b[j], b[j - 1]))
    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=1e-3)
    p.add(bm, paint=paint)


def inset(outline, d):
    """A closed outline, anticlockwise, with every point moved in by d, square to the line."""
    out = []
    for i, (u, v) in enumerate(outline):
        a, b = outline[i - 1], outline[(i + 1) % len(outline)]
        far = hypot(b[0] - a[0], b[1] - a[1])
        out.append((u - d * (b[1] - a[1]) / far, v + d * (b[0] - a[0]) / far))
    return out


def badge(p, spot, outline, spine, high, paint):
    """A raised shape with a round edge that lies on another one. outline: (across, up) points round its middle, anticlockwise. spine: half the
    length of its middle line. high: how thick it is. spot(across, up, out): the place of such a point."""
    rings = [[spot(u, v, out) for u, v in inset(outline, d)] for d, out in ((0, -.6), (0, .4 * high), (.2 * high, .8 * high), (.7 * high, high))]
    for k in (.5, 0):                               # the top closes on the middle line, with points between, so that it can bend
        ring = []
        for u, v in inset(outline, .7 * high):
            mid = max(-spine, min(spine, u))
            ring.append(spot(mid + (u - mid) * k, v * k, high))
        rings.append(ring)
    skin(p, rings, paint)


def fine(outline, step):
    """A closed outline with more points on its long sides, so that it can follow a bent wall."""
    out = []
    for a, b in zip(outline, outline[1:] + outline[:1]):
        n = max(1, round(hypot(b[0] - a[0], b[1] - a[1]) / step))
        out += [(a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n) for k in range(n)]
    return out


def bone(k):
    """The outline of a dog's bone, k * 27.5 mm to each end."""
    end = arc((10, -7.1), 2.5, 90, 3, 4) + arc((20, -6.6), 7.5, -177, 62, 14)[1:]                  # a soft corner, and a round knob
    end += arc((20, 6.6), 7.5, -62, 177, 14)[1:] + arc((10, 7.1), 2.5, -3, -90, 4)[1:]
    return fine([(k * x, k * y) for x, y in end + [(-x, -y) for x, y in end]], 6)


def take_in(p):
    """The parts that the room glued to the prop join its drawing: say p.moving = 'part of its name' before their shapes."""
    first = p.pieces[0]
    p.pieces += [Piece(o, o.matrix_local.inverted() @ first.frame) for o in first.ob.children if o.type == 'MESH']


@draw('mug')
def mug(p: Prop):
    """A cast china mug: a wall that thins to a round lip, a soft heel over a bare foot ring, and an ear that grows out of the wall."""
    wall = lambda z: 39.4 + (z - 12.4) * .022 if z > 12.4 else 31.4 + sqrt(64 - (z - 12.4) ** 2)
    p.turn((0, 0, 0), *bands((0, [(0, 2.9), (24, 2.9), (27.8, 2.6), (29.4, 1.5)]),
                             (BARE, [(30.2, .4), (31.4, 0), (33.2, 0), (34.3, .4), (34.6, 1.4)]),
                             (0, [(34.7, 4.2), *arc((31.4, 12.4), 8, -65, 0, 5), (wall(20), 20), (wall(80), 80), (41, 86),
                                  *lip(37.95, 91.2, 2.95, 3.8, 0, 180, 8), *MUG])), n=64)
    ear(p, wall, curve([(wall(75), 75), (47, 76.4), (54, 75), (59.6, 70), (62.5, 61.5), (62.3, 51), (59.6, 41), (54.6, 32.4), (47.8, 25.8), (wall(21.6), 21.6)], 6),
        (7, 6), (5, 4.5), (5, 4), 0)


@draw('bowl')
def bowl(p: Prop):
    """A turned china bowl: a bare foot ring, a soft belly, and a round lip. The inside keeps the line that the water was measured by."""
    belly = curve([(39.2, 7), (45.8, 11.4), (54.4, 19.4), (62.6, 30.8), (68.6, 43), (71.6, 52.4), (72.4, 57.4)], 2)
    p.turn((0, 0, 0), *bands((0, [(0, 4.4), (26, 4.4), (31, 4), (32.8, 2.4)]),
                             (BARE, [(33.4, .7), (34.4, .1), (36.8, 0), (37.9, .4), (38.2, 1.4)]),
                             (0, [(38.3, 5.6), *belly, *lip(71.8, 64, 3.2, 4, -52, 184, 10), *curve(BOWL, 2)])), n=60)


@draw('dessert_plate')
def dessert_plate(p: Prop):
    """A china plate: a foot ring, a wide rim with a painted band and a thin line, and a soft step down into the well."""
    ivory, teal = '#FFF7DF', '#268F97'
    p.turn((0, 0, 0), *bands((ivory, [(0, 3.4), (52, 3.4), (56.6, 3), (58, 1.6)]),
                             (BARE, [(58.8, .5), (60, 0), (62.8, 0), (64, .5), (64.5, 1.6)]),
                             (ivory, [(65, 3.6), (68, 4.4), (78, 5.2), (86, 7.2), (95, 10.8), (104, 14.8), (109.6, 17.6), *arc((112.2, 21.6), 2.8, -58, 10, 4)]),
                             (teal, [*arc((112.2, 21.6), 2.8, 26, 100, 4), (108.6, 24.2), (104, 22.9), (99.6, 21.4)]),
                             (ivory, [(97.4, 20.6)]), (teal, [(95.9, 19.8)]),
                             (ivory, [(93.8, 18.2), (91, 15.6), (87.6, 12.7), (84, 10.7), (80, 9.6), (75, 9.1), (70, 9), (0, 9)])), n=120)


@draw('dessert_spoon')
def dessert_spoon(p: Prop):
    """A spoon struck from one sheet: an egg-shaped bowl with a round edge, a neck that rises and bends, and a handle with a ridge and a round end."""
    mid, wide, heel, tip = 50, 20, 25.5, 33                 # the bowl: its widest place, half its width there, and how far it goes both ways
    top = through([(-83, 3.4), (-72, 3.8), (-58, 5), (-40, 7.7), (-20, 10.8), (-4, 12.9), (10, 13.9), (20, 13.8), (30, 13.2), (42, 12.6), (54, 12.4), (68, 12.7), (83, 13.4)])
    thick = through([(-83, 3), (-60, 3.1), (-20, 3.3), (10, 3.6), (24, 3.5), (83, 3)])

    def egg(x, y, inset=0.0):
        """How far a place is on its way from the middle of the bowl to the edge: 1 is the edge."""
        return hypot(x / (wide - inset), (y - mid) / ((tip if y > mid else heel) - inset))

    def melt(a, b):
        """The lower of two heights, with a soft valley where they meet."""
        return (a + b - sqrt((a - b) ** 2 + 1.5)) / 2

    def above(x, y, k):
        """The height of the upper side. k: 0 on the middle line, 1 at the edge."""
        ridge = .7 * ease(0, -18, y) * ease(-80, -60, y) * (1 - ease(0, .28, k))
        deep = 1 - egg(x, y, 2.1) ** 2.8
        return top(y) - .75 * (1 - ease(14, 30, y)) * k * k + ridge - 5 * (deep + sqrt(deep * deep + .01))

    def below(x, y, k):
        """... and of the lower side. The neck runs out into the back of the bowl as a short tongue."""
        bowl = ease(14, 30, y)
        neck = top(y) - thick(y) + .6 * ((1 - bowl) * k * k + bowl * (x / 2.9) ** 2) + max(0, y - 40)
        if y < 12:
            return neck
        beside = ease(42, 30, y)                            # 1 beside the neck: there the edge keeps its thickness
        back = (top(y) - 1.75 + .55 * beside) * egg(x, y) ** 2.4 - 1.1 * max(0, 1 - (x / 4.4) ** 2) ** 2 * ease(45, 30, y)
        return melt(neck, melt(top(y) - 1.2 + 8 * (1 - beside), back))

    # Half of the outline, from the end of the handle to the tip of the bowl: across, along, and the place on the middle line that belongs to it.
    # First the round end, then the handle up to the neck.
    line = [(9.2 * cos(a), -70.6 + 11.6 * sin(a), -70.6 + 5 * sin(a)) for a in (radians(9 * k - 90) for k in range(10))]
    line += [(q.x, q.y, q.y) for q in curve([(9.2, -70.6), (8.7, -58), (7.5, -43), (6, -26), (4.8, -10), (4.1, 4), (3.9, 15.8)], 3)]
    # A soft corner from the neck, round the point (3.9, 23.4), to where the bowl begins.
    line += [((1 - t * t) * 3.9 + t * t * 10, (1 - t) ** 2 * 15.8 + 2 * t * (1 - t) * 23.4 + t * t * 27.92, 15.8 + 13.7 * t) for t in (k / 8 for k in range(1, 8))]
    # The egg, in smaller steps where it is bent more.
    line += [(wide * sin(a), mid - (tip if a > pi / 2 else heel) * cos(a), mid - (18 if a > pi / 2 else 23.7) * cos(a))
             for a in (radians(d) for d in [30 + 6 * k for k in range(10)] + [90 + 4 * k + .0761 * k * k for k in range(18)])]
    half = []
    for x, y, s in line:
        start, out = Vector((0, s)), Vector((x, y - s))
        far = out.length
        steps = [(far - 2.1) * k for k in (0, .1, .22, .36, .5, .63, .75, .85, .93, 1)]
        spot = lambda d: start + out * (d / far)
        side = [(d, above(*spot(d), d / far)) for d in (*steps, far)] + [(d, below(*spot(d), d / far)) for d in (far, *steps[::-1])]
        half.append([(*spot(d), z) for d, z in soft(side, [0] * 10 + [.85, .85] + [0] * 10)])
    skin(p, zip(*half, *[[(-x, y, z) for x, y, z in row] for row in half[-2:0:-1]]), '#B7CFDF')


# ---------- the places that stretch a mug or a bowl into something else ----------

@draw('back-yard/dog bowl')
def dog_bowl(p: Prop):
    """A dog's bowl of thick plastic: a broad foot, a fat rolled rim, and white bones on its belly and on its floor."""
    white = ('#F7F2E6', 'plastic')
    belly = curve([(59, 11), (68, 17.6), (78.6, 29), (88.4, 43.4), (95.8, 58.6), (99.6, 71), (100.4, 79)], 2)
    well = curve([(1.4 * r, 1.4 * z) for r, z in BOWL], 2)
    p.turn((0, 0, 0), [(0, 6), (44, 6), *soft([(47, 6), (49.5, 0), (61, 0), (62, 6.4), (59, 11)], [2, 1.6, 2.4, 2, 0], 3), *belly[1:],
                       *lip(100.5, 88.6, 4.5, 6.6, -54, 184, 10), *well], 0, n=96)
    round_ = through([(z, r) for r, z in belly])
    for side in (-90, 90):
        badge(p, on_wall(round_, side, 47), bone(1.15), 23, 1.8, white)
    floor = through([(r, z) for r, z in well[::-1] if r < 70])
    badge(p, lambda u, v, out: Vector((u, v, floor(hypot(u, v)) + out)), bone(1.2), 24, .5, white)


@draw('back-yard/sand bucket')
def sand_bucket(p: Prop):
    """A toddler's sand pail: a fat rolled rim, a moulded ear, a red star on both sides, and a red handle that hangs down between two pins."""
    red = ('#E0453A', 'plastic')
    wall = lambda z: 53.2 + z * .036
    p.stand((-19.5, 0, 0))
    p.turn((0, 0, 0), [(0, 4.6), (41, 4.6), *soft([(45, 4.6), (47, 0), (53, 0), (55, 3), (55, 8), (wall(11), 11)], [2, 1.6, 2, 2, 2, 0], 2),
                       (wall(16), 16), (wall(118), 118), (wall(124), 124), *lip(56.1, 134, 4.3, 6, -52, 180, 10), *[(1.474 * r, 1.474 * z) for r, z in MUG]], 0, n=72)
    ear(p, wall, curve([(wall(108), 108), (67, 110), (79, 106.6), (88.4, 95), (91.6, 78), (89.4, 61), (82, 47), (70.4, 37.4), (wall(32), 32)], 6),
        (10, 8.8), (7.6, 7), (7, 6), 0)
    star, out = [], lambda r, a: (r * cos(radians(a)), r * sin(radians(a)))
    for a in range(90, 450, 72):                            # a round tip, and a soft corner on the way to the next one
        star += arc(out(13.26, a), 2.4, a - 67, a + 67, 6) + arc(out(12.34, a + 36), 3, a + 247, a + 185, 3)
    for side in (-90, 90):
        badge(p, on_wall(wall, side, 62), star, 0, 2.2, red)
        p.turn((0, side / 90 * 56.6, 114), [(7.2, 0), (7.2, 2.2), (6.8, 3.1), (5.8, 3.6), (0, 3.7)], red, turned(x=-side), 24)     # an eye round a pin
        p.turn((0, side / 90 * 56.6, 114), [(3.6, 3), (3.6, 4.2), (2.9, 5), (1.6, 5.4), (0, 5.5)], 0, turned(x=-side), 18)
    # The handle hangs down round the side across from the ear, and rests on the wall.
    way = []
    for k in range(49):
        a = pi * k / 48
        z = 114 - 44 * sin(a) ** 1.25
        r = wall(z) + 2.4 - 1.1 * (1 - sin(a)) ** 4
        way.append((-r * sin(a), r * cos(a), z))
    p.tube(way, [2.7 + 1 * ease(.72, .86, sin(pi * k / 48)) for k in range(49)], red, 12, .8, ref=(0, 0, 1))
    p.stand()


@draw('school/trophy silver cup')
def loving_cup(p: Prop):
    """A silver cup with two ears, for a winner to lift with both hands: a knop on its stem, a bead round its belly, a black wooden foot and a small plate."""
    wood = ('#3B2B27', 'mahogany')
    drum = lambda z: 49.6 - (z - 13) * .1
    p.turn((0, 0, 0), soft([(0, 0), (57.4, 0), (57.4, 8.6), (drum(13), 13), (drum(29), 29), (43, 32.4), (0, 32.4)], [0, 1.4, 3, 3, 2.4, 2, 0], 2), wood, n=64)
    belly = curve([(10.6, 60.4), (24, 63), (36.6, 69.6), (45.2, 80), (49.2, 93), (48.8, 106), (46.8, 116), (46.8, 124), (49.4, 132)], 2)
    inside = curve([(47.4, 134), (44.6, 124), (44.6, 116), (46.6, 106), (46.8, 94), (43, 82), (34.4, 72.4), (22, 66.6), (0, 64.6)], 2)
    stem = curve([(28.2, 36), (20.4, 38.4), (12.6, 42.4), (8.6, 47.6)], 3)
    p.turn((0, 0, 0), [(0, 32), (28.6, 32), *arc((28.8, 33.9), 1.8, -75, 75, 5), *stem, *arc((5.8, 53.2), 6.8, -58, 58, 7), (8.6, 59.6),
                       *belly, *lip(51, 136.1, 3.6, 3.9, -40, 184, 9), *inside], 0, n=64)
    round_ = through([(z, r) for r, z in belly], 1)         # the wall as it is built, so that the ears lie close on it
    p.turn((0, 0, 0), [(round_(z) + out, z) for z, out in ((97.6, -.6), (98.2, .7), (99.4, 1.5), (100.8, 1.5), (102, .7), (102.6, -.6))], 0, n=64)
    way = curve([(round_(119), 119), (54, 123), (63, 126.4), (71.6, 122.6), (76, 111.4), (74.6, 97), (67.4, 85), (57, 77.6), (round_(73), 73)], 6)
    for side in (90, -90):
        p.stand(turn=turned(z=side))
        ear(p, round_, way, (5.8, 4.6), (4, 3.4), (5, 4), 0, 14, 22)
    p.stand()
    badge(p, on_wall(drum, 0, 21), fine(oblong(46, 12.6, 3.4, 4), 4), 17, 1.2, 0)


@draw('school/trophy lower urn')
def rose_bowl(p: Prop):
    """A wide golden prize bowl: a stepped foot, fat lobes round the belly, a bead under a rolled rim, and a ring on both sides."""
    foot = soft([(43, 3.4), (45, 0), (53, 0), (53, 5), (46.6, 6.8), (45, 11), (31, 14.6), (25.4, 19.4)], [1, 1.2, 2.2, 2, 1.6, 3, 6, 0], 2)
    p.turn((0, 0, 0), [(0, 3.4), *foot, *arc((24.6, 23), 3.4, -70, 70, 5), (25, 27.4), (0, 28)], 0, n=60)
    start, lobes, parts = len(p.points), 20, 7
    rows = through(curve([(26, 20), (27.4, 40), (32.6, 57), (42, 70.6), (52, 79), (60, 83.4), (72, 86.6)], 3))
    p.turn((0, 0, 0), [(rows(z), z) for z in (26, 27.4, 30, 34, 39, 45, 50, 55, 56, 57, 58, 59, 60, 66.5, 72)], 0, n=lobes * parts)
    for q in p.points[start:]:                              # half rounds stand side by side on the wall, and each ends in a round top
        z, a = round(q.z, 1), atan2(q.y, q.x) % tau * lobes / tau
        t = a % 1
        bow = max(.04, sin(pi * t))                         # how far the half round stands out here, and how high its top is
        swell = 5 * bow * ease(25, 36, z)
        if z > 55:                                          # the rows 56 to 59 run round the top, and 60 lies half-way to the next one
            up = radians(22.5 * min(4, z - 55))
            top = 55 + 9.8 * bow * sin(up)
            q.z, swell = top if z < 60 else (top + 66.5) / 2 if z < 66 else z, swell * cos(up)
        a = (a - t + (1 - cos(pi * t)) / 2) * tau / lobes          # more points where two of them meet
        r = rows(q.z) + swell
        q.x, q.y = r * cos(a), r * sin(a)
    p.turn((0, 0, 0), [(85.4, 70), *arc((87, 74), 2.8, -70, 70, 5), (87.4, 78), (90, 82), *lip(95.2, 86.8, 3.9, 3.9, -58, 184, 9),
                       *curve([(90.8, 85), (85.4, 74), (80.4, 60), (70, 47.6), (54, 38), (34, 31.8), (0, 30)], 2)], 0, n=80)
    for side in (-1, 1):
        start = len(p.points)
        p.turn((0, side * 84, 59), [(8.4, 0), *arc((6.8, 2), 1.6, 0, 80, 2), *arc((0, 8), 5.7, -46, 90, 6)], 0, turned(x=-90 * side), 18)
        for q in p.points[start:]:                          # its base lies on the wall, which leans out here
            if abs(q.y) < 84.1:
                q.y = side * (sqrt(rows(q.z) ** 2 - q.x ** 2) - .6)
        p.tube([(12.6 * cos(a), side * 92, 46.6 + 12.6 * sin(a)) for a in (tau * k / 30 for k in range(30))], 2.5, 0, 10, closed=True, ref=(0, 1, 0))


@draw('front-porch/birdbath')
def birdbath(p: Prop):
    """A stone basin on a turned pillar: a rolled rim, a round belly, rings at the neck, and a stepped foot."""
    take_in(p)
    p.moving = ''
    belly = curve([(70, 2), (88, 6), (120, 15), (156, 30), (190, 50), (212, 71), (219, 84)], 3)
    well = curve([(203, 92), (199.6, 86), (190.1, 69.6), (169, 50.6), (144.1, 35.6), (119, 23.6), (92, 18), (50, 16.4), (0, 16.2)], 3)
    p.turn((0, 0, 0), [(0, -4), (66, -4), *belly, *lip(218.1, 98.2, 11.9, 11.8, -56, 184, 12), *well], 0, n=112)
    p.moving = 'pedestal'
    line = curve([(62, -545), (68, -520), (71, -478), (67, -420), (58, -340), (49, -250), (44, -170), (43.4, -134)], 5)
    p.turn((0, 0, 0), [(0, -580), (70, -580), *arc((73, -569), 9.4, -80, 90, 8), (68, -557), (63, -553), *line, *arc((45, -122), 8.6, -78, 78, 8), (45.6, -110),
                       *curve([(46.6, -106), (49, -78), (56, -50), (67, -28), (74.4, -14), (77, -3), (76, 5)], 4), (72, 8), (0, 8)], 0, n=52)
    p.moving = 'foot'
    p.turn((0, 0, 0), [(0, -640), *soft([(168, -640), (170, -606), (150, -600), (139, -588), (104, -575), (0, -575)], [4, 8, 6, 8, 8, 0], 4)], 0, n=80)
    p.moving = None


@draw('garage/workshop clock')
def workshop_clock(p: Prop):
    """A big wall clock in a pressed steel case: a fat round bezel, a dial with a bar for each hour and a dot for each minute, and two hands with round eyes."""
    take_in(p)
    ink = ('#23262A', 'enamel')
    p.stand((0, 0, 140), EAST)                              # drawn flat from here on: x across, y up, z out of the wall
    p.moving = ''
    p.turn((0, 0, 0), [(0, -9), *soft([(135, -9), (140, -5), (140, 4), (133, 9), (0, 9)], [2, 4, 5, 3, 0], 4)], 0, n=96)
    p.moving = 'clock body'
    p.turn((0, 0, 0), [(112, -4), (130.6, -4), (130.6, 10), *arc((122.4, 18.4), 8.2, 0, 180, 12), (114.2, 12), (112, 12), (112, -4)], 0, n=96)
    p.moving = 'clock face'
    p.turn((0, 0, 0), [(0, 16), (114.8, 16), (115, 21.2), (0, 21.2)], 0, n=64)
    for i in range(60):
        turn = turned(z=-6 * i)
        if i % 5 == 0:
            wide, long = (9, 25) if i % 15 == 0 else (5.4, 16)
            p.slab(turn @ Vector((0, 103 - long / 2, 21.3)), oblong(wide, long, 2.4, 3), 1.2, .4, ink, turn)
        p.turn(turn @ Vector((0, 109, 21)), [(0, 0), (1.5, 0), (1.5, .4), (0, .4)], ink, n=12)       # with a bottom: an open disc as low as this comes out inside out
    for name, eye, thin, fat, far, out in (('hour hand', 5.9, 3.2, 4.6, 62, 23), ('minute hand', 5, 2.3, 3.5, 88, 27.5)):
        p.moving = name
        half = [*arc((0, 0), eye, -90, 58, 9), (thin, eye + 3), *arc((0, far - fat), fat, 0, 90, 5)]
        p.slab((0, 0, out), half + [(-x, y) for x, y in half[-2:0:-1]], 3, .9, 0, steps=2)
    p.moving = 'arbor'
    p.turn((0, 0, 0), [(0, 20), (2.6, 20), (2.6, 28.8), (4.2, 28.8), *arc((0, 28.4), 4.4, 15, 90, 5)], 0, n=28)
    p.moving = None
    p.stand()


@draw('garage/floor drain')
def floor_drain(p: Prop):
    """A cast-iron grate: a ring with a sloping edge that two screws hold, round-topped bars, and two ribs under them over a dark sump."""
    take_in(p)
    p.moving = 'sump'
    p.turn((0, 0, 0), [(0, .4), (95, .4), (95, 1), (0, 1)], 0, n=48)
    p.moving = ''
    p.turn((0, 0, 0), [(82, 0), (90, 0), (90, 2.7), (83, 2.7), (82, 1.9), (82, 0)], 0, n=64)
    for x in (-38, 38):
        p.box((x, 0, 1), (9, 154, 2), .6, 0)
    p.moving = 'rim'
    p.turn((0, 0, 0), [(89, .4), (115, .4), *soft([(115, 1.2), (110, 4.5), (91.4, 4.5), (89, 2.6), (89, .4)], [0, 3, 2, 1.6, 0], 4)], 0, n=80)
    for y in (-102, 102):
        p.screw((0, y, 3), 4.8, ('#A9AFB5', 'steel'), turned(z=30))
    for i, (y, long) in enumerate(((-58, 75), (-27, 90), (0, 95), (27, 90), (58, 75))):
        p.moving = f'bar {i + 1}'
        p.box((0, y, 2.9), (2 * long, 14, 2.9), 1.3, 0, steps=3)
    p.moving = None
