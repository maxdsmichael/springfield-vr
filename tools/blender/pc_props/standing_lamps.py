"""Lamps that stand: on the floor, on a night table, on a desk and on a workbench.

Drawings only. behaviours/lamp.gd lights the parts with "shade" or "bulb" in their name, and there only the old paints. So a
shade has no new colours, and the brass that carries it belongs to the stand: it stays metal when the lamp is on.
"""
from math import atan2, cos, degrees, pi, radians, sin, tau

from mathutils import Vector
from mathutils.geometry import interpolate_bezier

from . import draw
from .kit import Piece, Prop, X, arc, around, curve, oblong, turned

BRASS = ('#C9A43A', 'brass')
FELT = ('#2F4A40', 'linen')
OPAL = ('#FFF3D6', 'glass')
MIDDLE = (0, 0, 0)


def take_in(p, word):
    """The room makes a bulb, a switch or a button from a plain ball, box or rod, as a part of its own. This takes in the one
    with this word in its name, as a moving part. Answers its box, or None in a room without it."""
    first = p.pieces[0]
    piece = next((q for q in p.pieces[1:] if word in q.ob.name), None)
    if not piece:
        ob = next((o for o in first.ob.children if o.type == 'MESH' and word in o.name), None)
        if not ob:
            return None
        ob.name = ob.name.replace('.', '_')        # the second lamp of a room: the game writes the point in "lamp shade.001" like this
        piece = Piece(ob, ob.matrix_local.inverted() @ first.frame)
        p.pieces.append(piece)
    return tuple(Vector([f(q[i] for q in piece.points) for i in range(3)]) for f in (min, max))


def bend(a, b, rise, fall, step):
    """Points at even distances on a bent pipe that leaves a upwards and comes down into b. rise, fall: how long it keeps to that."""
    a, b = Vector(a), Vector(b)
    line = interpolate_bezier(a, a + Vector((0, 0, rise)), b + Vector((0, 0, fall)), b, 200)
    out, gone = [a], 0
    for q, r in zip(line, line[1:]):
        gone += (r - q).length
        if gone >= step:
            out.append(r)
            gone -= step
    return out if (out[-1] - b).length < step * .4 else [*out, b]


def pear(p, at, r, neck, tall, paint, turn=None, n=22):
    """A light bulb without its thread: a globe of radius r around `at` that runs into its neck. tall: how far away the neck ends."""
    side = [(r * cos(radians(a)), r * sin(radians(a))) for a in range(-90, 43, 12)]
    p.turn(at, [*side, *curve([side[-1], (neck + (r - neck) * .26, r * .5 + tall * .5), (neck, tall * .92), (neck, tall)], 3)[1:], (0, tall)], paint, turn, n)


def shade(p, line, folds, skin, lining, tape, cord, hems=(12, 12), wall=3.0):
    """A lampshade around the z axis: cloth in soft pleats, a smooth lining, and at both rims a wire ring bound with tape, with
    a thin cord where the tape ends. line: (radius, height, how deep the pleats are), from the bottom up. hems: how high the
    tape is at the bottom and at the top."""
    n, cloth = folds * 8, [Vector(q) for q in line]
    cloth[0], cloth[-1] = (a.lerp(b, h * .5 / abs(b.y - a.y)) for a, b, h in ((cloth[0], cloth[1], hems[0]), (cloth[-1], cloth[-2], hems[1])))
    fold = [1 - abs(sin(pi * k / 8)) for k in range(n)]
    p.loft([[((r - deep * fold[k]) * cos(tau * k / n), (r - deep * fold[k]) * sin(tau * k / n), z) for k in range(n)] for r, z, deep in cloth], skin, caps=False)
    p.turn(MIDDLE, [(r - deep - wall, z) for r, z, deep in cloth[::-1]], lining, n=48)
    for (r, z, _), (r_next, z_next, _), deep, tall in ((line[0], line[1], cloth[0].z, hems[0]), (line[-1], line[-2], cloth[-1].z, -hems[1])):
        lean, wide = (r_next - r) / (z_next - z), deep + wall + 3
        ring = [(r + 1.6 - wide / 2 + x + lean * (tall / 2 + y), z + tall / 2 + y) for x, y in oblong(wide, abs(tall), min(wide, abs(tall)) * .42, 3)]
        p.turn(MIDDLE, [*ring, ring[0]], tape, n=72)
        p.turn((0, 0, z + tall), arc((r + 1 + lean * tall, 0), 1.9, 0, 360, 6), cord, n=72)


def spider(p, r, z, hub, drop, paint, turn=30):
    """Three arms of wire from a hub of radius `hub` out to the top ring of a shade. drop: how far the hub hangs below the ring."""
    for a in (turn, turn + 120, turn + 240):
        out = Vector((cos(radians(a)), sin(radians(a)), 0))
        p.tube(curve([out * hub + Vector((0, 0, z - drop)), out * (hub + (r - hub) * .3) + Vector((0, 0, z - drop)),
                      out * (hub + (r - hub) * .75) + Vector((0, 0, z - drop * .4)), out * r + Vector((0, 0, z))], 3), 2.6, paint, 8)


