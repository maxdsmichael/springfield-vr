"""The pink sedan on the driveway: a big soft family car of the 1980s, drawn from its lines.

plan() is the car seen from above. flank() bends the side out of that line and rolls it over the shoulder, and deck() is
everything on top. Each panel is a piece cut out of these surfaces (skin) with a rolled edge (hem). So the light runs in one
line from the front wing over both doors to the tail, whatever opens in between.

x is to the right, y forwards and z up, in millimetres. Most of it is drawn as the right half, and then again in a mirror.
"""
from bisect import bisect_right
from functools import lru_cache
from math import asin, cos, degrees, hypot, pi, sin, sqrt, tau

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.geometry import delaunay_2d_cdt

from . import draw
from .kit import X, Y, Prop, curve, oblong, soft, turned

PINK, INK, RUBBER, CHROME, STEEL, GLASS = '#FF8FBA', '#302532', '#453C4C', '#D6DEE1', '#8794A6', '#9CDDEA'
AMBER, BAY, RED, CREAM, CARPET = '#F6B537', '#554351', '#C73E42', '#FFF0C2', '#66465A'
# The doors and lids never had these paints. Told as a new colour, they get the right stuff there too.
BRIGHT, BLACK, DARK, METAL = (CHROME, 'chrome'), (RUBBER, 'rubber'), (INK, 'iron'), (STEEL, 'steel')


# ---------- lines ----------

def flow(*knots):
    """A soft line through (place, value) pairs, as a function of the place. Its bend changes evenly, as a bent batten's
    does, so no light breaks on it."""
    x, y = (list(map(float, k)) for k in zip(*knots))
    n, h = len(x), np.diff(x)
    a, b = np.eye(n), np.zeros(n)
    for i in range(1, n - 1):
        a[i, i - 1:i + 2] = h[i - 1], 2 * (h[i - 1] + h[i]), h[i]
        b[i] = 6 * ((y[i + 1] - y[i]) / h[i] - (y[i] - y[i - 1]) / h[i - 1])
    m = np.linalg.solve(a, b)

    def at(t):
        t = min(max(t, x[0]), x[-1])
        i = min(max(bisect_right(x, t) - 1, 0), n - 2)
        u, w, d = x[i + 1] - t, t - x[i], x[i + 1] - x[i]
        return float((m[i] * u ** 3 + m[i + 1] * w ** 3) / (6 * d) + (y[i] / d - m[i] * d / 6) * u + (y[i + 1] / d - m[i + 1] * d / 6) * w)
    return at


def step(t, a, b):
    """0 at a, 1 at b, and a soft change between them."""
    t = min(max((t - a) / (b - a), 0), 1)
    return t * t * (3 - 2 * t)


def bend(a, b, c, d, t):
    """A point of the curve that leaves a towards b and comes to d from c."""
    k = 1 - t
    return a * k ** 3 + b * 3 * k * k * t + c * 3 * k * t * t + d * t ** 3


def grow(ring, d):
    """The line beside a closed line of (x, y) points, d to its right: outside of one that goes anticlockwise."""
    p = np.array(ring, float)
    way = np.roll(p, -1, 0) - p
    way /= np.linalg.norm(way, axis=1)[:, None]
    out = np.column_stack((way[:, 1], -way[:, 0]))
    before = np.roll(out, 1, 0)
    return p + d * (out + before) / np.maximum(1 + (out * before).sum(1), .3)[:, None]


def facing(f, u, v, h=2.0):
    """Which way a surface f(u, v) looks."""
    return (Vector(f(u + h, v)) - Vector(f(u - h, v))).cross(Vector(f(u, v + h)) - Vector(f(u, v - h))).normalized()


# ---------- panels ----------

def _inside(q, ring):
    a, b = ring, np.roll(ring, -1, 0)
    x, y = q[:, None, 0], q[:, None, 1]
    with np.errstate(divide='ignore', invalid='ignore'):
        left = x < (b[:, 0] - a[:, 0]) * (y - a[:, 1]) / (b[:, 1] - a[:, 1]) + a[:, 0]
    return (((a[:, 1] > y) != (b[:, 1] > y)) & left).sum(1) % 2 == 1


def _away(q, ring):
    a, way = ring, np.roll(ring, -1, 0) - ring
    t = np.clip(((q[:, None] - a) * way).sum(2) / np.maximum((way * way).sum(1), 1e-12), 0, 1)
    return np.sqrt(((q[:, None] - a - t[..., None] * way) ** 2).sum(2)).min(1)


def _round(ring, anticlockwise=True):
    p = np.array(ring, float)
    q = np.roll(p, -1, 0)
    return p if ((p[:, 0] * q[:, 1] - q[:, 0] * p[:, 1]).sum() > 0) == anticlockwise else p[::-1]


def meet(ring, us, vs, gap=6):
    """A closed line with a point more wherever it crosses a line of the net, so that a panel keeps its curve up to the edge."""
    out = []
    for p, q in zip(ring, [*ring[1:], ring[0]]):
        long, last = hypot(q[0] - p[0], q[1] - p[1]), 0
        out.append(tuple(p))
        for t in sorted((w - p[i]) / (q[i] - p[i]) for i, ws in ((0, us), (1, vs)) for w in ws if min(p[i], q[i]) < w < max(p[i], q[i])):
            if (t - last) * long > gap and (1 - t) * long > gap:
                out.append((p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t))
                last = t
    return out


def skin(f, outline, us, vs, holes=(), rim=12, rows=(), back=False):
    """A panel of sheet metal: the surface f(u, v) inside an outline of (u, v) points, and outside its holes. us and vs are
    the lines of its net, closer together where it bends. One more line of points runs `rim` inside every edge: so the light
    turns on the rolled edge only, and the panel stays calm. rows: closed lines of points where it is pressed, as around a
    hollow. It looks the way that u, v and a right hand say, or the other way (back). Answers a bmesh."""
    us, vs = [np.array(w, float) for w in (us, vs)]
    net = lambda q: np.column_stack((np.interp(q[:, 0], us, np.arange(len(us))), np.interp(q[:, 1], vs, np.arange(len(vs)))))
    rings, rows = [_round(outline)] + [_round(h, False) for h in holes], [np.array(r, float) for r in rows]

    def free(q, gap, cells=0.0):
        ok = _inside(q, rings[0])
        for i, ring in enumerate([*rings, *rows]):
            if i:
                ok &= ~_inside(q, ring)
            ok &= _away(q, ring) > gap
            if cells:
                ok &= _away(net(q), net(ring)) > cells
        return ok
    grid = np.array([(u, v) for v in vs for u in us])
    stays = free(grid, rim * 1.5, .45)
    inner = [grow(r, -rim) for r in rings] if rim else []
    points = np.vstack([*rings, *(r[free(r, rim * .8)] for r in inner), *rows, grid[stays]])
    spots, edges, start = net(points), [], 0
    for r in rings:                                         # an edge is not to be crossed. The rest finds its neighbours itself
        edges += [(start + i, start + (i + 1) % len(r)) for i in range(len(r))]
        start += len(r)
    _, _, faces, source, _, _ = delaunay_2d_cdt([Vector(q) for q in spots], edges, [], 0, 1e-6)
    assert all(source), 'an outline crosses itself'
    name = [s[0] for s in source]
    middles = np.array([spots[[name[k] for k in face]].mean(0) for face in faces])
    keep = _inside(middles, net(rings[0]))
    for r in rings[1:]:
        keep &= ~_inside(middles, net(r))
    bm, made = bmesh.new(), {}
    for face, stay in zip(faces, keep):
        if stay:
            i = [name[k] for k in face]
            a, b, c = spots[i]
            if ((b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]) < 0) != back:
                i.reverse()
            for k in i:
                if k not in made:
                    made[k] = bm.verts.new(f(*map(float, points[k])))
            bm.faces.new([made[k] for k in i])
    # Whole cells of the net become squares again: on a large calm panel the light shows every odd triangle.
    first, wide = len(points) - int(stays.sum()), len(us)
    at = {int(cell): made.get(first + k) for k, cell in enumerate(np.flatnonzero(stays))}
    spare = []
    for cell in at:
        a, b, c, d = (at.get(k) for k in (cell, cell + 1, cell + wide + 1, cell + wide))
        if a and b and c and d and cell % wide < wide - 1:
            e = bm.edges.get((a, c)) or bm.edges.get((b, d))
            if e and len(e.link_faces) == 2:
                spare.append(e)
    bmesh.ops.dissolve_edges(bm, edges=spare, use_verts=False)
    return bm


