"""Generates smooth, curved cartoon hero GLB models into models/ (CC0, listed in models/models.json):
    - models/saxophone.glb   Lisa's alto saxophone (swept J-bow, conical body, flared bell, S-crook neck,
                             ebonite mouthpiece, brass rods/brace and mother-of-pearl key cups)
    - models/rubber_duck.glb Smooth sculpted cartoon rubber duck (plump body, upturned tail, wing reliefs,
                             contoured smiling orange bill and eyes)
    - models/mug.glb         Hollow ceramic mug with swept C-handle (Vessel-compatible)
    - models/bowl.glb        Hollow ceramic bowl with foot ring (Vessel-compatible)

Run with:
    blender -b --python tools/blender/make_hero_models.py
"""
import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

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


def export_glb(filename: str) -> None:
    path = os.path.join(ROOT, 'models', filename)
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', export_yup=True,
                              export_cameras=False, export_lights=False)
    faces = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == 'MESH')
    print(f'MADE models/{filename}: {faces} faces')


def sweep_tube(bm: bmesh.types.BMesh, points: list[Vector], radii: list[float],
               sides: int = 16, cap_start: bool = False, cap_end: bool = False,
               mat_idx: int = 0, ref_normal: Vector = Vector((1, 0, 0))) -> None:
    """Sweeps a smooth circular cross-section along `points` with per-point `radii`, with zero twisting."""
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
            ang = 2.0 * math.pi * s / sides
            ring.append(bm.verts.new(p + (side * math.cos(ang) + bino * math.sin(ang)) * r))
        rings.append(ring)

    for i in range(n - 1):
        r0, r1 = rings[i], rings[i + 1]
        for s in range(sides):
            sn = (s + 1) % sides
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            f.material_index = mat_idx

    if cap_start and radii[0] > 1e-5:
        c = bm.verts.new(points[0])
        for s in range(sides):
            sn = (s + 1) % sides
            f = bm.faces.new((c, rings[0][sn], rings[0][s]))
            f.material_index = mat_idx
    if cap_end and radii[-1] > 1e-5:
        c = bm.verts.new(points[-1])
        for s in range(sides):
            sn = (s + 1) % sides
            f = bm.faces.new((c, rings[-1][s], rings[-1][sn]))
            f.material_index = mat_idx


def lathe(bm: bmesh.types.BMesh, profile: list[tuple[float, float]], center: Vector,
          sides: int = 20, mat_idx: int = 0, scale_xy: tuple[float, float] = (1.0, 1.0)) -> None:
    """Revolves an (r, z) profile around the Z axis through `center`."""
    rings = []
    for r, z in profile:
        if r <= 1e-5:
            rings.append([bm.verts.new(center + Vector((0.0, 0.0, z)))])
        else:
            ring = []
            for s in range(sides):
                a = 2.0 * math.pi * s / sides
                ring.append(bm.verts.new(center + Vector((math.cos(a) * r * scale_xy[0],
                                                          math.sin(a) * r * scale_xy[1], z))))
            rings.append(ring)
    for i in range(len(profile) - 1):
        r0, r1 = rings[i], rings[i + 1]
        if len(r0) == 1 and len(r1) > 1:
            for s in range(sides):
                sn = (s + 1) % sides
                f = bm.faces.new((r0[0], r1[s], r1[sn]))
                f.material_index = mat_idx
        elif len(r1) == 1 and len(r0) > 1:
            for s in range(sides):
                sn = (s + 1) % sides
                f = bm.faces.new((r0[s], r1[0], r0[sn]))
                f.material_index = mat_idx
        elif len(r0) > 1 and len(r1) > 1:
            for s in range(sides):
                sn = (s + 1) % sides
                f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
                f.material_index = mat_idx


