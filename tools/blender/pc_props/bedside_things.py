"""Small things from the bedside, the vanity and the front hall."""
from math import acos, cos, pi, radians, sin, tan, tau

import bmesh
from mathutils import Matrix, Vector

from . import draw
from .kit import Prop, curve, oblong, soft, turned

FRONT = turned(x=90)                       # a plate drawn flat stands up and looks at -y
CHROME = ('#C9CDD2', 'chrome')
CREAM = ('#F2E6C4', 'dull_plastic')
DARK = ('#241D1B', 'dull_plastic')


def grow(line, d):
    """An outline that runs anticlockwise, moved outwards by d."""
    out = []
    for i, q in enumerate(line):
        a, b = line[i - 1], line[(i + 1) % len(line)]
        t = Vector((b[0] - a[0], b[1] - a[1])).normalized()
        out.append((q[0] + t.y * d, q[1] - t.x * d))
    return out


def even(line, n):
    """n points on a closed line, all as far from each other."""
    line = [Vector(q) for q in line]
    line.append(line[0])
    far, out, i = [0.0], [], 0
    for a, b in zip(line, line[1:]):
        far.append(far[-1] + (b - a).length)
    for k in range(n):
        want = far[-1] * k / n
        while far[i + 1] < want:
            i += 1
        out.append(line[i].lerp(line[i + 1], (want - far[i]) / (far[i + 1] - far[i])))
    return out


# ---------- the clock radio: the room builds it from five parts, each with a frame of its own ----------

def dial(p, r, high, foot, paint):
    """A fluted radio knob on the plane z = 0, its pointer along x."""
    n, flutes = 84, 14

    def ring(z, wide, deep=0.0):
        return [(cos(a) * k, sin(a) * k, z) for a in (tau * i / n for i in range(n))
                for k in [wide - deep * (.5 + .5 * cos(a * flutes)) ** 3]]
    if foot:
        p.turn((0, 0, 0), [(r * .62, 0), (r * .62, 1), (r * .5, 1.8), (r * .5, foot + 1)], CHROME, n=24)
    p.loft([ring(foot, r * .6), ring(foot, r - .7), ring(foot + .7, r), ring(foot + 2, r), ring(foot + 2.6, r - .5), ring(foot + 2.9, r - 1.6),
            ring(foot + 3.5, r - 1.5, 1.1), ring(high - 2.2, r - 2, 1.1), ring(high - .7, r - 2.6, .7),
            ring(high, r - 3.8), ring(high - .5, r - 4.6)], paint)
    p.box((r * .5, 0, high - .5), (r * .56, 1.9, 1.2), .5, CREAM)


@draw('parents-bedroom/alarm clock')
def clock_volume(p: Prop):
    """The knob on the right side of the clock."""
    p.stand((-11, 0, 11), turned(x=180, y=-90))
    dial(p, 10.5, 21.5, 5, 0)


@draw('parents-bedroom/moving alarm set knob')
def clock_set(p: Prop):
    """The knob on the left side, which turns. Its pointer stands up."""
    p.stand((6, 0, 0), turned(y=-90))
    dial(p, 14, 12, 0, 0)


@draw('parents-bedroom/alarm clock body')
def clock_body(p: Prop):
    """A veneered case around a dark front, with the scale of the radio, a well for the snooze bar, feet and vents."""
    def case(q: Prop):                       # rings from the sunk back over both edges to the floor behind the glass
        shell, front, back = (140, 89, 16, 1), (130, 78.6, 11, 1.2), (122, 70, 9, 1)
        rings = [(38, 0, back), (38.8, 0, back), (39.7, -.35, back), (40, -1.2, back),
                 (40, 3, shell), (39.6, 1.5, shell), (38.5, .4, shell), (37, 0, shell),
                 (-39.4, 0, shell), (-40.9, .4, shell), (-42, 1.5, shell), (-42.4, 3, shell),
                 (-42.4, -1.2, front), (-42.1, -.35, front), (-41.2, 0, front), (-38.9, 0, front)]
        bm = bmesh.new()
        rows = [[bm.verts.new((x, y, z + up)) for x, z in oblong(w - 2 * d, h - 2 * d, r - d, 7)] for y, d, (w, h, r, up) in rings]
        for i, (low, high) in enumerate(zip(rows, rows[1:])):
            for j in range(len(low)):
                bm.faces.new((low[j - 1], low[j], high[j], high[j - 1])).material_index = i in (0, len(rows) - 2)
        for floor in (rows[0][::-1], rows[-1]):
            bm.faces.new(floor).material_index = 1
        q.add(bm, faces=lambda f: (0, DARK)[f.material_index])
    p.cut(case, lambda q: q.slab((0, 0, 45.5), oblong(94, 60, 9, 6), 19, 0, DARK), lip=1.2)      # the bar goes down in here
    # The lit scale, its marks and the needle
    p.loft([[(x, y, 35.4 + z) for x, z in grow(oblong(108, 5.6, 2.4, 5), -d)] for y, d in ((-38.6, 0), (-39.6, 0), (-39.9, .15), (-40, .5))],
           ('#F0D9A0', 'glass'))
    for k in range(17):
        p.box((-48 + 6 * k, -40.1, 36.2 if k % 4 else 35.4), (.9, .5, 2 if k % 4 else 3.6), 0, DARK)
    p.box((21, -40.4, 35.4), (1.6, 1, 5.6), .3, ('#D8412F', 'plastic'))
    for x in (-52, 52):
        for y in (-28, 28):
            p.turn((x, y, 0), [(0, -45.5), (6, -45.5), (6.8, -44.8), (7, -42.6), (0, -42.6)], ('#2F333B', 'rubber'), n=20)
    for k in range(9):
        p.slab((-24 + 6 * k, 38.4, 14), oblong(2.6, 26, 1.3, 3), 1.2, 0, ('#0F0C0B', 'dull_plastic'), turned(x=-90))
    for x in (-52, 52):
        for z in (-26, 28):
            p.screw((x, 38, z), 2.6, CHROME, turned(x=-90))


@draw('parents-bedroom/alarm clock face')
def clock_face(p: Prop):
    """Smoked glass in a thin chrome frame. The script puts the figures just in front of the glass."""
    p.slab((0, 0, 0), oblong(120, 63, 7, 7), 4, 1, 0, FRONT)
    p.tube([(x, -.6, z) for x, z in oblong(121.6, 64.6, 8, 7)], 1.7, CHROME, 10, closed=True)


@draw('parents-bedroom/moving alarm clock button')
def clock_bar(p: Prop):
    """The snooze bar: a shallow dip for a sleepy hand, and one raised mark to find it in the dark."""
    p.cut(lambda q: q.stack((0, 0, 0), [(-7.4, 90, 56, 8), (3, 90, 56, 8), (5, 84, 50, 7)], 0, 1.4, steps=7),
          lambda q: q.ball((0, 0, 15), (74, 41, 12.6), 0, 72))
    p.box((0, 0, 3), (15, 3.4, 1.8), .8, 0)


# ---------- the vanity ----------