def weld(one, other, near=.05):
    """Sews two panels together along the points that they share. near: how far apart these may be."""
    mesh = bpy.data.meshes.new('half')
    other.to_mesh(mesh)
    other.free()
    one.from_mesh(mesh)
    bpy.data.meshes.remove(mesh)
    bmesh.ops.remove_doubles(one, verts=[v for v in one.verts if v.is_boundary], dist=near)
    return one


def hem(bm, r, deep, stays=None):
    """Rolls the open edge of a panel to the radius r and turns it in by `deep` (a number, or a function of the place),
    as pressed steel is. stays(place): edges that nobody sees stay open. Answers the last line of points of each edge."""
    bm.normal_update()
    after = {}
    for e in bm.edges:
        if e.is_boundary and not (stays and all(stays(v.co) for v in e.verts)):
            loop = e.link_loops[0]
            after[loop.vert] = loop.link_loop_next.vert
    before = {b: a for a, b in after.items()}
    lines = []
    while after:
        first = next((v for v in after if v not in before), next(iter(after)))
        line = [first]
        while line[-1] in after:
            line.append(after.pop(line[-1]))
            if line[-1] is first:
                break
        closed = line[-1] is first
        line = line[:-1] if closed else line
        outs = []
        for i, v in enumerate(line):
            near = [w for w in ((line[i - 1] if i or closed else None), line[(i + 1) % len(line)] if i < len(line) - 1 or closed else None)]
            ways = [((v.co - w.co) if k == 0 else (w.co - v.co)).normalized().cross(v.normal) for k, w in enumerate(near) if w]
            outs.append((ways[0] + ways[1]) / max(1 + ways[0].dot(ways[1]), .4) if len(ways) == 2 else ways[0])
        places = [(v.co.copy(), o, v.normal.copy()) for v, o in zip(line, outs)]
        for side, down in ((.634, .366), (1, 1), (1, None)):
            line = carry(bm, line, [q + o * r * side - n * (r * down if down else r + (deep(q) if callable(deep) else deep)) for q, o, n in places], closed)
        lines.append(line)
    return lines


def carry(bm, line, places, closed=True):
    """Goes on from an edge: one more row of faces, to these places."""
    new = [bm.verts.new(q) for q in places]
    for i in range(0 if closed else 1, len(line)):
        bm.faces.new((line[i], line[i - 1], new[i - 1], new[i]))
    return new


def rings_of(path, out, cut, closed=False):
    """The cut of a strip at each point of a line. cut: (across, outwards) points, or a list of them for each point. out: the
    way that the strip looks, one for the whole line or one for each point. Across is to the left of someone who walks along
    the line with out as up."""
    path, n, rings = [Vector(q) for q in path], len(path), []
    for i, q in enumerate(path):
        a, b = path[i - 1] if i or closed else q, path[(i + 1) % n] if i < n - 1 or closed else q
        way = (b - a).normalized()
        o = Vector(out[i] if isinstance(out, list) else out)
        o = (o - way * o.dot(way)).normalized()
        side = o.cross(way)
        rings.append([q + side * x + o * z for x, z in (cut[i] if isinstance(cut[0], list) else cut)])
    return rings


def strip(p, path, out, cut, paint, closed=False):
    """A bead or a trim that lies on something, so it has no back. Its cut goes from the right to the left."""
    bm = bmesh.new()
    rows = [[bm.verts.new(q) for q in ring] for ring in rings_of(path, out, cut, closed)]
    for i in range(0 if closed else 1, len(rows)):
        for j in range(1, len(rows[0])):
            bm.faces.new((rows[i - 1][j], rows[i - 1][j - 1], rows[i][j - 1], rows[i][j]))
    p.add(bm, paint=paint)


def moulding(p, path, out, wide, high, paint, closed=False, at=(0, 0), ends=True, foot=-.3):
    """A half round trim along a line. Its open ends are drawn in softly. at: its place beside the line. foot: how deep its
    left side goes, as a share of its height."""
    path = [Vector(q) for q in path]
    out = out if isinstance(out, list) else [out] * len(path)
    cut = [(-.5, -.3), (-.45, .5), (-.24, .95), (.24, .95), (.45, .5), (.5, foot)]
    sizes = [1] * len(path)
    if ends and not closed:
        for _ in range(2):                                 # one end, and then the other
            way = path[1] - path[0]
            steps = [min(high * k, way.length * k * .4) for k in (.35, 1)]
            path[1:1] = [path[0] + way.normalized() * k for k in steps]
            out, sizes = [out[0], out[0], *out], [0, .75, 1, *sizes[1:]]
            path, out, sizes = path[::-1], out[::-1], sizes[::-1]
    strip(p, path, out, [[(at[0] + x * wide * (.5 + .5 * k), at[1] + high * ((z + .3) * k - .3)) for x, z in cut] for k in sizes], paint, closed)


def fine(path, most):
    """The same line with more points: none are further apart than this."""
    out = [path[0]]
    for a, b in zip(path, path[1:]):
        n = max(int(np.ceil(hypot(*(q - w for q, w in zip(a, b))) / most)), 1)
        out += [tuple(q + (w - q) * k / n for q, w in zip(a, b)) for k in range(1, n + 1)]
    return out


def both(p, half):
    """Draws the right half of something, and once more in a mirror. half(side)"""
    for side in ('right', 'left'):
        points, polys = len(p.points), len(p.polys)
        half(side)
        if side == 'left':
            for i in range(points, len(p.points)):
                p.points[i] = Vector((-p.points[i].x, p.points[i].y, p.points[i].z))
            for poly in p.polys[polys:]:
                poly.reverse()


# ---------- the lines of this car ----------

SIDE, FACE = 2165, 2262                 # where a side ends, and the front and the back
EDGE, TOP = 770, 868                    # flank() counts heights up to its line at EDGE, and goes around the shoulder from there to TOP
HALF = flow((0, 951), (700, 950), (1427, 947), (1800, 941), (2000, 933), (SIDE, 921))
TUCK = flow((286, 46), (320, 33), (360, 20.5), (410, 10.5), (470, 5), (540, 3.2), (640, 1.8), (EDGE, 0))
LINE = flow((0, 774), (700, 772), (1300, 764), (1800, 750), (SIDE, 737), (2310, 732), (3200, 731))      # the line that runs along the whole car
DEEP = flow((0, 88), (1400, 88), (1900, 83), (SIDE, 70), (2310, 62), (3200, 62))
CREST = flow((-2262, 813), (-2100, 833), (-2000, 844), (-1800, 859), (-1554, 868), (-1350, 870), (-1118, 869), (0, 868), (877, 867), (1150, 864),
             (1427, 859), (1650, 853), (1900, 843), (2100, 829), (2262, 811))
CROWN = {1: flow((1045, 9), (1400, 19), (1800, 22), (2280, 17)), -1: flow((1598, 8), (1850, 17), (2050, 18), (2280, 15))}
ACROSS = {1: [0, 150, 270, 300, 314, 329, 344, 358, 390, 480, 580, 655], -1: [0, 110, 220, 330, 440, 550, 655]}      # the net of the hood and of the trunk lid
ROWS = [291, 322, 366, 425, 505, 595, 685, 742, 762, EDGE, 778, 791, 807, 825, 843, 858, TOP]           # the net of a side
DENT = 1800                             # where the left front wing met a post


def _corner():
    a, b = Vector((HALF(SIDE), SIDE)), Vector((836, FACE))
    one, two = a + Vector((HALF(SIDE) - HALF(SIDE - 1), 1)) * 54, b + Vector((47, 0))
    line = [bend(a, one, two, b, k / 80) for k in range(81)] + [Vector((836 - 8.36 * k, FACE + 4 * (1 - (1 - k / 100) ** 2))) for k in range(1, 101)]
    far = np.cumsum([0, *((q - p).length for p, q in zip(line, line[1:]))])
    return far, [q.x for q in line], [q.y for q in line]


CORNER = _corner()


@lru_cache(None)
def plan(s):
    """The car's outline from above: a point, and the way it looks. s runs along the right side and is y there. Then it goes
    around the corner to the middle of the front, or below zero to the middle of the back."""
    def at(t):
        return (HALF(t), t) if t <= SIDE else tuple(float(np.interp(t - SIDE, CORNER[0], w)) for w in CORNER[1:])
    far, end = abs(s), 1 if s >= 0 else -1
    (x, y), (ax, ay), (bx, by) = at(far), at(max(far - 3, 0)), at(far + 3)
    long = hypot(bx - ax, by - ay)
    return x, y * end, (by - ay) / long, -(bx - ax) / long * end


def along(x):
    """How far plan() is along when it passes x on the front."""
    return SIDE + float(np.interp(-x, [-q for q in CORNER[1]], CORNER[0]))


