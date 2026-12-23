"""The school's kitchen: the range and its canopy, the food on the servery, a chopping board, bowls, trays and spoons."""
from math import cos, hypot, pi, radians, sin, tau

import bmesh
from mathutils import Vector

from . import draw
from .kit import Piece, Prop, arc, curve, oblong, soft, turned


# ---------- sheet with round corners ----------

def hoop(w, d, r, steps=4):
    """The points round an oblong, anticlockwise. A point beside each bend keeps the straight sides flat in the light."""
    if max(w, d) / 2 - r < .05:                                 # a circle, with as many points
        n = 4 * (steps + 3)
        return [(r * cos(tau * k / n), r * sin(tau * k / n)) for k in range(n)]
    out = []
    for x, y, a in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        long = (d - 2 * r, w - 2 * r) if a % 180 == 0 else (w - 2 * r, d - 2 * r)
        one, two = (min(2.5, max(0, k) * .3) for k in long)
        bend, c, s = arc((x * (w / 2 - r), y * (d / 2 - r)), r, a, a + 90, steps), cos(radians(a)), sin(radians(a))
        out += [(bend[0][0] + s * one, bend[0][1] - c * one), *bend, (bend[-1][0] - c * two, bend[-1][1] - s * two)]
    return out


def loops(size, r, line, at=(0, 0), steps=4):
    """Rings for loft() or press(): a line of (inset, height) points that runs round an oblong of this size."""
    return [[(at[0] + x, at[1] + y, z) for x, y in hoop(size[0] - 2 * i, size[1] - 2 * i, max(r - i, .3), steps)] for i, z in line]


def firm(points, r, steps=3, beside=2.5, closed=False):
    """As soft(), with a point beside each bend, so that what lies between two bends stays flat in the light."""
    line, out = soft(points, r, steps, closed), []
    for a, b in zip(line, line[1:] + line[:1] if closed else line[1:]):
        out.append(a)
        far = hypot(b[0] - a[0], b[1] - a[1])
        if far > 4 * beside:
            out += [tuple(u + (v - u) * k for u, v in zip(a, b)) for k in (beside / far, 1 - beside / far)]
    return out if closed else out + line[-1:]


def ring(w, d, r, x, y, z, steps=4):
    """One ring for loft() or press(): an oblong around (x, y) at a height."""
    return [(x + a, y + b, z) for a, b in hoop(w, d, r, steps)]


def press(bm, paints, flat, *parts):
    """Adds a flat face of sheet to bm, with rims and hollows. parts: (rings, paint, floor). Each starts with a ring in the flat face, and goes
    out over the edge, or down into a hollow. paint: one, or a list with one for each band. floor: the paint of the face that closes it, or None.
    paints: the list that keeps the order."""
    def tone(paint):
        if paint not in paints:
            paints.append(paint)
        return paints.index(paint)
    edges = []
    for rings, paint, floor in parts:
        rows = [[bm.verts.new(q) for q in line] for line in rings]
        for i, (a, b) in enumerate(zip(rows, rows[1:])):
            for j in range(len(a)):
                bm.faces.new((a[j - 1], a[j], b[j], b[j - 1])).material_index = tone(paint[i] if isinstance(paint, list) else paint)
        if floor is not None:
            bm.faces.new(rows[-1]).material_index = tone(floor)
        edges += [bm.edges.get((rows[0][j - 1], q)) or bm.edges.new((rows[0][j - 1], q)) for j, q in enumerate(rows[0])]
    for f in bmesh.ops.triangle_fill(bm, edges=edges, use_beauty=True)['geom']:
        if isinstance(f, bmesh.types.BMFace):
            f.material_index = tone(flat)


def put(p, bm, paints, at=(0, 0, 0), turn=None):
    """Adds what press() made. An open sheet is seen from above."""
    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=1e-3)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.normal_update()
    if any(e.is_boundary for e in bm.edges) and sum(f.normal.z * f.calc_area() for f in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=list(bm.faces))
    p.add(bm, at, 0, turn, lambda f: paints[f.material_index])


# ---------- the lunch trays ----------

TRAY, HOLLOW = '#7FB7B5', '#6BA3A4'
HOLLOWS = [((-70, -42.5), (200, 155)), ((110, -55), (120, 130)), ((110, 75), (120, 90)), ((-70, 87.5), (200, 65))]      # middle, size
# The edge of the tray, from its flat face over the rolled rim to the underside: how far from the outside, how high.
RIM = [(13.4, 20.2), (11.6, 20.3), (9.4, 21.1), (7.4, 21.8), (5.4, 22), (3, 21.4), (1, 19.8), (0, 17.6), (.4, 15.6), (1.8, 14.4), (3.6, 14.4), (5, 15.4), (6.4, 16.8), (9, 17.4)]


