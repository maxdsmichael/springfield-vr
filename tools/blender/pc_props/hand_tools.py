"""Tools for the hand: a saw, a spirit level, a tape measure, a spanner, sockets, a hammer, two screwdrivers and a ruler,
and the frame with the hooks that some of them hang on."""
from math import asin, cos, hypot, pi, radians, sin, sqrt, tau

import bmesh
from mathutils import Vector

from . import draw
from .kit import Prop, X, arc, curve, oblong, soft, turned

FRONT = turned(x=90)                       # a plate drawn flat stands up and looks at -y
BACK = turned(x=90, z=180)                 # ... and at +y
SLOT = ('#33303A', 'iron')                 # the slot of a screw


def inward(line, k):
    """A closed line, anticlockwise, with every point moved k to its inside."""
    out = []
    for a, q, b in zip(line[-1:] + line[:-1], line, line[1:] + line[:1]):
        x, y = b[0] - a[0], b[1] - a[1]
        out.append((q[0] - y / hypot(x, y) * k, q[1] + x / hypot(x, y) * k))
    return out


def beam(p, line, x0, x1, paint, ease=.8):
    """A long bar along x. line: its section as (y, z) points, anticlockwise. ease: how far the ends are rounded."""
    ends = [(x0, ease), (x0 + ease * .3, ease * .3), (x0 + ease, 0), (x1 - ease, 0), (x1 - ease * .3, ease * .3), (x1, ease)]
    p.loft([[(x, y, z) for y, z in inward(line, k)] for x, k in ends], paint)


def bar(w, h, r, steps=3):
    """The section of a forged bar: an oblong with one more point beside each round corner, so that its sides shine flat."""
    out = []
    for x, y, a in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        c, s = cos(radians(a)), sin(radians(a))
        turn = arc((x * (w / 2 - r), y * (h / 2 - r)), r, a, a + 90, steps)
        out += [(turn[0][0] + s * .4, turn[0][1] - c * .4), *turn, (turn[-1][0] - c * .4, turn[-1][1] - s * .4)]
    return out


def plate(p, line, thick, r, paint, place):
    """slab() for polished steel: its sides stay flat up to the round edge. place(a, b, up) answers the point."""
    half = [(thick / 2 - r + r * sin(radians(a)), r - r * cos(radians(a))) for a in (0, 30, 60, 90)] + [(thick / 2, r + .3)]
    p.loft([[place(a, b, up) for a, b in inward(line, k)] for up, k in [(-up, k) for up, k in reversed(half)] + half], paint)


def rod(p, path, r, paint, n=16):
    """A steel rod with a round nose. The path ends in the middle of the nose."""
    end, turns = Vector(path[-1]), [radians(a) for a in (0, 25, 48, 68, 84)]
    way = (end - Vector(path[-2])).normalized() * r
    p.tube([*path[:-1], *[end + way * sin(a) for a in turns]], [r] * (len(path) - 1) + [r * cos(a) for a in turns], paint, n)


def wide(line, z):
    """The radius of a profile, a list of (radius, height), at the height z."""
    return next(a + (b - a) * (z - low) / (high - low) for (a, low), (b, high) in zip(line, line[1:]) if low <= z <= high)


