"""The orange station wagon in the garage: a big, soft American estate of the eighties.

All its sheet metal lies on a few surfaces: flank() is the side from the sill over the shoulder to the hood, house() the walls
around the windows, top() the roof, lid() the hood and rear() the liftgate. Each panel is a piece cut out of one of them
with a rolled edge. The wings, the doors and the quarters share flank(), so the light runs over the gaps from lamp to lamp.

On a surface, u and v are a place on it, and h is how far a point stands out of it. x is to the right, y forwards and z up,
in millimetres. Most of it is drawn as the right half, and then again in a mirror.
"""
from functools import lru_cache
from math import asin, atan2, cos, hypot, pi, sin, sqrt, tau

import bmesh
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

from . import draw
from .car_parts import (AMBER, BAY, BLACK, BRIGHT, CHROME, CREAM, DARK, GLASS, INK, METAL, RED, RUBBER, STEEL, bolt, both, bumper, carry, engine, exhaust, facing,
                        fewer, fine, flat, flow, grow, hem, hinge, lens, meet, moulding, rings_of, round_lamp, skin, stay, step, strip, tube_ring, valve, weld, wheel)
from .kit import X, Y, Prop, curve, oblong, soft, turned

ORANGE, CARPET, BARS = '#FF832C', '#66465A', '#FFB468'
TRIM, CLOTH, PALE, SATIN = ('#554351', 'dull_plastic'), ('#EADBC2', 'linen'), ('#E8DEC8', 'rubber'), ('#9AA3AF', 'painted_metal')

AXLES = 1427, -1554
WING, FRONT, REAR, QUARTER = 875.5, (-158, 868), (-1106, -166), -1113       # where the panels begin and end along the car
BELT, FOOT, ROOF, CORNER = 852, 836, 1262, -2110                             # the edge of the sides, the frames of the windows, and the corner at the back
HANDLES = 6.5, -974.5                                                       # where a hand takes hold of each door
RAIL, CREST = 520, 792                                                      # the heights of the rub rail and of the line along the shoulder


# ---------- the surfaces ----------

# The section of the side, from the sill, over the shoulder, to the edge of the hood.
CUT = [(894, 270), (912, 302), (926, 366), (938, 446), (945, 530), (948, 612), (946, 690), (939, 746), (922, 796), (897, 834), (872, BELT), (826, 861), (752, 865), (667, 866)]
FAR = np.cumsum([0, *(hypot(c - a, d - b) for (a, b), (c, d) in zip(CUT, CUT[1:]))])
CUT_X, CUT_Z = (flow(*((far, q[k]) for far, q in zip(FAR, CUT))) for k in (0, 1))


@lru_cache(None)
def section(v):
    """A point of that section, v millimetres along it, and the way out of the car there."""
    a, b = CUT_X(v + 1) - CUT_X(v - 1), CUT_Z(v + 1) - CUT_Z(v - 1)
    return CUT_X(v), CUT_Z(v), b / hypot(a, b), -a / hypot(a, b)


def find(value, target, a=0.0, b=FAR[-1]):
    """Where something that grows reaches this value."""
    for _ in range(26):
        a, b = ((a + b) / 2, b) if value((a + b) / 2) < target else (a, (a + b) / 2)
    return (a + b) / 2


@lru_cache(None)
def level(z):
    """The v of this height, in the middle of the car."""
    return find(CUT_Z, z)


def ridge(z):
    """A line is pressed along the shoulder. It goes all around the car, over the doors, the corners and the liftgate."""
    return 5.5 * max(1 - (CREST - z) / 70 if z < CREST else 1 - (z - CREST) / 42, 0) ** 1.5


def pressed(u, v):
    """Below the rub rail the side goes in, between the wheels. Further down it comes out again slowly, so it catches the sky.
    In front the foot of the wing goes in too, or its corner stands on the bumper like a step before the panel beside it."""
    if u > 2200:
        return 10 * step(u, 2200, 2330) * step(v, level(485), level(392))
    fade = step(u, 1050, 960) if u > 0 else step(-u, 1172, 1085)
    return 10 * fade * step(v, level(345), level(500)) * step(v, level(534), level(509)) if fade else 0


def tail(z):
    """Where the back of the car is at this height. It leans forward with the liftgate, and bends softly."""
    bow = lambda d, w: (d + hypot(d, w)) / 2
    return -2337 + .3066 * bow(z - 438, 22) + .1062 * bow(z - 849, 60)


@lru_cache(None)
def flank(u, v, dip=0.0):
    """The skin of the right side, u along the car and v up around its section. It turns the corner at both ends. dip: how far
    it is pressed in."""
    x, z, out, up = section(v)
    far, y, turn, y_way = ridge(z) - pressed(u, v) - dip, u, 0, 1
    x -= 10 * (u / 2350) ** 2 * min(max((x - 690) / 70, 0), 1)       # the edge at the hood stays straight
    if u > WING - 5:
        z -= 44 * (max(u - WING, 0) / 1475) ** 1.5 * step(z, 480, 800)
        z -= 15 * step(u, 1080, 1000) * step(x, 850, 790)            # a hollow at the foot of the windscreen
    if u > 2060:
        turn = (u - 2060) / 320 * pi / 2
        e = 1 - cos(turn)
        y, x, z = 2060 + 290 * sin(turn), x - 88 * e * (x - 667) / 281, z - 52 * e * step(z, 620, 830)
    if u < CORNER:
        turn, y_way = min((CORNER - u) / 200, 1) * pi / 2, -1
        y = CORNER + (tail(z) - CORNER) * sin(turn)
        x -= 90 * (1 - cos(turn)) + max(CORNER - 200 - u, 0)
    return Vector((x + out * far * cos(turn), y + y_way * out * far * sin(turn), z + up * far))


def height(z, u=0):
    """The v where the side reaches this height."""
    return find(lambda v: flank(u, v).z, z, 0, 800)


def gate_half(z):
    """Half the width of the liftgate."""
    return 661 + 17 * max(z - 849, 0) / 453


def house(u, v):
    """The walls around the windows. They lean in, and v is the height. The corner at the back leans forward and gets tighter
    to the top. In the flat pattern it runs straight up, so that it can be cut in even strips."""
    lean = .36 * (v - 854) * min(max((-1200 - u) / 700, 0), 1)
    x, y = 861 - .3625 * (v - 854), u + lean
    if u < CORNER:
        turn = min((CORNER - u) / 170, 1) * pi / 2
        y = CORNER + lean + (tail(v) - CORNER - lean) * sin(turn)
        x -= (90 - .167 * (v - 854)) * (1 - cos(turn)) + max(CORNER - 170 - u, 0)
    return Vector((x, y, v))


def house_end(v):
    """The u where that wall reaches the opening for the liftgate."""
    return CORNER - 170 - (861 - .3625 * (v - 854) - gate_half(v) - 6 - (90 - .167 * (v - 854)))


def top(x, y):
    """The roof: crowned across, and it bows down to both ends."""
    return Vector((x, y, 1406 - 60 * abs(x / 684) ** 3.4 - 62 * (max(y - 250, 0) / 298) ** 2.2 - 50 * (max(-1720 - y, 0) / 322) ** 2.2))


def lid(x, y):
    """The hood. Its edges lie level with the wings, a broad field stands up in the middle, and its nose rolls down."""
    turn = max(y - 2060, 0) / 320 * pi / 2
    z = 865 - 44 * (max(y - WING, 0) / 1475) ** 1.5 - 52 * (1 - cos(turn))
    return Vector((x, y if y < 2060 else 2060 + 293 * sin(turn), z + 17 * (1 - (x / 662) ** 2) + 7 * step(abs(x), 410, 330) * step(y, 1060, 1150) * step(y, 2060, 1850)))


def rear(x, z, dip=0.0):
    """The skin of the liftgate, seen from behind, with a soft bow."""
    return Vector((x, tail(z) - 9 * max(1 - (x / 664) ** 2, 0) - ridge(z) + dip, z))


def screen(u, v, foot=1):
    """The windscreen, seen from the front: u to the left, v up its slope. It is flat where the wipers go, and bends back at its
    ends. foot: how much it does so at its foot. The glass does not (0): the dash and the tray lie close behind it there, and
    their corners would come out through it."""
    back = 9 * max((abs(u) - 600) / 220, 0) ** 2 * max(foot, step(v, 40, 170))
    return Vector((-u, 1009 - .754 * v - .657 * back, 846 + .657 * v - .754 * back))


def face_plate(u, v):
    """The upright front between the lamps, seen from the front."""
    return Vector((-u, 2334, v))


# The windows of one side, as outlines of (y, height): the frame, the hole in it, and the edges of that hole.
post = lambda z, y=QUARTER: y + .136 * (z - 856)
rake = lambda z, y=868: y - 1.0998 * (z - 854)
FRAMES = {
    'front': (soft([(-158, FOOT), (rake(FOOT) - 2, FOOT), (rake(ROOF) - 2, ROOF), (-158, ROOF)], [0, 0, 44, 20], 4, True),
              soft([(-122, 882), (rake(882) - 54, 882), (rake(1230) - 54, 1230), (-122, 1230)], [32, 26, 44, 32], 4, True), (lambda z: -122, lambda z: rake(z) - 54)),
    'rear': (soft([(post(FOOT, -1106), FOOT), (-166, FOOT), (-166, ROOF), (post(ROOF, -1106), ROOF)], [0, 0, 20, 20], 4, True),
             soft([(post(882, -1068), 882), (-202, 882), (-202, 1230), (post(1230, -1068), 1230)], 34, 4, True), (lambda z: post(z, -1068), lambda z: -202)),
    'quarter': (soft([(house_end(ROOF), ROOF), (house_end(FOOT), FOOT), (post(FOOT), FOOT), (post(ROOF), ROOF)], [16, 0, 0, 16], 3, True),
                soft([(CORNER + 26, 882), (post(882) - 88, 882), (post(1230) - 84, 1230), (CORNER + 26, 1230)], [44, 38, 38, 44], 4, True), (lambda z: CORNER + 26, lambda z: post(z) - 86))}
