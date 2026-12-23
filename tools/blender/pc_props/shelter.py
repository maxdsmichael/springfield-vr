"""The neighbours' garden shelter: its brick steps, the air intake on the lawn, the benches and the provisions."""
from math import cos, degrees, hypot, pi, radians, sin, tau
from random import Random

from . import draw
from .kit import Prop, arc, curve, oblong, soft, turned

FRONT = turned(x=90)                      # a plate drawn flat stands up and looks at -y
ALONG = turned(x=90, z=90)                # an outline of (y, z) points, pulled out along x
RUBBER = ('#2F333B', 'rubber')
TAB = ('#8792A0', 'steel')
CHROME = ('#C9CDD2', 'chrome')
WIDE = {'A': 1.0, 'B': .7, 'E': .6, 'N': .93, 'P': .65, 'S': .58}         # the letters of a label, for each mm of their height


# ---------- the provisions ----------

def tin(p: Prop, word, colour, spots=()):
    """A food tin: a rolled seam at each end, a ring pressed into the wall beside it, a lid that tears off along its score
    line, and a paper label wound around once, so that its end lies over its start at the back. spots: how far left and right
    of the middle a small lozenge is printed."""
    steel, cream, ink = '#BFC7CF', '#FFEBAA', '#413343'
    n, wall = 44, 42.4
    seam = [(43.8, .7), (45, 2), (45, 5.4), (43.8, 7.1), (wall, 7.5), (wall, 8.6), (43.6, 9.7), (43.6, 11.3), (wall, 12.4)]
    body = [(0, 4.4), (31, 4.4), (32.2, 3.2), (34.4, 4.4), (39.4, 4.4), (40.3, 1), (41.8, 0), *seam, *((r, 118 - z) for r, z in reversed(seam)),
            (42.2, 118), (40.8, 117.3), (40, 112.6), (39.2, 111.4), (37.9, 111.4), (36.9, 113)]
    score = [(35.2, 113), (34.6, 112.2), (34, 113)]
    p.turn((0, 0, 0), [*body, *score, (30.6, 113), (29.7, 113.7), (28, 113.7), (27.1, 113), (0, 113)], [steel] * len(body) + [TAB] * 2 + [steel] * 5, n=n)

    on = lambda a, r, z: (sin(a) * r, -cos(a) * r, z)                  # a point of the wall, a is 0 at the front
    paper = lambda a: wall + .2 + .45 * (a + pi) / tau
    turns = [-pi + tau * k / n for k in range(n + 1)]
    for paint, *rows in ((colour, (13.6, 0), (14, 1), (19, 1)), (cream, (19, 1), (26, 1)), (colour, (26, 1), (88, 1)),
                         (cream, (88, 1), (95, 1)), (colour, (95, 1), (104, 1), (104.4, 0))):
        p.sheet([[*(on(a, paper(a) if out else wall - .1, z) for a in turns), on(pi, wall, z)] for z, out in rows], paint)

    # What is printed lies a hair above the paper, and its edges go down into it. top: the upper half of a shape.
    def printed(x, top, lift, paint):
        wide, high = top[-1][0], max(z for _, z in top)
        p.sheet([[on((x + q * (1 + more / wide)) / wall, paper((x + q) / wall) + up, 57 + side * z * (1 + more / high)) for q, z in top]
                 for side, more, up in ((-1, .4, -.12), (-1, 0, lift), (1, 0, lift), (1, .4, -.12))], paint)

    printed(0, [(-47 * cos(pi * k / 24), 25 * max(sin(pi * k / 24), .006)) for k in range(25)], .35, cream)
    p.sheet([[on((43 + more) * sin(tau * k / 48) / wall, paper(sin(tau * k / 48)) + up, 57 + (21 + more) * cos(tau * k / 48)) for k in range(49)]
             for more, up in ((-.2, .2), (0, .5), (1, .5), (1.2, .2))], colour)
    for x in spots:
        printed(x, sorted(q for q in soft([(-5.8, 0), (0, -9), (5.8, 0), (0, 9)], 1.6, 3, closed=True) if q[1] > 0), .5, colour)
    # The letters one by one: set as a word they touch each other.
    x, skin = -(15 * sum(WIDE[letter] for letter in word) + 2 * (len(word) - 1)) / 2, paper(0) + .4
    for letter in word:
        p.text((0, 0, 57), letter, 15, .3, ink, turned(z=degrees((x + 7.5 * WIDE[letter]) / skin)), .025, skin)
        x += 15 * WIDE[letter] + 2

    ring = soft([(-6.5, 7.5), (6.5, 7.5), (9, -2), (11, -14), (9.5, -28), (-9.5, -28), (-11, -14), (-9, -2)], [5, 5, 12, 14, 9, 9, 14, 12], 4, closed=True)
    hole = soft([(-6.2, -7), (6.2, -7), (7.2, -16), (5.5, -23.5), (-5.5, -23.5), (-7.2, -16)], [3, 3, 6, 5, 5, 6], 3, closed=True)
    p.slab((0, 22, 114.6), ring, 2.2, 1, TAB, turned(x=-4), [hole])
    p.turn((0, 22, 115), [(4.2, 0), (4.2, 1.2), (3.3, 2), (0, 2.3)], steel, n=16)