@draw('parents-bedroom/perfume')
def perfume(p: Prop):
    """An atomizer: a flask cut in diamonds, a brass head with its jet, a ribbed squeeze bulb and a silk tassel."""
    glass, liquid, brass, rubber, pipe = '#219BF1', '#DCA300', '#FEC824', '#033D77', '#B6BBC2'
    silk, high = ('#FEC824', 'linen'), 101.4
    p.stand((-8.4, -1.4, 0), turned(z=32.5))                      # the jet looks along -x, the bulb lies along x
    west, east = turned(y=-90), turned(y=90)
    p.turn((0, 0, 0), [(0, 0), (16.4, 0), (17.2, .8), (17.2, 2.2), (16.2, 3.2), (13.4, 4.4), (13, 7), (0, 7)], brass, n=32)
    n, rings = 14, [(13.2, 5), (25.5, 11), (33.6, 20), (37.6, 31), (37.9, 43), (35.6, 55), (31, 66), (24.4, 76), (16.8, 84), (10, 90)]
    corner = lambda k, a: Vector((cos(tau * a / n) * rings[k][0], sin(tau * a / n) * rings[k][0], rings[k][1]))
    bm = bmesh.new()
    for k in range(len(rings)):              # every facet lies apart, so its edges stay crisp. The paint shows both sides: one shell
        for a in range(n):
            a += (k + 1) % 2 / 2
            facet = [corner(k + up, a + side) for up, side in ((-1, 0), (0, .5), (1, 0), (0, -.5)) if 0 <= k + up < len(rings)]
            bm.faces.new([bm.verts.new(q) for q in facet])
    p.add(bm, paint=glass)
    p.turn((0, 0, 0), [(0, 9), (20, 11), (28.6, 20), (32.6, 31), (32.8, 41), (32.4, 45.2), (0, 45.2)], [liquid] * 5 + [brass], n=28)
    p.tube([(0, 0, 14), (0, 0, 96)], 1.5, pipe, 8, caps=False)
    p.turn((0, 0, 0), [(9, 86), (11.8, 86), (12.4, 86.8), (12.4, 91.4), (11.6, 92.6), (8.8, 93.8), (8.4, 95), (9.8, 97.6), (10.9, 101.4), (10.2, 105),
                       (7.6, 107.8), (3.6, 109.2), (2.6, 109.8), (2.7, 110.3), (3.3, 111), (2.9, 111.9), (1.6, 112.5), (0, 112.7)], brass, n=34)
    p.turn((0, 0, high), [(4.6, 8), (4.6, 11.4), (3.2, 13), (2.6, 24), (2.9, 32), (4.4, 34.6), (4.8, 36), (4.8, 40), (4, 41.4), (1.5, 41.6),
                          (1.4, 38)], brass, west, 22)
    p.turn((0, 0, high), [(0, 39), (1.6, 39), (1.6, 40), (0, 40)], ('#4A3208', 'plain'), west, 10)
    p.turn((0, 0, high), [(4.4, 8), (4.4, 12), (6.2, 12.6), (6.8, 14), (6.4, 16.6), (4, 17)], brass, east, 24)
    segments = lambda x, r: [(x, cos(a) * k, high + sin(a) * k)
                             for a in (tau * i / 60 for i in range(60)) for k in [r * (1 - .06 * (.5 + .5 * cos(a * 10)) ** 4)]]
    p.loft([segments(x, r) for x, r in ((14.6, 5), (16.5, 8.4), (19.5, 12.4), (24, 16.2), (30, 18.6), (37, 19), (44, 17.8), (50, 15), (55, 10.6),
                                        (58, 6), (58.6, 3.6))], rubber)
    p.turn((0, 0, high), [(5.6, 56), (5.8, 58), (4.4, 59.6), (0, 60.4)], brass, east, 20)
    p.tube(curve([(59, 0, 101.4), (61.8, 0, 100.2), (61.8, 0, 96), (61, 0, 91), (60.6, 0, 85)], 3), 1, silk, 6)
    p.turn((60.5, 0, 0), [(0, 77), (2.6, 77.6), (3.5, 79.6), (4, 81.8), (3.4, 84.2), (1.8, 85.6), (0, 86)], silk, n=16)
    p.turn((60.5, 0, 0), [(2, 75.2), (3.8, 75.4), (4.3, 76.2), (4.3, 77.6), (3.8, 78.4), (2, 78.6)], brass, n=18)
    threads = lambda z, r: [(60.5 + cos(a) * k, sin(a) * k, z)
                            for a in (tau * i / 40 for i in range(40)) for k in [r * (1 - .17 * (.5 + .5 * cos(a * 10)) ** 2)]]
    p.loft([threads(z, r) for z, r in ((48, 3.4), (48.4, 5.8), (58, 5.6), (69, 4.7), (76, 3.6), (78, 2.4))], silk)


@draw('parents-bedroom/tissue box')
def tissue_box(p: Prop):
    """A printed carton with an oval mouth. The next tissue stands out of it in soft folds."""
    lilac, white, pale = '#BA5DB4', '#FFFFFF', ('#E3B4DF', 'card')
    p.stand(turn=turned(z=38))
    mouth = [(33 * cos(tau * i / 48), 9.5 * sin(tau * i / 48)) for i in range(48)]

    def hollow(q: Prop):
        q.slab((0, 0, 48), mouth, 8, 0, lilac)
        q.box((0, 0, 32), (93, 73.4, 31), 0, ('#4A2348', 'card'))
    p.cut(lambda q: q.box((0, 0, 24.5), (96.5, 76.9, 49), 1.5, lilac), hollow, lip=.35)
    p.box((0, 0, 24), (90, 71, 15), 2, white)                                   # the rest of the pile
    # The print: a frame around the mouth, a wave along the foot with a line above it, daisies
    p.slab((0, 0, 49), grow(mouth, 5), .4, 0, pale, holes=[grow(mouth, 1.8)])
    wall = even(oblong(96.5, 76.9, 1.5, 3), 112)
    wave = [14 + 3.4 * sin(tau * i / 14) for i in range(112)]
    for low, high in (([1.6] * 112, wave), ([z + 2.2 for z in wave], [z + 3.7 for z in wave])):
        p.loft([[(*q, z) for q, z in zip(grow(wall, d), side)] for d, side in ((-.1, low), (.15, low), (.15, high), (-.1, high))], pale, caps=False)
    petals = [(cos(a) * r, sin(a) * r) for a in (tau * i / 48 for i in range(48)) for r in [4.6 * (.5 + .5 * abs(cos(a * 3)) ** .5)]]
    for x, y, z, turn in ((-32, -38.5, 30, 0), (3, -38.5, 36, 0), (34, -38.5, 29, 0), (48.3, -20, 34, 90), (48.3, 17, 30, 90),
                          (32, 38.5, 30, 180), (-3, 38.5, 36, 180), (-34, 38.5, 29, 180), (-48.3, 20, 34, 270), (-48.3, -17, 30, 270)):
        for outline, paint, high in ((petals, ('#FFFFFF', 'card'), .02), (oblong(3.2, 3.2, 1.6, 3), ('#F6C945', 'card'), .1)):
            bm = bmesh.new()
            bm.faces.new([bm.verts.new((*q, high)) for q in outline])
            p.add(bm, (x, y, z), paint, turned(z=turn) @ FRONT)

    def tissue(u, top, v):                    # tight pleats in the mouth that open into three soft lobes. Their tips curl over
        out, tip = v ** .75, max(0, v - .7) / .3
        lobe = cos(u * 3.9)
        return (u * (27 + 19 * out), 3.2 * cos(u * 11) * (1 - .55 * v) + lobe * (9 * out + 5 * tip ** 2) + 3 * v, 36 + (top - 36) * v - 3 * tip ** 2)
    crest = curve([(-1, 77), (-.82, 91), (-.42, 83), (0, 122), (.42, 100), (.82, 112), (1, 98)], 10)
    p.sheet([[tissue(u, top, v / 10) for u, top in crest] for v in range(11)], white, .6)