def band(p, r, z, w, paint, n=None):
    """A thin round ring around the z axis."""
    p.turn((0, 0, z), arc((r, 0), w, 0, 360, 8), paint, n=n or around(r))


# ---------- on a desk and on a workbench ----------

@draw('work_light')
def work_light(p: Prop):
    """An enamelled bench lamp: a spun bell with cooling slots, a hose that keeps its bend, and a push button in the foot."""
    red, dark, steel, cream, brass = '#D94730', '#242638', '#888E9D', '#FFE5AC', '#EAA44B'
    head = Vector((230, 0, 0))
    lit, own = take_in(p, 'desk lamp bulb'), any('bulb' in o.name for o in p.pieces[0].ob.children)
    pushed = take_in(p, 'button')

    p.moving = ''
    p.turn(MIDDLE, [(0, 0), (100, 0), (103.8, 1.2), (105, 4), (105, 10), (0, 10)], dark, n=48)
    p.turn(MIDDLE, [(96, 8.6), (104, 8.6), *arc((104.6, 14), 5.4, -80, 62, 5), (103, 19.8), (98, 21.8), (95.6, 23.4), (93.8, 26), (90.6, 27.4),
                    (76, 29.4), (52, 31), (24, 32)], red, n=48)
    p.turn(MIDDLE, [(27, 30.6), (27.4, 33.4), (26, 35.6), *curve([(23.6, 36.4), (19.4, 39.6), (17.6, 44.6), (17.4, 49)], 2)], steel)
    p.turn(MIDDLE, [(16, 48.6), (18.4, 49.4), (18.8, 52), (18.4, 54.6), (16, 55.4)], dark)
    p.turn(MIDDLE, [(16.4, 55), (17.8, 56), (18.2, 58), (18.2, 67.6), (16.8, 71), (13.6, 73), (10, 73.4)], steel)
    p.screw((0, -18.2, 63), 3.6, steel, turned(x=90))
    p.tube([(0, 0, 72), (0, 0, 281)], 11, dark, caps=False)
    for z in (85, 95, 105, 260, 270, 280):
        p.turn((0, 0, z), [(10.6, -2.6), (12.4, -1.8), (13, 0), (12.4, 1.8), (10.6, 2.6)], steel)
    hose = bend((0, 0, 282), head + Vector((0, 0, 349)), 152, 134, 3)
    p.tube(hose, [(11.3, 11.3, 9.2)[k % 3] for k in range(len(hose))], dark, 12, ref=(0, 1, 0), caps=False)

    p.turn(head, [(24, 317.4), (27, 318.4), (28.2, 321), (28.2, 325.4), (27, 328), (23, 328.8)], dark)
    p.turn(head, [(23, 328), (24.2, 329.4), (24.2, 332.4), (22.8, 334.4), *curve([(20.4, 335.4), (16.6, 338.6), (15.2, 343)], 2), (15.4, 344.4), (15.4, 349.6), (14, 351.6), (9, 352)], steel)
    wall = [(93.6, 217), *arc((97, 217), 3, 200, 445, 4), (95.4, 222.6), *curve([(94.6, 227), (90.6, 241), (81.4, 257), (67, 270.6), (50, 280)], 2),
            (39, 284.8), (33.8, 288.4), (31.8, 294), (31.8, 312), (30.6, 315.8), (27.4, 318), (20, 318)]
    lining = [(20, 315), (28.8, 313), (28.8, 293), (32.4, 284.6), (48.6, 277), (65, 267.4), (78.4, 254.4), (87.4, 239.4), (91.8, 226), (93.6, 217)]

    def slots(part):
        for a in range(0, 360, 36):
            part.box(head + turned(z=a) @ Vector((30, 0, 302.6)), (12, 5, 15), 2.45, cream, turned(z=a), 2)
    # The sides of the slots are cream too: red ones look like chips in the lining, seen from below.
    p.cut(lambda part: part.turn(head, [*wall, *lining], [red] * len(wall) + [cream] * (len(lining) - 1), n=54), slots)
    p.turn(head, [(0, 281), (14.6, 281), (15, 270), (16.4, 268.6), (19.4, 268.6), (21, 270), (21.4, 273), (21.4, 288), (23.6, 292), (23.6, 315)], steel, n=24)
    if lit or not own:
        p.moving = 'bulb'
        pear(p, head + Vector((0, 0, 244.8)), 34.6, 13.8, 37, ('old', 0) if lit else OPAL)

    p.moving = ''
    p.turn((0, 64, 0), [(19.4, 27), (19.4, 33.6), (18.6, 35.8), (16.8, 37), (15, 36.6), (14.2, 35), (14.2, 31.6), (0, 31.6)], brass, n=32)
    p.moving = 'button'
    p.turn((0, 64, 0), [(0, 32), (12, 32), (13, 33), (13, 39.4), (12.4, 41.6), (11, 42.8), (9, 42.8), (6, 42.1), (0, 41.8)], ('old', 0) if pushed else cream, n=28)


