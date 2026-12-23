"""The stage of the school's commons with its painted scenery, the hoop and its net, and the strings of paper boats and drawings."""
from math import atan2, cos, degrees, pi, radians, sin, sqrt, tau

import bmesh
from mathutils import Matrix, Vector

from . import draw
from .kit import Prop, arc, curve, oblong, soft, turned

FRONT = turned(x=90)                                                # a thing drawn flat stands up and looks at -y
SIDE = Matrix(((0, 0, 1), (1, 0, 0), (0, 1, 0)))                    # ... drawn as (y, z) and seen from +x
BOLT = ('#C3C9CF', 'steel')


# ---------- what they share ----------

def inset(line, d):
    """A closed outline of (a, b) points, moved inwards by d. A negative d moves it outwards. Where a corner is rounder than
    that, its points meet in one."""
    q = [Vector(a) for a in line]
    way = 1 if sum(a.x * b.y - b.x * a.y for a, b in zip(q, q[1:] + q[:1])) > 0 else -1
    out = []
    for a, b, c in zip(q[-1:] + q[:-1], q, q[1:] + q[:1]):
        one, two = (b - a).normalized(), (c - b).normalized()
        side = Vector((-one.y - two.y, one.x + two.x))
        out.append(b + side * (2 * d * way / max(side.length_squared, .6)))
    for _ in range(40):
        crossed = [j for j in range(len(q)) if (out[j] - out[j - 1]).dot(q[j] - q[j - 1]) < -1e-7]
        for j in crossed:
            out[j - 1] = out[j] = (out[j - 1] + out[j]) / 2
        if not crossed:
            break
    return out


def skin(p, rings, paint):
    """A closed body over rings of points. paint: a function of the band between two rings, and of the middle of a face."""
    bm = bmesh.new()
    rows = [[bm.verts.new(q) for q in ring] for ring in rings]
    for k, (one, two) in enumerate(zip(rows, rows[1:])):
        for j in range(len(one)):
            bm.faces.new((one[j - 1], one[j], two[j], two[j - 1])).material_index = k
    bm.faces.new(rows[0])
    bm.faces.new(rows[-1]).material_index = len(rows) - 2
    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=2e-3)
    p.add(bm, faces=lambda f: paint(f.material_index, f.calc_center_median()))


def panel(p, line, y, thick, paint, edge=(), rear=None, r=2.0, steps=2, flat=False):
    """A board cut along an outline of (x, z) points. It stands upright and looks at -y: its front lies at y, its back at
    y + thick. edge: the paints of the layers of its rim. rear: the paint of its back. flat: its back lies on something.
    A ring just inside the soft edge keeps the big faces flat in the light."""
    rear, edge = rear or paint, edge or (paint,)
    turn = [(r - r * sin(a), r - r * cos(a)) for a in (pi / 2 * k / steps for k in range(steps + 1))]
    deep = thick - (r if flat else 2 * r)
    rows = [(r + .8, 0, paint), *[(d, up, paint) for d, up in turn[:-1]]]
    rows += [(0, r + deep * k / len(edge), layer) for k, layer in enumerate(edge)]
    rows += [(0, thick, rear)] if flat else [*[(d, thick - up, rear) for d, up in reversed(turn)], (r + .8, thick, rear)]
    skin(p, [[(a.x, y + up, a.y) for a in inset(line, d)] for d, up, _ in rows], lambda k, _: rows[k][2])


def frame(p, outer, inner, y, high, paint, e=.4):
    """A painted line all the way around: it stands `high` in front of the plane y, between two outlines with the same number of points."""
    rows = [(outer, 0, -.3), (outer, 0, high - e), (outer, e, high), (outer, e + .8, high), (inner, -e - .8, high), (inner, -e, high), (inner, 0, high - e), (inner, 0, -.3)]
    p.loft([[(a.x, y - up, a.y) for a in inset(line, d)] for line, d, up in rows], paint, caps=False)


def hex_bolt(p, at, r, paint, turn=FRONT):
    """A hexagon head on its washer."""
    p.turn(at, [(0, -.5), (r * 1.55, -.5), (r * 1.55, r * .16), (r * 1.42, r * .26), (0, r * .26)], paint, turn, 24)
    p.turn(at, [(0, 0), (r, 0), (r, r * .82), (r * .86, r * .95), (0, r * .95)], paint, turn @ turned(z=13), 6)


