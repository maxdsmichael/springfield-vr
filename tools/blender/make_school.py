"""Original CC0 furniture and props for a small school: ordinary things, in our own shapes.

Run blender -b --python tools/blender/make_school.py
Add -- and some names to make only those: ... make_school.py -- reading_table play_ball
"""
import math
import random
import sys
from pathlib import Path

import bmesh
from mathutils import Matrix, Vector
from mathutils.geometry import delaunay_2d_cdt

sys.path.insert(0, str(Path(__file__).parent))
import make_dining
from make_hero_models import add_box, lathe, sweep_tube

SIDES = 13   # round a tube: with 12 or fewer the ink draws a line along every facet
INK, STEEL, CHROME, PAPER = '#2B2926', '#AEB7BD', '#C9D1D6', '#FBF6E8'
TEAL, YELLOW, CORAL, BLUE, GREEN, ORANGE = '#4F8C94', '#E8B23A', '#E06754', '#3F6FA8', '#5E9E5A', '#E58B3A'

AXES = {'z': lambda a, b, c: (a, b, c), 'y': lambda a, b, c: (a, c, b), 'x': lambda a, b, c: (c, a, b)}


# ---- outlines, as lists of (a, b), counter-clockwise ----
def rect(x0, y0, x1, y1):
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


def rounded(x0, y0, x1, y1, r, n=4):
    """A rectangle with round corners. r is one radius, or four from the lower left round."""
    r = r if isinstance(r, tuple) else (r,) * 4
    out = []
    for (cx, cy, s, t), k, turn in zip(((x0, y0, 1, 1), (x1, y0, -1, 1), (x1, y1, -1, -1), (x0, y1, 1, -1)), r, (2, 3, 0, 1)):
        out += [(cx + s * k + k * math.cos((turn + i / n) * math.pi / 2),
                 cy + t * k + k * math.sin((turn + i / n) * math.pi / 2)) for i in range(n + 1)]
    return out


def oval(x, y, rx, ry=None, n=20):
    return [(x + rx * math.cos(i * math.tau / n), y + (ry or rx) * math.sin(i * math.tau / n)) for i in range(n)]


def area(outline):
    return sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(outline, outline[1:] + outline[:1])) / 2


def grown(outline, by):
    """The same shape, `by` metres larger all round. Under the shape itself it reads as a line round it."""
    pts = [Vector(p) for p in (outline if area(outline) > 0 else outline[::-1])]
    out = []
    for a, p, b in zip(pts[-1:] + pts[:-1], pts, pts[1:] + pts[:1]):
        u, v = (p - a).normalized(), (b - p).normalized()
        m = Vector((u.y + v.y, -u.x - v.x)).normalized()
        out.append(tuple(p + m * by / max(m.dot(Vector((u.y, -u.x))), .5)))
    return out


def stroke(points, width):
    """A brush stroke of one width along a path, with square corners. The path must not meet itself."""
    pts = [Vector(p) for p in points]
    left, right = [], []
    for i, p in enumerate(pts):
        a = (p - pts[i - 1]).normalized() if i else (pts[1] - p).normalized()
        b = (pts[i + 1] - p).normalized() if i + 1 < len(pts) else a
        m = (a + b).normalized() if (a + b).length > 1e-4 else a
        side = Vector((-m.y, m.x)) * width / 2 / max(m.dot(a), .5)
        left.append(tuple(p - side))
        right.append(tuple(p + side))
    return left + right[::-1]


def save(name, bm, colours):
    """Smooth, so the file keeps each piece's corners joined. The build marks the sharp edges again."""
    for f in bm.faces:
        f.smooth = True
    make_dining.save(name, bm, colours)


# ---- solids ----
def paint(bm, layers, place, dots=()):
    """Flat shapes laid over each other, the later on top, cut into one sheet. Nothing overlaps, so nothing
    flickers, and the ink leaves the colours alone. A colour of None cuts a hole. place turns (a, b) into a point.
    dots are extra corners, for a sheet that place bends."""
    coords, faces = [], []
    for outline, _ in layers:
        outline = [Vector(p) for p in outline]
        faces.append(list(range(len(coords), len(coords) + len(outline))))
        coords += outline if area(outline) > 0 else outline[::-1]
    points, _, tris, _, _, owners = delaunay_2d_cdt(coords + [Vector(d) for d in dots], [], faces, 1, 1e-6)
    made, out = [bm.verts.new(place(*p)) for p in points], []
    for tri, under in zip(tris, owners):
        mat = layers[max(under)][1] if under else None
        if mat is not None:
            out.append(bm.faces.new([made[i] for i in tri]))
            out[-1].material_index = mat
    for v in made:
        if not v.link_faces:
            bm.verts.remove(v)
    return out


def board(bm, layers, back, place, edge):
    """A painted sheet with a body: back is the way and distance to its other side."""
    front = paint(bm, layers, place)
    rim = [e for e in {e for f in front for e in f.edges} if len(e.link_faces) == 1]
    new = bmesh.ops.extrude_edge_only(bm, edges=rim)['geom']
    bmesh.ops.translate(bm, verts=[v for v in new if isinstance(v, bmesh.types.BMVert)], vec=back)
    for f in new:
        if isinstance(f, bmesh.types.BMFace):
            f.material_index = edge
    far = [e for e in new if isinstance(e, bmesh.types.BMEdge) and len(e.link_faces) == 1]
    for f in bmesh.ops.triangle_fill(bm, edges=far, use_beauty=True)['geom']:
        if isinstance(f, bmesh.types.BMFace):
            f.material_index = edge


def prism(bm, outline, lo, hi, mat, axis='z', edge=None):
    """An outline pushed straight through, along x, y or z."""
    low, high = [[bm.verts.new(AXES[axis](a, b, c)) for a, b in outline] for c in (lo, hi)]
    for ring in (low, high):
        bm.faces.new(ring).material_index = mat
    for i in range(len(outline)):
        bm.faces.new((low[i - 1], low[i], high[i], high[i - 1])).material_index = mat if edge is None else edge


def pierced(bm, outline, holes, lo, hi, mat, axis='y'):
    """A panel with holes right through it."""
    board(bm, [(outline, mat)] + [(h, None) for h in holes], Vector(AXES[axis](0, 0, hi - lo)),
          lambda a, b: AXES[axis](a, b, lo), mat)


def loft(bm, rings, mat, ends=True):
    rows = [[bm.verts.new(p) for p in ring] for ring in rings]
    made = [[bm.faces.new((a[i - 1], a[i], b[i], b[i - 1])) for i in range(len(a))] for a, b in zip(rows, rows[1:])]
    if ends:
        made.append([bm.faces.new(rows[0]), bm.faces.new(rows[-1])])
    for f in sum(made, []):
        f.material_index = mat
    return made


def cushion(bm, box, r, soft, lo, hi, mat, axis='z', turn=Matrix(), n=7):
    """A block with round corners and a soft rim, which turns in steps too small for the ink to draw."""
    rings = []
    r = r if isinstance(r, tuple) else (r,) * 4
    for i in range(n + 1):
        a = math.pi * (i / n - .5)
        d = soft * (1 - math.cos(a))
        c = (lo + soft if a < 0 else hi - soft) + soft * math.sin(a)
        ring = rounded(box[0] + d, box[1] + d, box[2] - d, box[3] - d, tuple(max(k - d, .001) for k in r))
        rings.append([turn @ Vector(AXES[axis](u, v, c)) for u, v in ring])
    return loft(bm, rings, mat)


def tube(bm, points, r, mat, bend=.03, ends=True, sides=SIDES):
    """A bent pipe. Its corners turn in steps too small for the ink to draw."""
    pts = [Vector(p) for p in points]
    path = [pts[0]]
    for a, b, c in zip(pts, pts[1:], pts[2:]):
        u, v = (a - b), (c - b)
        half = u.angle(v) / 2
        n = max(1, math.ceil((math.pi / 2 - half) / .21))
        t = min(bend / math.tan(half), u.length * .49, v.length * .49)
        u, v = u.normalized(), v.normalized()
        mid = b + (u + v).normalized() * (t / math.cos(half))
        p, q = b + u * t - mid, b + v * t - mid
        path += [mid + p.normalized().slerp(q.normalized(), i / n) * p.length for i in range(n + 1)]
    path.append(pts[-1])
    sweep_tube(bm, path, [r] * len(path), sides=sides, cap_start=ends, cap_end=ends, mat_idx=mat)


