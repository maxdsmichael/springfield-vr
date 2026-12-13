"""Blender artwork for the Globex shelf prop. Keep the original model key for old rooms."""

import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector
from mathutils.geometry import delaunay_2d_cdt

sys.path.insert(0, str(Path(__file__).parent))
from make_hero_models import clear_scene, export_glb, make_mat

INK, PLUM, SHADE, LILAC, LIGHT, PAPER, RED = range(7)
COLOURS = ['#231D33', '#48405B', '#766988', '#A59AB3', '#D5D0DD', '#FFF9E9', '#D6112C']
MID = 137


def oval(x, y, r, count=16):
    return [(x + r * math.cos(i * math.tau / count), y + r * math.sin(i * math.tau / count))
            for i in range(count)]


def badge():
    """Cut all the print into one flat face. Raised letters get black outlines in the ink bake."""
    points, edges, layers = [], [], []

    def layer(colour, outline):
        edges.extend(outline)
        layers.append((colour, [(points[a], points[b]) for a, b in outline]))

    def paint(colour, outline):
        start = len(points)
        points.extend(Vector(p) for p in outline)
        ids = list(range(start, len(points)))
        layer(colour, list(zip(ids[-1:] + ids[:-1], ids)))

    def border(w, h, cut):
        return [(-w + cut, -h), (w - cut, -h), (w, -h + cut), (w, h - cut),
                (w - cut, h), (-w + cut, h), (-w, h - cut), (-w, -h + cut)]

    paint(INK, border(71, 21, 5))
    paint(PAPER, border(69, 19, 4))
    for x in (-64, 64):
        paint(INK, oval(x, 0, 3.2, 8))
        paint(LIGHT, oval(x, 0, 1.85, 8))
    paint(RED, [(-40, 14), (-45, 16), (-50, 16), (-55, 13), (-58, 8), (-58, 3),
                (-55, -2), (-50, -5), (-44, -5), (-39, -3), (-39, 6), (-48, 6),
                (-48, 2), (-44, 2), (-44, 0), (-48, -1), (-52, 1), (-53, 5),
                (-52, 9), (-49, 11), (-45, 11), (-40, 9)])
    paint(RED, [(-36, 16), (-31, 16), (-31, 0), (-24, 0), (-24, -5), (-36, -5)])
    paint(RED, [(2, 16), (12, 16), (16, 14), (17, 11), (17, 9), (15, 6),
                (18, 3), (18, 0), (16, -3), (12, -5), (2, -5)])
    for h in (-1, 8):
        paint(PAPER, [(7, h), (11, h), (13, h + 2), (11, h + 4), (7, h + 4)])
    paint(RED, [(21, 16), (35, 16), (35, 12), (26, 12), (26, 8), (34, 8),
                (34, 4), (26, 4), (26, -1), (35, -1), (35, -5), (21, -5)])
    paint(RED, [(37, 16), (43, 16), (48, 9), (53, 16), (59, 16), (51, 6),
                (59, -5), (53, -5), (48, 2), (43, -5), (37, -5), (45, 6)])
    # A miniature globe in place of the O. Two islands, cut out of the red.
    paint(RED, oval(-11, 5.5, 11, 24))
    paint(PAPER, [(-20, 7), (-17, 12), (-12, 13), (-11, 10), (-15, 7),
                  (-12, 5), (-9, 4), (-13, -2), (-14, 3)])
    paint(PAPER, [(-9, 12), (-6, 12), (-3, 8), (-6, 7), (-7, 2), (-10, 7), (-8, 9)])
    # A small stamped alphabet. Each pair of digits is an (x, y) corner,
    # with a slash before each cutout. Keep edges above the ink weld distance.
    letters = {
        'H': '00 07 17 14 34 37 47 40 30 33 13 10',
        'A': '00 06 17 37 46 40 30 33 13 10 / 14 16 36 34',
        'R': '00 07 37 46 44 33 41 40 30 23 13 10 / 14 16 36 34',
        'D': '00 07 37 46 41 30 / 11 16 26 35 32 21',
        'W': '07 17 12 24 32 37 47 40 30 22 10 00',
        'E': '00 07 47 46 16 14 34 33 13 11 41 40',
        'P': '00 07 37 46 44 33 13 10 / 14 16 36 34',
        'T': '06 07 57 56 36 30 20 26',
        '.': '00 01 11 10',
        '0': '01 06 17 37 46 41 30 10 / 11 16 36 31',
        '8': '01 03 14 05 06 17 37 46 45 34 43 41 30 10 / 11 13 33 31 / 15 16 36 35',
        '-': '03 04 34 33',
        '2': '00 02 35 36 06 07 37 46 45 12 11 41 40',
    }
    for word, x, colour in [('HARDWARE', -57, INK), ('DEPT.', -3, INK), ('08-02', 29, RED)]:
        for letter in word:
            for i, loop in enumerate(letters[letter].split(' / ')):
                paint(PAPER if i else colour, [(x + 1.14 * int(u), -16 + 1.14 * int(v))
                                               for u, v in loop.split()])
            x += 6.25 if letter != 'T' else 7.25
    # Flatten the layered design into one non-overlapping mesh. The odd-even
    # rule keeps the centres of letters clear even when they contain holes.
    def fill(x, y):
        for colour, outline in reversed(layers):
            inside = False
            for a, b in outline:
                if (a.y > y) != (b.y > y) and x < a.x + (b.x - a.x) * (y - a.y) / (b.y - a.y):
                    inside = not inside
            if inside:
                return colour
        raise ValueError("Print extends outside the badge")

    verts, _, faces, *_ = delaunay_2d_cdt(points, edges, [], 0, .0001)
    # The triangulator can reorder or merge vertices. Follow the original border.
    rim = [verts.index(p) for p in points[:8]]
    artwork = []
    for a, b, c in faces:
        centre = (verts[a] + verts[b] + verts[c]) / 3
        artwork.append(((a, b, c), fill(centre.x, centre.y)))
    return verts, rim, artwork


