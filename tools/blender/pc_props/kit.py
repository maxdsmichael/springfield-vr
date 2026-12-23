"""What the drawings of pc_props are made with. All measures are in millimetres, z is up.

A paint is one of these:
    '#C49A62'               that paint of the old model. A room that repaints the prop repaints the drawing too
    0                       the old part's first paint, for a paint without a colour in its name
    ('#CBC5B9', 'chrome')   a new colour on a stuff of rooms/stuff.json, for a detail that the old model lacks
"""
import math
import re
from math import cos, pi, sin, tau

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.interpolate import poly_3d_calc

from make_hero_models import lathe, srgb_to_linear, sweep_tube
from make_pc_detail import pad, piping

X = Matrix.Rotation(pi / 2, 3, 'Y')         # turns something drawn along z so that it lies along x
Y = Matrix.Rotation(-pi / 2, 3, 'X')        # ... along y


def turned(x=0, y=0, z=0):
    """A turn in degrees: first about x, then y, then z."""
    return (Matrix.Rotation(math.radians(z), 3, 'Z') @ Matrix.Rotation(math.radians(y), 3, 'Y')
            @ Matrix.Rotation(math.radians(x), 3, 'X'))


def arc(centre, r, start, stop, steps=8):
    """Points (a, b) on an arc, in degrees. For the profiles of turn() and slab()."""
    return [(centre[0] + r * cos(math.radians(start + (stop - start) * i / steps)),
             centre[1] + r * sin(math.radians(start + (stop - start) * i / steps))) for i in range(steps + 1)]


def around(r):
    """How many sides a circle of this radius needs, so that nobody sees them from a hand's length. The shapes below use it
    where you do not say n, so small things stay cheap."""
    return next(n for limit, n in ((1.5, 6), (3, 8), (7, 12), (14, 18), (30, 28), (55, 40), (110, 56), (250, 80), (1e9, 112)) if r < limit)


def _steps(r):
    """How many faces an edge rounded to r needs."""
    return 1 if r < 1.2 else 2 if r < 4 else 3


def oblong(w, h, r, steps=None):
    """The outline of a w by h plate with round corners."""
    r = min(r, w / 2 - .01, h / 2 - .01)
    steps = steps or max(2, around(r) // 4)
    return [p for x, y, a in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270))
            for p in arc((x * (w / 2 - r), y * (h / 2 - r)), r, a, a + 90, steps)]


def soft(points, r, steps=4, closed=False):
    """The same line of (a, b) points with every corner rounded to r, as far as its neighbours leave room.
    For the profiles of turn() and the outlines of slab(). r may also be a list with a radius for each point."""
    p, n, out = [Vector(q) for q in points], len(points), []
    for i, q in enumerate(p):
        want = r[i] if isinstance(r, (list, tuple)) else r
        if not want or not closed and i in (0, n - 1):
            out.append(tuple(q))
            continue
        a, b = p[i - 1] - q, p[(i + 1) % n] - q
        if a.length < 1e-6 or b.length < 1e-6:
            continue
        half = a.angle(b) / 2
        if half > math.radians(88):                    # as good as straight
            out.append(tuple(q))
            continue
        back = min(want / math.tan(half), a.length * .48, b.length * .48)
        one, two = q + a.normalized() * back, q + b.normalized() * back
        for s in range(steps + 1):                     # a round corner, close enough to an arc for the eye
            k = s / steps
            out.append(tuple(one.lerp(q, k).lerp(q.lerp(two, k), k)))
    return out


def curve(points, steps=8, closed=False):
    """A soft line through the points (Catmull-Rom), `steps` pieces between each two."""
    p = [Vector(q) for q in points]
    n, out = len(p), []
    for i in range(n if closed else n - 1):
        a, b, c, d = (p[(i + k) % n] if closed else p[min(max(i + k, 0), n - 1)] for k in (-1, 0, 1, 2))
        for s in range(steps):
            t = s / steps
            out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out if closed else out + [p[-1]]


def right_side_out(bm):
    """A closed shape looks outwards. An open sheet has one side only: the one that most of it was drawn with."""
    bm.normal_update()
    drawn = {f: f.normal * f.calc_area() for f in bm.faces}
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    seen = set()
    for first in list(bm.faces):
        if first in seen:
            continue
        sheet = [first]
        seen.add(first)
        for f in sheet:
            for e in f.edges:
                for other in e.link_faces:
                    if other not in seen:
                        seen.add(other)
                        sheet.append(other)
        if any(e.is_boundary for f in sheet for e in f.edges) and sum(f.normal.dot(drawn[f]) for f in sheet) < 0:
            bmesh.ops.reverse_faces(bm, faces=sheet)