@draw('shelter_beans')
def beans(p: Prop):
    tin(p, 'BEANS', '#D75336')


@draw('shelter_peas')
def peas(p: Prop):
    tin(p, 'PEAS', '#5EA257', (-34.6, 34.6))


@draw('shelter_cup')
def cup(p: Prop):
    """A moulded drinking cup: a rolled rim, a raised band and a ring to stand on. The inside keeps its size: the
    game measured there how much water it holds."""
    cream, teal, n = '#FBF6E8', '#4F8C94', 60
    p.turn((0, 0, 0), [(0, 2), (2.2, 2), (2.8, 2.6), (27, 2.6), (28.6, 2), (29.6, .5), (30.6, 0), (32.2, 0), (33.4, .7), (35, 4.6), (36, 9),
                       (38, 30), (42, 83.4), (42.9, 84.8), (43.2, 86.4), (43.6, 99), (40, 99), (33.3, 12.6), (32.5, 10), (30.2, 9), (0, 9)], cream, n=n)
    p.turn((0, 0, 0), [(37.6, 29.4), (38.8, 29.9), (39.2, 31), (39.6, 35), (39.3, 36.1), (38.3, 36.6), (37.6, 29.4)], teal, n=n)
    p.turn((0, 0, 0), [(40, 98.6), (40.1, 101.2), (41.2, 102.7), (42.6, 103), (44.1, 102.4), (45, 100.8), (45, 98.8), (44.2, 97.5), (42.9, 97.1), (40, 98.6)], teal, n=n)


# ---------- the benches ----------

