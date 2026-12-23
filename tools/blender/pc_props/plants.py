"""House plants, the pony skeleton and the piece of a comet."""
from math import acos, atan2, cos, exp, log, pi, radians, sin, tan, tau

import bmesh
from mathutils import Matrix, Vector

from . import draw
from .kit import Prop, curve, soft, turned

UP = Vector((0, 0, 1))
BOTH = (-1, 1)          # the two sides of something that has a left and a right


def skin(p, rings, paint):
    """A closed skin over rings of points, as loft(), where paint(row, column) answers the colour of each field."""
    bm, paints = bmesh.new(), []
    rows = [[bm.verts.new(q) for q in ring] for ring in rings]

    def face(verts, colour):
        if colour not in paints:
            paints.append(colour)
        bm.faces.new(verts).material_index = paints.index(colour)
    for i in range(len(rows) - 1):
        for j in range(len(rows[0])):
            k = (j + 1) % len(rows[0])
            face((rows[i][j], rows[i][k], rows[i + 1][k], rows[i + 1][j]), paint(i, j))
    face(rows[0][::-1], paint(0, 0))
    face(rows[-1], paint(len(rows) - 2, 0))
    p.add(bm, faces=lambda f: paints[f.material_index])


def thorns(p, spots, paint):
    """Many small thorns as one shape. For each: where it stands, the way to its point, and half its foot, along the edge
    that it stands on and across it."""
    bm = bmesh.new()
    for at, way, along, across in spots:
        foot = [bm.verts.new(at - way * .3 + along * cos(a) + across * sin(a)) for a in (tau * i / 8 for i in range(8))]
        point = bm.verts.new(at + way)
        if along.cross(across).dot(way) < 0:
            foot.reverse()
        for i in range(8):
            bm.faces.new((foot[i - 1], foot[i], point))
    p.add(bm, paint=paint)


def flowerpot(p, at, clay, band, soil, foot, neck, rim, mouth, earth, saucer):
    """A turned clay pot in its saucer, with earth in it. The measures are (radius, height): the foot, the wall where the
    rim begins, the top of the rim outside and inside, the edge of the earth, and the lip of the saucer."""
    (r, low), (wall, under), (wide, top), (inner, _), (bed, level), (lip, deep) = foot, neck, rim, mouth, earth, saucer
    p.turn(at, soft([(0, low), (r, low), (wall, under + 1), (wall - 8, under + 1)], [0, 4, 0, 0], 2), clay, n=56)
    p.turn(at, soft([(wall - 8, under + 2), (wall - 2, under), (wide - 1, under), (wide, top), (inner, top), (bed, level - 9)], [0, 0, 3, 6, 6, 0], 3), band, n=56)
    p.turn(at, soft([(0, 0), (lip - 14, 0), (lip - 3, deep - 8), (lip, deep - 7), (lip, deep), (lip - 6, deep), (lip - 18, 4.5), (0, 4.5)],
                    [0, 4, 3, 2, 3, 3, 6, 0], 2), band, n=56)

    def ground(x, y):       # a mound with clods, in parts of its radius
        lumps = abs(sin(5 * x + 4 * y + 1)) + abs(sin(7 * y - 6 * x)) + .5 * abs(sin(13 * x + 5 * y + 2)) - 1.5
        return Vector(at) + Vector((x * bed, y * bed, level + bed * (.06 * (1 - x * x - y * y) + .03 * lumps)))
    p.loft([[ground(cos(a) * r, sin(a) * r) - UP * bed * max(0, r - .97) for a in (tau * k / 36 for k in range(36))] for r in (1.04, .97, .86, .73, .6, .46, .32, .16)], soil)


