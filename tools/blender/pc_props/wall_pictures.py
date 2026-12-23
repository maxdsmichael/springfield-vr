"""Pictures, posters and the pin board. Each is drawn as you see it on its wall: x to the right, z up, and it looks at -y."""
import math
from math import cos, pi, sin, tau

import bmesh
import numpy as np
from mathutils import Vector

from . import draw
from .kit import Prop, arc, curve, right_side_out, soft, turned

FRONT = turned(x=90)                       # a thing drawn flat stands up and looks at -y
BACK = turned(x=90, z=180)                 # ... at the wall
WEST, EAST, NORTH = (turned(z=a) for a in (-90, 90, 180))        # where in its room a picture looks
STEEL = ('#A9B0B8', 'steel')
PAPER = ('#F3EFE2', 'paper')
HARDBOARD = ('#8A5A2B', 'hardboard')


# ---------- what they share ----------

def inset(line, d):
    """A closed outline of (a, b) points, moved inwards by d. A negative d moves it outwards."""
    way = 1 if sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(line, line[1:] + line[:1])) > 0 else -1
    out = []
    for a, b, c in zip(line[-1:] + line[:-1], line, line[1:] + line[:1]):
        one, two = (Vector(b) - Vector(a)).normalized(), (Vector(c) - Vector(b)).normalized()
        side = Vector((-one.y - two.y, one.x + two.x))
        out.append(Vector(b) + side * (2 * d * way / max(side.length_squared, 1)))
    return out


def section(*points):
    """A moulding cut across: (how far in from the outside, y, how round) points, all the way around."""
    out = []
    for i, (a, b, r) in enumerate(points):
        out += soft([points[i - 1][:2], (a, b), points[(i + 1) % len(points)][:2]], [0, r, 0], 1 if r < 1.2 else 2 if r < 3 else 4)[1:-1]
    return out


def rails(p, outer, inner, profile, paint, r=5.0, gap=.5):
    """Four lengths of a moulding, mitred where they meet. Each is a piece of its own, so the grain turns at the joint.
    outer and inner: left, right, bottom and top of the frame and of its opening. profile: a section(). It is stretched to
    the width of each side. r: how round the outer corners are sanded. gap: how far the edges of the joint are eased."""
    wide, full, steps = max(u for u, _ in profile), [], 3 if r < 6 else 7
    for a, b in zip(profile, profile[1:] + profile[:1]):
        a, b = Vector(a), Vector(b)
        full.append(a)
        if (b - a).length > 4:             # a point just inside each end keeps a flat run flat up to its soft edge
            full += [a + (b - a).normalized() * .8, b - (b - a).normalized() * .8]
    eased = inset(full, gap)
    corners = [(Vector((outer[i], 0, outer[k])), Vector((inner[i] - outer[i], 0, inner[k] - outer[k]))) for i, k in ((0, 2), (1, 2), (1, 3), (0, 3))]
    for one, two in zip(corners, corners[1:] + corners[:1]):
        run, rings = (two[0] - one[0]).normalized(), []
        for (at, across), way in ((one, 1), (two, -1)):
            end = []
            for d in [0, gap, gap + .8, *(k for k in [r * i / steps for i in range(1, steps + 1)] + [r + 1] if k > gap + 1)]:
                a = max(0, (math.sqrt(max(0, 2 * r * r - d * d)) - d) / 2)
                cut = (r - math.sqrt(r * r - a * a)) / wide                   # how far the round corner takes the outside back here
                end.append([at + run * way * d + across * (u / wide + cut * max(0, 1 - u / min(wide, 4 * r)) ** 2) + Vector((0, y, 0))
                            for u, y in (full if d else eased)])
            rings += end[::way]
        p.loft(rings, paint)


def board(p, inner, y, paint, wire=None):
    """The back of a picture that somebody may take down. y: the outer face of the board, which lies in the rebate of the frame.
    Glazier's points hold it. wire: the height at which a wire hangs between two eyes."""
    x0, x1, z0, z1 = inner
    p.box(((x0 + x1) / 2, y - 1.5, (z0 + z1) / 2), (x1 - x0 + 20, 3, z1 - z0 + 20), 0, paint)      # its edge runs into the wood
    for k in range(3):
        for z, up in ((z0 - 8, 1), (z1 + 8, -1)):
            p.slab((x0 + (x1 - x0) * (.17 + .33 * k), y + .5, z), [(-7, 0), (7, 0), (0, 16 * up)], 1, .3, STEEL, FRONT)
    if wire:
        ends = [(x, y + 3, wire) for x in (x0 - 2, x1 + 2)]
        for x, side in ((x0 - 2, -1), (x1 + 2, 1)):
            eye(p, (x, y + 3, wire), (side, 0, 0), 4.5, STEEL)
        middle = Vector(((x0 + x1) / 2, y + 3, wire - 26))
        cable(p, curve([ends[0], Vector(ends[0]).lerp(middle, .5) - Vector((0, 0, 7)), middle, Vector(ends[1]).lerp(middle, .5) - Vector((0, 0, 7)), ends[1]], 6), 1.3, STEEL)


def eye(p, at, into, r, paint):
    """A screw eye: a ring of wire around `at`, and the end that goes into the wood on the side `into`."""
    at, into = Vector(at), Vector(into)
    side = Vector((0, 0, 1)) if abs(into.z) < .5 else Vector((1, 0, 0))
    p.tube([at + (into * cos(a) + side * sin(a)) * r for a in (tau * k / 16 for k in range(16))], r * .3, paint, 8, closed=True)
    p.tube([at + into * r, at + into * (r * 1.5), at + into * (r * 2.4)], [r * .34, r * .46, r * .4], paint, 8)


def cable(p, path, r, paint):
    """Picture wire: two strands twisted around each other."""
    path = [Vector(q) for q in path]
    steps, along = [path[0]], [0.0]
    for a, b in zip(path, path[1:]):
        n = max(1, round((b - a).length / (r * 3)))
        steps += [a.lerp(b, k / n) for k in range(1, n + 1)]
        along += [along[-1] + (b - a).length / n * k for k in range(1, n + 1)]
    for half in (0, pi):
        strand = []
        for i, q in enumerate(steps):
            way = (steps[min(i + 1, len(steps) - 1)] - steps[max(i - 1, 0)]).normalized()
            one = way.cross(Vector((0, 1, 0))).normalized()
            turn = along[i] / (r * 14) * tau + half
            strand.append(q + (one * cos(turn) + way.cross(one) * sin(turn)) * r * .8)
        p.tube(strand, r, paint, 5)


