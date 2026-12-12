"""Make the folded red umbrella (CC0). Run blender -b --python tools/blender/make_umbrella.py."""
import math
from pathlib import Path
import sys

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from make_cleanroom_models import add_cyl, export_glb, hex_mat, reset_scene


def build():
    reset_scene()
    plum = hex_mat("grip", "#422D48")
    brass = hex_mat("fittings", "#EBB84C")
    steel = hex_mat("shaft", "#91A2B6")
    reds = [hex_mat("poppy", "#E6433D"), hex_mat("cherry", "#C53241")]
    cream = hex_mat("binding", "#FFE9AD")

    def ring(name, paint, bottom, top, r1, r2):
        add_cyl(name, r1, r2, top - bottom, loc=(0, 0, (bottom + top) / 2), mat=paint)

    # The sleeve, the pole and the tip remain one solid piece as the fabric opens.
    ring("heel", brass, 0, 0.016, 0.019, 0.023)
    ring("grip", plum, 0.015, 0.177, 0.022, 0.018)
    ring("ferrule", brass, 0.175, 0.193, 0.020, 0.016)
    add_cyl("stud", 0.009, 0.010, 0.008, (0, 0.019, 0.148), (math.pi / 2, 0, 0), mat=brass)
    ring("shaft", steel, 0.191, 0.902, 0.007, 0.007)
    ring("cap", brass, 0.899, 0.912, 0.021, 0.013)
    ring("tip", plum, 0.910, 0.940, 0.012, 0.008)

    # A gently twisted pleat for each rib. The folded cloth gets its own outline.
    verts, faces, colours = [], [], []
    n = 24  # three facets per pleat keep thin vertical creases out of the baked ink
    for j, (height, radius) in enumerate([(0.240, 0.049), (0.250, 0.048), (0.269, 0.047),
                                           (0.50, 0.036), (0.57, 0.031), (0.72, 0.035), (0.898, 0.014)]):
        for i in range(n):
            a = math.tau * i / n + 0.7 * height
            r = radius * (0.976 if i % 3 else 1.0)
            z = height + (0.017 if i % 3 and j < 3 else 0.0)
            verts.append((r * math.cos(a), r * math.sin(a), z))
            if j:
                k = (j - 1) * n
                p, q = k + i, k + (i + 1) % n
                faces.append((p, q, q + n, p + n))
                colours.append(2 if j == 2 else (i // 3) % 2)
    for end in [0, len(verts) - n]:
        mid = len(verts)
        verts.append((0, 0, verts[end][2]))
        for i in range(n):
            p, q = end + i, end + (i + 1) % n
            faces.append((mid, p, q) if end else (mid, q, p))
            colours.append(1)
    mesh = bpy.data.meshes.new("nylon")
    mesh.from_pydata(verts, [], faces)
    for paint in [*reds, cream]:
        mesh.materials.append(paint)
    for face, colour in zip(mesh.polygons, colours):
        face.material_index = colour
    bpy.context.scene.collection.objects.link(bpy.data.objects.new("folds", mesh))
    ring("strap", reds[1], 0.55, 0.58, 0.034, 0.034)
    add_cyl("snap", 0.008, 0.009, 0.005, (0, 0.034, 0.565), (math.pi / 2, 0, 0), mat=brass)
    export_glb("umbrella.glb")


if __name__ == "__main__":
    build()