def bead(p, at, way, r, big, main, paint, n=20):
    """The seam where a rod of radius r, that comes along `way`, is welded to a tube of radius `big`. `at` lies on the axis of the
    tube, which runs along `main`."""
    at, way, main = Vector(at), Vector(way).normalized(), Vector(main).normalized()
    up = way.cross(main).normalized()
    beside, out = up.cross(way), main.cross(up)
    if way.dot(out) < 0:
        out = -out
    rings = [[] for _ in range(4)]
    for ring, grow, back in zip(rings, (-.3, 1.4, 2.8, 3.4), (7, 4.4, 1.6, -1.4)):
        for k in range(n):
            q = beside * cos(k * tau / n) * (r + grow) + up * max(-big + .4, min(big - .4, sin(k * tau / n) * (r + grow)))
            ring.append(at + q - way * ((sqrt(big ** 2 - q.dot(up) ** 2) + q.dot(out)) / way.dot(out) + back))
    p.loft(rings, paint, caps=False)


# ---------- the hoop ----------

RING, LOOPS = 225, 11                       # the radius of the ring, and how many loops of the net hang on it
HANG = -18                                  # the height of the cord in its hook, under the middle of the ring


@draw('wall_hoop')
def wall_hoop(p: Prop):
    """A painted board on two welded wall frames, and a ring of round steel: a plate with four bolts, two struts, a web between
    them, and an open hook for each loop of the net."""
    white, teal, orange, grey = '#FBF8EE', '#4F8C94', '#E2683C', '#6F7A80'
    field = lambda w, h, r, z=280: [(x, y + z) for x, y in oblong(w, h, r, 8)]
    panel(p, field(1100, 800, 80), -130, 30, teal, r=7, steps=3)
    panel(p, field(1086, 786, 73), -131.4, 3, white, r=1, flat=True)
    frame(p, field(1030, 730, 55), field(970, 670, 35), -131.4, 1.1, teal)
    frame(p, field(500, 360, 12, 220), field(430, 290, 5, 220), -131.4, 1.1, teal)
    for x in (-300, 300):
        for z in (60, 420):                 # coach bolts go through the board into its frames
            p.turn((x, -131.4, z), soft([(13, -.5), (13, 1.6), (9, 5.4), (0, 6.4)], 3, 3), BOLT, FRONT, 24)
            p.box((x, -50, z), (30, 88, 30), 3, grey)
        for y in (-96, -4):
            p.box((x, y, 240), (40, 8, 520), 1.6, grey)
        p.tube([(x, -92, 96), (x, -8, 384)], 9, grey, 14, caps=False)
        for z in (12, 468):
            hex_bolt(p, (x, -8, z), 8, BOLT)

    panel(p, [(x, z - 12.5) for x, z in oblong(180, 95, 14, 4)], -140, 10.5, orange, r=2.5, flat=True)
    for x in (-72, 72):
        for z in (22, -45):
            hex_bolt(p, (x, -140, z), 7.6, BOLT)
    for side in (-1, 1):
        a, b = Vector((side * 68, -139, 0)), Vector((side * 102.3, -327.5, 0))
        along = (b - a).normalized()
        p.tube([a, b], 9, orange, 16, caps=False)
        p.turn(a, [(14, 0), (13, 3), (10.4, 5.4), (8.8, 8)], orange, along.to_track_quat('Z', 'Y').to_matrix(), 20)
        bead(p, b, along, 9, 11, (202.5, side * -102.3, 0), orange)
    web = [(-68, -139), (68, -139), (86, -238), *[(x, -238 + 48 * cos(x / 86 * pi / 2)) for x in range(76, -77, -8)], (-86, -238)]
    p.slab((0, 0, 0), soft(web, [0, 0, 3, *[0] * 20, 3], 2, closed=True), 7, 1.4, orange)
    p.slab((0, 0, 0), soft([(-139, 0), (-139, -52), (-146, -52), (-182, -6), (-182, 0)], [0, 0, 5, 5, 0], 3, closed=True), 8, 1.4, orange, SIDE)
    circle = [(RING * cos(k * tau / 80), -530 + RING * sin(k * tau / 80), 0) for k in range(80)]
    p.tube(circle, 11, orange, 16, ref=(0, 0, 1), closed=True)
    for k in range(LOOPS):
        a = k * tau / LOOPS - pi / 2
        hook = [(5, -7), (7.4, -14), *[(7.6 * cos(t), HANG + 7.6 * sin(t)) for t in (-pi * i / 8 for i in range(9))], (-8.6, -12.6)]
        p.tube([(cos(a) * (RING + out), -530 + sin(a) * (RING + out), z) for out, z in hook], 3, orange, 10, ref=(-sin(a), cos(a), 0))