@draw('shelter_bench')
def bench(p: Prop):
    """Four seat boards and two back boards on three hoops of bent steel pipe, held by round-headed bolts."""
    steel, deep, pale = '#435663', '#C68547', '#D79A5E'
    k = p.scale.x / p.scale.z            # the shorter bench is squeezed along its length, but its pipes stay round

    def board(y0, y1, z0, z1, radii, paint):
        p.slab((0, 0, 0), soft([(y0, z0), (y1, z0), (y1, z1), (y0, z1)], radii, closed=True), 2560, 10, paint, ALONG)

    for i in range(4):
        board(-263 + 111 * i, -160 + 111 * i, 390, 441, [12, 8, 12, 22] if not i else [8, 8, 12, 12], pale if i % 2 else deep)
    for low in (530, 700):
        board(150, 193, low, low + 146, [14, 10, 10, 14], deep)
    for x in (-1120, 0, 1120):
        hoop = [(-210, 384), *arc((-122, 115), 88, 180, 270, 9), *arc((122, 115), 88, 270, 360, 9), (210, 838)]
        p.tube([(x, y, z) for y, z in hoop], 23 / k, steel, 24, flat=k)
        p.tube([(x, -200, 362), (x, 205, 362)], 17 / k, steel, 18, flat=k)
        p.box((x, -45, 385), (60 / k, 420, 9), 2, steel)
        for y in (-1, 1):
            p.tube([(x, y * 192, 362), (x, y * 176, 362)], 21 / k, steel, 18, flat=k)                    # the weld
            p.tube([(x, y * 52, 27), (x, y * 118, 27)], 27 / k, RUBBER, 24, flat=k)                      # a shoe
        p.turn((x, 210, 834), [(0, 0), (24.5, 0), (24.5, 5), (22, 9), (15, 11.5), (0, 12)], RUBBER, oval=(1 / k, 1), n=24)
        head = [(18, -1), (18, 1), (16.4, 2.2), (13, 2.2), (12, 4.6), (7.5, 6.8), (0, 7.4)]
        for i in range(4):
            p.turn((x, -211.5 + 111 * i, 441), head, steel, oval=(1 / k, 1), n=20)
        for z in (603, 773):
            p.turn((x, 150, z), head, steel, FRONT, oval=(1 / k, 1), n=20)
            p.turn((x, 231, z), [(13, 0), (13, 2.5), (9, 3), (9, 6), (6.5, 9), (0, 10)], steel, turned(x=-90), oval=(1 / k, 1), n=16)


# ---------- the steps ----------

@draw('shelter_vent')
def vent(p: Prop):
    """The air intake on the lawn: a flanged pipe of riveted sheet, three louvres on rods around a dark screen, a spun hood."""
    zinc, dark, black, red = '#96A4BC', '#475372', '#2D2940', '#C95347'
    p.turn((0, 0, 0), soft([(0, 0), (175, 0), (175, 41), (160, 44), (0, 44)], [0, 4, 9, 4, 0], 3), dark)
    p.turn((0, 0, 0), soft([(100, 40), (165, 40), (165, 49), (100, 49)], [0, 0, 3.5, 0], 2), zinc)
    p.turn((0, 0, 0), soft([(98, 47), (130, 47), (118, 57), (116, 66), (116, 87), (111, 93), (98, 93)], [0, 0, 8, 8, 5, 5, 0], 2), dark, n=72)
    p.turn((0, 0, 0), [(100, 60), (100, 146), (102.6, 149), (103.4, 154), (102.6, 159), (100, 162), (100, 612)], zinc)
    p.turn((0, 0, 0), soft([(98, 603), (112, 607), (125, 612), (126, 618), (126, 632), (122, 640), (88, 642)], 4, 2), zinc, n=72)
    for z in (658, 703, 748):
        lip = arc((136.6, z + 3), 3.2, 59, -121, 4)
        p.turn((0, 0, 0), [(100.4, z + 28.2), *lip, (97.2, z + 22.7), (100.4, z + 28.2)], [zinc] * 4 + [dark] * 3, n=72)
    p.loft([[(cos(tau * i / 80) * (90 - 3 * (i % 2)), sin(tau * i / 80) * (90 - 3 * (i % 2)), z) for i in range(80)] for z in (636, 850)], black)
    side = radians(-25)                    # where the sheet of the pipe laps over itself
    out = lambda a, r, z: (cos(side + a) * r, sin(side + a) * r, z)
    p.sheet([[out(a / 100, r + more, z) for a, r in ((-15, 99), (-14, 102.2), (-7, 102.4), (0, 102.5), (7, 102.4), (14, 102.2), (15, 99))]
             for z, more in ((90, 0), (146, 0), (149, 2.6), (154, 3.4), (159, 2.6), (162, 0), (606, 0))], zinc)
    for z in (124, *range(196, 580, 74)):
        p.turn(out(0, 102.2, z), [(6.5, -.6), (6.2, 1.2), (4.4, 2.8), (0, 3.6)], zinc, turned(x=90, z=90 - 25), n=14)
    for i in range(6):
        a = tau * (i + .5) / 6
        p.tube([(cos(a) * 114, sin(a) * 114, 634), (cos(a) * 114, sin(a) * 114, 830)], 5, dark)
        a = tau * i / 6
        spot = (cos(a) * 146, sin(a) * 146)
        p.turn((*spot, 48.5), [(0, 0), (19, 0), (19, 2.5), (17.5, 3.6), (0, 3.6)], dark, n=20)
        p.slab((*spot, 57), soft([(13.5 * cos(b), 13.5 * sin(b)) for b in (tau * s / 6 + a for s in range(6))], 3, 2, closed=True), 11, 2.2, dark)
    dome = curve([(188, 801), (189.5, 812), (187, 822), (174, 836), (146, 854), (108, 871), (66, 883), (30, 888), (0, 889)], 3)
    p.turn((0, 0, 0), [(184, 806), *arc((186, 796), 5, 190, 395, 7), *((q[0], q[1]) for q in dome)], red)
    p.turn((0, 0, 0), [(80, 846), (130, 844), (166, 829), (180, 812), (182.5, 794)], dark, n=80)
    p.turn((0, 0, 0), [(16, 885), (16, 889.5), (11, 890.5), (11, 895), (8, 899), (0, 900.5)], dark, n=24)


