"""The furniture of the boy's room: a desk chair, a toy chest, a bedside table with a clown clock, a shelf of toys."""
from math import cos, exp, pi, sin, tau

import bmesh
from mathutils import Matrix, Vector

from . import draw
from .kit import X, Y, Prop, curve, oblong, soft, turned

FRONT = turned(x=90)                       # a plate drawn flat stands up and looks at -y
RUBBER = ('#2F333B', 'rubber')
STEEL = ('#C3CAD1', 'chrome')
SIDES = {'right': (1, 0, 0), 'left': (-1, 0, 0), 'back': (0, 1, 0), 'front': (0, -1, 0), 'top': (0, 0, 1), 'under': (0, 0, -1)}


# ---------- lines and simple shapes ----------

def even(line, n):
    """The same closed line with n points, all the same way apart."""
    line = [Vector(q) for q in line]
    line.append(line[0])
    far = [0]
    for a, b in zip(line, line[1:]):
        far.append(far[-1] + (b - a).length)
    out, i = [], 0
    for k in range(n):
        at = far[-1] * k / n
        while far[i + 1] < at:
            i += 1
        out.append(line[i].lerp(line[i + 1], (at - far[i]) / max(far[i + 1] - far[i], 1e-9)))
    return out


def inside(line, d):
    """A closed line, anticlockwise, moved d inwards."""
    out = []
    for i, q in enumerate(line):
        a, b = (q - line[i - 1]).normalized(), (line[(i + 1) % len(line)] - q).normalized()
        out.append(q + Vector((-a.y - b.y, a.x + b.x)) / max(.6, 1 + a.dot(b)) * d)
    return out


def board(p, lo, hi, r, paint, **sides):
    """A board between two corners, with soft edges. sides: the paint of its left, right, front, back, top or under."""
    lo, hi = Vector(lo), Vector(hi)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts:
        v.co *= hi - lo
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(r, min(hi - lo) * .49), segments=1 if r < 1.5 else 2 if r < 8 else 3, profile=.5, affect='EDGES')
    p.add(bm, (lo + hi) / 2, faces=lambda f: next((c for side, c in sides.items() if f.normal.dot(Vector(SIDES[side])) > .95), paint))


def plate(p, at, line, thick, r, paint, turn=None, hole=None, back=True):
    """A board cut along a closed line of (x, y) points, with edges rounded to r. A narrow strip along each edge takes the
    whole bend of the light, so a big face stays flat to the eye: that is the difference to slab().
    hole: a second line, in a board that is an upright rectangle around the origin. back: False if it lies on something."""
    turn, at, h = turn or Matrix.Identity(3), Vector(at), thick / 2

    def rows(line):
        line = [Vector(q) for q in line]
        half = [(r + 1.5, h)] + [(r - r * sin(a), h - r + r * cos(a)) for a in (0, pi / 6, pi / 3, pi / 2)]
        return [[turn @ Vector((q.x, q.y, z)) + at for q in inside(line, d)] for d, z in ([(d, -z) for d, z in half] if back else [(0, -h)]) + half[::-1]]
    if hole:
        # Each point of the hole has its partner on the outside, and the nearest ones are the corners. The skin goes on
        # through the hole, where the line runs the other way round.
        wide, high = (max(q[i] for q in line) for i in (0, 1))
        a, b = (max(q[i] for q in hole) for i in (0, 1))
        line = [Vector((x * wide / a, y * high / b)) / max(abs(x / a), abs(y / b)) for x, y in hole]
        for corner in ((wide, high), (-wide, high), (-wide, -high), (wide, -high)):
            line[min(range(len(line)), key=lambda i: (line[i] - Vector(corner)).length)] = Vector(corner)
        p.loft(rows(line) + [ring[::-1][-1:] + ring[::-1][:-1] for ring in rows([hole[0]] + hole[:0:-1])[::-1]], paint, closed=True)
    else:
        p.loft(rows(line), paint)


def spot(at=(0, 0, 0), turn=None, k=1):
    """A place as a matrix, k times as big. Places can be multiplied: a hat on a head on a clock on a table."""
    return Matrix.Translation(Vector(at)) @ ((turn or Matrix.Identity(3)) * k).to_4x4()


def stand(p, place):
    """What is drawn next stands there."""
    p.stand(place.translation, place.to_3x3())


def aim(front, up=(0, 0, 1)):
    """The turn that makes a thing look along `front`, if it was drawn looking at -y."""
    y = -Vector(front).normalized()
    z = (Vector(up) - y * y.dot(Vector(up))).normalized()
    return Matrix((y.cross(z), y, z)).transposed()


def dome(p, at, wide, tall, high, paint, out=(0, -1, 0), n=12, rows=3, back=0, closed=False):
    """Half a ball that lies on something: an eye, a cheek, a button. wide and tall: from its middle to its rim. back: how
    many degrees it goes on behind that rim, and closed: whether a flat end is there. A ball that stands with its back to
    the wall needs no more."""
    ways = [(-back + (90 + back) * (1 - (1 - k / rows) ** (1 if back else 1.6))) * pi / 180 for k in range(rows)]
    line = [(wide * cos(a), high * sin(a)) for a in ways] + [(0, high)]
    p.turn(at, [(0, line[0][1])] * closed + line, paint, aim(out) @ FRONT, n, (1, tall / wide))


def patch(p, skin, paint, n=18, rows=3, thick=1.4):
    """A piece of cloth sewn on something round. skin(u, v, up) answers the point of the surface for a place in a circle of
    radius 1, `up` above it. So its rim is a clean line, however the shape below is cut into faces."""
    rings = [[skin(k / rows * cos(tau * i / n), k / rows * sin(tau * i / n), thick) for i in range(n)] for k in range(rows, 0, -1)]
    p.loft([[skin(1.03 * cos(tau * i / n), 1.03 * sin(tau * i / n), -thick) for i in range(n)]] + rings, paint)


def on_ball(at, radii, way, wide, tall):
    """The skin of a ball for patch(): around the direction `way`, `wide` and `tall` in degrees."""
    look, at, radii = aim(way), Vector(at), Vector(radii)

    def skin(u, v, up):
        x, z = wide * pi / 180 * u, tall * pi / 180 * v
        q = look @ Vector((sin(x) * cos(z), -cos(x) * cos(z), sin(z)))
        return at + Vector([a * (b + up) for a, b in zip(q, radii)])
    return skin


def old_print(p, place, seen):
    """The printed faces of the old shape stay as they are. seen: a function of a face's middle, as the place sees it."""
    back = place.inverted()
    p.keep(where=lambda c: seen(back @ c))


def pad(p, at, line, low, high, roll, paint, turn=None, swell=0, wells=()):
    """A stuffed pad along a line of (x, y) points, from height low to high. roll: how round its edge is. swell: how far the
    middle rises. wells: (x, y, how wide, how deep), where a button pulls it in."""
    turn, at = turn or Matrix.Identity(3), Vector(at)
    middle = sum(line, Vector((0, 0))) / len(line)
    rows = [(inside(line, roll * (1 - sin(a))), low + roll * (1 - cos(a))) for a in (0, .5, 1, pi / 2)]
    rows += [(inside(line, roll * (1 - cos(a))), high - roll * (1 - sin(a))) for a in (0, .4, .8, 1.2, pi / 2)]
    edge = rows[-1][0]
    rows += [([q.lerp(middle, t) for q in edge], high + swell * (1 - (1 - t) ** 2)) for t in (.1, .22, .36, .5, .64, .78, .9, .97)]

    def sunk(q, z):
        return z - sum(deep * exp(-((q.x - x) ** 2 + (q.y - y) ** 2) / wide ** 2) for x, y, wide, deep in wells) if z > high - 1 else z
    p.loft([[turn @ Vector((q.x, q.y, sunk(q, z))) + at for q in ring] for ring, z in rows], paint)


# ---------- the desk chair ----------

