"""Tea, salt, candles and flowers: the small things of the dining room."""
from math import cos, degrees, exp, hypot, sin, sqrt, tau

import bmesh
from mathutils import Vector

from . import draw
from .kit import X, Prop, arc, curve, oblong, soft, turned

UP = Vector((0, 0, 1))


def wide(line, z):
    """How wide a turned line of (radius, height) points is at a height."""
    for (a, low), (b, high) in zip(line, line[1:]):
        if low <= z <= high:
            return a + (b - a) * (z - low) / max(high - low, 1e-6)
    return line[0][0] if z < line[0][1] else line[-1][0]


def banded(line, ground, *bands):
    """A turned line with painted bands (from this height, to this height, paint): the line and its paints, for turn()."""
    out = [tuple(line[0])]
    for a, b in zip(line, line[1:]):
        cuts = [z for low, high, _ in bands for z in (low, high) if a[1] < z < b[1]]
        out += [(a[0] + (b[0] - a[0]) * (z - a[1]) / (b[1] - a[1]), z) for z in sorted(cuts)] + [tuple(b)]
    return out, [next((paint for low, high, paint in bands if low <= (a[1] + b[1]) / 2 <= high), ground) for a, b in zip(out, out[1:])]


def limb(body, line, flow, both=False, n=24, step=5.0):
    """The rings of a spout or a handle, in the plane x = 0, on a body that was turned around the z axis (its line).
    line: the middle of the limb as (y, z, half its width, half its thickness). Where it starts, the clay flows out over the
    body, `flow` wide, as a potter smears two pieces together. both: at its end too."""
    line, run = curve(line, 10), [0.0]
    for a, b in zip(line, line[1:]):
        run.append(run[-1] + (b - a).xy.length)
    long, fade = run[-1], flow * 5

    def at(s):
        i = next((k for k in range(1, len(run)) if run[k] >= s), len(run) - 1)
        return line[i - 1].lerp(line[i], (s - run[i - 1]) / (run[i] - run[i - 1]))

    def ring(s, k, spread):
        """A point of the ring at s."""
        (y, z, *_), (*_, half, thick) = at(s), at(min(max(s, 0), long))
        way = (at(s + 1) - at(s - 1)).xy.normalized()
        a = tau * k / n
        return Vector((cos(a) * (half + spread), y + way.y * sin(a) * (thick + spread), z - way.x * sin(a) * (thick + spread)))

    def skin(end, sign, k, spread):
        """How far from this end the side k of the limb comes out of the body."""
        near, far = -50.0, 50.0
        for _ in range(16):
            half = (near + far) / 2
            q = ring(end + sign * half, k, spread)
            near, far = (half, far) if hypot(q.x, q.y) < wide(body, q.z) else (near, half)
        return near

    def point(s, k):
        """The ring at s. At a joint it lies on the skin of the body, and slides back into a flat ring further out."""
        where, spread = s, 0
        for end, sign in ((0, 1), (long, -1))[:1 + both]:
            far = (s - end) * sign
            if far < fade:
                spread = flow - sqrt(flow ** 2 - (flow - min(max(far, 0) + .034 * flow, flow)) ** 2)     # it meets the skin at 15 degrees: flatter would flicker
                where += sign * skin(end, sign, k, spread) * (1 - far / fade) ** 2 * (1 + 2 * far / fade)
        return ring(where, k, spread)
    joint = [-1.5, 0, flow * .08, flow * .25, flow * .55, flow]
    rest = long - flow * (1 + both)
    count = max(2, round(rest / step))
    stops = joint + [flow + rest * k / count for k in range(1, count + (not both))] + [long - s for s in reversed(joint)] * both
    return [[point(s, k) for k in range(n)] for s in stops]


