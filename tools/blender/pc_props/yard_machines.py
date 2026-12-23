"""Machines and tools for the yard: the barbecue, the leaf blower, the snow blower and the rack with the long tools."""
from math import copysign, cos, pi, radians, sin, sqrt, tau
from random import Random

import bmesh
from mathutils import Matrix, Vector

from . import draw
from .kit import Prop, X, arc, curve, oblong, soft, turned

FRONT, BACK = turned(x=90), turned(x=90, z=180)        # a plate drawn flat stands up and looks at -y, or at +y
EAST, WEST = turned(x=90, z=90), turned(x=90, z=-90)   # ... at +x, or at -x. Its x runs along the prop, its y up
INK = ('#232126', 'iron')


# ---------- plates, bolts and handles that all four share ----------

def toward(way):
    """Turns something drawn along z so that it lies along this direction."""
    return Vector(way).to_track_quat('Z', 'Y').to_matrix()


def moved(outline, x=0, y=0):
    return [(a + x, b + y) for a, b in outline]


def circle(r, n=24, x=0, y=0):
    return [(x + r * cos(tau * k / n), y + r * sin(tau * k / n)) for k in range(n)]


def inset(loop, d):
    """A closed line moved inwards."""
    loop, out = [Vector(q) for q in loop], []
    way = 1 if sum(a.cross(b) for a, b in zip(loop, loop[1:] + loop[:1])) > 0 else -1
    for i, q in enumerate(loop):
        a, b = (q - loop[i - 1]).normalized(), (loop[(i + 1) % len(loop)] - q).normalized()
        a, b = Vector((-a.y, a.x)) * way, Vector((-b.y, b.x)) * way
        out.append(q + (a + b) * d / max(1 + a.dot(b), .3))
    return out


def rolled(r, steps=2):
    """The way over a round edge: (how far in, how far down), from the side up to the flat face. Its last line runs beside
    the bend, so that the face stays flat in the light."""
    return [*[(r * (1 - cos(k * pi / 2 / steps)), r * (1 - sin(k * pi / 2 / steps))) for k in range(steps + 1)], (r + 1.5, 0)]


def plate(p, at, outline, height, r, paint, turn=None, steps=2, back=True):
    """A slab around `at` with round edges and two flat faces. Without a back it is a boss: it stands on the plane through `at`,
    a little sunk into it, and nobody sees its underside."""
    turn, way, bm = turn or turned(), rolled(r, steps), bmesh.new()
    top = height / 2 if back else height
    rows = [(d, top - z) for d, z in way]
    rows = [(d, z - height / 2) for d, z in reversed(way)] + rows if back else [(0, -3), *rows]
    rings = [[bm.verts.new((*q, z)) for q in inset(outline, d)] for d, z in rows]
    n = len(rings[0])
    for a, b in zip(rings, rings[1:]):
        for i in range(n):
            bm.faces.new((a[i - 1], a[i], b[i], b[i - 1]))
    bm.faces.new(rings[-1])
    if back:
        bm.faces.new(rings[0][::-1])
    p.add(bm, at, paint, turn)


def disc(p, at, line, paint, turn=None, n=None):
    """A round cover, from its edge (radius, height) to its middle. A last small ring keeps the kit from turning it over, which
    it does when the fan of faces in the middle is larger than the rest."""
    p.turn(at, [*line, (line[-1][0] * .08, line[-1][1]), (0, line[-1][1])], paint, turn, n)


def patch(p, at, outline, paint, turn=None):
    """One flat face, such as the dark bottom of a hole. Its outline runs anticlockwise, seen from its front."""
    bm = bmesh.new()
    bm.faces.new([bm.verts.new((*q, 0)) for q in outline])
    p.add(bm, at, paint, turn)


def rivet(p, at, r, paint, turn=None, n=10):
    disc(p, at, [(r, -.3 * r), (r * .94, .22 * r), (r * .6, .56 * r)], paint, turn, n)


def bolt(p, at, r, paint, turn=None):
    """A hexagon head on its washer."""
    p.turn(at, [(r * 1.5, -.2), (r * 1.42, .22 * r), (r * .7, .24 * r)], paint, turn, 14)
    disc(p, at, [(r, .2 * r), (r, .8 * r), (r * .8, r)], paint, turn, 6)


def clamp_grip(p, at, turn, half, thick, spread, foot, wood, metal):
    """A turned wooden bar in two metal clamps on short arms. The bar lies along x, and the arms go down to plates that are
    riveted on. foot: (how far down, how the plates lean outwards and backwards in degrees)."""
    drop, lean, pitch = foot
    bar = [(0, -half), (thick * .62, -half), (thick * .76, 1.6 - half), (thick * .84, 6 - half), (thick * .94, 11 - half),
           (thick, -half * .3), (thick, half * .3), (thick * .94, half - 11), (thick * .84, half - 6), (thick * .76, half - 1.6), (thick * .62, half), (0, half)]
    p.turn(at, bar, wood, turn @ X, 20)
    for side in (-1, 1):
        spot = Vector(at) + turn @ Vector((side * spread, 0, 0))
        p.turn(spot, [(thick * .9, -7), (thick + 1.6, -7), (thick + 2.6, -5.6), (thick + 2.6, 5.6), (thick + 1.6, 7), (thick * .9, 7)], metal, turn @ X, 20)
        p.tube([spot + turn @ Vector((0, 0, -thick * .8)), spot + turn @ Vector((0, 0, -drop - 4))], 5.4, metal, 10, caps=False)
        tilt = turn @ turned(x=pitch, y=side * lean)
        base = spot + turn @ Vector((0, 0, -drop))
        plate(p, base, oblong(22, 40, 8, 2), 3.4, 1.4, metal, tilt, 1, False)
        for y in (-13, 13):
            rivet(p, base + tilt @ Vector((0, y, 3.2)), 3.4, metal, tilt, 8)


# ---------- the barbecue ----------

def shell(r, rim, deep, turns):
    """The section of a bowl: its rim lies at this height, and its middle this much deeper. 0 degrees is the middle."""
    return [(r * sin(radians(a)), rim - deep * cos(radians(a))) for a in turns]


def out_of_bowl(q, way):
    """How far it is from q to the outside of the kettle's bowl, going this way."""
    size = Vector((1 / 366, 1 / 366, 1 / 292))
    d, e = Vector(way) * size, (Vector(q) - Vector((0, 0, 788))) * size
    return (sqrt(d.dot(e) ** 2 - d.dot(d) * (e.dot(e) - 1)) - d.dot(e)) / d.dot(d)