GATE_GLASS = soft([(-622, 884), (622, 884), (631, 1219), (400, 1239), (200, 1245), (-200, 1245), (-400, 1239), (-631, 1219)], [46, 46, 46, 0, 0, 0, 0, 46], 5, True)

# The net of the side: its lines lie closer where it bends, and all panels share them.
LOW, HIGH = level(277), level(BELT) - 5
ROWS = [LOW, *(level(z) for z in (304, 340, 392, 445, 485, 509, 534, 590, 655, 716, 750, 775, 787.5, CREST, 796.5, 806, 819, 834)), HIGH]
INNER = find(lambda v: -CUT_X(v), -674.5)                                   # the edge beside the hood
FOOT_OF_POST = find(lambda v: -CUT_X(v), -793)                               # behind the hood the wing goes on only as far in as this
OVER = [HIGH + (INNER - HIGH) * k for k in (.07, .15, .25, .4, .65, 1)]
SEAM = [LOW, *(level(z) for z in (320, 400, 485, 565, 635, 700, 742, 775, CREST, 806, 819, 834)), HIGH]      # enough of them for the dark lines in the gaps


@lru_cache(None)
def brink(u, x=674.5):
    """The v where the wing is this far from the middle of the car. The nose draws the section together, and the gap beside the
    hood has to stay as wide as it is behind."""
    return INNER if u <= 2060 and x == 674.5 else find(lambda v: -flank(u, v).x, -x, HIGH, FAR[-1])


# ---------- sheet metal ----------

def on(f, u, v, h=0.0):
    """A place h above a surface."""
    return Vector(f(u, v)) + facing(f, u, v) * h


def trail(f, line, h=0.0):
    """A line on a surface, for a trim: its points and the way out at each of them."""
    return [on(f, *q, h) for q in line], [facing(f, *q) for q in line]


def pressing(p, f, outline, us, vs, holes=(), r=5, deep=22, stays=None, rows=(), paint=ORANGE):
    """A panel with rolled edges. outline and holes run anticlockwise as seen from outside, and say where its real edges are.
    us and vs: the lines of its net. deep: how far the edge goes in behind the roll. rows: lines where it is pressed."""
    bm = skin(f, meet(grow(outline, -r), us, vs), us, vs, [meet(grow(h, r), us, vs) for h in holes], rows=rows)
    hem(bm, r, deep, stays)
    p.add(bm, paint=paint)


def plate(p, f, outline, us, vs, holes=(), r=4.5, thick=32, rows=(), behind=None, calm=None):
    """The same with a back: a frame of a window, or a lid. behind(u, v): another back than one
    `thick` below. calm: the net of that back, if it needs fewer lines."""
    ring, cuts = meet(grow(outline, -r), us, vs), [meet(grow(h, r), us, vs) for h in holes]
    bm = skin(f, ring, us, vs, cuts, rows=rows)
    hem(bm, r, thick - r)
    back = skin(behind or (lambda u, v: on(f, u, v, -thick)), grow(ring, r), *(calm or (us, vs)), [grow(c, -r) for c in cuts], rim=0, back=True)
    p.add(weld(bm, back, 3), paint=ORANGE)


def bar(p, f, pairs, paint=INK, out=-3.2, deep=-40):
    """Dark rubber that wraps the edge of a panel under its skin: so every shut line is one even dark line, from any side.
    pairs: from which place to which place it lies, for each point along it."""
    bm = bmesh.new()
    rows = [[bm.verts.new(q) for q in (on(f, *a, deep), on(f, *a, out), on(f, *b, out), on(f, *b, deep))] for a, b in pairs]      # nobody sees its fourth side
    one, two = rows[0], rows[1]
    way = 1 if (one[2].co - one[1].co).cross(two[1].co - one[1].co).dot(facing(f, *pairs[0][0])) > 0 else -1
    for one, two in zip(rows, rows[1:]):
        for j in range(3):
            bm.faces.new((one[j], one[j + 1], two[j + 1], two[j])[::way])
    bm.faces.new(rows[0][::-way])
    bm.faces.new(rows[-1][::way])
    p.add(bm, paint=paint)


def inside_of(x, y, wide, high, r):
    """How far a place is outside of an oblong with round corners. Below zero: how far inside."""
    a, b = abs(x) - wide / 2 + r, abs(y) - high / 2 + r
    return hypot(max(a, 0), max(b, 0)) + min(max(a, b), 0) - r


def bowl(wide, high, r, deep):
    """A hollow for the fingers: how deep it is at a place, and the lines where it bends."""
    return lambda x, y: deep * step(inside_of(x, y, wide, high, r), -1, -21), [oblong(wide - 2 * k, high - 2 * k, max(r - k, 5), 3) for k in (-7, 0, 6, 13, 21)]


def moved(outline, x, y):
    return [(a + x, b + y) for a, b in outline]


def closed(outline, most=400):
    """A closed line for a trim, with more points where they are far apart."""
    return fine([*outline, outline[0]], most)[:-1]


def pull(p, place, half, turn, paint=BRIGHT):
    """A bright bar to pull at, on two round feet. place(along, up, out). turn: the way that its feet look."""
    path = curve([place(a, 0, h) for a, h in ((-half, 3), (-half + 2, 17), (-half + 15, 32), (-half + 42, 38), (0, 40), (half - 42, 38), (half - 15, 32), (half - 2, 17), (half, 3))], 2)
    p.loft(rings_of(path, place(0, 1, 0) - place(0, 0, 0), oblong(12, 27, 5, 2)), paint)
    for a in (-half, half):
        p.turn(place(a, 0, 0), [(18, -4), (18, 3), (14, 6), (0, 6)], paint, turn, 18)


def rail(p, back, front, bright=CHROME, black=RUBBER, lamp=None):
    """A piece of the rub rail: rubber in a bright channel. Its lower foot reaches down to the sheet that is pressed in below
    it. lamp: the channel runs on around a small lamp there, and the rubber stops before it."""
    f = lambda u, v: flank(u, v, -pressed(u, v))
    way = lambda a, b: trail(f, [(q, level(RAIL)) for q in np.linspace(b, a, max(int((b - a) / (60 if abs(b) > 1900 else 250)), 2) + 1)])
    moulding(p, *way(back, front), 29, 7, bright, foot=-2.2)
    one, two = back + 7, front - 7
    if lamp:
        one, two = (one, lamp - 48) if lamp > 0 else (lamp + 48, two)
    moulding(p, *way(one, two), 16, 6, black, at=(0, 6))


# ---------- the sides ----------

ARCH = 370, 392, 301                    # half the length of a wheel's opening, its height, and the height of its middle


def arch(axle, more, n):
    """The line around a wheel, `more` outside of its opening, from the back to the front, and how it is told at any place."""
    a, b, low = ARCH[0] + more, ARCH[1] + more, ARCH[2]
    lean = asin((CUT_Z(LOW) - low) / b)
    line = [(axle - a * cos(t), low + b * sin(t)) for t in (lean + (pi - 2 * lean) * k / n for k in range(n + 1))]
    return [(u, max(height(z, u), LOW)) for u, z in line], lambda q: ((q.y - axle) / a) ** 2 + ((q.z - low) / b) ** 2 < 1.03