def layer(p, outline, back, front, paint, r=.8):
    """A shape cut out of card and laid into a picture. outline: (x, z) points. Its face looks at -y and has a soft edge."""
    # The last ring lies just inside the edge, so that the big flat face does not take the light like a pillow.
    p.loft([[(q[0], y, q[1]) for q in inset(list(outline), d)] for d, y in ((0, back), (0, front + r), (r * .3, front + r * .3), (r, front), (r + .6, front))], paint)


def puff(p, outline, y, high, paint, sunk=0.0, middle=None):
    """A padded shape: its edge rises steeply from the plane y, its middle stands `high` in front of it. sunk: how far the edge
    goes on behind that plane, for a shape on a bent ground."""
    line = [Vector(q) for q in outline]
    middle = Vector(middle) if middle else sum(line, Vector((0, 0))) / len(line)
    rings = [[(q.x, y + sunk, q.y) for q in line]] if sunk else []
    for k in (1, .985, .93, .8, .55, .25):
        rings.append([(q.x, y - high * swell(k), q.y) for q in (middle.lerp(q, k) for q in line)])
    p.loft(rings, paint)


def swell(k):
    """How high a padded shape is, k of the way from its middle to its edge."""
    return math.sqrt(max(0, 1 - k ** 2.6))


def ring(at, r, n=36):
    """The outline of a disc, or of an oval if r is two radii."""
    a, b = r if isinstance(r, tuple) else (r, r)
    return [(at[0] + a * cos(tau * k / n), at[1] + b * sin(tau * k / n)) for k in range(n)]


def pin(p, at, wide, paint, lean=(0, 0)):
    """A push pin: a collar, a waist and a head `wide` across. It leans a little, as a thumb left it."""
    s = wide / 2
    p.turn(at, lathed((s, 0, 0), (s, .3 * s, .12 * s), (.6 * s, .5 * s, .2 * s), (.5 * s, 1.0 * s, .3 * s), (.62 * s, 1.5 * s, .2 * s), (.92 * s, 1.7 * s, .15 * s), (.92 * s, 2.05 * s, .22 * s), (0, 2.12 * s, 0)),
           paint, turned(x=lean[0], z=lean[1]) @ FRONT)


def lathed(*points):
    """A line for turn(): (radius, height, how round) points, from the bottom up."""
    return soft([q[:2] for q in points], [q[2] for q in points], 3)


def place(p, slot, flat=lambda corners: True):
    """How the old picture lies on its surface: a function that answers the place in the picture for a flat point (x, z).
    flat: which old faces lie flat, if some of them are bent."""
    piece, back = p.pieces[0], p.placed.inverted()
    mesh, at, on = piece.ob.data, [], []
    for f in mesh.polygons:
        corners = [back @ piece.points[v] for v in f.vertices]
        if f.material_index == piece.used[slot] and flat(corners):
            at += [(q.x, q.z, 1) for q in corners]
            on += [mesh.uv_layers.active.data[i].uv[:] for i in f.loop_indices]
    fit = np.linalg.lstsq(np.array(at), np.array(on), rcond=None)[0]
    return lambda x, z: Vector(np.array((x, z, 1)) @ fit)


