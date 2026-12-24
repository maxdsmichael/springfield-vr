"""The pink sedan on the driveway: a big soft family car of the 1980s, drawn from its lines.

plan() is the car seen from above. flank() bends the side out of that line and rolls it over the shoulder, and deck() is
everything on top. Each panel is a piece cut out of these surfaces (skin) with a rolled edge (hem). So the light runs in one
line from the front wing over both doors to the tail, whatever opens in between.

x is to the right, y forwards and z up, in millimetres. Most of it is drawn as the right half, and then again in a mirror.
"""
from functools import lru_cache
from math import asin, cos, hypot, pi, sin, sqrt, tau

import numpy as np
from mathutils import Vector

from . import draw
from .car_parts import (AMBER, BAY, BLACK, BRIGHT, CHROME, CREAM, DARK, GLASS, INK, METAL, RED, RUBBER, STEEL, bend, bolt, both, bumper, carry, engine, exhaust,
                        facing, fewer, fine, flat, flow, grow, hem, hinge, lens, meet, moulding, rings_of, round_lamp, skin, stay, step, strip, weld, wheel)
from .kit import X, Y, Prop, curve, oblong, soft, turned

PINK, CARPET = '#FF8FBA', '#66465A'


# ---------- the lines of this car ----------

SIDE, FACE = 2165, 2262                 # where a side ends, and the front and the back
EDGE, TOP = 770, 868                    # flank() counts heights up to its line at EDGE, and goes around the shoulder from there to TOP
HALF = flow((0, 951), (700, 950), (1427, 947), (1800, 941), (2000, 933), (SIDE, 921))
TUCK = flow((286, 46), (320, 33), (360, 20.5), (410, 10.5), (470, 5), (540, 3.2), (640, 1.8), (EDGE, 0))
LINE = flow((0, 774), (700, 772), (1300, 764), (1800, 750), (SIDE, 737), (2310, 732), (3200, 731))      # the line that runs along the whole car
DEEP = flow((0, 88), (1400, 88), (1900, 83), (SIDE, 70), (2310, 62), (3200, 62))
CREST = flow((-2262, 813), (-2100, 833), (-2000, 844), (-1800, 859), (-1554, 868), (-1350, 870), (-1118, 869), (0, 868), (877, 867), (1150, 864),
             (1427, 859), (1650, 853), (1900, 843), (2100, 829), (2262, 811))
CROWN = {1: flow((1045, 9), (1400, 19), (1800, 22), (2280, 17)), -1: flow((1598, 8), (1850, 17), (2050, 18), (2280, 15))}
ACROSS = {1: [0, 150, 270, 300, 314, 329, 344, 358, 390, 480, 580, 655], -1: [0, 110, 220, 330, 440, 550, 655]}      # the net of the hood and of the trunk lid
ROWS = [291, 322, 366, 425, 490, 530, 565, 600, 632, 650, 659, 664, 669, 680, 700, 742, 762, EDGE, 778, 791, 807, 825, 843, 858, TOP]           # the net of a side
LOOSE = ROWS[:8] + list(np.linspace(632, 700, 7)) + ROWS[15:]     # and where that side has no pressed line
SEAM = [372, *ROWS[3:]]                  # the dark lines in the gaps follow every bend that the panels beside them have
FOLD = 659, 669                          # the pressed line that runs along both doors, from wheel to wheel
DENT = 1800                             # where the left front wing met a post


def _corner():
    a, b = Vector((HALF(SIDE), SIDE)), Vector((836, FACE))
    one, two = a + Vector((HALF(SIDE) - HALF(SIDE - 1), 1)) * 54, b + Vector((47, 0))
    line = [bend(a, one, two, b, k / 80) for k in range(81)] + [Vector((836 - 8.36 * k, FACE + 4 * (1 - (1 - k / 100) ** 2))) for k in range(1, 101)]
    far = np.cumsum([0, *((q - p).length for p, q in zip(line, line[1:]))])
    return far, [q.x for q in line], [q.y for q in line]


CORNER = _corner()


@lru_cache(None)
def plan(s):
    """The car's outline from above: a point, and the way it looks. s runs along the right side and is y there. Then it goes
    around the corner to the middle of the front, or below zero to the middle of the back."""
    def at(t):
        return (HALF(t), t) if t <= SIDE else tuple(float(np.interp(t - SIDE, CORNER[0], w)) for w in CORNER[1:])
    far, end = abs(s), 1 if s >= 0 else -1
    (x, y), (ax, ay), (bx, by) = at(far), at(max(far - 3, 0)), at(far + 3)
    long = hypot(bx - ax, by - ay)
    return x, y * end, (by - ay) / long, -(bx - ax) / long * end


def along(x):
    """How far plan() is along when it passes x on the front."""
    return SIDE + float(np.interp(-x, [-q for q in CORNER[1]], CORNER[0]))


def fold(y):
    """The dent, from 0 to nearly 1 in its crease."""
    u = (y - DENT) / 150
    k = 1 - sqrt(u * u + .003)
    return max((k + sqrt(k * k + .007)) / 2 - .003, 0)


def raised(x, y):
    """The middle of the hood stands a little higher than its sides."""
    return 7 * step(abs(x), 352, 306) if y > 0 else 0


def deck(x, y, hurt=False):
    """The height of the top at a place: the wings swell a little, and the hood and the trunk lid are crowned."""
    w = (862 - abs(x)) / 194
    if w < 1:
        return CREST(y) + 12 * w - 15 * w * w - (34 * fold(y) * min(1 - w, 1) ** 1.2 if hurt and y > 0 else 0)
    return CREST(y) - 3 + CROWN[1 if y > 0 else -1](abs(y)) * (1 - (x / 664) ** 2) + raised(x, y)


def pressed(s, v):
    """How far the side goes in below its pressed line: at once under the sharp fold, and out again slowly further down. So
    the fold is dark, and the sheet below it looks up a little and catches the sky."""
    if not 525 < v < FOLD[1]:
        return 0
    fade = step(s, 1190, 1010) if s > 0 else step(-s, 1330, 1150)
    return 9 * step(v, 525, FOLD[0]) * step(v, FOLD[1], FOLD[0]) * fade


def flank(s, v, hurt=False, dip=0.0):
    """The side of the car. v is the height up to the line at EDGE. From there to TOP it goes around the shoulder, and ends on
    the deck. dip: how far it is pressed in."""
    x, y, nx, ny = plan(s)
    low, deep = LINE(abs(s)), DEEP(abs(s))
    push = 108 * fold(y) if hurt and 1400 < s < SIDE else 0
    low -= push * .36
    if v <= EDGE:
        z = v if v < 600 else 600 + (v - 600) * (low - 600) / (EDGE - 600)
        d = TUCK(v) + pressed(s, v) + dip + push * step(z, 370, 740)
        return x - nx * d, y - ny * d, z
    end = push + deep
    ix, iy = x - nx * end, y - ny * end
    high = deck(ix, iy, hurt)
    rise = (deck(ix - nx * 8, iy - ny * 8, hurt) - high) / 8
    tall = high - low
    q = bend(Vector((push, low)), Vector((push + tall * .17, low + tall * .55)), Vector((push + deep * .46, high - deep * .54 * rise)), Vector((end, high)),
             (v - EDGE) / (TOP - EDGE))
    return x - nx * (q.x + dip), y - ny * (q.x + dip), q.y


