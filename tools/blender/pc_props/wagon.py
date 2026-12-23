"""The orange station wagon in the garage: a big, soft American estate of the eighties.

Its sheet metal is made the way a car works makes it. panel() cuts a flat pattern, rolls the edges, and lays it on the
body. u and v are a place on the body, and w is how far a point stands out of it. The wings, the doors and the quarters all
lie on one body (flank), so the light runs over the gaps from lamp to lamp. The right side is drawn, and the left is its mirror.
"""
from bisect import bisect_right
from math import cos, pi, sin, tau

import bmesh
from mathutils import Matrix, Vector
from mathutils.geometry import delaunay_2d_cdt

from . import draw
from .kit import Prop, X, Y, curve, oblong, soft, turned

ORANGE, GLASS, CHROME, STEEL = '#FF832C', '#9CDDEA', '#D6DEE1', '#8794A6'
INK, RUBBER, BAY, CARPET = '#302532', '#453C4C', '#554351', '#66465A'
LENS, RED, GOLD, BARS, LEAD, BLUE = '#FFF0C2', '#C73E42', '#F6B537', '#FFB468', '#A5413C', '#428DC1'
BRIGHT, SEAL, TRIM = ('#D6DEE1', 'chrome'), ('#302A35', 'rubber'), ('#554351', 'dull_plastic')     # for the doors, which had paint and glass only
CREAM, AMBER, PALE, SATIN = ('#EADBC2', 'linen'), ('#F0962E', 'plastic'), ('#E8DEC8', 'rubber'), ('#9AA3AF', 'painted_metal')

AXLES = 1427, -1554
WING, FRONT, REAR, QUARTER = 875.5, (-158, 868), (-1106, -166), -1113       # where the panels begin and end along the car
BELT, FOOT, ROOF, CORNER = 852, 836, 1262, -2110                             # the edge of the sides, the frames of the windows, and the corner at the back
HANDLES = 6.5, -974.5                                                       # the room lays a box here on each door: a hand takes hold of it


def ease(a, b, t):
    """0 at a, 1 at b, and soft at both ends."""
    t = min(max((t - a) / (b - a), 0), 1)
    return t * t * (3 - 2 * t)


# ---------- sheet metal ----------

def inset(loop, d):
    """A closed line moved to its left, so an outline that runs anticlockwise shrinks."""
    loop, out = [Vector(q) for q in loop], []
    for i, q in enumerate(loop):
        a, b = (q - loop[i - 1]).normalized(), (loop[(i + 1) % len(loop)] - q).normalized()
        a, b = Vector((-a.y, a.x)), Vector((-b.y, b.x))
        out.append(q + (a + b) * d / max(1 + a.dot(b), .4))
    return out


def cut(lines, us, vs):
    """A flat pattern as triangles, with an edge along each of the lines u = us and v = vs. lines: its outline, then its holes."""
    low, high = (Vector([f(q[k] for q in lines[0]) for k in (0, 1)]) for f in (min, max))
    points, loops, strokes = [q for line in lines for q in line], [], []
    for line in lines:
        first = sum(map(len, loops))
        loops.append(range(first, first + len(line)))
    for axis, k in [*((0, u) for u in us), *((1, v) for v in vs)]:
        if low[axis] + 2 < k < high[axis] - 2:
            k = min((q[axis] for line in lines for q in line if abs(q[axis] - k) < 2), key=lambda c: abs(c - k), default=k)     # no sliver beside a corner
            strokes.append((len(points), len(points) + 1))
            points += [Vector((k, low.y - 5)), Vector((k, high.y + 5))] if axis == 0 else [Vector((low.x - 5, k)), Vector((high.x + 5, k))]
    points, _, faces, known, _, owners = delaunay_2d_cdt(points, strokes, [loops[0], *[h[::-1] for h in loops[1:]]], 0, 1e-3)
    corners = [i for i, own in enumerate(known) if own and min(own) < sum(map(len, loops))]
    into = list(range(len(points)))                         # a cut that meets the outline right beside a corner goes to that corner
    for i in into:
        if not known[i]:
            near = min(corners, key=lambda k: (points[k] - points[i]).length)
            into[i] = near if (points[near] - points[i]).length < 3 else i
    faces = [[into[i] for i in f] for f, own in zip(faces, owners) if list(own) == [0]]
    return points, [f for f in faces if len(set(f)) == 3]


def rolled(r, deep, steps=3):
    """The way of a rolled edge: (distance from the edge, height). It starts with a line that keeps the panel flat in the light.
    A corner of soft() is a bit tighter than its radius, so an outline needs corners of at least 3 r."""
    return [(2 * r, 0), *[(r * (1 - sin(k * pi / 2 / steps)), r * (cos(k * pi / 2 / steps) - 1)) for k in range(steps + 1)], (0, -deep)]


def facing(at, u, v):
    """The way straight out of a surface."""
    return (at(u + 2, v) - at(u - 2, v)).cross(at(u, v + 2) - at(u, v - 2)).normalized()


def lay(bm, at, lift, inward, left):
    """Bends a flat pattern onto the surface at(u, v), or onto its mirror on the left of the car."""
    side = -1 if inward else 1
    for vert in bm.verts:
        u, v, w = vert.co
        vert.co = at(u, v) + facing(at, u, v) * (lift + w * side)
        if left:
            vert.co.x = -vert.co.x
    if inward != left:
        bmesh.ops.reverse_faces(bm, faces=list(bm.faces))


def panel(p, paint, at, loop, holes=(), us=(), vs=(), r=5, deep=22, hem=None, cup=None, lift=0.0, thick=0.0, inward=False, left=False, steps=3):
    """Sheet metal on a surface at(u, v). loop: its outline, anticlockwise as seen from outside. us, vs: lines that cut it into
    pieces small enough to follow the surface. hem(u, v): another way for the edge there than rolled(r, deep). cup: (u, v, half
    its length, half its height, paint) of a hole that is a hollow for the fingers. lift: how far it lies above the surface.
    inward: it is seen from the other side. thick: it has a back that far behind it. left: on the left of the car."""
    if thick:                                               # the front turns around the edge and meets the back there
        panel(p, paint, at, loop, holes[bool(cup):], us, vs, hem=lambda u, v: [(5, 0)], lift=lift - thick, inward=True, left=left)
        hem = lambda u, v: [*rolled(r, thick - 5, steps), (5, -thick)]
    hem = hem or (lambda u, v: rolled(r, deep, steps))
    inside = lambda u, v: cup and abs(u - cup[0]) < cup[2] + 13 and abs(v - cup[1]) < cup[3] + 13
    way = lambda u, v: [*rolled(5, 24)[:5], (-2.5, -19), (-11, -25)] if inside(u, v) else hem(u, v)
    clean = lambda line: [q for i, q in enumerate(line) if (q - line[i - 1]).length > .02]
    lines = [clean([Vector(q) for q in line]) for line in (loop, *[h[::-1] for h in holes])]
    points, faces = cut([inset(line, way(*line[0])[0][0]) for line in lines], us, vs)
    bm = bmesh.new()
    verts = [bm.verts.new((*q, 0)) for q in points]
    for f in faces:
        bm.faces.new([verts[i] for i in f])
    bmesh.ops.delete(bm, geom=[v for v in verts if not v.link_faces], context='VERTS')
    follow = {}
    for e in bm.edges:
        if e.is_boundary:
            follow[e.link_loops[0].vert] = e.link_loops[0].link_loop_next.vert
    while follow:
        ring = [next(iter(follow))]
        while ring[-1] in follow:
            ring.append(follow.pop(ring[-1]))
        ring.pop()
        line = [v.co.xy for v in ring]
        out = [a - b for a, b in zip(line, inset(line, 1))]
        ways = [way(*q) for q in line]
        for k in range(1, len(ways[0])):
            new = [bm.verts.new((*(q + o * (w[0][0] - w[k][0])), w[k][1])) for q, o, w in zip(line, out, ways)]
            for i in range(len(ring)):
                bm.faces.new((ring[i], ring[i - 1], new[i - 1], new[i]))
            ring = new
        if inside(*line[0]):
            bm.faces.new(ring[::-1]).material_index = 1
    lay(bm, at, lift, inward, left)
    p.add(bm, paint=paint, faces=(lambda f: cup[4] if f.material_index else paint) if cup else None)


