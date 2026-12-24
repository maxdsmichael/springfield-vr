"""Original CC0 visual alternatives for the PC. Run blender -b --python tools/blender/make_pc_detail.py.

Dimensions below are millimetres. All the colour variations share one surface per prop.
The house still measures its seats, grabbable shapes and liquid from the ordinary models.
"""
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).parent))
from make_hero_models import clear_scene, export_glb, lathe, make_mat, srgb_to_linear, sweep_tube


def save(key, bm, paint=None):
    clear_scene()
    name = 'pc_' + key
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    assert all(e.is_manifold for e in bm.edges), name
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(make_mat(name, '#FFFFFF'))
    for p in mesh.polygons:
        p.use_smooth = True
    if paint:
        colors = mesh.color_attributes.new('Glaze', 'FLOAT_COLOR', 'POINT')
        for v in mesh.vertices:
            colors.data[v.index].color = paint(*v.co)
        tree = mesh.materials[0].node_tree
        color = tree.nodes.new('ShaderNodeVertexColor')
        color.layer_name = colors.name
        bsdf = next(n for n in tree.nodes if n.type == 'BSDF_PRINCIPLED')
        tree.links.new(color.outputs['Color'], bsdf.inputs['Base Color'])
    for v in mesh.vertices:
        v.co *= .001
    mesh.update()
    bpy.context.scene.collection.objects.link(bpy.data.objects.new(name, mesh))
    export_glb(name + '.glb')


def rolled_lip(radius, height, roll):
    return [(radius - roll + roll * math.cos(t * math.pi / 16),
             height - roll + roll * math.sin(t * math.pi / 16)) for t in range(17)]


def mug():
    bm = bmesh.new()
    # A recessed foot, soft heel, thrown wall and continuous round lip. A thumb rest
    # flares into each joint. The two ends finish inside the clay, clear of the well.
    lathe(bm, [(0, 3), (27, 3), (29, 2.8), (30, 2), (30.6, .5), (31.5, 0), (34, 0),
               (35, .35), (36.5, 1.2), (37.9, 2.9), (38.7, 5), (39, 8),
               (39.4, 16), (40.1, 47), (40.5, 80), (40.5, 87), (40.8, 90)]
          + rolled_lip(41, 95, 2.9) +
          [(35.25, 85), (34.8, 48), (34, 19), (33.5, 15), (32, 12),
           (30, 10.3), (26, 9.4), (22, 9), (0, 9)], Vector(), sides=96)
    points, radii = [], []
    for i in range(65):
        angle = math.pi * i / 64
        points.append(Vector((37.7 + 24.3 * math.sin(angle) + 1.8 * math.cos(angle),
                              0, 48 + 28 * math.cos(angle))))
        radii.append(5.45 + 3 * abs(math.cos(angle)) ** 26 + .42 * math.sin(2 * angle))
    sweep_tube(bm, points, radii, 24, True, True, ref_normal=Vector((0, 1, 0)))

    def paint(x, y, z):
        shade = .52 + .48 * min(1, z / 83) if math.hypot(x, y) < 35.5 else 1
        return (shade, shade, shade, 1)

    save('mug', bm, paint)


def bowl():
    bm = bmesh.new()
    lathe(bm, [(0, 4), (30, 4), (32, 3.6), (33, 2), (33.6, .4), (34.4, 0), (37, 0),
               (38, .5), (38.6, 1.5), (39.5, 5), (41, 7.6), (46, 11.5), (51, 16),
               (56, 21.5), (61, 28), (65, 35), (68.3, 42), (71.4, 50), (73.6, 58),
               (74, 61), (74.7, 63)] + rolled_lip(75, 68, 3) +
          [(68.3, 61), (67, 55), (64.5, 47), (61.5, 40), (58, 34), (54, 28.5),
           (49, 23), (43, 18), (36, 14), (29, 11.6), (22, 10.4), (15, 10), (0, 10)],
          Vector(), sides=112)
    save('bowl', bm)


def plate():
    bm = bmesh.new()
    lathe(bm, [(0, 3), (57, 3), (59, 2.8), (60, 1), (61, 0), (64, 0), (65, .5), (66, 2.7),
               (68, 3.3), (75, 3.6), (81, 4.5), (88, 6.8), (96, 10.4), (110, 16.2),
               (113, 17.8), (114.4, 19.4), (115, 21), (115, 22), (114.5, 23.4),
               (113.5, 24.5), (112, 25), (109.5, 25), (109.3, 24.99), (107.6, 24.8),
               (107.4, 24.75), (104, 23.7), (103.8, 23.6), (100, 21.6), (93, 16.9),
               (88, 13.7), (82, 10.9), (76, 9.4), (70, 9), (0, 9)], Vector(), sides=128)
    ivory, teal = map(srgb_to_linear, ('#FFF7DF', '#268F97'))

    def paint(x, y, z):
        return teal if z > 23.65 and not 107.5 < math.hypot(x, y) < 109.4 else ivory

    save('dessert_plate', bm, paint)


def spoon():
    bm = bmesh.new()
    lathe(bm, [(0, 0), (4, .1), (8, .85), (12, 2.35), (16, 5.2), (18, 7.4), (19.4, 9.6),
               (20, 11.4), (19.9, 12.3), (19.4, 12.9), (18.8, 13), (18, 12.4),
               (17.6, 11), (16.7, 9.2), (15, 7.3), (12, 5.1), (9, 3.7), (5, 2.8), (0, 2.4)],
          Vector((0, 54, 0)), sides=64, scale_xy=(1, 1.45))
    # Oval neck and flattened, flared tip.
    path = [(28, 8.9, 3), (25, 9.7, 4.2), (19, 10.5, 4.6), (10, 10.9, 4),
            (-18, 10.5, 4), (-37, 9, 5), (-55, 6.6, 6.8), (-70, 3.75, 8.2),
            (-76, 2.7, 8.5), (-79, 2.5, 7.8), (-81, 2.7, 6.3), (-82, 3, 3.6), (-82.3, 3, 1)]
    count = len(bm.verts)
    sweep_tube(bm, [Vector((0, y, z)) for y, z, r in path], [r for y, z, r in path],
               20, True, True)
    handle = list(bm.verts)[count:]
    for i, (_, z, r) in enumerate(path):
        for v in handle[i * 20:i * 20 + 20]:
            v.co.z = z + (v.co.z - z) * 1.9 / r
    save('dessert_spoon', bm)