@draw('barts-room/chair')
def chair(p: Prop):
    """A desk chair: a heart for its back and a stuffed seat, both in piped vinyl, on a frame of bent tube with rubber feet."""
    vinyl, tube, piping = '#4FAA7A', '#6E5C20', ('#3A8A60', 'vinyl')
    way = turned(z=59)                                          # it stands at an angle to the room
    p.stand(way @ Vector((-14, 0, 0)), way)

    for x in (-122, 122):
        # One tube makes the front leg and the rail under the seat. Another is the back leg and holds the back.
        p.tube(soft([(x, -164, 24), (x, -164, 291), (x, 158, 291)], (0, 46, 0), 7), 13, tube, 18, caps=False)
        p.tube([(x, 158, 24), (x, 158, 300), (x, 158, 660)], 14, tube, 18, caps=False)
        p.turn((x, 158, 291), [(14, -13), (15.6, -9), (15.6, 9), (14, 13)], tube, n=18)
        p.turn((x, 158, 650), [(14.6, 0), (15.4, 1.5), (15.4, 12), (12.6, 17.5), (6, 20), (0, 20)], RUBBER, n=18)
        for y in (-164, 158):
            p.turn((x, y, 0), [(0, 0), (15.5, 0), (18.5, 2.5), (18.8, 8), (16.5, 14), (16, 30), (14, 32), (12, 32.4)], RUBBER, n=20)
        for z in (577, 636):
            p.screw((x, 172, z), 6.5, STEEL, turned(x=-90))
    for y in (-96, 92):
        p.tube([(-116, y, 291), (116, y, 291)], 10, tube, 12, caps=False)

    seat = even(oblong(394, 356, 84, 8), 72)
    p.slab((6, -25, 306), [tuple(q) for q in inside(seat, 16)], 9, 2, tube)
    pad(p, (6, -25, 0), seat, 307, 372, 24, vinyl, swell=12)
    for z in (329, 351):
        p.tube([(q.x + 6, q.y - 25, z) for q in inside(seat, -.6)], 3.6, piping, 6, closed=True)

    half = [(0, 0), (58, 17), (118, 66), (172, 136), (207, 208), (208, 264), (172, 314), (116, 331), (62, 320), (20, 294)]
    heart = even(curve(half + [(0, 279)] + [(-x, y) for x, y in half[:0:-1]], 8, closed=True), 88)
    pad(p, (0, 152, 529), heart, 0, 46, 22, vinyl, FRONT, 14, [(0, 158, 34, 17)])
    p.tube([(q.x, 131, 529 + q.y) for q in inside(heart, -.6)], 3.8, piping, 6, closed=True)
    p.ball((0, 107, 687), (13, 5.5, 13), piping, 20)


# ---------- the toy chest ----------

def star(p, r, paint, axis):
    """A chunky star with round points, cut from thin wood and domed by the sandpaper. axis: which way it looks."""
    line = even(soft([(r * (1 if k % 2 == 0 else .5) * cos(pi / 2 + k * pi / 5), r * (1 if k % 2 == 0 else .5) * sin(pi / 2 + k * pi / 5)) for k in range(10)],
                     [r * .2, r * .1] * 5, 6, closed=True), 130)
    turn = turned(x=90, z=90) if axis == 'x' else turned()
    wide, tall = (p.size.y, p.size.z) if axis == 'x' else (p.size.x, p.size.y)
    lo, hi = (Vector([f(q[i] for q in line) for i in range(2)]) for f in (min, max))
    line = [Vector(((q.x - (lo.x + hi.x) / 2) * wide / (hi.x - lo.x), (q.y - (lo.y + hi.y) / 2) * tall / (hi.y - lo.y))) for q in line]
    middle = Vector((0, (lo.y + hi.y) * -.25))
    rows = [(inside(line, d), z) for d, z in ((1, -2), (0, -1.2), (0, .6), (.5, 1.9), (1.7, 2.7))]
    edge = rows[-1][0]
    rows += [([q.lerp(middle, t) for q in edge], 2.7 + 1.5 * t ** .7) for t in (.3, .62, .94)]
    p.loft([[turn @ Vector((q.x, q.y, z)) + p.mid for q in ring] for ring, z in rows], paint)


@draw('barts-room/moving toy box lid star 1', 'barts-room/moving toy box lid star 2')
def lid_star(p: Prop):
    """A wooden star on the lid."""
    star(p, 60, 0, 'z')


@draw('barts-room/toy box star 1', 'barts-room/toy box star 2')
def front_star(p: Prop):
    """A wooden star on the front."""
    star(p, 60, 0, 'x')


@draw('barts-room/toy box')
def toy_box_key(p: Prop):
    """The part that the script holds the chest by. It is a small block inside the bottom, and nobody sees it."""
    p.box(p.mid, p.size, 1.5, 0)


@draw('barts-room/toy box bottom')
def toy_box_bottom(p: Prop):
    """A thick floor on four feet: the sawn-out arches between them let the chest stand on a carpet."""
    def arches(q: Prop):
        q.box((0, 0, 0), (700, 610, 48), 23, 0, steps=5)
        q.box((0, 0, 0), (250, 1000, 48), 23, 0, steps=5)
    p.cut(lambda q: q.stack((0, 0, 0), [(0, 468, 828, 6), (50, 468, 828, 6)], 0, 4), arches, 1.5)
    p.box((0, 0, 15), (44, 600, 30), 3, 0)                      # a runner under the middle


PLANK = 410 / 3                                                 # each side of the chest is three planks high


def rim(width, middle=0):
    """The line of a plank that lies along x, from its lower left corner. middle: how deep a hollow in its upper edge is."""
    line = [(-width, 0), (width, 0), (width, PLANK)]
    if middle:
        dip = [min(1, 1.7 * (1 - abs(k / 10 - 1))) for k in range(21)]
        line += [(130 - 13 * k, PLANK - middle * s * s * (3 - 2 * s)) for k, s in enumerate(dip)]
    return line + [(-width, PLANK)]


def long_side(p, scoop=0):
    """A side of the chest. Each plank ends in a finger, and above that a finger of the short side comes through."""
    upright = turned(x=90, z=90)
    for k in range(3):
        z, half = k * PLANK, PLANK / 2
        line = rim(390, scoop if k == 2 else 0)
        line = [(-410, 0), (410, 0), (410, half), (390, half)] + line[2:] + [(-390, half), (-410, half)]
        plate(p, (0, 0, z), line, 20, 2.4, 0, upright)
        for y in (-400, 400):
            board(p, (-10, y - 10, z + half), (10, y + 10, z + PLANK), 2.4, 0)


@draw('barts-room/toy box east')
def toy_box_front(p: Prop):
    """The front of the chest. A hollow in its rim lets a hand get under the lid."""
    long_side(p, 27)


@draw('barts-room/toy box west')
def toy_box_back(p: Prop):
    """The side that carries the hinges."""
    long_side(p)


@draw('barts-room/toy box south', 'barts-room/toy box north')
def toy_box_end(p: Prop):
    """A short side: three planks, and a hole for a hand in the upper one."""
    for k in range(2):
        plate(p, (0, 0, k * PLANK), rim(210), 20, 2.4, 0, FRONT)
    plate(p, (0, 0, 2.5 * PLANK), [(210, PLANK / 2)], 20, 2.4, 0, FRONT, oblong(122, 38, 19, 6))


@draw('barts-room/moving toy box lid')
def toy_box_lid(p: Prop):
    """Three planks on two battens. Strap hinges hold them along the side by the bed."""
    brass = ('#D9A73A', 'brass')
    for k in (-1, 0, 1):
        round_ = [20 if x * k > 0 else 0 for x in (-1, 1, 1, -1)]
        plate(p, (k * 160, 0, 0), soft([(-80, -420), (80, -420), (80, 420), (-80, 420)], round_, 6, closed=True), 30, 4.5, 0)
    for y in (-342, 342):
        plate(p, (6, y, -18.5), oblong(350, 58, 12, 5), 9, 3, 0)
        for x in (-116, 0, 116):
            p.screw((x + 6, y, -22.6), 6, brass, turned(x=180))
        # The strap: a tongue that gets narrower, and a barrel around the pin.
        tongue = soft([(-52, -21), (34, -14), (58, -14), (58, 14), (34, 14), (-52, 21)], [3, 40, 13, 13, 40, 3], 5, closed=True)
        plate(p, (-186, y, 16.4), tongue, 3.6, 1.2, brass)
        for x in (-216, -182, -148):
            p.screw((x, y, 18.1), 5, brass)
        for k in (-1, 0, 1):
            p.tube([(-239, y + k * 14 - 6.7, 15), (-239, y + k * 14 + 6.7, 15)], 5.6, brass, 14)


@draw('barts-room/toy ball')
def toy_ball(p: Prop):
    """A child's rubber ball: two moulded rings around a wide band, and the valve."""
    r, white = p.size.x / 2, ('#F4F1E6', 'rubber')

    def out(a):                                                 # how far the skin is from the middle, at a height in degrees
        a = abs(a)
        ridge = exp(-((a - 25) / 2.4) ** 2)
        return r - 1.4 + 1.4 * ridge - (.9 if a < 24 else 0)
    steps = [-90, -78, -66, -54, -43, -34, -30, -27.5, -25, -23.5, -21, -11, 0, 11, 21, 23.5, 25, 27.5, 30, 34, 43, 54, 66, 78, 90]
    line = [(max(0, cos(a * pi / 180)) * out(a), sin(a * pi / 180) * out(a)) for a in steps]
    line[0], line[-1] = (0, line[0][1]), (0, line[-1][1])
    tilt = turned(x=24, y=14)
    p.turn(p.mid, line, [white if 9 <= k < 14 else 0 for k in range(len(line))], tilt, 64)
    p.turn(p.mid + tilt @ Vector((0, 0, r - 1.6)), [(6, -1), (6, .8), (5, 1.5), (2.4, 1.4), (1.6, 0), (0, 0)], 0, tilt, 20)