SOFT = [(-1, None), (-.66, .8), (0, 1), (.66, .8), (1, None)]                         # the section of a bright strip,
LIP = [(-1, None), (-.7, 1), (.7, 1), (1, None)]                                     # of a rubber one,
RING = [*LIP, (-1, None)]                                                            # and of a seal that is also seen from the inside


def bead(p, paint, at, line, w, h, lift=0.0, closed=False, left=False, foot=1.5, form=SOFT):
    """A moulding or a seal, w to each side and h high, laid along a line of (u, v) on a surface."""
    line, n = [Vector(q) for q in line], len(line)
    bm, rows = bmesh.new(), []
    for i, q in enumerate(line):
        on = ((line[(i + 1) % n] if closed or i + 1 < n else q) - (line[i - 1] if closed or i else q)).normalized()
        right, ends = Vector((on.y, -on.x)), [(q, 1)]
        if not closed and i in (0, n - 1):                      # a moulding has round ends
            ends = [(q, .15), (q + on * w * .6, 1)] if i == 0 else [(q - on * w * .6, 1), (q, .15)]
        for place, k in ends:
            rows.append([bm.verts.new((*(place + right * a * w * (.5 + .5 * k)), -foot if b is None else b * h * k - (1 - k) * foot)) for a, b in form])
    for i in range(0 if closed else 1, len(rows)):
        for j in range(1, len(form)):
            bm.faces.new((rows[i - 1][j - 1], rows[i - 1][j], rows[i][j], rows[i][j - 1]))
    lay(bm, at, lift, False, left)
    p.add(bm, paint=paint)


def dense(line, step):
    """A closed line with points no further apart than this, for a surface that is bowed."""
    out = []
    for i, q in enumerate(line):
        a, q = Vector(line[i - 1]), Vector(q)
        n = max(1, round((q - a).length / step))
        out += [a.lerp(q, k / n) for k in range(1, n + 1)]
    return out


def walk(points):
    """The place after s millimetres along a line. It runs on straight past both ends."""
    points, marks = [Vector(q) for q in points], [0.0]
    for a, b in zip(points, points[1:]):
        marks.append(marks[-1] + (b - a).length)

    def at(s):
        i = min(max(bisect_right(marks, s) - 1, 0), len(points) - 2)
        return points[i].lerp(points[i + 1], (s - marks[i]) / (marks[i + 1] - marks[i]))
    return at


def patch(a, b, c, d, r, steps=3):
    """An oblong from its four sides, with round corners."""
    return soft([(a, c), (b, c), (b, d), (a, d)], r, steps, True)


def moved(outline, x, y):
    return [(a + x, b + y) for a, b in outline]


def circle(u, v, r, n=28):
    return [(u + r * cos(tau * i / n), v + r * sin(tau * i / n)) for i in range(n)]


def beside(side):
    """Stands a flat plate up beside the car: its x runs along the car, its y up, its z outwards."""
    return Matrix(((0, 0, side), (side, 0, 0), (0, 1, 0)))


# ---------- the body ----------

# The section of the side: (x, z) from the sill, over the shoulder, to the edge of the hood.
section = walk(curve([(894, 270), (912, 302), (926, 366), (938, 446), (945, 530), (948, 612), (946, 690), (939, 746), (922, 796), (897, 834),
                      (872, BELT), (826, 861), (752, 865), (667, 866)], 6))


def tail(z):
    """Where the back of the car is at this height. It leans forward with the liftgate."""
    return -2337 + .3066 * max(min(z, 849) - 438, 0) + .4128 * max(z - 849, 0)


def flank(u, v):
    """The skin of the right side, u along the car and v up around its section. It turns the corner at both ends."""
    x, z = section(v)
    y = u
    x -= 10 * (u / 2350) ** 2
    if u > WING - 5:
        z -= 44 * (max(u - WING, 0) / 1475) ** 1.5 * ease(480, 800, z)
        z -= 15 * ease(1080, 1000, u) * ease(850, 790, x)            # a hollow at the foot of the windscreen
    if u > 2060:
        turn = (u - 2060) / 320 * pi / 2
        y, e = 2060 + 290 * sin(turn), 1 - cos(turn)
        x, z = x - 88 * e * (x - 667) / 281, z - 52 * e * ease(620, 830, z)
    if u < -2110:
        turn = min((-2110 - u) / 200, 1) * pi / 2
        y = -2110 + (tail(z) + 2110) * sin(turn)
        x -= 90 * (1 - cos(turn)) + max(-2310 - u, 0)
    return Vector((x, y, z))


def height(z, u=0):
    """The v where the side reaches this height."""
    a, b = 0, 800
    for _ in range(24):
        a, b = ((a + b) / 2, b) if flank(u, (a + b) / 2).z < z else (a, (a + b) / 2)
    return a


def gate_half(z):
    """Half the width of the liftgate."""
    return 661 + 17 * max(z - 849, 0) / 453


def house(u, v):
    """The walls around the windows. They lean in, and v is the height. The corner at the back leans forward and gets tighter
    to the top. In the flat pattern it runs straight up, so that it can be cut in even strips."""
    lean = .36 * (v - 854) * min(max((-1200 - u) / 700, 0), 1)
    x, y = 861 - .3625 * (v - 854), u + lean
    if u < CORNER:
        turn = min((CORNER - u) / 170, 1) * pi / 2
        y = CORNER + lean + (tail(v) - CORNER - lean) * sin(turn)
        x -= (90 - .167 * (v - 854)) * (1 - cos(turn)) + max(CORNER - 170 - u, 0)
    return Vector((x, y, v))


def house_end(v):
    """The u where that wall reaches the opening for the liftgate."""
    return CORNER - 170 - (861 - .3625 * (v - 854) - gate_half(v) - 6 - (90 - .167 * (v - 854)))


def top(x, y):
    """The roof: crowned across, and it bows down to both ends."""
    return Vector((x, y, 1406 - 60 * abs(x / 684) ** 3.4 - 62 * (max(y - 250, 0) / 298) ** 2.2 - 50 * (max(-1720 - y, 0) / 322) ** 2.2))


