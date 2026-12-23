"""The furniture of the school's commons: chairs, tables, the globe, the speaker's stand and the radiators."""
from math import asin, atan, atan2, copysign, cos, degrees, hypot, pi, radians, sin, sqrt, tan, tau

import bmesh
from mathutils import Matrix, Vector

from . import draw
from .kit import X, Y, Prop, arc, around, curve, oblong, soft, turned

ORANGE, STEEL, RUBBER = '#E58B3A', '#8E989E', '#2B2926'      # the paints that the chairs and the tables share
CHROME = ('#C9CDD2', 'chrome')


def ferrule(p, foot, lean, profile, paint=RUBBER, n=None):
    """A ring around a leaning leg: it follows the leg, and lies level. foot: where the leg's axis meets the floor. lean: how far the
    leg goes along x and y for each millimetre up. profile: (radius, height) from below."""
    n = n or around(max(r for r, _ in profile))
    p.loft([[(foot[0] + lean[0] * z + r * cos(k * tau / n), foot[1] + lean[1] * z + r * sin(k * tau / n), z) for k in range(n)] for r, z in profile], paint)


def boot(p, foot, lean, r, tall, n=None):
    """A rubber foot for a leg that is a little thinner than r."""
    ferrule(p, foot, lean, [(r * a, tall * b) for a, b in ((.74, 0), (.9, .024), (.985, .1), (1, .21), (.94, .35), (.9, .4), (.9, .45), (.94, .49), (.925, .87), (.86, .97), (.75, 1))], RUBBER, n)


def weld(p, at, way, r, main, big, n=20):
    """The bead where a tube of radius r, that comes along `way`, is welded to a tube of radius `big` along `main`. `at` lies on
    the axis of the big one. The bead fades where the two tubes pass into each other."""
    at, way, main = Vector(at), Vector(way).normalized(), Vector(main).normalized()
    side, rings = way.cross(main).normalized(), [[] for _ in range(4)]
    for k in range(n):
        a = k * tau / n
        turn = asin(min(.99, r * abs(sin(a)) / big))
        size, meet = max(.1, cos(turn)), -way * big * cos(turn)
        for ring, grow, along in zip(rings, (-.4, .9 * size, 2 * size), (4.2, 2.6 * size, 1.2 * size)):
            ring.append(at + meet - way * along + (main * cos(a) + side * sin(a)) * (r + grow))
        turn = (turn + 3.6 * size / big * abs(sin(a))) * copysign(1, sin(a))
        rings[3].append(at + (side * sin(turn) - way * cos(turn)) * (big - .4) + main * cos(a) * (r + 3.6 * size))
    p.loft(rings, STEEL, caps=False)


# ---------- the chair ----------

# The sheet of the chair, from its front lip to the top of its back: y, z, half its width, how far its sides curl towards the child.
SHEET = [(-211, 374, 187, 6), (-203, 383.4, 187.5, 8), (-184, 388.6, 188, 10), (-140, 388, 188, 12), (-55, 381.4, 188, 13.5), (25, 378.6, 186.5, 14.5), (88, 382.6, 181, 16),
         (130, 398, 173, 18), (156, 428, 165.5, 19), (169, 470, 161, 18), (179, 530, 161, 16), (190.5, 595, 164, 14), (201, 648, 165, 12.5), (206.4, 677, 165, 11.5)]
LIP = 5                                     # the sheet's edge rolls back with this radius


class Sheet:
    """A curved plane: s runs along the sheet from its front lip, x across it, all in millimetres."""

    def __init__(self):
        self.line, self.s = [Vector(q) for q in curve(SHEET, 14)], [0]
        for a, b in zip(self.line, self.line[1:]):
            self.s.append(self.s[-1] + (b.xy - a.xy).length)
        self.long = self.s[-1]

    def on(self, s):
        """y, z, half the width and the curl at s."""
        i = next((i for i in range(1, len(self.s) - 1) if self.s[i] >= s), len(self.s) - 1)
        return self.line[i - 1].lerp(self.line[i], (s - self.s[i - 1]) / (self.s[i] - self.s[i - 1]))

    def half(self, s):
        """Half the width with the round corners at both ends."""
        for d, r in ((s, 74), (self.long - s, 62)):
            if d < r:
                return self.on(s)[2] - r + sqrt(max(0, r * r - (r - d) ** 2))
        return self.on(s)[2]

    def put(self, s, x):
        a, b, here = self.on(s - 3), self.on(s + 3), self.on(s)
        way = (b.xy - a.xy).normalized()
        up = here[3] * abs(x / here[2]) ** 2.3
        return Vector((x, here[0] - way.y * up, here[1] + way.x * up))

    def out(self, s, x):
        """The way out of the sheet, towards the child."""
        return (self.put(s, x + 2) - self.put(s, x - 2)).cross(self.put(s + 2, x) - self.put(s - 2, x)).normalized()

    def at(self, y):
        """s of a place on the seat."""
        i = next(i for i, q in enumerate(self.line) if q[0] > y)
        a, b = self.line[i - 1][0], self.line[i][0]
        return self.s[i - 1] + (self.s[i] - self.s[i - 1]) * (y - a) / (b - a)


# How finely a chair is drawn: one that stands alone, the top one of a stack, and the ones under it.
# Steps in a round corner, columns, the longest row, the most degrees that a row may turn, steps in a corner of the hole, rings around it.
FINE, UPPER, LOWER = (9, 26, 15, 7, 8, (1.2, 1.03)), (8, 14, 44, 13, 6, (1.04,)), (6, 10, 60, 17, 4, ())


