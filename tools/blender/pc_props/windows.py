"""The windows of the house, with their curtain poles and curtains.

Behind a window the game keeps the glass and a brown rail that rises with it (godot/lib/window_sash.gd), so nothing here
goes deeper into the opening than y = 54. The curtains of three windows are real cloth in the game
(godot/lib/interact/cloth.gd). It hangs 5 cm in front of the back of the drawn one, and it slides: what holds the drawn
curtain on its pole belongs to the curtain, not to the pole.
"""
from math import exp, pi, radians, sin, tau

import numpy as np
from mathutils import Vector

from . import draw
from .kit import Prop, arc, curve, oblong, soft, turned

# The game takes the painted glints off a frame and lets the glass draw them, so that they rise with the window
# (godot/lib/pc_detail.gd). It can do that only while the frame has one surface: a frame uses its old paints and no new ones.
LIGHT, PLAIN, DEEP = '#BFB6FC', '#A69ADC', '#8F72B7'
FRONT = turned(x=90)                       # a plate drawn flat stands up and looks at -y


# ---------- wood ----------

def inset(ring, by):
    """An outline of (a, b) points, moved inwards everywhere by the same way."""
    q = np.array(ring)
    along = np.roll(q, -1, 0) - q
    out = np.stack((along[:, 1], -along[:, 0]), 1) / np.linalg.norm(along, axis=1)[:, None]
    if np.sum(q[:, 0] * np.roll(q[:, 1], -1) - np.roll(q[:, 0], -1) * q[:, 1]) < 0:
        out = -out
    both = out + np.roll(out, 1, 0)
    return q - by * 2 * both / np.sum(both * both, 1)[:, None]


def board(p, a, b, out, profile, paint, mitre=(0, 0)):
    """A length of moulded wood on the window's face, from a to b, both (x, z). profile: once around its cut end, as (how far
    towards `out`, y). mitre: how much longer each end gets on the way out. A joint shows as a fine line."""
    a, b, out = (Vector((q[0], 0, q[1])) for q in (a, b, out))
    way, small, rings = (b - a).normalized(), inset(profile, .8), []
    for end, sign, k, back in ((a, -1, mitre[0], 0), (a, -1, mitre[0], .8), (b, 1, mitre[1], .8), (b, 1, mitre[1], 0)):
        rings.append([end + way * sign * (k * i - back) + out * i + Vector((0, j, 0)) for i, j in (profile if back else small)])
    p.loft(rings, paint)


def beading(p, hole, profile, paint):
    """Four mitred lengths around an opening. profile: (how far from the opening's edge, y)."""
    x0, x1, z0, z1 = hole
    for a, b, out in (((x0, z0), (x0, z1), (-1, 0)), ((x1, z0), (x1, z1), (1, 0)), ((x0, z0), (x1, z0), (0, -1)), ((x0, z1), (x1, z1), (0, 1))):
        board(p, a, b, out, profile, paint, (1, 1))


def casing(w, front, relief):
    """The cut end of the moulding around a window: a bead at the opening, a flat field, a raised band, a step to the wall."""
    return soft([(0, 70), (0, front + relief * .5), (w * .2, front + relief * .5), (w * .2, front + relief), (w * .64, front + relief), (w * .7, front),
                 (w, front), (w, front + 34), (w * .88, front + 34), (w * .88, 70)], [w * k for k in (0, .09, .07, .01, .09, .1, .12, .05, .01, 0)], 4, True)