def ring(bm, centre, big, small, mat, around=24, sides=SIDES):
    """A hoop lying flat."""
    rows = [[bm.verts.new(Vector(centre) + Vector(((big + small * math.cos(b)) * math.cos(a), (big + small * math.cos(b)) * math.sin(a), small * math.sin(b))))
             for b in (j * math.tau / sides for j in range(sides))] for a in (i * math.tau / around for i in range(around))]
    for i in range(around):
        for j in range(sides):
            bm.faces.new((rows[i - 1][j - 1], rows[i][j - 1], rows[i][j], rows[i - 1][j])).material_index = mat


def ball(bm, centre, r, mat, sides=18, rows=9, squash=1.0):
    before = set(bm.faces)
    lathe(bm, [(r * math.sin(i * math.pi / rows), -r * squash * math.cos(i * math.pi / rows)) for i in range(rows + 1)], Vector(centre), sides, mat)
    return set(bm.faces) - before


# ---- furniture ----
def lunch_table():
    """Seats twelve on its own benches, and folds up at the gap in the middle."""
    bm = bmesh.new()
    for end in (-1, 1):
        x0, x1 = sorted((end * .006, end * 1.5))
        for y0, y1, z, mat in ((-.38, .38, .69, 0), (-.75, -.47, .405, 2), (.47, .75, .405, 2)):
            prism(bm, rounded(x0, y0, x1, y1, .05), z, z + .03, mat, edge=1 if mat == 0 else 2)
        for x in (end * .42, end * 1.22):
            tube(bm, [(x, -.61, .405), (x, -.61, .04), (x, .61, .04), (x, .61, .405)], .016, 3, bend=.08, ends=False)
            for y in (-.24, .24):
                tube(bm, [(x, y, .04), (x, y, .69)], .016, 3, ends=False)
            for y in (-.45, .45):
                add_box(bm, (x - .024, y - .032, 0), (x + .024, y + .032, .026), 4)
        tube(bm, [(end * .08, 0, .677), (end * 1.36, 0, .677)], .013, 3)
    save('lunch_table', bm, ['#F3ECD8', TEAL, ORANGE, '#8E989E', INK])


def chair_sheet(bm):
    # How far back, how high and how wide the sheet is, from its front lip to the top of its back.
    line = [(-.205, .366, .130), (-.196, .377, .160), (-.178, .384, .180), (-.140, .387, .190), (-.050, .384, .193),
            (.040, .381, .190), (.100, .385, .182), (.135, .398, .174), (.158, .424, .166), (.173, .465, .160),
            (.185, .530, .164), (.195, .590, .170), (.203, .635, .168), (.208, .662, .152), (.211, .680, .120)]
    cols, last = 6, len(line) - 1
    top, low = [], []
    for i, (y, z, half) in enumerate(line):
        ahead, behind = line[min(i + 1, last)], line[max(i - 1, 0)]
        out = Vector((0, behind[1] - ahead[1], ahead[0] - behind[0])).normalized()   # towards whoever sits on it
        top.append([bm.verts.new(Vector((half * u, y, z)) + out * .014 * u * u) for u in (2 * c / cols - 1 for c in range(cols + 1))])
        # The two skins share their rim, so its edge is one line and not two.
        low.append([v if i in (0, last) or c in (0, cols) else bm.verts.new(v.co - out * .010) for c, v in enumerate(top[-1])])
    slot = {(11, 2), (11, 3)}   # to carry it by
    for i in range(last):
        for c in range(cols):
            if (i, c) not in slot:
                for skin in (top, low):
                    bm.faces.new((skin[i][c], skin[i][c + 1], skin[i + 1][c + 1], skin[i + 1][c]))
    round_slot = [(11, 2), (11, 3), (11, 4), (12, 4), (12, 3), (12, 2)]
    for (i, c), (j, d) in zip(round_slot, round_slot[1:] + round_slot[:1]):
        bm.faces.new((top[i][c], top[j][d], low[j][d], low[i][c]))


def chair_frame(bm):
    for s in (-1, 1):
        tube(bm, [(s * .185, -.20, .01), (s * .150, -.16, .364), (s * .150, .125, .366), (s * .185, .205, .01)], .010, 1, bend=.035, ends=False)
        for y in (-.20, .205):
            lathe(bm, [(0, 0), (.0135, 0), (.0135, .024), (0, .024)], Vector((s * .1845, y, 0)), SIDES, 2)
    for y in (-.12, .075):
        tube(bm, [(-.15, y, .368), (.15, y, .368)], .009, 1, ends=False)     # these carry the seat


def school_chairs():
    """A child's stacking chair: one bent plastic sheet on a tube frame. And five of them, put away."""
    bm = bmesh.new()
    chair_sheet(bm)
    chair_frame(bm)
    save('school_chair', bm, [ORANGE, '#8E989E', INK])
    bm = bmesh.new()
    chair_frame(bm)
    for i in range(5):
        old = set(bm.verts)
        chair_sheet(bm)
        for x in (-.15, .15):   # the upper legs vanish behind the sheet below, so only their tops are here
            tube(bm, [(x, -.13, .376), (x, .11, .376)], .011, 1)
        bmesh.ops.transform(bm, verts=[v for v in bm.verts if v not in old],
                            matrix=Matrix.Translation(((0, .004, -.003, .005, 0)[i], -.008 * i, .058 * i)))
    save('chair_stack', bm, [ORANGE, '#8E989E', INK])


def reading_table():
    """Four children round it: 1.40 m by 0.80 m, 0.60 m high."""
    bm = bmesh.new()
    prism(bm, rounded(-.70, -.40, .70, .40, .09), .572, .600, 0, edge=1)
    for y in (-.31, .31):
        tube(bm, [(-.62, y * 1.05, .01), (-.56, y, .555), (.56, y, .555), (.62, y * 1.05, .01)], .017, 2, bend=.05, ends=False)
        for x in (-.619, .619):
            lathe(bm, [(0, 0), (.022, 0), (.022, .03), (0, .03)], Vector((x, y * 1.05, 0)), SIDES, 3)
    for x in (-.40, .40):
        tube(bm, [(x, -.31, .555), (x, .31, .555)], .013, 2, ends=False)
    save('reading_table', bm, ['#E9C99A', TEAL, '#8E989E', INK])


def swivel_chair():
    """The issue desk's chair. Everything over the column is one group of pieces, so it can turn."""
    bm = bmesh.new()
    for i in range(5):
        turn = Matrix.Rotation(i * math.tau / 5 + .3, 3, 'Z')
        sweep_tube(bm, [turn @ Vector(p) for p in ((.02, 0, .105), (.16, 0, .092), (.27, 0, .066))], [.021, .018, .013],
                   sides=SIDES, cap_end=True, mat_idx=1)
        at = turn @ Vector((.262, 0, .028))
        side = turn @ Vector((0, 1, 0))
        sweep_tube(bm, [at - side * .019, at + side * .019], [.028, .028], sides=16, cap_start=True, cap_end=True, mat_idx=1)
    lathe(bm, [(0, .07), (.034, .07), (.036, .13), (.024, .135), (.024, .30), (0, .30)], Vector(), 16, 1)
    lathe(bm, [(0, .301), (.016, .301), (.016, .40), (.075, .405), (.075, .425), (0, .425)], Vector(), 16, 1)
    cushion(bm, (-.22, -.215, .22, .205), .085, .030, .425, .492, 0)
    tube(bm, [(0, .06, .418), (0, .245, .418), (0, .262, .70)], .014, 1, bend=.06)
    cushion(bm, (-.19, .64, .19, .89), .075, .022, .222, .272, 0, axis='y', turn=Matrix.Translation((0, 0, .765)) @ Matrix.Rotation(-.12, 4, 'X') @ Matrix.Translation((0, 0, -.765)))
    save('swivel_chair', bm, ['#3A7F8B', '#4A5055'])


def school_door(name, colour):
    """A leaf 1.05 m wide with a tall narrow window on its opening side, low enough for a child to be seen through."""
    bm = bmesh.new()
    window = rounded(.20, .78, .38, 1.80, .03)
    pierced(bm, rect(-.525, .008, .525, 2.165), [window], -.02, .02, 0)
    prism(bm, window, -.006, .006, 1, axis='y')
    for y in (-.023, .020):
        add_box(bm, (-.485, y, .04), (.485, y + .003, .29), 2)
    for z in (.20, 1.05, 1.90):     # the hinges are pieces of their own: they stay on the frame
        sweep_tube(bm, [Vector((-.531, .020, z)), Vector((-.531, .020, z + .10))], [.008, .008], sides=SIDES, cap_start=True, cap_end=True, mat_idx=2)
    save(name, bm, [colour, '#CFE6EC', CHROME])


