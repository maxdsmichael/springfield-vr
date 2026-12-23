"""The fridge with everything that stands and sticks on it, the display cabinet with its china, and the sunburst clock."""
from math import cos, exp, pi, sin, tau

import bmesh
from mathutils import Vector
from mathutils.geometry import delaunay_2d_cdt

from . import draw
from .kit import Prop, arc, curve, oblong, soft, turned

FRONT = turned(x=90)                 # a plate drawn flat stands up and looks at -y
ASIDE = turned(z=-90)                # the front of the fridge looks to -y then: x runs to the right, y into it
CHROME = ('#C9CFD4', 'chrome')


def skin(p, rings, paints):
    """A closed skin over rings of points, with a paint for each band between two rings. Both ends get a lid."""
    bm = bmesh.new()
    rows = [[bm.verts.new(q) for q in ring] for ring in rings]
    for i in range(1, len(rows)):
        for j in range(len(rows[0])):
            bm.faces.new((rows[i - 1][j - 1], rows[i - 1][j], rows[i][j], rows[i][j - 1])).material_index = i - 1
    bm.faces.new(rows[0][::-1])
    bm.faces.new(rows[-1]).material_index = len(rows) - 2
    p.add(bm, faces=lambda f: paints[f.material_index])


def inside(q, ring):
    """Whether a point lies in an outline."""
    hit = False
    for a, b in zip(ring, ring[1:] + ring[:1]):
        if (a[1] > q[1]) != (b[1] > q[1]) and q[0] < (b[0] - a[0]) * (q[1] - a[1]) / (b[1] - a[1]) + a[0]:
            hit = not hit
    return hit


def paper(p, outline, off, paint, prints=(), step=18, thick=.7):
    """A sheet that hangs on the door, with a picture on it. outline and prints are lines of (right, up) points. A later
    print lies over an earlier one. off(right, up) says how far the sheet stands out there. The picture is cut into the
    sheet itself, so it bends with the paper and its edges stay sharp."""
    # Short pieces along every line, so that the print follows the bends.
    rings = [[Vector(a).lerp(Vector(b), k / n) for a, b in zip(ring, ring[1:] + ring[:1]) for n in [int((Vector(b) - Vector(a)).length / step) + 1] for k in range(n)]
             for ring in (outline, *(ring for ring, _ in prints))]
    spots, edges = [], []
    for ring in rings:
        edges += [(len(spots) + i, len(spots) + (i + 1) % len(ring)) for i in range(len(ring))]
        spots += ring
    (x0, x1), (z0, z1) = ([f(q[i] for q in outline) for f in (min, max)] for i in (0, 1))
    spots += [q for i in range(1, int((x1 - x0) / step) + 1) for j in range(1, int((z1 - z0) / step) + 1)
              for q in [Vector((x0 + (i - .5 * (j % 2)) * step, z0 + (j - .4) * step))] if inside(q, outline)]
    spots, _, faces, *_ = delaunay_2d_cdt(spots, edges, [], 1, 1e-3)
    bm = bmesh.new()
    verts = [bm.verts.new((x, -off(x, z), z)) for x, z in spots]
    for f in faces:
        middle, (a, b, c) = sum((spots[i] for i in f), Vector((0, 0))) / 3, (spots[i] for i in f)
        if inside(middle, outline) and (b - a).cross(c - a) > .004:
            bm.faces.new([verts[i] for i in f]).material_index = max((k for k, (ring, _) in enumerate(prints, 1) if inside(middle, ring)), default=0)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
    bm.normal_update()
    fronts = list(bm.faces)
    back = {v: bm.verts.new(v.co - v.normal * thick) for v in list(bm.verts)}
    for f in fronts:
        for e in f.edges:
            if e.is_boundary:
                a, b = next((c.vert, c.link_loop_next.vert) for c in f.loops if c.edge == e)
                bm.faces.new((b, a, back[a], back[b]))
    for f in fronts:
        bm.faces.new([back[v] for v in reversed(f.verts)])
    p.add(bm, faces=lambda f: prints[f.material_index - 1][1] if f.material_index else paint)


# ---------- the fridge ----------

LIGHT, BODY, DEEP = '#96FF6C', '#45CE18', '#066100'
RUBBER = ('#474057', 'rubber')


@draw('kitchen/fridge')
def fridge(p: Prop):
    """A round-shouldered fridge: two pillow doors on rubber seals, chrome-ended grips, a child's painting and notes held by
    magnets, and on top a bag of bread, five books and a jar."""
    p.stand(turn=ASIDE)
    cabinet(p)
    door(p, 'freezer door', 1151, 1705)
    handle(p, 1203, 1618, 1)
    notes(p)
    door(p, 'fridge door', 157, 1110)
    handle(p, 547, 1061, -1)
    painting(p)
    p.moving = ''
    bread(p)
    for turn_, corner, size, colour, label, spot, bands in (
            (18, (-127, -140), (52, 160, 303), '#7583E7', '#F58A93', (247, 30, 42), 0),
            (19.35, (-79, -122), (45, 160, 337), '#DCA300', '#ECEDEE', (252, 25, 75), 0),
            (0, (77, -122), (44, 160, 329), '#4FAA7A', '#FF964B', (259, 25, 48), 0),
            (0, (131, -139), (48, 160, 303), ('#8A2E38', 'card'), '#AAC081', (248, 27, 39), 4),
            (0, (179, -122), (44, 160, 345), '#704A2E', '#ECEDEE', (290, 19, 53), 4)):
        book(p, turn_, corner, size, colour, label, spot, bands)
    p.stand(turn=ASIDE)
    jar(p)