@draw('barbecue')
def barbecue(p: Prop):
    """A kettle of red enamel on three legs: deep-drawn halves with rolled bright rims, sockets for the legs, wooden grips in
    clamps, a vent with real holes, an ash pan on spring wires and two wheels with a white disc. The coals and their grate
    come from barbecue.gd."""
    red, chrome, tin, wood, white = '#C93328', '#D6DEE4', '#BAC4CC', '#B8783C', '#F4F0E4'
    steps, inner, round_ = (0, 9, 18, 27, 36, 46, 57, 68, 79, 90), (0, 13, 25, 37, 50, 64, 77, 90), 64
    p.moving = ''

    # The bowl. Its inside is the old one, because the ash and the coals lie against it.
    p.turn((0, 0, 0), [*shell(366, 788, 292, steps), (366, 797), (348, 797), *shell(348, 788, 274, inner[::-1])], red, n=round_)
    roll = [(364, -9.6), (373, -9.6), (377, -7), (378.6, -2.4), (378, 3), (374.6, 7.4), (369, 9.6),
            (357, 9.6), (350, 7), (346.4, 2.4), (345.8, -4), (349, -8.6)]
    p.turn((0, 0, 0), moved(roll, 0, 798), chrome, n=round_)

    # Under it: the cup with the air slots, and the lever that turns the plate inside it.
    p.turn((0, 0, 0), [(0, 478), (58, 478), (70, 479.4), (80, 485), (87, 494), (90, 503), (90, 512)], tin, n=40)
    for k in range(8):
        a = tau * (k + .5) / 8
        p.sheet([[(r * cos(a + b), r * sin(a + b), z) for b in (-.17, 0, .17)] for r, z in ((74.5, 480.9), (81.4, 485.6), (87.7, 494.2))], INK, 3)
    out = Vector((cos(radians(28)), sin(radians(28)), 0))
    rivet(p, (0, 0, 478), 13, chrome, turned(x=180), 16)
    p.tube(curve([out * r + Vector((0, 0, z)) for r, z in ((4, 474.5), (90, 473), (168, 474), (232, 484))], 4), 5, chrome, 10, flat=.6, ref=(0, 0, 1))
    p.ball(out * 236 + Vector((0, 0, 485)), 11, wood, 14)

    # Two grips at the sides.
    for side, turn in ((1, EAST), (-1, WEST)):
        clamp_grip(p, (side * 424, 0, 756), turn, 78, 15.8, 58, (65, 9, 8), wood, chrome)

    # Three legs. The upper edge of each socket is welded to the bowl, so it follows the bowl's curve.
    for high, foot in ((Vector((0, 193, 555)), Vector((0, 305, 26))), *((Vector((s * 169, -136, 584)), Vector((s * 245, -250, 85))) for s in (-1, 1))):
        down = (foot - high).normalized()
        top, turn = high + down * out_of_bowl(high, down), toward(down)
        p.tube([top, foot], 14.3, chrome, 18, caps=False)
        rows = []
        for r, z, weld in ((33, -3, 1), (28, 5, 1), (24, 14, .8), (21.4, 26, .35), (20.6, 38, 0),
                           (20.6, 58, 0), (21.8, 61, 0), (21.8, 66, 0), (20, 68, 0), (14, 68, 0)):
            spots = [top + turn @ Vector((r * cos(tau * k / 22), r * sin(tau * k / 22), 0)) for k in range(22)]
            rows.append([q + down * (out_of_bowl(q - down * 60, down) - 60) * weld + down * z for q in spots])
        p.loft(rows, red, caps=False)
        aside = turn @ Vector((1, 0, 0))
        rivet(p, top + down * 47 + aside * 20.2, 4, chrome, toward(aside), 10)                       # the spring button that holds it
    p.turn((0, 305, 0), [(0, 0), (14, 0), (17.6, 1.6), (19, 5), (19, 14), (17.8, 25), (16.4, 29), (13, 30.4)], white, n=24)

    # The axle, with an eye at the end of each leg.
    p.tube([(-298, -250, 85), (298, -250, 85)], 8.4, chrome, 14)
    for side in (-1, 1):
        p.turn((side * 241, -250, 85), [(8, -15), (15, -15), (17, -13), (17, 13), (15, 15), (8, 15)], chrome, X, 20)

    # The wire shelf: a frame that runs around the legs, with wires welded across it.
    corners = [Vector((232.8, -231.7)), Vector((0, 275.5)), Vector((-232.8, -231.7))]
    p.tube([(*q, 165) for q in soft(inset(corners, -20.4), 20.4, 6, True)], 6, chrome, 10, closed=True)
    for k in range(9):
        y = -196 + 52 * k
        reach = 250 - .459 * (y + 223.2)
        p.tube([(-reach, y, 170), (reach, y, 170)], 4, chrome, 8)

    # The ash pan hangs in three spring wires.
    p.turn((0, 0, 0), [(0, 414.6), (150, 414.6), (166, 417), (184, 426), (194, 434.4), (198.4, 438.4), (198.4, 441), (195.6, 442.4),
                       (190.6, 440), (180, 430.4), (164, 421.6), (150, 419.4), (0, 419.4)], tin, n=48)
    for a in (90, 211.7, 328.3):
        way = Vector((cos(radians(a)), sin(radians(a)), 0))
        wire = ((193, 556), (195, 520), (201, 480), (204.6, 448), (202, 432), (192, 424), (181, 424))
        p.tube(curve([way * r + Vector((0, 0, z)) for r, z in wire], 3), 4, chrome, 8)

    # The hook that holds the lid. The room puts a plain one there, and this strap goes around it.
    strap = [(-354, 777.6), (-392.8, 777.6), (-392.8, 879.4), (-411.8, 879.4), (-411.8, 895.4), (-379, 895.4), (-379, 792.4), (-354, 792.4)]
    plate(p, (0, 0, 0), soft(strap, [0, 8, 4, 4.6, 4.6, 4.6, 4, 0], 3, True), 25, 1.4, ('#49444E', 'iron'), EAST, 1)
    p.tube([(0, y, z) for y, z in soft([(-350, 798), (-374, 798), (-374, 770)], 12, 4)], 6, chrome, 12)

    # The wheels: a tyre with a groove, a dished disc with six holes, and a bright cap.
    for side, name in ((-1, 'wheel west'), (1, 'wheel east')):
        p.moving = name
        at, turn = Vector((side * 275, -250, 85)), X if side > 0 else turned(y=-90)
        half = [(55, -17), (66, -19.6), (75, -18.8), (82, -13.6), (85, -6), (84.4, -2.4), (82, -1.6)]
        p.turn(at, [*half, *[(r, -x) for r, x in half[::-1]]], '#232126', turn, 56)
        disc(p, at, [(57.4, 18), (50, 13), (40, 12), (24, 15)], white, turn @ turned(x=180), 28)
        p.turn(at, [(57.4, 17), (55.6, 18.8), (52.4, 18.6), (47.6, 12), (44.8, 11), (31, 11), (28, 12), (20, 16)], white, turn, 40)
        disc(p, at, [(21, 13), (20.6, 17), (17, 19), (9.6, 20)], chrome, turn, 20)
        for k in range(6):
            spot = at + turn @ Vector((38 * cos(tau * k / 6), 38 * sin(tau * k / 6), 11))
            p.turn(spot, [(7, -.4), (6, 1.1), (4.8, .2)], white, turn, 10)
            patch(p, spot + turn @ Vector((0, 0, .3)), circle(5.2, 10), INK, turn)

    # The lid. It hangs on the hook, so it is drawn lying flat and turned.
    p.moving = 'lid'
    p.stand((0, -468, 545), turned(x=78))
    p.turn((0, 0, 0), [(350, 6), (366, 6), *shell(366, 16, -168, steps[::-1]), *shell(350, 6, -162, inner)], red, n=round_)
    p.turn((0, 0, 0), [(r, 6 - z * .9) for r, z in roll[::-1]], chrome, n=round_)
    clamp_grip(p, (0, 0, 228), turned(), 82, 16, 60, (45, 4.6, 0), wood, chrome)
    # The vent: a plate with four openings, turned by a small bent tab. Inside there is another one.
    slope = turned(x=10.8)
    spot = Vector((0, -140, 171.2))
    disc(p, spot, [(43, -3), (43, 1.4)], INK, slope, 28)
    edge = [*arc((28.8, 8.4), 7, 16.3, 119.8, 4), *arc((15.1, 5.2), 3, 119.8, 199, 2)]
    petals = [[(x * cos(a) - y * sin(a), x * sin(a) + y * cos(a)) for x, y in [(37, 0), *edge, *[(x, -y) for x, y in edge[::-1]]]]
              for a in (pi / 4 + k * pi / 2 for k in range(4))]
    p.slab(spot + slope @ Vector((0, 0, 3.4)), circle(46, 40), 3.2, 1.1, chrome, slope, petals, 1)
    rivet(p, spot + slope @ Vector((0, 0, 5)), 6.4, chrome, slope, 16)
    p.slab(spot + slope @ Vector((-43.6, 0, 9)), oblong(17, 16, 5, 2), 3, 1.2, chrome, slope @ turned(y=90))
    under = slope @ turned(x=180)
    disc(p, spot + slope @ Vector((0, 0, -17)), [(41, -3), (41, .4), (39, 1.6)], chrome, under, 28)
    for a in (0, 90, 180, 270):
        p.slab(spot + slope @ Vector((22 * cos(radians(a + 45)), 22 * sin(radians(a + 45)), -18.4)), oblong(18, 14, 5, 2), 1, 0, INK, under @ turned(z=-a - 45))
    for x in (-60, 60):
        bolt(p, (x, 0, 165), 7, chrome, turned(x=180))
    p.stand()
    p.moving = None


