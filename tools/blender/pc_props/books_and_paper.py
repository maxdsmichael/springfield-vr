"""Books, paper and pencils, as they stand on the shelves and lie on the tables of a school and an office."""
import random
from math import atan2, cos, pi, radians, sin, sqrt, tau

import bmesh
from mathutils import Matrix, Vector

from . import draw
from .kit import Prop, Y, curve, oblong, soft, turned

TEAL, YELLOW, CORAL, BLUE, GREEN, PLUM, SAND = '#4F8C94', '#E8B23A', '#E06754', '#3F6FA8', '#5E9E5A', '#8C5A86', '#D9C7A2'
CREAM, INK = '#FBF6E8', '#2B2926'
CHROME = ('#C9CDD2', 'chrome')
FRONT = turned(x=90)                                                # what is drawn flat stands up and looks at -y
UPRIGHT = Matrix(((0, 0, 1), (1, 0, 0), (0, 1, 0)))                 # a book that lies on its back stands on its foot, its spine to -y
EASE = ((1, 0), (.34, .34), (0, 1))                                 # a round edge in two steps: how far inside, how deep


# ---------- skins, thin layers and letters ----------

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


def level(line, d, z):
    """A ring for skin(): the outline, d inside itself, at the height z."""
    return [(*q, z) for q in aside(line, d)]


