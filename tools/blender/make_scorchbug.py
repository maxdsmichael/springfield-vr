"""Original CC0 cartoon fire toy. Run Blender in background with --python on this file."""

import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).parent))
from make_hero_models import add_box, clear_scene, export_glb, make_mat, sweep_tube


def build():
    clear_scene()
    bm = bmesh.new()
    colours = ["#D83933", "#FFB51B", "#423352", "#691F43", "#FFF2C9", "#221832", "#FF6B24"]
    red, gold, plum, wine, cream, ink, orange = range(len(colours))

    def oval(at, size, colour):
        transform = Matrix.Translation(at) @ Matrix.Diagonal((*size, 1))
        verts = bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10,
                                          radius=1, matrix=transform)["verts"]
        for face in {f for v in verts for f in v.link_faces}:
            face.material_index = colour

    def curve(points, radii, colour):
        sweep_tube(bm, [Vector(p) for p in points], radii, sides=16, cap_start=True,
                   cap_end=True, mat_idx=colour, ref_normal=Vector((0, 1, 0)))

    # A loop for a hand, with a flat sole so the toy stands up on its shelf.
    curve([(-80, 0, 108), (-101, 0, 32), (-88, 0, 17), (14, 0, 17),
           (32, 0, 29), (51, 0, 103)], [19, 16, 16, 16, 16, 19], plum)
    add_box(bm, (-100, -24, 0), (28, 24, 14), wine)
    oval((-30, 0, 119), (121, 56, 52), red)
    oval((54, 0, 125), (65, 60, 56), orange)
    # A flared, puckered mouth and gold lip.
    curve([(84, 0, 122), (118, 0, 122), (153, 0, 122), (173, 0, 122)],
          [40, 26, 30, 40], wine)
    curve([(162, 0, 122), (170, 0, 122), (181, 0, 122), (185, 0, 122)],
          [38, 43, 43, 36], gold)
    oval((184, 0, 122), (3, 31, 31), ink)
    oval((187, 0, 122), (2, 19, 19), orange)
    for side in (-1, 1):
        oval((79, side * 35, 160), (23, 21, 24), cream)
        oval((94, side * 45, 159), (10, 11, 12), ink)
        oval((100, side * 51, 165), (4, 4, 4), cream)
        for x in (-84, -44, -4):
            curve([(x, side * 36, 112), (x - 7, side * 65, 102),
                   (x + 5, side * 65, 82)], [10, 11, 6], gold)
    # The curled tail ends in a giant teardrop of amber.
    for i in range(9):
        angle = math.radians(206 - i * 20)
        oval((-106 + 64 * math.cos(angle), 0, 160 + 63 * math.sin(angle)),
             (21 - i, 25 - i, 21 - i), wine if i % 2 else red)
    curve([(-64, 0, 209), (-47, 0, 202), (-31, 0, 190), (-22, 0, 174)],
          [11, 19, 12, 1], gold)

    bmesh.ops.scale(bm, vec=Vector((0.001,) * 3), verts=list(bm.verts))
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    mesh = bpy.data.meshes.new("Scorchbug")
    for i, colour in enumerate(colours):
        mesh.materials.append(make_mat(f"scorchbug_{i}", colour))
    bm.to_mesh(mesh)
    bm.free()
    bpy.context.collection.objects.link(bpy.data.objects.new("Scorchbug", mesh))
    export_glb("scorchbug.glb")


if __name__ == "__main__":
    build()