@draw('hoop_net')
def hoop_net(p: Prop):
    """Eleven lengths of thick cord. Each hangs over a hook of the ring, and is lashed to its neighbours on the way down, left
    and right in turn. The ends below the last lashing are free."""
    cord = '#F7F4EA'
    rows = [(200, -90), (172, -180), (152, -270), (150, -341)]
    near = 3.4                              # half the distance of the two cords in a lashing

    def at(turn, r, z, beside=0.0):
        a = turn * tau / LOOPS + beside / r
        return Vector((r * cos(a), r * sin(a), z))
    turns = [(0, -6), (.83, -6.8), (1, -4.5), (1, -2.3), (.83, 0), (1, 2.3), (1, 4.5), (.83, 6.8), (0, 6)]       # two, of the lashing cord
    for k in range(LOOPS):
        down = []
        for s in (1, -1):
            line = []
            for j, (r, z) in enumerate(rows):
                spot, beside = (k + s / 2, -s * near) if j % 2 == 0 else (k, s * near)
                line += [at(spot, r + (0 if j == 3 else .5), z + 8, beside), at(spot, r, z - 8, beside)]
            down.append([*line, at(k, 151, -359, s * 7.5)])
        top = [at(k, RING, HANG - 5.6 + 6 * cos(a), 6 * sin(a)) for a in (.95, .65, .33, 0, -.33, -.65, -.95)]
        p.tube([*down[0][::-1], *top, *down[1]], 4.4, cord, 10, ref=(0, 0, 1))
        for j, (r, z) in enumerate(rows):
            spot = k + (j % 2 == 0) / 2
            p.turn(at(spot, r, z), [(q * 10.4, h) for q, h in turns], cord, turned(x=9, y=(15, 15, 7, 0)[j], z=spot * 360 / LOOPS), 12, oval=(.66, 1))
    p.ball((RING, 0, 0), 3, cord, 6)                                     # hidden in the ring: the old net began there, and its box stays


# ---------- the painted scenery ----------

WOOD = '#C98F5A'                            # plain ply and battens
PLY = (WOOD, ('#A9713F', 'pine'), WOOD, ('#A9713F', 'pine'), WOOD)     # the layers of a sheet, seen at its edge


def brace(p, x, low, high, long=298):
    """What holds a flat up from behind: an upright batten, a foot on the floor, and a strut between them."""
    p.box((x, 12.5, (low + high) / 2), (40, 25, high - low), 2.5, WOOD)
    foot = [(x - 20, 24.5), (x + 20, 24.5), (x + 20, long), (x - 20, long)]
    p.slab((0, 0, (low + 25) / 2), soft(foot, [0, 0, 13, 13], 4, closed=True), 25 - low, 2.5, WOOD)
    top = min(high - 40, 560)
    reach = 250 if top > 300 else 205
    p.slab((x, 0, 0), [(23, top), (23, top - 44), (reach - 34, 23), (reach, 23)], 22, 2, WOOD, SIDE)
    for z in (top + 16, (low + 25 + top) / 2 - 20):
        p.screw((x, 25, z), 5.5, BOLT, turned(x=-90))
    p.screw((x, long - 14, 25), 5.5, BOLT)


def puff(discs, middle, n=120):
    """The outline around discs (x, z, radius) that lie over each other, as seen from the middle, with soft hollows."""
    out = []
    for k in range(n):
        way, far = Vector((cos(k * tau / n), sin(k * tau / n))), 0
        for x, z, r in discs:
            q = Vector((x, z)) - Vector(middle)
            deep = r * r - q.length_squared + way.dot(q) ** 2
            if deep > 0:
                far = max(far, way.dot(q) + sqrt(deep))
        out.append(Vector(middle) + way * far)
    for _ in range(2):
        out = [(a + 2 * b + c) / 4 for a, b, c in zip(out[-1:] + out[:-1], out, out[1:] + out[:1])]
    return out


def fir(p, x, z, s, low, trunk, green):
    """Three skirts of ply, each in front of the one below it, on a trunk that goes down to `low`."""
    panel(p, [(x + u, (z + 130 * s + low) / 2 + v) for u, v in oblong(50 * s, z + 130 * s - low, 11 * s, 3)], -33, 16, trunk, r=3.5, flat=True)
    for k, (foot, wide, tip) in enumerate(((80, 170, 330), (212, 135, 455), (344, 99, 582))):
        skirt = [(-wide, foot), (-wide * .5, foot - 13), (wide * .5, foot - 13), (wide, foot), (wide * .43, (foot + tip) / 2 - 6), (0, tip), (-wide * .43, (foot + tip) / 2 - 6)]
        panel(p, soft([(x + u * s, z + v * s) for u, v in skirt], [q * s for q in (17, 300, 300, 17, 500, 15, 500)], 5, closed=True), -39 - 6 * k, 22 + 6 * k, green, r=5, steps=3, flat=True)


