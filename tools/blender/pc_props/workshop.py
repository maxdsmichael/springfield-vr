"""The work corner of the garage: the bench with its vice and tools, the pegboard, the hose on its tap, a lead on its hook,
tins of paint, and the spice rack that somebody made there."""
from math import ceil, copysign, cos, floor, hypot, pi, radians, sin, sqrt, tan, tau

import bmesh
from mathutils import Matrix, Vector

from . import draw
from .kit import Prop, X, Y, arc, curve, oblong, soft, turned

FRONT = turned(x=90)                       # a plate drawn flat stands up and looks at -y
EAST = turned(x=90, z=90)                  # ... and at +x


# ---------- wood, nails and paper ----------

def edge(corners, k, r, steps=2, lay=2.0):
    """A closed line around straight sides, anticlockwise, moved k inwards, with corners of radius r. One more point lies on
    both sides of a corner, so that the sides stay flat in the light."""
    q, n = [Vector(c) for c in corners], len(corners)
    moved, out = [], []
    for i in range(n):
        a, b = (q[i] - q[i - 1]).normalized(), (q[(i + 1) % n] - q[i]).normalized()
        a, b = Vector((-a.y, a.x)), Vector((-b.y, b.x))
        moved.append(q[i] + (a + b) * (k / (1 + a.dot(b))))
    for i in range(n):
        c, a, b = moved[i], moved[i - 1] - moved[i], moved[(i + 1) % n] - moved[i]
        back = max(r - k, .2) / tan(a.angle(b) / 2)
        ends = [d.normalized() * min(back, d.length * .4) for d in (a, b)]
        beside = [d.normalized() * min(back + lay, d.length * .45) for d in (a, b)]
        one, two = c + ends[0], c + ends[1]
        out += [c + beside[0], *[one.lerp(c, s / steps).lerp(c.lerp(two, s / steps), s / steps) for s in range(steps + 1)], c + beside[1]]
    return out


def skin(bm, rings, caps=True):
    """Faces between rings of points, each anticlockwise from above, going up. Answers the rings as corners of the mesh."""
    rows = [[bm.verts.new(q) for q in ring] for ring in rings]
    for a, b in zip(rows, rows[1:]):
        for i in range(len(a)):
            bm.faces.new((a[i - 1], a[i], b[i], b[i - 1]))
    if caps:
        bm.faces.new(rows[0][::-1])
        bm.faces.new(rows[-1])
    return rows


def board(p, at, corners, thick, paint, turn=None, r=2.5, corner=3.0, ends=None, steps=2, bend=2):
    """A sawn board with eased edges, lying flat around `at`. corners: its outline, or (length, width). ends: another paint
    for its sawn ends, the sides across x."""
    if len(corners) == 2:
        a, b = corners[0] / 2, corners[1] / 2
        corners = [(-a, -b), (a, -b), (a, b), (-a, b)]
    half = [(thick / 2 - r + r * sin(a), r - r * cos(a)) for a in (pi / 2 * i / steps for i in range(steps + 1))] + [(thick / 2, r + 1.6)]
    bm = bmesh.new()
    skin(bm, [[(*q, z) for q in edge(corners, k, corner, bend)] for z, k in [(-z, k) for z, k in reversed(half)] + half])
    p.add(bm, at, paint, turn, ends and (lambda f: ends if abs(f.normal.x) > .9 else paint))


def nail(p, at, paint, turn=None, r=5.0, out=0.0):
    """The flat head of a nail, `out` above the wood."""
    p.turn(at, [(r * .4, -2), (r * .4, out), (r * .9, out), (r, out + r * .1), (r, out + r * .24), (r * .88, out + r * .38), (r * .45, out + r * .44), (0, out + r * .46)],
           paint, turn, 14)


def on(at, turn):
    """Where a point of a turned board lies: a function of its own x, y and z."""
    return lambda x, y, z: Vector(at) + turn @ Vector((x, y, z))


def inset(line, k):
    """A closed line, anticlockwise, with every side moved k inwards."""
    out = []
    for a, q, b in zip(line[-1:] + line[:-1], line, line[1:] + line[:1]):
        a, q, b = Vector(a), Vector(q), Vector(b)
        c, d = (q - a).normalized(), (b - q).normalized()
        c, d = Vector((-c.y, c.x)), Vector((-d.y, d.x))
        out.append(q + (c + d) * (k / max(1 + c.dot(d), .4)))
    return out


def label(p, line, r, up, paint, turn=None, ease=.4, n=48):
    """Paper or paint on an upright tin of radius r around the z axis. line: its outline as (way around, height), anticlockwise,
    with the middle at -y. up: how thick it lies there. n: how many sides the tin has."""
    bm, levels = bmesh.new(), [(0, -.4), (0, up - ease), (ease * .35, up - ease * .35), (ease, up), (ease * 1.8, up)]
    rows = skin(bm, [[(*q, z) for q in inset(line, k)] for k, z in (levels if ease > .3 else levels[:2] + levels[3:])], caps=False)
    bmesh.ops.triangle_fill(bm, edges=[bm.edges.get((rows[-1][i - 1], v)) for i, v in enumerate(rows[-1])], use_dissolve=False, use_beauty=True)
    step = tau * r / n                     # flat pieces that bend where the tin does
    for k in range(ceil(min(x for x, _ in line) / step), floor(max(x for x, _ in line) / step) + 1):
        bmesh.ops.bisect_plane(bm, geom=[*bm.verts, *bm.edges, *bm.faces], plane_co=(k * step, 0, 0), plane_no=(1, 0, 0), dist=1e-4)
    for v in bm.verts:
        x, y, z = v.co
        v.co = (sin(x / r) * (r + z), -cos(x / r) * (r + z), y)
    p.add(bm, (0, 0, 0), paint, turn)


# ---------- the spice rack ----------