def tray(p, under=True):
    """A tray moulded in one piece: a rolled rim, four hollows with soft lips, and a ring that a cup stands in. The food lies as deep as before."""
    bm, paints = bmesh.new(), []
    lip = [(-5.4, 20.2), (-3.4, 20.2), (-1.4, 19.8), (.3, 18.7), (1.4, 16.8)]
    wall = [(1.4, 16.8), (5.2, 9.8), (6.6, 7.8), (8.8, 6.5), (11.6, 6), (15, 6)]
    parts = [(loops((380, 280), 35, RIM, steps=6), TRAY, None)]
    for at, size in HOLLOWS:
        parts.append((loops(size, 22, lip, at, 5), TRAY, None))
    press(bm, paints, TRAY, *parts)
    for at, size in HOLLOWS:                                    # the walls join the lips where both are steep
        rows = [[bm.verts.new(q) for q in ring] for ring in loops(size, 22, wall, at, 5)]
        if HOLLOW not in paints:
            paints.append(HOLLOW)
        for a, b in zip(rows, rows[1:]):
            for j in range(len(a)):
                bm.faces.new((a[j - 1], a[j], b[j], b[j - 1])).material_index = paints.index(HOLLOW)
        bm.faces.new(rows[-1]).material_index = paints.index(HOLLOW)
    if under:                                                   # the hollows show from below, each on a low foot
        belly = [(-7, 17.4), (-4.6, 17.4), (-2.8, 16.2), (-1.6, 14), (2.4, 6.6), (3.8, 4.2), (6.4, 2.8), (10.4, 2.6), (11.4, .7), (12.8, 0), (15.4, 0), (16.8, .7), (17.8, 2.6), (20.4, 2.6)]
        press(bm, paints, TRAY, (loops((380, 280), 35, [RIM[-1], (12, 17.4)][::-1], steps=6), TRAY, None), *[(loops(size, 22, belly, at, 3), HOLLOW, HOLLOW) for at, size in HOLLOWS])
    put(p, bm, paints)
    p.turn((*HOLLOWS[2][0], 0), [(38.6, 5.8), (37.4, 6.8), (35.8, 7.6), (33.8, 7.6), (32.2, 6.8), (31, 5.8)], HOLLOW, n=48)


@draw('lunch_tray')
def lunch_tray(p: Prop):
    """The tray of a school lunch."""
    tray(p)


@draw('tray_stack')
def tray_stack(p: Prop):
    """Eight trays, put down by hand and so not quite straight. Of the lower ones only the rims show."""
    dark = '#3B6E76'
    for k, (x, y, turn) in enumerate(((1.6, -1, .9), (-2.4, 1.8, -.7), (2.6, 1.4, -1.4), (-1, -2.4, .5), (1.4, 2, 1.5), (-2.6, -.6, -.4), (1.8, -1.6, .8))):
        p.stand((x, y, 16 * k), turned(z=turn))
        p.loft(loops((380, 280), 35, [(42, 20.2), *RIM[:13]], steps=6)[::-1], TRAY, caps=False)
        p.loft(loops((380, 280), 35, [RIM[12], (11, 17.4), (16, 16), (24, 1), (32, 0)], steps=6)[::-1], dark, caps=False)
    p.stand((-2.4, 2.4, 112), turned(z=-.6))
    tray(p, under=False)
    p.loft(loops((380, 280), 35, [RIM[12], (11, 17.4), (16, 16), (24, 1), (32, 0)], steps=6)[::-1], dark, caps=False)
    p.stand()


# ---------- bowls and spoons ----------

@draw('bowl_stack')
def bowl_stack(p: Prop):
    """Five soup bowls in one another, each with a foot, a thick lip and the school's thin line under it. The top one is empty."""
    foot = [(0, 3), (27, 3), (29, .4), (32.6, 0), (34, 1.4), (34, 6.4), (36, 8.6), (46, 15)]
    wall = [(55.6, 27.4), (62.6, 44)]
    lip = [(66.2, 58.6), (67.4, 61.8), (68.8, 64.6), (70.7, 66.6), (71, 69), (69.6, 71), (67.2, 70.4), (65.7, 67)]
    well = [(64.6, 60), (60.8, 46.4), (53.4, 33.4), (43, 24.6), (31, 20.2), (27, 21), (25, 20.2), (0, 19.4)]
    line = 0 if p.plain else ('#4F8C94', 'china')
    for k, (x, y) in enumerate(((0, 0), (.7, -.4), (-.6, .5), (.3, .7), (-.4, -.3))):            # nobody stacks them quite straight
        before, after = foot + wall if k == 0 else wall, well if k == 4 else [(52.5, 42)]        # what the next bowl hides stays out
        p.turn((x, y, 17 * k), before + lip + after, [0] * len(before) + [line] + [0] * (len(lip) + len(after)), n=44)


def spoon(p, at, lean, turn, long, back=False):
    """A tablespoon struck from one sheet: a flat handle, a round neck and a hollow bowl. It stands on its handle, and leans.
    lean, turn: degrees outwards and round the pot. back: it shows its back to the outside."""
    p.stand(at, turned(z=turn) @ turned(y=lean) @ turned(z=180 if back else 0))
    # how far along, half as wide, how hollow, how thick, how far the sheet bows out
    line = curve([(0, 5.2, 0, 1.6, 0), (3, 7, 0, 1.7, 0), (14, 7.6, .4, 1.9, 0), (60, 5.4, .6, 2.1, .6), (long - 26, 3.4, .3, 3, 1.4), (long - 4, 3.3, 0, 3.4, .8), (long + 4, 5.6, .6, 2.8, 0),
                  (long + 13, 14.2, 4, 1.9, -.8), (long + 24, 18.3, 6.4, 1.7, -1), (long + 34, 17.2, 6, 1.7, -.6), (long + 42, 12.4, 3.6, 1.7, .4), (long + 46, 6.6, 1.4, 1.7, 1), (long + 47.6, 1.2, .1, 1.5, 1.2)], 3)
    rings = []
    for z, w, deep, thick, bow in line:
        across = [-1, -.9, -.62, -.25, .25, .62, .9, 1]
        front = [(bow - deep * (1 - u * u) + thick * .5 * (1 - u ** 8), w * u, z) for u in across]
        rear = [(bow - deep * (1 - u * u) - thick * .5 * (1 - u ** 8), w * u, z) for u in across[1:-1][::-1]]
        rings.append(front + rear)
    p.loft(rings, '#DDE3E6')
    p.stand()