def shell(p, grade=FINE):
    """One sheet of moulded plastic: a seat with a round front, a waist, and a back with a hole to carry it by. Every edge rolls back."""
    corner, across, long, bend, round_, closer = grade
    form, bm = Sheet(), bmesh.new()

    # The rows lie closer in the round corners, and where the seat becomes the back.
    ends = [[r * (1 - cos(k * pi / 2 / corner)) for k in range(corner + 1)] for r in (74, 62)]
    first, last = ends[0][-1], form.long - ends[1][-1]
    ways = [(b.xy - a.xy).normalized() for a, b in zip(form.line, form.line[1:])]
    due, so_far = [], 0
    for a, b, s in zip(ways, ways[1:], form.s[1:]):
        if first < s < last:
            so_far += (s - (due[-1][1] if due else first)) / long + a.angle(b) * 57.3 / bend
            due.append((so_far, s))
    count = round(so_far) + 1
    rows = ends[0] + [next(s for sum_, s in due if sum_ >= so_far * k / count) for k in range(1, count)] + [form.long - d for d in reversed(ends[1])]
    side = [-1, -.97] + [-1 + 2 * k / across for k in range(1, across)] + [.97, 1]
    near = lambda d: max(0, 1 - d / 105) ** 2 * (1 + 2 * d / 105)          # 1 at an end of the sheet, 0 from 105 mm on
    spots = [[(s + (9 * near(s) - 11 * near(form.long - s)) * (u * form.half(s) / form.on(s)[2]) ** 2, u * form.half(s)) for u in side] for s in rows]      # both ends are bowed

    # The rows and columns next to the hole leave room for it.
    grip, tall, wide = form.long - 70, 20.5, 55
    low, high = max(i for i, s in enumerate(rows) if s < grip - tall - 12), min(i for i, s in enumerate(rows) if s > grip + tall + 12)
    left = max(j for j in range(len(side)) if spots[low][j][1] < -wide - 9)
    right = len(side) - 1 - left
    frame = [(low, j) for j in range(left, right)] + [(i, right) for i in range(low, high)] + [(high, j) for j in range(right, left, -1)] + [(i, left) for i in range(high, low, -1)]
    border = [(0, j) for j in range(len(side))] + [(i, len(side) - 1) for i in range(1, len(rows))] + [(len(rows) - 1, j) for j in range(len(side) - 2, -1, -1)] + [(i, 0) for i in range(len(rows) - 2, 0, -1)]

    turn_ = lambda q: atan2((q[0] - grip) / tall, q[1] / wide) % tau          # the hole is an oblong, and its points and the frame's go round it
    a, b, half = wide + LIP - .6, tall + LIP - .6, wide - 17
    hole = sorted(((grip + y, x) for x, y in oblong(2 * a, 2 * b, 17 + LIP - .6, round_) + [(half * k, side_ * b) for k in (-.5, 0, .5) for side_ in (-1, 1)]), key=turn_)
    frame.sort(key=lambda q: turn_(spots[q[0]][q[1]]))

    # From the front over the rolled edge to the back: how far out, how far behind the front.
    thick, turns = 3.6, 4 if grade is FINE else 2
    roll = [(LIP * sin(k * pi / 2 / turns), LIP * (1 - cos(k * pi / 2 / turns))) for k in range(1, turns + 1)]
    roll += [(LIP, 10), (LIP - .5, 11.1), (LIP - 1.7, 11.6), (LIP - 2.9, 11.1), (LIP - 3.4, 10), (LIP - 3.4, thick + 2), (LIP - 4.2, thick + .5)] if grade is FINE else [(LIP - .2, 10.6), (LIP - 1.7, 11.6), (LIP - 3.4, 10.4), (LIP - 3.6, thick + 1)]

    def edges(loop, turn):
        """The rings of a rolled edge along a loop of places on the sheet."""
        points, outs, rings = [form.put(*q) for q in loop], [form.out(*q) for q in loop], []
        for out, back in roll:
            rings.append([])
            for i, (q, n) in enumerate(zip(points, outs)):
                along = (points[(i + 1) % len(points)] - points[i - 1]).normalized()
                rings[-1].append(bm.verts.new(q + along.cross(n).normalized() * out * turn - n * back))
        return rings

    def strip(a, b):
        for i in range(len(a)):
            bm.faces.new((a[i - 1], a[i], b[i], b[i - 1]))

    fringe, mouth = edges([spots[i][j] for i, j in border], 1), edges(hole, -1)
    for back in (0, thick):
        put = lambda q: bm.verts.new(form.put(*q) - form.out(*q) * back)
        grid = {(i, j): put(spots[i][j]) for i in range(len(rows)) for j in range(len(side)) if not (low < i < high and left < j < right)}
        for i in range(1, len(rows)):
            for j in range(1, len(side)):
                if not (low < i <= high and left < j <= right):
                    bm.faces.new((grid[i - 1, j - 1], grid[i - 1, j], grid[i, j], grid[i, j - 1]))
        rings = [[put((grip + (s - grip) * k, x * k)) for s, x in hole] for k in (*closer, 1)]
        i = j = 0                               # the ring of the grid has fewer points than the hole, so triangles join them
        while i + j < len(frame) + len(hole):
            one, two = grid[frame[i % len(frame)]], rings[0][j % len(hole)]
            if j == len(hole) or i < len(frame) and turn_(spots[frame[i][0]][frame[i][1]]) < turn_(hole[j]):
                i += 1
                bm.faces.new((one, grid[frame[i % len(frame)]], two))
            else:
                j += 1
                bm.faces.new((one, rings[0][j % len(hole)], two))
        for a, b in zip(rings, rings[1:]):
            strip(a, b)
        strip(rings[-1], mouth[-1 if back else 0])
        strip([grid[q] for q in border], fringe[-1 if back else 0])
    for rings in (fringe, mouth):
        for a, b in zip(rings, rings[1:]):
            strip(a, b)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    p.add(bm, paint=ORANGE)
    return form