# ---------- the leaf blower ----------

@draw('leaf_blower')
def leaf_blower(p: Prop):
    """A garden blower with a loop handle: a round motor shell in two halves, a grille with the fan behind it, cooling slots
    that are really open, a bellows joint, and a two-part tube. The tape with the neighbour's name lies on the front of its foot."""
    orange, ink, steel, rubber, gold, red, light, dark = '#E46330', '#302532', '#8794A6', '#453C4C', '#F6B537', '#C73E42', '#ED813D', '#140F20'
    motor, pipe = 160, 132                                # the heights of the two axes

    # The motor shell. Its halves meet in a groove along the top and the bottom.
    def shape(q):
        rows = []
        for x, r in ((-338, 94), (-361, 97), (-367, 99.6), (-370, 105), (-368.4, 111.5), (-361.5, 120.4), (-351.5, 129),
                     (-339, 135.4), (-325, 139), (-308, 140), (-222, 140), (-207, 139), (-194, 135.4), (-183, 128), (-175, 117), (-170.6, 104), (-169.6, 92)):
            deep, row = 2.6 if r > 100 else 0, []
            for start in (90, 270):
                row += [(start - .5, r - deep), (start + .5, r - deep)] + [(start + .9 + 178.2 * k / 28, r) for k in range(29)]
            rows.append([(x, s * cos(radians(a)), motor + s * sin(radians(a))) for a, s in row])
        q.loft(rows, orange)

    openings = [(Vector((-266, way * 139 * cos(radians(a)), motor + 139 * sin(radians(a)))), turned(x=-way * (90 - a)), oblong(58 - abs(a) * .8, 9.6, 4.7, 4))
                for way in (-1, 1) for a in (-15, -7.5, 0, 7.5, 15)]

    def slots(q):
        for at, turn, outline in openings:
            q.slab(at, outline, 26, 0, INK, turn)
    p.cut(shape, slots)
    for at, turn, outline in openings:                    # a moulded lip on the edge of each slot
        p.tube([at + turn @ Vector((*q, 1)) for q in outline], 1.5, orange, 6, ref=turn.col[2], closed=True)
    for way in (-1, 1):
        for x in (-320, -212):
            for a in (-31, 34):
                turn = turned(x=-way * (90 - a))
                spot = Vector((x, way * 139.6 * cos(radians(a)), motor + 139.6 * sin(radians(a))))
                p.turn(spot, [(12.5, -2), (11.6, 1.4), (10, 2.2), (8.4, 1.6), (7.6, -2)], orange, turn, 20)
                p.screw(spot + turn @ Vector((0, 0, .6)), 7.4, steel, turn @ turned(z=17 * a + x))

    # The intake: a dark well, the fan in it, and seven bars that bulge a little.
    p.turn((0, 0, motor), [(0, -340), (8, -340), (88, -340), (97, -343)], INK, X, 48)
    for k in range(9):
        blade = []
        for r in (26, 46, 66, 86):
            a = tau * k / 9 + r * .006
            blade.append([(x, r * cos(a + b), motor + r * sin(a + b)) for x, b in ((-341, -.17), (-347, 0), (-355, .15))])
        p.sheet(blade, rubber, 1.6)
    disc(p, (0, 0, motor), [(27, 338), (27, 352), (22, 357), (10, 359)], steel, turned(y=-90), 24)
    for k in range(-3, 4):
        z = 24 * k
        half = sqrt(103 ** 2 - z ** 2)
        bulge = 11 * (1 - (z / 98) ** 2)
        p.tube([(-364 - bulge * (1 - f * f), f * half, motor + z) for f in (-1, -.8, -.5, 0, .5, .8, 1)], 5, steel, 10, flat=.66, ref=(0, 0, 1), caps=False)
    p.tube([(-362 - 5 * (1 - f * f), 0, motor + 102 * f) for f in (-1, -.6, 0, .6, 1)], 4.4, steel, 8, caps=False)

    # The foot. The script sticks a tape on its front, so that side is flat.
    p.stack((0, 0, 0), [(3, 180, 180, 14, -260, 0), (50, 180, 180, 14, -260, 0)], rubber, 2.4)
    for x in (-330, -190):
        saddle = soft([(-88, 20), (88, 20), (88, 58), (70, 74), (-70, 74), (-88, 58)], [0, 0, 12, 10, 10, 12], 4, True)
        plate(p, (x, 0, 0), saddle, 20, 5, rubber, EAST, 2)
        for y in (-66, 66):
            p.slab((x, y, 3), oblong(34, 28, 10, 3), 6, 2, ink)

    # The cone that leads the air into the tube.
    p.turn((0, 0, pipe), [(97, -196), (99.4, -184), (99.8, -156), (98, -144), (93, -128), (85.6, -106), (79, -84),
                          (74.6, -66), (73.6, -60), (76, -58), (77, -55.4), (77, -49), (75.6, -46), (60, -45)], light, X, 48)

    # The bellows, the first tube with its collar, and the second one that plugs into it.
    folds = [(r, x + d) for x in (-41, -17.4, 6.2, 29.8) for d, r in ((-6, 65), (-3.4, 69.4), (0, 71), (3.4, 69.4), (6, 65), (11.8, 63))]
    p.turn((0, 0, pipe), [(60, -49), *folds[:-1], (64.6, 37.4)], ink, X, 44)
    p.turn((0, 0, pipe), [(62, 34), (66.4, 34.4), (67.4, 37), (67, 44), (64.6, 48), (63.2, 54), (55.4, 220), (47.4, 388),
                          (47.8, 393), (50.6, 396.4), (51.6, 400), (51.6, 413), (50.4, 416), (47.6, 417), (45, 416.4)], rubber, X, 44)
    p.turn((0, 0, pipe), [(45.8, 410), (45.4, 440), (44, 508), (44.8, 512), (46, 515), (46.2, 521), (45, 526), (42.6, 528),
                          (40, 527), (38.8, 523), (38.6, 503)], ink, X, 44)
    p.turn((0, 0, pipe), [(40.4, 517), (37.9, 509), (39.4, 440), (3, 438), (0, 438)], dark, X, 44)
    for way in (-1, 1):
        p.tube([(47, 0, pipe + way * 63.6), (220, 0, pipe + way * 55.2), (396, 0, pipe + way * 47.6)], 2, rubber, 6)
        plate(p, (406.5, way * 51, pipe), oblong(20, 12, 5, 3), 4, 1.6, steel, FRONT if way < 0 else BACK, 1, False)      # the catch of the collar

    # The handle: a loop with a moulded post at each end, a rubber sleeve, and the trigger under it.
    p.tube([(x, 0, z) for x, z in soft([(-340, 262), (-340, 383), (-132, 383), (-132, 196)], 40, 9)], 18.6, gold, 22, ref=(0, 1, 0), caps=False)
    p.turn((-340, 0, 0), [(26, 262), (26, 298), (25, 304), (21.6, 311), (19.6, 320), (18.4, 330)], gold, n=28)
    p.turn((-132, 0, 0), [(26, 200), (26, 238), (25, 244), (21.6, 251), (19.6, 260), (18.4, 270)], gold, n=28)
    for x, z in ((-340, 288), (-132, 230)):
        for turn, way in ((FRONT, -1), (BACK, 1)):
            p.screw((x, way * 25.6, z), 6.4, steel, turn @ turned(z=30))
    ribs = [(r, x + d) for x in range(-293, -200, 15) for d, r in ((0, 19.9), (1.6, 20.8), (4, 21.2), (11, 21.2), (13.4, 20.8))]
    p.turn((0, 0, 383), [(18, -305), (20, -305), (21.4, -303.4), (21.4, -297), (20.8, -295.4), *ribs,
                         (19.9, -189), (20.8, -187.4), (21.4, -186), (21.4, -178.6), (20, -177), (18, -177)], ink, X, 26)
    pull = [(-222, 374), (-221.4, 364), (-218, 357.4), (-211, 353), (-203, 349.6), (-195, 344.4), (-188.6, 337.6),
            *arc((-178, 343), 12, 212, 354, 8), (-166, 354), (-166, 374)]
    plate(p, (0, 0, 0), pull, 23, 5, red, FRONT, 3)