def juicy_leaf(p, out, foot, tip, bend, wide, above, below, margin, twist=0):
    """A leaf full of water: hollow above, round below, with a pale margin and small teeth that lean to its tip.
    foot and tip: (how far out, how high). bend: how many degrees it rises above the straight way at its foot."""
    side = UP.cross(out)
    a, chord = Vector(foot), Vector(tip) - Vector(foot)
    rise = Vector((-chord.y, chord.x)) * tan(radians(bend))

    def spot(t, x, y):
        """A point of the leaf: t along it, x across it, y above its middle, both in halves of its width there."""
        at, go = a + chord * t + rise * t * (1 - t), (chord + rise * (1 - 2 * t)).normalized()
        half = wide / 2 * (.8 + .2 * min(1, t / .2)) * max(1 - t ** 1.9, .006) ** .85
        c, s = cos(radians(twist * t)), sin(radians(twist * t))
        x, y = (x * c - y * s) * half, (x * s + y * c) * half
        return out * (at.x - go.y * y) + UP * (at.y + go.x * y) + side * x

    rings = []
    for t in (0, .1, .2, .3, .4, .5, .6, .7, .8, .88, .94, .98, 1):
        hollow, belly = -.36 + .75 * t ** 2, -.94 + .1 * t
        right = [(0, hollow), (.42, hollow * .8), (.74, hollow * .4), (.90, .06), (.98, .03), (1, -.07), (.93, -.18), (.72, belly * .64), (.38, belly * .93), (0, belly)]
        rings.append([spot(t, x, y) for x, y in right + [(-x, y) for x, y in right[-2:0:-1]]])
    bands = [above] * 3 + [margin] * 3 + [below] * 6 + [margin] * 3 + [above] * 3
    skin(p, rings, lambda i, j: bands[j])
    teeth, t = [], .22
    while t < .93:
        size = 1.25 - .6 * t
        for x in (-1, 1):
            root = spot(t, x, -.05)
            along = (spot(t + .02, x, -.05) - root).normalized()
            way = (spot(t, x * 1.5, 0) - root).normalized() * .85 + along * .5
            across = (spot(t, x, .5) - root).normalized()
            teeth.append((root, way * 5.4 * size, along * 2.9 * size, across * 1.5 * size))
        t += 14 * size / (chord.length * 1.1)
    thorns(p, teeth, margin)


@draw('potted_aloe')
def potted_aloe(p: Prop):
    """A rosette of thick leaves with toothed margins, in a clay pot with a rim and a saucer."""
    dark, lime, fresh = '#398449', '#8BC553', '#4EAC65'
    flowerpot(p, (0, 0, 0), '#C44843', '#FF9671', '#613032', (70, 5), (93, 134), (103, 163), (86, 163), (84, 146), (91, 19))
    for i in range(12):
        # Each leaf stands a golden angle further, so none is above another. The young ones in the middle stand up.
        way = 2.4 * i
        young = i % 3 == 1
        juicy_leaf(p, Vector((cos(way), sin(way), 0)), (21 - 1.1 * i, 138), (145 - 9 * i, 220 + 18 * i), 36 - 1.7 * i, 57 - .5 * i,
                   lime if young else fresh, fresh if young else dark, lime, 14 * (-1) ** i)


def broad_leaf(p, start, rise, root, tip, face, wide, green, dark, pale, both=False):
    """A broad leaf on its stalk. The blade hangs in a bow from root to tip and looks towards `face`. It is puffed up between
    its side veins, and the dark feather in its middle has a lobe on every vein. both: the feather shows on the back too.
    rise: which way, and how fast, the stalk leaves the stem at `start`."""
    along = tip - root
    long = along.length
    along = along.normalized()
    face = (face - along * face.dot(along)).normalized()
    side, veins, half, thick = along.cross(face), 6, wide / 2, 1.2

    def spot(u, v, h=0.0):
        """A point of the blade: u along it, v across it from edge to edge, h out of its middle. A row of points with one
        u runs along a side vein, so it sweeps to the tip."""
        s = abs(v)
        w = u + .3 * s * (1 - .35 * s) * 4 * u * (1 - u)
        x = half * v * max(.012, sin(pi * w ** .62)) ** .9 * (1 - .3 * w ** 5)
        r = abs(x) / half
        y = long * (w - .1 * r * r * exp(-(u / .16) ** 2))                          # two soft lobes behind the stalk
        z = long * .11 * sin(pi * w ** .8) + half * (.24 * r - .32 * r * r)          # the bow, and a fold along the middle rib
        z += 3.2 * abs(sin(pi * veins * u)) ** .7 * (4 * s * (1 - s)) ** .7 * (1 - u) + 2.6 * s ** 4 * sin(17 * w + 2 * v)
        return root + along * y + side * x + face * (z + h)

    feather = lambda u: .02 + .66 * max(0, sin(pi * (u - .07) / .86)) ** .6 * (.32 + .68 * (.5 + .5 * cos(tau * veins * u)) ** .7)
    rows, rings = [0, .02, .045, .07, *[k / 42 for k in range(4, 40)], .955, .98, 1], []
    edge = [(.33, 1), (.85, .62), (1.05, 0), (.85, -.62), (.33, -1)]                # a round edge, in halves of the thickness
    for u in rows:
        d = feather(u)
        reach = max((spot(u, 1) - spot(u, 0)).length, .5)
        front = [(v, 1) for v in (0, d / 2, d, d + (1 - d) * .35, d + (1 - d) * .7)]
        front += [(1 - (1.05 - x) * thick / (reach + 1.3), y) for x, y in edge] + [(d, -1), (0, -1)]
        k = max(.4, min(1, reach / 6))
        rings.append([spot(u, v, h * thick * k) for v, h in front + [(-v, h) for v, h in front[-2:0:-1]]])
    n = len(rings[0])
    inked = {0, 1, n - 1, n - 2} | ({10, 11} if both else set())
    skin(p, rings, lambda i, j: dark if j in inked and .07 <= rows[i] and rows[i + 1] <= .93 else green)
    lead = (spot(.02, 0) - root).normalized() * rise.length * .8
    stalk = [start * (1 - t) ** 2 * (1 + 2 * t) + rise * t * (1 - t) ** 2 + root * t * t * (3 - 2 * t) - lead * t * t * (1 - t)
             for t in (k / 12 for k in range(13))]
    p.tube(stalk + [spot(.012, 0)], [5.6, 5.2, 4.8, 4.4, 4.1, 3.9, 3.7, 3.6, 3.6, 3.7, 4.1, 4.8, 4.9, 4], green, 10)
    p.tube([spot(u, 0, .4) for u in (.01, .06, .13, .22, .32, .43, .55, .68, .81, .92, .99)], [3.4, 3.2, 2.9, 2.6, 2.3, 2.1, 1.8, 1.5, 1.2, .9, .6], pale, 10)