def surround(p, hole, wide, front, nose, relief=10, sill=26):
    """What stays when a window opens: a mitred moulding on three sides, a sill board with a round nose, and an apron below.
    hole: (left, right, bottom, top) of its inner edge. wide: the same four, how wide the wood is."""
    (x0, x1, z0, z1), (left, right, low, high) = hole, wide
    board(p, (x0, z0), (x0, z1), (-1, 0), casing(left, front, relief), PLAIN, (0, high / left))
    board(p, (x1, z0), (x1, z1), (1, 0), casing(right, front, relief), PLAIN, (0, high / right))
    board(p, (x0, z1), (x1, z1), (0, 1), casing(high, front, relief), PLAIN, (left / high, right / high))
    p.box(((x0 - left + x1 + right) / 2, (nose + 70) / 2, z0 - sill / 2), (x1 - x0 + left + right + 28, 70 - nose, sill), sill * .45, LIGHT, steps=5)
    w = low - sill
    if w > 8:
        ogee = [(0, 70), (0, front + 1), (4, front + 1), (12, front + relief), (w * .7, front + relief), (w * .76, front + 3), (w, front + 3), (w, 70)]
        board(p, (x0 - left + 5, z0 - sill), (x1 + right - 5, z0 - sill), (0, -1), soft(ogee, [0, 2, 3, 6, 3, 4, 5, 0], 4, True), PLAIN)


def sash(p, hole, wide, y0, y1, bead=12):
    """The frame of one pane: stiles that run through, rails between them, and beads that hold the glass."""
    (x0, x1, z0, z1), (left, right, low, high) = hole, wide
    y, thick = (y0 + y1) / 2, y1 - y0
    plank = lambda w: [(a + w / 2, y + b) for a, b in oblong(w, thick, 4, 3)]
    board(p, (x0 - bead, z0 - low), (x0 - bead, z1 + high), (-1, 0), plank(left - bead), LIGHT)
    board(p, (x1 + bead, z0 - low), (x1 + bead, z1 + high), (1, 0), plank(right - bead), LIGHT)
    board(p, (x0 - bead, z0 - bead), (x1 + bead, z0 - bead), (0, -1), plank(low - bead), LIGHT)
    board(p, (x0 - bead, z1 + bead), (x1 + bead, z1 + bead), (0, 1), plank(high - bead), LIGHT)
    beading(p, hole, soft([(0, y1 - 5), (0, y0 + 10), (bead * .4, y0 + 5), (bead + 1, y0 + 3), (bead + 1, y1 - 3)], [2, 2, 4, 0, 0], 3, True), PLAIN)


def stop(p, hole, y, wide):
    """The slim bead that keeps the front sash in its groove, all around the opening."""
    x0, x1, z0, z1 = hole
    beading(p, (x0 + wide, x1 - wide, z0 + wide, z1 - wide), soft([(0, y - 1), (0, y - wide * .5), (wide * .6, y - wide * 1.1), (wide, y - wide * 1.1), (wide, y - 1)], [0, 1, 4, 0, 0], 3, True), PLAIN)


def slider(p, hole, wide, front, nose, sashes, rail, white):
    """A window of two sashes that slide past each other: the left one runs in front. sashes: (left, right, the widths of its
    two stiles, y0, y1). White: the crescent that locks them together, the pull, and the ribs they run on."""
    surround(p, hole, wide, front, nose)
    x0, x1, z0, z1 = hole
    for a, b, left, right, y0, y1 in sashes:
        sash(p, (a + left, b - right, z0 + rail, z1 - rail), (left, right, rail - 1, rail - 1), y0, y1)
        for z in (z0 + 2.5, z1 - 2.5):
            p.box(((x0 + x1) / 2, (y0 + y1) / 2, z), (x1 - x0 - 2, 5, 7), 2, white)
    left, edge, wood, _, y, _ = sashes[0]
    stop(p, hole, y, 10)
    z, x, behind = (z0 + z1) / 2, edge - 26, sashes[1][4]
    keeper = min(17, sashes[1][0] + sashes[1][2] - edge + 3)                  # it stands on what shows of the other sash
    p.slab((x, y - 2.5, z), oblong(27, 92, 12), 7, 2.4, white, FRONT)
    p.slab((x, y - 5, z), soft([(0, -17), *arc((0, 0), 34, -62, 62, 12), (0, 17)], 5, closed=True), 6, 2, white, FRONT)
    p.box((edge + 2 + keeper / 2, (y + behind) / 2 - 3, z), (keeper, behind - y + 8, 42), 5, white)
    p.slab((x, y - 11, z + 17), soft([(-11, -24), (11, -24), (7, 34), (-7, 34)], [10, 10, 6, 6], closed=True), 8, 3, white, FRONT)
    p.turn((x, y - 14, z), soft([(8, 0), (8, 3), (0, 4.5)], 2.5), white, FRONT, 24)
    p.turn((left + (wood - 12) / 2, y, z), soft([(16, -1), (16, 5), (12, 7), (9, 1.5), (0, 1)], [0, 2.5, 2.5, 3, 0], 3), white, FRONT, 40, (1, 2.7))