@draw('dining-room/teapot')
def teapot(p: Prop):
    """White china with the mint of its cups: a round belly on a foot ring, a hollow swan-neck spout and an ear handle, thicker
    where the thumb rests, that flow out of the belly, and a domed lid with a steam hole and a knob."""
    white, mint, dark = '#DBDCDD', ('#9DE0CE', 'china'), ('#6E737B', 'china')
    p.stand((0, -3, 0))
    belly = curve([(51, 7), (57, 12.5), (68.5, 23.5), (78, 42), (82, 65), (80.6, 88), (74, 109), (63.5, 127), (54, 139), (49, 147), (48, 152)], 3)
    foot = soft([(0, 6), (40, 6), (44.5, 0), (52, 0), (51, 7)], [0, 5, 1.4, 2, 0], 2)
    line, paints = banded([*foot, *belly[1:], (49.4, 155), (51.6, 157), (51.6, 158.4), (0, 158.4)], white, (108.4, 113.2, mint), (115.4, 116.8, mint))
    p.turn((0, 0, 0), line, paints, n=60)

    lid = [(0, 158), (50.6, 158), *arc((53, 160.8), 2.8, -90, 90, 6), (50.4, 163.4), (49.2, 163), (48, 163.6), *curve([(46, 165), (38, 169.4), (27, 172.9), (15, 175), (6, 175.9)], 2), (5.4, 177.4), (0, 177.4)]
    line, paints = banded(lid, white, (158.2, 163.42, mint))
    p.cut(lambda q: q.turn((0, 0, 0), line, paints, n=60), lambda q: q.tube([(0, -26, 160), (0, -28, 182)], 1.7, dark, 12), .5)
    p.turn((0, 0, 0), curve([(5.4, 177), (8.6, 180.2), (10, 183.8), (8.8, 187.2), (5.4, 189.4), (.01, 190)], 3), mint, n=28)

    spout = [(80, 78, 20, 17.5), (94, 86.6, 17, 15.2), (105.4, 99.4, 14.2, 13.2), (110.4, 115.6, 12.2, 11.8), (107.8, 131.8, 10.8, 10.6), (107.8, 146.4, 9.8, 9.6), (119, 158.6, 10.4, 9.8)]
    rings = limb(belly, spout, 8, n=28)
    middle = lambda ring: sum(ring, Vector()) / len(ring)
    end, way = middle(rings[-1]), (middle(rings[-1]) - middle(rings[-2])).normalized()
    lip = [[end + (q - end) * k + way * far for q in rings[-1]] for k, far in ((1.06, 1), (1.09, 2.2), (1.04, 3.4), (.94, 3.8), (.84, 3.4), (.77, 2), (.74, -1))]
    p.loft(rings + lip, white, caps=False)
    p.loft([lip[-1]] + [[middle(r) + (q - middle(r)) * k for q in r] for r, k in zip(rings[-2:-10:-1], (.74, .73, .7, .68, .66, .6, .4, .05))], dark, caps=False)
    ear = [(-62.5, 133, 11.6, 7), (-75, 142.8, 11.8, 6.9), (-85, 147.8, 12.2, 7.3), (-93, 149.2, 12.6, 8), (-101, 146.8, 12.6, 7.5), (-110.4, 138.6, 12.4, 6.9), (-116.1, 122, 12, 6.8), (-113.8, 102, 11.4, 6.6),
           (-105.4, 83, 10.6, 6.4), (-93.6, 68.6, 10, 6.4), (-80.4, 59, 10, 7)]
    p.loft(limb(belly, ear, 7, both=True, n=20, step=3.8), white, caps=False)


