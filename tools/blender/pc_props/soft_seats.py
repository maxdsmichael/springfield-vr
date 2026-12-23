"""Soft things to sit on: beanbags, gym mats and two chairs."""
from math import atan2, cos, degrees, exp, pi, radians, sin, tau

import bmesh
import numpy as np
from mathutils import Vector

from . import draw
from .kit import Prop, curve, oblong, soft, turned

FRONT = turned(x=90)                       # a plate drawn flat stands up and looks at -y
UP = Vector((0, 0, 1))


def strap(p, path, across, wide, thick, paint):
    """A band of webbing along a path. across: the way its width runs."""
    path, across, rings = [Vector(q) for q in path], Vector(across), []
    for i, q in enumerate(path):
        along = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        rings.append([q + across * a + along.cross(across) * b for a, b in oblong(wide, thick, thick * .45, 2)])
    p.loft(rings, paint)


def marks(line, step):
    """Places at even steps around a closed line of (x, y) points, each with its heading in degrees. For nails and stitches."""
    line = [Vector(q[:2]) for q in line]
    sides = [(a, b - a) for a, b in zip(line, line[1:] + line[:1]) if (b - a).length > 1e-3]
    whole = sum(s.length for _, s in sides)
    step, at, out = whole / round(whole / step), 0, []
    for a, s in sides:
        while at < s.length - 1e-6:
            out.append((a + s * (at / s.length), degrees(atan2(s.y, s.x))))
            at += step
        at -= s.length
    return out


def stitches(p, places, paint, long=17):
    """Threads that lie on the cloth. places: (middle, the way it runs, the way out of the cloth) for each."""
    bm = bmesh.new()
    for at, along, out in places:
        at, along, out = Vector(at), Vector(along), Vector(out)
        side = along.cross(out)
        ring = [[bm.verts.new(at + along * long * k + side * a + out * b) for a, b in ((1.5, 0), (1, .75), (0, 1.1), (-1, .75), (-1.5, 0))] for k in (-.32, .32)]
        for i in range(1, 5):
            bm.faces.new((ring[0][i - 1], ring[0][i], ring[1][i], ring[1][i - 1])[::-1])
        for k, one in zip((-.5, .5), ring):
            tip = bm.verts.new(at + along * long * k + out * .2)
            for i in range(1, 5):
                bm.faces.new((one[i - 1], one[i], tip)[::1 if k < 0 else -1])
    p.add(bm, paint=paint)


def rim(w, d, r, corner=12, side=5):
    """The outline of a plate with round corners. Its straight sides are cut into pieces too, so that they can bend."""
    line, out = oblong(w, d, r, corner), []
    for i, q in enumerate(line):
        to = line[(i + 1) % len(line)]
        many = side if i % (corner + 1) == corner else 1
        out += [(q[0] + (to[0] - q[0]) * k / many, q[1] + (to[1] - q[1]) * k / many) for k in range(many)]
    return out


def pillow(p, w, d, r, levels, paint, bend=lambda x, y, z: (x, y, z), **cuts):
    """A stuffed or moulded plate of w by d with round corners. levels: from the bottom up, (how far in from the outline, how
    high). bend moves each point."""
    rings, middle = [], min(w, d) / 2
    for far, z in levels:
        roll = min(far, r)
        k = min(1, (middle - far) / (middle - r))                       # from the edge roll inwards the rings shrink to the middle
        rings.append([bend(x, y, z) for x, y in rim((w - 2 * roll) * k, (d - 2 * roll) * k, (r - roll * .4) * k, **cuts)])
    p.loft(rings, paint)


