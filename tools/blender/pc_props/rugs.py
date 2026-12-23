"""Rugs and mats. Feet, chairs and books stand on them, so nothing rises more than 2 mm above the old rug.

The pile is a pattern of its stuff. The drawings give what a foot feels: braid, cords, carved lines, ribs and fringes."""
from math import asin, cos, degrees, pi, sin, tau

import bmesh
import numpy as np
from mathutils import Vector

from . import draw
from .kit import Prop, arc, oblong, soft, turned

COTTON = ('#F3E7CB', 'denim')


def deeper(p, share):
    """The rug's own colour, deep down in the pile. For a rug that the room paints in one colour."""
    return '#%02X%02X%02X' % tuple(round(int(p.prop['colour'][i:i + 2], 16) * (1 - share)) for i in (1, 3, 5)), 'carpet'


# ---------- a rug is drawn from closed lines of (x, y) points, anticlockwise from above ----------

def grown(line, by):
    """The same line, `by` millimetres further out."""
    out = []
    for i, q in enumerate(line):
        a, q, b = Vector(line[i - 1]), Vector(q), Vector(line[(i + 1) % len(line)])
        u, v = (q - a).normalized(), (b - q).normalized()
        way = Vector((u.y + v.y, -u.x - v.x)).normalized()
        out.append(tuple(q + way * by / max(way.dot(Vector((u.y, -u.x))), .4)))
    return out


def lay(p, z, paint, outline, *holes):
    """A level field inside an outline. A calm area needs no more than that."""
    bm, edges = bmesh.new(), []
    for ring in (outline, *holes):
        verts = [bm.verts.new((x, y, z)) for x, y in ring]
        edges += [bm.edges.new((verts[i - 1], v)) for i, v in enumerate(verts)]
    bmesh.ops.triangle_fill(bm, edges=edges, use_beauty=True)
    for f in bm.faces:
        f.normal_update()
        if f.normal.z < 0:
            f.normal_flip()
    p.add(bm, paint=paint)


def skin(p, line, steps, paint):
    """A skin over lines of one family. line(i): the one that lies i millimetres in. steps: (i, height), from the outside in."""
    p.loft([[(x, y, z) for x, y in line(i)] for i, z in steps], paint, caps=False)


def shoulder(wide, low, top):
    """The steps from the bottom of a groove up to the pile."""
    return [(0, low), (wide * .35, low + (top - low) * .64), (wide, top)]


def band(p, outer, inner, paint, low, top, wide=7, edge=None):
    """One colour of a carved pile, between two lines of as many points. Each side falls into its groove with a round shoulder.
    edge: other steps for the outer side, where the rug ends."""
    pairs = [(Vector(a), Vector(b)) for a, b in zip(outer, inner)]
    share = lambda a, b, i: min(i / (b - a).length, .48 * i / wide)
    slope = shoulder(wide, low, top)
    p.loft([[(*a.lerp(b, share(a, b, i)), z) for a, b in pairs] for i, z in edge or slope]
           + [[(*b.lerp(a, share(a, b, i)), z) for a, b in pairs] for i, z in reversed(slope)], paint, caps=False)


def pad(p, outline, steps, paint):
    """A raised piece with a level top. steps: up its side, as for skin()."""
    skin(p, lambda i: grown(outline, -i), steps, paint)
    lay(p, steps[-1][1], paint, grown(outline, -steps[-1][0]))


def flower(p, x, y, petals, shape, low, top, paint):
    """Petals around a point, each a soft leaf with a crease along its middle. shape: (distance, half its width, share of its height)."""
    for a in (k * tau / petals for k in range(petals)):
        p.sheet([[(x + r * cos(a) + v * w * sin(a), y + r * sin(a) - v * w * cos(a), low + (top - low) * up * h)
                  for v, up in ((-1, 0), (-.8, .75), (-.33, 1), (0, .3), (.33, 1), (.8, .75), (1, 0))] for r, w, h in shape], paint)


# ---------- braid, cords, ribs and fringes ----------