def leaf(p, grid, bend, front, back, thick=.7, spot=None):
    """A sheet of paper. grid: rows of flat points (x, z) from the bottom up, each from left to right. bend: where such a point
    lies in space. spot: the place() of the picture on its front. Both faces are cut along the same diagonals: across a
    lifted corner the back of a thin sheet would come through its front otherwise."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new('UVMap')
    found = [p.pieces[0].find(paint) if isinstance(paint, str) else None for paint in (front, back)]
    plain = [at[1] if at and at[1] else (0, 0) for at in found]              # where its colour lies in the sheet of colours
    face = [[bm.verts.new(bend(*q)) for q in row] for row in grid]
    flat = {v: q for row, line in zip(face, grid) for v, q in zip(row, line)}
    high, wide = len(grid), len(grid[0])
    cells = [(i, j) for i in range(1, high) for j in range(1, wide)]
    for i, j in cells:
        bm.faces.new((face[i - 1][j - 1], face[i - 1][j], face[i][j], face[i][j - 1]))
    bm.normal_update()
    rear = [[bm.verts.new(v.co - v.normal * thick) for v in row] for row in face]
    for i, j in cells:
        bm.faces.new((rear[i - 1][j - 1], rear[i][j - 1], rear[i][j], rear[i - 1][j])).material_index = 1
    rim = [(0, j) for j in range(wide)] + [(i, wide - 1) for i in range(1, high)] + [(high - 1, j) for j in range(wide - 2, -1, -1)] + [(i, 0) for i in range(high - 2, 0, -1)]
    for (a, b), (c, d) in zip(rim, rim[1:] + rim[:1]):
        bm.faces.new((face[a][b], rear[a][b], rear[c][d], face[c][d])).material_index = 1
    right_side_out(bm)
    for f in bm.faces:
        for c in f.loops:
            c[uv].uv = plain[1] if f.material_index else spot(*flat[c.vert]) if spot else plain[0]
    for v in bm.verts:
        v.co = p.placed @ v.co
    p.add(bm, faces=lambda f: back if f.material_index else front, piece=0)


def held(pins, high=2.2, reach=70):
    """How far a poster stands off its wall: pressed flat at its pins, a little hollow between them."""
    return lambda x, z: high * (1 - math.exp(-min((x - a) ** 2 + (z - b) ** 2 for a, b in pins) / reach ** 2))


# ---------- framed pictures ----------

@draw('tv-room/sailboat picture')
def sailboat(p: Prop):
    """The picture over the couch: a wide plain moulding, and a twisted wire over a nail that was driven in at a slant."""
    wood, dark, iron = '#C9904F', '#181A1D', '#4B5C7C'
    p.keep('')
    p.stand(turn=WEST)
    opening = (-382.6, 382.7, 74.4, 580.6)
    rails(p, (-450, 450, 0, 655), opening, section((0, 22, 2), (0, -21, 9), (11, -31, 9), (43, -31, 6), (55, -24, 3), (59, -24, .8), (59, -20, .8),
                                                   (69, -15, 1.5), (70, -13, 1.5), (70, 2, 0), (61, 2, 0), (61, 22, 1)), wood)
    board(p, opening, 18, ('old', 2))
    slant = turned(x=-16)                    # of the nail: its head is higher than its point
    hang = Vector((6.5, -4.5, 728))          # where the wire lies on it
    way = slant @ Vector((0, -1, 0))
    p.tube([hang + way * -36, hang + way * -34, hang + way * 18], [1.5, 3.4, 3.4], iron, 14)
    p.turn(hang + way * 15, lathed((3, -1, 0), (8, 0, 1), (19, 3.4, 1), (20.3, 4.4, .8), (20.3, 6.6, 1), (18.6, 8, 1), (10, 9.2, 4), (0, 9.6, 0)), iron, slant @ FRONT, 40)
    feet = [Vector((hang.x + side * 96, -4.5, 661)) for side in (-1, 1)]
    for foot in feet:
        eye(p, foot, (0, 0, -1), 7, iron)
    over = [hang + Vector((5.6 * cos(a), 0, 5.6 * sin(a))) for a in (pi * .8, pi * .5, pi * .2)]
    ways = [(top - foot).normalized() for foot, top in ((feet[0], over[0]), (feet[1], over[2]))]
    loops = [curve([foot + way * a + Vector((0, y, 0)) for a, y in ((17, 1.5), (10, 4), (4.5, 3), (2.6, 0), (4.5, -3), (10, -4), (17, -1), (26, 0))], 3) for foot, way in zip(feet, ways)]
    cable(p, [*loops[0], *over, *loops[1][::-1]], 1.7, dark)
    for foot, way in zip(feet, ways):        # the end of the wire, wound around itself
        one = way.cross(Vector((0, 1, 0)))
        p.tube([foot + way * (12 + 16 * k / 40) + (one * cos(k * .8) + Vector((0, 1, 0)) * sin(k * .8)) * 4 for k in range(41)], 1.2, dark, 6)


@draw('dining-room/still life picture')
def still_life(p: Prop):
    """A gallery frame: a round bead outside, a deep scoop that catches the light, and a thin gilded slip around the canvas."""
    wood = '#BB6304'
    p.keep('')
    p.stand(turn=WEST)
    opening = (-493.1, 493.2, 66.8, 633.2)
    rails(p, (-560, 560, 0, 700), opening, section(
        (0, 27.5, 2), (0, -19, 7), (4, -27.5, 6), (15, -27.5, 6), (18.5, -20, 1.5), (22, -20, 1.5), (25, -13.5, 4), (34, -8.5, 8), (46, -6.5, 1.5), (47, -11, 1.6), (54, -11, 1.6),
        (55, -4, .8), (67, 3, 0), (67, 6, 0), (59, 6, 0), (59, 27.5, 1)), wood)
    inner = (opening[0] - 13, opening[1] + 13, opening[2] - 13, opening[3] + 13)
    rails(p, inner, opening, [Vector(q) for q in ((0, 4), *((6.5 - 6.5 * cos(a), -1 - 6.5 * sin(a)) for a in (pi * k / 9 for k in range(10))), (13, 3.4))], ('#D9A441', 'brass'), 1)
    board(p, opening, 20, ('old', 2), 470)


@draw('lisas-room/pony picture', 'rumpus-room/poster')
def childs_picture(p: Prop):
    """Somebody painted this frame thickly, in the colour the child liked best."""
    painted_frame(p)
    p.keep('')


@draw('barts-room/rad poster')
def folded_poster(p: Prop):
    """The empty poster came folded in a magazine: the creases still stand a little off the board behind it."""
    k = painted_frame(p)
    stands = lambda d: 1.6 * math.exp(-abs(d) / 7) + .5 * math.exp(-(d / 70) ** 2)
    bend = lambda x, z: Vector((x, .5 * k - 1.3 * max(stands(x), stands(z - 215), stands(z - 422)), z))
    fine = (-60, -30, -14, -6, -2.5, 0, 2.5, 6, 14, 30, 60)
    xs = [-389, -300, -200, -110, *fine, 110, 200, 300, 389]
    zs = [57, 105, *(215 + d for d in fine), 318, *(422 + d for d in fine), 530, 581]
    slot = p.pieces[0].paints.index('')
    leaf(p, [[(x, z) for x in xs] for z in zs], bend, ('old', slot), PAPER, .4, place(p, slot))


def painted_frame(p):
    """A child's picture frame in three sizes: one fat round moulding, a quirk, and a thin bead around the picture."""
    lo, hi = p.stand(turn=NORTH if p.size.x > p.size.y else WEST)
    k = (hi.x - lo.x) / 550
    fat = [(k * (14.5 - 14.5 * cos(a)), k * (-3.4 - 12 * sin(a)), 0) for a in (pi * i / 14 for i in range(15))]
    bead = [(k * (34.4 - 4 * cos(a)), k * (-3 - 4 * sin(a)), 0) for a in (pi * i / 8 for i in range(9))]
    rails(p, (lo.x, hi.x, 0, hi.z), (-236 * k, 236 * k, 36.1 * k, 353.4 * k), section(
        (0, 15.4 * k, 1.5), *fat, (29.2 * k, -1.8 * k, 0), (30.2 * k, -1.8 * k, 0), *bead, (39 * k, -1.8 * k, .5), (39 * k, 2 * k, 0), (33 * k, 2 * k, 0), (33 * k, 15.4 * k, 1)), '#A30036', 5 * k)
    p.box((0, 3.5 * k + 1.5, hi.z / 2), (hi.x * 2 - 62 * k, 3, hi.z - 60 * k), 0, HARDBOARD)
    return k


