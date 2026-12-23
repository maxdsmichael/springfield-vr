"""The school's own signs: the boats over the doors, the paper notices, two posters, the menu and the big notice board.

Everything here is drawn flat, as it lies on a table: x to the right, y up the picture, z towards the reader. FRONT stands it up at its wall.
"""
import random
from math import acos, atan2, cos, degrees, exp, pi, radians, sin, tau

import bmesh
from mathutils import Matrix, Vector
from mathutils.geometry import delaunay_2d_cdt

from . import draw
from .kit import Prop, curve, oblong, soft, turned

INK, PAPER, TEAL, YELLOW, CORAL, BLUE, GREEN, ORANGE = '#2B2926', '#FBF6E8', '#4F8C94', '#E8B23A', '#E06754', '#3F6FA8', '#5E9E5A', '#E58B3A'
BUTTER, OAK, SLATE = '#F2D27E', '#A66E3E', '#33504B'
CHROME, BRASS, TAPE = ('#C9CDD2', 'chrome'), ('#D2AC5A', 'brass'), ('#DDC48B', 'paper')
FRONT = turned(x=90)


# ---------- lines, and the ground they lie on ----------

def aside(line, d, closed=True):
    """The same line, d to its left. That is inside an outline that runs anticlockwise. Where a bend has no room left, its points meet."""
    q = [Vector(a) for a in line]
    n = len(q)
    way = [(q[(i + 1) % n] - q[i]).normalized() for i in range(n)]
    side = [q[i] + Vector((-w.y, w.x)) * d for i, w in enumerate(way)]
    left = [i for i in range(n if closed else n - 1) if way[i].length]
    while True:
        first = []
        for k, b in enumerate(left):                # each side begins where it meets the one before it
            a = left[k - 1]
            turn = way[a].cross(way[b])
            alone = abs(turn) < 1e-3 or not closed and not k
            first.append(side[b] if alone else side[a] + way[a] * ((side[b] - side[a]).cross(way[b]) / turn))
        last = first[1:] + [first[0] if closed else q[-1] + side[left[-1]] - q[left[-1]]]
        stay = [i for i, a, b in zip(left, first, last) if (b - a).dot(way[i]) > 0]
        if len(stay) == len(left) or len(stay) < (3 if closed else 1):
            return [next((a for i, a in zip(left, first) if i >= j), last[-1]) for j in range(n)]
        left = stay


def anticlockwise(line):
    line = [Vector(q) for q in line]
    return line if sum(a.cross(b) for a, b in zip(line, line[1:] + line[:1])) > 0 else line[::-1]


def finer(line, grain, closed=True):
    """The same line, with no piece longer than `grain`."""
    out = []
    for a, b in zip(line, line[1:] + line[:1] if closed else line[1:]):
        n = max(1, round((b - a).length / grain))
        out += [a.lerp(b, k / n) for k in range(n)]
    return out if closed else out + [line[-1]]


def ripple(x0, x1, y, high, waves, start=0.0, steps=10):
    """The points of a line of water."""
    n = round(waves * steps)
    return [(x0 + (x1 - x0) * k / n, y + high * sin(start + tau * waves * k / n)) for k in range(n + 1)]


def disc(x, y, r, n=32):
    a, b = r if isinstance(r, tuple) else (r, r)
    return [(x + a * cos(tau * k / n), y + b * sin(tau * k / n)) for k in range(n)]


def dome(x, y, r, edge, rise):
    """How high a padded round shape is: `edge` at its rim and `rise` more in its middle."""
    a, b = r if isinstance(r, tuple) else (r, r)
    return lambda u, v: edge + rise * max(0, 1 - ((u - x) / a) ** 2 - ((v - y) / b) ** 2)


