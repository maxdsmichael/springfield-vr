"""Things of the bathrooms and the dressing table."""
from math import copysign, cos, exp, sin, sqrt, tau

import bmesh
from mathutils import Vector

from . import draw
from .kit import Prop, X, Y, arc, curve, oblong, soft, turned


def full(x, power):
    """The sine or cosine of a circle (power 2), or of a line between a circle and a box."""
    return copysign(abs(x) ** (2 / power), x)


def egg(a, b, power, z, n):
    """A level ring between an oval (power 2) and a box."""
    return [(full(cos(t), power) * a, full(sin(t), power) * b, z) for t in (tau * i / n for i in range(n))]


def printed(p, spot, us, vs, ground, marks):
    """A label on a curved skin, with prints on it. spot(u, v, lift): a place on the skin, u to the right and v up.
    marks: (u from, u to, v from, v to, paint), a later one over an earlier one. The label's edge folds down into the skin."""
    us, vs = (sorted({*line, *(x for m in marks for x in m[k:k + 2])}) for line, k in ((us, 0), (vs, 2)))
    bm, paints = bmesh.new(), []
    rows = [[bm.verts.new(Vector(spot(us[max(0, min(j, len(us) - 1))], vs[max(0, min(i, len(vs) - 1))],
                                      .35 if 0 <= i < len(vs) and 0 <= j < len(us) else -.6)))
             for j in range(-1, len(us) + 1)] for i in range(-1, len(vs) + 1)]
    for i in range(1, len(rows)):
        for j in range(1, len(rows[0])):
            u, v = (us[max(j - 2, 0)] + us[min(j - 1, len(us) - 1)]) / 2, (vs[max(i - 2, 0)] + vs[min(i - 1, len(vs) - 1)]) / 2
            paints.append(next((m[4] for m in reversed(marks) if m[0] < u < m[1] and m[2] < v < m[3]), ground))
            bm.faces.new((rows[i - 1][j - 1], rows[i - 1][j], rows[i][j], rows[i][j - 1])).material_index = len(paints) - 1
    p.add(bm, faces=lambda f: paints[f.material_index])


def ribbed(p, at, rows, many, paint, turn=None):
    """A cap to screw: a round body with grooves between broad ribs. rows: (radius, height, depth of the grooves), from the bottom up."""
    at, n = Vector(at), many * 4
    ring = lambda r, z, deep: [Vector(((r - deep * (0, .12, 1, .12)[k % 4]) * cos(tau * k / n),
                                       (r - deep * (0, .12, 1, .12)[k % 4]) * sin(tau * k / n), z)) for k in range(n)]
    p.loft([[at + (turn @ q if turn else q) for q in ring(*row)] for row in rows], paint)


# For a thing on a wall: drawn as seen from the room, x to the right, y up, z towards the eye.
EAST, WEST = turned(x=90, z=90), turned(x=90, z=-90)


def moulding(p, wide, high, line, paint, closed=False):
    """A frame, or a panel with its edge. line: (how far inside the outline, height, radius of the corners), from the back round to the front."""
    if not closed:       # one more ring in each flat middle: without it the light on the edge would bleed across the whole panel
        line = [(line[0][0] + 1.5, *line[0][1:]), *line, (line[-1][0] + 1.5, *line[-1][1:])]
    p.loft([[(x, y, z) for x, y in oblong(wide - 2 * d, high - 2 * d, r, 4)] for d, z, r in line], paint, closed=closed)


def screw(p, at, r, paint, turn=None):
    """A screw with a round head. Its slot is shorter than the kit's, whose ends stick out of a head that one sees from the side."""
    p.screw(at, r, paint, turn, False)
    up = Vector((0, 0, r * .44))
    p.box(Vector(at) + (turn @ up if turn else up), (r * 1.15, r * .24, r * .24), 0, ('#33303A', 'iron'), turn)


def flower(r, z, line, n):
    """The rings of a flower with five petals. line: (share of the radius r, height over z), from the outside to the middle."""
    petal = lambda t: abs(cos(2.5 * t))
    return [[(cos(t) * q, sin(t) * q, z + high * (.4 + .6 * petal(t) ** .6)) for t in (tau * i / n for i in range(n))
             for q in [r * share * (.7 + .3 * petal(t) ** .7)]]
            for share, high in line]


INK, SNOW = ('#5B6180', 'paper'), ('#FAF7EE', 'paper')


@draw('soap_bar')
def soap_bar(p: Prop):
    """A bar from the press: two pillows that meet in a fine seam, a hollow field on both sides, and a flower in the upper one."""
    n = 70
    side = [(0, 14), (.6, 15.1), (.9, 17), (2, 19.9), (4.2, 22.9), (7, 25.4), (10, 27.2), (12.8, 28), (15.2, 27.8), (17, 27), (18.6, 26.1),
            (20.6, 25.7)]
    pillow = [egg(48 - d, 29 - min(d, .35 + d * .62), 2.7 - d * .02, z, n) for d, z in side]
    bloom = [egg(20, 14.6, 2.1, 25.5, n), *flower(13, 25.5, ((1.08, 0), (1.02, .2), (.97, 1.2), (.87, 1.9), (.68, 2), (.48, 1.5), (.34, .8)), n)]
    bloom += [egg(r, r, 2, 25.5 + high, n) for r, high in ((3.1, .9), (2.9, 1.6), (2.3, 2.2), (1.3, 2.5))]
    under = [[(x, y, 28 - z) for x, y, z in ring] for ring in reversed(pillow[1:])]
    p.loft(under + pillow + bloom, '#F49AC1')
    leaf = ((7.6, 3.6, 25.4), (7, 3.2, 26.3), (5.4, 2.3, 26.9), (3.4, .7, 27.2))
    for x in (-19.5, 19.5):
        p.loft([[(x + u, v + u * x * .012, z) for u, v, _ in egg(a, b, 1.45, 0, 24)] for a, b, z in leaf], '#F49AC1')


@draw('parents-bathroom/soap dish')
def soap_dish(p: Prop):
    """A thick oval of glazed china on a foot. The bar lies high and dry on five ribs."""
    n = 64
    wall = [(21, 1.6), (16, 1.2), (14.6, 0), (11.6, 0), (9.6, 1), (5, 3.2), (1.9, 6.4), (.4, 10.2), (0, 13.4), (.6, 15.8), (2.2, 17.2), (4.2, 16.8),
            (6.2, 14.8), (9.4, 11.6), (14, 9.2), (20, 8), (28, 7.6)]
    p.loft([egg(p.hi.x - d, p.hi.y - d, 2.15, z, n) for d, z in wall], 0)
    for y in (-40, -20, 0, 20, 40):
        long = 42 * sqrt(1 - (y / 66) ** 2)
        p.tube(soft([(-long, y, 6), (4 - long, y, 13), (long - 4, y, 13), (long, y, 6)], 6, 4), 3.6, 0, 12)