def wall_hoop():
    """A basketball ring at child size, with its board. The middle of the ring is 0.40 m in front of the board."""
    bm = bmesh.new()
    board(bm, [(rounded(-.55, -.12, .55, .68, .08), 0), (rounded(-.515, -.085, .515, .645, .055), 1), (rounded(-.485, -.055, .485, .615, .035), 0),
               (rect(-.25, .04, .25, .40), 1), (rect(-.215, .075, .215, .365), 0)],
          Vector((0, .03, 0)), lambda x, z: (x, -.13, z), 1)
    for s in (-1, 1):
        add_box(bm, (s * .30 - .02, -.10, -.02), (s * .30 + .02, 0, .50), 3)
    add_box(bm, (-.09, -.150, -.06), (.09, -.130, .035), 2)
    for s in (-1, 1):
        tube(bm, [(s * .07, -.15, 0), (s * .10, -.315, 0)], .009, 2, ends=False)
    ring(bm, (0, -.53, 0), .225, .011, 2)
    save('wall_hoop', bm, ['#FBF8EE', TEAL, '#E2683C', '#6F7A80'])


def hoop_net():
    """Knotted cord. Kept apart from the ring so the ink draws round the cords and not along them."""
    bm = bmesh.new()
    rows = [(.224, 0), (.200, -.09), (.172, -.18), (.152, -.27), (.150, -.35)]
    count = 11
    knot = lambda k, j: Vector((rows[j][0] * math.cos((k + j / 2) * math.tau / count), rows[j][0] * math.sin((k + j / 2) * math.tau / count), rows[j][1]))
    for j in range(len(rows) - 1):
        for k in range(count):
            for step in (0, -1):
                sweep_tube(bm, [knot(k, j), knot(k + step, j + 1)], [.0055, .0055], sides=4, mat_idx=0)
    save('hoop_net', bm, ['#F7F4EA'])


def school_range():
    """A steel range for a school kitchen, hollow behind its oven door. The door is a piece of its own, and its window
    is the part behaviours/stove.gd clears for its own glass. Burners stand where that behaviour lights them."""
    bm = bmesh.new()
    pierced(bm, rect(-.45, .10, .45, .80), [rect(-.321, .226, .321, .742)], -.30, -.246, 0)      # it reaches back to the oven
    for lo, hi in (((-.45, -.28, .10), (-.33, .315, .90)), ((.33, -.28, .10), (.45, .315, .90)), ((-.33, .26, .10), (.33, .315, .90)),
                   ((-.33, -.28, .10), (.33, .26, .20)), ((-.33, -.28, .78), (.33, .26, .90))):
        add_box(bm, lo, hi, 0)
    add_box(bm, (-.43, -.25, 0), (.43, .30, .10), 2)
    add_box(bm, (-.45, -.318, .80), (.45, -.28, .90), 1)     # the dials stand on this
    add_box(bm, (-.46, -.325, .90), (.46, .315, .925), 0)
    add_box(bm, (-.46, .285, .925), (.46, .315, 1.07), 0)
    prism(bm, rounded(-.36, -.235, .36, .215, .03), .925, .9275, 2)
    for x in (-.237, .237):
        for y in (-.1125, .098):
            ring(bm, (x, y, .951), .088, .007, 2, around=20, sides=6)
            for i in range(4):
                turn = Matrix.Translation((x, y, 0)) @ Matrix.Rotation(math.pi / 4 + i * math.pi / 2, 4, 'Z')
                add_box(bm, (.045, -.005, .944), (.092, .005, .958), 2, turn)
                add_box(bm, (.083, -.006, .9275), (.095, .006, .950), 2, turn)
    # The door: 0.70 m by 0.53 m.
    pierced(bm, rect(-.35, .235, .35, .765), [rect(-.302, .2765, .302, .6545)], -.334, -.302, 0)
    prism(bm, rect(-.302, .2765, .302, .6545), -.322, -.314, 3, axis='y')
    tube(bm, [(-.27, -.334, .710), (-.27, -.375, .710), (.27, -.375, .710), (.27, -.334, .710)], .011, 4, bend=.022, ends=False)
    # The gas pipe goes into the wall. It also puts the range's middle where that behaviour measures from.
    sweep_tube(bm, [Vector((.30, .315, .30)), Vector((.30, .386, .30))], [.012, .012], sides=8, cap_end=True, mat_idx=2)
    save('school_range', bm, ['#C3CACD', '#596268', '#33383C', '#46525A', CHROME])


def range_canopy():
    """A plain steel hood and its flue, 1.05 m tall. It hangs over the range and does nothing."""
    bm = bmesh.new()
    square = lambda x, y0, y1, z: [(-x, y0, z), (x, y0, z), (x, y1, z), (-x, y1, z)]
    loft(bm, [square(.50, -.46, .34, 0), square(.50, -.46, .34, .07), square(.17, 0, .34, .40), square(.17, 0, .34, 1.05)], 0, ends=False)
    faces = loft(bm, [square(.50, -.46, .34, 0), square(.46, -.42, .30, 0), square(.40, -.36, .25, .06)], 1, ends=False)
    bm.faces.new([bm.verts.new(p) for p in square(.40, -.36, .25, .06)]).material_index = 1
    for f in faces[0]:
        f.material_index = 0
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    save('range_canopy', bm, ['#C3CACD', '#596268'])


def pendant_row():
    """Four opal globes on one line, 2.9 m apart, hung from z 0. Each globe is a piece of its own. And the rim for a ceiling dome."""
    bm = bmesh.new()
    for i in range(4):
        y = 2.9 * (i - 1.5)
        lathe(bm, [(0, 0), (.075, 0), (.075, -.018), (.030, -.040), (.009, -.044), (.009, -.70), (.052, -.715), (.064, -.752)], Vector((0, y, 0)), 16, 1)
        ball(bm, (0, y, -.925), .185, 0, 20, 10)
    save('pendant_row', bm, ['#FFF6DC', '#A66E3E'])
    bm = bmesh.new()
    lathe(bm, [(.165, -.022), (.205, -.022), (.210, -.016), (.210, 0), (0, 0)], Vector(), 24, 0)
    save('lamp_rim', bm, ['#C9A43A'])


def school_basin():
    """A wall-hung basin for a child, 0.50 m wide, with its spout and the trap under it. The taps are added in the room."""
    bm = bmesh.new()
    rim = lambda k, z, up=0: [Vector((x * k, .21 + (y - .21) * k, z)) for x, y in rounded(-.25, -.21, .25, .21, (.14, .14, .02, .02), n=5)]
    loft(bm, [rim(1, .20), rim(1, .165), rim(.93, .10), rim(.72, .035), rim(.50, .01)], 0, ends=False)
    bm.faces.new([bm.verts.new(p) for p in rim(.50, .01)]).material_index = 0
    bowl = lambda k, z: [(.185 * k * math.cos(a), -.045 + .125 * k * math.sin(a), z) for a in (i * math.tau / 24 for i in range(24))]
    paint(bm, [([(p.x, p.y) for p in rim(1, 0)], 0), ([p[:2] for p in bowl(1, 0)], None)], lambda x, y: (x, y, .20))
    faces = loft(bm, [bowl(1, .20), bowl(.975, .188), bowl(.93, .150), bowl(.80, .110), bowl(.55, .082), bowl(.12, .075)], 0, ends=False)
    bm.faces.new([bm.verts.new(p) for p in bowl(.12, .075)]).material_index = 2
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    tube(bm, [(0, .150, .20), (0, .150, .315), (0, .030, .315), (0, .030, .285)], .011, 1, bend=.035)
    lathe(bm, [(0, .20), (.024, .20), (.022, .212), (0, .212)], Vector((0, .150, 0)), 16, 1)
    tube(bm, [(0, -.03, .015), (0, -.03, -.10), (0, .09, -.10), (0, .09, -.03), (0, .205, -.03)], .017, 1, bend=.04)
    save('school_basin', bm, ['#FBFAF4', CHROME, '#4A5055'])


def radiator():
    """Eleven iron columns, 1.1 m wide, for under a window."""
    bm = bmesh.new()
    for i in range(11):
        x = -.50 + .10 * i
        prism(bm, rounded(-.105, .07, -.015, .58, .042), x - .036, x + .036, 0, axis='x')
    for z in (.13, .52):
        sweep_tube(bm, [Vector((-.55, -.06, z)), Vector((.55, -.06, z))], [.020, .020], sides=SIDES, cap_start=True, cap_end=True, mat_idx=0)
    for x in (-.40, .40):
        add_box(bm, (x - .025, -.10, 0), (x + .025, -.02, .09), 0)
    sweep_tube(bm, [Vector((.535, -.06, .13)), Vector((.60, -.06, .13))], [.024, .024], sides=SIDES, cap_start=True, cap_end=True, mat_idx=1)
    save('radiator', bm, ['#F0EAD8', '#4A5055'])