class Piece:
    """One object of the old prop: the prop itself, or a door, a lid or a handset that moves by itself."""

    def __init__(self, ob, frame, own=None):
        self.ob, self.frame, self.back = ob, frame, frame.inverted()
        self.points = [self.back @ v.co for v in ob.data.vertices]
        self.used = sorted({p.material_index for p in ob.data.polygons})
        self.paints = [found.group(0).upper() if found else '' for found in (
            re.search(r'#[0-9A-Fa-f]{6}', m.name) if m else None for m in map(self.material, self.used))]
        self.own = len(self.used) if own is None else sum(i < own for i in self.used)      # the rest the room glued on
        self.spots = {}                 # colour -> (surface, its place), for a paint that is a sheet of colours
        self.printed = set()            # surfaces with a picture
        self._read_pictures()
        self.tree = BVHTree.FromPolygons(self.points, [list(p.vertices) for p in ob.data.polygons])

    def material(self, i):
        return self.ob.material_slots[i].material if i < len(self.ob.material_slots) else None

    def _read_pictures(self):
        """The game paints most parts from one sheet of plain colours. Lists these colours as paints of the part."""
        layer = self.ob.data.uv_layers.active
        for slot, i in enumerate(self.used):
            mat = self.material(i)
            image = next((n.image for n in mat.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image), None) if mat and mat.use_nodes else None
            if not image or not layer or not image.size[0]:
                continue
            w, h = image.size
            pixels, area = np.array(image.pixels[:]).reshape(h, w, -1), {}
            for p in self.ob.data.polygons:
                if p.material_index != i:
                    continue
                uv = np.array([layer.data[k].uv for k in p.loop_indices])
                x, y = (np.floor((uv % 1) * (w, h))).astype(int).T
                seen = pixels[np.minimum(y, h - 1), np.minimum(x, w - 1), :3]
                if np.ptp(seen, axis=0).max() > .02 or (np.ptp(uv, axis=0) * (w, h)).max() > 24:
                    self.printed.add(slot)
                    continue
                x, y = np.floor((uv.mean(axis=0) % 1) * (w, h)).astype(int)
                hexed = '#%02X%02X%02X' % tuple(int(round(c * 255)) for c in pixels[min(y, h - 1), min(x, w - 1), :3])
                self.spots.setdefault(hexed, (slot, Vector(uv.mean(axis=0))))
                area[hexed] = area.get(hexed, 0) + p.area
            self.paints[slot] = ' '.join(sorted(area, key=lambda c: -area[c])) or self.paints[slot]

    def find(self, paint):
        """(surface, place in the sheet of colours) of an old paint, or None."""
        if paint in self.spots:
            return self.spots[paint]
        return (self.paints.index(paint), None) if paint in self.paints else None