def winding(line, pitch):
    """Spreads strands evenly along a closed row. line(q, t) is a point of it: q from 0 to 1 along it, t from 1 (its outer side)
    to -1. Answers how many strands fit, and the same function with q counted in strands."""
    q = np.linspace(0, 1, 721)
    middle = np.array([line(x, 0) for x in q])
    way = np.append(0, np.cumsum(np.linalg.norm(np.diff(middle, axis=0), axis=1)))
    count = round(way[-1] / pitch)
    return count, lambda u, t: line(np.interp(u / count % 1 * way[-1], way, q), t)


STRAND = ((0, .88, 1.2), (.5, 1, 0), (1, .88, 1.2), (1.52, -.2, .5), (1.1, -.42, 2.2), (.52, -.2, .5))


def braid(p, line, pitch, low, top, paint, start=0.0):
    """A flat braid. Plump strands come in from both sides in turn, and each goes under the next one in the middle.
    STRAND is the outline of one: how far along, how far out, and how much lower it is there."""
    count, spot = winding(line, pitch)
    for side in (1, -1):
        bm = bmesh.new()
        for k in range(count):
            rim = [spot(k + start + (side < 0) / 2 + u, side * t) for u, t, _ in STRAND]
            slim = min((Vector(rim[i]) - Vector(rim[i + 3])).length for i in range(3))
            foot = [bm.verts.new((*q, low)) for q in rim]
            crown = [bm.verts.new((*q, top - drop)) for q, (_, _, drop) in zip(grown(rim[::side], -min(5, slim * .2))[::side], STRAND)]
            for i in range(6):
                bm.faces.new((foot[i - 1], foot[i], crown[i], crown[i - 1])[::side])
            bm.faces.new(crown[::side])
        p.add(bm, paint=paint)


def cord(p, line, pitch, low, top, paint, bulge=((0, .34), (.5, 0), (1, .34))):
    """A twisted cord that binds an edge: short strands side by side, each aslant. bulge: how far a strand is down at its sides.
    The grooves run out towards the rim, so that no notches show there."""
    count, spot = winding(line, pitch)
    bm = bmesh.new()
    for k in range(count):
        rows = [[bm.verts.new((*spot(k + b - .45 * t, t), low + (top - low) * max(0, up - dip * deep))) for b, dip in bulge]
                for t, up, deep in ((1, 0, 0), (.94, .5, .25), (.62, .9, .8), (0, 1, 1), (-.62, .9, 1), (-1, .5, 1))]
        for one, two in zip(rows, rows[1:]):
            for i in range(1, len(bulge)):
                bm.faces.new((one[i - 1], one[i], two[i], two[i - 1]))
    p.add(bm, paint=paint)


def rib(p, x0, x1, y, wide, low, high, paint, bow=lambda x, y: 0, cuts=1):
    """A ridge along x with round ends."""
    ends = [(0, .3, 0), (2.5, .72, .6), (8, 1, 1)]
    along = [(x0 + a, w, h) for a, w, h in ends] + [(x0 + 8 + (x1 - x0 - 16) * k / cuts, 1, 1) for k in range(1, cuts)] + [(x1 - a, w, h) for a, w, h in reversed(ends)]
    p.sheet([[(x, y + v * w * wide / 2 + bow(x, y), low + (high - low) * h * up) for x, w, h in along]
             for v, up in ((-1, 0), (-.8, .62), (-.35, .95), (.35, .95), (.8, .62), (1, 0))], paint)


ARCH = ((1, 0), (.8, .62), (.32, .97), (-.32, .97), (-.8, .62), (-1, 0))


def fringe(p, wide, y, out, count, paint):
    """A row of tassels along x, tied at y and 46 mm long: a round knot and three ends of yarn. No two lie quite alike."""
    for k in range(count):
        x, lean = wide * ((k + .5) / count - .5), .13 * sin(k * 2.4 + y)
        spot = lambda v, u, z: (x + out * (u + lean * max(v - 6, 0)), y + out * v, z)
        p.sheet([[spot(v, -u * w, z * h) for u, z in ARCH] for v, w, h in ((-8, 3, 3), (-5.5, 6.6, 6.6), (-1, 8.4, 8.6), (4, 7.6, 7.8), (8, 4.4, 4.4))], paint)
        for j in (-1, 0, 1):
            long = 45 + 2 * sin(k * 1.7 + j * 2.1)
            p.sheet([[spot(v, j * c - u * w, z * h) for u, z in ARCH[::2] + ARCH[-1:]]
                     for v, c, w, h in ((5, 2.6, 2.6, 5.4), (15, 5, 3.7, 6.2), (32, 7.4, 4, 5), (long - 3, 8.4, 3.6, 3.6), (long, 8.6, 1.8, 0))], paint)