def bag(p: Prop, outline, dent, paints, cord, first=0, slack=1):
    """A stuffed bag of six sewn panels that sags on the floor and looks at -y. outline: from the floor to the crown, rows of
    (how far out, how high) at the back, at the side and at the front. dent: the hollow to sit in (x, y, width, depth, how
    deep). first: the angle of the first seam. slack: how much the cloth folds. Answers the middle of the crown."""
    n, thick, steps = 14, 5.5, round(96 / (len(outline) - 1))           # n: columns of a panel, thick: of the piping
    b, m, f = (np.array([q[:2] for q in curve([(*row[k], 0) for row in outline], steps)])[:, None] for k in range(3))
    half = [.5 * (2 * i / n) ** 1.45 for i in range(n // 2 + 1)]        # the columns stand closer at the seams
    u = np.array([*half, *(1 - k for k in half[-2:0:-1])] * 6)
    a = radians(first) + tau / 6 * (np.arange(6 * n) // n + u)
    s, c = np.sin(a), np.cos(a)
    at = np.stack((c * m[..., 0], (b[..., 0] - f[..., 0]) / 2 + s * (b[..., 0] + f[..., 0]) / 2,
                   m[..., 1] * c ** 2 + np.where(s > 0, b[..., 1], f[..., 1]) * s ** 2), axis=-1)

    def outward():
        across, up = np.roll(at, -1, 1) - np.roll(at, 1, 1), np.gradient(at, axis=0)
        way = np.cross(across, up)
        return way / np.linalg.norm(way, axis=-1, keepdims=True), np.linalg.norm(up, axis=-1)

    x, y, rx, ry, deep = dent
    out, _ = outward()
    at[..., 2] -= deep * np.exp(-((at[..., 0] - x) / rx) ** 2 - ((at[..., 1] - y) / ry) ** 2) * np.clip(out[..., 2] * 1.6, 0, 1)
    out, step = outward()
    wide = np.linalg.norm(np.roll(at, -n, 1) - at, axis=-1)
    wide = np.repeat(wide[:, ::n], n, axis=1)                           # of a panel, at that height
    seam = np.minimum(u, 1 - u) * wide                                  # how far it is to the nearest seam
    run = np.cumsum(step, axis=0)                                       # ... and to the floor, along the cloth
    rest = run[-1] - run
    full = np.clip(run / 90, 0, 1) * np.clip(rest / 160, 0, 1)
    swell = -full * (18 * np.abs(2 * u - 1) ** 2.4 + 5 * np.exp(-seam / 14))        # beads fill the outline, seams hold it back
    side = np.arange(6 * n) // n * 2 + (u > .5)                         # the twelve sides of the seams
    pick = np.random.default_rng(4)                                     # a few tucks beside each, where the cloth is slack
    hold = 1 - .75 * np.exp(-(seam / 10) ** 2)                          # the piping keeps the seam itself straight
    for low, high, deep, far in ((70, 125, 7, 150), (150, 220, 9, 200), (245, 330, 7, 150), (400, 500, 4.5, 110), (540, 660, 4, 90)):
        place, less, slope = pick.uniform(low, high, 12), pick.uniform(.5, 1, 12), pick.uniform(-.1, .3, 12)
        off = run - (place[side] - slope[side] * seam)
        fold = .7 * np.exp(-((off - 21) / 17) ** 2) - np.exp(-(off / 13) ** 2)      # a crease with a roll above it
        swell += slack * hold * full * deep * less[side] * fold * np.exp(-(seam / far / less[side]) ** 1.6)
    swell += 3.2 * np.cos(u * tau * 3) * np.exp(-rest / 70) * np.clip(rest / 25, 0, 1)      # gathers under the crown
    at = at + out * swell[..., None]
    at[..., 2] = np.maximum(at[..., 2], 0)                              # it lies flat where it meets the floor
    line = at + out * thick * .3
    line[1:-1] = (line[:-2] + 2 * line[1:-1] + line[2:]) / 4            # piping is stiffer than cloth
    line[..., 2] = np.maximum(line[..., 2], thick)
    bm = bmesh.new()
    rows = [[bm.verts.new(q) for q in row] for row in at]
    rows.insert(0, [bm.verts.new((q[0] * .93, q[1] * .93, 6)) for q in at[0]])      # the base is hollow: it stands on its rim
    for j, (low, high) in enumerate(zip(rows, rows[1:])):
        for i in range(6 * n):
            face = bm.faces.new((low[i], low[(i + 1) % (6 * n)], high[(i + 1) % (6 * n)], high[i]))
            face.material_index = i // n if j > 4 else 0                # below the piping of the foot it is the base cloth
    bm.faces.new(rows[0][::-1])
    bm.faces.new(rows[-1])
    p.add(bm, faces=lambda face: paints[face.material_index % len(paints)])
    for k in range(6):
        p.tube([Vector(q) for q in line[4::2, k * n]], thick, cord, 10)
    p.tube([Vector(q) for q in line[4, [i for i in range(6 * n) if i % n in (0, 3, 5, 6, 7, 8, 9, 11)]]], thick, cord, 10, closed=True)
    j = int(np.searchsorted(run[:, n], 105))                            # a sewn label, caught in the second seam
    q, away, up = Vector(at[j, n]), Vector(out[j, n]), Vector(at[j + 1, n] - at[j - 1, n]).normalized()
    strap(p, [q + away * a + up.cross(away) * b for a, b in ((-4, 0), (7, 3), (12, 12), (13, 26), (12, 38))], up, 30, 1.6, ('#F6EFDC', 'linen'))
    return Vector(at[-1].mean(axis=0))


@draw('floor_beanbag', 'floor_beanbag_blue', 'floor_beanbag_coral')
def floor_beanbag(p: Prop):
    """The school's beanbag: panels of two colours with a piped seam, a hollow to sit in and a covered button on top."""
    dark, light = p.paints
    outline = [((305, 0), (300, 0), (305, 0)), ((382, 24), (376, 24), (384, 24)), ((426, 90), (418, 90), (426, 90)), ((438, 180), (425, 170), (431, 170)),
               ((428, 265), (412, 245), (404, 240)), ((410, 335), (384, 310), (345, 288)), ((388, 395), (350, 362), (270, 304)), ((362, 446), (308, 412), (180, 313)),
               ((332, 490), (262, 458), (90, 326)), ((298, 526), (212, 500), (10, 357)), ((262, 556), (160, 540), (-50, 420)), ((226, 582), (108, 572), (-88, 505)),
               ((202, 588), (56, 588), (-112, 580)), ((178, 574), (24, 574), (-130, 574))]
    top = bag(p, outline, (0, -130, 180, 135, 20), [dark, light], dark, first=-15)
    p.turn((top.x, top.y, 620), soft([(0, -48), (26, -44), (35, -26), (30, -9), (16, -1), (0, 0)], 12), light)


@draw('beanbag_chair')
def beanbag_chair(p: Prop):
    """The big lounger: a deep hollow between two bolsters, a high back, piped seams and a tufted button."""
    orange, brown = '#DE681E', '#B85014'
    p.stand(turn=turned(z=90))
    outline = [((380, 0), (380, 0), (380, 0)), ((462, 26), (460, 26), (456, 26)), ((512, 95), (505, 95), (500, 95)), ((532, 185), (518, 185), (512, 185)),
               ((533, 280), (518, 278), (506, 272)), ((526, 370), (506, 358), (480, 342)), ((510, 445), (480, 420), (434, 394)), ((486, 505), (444, 465), (374, 424)),
               ((458, 552), (404, 497), (305, 434)), ((428, 590), (362, 522), (230, 424)), ((398, 622), (318, 548), (155, 408)), ((368, 648), (272, 576), (85, 418)),
               ((340, 668), (224, 605), (20, 474)), ((312, 680), (172, 634), (-45, 552)), ((285, 687), (118, 661), (-105, 622)), ((260, 685), (66, 680), (-158, 674)),
               ((236, 666), (24, 666), (-188, 666))]
    top = bag(p, outline, (0, -130, 190, 150, 12), [orange], brown)
    p.turn((top.x, top.y, 704), soft([(0, -42), (24, -38), (33, -22), (29, -8), (15, -1), (0, 0)], 10), brown)


@draw('rumpus-room/beanbag')
def rumpus_beanbag(p: Prop):
    """The den's beanbag: a tall pear that has slumped back over its own belly, with a loop to drag it by and a zip below."""
    piping, thread, brass = ('#B03A1C', 'leather'), ('#F2B48C', 'linen'), ('#D8A63C', 'brass')
    p.stand((0, 0, -200))                                               # the back is at +y: there the game finds the tall side
    outline = [((330, 0), (330, 0), (330, 0)), ((404, 22), (404, 22), (404, 22)), ((440, 86), (440, 86), (438, 86)), ((450, 170), (452, 170), (450, 168)),
               ((446, 255), (446, 248), (444, 240)), ((430, 335), (424, 322), (428, 308)), ((404, 405), (386, 384), (392, 366)), ((370, 462), (338, 434), (342, 407)),
               ((336, 514), (300, 484), (290, 438)), ((312, 566), (278, 536), (246, 478)), ((284, 614), (256, 588), (216, 532)), ((246, 652), (220, 634), (184, 590)),
               ((196, 676), (166, 664), (138, 638)), ((146, 680), (100, 677), (60, 662)), ((110, 664), (36, 664), (-38, 662))]
    top = bag(p, outline, (0, -255, 150, 85, 38), [0], piping, slack=1.5)
    p.turn((top.x, top.y, 0), soft([(0, 660), (45, 661), (49, 666), (42, 673), (0, 678.5)], 4, 3), piping, n=26)
    ring = [turned(z=24 * k) @ Vector((1, 0, 0)) for k in range(15)]
    stitches(p, [(top.xy.to_3d() + 38 * q + Vector((0, 0, 674.6)), UP.cross(q), (q * .3 + UP).normalized()) for q in ring], thread, 11)
    loop = curve([(-30, 0, 672), (-46, 0, 686), (-42, 0, 707), (0, 0, 717.5), (42, 0, 707), (46, 0, 686), (30, 0, 672)], 5)
    strap(p, [q + top.xy.to_3d() for q in loop], (0, 1, 0), 32, 4.5, piping)
    p.box((0, 0, 4.6), (330, 26, 3), 1, piping)                         # the zip, where the beads go in
    p.box((0, 0, 3.6), (322, 6, 3), 1, brass)
    p.box((140, 0, 2.6), (16, 11, 3.6), 1.4, brass)
    p.box((122, 5, 1.6), (26, 7, 2), .8, brass, turned(z=-18))


@draw('gym_mats')
def gym_mats(p: Prop):
    """Four folding mats put away in a hurry: two padded halves on a cloth hinge, stitched edges, webbing handles, corners
    folded like a parcel, and eyelets that let the air out."""
    blue, coral, cream = '#3F6FA8', '#E06754', '#FBF6E8'
    steel, hole = ('#C3CAD1', 'chrome'), ('#2F333B', 'rubber')
    half, deep = 623, 618
    levels = [(150, 1), (24, .5), (9, 1.2), (3, 4.5), (0, 11), (-2.4, 21), (-3.2, 30), (-2.4, 39), (0, 48.5), (3, 54.5),
              (9, 58.6), (15, 60.2), (18, 59.9), (21, 58.6), (24, 59.9), (28, 60.6), (45, 61.4), (90, 62.6), (170, 63.4), (280, 63.6)]
    lies = [((0, 0, 0), 0), ((20, 12, 62), 2), ((-25, -8, 124), -1.5), ((30, 20, 186), 4.5)]
    for i, (at, turn) in enumerate(lies):
        skin, way = (blue, coral)[i % 2], turned(z=turn)
        for side in (-1, 1):
            middle = Vector(at) + way @ Vector((side * 312.5, 0, 0))
            p.stand(middle, way)
            pillow(p, half, deep, 24, levels, skin, corner=5, side=1)
            for z in (4.5, 55):
                p.tube([(*q, z) for q in oblong(half - 4, deep - 4, 23, 5)], 3.2, skin, 10, closed=True)
            seen = []
            for q, heading in marks(oblong(half - 42, deep - 42, 14, 3), 27):      # they lie in the groove that they pull
                above = middle + way @ Vector((*q, 0))
                over = turned(z=-lies[i + 1][1]) @ (above - Vector(lies[i + 1][0])) if i < 3 else Vector((9e9, 0, 0))
                if abs(over.x) > 616 or abs(over.y) > 301:              # the mat on top hides the others
                    seen.append(((*q, 58.8), turned(z=heading) @ Vector((1, 0, 0)), (0, 0, 1)))
            end, out = side * half / 2, turned(y=side * 90)
            for y in (-1, 1):                                           # the cover is folded round the corner
                fold = soft([(y * (deep / 2 - 20), 51), (y * (deep / 2 - 20), 9), (y * (deep / 2 - 76), 9)], 4, closed=True)
                p.loft([[(end + side * k, a, b) for a, b in fold] for k in (0, 4.6, 5.4)], skin)
                along = Vector((0, -y * 56, -40)).normalized()
                seen += [((end + side * 5.4, y * (deep / 2 - 16 - 56 * k), 49 - 40 * k), along, (side, 0, 0)) for k in (.24, .5, .76)]
                eye = (end + side * 2.6, y * 62, 30)
                p.turn(eye, [(5, 0), (9.6, 0), (9.8, 1), (8.8, 2.4), (7.4, 2.9), (6, 2.3), (5, .8), (5, 0)], steel, out, 18)
                p.turn(eye, [(0, .8), (5.4, .8), (5.4, 0), (0, 0)], hole, out, 16)
            stitches(p, seen, cream)
        p.stand(at, way)
        p.box((0, 0, 30), (30, deep - 30, 46), 3, skin)
        for k in (-330, 330):
            handle = [(k + x, y, 30) for x, y in ((-66, -312), (-42, -312.5), (-26, -318), (0, -324), (26, -318), (42, -312.5), (66, -312))]
            strap(p, curve(handle, 4), UP, 25, 4, cream)
            stitches(p, [((end, -314.2, 30), (.77, 0, lean), (0, -1, 0)) for end in (k - 54, k + 54) for lean in (-.64, .64)], skin, 22)


@draw('side_chair')
def side_chair(p: Prop):
    """A library chair: bent back posts, three slats under a bowed crest rail, arched seat rails with their pegs, and a
    leather pad held by brass nails."""
    wood, green = '#A65A30', '#3F7260'
    brass, felt = ('#D8A63C', 'brass'), ('#3A332F', 'velvet')

    def stick(line):
        """A leg: a square with soft corners that changes along the leg. line: (x, y, z, width, depth, corner)."""
        p.loft([[(x + a, y + b, z) for a, b in oblong(w, d, r, 3)] for x, y, z, w, d, r in line], wood)

    for s in (-1, 1):
        post = curve([(232, 4, 27, 27), (214, 190, 33, 33), (199, 370, 37, 39), (198, 450, 37, 39),
                      (209, 560, 35, 35), (228, 690, 33, 31), (250, 830, 30, 28), (257, 876, 30, 28)], 4)
        stick([(s * 190, y, z, w, d, 6) for y, z, w, d in post] + [(s * 190, 257.6, 881, 27, 25, 6), (s * 190, 258, 883, 20, 18, 5)])
        stick([(s * 189, -177, z, w, w, r) for z, w, r in ((4, 23, 5), (7, 28, 6), (120, 31, 6), (230, 36, 6), (318, 39.5, 6), (426, 40, 6))])
        for y in (-177, 232):
            p.turn((s * 189.5, y, 0), [(0, 0), (9, 0), (10, 1), (10, 5), (0, 5)], felt, n=16)
        p.box((s * 190, 21, 184), (19, 384, 29), 7, wood)
    p.box((0, 20, 184), (372, 19, 25), 7, wood)
    for at, way, wide in (((0, -183, 426), 0, 346), ((0, 200, 426), 0, 346), ((-194, 10, 426), 90, 350), ((194, 10, 426), 90, 350)):
        arch = [(wide / 2 * k / 8, -52 + 17 * cos(k / 8 * pi / 2) ** .7) for k in range(-8, 9)]
        p.slab(at, [*arch, (wide / 2, 0), (-wide / 2, 0)], 19, 2.5, wood, turned(x=90, z=way))
    peg = [(3.8, -2), (3.8, 0), (2.6, 1.1), (0, 1.3)]
    for x in (-1, 1):                                                   # pegs lock the joints
        for z in (388, 408):
            p.turn((x * 209.7, -177, z), peg, wood, turned(y=90 * x), 12)
            p.turn((x * 208.5, 200, z), peg, wood, turned(y=90 * x), 12)
            p.turn((x * 190, -196.7, z), peg, wood, FRONT, 12)
    board = soft([(-215, -201), (-110, -205), (0, -206.5), (110, -205), (215, -201), (215, 205), (-215, 205)], [18, 60, 60, 60, 18, 10, 10], 6, closed=True)
    p.slab((0, 0, 432), board, 20, 8.5, wood, steps=4)

    p.stand((0, -8, 0))
    pillow(p, 404, 376, 60, [(150, 442), (4, 442), (1, 443), (0, 445), (0, 457), (1.5, 466), (7, 476), (16, 484),
                             (30, 489.5), (50, 492), (85, 491), (125, 488), (165, 486)], green)
    p.tube([(*q, 457) for q in rim(405, 377, 60)], 3, green, 10, closed=True)
    for q, heading in marks(rim(405, 377, 60), 24):
        p.turn((*q, 449), [(4.8, -1), (4.6, .8), (3.2, 2.3), (0, 3.1)], brass, turned(y=90, z=heading - 90), 12)

    p.stand((0, 200, 460), turned(x=-8))
    crest = []
    for k in range(-14, 15):
        x = 222 * sin(k / 14 * pi / 2)
        end = min(1, (1 - abs(k) / 14) * 4 + .35)
        low, high = 340 + 5 * cos(x / 222 * pi / 2), 428 + 57 * cos(x / 222 * pi / 2) ** .8
        tall, thick = (high - low) * (.8 + .2 * end), 30 * end
        line = oblong(thick, tall, 11 * end, 3)
        carved = 2.4 * min(1, max(0, 5.2 - abs(k) * .45))               # a line cut along both edges, that runs out before the ends
        line[8:8] = [((far == 0) * carved - thick / 2, s * (tall / 2 - 19) + far) for s in (1, -1) for far in (8, 3, 0, -3, -8)]
        crest.append([(x, -4 - 12 * (x / 222) ** 2 + a, (low + high) / 2 + b) for a, b in line])
    p.loft(crest, wood)
    for x in (-95, 0, 95):                                              # the slats swell and bow a little
        p.loft([[(x + a, -2 - 5 * sin(k / 10 * pi) - 12 * (x / 222) ** 2 * k / 10 + b, -22 + 37 * k)
                 for a, b in oblong(42 + 9 * sin(k / 10 * pi * .8), 14, 5, 2)] for k in range(11)], wood)


@draw('swivel_chair')
def swivel_chair(p: Prop):
    """An office chair: a seat with a waterfall edge, a curved back on a bar in a rubber boot, a gas lift with its lever, and
    five arms on double casters."""
    cloth, metal = '#3A7F8B', '#4A5055'
    chrome, rubber, shell = ('#C9D1D6', 'chrome'), ('#2B2E33', 'rubber'), ('#34383D', 'dull_plastic')

    def sit(x, y, z):                                                   # the front falls away like water, the middle is a dish
        top = max(0, min(1, (z - 436) / 56))
        fall = max(0, (-y - 90) / 120)
        return x, y - 5, z - top * (26 * fall ** 2.1 + 9 * exp(-(x / 125) ** 2 - ((y - 30) / 110) ** 2))

    def lean(x, y, z):                                                  # hollow for the shoulders, full for the small of the back
        front = max(0, min(1, (262 - z) / 40))
        return x, z - (6 + 8 * front) * (x / 189) ** 2 + (6 - 7 * cos(min(1, abs(y + 45) / 110) * pi / 2)) * front, -y

    pillow(p, 438, 418, 86, [(30, 440), (6, 440), (1, 443), (0, 450), (1.5, 463), (7, 476), (18, 485.5), (34, 490.5), (50, 492),
                             (58, 491.4), (61, 488.6), (64, 491.4), (74, 492.4), (100, 492), (135, 492), (170, 492), (200, 492)], cloth, sit)
    pillow(p, 426, 406, 80, [(150, 420), (50, 420), (22, 424), (6, 433), (2, 442)], shell, sit)
    p.tube([sit(x, y, 441) for x, y in rim(438, 418, 86)], 3.4, cloth, 10, closed=True)
    p.stand((0, 0, 765), turned(x=-6.9))
    pillow(p, 378, 249, 76, [(100, 268), (60, 268), (24, 267), (8, 263), (1, 255), (0, 249), (1, 243), (7, 233), (18, 226), (32, 222.8),
                             (41, 222.8), (44, 225.4), (47, 222.8), (58, 221.6), (80, 222), (105, 222), (120, 222)], cloth, lean)
    p.tube([lean(x, y, 249) for x, y in rim(377, 248, 76)], 3.4, cloth, 10, closed=True)
    p.slab((0, 270, -46), oblong(108, 132, 24), 12, 4, shell, FRONT)
    for x in (-38, 38):
        for z in (-94, 2):
            p.screw((x, 276, z), 5, chrome, turned(x=-90))
    p.stand()
    p.tube(curve([(0, 60, 411), (0, 180, 411), (0, 228, 418), (0, 256, 446), (0, 263, 500), (0, 268, 600), (0, 276, 690)], 5), 13, metal, 14)
    boot = curve([(0, 222, 416), (0, 246, 430), (0, 258, 456), (0, 263, 500), (0, 266, 548)], 7)
    p.tube(boot, [20 if k % 2 else 16.5 for k in range(len(boot))], rubber, 14)

    column = [(0, 66), (30, 66), (36, 72), (38, 128), (30, 136), (25, 138), (24, 288), (27, 290), (27, 300), (22, 303), (0, 303)]
    p.turn((0, 0, 0), soft(column, 3, 2), metal, n=28)
    p.turn((0, 0, 0), [(0, 300), (14, 300), (14, 398), (0, 398)], chrome, n=24)
    p.stack((0, -10, 0), [(394, 84, 130, 14), (406, 150, 196, 18), (421, 150, 196, 18)], metal, 3)
    p.turn((0, -140, 0), [(0, 396), (8, 396), (8, 426), (0, 426)], metal, n=14)
    knob = [(tau * k / 54, 21 + 1.7 * cos(tau * k / 6)) for k in range(54)]                 # it sets how hard the back pushes
    p.slab((0, -140, 391), [(r * cos(a), r * sin(a)) for a, r in knob], 17, 4.5, shell)
    p.tube(curve([(40, -30, 408), (150, -34, 408), (196, -36, 402), (214, -37, 398)], 5), 4.5, chrome, 10)
    p.tube(curve([(190, -36, 403), (206, -36.6, 399.6), (222, -37, 396), (240, -37.6, 391)], 4), 11, shell, 12, flat=.5, ref=(0, 1, 0))

    wheel = [(0, 0), (23, 0), (25.5, 1), (26, 3), (26, 10), (24.6, 12.6), (20, 14.4), (9, 15.6), (8, 14.6), (0, 14.6)]
    for i, swing in enumerate((20, -35, 12, 48, -18)):                  # each caster trails its own way
        out = turned(z=17.2 + 72 * i)
        p.stand(turn=out)
        arm = curve([(20, 104, 44, 42), (90, 100, 41, 36), (170, 89, 35, 29), (240, 73, 29, 22), (264, 67, 27, 20), (273, 64.8, 22, 17), (278, 63.6, 12, 10)], 2)
        p.loft([[(x, a, z + b) for a, b in oblong(w, h, h * .42, 3)] for x, z, w, h in arm], metal)
        p.stand(out @ Vector((260, 0, 0)), out @ turned(z=swing))
        p.turn((0, 0, 0), [(0, 44), (6, 44), (6, 62), (0, 62)], chrome, n=12)
        p.loft([[(8 + cos(radians(k)) * (28 + b), a, 26 + sin(radians(k)) * (28 + b)) for a, b in oblong(26, 5, 2, 2)] for k in range(-10, 191, 15)], metal)
        p.box((8, 0, 36), (30, 7, 34), 3, metal)
        for s in (-1, 1):
            p.turn((8, s * 4, 26), wheel, rubber, turned(x=-90 * s), n=28)