def fold(y):
    """The dent, from 0 to nearly 1 in its crease."""
    u = (y - DENT) / 150
    k = 1 - sqrt(u * u + .003)
    return max((k + sqrt(k * k + .007)) / 2 - .003, 0)


def raised(x, y):
    """The middle of the hood stands a little higher than its sides."""
    return 7 * step(abs(x), 352, 306) if y > 0 else 0


def deck(x, y, hurt=False):
    """The height of the top at a place: the wings swell a little, and the hood and the trunk lid are crowned."""
    w = (862 - abs(x)) / 194
    if w < 1:
        return CREST(y) + 12 * w - 15 * w * w - (34 * fold(y) * min(1 - w, 1) ** 1.2 if hurt and y > 0 else 0)
    return CREST(y) - 3 + CROWN[1 if y > 0 else -1](abs(y)) * (1 - (x / 664) ** 2) + raised(x, y)


def flank(s, v, hurt=False, dip=0.0):
    """The side of the car. v is the height up to the line at EDGE. From there to TOP it goes around the shoulder, and ends on
    the deck. dip: how far it is pressed in."""
    x, y, nx, ny = plan(s)
    low, deep = LINE(abs(s)), DEEP(abs(s))
    push = 108 * fold(y) if hurt and 1400 < s < SIDE else 0
    low -= push * .36
    if v <= EDGE:
        z = v if v < 600 else 600 + (v - 600) * (low - 600) / (EDGE - 600)
        d = TUCK(v) + dip + push * step(z, 370, 740)
        return x - nx * d, y - ny * d, z
    end = push + deep
    ix, iy = x - nx * end, y - ny * end
    high = deck(ix, iy, hurt)
    rise = (deck(ix - nx * 8, iy - ny * 8, hurt) - high) / 8
    tall = high - low
    q = bend(Vector((push, low)), Vector((push + tall * .17, low + tall * .55)), Vector((push + deep * .46, high - deep * .54 * rise)), Vector((end, high)),
             (v - EDGE) / (TOP - EDGE))
    return x - nx * (q.x + dip), y - ny * (q.x + dip), q.y


def height(s, z):
    """The v of flank() for a height below the shoulder."""
    return z if z < 600 else 600 + (z - 600) * (EDGE - 600) / (LINE(abs(s)) - 600)


def on_skin(s, v, h, hurt=False):
    """A place h above the skin of the car."""
    f = lambda a, b: flank(a, b, hurt)
    return Vector(f(s, v)) + facing(f, s, v) * h


def frame(ring, most):
    """A closed line with more points, the other way round: for a trim that runs around something on the car's skin."""
    return fine([*ring, ring[0]], most)[:-1][::-1]


# ---------- the shell ----------

ARCH = 370, 392, 301                    # half the length of a wheel's opening, its height, and the height of its middle


def wing(p, end, side):
    """A wing from the door to the lamps. The lower part goes around the corner, and the top is a piece of its own that is
    sewn on. The opening for the wheel is cut wider than it looks: the bead covers its edge."""
    hurt = end > 0 and side == 'left'
    first, axle = (882, 1427) if end > 0 else (1123, 1554)
    last = along(673)
    us = [*np.linspace(first, SIDE, 15 if end > 0 else 12), *(SIDE + 20.5 * k for k in range(1, 8)), SIDE + 200, last]
    if hurt:
        us = sorted([u for u in us if abs(u - DENT) > 185] + [DENT + k * w for w in (0, 9, 23, 42, 66, 94, 124, 158) for k in ((1, -1) if w else (1,))])
    a, b, low = ARCH[0] + 14, ARCH[1] + 14, ARCH[2]
    lean = asin((ROWS[0] - low) / b)
    opening = [(axle - a * cos(t), low + b * sin(t)) for t in (lean + (pi - 2 * lean) * k / 30 for k in range(31))]
    ring = meet([(first, ROWS[0]), *((u, height(u, z)) for u, z in opening), (last, ROWS[0]), (last, TOP), (first, TOP)], us, ROWS)
    flap = [(1925 + u, 652 + v) for u, v in oblong(150, 128, 22, 3)] if end < 0 and side == 'left' else []
    skins = skin(lambda u, v: flank(end * u, v, hurt), ring, us, ROWS, [flap] if flap else (), back=end < 0)
    edge = [flank(end * u, TOP, hurt) for u, v in reversed(ring) if v == TOP]
    xs, ys = [673, 705, 745, 785, 825, 864], [*(u for u in us if u < 2100), 2132, 2162, 2184, 2201]
    ring = [(673, first), *((x, first) for x in xs[1:-1]), *((x, abs(y)) for x, y, _ in edge), *((673, y) for y in reversed(ys[1:-1]))]
    bm = weld(skins, skin(lambda x, u: (x, end * u, deck(x, end * u, hurt)), ring, xs, ys, back=end < 0))
    hem(bm, 5, lambda q: 30 if abs(q.y) < first + 3 else 7 if abs(q.y) > 1840 and abs(q.z - 645) < 75 and abs(q.x) > 850 else 22,
        lambda q: ((abs(q.y) - axle) / a) ** 2 + ((q.z - low) / b) ** 2 < 1.03)
    p.add(bm, paint=PINK)
    if flap:                                                # the lid over the filler cap, with a hollow to open it by
        inside = [tuple(q) for q in grow(flap, -12.5)]
        us, vs = [1850 + 15 * k for k in range(11)], [588 + 16 * k for k in range(9)]
        bm = skin(lambda u, v: flank(-u, v, dip=5 * step(hypot(u - 1981, v - 652), 17, 4)), meet(inside, us, vs), us, vs, rim=8, back=True)
        hem(bm, 3, 4)
        p.add(bm, paint=PINK)
        p.sheet([[flank(-u, v, dip=11) for u in (2006, 1925, 1844)] for v in (582, 652, 722)], INK)

    # The bead around the wheel, and the dark house behind it. Both end where the wing ends.
    f = lambda s, v: flank(s, v, hurt)
    a, b, _ = ARCH
    turns = lambda more: [pi + more - (pi + 2 * more) * k / 32 for k in range(33)]
    spots = [(end * axle + a * cos(t), height(axle, low + b * sin(t))) for t in turns(.036)]
    path, look = [Vector(f(*q)) for q in spots], [facing(f, *q) for q in spots]
    path = [path[0] + (path[0] - path[1]).normalized() * 4, *path, path[-1] + (path[-1] - path[-2]).normalized() * 4]
    bead, stop = [(0, -30), (0, -2), (3, 5), (9, 7), (16, 4.6), (24, -5)], [(1, -30), (2, -8), (5, -4), (9, -3), (15, -4), (22, -9)]
    look, cuts = [look[0], *look, look[-1]], [stop, *[bead] * 33, stop]
    strip(p, path, look, cuts, PINK)
    for ring in rings_of(path, look, cuts)[::34]:
        flat(p, ring, (0, 0, -1), PINK)
    house = [Vector((686, end * axle + (a + 3) * cos(t), low + (b + 3) * sin(t))) for t in turns(.0236)]
    edge = [Vector((flank(q.y, height(axle, q.z), hurt)[0] - 25, q.y, q.z)) for q in house]
    p.sheet([house, edge], INK)
    flat(p, house, (1, 0, 0), INK)
    # Dark plates close the wing below, in front of the wheel and behind it. They start where the house ends.
    half, z = abs(house[0].y - end * axle), house[0].z
    for one, two in ((first - 40, axle - half), (axle + half, along(690))):
        far = [plan(end * (one + (two - one) * k / 8)) for k in range(9)]
        far = [(x - 47.5 * nx, y - 47.5 * ny * (abs(y) > 1950), z) for x, y, nx, ny in far]
        flat(p, [*far, (686, far[-1][1], z), (686, far[0][1], z)], (0, 0, -1), INK)


def flat(p, ring, look, paint):
    """One flat face that looks a certain way."""
    q = [Vector(w) for w in ring]
    n = sum(((a - q[0]).cross(b - q[0]) for a, b in zip(q[1:], q[2:])), Vector())
    bm = bmesh.new()
    bm.faces.new([bm.verts.new(w) for w in (q if n.dot(Vector(look)) > 0 else q[::-1])])
    p.add(bm, paint=paint)