def wing(p, end, side):
    """The front wing with the shoulder up to the hood, or the rear quarter around the corner to the liftgate. The opening for
    the wheel is cut wider than it looks: the lip covers its edge."""
    opening, stays = arch(AXLES[end < 0], 14, 26)
    if end > 0:
        first, last, vs = WING + 5, 2375, [*ROWS, *OVER]
        us = [first, 940, 990, 1015, 1045, 1080, *np.linspace(1150, 2060, 7), *(2060 + 36 * k for k in range(1, 9)), last]
        corner = [(1043 + 20 - 20 * sin(a), INNER - 20 + 20 * cos(a)) for a in (pi / 8 * k for k in range(5))]
        inside = [(1043 - 14 + 14 * cos(a), FOOT_OF_POST + 14 - 14 * sin(a)) for a in (pi / 6 * k for k in range(4))]
        outline, holes = [(first, LOW), *opening, (last, LOW), *((u, brink(u)) for u in us[:-10:-1]), *corner, *inside, (first, FOOT_OF_POST)], []
        gaps = [((WING - .6, v), (WING + 8, v)) for v in (*SEAM, HIGH + 12, FOOT_OF_POST)]
    else:
        stop = lambda v: -2310 - (flank(-2310, v).x - 667)                       # where it reaches the opening for the liftgate
        first, vs = QUARTER - 5, ROWS
        us = [-2496, -2440, -2375, -2325, *(CORNER - 200 + 25 * k for k in range(9)), *np.linspace(-2030, first, 9)]
        outline = [(stop(LOW) + 5, LOW), *opening, (first, LOW), (first, HIGH), *((stop(v) + 5, v) for v in vs[:0:-1])]
        holes = [[(-2018 + 62 * cos(tau * k / 28), height(622, -2018) + 62 * sin(tau * k / 28)) for k in range(28)]] if side == 'left' else []
        gaps = [((QUARTER + .6, v), (QUARTER - 8, v)) for v in SEAM]
        bar(p, flank, [((stop(v) - .6, v), (stop(v) + 8, v)) for v in SEAM])
    bm = skin(flank, meet(outline, us, vs), us, vs, holes)
    hem(bm, 5, lambda q: 30 if q.y > 2300 or q.y < -2150 or 1000 < q.y < 1070 and q.z > 835 else 7 if holes and q.y < -1930 and 540 < q.z < 700 else 22, stays)
    if end > 0:
        DRAWN['wing'] = BVHTree.FromBMesh(bm)
    p.add(bm, paint=ORANGE)
    bar(p, flank, gaps)
    if end > 0:
        bar(p, flank, [((u, brink(u, 668.9)), (u, brink(u, 677.5))) for u in (1058, 1090, 1400, 1700, *us[-11:])])
        bar(p, flank, [((2380.6, v), (2372, v)) for v in (*SEAM[:3], level(445), *SEAM[3:], *OVER[:-1:2])])         # and beside the lamp
    if holes:                                                            # the lid over the filler cap, with a hollow to open it by
        at = -2018, height(622, -2018)
        ring = [(at[0] + 49 * cos(tau * k / 28), at[1] + 49 * sin(tau * k / 28)) for k in range(28)]
        us, vs = [at[0] - 50 + 10 * k for k in range(11)], [at[1] - 50 + 10 * k for k in range(11)]
        bm = skin(lambda u, v: flank(u, v, 5 * step(hypot(u - at[0] - 30, v - at[1]), 16, 4)), ring, us, vs, rim=7)
        hem(bm, 3, 4)
        p.add(bm, paint=ORANGE)
        p.sheet([[flank(at[0] + a, at[1] + b, 11) for a in (-66, 0, 66)] for b in (-66, 0, 66)], INK)

    # A broad flat lip around the wheel, and the dark house behind it. Both end where the wing ends.
    axle, (a, b, low) = AXLES[end < 0], ARCH
    turns = lambda more: [pi + more - (pi + 2 * more) * k / 26 for k in range(27)]
    path, look = trail(flank, [(u, height(z, u)) for u, z in ((axle + a * cos(t), low + b * sin(t)) for t in turns(.066))])
    path = [path[0] + (path[0] - path[1]).normalized() * 4, *path, path[-1] + (path[-1] - path[-2]).normalized() * 4]
    lip, thin = [(0, -30), (0, -2), (2.5, 4.5), (7, 7), (21, 6.6), (26, 4), (33, -5)], [(1, -30), (2, -8), (4, -4), (8, -3), (20, -4), (24, -6), (30, -9)]
    look, cuts = [look[0], *look, look[-1]], [thin, *[lip] * 27, thin]
    strip(p, path, look, cuts, ORANGE)
    for ring in rings_of(path, look, cuts)[::28]:
        flat(p, ring, (0, 0, -1), ORANGE)
    tub = [Vector((686, axle + (a + 3) * cos(t), low + (b + 3) * sin(t))) for t in turns(.05)]
    p.sheet([tub, [Vector((flank(q.y, height(max(q.z, 272), q.y)).x - 25, q.y, q.z)) for q in tub]], INK)
    flat(p, tub, (1, 0, 0), INK)
    # Dark plates close the wing below, in front of the wheel and behind it. They start where the house ends.
    half, z = abs(tub[0].y - axle), tub[0].z
    for one, two in ((WING - 40, axle - half), (axle + half, 2330)) if end > 0 else ((CORNER - 180, axle - half), (axle + half, QUARTER + 40)):
        far = [flank(one + (two - one) * k / 8, LOW) for k in range(9)]
        flat(p, [*((q.x - 14, q.y, z) for q in far), (686, far[-1].y, z), (686, far[0].y, z)], (0, 0, -1), INK)


def side_trim(p):
    """What lies on the sides that stand still: the rub rail with a small lamp at each corner of the car, and the bright line under the windows."""
    rail(p, WING + 5, 1084)
    rail(p, -1217, QUARTER - 6)
    for back, front, c, paint in ((1772, 2066, 2014, AMBER), (-2102, -1900, -2050, RED)):
        rail(p, back, front, lamp=c)
        us = [c - 41, c - 39.5, c - 36, *(c - 32 + 4 * k for k in range(17)), c + 36, c + 39.5, c + 41]
        lens(p, lambda u, w, h: on(flank, u, level(RAIL) + w, h + 5.5), us, [-10.5, -9, -4.5, 4.5, 9, 10.5], 6, paint, lambda u, w: (0, 1.2)[int(round((u - c) / 4)) % 2] if abs(u - c) < 33 else 0)
    stop = -2310 - (flank(-2310, HIGH + 4).x - 667)
    belt(p, flank, [(u, HIGH + 4) for u in (QUARTER - 4, -1500, -1900, CORNER, *(CORNER - 20 * k for k in range(1, 11)), stop + 2)], CHROME)


def belt(p, f, line, paint):
    """The bright line under the windows. It covers the joint between the side and the frames, and ends square at each gap."""
    path, look = trail(f, line)
    cut = [(-9.5, -9), (-9, 3.5), (-6, 7), (5, 7.5), (8.5, 4.5), (9.5, -9)]
    strip(p, path, look, cut, paint)
    for ring, way in zip(rings_of(path, look, cut)[::len(path) - 1], (path[0] - path[1], path[-1] - path[-2])):
        flat(p, ring, way, paint)


def window(p, name, bright=CHROME, black=RUBBER):
    """A pressed frame, the pane in its rubber, and a thin bright strip around it."""
    outline, hole, (back, front) = FRAMES[name]
    if name == 'quarter':
        us, thick = [-2390, -2350, -2310, *(CORNER - 170 + 17 * k for k in range(11)), -2060, -1700, -1350, -1040], 32
        one, two = (lambda v: on(house, CORNER, v, -thick)), (lambda v: on(house, house_end(v), v, -thick))
        # Inside, the corner is a plain slope: it is too tight there for a second skin.
        behind = lambda u, v: one(v).lerp(two(v), min((CORNER - u) / (CORNER - house_end(v)), 1.05)) if u < CORNER else on(house, u, v, -thick)
        plate(p, house, outline, us, [FOOT, 868, 960, 1050, 1140, 1210, 1240, ROOF], [hole], thick=thick, behind=behind)
    else:
        plate(p, house, outline, np.linspace(*((-158, 890) if name == 'front' else (-1110, -166)), 4), [FOOT, 960, 1100, ROOF], [hole])
    ring = closed(hole)
    p.loft(rings_of(*trail(house, ring, -12), [(-9, -7), (-8, 6), (4, 7), (8, 4), (8, -7)], True), black, closed=True)
    moulding(p, *trail(house, closed([tuple(q) for q in grow(hole, 9)])), 9, 5, bright, closed=True)
    # One single sheet, a little barrelled: the glass of the game shows it from both sides.
    p.sheet([[on(house, back(z) - 9 + (front(z) - back(z) + 18) * k / 4, z, -16 + 6 * (1 - ((z - 1056) / 182) ** 2)) for k in range(5)] for z in (874, 960, 1056, 1150, 1238)], GLASS)


HINGES = 480, 690


