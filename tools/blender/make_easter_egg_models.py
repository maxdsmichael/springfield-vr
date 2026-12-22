"""Generates clean-room CC0-1.0 Simpsons easter-egg GLB models into models/:

    - models/wall_phone.glb     Bubblegum-pink Simpsons wall-mounted kitchen telephone
                                (~0.14 x 0.09 x 0.24 m, facing -Y, flat back at +Y).
                                Built with 3 spatially separated mesh islands for
                                spec split ("pieces": true):
                                  1) main wall housing + cradle hook + cord stub
                                  2) "phone keypad" (flat vertical front panel)
                                  3) "moving phone handset" (upright side-cradled receiver)
    - models/pony_skeleton.glb  Cartoon pony skeleton (~0.34 x 0.58 x 0.42 m, resting
                                on z = 0, single #F2EAD8 bone material, ~220 faces).

Run with:
    blender -b --python tools/blender/make_easter_egg_models.py
"""
import math
import os

import bmesh
import bpy
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def srgb_to_linear(hex_colour: str) -> tuple[float, float, float, float]:
    c = [int(hex_colour[i:i + 2], 16) / 255.0 for i in (1, 3, 5)]
    lin = [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]
    return (lin[0], lin[1], lin[2], 1.0)


def make_mat(name: str, hex_colour: str) -> bpy.types.Material:
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    bsdf.inputs['Base Color'].default_value = srgb_to_linear(hex_colour)
    bsdf.inputs['Roughness'].default_value = 1.0
    m.diffuse_color = srgb_to_linear(hex_colour)
    return m


def clear_scene() -> None:
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for me in list(bpy.data.meshes):
        bpy.data.meshes.remove(me)
    for m in list(bpy.data.materials):
        bpy.data.materials.remove(m)


def add_pillowed_box(bm: bmesh.types.BMesh, lo: tuple[float, float, float], hi: tuple[float, float, float],
                     exp_xy: float = 0.65, exp_z: float = 0.72, u_seg: int = 16, v_seg: int = 10,
                     mat_idx: int = 0) -> list:
    made = bmesh.ops.create_uvsphere(bm, u_segments=u_seg, v_segments=v_seg, radius=0.5)['verts']
    cx, cy, cz = (lo[0] + hi[0]) * 0.5, (lo[1] + hi[1]) * 0.5, (lo[2] + hi[2]) * 0.5
    hx, hy, hz = (hi[0] - lo[0]) * 0.5, (hi[1] - lo[1]) * 0.5, (hi[2] - lo[2]) * 0.5
    for v in made:
        nx, ny, nz = v.co.x * 2.0, v.co.y * 2.0, v.co.z * 2.0
        px = cx + math.copysign(abs(nx) ** exp_xy, nx) * hx
        py = cy + math.copysign(abs(ny) ** exp_xy, ny) * hy
        pz = cz + math.copysign(abs(nz) ** exp_z, nz) * hz
        v.co = Vector((px, py, pz))
    for f in {f for v in made for f in v.link_faces}:
        f.material_index = mat_idx
    return made


def add_box(bm: bmesh.types.BMesh, lo: tuple[float, float, float], hi: tuple[float, float, float],
            mat_idx: int = 0) -> list:
    made = bmesh.ops.create_cube(bm, size=1.0)['verts']
    bmesh.ops.scale(bm, vec=Vector(hi) - Vector(lo), verts=made)
    bmesh.ops.translate(bm, vec=(Vector(lo) + Vector(hi)) * 0.5, verts=made)
    for f in {f for v in made for f in v.link_faces}:
        f.material_index = mat_idx
    return made