# ---------- round and oval rugs ----------

@draw('tv-room/rug')
def braided_rug(p: Prop):
    """Braid as wide as a palm, wound into an oval and sewn together row by row. pc_cloth.gdshader dyes this rug in the game by
    the place of each point, so the rows lie along the lines of that shader and change colour where it does: at .2, .55 and .77."""
    pink, plum, sky, floor = '#EF7281', ('#8C497B', 'carpet'), ('#6BB6E7', 'carpet'), -4.2          # it lies 4 mm above the floor

    def oval(k, q):
        side, part = divmod(q % 1 * 4, 1)
        if side in (0, 2):
            return (900 * k, 1240 * part - 620) if side == 0 else (-900 * k, 620 - 1240 * part)
        a = pi * part + (pi if side == 3 else 0)
        return 900 * k * cos(a), 680 * k * sin(a) + (620 if side == 1 else -620)
    line = lambda k: [oval(k, side / 4 + part / 80) for side, parts in ((0, 1), (1, 20), (2, 1), (3, 20)) for part in range(parts)]
    skin(p, line, [(.998, floor), (1, -1.8), (.98, -1.3), (.77, -1.3)], pink)          # its rim is as high as the feet of the braid
    number = 0
    for outer, inner, rows, paint in ((1, .77, 3, pink), (.77, .55, 3, plum), (.55, .2, 5, sky), (.2, .003, 3, pink)):
        if number:
            lay(p, -1.3, paint, *[line(k) for k in (outer, inner) if k > .01])
        half = (outer - inner) / rows / 2
        for k in range(rows):
            braid(p, lambda q, t: oval(outer + half * (t - 2 * k - 1), q), 86, -1.8, 1.9, paint, number * .37)
            number += 1



@draw('hall_runner')
def runner(p: Prop):
    """A tufted oval. The pile is carved along every colour, and a twisted cord binds the edge. Six rooms stretch it, each in its
    own way, so the cord and the shoulders are measured in the room."""
    plum, gold, coral, rose, low = '#69426F', '#FFC05B', '#E45E55', '#AE4F72', 2.8
    wide, long = p.hi.x * p.scale.x, p.hi.y * p.scale.y
    back = lambda line: [(x / p.scale.x, y / p.scale.y) for x, y in line]
    rings = {k: [(wide * k * cos(a), long * k * sin(a)) for a in (i * tau / 120 for i in range(120))] for k in (1, .933, .894, .834, .776, .742, .6455)}

    def edge(q, t):
        x, y = wide * cos(q * tau), long * sin(q * tau)
        out = Vector((x / wide ** 2, y / long ** 2)).normalized() * (7.5 * t - 7.5)
        return back([(x + out.x, y + out.y)])[0]
    skin(p, lambda i: back(grown(rings[1], -i)), [(3, -1.2), (3, low), (16, low)], plum)
    cord(p, edge, 21, -1.2, 7.8, plum)
    for outer, inner, paint, top in ((grown(rings[1], -14), rings[.933], plum, 6.4), (rings[.933], rings[.894], gold, 7.4), (rings[.894], rings[.834], coral, 6.6),
                                     (rings[.834], rings[.776], coral, 6.6), (rings[.776], rings[.742], gold, 7.4), (rings[.742], rings[.6455], plum, 6.6)):
        band(p, back(outer), back(inner), paint, low, top)
    skin(p, lambda i: back(grown(rings[.6455], -i)), [*shoulder(7, low, 6.6), (26, 6.6), (29, 6.2), (32, 4.6), (35, 6.2), (38, 6.6)], rose)
    lay(p, 6.6, rose, back(grown(rings[.6455], -38)))


