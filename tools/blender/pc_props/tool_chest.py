"""The red tool chest in the garage: a case of folded sheet metal on four feet, with a tray on top and five drawers that open."""
from math import cos, pi, radians, sin

import bmesh
from mathutils import Vector

from . import draw
from .kit import Prop, arc, soft, turned

FRONT = turned(x=90)                         # a thing drawn lying flat stands up and looks at -y
WEST = turned(z=-90)                         # the chest is drawn as if it looked at -y. In the garage it looks west
BRIGHT = ('#CBC5B9', 'chrome')
ZINC = ('#A9ADB3', 'galvanised')
RUBBER = ('#2B272E', 'rubber')
MAT = ('#6E6974', 'rubber')                  # light enough for black tools to show on it
INSIDE = ('#2A141B', 'painted_metal')        # the dark of the case behind the drawers
HOLLOW = ('#A52B34', 'painted_metal')        # the shade under a pull, where the fingers go
LAY = 2.0                                    # one more line this far beside a round edge keeps the flat side flat in the light

WIDE, FACE, BACK = 510, -14, 540             # the case: half its width, its front and its back. y = 0 is the old front
GAP = (497, 124, 910)                        # the opening for the drawers: half its width, its lower and its upper edge
DRAWERS = [830.6 - 156.8 * k for k in range(5)]      # the middle of each drawer, from the top


# ---------- tools ----------

def ring(x0, y0, x1, y1, r, z, back=None, steps=3):
    """A rectangle with round corners at height z, anticlockwise from above. The gap from its last point to its first is the
    front. back: the radius of the two corners at the back."""
    out = []
    for x, y, a in ((x1, y0, -90), (x1, y1, 0), (x0, y1, 90), (x0, y0, 180)):
        c = max(.2, back if back is not None and y == y1 else r)
        bend = [Vector(q) for q in arc((x - c if x == x1 else x + c, y - c if y == y1 else y + c), c, a, a + 90, steps)]
        on, off = Vector((-sin(radians(a)), cos(radians(a)))), Vector((-cos(radians(a)), -sin(radians(a))))
        out += [bend[0] - on * LAY, *bend, bend[-1] + off * LAY]
    return [(*q, z) for q in out]


def skin(p, rings, paint, low=True, high=True, leave=()):
    """Faces between rings that go up, each anticlockwise from above. low, high: whether the ends are closed.
    leave: faces that stay open, as (ring, point)."""
    bm = bmesh.new()
    rows = [[bm.verts.new(q) for q in one] for one in rings]
    for k, (a, b) in enumerate(zip(rows, rows[1:])):
        for i in range(len(a)):
            if (k, i) not in leave:
                bm.faces.new((a[i - 1], a[i], b[i], b[i - 1]))
    if low:
        bm.faces.new(rows[0][::-1])
    if high:
        bm.faces.new(rows[-1])
    p.add(bm, paint=paint)


def bend(r, steps=3):
    """A round edge as (how far from the end, how far in), from the flat end to the side."""
    return [(0, r + LAY), *[(r - r * cos(a), r - r * sin(a)) for a in (pi / 2 * i / steps for i in range(steps + 1))], (r + LAY, 0)]


def ribbed(p, x, y0, y1, top, ribs, paint):
    """A rubber mat with ribs from side to side. Things lie on the ribs, at `top`. Its edge lies 1.6 mm lower."""
    pitch, line = (y1 - y0 - 12) / ribs, [(y0, 0)]
    for k in range(ribs):
        at = y0 + 6 + pitch * (k + .5)
        line += [(at + d * pitch, h) for d, h in ((-.36, 0), (-.2, 1.6), (.2, 1.6), (.36, 0))]
    line.append((y1, 0))
    p.sheet([[(a, y, top - 1.6 + h * up) for a, up in ((-x, 0), (6 - x, 0), (9 - x, 1), (x - 9, 1), (x - 6, 0), (x, 0))] for y, h in line], paint)


# ---------- the case ----------