@draw('cutlery_pot')
def cutlery_pot(p: Prop):
    """A steel pot with a rolled rim and round holes, so that wet spoons dry. Four tablespoons stand in it."""
    steel, dark = '#AEB7BD', ('#3F474C', 'steel')
    p.turn((0, 0, 0), [(0, 1.4), (30.4, 1.4), (32.6, 0), (35, .5), (36.4, 2.4), (36.7, 5), (37, 12), (38, 13.4), (38.4, 15), (38, 16.6), (37.2, 18), (38.4, 68), (39.4, 69.4), (39.8, 71), (39.4, 72.6), (38.6, 74),
                       (38.8, 82), (40.2, 83), (41.4, 85), (41.4, 87.4), (40.2, 89.4), (38.2, 90), (36.8, 88.6), (36.2, 85), (35, 14), (33.6, 11.2), (30, 10), (0, 10)], steel, n=48)
    for row, z in enumerate((32, 54)):
        for k in range(10):
            a = 36 * k + 18 * row
            r = 37.5 + .024 * (z - 32)
            p.turn((r * cos(radians(a)), r * sin(radians(a)), z), [(6.7, -.7), (6.2, .5), (5.4, .8), (4.7, .5), (4.4, .25), (0, .25)], [steel] * 4 + [dark], turned(z=a) @ turned(y=90), n=16)
    for k, (up, back) in enumerate(((131, False), (141, True), (151, False), (131, False))):
        a = 90 * k + 17
        spoon(p, (16 * cos(radians(a)), 16 * sin(radians(a)), 10), 3.5, a, up, back)


# ---------- carrots on a board ----------

CARROT, GREEN = '#E58B3A', '#5E9E5A'


def carrot(p, long):
    """A carrot that lies along x: a round shoulder, rings in its skin, a thin root, and a tuft of leaves at the thick end."""
    body = [(-.5, 4), (0, 9), (1.4, 13), (4, 15.8), (8, 17), (14, 17.2)]
    for share, r in ((.2, 16.2), (.31, 14.9), (.43, 13.2), (.56, 11.2), (.7, 8.7), (.83, 6)):
        body += [(long * share - 2, r + .15), (long * share, r - .7), (long * share + 2, r - .1)]
    body += [(long * .91, 4.3), (long * .955, 3.2), (long * .985, 1.9), (long, 1), (long + 9, .6)]
    p.tube([(x, 0, 0) for x, _ in body], [r for _, r in body], CARROT, n=18)
    p.turn((-.4, 0, 0), [(6.4, 0), (6, 2.4), (4, 3.4), (0, 3.6)], GREEN, turned(y=-90), n=12)
    for side, up, far in ((-17, 2, 33), (-9, 9, 41), (0, 1, 45), (9, 8, 40), (18, 3, 31)):
        stalk = curve([(0, side * .16, 1), (-far * .45, side * .55, 1 + up * .7), (-far * .8, side, up)], 4)
        p.tube(stalk, [1.9 - .1 * i for i in range(len(stalk))], GREEN, n=6)
        for share, out, big in ((.44, -1, .85), (.56, 1, .95), (.72, -1, 1), (.92, 0, 1.15)):
            q = stalk[min(int(share * len(stalk)), len(stalk) - 1)]
            p.ball((q.x - 3.4 * big, q.y + out * 4.4 * big, q.z + .8), (6.2 * big, 3.5 * big, 2.2), GREEN, n=8, turn=turned(z=-out * 34 - side))