@draw('bath_mat')
def bath_mat(p: Prop):
    """A deep tufted mat with a wavy edge: a carved groove between the stripes, and a daisy that stands out of the pile."""
    plum, gold, cream, lilac, low = '#733D83', '#FFB443', '#FFF2C2', '#AB78C9', 6.5
    turns = [a - sin(32 * a) / 64 for a in (k * tau / 160 for k in range(160))]              # closer together where the waves bend
    lines = [[((r + 12 * cos(16 * a)) * cos(a) * 1.78, (r + 12 * cos(16 * a)) * sin(a)) for a in turns] for r in (320, 303, 278, 258, 240)]
    band(p, lines[0], lines[1], plum, low, 11.6, 8, [(3, -1.5), (0, 1.5), (0, 5), (1.5, 8.6), (4.5, 10.9), (8, 11.6)])
    for outer, inner, paint in zip(lines[1:], lines[2:], (gold, cream, gold)):
        band(p, outer, inner, paint, low, 12, 9)
    pad(p, lines[-1], [*shoulder(8, low, 10.4), (9.2, 10.4)], lilac)
    flower(p, 0, 0, 8, ((44, 16, .2), (57, 23, .6), (76, 30.5, 1), (94, 33, 1), (112, 32.5, 1), (130, 30, 1), (145, 25, .95), (156, 18, .8), (164, 10, .5), (168.5, 3, .1)), 10.2, 13, cream)
    p.turn((0, 0, 0), [(54, 9), (54, 10.6), (52, 11.4), (12, 11.4), (0, 11.4)], gold, n=40)
    for r, count in ((0, 1), (15.5, 6), (31, 12), (45.5, 18)):             # its heart is a cushion of knots
        for k in range(count):
            p.ball((r * cos(k * tau / count), r * sin(k * tau / count), 9.8), (8.3, 8.3, 3.2), gold, n=8)


@draw('story_rug')
def story_rug(p: Prop):
    """The reading corner's rug: a rope around it, twelve sewn-on places to sit, and a compass star of folded paper."""
    navy, sand, teal, paper, floor, low = '#2F5583', '#F2D27E', '#4F8C94', '#FBF6E8', -6.2, 3
    circle = lambda r, n=96: [(r * cos(k * tau / n), r * sin(k * tau / n)) for k in range(n)]
    skin(p, lambda i: circle(1000 - i), [(7, floor), (7, low), (52, low)], navy)
    cord(p, lambda q, t: tuple((974 + 26 * t) * f(q * tau) for f in (cos, sin)), 58, floor, 9, navy, ((0, .3), (.14, .09), (.5, 0), (.86, .09), (1, .3)))
    band(p, circle(950), circle(602), sand, low, 6.8, 9)
    band(p, circle(602), circle(560), teal, low, 8.4, 14)
    pad(p, circle(560), [*shoulder(9, low, 6.9), (14, 6.9)], paper)
    for k in range(12):
        p.stand((775 * cos(k * tau / 12), 775 * sin(k * tau / 12), 0))
        pad(p, circle(125, 56), [(0, 6.4), (2, 7.8), (6, 8.5), (12, 8.6)], ('#E06754', '#3F6FA8', '#5E9E5A')[k % 3])
        for a in (j * tau / 20 for j in range(20)):                        # the thread that holds it
            p.sheet([[((106 + side * w) * cos(a) - s * sin(a), (106 + side * w) * sin(a) + s * cos(a), 8.5 + up) for side, up in ((-1, 0), (0, h), (1, 0))]
                     for s, w, h in ((-10, 1, 0), (-6.5, 2.6, .5), (6.5, 2.6, .5), (10, 1, 0))], COTTON)
    p.stand()
    for k in range(8):
        long, light, dark = (500, '#E06754', '#B94A3A') if k % 2 == 0 else (320, teal, '#417B85')
        for side, paint in ((1, light), (-1, dark)):
            tip, hip = ((r * cos(b), r * sin(b)) for r, b in ((long, k * tau / 8), (120, k * tau / 8 + side * pi / 8)))
            pad(p, [(0, 0), tip, hip][::1 if side > 0 else -1], [(0, 6.95), (3, 8.8)], paint)


