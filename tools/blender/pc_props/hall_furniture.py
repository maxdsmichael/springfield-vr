"""Furniture of halls and corners: consoles and small tables, a coat stand, library steps, a magazine rack."""
from math import asin, cos, exp, pi, sin, tau

import bmesh
from mathutils import Vector

from . import draw
from .kit import X, Y, Prop, arc, curve, oblong, soft, turned

BRASS = ('#E0A83C', 'brass')


def facing(k):
    """A plate drawn flat stands up and looks at -y, +x, +y or -x: k = 0 to 3."""
    return turned(x=90, z=90 * k)


def board(p, wide, deep, r, edge, paint, inlay=None):
    """A board with a moulding worked around its edge. edge: (how far in, height), from below around the side to the top.
    inlay: (how far in, height, paint) of a thin line of another wood, let into the top."""
    p.stack((0, 0, 0), [(z, wide - 2 * i, deep - 2 * i, max(r - i, 1)) for i, z in edge], paint)
    if inlay:
        i, z, paint = inlay
        p.loft([[(x, y, z + up) for x, y in oblong(wide - 2 * (i + inside), deep - 2 * (i + inside), 1.5, 2)]
                for inside, up in ((0, -1), (0, -.3), (2.6, -.3), (2.6, -1))], paint, closed=True)


def scored(i, z, wide=3, deep=1.4):
    """The end of an edge line: a fine groove cut into the top, `i` in from the side."""
    return [(i, z), (i + .2, z - deep), (i + wide - .2, z - deep), (i + wide, z), (i + wide + 3, z)]


def plate(p, at, outline, thick, r, paint, turn, bead=0):
    """A board cut along an outline of (x, y) points, `thick` around `at`. Its faces stay flat right up to the round edge.
    bead: a groove follows the outline on the front, so far in. Or a moulding does: (how far in, how high) points."""
    q = [Vector(v) for v in outline]
    if sum(a.cross(b) for a, b in zip(q, q[1:] + q[:1])) < 0:
        q.reverse()
    inwards = []
    for i, v in enumerate(q):
        a, b = (v - q[i - 1]).normalized(), (q[(i + 1) % len(q)] - v).normalized()
        inwards.append(Vector((-a.y - b.y, a.x + b.x)) / max(.5, 1 + a.dot(b)))
    h, at = thick / 2, Vector(at)
    edge = [(r + 2, -h), *[(r + x, r - h + y) for x, y in arc((0, 0), r, 270, 180, 3)], *[(r + x, h - r + y) for x, y in arc((0, 0), r, 180, 90, 3)], (r + 2, h)]
    if bead:
        edge[-1:] = [(i, h + up) for i, up in bead] if isinstance(bead, list) else scored(bead, h)
    p.loft([[turn @ Vector((*(v + w * i), z)) + at for v, w in zip(q, inwards)] for i, z in edge], paint)


def shaped(half, top, low, rise, bracket=60):
    """The outline of an apron: a soft bracket at each leg and a long shallow arch between them."""
    def under(x):
        t = half - abs(x)
        s = min(1, max(0, (t - bracket * .3) / bracket))
        return low + rise * (.7 * s * s * (3 - 2 * s) + .3 * sin(pi / 2 * t / half))
    ends = [half, *[half - bracket * k / 12 for k in range(4, 17)]]         # the corner stays clear, so that a groove can turn there
    n = min(6, round(ends[-1] / 15) + 1)
    ends += [ends[-1] * (1 - i / n) for i in range(1, n)]
    return [(half, top), (-half, top), *[(x, under(x)) for x in [-x for x in ends] + [0] + ends[::-1]]]


def lathed(*parts, r=1.6):
    """A line for the lathe. Corners (radius, height) get a small round. Lists of points, such as an arc, stay as they are."""
    line = [(q, 0 if isinstance(part, list) else r) for part in parts for q in (part if isinstance(part, list) else [part])]
    return soft([q for q, _ in line], [r for _, r in line], 1)


def leg(p, x, y, parts, paint, steps=5):
    """A leg from one square stick. parts, from the floor up: a line for the lathe, or (from, to, half its width) for a
    block that stays square, for a joint."""
    levels = []
    for part in parts:
        if isinstance(part, list):
            levels += [(z, 2 * r, 2 * r, r) for r, z in part]
        else:
            low, high, h = part
            shoulder = [(0, .92, .92), (3, .98, .74), (6, 1, .5), (10, 1, .24), (15, 1, .12), (19, 1, .12)]     # round turns into square
            levels += [(low + up, 2 * h * w, 2 * h * w, h * r) for up, w, r in shoulder]
            levels += [(high - up, 2 * h * w, 2 * h * w, h * r) for up, w, r in reversed(shoulder)]
    p.stack((x, y, 0), levels, paint, steps=steps)


def pegs(p, x, y, k, heights, paint, r=4.5):
    """The wooden pins that hold a joint."""
    for z in heights:
        p.turn((x, y, z), [(r, -1), (r, .6), (r * .7, 1.5), (0, 1.8)], paint, facing(k), 12)