def cabinet(p):
    """The steel body with a lid folded over its shoulders. The game's script lines the two hollows."""
    p.moving = ''
    # The shoulders are square at the front, where the script's pale frame has its corners, and flow into round ones.
    flare = [(-281, 13), (-266, 13), (-254, 19), (-242, 30), (-230, 38), (-218, 40), (400, 40)]

    def frame(y, r, less=0):
        return [(a, y, b) for a, b in soft([(less - 395, 111 + less), (410 - less, 111 + less), (410 - less, 1703.4 - less), (less - 395, 1703.4 - less)],
                                           [6, 6, r, r], 8, closed=True)]
    rim = [frame(-281 + 6 * (1 - sin(a)), 13, 6 * (1 - cos(a))) for a in (pi / 2, pi / 3, pi / 6)]
    body = [*rim, *(frame(y + 6 * (i == 0), r) for i, (y, r) in enumerate(flare))]
    # The hollows are a little wider than the lining, so that its pale lip shows around each opening.
    p.cut(lambda q: q.loft(body, BODY),
          lambda q: [q.box((18, 36, (a + b) / 2), (742, 672, b - a), 10, ('#D1E3E0', 'enamel')) for a, b in ((178, 1089), (1172, 1684))], lip=2)
    lid = []
    for y, r in [(-268, 13), *flare[2:]]:
        over = soft([(411.2, 1662), (411.2, 1705), (-396.2, 1705), (-396.2, 1662)], r + 1.5, 8)
        under = soft([(-394, 1662), (-394, 1702.8), (409, 1702.8), (409, 1662)], r, 8)
        lid.append([(a, y, b) for a, b in over + under])
    p.loft(lid, LIGHT)
    p.tube([(a, -268, b) for a, b in soft([(411, 1662), (411, 1704.6), (-396, 1704.6), (-396, 1662)], 14, 8)], 2, LIGHT, 8)
    for x in (-396, 411):
        p.tube([(x, -268, 1662), (x, 399, 1662)], 2.4, LIGHT, 8)
    for z in (1130.5, 135):                                                      # hinges: a tongue with its pin, on a screwed plate
        p.slab((371, -282, z), oblong(66, 25, 5), 3, 1, CHROME, FRONT)
        p.screw((349, -283.5, z), 4.5, CHROME, FRONT)
        p.slab((386, -304, z), [(16, 22), (-16, 22), *arc((0, 0), 16, 180, 360, 12)], 8, 2, CHROME)
        p.turn((386, -304, z), [(0, -13), (6, -13), (7.5, -11.5), (7.5, 11.5), (6, 13), (0, 13)], CHROME, n=20)
    # The foot is a dark grille with slats. It stands on levelling feet.
    p.slab((7.5, 83.5, 0), soft([(-333.5, 15), (333.5, 15), (333.5, 114), (-333.5, 114)], 3, closed=True), 633, 3, DEEP, FRONT)
    for k in range(5):
        p.box((7.5, -236, 31 + 16.5 * k), (606, 15, 7), 3, BODY, turned(x=28), steps=1)
    for x in (-292, 307):
        p.turn((x, -196, 0), [(0, 0), (20, 0), (22, 2), (22, 8), (20, 10), (10, 11), (10, 18), (0, 18)], RUBBER, n=16)
    p.moving = 'fridge front'
    p.box((7.5, -280, 887.5), (800, 1, 1550), 0, LIGHT)
    p.moving = ''


def door(p, name, low, high):
    """A steel skin pressed into a pillow, with a rubber seal behind its rolled edge and a pale lining."""
    p.moving = name
    w, h, x, z = 805, high - low, 7.5, (high + low) / 2
    line = [(6, 289.5), (1, 289.5), (0, 291), *((13 - 13 * cos(a), 304 + 13 * sin(a)) for a in (0, .28, .56, .84, 1.12, 1.4))]
    line += [(11 + 179 * k, 331 - 14 * (1 - k) ** 2) for k in (.04, .1, .18, .28, .4, .54, .7, .86, 1)]
    p.loft([[(x + a, -out, z + b) for a, b in oblong(w - 2 * d, h - 2 * d, 40 - d + d * d / 70, 8)] for d, out in line], LIGHT)
    p.slab((x, -285.5, z), oblong(w - 12, h - 12, 34), 8.6, 1.5, RUBBER, FRONT, holes=[oblong(w - 44, h - 44, 20)])
    p.slab((x, -284, z), oblong(w - 40, h - 40, 22), 6, 1.2, '', FRONT)


def handle(p, low, high, way):
    """A thick grip on a bent chrome bar. One end of the bar stands on the door, the other reaches round its edge."""
    x, y, z, half = -310, -371.5, (low + high) / 2, (high - low) / 2 - 12
    line, r = [(0, -half), (24, -half)], [0, 5]
    for a in (-half + 28, half - 28):
        line += [(25.4, a - 3.5), (22.8, a), (25.4, a + 3.5)]
        r += [1.5, 1.5, 1.5]
    line[5:5], r[5:5] = [(28, -half * .6), (28.4, 0), (28, half * .6)], [40] * 3
    p.turn((x, y, z), soft([*line, (24, half), (0, half)], [*r, 5, 0], 1), '#9A9182')
    for s in (-1, 1):
        p.turn((x, y, z + s * (half + 5)), soft([(0, -7), (21, -7), (21, 7), (0, 7)], 3, 2), '#B6BBC2', n=24)
    foot, far = z - way * (half + 32), z + way * (half + 33)
    p.tube(soft([(x, y, z - way * half), (x, y, foot), (x, -322, foot)], 22, 6), 9, '#B6BBC2')
    p.turn((x, -325, foot), soft([(0, -4), (16, -4), (16, 4), (10, 7), (0, 7)], 2, 1), '#B6BBC2', FRONT)
    p.tube(soft([(x, y, z + way * half), (x, y, far), (-401, -362, far), (-401, -293, far)], [0, 20, 34, 0], 7), 9, '#B6BBC2')
    p.box((-396.5, -299, far), (6, 17, 44), 2, '#B6BBC2')
    for s in (-1, 1):
        p.screw((-399.4, -299, far + s * 15), 4, CHROME, turned(y=-90))


def tape(p, at, long, wide, lean, off):
    """A strip torn off on a comb, stuck over the edge of a sheet."""
    turn, teeth = turned(z=lean), 5
    comb = [(long / 2 - 2.2 * (i % 2), wide * (i / (2 * teeth) - .5)) for i in range(2 * teeth + 1)]
    line = [turn @ Vector((a, b, 0)) for a, b in comb + [(-a, -b) for a, b in comb]]
    along = turn @ Vector((1, 0, 0))
    paper(p, [(at[0] + q.x, at[1] + q.y) for q in line],
          lambda x, z: off + 1.6 - 3 * (((x - at[0]) * along.x + (z - at[1]) * along.y) / long * 2) ** 2, ('#B1D9D2', 'plastic'), step=12, thick=.8)


