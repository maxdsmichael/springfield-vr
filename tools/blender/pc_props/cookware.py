"""Pots and a berry pie, and from the dining room the tray, the sugar pot, the platter and the rack that it stands on."""
from math import asin, atan2, cos, degrees, hypot, pi, radians, sin, tau

from . import draw
from .kit import Prop, arc, curve, oblong, soft, turned


def spun(foot, base, wall, rim, tall, bead, inside, floor, ribs=()):
    """The line of a pan spun from sheet steel: a stand ring, a thick base with a groove over it, a round corner, the
    wall, a rolled rim, and back down inside. wall and inside: the radius at the bottom and at the top."""
    corner = 9
    line = [(0, 1.6), *soft([(foot - 26, 1.6), (foot - 24, 0), (foot, 0), (foot, base), (foot - 3.4, base + .7)], [1, 1, 3, 2, 0], 4)]
    line += arc((wall[0] - corner, base + 1.2 + corner), corner, -78, 0, 6)
    for z in ribs:                                   # a bead pressed into the wall
        line += [(wall[1] + out, z + up) for out, up in ((0, -6), (.5, -4.6), (1.7, -2.4), (2.1, 0), (1.7, 2.4), (.5, 4.6), (0, 6))]
    line += [(wall[1], tall - bead * 2.05), *arc((rim - bead, tall - bead), bead, -58, 116, 10)]
    line += soft([line[-1], (inside[1] + .4, tall - bead * .7), (inside[1], tall - 14)], 5, 4)[1:]
    return line + [(inside[0] - 6 + x, floor + 6 - y) for x, y in arc((0, 0), 6, 0, 90, 4)] + [(inside[0] - 9, floor), (0, floor)]


def bands(*parts):
    """One line for the lathe, out of (paint, points) parts: the line, and the paint of each step of it."""
    return [q for _, part in parts for q in part], [paint for paint, part in parts for _ in part][1:]


def at_heights(line, *heights):
    """The points of a line of (radius, height) at these heights, so that a band of paint ends exactly there."""
    return [(a[0] + (b[0] - a[0]) * (z - a[1]) / (b[1] - a[1]), z) for z in heights for a, b in zip(line, line[1:]) if a[1] < z <= b[1]]


def inward(line, k):
    """A closed line, anticlockwise, with every point moved k to its inside."""
    out = []
    for a, q, b in zip(line[-1:] + line[:-1], line, line[1:] + line[:1]):
        x, y = b[0] - a[0], b[1] - a[1]
        out.append((q[0] - y / hypot(x, y) * k, q[1] + x / hypot(x, y) * k))
    return out


def on_wall(p, at, r, shape):
    """Draws a flat plate and bends it round an upright pan of radius r. at: degrees round the pan."""
    start = len(p.points)
    shape()
    c, s = cos(radians(at)), sin(radians(at))
    for q in p.points[start:]:
        side = q.y * c - q.x * s
        q.x, q.y = q.x - c * side * side / (2 * r), q.y - s * side * side / (2 * r)


@draw('saucepan')
def saucepan(p: Prop):
    """A steel pan with a thick base and a rolled rim. A riveted steel neck holds the moulded grip off the heat."""
    steel, grip = '#C9D2D8', '#262428'
    p.turn((0, 0, 0), spun(84, 7, (88.4, 90), 94, 99, 4.4, (81, 83), 9.4), steel, n=64)

    plate = turned(x=90, z=90)                                 # stands on the wall and looks along +x
    on_wall(p, 0, 90, lambda: p.slab((90.2, 0, 74), oblong(46, 30, 11, 6), 4.4, 1.6, steel, plate))
    for a in (-10.2, 10.2):
        p.screw((92.2 * cos(radians(a)), 92.2 * sin(radians(a)), 74), 4, steel, turned(x=90, z=90 + a), slot=False)
    lean = turned(y=81.8)                                      # the way the handle rises
    neck = [(0, 0), (12, 0), (9, 5), (8.6, 20), (11.4, 26), (12.8, 28), (12.8, 31.5), (11, 32.5), (0, 32.5)]
    p.turn((90, 0, 76.2), soft(neck, 1.6, 3), steel, lean, 28)

    # Fat in the palm, slim for the fingers, and wide again round the hole that it hangs by.
    swell = curve([(119, 10.6), (136, 11.9), (156, 12.6), (178, 11.7), (199, 10.8), (217, 11.6), (230, 12.6), (239, 11.9),
                   (244.6, 8.6), (246.8, 3.4)], 3)
    rise = lambda x: (x, 0, 76.4 + (x - 88) * (.156 - .0001 * (x - 88)))
    p.cut(lambda q: q.tube([rise(x) for x, _ in swell], [r for _, r in swell], grip, 24, .88, (0, 1, 0)),
          lambda q: q.slab((228, 0, 96), oblong(17, 8.4, 4.2, 6), 50, 0, grip), 1.5)