@draw('tv-room/plant')
def tall_plant(p: Prop):
    """A soft stem with nodes, and broad leaves with a dark feather and a pale middle rib that hang from curved stalks."""
    green, clay = '#4A8318', '#A9583D'
    dark, pale = ('#1A5210', 'leaf'), ('#8FBF45', 'leaf')
    p.moving = ''
    flowerpot(p, (-9, 50, 0), clay, clay, '#7F3D00', (95, 6), (121, 184), (135, 225), (117, 225), (112, 186), (113, 44))
    leaves = [('east', (1, 49, 474), (60, -5, 190), (140, 23, 588), (327, 27, 451), (.59, -.21, .78), 165),
              ('west', (-3, 47, 484), (-60, -10, 90), (-128, 4, 529), (-327, -47, 411), (-.49, -.13, .86), 140),
              ('north high', (-11, 42, 648), (6, 40, 150), (5, 110, 731), (-81, 293, 617), (.23, .60, .77), 165),
              ('north low', (-9, 44, 424), (-40, 60, 70), (-83, 157, 466), (-200, 260, 350), (-.46, .40, .79), 151),
              ('south high', (-11, 40, 686), (-10, -60, 130), (-48, -83, 758), (-115, -293, 688), (-.06, -.31, .95), 165),
              ('south low', (-10, 45, 372), (-6, -60, 100), (-38, -75, 434), (-40, -243, 337), (-.05, -.51, .86), 151),
              ('top', (-15, 37, 834), (-1, 0, 9), (-18, 37, 843), (-39, 55, 1100), (.95, .29, .07), 167)]
    for name, start, rise, root, tip, face, wide in leaves:
        p.moving = 'leaf ' + name
        broad_leaf(p, *map(Vector, (start, rise, root, tip, face)), wide, green, dark, pale, name == 'top')
    # The stem grows a little thinner above each node, and a scar runs round it where a leaf sits or sat.
    p.moving = 'stem'
    line, radii = [], []
    middle = curve([(-4, 53, 172), (-2, 50, 280), (-7, 44, 400), (-10, 40, 540), (-10, 38, 700), (-13, 36, 800), (-17, 37, 846)], 40)
    nodes = [172, 236, 300, 372, 424, 479, 562, 648, 686, 764, 846]
    for low, high in zip(nodes, nodes[1:]):
        for z, more in ((low + 2, .5), (low + 7, -.4), ((low + high) / 2, -.3), (high - 14, .1), (high - 6, 1), (high - 2, 1.3)):
            q = min(middle, key=lambda c: abs(c.z - z))
            line.append(Vector((q.x, q.y, z)))
            radii.append(15 - 9.5 * ((z - 172) / 674) ** 1.1 + more * (1 - .5 * (z - 172) / 674))
    p.tube(line, radii, green, 16)
    # The next leaf, still rolled up: one turn of a spiral, so its edge shows.
    roll = curve([(-12, 36, 766), (2, 32, 796), (14, 27, 838), (20, 24, 884)], 3)
    rings = []
    for k, q in enumerate(roll):
        t = k / (len(roll) - 1)
        r = 6.4 * (.55 + .45 * min(1, t / .3)) * (1 - t ** 2.6) + .25
        rings.append([q + Vector((cos(a), sin(a), .2 * sin(a))) * r * (.84 + .3 * i / 13) for i, a in enumerate(tau * i / 13 + 2.2 * t for i in range(14))])
    p.loft(rings, pale)