# ---------- 1. Lisa's Alto Saxophone ----------
# Built in Blender axes (X east, Y north, Z up) so bottom-centre sits at (0, 0, 0), overall height ~0.764 m,
# mouthpiece tip at (0, -0.155, 0.750) -> Godot (0, 0.750, 0.155), matching behaviours/saxophone.gd exactly!
def build_saxophone() -> None:
    clear_scene()
    mats = [
        make_mat('brass', '#E8B83A'),       # 0: warm golden brass body & neck
        make_mat('dark_brass', '#C9952A'),  # 1: rolled bell rim, key rods, collar rings, ligature
        make_mat('throat', '#5A3A10'),      # 2: deep shaded bell interior
        make_mat('ebonite', '#1E1A1A'),     # 3: black mouthpiece
        make_mat('pearl', '#F4F1E6'),       # 4: mother-of-pearl key touches & neck cork highlight
    ]
    bm = bmesh.new()

    # Main conical body + bottom J-bow + rising bell throat + flared bell, as one continuous seamless sweep!
    # Body runs down along (0, 0, z) from z=0.690 to z=0.145, curves in a U-bend around (0, 0.052, 0.145)
    # down to z=0.055 and up to (0, 0.104, 0.150), then rises and flares into the alto bell at (0, 0.112, 0.452).
    spine_pts = []
    spine_rad = []

    # Top tenon down to bow entry (conical widening from 15 mm to 33 mm radius)
    body_steps = [
        (0.690, 0.0145),
        (0.675, 0.0155),
        (0.560, 0.0205),
        (0.420, 0.0255),
        (0.280, 0.0300),
        (0.155, 0.0335),
    ]
    for z, r in body_steps:
        spine_pts.append(Vector((0.0, 0.0, z)))
        spine_rad.append(r)

    # Smooth 180-degree U-bow in the Y-Z plane (center y=0.052, z=0.145, drop radius 0.090 so bottom of tube reaches z=0.02)
    bow_cy, bow_cz, bow_ry, bow_rz = 0.052, 0.148, 0.052, 0.092
    for k in range(1, 16):
        t = k / 16.0
        ang = math.pi * t   # 0 (south, y=0) -> pi (north, y=0.104)
        y = bow_cy - math.cos(ang) * bow_ry
        z = bow_cz - math.sin(ang) * bow_rz
        r = 0.0335 + 0.0055 * math.sin(ang * 0.85)
        spine_pts.append(Vector((0.0, y, z)))
        spine_rad.append(r)

    # Rising bell stack & exponential horn flare (tilted slightly forward/north like a classic alto sax bell)
    bell_steps = [
        (0.104, 0.155, 0.039),
        (0.106, 0.250, 0.042),
        (0.108, 0.330, 0.047),
        (0.110, 0.375, 0.055),
        (0.112, 0.408, 0.066),
        (0.114, 0.432, 0.079),
        (0.115, 0.448, 0.088),
    ]
    for y, z, r in bell_steps:
        spine_pts.append(Vector((0.0, y, z)))
        spine_rad.append(r)

    sweep_tube(bm, spine_pts, spine_rad, sides=18, cap_start=True, cap_end=False, mat_idx=0)

    # Rolled dark-brass bell rim + deep recessed dark interior throat so looking into the bell has real depth!
    lathe(bm, [
        (0.085, 0.446),
        (0.091, 0.449),
        (0.092, 0.455),
        (0.086, 0.457),
        (0.082, 0.451),
    ], Vector((0.0, 0.115, 0.0)), sides=20, mat_idx=1)

    lathe(bm, [
        (0.082, 0.451),
        (0.056, 0.395),
        (0.040, 0.320),
        (0.000, 0.310),
    ], Vector((0.0, 0.112, 0.0)), sides=18, mat_idx=2)

    # Decorative tenon receiver ring & bow guard rings (dark brass)
    for ring_y, ring_z, ring_r, ring_h in [
        (0.000, 0.684, 0.0175, 0.014),
        (0.000, 0.160, 0.0355, 0.012),
        (0.104, 0.165, 0.0410, 0.012),
    ]:
        lathe(bm, [
            (ring_r * 0.92, ring_z - ring_h * 0.5),
            (ring_r,        ring_z - ring_h * 0.35),
            (ring_r,        ring_z + ring_h * 0.35),
            (ring_r * 0.92, ring_z + ring_h * 0.5),
        ], Vector((0.0, ring_y, 0.0)), sides=16, mat_idx=1)

    # Style C Hero Details:
    # 1. Circular body-to-bell ring brace between body (y=0) and bell (y=0.107) at z=0.295
    sweep_tube(bm, [Vector((0.0, 0.025, 0.295)), Vector((0.0, 0.041, 0.295))], [0.0042, 0.0042], sides=8, mat_idx=1)
    lathe(bm, [
        (0.011, -0.004),
        (0.015, -0.004),
        (0.015,  0.004),
        (0.011,  0.004),
    ], Vector((0.0, 0.054, 0.295)), sides=16, mat_idx=1, scale_xy=(0.35, 1.0))
    sweep_tube(bm, [Vector((0.0, 0.067, 0.295)), Vector((0.0, 0.080, 0.295))], [0.0042, 0.0042], sides=8, mat_idx=1)

    # 2. Protective J-bow guard plates on both flanks of the lower bend (y=0.052, z=0.092)
    for sx in (-1.0, 1.0):
        guard_pts = [Vector((sx * 0.032, 0.052, 0.095)), Vector((sx * 0.038, 0.052, 0.095))]
        sweep_tube(bm, guard_pts, [0.026, 0.022], sides=14, cap_start=False, cap_end=True, mat_idx=1, ref_normal=Vector((0, 0, 1)))

    # 3. Low B / Bb bell-side tone-hole pad cups & protective wire key guard on the right (+X) side of the bell
    for kz, bell_r in ((0.220, 0.0405), (0.280, 0.0435)):
        cup_p = [Vector((bell_r - 0.003, 0.106, kz)), Vector((bell_r + 0.007, 0.106, kz))]
        sweep_tube(bm, cup_p, [0.0155, 0.0170], sides=12, cap_start=False, cap_end=True, mat_idx=1, ref_normal=Vector((0, 0, 1)))
    # Protective wire guard hoop & mounting posts over the bell cups
    guard_hoop = [
        Vector((0.040, 0.106, 0.198)),
        Vector((0.054, 0.106, 0.206)),
        Vector((0.055, 0.106, 0.294)),
        Vector((0.042, 0.106, 0.302)),
    ]
    sweep_tube(bm, guard_hoop, [0.0028, 0.0028, 0.0028, 0.0028], sides=8, cap_start=True, cap_end=True, mat_idx=1)

    # Smooth S-crook gooseneck curving up from (0, 0, 0.690) to crest ~0.764 and forward (-Y) to cork at (0, -0.102, 0.752)
    neck_pts = []
    neck_rad = []
    p0 = Vector((0.0, 0.000, 0.688))
    p1 = Vector((0.0, 0.004, 0.768))
    p2 = Vector((0.0, -0.055, 0.774))
    p3 = Vector((0.0, -0.100, 0.754))
    for k in range(15):
        t = k / 14.0
        u = 1.0 - t
        pt = (u ** 3) * p0 + 3 * (u ** 2) * t * p1 + 3 * u * (t ** 2) * p2 + (t ** 3) * p3
        neck_pts.append(pt)
        neck_rad.append(0.0138 - 0.0043 * t)
    sweep_tube(bm, neck_pts, neck_rad, sides=14, cap_start=False, cap_end=False, mat_idx=0)

    # 4. Octave key collar ring & bridge lever hugging the S-crook gooseneck
    lathe(bm, [
        (0.013, 0.708),
        (0.016, 0.710),
        (0.016, 0.716),
        (0.013, 0.718),
    ], Vector((0.0, 0.001, 0.0)), sides=14, mat_idx=1)
    octave_pts = [
        Vector((0.013, 0.001, 0.713)),
        Vector((0.013, -0.012, 0.758)),
        Vector((0.000, -0.044, 0.774)),
    ]
    sweep_tube(bm, octave_pts, [0.0025, 0.0025, 0.0032], sides=8, cap_start=True, cap_end=True, mat_idx=1)

    # Cork sleeve + tapered black ebonite mouthpiece ending right at (0, -0.155, 0.750)!
    cork_pts = [Vector((0.0, -0.098, 0.7545)), Vector((0.0, -0.112, 0.753))]
    sweep_tube(bm, cork_pts, [0.0098, 0.0098], sides=12, mat_idx=4)

    mp_pts = [
        Vector((0.0, -0.110, 0.7532)),
        Vector((0.0, -0.128, 0.7520)),
        Vector((0.0, -0.144, 0.7510)),
        Vector((0.0, -0.156, 0.7500)),
    ]
    mp_rad = [0.0122, 0.0120, 0.0085, 0.0042]
    sweep_tube(bm, mp_pts, mp_rad, sides=12, cap_start=True, cap_end=True, mat_idx=3)

    # Brass ligature band on the mouthpiece
    sweep_tube(bm, [Vector((0.0, -0.118, 0.7526)), Vector((0.0, -0.127, 0.7520))], [0.0130, 0.0128], sides=12, cap_start=True, cap_end=True, mat_idx=1)

    # 5. Long key rod + mounting posts + rolled tone-hole chimneys + brass key cups + pearl touches + upper palm levers
    sweep_tube(bm, [Vector((0.034, 0.011, 0.195)), Vector((0.020, 0.011, 0.640))], [0.0036, 0.0030], sides=8, cap_start=True, cap_end=True, mat_idx=1)
    for post_z in (0.200, 0.420, 0.635):
        pr = 0.0335 - (post_z - 0.155) / (0.690 - 0.155) * (0.0335 - 0.0145)
        sweep_tube(bm, [Vector((pr - 0.002, 0.011, post_z)), Vector((pr + 0.008, 0.011, post_z))], [0.0032, 0.0032], sides=8, cap_end=True, mat_idx=1, ref_normal=Vector((0, 0, 1)))

    # Three upper palm keys (high D / Eb / F) on the upper flank
    for i, pz in enumerate((0.545, 0.585, 0.625)):
        pr = 0.0335 - (pz - 0.155) / (0.690 - 0.155) * (0.0335 - 0.0145)
        palm_pts = [Vector((pr + 0.002, 0.016 + i * 0.003, pz - 0.014)), Vector((pr + 0.005, 0.016 + i * 0.003, pz + 0.014))]
        sweep_tube(bm, palm_pts, [0.0030, 0.0050], sides=8, cap_start=True, cap_end=True, mat_idx=1)

    # Rear thumb hook & octave thumb rest on player-facing (-Y) side
    sweep_tube(bm, [Vector((0.0, -0.026, 0.340)), Vector((0.0, -0.038, 0.336)), Vector((0.0, -0.036, 0.354))],
               [0.0038, 0.0036, 0.0032], sides=8, cap_start=True, cap_end=True, mat_idx=1)

    key_zs = [0.225, 0.278, 0.332, 0.455, 0.508, 0.560, 0.612]
    for i, kz in enumerate(key_zs):
        body_r = 0.0335 - (kz - 0.155) / (0.690 - 0.155) * (0.0335 - 0.0145)
        kx = body_r + 0.006
        ky = -0.010
        r_cup = 0.0115 - i * 0.0004
        # Rolled brass tone-hole chimney emerging directly from the body wall
        chim_pts = [Vector((body_r - 0.003, ky + 0.004, kz)), Vector((kx - 0.001, ky + 0.001, kz))]
        sweep_tube(bm, chim_pts, [r_cup * 0.88, r_cup * 0.96], sides=10, cap_start=False, cap_end=False, mat_idx=0, ref_normal=Vector((0, 0, 1)))
        # Brass key cup
        cup_pts = [Vector((kx - 0.002, ky + 0.001, kz)), Vector((kx + 0.003, ky - 0.003, kz))]
        sweep_tube(bm, cup_pts, [r_cup, r_cup * 1.03], sides=10, cap_start=True, cap_end=True, mat_idx=1, ref_normal=Vector((0, 0, 1)))
        # Mother-of-pearl inlay pad
        pad_pts = [Vector((kx + 0.002, ky - 0.002, kz)), Vector((kx + 0.005, ky - 0.004, kz))]
        sweep_tube(bm, pad_pts, [r_cup * 0.80, r_cup * 0.75], sides=10, cap_start=False, cap_end=True, mat_idx=4, ref_normal=Vector((0, 0, 1)))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new('saxophone')
    for m in mats:
        me.materials.append(m)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new('saxophone', me)
    bpy.context.scene.collection.objects.link(ob)
    export_glb('saxophone.glb')