@draw('hand_saw')
def hand_saw(p: Prop):
    """A steel plate with forty teeth that lean to the toe, every second one bent to the other side. A closed handle, worked
    round where the hand goes, and three brass nuts. The top of the hole stays at 595: there it hangs on a peg."""
    steel, wood, brass = '#B8C2C8', '#B5763A', '#C9A43A'
    toe = [(0, 3.4), (.9, 1), (3.2, 0), (535, 0)]                  # height, and how far the two corners of the toe are rounded there
    p.cut(lambda q: q.loft([[(k - 53, -1.2, z), (b - 1.8, -1.2, z), (b - 1, -1.2, z), (b, -.6, z), (b, .6, z), (b - 1, 1.2, z), (b - 1.8, 1.2, z), (k - 53, 1.2, z)]
                            for z, k in toe for b in [-5 + 65 * z / 535 - k]], steel),
          lambda q: q.turn((-28, 0, 19), [(0, -5), (4, -5), (4, 5), (0, 5)], steel, FRONT, 24))
    teeth = []
    for i in range(41):
        z, bent = 12 + i * 11.5, .8 - 1.6 * (i % 2)
        for up, out, thin in ((0, .1, 1.2), (2.4, 7, .4), (3.4, 7, .4), (10, .5, 1.15))[:4 if i < 40 else 1]:
            teeth.append([(-52, -1.19, z + up), (-52, 1.19, z + up), (-53 - out, bent * out / 7 + thin, z + up), (-53 - out, bent * out / 7 - thin, z + up)])
    p.loft(teeth, steel)

    # The handle goes around its hole. Each step: a point of the outside, one of the hole, and how round the wood is there.
    half = [(0, 619.4, 0, 595.4, 10.9), (24, 620.4, 18, 595.2, 10.9), (46, 626, 30, 592.8, 10.9), (61.6, 625, 36.6, 587.6, 10.8), (69.8, 612, 40, 579, 10.4),
            (66.6, 590, 40.8, 570, 10), (63, 566, 39.4, 560, 9), (64.4, 540, 35, 551.6, 7), (67.4, 519, 27, 547.8, 5.4),
            (57, 505.4, 18, 546.8, 5), (37, 503, 11, 546.6, 5), (17, 507, 5, 546.6, 5), (0, 510, 0, 546.6, 5)]
    rings = []
    for ox, oz, ix, iz, r in curve(half + [(-ox, oz, -ix, iz, r) for ox, oz, ix, iz, r in half[-2:0:-1]], 4, closed=True):
        across = Vector((ox - ix, 0, oz - iz))
        rings.append([Vector(((ox + ix) / 2, b, (oz + iz) / 2)) + across.normalized() * a for a, b in oblong(across.length, 22, r, 4)])
    p.loft(rings, wood, closed=True)
    for look, y in ((FRONT, -11), (BACK, 11)):
        for x in (-36, 0, 36):
            p.turn((x, y, 521), [(7.6, -1), (7.6, .3), (6.9, .9), (5.6, .9), (5, .4), (0, .4)], brass, look, 24)
            if x:
                p.box((x, y * 1.04, 521), (9.6, .2, 1.5), 0, SLOT, turned(y=24 if x > 0 else -38))
            else:
                p.turn((x, y, 521), [(3.4, 0), (3.2, .8), (1.6, 1.1), (0, 1.2)], brass, look, 18)


@draw('spirit_level')
def spirit_level(p: Prop):
    """An I-beam of painted aluminium with milled edges, rubber caps with a hole to hang it by, and three windows. The glass
    and the bubbles are spirit_level.gd's: each tube ends inside the frame of its window."""
    yellow, web, rail, black = '#F0C419', '#CF9F10', '#C6CFD6', '#24262A'
    over = lambda line: [(y, 56 - z) for y, z in reversed(line)]
    sole = soft([(-12, 0), (-3.6, 0), (0, 2.6), (3.6, 0), (12, 0), (12, 4.8), (-12, 4.8)], [1.4, .6, .4, .6, 1.4, .6, .6], 2, closed=True)   # a groove for pipes
    top = soft([(-12, 0), (12, 0), (12, 4.8), (-12, 4.8)], [1.4, 1.4, .6, .6], 2, closed=True)
    flange = [(-11.4, 4.4), (11.4, 4.4), (11.4, 8.2), (10.6, 9.5), (9.4, 10), *arc((8.2, 13.2), 3.2, 270, 180, 4),
              *arc((-8.2, 13.2), 3.2, 0, -90, 4), (-9.4, 10), (-10.6, 9.5), (-11.4, 8.2)]
    beam(p, sole, -207.6, 207.6, rail)
    beam(p, flange, -212, 212, yellow)
    for x0, x1 in ((-207.6, -40), (40, 207.6)):
        beam(p, over(top), x0, x1, rail)
        beam(p, over(flange), x0, x1, yellow)
    windows = [[(x + a, 28 + b) for a, b in oblong(32, 33, 9, 4)] for x in (-149, 149)]
    p.slab((0, 0, 0), [(-212, 12), (212, 12), (212, 44), (44, 44), (44, 30), (-44, 30), (-44, 44), (-212, 44)], 10, 0, web, FRONT, holes=windows)
    for x in (-149, 149):
        p.slab((x, 0, 28), oblong(36, 37, 11, 8), 21, 1.6, black, FRONT, holes=[oblong(28, 29, 7.4, 8)])
        for y in (-5, 5):                                          # a bead that stiffens the web
            p.tube([(x * .59 + a, y, 28 + b) for a, b in oblong(70, 19, 9.4, 8)], 1.3, yellow, 8, closed=True, ref=(0, 1, 0))

    # The cradle of the long tube, with a collar around each end.
    cradle = soft([(-44, 26.4), (44, 26.4), (44, 53), (38.8, 53), (38.8, 32.4), (-38.8, 32.4), (-38.8, 53), (-44, 53)], [3, 3, 0, 0, 7, 7, 0, 0], 4, closed=True)
    p.slab((0, 0, 0), cradle, 22, 1.2, black, FRONT)
    for side in (-1, 1):
        p.turn((side * 39.4, 0, 43), [(9.2, 0), (9.2, 1.4), (8, 3), (6.4, 3), (6, 2.6), (6, 0)], black, turned(y=-90 * side), 24)
        ribs = [(238 - (1.5 if k % 2 else 0), z) for k, z in enumerate((11, 17, 23, 28, 33, 39, 45))]
        cap = soft([(206, 0), (238, 0), *ribs, (238, 56), (206, 56)], [2, 11, *[2.4] * 7, 11, 2], 4, closed=True)
        p.slab((0, 0, 0), [(side * x, z) for x, z in cap], 25, 2.4, black, FRONT, holes=[[(side * 221.4 + x, 28 + z) for x, z in oblong(14, 28, 6.6, 5)]])