def door(p, end, side):
    """A door: its outer skin with a hollow for the fingers, the edges that go in under a step, the inside, and the window."""
    name = 'front' if end > 0 else 'rear'
    p.moving = f'{name} {side}'
    (a, b), c, v = FRONT if end > 0 else REAR, HANDLES[end < 0], level(722)
    sunk, lines = bowl(212, 80, 26, 17)
    us = [a + 5, *(c + k for k in (-140, -114, -101, -84, 0, 84, 101, 114, 140)), *np.linspace(c, b - 5, 4)[1:]]      # closer at the ends of the hollow
    vs = [level(371), level(388), *ROWS[4:]]
    ring = meet(soft([(us[0], vs[0]), (us[-1], vs[0]), (us[-1], HIGH), (us[0], HIGH)], [20, 20, 2, 2], 4, closed=True), us, vs)
    bm = skin(lambda s, t: flank(s, t, sunk(s - c, t - v)), ring, us, vs, rows=[moved(q, c, v) for q in lines])
    line, = hem(bm, 5, 3)

    # The edge goes in, steps back behind its lip, and goes on to the inside. The step ends below the window, for its frame
    # needs a foot. The lining that a script puts in lies over the hollow on the inside.
    at = [q.co.copy() for q in line]
    y0, y1, z0, z1 = (f(q[i] for q in at) for i in (1, 2) for f in (min, max))

    def nest(q, beside, low, high, r):
        spot = []
        for w, one, two, i, j, s in ((q.y, y0, y1, beside, beside, r), (q.z, z0, z1, low, high, 25)):      # its upper corners are square
            core = min(max(w, one + 25), two - 25)
            spot.append(one + i + r + (core - one - 25) / (two - one - 50) * (two - one - i - j - r - s) + (w - core) * (r if w < core else s) / 25)
        return spot
    for x, i, high, r in ((918, 0, 0, 25), (916, 26, 0, 20), (838, 26, 0, 20), (832.4, 28.2, 2.2, 18), (830, 34, 8, 16), (830, 62, 36, 10), (846, 68, 42, 8)):
        places = []                                         # x, how far in, how far down from the top, and how round the corners are
        for q in at:
            y, z = nest(q, i - min(i, 26) * step(q.z, 690, 835), i, high, r)
            places.append((min(x, q.x - (4 if i == 0 else 6 if x > 900 else 12)), y, z))
        if x == 916:                                        # straight edges need no points from here on
            line, stay = fewer(bm, line, places)
            at = [at[k] for k in stay]
        else:
            line = carry(bm, line, places)
    bm.faces.new(line)
    p.add(bm, paint=ORANGE)
    seal = []
    for q in at:                                            # soft rubber all around, in the groove that the edge makes
        spot = Vector((833, *nest(q, 48, 48, 22, 13)))
        if not seal or (spot - seal[-1]).length > 9:
            seal.append(spot)
    p.tube(seal, 6, BLACK, 5, ref=(1, 0, 0), closed=True)

    window(p, name, BRIGHT, BLACK)
    belt(p, flank, [(a + 2 + (b - a - 4) * k / 4, HIGH + 4) for k in range(5)], BRIGHT)
    rail(p, a + 5, b - 5, BRIGHT, BLACK)
    moulding(p, *trail(flank, closed(moved(oblong(216, 84, 28, 6), c, v))), 7, 4, BRIGHT, closed=True)

    # The catch in its back edge, its half of the hinges, and the slot that the strap goes into.
    back, front = y0 + 26, y1 - 26
    p.box((880, back - 1, 640), (54, 3, 88), 0, METAL)
    p.box((890, back - 1.6, 640), (22, 4, 46), 0, DARK)
    for z in (608, 672):
        bolt(p, (866, back - 2.4, z), 6.5, METAL, turned(x=90))
    for z in HINGES:
        p.box((872, front + .6, z), (50, 1.6, 54), 0, METAL)
        for k in (-15, 15):
            bolt(p, (856, front + 1.2, z + k), 4, METAL, turned(x=-90))
    p.box((878, front + .4, 610), (60 if end > 0 else 44, 1.4, 30), 0, DARK)
    # A dark strip on both its edges, for who looks into the gap from the side. Over the shoulder it goes in as well, but stays outside of the post.
    for s, y, deep, over in ((b, y1 + .5, 25, 20 if end > 0 else 12), (a, y0 - .5, 11, 11)):
        rows = [(on(flank, s, t, -3.2), on(flank, s, t, -6)) for t in SEAM[2:]]
        flat(p, [*((q.x, y, q.z) for q, _ in rows), *((min(max(w.x - deep, 918.5 if w.z < 770 else min(918.5, w.x - over)), w.x), y, w.z) for _, w in rows[::-1])], (0, y - (y0 + y1) / 2, 0), DARK)
    if end > 0:                                             # its lock, and the plate that the mirror stands on
        spot = flank(-106, level(652))
        p.turn(spot - Vector((4, 0, 0)), [(12, 0), (12, 5), (10, 7), (8, 7), (7, 5.5), (0, 5.5)], BRIGHT, X, 14)
        p.box(spot + Vector((1.4, 0, 0)), (2, 2.2, 8), 0, DARK)
        p.loft([[on(flank, 680 + u, level(836) + w, h) for u, w in oblong(96 - 2 * d, 44 - 2 * d, 18, 3)] for d, h in ((0, -4), (0, 11), (1.5, 14), (5, 15.5))], BRIGHT)


def openings(p):
    """What the doors close on: the posts between them, the sill, and a rubber lip all around."""
    def pillar(levels, r, paint=ORANGE):                    # levels: height, back, front, inside, outside
        p.loft([[((e + o) / 2 + x, (c + d) / 2 + y, z) for x, y in oblong(o - e, d - c, r, 2)] for z, c, d, e, o in levels], paint)

    def half(side):
        skin_at = lambda z: flank(0, level(z)).x
        pillar([(350, 849, 1000, 795, 908), (705, 849, 1000, 795, 908), (775, 859, 1000, 795, 896), (820, 869, 1000, 795, 872), (840, 874, 1000, 795, 852), (849, 877, 1000, 795, 838)], 9)
        pillar([(340, -1174, -1088, 680, 912), (705, -1174, -1088, 680, 912), (775, -1174, -1098, 680, 896), (820, -1174, -1108, 680, 872), (840, -1174, -1113, 680, 852), (849, -1174, -1114, 680, 838)], 9)
        # The post in the middle stands back from the way of the rear door, whose front edge swings in. Above it, a thin dark
        # fin goes on up in the gap.
        pillar([(350, -184, -138, 790, 888), (704, -184, -138, 790, 888), (728, -184, -138, 790, 826), (760, -184, -138, 790, 824)], 6)
        fin = lambda z: -160.5 + 18 * (1 - step(z, 690, 835))
        p.loft([[(812, -165.2, z), (min(890, skin_at(z) - 33), -165.2, z), (min(890, skin_at(z) - 33), fin(z), z), (812, fin(z), z)] for z in (372, 660, 700, 742, 770, 791, 810, 826, 846)], INK)
        p.box((806, -161, 590), (30, 92, 520), 6, ORANGE, steps=1)
        rings = []
        for y, more in ((QUARTER + .5, 0), (-600, 0), (-262, 0), (-240, 18), (-160, 18), (-138, 0), (500, 0), (WING - .5, 0)):
            x = lambda z: CUT_X(level(z)) - 10 * (y / 2350) ** 2
            rings.append([(a, y, z) for a, z in [(792, 270), (x(275) - 12, 269), (x(275) - 3, 271), (x(278), 278), (x(300), 300), (x(325), 325), (x(345), 345), (x(355) - 1.5, 355),
                                                  (x(359) - 8, 359), (906 - more, 359), (902 - more, 363), (898 - more, 385), (891 - more, 390), (792, 390)]])
        p.loft(rings, ORANGE)
        p.loft([[(904, y, 357), (skin_at(366) - 5, y, 357), (skin_at(366) - 5, y, 364.5), (904, y, 364.5)] for y in (QUARTER, 0, WING)], INK)
        for line in ([(850, 730), (848, 716), (848, 387.5), (-138, 387.5), (-138, 700)], [(-184, 700), (-184, 387.5), (-1086, 387.5), (-1086, 712), (-1098, 730)]):
            line = [(886 if z > 430 or not -300 < y < -130 else 872, y, z) for y, z in fine(soft(line, 16, 2), 400)]
            p.tube(line, 5, RUBBER, 5, ref=(1, 0, 0))
        # The hinges, and the strap that stops an open door.
        for x, y, reach in ((904, 849, 67), (884, -184, 54)):
            for z in HINGES:
                hinge(p, (x, y, z), STEEL)
            p.box((x, y - reach / 2, 610), (4, reach, 22), 0, STEEL)
            p.box((x - 6, y - .6, 610), (18, 3, 40), 0, STEEL)
        bar(p, flank, [((868.6, v), (881, v)) for v in SEAM[2:]], out=-34, deep=-46)      # the floor of the gaps at both ends
        bar(p, flank, [((-1119, v), (-1106.5, v)) for v in SEAM[2:]], out=-34, deep=-46)
        for y in (-137, -1087):                             # the loops that the locks take hold of
            p.box((874, y, 640), (34, 4, 62), 0, STEEL)
            p.tube(soft([(878, y, 654), (878, y + 17, 654), (878, y + 17, 626), (878, y, 626)], 6, 2), 3.6, STEEL, 6, caps=False)
        for wide, y in ((44, lambda z: -152), (40, post)):                 # dark posts behind the frames of the doors
            p.loft([[(861 - .3625 * (z - 854) - 55 + a, y(z) + b, z) for a, b in oblong(34, wide, 9, 2)] for z in (760, 1266)], INK)
    both(p, half)


# ---------- windscreen, roof, hood and liftgate ----------

DRAWN = {}                                                  # the front wing as it is drawn, net and all


def over_wing(x, y):
    """The height of the wing at a place on its top or its shoulder. It asks the drawn sheet: that lies up to half a millimetre
    beside its formula, and the flat foot of a post would show it as a ragged line."""
    spot = DRAWN['wing'].ray_cast(Vector((x, y, 1000)), Vector((0, 0, -1)))[0]
    if spot and spot.z > 700:
        return spot.z
    u = max(y, WING)
    return flank(u, find(lambda v: -flank(u, v).x, -max(x, 700), level(740), INNER)).z


def corners(line, r, steps=3):
    """Rounds the corners of a closed line. It always answers the same number of points, so that its rings can be a skin."""
    out, p = [], [Vector(q) for q in line]
    for i, q in enumerate(p):
        a, b = p[i - 1] - q, p[(i + 1) % len(p)] - q
        if not r[i]:
            out.append(tuple(q))
            continue
        one, two = (q + w * min(r[i] / max(w.length, 1e-6), .46) for w in (a, b))
        out += [tuple(one.lerp(q, k / steps).lerp(q.lerp(two, k / steps), k / steps)) for k in range(steps + 1)]
    return out