def lid(p, end):
    """The hood, or the lid of the trunk: crowned, and rolled over in front into a lip that a hand can take. Below, it has a
    pressed frame, two ribs and a soft mat."""
    p.moving = 'hood' if end > 0 else 'trunk'
    first, nose = (1052, 2217) if end > 0 else (1605, 2220)
    xs = [-x for x in reversed(ACROSS[end][1:])] + ACROSS[end]
    ys = [*np.linspace(first, nose, 10 if end > 0 else 7), *(nose + 90 * k for k in (.14, .29, .44, .59, .74, .88, 1))]

    def face(x, q):
        start = nose - 10 * (x / 660) ** 2
        if q <= nose:
            y = first + (q - first) * (start - first) / (nose - first)
            return x, end * y, deck(x, end * y)
        top, front = deck(x, end * start), start + 62
        slope = (deck(x, end * (start + 4)) - deck(x, end * (start - 4))) / 8
        q = bend(Vector((start, top)), Vector((start + 32, top + 32 * slope)), Vector((front, 757 + (top - 757) * .52)), Vector((front, 757)), (q - nose) / 90)
        return x, end * q.x, q.y

    def under(x, q, h=0.0):
        """A place h below the skin."""
        return Vector(face(x, q)) - facing(face, x, q) * h * end
    ring = meet(soft([(xs[0], ys[0]), (xs[-1], ys[0]), (xs[-1], ys[-1]), (xs[0], ys[-1])], 14, 3, closed=True), xs, ys)
    bm = skin(face, ring, xs, ys, back=end < 0)
    hem(bm, 5, 13)
    # Inside, a second sheet with a pressed border. It is sewn to the rolled edge of the first one, and it stays even where
    # the hood is raised.
    us, vs = [-665, -480, -356, -302, 0, 302, 356, 480, 665], [first - 6, *np.linspace(first + 60, nose - 60, 4), nose + 8, nose + 30, nose + 52, nose + 72, nose + 96]
    inside = lambda x, q: under(x, q, 18 + (5 + raised(x, end)) * step(min(660 - abs(x), q - first, nose + 92 - q), 4, 16))
    p.add(weld(bm, skin(inside, [tuple(q) for q in grow(ring, 5)], us, vs, rim=18, back=end > 0), 5), paint=PINK)
    vs = [first + 70 + (nose - first - 150) * k / 5 for k in range(6)]
    for x in (-526, 526):
        moulding(p, [under(x, q, 22) for q in vs], (0, 0, -1), 50, 11, PINK)
    a, b = vs[0] + 12, vs[-1] - 14
    us, vs = [-478, -472, -460, -356, -302, 0, 302, 356, 460, 472, 478], [a, a + 5, a + 16, a + (b - a) / 3, b - (b - a) / 3, b - 16, b - 5, b]
    mat = lambda x, q: 21 + raised(x, end) + 16 * step(min(478 - abs(x), q - a, b - q), 0, 17)
    p.sheet([[under(x, q, mat(x, q)) for x in us] for q in (vs[::-1] if end > 0 else vs)], (BAY, 'denim'))      # it is seen from below
    for x in (-526, 526):                                   # the hinges, and the loop that the lock takes hold of
        p.tube([(x - 58, end * (first - 7), 861), (x + 58, end * (first - 7), 861)], 5, METAL, 8)
        p.box(under(x, first + 44, 26), (108, 66, 6), 0, METAL)
        for k in (-34, 34):
            bolt(p, under(x + k, first + 50, 28.5), 8, METAL, turned(x=180))
    high, y = deck(0, end * 2194) - 18, end * 2194
    p.tube(soft([(-17, y, high), (-17, y, 746), (17, y, 746), (17, y, high)], 12, 2), 4.5, METAL, 6, caps=False)


def ends(p, end):
    """The painted sheet between the wings, the strips that the hood and the trunk lid close on, and the panel under the glass."""
    p.moving = ''

    def half(side):
        us, vs = np.linspace(along(664) + 5, along(0), 5), [291, 330, 400, 640, 740, 764, 779]
        ring = meet([(us[0], vs[0]), (us[-1], vs[0]), (us[-1], vs[-1]), (us[0], vs[-1])], us, vs)
        bm = skin(lambda u, v: flank(end * u, v), ring, us, vs, back=end < 0)
        hem(bm, 5, lambda q: 56 if q.z > 700 else 22, lambda q: q.x < .5)
        p.add(bm, paint=PINK)
        p.box((666, end * 2225, 515), (40, 4, 450), 0, INK)                   # nobody looks through the seam
        p.box((656, end * 2220, 738), (36, 60, 104), 4, PINK, steps=1)
        ys = np.linspace(1036, 2210, 6) if end > 0 else np.linspace(-2210, -1590, 4)
        p.sheet([[(x, y, deck(668, y) - z) for x, z in ((640, 130), (641, 46), (643, 38), (649, 34), (671, 34), (675, 22))] for y in ys], PINK)
        p.tube([(655, y, deck(668, y) - 29) for y in ys], 5, RUBBER, 6)
    both(p, half)
    xs = [*(-x for x in reversed(ACROSS[end][1:])), *ACROSS[end]]
    xs[:1], xs[-1:] = [-669.5, -668.5, -664], [664, 668.5, 669.5]
    drop = [14, 2.5, *[0] * (len(xs) - 4), 2.5, 14]
    if end > 0:                                             # the trough that the wipers stand in
        p.sheet([[(x, y, z if z else deck(x, 1036) - 9) for x in xs] for y, z in ((990, 847), (1006, 843), (1020, 845), (1029, 0))], INK)
        p.sheet([[(x, y, deck(x, 1036) - z - d if z < 9.5 else 824) for x, d in zip(xs, drop)] for y, z in ((1029, 9), (1031, 2.4), (1035, 0), (1038.6, 1.2), (1040, 5), (1040, 30))], PINK)
    else:
        p.sheet([[(x, y, deck(x, y) - z - d) for x, d in zip(xs, drop)] for y, z in ((-1592, 30), (-1592, 5), (-1590.6, 1.2), (-1587, 0), (-1526, 0))], PINK)


# ---------- windows, posts and roof ----------

LEAN = sin(.3476), cos(.3476)           # the side windows lean in by 20 degrees


def pane(y, h, out=0.0):
    """A place in the plane of the side windows: h up along the glass from the foot of it. The glass is a little barrelled."""
    out += 9 * (1 - ((h - 218) / 218) ** 2)
    return Vector((846 - h * LEAN[0] + out * LEAN[1], y, 854 + h * LEAN[1] + out * LEAN[0]))


SHIELD = {1: (Vector((0, 1009, 846)), Vector((0, 497, 1292))), -1: (Vector((0, -1559, 846)), Vector((0, -1032, 1292)))}


def shield(end, x, h, out=0.0):
    """A place in the plane of the windscreen or the rear window. It is flat where the wipers go, and wraps around a little at its ends."""
    foot, top = SHIELD[end]
    up = (top - foot).normalized()
    look = Vector((0, up.z * end, -up.y * end))
    return foot + up * h + look * (out - 16 * max((abs(x) - 600) / 240, 0) ** 2) + Vector((x, 0, 0))


@lru_cache(None)
def ground(x, y):
    """The height of the car's skin under a place on the top or on the shoulder."""
    if x <= plan(y)[0] - DEEP(abs(y)):
        return deck(x, y)
    last = flank(y, TOP)
    for k in range(1, 50):
        q = flank(y, TOP - 2 * k)
        if q[0] >= x:
            return last[2] + (q[2] - last[2]) * (x - last[0]) / max(q[0] - last[0], 1e-6)
        last = q
    return last[2]


def post(p, front, back, door, r=15):
    """A post of the roof. front and back: its two edges in the plane of the side window, as functions of the height along
    the glass. Its foot runs out into the body in a soft hollow, but not on the side of the door (1: in front, -1: behind),
    where a gap has to stay."""
    low, high, rows = -26, 22, []
    for h, t in [((14 + t) / LEAN[1], t) for t in (-1, 0, 1, 3.5, 8.5, 17, 32)] + [(h, None) for h in (140, 290, 450)]:
        w = 0 if t is None else 40 if t < 0 else 28 - sqrt(28 ** 2 - (28 - min(t, 28)) ** 2)
        a, b, ring = back(h), front(h), []
        for y, o in [((a + b) / 2 + u, (low + high) / 2 + v) for u, v in oblong(b - a, high - low, r, 3)]:
            k = 2 * (y - a) / (b - a) - 1
            flare = w * min((1 - k * door) / .6, 1)
            q = pane(y + flare * k, h, o + flare * .5 * (2 * (o - low) / (high - low) - 1))
            if t is not None:
                q.z += (ground(round(q.x, 1), round(q.y, 1)) + t - q.z) * (1 - step(t, 13, 32))
            ring.append(q)
        rows.append(ring)
    p.loft(rows, PINK)


