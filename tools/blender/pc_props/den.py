"""The den: the bowling corner, a keg, a crate of bottles, a stool, a playground ball and a punching ball."""
from math import cos, degrees, exp, pi, radians, sin, sqrt, tau

from mathutils import Vector

from . import draw
from .kit import Prop, curve, oblong, soft, turned

RUBBER = ('#2F333B', 'rubber')
CHROME = ('#C9CDD2', 'chrome')


def round_about(n):
    """n angles, once around."""
    return [tau * i / n for i in range(n)]


def flow(points, steps=5):
    """The line that a wood turner cuts. It runs near the points and bends evenly all the way (a B-spline), so a gloss
    slides over it without a kink. A line that ends on the axis goes round over the top."""
    p = [Vector(q) for q in points]
    after = Vector((-p[-2].x, p[-2].y)) if p[-1].x == 0 else 2 * p[-1] - p[-2]
    p = [2 * p[0] - p[1], *p, after]

    def at(a, b, c, d, t):
        return ((1 - t) ** 3 * a + (3 * t ** 3 - 6 * t * t + 4) * b + (3 * t + 3 * t * t - 3 * t ** 3 + 1) * c + t ** 3 * d) / 6
    return [at(*p[i:i + 4], k / steps) for i in range(len(p) - 3) for k in range(steps)] + [at(*p[-4:], 1)]


def scored(line, heights, deep=.7, wide=.7):
    """The same profile with a fine turned groove at each of these heights. Two colours that meet there get a clean edge."""
    out = [q for q in line if all(abs(q.y - z) > 1.8 * wide for z in heights)]
    for z in heights:
        i = next(i for i in range(1, len(out)) if out[i - 1].y <= z <= out[i].y)
        a, b = out[i - 1], out[i]
        at, way = a.lerp(b, (z - a.y) / (b.y - a.y)), (b - a).normalized()
        out[i:i] = [at - way * wide, at + Vector((-way.y, way.x)) * deep, at + way * wide]
    return out


# ---------- bowling ----------

PIN = [(32.4, 3.4), (45, 28), (57, 60), (59.5, 98), (53.5, 138), (37, 176), (22.5, 206), (20, 232), (27, 257), (40.4, 286), (28.8, 316), (0, 328)]


def pin(p, white, red, stripes, at=(0, 0, 0), turn=None, k=1.0, oval=(1, 1), n=56, steps=5):
    """A pin 324 mm tall from the lathe, with painted rings between fine grooves. It stands on the rim of a cupped foot."""
    line = [Vector(q) for q in ((0, 4), (14, 4), (18, 0), (27, 0), (29.8, .5), (31.6, 1.9))]
    line += scored(flow(PIN, steps), [9] + [z for s in stripes for z in s])
    paint = [red if any(a < (q.y + r.y) / 2 < b for a, b in stripes) else white for q, r in zip(line, line[1:])]
    p.turn(at, [(r * k, z * k) for r, z in line], paint, turn, n, oval)


@draw('practice_pin')
def practice_pin(p: Prop):
    """A turned pin: round head, slim neck with two red rings, full belly, a foot ring."""
    pin(p, '#FFF6DE', '#E94337', ((211, 229), (240, 253)))