# ---------- 2. Sculpted Cartoon Rubber Duck ----------
# Facing +X (length ~0.14 m along X, width ~0.088 m along Y, height ~0.10 m along Z) so rot in spec orients it cleanly.
def build_rubber_duck() -> None:
    clear_scene()
    mats = [
        make_mat('duck_yellow', '#FED90F'),  # 0: classic Simpsons bright yellow body
        make_mat('duck_wing', '#F2BE0C'),    # 1: slightly warmer yellow wing contour
        make_mat('duck_bill', '#F07824'),    # 2: bright orange smiling bill
        make_mat('duck_eye', '#1A1010'),     # 3: warm ink-black eyes
        make_mat('duck_shine', '#FFFFFF'),   # 4: eye catchlights
    ]
    bm = bmesh.new()

    # Smooth continuous body spine from breast (+X) through plump belly to upturned tail (-X)!
    body_pts = [
        Vector(( 0.044, 0.0, 0.036)),
        Vector(( 0.036, 0.0, 0.034)),
        Vector(( 0.018, 0.0, 0.030)),
        Vector((-0.004, 0.0, 0.029)),
        Vector((-0.026, 0.0, 0.032)),
        Vector((-0.044, 0.0, 0.041)),
        Vector((-0.056, 0.0, 0.053)),
        Vector((-0.063, 0.0, 0.064)),
    ]
    body_rad = [0.012, 0.027, 0.038, 0.041, 0.037, 0.026, 0.014, 0.004]
    # Flatten bottom slightly so it sits flat on the tub rim!
    before_verts = set(bm.verts)
    sweep_tube(bm, body_pts, body_rad, sides=18, cap_start=True, cap_end=True, mat_idx=0, ref_normal=Vector((0, 0, 1)))
    for v in set(bm.verts) - before_verts:
        v.co.y *= 1.06
        if v.co.z < 0.004:
            v.co.z = 0.004 + (v.co.z - 0.004) * 0.2

    # Smooth neck & round cartoon head rising from chest at x=+0.024
    head_profile = [
        (0.000, 0.034),
        (0.023, 0.038),
        (0.021, 0.048),
        (0.026, 0.058),
        (0.029, 0.070),
        (0.027, 0.083),
        (0.020, 0.093),
        (0.010, 0.098),
        (0.000, 0.100),
    ]
    lathe(bm, head_profile, Vector((0.024, 0.0, 0.0)), sides=18, mat_idx=0, scale_xy=(1.04, 0.98))

    # Contoured orange duck bill protruding forward (+X) from head at z=0.066
    bill_pts = [
        Vector((0.044, 0.0, 0.066)),
        Vector((0.055, 0.0, 0.065)),
        Vector((0.066, 0.0, 0.066)),
        Vector((0.073, 0.0, 0.068)),
    ]
    bill_verts_before = set(bm.verts)
    sweep_tube(bm, bill_pts, [0.015, 0.016, 0.013, 0.005], sides=14, cap_start=True, cap_end=True, mat_idx=2, ref_normal=Vector((0, 0, 1)))
    for v in set(bm.verts) - bill_verts_before:
        v.co.y *= 1.32   # wide duck bill!
        v.co.z = 0.066 + (v.co.z - 0.066) * 0.48

    # Folded cartoon side wings on +Y and -Y flanks
    for side in (-1.0, 1.0):
        wing_pts = [
            Vector(( 0.014, side * 0.038, 0.034)),
            Vector((-0.008, side * 0.042, 0.036)),
            Vector((-0.030, side * 0.036, 0.041)),
            Vector((-0.042, side * 0.027, 0.047)),
        ]
        w_before = set(bm.verts)
        sweep_tube(bm, wing_pts, [0.008, 0.013, 0.011, 0.004], sides=10, cap_start=True, cap_end=True, mat_idx=1, ref_normal=Vector((0, 0, 1)))
        for v in set(bm.verts) - w_before:
            v.co.y = side * abs(v.co.y)

        # Crisp oval dark eye + tiny white catchlight
        eye_c = Vector((0.043, side * 0.021, 0.076))
        e_verts = bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=0.0052,
                                            matrix=Matrix.Translation(eye_c))['verts']
        for v in e_verts:
            for f in v.link_faces:
                f.material_index = 3
        s_verts = bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=5, radius=0.0019,
                                            matrix=Matrix.Translation(eye_c + Vector((0.0038, side * 0.0022, 0.0018))))['verts']
        for v in s_verts:
            for f in v.link_faces:
                f.material_index = 4

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new('rubber_duck')
    for m in mats:
        me.materials.append(m)
    bm.to_mesh(me)
    bm.free()
    bpy.context.scene.collection.objects.link(bpy.data.objects.new('rubber_duck', me))
    export_glb('rubber_duck.glb')