def tuft(p, x, z, s, y, paint):
    """Five soft blades of grass, cut out in one piece."""
    blades = [(-52, 0), (-68, 46), (-35, 22), (-31, 74), (-10, 30), (4, 96), (16, 31), (39, 70), (38, 22), (70, 40), (52, 0)]
    panel(p, soft([(x + u * s, z + v * s) for u, v in blades], [q * s for q in (14, 7, 7, 7, 7, 7, 7, 7, 7, 7, 14)], 4, closed=True), y, 8, paint, r=2.5, flat=True)


@draw('scenery_hills')
def scenery_hills(p: Prop):
    """A sheet of ply painted as the sky, and everything that stands in front of it cut out of thinner ply: two hills, the sun
    with its rays, clouds and fir trees."""
    cloud, sun, green, dark, trunk, sky = '#FBF6E8', '#E8B23A', '#5E9E5A', '#477C44', '#6E4726', '#CDE7EC'
    line = [(-2450, 0), (2450, 0), (2450, 2150), (-2450, 2150)]
    panel(p, soft(line, [20, 20, 250, 250], 16, closed=True), -18, 18, sky, PLY, WOOD, r=3)
    far = lambda x: 880 + 200 * sin(x * .0015 + 1)
    near = lambda x: 600 + 140 * sin(x * .0022 + 4)
    for hill, y, thick, paint in ((far, -28, 12, green), (near, -38, 22, dark)):
        panel(p, [(-2447, 3), (2447, 3), *[(x, hill(x)) for x in (2447 - 4894 * k / 72 for k in range(73))]], y, thick, paint, (WOOD,), r=4, flat=True)
    p.turn((1250, -18, 1480), [(0, -2), (300, -2), *soft([(300, 0), (300, 14), (268, 16), (260, 11), (252, 16), (190, 19), (110, 21), (0, 22)], [0, 9, 2, 3, 2, 0, 0, 0], 3)], sun, FRONT, 96)
    for k in range(12):
        a = k * tau / 12
        ray = [(1250 + cos(a) * (430 + u) - sin(a) * v, 1480 + sin(a) * (430 + u) + cos(a) * v) for u, v in oblong(120, 45, 20, 5)]
        panel(p, ray, -29, 12, sun, r=6, steps=3, flat=True)
    for x, z, s in ((-1350, 1620, 1), (-100, 1800, .7), (2020, 1860, .55)):
        discs = [(-220, 0, 130), (0, 50, 180), (220, 0, 140), *[(u, -60, 70) for u in range(-260, 281, 20)]]
        panel(p, [(x + a * s, z + b * s) for a, b in puff(discs, (10, -40))], -33, 16, cloud, r=9, steps=4, flat=True)
    for x, z, s in ((-1900, 920, 1), (-1550, 900, .75), (550, 840, .9), (2000, 900, .8)):
        fir(p, x, z, s, min(z - 120, far(x) - 45), trunk, dark)
    for x, z, s in ((-1885, 636, .8), (562, 712, .9), (260, 905, .8), (1130, 815, 1), (-2290, 590, .7)):
        tuft(p, x, z, s, -34, dark)
    for x, z, s in ((-2130, 385, 1.1), (-1500, 540, .9), (720, 375, 1), (1390, 560, 1.1), (2230, 505, .9)):
        tuft(p, x, z, s, -44, green)
    for x, z in ((-1985, 455), (1180, 470), (1960, 590)):
        panel(p, puff([(x + 27 * cos(k * tau / 5 + .3), z + 27 * sin(k * tau / 5 + .3), 21) for k in range(5)], (x, z), 60), -46, 10, cloud, r=4, flat=True)
        p.ball((x, -45, z), (15, 7, 15), sun, 20)
    for x in (-1800, 0, 1800):
        brace(p, x, 0, 1800)