@draw('garage/tool chest')
def chest(p: Prop):
    """Folded sheet: round corners, a rolled rim around a ribbed mat, a frame around the drawers, and a small lock. The mat lies
    where the old top was, for a rack and a paint tin stand there. The front stands 14 mm before the old one."""
    p.stand((5040, 4870, 0), WEST)
    half, low, high = GAP
    levels = [(100 + d, k) for d, k in bend(5)] + [(low - 1.5, 0), (high + 1.5, 0), (940, 0)]
    levels += [(942 + 4 * sin(a), 4 - 4 * cos(a)) for a in (pi / 2 * i / 4 for i in range(5))]
    levels += [(942 + 4 * cos(a), 6 + 4 * sin(a)) for a in (pi / 2 * i / 4 for i in range(5))] + [(931, 10), (929.6, 11.4), (929, 14)]
    rings = [[*ring(k - WIDE, FACE + k, WIDE - k, BACK - k, max(8 - k, 3), z, max(4 - k, 3)), (-half - 1.5, FACE + k, z), (half + 1.5, FACE + k, z)] for z, k in levels]
    window = next(i for i, (z, _) in enumerate(levels) if z == low - 1.5)
    skin(p, rings, 0, leave={(window, len(rings[0]) - 1)})

    def hole(d, y):                          # the opening, d further in, at the depth y
        return [(d - half, y, low + d), (half - d, y, low + d), (half - d, y, high - d), (d - half, y, high - d)]
    skin(p, [hole(-1.5, FACE), hole(-.9, FACE + .2), hole(-.2, FACE + .9), hole(0, FACE + 1.5), hole(0, FACE + 9)], 0, low=False, high=False)
    skin(p, [hole(0, FACE + 9), hole(0, BACK - 12)], INSIDE, low=False)
    # A dark rail behind each gap between the fronts and a dark post at both sides, so that nobody looks past a drawer into the
    # case. The trays pass between.
    for x in (-492.4, 492.4):
        p.box((x, 8, (low + high) / 2), (9.8, 11, high - low - 2), 1, INSIDE)
    for z in [low + 3] + [z - 78.4 for z in DRAWERS[:4]] + [high - 3]:
        p.box((0, 8, z), (2 * half - 1, 12, 18), 1, INSIDE)
    for z in DRAWERS:
        for x in (-492.6, 492.6):
            p.box((x, 260, z + 2), (8.4, 490, 26), 2, ZINC)

    # A long field pressed out of both sides, so that the sheet stays stiff.
    for side in (-1, 1):
        rows = [[(side * (WIDE + out), y, z) for y, z, _ in ring(FACE + 74 + k, 190 + k, BACK - 60 - k, 850 - k, max(26 - k, 8), 0)] for out, k in ((-.5, 0), (.3, 1.2), (1.6, 3.6), (2.4, 6), (2.6, 9), (2.6, 12))]
        skin(p, [row[::side] for row in rows], 0, low=False)

    ribbed(p, 496, 0, 526, 934, 34, MAT)
    p.turn((466, FACE, 926), [(10, -1), (10, 1.2), (9.2, 2.2), (7.8, 2.4), (7.2, 1.7), (0, 1.7)], BRIGHT, FRONT, 32)
    p.box((466, FACE - 1.7, 926), (1.9, .5, 8), 0, ('#1E1A20', 'iron'))


@draw('garage/tool chest kick')
def plinth(p: Prop):
    """A folded base that lies back in the shade, on four rubber feet with a nut to level them."""
    p.stand((5040, 4870, 0), WEST)
    levels = [(29 + d, k) for d, k in bend(5)] + [(101, 0)]
    skin(p, [ring(k - 500, 52 + k, 500 - k, 536 - k, 8 - k, z) for z, k in levels], 0)
    for x in (-452, 452):
        for y in (104, 486):
            p.turn((x, y, 0), [(0, 0), (24, 0), (26.4, 1), (27.4, 3.4), (27.4, 8), (26, 10.6), (22, 12), (0, 12.4)], RUBBER, n=36)
            p.turn((x, y, 0), [(7, 11), (7, 30)], ZINC, n=16)
            p.turn((x, y, 0), [(8, 17.6), (12.6, 17.6), (13.6, 18.4), (13.6, 25.4), (12.6, 26.2), (7, 26.2)], ZINC, turned(z=x + y), 6)


# ---------- the drawers ----------