@draw('table_lamp')
def table_lamp(p: Prop):
    """A library lamp: a tilted oval glass, green outside and white inside, over two small bulbs, on a turned brass stand."""
    brass, green, white = '#E0A83C', '#2F8562', '#FBF3DC'
    p.turn(MIDDLE, [(0, 0), (88, 0), (90, 1.2), (90, 4), (0, 4)], FELT)
    p.turn(MIDDLE, [(88, 2.4), (92, 2.6), *arc((91.4, 8.2), 5.6, -70, 80, 5), (90.6, 14.6), (90.6, 16.6), *arc((87.6, 19), 2.6, -20, 90, 3), (83, 22.4),
                    *curve([(80, 23), (62, 25.6), (46, 31), (35, 38)], 2), (33.4, 40.6), (31.6, 42), (29, 42.4), *curve([(25, 43.4), (17, 48.4), (12.6, 55), (11, 62)], 2)], brass, n=48)
    knop = [(9.4, 160), (12.6, 161), (13.4, 163.4), (12.6, 165.8), (10.6, 167), (10.2, 169.4), *curve([(12, 172.4), (17, 178), (19, 186.4), (17, 194.8), (12, 200.4)], 2),
            (10.2, 203.4), (10.6, 205.8), (12.6, 207), (13.4, 209.4), (12.6, 211.8), (9.4, 212.8)]
    p.turn(MIDDLE, [(10.4, 60), (12.6, 60.8), (13.2, 63), (12.6, 65.2), (10.4, 66), (9.8, 72), (9.4, 100), *knop, (9, 240), (8.6, 360),
                    (11, 361), (11.8, 363.6), (11.4, 367), (9, 369)], brass, n=24)
    p.ball((0, 0, 380), 15, brass, 20)                      # the joint that lets the glass tilt

    p.stand((0, -12, 335), turned(x=-14))
    out = [(143.4, 0), (145, 2.4), (144.4, 6), (142.4, 10), *curve([(141.6, 16), (139.8, 28), (132.6, 48), (118, 66.6), (96, 81), (66, 91), (32, 96.4), (14, 97.4)], 2)]
    p.turn(MIDDLE, [(138.6, 3), (139.4, .4), (141.2, -.8), *out, *[(r - 4 if r > 60 else r - .6, z - (3.8 if r < 120 else 2)) for r, z in out[:3:-1]], (138.6, 3)],
           [white] * 2 + [green] * len(out) + [white] * (len(out) - 3), oval=(1, .593), n=72)
    p.turn(MIDDLE, [(0, 93), (17, 93), (19, 95), (19.4, 97.6), (18.6, 100), (15, 101.6), (10, 104), (7.6, 107), (7.4, 109.4), (9.4, 111), (12, 114), (12.8, 118), (11.4, 122.4),
                    (7.6, 125.6), (4.8, 127), (4.4, 128.6), (4.6, 130), (3.4, 131.6), (0, 132)], brass)
    p.turn(MIDDLE, [(6, 50), (6, 86), (9, 88), (20, 89.6), (21, 92), (20, 95)], brass)
    for side in (-1, 1):                                    # a holder with a small bulb on each side of the joint
        way, at = turned(y=90 * side), (0, 0, 49)
        p.turn(at, [(5, 10), (5, 17), (10, 19.6), (12.6, 23), (12.6, 40), (13.4, 41.4), (13.4, 44), (12, 45), (0, 45)], brass, way, 20)
        pear(p, Vector(at) + way @ Vector((0, 0, 78)), 18, 9.4, 34, OPAL, way @ turned(x=180), 18)


# ---------- on the floor ----------