@draw('scenery_boat')
def scenery_boat(p: Prop):
    """The paper boat of the school, cut out of ply: a black sheet, and on it a panel for each side of the folded paper. The hull
    has a black sheet of its own in front of the sail, so the line around it is whole."""
    ink, white, shade = '#2B2926', '#FBF6E8', '#DDD3B8'
    left, right, peak, bow, stern, foot, heel, top = (-350, 385), (350, 385), (0, 472), (875, 472), (-875, 472), (525, 0), (-525, 0), (0, 1085)
    panel(p, soft(inset([heel, foot, bow, right, top, left, stern], -16), [14, 14, 8, 8, 8, 8, 8], 5, closed=True), -18, 18, ink, r=3)
    panel(p, soft(inset([heel, foot, bow, right, peak, left, stern], -14), [14, 14, 8, 8, 40, 8, 8], 5, closed=True), -29, 12, ink, r=3, flat=True)

    def side(line, y, paint):
        panel(p, soft(inset(line, .7), 7, 3, closed=True), y, -17 - y, paint, r=3.4, steps=3, flat=True)
    side([left, (0, 385), top], -25, white)
    side([(0, 385), right, top], -25, shade)
    side([stern, heel, peak, left], -35, white)
    side([foot, bow, right, peak], -35, white)
    side([heel, (0, 0), peak], -39, white)
    side([(0, 0), foot, peak], -39, white)
    for x in (-300, 300):
        brace(p, x, -16, 300)


def swash(p, path, wide, y, high, paint, curl=1.3, steps=48):
    """A line of foam: a round moulding along a path of (x, z) points in front of the plane y. At its end it rolls in, as the
    top of a wave does."""
    way, main = (path[-1] - path[-2]).normalized(), len(path)
    hub = path[-1] + Vector((way.y, -way.x)) * wide * 1.4
    arm = path[-1] - hub
    for k in range(1, steps + 1 if curl else 0):
        a = -curl * tau * k / steps
        path = [*path, hub + Vector((arm.x * cos(a) - arm.y * sin(a), arm.x * sin(a) + arm.y * cos(a))) * (1 - .76 * k / steps)]
    gone = [0]
    for a, b in zip(path, path[1:]):
        gone.append(gone[-1] + (b - a).length)
    rows, n = [], len(path)
    for i, q in enumerate(path):
        way = (path[min(i + 1, n - 1)] - path[max(i - 1, 0)]).normalized()
        half = wide / 2 * (1 - .55 * max(0, i - main) / steps)
        end = min(1, gone[i] / (wide * 3), (gone[-1] - gone[i] + .3) / half)              # thin at one end, round at the other
        half *= max(.06, sqrt(1 - (1 - end) ** 2))
        rows.append([(q.x + way.y * half * sin(a), y + .5 - high * half / wide * 2 * cos(a), q.y - way.x * half * sin(a)) for a in (pi / 2 * s / 4 for s in range(-4, 5))])
    p.sheet(rows, paint)


@draw('scenery_waves')
def scenery_waves(p: Prop):
    """Two rows of waves cut out of ply, one before the other, each with a rounded line of foam along its crest that rolls in
    at the end."""
    water, foam = '#4F8C94', '#DCEBE6'
    for low, tall, start, full, y, thick, paint, line, wide in ((340, 100, -.3, 2350, -18, 18, water, foam, 33), (150, 62, 1.27, 2347, -31, 14, ('#417B85', 'painted_wood'), ('#8DBDBE', 'painted_wood'), 21)):
        crest = lambda x: low + tall * abs(sin(x * .0026 - start)) ** .8
        cusps, edge = [(k * pi + start) / .0026 for k in range(-3, 4)], []
        for a, b in zip(cusps, cusps[1:]):
            xs = [a + (b - a) * (.5 - .5 * cos(pi * k / 26)) for k in range(27)]
            edge += [(x, crest(x)) for x in xs[1:] if abs(x) < full - 12]
            last = b > full                 # the board ends before this wave does
            a, b = max(a + 14, 14 - full), full - 14 if last else b - wide / 2
            if b - a > 100:
                xs = [a + (b - a) * (k / 26 if last else .5 - .5 * cos(pi * k / 26)) for k in range(27)]
                swash(p, [Vector((x, crest(x) - 12 - wide / 2)) for x in xs], wide, y, wide * .3, line, 0 if last else 1.3)
        panel(p, soft([(-full, 0), (full, 0), (full, crest(full)), *edge[::-1], (-full, crest(-full))], 5, 3, closed=True), y, thick, paint, r=3.5, flat=y != -18)
    for x in (-1700, 0, 1700):
        brace(p, x, 0, 280, 278)            # the boat stands right behind these feet


# ---------- on a string ----------

def lashing(p, at, way, inner, wire, coils, paint, n=16, steps=4):
    """A few turns of a cord with the radius `wire` around something that runs along `way`."""
    line = [q for c in range(coils) for q in arc((inner, (2 * c + 1 - coils) * wire), wire, -72, 72, steps)]
    p.turn(at, [(0, line[0][1]), *line, (0, line[-1][1])], paint, Vector(way).to_track_quat('Z', 'Y').to_matrix(), n)