def pad(bm, centre, size, radius, steps, deform=None):
    """Six joined grids with elliptical edge rolls, enough cloth for a button to gather it."""
    half = Vector(size) / 2
    vertices = {}

    def position(i, n):
        # Keep the tangent of each tight roll on a grid line. Otherwise the
        # upholstery cuts across a corner and leaves the piping floating.
        t, r, h = steps[i], radius[i], half[i]
        if r >= h * .5 or t >= 60:
            return (2 * n / t - 1) * h
        edge = min(5, t // 2 - 1)
        if n < edge:
            return -h + n * r / edge
        if n > t - edge:
            return h - (t - n) * r / edge
        return (2 * n - t) * (h - r) / (t - 2 * edge)

    def corner(index):
        key = tuple(index)
        if key not in vertices:
            p = Vector([position(i, n) for i, n in enumerate(index)])
            core = Vector([math.copysign(max(0, abs(x) - half[i] + radius[i]), x)
                           for i, x in enumerate(p)])
            n = Vector([core[i] / radius[i] for i in range(3)]).normalized()
            p -= core
            p += Vector([n[i] * radius[i] for i in range(3)])
            if deform:
                deform(p, n)
            vertices[key] = bm.verts.new(p + Vector(centre))
        return vertices[key]

    for axis in range(3):
        u, v = (axis + 1) % 3, (axis + 2) % 3
        for side in (0, steps[axis]):
            ijk = [0] * 3
            ijk[axis] = side
            for i in range(steps[u]):
                for j in range(steps[v]):
                    quad = []
                    for du, dv in ((0, 0), (1, 0), (1, 1), (0, 1)):
                        ijk[u], ijk[v] = i + du, j + dv
                        quad.append(corner(ijk))
                    bm.faces.new(quad)


def piping(bm, path, normal):
    # Sweep around a closed loop so even the first ring shares its normals.
    points = [Vector(p) for p in path]
    up = Vector(normal)
    rings = []
    for i, p in enumerate(points):
        side = up.cross(points[(i + 1) % len(points)] - points[i - 1]).normalized()
        rings.append([bm.verts.new(p + 3.3 * (up * math.cos(a) + side * math.sin(a)))
                      for a in (j * math.tau / 8 for j in range(8))])
    for i, row in enumerate(rings):
        prev = rings[i - 1]
        for j in range(8):
            bm.faces.new((prev[j - 1], prev[j], row[j], row[j - 1]))


def sofa():
    bm = bmesh.new()
    buttons = (-512, 0, 512)

    def back(p, n):
        if n.y >= 0:
            return
        x = min((p.x - b for b in buttons), key=abs)
        z = p.z - 48
        r = math.hypot(x, z)
        # A broad padded crown with three button wells and four small folds per well.
        crease = math.sin(2 * math.atan2(z, x)) ** 8
        tuck = 27 * math.exp(-(r / 38) ** 2) + 10 * crease * math.exp(-(r / 60) ** 2)
        p.y += (tuck - 14 * math.exp(-(p.z / 255) ** 2)) * -n.y

    pad(bm, (0, 288, 414.5), (2098, 235, 829), (325, 101, 306), (144, 14, 64), back)
    for x in buttons:
        pad(bm, (x, 179, 462.5), (32, 15, 32), (16, 7.5, 16), (8, 4, 8))
    pad(bm, (0, -72, 88), (1560, 668, 176), (34, 35, 27), (38, 18, 10))
    for x in (-909, 909):
        pad(bm, (x, -72, 262), (282, 668, 524), (138, 33, 132), (24, 16, 30))
        # Follow the front roll at its outer tangent.
        path = []
        for i in range(96):
            a = i * math.tau / 96
            path.append((x + 137 * math.cos(a) + math.copysign(3, math.cos(a)), -373,
                         262 + 131 * math.sin(a) + math.copysign(130, math.sin(a))))
        piping(bm, path, (0, 1, 0))

    def seat(p, n):
        p.z += 7 * max(0, n.z) * (1 - (p.x / 254) ** 2) * (1 - (p.y / 273) ** 2)

    for x in buttons:
        pad(bm, (x, -97, 211), (508, 546, 98), (38, 38, 20), (24, 24, 10), seat)
        path = []
        for i in range(96):
            a = i * math.tau / 96
            path.append((x + 37 * math.cos(a) + math.copysign(216, math.cos(a)),
                         -97 + 37 * math.sin(a) + math.copysign(235, math.sin(a)), 240))
        piping(bm, path, (0, 0, 1))

    def paint(x, y, z):
        r = math.hypot(min(abs(x - b) for b in buttons), z - 462.5)
        shade = 1 - .48 * math.exp(-(r / 43) ** 2) if y > 100 else 1
        if abs(x) < 780 and z < 280:
            shade *= 1 - .33 * math.exp(-((z - 169) / 24) ** 2)
        shade *= .74 + .26 * min(z / 95, 1)
        return (shade, shade, shade, 1)

    save('sofa', bm, paint)


if __name__ == '__main__':
    mug()
    bowl()
    plate()
    spoon()
    sofa()