@draw('stock_pot')
def stock_pot(p: Prop):
    """A cook's pot: the same spun body with a pressed bead under the rim, and a bent rod riveted to each side."""
    steel, iron = '#B9C2C7', '#59636A'
    p.turn((0, 0, 0), spun(139, 9, (145, 146), 153, 216, 5.6, (140, 140), 14, ribs=(194,)), steel, n=80)
    lean = degrees(asin(48 / 146))
    for side in (0, 180):
        c = cos(radians(side))
        p.tube(soft([(c * 136.5, -48, 165.5), (c * 190, -48, 165.5), (c * 190, 48, 165.5), (c * 136.5, 48, 165.5)], 26, 8), 7.5, iron, 16)
        for a in (side - lean, side + lean):
            face, x, y = turned(x=90, z=a + 90), cos(radians(a)), sin(radians(a))
            on_wall(p, a, 146, lambda: p.slab((x * 146.6, y * 146.6, 165.5), oblong(30, 48, 14, 5), 5, 1.8, iron, face))
            weld = [(12.6, -1.6), (12.4, .6), (11.4, 2.6), (9.4, 4.4), (6, 5.7), (0, 6.2)]
            p.turn((x * 148.6, y * 148.6, 165.5), weld, iron, turned(y=90, z=a), 20)
            for z in (-17, 17):
                p.screw((x * 149, y * 149, 165.5 + z), 4.8, steel, face, slot=False)


