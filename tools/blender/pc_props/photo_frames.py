"""Picture frames: the photographs on the mantelpiece, the piano and the hall table, the oval portraits, and the four
pictures that hang in the upstairs hall. The print is always the old one. Everything around it is drawn here.

A frame is drawn straight: the picture looks at -y, x goes to your right, and y = 0 is the back of the frame. A moulding
is a line of (a, b) points: a is how far in from the outside of the frame, b is how far from its back towards you.
"""
from math import atan2, cos, pi, radians, sin

from mathutils import Matrix, Vector

from . import draw
from .kit import Prop, arc, curve, oblong, soft, turned

FRONT = turned(x=90)                       # something drawn flat stands up and looks at -y
GOLD = ('#D9B44A', 'brass')
OAK = ('#995621', 'oak')                   # the colour of the old photo frames, as real wood
BOARD = ('#6E4B2F', 'hardboard')
RIBBON = ('#7E2F3B', 'linen')
STEEL = ('#8F949A', 'steel')


# ---------- mouldings ----------

def eased(line, d):
    """A closed line, moved in by d."""
    n = len(line)
    side = 1 if sum(line[i - 1][0] * line[i][1] - line[i][0] * line[i - 1][1] for i in range(n)) > 0 else -1
    out = []
    for i in range(n):
        a, q, b = (Vector(line[k % n]) for k in (i - 1, i, i + 1))
        u, v = (q - a).normalized(), (b - q).normalized()
        way = Vector((-u.y - v.y, u.x + v.x)) * side
        out.append(q + way * (d / max(way.length_squared / 2, .3)))
    return out


def bow(a, b, ra, rb, start, stop, steps=8):
    """Points on an arc that is stretched to two radii, in degrees."""
    return [(a + ra * cos(radians(t)), b + rb * sin(radians(t))) for t in (start + (stop - start) * i / steps for i in range(steps + 1))]


def section(*points):
    """The closed line of a moulding. A third number is the radius of that corner. A long flat side gets a point near each
    end: then the light lies flat on it, and bends only at the edge."""
    line = soft([q[:2] for q in points], [q[2] if len(q) > 2 else 0 for q in points], 3, closed=True)
    out = []
    for q, next_ in zip(line, line[1:] + line[:1]):
        q, next_ = Vector(q), Vector(next_)
        way = next_ - q
        if way.length < 1e-3:
            continue
        out.append(q)
        if way.length > 4:
            out += [q + way.normalized() * .4, next_ - way.normalized() * .4]
    return out


def lay(p, outer, inner, line, paint, closed=False):
    """A length of moulding. outer and inner are two outlines of (x, z) points: the moulding begins on the first one and
    ends on the other. The ends of an open length are eased, so that a joint shows as a fine line."""
    wide = max(a for a, _ in line)

    def ring(j, line, on=0.0):
        o, i = Vector(outer[j]), Vector(inner[j])
        shift = (Vector(outer[-2 if j else 1]) - o).normalized() * on if on else Vector((0, 0))
        return [(q.x, -b, q.y) for a, b in line for q in [o + (i - o) * (a / wide) + shift]]
    if closed:
        p.loft([ring(j, line) for j in range(len(outer))], paint, closed=True)
    else:
        small = eased(line, .3)
        p.loft([ring(0, small, .03), ring(0, line, .33), *(ring(j, line) for j in range(1, len(outer) - 1)), ring(-1, line, .33), ring(-1, small, .03)], paint)


def corners(w, h):
    return [(x * w / 2, z * h / 2) for x, z in ((1, 1), (-1, 1), (-1, -1), (1, -1))]