def sweep_tube(bm: bmesh.types.BMesh, points: list[Vector], radii: list[float],
               sides: int = 12, cap_start: bool = True, cap_end: bool = True,
               mat_idx: int = 0, ref_normal: Vector = Vector((1, 0, 0)),
               angle_offset: float = 0.0) -> set:
    before = set(bm.faces)
    rings = []
    up_prev = ref_normal.normalized()
    n = len(points)
    for i, p in enumerate(points):
        if i == 0:
            tangent = (points[1] - points[0]).normalized()
        elif i == n - 1:
            tangent = (points[-1] - points[-2]).normalized()
        else:
            t0 = (points[i] - points[i - 1]).normalized()
            t1 = (points[i + 1] - points[i]).normalized()
            tangent = (t0 + t1).normalized() if (t0 + t1).length > 1e-5 else t0
        side = up_prev - tangent * up_prev.dot(tangent)
        if side.length < 1e-4:
            fallback = Vector((0, 0, 1)) if abs(tangent.z) < 0.9 else Vector((1, 0, 0))
            side = (fallback - tangent * fallback.dot(tangent)).normalized()
        else:
            side.normalize()
        up_prev = side
        bino = tangent.cross(side).normalized()
        r = radii[i]
        ring = []
        for s in range(sides):
            ang = angle_offset + 2.0 * math.pi * s / sides
            ring.append(bm.verts.new(p + (side * math.cos(ang) + bino * math.sin(ang)) * r))
        rings.append(ring)

    for i in range(n - 1):
        r0, r1 = rings[i], rings[i + 1]
        for s in range(sides):
            sn = (s + 1) % sides
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            f.material_index = mat_idx

    if cap_start and radii[0] > 1e-5:
        if sides <= 4:
            f = bm.faces.new(tuple(reversed(rings[0])))
            f.material_index = mat_idx
        else:
            c = bm.verts.new(points[0])
            for s in range(sides):
                sn = (s + 1) % sides
                f = bm.faces.new((c, rings[0][sn], rings[0][s]))
                f.material_index = mat_idx
    if cap_end and radii[-1] > 1e-5:
        if sides <= 4:
            f = bm.faces.new(tuple(rings[-1]))
            f.material_index = mat_idx
        else:
            c = bm.verts.new(points[-1])
            for s in range(sides):
                sn = (s + 1) % sides
                f = bm.faces.new((c, rings[-1][s], rings[-1][sn]))
                f.material_index = mat_idx
    return set(bm.faces) - before


def finish_and_export(name: str, bm: bmesh.types.BMesh, mats: list[bpy.types.Material]) -> None:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    for m in mats:
        me.materials.append(m)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:   # smooth so glTF export keeps connected pieces welded for spec split "pieces"
        p.use_smooth = True
    bpy.context.scene.collection.objects.link(bpy.data.objects.new(name, me))
    path = os.path.join(ROOT, 'models', f'{name}.glb')
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', export_yup=True,
                              export_cameras=False, export_lights=False)
    print(f'MADE models/{name}.glb: {len(me.polygons)} faces')


def boolean_union_objects(main_obj: bpy.types.Object, other_objs: list[bpy.types.Object]) -> None:
    """Fuses `other_objs` into `main_obj` as one connected mesh island, preserving materials."""
    for other in other_objs:
        bpy.ops.object.select_all(action='DESELECT')
        main_obj.select_set(True)
        bpy.context.view_layer.objects.active = main_obj
        mod = main_obj.modifiers.new(name='fuse', type='BOOLEAN')
        mod.operation = 'UNION'
        mod.solver = 'EXACT'
        mod.object = other
        bpy.ops.object.modifier_apply(modifier=mod.name)
        bpy.data.objects.remove(other, do_unlink=True)