# ---------- the rack with the long tools ----------

def shaft(p, y, start, colour):
    """What the four tools share: an ash pole, a coloured grip with a pale ring at its lower end, a steel ferrule at the head,
    and the block with which the tool rests on its two hooks."""
    at = (91, y, 0)
    p.turn(at, [(16.6, start + 100), (17, start + 190), (17, 700), (17, 1100)], '#D29052', n=24)
    ribs = [(r, start + z + d) for z in range(26, 122, 16) for d, r in ((0, 19.4), (3, 21), (8, 21.4), (13, 21))]
    p.turn(at, [(0, start), (9, start), (15, start + 1.6), (19, start + 5.4), (21, start + 11), (21.2, start + 18), (20.6, start + 24),
                *ribs, (19.4, start + 124), (20, start + 134), (19.4, start + 154), (18, start + 160), (16, start + 160)], colour, n=20)
    p.turn(at, [(19, start + 134.4), (20.6, start + 135), (21.2, start + 137), (21.2, start + 145), (20.6, start + 147), (19, start + 147.6)], '#FFF0C2', n=20)
    p.turn(at, [(16, 1087), (19.6, 1087), (21, 1088.6), (21, 1093), (19.6, 1095.4), (19.8, 1112), (21.4, 1138),
                (24.6, 1166), (26.8, 1187), (26, 1190.4), (22, 1192.4), (15, 1193)], '#8794A6', n=22)
    rivet(p, (91 + 19.6, y, 1108), 4.6, '#8794A6', X, 12)
    half = [*arc((58, 1200), 10, -90, 55, 5), *arc((36, 1202), 20, 55, 90, 3)]
    plate(p, at, [*half, *[(-a, z) for a, z in half[::-1]]], 48, 6, colour, EAST, 3)