@draw('bowling_sign')
def bowling_sign(p: Prop):
    """A rolled red frame around a teal board. A pressed star, three half-round pins and a domed ball stand out of it."""
    red, teal, yellow, cream, purple, dark = '#E14F3C', '#439AAB', '#FFC63B', '#FFFADE', '#713876', '#291D39'
    p.stand(turn=turned(x=90))                          # from here on x is right, y is up and z comes towards the eye
    ring = lambda d, z: [(cos(a) * (580 - d), sin(a) * (300 - d), z) for a in round_about(104)]
    p.loft([ring(d, z) for d, z in soft([(30, -16), (27, -22), (0, -22), (0, 25), (8, 38), (21, 39), (32, 30), (34, 12)], 6, 3)], red)
    p.loft([ring(d, z) for d, z in ((32, 12), (32, 23), (38, 25), (44, 25))], teal)
    p.loft([ring(d, z) for d, z in ((50, 24), (50.7, 26.3), (54.6, 26.3), (55.3, 24))], yellow, closed=True)       # a painted line

    star = soft([(cos(pi * k / 9) * (120 if k % 2 else 262), sin(pi * k / 9) * (115 if k % 2 else 230)) for k in range(18)],
                [11 if k % 2 else 7 for k in range(18)], 3, closed=True)
    p.loft([[(x * k - 160, y * k, z) for x, y in star] for k, z in ((1, 22), (1, 29), (.985, 31.5), (.02, 43))], yellow)
    for x, y, lean, high in ((-196, -22, .54, 38), (136, -23, -.5, 26), (-34, 38, .05, 38)):
        foot = Vector((x + sin(lean) * 158, y - cos(lean) * 158, high))
        pin(p, cream, red, ((196, 217),), foot, turned(x=-90, z=degrees(lean)), .969, (1, .52), 40, 3)

    def bores(q: Prop):
        for x, y in ((123, -37), (171, -24), (161, -82)):
            q.tube([(x, y, 57), (x, y, 90)], 15, dark, 28)
    dome = [(0, 6), (134, 6), *((134 * cos(radians(a)), 24 + 54 * sin(radians(a))) for a in range(0, 91, 9))]
    p.cut(lambda q: q.turn((184, -64, 0), dome[:-1] + [(0, 78)], purple, n=72), bores, 2)
    for x in (-502, 502):
        p.screw((x, 0, 25), 8, CHROME)
    p.stand(turn=turned(x=90, z=180))                   # its back, where two plates hang on nails in the wall
    for x in (-330, 330):
        p.slab((x, 70, 17), oblong(64, 30, 8), 2.4, .8, CHROME)
        p.slab((x, 73, 18.1), oblong(13, 13, 6.5), .6, .1, dark)
        p.slab((x, 66, 18.1), oblong(6, 18, 3), .6, .1, dark)
        for side in (-23, 23):
            p.screw((x + side, 70, 18.2), 4.4, CHROME)