def facing(way):
    """A turn that points the z of a shape along `way`."""
    return Vector(way).to_track_quat('Z', 'Y').to_matrix()


def walk(line, pitch):
    """Places at equal steps along a line of points: (place, the way the line runs there)."""
    out, left = [], 0
    for a, b in zip(line, line[1:]):
        long = (b - a).length
        while left <= long:
            out.append((a.lerp(b, left / long), (b - a).normalized()))
            left += pitch
        left -= long
    return out


def bends(line, count):
    """`count` points of a fine line: more of them where it bends."""
    far = [0]
    for a, b, c in zip(line, line[1:], line[2:] + line[-1:]):
        far.append(far[-1] + (b - a).length * .012 + (b - a).angle(c - b, 0))
    return [next(q for q, f in zip(line, far) if f >= far[-1] * k / (count - 1) - 1e-6) for k in range(count)]


def plate(p, line, across, wide, thick, paint):
    """A flat bone along a line. across: the way it spreads. wide and thick: half its measures at each point of the line."""
    rings = []
    for i, at in enumerate(line):
        out = Vector(across).cross(line[min(i + 1, len(line) - 1)] - line[max(i - 1, 0)]).normalized()
        rings.append([at + Vector(across) * wide[i] * cos(a) + out * thick[i] * sin(a) for a in (tau * k / 16 for k in range(16))])
    p.loft(rings, paint)


def pin(p, at, out, brass):
    """The round head of a brass pin."""
    p.turn(at, [(5, -4), (5, 1), (3.6, 2.8), (0, 3.5)], brass, facing(out), 10)


def teeth(p, line, tall, paint):
    """A row of teeth along (place, the way it looks out), one tooth between each two places."""
    rings = []
    for (a, m), (b, n) in zip(line, line[1:]):
        for t, full in ((0, .55), (.3, 1), (.7, 1), (1, .55)):
            at, out = a.lerp(b, t), m.lerp(n, t).normalized()
            rings.append([at + out * x * (.5 + .5 * full) + UP * z * tall * full
                          for x, z in ((3.9, -.55), (3.9, .55), (2.1, 1), (-2.1, 1), (-3.9, .55), (-3.9, -.55), (-2.1, -1), (2.1, -1))])
    p.loft(rings, paint)