def height(s, z):
    """The v of flank() for a height below the shoulder."""
    return z if z < 600 else 600 + (z - 600) * (EDGE - 600) / (LINE(abs(s)) - 600)


def on_skin(s, v, h, hurt=False):
    """A place h above the skin of the car."""
    f = lambda a, b: flank(a, b, hurt)
    return Vector(f(s, v)) + facing(f, s, v) * h


def frame(ring, most):
    """A closed line with more points, the other way round: for a trim that runs around something on the car's skin."""
    return fine([*ring, ring[0]], most)[:-1][::-1]


# ---------- the shell ----------

ARCH = 370, 392, 301                    # half the length of a wheel's opening, its height, and the height of its middle


def wing(p, end, side):
    """A wing from the door to the lamps. The lower part goes around the corner, and the top is a piece of its own that is
    sewn on. The opening for the wheel is cut wider than it looks: the bead covers its edge."""
    hurt = end > 0 and side == 'left'
    first, axle = (882, 1427) if end > 0 else (1123, 1554)
    last = along(673)
    us = [*np.linspace(first, SIDE, 15 if end > 0 else 12), *(SIDE + 20.5 * k for k in range(1, 8)), SIDE + 200, last]
    if hurt:
        us = sorted([u for u in us if abs(u - DENT) > 185] + [DENT + k * w for w in (0, 9, 23, 42, 66, 94, 124, 158) for k in ((1, -1) if w else (1,))])
    a, b, low = ARCH[0] + 14, ARCH[1] + 14, ARCH[2]
    lean = asin((ROWS[0] - low) / b)
    opening = [(axle - a * cos(t), low + b * sin(t)) for t in (lean + (pi - 2 * lean) * k / 30 for k in range(31))]
    room = [(along(803 + 82 * sin(pi * k / 12)), 594 - 82 * cos(pi * k / 12)) for k in range(13)] if end > 0 else []      # behind the lamps
    # Rows that lie close together make thin triangles, and these spoil the light in the dent and beside the wheel. So the net
    # opens up where the pressed line ends: rows(u) tells how high its lines are there.
    rows = lambda u: np.array(ROWS) + np.subtract(LOOSE, ROWS) * step(u, *((1190, 1400) if end > 0 else (1330, 1500)))
    side_of = lambda u, v: flank(end * u, float(np.interp(v, ROWS, rows(u))), hurt)
    spot = lambda u, z: (u, float(np.interp(height(u, z), rows(u), ROWS)))
    ring = meet([(first, ROWS[0]), *(spot(u, z) for u, z in opening), (last, ROWS[0]), *((last, z) for _, z in room[:1]), *(spot(u, z) for u, z in room),
                 *(spot(last, z) for _, z in room[-1:]), (last, TOP), (first, TOP)], us, ROWS)
    flap = [(1925 + u, 652 + v) for u, v in oblong(150, 128, 22, 3)] if end < 0 and side == 'left' else []
    skins = skin(side_of, ring, us, ROWS, [[(u, float(np.interp(v, rows(u), ROWS))) for u, v in flap]] if flap else (), back=end < 0)
    edge = [flank(end * u, TOP, hurt) for u, v in reversed(ring) if v == TOP]
    xs, ys = [673, 705, 745, 785, 825, 864], [*(u for u in us if u < 2100), 2132, 2162, 2184, 2201]
    ring = [(673, first), *((x, first) for x in xs[1:-1]), *((x, abs(y)) for x, y, _ in edge), *((673, y) for y in reversed(ys[1:-1]))]
    bm = weld(skins, skin(lambda x, u: (x, end * u, deck(x, end * u, hurt)), ring, xs, ys, back=end < 0))
    hem(bm, 5, lambda q: 30 if abs(q.y) < first + 3 else 7 if abs(q.y) > 1840 and abs(q.z - 645) < 75 and abs(q.x) > 850 else 22,
        lambda q: ((abs(q.y) - axle) / a) ** 2 + ((q.z - low) / b) ** 2 < 1.03 or end > 0 and q.y > 2240 and abs(q.z - 594) < 84)
    p.add(bm, paint=PINK)
    if flap:                                                # the lid over the filler cap, with a hollow to open it by
        inside = [tuple(q) for q in grow(flap, -12.5)]
        us, vs = [1850 + 15 * k for k in range(11)], [588 + 16 * k for k in range(9)]
        bm = skin(lambda u, v: flank(-u, v, dip=5 * step(hypot(u - 1981, v - 652), 17, 4)), meet(inside, us, vs), us, vs, rim=8, back=True)
        hem(bm, 3, 4)
        p.add(bm, paint=PINK)
        p.sheet([[flank(-u, v, dip=11) for u in (2006, 1925, 1844)] for v in (582, 652, 722)], INK)

    # The bead around the wheel, and the dark house behind it. Both end where the wing ends.
    f = lambda s, v: flank(s, v, hurt)
    a, b, _ = ARCH
    turns = lambda more: [pi + more - (pi + 2 * more) * k / 32 for k in range(33)]
    spots = [(end * axle + a * cos(t), height(axle, low + b * sin(t))) for t in turns(.036)]
    path, look = [Vector(f(*q)) for q in spots], [facing(f, *q) for q in spots]
    path = [path[0] + (path[0] - path[1]).normalized() * 4, *path, path[-1] + (path[-1] - path[-2]).normalized() * 4]
    bead, stop = [(0, -30), (0, -2), (3, 5), (9, 7), (16, 4.6), (24, -5)], [(1, -30), (2, -8), (5, -4), (9, -3), (15, -4), (22, -9)]
    look, cuts = [look[0], *look, look[-1]], [stop, *[bead] * 33, stop]
    strip(p, path, look, cuts, PINK)
    for ring in rings_of(path, look, cuts)[::34]:
        flat(p, ring, (0, 0, -1), PINK)
    house = [Vector((686, end * axle + (a + 3) * cos(t), low + (b + 3) * sin(t))) for t in turns(.0236)]
    edge = [Vector((flank(q.y, height(axle, q.z), hurt)[0] - 25, q.y, q.z)) for q in house]
    p.sheet([house, edge], INK)
    flat(p, house, (1, 0, 0), INK)
    # Dark plates close the wing below, in front of the wheel and behind it. They start where the house ends.
    half, z = abs(house[0].y - end * axle), house[0].z
    for one, two in ((first - 40, axle - half), (axle + half, along(690))):
        far = [plan(end * (one + (two - one) * k / 8)) for k in range(9)]
        far = [(x - 47.5 * nx, y - 47.5 * ny * (abs(y) > 1950), z) for x, y, nx, ny in far]
        flat(p, [*far, (686, far[-1][1], z), (686, far[0][1], z)], (0, 0, -1), INK)