@draw('chopping_board')
def chopping_board(p: Prop):
    """A board glued from light and dark strips, with a groove for the juice. Three carrots lie on it, and the slices of a fourth."""
    bm, paints = bmesh.new(), []
    edge = [(8, 18), (4.2, 18), (2, 17.4), (.6, 16), (0, 13.8), (0, 4.2), (.6, 2), (2, .6), (4.2, 0), (8, 0)]
    groove = [(12.6, 18), (13.8, 17.6), (14.6, 16.6), (15.6, 15.2), (17.4, 14.3), (19.6, 14.3), (21.4, 15.2), (22.4, 16.6), (23.2, 17.6), (24.4, 18)]
    press(bm, paints, 0, (loops((420, 280), 30, edge, steps=6), 0, 0), (loops((420, 280), 30, groove, steps=6), 0, 0))
    seams = (-82, -52, 52, 82)
    for y in seams:
        bmesh.ops.bisect_plane(bm, geom=list(bm.verts) + list(bm.edges) + list(bm.faces), dist=1e-4, plane_co=(0, y, 0), plane_no=(0, 1, 0))
    for f in bm.faces:
        f.material_index = sum(f.calc_center_median().y > y for y in seams) % 2
    put(p, bm, ['#D9B07A', ('#BC8A4E', 'pine')])
    for x, y, turn, long in ((-120, 45, 17.2, 170), (-100, -5, -6.9, 160), (-130, -60, 9.2, 180)):
        way = turned(z=turn)
        p.stand(way @ Vector((-long / 2, 0, 0)) + Vector((x, y, 35.4)), way)
        carrot(p, long)
    p.stand()
    core, flesh = ('#F7BE72', 'food'), ('#F0A04E', 'food')
    for k, (x, y) in enumerate(((162, -71), (94, -74), (134, -80), (134, 30), (96, 38), (57, -23), (170, -24), (57, -74), (62, 39), (102, -20), (136, -20))):
        r = 15 - .5 * (k % 4)
        p.turn((x, y, 18), [(0, .1), (r - 1.4, .1), (r - .3, .7), (r, 1.8), (r, 6.4), (r - .4, 7.5), (r - 1.4, 8), (r * .56, 8.2), (r * .5, 8.4), (0, 8.4)], [CARROT] * 6 + [flesh] + [core] * 2, n=20)


# ---------- lunch on the servery ----------

def pea(p, x, y, z, r, whole=False):
    """The upper half of a pea. Only at the foot of the heap you see the rest."""
    p.turn((x, y, z), [(r * cos(radians(a)), r * sin(radians(a))) for a in ((-60, -20, 18, 54) if whole else (-28, 14, 51))] + [(0, r)], '#7DAE55', n=10)


def peas(p):
    """A heap that fills its pan: one layer of peas over a soft green hill, and a pat of butter."""
    high = lambda x, y: 27 * max(0, 1 - abs(x / 134) ** 2.7 - abs(y / 132) ** 2.7) ** .8          # over the lowest pea
    square = [(abs(c) ** .74 * (1 if c > 0 else -1), abs(d) ** .74 * (1 if d > 0 else -1)) for c, d in ((cos(tau * j / 40), sin(tau * j / 40)) for j in range(40))]
    p.loft([[(130 * k * c, 128 * k * d, z or 21 + high(130 * k * c, 128 * k * d)) for c, d in square]
            for k, z in ((.96, 11), (.95, 19), (.9, 27), (.84, 0), (.72, 0), (.54, 0), (.33, 0), (.12, 0))], '#7DAE55')
    for r, z, far in ((127, 21.4, 0), (117.4, 30.4, 9)):        # two rows round its foot
        for (a, b), (c, d) in zip(square, square[1:] + square[:1]):
            for k in range(8):
                x, y = r * (a + (c - a) * k / 8), r * .985 * (b + (d - b) * k / 8)
                far += r * hypot(c - a, d - b) / 8
                if far > 18.8:
                    far -= 18.8
                    pea(p, x, y, z + 1.2 * sin(x), 9.5 + .4 * sin(y), True)
    for j in range(-7, 8):
        for i in range(-8, 8):
            k = 17 * j + i
            x, y = 17.6 * i + 8.8 * (j % 2) + 2.6 * sin(k * 12.9), 15.2 * j + 2.6 * sin(k * 7.3 + 1)
            if abs(x / 109) ** 2.7 + abs(y / 107) ** 2.7 < 1:
                pea(p, x, y, 20.8 + high(x, y) + 1.4 * sin(k * 4.7 + 2), 9.6 + .6 * sin(k * 3.1))
    p.box((-8, -8, 59), (46, 40, 14), 5, ('#F7E08C', 'food'), turned(x=5, y=-6, z=24), steps=3)


def roll(p, x, y, turn, big):
    """A bread roll: round, soft at its foot, with one long cut that opened in the oven. The crust stands up beside it."""
    side = [(31, 12), (37, 14.4), (40.8, 20), (41.8, 28), (40.4, 37), (36.4, 45.6), (30, 52.6), (21, 58.4), (11, 61.4), (0, 62.4)]
    side = [(r * big, 12 + (z - 12) * big) for r, z in side]
    top = lambda q: next(a[1] + (b[1] - a[1]) * (q - a[0]) / (b[0] - a[0]) for b, a in zip(side[3:], side[4:]) if q >= a[0])       # how high the crust is there
    p.stand((x, y, 0), turned(z=turn))
    p.turn((0, 0, 0), side, '#D9A05B', n=28, oval=(1.07, .94))
    lens = [(30 * cos(a), 9.5 * sin(a) * abs(sin(a)) ** .3) for a in (tau * k / 18 for k in range(18))]
    p.tube([(u, v, top(hypot(u / 1.07, v / .94)) - .3) for u, v in lens], 2.6, '#D9A05B', n=6, ref=(0, 0, 1), closed=True)
    rows = [[(29 * s, 9 * v * (1 - s * s) ** .62, top(hypot(27 * s, 8.6 * v * (1 - s * s) ** .62)) + 1.4 * (1 - v * v)) for s in (-1, -.86, -.62, -.32, 0, .32, .62, .86, 1)] for v in (-1, -.5, 0, .5, 1)]
    p.sheet(rows, ('#F4DFB2', 'bread'))
    p.stand()