def slices(rows, n):
    """Rings for a body that lies along y. rows: (y, half its width, height of its widest line, top, bottom, power above, power below)."""
    rings = []
    for y, w, mid, top, bottom, above, below in rows:
        ring = []
        for t in (tau * i / n for i in range(n)):
            k, far = (above, top - mid) if sin(t) > 0 else (below, mid - bottom)
            ring.append((full(cos(t), k) * w, y, mid + full(sin(t), k) * far))
        rings.append(ring)
    return rings


@draw('hairbrush')
def hairbrush(p: Prop):
    """A moulded body with a bead around its cushion of air, pins with ball tips, a brass collar and a brass line in its back."""
    red, brass, rubber, pin = '#E04753', '#FFC555', '#FFE3B3', '#51324A'
    head = -47

    def paddle(y):
        far = min(abs(y - head) / 63, 1)
        return (40 * sqrt(1 - far ** 2), 12, 12 + 8.5 * (1 - far ** 5) ** .2, 12 - 12 * (1 - far ** 2.6) ** .4, 2 + 3 * (1 - far ** 4), 2.3)
    rows = [(y, *paddle(y)) for y in [head - 63 * sin(tau / 4 * k / 13) ** .75 for k in range(13, 0, -1)] + [head + 55 * k / 9 for k in range(10)]]
    # The shoulder leaves the paddle at y 8. From there on the handle is round.
    neck = [(11, 15.6, 12.4, 20.6, 4.2, 2.8, 2.2), (14.5, 12.8, 13.1, 22.6, 3.7, 2.3, 2.1), (18, 11.4, 13.7, 24.4, 3)]
    grip = curve([(23, 10.9), (31, 10.5), (44, 10.4), (60, 11.6), (76, 13.3), (90, 14), (99, 13.4), (105.4, 10.6), (108.8, 6.6), (110, 2.4)], 3)
    rows += [(*row, 2, 2)[:7] for row in neck] + [(y, r, 14, 14 + r, 14 - r, 2, 2) for y, r in grip]
    p.loft(slices(rows, 28), red)
    p.tube([(35 * cos(a), head + 56 * sin(a), 19.7) for a in (tau * k / 60 for k in range(60))], 2.7, red, 11, closed=True)
    dome = lambda far: 20 + 6.8 * (1 - far ** 2.6) ** .6
    p.turn((0, head, 0), [(53 * r, dome(r)) for r in (1, .985, .94, .86, .74, .56, .3, 0)], rubber, n=48, oval=(33 / 53, 1))
    for k in range(9):
        y = 11 * (k - 4)
        for j in range(-3, 4):
            x = 10.4 * (j + .5 * (k % 2))
            if abs(x) > 28.4 * sqrt(1 - (y / 48) ** 2):
                continue
            at, lean = Vector((x, head + y, dome(sqrt((x / 33) ** 2 + (y / 53) ** 2)))), turned(x=-y * .16, y=x * .24)
            tall = 42.4 - at.z - (abs(x) * .03 + abs(y) * .02)
            p.turn(at, [(4.4, -2.2), (2.9, .6), (1.5, 1.3)], rubber, lean, 10)
            tip = [(2.6 * cos(a), tall + 2.6 * sin(a)) for a in (-.7, 0, .6, 1.1)]
            p.turn(at, [(1.7, 0), (1.35, tall - 1.8), *tip, (0, tall + 2.6)], pin, lean, 10)
    air = (0, head + 37.4, dome(37.4 / 53))
    p.turn(air, [(3.4, -.6), (2.9, .5), (2.4, .7), (1.9, .4), (1.7, -.4)], rubber, n=14)
    p.turn(air, [(1.9, .1), (1, .1), (0, .1)], ('#5A3A32', 'rubber'), n=14)
    p.turn((0, 23, 14), soft([(10, -6), (12, -6), (13, -3.8), (11.8, -1.6), (11.8, 1.6), (13, 3.8), (12, 6), (10, 6)], .9, 2), brass, Y, 28)
    line = []
    for a in (tau * k / 48 for k in range(48)):
        x, y = 21 * cos(a), head + 38 * sin(a)
        w, _, _, low, _, _ = paddle(y)
        line.append((x, y, 12.3 - (12 - low) * (1 - abs(x / w) ** 2.3) ** (1 / 2.3)))
    p.tube(line, 1.1, brass, 10, closed=True)


@draw('tp_holder')
def paper_holder(p: Prop):
    """A pressed plate on the wall, two cast arms, and a rod between them that carries the roll. The roll spins in some rooms.
    There a script hangs the end of the paper from its front, so nothing may stand before it."""
    chrome, paper, card = '#C9D1D6', '#F4F1E6', ('#B98F5E', 'cardboard')
    y, z = -2, 123
    p.stand((0, 60, 106), turned(x=90))
    moulding(p, 122, 212, [(5, 0, 11), (1, 0, 15), (0, 1, 16), (0, 3, 16), (1, 4.6, 15), (3, 5.2, 13), (8.4, 5.2, 9), (9.6, 5.5, 8.6),
                           (11.4, 7.4, 7.4), (13.4, 8, 6)], chrome)
    for up in (-89, 89):
        screw(p, (0, up, 8), 4.6, chrome, turned(z=up * .4))
    p.stand()
    upper = curve([(57, 153), (49, 144.5), (38, 139.2), (26, 136.4), (13, 135.8), (0, 136.6), (-13, 138.1)], 4)
    arm = upper + arc((-28, z), 16, 80, 280, 18) + [(a, 2 * z - b) for a, b in upper[::-1]]
    for side in (-1, 1):
        p.slab((side * 58, 0, 0), arm, 7.6, 2.8, chrome, EAST)
        p.turn((side * 61, y, z), [(12.4, 0), (12.4, 1), (11.4, 1.8), (9.6, 1.9), (8.6, 1.5), (6.4, 2.2), (3.4, 2.9), (0, 3.1)], chrome,
               turned(y=side * 90), 32)
    p.turn((-55, y, z), [(0, 0), (8.6, 0), (8.6, 30), (9.6, 31), (9.6, 79), (8.6, 80), (8.6, 110), (0, 110)], chrome, X, 24)

    p.moving = 'paper roll'
    # Some rooms show the holder deeper than it is. The roll must be round there, or it would limp when it spins.
    tall = p.scale.y / p.scale.z
    end = [(21, 52), *((21.8 + 5 * k + at, 52.9 - deep) for k in range(5) for at, deep in ((0, 0), (3.6, 0), (4.3, .7))), (46.8, 52.9), (49.2, 52.4),
           (51, 50.8), (51.8, 48.6), (52, 45)]
    around_ = [tau * k / 52 for k in range(52)] + [tau - .012]
    # The last sheet ends in a fine step, so that one sees the roll turn.
    ring = lambda r, x: [(x, y + cos(t) * r * (1 - .012 * t / tau * r / 52), z + sin(t) * r * tall * (1 - .012 * t / tau * r / 52)) for t in around_]
    p.loft([ring(r, x) for r, x in end] + [ring(r, -x) for r, x in end[::-1]], paper, closed=True)
    p.turn((-52.7, y, z), [(18.8, 0), (21.2, 0), (21.2, 105.4), (18.8, 105.4), (18.8, 0)], card, X, 32, (tall, 1))
    if not p.prop.get('behaviour'):
        over = [(y - r * cos(a), z + r * tall * sin(a)) for r, a in ((50.6, 1), (51.6, .8), (52.2, .6), (52.5, .4), (52.8, .2), (53, 0))]
        hang = over + [(-55.4, 112), (-56, 98), (-55.6, 84), (-54.6, 72)]
        p.sheet([[(-52, b, c), (0, b - .5, c), (52, b, c)] for b, c in hang[::-1]], paper, .9)