@draw('crooked_rack')
def crooked_rack(p: Prop):
    """A spice rack by somebody who does not measure: no shelf is level, the ends are sawn by eye, the top was cut too short
    and pieced out with an offcut, a nail split it, and another was hit until it bent."""
    pine, dark, rail, zinc = '#D29052', '#AB6537', '#AF6A39', '#8794A6'
    board(p, (0, 0, 12), [(-68.5, -213), (68.5, -208), (67, 210), (-68.5, 213)], 24, pine, r=3)

    # The two sides lean apart. The right one is too long, and it was sawn off at a slant.
    low, high = turned(x=94.8), turned(x=86.45)
    left, right = on((0, -184, 150.5), low), on((0, 186, 176.5), high)
    board(p, left(0, 0, 0), [(-67, -138.5), (67, -138.5), (67, 138.5), (-67, 136)], 26, dark, low, r=3)
    board(p, right(0, 0, 0), [(-67, -164.5), (67, -164.5), (67, 165), (-67, 156)], 26, dark, high, r=3)
    shelf = turned(x=5.96)
    board(p, (0, 0, 144), [(-61, -194), (61, -194), (58, 194), (-61, 194)], 22, pine, shelf, r=3)
    for x in (-36, 34):
        nail(p, left(x, -26 + x * .05, 13), zinc, low, out=0 if x < 0 else 4)
        nail(p, right(x, -14 - x * .06, -13), zinc, high @ turned(x=180))

    top = turned(x=-6.875)
    lid = on((0, 0, 275), top)
    split = [(19.4, -231), (23.4, -231), (23, -214), (21.8, -196), (22.4, -176), (21.2, -146), (20.8, -176), (20.4, -196), (20, -214)]
    p.cut(lambda q: board(q, lid(0, 0, 0), [(-74, -227), (74, -224), (74, 178), (-74, 178)], 23, pine, top, r=3),
          lambda q: q.slab(lid(0, 0, 0), split, 30, 0, dark, top))
    board(p, lid(1.5, 216.6, 1.4), [(-73, -10.4), (72, -10.4), (71, 9.4), (-73, 10.4)], 23, pine, top @ turned(z=-.6), r=3)
    for x, y in ((21.6, -199), (-42, -201)):
        nail(p, lid(x, y, 11.5), zinc, top)
    for x in (-40, 38):
        nail(p, lid(x, 227, 2), zinc, top @ turned(x=-90))
    p.tube(curve([lid(-48, 120, 4), lid(-48, 120, 19), (-48, 121.4, 286), (-48, 126, 291.8), (-48, 131, 294.4)], 4), 2.2, zinc, 10)
    nail(p, (-48, 131, 294.4), zinc, turned(x=-63), out=-.4)

    # A rail along the front, so that the jars do not walk off.
    lie = turned(x=-3.2) @ turned(x=90, z=-90)
    front = on((-70.6, 0, 58), lie)
    board(p, front(0, 0, 0), [(-184, -12), (182, -12.6), (184, 11), (-181, 12)], 10, rail, lie, r=2.4)
    for x in (-173, 174):
        nail(p, front(x, .5, 5), zinc, lie, 4.2)
    for y in (-183, 185):
        nail(p, (-67, y, 114), zinc, turned(y=-90), 5.6)

    # Cheap wood has knots.
    for where, look, size in ((lid(-20, -72, 11.5), top, 9), (lid(34, 62, 11.5), top, 6.5), (right(24, 62, -13), high @ turned(x=180), 7), (left(-22, 40, 13), low, 8)):
        p.turn(where, [(size, -.4), (size * .9, .3), (size * .56, .3), (size * .46, .6), (0, .6)], [rail, rail, dark, dark], look, 24, (1, 1.45))


# ---------- paint ----------

@draw('paint_tin')
def paint_tin(p: Prop):
    """A tin as the can maker rolls it: a double seam at the foot, a ring with a channel for the lid, riveted ears and a wire
    bail with a moulded grip. The label is printed as if the paint ran down over it, with a brush on two sides."""
    teal, cream, pink, zinc, wire, black, n = '#32918A', '#FFF0C2', '#DE8AA3', '#D6DEE1', '#8794A6', '#302532', 48
    small = max(a * b for a, b in zip(p.size, p.scale)) < 150       # a sample tin: the same drawing with fewer sides
    n, rim, fine = (22, 32, 1) if small else (n, n, 2)
    p.turn((0, 0, 0), soft([(0, 5), (2, 5), (78, 5), (81, 0), (90, 0), (90, 11.4), (82.6, 14.6)], [0, 0, 2, 2, 3.6, 3, 0], fine), zinc, n=rim)
    p.turn((0, 0, 0), [(85, 13.4), (85, 15), (85, 197), (85, 198.6)], teal, n=n)
    p.turn((0, 0, 0), soft([(82.6, 197), (90, 200), (90, 211.8), (83.4, 212.2), (81.4, 205.8), (78.6, 205.8)], [0, 2.4, 3.6, 1.6, 1.6, 0], fine), zinc, n=rim)
    p.turn((0, 0, 0), soft([(78.8, 205.6), (78.4, 213.8), (71.6, 214), (69.6, 210), (45, 210), (43, 211.6), (0, 211.6)], [0, 2.6, 2.6, 2, 1.4, 1.4, 0], fine), cream, n=rim)
    p.turn((0, 0, 0), [(84.8, 45), (86, 45), (86.3, 45.4), (86.3, 47), (86.3, 135), (86.3, 136.6), (86, 137), (84.8, 137)], cream, n=n)
    for z in () if small else (50, 130):
        p.turn((0, 0, 0), [(86.1, z - 1.2), (86.6, z - .9), (86.6, z + .9), (86.1, z + 1.2)], teal, n=n)
    p.box((0, 85, 30), (7, 1.4, 30), .5, teal)                     # the seam of the sheet

    # The paint: round drops of many lengths with round gaps between them, all the way around.
    drops = [(9, 126), (12, 113), (8, 131), (12, 125), (9, 130), (12, 117), (8, 128), (11, 108), (9, 131), (12, 126), (8, 132), (11, 118), (9, 129)]
    gaps = [(6.5, 148), (7.5, 151), (6, 146), (7, 150), (6.5, 152), (7, 147), (6, 150), (7.5, 148), (6.5, 151), (7, 149), (6, 147), (7, 151), (6.5, 149)]
    half = pi * 85
    k, line, x = half / sum(w for w, _ in drops + gaps), [(-half, 148)], -half
    for (gap, high), (wide, low) in zip(gaps, drops):
        gap, wide = gap * k, wide * k
        line += [q for q in arc((x + gap, high - gap), gap, 180, 0, 4 if small else 6) if q[0] > 1 - half]
        line += arc((x + 2 * gap + wide, low + wide), wide, 180, 360, 4 if small else 7)
        x += 2 * (gap + wide)
    label(p, line + [(half, 148), (half, 197), (-half, 197)], 85, 2.8, pink, ease=.3 if small else 1.2, n=n)

    # A brush, printed on the paper.
    lean = Matrix.Rotation(radians(-34), 2)
    parts = [(soft([(-13, -27), (13.6, -23.6), (12, -4), (-12, -4)], [5, 5, 0, 0], fine + 1, closed=True), pink, .5),
             (soft([(-12.6, -4.6), (12.6, -4.6), (12.6, 5), (-12.6, 5)], 1.2, fine, closed=True), wire, .7),
             (soft([(-10, 4.4), (10, 4.4), (4.6, 14), (7, 32), (3.4, 41), (-3.4, 41), (-7, 32), (-4.6, 14)], [2, 2, 6, 8, 3, 3, 8, 6], fine, closed=True), teal, .5)]
    for side in (-90, 90):
        for outline, paint, up in parts:
            label(p, [(lean @ Vector(q)) + Vector((-4, 85)) for q in outline], 86.2, up, paint, turned(z=side), .2, n)

    for side in (-1, 1):
        look = turned(x=90 * -side)
        p.turn((0, side * 85, 167), [(14.5, -2), (14.5, 2.6), (13.6, 4), (12, 4.6), (9.4, 4.6), (8.2, 5.6), (4.6, 6), (4.4, 8.2)], wire, look, 14 if small else 24)
        p.turn((0, side * 85, 167), [(4.4, 10), (7.2, 10), (7.6, 10.5), (6.8, 11.4), (4, 11.9), (0, 12)], wire, look, 9 if small else 16)
        if not small:
            p.tube([(cos(a) * 7, side * 93, 167 + sin(a) * 7) for a in (tau * i / 16 for i in range(16))], 2.6, wire, 8, closed=True, ref=(0, 1, 0))
    p.tube(soft([(4.6, -93, 161.4), (77, -93, 77), (99, -58, 58), (99, 58, 58), (77, 93, 77), (4.6, 93, 161.4)], [0, 26, 22, 22, 26, 0], 3 if small else 5), 2.6, wire, 7 if small else 10, ref=(0, 1, 0))
    ribs = [q for y in range(-40, 41, 16) for q in ((8.1, y - 1.6), (8.1, y + 1.6), (9, y + 4), (9, y + 12))][:-2]
    p.turn((99, 0, 58), [(2.4, -49.4), (5.6, -49.4), (7.4, -48.6), (8.4, -46.6), *ribs, (8.4, 46.6), (7.4, 48.6), (5.6, 49.4), (2.4, 49.4)], black, Y, 11 if small else 18)