def lid(x, y):
    """The hood. Its edges lie level with the wings, a broad field stands up in the middle, and its nose rolls down."""
    turn = max(y - 2060, 0) / 320 * pi / 2
    z = 865 - 44 * (max(y - WING, 0) / 1475) ** 1.5 - 52 * (1 - cos(turn))
    return Vector((x, y if y < 2060 else 2060 + 293 * sin(turn), z + 17 * (1 - (x / 662) ** 2) + 7 * ease(410, 330, abs(x)) * ease(1060, 1150, y) * ease(2060, 1850, y)))


def rear(x, v):
    """The skin of the liftgate, seen from behind, with a soft bow."""
    return Vector((x, tail(v) - 9 * max(1 - (x / 664) ** 2, 0), v))


def screen(u, v):
    """The windscreen, seen from the front: u to the left, v up its slope."""
    return Vector((-u, 1009 - .754 * v, 846 + .657 * v))


def face_plate(u, v):
    """The upright front between the lamps, seen from the front."""
    return Vector((-u, 2334, v))


# The windows of one side, as outlines of (y, height): the frame, and the pane in it. Neighbours lean the same way.
post = lambda z, y=QUARTER: y + .136 * (z - 856)
rake = lambda z, y=868: y - 1.0998 * (z - 854)
WINDOWS = {
    'front': (soft([(-158, FOOT), (rake(FOOT) - 2, FOOT), (rake(ROOF) - 2, ROOF), (-158, ROOF)], [0, 0, 44, 20], 4, True),
              soft([(-122, 882), (rake(882) - 54, 882), (rake(1230) - 54, 1230), (-122, 1230)], [32, 26, 44, 32], 4, True)),
    'rear': (soft([(post(FOOT, -1106), FOOT), (-166, FOOT), (-166, ROOF), (post(ROOF, -1106), ROOF)], [0, 0, 20, 20], 4, True),
             soft([(post(882, -1068), 882), (-202, 882), (-202, 1230), (post(1230, -1068), 1230)], 34, 4, True)),
    'quarter': (soft([(house_end(ROOF), ROOF), (house_end(FOOT), FOOT), (post(FOOT), FOOT), (post(ROOF), ROOF)], [16, 0, 0, 16], 3, True),
                soft([(CORNER + 26, 882), (post(882) - 88, 882), (post(1230) - 84, 1230), (CORNER + 26, 1230)], [44, 38, 38, 44], 4, True))}
GATE_GLASS = soft([(-622, 884), (622, 884), (631, 1219), (400, 1239), (200, 1245), (-200, 1245), (-400, 1239), (-631, 1219)], [46, 46, 46, 0, 0, 0, 0, 46], 5, True)


def lipped(axle):
    """The edge of a wing. Over the wheel it stands out as a round lip."""
    edge = [(16, 0), (5, 0), (2.5, -.67), (.67, -2.5), (0, -5), (0, -12), (0, -30)]
    lip = [(16, 0), (11, 3.2), (7, 6.2), (3.2, 6), (.7, 3.2), (0, -2), (0, -32)]

    def way(u, v):
        z = flank(u, v).z
        k = ease(1.1, 1.03, ((u - axle) / 390) ** 2 + ((z - 301) / 412) ** 2) * ease(312, 372, z)
        return [(a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k) for a, b in zip(edge, lip)]
    return way


def wheel_arch(axle, low, n=18):
    """The bottom edge of a wing, from back to front over the wheel, with the radius of each corner."""
    line = [(y, height(z, y)) for y, z in ((axle - 370 * cos(a), 301 + 392 * sin(a)) for a in (pi * i / n for i in range(1, n)))]
    return [(axle - 370, low), *line, (axle + 370, low)], [24, *[0] * (n - 1), 24]


def sides(p, left):
    """What stands still of one side: the front wing, the rear quarter around the corner to the liftgate, and the sill."""
    belt, low, edge = height(BELT), height(272), 706.0
    rows = [height(z) for z in (460, 600, 700, 760, 796, 826)]
    while flank(1300, edge).x > 667:
        edge += 1
    line, bends = wheel_arch(AXLES[0], low)
    loop = soft([(WING, low), *line, (2380, low), (2380, edge), (WING, edge)], [24, *bends, 24, 24, 24], 3, True)
    panel(p, ORANGE, flank, loop, us=(1040, 1427, 1820, 1960, 2060, 2120, 2175, 2225, 2270, 2310, 2345), vs=[*rows, belt, belt + 60], hem=lipped(AXLES[0]), left=left)
    end = lambda v: -2310 - (flank(-2310, v).x - 667)
    back = [(end(v), v) for v in [low, *rows, belt]]
    line, bends = wheel_arch(AXLES[1], low)
    loop = soft([back[0], *line, (QUARTER, low), (QUARTER, belt), *back[:0:-1]], [24, *bends, 24, *[0] * 8], 3, True)
    panel(p, ORANGE, flank, loop, us=(-1554, -1940, -2110, -2145, -2180, -2215, -2250, -2280, -2310), vs=rows, hem=lipped(AXLES[1]), left=left)
    panel(p, ORANGE, flank, patch(REAR[0], FRONT[1], low, height(359), 16), us=(-450, 200), vs=(height(312),), left=left)
    outline, glass = WINDOWS['quarter']
    panel(p, ORANGE, house, outline, [glass], us=range(CORNER - 170, CORNER + 1, 34), thick=34, left=left)
    window(p, 'quarter', left)
    waist = belt - 1
    bead(p, BRIGHT, flank, [(u, waist) for u in (QUARTER - 4, -1500, -2110, -2150, -2190, -2230, -2270, -2310, end(waist) + 9)], 10, 8, 0, False, left)
    for a, b in ((884, 1112), (1744, 1950), (QUARTER - 6, -1238), (-1871, -1950)):
        strip(p, a, b, left)
    v, square = height(520), oblong(84, 30, 13, 3)
    for u, paint in ((2010, AMBER), (-2006, RED)):                     # a small lamp ends the rub rail at each corner
        panel(p, paint, flank, moved(square, u, v), us=(u,), r=4, deep=8, lift=5, left=left, steps=1)
        bead(p, BRIGHT, flank, moved(oblong(92, 38, 17, 3), u, v), 5, 6, 0, True, left)
    if left:                                                           # the flap over the filler cap
        spot = -2018, height(622, -2018)
        panel(p, SEAL, flank, circle(*spot, 59, 26), r=1.5, deep=2, lift=.4, left=left, steps=1)
        panel(p, ORANGE, flank, circle(*spot, 54, 26), r=3, deep=5, lift=3, left=left)


def web(p, side, y, x, low, gap, wide, r=0):
    """A plate across the body, from x outwards until just behind the skin. It closes a post, or the edge of a door."""
    line = [(x, low), *[(flank(y, height(z)).x - gap, z) for z in (low, 460, 560, 660, 740, 800, 832)], (862, 846), (x, 848)]
    p.slab((0, y, 0), [(side * a, z) for a, z in line], wide, r, ORANGE, turned(x=90), steps=1)