def roof(p):
    """The roof: one long arch from the windscreen to the rear window, rolled into a gutter all around. Cloth is under it."""
    p.moving = ''
    x, y, mid, rows = 728, 805, -257, []
    for i, j, z in ((40, 40, 1271), (13, 13, 1271.5), (4, 4, 1276), (0, 0, 1284), (0, 0, 1291), (3, 5, 1302), (10, 20, 1316), (24, 47, 1332), (48, 92, 1349), (88, 160, 1366),
                    (150, 255, 1382), (240, 380, 1395), (360, 520, 1403.5), (520, 670, 1407)):
        rows.append([(a, mid + b, z) for a, b in oblong(2 * (x - i), 2 * (y - j), 58 + min(j, 240) * .5, 7)])
    p.loft(rows, PINK)
    cloth = ('#EFD9CE', 'linen')
    p.slab((0, mid, 1270), oblong(1394, 1548, 40, 3), 5, 0, cloth)
    for y in (-820, -480, -140, 200):
        strip(p, [(-692, y, 1267.5), (692, y, 1267.5)], (0, 0, -1), [(-3.5, 0), (-1.5, 2), (1.5, 2), (3.5, 0)], cloth)


def windows(p):
    """The posts, the windscreen and the rear window. Each window lies in a rubber seal with a thin bright strip in it."""
    p.moving = ''

    def half(side):
        # A post a little ahead of the windscreen, and the broad one behind the rear door.
        post(p, lambda h: 1016 - (h * LEAN[1] + 8) * 512 / 446, lambda h: 890 - h * 1.0366, -1)
        post(p, lambda h: -1111 + h * .4634, lambda h: -1581 + (h * LEAN[1] + 8) * 527 / 446, 1, 22)
        # The dark one between the doors shows between their frames, and is broader inside.
        cut = [(-50, -36), (50, -36), (50, -26), (26, -23), (26, 7), (24, 9), (-24, 9), (-26, 7), (-26, -23), (-50, -26)]
        p.loft([[pane(-162 + y, h, o) for y, o in cut] for h in (12, 120, 230, 340, 447)], INK)
    both(p, half)
    wide = lambda h: 808 - .2077 * h
    for end in (1, -1):
        for out in (0, -5):                                 # two thin skins: the pane has an outside and an inside
            grid = [[shield(end, x * (wide(h) + 5) / 813, h, out) for x in (-813, -750, -680, -600, 0, 600, 680, 750, 813)] for h in (32, 330, 636)]
            p.sheet(grid if (out == 0) == (end < 0) else [row[::-1] for row in grid], GLASS)
        ring = soft([(-wide(37), 37), (wide(37), 37), (wide(630), 630), (-wide(630), 630)], [52, 52, 62, 62], 4, closed=True)
        ring = fine([*ring, ring[0]], 420)[:-1][::end]      # as someone walks along it, the frame is on the left
        path = [shield(end, x, h) for x, h in ring]
        look = [(shield(end, x, h, 5) - q).normalized() for (x, h), q in zip(ring, path)]
        cuts = []
        for i, (_, h) in enumerate(ring):
            x, z = (Vector(ring[(i + 1) % len(ring)]) - Vector(ring[i - 1])).normalized()
            w = 12 + 26 * z * z + (50 if h > 300 else 18) * x * x
            cuts.append([(12, 1), (w, 1 - 14 * step(h, 170, 60)), (w, -34), (12, -34)])
        p.loft(rings_of(path, look, cuts, True), PINK, closed=True)
        p.loft(rings_of(path, look, [(-9, 4), (-4, 7.5), (12, 7.5), (19, 4), (19, -17), (12, -21), (-4, -19), (-9, -14)], True), RUBBER, closed=True)
        moulding(p, path, look, 8, 3.6, CHROME, closed=True, at=(4, 7))


# ---------- doors ----------

GLASSES = {1: ((-105, 0), (845, 0), (420, 410), (-100, 410)), -1: ((-1077, 0), (-219, 0), (-219, 410), (-887, 410))}       # foot of the back and of the front, top of the front and of the back


def bolt(p, at, r, paint, turn=None):
    p.turn(at, [(0, 0), (r, 0), (r * .92, r * .4), (0, r * .5)], paint, turn, 8)


def fewer(bm, line, places):
    """Like carry(), but only the corners go on: one large face does for a straight edge. Answers them, and which ones they are."""
    n, at = len(line), [Vector(q) for q in places]
    stay = [i for i in range(n) if (at[i] - at[i - 1]).angle(at[(i + 1) % n] - at[i], 0) > .02]
    new = [bm.verts.new(at[i]) for i in stay]
    for k, b in enumerate(stay):
        run = [line[(b - j) % n] for j in range((b - stay[k - 1]) % n + 1)]
        bm.faces.new((*run, new[k - 1], new[k]))
    return new, stay


def door(p, end, side):
    """A door: its outer skin, the edges that go in under a step, and the inside."""
    p.moving = f"door {'front' if end > 0 else 'rear'} {side}"
    a, b = (-171, 863) if end > 0 else (-1105, -189)
    grip = 6.5 if end > 0 else -974.5

    def face(s, v):                                         # a hollow behind the handle, for the fingers
        return flank(s, v, dip=17 * step(hypot((s - grip) / 92, (v - 724) / 34), 1.1, .25))
    us, vs = np.linspace(a, b, 11 if end > 0 else 10), [373, *ROWS[3:]]
    ring = meet(soft([(a, vs[0]), (b, vs[0]), (b, TOP), (a, TOP)], [22, 22, 3, 3], 4, closed=True), us, vs)
    hollow = [[(grip + 92 * k * cos(tau * i / n), 724 + 34 * k * sin(tau * i / n)) for i in range(n)] for k, n in ((1.12, 24), (.84, 24), (.58, 16), (.3, 10))]
    bm = skin(face, ring, us, vs, rows=hollow)
    line, = hem(bm, 5, 3)

    # The edge goes in, steps back behind its lip, and goes on to the inside. Beside the middle post it steps back all the
    # way up. At the other edge the window's frame needs a foot, so there the step ends below it.
    at = [v.co.copy() for v in line]
    y0, y1, z0, z1 = (f(q[i] for q in at) for i in (1, 2) for f in (min, max))

    def nest(q, left, right, low, high, r):
        spot = []
        for w, a, b, i, j, s in ((q.y, y0, y1, left, right, r), (q.z, z0, z1, low, high, 27)):     # its upper corners are square
            core = min(max(w, a + 27), b - 27)
            spot.append(a + i + r + (core - a - 27) / (b - a - 54) * (b - a - i - j - r - s) + (w - core) * (r if w < core else s) / 27)
        return spot
    for x, i, high, r in ((918, 0, 0, 27), (916, 26, 0, 20), (838, 26, 0, 20), (832.4, 28.2, 2.2, 18), (830, 34, 8, 16), (830, 62, 36, 10), (846, 68, 42, 8)):
        places = []                                         # x, how far in, how far down from the top, and how round the corners are
        for q in at:
            fade = min(i, 26) * step(q.z, 700, 850)
            y, z = nest(q, i - fade * (end < 0), i - fade * (end > 0), i, high, r)
            places.append((min(x, q.x - (4 if i == 0 else 6 if x > 900 else 12)), y, z))
        if x == 838:                                        # straight edges need no points from here on
            line, stay = fewer(bm, line, places)
            at = [at[k] for k in stay]
        else:
            line = carry(bm, line, places)
    bm.faces.new(line)
    p.add(bm, paint=PINK)
    window(p, end)

    # A bright strip runs under the windows, with a rubber lip between it and the glass, and another one inside.
    ys = [a + 11 + (b - a - 22) * k / 3 for k in range(4)]
    moulding(p, [(plan(y)[0] - DEEP(abs(y)), y, 868) for y in ys], (0, 0, 1), 12, 5, BRIGHT, foot=-1.7)
    line = sash(end)
    lip = [(6, -7), (6.5, 3), (12, 5), (18, 2), (20, -8)]
    low, high = (a + 27, b - 3) if end > 0 else (a + 3, b - 27)      # not over the step in the edge
    strip(p, [(863, low, 866), (863, high, 866)], (0, 0, 1), lip, BLACK)
    for y, look in ((low, -1), (high, 1)):
        flat(p, [(863 - i, y, 866 + k) for i, k in lip], (0, look, 0), BLACK)
    strip(p, [(863, line[0][0] - 10, 866), (863, line[-1][0] + 10, 866)], (0, 0, 1), [(21, -4), (22.5, 2.5), (28, 4), (33, 2), (35.5, -4), (35.5, -14), (32, -15)], BLACK)
    # The catch in its back edge.
    back = y0 + 26
    p.box((880, back - 1, 640), (54, 3, 88), 0, METAL)
    p.box((890, back - 1.6, 640), (22, 4, 46), 0, DARK)
    for z in (608, 672):
        bolt(p, (866, back - 2.4, z), 6.5, METAL, turned(x=90))
    if end > 0:                                             # its lock, and the plate that the mirror stands on
        p.turn((plan(-112)[0] - 4, -112, 712), [(12, 0), (12, 5), (10, 7), (8, 7), (7, 5.5), (0, 5.5)], BRIGHT, X, 14)
        p.box((plan(-112)[0] + 1.4, -112, 712), (2, 2.2, 8), 0, DARK)
        sail = soft([(640, 3), (838, 3), (640, 194)], [6, 6, 10], 3, closed=True)
        p.loft([[pane(y, h, out) for y, h in grow(sail, -d)] for d, out in ((0, -4), (0, 7.5), (1.2, 9.5), (4, 10.5))], PINK)
        p.slab(pane(681, 24, 13), oblong(54, 96, 26, 4), 9, 3.5, PINK, turned(y=70), steps=2)