class Ground:
    """What a picture lies on: a board, a slate or a sheet of paper. at(x, y): how high its face is there. grain: how long a straight piece
    may be, so that it still follows the bends of the sheet. 0 for a flat ground."""

    def __init__(self, p, at=lambda x, y: 0.0, grain=0):
        self.p, self.at, self.grain = p, at, grain

    def put(self, bm, paint):
        """paint: one, or a function of a face."""
        bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=.004)
        for v in bm.verts:
            v.co.z += self.at(v.co.x, v.co.y)
        self.p.add(bm, paint=paint, faces=paint if callable(paint) else None)

    def cut(self, line, high, paint, e=.4, steps=2, grain=0, folds=(), under=.3, pad=0):
        """A shape cut out of card and laid down, `high` thick, with an eased edge. high may be a function of (x, y), for a shape that is
        padded or folded. grain: how fine the net of its face is then. folds: pairs of its corners, where two planes meet.
        under: how deep its edge goes on into the ground. pad: it is a card on a smaller pad, whose edge lies this far in. Answers the ground
        on top of it."""
        top = high if callable(high) else lambda x, y: high
        grain = min(g for g in (grain, self.grain, 1e9) if g)
        line = finer(anticlockwise(line), grain)
        bm = bmesh.new()
        foot = [(pad, -under), (pad, -1), (0, -1)] if pad else [(0, -under)]
        rings = [[bm.verts.new((*q, z)) for q in (aside(line, d) if d else line)] for d, z in foot]
        edge = [(e * (1 - cos(a)), e * (1 - sin(a))) for a in (pi / 2 * k / steps for k in range(steps + 1))]
        for d, low in edge + [(e + max(.6, e * .5), 0)] * (steps > 1):              # the last ring keeps the big face flat up to its soft edge
            rings.append([bm.verts.new((*q, top(*q) - low)) for q in aside(line, d)])
        for a, b in zip(rings, rings[1:]):
            for j in range(len(line)):
                bm.faces.new((a[j - 1], a[j], b[j], b[j - 1]))
        ends = [tuple(min(range(len(line)), key=lambda i: (line[i] - Vector(q)).length) for q in fold) for fold in folds]
        self.lid(bm, rings[-1], top, grain, ends)
        self.put(bm, paint)
        return Ground(self.p, lambda x, y: self.at(x, y) + top(x, y), grain if grain < 1e8 else 0)

    @staticmethod
    def lid(bm, ring, top, grain, folds=()):
        """Closes a ring with triangles, and with a net of points inside it if the face has to bend."""
        flat, net = [v.co.to_2d() for v in ring], []
        n, sides = len(flat), list(zip(flat, flat[1:] + flat[:1]))
        if grain < 1e8:
            lo, hi = (Vector([f(q[i] for q in flat) for i in (0, 1)]) for f in (min, max))
            for row in range(int((hi.y - lo.y) / (grain * .87)) + 1):
                for k in range(int((hi.x - lo.x) / grain) + 2):
                    q = lo + Vector(((k + row % 2 / 2) * grain, (row + .5) * grain * .87))
                    inside = sum((a.y > q.y) != (b.y > q.y) and q.x < a.x + (b.x - a.x) * (q.y - a.y) / (b.y - a.y) for a, b in sides) % 2
                    if inside and all((q - a - (b - a) * min(1, max(0, (q - a).dot(b - a) / max((b - a).length_squared, 1e-9)))).length > grain * .45 for a, b in sides):
                        net.append(q)
        found, _, faces, was, _, _ = delaunay_2d_cdt(flat + net, [(i, (i + 1) % n) for i in range(n)] + list(folds), [], 1, 1e-4)
        corners = [ring[old[0]] if old and old[0] < n else bm.verts.new((*q, top(*q))) for q, old in zip(found, was)]
        for f in faces:
            if len({corners[i] for i in f}) == 3:
                bm.faces.new([corners[i] for i in f])

    def line(self, path, wide, high, paint, closed=False, shape='card'):
        """A line with round ends. shape: 'card' has eased edges, 'bead' is half round, 'thin' is a flat one with few faces, and 'chalk' has
        rough sides."""
        path = [Vector(q) for q in path]
        if self.grain or shape == 'chalk':
            path = finer(path, 4.5 if shape == 'chalk' else self.grain, closed)
        w, e, rough = wide / 2, min(.4, high * .6), random.Random(round(path[0].x * 7 + path[0].y))
        rows = {'card': [(-w, -.3), (-w, high - e), (e - w, high), (w - e, high), (w, high - e), (w, -.3)],
                'thin': [(-w, -.3), (-w * .78, high), (w * .78, high), (w, -.3)],
                'chalk': [(-w, -.3), (-w * .7, high), (w * .7, high), (w, -.3)],
                'bead': [(-w, -.3)] + [(-w * cos(pi * k / 6), high * sin(pi * k / 6)) for k in range(7)] + [(w, -.3)]}[shape]
        bm = bmesh.new()

        crumbs = [[1 + rough.uniform(-.2, .12) for _ in path] for _ in (0, 1)]

        def beside(d):
            q = aside(path, d, closed)
            if shape == 'chalk':
                q = [c + (a - c) * k for a, c, k in zip(q, path, crumbs[d > 0])]
            if closed:
                return q
            start, end = ([c + (a - c) * cos(f) + (c - b).normalized() * abs(d) * sin(f) for f in ((.9,) if shape == 'thin' else (.55, 1.05, pi / 2))]
                          for a, b, c in ((q[0], path[1], path[0]), (q[-1], path[-2], path[-1])))
            return start[::-1] + q + end
        climb = 0 if closed else .05 / len(path)           # a hair, because some letters cross their own line, and two faces in one plane flicker
        grid = [[bm.verts.new((*q, z + climb * j * (z > 0))) for j, q in enumerate(beside(d))] for d, z in rows]
        for a, b in zip(grid, grid[1:]):
            for j in range(0 if closed else 1, len(a)):
                bm.faces.new((a[j - 1], a[j], b[j], b[j - 1]))
        if shape == 'thin' and not closed:
            bm.faces.new([row[0] for row in grid])
            bm.faces.new([row[-1] for row in grid[::-1]])
        self.put(bm, paint)

    def words(self, text, x, y, high, paint, wide=.17, lift=.8, shape='card', lean=.7):
        """A line of our own capitals around x. It stands on y. Each was cut out by hand, so none stands quite straight."""
        u, at, spots = high / 6, 0, []
        for ch in text:
            spots.append((ch, at - (1.4 if ch == 'I' else 0)))
            at += 2.6 if ch == ' ' else 2.8 if ch == 'I' else 5.6
        for k, (ch, left) in enumerate(spots):
            turn = Matrix.Rotation(radians((k * 7 % 5 - 2) * lean), 2)
            for more, (line, r, *whole) in enumerate(LETTERS.get(ch, ())):         # where strokes cross, the second one lies on the first
                put = [turn @ (Vector(q) - Vector((2, 3))) + Vector((left - at / 2 + 2.9, 3)) for q in soft(line, r, 6 if shape == 'card' else 3 if shape == 'thin' and high < 30 else 4, bool(whole))]
                self.line([(x + q.x * u, y + q.y * u) for q in put], high * wide, lift + .08 * more, paint, bool(whole), shape)

    def drop(self, x, y, r, tip, high, paint, rise=0.0, e=.5, line=0.0):
        """A drop of water: a ball of radius r, and a soft point `tip` above its middle. line: how wide the ink around it is.
        Answers the ground on top of it."""
        blunt = min(r * .3, 5 + r * .1)
        peak = tip + .5 * blunt * (tip * tip - r * r) / tip / r                    # rounding takes this much off a point
        side, n = acos(r / peak), 14 if r < 25 else 22 if r < 60 else 40           # the straight flanks leave the ball at this angle from the top
        ball = [pi / 2 + side + (tau - 2 * side) * k / n for k in range(n + 1)]
        shape = soft([(x + r * cos(a), y + r * sin(a)) for a in ball] + [(x, y + peak)], [0] * (n + 1) + [blunt], 5, True)
        if line:
            self.cut(aside(shape, -line), high * .6, INK, .4)
        return self.cut(shape, dome(x, y + tip * .1, (r * 1.02, tip), high, rise), paint, e, 3, max(3, r * .2))

    def boat(self, x, y, wide, light, dark, tilt=0.0, line=0.0, high=.9, small=False, under=.3, pad=''):
        """The school's folded paper boat, its keel around (x, y): a sail with a fold down its middle, behind a hull with two raised ends.
        line: how wide the ink around it is. small: it is one of many, so it has few faces. under: how far its edge goes on down.
        pad: the paint of the pad that it stands on, if it stands on one."""
        turn, steps, e = Matrix.Rotation(tilt, 2), 1 if small else 3, .2 if small else .4

        def put(*points):               # (across, up, how round) in shares of its width
            return soft([turn @ Vector(q[:2]) * wide + Vector((x, y)) for q in points], [q[2] * wide for q in points], steps, True)

        def side(u, v):                 # how far a place is from the fold, 1 at the ends of the hull
            return (turn.inverted() @ Vector((u - x, v - y))).x / wide * 2

        def folded(low, rise):
            return lambda u, v: low + rise * (1 - abs(side(u, v)))
        r = .012
        hull = put((-.3, 0, r), (.3, 0, r), (.5, .27, r), (.2, .22, r), (0, .27, 0), (-.2, .22, r), (-.5, .27, r))
        fold = put((0, .18, 0), (0, .62, 0), (0, 0, 0), (0, .27, 0))
        if line:
            whole = put((-.3, 0, r), (.3, 0, r), (.5, .27, r), (.2, .22, 0), (0, .62, r), (-.2, .22, 0), (-.5, .27, r))
            ink = (lambda f: INK if f.calc_center_median().z > self.at(x, y) - 1.5 else pad) if pad else INK
            self.cut(aside(whole, -line), high * .5, ink, .3, under=under, pad=7 if pad else 0)
            self.cut(aside(hull, -line * .8), folded(high * 1.3, high * .5), INK, .3)
        self.cut(put((-.2, .18, 0), (0, .18, 0), (.2, .18, 0), (0, .62, 0)), folded(high * .9, high * .5),
                 lambda f: light if side(*f.calc_center_median().xy) < 0 else dark, e, steps - (not small), folds=[fold[:2]])
        self.cut(hull, folded(high * 1.6, high * .6), light, e, steps - (not small), folds=[fold[2:]])