def build():
    clear_scene()
    bm = bmesh.new()

    def join(a, b, colour):
        for i in range(len(a)):
            bm.faces.new((a[i - 1], a[i], b[i], b[i - 1])).material_index = colour

    def profile(rows):
        # A strip of flat purple shade and a narrow highlight follow the silhouette.
        last = None
        for x, radius, colour in rows:
            ring = [bm.verts.new((x, y, z)) for y, z in oval(0, MID, radius, 24)]
            if last:
                join(last, ring, colour)
            else:
                bm.faces.new(ring).material_index = SHADE
            last = ring
        bm.faces.new(ring).material_index = INK

    profile([(-230, 4, SHADE), (-227, 17, SHADE), (-219, 29, LILAC),
             (-208, 36, LILAC), (-195, 38, LILAC), (66, 38, LILAC),
             (70, 37, LILAC), (70, 15, LIGHT), (144, 15, SHADE),
             (144, 30, PLUM), (147, 36, SHADE), (154, 39, LILAC),
             (221, 39, LILAC), (228, 36, LILAC), (230, 31, LIGHT), (230, 18, LIGHT)])
    for face in bm.faces:
        if face.material_index == LILAC:
            z = face.calc_center_median().z - MID
            if z < -19:
                face.material_index = SHADE
            elif 24 < z < 32:
                face.material_index = LIGHT

    # Give the curved cartoon shapes a common flat resting edge on the shelf.
    for x, bend in [(-168, 16), (16, 33)]:
        last = None
        for z, shift, w, depth, colour in [
                (0, bend, 26, 19, PLUM), (6, bend, 26, 19, SHADE),
                (11, bend - 2, 21, 16, PLUM), (32, bend * .47, 18, 16, SHADE),
                (58, bend * .14, 17, 16, SHADE), (85, 0, 17, 16, SHADE),
                (104, 0, 20, 17, SHADE), (118, 0, 20, 17, PLUM)]:
            ring = [bm.verts.new((x + shift + u, v, z)) for u, v in [
                (-w, -depth + 4), (-w + 4, -depth), (w - 4, -depth), (w, -depth + 4),
                (w, depth - 4), (w - 4, depth), (-w + 4, depth), (-w, depth - 4)]]
            if last:
                join(last, ring, colour)
            else:
                bm.faces.new(ring).material_index = PLUM
            last = ring
        bm.faces.new(ring).material_index = PLUM

    points, border, faces = badge()
    for side in (-1, 1):
        # Reverse the baseline on the far side so both plates read left to right.
        front = [bm.verts.new((-56 - side * u, side * 39, MID + v)) for u, v in points]
        for face, colour in faces:
            bm.faces.new([front[i] for i in face]).material_index = colour
        rim = [front[i] for i in border]
        back = [bm.verts.new((v.co.x, side * 30, v.co.z)) for v in rim]
        join(rim, back, PLUM)
        bm.faces.new(back).material_index = PLUM

    assert all(edge.calc_length() > 1 for edge in bm.edges), "Detail below the ink weld distance"
    assert all(edge.is_manifold for edge in bm.edges), "Open edge in prop artwork"
    bmesh.ops.scale(bm, vec=Vector((.001,) * 3), verts=list(bm.verts))
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    mesh = bpy.data.meshes.new('Globex Hardware')
    for i, colour in enumerate(COLOURS):
        mesh.materials.append(make_mat(f'globex_{i}', colour))
    bm.to_mesh(mesh)
    bm.free()
    bpy.context.collection.objects.link(bpy.data.objects.new(mesh.name, mesh))
    export_glb('scorchbug.glb')


if __name__ == '__main__':
    build()