def fastener(p, x, y, z, paint):
    """What locks a sash window: a lever turns its cam under a hook on the upper sash. y: of its pivot. z: the top of both rails."""
    p.slab((x, y, z + 2), oblong(66, 19, 8), 4, 1.3, paint)
    p.slab((x, y, z + 7), soft([(-7, -2), *arc((0, 0), 21, 165, 40, 8), (7, -2)], 2, closed=True), 4, 1.2, paint)
    p.turn((x, y, z + 3), soft([(0, 0), (9, 0), (9, 11), (6, 13.5), (0, 14)], [0, 0, 2.5, 3, 0], 3), paint, n=28)
    p.slab((x, y, z + 12), soft([(-9, -6), (6, -7), (44, -3.5), (44, 3.5), (6, 7), (-9, 6)], 4, closed=True), 4.5, 1.8, paint, turned(z=-10))
    p.ball((x + 46, y - 8, z + 12), 6, paint)
    p.slab((x, y + 26, z + 2), oblong(48, 18, 6), 4, 1.3, paint)
    p.box((x, y + 24.5, z + 7), (34, 4, 12), 1.4, paint)
    p.box((x, y + 21, z + 11.4), (34, 11, 3), 1.2, paint)


def lift(p, x, y, z, paint):
    """A hook to pull a sash up by: the fingers go under its lip. y, z: where its plate lies on the sash, and its lower edge."""
    p.slab((x, y - 1.5, z + 8), oblong(74, 16, 7), 3, 1.1, paint, FRONT)
    under = curve([(2.8, 1), (2.8, 10), (5, 15.5), (10.5, 17.5), (15.5, 14.5), (17.5, 6)], 4)
    p.sheet([[(x + side * (23 - 6 * (i / 20) ** 8), y - out, z + up) for side in (-1, 1)] for i, (out, up) in enumerate(under)], paint, 2.8)
    for side in (-1, 1):
        p.screw((x + side * 30, y - 2.8, z + 8), 4, paint, FRONT, False)
        p.box((x + side * 30, y - 5, z + 8), (6, 1, 1.2), 0, DEEP, turned(y=35 * side))


def glints(p, spots, paint):
    """The painted glints on the glass. The game looks for exactly this shape: flat strips of one face for each side.
    spots: the box of each strip, its y, and how wide it is."""
    for x0, z0, x1, z1, y, w in spots:
        way = Vector((x1 - x0, z1 - z0)).normalized()
        a, b, side = Vector((x0, z0)), Vector((x1, z1)), Vector((way.y, -way.x)) * w * way.y
        a, b = a + Vector((0, abs(side.y))), b - Vector((side.x, 0))
        for one, two, y in ((Vector((0, 0)), side, y), (side, Vector((0, 0)), y + .3)):
            p.sheet([[(q.x + o.x, y, q.y + o.y) for o in (one, two)] for q in (a, b)], paint)


def pole(p, reach, y, z, r, ball, cups=(), long=1):
    """A round curtain pole with a turned knob on each end, and a collar at each bracket. long: the length of a knob, as a
    share of its width."""
    knob = soft([(0, -2), (r + 6, -2), (r + 6, 9), (r - 4, 11), (r - 5, 17)], 3) + [(a, 16 + (b + ball) * long) for a, b in arc((0, 0), ball, -58, 90, 14)]
    start = reach - ball * 2 * long - 16
    p.tube([(-start - 4, y, z), (start + 4, y, z)], r, DEEP, 32, caps=False)
    for side in (-1, 1):
        p.turn((side * start, y, z), knob, DEEP, turned(y=90 * side), 36)
    for x in cups:
        p.turn((x, y, z), soft([(r - 2, -14), (r + 6, -14), (r + 6, 14), (r - 2, 14)], 4), DEEP, turned(y=90), 32)