class Prop:
    """The new shape. lo, hi, mid and size are the old one's box in this frame. paints lists the old paints in use. prop is
    its entry in the room's spec. scale: how much bigger the room shows the model, for each axis of this frame."""

    def __init__(self, ob, prop=None, frame=None, own=None, moving=()):
        self.prop = prop or {}
        frame = frame or Matrix.Scale(.001, 4)          # drawing -> the part's own frame in metres
        self.pieces = [Piece(ob, frame, own)] + [Piece(o, o.matrix_local.inverted() @ frame, own) for o in moving]
        points = [p for piece in self.pieces for p in piece.points]
        self.lo, self.hi = (Vector([f(p[i] for p in points) for i in range(3)]) for f in (min, max))
        self.size, self.mid = self.hi - self.lo, (self.lo + self.hi) / 2
        self.scale = Vector([frame.to_3x3().col[i].length * 1000 for i in range(3)])
        self.paints = list(dict.fromkeys(c for piece in self.pieces for c in ' '.join(piece.paints[:piece.own]).split()))
        self.moving = None              # set it to a part of a name ('door') to say what the next shapes belong to, '' is the prop itself
        self.over_code = False          # True: show the drawing also where a script built the shape itself when the game started
        self.plain = 'colour' in self.prop            # the room gave the whole prop one colour of its own
        self.points, self.polys, self.given, self.uvs, self.units = [], [], [], [], []
        self.placed = Matrix()

    # ---------- putting shapes in ----------

    def stand(self, at=(0, 0, 0), turn=None):
        """What is drawn next stands at this place, turned. For a prop that stands at an angle in its room, or for the same
        thing drawn twice. Answers the box of the old shape seen from there: (lo, hi). stand() goes back to the start."""
        self.placed = Matrix.Translation(Vector(at)) @ (turn.to_4x4() if turn else Matrix())
        back = self.placed.inverted()
        points = [back @ q for piece in self.pieces for q in piece.points]
        return tuple(Vector([f(q[i] for q in points) for i in range(3)]) for f in (min, max))

    def paint(self, paint, piece):
        """(surface, colour, stuff, place in the sheet of colours) of a paint, on one piece of the prop."""
        if isinstance(paint, tuple) and paint[0] == 'old':
            return paint[1], (1, 1, 1, 1), None, None
        if isinstance(paint, tuple):
            return len(piece.used), srgb_to_linear(paint[0]), paint[1], None
        if isinstance(paint, int):
            paint = self.paints[min(paint, len(self.paints) - 1)] if self.paints else ''
        paint = paint.upper()
        at = piece.find(paint)
        if at is None and (self.plain or len(piece.used) == 1 and not piece.spots):
            at = 0, None
        if at is None and (paint in self.paints or not paint):
            # This piece never had that paint: the other pieces do. Then it is a new colour here.
            if not paint:
                return 0, (1, 1, 1, 1), None, None
            return len(piece.used), srgb_to_linear(paint), 'plastic', None
        if at is None:
            raise ValueError(f'{piece.ob.name} has no paint {paint}, only {self.paints}. A new one needs its stuff: (colour, stuff)')
        return at[0], (1, 1, 1, 1), None, at[1]

    def add(self, bm, at=(0, 0, 0), paint=0, turn=None, faces=None, piece=None):
        """A bmesh, in millimetres. faces: a function of a face that answers its paint, if it has more than one."""
        if piece is None:               # an old shape keeps its sides
            right_side_out(bm)
        bm.verts.index_update()
        start, at, old = len(self.points), Vector(at), bm.loops.layers.uv.active
        placed = self.placed if piece is None else Matrix()
        self.points += [placed @ ((turn @ v.co if turn else v.co) + at) for v in bm.verts]
        first = len(self.polys)
        for f in bm.faces:
            self.polys.append([v.index + start for v in f.verts])
            self.given.append(faces(f) if faces else paint)
            self.uvs.append([c[old].uv.copy() for c in f.loops] if old and piece is not None else None)
        self.units.append((first, len(self.polys), self.moving if piece is None else piece))
        bm.free()

    def box(self, at, size, r, paint, turn=None, steps=None):
        """A box around `at` with edges rounded to r."""
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1)
        for v in bm.verts:
            v.co *= Vector(size)
        if r:
            bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(min(size) * .495, r), segments=steps or _steps(r), profile=.5, affect='EDGES')
        self.add(bm, at, paint, turn)

    def turn(self, at, profile, paint, turn=None, n=None, oval=(1, 1)):
        """A shape from the lathe: (radius, height) pairs, from the bottom up and back down inside. Give a hollow thing
        its inside too. A list of paints colours each band of the profile. A profile that starts or ends off the axis makes
        an open sheet: it is seen from its right-hand side only, looking along the line with z up and the axis on the left."""
        bm = bmesh.new()
        many = isinstance(paint, list)
        lathe(bm, profile, Vector(), sides=n or around(max(r for r, _ in profile)), mat_idx=list(range(len(paint))) if many else 0, scale_xy=oval)
        bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=1e-4)       # a ring: its profile ends where it began
        self.add(bm, at, paint, turn, (lambda f: paint[f.material_index]) if many else None)

    def ball(self, at, r, paint, n=None, turn=None):
        """r: a radius, or three."""
        radii = Vector((r, r, r)) if isinstance(r, (int, float)) else Vector(r)
        n = n or max(8, around(max(radii)))
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=n, v_segments=n // 2, radius=1)
        for v in bm.verts:
            v.co *= radii
        self.add(bm, at, paint, turn)

    def tube(self, path, r, paint, n=None, flat=None, ref=(1, 0, 0), closed=False, caps=True):
        """A rod or a bent wire along points. r: one radius, or one for each point. flat: the same, how far it is squashed
        across `ref`. Open ends get a small round shoulder."""
        path = [Vector(p) for p in path]
        radii = [r] * len(path) if isinstance(r, (int, float)) else list(r)
        n = n or around(max(radii))
        bm = bmesh.new()
        if closed:
            sweep_tube(bm, path + path[:2], radii + radii[:2], n, ref_normal=Vector(ref))
            bm.verts.ensure_lookup_table()
            doubles = list(bm.verts)[len(path) * n:]
            for i, v in enumerate(doubles):        # the last ring lands on the first
                v.co = bm.verts[i % (len(path) * n)].co
            bmesh.ops.delete(bm, geom=list(bm.faces)[len(path) * n:], context='FACES_ONLY')
            bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=1e-5)
            bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
        else:
            squash = [flat] * len(path) if isinstance(flat, (int, float)) else flat
            if caps:
                for end, step in ((0, 1), (-1, -1)):
                    way = path[end] - path[end + step]
                    k = min(radii[end] * .35, way.length * .4)
                    path.insert(len(path) + end if end else 1, path[end] - way.normalized() * k)
                    radii.insert(len(radii) + end if end else 1, radii[end])
                    if squash:
                        squash = squash[:1] + squash if not end else squash + squash[-1:]
                    radii[end] *= .72
            sweep_tube(bm, path, radii, n, caps, caps, ref_normal=Vector(ref), flat=squash)
        self.add(bm, (0, 0, 0), paint)

    def slab(self, at, outline, height, r, paint, turn=None, holes=(), steps=None, rim=0.0):
        """A plate cut along an outline of (x, y) points, `height` thick around `at`, with edges rounded to r.
        holes: more outlines. rim: the width of a flat border inside every edge of the upper side. A large shiny plate with
        holes needs it: without it the shine of the round edges smears over the flat side, in fans. Its lower edge
        stays sharp, for it lies on something."""
        bm = bmesh.new()
        rings = []
        for ring in (outline, *holes):
            verts = [bm.verts.new((x, y, -height / 2)) for x, y in ring]
            rings.append([bm.edges.new((verts[i - 1], v)) for i, v in enumerate(verts)])
        flat = bmesh.ops.triangle_fill(bm, edges=[e for ring in rings for e in ring], use_dissolve=False, use_beauty=True)
        faces = [g for g in flat['geom'] if isinstance(g, bmesh.types.BMFace)]
        up = bmesh.ops.extrude_face_region(bm, geom=faces)
        for v in up['geom']:
            if isinstance(v, bmesh.types.BMVert):
                v.co.z += height
        if r:
            bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
            edges = [e for e in bm.edges if e.is_manifold and e.calc_face_angle(0) > 1.2 and abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-6
                     and (not rim or e.verts[0].co.z > 0)]
            bmesh.ops.bevel(bm, geom=edges, offset=min(r, height * .49), segments=steps or _steps(r), profile=.5, affect='EDGES', clamp_overlap=True)
        if rim:
            bm.normal_update()
            bmesh.ops.inset_region(bm, faces=[f for f in bm.faces if abs(f.normal.z) > .999 and f.calc_center_median().z > 0], thickness=rim, use_boundary=True, use_even_offset=True)
        self.add(bm, at, paint, turn)

    def loft(self, rings, paint, caps=True, closed=False):
        """A skin over rings of points: each ring has the same number of points, and starts at the same side. Without caps it
        is an open sheet, seen from outside if the rings run anticlockwise from above and go up."""
        bm = bmesh.new()
        rows = [[bm.verts.new(Vector(p)) for p in ring] for ring in rings]
        n = len(rows[0])
        for i in range(0 if closed else 1, len(rows)):
            for j in range(n):
                bm.faces.new((rows[i - 1][j - 1], rows[i - 1][j], rows[i][j], rows[i][j - 1]))
        if caps and not closed:
            bm.faces.new(rows[0][::-1])
            bm.faces.new(rows[-1])
        self.add(bm, (0, 0, 0), paint)

    def sheet(self, rows, paint, thick=0.0):
        """Cloth, a leaf, paper or a bent plate: a skin over a grid of points, rows of the same length. thick: how far its
        back lies behind it. Without it the sheet is seen from one side only: rows that go up, each from left to right."""
        grid = [[Vector(q) for q in row] for row in rows]
        high, wide = len(grid), len(grid[0])
        bm = bmesh.new()
        front = [[bm.verts.new(q) for q in row] for row in grid]
        for i in range(1, high):
            for j in range(1, wide):
                bm.faces.new((front[i - 1][j - 1], front[i - 1][j], front[i][j], front[i][j - 1]))
        if thick:
            bm.normal_update()
            back = [[bm.verts.new(v.co - v.normal * thick) for v in row] for row in front]
            for i in range(1, high):
                for j in range(1, wide):
                    bm.faces.new((back[i][j - 1], back[i][j], back[i - 1][j], back[i - 1][j - 1]))
            rim = [(0, j) for j in range(wide)] + [(i, wide - 1) for i in range(1, high)] + [(high - 1, j) for j in range(wide - 2, -1, -1)] + [(i, 0) for i in range(high - 2, 0, -1)]
            for (a, b), (c, d) in zip(rim, rim[1:] + rim[:1]):
                bm.faces.new((front[a][b], back[a][b], back[c][d], front[c][d]))
        self.add(bm, (0, 0, 0), paint)

    def stack(self, at, levels, paint, soft_=0, turn=None, steps=None):
        """A body whose outline changes with the height: a toaster, a radio, a jug that is not round. levels: from the
        bottom up, (height, width, depth, corner radius) and, if it is not in the middle, the x and y of its centre.
        soft_: how far the edges are rounded, also the ones around the bottom and the top."""
        full = [(*level, 0, 0)[:6] for level in levels]
        steps = steps or max(2, around(max(level[3] for level in levels)) // 4)
        if soft_:
            narrow = [(z, w - 4 * soft_, d - 4 * soft_, max(r - 2 * soft_, .5), x, y) for z, w, d, r, x, y in (full[0], full[-1])]
            full = [narrow[0], *full, narrow[1]]
            # The height, the width and the rest bend together, so round them as one line.
            rows, out = [Vector(level) for level in full], []
            for i, q in enumerate(rows):
                if i in (0, len(rows) - 1):
                    out.append(q)
                    continue
                a, b = rows[i - 1] - q, rows[i + 1] - q
                ka, kb = (min(.48, soft_ / max(v.length, 1e-6)) for v in (a, b))
                for s in range(_steps(soft_) + 2):
                    k = s / (_steps(soft_) + 1)
                    out.append((q + a * ka).lerp(q, k).lerp(q.lerp(q + b * kb, k), k))
            full = out
        bm = bmesh.new()
        rows = [[bm.verts.new((x + cx, y + cy, z)) for x, y in oblong(w, d, max(r, .02), steps)] for z, w, d, r, cx, cy in full]
        n = len(rows[0])
        for i in range(1, len(rows)):
            for j in range(n):
                bm.faces.new((rows[i - 1][j - 1], rows[i - 1][j], rows[i][j], rows[i][j - 1]))
        bm.faces.new(rows[0][::-1])
        bm.faces.new(rows[-1])
        self.add(bm, at, paint, turn)

    def melt(self, body, paint, detail=2.0, smooth=10, faces=6000):
        """Melts shapes into one soft body, as clay or a moulded toy: a duck, a doll, a paw. body is a function that draws
        closed shapes into the prop it gets. detail: the smallest thing that stays, in millimetres. smooth: how far the
        joints flow into each other. faces: about how many triangles it may have."""
        part = self._empty()
        body(part)
        mesh = bpy.data.meshes.new('melt')
        mesh.from_pydata(part.points, [], part.polys)
        ob = bpy.data.objects.new('melt', mesh)
        bpy.context.scene.collection.objects.link(ob)
        mod = ob.modifiers.new('one', 'REMESH')
        mod.mode, mod.voxel_size, mod.adaptivity = 'VOXEL', detail, 0
        if smooth:
            mod = ob.modifiers.new('flow', 'SMOOTH')
            mod.factor, mod.iterations = .5, smooth
        mod = ob.modifiers.new('fewer', 'DECIMATE')
        now = sum(len(p.vertices) - 2 for p in ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh().polygons)
        mod.ratio = min(1, faces / max(now, 1))
        bm = bmesh.new()
        bm.from_mesh(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh())
        bpy.data.objects.remove(ob)
        assert bm.faces, 'nothing is left: detail is too big for this shape'
        self.add(bm, paint=paint)

    def text(self, at, words, height, depth, paint, turn=None, bold=.0, wrap=0.0):
        """Letters `height` tall that stand `depth` out of the plane through `at`, around that point, read from +z.
        bold: how far each stroke grows, as a share of the height. wrap: the radius of an upright can or jar. Then `at` is a
        point of its axis, and the words go around it, read from -y. Only for words that the old prop has too."""
        font = bpy.data.curves.new('text', 'FONT')
        font.body, font.align_x, font.align_y = words, 'CENTER', 'CENTER'
        font.size, font.extrude, font.offset, font.resolution_u = 1, 0, bold, 3
        ob = bpy.data.objects.new('text', font)
        bpy.context.scene.collection.objects.link(ob)
        bm = bmesh.new()
        bm.from_mesh(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh())
        bpy.data.objects.remove(ob)
        bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=1e-4)
        tall = max(v.co.y for v in bm.verts) - min(v.co.y for v in bm.verts)
        for v in bm.verts:
            v.co = v.co * (height / tall)
        if wrap:                            # cut the strokes into narrow pieces that can bend
            for k in range(-60, 61):
                bmesh.ops.bisect_plane(bm, geom=[*bm.verts, *bm.edges, *bm.faces], plane_co=(k * wrap * .08, 0, 0), plane_no=(1, 0, 0), dist=1e-4)
        up = bmesh.ops.extrude_face_region(bm, geom=list(bm.faces))
        for v in up['geom']:
            if isinstance(v, bmesh.types.BMVert):
                v.co.z += depth
        if wrap:
            for v in bm.verts:
                x, y, z = v.co
                v.co = (sin(x / wrap) * (wrap + z), -cos(x / wrap) * (wrap + z), y)
        for layer in list(bm.loops.layers.uv):
            bm.loops.layers.uv.remove(layer)
        self.add(bm, at, paint, turn)

    def cushion(self, at, size, rolls, paint, deform=None, turn=None, steps=(22, 22, 12)):
        """A stuffed block. rolls: the radius of the rolled edge on each axis. deform(point, normal) may move a point."""
        bm = bmesh.new()
        pad(bm, (0, 0, 0), size, rolls, steps, deform)
        self.add(bm, at, paint, turn)

    def seam(self, at, size, r, paint, turn=None):
        """Piping around a cushion: a closed cord on an oblong of size (x, y) with corners of radius r."""
        bm = bmesh.new()
        piping(bm, [(*p, 0) for p in oblong(size[0], size[1], r, 12)], (0, 0, 1))
        self.add(bm, at, paint, turn)

    def screw(self, at, r, paint, turn=None, slot=True):
        """A round screw head with its slot, lying on the plane through `at`, z outwards."""
        bm = bmesh.new()
        lathe(bm, [(r, -r * .2), (r, r * .12), (r * .86, r * .34), (r * .5, r * .5), (0, r * .55)], Vector(), sides=20)
        self.add(bm, at, paint, turn)
        if slot:
            out = (turn @ Vector((0, 0, 1)) if turn else Vector((0, 0, 1))) * r * .47
            self.box(Vector(at) + out, (r * 1.5, r * .26, r * .2), 0, ('#33303A', 'iron'), turn)

    def cut(self, body, tools, lip=0.0, how='DIFFERENCE'):
        """Cuts one drawing out of another: a bore, a slot, a finger hole. body and tools are functions that draw into
        the prop they get. The walls of the cut have the paint of the tool. lip: how far the edge of the cut is eased.
        Both must be closed shapes. how: 'UNION' melts them together, 'INTERSECT' keeps what they share."""
        paints, obs = [], []
        for number, draw in enumerate((body, tools)):
            part = self._empty()
            draw(part)
            mesh = bpy.data.meshes.new('cut')
            mesh.from_pydata(part.points, [], part.polys)
            for f, paint in zip(mesh.polygons, part.given):
                if (number, paint) not in paints:
                    paints.append((number, paint))
                f.material_index = paints.index((number, paint))
            ob = bpy.data.objects.new('cut', mesh)
            bpy.context.scene.collection.objects.link(ob)
            obs.append(ob)
        dummies = [bpy.data.materials.new('cut') for _ in paints]
        for ob in obs:
            index = [f.material_index for f in ob.data.polygons]
            for m in dummies:
                ob.data.materials.append(m)
            ob.data.polygons.foreach_set('material_index', index)
        mod = obs[0].modifiers.new('cut', 'BOOLEAN')
        mod.object, mod.operation, mod.solver, mod.material_mode, mod.use_self = obs[1], how, 'EXACT', 'INDEX', True
        bm = bmesh.new()
        bm.from_mesh(obs[0].evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh())
        for ob in obs:
            bpy.data.objects.remove(ob)
        for m in dummies:
            bpy.data.materials.remove(m)
        if lip:
            bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=1e-3)
            rim = [e for e in bm.edges if e.is_manifold and paints[e.link_faces[0].material_index][0] != paints[e.link_faces[1].material_index][0]]
            bmesh.ops.bevel(bm, geom=rim, offset=lip, segments=3, profile=.5, affect='EDGES', clamp_overlap=True, material=-1)
        assert bm.faces, 'the cut left nothing'
        self.add(bm, faces=lambda f: paints[f.material_index][1])

    def _empty(self):
        """A drawing board with the same paints and measures, and nothing on it."""
        part = object.__new__(Prop)
        part.__dict__.update(self.__dict__)
        part.points, part.polys, part.given, part.uvs, part.units = [], [], [], [], []
        part.placed = Matrix()
        return part

    # ---------- from the old shape ----------

    def keep(self, *paints, where=None):
        """The old faces as they are: of these paints (all if none is named), or where(centre) says so.
        For printed pictures, labels and letters."""
        for piece, bm in self._old(paints, where):
            self._back(piece, bm)

    def smooth(self, *paints, crease=50, levels=2, where=None, hold=0.0):
        """The old faces, but round: bends flatter than `crease` degrees become curves, sharper ones stay edges.
        levels: each one cuts every face in four. hold: 0 to 1, how much a soft edge keeps its place.
        The result fills the old box again."""
        for piece, bm in self._old(paints, where):
            bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=.02)
            bmesh.ops.dissolve_degenerate(bm, edges=list(bm.edges), dist=.01)
            bm.normal_update()
            sharp = bm.edges.layers.float.new('crease_edge')
            uv = bm.loops.layers.uv.active
            tone = {f: (f.material_index, *(round(x, 3) for x in f.loops[0][uv].uv)) if uv and self.pieces[piece].spots else f.material_index for f in bm.faces}
            for e in bm.edges:
                bend = math.degrees(e.calc_face_angle(pi)) if e.is_manifold else 180
                other = e.is_manifold and tone[e.link_faces[0]] != tone[e.link_faces[1]]
                e[sharp] = 1.0 if bend > crease else .6 if other and bend > 20 else hold
            before = [[f(v.co[i] for v in bm.verts) for f in (min, max)] for i in range(3)]
            mesh = bpy.data.meshes.new('smooth')
            bm.to_mesh(mesh)
            bm.free()
            ob = bpy.data.objects.new('smooth', mesh)
            bpy.context.scene.collection.objects.link(ob)
            mod = ob.modifiers.new('round', 'SUBSURF')
            mod.levels = mod.render_levels = levels
            mod.use_limit_surface = False
            mod.uv_smooth = 'NONE'
            bm = bmesh.new()
            bm.from_mesh(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh())
            bpy.data.objects.remove(ob)
            for i in range(3):                 # curves pull in a little: fill the old box
                a, b = min(v.co[i] for v in bm.verts), max(v.co[i] for v in bm.verts)
                if b - a > 1e-3:
                    k = (before[i][1] - before[i][0]) / (b - a)
                    for v in bm.verts:
                        v.co[i] = before[i][0] + (v.co[i] - a) * k
            self._back(piece, bm)

    def bevel(self, r, *paints, angle=35, steps=3, where=None):
        """The old faces with their sharp outer edges rounded to r. For boxy things."""
        for piece, bm in self._old(paints, where):
            bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=.02)
            bm.normal_update()
            edges = [e for e in bm.edges if e.is_manifold and math.degrees(e.calc_face_angle(0)) > angle]
            bmesh.ops.bevel(bm, geom=edges, offset=r, segments=steps, profile=.5, affect='EDGES', clamp_overlap=True)
            self._back(piece, bm)

    def _old(self, paints, where, glued=False):
        """The old faces with one of these paints, for each piece of the prop, in this frame."""
        for number, piece in enumerate(self.pieces):
            layer = piece.ob.data.uv_layers.active
            wanted = [piece.find(p.upper()) for p in (self.paints[p] if isinstance(p, int) else p for p in paints)]
            bm = bmesh.new()
            bm.from_mesh(piece.ob.data)
            uv = bm.loops.layers.uv.active
            for v in bm.verts:
                v.co = piece.back @ v.co

            def stays(f):
                slot = piece.used.index(f.material_index)
                if glued:
                    return slot >= piece.own
                if slot >= piece.own or where and not where(f.calc_center_median()):
                    return False
                if not paints:
                    return True
                middle = sum((c[uv].uv for c in f.loops), Vector((0, 0))) / len(f.loops) if layer else None
                return any(w and w[0] == slot and (w[1] is None or (w[1] - middle).length < 2e-3) for w in wanted)
            bmesh.ops.delete(bm, geom=[f for f in bm.faces if not stays(f)], context='FACES')
            if bm.faces:
                yield number, bm
            else:
                bm.free()

    def _back(self, number, bm):
        used = self.pieces[number].used
        self.add(bm, faces=lambda f: ('old', used.index(f.material_index)), piece=number)

    def glued(self):
        """What the room put on this model itself (a handle, a label): as it is. pc_edges.py calls it."""
        for number, bm in self._old((), None, True):
            self._back(number, bm)

    # ---------- the result ----------

    def _whose(self, first, last, said):
        """The piece that a shape belongs to: the one it lies on."""
        if isinstance(said, int):
            return said
        if said == '':
            return 0
        if said:
            named = [i for i, p in enumerate(self.pieces) if i and said in p.ob.name]
            return named[0] if named else 0        # not every room lets that part move
        if len(self.pieces) == 1:
            return 0
        spots = [self.points[i] for poly in self.polys[first:last] for i in poly]
        spots = spots[::max(1, len(spots) // 80)]
        return min(range(len(self.pieces)), key=lambda i: sum(self.pieces[i].tree.find_nearest(s)[3] ** .5 for s in spots))

    def meshes(self, crease=40):
        """A mesh for each piece, in its own frame: (object, mesh, its old surfaces, the stuffs of the new
        colours, over_code).
        The surfaces are the old paints in their old order, then one with all the new colours together."""
        whose = [self._whose(*unit) for unit in self.units]
        return [(*self._mesh(number, piece, [unit for unit, i in zip(self.units, whose) if i == number], crease),
                 self.over_code) for number, piece in enumerate(self.pieces)]

    def _mesh(self, number, piece, units, crease):
        count, stuffs, index = len(piece.used), [], {}
        points, polys, looks, uvs = [], [], [], []
        for first, last, _ in units:
            for f in range(first, last):
                slot, colour, stuff, spot = self.paint(self.given[f], piece)
                if stuff and stuff not in stuffs:
                    stuffs.append(stuff)
                poly = self.polys[f]
                for i in poly:
                    if i not in index:
                        index[i] = len(points)
                        points.append(self.points[i])
                polys.append([index[i] for i in poly])
                looks.append((slot, colour, stuffs.index(stuff) if stuff else 0))
                uvs.append(self.uvs[f] or ([spot] * len(poly) if spot else None))
        inside = sum(piece.points, Vector()) / len(piece.points)
        for slot in set(range(count)) - {s for s, _, _ in looks}:
            # The game's own scripts count surfaces, so an old paint that the drawing does not use keeps a speck inside it.
            polys.append([len(points), len(points) + 1, len(points) + 2])
            points += [inside, inside + Vector((.05, 0, 0)), inside + Vector((0, .05, 0))]
            looks.append((slot, (1, 1, 1, 1), 0))
            uvs.append(None)
        mesh = bpy.data.meshes.new('drawn')
        mesh.from_pydata([piece.frame @ Vector(p) for p in points], [], polys)
        for i in range(count + bool(stuffs)):
            mesh.materials.append(None)
        mesh.polygons.foreach_set('material_index', [s for s, _, _ in looks])
        if piece.frame.to_3x3().determinant() < 0:
            mesh.flip_normals()
        mesh.shade_smooth()
        mesh.set_sharp_from_angle(angle=math.radians(crease))
        shade = mesh.color_attributes.new('Paint', 'FLOAT_COLOR', 'CORNER')
        uv = mesh.uv_layers.new(name='UVMap')
        for p, (slot, colour, stuff), own in zip(mesh.polygons, looks, uvs):
            for k, i in enumerate(p.loop_indices):
                shade.data[i].color = colour
                uv.data[i].uv = (stuff, 0) if slot == count else own[k] if own else (0, 0)
        for slot in piece.printed:
            self._picture(piece, mesh, slot, uvs)
        mesh.update()
        return piece.ob, mesh, piece.used, stuffs

    def _picture(self, piece, mesh, slot, uvs):
        """A paint with a picture on it takes its place in the picture from the nearest old face."""
        old, layer, uv = piece.ob.data, piece.ob.data.uv_layers.active, mesh.uv_layers.active
        faces = [p for p in old.polygons if p.material_index == piece.used[slot]]
        tree = BVHTree.FromPolygons([v.co for v in old.vertices], [list(p.vertices) for p in faces])
        for p in mesh.polygons:
            if p.material_index != slot or uvs[p.index]:
                continue
            face = faces[tree.find_nearest(p.center)[2]]      # one old face for the whole new one, so no picture tears
            for i in p.loop_indices:
                share = poly_3d_calc([old.vertices[v].co for v in face.vertices], mesh.vertices[mesh.loops[i].vertex_index].co)
                uv.data[i].uv = sum((layer.data[k].uv * w for w, k in zip(share, face.loop_indices)), Vector((0, 0)))


_corners = {}


def model_frame(prop, path):
    """The way build_room.py puts a model in a room, as a matrix: the model's own frame in millimetres -> the part's."""
    if path not in _corners:
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=str(path))
        new = [o for o in bpy.data.objects if o not in before]
        _corners[path] = [o.matrix_world @ v.co for o in new if o.type == 'MESH' for v in o.data.vertices]
        for o in new:
            bpy.data.objects.remove(o)
    co = _corners[path]
    lo, hi = (Vector([f(c[i] for c in co) for i in range(3)]) for f in (min, max))
    size, centre = hi - lo, (lo + hi) / 2
    s = {a: prop['fit'][a] / size['xyz'.index(a)] for a in prop['fit']}
    mean = sum(s.values()) / len(s)
    turn = Matrix.Rotation(math.radians(prop.get('rot', 0)), 4, 'Z') @ Matrix.Diagonal((*[s.get(a, mean) for a in 'xyz'], 1)) @ Matrix.Translation(-centre)
    placed = [turn @ c for c in co]
    low, high = (Vector([f(c[i] for c in placed) for i in range(3)]) for f in (min, max))
    return Matrix.Translation(-Vector(((low.x + high.x) / 2, (low.y + high.y) / 2, low.z))) @ turn @ Matrix.Scale(.001, 4)