# Our own capitals in a cell 4 wide and 6 high: the corners of each stroke, how round they are, and True if its end meets its start.
LETTERS = {
    'A': [([(0, 0), (2, 6), (4, 0)], .6), ([(.75, 1.8), (3.25, 1.8)], 0)],
    'B': [([(0, 3), (0, 6), (3.6, 6), (3.6, 3.1), (.1, 3.1)], [0, .4, 1.45, 1.45, 0]), ([(.1, 3.1), (4, 3.1), (4, 0), (0, 0), (0, 3)], [0, 1.55, 1.55, .4, 0])],
    'C': [([(3.9, 4.7), (3.3, 6), (0, 6), (0, 0), (3.3, 0), (3.9, 1.3)], [0, .9, 2.1, 2.1, .9, 0])],
    'D': [([(0, 0), (4, 0), (4, 6), (0, 6)], [.4, 2.3, 2.3, .4], True)],
    'E': [([(3.7, 6), (0, 6), (0, 0), (3.7, 0)], .5), ([(0, 3.1), (3.1, 3.1)], 0)],
    'F': [([(3.7, 6), (0, 6), (0, 0)], .5), ([(0, 3), (3.1, 3)], 0)],
    'G': [([(3.9, 4.7), (3.3, 6), (0, 6), (0, 0), (3.9, 0), (3.9, 2.8), (2.3, 2.8)], [0, .9, 2.1, 2.1, 1.3, .3, 0])],
    'H': [([(0, 0), (0, 6)], 0), ([(4, 0), (4, 6)], 0), ([(0, 3), (4, 3)], 0)],
    'I': [([(2, 0), (2, 6)], 0)],
    'K': [([(0, 0), (0, 6)], 0), ([(3.8, 6), (.2, 2.6)], 0), ([(1.5, 3.8), (4, 0)], 0)],
    'L': [([(0, 6), (0, 0), (3.6, 0)], .5)],
    'M': [([(-.1, 0), (.3, 6), (2, 2), (3.7, 6), (4.1, 0)], .5)],
    'N': [([(0, 0), (0, 6), (4, 0), (4, 6)], .5)],
    'O': [([(0, 0), (4, 0), (4, 6), (0, 6)], 1.98, True)],
    'P': [([(0, 0), (0, 6), (3.9, 6), (3.9, 2.6), (0, 2.6)], [0, .4, 1.65, 1.65, 0])],
    'R': [([(0, 0), (0, 6), (3.9, 6), (3.9, 2.7), (0, 2.7)], [0, .4, 1.6, 1.6, 0]), ([(1.9, 2.7), (4, 0)], 0)],
    'S': [([(3.8, 4.9), (3.4, 6), (.1, 6), (.1, 3.1), (4, 3.1), (4, 0), (.5, 0), (0, 1.1)], [0, .8, 1.45, 1.45, 1.5, 1.5, .8, 0])],
    'T': [([(0, 6), (4, 6)], 0), ([(2, 6), (2, 0)], 0)],
    'U': [([(0, 6), (0, 0), (4, 0), (4, 6)], 1.98)],
    'W': [([(-.2, 6), (1, 0), (2, 4), (3, 0), (4.2, 6)], .5)],
    'X': [([(0, 6), (4, 0)], 0), ([(4, 6), (0, 0)], 0)],
    'Y': [([(0, 6), (2, 2.9), (4, 6)], .3), ([(2, 2.9), (2, 0)], 0)],
    '?': [([(.1, 4.7), (.5, 6), (3.8, 6), (3.8, 3.3), (2, 3.1), (2, 1.9)], [0, 1, 1.6, 1.4, .8, 0]), ([(2, .15), (2, .2)], 0)],
}


# ---------- the boats over the doors ----------

def cap(p, x, y, z, r):
    """The domed cap of a screw, in its cup."""
    p.turn((x, y, z), soft([(r, -1), (r, 1.4), (r * .84, 1.9), (r * .8, 1.2), (r * .74, 1.8), (r * .5, r * .42), (0, r * .5)], [0, .6, .3, 0, .4, r * .5, 0], 3), CHROME)


def door_sign(p, colour):
    """A thick painted board, 480 by 340, with a fat round rim. The cream field in it lies 7 mm deeper. Answers the field."""
    p.stand(turn=FRONT)
    rim = [(3, 0), (0, 0)] + soft([(0, 1), (0, 18), (17.6, 18), (17.6, 11), (20, 11)], [0, 7, 6, .8, 0], 5)[1:-1]
    bm = bmesh.new()
    rings = [[bm.verts.new((*q, z)) for q in oblong(480 - 2 * d, 340 - 2 * d, 50 - d, 12)] for d, z in rim + [(20, 11)]]
    for a, b in zip(rings, rings[1:]):
        for j in range(len(a)):
            bm.faces.new((a[j - 1], a[j], b[j], b[j - 1])).material_index = b is rings[-1]
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1]).material_index = 1
    p.add(bm, faces=lambda f: PAPER if f.material_index else colour)
    g = Ground(p, lambda x, y: 11.0)
    g.line(ripple(-185, 185, -120, 6, 3), 12, 2.4, TEAL, shape='bead')
    for x in (-200, 200):
        cap(p, x, 24, 11, 8)
    return g


def hull(g, colour, dark):
    """The folded boat that carries something: two sides that slant away from the fold in its middle, and the brim that is turned up along its top."""
    def side(f):
        return colour if f.calc_center_median().x < 0 else dark

    def high(x, y):
        return 2.6 + 3 * (1 - abs(x) / 165)
    g.cut(soft([(-100, -100), (0, -100), (100, -100), (165, -12), (55, -28), (0, -8), (-55, -28), (-165, -12)], [7, 0, 7, 6, 9, 0, 9, 6], 4, True), high, side, 1.2, 3,
          folds=[((0, -100), (0, -8))])
    brim = soft([(-165, -12), (-153.2, -28), (-55, -43), (0, -23), (55, -43), (153.2, -28), (165, -12), (55, -28), (0, -8), (-55, -28)], [6, 3, 9, 0, 9, 3, 6, 9, 0, 9], 4, True)
    g.cut(aside(brim, -.6), lambda x, y: high(x, y) + 1.2, side, 1, 3, folds=[((0, -23), (0, -8))])


def head(g):
    g.cut(disc(0, 98, 34, 40), dome(0, 98, 34, 2, 4.4), INK, 1.4, 3, grain=8)


@draw('boat_sign_girls')
def girls_sign(p: Prop):
    """The girls' door: a girl with two buns in a coral paper boat."""
    g = door_sign(p, CORAL)
    for x in (-43, 43):
        g.cut(disc(x, 92, 14, 24), dome(x, 92, 14, 1.4, 2.6), INK, 1, 3, grain=5)
    head(g)
    g.cut(soft([(-60, -40), (60, -40), (16, 60), (-16, 60)], [2, 2, 7, 7], 4, True), lambda x, y: 1.8 + 2.4 * (1 - (x / (16.5 + (60 - y) * .44)) ** 2), INK, 1.2, 3, grain=9)
    hull(g, CORAL, '#B94A3A')