def notes(p):
    """On the freezer door: a list with two sticky notes under a strip of tape, and two sheets under a heart."""
    pale, ink = ('#D1E3E0', 'paper'), '#724E55'
    off = lambda x, z: 334 + 9 * exp(-((x + 172) / 50) ** 2 - ((z - 1486) / 36) ** 2) + 8 * max(0, (1480 - z) / 62) ** 2
    lines = [([(-192, z), (-192 + long * .5, z + .8), (-192 + long, z - .4), (-192 + long, z + 2.4), (-192 + long * .5, z + 3.4), (-192, z + 2.8)], ink)
             for z, long in ((1522, 66), (1504, 78), (1486, 108), (1468, 92), (1450, 70))]
    paper(p, soft([(-205, 1428), (-128, 1421), (-56, 1418), (-53, 1559), (-128, 1560), (-203, 1556)], 2, closed=True), off, pale, lines)
    paper(p, soft([(-116, 1501), (-60, 1499), (-58, 1552), (-113, 1554)], 2, closed=True), lambda x, z: 335.6 + 5 * max(0, (1530 - z) / 30) ** 2, '#FFFBD0', step=14)
    paper(p, soft([(-110, 1513), (-54, 1516), (-55, 1564), (-111, 1562)], 2, closed=True), lambda x, z: 337.2 + 8 * max(0, (1545 - z) / 32) ** 2, '#EE9BE2', step=14)
    tape(p, (-131, 1562.5), 46, 26, 3, 336)

    paper(p, soft([(201, 1262), (352, 1256), (359, 1378), (206, 1382)], 2, closed=True), lambda x, z: 332.5 + 7 * max(0, (1330 - z) / 74) ** 2, '#ECEDEE')
    off = lambda x, z: 336 + 11 * (1 - exp(-(max(0, 1390 - z) / 26) ** 2)) * exp(-((x - 238) / 80) ** 2) + 4 * max(0, (1310 - z) / 40) ** 2
    ruled = [([(190, z), (330, z - 2), (330, z - .2), (190, z + 1.8)], '#B1D9D2') for z in range(1286, 1366, 13)]
    margin = [([(205, 1260), (207, 1260), (207.6, 1410), (205.6, 1410)], '#EE9BE2')]
    paper(p, soft([(186, 1276), (321, 1271), (324, 1376), (298, 1402), (183, 1403)], [2, 2, .5, .5, 2], closed=True), off, pale, ruled + margin)
    paper(p, soft([(298, 1402), (301, 1379), (324, 1376)], [.5, 3, .5], closed=True), lambda x, z: 337.4 + 4 * max(0, (324 - x + 1402 - z - 24) / 24), '#FFFBD0', step=9)
    heart(p)


def heart(p):
    """A puffy plastic magnet with a glint."""
    line = curve([(254, 1370), (222, 1402), (196, 1440), (197, 1476), (222, 1494), (246, 1487), (253, 1476), (261, 1488), (286, 1494), (314, 1477), (317, 1440), (290, 1402)], 4, closed=True)
    line[:1] = [Vector((254, 1370))]
    middle = Vector((255, 1440))
    p.loft([[(q.x, -out, q.y) for q in ((v - middle) * k + middle for v in line)] for k, out in
            ((.95, 336), (1, 338.5), (1, 343), (.985, 346.5), (.95, 349.5), (.88, 352), (.76, 354), (.55, 355.4), (.25, 356))], ('#7A0517', 'plastic'))
    glint = curve([(298, 1482), (308, 1470), (309, 1452), (304.5, 1449), (302, 1464), (293, 1476)], 4, closed=True)
    p.slab((0, -352.4, 0), glint, 3, .8, ('#ECEDEE', 'plastic'), FRONT)


def painting(p):
    """On the fridge door: a child's painting on curling paper. The crown of the tree is cut out and glued on, the sun is a magnet."""
    def off(x, z):
        fold = max(0, (x - 227) * .66 - (z - 534) * .75 + 92)            # the free corner rolls up
        belly = 14 * exp(-((x - 82) / 105) ** 2 - ((z - 655) / 90) ** 2)
        return 333.5 + belly + fold ** 2 / 210 + 8 * (max(0, -90 - x) / 98 * max(0, 700 - z) / 166) ** 2
    hill = [(-200, 500), *curve([(-200, 650), (-130, 664), (-40, 646), (40, 652), (120, 662), (240, 628)], 5), (240, 500)]
    walls, roof = [(-86, 630), (12, 634), (14, 746), (-84, 745)], [(-113, 738), (30, 744), (-33, 824)]
    window = [(-70, 690), (-39, 690), (-38, 724), (-69, 723)]
    bars = [[(-55.4, 688), (-53, 688), (-52.6, 726), (-55, 726)], [(-72, 705.4), (-36, 706), (-36, 708.4), (-72, 707.8)]]
    way_in = [(-22, 630), (3, 630), (3, 700), *arc((-9.5, 700), 12.5, 20, 160, 5), (-22, 700)]
    trunk = curve([(100, 632), (106, 690), (101, 770), (132, 770), (126, 690), (134, 632)], 4)
    rays = []
    for i in range(11):
        a = tau * i / 11 + .1
        c, s, far = cos(a), sin(a), 49 if i % 2 else 43
        rays.append(([(21 + 34 * c + 2.6 * s, 840 + 34 * s - 2.6 * c), (21 + far * c + 1.5 * s, 840 + far * s - 1.5 * c),
                      (21 + far * c - 1.5 * s, 840 + far * s + 1.5 * c), (21 + 34 * c - 2.6 * s, 840 + 34 * s + 2.6 * c)], '#FF9E00'))
    prints = [(walls, '#AF4E40'), (roof, '#724E55'), (window, '#A1C3ED'), *((bar, '#ECEDEE') for bar in bars), (way_in, '#724E55'), (trunk, '#553406'), (hill, '#4FAA7A'), *rays]
    sheet = soft([(-185, 536), (-60, 541), (60, 552), (214, 540), (227, 700), (223, 889), (20, 895), (-187, 890)], [5, 40, 40, 7, 40, 5, 40, 5], closed=True)
    paper(p, sheet, off, '#ECEDEE', prints, step=24)
    crown = curve([(58, 800), (47, 778), (60, 757), (82, 752), (98, 738), (120, 733), (146, 741), (160, 758), (179, 772), (181, 800), (168, 822), (164, 843), (140, 855), (114, 850), (96, 836), (72, 826)], 4, closed=True)
    paper(p, crown, lambda x, z: off(x, z) + 3.4, '#197547', thick=2.6)
    p.turn((21, -332, 840), soft([(0, 0), (25, 0), (25.5, 11), (17, 16), (0, 17.5)], [0, 1, 5, 9, 0]), ('#FF9E00', 'plastic'), FRONT, oval=(.96, 1.08))
    for x, z, lean in ((-190, 884, 52), (219, 888, -58)):
        tape(p, (x, z), 58, 25, lean, 335)