# ---------- 1. Bubblegum-Pink Simpsons Wall-Mounted Kitchen Telephone ----------
def build_wall_phone() -> None:
    """Bubblegum-pink Simpsons wall-mounted kitchen telephone:
    Local frame:
      - X width:  -0.070 .. +0.070 (0.140 m)
      - Y depth:  -0.045 .. +0.045 (0.090 m), facing -Y, flat wall-mount back at y = +0.045
      - Z height:  0.000 .. +0.240 (0.240 m)

    Contains exactly 3 spatially separated connected mesh islands:
      1) Main wall phone housing + metallic side cradle hook + dark cord stub
      2) `phone keypad`: flat vertical rectangular panel on the front (-Y) face
         (x = -0.060..+0.015, y = -0.028..-0.023, z = 0.055..0.150, 0.075 x 0.095 m)
      3) `moving phone handset`: upright side-cradled receiver on the +X side
         (x = +0.030..+0.070, y = -0.045..+0.014, z = 0.012..0.240)
    The parts are drawn below with the handset on the -X side, then mirrored at the end.
    """
    clear_scene()
    mats = [
        make_mat('phone_pink', '#DF86B8'),    # 0: bubblegum-pink wall housing & handset
        make_mat('cord_plum', '#6B3652'),     # 1: dark handset cord stub & ear/mic cap accents
        make_mat('hook_chrome', '#C8CED4'),   # 2: metallic cradle hook & trim
        make_mat('keypad_blue', '#8FB8D8'),   # 3: flat vertical front keypad face
    ]

    # Build Island 1 pieces as separate objects, then boolean-union into 1 connected mesh island
    def make_obj(obj_name: str, bm: bmesh.types.BMesh) -> bpy.types.Object:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new(obj_name)
        for m in mats:
            me.materials.append(m)
        bm.to_mesh(me)
        bm.free()
        obj = bpy.data.objects.new(obj_name, me)
        bpy.context.scene.collection.objects.link(obj)
        return obj

    # 1a. Rounded wall-phone main box with flat wall-mount back at y = +0.045
    bm_body = bmesh.new()
    verts = add_pillowed_box(bm_body, (-0.024, -0.020, 0.012), (0.070, 0.048, 0.222), 0.30, 0.32, 18, 12, 0)
    for v in verts:
        if v.co.y > 0.045:
            v.co.y = 0.045
    # Recessed metallic trim strip across the top of the front face (embedded in housing)
    add_box(bm_body, (-0.016, -0.021, 0.168), (0.062, -0.014, 0.184), 2)
    obj_body = make_obj('body', bm_body)

    # 1b. Metallic side-cradle hook protruding from left side of housing at z = 0.174..0.194
    bm_hook = bmesh.new()
    hook_pts = [
        Vector((-0.016, 0.004, 0.178)),
        Vector((-0.036, 0.004, 0.178)),
        Vector((-0.046, 0.000, 0.178)),
        Vector((-0.050, -0.008, 0.188)),
    ]
    sweep_tube(bm_hook, hook_pts, [0.008, 0.007, 0.007, 0.006], sides=8, mat_idx=2, ref_normal=Vector((0, 0, 1)))
    obj_hook = make_obj('hook', bm_hook)

    # 1c. Dark cord stub emerging from the bottom-left base of the housing down to z = 0.000
    bm_cord = bmesh.new()
    cord_pts = [
        Vector((-0.014, 0.012, 0.028)),
        Vector((-0.032, 0.008, 0.016)),
        Vector((-0.044, -0.004, 0.004)),
    ]
    sweep_tube(bm_cord, cord_pts, [0.006, 0.0055, 0.0045], sides=8, mat_idx=1, ref_normal=Vector((0, 1, 0)))
    # Ensure exact floor/bottom contact z = 0.000 on cord tip
    for v in bm_cord.verts:
        if v.co.z < 0.0:
            v.co.z = 0.0
    obj_cord = make_obj('cord', bm_cord)

    # Fuse body + hook + cord stub into Island 1
    boolean_union_objects(obj_body, [obj_hook, obj_cord])

    # Extract Island 1 back into a master BMesh, then append Island 2 & Island 3 cleanly
    bm = bmesh.new()
    bm.from_mesh(obj_body.data)
    bpy.data.objects.remove(obj_body, do_unlink=True)

    # Island 2: Flat vertical `phone keypad` panel on front (-Y) face (0.075 m wide x 0.095 m tall)
    # Clean 3 mm gap in front of main housing (housing front y = -0.020, keypad y = -0.028..-0.023)
    add_box(bm, (-0.015, -0.028, 0.055), (0.060, -0.023, 0.150), mat_idx=3)

    # Island 3: Upright side-cradled `moving phone handset` on -X side (clean >= 6 mm gap from housing/hook)
    # Earpiece cup at top (z ~ 0.215..0.240), handle bar along z, mouthpiece cup at bottom (z ~ 0.012..0.038)
    hs_pts = [
        Vector((-0.050,  0.000, 0.028)),   # mouthpiece rim facing +Y toward cradle
        Vector((-0.050, -0.014, 0.028)),   # mouthpiece bowl
        Vector((-0.050, -0.028, 0.044)),   # lower handle bend
        Vector((-0.050, -0.032, 0.126)),   # center grip bar
        Vector((-0.050, -0.028, 0.208)),   # upper handle bend
        Vector((-0.050, -0.014, 0.224)),   # earpiece bowl
        Vector((-0.050,  0.000, 0.224)),   # earpiece rim facing +Y toward cradle
    ]
    hs_rad = [0.018, 0.020, 0.013, 0.012, 0.013, 0.020, 0.018]
    sweep_tube(bm, hs_pts, hs_rad, sides=12, mat_idx=0, ref_normal=Vector((1, 0, 0)))

    # Snap lowest vertex to z = 0.000
    min_z = min(v.co.z for v in bm.verts)
    if abs(min_z) > 1e-5:
        for v in bm.verts:
            v.co.z -= min_z

    # Mirror it left to right, so the handset, its hook and the cord stub end up on the +X side and the
    # keypad on the -X side. Hung in the kitchen, +X is the side toward the hallway arch, where there is
    # open space. On the -X side the fridge stands close, and a handset lifted to your ear with a turn
    # of the wrist swung its far end into the fridge (tests/rooms/kitchen.gd). Everything above is
    # drawn for the -X side; mirroring at the end keeps those numbers as they were measured.
    for v in bm.verts:
        v.co.x = -v.co.x
    bmesh.ops.reverse_faces(bm, faces=bm.faces)   # a mirror turns every face inside out

    finish_and_export('wall_phone', bm, mats)