# ---------- cloth ----------

def ease(t):
    """From 0 to 1, slow at both ends."""
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def drape(p, left, right, foot, top, back, deep, paint, folds, seed=0, per=10, rows=16, heading=0, printed=None):
    """A curtain in soft folds, round in front with a narrow valley between them, and a doubled hem. left, right, deep: its
    edges and how far the folds stand out, at a height. foot: the height of the hem, at a share of the width. heading: how far
    below its top edge a tape gathers it. printed: the place in its picture, for a share of the cloth's length and a height.
    Answers where the folds are, as shares of the width."""
    n, share = len(folds), np.concatenate(([0], np.cumsum(folds))) / sum(folds)
    j = np.arange(n * per + 1) / per
    k = np.minimum(j.astype(int), n - 1)
    low, t = np.array([foot(s) for s in np.interp(j, np.arange(n + 1), share)]), j - k
    heights = [0, 41, 45, 52, *np.linspace(100, top - heading * 2.6, rows)]
    heights += [top - heading * q for q in (1.9, 1.35, 1.1, .9, .6, .25, 0)] if heading else []
    inner = np.concatenate(([0], np.ones(n - 1), [0]))
    grid = []
    for h in heights:
        z, i = low + h * (top - low) / top, np.arange(n + 1)
        at = share + inner * np.interp(h, [0, top], [1, .35]) * .035 * np.sin(h / 260 + 2.1 * i + seed)
        floor = inner * .42 * (.5 + .5 * np.sin(h / 310 + 2.6 * i + seed)) ** 1.5                 # some valleys are only shallow
        u = at[k] + (at[k + 1] - at[k]) * (t - .105 * np.sin(2 * pi * t))
        size = 1 - .13 * (1 + np.sin(h / 230 + 2.3 * k + seed))
        ground = floor[k] + (floor[k + 1] - floor[k]) * t
        out = np.array([deep(q) for q in z]) * size * (ground + (1 - ground) * np.maximum(np.sin(pi * t), 0) ** .85) + (1.6 if h < 43 else 0)
        if heading:
            out *= 1 - .5 * exp(-((top - h) / heading - 1) ** 2 * 40)
        l, r = (np.array([side(q) for q in z]) for side in (left, right))
        grid.append(np.stack((l + (r - l) * u, back - out, z), 1))
    # Its back lies straight behind its front. A thickness along the normals would come out again in a narrow valley.
    start, first, wide, behind = len(p.points), len(p.polys), n * per + 1, np.array((0, 2.4, 0))
    p.loft([[*row, *(row + behind)[::-1]] for row in grid], paint, caps=False)
    p.sheet([grid[0] + behind, grid[0]], paint)
    p.sheet([grid[-1], grid[-1] + behind], paint)
    if printed:                     # the print follows the cloth into its folds
        along = [np.concatenate(([0], np.cumsum(np.hypot(*np.diff(row[:, :2], axis=0).T)))) for row in grid]
        there = [(i, q) for i in range(len(grid)) for q in (*range(wide), *range(wide)[::-1])] + [(i, q) for i in (0, 0, -1, -1) for q in range(wide)]
        there = [(along[i][q] / along[i][-1], grid[i][q][2]) for i, q in there]
        for f in range(first, len(p.polys)):
            p.uvs[f] = [Vector(printed(*there[v - start])) for v in p.polys[f]]
    return [(share[i] + share[i + 1]) / 2 for i in range(n)]