@draw('boat_sign_boys')
def boys_sign(p: Prop):
    """The boys' door: a boy in a blue paper boat."""
    g = door_sign(p, BLUE)
    head(g)
    g.cut(soft([(-42, -40), (42, -40), (42, 58), (-42, 58)], [2, 2, 18, 18], 6, True), lambda x, y: 1.8 + 2.4 * (1 - (x / 42.5) ** 2), INK, 1.2, 3, grain=9)
    hull(g, BLUE, '#2F5583')


@draw('boat_sign_reading')
def reading_sign(p: Prop):
    """The reading room's door: an open book in a yellow paper boat. Its pages swell towards the middle, as they do in a book that is read a lot."""
    g = door_sign(p, YELLOW)

    def bow(x):
        """How far a page rises there: it leaves the seam steeply and sinks slowly towards its edge. 1 at the most."""
        t = min(1, abs(x) / 105)
        return 2.6 * t ** .5 * (1 - t)

    def leaf(half, low, top, out, n=14):
        """One side of the open book. Its foot and its head follow the same bow. The two sides overlap a little at the seam."""
        foot = [(half * x, 25 * x / 105 + 5 * bow(x)) for x in (out * k / n if k else -.4 for k in range(n + 1))]
        line = [(x, y + low) for x, y in foot] + [(x, y + top) for x, y in foot[::-1]]
        return soft(line, [3.6 if abs(x) > out - 1 else 0 for x, _ in line], 4, True)
    for half, paint in ((-1, BUTTER), (1, YELLOW)):
        g.cut(leaf(half, -15, 111, 113), 1.6, INK, .8)
        for k in (2, 1):                                            # two of the sheets below, seen at the edges
            g.cut(leaf(half, -10 - k * .6, 105 - k * .4, 105 + k * 1.6), lambda x, y, k=k: 3.4 - k * .7 + 2.6 * bow(x), PAPER, .3, grain=9)
        g.cut(leaf(half, -10, 105, 105), lambda x, y: 3.4 + 2.6 * bow(x), paint, .6, grain=9)
        for y in (25, 50, 75):
            line = [(half * x, y - 4.3 + 25 * x / 105 + 5 * bow(x)) for x in (18 + 70 * k / 8 for k in range(9))]
            Ground(p, lambda x, y: 14.4 + 2.6 * bow(x)).line(line, 7, .8, INK, shape='bead')
    hull(g, YELLOW, '#C08F22')


@draw('boat_sign_kitchen')
def kitchen_sign(p: Prop):
    """The kitchen's door: a fork and a spoon in a green paper boat."""
    g = door_sign(p, GREEN)
    right = [(7, -40), (5.4, 10), (5, 43), (23, 60), (23, 130), (15, 130), (15, 82), (4, 82), (4, 130)]
    fork = soft([(x - 45, y) for x, y in right + [(-x, y) for x, y in right[::-1]]], [0, 40, 16, 13, 3.9, 3.9, 5.4, 5.4, 3.9, 3.9, 5.4, 5.4, 3.9, 3.9, 13, 16, 40, 0], 5, True)
    g.cut(fork, 3, INK, 1.3, 3)
    bowl = [(45 + 24 * cos(a), 92 + 36 * sin(a)) for a in (radians(-58 + 296 * k / 30) for k in range(31))]
    neck = [Vector((x + 45, y)) for x, y in ((7, -40), (5.4, 10), (5, 40), (6.6, 50))]
    line = curve(neck + [Vector(q) for q in bowl[:2]], 4)[:-5] + [Vector(q) for q in bowl]
    line += [Vector((90 - q.x, q.y)) for q in curve(neck + [Vector(q) for q in bowl[:2]], 4)[:-5][::-1]]
    g.cut(line, lambda x, y: 3.4 - 2.6 * max(0, 1 - ((x - 45) / 18) ** 2 - ((y - 92) / 30) ** 2), INK, 1.3, 3, grain=6)
    hull(g, GREEN, '#477C44')


# ---------- paper ----------

def spaced(a, b, near, fine, coarse, ends):
    """Places from a to b: `fine` apart within `near` = (at a, at b) of the ends, and `coarse` apart between. ends: how near the first one is."""
    out = [a]
    for start, stop, step in ((a, a + ends, ends), (a + ends, a + near[0], fine), (a + near[0], b - near[1], coarse), (b - near[1], b - ends, fine), (b - ends, b, ends)):
        n = max(1, round((stop - start) / step)) if stop - start > .5 else 0
        out += [start + (stop - start) * k / n for k in range(1, n + 1)]
    return out


def curling(box, left, right, belly=1.0, reach=50):
    """How far a sheet stands off its wall: it is held along its top, bulges a little below that, and its two free corners curl up by
    left and right."""
    x0, y0, x1, y1 = box

    def lift(x, y):
        out = belly * sin(pi * min(1, max(0, (x - x0) / (x1 - x0)))) * (1 - .7 * (y - y0) / (y1 - y0))
        return out + sum(rise * max(0, 1 - (aside_ + y - y0) / 1.414 / reach) ** 3 for aside_, rise in ((x - x0, left), (x1 - x, right)))
    return lift


def two_sided(p, grid, thick, front, back, low=-9):
    """A thin sheet over rows of points, `thick` along z. Both sides are cut along the same diagonals, or the back would show through a bend.
    low: where the sheet is not higher than that, it lies on something. Nobody sees its back there, so it has none."""
    bm = bmesh.new()
    face, rear = ([[bm.verts.new((x, y, z - low)) for x, y, z in row] for row in grid] for low in (0, thick))
    high, wide = len(grid), len(grid[0])
    for i in range(1, high):
        for j in range(1, wide):
            bm.faces.new((face[i - 1][j - 1], face[i - 1][j], face[i][j], face[i][j - 1]))
            corners = rear[i - 1][j - 1], rear[i][j - 1], rear[i][j], rear[i - 1][j]
            if max(v.co.z for v in corners) > low:
                bm.faces.new(corners).material_index = 1
    rim = [(0, j) for j in range(wide)] + [(i, wide - 1) for i in range(1, high)] + [(high - 1, j) for j in range(wide - 2, -1, -1)] + [(i, 0) for i in range(high - 2, 0, -1)]
    for (a, b), (c, d) in zip(rim, rim[1:] + rim[:1]):
        bm.faces.new((face[a][b], rear[a][b], rear[c][d], face[c][d])).material_index = 1
    p.add(bm, faces=lambda f: back if f.material_index else front)


def paper(p, box, lift, front, back, thick=.9, near=(66, 66), fine=7.5, coarse=26, low=-9):
    """A sheet of paper with soft corners. Answers the ground on its front. lift: how far each place stands off the wall. near: how far in from
    its sides and from its foot it bends more, so its net is finer there. low: see two_sided()."""
    x0, y0, x1, y1 = box
    ends = 3.4                                          # the corners are cut this far in, with a little bulge
    xs, ys = spaced(x0, x1, (near[0], near[0]), fine, coarse, ends), spaced(y0, y1, (near[1], ends), fine, coarse, ends)

    def spot(x, y):
        if x in (x0, x1) and y in (y0, y1):
            x, y = x + (1 if x == x0 else -1), y + (1 if y == y0 else -1)
        return x, y, lift(x, y) + thick
    two_sided(p, [[spot(x, y) for x in xs] for y in ys], thick, front, back, low)
    return Ground(p, lambda x, y: lift(x, y) + thick, 30)