def sash(end):
    """The line of a door's window: up at the back, forwards, and down again."""
    a, b, c, d = GLASSES[end]
    line = soft([a, d, c, b], [0, 26, 46 if end > 0 else 26, 0], 4)
    line[0], line[-1] = [tuple(q + (w - q) * 9 / 410 for q, w in zip(*two)) for two in ((a, d), (b, c))]
    return fine(line, 150)


def window(p, end):
    """The upper half of a door: a steel frame around the glass, a bright strip, and the rubber that holds the pane."""
    a, b, c, d = GLASSES[end]
    line = sash(end)
    path, look = [pane(*q) for q in line], [facing(pane, *q) for q in line]
    feet = [[pane(line[i][0], -14)] for i in (0, -1)]       # it stands in the door on two straight feet
    p.loft(rings_of([*feet[0], *path, *feet[1]], [look[0], *look, look[-1]], [(8, -19), (26, -19), (27, -17), (27, 9), (25, 14), (20.5, 16), (14.5, 16), (10, 14), (8, 9)]), PINK)
    p.loft(rings_of(path, look, [(9, -7), (9, 5), (-4, 7), (-9, 4), (-9, -4), (-4, -7)]), BLACK)
    moulding(p, path, look, 7, 6.5, BRIGHT, at=(6, 6), ends=False)
    side = lambda foot, top, h: foot[0] + (top[0] - foot[0]) * h / 410
    for out in (2.5, -2.5):
        grid = [[pane(side(a, d, h) + (side(b, c, h) - side(a, d, h)) * k / 3, h, out) for k in range(4)] for h in (2, 110, 215, 320, 407)]
        p.sheet(grid if out > 0 else grid[::-1], GLASS)


def openings(p):
    """What the doors close on: the posts between them, the sill, and a rubber lip all around."""
    p.moving = ''

    def pillar(levels, r, paint=PINK):                      # levels: height, back, front, inside, outside
        p.loft([[((e + o) / 2 + x, (c + d) / 2 + y, z) for x, y in oblong(o - e, d - c, r, 2)] for z, c, d, e, o in levels], paint)

    def half(side):
        pillar([(350, 849, 1000, 795, 914), (705, 849, 1000, 795, 914), (775, 859, 1000, 795, 914), (820, 869, 1000, 795, 900), (850, 875, 1000, 795, 878), (861, 877, 1000, 795, 850)], 9)
        pillar([(340, -1178, -1092, 680, 912), (705, -1178, -1092, 680, 914), (775, -1178, -1102, 680, 914), (820, -1178, -1112, 680, 900), (850, -1178, -1118, 680, 878), (861, -1178, -1119, 680, 850)], 9)
        pillar([(350, -226, -132, 800, 905), (372, -226, -132, 800, 905), (396, -204, -156, 800, 905), (780, -204, -156, 800, 905), (812, -204, -156, 800, 896),
                (836, -204, -156, 800, 884), (851, -204, -156, 800, 868), (859, -204, -156, 800, 852)], 8)
        p.box((806, -172, 580), (34, 104, 566), 7, PINK, steps=2)
        rings = []
        for y in (-1117, -600, 0, 500, 876):
            x = lambda z: HALF(abs(y)) - TUCK(z)
            rings.append([(a, y, z) for a, z in [(792, 288), (x(291) - 12, 287), (x(291) - 3, 289), (x(296), 296), (x(315), 315), (x(335), 335), (x(350), 350), (x(357) - 1.5, 357),
                                                  (x(361) - 8, 361), (908, 361), (904, 365), (900, 385), (893, 390), (792, 390)]])
        p.loft(rings, PINK)
        for line in ([(858, 725), (845.5, 712), (845.5, 392), (-152.5, 392), (-152.5, 838), (-164, 850)],
                     [(-196, 850), (-207.5, 838), (-207.5, 392), (-1088.5, 392), (-1088.5, 712), (-1101, 725)]):
            p.tube([(900, y, z) for y, z in soft(line, 16, 2)], 5, RUBBER, 5, ref=(1, 0, 0))
        for y in (850, -204):                               # the arms of the hinges
            for z in (480, 740):
                p.box((901, y, z), (56, 6, 46), 0, STEEL)
        for y in (-155, -1091):                             # the loops that the locks take hold of
            p.box((880, y, 640), (46, 4, 62), 0, STEEL)
            p.tube(soft([(880, y, 654), (880, y + 17, 654), (880, y + 17, 626), (880, y, 626)], 6, 2), 3.6, STEEL, 6, caps=False)
    both(p, half)


# ---------- front and back ----------

def lens(p, place, us, vs, high, paint, wave=None):
    """A lens with a soft edge. place(u, v, h) says where a point h above the car's skin is. wave(u, v): the ribs in it."""
    def h(u, v):
        near = min(u - us[0], us[-1] - u, v - vs[0], vs[-1] - v)
        k = min(near / high, 1)
        return high * sqrt(max(1 - (1 - k) ** 2, 0)) + (wave(u, v) * min(near / 9, 1) if wave else 0)
    p.sheet([[place(u, v, h(u, v)) for u in us] for v in vs], paint)


def face(p):
    """The front: four round lamps and a grille with real bars, all in one bright frame."""
    p.moving = ''
    y, z = 2268, 594
    ring = oblong(2 * 896, 2 * 98, 97.5, 8)
    p.slab((0, y - 22, z), ring, 44, 0, INK, turned(x=-90))
    path = [(a, y, z + b) for a, b in fine([*ring, ring[0]], 900)[:-1]]
    strip(p, path, (0, 1, 0), [(-10, -2), (-9.5, 9), (-4, 16), (3, 16), (8.5, 10), (10, 2), (10, -90)], CHROME, closed=True)
    for i in range(-8, 9):                                  # the bars
        moulding(p, [(i * 55, y, z - 97), (i * 55, y, z + 97)], (0, 1, 0), 21, 13, STEEL, ends=False)
    moulding(p, [(-516, y + 5, 586), (516, y + 5, 586)], (0, 1, 0), 25, 20, CHROME)
    across, up = [-80.6 + 161.2 * k / 24 for k in range(25)], (-1, -.94, -.78, -.45, 0, .45, .78, .94, 1)
    for x in (-798, -603, 603, 798):
        p.moving = ''
        p.turn((x, y, z), [(94, -3), (94, 9), (90.5, 18), (85, 20), (80, 14.5), (78.8, 4)], CHROME, Y, 34)
        # Upright ribs: each line of points runs from the lower edge of the glass to the upper one.
        p.moving = 'head lights'
        rows = []
        for k in up:
            rows.append([])
            for i, a in enumerate(across):
                b = k * sqrt(max(80.6 ** 2 - a * a, 9))
                r = min(hypot(a, b) / 80.6, 1)
                rows[-1].append((x - a, y + 9 + 28 * sqrt(1 - r * r) + (0, 3.4, 3.4)[i % 3] * (1 - r ** 6), z + b))
        p.sheet(rows, CREAM)
    p.moving = ''

    def half(side):                                         # the amber lamps in the sides
        hurt = side == 'left'
        us, vs = [1945.5, 1947, 1951, *(1957 + 7.6 * k for k in range(16)), 2077, 2081, 2082.5], [519.5, 521, 525, 533, 573, 581, 585, 586.5]
        lens(p, lambda u, v, h: on_skin(u, v, h - 1.5, hurt), us, vs, 8, AMBER, lambda u, v: (0, 2.2, 2.2)[int(round((u - 1957) / 7.6)) % 3] if 1955 < u < 2073 else 0)
        ring = frame(soft([(1942, 516), (2086, 516), (2086, 590), (1942, 590)], 9, 2, closed=True), 150)
        moulding(p, [on_skin(u, v, 0, hurt) for u, v in ring], [facing(lambda a, b: flank(a, b, hurt), u, v) for u, v in ring], 8, 5, CHROME, closed=True)
    both(p, half)