@draw('tape_measure')
def tape_measure(p: Prop):
    """A shell of yellow plastic with a ribbed rubber band over its back, a loop to hang it by and a steel clip for the belt.
    tape_measure.gd puts the blade with its hook into the mouth, and the red lock into the channel above it."""
    yellow, black, red, cream, steel = '#F2C21A', '#232529', '#C9362B', '#F5EFE0', '#B8C2C8'
    side = soft([(-41.6, .4), (28.1, .4), *arc((2, 40), 40, -24, 150, 20), (-41.6, 44.5)], [9, 14, *[0] * 21, 32], 5, closed=True) + [(-41.6, 26), (-41.6, 25)]
    roomy = [(max(x, -33), z) if z < 25.5 else (x, z) for x, z in side]             # between its cheeks it makes room for the mouth
    cheek = [(14 + 5 * sin(radians(a)), 5 - 5 * cos(radians(a))) for a in (0, 22, 45, 68, 90)] + [(19, 5.6)]
    levels = [(-y, side, k) for y, k in reversed(cheek)] + [(-13.6, roomy, 0), (13.6, roomy, 0)] + [(y, side, k) for y, k in cheek]
    p.loft([[(x, y, z) for x, z in inward(line, k)] for y, line, k in levels], yellow)

    def lips(x, w, h, r, z):
        return [(x, y, z + up) for y, up in oblong(w, h, r, 4)]
    p.loft([lips(-30, 29.4, 26.8, 4, 13.4), lips(-41, 29.4, 26.8, 4, 13.4), lips(-42.2, 28.4, 25.8, 3.5, 13.4), lips(-42.6, 26.2, 23.6, 2.6, 13.4),
            lips(-42.6, 24.8, 11.2, 3, 14.4), lips(-42.2, 23.1, 9.5, 2.3, 14.4), lips(-41.2, 22.4, 8.8, 2, 14.4), lips(-34, 22.4, 8.8, 2, 14.4)], black)

    def on(a):
        return 2 + 40 * cos(radians(a)), 40 + 40 * sin(radians(a))
    # The band. Each step: a point of the side, and how thick the rubber is there at its edge and in the middle.
    band = [(*side[7], .2, .2), (*side[8], 1, 1), *[(*q, 1.3, 1.3) for q in side[9:12]]]
    band += [(*on(a + up), 1.3 + high, 1.3 + high) for a in range(-18, 66, 8) for up, high in ((0, 0), (1.4, .7), (4.2, .7), (5.6, 0))]
    band += [(*on(a), 1.3, 1.3) for a in (74, 84, 94, 104, 114, 124, 134, 141)]
    band += [(*on(144), 1.9, .9), (*on(146), 1.9, .3), *[(*q, 1.9, .3) for q in side[33:39]], (-41.6, 25, 1.9, .3)]
    rows = []
    for a, (x, z, edge, middle), b in zip(band[:1] + band[:-1], band, band[1:] + band[-1:]):
        out = Vector((b[1] - a[1], a[0] - b[0])).normalized()
        rows.append([(x + out.x * h, y, z + out.y * h) for y, h in (
            (-14.6, -.8), (-14.6, edge - .6), (-13.9, edge), (-10.8, edge), (-10, middle), (10, middle), (10.8, edge), (13.9, edge), (14.6, edge - .6), (14.6, -.8))])
    p.loft(rows, black)

    p.turn((2, -19, 39), [(0, -.4), (22, -.4), (21.8, 1), (20.6, 2), (15, 2.1), (13.8, 1.5), (13.4, .8), (0, .8)], [red] * 6 + [cream], FRONT, 40)
    arrow = [(9, 0), (4.6, 4.2), (4.6, 1.5), (-4.6, 1.5), (-4.6, 4.2), (-9, 0), (-4.6, -4.2), (-4.6, -1.5), (4.6, -1.5), (4.6, -4.2)]
    p.slab((2, -20, 39), arrow, .8, .2, red, FRONT)
    p.tube(curve([(-9.4, 0, 76.6), (-10.7, 0, 81.6), (-11.2, 0, 86.8), (-7.6, 0, 92.8), (0, 0, 95), (7.6, 0, 92.8), (11.2, 0, 86.8), (10.7, 0, 81.6), (9.4, 0, 77.6)], 3),
           [6.6, 6.2, 5.6, 4.8, 4.1, *[3.6] * 15, 4.1, 4.8, 5.6, 6.2, 6.6], black, 12, .62, (0, 1, 0))

    # The clip is sprung: it leaves the shell below its screw and comes back to it above the bent lip.
    strap = [(z, 5.4 + 4.4 * sin(radians(a))) for z, a in ((15.6, 0), (16.2, 30), (17.8, 60), (20, 90), (24, 90), (29, 90), (36, 90), (43, 90), (49, 90), (53, 90), (57.6, 90), (59.8, 60), (61.4, 30), (62, 0))]
    bow = [(23.2, 15.6), (21.6, 18), (21, 20), (21.6, 24), (22.5, 30), (22.7, 37), (21.8, 45), (20.6, 51), (20.3, 55), (20.3, 62)]
    p.sheet([[(2 - turn * half, wide(bow, z), z) for turn in (-1, -.5, .5, 1)] for z, half in strap], steel, 1.3)
    p.screw((2, 20, 56.4), 3.4, steel, BACK)
    for x, z in ((-29, 9.6), (24, 12), (-21, 62), (25, 62)):
        p.screw((x, 18.4, z), 2.6, steel, BACK)