# ---------- 3. Hollow Ceramic Mug with Swept C-Handle ----------
def build_mug() -> None:
    clear_scene()
    mat = make_mat('ceramic', '#F4F1E6')
    bm = bmesh.new()
    # Outer wall + rounded lip + hollow inner cavity (0.095 m tall, 0.082 m outer diameter)
    mug_profile = [
        (0.000, 0.000),
        (0.036, 0.000),
        (0.039, 0.005),
        (0.041, 0.090),
        (0.040, 0.095),
        (0.036, 0.095),
        (0.035, 0.090),
        (0.033, 0.010),
        (0.000, 0.009),
    ]
    lathe(bm, mug_profile, Vector((0, 0, 0)), sides=18, mat_idx=0)

    # Smooth D/C handle on +X side
    handle_pts = []
    for k in range(11):
        t = k / 10.0
        ang = -math.pi * 0.46 + math.pi * 0.92 * t
        hx = 0.038 + math.cos(ang) * 0.024
        hz = 0.048 + math.sin(ang) * 0.028
        handle_pts.append(Vector((hx, 0.0, hz)))
    sweep_tube(bm, handle_pts, [0.0055] * len(handle_pts), sides=8, cap_start=True, cap_end=True, mat_idx=0, ref_normal=Vector((0, 1, 0)))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new('mug')
    me.materials.append(mat)
    bm.to_mesh(me)
    bm.free()
    bpy.context.scene.collection.objects.link(bpy.data.objects.new('mug', me))
    export_glb('mug.glb')


# ---------- 4. Hollow Ceramic Cereal/Soup Bowl ----------
def build_bowl() -> None:
    clear_scene()
    mat = make_mat('ceramic', '#F4F1E6')
    bm = bmesh.new()
    # 0.15 m across, 0.068 m tall, with foot ring and hollow interior
    bowl_profile = [
        (0.000, 0.000),
        (0.038, 0.000),
        (0.040, 0.007),
        (0.054, 0.020),
        (0.068, 0.042),
        (0.075, 0.065),
        (0.073, 0.068),
        (0.069, 0.066),
        (0.062, 0.043),
        (0.047, 0.022),
        (0.030, 0.011),
        (0.000, 0.010),
    ]
    lathe(bm, bowl_profile, Vector((0, 0, 0)), sides=20, mat_idx=0)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new('bowl')
    me.materials.append(mat)
    bm.to_mesh(me)
    bm.free()
    bpy.context.scene.collection.objects.link(bpy.data.objects.new('bowl', me))
    export_glb('bowl.glb')


build_saxophone()
build_rubber_duck()
build_mug()
build_bowl()
