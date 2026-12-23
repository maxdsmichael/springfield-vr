"""What the children leave in the cloakroom of the school: raincoats, backpacks, boots and lunch boxes, and the rail with the pegs."""
from math import cos, exp, pi, sin, tau

import bmesh
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

from . import draw
from .kit import Prop, X, arc, curve, oblong, soft, turned

FRONT = turned(x=90)                       # a plate drawn flat stands up and looks at -y
STEEL = ('#C9CDD2', 'chrome')
BUCKLE = ('#3A3B42', 'dull_plastic')


def facing(way):
    """The turn that brings something drawn upright to look this way."""
    return Vector((0, 0, 1)).rotation_difference(Vector(way)).to_matrix()


def even(line, n, bends=0.0):
    """n points around a closed line of (x, z) points. The larger `bends`, the closer they stand where the line turns."""
    q = np.array([complex(*tuple(v)[:2]) for v in line])
    step = np.roll(q, -1) - q
    turn = np.abs(np.angle(np.roll(step, -1) / step))
    run = np.r_[0, np.cumsum(np.abs(step) + bends * (turn + np.roll(turn, 1)) / 2)]
    at = np.interp(np.linspace(0, run[-1], n, endpoint=False), run, np.arange(len(run)))
    whole = at.astype(int)
    q = q[whole] + (np.roll(q, -1) - q)[whole] * (at - whole)
    return np.stack((q.real, q.imag), 1)