@draw('wrench')
def wrench(p: Prop):
    """Forged in one piece: thick heads, a slim shank with a hollow in both sides, twelve corners in the ring, and a jaw that
    looks 15 degrees to the side. The ring hangs on a pin, so its bore stays as wide as it was."""
    chrome, hollow = '#C4CDD4', '#879199'
    lean = radians(15)

    def jaw(a, b, up):
        return a * cos(lean) + b * sin(lean), -up, 28 - a * sin(lean) + b * cos(lean)
    half = [*arc((10.8, -20.2), 2, 180, 282, 6), *arc((11.6, -17.9), 4, 282, 305, 3)[:-1], *arc((0, -1.4), 24.2, -55, 90, 20)]        # a tip and half the rim
    plate(p, half + [(-x, y) for x, y in half[-2::-1]] + arc((0, -4.8), 8.8, 180, 0, 14), 10, 1.3, chrome, jaw)

    # The shank grows wide and thick into both heads: a round fillet that ends along the rim of the head.
    shank = [(38, 21), (41, 19)] + [(56.4 - 16 * sin(radians(a)), 26.6 - 16 * cos(radians(a))) for a in (48, 40, 32, 24, 16, 8, 0)]
    shank += [(z, 9.7 + .9 * ((z - 122) / 65) ** 2) for z in (62, 70, 84, 103, 122, 141, 160, 174, 181)]
    shank += [(187.7 + 14 * sin(radians(a)), 24.6 - 14 * cos(radians(a))) for a in (0, 9, 18, 27, 36, 44)]

    def swell(u):
        u = min(1, max(0, u))
        return u * u * (3 - 2 * u)
    p.cut(lambda q: q.loft([[(x, y, z) for x, y in bar(2 * w, 7.8 + 1.8 * swell((62 - z) / 16) + 2.1 * swell((z - 180) / 16), 2.2)] for z, w in shank], chrome),
          lambda q: [q.slab((0, 5.9 * s, 120), oblong(10.6, 107, 5.3, 6), 6, 0, hollow, FRONT) for s in (-1, 1)], .5)

    rings = []
    for k in range(48):                                            # two hexagons, one turned by 30 degrees: a corner every 30
        a, off = k * tau / 48, abs((k * 7.5 + 15) % 30 - 15)
        r = 12.4 * cos(radians(30)) / cos(radians(30 - off))
        edge = [(r, 3.3), (13.7, 4.9), (14.3, 5.2), (14.8, 5.2), (18.2, 5.2), (18.7, 5.2), (19.9, 4.9), (20.7, 4.1), (21, 3)]
        rings.append([(s * cos(a), y, 212 + s * sin(a)) for s, y in [(s, -y) for s, y in edge] + edge[::-1]])
    p.loft(rings, chrome, closed=True)