def fold(long, wide, z, over=0.0, belly=0.0, d=0.0):
    """A folded sheet as it looks from above, from the bow (x = long) around and back: a diamond with a round fold at each end. The
    half at the bow lies `over` further out, and its loose edge runs down the middle. d: how far inside that line it lies.
    z: a height, or a function of |x| / long."""
    k = 1 - d * sqrt(long ** 2 + wide ** 2) / (long * wide)
    long, wide = long * k, wide * k
    r, n = min(1.5, long * .4), sqrt(long ** 2 + wide ** 2)

    def half(o):
        nose = [(long - r + (r + o) * cos(a), (r + o) * sin(a)) for a in (atan2(long, wide) * i / 3 for i in range(4))]
        return nose + [(x, ((long - r - x) * wide / n + r + o) * n / long + belly * sin(pi * x / long)) for x in (long * .74, long * .5, long * .26, min(3, long * .1), min(.15, long * .02) if o else 0)]
    north = half(over) + [(-x, y) for x, y in half(0)[::-1]]
    return [(x, y, z(min(1, abs(x) / long)) if callable(z) else z) for x, y in [*north, *[(x, -y) for x, y in north[-2:0:-1]]]]


def folded_boat(p, light, mid, dark, line, hull, sail):
    """A boat folded from one sheet, 280 mm long. It stands on z 0. line: the paint of the bands `hull` and `sail`: the thin blue
    lines of an exercise book, or a broad stripe that a child painted."""
    rim = lambda s: 56 + 19 * s ** 1.3
    wall = lambda v, d=0, over=1, up=0: fold(81 + 58.4 * v, 16.8 + 29.6 * v, lambda s: max(.35, rim(s) * v + up), over, 1.6 * sin(pi * v), d)
    rings = [fold(40, .8, 17), fold(70, 8, 7), fold(77.6, 14, 1.4), fold(78.6, 15, .3), fold(79.8, 16, 0)]          # seen from below: the folds under the keel
    rings += [wall(v) for v in (.012, .03, .26, .285, .5, .525, .74, .765, .97, 1)]
    rings += [wall(1, .4, .8, .4), wall(1, 1, .2), wall(.965, 1.1, 0), wall(.96, 2, 0), wall(.94, 2.3, 0)]          # the rim, and the second sheet inside it
    inside = len(rings) - 3
    for w in (.35, .7, 1):
        rings.append(fold(131 - 55 * w, 43 - 39 * w, lambda s: rim(s) * .94 * (1 - w) + 31 * w))
    lined = lambda f, k, bands: line if k in bands else mid if f.x > 0 else light
    skin(p, rings, lambda k, f: dark if k >= inside else mid if k < 4 else lined(f, k, hull))
    rings = []
    for z in (26, 60, 61.4, 82, 83.4, 104, 105.4, 126, 127.4, 148, 160, 165, 167):
        k = (169.6 - z) / 141.6
        rings.append(fold(58.8 * k, 21 * k, z, min(1, 8 * k)))
    skin(p, rings, lambda k, f: lined(f, k, sail))