def window(p, name, left):
    """The pane of a side window in its rubber, with a thin bright strip around it."""
    glass, side = WINDOWS[name][1], -1 if left else 1
    lean = Matrix(((0, -side * .3408, side * .9401), (side, 0, 0), (0, .9401, .3408)))
    p.slab(Vector((side * 861, 0, 854)) + lean @ Vector((0, 0, -16)), [(side * house(*q).y, (q.y - 854) / .9401) for q in inset(glass, -7)], 5, 0, GLASS, lean)
    bead(p, SEAL, house, glass, 7, 7, -13, True, left, 6, RING)
    bead(p, BRIGHT, house, inset(glass, -9), 4.5, 3.5, 0, True, left)


def strip(p, a, b, left):
    """A piece of the rub rail along the side: rubber in a bright channel."""
    v, on = height(520), 7 if b > a else -7
    for paint, w, h, lift, back, form in ((BRIGHT, 15, 6, 0, 0, SOFT), (SEAL, 8.5, 5, 5, on, LIP)):
        a, b = a + back, b - back
        bead(p, paint, flank, [(a, v), ((a + b) / 2, v), (b, v)], w, h, lift, False, left, form=form)


def door(p, name, left):
    """A skin with a hollow for the fingers, a closed case behind it, and a frame around the window."""
    a, b = FRONT if name == 'front' else REAR
    side, c, grip = -1 if left else 1, HANDLES[name == 'rear'], height(721)
    hollow, foot = moved(oblong(212, 86, 27, 3), c, grip), height(378)
    outline = soft([(a, height(366)), (b, height(366)), (b, height(BELT)), (a, height(BELT))], [16, 16, 0, 0], 3, True)      # square where the frame stands on it
    panel(p, ORANGE, flank, outline, [hollow], (b - 300 if c > 0 else b - 420,), [height(z) for z in (460, 600, 780, 806, 832)],
          hem=lambda u, v: rolled(5, 62 if v < foot else 22), cup=(c, grip, 106, 43, ORANGE), left=left)
    bead(p, BRIGHT, flank, inset(hollow, -3), 4, 3, 0, True, left)
    p.stack((side * 920, c, 733), [(0, 160, 34, 15), (36, 176, 41, 18), (62, 178, 42, 18), (71, 172, 37, 17), (76, 156, 25, 11)], BRIGHT, 0, beside(side), 3)
    # The case. The lining that a script puts on the inside sits in its hollow.
    ends = (-122, 754) if name == 'front' else (-1019, -301)
    hem = lambda u, v: rolled(5, 24 if ends[0] - 14 < u < ends[1] + 14 and 406 < v < 834 else 36 if v < 400 else 12, 2)
    panel(p, ORANGE, lambda u, v: Vector((829, u, v)), patch(a + .7, b - .7, 378.5, 850, 16), [patch(*ends, 421, 819, 20)], hem=hem, inward=True, left=left)
    p.slab((side * 854, 0, 0), [(side * u, v) for u, v in patch(ends[0] - 12, ends[1] + 12, 409, 831, 0, 1)], 6, 0, TRIM, beside(side))
    for y in (a + 3.2, b - 3.2):
        web(p, side, y, 831, 377, 5, 4)
    outline, glass = WINDOWS[name]
    panel(p, ORANGE, house, outline, [glass], r=4.5, thick=32, left=left)
    window(p, name, left)
    bead(p, BRIGHT, flank, [(a + 4, height(BELT) - 1), (c, height(BELT) - 1), (b - 4, height(BELT) - 1)], 10, 8, 0, False, left)
    strip(p, a + 5, b - 5, left)
    if name == 'front':
        spot = flank(-104, height(652))
        p.turn((side * spot.x, spot.y, spot.z), [(0, -4), (11, -4), (11, 1.5), (9.5, 3), (7.5, 3), (7, 2), (0, 2)], BRIGHT, turned(y=90 * side), 14)      # the lock
        panel(p, BRIGHT, flank, moved(oblong(96, 44, 18, 3), 680, height(836)), us=(680,), vs=(height(836),), r=6, deep=18, lift=15, left=left)      # the foot of the mirror


# ---------- roof, hood and liftgate ----------

def roof(p):
    """One crowned sheet with a rolled edge over a drip rail, strips for the cases, and a rack of tubes on cast feet."""
    p.moving = ''
    brim = [(x, -2042 - 20 * abs(x / 676) ** 3) for x in (-560, -400, 0, 400, 560)]             # it is bowed like the top of the liftgate
    loop = soft([(-724, -2062), *brim, (724, -2062), (724, 548), (-724, 548)], [72, *[0] * 5, 72, 140, 140], 6, True)
    hem = lambda u, v: [(50, 0), *rolled(40, max(top(u, v).z - 1277 - (9 if v > 0 else -5) * ease(665, 590, abs(u)), 42), 4)[1:]]
    panel(p, ORANGE, top, loop, us=(-640, -520, -390, -200, 0, 200, 390, 520, 640), vs=(-1930, -1860, -1780, -1690, -700, 220, 310, 390, 460), hem=hem)
    rows = [[], [], [], [], []]                             # the roof has a back above the liftgate: it shows when that is open
    for x in (-692, -640, -400, -200, 0, 200, 400, 640, 692):
        y = -2044 if abs(x) > 690 else -2042 - 20 * min(abs(x / 676), .9) ** 3
        under = lambda d, w: top(x, y + d) - facing(top, x, y + d) * w
        for row, q in zip(rows, ((x, -2003, 1262), (x, -2006, top(x, -2006).z - 13), under(14, 13), under(2.5, 34), under(2.5, max(top(x, y).z - 1272, 42)))):
            row.append(q)
    p.sheet(rows, ORANGE)
    p.slab((0, -735, 1277), soft([(-717, -1275), (717, -1275), (717, 1275), (-717, 1275)], [60, 60, 133, 133], 5, True), 18, 0, ORANGE)
    p.slab((0, -735, 1265), patch(-664, 664, -1216, 1216, 90, 4), 6, 0, CREAM)
    for side in (-1, 1):
        bend = lambda x, y, r, way, n: [(side * (x + r * cos(a)), y + way * r * sin(a), 1274) for a in (pi * k / 12 for k in range(n))]
        p.tube([*bend(658, -1996, 69, -1, 6)[::-1], *bend(584, 408, 143, 1, 3)], 6.5, BRIGHT, 8)
        p.tube([(side * 672, 440, 1251), (side * 672, -1940, 1251)], 17, CREAM, 12)
        p.tube(soft([(side * 570, -1828, 1368), (side * 570, -1786, 1504), (side * 570, 224, 1504), (side * 570, 262, 1368)], 74, 5), 21, STEEL, 14)
        p.tube([(side * 570, -790, 1370), (side * 570, -790, 1500)], 15, STEEL, 12)
        for y in (-1826, -790, 260):
            up = Vector((0, 0, 1)).rotation_difference(facing(top, side * 570, y)).to_matrix()
            p.turn((side * 570, y, top(570, y).z), [(0, -5), (38, -5), (38, 3), (33, 8), (25, 12), (16, 24), (0, 24)], STEEL, up, 16, (1, 1 if y == -790 else 1.45))
        for y in (-1721, 147):
            p.tube([(side * 570, y - 25, 1504), (side * 570, y + 25, 1504)], 25.5, STEEL, 14)
    for y in (-1721, 147):
        p.tube([(-560, y, 1504), (560, y, 1504)], 18, STEEL, 14, caps=False)
    for x in (-400, -200, 0, 200, 400):
        bead(p, STEEL, top, [(x, y) for y in (-1660, -1480, -700, 60, 90)], 15, 7)