def skin(p, rows, paint, lids=(0, 1), ring=True):
    """A skin over rows of points: rings that run anticlockwise and go up, or lines from left to right. Points that meet become one.
    lids: what closes the first and the last ring. 0 nothing, 1 one face, 2 a strip across, for the section of a bent board.
    paint: one, or a list with one for each band, or a function of a face."""
    bm = bmesh.new()
    grid = [[bm.verts.new(q) for q in row] for row in rows]
    for k, (a, b) in enumerate(zip(grid, grid[1:])):
        for j in range(0 if ring else 1, len(a)):
            bm.faces.new((a[j - 1], a[j], b[j], b[j - 1])).material_index = k
    for lid, row, k in zip(lids, (grid[0][::-1], grid[-1]), (0, len(grid) - 2)):
        across = [(row[j - 1], row[j], row[-1 - j], row[-j]) for j in range(1, len(row) // 2)]
        for face in [row] if lid == 1 else across if lid else ():
            bm.faces.new(face).material_index = k
    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=.004)
    p.add(bm, paint=paint, faces=paint if callable(paint) else (lambda f: paint[f.material_index]) if isinstance(paint, list) else None)


def raised(p, line, high, e, paint, base=0.0, steps=3):
    """A layer on the plane z 0, `high` thick, whose edge stands up to `base` and then swells over the width e. It has no back."""
    rows = [(0, -.3)] + [(e * (1 - cos(a)), base + (high - base) * sin(a)) for a in (pi / 2 * i / steps for i in range(steps + 1)) if a or base]
    skin(p, [level(line, d, z) for d, z in rows + [(e + .8, high)] * (steps > 1)], paint)


def stroke(p, path, wide, high, paint, whole=False):
    """A line of thick ink with round ends on the plane z 0. whole: its end meets its start."""
    path = [Vector(q) for q in path]
    w, e = wide / 2, min(.35, high * .6)

    def beside(d):
        q = aside(path, d, whole)
        if whole:
            return q
        start, end = ([c + (a - c) * cos(f) + (c - b).normalized() * abs(d) * sin(f) for f in (pi / 6, pi / 3, pi / 2)]
                      for a, b, c in ((q[0], path[1], path[0]), (q[-1], path[-2], path[-1])))
        return start[::-1] + q + end
    skin(p, [[(*q, z) for q in beside(d)] for d, z in ((-w, -.2), (-w, high - e), (e - w, high), (w - e, high), (w, high - e), (w, -.2))], paint, (0, 0), whole)


# Our own capitals in a cell 4 wide and 6 high: the corners of each stroke, how round they are, and True if its end meets its start.
# A pointed corner goes a little too far, because its round tip is shorter. Then all letters look equally high.
LETTERS = {
    'A': [([(0, 0), (2, 6.3), (4, 0)], .12), ([(.8, 1.9), (3.2, 1.9)], 0)],
    'B': [([(0, 0), (0, 6)], 0), ([(0, 6), (3.5, 6), (3.5, 3.1), (0, 3.1)], 1.4), ([(0, 3.1), (4, 3.1), (4, 0), (0, 0)], 1.5)],
    'E': [([(3.7, 6), (0, 6), (0, 0), (3.7, 0)], .5), ([(0, 3.1), (3.1, 3.1)], 0)],
    'H': [([(0, 0), (0, 6)], 0), ([(4, 0), (4, 6)], 0), ([(0, 3), (4, 3)], 0)],
    'I': [([(2, 0), (2, 6)], 0)],
    'K': [([(0, 0), (0, 6)], 0), ([(3.8, 6), (.2, 2.6)], 0), ([(1.5, 3.8), (4, 0)], 0)],
    'L': [([(0, 6), (0, 0), (3.6, 0)], .5)],
    'M': [([(-.2, 0), (.2, 6.3), (2, 1.7), (3.8, 6.3), (4.2, 0)], .12)],
    'N': [([(0, 0), (0, 6.3), (4, -.3), (4, 6)], .12)],
    'O': [([(0, 0), (4, 0), (4, 6), (0, 6)], 1.95, True)],
    'P': [([(0, 0), (0, 6)], 0), ([(0, 6), (3.8, 6), (3.8, 2.6), (0, 2.6)], 1.6)],
    'R': [([(0, 0), (0, 6)], 0), ([(0, 6), (3.8, 6), (3.8, 2.7), (0, 2.7)], 1.6), ([(1.9, 2.7), (4, 0)], 0)],
    'S': [([(3.8, 5), (3.8, 6), (.1, 6), (.1, 3.1), (4, 3.1), (4, 0), (0, 0), (0, 1)], 1.45)],
    'T': [([(0, 6), (4, 6)], 0), ([(2, 6), (2, 0)], 0)],
    'V': [([(0, 6), (2, -.3), (4, 6)], .12)],
    'W': [([(-.3, 6), (.9, -.3), (2, 4.3), (3.1, -.3), (4.3, 6)], .12)],
}


def words(p, text, x, y, high, paint, wide=.19, lift=.6):
    """A line of words around x that stands on y, each letter cut out by hand, so none stands quite straight."""
    u, at, spots = high / 6, 0, []
    for ch in text:
        spots.append((ch, at - (1.4 if ch == 'I' else 0)))
        at += 2.6 if ch == ' ' else 2.8 if ch == 'I' else 5.6
    for k, (ch, left) in enumerate(spots):
        lean = Matrix.Rotation(radians((k * 7 % 5 - 2) * .8), 2)
        for i, (line, r, *whole) in enumerate(LETTERS.get(ch, ())):
            put = [lean @ (Vector(q) - Vector((2, 3))) + Vector((left - at / 2 + 2.8, 3)) for q in soft(line, r, 5, bool(whole))]
            stroke(p, [(x + q.x * u, y + q.y * u) for q in put], high * wide, lift + .05 * i, paint, bool(whole))     # one stroke lies on the other


def drop(p, x, y, r, high, paint):
    """A raindrop: a ball of radius r around x, y with a soft point."""
    ball = [(x + r * cos(a), y + r * sin(a)) for a in (radians(v) for v in range(150, 391, 10))]
    raised(p, soft(ball + [(x, y + r * 1.85)], [0] * 25 + [r * .3], 4, True), high, r * .4, paint)


# ---------- books ----------

def bend(half, deep, n):
    """The round back of a book, seen from its foot: (how far from the outermost point, how high, which way it looks), from its lower
    shoulder to the upper one, with the same turn at every point."""
    out = []
    for i in range(n + 1):
        looks = radians(-90 + 180 * i / n)
        a = atan2(half * sin(looks), deep * cos(looks))
        out.append((deep * (1 - cos(a)), half * sin(a), looks))
    return out


def book(p, at, size, cover, trim, turn=turned(), near=True):
    """A hard cover folded round its pages: two boards, a groove along each hinge, a round spine, and a small roll of cloth where the
    pages are sewn. It lies on its back with its spine at x 0 and its foot at y 0. size: how deep, how tall and how thick it is.
    near: it comes in the hand, so it has round corners and finer edges. Answers how to wrap something around the spine."""
    d, h, t = size
    p.stand(at, turn)
    k, b, s = t / 2, 2.4 + t / 32, min(t * .22, 8)
    corner, e, r = 5 * near, min(1.1, b * .4), .9
    ease = EASE if near else EASE[::2]
    back, lining = (bend(half, deep, 12 if near else 5) for half, deep in ((k - .9, s), (k - b - 1.8, s * .8)))

    def section(end):
        """The cover seen from its foot: its outside from the upper board round to the lower one, and back along its inside."""
        half = [(end - a * e, c * e, b - c * e) for a, c in ease[::-1]] + [(end - e - 1.8, 0, b), (s + 10, 0, b)] * near
        half += [(s + 8, 0, b), (s + 5.6, 2.3, b + 2), (s + 3.4, 2.3, b + 2.2), (s + 1.6, 1, b + 1.8)]
        outside = [(x, z) for x, z, _ in half] + [(x, k + z) for x, z, _ in back] + [(x, t - z) for x, z, _ in half[::-1]]
        inside = [(x, z) for x, _, z in half] + [(x + 2.2, k + z) for x, z, _ in lining] + [(x, t - z) for x, _, z in half[::-1]]
        return outside[::-1] + inside

    def end(y):
        return d - corner + sqrt(corner ** 2 - (corner - y) ** 2) if y < corner else d
    more = [(0, y) for y in (corner / 2, corner, corner + 2)] if near else []
    foot = [(a * r, c * r) for a, c in ease] + more
    head = [(a * r, c * r) for a, c in EASE] + (more or [(0, r + 1.5)])
    skin(p, [[(x, y, z) for x, z in aside(section(end(y)), a)] for a, y in foot]
         + [[(x, h - y, z) for x, z in aside(section(end(y)), a)] for a, y in head[::-1]], cover, (2, 2))

    # The pages: thick bundles with a fine groove between them. On a shelf nobody sees the foot of a book.
    q, low, high = 4, b - .3, t - b + .3
    block = soft([(s + 3, q), (d - q, q), (d - q, h - q), (s + 3, h - q)], [0, 3, 3, 0], 3, closed=True)[0 if near else 1:]
    many = max(3, round((high - low) / (2.6 if near else 6)))
    across = [(low + (high - low) / many * (j + f), deep) for j in range(many) for f, deep in ((0, 1), (.2, 0), (.8, 0))] + [(high, 1)]
    rows = []
    for i, (a, c) in enumerate(zip(block, aside(block, .9))):
        spine = i in (0, len(block) - 1) and (near or i)
        rows.append([(3.8 + s * .8 * (1 - sqrt(1 - min(1, abs(z - k) / (k - b + .4)) ** 2)) if spine else (c if deep else a)[0], (c if deep else a)[1], z)
                     for z, deep in across[::-1]])
    p.sheet(rows, CREAM)
    for y in (q, h - q)[0 if near else 1:]:
        p.tube([(x + 3.4, y, k + z) for x, z, _ in bend(k - b - .8, s * .8, 8 if near else 4)], 1.5, trim, 6 if near else 5)

    def strap(low, high, out, paint, half=None, cord=False):
        """Something around the spine, from one height to another. half: only that far to each side. cord: it is round."""
        line, ends, w, rows = back, [(s + 2, 2.2 - k), (s + 2, k - 2.2)], high - low, []       # it ends down in the groove of the hinge
        if half:
            line = [q for q in back if abs(q[1]) < half]                                        # it lies on the flat sides of the spine
            line += [Vector(a).lerp(Vector(b), (z - a[1]) / (b[1] - a[1])) for a, b in zip(back, back[1:]) for z in (-half, half) if a[1] < z <= b[1]]
            line.sort(key=lambda q: q[1])
            ends = [(line[0][0] + .6, -half - .2), (line[-1][0] + .6, half + .2)]
        for y, o in ((0, -.3), (w * .22, out * .72), (w / 2, out), (w * .78, out * .72), (w, -.3)) if cord else ((0, -.3), (.5, out), (w - .5, out), (w, -.3)):
            rows.append([(x, low + y, k + z) for x, z in (ends[0], *((x - o * cos(f), z + o * sin(f)) for x, z, f in line), ends[1])])
        p.sheet(rows, paint)
    return strap


CORDS, LINES, PLAIN = range(3)
# The books of the two shelves: where each starts, how thick, deep and tall it is, its cover, its title field, how it is bound
ROW_A = [(-200, 22.2, 169, 217.7, GREEN, BLUE, CORDS), (-176.3, 32.3, 152.3, 191, BLUE, CORAL, LINES), (-142.5, 30.3, 156.7, 243.8, PLUM, GREEN, CORDS),
         (-110.7, 28.4, 172.4, 201.3, SAND, YELLOW, PLAIN), (-80.8, 38.6, 168.3, 245.6, PLUM, TEAL, LINES), (-40.8, 20.1, 183.5, 193.2, TEAL, BLUE, PLAIN),
         (-19.1, 28.3, 175.2, 255.9, SAND, BLUE, CORDS), (10.7, 26.3, 178, 223.3, YELLOW, BLUE, LINES), (38.4, 18.5, 154.8, 206.3, SAND, BLUE, PLAIN),
         (58.5, 36.3, 179.9, 221.6, BLUE, PLUM, CORDS), (96.2, 25.1, 170.5, 233.8, CORAL, SAND, LINES), (122.8, 39.8, 151, 211, PLUM, SAND, CORDS)]
ROW_B = [(-200, 27.8, 169.6, 259.3, BLUE, GREEN, LINES), (-170.7, 29.2, 170.6, 203.8, PLUM, BLUE, PLAIN), (-140, 32.4, 177.8, 197.1, CORAL, YELLOW, CORDS),
         (-106.2, 18.4, 178.3, 242, TEAL, PLUM, PLAIN), (-86.3, 41.5, 183.8, 239, PLUM, SAND, CORDS), (-43.3, 20.1, 150.5, 229.6, TEAL, YELLOW, LINES),
         (-21.7, 20.9, 158.5, 192.3, GREEN, CORAL, PLAIN), (.8, 27.5, 179.5, 228.9, SAND, CORAL, LINES), (29.7, 29, 173.2, 224.3, CORAL, GREEN, PLAIN),
         (60.2, 41.9, 184.8, 253, SAND, CORAL, CORDS), (103.7, 24.2, 158, 211.7, TEAL, PLUM, LINES), (129.4, 35.9, 164, 253.5, GREEN, TEAL, PLAIN)]


@draw('book_row_a', 'book_row_b')
def book_row(p: Prop):
    """A shelf of library books. Each has a title field at the same share of its height, and a small label at its foot."""
    row = ROW_A if p.size.z < 257.5 else ROW_B
    for left, t, d, h, cover, trim, bound in row:
        last = left == row[-1][0]                                   # the last one leans on its neighbour
        at, turn = Vector((left + 62 * last, 90 - d, 0)), turned(y=-13.75 * last) @ UPRIGHT
        strap = book(p, at, (d, h, t), cover, trim, turn, False)
        strap(h * .7, h * .82, .7, trim)
        strap(15, 35, .5, CREAM, min(t / 2 - 3.5, 11))
        if bound == CORDS:
            for share in (.24, .47, .67, .85):
                strap(h * share - 2.7, h * share + 2.7, 1.7, cover, cord=True)
        elif bound == LINES:
            for y in (h * .7 - 7, h * .82 + 4.4, 43, 48):
                strap(y, y + 2.4, .5, trim)
        if last or left == row[0][0]:                               # the boards that you see at the ends have a printed frame
            p.stand(at + turn @ Vector((0, 0 if last else h, t * last)), turn if last else turn @ turned(x=180))
            for o, wide in ((9, 1.8), (13, .8)):
                stroke(p, soft([(o + 12, o), (d - o, o), (d - o, h - o), (o + 12, h - o)], 5 - o / 5, 3, True), wide, .4, trim, True)


def cover_board(p, cover, trim, thick):
    """A picture book that lies shut with its front up. What is drawn next lies on its front, from its lower left corner."""
    strap = book(p, (-100, -130, 0), (200, 260, thick), cover, trim)
    for y in (13, 17.5, 240, 244.5):
        strap(y, y + 2.5, .35, trim)
    p.stand((-100, -130, thick))


def oval(x, y, a, b, n):
    return [(x + a * cos(i * tau / n), y + b * sin(i * tau / n)) for i in range(n)]


def cloud(x, y, floor):
    """The outline of a cloud: how far you can walk from its middle, each way, before you leave the last of its puffs."""
    puffs = [(-45, 0, 24), (0, 12, 33), (45, 0, 25), *[(a, -12, 12) for a in range(-52, 58, 6)]]
    out = []
    for i in range(96):
        way, far = Vector((cos(i * tau / 96), sin(i * tau / 96))), 0
        for a, b, r in puffs:
            along = way.x * a + way.y * b
            off = a * a + b * b - along ** 2
            if off < r * r:
                far = max(far, along + sqrt(r * r - off))
        out.append((x + way.x * far, max(y + way.y * far, floor)))
    return out


@draw('story_book_rain')
def story_book_rain(p: Prop):
    """A picture book about a cloud that sleeps on a puddle. The picture is embossed, and the cloud is padded."""
    pale, title = '#CDE7EC', '#F2D27E'
    cover_board(p, PLUM, title, 17.4)
    raised(p, oval(100, 62, 62, 30, 48), .6, .5, pale)
    raised(p, cloud(100, 108, 84), 2, 5, CREAM, .5)
    for x, y in ((30, 165), (170, 150), (55, 185), (145, 180), (100, 170)):
        drop(p, x, y, 6, 1.1, pale)
    words(p, 'WHERE', 100, 228, 15, title)
    words(p, 'RAIN SLEEPS', 100, 204, 15, title)
    p.stand((-100, -130, 19.3))
    for x in (82, 118):
        stroke(p, curve([(x - 10, 109), (x - 6, 105.6), (x, 104.2), (x + 6, 105.6), (x + 10, 109)], 3), 3, .4, INK)


def emblem(p, x, y, wide, light, dark, tilt=0.0, line=0.0, up=0.0):
    """The folded boat of the school as a picture, the middle of its keel at x, y. line: how wide the ink around it is. up: how much
    thicker it is, to lie on another one."""
    spin = Matrix.Rotation(tilt, 2)
    hull = [(-.3, 0), (.3, 0), (.5, .27), (.2, .22), (0, .27), (-.2, .22), (-.5, .27)]

    def part(points, high, paint, grow=0.0):
        shape = soft([spin @ Vector(q) * wide + Vector((x, y)) for q in points], wide * .012, 2, True)
        raised(p, aside(shape, -grow), high + up, .3, paint, steps=2)
    if line:
        part([(-.2, .18), (.2, .18), (0, .62)], .2, INK, line)
        part(hull, .5, INK, line)
    part([(-.2, .18), (0, .18), (0, .62)], .4, light)
    part([(0, .18), (.2, .18), (0, .62)], .4, dark)
    part(hull, .7, light)


@draw('story_book_boats')
def story_book_boats(p: Prop):
    """A picture book about boats: cloth around the spine, and a front of cut paper in layers."""
    cover_board(p, TEAL, YELLOW, 16.9)
    left, right = 13.4, 197.4
    sheet = soft([(left, 2.6), (right, 2.6), (right, 257.4), (left, 257.4)], [2, 3.4, 3.4, 2], 4, True)
    raised(p, sheet, .5, .4, '#CDE7EC')
    for z, wave, paint in ((17.3, lambda x: 70 + 6 * sin(x * .07), TEAL), (17.7, lambda x: 35 + 5 * sin(x * .06 + 2), '#356A76')):
        p.stand((-100, -130, z))
        raised(p, aside(sheet, -.6)[:10] + [(x, wave(x)) for x in (right + .6 - (right - left + 1.2) * i / 40 for i in range(41))], .45, .4, paint)
    emblem(p, 105, 62, 115, YELLOW, '#C08F22', .05, 2)
    emblem(p, 45, 78, 45, CORAL, '#B94A3A', up=.45)
    emblem(p, 165, 80, 38, CREAM, '#DDD3B8', up=.45)
    p.stand((-100, -130, 17.4))
    words(p, 'SEVEN', 100, 215, 16, INK)
    words(p, 'SMALL BOATS', 100, 189, 16, INK)


# ---------- on a desk ----------

@draw('loose_papers')
def loose_papers(p: Prop):
    """Six typed sheets in a loose pile, with corners that curl, and a pen with a cap and a clip."""
    paper, ink, barrel, cap = '#F6F0DF', '#8E8798', '#2F505B', '#C8553F'
    across, along = (-105, -99, -90, -77, -57, 0, 57, 77, 90, 99, 105), (-148.5, -142, -132, -117, -95, -40, 40, 95, 117, 132, 142, 148.5)

    def leaf(x, y, turn, z, curls=()):
        """curls: which corner, how high it stands, and how far from the corner the bend begins."""
        def high(a, b):
            return sum(up * max(0, 1 + ((a * i - 105) + (b * j - 148.5)) * .707 / far) ** 2 for i, j, up, far in curls)
        p.stand((x, y, z), turned(z=turn))
        p.sheet([[(a, b, high(a, b)) for a in across] for b in along], paper, .9)
    leaf(28, 12, -13, 1, [(1, -1, 3, 60)])
    leaf(26, 14, -11.4, 2.6, [(1, 1, 2.5, 60)])
    leaf(-22, -6, 9, 4.2, [(-1, -1, 4, 70)])
    leaf(-20, -7, 7.6, 5.8, [(1, 1, 2, 50)])
    leaf(2, -1, -3.4, 7.4)
    leaf(0, 0, -2, 9, [(-1, -1, 13, 74), (1, 1, 5, 52)])

    p.stand((0, 0, 9), turned(z=-2))
    dice = random.Random(4)

    def word(x, y, w, h):
        skin(p, [[(x + w / 2 + a, y + h / 2 + b, z) for a, b in oblong(w, h, 1.8, 2)] for z in (-.1, .12)], ink)
    word(-75, 100, 60, 12)
    for k, wide in enumerate((150, 140, 150, 90, 150, 120, 60)):
        x, end = -75, -75 + wide
        while x < end:
            w = dice.uniform(12, 34)
            w = end - x if end - x - w < 16 else w
            word(x, 70.4 - 22 * k, w, 5.2)
            x += w + 4.4

    p.stand((50, -90, 14.7), turned(z=-14.93) @ Y @ turned(z=24))                # the pen, from its end to its cap
    p.turn((0, 0, 0), [(0, 0), (2.4, .1), (3.4, .7), (3.8, 1.9), (3.8, 4.4), (4.6, 4.7), (5.2, 5.6), (5.5, 7.4), (5.5, 135)], barrel, n=24)
    p.turn((0, 0, 0), [(5, 133.4), (6, 133.6), (6.3, 134.6), (6.3, 136.4), (6, 137.4), (5, 137.6)], CHROME, n=24)
    p.turn((0, 0, 0), [(5, 138), (6, 138), (6.4, 138.8), (6.5, 146), (6.4, 156), (6, 159.6), (5, 162), (3, 163.3), (0, 163.7)], cap, n=24)
    p.tube(curve([(0, -4.5, 157.6), (0, -7.6, 157.4), (0, -8.4, 154), (0, -7.9, 138), (0, -6.9, 122), (0, -7.6, 117)], 4), 2.5, CHROME, 10, .42)


def crumpled(p, at, r, seed, paint):
    """A sheet that somebody screwed up: flat fields with soft folds between them, two long furrows, and a few dents. It lies on z 0 if that
    is its place."""
    dice, bm, spots = random.Random(seed), bmesh.new(), []

    def way():
        return Vector([dice.gauss(0, 1) for _ in range(3)]).normalized()
    while len(spots) < 70:
        spot = way()
        if all((spot - other).length > .3 for other in spots):
            spots.append(spot)
            bm.verts.new(spot)
    furrows = [(way(), dice.uniform(-.5, .5)) for _ in range(2)]
    bmesh.ops.convex_hull(bm, input=list(bm.verts))
    for v in bm.verts:
        pushed = dice.random() < .2 or any(abs(v.co.dot(side) - far) < .13 for side, far in furrows)
        v.co *= r * (dice.uniform(.70, .83) if pushed else dice.uniform(.93, 1.08))
    bmesh.ops.dissolve_limit(bm, angle_limit=.3, verts=list(bm.verts), edges=list(bm.edges))              # big fields next to small ones
    folds = set(bmesh.ops.bevel(bm, geom=list(bm.edges), offset=.55, segments=1, profile=.5, affect='EDGES', clamp_overlap=True)['faces'])
    bmesh.ops.inset_individual(bm, faces=[f for f in bm.faces if f not in folds], thickness=.5, use_even_offset=True)   # so the fields stay flat
    x, y, z = at
    p.add(bm, (x, y, z or -min(v.co.z for v in bm.verts)), paint)


@draw('paper_basket')
def paper_basket(p: Prop):
    """A tin wastebasket: one sheet with two pressed ribs and a folded seam, a rolled foot and a fat rolled rim."""
    tin, trim, sheet = '#3F7280', '#E0A83C', '#F6F0DF'
    wall = lambda z: 107 + 29 * z / 290
    rib = lambda z: [(wall(z + a) + b, z + a) for a, b in ((-8, 0), (-6, .5), (-3, 2.7), (0, 3.5), (3, 2.7), (6, .5), (8, 0))]
    p.turn((0, 0, 0), [(0, 8), (98, 8), (100, 2.5), (103, .4), (106, 0), (108.6, 1.6), (109.4, 4.6), (108.6, 7.6), (wall(10), 10), *rib(44), *rib(226), (wall(284), 284),
                       (wall(284) - 2.6, 284), (wall(14) - 2.6, 14), (99, 11), (0, 11)], tin, n=64)
    p.turn((0, 0, 0), [(136, 273), (140.4, 273.4), (144, 276), (146, 280.6), (146.2, 290), (144.6, 296.4), (141, 300.6), (136.6, 302), (132, 300.4),
                       (129.4, 296.4), (128.8, 291), (130, 286), (133, 283), (136, 273)], trim, n=64)
    a = radians(205)                                                             # the seam, where the sheet meets itself
    side, out = Vector((-sin(a), cos(a), 0)), Vector((cos(a), sin(a), 0))
    p.sheet([[out * (wall(z) + o) + side * s + Vector((0, 0, z)) for s, o in ((-5.6, -.5), (-5, 1.2), (-4, 1.7), (4, 1.7), (5, 1.2), (5.6, -.5))] for z in (9, 120, 274)], tin)
    for seed, (x, y, z, r) in enumerate([(2, 0, 108, 101), (39, 46, 222, 54), (-58, 10, 216, 50), (20, -56, 227, 58), (4, 2, 306, 50), (213, -67, 0, 45)]):
        crumpled(p, (x, y, z), r, seed + 1, sheet)


def pencil(p, foot, tip, paint, roll):
    """Six-sided and sharpened: the knife leaves an arc of paint on each side, then wood, then the lead."""
    foot, tip = Vector(foot), Vector(tip)
    long, slope = (tip - foot).length, .33
    p.stand(foot, (tip - foot).to_track_quat('Z', 'Y').to_matrix() @ turned(z=roll))
    corner = [Vector((7.7 * cos(k * pi / 3), 7.7 * sin(k * pi / 3))) for k in range(6)]
    line = [corner[k - 1].lerp(corner[k], f) for k in range(6) for f in (.07, .27, .5, .73, .93)]
    rows = [[(*q * f, z) for q in line] for f, z in ((.8, 0), (1, 1.5))]
    rows.append([(*q, long + (7.2 - q.length) / slope) for q in line])
    rows += [[(*q.normalized() * r, long + z) for q in line] for r, z in ((2.3, 4.9 / slope), (1.1, 18.6), (.4, 19.7))]
    skin(p, rows, [paint, paint, '#E9C8A0', INK, INK], (1, 1))


@draw('pencil_pot')
def pencil_pot(p: Prop):
    """A pot that somebody made in class: a bare clay foot, a glaze that ran down unevenly, two lines from the tool, a thick lip, and five
    fat pencils."""
    p.turn((0, 0, 0), [(0, 2.4), (28, 2.4), (30, .6), (32, 0), (35, 0), (36.4, 1), (37.1, 3.4), (37.4, 14)], ('#D3A67C', 'clay'), n=56)
    n = 72
    ran = [8.4 + 1.1 * sin(3 * a + 1) + .7 * sin(7 * a + 2) - 3.6 * cos((a - 4.1) / 2) ** 140 - 2.4 * cos((a - .3) / 2) ** 180 for a in (i * tau / n for i in range(n))]
    wall = [(38.5, 15), (38.5, 18), (37.8, 19.2), (38.6, 20.4), (38.7, 22.6), (38, 23.8), (38.8, 25), (39.3, 50), (39.4, 76), (39.9, 81), (40.3, 85), (40, 88),
            (38.8, 89.8), (37.4, 90), (36.3, 88.6), (36, 85), (35.6, 60), (34.6, 18), (33, 12), (29, 10)]
    rows = [[(r, z + up) for z in ran] for r, up in ((36.8, -.2), (37.9, 0), (38.5, .9), (38.6, 2.4))] + [[(r, z)] * n for r, z in wall]
    skin(p, [[(r * cos(i * tau / n), r * sin(i * tau / n), z) for i, (r, z) in enumerate(row)] for row in rows], TEAL)
    for i, paint in enumerate((YELLOW, CORAL, BLUE, GREEN, YELLOW)):
        a = i * tau / 5 + .3
        pencil(p, (16 * cos(a), 16 * sin(a), 11), (24 * cos(a), 24 * sin(a), 140 + 10 * (i % 3)), paint, 17 * i)


# ---------- folded ----------

@draw('paper_boat', 'paper_boat_yellow')
def paper_boat(p: Prop):
    """A boat folded from one sheet. The half at the bow lies over the other half, so a loose edge of paper runs down the middle of the hull
    and of the sail."""
    light, mid, dark = p.paints
    rule = ('#A9C4DC', 'paper') if light == CREAM else None                                       # the white one was a page of an exercise book

    def diamond(long, wide, over=0.0, r=1.1):
        """A folded sheet from above, from the bow round by the north: a diamond with a round fold at each end. over: the half at the bow lies
        that much further out, and its loose edge a little more."""
        side, r = Vector((wide, long)).normalized(), min(r, long * .5)
        c, turn = long - r, atan2(side.y, side.x)

        def quarter(o):
            bow = [(c + (r + o) * cos(turn * i / 3), (r + o) * sin(turn * i / 3)) for i in range(4)]
            return bow + [(x, (side.x * (c - x) + r + o) / side.y + lift) for x, lift in ((c * .7, 0), (c * .4, 0), (c * .12, 0), (min(.5, c * .06) if o else 0, o * .5))]
        north = quarter(over) + [(-x, y) for x, y in quarter(0)[::-1]]
        return north + [(x, -y) for x, y in north[-2:0:-1]]

    rim = lambda s: 40 + 14 * s ** 1.3
    rings = []
    for d, z in ((3.2, 2), (2.6, 1.9), (2.2, .2), (1.3, 0)):                                       # the hollow under the keel
        rings.append(level(diamond(58, 12, 1), d, z))
    for v in (0, .02, .24, .255, .49, .505, .74, .755, 1):
        long, wide = 58 + 42 * v, 12 + 22 * v + 1.5 * sin(pi * v)
        rings.append([(x, y, max(.4, rim(abs(x) / 101) * v - v)) for x, y in diamond(long, wide, 1)])
    for d, z in ((.3, .35), (.8, 0), (1.3, .35), (1.4, 2.6), (2.2, 2.7), (2.6, 3.4)):                # its edge, and the second sheet inside it
        rings.append([(x, y, rim(abs(x) / 101) - z) for x, y in aside(diamond(100, 34, 1), d)])
    for w in (.3, .6, .85, 1):
        rings.append([(x, y, (rim(abs(x) / 101) - 3.4) * (1 - w) + 22 * w) for x, y in diamond(97 - 45 * w, 31.6 - 28.6 * w)])

    def paper(f, lines):
        return rule if rule and f.material_index in lines else mid if f.calc_center_median().x > 0 else light

    def hull(f):
        inside = f.material_index > 15 or len(f.verts) > 4
        return dark if inside else mid if f.material_index < 3 else paper(f, (6, 8, 10))
    skin(p, rings, hull, (1, 1))
    rings = []
    for z in (20, 44, 44.8, 60, 60.8, 76, 76.8, 92, 92.8, 106, 113, 117.4, 119.4, 120):
        k = (120.8 - z) / 100.8
        rings.append([(x, y, z) for x, y in diamond(42 * k + .3, 15 * k + .3, min(.9, 8 * k), 1)])
    skin(p, rings, lambda f: paper(f, (1, 3, 5, 7)))


@draw('milk_carton')
def milk_carton(p: Prop):
    """A folded card carton: soft edges, a roof with its ends tucked in, a crimped seam on top, and the print around its foot."""
    white, blue = '#FBFAF4', '#5BA3C9'

    def ring(x, y, tuck, gap, r, far):
        """The outline at one height. Its corners are round, and each end is tucked in to x = tuck between y -gap and gap."""
        corner = [(x - r + r * cos(a), -y + r + r * sin(a)) for a in (radians(-90 + far * i / 3) for i in range(4))] + [(tuck, -gap)]
        half = corner + [(a, -b) for a, b in corner[::-1]]
        return half + [(-a, -b) for a, b in half]

    def sea(f):
        """How high the print stands: three waves on each side, 360 to a wave."""
        return 18 + 3.5 * sin(radians(f))

    side = [(-31.4 - 2.6 * sin(a), -31.4 - 2.6 * cos(a), sea(41 - 52 * a)) for a in (pi / 2, pi / 3, pi / 6, 0)]
    side += [(-34 + 68 * f / 1080, -34, sea(f)) for f in (90 + 180 * k + o for k in range(6) for o in (-43, -18, 0, 18, 43))]      # more points where it bends
    line = [turned(z=90 * k) @ Vector(q) for k in range(4) for q in side]
    body = [q.xy for q in line]
    foot = [level(body, d, z) for d, z in ((5, 1.8), (3.4, 1.6), (2.4, .2), (1.5, 0), (.5, .4), (0, 1.5), (0, 3.2))]
    top = [level(body, d, z) for d, z in ((0, 74.6), (0, 76.6), (.35, 78))]
    skin(p, foot + [line] + top, [blue] * 7 + [white] * 3, (1, 0))

    roof = [level(ring(34, 34, 34, 27, 2.6, 90), .35, 78)]
    for k in (.05, .16, .32, .5, .68, .84, .95, 1):
        t, bent = min(1, k * 24 / 20.5), min(1, k / .3)
        roof.append([(*q, 78 + 24 * k) for q in ring(34 - 1.8 * k, 34 - 32.2 * k, 34 - 24 * t, max(.05, 33.4 * (1 - t) - .6), 2.6 - 1.7 * bent, 90 + 75 * bent)])
    skin(p, roof, blue)
    # The seam: its height, half its thickness, and how far its ends stand back. The crimps are pressed into its faces, and its ends are cut.
    fin = [(101, .9, 1), (101.6, 1.95, -.2), (102.4, 1.95, -.2), (103.2, 1.7, 0)]
    fin += [(104 + 1.9 * i + a, b, 0) for i in range(5) for a, b in ((0, 1.35), (.95, 1.75))] + [(114.2, 1.75, 0), (115.4, 1.4, .35), (116, .7, 1.1)]
    skin(p, [[(*q, z) for q in oblong(64.4 - 2 * e, 2 * b, min(.8, b - .02), 3)] for z, b, e in fin], white, (1, 1))
    for turn in (90, -90):
        p.stand(turned(z=turn) @ Vector((0, -34, 0)), turned(z=turn) @ FRONT)
        drop(p, 0, 40, 9, .7, blue)
    p.stand((0, -34, 0), FRONT)
    words(p, 'MILK', 0, 34, 17, INK, .18, .4)