@draw('parents-bathroom/south spindle', 'parents-bathroom/north spindle')
def spindle_end(p: Prop):
    """The spring end of the rod, between the roll and the arm."""
    p.turn((0, 0, 0), [(0, -4), (8.6, -4), (9.6, -3.4), (10, -2), (10, 2), (9.6, 3.4), (8.6, 4), (0, 4)], 0, Y, 28)


def pill_bottle(p, r, tall, lid, front, cap):
    """A blown bottle under a wide cap that children cannot open. The chemist's label goes nearly all the way round.
    front: where the label looks, in degrees."""
    neck, face = tall - lid, tau * front / 360
    foot, shoulder = arc((r - 2.6, 2.6), 2.6, -80, 0, 3), arc((r - 4, neck - 7), 4, 0, 60, 4)
    p.turn((0, 0, 0), [(0, 1.8), (r * .62, 1.6), (r * .7, .2), *foot, *shoulder, (r - 3.4, neck - 1.6), (r - 3.4, neck + 2)], 0, n=40)
    low, high, teal, sun, red = 7, neck - 9, ('#3E8FA8', 'paper'), ('#F6C945', 'paper'), ('#D8453C', 'paper')
    up = lambda share: low + (high - low) * share
    marks = [(-2.6, 2.6, up(.8), high, teal), (-.64, -.56, up(.83), up(.97), SNOW), (-.7, -.5, up(.875), up(.925), SNOW),
             (-.38, .6, up(.875), up(.925), SNOW), (-.7, .3, up(.62), up(.7), INK), (-.7, .6, up(.48), up(.52), INK),
             (-.7, .5, up(.36), up(.4), INK), (-.7, -.1, up(.24), up(.28), INK), (1.05, 1.85, up(.14), up(.7), sun),
             (1.15, 1.75, up(.52), up(.62), red), (1.15, 1.75, up(.36), up(.4), INK), (1.15, 1.55, up(.24), up(.28), INK)]
    printed(p, lambda u, v, lift: ((r + lift) * cos(face + u), (r + lift) * sin(face + u), v), [-2.6 + .26 * k for k in range(21)],
            [low, high], SNOW, marks)
    wide = r + 2
    ribbed(p, (0, 0, neck), [(wide - 2, .5, 0), (wide - .4, 0, 0), (wide, .8, 0), (wide, 2.6, 0), (wide - .4, 3.2, .9), (wide - .4, lid - 3.2, .9),
                             (wide - 1, lid - 1.6, .2), (wide - 2.4, lid - .4, 0), (wide - 4, lid, 0), (wide - 5.6, lid - .3, 0),
                             (wide - 6.8, lid - 1.2, 0), (wide - 9, lid - 1.2, 0), (wide - 10, lid - .5, 0)], 24, cap)


@draw('parents-bathroom/pill bottle')
def pills_of_the_parents(p: Prop):
    """The lid is the second old paint. The label looks into the room, to the west."""
    pill_bottle(p, 20, 88, 18, 180, ('old', 1))


@draw('bathroom/mirror cabinet')
def pills_of_the_children(p: Prop):
    """The cabinet's own shape is this bottle: its walls and its door are drawings of their own, further down."""
    pill_bottle(p, 18, 75, 15, 0, ('#F4F1E6', 'plastic'))


def paste_tube(p, long, neck=0):
    """A soft tube on its belly along y: pressed flat and crimped at one end, round at the other, with the dent of a thumb.
    neck: how high the middle of the neck lies."""
    n, wide = 40, 17
    line = curve([(11 - long, wide, -9, 1.5, 5), (17 - long, wide, -8.9, 2.4, 4), (36 - long, wide - .1, -7, 6, 3),
                  (62 - long, wide - .5, -4.2, 9.8, 2.4), (long - 44, wide - 1.1, -1.6, 13.2, 2.1), (long - 24, 15.8, -.7, 14.3, 2),
                  (long - 17.6, 15.3, -.6, 14.2, 2), (long - 15.2, 13.8, neck * .3, 12.9, 2), (long - 12, 10.4, neck * .7, 10.2, 2),
                  (long - 9.4, 8.6, neck, 8.6, 2)], 6)

    def skin(y, t, lift=0.0):
        i = next((i for i in range(1, len(line)) if line[i][0] >= y), len(line) - 1)
        share = max(0, min((y - line[i - 1][0]) / max(line[i][0] - line[i - 1][0], 1e-6), 1))
        _, w, mid, high, k = line[i - 1].lerp(line[i], share)
        x, z = full(cos(t), k), full(sin(t), k)
        thumb = 3.2 * max(z, 0) * exp(-((x * w - 3) / 9) ** 2 - ((y - long + 62) / 15) ** 2)
        return x * (w + lift), y, mid + z * (high + lift) - thumb
    round_ = [tau * k / n for k in range(n)]
    # The two stripes lean across the tube. They leave the shoulder level and come to rest again before the crimp.
    sway = lambda y, t: max(0, min((long - 20 - y) / 26, 1, (y + long - 22) / 26)) * (8 * cos(t) + 3.5 * sin(2 * t))
    white, blue, red = 0, ('#2F8FC4', 'plastic'), ('#E0453A', 'plastic')
    bands = [(-long + 1.3 * k, white) for k in range(9)] + [(y - long, white) for y in (12, 15, 17, 20)] + [(23 - long, blue), (26 - long, white)]
    bands += [(26 - long + (2 * long - 84) * k / 7, white) for k in range(1, 7)]
    bands += [(long - 58, red), (long - 52, white), (long - 48.6, blue), (long - 42, blue), (long - 34, blue), (long - 27, blue), (long - 21, white)]
    bands += [(long - d, white) for d in (18.6, 17.4, 16.4, 15.2, 13.6, 12, 10.6, 9.4)]
    rings = [[(cos(t) * wide if abs(cos(t)) < .98 else copysign(wide, cos(t)), y,
               -9 + copysign(1.55 if k % 2 else 1, sin(t)) * min(1, abs(sin(t)) * 6)) for t in round_] for k, (y, _) in enumerate(bands[:9])]
    rings += [[skin(y + sway(y, t), t) for t in round_] for y, _ in bands[9:]]
    rings += [[(r * cos(t), long - d, neck + r * sin(t)) for t in round_]
              for r, d in ((8.4, 8.6), (8.4, 7.6), (9.2, 6.8), (9.2, 6), (8.4, 5.2), (8.4, -2))]
    bm, paints = bmesh.new(), [paint for _, paint in bands] + [white] * 6
    rows = [[bm.verts.new(Vector(q)) for q in ring] for ring in rings]
    for low, high, paint in zip(rows, rows[1:], range(len(paints))):
        for j in range(n):
            bm.faces.new((low[j], low[j - 1], high[j - 1], high[j])).material_index = paint
    bm.faces.new(rows[0])
    bm.faces.new(rows[-1][::-1])
    p.add(bm, faces=lambda f: paints[f.material_index])
    for a, b, c, d in ((34, 62, .255, .325), (34, 52, .212, .232), (34, 58, .172, .192)):
        printed(p, lambda u, v, lift: skin(-u, tau / 2 - v, lift * .5), [long - b + (b - a) * k / 6 for k in range(7)],
                [tau * (c + (d - c) * k / 3) for k in range(4)], blue, [])