# ---------- mats with a rubber edge ----------

def tray(p, line, margin, paint):
    """A moulded edge: thin outside, so that nobody trips, with fine ribs up the slope and a lip around what lies inside."""
    ribs = [(margin * (.16 + .15 * k) + i, z + 1.7 * k) for k in range(4) for i, z in ((0, 3.2), (1.6, 4.6), (4, 4.4))]
    skin(p, line, [(0, -1), (0, 1), (1.5, 2.2), *ribs, (margin - 8, 10.2), (margin - 4.5, 10.8), (margin - 1, 10.2), (margin, 8.6), (margin, 4), (margin + 20, 4)], paint)


@draw('tv-room/doormat')
def door_mat(p: Prop):
    """Ribs of stiff grey pile in a black rubber tray."""
    w, d, rubber, count = p.size.x, p.size.y, ('#2F333B', 'rubber'), 23
    line = lambda i: oblong(w - 2 * i, d - 2 * i, 28 - i * .4, 5)
    tray(p, line, 54, rubber)
    lay(p, 5.6, rubber, line(54))
    for k in range(count):
        rib(p, 60 - w / 2, w / 2 - 60, (k - (count - 1) / 2) * (d - 120) / count, 21, 5, 13.6, '#494E54')


@draw('door_mat')
def school_mat(p: Prop):
    """The mat at the school's garden doors: a rubber edge, a raised frame, ribs that scrape the shoes, and a paper boat."""
    ink, paper, fold, teal, stripe, ground = '#2B2926', '#FBF6E8', '#DDD3B8', '#417B85', '#356A76', '#33504B'
    line = lambda i: oblong(1860 - 2 * i, 1000 - 2 * i, 30 - i * .2, 5)
    tray(p, line, 60, ('#2C4541', 'rubber'))
    band(p, line(60), line(90), teal, 5, 10.6, 9)
    pad(p, line(90), [*shoulder(6, 5, 8.6), (8, 8.6)], ground)
    for x in (500, 560, 620, 680, 740, 800):
        for side in (-1, 1):
            p.stand((side * x, 0, 0), turned(z=90))
            rib(p, -380, 380, 0, 20, 8, 10.8, stripe)
    p.stand()
    at = lambda *points: [((a - .5) * 660, b * 660 - 240) for a, b in points]
    pad(p, soft(grown(at((.2, 0), (.8, 0), (1, .27), (.7, .22), (.5, .62), (.3, .22), (0, .27)), 6), 5, 3, closed=True), [(0, 8.6), (1, 9.4)], ink)
    hull = grown(at((.2, 0), (.5, 0), (.8, 0), (1, .27), (.7, .22), (.5, .27), (.3, .22), (0, .27)), -6)
    sail = grown(at((.3, .22), (.5, .27), (.7, .22), (.5, .62)), -6)
    for part, paint in ((hull[:2] + hull[5:], paper), (hull[1:6], paper), ([sail[0], sail[1], sail[3]], paper), (sail[1:], fold)):
        pad(p, part, [(0, 9.4), (2.4, 10.8)], paint)


# ---------- rugs with straight sides ----------