@draw('floor_lamp')
def floor_lamp(p: Prop):
    """A reading lamp: a heavy cast foot, an iron pipe bent over at the top, and a linen shade on a ring with three arms."""
    iron, cream = '#2B2830', '#F5E6B8'
    foot, hang = Vector((194, -122, 0)), Vector((-195, 125, 0))
    lit, box, pushed = take_in(p, 'bulb'), take_in(p, 'switch'), take_in(p, 'button')
    p.moving = ''
    p.turn(foot, [(0, 0), (184, 0), (187, 1.2), (188, 4), (188, 8), (0, 8)], ('#1E1C22', 'rubber'), n=64)
    p.turn(foot, [(184, 5), (191, 5), (194, 7), (195, 11), (194.6, 17), *arc((184.4, 18.6), 10, 5, 80, 5), (183, 28.2), (180.4, 28.6), (178.6, 30.6), (175, 31.6),
                  *curve([(170, 31.8), (120, 34.4), (70, 36.4), (45, 38.4)], 2), (42, 39.4), (40.6, 42), (38.6, 43.8), (35, 44.4),
                  *curve([(31, 45.4), (25, 50), (22.6, 58), (22, 68)], 2), (21, 69.4), (17, 69.8)], iron)
    pipe = bend(foot + Vector((0, 0, 1396)), hang + Vector((0, 0, 1366)), 290, 268, 24)
    p.tube([foot + Vector((0, 0, 40)), *pipe], 17.6, iron, 24, ref=(0, 1, 0), caps=False)
    for z, r in ((520, 21), (1390, 22)):                    # the pipe comes in three lengths
        p.turn(foot + Vector((0, 0, z)), [(17, -17), (r - 1.4, -17), (r, -15.4), (r, -2), (r - 1.6, -.8), (r - 1.6, .8), (r, 2), (r, 15.4), (r - 1.4, 17), (17, 17)], iron)

    p.stand(hang)
    p.moving = 'shade'                                      # with the collar and the holder, as in the old shape
    p.turn(MIDDLE, [(9, 1341), (22, 1341), (24, 1343), (24, 1370), (22, 1374), (17, 1375)], iron)
    p.turn(MIDDLE, [(0, 1318), (15, 1318), (17, 1320), (17, 1330), (15, 1332), (10, 1333), (10, 1343)], BRASS)
    p.turn(MIDDLE, [(9, 1240), (9, 1320)], iron)
    neck = lit[0].z + (lit[1].z - lit[0].z) * .86 if lit else 1170
    p.turn(MIDDLE, [(0, neck + 14), (15.4, neck + 14), (15.8, neck + 1), (17, neck), (20, neck), (21.4, neck + 1.6), (21.4, neck + 9), (19.6, neck + 11), (19.6, neck + 52),
                    *curve([(18.6, neck + 58), (13, neck + 66), (9, neck + 70)], 2)], BRASS)
    spider(p, 105, 1335, 13, 10, iron)
    shade(p, [(193, 1090, 3), (189.6, 1100, 4), (172, 1152, 6), (132, 1272, 5), (112.4, 1331, 3), (109, 1341, 2)], 36, cream, cream, cream, iron)
    if lit:
        p.moving = 'bulb'
        pear(p, (0, 0, lit[0].z + 34.8), 34.8, 15, lit[1].z - lit[0].z - 34.8, ('old', 0))

    p.stand()
    if box:
        p.moving = 'switch'
        mid, size = (box[0] + box[1]) / 2, box[1] - box[0]
        for side in (-1, 1):                                # two halves, screwed together around the pipe
            p.box(mid + Vector((side * size.x * .254, 0, 0)), (size.x * .492, size.y, size.z), 5, ('old', 0))
        for y in (-1, 1):
            for z in (-1, 1):
                p.screw((box[0].x, mid.y + y * size.y * .34, mid.z + z * size.z * .38), 3.4, ('old', 0), turned(y=-90))
    if pushed:
        mid, face = (pushed[0] + pushed[1]) / 2, box[0].x if box else pushed[1].x
        p.turn((face, mid.y, mid.z), [(16.4, -2), (16.4, 2), (15, 3.8), (13.6, 3.4), (13, 2), (13, -2)], ('old', 0), turned(y=-90))
        p.moving = 'button'
        deep = pushed[1].x - pushed[0].x
        p.turn((pushed[1].x, mid.y, mid.z), [(0, 0), (12, 0), (12, deep - 4), (11, deep - 1.6), (8, deep - .4), (0, deep)], ('old', 0), turned(y=-90))