@draw('practice_mat')
def practice_mat(p: Prop):
    """A roll-out lane of rubber: a bound edge with eyelets, red gutters, moulded boards, a foul line, dots and arrows."""
    edge, red, dark, pale = '#8B3A3C', '#EF6148', '#D58C51', '#E8AA60'
    p.slab((0, 0, 1.8), oblong(1212, 3092, 20), 3.6, 1, edge)
    outline = lambda d, z: [(x, y, z) for x, y in oblong(1220 - 2 * d, 3100 - 2 * d, 24 - d * .6, 10)]
    p.loft([outline(d, z) for d, z in ((0, 0), (0, 3), (1.4, 5), (5, 5.8), (22, 5.8), (25, 5), (26, 3))], edge, caps=False)
    for side in (-1, 1):
        p.slab((side * 550, 0, 4), oblong(50, 3040, 4), 2, .8, red)
        for y in (-1534.5, 1534.5):
            p.turn((side * 594.5, y, 0), [(7.2, 5.4), (6.8, 6.3), (5.2, 6.8), (3.6, 6.3), (3.1, 5.2)], ('#D9B44A', 'brass'), n=20)
            p.turn((side * 594.5, y, 0), [(0, 5), (3.7, 5), (3.7, 5.9), (0, 5.9)], RUBBER, n=12)
    for k in range(15):                                 # the old colours, each now three boards wide
        p.slab((68.8 * (k - 7), 0, 4), oblong(67, 3040, 2), 2, .7, pale if k // 3 % 2 else dark)
    p.slab((0, 872.5, 4.6), oblong(1162, 25, 2), 2, .6, edge)
    away = 1 if 'bedroom' in p.prop.get('name', '') else -1                  # the end where the pins stand
    for k in range(-3, 4):
        dart = soft([(0, 78), (22, -46), (0, -28), (-22, -46)], [5, 4, 3, 4], 3, closed=True)
        p.slab((137.6 * k, away * (150 - 78 * abs(k)), 4.8), [(x, y * away) for x, y in dart][::away], 1.4, .4, edge)
        if abs(k) < 3:
            p.turn((206.4 * k, -away * 1210, 4), [(0, 0), (13, 0), (13, 1.1), (12.4, 1.5), (0, 1.5)], edge, n=28)      # where the feet start


# ---------- drinks ----------

@draw('oak_keg')
def oak_keg(p: Prop):
    """Eighteen bent staves, each a board of its own, four riveted hoops, heads of plain boards let in below the rim, a bung."""
    dark, light, iron = '#B97032', '#D38D40', '#4F5060'
    belly = lambda z: 253 - 30 * (z / 320 - 1) ** 2
    widths = [1 + .13 * sin(2.4 * k) for k in range(18)]                     # a cooper takes each board as it comes
    heights = [0, 2, 6, 14, *range(48, 600, 56), 626, 634, 638, 640]
    turn = 0
    for k, w in enumerate(widths):
        half = pi * w / sum(widths)
        middle, turn, rings = turn + half, turn + 2 * half, []
        for z in heights:
            end = min(z, 640 - z)
            r, inside = belly(z) - max(0, 3 - end) * .8, belly(z) - 19 + max(0, 14 - end) * .55
            across = [(-half + mm / r, r - deep) for mm, deep in ((0, 3.6), (1.1, 1.3), (3.2, .3))] + [(-half * .35, r)]
            across += [(-a, q) for a, q in reversed(across)] + [(half * s, inside) for s in (1, .35, -.35, -1)]
            rings.append([(cos(middle + a) * q, sin(middle + a) * q, z) for a, q in across])
        p.loft(rings, light if k % 2 else dark)

    def band(low, tall, start=0, stop=tau, out=0.0, n=90):
        """A strip of iron that lies on the belly from one angle to the other."""
        whole, rings = stop - start > 6, []
        for i in range(n if whole else n + 1):
            a, thin = start + (stop - start) * i / n, 0 if whole or 0 < i < n else 1.2
            line = [(thin, -2), (thin, 1.8), (1 + thin, 3), (tall / 2, 3.1), (tall - 1 - thin, 3), (tall - thin, 1.8), (tall - thin, -2)]
            rings.append([(cos(a) * r, sin(a) * r, low + up) for up, d in line for r in [belly(low + up) + d + out - (thin if d > 0 else 0)]])
        p.loft(rings, iron, caps=not whole, closed=whole)

    for low, tall in ((9, 38), (134, 46), (452, 46), (593, 38)):
        band(low, tall)
        band(low, tall, radians(56), radians(72), 2.4, 6)                    # the end of the strip laps over its start
        for up in (.27, .73):
            z = low + tall * up
            p.turn((cos(radians(64)) * (belly(z) + 5), sin(radians(64)) * (belly(z) + 5), z),
                   [(6, -1), (6, .8), (4.8, 2.2), (2.6, 3), (0, 3.2)], iron, turned(y=90, z=64), 12)
    for up in (1, -1):
        for k in range(5):
            rings = []
            for mm, low in ((0, 3), (.9, 1), (2.9, 0), (14, 0), (28, 0), (41.8, 0), (55.6, 0), (69.6, 0), (80.7, 0), (82.7, 1), (83.6, 3)):
                x = 83.6 * k - 209 + mm
                y, z = sqrt(max(4, 213 ** 2 - x * x)), 320 + up * (296 - low)
                rings.append([(x, -y, z), (x, y, z), (x, y, 320 + up * 278), (x, -y, 320 + up * 278)])
            p.loft(rings, dark if k % 2 else light)
    p.turn((0, -76, 0), soft([(0, 612), (47, 612), (47, 624), (43.5, 640), (39, 643), (31, 643), (28, 640.5), (0, 640.5)], 2.4), dark, n=44)


@draw('bottle_crate')
def bottle_crate(p: Prop):
    """A nailed pine crate with hand holes, a lattice and a burnt-in mark, and eight brown bottles with crimped caps."""
    dark, light, glass, cap, nail = '#894329', '#CB743D', '#632E29', '#FFCA43', ('#5B5F6B', 'iron')
    for y in (-101, 0, 101):
        p.box((0, y, 15.5), (479, 97, 15), 2, dark, steps=1)
    outer = lambda d: oblong(259 - 2 * d, 103 - 2 * d, 8, 3)
    hole = lambda d: [(x, y + 9) for x, y in oblong(94 + 2 * d, 30 + 2 * d, 15 + d, 3)]
    face = [(outer, 0, 7.4), (outer, .8, 9.2), (outer, 2.6, 10), (outer, 4.5, 10), (hole, 4.5, 10), (hole, 2.6, 10), (hole, .8, 9.2), (hole, 0, 7.4)]
    wave = [(a, -1.5 * cos(12 * a)) for a in round_about(36)]                # the edge of a crown cap has twelve crimps
    for side in (-1, 1):
        p.box((side * 206, 0, 5), (56, 294, 10), 2, dark, steps=1)           # it stands on two battens
        p.box((side * 230, 0, 65.5), (20, 259, 85), 2.6, dark, steps=3)
        p.loft([[(side * 230 + x, y, z + 160.5) for y, z in line(d)] for line, d, x in face + [(f, d, -x) for f, d, x in face[::-1]]], dark, closed=True)
        for z in (63, 158):
            p.box((0, side * 140, z), (480, 20, 80), 3, light, steps=3)
            for x, up in ((x, up) for x in (-230, 230) for up in (-22, 22)):
                p.turn((x, side * 149.6, z + up), [(0, 0), (4.6, 0), (4, 1.3), (0, 2)], nail, turned(x=side * -90), 8)
        p.box((side * 106.5, 0, 92), (6, 262, 116), 1.4, light, steps=1)
        # The mark: a cap around a bottle, as a hot iron leaves it.
        p.loft([[(cos(a) * (r + w * k), side * y, 158 + sin(a) * (r + w * k)) for a, w in wave]
                for r, k, y in ((29, 1, 149.5), (29, 1, 150.5), (24, 0, 150.5), (24, 0, 149.5))], dark, closed=True)
        half = [(8, -17), (8, 2), (6.8, 6), (3.6, 9.5), (3, 17)]
        p.slab((0, side * 150, 158), half + [(-x, z) for x, z in half[::-1]], 1, 0, dark, turned(x=90))
    p.box((0, 0, 92), (6, 262, 116), 1.4, light, steps=1)
    p.box((0, 0, 91), (442, 6, 116), 1.4, light, steps=1)
    body = [(0, 24), (41.5, 24)] + flow([(41.5, 165), (42, 197), (39, 224), (23.5, 242), (16.4, 262), (14.6, 286), (15, 304)], 2)[2:]
    body += [(18, 304.5), (18.8, 308), (18, 311.5), (15, 313), (15, 319)]
    skirt = ((317.4, 16, .3), (317.4, 21.2, 1.3), (321.4, 20.6, 1.2), (326.4, 18.8, .4), (330.2, 15.6, 0), (331, 12.6, 0))
    for x in (-160, -53, 53, 160):
        for y in (-60, 60):
            p.turn((x, y, 0), body, glass, n=24)
            p.loft([[(x + cos(a) * (r + k * w), y + sin(a) * (r + k * w), z) for a, w in wave] for z, r, k in skirt], cap)


# ---------- the rest ----------

@draw('shop_stool')
def shop_stool(p: Prop):
    """A buttoned pad with a welt and a ribbed chrome band, four splayed legs in rubber feet, and a foot ring through their collars."""
    steel, red, n = '#555970', '#C0473B', 72
    circle = lambda r, z: [(cos(a) * r, sin(a) * r, z(a, r) if callable(z) else z) for a in round_about(n)]

    def top(a, r):
        """The button pulls the pad down, and eight soft folds run out from it."""
        fold = abs(cos(4 * a)) ** 6 * exp(-((r - 24) / 50) ** 2)
        return 602 - 10.4 * (r / 163) ** 5 - 8 * exp(-(r / 25) ** 2) - 3.6 * fold
    p.turn((0, 0, 0), flow([(167, 548), (172.5, 553), (177, 566), (174.5, 581), (164, 592)], 3), red, n=n)
    p.loft([circle(r, top) for r in (163, 156, 146, 132, 114, 95, 76, 59, 45, 34, 25, 17, 8)], red, caps=False)
    p.tube(circle(165, 591.4), 3, red, 10, ref=(0, 0, 1), closed=True)
    p.turn((0, 0, 0), [(0, 590), (12, 590), (14.4, 593), (14, 596.4), (10.6, 599), (5.6, 600.2), (0, 600.6)], red, n=24)
    ribs = [(169.6 + 4.4 * cos(radians(a)), 537.6 + 10.2 * k + 5.1 * sin(radians(a))) for k in range(2) for a in (-75, -38, 0, 38, 75)]
    p.turn((0, 0, 0), [(156, 531.6), (168.6, 531.6), *ribs, (168.6, 553.4), (156, 553.4), (156, 531.6)], CHROME, n=n)
    p.turn((0, 0, 0), [(0, 515), (32, 515), (35, 516.4), (42, 524), (148, 526), (160, 529.4), (166, 535), (0, 535)], steel, n=n)
    low = p.lo.z
    for k in range(4):
        way = turned(z=90 * k)

        def sleeve(paint, *line):
            """Something round about the leaning leg: (height, radius) pairs."""
            p.loft([[way @ Vector((117 + (530 - z) * .0757 + cos(a) * r, sin(a) * r, z)) for a in round_about(20)] for z, r in line], paint)
        sleeve(steel, (8, 16.5), (530, 18.5))
        sleeve(steel, (494, 17.6), (495.5, 21), (499, 22.8), (528, 22.8))
        sleeve(steel, (176, 16.6), (177, 20), (180, 22), (203, 22), (206, 20.2), (207, 17))
        sleeve(RUBBER, (low, 17.5), (low + 1, 20), (low + 4, 21), (9, 20.8), (10.4, 18.8), (13, 18.8), (14.4, 20.4), (31, 19.6), (34, 18.4), (34.6, 16))
    p.tube([(cos(a) * 145, sin(a) * 145, 191.5) for a in round_about(60)], 11.5, steel, 14, ref=(0, 0, 1), closed=True)


@draw('play_ball')
def play_ball(p: Prop):
    """A rubber ball from a two-part mould: a white belt between raised beads, a thin white line on each side, and the valve."""
    red, white, r = '#E06754', '#FBF2DC', p.size.z / 2
    bead, cut = lambda d, at, wide: max(0, 1 - abs(d - at) / wide) ** .5, lambda d, at: max(0, 1 - abs(d - at) / .6)
    out = lambda d: r + 1.1 * bead(d, 21.5, 1.4) - .8 * max(cut(d, 28.6), cut(d, 32.2)) - 1.1 * cut(d, 78)
    half = [7.5, 15, 20.1, 20.6, 21.5, 22.4, 22.9, 25.5, 28, 28.6, 29.2, 31.6, 32.2, 32.8, 40, 48, 56, 64, 71, 77.4, 78, 78.6, 84]
    steps = [-d for d in reversed(half)] + [0] + half
    line = [(cos(radians(d)) * out(abs(d)), sin(radians(d)) * out(abs(d))) for d in steps]
    paint = [white if abs(a + b) < 40 or 57 < abs(a + b) < 64 else red for a, b in zip(steps, steps[1:])]
    # The valve sits in a small cup at the top.
    p.turn(p.mid, [(0, -r), *line, (6.4, r - .2), (5.6, r - .8), (5, r - 3), (0, r - 3)], [red, *paint, red, red, red, red], n=80)
    p.turn(p.mid + Vector((0, 0, r)), [(3.6, -3.4), (3.6, -1.8), (3, -1.1), (1.1, -1), (.9, -2.6), (0, -2.6)], RUBBER, n=14)


@draw('reflex_bag')
def reflex_bag(p: Prop):
    """A stitched leather pear with laces on a steel rod. A strong spring holds it on a rubber-coated weight."""
    rubber, iron, rod, red = '#363A42', '#565E68', ('#282E38', 'painted_metal'), '#CE3026'
    welt, cream = ('#8C211D', 'leather'), ('#F1E3C2', 'denim')
    p.moving = ''
    p.turn((0, 0, 0), soft([(0, 0), (143, 0), (150, 5), (150, 13), (143, 25), (138, 28), (122, 28), (116, 23.5), (72, 23.5), (64, 33), (0, 33)], 3, 2), rubber)
    p.turn((0, 0, 0), soft([(0, 32), (57, 32), (57, 38.5), (42, 38.5), (38.5, 42), (38, 51), (34, 53.5), (29, 53.5), (27, 49), (0, 49)], 1.6, 2), iron, n=48)
    for k in range(4):
        x, y = cos(pi / 4 + k * pi / 2) * 48.5, sin(pi / 4 + k * pi / 2) * 48.5
        p.turn((x, y, 38), [(0, 0), (5.6, 0), (5.6, 3.4), (4.8, 4.2), (0, 4.2)], CHROME, n=6)

    def coil(low, high, wire):
        """Part of one long spring: both halves of it meet, turn for turn."""
        steps = round((high - low) * 1.5)
        path = [low + (high - low) * i / steps for i in range(steps + 1)]
        p.tube([(cos(z * tau / 13.2) * 19.6, sin(z * tau / 13.2) * 19.6, z) for z in path], [wire(z) for z in path], CHROME, 10, ref=(0, 0, 1))
    # The foot of the spring stays and its head goes with the rod, so it seems to bend. They lie in each other for one turn.
    coil(51, 130, lambda z: 4.5 if z < 118 else 4)
    p.moving = 'ball'
    coil(119, 150, lambda z: 4.5)
    p.turn((0, 0, 0), soft([(0, 146), (25, 146), (26, 149), (26, 163), (13, 174), (12.5, 182), (0, 182)], 2, 2), rod, n=32)
    p.tube([(0, 0, 170), (0, 0, 392)], 10, rod, 18)
    p.tube([(0, 0, 380), (0, 0, 556)], 7.5, CHROME, 16)
    p.turn((0, 0, 0), soft([(0, 376), (13.5, 376), (15, 378), (15, 398), (13, 401), (0, 401)], 1.5, 2), rod, n=24)
    p.tube([(-10, 0, 388), (-24, 0, 388)], 3, CHROME, 10)
    p.turn((-22, 0, 388), soft([(0, 0), (7, 0), (8, 2), (8, 7), (6.6, 9), (0, 9)], 1, 2), rod, turned(y=-90), 14)      # the knob that sets the height

    skin = flow([(21, 548), (27, 562), (48, 588), (82, 622), (101, 664), (99, 706), (77, 746), (41, 772), (0, 784)], 4)
    gore = [radians(45 * k + d) for k in range(8) for d in (0, 2, 4.6, 9, 15.5, 22.5, 29.5, 36, 40.4, 43)]

    def leather(q, a):
        """How far out the skin is: eight panels, each a little full, with a sharp fold at the seam between them."""
        u = abs((a * 8 / tau) % 1 - .5) * 2             # 0 in the middle of a panel, 1 on a seam
        return q.x - min(1, q.x / 55) * (1.4 * u ** 3 + 2.2 * max(0, (u - .78) / .22) ** 2)
    p.loft([[(cos(a) * leather(q, a), sin(a) * leather(q, a), q.y) for a in gore] for q in skin[:-1]], red)

    def on(z, beside, out, a=radians(225)):
        """A place on the leather: its height, how many millimetres beside the lacing, and how far out."""
        i = next(i for i in range(1, len(skin)) if skin[i].y >= z)
        q, way = skin[i - 1].lerp(skin[i], (z - skin[i - 1].y) / (skin[i].y - skin[i - 1].y)), (skin[i] - skin[i - 1]).normalized()
        q = q + Vector((way.y, -way.x)) * out
        return Vector((cos(a + beside / q.x) * q.x, sin(a + beside / q.x) * q.x, q.y))
    for k in range(8):
        p.tube([on(z, 0, -2.6, k * pi / 4) for z in (560, 575, 590, 606, 622, 640, 658, 676, 694, 712, 728, 742, 754, 764, 771)], 1.7, welt, 10)
    p.turn((0, 0, 0), [(26, 773.4), (26, 775.6), (22, 777.6), (12, 779.6), (0, 780.2)], red, n=32)

    wide = lambda z: 17 * sqrt(max(.02, 1 - max(0, abs(z - 697) - 40) ** 2 / 17.2 ** 2))
    p.sheet([[on(z, wide(z) * s, 1.4) for s in (-1, -.6, -.2, .2, .6, 1)] for z in (640, 641.6, 645, 651, 657, 670, 684, 697, 710, 724, 737, 743, 749, 752.4, 754)], welt, 2.4)
    holes = [663 + 17 * k for k in range(5)]
    for z in holes:
        for side in (-10, 10):
            p.ball(on(z, side, 1.6), 3.6, CHROME, 10)
    for a, b in zip(holes, holes[1:]):
        for side, up in ((-10, 6.4), (10, 4.4)):
            p.tube(curve([on(a, side, 3.6), on((a + b) / 2, 0, up), on(b, -side, 3.6)], 3), 1.9, cream, 10)
    p.turn((0, 0, 0), soft([(0, 540), (24, 540), (26.5, 543), (26.5, 547), (24.5, 549), (27.5, 552), (28.5, 557), (27, 562), (21, 564), (0, 564)], 1.4, 2), rubber, n=36)