def tape(g, box, x, y, angle, long=42, wide=18, paint=TAPE):
    """A strip of tape over the edge of a sheet: it lies on the paper, steps down, and holds on to the wall. The saw of the roll cut its ends."""
    turn, rows, n, m = Matrix.Rotation(radians(angle), 2), [], round(long / 2.6), 8
    x0, y0, x1, y1 = box
    for j in range(m + 1):
        row = []
        for i in range(n + 1):
            saw = {0: -1.2, n: 1.2}.get(i, 0) * (j % 2 * 2 - 1)
            q = turn @ Vector((long * (i / n - .5) + saw, wide * (j / m - .5))) + Vector((x, y))
            on = min(1, max(0, min(q.x - x0, x1 - q.x, q.y - y0, y1 - q.y) / 3 + 1.8))
            on = on * on * (3 - 2 * on)
            row.append((q.x, q.y, (g.at(q.x, q.y) + .4) * on - .7 * (1 - on)))
        rows.append(row)
    two_sided(g.p, rows, .35, paint, paint)


def tack(g, x, y, r, paint):
    """A drawing pin with a domed head, pressed home."""
    g.p.turn((x, y, g.at(x, y)), soft([(r * .7, -.2), (r, .5), (r, 1.2), (r * .55, r * .42), (0, r * .46)], [0, .4, .5, r * .4, 0], 4), paint)


@draw('notice_wash')
def wash_notice(p: Prop):
    """Wash, rinse, dry: letters and drops cut out of coloured paper and glued on a sheet. Two strips of tape hold it, and its free corners curl."""
    p.stand(turn=FRONT)
    box = (3, 0, 297, 297)
    g = paper(p, box, curling(box, 3.4, 6), PAPER, PAPER)
    for word, y in (('WASH', 236), ('RINSE', 183.8), ('DRY', 131.6)):
        g.words(word, 150, y, 36, INK)
    for x, y, r, paint in ((85, 55, 22, TEAL), (150, 75, 30, BLUE), (212, 55, 22, TEAL)):
        top = g.drop(x, y, r, r * 1.55, 1, paint, 2.2)
        top.line([(x - r * .62 * cos(a), y + r * .62 * sin(a)) for a in (radians(v) for v in (4, 18, 32, 46))], r * .17, .4, PAPER, shape='bead')
    for x, angle in ((17, 45), (283, -42)):
        tape(g, box, x, 282, angle)


@draw('notice_cleaning')
def cleaning_notice(p: Prop):
    """The caretaker's yellow sheet, hung up in a hurry with two crooked strips of tape: a pail, a broom and two drops."""
    p.stand(turn=FRONT)
    box = (0, 0, 340, 336)
    g = paper(p, box, curling(box, 5, 6.4, 1.4), BUTTER, PAPER)
    for word, y in (('WET FLOOR', 274), ('BACK SOON', 220)):
        g.words(word, 170, y, 36, INK)

    def round_(edge, rise):
        return lambda x, y: edge + rise * max(0, 1 - ((x - 165) / 76) ** 2)

    def sag(x0, x1, y, deep, n=8):
        """A line across the pail. It sinks towards its middle, because the pail is round."""
        return [(x0 + (x1 - x0) * k / n, y - deep * sin(pi * k / n)) for k in range(n + 1)]
    g.line(curve([(98, 121), (118, 163), (165, 180), (212, 163), (232, 121)], 7), 7, 1.4, INK, shape='bead')
    g.cut(soft(sag(114, 216, 42, 4) + [(235, 122), (95, 122)], [7] + [0] * 7 + [7, 3, 3], 4, True), round_(1.2, 3), BLUE, .8, 3, 14)
    g.cut(soft(sag(92, 238, 112, 5) + sag(91, 239, 126, 0)[::-1], [4] + [0] * 7 + [4, 4] + [0] * 7 + [4], 4, True), round_(2.2, 3), BLUE, 1, 3, 14)
    for x in (100, 230):
        g.cut(disc(x, 118, 5, 18), dome(x, 118, 5, 3.4, 1), INK, .5, grain=3)
    g.line([(255, 40), (300, 190)], 10, 2.4, OAK, shape='bead')
    broom = [(250, 72), (225, 31), (233, 28), (241, 32), (249, 28), (257, 32), (265, 28), (273, 32), (285, 29), (270, 72)]
    g.cut(soft(broom, [4, 3, 2, 2, 2, 2, 2, 2, 3, 4], 3, True), 2.8, TEAL, .7, 3)
    for a, b in ((253.5, 240), (257.5, 249), (262, 261), (266.5, 273)):
        g.line([(a, 66), (b, 36)], 2.2, 3.3, TEAL, shape='thin')
    for x, y, r in ((55, 60, 14), (70, 120, 10)):
        g.drop(x, y, r, r * 1.55, 1, TEAL, 2)
    for x, angle in ((50, 83), (279, 96)):
        tape(g, box, x, 329, angle, 28, 23)


@draw('notice_lost')
def lost_notice(p: Prop):
    """The sheet over the lost property box. Four pins held it once. One of them is lost, and only its hole is left."""
    p.stand(turn=FRONT)
    box = (0, 0, 400, 340)
    g = paper(p, box, curling(box, 0, 7, 1.2, 58), BUTTER, PAPER)
    for word, y in (('LOST IT?', 270), ('TRY THE', 212), ('BLUE BOX', 154)):
        g.words(word, 200, y, 40, INK)
    g.cut(soft([(170, 125), (170, 85), (135, 85), (200, 30), (265, 85), (230, 85), (230, 125)], [6, 3, 8, 9, 8, 3, 6], 7, True),
          lambda x, y: 1.5 + 1.8 * (1 - (abs(x - 200) / 66) ** 2), BLUE, .9, 3, 12)
    for x, y in ((18, 322), (382, 322), (18, 18)):
        tack(g, x, y, 7, BLUE)
    g.cut(disc(380, 20, 1.5, 10), .1, INK, .05, 1)


# ---------- posters ----------