@draw('living-room/standing lamp')
def standing_lamp(p: Prop):
    """The twin of the lamp in the TV room: a stepped foot with brass rings, a ball joint, a blue crook and a red pleated shade.
    A loop of wire under the bulb holds the chain."""
    plum, blue, cream, red, orange, brass = '#70386E', '#337A95', '#FEF3AB', '#93321A', '#BA5207', ('old', 1)
    p.moving = ''
    p.stand((-195, 122, 0), turned(z=-32.1))                # x points from the pole to the shade
    p.turn(MIDDLE, [(0, 0), (184, 0), (188, 1.4), (189, 4), (189, 8), (0, 8)], ('#2A1C30', 'rubber'), n=64)
    p.turn(MIDDLE, [(185, 5), (192, 5.4), (196.6, 8.6), (198.4, 14), (197, 20), (193, 24.6), (187, 27.6), (180, 29), (175, 31), *curve([(172, 34), (161, 42), (142, 50.6), (114, 57.6), (74, 62.6), (46, 67)], 2),
                    *curve([(40, 69.6), (32, 79), (28, 93), (26.4, 105)], 2), (24, 110), (19, 113.4), (16, 118)], plum)
    p.tube([(0, 0, 112), (0, 0, 1416)], 16, plum, caps=False)
    for r, z, w in ((190.6, 26.6, 3), (27.4, 97, 3.6), (16.6, 134, 3), (16.6, 1340, 3), (24.6, 1412, 3)):
        band(p, r, z, w, brass)

    p.turn(MIDDLE, [(15, 1408), (22, 1408), (24.6, 1411), (25, 1415), (25, 1434), (23, 1438), (27, 1440), (30, 1446)], blue)
    p.ball((0, 0, 1467), 53, blue, 40)
    p.turn((0, 0, 1467), [(27, 42), (28, 50), (26.6, 54), (28, 56), (28, 74), (26, 77.4), (17, 79)], blue, X)
    band_at = [(28.6 * cos(tau * k / 28), 28.6 * sin(tau * k / 28)) for k in range(28)]
    p.tube([(77, a, 1467 + b) for a, b in band_at], 2.6, brass, 8, closed=True, ref=(1, 0, 0))
    for side in (-90, 90):                                  # the bolt that the joint turns on
        p.turn((0, 0, 1467), [(0, 46), (24, 46), (25, 48), (25, 50.8), (23.2, 53), (20.6, 53.4), (18.8, 52), (16.4, 52.2), (9, 55), (0, 56)], brass, turned(x=side))
    arch = [(324 - 136 * cos(radians(a)), 1491 + 91 * sin(radians(a))) for a in range(72, 181, 12)]
    p.tube([(x, 0, z) for x, z in curve([(20, 1467), (76, 1467), (118, 1467), (147, 1471), (170, 1481.6), (187, 1497), (202, 1515), (217, 1534.5), (234, 1552.4), (255, 1567.5),
                                               *arch, (460, 1440), (460, 1380), (460, 1338)], 3)], 18, blue, 24, ref=(0, 1, 0), caps=False)

    p.stand((195, -123, 0), turned(z=-32.1))
    p.turn(MIDDLE, [(31, 1287), (36, 1288), (38, 1291), (37, 1295), (34, 1298), *curve([(30, 1306), (23.6, 1322), (20, 1338), (18, 1350)], 2)], blue)
    p.turn(MIDDLE, [(19, 1216), (30, 1216), (36, 1218.4), *arc((36, 1225), 6, -70, 70, 4), (39.4, 1232.4), *curve([(41.6, 1238), (43, 1250), (41.4, 1266), (36, 1280), (31, 1290)], 2)], cream)
    p.turn(MIDDLE, [(0, 1190), (15.6, 1190), (16, 1180), (17.4, 1178.6), (20, 1178.6), (21.4, 1180.4), (21.4, 1187), (19.4, 1189), (19.4, 1212), (22, 1217)], brass)
    pear(p, (0, 0, 1155), 35, 14.6, 33, ('old', 2))
    loop = [(21, 1196), (30, 1188), (41, 1172), (43.6, 1152), (36, 1130), (20, 1117), (5, 1113.6)]
    for side in (-1, 1):
        p.tube([(side * x, 0, z) for x, z in curve(loop, 3)], 1.7, brass, 8, ref=(0, 1, 0))
    p.tube([(4.4 * cos(tau * k / 14), 4.4 * sin(tau * k / 14), 1113.6) for k in range(14)], 1.8, brass, 8, closed=True, ref=(0, 0, 1))
    spider(p, 108, 1337, 34, 34, brass)
    p.moving = 'shade'
    shade(p, [(195.4, 1058, 5), (190.8, 1072, 8), (170, 1135, 11), (137, 1236, 9), (110.6, 1316, 5), (110.6, 1328, 3), (112, 1353, 2)], 24, red, orange, red, orange, (14, 24))


# ---------- beside a bed ----------

@draw('parents-bedroom/bedside lamp north', 'parents-bedroom/bedside lamp south')
def jar_lamp(p: Prop):
    """A round jar in two glazes with a brass cap, and a pleated shade that hangs on a wire harp. A thin arm carries the chain
    to the side: north on one lamp, south on the other."""
    green, pink, brass, peach, tan = '#93E2A1', '#FAC3D3', '#CA952B', '#FFCDA3', '#C4957A'
    take_in(p, 'lamp shade')
    lit = take_in(p, 'bulb')
    chain = next((o for o in p.pieces[0].ob.children if 'cord' in o.name), None)
    side = 1 if chain and (p.pieces[0].back @ chain.matrix_local.translation).y > 0 else -1

    p.moving = ''
    p.turn(MIDDLE, [(0, 9), (62, 9), (70, 6), (74, 1.4), (78, 0), (84, 0), (86.8, 2), (87, 6), (84.6, 10), (78, 13.4), (72, 17), (71, 20), (74, 24),
                    *curve([(82, 32), (95, 49), (104, 70), (107.4, 92)], 2), (108.2, 98), *arc((104.4, 103.4), 3.8, 0, 150, 5), (99, 101), (97, 95), (60, 92)], green, n=60)
    p.turn(MIDDLE, [(90, 92), (96.4, 96), (97.4, 103), *curve([(96.6, 118), (90, 142), (77, 165), (61, 182), (53, 191)], 3), (50.4, 195), (49.4, 199), (49.4, 210),
                    *arc((47, 213.4), 5, -30, 90, 5), (40, 218.6)], pink, n=60)
    p.turn(MIDDLE, [(41, 216), (43, 218), (43, 221.4), (41, 223.4), (36, 224), *curve([(33, 224.6), (22, 229), (14, 236), (11, 244)], 2), (11.6, 246), (14, 247), (15, 249.4), (14, 251.8), (11.6, 252.8),
                    (9, 256), (8.6, 268), (12, 274), (18, 277), (19.6, 280), (19.6, 298), (21, 300), (21.6, 303), (21, 306), (19, 307), (16.6, 306), (16, 298), (0, 298)], brass)
    harp = [(9, 268), (30, 269), (47, 280), (56, 306), (59, 350), (56, 420), (47, 490), (34, 540), (17, 570), (4, 580)]
    for s in (-1, 1):
        p.tube([(s * x, 0, z) for x, z in curve(harp, 3)], 2.8, brass, 8, ref=(0, 1, 0))
    p.turn(MIDDLE, [(0, 575), (8, 575), (9, 577), (9, 581), (16, 582), (17, 584), (17, 587), (15.6, 589), (8, 590), (6, 592), (6, 595), (10, 597), (12.4, 601), (12, 606),
                    (8.6, 610.4), (5, 612.4), (4.4, 614.4), (5, 616), (4, 619), (0, 620)], brass)
    spider(p, 73, 588, 12, 3, brass)
    p.tube(curve([(0, side * 18, 291), (0, side * 40, 293), (0, side * 90, 305), (0, side * 129, 311)], 3), 2.4, brass, 8)
    p.turn((0, side * 130, 0), [(0, 309), (2.2, 308), (2.8, 303.6), (3.6, 303.2), (3.6, 304.8), (3, 307), (3, 312), (2.2, 314), (0, 314.6)], brass, n=16)

    p.moving = 'shade'
    shade(p, [(189.4, 252, 7), (185.6, 264, 10), (161, 340, 14), (117, 476, 11), (81.6, 585, 5), (78, 597, 4)], 24, peach, tan, peach, brass, (13, 12))
    if lit:
        p.moving = 'bulb'
        pear(p, (0, 0, 343), 34.4, 15, 37, ('old', 0), turned(x=180))