def hood(p):
    """A lid with a broad field and a bright spine. Its underside is a frame of pressed ribs over a felt mat."""
    p.moving = 'hood'
    panel(p, ORANGE, lid, patch(-662, 662, 1045, 2380, 16), us=(-560, -410, -370, -330, -160, 0, 160, 330, 370, 410, 560),
          vs=(1110, 1150, 1500, 1850, 1955, 2060, 2125, 2182, 2232, 2278, 2320, 2350), deep=24)
    bays = [patch(a, b, c, d, 44) for a, b, c, d in ((-560, -70, 1150, 1560), (70, 560, 1150, 1560), (-560, -70, 1630, 2050), (70, 560, 1630, 2050))]
    panel(p, ORANGE, lid, patch(-662, 662, 1045, 2380, 16), bays, (-500, -330, -160, 0, 160, 330, 500), (1595, 2100, 2180, 2260, 2320), r=6, deep=12, lift=-32, inward=True, steps=1)
    panel(p, BAY, lid, patch(-600, 600, 1110, 2090, 30, 2), us=(-300, 0, 300), vs=(1355, 1595, 1840), r=2, deep=3, lift=-20, inward=True, steps=1)
    p.box((0, 2331, 754), (232, 48, 26), 9, INK, steps=2)
    p.box((0, 2357, 764), (194, 25, 23), 10, CHROME)
    bead(p, CHROME, lid, [(0, y) for y in (1130, 1500, 1800, 2060, 2130, 2200, 2262)], 6, 5)
    p.tube(soft([(-26, 2262, 778), (-26, 2262, 738), (26, 2262, 738), (26, 2262, 778)], 12, 2), 5, STEEL, 8)
    for side in (-1, 1):
        p.box((side * 484, 1062, 838), (120, 38, 9), 3, STEEL, steps=1)


def liftgate(p):
    """The big door at the back, hung on two hinges in the roof."""
    p.moving = 'liftgate'
    crown = [(x, 1309 - 58 * abs(x / 676) ** 3.3) for x in (620, 520, 380, 200, 0, -200, -380, -520, -620)]
    loop = soft([(-676, 1251), (-661, 849), (-661, 440), (661, 440), (661, 849), (676, 1251), *crown], [16, 0, 16, 16, 0, 16, *[0] * 9], 4, True)
    hollow = moved(oblong(316, 78, 26, 4), 0, 701)
    panel(p, ORANGE, rear, loop, [hollow, GATE_GLASS], (-560, -400, -200, 0, 200, 400, 560), (640, 849), cup=(0, 701, 158, 39, INK), thick=34)
    bead(p, CHROME, rear, inset(hollow, -3), 4, 3, 0, True)
    bead(p, CHROME, rear, [(x, 852) for x in (-654, -440, -220, 0, 220, 440, 654)], 10, 8)
    p.box((0, -2284, 716), (280, 33, 32), 13, CHROME)
    for side in (-1, 1):
        p.box((side * 112, -2257, 716), (26, 40, 22), 8, CHROME, steps=2)
    p.turn(rear(0, 640), [(0, -4), (13, -4), (13, 2), (11, 4), (9, 4), (8, 2.6), (0, 2.6)], CHROME, turned(x=90 - 17), 16)
    p.slab(rear(0, 1064) + Vector((0, 21, 8)), [(x, (z - 1064) * 1.0818) for x, z in inset(GATE_GLASS, -7)], 5, 0, GLASS, turned(x=90 - 22.4))
    bead(p, SEAL, rear, dense(GATE_GLASS, 250), 7, 7, -13, True, False, 6, RING)
    bead(p, CHROME, rear, dense(inset(GATE_GLASS, -9), 210), 4.5, 3.5, 0, True)
    # Inside: the lining with its pull, the latch, and a gas strut along each edge. The upper joint of a strut sits on the
    # line of the hinges, so the strut is right at every angle.
    p.slab(rear(0, 646) + Vector((0, 57, 0)), patch(-600, 600, -170, 186, 40), 18, 7, TRIM, turned(x=90 - 17))
    p.box(rear(0, 760) + Vector((0, 70, -4)), (300, 22, 34), 10, SEAL, turned(x=-17), 2)
    p.box((0, -2293, 462), (92, 30, 40), 6, STEEL, steps=1)
    for x in (-640, 640):
        p.tube([(x, -2006, 1284), (x, -2098, 1000)], 9, INK, 12)
        p.tube([(x, -2098, 1002), (x, -2134, 890)], 4.5, CHROME, 10)
        p.box((x, -2140, 876), (16, 24, 30), 5, STEEL, steps=1)
    for x in (-420, 420):
        p.tube([(x - 46, -2024, 1300), (x + 46, -2024, 1300)], 9, ORANGE, 12)
        p.box((x, -2039, 1279), (56, 9, 44), 3, ORANGE, turned(x=-22.4), 1)


# ---------- the front and the back ----------

def bumper(p, end):
    """One chrome beam that sweeps around both corners, with a rubber pad. end: 1 in front, -1 at the back."""
    half = [Vector(q) for q in soft([(957, 2072), (966, 2441), (0, 2453)], 215, 8)]
    path = half + [Vector((-q.x, q.y)) for q in half[-2::-1]]

    def sweep(form, way, paint, middle):
        rings, last = [], len(way) - 1
        for i, q in enumerate(way):
            on = (way[min(i + 1, last)] - way[max(i - 1, 0)]).normalized()
            ends = [(1, 0)] if 0 < i < last else [(1, 0), (.95, 10), (.82, 19), (.56, 26)]        # both ends are pressed round
            for k, beyond in (ends if i else ends[::-1]):
                spot = q + on * (beyond if i else -beyond)
                ring = [(spot + Vector((on.y, -on.x)) * (middle[0] + (n - middle[0]) * k), middle[1] + (z - middle[1]) * k) for n, z in form]
                rings.append([(xy.x, xy.y * end, z) for xy, z in ring])
        p.loft(rings, paint)
    sweep(soft([(-128, 262), (-26, 262), (-2, 284), (0, 402), (-14, 421), (-128, 421)], [0, 16, 14, 14, 12, 0], 2), path, CHROME, (-64, 342))
    pad = [(-4, 330), (6, 332), (9, 339), (9, 365), (6, 372), (-4, 374)]
    if end > 0:
        sweep(pad, path[1:-1], RUBBER, (0, 352))
    else:                                                   # the lamps and the number plate sit in the middle of the rear one
        k = next(i for i, q in enumerate(path) if q.x < 850)
        sweep(pad, path[1:k], RUBBER, (0, 352))
        sweep(pad, path[-k:-1], RUBBER, (0, 352))
        p.box((0, -2386, 423), (1060, 66, 9), 3, RUBBER, steps=1)                                      # a step pad with ribs
        for k in range(5):
            p.box((0, -2362 - 12 * k, 428), (1036, 5, 4), 0, RUBBER)