@draw('kitchen/magnet backing 1', 'kitchen/magnet backing 2', 'kitchen/magnet backing 3', 'kitchen/magnet backing 4',
      'kitchen/magnet backing 5', 'kitchen/magnet backing 6', 'kitchen/magnet backing 7', 'kitchen/magnet backing 8')
def magnet(p: Prop):
    """A round button magnet. Three of them show, on the tape. The rest sit behind the heart, the sun and the sheets."""
    h = p.size.x / 2
    p.turn(p.mid, [(0, -h), (8, -h), (9, 1 - h), (9, 3 - h), (6.6, 4.5 - h), (6.6, h - 8), (8.2, h - 7), (9, h - 6), (9, h - 2.4), (7.8, h - .7), (5, h - .1), (0, h)],
           0, turned(y=-90), n=20)


# ---------- on top of the fridge ----------

def bread(p):
    """A loaf in a printed bag. Its neck is gathered in a twist tie, and the open end spreads out."""
    n, x0, z0, tan, dark, white = 60, -272.5, 1704.6, '#AB7D4F', '#3E271D', '#ECEDEE'
    square = lambda t: abs(t) ** .58 * (1 if t > 0 else -1)

    def ring(y, size, neck=0, folds=0, out=0):
        """neck: 0 is the round-topped loaf, 1 the gathered bag, `size` wide. folds and out: how deep its folds are, across and along the bag."""
        points = []
        for a in (tau * i / n for i in range(n)):
            c, s, fold = cos(a), sin(a), .7 * cos(9 * a + .6) + .3 * cos(5 * a + 2)
            loaf = Vector((92 * square(c) * (1 + .05 * exp(-((s - .55) / .3) ** 2)), 99.5 * square(s)))
            loaf *= (1 + folds * fold * (1 - neck)) * (1 if neck else size)
            tube = Vector((-2.5 + size * c * (1 + folds * fold), -33 + size * 1.12 * s * (1 + folds * fold)))
            q = loaf.lerp(tube, neck)
            points.append((x0 + q.x, y + out * fold, max(z0, z0 + 99.5 + q.y)))
        return points
    bag = [(dark, -250, 12, 1, .16), (dark, -266, 17, 1, .15), (dark, -290, 31, 1, .13, 1), (dark, -312, 42, 1, .11, 3), (dark, -320.5, 45.5, 1, .1, 4),
           (tan, -321.5, 46.6, 1, .1, 4), (tan, -320, 47.4, 1, .1, 4), (tan, -311, 44, 1, .11, 3), (tan, -290, 33, 1, .13, 1), (tan, -266, 19.5, 1, .15),
           (tan, -252, 14.5, 1, .17), (tan, -245, 13.5, 1, .15), (tan, -238, 15, 1, .17), (tan, -232, 17, .86, .14, 2), (tan, -229, 17, .66, .1, 4), (tan, -225, 17, .4, .06, 4),
           (tan, -219, 17, .2, .035, 3), (tan, -208, 17, .08, .02, 2), (tan, -190, 17, .02, .012, 1), (tan, -160, 1, 0, .006), (tan, -110, 1), (tan, -55, 1),
           (white, -46, 1), (tan, -41, 1), (white, 128, 1), (tan, 133, 1), (white, 142, 1), (tan, 210, 1), (tan, 262, 1, 0, .006), (tan, 282, .97, 0, .012), (tan, 294, .88, 0, .02), (tan, 300, .7, 0, .03)]
    skin(p, [ring(*row[1:]) for row in bag], [row[0] for row in bag[1:]])
    p.tube([(-275 + 17 * cos(a), -245, 1771 + 18.5 * sin(a)) for a in (tau * i / 28 for i in range(28))], 2.6, white, 8, flat=.6, ref=(0, 1, 0), closed=True)
    for s in (-1, 1):
        p.tube(curve([(-275, -247, 1790), (-275 + s * 5, -250, 1796), (-275 + s * 13, -256, 1798), (-275 + s * 19, -258, 1807)], 5), 1.6, white, 6)


def book(p, lean, corner, size, colour, label, spot, bands):
    """A hard cover folded round its pages, with a groove beside the round spine. corner: the lower right edge of the spine.
    spot: the height of the middle of the label, its width and its height."""
    t, d, h = size
    tilt = turned(y=lean)
    p.stand(ASIDE @ (Vector((corner[0], corner[1], 1704.7)) - tilt @ Vector((t / 2, 0, 0))), ASIDE @ tilt)
    e = t / 2
    back = lambda x: 7 * abs(x / (e - 1)) ** 2.4                                   # how round the spine is
    across = lambda w, n=9: [w * (2 * i / (n - 1) - 1) for i in range(n)]
    side = [(e - .4, 9), (e - 2.2, 13.5), (e, 19), (e, d)]
    outer = [(-x, y) for x, y in side[::-1]] + [(x, back(x)) for x in across(e - 1, 11)] + side
    inner = [(e - 3.2, d), (e - 3.2, 12), (0, 4), (3.2 - e, 12), (3.2 - e, d)]
    p.slab((0, 0, h / 2), outer + inner, h, 1.2, colour)
    p.slab((0, 0, h / 2), [(3.1 - e, 9), (e - 3.1, 9), (e - 3.1, d - 5), *[(x, d - 5 - 5 * (1 - (x / (e - 3)) ** 2)) for x in across(e - 6, 5)[::-1]], (3.1 - e, d - 5)], h - 9, .6, '#ECEDEE')

    def strip(z, wide, tall, paint, out=.7):
        p.sheet([[(x, back(x) - out, z + s * tall / 2) for x in across(wide / 2)] for s in (-1, 1)], paint, .9)
    middle, wide, tall = spot
    strip(middle, wide, tall, label)
    for k in (-.1, .12):
        strip(middle + k * tall, wide * .62, 3, colour, 1.1)
    if bands:
        for k in range(bands):
            z = h * (.1 + .56 * k / (bands - 1))
            p.tube([(x, back(x), z) for x in across(e - 1.5, 9)], 2.4, colour, 8)
    else:
        for z, tall in ((h * .1, 7), (h * .1 + 9, 2.4), (h * .94, 2.4)):
            strip(z, t - 4, tall, label)