def console(p, drawer=False):
    dark, light = '#9F492E', '#D57839'
    # The top: a hollow and a round under a board with a soft edge and a fine line.
    board(p, 330, 940, 14, lathed((14, 724), (14, 729), arc((3.5, 729.5), 10, 8, 90, 4), (3.5, 742.5), arc((8, 751.5), 8, 245, 90, 6), (12, 761)), dark)
    board(p, 322, 926, 13, [(6, 760), (1.5, 760.5), (0, 763), *arc((6, 770), 6, 180, 90, 4), *scored(20, 776)], light, (20.2, 776, dark))
    board(p, 260, 830, 6, [(11, 137), *arc((9, 146), 9, 270, 180, 4), *arc((9, 156), 9, 180, 90, 4), (13, 165)], light)
    for x in (-110, 110):
        for y in (-389, 389):
            p.turn((x, y, 0), [(0, 0), (21, 0), (23.5, 1.5), (27, 19), (28.6, 20.4), (29.2, 22.5), (28.4, 24.6), (25.5, 25.4), (20, 24)], BRASS, n=24)
            foot = lathed((24, 17), arc((14, 41), 18, -62, 62, 6), (20.5, 61), (23, 64), (23, 70), (18.5, 74), (18, 88), (21, 101), (25.5, 106), (25.5, 112))
            shaft = lathed((25.5, 186), (25.5, 191), (19.5, 196), (18.5, 212), (21, 300), (24.5, 420), (26.5, 474), (24, 483), arc((24.5, 493.5), 6, -75, 75, 4), (23.5, 504),
                           arc((17, 536), 20, -58, 60, 7), (26.5, 562), (30, 566), (30, 580) if drawer else (30, 572))
            leg(p, x, y, [foot, (116, 182, 29), shaft] + ([] if drawer else [(576, 726, 32)]), dark)
    for y in (-389, 389):                       # a rail keeps the shoes on the shelf
        half = [(8, 0), (7, 20), (8.5, 62), *arc((7, 69), 4.5, -70, 70, 3), *[(7.6 + 4.6 * sin(pi * k / 10), 94 - 18 * cos(pi * k / 10)) for k in range(6)]]
        p.turn((-94, y, 214), half[:-1] + [(r, 188 - z) for r, z in reversed(half)], dark, X, 16)
    if drawer:
        return                                  # the room puts a cabinet with a drawer between the legs and the top
    for k in range(4):
        along, out, rise = (110, 389, 26) if k % 2 == 0 else (389, 110, 46)
        plate(p, facing(k) @ Vector((0, 0, out + 32 - 4 - 10)), shaped(along - 32 + 14, 725, 634, rise), 20, 2, dark, facing(k), 7)
    for x in (-1, 1):
        for y in (-1, 1):
            pegs(p, x * 142, y * 371, 2 - x, (660, 702), light)
            pegs(p, x * 92, y * 421, 1 + y, (660, 702), light)


@draw('entry_console')
def entry_console(p: Prop):
    """A narrow hall table: a two-tone moulded top, an arched apron pegged into turned legs, brass feet, a low shelf with rails."""
    console(p)


@draw('front-hall/side table')
def front_hall_console(p: Prop):
    """The same table around the fitted drawer of the front hall."""
    console(p, drawer=True)


@draw('hall_side_table')
def hall_side_table(p: Prop):
    """A small square table: tapered legs in brass shoes, a pegged apron with a soft arch, a shelf with a little rail on two sides."""
    wood, dark = '#B07A45', ('#6B3B22', 'oak')
    board(p, 360, 320, 13, lathed((18, 705), (18, 708.5), arc((7, 708.5), 10, 8, 90, 4), (7, 720.5), arc((7, 727), 7, 240, 180, 3), arc((5, 735), 5, 180, 90, 3), scored(13, 740)), wood, (13.2, 740, dark))
    board(p, 306, 264, 7, [(9, 180), *arc((7, 187), 7, 270, 180, 3), *arc((7, 198), 7, 180, 90, 3), (11, 205)], wood)
    thick = lambda z: 27 + 11 * min(1, z / 590)               # the two inner sides of a leg are planed to a taper
    for x in (-1, 1):
        for y in (-1, 1):
            level = lambda z, more=0, r=5: (z, thick(z) + more, thick(z) + more, r, x * (163 - thick(z) / 2), y * (143 - thick(z) / 2))
            p.stack((0, 0, 0), [level(z) for z in (30, 200, 590, 700)] + [level(707, -3)], wood)
            p.stack((0, 0, 0), [level(0, -5), level(1.5, -1.5), level(3, 0), level(38, 2, 6), level(39, 4, 7), level(41, 5.5, 7.5), level(44, 5.5, 7.5), level(46, 4, 7), level(47, 0)], BRASS)
            pegs(p, x * 163.3, y * 113, 2 - x, (650, 684), dark, 4)
            pegs(p, x * 133, y * 143.3, 1 + y, (650, 684), dark, 4)
    for k in range(4):
        along, out = (125, 143) if k % 2 == 0 else (105, 163)
        plate(p, facing(k) @ Vector((0, 0, out - 3 - 9)), shaped(along + 12, 706, 622, 24, 46), 18, 2, wood, facing(k), 6)
    for x in (-140, 140):
        p.turn((x, -117, 246), lathed((6, 0), (6.5, 70), (7.2, 107), arc((4.6, 117), 6, -65, 65, 4), (7.2, 127), (6.5, 164), (6, 234)), wood, Y, 14)
        for y in (-62, 0, 62):
            p.turn((x, y, 203), lathed((5.6, 1), (5.6, 5), (3.4, 8), arc((1.5, 18), 5, -50, 50, 4), (3.4, 28), (4.4, 40)), wood, n=12)


@draw('rumpus_table')
def rumpus_table(p: Prop):
    """A play table of moulded plastic: a pillowed top with a channel around it, hollow and ribbed below, on four plugged-in legs."""
    shell, shade = '#E48322', '#C66B14'
    n = 104

    def ring(inset, z):                       # between an oval and a box, so the edge has no straight piece and no corner
        full = lambda t, half: (half - inset) * abs(t) ** .5 * (1 if t > 0 else -1)
        return [(full(cos(a), 336), full(sin(a), 266), z) for a in (tau * (i + .5) / n for i in range(n))]
    edge = lathed((60, 403), (52, 403), (47, 398), (43, 345), arc((38, 342), 4, 0, -180, 6), arc((7, 359), 27, 0, 90, 8), arc((13, 398), 13, 235, 165, 6), arc((17, 403), 17, 160, 90, 7),
                  (36, 420), (39, 417), (47, 417), (50, 420), (55, 420), r=3)
    p.loft([ring(i, z) for i, z in edge], shell)
    wall = lambda far, wide, t: 2 * far * (1 - (t / wide) ** 4) ** .25        # from wall to wall inside, `t` off the middle
    for y in (-110, 0, 110):
        p.box((0, y, 380), (wall(294, 224, y), 4, 50), 1.5, shade)
    for x in (-190, 0, 190):
        p.box((x, 0, 380), (4, wall(224, 294, x), 50), 1.5, shade)
    shaft = [(18.5 + 10 * sin(pi / 16 * k), 24 + 30 * k) for k in range(9)]
    for x in (-1, 1):
        for y in (-1, 1):
            foot, head = Vector((x * 296, y * 220, 0)), Vector((x * 249, y * 181, 352))
            p.stand(foot, Vector((0, 0, 1)).rotation_difference(head - foot).to_matrix())
            p.turn((0, 0, 0), lathed(shaft, (28.5, 312), arc((29, 321), 6, -80, 80, 7), (29.5, 330), (30, 384), (24, 396), (0, 398), r=8), shell, n=32)
            p.turn((0, 0, 0), lathed((0, 2.1), (6, 2.1), arc((11.5, 10.8), 8.7, 270, 356, 6), arc((18.7, 27.2), 1.8, 0, 90, 3), (17, 29)), shade, n=32)
    p.stand()