def face(p):
    """The front: a painted panel with the grille and two round lamps, set back between the wings and under the hood."""
    p.moving = ''
    grille = moved(oblong(1030, 240, 26, 3), 0, 578)
    brow = [(x, lid(x, 2380).z - 9) for x in (660, 500, 320, 142, -142, -320, -500, -660)]
    brow[4:4] = [(122, 742), (-122, 742)]                               # a notch for the grip of the hood
    loop = soft([(-862, 268), (862, 268), (862, 759), *brow, (-862, 759)], [16, 16, 46, *[0] * len(brow), 46], 3, True)
    hem = lambda u, v: [(0, 0), (0, -30)][:1 + (abs(u) < 530)] if abs(u) < 840 and abs(v - 590) < 140 else rolled(5, 30)      # a frame hides the edge of each hole
    panel(p, ORANGE, face_plate, loop, [grille, *[circle(s * 697, 594, 132, 32) for s in (-1, 1)]], hem=hem)
    p.slab((0, 2300, 578), oblong(1060, 262, 20, 2), 12, 0, INK, turned(x=90))
    p.tube([(x, 2346, z) for x, z in moved(oblong(1038, 248, 30, 4), 0, 578)], 15, CHROME, 12, closed=True)
    for z in (517, 580, 643):
        p.box((0, 2347, z), (1006, 36, 26), 10, BARS)
    for k in range(-14, 15):
        p.box((k * 34, 2326, 578), (8, 30, 222), 0, STEEL)
    for s in (-1, 1):
        at = (s * 697, 2334, 594)
        p.moving = ''
        p.tube([(s * x, 2319, z) for x, z in ((655, 764), (745, 762), (785, 757), (812, 745), (832, 716))], 7, ORANGE, 6)      # between the panel and the wing
        p.box((s * 692, 2262, 560), (290, 112, 380), 20, INK, steps=1)                                 # closed behind the lamp
        p.turn(at, [(148, -8), (147, 12), (142, 26), (133, 33), (123, 28), (119, 8)], CHROME, Y, 40)
        p.turn(at, [(124, 8), (106, -20), (.4, -38)], INK, Y, 24)
        p.moving = 'head lights'                                                                       # a domed glass with upright ribs
        ribs = lambda u, v: Vector((s * 697 - u, 2386 - 32 * ((u * u + v * v) / 121 ** 2) ** 1.25 + 1.9 * cos(u * pi / 7.5), 594 + v))
        panel(p, LENS, ribs, circle(0, 0, 122, 32), us=[7.5 * k for k in range(-15, 16)], vs=(-70, 0, 70), hem=lambda u, v: [(0, 0)])


def back(p):
    """The lamps in the rear bumper: a red glass with ribs in a bright rim."""
    for x in (-687.5, -369.5, 369.5, 687.5):
        flat = lambda u, v: Vector((x + u, -2453, 338 + v))
        ribs = lambda u, v: Vector((x + u, -2455 - 6 * (1 - (u / 112) ** 4) * (1 - (v / 46) ** 4) - 1.4 * cos(v * pi / 5.6), 338 + v))
        p.moving = ''
        p.slab((x, -2446, 338), oblong(242, 109, 21, 3), 14, 0, INK, turned(x=90))
        bead(p, CHROME, flat, oblong(230, 97, 17, 3), 5, 6, 0, True)
        p.moving = 'tail lights'
        panel(p, RED, ribs, patch(-111, 111, -45, 45, 14), us=(-92, 92), vs=[5.6 * k for k in range(-7, 8)], hem=lambda u, v: [(0, 0)])
    p.moving = ''


# ---------- wheels ----------

def wheel(p, side, y):
    """A tyre with a round shoulder, two grooves and a pale ring, on a steel rim with a pressed hub cap."""
    turn, at, n = X if side > 0 else turned(y=-90), Vector((side * 700, y, 322)), 40
    p.moving = None
    tyre = [(196, 40), (214, 12), (302, 12), (321, 46), (322, 86), (314, 92), (322, 98), (322, 139), (314, 145), (322, 151),
            (320, 190), (312, 212), (299, 228), (280, 236), (264, 238), (224, 232), (199, 212)]
    p.turn(at, tyre, [PALE if q == (280, 236) else RUBBER for q in tyre[:-1]], turn, n)
    p.turn(at, [(.4, 74), (110, 74), (203, 36)], INK, turn, 20)
    p.turn(at, [(203, 212), (206, 228), (196, 236), (184, 212)], CHROME, turn, n)
    # The hub cap is one pressed sheet. Its ten windows are sunk and dark.
    form, bm = [(186, 214), (182, 230), (172, 237), (158, 238), (116, 245), (104, 251), (80, 254), (66, 263)], bmesh.new()
    rows = [[bm.verts.new((r * cos(tau * i / n), r * sin(tau * i / n), h)) for i in range(n)] for r, h in form]
    bands = [[bm.faces.new((a[j - 1], a[j], b[j], b[j - 1])) for j in range(n)] for a, b in zip(rows, rows[1:])]
    windows = [f for j, f in enumerate(bands[3]) if j % 4 < 2]
    bmesh.ops.inset_region(bm, faces=windows, thickness=5, depth=-9, use_even_offset=True, use_boundary=True)
    for f in windows:
        f.material_index = 1
    p.add(bm, at, CHROME, turn, lambda f: INK if f.material_index else CHROME)
    p.turn(at, [(0, 250), (72, 250), (68, 263), (60, 269), (0, 271)], STEEL, turn, 24)


def wheel_house(p, side, axle):
    """A closed tub over the wheel. Its edge hides behind the lip of the wing."""
    rows, n = [], 14
    for i in range(n + 1):
        a = pi * i / n
        row = [(x, axle + ry * cos(a), 294 + rz * sin(a)) for x, ry, rz in ((652, 30, 64), (652, 320, 349), (662, 358, 388), (690, 379, 409), (0, 379, 409))]
        row[-1] = (flank(axle, height(row[-1][2])).x - 9, *row[-1][1:])
        rows.append([(side * x, y, z) for x, y, z in (row if side > 0 else row[::-1])])
    p.sheet(rows, INK)


# ---------- between the panels ----------