@draw('dining-room/salt mill', 'dining-room/pepper mill')
def mill(p: Prop):
    """Turned and painted wood: a waisted body on a plinth, a brass collar, the head that you turn, and the knurled nut that
    holds it. Steel teeth sit underneath. The inlaid ring is light for salt and dark for pepper."""
    wood, groove, brass, steel = p.paints[0], ('#518D8E', 'painted_wood'), ('#D9A941', 'brass'), ('#B9C0C6', 'steel')
    ring = ('#F6EFDC', 'ivory') if 'salt' in p.prop.get('name', '') else ('#3A2E2E', 'ivory')
    body = [(0, 9), (24.5, 9), (24.5, 1.2), *arc((25.7, 1.2), 1.2, 180, 270, 2), *arc((28.4, 2.6), 2.6, -90, 0, 4), *arc((29.4, 8), 1.6, 0, 90, 3), (28.2, 10), (28.2, 11.6), *arc((29.2, 13.4), 1.6, -90, 0, 3),
            *curve([(30.9, 16), (31, 27), (30.2, 45), (28.2, 65), (24.8, 85), (21, 100), (18.6, 109), (18.2, 113)], 4), (0, 113)]
    p.turn((0, 0, 0), *banded(body, wood, (9.9, 11.7, groove)), n=44)
    p.turn((0, 0, 0), [(0, 112.6), (17, 112.6), *arc((17.4, 114.9), 2.3, -90, 90, 6), (0, 117.2)], brass, n=44)
    head = [(0, 116.6), (16.4, 116.6), *curve([(16.8, 117.4), (18.4, 121), (22, 126.4), (26, 132), (27.6, 135.4)], 3), *arc((27, 137.4), 1.7, -40, 80, 4), (26.4, 139.6), (26.4, 142.2), *arc((27, 144.4), 1.7, -80, 0, 3),
            *curve([(28.8, 146), (28.9, 153), (27.8, 160.6), (24.2, 167.2), (17.4, 171), (9, 172.2)], 4), (0, 172.4)]
    p.turn((0, 0, 0), *banded(head, wood, (139.4, 142.4, ring)), n=44)
    p.turn((0, 0, 0), [(0, 171.6), (10.4, 171.6), *arc((10.4, 172.6), .8, -60, 90, 3), (0, 173.4)], brass, n=30)
    p.loft([[(cos(a) * (r + k * cos(10 * a)), sin(a) * (r + k * cos(10 * a)), z) for a in (tau * i / 60 for i in range(60))]
            for r, k, z in ((8, .7, 172.8), (8.4, .7, 173.8), (8.4, .7, 176), (7.8, .4, 177.6), (6.4, .1, 178.9), (3.6, 0, 179.8), (.4, 0, 180.1))], brass)

    p.turn((0, 0, 0), [(16.8, 8), (16.8, 4.2), (17.6, 3.4), (23.7, 3.4), (24.5, 4.2), (24.5, 8), (16.8, 8)], steel, n=40)
    p.loft([[(cos(a) * r * (1 + .09 * cos(12 * a)), sin(a) * r * (1 + .09 * cos(12 * a)), z) for a in (tau * i / 48 for i in range(48))] for r, z in ((13, 3), (14, 4), (10, 9))], steel)
    p.screw((0, 0, 3.2), 5, brass, turned(x=180))