@draw('poster_tap')
def tap_poster(p: Prop):
    """Is the tap off? A round smiling drop over layers of cut paper water. Tape holds three corners. The fourth came loose in the damp."""
    sky, deep, coral = '#CDE7EC', '#417B85', '#B94A3A'
    p.stand(turn=FRONT)
    box = (3, 0, 457, 617)
    g = paper(p, box, curling(box, 0, 10, 1.4, 70), sky, PAPER, near=(90, 100), fine=9, coarse=32)

    def water(y, high, freq, start, thick, paint):
        top = [(x, y + high * sin(freq * x + start)) for x in (3.8 + 452.4 * k / 40 for k in range(41))]
        return g.cut([(3.8, .8), *[(3.8 + 452.4 * k / 12, .8) for k in range(1, 12)], (456.2, .8), *top[::-1]], thick, paint, .5, grain=14)
    water(105, 10, .034, 0, 1.2, TEAL)
    sea = water(55, 8, .030, 2, 2.4, deep)
    face = g.drop(270, 285, 110, 190, 2.2, BLUE, 6.5, 1.2, line=6)
    face.cut(disc(205, 315, (13, 30), 28), dome(205, 315, (13, 30), .5, .8), sky, .4, grain=6)
    for x in (250, 312):
        eye = face.cut(disc(x, 305, (14, 19), 28), dome(x, 305, (14, 19), .7, 1.8), PAPER, .6, grain=5)
        pupil = eye.cut(disc(x + 4, 302, (7, 10), 20), dome(x + 4, 302, (7, 10), .4, .8), INK, .3, grain=3)
        pupil.cut(disc(x + 1.6, 306.5, 2.2, 10), .3, PAPER, .15, 1)
    face.line(curve([(250, 258), (264, 244.5), (281, 239.5), (298, 244.5), (312, 260)], 5), 9, 1.4, PAPER, shape='bead')
    g.boat(120, 88, 170, CORAL, coral, .06, 4, 1.6)
    g.words('TAP OFF?', 230, 530, 50, INK, lift=1.1)
    for ground, x, y, angle in ((g, 17, 602, 45), (g, 443, 602, -47), (sea, 18, 15, -44)):
        tape(ground, box, x, y, angle)


@draw('poster_reading')
def reading_poster(p: Prop):
    """One more page: a paper boat sails out of an open book into the night. The book's pages swell, and the boat stands in front of them on pads."""
    night, shade, line, moon = '#2F5583', '#DCEBE6', '#8DBDBE', BUTTER
    p.stand(turn=FRONT)
    box, pins = (0, 0, 620, 860), [(20, 20), (600, 20), (20, 840), (600, 840)]
    g = paper(p, box, lambda x, y: 2.6 * (1 - exp(-min((x - a) ** 2 + (y - b) ** 2 for a, b in pins) / 5200)), night, PAPER, near=(120, 120), fine=12, coarse=40)

    # The moon: a disc with a smaller one taken out of it. Its tips are where the two circles meet.
    a, b, r, q = Vector((455, 665)), Vector((425, 685)), 80, 66
    way, far = (b - a).normalized(), (b - a).length
    along = (far * far + r * r - q * q) / 2 / far
    side = Vector((-way.y, way.x)) * (r * r - along * along) ** .5
    one, two = (a + way * along + side * k for k in (1, -1))
    outer, inner = [], []
    for middle, radius, out, start, stop in ((a, r, outer, one, two), (b, q, inner, two, one)):
        f0, f1 = (atan2(v.y - middle.y, v.x - middle.x) for v in (start, stop))
        f1 += tau * (f1 < f0) if radius == r else -tau * (f1 > f0)
        out += [middle + Vector((cos(f0 + (f1 - f0) * k / 30), sin(f0 + (f1 - f0) * k / 30))) * radius for k in range(31)]
    crescent = soft(outer[:-1] + inner[:-1], [2.5 if i in (0, 30) else 0 for i in range(60)], 3, True)
    g.cut(crescent, lambda x, y: 1.4 + 3.4 * sin(pi / 2 * min(1, max(0, min(r - (Vector((x, y)) - a).length, (Vector((x, y)) - b).length - q)) / 24)), moon, 1, 3, 8)
    for x, y, size in ((100, 780, 6), (200, 640, 5), (300, 740, 7), (160, 500, 5), (520, 520, 6), (380, 580, 4), (70, 600, 4)):
        if size > 4:
            points = [(x + k * cos(f), y + k * sin(f)) for i in range(10) for k, f in ((size * (1.75 if i % 2 == 0 else .85), pi / 2 + size * .07 + pi / 5 * i),)]
            g.cut(soft(points, [size * .5, size * .3] * 5, 3, True), dome(x, y, size * 1.8, .8, 1.2), PAPER, .3, grain=4)
        else:
            g.cut(disc(x, y, size, 14), dome(x, y, size, .7, .7), PAPER, .3, grain=3)

    def rise(x):
        t = min(1, abs(x - 310) / 270)
        return 5 * (sin(pi * t ** .62) * .85 + .15 * (1 - t))
    for half, paint in ((-1, shade), (1, PAPER)):
        for k in (3, 2, 1, 0):                         # the page itself, and the edges of three more below it
            out = 270 + 3.4 * k
            head = [(310 + half * out * t, 130 + 55 * sin(pi * t) + 10 * t - k * .6) for t in (i / 24 if i else -.0015 for i in range(25))]        # the halves overlap at the seam
            foot = [(310 + half * out * t, 35 + 10 * t - 2.8 * k) for t in (1, .8, .6, .4, .2, -.0015)]
            g.cut(soft(head + foot, [0] * 24 + [4, 4] + [0] * 5, 3, True), lambda x, y, k=k: 3.6 - .9 * k + rise(x), (paint, line)[k % 2], .4, 2, 16)
        page = Ground(p, lambda x, y: g.at(x, y) + 3.6 + rise(x), 10)
        for k in range(3):
            stop = .82 - .06 * k
            row = [(310 + half * 270 * t, 108 - 24 * k + (55 - 12 * k) * sin(pi * t)) for t in (.10 + (stop - .10) * i / 14 for i in range(15))]
            page.line(row, 5, .5, line)
    boat = Ground(p, lambda x, y: g.at(310, 200) + 9.4)
    boat.boat(310, 150, 300, CORAL, '#B94A3A', .04, 4, 1.8, under=9.6, pad=night)
    g.words('ONE MORE PAGE', 310, 795, 30, PAPER, .18)
    for x, y in pins:
        tack(g, x, y, 8, BRASS)


# ---------- boards ----------

def rail(p, a, b, section, paint, ends=(1, 1), gap=.6, r=6):
    """A length of moulding along the outside of a frame, from corner a to corner b, with the opening on its left. Each is a piece of its own,
    so the grain turns at the joint. section: it cut across, (how far in, how high) points all the way around. ends: 1 is mitred, 0 is sawn
    off straight. gap: how far the edges of a joint are eased. r: how round the corners of the frame are sanded."""
    a, b = Vector(a), Vector(b)
    run, wide, full = (b - a).normalized(), max(u for u, _ in section), []
    into = Vector((-run.y, run.x))
    for one, two in zip(section, section[1:] + section[:1]):
        one, two = Vector(one), Vector(two)
        full.append(one)
        if (two - one).length > 4:                  # a point just inside each end keeps a flat run flat up to its soft edge
            full += [one + (two - one).normalized() * .8, two - (two - one).normalized() * .8]
    eased, rings = aside(anticlockwise(full), gap), []
    for at, way, mitre in ((a, 1, ends[0]), (b, -1, ends[1])):
        end = []
        for d in [0, gap, gap + .8, *(r * k / 5 for k in range(1, 6)), r + 1] if mitre else [0, gap, gap + .8]:
            c = max(0, (max(0, 2 * r * r - d * d) ** .5 - d) / 2)
            cut = (r - (r * r - c * c) ** .5) / wide * mitre                 # how far the round corner takes the outside back here
            ring = []
            for u, z in (anticlockwise(full) if d else eased):
                v = u + wide * cut * max(0, 1 - u / min(wide, 4 * r)) ** 2
                ring.append((*(at + run * way * (d + v * mitre) + into * v), z))
            end.append(ring)
        rings += end[::way]
    p.loft(rings, paint)