def lectern():
    """A speaker's stand, 1.12 m high at the back of its sloping top, with the wing's boat on its front."""
    bm = bmesh.new()
    prism(bm, rounded(-.25, -.19, .25, .19, .04), 0, .045, 1)
    square = lambda x, y0, y1, z: [(-x, y0, z), (x, y0, z), (x, y1, z), (-x, y1, z)]
    loft(bm, [square(.15, -.10, .10, .045), [(-.19, -.13, 1.045), (.19, -.13, 1.045), (.19, .13, .960), (-.19, .13, .960)]], 0)
    slope = Matrix.Translation((0, 0, 1.02)) @ Matrix.Rotation(math.radians(-18), 4, 'X')
    add_box(bm, (-.28, -.21, -.02), (.28, .21, .012), 1, slope)
    add_box(bm, (-.28, .19, .012), (.28, .21, .036), 1, slope)
    board(bm, [(rounded(-.115, .52, .115, .72, .03), 2)] + [(o, m + 3) for o, m in paper_boat(-.08, .575, .16)], Vector((0, .02, 0)), lambda x, z: (x, -.135, z), 1)
    save('lectern', bm, ['#A66E3E', '#6E4726', TEAL, PAPER, '#E7DFC8', '#CFC5AB'])


def beanbags():
    for name, colours in (('floor_beanbag', [YELLOW, '#F2D27E']), ('floor_beanbag_coral', [CORAL, '#F0A392']), ('floor_beanbag_blue', [BLUE, '#8FB0D6'])):
        beanbag(name, colours)