@draw('dining-room/dining candlestick south', 'dining-room/dining candlestick north')
def candlestick(p: Prop):
    """Turned brass: a stepped foot, a baluster between two rings, a cup with a drip pan. The candle has burned a little:
    a hollow around the wick, drips down its side and drops in the pan. The game puts its own wick and flame on the middle,
    at the old top."""
    brass, wax, felt = '#CA952B', ('#F4F1E6', 'wax'), ('#2F6B52', 'velvet')
    stick = [(0, 3), (27, 3), (28.4, 0), *arc((30.6, 3.4), 3.4, -90, 80, 6), (28.8, 7.2), (27.8, 8.4), *arc((26, 10.6), 2.2, -50, 80, 4),
             *curve([(24.4, 13), (18.8, 15.2), (14.9, 19.2), (12.6, 24.6), (11.6, 30)], 2),
             *arc((11.6, 34.4), 3.8, -85, 85, 5),
             *curve([(11.6, 38.8), (12.2, 44), (14.8, 54), (17.2, 64), (17.9, 72)], 3), (17, 73), (17.9, 74), (17.9, 75.2), (17, 76.2),
             *curve([(17.8, 77.2), (16.2, 86), (13.4, 96), (11.6, 104), (11.2, 108)], 3),
             *arc((11.6, 112.2), 3.8, -85, 85, 5),
             *curve([(11.6, 116.6), (12.6, 119), (16, 123), (18.8, 128.6), (19.6, 134.4), (21, 138), (25.6, 140), (29.4, 143), (30.8, 146.6)], 2),
             *arc((29.6, 147.2), 1.4, 0, 180, 4), *curve([(27.4, 145), (23.8, 142.4), (19.6, 141.8)], 2), (18.6, 143), (18.4, 147.2), *arc((17.4, 147.6), 1, 0, 180, 4), (16, 145), (0, 145)]
    p.turn((0, 0, 0), stick, brass, n=40)
    p.turn((0, 0, 0), [(0, 2.4), (26.8, 2.4), (26.8, 3.4), (0, 3.4)], felt, n=28)

    top, r = p.hi.z, 14.8
    # Each candle has drips of its own: where, how far down, half as wide, how deep it cut the rim. The longest comes first.
    drips = ([(4.6, 122, 5.2, 1), (5.8, 33, 4.6, .4), (.9, 74, 5, .7), (2.1, 15, 4.2, .15), (3.3, 46, 4.6, .35)] if 'north' in p.prop.get('name', '') else
             [(.5, 104, 5.2, 1), (1.8, 27, 4.4, .3), (2.9, 62, 5, .65), (4.2, 40, 4.6, .4), (5.5, 16, 4.2, .15)])
    apart = lambda a, b: min(abs(a - b), tau - abs(a - b)) * r
    angles = sorted({round((a + w / r * k / 4) % tau, 3) for a, _, w, _ in drips for k in range(-4, 5)}
                    | {round(a, 3) for a in (tau * k / 30 for k in range(30)) if all(apart(a, b) > w + 1 for b, _, w, _ in drips)})

    def drip(a, d):
        """How thick the wax of the drips is, d under the top: a thin run that swells into a drop at its end."""
        thick = 0
        for at, down, w, _ in drips:
            far = d - down + 4.6                                # from the middle of the drop
            drop = sqrt(max(0, 1 - (far / 4.6) ** 2)) if far > 0 else exp(-(far / 6.5) ** 2)
            u = apart(a, at) / (w * (.6 + .4 * drop))
            if u < 1:
                thick = max(thick, (1.3 * (far < 0) * (1 - drop) + 3.6 * drop) * (1 - u * u) ** 1.2)
        return thick

    def ring(d, half=None, share=0.0):
        """The wax d under the top. half: the radius on the rim and in the hollow, which is lower where a drip began."""
        out = []
        for a in angles:
            low = max(cut * (1 - min(1, apart(a, b) / 11) ** 2) ** 2 for b, _, _, cut in drips) * share
            w = half + 1.2 * low if half else r - .9 * (1 - d / 185) + drip(a, d)
            out.append((cos(a) * w, sin(a) * w, top - d - 3.4 * low))
        return out
    # Rows close around every drop. The last one lies just below it, so that its shading does not run down the candle.
    rows = sorted({186, 150} | {down + k for _, down, _, _ in drips for k in (-11.6, -7.6, -4.6, -2.4, -.9, 0, 1) if down + k > 6}, reverse=True)
    p.loft([ring(d) for d in rows] + [ring(3, 13.9, .8), ring(1.1, 13.5, 1), ring(.2, 12.7, 1), ring(0, 11.8, 1), ring(.6, 10.9, 1), ring(2.6, 9.9, .7), ring(4.6, 8.6, .2), ring(5.6, 6), ring(5.8, 3), ring(5, 1.2)], wax)
    for a, w in ((drips[0][0], 4.2), (drips[0][0] + 3.2, 2.4)):
        p.turn((cos(a) * 23, sin(a) * 23, 142.2), [(w, -.4), (w, .3), (w * .88, .9), (w * .5, 1.3), (.01, 1.4)], wax, turned(z=degrees(a)), 18, (1, 1.25))
    p.tube([(0, 0, top - 9), (0, 0, top + 3)], 1.2, ('#241F1F', 'linen'), 10)


