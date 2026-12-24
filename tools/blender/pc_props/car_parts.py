"""What both family cars are drawn with: soft lines, sheet metal with rolled edges, trims, and the parts that are the same
on every car. sedan.py and wagon.py use it.

x is to the right, y forwards and z up, in millimetres, as in the drawings themselves. A paint is what kit.py says.
"""
from bisect import bisect_right
from math import ceil, cos, degrees, hypot, pi, sin, sqrt, tau

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.geometry import delaunay_2d_cdt

from .kit import X, Y, curve, oblong, soft, turned

INK, RUBBER, CHROME, STEEL, GLASS = '#302532', '#453C4C', '#D6DEE1', '#8794A6', '#9CDDEA'
AMBER, BAY, RED, CREAM = '#F6B537', '#554351', '#C73E42', '#FFF0C2'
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


# ---------- panels and trims ----------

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
    # A triangle as thin as a hair looks anywhere, and the light on its corners with it. It gives its long side to its neighbour.
    longest = {max(face.edges, key=lambda e: e.calc_length()): face for face in bm.faces}
    thin = [e for e, face in longest.items() if not e.is_boundary and 2 * face.calc_area() < .06 * e.calc_length() ** 2]
    if thin:
        bmesh.ops.beautify_fill(bm, faces=list({face for e in thin for face in e.link_faces}), edges=thin, method='ANGLE')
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


def hem(bm, r, deep, stays=None, roll=((.634, .366), (1, 1))):
    """Rolls the open edge of a panel to the radius r and turns it in by `deep` (a number, or a function of the place),
    as pressed steel is. stays(place): edges that nobody sees stay open. roll: the bend as (outwards, down) points, as shares
    of r. A large one needs more of them. Answers the last line of points of each edge."""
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
        for side, down in (*roll, (1, None)):
            line = carry(bm, line, [q + o * r * side - n * (r * down if down else r + (deep(q) if callable(deep) else deep)) for q, o, n in places], closed)
        lines.append(line)
    return lines


def carry(bm, line, places, closed=True):
    """Goes on from an edge: one more row of faces, to these places."""
    new = [bm.verts.new(q) for q in places]
    for i in range(0 if closed else 1, len(line)):
        bm.faces.new((line[i], line[i - 1], new[i - 1], new[i]))
    return new


def fewer(bm, line, places):
    """Like carry(), but only the corners go on: one large face does for a straight edge. Answers them, and which ones they are."""
    n, at = len(line), [Vector(q) for q in places]
    stay = [i for i in range(n) if (at[i] - at[i - 1]).angle(at[(i + 1) % n] - at[i], 0) > .02]
    new = [bm.verts.new(at[i]) for i in stay]
    for k, b in enumerate(stay):
        run = [line[(b - j) % n] for j in range((b - stay[k - 1]) % n + 1)]
        bm.faces.new((*run, new[k - 1], new[k]))
    return new, stay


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


def capped(path, out, cut, r=14):
    """The same line for a cord that ends in a round cap: its path, the way out at each point, and a cut for each. Near the
    ends the cut gets as narrow as a circle of the radius r, and sinks to its foot."""
    foot, sizes = min(z for _, z in cut), [(1, 1)] * len(path)
    for _ in range(2):                                      # one end, and then the other
        far = np.cumsum([0, *((b - a).length for a, b in zip(path, path[1:]))])
        spot = lambda line, d: Vector([float(np.interp(d, far, [q[i] for q in line])) for i in range(3)])
        near, rest = (0, .12, .45, 1), [i for i, d in enumerate(far) if d > r * 1.2]
        caps = [(sqrt(max(1 - (1 - k) ** 2, .06)), min(k * 6, 1)) for k in near]
        path, out = [*(spot(path, k * r) for k in near), *(path[i] for i in rest)], [*(spot(out, k * r).normalized() for k in near), *(out[i] for i in rest)]
        path, out, sizes = path[::-1], out[::-1], [*caps, *(sizes[i] for i in rest)][::-1]
    return path, out, [[(w * wide, foot + (z - foot) * high) for w, z in cut] for wide, high in sizes]