@draw('dining-room/rug')
def table_rug(p: Prop):
    """The good rug under the table: a red border with a rolled edge, a carved ribbon with a flower in each corner, and tassels at both ends."""
    pink, red = '#FDA28B', '#AF4E40'
    w, d = p.size.x, p.size.y - 92
    line = lambda i: oblong(w - 2 * i, d - 2 * i, max(12 - i * .2, 4), 4)
    skin(p, line, [(2, 0), (0, 2), (0, 5), (1.6, 7.6), (5, 9), (9, 8.6), (12, 6.6), (13, 4)], red)
    band(p, line(13), line(35), red, 4, 8.6)
    skin(p, line, [(35 + i, z) for i, z in shoulder(8, 4, 8.4)] + [(52, 8.4)], pink)

    def ribbon(i, wide=w / 2 - 170, deep=d / 2 - 170, r=120):              # its corners are cut out round
        a = degrees(asin(i / (r + i)))
        return [q for k, (x, y) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))) for q in arc((x * wide, y * deep), r + i, 270 - a + 90 * k, 180 + a + 90 * k, 12)]
    lay(p, 8.4, pink, line(52), ribbon(-30))
    skin(p, ribbon, [(-30, 8.4), (-26, 8), (-23, 5.4), (-21, 5.4), (-18, 8), (-12, 9.2), (12, 9.2), (18, 8), (21, 5.4), (23, 5.4), (26, 8), (30, 8.4)], pink)
    lay(p, 8.4, pink, ribbon(30))
    for x, y in ((1, 1), (-1, 1), (-1, -1), (1, -1)):
        flower(p, x * (w / 2 - 158), y * (d / 2 - 158), 8, ((8, 4, .5), (20, 9.5, 1), (32, 12.5, 1), (42, 12, 1), (50, 8, .8), (54, 3, .2)), 8.2, 10.4, pink)
    for out in (-1, 1):
        fringe(p, w - 16, out * d / 2, out, 52, COTTON)


@draw('lisas-room/rug')
def soft_rug(p: Prop):
    """A deep plush rug: a fat piped edge, and a scalloped ribbon carved into the pile."""
    rose, deep, piping = '', deeper(p, .2), (deeper(p, .14)[0], 'velvet')
    w, d = p.size.x, p.size.y
    line = lambda i: oblong(w - 2 * i, d - 2 * i, max(36 - i * .4, 8), 8)
    p.tube([(x, y, 3.6) for x, y in line(7.8)], 7.8, piping, 12, closed=True, ref=(0, 0, 1))
    inset = 118.2                                                          # here 48 scallops fit, and one lies on every corner
    round_it = np.array([(w / 2 - inset, 0), *oblong(w - 2 * inset, d - 2 * inset, 90, 10), (w / 2 - inset, 0)])
    way = np.append(0, np.cumsum(np.linalg.norm(np.diff(round_it, axis=0), axis=1)))
    even = [tuple(np.interp(k / 384 * way[-1], way, round_it[:, i]) for i in (0, 1)) for k in range(384)]
    wave = [tuple(Vector(a).lerp(Vector(b), 24 * abs(sin(pi * k / 8)) ** .8)) for k, (a, b) in enumerate(zip(even, grown(even, 1)))]
    scallops = lambda i: grown(wave, -i)
    skin(p, line, [(11, 2), (13, 7), (18, 10.7), (25, 12), (38, 12)], rose)
    lay(p, 12, rose, line(38), scallops(-20))
    for to in (1, -1):                                                     # a groove on each side of the ribbon
        skin(p, scallops, [(-20 * to, 12), (-17 * to, 7), (-14 * to, 7), (-11 * to, 10.6)][::to], deep)
    skin(p, scallops, [(-11, 10.6), (-7.5, 12.4), (0, 13), (7.5, 12.4), (11, 10.6)], rose)
    lay(p, 12, rose, scallops(20))


@draw('upstairs-hall/rug')
def rag_rug(p: Prop):
    """A rag rug from a hand loom: every row is a strip of cloth that turns around at the side, and the cotton warp is knotted at both ends."""
    lo, hi = p.stand(turn=turned(z=90))                                    # drawn with its two ends along y
    w, d = hi.x - lo.x, hi.y - lo.y - 92
    bow = lambda x, y: 2.4 * sin(x * .011 + y * .004) + 1.2 * sin(x * .027 + y * .013)
    rows = [(36, ''), (36, ''), (25, deeper(p, .24)), (25, ''), (25, deeper(p, .24))]
    rows += [(25, '')] * round((d - 294) / 25) + rows[::-1]
    y = -d / 2
    for k, (deep, paint) in enumerate(rows):
        deep *= d / sum(row for row, _ in rows)
        rib(p, -w / 2 + 2 + 2 * sin(k * 2.1), w / 2 - 2 - 2 * sin(k * 1.3), y + deep / 2, deep, 0, 9.6 if deep > 30 else 8.4, paint, bow, 9)
        y += deep
    for out in (-1, 1):
        fringe(p, w - 14, out * d / 2, out, 26, COTTON)