def paste_cap(p, at, r, long, paint):
    """The cap of a tube: wide at its foot, so that the tube can stand on it."""
    ribbed(p, at, [(r - 2, .5, 0), (r - .4, 0, 0), (r, .8, 0), (r, 2.6, 0), (r - .5, 3.6, .8), (r - 1.4, long - 4, .8), (r - 1.7, long - 2.4, .3),
                   (r - 2.8, long - .7, 0), (r - 4.2, long, 0), (r - 5.2, long - .3, 0), (r - 6, long - 1, 0)], 18, paint, Y)


@draw('parents-bathroom/toothpaste')
def toothpaste_of_the_parents(p: Prop):
    """The neck points south. The cap is the second old paint."""
    p.stand((0, 0, 15), turned(z=180))
    paste_tube(p, 75)
    paste_cap(p, (0, 73.5, 0), 12, 23.5, ('old', 1))


@draw('bathroom/toothpaste')
def toothpaste_of_the_children(p: Prop):
    paste_tube(p, 80, -2.5)


@draw('bathroom/toothpaste cap')
def cap_of_the_children(p: Prop):
    paste_cap(p, (0, -11, 0), 10.5, 21, 0)


@draw('bathroom/cold cream jar')
def cold_cream(p: Prop):
    """A thick glass jar with a wide lid to screw, a gold line under it, and a flower in the lid."""
    cream, gold, pink = ('#FBF6EA', 'plastic'), ('#E3B341', 'brass'), ('#E88BA6', 'paper')
    p.turn((0, 0, -25), [(0, 1.6), (21, 1.4), (23.4, 0), (26, 0), *arc((26.6, 3), 3, -70, 0, 4), *arc((26.6, 20), 3, 0, 60, 4), (26.6, 24),
                         (26.6, 28)], 0, n=56)
    p.turn((0, 0, 0), [(26, -1.2), (28.4, -1.2), (28.9, -.6), (28.9, .6), (28.4, 1.2), (26, 1.2)], gold, n=56)
    ribbed(p, (0, 0, 1.6), [(28.4, .4, 0), (29.7, 0, 0), (30, .8, 0), (30, 2.4, 0), (29.5, 3, .8), (29.5, 17, .8), (29, 18.8, .3), (27.4, 21, 0),
                            (25.4, 22.4, 0), (23.6, 22.6, 0), (22, 22, 0), (20.6, 21.2, 0), (12, 21.6, 0)], 26, cream)
    p.loft(flower(11, 23, ((1, 0), (.98, .7), (.9, 1.1), (.7, 1.3), (.4, 1)), 50), ('#E88BA6', 'plastic'))
    p.ball((0, 0, 23.6), (2.8, 2.8, 1.4), ('#E3B341', 'plastic'), 14)
    marks = [(-1, 1, -18.6, -17.6, pink), (-1, 1, -8.4, -7.4, pink), (-.42, .42, -13, -10.4, INK), (-.28, .28, -15.8, -14.8, INK)]
    printed(p, lambda u, v, lift: ((29.6 + lift) * cos(u), (29.6 + lift) * sin(u), v), [-1 + .2 * k for k in range(11)], [-19.5, -6.5], SNOW, marks)


@draw('bathroom/mouthwash')
def mouthwash(p: Prop):
    """A flask with broad shoulders and a hollow for the label. Its cap is the cup to rinse from."""
    n, snow, leaf = 48, ('#F4F1E6', 'plastic'), ('#2E7D48', 'paper')
    wall = [(-83.4, 5, 3), (-85, 4, 3.2), (-85, 2.6, 3.4), (-83.6, .8, 3.6), (-81, 0, 3.8), (-66, 0, 3.8), (-64, .8, 3.8), (-62, 1.2, 3.8),
            (14, 1.2, 3.8), (16, .8, 3.8), (18, 0, 3.8), (24, 0, 3.7), (30, .7, 3.5), (36, 2.6, 3.2), (41, 5.6, 2.9), (45, 9.4, 2.5)]
    rings = [egg(22.5 - d * .82, 30 - d * 1.25, k, z, n) for z, d, k in wall]
    rings += [egg(r, r, 2, z, n) for r, z in ((12.4, 48.4), (11.2, 50.4), (11, 52), (13.4, 52.6), (13.8, 53.4), (13.4, 54.2), (11, 54.8), (11, 58))]
    p.loft(rings, 0)
    ribbed(p, (0, 0, 55.6), [(14.4, .4, 0), (15.6, 0, 0), (16, .8, 0), (16, 3, 0), (15.4, 3.8, .8), (14.6, 21, .8), (14.5, 23, .2), (14.8, 24, 0),
                             (14.8, 26, 0), (13.6, 28.4, 0), (11.8, 29.4, 0), (10.4, 29, 0), (9.6, 28, 0)], 22, snow)
    across = lambda u: 21.5 * (1 - min(abs(u) / 28.5, 1) ** 3.8) ** (1 / 3.8)
    marks = [(-24, 24, -8, 11, leaf), (-12, 12, -1.6, 4.6, SNOW), (-15, 15, -20, -16.4, INK), (-15, 9, -27, -25, INK), (-15, 12, -32, -30, INK),
             (-24, 24, -52, -46, leaf)]
    for way in (1, -1):
        printed(p, lambda u, v, lift: (way * (across(u) + lift), way * u, v), [-24, -21.6, -18, -12, -6, 0, 6, 12, 18, 21.6, 24],
                [-59, 11], SNOW, marks)