@draw('lisas-room/jazz picture')
def jazz_picture(p: Prop):
    """The portrait of a musician in a reeded frame of his own time: a broad field, then three round reeds."""
    p.keep('')
    p.stand(turn=WEST)
    opening = (-146.8, 146.8, 66.8, 416.4)
    reeds = [(49.2 + 7 * n - 3.5 * cos(a), -6.6 - 3.8 * sin(a), 0) for n in range(3) for a in (pi * i / 6 for i in range(7))]
    rails(p, (-210, 210, 0, 498.3), opening, section((0, 13.9, 1.5), (0, -8, 5), (6, -13.9, 5), (14, -13.9, 6), (43, -9.5, 1), (45, -6.6, 0), *reeds, (68, -6.6, 0), (70, -3, 1), (70, 2, 0), (62, 2, 0), (62, 13.9, 1)), '#994F00', 4)
    p.box((0, 4, 242.5), (310, 3, 369), 0, HARDBOARD)


@draw('barts-room/rocket poster')
def rocket_poster(p: Prop):
    """A box frame: a flat face with a groove run around it, and a deep slope down to the picture, like a window."""
    p.keep('')
    p.stand(turn=EAST)
    opening = (-239.9, 236.9, 39.9, 661.5)
    rails(p, (-282.2, 282.2, 0, 700), opening, section((0, 14, 1.5), (0, -9, 4.5), (4.5, -14, 4), (12, -14, .6), (12, -11.5, .6), (15, -11.5, .6), (15, -14, .6), (26, -14, 3), (39, 1, 1.5), (42, 2, 1),
                                                       (42, 7, 0), (35, 7, 0), (35, 14, 1)), '#994F00', 4)
    p.box((-1.2, 9, 350.6), (494, 3, 637), 0, HARDBOARD)


# ---------- posters ----------

@draw('lisas-room/jazz fest poster')
def jazz_fest(p: Prop):
    """A poster on three steel drawing pins. The corner that lost its pin rolls over: the picture already shows it rolled,
    so the roll has the shape of the drawn one."""
    p.stand(turn=NORTH)
    spot, pins = place(p, 0), ((-273, 30), (271, 28), (270, 650))
    off = held(pins)
    fold = curve([(-300, 557), (-292, 583), (-273, 607), (-248, 639), (-222, 671.2)], 4)           # the outside of the roll
    edge = curve([(-300, 555), (-284, 566.5), (-268, 575), (-250, 581.5), (-227, 582.5)], 2)[:-1] + curve([(-227, 582.5), (-226.8, 612), (-225, 640), (-221, 671.2)], 3)

    def base(x, z):
        near = min((Vector((x, z)) - q).length for q in fold) if x < -150 and z > 480 else 99
        return Vector((x, -.7 - off(x, z) - 3.4 * max(0, 1 - near / 55) ** 2, z))

    def under(x, z):                         # what the roll hides is plain paper
        return spot(-196, 655) if x < -214 and z > 548 else spot(x, z)
    grid = []
    for z in (0, 30, 75, 140, 220, 310, 400, 480, 520, 548, 548.02, *(q.y for q in fold)):
        left = -300 if z < 557 else next(q.x for q in fold if q.y >= z - 1e-6)
        grid.append([(x if x > -215 else left + (x + 300) * (-215 - left) / 85, z)
                     for x in (-300, -286, -272, -258, -244, -230, -215, -190, -160, -110, -50, 20, 90, 160, 215, 245, 270, 300)])
    leaf(p, grid, base, ('old', 0), PAPER, spot=under)
    rows, lift, seen = [], {}, {}
    for k in range(17):
        a, b = fold[k], edge[round(k * (len(edge) - 1) / 16)]
        rows.append([])
        for t in (0, .03, .1, .22, .4, .6, .8, 1):              # from the fold to the free edge
            q = tuple(a.lerp(b, t))
            rows[-1].append(q)
            lift[q] = 1 + 3 * sin(min(1, t * 3.4) * pi / 2)
            seen[q] = spot(*a.lerp(b, max(t, min(.2, 5 / (b - a).length))))        # the picture is white outside the roll
    leaf(p, rows, lambda x, z: base(x, z) - Vector((0, lift[x, z], 0)), ('old', 0), PAPER, .6, lambda x, z: seen[x, z])
    for x, z in pins:
        p.turn((x, -.4, z), lathed((15, 0, 0), (15, 1.2, .5), (13, 3, 2), (7, 5.6, 5), (0, 6.4, 0)), STEEL, FRONT, 32)


@draw('barts-room/krusty poster')
def clown_poster(p: Prop):
    """A big poster on three push pins. The fourth is gone, and that corner rolls forward and shows the pink back of the paper."""
    pink = '#DE6B8C'
    p.stand(turn=EAST)
    spot = place(p, 0, lambda corners: all(abs(q.y - 53) < .3 for q in corners))
    pins = ((-285.5, 17), (283, 18), (283, 936))
    off, out = held(pins, 2.6), Vector((-.838, .545))         # the way to the loose corner
    start, path, angle, at = Vector((-46, 950)), [Vector((0, 0))], 0, Vector((0, 0))
    for k in range(222):                     # millimetre by millimetre: the roll begins gently and gets tighter
        angle += min(1, k / 80) / 48
        at = at + Vector((cos(angle), sin(angle)))
        path.append(at)

    def bend(x, z):
        q = Vector((x, z))
        far = max(0, (q - start).dot(out))
        rolled = path[int(far)].lerp(path[min(int(far) + 1, 222)], far % 1)
        flat = q + out * (rolled.x - far)
        return Vector((flat.x, 53.7 - off(x, z) - rolled.y, flat.y))
    xs = [-305.7 + 9.3 * k for k in range(29)] + [0, 55, 115, 175, 225, 255, 283, 306.1]
    zs = [0, 17, 45, 90, 150, 220, 300, 380, 450, 505] + [540 + 9.32 * k for k in range(44)] + [949.8]
    leaf(p, [[(x, z) for x in xs] for z in zs], bend, ('old', 0), pink, 1, spot)
    for (x, z), lean in zip(pins, ((8, -6), (-5, 9), (7, 5))):
        pin(p, (x, 54, z), 25, pink, lean)


# ---------- the pin board ----------