@draw('socket_strip')
def socket_strip(p: Prop):
    """Seven sockets on red clips in a moulded tray, from small to large. The clip of the eighth is bare."""
    ink, red, chrome = '#302532', '#C73E42', '#D6DEE1'
    p.loft([[(x, y, z) for x, y in oblong(64 - 2 * k, 333 - 2 * k, max(12 - k, 1), 6)] for k, z in (
        (1.4, 0), (.3, .5), (0, 1.6), (0, 11), (.5, 12.9), (1.8, 14), (3.8, 14), (4.9, 13.4), (5.4, 12), (6, 11.2), (7, 11))], ink)
    for i in range(8):
        y, r = (i - 3.5) * 41, 10 + i
        p.turn((0, y, 0), [(0, 10), (r + 2.6, 10), (r + 2.6, 12.8), (r + 1.8, 14.2), (r + .4, 14.8), (0, 14.8)], red, n=36)
        if i == 4:
            for side in (-1, 1):                                   # two springy halves with a ball in each
                half = soft([(1.1, -7.2), (7.4, -7.2), (7.4, 7.2), (1.1, 7.2)], [.6, 3, 3, .6], 4, closed=True)
                p.slab((0, y, 18.4), [(side * a, side * b) for a, b in half], 12.2, 1.2, red, steps=2)
                p.ball((side * 7, y, 19.8), 2, chrome, 12)
            continue

        def ring(s, z):
            return [(s * cos(a), y + s * sin(a), z) for a in (k * tau / 36 for k in range(36))]

        def six(s, z):                                             # a hexagon with a corner of radius s towards x
            return [(q * cos(a), y + q * sin(a), z) for a in (k * tau / 36 for k in range(36)) for q in [s * cos(pi / 6) / cos(a % (pi / 3) - pi / 6)]]
        well = r * .7
        p.loft([ring(r - 1.4, 14), ring(r - .3, 15), ring(r, 16.4), ring(r, 19), ring(r - .8, 19.7), ring(r - .8, 20.7), ring(r, 21.4), ring(r, 24),
                ring(r - .8, 24.7), ring(r - .8, 25.7), ring(r, 26.4), ring(r, 48.8), ring(r - .5, 50.6), ring(r - 1.6, 51.8), ring(well + 1.1, 51.8), six(well, 49.8), six(well, 46)], chrome, caps=False)
        p.loft([six(well, 46), six(well, 34), six(.2, 34)], ink, caps=False)