def tab_curtain(p, x0, x1, top, back, loop, paint, folds, wide=36):
    """A curtain that hangs from its pole by buttoned loops, one on each fold. loop: (front, back, top) of the loops. The folds
    are chosen so that a bracket stands between two loops."""
    crests = drape(p, lambda z: x0, lambda z: x1, lambda s: 0, top, back, lambda z: 11 + 22 * ease(1.25 * (1 - z / top)) ** .7, paint, folds, x0)
    y0, y1, z1 = loop
    r, front = (y1 - y0) / 2, back - 10
    for s in crests:
        x = x0 + (x1 - x0) * s
        over = arc(((y0 + y1) / 2, z1 - r), r, 180, 0, 10)
        path = [(front - 2, top - 44), (front - 2, top - 14), *over, (y1, z1 - r - 14), (back + 1, top - 12)]
        p.tube([(x, y, z) for y, z in curve(path, 2)], wide / 2, paint, 14, flat=1.9 / wide * 2)
        p.turn((x, front - 3, top - 26), soft([(8.5, -1), (8.5, 3), (6, 4), (5, 2.6), (0, 2.6)], 1.2, 2), paint, FRONT, 20)


def tied_curtain(p, side, paint, band):
    """One of Lisa's curtains: it falls from the rail, a padded band gathers it and holds it on a peg in the wall, and it opens
    again below. side: -1 left, 1 right."""
    lean = lambda z: (5 + 15 * max(0, 1 - z / 800)) * (side > 0)
    outer = lambda z: side * (738 - 14 * exp(-((z - 815) / 230) ** 2) + lean(z))
    inner = lambda z: side * (524 - (87 * ease((z - 815) / 430) if z > 815 else 78 * ((815 - z) / 755) ** 1.2) + lean(z))
    foot = lambda s: 3 + 30 * max(0, (.3 - s) / .3) ** 2 + 92 * max(0, (s - .3) / .7) ** 2
    deep = lambda z: 13 + 4 * exp(-((z - 960) / 90) ** 2) + 4 * exp(-((z - 660) / 90) ** 2) + 12 * ease(1 - z / 640)
    folds = (1.2, .8, 1.15, .75, 1.25, .85)
    if side < 0:
        drape(p, outer, inner, foot, 1310, -31, deep, paint, folds, 0, 9, 20)
    else:
        drape(p, inner, outer, lambda s: foot(1 - s), 1310, -31, deep, paint, folds[::-1], 2, 9, 20)
    # The band runs around the cloth and around the peg, higher at the peg. Two fat rolls in front, flat behind.
    x, y, z, tilt = side * (627 + lean(815)), -38.5, 818, radians(14)
    line = [Vector(q) for q in soft([(-117, -11), (30, -11), (117, -8), (117, 8), (30, 11), (-117, 11)], [10, 80, 7, 7, 80, 10], 5, True)]
    line = [q.lerp(line[(i + 1) % len(line)], k / 7) for i, q in enumerate(line) for k in range(7 if (line[(i + 1) % len(line)] - q).length > 40 else 1)]
    rings = []
    for i, q in enumerate(line):
        way = (line[(i + 1) % len(line)] - line[i - 1]).normalized()
        out, tuck = Vector((way.y, -way.x)), (abs(q.x) / 117) ** 2
        ring = []
        for h in np.linspace(-1, 1, 17):
            fat = (3 + 8.5 * max(0, -out.y) + 3 * abs(out.x)) * abs(sin(pi * h)) ** .55
            ring.append((h * (52 - 7 * tuck), 1.5 + fat * (1 + .16 * tuck * sin(q.x / 5 + 2 * (h > 0)))))
        ring += [(44, -1.5), (-44, -1.5)]
        rings.append([Vector((x + side * (q.x + out.x * o), y + q.y + out.y * o, z + h + (q.x + out.x * o) * tilt)) for h, o in ring])
    p.loft(rings, band, closed=True)
    peg = (x + side * 107, 70, z + 107 * tilt)
    p.turn(peg, soft([(0, 0), (19, 0), (19, 4), (10, 9), (5, 12), (5, 122), (9, 126), (11.5, 133), (8, 141), (0, 143)], [0, 1.5, 3, 5, 3, 3, 4, 7, 6, 0], 2), PLAIN, FRONT, 20)


