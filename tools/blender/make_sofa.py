"""Builds models/sofa.glb: a clean-room three-cushion cartoon family sofa (~1,400 triangles, CC0-1.0).

Run:
    blender -b --python tools/blender/make_sofa.py
"""
import math
import os
import bmesh
import bpy

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "models", "sofa.glb")


def make_beveled_box(name: str, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, bevel: float, segs: int):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    cx, cy, cz = (x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5
    sx, sy, sz = (x1 - x0), (y1 - y0), (z1 - z0)
    for v in bm.verts:
        v.co.x = cx + v.co.x * sx
        v.co.y = cy + v.co.y * sy
        v.co.z = cz + v.co.z * sz
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    if bevel > 0.0:
        mod = obj.modifiers.new("bev", "BEVEL")
        mod.width = bevel
        mod.segments = segs
        mod.limit_method = "NONE"
        bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.ops.object.shade_smooth()
    return obj


def make_stadium_backrest(name: str):
    """Rounded-shoulder backrest: X in [-2.6482, 2.8547], Y in [0.4577, 1.0717], Z in [-0.0340, 2.1399]."""
    x0, x1 = -2.6482, 2.8547
    y0, y1 = 0.4577, 1.0717
    z0, z1 = -0.0340, 2.1399
    r_shoulder = 0.92
    # Build 2D arch profile in XZ, extrude along Y, then round edges cleanly
    pts_xz = [(x0, z0), (x0, z1 - r_shoulder)]
    n_arc = 10
    for i in range(1, n_arc):
        a = math.pi - (math.pi * 0.5) * (i / n_arc)
        pts_xz.append((x0 + r_shoulder + math.cos(a) * r_shoulder, (z1 - r_shoulder) + math.sin(a) * r_shoulder))
    pts_xz.append((x0 + r_shoulder, z1))
    pts_xz.append((x1 - r_shoulder, z1))
    for i in range(1, n_arc):
        a = (math.pi * 0.5) * (1.0 - i / n_arc)
        pts_xz.append((x1 - r_shoulder + math.cos(a) * r_shoulder, (z1 - r_shoulder) + math.sin(a) * r_shoulder))
    pts_xz.append((x1, z1 - r_shoulder))
    pts_xz.append((x1, z0))

    bm = bmesh.new()
    front_vs = [bm.verts.new((x, y0, z)) for (x, z) in pts_xz]
    back_vs = [bm.verts.new((x, y1, z)) for (x, z) in pts_xz]
    bm.faces.new(front_vs)
    bm.faces.new(list(reversed(back_vs)))
    n = len(pts_xz)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new([front_vs[j], front_vs[i], back_vs[i], back_vs[j]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj

    mod = obj.modifiers.new("bev", "BEVEL")
    mod.width = 0.22
    mod.segments = 5
    mod.limit_method = "ANGLE"
    mod.angle_limit = math.radians(35.0)
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.ops.object.shade_smooth()
    return obj


def make_u_base_and_arms(name: str):
    """Single continuous U-shaped lower frame + rolled left & right armrests (zero seam lines between skirt and arms!)."""
    # X: [-2.6510, 2.8575], arm inner walls at -1.9120 and +2.1185; Y: [-1.0562, 0.6942]; Z: [-0.0340, 1.3415] (deck Z=0.4280)
    x_l0, x_l1 = -2.6510, -1.9120
    x_r0, x_r1 = 2.1185, 2.8575
    y0, y1 = -1.0562, 0.6942
    z0, z_deck, z_arm = -0.0340, 0.4280, 1.3415

    # U-profile in XZ extruded from y0 to y1 so front face is one seamless piece
    pts_xz = [
        (x_l0, z0),
        (x_l0, z_arm),
        (x_l1, z_arm),
        (x_l1, z_deck),
        (x_r0, z_deck),
        (x_r0, z_arm),
        (x_r1, z_arm),
        (x_r1, z0),
    ]
    bm = bmesh.new()
    front_vs = [bm.verts.new((x, y0, z)) for (x, z) in pts_xz]
    back_vs = [bm.verts.new((x, y1, z)) for (x, z) in pts_xz]
    bm.faces.new(front_vs)
    bm.faces.new(list(reversed(back_vs)))
    n = len(pts_xz)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new([front_vs[j], front_vs[i], back_vs[i], back_vs[j]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj

    mod = obj.modifiers.new("bev", "BEVEL")
    mod.width = 0.21
    mod.segments = 5
    mod.limit_method = "ANGLE"
    mod.angle_limit = math.radians(35.0)
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.ops.object.shade_smooth()
    return obj


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    parts = [
        make_stadium_backrest("sofa_back"),
        make_u_base_and_arms("sofa_base_arms"),
        # Three crisp cartoon seat cushions (bevel=0.018 with 1 segment keeps clean ink seams around each cushion)
        make_beveled_box("sofa_cushion_left", -1.9101, -0.5711, -0.9646, 0.4598, 0.3990, 0.6512, 0.022, 1),
        make_beveled_box("sofa_cushion_mid", -0.5441, 0.7536, -0.9646, 0.4598, 0.3990, 0.6512, 0.022, 1),
        make_beveled_box("sofa_cushion_right", 0.7778, 2.1168, -0.9646, 0.4598, 0.3990, 0.6512, 0.022, 1),
    ]
    # Three subtle round tuft buttons along the backrest
    for idx, bx in enumerate((-1.24, 0.103, 1.446)):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=0.032, location=(bx, 0.456, 1.18))
        btn = bpy.context.active_object
        btn.name = f"sofa_button_{idx + 1}"
        btn.scale = (1.0, 0.35, 1.0)
        bpy.ops.object.transform_apply(scale=True)
        bpy.ops.object.shade_smooth()
        parts.append(btn)

    total_tris = 0
    for o in parts:
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        tmod = o.modifiers.new("tri", "TRIANGULATE")
        bpy.ops.object.modifier_apply(modifier=tmod.name)
        total_tris += len(o.data.polygons)

    all_v = [o.matrix_world @ v.co for o in parts for v in o.data.vertices]
    xs = [v.x for v in all_v]
    ys = [v.y for v in all_v]
    zs = [v.z for v in all_v]
    print(f"Built clean-room sofa.glb: {total_tris} tris | X:[{min(xs):.4f},{max(xs):.4f}] Y:[{min(ys):.4f},{max(ys):.4f}] Z:[{min(zs):.4f},{max(zs):.4f}]")
    bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_yup=True, export_materials="NONE")


if __name__ == "__main__":
    main()