@draw('bench_hammer')
def bench_hammer(p: Prop):
    """An oval handle that swells in the palm, with turned grooves that are burnt dark, and a wedge in the eye. A forged head
    with a claw that is split and curved. It rests on two pins, 37.5 to each side: there its underside stays at 274."""
    wood, brown, steel, bright = '#DB9047', '#854229', '#51566A', '#BBC4D1'
    grip = [(q[0], q[1]) for q in curve([(16.6, 2.4), (18.9, 8.6), (18.1, 17), (16.8, 32), (16.8, 58), (16.4, 90), (14.8, 130), (12.8, 172), (11.7, 206), (12.4, 230), (13.6, 250), (13.9, 281)], 4)]
    bands = [20.5, 31.5, 233.5, 245.5]
    line = [(0, 0, wood), (11, 0, wood), (14.4, .7, wood)] + [(r, z, wood) for r, z in grip if all(abs(z - b) > 2.6 for b in bands)]
    line += [(wide(grip, b + up) - deep, b + up, brown if up < 2.5 else wood) for b in bands for up, deep in ((-2.5, 0), (-1.9, .8), (0, 1.1), (1.9, .8), (2.5, 0))]
    line.sort(key=lambda q: q[1])
    p.turn((0, 0, 0), [(r, z) for r, z, _ in line], [c for _, _, c in line], n=36, oval=(1, .73))

    # The head, from the neck to the tips of the claw: the upper and the lower edge, the width, and how round the corners are.
    body = [(-57, 296.6, -57, 277.4, 19.2, 9.5), (-48, 296.8, -48, 276.9, 19.6, 9.4), (-40, 298.4, -40, 274.8, 20.6, 8.8), (-32, 301.4, -32, 273.6, 22.8, 7.6), (-23.6, 304.8, -23.4, 271.8, 25.6, 6),
            (-14, 306.2, -14, 271, 27.2, 5), (0, 306.4, 0, 270.9, 27.4, 5), (13, 306, 13, 271, 27, 5), (23.6, 304.2, 24, 271.9, 24.8, 5.4), (33, 301, 33.4, 273.8, 22.6, 5.4),
            (42, 296.6, 42, 273.9, 22.4, 4.6), (50, 290.8, 48.6, 270.2, 23, 3.8), (57.6, 282.4, 54, 263.2, 23.8, 3), (63.2, 271.4, 58.8, 254.4, 24.6, 2.2), (66.4, 257.4, 62.8, 245.8, 25.2, 1.5), (67.4, 242, 65.7, 238.2, 25.6, .8)]
    ground = 40                                                    # from this ring on the claw is ground bright

    def skin(q):
        rings = []
        for xt, zt, xb, zb, w, r in curve(body, 3):
            a, b = Vector((xt, 0, zt)), Vector((xb, 0, zb))
            rings.append([(a + b) / 2 + (a - b).normalized() * up + Vector((0, y, 0)) for up, y in oblong((a - b).length, w, r, 4)])
        q.loft(rings, steel)
        q.given[(ground - 1) * 20:] = [bright] * (len(q.given) - (ground - 1) * 20)

    def split(q):                                                  # a wedge along the bend of the claw
        rings = []
        for k, (xt, zt, xb, zb, _, _) in enumerate(curve(body[10:], 3)):
            a, b, gap = Vector((xt, 0, zt)), Vector((xb, 0, zb)), .1 + .3 * k
            up = (a - b).normalized() * 4
            rings.append([a + up + Vector((0, -gap, 0)), b - up + Vector((0, -gap, 0)), b - up + Vector((0, gap, 0)), a + up + Vector((0, gap, 0))])
        rings.append([2 * a - b for a, b in zip(rings[-1], rings[-2])])             # out of the tips
        q.loft(rings, steel)
        q.given[(ground - 31) * 4:] = [bright] * (len(q.given) - (ground - 31) * 4)
    p.cut(skin, split, .5)
    p.turn((-67, 0, 287), [(0, 0), (8, .15), (12.2, .6), (14.6, 1.6), (15.7, 2.9), (16, 4.6), (16, 9), (15.7, 10.4), (14.8, 11.6), (12.8, 12.6), (11.2, 14.4), (10.2, 17), (9.6, 20)],
           [bright] * 8 + [steel] * 4, X, 40)

    def oval(k):
        return [((11.6 + k) * cos(a), (7.8 + k) * sin(a)) for a in (i * tau / 32 for i in range(32))]
    p.slab((-1, 0, 305.8), oval(.8), 1.5, 0, SLOT)
    p.slab((-1, 0, 306.2), oval(0), 2.6, 1, wood, steps=2)
    p.box((-1, 0, 307.3), (18.6, 2, 1), .3, brown)


def driver(p, paint, tip, sign):
    """The handle of a screwdriver, with six rubber pads, a ring in its neck and a six-sided bolster, and the shank. tip: its
    sections. sign: the outline of the mark on the end, so that you find the right one in a drawer."""
    chrome, rubber = '#BBC4D1', '#29263B'
    swell = [(q[0], q[1]) for q in curve([(12.1, 144.5), (12.6, 149), (14.5, 156), (16.2, 165), (16.9, 178), (17, 194), (16.8, 206), (16.2, 216.4)], 3)]
    p.turn((0, 0, 0), [(0, 130), (13.2, 130), (14.8, 130.6), (15.8, 132), (16, 134), (16, 137.4), (15.5, 139.6), (14.2, 141.6), (12.6, 143), *swell,
                       (15.4, 217), (15.4, 218.2), (16, 218.8), (15.6, 222.4), (14.4, 225.8), (12.4, 228.8), (9.8, 231), (6.6, 232.4), (0, 233)], paint, n=48)
    p.turn((0, 0, 0), [(11, 142.2), (13.2, 142.6), (14.2, 144), (14.2, 146.6), (13.2, 148), (11, 148.4)], rubber, n=48)
    ends = [4 * (1 - cos(radians(a))) for a in (5, 19, 33, 48, 65, 90)]
    for k in range(6):
        c, s = cos(k * tau / 6), sin(k * tau / 6)
        heights = [156.6 + e for e in ends] + [166, 173, 182, 190, 198, 205] + [213.6 - e for e in reversed(ends)]
        p.tube([((wide(swell, z) - .5) * c, (wide(swell, z) - .5) * s, z) for z in heights],
               [sqrt(16 - max(0, 160.6 - z, z - 209.6) ** 2) for z in heights], rubber, 14, .42, (-s, c, 0))
    p.slab((0, 0, 232.8), sign, 2, .5, rubber)
    p.turn((0, 0, 0), [(0, 115), (3.4, 115), (5.4, 117.6), (5.4, 131), (0, 131)], chrome, n=6)
    p.loft(tip, chrome)