# ---------- the extension lead ----------

def boot(p, at, paint, turn=None, tall=22.0):
    """The ribbed sleeve that keeps a cord from breaking where it goes into a plug. It gets thinner upwards."""
    line, step = [(7, 0)], tall / 4
    for k in range(4):
        wide = 12.8 - k * .55
        line += [(wide - .4, k * step), (wide, k * step + .5), (wide, k * step + step * .5), (wide - .4, k * step + step * .6), (wide - 1.5, k * step + step * .66), (wide - 1.5, (k + 1) * step)]
    p.turn(at, line[:-1] + [(8.6, tall)], paint, turn, 20)


@draw('extension_lead')
def extension_lead(p: Prop):
    """A heavy orange cord, wound from the elbow to the hand, on a moulded hook: a plate on the wall, a sloping saddle that
    the turns lie on, and a shield in front of them. The socket hangs from the saddle, the plug from the last turn."""
    cord, yellow, black, steel = '#EB702A', '#F6B537', '#302532', '#D6DEE1'
    p.stand(turn=turned(z=-90))            # drawn as if it looked at -y, with the wall at y = 90

    def wound(t):
        """The cord t turns after it left the saddle: down on the left, up on the right, each turn smaller and nearer the wall."""
        a = tau * t
        free = sin(a / 2) ** 2             # on the saddle it has to lie, below it may sway
        wide, tall = 227 - 16 * max(0, t - .8), 246 - 14 * t + 5 * free * sin(4.1 * t + 2)
        return Vector((-(wide + 4 * free * sin(5.3 * t)) * sin(a) + 3 * free, 36 + (21 * t - 33) * (1 - .3 * free), tall * cos(a)))
    path = [wound(3.28 * i / 184) for i in range(185)]
    tail = curve([path[-2], path[-1], (-184, 66, -90), (-177, 66, -170), (-184, 66, -250), (-216, 66, -318), (-238, 66, -366), (-240, 66, -412)], 5)
    drop = curve([(66, -2, 158), (65, -2, 176), (58, -1, 208), (36, 2, 239), path[0], path[1]], 5)
    p.tube(drop[:-5] + path + tail[6:], 9, cord, 14, ref=(0, 1, 0))

    # The hook. The turns get smaller to the wall, so the saddle slopes, and it is round for them.
    board(p, (0, 86, 219), (65, 88), 8, yellow, FRONT, r=2.4, corner=12, bend=4)
    board(p, (0, -10, 220), (65, 86), 8, yellow, FRONT, r=2.8, corner=16, bend=5)
    rows = []
    for y in (85, 77, 70, 60, 40, 20, 0, -8):
        z = 237 - .667 * min(y, 74)
        bow = lambda u: z - u * u / 380 - max(0, abs(u) - 24) ** 2 / 22
        rows.append([(u, y, bow(u) - 6.5) for u in (-29, -16, 0, 16, 29)] + [(32, y, bow(32) - 4.5), (32.4, y, bow(32) - 1.5)]
                    + [(u, y, bow(u)) for u in (31, 28, 24, 12, 0, -12, -24, -28, -31)] + [(-32.4, y, bow(32) - 1.5), (-32, y, bow(32) - 4.5)])
    p.loft(rows, yellow, caps=False)
    p.slab((0, 0, 0), soft([(-8, 196), (20, 188), (66, 178.6), (84, 178), (84, 184), (-8, 233)], [0, 30, 10, 0, 0, 0], 4, closed=True), 8, 1.8, yellow, EAST)
    for z in (252, 188):
        for u in ((0,) if z > 200 else (-20, 20)):
            p.screw((u, 82, z), 5.4, steel, FRONT @ turned(z=30 + u))
    bolt = soft([(3, 28), (-14, -3.4), (-2.6, -3.4), (-6.4, -28), (14, 5.6), (2.6, 5.6), (10.6, 28)], 1, 2, closed=True)
    p.slab((0, -14, 220), bolt, 2.8, .7, black, FRONT)

    # The plug, with ridges for the thumb.
    p.stack((-240, 66, 0), [(-468, 37, 40, 9), (-446, 39, 42, 10), (-432, 34, 36, 11), (-420, 26, 27, 12), (-414, 22, 23, 11)], black, 2.4)
    boot(p, (-240, 66, -415), black)
    for side in (-1, 1):
        for z in (-459, -453, -447):
            p.box((-240, 66 + side * 20.8, z), (21, 2.4, 2.6), .8, black)
        p.slab((-240 + side * 8.6, 66, -474), soft([(-4.6, -9.4), (4.6, -9.4), (4.6, 8), (-4.6, 8)], [2.6, 2.6, 0, 0], 3, closed=True), 3, .5, steel, EAST, holes=[[(x, y - 4.6) for x, y in oblong(3, 3, 1.5, 3)]])

    # The socket.
    def body(q):
        q.stack((66, -2, 0), [(100, 33, 31, 11), (128, 35, 33, 12), (142, 30, 28, 12), (152, 24, 23, 11), (157, 21, 21, 10)], black, 2.4)

    def slots(q):
        for u in (-7, 7):
            q.box((66 + u, 0, 100), (2.6, 8.4, 24), 0, black)
        q.turn((66, -10, 88), [(0, 0), (2.7, 0), (2.7, 24), (0, 24)], black, n=12)
    p.cut(body, slots, .4)
    boot(p, (66, -2, 156), black)
    for z in (107, 113, 119):
        p.tube([(66 + x, -2 + y, z) for x, y in oblong(35, 33, 11.6, 3)], 1.3, black, 6, closed=True, ref=(0, 0, 1))


# ---------- the garden hose ----------

BRASS = ('#D9AE52', 'brass')


def ribbed(rows, count, n=6):
    """Rings for skin(): a round nut with grooves for the fingers. rows: (height, radius, how deep the grooves are there)."""
    turn = [tau * i / (count * n) for i in range(count * n)]
    return [[(cos(a) * r, sin(a) * r, z) for a in turn for r in [wide - deep * (.5 + .5 * cos(a * count)) ** 2]] for z, wide, deep in rows]