def chair_frame(p, fine=True, stacked=False):
    """Two bent tubes, two bars across, and four rubber feet. stacked: the legs have a shoulder, and go down outside the seat of
    the chair below."""
    n = 18 if fine else 12
    line = [(185, -200, 6), (150, -160, 365), (150, 125, 365), (185, 205, 6)]
    if stacked:
        line = [(188, -205, 6), (180, -196, 363), (150, -150, 365), (150, 85, 365), (191, 143, 372), (189, 218, 6)]
    for side in (-1, 1):
        path = [Vector((side * x, y, z)) for x, y, z in line]
        p.tube(soft(path, 22 if stacked else 35, 9 if fine else 3 if stacked else 4), 10.4, STEEL, n)
        for end, top in (path[:2], path[:-3:-1]):
            lean = (top - end) / (top.z - end.z)
            foot = end - lean * end.z
            if fine:
                boot(p, foot, lean, 13.6, 24.2, 22)
            else:
                ferrule(p, foot, lean, [(11, 0), (13.4, 2), (13.4, 6), (12.4, 9), (12.4, 22), (10.4, 24)], RUBBER, 12)
    for y in (-120, 75):
        p.tube([(-146, y, 365), (146, y, 365)], 9, STEEL, n, caps=False)
        if fine:
            for side in (-1, 1):
                weld(p, (side * 150, y, 365), (side, 0, 0), 9, (0, 1, 0), 10.4)


@draw('school_chair')
def school_chair(p: Prop):
    """A child's stacking chair: one moulded sheet on a frame of bent tube, held by four rivets."""
    form = shell(p)
    chair_frame(p)

    def post(x, y, outline, levels, paint):
        """A foot from the frame up to the sheet, however that slopes there. levels: (height, how far out), and None is the sheet."""
        p.loft([[(x + a * k, y + b * k, form.put(form.at(y + b * k), x + a * k).z - 2 if z is None else z) for a, b in outline] for z, k in levels], paint)
    ring = lambda r, n=24: [(r * cos(k * tau / n), r * sin(k * tau / n)) for k in range(n)]
    for x in (-104, 104):
        for y in (-120, 75):                    # a rivet, the boss that it goes through, and its tail under the bar
            s = form.at(y)
            q, n = form.put(s, x), form.out(s, x)
            p.turn(q, [(9.6, -1), (9.6, .5), (8.8, 1.2), (6.4, 1.3), (5.8, 1.8), (5, 3.1), (3.2, 4), (0, 4.4)], CHROME, Vector((0, 0, 1)).rotation_difference(n).to_matrix(), 24)
            post(x, y, ring(13), [(364, .5), (364.2, .78), (365.2, .94), (367, 1), (q.z - 7, 1), (q.z - 5, 1.12), (None, 1.6)], ORANGE)
            p.turn((x, y, 356), [(5.2, -4), (5.2, .2), (4.6, 1.4), (3, 2.5), (1.4, 2.9), (0, 3)], CHROME, turned(x=180), 20)
    for x in (-150, 150):                       # the sheet rests on four rubber buffers
        for y in (-66, 24):
            post(x, y, oblong(24, 38, 11.9, 5), [(368, .6), (368, .86), (370, .97), (373, 1), (377, 1), (None, .97)], RUBBER)


@draw('chair_stack')
def chair_stack(p: Prop):
    """Five of the chairs, put away: each a little askew on the one below, with its feet one step higher."""
    for i, aside in enumerate((0, 2, -1, 2, 0)):               # more would push a leg into the seat beside it
        p.stand((aside, -8 * i, 58 * i))
        shell(p, UPPER if i in (0, 4) else LOWER)
        chair_frame(p, False, i > 0)
    p.stand()


# ---------- the tables ----------

DARK = ('#33363D', 'iron')


def table_top(p, at, size, r, low, high, paint, edge, steps=None):
    """A board with a rubber moulding around it: a half round that rolls a little over the top, and a fine groove between the two.
    The last ring only keeps the shade of the round edge away from the flat top."""
    x, y = at
    deep, mid = (high - low) / 2, (high + low) / 2
    steps = steps or around(r) // 4
    ring = lambda out, z: [(x + a, y + b, z) for a, b in oblong(size[0] + 2 * out, size[1] + 2 * out, r + out, steps)]
    roll = [(deep * (cos(a) - 1), mid + deep * sin(a)) for a in [(-90 + 162 * k / 9) * pi / 180 for k in range(10)]]
    p.loft([ring(out, z) for out, z in [(-deep - 4, low + 2), *roll, (-deep * .77, high - 1.2), (-deep * .8, high - 2.4)]], edge, caps=False)
    p.loft([ring(out, z) for out, z in ((-deep, low + .4), (-deep * .8, low + 3), (-deep * .8, high - 1), (-deep * .8 - .3, high - .3), (-deep * .8 - 1, high), (-deep * .8 - 4, high))], paint)


def strap(p, at, r, drop, wide=34):
    """A strap of sheet metal that holds a tube, its axis `drop` below the board, with two screws. The tube runs along x."""
    x, y, z = at
    line = soft([(-r - 19, z - 2.4), (-r - 3, z - 2.4), *[(-(r + 2) * cos(a), z - drop - (r + 2) * sin(a)) for a in [k * pi / 10 for k in range(11)]], (r + 3, z - 2.4), (r + 19, z - 2.4)],
                [0, 3, *[0] * 11, 3, 0], 2)
    p.sheet([[(x + side * wide / 2, y + a, b) for a, b in line] for side in (-1, 1)], STEEL, 2.4)
    for side in (-1, 1):
        p.turn((x, y + side * (r + 11), z - 2.4), [(6, -.4), (5.6, 1), (3, 2.2), (0, 2.6)], CHROME, turned(x=180), 12)