@draw('boat_garland')
def boat_garland(p: Prop):
    """Five boats folded from paper, each on a thread that is tied around the cord. The cord is tied to a small brass hook in the beam
    at either end."""
    cord, brass = '#2B2926', ('#D9A441', 'brass')
    white = '#FBF6E8', '#E7DFC8', '#CFC5AB', ('#A9C4DC', 'paper'), (7, 9, 11), (1, 3, 5, 7)
    yellow, coral = ('#E8B23A', '#C08F22', '#C08F22', '#FBF6E8', (10,), (4,)), ('#E06754', '#B94A3A', '#B94A3A', '#FBF6E8', (8, 12), (2, 6))
    sag = lambda y: -300 * (1 - (y / 1450) ** 2)
    boats = ((-1100, 100, .4, white, (2, -2)), (-580, 240, -.7, yellow, (-3, 2)), (-20, 130, 1.1, coral, (2, 3)), (520, 270, .2, white, (-2, -3)), (1080, 110, -1.2, yellow, (3, 1)))
    spots = [Vector((0, y, sag(y))) for y, *_ in boats]
    for spot, before, after, (y, drop, turn, paper, lean) in zip(spots, [None, *spots], [*spots[1:], None], boats):
        tip = spot - Vector((0, 0, drop))
        p.tube([spot - Vector((0, 0, 5)), tip - Vector((0, 0, 4))], 1.7, cord, 8, caps=False)
        lashing(p, spot, (after or spot) - (before or spot), 4.2, 1.7, 3, cord)
        p.ball(spot - Vector((0, 0, 7)), (3.2, 3.2, 3.8), cord, 12)
        p.ball(tip + Vector((0, 0, 2.4)), (3.4, 3.4, 3), cord, 12)
        way = turned(z=degrees(turn)) @ turned(*lean)
        p.stand(tip - way @ Vector((0, 0, 168)), way)
        folded_boat(p, *paper)
        p.stand()
    ends = []
    for side in (-1, 1):
        y, first = side * 1436, spots[0 if side < 0 else -1]
        p.turn((0, y, 0), [(0, -.5), (7, -.5), (7, 1.4), (6, 2.6), (3.2, 3.6), (0, 3.6)], brass, turned(x=180), 24)
        hub = Vector((0, y, -19.5))
        pull = (first - hub).normalized()                        # the way the cord pulls
        out = Vector((0, side, 0))
        wire = [hub + out * (9 * cos(a)) + Vector((0, 0, 9 * sin(a))) for a in (radians(90 - 20 * k) for k in range(15))]
        p.tube([Vector((0, y, -2)), *wire], 1.9, brass, 12, ref=(1, 0, 0))
        p.ball(wire[-1], 2.7, brass, 12)
        at = hub + pull * 9
        loop = curve([at + pull * s + Vector((q, 0, 0)) for s, q in ((33, 2.4), (15, 5.6), (3, 6), (-3.4, 4), (-5.6, 0), (-3.4, -4), (3, -6), (15, -5.6), (33, -2.4))], 4)
        p.tube(loop, 3.2, cord, 10, ref=(0, 0, 1), caps=False)
        lashing(p, at + pull * 37, pull, 4.6, 3.2, 3, cord, 18)
        p.tube(curve([at + pull * 42 + Vector((q, 0, z)) for q, z in ((3, -2), (9, -9), (12, -25), (10, -44))], 5), 3, cord, 10)
        ends.append(at + pull * 34)
    line = [ends[0], *spots, ends[1]]
    path = []
    for a, b in zip(line, line[1:]):                             # between two boats the cord hangs in a small arc of its own
        path += [a.lerp(b, k / 8) - Vector((0, 0, 7 * (b - a).length / 520 * (1 - (k / 4 - 1) ** 2))) for k in range(8)]
    p.tube([*path, ends[1]], 4, cord, 12)


def spring_peg(p, at, tilt, paper):
    """A small wooden peg on the line at `at`. Its front half presses the paper, whose front lies at y = paper, on the back half,
    and the line lies in a notch of that. A steel spring holds them: a coil between the halves, and an arm around each."""
    wood, steel = '#C98F5A', ('#C3C9CF', 'steel')
    p.stand(at, turned(y=tilt) @ turned(z=90))                       # x is now the y of the room, and the peg is 10 wide along y
    a, b = paper - .1, paper + 1.4
    front = [(a, -23), (a, 9), (a - 3, 26), (a - 8, 26), (a - 6.8, 9), (a - 6.4, -8), (a - 4.2, -23)]
    panel(p, soft(front, [1, 20, 2.4, 2.4, 20, 12, 1.4], 2, closed=True), -5, 10, wood, r=.9)
    back = [(b, -23), (b, -3.4), *arc((-12, 0), 3.5, -135, 135, 5), (b, 3.4), (b, 9), (-12, 26), (-6.4, 26), (-4.6, 9), (-4.4, -8), (b + 4.4, -23)]
    panel(p, soft(back, [1, *[0] * 8, 12, 2.4, 2.4, 20, 12, 1.4], 2, closed=True), -5, 10, wood, r=.9)
    lashing(p, (paper + .7, 0, 13), (0, 1, 0), 2.7, .95, 6, steel, 10, 2)
    for side, y in ((-1, a - 7.4), (1, -3.6)):                       # y: just outside that half
        p.tube(soft([(paper + .7 - 2 * side, side * 5.5, 14), (y, side * 5.8, 5), (y, side * -5.8, 5), (y - 3.4 * side, side * -5.8, 6)], 1.6, 2), .85, steel, 6)
    p.stand()