def socket(p, y):
    """One of the two sockets of an outlet: a lobe with two slots, and a round hole for the earth pin."""
    lobe = arc((0, 0), 17, -52, 52, 8) + arc((0, 0), 17, 128, 232, 8)
    slot = lambda x, high: [(x + a, 4 + b) for a, b in oblong(2.6, high, .8, 2)]
    p.slab((0, y, 11.6), lobe, 6, 1.4, 0, holes=[slot(-6.4, 9.4), slot(6.4, 7.6), arc((0, -7.4), 2.7, 0, 336, 14)])
    p.box((0, y, 11.2), (22, 24, 1.6), 0, ('#2C2A33', 'plastic'))


@draw('parents-bathroom/mirror cabinet')
def outlet_of_the_parents(p: Prop):
    """The cabinet's own shape is the outlet beside it: the walls and the door are drawings of their own, below.
    The old one had its sockets to the wall. These look into the room."""
    p.stand((0, 0, 57.5), WEST)
    moulding(p, 76, 115, [(6, -16, 4), (3.6, -15.6, 5), (3, -14.6, 5), (3, 4, 5), (.8, 4.6, 7), (0, 5.8, 7.5), (0, 7.4, 7.5), (.5, 9, 7.2),
                          (1.8, 10.6, 6.2), (3.8, 11.6, 5), (6, 11.8, 4)], 0)
    for y in (-24, 24):
        socket(p, y)
    screw(p, (0, 0, 11.8), 4, ('#C9D1D6', 'chrome'), turned(z=24))


# The cabinet over the parents' basin: painted boards, a cornice, and a door with a moulded frame.
BRASS = ('#E0B040', 'brass')


def wall_board(p, out, r):
    """A side wall between the boards above and below, with a tongue that goes into both. out: 1 or -1, where its outside is."""
    x, y, z = p.size
    p.box((0, -out * .3, 0), (x, y - .6, z - 2 * y + .6), r, 0)
    p.box((4, -out * 1.5, 0), (x - 24, 4, z - y + 1), 0, 0)


@draw('parents-bathroom/cabinet side south')
def cabinet_south(p: Prop):
    """With the magnet that holds the door shut, some way above the shelf."""
    wall_board(p, -1, 2.4)
    p.box((-52, 11, 80), (17, 8, 34), 2, ('#F4F1E6', 'plastic'))
    for x in (-55, -50):
        p.box((x, 11, 80), (1.8, 9, 26), .6, ('#B9BDC4', 'steel'))


@draw('parents-bathroom/cabinet side north')
def cabinet_north(p: Prop):
    """With the fixed leaves of the two hinges."""
    wall_board(p, 1, 2.4)
    for z in (-235, 235):
        p.box((-62.7, -.6, z), (1.8, 11, 56), .8, BRASS)
        for up in (-17, 17):
            screw(p, (-63.6, -.6, z + up), 2.8, BRASS, turned(y=-90) @ turned(z=up))


def cornice(p, turn=None):
    """A board with a small cornice, that lies over the door too."""
    p.stand((0, 0, 0), turn)
    x, y, z = p.size
    p.box((0, 0, 0), (x, y, z), 2.4, 0)
    line = [(-3, 6.6), (-.8, 7.6), (.6, 7.8), (2, 8.1), (3, 8.7), (4, 8.6), (5.2, 9), (5.9, 9.9), (6, 10.8), (5.7, 11.8), (4.8, 12.8), (3.4, 13.4),
            (1.6, 13.6), (0, 13.6)]
    p.loft([[(u - d / 2, v, h) for u, v in oblong(x + d, y + 2 * d, 2.6, 3)] for d, h in line], 0)


@draw('parents-bathroom/cabinet top')
def cabinet_top(p: Prop):
    cornice(p)


@draw('parents-bathroom/cabinet bottom')
def cabinet_bottom(p: Prop):
    cornice(p, turned(x=180))


@draw('parents-bathroom/cabinet back')
def beadboard(p: Prop):
    """Nine narrow boards, each with a bead along one side."""
    x, y, z = p.hi
    bead = ((.5, 2.6), (2.4, .3), (3.6, 0), (43.8, 0), (45, .4), (46, 2.4), (46.8, 1), (48, .2), (49.4, .2), (50.8, 1), (51.7, 2.6))
    front = [(-y + 2 * y / 9 * k + at, x - deep) for k in range(9) for at, deep in bead]
    p.loft([[(-q, w, h) for w, q in [(-y, -x), (y, -x), *front[::-1]]] for h in (-z, z)], 0)


@draw('parents-bathroom/cabinet shelf')
def cabinet_shelf(p: Prop):
    """A board with a round nose, on four brass pins."""
    x, y, z = p.hi
    p.slab((0, 0, 0), [(-u, w) for u, w in soft([(x, z), (-x, z), (-x, -z), (x, -z)], 5, 5)][::-1], 2 * y, 1, 0, turned(x=90))
    for u in (-36, 36):
        for w in (-1, 1):
            p.turn((u, w * (y + .5), -z - 2), [(0, 0), (3.6, 0), (3.6, 1.4), (2.4, 2), (2.4, 11), (1.8, 12), (0, 12)], BRASS, turned(x=90 * w), 14)


