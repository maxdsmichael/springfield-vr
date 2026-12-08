"""Makes models/revolver.glb: a small cartoon revolver, lying on its side as it would in a drawer.

    blender -b --python tools/blender/make_revolver.py

Drawn from sizes here, so it is the project's own (CC0, listed in models/models.json). It lies in the
x-y plane, barrel toward +x, about 21 cm long and 3 cm thick. Room specs resize it and paint it one colour.
"""
import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
b = bmesh.new()


def box(lo, hi) -> None:
    lo, hi = Vector(lo), Vector(hi)
    made = bmesh.ops.create_cube(b, size=1.0)['verts']
    bmesh.ops.scale(b, vec=hi - lo, verts=made)
    bmesh.ops.translate(b, vec=(lo + hi) / 2, verts=made)


def rod(x0: float, x1: float, y: float, radius: float, sides: int = 12) -> None:
    """A cylinder along x."""
    made = bmesh.ops.create_cone(b, cap_ends=True, segments=sides, radius1=radius, radius2=radius, depth=x1 - x0,
                                 matrix=Matrix.Translation(((x0 + x1) / 2, y, 0)) @ Matrix.Rotation(math.pi / 2, 4, 'Y'))


def slab(outline, half: float) -> None:
    """A flat shape in the x-y plane, `half` thick each side of it."""
    face = b.faces.new([b.verts.new((x, y, -half)) for x, y in outline])
    top = bmesh.ops.extrude_face_region(b, geom=[face])['geom']
    bmesh.ops.translate(b, vec=(0, 0, 2 * half), verts=[v for v in top if isinstance(v, bmesh.types.BMVert)])


rod(0.020, 0.130, 0.030, 0.009)                       # the barrel
rod(0.030, 0.105, 0.016, 0.005, 8)                    # the rod under it
box((0.118, 0.037, -0.002), (0.128, 0.046, 0.002))    # the front sight
box((-0.050, 0.000, -0.008), (0.030, 0.044, 0.008))   # the frame
rod(-0.036, 0.012, 0.022, 0.019)                      # the drum
slab([(-0.050, 0.012), (-0.022, 0.000), (-0.052, -0.088), (-0.086, -0.078)], 0.012)   # the grip
box((-0.060, 0.040, -0.004), (-0.046, 0.058, 0.004))  # the hammer
box((-0.020, -0.032, -0.003), (-0.016, 0.000, 0.003))   # the trigger guard: back,
box((-0.020, -0.035, -0.003), (0.022, -0.031, 0.003))   # bottom,
box((0.018, -0.032, -0.003), (0.022, 0.000, 0.003))     # and front
box((-0.006, -0.022, -0.002), (-0.002, 0.000, 0.002))   # the trigger

bmesh.ops.recalc_face_normals(b, faces=b.faces)
me = bpy.data.meshes.new('revolver')
b.to_mesh(me)
b.free()
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
bpy.context.scene.collection.objects.link(bpy.data.objects.new('revolver', me))
bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, 'models', 'revolver.glb'), export_format='GLB', export_yup=True,
                          export_cameras=False, export_lights=False)
print('MADE models/revolver.glb', len(me.polygons), 'faces')