@draw('tv_remote')
def tv_remote(p: Prop):
    """Two shells with a steel line between them, a smoked window around the nose, ribs for the fingers, screws underneath.
    In the family's TV room a script adds the panel, the keys, the ridges and the battery door. Elsewhere they are drawn here."""
    side = curve([(-100, 0), (-99.7, 8), (-98.2, 15), (-94.8, 20.6), (-90, 23.8), (-82, 26.2), (-70, 27.5), (-50, 27.9), (-20, 27.6),
                  (10, 26.6), (40, 24.9), (62, 23.4), (78, 21.4), (89, 18.4), (96, 13.6), (99.2, 7), (100, 0)], 5)
    outline = even([(q.x, -q.y) for q in side[:-1]] + [(q.x, q.y) for q in side[:0:-1]], 128)
    ink, steel = ('#1D1A22', 'dull_plastic'), ('#B9B6C2', 'steel')

    def shell(q, levels, paint):
        q.loft([[(*c, z - (z > 14) * (z - 14) * .22 * max(0, (c[0] - 68) / 32) ** 2) for c in grow(outline, -d)] for z, d in levels], paint)

    def wells(q: Prop):
        for x in (-86, -14):
            q.turn((x, 0, 0), [(0, -2), (3.6, -2), (3.6, 2.6), (0, 2.6)], ink, n=20)
    p.cut(lambda q: shell(q, [(0, 6), (.5, 3), (1.7, 1.1), (3.6, .2), (6, 0), (9.2, 0), (9.9, .7), (10, 3)], 0), wells, lip=.4)
    # Flat almost to the edge, because the script's panel has square corners
    shell(p, [(12, 3), (12.1, .7), (12.8, 0), (19.5, 0), (21.4, .35), (22.9, 1.3), (23.7, 2.6), (24, 4.4)], 0)
    shell(p, [(9.8, .5), (12.2, .5)], steel)
    for x in (-86, -14):
        p.screw((x, 0, 1.9), 2.8, steel, turned(x=180))
    p.slab((-50, 0, 0), oblong(48, 27, 3), .5, .15, ('#6A6573', 'dull_plastic'))           # the maker's plate

    def at(value, know, want):                                       # the other measure of the edge where one is known
        a, b = next((a, b) for a, b in zip(side, side[1:]) if b[know] >= value)
        return a.lerp(b, (value - a[know]) / (b[know] - a[know]))[want]
    for x in range(46, 67, 5):                                       # round ribs, whose ends dive into the wall
        for s in (-1, 1):
            p.tube([(x, s * (at(x, 0, 1) - e), z) for z, e in ((13.2, 1.2), (13.7, .5), (14.8, .1), (19, .1), (20.1, .5), (20.6, 1.2))], 1, 0, 8)

    def nose(u, v, high):                                            # u and v from -1 to 1 across the window
        z = 17.4 + 3.7 * v
        return at(abs(15.5 * u), 1, 0) + .1 * max(0, z - 19.5) ** 2 - high, 15.5 * u, z
    grid = [-1 + i / 6 for i in range(13)]
    p.sheet([[nose(-u, v, 1.2 * max(0, (1 - u ** 8) * (1 - v ** 6)) ** .5 - .3) for u in grid] for v in grid], 1)
    p.tube([nose(y / 15.5, z / 3.7, .1) for y, z in even(oblong(31.4, 8, 2.6, 4), 44)], .9, ink, 8, closed=True)

    if p.prop.get('name') == 'tv remote':
        return
    p.slab((0, 0, 23.6), soft([(-87, -22.5), (29, -21), (29, 21), (-87, 22.5)], 6, 6, closed=True), 1.6, .35, ('#242031', 'dull_plastic'))

    def soft_key(x, y, w, d, r, paint):                              # a small pillow
        pillow = ((23.6, 0), (25.2, 0), (25.7, .2), (26, .7), (26.1, 1.6))
        p.loft([[(x + a, y + b, z) for a, b in grow(oblong(w, d, r, max(4, round(r * 1.5))), -e)] for z, e in pillow], (paint, 'rubber'))
    p.turn((-76, -14, 0), [(0, 23.6), (4.5, 23.6), (4.5, 25.2), (4.3, 25.7), (3.8, 26), (2.9, 26.1), (0, 26.1)], ('#E0402B', 'rubber'), n=24)
    soft_key(-76, 14, 6, 9, 2.7, '#8E8A98')
    for i in range(12):
        soft_key(-61 + 11 * (i // 3), 14 * (i % 3 - 1), 6.6, 10, 2, '#C9C6D0')
    p.ball((-50, 0, 25.9), (.9, .9, .6), ('#C9C6D0', 'rubber'), 8)                          # the thumb finds the middle key by it
    for y, paint in ((-12.5, '#80C4C9'), (12.5, '#F2D45C')):
        soft_key(0, y, 24, 11, 5, paint)
        p.box((-6.6, y, 26.05), (1.1, 5, .3), 0, ink)
        p.box((-6.6, y, 26.05), (5, 1.1, .26), 0, ink)
        p.box((6.6, y, 26.05), (1.1, 5, .3), 0, ink)
    for k in range(3):
        soft_key(20.5, 14 * (k - 1), 5.4, 9, 2.4, '#8E8A98')
    for k in range(5):
        p.box((46 + 5 * k, 0, 24), (2.8, 29 - 2 * k, 1.4), .6, ('#544C62', 'dull_plastic'))
    p.slab((41, 0, 0), oblong(91, 34, 4), .5, .1, ink)
    p.slab((41, 0, -.3), oblong(88, 31, 3), .6, .2, ('#443D4B', 'dull_plastic'))
    for k in range(3):
        p.box((70 + 3 * k, 0, -.7), (1.4, 14, .8), .3, ink)


# ---------- the front hall ----------

@draw('letters')
def letters(p: Prop):
    """Three fat envelopes: a kraft one closed with a string, an airmail one, and a cream one with an address, a stamp and
    its postmark. The cream one reads from the west: its right is -y."""
    wide, long, rim = 114, 202, 1.1

    class Envelope:
        def __init__(self, low, high, paint, curl=0.0):
            self.middle, self.half, self.curl = (low + high) / 2, (high - low) / 2, curl
            steps = (0, .6, 1.7, 3.4, 5.6, 8.4, 12)
            top = (20, 28, 36, 44, 52) if curl else (32,)                # a curled one needs more rings, or its writing sinks into it
            p.loft([[self.at(*q, -1) for q in ring(d)] for d in (32, *steps[::-1])] + [[self.at(*q) for q in ring(d)] for d in (*steps, *top)], paint)

        def at(self, x, y, side=1, lift=0.0):
            """The point of its skin above (or with side -1 below) this place."""
            d = max(0, min(wide / 2 - abs(x), long / 2 - abs(y)))
            puff = rim + (self.half - rim) * (1 - (1 - min(d / 12, 1)) ** 2)
            return x, y, self.middle + side * (puff + lift) + self.curl * max(0, y / long * 2 - x / wide * 2 - .7) ** 2

        def lay(self, rings, paints, lift, side=1):
            """Something flat stuck on it: outlines from the outside in, a paint for each band, and one for the middle if that is closed."""
            bm = bmesh.new()
            rows = [[bm.verts.new(self.at(*q, side, high)) for q in ring] for ring, high in zip([rings[0], *rings], [-.2] + [lift] * len(rings))]
            for k, (a, b) in enumerate(zip(rows, rows[1:])):
                for j in range(len(a)):
                    bm.faces.new((a[j - 1], a[j], b[j], b[j - 1])[::side]).material_index = max(0, k - 1)
            if len(paints) == len(rings):
                bm.faces.new(rows[-1][::side]).material_index = len(rings) - 1
            p.add(bm, faces=lambda f: paints[f.material_index])

        def ink(self, path, width, lift=lambda q: .12):
            """A pen stroke. lift: how high it lies at a point."""
            bm, last = bmesh.new(), None
            for i, q in enumerate(path):
                t = (Vector(path[min(i + 1, len(path) - 1)]) - Vector(path[max(i - 1, 0)])).normalized() * width / 2
                pair = [bm.verts.new(self.at(q[0] + s * t.y, q[1] - s * t.x, 1, lift(q))) for s in (1, -1)]
                if last:
                    bm.faces.new((last[0], pair[0], pair[1], last[1]))
                last = pair
            p.add(bm, paint='#534265')

    def ring(d):
        """The outline of an envelope, d inside its edge."""
        c, out = [Vector(q) for q in oblong(wide - 2 * d, long - 2 * d, 2, 3)], []
        for k in range(4):
            many = 14 if k % 2 else 8
            out += c[4 * k:4 * k + 4] + [c[4 * k + 3].lerp(c[(4 * k + 4) % 16], i / many) for i in range(1, many)]
        return out

    def disc(x, y, r, n=24, wave=0.0, waves=6):
        return [(x + k * cos(a), y + k * sin(a)) for a in (tau * i / n for i in range(n)) for k in [r + wave * sin(a * waves)]]

    # At the bottom: a flap with a string around its two buttons
    p.stand(turn=turned(z=-4))
    kraft, red, brass = Envelope(1.5, 8.6, '#D59744'), ('#B5452F', 'card'), ('#E3BE55', 'brass')
    half = (0, 15, 30, 45, 55, 62, 68, 74, 80, 85, 89, 92.5, 95.5, 98, 100)
    depth = lambda y: 44.7 * (1 - (u + (u * u + .02) ** .5) / 2) if (u := (abs(y) - 62) / 38) < 1 else .2
    p.sheet([[kraft.at(56.9 - depth(y) * k, y, -1, .5) for y in (*half[:0:-1], *(-y for y in half))] for k in (0, .015, .045, .09, .15, .22, .32, .6, 1)],
            ('#C6883A', 'paper'), .5)
    for x in (20, 2):
        kraft.lay([disc(x, 0, 6), disc(x, 0, 2)], [red, red], .8, -1)
        kraft.lay([disc(x, 0, 1.7, 12)], [brass], 1.2, -1)
    p.tube([kraft.at(11 + 9 * cos(a) + 3.6 * cos(a) / (abs(cos(a)) + .4), 4.2 * sin(a), -1, .75) for a in (tau * k / 32 for k in range(32))], .5,
           ('#F4ECD8', 'linen'), 6, closed=True)

    # In the middle: stripes around the edge
    p.stand(turn=turned(z=6))
    air, many = Envelope(8, 15, '#A9D4DB'), 112
    outer, inner = even(ring(-.08), many), even(ring(4.6), many)
    bm = bmesh.new()
    for k in range(0, many, 2):
        a, b, c, d = outer[k], outer[(k + 1) % many], inner[(k + 1) % many], inner[k]
        slant = (b - a) * .7
        if any(abs(q.x) > wide / 2 - 5 and abs(q.y) > long / 2 - 5 for q in (a, b, c, d, d + slant, c + slant)):
            continue                                                    # not around a corner
        rows = [[bm.verts.new(air.at(*q.lerp(i + slant, t), side, .07)) for q, i in ((a, d), (b, c))]
                for t, side in ((1, 1), (.5, 1), (0, 1), (0, -1), (.5, -1), (1, -1))]
        for low, high in zip(rows, rows[1:]):
            bm.faces.new((low[0], high[0], high[1], low[1])).material_index = k // 2 % 2
    p.add(bm, faces=lambda f: (('#D9484F', 'paper'), ('#2F4A86', 'paper'))[f.material_index])

    # On top
    p.stand()
    top = Envelope(14.6, 22.4, '#FFF6CE', 2.2)

    def words(x, y, lengths, tall, width):
        """A line of joined-up writing without a real letter in it. It starts at y and runs towards -y."""
        pitch = tall * .62
        for w, length in enumerate(lengths):
            path = []
            for i in range(round(length / pitch) * 9 + 1):
                k, a = i // 9, tau * i / 9
                high, loop = ((1.7, .5), (.8, .4), (.8, .05), (1.6, .5), (.75, .4), (.85, -.1), (.8, .45),
                              (1.3, .1))[k and (k * 3 + w * 2 + round(x)) % 7 + 1]
                up = tall * high * (.5 - .5 * cos(a))
                path.append((x + up, y - i / 9 * pitch - loop * tall * .45 * sin(a) - .3 * up))
            top.ink(path, width)
            y -= length + tall
    words(17, 82, (24, 40), 5, 1.2)
    words(3, 82, (13, 40), 5, 1.2)
    words(-11, 82, (44,), 5, 1.2)
    words(45, 91, (28,), 2.8, .75)
    words(38.5, 91, (20,), 2.8, .75)

    x, y, across, along = 34.5, -74, 25, 32                             # the stamp: teeth, a white edge, a doughnut on red
    teeth = []
    for a, b, inward, many in (((1, 1), (-1, 1), (0, -1), 10), ((-1, 1), (-1, -1), (1, 0), 13), ((-1, -1), (1, -1), (0, 1), 10),
                               ((1, -1), (1, 1), (-1, 0), 13)):
        for i in range(many):
            for t, bite in ((0, 0), (.24, 0), (.36, .75), (.5, .95), (.64, .75), (.76, 0)):
                teeth.append(tuple(c + half * (u + (v - u) * (i + t) / many) + bite * d * (0 < i < many - 1)
                                   for c, half, u, v, d in zip((x, y), (across / 2, along / 2), a, b, inward)))
    square = lambda d, line: [(max(x - across / 2 + d, min(x + across / 2 - d, q[0])), max(y - along / 2 + d, min(y + along / 2 - d, q[1]))) for q in line]
    field = [(x + across / 2 * u, y + along / 2 * v)
             for (a, b), (c, d) in (((1, 1), (-1, 1)), ((-1, 1), (-1, -1)), ((-1, -1), (1, -1)), ((1, -1), (1, 1))) for i in range(6)
             for u, v in [(a + (c - a) * i / 6, b + (d - b) * i / 6)]]
    top.lay([teeth, square(2.6, teeth)], [('#FFFDF2', 'paper')], .2)
    top.lay([square(d, field) for d in (2.4, 5, 8, 11)], ['#DF4F55'] * 4, .27)
    dough, icing = ('#D79A4E', 'paper'), ('#F4A3C4', 'paper')
    top.lay([disc(x, y, 9, 32), disc(x, y, 6, 32), disc(x, y, 3, 32)], [dough, dough], .35)
    top.lay([disc(x, y, 7.8, 40, .6), disc(x, y, 6, 40), disc(x, y, 4, 40, .3, 5)], [icing, icing], .43)
    for k in range(9):
        a, r = k * 2.4, 5.2 + k % 3 * .8
        c, t = Vector((x + cos(a) * r, y + sin(a) * r)), Vector((cos(k * 1.9), sin(k * 1.9)))
        n = Vector((-t.y, t.x)) * .3
        top.lay([[c + t * .8 + n, c - t * .8 + n, c - t * .8 - n, c + t * .8 - n]], [(('#FFFDF2', '#F6D24A', '#6FB7D6')[k % 3], 'paper')], .5)
    for r in (9.4, 7.6):                                                # and the postmark
        top.ink([*disc(35, -42, r, 32), (35 + r, -42)], .7)
    for k in range(4):
        top.ink([(28.6 + 4.2 * k + 1.1 * sin(i * .52), -51.5 - i) for i in range(28)], .7, lambda q: .57 if q[1] < -57 else .12)


@draw('house_keys')
def house_keys(p: Prop):
    """A split ring of flat wire with a new key, an old key and a padded leather fob. In the front hall each hangs from the
    ring by a joint of its own, about 33 mm from (0, 4.5). So the ring lies there and really goes through them: over the
    right side of a bow and under its left."""
    steel, brass, leather = ('#AFBDCD', 'steel'), ('#FBC742', 'brass'), ('#E43E4A', 'leather')
    p.moving = ''
    section = oblong(4, 1.9, .6, 1)
    turns = [(k * 10, .98) for k in range(34)] + [(345, .5), (355, -.5)] + [(k * 10, -.98) for k in range(36, 70)]
    p.loft([[((30.2 + x) * cos(a), 4.5 + (30.2 + x) * sin(a), 6 + z + y) for x, y in section]
            for degrees, z in turns for a in [radians(degrees + 175)]], '#B0C3D7')

    # The new key: a large eye with a stamped line around it, a groove along the blade and its cuts
    p.moving = 'key one'
    p.stand((24.5 * cos(radians(114)), 24.5 * sin(radians(114)), 6), turned(x=21, y=2, z=114))
    cuts = [(25.6, -6.4), (28, -6.4), (30.6, -3.4), (32.4, -3.4), (35, -6), (38.4, -2), (40, -2), (43, -5.2), (45, -3.2), (46.4, -3.2), (49.2, -6),
            (52.4, -2.4), (54, -2.4), (56.8, -4.8)]
    outline = [(-9.6, -8.4), (-5.4, -13.8), (13, -14), (18.6, -10), (20.6, -7), (24.4, -7), *cuts, (60.6, -3), (63.8, .6), (61.6, 3.4), (59.2, 4.2),
               (25, 4.2), (24.4, 7), (20.6, 7), (18.6, 10), (13, 14), (-5.4, 13.8), (-9.6, 8.4)]
    radii = [7, 7, 7, 4, 0, 0] + [0] * len(cuts) + [0, 1.6, 0, 0, 0, 0, 0, 4, 7, 7, 7]
    eye = [(x + 4.8, y) for x, y in oblong(16, 17.6, 6.4, 3)]

    def milling(q: Prop):
        for s in (-1, 1):
            q.slab((43.8, 1, s), oblong(34, 1.7, .8, 2), .9, 0, ('#8795A8', 'steel'))
            q.slab((0, 0, s), grow(eye, 3.1), .7, 0, ('#8795A8', 'steel'), holes=[grow(eye, 2.2)])
    p.cut(lambda q: q.slab((0, 0, 0), soft(outline, radii, 3, closed=True), 2, .5, steel, holes=[eye]), milling)

    # The old key: a bent bow, a turned collar, a round shank and two bits
    p.moving = 'key two'
    p.stand((24.5 * cos(radians(58)), 24.5 * sin(radians(58)), 6), turned(x=23, z=58))
    side = [(16.4, 1.7), (14, 8), (6.6, 11.8), (-1.4, 11.2), (-6.6, 6.4)]
    p.tube(curve([(x, y, 0) for x, y in side] + [(-7.8, 0, 0)] + [(x, -y, 0) for x, y in side[::-1]], 3, closed=True), 1.9, brass, 10, closed=True,
           ref=(0, 0, 1))
    p.turn((0, 0, 0), [(0, 13.4), (2.6, 13.6), (3.8, 14.6), (4.2, 15.8), (3.6, 17), (3.1, 17.8), (4.2, 18.8), (4.7, 20), (4.2, 21.2), (3, 22.2),
                       (2.6, 24), (2.6, 60), (2.1, 61.2), (0, 61.8)], brass, turned(y=90), 14)
    p.slab((0, 0, 0), soft([(48.4, 0), (48.4, -12.4), (52.2, -12.4), (52.2, -8), (54.8, -8), (54.8, -12.4), (59, -12.4), (59, 0)], .8, 2,
                           closed=True), 2.6, .5, brass)
    p.slab((0, 0, 0), soft([(35.6, 0), (35.6, -9.4), (43, -9.4), (43, -6.4), (40.6, -5), (43, -3.6), (43, 0)], .8, 2, closed=True), 2.6, .5, brass)

    # The fob: two soft skins sewn together, with a strap between them that goes around the ring
    p.moving = 'key fob'
    p.stand((0, -45.2, 6))
    p.turn((0, 0, 0), [(0, -5.2), (7, -5), (12, -4.4), (14.8, -3.4), (15.8, -2.3), (19.2, -2.3), (20.2, -1.4), (20.2, 1.4), (19.2, 2.3), (15.8, 2.3),
                       (14.8, 3.4), (12, 4.4), (7, 5), (0, 5.2)], leather, n=30, oval=(1, .88))
    half = curve([(10.6, 5.6), (12, 5.4), (14, 4.7), (16, 4), (18.6, 3.6), (21.4, 3.5), (23.6, 2.4), (24.6, 0)], 2)
    rows = [(y, z, 5.2 - 2.4 * max(0, (13 - y) / 2.4) ** 2) for y, z in half]              # its ends are round tongues
    p.sheet([[(x * wide, y, z) for x in (-1, -.94, .94, 1)] for y, z, wide in rows[::-1] + [(y, -z, wide) for y, z, wide in rows][1:]][::-1],
            ('#C93340', 'leather'), 1.4)
    for s in (-1, 1):
        for k in range(20):
            if k != 5:
                a = tau * k / 20
                p.box((17.5 * cos(a), 15.4 * sin(a), s * 2.35), (3.3, 1, .6), 0, ('#F7E8CF', 'linen'), turned(z=k * 18 + 90))
        p.turn((0, 13.6, 0), [(0, s * 4), (2.4, s * 4), (2.3, s * 5.2), (1.4, s * 5.8), (0, s * 6)], brass, n=16)
    home = [(-6.4, -6.2), (-1.7, -6.2), (-1.7, -1), (1.7, -1), (1.7, -6.2), (6.4, -6.2), (6.4, .8), (8.6, .8), (4.6, 4.4), (4.6, 7), (2.4, 7),
            (2.4, 6.3), (0, 8.4), (-8.6, .8), (-6.4, .8)]
    p.slab((0, -1, 5), home, 1, .25, brass)


@draw('umbrella')
def umbrella(p: Prop):
    """Furled: eight flaps of cloth wound the same way around the pole, under a strap with a snap. Below them the runner and
    the tips of the ribs. In the front hall umbrella.gd hides all of that when it opens, and shows a canopy of its own. The
    pole stays, so it is whole."""
    reds, cream, brass, dark, pole = ('#E6433D', '#C53241'), '#FFE9AD', '#EBB84C', '#422D48', '#91A2B6'
    p.moving = ''
    p.turn((0, 0, 0), [(0, 0), (14, 0), (19.6, 1.2), (22.8, 4.4), (23.4, 9), (22.8, 13.4), (21, 15.4), (18, 15.6), (18, 16.4), (0, 16.4)], brass, n=40)
    waist = curve([(21.8, 18.4), (21.4, 25), (19.7, 34), (18.8, 46), (19.2, 62), (20.4, 80), (20.9, 96), (20.4, 112), (19, 130), (18, 144), (17.8, 155)], 3)
    p.turn((0, 0, 0), [(17, 15.4), (21, 16), *[tuple(q) for q in waist],
                       *[q for z in (157, 162, 167) for q in ((17.8, z), (16.6, z + .9), (16.6, z + 1.9), (17.8, z + 2.8))],
                       (18.2, 172), (18.4, 176)], dark, n=40)
    p.turn((0, 0, 0), [(16, 174.6), (19.4, 175), (20.4, 176.4), (20.4, 180), (19.2, 181.4), (17.2, 182.2), (16.8, 184.4), (17.6, 186.4),
                       (16.4, 188.6), (12.4, 190.6), (9.6, 193), (6.8, 194)], brass, n=36)
    p.turn((0, 15.4, 146), [(0, 0), (12, 0), (12, 2.6), (11, 3.6), (9.4, 3.7), (8.7, 2.8), (8.5, 6.6), (7.4, 8), (4, 8.6), (0, 8.8)], brass,
           turned(x=-90), 28)
    p.turn((0, 0, 0), [(7, 190), (7, 902)], pole, n=16)
    p.box((0, 7, 639), (3, 5, 13), 1.2, brass, turned(x=8))                       # the catch that holds the runner up
    p.turn((0, 0, 0), [(9, 894.6), (19.6, 895), (21.4, 897), (21.6, 899.4), (20, 902), (16.4, 904.4), (14.2, 907.4), (13.4, 911), (12.2, 912.6),
                       (8, 913)], brass, n=36)
    p.turn((0, 0, 0), [(9, 910), (11.8, 912), (11.4, 918), (10, 929), (9.8, 931), (8.9, 931.8), (8.8, 933), (9.4, 934), (8.6, 938), (6.4, 940),
                       (0, 940.6)], dark, n=28)

    p.moving = 'folds'
    girth = curve([(236, 48.4), (300, 43.4), (380, 38.4), (470, 34.4), (540, 31.4), (565, 30.8), (590, 31.4), (640, 34), (700, 34.2), (760, 31),
                   (830, 25.4), (898, 19.4)], 4)

    def around_pole(k, t, z, deep=0.0):
        """A point of flap k: t runs along it from the pole to its folded edge, deep goes in from its outer face."""
        low, high = next((a, b) for a, b in zip(girth, girth[1:]) if b.x >= z)
        wide = low.lerp(high, (z - low.x) / (high.x - low.x)).y
        thick, a = min(3.4, .16 * (wide - 8)), tau * k / 8 + 1.9 * t + .4 * (898 - z) / 650
        r = 8 + (wide - 8) * min(t, 1) ** .35 - deep * thick
        return r * cos(a), r * sin(a), z

    # Half of a flap lies under the next one. The rest hangs in a point, with more places where that curve turns
    scallop = [acos(tan(radians(60 - 12 * i)) / tan(radians(60))) / pi for i in range(11)]
    along = [0, .2, .38, .5] + [.56 + .44 * t for t in scallop]
    m = len(along) - 1
    for k in range(8):
        bm, rows = bmesh.new(), []
        for z, sway in [(240, 1), (244, 1), (259, 1), (280, .55), (306, .2)] + [(q.x, 0) for q in girth[8::3]]:
            hem = [z + sway * (22 - 22 * sin(pi * max(0, (t - .56) / .44))) for t in along]
            outer = [around_pole(k, t, h) for t, h in zip(along, hem)]
            inner = [around_pole(k, t, h, min(1, .3 + t)) for t, h in zip(along, hem)]
            edge = [around_pole(k, 1 + sin(q) * .02, hem[-1], .5 - .5 * cos(q)) for q in (pi * j / 5 for j in range(1, 5))]
            rows.append([bm.verts.new(q) for q in outer + edge + inner[::-1]])
        for i, (low, high) in enumerate(zip(rows, rows[1:])):
            for j in range(len(low)):
                bm.faces.new((low[j - 1], low[j], high[j], high[j - 1])).material_index = i == 1
        for row in (rows[0], rows[-1]):
            for i in range(m):
                bm.faces.new((row[i], row[i + 1], row[-2 - i], row[-1 - i]))
            bm.faces.new(row[m:m + 6])
        p.add(bm, faces=lambda f: (reds[k % 2], cream)[f.material_index])

    p.turn((0, 0, 0), [(29, 550.6), (32.8, 550), (33.6, 551), (33.6, 579), (32.8, 580), (29, 579.4)], '#C53241', n=48)
    tab = []
    for i in range(13):                                                              # the free end of the strap laps over
        a, high = radians(58 + 50 * i / 12), 13.6 * (1 - max(0, (i - 8) / 4.2) ** 2) ** .5
        tab.append([(r * cos(a), r * sin(a), 565 + high * k) for r in [33.2 + 1.8 * min(1, i / 3)] for k in (-1, -.92, 0, .92, 1)])
    p.sheet([list(row) for row in zip(*tab)], '#C53241', 1.7)
    p.turn((0, 34.4, 565), [(0, 0), (8.4, 0), (8.6, 1), (7.8, 2), (6.4, 2), (5.8, 2.8), (3.6, 3.8), (0, 4.2)], brass, turned(x=-90), 24)

    p.turn((0, 0, 0), [(7.2, 217), (13, 217), (14.8, 218.4), (14.8, 221.4), (13.2, 223.2), (11, 224.4), (10.6, 226.6), (10.6, 234), (11.4, 236.6),
                       (13.8, 238), (14.4, 240), (13.4, 242.6), (7.2, 243.4), (7.2, 217)], brass, n=32)
    for k in range(8):
        a = tau * (k + .5) / 8
        p.tube([(12 * cos(a), 12 * sin(a), 239), (17 * cos(a), 17 * sin(a), 262), (23 * cos(a), 23 * sin(a), 330)], 1.7, pole, 6)
        p.tube([(24 * cos(a), 24 * sin(a), 264), (24.6 * cos(a), 24.6 * sin(a), 246), (24.6 * cos(a), 24.6 * sin(a), 240)], [2.2, 3, 3.2], brass, 8)


# The skin of the sneaker's upper: columns from the toe around one side to the heel, each from the sole up to the collar, as
# (x, y, z). The toe looks at -x. Between these points the skin is a soft curve both ways.
UPPER = [
    [(-131, 0, 27), (-132, 0, 38), (-128, 0, 49.5), (-116, 0, 57.5), (-92, 0, 63), (-55, 0, 77), (-13, 0, 97)],
    [(-118.4, 22.4, 27), (-119, 22.8, 38), (-115.4, 21.4, 49), (-104.6, 18.8, 57), (-84.5, 15.4, 63.4), (-50, 12.5, 77.6), (-10.5, 11, 97)],
    [(-93.2, 34.8, 27), (-93.4, 35.2, 38), (-90.2, 33.7, 49.5), (-80, 30.2, 60), (-64, 25.2, 69), (-36, 21, 82), (-3, 20.5, 97)],
    [(-51, 46, 27), (-51, 46.4, 40), (-48.6, 44.8, 53.5), (-41, 39.4, 67), (-29, 33.6, 79), (-12, 29.4, 89.5), (9, 28.6, 97)],
    [(-5, 46.4, 27), (-5, 47, 42), (-3, 46, 57), (2, 43, 71), (9, 39.4, 83), (19, 36.6, 92), (29, 35.4, 97.4)],
    [(40, 42.6, 27), (40.5, 43.2, 44), (42, 42.8, 60), (45, 41.6, 75), (48, 40, 86), (51, 38.5, 94), (55, 37.6, 99.4)],
    [(82, 38.4, 27), (82.5, 39, 45), (83, 38.8, 63), (83.5, 38, 79), (84, 36.8, 91.4), (84.5, 35.4, 99.6), (85.5, 34, 104.6)],
    [(113, 26, 27), (113.6, 26.6, 46), (113, 26.2, 65), (111.4, 25, 82), (109.6, 23.8, 95), (108.6, 22.6, 104), (108, 21.8, 109.6)],
    [(131, 0, 27), (131.4, 0, 46), (128.8, 0, 66), (124.6, 0, 83), (121, 0, 97), (119.6, 0, 106.6), (119.4, 0, 111.8)]]


@draw('sneaker')
def sneaker(p: Prop):
    """A canvas shoe: a rubber sole with a red line, a ribbed bumper and a tread, a toe cap, a padded collar and tongue, and
    laces that cross through eyelets and end in a bow. One model serves both feet, so both sides are the same."""
    sole, red, canvas, lining = '#FFF5DA', '#D74A35', '#387BC7', '#24354E'
    deep, lace, steel, thread = ('#25569A', 'denim'), ('#FFF9E8', 'linen'), ('#C9CDD2', 'chrome'), ('#F3E9CB', 'linen')
    lift = lambda x: 5 * max(0, (-70 - x) / 62) ** 2                       # the toe is a little off the floor
    net = [[Vector((x, k * y, z + lift(x))) for x, y, z in c] for k, half in ((-1, UPPER), (1, UPPER[7:0:-1])) for c in half]
    bend = lambda a, b, c, d, t: .5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)

    def skin(u, v, high=0.0):
        """A point of the upper: u counts the columns from the toe, v the rows from the sole. high: how far it stands off."""
        if high:
            along, up = skin(u + .02, v) - skin(u - .02, v), skin(u, min(v + .02, 6)) - skin(u, max(v - .02, 0))
            return skin(u, v) + along.cross(up).normalized() * high
        i, j = int(u // 1), min(int(v), 5)
        return bend(*(bend(*(net[(i + k) % 16][min(max(j + n, 0), 6)] for n in (-1, 0, 1, 2)), v - j) for k in (-1, 0, 1, 2)), u - i)

    up_at = lambda u, v: (skin(u, v, 1) - skin(u, v)).normalized()

    def over(x, y, high):
        """The skin seen from above: the point that lies `high` over (x, y), and which way is up there."""
        u, v = 0, 5
        for _ in range(9):
            q = skin(u, v)
            a, b = skin(u + .01, v) - q, skin(u, v + .01) - q
            k, dx, dy = (a.x * b.y - a.y * b.x) * 100, x - q.x, y - q.y
            u, v = u + (dx * b.y - dy * b.x) / k, min(max(v + (a.x * dy - a.y * dx) / k, 2.5), 5.98)
        return skin(u, v, high), up_at(u, v)

    def frame(u, v):
        """The turn of something that lies on the skin, with its x along u."""
        z, x = up_at(u, v), (skin(u + .02, v) - skin(u - .02, v)).normalized()
        return Matrix((x, z.cross(x), z)).transposed()

    def patch(spot, many, high, paint, rim=.04):
        """A piece sewn on: spot(a, b) answers its u and v. Its edge is rolled into the skin."""
        rows = [[(0, -.4), (0, high * .7), (rim, high), *((k / n, high) for k in range(1, n)), (1 - rim, high), (1, high * .7), (1, -.4)] for n in many]
        p.sheet([[skin(*spot(a, b), min(ha, hb)) for a, ha in rows[0]] for b, hb in rows[1]], paint)

    band = [(1, -.4), (1, .4), (.72, 1), (-.72, 1), (-1, .4), (-1, -.4), (-.72, -1), (.72, -1)]
    pad = [(abs(cos(a)) ** .6 * (1 if cos(a) > 0 else -1),
            abs(sin(a)) ** .75 * (1 if sin(a) > 0 else -1)) for a in (tau * (i + .5) / 18 for i in range(18))]

    def ribbon(line, wide, high, paint, shape=band):
        """Something flat along (place, which way is up): a lace, a strap, the tongue. wide, high: half its size."""
        n, rings = len(line), []
        wide, high = (k if isinstance(k, list) else [k] * n for k in (wide, high))
        for i, (q, up) in enumerate(line):
            way = line[min(i + 1, n - 1)][0] - line[max(i - 1, 0)][0]
            across = up.cross(way).normalized()
            up = way.cross(across).normalized()
            rings.append([q + across * a * wide[i] + up * b * high[i] for a, b in shape])
        p.loft(rings, paint)

    def tied(spots, steps=2, into=()):
        """A lace along (x, y, height over the skin). into: the ends of it that go down a hole, where it bunches up."""
        line = curve(spots, steps)
        wide = [3.0] * len(line)
        for end in into:
            wide[end] = 1.9
        ribbon([over(*q) for q in line], wide, 1.0, lace)

    # The sole and the red line around it
    steps = lambda n, a=0, b=16: [w - .55 * sin(tau * w / 8) for w in (a + (b - a) * i / n for i in range(n + (b < 16)))]      # close at toe and heel
    foot = [skin(u, 0) for u in steps(56)]

    def wall(levels):
        return [[(x, y, z + lift(x)) for x, y in grow([(q.x, q.y) for q in foot], d)] for z, d in levels]
    p.loft(wall([(2.4, -9.6), (0, -8), (0, -3), (.7, -.4), (2.4, 1), (5, 1.4), (18.4, 1.4), (20, 1), (21, -.4), (21, -4)]), sole)
    p.loft(wall([(20.4, -2), (20.6, 1.2), (21.4, 1.9), (26.6, 1.9), (27.8, 1.4), (28.6, 0), (28.8, -2)]), red, caps=False)
    for k in range(11):
        x = -106 + 21 * k
        half = min(-q.y for q in (skin(8 * i / 60, 0) for i in range(61)) if abs(q.x - x - 4) < 9) - 9
        p.slab((x, 0, 1.4 + lift(x)), [(-5, 0), (3, -half), (10, -half), (2, 0), (10, half), (3, half)], 2.6, .5, sole, steps=1)
    ribs = []
    for i in range(85):
        u = -3.2 + 6.4 * i / 84
        q, way = skin(u, 0), skin(u + .02, 0) - skin(u - .02, 0)
        ribs.append((q, Vector((way.y, -way.x, 0)).normalized(), .8 * (i % 4 in (1, 2)) if 0 < i < 84 else -2))
    p.sheet([[Vector((q.x, q.y, z + lift(q.x))) + out * (d + rib * (d > 0)) for q, out, rib in ribs]
             for z, d in ((4.4, -.4), (5, 1.6), (17.6, 1.6), (18.2, -.4))], sole)

    # The upper, its lining and the insole
    p.loft([[skin(u, v * 6 / 13) for u in steps(56)] for v in range(14)], canvas, caps=False)
    p.loft([[skin(u, v, -3) for u in steps(40)] for v in (6, 5, 3.8, 2.4, .6)], lining, caps=False)
    bm = bmesh.new()
    bm.faces.new([bm.verts.new((q.x, q.y, 38 + 5 * max(0, q.x) / 130)) for q in (skin(u, .7, -2.4) for u in steps(40))])
    p.add(bm, paint=('#3A5078', 'linen'))
    p.tube([skin(u, 6, -1.5) for u in (-1.3, -.7, 0, .7, 1.3)], 2.1, lining, 6)
    p.tube([skin(u, 6, -1.4) + Vector((0, 0, .8)) for u in steps(38, 1.45, 14.55)], [3, 4.2, *[4.7] * 35, 4.2, 3], sole, 12)

    # What is sewn on: the toe cap, the heel strip with its rubber label and its loop, the two strips for the laces
    cap = lambda u: 3.75 * max(0, 1 - (abs(u) / 3) ** 2.2) ** .62
    patch(lambda a, b: (-2.98 + 5.96 * a, cap(-2.98 + 5.96 * a) * b), (22, 7), 1.7, sole, .02)
    patch(lambda a, b: (7.5 + a - (a - .5) * .3 * b, 5.9 * b), (4, 14), 1.1, deep, .06)
    patch(lambda a, b: (7.68 + .64 * a, .3 + 1.15 * b), (6, 4), 2.2, sole, .1)
    p.sheet([[skin(7.72 + .56 * a, .76 + .24 * b, min(k, h)) for a, k in ((0, 2), (.05, 2.7), (.35, 2.7), (.65, 2.7), (.95, 2.7), (1, 2))]
             for b, h in ((0, 2), (.12, 2.7), (.88, 2.7), (1, 2))], red)
    stay = lambda a, b: (1 + a * (1 + .9 * b), 3.95 - .5 * a + (2.05 + .5 * a) * b)
    for s in (-1, 1):
        patch(lambda a, b: (lambda u, v: (s * u, v))(*stay(a if s > 0 else 1 - a, b)), (6, 14), 2.2, deep, .05)
    loop = [(122.6, 95), (123.6, 101), (124.4, 107), (124.2, 112.6), (122.4, 117), (118, 118.7), (113.6, 117), (111.8, 112.6), (112.2, 105)]
    ribbon([(Vector((x, 0, z)), Vector((x - 119, 0, z - 105))) for x, z in curve(loop, 2)], 5.5, .8, deep)

    # The tongue: it comes out from under the toe cap, lies between the strips and stands up behind the bow
    patch(lambda a, b: (-1.05 + 2.1 * a, 3.45 + 2.4 * b), (8, 8), .9, canvas)
    line = [skin(0, v, -.4) for v in (5.1, 5.45, 5.75, 6)]
    line += [Vector((x, 0, z)) for x, z in ((-7.4, 101.4), (-3, 106.4), (-.3, 111), (.9, 114), (1.5, 116), (1.8, 117.2), (2, 117.9))]
    face = [(q, Vector((-(b - a).z, 0, (b - a).x)).normalized()) for a, q, b in zip(line[:1] + line, line, line[1:] + line[-1:])]
    ribbon(face, [7, 11, 12, 12.4, 14.4, 17, 17.8, 17.3, 15.4, 12.4, 8], [.8, 2.2, 3.2, 3.8, 3.8, 3.8, 3.6, 3.2, 2.5, 1.7, .7], canvas, pad)
    label = [(q + up * k, up) for (q, up), k in zip(face[5:8], (3.75, 3.6, 3.2))]
    ribbon(label, 8.5, .5, sole)
    q, up = label[1]
    ribbon([(q + Vector((-up.z, 0, up.x)) * k, up) for k in (1.1, -1.1)], 8.5, .8, red)

    # Eyelets and laces
    holes, for_air = [stay(.5, b) for b in (.07, .345, .62, .895)], [(4.25, 1.75), (4.75, 1.75)]
    for u, v, wide, high in [(s * u, v, *size) for s in (-1, 1) for spots, size in ((holes, (1, 2.1)), (for_air, (.8, 0))) for u, v in spots]:
        p.turn(skin(u, v, high), [(4.4 * wide, -.4), (4.4 * wide, .3), (3.8 * wide, .9), (2.9 * wide, .9), (2.3 * wide, .1)], steel, frame(u, v), 14)
        p.turn(skin(u, v, high), [(0, -.2), (2.4 * wide, -.2), (2.4 * wide, .14), (0, .14)], lining, frame(u, v), 10)
    holes = [skin(*q) for q in holes]

    def across(a, b, marks, **more):
        """A lace pulled straight from a to b: marks are (part of the way, height)."""
        tied([(*a.lerp(b, t).xy, high) for t, high in marks], **more)
    q = holes[0]
    across(Vector((q.x, -q.y, 0)), q, [(0, .2), (.09, 3.2), (.3, 2.9), (.5, 2.7), (.7, 2.9), (.91, 3.2), (1, .2)], into=(0, -1))
    knot = Vector((-21, 0, 0))
    for s in (-1, 1):
        here = [Vector((q.x, s * q.y, 0)) for q in holes]
        for i in range(3):
            top = 1.9 * ((s > 0) == (i % 2 == 0))
            far = Vector((holes[i + 1].x, -s * holes[i + 1].y, 0))
            across(here[i], far, [(.05, .6), (.2, 1.9), (.5, 2.4 + top), (.76, 3.2 + top * .3), (.92, 3.2), (1, .2)], into=(-1,))
        across(here[3], knot, [(.06, .6), (.3, 2.6), (.65, 4.6), (1, 5)])
        k = 1 if s > 0 else .93                                                      # a bow is never quite even
        tied([(knot.x + x, s * y * k, high) for x, y, high in ((0, 0, 6), (2, 11, 8.4), (5, 23, 8), (4.6, 32, 5.4), (-3, 37, 3.6), (-11, 32, 3.2),
                (-12, 21, 4.4), (-6, 9, 5.6), (0, 0, 5))], 3)
        tied([(knot.x + x, s * y, high) for x, y, high in ((0, 0, 5.4), (-11, 8, 6.4), (-22, 17 * k, 5.6), (-29, 27 * k, 3.4), (-32, 34 * k, 2.6))])
        end = [over(knot.x + x, s * y * k, 2.6)[0] for x, y in ((-31, 32), (-32.6, 36), (-33.6, 40))]
        p.tube(end, 1.9, ('#F7F2E2', 'plastic'), 8)
    q, up = over(knot.x, 0, 6)
    side = Vector((0, 1, 0))
    p.box(q, (8, 9.5, 6.6), 2.6, lace, Matrix((side.cross(up), side, up)).transposed())

    # Stitches
    bm = bmesh.new()

    def sew(spots, high):
        line = [skin(*q, high) for q in spots]
        for a, b in zip(line[::2], line[1::2]):
            up = (a - Vector((a.x * .8, 0, 40))).normalized()
            side, in_ = up.cross(b - a).normalized() * .6, (b - a) * .22
            low = [bm.verts.new(q - up * .2) for q in (a - side, b - side, b + side, a + side)]
            c, d = (bm.verts.new(q + up * .6) for q in (a + in_, b - in_))
            for f in ((low[0], low[1], d, c), (c, d, low[2], low[3]), (low[1], low[2], d), (low[3], low[0], c)):
                bm.faces.new(f)
    for s in (-1, 1):
        for a in (.12, .88):
            sew([(s * u, v) for u, v in (stay(a, .05 + .88 * i / 27) for i in range(28))], 2.2)
        for k in (0, .12):
            sew([(s * (2.2 + k + 1.0 * i / 21), 3.2 * (1 - i / 21) + .2) for i in range(22)], .1)
        sew([(8 + s * (.44 - .13 * i / 25), 1.6 + 3.8 * i / 25) for i in range(26)], 1.1)
    p.add(bm, paint=thread)