@draw('garage/garden hose')
def garden_hose(p: Prop):
    """A bib tap on its pipe, with a saddle of bent plate over it that carries the hose: three turns, a tail, and a brass
    nozzle that you twist open. garden_hose.gd hides the turns one by one and draws the tail and the lead to the tap itself,
    from the middle lines of the old hose. So the turns keep their plain green, their thickness and their place at the top."""
    zinc, light, dark, green, grip = '#969DA3', '#B6BBC2', '#43464C', '#188126', '#8A9197'
    p.stand(turn=turned(z=-90))            # drawn as if it looked at -y, with the wall at y = 156
    mid, thick = 76, 22.5

    # Each turn hangs a little in its own way.
    for name, lane, wide, tall, lean, drift in (('1', -36, 198, 303, 9, 3), ('2', 12.6, 194, 306, 4, -4), ('3', 61.2, 200, 299, -3, 1)):
        p.moving = 'hose loop ' + name
        path = []
        for i in range(64):
            a = tau * i / 64
            free = sin(a / 2) ** 2
            path.append((mid + wide * sin(a) + drift * free, lane + lean * free + 2.5 * free * sin(2 * a + lane), 772.7 - 303 + 303 * cos(a) + (303 - tall) * free * 2))
        p.tube(path, thick, green, 18, ref=(0, 1, 0), closed=True)
    # The nozzle lies on the line along which garden_hose.gd lets it spray.
    back, tip = Vector((-208.9, -10.4, 38.3)), Vector((-296, -152, 20))
    way = (tip - back).normalized()
    p.moving = 'hose tail'
    p.tube(curve([(mid, 61.4, 772.5), (105, 63, 771.4), (174, 76, 735), (216, 86, 689), (252, 94, 628), (280, 100, 556), (294, 105, 477), (296, 107, 394), (288, 107, 314),
                  (265, 107, 235), (208, 106, 153), (128, 104, 90), (28, 90, 50), (-72, 66, 34), (-148, 42, 36), back - way * 16, back + way * 12], 4), thick, green, 18, ref=(0, 1, 0))
    p.moving = 'hose nozzle'
    look = way.to_track_quat('Z', 'Y').to_matrix()
    p.turn(back, [(21, -6), (25.6, -6), (27, -4.6), (27, .6), (25.6, 2), (25.6, 3.4), (27, 4.8), (27, 9), (24, 11)], BRASS, look, 32)
    nut = [(9, 23, 0), (9.6, 29, 0), (11.4, 31.2, 0), (15, 32.4, 2.6), (34, 32.4, 2.6), (37.6, 31.2, 0), (39.4, 29, 0), (40, 23, 0)]
    twist = [(53, 23, 0), (53.6, 26, 0), (55.4, 27.8, 0), (59, 28.4, 2), (97, 26.4, 2), (100.6, 25, 0), (102.4, 23.4, 0), (103, 20, 0)]
    for rows, count in ((nut, 12), (twist, 14)):
        bm = bmesh.new()
        skin(bm, ribbed(rows, count), caps=False)
        p.add(bm, back, BRASS, look)
    p.turn(back, [(23, 39.6), (27, 39.6), (27.8, 40.6), (27.8, 42.4), (27, 43.4), (23, 43.4)], dark, look, 32)
    p.turn(back, [(23, 43), (27.4, 43), (28.8, 44.4), (28.8, 48.6), (27.4, 50), (25, 50.6), (24.4, 54)], BRASS, look, 32)
    p.turn(back, [(20, 102), (22.4, 102.6), (22.6, 105), (20.6, 128), (20.8, 130), (22.8, 131.4), (23.4, 133.6), (22.8, 136), (20.6, 137.4), (20.2, 140), (20.8, 153), (22.4, 158), (22.8, 161.6),
                  (22, 165), (19.8, 167), (17.4, 167.2), (15.4, 166), (14.2, 163), (12.6, 149)], BRASS, look, 32)
    p.turn(back, [(13.4, 151), (4, 151), (0, 151)], dark, look, 24)
    p.turn(back, [(4.6, 148), (4.6, 157), (3.8, 160), (1.8, 162.4), (0, 162.8)], BRASS, look, 16)

    # A plate on the wall, the pipe out of it, and the saddle: rolled to the curve of the hose, with its front turned up.
    p.moving = ''
    board(p, (mid, 153, 742), (74, 88), 6, light, FRONT, r=1.8, corner=12, bend=4)
    line = [(152, 747.6, 0, 37, 1), (100, 747.6, 0, 37, 1), (-46, 747.6, 0, 37, 1)]
    line += [(-46 - 16 * sin(radians(a)), 763.6 - 16 * cos(radians(a)), a, 37 - a * .02, 1 - a / 150) for a in (18, 36, 54, 72, 86)]
    line += [(-62.6, 770, 90, 34.6, .4), (-62.6, 775, 90, 31.8, .4), (-62.6, 779, 90, 27, .4), (-62.6, 781.6, 90, 20, .4), (-62.6, 782.4, 90, 14, .4)]
    rows = []
    for y, z, lean, wide, arch in reversed(line):
        out = Vector((0, sin(radians(lean)), cos(radians(lean))))
        def spot(x, up):
            hang = (107 - sqrt(107 ** 2 - x * x) + max(0, abs(x) - 30) ** 2 / 14) * arch      # its long edges are rolled down
            return Vector((mid + x, y, z)) + out * (up - hang)
        inner = [wide * k for k in (-.97, -.9, -.8, -.6, -.3, 0, .3, .6, .8, .9, .97)]
        rows.append([spot(x, -2.2) for x in inner] + [spot(wide, -1.3), spot(wide, 1.3)] + [spot(x, 2.2) for x in reversed(inner)] + [spot(-wide, 1.3), spot(-wide, -1.3)])
    p.loft(rows, light)
    for x in (-27, 27):
        p.slab((mid + x, 0, 0), soft([(152, 706), (152, 744), (30, 744), (30, 741), (110, 726)], [0, 0, 1, 1, 60], 5, closed=True), 4, 1, light, EAST)
    for x, z in ((-27, 775), (27, 775)):
        p.turn((mid + x, 150.6, z), [(6.6, 0), (6.6, 4), (5.4, 5.4), (0, 5.8)], zinc, FRONT, 6)
    p.tube([(mid, 154, 716), (mid, -64, 716)], 13.6, zinc, 24, ref=(1, 0, 0))
    p.turn((mid, 150.4, 716), [(0, -5.4), (25, -5.4), (25, 1.6), (23.4, 3.4), (18, 5), (16.6, 9), (13, 9.4)], light, FRONT, 32)
    p.turn((mid, -20, 716), [(13, -9), (16, -9), (17, -8), (17, 8), (16, 9), (13, 9)], light, Y, 28)      # a clamp holds the saddle on the pipe
    p.box((mid, -20, 738), (12, 14, 16), 1.4, light)

    # The tap: one casting, a hexagon to screw it on the pipe, the bonnet with its nuts, and the coupling of the hose.
    pivot = -96.2
    hexagon = lambda wide: soft([(wide / sqrt(3) * cos(tau * k / 6), wide / sqrt(3) * sin(tau * k / 6)) for k in range(6)], 2, 2, closed=True)
    p.slab((mid, -68, 716), hexagon(39), 13, 1.6, zinc, Y)

    def casting(q):
        q.ball((mid, pivot, 716), (19.6, 20, 19), zinc, 24)
        q.tube([(mid, -70, 716), (mid, pivot, 716)], 16.4, zinc, 24, ref=(1, 0, 0))
        q.tube([(mid, pivot, 716), (mid, pivot, 739)], [16, 13.4], zinc, 24)
        q.tube(curve([(mid, pivot, 716), (mid, -105, 711), (mid, -112.6, 703), (mid, -115, 692), (mid, -115, 688)], 4), 15.6, zinc, 24)
    p.melt(casting, zinc, 1.5, 8, 2000)
    p.slab((mid, pivot, 744), hexagon(33), 11, 1.5, zinc)
    p.turn((mid, pivot, 749), [(11.6, -.6), (12.4, .4), (12.4, 7), (11.2, 9), (7.4, 10.6), (4.8, 11), (4.8, 20), (0, 20)], light, None, 24)
    bm = bmesh.new()
    skin(bm, ribbed([(682, 22, 0), (681.4, 23, 0), (681.4, 25, 0), (682.6, 26, 0), (685.6, 26.4, 2), (699, 26.4, 2), (702, 25.6, 0), (703.8, 23, 0), (704.6, 10, 0)], 14), caps=False)
    p.add(bm, (mid, -115, 0), BRASS)
    p.turn((mid, -115, 0), [(2, 694), (22.4, 694), (22.4, 682.4)], dark, None, 28)

    # The handle turns about its middle.
    p.moving = 'moving hose tap'
    half = [(0, 9.6, 6.4), (8, 8, 6), (15, 7, 5.6), (24, 7.8, 5.6), (35, 10, 5.8), (45, 11, 5.6), (51, 9.6, 5), (55, 6.4, 3.6), (56.8, 2.6, 1.6)]
    p.loft([[(mid + x, pivot + a, 781 + b) for a, b in arc((0, 0), 1, 0, 360 - 22.5, 15) for a, b in [(a * wide, b * tall)]]
            for x, wide, tall in [(-x, w, h) for x, w, h in reversed(half[1:])] + half], grip)
    p.turn((mid, pivot, 0), [(4.6, 765.8), (9.4, 765.8), (10.6, 767), (10.6, 772), (9.6, 774), (9.2, 780), (9.2, 786), (8.4, 788), (6.4, 788.8), (0, 788.8)], zinc, None, 24)
    p.screw((mid, pivot, 788.6), 4.4, grip, slot=False)