def lid(p, end):
    """The hood, or the lid of the trunk: crowned, and rolled over in front into a lip that a hand can take. Below, it has a
    pressed frame, two ribs and a soft mat."""
    p.moving = 'hood' if end > 0 else 'trunk'
    first, nose = (1052, 2217) if end > 0 else (1605, 2220)
    xs = [-x for x in reversed(ACROSS[end][1:])] + ACROSS[end]
    ys = [*np.linspace(first, nose, 10 if end > 0 else 7), *(nose + 90 * k for k in (.14, .29, .44, .59, .74, .88, 1))]

    def face(x, q):
        start = nose - 10 * (x / 660) ** 2
        if q <= nose:
            y = first + (q - first) * (start - first) / (nose - first)
            return x, end * y, deck(x, end * y)
        top, front = deck(x, end * start), start + 62
        slope = (deck(x, end * (start + 4)) - deck(x, end * (start - 4))) / 8
        q = bend(Vector((start, top)), Vector((start + 32, top + 32 * slope)), Vector((front, 757 + (top - 757) * .52)), Vector((front, 757)), (q - nose) / 90)
        return x, end * q.x, q.y

    def under(x, q, h=0.0):
        """A place h below the skin."""
        return Vector(face(x, q)) - facing(face, x, q) * h * end
    ring = meet(soft([(xs[0], ys[0]), (xs[-1], ys[0]), (xs[-1], ys[-1]), (xs[0], ys[-1])], 14, 3, closed=True), xs, ys)
    bm = skin(face, ring, xs, ys, back=end < 0)
    hem(bm, 5, 13)
    # Inside, a second sheet with a pressed border. It is sewn to the rolled edge of the first one, and it stays even where
    # the hood is raised.
    us, vs = [-665, -480, -356, -302, 0, 302, 356, 480, 665], [first - 6, *np.linspace(first + 60, nose - 60, 4), nose + 8, nose + 30, nose + 52, nose + 72, nose + 96]
    inside = lambda x, q: under(x, q, 18 + (5 + raised(x, end)) * step(min(660 - abs(x), q - first, nose + 92 - q), 4, 16))
    p.add(weld(bm, skin(inside, [tuple(q) for q in grow(ring, 5)], us, vs, rim=18, back=end > 0), 5), paint=PINK)
    vs = [first + 70 + (nose - first - 150) * k / 5 for k in range(6)]
    for x in (-526, 526):
        moulding(p, [under(x, q, 22) for q in vs], (0, 0, -1), 50, 11, PINK)
    a, b = vs[0] + 12, vs[-1] - 14
    us, vs = [-478, -472, -460, -356, -302, 0, 302, 356, 460, 472, 478], [a, a + 5, a + 16, a + (b - a) / 3, b - (b - a) / 3, b - 16, b - 5, b]
    mat = lambda x, q: 21 + raised(x, end) + 16 * step(min(478 - abs(x), q - a, b - q), 0, 17)
    p.sheet([[under(x, q, mat(x, q)) for x in us] for q in (vs[::-1] if end > 0 else vs)], (BAY, 'denim'))      # it is seen from below
    for x in (-526, 526):                                   # the hinges, and the loop that the lock takes hold of
        p.tube([(x - 58, end * (first - 7), 861), (x + 58, end * (first - 7), 861)], 5, METAL, 8)
        p.box(under(x, first + 44, 26), (108, 66, 6), 0, METAL)
        for k in (-34, 34):
            bolt(p, under(x + k, first + 50, 28.5), 8, METAL, turned(x=180))
    high, y = deck(0, end * 2194) - 18, end * 2194
    p.tube(soft([(-17, y, high), (-17, y, 746), (17, y, 746), (17, y, high)], 12, 2), 4.5, METAL, 6, caps=False)


def ends(p, end):
    """The painted sheet between the wings, the strips that the hood and the trunk lid close on, and the panel under the glass."""
    p.moving = ''

    def half(side):
        us = np.linspace(along(664) + 5, along(0), 5)
        for vs in ([291, 330, 400, 509], [700.5, 720, 740, 762, 774]) if end > 0 else ([291, 330, 400, 640, 740, 762, 774],):      # the grille and the bowls of the lamps sit in between
            ring = meet([(us[0], vs[0]), (us[-1], vs[0]), (us[-1], vs[-1]), (us[0], vs[-1])], us, vs)
            bm = skin(lambda u, v: flank(end * u, v), ring, us, vs, back=end < 0)
            hem(bm, 5, lambda q: 56 if q.z > 700 else 22, lambda q: q.x < .5 or end > 0 and 500 < q.z < 690)
            p.add(bm, paint=PINK)
        rows = [[(*flank(end * u, 762, dip=7)[:2], z) for u in us] for z in (725, 756.5)]      # a dark wall in the gap under the lip of the lid
        p.sheet(rows if end > 0 else rows[::-1], INK)
        low, high = (291, 306, 322, 345, 366, 395, 425, 509), (700, 742, 762, EDGE, 791, 807, 825)
        for vs in (low, high) if end > 0 else ((*low, 600, *high),):          # nobody looks through the seam. In front the bowl of a lamp stands in its middle
            rows = [[flank(end * u, v, dip=11) for u in (along(684), along(652))] for v in vs]
            p.sheet(rows if end > 0 else rows[::-1], INK)
        p.box((656, end * 2212, 712), (36, 44, 78), 4, PINK, steps=1)
        ys = np.linspace(1036, 2210, 6) if end > 0 else np.linspace(-2210, -1590, 4)
        p.sheet([[(x, y, deck(668, y) - z) for x, z in ((640, 130), (641, 46), (643, 38), (649, 34))] for y in ys], PINK)
        p.sheet([[(x, y, deck(668, y) - z) for x, z in ((649, 34), (671, 34), (675, 14))] for y in ys], INK)      # the gap beside the lid
        p.tube([(655, y, deck(668, y) - 29) for y in ys], 5, RUBBER, 6)
    both(p, half)
    xs = [*(-x for x in reversed(ACROSS[end][1:])), *ACROSS[end]]
    xs[:1], xs[-1:] = [-669.5, -668.5, -664], [664, 668.5, 669.5]
    drop = [14, 2.5, *[0] * (len(xs) - 4), 2.5, 14]
    if end > 0:                                             # the trough that the wipers stand in
        p.sheet([[(x, y, z if z else deck(x, 1036) - 9) for x in xs] for y, z in ((990, 847), (1004, 843), (1012, 845), (1019, 0))], INK)
        p.sheet([[(x, y, deck(x, 1036) - z - d if z < 9.5 else 824) for x, d in zip(xs, drop)] for y, z in ((1019, 9), (1021, 2.4), (1025, 0), (1028.6, 1.2), (1030, 5), (1030, 30))], PINK)
    else:
        p.sheet([[(x, y, deck(x, y) - z - d) for x, d in zip(xs, drop)] for y, z in ((-1592, 30), (-1592, 5), (-1590.6, 1.2), (-1587, 0), (-1526, 0))], PINK)