def jar(p):
    """A turned cookie jar: a foot, a full belly with a label round it, and a lid with a knob."""
    at = Vector((273, -62.5, 1704.6))
    p.turn(at, soft([(0, 0), (50, 0), (51.5, 9), (45, 18), (45, 26)], [0, 3, 5, 6, 0], 2), '#792925', n=40)
    belly = [tuple(q) for q in curve([(45, 22), (60, 40), (81, 78), (93, 120), (93, 158), (84, 198), (68, 234)], 3)]
    p.turn(at, belly, '#8A2E38', n=48)
    p.turn(at, soft([(66, 230), (71, 230), (77.5, 233), (77.5, 250), (62, 262), (22, 266), (17, 270), (26, 276), (26, 283), (0, 285)], [0, 1, 4, 9, 20, 5, 4, 4, 4, 0], 2), '#792925', n=42)

    def wide(z):
        """The belly's radius at a height."""
        return next(a[0] + (b[0] - a[0]) * (z - a[1]) / (b[1] - a[1]) for a, b in zip(belly, belly[1:]) if z <= b[1])

    def label(low, high, half, out, paint, corner, n, thick):
        """It bends where the belly bends, so that the belly never shows through."""
        ends = [corner * k for k in (0, .03, .12, .3, .6)]
        heights = sorted([low + k for k in ends] + [high - k for k in ends] + [z for _, z in belly if low + .75 * corner < z < high - .75 * corner])
        rows = []
        for z in heights:
            near = max(0, corner - min(z - low, high - z)) / corner
            a = half - corner / 92 * (1 - (1 - near ** 2) ** .5)                    # round corners
            rows.append([at + Vector(((wide(z) + out) * sin(a * k / n), -(wide(z) + out) * cos(a * k / n), z)) for k in range(-n, n + 1)])
        p.sheet(rows, paint, thick)
    label(52, 188, 1.07, .4, '#792925', 30, 6, 0)
    label(57, 183, 1.02, 1.5, '#E1E1E5', 26, 7, 1)


# ---------- the display cabinet ----------

AROUND = turned(z=180)               # the front of the cabinet looks to -y then
ORANGE, PLUM, CREAM, WHITE = '#F55E00', '#610061', '#E1D5C6', '#ECEDEE'
BRASS = ('#D3A548', 'brass')
LABEL = ('#E1D5C6', 'card')          # the cream of the shelves, on paper
DARK = ('#33303A', 'dull_plastic')
LINE = ('#337A95', 'china')          # the painted line on the plates and the vase


@draw('kitchen/display cabinet')
def display_cabinet(p: Prop):
    """A painted china cabinet: moulded plinth, waist and cornice, framed sides, boards with grooves inside, two glazed doors
    on brass hinges, and what the family keeps there."""
    p.stand(turn=AROUND)
    p.moving = ''
    case(p)
    glazed_door(p, 'door west', 2.5, 48, 350, 400)
    glazed_door(p, 'door east', -3, -48, -350, -400)
    p.moving = ''
    top_shelf(p)
    middle_shelf(p)
    low_shelf(p)
    p.moving = None                  # the loose things: each belongs to the old one at its place
    for x in (186, -87.7, -197.9, -311.2):
        goblet(p, (x, -59, 932.3))
    for x in (272, 5.5, -248.5):
        plate(p, (x, 129, 1449.5))
    vase(p, (122, -41.5, 1322))


def moulding(p, line):
    """A block with a moulded edge on three sides. line: (height, how far it stands out at the sides, how far at the front)."""
    p.stack((0, 0, 0), [(z, 2 * side, 200 + front, 2, 0, (200 - front) / 2) for z, side, front in line], ORANGE, steps=2)


def framed(p, s, y, z, wide, high, out, fields):
    """One side of the cabinet, `out` from the middle: a frame with raised panels in it. fields: how far each panel sits
    above the middle, its width and its height."""
    turn = turned(x=90, z=90)
    ring = lambda up, w, h: [(a, b + up) for a, b in oblong(w, h, 3, 1)]
    p.slab((s * (out - 5.5), y, z), oblong(wide, high, 2), 11, 2, ORANGE, turn, holes=[ring(*field) for field in fields])
    for up, w, h in fields:
        p.slab((s * (out - 7), y, z), ring(up, w - 28, h - 28), 6, 3, ORANGE, turn)