@draw('serving_pans')
def serving_pans(p: Prop):
    """Three steel pans with rolled rims, let into one warm counter: carrot soup with a swirl of cream and a ladle, bread rolls, and peas with butter."""
    steel, soup = '#AEB7BD', '#E08A3C'
    bm, paints = bmesh.new(), []
    shell = [(13, 41.4), (8, 41.4), (4, 40.6), (1.2, 38.4), (0, 35), (0, 28), (.8, 26.4), (3, 26), (3.6, 25), (3.6, 9), (4.4, 7), (7, 6.2), (10, 6), (11, 5), (11, 0)]
    rim = [(-9, 41.4), (-8.8, 43.4), (-7.4, 44.8), (-5, 45.2), (-2.4, 44.8), (-.5, 43.4), (.6, 41), (4.4, 21), (5.8, 16.4), (8.4, 13.2), (12, 12), (16, 12)]
    press(bm, paints, steel, (loops((960, 360), 25, shell, steps=5), steel, None), *[(loops((290, 290), 30, rim, (x, 0), 5), steel, steel) for x in (-310, 0, 310)])
    put(p, bm, paints)
    # the soup climbs a little where it meets the pan
    bm, paints = bmesh.new(), []
    rows = loops((290, 290), 30, [(2.2, 32.6), (3.4, 31.2), (6, 30.2), (10, 30)], (-310, 0), 5)
    press(bm, paints, soup, (rows[::-1], soup, None))
    put(p, bm, paints)
    turns = [(16 + 1.2 * k, .176 * k + .6) for k in range(67)]
    p.tube([(-336 + r * cos(a), -30 + r * sin(a) * .94, 30) for r, a in turns], [1 + 5.4 * sin(pi * (k + .5) / 67) ** .6 for k in range(67)], ('#F6D9A6', 'food'), n=6, flat=.22, ref=(cos(.6), sin(.6), 0))
    ladle(p, soup)
    for k, (x, y, turn) in enumerate(((-105, -65, 18), (-33, -65, -32), (39, -65, 40), (111, -65, -12), (-70, 60, -24), (2, 60, 30), (74, 60, 6))):
        roll(p, x, y, turn, (1, .96, 1.02, .97, 1.03, .98, 1)[k])
    p.stand((310, 0, 0))
    peas(p)
    p.stand()


def ladle(p, soup):
    """A full ladle that leans on the edge of the soup pan, with a hook to hang it on."""
    steel = '#AEB7BD'
    tilt = turned(x=9)
    p.turn((-314, -8, 41), [(17, -26), (27, -17.6), (32.6, -7), (34, 0), (34.6, 1.4), (33.8, 2.2), (32.4, 1.6), (31.6, -1), (30.6, -4.6)], steel, tilt, n=32)
    p.turn((-314, -8, 41), [(31, -3.6), (28, -4.6), (3, -4.8), (0, -4.8)], soup, tilt, n=32)
    way = curve([(-311, 19, 34), (-303, 52, 68), (-291, 102, 103), (-280, 162, 136), (-272, 222, 164)], 5) + curve([(-270.6, 236, 168.6), (-269.8, 246, 167), (-269.4, 250.6, 159)], 4)
    p.tube(way, [7.4 - 1.2 * sin(pi * min(1, k / 16)) + (1.4 if k > 16 else 0) * (1 - (k - 17) / 14) for k in range(len(way))], steel, n=12, flat=.5)


# ---------- the range and its canopy ----------

STEEL, DARK, IRON = '#C3CACD', '#596268', '#33383C'
FRONT = turned(x=90)                                            # what is drawn flat stands up and looks at -y


def take_in(p, *names):
    """The knobs that the room puts on the range are parts of their own. This takes them in, so that they can be drawn too."""
    p.pieces += [Piece(o, o.matrix_local.inverted() @ p.pieces[0].frame) for o in p.pieces[0].ob.children if o.name in names]