def scalloped_valance(p, paint):
    """The pink valance: seven puffed scallops below a gathered heading, with a cord along the hem. It goes around a board, back
    to the wall at both ends."""
    r, wide, front, wall = 26, 1660 / 7, -60, 66
    # From the middle to the wall. The points stand closer together where two scallops meet, with one point right there.
    s = .5 + np.arange(121) / 36
    along = wide * (s - .045 * np.sin(tau * s) - .5)
    many, half, turn, back = len(s), along[-1] + r, np.radians(np.linspace(0, 90, 7))[1:], np.linspace(front + r, wall, 9)[1:]
    x = np.concatenate((along, half - r + r * np.sin(turn), np.full(8, half)))
    y = np.concatenate((np.full(many, front), front + r - r * np.cos(turn), back))
    nx = np.concatenate((np.zeros(many), np.sin(turn), np.ones(8)))
    ny = np.concatenate((-np.ones(many), -np.cos(turn), np.zeros(8)))
    a = np.concatenate(([0], np.cumsum(np.hypot(np.diff(x), np.diff(y)))))
    x, y, nx, ny, a = (np.concatenate((s * v[:0:-1], v)) for v, s in ((x, -1), (y, 1), (nx, -1), (ny, 1), (a, -1)))
    end = ease((np.abs(a) - half + 34) / 30)                                 # 1 where it goes back to the wall
    t = np.abs((a / wide + .5) % 1 * 2 - 1)                                  # 0 in the middle of a scallop, 1 between two
    top = 1480 - 11 * t ** 6 * (1 - end) - 9 * end
    low = 1278 - 57 * (1 - t ** 2.4) ** .6 * (1 - end) - 6 * end
    pleat = .5 + .5 * np.sin(tau * a / 40 + 1.1 * np.sin(a / 53))
    puff = 19 * (1 - t ** 2.6) ** .55 * (1 - .55 * end)
    rows = []
    for v in (0, .012, .04, .08, .115, .135, .15, .165, .19, .23, .29, .37, .46, .56, .66, .76, .85, .92, .97, 1):
        if v < .14:                                                          # the frill above the tape
            out = (4 + 4 * pleat) * sin(pi * min(1, (v + .02) / .155)) ** .6
        else:
            out = puff * max(sin(pi * min(1, (v - .14) / .92) ** 1.2), 0) ** .7 + 4 * pleat * exp(-(v - .15) / .16) * ease((v - .135) / .04)
        rows.append((top + (low - top) * v, out))
    rows += [(top + (low - top) * v, np.full(len(a), out)) for v, out in ((.97, -9), (.6, -12), (.15, -11), (.02, -7))]       # the lining
    p.loft([[(x[i] + nx[i] * o[i], y[i] + ny[i] * o[i], z[i]) for z, o in rows] for i in range(len(a))], paint)
    z, out = rows[19]
    p.tube([(x[i] + nx[i] * (out[i] - 2), y[i] + ny[i] * (out[i] - 2), z[i] - 1) for i in range(0, len(a), 2)], 5, paint, 6)
    p.box((0, 10, 1449), (2 * half - 14, 118, 14), 3, paint)                 # the board, covered with the same cloth


# ---------- the windows ----------

@draw('tv-room/window frame and curtains', 'rumpus-room/window frame and curtains')
def wide_window(p: Prop):
    """The sliding window of the TV room and the den: a moulded frame on a deep sill, two sashes with a lock, and a pole."""
    white, lounge, cups = '#ECEDEE', len(p.pieces) > 1, (-814, 819)
    p.moving = ''
    slider(p, (-826, 814, 150, 1491), (58, 64, 70, 73), -46, -54, ((-826, -4, 80, 61, 4, 27), (-58, 812, 106, 76, 30, 53)), 78, white)
    glints(p, ((85, 745, 609, 1227, 41, 28), (123, 937, 526, 1302, 41, 29), (305, 495, 568, 741, 41, 22), (-578, 355, -115, 701, 16, 28), (-606, 1083, -280, 1283, 16, 24)), white)
    pole(p, 1250, -38, 1635, 20, 32, cups if lounge else (-835, 835))          # in the den it runs from cupboard to cupboard
    if lounge:
        for name, x0, x1, folds in (('curtain west', -1162, -730, (.94, 1.06, .95, 1.05, .9)), ('curtain east', 751, 1182, (.7, 1.2, .9, 1.06, .94))):
            p.moving = name
            tab_curtain(p, x0, x1, 1600, -64, (-61, -15, 1658), '#FEF3AB', folds)