@draw('yard_rack')
def yard_rack(p: Prop):
    """A peg board with rubber-dipped hooks, and four long tools that hang head up: a leaf rake with springy tines, a garden
    rake with forged teeth, a straw broom and a scoop shovel. Each tool comes off by itself."""
    rail, steel, rubber, red, chrome = '#935B3E', '#8794A6', '#453C4C', '#C73E42', '#D6DEE1'
    p.moving = ''
    board = soft([(0, 1121), (30, 1121), (44, 1139), (44, 1221), (30, 1239), (0, 1239)], [0, 12, 14, 14, 12, 0], 5, True)
    plate(p, (0, 0, 0), board, 1400, 5, rail, FRONT, 3)
    for y in (-657, 21, 657):
        p.turn((44, y, 1180), [(21, -.4), (20.4, 1.6), (18, 2.4), (13, 1.2), (12, .4)], steel, X, 28)
        p.screw((44.6, y, 1180), 13, steel, turned(x=y) @ X)
    for tool in (-490, -107, 208, 506):
        for y in (tool - 47, tool + 47):
            plate(p, (44, y, 1181), oblong(32, 74, 12, 4), 4.4, 1.8, steel, EAST, 1, False)
            for z in (-27, 27):
                rivet(p, (48.2, y, 1181 + z), 5, steel, X, 12)
            p.turn((48, y, 1178), [(15, -1), (14.6, 1.6), (12.6, 4), (11, 7), (11, 12)], rubber, X, 16)
            hook = [(54, 1178), *arc((117, 1200), 22, -90, -6, 4), (139, 1201), (139, 1205), (139, 1206.4)]
            p.tube([(x, y, z) for x, z in hook], [11, 11, 11, 11, 11, 11.4, 9.6, 6, 2.4], rubber, 14, ref=(0, 1, 0))
            plate(p, (83, y, 1183.4), oblong(60, 30, 13, 3), 13.2, 4, rubber, None, 2)

    # The leaf rake: a moulded fan, and tines that bend at the tip.
    p.moving = 'leaf rake'
    shaft(p, -490, 0, red)
    fan = [(-58, 1204), (58, 1204), *[(97 * f, 1306 - 12 * f * f) for f in (1, .75, .5, .25, 0, -.25, -.5, -.75, -1)]]
    plate(p, (91, -490, 0), fan, 5.4, 2, red, EAST, 2)
    way = lambda f, k: (-490 + (57 + 133 * k) * f, 1214 + (331 - 48 * f * f) * k)
    for i in range(17):
        f = i / 8 - 1
        p.tube([(x, *way(f, k)) for k, x in ((0, 91), (.3, 90), (.6, 90), (.8, 91), (.89, 94), (.945, 100.5), (.98, 111), (1, 125))],
               [5.6, 5.2, 4.8, 4.5, 4.3, 4.1, 3.8, 3.2], red, 10, flat=.72, ref=(0, 1, 0))
    p.tube([(90, *way(f / 9 * 1.07, .42)) for f in range(-9, 10)], 8.4, '#953442', 12, flat=.8, ref=(0, 0, 1))
    for f in (-1, -.5, 0, .5, 1):
        rivet(p, (96.4, *way(f, .42)), 3.6, '#953442', X, 10)

    # The garden rake: a forged bar with eleven curved teeth.
    p.moving = 'garden rake'
    teal = '#32918A'
    shaft(p, -107, 35, teal)
    plate(p, (90.5, -107, 1224), oblong(292, 34, 15, 5), 45, 9, teal, EAST, 3)
    for i in range(-5, 6):
        y = -107 + 27 * i
        p.turn((91, y, 1240), [(11.4, -1), (11, 1.4), (9.4, 3.4), (7.4, 4.6)], steel, n=16)
        tooth = [(91, 1238), (91, 1262), *arc((139, 1284), 48, 180, 96, 6), (146, 1332.4)]
        p.tube([(x, y, z) for x, z in tooth], [7.6, 7.5, 7.4, 7.2, 6.9, 6.5, 6, 5.3, 4.5, 1.8], steel, 12, ref=(0, 1, 0))

    # The broom: strands of straw in two tones, tied twice, with ragged tips.
    p.moving = 'yard broom'
    blue, straw, bright = '#386080', '#DF8F35', '#F6B537'
    shaft(p, 208, 105, blue)
    dice, strands = Random(7), 58
    tone = [dice.random() < .5 for _ in range(strands)]

    def oval(z, a, out=0.0, share=1.0):
        """A point of the bundle at this height: on its outline, `out` in front of the straw, or on a smaller share of it."""
        k = max(0, (z - 1212) / 203)
        deep, wide = 17 + 9 * k ** .8 + out, 56 + 72 * k ** .85 + out
        return Vector((91 + share * deep * copysign(abs(sin(a)) ** .72, sin(a)), 208 + share * wide * copysign(abs(cos(a)) ** .9, cos(a)), z))

    bm, rows, bright_ones = bmesh.new(), [], []
    for z, out, rib, share in ((1212, 0, 1, 1), (1238, 1.8, 1.4, 1), (1254, .8, .8, 1), (1265, -1, .3, 1), (1280, 1, 1, 1), (1295, -1, .3, 1), (1307, 1, .9, 1),
                               (1330, 2.4, 1.4, 1), (1362, 1.6, 1.4, 1), (1394, .4, 1.3, 1), (1388, 0, 1.3, .84)):
        rows.append([bm.verts.new(oval(z, tau * k / (2 * strands), out + (rib if k % 2 else -rib), share)) for k in range(2 * strands)])
    for a, b in zip(rows, rows[1:]):
        for k in range(2 * strands):
            face = bm.faces.new((a[k - 1], a[k], b[k], b[k - 1]))
            bright_ones += [face] * tone[k // 2]
    for ring in (rows[0], rows[-1]):
        bm.faces.new(ring)
    for k in range(190):                    # the tips: single straws, the outer ones in line with the strands
        a = tau * (k + .5) / strands if k < strands else dice.uniform(0, tau)
        share, height = (.97, dice.uniform(1400, 1420)) if k < strands else (sqrt(dice.uniform(.02, .86)), dice.uniform(1398, 1424))
        foot, tip = oval(1376, a, 0, share), oval(height, a + dice.uniform(-.05, .05), dice.uniform(-2, 3), share)
        across = Vector((cos(k), sin(k), 0)) * dice.uniform(2, 3.2)
        aside = Vector((-across.y, across.x, 0))
        low, high = [[bm.verts.new(q + d * size) for d in (across, aside, -across, -aside)] for q, size in ((foot, 1), (foot.lerp(tip, .74), 1.1))]
        point = bm.verts.new(tip)
        for i in range(4):
            made = bm.faces.new((low[i - 1], low[i], high[i], high[i - 1])), bm.faces.new((high[i - 1], high[i], point))
            bright_ones += made if (tone[k] if k < strands else k % 2) else ()
    bm.faces.index_update()
    bright_ones = {face.index for face in bright_ones}
    p.add(bm, faces=lambda face: bright if face.index in bright_ones else straw)
    for z in (1265, 1295):
        cord = [(d, out) for turn in (-5, 0, 5) for d, out in ((turn - 2.4, 1.6), (turn - 1.2, 3.4), (turn + 1.2, 3.4), (turn + 2.4, 1.6))]
        p.loft([[oval(z, -tau * k / 48, out) + Vector((0, 0, d)) for k in range(48)] for d, out in [(-7.6, -1), *cord, (7.6, -1)]], blue, caps=False)

    # The shovel: one sheet of steel with raised sides, two pressed ribs, a socket that runs out into the blade, and a rolled lip.
    p.moving = 'shovel'
    shaft(p, 506, 220, red)
    blade = []
    for z, half, floor, wall in ((1213, 60, 91, 96), (1222, 72, 84, 102), (1234, 90, 76, 107), (1250, 107, 70, 110), (1270, 118, 67, 111),
                                 (1300, 120.4, 66, 111), (1350, 120, 65.6, 111), (1400, 119.4, 65.6, 111), (1440, 119, 65.6, 109),
                                 (1466, 118.6, 65.6, 103), (1484, 118.4, 65.6, 94)):
        bend = min(16, (wall - floor) * .8)
        section = [(half, wall), (half - .6, (wall + floor + bend) / 2), *arc((half - bend - 1, floor + bend), bend, 0, -90, 6),
                   *[(half * f, floor) for f in (.66, .5, .36, .24, .12)]]
        section = [(y, x) for y, x in section]
        blade.append([(x, 506 - y, z) for y, x in section] + [(floor, 506, z)] + [(x, 506 + y, z) for y, x in section[::-1]])
    p.sheet(blade, steel, 3)
    p.tube([Vector(q) + Vector((-1.5, 0, 1)) for q in blade[-1]], 5, chrome, 10, ref=(0, 0, 1))
    for y in (-44, 44):
        p.tube([(66, 506 + y, z) for z in (1266, 1280, 1300, 1400, 1416, 1430)], [2, 5, 6.6, 6.6, 5, 2], chrome, 12, ref=(0, 1, 0))
    p.loft([[(x + r * .9 * cos(a), 506 + wide * sin(a), z) for a in (tau * k / 24 for k in range(24))]
            for z, x, r, wide in ((1216, 91, 24, 25), (1232, 89, 23, 25), (1254, 82, 19, 24), (1280, 74, 13, 21),
                                  (1304, 68.6, 7, 16), (1322, 66, 2.4, 9))], steel)
    p.moving = None


# ---------- the snow blower ----------

RED, LIGHT_RED, DARK_RED, GOLD, STEEL, CHROME = '#C73E42', '#E65345', '#952F3B', '#F6B537', '#8794A6', '#D6DEE1'
BLACK, RUBBER, CREAM = '#302532', '#453C4C', '#FFF0C2'


def bent(points, back, steps=5):
    """A line through these points in space. Each corner is a soft bend that starts this far before it."""
    p = [Vector(q) for q in points]
    out = [p[0]]
    for a, q, b in zip(p, p[1:], p[2:]):
        one, two = (q + (c - q).normalized() * min(back, (c - q).length * .48) for c in (a, b))
        out += [one.lerp(q, k / steps).lerp(q.lerp(two, k / steps), k / steps) for k in range(steps + 1)]
    return out + [p[-1]]


def tier(z, half, front, back, near, far, steps=4):
    """The outline of the truck at this height: half its width, where it begins and ends, and the radius of its front and rear corners."""
    return [(x, y, z) for sx, sy, a, r in ((1, 1, 0, far), (-1, 1, 90, far), (-1, -1, 180, near), (1, -1, 270, near))
            for x, y in arc((sx * (half - r), back - r if sy > 0 else front + r), r, a, a + 90, steps)]


def snow_wheel(p, side):
    """A small tractor tyre: a round casing with two staggered rows of slanted lugs, on a dished rim with five holes."""
    at, turn = Vector((side * 231, 70, 127)), X if side > 0 else turned(y=-90)
    p.turn(at, [(74, -40), (90, -46), (117, -36), (121, -18), (121, 18), (117, 36), (107, 44), (90, 46), (74, 40)], BLACK, turn, 32)
    bm = bmesh.new()
    for i in range(24):
        half, start, rings = 1 if i % 2 else -1, 15 * i + 90, []
        for h, low, high, slant, wide in ((.5, 118, 126.6, 0, 4.5), (35, 113, 126.2, 7.4, 5), (45.3, 95, 114, 9.6, 4.7)):
            section = [(low, -wide), (high - 2.6, -wide), (high, 1.1 - wide), (high, wide - 1.1), (high - 2.6, wide), (low, wide)][::-half]
            rings.append([bm.verts.new((r * cos(radians(start + slant + b)), r * sin(radians(start + slant + b)), half * h)) for r, b in section])
        for a, b in zip(rings, rings[1:]):
            for k in range(1, 6):
                bm.faces.new((a[k - 1], b[k - 1], b[k], a[k]))
        bm.faces.new(rings[0])
        bm.faces.new(rings[-1][::-1])
    p.add(bm, at, BLACK, turn)
    p.turn(at, [(77, 39), (77.4, 45.4), (71.6, 47.8), (62, 33), (57, 31), (37, 31), (31, 35), (26.6, 47), (20, 49), (12, 49)], GOLD, turn, 36)
    patch(p, at - turn @ Vector((0, 0, 40)), circle(76, 20), GOLD, turn @ turned(x=180))
    for k in range(5):
        spot = at + turn @ Vector((47.6 * cos(tau * k / 5), 47.6 * sin(tau * k / 5), 31))
        p.turn(spot, [(10.6, -.4), (9.4, 1.6), (7.8, .3)], GOLD, turn, 10)
        patch(p, spot + turn @ Vector((0, 0, .4)), circle(8.4, 10), BLACK, turn)
    disc(p, at, [(21, 47), (21, 56), (17.6, 59)], STEEL, turn, 6)
    disc(p, at, [(9, 57), (9, 61), (7.4, 62)], STEEL, turn, 12)


def plough(p):
    """The blower's housing: a round drum of sheet metal between two side plates, with a scraper, skid shoes, wings and marker poles."""
    # The skin over the drum, and the dark skin inside it.
    brow = [(-336, 281), (-347, 281.6), (-353.6, 286), (-356, 294), (-356, 306), *arc((-326, 306), 30, 180, 90, 5), (-324, 336), (-206, 336),
            *arc((-204, 294), 42, 90, 0, 5), (-162, 292), (-162, 60), *arc((-196, 54), 34, 0, -90, 4), (-240, 20)]
    p.sheet([[(x, y, z) for x in (-250, 250)] for y, z in brow], GOLD)
    drum = [(-346, 282), (-330, 279), *arc((-318, 155), 124, 90, -90, 12), (-440, 31)]
    p.sheet([[(x, y, z) for x in (250, -250)] for y, z in drum], BLACK)
    plate(p, (0, -340, 24), oblong(520, 226, 10, 2), 15, 3, STEEL, None, 1)
    plate(p, (0, -444, 21.6), oblong(530, 34, 6, 2), 11, 3, STEEL, turned(x=9), 1)
    for x in (-200, -100, 0, 100, 200):
        rivet(p, (x, -441, 27), 7.6, STEEL, turned(x=9), 8)

    for side, turn in ((1, EAST), (-1, WEST)):
        # A plate that looks west has its x the other way round, so the outlines below are given with `side`.
        cheek = soft([(-438, 10), (-160, 10), (-160, 338), (-360, 338), (-438, 296)], [16, 34, 44, 44, 30], 3, True)
        plate(p, (side * 257, 0, 0), [(side * y, z) for y, z in cheek], 24, 6, GOLD, turn, 2)
        hub = X if side > 0 else turned(y=-90)
        p.turn((side * 269, -318, 155), [(37, -1), (36.4, 4), (33, 5.4), (20, 5.4), (17, 9.6), (1, 10.4), (0, 10.4)], STEEL, hub, 22)
        for a in (90, 210, 330):
            rivet(p, (side * 274, -318 + 28 * cos(radians(a)), 155 + 28 * sin(radians(a))), 4.6, STEEL, hub, 6)
        shoe = soft([(-372, 40), (-352, 8), (-196, 8), (-176, 40), (-176, 60), (-372, 60)], [8, 16, 16, 8, 8, 8], 2, True)
        plate(p, (side * 272, 0, 0), [(side * y, z) for y, z in shoe], 7, 2.4, STEEL, turn, 1)
        for y in (-336, -212):
            rivet(p, (side * 275, y, 43), 7, STEEL, hub, 8)
        # The wing: a strip that curls forwards at the top and at the bottom, like the blade of a plough, with a rolled edge.
        rows, edge = [], []
        for z in (15, 40, 72, 112, 162, 212, 250, 278, 308):
            y = -457 + 44 * sin(pi * (z - 15) / 293) ** .8
            fall = .34 if z == 308 else 0                                 # the upper edge goes down to the side plate and ends in it
            rows.append([(side * x, y + d, z - fall * d) for x, d in ((259, 66), (264, 42), (272, 20), (286, 0))])
            edge.append((side * 286, y, z))
        p.sheet(rows if side > 0 else [row[::-1] for row in rows], GOLD, 6)
        p.tube(edge, 6, GOLD, 8, ref=(1, 0, 0))
        # The marker pole shows the driver where the corner is.
        p.turn((side * 277, -418, 0), [(0, 244), (7, 244), (8.6, 246), (8.6, 426)], BLACK, n=12)
        p.turn((side * 277, -418, 0), [(8, 424), (11.4, 424), (12.6, 428), (12.4, 455), (9, 463), (3, 466), (0, 466)], '#F66931', n=12)
        p.turn((side * 277, -418, 274), [(8, -9), (11.4, -9), (12.4, -7), (12.4, 7), (11.4, 9), (8, 9)], STEEL, n=12)

    # The gear case in the middle of the auger stands still. Behind it the shaft comes out of the drum.
    p.ball((0, -318, 155), (36, 40, 40), STEEL, 16)
    p.turn((0, 0, 155), [(44, 196), (44, 206), (40, 210), (28, 213), (25, 300)], STEEL, turned(x=90), 22)
    rivet(p, (0, -356, 155), 15, STEEL, FRONT, 16)
    # The ring that the chute turns in.
    p.turn((0, -236, 0), [(93, 332), (93, 341), (88, 345), (87, 373), (84, 378), (70, 379)], BLACK, n=38)


def truck(p):
    """The engine cover has the shape of a small pickup. The script writes a name on both doors, so they are flat and plain."""
    def shape(q):
        q.loft([tier(*row) for row in (
            (77, 190, -172, 214, 20, 14), (79.6, 199, -182, 223, 26, 17), (86, 204.6, -188, 228.6, 30, 19), (96, 206, -190, 230, 30, 20),
            (240, 206, -190, 230, 30, 20), (248, 206.8, -188, 229, 30, 20), (256, 210, -181, 226, 30, 18), (263, 213.6, -172, 222, 30, 15),
            (270, 214.6, -168, 220, 30, 14), (438, 214.6, -168, 220, 30, 14), (444, 213, -166.4, 218.4, 29, 13), (448.6, 208.6, -162, 214, 26, 11),
            (451, 200, -153, 206, 20, 8))], RED)

    def arches(q):
        for side in (-1, 1):
            q.turn((side * 206, 70, 127), [(0, -36), (139, -36), (139, 36), (0, 36)], INK, X, 40)
    p.cut(shape, arches)
    p.tube([(-196, 70, 127), (196, 70, 127)], 15, STEEL, 14, caps=False)
    for side in (-1, 1):                                                  # flared lips around the wheels
        lip = [(138, 190), (138, 234), (141, 240), (147, 240.6), (152.4, 234), (156, 221), (160, 206), (160, 190)]
        rings = [[(side * x, 70 + r * cos(radians(a)), 127 + r * sin(radians(a))) for r, x in lip] for a in range(-20, 201, 11)]
        p.loft(rings, RED)

    for side, turn in ((1, EAST), (-1, WEST)):                            # doors
        plate(p, (side * 214.6, 0, 0), moved(oblong(298, 146, 18, 4), side * 56, 363), 1.5, 1.2, RED, turn, 1, False)
        p.tube(bent([(side * 213, 126, 424), (side * 223, 131, 424), (side * 223, 167, 424), (side * 213, 172, 424)], 6, 2), 4.6, CHROME, 8, caps=False)

    # The hood, with a low bulge along its middle.
    p.loft([tier(*row) for row in ((444, 212, -174, -30, 34, 8), (455, 213, -175.4, -30, 35, 8), (461.4, 210, -172, -30, 34, 8),
                                   (466, 202, -164, -32, 30, 8), (468.6, 186, -148, -38, 24, 8), (469.2, 176, -138, -42, 20, 8))], LIGHT_RED)
    p.loft([tier(*row) for row in ((464, 78, -160, -30, 26, 8), (471, 76, -158, -30, 26, 8),
                                   (474.4, 71, -153, -32, 23, 8), (475.8, 63, -145, -36, 18, 8))], LIGHT_RED)

    # The face: a dark grille in a bright frame, three bars, two lamps.
    plate(p, (0, -168, 394), oblong(408, 82, 20, 4), 5, 2, BLACK, FRONT, 1, False)
    p.tube([(x, -174, 394 + z) for x, z in oblong(404, 78, 19, 4)], 5, CHROME, 8, ref=(0, 1, 0), closed=True)
    for z in (371, 394, 417):
        p.tube([(-117, -176, z), (117, -176, z)], 6, STEEL, 10, flat=.8, ref=(0, 0, 1))
    for side in (-1, 1):
        plate(p, (side * 161, -173, 394.5), oblong(62, 54, 13, 3), 15, 6, CREAM, FRONT, 3, False)
        p.tube([(side * 161 + x, -177, 394.5 + z) for x, z in oblong(66, 58, 15, 3)], 4.6, CHROME, 6, ref=(0, 1, 0), closed=True)
    plate(p, (0, -176, 327.5), oblong(444, 37, 14, 3), 22, 5, CHROME, FRONT, 1)

    # The back: a bumper, the tailgate with the pull cord of the engine, and two lamps.
    plate(p, (0, 224.5, 266.5), oblong(432, 33, 13, 3), 27, 7, CHROME, BACK, 2)
    plate(p, (0, 220, 344), oblong(324, 102, 16, 4), 5, 2.4, DARK_RED, BACK, 2, False)
    plate(p, (0, 224, 344), oblong(280, 62, 12, 4), 4, 2.4, DARK_RED, BACK, 2, False)
    p.turn((0, 228, 344), [(19, -1), (19, 3), (16, 5.4), (9, 5.4), (7, 8), (7, 12)], BLACK, BACK, 16)
    p.turn((0, 246, 344), [(0, -29), (5, -28.4), (8, -24), (8.8, -14), (8.2, 0), (8.8, 14), (8, 24), (5, 28.4), (0, 29)], BLACK, X, 12)
    p.tube([(-132, 200, 108), (-132, 243, 105)], 13, CHROME, 14, caps=False)
    disc(p, (-132, 242, 105), [(13, .6), (10.6, 1.4), (10, -1)], BLACK, BACK, 14)
    for side in (-1, 1):
        plate(p, (side * 191, 219, 391), oblong(36, 70, 12, 3), 5, 1.6, BLACK, BACK, 1, False)
        plate(p, (side * 191, 222, 391), oblong(28, 62, 9, 3), 9, 5, GOLD, BACK, 2, False)

    # The cab: round red pillars, and four panes in rubber seals.
    p.loft([tier(*row) for row in ((444, 190.8, -46, 212.6, 26, 24), (600, 168, 13.4, 196.5, 26, 24))], RED, caps=False)
    for middle, right, up, corners in (
            ((0, -44, 449), (1, 0, 0), (0, 57.4, 151), [(-162, 18), (162, 18), (146, 143), (-146, 143)]),
            ((0, 212, 449), (-1, 0, 0), (0, -15.5, 151), [(-162, 18), (162, 18), (146, 135), (-146, 135)]),
            ((190, 0, 449), (0, 1, 0), (-22, 0, 151), [(-10, 18), (185, 18), (173, 135), (35, 135)]),
            ((-190, 0, 449), (0, -1, 0), (22, 0, 151), [(-185, 18), (10, 18), (-35, 135), (-173, 135)])):
        right, up = Vector(right), Vector(up).normalized()
        turn = Matrix((right, up, right.cross(up))).transposed()
        glass = soft(corners, 20, 3, True)
        plate(p, middle, glass, 2.4, 1, '#96DDE7', turn, 1, False)
        p.tube([Vector(middle) + turn @ Vector((*q, 1)) for q in glass], 5, RUBBER, 6, ref=turn.col[2], closed=True)
    for x in (-84, 66):                                                    # wipers
        lean = lambda a, v, out: (a, -44 + v * .355 - out * .935, 449 + v * .935 + out * .355)
        p.tube([lean(x, 12, 5), lean(x + 10, 24, 9), lean(x + 44, 66, 7)], [3.4, 2.6, 2], BLACK, 6)
        p.tube([lean(x + 8, 42, 4.6), lean(x + 74, 86, 4.6)], 2.6, BLACK, 6)
    p.loft([tier(*row) for row in ((586, 180, -8, 204, 30, 28), (588, 190, -17, 211, 33, 31), (592, 195, -21.6, 215, 36, 34),
                                   (599, 195.4, -22, 215.4, 36, 34), (605, 192, -18.6, 212, 35, 33), (610.6, 183, -10, 203, 32, 30),
                                   (614.6, 168, 5, 188, 26, 24), (616, 146, 26, 166, 18, 16))], RED)

    # The beacon on the roof: a fluted amber lens on a rubber foot.
    p.turn((0, 112, 0), [(54, 612), (54.6, 618), (52, 624), (47, 628), (46, 634), (40, 635)], BLACK, n=30)
    p.loft([[((r + .7 * cos(12 * a)) * cos(a), 112 + (r + .7 * cos(12 * a)) * sin(a), z) for a in (tau * k / 48 for k in range(48))]
            for r, z in ((43, 632), (39.4, 676), (35.4, 687), (28, 694), (12, 697.4))], '#FF8F18')
    plate(p, (0, 152.6, 660), oblong(13, 34, 6, 3), 3, 1.6, CREAM, turned(x=84, z=180), 1, False)

    # The mirrors: glass at the back, on an arm from the pillar.
    for side in (-1, 1):
        p.tube(bent([(side * 186, -8, 478), (side * 214, -18, 482), (side * 244, -28, 506)], 14, 3), 6, BLACK, 8)
        p.box((side * 246, -28, 524.5), (48, 22, 59), 8, RUBBER, steps=2)
        plate(p, (side * 246, -17, 524.5), oblong(37, 47, 8, 3), 3.4, 1, CHROME, BACK, 1, False)


def controls(p):
    """The handlebar: one bent tube with a rubber grip, the bail in front of it that drives the auger, a gear lever, and the cables."""
    side_ = [(-169, 166, 343), (-169, 380, 790), (-216, 490, 930)]
    p.tube(bent([*side_, *[(-x, y, z) for x, y, z in side_[::-1]]], 34, 5), 15.6, STEEL, 14, ref=(0, .902, -.432), caps=False)
    ribs = [(r, 84 + 30 * i + d) for i in range(3) for d, r in ((3, 22), (26, 22), (29, 20.2))]
    half = [(20.2, 82), *ribs, (22, 178), (21.4, 185), (18, 188), (14, 188)]
    p.turn((0, 490, 930), [*[(r, -x) for r, x in half[::-1]], *half], RUBBER, X, 18)
    bail = [(198, 453, 893), (174, 453, 893), (166, 451, 950), (146, 493, 974)]
    p.tube(bent([*bail, *[(-x, y, z) for x, y, z in bail[::-1]]], 26, 3), 8.4, GOLD, 10)
    for side in (-1, 1):
        low, high = toward((0, 214, 447)), toward((side * 47, 110, 140))
        p.turn((side * 169, 214, 443), [(15, -14), (27.4, -14), (27, 3), (22, 9), (15, 10)], RUBBER, low, 16)
        p.turn((side * 202, 457.6, 888.8), [(15, -12), (20.4, -12), (21, -10), (21, 10), (20.4, 12), (15, 12)], BLACK, high, 14)
        cable = [(181, 452, 884), (164, 424, 846), (150, 382, 788), (147, 336, 694), (152, 290, 600), (147, 246, 510), (152, 210, 440)]
        p.tube(curve([(side * x, y, z) for x, y, z in cable], 2), 3.2, BLACK, 6)
        for z in (560, 720):
            p.turn((side * 166, 88 + (z - 180) * .4787, z), [(11, -5), (21, -5), (21, 5), (11, 5)], RUBBER, low, 14)
    # A brace between the tubes carries the gear lever.
    p.tube([(-169, 351, 730), (169, 351, 730)], 9, STEEL, 12, caps=False)
    plate(p, (0, 351, 738), oblong(74, 40, 14, 3), 26, 6, BLACK, turned(x=26), 2)
    p.tube([(12, 356, 746), (15, 372, 782), (16, 376, 800)], [4, 4, 4], CHROME, 8)
    p.ball((16, 378, 806), 11, RED, 12)


def chute(p):
    """A pipe that turns in its ring, with a second one over it that throws the snow aside. It is hollow, and dark inside."""
    def ring(a, r, on=0.0, up=0.0):
        """A hoop around the pipe: straight up to the bend, a degrees round it, then `on` millimetres further."""
        s, c = sin(radians(a)), cos(radians(a))
        x, z = -130 * (1 - c) - on * s, 500 + 130 * s + on * c + up
        return [(x + r * cos(b) * c, -236 + r * sin(b), z + r * cos(b) * s) for b in (tau * k / 34 for k in range(34))]
    p.loft([ring(0, 79, 0, -114), ring(0, 77, 0, -106), ring(0, 72, 0, -50), ring(0, 69, 0, 0), ring(12, 68.4), ring(24, 68)], RED, caps=False)
    p.loft([ring(14, 68), ring(14, 73.4), ring(16, 74.2), ring(29, 72.6), ring(42, 72), ring(55, 72), ring(66, 72.4, 6), ring(66, 75, 50), ring(66, 81, 90),
            ring(66, 84.6, 98), ring(66, 84, 103), ring(66, 80, 105), ring(66, 77, 101)], RED, caps=False)
    p.loft([ring(66, 77.6, 101), ring(66, 70, 50), ring(60, 66), ring(36, 66), ring(20, 66), ring(20, 6)], BLACK, caps=False)
    # A toothed ring at its foot, and the two bolts that the upper half swings on.
    teeth = [(88.6 if k % 4 in (1, 2) else 82, tau * (k + (.12 if k % 2 else -.12)) / 64) for k in range(64)]
    p.loft([[(r * size * cos(a), -236 + r * size * sin(a), z) for r, a in teeth]
            for z, size in ((378, 1), (391, 1), (393, .96), (393, .86))], BLACK, caps=False)
    for side in (-1, 1):
        c, s = cos(radians(40)), sin(radians(40))
        bolt(p, (-130 * (1 - c), -236 + side * 71.6, 500 + 130 * s), 9, CREAM, FRONT if side < 0 else BACK)


def auger(p):
    """Two ribbons of steel, wound in opposite ways, so that they bring the snow to the middle. Their edges are toothed."""
    p.tube([(-252, -318, 155), (252, -318, 155)], 22, RUBBER, 18, caps=False)

    def ribbon(a):
        """How far from the middle the ribbon is, when it has turned this far."""
        return 48 + 194 * a / 494

    for side in (-1, 1):
        rings = []
        for k in range(48):                                               # a tooth is 34 degrees long, and the notch after it 18
            a, r = 52 * (k // 5) + (0, 17, 34, 38.5, 47.5)[k % 5], 94 if k % 5 > 2 else 105
            t, x = radians(a + 20), ribbon(a)
            rings.append([(side * (x + d), -318 + q * sin(t), 155 + q * cos(t))
                          for q, d in ((62, -2.4), (r - 3, -3.6), (r, -1.4), (r, 1.4), (r - 3, 3.6), (62, 2.4))])
        p.loft(rings, STEEL)
        for a in (26, 143, 260, 377, 481):
            t, x = radians(a + 20), side * ribbon(a)
            way, along = Vector((0, sin(t), cos(t))), Vector((side * 22.5, 66 * cos(t), -66 * sin(t)))
            p.tube([Vector((x, -318, 155)) + way * r for r in (18, 68)], 9, STEEL, 8, flat=.24, ref=along, caps=False)
        for x in (62, 236):
            p.turn((side * x, -318, 155), [(20, -11), (28, -11), (28, 11), (20, 11)], STEEL, X, 16)


@draw('snow_thrower')
def snow_thrower(p: Prop):
    """A blower with a little pickup as its engine cover. The wheels, the auger and the chute move, so each is drawn for itself."""
    p.moving = ''
    plough(p)
    truck(p)
    controls(p)
    p.moving = 'chute'
    chute(p)
    p.moving = 'auger'
    auger(p)
    for side, name in ((-1, 'wheel west'), (1, 'wheel east')):
        p.moving = name
        snow_wheel(p, side)
    p.moving = None