@draw('berry_pie')
def berry_pie(p: Prop):
    """A glazed dish, a crust pinched into fat pleats that lean over like a rope, a woven lattice, and berries in their syrup."""
    dish, syrup, crust, pastry = '#6888D4', '#C12849', '#E28B38', '#FFCA69'
    berries = ('#A5163F', 'china'), ('#76102F', 'china')           # china, because they shine
    p.turn((0, 0, 0), [(0, 3), *soft([(90, 3), (92, 0), (105, 0), (109, 4), (130, 37), (135.6, 42.4)], [0, 1, 4, 6, 9, 0], 3),
                       *arc((139.8, 48.2), 5.2, -84, 126, 7), (133, 51), (124, 51)], dish, n=60)

    # The crust: a dome of dough with a crease between the pleats. Its points follow the creases, so they stay sharp.
    pleats, ups = 28, (-62, -30, -4, 22, 48, 72, 96, 122, 150, 186)
    rings = []
    for i, up in enumerate(ups):
        a, ring = radians(up), []
        wide, high = cos(a) * (16.5 if up < 90 else 15), sin(a) * (18 if 0 < up < 180 else 14)
        deep = .37 * min(1, (up + 62) / 45, (212 - up) / 70)
        for k in range(pleats):
            for f in (0, .05, .16, .33, .52, .72, .89):
                full = 1 - deep * (1 - (1 - abs(2 * f - 1) ** 2.2) ** (1 / 2.2) * (1 + .05 * sin(k * 2.4)))
                turn = tau / pleats * (k + f + .1 * i + .12 * sin((k + f) * tau * 5 / pleats))          # no two pleats are the same
                r = 120 + wide * full
                ring.append((cos(turn) * r, sin(turn) * r, 62 + high * full))
        rings.append(ring)
    p.loft(rings, crust, caps=False)

    def level(x, y):                                               # the filling is a little higher in the middle
        return 73.4 - 4.5 * (x * x + y * y) / 104 ** 2
    p.turn((0, 0, 0), [(r, level(r, 0) - 6) for r in (112, 75, 38, 0)], syrup, n=40)
    # The lattice: each strip runs over one and under the next. Its ends dip under the crust.
    side = [(12, -9), (12.2, -.4), (11.2, 1.5), (8.4, 2.6), (0, 3.4), (-8.4, 2.6), (-11.2, 1.5), (-12.2, -.4), (-12, -9)]
    for way in (0, 1):
        for i in range(-2, 3):
            far = (110 ** 2 - max(0, 48 * abs(i) - 12) ** 2) ** .5
            steps, rows = round(far / 4), []
            for s in range(steps + 1):
                along = far * (2 * s / steps - 1)
                wave = cos(pi * along / 48) * (-1) ** (i + way)
                dip = 6 if s in (0, steps) else 0
                row = [(along, 48 * i + across, up - dip + 2.7 * wave * (1.3 - .3 * wave * wave)) for across, up in side]
                rows.append([(-y, x, z + level(x, y)) if way else (x, y, z + level(x, y)) for x, y, z in row])
            p.sheet(rows, pastry)
    for k in range(16):                                            # four berries in each window of the lattice
        for n, (x, y, r) in enumerate(((-5.4, -5.6, 7.6), (6.6, -5.8, 6.4), (-6.2, 6.6, 6.2), (5.2, 5.8, 7.2))):
            c, s = cos(k * 2.3), sin(k * 2.3)
            x, y = -72 + 48 * (k % 4) + x * c - y * s, -72 + 48 * (k // 4) + x * s + y * c
            if hypot(x, y) < 98:
                round_ = [(r * cos(radians(e)), r * sin(radians(e))) for e in (-6, 30, 60)] + [(0, r)]
                p.turn((x, y, level(x, y) - 6.6 + sin(k * 3.3 + n)), round_, berries[(k + n) % 3 == 0], turned(12 * sin(k + n), 12 * cos(k)), 12)


@draw('tea_tray')
def tea_tray(p: Prop):
    """An oval tray: a coved edge under a rolled brass rim, an inlaid line, and brass brackets with a turned grip."""
    wood, brass = '#BC763C', '#FFCA54'
    start = len(p.points)
    p.turn((0, 0, 0), *bands((wood, [(0, 2.4), *soft([(94, 2.4), (96, 0), (107, 0), (109, 2.6), (122, 7), (130, 17)], [1, 1.5, 1.5, 2, 9, 0], 3)]),
                             (brass, [*arc((129.4, 20.6), 4.5, -62, 205, 12)]),
                             (wood, [*soft([(125.2, 17.6), (121, 9), (108, 6), (101.6, 6)], [0, 9, 9, 0], 4)]),
                             (brass, [(99, 6)]), (wood, [(0, 6)])), n=112)
    for q in p.points[start:]:                       # a circle becomes an oval, and its rim keeps one width all round
        q.y *= 1 + 167 / max(hypot(q.x, q.y), 1)
    arm = curve([(57.4, 266, 20.6), (58, 280, 23.4), (57.8, 296, 29), (55.6, 312, 35.8), (49, 322.6, 39.9), (39, 326, 40.8)], 4)
    grip = curve([(7.2, -33.4), (7.9, -31), (7.1, -28.6), (7.6, -22), (8.4, -10), (8.6, 0), (8.4, 10), (7.6, 22), (7.1, 28.6), (7.9, 31), (7.2, 33.4)], 3)
    for end in (-1, 1):
        for side in (-1, 1):                         # a sleeve on the rim, an arm that grows out of it, and a cap for the grip
            rim = [(side * 129.4 * cos(radians(a)), end * 296.4 * sin(radians(a)), 20.6) for a in range(60, 69)]
            p.tube(rim, [5, 6.2, 6.7, 6.8, 6.8, 6.8, 6.7, 6.2, 5], brass, 16)
            p.tube([(side * x, end * y, z) for x, y, z in arm], [4.6, 5.8, 6.3, 6.2, 6, 5.8, 5.6, 5.5, *[5.3] * 13], brass, 14)
            p.turn((side * 34, end * 326, 40.8), soft([(0, 0), (8.2, 0), (8.2, 5), (6.6, 7.4), (0, 7.4)], 1.4, 3), brass, turned(y=side * 90), 20)
        p.turn((0, end * 326, 40.8), [(0, -35), (6.6, -35), *grip, (6.6, 35), (0, 35)], wood, turned(y=90), 20)


def prize_cup(p):
    """A cup for a trophy case: a stepped foot, a knop on the stem, a bowl with fat flutes under a smooth wall, a lid and scrolled handles."""
    gold = '#FFF3D9'
    foot = soft([(41, 4), (43, 0), (48, 0), (48, 6), (42, 7.4), (41.4, 13)], [1.4, 1.4, 3, 2.4, 1.4, 0], 2)
    p.turn((0, 0, 0), [(0, 4), *foot, *curve([(41.4, 13), (31, 16.4), (19, 21.4), (12.4, 29)], 3)[1:], *arc((11, 36), 5.6, -58, 58, 6), (11.6, 44), (12, 48)], gold, n=48)
    start, lobes = len(p.points), 16
    bowl = at_heights(curve([(20, 45), (40, 50), (56, 59), (66.6, 71), (71, 84), (72, 94)], 10),
                      46, 48, 51, 55, 59.5, 64, 68, 70.5, 72.5, 74.5, 76.5, 78.5, 83, 88, 94)
    p.turn((0, 0, 0), [(8, 44), (20, 45), *bowl, *arc((72.6, 99.4), 4.4, -72, 90, 6), (60, 103.8)], gold, n=6 * lobes)
    for q in p.points[start:]:                        # the flutes swell out of the wall. Each has a round top, and a crease on both sides
        lobe = abs(cos(lobes / 2 * atan2(q.y, q.x))) ** .4
        k = 1 + max(0, min(1, (q.z - 44) / 8, (70.5 + 7 * lobe - q.z) / 3.5)) * (.12 * lobe - .07)
        q.x, q.y = q.x * k, q.y * k
    dome = curve([(62, 110), (50, 114.6), (32, 119.6), (17, 122.6), (9, 126.4)], 3)
    p.turn((0, 0, 0), [(60, 103.4), *soft([(68, 103.4), (70, 105), (69.4, 109), (62, 110)], [0, 1.6, 2.4, 0], 2), *dome[1:]], gold, n=60)
    p.turn((0, 0, 0), [(9, 126.4), *arc((10, 129.4), 2.8, -70, 70, 4), (6, 133.6), *arc((0, 141.4), 7.6, -52, 90, 8)], gold, n=24)
    # A handle goes from the rim up and out, down to the bowl, and in to a curl.
    way = curve([(58, 95), (74, 99.6), (89, 103), (100, 93.4), (99.8, 78), (90.6, 65), (77.6, 58.6), (67.4, 62.4), (66.6, 71.4), (73, 76.4), (79.4, 71.6)], 5)
    for side in (-1, 1):
        p.tube([(side * x, 0, z) for x, z in way], [5.4 - 2.6 * max(0, k - 25) / 25 for k in range(51)], gold, 12, .84, (0, 1, 0))
        p.ball((side * 79.4, 0, 70.4), 4.6, gold, 14)


@draw('sugar_pot')
def sugar_pot(p: Prop):
    """A squat china bowl on a foot: a painted band between two lines, pulled handles, and a lid with a brim and a round knob."""
    if p.plain:                                       # the school shows it all in gold, in a trophy case
        return prize_cup(p)
    cream, teal = '#FFF3D9', '#348F91'
    belly = curve([(43.4, 11), (49, 17), (61, 25.6), (71, 36), (76.4, 49), (76, 62), (70, 74.6), (62.4, 84), (59.6, 90)], 8)
    at = lambda *heights: at_heights(belly, *heights)
    foot = soft([(33, 4), (35, 0), (45.4, 0), (45, 6.4), (43.4, 11)], [2, 1.4, 2.4, 3, 0], 3)
    lip = soft([(59.6, 90), (61.4, 93), (65.6, 98.4), (63, 99.8), (50, 99.8)], [0, 4, 1.4, 1, 0], 3)
    p.turn((0, 0, 0), *bands((cream, [(0, 4), *foot, *at(14, 18, 23, 28.4)]), (teal, at(30.6)), (cream, at(34.4)), (teal, at(39, 44, 49, 54, 58, 62)),
                             (cream, at(65.8)), (teal, at(68)), (cream, at(72, 76, 80, 84, 87, 90)), (teal, lip[1:])), n=56)
    dome = curve([(68.8, 105), (62.4, 109), (60, 110.2), (48, 115.6), (30, 121.6), (13, 126)], 3)
    brim = [(50, 99.6), *soft([(65, 99.8), (69.4, 100.4), (68.8, 105)], [1, 1.8, 0], 3)]
    p.turn((0, 0, 0), *bands((cream, [*brim, *dome[1:4]]), (teal, dome[4:7]), (cream, [*dome[7:], (0, 127)])), n=56)
    knob = [(13.4, 125.4), (10.8, 128), (10.2, 130.6), (13, 133.4), (16.4, 136.2), (17.6, 139.8), (16.6, 143.6), (12.6, 147), (6.6, 148.7), (0, 149)]
    p.turn((0, 0, 0), curve(knob, 3), teal, n=32)
    way = curve([(58, 80), (70, 87.4), (85, 91), (97, 84.6), (98.4, 71), (91, 58.6), (79, 51), (68, 47.6)], 5)
    fat = [6.4 + 4 * max(0, abs(k / 17.5 - 1) * 1.9 - .9) ** 1.6 for k in range(36)]                  # a handle flows out of the wall at both ends
    for side in (-1, 1):
        p.tube([(side * x, 0, z) for x, z in way], fat, cream, 16, .84, (0, 1, 0))


@draw('display_plate')
def display_plate(p: Prop):
    """An oval platter to look at: a rolled teal rim, an orange line, and a flower laid on thickly, with veins scratched into it."""
    cream, teal, orange = '#FFF7DF', '#268F97', '#E99D34'
    out = turned(y=90)                                # drawn flat, it looks along +x
    long = p.scale.y / p.scale.z
    start = len(p.points)
    back = soft([(60, 5), (63, 0), (74, 0), (77.5, 6.4), (99, 10), (127, 31), (133.4, 36)], [2, 2.6, 2.6, 5, 14, 20, 0], 3)
    p.turn((0, 0, 0), *bands((cream, [(0, 5), *back]),
                             (teal, [*arc((131.8, 38.8), 3.2, -60, 105, 7), (126, 41.2), (121, 39.4)]),
                             (cream, [(115, 35.6)]), (orange, [(109, 30.7)]),
                             (cream, [*soft([(109, 30.7), (89, 13), (70, 13)], [0, 22, 0], 6)[1:], (0, 13)])), out, 88)
    for q in p.points[start:]:                        # the rooms stretch it into an oval: its rim keeps one width all the same
        q.y *= (1 + 135 * (long - 1) / max(hypot(q.y, q.z), 1)) / long

    def spot(a, u, v=0):                           # u out along the direction a, v to its side
        c, s = cos(radians(a)), sin(radians(a))
        return u * c - v * s, u * s + v * c
    half = curve([(0, 77.2), (4.6, 76), (9, 72.8), (13.2, 67), (17, 58), (20.2, 46), (22.5, 33)], 2)      # half a petal: degrees, and how far out
    petals = [spot(a + b, u) for a in range(0, 360, 45) for b, u in [(-b, u) for b, u in half[:0:-1]] + half[:-1]]
    vein = curve([(33, 0), (43, 1.7), (54, 2.2), (62, 1.5), (64.6, 0), (62, -1.5), (54, -2.2), (43, -1.7)], 2, True)
    veins = [[spot(a, u, v) for u, v in vein] for a in range(0, 360, 45)]
    p.slab((13.2, 0, 0), petals, 1.8, .6, teal, out, veins, 2)
    p.turn((13.6, 0, 0), [(18.4, 0), (17.8, 1.4), (15, 2.4), (8, 3), (0, 3.2)], orange, out, 32)
    for a in range(0, 360, 45):
        p.turn((13, *spot(a + 22.5, 68)), [(4.4, 0), (3.9, .9), (2.4, 1.5), (0, 1.7)], orange, out, 14)


@draw('plate_rack')
def plate_rack(p: Prop):
    """A china rack like a niche: a boarded back in a bent and moulded frame, two shelves with a groove for plates, two scrolled brackets."""
    pale, wood, gold = '#FFD59A', '#A85636', '#FDBA4F'
    face = turned(x=90, z=90)                                   # drawn flat, it looks out of the wall
    arch = lambda y: 530 + 340 * max(0, 1 - (y / 460) ** 2) ** .5
    for k in range(10):                                         # ten boards, with a groove at each joint
        a = -460 + 92 * k
        cut = [(0, a), (21, a), (23.1, a + .9), (24, a + 3), *((24, a + d) for d in (6, 26, 46, 66, 86)),
               (24, a + 89), (23.1, a + 91.1), (21, a + 92), (0, a + 92), *((0, a + d) for d in (86, 66, 46, 26, 6))]
        p.loft([[(x, y, 100) for x, y in cut], [(x, y, arch(y)) for x, y in cut]], pale)
    # The frame: a big round and a small bead beside it. The bent arch stands on two posts, a small capital covers each joint.
    line = [(20.6, 3), (21, 30), *arc((5, 30), 16, 20, 165, 6), (-10.6, 30.6), *arc((-15.4, 27.6), 5.4, 50, 180, 3), (-20.8, 12), (-20, 3)]
    bend = [(-460 * cos(a), 530 + 340 * sin(a), -340 * cos(a), 460 * sin(a)) for a in (pi * i / 38 for i in range(39))]     # y, z, and which way is out
    path = [(-460, 106, -1, 0), *bend, (460, 106, 1, 0)]
    p.loft([[(x, y + n * ny / hypot(ny, nz), z + n * nz / hypot(ny, nz)) for n, x in line] for y, z, ny, nz in path], wood)
    for y in (-460, 460):
        p.stack((28, y, 522), [(-15, 47, 47, 5), (-9, 49, 49, 5), (3, 49, 49, 5), (8, 52, 55, 6), (15, 52, 55, 6)], wood, 1.8)
    # The keystone, with a raised field and a turned button.
    for high, low, wide, narrow, x, deep in ((893, 824, 37, 25, 28, 52), (884, 834, 26.6, 18, 54, 8)):
        p.slab((x, 0, 0), [(-narrow, low), (narrow, low), (wide, high), (-wide, high)], deep, 4 if deep > 9 else 2.4, wood, face)
    p.turn((57.6, 0, 860), soft([(11, 0), (11, 2.6), (8.6, 4), (7.4, 3), (6, 6), (0, 7.4)], [0, 1.4, 1.2, 1, 3, 0], 3), gold, turned(y=90), 24)
    for top in (140, 425):                                      # the groove in a shelf is for the edge of a standing plate
        rings = []
        for y, thin, deep in ((500, 4, 0), (499, 1.6, 0), (496, 0, 0), (490, 0, 0), (433, 0, 0), (430, 0, .4), (423, 0, 1)):
            line = soft([(24, thin - 36), (195 - thin, thin - 36), (195 - thin, -thin), (180, -thin)], [0, 8, 8, 0], 4)
            groove = (79, 0), (75.4, 0), (74.2, 1.2), (73.7, 3.2), (68, 3.7), (62.3, 3.2), (61.8, 1.2), (60.6, 0), (57, 0)
            line += [(x, -thin - z * deep) for x, z in groove] + [(24, -thin)]
            rings.append([(x, y, top + z) for x, z in line])
        p.loft([*rings, *([(x, -y, z) for x, y, z in ring] for ring in rings[::-1])], wood)
        p.slab((194.4, 0, top - 17.5), oblong(980, 11.4, 5.6), 11.2, 4, gold, face)
    scroll = curve([(8, 1.4), (22, 0), (37, 5), (45, 19), (52, 40), (68, 58), (94, 70), (124, 77), (143, 85)], 5)
    foot = [(3, 110), (3, 60), (3, 7), *scroll, (145.6, 90), (148.6, 92.4), (152.6, 93), (154, 96), (154, 110)]
    edge = [(21 - 3.6 * (1 - cos(radians(a))), 3.6 * (1 - sin(radians(a)))) for a in (0, 30, 60, 90)]             # a round edge: how far out, how far in
    for y in (-397, 397):
        p.loft([[(x, y + across, z) for x, z in inward(foot, k)] for across, k in [(-d, k) for d, k in edge] + edge[::-1]], wood)