def posts(p):
    """The windscreen, the posts that carry the roof, and the faces that the doors close on."""
    p.moving = ''
    pane = soft([(-820, -22), (820, -22), (686, 648), (-686, 648)], [0, 0, 58, 58], 4, True)
    p.slab((0, 1009, 846), pane, 5, 0, GLASS, Matrix(((-1, 0, 0), (0, -.754, .657), (0, .657, .754))))
    edge = soft([(805, 6), (674, 636), (-674, 636), (-805, 6)], 46, 4)
    bead(p, SEAL, screen, edge, 10, 5, 2, form=RING)
    bead(p, BRIGHT, screen, soft([(817, 6), (687, 649), (-687, 649), (-817, 6)], 58, 4), 5, 4, 6)
    # The rail above the glass follows the edge of the roof. It hangs lower at both corners, or you look up behind that edge from the seats.
    half = [[(y - back, z) for y, z in ((533 + out, 1262.5 - low), (542, 1268 - low), (541, 1286), (526, 1297), (500, 1297), (500, 1262.5 - low))]
            for back, out, low in ((0, 0, 0), (18, 4, 4), (33, 8.5, 4), (52, 8.5, 4))]
    p.loft([[(side * x, y, z) for y, z in ring] for side, way in ((-1, -1), (1, 1)) for x, ring in list(zip((580, 640, 662, 684), half))[::way]], ORANGE)
    p.box((0, -1984, 1257), (1404, 28, 38), 5, ORANGE, steps=1)
    for x in (-687, 687):                                                  # behind the corners of the liftgate
        p.box((x, -2016, 1256), (16, 34, 36), 0, ORANGE)
    for side in (-1, 1):
        rings = []
        for z in (838, 900, 1000, 1130, 1272):
            w, y, x = 808 - .3161 * (z - 846), 1018 - 1.148 * (z - 846), 861 - .3625 * (z - 854)
            line = [(x, rake(z) + 6), (x, y), (w, y), (w, y - 26), (x - 43, rake(z) + 22), (x - 43, rake(z) - 16), (x - 34, rake(z) - 16), (x - 34, rake(z) + 6)]
            rings.append([(side * a, b, z) for a, b in soft(line, [5, min(34, .8 * (x - w)), 3, 0, 0, 0, 0, 0], 3, True)[::side]])
        p.loft(rings, ORANGE)
        for y in (887, -1124.5):
            web(p, side, y, 784, 290, 15, 20, 3)
        p.box((side * 797, -162, 590), (50, 104, 560), 9, ORANGE, steps=1)
        for wide, y in ((70, lambda z: -162), (44, post)):                 # dark posts behind the frames of the doors
            p.loft([[(side * (861 - .3625 * (z - 854) - 53 + a), y(z) + b, z) for a, b in oblong(38, wide, 9, 2)] for z in (840, 1266)], INK)
        p.box((side * 836, -121, 314), (114, 1970, 88), 8, ORANGE, steps=1)
        p.box((side * 885, -121, 358), (34, 1970, 12), 0, ORANGE)
        p.tube([(side * 840, -1108, 361), (side * 840, 872, 361)], 8, RUBBER, 8)
        for y in (876, -106, -218, -1114):                                # the rubber that the doors press on
            p.tube([(side * (832 if y in (876, -1114) else 822), y, 380), (side * (832 if y in (876, -1114) else 822), y, 846)], 7, RUBBER, 8)
        for y, x in ((-140, 822), (-1117, 868)):                           # a loop for each latch
            p.tube(soft([(side * x, y - 12, 640), (side * (x + 24), y - 12, 640), (side * (x + 24), y + 12, 640), (side * x, y + 12, 640)], 8, 2), 4, STEEL, 6, caps=False)
        for z in (480, 730):
            p.tube([(side * 878, 869, z - 34), (side * 878, 869, z + 34)], 8, STEEL, 10)
            p.box((side * 858, 874, z), (44, 14, 54), 3, STEEL, steps=1)


def cowl(p):
    """The trough for the wipers between the hood and the windscreen, and the shelf behind the glass."""
    p.box((0, 1027, 814), (1332, 74, 18), 3, RUBBER, steps=1)
    for y in (1010, 1020, 1030):
        p.box((0, y, 825), (1290, 5, 9), 0, INK)
    p.tube([(-650, 1064, 826), (650, 1064, 826)], 7, SEAL, 8)
    p.loft([[(x, y, z) for y, z in ((780, 838), (1004, 838), (1000, 847), (978, 862), (930, 879), (800, 884), (780, 876))] for x in (-826, 826)], RUBBER)
    for x in (-380, 380):
        p.box((x, 922, 880.4), (430, 14, 4), 0, INK, turned(x=-3))
    out = Vector((0, .657, .754))
    for x in (-116, 496):                                                  # the spindles of the wipers, which a script builds
        p.turn(Vector((x, 1017, 852)) - out * 28, [(0, 0), (17, 0), (17, 8), (11, 12), (9, 21), (0, 21)], INK, turned(x=-41), 14)
    for x in (-368, 244):                                                  # the jets for the water
        p.turn((x, 1038, 830), [(0, 0), (7, 0), (6, 27), (8.5, 30), (8.5, 36), (5, 39), (0, 39)], INK, None, 10)


def cargo(p):
    """The load floor with its strips, the lined walls, the sill, and the rubber around the opening."""
    p.box((0, -1832, 451), (1300, 900, 46), 10, CARPET, steps=1)
    for x in (-440, -220, 0, 220, 440):
        p.box((x, -1820, 474.5), (18, 810, 5), 0, SATIN)
    p.box((0, -1329, 568), (1380, 98, 566), 14, BAY, steps=2)
    p.box((0, -2288, 380), (1350, 92, 106), 8, ORANGE, steps=2)
    p.box((0, -2283, 435), (1230, 50, 5), 0, SATIN)
    low = [(640, 440), (640, 712), (655, 734), (720, 738), (720, 440)]
    high = [(676, 730), (676, 840), (690, 855), (832, 866), (838, 852), (838, 730)]
    for side in (-1, 1):
        for form, paint in ((low, CARPET), (high, BAY)):
            p.loft([[(side * x, y or tail(z) + 46, z) for x, z in form] for y in (-1384, None)], paint)
        p.box((side * 742, -1274, 573), (194, 228, 574), 14, BAY, steps=1)                    # beside the back seat, in front of the wheel
        p.box((side * 810, -1146, 573), (82, 44, 570), 8, BAY, steps=1)
    ring = soft([Vector((s * (gate_half(z) + 6), tail(z) + 38, z)) for s, z in ((-1, 446), (1, 446), (1, 850), (1, 1251), (-1, 1251), (-1, 850))], [16, 16, 0, 10, 10, 0], 3, True)
    p.tube(ring, 12, RUBBER, 8, closed=True)


def under(p):
    """The floor from below: one plate with room for the wheels, the stubs of the axles and the exhaust."""
    notch = lambda y: [(884, y - 376), (688, y - 375), (661, y - 356), (650, y - 318), (650, y + 318), (661, y + 356), (688, y + 375), (884, y + 376)]
    half = [(700, -2330), (815, -2322), (843, -2294), (864, -2243), (876, -2180), (882, -2110), *notch(AXLES[1]),
            *notch(AXLES[0]), (882, 2117), (873, 2221), (850, 2301), (700, 2332)]
    p.slab((0, 0, 296), half + [(-x, y) for x, y in half[::-1]], 38, 0, RUBBER)
    for side in (-1, 1):
        for y in AXLES:
            p.tube([(side * 640, y, 322), (side * 765, y, 322)], 42, INK, 12)
    p.tube(curve([(240, 820, 236), (240, -300, 236), (300, -620, 232), (330, -1300, 232), (440, -1700, 232), (500, -2200, 236), (500, -2420, 238)], 2), 22, STEEL, 10)
    p.tube([(312, -720, 232), (318, -790, 232), (326, -1180, 232), (332, -1250, 232)], [30, 62, 62, 30], INK, 16, .62, (0, 0, 1))


# ---------- under the hood ----------