@draw('library_steps')
def library_steps(p: Prop):
    """Three steps for the tall shelves: sides on bracket feet, moulded treads with tacked-down baize, a turned pole to hold."""
    dark, light, baize, brass = '#8A4629', '#BC7A3E', '#3F7260', '#E0A83C'
    foot = [(-238, 14), (-227, 26), (-206, 35), (-191, 49), (-176, 69), (-140, 91), (-76, 102)]
    arch = [(-239, 0), *[tuple(q) for q in curve([*foot, (0, 105), *[(-y, z) for y, z in reversed(foot)]], 4)], (239, 0)]
    stairs = [(305, 0), (305, 675), (100, 675), (100, 445), (-105, 445), (-105, 215), (-310, 215), (-310, 0)]
    inner = [(-205, 66), (-182, 82), (-150, 108), (-80, 128)]
    for k in (1, 3):
        x = 211 if k == 1 else -211
        side = 1 if k == 1 else -1                                          # what k = 3 draws is seen from the other side
        plate(p, (x, 0, 0), [(side * y, z) for y, z in arch + stairs], 28, 4.5, dark, facing(k))
        back = 206 if k == 1 else 277                                       # the pole has the back edge of its side
        line = [*curve([(-240, 62), *inner, (0, 132), *[(-y, z) for y, z in reversed(inner)]] + [(240, 62)] * (k == 3), 5),
                (back, 62), (back, 628), (126, 628), (126, 398), (-79, 398), (-79, 168), (-284, 168), (-284, 62)]
        line = soft([tuple(q)[:2] for q in line], [0] * (len(line) - 8) + [10] * 8, 4, closed=True)
        p.tube([(x + side * 14, y, z) for y, z in line], 4.5, dark, 8, closed=True)
    for z, front, back in ((205, -330, -66), (435, -125, 139), (665, 80, 320)):
        p.stand((0, (front + back) / 2, z))
        board(p, 490, back - front, 14, [(19, -14), *arc((8, -12), 11, 0, 90, 4), (6, -1), (6, 1)], dark)
        board(p, 490, back - front, 14, [(10, 0), *arc((13, 13), 13, 260, 180, 4), *arc((13, 21), 13, 180, 90, 4), (17, 34)], light)
        p.stand((0, front + 109, z))
        board(p, 400, 174, 9, [(0, 33), (0, 35), (1, 36.3), (3, 37), (15, 37), (17, 36.4), (20, 37.6), (25, 39.4), (31, 40), (35, 40)], baize)
        tacks = [(-191 + 38.2 * i, y) for i in range(11) for y in (-78, 78)] + [(x, 39 * i) for i in (-1, 0, 1) for x in (-191, 191)]
        for x, y in tacks:
            p.turn((x, y, 36.6), [(5, 0), (4.4, 1.9), (2.6, 3.1), (0, 3.5)], brass, n=10)
    p.stand()
    field = [(22, 0), (23.5, -4.5), (30, -5), (32, -5), (46, .6), (49, .6)]
    low = [(200, 206), (-200, 206), (-200, 8), *[(x, 8 + 28 * cos(pi * x / 400)) for x in range(-140, 141, 20)], (200, 8)]
    for front, outline in ((-290, low), (-85, [(200, 436), (-200, 436), (-200, 236), (200, 236)]), (120, [(200, 666), (-200, 666), (-200, 466), (200, 466)])):
        plate(p, (0, front + 8, 0), outline, 16, 2, dark, facing(0), field)
    plate(p, (0, 293, 0), shaped(200, 668, 588, 30, 110), 16, 2, dark, facing(2))
    # The pole: a grip between two rings, a brass shoe, two straps on the side, and a ball on top.
    ring = lambda z, r=17.5: arc((r, z), 6, -65, 65, 4)
    p.turn((264, 262, 0), lathed((17, 36), (18, 60), (18, 880), (16.5, 896), ring(906), (16.5, 916), (17, 930), (20.5, 1090), (19.5, 1200), (17, 1318), (16.5, 1328), ring(1338), (16.5, 1348), (17.5, 1364), (17.5, 1404), r=6), light)
    p.turn((264, 262, 0), lathed((0, 0), (15, 0), (19.5, 4), (21, 30), arc((20, 37), 3.5, -70, 70, 3), (17.5, 41.5)), brass)
    p.turn((264, 262, 0), lathed((17, 1396), (21, 1397), arc((21, 1402), 4, -70, 70, 3), (20, 1408), (18.5, 1420), (22, 1426), arc((22, 1431), 5, -75, 75, 4), (20, 1437), (15, 1441), (14.5, 1446),
                                 arc((0, 1480), 36, -64, 90, 15)), brass, n=36)
    for z in (118, 578):
        strap = [(224, 224), (229.5, 224), (229.5, 235), (234, 239.5), *arc((264, 262), 22.5, -90, 90, 14), (234, 284.5), (229.5, 289), (229.5, 300), (224, 300)]
        p.slab((0, 0, z), soft(strap, [0, 2, 3, 3] + [0] * 15 + [3, 3, 2, 0], 2), 36, 2.5, brass)
        for y in (231, 293):
            p.screw((229.5, y, z), 4.5, brass, X)