def case(p):
    """Plinth, the moulding at the waist, the upper case with its shelves, and the cornice."""
    moulding(p, [(z, a, a - 253) for a, z in soft([(424, 0), (428, 0), (428, 40), (421, 46), (418, 56), (400, 56)], [0, 2, 3, 7, 2, 0], 3)])
    for s in (-1, 1):
        p.box((s * 406, 17, 244), (4, 300, 300), 0, ORANGE)
        framed(p, s, 17, 244, 363, 376, 415.5, [(0, 243, 256)])
    waist = [(400, 432), (416, 432), (416.6, 436), (418.4, 440), (420, 442), (420, 445)]
    waist += [(419 + 9 * cos(a), 459 + 14 * sin(a)) for a in (-1.4, -1.1, -.75, -.4, 0, .4, .75, 1.1, 1.4)]
    moulding(p, [(z, a, a - 253) for a, z in waist + [(414, 475), (400, 475)]])
    for s in (-1, 1):
        p.box((s * 384, 42, 1127), (16, 314, 1306), 2, ORANGE)
        framed(p, s, 42, 1127, 314, 1306, 400, [(-353, 206, 460), (258, 206, 650)])
        p.box((s * 375, 24, 1127), (3, 276, 1290), 0, PLUM)
    boards = [(-376, 163), *((94 * i + a, 163 + b) for i in range(-3, 4) for a, b in ((-3, 0), (0, 3.4), (3, 0))), (376, 163)]
    p.sheet([[(x, y, z) for x, y in boards] for z in (478, 1776)], PLUM)
    p.box((0, 168.5, 1127), (754, 3, 1300), 0, PLUM)
    p.box((0, 24, 1765), (751, 278, 27), 1, PLUM)
    p.box((0, 26, 488.5), (751, 274, 24), 2, ORANGE)
    for z in (528, 932, 1322):
        p.box((0, 32, z - 14), (751, 266, 28), 0, CREAM)
        p.box((0, -105, z - 14), (751, 18, 28), 6, WHITE)
    # The cornice: a fillet, a cove that spreads outwards, and a round lip.
    line = [(400, 1778.5), (404, 1778.5), (404, 1789), (411, 1790.5), (413, 1796)]
    line += [(413 + 21 * (1 - cos(a)), 1797 + 40 * sin(a)) for a in (.2, .45, .7, .95, 1.2, 1.45)]
    line += [(438, 1838), (438, 1846)] + [(438 + 12 * sin(a), 1862 - 14 * cos(a)) for a in (.1, .5, .9, 1.25)] + [(450, 1870), (450, 1894), (447, 1899), (430, 1900)]
    moulding(p, [(z, a, 159 + (a - 400) * .66) for a, z in soft(line, [0, 1.5, 1.5, 2, 2] + [0] * 6 + [1.5, 1] + [0] * 4 + [3, 4, 4, 0], 2)])