def pony_skull(p, bone, dark, brass):
    """A long nose and a round forehead, big eye sockets with a raised rim, small ears, and a jaw on a pin."""
    eyes = [(Vector((s * 45, -195, 352)), Vector((s * .76, -.62, .2)).normalized()) for s in BOTH]

    def head(q):
        q.ball((0, -171, 344), (50, 41, 44), bone, 32)
        q.ball((0, -200, 349), (43, 36, 32), bone, 32)
        q.tube([(0, -196, 334), (0, -238, 321), (0, -274, 307)], [38, 29, 25], bone, 28)
        q.ball((0, -275, 306), (27, 24.5, 25), bone, 28)
        q.ball((0, -141, 334), (30, 16, 24), bone, 24)
        for s, (eye, out) in zip(BOTH, eyes):
            q.tube([(s * 24, -168, 318), (s * 27, -202, 309), (s * 20, -238, 299), (s * 13, -268, 292)], [16, 19, 16, 13], bone, 16)      # the upper jaw
            q.tube([(s * 30, -138, 334), (s * 52, -160, 334), (s * 49, -194, 324), (s * 37, -224, 316), (s * 24, -246, 308), (s * 14, -262, 303)],
                   [6, 7, 7.5, 7, 6, 4], bone, 12)                                                                              # the cheek bone
            q.ball(eye - out * 7, (25.5, 25.5, 19), bone, 24, facing(out))
            q.ball((s * 32, -212, 322), 17, bone, 20)
            a = out.orthogonal().normalized()
            b = out.cross(a)
            q.tube([eye + (a * cos(t) + b * sin(t)) * 20.5 for t in (tau * k / 24 for k in range(24))], 6.8, bone, 12, closed=True)
            q.ball((s * 28, -154, 392), (10.5, 7.5, 27), bone, 20, turned(4, s * 7, 0))                                                  # an ear

    def holes(q):
        for s, (eye, out) in zip(BOTH, eyes):
            q.ball(eye + out * 5, (18, 18, 20), dark, 26, facing(out))
            q.ball((s * 11.5, -299, 317), (6.5, 9.5, 8), dark, 14, facing((s * .5, -1, .5)))
            q.ball((s * 28.5, -163, 397), (6.2, 7.5, 17), bone, 14, turned(4, s * 7, 0))
    p.cut(lambda q: q.melt(head, bone, 1.4, 9, 3700), holes)

    def jaw(q):
        for s in BOTH:
            q.tube([(0, -285, 256.5), (s * 13, -280, 256.5), (s * 20, -262, 256), (s * 25, -226, 257), (s * 32, -194, 266), (s * 38, -175, 288),
                    (s * 43, -167, 314)], [9, 9, 8, 8, 9, 7.5, 7], bone, 14)
            q.ball((s * 34, -186, 276), (6.5, 19, 19), bone, 20)
    p.melt(jaw, bone, 1.4, 6, 1100)
    for s in BOTH:
        pin(p, Vector((s * 48.5, -168, 305)), (s, 0, 0), brass)
        for z, tall in ((284, 9), (269, 7.5)):                                                          # cheek teeth
            teeth(p, [(Vector((s * (25 - k * 2.2), -214 - 12 * k, z - k * (z > 280))), Vector((s, 0, 0))) for k in range(4)][::s], tall, bone)
    for r, z, tall in ((22, 278, 9), (20.5, 266, 7)):                                                   # front teeth
        teeth(p, [(Vector((sin(a) * r, -273 - cos(a) * r, z)), Vector((sin(a), -cos(a), 0))) for a in (radians(28 * k) for k in (-2, -1, 0, 1, 2))], tall, bone)