def felt(p, rows, thick, paint):
    """Thick cloth over a grid of points, with round edges on all four sides: a collar, a flap, a bow."""
    grid = [[Vector(q) for q in row] for row in rows]
    high, wide = len(grid), len(grid[0])
    rim = [(.48, 0), (.34, .62)]                  # how far out and how thick the edge still is, in parts of the thickness
    lines = lambda n: [(0, o, h) for o, h in rim] + [(i, 0, 1) for i in range(n)] + [(n - 1, -o, h) for o, h in reversed(rim)]
    bm = bmesh.new()
    sides = ([], [])
    for i, down, h in lines(high):
        for row in sides:
            row.append([])
        for j, left, k in lines(wide):
            along = (grid[i][min(j + 1, wide - 1)] - grid[i][max(j - 1, 0)]).normalized()
            up = (grid[min(i + 1, high - 1)][j] - grid[max(i - 1, 0)][j]).normalized()
            q = grid[i][j] - (along * left + up * down) * thick * (.6 if left and down else 1)
            out = along.cross(up).normalized() * thick / 2 * min(h, k)
            sides[0][-1].append(bm.verts.new(q + out))
            sides[1][-1].append(bm.verts.new(q - out))
    for side, way in zip(sides, (1, -1)):
        for a, b in zip(side, side[1:]):
            for j in range(1, len(a)):
                bm.faces.new((a[j - 1], a[j], b[j], b[j - 1])[::way])
    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=1e-3)
    p.add(bm, paint=paint)


def coat(p):
    """An overcoat on its loop: folds that grow towards the hem, a turned-down collar, empty sleeves."""
    cloth, dark, brass = '#4E7C86', '#2F505B', '#E0A83C'
    bow = lambda t: abs(t) ** .85 * (1 if t > 0 else -1)
    # Height, half the width, front and back, from the hem up. Without a hanger the shoulders fall.
    cut = curve([(640, 234, -277, -78), (710, 217, -272, -79), (840, 187, -262, -82), (973, 163, -255, -88), (1107, 147, -252, -91), (1240, 142, -253, -90),
                 (1330, 147, -250, -93), (1385, 140, -244, -99), (1420, 114, -237, -105), (1444, 84, -229, -111), (1452, 62, -224, -116)], 3)

    def girth(z):
        i = max(1, next((i for i, q in enumerate(cut) if q[0] >= z), len(cut) - 1))
        a, b = cut[i - 1], cut[i]
        return a.lerp(b, (z - a[0]) / (b[0] - a[0]))

    def skin(z, a, out=0.0):
        """A point of the cloth. a: how far around from the middle of the front, to the right."""
        _, w, front, back = girth(z)
        deep, off = (back - front) / 2, (a + pi) % tau - pi
        t = a + .13 * sin(2 * a + 1) + .05 * sin(z / 80)                    # no two folds are alike
        fold = (cos(5.5 * t) ** 2 + .05) ** .5 - .75                       # wide ridges, narrow valleys, none under the buttons
        out += 17 * max(0, (1290 - z) / 650) ** 1.25 * (1 - exp(-(off / .3) ** 2)) * fold
        away = Vector((sin(a) * deep, -cos(a) * w)).normalized() * out
        return Vector((w * bow(sin(a)) + away.x, (front + back) / 2 - deep * bow(cos(a)) + away.y, z))

    def over(x, z, out, back=False):
        a = asin(min(1, (abs(x) / girth(z)[1]) ** (1 / .85))) * (1 if x > 0 else -1)
        return skin(z, pi - a if back else a, out)
    n = 104
    ring = lambda z, out=0.0: [skin(z, tau * i / n, out) for i in range(n)]
    hem = [ring(z, out) for z, out in ((708, -36), (700, -9), (647, -8), (641, -6), (639, -3.4), (640.5, -1), (645, 0))]
    neck = [[q + Vector((0, 0, up)) for q in ring(1451, out)] for out, up in ((-2.5, 1), (-5.5, 0), (-7, -9))]      # the seam turns inside
    p.loft(hem + [ring(z) for z in (680, 730, 790, 850, 910, 970, 1030, 1090, 1150, 1210, 1270, 1325, 1360, 1390, 1412, 1430, 1443, 1451)] + neck, cloth, caps=False)
    lining = [(1450, 58, -220, -120), (1400, 88, -230, -110), (1300, 98, -232, -108), (1150, 122, -235, -106), (900, 156, -240, -102), (713, 196, -250, -100)]
    p.loft([[(w * bow(sin(a)), (f + b) / 2 - (b - f) / 2 * bow(cos(a)), z) for a in (tau * i / 32 for i in range(32))] for z, w, f, b in lining], dark, caps=False)
    # The front edge with its buttons.
    strip = ((-22, -1), (-21, 2.4), (-17.5, 4), (0, 4), (17.5, 4), (21, 2.4), (22, -1))
    heights = [(641, -5), (639, 0)] + [(z, 0) for z in (644, 700, 770, 840, 910, 980, 1050, 1120, 1190, 1260, 1330, 1380, 1410, 1430, 1444, 1451)] + [(1452, -8)]
    p.sheet([[over(x, max(z, 640), out + back) - Vector((0, 0, max(0, 640 - z))) for x, out in strip] for z, back in heights], dark)
    for z in (1240, 1050, 850):
        p.turn(over(0, z, 3.6), [(11.5, -1), (13, .6), (13.4, 2.4), (12.6, 4.2), (10.8, 5), (9.4, 4.4), (6, 5.8), (0, 6.6)], brass, facing(0), 20)
    # The collar: up inside the neck, over, and down to two points. The arm of the hook presses it down at the back.
    m = 44
    rows = []
    for w, deep, y, up, fall, first in ((59, 51, -171, .0, 0, 5), (61, 53, -171, .4, 0, 5), (64, 55, -172, .78, 0, 6), (70, 58.5, -172, 1, 0, 8), (79, 63, -173, 1, .04, 10),
                                        (92, 69, -175, 1, .33, 15), (106, 75, -176.5, 1, .68, 20), (118, 80, -178, 1, 1, 25)):
        row = []
        for j in range(m + 1):
            a = pi * (first + (360 - 2 * first) * j / m) / 180
            dip = exp(-((a - pi) / .42) ** 2)
            top, low = 1492 - 46 * dip, 1424 - 27 * exp(-min(j, m - j) * tau / m / .35)
            row.append((w * sin(a), y - deep * cos(a), 1432 + (top - 1432) * up - (top - low) * fall))
        rows.append(row)
    felt(p, rows, 7, dark)
    p.tube(curve([(-13, -121, 1430), (-10, -140, 1447), (-5, -154, 1459), (5, -154, 1459), (10, -140, 1447), (13, -121, 1430)], 4), 2.4, dark, 8)
    ends = {63: 9, 66: 3, 138: 3, 141: 9}
    for x in (-1, 1):                               # pocket flaps
        felt(p, [[over(x * t, 968 + v * 22 + (ends.get(t, 0) if v < 0 else 0) - .12 * (t - 102), 5 - v * 1.5) for t in (63, 66, 75, 88, 102, 116, 129, 138, 141)[::x]] for v in (-1, -.5, 0, .5, 1)], 5, cloth)
    felt(p, [[over(x, 1092 + v * (16 if abs(x) < 70 else 14 if abs(x) < 76 else 9), 3, True) for x in (-79, -75, -66, -44, -22, 0, 22, 44, 66, 75, 79)] for v in (-1, -.5, 0, .5, 1)], 5, dark)      # a half belt at the back
    for x in (-60, 60):
        at = over(x, 1092, 5, True)
        p.turn(at, [(8, -1), (9.4, .6), (9.4, 2.6), (7.6, 3.6), (0, 4.4)], brass, turned(x=-90, z=-14 if x > 0 else 14), 16)
    # The sleeves, with creases at the elbow.
    for side in (-1, 1):
        way = curve([(84, -171, 1374), (122, -171, 1364), (148, -172, 1334), (164, -174, 1286), (181, -178, 1205), (196, -183, 1120), (212, -188, 1015), (226, -193.5, 902)], 6)
        rings = []
        for i, q in enumerate(way):
            along = (way[min(i + 1, len(way) - 1)] - way[max(i - 1, 0)]).normalized()
            wide = along.cross(Vector((0, 1, 0))).normalized()
            deep = wide.cross(along)
            bend = exp(-((q.z - 1165) / 62) ** 2) + .6 * exp(-((q.z - 1315) / 34) ** 2)
            r = 50 - 6 * i / len(way)
            spokes = [tau * k / 24 for k in range(24)]
            crease = [1 + .055 * bend * sin(q.z / 6.6 + 1.6 * cos(a)) * (.45 + .55 * cos(a)) for a in spokes]
            rings.append([(side * v.x, v.y, v.z) for v in (q + wide * cos(a) * r * c + deep * sin(a) * r * .95 * c for a, c in zip(spokes, crease))])
        p.loft(rings, cloth)
        up = way[-2] - way[-1]
        up.x *= side
        end = Vector((side * way[-1].x, *way[-1].yz)) - up.normalized() * 46
        turn = Vector((0, 0, 1)).rotation_difference(up).to_matrix()
        p.turn(end, [(0, 38), (37, 38), (39, 8), (40.5, 2), (43.5, 0), (46.5, 1.6), (48, 6), (48.6, 30), (49, 50), (47.6, 54.5), (44.5, 56), (40, 55)], dark, turn, 32, (1, .95))