def front_window(p):
    """The windscreen and the posts beside it."""
    p.sheet([[screen(u, v, 0) for u in (816 - .204 * v, 740 - .15 * v, 660, 580, 0, -580, -660, -740 + .15 * v, -816 + .204 * v)][::-1] for v in (-18, 40, 85, 125, 170, 320, 644)], GLASS)
    edge = soft([(805, 6), (674, 636), (-674, 636), (-805, 6)], 46, 4)
    edge = fine([edge[0], *edge[1:-1], edge[-1]], 300)
    p.loft(rings_of(*trail(screen, edge), [(-10, -9), (-10, 4), (-6, 7), (6, 7), (10, 3), (10, -9), (5, -13), (-5, -13)]), RUBBER)
    # The bright strip lies on the posts. They are flat, 5.9 mm over the middle of the glass, so it does not bend back with the
    # ends of the glass, or it sinks into them. It ends above the round hollow of their feet.
    level_glass = lambda u, v: screen(0, v) - Vector((u, 0, 0))
    moulding(p, *trail(level_glass, fine(soft([(811.7, 32), (687, 649), (-687, 649), (-811.7, 32)], 58, 4), 300), 6.7), 10, 6, CHROME)
    # The rail above the glass follows the edge of the roof. It hangs lower at both corners, or you look up behind that edge from the seats.
    ends = [[(y - back, z) for y, z in ((533 + out, 1262.5 - low), (542, 1268 - low), (541, 1286), (526, 1297), (500, 1297), (500, 1262.5 - low))]
            for back, out, low in ((0, 0, 0), (18, 4, 4), (33, 8.5, 4), (52, 8.5, 4))]
    p.loft([[(side * x, y, z) for y, z in ring] for side, way in ((-1, -1), (1, 1)) for x, ring in list(zip((580, 640, 662, 684), ends))[::way]], ORANGE)
    for side in (-1, 1):
        rings = []
        for z, t in [(852 + t, t) for t in (-.6, 0, .5, 2, 6, 13, 30, 48)] + [(z, 99) for z in (940, 1000, 1130, 1272)]:
            # Its foot widens in a round hollow and runs out flat, so the light goes on from the wing into the post. Its outer
            # side widens too, but not beside the gap of the door. It ends so flat that nobody sees where
            # the two sheets meet.
            out = max(40 - sqrt(120 * t), 0) if t >= 0 else 52
            w, y, x = 808 - .3161 * (z - 846), 1018 - 1.148 * (z - 846), 861 - .3625 * (z - 854)
            line = [(x, rake(z) + 6), (x + out * .6, y + out), (w - min(out * .2, 7), y + out), (w, y), (w, y - 32), (x - 43, rake(z) + 22), (x - 43, rake(z) - 16), (x - 34, rake(z) - 16), (x - 34, rake(z) + 6)]
            ring = []
            for a, b in corners(line, [5, 34, 9, 0, 0, 0, 0, 0, 0]):
                up = z
                if t < 48:
                    up += (over_wing(round(a, 1), round(b, 1)) + t - z) * (1 - step(t, 14, 46))
                ring.append((side * a, b, up))
            rings.append(ring[::side])
        p.loft(rings, ORANGE)


PIVOT = -2025, 1302                                         # the line that the liftgate turns around: (y, height)


def eaves():
    """The back edge of the roof, from the left to the right, 40 mm inside of its rolled rim: places, and the way out of the car
    there. Everything behind this line belongs to the liftgate. It cannot turn in under a rim that stays, for its hinges lie
    lower than the roof and further in than the rim."""
    bow = lambda x: -2002 - 20 * abs(x / 676) ** 3
    line = [((x, bow(x)), Vector((-60 * x * x / 676 ** 3, -1)).normalized()) for x in (0, 110, 220, 330, 430, 510, 570, 620)]
    for a in (90, 74, 58, 44):                              # and around the corner
        way = Vector((cos(a * pi / 180), -sin(a * pi / 180)))
        line.append(((652 + 32 * way.x, bow(652) + 32 + 32 * way.y), way))
    return [((-x, y), Vector((-o.x, o.y))) for (x, y), o in line[:0:-1]] + line


def gate_top(x):
    """The upper edge of the liftgate. From 620 mm on it runs straight to its corner."""
    x = abs(x)
    return 1280 - 29 * (x / 676) ** 8 if x <= 620 else 1265.5 - 14.5 * (x - 620) / 56


def rim(p):
    """The rolled rim at the back of the roof. It is a part of the liftgate. In the middle it stands behind the edge of the
    gate. At the corners it stands out over it, and there its foot bends in under itself and down into the gate. So nobody looks in between."""
    columns = []
    for (x, y), o in eaves():
        q, n, o = top(x, y), facing(top, x, y), Vector((*o, 0))
        o = (o - n * o.dot(n)).normalized()
        roll = lambda a, low=0: q + o * 40 * sin(a) - n * (40 * (1 - cos(a)) + low)
        edge = roll(pi / 2)
        last = abs(edge.x) > 685                            # it hangs over the post beside the gate, and has to stay out of that when it swings
        back = (10 if last else 18) * step(abs(x), 470, 590)
        foot = Vector((edge.x - o.x * back, edge.y - o.y * back, edge.z + 5 if last else gate_top(edge.x) - 8))
        knee = Vector((edge.x - o.x * back * .2, edge.y - o.y * back * .2, max(edge.z - 5, (edge.z + foot.z) / 2)))
        columns.append([foot, knee, *(roll(a) for a in (pi / 2, 1.22, .92, .65, .4, .17)), roll(.05, 1.5), roll(.05, 4.5), roll(.05, 10), roll(.1, 17)])
    p.sheet([list(row) for row in zip(*columns)], ORANGE)
    for column, side in ((columns[0], -1), (columns[-1], 1)):
        flat(p, column, (side * .6, .8, 0), ORANGE)


def under_rim(p):
    """The edge of the roof before that rim, and the round channel that the rim turns into."""
    columns = []
    for (x, y), o in eaves():
        o = Vector((*o, 0))
        at = lambda back, low: top(x - o.x * back, y - o.y * back) - Vector((0, 0, low))
        lip = [at(3.9, 0), at(2.5, 1), at(2.5, 3)]
        rel = Vector((lip[-1].y - PIVOT[0], lip[-1].z - PIVOT[1]))
        far, start = max(rel.length, 15), atan2(rel.x, rel.y)
        # Its corners lie a little further out, so that its flat pieces do not cut into the way of the rim.
        wide = far / cos((1.95 - start) / 8) + .5
        round_ = [Vector((x, PIVOT[0] + wide * sin(a), PIVOT[1] + wide * cos(a))) for a in (start + (1.95 - start) * (k - .5) / 4 for k in range(1, 5))] if start < 1.9 else [lip[-1]] * 4
        columns.append([*lip, *round_, Vector((x, -1957, min(1284, round_[-1].z))), Vector((x, -1957, 1250))])
    p.sheet([list(row) for row in zip(*columns)][::-1], ORANGE)
    for (x, y), o in (eaves()[0], eaves()[-1]):             # at its two ends the seam goes on down between the rim and the roof
        side, n, o = Vector((-o.y, abs(o.x), 0)), facing(top, x, y), Vector((*o, 0))
        side.x *= 1 if x > 0 else -1
        o = (o - n * o.dot(n)).normalized()
        # A dark floor, about 11 mm below the roll, and a dark wall that closes the end of the roof. Nobody looks through.
        spot = lambda r, a, s: top(x, y) + o * r * sin(a) - n * (40 - r * cos(a)) + side * s
        rows = [[top(x, y) - o * 4 - n * low + side * s for low, s in ((1.5, 4.4), (4, 4.4), (4, 1))]]
        rows += [[spot(39.2, a, 4.4), spot(29, a, 4.4), spot(29, a, 1)] for a in (.1, .4, .8, 1.2, 1.57)]
        rows += [[q - n * 22 for q in rows[-1]]]
        p.sheet(rows if x > 0 else rows[::-1], INK)