def rails(p, outer, inner, line, paint, round_=None):
    """Four lengths of moulding, mitred at the corners, between two sizes of (width, height). round_: the radius of the
    outer and of the inner corners, for a frame that was rounded after it was glued. The eased joint needs an inner radius
    of 1 mm or more, and of 2 mm when the outer one is over 8 mm. No part of the line may be thinner than 0.7 mm."""
    if round_:
        n = 8 if round_[0] > 8 else 4      # steps in a corner
        o, i = (oblong(*size, r, n) for size, r in zip((outer, inner), round_))
        for k in range(4):                 # from the middle of one corner to the middle of the next
            lay(p, *([q[(j + n // 2 + (n + 1) * k) % len(q)] for j in range(n + 2)] for q in (o, i)), line, paint)
    else:
        o, i = corners(*outer), corners(*inner)
        for k in range(4):
            lay(p, (o[k - 1], o[k]), (i[k - 1], i[k]), line, paint)


def slip(deep, wide):
    """The narrow bead right beside the print, which lies `deep` in front of the back."""
    r = wide / 2
    return section((0, deep - 1.5), (0, deep + r), *bow(r, deep + r, r, r, 165, 15), (wide, deep + r), (wide, deep - 1.5))


# ---------- parts ----------

def plate(p, at, outline, thick, r, paint, turn=FRONT):
    """A board cut along an outline, with edges rounded to r: less than the corners of the outline. A ring just inside the
    edge keeps its two faces flat in the light."""
    edge = [(r + .3, 0), *[(r - r * sin(a), r - r * cos(a)) for a in (pi / 8 * k for k in range(5))]]
    edge += [(d, thick - up) for d, up in reversed(edge)]
    p.loft([[turn @ Vector((*q, up - thick / 2)) + Vector(at) for q in eased(outline, d)] for d, up in edge], paint)


def printed(p, w, h, deep, back=0.0):
    """The old print: the faces that lie `deep` in front of the back, within w by h. back: how much deeper it lies now."""
    here = p.placed.inverted()

    def on_it(centre):
        q = here @ centre
        return abs(q.x) < w * .5 and abs(q.z) < h * .5 and abs(q.y + deep) < 1
    for number, bm in p._old((), on_it):   # what p.keep() does, but the print can move
        for v in bm.verts:
            v.co += p.placed.to_3x3() @ Vector((0, back, 0))
        p._back(number, bm)


def turn_button(p, x, z, way):
    """A brass catch on the back of a rail. It turns on its screw and holds the back board. way: where it points, in degrees."""
    out = Vector((cos(radians(way)), 0, sin(radians(way))))
    plate(p, Vector((x, .6, z)) + out * 5, oblong(18, 7, 3.4), 1.2, .5, GOLD, turned(x=90, y=-way))
    p.screw((x, 1.2, z), 2.4, GOLD, turned(x=-90, y=-way))


def leaf(p, x, y, z):
    """One wing of a hinge with its two screws."""
    plate(p, (x, y, z), oblong(24, 12, 2), 1, .4, GOLD)
    for side in (-1, 1):
        p.screw((x + 7 * side, y + .5, z), 1.9, GOLD, turned(x=-90, y=25 * side))


def ribbon(p, start, end, sag, wide=9):
    """A flat ribbon that hangs between two places."""
    path = [Vector(start).lerp(Vector(end), t / 12) - Vector((0, 0, sag * 4 * t / 12 * (1 - t / 12))) for t in range(13)]
    p.sheet([[q + Vector((x * wide / 2, 0, 0)) for x in (-1, -.8, 0, .8, 1)] for q in path], RIBBON, .8)


# ---------- photographs that stand ----------

def feet(top, bottom, arch, r, skew=0.0):
    """The outline of a strut, for its length: narrow at the hinge, wide at the table, with an arch between its two feet.
    top and bottom are half widths. skew: how far it goes to the left on its way down."""
    def outline(long):
        half = [(top, -.6, 4), (top + (bottom - top) * .16, -long * .45, long), (bottom, -long, r), (bottom * .6, -long, arch), (bottom * .3, -long + arch, arch * 2)]
        line = soft([q[:2] for q in half] + [(-x, z) for x, z, _ in reversed(half)], [q[2] for q in half + half[::-1]], 7, closed=True)
        return [(x + skew * z / long, z) for x, z in line]
    return outline


def standing(p, turn, lean, back, hinge, foot, thick, outline, wood, hinges=(0,), stay=0.0, tall=0):
    """Puts the drawing where the frame stands, and draws the strut behind it.
    turn, lean: how the frame is turned, and how far it leans back. back: the middle of its back, seen along the lean.
    hinge: how far above that the strut begins, on a wooden block. foot: how far back on the table it ends.
    stay: how far down a ribbon keeps the strut from sliding away. tall: the height that all these measures are for,
    because the hall shows some frames smaller."""
    ground = turned(z=turn).to_4x4() @ Matrix.Scale(p.size.z / tall if tall else 1, 4)
    face = turned(x=-lean).to_4x4() @ Matrix.Translation(back)
    at = face @ Vector((0, thick, hinge))
    swing = atan2(foot - at.y, at.z)
    s, c, r = sin(swing), cos(swing), thick * .24
    long = (at.z - thick * s + r * (s + c - 1)) / c               # its round end just touches the table
    strut = Matrix.Translation((0, thick, hinge)) @ Matrix.Rotation(radians(lean) + swing, 4, 'X')
    p.placed = ground @ face @ strut
    plate(p, (0, -thick / 2, 0), outline(long), thick, r, wood)
    for x in hinges:
        leaf(p, x, .5, -7.2)
    p.placed = ground @ face
    top = max(x for x, z in outline(long) if z > -5)
    p.box((0, thick / 2 - .8, hinge + 8), (top * 2, thick + 1.6, 15), 1.5, wood)
    for x in hinges:
        leaf(p, x, thick + .5, hinge + 7.8)
        for k in (-1, 0, 1):               # the knuckles
            p.tube([(x + 8 * k - 3.8, thick + .9, hinge), (x + 8 * k + 3.8, thick + .9, hinge)], 1.9, GOLD, 12)
    if stay:
        ribbon(p, (0, -2, hinge - long * stay), strut @ Vector((0, -thick + .5, -long * stay)), 7)


def back_board(p, w, h, front, clips):
    """The board that closes the back, and its catches: (x, z, where it points)."""
    plate(p, (0, -(1.6 + front) / 2, 0), oblong(w, h, 2), front - 1.6, .6, BOARD)
    for x, z, way in clips:
        turn_button(p, x, z, way)


def around_it(x, z, dx=0.0, dz=0.0):
    """Six places for the catches: two on each side, one above, one below."""
    return [(-x, dz, 0), (-x, -dz, 0), (x, dz, 180), (x, -dz, 180), (dx, z, -90), (-dx, -z, 90)]


@draw('living-room/photo marge', 'living-room/photo lisa', 'upstairs-hall/photo marge', 'upstairs-hall/photo lisa')
def deep_frame(p: Prop):
    """A deep frame: rails like a cushion, a bead, and a gilt slip far down beside the print."""
    turn = (62.44 if p.prop['name'].endswith('lisa') else 117.56) + p.prop.get('rot', 0)
    standing(p, turn, 24.56, (0, -38.1, 109.15), -7, 45, 11, feet(20, 37, 8, 6), OAK, stay=.62, tall=240)
    line = section((0, 0, 1.4), *bow(6.6, 17.4, 6.6, 7.6, 180, 90), *bow(6.6, 14.8, 6.7, 10.2, 80, 5, 7), *arc((14.7, 16.2), 1.5, 205, 0, 7), (16.2, 9), (11, 9), (11, 0, .8))
    rails(p, (181.8, 254.3), (149.4, 205.4), line, OAK, (4, 1.5))
    rails(p, (149.8, 205.8), (141.8, 197.8), slip(11.4, 4), GOLD)
    printed(p, 141.8, 197.8, 11.4)
    back_board(p, 159, 224, 10.8, around_it(85, 119, dz=62))


@draw('living-room/photo aunts')
def wide_frame(p: Prop):
    """A wide frame: a round rim, a broad hollow and a bead. Its strut is a flap, nearly as wide as the print."""
    standing(p, 90, 8.27, (0, -24.8, 116.1), 2, 46, 10, feet(112, 121, 17, 9), OAK, hinges=(-72, 72), stay=.6)
    line = section((0, 0, 1.4), *bow(6, 15.8, 6, 7.2, 180, 5, 12), (12.4, 17.4, .5), (13.4, 17.8, .4), *curve([(14.2, 17), (17, 15.2), (21.4, 14.2), (25.8, 14.3), (29.4, 15.4)], 3),
                   *arc((32.1, 16.8), 2.4, 200, 0, 7), (34.5, 10), (28, 10), (28, 0, .8))
    rails(p, (417.8, 239.8), (348.8, 188.4), line, OAK, (6, 1.5))
    rails(p, (349.4, 189), (340.6, 180.2), slip(12.5, 4.4), GOLD)
    printed(p, 340.6, 180.2, 12.5)
    back_board(p, 370, 205, 11.9, [(x, z, -90 if z > 0 else 90) for x in (-120, 120) for z in (107, -107)] + [(-194, 0, 0), (194, 0, 180)])


@draw('living-room/photo piano south', 'upstairs-hall/photo piano')
def soft_frame(p: Prop):
    """A flat frame, soft as a pebble, with round corners, one hollow cut around the print and a black slip."""
    wood = '#994F00'
    standing(p, 122 + p.prop.get('rot', 0), 9.02, (0, -32.3, 125.7), 28, 44.5, 5, feet(34, 99.5, 24, 5), wood, stay=.55, tall=262)
    line = section((0, 0, 1), *bow(15, 4.6, 15, 9.8, 180, 84, 10), (28.6, 13.1, .8), *bow(31.4, 13, 2.2, 1.9, 200, 340, 6), (34.4, 13.3, .6), (36.8, 13.2), *bow(36.8, 11.2, 2, 2, 90, 0, 4), (38.8, 7), (30, 7), (30, 0, .8))
    rails(p, (199.6, 261.6), (122.4, 190.7), line, wood, (14, 2.5))
    rails(p, (122.8, 191.1), (117.6, 186.1), slip(10.5, 2.5), '#000000')
    printed(p, 117.8, 186.3, 10.5)
    back_board(p, 158, 216, 7, around_it(84, 113, dz=70))


@draw('living-room/photo piano north')
def rosette_frame(p: Prop):
    """An old-fashioned frame: reeded rails between corner blocks with a turned rosette."""
    wood = '#7F3D00'
    standing(p, 54.79, 9.23, (6.85, -23.4, 126.75), 28, 31, 6, feet(38, 86, 22, 7, 42), '#A36C28', stay=.55)
    x, z = 105.45, 130.55                  # half the frame; a corner block is 44 by 42
    reeds = [q for k in range(3) for q in bow(9.3 + 10.4 * k, 13.2, 5, 3.4, 168, 12, 6)]
    line = section((0, 0, 1), (0, 14.6, 1.2), (4, 14.6, .4), *reeds, (35.4, 14.6, .4), (41.2, 15.6, 1), (41.2, 9), (32, 9), (32, 0, .8))
    for s in (-1, 1):
        lay(p, ((s * x, z - 42), (s * x, 42 - z)), ((s * (x - 41.5), z - 42), (s * (x - 41.5), 42 - z)), line, wood)
        lay(p, ((x - 44, s * z), (44 - x, s * z)), ((x - 44, s * (z - 39.6)), (44 - x, s * (z - 39.6))), line, wood)
        for t in (-1, 1):
            at = (s * (x - 22), -8, t * (z - 21))
            p.box(at, (44, 16, 42), 2.2, wood)
            p.turn((at[0], -15.8, at[2]), [(16.5, -.5), (16.5, .6), *arc((14.6, .6), 1.9, 0, 180, 6), (12.4, .2), (9.6, -.1), (7.4, .5), *bow(0, .6, 6.8, 2.2, 20, 90, 6)], wood, FRONT)
    rails(p, (128, 182), (122.8, 176.9), slip(14.2, 2.4), '#000000')
    printed(p, 123, 177.1, 14.2)
    back_board(p, 150, 200, 9, around_it(88, 109, dz=60))


# ---------- oval portraits ----------

def hung(p, turn):
    """Something on a wall, seen straight: its middle is x = 0 and z = 0, and its back is y = 0."""
    lo, hi = p.stand(turn=turned(z=turn))
    p.placed = p.placed @ Matrix.Translation(((lo.x + hi.x) / 2, hi.y, (lo.z + hi.z) / 2))


@draw('tv-room/portrait homer', 'tv-room/portrait marge', 'rumpus-room/portrait')
def oval_frame(p: Prop):
    """A heavy oval frame, glued from four bent lengths: a round rim, a hollow, a high cushion, and a gilt slope down to the print."""
    wood = '#994F00'
    hung(p, 180 if p.prop['name'] == 'portrait' else 90)
    line = section((0, 0, 1), *bow(4.4, 8.4, 4.4, 5, 180, 20, 7), (9.6, 9.6, .6), *bow(22, 9.6, 11.6, 10.6, 170, 12, 11), (35, 10.4, .5), (36.6, 10.2, .6), (36.6, 3), (30, 3), (30, 0, .6))

    def ring(a, b, k, steps):
        return [(a * cos(t), b * sin(t)) for t in (pi / 2 * (k + .5 + i / steps) for i in range(steps + 1))]
    for k in range(4):
        lay(p, ring(159.3, 200, k, 18), ring(121.7, 166.2, k, 18), line, wood)
    gilt = section((0, 3), (0, 9.4, .5), (1.6, 10.8, .8), (7.4, 8.2, .5), (9, 8, .7), (9.4, 5), (9.4, 3))
    n = 80
    outer, inner = ([(a * cos(2 * pi * i / n), b * sin(2 * pi * i / n)) for i in range(n)] for a, b in ((121.1, 166.2), (111.7, 156.8)))
    lay(p, outer, inner, gilt, GOLD, closed=True)
    p.keep('')                             # the print: the one paint without a colour in its name
    plate(p, (0, -3.2, 0), [(125 * cos(2 * pi * i / 48), 170 * sin(2 * pi * i / 48)) for i in range(48)], 3, .5, BOARD)


# ---------- the four pictures in the hall ----------

# Which way each one looks, the size of its frame, how thick its mat is, how far back its print lies now, and how high
# above its middle the nail is. The room glued the print on the mat and the mat on the frame. Here the frame is in front,
# the mat lies behind it, and the print last.
HALL = {'family': (-90, 520, 350, 4.9, 5.5, 95), 'landscape': (180, 340, 440, 5.5, 4.8, 150),
        'sailboat': (0, 430, 320, 5.4, 4.6, 90), 'maggie': (0, 270, 377, 6.3, 3.8, 118)}


def on_its_nail(p):
    """A hall frame, seen straight, with its back board and the wire that it hangs on. Answers its width and height."""
    turn, w, h, _, _, nail = HALL[p.pieces[0].ob.name.split()[-1]]
    hung(p, turn)
    plate(p, (0, -10, 0), oblong(w - 50, h - 50, 1), 3, .4, BOARD)
    x, z = w / 2 - 32, nail - w * .12
    p.tube([(-x, -4, z), (-3, -3.4, nail), (3, -3.4, nail), (x, -4, z)], .7, STEEL, 6)
    for side in (-1, 1):
        p.tube([(side * x + 4 * cos(t), -4.2, z + 4 * sin(t)) for t in (pi / 6 * i for i in range(12))], .9, STEEL, 6, closed=True)
        p.box((side * (x + 9), -6, z), (13, 5, 7), 1, STEEL)
    return w, h


def evenly(w, h, r, n):
    """n places at equal distances around an oblong, the same on all four sides."""
    line = [Vector(q) for q in ((w / 2, 0), *oblong(w, h, r, 8), (w / 2, 0))]
    walked = [0]
    for a, b in zip(line, line[1:]):
        walked.append(walked[-1] + (b - a).length)
    out, i = [], 0
    for k in range(n):
        far = walked[-1] * k / n
        while walked[i + 1] < far:
            i += 1
        out.append(line[i].lerp(line[i + 1], (far - walked[i]) / (walked[i + 1] - walked[i])))
    return out


def rope(p, w, h, r, b, thick, n, paint):
    """A carved rope of three strands around an oblong, b in front of the back. n: how many strands cross it, a multiple of three."""
    path, d, s = evenly(w, h, r, n * 4), thick * .45, thick * .55
    strand = [d * cos(radians(t)) + (s * s - (d * sin(radians(t))) ** 2) ** .5 for t in (-60, -30, 0, 30)]
    rings = []
    for k, q in enumerate(path):
        way = (path[(k + 1) % len(path)] - path[k - 1]).normalized()
        out = Vector((way.y, -way.x))
        turns = [(strand[j % 4], radians(30 * (j + k))) for j in range(12)]
        rings.append([(q.x + out.x * f * cos(t), -b - f * sin(t), q.y + out.y * f * cos(t)) for f, t in turns])
    p.loft(rings, paint, closed=True)


@draw('upstairs-hall/moving picture family')
def gilt_frame(p: Prop):
    """The largest one: gilt, with a round rim, a hollow and a row of pearls."""
    size = on_its_nail(p)
    line = section((0, 0, 1), (0, 8, 1), (1.8, 10.4), *bow(6.6, 20.4, 5.8, 6.6, 212, 0, 12), (13, 19.4, .4), *curve([(13.8, 19.4), (15, 20.8), (17, 22)], 3), (18.2, 23.4, .4), (27.4, 23.9, .5), (27.4, 23), (24.6, 23), (24.6, 0))
    rails(p, size, (464.8, 294.8), line, 0, (5, 1.5))
    pearl = [(3.9, -1), *bow(0, 0, 3.9, 3.3, 5, 90, 4)]
    for x, z in evenly(474.4, 304.4, .5, 156):
        p.turn((x, -23.6, z), pearl, 0, FRONT, 12)


@draw('upstairs-hall/moving picture maggie')
def smooth_frame(p: Prop):
    """A small gilt frame cast in one piece, round at its corners: a thick ring and a thin one."""
    size = on_its_nail(p)
    line = section((0, 0, 1), *bow(10.5, 13, 10.5, 12.5, 180, 90, 9), *bow(10.5, 19.5, 7.2, 6, 80, 0, 7), *bow(22.4, 21.6, 4.2, 3.9, 185, 60, 8), (27.4, 25, .4), (27.4, 24.45, .2), (24.6, 24.45), (24.6, 0))
    lay(p, oblong(*size, 22, 10), oblong(215.2, 322.2, 5, 10), line, 0, closed=True)


@draw('upstairs-hall/moving picture landscape')
def sloped_frame(p: Prop):
    """A wooden frame that slopes calmly to a gilt slip, with a small brass plate for the name of the picture."""
    size = on_its_nail(p)
    rails(p, size, (296, 396), section((0, 0, 1), (0, 15, .5), *bow(5, 20.4, 5, 6, 180, 62, 8), (21.6, 22.8, .4), (22, 21), (22, 0)), 0, (5, 1.5))
    rails(p, (297, 397), (285.2, 385.2), section((0, 19), (0, 22.6), *bow(2.9, 23.4, 2.9, 2.8, 185, 15, 8), (5.9, 23.6), (3.1, 23.6), (3.1, 19)), GOLD)
    plate(p, (0, -24.8, -206), oblong(58, 10, 2.4), 1.8, .5, GOLD, turned(x=80))
    for x in (-24.5, 24.5):
        p.ball((x, -25.5, -205.8), (1.4, .9, 1.4), GOLD, 10)


@draw('upstairs-hall/moving picture sailboat')
def rope_frame(p: Prop):
    """A wooden frame that rises to a carved rope, for the boat."""
    size = on_its_nail(p)
    line = section((0, 0, 1), (0, 9, 1), (1.6, 10), *bow(18, 10.4, 15.6, 11.6, 180, 90, 9), (24, 24.2, .5), (27.4, 24.6, .5), (27.4, 23.5), (24.6, 23.5), (24.6, 0))
    rails(p, size, (375.2, 265.2), line, 0, (9, 2.5))
    rope(p, 390.6, 280.6, 6, 21.4, 4.8, 96, 0)


@draw('upstairs-hall/moving picture family mat', 'upstairs-hall/moving picture maggie mat',
      'upstairs-hall/moving picture landscape mat', 'upstairs-hall/moving picture sailboat mat')
def mat(p: Prop):
    """Thick card with a window that is cut at a slant. The card of the print fits under its inner edge."""
    turn, w, h, thick, back, _ = HALL[p.pieces[0].ob.name.split()[-2]]
    hung(p, turn)
    low = 9 - back                         # where the print lies
    lay(p, corners(w - 50, h - 50), corners(w - 100, h - 100), section((0, 0), (0, thick, .4), (22.6, thick, .3), (25, low + .05), (17, low), (17, 0)), 0, closed=True)


@draw('upstairs-hall/moving picture family picture', 'upstairs-hall/moving picture maggie picture',
      'upstairs-hall/moving picture landscape picture', 'upstairs-hall/moving picture sailboat picture')
def print_(p: Prop):
    """The old print on its card, now behind the mat."""
    turn, w, h, _, back, _ = HALL[p.pieces[0].ob.name.split()[-2]]
    hung(p, turn)
    printed(p, w - 100, h - 100, 5, back)
    plate(p, (0, back - 4.3, 0), oblong(w - 93, h - 93, 1), 1.2, .3, 0)


@draw('upstairs-hall/wall pictures')
def nail(p: Prop):
    """The nail that the family hangs on, in its small plate."""
    hung(p, -90)
    plate(p, (0, -.4, 0), oblong(6.6, 9.8, 2.6, 6), .8, .25, 0)
    p.turn((0, -.7, 1), [(1, -.2), (1, 3.2), (2.7, 3.5), (2.7, 4.1), *bow(0, 4.1, 2.7, 1.2, 20, 90, 4)], 0, FRONT, 20)