def beanbag(name, colours):
    """A sag of two-coloured panels, dented for a child to sit in, with its back pulled up."""
    bm = bmesh.new()
    count = 24
    rows = [(.30, 0, 0), (.375, .035, 0), (.42, .11, 0), (.425, .20, .005), (.395, .29, .02), (.345, .365, .05), (.285, .43, .085), (.215, .495, .12), (.135, .555, .145), (.05, .59, .155)]
    rings = []
    for j, (r, z, back) in enumerate(rows):
        ring_ = []
        for i in range(count):
            a = i * math.tau / count
            front = max(0, -math.sin(a)) ** 1.5    # the front falls away and leaves a seat
            low = z - front * max(0, z - .23) * .62
            ring_.append((r * math.cos(a), r * 1.02 * math.sin(a) + back * (1 - .5 * front), low))
        rings.append(ring_)
    made = loft(bm, rings, 0)
    for row in made[:-1]:
        for i, f in enumerate(row):
            f.material_index = (i // 4) % 2
    ball(bm, (0, .155, .592), .028, 1, 14, 7)
    save(name, bm, colours)


def desk_globe():
    """A schoolroom globe, 0.30 m across. The ball is a piece of its own, so it can spin. The land is made up."""
    bm = bmesh.new()
    middle = Vector((0, 0, .235))
    # Painted flat by longitude and latitude, then bent round the ball at the coasts and at dots kept clear of them.
    layers, coasts = [(rect(0, -90, 360, 90), 0), (rect(0, -90, 360, -75), 3), (rect(0, 75, 360, 90), 3)], []
    for lon, lat, wide, high, wobble, mat in ((58, 28, 40, 26, 0, 1), (74, -24, 20, 28, 2, 1), (168, 20, 46, 30, 4, 4), (205, -30, 24, 17, 1, 1), (292, 34, 38, 22, 3, 1), (302, -20, 26, 27, 5, 4), (252, 4, 9, 7, 0, 1), (126, -8, 8, 10, 2, 1)):
        coast = []
        for i in range(26):
            a = i * math.tau / 26
            k = 1 + .20 * math.sin(2 * a + wobble) + .13 * math.sin(3 * a + 2 * wobble) + .07 * math.sin(5 * a + wobble)
            coast.append((lon + wide * k * math.cos(a), lat + high * k * math.sin(a)))
        layers.append((coast, mat))
        coasts += coast
    dots = [(i * 15, j * 15) for i in range(25) for j in range(-6, 7)]
    dots = [d for d in dots if d[0] in (0, 360) or abs(d[1]) >= 75 or all(math.hypot(d[0] - c[0], d[1] - c[1]) > 6 for c in coasts)]
    paint(bm, layers, lambda lon, lat: middle + .15 * Vector((math.cos(math.radians(lat)) * math.cos(math.radians(lon)), math.cos(math.radians(lat)) * math.sin(math.radians(lon)), math.sin(math.radians(lat)))), dots)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    # The ink must find nothing to draw on it: lib/interact/spin.gd takes minutes over a spinning thing's own thin lines.
    assert all(len(e.link_faces) == 2 and e.calc_face_angle() < math.radians(30) for e in bm.edges)
    lathe(bm, [(0, 0), (.095, 0), (.095, .012), (.060, .026), (.016, .034), (.014, .062), (0, .062)], Vector((0, 0, 0)), 20, 2)
    arc = [middle + .168 * Vector((0, math.cos(a), math.sin(a))) for a in (math.radians(-90 + 180 * i / 14) for i in range(15))]
    sweep_tube(bm, arc, [.007] * 15, sides=SIDES, cap_start=True, cap_end=True, mat_idx=2)
    for z in (-1, 1):       # the pins it turns on
        sweep_tube(bm, [middle + Vector((0, 0, z * .149)), middle + Vector((0, 0, z * .168))], [.004, .004], sides=SIDES, mat_idx=2)
    save('desk_globe', bm, ['#5BA3C9', '#8CB45E', '#A66E3E', '#F7F4EA', '#D9B26A'])


# ---- things to hold ----
def book_row(name, seed):
    """Books on a shelf, 0.40 m of them, spines to the front, with the last one leaning."""
    bm = bmesh.new()
    random.seed(seed)
    covers = [TEAL, YELLOW, CORAL, BLUE, GREEN, '#8C5A86', '#D9C7A2']
    x, last = 0, None
    while x < .33:
        thick, deep, high = random.uniform(.016, .042), random.uniform(.15, .185), random.uniform(.19, .265)
        cover = random.choice([c for c in range(7) if c != last])
        band = random.choice([c for c in range(7) if c != cover])
        last = cover
        lean = Matrix()
        if x + thick >= .33:
            lean = Matrix.Translation((x + .062, 0, 0)) @ Matrix.Rotation(-.24, 4, 'Y') @ Matrix.Translation((-x, 0, 0))
        cuts = [0, high * .70, high * .82, high]
        front = [[bm.verts.new(lean @ Vector((u, -deep, z))) for z in cuts] for u in (x, x + thick)]
        rear = [[bm.verts.new(lean @ Vector((u, 0, z))) for z in (0, high)] for u in (x, x + thick)]
        for k in range(3):
            bm.faces.new((front[0][k], front[1][k], front[1][k + 1], front[0][k + 1])).material_index = band if k == 1 else cover
        for s in (0, 1):
            bm.faces.new(front[s] + rear[s][::-1]).material_index = cover
        for k, end in ((-1, 7), (0, 7)):
            bm.faces.new((front[0][k], front[1][k], rear[1][k], rear[0][k])).material_index = end
        bm.faces.new((rear[0][0], rear[1][0], rear[1][1], rear[0][1])).material_index = cover
        x += thick + .0015
    bmesh.ops.translate(bm, verts=bm.verts, vec=(-.20, .09, 0))
    save(name, bm, covers + [PAPER])


def backpack(name, main, second):
    """A child's bag, 0.28 m wide and 0.38 m tall, resting on its base."""
    bm = bmesh.new()
    rows = cushion(bm, (-.14, 0, .14, .38), (.055, .055, .125, .125), .045, -.075, .075, 0, axis='y')
    for f in rows[3]:
        f.material_index = 1            # the gusset with the zip in it
    cushion(bm, (-.105, .03, .105, .205), (.04, .04, .04, .04), .022, -.122, -.055, 1, axis='y')
    tube(bm, [(-.075, -.119, .165), (.075, -.119, .165)], .0045, 2)
    add_box(bm, (.058, -.128, .135), (.068, -.121, .165), 2)
    tube(bm, [(-.040, .02, .365), (-.036, .02, .415), (.036, .02, .415), (.040, .02, .365)], .009, 2, bend=.025, ends=False)
    for s in (-1, 1):
        tube(bm, [(s * .055, .060, .335), (s * .075, .125, .27), (s * .085, .120, .14), (s * .095, .055, .035)], .013, 2, bend=.06, ends=False)
    save(name, bm, [main, second, INK])


def lunch_box():
    """A tin case with a lid, two catches and a boat on its front."""
    bm = bmesh.new()
    box = (-.115, 0, .115, .165)
    cushion(bm, box, .035, .014, -.045, .045, 0, axis='y')
    prism(bm, rounded(-.1175, 0, .1175, .1675, .0375), -.005, .005, 1, axis='y')
    picture = [(rounded(-.095, .02, .095, .145, .022), 2)]
    picture += [([(-.095 + .022, .02), (.095 - .022, .02), (.0935, .034), (.0935, .058), (.06, .052), (.03, .060), (0, .052), (-.03, .060), (-.06, .052), (-.0935, .058), (-.0935, .034)], 3)]
    picture += [(shape, mat + 4) for shape, mat in paper_boat(-.045, .050, .09)]
    board(bm, picture, Vector((0, .003, 0)), lambda x, z: (x, -.0465, z), 1)
    for x in (-.065, .065):
        add_box(bm, (x - .011, -.018, .160), (x + .011, .018, .172), 7)
    tube(bm, [(-.045, 0, .165), (-.040, 0, .198), (.040, 0, .198), (.045, 0, .165)], .006, 7, bend=.018)
    save('lunch_box', bm, [CORAL, '#B94A3A', '#CDE7EC', TEAL, PAPER, '#E7DFC8', '#CFC5AB', '#D9B44A'])


def paper_boat(x, z, wide):
    """The wing's own sign: a boat folded from one sheet. The outlines and tones (0 light, 1 middle, 2 dark), lower left at x, z."""
    at = lambda *points: [(x + a * wide, z + b * wide) for a, b in points]
    return [(at((.30, .22), (.70, .22), (.50, .62)), 1), (at((.50, .22), (.70, .22), (.50, .62)), 2),
            (at((.20, 0), (.80, 0), (1, .27), (.70, .22), (.50, .27), (.30, .22), (0, .27)), 0),
            (at((.50, 0), (.80, 0), (1, .27), (.70, .22), (.50, .27)), 1)]


LETTERS = {   # strokes on a grid 4 wide and 6 high. No stroke may close on itself: O is two halves
    'A': '002640 1232', 'B': '0006 063645443303 033342413000', 'C': '4536160501103041', 'D': '0006 062644422000', 'E': '46060040 0333',
    'F': '460600 0333', 'G': '45361605011030414323', 'H': '0600 4640 0343', 'I': '2620', 'J': '4641301001', 'K': '0600 460340', 'L': '060040',
    'M': '0006234640', 'N': '00064046', 'O': '261605011020 203041453626', 'P': '0006 063645443303', 'Q': '261605011020 203041453626 2240', 'R': '0006 063645443303 2340',
    'S': '453616050413334241301001', 'T': '0646 2620', 'U': '060110304146', 'V': '062046', 'W': '0610233046', 'X': '0640 4600', 'Y': '062346 2320',
    'Z': '06460040', '?': '05163645442322', '!': '2622', "'": '2624', '-': '1333', ':': '', '.': '', ',': '2120'}


def letters(text, x, z, high, mat, bold=.17):
    """Our own capitals, as strokes of one brush. x is where they start, z the line they stand on. Returns layers, and how wide they came out."""
    u, out = high / 6, []
    for ch in text:
        narrow = ch in "I!.:,'"
        shift = -1.4 * u if narrow else 0
        for run in LETTERS.get(ch, '').split():
            out.append((stroke([(x + shift + int(run[i]) * u, z + int(run[i + 1]) * u) for i in range(0, len(run), 2)], high * bold), mat))
        for dot in {'.': (0,), '!': (0,), '?': (0,), ':': (0, 3)}.get(ch, ()):
            out.append((rect(x + shift + 1.45 * u, z + dot * u - high * bold / 2, x + shift + 2.55 * u, z + dot * u + high * bold / 2), mat))
        x += u * (2.6 if ch == ' ' else 2.8 if narrow else 5.6)
    return out, x - u * 1.2


def lettered(text, middle, z, high, mat, bold=.17):
    """The same, centred."""
    wide = letters(text, 0, 0, high, mat, bold)[1]
    return letters(text, middle - wide / 2 + high * .05, z, high, mat, bold)[0]


def milk_carton():
    """A third of a pint with a plain label."""
    bm = bmesh.new()
    h, top, ridge = .034, .078, .102
    base, eaves = [[bm.verts.new((x, y, z)) for x, y in ((-h, -h), (h, -h), (h, h), (-h, h))] for z in (0, top)]
    peak = [bm.verts.new((s * (h - .002), y, ridge)) for y in (-.0012, .0012) for s in (-1, 1)]   # left and right, front then back
    fold = [bm.verts.new((s * .010, 0, ridge - .004)) for s in (-1, 1)]
    bm.faces.new(base).material_index = 0
    for i in (1, 2, 3):
        bm.faces.new((base[i], base[(i + 1) % 4], eaves[(i + 1) % 4], eaves[i])).material_index = 0
    bm.faces.new((eaves[0], eaves[1], peak[1], peak[0])).material_index = 1
    bm.faces.new((eaves[2], eaves[3], peak[2], peak[3])).material_index = 1
    for (a, b), front, rear, inner in (((eaves[1], eaves[2]), peak[1], peak[3], fold[1]), ((eaves[3], eaves[0]), peak[2], peak[0], fold[0])):
        first, second = (front, rear)
        bm.faces.new((a, b, inner)).material_index = 1
        bm.faces.new((b, second, inner)).material_index = 1
        bm.faces.new((first, a, inner)).material_index = 1
    word = lettered('MILK', 0, .034, .017, 2)
    wave = [(-h, .010)] + [(-h + 2 * h * i / 24, .018 + .0035 * math.sin(i * math.pi / 4)) for i in range(25)] + [(h, .010)]
    paint(bm, [(rect(-h, 0, h, top), 0), ([(-h, 0), (h, 0)] + wave[::-1][1:-1], 1)] + word, lambda x, z: (x, -h, z))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    add_box(bm, (-h + .002, -.0016, ridge), (h - .002, .0016, .116), 0)
    save('milk_carton', bm, ['#FBFAF4', '#5BA3C9', INK])


def lunch_tray():
    """A moulded tray with four hollows, 0.38 m wide."""
    bm = bmesh.new()
    tray(bm)
    save('lunch_tray', bm, ['#7FB7B5', '#6BA3A4'])


def tray(bm, under=0):
    outer = rounded(-.19, -.14, .19, .14, .035)
    wells = [(-.170, -.120, .030, .035), (.050, -.120, .170, .010), (.050, .030, .170, .120), (-.170, .055, .030, .120)]
    shapes = [rounded(*w, .022) for w in wells]
    paint(bm, [(outer, 0)] + [(s, None) for s in shapes], lambda x, y: (x, y, .022))
    for (x0, y0, x1, y1), shape in zip(wells, shapes):
        low = rounded(x0 + .007, y0 + .007, x1 - .007, y1 - .007, .015)
        loft(bm, [[(x, y, .022) for x, y in shape], [(x, y, .006) for x, y in low]], 1, ends=False)
        bm.faces.new([bm.verts.new((x, y, .006)) for x, y in low]).material_index = 1
    # Out over the rim, down, and in under it.
    wall = [[(x * k, y * k, z) for x, y in outer] for k, z in ((1, .022), (1, .016), (.93, .003), (.90, 0))]
    rows = loft(bm, wall, 0, ends=False)
    for f in rows[1] + rows[2] + [bm.faces.new([bm.verts.new(p) for p in wall[-1]])]:
        f.material_index = under
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)


def tray_stack():
    """Eight trays, put down by hand and so not quite straight. Only the top one is whole: of the others you see the rims.
    Each has a dark lip under it, so they read as a stack without an ink line on every edge."""
    bm = bmesh.new()
    random.seed(5)
    place = [Matrix.Translation((random.uniform(-.004, .004), random.uniform(-.004, .004), .0165 * i - .003)) @ Matrix.Rotation(random.uniform(-.03, .03), 4, 'Z') for i in range(8)]
    outer = rounded(-.19, -.14, .19, .14, .035, n=3)
    rims = loft(bm, [[at @ Vector((x * k, y * k, z)) for x, y in outer] for at in place[:7] for k, z in ((.93, .003), (1, .016), (1, .022))][:-1], 0)
    for i, row in enumerate(rims):
        for f in row:
            f.material_index = 0 if i % 3 == 1 else 2
    old = set(bm.verts)
    tray(bm, 2)
    bmesh.ops.transform(bm, verts=[v for v in bm.verts if v not in old], matrix=place[7])
    save('tray_stack', bm, ['#7FB7B5', '#6BA3A4', '#3B6E76'])