def letters():
    """The letters of the sign, 84 tall with strokes of 15: the outline and the hole of each, from its lower left corner."""
    line = [(31 + 23.5 * cos(radians(a)), 59.2 + 17.3 * sin(radians(a))) for a in range(20, 271, 10)]
    line += [(62 - x, 84 - z) for x, z in line[-2::-1]]                 # the lower half of an S is the upper one upside down
    left, right = [], []
    for i, (x, z) in enumerate(line):
        (ax, az), (bx, bz) = line[max(i - 1, 0)], line[min(i + 1, len(line) - 1)]
        k = 7.5 / hypot(bx - ax, bz - az)
        left.append((x - (bz - az) * k, z + (bx - ax) * k))
        right.append((x + (bz - az) * k, z - (bx - ax) * k))
    ends = [3, *[0] * (len(line) - 2), 3]
    e = [(0, 0), (54, 0), (54, 15), (15, 15), (15, 35), (47, 35), (47, 49), (15, 49), (15, 69), (54, 69), (54, 84), (0, 84)]
    return {
        'S': (62, left + right[::-1], ends + ends, None),
        'H': (62, [(0, 0), (15, 0), (15, 35), (47, 35), (47, 0), (62, 0), (62, 84), (47, 84), (47, 50), (15, 50), (15, 84), (0, 84)], 3, None),
        'E': (54, e, 3, None),
        'L': (51, [(0, 0), (51, 0), (51, 15), (15, 15), (15, 84), (0, 84)], 3, None),
        'T': (58, [(21.5, 0), (36.5, 0), (36.5, 69), (58, 69), (58, 84), (0, 84), (0, 69), (21.5, 69)], 3, None),
        'R': (62, [(0, 0), (15, 0), (15, 31), (26, 31), (43, 0), (61, 0), (41, 33), (59, 42), (59, 84), (0, 84)], [3, 3, 3, 3, 3, 3, 4, 18, 24, 3],
              soft([(15, 45.5), (44, 45.5), (44, 69.5), (15, 69.5)], [3, 11, 11, 3], 6, closed=True)),
        '-': (28, [(0, 34.5), (28, 34.5), (28, 49.5), (0, 49.5)], 3, None),
        'I': (15, [(0, 0), (15, 0), (15, 84), (0, 84)], 3, None),
        'N': (62, [(0, 0), (15, 0), (15, 55), (46, 0), (62, 0), (62, 84), (47, 84), (47, 29), (16, 84), (0, 84)], 3, None)}