@draw('barts-room/corkboard')
def pin_board(p: Prop):
    """Cork in an oak frame, hung on two nails with string. A wall calendar with a wire back, and notes that curl away from their pins."""
    cork, oak, violet, green, white, black = '#994F00', '#5A2F0B', '#BA5DB4', '#166E61', '#FFFFFF', '#181A1D'
    red, yellow, blue = ('#E2432F', 'plastic'), ('#F5C431', 'plastic'), ('#3F86D8', 'plastic')
    p.stand(turn=WEST)
    opening = (-512.5, 512.5, 40.6, 429)
    rails(p, (-550, 550, 0, 469.5), opening, section((0, 20.6, 1.5), (0, -14, 6), (6.5, -20.6, 6), (26, -20.6, 5), (34, -15, 1), (36, -15, 1), (38.5, -13, 1), (38.5, -8, 0), (33, -8, 0), (33, 20.6, 1)), oak, 6)
    p.box((0, 3, 234.8), (1038, 25.8, 402), 0, cork)

    def note(at, size, turn, y, paint, curl, stuck, colour):
        """curl: how far the lower left and the lower right corner stand off. stuck: where its pin is, from the middle."""
        way = Vector((cos(math.radians(turn)), sin(math.radians(turn))))
        side = Vector((-way.y, way.x))

        def lie(x, z):
            u, v = x / size[0] + .5, z / size[1] + .5
            off = .6 + 1.2 * sin(u * pi) * (1 - v) + sum(c * max(0, 1 - 1.25 * math.hypot(w, v)) ** 2 for c, w in zip(curl, (u, 1 - u)))
            q = Vector(at) + way * x + side * z
            return Vector((q.x, y - off, q.y))
        leaf(p, [[((i / 12 - .5) * size[0], (k / 10 - .5) * size[1]) for i in range(13)] for k in range(11)], lie, paint, paint, .5)
        spot = Vector(at) + way * stuck + side * (size[1] / 2 - 11)
        pin(p, (spot.x, y, spot.y), 11, colour, (8, stuck))
    note((-300.6, 346), (55, 68), 11, -9.9, violet, (3, 6), 2, yellow)
    note((343, 279), (138, 86), 8, -9.9, violet, (5, 9), -4, red)
    note((357, 140), (124, 94), -13.5, -9.9, violet, (0, 10), 14, blue)
    note((243.5, 163), (146, 97), 7.5, -11.6, green, (8, 3), 0, yellow)

    # The calendar. The wire goes through the top of every page, so the month pages fall forward from it and curl.
    left, right, wire = -227, -68.4, 247.5
    xs = [left + (right - left) * k / 12 for k in range(13)]
    leaf(p, [[(x, z) for x in (left, right)] for z in (wire + 1, 389)], lambda x, z: Vector((x, -11.6 - 1.2 * (1 - (z - wire) / 142), z)), white, white, 1.4)
    leaf(p, [[(x, z) for x in (-220.7, -190, -147, -105, -74.5)] for z in (254, 285, 318, 350, 381.9)], lambda x, z: Vector((x, -11.9 - 1.2 * (1 - (z - wire) / 142), z)), ('old', 2), white, .3, place(p, 2))
    for foot, share, off in ((105.8, .12, 0), (109.5, .5, .5), (113.2, 1, 1)):
        hang = curve([(wire, 0), (218, 5), (160, 1.2), (foot, 9.5)], 6)[::-1]
        deep = {z: y for z, y in hang}
        lie = lambda x, z: Vector((x, -10.4 - off - share * (deep[z] + 2.5 * max(0, (x + 110) / 41.6) ** 2 * max(0, (165 - z) / 52) ** 2), z))
        leaf(p, [[(x, z) for x in xs] for z, _ in hang], lie, white if share < 1 else ('old', 1), white, .5, None if share < 1 else place(p, 1))
    for k in range(19):
        x = left + 7 + (right - left - 14) * k / 18
        p.tube([(x + .7 * sin(a), -11.5 - 4 * cos(a), wire + 4.6 * sin(a)) for a in (tau * i / 12 for i in range(12))], .8, black, 6, closed=True)
    pin(p, (-147, -12, 380), 11, white, (6, -4))
    for x, z, colour, lean in ((-478, 74, red, (12, 9)), (-452, 82, yellow, (-6, -12)), (-433, 70, blue, (10, -5))):         # spare ones
        pin(p, (x, -9.6, z), 11, colour, lean)
    for x in (-242.5, 234.5):                # the nails in the wall, and a loop of string from each to the frame
        p.turn((x, 20.4, 537.2), lathed((0, 0, 0), (1.5, 0, 0), (1.5, 10, 0), (3.6, 11, .5), (3.6, 12.4, .5), (0, 13, 0)), black, FRONT, 14)
        eye(p, (x, 12, 474), (0, 0, -1), 3.6, black)
        up = [(0, 477), (-1.6, 490), (-2.4, 520), (-2.4, 536), (-1.7, 538.7)]
        cable(p, [(x + a, 12, z) for a, z in [*up, (0, 539.4), *((-a, z) for a, z in up[::-1])]], .8, white)
        p.ball((x, 12, 482), (2.6, 2.4, 3), white, 10)


# ---------- pictures made of shapes ----------

def staves(p, profile, paint, first=0.0, many=8, steps=7, gap=.5):
    """A round frame, glued up from pieces of wood. profile: the section, (radius, y). first: the angle of the first joint."""
    eased = inset(profile, gap)
    for k in range(many):
        rings = []
        for i in range(steps + 3):
            a = first + 360 / many * (k + min(max((i - 1) / steps, 0), 1))
            a += {0: 0, 1: .11, steps + 1: -.11}.get(i, 0)
            rings.append([(r * cos(math.radians(a)), y, r * sin(math.radians(a))) for r, y in (eased if i in (0, steps + 2) else profile)])
        p.loft(rings, paint)


def hanger(p, at, paint=STEEL):
    """The toothed plate on the back of a picture that hangs on one nail."""
    teeth = [(3 * k - 15, 1.8 * (k % 2) - 4) for k in range(11)]
    p.slab(at, [(-24, 4), (-24, -4), *teeth, (24, -4), (24, 4)], 1.2, .3, paint, BACK)
    for x in (-19, 19):
        p.turn((at[0] + x, at[1] + 1, at[2]), [(3, 0), (2.4, 1), (0, 1.4)], paint, BACK, 12)