@draw('flat_driver')
def flat_driver(p: Prop):
    """A screwdriver for slotted screws: the end of the shank is forged flat, and ground square."""
    tip = curve([(120, 7, 7, 3.49), (72, 7, 7, 3.49), (28, 7, 7, 3.49), (22, 7, 6.4, 3), (17, 7.4, 4.9, 2.1), (12, 8.3, 3.5, 1.3), (7, 9, 2.6, .8), (2.5, 9.1, 2, .5)], 3)
    driver(p, '#ED5B34', [[(x, y, z) for x, y in oblong(w, d, r, 5)] for z, w, d, r in [*tip, (.4, 9, 1.7, .4), (0, 8.6, 1.3, .3)]], oblong(12, 3.4, 1.7, 4))


@draw('cross_driver')
def cross_driver(p: Prop):
    """The same screwdriver for crossed screws: four flutes are ground into the cone of its point."""
    rings = []
    for z, r, deep in ((120, 3.5, 0), (18, 3.5, 0), (16.2, 3.5, .12), (14.2, 3.5, .42), (12.2, 3.5, .8), (10.2, 3.25, 1), (7.6, 2.78, 1), (5, 2.3, 1), (2.6, 1.85, 1), (1.2, 1.5, 1), (.3, 1, 1), (0, .7, 1)):
        k, ring = min(1, r / 2.6), []
        lean = asin(.62 * k / r)                                   # half of a wing
        for quarter in range(4):
            for a, s, b in ((-lean, r, -.18), (lean, r, .18), (.35, 1.75 * k, .5), (pi / 4, 1.2 * k, pi / 4), (pi / 2 - .35, 1.75 * k, pi / 2 - .5)):
                at = Vector((cos(b), sin(b))) * r * (1 - deep) + Vector((cos(a), sin(a))) * min(s, r) * deep
                turn = quarter * pi / 2
                ring.append((at.x * cos(turn) - at.y * sin(turn), at.x * sin(turn) + at.y * cos(turn), z))
        rings.append(ring)
    a, b = 6, 1.7
    plus = soft([(a, -b), (a, b), (b, b), (b, a), (-b, a), (-b, b), (-a, b), (-a, -b), (-b, -b), (-b, -a), (b, -a), (b, -b)], [1.6, 1.6, .5] * 4, 4, closed=True)
    driver(p, '#277CA3', rings, plus)


@draw('bench_rule')
def bench_rule(p: Prop):
    """A school ruler: bevelled to a brass edge, a groove for the fingers, and an eye to hang it by. The marks are part of the
    wood's own surface, as they were: every 5 mm, longer ones for the centimetre, red ones for five."""
    wood, ink, red, brass = '#FFDD82', '#392B3D', '#B83F33', ('#D9B44A', 'brass')
    rows = [(0, 2.8), (.6, 3.6), (2, 4), (6, 4), (7, 4), (7.4, 3.5), (8.5, 3.15), (10, 3), (11.5, 3.15), (12.6, 3.5), (13, 4), (14, 4), (20, 4), (24, 3.4), (31, 2.5), (36.4, 1.8), (37.4, 1.2)]
    stops = [(-153, -1)]                                           # where the paint changes, and to which mark: 0 red, 1 long, 2 short
    for i in range(1, 60):
        kind = 0 if i % 10 == 0 else 1 if i % 2 == 0 else 2
        half = .55 if kind else 1
        stops += [(i * 5 - 150 - half, kind), (i * 5 - 150 + half, -1)]
    stops.append((153, -1))

    def body(q):
        bm, paints = bmesh.new(), {}
        grid = {side: [[bm.verts.new((x, side * y, z)) for z, y in rows] for x, _ in stops] for side in (-1, 1)}
        for columns in grid.values():
            for (_, kind), left, right in zip(stops, columns, columns[1:]):
                for j, (z, _) in enumerate(rows[:-1]):
                    mark = kind >= 0 and (14, 24, 31)[kind] <= z < 36
                    paints[bm.faces.new((left[j], right[j], right[j + 1], left[j + 1]))] = red if z == 2 or mark and not kind else ink if mark else wood
        for j in (0, -1):
            for a, b, c, d in zip(grid[-1], grid[-1][1:], grid[1][1:], grid[1]):
                bm.faces.new((a[j], b[j], c[j], d[j]))
        for i in (0, -1):
            a, b = grid[-1][i], grid[1][i]
            for j in range(1, len(rows)):
                bm.faces.new((a[j - 1], a[j], b[j], b[j - 1]))
        q.add(bm, faces=lambda f: paints.get(f, wood))
    ends = [(-146, -3), (146, -3), *arc((146, 4), 4, -90, 0, 5), *arc((146, 33.4), 4, 0, 90, 5), (146, 41), (-146, 41), *arc((-146, 33.4), 4, 90, 180, 5), *arc((-146, 4), 4, 180, 270, 5)]
    p.cut(lambda q: q.cut(body, lambda s: s.slab((0, 0, 0), ends, 12, 0, wood, FRONT), .7, 'INTERSECT'),
          lambda q: q.turn((142.5, 0, 17.4), [(0, -9), (3.7, -9), (3.7, 9), (0, 9)], wood, FRONT, 24))
    p.box((0, 0, 37), (290, 1.7, 2.2), .5, brass)
    p.turn((142.5, 0, 17.4), [(3.1, -3.4), (3.5, -4.4), (4.4, -4.6), (5.1, -3.9), (5.1, 3.9), (4.4, 4.6), (3.5, 4.4), (3.1, 3.4), (3.1, -3.4)], brass, FRONT, 24)