# ---------- 2. Cartoon Pony Skeleton ----------
def build_pony_skeleton() -> None:
    """Low-poly cartoon pony skeleton (~0.34 x 0.58 x 0.42 m, resting cleanly on z = 0,
    single #F2EAD8 bone material, ~180-280 faces):
    Facing -Y (head toward -Y, tail toward +Y) for Homer's behind-stairs surprise pony closet."""
    clear_scene()
    mats = [
        make_mat('bone_ivory', '#F2EAD8'),   # 0: single ivory bone material
    ]
    bm = bmesh.new()

    def bone_lim(pts: list[tuple[float, float, float]], radii: list[float], sides: int = 4) -> None:
        sweep_tube(bm, [Vector(p) for p in pts], radii, sides=sides, cap_start=True, cap_end=True,
                   mat_idx=0, ref_normal=Vector((0, 0, 1)), angle_offset=math.pi / 4.0)

    # 1. Spine: curved 4-sided bone column from tail base (+Y) through pelvis & ribcage up to neck base (-Y)
    # 5 segments -> 5*4 + 2 = 22 faces
    spine_pts = [
        (0.0,  0.22, 0.14),
        (0.0,  0.14, 0.18),
        (0.0,  0.04, 0.21),
        (0.0, -0.06, 0.22),
        (0.0, -0.14, 0.24),
        (0.0, -0.18, 0.31),   # rising neck base
    ]
    spine_r = [0.020, 0.022, 0.022, 0.024, 0.022, 0.020]
    bone_lim(spine_pts, spine_r, sides=4)

    # Short bony tail curling down at rear (+Y) (3 segments -> 14 faces)
    bone_lim([(0.0, 0.22, 0.14), (0.0, 0.26, 0.11), (0.0, 0.28, 0.06), (0.0, 0.27, 0.02)],
             [0.015, 0.012, 0.009, 0.006], sides=4)

    # 2. Pelvis saddle block at rear (+Y) (6 faces)
    add_box(bm, (-0.085, 0.13, 0.11), (0.085, 0.22, 0.19), 0)

    # 3. Ribcage: 4 arched rib hoops wrapping down from spine around chest + sternum bar
    # Each rib hoop: 4 segments x 4 sides + 2 caps = 18 faces -> 4 * 18 = 72 faces + 6 sternum = 78 faces
    for ry, rx, rz_top, rz_bot in (
        ( 0.08, 0.095, 0.19, 0.07),
        ( 0.02, 0.115, 0.21, 0.06),
        (-0.04, 0.110, 0.22, 0.07),
        (-0.10, 0.088, 0.23, 0.09),
    ):
        rib_pts = [
            (-0.018, ry, max(0.068, min(rz_bot, 0.082))),
            (-rx,        ry, (rz_top + rz_bot) * 0.5),
            ( 0.0,       ry, rz_top),
            ( rx,        ry, (rz_top + rz_bot) * 0.5),
            ( 0.018, ry, max(0.068, min(rz_bot, 0.082))),
        ]
        bone_lim(rib_pts, [0.010, 0.012, 0.013, 0.012, 0.010], sides=4)
    # Sternum keel bar connecting bottom of ribs
    add_box(bm, (-0.022, -0.11, 0.06), (0.022, 0.09, 0.09), 0)

    # 4. 4 Folded bony legs resting cleanly on z = 0.000 (spanning X = -0.17..+0.17, Y = -0.20..+0.26)
    # Each leg: 3 segments x 4 sides + 2 caps = 14 faces -> 4 * 14 = 56 faces
    for sx in (-1.0, 1.0):
        # Front folded legs (shoulder -> elbow forward -> folded knee -> hoof on floor z = 0.000..0.025)
        bone_lim([
            (sx * 0.085, -0.10, 0.16),
            (sx * 0.145, -0.08, 0.08),
            (sx * 0.155, -0.17, 0.025),
            (sx * 0.115, -0.22, 0.014),
        ], [0.016, 0.013, 0.012, 0.014], sides=4)
        # Rear folded legs (hip -> hock backward -> folded shin -> rear hoof on floor z = 0.000..0.025)
        bone_lim([
            (sx * 0.085, 0.18, 0.14),
            (sx * 0.150, 0.24, 0.07),
            (sx * 0.155, 0.14, 0.025),
            (sx * 0.120, 0.07, 0.014),
        ], [0.017, 0.014, 0.012, 0.014], sides=4)

    # 5. Elongated equine skull facing -Y (z = 0.25..0.42, y = -0.30..-0.14)
    # Cranium box (6) + snout box (6) + mandible jaw (6) + 2 orbital brow arches (2*10) + 2 ear nubs (2*6) = ~50 faces
    # Cranium
    add_box(bm, (-0.052, -0.21, 0.30), (0.052, -0.13, 0.39), 0)
    # Elongated tapered equine snout/muzzle reaching y = -0.30
    snout = add_box(bm, (-0.036, -0.30, 0.29), (0.036, -0.21, 0.36), 0)
    for v in snout:
        if v.co.y < -0.25:
            v.co.x *= 0.72
            v.co.z -= 0.02
    # Slightly open lower jaw / mandible
    add_box(bm, (-0.028, -0.29, 0.25), (0.028, -0.16, 0.28), 0)
    # Sculpted bony eye socket brow ridges & cheek rims on each side (creates unmistakable hollow socket shadow!)
    for sx in (-1.0, 1.0):
        bone_lim([
            (sx * 0.050, -0.21, 0.365),
            (sx * 0.064, -0.19, 0.382),
            (sx * 0.062, -0.165, 0.365),
            (sx * 0.052, -0.185, 0.335),
        ], [0.008, 0.009, 0.008, 0.008], sides=4)
        # Tiny bony ear/crest stubs on top of cranium reaching z = 0.420
        add_box(bm, (sx * 0.028 - 0.010, -0.165, 0.39), (sx * 0.028 + 0.010, -0.145, 0.42), 0)

    # Snap lowest vertices cleanly onto z = 0.000
    min_z = min(v.co.z for v in bm.verts)
    if abs(min_z) > 1e-5:
        for v in bm.verts:
            v.co.z -= min_z

    finish_and_export('pony_skeleton', bm, mats)


if __name__ == '__main__':
    build_wall_phone()
    build_pony_skeleton()