@draw('maggies-room/sash window and curtains')
def nursery_window(p: Prop):
    """The same window, a little smaller, in the nursery. It looks the other way."""
    p.stand(turn=turned(z=180))
    p.moving = ''
    slider(p, (-777, 765, 128, 1279), (54, 60, 59, 61), -46, -54, ((-776, -4, 75, 57, 4, 27), (-54, 763, 99, 71, 30, 53)), 67, ('#ECEDEE', 'enamel'))
    pole(p, 1175, -40, 1402, 20, 32, (-1015, 1015))
    for name, x0, x1, folds in (('curtain east', -1092, -687, (1, 1.06, .74, 1.22, .92)), ('curtain west', 706, 1111, (.9, 1.1, .8, 1, 1.18))):
        p.moving = name
        tab_curtain(p, x0, x1, 1368, -60, (-63, -17, 1425), '', folds)


@draw('kitchen/window frame and curtains')
def kitchen_window(p: Prop):
    """The sash window over the sink: the lower sash slides up in front of the upper one. A fastener on the meeting rails, two
    lifts to pull it up by, and the corn curtains."""
    white, hole = '#FFFFFF', (-456, 508, 82, 1030)
    p.moving = ''
    surround(p, hole, (26, 24, 29, 28), -33, -45, 6, 29)
    sash(p, (-438, 483, 112, 544), (18, 25, 29, 59), -6, 16, 8)
    sash(p, (-438, 483, 603, 999), (18, 25, 59, 30), 20, 42, 8)
    stop(p, hole, -6, 6)
    glints(p, ((-299, 179, -21, 515, 22, 15), (81, 636, 348, 954, 44.5, 15), (150, 266, 317, 498, 44.5, 10), (82, 746, 253, 953, 44.5, 15), (-294, 732, -102, 896, 22, 15)), white)
    fastener(p, 22, 5, 603, white)
    for x in (-190, 235):
        lift(p, x, -6, 90, white)
    pole(p, 580, -43.5, 1121, 17, 32.5, long=.47)
    for piece in p.pieces[1:]:                   # they hang in front of the rail that the room puts on the pole
        p.moving = piece.ob.name
        x0, x1 = (313, 551) if 'east' in p.moving else (-533, -295)
        # The old print, once for each half of the height. A quarter more of it across, because the folds take that much cloth.
        drape(p, lambda z: x0, lambda z: x1, lambda s: 0, 1168, -61, lambda z: 13 + 10 * (1 - z / 1168), ('old', min(piece.printed)),
              (1.1, .8, 1.2, .9), x0, heading=38, printed=lambda s, z: (z / 585 - .969, .1 + 1.9 * s))


@draw('lisas-room/window frame and curtains')
def bedroom_window(p: Prop):
    """Lisa's window: two sliding sashes behind a pair of tied curtains and a puffed valance."""
    white = '#FFFFFF'
    slider(p, (-628, 607, 173, 1323), (57, 62, 48, 49), -19, -28, ((-627, 26, 81, 83, 18, 36), (-50, 604, 81, 81, 39, 54)), 76, white)
    glints(p, ((58, 760, 467, 1128, 47.5, 17), (58, 648, 467, 1016, 47.5, 17), (211, 306, 453, 533, 47.5, 10), (-478, 285, -70, 653, 27, 17), (-471, 913, -220, 1174, 27, 10)), white)
    for side in (-1, 1):
        tied_curtain(p, side, '#FEF3AB', '#FE6DB5')
    scalloped_valance(p, '#FE6DB5')