def hat(p):
    """A soft felt hat over the hook: a crease along the crown, two dents at the front, a ribbon with a flat bow."""
    straw, band = '#C9A063', '#5A2F35'
    n = 60

    def at(r, z, a):
        x, y = r * cos(a), 1.16 * r * sin(a)
        brim = max(0, r - 86) / 64
        z += brim * brim * (7 * cos(2 * a) - 1.5)                           # up at the sides, down over the eyes
        high = min(1, max(0, (z - 52) / 55))
        z -= 21 * exp(-(x / 17) ** 2 - ((y - 4) / 72) ** 4) * high ** 3
        dent = 9 * high * (exp(-((a - 1.5 * pi - .62) / .3) ** 2) + exp(-((a - 1.5 * pi + .62) / .3) ** 2)) * min(1, r / 60) ** 4
        return Vector((x - dent * cos(a), y - dent * sin(a), z))
    ring = lambda r, z: [at(r, z, tau * i / n) for i in range(n)]
    p.stand((204, 0, 1462), turned(y=16))
    inside = [(.5, 109), (12, 109), (28, 109), (45, 109), (61, 107.5), (69, 101), (73, 82), (78, 52), (81, 20), (84, 12.5), (92, 9.5), (108, 8), (130, 8.5), (146, 9.5)]
    outside = [(146, 16.5), (130, 13.5), (108, 13), (94, 14.5), (87.5, 18), (84.6, 25), (81.5, 52), (77.5, 80), (76, 96), (73.5, 106), (68, 112.5), (60, 114.5), (45, 114), (31, 114), (20, 114), (10, 114), (.5, 114)]
    p.loft([ring(r, z) for r, z in inside + outside], straw)
    p.tube(ring(147.5, 13), 4.6, band, 8, closed=True)
    p.loft([ring(r, z) for r, z in ((84, 23.5), (87.4, 24.5), (87.2, 27), (84.7, 49), (84, 51), (81, 51.5), (79, 46), (82, 27))], band, closed=True)
    p.loft([ring(r, z) for r, z in ((82.5, 12), (79.5, 13), (76.5, 40), (78.5, 41))], band, closed=True)           # the sweatband inside
    side = lambda y, z, out: at(85.9 - (z - 37) * .11 + out, z, asin(y / 100))
    felt(p, [[side(y, 37 + v * (12.5 - 4.5 * exp(-(y / 8) ** 2)), 2.5 + 3 * abs(y) / 28) for y in (-29, -24, -16, -8, 0, 8, 16, 24, 29)] for v in (-1, -.6, 0, .6, 1)], 3.6, band)
    felt(p, [[side(y, z, 5) for y in (-4.5, 0, 4.5)] for z in (24, 28, 37, 46, 50)], 5, band)
    p.stand()