@draw('reading_table')
def reading_table(p: Prop):
    """A low table for four children: a birch board in a rubber edge, on bent tube with legs that can grow."""
    wood, edge = '#E9C99A', '#4F8C94'
    table_top(p, (0, 0), (1400, 800), 90, 572, 600, wood, edge)
    for y in (-310, 310):
        foot, lean = (621, y * 1.0515), (-61 / 555, -y * .0515 / 555)
        on = lambda side, z: (side * (foot[0] + lean[0] * z), foot[1] + lean[1] * z, z)
        p.tube(soft([on(-1, 232), on(-1, 555), on(1, 555), on(1, 232)], 62, 9), 17, STEEL, 24)
        for side in (-1, 1):
            way = (side * foot[0], foot[1]), (side * lean[0], lean[1])
            p.tube([on(side, 8), on(side, 260)], 13.8, STEEL, 22)
            ferrule(p, *way, [(14, 226), (17.8, 226.6), (19, 228.4), (19, 238), (18, 239.8), (16.6, 240.4)], STEEL, 24)
            boot(p, *way, 21.6, 30, 28)
            across = Vector((side, 0, 0)) - Vector((side * lean[0], lean[1], 1)) * lean[0]       # straight out of the leaning tube
            out = Vector((0, 0, 1)).rotation_difference(across).to_matrix()
            for k in range(5):                                  # the holes that set the height, and the button in one of them
                p.turn(Vector(on(side, 78 + 26 * k)) + across * 13.4, [(3.9, -.6), (3.6, .45), (2.4, .66), (0, .7)], DARK, out, 14)
            p.turn(Vector(on(side, 262)) + across * 16.6, [(5.4, -1), (5.2, .8), (4, 2.4), (2, 3.2), (0, 3.4)], CHROME, out, 16)
        for x in (-480, 0, 480):
            strap(p, (x, y, 571.6), 17, 16.6)
    for x in (-400, 400):
        p.tube([(x, -300, 555), (x, 300, 555)], 13, STEEL, 20, caps=False)
        for side in (-1, 1):
            weld(p, (x, side * 310, 555), (0, side, 0), 13, (1, 0, 0), 17, 22)


@draw('lunch_table')
def lunch_table(p: Prop):
    """A long table that folds in the middle and has its benches built on: four frames of bent tube carry all of it."""
    cream, edge = '#F3ECD8', '#4F8C94'
    for side in (-1, 1):
        table_top(p, (side * 753, 0), (1494, 760), 50, 690, 720, cream, edge)
        for y in (-610, 610):                   # a moulded bench: round noses, and a seat a little lower than its rim
            ring = lambda out, z: [(side * 753 + a, y + b, z) for a, b in oblong(1494 + 2 * out, 280 + 2 * out, 50 + out, 10)]
            nose = [(13 * (cos(a) - 1), 420 + 15 * sin(a)) for a in [k * pi / 10 for k in range(-5, 6)]]
            p.loft([ring(out, z) for out, z in [(-20, 405), *nose, (-19, 435), (-24, 434.4), (-31, 432), (-37, 431.4), (-42, 431.4)]], ORANGE)
    down = turned(x=180)
    for x in (-1220, -420, 420, 1220):
        p.tube(soft([(x, -610, 403), (x, -610, 40), (x, 610, 40), (x, 610, 403)], 80, 10), 16, STEEL, 24)
        p.slab((x, 0, 687.4), oblong(64, 620, 16, 5), 5, 1.4, STEEL)                  # the bar that the top is screwed to
        for y in (-240, 240):
            p.tube([(x, y, 44), (x, y, 688)], 16, STEEL, 24, caps=False)
            weld(p, (x, y, 40), (0, 0, -1), 16, (0, 1, 0), 16.2, 24)
            p.turn((x, y, 685), [(15.8, -7), (17.6, -5.6), (19.4, -2.6), (20.4, .4)], STEEL, None, 24)
        for a, b in ((-20, -292), (20, -292), (-20, 292), (20, 292), (-20, -120), (20, 120)):
            p.turn((x + a, b, 685), [(6.4, -.4), (6.4, .8), (5.4, 2.4), (3, 3.4), (0, 3.6)], CHROME, down, 14)
        for y in (-610, 610):                   # each end of the tube has a plate with four screws under the bench
            p.slab((x, y, 402.6), oblong(112, 74, 16, 5), 5, 1.4, STEEL)
            p.turn((x, y, 400.4), [(15.8, -7), (17.6, -5.6), (19.4, -2.6), (20.4, .4)], STEEL, None, 24)
            for a in (-42, 42):
                for b in (-23, 23):
                    p.turn((x + a, y + b, 400.2), [(6, -.4), (6, .8), (5, 2.2), (2.8, 3.1), (0, 3.3)], CHROME, down, 12)
        for y in (-450, 450):                   # a rubber glide, moulded in one piece around the tube
            body = soft([(-24, 0), (-24, 13), *arc((0, 40), 20.6, 218, -38, 18), (24, 13), (24, 0)], [3, 7, 9, *[0] * 17, 9, 7, 3], 3, True)
            p.slab((x, y, 0), body, 64, 3, RUBBER, turned(x=90))
    for side in (-1, 1):
        p.tube([(side * 80, 0, 677), (side * 1360, 0, 677)], 13, STEEL, 20)
        for x, way in ((80, -1), (1360, 1)):
            p.turn((side * x, 0, 677), [(12, -4), (13.6, -4), (13.8, 0), (12.6, 2.2), (9, 3), (0, 3)], RUBBER, turned(y=90 * side * way), 20)
    for y in (-270, 270):                       # the hinge that lets the two halves fold up
        for side in (-1, 1):
            p.slab((side * 41, y, 688), oblong(72, 96, 12, 4), 3.6, 1.2, STEEL)
        for k in range(5):
            p.turn((0, y - 46.4 + 18.6 * k, 684), [(0, 0), (7, 0), (7.8, .8), (7.8, 17.4), (7, 18.2), (0, 18.2)], STEEL, Y, 18)
        for a in (-56, 56):
            for b in (-30, 30):
                p.turn((a, y + b, 686.4), [(6, -.4), (6, .8), (5, 2.2), (2.8, 3.1), (0, 3.3)], CHROME, down, 12)