# ---------- Pom, the clown of the toys ----------

def pom(stuff='plastic', hair='plastic'):
    """The colours of Pom, our own clown, on the stuff that a toy is made of."""
    return {'skin': ('#FFDDB8', stuff), 'white': ('#FBF7EE', stuff), 'curls': ('#7A4FC0', hair), 'hat': ('#FFC42E', stuff), 'red': ('#E9472F', stuff),
            'suit': ('#2E9FE0', stuff), 'cheek': ('#FF9B82', stuff), 'black': ('#26242C', 'plastic')}


def ruff(p, at, r, paint, waves=9, fine=8):
    """A pleated collar. fine: how many points each pleat has."""
    rows = []
    for out, z in ((-10, 2), (-2, 3.4), (3, 0), (-2, -3.4), (-10, -2)):
        ring = []
        for k in range(waves * fine):
            a = tau * k / (waves * fine)
            far = r + out + 1.6 * cos(2 * waves * a)
            ring.append(Vector((far * cos(a), far * sin(a), z + (4.2 * sin(waves * a) if out > -9 else 0))) + Vector(at))
        rows.append(ring)
    p.loft(rows, paint, closed=True)


def clown_head(p, place, c, n=28, back=True):
    """Pom's head around the middle of it, 86 mm wide: a ball with pompoms for curls, a painted mouth, a paper cone for a
    hat, and a ruff. It looks at -y. back: whether somebody can see it from behind."""
    stand(p, place)
    fine = n > 20
    p.ball((0, 0, 0), (43, 41, 42), c['skin'], n)
    dome(p, (0, -22, -14), 30, 19, 23, c['white'], n=n * 5 // 7, rows=5 if fine else 3)
    steps = 4 if fine else 2
    smile = curve([(-24, -34.5, -4), (-15, -42, -14), (0, -46.4, -18.5), (15, -42, -14), (24, -34.5, -4)], steps)
    end = 1.6 if fine else .3                                   # the corner of the mouth: a small head has a pointed one
    p.tube(smile, [end + (3.2 - end) * sin(pi * k / (4 * steps)) for k in range(4 * steps + 1)], c['red'], 6 if fine else 5, caps=fine)
    dome(p, (0, -43.4, 2), 9, 9, 10.5, c['red'], n=14 if fine else 11, rows=4 if fine else 3, back=24)
    for s in (-1, 1):
        dome(p, (s * 29.8, -25.4, -6.8), 8.4, 8.4, 4.8, c['cheek'], (s * 31, -30, -7), 14 if fine else 9, 2)
        dome(p, (s * 14, -33, 16), 10, 13, 8.4, c['white'], (s * 4, -34, 6), 16 if fine else 12, 4, 30)
        dome(p, (s * 13, -39.6, 14.5), 4.2, 6, 2.9, c['black'], n=12 if fine else 11, rows=2)
        for x, y, z, r in ((46, 7, 3, 20), (42, 5, 26, 14.5), (41, 9, -18, 15), (61, 9, 13, 14), (24, 31, 4, 20), (60, 9, -8, 13))[:6 if back else 4]:
            if back:
                p.ball((s * x, y, z), r, c['curls'], 16)
            else:
                dome(p, (s * x, y, z), r, r, r, c['curls'], n=11, rows=4, back=45)
    lean, foot = turned(y=13), Vector((9, -2, 35))
    p.turn(foot, [(0, 0), (24, 0), (25, 1.5), (24, 3), (3, 46), (0, 47)], c['hat'], lean, n * 5 // 7)
    p.ball(foot + lean @ Vector((0, 0, 48)), 8, c['red'], 14 if fine else 9)
    if fine:
        for a, z in ((-62, 13), (-100, 26), (-138, 12), (-20, 25), (60, 16), (120, 22)):
            r = 24 - (z - 3) * .49
            out = (cos(a * pi / 180), sin(a * pi / 180))
            dome(p, foot + lean @ Vector((r * out[0], r * out[1], z)), 4, 4, 1.8, c['red'], lean @ Vector((*out, .46)), 10, 2)
    ruff(p, (0, 2, -44), 38, c['white'], *((9, 8) if fine else (7, 5)))


def cuff(p, at, r, paint, turn=None, n=20):
    """A stuffed roll around a wrist or an ankle."""
    p.turn(at, [(r - 6, -r * .22), (r - 1.6, -r * .22), (r, 0), (r - 1.6, r * .22), (r - 6, r * .22), (r - 6, -r * .22)], paint, turn, n)


def glove(p, place, paint, s, n=10):
    """A stuffed glove. The wrist is at the origin, three fingers go up, and the thumb is on the side s."""
    stand(p, place)
    cuff(p, (0, 0, 0), 13, paint, n=16 if n > 8 else 10)
    p.ball((0, 0, 15), (14, 9, 15), paint, n + 4 if n > 8 else 10)
    for x, z, lean in ((-10, 29, -18), (0, 32, 0), (10, 29, 18)):
        p.ball((x, 0, z), (5.8, 5.8, 12), paint, n, turned(y=lean))
    p.ball((s * 14, 0, 17), (5.6, 5.6, 11), paint, n, turned(y=s * 58))


ANKLE = Vector((0, -22, 20))                                    # where the leg goes into a shoe


def shoe(p, place, c, fine=3):
    """A clown's shoe from its heel at the origin, 137 mm along -y: a sole, a fat toe, and a pompom."""
    stand(p, place)
    half = [(0, 0), (17, -4), (22, -22), (20, -52), (31, -86), (33, -110), (21, -132)]
    line = even(curve(half + [(0, -137)] + [(-x, y) for x, y in half[:0:-1]], 5, closed=True)[::-1], 12 * fine)
    p.slab((0, 0, 3), [tuple(q) for q in line], 6, 2, c['white'])
    body = curve([(-2, 10, 14), (-9, 18, 23), (-28, 21, 25), (-54, 20, 20), (-84, 28, 20),
                  (-106, 31, 23), (-122, 26, 20), (-131, 14, 12), (-133.8, .5, .6)], 3 if fine > 2 else 1)
    p.tube([(0, y, 4 + h / 2) for y, w, h in body], [w for _, w, _ in body], c['red'], (8, 12, 16)[fine - 1], [h / w / 2 for _, w, h in body], caps=fine > 2)
    dome(p, (0, -70, 22), 7.5, 7.5, 9, c['hat'], (0, -.2, 1), 6 + 2 * fine)


# ---------- the bedside table ----------

@draw('barts-room/clock body')
def small_clock(p: Prop):
    """The small clock that shows the time: a round can."""
    p.turn(p.mid, [(0, -8), (24, -8), (28.6, -6.6), (30, -3), (30, 8), (0, 8)], 0, X, 40)


@draw('barts-room/clock face')
def small_clock_face(p: Prop):
    """Its dial, sunk into a round rim, with a mark for each hour."""
    rim_, ink = ('#8E63B8', 'plastic'), ('#2B2A33', 'plastic')
    line = [(0, -2), (43, -2), (45, -.6), (45.4, 2), (44.2, 3.9), (42.6, 4.2), (41, 3.4), (40.2, .9), (6.5, .9), (6.2, 2.2), (5, 2.8), (0, 2.8)]
    p.turn(p.mid, line, [rim_] * 7 + [0] + [rim_] * 4, X, 48)
    for k in range(12):
        way = turned(x=-30 * k)
        big = k % 3 == 0
        p.box(p.mid + way @ Vector((1.1, 0, 33 if big else 34.5)), (1.2, 3.6 if big else 2, 9 if big else 5.5), .4, ink, way)


@draw('barts-room/moving clock hour hand', 'barts-room/moving clock minute hand')
def clock_hand(p: Prop):
    """A hand that points at twelve: a leaf with a round end around the pin."""
    w, long, foot = p.size.y / 2, p.size.z, Vector((p.mid.x, p.mid.y, p.lo.z))
    line = [(-w * .6, 1), (w * .6, 1), (w, long * .62), (0, long + 1), (-w, long * .62)]
    p.slab(foot, soft(line, [0, 0, 9, .5, 9], 4, closed=True), p.size.x, .5, 0, turned(x=90, z=90))
    p.turn(foot - Vector((p.size.x / 2, 0, 0)), [(0, 0), (2.2, 0), (2.5, .5), (2.5, p.size.x - .6), (1.9, p.size.x), (0, p.size.x)], 0, X, 14)


def clown_clock(p, place):
    """An alarm clock with Pom on top, arms up, and his big shoes on the foot."""
    c, body, foot = pom(), ('#FFC42E', 'plastic'), ('#7A4FC0', 'plastic')
    stand(p, place)
    p.stack((-3, 0, 0), [(0, 311, 142, 18), (60, 303, 94, 16)], foot, 7)
    for k in range(5):                                          # buttons on the slope in front
        p.ball((-3 + 56 * (k - 2), -58.2, 30), (9, 3.2, 9), c['hat'] if k % 2 == 0 else c['red'], 14, aim((0, -60, 24)))
    # The drum lies on its side. Its dial is the printed one, behind a chrome ring.
    line = [(0, -54), (68, -54), (78, -51), (84, -44), (85, -38), (85, 40), (83.4, 42),
            (83.4, 44), (85, 45.5), (86, 50), (85, 55.5), (81.5, 59), (75.5, 59.6), (70, 58.6), (67.4, 56.6), (67.2, 53)]
    p.turn((0, 0, 167), line, [body] * 7 + [STEEL] * 9, FRONT, 56)
    old_print(p, place, lambda q: q.y < -55 and (q.x ** 2 + (q.z - 167) ** 2) ** .5 < 67)
    stand(p, place)
    for x, z in ((-26, 186), (26, 186)):                        # the two keys that wind it, on the back
        p.turn((x, 54, z), [(5, -1), (5, 5), (11, 6), (12, 8), (12, 13), (10.5, 15), (0, 15)], STEEL, Y, 16)
    p.turn((0, -8, 246), [(27, -6), (25, 4), (18, 12), (17, 24)], c['suit'], n=24)
    p.tube([(-10, -20, 258), (-15, -69, 263)], 9, STEEL, 14)     # it carries the small clock that shows the time
    for s in (-1, 1):
        stand(p, place)
        leg = curve([(s * 50, -2, 126), (s * 86, -7, 137), (s * 105, -8, 116), (s * 95, -4, 94), (s * 90, -2, 80)], 4)
        p.tube(leg, [20, 23, 25, 26, 27, 27.5, 27.5, 27, 26, 24.5, 22.5, 20.5, 19, 18, 17, 16.5, 16], c['suit'], 18)
        cuff(p, (s * 90, -2, 85), 22.5, c['white'])
        arm = curve([(s * 62, -1, 194), (s * 88, -1, 202), (s * 106, -1, 214), (s * 115, -1, 238)], 4)
        p.tube(arm, [17, 18, 18.5, 18.5, 18, 17.5, 17, 16, 15, 14, 13, 12.5, 12], c['suit'], 16)
        shoe(p, place @ spot((s * 35, 1, 60), turned(z=s * 86)), c)
        glove(p, place @ spot((s * 116, -1, 240), turned(y=s * 14), 1.18), c['white'], -s, 14)
    clown_head(p, place @ spot((0, -10, 306)), c)


def photo(p, place):
    """A photo in a fat round frame that leans on its strut. place: the middle of its lower front edge."""
    pink, back = '#F17EC1', ('#9A7650', 'hardboard')
    stand(p, place)
    rows = [(0, 18, 15), (0, 7, 15), (1.4, 3, 14), (4.5, .5, 12), (10, -.8, 9), (16, -.5, 7), (21, 1, 5), (23, 2.6, 4),
            (24.4, 2.8, 4), (26, 2, 3.4), (28.5, 2.4, 3), (30, 4, 2.6), (30.2, 6, 2.6), (30.2, 18, 2.6)]
    p.loft([[(x, y, 150.4 + z) for x, z in oblong(239 - 2 * d, 300.8 - 2 * d, r, 4)] for d, y, r in rows], pink, closed=True)
    old_print(p, place, lambda q: 4 < q.y < 7 and abs(q.x) < 60 and 80 < q.z < 230)
    board(p, (-104, 13, 16), (104, 17, 285), 1, back)
    for x, z, a in ((-104, 90, 0), (-104, 220, 0), (104, 90, 180), (104, 220, 180)):
        p.box((x, 18, z), (22, 1.6, 9), .6, STEEL)
    strut = turned(x=27.8) @ FRONT
    plate(p, (0, 55, 85.5), soft([(-42, -73), (42, -73), (25, 73), (-25, 73)], 9, 4, closed=True), 4.5, 1.4, pink, strut)
    p.tube([(-22, 20, 151), (22, 20, 151)], 3.4, STEEL, 10)


@draw('barts-room/bedside table')
def bedside_table(p: Prop):
    """A painted night table with two drawers. On it a photo in a frame, and the alarm clock with the clown."""
    blue, orange, wood = '#1955A3', '#FF8600', '#93321A'
    table = spot(turn=turned(z=90))                             # its front looks at -y now
    stand(p, table)
    # The top: a bullnose board with the light field let into it.
    def ring(d, z, r):
        return [(x - .5, y + 8.5, z) for x, y in oblong(595 - 2 * d, 513 - 2 * d, r, 6)]
    p.loft([ring(*row) for row in ((14, 420, 14), (6, 420, 20), (2, 421.5, 24), (0, 426, 26), (0, 443, 26), (1.2, 448.5, 25), (4.5, 453.4, 22),
                                   (9, 456.3, 18), (13.5, 457, 14), (16, 456.4, 12), (17, 455, 11), (26, 455, 6))], blue)
    p.loft([ring(*row) for row in ((17.6, 452, 11), (17.6, 455.8, 11), (18.8, 457, 10), (21, 457, 8))], '#B9D0FE')
    # The case: posts and rails in front, and a framed panel at each side.
    side = turned(x=90, z=90)
    for x in (-262, 261):
        plate(p, (x, 35, 235), [(230, 186)], 14, 5, blue, side, oblong(330, 252, 18, 4))
        out = 1 if x > 0 else -1
        board(p, (x - 9 - 5 * out, -190, 56), (x + 9 - 5 * out, 258, 416), 1, blue)
    for x in (-269, 217):
        board(p, (x, -216, 48), (x + 51, -188, 422), 5, blue)
    for low, high in ((48, 91), (256, 272), (396, 422)):
        board(p, (-219, -213, low), (218, -188, high), 3, blue)
    board(p, (-256, 253, 50), (255, 264, 420), 2, blue)
    # The plinth, sawn out to four feet. Its sides end 1 mm inside the front and the back: two faces in one plane flicker.
    def feet(w):
        return soft([(-w, 0), (-w + 66, 0), (-w + 66, 29), (w - 66, 29), (w - 66, 0), (w, 0), (w, 56), (-w, 56)], [0, 0, 24, 24, 0, 0, 0, 0], 6, closed=True)
    plate(p, (0, -177, 0), feet(246), 20, 3, blue, FRONT)
    for x in (-235, 235):
        plate(p, (x, 38.5, 0), feet(224.5), 20, 3, blue, side)
    # The drawers: fat fronts with a raised field. The case shows a dark gap around them.
    for low, high in ((95, 252), (276, 392)):
        rows = ((0, -196), (0, -221), (1.4, -225.2), (4.4, -227.5), (8, -228), (15, -228), (17, -229), (19, -230.8), (22, -231.5), (25, -231.5))
        p.loft([[(x - .5, y, (low + high) / 2 + z) for x, z in oblong(427 - 2 * d, high - low - 2 * d, max(3, 11 - d * .6), 3)] for d, y in rows], orange)
        for x in (-145, 113):
            knob = [(0, -1), (15, -1), (15.6, 1), (14, 3.4), (8.4, 5), (7.4, 9), (8.4, 13), (14, 16),
                    (18.4, 20), (19, 24.5), (17, 29.5), (11.5, 32.8), (5, 34), (0, 34.2)]
            p.turn((x, -231, (low + high) / 2 + 1.5), knob, wood, FRONT, 24)
    photo(p, table @ spot((-150.5, 90, 457.2), turned(x=-13.3)))
    clown_clock(p, spot((-58.2, 132.2, 457), turned(z=109)))


@draw('barts-room/table bottom')
def table_bottom(p: Prop):
    """The board that closes the night table from below. It ends inside the sides, so the two never lie in one plane."""
    p.box(p.mid, p.size - Vector((12, 12, 4)), 1, 0)


# ---------- the bookshelf ----------
# Each thing on it is one function, and TOYS lists them. They are drawn in the frame SHELF: x goes to the right for
# somebody who looks at the shelf, y into it, and the middle of the case is at 0.

SHELF = spot(turn=turned(z=180))
DARK = ('#26242C', 'rubber')


def case(p):
    """Boards with soft edges on a base that stands out a little, and a top that does the same. Its sides are framed."""
    blue, deep = '#1955A3', '#033D77'
    board(p, (-567, -138, 0), (567, 150, 33), 7, blue, top=deep)
    board(p, (-568, -139, 1449), (568, 150, 1483), 9, blue)
    for x, inner in ((-554, 'right'), (523, 'left')):
        board(p, (x, -129, 30), (x + 31, 148, 1452), 5, blue, **{inner: deep})
        plate(p, (-557 if x < 0 else 557, 10.5, 741), [(139, 709)], 9, 3.5, blue, turned(x=90, z=90 if x > 0 else -90), oblong(186, 1290, 20, 2), False)
    for z in (355, 723, 1136.5):
        board(p, (-525, -127, z), (525, 131, z + 33), 4, blue, top=deep, under=deep)
    board(p, (-525, 129, 30), (525, 149, 1452), 1, '#1E2B82')


def basketball(p):
    at, r = Vector((-380, 4, 169)), 136
    dome(p, at, r, r, r, '#FF964B', n=36, rows=11, back=45)
    tilt = turned(x=16, y=-26, z=24)
    for kind in range(4):                                       # two circles, and one bow at each side
        ring = []
        for k in range(28):
            a = tau * k / 28
            b = 1.02 + .26 * cos(2 * a)
            bow = (cos(b), sin(b) * cos(a), sin(b) * sin(a))
            ring.append(tilt @ Vector([(0, cos(a), sin(a)), (cos(a), sin(a), 0), bow, (-bow[0], *bow[1:])][kind]))
        first = next(k for k in range(28) if ring[k].y < .5 <= ring[k - 1].y)        # the back of the shelf hides the rest
        p.tube([at + q * (r + .1) for q in ring[first:] + ring[:first] if q.y < .5], 3, DARK, 4, caps=False)


def football(p):
    at, white = Vector((-73, -71, 125)), ('#F6F0E0', 'leather')

    def wide(x):
        return (240 ** 2 - x * x) ** .5 - 148
    xs = [-184, -172, -152, -128, -115, -90, -58, -20, 20, 58, 90, 115, 128, 152, 172, 184]
    line = [(0, -188.5)] + [(wide(x), x) for x in xs] + [(0, 188.5)]
    p.turn(at, line, [white if k in (4, 12) else '#994E00' for k in range(len(line))], X, 26)

    def skin(x, a, up=0.0):                                     # a point of the leather, a degrees above the side that we see
        return at + Vector((x, -cos(a * pi / 180) * (wide(x) + up), sin(a * pi / 180) * (wide(x) + up)))
    for a in (48, -42):
        p.tube([skin(x, a) for x in xs], 1.8, ('#5A2F10', 'leather'), 3, caps=False)
    p.tube([skin(x, 48, 1.4) for x in (-46, -24, 0, 24, 46)], 2.6, white, 5)
    for x in (-34, -17, 0, 17, 34):
        p.tube([skin(x, 48 + b, up) for b, up in ((-10, -2), (-6, 3), (0, 4.6), (6, 3), (10, -2))], 2.9, white, 5, caps=False)


def radio(p):
    pink, dark, grey, red = '#FE6DB5', '#313F59', '#7290AD', '#E4395B'
    p.stack((262.5, -4.5, 0), [(33, 455, 131, 24), (206, 455, 131, 24)], pink, 7, steps=3)
    plate(p, (262, -70, 160), oblong(400, 18, 6, 2), 6, 1.6, dark, FRONT, back=False)    # the scale of the tuner
    for k in range(12):
        p.box((90 + k * 31, -73.4, 162), (1.6, 1, 8 if k % 3 == 0 else 5), 0, '#ECEDEE')
    p.box((300, -74, 160), (3.4, 2, 14), .5, red)
    plate(p, (262, -70, 101), oblong(400, 82, 15, 3), 6, 2, dark, FRONT, back=False)
    for x in (110, 414):                                        # the loudspeakers
        line = [(38, -1), (38.5, 3), (36, 6), (32.5, 5.4), (31, 2.5), (28, 3.4), (12, .8), (11, 4), (5, 6.4), (0, 6.6)]
        p.turn((x, -73, 101), line, [grey] * 4 + [DARK] * 2 + [grey] * 4, FRONT, 28)
    plate(p, (262, -74, 101), oblong(158, 66, 9, 3), 7, 2, pink, FRONT, back=False)      # the lid of the tape
    plate(p, (262, -77.6, 107), oblong(104, 30, 6, 2), 3, 1, dark, FRONT, back=False)
    for x in (238, 286):
        p.turn((x, -79, 107), [(9.5, -.5), (9.5, 1), (5, 1), (4.4, -.3), (0, -.3)], '#ECEDEE', FRONT, 12)
    for x in (133.5, 206, 277.5, 350):
        p.box((x, -8, 209), (52, 38, 14), 3.4, red)
    p.tube(soft([(19, -10, 173), (19, 103, 173), (506, 103, 173), (506, -10, 173)], [0, 30, 30, 0], 3), 12.5, grey, 10, caps=False)
    for x in (19, 506):
        p.ball((x, -10, 173), (13.5, 17, 17), grey, 10)


def book(p, place, cover, label, tall=200):
    """A book whose spine looks at -y: bound boards around a block of paper, two raised bands and a label."""
    stand(p, place)
    t, deep = 24.2, 145                                         # half as thick, and how deep
    spine = [(-t, 7), (-t * .72, 2), (0, 0), (t * .72, 2), (t, 7)]
    p.slab((0, 0, tall / 2), spine + [(t, deep), (t - 3, deep), (t - 3, 10), (3 - t, 10), (3 - t, deep), (-t, deep)], tall, 1, cover)
    p.box((0, deep / 2 + 2, tall / 2), (2 * t - 5, deep - 14, tall - 10), 0, '#ECEDEE')
    for z in (26, tall - 26):
        p.tube([(x, y, z) for x, y in spine], 2.4, label, 4, caps=False)
    p.box((0, .8, 146), (33, 3.2, 33), 0, label)


def books(p):
    left, right = ('#FF964B', '#8A2E38', '#704A2E', '#FEA0BE', '#FAC3D3'), ('#70386E', '#FF964B', '#319F7C')
    for k, (cover, label) in enumerate(zip(left, ('#3A84BF', '#AAC081', '#AAC081', '#EBCF61', '#EBCF61'))):
        lean = turned(y=-20.2)
        book(p, SHELF @ spot(Vector((-453 + k * 52, -118 + (k * 7) % 5, 388)) + lean @ Vector((24.2, 0, 0)), lean), cover, label, 200 - (k * 5) % 9)
    for k, (cover, label) in enumerate(zip(right, ('#AAC081', '#EBCF61', '#EBCF61'))):
        lean = turned(y=20.2)
        book(p, SHELF @ spot(Vector((350 + k * 52, -113 + k % 2 * 4, 1169.5)) - lean @ Vector((24.2, 0, 0)), lean), cover, label, 200 - k % 2 * 5)


def torch(p):
    blue, red = '#283DB3', '#CA0000'
    line = [(32, 756), (33.5, 760), (33.5, 778), (31.5, 780), (31.5, 806), (33.5, 811), (31.5, 816), (33.5, 821), (31.5, 826), (31.5, 902),
            (34, 904), (34, 913), (32, 915)]
    p.turn((-458, -27, 0), line, [red if k in (0, 1, 2, 9, 10, 11) else blue for k in range(len(line))], n=22)
    line = [(32, 914), (37, 927), (52, 945), (59, 957), (62, 960), (62, 976), (60, 979), (59, 988), (55, 990), (53, 985), (30, 988.5), (0, 990)]
    p.turn((-458, -27, 0), line, [red if k in (3, 4, 5) else '#FFFFFF' if k > 8 else blue for k in range(len(line))], n=32)
    plate(p, (-458, -57.5, 866), oblong(19, 44, 9, 2), 6, 1.6, red, FRONT, back=False)
    p.box((-458, -62, 874), (12, 6, 14), 1.1, blue)


def walkie_talkie(p):
    """Its parts make a face: two dials for eyes, the button to talk for a nose, and a loudspeaker that smiles."""
    cream, dark = '#FEF3AB', ('#33303A', 'plastic')
    p.stack((-353.5, 23.5, 0), [(756, 101, 51, 14), (922, 101, 51, 14)], cream, 6, steps=3)
    plate(p, (-353.5, -2, 897), oblong(84, 28, 7, 2), 5, 1.4, dark, FRONT, back=False)
    p.box((-353.5, -4.4, 897), (72, 2, 18), .5, '#4B5C7C')
    p.turn((-315.5, 26, 918), [(9, 0), (9, 7), (5.6, 9), (5.6, 71), (7.4, 73), (7.4, 78), (4, 81), (0, 81)], '#2664DE', n=10)
    p.turn((-386, 26, 919), [(10, 0), (10.5, 9), (8.6, 12), (0, 12)], '#2664DE', n=10)
    for x, look in ((-379, 4), (-328, -4)):
        p.turn((x, -2, 856), [(22, -6), (22.5, 3), (20, 5.5), (18.5, 4.4), (12, 7), (0, 8.4)], [dark] * 3 + ['#ECEDEE'] * 3, FRONT, 26)
        dome(p, (x + look, -8.6, 856), 6, 7, 3, DARK, n=10, rows=2)
    p.turn((-353.5, -2, 834), [(12.5, -1), (12.5, 8), (10.5, 11), (6, 12.6), (0, 13)], '#CA0000', FRONT, 14)
    grin = [(-44, 11), (-41, 14), (-22, 6), (0, 3), (22, 6), (41, 14)]
    grin += curve([(44, 11), (38, -10), (21, -27), (0, -33), (-21, -27), (-38, -10), (-44, 11)], 3)[:-1]
    p.slab((-353.5, -3, 805), [tuple(q) for q in grin[::-1]], 5, 1, dark, FRONT)
    for k, w in enumerate((66, 60, 48, 28)):
        p.box((-353.5, -5.8, 803 - 7.6 * k), (w, 2.6, 3.2), 0, cream)
    for x, way in ((-404, -90), (-303, 90)):                    # rubber caps at its sides, like ears
        p.turn((x, 24, 860), [(14, -2), (14, 5), (11, 8.5), (0, 9)], '#2664DE', turned(y=way), 12)


def baseball(p):
    at, r = Vector((-203, -58, 823)), 67
    dome(p, at, r, r, r, ('#FFF8E4', 'leather'), n=30, rows=9, back=50)
    tilt = turned(x=70, y=20, z=35)

    def seam(t):                                                # the one closed line that a baseball is sewn along
        high, round_ = (pi / 2 - .42) * cos(t), t / 2 + .42 * sin(2 * t)
        return tilt @ Vector((cos(high) * cos(round_), cos(high) * sin(round_), sin(high)))
    red = ('#B5322C', 'linen')
    p.tube([at + seam(4 * pi * k / 52) * (r - .2) for k in range(52)], 1.1, red, 3, closed=True)
    for k in range(34):
        t = 4 * pi * k / 34
        q, on = seam(t), (seam(t + .02) - seam(t - .02)).normalized()
        if q.y > .4:                                            # the back of the shelf hides these
            continue
        across = q.cross(on)
        p.tube([at + (q * r + on * 3.8 + across * s * 6).normalized() * (r + .5) if s else at + q * (r + .9) for s in (-1, 0, 1)], 1, red, 3, caps=False)


def loops(top, bottom, r, turns):
    """The points of a curly cord that hangs between two points."""
    on, n = Vector(bottom) - Vector(top), turns * 6
    u = Vector((0, 1, 0)) - on * on.y / on.length_squared
    w = on.normalized().cross(u)
    return [Vector(top) + on * k / n + (u * cos(tau * k / 6) + w * sin(tau * k / 6)) * r * min(1, k / 4, (n - k) / 4) for k in range(n + 1)]


def phone(p):
    """A phone that is held by the clown who stands on it."""
    pink, c = '#D64F90', pom()
    p.stack((0, 0, 0), [(761, 170, 120, 15, -35, -41), (850, 150, 92, 13, -35, -27)], pink, 6, steps=3)
    for x in (-106, 36):
        for y in (-89, 8):
            p.box((x, y, 759), (18, 14, 7), 0, DARK)
    keys = SHELF @ spot((-37, -88.8, 811.8), turned(x=-18.4))   # the printed keys lie in a dark tray
    old_print(p, keys, lambda q: abs(q.y) < 1.6 and abs(q.x) < 60 and abs(q.z) < 40)
    stand(p, keys)
    plate(p, (0, 3.7, 0), oblong(120, 74, 7, 2), 6, 1.6, ('#33303A', 'plastic'), FRONT, back=False)
    stand(p, SHELF)
    p.turn((-36, -24, 918), [(0, 0), (26, 0), (37, 8), (40, 22), (37, 42), (28, 62), (18, 80), (0, 81)], c['suit'], n=18, oval=(1, .82))
    for z, y in ((946, -56), (928, -54)):
        dome(p, (-36, y, z), 5, 5, 5, c['red'], n=9, rows=2)
    for s in (-1, 1):
        stand(p, SHELF)
        p.tube([(-36 + s * 19, -20, 930), (-36 + s * 21, -17, 866)], [17, 15], c['suit'], 12)
        cuff(p, (-36 + s * 21, -17, 865), 18, c['white'], n=11)
        arm = curve([(-36 + s * 18, -25, 980), (-36 + s * 44, -25, 968), (-36 + s * 46, -44, 953)], 2)
        p.tube(arm, [8, 12, 11.4, 10.4, 3], c['suit'], 9, caps=False)
        p.ball((-36 + s * 45, -50, 958), (11, 9, 10), c['white'], 10)
        for k in (-1, 0, 1):                                    # the fingers around the handset
            p.ball((-36 + s * 45 + k * 7, -61, 968), (3.7, 4.4, 8), c['white'], 8)
        shoe(p, SHELF @ spot((-36 + s * 21, -5, 850), turned(z=s * 8), .44), c, 1)
    stand(p, SHELF)
    p.tube(curve([(-126, -48, 962), (-92, -48, 972), (-36, -48, 975), (20, -48, 972), (54, -48, 962)], 2), 10.5, pink, 12, caps=False)
    for x in (-125, 53):
        p.turn((x, -48, 934), [(0, 0), (17, 0), (22, 2.5), (23.5, 8), (23, 18), (18, 30), (10, 38), (0, 41)], pink, n=15)
    top, bottom = (124, -40, 916), (121, -36, 806)
    p.tube(curve([(74, -48, 950), (102, -46, 950), (120, -42, 936), top], 3)[:-1] + loops(top, bottom, 7.5, 11)
           + curve([bottom, (112, -35, 786), (84, -34, 772), (48, -35, 772)], 3)[1:], 2.3, pink, 4, caps=False)
    clown_head(p, SHELF @ spot((-36, -24, 1029), k=.7), c, 18, False)


def detector(p):
    """A round alarm that leans on the back of the shelf. Its printed face stays."""
    at = SHELF @ spot((207, 66, 870.5), turned(x=-18.4))
    old_print(p, at, lambda q: abs(q.y) < 3 and (q.x / 119) ** 2 + (q.z / 102) ** 2 < 1)
    stand(p, at)
    line = [(114, -24), (123, -18), (127.5, -4), (127, 5), (123.5, 9), (119.5, 8.4), (117, 5), (116.4, -2)]
    p.turn((0, 0, 0), line, '#EBCF61', FRONT, 40, (1, .862))


def monster(p):
    """A vinyl monster of our own: a pear with horns, a tail and a bad bite."""
    skin, pale, horn = ('#2FAE97', 'vinyl'), ('#CDEFD8', 'vinyl'), ('#F39A3D', 'vinyl')
    stand(p, SHELF @ spot((424, 40, 756), turned(z=-32)))
    pear = [(0, 8), (34, 8), (50, 20), (58, 44), (57, 76), (49, 114), (44, 146), (43, 172), (36, 194), (20, 208), (0, 212)]
    p.turn((0, 0, 0), pear, skin, n=22, oval=(1, .84))

    def belly(u, v, up):
        z = 66 + 44 * v
        r = next(a + (b - a) * (z - low) / (high - low) for (a, low), (b, high) in zip(pear[1:], pear[2:]) if z <= high) + up
        return Vector((sin(u * .72) * r, -cos(u * .72) * r * .84, z))
    patch(p, belly, pale, 24)
    dome(p, (0, -30, 146), 27, 10, 10, ('#3B2030', 'vinyl'), n=14)
    for s in (-1, 1):
        p.ball((s * 26, -12, 11), (22, 30, 13), skin, 12)
        for k in (-1, 0, 1):
            dome(p, (s * 26 + k * 12, -36, 6), 5, 5, 10, horn, n=7, rows=2)
        big = 15 if s > 0 else 12
        dome(p, (s * 18, -26, 186), big, big, 13, '#FFFFFF', n=16, back=30)
        dome(p, (s * 16, -36.2, 186), 5, 6, 4.2, DARK, n=12, rows=2)
        p.turn((s * 13, -38, 139), [(5, 0), (4, 6), (0, 15)], '#FFFFFF', n=7)
        p.tube(curve([(s * 24, 2, 198), (s * 42, 2, 218), (s * 50, 0, 250), (s * 38, -4, 284)], 2), [12, 11, 9.8, 8.4, 6.6, 4.4, .3], horn, 11, caps=False)
        arm = curve([(s * 40, -6, 128), (s * 58, -30, 122), (s * 52, -66, 132), (s * 40, -92, 140)], 3)
        p.tube(arm, [14, 15, 14.8, 14.2, 13.4, 12.6, 12, 11.6, 11.8, 12.4], skin, 12)
        for k in (-1, 0, 1):
            dome(p, (s * 38 + k * 9, -96, 141 - abs(k) * 2), 4.6, 4.6, 16, horn, (0, -1, -.1), 7, 2)
    p.tube(curve([(0, 34, 30), (36, 58, 18), (66, 44, 30), (74, 24, 58)], 2), [19, 17.6, 15.4, 12.6, 9.4, 6, .4], skin, 10, caps=False)


def cat(p):
    """A plush cat of our own, cream with cocoa patches, that hangs over the edge of a shelf."""
    cream, cocoa, pink, milk = ('#F2E4CB', 'velvet'), ('#8B5B3E', 'velvet'), ('#EE8FA6', 'velvet'), ('#FFFAF0', 'velvet')
    thread = ('#4A3228', 'linen')
    stand(p, SHELF @ spot((163, -146, 0)))
    p.ball((0, -2, 716), (58, 31, 62), cream, 20)
    patch(p, on_ball((0, -2, 716), (58, 31, 62), (0, -1, -.14), 46, 44), milk, 24)
    for s in (-1, 1):
        arm = curve([(s * 28, 0, 744), (s * 92, -4, 762), (s * 150, -4, 742), (s * 206, -2, 708)], 2)
        p.tube(arm, [9, 19, 18.4, 17.6, 17, 16.6, 10], cream, 11, caps=False)
        p.ball((s * 214, -2, 701), (27, 19, 22), cocoa, 14, turned(y=s * 36))
        leg = curve([(s * 28, 0, 682), (s * 52, -3, 652), (s * 74, -4, 626)], 2)
        p.tube(leg, [20, 20.4, 20, 19, 9], cream, 11, caps=False)
        p.ball((s * 82, -10, 616), (26, 26, 20), cocoa, 14, turned(y=s * 30))
    p.tube(curve([(6, 10, 668), (2, 6, 634), (14, 2, 602), (36, 0, 588)], 3), 10.4, cocoa, 11)
    head, skull = SHELF @ spot((163, -142, 816), turned(y=5)), (66, 37, 51)
    stand(p, head)
    p.tube([(48 * cos(tau * k / 18), 4 + 27 * sin(tau * k / 18), -40) for k in range(18)], 5.6, ('#D8402F', 'velvet'), 5, closed=True)
    p.ball((0, -28, -47), 8, ('#F2C230', 'brass'), 10)
    p.ball((0, 0, 0), skull, cream, 24)
    patch(p, on_ball((0, 0, 0), skull, (.42, -1, .3), 27, 30), cocoa, 22)     # around one eye
    for s in (-1, 1):
        fur = cocoa if s > 0 else cream
        p.tube([(s * 36, 4, 24), (s * 45, 3, 48), (s * 52, 2, 68), (s * 56, 2, 80)], [25, 19, 10, .5], fur, 12, .5, caps=False)
        p.tube([(s * 36, -8, 22), (s * 43, -7.4, 42), (s * 47, -6, 53), (s * 52, -3, 69)], [10, 13, 9.6, .4], pink, 8, .45, caps=False)
        p.turn((s * 25, -33.5, 11), [(11, -3), (11.4, 1.6), (9.6, 4), (7, 3), (0, 3)], DARK, aim((s * .34, -1, .1)) @ FRONT, 16)
        dome(p, (s * 28.5, -39.4, 15.4), 2.6, 2.6, 1.4, '#FFFFFF', (s * .34, -1, .1), 7, 2)
        dome(p, (s * 11, -32, -13), 14.5, 11.5, 12, milk, (s * .2, -1, 0), 12)
        for k in (-1, 0, 1):
            p.tube([(s * 18, -37, -13 + k * 3), (s * 48, -44, -11 + k * 8), (s * 74, -36, -8 + k * 15)], [.9, .8, .2], thread, 3, caps=False)
    p.ball((0, -43.4, -4), (8, 5, 5.6), pink, 10)
    p.tube([(0, -46, -8), (0, -44.6, -17)], 1.1, thread, 3, caps=False)
    for s in (-1, 1):
        p.tube([(0, -44.6, -17), (s * 7, -43.6, -22), (s * 15, -41.6, -20)], [1.1, 1.1, .2], thread, 3, caps=False)


def jet(p):
    """A toy jet that leans on the back of the shelf. We see it from above."""
    grey = '#B6BBC2'
    stand(p, SHELF @ spot((-352, 100, 1298), turned(y=214.6)))
    line = [(0, -146), (11, -146), (13.5, -161), (16, -161), (22, -60), (23, 10), (21, 70), (16.5, 118), (10, 146), (4, 162), (0, 166)]
    p.turn((0, 0, 0), line, ['#000000'] * 2 + [grey] * 5 + ['#888216'] * 3, X, 16)
    dome(p, (70, -14, 0), 34, 12.5, 16, '#000000', n=16)
    wing = soft([(52, 14), (-46, 104), (-84, 104), (-62, 14)], [0, 12, 12, 0], 2, closed=True)
    tail = soft([(-96, 10), (-140, 50), (-162, 50), (-152, 10)], [0, 7, 7, 0], 2, closed=True)
    for s in (-1, 1):
        for line in (wing, tail):
            p.slab((0, 4, 0), [(x, y * s) for x, y in line][::s], 7, 1.1, grey, FRONT)
        p.turn((-24, 4, s * 62), [(0, -30), (6, -28), (7.4, -20), (7.4, 18), (4, 30), (0, 33)], grey, X, 8)
    p.slab((0, -36, 0), soft([(-92, 22), (-136, -26), (-160, -26), (-150, 22)], [0, 7, 7, 0], 2, closed=True), 7, 1.1, grey)


def doll(p):
    """Pom as a cloth doll. He sits on the shelf with his legs apart."""
    c = pom('linen', 'knit')
    at = SHELF @ spot((-215, -46, 1169))
    stand(p, at)
    p.turn((0, 0, 0), [(54, 0), (72, 14), (78, 34), (72, 66), (56, 100), (38, 124), (24, 136), (0, 137)], c['suit'], n=22, oval=(1, .84))
    for z, y in ((94, -47), (62, -59), (30, -64)):
        dome(p, (0, y, z), 9, 9, 8, c['red'], n=11)
    for s in (-1, 1):
        stand(p, at)
        end, along = Vector((s * 142, -82, 27)), Vector((s * .9, -.42, 0)).normalized()
        p.tube(curve([(s * 34, -20, 28), (s * 84, -54, 32), (s * 124, -74, 29), end], 2), [29, 29.5, 29, 28, 26, 24, 22], c['suit'], 13)
        cuff(p, end, 27, c['white'], aim(along) @ FRONT, 14)
        p.tube([end - along * 5, end + along * 14], [19, 16], c['hat'], 11, caps=False)      # his sock
        p.tube(curve([(s * 32, 2, 108), (s * 76, 4, 101), (s * 109, -14, 89), (s * 105.5, -47, 70)], 2), [12, 20, 19.4, 18, 16, 14.6, 5], c['suit'], 11, caps=False)
        glove(p, at @ spot((s * 105.5, -45.5, 70.7), aim((s * -.14, -.28, .89), (s * -.4, -.82, -.32)), .9), c['white'], s, 8)
        foot = aim(Vector((s * .34, -.1, .94)), -along)         # its toe up, its sole away from him
        shoe(p, at @ spot(end + along * 9 - foot @ ANKLE * .95, foot, .95), c, 2)
    clown_head(p, at @ spot((0, -10, 180), turned(z=6)), c, 20, False)


def mouse(p):
    """The head of a plush mouse of our own: warm grey, with round ears, whiskers and two big teeth."""
    fur, pink, thread = ('#BDB0A2', 'velvet'), ('#F2A0AE', 'velvet'), ('#4A3A34', 'linen')
    stand(p, SHELF @ spot((163, -52, 1240)))
    dome(p, (0, 0, 0), 80, 70, 68, fur, n=32, rows=8, back=40)
    dome(p, (0, -46, -16), 41, 32, 50, ('#E9DFD2', 'velvet'), n=20, rows=5)
    dome(p, (0, -96, -6), 12, 9.6, 11, pink, n=14, back=20)

    def muzzle(x, z):                                           # a point of the pale half ball, for a thread that lies on it
        return Vector((x, -47 - 50 * (1 - (x / 41) ** 2 - (z / 32) ** 2) ** .5, z - 16))
    for s in (-1, 1):
        ear = turned(z=s * 16, y=s * 24)
        line = [(0, -6)] + [(49.3 + 7.5 * cos(a * pi / 180), .5 + 7.5 * sin(a * pi / 180)) for a in range(-65, 111, 35)] + [(41, 4.6), (0, 2)]
        p.turn((s * 78, 8, 82), line, [fur] * 6 + [pink] * 2, ear @ FRONT, 26)
        p.turn((s * 31, -58, 22), [(14, -4), (14.6, 1.4), (11.6, 5), (0, 7.4)], DARK, turned(z=s * 24, x=-14) @ FRONT, 16)
        dome(p, (s * 28, -65.4, 28), 3.4, 3.4, 2, '#FFFFFF', (s * .4, -1, .3), 7, 2)
        p.box((s * 6.4, -88, -37), (12, 6, 17), 1.1, '#FFFFFF')
        p.tube([muzzle(s * x, z) for x, z in ((0, -8), (5, -13), (12, -15), (20, -13), (26, -7))], [1.5] * 4 + [.3], thread, 4, caps=False)
        for k in (-1, 0, 1):
            p.tube([(s * 20, -80, -13 + k * 4), (s * 56, -92, -12 + k * 10), (s * 92, -80, -10 + k * 19)], [1, .9, .2], thread, 3, caps=False)
    p.tube([muzzle(0, 3), muzzle(0, -9)], 1.5, thread, 4, caps=False)
    for x, lean in ((-9, -24), (1, 4), (11, 30)):               # a tuft
        p.tube([(x * .6, -14, 64), (x * 1.6, -20, 86), (x * 1.6 + lean * .9, -24, 104)], [8, 6, .3], fur, 7, caps=False)


def shoe_box(p):
    dark, red = '#791029', '#E4395B'
    board(p, (222, -60, 1483), (463, 122, 1626), 2, dark)
    board(p, (214, -67, 1610), (471, 129, 1664), 4.6, red)
    p.box((290, -60.4, 1548), (74, 1.6, 44), 0, '#ECEDEE')       # the label
    for z, w in ((1558, 54), (1549, 40), (1540, 48)):
        p.box((290 - (54 - w) / 2, -61.5, z), (w, .8, 3), 0, ('#33303A', 'paper'))


def car(p):
    """A fat tin car. Its nose looks to the left."""
    green, glass, tyre = '#B7D855', '#B9D0FE', '#494E54'
    stand(p, SHELF @ spot((-5, -4, 1483)))
    # Where, half how wide, from which height to which, and how round. The windows and the roof are slices from below.
    rings = [(-200, 48, 44, 74, 13), (-196, 61, 35, 86, 20), (-184, 68, 30, 95, 23), (-150, 71, 28, 101, 22), (-90, 72, 28, 108, 18),
             (100, 72, 28, 108, 18), (164, 71, 28, 102, 22), (186, 67, 31, 95, 23), (195, 58, 38, 85, 18), (198, 46, 46, 74, 12)]
    p.loft([[(x, a, (low + high) / 2 + b) for a, b in oblong(2 * w, high - low, r, 3)] for x, w, low, high, r in rings], green)
    p.loft([[(x + b, a, z) for a, b in oblong(d, w, 24, 3)][::-1] for z, w, d, x in ((100, 232, 128, 12), (170, 158, 107, 20))], glass, caps=False)
    roof = ((163, 166, 112, 28), (166, 172, 118, 31), (172, 169, 115, 31), (178, 158, 105, 28), (181, 140, 88, 22))
    p.loft([[(20 + a, b, z) for a, b in oblong(w, d, r, 3)] for z, w, d, r in roof], green)
    for s in (-1, 1):
        for low, high, a, b in ((-105, -51, 58.5, 45.5), (13.6, 17, 65.7, 51.5), (126, 90, 58.6, 45)):       # the posts of the windows
            p.tube([(low, s * a, 92), (high, s * b, 168)], 6.4, green, 6, caps=False)
        for x in (-120, 118):
            tread = [(31, 0), (34.5, 4), (34.5, 23), (31, 27.5), (22, 28.5), (19.6, 26), (17.6, 29), (8, 31), (0, 31.4)]
            if s > 0:                                           # the wall hides this side
                p.turn((x, s * 49, 34.5), [(0, 0)] + tread[:4] + [(0, 27.5)], tyre, Y, 14)
                continue
            p.turn((x, s * 49, 34.5), tread, [tyre] * 5 + [STEEL] * 4, FRONT, 22)
            p.tube([(x + 41 * cos(a * pi / 180), s * 70, 34 + 41 * sin(a * pi / 180)) for a in range(-4, 186, 21)], [1.5] + [5.8] * 8 + [1.5], green, 6, caps=False)
        p.turn((-197, s * 42, 66), [(13, -4), (14, 2), (12.4, 5), (10.6, 4.4), (6, 7.4), (0, 8.2)], [STEEL] * 3 + ['#FFFBD0'] * 3, turned(y=-90), 14)
        p.box((197, s * 48, 70), (6, 16, 22), 1.1, ('#D8372C', 'plastic'))
        p.box((34, s * 72.4, 92), (20, 4, 5), 1, STEEL)
        p.tube([(s * 186, -73, 40), (s * 201, -62, 40), (s * 205, 0, 40), (s * 201, 62, 40), (s * 186, 73, 40)], 6.4, STEEL, 8)
    p.box((-200, 0, 66), (6, 46, 22), 1.1, '#969DA3')
    for k in range(5):
        p.box((-203.4, (k - 2) * 8.4, 66), (2, 3, 17), 0, tyre)


def wall_clock(p):
    """Pom's face on the wall behind the shelf. The dial is on his hat, and his bow tie holds the pendulum."""
    c = pom()
    at = SHELF @ spot((92.5, 158, 1706))
    old_print(p, SHELF, lambda q: abs(q.y - 128.6) < .3 and ((q.x - 92.5) / 42) ** 2 + ((q.z - 1833.4) / 36) ** 2 < 1)
    stand(p, at)

    def relief(r, tall, high, paint, z=0, back=20):             # half an egg on a rim that goes back towards the wall
        line = [(0, -back), (r, -back)] + [(r * cos(a * pi / 180), high * sin(a * pi / 180)) for a in range(0, 90, 18)] + [(0, high)]
        p.turn((0, 0, z), line, paint, FRONT, 36, (1, tall / r))
    relief(82, 78, 38, c['skin'])
    dome(p, (0, -20, -28), 55, 34, 25, c['white'], n=22, rows=4)
    smile = curve([(-45, -31, -10), (-28, -42.5, -30), (0, -46.4, -39), (28, -42.5, -30), (45, -31, -10)], 3)
    p.tube(smile, [2.6 + 3 * sin(pi * k / 12) for k in range(13)], c['red'], 6)
    dome(p, (0, -46, 2), 16, 16, 16, c['red'], n=18, rows=4, back=20)
    for s in (-1, 1):
        dome(p, (s * 58, -22, -16), 15, 15, 7, c['cheek'], (s * 36, -60, -8), 14, 2)
        dome(p, (s * 26, -32, 28), 18, 22, 13, c['white'], (s * 4, -30, 5), 18, 4, 30)
        dome(p, (s * 24, -42.6, 25), 7, 10, 4, c['black'], n=12, rows=2)
        for x, z, r in ((86, 6, 31), (82, 42, 23), (80, -30, 24), (114, 20, 23)):
            dome(p, (s * x, 2, z), r, r, r * .8, c['curls'], n=16, rows=4, back=40, closed=True)
        p.tube([(s * 8, -20, -92), (s * 26, -22, -90), (s * 50, -22, -88), (s * 66, -20, -88)], [8, 17, 25, 22], c['suit'], 12, .5, (0, 0, 1))
        for x, z in ((34, -80), (50, -97)):
            dome(p, (s * x, -31.6, z), 5, 5, 3, c['hat'], n=8, rows=2)
    p.ball((0, -24, -92), (12, 11, 13), c['suit'], 10)
    # The hat: a round one with a rolled brim, tall enough for the dial.
    relief(70, 84, 24, c['hat'], 112, 18)
    p.tube(curve([(-78, -10, 60), (-48, -28, 58), (0, -36, 57), (48, -28, 58), (78, -10, 60)], 3), 9, c['hat'], 9)
    p.ball((0, 0, 202), 16, c['red'], 14)
    p.turn((0, -8, 127.4), [(48, -4), (49, 16), (47.5, 22), (44, 24), (41.4, 23), (40.4, 20.6)], STEEL, FRONT, 32, (1, .86))
    p.tube([(0, -26, -100), (0, -29, -132)], 3, STEEL, 6, caps=False)
    p.turn((0, -27, -146), [(0, -4), (17, -4), (21, -1), (21, 2), (17, 5), (0, 6.6)], c['red'], FRONT, 18)


TOYS = (basketball, football, radio, books, torch, walkie_talkie, baseball, phone, detector, monster, cat, jet, doll, mouse, shoe_box, car, wall_clock)


@draw('barts-room/bookshelf')
def bookshelf(p: Prop):
    """A blue bookcase full of books and toys."""
    for thing in (case, *TOYS):
        stand(p, SHELF)
        thing(p)


@draw('barts-room/clock mount')
def clock_mount(p: Prop):
    """The bracket that holds the wall clock."""
    p.box(p.mid, p.size, 4, 0)