def skin(p, rings, paints=None, caps=(False, False), but=None):
    """A skin over rings of points, with one paint or a list with one for each band between two rings. Rings that run
    anticlockwise, seen from where they go, show their outside. but: a function of a place, true where nobody needs the skin: a face
    with all its corners there is left out. Answers its faces, for things that lie on them. Without p, that is all."""
    bm = bmesh.new()
    rows = [[bm.verts.new(q) for q in ring] for ring in rings]
    for k, (a, b) in enumerate(zip(rows, rows[1:])):
        for j in range(len(a)):
            face = a[j - 1], a[j], b[j], b[j - 1]
            if not but or not all(but(v.co) for v in face):
                bm.faces.new(face).material_index = k
    for row, k in ((rows[0][::-1], 0), (rows[-1], len(rows) - 2)):
        if caps[k > 0]:                    # a lid of narrow strips, from one far end to the other, so that it can bend
            mid = sum((v.co for v in row), Vector()) / len(row)
            far = max(range(len(row)), key=lambda j: (row[j].co - mid).length)
            row = row[far:] + row[:far]
            for j in range(1, len(row) // 2 + 1):
                bm.faces.new(dict.fromkeys((row[j - 1], row[j], row[-j], row[(1 - j) % len(row)]))).material_index = k
    bm.normal_update()
    tree = BVHTree.FromBMesh(bm)
    many = isinstance(paints, list)
    if p:
        p.add(bm, paint=0 if many else paints, faces=(lambda f: paints[f.material_index]) if many else None)
    return tree


def onto(tree, way=1, reach=3):
    """Lays flat drawings on a bent surface. Answers a function of (x, z, how far out). way: 1 seen from the front, -1 from the back.
    reach: how far around a place its slope is measured."""
    def hit(x, z):
        eye, look = Vector((x, -way * 999, z)), Vector((0, way, 0))
        return tree.ray_cast(eye, look)[0] or tree.find_nearest(eye)[0]

    def on(x, z, out=0.0):
        n = (hit(x + reach, z) - hit(x - reach, z)).cross(hit(x, z + reach) - hit(x, z - reach)).normalized()
        return hit(x, z) + n * out * way
    return on


def patch(p, on, x, z, outline, thick, paint, belly=0.0, foot=None):
    """A piece of cloth with a soft edge, sewn on a bent surface around (x, z). Its outline runs anticlockwise, seen from the front.
    belly: how much more it stands out in its middle. foot: the surface that its edge goes down to, if that is another one."""
    outline = even(outline, 40, 24)
    wide, high = np.abs(outline).max(axis=0)
    size = np.hypot(*outline.T)
    rings = [[foot(x + a, z + b, -1.5) if foot else on(x + a, z + b, -10) for a, b in outline]]
    for far, share, out in ((0, 1, thick * .5), (thick * .3, 1, thick * .87), (thick * .9, 1, thick), (3 + thick, 1, thick), (3 + thick, .72, thick), (3 + thick, .46, thick), (3 + thick, .3, thick)):
        left = share * ((size if share > .3 else size.min()) - far) / size     # the last ring is round, so that its lid lies flat
        rings.append([on(x + a, z + b, out + belly * (1 - (a / wide) ** 2) * (1 - (b / high) ** 2)) for a, b in outline * left[:, None]])
    skin(p, rings, paint, (not foot, True))


def band(p, path, out, wide, thick, paint, section=None):
    """A strap along a path. out: where its outer face looks, one way for all points or a list. wide, thick: the same."""
    path = [Vector(q) for q in path]
    out, wide, thick = (v if isinstance(v, list) else [v] * len(path) for v in (out, wide, thick))
    section, rings = section or (lambda w, t: oblong(w, t, t * .46, 1 if max(thick) < 4 else 2)), []
    for i, q in enumerate(path):
        along = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        side = along.cross(Vector(out[i])).normalized()
        rings.append([q + side * a + side.cross(along) * b for a, b in section(wide[i], thick[i])])
    p.loft(rings, paint)


def zipper(p, places, tape, cloth, pitch=4.8):
    """A zip along (point, way out) places: a tape between two folded edges of the cloth, teeth that lock from both sides in turn,
    and a patch over each end."""
    line = []
    for i, (q, out) in enumerate(places):
        along = (places[min(i + 1, len(places) - 1)][0] - places[max(i - 1, 0)][0]).normalized()
        side = along.cross(out).normalized()
        line.append((q, along, side, side.cross(along)))
    strip = lambda paint, *across: p.sheet([[q + s * a + n * b for a, b in across] for q, _, s, n in line], paint)
    strip(tape, (-6.4, .6), (6.4, .6))
    strip(cloth, (-9.4, -.6), (-7.8, 1.9), (-6, 1.9), (-5.4, .3))
    strip(cloth, (5.4, .3), (6, 1.9), (7.8, 1.9), (9.4, -.6))
    bm, run, k = bmesh.new(), pitch, 0
    for (q, along, s, n), (to, *_) in zip(line, line[1:]):
        step = to - q
        while run < step.length:
            at = q + step * (run / step.length) + s * .8 * (-1) ** k
            low, high = ([bm.verts.new(at + s * a * w + along * b * w + n * h) for a, b in ((-3, -1.6), (3, -1.6), (3, 1.6), (-3, 1.6))] for w, h in ((1, .4), (.8, 2.4)))
            bm.faces.new(high)
            for j in range(4):
                bm.faces.new((low[j - 1], low[j], high[j], high[j - 1]))
            run += pitch
            k += 1
        run -= step.length
    p.add(bm, paint=STEEL)
    for q, along, s, n in (line[0], line[-1]):
        p.box(q + n * 1.1, (20, 8, 3.4), 1.3, cloth, Matrix((s, along, n)).transposed(), steps=1)


def slider(p, at, out, paint, down=(0, 0, -1)):
    """The car of a zip with its bridge, and a pull of cloth that hangs from it, down or another way."""
    out, down = Vector(out).normalized(), Vector(down)
    up = (out * out.dot(down) - down).normalized()
    p.stand(at, Matrix((up.cross(out), up, out)).transposed())
    p.box((0, 0, 2.6), (11, 12, 4.6), 1.6, STEEL, steps=1)
    p.tube(curve([(0, 4, 4.2), (0, 3.6, 7.4), (0, -3, 7.4), (0, -4, 4.2)], 2), 1.3, STEEL, 6)
    p.tube([(3.2 * cos(t), -5 + 4 * sin(t), 6 + sin(t)) for t in (tau * k / 9 for k in range(9))], 1, STEEL, 5, closed=True)
    p.slab((0, -18.6, 3.9), oblong(9, 22, 3.2, 3), 3.4, 1.2, paint, turned(x=5), steps=1)
    p.stand()


# ---------- the lunch box ----------

@draw('lunch_box')
def lunch_box(p: Prop):
    """Two deep-drawn halves of tin with rolled hems, a hinge below and two sprung catches above, a handle on pins, and the paper boat
    pressed into the front."""
    tin, hem, sky, sea, light, middle, dark, gold = p.paints
    mid = 84.2
    ring = lambda inset, y, r=37.5: [(x, y, mid + z) for x, z in oblong(235 - 2 * inset, 166.4 - 2 * inset, r - inset, 9)]
    # From the hem over the round shoulder to the face. A second line beside each bend keeps the faces flat in the light.
    wall = [(4, 0), (4, 4), (5, 12), (5.4, 28), (5.5, 31.5), *[(5.5 + 12 * (1 - cos(k * pi / 12)), 32.2 + 12 * sin(k * pi / 12)) for k in range(1, 7)], (19, 44.2)]
    p.loft([ring(i, -y) for i, y in wall], tin)
    field = [(22.4, 44.2), (23.6, 44), (24.6, 43.3), (25.6, 42.5), (26.8, 42.2), (29, 42.2)]         # the back has a pressed field
    p.loft([ring(i, y) for i, y in wall + field], tin)
    for y in (-4.4, 4.4):
        p.loft([ring(3.5 - 3.5 * cos(a), y + 3.5 * sin(a)) for a in (tau * k / 10 for k in range(10))], hem, closed=True)
    # The picture: a pressed frame, the sky, two rows of waves, and the boat folded from one sheet. Each layer stands out a little more.
    p.loft([ring(i, y) for i, y in ((18.4, -43), (18.6, -45.4), (19.6, -46.6), (21.2, -47), (22.8, -46.6), (23.8, -45.4), (24, -43))], hem, closed=True)
    p.slab((0, -44, mid), oblong(188.6, 120, 14.6, 8), 2, 0, sky, FRONT)
    for high, y, phase, tall in ((57.6, -45.1, 0, 4), (40, -46, 1.9, 3.4)):
        crest = [(x, high - tall * cos(x * tau / 60 + phase)) for x in np.linspace(-94, 94, 48)]
        low = [q for q in oblong(188, 119.4, 14.4, 8) if q[1] < -47]
        p.slab((0, y, 0), [*crest[::-1], *[(a, b + mid) for a, b in low]], 1.8, .85, sea, FRONT, steps=2)
    boat = lambda *points: soft([(a * 90 - 45, b * 90 + 51.5) for a, b in points], 1.4, 2, closed=True)
    for s, sail, hull in ((-.5, middle, light), (.5, dark, middle)):
        fold = turned(z=s * 3) @ FRONT                                         # the crease in its middle stands out
        p.slab((0, -45.2, 0), boat((.5, .2), (.5 + s * .4, .2), (.5, .63)), 1.8, .5, sail, fold)
        p.slab((0, -46, 0), boat((.5, 0), (.5 + s * .6, 0), (.5 + s, .27), (.5 + s * .4, .22), (.5, .27)), 2, .6, hull, fold)
    # Catches and handle hang on the back half, on hinges of rolled tin.
    plate = lambda x, wide, line: band(p, [(x, y, z) for y, z in line], (0, 0, 1), wide, 1.8, gold)
    over = [(17, 166.4), (13, 168.2), (8, 169), (0, 169.4), (-8, 169), (-12.4, 167.6), (-15, 165.4), (-17, 164.6), (-19, 165.2), (-20.4, 166.8)]
    for x in (-65, 65):
        plate(x, [18, 19.6, 20, 20, 20, 20, 20, 20, 19, 14], over)
        p.slab((x, 23, 164.2), oblong(22, 12, 3.5, 3), 2, .7, gold)
        p.turn((x, 17.6, 165.6), [(0, -12), (2.4, -12), (3, -11.4), (3, -9.8), (2.4, -9.2), (2.4, 9.2), (3, 9.8), (3, 11.4), (2.4, 12), (0, 12)], gold, X, 14)
        p.tube([(x - 11, -13, 163.4), (x + 11, -13, 163.4)], 2, gold, 8)
        for k in (-6.6, 6.6):
            p.turn((x + k, 24, 165), [(2.4, 0), (2, 1), (0, 1.5)], gold, n=10)
    for x in (-45, 45):
        plate(x, 12, [(27, 164.6), (20, 164.7), (11, 165), (8.6, 167), (6, 169), (2, 169.8)])
        p.turn((x, 0, 172), [(0, -7), (3, -7), (3.8, -6.2), (3.8, 6.2), (3, 7), (0, 7)], gold, X, 16)
        p.turn((x, 22, 165.5), [(3, 0), (2.6, 1.2), (0, 1.9)], gold, n=12)
    grip = curve([(-45, 0, 172), (-45.4, 0, 182), (-41, 0, 193), (-30, 0, 197.4), (-12, 0, 197.8), (12, 0, 197.8), (30, 0, 197.4), (41, 0, 193), (45.4, 0, 182), (45, 0, 172)], 4)
    p.tube(grip, [4.4 + 2 * min(1, max(0, (q.z - 176) / 18)) for q in grip], gold, 14, ref=(0, 1, 0))
    for x in (-58, 0, 58):                                                     # below: the hinge, and four feet pressed into the tin
        p.turn((x, 0, 3.4), [(0, -21), (2.6, -21), (3.4, -20.2), *[(r, -12 + 8 * k + d) for k in range(4) for d, r in ((-.8, 3.4), (0, 2.5), (.8, 3.4))], (3.4, 20.2), (2.6, 21), (0, 21)], gold, X, 12)
    for x in (-74, 74):
        for y in (-25, 25):
            p.turn((x, y, 0), [(0, 0), (5, 0), (7.4, .8), (9, 2.8), (9.8, 5.4), (10.4, 9)], tin, n=18)


# ---------- the backpacks ----------

def outline(half, n, bends=40):
    """A closed line from its right half, seen from the front and drawn from the top down. It runs anticlockwise."""
    return even(curve([(-x, z) for x, z in half] + list(half[-2:0:-1]), 8, closed=True), n, bends)


def panel(line, core, puff, r, shares=(.62, .22), shape=lambda x, z: 1):
    """Rings of a stuffed panel, from its seam to the middle: (points in the plane, how far it stands out). It swells within r of the
    seam, and the thread gathers the cloth there. core: the two ends of the line that it closes on."""
    mid = np.clip(line, *core)
    far = np.linalg.norm(line - mid, axis=1)
    u = np.arange(len(line)) / len(line) * tau
    tuck = .6 * np.cos(17 * u) + .5 * np.cos(27 * u + 1)
    out = []
    for deep, share, full in [(r * (1 - cos(k * pi / 8)), 1, sin(k * pi / 8)) for k in range(5)] + [(r, s, 1) for s in shares]:
        left = (far - deep) * share
        if share == shares[-1]:            # the last ring is round, so that its lid lies flat
            left[:] = left.min()
        q = mid + (line - mid) * (left / far)[:, None]
        out.append((q, puff * full * shape(q[:, 0], q[:, 1]) + 1.7 * tuck * np.exp(-((far - left - r * .22) / (r * .25)) ** 2)))
    return out


@draw('backpack_coral', 'backpack_blue')
def backpack(p: Prop):
    """A stuffed school bag: two piped panels around a gusset with a long zip, a puffed pocket, padded straps on webbing, a loop
    to carry it by, and a tab with two slots."""
    main, second, ink = p.paints
    up = lambda q, y: np.insert(q, 1, y, axis=1)
    line = outline([(0, 379), (36, 375), (69, 362.5), (98, 341), (119, 313), (131.5, 280), (136.5, 240), (137, 175), (136, 105), (132, 58), (121, 26), (98, 8), (60, 2.4), (0, 1.6)], 96)
    core = (0, 128), (0, 250)
    away = line - np.clip(line, *core)
    away /= np.linalg.norm(away, axis=1)[:, None]
    seam, swell = 47, lambda y: 2.6 * cos(pi * y / 94)
    lean = lambda x, z: 1 - .3 * np.clip((z - 150) / 230, 0, 1) ** 2
    front, back = panel(line, core, 28, 42, shape=lean), panel(line, core, 25, 34, shape=lean)
    rings = [up(q, seam + y) for q, y in back[::-1]] + [up(line + away * swell(y), y) for y in (30, 0, -30)] + [up(q, -seam - y) for q, y in front]
    on = onto(skin(p, rings, [main] * 6 + [second] * 4 + [main] * 6, (True, True)))
    for y in (-seam - 1, seam + 1):
        p.tube(up(even(line + away * .9, 72, 40), y), 3.2, ink, 5, closed=True)
    # The zip goes over the top, and its two cars meet there.
    arch = up(line + away * (swell(-20) - .2), -20)
    places = [(Vector(arch[i]), Vector((away[i][0], 0, away[i][1]))) for i in range(-46, 47, 2) if line[i][1] > 196]
    zipper(p, places, ink, second)
    for k in (-1, 1):
        slider(p, (k * 7.4, -20, 381.2), (0, 0, 1), ink, (k, 0, 0))
    slot = FRONT @ turned(x=-3)
    p.slab(on(0, 291, 1), soft([(0, 26), (23, 0), (0, -26), (-23, 0)], 7, 4, closed=True), 4, 1.4, second, slot, holes=[[(x + a, b) for a, b in oblong(4, 17, 2, 2)] for x in (-6.5, 6.5)], steps=1)
    p.slab(on(0, 291, .6), oblong(24, 22, 3, 2), 1.4, 0, ink, slot)

    # The pocket: its own gusset, piping and zip.
    line = outline([(0, 204), (42, 203.4), (74, 199), (95, 184), (102.6, 158), (103.6, 118), (102, 78), (94, 50), (73, 35), (40, 31.4), (0, 31)], 72, 30)
    core = (-46, 112), (46, 120)
    away = line - np.clip(line, *core)
    away /= np.linalg.norm(away, axis=1)[:, None]
    face = panel(line, core, 21, 27)
    tree = skin(p, [up(line + away * k, y) for k, y in ((-3, -60), (.6, -78), (1.4, -90), (0, -99.4))] + [up(q, -99.4 - y) for q, y in face[1:]], second, (False, True))
    on = onto(tree)
    p.tube(up(even(line + away * .8, 54, 30), -100.4), 2.8, main, 5, closed=True)
    places = [(on(x, z), on(x, z, 1) - on(x, z)) for x in np.linspace(-76, 76, 17) for z in [164 - (x / 34) ** 2]]
    zipper(p, places, ink, second)
    slider(p, *places[-2], ink)

    # Straps: a padded half with bound edges, a buckle, and webbing with a loose end.
    pad = lambda w, t: [(a * w / 2, b * t) for a, b in ((-1, -1.2), (-.96, -2), (-.82, -2.2), (-.7, -4.6), (-.36, -6), (.36, -6), (.7, -4.6), (.82, -2.2), (.96, -2), (1, -1.2),
                                                 (1, 1.2), (.96, 2), (.82, 2.2), (.7, 4.6), (.36, 6), (-.36, 6), (-.7, 4.6), (-.82, 2.2), (-.96, 2), (-1, 1.2))]
    for k in (-1, 1):
        way = curve([(k * 49, 47, 367.6), (k * 50.5, 65, 368.6), (k * 55, 88, 354), (k * 62, 108, 322), (k * 69, 121, 284), (k * 77, 127, 238), (k * 83, 124, 190), (k * 86.5, 115, 152)], 2)
        out = [Vector((k * .6 * min(1, max(.2, (q.z - 300) / 68)), max(0, (340 - q.z) / 60 + .3), max(0, (q.z - 262) / 60))) for q in way]
        band(p, way, out, [43, 44, *[46] * (len(way) - 5), 44, 38, 28], [.5, .7, .9, *[1] * (len(way) - 5), .8, .5], ink, pad)
        band(p, curve([(k * 84.6, 117.4, 172), (k * 87, 110.6, 146), (k * 90.4, 98, 110), (k * 95, 76, 72), (k * 101, 50, 40)], 3), (0, 1, .5), 23, 2.6, ink)
        p.stand((k * 87.4, 112.6, 143), turned(x=-14, z=-k * 4) @ turned(x=-90))
        p.slab((0, 0, 0), oblong(37, 27, 5, 3), 5, 1.6, BUCKLE, holes=[[(a, b + y) for a, b in oblong(26, 5.6, 1.6, 2)] for y in (-6.4, 6.4)])
        p.stand()
        band(p, curve([(k * 87, 116.6, 148), (k * 87.8, 117.6, 134), (k * 88.6, 116.4, 112), (k * 89, 117.2, 84)], 3), (0, 1, 0), [23] * 9 + [22], 2.4, ink)
    # The loop: a strap sewn to the gusset at both ends, stuffed where a hand takes it.
    loop = curve([(-54, 20, 366), (-47, 20, 377), (-42.6, 20, 395), (-33, 20, 411), (-16, 20, 416.6), (16, 20, 416.6), (33, 20, 411), (42.6, 20, 395), (47, 20, 377), (54, 20, 366)], 3)
    full = [exp(-(q.x / 34) ** 6) for q in loop]
    band(p, loop, [q - Vector((0, 20, 350)) for q in loop], [20 - 2 * k for k in full], [4.4 + 9.6 * k for k in full], ink, lambda w, t: oblong(w, t, t * .48, 3))


# ---------- the raincoats ----------

@draw('raincoat_yellow', 'raincoat_blue')
def raincoat(p: Prop):
    """A child's rubber coat on its loop: a hood that lies around the neck, a collar, raglan sleeves that hang open, a flap with three
    buttons, two pockets, and folds that grow towards the hem."""
    cloth, dark = p.paints
    lining = '#%02X%02X%02X' % tuple(int(int(cloth[i:i + 2], 16) * .74) for i in (1, 3, 5)), 'linen'
    n = 96
    a = tau * np.arange(n) / n                                                 # around the coat, from the middle of its front to its left arm,
    a -= .35 * np.sin(a)                                                       # with more points in front
    off = (a + pi) % tau - pi
    bow = lambda t: np.sign(t) * np.abs(t) ** .85
    # Height, half the width, front, back. It hangs from one point, so the shoulders fall.
    cut = np.array([tuple(q) for q in curve([
        (-620, 183, -161, -10), (-560, 171, -156, -10), (-460, 149, -151, -11), (-380, 135, -148, -12), (-300, 130, -145, -12), (-220, 134, -143, -13), (-150, 139, -138, -13),
        (-110, 130, -130, -13), (-85, 115, -121, -13), (-66, 95, -112, -13), (-50, 72, -98, -13), (-38, 50, -84, -13)], 5)])

    size = lambda z: (np.interp(z, cut[:, 0], cut[:, k]) for k in (1, 2, 3))

    def ring(z, out=0.0, fold=1.0, less=0.0):
        """A line around the coat at one height, or with a height for each of its points. Behind, the wall holds the cloth back."""
        z = np.zeros(n) + z
        w, f, b = size(z)
        w, d, t = w - less, (b - f) / 2, a + .13 * np.sin(2 * a + 1) + .05 * np.sin(z / 80)
        wave = (np.sqrt(np.cos(4.5 * t) ** 2 + .06) - .7) * (1 + .4 * np.sin(3 * a + .7)) * (1 - np.exp(-(off / .34) ** 2))
        wave *= fold * np.maximum(0, (-150 - z) / 470) ** 1.1
        away = np.stack((np.sin(a) * d, -np.cos(a) * w), 1)
        away /= np.linalg.norm(away, axis=1)[:, None]
        q = np.stack((w * bow(np.sin(a)), (f + b) / 2 - d * bow(np.cos(a))), 1) + away * (31 * wave)[:, None]
        q[:, 1] = -1.6 - 3 * np.logaddexp(0, (-1.6 - q[:, 1]) / 3)
        return np.column_stack((q + away * out, z + 8 * wave))
    # The neck is an oval hole, low in front.
    neck = np.full(n, -47.0)
    for z in range(-47, -151, -1):
        q = ring(z)
        neck[(np.cos(a) > 0) & ((q[:, 0] / 66) ** 2 + ((q[:, 1] + 74) / 63) ** 2 < 1)] = z
    for _ in range(3):
        neck = (np.roll(neck, 1) + 2 * neck + np.roll(neck, -1)) / 4

    edge = [ring(z, out) for z, out in ((-618, -1.8), (-620, -.4), (-619, 1), (-616, 1.6), (-600, 1.6), (-598.6, .8), (-598, 0))]
    skin(p, [ring(z, -4, k, less) for z, k, less in ((-300, .4, 40), (-350, .8, 8), (-400, 1, 0), (-440, 1, 0), (-480, 1, 0), (-520, 1, 0), (-560, 1, 0), (-590, 1, 0), (-612, 1, 0))] + edge[:2], lining, (True, False))
    body = edge[1:] + [ring(z) for z in (-575, -545, -510, -470, -430, -390, -350, -310, -270, -230, -190)] + [ring(-190 + (neck + 190) * k) for k in (.16, .32, .47, .61, .73, .84, .93, 1)]
    tree = skin(p, body, cloth)
    on = onto(tree)

    def within(c):
        """Inside the coat, where a sleeve has no cloth."""
        q, way, *_ = tree.find_nearest(c)
        return abs(c.x) < 62 or c.z > -300 and (c - q).dot(way) < -1

    def seated(c):
        """Where a sleeve goes into the coat, it ends right below its surface."""
        q, way, *_ = tree.find_nearest(c)
        return c - way * min(0, (c - q).dot(way) + 2) if c.z > -300 else c

    # Sleeves, cut in one with the shoulder. The seam lies where they leave the coat.
    for side in (-1, 1):
        way = curve([(36, -62, -74, 20, 40), (69.4, -64, -96, 42, 47), (106.4, -67, -129.3, 46, 50), (133.2, -70, -171.6, 47, 50), (153.4, -74, -224, 47, 49), (169.4, -79, -284, 46, 47),
                     (181, -84, -351, 45.5, 46), (189, -88, -432, 45, 45)], 6)
        last = len(way) - 1

        def around(i, out=0.0, up=0.0):
            q, along = way[i].xyz, (way[min(i + 1, last)] - way[max(i - 1, 0)]).xyz.normalized()
            wide = along.cross(Vector((0, 1, 0))).normalized()                 # to the outer side of the arm
            back = wide.cross(along)
            bend, points = exp(-((q.z + 268) / 46) ** 2) + .6 * exp(-((q.z + 140) / 30) ** 2), []
            for t in (tau * k / 32 for k in range(32)):
                crease = 1 + .085 * bend * sin(q.z / 10.5 + 1.3 * cos(t - .5) + side) * (.5 - .5 * cos(t + .6))
                v = q - along * up + wide * cos(t) * (way[i][3] * crease + out) + back * sin(t) * (way[i][4] * crease + out)
                points.append(Vector((side * v.x, v.y, v.z)))
            return points if side < 0 else points[:1] + points[:0:-1]
        arm = [[seated(c) for c in around(i)] for i in range(last) if (way[i] - way[last]).xyz.length > 44]
        cuff = [around(last, out, up) for out, up in ((0, 41), (1.6, 40), (2.4, 38), (2.6, 4), (2, 1.2), (.6, 0), (-.8, .4), (-1.6, 3), (-2.4, 30))]
        skin(p, arm + cuff + [around(last - 8, -7)], [cloth] * (len(arm) + 6) + [lining] * 3, (False, True), within)
        for half in (range(17), range(32, 15, -1)):                            # behind and in front: from the last spoke outside the coat to the first inside
            seam = []
            for spokes in arm[1:]:
                near = [tree.find_nearest(spokes[k % 32]) for k in half]
                far = [(spokes[k % 32] - q).dot(n) for k, (q, n, *_) in zip(half, near)]
                k = next((k for k in range(1, 17) if far[k] < 0 <= far[k - 1]), None)
                if k and spokes[half[k] % 32].z > -232:
                    seam.append(spokes[half[k - 1] % 32].lerp(spokes[half[k] % 32], far[k - 1] / (far[k - 1] - far[k])))
            p.tube(seam, 1.8, cloth, 6)

    # The hood lies open around the neck: out over the shoulder, up to a thick edge, and down into the dark. Each row: how far out and up
    # from the neckline in front, at the sides, and behind, where it hangs between the coat and the wall. Then what it loses where it
    # splits, above the flap, and how far it stays off the back of the coat.
    front, back = np.maximum(0, np.cos(a)) ** 1.5, np.maximum(0, -np.cos(a)) ** 1.2
    split = np.exp(-(off / .12) ** 2)
    line, rows = ring(neck), []
    away = np.stack((np.sin(a) * 63, -np.cos(a) * 66), 1)
    away /= np.linalg.norm(away, axis=1)[:, None]

    def rear(x, z):
        """How far back the coat reaches at these places."""
        w, f, b = size(np.minimum(z, -52))
        return (f + b) / 2 + (b - f) / 2 * np.sqrt(1 - np.minimum(1, np.abs(x) / w) ** 2.35) ** .85
    for row in curve([
            (2, -15, 22, -17, 1, -100, 0, 0, -4), (10, -15, 34, -19, 6, -106, 5, -1, 3), (15, -8, 40, -9, 10, -94, 9, 1, 7.5), (16, 1, 39, 4, 11, -60, 10, 9, 9),
            (13, 9, 31, 16, 11, -20, 8, 10, 9.5), (6, 14, 18, 24, 10, 10, 6, 10, 8), (-1, 13, 6, 27, 7, 23, 4, 10, 0), (-6, 8, -2, 25, 1, 27, 3, 9, -9),
            (-8, 0, -7, 17, -5, 23, 2, 8, -18), (-8, -8, -8, 4, -7, 10, 0, 0, -30)], 2):
        out, high = (row[i] * front + row[2 + i] * (1 - front - back) + row[4 + i] * back - row[6 + i] * split for i in (0, 1))
        q = line + np.column_stack((away * (out * (1 + .07 * np.sin(3 * a + 1) + .05 * np.sin(5 * a)))[:, None], high + 1.6 * np.sin(4 * a + 2)))
        gap = rear(q[:, 0], q[:, 2]) + row[8] - q[:, 1]
        q[:, 1] += np.minimum(1, back * 3) * (np.maximum(0, gap) if rows else gap)       # its edge is sewn on
        q[:, 1] = np.minimum(q[:, 1], -1.2)
        rows.append(q)
    rows += [ring(neck - (200 + neck) * k, -10) for k in (.14, .4, .7, 1)]
    skin(p, rows, [cloth] * 14 + [lining] * (len(rows) - 15), (False, True))
    # The collar: two leaves over the ends of the hood. They lie on the chest as it would be without the hole for the neck.
    chest = onto(skin(None, [ring(z) for z in range(-230, -40, 4)]), reach=8)
    for k in (-1, 1):
        leaf = soft([(1.5, -148), (1.5, -140), (33, -112), (59, -88), (80, -94), (80, -110), (57, -177), (45, -177)], [2, 3, 20, 14, 8, 20, 9, 9], 4, closed=True)
        patch(p, lambda x, z, out=0.0: chest(x, z, out + 4), k * 44, -126, [(k * (x - 44), z + 126) for x, z in leaf][::-k], 5, cloth, 1)

    # The flap: its free edge is bound in black, and three buttons go through it.
    down = [-616, -612, *range(-590, -160, 26), -150, -146]                    # both are turned in below
    p.sheet([[on(x, z, out if z > -617 else -1) for x, out in ((-1, -1), (0, 3), (3, 3.8), (20, 4), (35, 3.6), (38.6, 2.8), (39.6, .6), (40, -1))] for z in (-617.5, *down)], cloth)
    binding = lambda k: [(-4.4 * k, -1), (-4 * k, 3.6 * k - 1), (-1.6 * k, 6 * k - 1), (1.4 * k, 6.4 * k - 1), (4 * k, 5.4 * k - 1), (4.6 * k, 3.6 * k - 1)]
    p.sheet([[(chest if z > -160 else on)(x, z, out) for x, out in binding(k)] for z, k in [(-618, .05), *[(z, 1) for z in down[:-1]], (-147, .8), (-146, .1)]], dark)
    for z in (-200, -320, -440):
        turn = facing(on(20, z, 1) - on(20, z))
        p.turn(on(20, z, 3.4), soft([(0, 0), (12, 0), (13, 2.2), (12.4, 5.6), (9.6, 6.2), (8.2, 4.4), (0, 4)], .8, 2), dark, turn, 26)
        for k in (45, 135):
            p.box(on(20, z, 7.8), (8.4, 1.8, 1.4), .6, cloth, turn @ turned(z=k), steps=1)

    # Two pockets with flaps, stiff enough to press the folds flat, and the loop that it hangs by.
    flat = onto(skin(None, [ring(z, 6, 0) for z in range(-600, -330, 15)]))
    for k in (-1, 1):
        x = k * 82.5
        patch(p, flat, x, -470, soft([(35, 40), (-35, 40), (-35, -40), (35, -40)], [1, 1, 16, 16], 4, closed=True), 2.6, cloth, 4, on)
        patch(p, flat, x, -432, soft([(38.5, 15), (-38.5, 15), (-38.5, -17), (0, -23), (38.5, -17)], [3, 3, 10, 40, 10], 4, closed=True), 6, cloth, 1, on)
        p.turn(flat(x, -443, 6.4), [(5.4, -1), (5.4, 1.2), (4.2, 2.4), (0, 2.8)], dark, facing(flat(x, -443, 1) - flat(x, -443)), 16)
    loop = curve([(-17, -12, -51), (-17, -23, -45), (-17, -28, -28), (-17, -30, 1), (-15.4, -30, 8), (-9, -30, 13.4), (0, -30, 14.6), (9, -30, 13.4), (15.4, -30, 8), (17, -30, 1), (17, -28, -28),
                  (17, -23, -45), (17, -12, -51)], 3)
    band(p, loop, [Vector((q.x, 0, max(q.z, -30))) for q in loop], 9, 4, dark)
    p.slab((0, -24, -74), oblong(38, 20, 2.5, 2), 1.8, .7, ('#F1EBDD', 'linen'), FRONT)         # a label, for a name


# ---------- the boots ----------

def boot(p, k):
    """A rubber boot, its toe towards -y. k: 1 for the right foot, -1 for the left one."""
    green, cream, inner = p.paints
    n = 44
    line = [(8, -131), (27, -122.6), (38.6, -101), (42.4, -75), (39, -45), (34.6, -15), (34.8, 14), (30.4, 37), (17, 51), (0, 54), (-18, 50.4), (-32.6, 36), (-37, 12), (-38.4, -15),
            (-42, -45), (-44.6, -73), (-41, -99), (-28, -118.6), (-10, -129)]
    line = even(curve(line, 8, closed=True), n, 12)
    a = tau * np.arange(n) / n
    bow = lambda t, e: np.sign(t) * np.abs(t) ** e
    plan = np.stack((line[:, 0] / 44.6, (line[:, 1] + 131) / 185), 1)          # the shape of the sole: across, and from the toe to the heel
    leg = np.stack((np.sin(a), (1 - np.cos(a)) / 2), 1)                        # ... and of the shaft

    def ring(front, back, w, foot_like, out=0.0):
        q = plan * foot_like + leg * (1 - foot_like)
        front, back = np.array(front, float), np.array(back, float)
        long = np.linalg.norm(back - front)
        front, back = front + (front - back) * out / long, back + (back - front) * out / long
        yz = front + (back - front) * q[:, 1:]
        return np.column_stack((k * q[:, 0] * (w + out), yz))[::k]
    sole = [ring((-131, z), (54, z), 44.6, 1, out) for out, z in ((-7, 5), (-1.4, 5), (1, 6.6), (2, 9.4), (2, 15.4), (1, 18.4), (-1.4, 19.8), (-7, 19.8))]
    skin(p, sole, cream, (True, True))
    shaft = [((-50, 116), (48, 110), 37, 0), ((-46.4, 134), (48, 128), 37.2, 0), ((-44.6, 158), (48, 154), 38.8, 0), ((-44.6, 184), (48.4, 182), 40.8, 0), ((-45, 206), (49, 206), 42.2, 0)]
    foot = [((-129, 34), (52.6, 36), 43, 1), ((-126.6, 46), (52, 48), 42.6, 1), ((-119, 58), (50.6, 60), 41.2, .95), ((-106, 67.6), (49.4, 70), 39.6, .8), ((-90, 75), (48.6, 80), 38.2, .55),
            ((-74, 83.6), (48.2, 89), 37.4, .3), ((-59, 97), (48, 99), 37, .1), *shaft]
    upper = [((-128.6, 17), (52, 17), 42.6, 1, 1.4), ((-129.4, 31), (52.6, 33), 43, 1, 1.4), ((-129.2, 33), (52.6, 35), 43, 1, .9)]
    upper += [(q[0:2], q[2:4], q[4], q[5]) for q in curve([(*front, *back, w, like) for front, back, w, like in foot], 2)]
    rim = [((-42, 220.4 + 4.2 * sin(t)), (46, 220.4 + 4.2 * sin(t)), 38.6, 0, 3.4 + 3.6 * cos(t)) for t in (-1.35, -.8, -.2, .4, 1, 1.6, 2.2, 2.8)]
    inside = [(front, back, w, like, -3.4) for front, back, w, like in shaft[::-1]]
    inside += [((-66, 84), (48, 80), 37.6, .3, -3.6), ((-84, 46), (48, 46), 38, .7, -4), ((-82, 30), (46, 30), 37, .7, -6)]
    rows = [ring(*row) for row in upper + rim + inside]
    on = onto(skin(p, rows, [green] * (len(upper) + len(rim) - 1) + [inner] * len(inside), (False, True)), -1)
    # Lugs: the outline of the sole, cut into bars.
    left, right = line[:, 0] < 0, line[:, 0] >= 0
    for low, high in ((-128, -113), (-107, -92), (-86, -71), (-65, -50), (-44, -30), (9, 21), (26, 38), (43, 52.6)):
        bar = []
        for side, order in ((right, 1), (left, -1)):
            xy = line[side][np.argsort(line[side][:, 1])]
            at = np.linspace(low, high, 5)
            bar += [(k * x, y) for x, y in zip(np.interp(at, xy[:, 1], xy[:, 0]), at)][::order]
        p.slab((0, 0, 3.6), soft(bar, 1.6, 1, closed=True)[::k], 7.2, 1.4, cream, steps=1)
    # The edge of the toe cap lies where a slanted plane goes through the foot.
    left, right = [], []
    for row in rows[3:len(upper)]:
        far = row[:, 1] + .55 * (row[:, 2] - 34) + 66
        for i in np.flatnonzero(far * np.roll(far, -1) < 0):
            q = Vector(row[i]).lerp(Vector(row[(i + 1) % n]), far[i] / (far[i] - far[(i + 1) % n]))
            (left if q.x < 0 else right).append(q)
    p.tube(left + right[::-1], 1.6, green, 8, ref=(0, 1, 0))
    # A strip up the back, two ribs to push the boot off with, and the loop to pull it on by.
    p.sheet([[on(x, z, out if 37 < z < 213 else -.8) for x, out in ((11.4, -.8), (10.6, 1), (4, 1.2), (-4, 1.2), (-10.6, 1), (-11.4, -.8))] for z in (36, 38, 48, 60, 74, 90, 110, 135, 160, 185, 205, 212, 214)], green)
    for z in (43.4, 52.6):
        x = 23 * np.sin(np.linspace(-pi / 2, pi / 2, 13))
        p.tube([on(k, z, .4) for k in x], [2.8 * (1 - (k / 23.4) ** 2) ** .5 for k in x], green, 10, ref=(0, 0, 1))
    loop = curve([(0, 46.4, 210.6), (0, 51.4, 210), (0, 55, 203), (0, 55, 184), (0, 51.4, 174), (0, 46.4, 173.4)], 3)
    band(p, loop, [q - Vector((0, 40, 192)) for q in loop], 17, 3.4, cream)


@draw('rain_boots')
def rain_boots(p: Prop):
    """A pair of rubber boots: a thick lugged sole, a strip of rubber around the foot, a rolled rim, ribs at the heel and a pull loop."""
    p.stand((-58, 0, 0), turned(z=5.73))
    boot(p, 1)
    p.stand((62, -22, 0), turned(z=-11.46))
    boot(p, -1)
    p.stand()


# ---------- the rail ----------

@draw('peg_rail')
def peg_rail(p: Prop):
    """A board with a moulded edge, screwed to the wall, and eight turned pegs that lean up a little."""
    board, peg = p.paints
    edge = [(0, 0), (0, 9), (.5, 10), (2, 10.4), *arc((9.6, 10.6), 7.6, 180, 90, 6), (10.6, 18.3), (11, 19), (11.6, 19.8), (12.6, 20), (15, 20)]
    p.loft([[(x, -y, 50 + z) for x, z in oblong(1600 - 2 * i, 100 - 2 * i, 20 - i * .9, 8)] for i, y in edge], board)
    lean = facing((0, -76, 12))
    for k in range(8):
        p.turn((-700 + 200 * k, -20, 50), [(0, -8), (15, -2), (15.4, .6), (14.8, 2.4), (12.6, 3.6), (10.6, 4.2), (9.4, 5.6), (8.5, 9), (8.3, 15), (8.7, 24), (9, 32), (8.6, 40), (7.9, 45), (7.7, 48.6), (8.6, 52),
                                           (11.4, 55.4), (14.4, 59), (15.9, 63.4), (15.8, 67.6), (13.8, 72), (10, 75.4), (5, 77), (0, 77.4)], peg, lean, 28)
    for x, turn in ((-776, 20), (-400, 75), (0, -35), (400, 10), (776, 50)):
        p.turn((x, -20, 50), [(8.6, -.4), (8.4, .9), (7, 1.5), (6, .9)], ('#D3A24A', 'brass'), FRONT, 24)
        p.screw((x, -20.2, 50), 6.2, ('#D3A24A', 'brass'), FRONT @ turned(z=turn))