def roof(p):
    """One crowned sheet with a rolled edge over a drip rail, strips for the cases, and a rack of tubes on cast feet."""
    p.moving = ''
    outline = grow(soft([(-724, -2062), (724, -2062), (724, 548), (-724, 548)], [0, 0, 140, 140], 6, True), -40)
    back = eaves()
    # Beside the rim of the liftgate the edge starts 4.5 mm further on, and runs straight for its first piece. So its roll ends
    # in a plane beside the end of that rim, and the gap stays even all the way down.
    (x, y), o = back[-1]
    corner = [(x - o.y * k, y + o.x * k) for k in (4.5, 6.5)] + [(652 + 32 * cos(a * pi / 180), y - 32 * o.y - 32 * sin(a * pi / 180)) for a in (26, 13, 0)]
    cut = [(x - o.x * 3.9, y - o.y * 3.9) for (x, y), o in back]
    outline = [*[(-x, y) for x, y in corner[::-1]], *cut, *corner, *map(tuple, outline[2:])]
    deep = lambda q: max(q.z - 1277 - (9 if q.y > 0 else -5) * step(abs(q.x), 625, 550), 42) - 40
    line = [(-corner[0][0], corner[0][1]), *cut, corner[0]]
    open_edge = lambda q: abs(q.x) < corner[0][0] + .05 and abs(q.y - float(np.interp(q.x, *zip(*line)))) < .05
    xs = [-724, -684, -630, -560, -470, -360, -200, 0, 200, 360, 470, 560, 630, 684, 724]
    ys = [-2062, -2022, -1970, -1910, -1850, -1780, -1700, -1300, -700, -200, 220, 300, 370, 430, 480, 520, 548]
    bm = skin(top, meet(outline, xs, ys), xs, ys, rim=20)
    hem(bm, 40, deep, open_edge, roll=[(sin(pi / 10 * k), 1 - cos(pi / 10 * k)) for k in range(1, 6)])
    p.add(bm, paint=ORANGE)
    under_rim(p)
    p.slab((0, -705, 1277), soft([(-717, -1247), (717, -1247), (717, 1245), (-717, 1245)], [45, 45, 133, 133], 5, True), 18, 0, ORANGE)
    p.slab((0, -735, 1265), soft([(-664, -1216), (664, -1216), (664, 1216), (-664, 1216)], 90, 4, True), 6, 0, CLOTH)
    p.box((0, -1943, 1260), (1376, 26, 32), 5, ORANGE, steps=1)
    p.box((0, -1974, 1244), (1376, 62, 9), 3, ORANGE, steps=1)
    for x in (-683, 683):                                                  # behind the corners of the liftgate
        p.box((x, -1984, 1252), (22, 54, 28), 0, ORANGE)
    for x in (-420, 420):                                                  # the fixed leaf of each hinge, with two screws
        p.loft([[(x + a, PIVOT[0] + b + d, PIVOT[1] + c + d) for a, d in ((-17, 0), (17, 0), (17, 3), (-17, 3))] for b, c in ((5.5, -6.5), (21, -18), (34, -53.5), (62, -53.5))], STEEL)
        for k in (-9, 9):
            bolt(p, (x + k, -1973, 1251), 5, STEEL)

    def half(side):                                         # a bright rail catches the rain over the doors
        bend = lambda x, y, r, way, n: [(x + r * cos(a), y + way * r * sin(a)) for a in (pi * k / 14 for k in range(n))]
        line = fine([*bend(656, -1996, 69, -1, 2)[::-1], *bend(582, 408, 143, 1, 4)], 700)
        look = [Vector((1, 0, 0)) if -1997 < b < 409 else Vector((a - (656 if b < 0 else 582), b - (-1996 if b < 0 else 408), 0)).normalized() for a, b in line]
        path, cut = [Vector((a, b, 1274)) for a, b in line], [(-7, -4), (-7, 6), (-6, 9), (-3.5, 9), (-2, 5.5), (3.5, 5), (6, 2), (6, -4)]
        strip(p, path, look, cut, CHROME)
        flat(p, rings_of(path, look, cut)[0], path[0] - path[1], CHROME)      # who stands behind the car sees its end
        p.tube([(661, 440, 1251), (661, -1938, 1251)], 16, CLOTH, 10)
    both(p, half)
    for side in (-1, 1):
        p.tube(soft([(side * 570, -1828, 1368), (side * 570, -1786, 1504), (side * 570, 224, 1504), (side * 570, 262, 1368)], 74, 4), 21, STEEL, 12)
        p.tube([(side * 570, -790, 1370), (side * 570, -790, 1500)], 15, STEEL, 12)
        for y in (-1826, -790, 260):
            up = Vector((0, 0, 1)).rotation_difference(facing(top, side * 570, y)).to_matrix()
            oval = 1, 1 if y == -790 else 1.45
            p.turn((side * 570, y, top(570, y).z), [(41, -5), (41, 2), (38, 4)], RUBBER, up, 12, oval)          # a foot on a rubber pad, with a bolt on each side
            p.turn((side * 570, y, top(570, y).z), [(38, 2), (38, 6), (33, 10), (25, 13), (16, 25), (0, 25)], STEEL, up, 12, oval)
            for k in (-29, 29):
                bolt(p, Vector((side * 570, y, top(570, y).z)) + up @ Vector((0, k * oval[1], 10)), 5, STEEL, up)
        for y in (-1721, 147):
            p.tube([(side * 570, y - 25, 1504), (side * 570, y + 25, 1504)], 25.5, STEEL, 12)
    for y in (-1721, 147):
        p.tube([(-560, y, 1504), (560, y, 1504)], 18, STEEL, 12, caps=False)
    for x in (-400, -200, 0, 200, 400):
        moulding(p, *trail(top, [(x, y) for y in (-1660, -1480, -700, 60, 90)]), 30, 7, STEEL)


HOOD = 661


def hood(p):
    """A lid with a broad field and a bright spine. Its underside is a frame of pressed ribs over a felt mat."""
    for x in (-622, 622):
        stay(p, 'hood', x, (1045, 863), 59, (1221, 806), (1700, lid(622, 1700).z - 32))
    p.moving = 'hood'
    xs = [-HOOD, -600, -500, -410, -385, -358, -330, -165, 0, 165, 330, 358, 385, 410, 500, 600, HOOD]
    ys = [1045, 1080, 1110, 1150, 1380, 1620, 1850, 1920, 1990, 2060, *(2060 + 32 * k for k in range(1, 11))]
    ring = meet(grow(soft([(-HOOD, 1045), (HOOD, 1045), (HOOD, 2380), (-HOOD, 2380)], [16, 16, 7, 7], 3, True), -5), xs, ys)
    bm = skin(lid, ring, xs, ys)
    hem(bm, 5, 13)
    # Inside, a second sheet with a pressed border and four holes. It is sewn to the rolled edge of the first one.
    bays = [soft([(a, c), (b, c), (b, d), (a, d)], 44, 3, True) for a, b, c, d in ((-560, -70, 1150, 1560), (70, 560, 1150, 1560), (-560, -70, 1630, 2050), (70, 560, 1630, 2050))]
    below = lambda x, y: on(lid, x, y, -18 - 12 * step(min(HOOD - abs(x), y - 1045, 2380 - y), 6, 34))
    us, vs = [-HOOD, -627, -590, -330, 0, 330, 590, 627, HOOD], [1045, 1079, 1120, 1350, 1595, 1840, 2080, 2180, 2270, 2330, 2380]
    inner = skin(below, [tuple(q) for q in grow(ring, 5)], us, vs, [grow(b, 6) for b in bays], rim=14, back=True)
    hem(inner, 6, 5, lambda q: abs(q.x) > 640 or q.y < 1060 or q.y > 2200)
    p.add(weld(bm, inner, 5), paint=ORANGE)
    for side in (-1, 1):
        bar(p, lid, [((side * (HOOD + .6), y), (side * (HOOD - 6), y)) for y in (1066, 1150, 1480, 1850, *(2060 + 44 * k for k in range(8)))], DARK, deep=-20)
    p.sheet([[on(lid, x, y, -21) for x in (-600, -300, 0, 300, 600)] for y in (2100, 1840, 1595, 1355, 1105)], (BAY, 'denim'))
    p.box((0, 2331, 757), (204, 48, 24), 9, DARK, steps=1)                                        # the lip to lift it by
    p.box((0, 2357, 764), (194, 25, 23), 10, BRIGHT)
    moulding(p, *trail(lid, [(0, y) for y in (1110, 1300, 1600, 1900, 2060, 2125, 2190, 2250, 2300)]), 12, 6, BRIGHT)
    p.tube(soft([(-26, 2262, 778), (-26, 2262, 738), (26, 2262, 738), (26, 2262, 778)], 12, 2), 5, METAL, 8)
    for x in (-484, 484):
        p.box((x, 1066, 836), (120, 46, 6), 0, METAL)
        for k in (-38, 38):
            bolt(p, (x + k, 1068, 832.8), 8, METAL, turned(x=180))


def liftgate(p):
    """The big door at the back, hung on two hinges in the roof."""
    p.moving = 'liftgate'
    crown = [(x, gate_top(x)) for x in (620, 520, 380, 200, 0, -200, -380, -520, -620)]      # behind the rim of the roof
    outline = soft([(-676, 1251), (-661, 849), (-661, 440), (661, 440), (661, 849), (676, 1251), *crown], [16, 0, 16, 16, 0, 16, *[0] * 9], 4, True)
    sunk, lines = bowl(316, 78, 26, 21)
    xs = [-676, -640, -560, -400, -240, -166, -153, -136, -80, 80, 136, 153, 166, 240, 400, 560, 640, 676]
    zs = [440, 474, 520, 580, 640, 701, 750, 775, 787.5, CREST, 796.5, 806, 819, 834, 850, 884, 960, 1050, 1140, 1219, 1250, 1284]
    plate(p, lambda x, z: rear(x, z, sunk(x, z - 701)), outline, xs, zs, [GATE_GLASS], thick=34, rows=[moved(q, 0, 701) for q in lines],
          behind=lambda x, z: on(lambda a, b: rear(a, b, ridge(b)), x, z, -34), calm=([-676, -400, 0, 400, 676], [440, 640, 849, 1050, 1284]))
    rim(p)
    moulding(p, *trail(rear, closed(moved(oblong(320, 82, 28, 6), 0, 701), 100)), 7, 4, BRIGHT, closed=True)
    pull(p, lambda along, up, out: Vector((along, -2262 - out, 716 + up)), 118, turned(x=90))
    belt(p, rear, [(x, 852) for x in (-659, -440, -220, 0, 220, 440, 659)], BRIGHT)
    spot = turned(x=90 - 17)                                # the lock, below the handle
    p.turn(on(rear, 0, 636, -3), [(13, 0), (13, 5), (11, 7), (9, 7), (8, 5.5), (0, 5.5)], BRIGHT, spot, 16)
    p.box(on(rear, 0, 636, 3), (2.4, 9, 2), 0, DARK, spot)
    ring = closed(GATE_GLASS, 320)
    p.loft(rings_of(*trail(rear, ring, -12), [(-9, -7), (-9, 4), (-5, 7), (4, 7), (8, 4), (8, -7)], True), BLACK, closed=True)
    moulding(p, *trail(rear, closed([tuple(q) for q in grow(GATE_GLASS, 9)], 320)), 9, 5, BRIGHT, closed=True)
    p.sheet([[on(rear, x, z, -15) for x in np.linspace(-642, 642, 9)] for z in (873, 960, 1050, 1140, 1253)], GLASS)
    # Inside: the lining with its pull, the latch, and a gas strut along each edge. The upper joint of a strut sits on the
    # line of the hinges, so the strut is right at every angle.
    p.slab(rear(0, 646) + Vector((0, 57, 0)), soft([(-600, -170), (600, -170), (600, 186), (-600, 186)], 40, 3, True), 18, 7, TRIM, turned(x=90 - 17))
    p.box(rear(0, 760) + Vector((0, 72, -4)), (300, 22, 34), 10, BLACK, turned(x=-17), 2)
    p.box((0, -2293, 462), (92, 30, 40), 6, METAL, steps=1)
    for x in (-640, 640):
        p.tube([(x, -2006, 1284), (x, -2098, 1000)], 9, DARK, 12)
        p.tube([(x, -2098, 1002), (x, -2134, 890)], 4.5, BRIGHT, 10)
        p.box((x, -2140, 876), (16, 24, 30), 5, METAL, steps=1)
    for x in (-420, 420):
        p.tube([(x - 40, *PIVOT), (x + 40, *PIVOT)], 6.5, METAL, 10)
        for a in (-29, 29):
            p.box((x + a, -2021, 1287), (20, 5, 32), 2, METAL, turned(x=-20), 1)