@draw('menu_board')
def menu_board(p: Prop):
    """The cook's chalkboard: a slate in an oak frame. Its foot is a ledge with a groove, where the chalks for these words and a duster lie."""
    p.stand(turn=FRONT)
    p.box((310, 410, 6), (584, 780, 8), 0, SLATE)
    side = soft([(0, 0), (0, 22), (21, 22), (24, 17.5), (30, 15.5), (30, 0)], [0, 6, 4, 2, 2.6, 0], 4)
    for a, b, ends in (((620, 21), (620, 820), (0, 1)), ((620, 820), (0, 820), (1, 1)), ((0, 820), (0, 21), (1, 0))):
        rail(p, a, b, side, OAK, ends, r=10)
    ledge = soft([(0, 0), (27, 0), (34, 9), (34, 28.5), (29.4, 28.5), (28, 23.5), (11.5, 23.5), (11.5, 25), (0, 25)], [0, 7, 6, 2.4, 2, 2, 1.2, 0, 0], 4, True)
    bm = bmesh.new()
    rings = [[bm.verts.new((*q, z)) for q in aside(ledge, d)] for d, z in ((2.4, 0), (.7, .7), (0, 2.4), (0, 620.6), (.7, 622.3), (2.4, 623))]
    for a, b in zip(rings, rings[1:]):
        for j in range(len(a)):
            bm.faces.new((a[j - 1], a[j], b[j], b[j - 1]))
    for ring, z in ((rings[0], 0), (rings[-1], 623)):
        Ground.lid(bm, ring, lambda x, y, z=z: z, 1e9)
    p.add(bm, (621.5, 0, 0), OAK, Matrix(((0, 0, -1), (0, 1, 0), (1, 0, 0))))

    g = Ground(p, lambda x, y: 10.0)
    g.words('TODAY', 310, 685, 62, YELLOW, .15, .5, 'chalk')
    g.line(ripple(120, 500, 657, 4, 1.5, steps=12), 8, .5, YELLOW, shape='chalk')
    for word, y in (('LEEK SOUP', 555), ('BREAD ROLL', 470), ('PEAR TART', 385), ('MILK', 300)):
        g.words(word, 310, y, 44, PAPER, .14, .5, 'chalk')
    g.boat(310, 85, 260, PAPER, '#DDD3B8', .03, high=.4)
    g.line(ripple(100, 520, 80, 6, 3, steps=14), 9, 1.2, '#8DBDBE', shape='chalk')

    for x, long, r, paint, lean in ((84, 66, 6, PAPER, 1.6), (166, 36, 5.8, YELLOW, -4), (222, 48, 5.9, '#8DBDBE', 2.4)):      # a chalk is a little thinner where it was cast first
        p.turn((x, 23.4 + r, 19.8), soft([(0, 0), (r * .8, 0), (r, 1.4), (r * .9, long - 2), (r * .5, long), (0, long)], [0, 1.4, 2, 2, 1.6, 0], 3), paint, turned(y=90, z=lean), 14)
    p.box((512, 29, 19.8), (84, 11.4, 15), 3.4, ('#5B5F68', 'velvet'))
    p.stack((512, 34.4, 19.8), [(0, 86, 15.6, 3), (7, 86, 15.6, 3), (13, 78, 11, 3)], OAK, 2.4, turned(x=-90))
    for x in (12, 608):
        for y in (150, 660):
            p.screw((x, y, 21.7), 4.2, BRASS, turned(z=x * 3 + y))


def push_pin(p, x, y, z, r, paint, lean=(0, 0)):
    """A push pin: a collar, a waist and a head. It leans a little, as a thumb left it."""
    line = soft([(r * .9, -.5), (r * .9, r * .3), (r * .5, r * .55), (r * .48, r * 1.2), (r, r * 1.62), (r, r * 2), (0, r * 2.12)], [0, r * .14, r * .16, r * .3, r * .16, r * .24, 0], 2)
    p.turn((x, y, z), line, paint, turned(x=lean[0], y=lean[1]), 13)


# What hangs on the big board: where the lower left corner of each sheet is, how far it hangs askew, its size and colour, its pin, how high
# its corners curl (lower left, lower right, the two upper ones), its words, how tall they are and how far below its upper edge they begin.
NOTICES = [
    ((-1100, 470), .03, (260, 340), PAPER, YELLOW, (4, 9, 3), ('WET DAY?', 'PLAY IN HERE'), 24, 50),
    ((-1060, 100), -.04, (260, 300), BUTTER, CORAL, (8, 3, 4), ('WATER ME',), 28, 50),
    ((-720, 330), -.02, (460, 400), '#CDE7EC', BLUE, (5, 10, 5), ('BOAT RACE', 'BRING PAPER'), 42, 50),
    ((-640, 60), .03, (300, 200), PAPER, YELLOW, (3, 7, 3), ('CLUBS',), 32, 35),
    ((-170, 400), .01, (420, 340), PAPER, CORAL, (7, 4, 5), ('THIS WEEK',), 26, 34),
    ((-120, 70), -.03, (260, 280), '#E4E6DC', TEAL, (3, 9, 3), ('SING',), 36, 50),
    ((360, 100), .035, (230, 320), PAPER, BLUE, (8, 5, 2), ('FOUND',), 34, 50),
    ((360, 500), -.03, (240, 340), PAPER, YELLOW, (5, 8, 4), ('WALK IN', 'RUN OUT'), 28, 50),
    ((680, 120), .015, (440, 740), PAPER, CORAL, (9, 6, 5), ('BOATS WE', 'FOLDED'), 36, 45),
]


@draw('notice_board')
def notice_board(p: Prop):
    """The long cork board of the corridor in its oak frame. Nine sheets hang on it, each on one push pin, so they hang a little askew and their
    corners curl. A few spare pins wait in the cork."""
    p.stand(turn=FRONT)
    p.box((0, 475, 7), (2350, 900, 14), 0, '#C98F5A')
    side = soft([(0, 0), (0, 26), (21, 26), (24.5, 20), (30, 18), (30, 0)], [0, 8, 5, 2.4, 3, 0], 4)
    corners = [(-1200, 0), (1200, 0), (1200, 950), (-1200, 950)]
    for a, b in zip(corners, corners[1:] + corners[:1]):
        rail(p, a, b, side, OAK, r=12)
    for x in (-1140, 0, 1140):
        for y in (12, 938):
            p.screw((x, y, 25.7), 4.6, BRASS, turned(z=x * .7 + y))
    for x, y, paint, lean in ((250, 118, TEAL, (6, 9)), (286, 152, CORAL, (-8, -4)), (243, 186, YELLOW, (4, -9))):
        push_pin(p, x, y, 13.6, 8, paint, lean)

    for number, ((x, y), askew, (wide, high), ground, pin, (left, right, top), words, size, first) in enumerate(NOTICES):
        p.stand((x, -14.2, y), FRONT @ turned(z=degrees(askew)))
        lower = curling((0, 0, wide, high), left, right, 0, 70)

        def lift(u, v):
            """The pin presses the sheet to the cork. Its upper corners lean out."""
            return lower(u, v) + top * (abs(u / wide - .5) * 2) ** 2 * max(0, 1 - (high - v) / 130) ** 2
        g = paper(p, (0, 0, wide, high), lift, ground, PAPER, .8, (66, 66), 12.6, 50, .5)
        for k, word in enumerate(words):
            g.words(word, wide / 2, high - first - size - 1.65 * size * k, size, INK, .16, .5, 'thin', .9)
        PICTURES[number](g)
        push_pin(p, wide / 2, high - 16, g.at(wide / 2, high - 16) - .2, 8.6, pin, (-(number * 5 % 7) * 2, (number * 3 % 5 - 2) * 4))