def fine(path, most):
    """The same line with more points: none are further apart than this."""
    out = [path[0]]
    for a, b in zip(path, path[1:]):
        n = max(int(ceil(hypot(*(q - w for q, w in zip(a, b))) / most)), 1)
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


def flat(p, ring, look, paint):
    """One flat face that looks a certain way."""
    q = [Vector(w) for w in ring]
    n = sum(((a - q[0]).cross(b - q[0]) for a, b in zip(q[1:], q[2:])), Vector())
    bm = bmesh.new()
    bm.faces.new([bm.verts.new(w) for w in (q if n.dot(Vector(look)) > 0 else q[::-1])])
    p.add(bm, paint=paint)


def bolt(p, at, r, paint, turn=None):
    p.turn(at, [(r, 0), (r * .92, r * .4), (0, r * .5)], paint, turn, 8)


def lens(p, place, us, vs, high, paint, wave=None):
    """A lens with a soft edge. place(u, v, h) says where a point h above the car's skin is. wave(u, v): the ribs in it."""
    def h(u, v):
        near = min(u - us[0], us[-1] - u, v - vs[0], vs[-1] - v)
        k = min(near / high, 1)
        return high * sqrt(max(1 - (1 - k) ** 2, 0)) + (wave(u, v) * min(near / 9, 1) if wave else 0)
    p.sheet([[place(u, v, h(u, v)) for u in us] for v in vs], paint)


def cast(p, at, levels, paint, turn=Matrix()):
    """A cast part, from its cuts: height, width, depth and corner radius."""
    p.loft([[turn @ Vector((x, y, z)) + Vector(at) for x, y in oblong(w, d, r, 2)] for z, w, d, r in levels], paint)


# ---------- parts ----------

def wheel_part(p, x, y):
    """The part that a wheel belongs to. A room may split the wheels off the car, so that they turn: then each is a part of its own."""
    for i, piece in enumerate(p.pieces):
        if i and 'wheel' in piece.ob.name:
            mid = sum(piece.points, Vector()) / len(piece.points)
            if hypot(mid.x - x, mid.y - y) < 260:
                return i
    return ''


def tube_ring(place, profile, n):
    """The rings of a tyre or a cover. profile: (outwards, radius)."""
    return [[place(r, h, tau * k / n) for k in range(n)] for h, r in profile]