@draw('coat_stand')
def coat_stand(p: Prop):
    """A turned pole in a round foot with a tray, a brass hoop for umbrellas, four bent hooks, an overcoat and a hat."""
    wood, brass = '#B5713A', '#E0A83C'
    p.turn((0, 0, 0), [(0, 0), (226, 0), (230.5, 1.8), (232, 6), (232, 15), *arc((230.5, 20), 3.5, -50, 60, 2), (226, 24.5), *arc((230, 32), 7.5, 230, 160, 3), *arc((214.5, 37.5), 8.5, 10, 180, 7), (203, 34), (199, 34),
                       (72, 34), (67.5, 34.6), (66, 38), (64, 40), *arc((58, 58), 18, 270, 184, 5), *arc((36, 69), 6, -60, 70, 4), (31, 77), (27, 86), (24, 88)], wood, n=72)
    ring = lambda z, r: arc((r, z), 7, -68, 68, 4)
    p.turn((0, 0, 0), [(26, 80), (27.5, 130), (26.5, 400), (24.5, 466), *ring(485, 25), (24, 498), (26, 512), (31, 550), (31.5, 580), (27, 632), (23, 664), *ring(679, 22), (23, 692), (25.5, 720), (24.5, 1040),
                       (22, 1350), *ring(1363, 22), (23, 1375), (26, 1392), *arc((13, 1451), 28, -58, 58, 8), (23.5, 1486), (21, 1497), *ring(1508, 21), (21.5, 1520), (22.5, 1600), (20.5, 1674), *ring(1686, 21), (20.5, 1698),
                       (15.5, 1706), *arc((0, 1747), 38, -64, 90, 12)], wood, n=30)
    # Bentwood hooks: up over the shoulder of the coat, down, and up again to a knob.
    hook = [Vector(q) for q in curve([(26, 1450), (58, 1465), (95, 1470), (130, 1458), (156, 1449), (177, 1462), (187, 1496), (189, 1534)], 3)]
    for k in range(4):
        p.stand((0, 0, 0), turned(z=90 * k))
        p.tube([(q.x, 0, q.y) for q in hook], [12 - 2.5 * i / len(hook) for i in range(len(hook))], wood, 12, ref=(0, 1, 0), caps=False)
        p.turn((189, 0, 1541), [(0, -13), *arc((0, 0), 13, -70, 90, 7)], wood, n=16)
        p.turn((36, 0, 1455), [(20, -16), (20, 0), (18.6, 3.4), (15, 5.6), (7, 7)], wood, X, 18)
    p.stand()
    # The hoop: rolled at both edges, on four rods.
    p.turn((0, 0, 0), [*arc((172, 445.5), 5.5, 180, 335, 4), (174.5, 451), *arc((172, 456.5), 5.5, 25, 180, 4), (169.5, 451), (166.5, 445.5)], brass, n=80)
    p.turn((0, 0, 0), [(25, 431), (31, 431), (33, 434), (31.5, 438), (34, 442), (34, 451), (31.5, 455), (33, 459), (31, 462), (24, 462)], brass, n=28)
    for k in range(4):
        p.stand((0, 0, 0), turned(z=45 + 90 * k))
        p.turn((30, 0, 448), [(7.5, 0), (7.5, 6), (5, 10), (5, 65), (8, 69), (8, 73), (5, 77), (5, 129), (7, 132), (7, 138), (0, 138)], brass, X, 10)
    p.stand()
    coat(p)
    hat(p)


class Magazine:
    """A magazine that stands on its spine. Its front looks at -x, and the top of its page lies at +y.
    foot, top: the x of its front and its back, at the spine and at the open edge. z, y: from and to."""

    def __init__(self, p, number, foot, top, z, y, own, curl=(4, 0)):
        self.p, self.own = p, own
        self.foot, self.top, self.z, self.y, self.curl = foot, top, z, y, curl
        self.high, self.long = z[1] - z[0], y[1] - y[0]
        p.moving = f'rack magazine {number}'

    def ink(self, colour):
        """Its own paints stay the room's paints. All other colours are new ones, printed on card."""
        return colour if colour in self.own else (colour, 'card')

    def at(self, back, v, u, out=0.0):
        """A point of the front or the back: v from the spine to the open edge, u from the foot of the page to its head."""
        sign = 1 if back else -1
        x = self.foot[back] + (self.top[back] - self.foot[back]) * v + sign * (out + self.curl[back] * max(0, (v - .9) / .1) ** 2 * (.45 + .55 * u))
        return Vector((x, self.y[0] + self.long * u, self.z[0] + self.high * v))

    def mark(self, outline, colour, back=False, layer=1):
        """Ink on the cover: a flat patch, drawn as you see the page when you hold it upright: 0 to 1 both ways, turning left.
        Two patches that overlap need two layers, or they flicker."""
        bm = bmesh.new()
        bm.faces.new([bm.verts.new(self.at(back, 1 - a if back else a, b, .2 * layer)) for a, b in outline])
        self.p.add(bm, paint=self.ink(colour))

    def spot(self, a, b, r, ry=None, turn=0, n=32):
        c, s, ry, squash = cos(turn), sin(turn), ry or r, self.high / self.long
        return [(a + r * cos(t) * c - ry * sin(t) * s, b + (r * cos(t) * s + ry * sin(t) * c) * squash) for t in (tau * i / n for i in range(n))]

    def patch(self, a, b, to_a, to_b, r=.04):
        squash = self.high / self.long
        return [((a + to_a) / 2 + x, (b + to_b) / 2 + y * squash) for x, y in oblong(to_a - a, (to_b - b) / squash, r, 5)]

    def bind(self, cover, leaves, r=3.5):
        """The cover goes around the spine. The pages stand in it as a few bundles, so their edges show lines."""
        t, wide = 1.4, self.foot[1] - self.foot[0]
        r = min(r, wide / 2 - .2)
        sides = (1, .965, .93, .9, .45, r / self.high)
        low = [(self.foot[0] + r + x, self.z[0] + r + z) for x, z in arc((0, 0), r, 200, 270, 3)] + [(self.foot[1] - r + x, self.z[0] + r + z) for x, z in arc((0, 0), r, 270, 340, 3)]
        rows = [[self.at(0, v, u) for v in sides] + [(x, self.y[0] + self.long * u, z) for x, z in low] + [self.at(1, v, u) for v in reversed(sides)] for u in (1, .5, 0)]
        self.p.sheet(rows, self.ink(cover), t)
        for i in range(leaves):
            rings, wave = [], 1.1 * sin(i * 2.4)
            for v in (.02, .5, .9, 1 - (2.6 - wave) / self.high):
                a, b = (self.at(k, v, 0).x + (-1 if k else 1) * (t + .3) for k in (0, 1))
                fan = .5 + .5 * v
                left, right = (a + (b - a) * (i + e) / leaves for e in (.05 * fan, 1 - .05 * fan))
                rings.append([(x, y, self.z[0] + self.high * v) for x, y in ((left, self.y[0] + 1.6 + wave), (right, self.y[0] + 1.6 + wave), (right, self.y[1] - 2 + wave), (left, self.y[1] - 2 + wave))])
            self.p.loft(rings, ('#FFFFFF' if '#FFFFFF' in self.own else ('#FFFFFF', 'paper')) if i % 2 == 0 else ('#EFE6D2', 'paper'))

    def star(self, a, b, r):
        return [(a + r * k * cos(pi * i / 4), b + r * k * sin(pi * i / 4) * self.high / self.long) for i, k in enumerate((1, .35) * 4)]

    def back(self, *marks):
        """The back cover: a white panel with a picture, and the stripes for the till. marks: (outline, colour), one layer for each."""
        for i, (outline, colour) in enumerate(((self.patch(.1, .25, .9, .92), '#FFFFFF'), *marks), 1):
            self.mark(outline, colour, True, i)
        self.mark(self.patch(.6, .06, .9, .17, .02), '#FFFFFF', True)
        for i, w in enumerate((.022, .01, .016, .01, .024, .012, .016)):
            a = .63 + .036 * i
            self.mark([(a, .075), (a + w, .075), (a + w, .155), (a, .155)], '#000000', True, 2)