@draw('shelter_sign')
def sign(p: Prop):
    """A pressed steel sign: a bead around the edge, raised letters, and a comet that dives past them."""
    ink, paper, teal, yellow, coral = '#2B2926', '#FBF6E8', '#4F8C94', '#E8B23A', '#E06754'
    p.slab((0, -4.5, 97), oblong(1000, 194, 36, 8), 9, 3, ink, FRONT)
    p.slab((0, -9, 97), oblong(966, 160, 25, 8), 2.4, .8, teal, FRONT)
    p.tube([(x, -8, 97 + z) for x, z in oblong(974, 168, 27, 8)], 5, paper, 10, closed=True)
    x, shapes = -288, letters()
    for letter in 'SHELTER-INI':
        wide, outline, radii, hole = shapes[letter]
        p.slab((x, -11, 55), soft(outline, radii, 8 if hole else 3, closed=True), 3.4, 1.1, paper, FRONT, [hole] if hole else ())
        x += wide + (12 if letter == 'L' else 19.6)
    tail = [*curve([(-328, 121), (-352, 131), (-392, 142), (-438, 159)], 4), *curve([(-438, 159), (-414, 136), (-388, 110)], 4)[1:],
            *curve([(-388, 110), (-406, 103), (-431, 97)], 3)[1:], *curve([(-431, 97), (-402, 78), (-354, 63)], 4)[1:]]
    p.slab((0, -10, 0), tail, 2.6, 1, yellow, FRONT)
    p.turn((-340, -9, 92), [(0, 0), (38, 0), (38, 2.4), (37.2, 3.2), (34, 3.8), (18, 4.6), (0, 4.8)], coral, FRONT, 44)
    p.turn((-328, -11, 81), [(0, 0), (20, 0), (20, 2.4), (19.2, 3.2), (16, 3.8), (8, 4.3), (0, 4.4)], paper, FRONT, 36)
    for x in (-460, 460):
        p.turn((x, -10, 97), [(0, 0), (12, 0), (12, 1), (10.6, 1.9), (0, 1.9)], ink, FRONT, 24)
        p.screw((x, -11.8, 97), 8, CHROME, FRONT)


@draw('shelter_bricks', 'shelter_pier')
def brickwork(p: Prop):
    """Bricks laid in a running bond, no two quite the same, with sunk joints. A few have faded in the sun.
    The joints and the faded ones are where they were."""
    mortar, red, pale = '#6E4726', '#BC6A48', '#D08A66'
    wide, tall = p.hi.x, p.hi.z
    p.box((wide / 2, -2.4, tall / 2), (wide - 2, 4.8, tall), .5, mortar)
    chance = Random(5)
    for row in range(14):
        for x in range(-216 if row % 2 else 0, int(wide), 432):
            if wide - x < 20:
                continue
            left, right, low, high = x + 6 if x > 0 else 0, x + 426 if x + 432 < wide else wide, 180 * row + 6, 180 * row + 174
            some = lambda much: chance.uniform(-much, much)
            corners = [(min(max(a + some(1.5), 0), wide), b + some(1.5)) for a, b in ((left, low), (right, low), (right, high), (left, high))]
            radii = [chance.uniform(7, 15) for _ in corners]
            lean, tilt = some(.7), some(.6)
            rings = []
            for inset, deep in ((0, 7.6), (1.7, 1.7), (6, 0), (12, 0)):
                line = soft([(a + inset * s, b + inset * t) for (a, b), (s, t) in zip(corners, ((1, 1), (-1, 1), (-1, -1), (1, -1)))],
                            [max(r - inset, 1) for r in radii], 3, closed=True)
                rings.append([(a, -10.7 + deep + lean * (2 * a - left - right) / (right - left) + tilt * (b - low - 84) / 84, b) for a, b in line])
            p.loft(rings, pale if (int(x * .006) + 3 * row) % 7 == 1 else red)