# ---------- the pegboard ----------

def drilled(p, low, high, xs, ys, r, paint, turn, at=(0, 0, 0), deep=8.0, n=16):
    """A board with rows of holes, its front in the plane through `at`. low, high: two of its corners. xs, ys: where the holes
    are, r: how wide. One looks through them, so put something dark behind it."""
    bm, rim = bmesh.new(), 6
    middles = lambda a, b, q: [a + rim] + [(i + j) / 2 for i, j in zip(q, q[1:])] + [b - rim]
    grid = [[bm.verts.new((x, y, 0)) for x in middles(low[0], high[0], xs)] for y in middles(low[1], high[1], ys)]
    for j, y in enumerate(ys):
        for i, x in enumerate(xs):
            corners = [grid[j + 1][i + 1], grid[j + 1][i], grid[j][i], grid[j][i + 1]]
            rings = [[bm.verts.new((x + k * cos(tau * s / n), y + k * sin(tau * s / n), z)) for s in range(n)] for k, z in ((r + .9, 0), (r, -.9), (r, -deep))]
            for k in range(4):
                bm.faces.new((corners[k], corners[k - 3], rings[0][(k + 1) * n // 4 % n]))
                for s in range(k * n // 4, (k + 1) * n // 4):
                    bm.faces.new((corners[k], rings[0][(s + 1) % n], rings[0][s]))
            for a, b in zip(rings, rings[1:]):
                for s in range(n):
                    bm.faces.new((a[s - 1], a[s], b[s], b[s - 1]))
    # Its edge goes around the outer points of the grid. A corner has the same point four times, once for each step around it.
    line = []
    for start, side in ((270, grid[0]), (0, [row[-1] for row in grid]), (90, grid[-1][::-1]), (180, [row[0] for row in grid[::-1]])):
        line += [(v, start) for v in side] + [(side[-1], start + 30), (side[-1], start + 60)]
    last = [v for v, _ in line]
    for k, z in ((4.2, 0), (5.4, -.5), (6, -1.8), (6, 1 - deep), (5, -deep), (.1, -deep)):
        ring = [bm.verts.new(v.co * Vector((1, 1, 0)) + Vector((k * cos(radians(a)), k * sin(radians(a)), z))) for v, a in line]
        for i in range(len(line)):
            bm.faces.new(list(dict.fromkeys((last[i - 1], ring[i - 1], ring[i], last[i]))))
        last = ring
    p.add(bm, at, paint, turn)


def rod(p, path, r, paint, n=None, ref=(1, 0, 0)):
    """A bent rod whose far end is round."""
    path = [Vector(q) for q in path]
    way = (path[-1] - path[-2]).normalized()
    ends = [(cos(radians(a)), sin(radians(a))) for a in (0, 30, 58, 80)]
    p.tube(path[:-1] + [path[-1] - way * r * (1 - s) for _, s in ends], [r] * (len(path) - 1) + [r * c for c, _ in ends], paint, n, ref=ref)


def egg(wide, tall, e, n=28):
    """An oval. e = 1 is round, a smaller e gives it flatter sides."""
    return [(copysign(abs(cos(a)) ** e, cos(a)) * wide, copysign(abs(sin(a)) ** e, sin(a)) * tall) for a in (tau * i / n for i in range(n))]


@draw('garage/pegboard')
def pegboard(p: Prop):
    """A sheet of hardboard, screwed on battens so that there is room for the hooks behind it. The hammer lies with its head
    on two of the hooks, and the level lies on the other two, so the hooks keep the height of their upper side."""
    sheet, dark, zinc, wood, steel = ('#704A2E', 'hardboard'), '#2A0D08', '#969DA3', '#AB7D4F', '#65696F'
    p.moving = ''
    drilled(p, (-600, 0), (600, 752), (-543, -427, -302, -194, -82, 38, 153, 273, 395, 515), (79, 152.5, 226, 299, 372, 445.5, 519, 592, 665.5), 11, sheet, FRONT, (0, 19, 0))
    p.box((0, 28.4, 376), (1180, 2, 736), 0, ('#1C1815', 'hardboard'))
    for x in (-576, 576):
        p.box((x, 34, 376), (38, 14, 742), 1.5, dark)
    for z in (24, 728):
        p.box((0, 34, z), (1114, 14, 38), 1.5, dark)
    for x, z in [(x, z) for x in (-578, -248, 213, 578) for z in (26, 726)] + [(-578, 376), (578, 376)]:
        p.turn((x, 19, z), [(9.4, -.4), (9.4, .4), (8.4, 1.5), (7, 1.7), (5.6, .8)], zinc, FRONT, 20)      # a cup washer
        p.screw((x, 18, z), 5.8, zinc, FRONT @ turned(z=x * 1.7 + z))
    for x, z, r in ((-191, 157, 17), (394.5, 663, 14)):        # the pins of the tape and the big saw are thinner than the hole they are in
        # It has a back too: an open plate is seen from one side, and the kit would pick the side at the wall.
        p.turn((x, 19, z), [(0, -.3), (r, -.3), (r, .3), (r - .5, .5), (0, .5)], zinc, FRONT, 24)
    for x, z, r, top in ((-193.5, 660.5, 9, 726.5), (-85.5, 660.5, 9, 726.5), (-300.5, 294, 7.5, 342.8), (-76.5, 294, 7.5, 342.8)):
        p.slab((x, 17.6, z + 3), oblong(36, 40, 11, 4), 3, 1, zinc, FRONT)
        p.turn((x, 16, z), [(r + 4, 0), (r + 3, .4), (r + 1, 2.4), (r - .5, 3)], zinc, FRONT, 20)
        rod(p, soft([(x, 24, z), (x, -17 - r, z), (x, -17 - r, top)], r * 1.25, 5), r, zinc, 16)

    # The hammer: a forged head with a split claw and a ground face, wedged on its handle. Each ring of the head has its upper
    # point, its lower point, half its thickness and its shape.
    p.moving = 'hammer'
    rings = [((-238.5, 658), (-236.6, 655), 9.6, .62), ((-234, 665.6), (-228, 659), 10.6, .62), ((-224.5, 676.4), (-216.5, 662.8), 10.8, .62), ((-211.5, 686.4), (-204, 666.2), 10.3, .62),
             ((-196.5, 694.2), (-190.5, 668.4), 9.6, .62), ((-182, 698.6), (-178, 669.8), 9.4, .62), ((-172, 700.4), (-170, 669.6), 9.6, .64)]
    eye = [(33.5, 664.4, 11), (27, 656.4, 12.7), (20, 651.4, 13.5), (10, 650.2, 13.8)]
    neck = [(-130 + side * x, 701.8, low, wide, .74) for side, half in ((-1, eye), (1, eye[::-1])) for x, low, wide in half]
    neck += [(-88, 700.6, 669.6, 9.6, .7), (-76.5, 700.4, 669.8, 9.6, .74), (-71.5, 701.2, 665.4, 13, .86), (-67, 703, 658, 20, .96)]
    neck += [(x, 679.5 + r, 679.5 - r, r, 1) for x, r in ((-63, 24.4), (-59.4, 25.8), (-57, 26), (-46.6, 26), (-45, 25.6))]
    rings += [((x, high), (x, low), wide, e) for x, high, low, wide, e in neck]

    def head(q):
        q.loft([[(a + (b - a) * (.5 - up / 2), y - 7, c + (d - c) * (.5 - up / 2)) for y, up in egg(wide, 1, e)] for (a, c), (b, d), wide, e in rings], steel)
    p.cut(head, lambda q: q.slab((0, -7, 680), [(-200, 0), (-247, 5.6), (-247, -5.6)], 80, 0, steel), .5)
    p.turn((0, -7, 679.5), [(25.6, -45.2), (25, -43.6), (23.4, -42.4), (21.6, -41.8), (14, -40.4), (0, -39.8)], ('#969DA3', 'steel'), X, 36)
    p.stack((-130, -7, 0), [(378, 38, 26, 12), (386, 41, 28.4, 13.6), (404, 41, 28.4, 13.6), (430, 38, 27, 13), (468, 35, 25, 12), (520, 31, 22.6, 11), (566, 28.6, 21, 10), (612, 28.6, 21, 10), (640, 30, 22, 10.6), (664, 29, 21, 10)],
            wood, 2.6)
    p.slab((-130, -7, 701.8), oblong(31, 17, 8, 5), 2.6, .8, wood)
    p.box((-130, -7, 702.6), (25, 3, 2.4), .4, steel, turned(z=6))


@draw('garage/wrench peg left', 'garage/wrench peg right', 'garage/small saw peg', 'garage/big saw peg')
def saw_peg(p: Prop):
    """A steel pin in the board, with a lip so that the tool does not slide off. The tool hangs on its upper side."""
    r, front, wall = p.hi.z, p.lo.y, p.hi.y
    p.turn((0, 0, 0), [(r + 1.4, -wall), (r + 1.4, 1.6 - wall), (r + 1, 2.6 - wall), (r, 2.8 - wall), (r, -front - 3.6), (r + 1.2, -front - 2.8), (r + 1.4, -front - 1.6), (r + 1.2, -front - .5), (r * .6, -front), (0, -front)],
           '', FRONT, 20)


@draw('garage/tape hook shank')
def tape_hook(p: Prop):
    """A bent wire. Its tip is a part of its own."""
    r, front, wall = 2.5, p.lo.y, p.hi.y
    p.turn((0, 0, 0), [(4.8, -wall), (4.8, 1.4 - wall), (4, 2.2 - wall), (2, 2.4 - wall)], '', FRONT, 16)
    rod(p, [(0, wall, 0), (0, front, 0)], r, '', 12)


@draw('garage/tape hook tip')
def tape_hook_tip(p: Prop):
    """The end of the wire, turned up."""
    rod(p, [(0, 0, p.lo.z + 1), (0, 0, p.hi.z)], 2.5, '', 12)
    p.ball((0, 0, p.lo.z + 2.5), 2.5, '', 12)


# ---------- the workbench ----------

WOOD, SAWN, DARK = '#BA5207', '#805823', '#43464C'
STEEL = ('#8A929A', 'steel')


def bolt(p, at, r, paint, turn):
    """The round head of a carriage bolt."""
    p.turn(at, [(r, -1), (r, .8), (r * .92, 2.2), (r * .62, 3.6), (0, 4.4)], paint, turn, 20)


def book(p, left, right, foot, tall, cover, bow, bands):
    """A bound book: boards around a block of pages that is a little smaller, and a round back. bands: labels and bands on
    its back, as (low, high, how much of the back they take, paint)."""
    mid, half, front, back = (left + right) / 2, (right - left) / 2 - .5, 145, 336
    out = lambda u: front + bow - bow * sqrt(max(0, 1 - (u / half) ** 2))
    spine = [(mid + u, out(u)) for u in (-half * cos(pi * i / 10) for i in range(11))]
    inner = front + bow + 2
    p.slab((0, 0, foot + tall / 2), [(mid - half, back), *spine, (mid + half, back), (mid + half - 3, back), (mid + half - 3, inner), (mid - half + 3, inner), (mid - half + 3, back)], tall, .9, cover)
    p.box((mid, (inner + back - 5) / 2, foot + tall / 2 - 1), (2 * half - 6, back - 5 - inner, tall - 9), 0, '#FFFFFF')
    for low, high, share, paint in bands:
        p.sheet([[(mid + u, out(u) - .7, z) for u in (-half * share * cos(pi * i / 8) for i in range(9))] for z in (low, high)], paint, 1.4)


def driver(p, at, foot, neck, top, grip, steel, crossed):
    """A screwdriver, point down: a handle with six flutes and a round end, a collar, and a shaft with its blade."""
    a, b = at
    look = lambda rows, wide=1.0: [[Vector((x * wide, y, z)) for x, y, z in ring] for ring in rows]
    long = top - neck
    rows = [(neck, 8, 0), (neck + .8, 11, 0), (neck + 5, 12.4, 0), (neck + 11, 11.4, 0), (neck + 17, 12.4, 0), (neck + 24, 15.2, .6), (neck + 32, 16.4, 3), (neck + long * .5, 16.6, 3.2),
            (top - 30, 16.2, 3), (top - 20, 15.8, .8), (top - 10, 14, 0), (top - 4, 10.6, 0), (top - .8, 5.4, 0), (top, 1.6, 0)]
    bm = bmesh.new()
    skin(bm, look(ribbed(rows, 6, 6), 1.22))
    p.add(bm, (a, b, 0), grip)
    if crossed:
        rows = [(foot, 1.6, .6), (foot + 4, 3.4, 1.7), (foot + 13, 6.2, 3), (foot + 19, 6.5, .4), (foot + 22, 6.5, 0), (neck + 3, 6.5, 0)]
        bm = bmesh.new()
        skin(bm, ribbed(rows, 4, 5))
        p.add(bm, (a, b, 0), steel)
    else:
        rows = [(foot, 5.6, .9), (foot + 5, 5.8, 1.3), (foot + 16, 6.4, 2.6), (foot + 26, 5.4, 4.4), (foot + 32, 5, 5), (neck + 3, 5, 5)]
        p.loft([[(a + cos(q) * wide, b + sin(q) * deep, z) for q in (tau * i / 16 for i in range(16))] for z, wide, deep in rows], steel)


def drill(p):
    """The drill hangs by its handle, bit down. Its shell is one skin that bends from the handle into the barrel, in two
    halves with a joint. workbench.gd puts the chuck's sleeve and the bolt of the selector on it."""
    blue, plate, grey, mid = '#219AEF', '#B5BAC6', '#B5BABD', 292
    # Each ring: its outer point, its inner point (at the fingers), half its thickness, and how round it is.
    rings = [(437, 1542, 437, 1520, 14, .8), (439.5, 1552, 439.5, 1508, 26, .74), (446, 1558.6, 446, 1497.5, 33.5, .7), (454, 1560.4, 454, 1494.4, 35.6, .68), (472, 1561.4, 472, 1494, 36, .68), (498, 1562, 498, 1490, 36, .68),
             (526, 1562, 526, 1482, 36.6, .66), (552, 1562, 550, 1472, 37.6, .64), (586, 1562, 562, 1464, 38, .62), (620, 1561, 568, 1458, 38, .62), (648, 1554, 571, 1452, 38, .62), (668, 1538, 572, 1446, 38, .62),
             (678.6, 1514, 572.4, 1438, 38, .62), (681, 1486, 572.4, 1428, 38, .62), (680, 1454, 572, 1417, 38, .62), (677.6, 1424, 571, 1403, 37.6, .62), (674, 1396, 570, 1386, 36.6, .62), (668, 1377, 573, 1373, 33, .66),
             (658, 1365, 583, 1364, 27, .74), (648, 1360, 594, 1360, 21, .8)]
    body, seam = [], .032
    line = egg(1, 1, 1, 28)
    for a, z, c, w, half, e in curve([Vector(r) for r in rings], 2):
        ring = []
        for i, (y, up) in enumerate(line):
            y, up = copysign(abs(y) ** e, y), copysign(abs(up) ** e, up)
            ring += [(seam, up), (0, up * .974), (-seam, up)] if i == 7 else [(-seam, up), (0, up * .974), (seam, up)] if i == 21 else [(y, up)]
        body.append([(c + (a - c) * (.5 + up / 2), mid + y * half, w + (z - w) * (.5 + up / 2)) for y, up in ring])
    bm = bmesh.new()
    skin(bm, body)
    p.add(bm, (0, 0, 0), blue, None, lambda f: ('#33363D', 'rubber') if f.calc_center_median().x < 453.9 else blue)       # the battery is the foot of the handle

    # The plate with the air slots lies on the front and goes around the end of the motor.
    def spot(z, q):
        far = 681 - max(0, 1486 - z) * .035 - max(0, 1400 - z) * .12
        x, y = copysign(abs(cos(q)) ** .62, cos(q)), copysign(abs(sin(q)) ** .62, sin(q))
        return Vector((572 + (far - 572) * (.5 + x / 2), mid + y * 38, z))
    rows = []
    for k in range(9):
        t = k / 4 - 1
        ease = .16 * (1 - sqrt(1 - max(0, (abs(t) - .74) / .26) ** 2))
        rows.append([spot(1438 + 45 * t, q) for q in (radians(-94 + 78 * (ease + (1 - 2 * ease) * i / 13)) for i in range(14))])
    grown = [[q + Vector((q.x - 626, (q.y - mid) * 1.6, 0)).normalized() * 1.6 for q in row] for row in rows]
    p.sheet(grown, plate, 3.4)
    for z in (1412, 1425, 1438, 1451, 1464):
        p.slab((645, 253.4, z), oblong(27, 4.4, 2.2, 3), 2.4, 0, ('#33363D', 'dull_plastic'), FRONT)
    for x, z in ((466, 1540), (540, 1542), (597, 1404), (588, 1500), (662, 1500), (650, 1404)):         # the screws are in the other half
        q = min((Vector(q) for ring in body for q in ring if q[1] > mid + 20), key=lambda q: (q.x - x) ** 2 + (q.z - z) ** 2)
        p.screw((x, q.y - .5, z), 4, STEEL, turned(x=-90, y=x))

    p.tube(soft([(506, mid, 1496), (504, mid, 1424), (524, mid, 1417), (586, mid, 1421)], [0, 24, 30, 0], 6), 8.2, blue, 14, ref=(0, 1, 0))
    p.slab((0, mid, 0), soft([(545, 1482), (546, 1462), (543, 1450), (553, 1448), (566, 1455), (580, 1452), (580, 1482)], [0, 14, 3, 6, 14, 0, 0], 4, closed=True), 17, 3.4, grey, FRONT)

    at = (622, 294, 0)
    p.turn(at, [(0, 1329.6), (25, 1329.6), (26.8, 1331), (27.4, 1334), (27.4, 1338), (26.4, 1339.4), (28.6, 1341), (31.4, 1352), (31.8, 1357), (30.6, 1360.6), (26, 1363)], plate, None, 32)
    p.turn(at, [(9, 1270), (14, 1271), (16.4, 1274), (17.4, 1280), (17.4, 1331)], plate, None, 20)
    # A twist bit: two flutes that wind around a core.
    rows = [(1066, 1, 0), (1072, 6.4, 0), (1076, 10, .6)] + [(1078 + 4 * i, 10, 1) for i in range(41)] + [(1246, 10, .3), (1250, 10, 0), (1276, 10, 0)]
    twist = []
    for z, wide, deep in rows:
        turn = (z - 1066) * tau / 58
        twist.append([(622 + cos(a) * r, 294 + sin(a) * r, z) for a in (tau * i / 16 + turn for i in range(16))
                      for r in [wide * (1 - .46 * deep * max(0, cos(2 * (a - turn) + .5)) ** 1.5)]])
    p.loft(twist, plate)


@draw('garage/workbench')
def workbench(p: Prop):
    """Planks on four plank legs, with the fixed half of a face vice, a board of holes, a shelf between two scrolled ends with
    a set of manuals and ten odd books, and a cabinet of small drawers. The tools on the board come off."""
    hard, sky, cyan = '#704A2E', '#219BF1', '#9CE7DE'
    p.stand(turn=turned(z=-90))            # drawn as if it looked at -y, with the wall at y = 360
    p.moving = ''

    # The bench: four planks on aprons and legs. Its front leg on the right ends under the fixed jaw of the vice.
    for k in range(4):
        board(p, (0, -262 + 155.5 * (k + .5), 929), (1900, 155.4), 46, WOOD, r=3.4, corner=5, ends=SAWN)
    for a, b, top in ((-862.5, -241.5, 906), (862.5, -241.5, 717), (-862.5, 339.5, 906), (862.5, 339.5, 906)):
        board(p, (a, b, top / 2), (175, top), 41, WOOD, FRONT, r=4, corner=5, ends=SAWN)
    board(p, (-62, -238, 868), (1428, 76), 30, WOOD, FRONT, r=3)
    board(p, (0, 340, 868), (1552, 76), 30, WOOD, FRONT, r=3)
    for a in (-928, 928):
        board(p, (a, 49, 868), (542, 76), 32, SAWN, EAST, r=3)
    board(p, (800.5, -241.5, 811), (299, 190), 41, WOOD, FRONT, r=3.4, corner=6, ends=SAWN)
    p.turn((790.5, -262, 839.5), [(28.6, -2), (28.6, .6), (26, 1.8), (16.8, 1.7), (15.4, .6), (15.4, -9)], STEEL, FRONT, 32)      # the nut of the vice's screw
    for a, z in ((-906, 868), (-819, 868), (-906, 760), (-819, 760), (906, 672), (819, 672)):
        bolt(p, (a, -262, z), 10, DARK, FRONT)

    # The board, with a dark sheet behind it. The holes are where the old ones were.
    xs, zs = (-756, -549, -322, -120, 103, 310, 537, 740), (1022, 1183, 1340, 1493)
    drilled(p, (-950, 952), (950, 1573), xs, zs, 13, hard, FRONT, (0, 336, 0), deep=9)
    p.box((0, 352.5, 1262), (1898, 15, 619), 1.5, ('#2A1B12', 'hardboard'))
    for a in (-930, -20, 930):
        for z in (972, 1552):
            p.screw((a, 336, z), 6, STEEL, FRONT @ turned(z=a + z))

    # The shelf, its back and its ends.
    board(p, (0, 252.5, 1592), (1900, 215), 40, WOOD, r=5, corner=6)
    board(p, (0, 348.5, 1757), (1822, 290), 21, WOOD, FRONT, r=3)
    scroll = [(360, 1610), (360, 1902), *[(338 + x * 70, 1754 + y * 148) for x, y in arc((0, 0), 1, 90, 180, 8)],
              *[(268 + x * 120, 1614 + y * 140) for x, y in arc((0, 0), 1, 90, 180, 10)[1:]], (148, 1610)]
    for a in (-930.5, 930.5):
        p.slab((a, 0, 0), scroll, 39, 4, WOOD, EAST)
        for b, z in ((215, 1650), (325, 1650), (325, 1800)):
            p.turn((copysign(950, a), b, z), [(0, -1), (8, -1), (8, .3), (7, 1), (0, 1)], SAWN, turned(y=copysign(90, a)), 18)      # plugs over the screws
    for a in (-435, 205, 850):
        p.slab((a, 334.4, 1535), oblong(26, 74, 8, 3), 3.4, .8, DARK, FRONT)
        p.slab((a, 300, 1570.2), oblong(26, 72, 8, 3), 3.4, .8, DARK)
        p.screw((a, 332.8, 1516), 5, STEEL, FRONT)
        p.screw((a, 284, 1568.6), 5, STEEL, turned(x=180))

    # Fifteen volumes of one work, and ten books that nobody sorted.
    for k in range(15):
        book(p, -906 + 76 * k, -830 + 76 * k, 1612, 388, '#218AC6', 9, [(1932, 1970, .74, cyan), (1620, 1642, .74, cyan)])
    red, plum, pink = ('#E03A5B', 'card'), ('#86208C', 'card'), ('#E3717F', 'card')
    covers = [('#274F9C', 'card'), sky, plum, red, ('#B81F2C', 'card'), pink, ('#1D406F', 'card'), plum, sky, red]
    for k, (cover, less) in enumerate(zip(covers, (0, 5, 0, 9, 3, 0, 6, 0, 8, 2))):
        book(p, 234 + 67.2 * k, 301.2 + 67.2 * k, 1612, 303 - less, cover, 15, [(1643, 1656, .985, cyan), (1878 - less, 1891 - less, .985, cyan)])

    # The cabinet: a case with a rim, and three rows of six drawers.
    case, front, a, z = '#4A80BB', ('#535286', 'plastic'), -717.5, 1181
    p.box((a, 243, z), (401, 154, 458), 5, case)
    p.slab((a, 165, z), oblong(401, 458, 7, 4), 12, 2.4, case, FRONT, holes=[oblong(383, 440, 5, 3)])
    p.box((a, 165, z), (386, 3, 443), 0, ('#2B1D2C', 'dull_plastic'))
    for i in range(3):
        for k in range(6):
            x, y = a + 127.6 * (i - 1), z + 73.2 * (k - 2.5)
            p.slab((x, 160.2, y), oblong(123.4, 69, 6, 3), 7, 1.9, front, FRONT, steps=1)
            p.loft([[(x + u, 157 - out, y - 17 + v) for u, v in oblong(w, h, h / 2, 2)] for out, w, h in ((0, 50, 15), (5.4, 48.6, 13.6), (7.6, 46.4, 11.4), (8.6, 42, 7))], front)

    # Two spring clips hold the screwdrivers.
    clip = soft([*arc((0, 0), 20.5, -50, 230, 18), *arc((0, 0), 7.4, 230, -50, 12)], [4] + [0] * 17 + [4, 3] + [0] * 11 + [3], 3, closed=True)
    for a in (-115, -320.5):
        p.slab((a, 294, 1183), clip, 42, 2.2, DARK)
        p.box((a, 323, 1183), (17, 24, 26), 2, DARK)
        p.slab((a, 334.6, 1183), oblong(38, 54, 9, 4), 3.2, 1, DARK, FRONT)

    names = [x.ob.name for x in p.pieces]
    p.moving = names.index('screwdriver')
    driver(p, (-320.5, 293.5), 1050, 1210, 1359, '#FF964A', '#B5BAC6', False)
    p.moving = names.index('big screwdriver')
    driver(p, (-115, 293.5), 991, 1208, 1423, '#FF964A', '#B5BAC6', True)
    p.moving = 'drill'
    drill(p)

    # The jaw keeps the size of the old one: workbench.gd measures what it holds with it.
    p.moving = 'moving vice jaw'
    board(p, (800.5, -286, 834), (299, 236), 48, WOOD, FRONT, r=6, corner=16, ends=SAWN, steps=3, bend=4)
    for a in (686, 915):
        bolt(p, (a, -310, 839.5), 11, STEEL, FRONT)


@draw('garage/moving vice handle')
def vice_handle(p: Prop):
    """A turned hub, and a bar through it with a wooden knob on each end. It turns about its middle, and -x is its front."""
    front = turned(y=-90)
    p.turn((0, 0, 0), [(0, -25), (45, -25), (48, -23.8), (49, -21), (48.4, -17.4), (44, -14), (39.6, -9), (38, -2), (38, 13), (37, 18), (34, 21.6), (30.6, 22.6), (29, 21.6), (0, 21.6)],
           [SAWN] * 12 + [WOOD], front, 48)
    p.turn((-21, 0, 0), [(15, -1), (15, 2.4), (13.4, 4.2), (7, 5.6), (0, 6)], STEEL, front, 24)
    way = Vector((0, 82.5, -125.5))
    for side in (-1, 1):
        look = (way * side).to_track_quat('Z', 'X').to_matrix()
        p.turn(Vector((-3.5, 0, 0)) + way * side, [(8, -36), (12, -35.4), (13.4, -33), (12.6, -30), (12.2, -28), (14.4, -24), (18.6, -16), (20.8, -6), (21, 3), (19.4, 13), (15.4, 23), (9, 30.4), (3.6, 33), (0, 33.4)], SAWN, look, 28)
    p.tube([Vector((-3.5, 0, 0)) - way * .8, Vector((-3.5, 0, 0)) + way * .8], 8.6, WOOD, 18)


@draw('garage/vice screw')
def vice_screw(p: Prop):
    """The square thread of a vice, wound on its core. The jaw takes it along."""
    p.turn((0, 0, 0), [(0, -129), (12.4, -129), (12.4, 126), (10.4, 129), (0, 129)], '', X, 24)
    pitch, steps, rows = 13.75, 18, []
    for k in range(17 * steps + 1):
        a, x = tau * k / steps, -112 + pitch * k / steps
        rows.append([(x + off, cos(a) * r, sin(a) * r) for off, r in ((-3.6, 11.6), (-2.7, 15), (2.7, 15), (3.6, 11.6))])
    p.loft(rows, '')


@draw('garage/drill peg')
def drill_peg(p: Prop):
    """A pin with a round end and a collar at the board. The drill hangs on its upper side."""
    p.turn((0, 0, 0), [(0, -41.5), (2.6, -41.3), (4.3, -40.2), (5, -38), (5, 34.6), (6.6, 34.8), (7, 35.6), (7, 41.5), (0, 41.5)], '', X, 18)