def wheel(p, at, sign, cover=None, n=48):
    """A wheel with its middle at `at`, that looks to the side `sign`: a tyre with three grooves and cuts across its shoulder,
    and a pressed bright cover. cover(p, place, at, sign) draws another one than slotted(). place(r, h, t): r from the axle,
    h outwards, t around. n: how many points the tread has around it. Its shoulder has half as many cuts."""
    p.moving = wheel_part(p, at.x, at.y)
    place = lambda r, h, t: at + Vector((sign * h, r * cos(t), r * sin(t)))
    wall = [(112, 193), (119, 200), (116.5, 210), (119.5, 249), (123.3, 256), (114.2, 285)]      # its foot stands out a little and guards the rim
    tyre = [(44, 313.5), (39, 322), (5, 322.6), (0, 314), (-5, 322.6), (-39, 322), (-44, 313.5), (-49, 322), (-98, 316.5), (-118, 262)]
    rim = [(115, 157.5), (127, 162), (130, 172), (124, 188), (108, 197)]
    p.loft(tube_ring(place, tyre, n)[::-sign], RUBBER, caps=False)
    p.loft(tube_ring(place, wall, 56)[::-sign], RUBBER, caps=False)
    p.loft(tube_ring(place, rim, 48)[::-sign], CHROME, caps=False)
    # The outer shoulder: blocks with a real cut between each two, 15 mm wide, with a dark floor. A cut leans a little, and
    # runs out on the side of the tyre.
    bm, cuts = bmesh.new(), [(tau * k / (n // 2), w, low) for k in range(n // 2) for w, low in ((-.024, 0), (-.018, 1), (.018, 1), (.024, 0), (pi / (n // 2), 0))]
    rows = [[bm.verts.new(place(r - deep * low, h, t + w + lean)) for t, w, low in cuts]
            for h, r, deep, lean in ((44, 313.5, 0, 0), (49, 322, 8, .002), (89, 320, 8, .010), (106, 309, 7, .018), (114.2, 285, 0, .026))][::sign]
    for one, two in zip(rows, rows[1:]):
        for k in range(len(cuts)):
            bm.faces.new((one[k - 1], one[k], two[k], two[k - 1])).material_index = k % 5 == 2
    p.add(bm, paint=RUBBER, faces=lambda f: INK if f.material_index else RUBBER)
    for k in range(n // 2):                                 # on the inner one they are only dark lines
        t = tau * (k + .5) / (n // 2)
        flat(p, [place(r + .5, h, t + d) for h, r, d in ((-52, 321.7, -.008), (-95, 316.9, 0), (-95, 316.9, .016), (-52, 321.7, .008))], (0, cos(t), sin(t)), INK)
    bm = bmesh.new()                                        # two fields of fine ribs on its side
    for k in range(24):
        t = (k % 12 - 5.5) * .034 + (k > 11) * pi + .6
        foot, top, last = ([bm.verts.new(place(r, h + up, t + w)) for r, h in ((216, 116.9), (243, 119))] for up, w in ((-.4, -.011), (1.5, 0), (-.4, .011)))
        for a, b in ((foot, top), (top, last)):
            bm.faces.new((a[0], a[1], b[1], b[0])[::sign])
    p.add(bm, paint=RUBBER)
    (cover or slotted)(p, place, at, sign)
    flat(p, [place(265, -118.3, tau * k / 24) for k in range(24)], (-sign, 0, 0), INK)
    p.moving = ''


def slotted(p, place, at, sign):
    """A wheel cover with twelve slots, a dish, a cap, and the valve in one of the slots."""
    dish = [(138, 50), (143, 58), (143.5, 66), (141, 74), (140.5, 98), (139, 108), (134, 120), (130, 122.5)]
    p.loft(tube_ring(place, dish, 48)[::-sign], CHROME, caps=False)
    slots = [tau * (k + side) / 12 for k in range(12) for side in (-.185, -.165, .165, .185)]
    bm, rows = bmesh.new(), []
    for r, deep in ((112, 0), (124, 0), (125.5, 10), (152.5, 10), (154, 0), (166, 0)):
        rows.append([bm.verts.new(place(r, 134 - (r - 112) * .27 - deep * (k % 4 in (1, 2)), t)) for k, t in enumerate(slots)])
    for i in range(5):
        for k in range(48):
            ring = rows[i][k - 1], rows[i + 1][k - 1], rows[i + 1][k], rows[i][k]
            bm.faces.new(ring[::sign]).material_index = i == 2 and k % 4 == 2
    p.add(bm, paint=CHROME, faces=lambda f: INK if f.material_index else CHROME)
    p.turn(at + Vector((sign * 139, 0, 0)), [(55, -4), (54, 6), (50, 9.5), (43, 9.5), (40, 6.5), (36, 6.5), (30, 9), (0, 11)], [CHROME] * 4 + [STEEL] * 3, X if sign > 0 else turned(y=-90), 24)
    t = tau * 2 / 12
    valve(p, place, t)


def valve(p, place, t):
    p.tube([place(135, 112, t), place(138, 122, t), place(140, 128, t)], 4.2, RUBBER, 7)
    p.tube([place(139.7, 127, t), place(142, 135, t)], 4.8, STEEL, 7)


def round_lamp(p, at, r, part, ribs=24, wave=3):
    """A round lamp that looks forwards: a bright ring, a bowl that mirrors, a bulb in a collar, and a ribbed glass over it.
    part: the moving part that shines (the bowl and the bulb). ribs, wave: how many lines of points the glass has across, and
    how deep its ribs are. The place needs a hole of radius r - .1 and 36 mm deep."""
    x, y, z = at
    p.moving = ''
    p.turn(at, [(r + 13.4, -3), (r + 13.4, 9), (r + 9.9, 18), (r + 4.4, 20), (r - .6, 14.5), (r - 1.8, 4)], CHROME, Y, 48)
    for a in (.6, 2.54, 4.71):                              # the small screws that hold the ring
        bolt(p, (x + (r + 7) * cos(a), y + 18.4, z + (r + 7) * sin(a)), 3.4, STEEL, Y)
    # Upright ribs: each line of points runs from the lower edge of the glass to the upper one.
    across, rows = [-r + 2 * r * k / ribs for k in range(ribs + 1)], []
    for k in (-1, -.91, -.62, 0, .62, .91, 1):
        rows.append([])
        for i, a in enumerate(across):
            b = k * sqrt(max(r * r - a * a, 9))
            far = min(hypot(a, b) / r, 1)
            rows[-1].append((x - a, y + 9 + 28 * sqrt(1 - far * far) + (0, wave, wave)[i % 3] * (1 - far ** 6), z + b))
    p.sheet(rows, GLASS)
    p.moving = part
    # The bowl is pressed in two steps, so its light and its dark lie in rings around the bulb.
    p.turn(at, [(r - 1.7, 8), (r * .955, -3), (r * .87, -13), (r * .745, -20.5), (r * .72, -24.5), (r * .56, -28), (r * .53, -31.5), (r * .30, -34)], BRIGHT, Y, 32)
    k = max(r / 85, 1)
    p.turn(at, [(r * .31, -34), (27 * k, -30), (23 * k, -24), (17 * k, -24)], BRIGHT, Y, 16)
    p.turn(at, [(17 * k, -30), (19 * k, -21), (18.5 * k, -13), (14 * k, -5), (8 * k, -1), (0, 0)], CREAM, Y, 16)
    p.moving = ''


def stay(p, part, at, hinge_line, angle, foot, top):
    """A gas strut that holds a lid. It moves with the lid, and its lower end comes to `foot` when that is wide open. at: x.
    hinge_line: the (y, height) that the lid turns around. angle: how far it opens, below zero if its edge at the back goes up.
    foot and top: (y, height), the first on the body, the other on the closed lid."""
    turn, (y, z) = Matrix.Rotation(-pi * angle / 180, 2), hinge_line
    low = Vector((y, z)) + turn @ (Vector(foot) - Vector((y, z)))
    a, b = Vector((at, *low)), Vector((at, *top))
    p.moving = part
    p.tube([a, a.lerp(b, .56)], 8, DARK, 10)
    p.tube([a.lerp(b, .55), b], 4, BRIGHT, 8)
    p.box(b + Vector((0, 0, 4)), (16, 30, 14), 3, METAL, steps=1)
    p.moving = ''
    side = 1 if at > 0 else -1
    if angle < 0:                                           # it ends in a pin, which moves along the wall of the trunk
        p.moving = part
        p.tube([a, a + Vector((side * 15, 0, 0))], 5, METAL, 6)
        p.moving = ''
        return
    p.turn((at + side * 24, *foot), [(0, 0), (6, 0), (6, 22), (9, 24), (9, 34), (0, 36)], STEEL, turned(y=-90 * side), 10)


def hinge(p, at, paint):
    """The fixed half of a door's hinge: a pin upright at `at`, and a leaf behind it that is bolted to the post. x is outwards."""
    x, y, z = at
    p.tube([(x, y, z - 27), (x, y, z + 27)], 5, paint, 6)
    p.box((x - 27, y - .9, z), (50, 1.6, 58), 0, paint)
    for k in (-18, 18):
        p.turn((x - 16, y - 1.7, z + k), [(4.5, 0), (3.6, 2), (0, 2)], paint, turned(x=90), 6)


STAMPED = [(-58, -48), (-73, -45), (-79, -33), (-77, -18), (-68, -6), (-50, -1), (-20, 0), (-14.5, -5), (14.5, -5), (20, 0), (50, -1), (68, -6), (77, -18), (79, -33), (73, -45), (58, -48)]


def bumper(p, end, line, z, guards, cut=STAMPED, cords=None, horns=True):
    """A wrapped steel bumper with soft ends, a rubber strip in its groove, two rubber guards, and its brackets behind.
    line: its right half from above as (x, y), from the side to the middle. guards: how far from the middle they are, and
    the brackets too. cut: another section of the steel, as (up, out) points. cords: where the rubber is, as (x, x) pairs from
    the left to the right, if it is not all around: the line needs two points close together at each end of a piece. horns:
    whether it has the guards."""
    line = [Vector(q) for q in line]
    line = [*line, *[Vector((-q.x, q.y)) for q in reversed(line[:-1])]][::end]
    path = [Vector((q.x, q.y * end, z)) for q in line]
    n, out, cuts = len(path), [], []
    for i in range(n):
        k = (.74, .93)[min(i, n - 1 - i)] if min(i, n - 1 - i) < 2 else 1
        cuts.append([(w * k, (y + 24) * k - 24) for w, y in cut])
        out.append((path[min(i + 1, n - 1)] - path[max(i - 1, 0)]).cross(Vector((0, 0, 1))).normalized())
    p.loft(rings_of(path, out, cuts), CHROME)
    for a, b in cords or [(-1e4, 1e4)]:
        on = [i for i in range(2, n - 2) if a - .1 <= path[i].x <= b + .1]
        strip(p, *capped([path[i] for i in on], [out[i] for i in on], [(-14, -6), (-12.5, 0), (-9, 2.2), (9, 2.2), (12.5, 0), (14, -6)]), RUBBER)
    front = max(q.y for q in line)
    for x in (-guards, guards):
        if horns:
            p.box((x, end * (front - 15), z + 8), (68, 50, 206), 16, RUBBER, steps=2)
        p.box((x, end * (front - 86), z - 4), (58, 96, 74), 5, INK, steps=1)


def exhaust(p, first, box, last, paint, r=21):
    """A pipe from the engine, the silencer, and the tail pipe with its open end. box: (its middle, length, width, height)."""
    at, long, wide, high = box
    p.tube(curve(first, 2), r, paint, 10, caps=False)
    rows = []
    for y, k in ((-.5, .55), (-.5, .9), (-.485, 1), (-.25, 1), (-.245, 1.03), (-.235, 1), (.235, 1), (.245, 1.03), (.25, 1), (.485, 1), (.5, .9), (.5, .55)):
        rows.append([(at[0] + a * k, at[1] - y * long, at[2] + b * k) for a, b in oblong(wide, high, high * .49, 3)])
    p.loft(rows, paint)
    p.tube(curve(last, 2), r, paint, 12, caps=False)
    p.turn(last[-1], [(r + .7, -3), (r - 1, 4), (r - 4, 2), (r - 4, -50), (0, -50)], paint, turned(x=90), 14)
    for x, y, z in (first[2], last[2], last[-3]):           # rubber hangers and clamps
        p.box((x, y, z + r + 8), (14, 16, 26), 3, RUBBER, steps=1)
        p.turn((x, y - 9, z), [(r + 3, 0), (r + 3, 18)], paint, turned(x=-90), 12)


def grip(p, at, neck, r, high, paint):
    """A filler cap: a neck, a rim with notches for the fingers, and a bar across the top to turn it by."""
    p.turn(at, [(neck, -20), (neck, high)], STEEL, n=16)
    p.loft([[(at[0] + (q - (3 if k % 4 > 1 else 0)) * cos(tau * k / 24), at[1] + (q - (3 if k % 4 > 1 else 0)) * sin(tau * k / 24), at[2] + high + z) for k in range(24)]
            for q, z in ((r - 2, 0), (r, 2), (r, 14), (r - 4, 18))], paint)
    p.box((at[0], at[1], at[2] + high + 21), (r * 1.5, 11, 14), 4, paint, turned(z=24), 1)


def engine(p):
    """A big V engine under a round air cleaner, with what stands around it."""
    cast(p, (0, 1530, 0), [(400, 440, 600, 30), (470, 560, 680, 30), (540, 619, 691, 30), (590, 560, 660, 30), (605, 500, 640, 40)], BAY)
    for s in (-1, 1):
        tilt = turned(y=s * 22)
        cast(p, (s * 259, 1540, 606), [(-52, 168, 590, 20), (-34, 176, 597, 22), (20, 164, 584, 24), (38, 146, 566, 26), (45, 120, 540, 28)], STEEL, tilt)
        for i in range(4):
            y = 1350 + i * 123
            p.tube(curve([(s * 322, y, 640), (s * 300, y, 690), (s * 190, y, 706), (s * 110, y * .55 + 1318 * .45, 690), (s * 50, 1318, 655)], 1), 9, '#A5413C', 5, caps=False)
            p.box((s * 319, y, 632), (24, 26, 34), 0, RUBBER, tilt)
    p.turn((0, 1566, 0), [(120, 590), (249, 604), (254, 612), (254, 676), (264, 684), (264, 700), (254, 711), (226, 724), (150, 732), (0, 735)], [INK] * 3 + [STEEL] * 7, n=30)
    p.turn((0, 1566, 734), [(26, 0), (26, 5), (12, 8), (0, 9)], CHROME, n=14)
    p.box((0, 1566, 744), (46, 9, 12), 4, CHROME, turned(z=28), 1)
    p.box((236, 1772, 662), (96, 236, 52), 12, INK, turned(z=-48), 1)                 # its snout, with a bright clamp
    p.box((228, 1765, 662), (102, 14, 58), 3, STEEL, turned(z=-48), 1)
    for k in range(3):                                      # clips around its lid, and a plain label
        t = tau * k / 3 + 1.2
        p.box((258 * cos(t), 1566 + 258 * sin(t), 690), (14, 26, 40), 3, CHROME, turned(z=degrees(t)), 1)
    p.box((-120, 1480, 734), (92, 44, 2), 0, CREAM, turned(z=-54))
    p.box((-120, 1480, 735), (80, 8, 2), 0, RED, turned(z=-54))
    # In front: the belt around its three wheels, and the generator.
    wheels = [(0, 470, 78), (222, 560, 44), (-150, 566, 52)]
    for x, z, r in wheels:
        p.turn((x, 1893, z), [(r + 6, 0), (r, 7), (r, 21), (r + 6, 28), (0, 24)], STEEL, turned(x=-90), 16)
    p.turn((222, 1770, 560), [(0, 0), (56, 0), (62, 10), (62, 102), (0, 112)], STEEL, turned(x=-90), 12)
    ring = [(x + r * cos(a), z + r * sin(a)) for (x, z, r), (one, two) in zip(wheels, ((-2.62, -.52), (-.52, 1.6), (1.6, 3.66))) for a in (one + (two - one) * k / 4 for k in range(5))]
    strip(p, [(x, 1907, z) for x, z in ring], [Vector((d - b, 0, a - c)) for (a, b), (c, d) in zip(ring[-1:] + ring[:-1], ring[1:] + ring[:1])], [(-7, 0), (-7, 5), (7, 5), (7, 0)], RUBBER, closed=True)
    p.tube(curve([(338, 1420, 560), (338, 1420, 690), (338, 1412, 716), (338, 1394, 722), (338, 1384, 706), (338, 1398, 694), (338, 1416, 700)], 1), 3.5, AMBER, 5, caps=False)      # the dipstick
    p.tube(curve([(-600, 1180, 600), (-300, 1215, 640), (40, 1212, 646), (300, 1225, 640), (560, 1200, 590)], 2), 9, INK, 6, caps=False)      # the loom
    grip(p, (-253, 1267, 652), 30, 36, 14, AMBER)
    # The radiator with its fan, the top hose and the cap.
    p.box((0, 2082, 540), (1126, 80, 292), 5, INK, steps=1)
    cast(p, (0, 2082, 0), [(660, 1150, 92, 22), (667, 1159, 106, 24), (698, 1159, 106, 24), (708, 1146, 90, 26), (712, 1120, 66, 26)], STEEL)
    grip(p, (-310, 2083, 700), 30, 40, 12, AMBER)
    hose = curve([(110, 1827, 575), (128, 1870, 640), (191, 1940, 686), (250, 2010, 686), (274, 2060, 662)], 3)
    p.tube(hose, 34, RUBBER, 10)
    p.tube(curve([(-108, 1838, 520), (-150, 1890, 480), (-262, 1960, 462), (-330, 2050, 462)], 2), 30, RUBBER, 8)      # the lower hose
    for i in (2, 10):                                       # clamps on the upper one
        way = Vector((0, 0, 1)).rotation_difference(hose[i + 1] - hose[i - 1]).to_matrix()
        p.turn(hose[i], [(34, -7), (37, -6), (37, 6), (34, 7)], STEEL, way, 12)
    for k in range(14):                                     # its fins
        strip(p, [(-520 + 80 * k, 2042.5, 406), (-520 + 80 * k, 2042.5, 674)], (0, -1, 0), [(-3, 0), (-3, 4), (3, 4), (3, 0)], STEEL)
    p.turn((0, 2010, 560), [(0, 0), (44, 0), (44, 26), (0, 26)], STEEL, turned(x=90), 14)
    for k in range(5):
        t = tau * k / 5 + .3
        p.box((cos(t) * 88, 1996, 560 + sin(t) * 88), (112, 4, 58), 0, STEEL, turned(y=-degrees(t)) @ turned(x=28))
    # The battery and the bottle of coolant.
    p.box((-480, 1630, 526), (240, 373, 246), 10, INK, steps=1)
    p.box((-480, 1630, 652), (247, 389, 34), 7, STEEL, steps=1)
    for k in range(6):                                      # its caps, the bar that holds it, and a plain label
        p.turn((-420, 1505 + 50 * k, 668), [(15, 0), (14, 7), (0, 8)], RUBBER, n=8)
    p.box((-480, 1630, 672), (266, 24, 7), 0, INK)
    for x in (-606, -354):
        p.tube([(x, 1630, 520), (x, 1630, 690)], 4, STEEL, 6)
        bolt(p, (x, 1630, 675), 11, STEEL)
    p.box((-520, 1692, 669.5), (76, 62, 2), 0, CREAM)
    p.box((-520, 1692, 670.5), (62, 12, 2), 0, RED)
    for y, paint in ((1494, RED), (1767, RUBBER)):
        p.turn((-512, y, 666), [(36, 0), (36, 10), (22, 16), (20, 28), (0, 30)], paint, n=14)
        p.tube(curve([(-512, y, 688), (-548, y - 20, 694), (-590, y - 40, 640), (-600, y - 50, 520)], 2), 9, paint, 6)
    p.turn((491, 1374, 0), [(0, 412), (92, 412), (104, 426), (105, 590), (98, 622), (72, 641), (60, 646), (0, 646)], CREAM, n=20)
    p.turn((491, 1374, 640), [(63, 0), (63, 40), (57, 49), (30, 51), (0, 51)], '#428DC1', n=18)