@draw('parents-bathroom/moving cabinet door')
def door_of_the_parents(p: Prop):
    """A moulded frame round the mirror, a panel on the inside, and the barrels of two brass hinges.
    The reflection lies over the glass as far as 213 mm to the sides: the frame begins outside of it."""
    p.stand((0, 0, 0), WEST)
    back = [(47, -3.4, 3), (45.4, -3.8, 3.6), (44.6, -5, 4), (43.8, -7.2, 4), (42, -8, 4.6), (3, -8, 4), (1, -7.4, 5), (0, -5.8, 5.6)]
    front = [(0, 6, 5.6), (.6, 7.8, 5.4), (2, 8.8, 5), (4.6, 9.2, 4), (5.4, 9.9, 3.8), (6.6, 10.6, 3.6), (8.8, 11, 3.4), (11.4, 12, 3),
             (14, 13.8, 2.6), (17, 15.4, 2.4), (20.4, 16, 2), (23.6, 15.5, 1.6), (25.4, 14.3, 1.2),
             (26, 13.9, 1), (28, 14.6, 1), (29.8, 14.5, 1), (31, 13.4, 1), (31.4, 10, 1)]
    moulding(p, 500, 700, back + front, 0)
    for z in (-235, 235):
        ends = [(0, 0), (1.2, .3), (2, 1.4), (1.8, 2.8), (1.5, 3.4), (3, 4), (4, 4.4)]
        gaps = [(r, 4.4 + 18.4 * k + at) for k in range(3) for r, at in ((4, 0), (4, 17.2), (3.2, 17.8), (3.2, 18))]
        p.turn((-250, z - 32, 8), ends + gaps + [(4, 59.6)] + [(r, 64 - h) for r, h in ends[::-1]], BRASS, turned(x=-90), 14)
    p.box((224, 80, -8.4), (13, 26, 1.6), .7, ('#B9BDC4', 'steel'))


@draw('parents-bathroom/moving cabinet mirror')
def glass_of_the_parents(p: Prop):
    """Bevelled glass. Its face stays where it was, because the reflection lies just before it."""
    p.stand((0, 0, 0), WEST)
    moulding(p, 450, 650, [(0, -3.5, 1), (0, 1.4, 1), (10.4, 3.5, 1)], 0)


@draw('parents-bathroom/moving cabinet knob')
def cabinet_knob(p: Prop):
    """A turned knob: a flat foot, a thin neck and a round head."""
    line = curve([(8.4, -8.4), (7.7, -7.5), (5.6, -6.5), (4.1, -5), (3.6, -3.4), (4.5, -1.9), (7.5, -.6), (9.5, 1.6), (10, 4), (9.3, 6.6), (7.2, 8.7),
                  (4, 9.8), (0, 10)], 3)
    p.turn((0, 0, 0), [(0, -10), (7.6, -10), (8.2, -9.8), (8.4, -9.2), *line], 0, turned(y=-90), 36)


# The cabinet over the children's basin: enamelled sheet steel, with a chrome frame round the glass.
CHROME = ('#C9D1D6', 'chrome')


def folded(p, turn=None):
    """The steel above or below: its ends are bent round the corners of the cabinet, and the front has a rolled edge."""
    p.stand((0, 0, 0), turn)
    x, y, z = p.hi
    ends = arc((y - 9, z - 9), 9, 90, 0, 6)
    p.slab((0, 0, 0), [*[(-u, w) for u, w in ends[::-1]], *ends, (y, -z), (-y, -z)][::-1], 2 * x, 3, 0, EAST)
    p.tube([(x - 3.4, u, -z + 1.4) for u in (15 - y, 0, y - 15)], 3, 0, 10)


@draw('bathroom/cabinet top')
def steel_top(p: Prop):
    folded(p)


@draw('bathroom/cabinet bottom')
def steel_bottom(p: Prop):
    folded(p, turned(x=180))


@draw('bathroom/cabinet side south')
def steel_south(p: Prop):
    wall_board(p, -1, 2.8)


@draw('bathroom/cabinet side north')
def steel_north(p: Prop):
    """With a rubber bump that takes the noise out of the door."""
    wall_board(p, 1, 2.8)
    for z in (-250, 250):
        p.turn((58, -11, z), [(0, 0), (3.8, 0), (3.8, 4), (3.2, 5.8), (1.8, 6.6), (0, 6.8)], ('#5A5660', 'rubber'), turned(y=90), 16)
        p.box((56, -10.5, z), (4, 8, 13), 1, 0)


@draw('bathroom/cabinet back')
def steel_back(p: Prop):
    """A pressed sheet: two raised fields, and between the shelf and the bottles the slot for old razor blades."""
    _, y, z = p.hi
    p.stand((0, 0, 0), EAST)
    p.box((0, 0, -2), (2 * y, 2 * z, 6), .8, 0)
    for middle, high in ((158, 268), (-158, 268)):
        p.stand((0, 0, middle), EAST)
        moulding(p, 2 * y - 40, high, [(0, 0, 16), (.6, 1.6, 16), (2, 3.2, 15), (4, 4.6, 13), (6.4, 5, 11)], 0)
    p.stand((0, 0, -66), EAST)
    p.slab((0, 0, 5.6), oblong(52, 17, 5), 2.4, .9, CHROME, holes=[oblong(27, 3.4, 1.6, 3)])
    p.box((0, 0, 5.2), (32, 8, 1), 0, ('#2C2A33', 'iron'))
    for u in (-20, 20):
        screw(p, (u, 0, 6.8), 2.4, CHROME, turned(z=u * 3))


@draw('bathroom/cabinet shelf')
def steel_shelf(p: Prop):
    """A steel shelf whose front is folded down and rolled in, so that it does not bend."""
    x, y, z = p.hi
    line = [(-x, z), (x - 4, z), (x - 1.2, z - .8), (x, z - 3), (x, -z - 3), (x - 1, -z - 4.8), (x - 3, -z - 5.4), (x - 5, -z - 4.6),
            (x - 5.4, -z - 2.4), (x - 4.6, -z), (-x, -z)]
    p.loft([[(u, w, h) for u, h in line[::-1]] for w in (y - .4, .4 - y)], 0)


@draw('bathroom/moving cabinet door')
def door_of_the_children(p: Prop):
    """A steel tray with round edges, a chrome frame that holds the glass, and one long hinge from top to bottom.
    The reflection lies over the glass as far as 213 mm to the sides: the frame begins outside of it."""
    p.stand((0, 0, 0), EAST)
    tray = [(20, -4.4, 6), (18, -4.8, 7), (16.4, -6, 8), (15, -8.4, 9), (13.4, -9, 10), (3, -9, 13), (.8, -8, 14), (0, -6, 15), (0, 2, 15),
            (.5, 4.8, 15), (2, 7.2, 14.4), (4.4, 8.6, 13.4), (7, 9, 12), (28, 9, 8)]
    moulding(p, 500, 650, tray, 0)
    moulding(p, 500, 650, [(18.6, 7, 10), (18.8, 10, 10), (20, 12.4, 9.6), (22, 14, 9), (24.6, 14.8, 8), (27.4, 14.6, 7), (29.8, 13.8, 6.2),
                           (31, 13.7, 5.8), (33, 14, 5), (34.6, 13.6, 4.4), (35.4, 12.6, 4), (35.4, 9, 4), (28, 7, 6)], CHROME, closed=True)
    line, step = [(0, 0)], 48
    for k in range(13):
        line += [(2.6, step * k + .1), (3.4, step * k + .9), (3.4, step * k + step - 1), (2.6, step * k + step - .2)]
    p.turn((-250, -312, 8), line + [(0, 13 * step)], CHROME, turned(x=-90), 12)
    for u, v in ((-226, 0), (226, 0), (0, -301), (0, 301), (-226, 200), (226, 200), (-226, -200), (226, -200)):
        screw(p, (u, v, -4.6), 3, CHROME, turned(x=180, z=u + v))