@draw('drawing_line')
def drawing_line(p: Prop):
    """Seven drawings on a cord between two turned pegs in the wall. Each sheet hangs from two spring pegs, and its loose end curls.
    The pictures are the old ones, bent with the paper."""
    paper, cord, wood = '#FBF6E8', '#2B2926', '#6E4726'
    line = lambda x: 360 - 85 * (1 - (x / 1300) ** 2)
    across, up = (0, 14, 28, 45, 75, 105, 135, 165, 182, 196, 210), (0, 25, 50, 75, 100, 125, 150, 180, 210, 240, 262, 278, 290, 300)

    def curl(a, b, loose, side):
        """How far the sheet comes forward at the point (a, b), counted from its lower left corner."""
        s, t = a / 105 - 1, 1 - b / 300
        low, corner = max(0, t - .5) / .5, max(0, side * s * .5 + t - .9) / .6
        ears, belly = max(0, (abs(s) - .62) / .38), max(0, 1 - (s / .62) ** 2)
        return loose * (13 * low ** 2 + 12 * corner ** 2 + 4 * s * s * min(1, t * 2.5)) + 6 * ears ** 2 * max(0, 1 - 6 * t) + 2.5 * belly * max(0, 1 - 5 * t)

    for i, (lean, loose, side) in enumerate(((.05, 1, 1), (-.04, .7, -1), (.03, 1.2, 1), (-.06, .8, 1), (.04, 1.1, -1), (-.03, .6, 1), (.05, 1, -1))):
        x, front = 340 * i - 1020, -18 + i % 2
        foot, way = Vector((x - 105, 0, line(x) - 300)), turned(y=-degrees(lean))
        back = way.transposed()
        drop = Vector((0, 0, -6 if i == 0 else 0))                   # the top edge of the first lay on the spring of its peg
        bent = [[curl(a, b, loose, side) for a in across] for b in up]

        def spot(a, b, deep=0.0):
            """Where that point of the sheet hangs. Between the lines of the grid it is flat, so the picture and the paper fit."""
            j, k = (min(max(sum(q >= at - 1e-3 for at in grid) - 1, 0), len(grid) - 2) for q, grid in ((a, across), (b, up)))
            u, v = (a - across[j]) / (across[j + 1] - across[j]), (b - up[k]) / (up[k + 1] - up[k])
            out = (bent[k][j] * (1 - u) + bent[k][j + 1] * u) * (1 - v) + (bent[k + 1][j] * (1 - u) + bent[k + 1][j + 1] * u) * v
            return foot + drop + way @ Vector((a, front - out + deep, b))

        def picture(c):
            q = back @ (c - foot)
            return abs(c.y - front) < .3 and 0 < q.x < 210 and 0 < q.z < 300
        for number, bm in p._old((), picture):
            bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=.01)
            for v in bm.verts:
                v.co = back @ (v.co - foot)
            for grid, axis in ((across, Vector((1, 0, 0))), (up, Vector((0, 0, 1)))):
                for q in grid[1:-1]:
                    bmesh.ops.bisect_plane(bm, geom=[*bm.verts, *bm.edges, *bm.faces], dist=1e-3, plane_co=axis * q, plane_no=axis)
            for v in bm.verts:
                v.co = spot(v.co.x, v.co.z)
            p._back(number, bm)
        rim = [*[(a, 0) for a in across[:-1]], *[(210, b) for b in up[:-1]], *[(a, 300) for a in across[:0:-1]], *[(0, b) for b in up[:0:-1]]]
        p.loft([[spot(a, b, deep) for a, b in rim] for deep in (1, 0)], paper, caps=False)
        p.sheet([[spot(a, b, 1) for a in across[::-1]] for b in up], paper)
        for s in (-65, 65):
            spring_peg(p, (x + s, 0, line(x + s)), (3, -4, 2, -2, 4)[(2 * i + (s > 0)) % 5], front)

    for side in (-1, 1):
        x = side * 1300
        knob = [(0, -.5), (15, -.5), (15, 2.6), (8, 5), (6, 7), (6, 17), (9.6, 19.4), (11, 24), (9, 28.4), (0, 30)]
        p.turn((x, 0, 360), soft(knob, [0, 0, 2, 5, 3, 3, 3, 5, 6, 0], 3), wood, FRONT, 32)
        lashing(p, (x, -12, 360), (0, 1, 0), 6, 2.8, 2, cord, 24)
        p.ball((x + side * 2, -16, 350), (4.6, 4.2, 4.6), cord, 14)
        p.tube(curve([(x + side * 3, -17, 348), (x + side * 7, -19, 336), (x + side * 6, -18, 316), (x + side * 10, -19, 298)], 5), 2.8, cord, 10)
    near = [1300 - 12 * k for k in range(9)]                         # the ends leave the wooden pegs from below
    path = [Vector((x, -12, line(x) - 8.4 * max(0, abs(x) / 100 - 12) ** 2)) for x in [*[-x for x in near], *range(-1160, 1161, 58), *near[::-1]]]
    p.tube(path, 3, cord, 10, ref=(0, 1, 0))