def glazed_door(p, name, edge, inner, outer, hinge):
    """Two stiles with two rails between them, a bead on both sides of the pane, and brass hinges. The four numbers say
    where it begins, where its opening begins and ends, and where it hangs. The game puts the pane in, at y = -139."""
    p.moving = name
    mid, back = (inner + outer) / 2, ''                                              # the inside has the paint of the old door's back
    for a, b in ((edge, inner), (outer, hinge)):
        p.box(((a + b) / 2, -140.5, 1127), (abs(b - a), 45, 1300), 2.6, ORANGE)
    for low, high in ((477, 543), (1710, 1777)):
        p.box((mid, -140.5, (low + high) / 2), (302, 44, high - low), 2.6, ORANGE)
    middle = (edge + hinge) / 2
    p.slab((middle, -117, 1127), oblong(abs(hinge - edge), 1300, 2, 1), 4, 1.4, back, FRONT, holes=[[(mid - middle + a, b - .5) for a, b in oblong(302, 1167, 1, 1)]])
    for face, pane, paint in ((-156, -141.5, ORANGE), (-121, -136.5, back)):
        out = 1 if face > pane else -1
        rows = [(-1, pane), (-1, face), *((7 * (1 - cos(a)), face - out * 7 * sin(a)) for a in (.35, .8, 1.25, 1.57)), (7, pane)]
        p.loft([[(mid + sx * (151 - d), y, 1126.5 + sz * (583.5 - d)) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for d, y in rows], paint, closed=True)
    s = 1 if hinge > 0 else -1
    for z in (620, 1634):
        half = [(4.6, 9), (4, 9.5), (4.6, 10), (4.4, 31.4), (2.2, 32), (3, 33.5), (2.6, 36), (0, 37)]
        p.turn((hinge + s * .5, -163.5, z), [(r, -h) for r, h in half[::-1]] + half, BRASS, n=14)
    if s < 0:                                                                        # one door has the lock
        p.slab((edge - 23, -163.6, 1062), oblong(16, 30, 8), 2, .8, BRASS, FRONT)
        p.ball((edge - 23, -164.4, 1065), (2.6, .8, 2.6), DARK, 10)
        p.box((edge - 23, -164.4, 1059.5), (2.4, 1.2, 9), .4, DARK)


@draw('kitchen/display pull west', 'kitchen/display pull east')
def china_pull(p: Prop):
    """An oval china knob on a neck with a rosette."""
    p.stand(turn=AROUND)
    p.turn((0, 12, 0), soft([(0, 0), (15, 0), (15.5, 3), (9, 5.5), (8, 10), (21, 13), (24.5, 18), (20, 23), (0, 24.4)], [0, 1, 1.5, 3, 3, 4, 4, 6, 0], 3), 0, FRONT, oval=(.82, 1))


def top_shelf(p):
    """A corked wine bottle, and the two rails that hold up the plates."""
    at = (-187.5, 13.5, 1322)
    shoulder = curve([(48, 198), (45.5, 216), (33, 239), (21.5, 262), (16.5, 288), (15.5, 318)], 3)
    p.turn(at, [(30, 0), (43, 0), (47, 2), (48, 7), (48, 190), *shoulder, (15.5, 340), (18, 341.5), (18.4, 347), (17.6, 352), (15.6, 353.5), (15.2, 360), (0, 360)], '#54164C', n=36)
    p.turn(at, soft([(10, 355), (13, 355), (14.6, 384), (0, 386)], [0, 1, 4, 0], 2), '#634E26')
    wrap(p, at, 48.5, 62, 152, 1.15, LABEL)
    wrap(p, at, 49.1, 134, 139, 1.0, '#7A0517')
    wrap(p, at, 49.1, 78, 81, 1.0, '#7A0517')
    p.tube([(-374, 139.5, 1521), (374, 139.5, 1521)], 5, CREAM, 12)
    p.box((0, 90.5, 1325), (748, 9, 10), 2.5, CREAM)


def wrap(p, at, r, low, high, half, paint):
    """A paper label round a jar, `half` radians to each side of the front."""
    p.sheet([[Vector(at) + Vector((r * sin(half * k / 7), -r * cos(half * k / 7), z)) for k in range(-7, 8)] for z in (low, high)], paint, .8)


def middle_shelf(p):
    """A flour tin with a press-on lid, and a tall fluted jar."""
    at = (275, 51.5, 932)
    p.turn(at, soft([(80, 0), (96, 0), (98, 3), (98, 8), (95, 12), (95, 194), (97, 198), (97, 206), (80, 206)], [0, 2, 2, 2, 3, 3, 2, 1, 0], 1), '#7A0517', n=48)
    p.turn(at, soft([(94, 203), (99, 203), (101, 206), (101, 224), (97, 230), (90, 230), (84, 226), (60, 226), (0, 232)], [0, 1, 2, 3, 3, 3, 4, 20, 0], 1), '#94C4C2', n=48)
    at = (58.5, 65.5, 932)
    p.turn(at, soft([(40, 0), (53, 0), (57, 3), (57, 13), (54, 17)], [0, 2, 3, 2, 0], 1), '#76A8B6', n=40)
    n = 120
    p.loft([[(at[0] + (r + 1.1 * k * cos(20 * a)) * cos(a), at[1] + (r + 1.1 * k * cos(20 * a)) * sin(a), at[2] + z) for a in (tau * i / n for i in range(n))]
            for z, r, k in ((15, 54.4, 0), (19, 55.6, .5), (25, 55.8, 1), (182, 55.8, 1), (190, 55.6, .5), (197, 54.4, 0))], '#94C4C2', caps=False)
    p.turn(at, soft([(54, 195), (57, 198), (57, 256), (52, 272), (50, 280)], [0, 2, 8, 8, 0], 1), '#76A8B6', n=40)
    p.turn(at, soft([(49, 276), (55, 276), (57, 279), (57, 291), (53, 296), (0, 298)], [0, 1, 2, 3, 4, 0], 1), '#337A95', n=40)


def low_shelf(p):
    """The portable radio, a striped mixing bowl and three spice tins."""
    at = (251, 52, 528)
    outside = [(50, 11), (57, 18), (72, 40), (87, 66), (96, 86), (106, 123), (108, 131)]
    bowl = [(0, 3), (50, 3), (51.5, 0), (55, .6), (55, 7), *outside, (112, 133), (113.6, 138), (112.6, 144.5), (108.6, 148.6), (103.4, 147.4),
            (101, 142), (96, 118), (84, 78), (64, 42), (34, 21), (0, 16)]
    p.turn(at, bowl, ['#AF8589' if a == (96, 86) else '#B6BBC2' for a in bowl[:-1]], n=52)
    for x, y, label in ((-58.5, -55, LABEL), (49, -59, ORANGE), (144.5, -59, '#E75801')):
        tin = [(24, 0), (35.5, 0), (37.6, 1.2), (37.6, 4), (36.4, 5.4), (36.4, 67), (38.2, 67.6), (38.8, 69), (38.8, 79), (37.4, 81.6), (34.6, 82.4), (32.6, 80.8), (0, 80.8)]
        p.turn((x, y, 528), tin, '#EBCF61', n=32)
        p.turn((x, y, 528), [(36, 33), (37, 33.4), (37, 61.6), (36, 62)], label, n=32)
    radio(p)
    p.stand(turn=AROUND)


def radio(p):
    """A portable set: a round speaker, a tuning scale with a needle, three knobs and a telescopic aerial."""
    blue, grey = '#337A95', '#43464C'
    p.stand((208, -15.5, 529), turned(z=208))
    p.stack((0, 0, 0), [(z, 262 - 2 * d, 146 - 2 * d, 16 - d / 2) for z, d in ((3, 5), (4.5, 2), (8, 0), *((205 + 14 * sin(a), 14 - 14 * cos(a)) for a in (0, .4, .8, 1.2, 1.5)))], blue)
    for x in (-105, 105):
        for y in (-50, 50):
            p.turn((x, y, 0), [(6, 0), (8, 1), (8, 5)], grey, n=12)
    p.slab((0, -72.5, 109), oblong(244, 196, 14), 5, 1.8, blue, FRONT)
    ripple = [(0, 2)] + [(r, h) for r in (8, 16, 24, 32) for r, h in ((r - 2.8, 1.6), (r, 4), (r + 2.8, 1.6))] + [(38, 1.6), (39.5, 5), (42, 5.6), (44, 4), (44.4, 0)]
    p.turn((-85, -74.6, 125), ripple[::-1], grey, FRONT, n=36)
    p.slab((48, -75.4, 80), oblong(144, 110, 6), 3, 1, grey, FRONT)
    p.slab((48, -77, 104), oblong(124, 38, 4), 1.6, .5, LABEL, FRONT)
    for i in range(13):
        p.box((-6 + 9 * i, -77.9, 111 if i % 3 else 108.5), (1.4, .8, 9 if i % 3 else 14), 0, grey)
    p.box((66, -78.4, 104), (2.4, 1.6, 34), .4, '#E75801')
    for i in range(5):
        p.box((4 + 22 * i, -78.4, 50), (17, 6, 20), 1.8, WHITE if i else '#E75801')
    for x, lean in ((-7.6, -40), (48.7, 15), (103.3, 60)):
        p.turn((x, -74.8, 177), soft([(21, 0), (21, 2.6), (17.6, 3), (16.6, 13), (13, 14.4), (0, 14.4)], [0, 1, .6, 2, 2, 0], 1), grey, FRONT, n=24)
        turn = turned(y=lean)
        p.box(Vector((x, -89.4, 177)) + turn @ Vector((0, 0, 8.5)), (2.2, 1.2, 11), .4, WHITE, turn)
    p.turn((-72, 0, 217), soft([(36, 0), (36, 3), (22, 14), (9, 19), (0, 20)], [0, 1.5, 8, 6, 0], 2), grey, n=32)
    foot, tip = Vector((-72, 0, 236)), Vector((121, 0, 325))
    p.ball(foot, 7, CHROME, 14)
    for a, b, r in ((0, .5, 3.6), (.49, .8, 2.7), (.79, 1, 1.9)):
        p.tube([foot.lerp(tip, a), foot.lerp(tip, b)], r, CHROME, 12)
    p.ball(tip, 4.4, CHROME, 12)


def goblet(p, at):
    """A wine glass, blown thin: a round foot, a stem with a knop, and an open bowl."""
    bowl = [(43 * sin(a), 102 - 54 * cos(a)) for a in (.13, .35, .6, .85, 1.1, 1.35, 1.57)]
    p.turn(at, [(0, 0), (28.5, 0), (29.6, 1.2), (28, 2.8), (15, 6), (6.6, 12), (4.6, 22), (4.8, 36), (6.6, 42), *bowl, (42.4, 119), (40.4, 134), (39.4, 135),
                (38.4, 134), (40.6, 118), (41, 102), (37.5, 81), (28, 64.5), (14, 55.5), (0, 53)], '#219AEF', n=28)


def plate(p, at):
    """An oval plate with a foot ring and a painted line round its rim, leaning back a little."""
    line = [(0, 3), (60, 3), (62, 0), (66, .6), (70, 4.4), (98, 9.6), (126, 15.4), (128.4, 17.6), (126.6, 19), (121, 18), (114, 16.6), (98, 13.4), (84, 8), (76, 6.4), (0, 6)]
    p.turn(at, line, [LINE if a == (121, 18) else '#94C4C2' for a in line[:-1]], turned(x=83), n=48, oval=(.775, 1))


def vase(p, at):
    """A thrown vase with a full shoulder, a painted line, a ring under its neck and a rolled lip."""
    line = [(0, 3), (34, 3), (36, 0), (39, .4), *curve([(39.6, 4), (45, 32), (56, 80), (65, 124), (66.5, 158), (59, 192), (46, 214)], 2), (50, 216), (51.4, 219), (50, 222), (46, 224), (46.6, 232),
            (51, 241), (51, 246), (48, 248.4), (45, 245), (43, 226), (43, 212), (60, 162), (51, 90), (39, 28), (0, 14)]
    p.turn(at, line, [LINE if a == (59, 192) else '#B6BBC2' for a in map(tuple, line[:-1])], n=40)


# ---------- the clock ----------

HUNG = turned(z=90)                  # a clock on the west wall looks to -y then


@draw('kitchen/sunburst clock')
def sunburst(p: Prop):
    """Sixteen ridged blades fanned out behind a turned wooden ring, with a peg at every hour."""
    p.stand((0, 0, 175), HUNG)       # drawn round the middle of its face, with the wall at y = 10
    level, upright, slanted, yellow = (199, 37, '#B7D855'), (175, 37, '#B7D855'), (237, 31, '#A9C219'), (189, 47, '#F3DA73')
    for i in range(16):
        far, wide, paint = (level, yellow, slanted, yellow, upright, yellow, slanted, yellow)[i % 8]
        c, s, rings = cos(tau * i / 16), sin(tau * i / 16), []
        for k in (0, .2, .4, .6, .8, .92, .975, 1):
            along = 92 + (far - 92) * k
            half = (2.7 + (wide / 2 - 2.7) * (1 - k) ** .86) * (.45 if k == 1 else 1)
            ridge = 2.6 + 7 * (1 - k) ** .9 * (wide / 38) ** .5 - (k == 1)
            roof = [(half * t, 1.5 + (ridge - 1.5) * (1 - ((t * t + .012) ** .5 - .11) / .9)) for t in (-1, -.66, -.33, -.1, 0, .1, .33, .66, 1)]
            rings.append([(c * along - s * t, 10 - h, s * along + c * t) for t, h in [(-half, .6), *roof, (half, .6), (half - .5, 0), (.5 - half, 0)]])
        p.loft(rings, paint)
    p.turn((0, 10, 0), [(0, 1), (87, 1), (87, 9), (0, 9)], '#FDAE74', FRONT, n=48)
    ring = soft([(83, 2), (97, 2), (104.5, 12), (101.5, 18), (94, 20), (88.5, 17.8), (87.3, 14.2), (84.4, 15), (82, 12)], [0, 2, 5, 5, 5, 3, 1.2, 2, 2], 3)
    p.turn((0, 10, 0), [*ring, (82, 2), ring[0]], '#994F00', FRONT, n=64)
    for i in range(12):
        turn = turned(y=30 * i)
        p.slab(turn @ Vector((0, .2, 71)), oblong(*((6, 15) if i % 3 == 0 else (5, 9)), 2.4, 3), 4, 1.2, '#7F3D00', turn @ FRONT)


@draw('kitchen/clock body')
def clock_body(p: Prop):
    """A brass case with a raised rim that holds the face."""
    p.stand(turn=HUNG)
    p.turn((0, 0, 0), soft([(0, -4.5), (57, -4.5), (60, -2), (60, 4), (58.6, 6.6), (56.6, 6.6), (55.4, 5), (55.4, 3), (0, 3)], [0, 2, 2, 2, 1, 1, 1, 0, 0], 2), 0, FRONT, n=60)


@draw('kitchen/clock face')
def clock_face(p: Prop):
    """A white enamel plate with a mark for every hour."""
    p.stand(turn=HUNG)
    p.turn((0, 0, 0), [(0, -2), (54.4, -2), (55, -1.4), (55, .7), (54, 1.6), (51, 2), (0, 2.2)], 0, FRONT, n=64)
    for i in range(12):
        turn = turned(y=30 * i)
        p.box(turn @ Vector((0, -2.1, 45.5)), (3.4 if i % 3 == 0 else 2, .8, 9 if i % 3 == 0 else 6.5), .3, ('#1A1010', 'enamel'), turn)


@draw('kitchen/moving clock hour hand', 'kitchen/moving clock minute hand')
def clock_hand(p: Prop):
    """A leaf-shaped hand with a round eye where it turns."""
    lo, hi = p.stand(turn=HUNG)
    h, wide = hi.z, hi.x + 1.2
    half = [(1.5, -h - 2.2), (2.4, -h - .4), (2, 1.6 - h), (1.1, 3.4 - h), (1.1, -.2 * h), (wide * .7, .02 * h), (wide, .24 * h), (wide * .62, .58 * h), (.55, .95 * h)]
    p.slab((0, 0, 0), curve([(0, -h - 2.4), *half, (0, h), *[(-x, z) for x, z in half[::-1]]], 3, closed=True), hi.y - lo.y, .7, 0, FRONT)