def rain_picture(g):
    puffs, middle, line = [(Vector((85, 115)), 40), (Vector((130, 130)), 48), (Vector((175, 113)), 38), (Vector((130, 100)), 24)], Vector((130, 104)), []
    for k in range(84):                                 # how far the cloud goes that way: to the far side of its farthest puff
        way, far = Vector((cos(tau * k / 84), sin(tau * k / 84))), 0
        for at, r in puffs:
            along = (at - middle).dot(way)
            deep = r * r - (at - middle).length_squared + along * along
            far = max(far, along + deep ** .5) if deep > 0 else far
        q = middle + way * far
        line.append((q.x, max(q.y, 77 + .02 * abs(q.x - 130))))
    g.cut(line, lambda x, y: 1.2 + 3.4 * max(0, *(1 - (Vector((x, y)) - at).length_squared / r / r for at, r in puffs[:3])), TEAL, .6, 3, 9)
    for x in (90, 115, 140, 165, 190):
        g.line([(x - 1, 66), (x - 12, 40)], 8, 1.2, BLUE, shape='bead')


def plant_picture(g):
    g.line(curve([(125, 84), (123, 108), (126, 130), (125, 150)], 4), 8, 1.4, GREEN, shape='bead')
    for leaf, rib, paint in (([(124, 124), (150, 166), (192, 167), (166, 127)], [(134, 132), (158, 146), (178, 159)], GREEN),
                             ([(126, 109), (88, 107), (62, 142), (101, 148)], [(116, 116), (96, 126), (76, 137)], '#477C44')):
        top = g.cut(soft(leaf, [3, 24, 3, 24], 6, True), 1.8, paint, .6)
        top.line(curve(rib, 4), 3, .6, paint, shape='bead')
    g.cut(soft([(85, 30), (165, 30), (174, 80), (76, 80)], [8, 8, 2, 2], 4, True), lambda x, y: 1.6 + 1.6 * (1 - ((x - 125) / 52) ** 2), CORAL, .7, 3, 14)
    g.cut(soft([(73, 70), (177, 70), (177, 86), (73, 86)], 4, 3, True), lambda x, y: 2.6 + 1.6 * (1 - ((x - 125) / 54) ** 2), CORAL, .8, 3, 14)


def race_picture(g):
    g.boat(160, 75, 200, CORAL, '#B94A3A', .06, 3, 1.1)
    g.boat(330, 60, 150, YELLOW, '#C08F22', -.05, 3, 1.1)
    g.line(ripple(30, 430, 56, 5, 3), 10, 2.6, TEAL, shape='bead')


def clubs_picture(g):
    for y, stop, paint in ((95, 250, CORAL), (65, 210, TEAL), (35, 170, YELLOW)):
        g.line([(50, y), (stop, y)], 12, 1.4, paint, shape='bead')


def week_picture(g):
    days = ((TEAL, YELLOW, CORAL, GREEN), (YELLOW, GREEN, TEAL, BLUE), (CORAL, TEAL, YELLOW, YELLOW), (GREEN, BLUE, TEAL, CORAL), (TEAL, CORAL, GREEN, ORANGE))
    for d, (letter, cells) in enumerate(zip('MTWTF', days)):
        x = 35 + 70 * d
        g.words(letter, x + 31, 232, 22, INK, .16, .5, 'thin', 0)
        for k, paint in enumerate(cells):
            g.cut(soft([(x, 30 + 48 * k), (x + 62, 30 + 48 * k), (x + 62, 72 + 48 * k), (x, 72 + 48 * k)], 6, 2, True), .9, paint, .4, 1)


def song_picture(g):
    for x in (60, 155):
        for y, u in ((55, x - 10), (68, x + 35)):
            tilt = Matrix.Rotation(.35, 2)
            g.cut([tilt @ Vector((14.5 * cos(a), 10.5 * sin(a))) + Vector((u + .5, y)) for a in (tau * k / 22 for k in range(22))], 1.6, INK, .8, 3)
        for foot, head in (((x, 56), (x, 139)), ((x + 45, 69), (x + 45, 151))):
            g.line([foot, head], 6.4, 1.3, INK)
        g.cut(soft([(x - 3.2, 130), (x + 48.2, 142), (x + 48.2, 157), (x - 3.2, 145)], 1.5, 2, True), 1.5, INK, .5)


def mitten_picture(g):
    line = soft([(70, 52), (150, 52), (152, 72), (180, 84), (188, 122), (164, 134), (150, 112), (150, 166), (70, 166)], [8, 8, 8, 16, 16, 12, 3, 38, 38], 6, True)
    g.cut(line, lambda x, y: 1.4 + 2 * max(0, 1 - ((x - 112) / 78) ** 2 - ((y - 105) / 75) ** 2), BLUE, .8, 3, 14)
    g.cut(soft([(62, 30), (158, 30), (158, 62), (62, 62)], 8, 4, True), 2.8, YELLOW, .9, 3)
    for x in range(74, 154, 12):
        g.line([(x, 37), (x, 55)], 5, 3.5, YELLOW, shape='bead')


def face_picture(g):
    face = g.cut(disc(120, 110, 62, 44), dome(120, 110, 62, 1.2, 3), YELLOW, .8, 3, 14)
    for x in (98, 142):
        face.cut(disc(x, 122, (7, 9), 18), dome(x, 122, (7, 9), .5, .8), INK, .4, grain=4)
    face.line(curve([(90, 98), (103, 85), (120, 80), (137, 85), (150, 98)], 5), 8, 1, INK, shape='bead')


def tally_picture(g):
    colours = ((CORAL, '#B94A3A'), (BLUE, '#2F5583'), (YELLOW, '#C08F22'), (GREEN, '#477C44'))
    for row, many in enumerate((5, 5, 5, 3, 2)):
        for i in range(many):
            g.boat(75 + 72 * i, 60 + 98 * row, 55, *colours[(i + row) % 4], tilt=((i * 3 + row * 2) % 5 - 2) * .03, high=.8, small=True)


PICTURES = [rain_picture, plant_picture, race_picture, clubs_picture, week_picture, song_picture, mitten_picture, face_picture, tally_picture]
