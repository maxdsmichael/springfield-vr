"""The hearth: a brick fireplace, its tools and its firewood, and the tall clock."""
from math import cos, radians, sin, tau
from random import Random

import bmesh
from mathutils import Matrix, Vector

from . import draw
from .kit import Prop, arc, curve, oblong, soft, turned

IRON, PLATE, BRASS = ('#34343C', 'iron'), ('#4C4B55', 'iron'), ('#E0A83C', 'brass')
FRONT = turned(x=90)                       # a plate drawn flat stands up and looks at -y
ROOM = turned(x=90, z=90)                  # ... and looks at +x


def held(line, near=1.4, closed=False):
    """The same line with a point close to both ends of each long straight run. So a flat face is lit flat, and the light
    turns only in its round edge."""
    p, out = [Vector(q) for q in line], []
    for i, q in enumerate(p):
        out.append(q)
        if closed or i + 1 < len(p):
            way = p[(i + 1) % len(p)] - q
            if way.length > near * 7:
                out += [q + way * (near / way.length), q + way * (1 - near / way.length)]
    return out


def oval(centre, wide, high, start, stop, steps=6):
    """arc() with two radii: a hollow or a swelling of a moulding."""
    return [(centre[0] + wide * x, centre[1] + high * y) for x, y in arc((0, 0), 1, start, stop, steps)]


def block(p, at, size, edge, paint, turn=None, r=4.0):
    """A block or a panel of joinery. edge: its moulding as (how far in, how high), from the foot to the flat top."""
    rings = [[Vector((x, y, z)) for x, y in held(oblong(size[0] - 2 * d, size[1] - 2 * d, max(r - d, .8), 3), closed=True)]
             for d, z in held([*edge, (edge[-1][0] + 2, edge[-1][1])])]
    p.loft([[(turn @ q if turn else q) + Vector(at) for q in ring] for ring in rings], paint)


def lobed(p, at, profile, lobes, paint, n, twist=0):
    """A turned shape with lobes. profile: (radius, height, how deep the valleys are). twist: in turns, over its height:
    a square bar, or barley sugar."""
    low, high, hand = profile[0][1], profile[-1][1], -1 if twist > 0 else 1
    rings = []
    for r, z, deep in profile:
        ring, on = [], -tau * abs(twist) * (z - low) / (high - low)
        for i in range(n):                 # a twist to the right is the mirror image of one to the left
            t = tau * i / n
            k = r - deep * (1 - abs(cos(lobes * t / 2)))
            ring.append(Vector(at) + Vector((k * cos(t + on), hand * k * sin(t + on), z)))
        rings.append(ring)
    p.loft(rings, paint)


def skin(p, rings, paint):
    """loft() with more than one paint. paint(band, side) answers the paint of a face."""
    bm, told = bmesh.new(), []
    rows = [[bm.verts.new(q) for q in ring] for ring in rings]

    def face(verts, band, side):
        bm.faces.new(verts).material_index = len(told)
        told.append(paint(band, side))
    for i in range(1, len(rows)):
        for j in range(len(rows[0])):
            face((rows[i - 1][j - 1], rows[i - 1][j], rows[i][j], rows[i][j - 1]), i - 1, j)
    face(rows[0][::-1], 0, 0)
    face(rows[-1], len(rows) - 2, 0)
    p.add(bm, faces=lambda f: told[f.material_index])


def log(p, a, b, r, paints, seed, wedge=None, foot=True):
    """A piece of firewood along the heart line from a to b. The bark lies in plates with furrows between them, the saw cuts
    are eased and show two rings of growth. wedge: (start, stop) in degrees: the piece that is left of a split trunk.
    foot: False if nobody sees the end at a."""
    bark, wood, ring = paints
    a, b, dice = Vector(a), Vector(b), Random(seed)
    way = (b - a).normalized()
    u = way.cross(Vector((0, 0, 1)) if abs(way.z) < .8 else Vector((0, 1, 0))).normalized()
    v, f = way.cross(u), [dice.uniform(0, tau) for _ in range(4)]
    start, stop = wedge or (0, 360)
    plates = round((stop - start) / 40)
    each = (stop - start) / plates
    # Each corner of the outline: its angle, its share of the way from the heart to the bark, and how far it stands out.
    spots = [(start + each * (i + k), 1, out) for i in range(plates) for k, out in ((0, -.075), (.16, .012), (.5, .035), (.84, .012))]
    deep = Vector((0, 0))
    if wedge:                              # the open wood is torn along its grain, and straight where it was sawn
        spots = spots[1:] + [(stop - each * .04, 1, 0)] + [(stop, k, out) for k, out in ((.93, 0), (.74, .05), (.7, .015), (.4, .045), (.12, 0))]
        spots += [(start, k, out) for k, out in ((.12, 0), (.3, .05), (.62, .02), (.66, .055), (.93, 0))] + [(start + each * .04, 1, 0)]
        deep = Vector((cos(radians((start + stop) / 2)), sin(radians((start + stop) / 2))))
    split = {j for j in range(len(spots)) if spots[j][1] < 1 or spots[j - 1][1] < 1}

    def ring_at(k, along, size):
        out, bend = [], .09 * r * sin(k * 3.1) * cos(f[3])
        for t, share, high in spots:
            if share == 1:
                t = radians(t + 4 * sin(5 * k + f[2] + radians(2 * t)) * (high != 0))
                q = Vector((cos(t), sin(t))) * r * (1 + high + .03 * sin(2 * t + f[0] + k) + .022 * sin(3 * t + f[1]))
            else:
                q = Vector((cos(radians(t)), sin(radians(t)))) * r * share + deep * r * high * (0 < k < 1) * (1 + .5 * sin(4 * k + f[1] + 9 * share))
            q = deep * .16 * r + (q - deep * .16 * r) * size
            out.append(a + way * along + u * (q.x + bend) + v * q.y)
        return out
    long, cut = (b - a).length, [(.06, wood), (.34, wood), (.375, ring), (.66, wood), (.695, ring), (.88, wood), (1 - 3 / r, bark)]
    rows = [(0, 0, s) for s, _ in (cut if foot else cut[-1:])] + [(k, 3 + (long - 6) * k, 1) for k in (0, .2, .4, .6, .8, 1)] + [(1, long, s) for s, _ in cut[::-1]]
    band = [c for _, c in cut[1:]] * foot + [bark] * 7 + [c for _, c in cut[:0:-1]]
    skin(p, [ring_at(*row) for row in rows], lambda i, j: wood if j in split and band[i] == bark else band[i])