def tail(p):
    """The back: two lamps that go around the corner, the plate in its frame, a lock and the exhaust."""
    def half(side):
        s0, s1 = -along(702), -(SIDE + 66)
        us = [s0, s0 + 1.5, s0 + 5, s0 + 12, s0 + 60, s1 - 60, s1 - 34, s1 - 12, s1 - 5, s1 - 1.5, s1]
        low, tall = 490, 200
        vs = [low, low + 1.5, low + 5, *(low + 11 + 178 / 15 * k for k in range(16)), low + tall - 5, low + tall - 1.5, low + tall]
        p.moving = 'tail lights'
        lens(p, lambda u, v, h: on_skin(u, height(u, v), h - 1.5), us, vs, 13, RED, lambda u, v: (0, 5, 5)[int(round((v - low - 11) * 15 / 178)) % 3])
        p.moving = ''
        ring = [(u, height(u, v)) for u, v in frame(soft([(s0 - 5, low - 5), (s1 + 5, low - 5), (s1 + 5, low + tall + 5), (s0 - 5, low + tall + 5)], 12, 2, closed=True), 60)]
        moulding(p, [on_skin(u, v, 0) for u, v in ring], [facing(flank, u, v) for u, v in ring], 13, 10, CHROME, closed=True)
    both(p, half)
    p.moving = ''
    y, z = -2262, 559
    ring = soft([(-190, -84), (190, -84), (190, 84), (-190, 84)], 12, 3, closed=True)[::-1]
    strip(p, [(x, y, z + h) for x, h in ring], (0, -1, 0), [(-9, 16), (-8.5, 26), (-4.5, 30), (2, 30), (5, 26), (6, 18), (6, -6)], CHROME, closed=True)
    p.slab((0, y - 25.5, z), oblong(366, 156, 9, 2), 3, 0, '#F4CC78', turned(x=90))
    for x in (-125, 125):
        for h in (-62, 62):
            bolt(p, (x, y - 27, z + h), 7, CHROME, turned(x=90))
    p.turn((0, y, 690), [(17, -3), (17, 5), (14, 8), (11, 8), (10, 6), (0, 6)], CHROME, turned(x=90), 18)
    p.box((0, y - 7, 690), (2.6, 3, 12), 0, INK)
    p.tube(curve([(-430, -2336, 236), (-430, -2080, 236), (-430, -1990, 246), (-430, -1950, 290)], 3), 21, STEEL, 14, caps=False)
    p.turn((-430, -2336, 236), [(21.7, -3), (20, 4), (17, 2), (17, -50), (0, -50)], STEEL, turned(x=90), 14)


def bumper(p, end):
    """A wrapped steel bumper with soft ends, a rubber strip in its groove, and two rubber guards."""
    p.moving = ''
    line = [Vector(q) for q in ((962, 1996), (963, 2010), (964, 2050), (962, 2120), (956, 2180), (944, 2235), (924, 2284), (894, 2321), (850, 2345), (780, 2357), (620, 2362), (0, 2366))]
    line = [*line, *[Vector((-q.x, q.y)) for q in reversed(line[:-1])]][::end]
    path = [Vector((q.x, q.y * end, 342)) for q in line]
    cut = [(-58, -48), (-73, -45), (-79, -33), (-77, -18), (-68, -6), (-50, -1), (-20, 0), (-14.5, -5), (14.5, -5), (20, 0), (50, -1), (68, -6), (77, -18), (79, -33), (73, -45), (58, -48)]
    n, out, cuts = len(path), [], []
    for i in range(n):
        k = (.74, .93)[min(i, n - 1 - i)] if min(i, n - 1 - i) < 2 else 1
        cuts.append([(z * k, (y + 24) * k - 24) for z, y in cut])
        out.append((path[min(i + 1, n - 1)] - path[max(i - 1, 0)]).cross(Vector((0, 0, 1))).normalized())
    p.loft(rings_of(path, out, cuts), CHROME)
    cord = [(-14, -6), (-12.5, 0), (-9, 2.2), (9, 2.2), (12.5, 0), (14, -6)]
    sunk = [(z, y - 9) for z, y in cord]
    strip(p, path[2:-2], out[2:-2], [sunk, *[cord] * (n - 6), sunk], RUBBER)
    for x in (-551, 551):
        p.box((x, end * 2351, 350), (68, 50, 206), 16, RUBBER, steps=2)


# ---------- wheels ----------

def wheel_part(p, x, y):
    """The part that a wheel belongs to. A room may split the wheels off the car, so that they turn: then each is a part of its own."""
    for i, piece in enumerate(p.pieces):
        if i and 'wheel' in piece.ob.name:
            mid = sum(piece.points, Vector()) / len(piece.points)
            if hypot(mid.x - x, mid.y - y) < 260:
                return i
    return ''


def wheels(p):
    """A tyre with a round shoulder, three grooves and a raised ring on its side. The cover is a dish with twelve slots around
    it, and a rolled rim."""
    wall = [(112, 190), (118.5, 250), (123, 254), (123, 265), (115, 272)]
    tyre = [(118, 266), (112, 296), (103, 312), (88, 320), (62, 322), (54, 314), (46, 322), (8, 322), (0, 314), (-8, 322), (-46, 322), (-54, 314), (-62, 322),
            (-96, 318), (-113, 290), (-118, 262)]
    dish = [(138, 50), (142, 66), (143.5, 88), (141, 106), (135, 121), (130, 122.5)]
    rim = [(115, 157.5), (126, 161), (130, 171), (126, 185), (117, 194), (108, 197)]
    even = lambda n: [tau * k / n for k in range(n)]
    slots = [tau * (k + side) / 12 for k in range(12) for side in (-.185, -.165, .165, .185)]
    for y in (1427, -1554):
        for sign in (1, -1):
            p.moving = wheel_part(p, sign * 819, y)
            at = Vector((sign * 819, y, 322))
            place = lambda r, h, t: at + Vector((sign * h, r * cos(t), r * sin(t)))
            for profile, paint, n in ((tyre, RUBBER, 48), (wall, RUBBER, 40), (dish, CHROME, 36), (rim, CHROME, 40)):
                p.loft([[place(r, h, t) for t in even(n)] for h, r in profile][::-sign], paint, caps=False)
            bm, rows = bmesh.new(), []
            for r, deep in ((112, 0), (124, 0), (125.5, 10), (152.5, 10), (154, 0), (166, 0)):
                rows.append([bm.verts.new(place(r, 134 - (r - 112) * .27 - deep * (k % 4 in (1, 2)), t)) for k, t in enumerate(slots)])
            for i in range(5):
                for k in range(48):
                    ring = rows[i][k - 1], rows[i + 1][k - 1], rows[i + 1][k], rows[i][k]
                    bm.faces.new(ring[::sign]).material_index = i == 2 and k % 4 == 2
            p.add(bm, paint=CHROME, faces=lambda f: INK if f.material_index else CHROME)
            p.turn(at + Vector((sign * 139, 0, 0)), [(55, -4), (54, 6), (50, 9.5), (42, 9.5), (39, 7.5), (0, 10)], STEEL, X if sign > 0 else turned(y=-90), 24)
            flat(p, [place(265, -118.3, t) for t in even(24)], (-sign, 0, 0), INK)
    p.moving = ''


# ---------- under the hood, in the trunk and below ----------

def bays(p):
    p.moving = ''
    # The hood: a firewall, the wall behind the grille, dark sides and a dark floor.
    p.box((0, 954, 584), (1676, 172, 508), 8, PINK, steps=1)
    p.box((0, 2196, 589), (1328, 40, 386), 8, PINK, steps=1)
    p.box((0, 2190, 782), (52, 22, 3), 0, INK)
    flat(p, [(-646, 1038, 413), (646, 1038, 413), (646, 2178, 413), (-646, 2178, 413)], (0, 0, 1), BAY)
    # The trunk: carpet all around, and a wall behind the seat.
    p.box((0, -1356, 595), (1364, 472, 513), 8, PINK, steps=1)
    p.box((0, -2196, 630), (1328, 40, 304), 8, PINK, steps=1)
    p.box((0, -2190, 782), (52, 22, 3), 0, INK)
    flat(p, [(-646, -2180, 473), (646, -2180, 473), (646, -1590, 473), (-646, -1590, 473)], (0, 0, 1), CARPET)

    def half(side):
        for one, two, low, high, paint in ((1038, 2180, 413, 735, BAY), (-2180, -1590, 473, 735, CARPET)):
            flat(p, [(644, one, low), (644, two, low), (644, two, high), (644, one, high)], (-1, 0, 0), paint)
    both(p, half)
    # The floor under the whole car goes in at the wheels.
    ring = [(760, 2190), (760, 1816), (688, 1808), (688, 1046), (800, 1040), (800, -1165), (688, -1172), (688, -1935), (760, -1943), (760, -2190)]
    p.slab((0, 0, 303), soft([*ring, *((-x, y) for x, y in reversed(ring))], 16, 1, closed=True), 88, 10, RUBBER, steps=1)
    engine(p)