# ---------- the front and the back ----------

LAMP, BAR = (697, 594), (578, 1030, 240)                 # the middle of a head lamp, and the height and size of the grille


def face(p):
    """The front: a painted panel with the grille and one big round lamp on each side, set back between the wings and under the hood."""
    p.moving = ''
    z, wide, high = BAR
    y = 2334
    brow = [(x, lid(x, 2380).z - 9) for x in (660, 500, 320, 106, -106, -320, -500, -660)]
    brow[4:4] = [(106, 742.5), (-106, 742.5)]                           # a notch for the grip of the hood, 9 mm wider all around
    outline = soft([(-862, 268), (862, 268), (862, 759), *brow, (-862, 759)], [16, 16, 46, 0, 0, 0, 8, 14, 14, 8, 0, 0, 0, 46], 3, True)
    holes = [moved(oblong(wide - 6, high - 6, 24, 3), 0, z), *[[(s * LAMP[0] + 134 * cos(tau * k / 30), LAMP[1] + 134 * sin(tau * k / 30)) for k in range(30)] for s in (-1, 1)]]
    pressing(p, face_plate, outline, [-862, -697, -540, -270, 0, 270, 540, 697, 862], [268, 430, 594, 730, 800], holes, deep=24)
    p.sheet([[(x, 2318, lid(x, 2380).z + d) for x in (-655, -500, -320, 0, 320, 500, 655)][::-1] for d in (-46, -4)], INK)      # nobody looks through the gap under the hood

    # The grille: a deep bright frame, thin dark upright blades, and three painted bars with a bright nose. The spine of the
    # hood goes on down its middle. All of it stays behind the lip of the frame and ends inside of its walls, so every line ends clean.
    p.slab((0, y - 62, z), oblong(wide + 10, high + 10, 28, 3), 10, 0, INK, turned(x=90))
    path = [Vector((a, y, z + b)) for a, b in closed(oblong(wide, high, 26, 8), 600)]
    strip(p, path, (0, 1, 0), [(-9, -20), (-9, 8), (-6.5, 14), (-2, 17), (4, 16.5), (10, 11), (14, 3), (15, -4)], CHROME, closed=True)
    strip(p, path, (0, 1, 0), [(-8, -60), (-9, -20)], INK, closed=True)                            # dark further in, where the blades end
    for k in range(-15, 16):
        if k:
            strip(p, [(k * 32.6, y - 39, z - 118), (k * 32.6, y - 39, z + 118)], (0, 1, 0), [(-4.5, -18), (-2.5, 0), (2.5, 0), (4.5, -18)], RUBBER)
    for h in (-66, 0, 66):
        p.loft([[(x, y + a, z + h + b) for a, b in ((-36, 0), (-32, -9), (-10, -12), (-4, -10), (-1.5, -5), (-1.5, 5), (-4, 10), (-10, 12), (-32, 9))] for x in (-512, 512)], BARS, caps=False)
        moulding(p, [(512, y - 2, z + h), (-512, y - 2, z + h)], (0, 1, 0), 10, 6.5, CHROME, ends=False)
    p.box((0, y - 12, z), (24, 37, high - 4), 4, CHROME, steps=2)

    for s in (-1, 1):                                        # one round lamp, in a bright ring with two steps
        at = (s * LAMP[0], y, LAMP[1])
        p.tube([(s * x, 2319, h) for x, h in ((673, 764), (745, 762), (785, 757), (812, 745), (832, 716))], 7, ORANGE, 6)      # between the panel and the wing
        p.turn(at, [(149, -4), (149, 9), (146.5, 17), (142, 21), (138, 19), (134.5, 12), (131.5, 8)], CHROME, Y, 48)      # it closes on the lamp's own ring
        round_lamp(p, (at[0], y + 9, at[2]), 119, 'head lights', 27, 6)


LAMPS = 687.5, 369.5                                        # the lamps in the rear bumper. Smaller amber ones stand in the front one


def bumpers(p):
    """Two steel beams that wrap around the corners, each with a rubber strip, and with lamps in it."""
    p.moving = ''
    steel = [(-73, -106), (-80, -32), (-77, -15), (-69, -4), (-59, 0), (-20, 0), (-14.5, -5), (14.5, -5), (20, 0), (59, 0), (69, -4), (77, -15), (80, -32), (79, -106)]
    corner = soft([(957, 2072), (966, 2441), (0, 2453)], 215, 7)[:-1]
    side = [(957.1, 2076), (957.4, 2090), (957.7, 2106)]
    at = lambda x: (x, 2453 - 12 * x / 966)
    for end, xs, gaps in ((1, (602, 594, 422, 414), ((-1e4, -590), (-418, 418), (590, 1e4))), (-1, (555, 547, 510, 502, 238, 228), ((-1e4, -822), (-550, -507), (-231, 231), (822, 1e4)))):
        line = [corner[0], *side, *corner[1:], *map(at, xs), (0, 2453)]
        bumper(p, end, line, 341.5, 470, steel, gaps, horns=False)
    for x in (-508, 508):                                   # in front, two amber lamps in the place of the rubber
        p.slab((x, 2438, 341.5), oblong(150, 54, 14, 3), 26, 0, INK, turned(x=90))
        ring = closed(oblong(148, 52, 13, 3))
        moulding(p, [(x + a, 2447, 341.5 + b) for a, b in ring], (0, 1, 0), 9, 10, CHROME, closed=True)
        us = [-69, -67, -62, *np.linspace(-56, 56, 17), 62, 67, 69]
        lens(p, lambda u, v, h: (x - u, 2447 + h, 341.5 + v), us, [-21, -19, -14, 14, 19, 21], 7, AMBER, lambda u, v: (0, 1.8)[int(round((u + 56) / 7)) % 2] if abs(u) < 57 else 0)

    p.box((0, -2386, 424), (1060, 66, 9), 3, RUBBER, steps=1)                                  # at the back a step pad with ribs lies on it
    for k in range(5):
        p.box((0, -2362 - 12 * k, 429), (1036, 5, 4), 0, RUBBER)
    for x in (*LAMPS, *(-q for q in LAMPS)):                 # a red glass with ribs, in a bright rim. Its outer third is clear
        p.moving = ''
        p.slab((x, -2445, 338), oblong(246, 113, 22, 3), 20, 0, INK, turned(x=90))
        ring = closed(oblong(232, 99, 17, 3))
        moulding(p, [(x + a, -2454, 338 + b) for a, b in ring[::-1]], (0, -1, 0), 11, 9, CHROME, closed=True)
        p.moving = 'tail lights'
        us, vs = [-110, -108, -103, -35, 35, 103, 108, 110], [-43.5, -42, -38, *np.linspace(-34, 34, 9), 38, 42, 43.5]
        lens(p, lambda u, v, h: (x + u, -2452 - h, 338 + v), us, vs, 8, RED, lambda u, v: (0, 2.4)[int(round((v + 34) * 8 / 68)) % 2])
    p.moving = ''


# ---------- wheels ----------

def hubcap(p, place, at, sign):
    """The wagon's own wheel cover: a cone with ten long slots, a painted ring, a cap, and a pale line on the tyre."""
    p.loft(tube_ring(place, [(122.8, 253), (124.2, 256.5), (124.2, 262.5), (122.8, 266)], 56)[::-sign], PALE, caps=False)
    slots = [tau * (k + side) / 10 for k in range(10) for side in (-.27, -.24, .24, .27)]
    rows = []
    for r, h, deep in ((158, 119, 0), (155, 130, 0), (144, 133.4, 0), (140.5, 134, 9), (102.5, 141.5, 10), (101, 142, 0), (88, 144, 0), (83, 139, 0)):
        rows.append([place(r, h - deep * (k % 4 in (1, 2)), t) for k, t in enumerate(slots)])
    bm = bmesh.new()
    made = [[bm.verts.new(q) for q in row] for row in rows]
    for i in range(len(rows) - 1):
        for k in range(40):
            ring = made[i][k - 1], made[i + 1][k - 1], made[i + 1][k], made[i][k]
            bm.faces.new(ring[::-sign]).material_index = i == 3 and k % 4 == 2
    p.add(bm, paint=CHROME, faces=lambda f: INK if f.material_index else CHROME)
    turn = X if sign > 0 else turned(y=-90)
    p.turn(at + Vector((sign * 137, 0, 0)), [(84, -4), (83, 3), (64, 6), (61, 5)], [CHROME, ORANGE, CHROME], turn, 32)
    p.turn(at + Vector((sign * 137, 0, 0)), [(61, 3), (60, 8), (55, 11), (47, 11), (43, 9), (29, 9.5), (24, 12.5), (0, 13)], [CHROME] * 5 + [STEEL] * 2, turn, 20)
    for k in range(5):                                      # five nuts between the painted ring and the cap
        t = tau * (k + .5) / 5
        p.turn(place(37, 145, t), [(6.5, 0), (6.5, 3.8), (0, 4.8)], STEEL, turn, 6)
    valve(p, place, tau * 2 / 10)