# ---------- windows, posts and roof ----------

LEAN = sin(.3476), cos(.3476)           # the side windows lean in by 20 degrees


def pane(y, h, out=0.0):
    """A place in the plane of the side windows: h up along the glass from the foot of it. The glass is a little barrelled."""
    out += 9 * (1 - ((h - 218) / 218) ** 2)
    return Vector((846 - h * LEAN[0] + out * LEAN[1], y, 854 + h * LEAN[1] + out * LEAN[0]))


SHIELD = {1: (Vector((0, 1009, 846)), Vector((0, 497, 1292))), -1: (Vector((0, -1559, 846)), Vector((0, -1032, 1292)))}


def shield(end, x, h, out=0.0):
    """A place in the plane of the windscreen or the rear window. It is flat where the wipers go, and wraps around a little at its ends."""
    foot, top = SHIELD[end]
    up = (top - foot).normalized()
    look = Vector((0, up.z * end, -up.y * end))
    return foot + up * h + look * (out - 16 * max((abs(x) - 600) / 240, 0) ** 2) + Vector((x, 0, 0))


@lru_cache(None)
def ground(x, y):
    """The height of the car's skin under a place on the top or on the shoulder."""
    if x <= plan(y)[0] - DEEP(abs(y)):
        return deck(x, y)
    last = flank(y, TOP)
    for k in range(1, 50):
        q = flank(y, TOP - 2 * k)
        if q[0] >= x:
            return last[2] + (q[2] - last[2]) * (x - last[0]) / max(q[0] - last[0], 1e-6)
        last = q
    return last[2]


def post(p, front, back, door, r=15):
    """A post of the roof. front and back: its two edges in the plane of the side window, as functions of the height along
    the glass. Its foot runs out into the body in a soft hollow, but not on the side of the door (1: in front, -1: behind),
    where a gap has to stay."""
    low, high, rows = -26, 22, []
    for h, t in [((14 + t) / LEAN[1], t) for t in (-1, 0, 1, 3.5, 8.5, 17, 32)] + [(h, None) for h in (140, 290, 450)]:
        w = 0 if t is None else 40 if t < 0 else 28 - sqrt(28 ** 2 - (28 - min(t, 28)) ** 2)
        a, b, ring = back(h), front(h), []
        for y, o in [((a + b) / 2 + u, (low + high) / 2 + v) for u, v in oblong(b - a, high - low, r, 3)]:
            k = 2 * (y - a) / (b - a) - 1
            flare = w * min((1 - k * door) / .6, 1)
            q = pane(y + flare * k, h, o + flare * .5 * (2 * (o - low) / (high - low) - 1))
            if t is not None:
                q.z += (ground(round(q.x, 1), round(q.y, 1)) + t - q.z) * (1 - step(t, 13, 32))
            ring.append(q)
        rows.append(ring)
    p.loft(rows, PINK)


def roof(p):
    """The roof: one long arch from the windscreen to the rear window, rolled into a gutter all around. Cloth is under it."""
    p.moving = ''
    x, y, mid, rows = 728, 805, -257, []
    for i, j, z in ((40, 40, 1271), (13, 13, 1271.5), (4, 4, 1276), (0, 0, 1284), (0, 0, 1291), (3, 5, 1302), (10, 20, 1316), (24, 47, 1332), (48, 92, 1349), (88, 160, 1366),
                    (150, 255, 1382), (240, 380, 1395), (360, 520, 1403.5), (520, 670, 1407)):
        rows.append([(a, mid + b, z) for a, b in oblong(2 * (x - i), 2 * (y - j), 58 + min(j, 240) * .5, 7)])
    p.loft(rows, PINK)
    # A bright rail catches the rain over the doors. It turns in a little around the corners of the roof.
    line = [(a, b) for a, b in oblong(2 * x, 2 * y, 58, 7) if a > x - 34]
    line = sorted(line, key=lambda q: q[1])
    line = fine(line, 420)

    def half(side):
        path = [(a, mid + b, 1279) for a, b in line]
        look = [Vector((1, 0, 0)) if abs(b) < y - 57 else Vector((a - x + 58, b - (y - 58) * (1 if b > 0 else -1), 0)).normalized() for a, b in line]
        strip(p, path, look, [(-6, -3), (-6, 7), (-5, 9.5), (-2.5, 9.5), (-1.5, 6), (3.5, 5), (5.5, 2.5), (5.5, -3)], CHROME)
    both(p, half)
    cloth = ('#EFD9CE', 'linen')
    p.slab((0, mid, 1270), oblong(1394, 1548, 40, 3), 5, 0, cloth)
    for y in (-820, -480, -140, 200):
        strip(p, [(-692, y, 1267.5), (692, y, 1267.5)], (0, 0, -1), [(-3.5, 0), (-1.5, 2), (1.5, 2), (3.5, 0)], cloth)


def windows(p):
    """The posts, the windscreen and the rear window. Each window lies in a rubber seal with a thin bright strip in it."""
    p.moving = ''

    def half(side):
        # A post a little ahead of the windscreen, and the broad one behind the rear door.
        post(p, lambda h: 1016 - (h * LEAN[1] + 8) * 512 / 446, lambda h: 890 - h * 1.0366, -1)
        post(p, lambda h: -1111 + h * .4634, lambda h: -1581 + (h * LEAN[1] + 8) * 527 / 446, 1, 22)
        # The dark one between the doors shows between their frames, and is broader inside.
        cut = [(-50, -36), (50, -36), (50, -26), (26, -23), (26, 7), (24, 9), (-24, 9), (-26, 7), (-26, -23), (-50, -26)]
        p.loft([[pane(-162 + y, h, o) for y, o in cut] for h in (-16, 120, 230, 340, 447)], INK)
    both(p, half)
    wide = lambda h: 808 - .2077 * h
    for end in (1, -1):
        grid = [[shield(end, x * (wide(h) + 5) / 813, h) for x in (-813, -750, -680, -600, 0, 600, 680, 750, 813)] for h in (32, 330, 636)]
        p.sheet(grid if end < 0 else [row[::-1] for row in grid], GLASS)      # one skin: car_glass_dirt.gdshader shows it from both sides
        ring = soft([(-wide(37), 37), (wide(37), 37), (wide(630), 630), (-wide(630), 630)], [52, 52, 62, 62], 4, closed=True)
        ring = fine([*ring, ring[0]], 420)[:-1][::end]      # as someone walks along it, the frame is on the left
        path = [shield(end, x, h) for x, h in ring]
        look = [(shield(end, x, h, 5) - q).normalized() for (x, h), q in zip(ring, path)]
        cuts = []
        for i, (_, h) in enumerate(ring):
            x, z = (Vector(ring[(i + 1) % len(ring)]) - Vector(ring[i - 1])).normalized()
            w = 12 + 26 * z * z + (50 if h > 300 else 18) * x * x
            cuts.append([(12, 1), (w, 1 - 14 * step(h, 170, 60)), (w, -34), (12, -34)])
        p.loft(rings_of(path, look, cuts, True), PINK, closed=True)
        p.loft(rings_of(path, look, [(-9, 4), (-4, 7.5), (12, 7.5), (19, 4), (19, -17), (12, -21), (-4, -19), (-9, -14)], True), RUBBER, closed=True)
        moulding(p, path, look, 8, 3.6, CHROME, closed=True, at=(4, 7))