def cast(p, at, levels, paint, turn=Matrix()):
    """A cast part, from its cuts: height, width, depth and corner radius."""
    p.loft([[turn @ Vector((x, y, z)) + Vector(at) for x, y in oblong(w, d, r, 2)] for z, w, d, r in levels], paint)


def engine(p):
    """A big V engine under a round air cleaner, with what stands around it."""
    cast(p, (0, 1530, 0), [(400, 440, 600, 30), (470, 560, 680, 30), (540, 619, 691, 30), (590, 560, 660, 30), (605, 500, 640, 40)], BAY)
    for s in (-1, 1):
        tilt = turned(y=s * 22)
        cast(p, (s * 259, 1540, 606), [(-52, 168, 590, 20), (-34, 176, 597, 22), (20, 164, 584, 24), (38, 146, 566, 26), (45, 120, 540, 28)], STEEL, tilt)
        for i in range(4):
            y = 1350 + i * 123
            p.tube(curve([(s * 322, y, 640), (s * 300, y, 690), (s * 190, y, 706), (s * 110, y * .55 + 1318 * .45, 690), (s * 50, 1318, 655)], 2), 9, '#A5413C', 5, caps=False)
            p.box((s * 319, y, 632), (24, 26, 34), 0, RUBBER, tilt)
    p.turn((0, 1566, 0), [(120, 590), (249, 604), (254, 612), (254, 676), (264, 684), (264, 700), (254, 711), (226, 724), (150, 732), (0, 735)], [INK] * 3 + [STEEL] * 7, n=36)
    p.turn((0, 1566, 734), [(26, 0), (26, 5), (12, 8), (0, 9)], CHROME, n=14)
    p.box((0, 1566, 744), (46, 9, 12), 4, CHROME, turned(z=28), 1)
    p.turn((-253, 1267, 652), [(30, -20), (30, 14), (38, 18), (38, 34), (34, 38), (0, 38)], AMBER, n=16)
    # The radiator with its fan, the top hose and the cap.
    p.box((0, 2082, 540), (1126, 80, 292), 5, INK, steps=1)
    cast(p, (0, 2082, 0), [(660, 1150, 92, 22), (667, 1159, 106, 24), (698, 1159, 106, 24), (708, 1146, 90, 26), (712, 1120, 66, 26)], STEEL)
    p.turn((-310, 2083, 706), [(34, 0), (34, 12), (50, 14), (50, 24), (44, 29), (0, 29)], AMBER, n=18)
    p.tube(curve([(110, 1827, 575), (128, 1870, 640), (191, 1940, 686), (250, 2010, 686), (274, 2060, 662)], 3), 34, RUBBER, 10)
    p.turn((0, 2010, 560), [(0, 0), (44, 0), (44, 26), (0, 26)], STEEL, turned(x=90), 14)
    for k in range(5):
        t = tau * k / 5 + .3
        p.box((cos(t) * 88, 1996, 560 + sin(t) * 88), (112, 4, 58), 0, STEEL, turned(y=-degrees(t)) @ turned(x=28))
    # The battery and the bottle of coolant.
    p.box((-480, 1630, 526), (240, 373, 246), 10, INK, steps=1)
    p.box((-480, 1630, 652), (247, 389, 34), 8, STEEL, steps=2)
    for y, paint in ((1494, RED), (1767, RUBBER)):
        p.turn((-512, y, 666), [(36, 0), (36, 10), (22, 16), (20, 28), (0, 30)], paint, n=14)
        p.tube(curve([(-512, y, 688), (-548, y - 20, 694), (-590, y - 40, 640), (-600, y - 50, 520)], 3), 9, paint, 6)
    p.turn((491, 1374, 0), [(0, 412), (92, 412), (104, 426), (105, 590), (98, 622), (72, 641), (60, 646), (0, 646)], CREAM, n=24)
    p.turn((491, 1374, 640), [(63, 0), (63, 40), (57, 49), (30, 51), (0, 51)], '#428DC1', n=18)


# ---------- small things ----------

def fittings(p):
    for end in (1, -1):                                     # a bright bar on the lip of the hood and of the lid, with a dark hollow for the fingers
        p.moving = 'hood' if end > 0 else 'trunk'
        p.box((0, end * 2284, 764), (192, 17, 18), 7, BRIGHT, steps=2)
        for x in (-70, 70):
            p.box((x, end * 2275, 764), (20, 12, 12), 0, BRIGHT)
        p.box((0, end * 2264, 752), (226, 24, 5), 0, DARK)
    p.moving = ''
    # The antenna: straight once, and bent twice since.
    p.turn((782, 1103, deck(782, 1103) - 3), [(22, 0), (22, 5), (18, 9), (12, 11), (10, 26), (0, 28)], INK, n=16)
    mast = [Vector(q) for q in ((782, 1103, 890), (783, 1088, 1040), (784, 1073, 1192), (787, 1069, 1206), (795, 1061, 1212), (862, 991, 1270), (870, 981, 1281), (869, 973, 1296), (850, 921, 1430), (831, 870, 1566))]
    p.tube(mast, [5.5, 5.5, 5, 5, 5, 4.6, 4.6, 4.4, 4, 3.4], INK, 8, caps=False)
    p.ball((831, 870, 1571), 10.5, INK, 10)
    # The nozzles and the spindles of the wipers. The arms are the car's own machinery (car_washer.gd).
    for x in (-368, 244):
        p.box((x, 1034, deck(x, 1036) + 1), (26, 14, 8), 3, INK, steps=1)
    for x in (-116, 496):
        p.turn((x, 1017, 843), [(15, 0), (15, 6), (9, 10), (8, 16), (0, 18)], CHROME, n=10)
    # A dark crack in the paint. It bends back in the middle of the dent, and has a short branch there.
    for line, r in (([(44, 862), (27, 850), (13, 828), (2, 800), (-6, EDGE), (-2, 742), (6, 712), (14, 680)], (.7, 2.4, 3.6, 4.4, 4.6, 3.8, 2.6, .6)),
                    ([(-5, 776), (-22, 758), (-34, 730)], (2.4, 2.2, .6))):
        spots = [on_skin(DENT + y, v, .6, True) for y, v in line]
        p.tube([(-q.x, q.y, q.z) for q in spots], r, INK, 6)


@draw('pink_sedan')
def pink_sedan(p: Prop):
    """The family car: four doors, a hood and a trunk that open, round lamps, a dent and a bent antenna."""
    p.over_code = True                                      # marges_car.gd builds the car's skin again, so that it can be washed
    for end in (1, -1):
        p.moving = ''
        both(p, lambda side: wing(p, end, side))
        lid(p, end)
        ends(p, end)
        bumper(p, end)
        both(p, lambda side: door(p, end, side))
    roof(p)
    windows(p)
    openings(p)
    face(p)
    tail(p)
    wheels(p)
    bays(p)
    fittings(p)


@draw('front-porch/sedan door handle 1', 'front-porch/sedan door handle 2', 'front-porch/sedan door handle 3', 'front-porch/sedan door handle 4')
def door_handle(p: Prop):
    """A bowed bar on two bright feet, with a button to press. The door has a hollow behind it for the fingers."""
    out = -1 if p.pieces[0].ob.name[-1] in '12' else 1      # which side of the car it is on
    at = lambda x, y, z=0: Vector((p.mid.x + out * (x - 26), p.mid.y + y, p.mid.z + z))      # x: from the car outwards
    path = curve([at(4, -70), at(22, -69), at(37, -58), at(43, -30), at(44, 0), at(43, 30), at(37, 58), at(22, 69), at(4, 70)], 3)
    n = len(path)
    p.tube(path, [15.5 - 3.5 * abs(2 * i / (n - 1) - 1) for i in range(n)], 0, 14, flat=.5, ref=(0, 0, 1))
    chrome = '#D6DEE1', 'chrome'
    for y in (-69, 69):
        p.slab(at(5.75, y), oblong(34, 25, 12, 4), 11.5, 3, chrome, X)
    p.turn(at(46, -47), [(8, -3), (8, 3), (6.5, 5), (0, 5.6)], chrome, X if out > 0 else turned(y=-90), 18)