def magazines(p):
    red, yellow, white, pink, purple, lime, blue = '#A30036', '#FECB18', '#FFFFFF', '#D64F90', '#93098D', '#A9C219', '#5A799A'
    # A house and garden paper: the sun over a hill.
    m = Magazine(p, 1, (-20, 7), (-8.5, 26), (52.3, 293), (-115, 179), (yellow, white))
    m.bind(yellow, 7)
    m.mark(m.patch(.1, .83, .9, .94), red)
    sky = m.patch(.1, .2, .9, .78)
    m.mark(sky, blue)
    m.mark(m.spot(.66, .62, .12), yellow, layer=2)
    m.mark([q for q in sky if q[1] < .3] + [(.9 - .8 * i / 14, .4 + .1 * sin(pi * i / 14) - .06 * i / 14) for i in range(15)], lime, layer=2)
    m.mark(m.patch(.1, .125, .7, .16, .015), red)
    m.mark(m.patch(.1, .06, .5, .095, .015), red)
    m.back(([(.18, .36), (.82, .36), (.82, .39), (.18, .39)], lime), ([(.29, .39), (.71, .39), (.71, .62), (.29, .62)], red),
           ([(.22, .62), (.78, .62), (.5, .83)], blue), ([(.44, .39), (.56, .39), (.56, .53), (.44, .53)], yellow))
    # A flower on the biggest one.
    m = Magazine(p, 2, (16, 45), (29, 65), (52.3, 327), (-138, 176), (pink, white), (4, 3))
    m.bind(pink, 7)
    m.mark(m.patch(.1, .83, .9, .94), white)
    for turn, a in ((.6, .64), (pi - .6, .37)):
        m.mark(m.spot(a, .28, .15, .06, turn, 20), lime)
    m.mark([(.48, .16), (.53, .16), (.525, .46), (.475, .46)], lime, layer=2)
    petals = [(tau * i / 60, .14 + .155 * abs(cos(pi * i / 10)) ** .6) for i in range(60)]
    m.mark([(.5 + r * cos(t), .56 + r * sin(t) * m.high / m.long) for t, r in petals], white, layer=3)
    m.mark(m.spot(.5, .56, .1), yellow, layer=4)
    m.mark(m.patch(.1, .06, .62, .1, .015), white)
    icing = [(t, .262 + .016 * sin(7 * t) + .008 * sin(4 * t + 1)) for t in (tau * i / 56 for i in range(56))]
    m.back((m.spot(.5, .585, .31, n=40), yellow), ([(.5 + r * cos(t), .585 + r * sin(t) * m.high / m.long) for t, r in icing], pink),
           (m.spot(.5, .585, .125, n=24), yellow), (m.spot(.5, .585, .1, n=24), white))
    for i in range(11):                                                     # sprinkles
        t, r = tau * i / 11 + .15 * sin(5 * i), .19 + .03 * cos(4 * i)
        m.mark(m.spot(.5 + r * cos(t), .585 + r * sin(t) * m.high / m.long, .024, .0085, 2.4 * i, 6), (white, lime, blue)[i % 3], True, 4)
    # A planet with its ring.
    m = Magazine(p, 3, (-41.5, -23), (-35, -11), (52.3, 261), (-84, 167), (purple, white))
    m.bind(purple, 5)
    m.mark(m.patch(.1, .83, .9, .94), yellow)
    tilt = lambda t, r: (.5 + r * cos(t) * cos(.35) - r * .3 * sin(t) * sin(.35), .48 + (r * cos(t) * sin(.35) + r * .3 * sin(t) * cos(.35)) * m.high / m.long)
    for start, layer in ((0, 1), (pi, 3)):                                  # behind the planet, and in front of it
        half = [start + pi * i / 20 for i in range(21)]
        m.mark([tilt(t, .39) for t in half] + [tilt(t, .3) for t in reversed(half)], yellow, layer=layer)
    m.mark(m.spot(.5, .48, .22, n=40), pink, layer=2)
    for a, b, r in ((.2, .7, .055), (.82, .7, .04), (.78, .27, .055), (.2, .25, .035)):
        m.mark(m.star(a, b, r), white)
    m.mark(m.patch(.1, .06, .6, .105, .015), yellow)
    moon = arc((.45, 0), .27, 51, 309, 22) + arc((.45 + .119, 0), .216, 283.6, 76.4, 16)[1:-1]
    m.back(([(x, .585 + y * m.high / m.long) for x, y in moon], purple), (m.star(.62, .65, .075), yellow), (m.star(.72, .5, .05), yellow))
    # Two thin ones: a butterfly, and a crossword with a pencil on it.
    m = Magazine(p, 4, (-50.5, -43), (-45.5, -38), (52.3, 180), (-28, 163), (lime,), (2.5, 0))
    m.bind(lime, 3)
    m.mark(m.patch(.1, .85, .9, .94), purple)
    wing = curve([(.01, -.08), (.06, -.18), (.16, -.26), (.26, -.2), (.24, -.08), (.15, -.01), (.3, .05), (.37, .19), (.29, .3), (.13, .24), (.01, .08)], 3)
    m.mark([(.5 + x, .47 + y * m.high / m.long) for x, y in [(q[0], q[1]) for q in wing] + [(-q[0], q[1]) for q in reversed(wing)]], pink)
    for x in (.24, .76):
        m.mark(m.spot(x, .59, .07, n=20), yellow, layer=2)
    m.mark(m.spot(.5, .48, .045, .24, n=18), purple, layer=2)
    m.mark(m.patch(.1, .07, .65, .12, .02), purple)
    m = Magazine(p, 5, (-58.5, -51.5), (-54.5, -47.5), (52.3, 147), (-60, 121), (blue,), (2, 0))
    m.bind(blue, 3)
    m.mark(m.patch(.1, .85, .9, .94), white)
    m.mark(m.patch(.1, .24, .9, .24 + .8 * m.high / m.long, .03), white)
    cell = lambda i, j: (.5 + (i - 3.5) * .104, .24 + (.4 + (j - 3.5) * .104) * m.high / m.long)
    for i in range(8):
        for a, b in (((i - .055, -.055), (i + .055, 7.055)), ((-.055, i - .055), (7.055, i + .055))):
            (x, y), (to_x, to_y) = cell(*a), cell(*b)
            m.mark([(x, y), (to_x, y), (to_x, to_y), (x, to_y)], blue, layer=2)
    for i, j in ((1, 1), (3, 1), (5, 1), (1, 3), (3, 3), (5, 3), (1, 5), (3, 5), (5, 5)):
        m.mark([cell(i, j), cell(i + 1, j), cell(i + 1, j + 1), cell(i, j + 1)], '#000000', layer=3)
    pencil = lambda t, w: (.94 - .52 * t + .7 * w, .8 - (.54 * t + .68 * w) * m.high / m.long)
    for t, to_t, w, to_w, colour in ((0, .11, .05, .05, pink), (.11, .19, .054, .054, white), (.19, .8, .05, .05, yellow), (.8, .94, .05, .014, '#EFE6D2'), (.94, 1, .014, .002, '#000000')):
        m.mark([pencil(t, -w), pencil(to_t, -to_w), pencil(to_t, to_w), pencil(t, w)], colour, layer=4)
    m.mark(m.patch(.1, .07, .65, .12, .02), white)
    p.moving = ''