# ---------- inside, below and under the hood ----------

def cowl(p):
    """The trough for the wipers between the hood and the windscreen, and the shelf behind the glass. Its front goes down over
    the painted firewall, which would show through the foot of the glass."""
    p.box((0, 1027, 814), (1600, 74, 18), 3, RUBBER, steps=1)
    for y in (1010, 1020, 1030):
        p.box((0, y, 825), (1290, 5, 9), 0, INK)
    p.tube([(-650, 1064, 820), (650, 1064, 820)], 7, RUBBER, 8)
    p.loft([[(x, y, z) for y, z in ((780, 838), (1002, 838), (1002, 812), (1009, 812), (1009, 839), (1000, 847), (978, 862), (930, 879), (800, 884), (780, 876))] for x in (-826, 826)], RUBBER)
    for x in (-380, 380):
        p.box((x, 922, 880.4), (430, 14, 4), 0, INK, turned(x=-3))
    out = Vector((0, .657, .754))
    for x in (-116, 496):                                                  # the spindles of the wipers, which a script builds
        p.turn(Vector((x, 1017, 852)) - out * 28, [(0, 0), (17, 0), (17, 8), (11, 12), (9, 21), (0, 21)], INK, turned(x=-41), 14)
    for x in (-368, 244):                                                  # the jets for the water
        p.turn((x, 1038, 818), [(0, 0), (7, 0), (6, 27), (8.5, 30), (8.5, 36), (5, 39), (0, 39)], INK, None, 10)


def cargo(p):
    """The load floor with its strips, the lined walls, the sill, and the rubber around the opening."""
    p.box((0, -1832, 451), (1300, 900, 46), 10, CARPET, steps=1)
    for x in (-440, -220, 0, 220, 440):
        p.box((x, -1820, 474.5), (18, 810, 5), 0, SATIN)
    p.box((0, -1329, 568), (1380, 98, 566), 12, BAY, steps=1)
    p.box((0, -2288, 380), (1350, 92, 106), 7, ORANGE, steps=1)
    p.box((0, -2283, 435), (1230, 50, 5), 0, SATIN)
    low = [(640, 440), (640, 712), (655, 734), (684, 738), (684, 440)]                        # the houses of the wheels begin at 686
    high = [(660, 730), (676, 840), (690, 855), (832, 866), (838, 852), (838, 730)]
    for side in (-1, 1):
        for form, paint in ((low, CARPET), (high, BAY)):
            p.loft([[(side * x, y or tail(z) + 46, z) for x, z in form] for y in (-1384, None)], paint)
        p.box((side * 664, -1274, 573), (40, 228, 574), 0, BAY)                     # beside the back seat, and on over the wheel
        p.box((side * 742, -1274, 782), (194, 228, 156), 0, BAY)
        p.box((side * 810, -1150, 573), (82, 36, 570), 8, BAY, steps=1)
    ring = soft([Vector((s * (gate_half(z) + 6), tail(z) + (46 if z > 1200 else 40), z)) for s, z in ((-1, 446), (1, 446), (1, 850), (1, 1251), (-1, 1251), (-1, 850))], [16, 16, 0, 10, 10, 0], 3, True)
    p.tube(ring, 12, RUBBER, 8, closed=True)


def under(p):
    """The floor from below, which goes in at the wheels, with two rails, the shaft, the gear between the back wheels, the tank and the exhaust."""
    ring = [(760, 2270), (760, 1816), (688, 1808), (688, 1046), (800, 1040), (800, -1165), (688, -1172), (688, -1935), (760, -1943), (760, -2296)]
    p.slab((0, 0, 303), soft([*ring, *((-x, y) for x, y in reversed(ring))], 16, 1, closed=True), 88, 0, RUBBER)
    for x in (-560, 560):
        p.box((x, -60, 251), (76, 1960, 30), 6, INK, steps=1)
    p.stack((60, 1500, 0), [(205, 250, 420, 40), (214, 268, 440, 44), (262, 300, 480, 40)], STEEL, 0)
    p.tube([(0, 1010, 262), (0, -1440, 268)], 36, STEEL, 12, caps=False)
    p.ball((0, AXLES[1], 286), (128, 104, 92), INK, 14)
    p.stack((-190, -2020, 0), [(212, 560, 250, 50), (222, 590, 280, 54), (264, 590, 280, 54)], INK, 0)
    exhaust(p, [(190, 1180, 270), (190, 1110, 238), (190, 700, 230), (190, -120, 230), (215, -300, 230)], ((250, -560, 226), 500, 196, 96),
            [(300, -820, 230), (370, -1010, 236), (460, -1250, 240), (490, -1900, 238), (500, -2080, 236), (500, -2420, 238)], STEEL)


def bay(p):
    """The engine in its bay, between a firewall and the cross member that the hood closes on."""
    p.box((0, 950, 570), (1600, 110, 540), 10, ORANGE, steps=1)
    p.box((0, 884, 570), (1560, 22, 500), 6, CARPET, steps=1)
    p.box((0, 1600, 368), (1352, 1260, 90), 0, BAY)
    brow = lambda x: lid(x, 2380).z - 9
    p.loft([[(x, y, z or brow(x) - d) for y, z, d in ((2306, 0, .5), (2297, 0, 0), (2222, 0, 0), (2207, 0, 9), (2200, 0, 26), (2200, 690, 0), (2306, 690, 0))] for x in (-652, -440, -220, 0, 220, 440, 652)], ORANGE)
    p.box((0, 2258, brow(0) + 1), (110, 58, 7), 3, STEEL, steps=1)
    p.box((0, 2262, brow(0) + 2.5), (70, 18, 6), 0, INK)
    for x in (-560, 560):
        p.turn((x, 2256, brow(x) - 2), [(0, 0), (19, 0), (17, 14), (11, 18), (0, 18)], RUBBER, None, 12)

    def half(side):                                         # the inner wing, with a dark gutter in the gap beside the hood
        across = [lid(HOOD, u) for u in (985, 1050, 1300, 1550, 1800, 2060, 2150, 2230, 2262)][::-1]
        rows = lambda form: [[(x, q.y, q.z - z if z < 100 else z) for q in across] for x, z in form]
        p.sheet(rows([(632, 400), (632, 78)]), BAY)
        p.sheet(rows([(632, 80), (634, 62), (640, 54), (647, 48)]), ORANGE)
        p.sheet(rows([(647, 48), (669, 46), (671, 42), (671, 16)]), INK)
        p.tube([(653, q.y, q.z - 41) for q in across[:-1]], 5, RUBBER, 6)      # not under the foot of the windscreen: it shows through the glass
        nose = [lid(HOOD, u) - facing(lid, HOOD, u) * 24 for u in (2380, 2340, 2300, 2262, 2225)]      # and it goes on down the nose
        p.sheet([[Vector((x, q.y, q.z)) for q in (nose[0] - Vector((0, 0, 20)), *nose)] for x in (648, 671.5)], INK)
    both(p, half)
    engine(p)
    p.turn((-430, 1002, 640), [(0, 0), (106, 0), (120, 14), (120, 44), (98, 62), (52, 74), (46, 92), (0, 92)], INK, Y, 18)      # the servo of the brakes
    p.box((-430, 1140, 646), (64, 110, 46), 12, STEEL, steps=1)
    p.box((-430, 1140, 686), (78, 124, 44), 12, CREAM, steps=2)


@draw('orange_wagon')
def orange_wagon(p: Prop):
    p.over_code = True                      # marges_car.gd puts its own glass and paint on the body when the game starts
    p.moving = ''
    for end in (1, -1):
        both(p, lambda side: wing(p, end, side))
        both(p, lambda side: door(p, end, side))
        p.moving = ''
    both(p, lambda side: side_trim(p))
    both(p, lambda side: window(p, 'quarter'))
    openings(p)
    front_window(p)
    roof(p)
    hood(p)
    liftgate(p)
    face(p)
    bumpers(p)
    cowl(p)
    cargo(p)
    under(p)
    bay(p)
    for sign in (1, -1):
        for axle in AXLES:
            wheel(p, Vector((sign * 819, axle, 322)), sign, hubcap)


@draw('garage/car door handle 1', 'garage/car door handle 2', 'garage/car door handle 3', 'garage/car door handle 4')
def door_handle(p: Prop):
    """The bar to pull at, in the hollow that door() presses."""
    out = -1 if p.pieces[0].ob.name[-1] in '12' else 1      # which side of the car it is on
    pull(p, lambda along, up, far: Vector((p.mid.x + out * (far - 38), p.mid.y + along, p.mid.z + up)), 74, X if out > 0 else turned(y=-90), ('#D6DEE1', 'chrome'))