@draw('tool_hooks')
def tool_hooks(p: Prop):
    """The frame of the pegboard, with a stopped chamfer on its inner edges, and what hangs in the holes: pins with a turned-up
    end, a straight one for the spanner, and two forks for the screwdrivers. It looks at +y."""
    oak, steel, iron = '#C68349', '#B2B6C2', '#434558'

    def board(place, long):
        """place(along, across, up): the room's point for a point of the board. across 34 is the edge that looks at the pegboard."""
        rings = []
        for s, ease, cut in ((0, 1.4, 1), (.5, .4, 1), (1.4, 0, 1), (44, 0, 1), (53, 0, 7), (long - 53, 0, 7), (long - 44, 0, 1), (long - 1.4, 0, 1), (long - .5, .4, 1), (long, 1.4, 1)):
            line = [(0, 0), (34, 0), (34, 25 - cut), (34 - cut * .12, 25.7 - cut), (34 - cut, 25.9), (33 - cut, 26), (3, 26), (.9, 25.1), (0, 23)]
            rings.append([place(s, a, b) for a, b in inward(line, ease)])
        p.loft(rings, oak)
    board(lambda s, a, b: (3692 + a, b, 992 + s), 766)
    board(lambda s, a, b: (5308 - a, b, 992 + s), 766)
    board(lambda s, a, b: (3726 + s, b, 992 + a), 1548)
    board(lambda s, a, b: (3726 + s, b, 1758 - a), 1548)
    for x in (3709, 5291):
        for z in (1018, 1732):
            p.turn((x, 25.6, z), [(0, 0), (8.6, 0), (8.4, 1.2), (7, 1.8), (6.4, 1.2), (0, 1.2)], iron, BACK, 28)
            p.screw((x, 26, z), 6.4, steel, BACK)
    for x in (3975, 4050, 4350, 4875, 5100):
        z = 1487.5 if x == 4350 else 1637.5
        p.turn((x, 15, z), [(0, 0), (13, 0), (13, 2.2), (12.2, 3.7), (10, 4.3), (8, 4.7), (7.2, 6.4), (6.6, 7.6), (4, 7.8), (0, 7.8)], iron, BACK, 36)
        rod(p, [(x, 17, z), (x, 61.6, z)] if x == 4350 else [(x, 17, z), *[(x, y, up) for y, up in arc((59, z + 7), 7, -90, 0, 7)], (x, 66, z + 9.2)], 5, steel)
    p.slab((4650, 20, 1406.5), oblong(224, 45, 10, 8), 10, 2.4, iron, BACK)
    for x in (4575, 4725):
        p.screw((x, 25, 1412.5), 5, steel, BACK)
        for side in (-10, 10):
            p.turn((x + side, 24, 1409), [(0, 0), (5.8, 0), (5.6, 1.8), (4.6, 2.8), (0, 2.8)], iron, BACK, 20)
            rod(p, [(x + side, 24, 1409), (x + side, 61, 1409)], 4, steel)