@draw('fish_picture')
def fish_picture(p: Prop):
    """A goldfish behind a round window. The frame is two rings of glued staves, the joints of one over the staves of the other."""
    brown, yellow, water, fin, gold, cream, dark = '#A45239', '#FFCA58', '#48BBC0', '#E75D3C', '#FFAA2D', '#FFF8DF', '#442A48'
    staves(p, section((228, -15.5, 0), (240, -15.5, 0), (240, 0, 1), (268, 0, 6), (280, -11, 6), (280, -39, 1.5), (228, -39, 1)), brown, 22.5)
    fat = [(264.5 + 15.5 * cos(a), -41.5 - 10.5 * sin(a), 0) for a in (pi * k / 9 for k in range(9))]
    thin = [(241 + 5.5 * cos(a), -43.5 - 4 * sin(a), 0) for a in (pi * k / 6 for k in range(7))]
    staves(p, section((228.5, -38, 0), (279, -38, 0), *fat, (248.5, -43.5, 0), *thin, (233.5, -42.5, 0), (228.5, -40, .8)), yellow)
    p.turn((0, 0, 0), [(0, 8), (239, 8), (239, 16), (0, 16)], [brown, brown, water], FRONT)
    hanger(p, (0, -8, 200))

    middle, wide, tall, high, floor = Vector((14, -22)), 126, 86, 16, -16
    body = [middle + Vector((wide * cos(a), tall * sin(a) * (1 + .07 * cos(a)))) for a in (tau * k / 56 for k in range(56))]
    top = lambda x, z: floor - high * swell(math.hypot((x - middle.x) / wide, (z - middle.y) / tall))

    def line(points, r, paint, over=None):
        """A drawn line: half of it lies in the ground."""
        ground = over or (lambda x, z: top(x, z))
        path = curve(points, 4)
        p.tube([(q[0], ground(q[0], q[1]), q[1]) for q in path], [r * (.45 + .55 * sin(pi * k / (len(path) - 1)) ** .5) for k in range(len(path))], paint, 5)

    tail = curve([(-70, -22), (-100, 0), (-138, 30), (-168, 53), (-180, 52), (-176, 30), (-164, 2), (-160, -18), (-167, -40), (-182, -66), (-186, -82), (-172, -84), (-138, -68), (-100, -46)], 2, True)
    back = curve([(-66, 30), (-52, 52), (-36, 80), (-20, 95), (-8, 90), (14, 76), (42, 60), (74, 36), (60, 10), (0, 0), (-50, 8)], 2, True)
    puff(p, tail, floor, 8, fin, middle=(-112, -18))
    puff(p, back, floor, 8, fin, middle=(0, 40))
    flat = lambda x, z: floor - 7.6
    for ray in ([(-104, -8), (-136, 14), (-164, 40)], [(-104, -16), (-132, -4), (-152, 8)], [(-104, -26), (-132, -32), (-156, -42)], [(-104, -34), (-136, -52), (-168, -70)],
                [(-40, 48), (-32, 66), (-20, 82)], [(-18, 50), (-12, 66), (-4, 78)], [(6, 52), (12, 62), (20, 68)]):
        line(ray, 1.7, fin, flat)
    puff(p, body, floor, high, gold, middle=middle)
    line([(38, 48), (16, 30), (6, 0), (10, -34), (30, -68)], 2, fin)
    for x, z in ((-34, 34), (-66, 20), (-20, 8), (-52, -2), (-84, -10), (-88, -44), (-44, -78), (-14, -88)):
        line([(x + 9, z + 10), (x - 5, z + 8), (x - 10, z), (x - 5, z - 8), (x + 9, z - 10)], 1.4, fin)
    line([(134, -44), (124, -56), (106, -62), (88, -58)], 2, dark)
    paddle = curve([(-8, -26), (-24, -14), (-48, -8), (-68, -12), (-66, -28), (-56, -50), (-44, -64), (-28, -66), (-14, -48)], 2, True)
    puff(p, paddle, -30, 6, fin, 6)
    for ray in ([(-22, -28), (-40, -20), (-58, -18)], [(-22, -34), (-40, -34), (-54, -40)], [(-20, -42), (-30, -50), (-36, -58)]):
        line(ray, 1.6, fin, lambda x, z: -35.6)
    puff(p, ring((70, 8), 37, 48), -27, 11, cream, 8)
    puff(p, ring((81, 10), (13, 15), 28), -36, 4.5, dark, 3)
    puff(p, ring((76.5, 16), 4, 14), -39.6, 2, cream, 1)
    for x, z, r in ((122, 97, 30), (151, 39, 19), (70, 157, 16)):
        puff(p, ring((x, z), r, 28), floor, r * .5, cream)
        line([(x + .66 * r * cos(a), z + .66 * r * sin(a)) for a in (2.2, 2.6, 3.0, 3.4)], r * .055, water, lambda a, b: floor - r * .5 * swell(.66))