@draw('dining-room/hutch carafe')
def carafe(p: Prop):
    """A round decanter of thick glass: a belt of diamonds cut around it, a smooth shoulder with a dark line, a ringed neck
    and a ball stopper."""
    pale, glass, deep, clear = '#94C4C2', '#76A8B6', '#337A95', ('#9FD4CF', 'glass')
    low, high, r = 9, 105, 50
    p.turn((0, 0, 0), [(0, 4), (28, 3.4), (36, .6), (39, 0), (44, 0), *arc((44, 6), 6, -90, 0, 6), (r, low), (r - 1.6, low + 1.4)], glass, n=64)
    shoulder = curve([(r, 142), (49.7, 150), (48, 156.6), (43.4, 161.4), (35.4, 164.4), (27, 167), (21.4, 170.4), (19, 174.6)], 3)
    p.turn((0, 0, 0), *banded([(r - 1.6, high - 1.4), (r, high), *shoulder], glass, (147.4, 154, deep)), n=64)

    sides, rows = 32, 6

    def corner(i, k):
        """The points of the cut: every second one is a tip, as high as the glass above and below. The others are the valleys."""
        a, far = tau * i / sides, r if k in (0, rows) or (i + k) % 2 else r - 3.8
        return Vector((cos(a) * far, sin(a) * far, low + (high - low) * k / rows))
    bm = bmesh.new()                                          # loose triangles, so that every facet stays flat
    for i in range(sides):
        for k in range(rows):
            a, b, c, d = corner(i, k), corner(i + 1, k), corner(i + 1, k + 1), corner(i, k + 1)
            for three in ((a, b, c), (a, c, d)) if (i + k) % 2 == 0 else ((a, b, d), (b, c, d)):
                bm.faces.new([bm.verts.new(q) for q in three])
    p.add(bm, paint=pale)

    p.turn((0, 0, 0), [(16, 171), (19.4, 171.4), *arc((19.6, 174.4), 2.8, -90, 90, 6), (17.8, 177.6), (17.2, 182), (17.8, 186.8), *arc((19.6, 190.8), 2.8, -75, 90, 6), (0, 193.6)], clear, n=40)
    p.turn((0, 0, 0), [(0, 193.4), (13.6, 193.4), *arc((14, 194.8), 1.4, -90, 90, 4), (10.8, 196.8), *[(24 * cos(a), 213.6 + 23.6 * sin(a)) for a in (-.86 + 2.43 * k / 14 for k in range(15))]], clear, n=40)


@draw('dining-room/plate stand')
def plate_stand(p: Prop):
    """A wooden cradle for a platter: a grooved rail pinned into two carved feet, each with a turned ball."""
    oak, dark = '#FF964B', ('#8A4836', 'oak')
    rail = [(-76, 27), (-50, 28.6), (-25, 30.4), (0, 31), (25, 30.4), (50, 28.6), (76, 27), (76, 46), (-76, 46)]
    p.cut(lambda q: q.slab((0, 0, 0), rail, 27, 4, oak, turned(x=90, z=90)), lambda q: q.box((0, 0, 46), (7.4, 170, 13), 2, dark), 1.4)
    foot = curve([(71, 36.8, 11.8), (82, 36.8, 11.8), (91.6, 35, 11.2), (99.6, 28.6, 9.6), (106, 19, 8.2), (113, 10.4, 7), (121.4, 6.7, 6.5), (132.4, 6.4, 6.4)], 3)      # along its middle: where, how high, half as thick
    ends = {0: ((0, 3), (.9, .9), (3, 0)), len(foot) - 1: ((-2.5, .3), (-1.2, 1.1), (-.35, 2.4), (0, 4.4))}         # both ends are round: how far along, how much smaller
    for s in (-1, 1):
        rings = []
        for i, (y, z, half) in enumerate(foot):
            way = (foot[min(i + 1, len(foot) - 1)] - foot[max(i - 1, 0)]).xy.normalized()
            for far, less in ends.get(i, ((0, 0),)):
                rings.append([(x, s * (y + way.x * far - way.y * v), z + way.y * far + way.x * v) for x, v in oblong(34 - 2 * less, 2 * (half - less), 6.4 - less, 3)])
        p.loft(rings, oak)
        p.turn((0, s * 83.6, 0), [(0, 48), (10, 48), *arc((10, 49.6), 1.4, -90, 90, 4), (7.4, 51.6), (7, 53), *[(12 * cos(a), 59.6 + 10.4 * sin(a)) for a in (-.86 + 2.43 * k / 12 for k in range(13))]], oak, n=30)
        for z in (32.6, 41):
            for x in (-1, 1):
                p.turn((x * 17, s * 79, z), [(0, -2), (2.7, -2), (2.7, .3), (2.2, .8), (0, 1)], dark, X if x > 0 else X @ turned(x=180), 14)