# ---------- doors ----------

HINGES = 480, 690
GLASSES = {1: ((-105, 0), (845, 0), (420, 410), (-100, 410)), -1: ((-1077, 0), (-219, 0), (-219, 410), (-887, 410))}       # foot of the back and of the front, top of the front and of the back


def door(p, end, side):
    """A door: its outer skin, the edges that go in under a step, and the inside."""
    p.moving = f"door {'front' if end > 0 else 'rear'} {side}"
    a, b = (-171, 863) if end > 0 else (-1105, -189)
    grip = 6.5 if end > 0 else -974.5

    def face(s, v):                                         # a hollow behind the handle, for the fingers
        return flank(s, v, dip=17 * step(hypot((s - grip) / 92, (v - 724) / 34), 1.1, .25))
    us, vs = np.linspace(a, b, 11 if end > 0 else 10), [373, *ROWS[3:]]
    ring = meet(soft([(a, vs[0]), (b, vs[0]), (b, TOP), (a, TOP)], [22, 22, 3, 3], 4, closed=True), us, vs)
    hollow = [[(grip + 92 * k * cos(tau * i / n), 724 + 34 * k * sin(tau * i / n)) for i in range(n)] for k, n in ((1.12, 24), (.84, 24), (.58, 16), (.3, 10))]
    bm = skin(face, ring, us, vs, rows=hollow)
    line, = hem(bm, 5, 3)

    # The edge goes in, steps back behind its lip, and goes on to the inside. Beside the middle post it steps back all the
    # way up. At the other edge the window's frame needs a foot, so there the step ends below it.
    at = [v.co.copy() for v in line]
    y0, y1, z0, z1 = (f(q[i] for q in at) for i in (1, 2) for f in (min, max))

    def nest(q, left, right, low, high, r):
        spot = []
        for w, a, b, i, j, s in ((q.y, y0, y1, left, right, r), (q.z, z0, z1, low, high, 27)):     # its upper corners are square
            core = min(max(w, a + 27), b - 27)
            spot.append(a + i + r + (core - a - 27) / (b - a - 54) * (b - a - i - j - r - s) + (w - core) * (r if w < core else s) / 27)
        return spot
    for x, i, high, r in ((918, 0, 0, 27), (916, 26, 0, 20), (838, 26, 0, 20), (832.4, 28.2, 2.2, 18), (830, 34, 8, 16), (830, 62, 36, 10), (846, 68, 42, 8)):
        places = []                                         # x, how far in, how far down from the top, and how round the corners are
        for q in at:
            fade = min(i, 26) * step(q.z, 700, 850)
            y, z = nest(q, i - fade * (end < 0), i - fade * (end > 0), i, high, r)
            places.append((min(x, q.x - (4 if i == 0 else 6 if x > 900 else 12)), y, z))
        if x == 838:                                        # straight edges need no points from here on
            line, stay = fewer(bm, line, places)
            at = [at[k] for k in stay]
        else:
            line = carry(bm, line, places)
    bm.faces.new(line)
    p.add(bm, paint=PINK)
    seal = []
    for q in at:                                            # soft rubber all around, in the groove that the edge makes
        spot = Vector((833, *nest(q, 48, 48, 48, 22, 13)))
        if not seal or (spot - seal[-1]).length > 4:
            seal.append(spot)
    p.tube(seal, 6, BLACK, 7, ref=(1, 0, 0), closed=True)
    window(p, end)

    # A bright strip runs under the windows, with a rubber lip between it and the glass, and another one inside.
    ys = [a + 11 + (b - a - 22) * k / 3 for k in range(4)]
    moulding(p, [(plan(y)[0] - DEEP(abs(y)), y, 868) for y in ys], (0, 0, 1), 12, 5, BRIGHT, foot=-1.7)
    line = sash(end)
    lip = [(6, -7), (6.5, 3), (12, 5), (18, 2), (20, -8)]
    low, high = (a + 27, b - 3) if end > 0 else (a + 3, b - 27)      # not over the step in the edge
    strip(p, [(863, low, 866), (863, high, 866)], (0, 0, 1), lip, BLACK)
    for y, look in ((low, -1), (high, 1)):
        flat(p, [(863 - i, y, 866 + k) for i, k in lip], (0, look, 0), BLACK)
    strip(p, [(863, line[0][0] - 10, 866), (863, line[-1][0] + 10, 866)], (0, 0, 1), [(21, -4), (22.5, 2.5), (28, 4), (33, 2), (35.5, -4), (35.5, -14), (32, -15)], BLACK)
    # The catch in its back edge.
    back = y0 + 26
    p.box((880, back - 1, 640), (54, 3, 88), 0, METAL)
    p.box((890, back - 1.6, 640), (22, 4, 46), 0, DARK)
    for z in (608, 672):
        bolt(p, (866, back - 2.4, z), 6.5, METAL, turned(x=90))
    for z in HINGES:                                        # its half of the hinges, and the slot that the strap goes into
        p.box((872, y1 - 25.4, z), (50, 1.6, 54), 0, METAL)
        for k in (-15, 15):
            bolt(p, (856, y1 - 24.8, z + k), 4, METAL, turned(x=-90))
    p.box((878, y1 - 25.6, 610), (60 if end > 0 else 44, 1.4, 30), 0, DARK)
    # A dark strip on both its edges, for who looks into the gap from the side. Over the shoulder it goes in as well, but stays outside of the post.
    for s, y, deep, over in ((b, y1 + .5, 25, 20 if end > 0 else 12), (a, y0 - .5, 11, 11)):
        rows = [(on_skin(s, v, -3.2), on_skin(s, v, -6)) for v in (402, *SEAM[1:-1])]
        flat(p, [*((q.x, y, q.z) for q, _ in rows), *((min(max(w.x - deep, 918.5 if w.z < 770 else min(918.5, w.x - over)), w.x), y, w.z) for _, w in rows[::-1])], (0, y - (y0 + y1) / 2, 0), DARK)
    if end > 0:                                             # its lock, and the plate that the mirror stands on
        p.turn((plan(-112)[0] - 4, -112, 712), [(12, 0), (12, 5), (10, 7), (8, 7), (7, 5.5), (0, 5.5)], BRIGHT, X, 14)
        p.box((plan(-112)[0] + 1.4, -112, 712), (2, 2.2, 8), 0, DARK)
        sail = soft([(640, 3), (838, 3), (640, 194)], [6, 6, 10], 3, closed=True)
        p.loft([[pane(y, h, out) for y, h in grow(sail, -d)] for d, out in ((0, -4), (0, 7.5), (1.2, 9.5), (4, 10.5))], PINK)
        p.slab(pane(681, 24, 13), oblong(54, 96, 26, 4), 9, 3.5, PINK, turned(y=70), steps=2)