@draw('valley_print')
def valley(p: Prop):
    """An evening in a valley, cut out of coloured card: one layer in front of the other, so that each throws its own shadow."""
    brown, yellow, sky, sun, hills, meadow, water, trees = '#824333', '#F4AC4B', '#FFAF71', '#FFF193', '#97679F', '#67A46D', '#89D9DA', '#275D5E'
    lit, near = ('#B486B6', 'paper'), ('#7DB878', 'paper')
    inner = (-379, 379, -217, 217)
    rails(p, (-430, 430, -268, 268), (-406, 406, -244, 244), section((0, 17, 2), (0, -27, 6), (7, -36, 7), (18, -36, 4), (24, -30, 1), (24, 0, 0), (15, 0, 0), (15, 17, 0)), brown, 5)
    rails(p, (-409, 409, -247, 247), inner, section((0, 0, 0), (0, -29, 1.5), (4, -32, 2), (8, -32, 1.5), (10, -28.5, .5), (27, -18, 1.5), (30, -17, 1), (30, 0, 0)), yellow, 1)
    p.box((0, 6, 0), (832, 8, 508), 0, brown)
    hanger(p, (0, 10, 215))
    p.box((0, -2, 0), (770, 8, 446), 0, sky)
    layer(p, ring((199, 85), 86, 60), -5, -7.6, sun)
    ridge = soft([(-386, -224), (-386, -14), (-318, 48), (-268, 82), (-210, 150), (-160, 106), (-112, 78), (-46, 14), (30, -50), (72, 0), (122, 56), (176, 24), (240, -4), (318, -46), (386, -72), (386, -224)],
                 [0, 0, 60, 40, 18, 50, 60, 90, 26, 60, 18, 70, 70, 60, 0, 0], 4, True)
    layer(p, ridge, -5, -9.8, hills)
    # The sun is on the right: the side of each mountain that looks at it is lighter, down to a broken edge.
    layer(p, soft([(-206, 140), (-162, 101), (-114, 73), (-48, 9), (18, -48), (-6, -92), (-58, -60), (-84, -16), (-128, -6), (-142, 36), (-186, 54), (-184, 92)], [6, 50, 60, 90, 12, 12, 14, 12, 14, 12, 14, 12], 3, True), -8, -11, lit)
    layer(p, soft([(126, 47), (176, 19), (240, -9), (318, -51), (384, -78), (384, -110), (250, -90), (200, -48), (166, -44), (152, -8), (130, 6)], [5, 70, 70, 60, 0, 0, 30, 14, 12, 12, 12], 3, True), -8, -11, lit)
    layer(p, [(-386, -224), *curve([(-386, -100), (-300, -66), (-220, -34), (-146, -21), (-60, -40), (14, -66), (76, -75), (150, -60), (230, -26), (301, -7), (386, -10)], 4), (386, -224)], -5, -12.8, meadow)
    layer(p, [*curve([(-240, -224), (-160, -170), (-96, -134), (-44, -111), (20, -98), (90, -88), (150, -76), (203, -62)], 4), *curve([(204, -65), (152, -82), (92, -97), (36, -111), (-8, -126), (-36, -148), (-62, -180), (-88, -224)], 4)],
          -11, -14.6, water)
    for glint in ([(-168, -200), (-140, -186), (-116, -183)], [(-112, -164), (-88, -148), (-62, -142)], [(-30, -118), (0, -110), (32, -106)], [(76, -95), (100, -89), (124, -86)]):
        path = curve(glint, 5)
        p.tube([(q[0], -14.4, q[1]) for q in path], [.5 + 1.8 * sin(pi * k / (len(path) - 1)) for k in range(len(path))], sun, 6)
    layer(p, [(-386, -224), *curve([(-386, -136), (-332, -142), (-286, -158), (-254, -186), (-240, -224)], 4)], -11, -15, near)
    layer(p, [*curve([(20, -224), (62, -194), (128, -168), (220, -152), (310, -148), (386, -152)], 4), (386, -224)], -11, -15, near)

    def fir(x, base, top, tiers, foot):
        """tiers: height, depth and half width of each skirt of branches, from the bottom up."""
        layer(p, soft([(x - 14, foot), (x + 14, foot), (x + 10, foot + 14), (x + 9, base + 20), (x - 9, base + 20), (x - 10, foot + 14)], [3, 3, 14, 0, 0, 14], 3, True), -10, -16.6, trees)
        for k, (low, high, half) in enumerate(tiers):
            tall = high - low
            right = [(x + half * .30, high - tall * .42), (x + half * .62, high - tall * .66), (x + half, low + 5), (x + half * .5, low + 3)]
            outline = [(x, high), *right, (x, low - 4), *[(2 * x - a, b) for a, b in right[::-1]]]
            layer(p, soft(outline, [7, 40, 40, 9, 40, 40, 40, 9, 40, 40], 3, True), -12, -18.6 - 2.4 * k, trees)
    fir(-290, -105, 64, ((-105, 6, 78), (-52, 40, 59), (4, 65, 39)), -160)
    fir(-131, -90, -15, ((-90, -32, 78), (-58, -14, 50)), -145)
    fir(265, -120, 78, ((-120, 6, 78), (-62, 48, 60), (4, 79, 40)), -175)


def feathers(a, b, many, deep):
    """The ends of a row of feathers from a to b: round lobes that stand `deep` out on the right of the way."""
    a, b = Vector(a), Vector(b)
    out = Vector((b.y - a.y, a.x - b.x)).normalized()
    return [a.lerp(b, (k + t) / many) + out * deep * (4 * t * (1 - t)) ** .6 for k in range(many) for t in (0, .14, .3, .5, .7, .86)]