# ---------- the globe ----------

# The made-up map: longitude, latitude, half the width and height in degrees, its wobble, and whether it is dry.
LANDS = [(58, 28, 40, 26, 0, False), (74, -24, 20, 28, 2, False), (168, 20, 46, 30, 4, True), (205, -30, 24, 17, 1, False),
         (292, 34, 38, 22, 3, False), (302, -20, 26, 27, 5, True), (252, 4, 9, 7, 0, False), (126, -8, 8, 10, 2, False)]


@draw('desk_globe')
def desk_globe(p: Prop):
    """A schoolroom globe: raised land on a printed sea. It turns on brass pins in a wooden arm with a scale."""
    sea, green, sand, ice, wood = '#5BA3C9', '#8CB45E', '#D9B26A', '#F7F4EA', '#A66E3E'
    shallow, print_, brass, ink = ('#83C0DB', 'paper'), ('#4289B2', 'paper'), ('#D2A84A', 'brass'), ('#4A3323', 'paper')
    middle, big = Vector((0, 0, 235)), 148.6

    def on(lon, lat, up=0.0):
        a, b = radians(lon), radians(lat)
        return middle + Vector((cos(b) * cos(a), cos(b) * sin(a), sin(b))) * (big + up)

    def skin(rings, paint):
        """A cap over rings that shrink towards its middle, up to a last point. A ring may have half the points of the one before."""
        bm = bmesh.new()
        rows, top = [[bm.verts.new(q) for q in ring] for ring in rings[:-1]], bm.verts.new(rings[-1])
        for a, b in zip(rows, rows[1:]):
            for i in range(len(b)):
                if len(a) == len(b):
                    bm.faces.new((a[i - 1], a[i], b[i], b[i - 1]))
                else:
                    bm.faces.new((a[2 * i - 2], a[2 * i - 1], b[i - 1]))
                    bm.faces.new((b[i - 1], a[2 * i - 1], b[i]))
                    bm.faces.new((a[2 * i - 1], a[2 * i], b[i]))
        for i in range(len(rows[-1])):
            bm.faces.new((rows[-1][i - 1], rows[-1][i], top))
        p.add(bm, paint=paint)

    reach = lambda a, w: 1 + .20 * sin(2 * a + w) + .13 * sin(3 * a + 2 * w) + .07 * sin(5 * a + w)      # the coast, around the middle of a land

    def dry(lon, lat):
        """Well inside a land, where nobody sees the sea."""
        for x, y, wide, high, wobble, _ in LANDS:
            a, b = ((lon - x + 180) % 360 - 180) / wide, (lat - y) / high
            if hypot(a, b) < .95 * reach(atan2(b, a), wobble):
                return True

    p.moving = 'globe'
    # The sea, with a printed line at every 30 degrees. The lines are part of its skin, so nothing can flicker.
    thin = lambda line, lat=0.0: [line - degrees(.55 / big / cos(radians(lat))), line + degrees(.55 / big / cos(radians(lat)))]
    lats = [-79, -73.5, -67.5]
    for line in (-60, -30, 0, 30, 60):
        lats += [line - .36, line + .36] if line == 0 else thin(line)
        lats += [line + 7.5 * k for k in (1, 2, 3)] if line < 60 else [67.5, 73.5, 79]
    bm, rows = bmesh.new(), []
    for lat in lats:
        rows.append([(bm.verts.new(on(lon, lat)), dry(lon, lat)) for line in range(0, 360, 30) for lon in (*thin(line, lat), line + 7.5, line + 15, line + 22.5)])
    for i in range(1, len(rows)):
        for j in range(60):
            corners = rows[i - 1][j - 1], rows[i - 1][j], rows[i][j], rows[i][j - 1]
            if not all(hidden for _, hidden in corners):
                bm.faces.new([v for v, _ in corners]).material_index = j % 5 == 1 or lats[i] - lats[i - 1] < 1
    p.add(bm, faces=lambda f: print_ if f.material_index else sea)

    for lon, lat, wide, high, wobble, desert in LANDS:
        n = 64 if wide > 15 else 32
        turn_ = [k * tau / n for k in range(n)]
        ring = lambda share, up, step=1: [on(lon + wide * reach(a, wobble) * share * cos(a), lat + high * reach(a, wobble) * share * sin(a), up) for a in turn_[::step]]
        coast, tall = ring(1, 0), 1.9 if (lon, lat) == (302, -20) else 1.4       # that one lies over its neighbour
        inland = [(q - middle).cross(coast[(i + 1) % n] - coast[i - 1]).normalized() for i, q in enumerate(coast)]
        beside = lambda d, up: [middle + (q + way * d - middle).normalized() * (big + up) for q, way in zip(coast, inland)]
        p.loft([beside(-6.4, -.4), beside(-6, .3), beside(1, .3)], shallow, caps=False)
        inner = [ring(.8, tall, 2), ring(.58, tall, 2), ring(.36, tall, 4), ring(.17, tall, 8)] if n == 64 else [ring(.6, tall, 2), ring(.28, tall, 4)]
        skin([beside(0, -.4), beside(.5, tall * .55), beside(1.6, tall * .92), beside(3.4, tall), *inner, on(lon, lat, tall)], sand if desert else green)

    for side in (-1, 1):                        # the ice, and the brass washers that the pins run in
        edge = lambda d, up: [on(side * k * 9, side * (75 + d + sin(k * pi / 4) + .7 * sin(k * pi * .15 + 1)), up) for k in range(40)]
        skin([edge(-.2, -.4), edge(0, .5), edge(.5, .95), edge(1.4, 1.1), [on(side * k * 18, side * 82, 1.1) for k in range(20)], on(0, side * 90, 1.1)], ice)
        p.turn(middle, [(11, big - .6), (11, big + 1.4), (10, big + 2.2), (6, big + 2.5), (5.4, big + 3.6), (0, big + 3.6)], brass, turned(x=0 if side > 0 else 180), 24)

    p.moving = ''
    p.turn((0, 0, 0), [(0, 0), (90, 0), (94, 1.4), (95, 4.6), (95, 9), (93.8, 12), (90.6, 13.6), (87.6, 13.4), (86, 12.2), (83, 13.4), (72, 18.2), (56, 23), (40, 27.2), (26, 31), (0, 31)], wood)
    p.turn((0, 0, 0), [(27, 29), (23, 32.6), (20.6, 36.6), (20.4, 38.6), (22.6, 39.6), (23.6, 42), (22.8, 44.4), (19.8, 45.6), (16.8, 47.4), (14.8, 51), (14.6, 55), (0, 55)], wood, None, 32)
    p.turn((0, 0, 0), [(14, 53), (16, 53.4), (16.6, 54.6), (16.6, 61.4), (15.8, 62.6), (0, 63)], brass, None, 28)

    # The arm: a flat bow of wood with round ends, and a printed scale on both of its sides. Real brass would mirror the dark
    # room there, and hide the marks.
    low, high, half, scale = 161.4, 174.4, 6.5, ('#E0BC66', 'paper')
    bow = lambda x, r, a: middle + Vector((x, r * cos(a), r * sin(a)))
    ends = [(d / 168, sqrt(max(.04, half * half - d * d))) for d in (6.5, 6, 4.8, 2.8)]
    spots = [(-pi / 2 - a, w) for a, w in ends] + [(radians(-90 + 6 * k), half) for k in range(31)] + [(pi / 2 + a, w) for a, w in ends[::-1]]
    p.loft([[bow(x * w / half, (low + high) / 2 + r, a) for x, r in oblong(2 * half, high - low, 1.8, 2)] for a, w in spots], wood)
    for side in (-1, 1):
        x = side * (half + .06)
        p.sheet([[bow(x, r, radians(-81 + 6 * k)) for k in range(28)] for r in ((171.8, 164.2) if side > 0 else (164.2, 171.8))], scale)
        for k in range(-16, 17):                # a mark for every 5 degrees, a long one for every 30
            a, long, wide = radians(5 * k), 5.6 if k % 6 == 0 else 3.8 if k % 2 == 0 else 2.2, (.75 if k % 6 == 0 else .5) / 168
            p.sheet([[bow(x + side * .04, r, a + b) for b in (-wide, wide)] for r in ((164.6 + long, 164.6) if side > 0 else (164.6, 164.6 + long))], ink)
    p.turn((0, 0, 0), [(3.6, 384), (3.6, 391.6), (6, 392.4), (6.4, 393.4), (6.4, 395), (5.6, 396), (0, 397)], brass, None, 18)
    p.turn((0, 0, 0), [(0, 408), (5, 408), (5, 410.2), (4.4, 411), (3.7, 412.6), (2.2, 413.7), (0, 414)], brass, None, 18)
    p.turn((0, 0, 0), [(6.4, 72), (6.4, 75.6), (5.8, 77), (3.6, 78), (3.6, 86)], brass, None, 18)
    p.moving = None