@draw('garage/tool chest drawer 1', 'garage/tool chest drawer 2', 'garage/tool chest drawer 3', 'garage/tool chest drawer 4', 'garage/tool chest drawer 5')
def drawer(p: Prop):
    """The front is folded out into a pull as wide as the drawer: a hood with a bright strip, and a hollow under it for the
    fingers. The strip lies where the old bar was. Along the upper edge it looked good too, but there a hand held upright took
    the drawer above. Behind the front a tray with rolled edges, a ribbed mat and two runners. Its inside keeps its size."""
    red, bright, case = ('old', 0), ('old', 1), ('old', 2)
    p.stand(turn=WEST)
    tall, wide = 75.4, 493

    # The front, cut from the side: (y, z), anticlockwise with the room on the left.
    parts = [(red, soft([(-10, -45.5), (-10, -48), (-10, -tall), (0, -tall), (0, tall), (-10, tall), (-10, 36), (-31, 24.5), (-37, 18.5), (-37, 13)], [0, 0, 2.5, 1, 1, 2.5, 9, 9, 4, 0], 4)),
             (bright, soft([(-37, 17), (-39.6, 16.4), (-39.6, -.4), (-34, -2), (-31, 0), (-31, 5)], [0, 1.6, 2.4, 2, 1, 0], 3)),
             (HOLLOW, [(-31, 6), *arc((-25, 9), 6, 180, 90, 4), *arc((-10, 8), 7, 90, 0, 4), *arc((-17, -32), 14, 0, -58, 7)])]
    line = [(q, paint) for paint, run in parts for q in run]
    rows = []
    for x, k in ((-wide, 1.2), (-wide + .4, .4), (-wide + 1.2, 0), (wide - 1.2, 0), (wide - .4, .4), (wide, 1.2)):
        rows.append([(x, *q) for q in _inset([q for q, _ in line], k)])
    bm = bmesh.new()
    corners = [[bm.verts.new(q) for q in row] for row in rows]
    paints = [red, bright, HOLLOW]
    for a, b in zip(corners, corners[1:]):
        for i in range(len(line)):
            bm.faces.new((a[i - 1], a[i], b[i], b[i - 1])).material_index = paints.index(line[i - 1][1])
    sheet = [i for i, ((y, _), _) in enumerate(line) if y > -10.1]       # the ends without the hood: a cap hides that
    ends = [bm.faces.new([end[i] for i in sheet]) for end in (corners[0], corners[-1])]
    bm.normal_update()
    bmesh.ops.triangulate(bm, faces=ends, ngon_method='EAR_CLIP')
    p.add(bm, faces=lambda f: paints[f.material_index])
    cheek = soft([(-8, -4), (-8, 38.5), (-31.5, 25.6), (-41, 18), (-41, -4)], [2, 3, 10, 4, 4], 3, True)
    for side in (-1, 1):                     # a cap closes the pull at both ends
        rows = [[(side * (wide - 5.5 + d), *q) for q in _inset(cheek, k)] for d, k in ((0, 0), (5.2, 0), (6.4, .4), (6.8, 1.4))]
        skin(p, rows, ('#2B272E', 'dull_plastic'))

    # The tray. Its floor and its walls are where they were, for the things in it lie there.
    levels = [(-57.4, 6), (-57.4, 3), (-56.5, .9), (-54.4, 0), (-52, 0), (41, 0)] + [(43.4 + 4 * sin(a), 4 - 4 * cos(a)) for a in (pi / 2 * i / 3 for i in range(4))]
    levels += [(43.4 + 4 * cos(a), 8 + 4 * sin(a)) for a in (pi / 2 * i / 3 for i in range(4))] + [(41, 12), (-43.4, 12), (-46.4, 13.2), (-47.6, 16)]
    skin(p, [ring(k - 478, -1.5 + k * 2.5 / 12, 478 - k, 500 - k, 6 - k, z) for z, k in levels], case)      # sharp corners inside: a round one is a bright line
    ribbed(p, 462, 5, 484, -45.4, 24, MAT)
    for x in (-482, 482):
        p.box((x, 252, 2), (8.6, 488, 18), 2.4, ZINC)
    for x in (-300, 300):
        p.screw((x, 0, 60), 4.6, ZINC, turned(x=-90))


def _inset(line, k):
    """A closed line, anticlockwise, moved k inwards."""
    q, n, out = [Vector(c) for c in line], len(line), []
    for i in range(n):
        a, b = (q[i] - q[i - 1]).normalized(), (q[(i + 1) % n] - q[i]).normalized()
        a, b = Vector((-a.y, a.x)), Vector((-b.y, b.x))
        out.append(q[i] + (a + b) * (k / max(.2, 1 + a.dot(b))))
    return out