@draw('shelter_peace')
def peace(p: Prop):
    """A dove cut out of paper, behind a mat with a bevelled window, in a frame of two woods."""
    ink, white, shade, sky, leaf_green, orange, oak, pale, green, line, sun = '#2B2926', '#FBF6E8', '#DDD3B8', '#8DBDBE', '#477C44', '#E58B3A', '#6E4726', '#C98F5A', '#33504B', '#B8AE94', '#F2D27E'
    rails(p, (-480, 480, 0, 820), (-454, 454, 26, 794), section((0, 0, 1.5), (0, -27, 7), (8, -36, 7), (18, -36, 5), (26, -28, 1), (26, 0, 0)), oak, 24)
    rails(p, (-456, 456, 24, 796), (-438, 438, 42, 778), section((0, 0, 0), (0, -28, 1), (3, -32, 2.5), (9, -31, 2), (16, -24, 1), (18, -23, 1), (18, 0, 0)), pale, 1)
    window = lambda d, y: [(x, y, z) for x, z in ((-390 - d, 91 - d), (390 + d, 91 - d), (390 + d, 730 + d), (-390 - d, 730 + d))]
    outer = [(x, -21, z) for x, z in ((-440, 40), (440, 40), (440, 780), (-440, 780))]
    p.loft([outer, window(3.4, -21), window(3, -20.8), window(0, -17.8), window(0, -16)], white, caps=False)
    p.box((0, -14, 410.5), (800, 6, 660), 0, sky)
    p.box((0, -3, 410), (912, 5, 772), 0, oak)
    layer(p, ring((-92.6, 480), 202, 96), -16, -18.2, sun)

    def cut_out(outline, front, paint):
        """A shape with a line around it: a sheet of ink a little bigger, and the paper on it."""
        layer(p, inset(outline, -5), -16, front + 1.2, ink)
        layer(p, outline, front + 1.5, front, paint)

    def pen(points, y, r=2.2, paint=line):
        path = curve(points, 5)
        p.tube([(q[0], y, q[1]) for q in path], [r * (.35 + .65 * sin(pi * k / (len(path) - 1)) ** .6) for k in range(len(path))], paint, 6)

    tip = lambda x, z, r, start, stop: arc((x, z), r, start, stop, 4)
    tail = [*curve([(-60, 420), (-120, 464), (-178, 485), (-250, 502), (-318, 517)], 4), *tip(-323, 509, 8, 100, 220), *feathers((-318, 498), (-240, 450), 3, 8), (-225, 438),
            *feathers((-236, 424), (-286, 306), 3, 8), *tip(-286, 295, 8, 170, 290), *curve([(-274, 292), (-190, 328), (-130, 354), (-83, 379), (-50, 400)], 4)]
    cut_out(tail, -20.6, white)
    for ray in ([(-150, 462), (-205, 472), (-262, 486)], [(-150, 448), (-190, 450), (-222, 454)], [(-140, 420), (-180, 404), (-226, 378)], [(-130, 402), (-180, 372), (-240, 334)]):
        pen(ray, -20.8)
    rear = [*curve([(50, 476), (20, 511), (-18, 554), (-60, 595), (-96, 625), (-122, 637), (-150, 636), (-190, 648), (-230, 663)], 4), *tip(-235, 657, 7, 80, 210), *feathers((-228, 640), (-120, 540), 3, 6), (-60, 480)]
    cut_out(rear, -20.6, shade)
    body = curve([(66, 470), (98, 508), (126, 540), (162, 552), (201, 540), (225, 509), (222, 474), (201, 424), (169, 381), (130, 355), (85, 342), (30, 339), (-25, 348), (-73, 368), (-106, 412), (-60, 450)], 6, True)
    cut_out(body, -22.6, white)
    wing = [*curve([(70, 449), (50, 470), (18, 500), (-26, 539), (-66, 565), (-100, 569), (-140, 583), (-200, 610), (-262, 632), (-294, 642)], 4), *tip(-298, 634, 8, 90, 210),
            *feathers((-292, 616), (-126, 424), 5, 12), *curve([(-122, 421), (-80, 394), (-28, 375), (30, 387), (62, 397), (77, 405), (83, 418), (80, 433), (71, 447)], 4)[:-1]]
    cut_out(wing, -25, white)
    for ray in ([(-205, 566), (-166, 566), (-128, 554)], [(-172, 526), (-132, 524), (-92, 510)], [(-138, 486), (-100, 482), (-62, 468)], [(-104, 444), (-68, 440), (-34, 428)]):
        pen(ray, -25.2)

    puff(p, soft([(208, 517), (232, 512), (263, 487), (236, 489), (210, 491)], [6, 20, 4, 20, 4], 4, True), -25, 4, orange, 5, (222, 501))
    puff(p, soft([(211, 490), (236, 488), (252, 484), (236, 474), (214, 470)], [4, 20, 3, 14, 6], 4, True), -25, 3, orange, 5, (224, 480))
    puff(p, ring((174, 509), 11, 24), -22.4, 2.6, ink)
    puff(p, ring((170.5, 513), 3, 12), -24.6, 1, white)
    stem = curve([(226, 404), (244, 446), (268, 496), (296, 548), (306, 566)], 5)
    p.tube([(q[0], -22.6, q[1]) for q in stem], [3.4 - 1.4 * k / (len(stem) - 1) for k in range(len(stem))], green, 10)
    for x, z, turn in ((227, 477, 142), (260, 441, 35), (265, 550, 142), (294, 514, 35), (329, 575, 35)):
        way = Vector((cos(math.radians(turn)), sin(math.radians(turn))))
        side = Vector((-way.y, way.x))
        half = [Vector((x, z)) + way * a + side * b for a, b in ((-33, 0), (-22, 8.5), (-6, 14), (10, 13), (24, 7), (33.5, 0))]
        blade = curve([*half, *[Vector((x, z)) + way * a - side * b for a, b in ((24, 7), (10, 13), (-6, 14), (-22, 8.5))]], 3, True)
        puff(p, blade, -21.6, 3.4, leaf_green, 5)
        pen([Vector((x, z)) - way * 31, Vector((x, z)), Vector((x, z)) + way * 24], -24.9, 1.3, green)
    bar, bowl = 18.5, lambda r: arc((51, 85.2), r, 90, -90, 12)
    e = soft([(0, 0), (82, 0), (82, bar), (bar, bar), (bar, 53.5), (66, 53.5), (66, 72), (bar, 72), (bar, 107), (82, 107), (82, 125.5), (0, 125.5)], [4, 5, 5, 2, 2, 5, 5, 2, 2, 5, 5, 4], 3, True)
    ring_c = lambda a, b, start, stop: [(46 + a * cos(math.radians(w)), 62.7 + b * sin(math.radians(w))) for w in (start + (stop - start) * k / 22 for k in range(23))]
    for x, letter, hole in (
            (-246, soft([(0, 0), (bar, 0), (bar, 45), *bowl(40.2)[::-1], (0, 125.5)], [4, 4, 2] + [0] * 13 + [4], 3, True), [(bar, 63.5), *bowl(21.8)[::-1], (bar, 107)]),
            (-145, e, None),
            (-43, soft([(0, 0), (20, 0), (28, 27), (61, 27), (69, 0), (89, 0), (54.5, 125.5), (34.5, 125.5)], [5, 5, 2, 2, 5, 5, 6, 6], 3, True), [(33.5, 45), (55.5, 45), (44.5, 88)]),
            (57, ring_c(46, 62.7, 40, 320) + ring_c(27, 44, 320, 40), None),
            (158, e, None)):
        p.slab((x, -17, 142.5), letter, 2.4, .8, green, FRONT, [hole] if hole else ())