def bowl_stack():
    """Five soup bowls, one in another, 0.14 m across. Again only the top one is whole."""
    bm = bmesh.new()
    rims = sum([[(.064, .052 + .017 * i), (.071, .067 + .017 * i), (.071, .071 + .017 * i)] for i in range(5)], [])
    lathe(bm, [(0, 0), (.032, 0), (.034, .008), (.055, .026)] + rims + [(.066, .139), (.050, .106), (.026, .092), (0, .090)], Vector(), 16, 0)
    save('bowl_stack', bm, ['#F4F1E6'])


def stock_pot():
    """A cook's pot for a hundred bowls of soup, 0.30 m across, open at the top."""
    bm = bmesh.new()
    lathe(bm, [(0, 0), (.138, 0), (.146, .008), (.146, .205), (.153, .210), (.153, .216), (.140, .216), (.140, .014), (0, .014)], Vector(), 24, 0)
    for s in (-1, 1):
        prism(bm, stroke([(s * x, y) for x, y in ((.140, -.048), (.176, -.048), (.190, -.034), (.190, .034), (.176, .048), (.140, .048))], .015), .158, .173, 1)
    save('stock_pot', bm, ['#B9C2C7', '#59636A'])


def chopping_board():
    """Carrots, half of them sliced."""
    bm = bmesh.new()
    prism(bm, rounded(-.21, -.14, .21, .14, .03), 0, .018, 0)
    for x, y, a, long in ((-.12, .045, .30, .17), (-.10, -.005, -.12, .16), (-.13, -.06, .16, .18)):
        turn = Matrix.Translation((x, y, .036)) @ Matrix.Rotation(a, 4, 'Z')
        sweep_tube(bm, [turn @ Vector((-long / 2 + long * t, 0, -.004 * t)) for t in (0, .06, .5, .93, 1)], [.010, .017, .014, .006, .002], sides=SIDES, cap_start=True, cap_end=True, mat_idx=1)
        for j in (-1, 0, 1):
            sweep_tube(bm, [turn @ Vector((-long / 2, 0, 0)), turn @ Vector((-long / 2 - .040, j * .016, .006))], [.004, .002], sides=6, cap_end=True, mat_idx=2)
    random.seed(3)
    for i in range(11):
        x, y = .06 + .036 * (i % 4) + random.uniform(-.006, .006), -.075 + .055 * (i // 4) + random.uniform(-.006, .006)
        lathe(bm, [(0, .018), (.015, .018), (.015, .026), (0, .026)], Vector((x, y, 0)), SIDES, 1)
    save('chopping_board', bm, ['#D9B07A', ORANGE, GREEN])


def washroom_mirror():
    """1.10 m by 0.62 m in a thin steel frame. Its back is at y 0. The mirror behaviour finds the glass by its blue."""
    bm = bmesh.new()
    glass = rect(-.53, .02, .53, .60)
    pierced(bm, rounded(-.55, 0, .55, .62, .03), [glass], -.022, 0, 0)
    prism(bm, glass, -.014, -.004, 1, axis='y')
    save('washroom_mirror', bm, [CHROME, '#BFE3EE'])


def serving_pans():
    """Three pans in a steel frame, 0.96 m long: soup, bread rolls and peas."""
    bm = bmesh.new()
    wells = [rounded(-.455 + .31 * i, -.145, -.165 + .31 * i, .145, .03) for i in range(3)]
    pierced(bm, rounded(-.48, -.18, .48, .18, .025), wells, 0, .045, 0, axis='z')
    for well, fill, mat in zip(wells, (.030, .012, .032), (1, 0, 3)):
        prism(bm, well, .002, fill, mat)
    random.seed(8)
    for i in range(7):
        ball(bm, (-.105 + .072 * (i % 4) + (.035 if i > 3 else 0), -.065 if i < 4 else .060, .036), .040, 2, 14, 7, .75)
    for _ in range(16):
        ball(bm, (random.uniform(.20, .42), random.uniform(-.11, .11), .033), .012, 3, 7, 3)
    tube(bm, [(-.31, .02, .030), (-.29, .10, .10), (-.27, .24, .17)], .007, 0, bend=.05)
    save('serving_pans', bm, [STEEL, '#E08A3C', '#D9A05B', '#7DAE55'])


def lost_box():
    """The blue box of the lost property notice, with this week's things in it."""
    bm = bmesh.new()
    shape = lambda grow, z: [(x, y, z) for x, y in rounded(-.27 - grow, -.17 - grow, .27 + grow, .17 + grow, .04 + grow)]
    loft(bm, [shape(0, 0), shape(.030, .34), shape(.045, .34), shape(.045, .365), shape(.022, .365), shape(.002, .10)], 0)
    for s in (-1, 1):
        add_box(bm, (s * .313 - .024, -.07, .28), (s * .313 + .024, .07, .31), 1)
    cushion(bm, (-.24, -.13, .05, .14), .06, .04, .099, .30, 2)                   # a rolled jumper
    add_box(bm, (.07, -.10, .099), (.25, .15, .215), 1)                          # something folded, under the hat
    path = [(-.02, .24), (-.085, .330), (-.15, .374), (-.200, .3755), (-.212, .3715), (-.221, .363), (-.2265, .351), (-.2295, .334), (-.2305, .285),
            (-.2305, .262), (-.2305, .205), (-.2305, .182), (-.2305, .115)]     # a scarf over the side, two stripes and a fringe
    wool = []
    for i, (y, z) in enumerate(path):
        a, b = path[max(i - 1, 0)], path[min(i + 1, len(path) - 1)]
        out = Vector((0, b[1] - a[1], a[0] - b[0])).normalized() * .006
        wool.append([Vector((.075 + .004 * i + w, y, z)) + s * out for w, s in ((0, -1), (.10, -1), (.10, 1), (0, 1))])
    for i, row in enumerate(loft(bm, wool, 3)):
        for f in row:
            f.material_index = 4 if i in (8, 10) else 3
    for i in range(6):
        add_box(bm, (.1255 + .017 * i, -.234, .082), (.1375 + .017 * i, -.227, .116), 3)
    ball(bm, (.16, .075, .27), .085, 5, 18, 9, .75)                                # a bobble hat
    ball(bm, (.16, .075, .350), .026, 4, 14, 7)
    save('lost_box', bm, [BLUE, '#2F5583', GREEN, CORAL, PAPER, YELLOW])


def folded_boat(bm, at=Matrix(), long=.20, mats=(0, 1, 2)):
    """The boat itself, folded from one sheet and stood on its flat bottom."""
    p = lambda x, y, z: bm.verts.new(at @ Vector((x * long, y * long, z * long)))
    bow, stern, low = p(.5, 0, .27), p(-.5, 0, .27), [p(-.29, 0, 0), p(0, -.06, 0), p(.29, 0, 0), p(0, .06, 0)]
    side, inside = [p(0, s * .17, .20) for s in (-1, 1)], [p(-.26, 0, .11), p(.26, 0, .11)]
    bm.faces.new(low).material_index = mats[1]
    for s, wall in enumerate(side):
        foot = low[1] if s == 0 else low[3]
        for corners, tone in (((stern, low[0], wall), 0), ((low[0], foot, wall), 0), ((foot, low[2], wall), 1), ((low[2], bow, wall), 1),
                              ((stern, wall, inside[0]), 2), ((wall, inside[1], inside[0]), 2), ((wall, bow, inside[1]), 2)):
            bm.faces.new(corners).material_index = mats[tone]
    foot, top = [p(-.21, 0, .10), p(0, -.075, .10), p(.21, 0, .10), p(0, .075, .10)], p(0, 0, .60)
    bm.faces.new(foot).material_index = mats[1]
    for i in range(4):
        bm.faces.new((foot[i], foot[(i + 1) % 4], top)).material_index = mats[(0, 1, 1, 0)[i]]


def paper_boats():
    for name, tones in (('paper_boat', [PAPER, '#E7DFC8', '#CFC5AB']), ('paper_boat_yellow', [YELLOW, '#D39C24', '#B88419'])):
        bm = bmesh.new()
        folded_boat(bm)
        save(name, bm, tones)
    # Five on a string between two beams, 2.9 m apart along y. The string's ends are at z 0.
    bm = bmesh.new()
    sag = lambda y: -.30 * (1 - (y / 1.45) ** 2)
    tube(bm, [(0, y, sag(y)) for y in (-1.45, -1.10, -.58, -.02, .52, 1.08, 1.45)], .004, 0, bend=.1, sides=6)
    for i, (y, drop, turn) in enumerate(((-1.10, .10, .4), (-.58, .24, -.7), (-.02, .13, 1.1), (.52, .27, .2), (1.08, .11, -1.2))):
        z = sag(y) - drop
        sweep_tube(bm, [Vector((0, y, sag(y))), Vector((0, y, z))], [.002, .002], sides=4, mat_idx=0)
        folded_boat(bm, Matrix.Translation((0, y, z - .168)) @ Matrix.Rotation(turn, 4, 'Z'), .28, [(1, 2, 3), (4, 5, 5), (6, 7, 7)][i % 3])
    save('boat_garland', bm, [INK, PAPER, '#E7DFC8', '#CFC5AB', YELLOW, '#C08F22', CORAL, '#B94A3A'])


def pots():
    """Pencils for a desk, and soup spoons for the lunch queue: few and fat, so they read across a room."""
    for name, colours in (('pencil_pot', [TEAL, '#E9C8A0', INK, YELLOW, CORAL, BLUE, GREEN]), ('cutlery_pot', [STEEL, '#DDE3E6'])):
        bm = bmesh.new()
        lathe(bm, [(0, 0), (.036, 0), (.038, .004), (.040, .090), (.036, .090), (.034, .010), (0, .010)], Vector(), 16, 0)
        count = 5 if name == 'pencil_pot' else 4
        for i in range(count):
            a = i * math.tau / count + .3
            # Rest on the bottom and splay outwards. A negative radius
            # made the pencils cross through each other inside the pot.
            foot = Vector((.016 * math.cos(a), .016 * math.sin(a), .009))
            tip = Vector((.024 * math.cos(a), .024 * math.sin(a), .140 + .010 * (i % 3)))
            way = (tip - foot).normalized()
            if name == 'pencil_pot':
                sweep_tube(bm, [foot, tip], [.007, .007], sides=SIDES, mat_idx=3 + i % 4)
                sweep_tube(bm, [tip, tip + way * .015], [.007, .0022], sides=SIDES, mat_idx=1)
                sweep_tube(bm, [tip + way * .015, tip + way * .020], [.0022, .0005], sides=SIDES, cap_end=True, mat_idx=2)
            else:
                sweep_tube(bm, [foot, tip], [.0050, .0050], sides=6, mat_idx=1)
                face = Matrix.Translation(tip + way * .020) @ way.to_track_quat('Z', 'Y').to_matrix().to_4x4()
                loft(bm, [[face @ Vector((x, y, z)) for x, z in oval(0, 0, .0185 * k, .027 * k, 12)] for k, y in ((.8, -.004), (1, 0), (.8, .004))], 1)
        save(name, bm, colours)


def school_bin():
    """A round bin with a rolled rim, 0.36 m across. One is for paper, and the green one for cartons."""
    for name, colours in (('school_bin', ['#8E989E', '#4A5055', '#6F7A80', PAPER, '#DDD3B8']), ('school_bin_green', [GREEN, '#35603A', '#477C44', PAPER, '#5BA3C9'])):
        bm = bmesh.new()
        for profile, mat in (([(0, 0), (.130, 0), (.134, .010), (.168, .455)], 0), ([(.168, .455), (.180, .460), (.180, .490), (.164, .490)], 2), ([(.164, .490), (.150, .318), (0, .318)], 1)):
            lathe(bm, profile, Vector(), 18, mat)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        random.seed(name)
        for x, y, z in ((-.065, .035, .365), (.060, -.050, .350), (.045, .070, .385), (-.035, -.070, .340)):
            if name == 'school_bin':       # balled up paper: every facet gets its line
                paper = ball(bm, (x, y, z), .062, 3, 7, 4)
                for v in {v for f in paper for v in f.verts}:
                    v.co += Vector([random.uniform(-.009, .009) for _ in range(3)])
                for f in paper:
                    f.material_index = 3 if f.calc_center_median().z > z else 4
            else:                          # flattened cartons
                turn = Matrix.Translation((x, y, z - .030)) @ Matrix.Rotation(random.uniform(0, 3), 4, 'Z') @ Matrix.Rotation(random.uniform(.3, 1.1), 4, 'X')
                add_box(bm, (-.040, -.012, -.055), (.040, .012, .020), 3, turn)
                add_box(bm, (-.040, -.012, .020), (.040, .012, .055), 4, turn)
        save(name, bm, colours)


def play_ball():
    """A rubber playground ball, 0.22 m across, with a stripe round it."""
    bm = bmesh.new()
    for f in ball(bm, (0, 0, .11), .11, 0, 24, 13):
        z = f.calc_center_median().z - .11
        if abs(z) < .030:
            f.material_index = 1
    save('play_ball', bm, [CORAL, '#FBF2DC'])


def gym_mats():
    """Four folding mats, 1.25 m long, put away in a hurry."""
    bm = bmesh.new()
    for i, (x, y, turn) in enumerate(((0, 0, 0), (.02, .012, 2.0), (-.025, -.008, -1.5), (.03, .02, 4.5))):
        place = Matrix.Translation((x, y, .062 * i)) @ Matrix.Rotation(math.radians(turn), 4, 'Z')
        cushion(bm, (-.625, -.31, .625, .31), .025, .014, 0, .060, i % 2, turn=place, n=5)
        for k in (-.33, .33):                      # a strap to carry it by
            add_box(bm, (k - .06, -.322, .020), (k + .06, -.308, .040), 2, place)
    save('gym_mats', bm, [BLUE, CORAL, PAPER])


def towel_dispenser():
    """A hooded holder for a roll of paper towel. The roll is a piece of its own, open at the front and below."""
    bm = bmesh.new()
    y, z = -.088, .110
    arc = lambda r, a0, a1, n: [(y + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), z + r * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]
    prism(bm, rounded(-.150, 0, .150, .215, .03), -.010, 0, 0, axis='y')
    prism(bm, [(-.010, z + .084)] + arc(.084, 90, 168, 5) + arc(.078, 168, 90, 5) + [(-.010, z + .078)], -.140, .140, 0, axis='x')
    for x in (-.140, .128):
        prism(bm, [(-.010, z - .045), (-.010, z + .078)] + arc(.078, 90, 270, 9) + [(y + .02, z - .078)], x, x + .012, 1, axis='x')
    prism(bm, oval(y, z, .060, n=20), -.1265, .1265, 2, axis='x')
    save('towel_dispenser', bm, ['#F4F1E6', TEAL, '#FBFAF4'])


def mop_and_bucket():
    """The bucket is hollow, on four castors, with a sieve to wring the mop in."""
    bm = bmesh.new()
    lathe(bm, [(0, .165), (.012, .165), (.012, 1.36), (.009, 1.37), (0, 1.37)], Vector(), SIDES, 0)
    lathe(bm, [(0, .125), (.030, .125), (.034, .150), (.030, .205), (.018, .235), (0, .235)], Vector(), 18, 1)
    strands = []
    for r, z in ((.026, .150), (.050, .125), (.078, .080), (.098, .035), (.104, .006), (.085, 0)):
        strands.append([(r * (1 + .10 * (i % 2)) * math.cos(i * math.tau / 28), r * (1 + .10 * (i % 2)) * math.sin(i * math.tau / 28), z + (.006 if i % 4 == 0 and z < .01 else 0)) for i in range(28)])
    loft(bm, strands, 2)
    save('mop', bm, ['#C99A5B', CORAL, '#F1E9D2'])

    bm = bmesh.new()
    shape = lambda grow, z: [(x, y, z) for x, y in rounded(-.17 - grow, -.125 - grow, .17 + grow, .125 + grow, .07 + grow)]
    loft(bm, [shape(-.012, .055), shape(0, .06), shape(.030, .300), shape(.042, .300), shape(.042, .315), shape(.024, .315), shape(-.006, .070)], 0)
    for x in (-.12, .12):
        for y in (-.085, .085):
            tube(bm, [(x - .012, y, .026), (x + .012, y, .026)], .026, 1, sides=16)
            add_box(bm, (x - .008, y - .010, .040), (x + .008, y + .010, .058), 1)
    # The sieve hooks over the rim at one end.
    sieve = lambda k, z: [(.116 + .078 * k * math.cos(a), .092 * k * math.sin(a), z - .0025) for a in (i * math.tau / 20 for i in range(20))]
    loft(bm, [sieve(1.12, .328), sieve(1.12, .318), sieve(1, .318), sieve(.62, .215), sieve(.56, .215), sieve(.94, .328), sieve(1.12, .328)], 2, ends=False)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    tube(bm, [(0, -.165, .30), (0, -.180, .46), (0, .180, .46), (0, .165, .30)], .006, 1, bend=.07)
    save('mop_bucket', bm, [YELLOW, '#4A5055', '#8E989E'])


def exit_sign():
    """Green, in our own capitals, 0.36 m wide. Its back is at y 0."""
    bm = bmesh.new()
    board(bm, [(rounded(-.18, 0, .18, .17, .02), 0)] + lettered('EXIT', 0, .045, .080, 1, .20), Vector((0, .045, 0)), lambda x, z: (x, -.045, z), 2)
    save('exit_sign', bm, ['#2F8A5B', '#FBFAF4', '#E4E6DC'])


def fire_extinguisher():
    """In its wall bracket. The bottle, valve and hose lift out of it together."""
    bm = bmesh.new()
    y = -.0795
    add_box(bm, (-.035, -.010, .10), (.035, 0, .40), 2)
    for z in (.13, .33):
        prism(bm, [(-.071, y + .012), (-.075, y + .012), (-.075, -.008), (.075, -.008), (.075, y + .012), (.071, y + .012), (.071, -.012), (-.071, -.012)], z, z + .022, 2)
    before = set(bm.faces)
    lathe(bm, [(0, .005), (.050, .005), (.060, .012), (.066, .024), (.066, .07), (.066, .20), (.066, .335), (.062, .362), (.050, .385), (.034, .400), (.020, .406), (.020, .425), (0, .425)],
          Vector((0, y, 0)), 20, 0)
    for f in set(bm.faces) - before:
        m = f.calc_center_median()
        if .20 < m.z < .335 and m.y < y - .02:
            f.material_index = 1
    lathe(bm, [(0, .425), (.026, .425), (.026, .455), (.016, .458), (.016, .492), (0, .492)], Vector((0, y, 0)), 16, 2)
    for z, tilt in ((.446, .06), (.478, .20)):     # to carry it by, and to squeeze
        add_box(bm, (0, -.010, 0), (.118, .010, .011), 2, Matrix.Translation((.004, y, z)) @ Matrix.Rotation(-tilt, 4, 'Y'))
    tube(bm, [(-.022, y, .438), (-.095, y, .438), (-.100, y - .010, .25), (-.085, y - .012, .14)], .0085, 2, bend=.04)
    lathe(bm, [(0, 0), (.016, 0), (.011, .055), (0, .055)], Vector((-.085, y - .012, .095)), SIDES, 2)
    tube(bm, [(0, y - .022, .439), (0, y - .034, .439)], .015, 1, sides=16)
    save('fire_extinguisher', bm, ['#D2402F', PAPER, INK])


def microphone_stand():
    """A round base, a pole set to 1.18 m for a child, and a microphone that lifts out of its clip."""
    bm = bmesh.new()
    lathe(bm, [(0, 0), (.135, 0), (.140, .006), (.138, .014), (.122, .021), (.030, .028), (.018, .040), (0, .040)], Vector(), 28, 0)
    lathe(bm, [(0, .040), (.0105, .040), (.0105, .74), (.018, .745), (.018, .80), (.0075, .805), (.0075, 1.16), (0, 1.16)], Vector(), SIDES, 1)
    lean = Matrix.Translation((0, 0, 1.175)) @ Matrix.Rotation(math.radians(58), 4, 'X')
    tube(bm, [lean @ Vector((0, 0, -.004)), lean @ Vector((0, 0, .042))], .020, 0)
    before = len(bm.verts)
    lathe(bm, [(0, -.085), (.010, -.085), (.0115, -.06), (.0165, .072), (.0215, .082), (.0215, .090), (0, .090)], Vector(), 16, 0)
    ball(bm, (0, 0, .110), .027, 2, 16, 8)
    ring(bm, (0, 0, .110), .0265, .003, 1, around=20, sides=6)
    bm.verts.ensure_lookup_table()
    for v in bm.verts[before:]:
        v.co = lean @ v.co
    save('microphone_stand', bm, ['#3A3F44', CHROME, '#8E989E'])


def raincoat(name, colour, dark):
    """A child's coat on a peg, 0.62 m long. It hangs by a loop from z 0 with its back to y 0."""
    bm = bmesh.new()
    tube(bm, [(-.017, -.030, -.025), (-.017, -.030, .016), (.017, -.030, .016), (.017, -.030, -.025)], .003, 1, bend=.010)
    count = 24
    rings = []
    for wide, deep, z in ((.030, .020, -.02), (.075, .045, -.045), (.125, .062, -.085), (.148, .070, -.15), (.152, .074, -.30), (.170, .080, -.46), (.190, .086, -.62)):
        rings.append([(wide * math.copysign(abs(math.cos(a)) ** .8, math.cos(a)),
                       -deep + deep * math.sin(a) * (1 + (.16 * math.cos(6 * a) if z < -.4 else 0)), z) for a in (i * math.tau / count for i in range(count))])
    loft(bm, rings, 0)
    for s in (-1, 1):
        sweep_tube(bm, [Vector(p) for p in ((s * .105, -.062, -.095), (s * .160, -.070, -.20), (s * .185, -.075, -.33), (s * .190, -.085, -.43))], [.042, .050, .046, .044], sides=16, cap_start=True, cap_end=True, mat_idx=0)
    cushion(bm, (-.085, -.160, .085, -.034), .055, .022, -.115, -.035, 0, axis='y')      # the hood, hanging open
    tube(bm, [(0, -.138, -.135), (0, -.148, -.30), (0, -.1475, -.46), (0, -.157, -.60)], .0045, 1, bend=.2)
    for z, y in ((-.20, -.143), (-.32, -.148), (-.44, -.1475)):
        tube(bm, [(.020, y + .004, z), (.020, y - .009, z)], .013, 1)
    save(name, bm, [colour, dark])


def rain_boots():
    """A pair of wellingtons, toes to the front, not quite side by side."""
    bm = bmesh.new()
    for x, y, turn in ((-.058, 0, .10), (.062, -.022, -.20)):
        at = Matrix.Translation((x, y, 0)) @ Matrix.Rotation(turn, 4, 'Z')
        rows = []
        for wide, front, back, z in ((.040, -.125, .050, 0), (.043, -.130, .053, .016), (.0445, -.131, .054, .018), (.042, -.128, .050, .045), (.038, -.100, .048, .070), (.037, -.052, .048, .095), (.039, -.043, .050, .130), (.044, -.046, .054, .225)):
            mid, half = (front + back) / 2, (back - front) / 2
            rows.append([at @ Vector((wide * math.cos(a), mid + half * math.sin(a), z)) for a in (i * math.tau / 20 for i in range(20))])
        rows.append([at @ Vector((.039 * math.cos(a), .004 + .045 * math.sin(a), .225)) for a in (i * math.tau / 20 for i in range(20))])
        rows.append([at @ Vector((.036 * math.cos(a), .004 + .042 * math.sin(a), .150)) for a in (i * math.tau / 20 for i in range(20))])
        made = loft(bm, rows, 0)
        for f in made[0] + made[1]:
            f.material_index = 1
        for f in made[8] + made[-1][1:]:
            f.material_index = 2
    save('rain_boots', bm, [GREEN, '#F1E9D2', '#39503A'])


def peg_rail():
    """A rail of eight turned pegs, 1.6 m long, for small coats."""
    bm = bmesh.new()
    prism(bm, rounded(-.80, 0, .80, .10, .02), -.020, 0, 0, axis='y')
    for i in range(8):
        x = -.70 + .20 * i
        sweep_tube(bm, [Vector(p) for p in ((x, -.020, .050), (x, -.060, .056), (x, -.075, .058), (x, -.090, .061), (x, -.096, .062))], [.009, .009, .016, .015, .007],
                   sides=SIDES, cap_end=True, mat_idx=1)
    save('peg_rail', bm, ['#A66E3E', '#E9C27A'])


MODELS = {f.__name__: f for f in (
    lunch_table, school_chairs, reading_table, swivel_chair, beanbags, lectern, radiator, wall_hoop, hoop_net, pendant_row, peg_rail,
    school_range, range_canopy, stock_pot, chopping_board, serving_pans, lunch_tray, tray_stack, bowl_stack, pots, lunch_box, milk_carton, school_bin,
    school_basin, washroom_mirror, towel_dispenser, mop_and_bucket, exit_sign, fire_extinguisher, microphone_stand,
    desk_globe, play_ball, gym_mats, rain_boots, lost_box, paper_boats)}
MODELS |= {'school_door_yellow': lambda: school_door('school_door_yellow', YELLOW), 'school_door_green': lambda: school_door('school_door_green', GREEN),
           'book_row_a': lambda: book_row('book_row_a', 3), 'book_row_b': lambda: book_row('book_row_b', 11),
           'backpack_blue': lambda: backpack('backpack_blue', BLUE, YELLOW), 'backpack_coral': lambda: backpack('backpack_coral', CORAL, '#F2D27E'),
           'raincoat_yellow': lambda: raincoat('raincoat_yellow', '#F0C04A', INK), 'raincoat_blue': lambda: raincoat('raincoat_blue', '#5BA3C9', '#FBF6E8')}

if __name__ == '__main__':
    asked = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else list(MODELS)
    for name in asked:
        MODELS[name]()