@draw('lisas-room/bedside lamp')
def bell_lamp(p: Prop):
    """A barrel of pink china under a bell shade in seven soft panels, with two bands, their piping and a scalloped felt hem."""
    pink, light, cream, mint, brass = '#FE6DB5', '#FAC3D3', '#FEE2B4', '#93E2A1', ('#BF903B', 'brass')
    take_in(p, 'spider')
    take_in(p, 'socket')
    p.stand((0, 4, 0))
    p.moving = ''
    p.turn(MIDDLE, [(0, 3), (52, 3), (55, .6), (57, 0), (60, .4), (62, 2.6), (62, 7.6), (60.4, 11), (56, 12.8), (51.6, 14.2), (49, 17), (48.8, 20.4),
                    *curve([(52, 34), (59, 58), (64.6, 84), (66, 105), (63.4, 130), (57, 152), (50, 167)], 2), (46.4, 172), (42, 174.6), (32, 175.4)], pink, n=46)
    p.turn(MIDDLE, [(62.4, 129), (64.2, 130), (62.8, 135.6), (61.2, 141), (59, 141.6)], (light, 'china'), n=46)
    p.turn(MIDDLE, [(58, 145), (60.4, 145.4), (59.4, 148.8), (57, 149)], (light, 'china'), n=46)
    p.turn(MIDDLE, [(33, 173), (36, 174), (37, 176), (36.4, 178.4), (34, 180), (29, 180.6), *curve([(26, 181.6), (17, 186), (12, 193), (10.4, 201)], 2), (8, 202)], brass, n=30)
    p.moving = 'socket'
    p.turn(MIDDLE, [(0, 149), (7, 149), (7.4, 199), (10, 200.6), (11, 203.4), (10, 206), (9, 207.6), (12, 209.4), (16.4, 213), (17, 217), (17, 217.8), (20.4, 218.4), (21, 220), (21, 224),
                    (20.4, 225.6), (17, 226.2), (17, 236), (18.4, 237.4), (18.4, 241), (17.4, 242.6), (17.4, 244.8), (16, 246), (14.6, 244.6), (14.6, 238), (0, 238)], ('old', 0), n=20)
    p.moving = 'spider'
    p.tube([(-123, 0, 222), (-60, 0, 222), (60, 0, 222), (123, 0, 222)], 2.8, ('old', 0), 10, ref=(0, 0, 1))
    p.moving = ''
    p.turn(MIDDLE, [(12.6, 236), (12.6, 244), (11, 249), (0, 249)], brass, n=20)           # the thread of the bulb

    p.stand()
    p.moving = 'shade'
    n = 112

    def row(r, z, deep):                                    # the middle of one panel is where the chain hangs
        return [((r - deep * (1 - abs(cos(3.5 * a)))) * sin(a), -(r - deep * (1 - abs(cos(3.5 * a)))) * cos(a), z) for a in (tau * k / n for k in range(n))]

    bell = [(126.6, 220, 6), (123.6, 232, 5.6), (118.6, 252, 5), (107, 282, 4), (93.6, 314, 3.2), (81, 348, 2.6), (71, 378, 2), (66, 394, 1.6)]
    p.loft([row(*q) for q in bell], cream, caps=False)
    p.turn(MIDDLE, [(60.4, 405), *[(r - deep - 3, z) for r, z, deep in bell[::-1]], (121.4, 206), (126, 204.6)], cream, n=44)
    p.loft([row(122, 207.5, 0), row(131.4, 191, 6)], cream, caps=False)
    p.loft([row(*q) for q in ((130, 195, 6), (132.4, 194.4, 6), (133.6, 196, 6), (131.8, 205, 6), (128.2, 220, 6), (125.2, 232, 5.6), (124, 233.6, 5.6))], light, caps=False)
    p.loft([row(*q) for q in ((66, 391.6, 1.6), (67.6, 392.4, 1.6), (64.8, 410, 1), (64.2, 416, .4))], light, caps=False)
    p.turn(MIDDLE, [(63, 412), (64.6, 415), (64.4, 417.6), (62.8, 419.6), (60.8, 420), (58.8, 418.8), (58, 415.6), (61.6, 401)], light, n=56)
    for r, z, deep in ((125, 234.2, 5.6), (67.6, 391.2, 1.6)):
        p.tube(row(r, z, deep)[::2], 2, pink, 6, closed=True, ref=(0, 0, 1))
    p.turn((0, 0, 222), arc((119.8, 0), 2.2, 0, 360, 6), cream, n=40)
    p.box((0, -110.2, 249), (13, 3, 14), 1.4, cream, turned(x=-12.5))    # a tab, sewn to the lining: the chain hangs from it

    drop = [10.4 * (1 - (k % 8 / 4 - 1) ** 2) ** .5 for k in range(n)]
    p.loft([[(x, y, z - drop[k] * low) for k, (x, y, z) in enumerate(row(r, z, 6))]
            for r, z, low in ((129.6, 200, 0), (130.2, 190, .9), (131.2, 188.8, 1), (133.4, 188.4, 1), (135, 189.2, 1), (135.2, 191, .9), (131.8, 200, 0))], mint, closed=True)