@draw('tv-room/magazine rack')
def magazine_rack(p: Prop):
    """A rack with a high head and a low foot: an arched panel between two turned posts, spindles, five magazines."""
    red, black = '#A30036', '#000000'
    p.moving = ''
    middle = -1                                                            # the old one stands a hair off its centre
    lean = lambda x, dy: Vector((0, 0, 1)).rotation_difference(Vector((x * .222, dy, 1))).to_matrix()
    for x in (-1, 1):
        # The two posts of the head, slim where the magazines stand, with a ball and a spire.
        p.stand((middle + x * 50, -156, .6), lean(x, -.02))
        p.turn((0, 0, 0), [(0, .2), (13.6, 3.4), (17.4, 9.5), (18, 14.5), (16.6, 18), (12, 19.4)], black, n=20)
        p.turn((0, 0, 0), [(12, 17), (13.5, 20.5), *arc((7, 36), 11.5, -62, 62, 4), (12.6, 50), (12.4, 82), (14.5, 95), *arc((14.5, 103), 5.5, -60, 60, 3), (16.5, 112), (23, 180), (29.5, 258), (30.8, 276),
                           (29.6, 285), (24.5, 291), (13.5, 294), (12.5, 297.5), *arc((0, 316), 22.8, -55, 58, 6), (10.5, 338), *arc((9.5, 343), 4, -60, 60, 3), *[tuple(q) for q in curve([(8.8, 348), (13.6, 358), (15.6, 369), (13.4, 384), (8, 399), (0, 409.4)], 2)]], red, n=22)
        # The foot end is open: a slim leg with a knob.
        p.stand((middle + x * 50, 176, .6), lean(x, 0))
        p.turn((0, 0, 0), [(0, .2), (6, 1), (10, 3.6), (12, 8), (11.6, 13), (8, 14.6)], black, n=14)
        p.turn((0, 0, 0), [(8, 13), (9, 16), *arc((6, 34), 8, -60, 60, 3), (8.2, 47), (8, 80), (11, 170), (10, 246), (9.5, 250), (9.5, 290), (13, 293), (9, 297), *arc((0, 308), 13.5, -48, 90, 6)], red, n=14)
        # Rails and spindles.
        p.stand()
        rail = lambda r, long: [(r * .7, 6), *arc((r * .7, 27), r * .42, -65, 65, 3), (r * .76, 34), (r * .97, 52), (r, long / 2), (r * .97, long - 58), (r * .76, long - 38), (r * .76, long - 9), (r * 1.02, long - 6.5), (r * .95, long - 2), (r * .5, long), (0, long + .3)]
        p.turn((middle + x * 102.5, -160, 265.5), rail(14.5, 346), red, Y, 14)
        p.turn((middle + x * 57.5, -157, 36), rail(12, 350), red, Y, 12)
        for y in (-83.7, 19.5, 122):
            foot, head = Vector((middle + x * 61.5, y, 47)), Vector((middle + x * 101.5, y, 258))
            p.stand(foot, Vector((0, 0, 1)).rotation_difference(head - foot).to_matrix())
            p.turn((0, 0, 0), [(6.5, 3), (6.5, 8), (5.2, 12), (6, 50), *arc((5.5, 62), 4.5, -60, 60, 3), (6.5, 71), (10.6, 118), (9.6, 140), (6.6, 158), *arc((5.8, 165), 4.2, -60, 60, 3), (6.2, 173), (6.2, 212)], red, n=13)
    p.stand()
    # The head: a panel with an arched top and a raised field. It leans out as the posts do.
    top = lambda x, z: (x, z + 44 * (1 - (x / 97) ** 2) ** .62)
    arched = [(-46, 14), (46, 14), (103, 256), *[top(97 * cos(pi * i / 16), 262) for i in range(1, 16)], (-103, 256)]
    field = [(-30, 27), (30, 27), (67, 274), *[top(58 * cos(pi * i / 10), 249) for i in range(11)], (-67, 274)]
    for outline, thick, r in ((arched, 14, 3.5), (soft(field, [6, 6, 9] + [0] * 11 + [9], 3, closed=True), 19, 2.4)):
        plate(p, (middle, -150.5, 0), outline, thick, r, red, turned(x=92.75))
    p.stand((middle, 20, 0))
    board(p, 142, 332, 6, [(4, 43), (1, 44), (0, 47), (1, 50.6), (3, 52), (6, 52)], red)
    p.stand()
    p.turn((middle - 57, 176, 35), [(7, 0), (7, 12), (9.5, 57), (7, 102), (7, 114)], red, X, 12)
    magazines(p)