@draw('pony_skeleton')
def pony_skeleton(p: Prop):
    """A classroom model of a small pony that crouches: round bones that hang together with brass pins, a rod through the
    spine, ribs that curve down to the breast bone."""
    bone, dark, brass = '#F2EAD8', ('#5A473D', 'ivory'), ('#C9A24B', 'brass')
    side = Vector((1, 0, 0))
    back = curve([(0, 126, 184), (0, 90, 197), (0, 40, 210), (0, -20, 218), (0, -75, 224), (0, -116, 238), (0, -146, 268), (0, -164, 308)], 6)
    tail = curve([(0, 212, 148), (0, 244, 131), (0, 268, 99), (0, 279, 58), (0, 277, 20)], 6)
    beads = walk(back, 23)

    def spine(q):
        for i, (at, way) in enumerate(beads):
            up, neck = way.cross(side), i > len(beads) - 6
            r = 13.5 if neck else 12.5
            q.tube([at - way * 9.8, at - way * 3.5, at + way * 3.5, at + way * 9.8], [r, r - 2, r - 2, r], bone, 16)
            tall = 20 if neck else 24 + 13 * exp(-((at.y + 45) / 42) ** 2)
            q.tube([at + up * 6, at + up * tall - way * tall * .3], [7.5, 6.5], bone, 14, .6, way)        # the fin on its back
            if neck or at.y > 85:
                q.tube([at - side * 21 - way * 2, at, at + side * 21 - way * 2], [5.5, 6.5, 5.5], bone, 12, .65, way)
        for i, (at, way) in enumerate(walk(tail, 17.5)):
            r = 9.4 - .6 * i
            q.tube([at - way * 7, at - way * 2, at + way * 2, at + way * 7], [r, r - 1.2, r - 1.2, r - .5], bone, 14)
    p.melt(spine, bone, 1.1, 6, 4750)
    p.tube(back[::3] + [back[-1]], 4, brass, 7)
    p.tube([(0, 200, 152)] + tail[:22:3], 2.8, brass, 6)

    for y, wide in ((-98, 78), (-54, 97), (-10, 116), (34, 119), (78, 102)):
        top = min(back, key=lambda q: abs(q.y - y)).z
        for s in BOTH:
            path = curve([(s * 7, y, top), (s * wide * .45, y + 3, top + 7), (s * wide * .86, y + 9, top - 22), (s * wide, y + 13, (top + 72) / 2 + 8),
                          (s * wide * .86, y + 9, 104), (s * wide * .5, y + 2, 79), (s * 10, y - 3, 74)], 10)
            p.tube(bends(path, 15), [6.2 + 1.2 * sin(pi * k / 14) + 1.5 * (k > 12) for k in range(15)], bone, 10, .88, (0, 1, 0))

    # Legs: shoulder or hip, elbow or hock, knee or fetlock, hoof.
    legs = [[Vector((s * x, y, z)) for x, y, z in leg] for s in BOTH for leg in
            (((93, -104, 160), (145, -80, 80), (154, -168, 26), (112, -213, 0)), ((86, 183, 141), (149, 238, 72), (154, 142, 26), (118, 76, 0)))]
    hinges = [(a - b).cross(c - b).normalized() for a, b, c, d in legs]

    def disc(q, at, axis, r, half):
        q.turn(at - axis * half, soft([(0, 0), (r, 0), (r, half * 2), (0, half * 2)], 2.5, 2), bone, facing(axis), 20)

    def girdles(q):
        """The shoulder blades, the pelvis, the breast bone and the lower bone of each leg."""
        for s in BOTH:
            blade = curve([(s * 93, -103, 163), (s * 90, -96, 188), (s * 76, -84, 216), (s * 56, -72, 240)], 3)
            plate(q, blade, (0, .99, .12), (9, 9, 11, 14, 17, 20, 23, 25, 25, 20), (8, 7, 6, 5.5, 5, 5, 5, 5, 5, 4), bone)
            q.tube([blade[k] + Vector((s * x, 0, z)) for k, x, z in ((8, 2, 1), (7, 4, 3), (4, 6, 4), (1, 5, 3))], [2.5, 4, 5, 5], bone, 10)      # its ridge
            hip = Vector((s * 72, 182, 143))
            q.ball(hip, 15, bone, 20)
            q.tube([hip + Vector((s * 9, cos(a) * 15, sin(a) * 15)) for a in (tau * k / 16 for k in range(16))], 5, bone, 10, closed=True)
            plate(q, [hip.lerp(Vector((s * 46, 141, 181)), t) for t in (.1, .3, .5, .7, .9, 1)], (.98, -.17 * s, -.03 * s),
                  (11, 13, 19, 27, 35, 36), (9, 7.5, 6, 5.5, 5.5, 5), bone)                                # a wing of the pelvis
            q.tube([(s * 12, 146, 182), (s * 46, 137, 186), (s * 79, 137, 177)], [8, 7.5, 9], bone, 12)
            q.tube([hip, (s * 56, 208, 126), (s * 36, 216, 118)], [11, 8.5, 9.5], bone, 12)                # the seat bone
            q.tube([hip, (s * 40, 178, 119), (0, 180, 114)], [10, 8, 9], bone, 12)
            q.tube([(s * 36, 214, 119), (s * 14, 200, 113), (0, 190, 113)], 7.5, bone, 12)
        q.tube([(0, 140, 178), (0, 178, 165), (0, 210, 149)], [17, 14, 9], bone, 16)
        for k in range(4):
            q.ball((0, 146 + 18 * k, 194 - 9 * k), (4.5, 7, 9), bone, 12)
        q.tube([(0, -116 + 6.8 * k, 74.5) for k in range(31)], [13 + 2 * cos(tau * k / 6) for k in range(31)], bone, 16, .74, side)      # the breast bone
        for (a, b, c, d), axis in zip(legs, hinges):
            way = (c - b).normalized()
            disc(q, b, axis, 12.5, 4.5)
            q.tube([b + way * 6, b + way * 19, b.lerp(c, .5), c - way * 21, c - way * 8], [5, 8.2, 7.2, 7.8, 11.5], bone, 16)
            u = way.cross(UP).normalized()
            q.tube([c - way * 6 + (u * cos(t) + u.cross(way) * sin(t)) * 10.8 for t in (tau * k / 16 for k in range(16))], 3.8, bone, 10, closed=True)

    def limbs(q):
        """The upper bone and the foot of each leg. The upper bone holds the lower one between two discs."""
        for (a, b, c, d), axis in zip(legs, hinges):
            way = (b - a).normalized()
            q.ball(a, 14, bone, 20)
            q.tube([a + way * 8, a.lerp(b, .45), b - way * 21], [10, 7.6, 8.8], bone, 14)
            for s in BOTH:
                disc(q, b + axis * s * 9.4, axis, 12.5, 4.7)
                q.tube([b + axis * s * 8.4, b - way * 12 + axis * s * 6.6, b - way * 22], [5.4, 6, 8.2], bone, 12)
            top = d + UP * 23 + (c - d) * .14
            q.ball(c, 12.5, bone, 20)
            q.tube(curve([c + (top - c) * .2, c.lerp(top, .6), top - UP, top + (d - c) * .1 - UP * 12], 3), [8, 7.8, 7.8, 8, 8.8, 10, 11, 11.5, 11.5, 11.5], bone, 14)
    p.melt(girdles, bone, 1.2, 6, 4600)
    p.melt(limbs, bone, 1.2, 6, 3000)
    for (a, b, c, d), axis in zip(legs, hinges):
        pin(p, a + Vector((a.x, 0, 0)).normalized() * 13.6, (a.x, 0, 0), brass)
        level = (c - b).cross(UP).normalized()
        for s in BOTH:
            pin(p, b + axis * s * 13.9, axis * s, brass)
            pin(p, c + level * s * 12.3, level * s, brass)
        # A hoof leans towards its leg, and grows wider to the ground.
        toe = (d - c).normalized()
        toe.z = 0
        rings = []
        for r, z, lean in ((20, 0, 0), (21.6, 1.2, 0), (21.9, 3.4, .02), (18.6, 16.5, .42), (17.5, 20.2, .58),
                           (18, 22.4, .68), (18.4, 24.6, .8), (17.4, 27, .92), (14.8, 28.7, 1), (9, 29.4, 1)):
            tilt = Matrix.Rotation(radians(26 * lean), 3, UP.cross(-toe))
            rings.append([d - toe * 12 * lean + UP * z + tilt @ Vector((cos(k) * r, sin(k) * r, 0)) for k in (tau * i / 18 for i in range(18))])
        p.loft(rings, bone)

    pony_skull(p, bone, dark, brass)