def sash(end):
    """The line of a door's window: up at the back, forwards, and down again."""
    a, b, c, d = GLASSES[end]
    line = soft([a, d, c, b], [0, 26, 46 if end > 0 else 26, 0], 4)
    line[0], line[-1] = [tuple(q + (w - q) * 9 / 410 for q, w in zip(*two)) for two in ((a, d), (b, c))]
    return fine(line, 150)


def window(p, end):
    """The upper half of a door: a steel frame around the glass, a bright strip, and the rubber that holds the pane."""
    a, b, c, d = GLASSES[end]
    line = sash(end)
    path, look = [pane(*q) for q in line], [facing(pane, *q) for q in line]
    feet = [[pane(line[i][0], -14)] for i in (0, -1)]       # it stands in the door on two straight feet
    p.loft(rings_of([*feet[0], *path, *feet[1]], [look[0], *look, look[-1]], [(8, -19), (26, -19), (27, -17), (27, 9), (25, 14), (20.5, 16), (14.5, 16), (10, 14), (8, 9)]), PINK)
    p.loft(rings_of(path, look, [(9, -7), (9, 5), (-4, 7), (-9, 4), (-9, -4), (-4, -7)]), BLACK)
    moulding(p, path, look, 7, 6.5, BRIGHT, at=(6, 6), ends=False)
    side = lambda foot, top, h: foot[0] + (top[0] - foot[0]) * h / 410
    p.sheet([[pane(side(a, d, h) + (side(b, c, h) - side(a, d, h)) * k / 3, h) for k in range(4)] for h in (2, 110, 215, 320, 407)], GLASS)


def openings(p):
    """What the doors close on: the posts between them, the sill, and a rubber lip all around."""
    p.moving = ''

    def pillar(levels, r, paint=PINK):                      # levels: height, back, front, inside, outside
        p.loft([[((e + o) / 2 + x, (c + d) / 2 + y, z) for x, y in oblong(o - e, d - c, r, 2)] for z, c, d, e, o in levels], paint)

    def half(side):
        pillar([(350, 849, 1000, 795, 908), (705, 849, 1000, 795, 908), (775, 859, 1000, 795, 908), (820, 869, 1000, 795, 900), (850, 875, 1000, 795, 878), (861, 877, 1000, 795, 850)], 9)
        pillar([(340, -1178, -1092, 680, 912), (705, -1178, -1092, 680, 914), (775, -1178, -1102, 680, 914), (820, -1178, -1112, 680, 900), (850, -1178, -1118, 680, 878), (861, -1178, -1119, 680, 850)], 9)
        pillar([(350, -226, -132, 800, 900), (372, -226, -132, 800, 900), (396, -204, -156, 800, 900), (740, -204, -156, 800, 900)], 8)
        pillar([(740, -204, -156, 800, 900), (780, -204, -156, 800, 900), (810, -204, -156, 800, 894), (825, -204, -156, 800, 884), (835, -204, -156, 800, 868)], 8, INK)
        p.box((806, -172, 569.5), (34, 104, 545), 7, PINK, steps=2)      # it ends inside the foot of the dark post, and does not come out through it
        rings = []
        for y in (-1117, -600, 0, 500, 876):
            x = lambda z: HALF(abs(y)) - TUCK(z)
            rings.append([(a, y, z) for a, z in [(792, 288), (x(291) - 12, 287), (x(291) - 3, 289), (x(296), 296), (x(315), 315), (x(335), 335), (x(350), 350), (x(357) - 1.5, 357),
                                                  (x(361) - 8, 361), (908, 361), (904, 365), (900, 385), (893, 390), (792, 390)]])
        p.loft(rings, PINK)
        for line in ([(860, 725), (848, 712), (848, 390.5), (-156, 390.5), (-156, 815)],
                     [(-204, 800), (-204, 390.5), (-1090, 390.5), (-1090, 712), (-1102, 725)]):
            p.tube([(894, y, z) for y, z in soft(line, 16, 2)], 5, RUBBER, 5, ref=(1, 0, 0))
        # The hinges, and the strap that stops an open door. The pins stand just outside the way of the door's front lip, which
        # swings in around the line that the room gives.
        for x, y, reach in ((904, 849, 67), (894, -204, 54)):
            for z in HINGES:
                hinge(p, (x, y, z), STEEL)
            p.box((x, y - reach / 2, 610), (4, reach, 22), 0, STEEL)
            p.box((x - 6, y - .6, 610), (18, 3, 40), 0, STEEL)
        # Rubber in the gaps between the panels, and on the edges beside them. From outside every shut line is one even dark
        # line. The rolled edges stand out 5 mm further than the outlines. None of this is where a door swings through.
        for one, two, out in ((876.4, 884, -3.2), (869.5, 882, -34), (-182, -173, -34), (-1122.5, -1115.5, -3.2)):
            back = lambda v: out - (6 if one == -182 and 640 < v < 830 else 0)      # the rear door swings in close past the one in the middle
            rows = [[on_skin(s, v, h) for s, h in ((one, back(v)), (two, back(v)), (two, -46), (one, -46))] for v in SEAM[:-1]]
            p.loft(rows, INK)
        for one, two, levels in ((868.5, 884, ((365, 909), (775, 909), (820, 901), (850, 879))), (-1122.5, -1113, ((365, 913), (705, 915), (775, 915)))):
            p.loft([[(x, one, z), (x, two, z), (x - 6, two, z), (x - 6, one, z)] for z, x in levels], INK)      # and on the posts behind them
        ys = np.linspace(-1112, 870, 9)
        p.loft([[(908, y, 360), (HALF(abs(y)) - TUCK(367) - 5, y, 360), (HALF(abs(y)) - TUCK(367) - 5, y, 367), (908, y, 367)] for y in ys], INK)
        # A bright strip along the sill, from wheel to wheel.
        ys = np.linspace(-1147, 1018, 10)
        moulding(p, [flank(y, 331) for y in ys], [facing(flank, y, 331) for y in ys], 17, 6, CHROME)
        for y in (-155, -1091):                             # the loops that the locks take hold of
            p.box((880, y, 640), (46, 4, 62), 0, STEEL)
            p.tube(soft([(880, y, 654), (880, y + 17, 654), (880, y + 17, 626), (880, y, 626)], 6, 2), 3.6, STEEL, 6, caps=False)
    both(p, half)


# ---------- front and back ----------