def block(p, lo, hi, r, edge, paint):
    """A box between two corners, also for cut(). r: its upright edges. edge: the ones round its bottom and its top."""
    side = [(edge + 2.5, 0), *[(edge * (1 - sin(k * pi / 6)), edge * (1 - cos(k * pi / 6))) for k in range(4)], (0, edge + 2.5)]
    p.loft(loops((hi[0] - lo[0], hi[1] - lo[1]), r, [(i, lo[2] + z) for i, z in side] + [(i, hi[2] - z) for i, z in side[::-1]], ((lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2)), paint)


def panel(p, at, size, r, up, paint, turn):
    """A field pressed out of a sheet: it stands `up` over the place `at`, and its edge is soft."""
    p.stand(at, turn)
    p.loft(loops(size, r, [(0, -.5), (.3, up * .4), (1.4, up * .8), (3.2, up), (6, up)]), paint)
    p.stand()


def slot(p, at, w, h, turn, paint=STEEL):
    """An air slot with a pressed lip, dark inside. It lies on the sheet, so nothing has to be cut."""
    p.stand(at, turn)
    bm, paints = bmesh.new(), []
    rows = [[bm.verts.new(q) for q in line] for line in loops((w + 9, h + 9), min(w, h) / 2 + 4.1, [(0, -.4), (1.2, 1.4), (3.2, 1.6), (4.5, .3)], steps=2)]
    for a, b in zip(rows, rows[1:]):
        for j in range(len(a)):
            bm.faces.new((a[j - 1], a[j], b[j], b[j - 1]))
    bm.faces.new(rows[-1]).material_index = 1
    put(p, bm, [paint, IRON])
    p.stand()


@draw('range_canopy')
def range_canopy(p: Prop):
    """The hood over the range, folded from sheet: a rolled hem, soft folds, and a flue in two lengths with a riveted collar. Under it are three grease filters with pulls."""
    # The skirt, from the ceiling inside it round the hem and up over the fold to the flue. Its back stays flat on the wall.
    inside = [(44, 52), (38, 52), (22, 50), (17, 46), (15, 40), (14, 12), (13, 5)]
    hem = [(10.4, 1.2), (7, 0), (3.4, .9), (.9, 3.6), (0, 7), (.7, 10.4), (2.8, 13), (5, 14.6), (5.4, 17), (5.4, 21)]
    rings = [ring(1000 - 2 * i, 800 - 2 * i, max(20 - i, 3), 0, -60, z, 4) for i, z in inside + hem]
    for s, z in firm([(0, 24), (0, 68), (322, 396), (322, 412)], [0, 16, 14, 0], 4):
        d = 789.2 - s * 1.386
        rings.append(ring(989.2 - s * 2.03, d, 15 + s * .022, 0, 334.6 - d / 2, z, 4))
    bm, paints = bmesh.new(), []
    wells = [ring(276 - 2 * i, 664 - 2 * i, max(9 - i, 2), x, -60, z, 2) for x in (-292, 0, 292) for i, z in ((0, 52), (.4, 47.4), (2, 45.4), (4, 45), (13, 45), (15, 45.8), (16, 48), (16, 62))]
    press(bm, paints, DARK, (rings, [DARK] * (len(inside) - 1) + [STEEL] * (len(rings) - len(inside)), STEEL), *[(wells[8 * k:8 * k + 8], STEEL, DARK) for k in range(3)])
    put(p, bm, paints)
    for x in (-292, 0, 292):
        for k in range(8):                                      # the slats that catch the grease
            u = x + 30.4 * (k - 3.5)
            p.sheet([[(u + a, y, z) for a, z in ((-10.8, 62.4), (-10.2, 53), (-8, 49.8), (-4, 48.2), (0, 47.8), (4, 48.2), (8, 49.8), (10.2, 53), (10.8, 62.4))] for y in (260, -380)], STEEL)
        p.box((x, -60, 47.6), (250, 15, 5.4), 1.6, STEEL)
        for y in (-330, 210):                                   # pulls to lift them out for the wash
            p.tube(soft([(x - 34, y, 46), (x - 34, y - 6, 26), (x + 34, y - 6, 26), (x + 34, y, 46)], 11, 3), 3.4, STEEL, n=8)
            p.slab((x, y, 45.4), oblong(94, 22, 10, 4), 3.6, 1.2, STEEL, steps=2)
    # a shallow panel, pressed into the front so that the wide sheet does not drum
    lean = turned(x=36.4)
    p.slab(lean @ Vector((0, 272, 0)) + Vector((0, -453.4, 70.6)), soft([(-396, -196), (396, -196), (182, 186), (-182, 186)], 34, 6, closed=True), 10, 4.4, STEEL, lean, steps=3)
    flue(p)


def flue(p):
    """The square pipe up to the ceiling: a collar with rivets, two lengths of which the upper one slides into the lower, a hatch for the sweep, and a flange."""
    def length(w, front, lines, back=337):
        """A stretch of it. lines: how far each ring stands out, and its height. The back is flat on the wall."""
        rings = []
        for o, z in lines:
            y0, y1 = front - o, back + min(o, 0)
            rings.append(ring(w + 2 * o, y1 - y0, 22 + o, 0, (y0 + y1) / 2, z, 4))
        p.loft(rings, STEEL)
    length(338, 1, [(-3, 402), (0, 404), (0, 408), (0, 718), (.4, 722), (3, 725), (4.4, 730), (4, 736), (2.4, 740), (-.4, 741.6), (-6, 741.6)])
    length(326, 7, [(0, 730), (0, 744), (0, 1020), (0, 1040)], 336)
    length(338, 1, [(1, 388), (6, 389), (8.4, 391.4), (8.8, 396), (8.8, 422), (8.4, 426), (6.6, 428.4), (3, 429), (-3, 429)], 339)
    length(326, 7, [(0, 1024), (7, 1024), (15, 1024.6), (19, 1026.4), (21, 1030), (21, 1050)], 340)
    for x in (-132, -66, 0, 66, 132):
        p.screw((x, -8, 409), 7, STEEL, turned(x=90), slot=False)
    for side in (-1, 1):
        for y in (44, 106, 169, 232, 294):
            p.screw((side * 177.4, y, 409), 7, STEEL, turned(y=90 * side), slot=False)
    up = turned(x=90)
    p.slab((0, -.4, 566), oblong(196, 150, 22, 5), 8, 3, STEEL, up, steps=3)
    for side in (-1, 1):
        p.turn((side * 74, -3.4, 566), [(13, 0), (13, 2), (12, 3.4), (8, 4), (7.4, 9), (8.2, 12), (7, 14), (0, 14.6)], DARK, up, n=20)
        p.box((side * 74, -15, 566), (7, 9, 30), 3, DARK, steps=2)


def grate(p, x, y):
    """The burner, and the cast grate over it: a heavy ring on four feet, with four fingers that carry the pot. On the PC stove.gd draws a finer head,
    cap and spark pin, and these stay just inside them."""
    head = ('#AEB3B8', 'steel')
    p.turn((x, y, 0), [(63, 926.8), (60.6, 929.2), (57.4, 929.2), (55, 926.8)], IRON, n=32)               # a ring in the tray, to find the middle
    p.turn((x, y, 0), [(28.4, 926), (29.2, 929.4), (43, 939.8), (45.2, 943), (45.2, 950), (39.4, 955.2), (38.4, 957.4), (36.4, 959.4), (0, 960.3)], [head] * 5 + [IRON] * 3, n=28)
    p.turn((x, y, 0), [(81.4, 949), (83.6, 954.4), (88, 956), (92.4, 954.4), (94.6, 949), (92.4, 944), (88, 942.4), (83.6, 944), (81.4, 949)][::-1], IRON, n=40)
    claw = soft([(92, 945), (92, 953.6), (83, 959), (47, 959), (42.6, 953), (46, 946.4)], [0, 5, 5, 5, 4, 3], 1, closed=True)
    for a in (45, 135, 225, 315):
        p.slab((x, y, 0), claw, 11, 2.8, IRON, turned(x=90, z=a), steps=2)
        p.turn((x + 88 * cos(radians(a)), y + 88 * sin(radians(a)), 0), [(8.4, 927.4), (8, 930.6), (6, 933), (5.4, 945)], IRON, n=10)


def knob(p):
    """A round knob that narrows to a grip for finger and thumb, with a white line that points."""
    p.turn((0, 0, 0), [(0, .4), (26.4, .4), (27.2, 1.4), (27.2, 3.8), (26, 5.2), (21, 5.8), (0, 5.8)], '', n=30)
    p.loft([[(a, b, z) for a, b in oblong(w, h, r, 5)] for z, w, h, r in ((5, 43.4, 43.4, 21.6), (9, 42.6, 43, 21.2), (13, 37, 43.4, 18), (17.4, 28, 44.6, 13.8), (21.6, 21, 45.6, 10.4), (26.4, 18.2, 46, 9),
                                                                     (29.6, 17.2, 45, 8.5), (31.4, 14.8, 42.6, 7.3), (32.2, 11, 38.8, 5.4))], '')
    p.slab((0, 11.4, 32.2), oblong(3.8, 19, 1.8, 2), 1.4, .4, ('old', 1), steps=1)


@draw('school_range')
def school_range(p: Prop):
    """A gas range for a school: heavy steel with a round front edge, four cast grates in a black tray, and an oven behind a framed window."""
    take_in(p, *(f'moving stove dial {k}' for k in range(1, 6)))
    p.over_code = True                                          # stove.gd cuts the window out of the old door. This door has one
    white = ('#F4F1E6', 'plastic')
    p.moving = ''

    # The body: folded sheet around the oven, which is a prop of its own and stands in here.
    def hollow(q):
        q.box((0, 2, 484), (656, 506, 528), 0, IRON)
        q.slab((0, -290, 484), oblong(598, 476, 29, 6), 100, 0, IRON, FRONT)
        q.stack((0, -300.2, 484), [(-3.4, 597.6, 475.6, 29), (.8, 606, 484, 33)], STEEL, 0, FRONT, 6)
    p.cut(lambda q: block(q, (-450, -300, 100), (450, 315, 901), 14, 5, STEEL), hollow)
    block(p, (-430, -250, 0), (430, 300, 104), 16, 4, IRON)
    p.tube([(x, -300.6, 484 + z) for x, z in oblong(618, 496, 38, 6)], 3.4, IRON, 8, closed=True)         # the door shuts on this cord
    for side in (-1, 1):
        panel(p, (side * 450, 8, 500), (640, 470), 26, 4.4, STEEL, turned(y=90 * side))
    panel(p, (0, -300, 168), (820, 92), 14, 4, STEEL, FRONT)
    for z in (148, 168, 188):
        slot(p, (0, -304, z), 420, 7, FRONT)
    for x in (-380, 380):
        p.screw((x, -304, 168), 7, STEEL, FRONT)

    # The top and the wall behind it are one sheet. The black tray lies on it.
    top = soft([(-325, 899), (-325, 925), (285, 925), (285, 1070), (315, 1070), (315, 899)], [5, 12, 18, 11, 8, 0], 5, closed=True)
    p.slab((0, 0, 0), top, 920, 5, STEEL, turned(x=90, z=90), steps=3)
    for k in range(-3, 4):
        slot(p, (38 * k, 285, 1008), 10, 52, FRONT)
    bm, paints = bmesh.new(), []
    press(bm, paints, IRON, (loops((720, 450), 30, [(14, 927.4), (11.4, 927.4), (9, 928.2), (6.6, 930.4), (4.4, 931), (2, 930.2), (.4, 928), (0, 924.6)], (0, -10), 5), IRON, None))
    put(p, bm, paints)
    p.loft(loops((210, 392), 22, [(-2.4, 927), (-2.4, 927.8), (0, 927.8)], (0, -10)), ('#181A1D', 'iron'))     # a plate to lift out, with its gap and two finger holes
    p.loft(loops((210, 392), 22, [(0, 927.6), (.5, 928.8), (2.6, 929.2)], (0, -10)), IRON)
    for y in (-172, 152):
        p.turn((0, y, 929), [(11.6, -.3), (11, .9), (9.8, 1.2), (8.8, .5), (8.6, .2)], IRON, n=20)
        p.turn((0, y, 929), [(8.7, .25), (1, .3), (0, .3)], ('#181A1D', 'iron'), n=20)
    for x, y in ((-237, -112.5), (-237, 98), (236.2, -112.5), (236.2, 98)):
        grate(p, x, y)

    # The panel. Each knob has a ring, a mark that grows with the flame, and a small map that shows which burner is its own.
    block(p, (-450, -318, 803), (450, -284, 898), 8, 6, DARK)
    for x, now in ((-340, (-1, -1)), (-240, (-1, 1)), (240, (1, -1)), (340, (1, 1)), (0, None)):
        p.turn((x, -318, 850), [(31.4, -.4), (31, 1.6), (29.8, 2.4), (28.4, 1.8), (28, -.4)], STEEL, FRONT, n=32)
        turns = [radians(40 + 35 * k) for k in range(9)] if now is None else [radians(38 + 9.5 * k) for k in range(31)]
        if now is None:
            for a in turns:
                p.box((x + 37.4 * sin(a), -318, 850 + 37.4 * cos(a)), (2.6, 1.2, 6.4), 0, white, turned(y=a * 180 / pi))
        else:
            p.sheet([[(x + r * sin(a), -318.5, 850 + r * cos(a)) for a, r in ((a, 40 if side else 39.2 - 4.4 * k / 30) for k, a in enumerate(turns))] for side in (0, 1)], white)
        for a in (-1, 1) if now else ():
            for b in (-1, 1):
                big = (a, b) == now
                p.turn((x + (54 if x in (-240, 340) else -54) + 7 * a, -318, 850 + 7 * b), [(4.6 if big else 2.4, -.4), (4.4 if big else 2.2, .6), (.6, .7), (0, .7)], white, FRONT, 14 if big else 9)

    # The gas pipe at the back, with its nut.
    p.tube([(300, 312, 300), (300, 386, 300)], 12, IRON, 16)
    p.slab((300, 334, 300), [(20 * cos(k * pi / 3), 20 * sin(k * pi / 3)) for k in range(6)], 18, 2.4, DARK, FRONT, steps=2)

    for k, x in enumerate((-340, -240, 240, 340, 0)):
        p.moving = f'dial {k + 1}'
        p.stand((x, -318, 850), FRONT)
        knob(p)
        p.stand()
    door(p)


def door(p):
    """The door of the oven: two sheets with a raised frame round the window, a seal that holds the glass of stove.gd, a liner inside, and a bar on two brackets."""
    p.moving = 'door'
    dark, bar = ('#24272A', 'rubber'), '#C9D1D6'
    p.stand((0, 0, 500), FRONT)
    bm, paints = bmesh.new(), []
    edge = [(12, 334), (9, 334), (4.6, 332.8), (1.4, 329.6), (0, 325), (0, 306), (1.4, 303.2), (4.4, 302), (8, 302)]
    frame = [(-3, 334), (0, 334.4), (.8, 338), (3, 343.6), (7, 347.8), (12.4, 350), (18, 350.4), (24, 349.6), (29.6, 347), (33, 343.6), (35, 340), (36, 336), (36, 304), (34, 302)]
    outer, inner = loops((700, 530), 24, edge, steps=5), loops((636, 412), 46, frame, (0, -34.5), 6)
    press(bm, paints, STEEL, (outer, STEEL, None), (inner, [STEEL] * 11 + [('#33383C', 'iron')] * 2, None))
    press(bm, paints, STEEL, ([outer[-1]], STEEL, None), ([inner[-1]], STEEL, None))
    put(p, bm, paints)
    p.tube([(x, y - 34.5, 345) for x, y in oblong(566, 342, 13, 5)], 3.4, dark, 8, closed=True)
    p.slab((0, -16, 298.6), oblong(576, 452, 24, 5), 9, 2.6, STEEL, holes=[[(x, y - 18.5) for x, y in oblong(560, 336, 12, 4)]], steps=2)
    # the bar
    p.stand((0, 0, 0))
    ends = [(-271, 2.4), (-270.2, 5.6), (-268, 8.4), (-264.6, 10.3), (-260, 11)]
    line = ends + [(-x, r) for x, r in ends[::-1]]
    p.tube([(x, -375, 710) for x, _ in line], [r for _, r in line], bar, 20, caps=True)
    for x in (-215, 215):
        p.turn((x, -334, 710), [(17, -.6), (17, 2.6), (15.4, 4.6), (11, 6), (9.4, 12), (9.4, 34)], bar, FRONT, 22)
        p.turn((x, -375, 710), [(11, -13.6), (13.6, -13.6), (15, -12), (15, 12), (13.6, 13.6), (11, 13.6)], bar, turned(y=90), 22)
    p.stand()