@draw('shelter_comet')
def shelter_comet(p: Prop):
    """A piece of a comet: a lump that melted on its way down. The air scooped marks into it like thumbs into clay, and stones
    hit it while it was soft, so the craters have splashed rims."""
    body, rim, floor = '#655977', '#958398', '#38324C'
    craters = [((.1, -.9, .66), 21), ((-.9, -.6, .15), 20), ((.91, -.6, 0), 18), ((.32, .81, .7), 22), ((-.72, .55, .42), 11.5), ((.95, .38, .3), 8.5),
               ((-.36, -.95, -.2), 8.5), ((-.35, 1, -.15), 8), ((.74, -.06, .74), 6.5), ((-.5, -.16, .9), 7),
               ((-.3, -.3, .93), 3.4), ((-.32, .04, .97), 2.6), ((-.62, .06, .8), 2.4), ((.42, -1, -.24), 3.6), ((.52, -.95, -.05), 2.6), ((.75, .72, .05), 3.4), ((.6, .85, -.1), 2.6)]
    holes = []
    for way, size in craters:
        n = Vector(way).normalized()
        a = n.orthogonal().normalized()
        holes.append((n, a, n.cross(a), radians(size)))

    def even(k, n):
        """Direction k of n that lie evenly around a ball, from the top down."""
        z = 1 - (2 * k + 1) / n
        return Vector((sin(2.399963 * k) * (1 - z * z) ** .5, cos(2.399963 * k) * (1 - z * z) ** .5, z))

    def seen(d, i):
        """Where a direction lies as crater i sees it: how far from its middle (1 is the crest of the rim), and at which side."""
        n, a, b, size = holes[i]
        t = atan2(d.dot(b), d.dot(a))
        return acos(max(-1, min(1, d.dot(n)))) / (size * uneven(t, i)), t

    uneven = lambda t, i: 1 + .08 * sin(2 * t + i) + .05 * sin(3 * t + 2 * i)       # no crater is a perfect circle
    splash = lambda t, i: 1.18 + .045 * sin(5 * t + i) + .03 * sin(8 * t + 3 * i)   # the ragged edge of its rim
    inside = lambda t, i: .83 + .07 * sin(t + i)                                    # and where its dark hollow ends
    ease = lambda x: min(max(x, 0), 1) ** 2 * (3 - 2 * min(max(x, 0), 1))
    lumps = [(Vector(way).normalized(), up, sharp) for way, up, sharp in (((-.45, -.05, .9), 13, 3.5), ((.85, .3, .1), 9, 4), ((-.7, .6, -.3), 9, 4), ((.1, -.9, -.5), 7, 5),
                                                                      ((.35, .1, .95), -8, 7), ((-.95, .1, .2), -5, 7), ((.3, .9, -.1), -6, 6))]
    thumbs = [((even(k, 30) + Vector((sin(9 * k), sin(5 * k), sin(7 * k))) * .2).normalized(), 1.6 * sin(4 * k)) for k in range(30)]

    def place(d):
        """The point of the rock in this direction."""
        high = 82 + sum(up * exp(sharp * (d.dot(n) - 1)) for n, up, sharp in lumps)
        high -= 2.7 * log(sum(exp(50 * (d.dot(n) - 1) + wide) for n, wide in thumbs))      # hollows that meet in soft ridges
        high += .45 * sin(14 * d.x + 5 * d.y) * sin(13 * d.y - 4 * d.z) * sin(12 * d.z + 6 * d.x)
        for i, (_, _, _, size) in enumerate(holes):
            far, t = seen(d, i)
            if far < 1.9:
                wide = size * 84
                crest = wide * (.2 + .06 * sin(t + i)) if size > .1 else .4
                high += -wide * .42 + (wide * .42 + crest) * ease((far - .3) / .7) if far < 1 else crest * (1 - ease((far - 1) / .9))
        return Vector((d.x * high * 1.12, d.y * high * .97, d.z * high))

    ways = []
    for i, (n, a, b, size) in enumerate(holes):
        # Rings of points around each crater, two of them exactly where its colours change.
        many, rings = ((48, (0, .2, .34, .46, .57, .67, 'in', 1, 'out', 1.36, 1.52)) if size > .25 else
                       (28, (0, .34, .6, 'in', 1, 'out', 1.45)) if size > .1 else (14, (0, .5, 'in', 1.2, 1.55)))
        for far in rings:
            for t in (tau * k / many for k in range(many if far else 1)):
                angle = size * uneven(t, i) * {'in': inside, 'out': splash}.get(far, lambda t, i: far)(t, i)
                d = n * cos(angle) + (a * cos(t) + b * sin(t)) * sin(angle)
                if far in ('in', 'out') or far <= 1.2 or all(seen(d, j)[0] > 1.3 for j in range(len(holes)) if j != i):
                    ways.append(d)
    # The rest of the surface has its points evenly, but none on the flat foot.
    ways += [d for d in (even(k, 5600) for k in range(5600)) if d.z > -.8 and all(seen(d, i)[0] > 1.5 for i in range(len(holes)))]
    # Seen from the middle, the skin is the hull of all these directions.
    bm = bmesh.new()
    for d in ways:
        bm.verts.new(d * 100)
    bmesh.ops.convex_hull(bm, input=list(bm.verts))
    colours = {}
    for f in bm.faces:
        d = sum((v.co for v in f.verts), Vector()).normalized()
        near = [(i, *seen(d, i)) for i in range(len(holes))]
        colours[f] = (floor if any(far < inside(t, i) for i, far, t in near) else
                      rim if any(far < splash(t, i) and holes[i][3] > .1 for i, far, t in near) else body)
    for v in bm.verts:
        v.co = place(v.co.normalized())
    lo, hi = (Vector([f(v.co[i] for v in bm.verts) for i in range(3)]) for f in (min, max))
    for v in bm.verts:
        v.co = Vector([p.lo[i] + (v.co[i] - lo[i]) * p.size[i] / (hi[i] - lo[i]) for i in range(2)] + [v.co.z * (p.hi.z / hi.z if v.co.z > 0 else 1.2)])
        v.co.z = p.lo.z + 5 * log(1 + exp((v.co.z - p.lo.z) / 5))                   # it lies on a flat foot with a round edge
    p.add(bm, faces=lambda f: colours[f])