def face(p):
    """The front: four round lamps and a grille with real bars, all in one bright frame."""
    p.moving = ''
    y, z = 2268, 594
    ring = oblong(2 * 896, 2 * 98, 97.5, 16)
    lamps = -798, -603, 603, 798
    p.slab((0, y - 22, z), ring, 44, 0, INK, turned(x=-90), holes=[[(x + 80.5 * cos(tau * k / 32), 80.5 * sin(tau * k / 32)) for k in range(32)] for x in lamps])
    path = [(a, y, z + b) for a, b in fine([*ring, ring[0]], 900)[:-1]]
    strip(p, path, (0, 1, 0), [(-10, -2), (-9.5, 9), (-4, 16), (3, 16), (8.5, 10), (10, 2), (10, -90)], CHROME, closed=True)
    for i in range(-8, 9):                                  # the bars
        moulding(p, [(i * 55, y, z - 97), (i * 55, y, z + 97)], (0, 1, 0), 21, 13, STEEL, ends=False)
    moulding(p, [(-516, y + 5, 586), (516, y + 5, 586)], (0, 1, 0), 25, 20, CHROME)
    for x in lamps:
        round_lamp(p, (x, y, z), 80.6, 'head lights')
    p.moving = ''

    def half(side):                                         # the amber lamps in the sides
        hurt = side == 'left'
        us, vs = [1945.5, 1947, 1951, *(1957 + 7.6 * k for k in range(16)), 2077, 2081, 2082.5], [519.5, 521, 525, 533, 573, 581, 585, 586.5]
        lens(p, lambda u, v, h: on_skin(u, v, h - 1.5, hurt), us, vs, 8, AMBER, lambda u, v: (0, 2.2, 2.2)[int(round((u - 1957) / 7.6)) % 3] if 1955 < u < 2073 else 0)
        ring = frame(soft([(1942, 516), (2086, 516), (2086, 590), (1942, 590)], 9, 2, closed=True), 150)
        moulding(p, [on_skin(u, v, 0, hurt) for u, v in ring], [facing(lambda a, b: flank(a, b, hurt), u, v) for u, v in ring], 8, 5, CHROME, closed=True)
    both(p, half)


def tail(p):
    """The back: two lamps that go around the corner, the plate in its frame, a lock and the exhaust."""
    def half(side):
        s0, s1 = -along(702), -(SIDE + 66)
        us = [s0, s0 + 1.5, s0 + 5, s0 + 12, s0 + 60, s1 - 60, s1 - 34, s1 - 12, s1 - 5, s1 - 1.5, s1]
        low, tall = 490, 200
        vs = [low, low + 1.5, low + 5, *(low + 11 + 178 / 15 * k for k in range(16)), low + tall - 5, low + tall - 1.5, low + tall]
        p.moving = 'tail lights'
        lens(p, lambda u, v, h: on_skin(u, height(u, v), h - 1.5), us, vs, 13, RED, lambda u, v: (0, 5, 5)[int(round((v - low - 11) * 15 / 178)) % 3])
        p.moving = ''
        ring = [(u, height(u, v)) for u, v in frame(soft([(s0 - 5, low - 5), (s1 + 5, low - 5), (s1 + 5, low + tall + 5), (s0 - 5, low + tall + 5)], 12, 2, closed=True), 60)]
        moulding(p, [on_skin(u, v, 0) for u, v in ring], [facing(flank, u, v) for u, v in ring], 13, 10, CHROME, closed=True)
    both(p, half)
    p.moving = ''
    y, z = -2262, 559
    ring = soft([(-190, -84), (190, -84), (190, 84), (-190, 84)], 12, 3, closed=True)[::-1]
    strip(p, [(x, y, z + h) for x, h in ring], (0, -1, 0), [(-9, 16), (-8.5, 26), (-4.5, 30), (2, 30), (5, 26), (6, 18), (6, -6)], CHROME, closed=True)
    p.slab((0, y - 25.5, z), oblong(366, 156, 9, 2), 3, 0, '#F4CC78', turned(x=90))
    for x in (-125, 125):
        for h in (-62, 62):
            bolt(p, (x, y - 27, z + h), 7, CHROME, turned(x=90))
    p.turn((0, y, 690), [(17, -3), (17, 5), (14, 8), (11, 8), (10, 6), (0, 6)], CHROME, turned(x=90), 18)
    p.box((0, y - 7, 690), (2.6, 3, 12), 0, INK)


def bumpers(p):
    """Wrapped around the car's corners, on two steel brackets each."""
    p.moving = ''
    line = curve([(962, 1996), (963, 2010), (964, 2050), (962, 2120), (956, 2180), (944, 2235), (924, 2284), (894, 2321), (850, 2345), (780, 2357), (620, 2362)], 2)
    line.append((0, 2366))
    for end in (1, -1):
        bumper(p, end, line, 342, guards=551)


def wheels(p):
    for y in (1427, -1554):
        for sign in (1, -1):
            wheel(p, Vector((sign * 819, y, 322)), sign)


# ---------- under the hood, in the trunk and below ----------

def bays(p):
    p.moving = ''
    # The hood: a firewall, the wall behind the grille, dark sides and a dark floor.
    p.box((0, 954, 584), (1676, 172, 508), 8, PINK, steps=1)
    p.box((0, 858, 584), (1586, 20, 512), 7, CARPET, steps=2)      # before it a dark panel, for who looks in past the open door
    for x in (-748, 748):
        for z in (500, 756):
            bolt(p, (x, 847.8, z), 9, CHROME, turned(x=90))
    p.box((0, 2196, 589), (1328, 40, 386), 8, PINK, steps=1)
    p.box((0, 2190, 782), (52, 22, 3), 0, INK)
    flat(p, [(-646, 1038, 413), (646, 1038, 413), (646, 2178, 413), (-646, 2178, 413)], (0, 0, 1), BAY)
    # The trunk: carpet all around, and a wall behind the seat.
    p.box((0, -1356, 595), (1364, 472, 513), 8, PINK, steps=1)
    p.box((0, -2196, 630), (1328, 40, 304), 8, PINK, steps=1)
    p.box((0, -2190, 782), (52, 22, 3), 0, INK)
    flat(p, [(-646, -2180, 473), (646, -2180, 473), (646, -1590, 473), (-646, -1590, 473)], (0, 0, 1), CARPET)

    def half(side):
        for one, two, low, high, paint in ((1038, 2180, 413, 735, BAY), (-2180, -1590, 473, 735, CARPET)):
            flat(p, [(644, one, low), (644, two, low), (644, two, high), (644, one, high)], (-1, 0, 0), paint)
    both(p, half)
    # The floor under the whole car goes in at the wheels.
    ring = [(760, 2190), (760, 1816), (688, 1808), (688, 1046), (800, 1040), (800, -1165), (688, -1172), (688, -1935), (760, -1943), (760, -2190)]
    p.slab((0, 0, 303), soft([*ring, *((-x, y) for x, y in reversed(ring))], 16, 1, closed=True), 88, 0, RUBBER)
    engine(p)
    # Below it: two rails, the pan of the engine, the shaft with its gear between the back wheels, the tank and the exhaust.
    for x in (-560, 560):
        p.box((x, -60, 251), (76, 1960, 30), 6, INK, steps=1)
    p.stack((60, 1500, 0), [(205, 250, 420, 40), (214, 268, 440, 44), (262, 300, 480, 40)], STEEL, 0)
    p.tube([(0, 1010, 262), (0, -1440, 268)], 36, STEEL, 12, caps=False)
    p.ball((0, -1554, 286), (128, 104, 92), INK, 18)
    p.stack((190, -2010, 0), [(212, 560, 250, 50), (222, 590, 280, 54), (264, 590, 280, 54)], INK, 0)
    exhaust(p, [(-190, 1180, 270), (-190, 1110, 238), (-190, 700, 230), (-190, -120, 230), (-215, -300, 230)], ((-250, -560, 226), 500, 196, 96),
            [(-300, -820, 230), (-360, -1010, 236), (-430, -1250, 240), (-430, -1900, 238), (-430, -2080, 236), (-430, -2336, 236)], STEEL)