def bay(p):
    """The engine in its bay: everything keeps the place that it had."""
    p.box((0, 950, 570), (1600, 110, 540), 10, ORANGE, steps=1)
    p.box((0, 884, 570), (1560, 22, 500), 6, CARPET, steps=1)
    p.box((0, 1600, 368), (1352, 1260, 90), 0, BAY)
    # the cross member that the hood closes on, with the catch and two rubber stops
    brow = lambda x: lid(x, 2380).z - 9
    p.loft([[(x, y, z or brow(x) - d) for y, z, d in ((2306, 0, .5), (2297, 0, 0), (2222, 0, 0), (2207, 0, 9), (2200, 0, 26), (2200, 690, 0), (2306, 690, 0))] for x in (-652, -440, -220, 0, 220, 440, 652)], ORANGE)
    p.box((0, 2258, brow(0) + 1), (110, 58, 7), 3, STEEL, steps=1)
    p.box((0, 2262, brow(0) + 2.5), (70, 18, 6), 0, INK)
    for x in (-560, 560):
        p.turn((x, 2256, brow(x) - 2), [(0, 0), (19, 0), (17, 14), (11, 18), (0, 18)], RUBBER, None, 12)
    edge = [flank(u, 702) for u in (985, 1050, 1400, 1800, 2060, 2150, 2230, 2262)]
    for side in (-1, 1):                                                   # the inner wings, with a gutter below the edge of the hood
        across = edge[::-1] if side > 0 else edge
        rows = lambda form: [[(side * x, q.y, q.z - z if z < 100 else z) for q in across] for x, z in form]
        p.sheet(rows([(632, 400), (632, 78)]), BAY)
        p.sheet(rows([(632, 80), (634, 62), (642, 52), (656, 46), (670, 46), (673, 42), (673, 10)]), ORANGE)
    # the block with a cover on each bank, and the leads from the distributor
    p.box((0, 1530, 495), (619, 691, 220), 16, BAY, steps=2)
    p.box((0, 1560, 612), (250, 440, 50), 14, STEEL, steps=2)
    p.turn((0, 1240, 590), [(0, 0), (44, 0), (44, 74), (36, 92), (0, 96)], INK, None, 18)
    for s in (-1, 1):
        lean = turned(y=-12.6 * s)
        at = Vector((s * 259, 1540, 605))
        p.box(at, (176, 597, 117), 24, STEEL, lean)
        for x in (-34, 0, 34):
            p.box(at + lean @ Vector((x, 0, 60)), (12, 500, 7), 3, STEEL, lean, 1)
        for i in range(4):                                                 # they run beside each other along the cover, each to its plug
            y, x, a = 1360 + i * 123, 352 - i * 11, .5 + i * .65
            p.tube(curve([(s * 27 * sin(a), 1240 - 27 * cos(a), 676), (s * 40 * sin(a), 1240 - 40 * cos(a), 716), (s * 220, 1222 - 8 * i, 700), (s * (x - 14), 1262 - 8 * i, 660),
                          (s * x, 1330, 646), (s * x, y - 26, 640), (s * 352, y, 590)], 2), 7, LEAD, 6, caps=False)
    # the air cleaner, with its snorkel and a wing nut
    p.turn((0, 1566, 0), [(0, 596), (238, 596), (249, 608), (249, 682), (264, 684), (263, 700), (250, 711), (228, 717), (212, 730), (0, 733)],
           [INK] * 3 + [STEEL] * 6, None, 32)
    p.box((-96, 1890, 648), (124, 200, 60), 20, INK, steps=2)
    p.turn((0, 1566, 728), [(0, 0), (40, 0), (40, 5), (13, 8), (11, 19), (0, 20)], CHROME, None, 14)
    p.turn((-253, 1267, 646), [(0, 0), (28, 0), (28, 20), (38, 22), (38, 38), (31, 44), (0, 44)], GOLD, None, 18)
    # the fan in its shroud, the radiator and the hose
    fan = Vector((0, 2040, 520))
    p.turn(fan, [(166, 0), (166, 46), (156, 54), (150, 46), (150, 0)], INK, turned(x=90), 28)
    for i in range(6):
        a = turned(y=60 * i)
        p.box(fan + Vector((0, -66, 0)) + a @ Vector((84, 0, 0)), (124, 5, 54), 0, STEEL, a @ turned(x=28))
    p.turn(fan + Vector((0, -40, 0)), [(0, 0), (40, 0), (40, 60), (58, 64), (58, 110), (0, 110)], INK, turned(x=90), 18)
    p.box((0, 2082, 542), (1126, 94, 295), 6, INK, steps=1)
    p.box((0, 2082, 690), (1159, 106, 46), 16, STEEL, steps=2)
    p.turn((-310, 2083, 708), [(0, 0), (32, 0), (32, 8), (50, 10), (50, 20), (40, 26), (0, 27)], GOLD, None, 20)
    hose = curve([(110, 1827, 575), (128, 1862, 628), (191, 1940, 682), (240, 2010, 680), (274, 2075, 654)], 2)
    p.tube(hose, 42, RUBBER, 14)
    for a, b in ((1, 2), (6, 7)):
        p.tube([hose[a], hose[b]], 45, STEEL, 14)
    # battery, coolant and the brake servo
    p.box((-480, 1630, 520), (240, 373, 232), 12, INK, steps=1)
    p.box((-480.5, 1630, 648), (247, 389, 32), 9, STEEL, steps=2)
    for y in (1500, 1630, 1760):
        p.turn((-420, y, 660), [(0, 0), (17, 0), (17, 9), (12, 12), (0, 12)], INK, None, 12)
    for y, paint, way in ((1494, RED, [(-512, 1494, 690), (-560, 1400, 690), (-430, 1290, 640), (-330, 1240, 560)]),
                          (1767, RUBBER, [(-512, 1767, 690), (-570, 1840, 670), (-500, 1900, 560), (-330, 1860, 480)])):
        p.turn((-512, y, 656), [(0, 0), (36, 0), (36, 26), (26, 38), (0, 38)], paint, None, 16)
        p.tube(curve(way, 3), 10, paint, 8)
    p.turn((491, 1374, 0), [(0, 410), (94, 410), (105, 422), (105, 480), (101, 488), (105, 496), (105, 596), (94, 628), (52, 646), (0, 648)], LENS, None, 26)
    p.turn((491, 1374, 640), [(0, 0), (58, 0), (63, 6), (63, 42), (56, 51), (0, 51)], BLUE, None, 20)
    p.turn((-430, 1002, 640), [(0, 0), (106, 0), (120, 14), (120, 44), (98, 62), (52, 74), (46, 92), (0, 92)], INK, Y, 28)
    p.box((-430, 1140, 646), (64, 110, 46), 14, STEEL, steps=2)
    p.box((-430, 1140, 686), (78, 124, 44), 12, LENS, steps=2)


@draw('orange_wagon')
def orange_wagon(p: Prop):
    p.over_code = True                      # marges_car.gd puts its own glass and paint on the body when the game starts
    for left in (False, True):
        p.moving = ''
        sides(p, left)
        for name in ('front', 'rear'):
            p.moving = f"{name} {'left' if left else 'right'}"
            door(p, name, left)
    roof(p)
    hood(p)
    liftgate(p)
    face(p)
    back(p)
    posts(p)
    cowl(p)
    cargo(p)
    under(p)
    bay(p)
    for end in (1, -1):
        bumper(p, end)
    for side in (-1, 1):
        for axle in AXLES:
            p.moving = ''
            wheel_house(p, side, axle)
            wheel(p, side, axle)
