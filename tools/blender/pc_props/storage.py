"""Cartons, bins, baskets, shelves and folded cloth: what a house keeps its things in."""
from math import atan, cos, degrees, exp, hypot, pi, sin, sqrt, tau

import bmesh
from mathutils import Matrix, Vector

from . import draw
from .kit import Prop, arc, oblong, soft, turned

FRONT = turned(x=90)                       # a plate drawn flat stands up and looks at -y
EAST = turned(x=90, z=90)                  # ... and looks at +x


def strip(p, path, wide, thick, paint, r=None, side=(1, 0, 0), steps=2, core=0):
    """A flat piece bent along a path: a flap, a strap, a skirt. It is `wide` along `side`, and every edge is rounded to r.
    core: how deep its two long edges show the hollow between the papers of corrugated card."""
    side, path = Vector(side), [Vector(q) for q in path]
    r = min(r or thick * .45, thick * .49)
    ways = [(path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized() for i in range(len(path))]
    ends = [(r * (1 - cos(a)), r * (1 - sin(a))) for a in (0, pi / 4, pi / 2)]
    rows = [(path[0] + ways[0] * go, ways[0], less) for go, less in ends]
    rows += [(q, way, 0) for q, way in zip(path[1:-1], ways[1:-1]) if min((q - path[0]).length, (q - path[-1]).length) > r]
    rows += [(path[-1] - ways[-1] * go, ways[-1], less) for go, less in reversed(ends)]
    rings = []
    for q, way, less in rows:
        half = wide / 2 - less
        ring = oblong(2 * half, thick - 2 * less, max(r - less, .05), steps)
        if core:
            gap = (thick / 2 - r) * .7
            for k, s in ((len(ring), 1), (len(ring) // 2, -1)):
                ring[k:k] = [(s * half, -s * gap), (s * (half - core), -s * gap * .8), (s * (half - core), s * gap * .8), (s * half, s * gap)]
        rings.append([q + side * u + side.cross(way) * v for u, v in ring])
    p.loft(rings, paint)


def bands(p, rings, paints):
    """A closed skin over rings, as p.loft, with a paint for each band between two rings. Both ends get a lid."""
    bm = bmesh.new()
    rows = [[bm.verts.new(q) for q in ring] for ring in rings]
    for i in range(1, len(rows)):
        for j in range(len(rows[0])):
            bm.faces.new((rows[i - 1][j - 1], rows[i - 1][j], rows[i][j], rows[i][j - 1])).material_index = i - 1
    bm.faces.new(rows[0][::-1])
    bm.faces.new(rows[-1]).material_index = len(paints) - 1
    p.add(bm, faces=lambda f: paints[f.material_index])


SHARES = (.02, .18, .34, .5, .66, .82, .98)      # where a side of a carton has its points


def swollen(w, d, r, bow):
    """The outline of a carton: its four sides swell by `bow` between the corners. Four points for a corner, seven for a side."""
    ring, line = oblong(w, d, r, 3), []
    for k, away in enumerate(((0, 1), (-1, 0), (0, -1), (1, 0))):
        a, b = Vector(ring[4 * k + 3]), Vector(ring[(4 * k + 4) % 16])
        line += ring[4 * k:4 * k + 4] + [a.lerp(b, i) + Vector(away) * bow * 4 * i * (1 - i) for i in SHARES]
    return line


def slot(wide, tall, steps=8):
    """The outline of an upright slot with round ends. A lying one has wide and tall the other way round."""
    r = min(wide, tall) / 2
    if wide > tall:
        return arc((wide / 2 - r, 0), r, -90, 90, steps) + arc((r - wide / 2, 0), r, 90, 270, steps)
    return arc((0, tall / 2 - r), r, 0, 180, steps) + arc((0, r - tall / 2), r, 180, 360, steps)


# ---------- cartons ----------

BOARD = 0                                  # the cardboard paint of the room
TAPE = ('#E0C27E', 'card')
PRINT = ('#8F6838', 'cardboard')
DARK = ('#6E5030', 'cardboard')


def hand_hole(p, x, z, paint, dark, body, deep=34, wide=96, tall=32):
    """A hole for the hand in both ends of a carton, at +x and -x. Its rim is pressed round."""
    p.cut(body, lambda q: [q.slab((s * x, 0, z), slot(wide, tall), deep, 0, dark, EAST) for s in (-1, 1)])
    for s in (-1, 1):
        p.tube([(s * x, a, z + b) for a, b in slot(wide + .6, tall + .6)], 1.5, paint, 8, closed=True)


@draw('basement/box big', 'basement/box small', 'basement/box tall', 'basement/box under bench')
def moving_box(p: Prop):
    """A taped carton: swollen sides, flaps folded over in two layers with a slot at each corner, tape torn off on a comb."""
    name = p.prop['name']
    w, d, h = (p.prop['fit'][a] * 1000 for a in 'xyz')
    way, tape = 0, 60
    if name == 'box small':                # its tape runs the other way
        w, d, way, tape = d, w, 90, 50
    t, lip, edge, swell = 6, 15, 4, 8      # the board, how high the folds stand, how far inside they lie, how far a side bulges
    skin = lambda z: swell * sin(pi * min(1, max(0, (z - lip) / (h - 2 * lip))))

    p.stand(turn=turned(z=way))
    rings = [(lip, -4), (lip + 1, -1.2), (lip + 3.5, 0), *((lip + (h - 2 * lip) * k / 8, 0) for k in range(1, 8)), (h - lip - 3.5, 0), (h - lip - 1, -1.2), (h - lip, -4)]
    body = lambda q: q.loft([[(x, y, z) for x, y in swollen(w - 2 * edge + 2 * less, d - 2 * edge + 2 * less, 9 + less, skin(z))] for z, less in rings], BOARD)
    if name in ('box tall', 'box under bench'):
        hand_hole(p, w / 2 - edge + skin(h - 110) - .3, h - 110, BOARD, DARK, body)
    else:
        body(p)

    for at, turn in ((h, turned(z=way)), (4, turned(z=way) @ turned(x=180))):       # the top, and the same at the bottom
        p.stand((0, 0, at), turn)
        for s in (-1, 1):
            out = d / 2 - edge - .8 - t / 2                                          # a long flap: up from the side, over, to the middle
            flap = [(out, -lip - 2), (out, -t * 1.5 - 2), *arc((out - t, -t * 1.5), t, 0, 90, 6), (out * .5, 1.4 - t / 2), (5, 2.4 - t / 2)]
            strip(p, [(0, s * a, b) for a, b in flap], w - 2 * edge - 6, t, BOARD, 1.4, core=3)
            out = w / 2 - edge - .8 - t / 2                                          # a short flap lies under them
            flap = [(out, -lip - 8), (out, -t * 2.5 - 2), *arc((out - t, -t * 2.5 - .5), t, 0, 90, 6), (out - 70, -t * 1.5 - .5)]
            strip(p, [(s * a, 0, b) for a, b in flap], d - 2 * edge - 26, t, BOARD, 1.4, side=(0, 1, 0), core=3)
        taped(p, w / 2 - edge, tape, lambda down: skin(h - down))

    if name in ('box big', 'box tall'):
        p.stand(turn=turned(z=way))
        for s, face in ((-1, FRONT), (1, turned(x=90, z=180))):                      # this way up
            first, x, z = len(p.points), -s * (w / 2 - 105), h * .55
            for a in (-29, 29):
                p.slab((x + a, s * (d / 2 - edge), z), soft([(-8, -36), (8, -36), (8, 4), (23, 4), (0, 40), (-23, 4), (-8, 4)], 3, closed=True), 1.2, .4, PRINT, face)
            p.slab((x, s * (d / 2 - edge), z - 52), oblong(104, 9, 4), 1.2, .4, PRINT, face)
            for q in p.points[first:]:                                               # the print follows the swollen side
                q.y += s * skin(q.z) * (1 - (2 * q.x / (w - 24)) ** 2)


def taped(p, half, wide, side, teeth=7):
    """Tape over the gap between two flaps and down both sides. It sinks into the gap, and its ends show the comb it was torn on."""
    top, r, line = 3.6, 5, []
    for s, long in ((-1, 70), (1, 54)):
        down = [(half + 1.6 + side(k), -k, 0) for k in (long, long * .6, r + 8)]
        round_ = [(a, b, 0) for a, b in arc((half + 1.6 - r, top - r), r, 0, 90, 5)]
        over = [(half * .8, top, 1), (half * .3, top + .4, 1)]
        line += [(s * x, z, dip) for x, z, dip in (down + round_ + over)[::-s]]
    rows = []
    for i, (x, z, dip) in enumerate(line):
        row = []
        for j in range(2 * teeth + 1):
            y = wide * (.5 - j / (2 * teeth))
            bite = 7 * (j % 2) if i in (0, len(line) - 1) else 0                    # up again between two teeth
            row.append((x, y, z + bite - dip * 2.2 * exp(-(y / 5) ** 2)))
        rows.append(row)
    p.sheet(rows, TAPE, 1)


# ---------- record boxes ----------

CARD, LID, PAPER, INK, HOLE, SHADE = '#C49A5A', '#D2AC6E', '#F4EEDC', '#4A3446', '#6E5030', '#A67C42'


def record_lid(p, lined=False):
    """The lid, open side down on z = 0. The top and its long skirts are one sheet with a notch for the thumb in each skirt.
    The end skirts fold up over the sheet's cut edges. lined: the lid is seen from below too."""
    layers = [(0, 5, LID, 0)] + [(5.2, 2.4, SHADE, 2)] * lined                       # how far inside, how thick, and where it ends

    def sheet(q):
        for less, t, paint, low in layers:
            y, z = 172 - less - t / 2, 67 - less - t / 2
            half = [(0, y, low), (0, y, low + 3), (0, y, 20), (0, y, z - 12), *((0, a, b) for a, b in arc((y - 5, z - 5), 5, 0, 90, 5)), (0, y - 20, z)]
            strip(q, [(a, -b, c) for a, b, c in half] + half[::-1], 423 - 2 * less - 2 * t, t, paint, t * .22)
    p.cut(sheet, lambda q: q.turn((0, 0, 0), [(0, -180), (17, -180), (17, 180), (0, 180)], LID, turned(x=90)), .8)
    for less, t, paint, low in layers:
        x, z = 212 - less - t / 2, 67 - less - t / 2
        for s in (-1, 1):
            strip(p, [(s * x, 0, low), (s * x, 0, z - 12), *((s * a, 0, b) for a, b in arc((x - t / 2, z - t / 2), t / 2, 0, 90, 5))],
                  344 - 2 * less, t, paint, t * .22, side=(0, 1, 0), core=t * .3)


# The strokes of RECORDS in a cell 16 wide and 36 high: corners, how round each is, and whether the end meets the start.
R = [([(0, 0), (0, 36), (16, 36), (16, 16), (2.7, 16)], [0, 0, 8, 8, 0], False), ([(8, 16), (16, 0)], 0, False)]
E = [([(18, 0), (0, 0), (0, 36), (18, 36)], 0, False), ([(0, 18), (15, 18)], 0, False)]
C = [([(16, 9), (16, 0), (0, 0), (0, 36), (16, 36), (16, 27)], 8, False)]
O = [([(16, 0), (16, 36), (0, 36), (0, 0)], 8, True)]
D = [([(16, 0), (16, 36), (0, 36), (0, 0)], [8, 8, 0, 0], True)]
S = [([(0, 9), (0, 0), (16, 0), (16, 18), (0, 18), (0, 36), (16, 36), (16, 27)], 8, False)]


def stroke(p, corners, r, whole, wide, paint):
    """A line of ink that lies on the plane z = 0, read from +z. Its square corners are mitred."""
    line = [Vector(q) for q in soft(corners, r, 6, whole)]
    n, rows = len(line), []
    for i in range(n + whole):
        q, before, after = line[i % n], line[(i - 1) % n], line[(i + 1) % n]
        one = (q - before if whole or i else after - q).normalized()
        two = (after - q if whole or i < n - 1 else one).normalized()
        way = (one + two).normalized()
        k = wide / 2 / max(way.dot(one), .5)
        rows.append([(q.x - k * way.y, q.y + k * way.x, .4), (q.x + k * way.y, q.y - k * way.x, .4)])
    p.sheet(rows, paint, .8)


def record_label(p, z):
    """A paper label on the south side with the word printed on it."""
    y = -159.2
    p.slab((0, y, z), oblong(200, 72, 3), 1.6, .4, PAPER, FRONT)
    for n, letter in enumerate((R, E, C, O, R, D, S)):
        for k, (corners, r, whole) in enumerate(letter):
            p.stand((25 * n - 83, y - .8 + .1 * k, z - 18), FRONT)
            stroke(p, corners, r, whole, 5.4, INK)
    p.stand()


@draw('record_box')
def record_box(p: Prop):
    """A lidded archive box: swollen sides, a hole for the hand at each end, a folded lid and a printed label."""
    rings = [(0, 3, 0), (.8, 1, 0), (3, 0, 0), *((262 * k / 7, 0, 3 * sin(pi * k / 7)) for k in range(1, 7)), (262, 0, 0)]
    body = lambda q: q.loft([[(x, y, z) for x, y in swollen(393 - 2 * less, 312 - 2 * less, 9 - less, bow)] for z, less, bow in rings], CARD)
    hand_hole(p, 198.6, 149.5, CARD, HOLE, body, 30, 100)
    record_label(p, 104.5)
    p.stand((0, 0, 205))
    record_lid(p)


@draw('record_box_open')
def record_box_open(p: Prop):
    """The same box with its lid off: board with its flutes in the long edges, folders with tabs and paper, the lid leaning on one end."""
    high, thick, bow = 255, 8, 4
    swell = lambda z: bow * sin(pi / 2 * z / high)                                   # the long sides give way at the top

    def ring(inside, long, short=None):
        """The outline, so far inside the outer face. The long edges are cut (their height), the short ones are folded over."""
        line = swollen(393 - 2 * inside, 312 - 2 * inside, max(9 - inside, 1.5), swell(long))
        return [(x, y, long if j // 11 % 2 == 0 and j % 11 > 3 else short or long) for j, (x, y) in enumerate(line)]
    outer = [ring(3, 0), ring(1, .8), ring(0, 3), *(ring(0, z) for z in (45, 95, 150, 205, 240)), ring(0, high - 1.2), ring(.5, high - .3), ring(1.4, high)]
    inner = [ring(1.5, high - 7, high), ring(thick - 1.5, high - 7, high), ring(thick - 1.4, high), ring(thick - .5, high - .3), ring(thick, high - 1.2),
             *(ring(thick, z) for z in (240, 205, 150, 95, 45, 10))]
    paints = [CARD] * (len(outer) + 4) + [SHADE] * 6
    hand_hole(p, 198.6, 174.5, CARD, HOLE, lambda q: bands(q, outer + inner, paints), 60, 100)
    for s in (-1, 1):                                                                # the wavy paper inside the board
        wave = [(x, s * (156 - thick / 2 + bow * (1 - (x / 187) ** 2) + 2 * sin(tau * x / 13))) for x in (-180 + 2.6 * k for k in range(139))]
        p.sheet([[(x, y, z) for x, y in wave[::-s]] for z in (high - 7, high - .8)], LID, 1.1)
    record_label(p, 129.5)

    for n, (x, lean, paint, tab) in enumerate(((-184, 0, '#E8CB8A', 100), (-158, 0, '#C8553F', -20), (-132, 0, '#E8CB8A', 20), (-106, 0, '#E8CB8A', -60),
                                               (-80, 0, '#4F8068', 90), (-54, 0, '#E8CB8A', -10), (7.2, -7, '#C8553F', 50), (58.5, -13, '#E8CB8A', -50))):
        p.stand((x, 0, 11), turned(y=lean))
        folder(p, paint, tab, 232 + 6 * (n % 3))
    p.stand(Vector((272, 0, 0)) + turned(y=-15) @ Vector((67, 0, 172)), turned(y=-105) @ turned(z=90))
    record_lid(p, True)


def folder(p, paint, tab, high):
    """A fat file folder, 21 mm thick from x = 0: a front, papers, and a back with the tab."""
    ear = [(tab + 47, high), (tab + 38, high + 20), (tab - 38, high + 20), (tab - 47, high)]
    p.slab((2.5, 0, 0), soft([(-146, 0), (146, 0), (146, high), *ear, (-146, high)], [0, 0, 6, 5, 6, 6, 5, 6], closed=True), 5, 1.6, paint, EAST)
    p.slab((18.5, 0, 0), soft([(-146, 0), (146, 0), (146, high - 4), (-146, high - 4)], [0, 0, 6, 6], closed=True), 5, 1.6, paint, EAST)
    p.box((7.8, 2, high / 2 - 8), (5, 282, high - 20), .8, PAPER)
    p.box((13, -3, high / 2 - 11), (5, 278, high - 26), .8, PAPER)
    p.slab((5.2, tab, high + 9), oblong(56, 12, 2), .8, .3, PAPER, EAST)


# ---------- cloth ----------

# A sewn end: how far from it, and how fat the cloth is there, both in shares of half its thickness. The dip is the line of stitches.
HEM = [(0, .2), (.1, .5), (.3, .76), (.65, .95), (1, 1), (1.5, 1), (1.75, .72), (2, 1)]


@draw('folded_towels')
def folded_towels(p: Prop):
    """Three towels, each folded twice: a fat round fold at the front, and behind it one fold over two hems."""
    lo, hi = p.stand(turn=Matrix.Diagonal([1 / k for k in p.scale]))                 # in the room's own millimetres, so a squeezed pile keeps round folds
    size, mid = hi - lo, (lo + hi) / 2
    tall = size.z / 3
    t = tall / 4                                                                     # one layer
    kx, ky, _ = p.scale

    def settle(x, y, z):
        """The pile sinks towards its edges, the higher the more, and lies a little uneven."""
        a, b = (x - mid.x) / size.x * 2, (y - mid.y) / size.y * 2
        up = z / size.z
        return x, y, z - up * size.z * .035 * (a ** 4 + b ** 4) - up * (1 - up) * size.z * .03 * sin(5 * a + 2.2 * b + 1)

    for n, (paint, off) in enumerate((('#F6986E', 0), ('#FFE08B', 14), ('#8FDAD5', -8))):
        x0, x1, half, y = (off - 158) * kx, (off + 170) * kx, 119 * ky, off * ky
        z = [lo.z + n * tall + t * (k + .5) for k in range(4)]
        nose, r = x1 - 2 * t, t * .47                                                # the middle of the front fold; half the cloth
        line = [(x0 + 5 + (nose - x0 - 5) * k / 5, z[0]) for k in range(5)]
        line += [(nose + a, (z[1] + z[2]) / 2 + b) for a, b in arc((0, 0), 1.5 * t, -90, 90, 12)]
        line += [(nose + (x0 + t - nose) * k / 6, z[3]) for k in range(1, 6)]
        line += [(x0 + t + a, (z[2] + z[3]) / 2 + b) for a, b in arc((0, 0), t / 2, 90, 270, 7)]
        line += [(x0 + t + (nose - x0 - t) * k / 5, z[2]) for k in range(1, 5)]
        line += [(nose + a, (z[1] + z[2]) / 2 + b) for a, b in arc((0, 0), t / 2, 90, -90, 6)]
        line += [(nose + (x0 + 11 - nose) * k / 5, z[1]) for k in range(1, 6)]
        rings = []
        for i, q in enumerate(line):
            a, b = Vector(line[max(i - 1, 0)]), Vector(line[min(i + 1, len(line) - 1)])
            way = (b - a).normalized()
            wide = half - 1.5 + 1.5 * sin(i * .55 + n * 2)                           # no two layers end at the same place
            for go, fat in (HEM if not i else [(-go, fat) for go, fat in HEM[::-1]] if i == len(line) - 1 else [(0, 1)]):
                at = Vector(q) + way * go * r
                rings.append([settle(at.x - way.y * v, y + u, at.y + way.x * v) for u, v in cloth_edge(wide - r * (1 - fat), r * fat)])
        p.loft(rings, paint)


def cloth_edge(half, r):
    """The outline of one layer of cloth, cut across: round edges, and on its outer side the stitches of the hem along both."""
    hem = min(11, half * .16)
    sewn = [(half - hem - 1.5, -r), (half - hem, -r * .72), (half - hem + 1.5, -r)]
    return (arc((half - r, 0), r, -90, 90, 7) + [(half * .3, r), (-half * .3, r)] + arc((r - half, 0), r, 90, 270, 7)
            + [(-u, v) for u, v in sewn[::-1]] + [(-half * .3, -r), (half * .3, -r)] + sewn)


# ---------- moulded plastic ----------

CORNERS = ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270))


def hoop(p, hx, hy, r, profile, paint):
    """A moulded rim or band around a basket with half sizes hx and hy. profile: its section as (outwards, height) points."""
    p.loft([[(x * (hx - r) + a * (r + o), y * (hy - r) + b * (r + o), z) for o, z in profile]
            for x, y, turn in CORNERS for a, b in arc((0, 0), 1, turn, turn + 90, 7)], paint, closed=True)


@draw('wash_basket')
def wash_basket(p: Prop):
    """A moulded laundry basket: leaning sides with real slots, stout corners, a rolled rim and a grip at each short end."""
    pale, dark = '#62CECE', '#328A9F'
    low, high, r, wall, lean = 14, 254, 34, 8, .05
    at = lambda z: (257 + lean * z, 167 + lean * z)                                  # the outer face at this height
    middle = (low + high) / 2
    for k in range(4):                                                               # east, north, west, south
        short = k % 2 == 0
        out, along = at(middle) if short else at(middle)[::-1]
        n, holes = (6 if short else 10), []
        for i in range(n):
            x = (i - (n - 1) / 2) * 46
            holes.append([(x + a, 72 - middle + b) for a, b in slot(29, 74)])
            if not (short and i in (2, 3)):
                holes.append([(x + a, 183 - middle + b) for a, b in slot(29, 88)])
        if short:                                                                    # the grip, over a plate that carries the load
            holes.append([(a, 206 - middle + b) for a, b in slot(82, 34, 10)])
        way = turned(z=90 * k)
        half, tip = (high - low) / 2, lean * (high - low) / 2
        edge = [(-(along - r - tip), -half), (along - r - tip, -half), (along - r + tip, half), (-(along - r + tip), half)]
        p.slab(way @ Vector((out - wall / 2, 0, middle)), edge, wall, 1.6, pale, way @ EAST @ turned(x=degrees(atan(lean))), holes, steps=1)
    for x, y, a in CORNERS:                                                          # the corners stand 2 mm proud of the sides
        section = [(r + .6, -9), (r + 2, -7.4), *arc((0, 0), r + 2, 0, 90), (-7.4, r + 2), (-9, r + .6),
                   (-9, r - wall - .6), (-7.4, r - wall - 2), *arc((0, 0), r - wall - 2, 90, 0), (r - wall - 2, -7.4), (r - wall - .6, -9)]
        way = turned(z=a)
        p.loft([[Vector((x * (at(z)[0] - r), y * (at(z)[1] - r), z)) + way @ Vector((b, c, 0)) for b, c in section] for z in (low, high)], pale)
    hoop(p, *at(high), r, soft([(-14, 243), (-14, 271), (6.3, 271), (6.3, 235), (-1, 235), (-1, 243)], [4, 11, 11, 3.4, 3, 1], 3, True), dark)
    hoop(p, *at(122), r, [(o - 4, z + 122) for o, z in oblong(16, 20, 5, 3)], dark)
    p.stack((0, 0, 0), [(0, 508, 328, 30), (9, 526, 346, 37), (24, 532, 352, 39)], dark, 3)


def moulded(p, w, d, r, side, paint):
    """A body with round corners. side: its section from the bottom up, as (how far inside the outline w by d, height) points."""
    p.stack((0, 0, 0), [(z, w - 2 * less, d - 2 * less, max(r - less, 18)) for less, z in side], paint, steps=9)


@draw('storage_tote')
def storage_tote(p: Prop):
    """A lidded bin: a leaning tub on a foot, its collar with a ribbed grip, a stepped lid, and two clips that snap over the rim."""
    tub, lid, card, dark = '#2E979E', '#63C7B9', '#FFE5B2', '#343852'
    moulded(p, 536, 330, 46, soft([(30, 0), (18, 0), (16, 14), (11.5, 17), (2, 246), (-5, 252), (-5, 294), (4, 294)], [0, 6, 2, 2, 4, 4, 1, 0]), tub)
    moulded(p, 562, 356, 54, soft([(12, 289), (0, 289), (0, 327), (16, 327), (20, 318), (31, 318), (36, 333), (64, 333), (67, 330), (76, 330)],
                                  [0, 2, 10, 4, 3, 3, 4, 2, 2, 0]), lid)

    for s in (-1, 1):
        lip = [(s * a, 0, b) for a, b in [(262, 262), (270, 262), *arc((270, 254), 8, 90, 0, 6)[1:], (278, 230)]]
        strip(p, lip, 140, 5, tub, 2, side=(0, 1, 0))                                # the grip, on five ribs
        for k in range(5):
            p.slab((0, 30 * (k - 2), 0), [(s * 262, 216), (s * 267, 216), (s * 277, 233), (s * 277, 256), (s * 262, 258)], 5, 1.4, tub, FRONT, steps=1)

        clip = [(-154, 326), (-157, 329.6), (-166, 329.8), *arc((-172, 320), 9.6, 90, 180, 6), (-181.6, 300), (-181.2, 262), (-183, 250), (-187, 240)]
        strip(p, [(s * 183, a, b) for a, b in clip], 50, 5, dark, 2, steps=3)
        p.tube([(s * 183 + a, -153, 324.5) for a in (-27, 27)], 5.5, dark)            # it turns on a pin in the lid's channel
        for z in (264, 273, 282):
            p.box((s * 183, -184, z), (34, 4, 4.5), 1.8, dark)

    p.stand((0, -160.2, 177.5), turned(x=90 + 2.37))                                 # the card lies on the leaning side
    p.slab((0, 0, 1), oblong(172, 96, 12), 6, 1.6, tub, holes=[oblong(152, 77, 6)])
    p.slab((0, 0, 1), oblong(156, 81, 6), 3, .5, card)
    for x, y, wide in ((-3.5, 16.5, 99), (-13.5, -6.5, 79)):
        p.slab((x, y, 2.6), slot(wide, 8), 1.2, .4, dark)


# ---------- shelves ----------

BRIGHT = ('#C3C9D1', 'steel')
RUBBER = ('#262B38', 'rubber')
HOLLOW = ('#1E2636', 'painted_metal')


def bolt(p, at, r, turn):
    """A hexagon head on its washer."""
    p.turn(at, [(r * 1.5, -1), (r * 1.5, r * .15), (r * 1.35, r * .3), (r * .7, r * .3)], BRIGHT, turn, 20)
    p.slab(Vector(at) + turn @ Vector((0, 0, r * .6)), [(r * cos(k * pi / 3), r * sin(k * pi / 3)) for k in range(6)], r * .9, r * .18, BRIGHT, turn, steps=1)


@draw('storage_shelves')
def storage_shelves(p: Prop):
    """Store shelving: slotted posts in rubber shoes, yellow beams riveted on, loose pine boards, crossed straps at the back."""
    steel, pine, yellow = '#394963', '#BE7953', '#F7B558'
    _, hi = p.stand(turn=Matrix.Diagonal([1 / k for k in p.scale]))                  # in the room's millimetres: two rooms show it narrower
    w, tops, bars = hi.x, (150, 635, 1110, 1585), (554, 1034, 1510)
    for x in (22 - w, w - 22):
        for y in (-207, 207):
            def slots(q):
                for z in range(60, 1760, 80):                                        # none where a beam or a bar is fixed
                    if all(abs(z - top + 35) > 48 for top in tops):
                        q.slab((x, y, z), slot(9, 30, 5), 60, 0, HOLLOW, FRONT)
                    if all(abs(z + 40 - bar) > 36 for bar in bars):
                        q.slab((x, y, z + 40), slot(9, 30, 5), 60, 0, HOLLOW, EAST)
            p.cut(lambda q: q.stack((x, y, 0), [(6, 39, 39, 6), (1832, 39, 39, 6)], steel), slots)
            p.stack((x, y, 0), [(0, 44, 44, 8), (34, 44, 44, 8)], RUBBER, 3)
            p.stack((x, y, 0), [(1812, 44, 44, 8), (1840, 44, 44, 8)], RUBBER, 5)

    beam = soft([(10, -13), (-10, -13), (-10, -5.5), (-7.5, -3.5), (-7.5, 3.5), (-10, 5.5), (-10, 13), (10, 13)], [2, 3, 1.5, 1.5, 1.5, 1.5, 3, 2], 3, True)
    for top in tops:
        for s in (-1, 1):
            p.loft([[(x, s * (217 - a), top - 35 + b) for a, b in beam] for x in (43 - w, w - 43)], yellow)
            p.box((s * w / 3, 0, top - 30), (36, 416, 16), 2, steel)
            p.slab((s * (w - 27), -228, top - 35), oblong(48, 62, 7), 5, 1.4, yellow, FRONT)
            for z in (-18, 18):
                p.ball((s * (w - 22), -230.4, top - 35 + z), (6, 3, 6), BRIGHT)
        for y in (-148.5, 0, 148.5):
            p.box((0, y, top - 11), (2 * w - 90, 145.5, 22), 3.5, pine, steps=2)

    for s in (-1, 1):
        for z in bars:
            p.box((s * (w - 22), 0, z), (24, 380, 36), 6, steel)
            for y in (-207, 207):
                bolt(p, (s * (w - 2.5), y, z), 8, turned(y=90 * s))
        wide, tall = 2 * (w - 21), 1568
        p.box((0, 229 + s * 1.2, 905), (hypot(wide, tall) + 26, 2.4, 28), .8, steel, turned(y=s * degrees(atan(tall / wide))))
        for z in (121, 1689):
            bolt(p, (s * (w - 21), 231.4, z), 6, turned(x=-90))
    bolt(p, (0, 226.6, 905), 9, FRONT)


@draw('linen_shelf')
def linen_shelf(p: Prop):
    """A cottage wall shelf: a boarded back under an arched cap, ends with a round shoulder and a cove, shelves with a coloured nose."""
    back, board, nose = '#E39752', '#FFCC79', '#BF6542'
    for k in range(8):
        a, b = 120 * k - 479.5, 120 * k - 360.5
        top = [(x, 612 + 135 * sqrt(1 - (x / 480) ** 2)) for x in (b + (a - b) * i / 10 for i in range(11))]
        p.slab((0, 136, 0), [(a, 112), (b, 112), *top], 26, 3, back, FRONT)
    arch = [(-472 * cos(pi * k / 48), 135, 620 + 127 * sin(pi * k / 48)) for k in range(49)]
    strip(p, [(-472, 135, 596), *arch, (472, 135, 596)], 30, 16, back, 5, side=(0, 1, 0), steps=3)

    cove = [(-150 + 232 * sin(pi / 2 * k / 16), 100 * cos(pi / 2 * k / 16)) for k in range(17)]
    end = soft([(122, 0), (122, 620), (-150, 620), *cove], [5, 3, 58, 12, *[0] * 15, 9], 8, True)
    for s in (-1, 1):
        p.slab((s * 460, 0, 0), end, 40, 5, board, EAST)
        for z in (119, 386):
            for y in (-95, 70):
                p.ball((s * 480, y, z), (3.5, 9, 9), nose)                           # a plug over each screw
    for top in (133, 400):
        p.box((0, -13, top - 14), (884, 272, 28), 2, board)
        p.box((0, -151, top - 14), (880, 14, 28), 6.5, nose)