@draw('bathroom/moving cabinet mirror')
def glass_of_the_children(p: Prop):
    """Bevelled glass. Its face stays where it was, because the reflection lies just before it."""
    p.stand((0, 0, 0), EAST)
    moulding(p, 450, 600, [(0, -2.5, 1), (0, 1, 1), (10, 2.5, 1)], 0)


@draw('bathroom/moving cabinet pull')
def cabinet_pull(p: Prop):
    """A bent chrome rod on two small feet."""
    p.stand((0, 0, 0), EAST)
    p.tube(soft([(0, -46, -7), (0, -46, 4), (0, 46, 4), (0, 46, -7)], 12, 8), 4, 0, 14)
    for v in (-46, 46):
        p.turn((0, v, -8), [(0, 0), (7.6, 0), (8.1, .8), (7.6, 2), (5.4, 3), (4.2, 5), (3.6, 5.4)], 0, n=20)
    for v in (-20, 0, 20):
        p.turn((0, v, 4), [(3.6, -1.8), (4.7, -1.2), (4.9, 0), (4.7, 1.2), (3.6, 1.8)], 0, turned(x=90), 16)


# The laundry hamper: canes woven in and out of upright stakes, with twisted ropes for its bands, its foot and its rim.
def cane(*colours):
    return [(c, 'straw') for c in colours]


ORANGE, YELLOW = cane('#D98448', '#D07B40', '#E08E52'), cane('#FFCD7E', '#F6C170')
TEAL, BROWN = cane('#63C6BF', '#59B9B2', '#6FCFC8'), cane('#95503B', '#8B4936')
LEATHER = ('#7A4630', 'leather')


def canes(p, many, paints):
    """Bent canes, many at once. many: (rows of points along the cane, from the lower edge over the front to the upper edge,
    each from left to right as seen from outside; the number of its paint, or one for each step along it)."""
    bm = bmesh.new()
    for rows, paint in many:
        rows = [[bm.verts.new(Vector(q)) for q in row] for row in rows]
        for low, high in zip(rows, rows[1:]):
            for j in range(1, len(low)):
                bm.faces.new((low[j - 1], low[j], high[j], high[j - 1])).material_index = paint[j - 1] if isinstance(paint, list) else paint
    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=.001)       # so rings close, and an end becomes a tip
    p.add(bm, faces=lambda f: paints[f.material_index])