# ---------- Bart's desk ----------

def rivet(p, at, r, paint, turn):
    """A round head on a plate."""
    p.turn(at, [(r, -.6), (r, r * .24), (r * .72, r * .58), (0, r * .72)], paint, turn, 14)


@draw('barts-room/desk lamp')
def desk_lamp(p: Prop):
    """A draughtsman's lamp: a spun head with slots, two pairs of flat bars with a spring between them, a joint of two discs with
    a thumb nut, and a heavy foot. Its button sits on a little box beside it."""
    steel, black, dark, white, bright = '#65696F', '#181A1D', '#43464C', '#ECEDEE', ('#C3C8CF', 'chrome')
    take_in(p, 'pivot')
    box, pushed = take_in(p, 'switch'), take_in(p, 'button')
    p.moving = ''
    p.stand((9.7, -7, 0), turned(z=54.2))                   # the lamp folds in one plane: x runs along it
    out, back = turned(x=90), turned(x=-90)                 # towards -y and +y
    y = -1.5                                                # the middle of that plane
    foot, elbow, neck = Vector((16, y, 56)), Vector((212.5, y, 259)), Vector((-9.5, y, 386))

    p.stack((20, -2.5, 0), [(0, 104, 46, 8), (3, 104, 46, 8)], ('#26262B', 'rubber'), .6, steps=5)
    p.stack((20, -2.5, 0), [(2, 110, 52, 13), (12, 110, 52, 13), (18, 104, 46, 11)], steel, 2.4, steps=7)
    p.box((8, y, 20), (50, 18, 10), 2, steel)
    for x in (52, 66):
        p.screw((x, -2.5 + (x - 59) * 1.7, 18), 4.2, bright)
    cheek = [(-8, 14), (24, 14), *[(8 + 31 * cos(radians(a)), 43 + 27 * sin(radians(a))) for a in range(-57, 238, 10)]]
    for turn, side in ((out, -1), (back, 1)):
        p.slab((0, y + side * 10.4, 0), [(x, -side * z) for x, z in cheek], 5.4, 1.4, steel, turn)

    def pair(a, b, whose):
        """Two flat bars with round ends beside the line from a to b, and the rivets they turn on."""
        way = b - a
        lean, across = degrees(atan2(way.z, way.x)), Vector((-way.z, 0, way.x)).normalized() * 11
        for q in (across, -across):
            p.moving = whose
            p.slab((a + b) / 2 + q, oblong(way.length + 11, 11, 5.4, 4), 10, 1.8, steel, turned(x=90, y=-lean))
        return way.normalized(), across

    def spring(a, b, coils):
        """A tight coil spring, and the hook that it pulls with."""
        ends = [a.lerp(b, .1), a.lerp(b, .9)]
        p.tube([ends[0].lerp(ends[1], k / (coils * 3)) for k in range(coils * 3 + 1)], [(3.4, 4.6, 4.6)[k % 3] for k in range(coils * 3 + 1)], bright, 12, ref=(0, 1, 0))
        for end, hook in zip(ends, (a, b)):
            p.tube([end, hook], 1.5, bright, 8, ref=(0, 1, 0))

    for a, b, first, last in ((foot, elbow, 14, 110), (elbow, neck, 26, 124)):
        way, across = pair(a, b, '')
        spring(a + way * first, a + way * last, 18)
        p.box(a + way * (last + 3), (9, 7, 24), 1.6, steel, turned(y=-degrees(atan2(way.z, way.x))), 2)
        for at, reach in ((a, 13.1 if a is foot else 0), (b, 0 if b is elbow else 9.6)):
            for q in (across, -across):
                if reach:
                    rivet(p, at + q + Vector((0, -reach, 0)), 3.8, bright, out)
                    rivet(p, at + q + Vector((0, reach, 0)), 3.8, bright, back)

    p.moving = 'pivot'
    p.turn(elbow, [(0, -10), (22, -10), (24, -9), (24, -6), (22.6, -5), (22.6, 5), (24, 6), (24, 9), (22, 10), (0, 10)], ('old', 0), out, 36)
    p.turn(elbow, [(10, 9), (11.6, 10.4), (11.6, 11.4), (10, 12), (12, 13), (12.6, 15), (12.6, 19), (11, 21), (7, 22), (0, 22.4)], ('old', 0), out, 24)
    p.turn(elbow, [(9, 9), (9, 14), (7.6, 15.6), (0, 16.4)], ('old', 0), back, 6)

    p.moving = 'shade'
    low, high = ((q.x, q.z) for q in (neck + across, neck - across))
    ear = [(-42, 406), *arc(low, 10.4, 195, 330, 8), *arc(high, 10.4, -30, 50, 5), (-12, 428)]
    for turn, side in ((out, -1), (back, 1)):
        p.slab((0, y + side * 7.4, 0), [(x, -side * z) for x, z in ear], 4.4, 1.2, steel, turn)
    p.moving = ''
    p.turn((-21, y, 399), [(4, 9), (8, 9.6), (9, 11), (9, 15.6), (7.8, 17.4), (0, 18)], ('#444154', 'plastic'), out, 20)
    p.moving = 'shade'

    # The head looks down along its own axis. From here z runs from the opening to the back.
    way = turned(z=54.2) @ turned(y=-26.5)
    p.stand(Vector((9.7, -7, 0)) + way @ Vector((51, -4.5, 424)), way @ X)
    skin = [(97.6, 5), *curve([(97, 12), (94.4, 30), (87, 52), (75, 74), (59, 94), (45, 106)], 2), (38, 112), (34.6, 118), (33.2, 125), (30.4, 160), (28.6, 165.4), (24, 168.4), (11, 169)]
    lining = [(11, 165), (24, 164.6), (27.2, 160), (30, 123), (35, 111), (56, 91.4), (72, 72), (84, 50.6), (91.4, 29), (94, 12), (94.4, 5), (97.6, 5)]

    def slots(part):
        for a in range(0, 360, 36):
            part.box(turned(z=a) @ Vector((31, 0, 141)), (14, 6.4, 28), 3.1, black, turned(z=a), 2)
    p.cut(lambda part: part.turn(MIDDLE, [*skin, *lining], [dark] * len(skin) + [black] * (len(lining) - 1), n=52), slots)
    p.turn(MIDDLE, arc((97.8, 4.6), 4.4, 0, 360, 12), steel, n=60)
    p.turn(MIDDLE, [(10, 167), (15, 167.6), (16.4, 169.4), (15.4, 171.4), (11.8, 172.4), (10.8, 174), (12.2, 176), (12.8, 179), (12.8, 190), (11.4, 194), (7.6, 195.6), (0, 196)], steel, n=24)
    p.turn(MIDDLE, [(0, 98), (18, 98), (21, 100), (21, 163)], black, n=24)
    pear(p, (11.4, 5.7, 48.5), 52, 17, 62, white, turned(y=-10, x=5), 32)

    p.stand()
    mid, size = (box[0] + box[1]) / 2, box[1] - box[0]
    p.moving = 'switch'
    p.stack((mid.x, mid.y, 0), [(0, size.x - 8, size.y - 8, 10), (4, size.x - 8, size.y - 8, 10)], ('#1B181E', 'rubber'), .8, steps=5)
    p.stack((mid.x, mid.y, 0), [(2.4, size.x - 1, size.y - 1, 14), (10.4, size.x, size.y, 14)], ('old', 0), 1.4, steps=7)
    p.stack((mid.x, mid.y, 0), [(11.2, size.x, size.y, 14), (18, size.x - 1, size.y - 1, 14), (size.z, size.x - 9, size.y - 9, 11)], ('old', 0), 1.6, steps=7)
    p.turn((mid.x, mid.y, size.z), [(21, -1.4), (21, 1), (19.6, 2.6), (17.4, 2.6), (16, 1), (16, -1.4)], bright, n=32)
    p.moving = 'button'
    top = pushed[1].z - size.z
    p.turn((mid.x, mid.y, size.z), [(0, 0), (15, 0), (15, top - 3.4), (14, top - 1), (11.6, top), (8, top - .5), (0, top - 1)], ('old', 0), n=30)