# ---------- small things ----------

def stays(p):
    """What holds the hood and the lid of the trunk: gas struts, and two bent arms behind."""
    for x in (-622, 622):
        stay(p, 'hood', x, (1037, 863), 59, (1213, 806), (1690, deck(622, 1690) - 30))
        stay(p, 'trunk', x, (-1606, 861), -82, (-1770, 824), (-2030, deck(622, -2030) - 30))
    p.moving = 'trunk'
    for x in (-526, 526):
        path = curve([(x, -1610, 852), (x, -1626, 822), (x, -1664, 800), (x, -1712, 806), (x, -1760, deck(526, -1760) - 27)], 3)
        p.loft(rings_of(path, (1, 0, 0), [(-9, -4), (9, -4), (9, 4), (-9, 4)]), METAL)
    p.moving = ''


def fittings(p):
    for end in (1, -1):                                     # a bright bar on the lip of the hood and of the lid, with a dark hollow for the fingers
        p.moving = 'hood' if end > 0 else 'trunk'
        p.box((0, end * 2284, 764), (192, 17, 18), 7, BRIGHT, steps=2)
        for x in (-70, 70):
            p.box((x, end * 2275, 764), (20, 12, 12), 0, BRIGHT)
        p.box((0, end * 2264, 752), (226, 24, 5), 0, DARK)
    p.moving = ''
    # The antenna: straight once, and bent twice since.
    p.turn((782, 1103, deck(782, 1103) - 3), [(22, 0), (22, 5), (18, 9), (12, 11), (10, 26), (0, 28)], INK, n=16)
    mast = [Vector(q) for q in ((782, 1103, 890), (783, 1088, 1040), (784, 1073, 1192), (787, 1069, 1206), (795, 1061, 1212), (862, 991, 1270), (870, 981, 1281), (869, 973, 1296), (850, 921, 1430), (831, 870, 1566))]
    p.tube(mast, [5.5, 5.5, 5, 5, 5, 4.6, 4.6, 4.4, 4, 3.4], INK, 8, caps=False)
    p.ball((831, 870, 1571), 10.5, INK, 10)
    # The nozzles and the spindles of the wipers. The arms are the car's own machinery (car_washer.gd).
    for x in (-368, 244):
        p.box((x, 1022, deck(x, 1036) + 1), (26, 14, 8), 3, INK, steps=1)
    for x in (-116, 496):
        p.turn((x, 1008, 843), [(12, 0), (12, 6), (9, 10), (8, 16), (0, 18)], CHROME, n=10)
    # Where the wing broke, one edge of the sheet lies folded over the other, with a thin dark line under it. The fold bends back
    # in the middle of the dent, and has a short branch there.
    for line in ([(680, 14, .6), (712, 6, 2.6), (742, -2, 3.8), (EDGE, -6, 4.6), (800, 2, 4.4), (828, 13, 3.6), (850, 27, 2.4), (862, 44, .7)],
                 [(730, -34, .6), (758, -22, 2.2), (776, -5, 2.4)]):
        y, r = (flow(*((knot[0], knot[i]) for knot in line)) for i in (1, 2))
        vs = np.linspace(line[0][0], line[-1][0], 3 * len(line))
        left = lambda q: Vector((-q.x, q.y, q.z))
        path = [left(on_skin(DENT + y(v), v, .3, True)) for v in vs]
        look = [left(facing(lambda a, b: flank(a, b, True), DENT + y(v), v)) for v in vs]
        for cut, paint in (([(-3.4, -1.5), (-2.6, .9), (.4, 1.1)], INK), ([(-.6, .2), (0, 2.4), (1.6, 3.5), (4.5, 2.7), (9, -1.2)], PINK)):
            strip(p, path, look, [[(w * r(v) / 4.6, h * min(r(v) / 4.6, 1)) for w, h in cut] for v in vs], paint)


@draw('pink_sedan')
def pink_sedan(p: Prop):
    """The family car: four doors, a hood and a trunk that open, round lamps, a dent and a bent antenna."""
    p.over_code = True                                      # marges_car.gd builds the car's skin again, so that it can be washed
    for end in (1, -1):
        p.moving = ''
        both(p, lambda side: wing(p, end, side))
        lid(p, end)
        ends(p, end)
        both(p, lambda side: door(p, end, side))
    roof(p)
    windows(p)
    openings(p)
    face(p)
    tail(p)
    bumpers(p)
    wheels(p)
    bays(p)
    stays(p)
    fittings(p)


@draw('front-porch/sedan door handle 1', 'front-porch/sedan door handle 2', 'front-porch/sedan door handle 3', 'front-porch/sedan door handle 4')
def door_handle(p: Prop):
    """A bowed bar on two bright feet, with a button to press. The door has a hollow behind it for the fingers."""
    out = -1 if p.pieces[0].ob.name[-1] in '12' else 1      # which side of the car it is on
    at = lambda x, y, z=0: Vector((p.mid.x + out * (x - 26), p.mid.y + y, p.mid.z + z))      # x: from the car outwards
    path = curve([at(4, -70), at(22, -69), at(37, -58), at(43, -30), at(44, 0), at(43, 30), at(37, 58), at(22, 69), at(4, 70)], 3)
    n = len(path)
    p.tube(path, [15.5 - 3.5 * abs(2 * i / (n - 1) - 1) for i in range(n)], 0, 14, flat=.5, ref=(0, 0, 1))
    chrome = '#D6DEE1', 'chrome'
    for y in (-69, 69):
        p.slab(at(5.75, y), oblong(34, 25, 12, 4), 11.5, 3, chrome, X)
    p.turn(at(46, -47), [(8, -3), (8, 3), (6.5, 5), (0, 5.6)], chrome, X if out > 0 else turned(y=-90), 18)