def weave(p, place, heights, waves, wide, paints, deep=5.6, first=0):
    """Canes that go before one stake and behind the next, each row the other way than the last one.
    place(height, t, up, out): a point of the wall. A cane changes its tint where it is out of sight, behind a stake."""
    shape, many = ((-.49, -.06), (-.26, .1), (.26, .1), (.49, -.06), (-.49, -.06)), []
    for i, height in enumerate(heights, first):
        line = [(tau * (k / 5 + .5 * (i % 2)) / waves, -deep * cos(tau * k / 5)) for k in range(waves * 5 + 1)]
        rows = [[place(height, t, up * wide, out * wide + wave) for t, wave in line] for up, out in shape]
        many.append((rows, [(k // 5 * (7 + i) + i * 5) % 11 % len(paints) for k in range(waves * 5)]))
    canes(p, many, paints)


def stakes(p, place, many, line, paint, half=7.5):
    """The upright canes. line: the heights at which each of them bends."""
    shape = ((1, 0), (.5, .36), (-.5, .36), (-1, 0), (1, 0))
    canes(p, [([[place(h, tau * k / many, half * side, half * out) for h in line] for side, out in shape], 0) for k in range(many)], [paint])


def rope(p, place, long, many, r, paints, front=0, show=185):
    """Three canes twisted into a rope of this length and radius: only the side of it that shows. There each piece of a cane
    comes out of the rope and dives into it again. place(t, up, out): a point near the rope's middle line. many: how many
    pieces. front: the middle of the side that shows, in degrees up from straight out. show: how far this side goes round."""
    pitch, orbit, own = 3 * long / many / tau, .36 * r, .64 * r          # pitch: the way along the rope for one radian of the twist
    slope, steps, pieces = sqrt(pitch ** 2 + orbit ** 2), round(show / 37), []
    turns = [tau / 360 * (front + show * (i / steps - .5)) for i in range(steps + 1)]
    for k in range(many):
        tips = [[place(tau * (k / many + pitch * a / long), 0, 0)] for a in (turns[0] - .3, turns[-1] + .3)]
        rows = []
        for b in (-1.6, -.96, -.32, .32, .96, 1.6, -1.6):
            away, aside, row = orbit + own * cos(b), own * sin(b), []
            for a in turns:
                along, across = pitch * a - aside * orbit / slope, aside * pitch / slope
                row.append(place(tau * (k / many + along / long), away * sin(a) + across * cos(a), away * cos(a) - across * sin(a)))
            rows.append(tips[0] + row + tips[1])
        pieces.append((rows, k % len(paints)))
    canes(p, pieces, paints)


def binding(p, side, flat, line, rivets):
    """Leather folded round an oval rim, at the back. side: 1 or -1. flat: the oval's depth for one of its width.
    line: (radius in the oval, height, share of the width) of its outer side, from one end round to the other.
    rivets: (radius, height, where it looks: -90 out of the basket, 90 into it, 0 up, 180 down)."""
    place = lambda r, u: (u, flat * sqrt(r ** 2 - u ** 2))
    middle, rings = lambda r: side * (95 + .18 * (r - 303)), []        # the rim is askew here, and the leather lies square to it
    for i, (r, z, share) in enumerate(line):
        along = (Vector(line[min(i + 1, len(line) - 1)][:2]) - Vector(line[max(i - 1, 0)][:2])).normalized()
        tip = .9 if i in (0, len(line) - 1) else 0
        rings.append([(*place(r - along.y * deep, middle(r) + u * share), z + along.x * deep)
                      for u, deep in ((15, 1), (13.4, tip), (-13.4, tip), (-15, 1), (-14, 2.4), (14, 2.4))])
    p.loft(rings, LEATHER)
    for r, z, way in rivets:
        p.turn((*place(r, middle(r)), z), [(0, 0), (5, 0), (4.6, 1.6), (2.6, 2.8), (0, 3.1)], BRASS, turned(x=way, z=-13.6 * side), 14)


@draw('laundry_hamper')
def laundry_hamper(p: Prop):
    """An oval basket on a twisted foot, with two bands and a rim in other colours, and open inside.
    The lid turns well above the rim. So the leather at the back is not one strap, but a binding on each of the two rims.
    The wall behind the canes and the whole inside keep the old brown, which has a fine weave of its own."""
    flat, wall = .74, lambda z: 238 + .0779 * (z - 55) if z < 545 else 290
    side = lambda height, t, up, out: ((wall(height + up) + out) * cos(t), (wall(height + up) + out) * flat * sin(t), height + up)
    p.turn((0, 0, 0), [(0, 5), (224, 5), (229, 55), (265, 532), (279, 552), (279, 606), (272, 612), (256, 612), (252.4, 610.4), (250.6, 606.6),
                       (250, 600), (223, 56), (218, 53), (0, 53)], '#95503B', n=56, oval=(1, flat))
    # Both ends of a stake lie inside the wall.
    stakes(p, lambda height, t, along, out: side(height, t + along / 250, 0, out - 14 * (height > 600) - 12 * (height < 45)), 28,
           [38, 52, 538, 556, 597, 604], cane('#B4683A')[0])
    weave(p, side, [55 + 30 * (k + .5) for k in range(6)], 14, 30, ORANGE)
    weave(p, side, [260 + 30 * (k + .5) for k in range(3)], 14, 30, ORANGE, first=7)
    weave(p, side, [375 + 31 * (k + .5) for k in range(5)], 14, 31, ORANGE, first=11)
    weave(p, side, [565.4, 589.8], 14, 24.4, TEAL)
    for height, out, r, many, paints, *shown in ((27, -14, 24, 24, BROWN), (247.5, 1, 13, 34, YELLOW), (362.5, 1, 13, 35, YELLOW),
                                                 (541.4, 11, 12.6, 36, YELLOW, -12, 222), (609.6, -7, 10, 40, YELLOW, 38, 260)):
        at = wall(height) + out
        rope(p, lambda t, up, o: ((at + o) * cos(t), (at + o) * flat * sin(t), height + up), 5.5 * at, many, r, paints, *shown)
    line = [(302.5, 557, .62), (302.6, 559, .86), (302.6, 563, 1), (302.6, 582, 1), (301.6, 598, 1), (299, 608, 1), (294.5, 616, 1), (288, 620.9, 1),
            (280, 622, 1), (272.5, 619.5, 1), (265, 616.6, 1), (257, 615, 1), (251, 612, 1), (247.6, 606, 1), (246.6, 598, 1), (244.7, 563, 1),
            (244.5, 559, .86), (244.4, 557, .62)]
    for back in (-1, 1):
        binding(p, back, flat, line, ((302.4, 567, -90), (244.9, 567, 90)))


@draw('parents-bathroom/moving hamper lid')
def hamper_lid(p: Prop):
    """The same weave, lying down: a coil in the middle, stakes that fork half way out, and a rope for the rim.
    The underside is plain wickerwork on ribs and two hoops."""
    flat, dome = .745, lambda r: 8.4 - 9 * (r / 280) ** 2
    top = lambda r, t, inwards, out: ((r - inwards) * cos(t), (r - inwards) * flat * sin(t), dome(r - inwards) + out)
    p.turn((0, 0, 0), [(0, -9), (262, -13), (286, -9), (286, -2), *((r, dome(r) - 7) for r in (240, 200, 150, 100, 50)), (0, 1.4)], 0, n=64,
           oval=(1, flat))
    lie = lambda r, t, along, out: ((r * cos(t) - along * sin(t)), r * flat * sin(t) + along * cos(t), dome(r) + out)
    stakes(p, lie, 14, [140, 96, 60, 36], YELLOW[1], 5.6)
    stakes(p, lie, 28, [282, 240, 200, 160, 136], YELLOW[1], 6.4)
    weave(p, top, [113, 89, 65], 7, 24, YELLOW, 4.2)
    weave(p, top, [264.5, 239.5, 214.5, 189.5, 164.5], 14, 25, YELLOW, 4.2)
    p.tube([top(138.5, tau * k / 72, 0, 2) for k in range(72)], 7, YELLOW[0], 10, closed=True)
    p.tube([((3 + 2.55 * t) * cos(t), (3 + 2.55 * t) * flat * sin(t), dome(0) + 1.5) for t in (tau * k / 20 for k in range(56))], 7.6, YELLOW[0], 10)
    rope(p, lambda t, up, o: ((288 + o) * cos(t), (288 + o) * flat * sin(t), -3 + up), 1583, 40, 13.4, YELLOW, show=360)
    for t in (tau * k / 14 for k in range(14)):
        p.tube([(r * cos(t), r * flat * sin(t), -10.4 - r / 90) for r in (60, 268)], 4.4, YELLOW[1], 10)
    for r in (76, 180):
        p.tube([(r * cos(t), r * flat * sin(t), -11.4 - r / 90) for t in (tau * k / 48 for k in range(48))], 4.6, YELLOW[0], 10, closed=True)
    line = [(240, -15.4, .62), (242, -15.5, .86), (246, -15.6, 1), (262, -16, 1), (272, -17.6, 1), (281, -19.2, 1), (290, -19.2, 1),
            (297.5, -16.4, 1), (302.4, -10.6, 1), (304.2, -3.4, 1), (303.4, 3.4, 1), (299.8, 8.6, 1), (294, 12, 1), (286, 13.4, 1), (276, 12.6, 1),
            (262, 11.2, 1), (246, 11.2, 1), (242, 11.2, .86), (240, 11.1, .62)]
    for side in (-1, 1):
        binding(p, side, flat, line, ((251, 11.1, 0), (251, -15.6, 180)))


@draw('parents-bathroom/hamper pull')
def hamper_pull(p: Prop):
    """A turned knob on a foot, painted."""
    head = curve([(14.4, -14.6), (14, -10), (16.4, -6), (22, -3.4), (29.6, -.2), (35.6, 5), (37.9, 11.4), (36.4, 18), (31.6, 23.4), (26, 26.4),
                  (23.2, 27.2)], 2)
    foot = [(0, -30), (25, -30), *arc((25.4, -26.8), 3, -75, 60, 5), (22.6, -21.4), (17.6, -19)]
    p.turn((0, 0, 0), [*foot, *head, (21.6, 26.4), (20, 26.7), (12, 29.2), (0, 30)], 0, n=40, oval=(1, .816))