# ---------- the speaker's stand ----------

def inset(outline, d):
    """An outline with its sides moved inwards. d: how far, for each side. Side i starts at corner i."""
    lines = []
    for i, a in enumerate(outline):
        way = (outline[(i + 1) % len(outline)] - a).normalized()
        lines.append((a + Vector((-way.y, way.x)) * d[i], way))
    return [a + u * ((b - a).cross(w) / u.cross(w)) for (a, u), (b, w) in zip(lines[-1:] + lines, lines)]


@draw('lectern')
def lectern(p: Prop):
    """A speaker's stand from a joiner's shop: four framed panels on a plinth, a sloping desk, and the boat on its front."""
    oak, dark, brass = '#A66E3E', '#6E4726', ('#D2A84A', 'brass')
    ring = lambda w, d, r, z, y=0.0: [(a, b + y, z) for a, b in oblong(w, d, r, 8)]
    p.loft([ring(472, 352, 28, 0), ring(472, 352, 28, 7), ring(492, 372, 37, 7), ring(498, 378, 39, 9), ring(500, 380, 40, 12), ring(500, 380, 40, 30), ring(498, 378, 39, 34), ring(492, 372, 36, 37),
            ring(486, 366, 33, 38), ring(478, 358, 29, 38.4), ring(470, 350, 25, 40), ring(462, 342, 21, 43.4), ring(456, 336, 18, 45)], dark)

    # The body. Each side is a frame of flat boards around a panel that lies 8 mm deeper. The front and the back cover the edges
    # of the two sides, as a joiner does it.
    deep, wide, high = 8, (150, 190, 186.6), (45, 1045, 960)
    corner = lambda x, y: [Vector((x * wide[0], y * 100, high[0])), Vector((x * (wide[1] if y < 0 else wide[2]), y * 130, high[1] if y < 0 else high[2]))]
    core = [[corner(x, y)[k] - Vector((x * deep, y * deep, 0)) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for k in (0, 1)]
    p.loft(core, oak)
    for a, b in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
        (low, top), (low2, top2) = corner(*a), corner(*b)
        along = (low2 - low).normalized()
        out = along.cross(top - low).normalized()
        turn = Matrix((along, out.cross(along), out)).transposed()
        foot = (low + low2) / 2
        flat = [(turn.transposed() @ (q - foot)).xy for q in (low, low2, top2, top)]
        side = a[0] == b[0]
        flat = inset(flat, (0, deep if side else 0, 0, deep if side else 0))
        gap = inset(flat, (72, 34 if side else 40, 86, 34 if side else 40))
        p.slab(foot - out * deep / 2, flat, deep, 2, oak, turn, [gap])
        put = lambda q, z, foot=foot, turn=turn: foot + turn @ Vector((q[0], q[1], z))
        p.loft([[put(q, z) for q in inset(gap, [d] * 4)] for d, z in ((-1, -2.6), (2.4, -2), (5, -2.6), (7, -4), (8, -5.4), (9.6, -6), (10.6, -6.6), (11, -8.2))], dark, caps=False)
        if a == (-1, -1):
            front, face = put, turn
    p.loft([ring(338, 238, 9, 44), ring(338, 238, 9, 64), ring(336, 236, 8, 67), ring(331, 231, 6, 69), ring(324, 224, 5, 70), ring(318, 218, 4, 73), ring(314, 214, 3, 78), ring(311, 211, 2, 80), ring(294, 194, 2, 81)], dark)

    # The sign on the front: a dark board, a plate held by four brass screws, and the boat, folded from one sheet.
    y = 575.3
    for w, h, r, levels, paint in ((230, 200, 30, ((1, -8), (0, -6), (0, 6), (.7, 8.4), (2.4, 10.3), (5, 11), (9, 11)), dark), (212, 182, 22, ((0, 10), (0, 12.6), (.5, 13.4), (1.4, 13.8), (5, 13.8)), '#4F8C94')):
        p.loft([[front((a, y + b), z) for a, b in oblong(w - 2 * d, h - 2 * d, r - d, 8)] for d, z in levels], paint)
    for a in (-92, 92):
        for b in (-77, 77):
            p.screw(front((a, y + b), 13.6), 5, brass, face @ turned(z=a * 3 + b))
    fold = lambda *points: soft([(a * 160, b * 160 - 45) for a, b in points], 2.4, 3, closed=True)
    for s, hull, sail in ((-1, '#FBF6E8', '#E7DFC8'), (1, '#E7DFC8', '#CFC5AB')):
        p.slab(front((0, y), 15.4), fold((0, .15), (s * .235, .15), (0, .62)), 3, .8, sail, face @ turned(y=s * 5))
        p.slab(front((0, y), 19), fold((0, 0), (s * .3, 0), (s * .5, .27), (s * .2, .22), (0, .27)), 3.4, .9, hull, face @ turned(y=s * 3.4))

    # The desk slopes towards the speaker. A step in its lip holds the book, and a pen has its own groove.
    p.stand((0, 0, 1020), turned(x=-18))
    p.loft([ring(w, d, r, z, 11.5) for w, d, r, z in ((366, 262, 2, -58), (386, 280, 3, -57), (390, 284, 4, -54), (391, 285, 5, -46), (394, 288, 6, -42), (402, 296, 9, -36), (412, 306, 12, -31), (418, 312, 14, -27), (420, 314, 14, -18))], dark)

    roll = [(-7 + 7 * cos(a), z + 7 * sin(a)) for z, start in ((-13, -90), (5, 0)) for a in [radians(start + 18 * k) for k in range(6)]]
    top = [ring(560 + 2 * o, 420 + 2 * o, 18 + o, z) for o, z in roll] + [ring(504 - 2 * d, 382 - 2 * d, 10 - d, z, 9) for d, z in ((-3, 12), (0, 12), (.8, 11.1), (2, 10.4), (3.4, 10.4), (4.6, 11.1), (5.4, 12), (8, 12))]
    pen = [[(a, b + 162, z) for a, b in oblong(250 + 2 * o, 14 + 2 * o, 7 + o, 6)] for o, z in ((4, 12), (1, 12), (.3, 11.7), (0, 11), (-.6, 9.4), (-2, 7.8), (-4, 6.9), (-6, 6.6))]
    bm = bmesh.new()
    top, pen = [[[bm.verts.new(q) for q in row] for row in rows] for rows in (top, pen)]
    for rows in (top, pen):
        for one, two in zip(rows, rows[1:]):
            for i in range(len(one)):
                bm.faces.new((one[i - 1], one[i], two[i], two[i - 1]))
    bm.faces.new(top[0])
    bm.faces.new(pen[-1])
    bmesh.ops.triangle_fill(bm, edges=[bm.edges.get((row[i - 1], row[i])) for row in (top[-1], pen[0]) for i in range(len(row))], use_beauty=True)
    p.add(bm, paint=dark)
    p.slab((0, 197, 0), soft([(-258, 6), (258, 6), (258, 24), (222, 24), (200, 36), (-200, 36), (-222, 24), (-258, 24)], [0, 0, 9, 16, 16, 16, 16, 9], 6, True), 20, 5, dark, turned(x=90), steps=4)
    p.stand()


# ---------- the radiator ----------

@draw('radiator')
def radiator(p: Prop):
    """An old school radiator: eleven sections of cast iron, screwed together at their hubs. It stands on four feet, and has a valve
    and a pipe at one end."""
    cream, dark, brass = '#F0EAD8', '#4A5055', ('#D2A84A', 'brass')

    # A section is one tube in a long loop: up behind, over the top, down in front. In the middle it is a little slimmer. The seam of
    # the mould runs around its outside. The round tops get more steps than the ends near the floor, because people look at the tops.
    loop = [(27, z, 0, w) for z, w in ((190, 33), (325, 31.6), (460, 33))] + [(27 * cos(a), 535 + 27 * sin(a), a, 36) for a in [k * pi / 12 for k in range(13)]]
    loop += [(-27, z, pi, w) for z, w in ((460, 33), (325, 31.6), (190, 33))] + [(27 * cos(a), 115 + 27 * sin(a), a, 36) for a in [pi + k * pi / 8 for k in range(9)]]
    bend = lambda v: copysign(abs(v) ** .82, v)
    lean = lambda t: atan((2.1 * tan(radians(t))) ** .85)           # the place on its outline where the skin leans t degrees
    side = [lean(t) for t in (15, 30, 45, 60, 75)] + [pi / 2] + [pi - lean(t) for t in (60, 30)] + [pi]
    skin = [(17.1, -.1), (17.1, -.045), (17.9, 0), (17.1, .045), (17.1, .1), *[(17.2 * bend(cos(a)), bend(sin(a))) for a in side + [tau - a for a in side[-2::-1]]]]
    for i in range(11):
        x = -500 + 100 * i
        p.loft([[(x + w * across, -60 + y + deep * cos(a), z + deep * sin(a)) for deep, across in skin] for y, z, a, w in loop], cream, closed=True)

    lie = lambda way: turned(y=90 * way)
    for z in (130, 520):                        # the hubs: a boss on each section, and a ring where two of them meet
        line = [(r, -500 + 100 * i + x) for i in range(11) for r, x in ((20, -48.6), (20, -39.4), (26, -39), (27.4, -37), (27.4, 37), (26, 39), (20, 39.4), (20, 48.6), (22, 50))]
        p.turn((0, -60, z), [(0, -539), *line[2:-3], (0, 539)], cream, X, 18)
    for way, z in ((-1, 130), (-1, 520), (1, 520)):       # three of the four ends are closed with a plug
        p.turn((way * 538, -60, z), [(17, 0), (17, 7), (14.6, 9.4), (0, 9.4)], cream, lie(way), 6)
    p.turn((-546, -60, 520), [(5.4, 0), (5.4, 3), (4.4, 4), (0, 4)], brass, lie(-1), 14)       # lets the air out
    p.box((-552, -60, 520), (6, 5, 5), .8, brass)

    for x in (-400, 400):
        for s in (-1, 1):
            p.loft([[(x + a * cos(k * tau / 24), -60 + s * (27 + out) + b * sin(k * tau / 24), z) for k in range(24)] for z, a, b, out in
                    ((0, 21, 12.5, 2), (1.4, 23.4, 14.8, 2), (5, 24.6, 15.8, 2), (10, 24, 15.2, 2), (16, 20.6, 12.8, 1.6), (24, 17.8, 11, .6), (38, 16.6, 10.4, -.8), (54, 17.8, 11, -2),
                     (70, 21, 12.4, -3), (104, 24, 13, -3))], cream)

    # The valve: a nut on the hub, the body, a hand wheel on its spindle, and the pipe that comes out of the floor.
    x, y = 576, -60
    p.turn((538, y, 130), [(0, 0), (17, 0), (17, 5), (15, 6.6), (0, 6.6)], cream, lie(1), 6)
    p.turn((546, y, 130), [(0, 0), (19, 0), (21, 1.6), (21, 11.4), (19, 13), (0, 13)], brass, lie(1), 6)
    p.turn((540, y, 130), [(13, 0), (13, 26)], dark, lie(1), 20)
    p.turn((x, y, 0), [(0, 93), (15, 93), (16, 94), (16, 99), (14.6, 101), (13.6, 104), (15.4, 109), (18.6, 116), (20.4, 124), (20.6, 132), (19.2, 141), (16, 148), (13, 151.4), (13, 153), (0, 153)], dark, None, 28)
    p.turn((x, y, 152), [(0, 0), (13.4, 0), (15, 1.4), (15, 10.6), (13.4, 12), (8, 12.4), (7, 16), (0, 16)], brass, None, 6)
    p.turn((x, y, 0), [(5, 164), (5, 182)], CHROME, None, 14)
    wheel = [((21.6 + 1.9 * cos(8 * a)) * cos(a), (21.6 + 1.9 * cos(8 * a)) * sin(a)) for a in [k * tau / 64 for k in range(64)]]
    p.loft([[(x + a * k, y + b * k, z) for a, b in wheel] for k, z in ((.36, 176), (.5, 178), (.82, 180), (.95, 181.6), (1, 185), (1, 189), (.96, 192), (.86, 193.4), (.74, 193), (.6, 191), (.42, 190.4))], dark)
    p.turn((x, y, 190), [(7, -1), (7, 1.6), (6, 2.8), (3, 3.8), (0, 4)], brass, None, 20)
    p.turn((x, y, 0), [(12, 3), (12, 88)], cream, None, 24)
    p.turn((x, y, 80), [(0, 0), (15, 0), (17, 1.6), (17, 12), (15, 13.6), (0, 13.6)], brass, None, 6)
    p.turn((x, y, 0), [(0, 0), (24, 0), (24, 1.6), (22.6, 3.4), (18, 5.4), (14, 6.6), (13, 8.6), (11, 9.2)], cream, None, 28)