@draw('buffet_flowers')
def flowers(p: Prop):
    """Seven cushion flowers in a glazed pot with a cream band: soft cupped petals around a heart of seeds, and a few leaves."""
    pot, cream, soil, green, red, orange, yellow = '#40989B', '#FFF1C5', '#7C4A36', '#408456', '#E53150', '#FF8050', '#FFDF58'
    p.turn((0, 0, 0), [(0, 5), (50, 5), (53, 0), (59, 0), *arc((60, 6), 6, -80, 0, 4), (67.4, 14), (72, 40), (75, 60), (77, 73)], pot, n=48)
    p.turn((0, 0, 0), [(76.6, 72), (78.6, 73), (79.9, 75.4), (80.6, 82), (80.6, 88), (79.6, 90.6), (78, 91.6)], cream, n=48)
    p.turn((0, 0, 0), [(78.4, 91), (80.6, 112), (82, 128), *arc((82.6, 135.4), 5.4, -80, 0, 4), (88, 143.6), *arc((81.6, 143.6), 6.4, 0, 180, 8), (72.6, 134)], pot, n=48)
    clod = lambda x, y: 1.5 * sin(x / 6 + 1) * cos(y / 7) + 1.1 * sin((x + y) / 4.4) * cos((x - y) / 9)
    p.loft([[(cos(a) * r, sin(a) * r, 137.4 + (76 - r) / 14 + clod(cos(a) * r, sin(a) * r) * (r < 70)) for a in (tau * k / 30 for k in range(30))] for r in (76, 66, 55, 44, 33, 22, 11, 1)], soil, caps=False)
    for k in range(11):                                       # crumbs, sown by the golden angle
        x, y, r = (28 + 4.2 * k) * cos(2.4 * k), (28 + 4.2 * k) * sin(2.4 * k), 3.6 - k % 3 * .8
        p.ball((x, y, 139.4 + (48 - 4.2 * k) / 14 + clod(x, y)), (r, r * .8, r * .7), soil, 10, turned(z=70 * k))

    def blade(root, along, up, line, paint, cup, thick):
        """A petal or a leaf, soft on every edge, with a crease in its middle. line: how far out, half its width there, how high."""
        side = along.cross(up)
        rings = [[root + along * far + side * w * cos(a) + up * (high + thick * sin(a) + cup * w / 22 * abs(cos(a)) ** 1.5 - (thick * .8 if k == 2 else 0))
                  for k, a in enumerate(tau * k / 8 for k in range(8))] for far, w, high in line]
        p.loft(rings, paint)
    for i in range(7):
        a = i * tau / 6
        way = Vector((cos(a), sin(a), 0)) if i < 6 else Vector()
        head = way * 87 + UP * (250 + 38 * (i % 2)) if i < 6 else UP * 353
        out = (way + UP * .65).normalized()
        turn = UP.rotation_difference(out).to_matrix()
        root = way * 22 + UP * 134
        p.tube(curve([root, root.lerp(head, .5) + UP * 12, head - out * 28, head - out * 12], 3), 4.4, green, 10, caps=False)
        p.turn(head, [(3.4, -17), (9, -13), (15.4, -5), (17, 2), (0, 3)], green, turn, 12)
        ours, other = (red, orange) if i % 2 == 0 else (orange, red)
        for k in range(6):
            b = k * tau / 6 + .26 * (i % 2)
            up = k % 2 * 1.4
            blade(head, turn @ Vector((cos(b), sin(b), 0)), out, [(8, 5, 2 + up), (18, 13, 3.6 + up), (28, 19.4, 6.4 + up), (37, 22, 9.6 + up), (44.4, 20.4, 12 + up), (49.6, 15, 13 + up * .5), (53.4, 8.4, 13), (55.6, 2, 12.6)], ours, 4, 1.7)
        p.turn(head, [(15, 4), (17.4, 8), (17, 12.6), (15.4, 17.4), (11.6, 21.8), (6.2, 24.8), (.1, 25.6)], [other, other, yellow, yellow, yellow, yellow], turn, 16)
    for a, far, high in ((.5, 62, 60), (2.3, 70, 44), (3.7, 58, 66), (5.4, 66, 48)):
        way = Vector((cos(a), sin(a), 0))
        along = (way * far + UP * high).normalized()
        blade(way * 24 + UP * 136, along, (UP - along * along.z).normalized(), [(0, 3, 0), (12, 6.4, 2.6), (27, 12.8, 5), (43, 17, 5.4), (57, 15.6, 3), (69, 10.4, -1.4), (78, 5, -6), (84, 1.2, -9.4)], green, 7, 1.5)
