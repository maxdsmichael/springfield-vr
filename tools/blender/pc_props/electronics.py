"""Televisions, the wall phone, the water coolers and microphones."""
from bisect import bisect
from functools import cache
from math import atan2, copysign, cos, hypot, pi, sin, tau

import bmesh
from mathutils import Matrix, Vector

from . import draw
from .kit import Prop, arc, curve, oblong, soft, turned

FRONT = turned(x=90)            # draws on a face that looks at -y: x to the viewer's right, y up, z towards him
EAST = turned(x=90, z=90)       # ... on a face that looks at +x
WEST = turned(x=90, z=-90)      # ... at -x
NORTH = turned(x=90, z=180)     # ... at +y
STEEL = ('#CDD5DA', 'chrome')
INK = ('#202329', 'plastic')
WOOD = ('#94572F', 'mahogany')
CREAM = ('#F1E6CB', 'plastic')
TEAL = ('#2F7F7C', 'plastic')


def move(outline, x, y):
    return [(a + x, b + y) for a, b in outline]


@cache
def squared(power, n):
    """n points of the outline |x|^power + |y|^power = 1. Half of them go by its length and half by its turns: long steps
    beside short ones ripple in the light, and even steps make corners."""
    line = [(cos(a) / r, sin(a) / r) for a in (pi / 2 * i / 2000 for i in range(2001)) for r in [(cos(a) ** power + sin(a) ** power) ** (1 / power)]]
    ways = [atan2(-(c - a), d - b) for (a, b), (c, d) in zip(line, line[1:])]
    long, gone = sum(hypot(c - a, d - b) for (a, b), (c, d) in zip(line, line[1:])), [0]
    for i, ((a, b), (c, d)) in enumerate(zip(line, line[1:])):
        gone.append(gone[-1] + hypot(c - a, d - b) / long + abs(ways[i] - ways[i - 1] if i else 0) / (pi / 2))
    quarter = [line[min(2000, bisect(gone, gone[-1] * 4 * i / n))] for i in range(n // 4)]
    quarter[0] = (1, 0)
    return [q for k in range(4) for q in ([(x, y), (-y, x), (-x, -y), (y, -x)][k] for x, y in quarter)]


def squircle(w, h, power=5, n=72):
    """The outline of a picture tube, w and h from its middle. tv.gd gives its picture the same curve."""
    return [(x * w, y * h) for x, y in squared(power, n)]


def pillow(p, at, turn, levels, paint, power=5, n=72, **how):
    """A body with such an outline. levels: (how far out, half its width, half its height)."""
    p.loft([[Vector(at) + turn @ Vector((x, y, out)) for x, y in squircle(w, h, power, n)] for out, w, h in levels], paint, **how)


def glass(p, at, turn, w, h, deep, slot):
    """The bulged glass of a picture tube. The picture lies flat over it, so every point says where it is in that picture."""
    number = next((i for i, piece in enumerate(p.pieces) if 'tv screen' in piece.ob.name), 0)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new()
    rows = [[bm.verts.new((x * t, y * t, deep * (1 - t ** 4))) for x, y in squircle(w, h)] for t in (1, .94, .87, .78, .66, .5, .28)]
    middle = bm.verts.new((0, 0, deep))
    for j in range(len(rows[0])):
        for a, b in zip(rows, rows[1:]):
            bm.faces.new((a[j - 1], a[j], b[j], b[j - 1]))
        bm.faces.new((rows[-1][j - 1], rows[-1][j], middle))
    for f in bm.faces:
        for c in f.loops:
            c[uv].uv = c.vert.co.x / w / 2 + .5, c.vert.co.y / h / 2 + .5
    p.add(bm, at, turn=turn, faces=lambda f: ('old', slot(p.pieces[number])), piece=number)


def grille(p, at, size, count, paint, turn=turned(), thick=3, r=3, floor=INK):
    """A plate on the surface at `at`, with slots that are really cut over a dark floor. The slots run along x."""
    w, h = size
    step = h / (count + .5)
    slots = [move(oblong(w - step * 1.3, step * .5, step * .25, 2), 0, (i - (count - 1) / 2) * step) for i in range(count)]
    out = turn @ Vector((0, 0, 1))
    p.slab(Vector(at) + out * (thick / 2 - .4), oblong(w, h, r), thick, .6, paint, turn, slots, steps=1)
    p.slab(Vector(at) + out * .3, oblong(w - 1.4, h - 1.4, r - .7), .6, 0, floor, turn)


def fluted(p, at, levels, count, paint, turn=turned(), fine=5):
    """A round body with soft flutes for the fingers. levels: (z, radius). fine: points for each flute."""
    rim = [(1 - .035 * (1 + cos(count * a)), a) for a in (tau * i / count / fine for i in range(count * fine))]
    p.loft([[Vector(at) + turn @ Vector((r * k * cos(a), r * k * sin(a), z)) for k, a in rim] for z, r in levels], paint)


def knob(p, at, r, high, turn, paint, mark):
    """A fluted knob on a round skirt, with a wedge for a pointer that points up."""
    out = turn @ Vector((0, 0, 1))
    p.turn(at, [(0, 0), (r, 0), (r, high * .16), (r * .97, high * .22), (r * .85, high * .3), (0, high * .3)], paint, turn, 40)
    fluted(p, at, [(high * z, r * w) for z, w in ((.25, .93), (.88, .88), (.97, .85), (1, .79), (1, .5))], round(r), paint, turn)
    p.turn(Vector(at) + out * high, [(0, -.5), (r * .5, -.5), (r * .47, .1), (r * .4, .25), (0, .25)], STEEL, turn, 32)
    p.slab(Vector(at) + out * (high + .1), [(r * a, r * b) for a, b in ((-.2, .84), (.2, .84), (.05, .2), (-.05, .2))], 1.1, .3, mark, turn)


def ticks(p, at, r, count, sweep, paint, turn, long=3.0):
    """Marks around a knob, `sweep` degrees to each side of its top."""
    for i in range(count):
        a = -sweep + 2 * sweep * i / (count - 1)
        lie = turn @ turned(z=-a)
        p.box(Vector(at) + lie @ Vector((0, r, 0)), (.9, long if i % 2 == 0 else long * .55, .6), 0, paint, lie)


@draw('portable_tv')
def portable_tv(p: Prop):
    """A small set to carry about: two soft shells, a dark face in a deep lip, and a coat hanger for an aerial."""
    case, rear, dark, wire, red, black, cream = '#A8BAC4', '#7F909A', '#323840', '#687078', '#D94438', '#262A30', '#F2EFE6'
    p.moving = ''
    # The front shell ends in a thick lip around the face. The back cover meets it in a groove.
    pillow(p, (0, 0, 154.5), EAST, soft([(-108, 90, 60), (-108, 172, 130), (-26, 183, 141.5), (-26, 180.5, 139), (-23, 180.5, 139),
                                         (-23, 184, 142), (149, 184, 142), (149, 171, 129), (139, 171, 129)],
                                        [0, 34, 0, 0, 0, 0, 6, 4, 0], 4), case, 6, 88)
    p.stack((11, 0, 0), [(9, 224, 336, 22), (54, 224, 336, 22)], dark, 4, steps=8)
    for x in (-75, 95):
        for y in (-135, 135):
            p.turn((x, y, 0), [(0, 0), (16, 0), (19, 1.2), (20.4, 3.4), (21, 6.4), (21, 12)], black, n=32)

    # The face, the soft ring around the glass, and the speaker.
    p.slab((141, 0, 154.5), squircle(170.5, 128.5, 6, 88), 4, .8, dark, EAST, steps=1, holes=(
        move(squircle(112, 100, n=32), -35, -5.5), move(oblong(66, 24, 6), 131, -69.5), *(move(oblong(20, 20, 10, 8), y, -92.5) for y in (113.5, 148.5))))
    p.slab((138.8, 0, 154.5), squircle(168, 126, 6, 64), .8, 0, INK, EAST)
    at = (0, -35, 149)
    pillow(p, at, EAST, soft([(142, 107, 93.5), (150.5, 114, 101), (150.5, 121, 109), (142, 128, 117)], [0, 4, 4, 0], 2), dark, n=88, closed=True)
    pillow(p, at, EAST, [(149.4, 119, 106.6), (151.1, 118, 105.6), (151, 116.2, 103.6), (149.4, 115.2, 102.6)], STEEL, n=88, closed=True)
    glass(p, (137, -35, 149), EAST, 117, 105, 14, lambda piece: piece.find('#46525A')[0])
    grille(p, (139.4, 131, 85), (65, 23), 4, black, EAST, 3)

    for name, z, r in (('knob top', 218, 18), ('knob bottom', 162, 18), ('knob volume', 112, 13)):
        p.moving = ''
        ticks(p, (143.1, 131, z), r + 4.5, 13 if r > 14 else 9, 140 if r > 14 else 100, cream, EAST)
        p.moving = name
        knob(p, (143, 131, z), r, 12, EAST, black, cream)
    for name, y, paint in (('button left', 113.5, red), ('button right', 148.5, black)):
        p.moving = ''
        p.turn((143, y, 62), [(12.6, -.4), (12.2, 1), (11, 1.6), (9.9, 1), (9.6, -3)], STEEL, EAST, 32)
        p.moving = name
        p.turn((139, y, 62), soft([(0, 0), (8.4, 0), (8.4, 11.4), (6.4, 11.4), (0, 10.4)], [0, 0, 1.6, .6, 0], 2), paint, EAST, 24)
    p.moving = ''

    # A strap to carry it by, over a dark dish for the fingers.
    p.slab((0, 0, 297), oblong(46, 104, 14), 4, 1.4, rear, holes=(oblong(36, 94, 10),))
    p.slab((0, 0, 296.7), oblong(37, 95, 10), 1, 0, dark)
    p.slab((0, 0, 0), soft([(-68, 297), (-55, 313.5), (55, 313.5), (68, 297), (60, 297), (51, 307), (-51, 307), (-60, 297)],
                           [0, 9, 9, 0, 0, 5, 5, 0]), 19, 2.2, rear, EAST)
    for y in (-63, 63):
        p.turn((-13, y, 299), [(0, 0), (6, 0), (7, 1), (7, 25), (6, 26), (0, 26)], dark, turned(y=90))

    # The back: warm air leaves through the slots, the cable has its own sleeve.
    grille(p, (-62, 22, 294.6), (46, 176), 14, rear, turned(y=-2), 3.4, 6)
    pillow(p, (0, -15, 150), WEST, soft([(158, 60, 55), (158, 95, 90), (84, 102, 97), (84, 60, 55)], [0, 16, 0, 0], 4), rear, 5, 56)
    grille(p, (-158, -15, 158), (120, 112), 10, rear, WEST @ turned(z=90), 4, 8)
    for y in (-88, 58):
        for z in (78, 222):
            p.screw((-157.5, y, z), 4, STEEL, WEST)
    p.turn((-102, 132, 88), soft([(0, 0), (13, 0), (13, 5), (7, 8), (5.5, 37), (0, 37)], 1.5, 2), black, WEST)

    # The aerial broke off long ago. A coat hanger does the job, twisted in its socket.
    p.stack((-66, -132, 0), [(226, 68, 33, 10), (321, 68, 33, 10)], rear, 3)
    p.turn((-81, -132, 319), soft([(0, 0), (16, 0), (16, 5), (13.5, 8), (11, 8), (9, 2), (0, 1)], 1.4, 2), dark)
    p.moving = 'antenna'
    path = [(-82, -132, 318), (-82, -132, 365), (-76, -162, 405), (-88, -195, 452), (-80, -148, 495), (-72, -172, 542),
            (-82, -130, 578), (-84, -110, 603), (-84, -122, 617), (-84, -140, 607)]
    p.tube(soft(path, 14, 4), 2.6, wire, 8)
    p.tube([(-82 + 4 * cos(i * .9), -132 + 4 * sin(i * .9), 324 + i * .75) for i in range(40)], 1.7, wire, 6)
    p.ball((-82, -132, 317), 7.5, wire)
    p.ball(path[-1], 4, wire)


def rod_aerial(p, foot, knuckle, tip):
    """A telescopic rod: a stout foot, a knuckle to lean it with, and two thinner lengths that slide into each other."""
    foot, knuckle, tip = Vector(foot), Vector(knuckle), Vector(tip)
    sleeve = knuckle.lerp(tip, .45)
    for a, b, r in ((foot, knuckle, 5.6), (knuckle, sleeve, 4.6), (sleeve, tip, 3.4)):
        p.tube([a, b], r, STEEL, 12)
    p.ball(knuckle, 8.5, STEEL, 14)
    p.ball(tip, 10.5, STEEL, 14)


def bent_aerial(p, line, sleeve):
    """An aerial of the TV room's set: a thick wire with round bends, a sleeve on one of its lengths, and a ball with a
    collar at its end.
    The hand feels the wire of the light model (Hinge.as_wire), so the line goes through the same bends as that one. Its faces
    are not too small: Godot's test of a line against a triangle, which the room's test uses, misses the tiniest ones."""
    dark, trim, line = '#28135D', ('#655A96', 'chrome'), [Vector(q) for q in line]
    at = line[sleeve]
    lie = Vector((0, 0, 1)).rotation_difference(line[sleeve + 1] - at).to_matrix()
    p.turn(at, [(0, 8), (9.8, 8), (9.8, 17), (9.5, 24), (9, 33), (8.8, 37), (8.2, 38.6), (5, 39), (0, 39)], dark, lie, 28)
    p.turn(at, [(8.7, 22.6), (10.3, 22.8), (11, 24), (10.3, 25.2), (8.6, 25.4)], trim, lie, 28)
    way = soft(line, 30, 3)
    p.tube(way, [8 - .9 * k / (len(way) - 1) for k in range(len(way))], dark, 12)
    lie = Vector((0, 0, 1)).rotation_difference(line[-3] - line[-2]).to_matrix()
    p.turn(line[-2], [(0, 4), (15, 4), (14, 14), (11, 28), (9.6, 38), (0, 40)], dark, lie, 20)
    p.ball(line[-1], 21.6, dark, 24)


@draw('tv-room/moving tv antenna south')
def south_aerial(p: Prop):
    """It turns on an axle through the middle of its round joint, with a nut on each side. A cup covers the joint."""
    joint, dark, trim = Vector((28.4, 151.5, -184)), '#28135D', ('#655A96', 'chrome')
    p.turn(joint, [(23.6, -1), (26.2, 2.4), (24.8, 6), (20.4, 10.6), (13, 14.6), (0, 16.6)], dark, n=36)
    for side in (-1, 1):
        p.turn(joint, [(0, 18), (5, 18), (5, 35), (8, 36.4), (8, 44.8), (5, 47.8), (0, 47.8)], [trim] * 2 + [dark] * 4, turned(y=90 * side), 18)
    bent_aerial(p, [joint, (21, 138, -164), (20.6, 124.5, -101), (13.7, 98.8, -46.7), (-13.7, 8.4, -18), (-20.6, -17.3, 11.5),
                    (-20.3, -28.7, 101.4), (-29, -60.3, 130.4), (-56.5, -150, 154), (-60, -157, 163)], 1)


@draw('tv-room/moving tv antenna north')
def north_aerial(p: Prop):
    bent_aerial(p, [(-91, -205, -173), (-67.3, -186, -137.4), (-57.2, -154.3, -114), (-50, -67.2, -96.8), (-40, -35.6, -73.5), (-21.8, -19, -37.3),
                    (-.7, -8.2, 3.5), (9.5, 23.3, 27), (9.7, 123.7, 42.2), (22.2, 154.8, 70.3), (61.2, 176.8, 146.2), (70.5, 185, 153.5)], 0)


@draw('rumpus-room/tv')
def wooden_television(p: Prop):
    """A set of our own design: one bent board for a cabinet, peg legs, a cream face with a teal panel for the dials, and on
    top a converter with two rod aerials. Glass, knobs, keys, readouts and aerial joints are where tv.gd wants them."""
    p.moving = ''
    p.stack((0, 0, 257.5), [(-72, 600, 391, 54), (172, 600, 391, 54), (172, 572, 363, 41), (160, 572, 363, 41)], WOOD, 4, FRONT, 8)
    p.slab((0, -162, 257.5), oblong(573, 364, 41), 4, .8, CREAM, FRONT, (move(squircle(200, 140), -38.5, 0),), 1, 3)
    for x in (-1, 1):
        for y in (-128, 60):
            p.tube([(236 * x, y, 60), (252 * x, y * 1.06, 12)], [15, 9.5], WOOD, 16)
            p.tube([(251 * x, y * 1.056, 16), (255.5 * x, y * 1.075, 2)], [10.6, 8.6], STEEL, 16)

    # The picture tube in its dark mask. The mask also hides the flat rims that tv.gd draws for the light model. It is dull,
    # as the teal fronts are: shiny plastic is a little wavy, and the lamps of this room make ripples of that.
    at, teal = (-38.5, 0, 257.5), (TEAL[0], 'dull_plastic')
    pillow(p, at, FRONT, soft([(162, 186, 126), (177, 195, 135), (177, 206, 146), (162, 220, 160)], [0, 5, 5, 0], 2),
           (INK[0], 'dull_plastic'), n=88, closed=True)
    pillow(p, at, FRONT, [(175.6, 203.5, 143.5), (177.6, 202.4, 142.4), (177.6, 199.8, 139.8), (175.6, 198.6, 138.6)], STEEL, n=88, closed=True)
    glass(p, (-38.5, -155, 257.5), FRONT, 202.5, 142.5, 26, lambda piece: 0)

    # The panel: two dials with bar knobs, and the speaker behind long slots.
    p.slab((0, -166.5, 257.5), move(oblong(91, 331, 18), 236.5, 0), 5, 1.2, teal, FRONT,
           [move(oblong(5.6, 124, 2.8, 3), 200.5 + 12 * i, -92.5) for i in range(7)], 1, 1.6)
    p.slab((236.5, -164.6, 165), oblong(84, 130, 4), 1.4, 0, INK, FRONT)
    for name, z in (('knob top', 371), ('knob bottom', 292.5)):
        p.moving, at = '', (236.5, -169, z)
        p.turn(at, [(0, 0), (39.2, 0), (38.6, 2.6), (37, 2.6), (36.4, 1.6), (0, 1.6)], [INK, STEEL, STEEL, STEEL, INK], FRONT, 50)
        ticks(p, (236.5, -170.8, z), 34, 13, 140, CREAM, FRONT, 4)
        p.moving = name
        fluted(p, at, ((1.8, 31.6), (11, 30.6), (13.4, 29), (14, 26.4), (14, 25)), 20, CREAM, FRONT)
        p.stack(at, [(10, 16, 55, 7), (34, 12, 50, 5.6)], CREAM, 2.4, FRONT)
        p.box((236.5, -203, z + 12), (4.4, 1.2, 20), .5, INK)
        p.box((236.5, -182.9, z + 27.6), (4.4, 1.2, 4), .5, INK)
    p.moving = ''

    # The back: a moulded cover with the neck of the tube in the middle, slots and screws.
    p.stack((0, 0, 257.5), [(60, 586, 377, 48), (96, 574, 365, 52), (121, 500, 290, 60)], CREAM, 9, NORTH, 8)
    p.stack((-43.5, 0, 258.5), [(112, 222, 208, 50), (150, 200, 186, 48), (158, 136, 126, 40), (203, 124, 114, 38)], CREAM, 7, NORTH, 6)
    grille(p, (160, 121, 257.5), (140, 170), 9, CREAM, NORTH, 4, 9)
    p.slab((-164, 122, 384), oblong(96, 38, 9), 5, 1.4, INK, NORTH)
    for x in (-222, 222):
        for z in (142, 372):
            p.screw((x, 121, z), 5, STEEL, NORTH)

    # The converter. Its window and the block below it carry the readouts, so it stands at the same small angle as before.
    p.stand((-121.3, -110.5, 499.2), turned(z=-4.41))
    p.stack((86, 0, -14.7), [(-202, 329, 57, 13), (-1, 333, 61, 14)], CREAM, 5, FRONT)
    p.slab((86, -2.5, -14.7), oblong(333, 61, 14, 6), 7, 2, teal, FRONT,
           (move(oblong(134, 21, 4), -86, 14.7), move(oblong(39, 30, 9, 6), 51.8, 0), move(oblong(39, 30, 9, 6), 108, 0)), 2, 2)
    p.slab((86, 1.4, -14.7), oblong(327, 55, 11, 3), 1.8, 0, INK, FRONT)
    p.stack((0, 0, -27.8), [(3, 134, 22, 4), (11.6, 131, 21, 4)], INK, 1.2, FRONT)
    grille(p, (207, 100, 15.8), (130, 60), 6, TEAL, turned(z=90), 3, 7)
    for name, x in (('button left', 137.8), ('button right', 194)):
        p.moving = name
        p.stack((x, 0, -14.7), [(4, 34, 25, 7), (23.2, 31, 22, 7)], CREAM, 2.6, FRONT)
    p.stand()

    # The foot of the aerials: a weighted disc, one large joint and one small one.
    p.moving = ''
    p.turn((-27.5, -15.5, 0), soft([(0, 514), (72, 514), (74, 519), (74, 527), (46, 538), (30, 546), (0, 546)], [0, 0, 0, 3, 14, 3, 0], 2), INK, n=60)
    p.tube([(-27.5 + 74.4 * cos(a), -15.5 + 74.4 * sin(a), 522) for a in (tau * i / 56 for i in range(56))], 1.8, STEEL, 5, closed=True)
    p.turn((-20, -14, 0), [(27.5, 544), (27.5, 548), (26, 549.5), (24, 549.5), (23, 546)], STEEL, n=48)
    p.turn((20, -27, 0), [(0, 530), (18, 530), (15.5, 550), (14, 554), (12.6, 554), (12, 550), (0, 550)], INK)
    p.moving = 'antenna south'
    p.turn((-20, -14, 545), [(0, 4)] + arc((0, 0), 24, 9.6, 90, 8), TEAL, n=32)
    rod_aerial(p, (-30, -13, 561), (-90, 2, 660), (-252, 44, 794))
    p.moving = 'antenna north'
    p.turn((20, -27, 560), [(0, -6.5)] + arc((0, 0), 12.5, -31, 90, 8), TEAL)
    rod_aerial(p, (26, -29, 565), (112, -64, 630), (253, -123, 763))
    p.moving = ''

    # Two leads from the converter to the set, and the flat one of the aerials.
    for x in (-70, -106):
        p.tube(curve([(x, 88, 486), (x - 4, 120, 486), (x - 22, 164, 462), (x - 52, 176, 424), (x - 72, 158, 388), (x - 76, 124, 384)], 3), 4, INK, 8)
        p.turn((x, 84, 486), [(0, 0), (8, 0), (8, 15), (5, 26), (0, 26)], TEAL, NORTH, 14)
        p.turn((x - 76, 122, 384), [(0, 0), (9, 0), (9, 15), (5, 26), (0, 26)], TEAL, NORTH, 14)
    p.tube(curve([(-22, 50, 523), (-19, 74, 524), (-15, 102, 516), (-13, 118, 500), (-13, 112, 487), (-13, 100, 486)], 3), 3, INK, 8)
    p.turn((-13, 82, 486), [(0, 0), (8, 0), (8, 15), (4, 24), (0, 24)], TEAL, NORTH, 14)


@draw('wall_phone')
def wall_phone(p: Prop):
    """A kitchen phone: a soft housing on its wall plate, twelve real keys, and a handset that hangs on a curled hook.
    phone.gd draws the curled cord itself, from the sleeve under the housing to the one on the handset."""
    pink, plum, chrome, blue = '#DF86B8', '#6B3652', '#C8CED4', '#8FB8D8'
    p.moving = ''
    p.slab((-23, 43, 116), squircle(43, 101, 5, 48), 4, 0, plum, FRONT)
    pillow(p, (-23, 0, 116), FRONT, soft([(-41, 20, 60), (-41, 46.4, 104.4), (-24, 47, 105), (-24, 45.8, 103.8), (-22, 45.8, 103.8), (-22, 47, 105),
                                          (6, 47, 105), (20, 39, 97), (20, 20, 50)], [0, 1.5, 0, 0, 0, 0, 9, 9, 0], 3), pink, n=72)
    grille(p, (-23, -19.8, 33), (58, 21), 4, pink, FRONT, 2.6, 7, plum)
    p.slab((-23, -18.5, 175), oblong(77, 17, 8.4), 8, 1.6, chrome, FRONT)
    p.slab((-23, -22.3, 175), oblong(64, 9, 4.4), 1, .3, CREAM, FRONT)

    # The script hangs a flat picture of a keypad just in front of the blue plate. It shows between the keys, and each key
    # is large enough to hide the printed one behind it.
    p.slab((-22.5, -18, 101.5), oblong(84, 104, 11), 14, 2.6, pink, FRONT)
    p.moving = 'phone keypad'
    p.slab((-22.5, -23, 101.5), oblong(75, 95, 3), 10, .8, blue, FRONT)
    p.moving = ''
    for i, sign in enumerate('123456789*0#'):
        x, z = -46.5 + 24 * (i % 3), 135.4 - 22.8 * (i // 3)
        p.loft([[(x + a, -out, z + b) for a, b in oblong(19.6 - less, 18.8 - less, 6 - less / 4, 6)]
                for out, less in ((26, 0), (28.3, .2), (29.3, .8), (30.6, 3), (31, 5))], CREAM)
        p.text((x, -30.95, z), sign, 4.6 if sign == '*' else 8.4, .4, plum, FRONT, .025)

    # The hook carries the ear cup from below.
    p.turn((21, 4, 177), [(0, 0), (12, 0), (12, 4.4), (10.6, 6), (0, 6)], chrome, turned(y=90))
    p.tube(curve([(24, 4, 177), (37, 4, 177), (49, 1.5, 179), (56, -2.5, 186), (57, -5, 195)], 5), 5, chrome, 12)
    p.ball((57, -5, 196), 6, chrome)
    p.turn((-7, -3.75, 0), [(0, 1.6), (5.6, 1.6), (6.6, 2.6), (8.6, 11), (8.6, 18), (0, 18)], plum)

    # The handset is one sweep: a round cup turns its back into the grip, and the grip into the other cup.
    p.moving = 'handset'
    def ring(y, z, way, wide, deep):
        down = Vector((0, -sin(way), -cos(way)))
        return [Vector((50 + wide * cos(a), y, z)) + down * deep * sin(a) for a in (tau * i / 28 for i in range(28))]
    half = [ring(y, 27, 0, r, r) for y, r in ((-3.2, 18), (-4, 18.8), (-6, 19.2), (-15, 19.2))]
    for k in range(1, 10):
        way, s = tau / 4 * k / 9, k / 9
        wide, deep = (19.2 + (end - 19.2) * s * s * (3 - 2 * s) for end in (13, 11.6))
        half.append(ring(-15 - sin(way) * (5 + deep), 51 - cos(way) * (5 + deep), way, wide, deep))
    half += [ring(-32.4, 82, tau / 4, 12.6, 11.4), ring(-32.8, 112, tau / 4, 12.4, 11.3)]
    p.loft(half + [[Vector((q.x, q.y, 250 - q.z)) for q in row] for row in reversed(half)], pink)
    for z in (27, 223):
        holes = [oblong(3.8, 3.8, 1.9, 2)] + [move(oblong(3.8, 3.8, 1.9, 2), 9 * cos(a), 9 * sin(a)) for a in (tau * i / 6 for i in range(6))]
        p.slab((50, -1.5, z), oblong(34.4, 34.4, 17.2, 8), 3, .9, pink, NORTH, holes, 1)
        p.slab((50, -2.2, z), oblong(33, 33, 16.5, 6), 1, 0, (plum, 'plastic'), NORTH)      # a piece with one paint takes no other old one
    p.turn((50, -24, 3), [(0, 0), (4.4, 0), (5, 1), (6.4, 9), (0, 9)], (plum, 'plastic'))


def cabinet(p, half, side, r, paint):
    """A cabinet with the same outline all the way across. side: its (y, z) points, seen from +x. Every edge is rounded to r,
    with a narrow flat ring inside it, so that the large plain sides stay flat under the light."""
    points, n, out = [Vector(q) for q in side], len(side), []
    for i, q in enumerate(points):
        a, b = (q - points[i - 1]).normalized(), (points[(i + 1) % n] - q).normalized()
        middle = (a + b).normalized()
        out.append(Vector((middle.y, -middle.x)) / max(.4, middle.dot(a)))
    edge = [(0, r + 3)] + [(r - r * cos(a), r - r * sin(a)) for a in (tau / 12 * k for k in range(4))]
    rings = [(-half + x, inset) for x, inset in edge] + [(half - x, inset) for x, inset in reversed(edge)]
    p.loft([[(x, *(q - way * inset)) for q, way in zip(points, out)] for x, inset in rings], paint)


def drop(w, h, n=40):
    """The outline of a drop of water with its tip up, w and h from its middle."""
    wide = [sin(tau * i / n) * abs(sin(tau * i / n / 2)) ** 1.6 for i in range(n)]
    return [(-w * x / max(wide), h * cos(tau * i / n)) for i, x in enumerate(wide)]


def emblem(p, at, outline, high, paint, turn):
    """A raised, softly domed badge."""
    p.loft([[Vector(at) + turn @ Vector((x * k, y * k, z * high)) for x, y in outline]
            for k, z in ((1, -.2), (1, .3), (.95, .66), (.82, .88), (.5, 1))], paint, caps=True)


def door(p, y, z, w, h, frame, panel, vents=()):
    """The door of a cooler: a raised frame around a panel that lies a little deeper. vents: outlines of slots cut into it."""
    p.slab((0, y + 4, z), oblong(w, h, 18), 8, 2.6, frame, FRONT, (oblong(w - 24, h - 24, 10),))
    p.slab((0, y + 6, z), oblong(w - 22, h - 22, 10), 6, 0, panel, FRONT, vents)
    if vents:
        p.slab((0, y + 6.5, z), oblong(w - 24, h - 24, 10), 3, 0, INK, FRONT)


def funnel(p, z, high, r, lip, mouth, floor, paint, dark):
    """The collar that the bottle stands in: a round shoulder outside, a cone inside, and a dark floor `floor` above z."""
    side = soft([(0, 0), (r, 0), (r, high * .3), (lip + 9, high * .5), (lip + 6, high), (lip - 6, high), (mouth, floor), (0, floor)],
                [0, 2, 5, 6, 4, 4, 0, 0], 3)
    p.turn((0, 0, z), side, [paint] * (len(side) - 2) + [dark], n=64)


@draw('water_cooler')
def water_cooler(p: Prop):
    """The office cooler: a pressed cabinet with an alcove, two lever taps over a drip tray, a tube of paper cups, and a
    ribbed bottle that is half empty."""
    shell, teal, dark, water, air, white, red, blue = '#EDE4CF', '#7FA9B5', '#3A3548', '#4FA3D1', '#BFE2EE', '#FBF6E8', '#D2453F', '#3576B8'
    cabinet(p, 160, soft([(-165, 42), (165, 42), (165, 970), (-150, 970), (-150, 850), (-30, 850), (-30, 655), (-165, 655)],
                         [13, 13, 18, 34, 26, 30, 30, 20], 5), 9, shell)
    p.stack((0, 1.5, 0), [(6, 284, 287, 14), (50, 284, 287, 14)], dark, 3)
    for x in (-112, 112):
        for y in (-112, 115):
            p.turn((x, y, 0), [(0, 0), (15, 0), (17, 2), (17, 10), (0, 10)], dark, n=18)
    for side, turn in ((-1, WEST), (1, EAST)):
        grille(p, (160 * side, 62, 190), (130, 112), 7, shell, turn, 3.4, 8, dark)

    door(p, -172, 347.5, 240, 495, shell, teal)
    emblem(p, (0, -168.6, 372), drop(52, 84), 6, shell, FRONT)
    p.slab((0, -170, 552), oblong(74, 34, 14), 4, 1.4, dark, FRONT)
    p.stack((0, 0, 552), [(168, 44, 14, 6), (182, 46, 15, 6)], shell, 2.4, FRONT)

    # A coloured band across the head, with a lamp above each tap.
    p.slab((0, -150, 912), oblong(262, 44, 21), 5, 1.6, teal, FRONT)
    grille(p, (0, -98, 655), (212, 107), 8, dark, turned(), 9, 14)
    for x, paint in ((-55, blue), (55, red)):
        p.turn((x, -152, 912), soft([(0, 0), (11, 0), (11, 2.6), (8.4, 2.6), (8, 1.6), (0, 1.6)], .6, 2), shell, FRONT, 24)
        p.ball((x, -153, 912), (7.6, 4, 7.6), paint)
        p.turn((x, -28, 798), soft([(0, 0), (19, 0), (19, 5), (11, 9), (10.5, 62), (0, 62)], [0, 0, 3, 5, 0, 0], 3), white, FRONT)
        p.turn((x, -92, 0), soft([(0, 775), (7, 775), (7.6, 759), (10, 759), (11, 776), (14.6, 786), (14.6, 806), (11, 812), (0, 812)],
                                 [0, 0, 1, 1, 6, 5, 3, 2, 0], 3), white)
        p.turn((x, -92, 0), [(0, 808), (9.6, 808), (9.6, 818), (0, 818)], shell)
        p.slab((x, 0, 0), soft([(-76, 816), (-74, 830), (-84, 837), (-114, 828), (-117, 819), (-104, 815)], [4, 4, 6, 3, 3, 8], 3), 34, 3.4, paint, EAST)

    # The bottle, neck down. Its paint is solid, so the water line, the ribs and a few bubbles show what is inside.
    funnel(p, 965, 32, 97, 76, 64, 12, teal, dark)
    wet = soft([(0, 984), (56, 984), (60, 1004), (100, 1026), (138, 1062), (138, 1118), (131, 1128), (131, 1140), (138, 1150), (138, 1180), (131, 1190), (131, 1202),
                (138, 1212), (138, 1243)], [0, 0, 10, 40, 40, 5, 4, 4, 5, 5, 4, 4, 5, 0], 3)
    p.turn((0, 0, 0), wet, water, n=64)
    p.turn((0, 0, 0), soft([(138, 1243), (138, 1262), (131, 1272), (131, 1284), (138, 1294), (138, 1395), (96, 1395), (88, 1388), (0, 1388)],
                           [0, 5, 4, 4, 5, 26, 5, 5, 0], 4), air, n=64)
    p.turn((0, 0, 1243), [(137, -2.6), (139.2, -1.4), (139.6, 0), (139.2, 1.4), (137, 2.6)], white, n=64)
    for a, z, r in ((-62, 1228, 9), (-71, 1220, 5.5), (-57, 1168, 7), (-64, 1160, 4), (-118, 1226, 7.5), (-111, 1222, 4.5), (-125, 1106, 6)):
        lie = turned(z=a)
        p.ball(lie @ Vector((137.6, 0, z)), (1.8, r, r), air, 14, lie)

    # Paper cups in their tube. The slit shows how many are left.
    p.slab((167, 30, 770), oblong(52, 150, 12), 16, 3, dark, EAST)
    at = (204, 30, 0)
    slit = [turned(z=a) @ Vector((42, 0, 0)) for a in range(-52, 233, 9)]
    p.sheet([[Vector(at) + q + Vector((0, 0, z)) for q in slit] for z in (668, 780, 893)], teal, 3)
    p.turn(at, soft([(0, 888), (44, 888), (44, 898), (30, 913), (0, 916)], [0, 1.4, 9, 14, 0], 4), teal)
    p.turn(at, soft([(38, 672), (38, 656), (44.6, 656), (44.6, 674), (42, 676), (38, 672)], 1.4, 2), teal)
    rims = [(0, 884), (33, 884)] + [q for i in range(17) for q in ((33, 880 - 13 * i), (36, 878 - 13 * i), (36, 875 - 13 * i), (32, 872 - 13 * i))]
    p.turn(at, [(0, 664), *rims[::-1]], white, n=28)
    p.turn(at, soft([(0, 580), (21, 580), (21.6, 575), (23.4, 575), (34.4, 655), (36.8, 656), (36.8, 660), (33, 661), (31, 656), (0, 656)],
                    [0, .5, .5, 1, 1, 1.6, 1.6, 1, 1, 0], 2), white)


@draw('shelter_cooler')
def shelter_cooler(p: Prop):
    """The big cooler of the shelter: two broad push pads over a full-width tray, and a jug that a hand can lift out.
    The jug is one closed skin, because its shader draws the water inside it."""
    shell, sea, ink, white = '#F4E9CF', '#75ACB6', '#344558', ('#FBF6E8', 'plastic')
    p.moving = ''
    cabinet(p, 190, soft([(-190, 46), (200, 46), (200, 1069), (-157, 1069), (-157, 949), (-29, 949), (-29, 681), (-190, 681)],
                         [14, 14, 20, 32, 22, 34, 30, 18], 5), 10, shell)
    p.stack((0, 2.5, 0), [(6, 344, 333, 16), (54, 344, 333, 16)], ink, 3)
    for x in (-138, 138):
        for y in (-128, 132):
            p.turn((x, y, 0), [(0, 0), (17, 0), (19, 2), (19, 10), (0, 10)], ink, n=18)
    for side, turn in ((-1, WEST), (1, EAST)):
        grille(p, (190 * side, 90, 200), (160, 130), 7, shell, turn, 3.4, 9, ink)

    door(p, -196, 357.5, 296, 533, shell, sea, [move(oblong(214, 9, 4.5), 0, -226.5 + 26 * i) for i in range(4)])
    p.stack((0, 0, 388), [(190, 226, 296, 24), (197, 220, 290, 21)], sea, 2.4, FRONT)
    p.slab((0, -194, 580), oblong(110, 36, 16), 4, 1.4, ink, FRONT)
    p.stack((0, 0, 580), [(192, 74, 15, 7), (200, 78, 16, 7)], shell, 2.2, FRONT)

    # The tray is as wide as the cabinet. The grid is level with its rim, because cups stand on it.
    p.slab((0, -116, 690), oblong(360, 168, 20), 21, 4, sea, holes=(oblong(332, 140, 10),))
    grille(p, (0, -116, 690.5), (327, 135), 9, ink, turned(), 9, 9)

    # Each pad rocks in its own frame: blue for cold, red for warm.
    for name, x, colour in (('cold', -88, ('#328DE5', 'plastic')), ('warm', 88, ('#DE493F', 'plastic'))):
        p.moving = ''
        p.slab((x, -158, 1009), oblong(126, 103, 22), 12, 3, ink, FRONT, (oblong(103, 81, 17),))
        p.slab((x, -156.5, 1009), oblong(110, 88, 18), 3, 0, ('#202329', 'plastic'), FRONT)
        p.turn((x, -134, 0), soft([(0, 935), (24, 935), (26, 940), (26, 952), (0, 952)], [0, 1.4, 2, 0, 0], 2), sea)
        p.moving = name + ' button'
        p.stack((x, 0, 1009), [(162, 98, 76, 15), (189, 95, 73, 15)], white, 4.4, FRONT)
        p.stack((x, 0, 1009), [(184, 80, 58, 11), (192, 78, 56, 11)], colour, 2.4, FRONT)
        emblem(p, (x, -191.8, 1007), drop(11, 17, 28), 2.6, white, FRONT)
        p.moving = name + ' nozzle'
        p.turn((x, -134, 0), soft([(0, 928), (22, 928), (24, 931), (24, 938), (0, 938)], [0, 1.4, 1.4, .8, 0], 2), ink)
        p.turn((x, -134, 0), soft([(0, 912), (10, 912), (10.4, 899), (13, 899), (15.4, 920), (15.4, 930), (0, 930)],
                                  [0, 0, 1.2, 1.2, 8, 0, 0], 3), white)

    p.moving = ''
    p.turn((0, 0, 0), soft([(0, 1060), (121, 1060), (121, 1074), (0, 1074)], [0, 0, 1.6, 0], 2), ink, n=64)
    funnel(p, 1073, 30, 116, 82, 63, 17, sea, ink)
    p.turn((0, 0, 1088), soft([(0, 0), (13, 0), (9, 5), (8, 13), (4, 17), (0, 17)], [0, 1, 4, 3, 2, 0], 3), white)
    p.moving = 'cooler jug'
    p.turn((0, 0, 0), soft([(0, 1091), (47, 1091), (49, 1090), (55, 1092), (55, 1109), (98, 1125), (143, 1150), (143, 1211), (151, 1217), (151, 1231), (143, 1237),
                            (143, 1294), (146, 1297), (146, 1305), (143, 1308), (143, 1382), (151, 1388), (151, 1402), (143, 1408), (143, 1500), (106, 1500),
                            (97, 1492), (0, 1492)],
                           [0, 0, 1, 2, 10, 34, 34, 3, 5, 5, 3, 1, 2, 2, 1, 3, 5, 5, 3, 24, 5, 5, 0], 3), '#6EB7E6', n=72)


@draw('school/microphone')
def office_microphone(p: Prop):
    """A school PA microphone. The entire desk stand lifts with it, including its heavy foot."""
    # The room stretched a unit wall_box to make the foot, then joined the stem and head to it.
    # Draw all three in real millimetres, with the same origin and the same outside dimensions.
    p.stand(turn=Matrix.Diagonal([span / mm for span, mm in zip(p.size, (90, 90, 279))]))
    enamel = ('#255465', 'enamel')
    nickel = ('#CADADD', 'painted_metal')
    black = ('#202130', 'rubber')
    red = ('#DB4139', 'enamel')
    gold = ('#FFBE44', 'brass')

    # Rubber sole, enamel over the casting and a little strip of bright metal round the edge.
    p.stack((0, 0, 0), [(0, 86, 86, 22), (4, 86, 86, 22)], black, 1.3, steps=5)
    p.stack((0, 0, 0), [(3, 88, 88, 23), (9, 88, 88, 23), (17, 80, 80, 27), (21, 62, 62, 25)],
            enamel, 2.8, steps=5)
    p.slab((0, 0, 7), oblong(90, 90, 24, 5), 2.1, .45, nickel)
    for side in (-1, 1):
        p.screw((side * 25, 0, 21), 2.4, STEEL)
    # A flared socket, gently tapered handle and a broad red talk key on the clerk's side.
    p.turn((0, 0, 0), soft([(0, 20), (19, 20), (19, 24), (14, 29), (12, 41), (11.5, 42), (0, 42)], 1, 2), nickel, n=24)
    p.turn((0, 0, 0), [(0, 39), (11.5, 39), (11.5, 46), (10.5, 69), (10, 144), (10.5, 173),
                       (11.5, 182), (11.5, 188), (0, 188)], enamel, n=24)
    for z in (43, 179):
        p.turn((0, 0, z), [(11, -1.6), (11.8, -1.3), (12, -.9), (12, .9), (11.8, 1.3), (11, 1.6)], gold, n=24)
    p.slab((0, 9.1, 152), oblong(13, 33, 6), 4.5, 1, black, NORTH)
    p.slab((0, 11.3, 152), oblong(9, 26, 4), 4, 1.2, red, NORTH)
    for z in (149, 152, 155):
        p.box((0, 13.4, z), (6, .8, 1), .35, red)
    p.turn((0, 0, 0), soft([(0, 183), (12.5, 183), (12.5, 188), (9, 193), (9, 200), (0, 200)], 1, 2), nickel, n=24)

    # One bent strap, with pivot washers on the outside and a little daylight under the grille.
    strap = [(-30, 239), *arc((-14, 214), 16, 180, 270), *arc((14, 214), 16, 270, 360),
             (30, 239), (25.5, 239), *arc((14, 214), 11.5, 360, 270), *arc((-14, 214), 11.5, 270, 180), (-25.5, 239)]
    p.slab((0, 0, 0), strap, 12, 1, enamel, FRONT)
    for side, turn in ((1, EAST), (-1, WEST)):
        p.turn((side * 24, 0, 238), [(0, 0), (7, 0), (8, 1), (8, 6), (7, 7), (0, 7)], enamel, turn, 24)
        p.screw((side * 31, 0, 238), 5, STEEL, turn)

    # Cast ribs wrap right round the charcoal insert. Open gaps give them a shadow at a glancing angle.
    p.stack((0, 0, 0), [(209, 40, 36, 13), (218, 47, 40, 16), (265, 47, 40, 16), (275, 38, 33, 13)],
            black, 2, steps=5)
    p.stack((0, 0, 0), [(205, 30, 25, 11), (207, 42, 37, 15), (212, 50, 44, 17), (216, 51, 46, 18)],
            nickel, 1.7, steps=5)
    for i in range(8):
        z = 220.8 + i * 6.45
        w = 51.6 + .7 * sin(i * pi / 7)
        p.slab((0, 0, z), oblong(w, w - 4, 18, 5), 3.55, .65, nickel, steps=1)
    p.stack((0, 0, 0), [(271, 51, 46, 17), (274, 49, 44, 17), (277.5, 43, 37, 16), (279, 32, 28, 13)],
            nickel, 1.3, steps=5)
    for side in (-1, 1):
        p.box((0, side * 22.1, 243), (7, 5.4, 60), 2.0, nickel)
    for i in range(-2, 3):
        p.slab((i * 5.1, 0, 278.85), oblong(2.7, 22 - 2 * i * i, 1.34, 4), .7, .26, black)
    # The same small lightning badge on both sides, so it reads whichever way the mic is held.
    bolt = [(-.1, 4.6), (-2.9, -.5), (-.45, -.5), (-1.3, -4.7), (3, 1.1), (.45, 1.1), (2.3, 4.6)]
    for side, turn in ((1, NORTH), (-1, FRONT)):
        p.turn((0, side * 23.2, 243), [(0, 0), (7, 0), (7, 2.2), (6.3, 2.9), (0, 2.9)], gold, turn, 32)
        p.turn((0, side * 26, 243), [(0, 0), (5.8, 0), (5.5, .45), (0, .45)], red, turn, 32)
        p.slab((0, side * 26.55, 243), bolt, .42, .10, CREAM, turn)


@draw('microphone_stand')
def microphone_stand(p: Prop):
    """A stage microphone in a spring clip, on a telescopic pole with a heavy cast foot. The clip stays on the stand when a
    hand lifts the microphone out."""
    dark, chrome, mesh = '#3A3F44', '#C9D1D6', '#8E989E'
    p.moving = ''
    p.turn((0, 0, 0), soft([(0, 3), (120, 3), (123, 0), (140, 0), (140, 10), (0, 10)], [0, 0, 1, 3, 3, 0], 3), INK, n=72)
    p.turn((0, 0, 0), soft([(0, 9), (138, 9), (138, 17), (34, 30), (27, 40), (0, 40)], [0, 0, 7, 16, 4, 0], 4), dark, n=72)
    p.turn((0, 0, 0), soft([(0, 39), (19, 39), (19, 50), (14, 56), (0, 56)], [0, 0, 2, 3, 0], 3), chrome, n=36)
    # Two poles, one inside the other. The clutch between them turns to hold the height.
    p.turn((0, 0, 0), [(0, 50), (12, 50), (12, 745), (0, 745)], chrome, n=32)
    p.turn((0, 0, 0), soft([(0, 734), (15.5, 734), (15.5, 746), (0, 746)], [0, 1.5, 0, 0], 3), chrome, n=36)
    fluted(p, (0, 0, 0), ((745, 12), (745, 16.6), (747, 17.8), (770, 17.4), (793, 17.8), (795, 16.6), (795, 9)), 11, INK, fine=8)
    p.turn((0, 0, 0), soft([(0, 794), (13, 794), (13, 800), (9, 806), (0, 806)], [0, 0, 2, 2, 0], 3), chrome, n=36)
    p.turn((0, 0, 0), [(0, 800), (8.5, 800), (8.5, 1110), (0, 1110)], chrome, n=28)

    # The swivel: a fork on the pole, a tongue under the clip, and a thumb screw through both.
    p.turn((0, 0, 0), soft([(0, 1095), (12.4, 1095), (12.4, 1101), (0, 1101)], [0, 1.4, 1.4, 0], 2), chrome, n=32)
    p.turn((0, 0, 0), soft([(0, 1101), (14, 1101), (14, 1126), (9, 1134), (0, 1134)], [0, 1.4, 3, 3, 0], 3), INK, n=32)
    for x in (-8, 8):
        p.slab((x, 0, 0), move(oblong(15.6, 40, 7.8, 5), -1.6, 1135), 4.4, 1.2, INK, EAST)
    p.slab((0, 0, 0), soft([(6, 1130), (-10, 1130), (-17, 1142), (-40, 1168), (-38, 1175.5), (-8, 1157.5), (6, 1152)], [2, 4, 9, 3, 2, 3, 6]), 11.4, 1.4, INK, EAST)
    p.turn((-14, -3, 1146), soft([(0, 0), (4.6, 0), (6, 2), (6, 28), (0, 28)], [0, 1, 1, 0, 0], 2), chrome, turned(y=90), 24)
    fluted(p, (10, -3, 1146), ((0, 5), (0, 7.4), (1, 8), (7, 8), (8, 7.2), (8, 3)), 8, INK, turned(y=90), 6)
    aim, foot = turned(x=58), Vector((0, 0, 1175))
    on = lambda x, y, z: foot + aim @ Vector((x, y, z))         # z runs from the socket to the head
    # The clip is a springy strip, bent to a C. Its lips turn out, so that the handle finds its way in.
    spring = [Vector(q) for q in curve([(-19, 15.4), (-16.4, 13.6), *arc((0, 0), 19.8, 150, 390, 14), (16.4, 13.6), (19, 15.4)], 2)]
    rings = []
    for i, q in enumerate(spring):
        way = (spring[min(i + 1, len(spring) - 1)] - spring[max(i - 1, 0)]).normalized()
        end = i in (0, len(spring) - 1)
        rings.append([on(*(q + Vector((-way.y, way.x)) * h), 16 + w) for w, h in oblong(34 if end else 36, 1.8 if end else 3.6, .8 if end else 1.6, 3)])
    p.loft(rings, INK)

    p.moving = 'microphone'
    p.turn(foot, soft([(0, -76), (8.8, -76), (8.8, -85), (12.6, -85), (13, -66), (12.2, -65.5), (12.2, -64.5), (13.1, -64), (18, 66), (18, 70), (22, 84), (22, 91), (17, 92.5), (0, 92.5)],
                      [0, 0, .7, 1.6, .5, 0, 0, .5, 0, 3, 5, 1.4, 1, 0], 3), dark, aim, 44)
    p.turn(foot, [(0, -75.6), (8.8, -75.6), (8.8, -75.2), (0, -75.2)], INK, aim, 20)
    for a in (90, 210, 330):
        x, y = arc((0, 0), 4.6, a, a, 1)[0]
        p.tube([on(x, y, -75), on(x, y, -82)], .95, chrome, 8)
    p.turn(foot, soft([(17, 63), (18.8, 63), (18.8, 67), (17, 67)], .8, 2, closed=True), chrome, aim, 44)
    up = aim @ turned(x=-90)
    p.slab(on(0, 17.2, 47), oblong(11, 21, 5.5, 5), 2.4, .7, chrome, up)
    p.slab(on(0, 18.2, 47), oblong(5, 13, 2.5, 4), .8, 0, INK, up)
    p.stack(on(0, 18, 50), [(0, 4.4, 5.6, 1.4), (3, 3.8, 5, 1.4)], INK, .8, up)

    # The head: a basket of crossing wires over foam, held by a ring.
    p.ball(on(0, 0, 110), 25.6, ('#565F66', 'rubber'), 36, aim)
    for turn in (aim @ turned(z=45), aim @ turned(z=-45)):
        for i in range(-5, 6):
            a = tau * i / 24
            p.tube([on(0, 0, 110) + turn @ Vector((26.2 * sin(a), 26.2 * cos(a) * cos(b), 26.2 * cos(a) * sin(b))) for b in (tau * j / 28 for j in range(28))],
                   1, mesh, 5, closed=True)
    p.turn(on(0, 0, 110), soft([(25, -4.5), (29.4, -4.5), (29.4, 4.5), (25, 4.5)], [0, 1.8, 1.8, 0], 3, closed=True), chrome, aim, 48)