def bristles(p, wide, deep, r, top, tufts, paint, flare=1.12):
    """Bristles from the height `top` down to 0, in tufts that part at their tips. r: the corners of the brush, seen from
    above. flare: how much wider it is at the tips."""
    dice, rings = Random(tufts), []
    line = [Vector(q) for q in oblong(wide, deep, r, 6)]
    far = [0]
    for i, q in enumerate(line):
        far.append(far[-1] + (line[(i + 1) % len(line)] - q).length)

    def spot(k):                           # all tufts are equally wide, on the flat sides too
        d = k % 1 * far[-1]
        i = max(i for i in range(len(line)) if far[i] <= d)
        return line[i].lerp(line[(i + 1) % len(line)], (d - far[i]) / (far[i + 1] - far[i]))
    long = [dice.uniform(-3, 3) for _ in range(tufts)]
    for k, lobe, inward in ((0, 0, 0), (.12, .5, 0), (.4, 1.2, 0), (.72, 1.8, 0), (.94, 2.6, 0), (1, 2.8, 2.5), (.96, 1, 9)):
        ring = []
        for i in range(tufts * 4):
            at, crest = i / (tufts * 4), (0, .75, 1, .75)[i % 4]
            along = (spot(at + .01) - spot(at - .01)).normalized()
            q = spot(at) * (1 + (flare - 1) * k ** .7) + Vector((along.y, -along.x)) * ((crest - .6) * lobe - inward)
            ring.append((q.x, q.y, top * (1 - k) - (long[i // 4] - 7 * (1 - crest)) * max(0, k - .6) * 2.5))
        rings.append(ring)
    p.loft(rings[::-1], paint)


def shovel(p, wide, tall, deep, paint, metal):
    """A dished blade that looks at -y, its lip at 0. A wire is rolled into its rim, the rod sits in a socket behind it."""
    out = [(0, .9, 0), (.06, .92, 0), (.24, .97, 0), (.44, 1, 0)]
    out += [(.6 + .4 * sin(radians(a)), .36 + .64 * cos(radians(a)), 1 - cos(radians(a))) for a in range(0, 91, 10)]
    rows = []
    for v, half, up in out:                # up: where the shoulder is, the floor climbs to the rim
        wall = deep * min(1, .14 + 1.9 * v)
        rows.append([(x * half * wide / 2, -7 - wall * (y + (1 - y) * up ** 1.5), tall * v) for x, y in
                     ((-1, 1), (-.985, .5), (-.945, .16), (-.86, .02), (-.45, 0), (0, 0), (.45, 0), (.86, .02), (.945, .16), (.985, .5), (1, 1))])
    p.sheet(rows, paint, 2.6)
    p.tube([row[0] for row in rows] + rows[-1][1:-1:3] + [row[-1] for row in rows[::-1]], 2.6, paint, 10)
    p.tube([(0, -2.4, tall * .4), (0, .8, tall * .52), (0, 2.6, tall * .7), (0, 2, tall * .92), (0, 0, tall * 1.04), (0, 0, tall * 1.22)], [2.4, 6, 8.6, 9.6, 9.6, 9], metal, 16)
    for z in (.5, .68):
        p.ball((0, -7.6, tall * z), (4, 2.4, 4), metal, 12)


def rope(p, way, strands, turns, core, r, paint, steps, up=(0, 0, 1), closed=False):
    """Canes that wind around each other along a line. way(k) answers a point of the line, for k from 0 to 1. up: any
    direction that the line does not take."""
    for s in range(strands):
        path = []
        for i in range(steps + (not closed)):
            k = i / steps
            ahead = (Vector(way(k + 1e-3)) - Vector(way(k - 1e-3))).normalized()
            one = Vector(up).cross(ahead).normalized()
            a = tau * (turns * k + s / strands)
            path.append(Vector(way(k)) + (one * cos(a) + ahead.cross(one) * sin(a)) * core)
        p.tube(path, r, paint, 10, closed=closed)       # with fewer sides it would have edges


@draw('living-room/fireplace')
def fireplace(p: Prop):
    """Bonded bricks around a dark firebox, a tiled hearth with a kerb, and an oak surround with a thick shelf. Inside: an
    iron fireback with a rising sun, two firedogs with brass balls, and three logs."""
    p.over_code = True                     # fireplace.gd paints new bricks on the old shape: these are real ones
    dice = Random(4)
    clay, sand = [('#9E4B32', 'brick'), ('#B2583B', 'brick'), ('#8C3F28', 'brick')], ('#CFC3B4', 'concrete')
    dark, soot = [('#54403D', 'brick'), ('#4A3836', 'brick')], ('#2E2425', 'concrete')
    oak = ('#995621', 'oak')
    front, reveal, wall, floor = -53, 321, -321, 149          # the face of the bricks, half the opening, the wall, under the fire

    def brick(x0, x1, y0, y1, z0, z1, tones=clay, r=6):
        """No two lie quite alike: that is what makes them bricks and not a pattern."""
        p.box(((x0 + x1) / 2 + dice.uniform(-1, 1), (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0), r, dice.choice(tones),
              turned(z=dice.uniform(-.4, .4), y=dice.uniform(-.4, .4)), 2)

    # Two piers, one brick and a half thick. Each course is four bricks around a core, and the next one mirrors it.
    for side in (-1, 1):
        for k in range(10):
            z = 38 + 71.3 * k
            for a0, a1, d0, d1, tones in (((0, 179, 0, 85, clay), (189, 274, 0, 179, clay), (0, 85, 95, 268, dark), (95, 274, 189, 268, clay)) if k % 2 else
                                          ((95, 274, 0, 85, clay), (0, 85, 0, 179, clay), (189, 274, 95, 268, clay), (0, 179, 189, 268, dark))):
                y0, y1 = sorted((side * (reveal + a0), side * (reveal + a1)))
                brick(front - d1, front - d0, y0, y1, z, z + 61.3, tones)
        for x in (front - 133, wall):      # cut bricks beside the hearth
            brick(x, x + 129, *sorted((side * (reveal + 189), side * (reveal + 274))), 2, 33)
        for a0, a1, d0, d1, tone in ((4, 270, 4, 100, sand), (137, 270, 100, 268, sand), (4, 137, 100, 268, soot)):
            p.box((front - (d0 + d1) / 2, side * (reveal + (a0 + a1) / 2), 373), (d1 - d0, a1 - a0, 746), 0, tone)
    for k in range(9):                     # a row of bricks on end carries the fire
        y = -reveal + 642 / 9 * k
        brick(front - 85, front, y + 5, y + 66.3, 38, floor)
    p.box((front - 45, 0, 90), (82, 642, 110), 0, sand)
    for k in range(4):
        brick(-265, front - 95, -reveal + 162 * k, -reveal + 162 * k + 152, 110, floor, dark, 3)
    p.box((-200, 0, 120), (140, 642, 50), 0, soot)
    for k in range(2, 10):                 # the back of the firebox
        for i in range(4):
            y = -reveal + 183.5 * i - (91.7 if k % 2 else 0)
            if k < 7 and abs(y + 86) < 60:
                continue                       # behind the iron plate
            brick(wall, -265, max(y, -reveal), min(y + 173.5, reveal), 38 + 71.3 * k, 99.3 + 71.3 * k, dark)
    p.box((-296, 0, 450), (54, 642, 600), 0, soot)

    # The hearth: a kerb of bricks, and quarry tiles inside it.
    p.box((120, 0, 14.5), (394, 1182, 29), 0, sand)
    for k in range(6):
        brick(236, 321, -595 + 200 * k, -405 + 200 * k, 2, 33)
    for x in (front, front + 144.5):
        for side in (-1, 1):
            brick(x, x + 134.5, side * 552.5 - 42.5, side * 552.5 + 42.5, 2, 33)
        for k in range(7):
            brick(x, x + 134.5, -500 + 144.3 * k, -365.7 + 144.3 * k, 2, 33, [('#A65A3E', 'clay'), ('#9A4E36', 'clay')], 4)

    # The surround is one line of mouldings that runs round the front and both sides: a bead on the bricks, a swan's neck,
    # the frieze, a hollow, and the shelf.
    line = [(-100, 746), *arc((-53, 755), 9, -90, 90, 6), (-51, 766)]
    line += [(-51 + 41 * (3 * t * t - 2 * t ** 3), 768 + 104 * t) for t in (k / 10 for k in range(11))]
    line += soft([(-10, 872), (-10, 878), (-6, 881), (-6, 1086)], 2, 2)[1:]
    line += arc((-5, 1093), 7, -90, 90, 6) + arc((31, 1101), 34, 180, 90, 8)
    line += soft([(31, 1135), (31, 1146), (63, 1146), (63, 1200), (20, 1200)], [0, 2, 13, 20, 0], 5)[1:]
    side = lambda x: 595 + (x + 53) * 1.404 if x < -6 else 661 + (x + 6) * .93          # the sides stand out a little more
    rings = []
    for x, z in held(line):
        r, y = (4 if z < 1146.1 else 15), side(x)
        plan = [(wall, -y), *arc((x - r, r - y), r, -90, 0, 4), *arc((x - r, y - r), r, 0, 90, 4), (wall, y)]
        rings.append([(*q, z) for q in held(plan)])
    p.loft(rings, oak)
    field = [(0, -2), (0, 5), *arc((6, 5), 6, 180, 0, 6), (13, 2.5), (17, 2.5), (37, 22), *arc((43, 22), 6, 180, 90, 3)]
    for y in (-401, 0, 401):
        block(p, (-6, y, 988), (338, 142), field, oak, ROOM, 9)
    for y in (-615, -200.5, 200.5, 615):    # three reeds between the panels
        for k in (-14, 0, 14):
            p.tube([(-6, y + k, 921), (-6, y + k, 988), (-6, y + k, 1055)], [6.6, 7, 6.6], oak, 12)

    # The iron: a plate that closes the chimney, a bar under the wood, the fireback.
    p.box((-190, 0, 742), (240, 650, 10), 0, IRON)
    p.box((-64, 0, 736), (12, 640, 20), 3, IRON, steps=2)
    arch = lambda d: [(176 - d, d), *oval((0, 372), 176 - d, 124 - d, 0, 180, 15), (d - 176, d)]
    p.loft([[(-265 + h, a, floor + b) for a, b in arch(d)] for d, h in ((0, 0), (0, 8), (3, 11), (9, 11), (12, 8), (14, 6), (16, 6))], PLATE)
    for t in range(0, 181, 18):
        c, s = cos(radians(t)), sin(radians(t))
        p.tube([(-259, 44 * c, 512 + 40 * s), (-259, 128 * c, 512 + 96 * s)], [4, 8.5], PLATE, 10)
    p.ball((-259, 0, 512), (9, 30, 30), PLATE, 24)
    for y in (-101, 101):                  # firedogs
        p.tube(curve([(-60, y - 38, 154), (-63, y - 32, 180), (-69, y - 15, 207), (-72, y, 213), (-69, y + 15, 207), (-63, y + 32, 180), (-60, y + 38, 154)], 4), 7, IRON)
        for toe in (-38, 38):
            p.turn((-60, y + toe, floor), soft([(0, 0), (12, 0), (11, 6), (6, 10), (0, 10)], 2, 2), IRON, n=16)
        p.tube(soft([(-72, y, 227), (-238, y, 227), (-244, y, 151)], 18, 5), 7, IRON)
        p.turn((-72, y, 0), soft([(0, 206), (8, 206), (8, 238), (14, 246), (8, 254), (7, 272), (13, 277), (13, 281), (0, 281)], 3, 3), IRON, n=20)
        p.ball((-72, y, 302), 23.5, BRASS, 24)
    paints = ('#6B4530', 'bark'), ('#DDAE70', 'pine'), ('#B07A44', 'pine')
    log(p, (-226, -196, 268), (-224, 182, 266), 31, paints, 5)
    log(p, (-149, -228, 286), (-146, 188, 285), 50, paints, 1)
    log(p, (-186, -134, 377), (-200, 199, 385), 49, paints, 8)
    log(p, (-132, 22, 308), (-100, 40, 345), 17, paints, 3)


def leaning(axis):
    """The frame of a tool that leans along `axis` with its front to the room: z up the rod, -y at whoever looks."""
    z = Vector(axis).normalized()
    y = (z * z.x - Vector((1, 0, 0))).normalized()
    return Matrix((y.cross(z), y, z)).transposed()


@draw('living-room/fireplace tools')
def fireplace_tools(p: Prop):
    """A spun steel bucket on three ball feet. A post at its back carries the hoop: an eye for the poker, and a hook each for
    the brush and the shovel. The tools have turned handles with a steel ferrule and a ball."""
    pale, steel, blade, hair, red = '#8A9197', '#65696F', '#494E54', '#523B2A', '#93321A'
    x, y, hang = 3.5, 7.5, 501
    p.moving = ''
    p.turn((x, y, 0), held([(0, 9), *soft([(118, 9), (131.5, 9), (135, 40)], 13, 5)[1:],
                            *oval((135, 42.5), 2.6, 4.6, -90, 90, 5),       # a pressed bead
                            *arc((137, 65.6), 5.4, -60, 200, 9), *soft([(131, 56), (128.5, 22), (100, 22)], 12, 5)[:-1],
                            *soft([(102, 22), (99, 25), (90, 25), (87, 22), (0, 22)], 2, 1)], 1.2, 12), pale, n=64)
    for a in (60, 180, 300):
        p.ball((x + 112 * cos(radians(a)), y + 112 * sin(radians(a)), 8), (12, 12, 8), steel, 14)

    # The post stands on a strap that is riveted to the bucket, clear of the poker.
    p.box((-134.5, 7.7, 33), (5, 42, 20), 2, steel, steps=1)
    for a in (-13, 13):
        p.ball((-137, 7.7 + a, 33), (2.4, 4, 4), pale, 10)
    p.tube(curve([(-138, 7.7, 25), (-139, 7.7, 48), (-143, 7.7, 72), (-143.4, 7.7, 110), (-143.4, 7.7, 470), (-141, 7.7, 492), (-134, 7.7, hang)], 3), 4.4, steel, 10)
    p.turn((-121.5, 7.7, hang), oval((13, 0), 5, 5.6, -180, 180, 9), steel, n=24)
    for side in (-1, 1):
        at = lambda a, b: (a, 5 + side * b, hang)
        p.tube(curve([(-118, 7.7 + side * 14, hang), at(-117, 36), at(-105, 72), at(-76, 110), at(-32, 131), at(16, 122), at(52, 98), at(76, 77)], 4), 6, steel, 10)
        p.ball(at(79, 74.5), 11.5, pale, 18)
        rod = Vector((-44.8, -99.7, hang)) if side < 0 else Vector((-46, 104.7, hang))
        p.tube([rod + Vector((a, side * b, -1)) for a, b in arc((0, 0), 11, -45, 225, 10)], 5.6, steel, 10)
        p.box(rod + Vector((0, side * 19, -2)), (18, 20, 13), 4, steel, steps=2)

    def handle(at, wood, light=pale):
        p.turn((0, 0, at), soft([(0, -10), (9.6, -10), (11, -7), (11, 4), (9.6, 12), (0, 12)], 1.6, 1), steel, n=18)
        groove = lambda r, z: [(r + .4, z - 2), (r + .1, z - 1), (r - 1.6, z), (r - .4, z + 1), (r - .6, z + 2)]
        p.turn((0, 0, at), [(0, 6), *curve([(9.8, 6), (13, 20), (19.6, 42), (23.8, 70), (24.6, 94), (22.8, 122)], 2), *groove(20, 136), *groove(18.3, 144),
                            *curve([(17.4, 150), (12.6, 172), (11.2, 181)], 2), (0, 181)], wood, n=24)
        p.turn((0, 0, at), [(0, 177), *soft([(13.5, 177), (13.5, 184), (9.4, 187.5), (9.4, 192)], 1.6, 1), *arc((0, 209.4), 20.5, -59, 85, 9), (0, 229.9)], light, n=22)

    p.stand((14.8, -7.6, 24), leaning((-.122, -.189, .974)))
    shovel(p, 96, 164, 17, blade, steel)
    p.tube([(0, 0, 190), (0, 0, 480)], 6.2, steel, 12, caps=False)
    handle(486, red)

    p.stand((55.4, 21.6, 25), leaning((-.206, .169, .964)))
    bristles(p, 86, 27, 12, 120, 24, hair, 1.18)
    p.stack((0, 0, 0), [(107, 86, 28, 12), (109, 90, 32, 14), (113, 91, 33, 15), (117, 90, 32, 14), (119, 88, 30, 13)]
            + [(121 + 48 * sin(radians(a)), 26 + 62 * cos(radians(a)) ** .8, 24 + 6 * cos(radians(a)), 11.9 + cos(radians(a))) for a in range(0, 90, 14)], red, steps=4)
    p.turn((0, 0, 0), soft([(0, 163), (11.4, 163), (14, 168), (10.5, 176), (9.6, 192), (0, 192)], 1.8, 2), pale, n=20)
    for a in (-30, 30):
        p.ball((a, -15, 134), (4, 2.6, 4), pale, 12)
    p.tube([(0, 0, 186), (0, 0, 480)], 6.2, steel, 12, caps=False)
    handle(485, red)

    p.moving = 'poker'
    p.stand((-121.5, 7.7, 0))              # it hangs by its collar in the eye, just clear of the bottom
    p.tube([(0, 0, 24), (0, 0, 34), (0, 0, 56), (0, 0, 76), (0, 0, 515)], [1.6, 3.8, 6, 6.4, 6.4], steel, 12)
    p.tube(curve([(0, 0, 76), (3, 9, 80), (5, 18, 92), (5, 21, 108)], 4), [6, 6, 5.8, 5.6, 5.4, 5.2, 5, 4.7, 4.4, 4, 3.4, 2.6, 1.4], steel, 10)      # the beak that turns a log
    p.turn((0, 0, 0), soft([(6, 507), (17.6, 507), (17.6, 513), (11, 515), (10.5, 520), (0, 520)], [0, 1.4, 2.4, 1, 1, 0], 2), steel, n=24)
    handle(520, '#792925', ('#8A9197', 'iron'))      # the loose piece does not have this paint yet
    p.stand()


@draw('fire_irons')
def fire_irons(p: Prop):
    """A set for a grand room: a scalloped iron foot, a post with a twist between brass collars, and a brass plate with a slot
    for each tool. Shovel, hearth brush and poker hang in it by their turned brass handles."""
    iron, brass, hair = '#37323F', '#E0A83C', '#C79A58'
    lobed(p, (0, 0, 0), [(114, 0, 9), (121, 2, 10), (123.8, 7, 10), (123.8, 13, 10), (121, 18, 10), (115, 21, 9), (108, 20.6, 8), (104, 18, 7), (98, 18.4, 5),
                         (82, 23.5, 2), (68, 27, 0), (64, 30, 0), (59, 32.5, 0), (54, 32.5, 0), (49, 31.5, 0), (36, 36, 0), (0, 38, 0)], 8, iron, 80)
    p.turn((0, 0, 0), soft([(0, 36), (31, 36), (31, 44), (17, 49), (13, 60), (19, 74), (19, 82), (13, 92), (13, 98), (0, 98)], [0, 3, 3, 5, 6, 6, 6, 3, 1.5, 0], 3), brass, n=32)
    p.tube([(0, 0, 90), (0, 0, 705)], 9, iron, 16, caps=False)
    lobed(p, (0, 0, 0), [(10, 178, 0), *[(13.4, 184 + 8 * k, 4) for k in range(35)], (10, 462, 0)], 4, iron, 16, 2.5)
    for z in (172, 468, 544, 572):
        p.turn((0, 0, z), soft([(0, -8), (12, -8), (16.5, -4), (16.5, 4), (12, 8), (0, 8)], [0, 1.5, 4, 4, 1.5, 0], 2), brass, n=24)

    # The plate: each tool slides into its slot from the side, and its collar is too wide to fall through.
    rim = []
    for a in (30, 150, 270):
        away, across = Vector((cos(radians(a)), sin(radians(a)))), Vector((-sin(radians(a)), cos(radians(a))))
        rim += soft([away * u + across * v for u, v in ((100 * cos(radians(12)), -100 * sin(radians(12))), (99.6, -8.8), (74, -8.8))], 5, 3)[1:-1]
        rim += [away * (74 - u) - across * v for v, u in arc((0, 0), 8.8, 0, 180, 8)]
        rim += soft([away * u + across * v for u, v in ((74, 8.8), (99.6, 8.8), (100 * cos(radians(12)), 100 * sin(radians(12))))], 5, 3)[1:-1]
        rim += [Vector((100 * cos(radians(a + t)), 100 * sin(radians(a + t)))) for t in range(12, 109, 8)]
    p.slab((0, 0, 559), rim, 14, 4, brass, steps=3)
    lobed(p, (0, 0, 0), [(10, 692, 0), (15, 693, 0), (17, 696, 0), (15, 699, 0), (9.5, 701, 0), (9.5, 703, 0), (17, 706, 1), (24, 713, 2.4), (27.4, 722, 3), (27.6, 730, 3),
                         (24.5, 739, 2.6), (17, 746, 1.6), (9, 749, .4), (6, 750, 0), (6.4, 752.5, 0), (4.6, 755, 0), (0, 756, 0)], 10, brass, 40)

    def handle():
        p.turn((0, 0, 0), [(0, 562), *soft([(13.5, 565), (14.6, 569), (13.5, 573), (9.4, 575), (9.2, 579)], 1.6, 2), *curve([(12.6, 590), (15.8, 604), (14.6, 620), (10.6, 636), (9.6, 643)], 3),
                           *soft([(10, 645), (13.2, 647.5), (13.2, 651), (10, 654)], 1.4, 2), *arc((0, 670), 17.4, -55, 75, 10), (5, 687.6), (4.4, 689.4), (0, 690)], brass, n=24)

    p.stand((0, -74, 40))
    shovel(p, 100, 125, 17, iron, iron)
    p.tube([(0, 0, 140), (0, 0, 526)], 7, iron, 12, caps=False)
    p.stand((0, -74, 0))
    handle()
    p.stand((64, 37, 0))
    p.tube([(0, 0, 150), (0, 0, 566)], 7, iron, 12, caps=False)
    handle()
    p.stand((64, 37, 38))
    bristles(p, 44, 44, 22, 100, 14, hair, 1.55)
    p.turn((0, 0, 0), soft([(0, 90), (24, 90), (26, 93), (26, 98), (24, 101), (24, 108), (12, 119), (10.5, 128), (0, 128)], [0, 1.5, 2, 2, 1, 6, 5, 1, 0], 2), brass, n=28)
    p.stand((-64, 37, 0), turned(z=149.5))
    p.tube([(0, 0, 40), (0, 0, 52), (0, 0, 74), (0, 0, 92), (0, 0, 104), (0, 0, 566)], [1.6, 4.6, 9, 8, 7, 7], iron, 12)
    p.tube(curve([(0, 0, 104), (14, 0, 101), (29, 0, 104), (40, 0, 116), (43, 0, 136)], 4), [7] * 10 + [6.6, 6.2, 5.6, 5, 4, 2.8, 1.4], iron, 10)
    handle()
    p.stand()


@draw('log_basket')
def log_basket(p: Prop):
    """A round basket woven of willow around eighteen stakes, with a plaited rim and two wound handles. In it stand six logs, three
    of them split."""
    cane, brown = ('#B98A4E', 'straw'), ('#7E4E2C', 'straw')
    stakes, half = 18, ((1, 0), (.72, .62), (0, 1), (-.8, 0), (0, -1), (.72, -.62))
    side = lambda z: 169 + 35 * (z / 285) ** .85
    for k in range(11):                    # each round of willow passes where the last one did not
        rings, z = [], 33 + 23.4 * k
        for i in range(stakes * 4):
            t = tau * i / (stakes * 4)
            r = side(z) + 7 * cos(stakes / 2 * t + k * tau / 2)
            rings.append([((r + 5.4 * a) * cos(t), (r + 5.4 * a) * sin(t), z + 11.6 * b) for a, b in half])
        p.loft(rings, cane, closed=True)
    for i in range(stakes):
        c, s = cos(tau * i / stakes), sin(tau * i / stakes)
        p.tube([(171 * c, 171 * s, 14), (210 * c, 210 * s, 296)], 5.6, cane, 10, caps=False)
    p.turn((0, 0, 0), [(0, 8), (166, 8), (166, 30), (0, 30)], cane, n=40)
    ring = lambda r, z: lambda k: (r * cos(tau * k), r * sin(tau * k), z)
    rope(p, ring(172, 13), 2, 9, 5.5, 7.2, brown, 54, closed=True)
    rope(p, ring(213, 295), 3, 11, 8.6, 9.2, brown, 88, closed=True)
    for s in (-1, 1):
        bow = lambda k: .1 + (tau / 2 - .2) * k
        rope(p, lambda k: (s * (211 + 26 * sin(bow(k))), -75 * cos(bow(k)), 276 + 96 * sin(bow(k)) ** .8), 2, 5, 5, 6, brown, 26, up=(1, 0, 0))
        for y in (-73, 73):
            for z in (300, 311):           # bound where it goes through the rim
                p.tube([(a, b, z) for a, b in arc((s * 221, y), 14, 0, 324, 9)], 5, cane, 10, closed=True)
    paints = ('#6A4636', 'bark'), ('#E9C084', 'pine'), ('#BC8850', 'pine')
    for i, (a, b, r, wedge) in enumerate((((0, 0, 31), (4, 6, 506), 45, None), ((100, 36, 31), (146, 53, 485), 45, None), ((-59, -88, 31), (-87, -128, 456), 45, None),
                                          ((20, 104, 31), (18, 153, 448), 90, (-39, 39)), ((-76, -26, 31), (-123, -13, 536), 86, (228, 306)), ((57, -62, 31), (87, -101, 495), 88, (52, 130)))):
        log(p, a, b, r, paints, i + 1, wedge, foot=False)


@draw('longcase_clock')
def longcase_clock(p: Prop):
    """A tall clock with an open trunk: moulded plinth and waist, columns like barley sugar, two brass weights on their lines,
    and an arched hood with a brass dial and three urns."""
    main, dark, gold, brass, inside = '#9F492E', '#653347', '#D57839', '#F1AE41', '#392638'
    p.moving = ''
    for x in (-175, 175):
        for y in (-95, 95):
            p.turn((x, y, 0), soft([(0, 0), (27, 0), (42, 14), (42, 30), (27, 47), (25, 53), (33, 58), (33, 68), (0, 68)], [0, 5, 13, 13, 5, 2, 2, 0, 0], 2), dark, n=22)

    # The case, tier by tier: each moulding is a block with its own edge.
    block(p, (0, 0, 65), (470, 300), [(4, 0), (0, 4), (0, 36), (1.5, 38), *oval((12.5, 38), 11, 13, 180, 90), (20, 52)], dark)
    block(p, (0, 0, 117), (444, 280), [(0, 0), (-1, 3), (0, 7), (3, 8), *oval((3, 34), 11, 26, -90, 0), (22, 35)], gold)
    block(p, (0, 0, 150), (416, 244), [(0, 0), (0, 187)], main, r=7)
    block(p, (0, 0, 334), (450, 284), [(17, 0), (12, 4), (12, 8), *oval((12, 21), 12, 12, -90, -180, 5), (0, 31), (4, 36)], dark)
    block(p, (0, 0, 370), (420, 278), [(4, 0), *oval((12, 12.5), 12, 12.5, 250, 90, 8)], gold)
    frame = [(0, -2), (0, 4), (2, 7), (6, 8.5), (10, 7), (13, 3), (15, 1.4)]
    block(p, (0, -122, 243), (376, 156), frame, main, FRONT, 5)
    for s, turn in ((1, ROOM), (-1, turned(x=90, z=-90))):
        block(p, (s * 208, 0, 243), (200, 156), frame, main, turn, 5)
        block(p, (s * 185, -3, 856), (168, 850), frame, main, turn, 5)
        block(p, (s * 217, 2, 1570), (178, 250), frame, main, turn, 5)
        p.box((s * 167, -3, 856), (36, 222, 926), 4, main, steps=2)
    lozenge = lambda d: [(100 - 1.8 * d, 0), (0, 64 - 1.2 * d), (1.8 * d - 100, 0), (0, 1.2 * d - 64)]
    p.loft([[(a, -122 - h, 243 + b) for a, b in soft(lozenge(d), 6, 3, True)] for d, h in ((0, 0), (0, 8), (1.5, 10.4), (4, 11), (6.5, 10.4), (8, 8), (9, 7.4), (11, 7.4))], brass)
    p.ball((0, -129, 243), (15, 6, 15), brass, 18)
    for i in range(5):
        p.box((-137.6 + 68.8 * i, 39, 856), (68.4, 152, 926), 3.5, inside, steps=1)

    # The front of the trunk: an arch over the pendulum, and a twisted column at each corner.
    p.slab((0, -104, 1318), [(-150, 0), *soft([(-150, -86), (-138, -86), (-126, -52)], [0, 5, 0], 3)[1:], *oval((0, -52), 126, 32, 170, 10, 16),
                             *soft([(126, -52), (138, -86), (150, -86)], [0, 5, 0], 3)[:-1], (150, 0)], 14, 3, main, FRONT, steps=2)
    for s in (-1, 1):
        at = (s * 167, -118, 395)
        p.turn(at, soft([(0, 0), (23, 0), (23, 10), (18.5, 14), (18.5, 18), (24.5, 27), (24.5, 34), (17, 44), (17, 54), (21, 58), (21, 65), (15, 70), (15, 80), (0, 80)],
                        [0, 1.5, 2, 1.5, 1.5, 5, 5, 5, 2, 2.5, 2.5, 2, 0, 0], 2), gold, n=20)
        full = [min(1, k / 3, (80 - k) / 3) for k in range(81)]
        lobed(p, at, [(14.6 + 4 * w, 72 + 9.7 * k, 7.4 * w) for k, w in enumerate(full)], 2, gold, 14, 6 * s)
        p.turn(at, soft([(0, 838), (15, 838), (15, 848), (21, 852), (21, 859), (16, 863), (16, 870), (24.5, 884), (24.5, 896), (22.5, 899), (22.5, 924), (0, 924)],
                        [0, 0, 2, 2.5, 2.5, 2, 3, 4, 2, 1.5, 0, 0], 2), gold, n=20)
    block(p, (0, 0, 1318), (430, 274), [(6, 0), (0, 3), (0, 9), (4, 11), *oval((4, 32), 5, 20, -90, -180, 5), (-1, 38), (4, 40)], dark)
    block(p, (0, 0, 1357), (480, 300), [(24, 0), (22, 3), *oval((22, 24), 18, 20, -90, -180, 5), (0, 26), (0, 38), *arc((8, 40), 8, 180, 90, 3), (24, 48.5)], gold)

    # The hood.
    arch = lambda d: [(217 - d, 1404), *arc((0, 1683), 217 - d, 0, 180, 30), (d - 217, 1404)]
    p.loft([[(a, y, b) for a, b in arch(d)] for d, y in ((9, 126), (7, 126), (2, 124), (0, 119), (0, 118), (0, -114), (0, -115), (2, -120), (7, -122), (9, -122))], main)
    bead = [(212, -112), (232, -112), (234, -115), (234, -121), (231, -125), (227, -126), (226, -131), (223.5, -136), (219, -138.5), (214, -138), (211, -135)]
    p.loft([[(-r * cos(radians(a)), y, 1689 + (r - 6) * sin(radians(a))) for r, y in bead] for a in range(0, 181, 6)], dark)
    for s in (-1, 1):
        at = (s * 213, -127, 0)
        p.stack((s * 218, -122, 0), [(1660, 24, 26, 3), (1664, 30, 32, 3), (1674, 30, 32, 3), (1678, 38, 38, 3), (1690, 38, 38, 3)], dark, 1.4, steps=1)
        p.turn(at, soft([(0, 1402), (13, 1402), (13, 1412), (8.5, 1416), (11, 1423), (8.5, 1430), (9.5, 1530), (7.5, 1646), (10, 1652), (8, 1658), (0, 1664)],
                        [0, 1.5, 1.5, 1, 3, 2, 60, 2, 2, 1, 0], 2), gold, n=16)
        block(p, (s * 190, 0, 1730), (50, 50), [(0, 0), (0, 62), (-3, 65), (-3, 69), (1, 72)], main)
    block(p, (0, 0, 1880), (56, 56), [(0, 0), (0, 24), (-3, 27), (-3, 30), (1, 33)], main)
    for x, z in ((-190, 1801), (190, 1801), (0, 1911)):
        lobed(p, (x, 0, z), [(15, 0, 0), (16.5, 1.5, 0), (15, 4, 0), (8.5, 7, 0), (7.6, 11, 0), (10, 15, 0), (17, 20, 1.4), (25, 28, 2.6), (28.6, 38, 3), (28.8, 44, 3),
                             (27.4, 49, 1.4), (28, 51, 0), (28, 54, 0), (24, 57, 0), (13, 64, 0), (7.8, 71, 0), (10.6, 76, 0), (11, 80, 0), (8, 86, 0), (3, 96, 0), (0, 98.5, 0)], 10, brass, 30)

    # The dial. The room adds a white face, 148 mm in front of the axis, and the hands: the inner ring covers its edge.
    p.turn((0, -121, 1630), [(199, 0), (199, 5), (197, 9), (193, 11), (190.5, 14), (188, 19), (184, 21), (181, 18), (181, 12)], dark, FRONT, 76)
    p.turn((0, -122, 1630), [(0, 6), (182, 6), (182, 20), (180.5, 24), (177, 26), (173.5, 24.6), (172, 23.2), (170, 23),
                             (154.4, 23), (152.6, 24.4), (152, 31), (150, 34), (147.6, 34), (145.6, 31.5), (145.4, 23), (0, 23)], brass, FRONT, 76)
    for i in range(12):
        a, r = tau * i / 12, 11 if i % 3 == 0 else 7
        p.turn((163 * sin(a), -144.8, 1630 + 163 * cos(a)), [(r, -.5), (r, 1.4), (r * .82, 3.6), (r * .45, 5), (0, 5.4)], inside, FRONT, 16)
    p.ball((0, -122, 1838), (17, 6, 17), brass, 20)       # a rising sun in the arch
    for a in range(12, 169, 26):
        p.tube([(26 * cos(radians(a)), -122, 1838 + 20 * sin(radians(a))), (62 * cos(radians(a)), -122, 1838 + 46 * sin(radians(a)))], [2.6, 5.4], brass, 10)

    for number, x, z in ((1, -81, 802), (2, 81, 898)):
        p.moving = f'brass weight {number}'
        groove = lambda h: [(29, h - 2.2), (27.4, h - .8), (27.4, h + .8), (29, h + 2.2)]
        p.turn((x, -72, z), [(0, 0), (6, .6), (8.4, 4), (7, 9), *soft([(8, 10), (20, 13), (29, 22), (29, 30)], [0, 3, 8, 0], 3), *groove(42), *groove(178),
                             *soft([(29, 188), (29, 197), (20, 206), (8, 209), (8, 218)], [0, 8, 3, 1, 0], 3), (0, 218)], brass, n=26)
        for y in (-7.5, 7.5):              # a pulley: the line goes down, round it, and up again
            p.box((x, -72 + y, z + 230), (9, 3, 40), 1.4, brass, steps=1)
        p.turn((x, -72, z + 240), [(0, -5), (15, -5), (15, -3), (12.4, 0), (15, 3), (15, 5), (0, 5)], brass, FRONT, 24)
        p.ball((x, -72, z + 240), (4, 11, 4), brass, 10)
        for s in (-1, 1):
            p.tube([(x + s * 13.6, -72, z + 238), (x + s * 13.6, -72, 1318)], 2.2, gold, 8, caps=False)
