"""Generates sculpted Simpsons-style CC0 hero GLB models for the Rumpus Room into models/
(all CC0-1.0, listed in models/models.json):

    - models/beanbag_chair.glb   Homer's plump burnt-orange beanbag lounge chair with sunken seat bowl & radial seams
    - models/clown_bop_bag.glb   Weighted roly-poly inflatable carnival clown bop-bag (lime base, lavender shirt,
                                 gloved hands, blue bow tie, cheerful face, red bulb nose, teal hair tufts, party cap)
    - models/portable_tv.glb     1980s tabletop portable CRT TV (tv.gd-compatible split islands: tv screen, knobs,
                                 power buttons, and crooked bent wire coat-hanger antenna)
    - models/rumpus_table.glb    Molded orange plastic rumpus play / TV table with rounded corners & splayed legs
    - models/reflex_bag.glb      Floor-standing spring-pole reflex punching speed-ball (weighted base + spring + pear ball)
    - models/toy_phone.glb       Bubblegum-pink retro desk/floor telephone (phone.gd-compatible handset & keypad islands)
    - models/soda_can.glb        Crimson-red aluminum pop-top beverage can with white stripes & sculpted pull-tab
    - models/smoke_detector.glb  Round cream-tan ceiling/wall smoke alarm with radial vent slots, test button & LED
    - models/wall_register.glb   Wide rectangular louvered HVAC return-air wall register grille

Run with:
    blender -b --python tools/blender/make_rumpus_models.py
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


def sweep_tube(bm: bmesh.types.BMesh, points: list[Vector], radii: list[float],
               sides: int = 14, cap_start: bool = True, cap_end: bool = True,
               mat_idx: int = 0, ref_normal: Vector = Vector((1, 0, 0))) -> set:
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
    return set(bm.faces) - before


def lathe_z(bm: bmesh.types.BMesh, profile: list[tuple[float, float]], center: Vector = Vector((0, 0, 0)),
            sides: int = 24, mat_idx: int = 0, scale_xy: tuple[float, float] = (1.0, 1.0)) -> set:
    before = set(bm.faces)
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
                bm.faces.new((r0[0], r1[s], r1[sn])).material_index = mat_idx
        elif len(r1) == 1 and len(r0) > 1:
            for s in range(sides):
                sn = (s + 1) % sides
                bm.faces.new((r0[s], r1[0], r0[sn])).material_index = mat_idx
        elif len(r0) > 1 and len(r1) > 1:
            for s in range(sides):
                sn = (s + 1) % sides
                bm.faces.new((r0[s], r0[sn], r1[sn], r1[s])).material_index = mat_idx
    return set(bm.faces) - before


def lathe_axis(bm: bmesh.types.BMesh, profile_ar: list[tuple[float, float]], origin: Vector,
               axis: Vector, sides: int = 18, mat_idx: int = 0) -> set:
    """Revolves an (along_axis, radius) profile around an arbitrary unit `axis` starting from `origin`."""
    before = set(bm.faces)
    ax = axis.normalized()
    ref = Vector((0, 0, 1)) if abs(ax.z) < 0.9 else Vector((0, 1, 0))
    u = ax.cross(ref).normalized()
    v = ax.cross(u).normalized()
    rings = []
    for along, r in profile_ar:
        c = origin + ax * along
        if r <= 1e-5:
            rings.append([bm.verts.new(c)])
        else:
            ring = []
            for s in range(sides):
                ang = 2.0 * math.pi * s / sides
                ring.append(bm.verts.new(c + (u * math.cos(ang) + v * math.sin(ang)) * r))
            rings.append(ring)
    for i in range(len(profile_ar) - 1):
        r0, r1 = rings[i], rings[i + 1]
        if len(r0) == 1 and len(r1) > 1:
            for s in range(sides):
                sn = (s + 1) % sides
                bm.faces.new((r0[0], r1[s], r1[sn])).material_index = mat_idx
        elif len(r1) == 1 and len(r0) > 1:
            for s in range(sides):
                sn = (s + 1) % sides
                bm.faces.new((r0[s], r1[0], r0[sn])).material_index = mat_idx
        else:
            for s in range(sides):
                sn = (s + 1) % sides
                bm.faces.new((r0[s], r0[sn], r1[sn], r1[s])).material_index = mat_idx
    return set(bm.faces) - before


def add_pillowed_box(bm: bmesh.types.BMesh, lo: tuple[float, float, float], hi: tuple[float, float, float],
                     exp_xy: float = 0.65, exp_z: float = 0.72, u_seg: int = 20, v_seg: int = 12,
                     mat_idx: int = 0) -> list:
    """Creates a smooth closed superellipsoid block filling [lo, hi] without sharp 90-degree cube corners."""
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


def add_box(bm: bmesh.types.BMesh, lo: tuple[float, float, float], hi: tuple[float, float, float], mat_idx: int = 0) -> list:
    made = bmesh.ops.create_cube(bm, size=1.0)['verts']
    bmesh.ops.scale(bm, vec=Vector(hi) - Vector(lo), verts=made)
    bmesh.ops.translate(bm, vec=(Vector(lo) + Vector(hi)) * 0.5, verts=made)
    for f in {f for v in made for f in v.link_faces}:
        f.material_index = mat_idx
    return made


# ---------- 1. Homer's Plump Burnt-Orange Beanbag Chair ----------
def build_beanbag_chair() -> None:
    """Plump pear-shaped Simpsons burnt-orange beanbag lounge chair (~0.90 x 0.88 x 0.70 m, facing +X):
    wide cushioned floor belly, sunken sculpted seat pocket on +X, tall puffed horseshoe backrest on -X,
    and 6 subtle pinched radial seam lobes so cel outlines draw organic cartoon folds."""
    clear_scene()
    mats = [
        make_mat('beanbag_orange', '#DE681E'),   # 0: classic rumpus-room burnt orange vinyl/cloth
        make_mat('beanbag_seam', '#B85014'),     # 1: pinched seam piping & crown gather button
    ]
    bm = bmesh.new()

    u_seg, v_seg = 36, 22
    verts_grid = []
    for iv in range(v_seg + 1):
        phi = -0.5 * math.pi + math.pi * (iv / v_seg)   # -pi/2 (bottom) .. +pi/2 (crown)
        cp, sp = math.cos(phi), math.sin(phi)
        row = []
        for iu in range(u_seg):
            theta = 2.0 * math.pi * (iu / u_seg)        # 0 = +X (front seat), pi = -X (backrest)
            ct, st = math.cos(theta), math.sin(theta)

            # Base pear/squat-cushion silhouette
            height_u = 0.5 * (sp + 1.0)                 # 0 at floor .. 1 at top
            belly = 1.0 + 0.22 * math.sin(math.pi * min(1.0, height_u * 1.35)) * (1.0 - 0.35 * height_u)
            rx = 0.45 * (cp ** 0.82) * belly
            ry = 0.44 * (cp ** 0.82) * belly

            # 6-panel stitched vinyl beanbag lobe puffiness (subtle 3.5% radial pinch along 6 seams):
            seam_wave = abs(math.sin(3.0 * theta))
            puff = 0.965 + 0.045 * (seam_wave ** 0.65)
            x = ct * rx * puff
            y = st * ry * puff

            # Base vertical height with flat floor rest (z = 0.0)
            z = (height_u ** 0.86) * 0.58

            # Tall horseshoe backrest rising on -X (ct < 0) and wrapping gently into side bolsters:
            back_w = max(0.0, -ct) ** 1.15
            side_bolster = (abs(st) ** 1.6) * max(0.0, 1.0 - max(0.0, ct) * 0.8)
            z += 0.16 * back_w * (height_u ** 0.75)
            z += 0.05 * side_bolster * math.sin(math.pi * height_u)
            # Lean backrest crown slightly backward (-X) for classic lounger profile
            x -= 0.06 * back_w * (height_u ** 1.3)

            # Deep inviting sunken seat depression on the +X upper-front cushion:
            if sp > -0.05:
                dx_s = (x - 0.11) / 0.25
                dy_s = y / 0.24
                scoop = math.exp(-(dx_s * dx_s + dy_s * dy_s))
                z -= 0.17 * scoop * ((sp + 0.05) / 1.05) ** 0.85

            # Flatten bottom contact circle cleanly onto z = 0.000
            if z < 0.018:
                z = max(0.0, z * 0.25)
            row.append(bm.verts.new(Vector((x, y, z))))
        verts_grid.append(row)

    bot_pole = bm.verts.new(Vector((-0.02, 0.0, 0.0)))
    top_ring = verts_grid[v_seg - 1]
    top_mean = sum((v.co for v in top_ring), Vector((0.0, 0.0, 0.0))) / u_seg
    top_pole = bm.verts.new(top_mean + Vector((0.0, 0.0, 0.010)))
    # Remove unused raw pole rings (0 and v_seg) so zero stray vertices exist
    for v in verts_grid[0] + verts_grid[v_seg]:
        bm.verts.remove(v)

    for iv in range(1, v_seg):
        r0 = verts_grid[iv]
        for iu in range(u_seg):
            iun = (iu + 1) % u_seg
            if iv == 1:
                bm.faces.new((bot_pole, r0[iun], r0[iu])).material_index = 0
            if iv < v_seg - 1:
                r1 = verts_grid[iv + 1]
                bm.faces.new((r0[iu], r0[iun], r1[iun], r1[iu])).material_index = 0
            else:
                bm.faces.new((r0[iu], r0[iun], top_pole)).material_index = 0

    # Top backrest gather button centered smoothly on the backrest peak
    back_peak = max(verts_grid[v_seg - 2], key=lambda v: v.co.z).co
    lathe_z(bm, [(0.0, 0.0), (0.024, 0.0), (0.026, 0.009), (0.0, 0.012)],
            Vector((back_peak.x, back_peak.y, back_peak.z - 0.004)), sides=14, mat_idx=1)

    finish_and_export('beanbag_chair', bm, mats)


# ---------- 2. Weighted Roly-Poly Inflatable Carnival Clown Bop-Bag ----------
def build_clown_bop_bag() -> None:
    """Clean-room CC0 1980s inflatable weighted roly-poly clown punching bag (z = 0..1.04 m, facing +X):
    lime-green weighted base hemisphere, lilac clown shirt with white cartoon gloved hands & yellow cuffs,
    blue 3D bow tie, cheerful white-painted clown face, big eyes, cherry-red bulb nose, teal side hair tufts,
    and tiny orange party cap."""
    clear_scene()
    mats = [
        make_mat('base_lime', '#8EB329'),     # 0: weighted lime-green vinyl bottom hemisphere
        make_mat('shirt_lilac', '#B67AC2'),   # 1: lavender clown shirt torso
        make_mat('skin_tan', '#E8C68E'),      # 2: tan head & muzzle
        make_mat('paint_white', '#F6F3EA'),   # 3: white clown face mask & gloved hands
        make_mat('cuff_yellow', '#F2C830'),   # 4: yellow collar & wrist cuffs
        make_mat('bow_blue', '#3A86C8'),      # 5: blue bow tie
        make_mat('nose_red', '#D93829'),      # 6: cherry-red bulb nose
        make_mat('hair_teal', '#1D7858'),     # 7: dark-teal side hair tufts & hat pom
        make_mat('hat_orange', '#E47822'),    # 8: tiny orange party cone hat
        make_mat('ink_dark', '#1E181A'),      # 9: pupils & open mouth grin
    ]
    bm = bmesh.new()

    # Main inflatable roly-poly vinyl body profile (z = 0.000 .. 0.960)
    body_prof = [
        (0.000, 0.000),
        (0.085, 0.004),
        (0.152, 0.028),
        (0.198, 0.080),
        (0.216, 0.160),
        (0.218, 0.250),
        (0.210, 0.340),   # top of lime weighted base
        (0.206, 0.360),   # lilac shirt begins
        (0.202, 0.460),
        (0.192, 0.560),
        (0.178, 0.645),
        (0.168, 0.668),   # yellow collar band
        (0.172, 0.690),   # tan clown head begins
        (0.176, 0.770),
        (0.170, 0.855),
        (0.145, 0.915),
        (0.095, 0.948),
        (0.000, 0.960),
    ]
    body_faces = lathe_z(bm, body_prof, Vector((0, 0, 0)), sides=28, mat_idx=0)
    for f in body_faces:
        c = f.calc_center_median()
        if c.z < 0.350:
            f.material_index = 0
        elif c.z < 0.656:
            f.material_index = 1
        elif c.z < 0.680:
            f.material_index = 4
        else:
            f.material_index = 2

    # Smooth curved oval white clown face-paint mask + tan muzzle / grin pad + open laughing mouth:
    add_pillowed_box(bm, (0.118, -0.105, 0.722), (0.184, 0.105, 0.912), 0.88, 0.88, 18, 12, 3)
    add_pillowed_box(bm, (0.135, -0.090, 0.692), (0.194, 0.090, 0.785), 0.82, 0.82, 16, 10, 2)
    add_pillowed_box(bm, (0.162, -0.062, 0.706), (0.199, 0.062, 0.758), 0.78, 0.78, 14, 8, 9)
    add_pillowed_box(bm, (0.174, -0.034, 0.708), (0.201, 0.034, 0.728), 0.82, 0.82, 10, 6, 6)

    # Big cartoon white eyes + dark pupils + cherry-red bulb nose
    for ys in (-1.0, 1.0):
        add_pillowed_box(bm, (0.148, ys * 0.036 - 0.032, 0.808), (0.188, ys * 0.036 + 0.032, 0.884), 0.88, 0.88, 14, 10, 3)
        add_pillowed_box(bm, (0.175, ys * 0.033 - 0.011, 0.834), (0.193, ys * 0.033 + 0.011, 0.858), 0.92, 0.92, 10, 8, 9)
    add_pillowed_box(bm, (0.165, -0.028, 0.774), (0.220, 0.028, 0.826), 0.92, 0.92, 14, 10, 6)

    # Fluffy 3-lobe dark-teal side clown hair tufts sticking out -Y and +Y (like Krusty/carnival clown hair!)
    for ys in (-1.0, 1.0):
        for dy, dz, rad in ((0.165, 0.835, 0.056), (0.198, 0.885, 0.050), (0.155, 0.915, 0.044)):
            add_pillowed_box(bm, (-0.045, ys * dy - rad, dz - rad), (0.065, ys * dy + rad, dz + rad), 0.86, 0.86, 12, 8, 7)

    # Tiny tilted orange party cone hat + teal pom-pom on top of head (z = 0.945..1.040)
    hat_axis = Vector((0.08, 0.14, 1.0)).normalized()
    lathe_axis(bm, [(0.0, 0.0), (0.0, 0.044), (0.078, 0.006), (0.080, 0.0)], Vector((0.0, 0.01, 0.946)), hat_axis, 16, 8)
    pom_c = Vector((0.0, 0.01, 0.946)) + hat_axis * 0.084
    add_pillowed_box(bm, (pom_c.x - 0.018, pom_c.y - 0.018, pom_c.z - 0.018),
                     (pom_c.x + 0.018, pom_c.y + 0.018, pom_c.z + 0.018), 0.95, 0.95, 10, 8, 7)

    # Sculpted 3D blue bow tie below the chin (z = 0.655)
    add_pillowed_box(bm, (0.158, -0.018, 0.642), (0.188, 0.018, 0.672), 0.82, 0.82, 10, 8, 5)
    for ys in (-1.0, 1.0):
        wing = [
            Vector((0.168, ys * 0.012, 0.657)),
            Vector((0.174, ys * 0.046, 0.657)),
            Vector((0.172, ys * 0.062, 0.657)),
        ]
        sweep_tube(bm, wing, [0.012, 0.024, 0.018], sides=10, mat_idx=5, ref_normal=Vector((0, 0, 1)))

    # Sculpted lilac arms, yellow cuffs, and white gloved hands resting on the belly
    for ys in (-1.0, 1.0):
        arm_pts = [
            Vector((0.04, ys * 0.185, 0.600)),
            Vector((0.11, ys * 0.185, 0.515)),
            Vector((0.165, ys * 0.135, 0.455)),
        ]
        sweep_tube(bm, arm_pts, [0.036, 0.035, 0.032], sides=12, mat_idx=1)
        cuff_pts = [Vector((0.160, ys * 0.138, 0.460)), Vector((0.176, ys * 0.118, 0.445))]
        sweep_tube(bm, cuff_pts, [0.035, 0.034], sides=12, mat_idx=4)
        # Plump white 4-finger cartoon glove resting on the belly
        add_pillowed_box(bm, (0.170, ys * 0.086 - 0.044, 0.398), (0.216, ys * 0.086 + 0.044, 0.465), 0.84, 0.84, 14, 10, 3)
        for fi, fdy in enumerate((-0.024, 0.0, 0.024)):
            add_pillowed_box(bm, (0.188, ys * (0.072 + fdy) - 0.012, 0.382 + 0.004 * abs(fi - 1)),
                             (0.218, ys * (0.072 + fdy) + 0.012, 0.420), 0.90, 0.90, 8, 6, 3)

    finish_and_export('clown_bop_bag', bm, mats)


# ---------- 3. 1980s Portable Tabletop CRT TV with Bent Wire Coat-Hanger Antenna ----------
def build_portable_tv() -> None:
    """Compact 1980s cool blue-grey portable tabletop CRT TV facing +X (tv.gd-compatible!):
    - Main cabinet body (x = -0.155..+0.132, y = -0.180..+0.180, z = 0.000..0.295)
    - Separate convex 4:3 CRT `tv screen` island (x = 0.137..0.152, y = -0.152..+0.078, z = 0.044..0.252)
    - Separate control islands on the +Y right front panel:
        * `moving tv knob top`    (season selector, z = 0.218)
        * `moving tv knob bottom` (episode selector, z = 0.162)
        * `moving tv knob volume` (volume knob, z = 0.112)
        * `moving tv button left` (ON button, y = 0.114, z = 0.062)
        * `moving tv button right`(OFF button, y = 0.148, z = 0.062)
    - Separate crooked bent wire coat-hanger aerial island (`moving tv antenna north`, z = 0.316..0.620)."""
    clear_scene()
    mats = [
        make_mat('case_bluegrey', '#A8BAC4'),  # 0: classic rumpus portable TV cool blue-grey shell
        make_mat('case_back', '#7F909A'),      # 1: rear CRT neck housing & handle recess
        make_mat('bezel_dark', '#323840'),     # 2: front screen mask, feet & control bezel
        make_mat('crt_glass', '#46525A'),      # 3: turned-off CRT phosphor glass
        make_mat('knob_charcoal', '#262A30'),  # 4: rotary knobs & OFF button
        make_mat('knob_mark', '#F2EFE6'),      # 5: white dial pointer stripe
        make_mat('btn_power', '#D94438'),      # 6: red ON push button
        make_mat('wire_steel', '#687078'),     # 7: bent wire coat-hanger antenna
    ]
    bm = bmesh.new()

    # 1. Rounded plastic main cabinet + tapered rear CRT housing + 4 rubber feet (z = 0.000..0.295, x <= 0.132)
    add_pillowed_box(bm, (-0.105, -0.180, 0.010), (0.132, 0.180, 0.295), 0.42, 0.42, 24, 14, 0)
    add_pillowed_box(bm, (-0.158, -0.115, 0.055), (-0.085, 0.085, 0.245), 0.55, 0.55, 16, 10, 1)
    # Dark front bezel plate recessed slightly inside the front rim (x = 0.124..0.133)
    add_pillowed_box(bm, (0.122, -0.166, 0.028), (0.133, 0.166, 0.276), 0.35, 0.35, 18, 12, 2)
    # Four rubber feet touching z = 0.000
    for fx in (-0.075, 0.095):
        for fy in (-0.135, 0.135):
            lathe_z(bm, [(0.0, 0.0), (0.018, 0.0), (0.020, 0.014), (0.0, 0.014)], Vector((fx, fy, 0.0)), sides=12, mat_idx=2)
    # Top molded carry handle arch & fixed chrome antenna base socket on upper back-left (-X, -Y)
    handle_pts = [
        Vector((0.00, -0.058, 0.290)),
        Vector((0.00, -0.052, 0.306)),
        Vector((0.00,  0.052, 0.306)),
        Vector((0.00,  0.058, 0.290)),
    ]
    sweep_tube(bm, handle_pts, [0.007, 0.008, 0.008, 0.007], sides=10, mat_idx=1, ref_normal=Vector((1, 0, 0)))
    lathe_z(bm, [(0.0, 0.290), (0.010, 0.290), (0.008, 0.310), (0.0, 0.310)], Vector((-0.082, -0.132, 0.0)), sides=12, mat_idx=7)

    # 2. Separate `tv screen` island (x = 0.137 .. 0.151, clean 4 mm gap in front of cabinet x <= 0.133!):
    scr_verts = add_pillowed_box(bm, (0.137, -0.152, 0.044), (0.151, 0.082, 0.254), 0.38, 0.38, 20, 14, 3)
    for v in scr_verts:
        if v.co.x < 0.143:
            v.co.x = 0.137

    # 3. Separate front-right control islands (x >= 0.138, clean 5 mm gap from bezel x <= 0.133!):
    def add_dial(yc: float, zc: float, rad: float) -> None:
        faces = lathe_axis(bm, [(0.0, 0.0), (0.0, rad), (0.016, rad * 0.92), (0.017, 0.0)],
                           Vector((0.138, yc, zc)), Vector((1, 0, 0)), sides=16, mat_idx=4)
        for f in faces:
            c = f.calc_center_median()
            if c.x > 0.150 and c.z > zc + rad * 0.18 and abs(c.y - yc) < rad * 0.28:
                f.material_index = 5

    add_dial(0.131, 0.218, 0.018)   # moving tv knob top (season)
    add_dial(0.131, 0.162, 0.018)   # moving tv knob bottom (episode)
    add_dial(0.131, 0.112, 0.013)   # moving tv knob volume

    # Two push power buttons: moving tv button left (y = 0.114) & moving tv button right (y = 0.148)
    lathe_axis(bm, [(0.0, 0.0), (0.0, 0.0085), (0.012, 0.0080), (0.012, 0.0)],
               Vector((0.138, 0.114, 0.062)), Vector((1, 0, 0)), sides=14, mat_idx=6)
    lathe_axis(bm, [(0.0, 0.0), (0.0, 0.0085), (0.012, 0.0080), (0.012, 0.0)],
               Vector((0.138, 0.148, 0.062)), Vector((1, 0, 0)), sides=14, mat_idx=4)

    # 4. Separate crooked bent wire coat-hanger antenna island (`moving tv antenna north`, z = 0.316..0.618):
    # Matches the squiggly makeshift coat-hanger wire sticking up out of Homer's rumpus TV!
    hanger_pts = [
        Vector((-0.082, -0.132, 0.316)),
        Vector((-0.082, -0.132, 0.365)),
        Vector((-0.076, -0.162, 0.405)),
        Vector((-0.088, -0.195, 0.452)),
        Vector((-0.080, -0.148, 0.495)),
        Vector((-0.072, -0.172, 0.542)),
        Vector((-0.082, -0.130, 0.578)),
        Vector((-0.084, -0.110, 0.605)),
        Vector((-0.084, -0.128, 0.618)),
        Vector((-0.084, -0.144, 0.606)),
    ]
    hanger_rad = [0.0034, 0.0030, 0.0026, 0.0026, 0.0026, 0.0026, 0.0025, 0.0025, 0.0025, 0.0028]
    sweep_tube(bm, hanger_pts, hanger_rad, sides=8, mat_idx=7, ref_normal=Vector((1, 0, 0)))

    finish_and_export('portable_tv', bm, mats)


# ---------- 4. Molded Orange Plastic Rumpus Play / TV Table ----------
def build_rumpus_table() -> None:
    """Smooth one-piece molded golden-orange plastic rumpus table (0.68 x 0.54 x 0.42 m):
    pillowed rounded-corner tabletop with flat top plane at z = 0.42 m, curved apron skirt, and four
    gently splayed, tapered rounded legs."""
    clear_scene()
    mats = [
        make_mat('table_orange', '#E48322'),   # 0: warm molded golden-orange plastic
        make_mat('table_shade', '#C66B14'),    # 1: subtle inner apron shadow
    ]
    bm = bmesh.new()

    # Smooth lofted superellipse tabletop & curved apron skirt (z = 0.338 .. 0.420)
    sides = 32
    top_stations = [
        (0.296, 0.226, 0.338, 0.52),
        (0.312, 0.242, 0.344, 0.50),
        (0.326, 0.256, 0.382, 0.48),
        (0.336, 0.266, 0.404, 0.48),
        (0.332, 0.262, 0.416, 0.50),
        (0.318, 0.248, 0.420, 0.52),
    ]
    rings = []
    for rx, ry, z, ep in top_stations:
        ring = []
        for s in range(sides):
            ang = 2.0 * math.pi * s / sides
            ca, sa = math.cos(ang), math.sin(ang)
            x = math.copysign(abs(ca) ** ep, ca) * rx
            y = math.copysign(abs(sa) ** ep, sa) * ry
            ring.append(bm.verts.new(Vector((x, y, z))))
        rings.append(ring)

    bot_c = bm.verts.new(Vector((0.0, 0.0, 0.346)))
    top_c = bm.verts.new(Vector((0.0, 0.0, 0.420)))
    for s in range(sides):
        sn = (s + 1) % sides
        bm.faces.new((bot_c, rings[0][sn], rings[0][s])).material_index = 1
        bm.faces.new((top_c, rings[-1][s], rings[-1][sn])).material_index = 0
    for i in range(len(top_stations) - 1):
        r0, r1 = rings[i], rings[i + 1]
        for s in range(sides):
            sn = (s + 1) % sides
            bm.faces.new((r0[s], r0[sn], r1[sn], r1[s])).material_index = 0

    # Four gently splayed, tapered molded legs reaching z = 0.000
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            leg_pts = [
                Vector((sx * 0.248, sy * 0.180, 0.365)),
                Vector((sx * 0.264, sy * 0.194, 0.270)),
                Vector((sx * 0.284, sy * 0.210, 0.120)),
                Vector((sx * 0.296, sy * 0.220, 0.012)),
                Vector((sx * 0.296, sy * 0.220, 0.000)),
            ]
            leg_rad = [0.032, 0.026, 0.021, 0.019, 0.016]
            sweep_tube(bm, leg_pts, leg_rad, sides=14, mat_idx=0)

    finish_and_export('rumpus_table', bm, mats)


# ---------- 5. Floor-Standing Spring-Pole Reflex Punching Speed-Ball ----------
def build_reflex_bag() -> None:
    """Floor-standing spring-pole reflex punching speed-ball (z = 0..0.78 m):
    - Heavy weighted floor disc base (z = 0.000..0.036, r = 0.148)
    - Separate upper spring + steel stem + crimson pear speed-ball island (z = 0.044..0.780) so a room spec
      can either swing the whole prop or split `moving reflex ball` above z = 0.040 with `"swings": "up"`!"""
    clear_scene()
    mats = [
        make_mat('base_iron', '#363A42'),     # 0: weighted floor disc & leather seam collar
        make_mat('spring_steel', '#565E68'),  # 1: coiled base spring
        make_mat('pole_dark', '#282E38'),     # 2: slender steel reflex stem
        make_mat('ball_red', '#CE3026'),      # 3: plump crimson-red pear punching ball
    ]
    bm = bmesh.new()

    # 1. Weighted floor disc base (z = 0.000 .. 0.036)
    lathe_z(bm, [
        (0.000, 0.000),
        (0.146, 0.000),
        (0.150, 0.008),
        (0.138, 0.028),
        (0.042, 0.036),
        (0.000, 0.036),
    ], Vector((0, 0, 0)), sides=24, mat_idx=0)

    # 2. Separate upper spring + rod + pear speed-ball assembly (z = 0.044 .. 0.780, clean 8 mm gap!)
    spring_pts = [Vector((0.0, 0.0, 0.044))]
    spring_rad = [0.0055]
    turns = 4.5
    steps = 36
    for k in range(steps + 1):
        u = k / steps
        ang = 2.0 * math.pi * turns * u
        rr = 0.020 * math.sin(math.pi * min(1.0, max(0.15, u)))
        spring_pts.append(Vector((math.cos(ang) * rr, math.sin(ang) * rr, 0.048 + 0.092 * u)))
        spring_rad.append(0.0055)
    spring_pts.append(Vector((0.0, 0.0, 0.146)))
    spring_rad.append(0.0065)
    sweep_tube(bm, spring_pts, spring_rad, sides=8, mat_idx=1)

    # Slender steel pole welded into top of spring (overlapping slightly so upper assembly is 1 connected piece!)
    sweep_tube(bm, [Vector((0.0, 0.0, 0.140)), Vector((0.0, 0.0, 0.548))], [0.0095, 0.0090], sides=12, mat_idx=2)

    # Plump pear-shaped crimson speed-ball (z = 0.540 .. 0.780)
    ball_faces = lathe_z(bm, [
        (0.000, 0.540),
        (0.022, 0.540),
        (0.026, 0.556),
        (0.052, 0.585),
        (0.086, 0.625),
        (0.098, 0.668),
        (0.092, 0.712),
        (0.068, 0.750),
        (0.034, 0.772),
        (0.000, 0.780),
    ], Vector((0, 0, 0)), sides=24, mat_idx=3)
    for f in ball_faces:
        if f.calc_center_median().z < 0.560:
            f.material_index = 0

    finish_and_export('reflex_bag', bm, mats)


# ---------- 6. Bubblegum-Pink Rumpus Room Floor / Desk Telephone ----------
def build_toy_phone() -> None:
    """Bubblegum-pink retro tabletop/floor telephone facing -X (compatible with behaviours/phone.gd!):
    - Rounded trapezoid pink base housing (z = 0.000..0.106) with chrome cradle prongs
    - Separate sloped mint-grey `phone keypad` panel island on the -X face
    - Separate sculpted pink bone-shaped `moving phone handset` island resting in the cradle (z = 0.098..0.148)."""
    clear_scene()
    mats = [
        make_mat('phone_pink', '#DF86B8'),    # 0: classic rumpus bubblegum-pink shell & handset
        make_mat('dial_mint', '#94B4A8'),     # 1: sloped mint-grey dial/keypad faceplate
        make_mat('cradle_chrome', '#CED6DC'), # 2: cradle plungers
        make_mat('feet_dark', '#2A262C'),     # 3: rubber feet & handset earpiece caps
    ]
    bm = bmesh.new()

    # 1. Contoured pink trapezoid telephone base facing -X (x = -0.102..+0.098, y = -0.105..+0.105, z = 0.004..0.102)
    base_stations = [
        (-0.100, 0.096, 0.104, 0.004, 0.52),
        (-0.102, 0.098, 0.106, 0.022, 0.52),
        (-0.082, 0.092, 0.096, 0.058, 0.56),
        ( 0.005, 0.084, 0.086, 0.094, 0.62),
        ( 0.020, 0.072, 0.078, 0.102, 0.66),
    ]
    bsides = 24
    brings = []
    for x0, x1, ry, z, ep in base_stations:
        xc, rx = (x0 + x1) * 0.5, (x1 - x0) * 0.5
        ring = []
        for s in range(bsides):
            ang = 2.0 * math.pi * s / bsides
            ca, sa = math.cos(ang), math.sin(ang)
            px = xc + math.copysign(abs(ca) ** ep, ca) * rx
            py = math.copysign(abs(sa) ** ep, sa) * ry
            ring.append(bm.verts.new(Vector((px, py, z))))
        brings.append(ring)
    bc_bot = bm.verts.new(Vector((0.0, 0.0, 0.004)))
    bc_top = bm.verts.new(Vector((0.046, 0.0, 0.102)))
    for s in range(bsides):
        sn = (s + 1) % bsides
        bm.faces.new((bc_bot, brings[0][sn], brings[0][s])).material_index = 0
        bm.faces.new((bc_top, brings[-1][s], brings[-1][sn])).material_index = 0
    for i in range(len(base_stations) - 1):
        r0, r1 = brings[i], brings[i + 1]
        for s in range(bsides):
            sn = (s + 1) % bsides
            bm.faces.new((r0[s], r0[sn], r1[sn], r1[s])).material_index = 0

    for fx in (-0.072, 0.068):
        for fy in (-0.074, 0.074):
            lathe_z(bm, [(0.0, 0.0), (0.012, 0.0), (0.013, 0.006), (0.0, 0.006)], Vector((fx, fy, 0.0)), sides=10, mat_idx=3)
    for py in (-0.048, 0.048):
        lathe_z(bm, [(0.0, 0.098), (0.007, 0.098), (0.006, 0.110), (0.0, 0.110)], Vector((0.046, py, 0.0)), sides=10, mat_idx=2)

    # Follow the housing's actual slope. The old, steeper plate buried the bottom keys in the shell.
    x0, _, _, z0, _ = base_stations[2]
    x1, _, _, z1, _ = base_stations[3]
    kp_corners = [(x0, -0.044, z0), (x0, 0.044, z0), (x1, 0.044, z1), (x1, -0.044, z1)]
    n_kp = Vector((z0 - z1, 0.0, x1 - x0)).normalized()
    bot_kp = [bm.verts.new(Vector(p) - n_kp * 0.005) for p in kp_corners]
    top_kp = [bm.verts.new(Vector(p) + n_kp * 0.004) for p in kp_corners]
    bm.faces.new((bot_kp[0], bot_kp[3], bot_kp[2], bot_kp[1])).material_index = 1
    bm.faces.new((top_kp[0], top_kp[1], top_kp[2], top_kp[3])).material_index = 1
    for k in range(4):
        kn = (k + 1) % 4
        bm.faces.new((bot_kp[k], bot_kp[kn], top_kp[kn], top_kp[k])).material_index = 1

    # 3. Separate sculpted pink `moving phone handset` island resting in the cradle (z >= 0.114, clean gap!)
    hs_pts = [
        Vector((0.046, -0.106, 0.106)),
        Vector((0.046, -0.098, 0.120)),
        Vector((0.046, -0.068, 0.136)),
        Vector((0.046,  0.000, 0.140)),
        Vector((0.046,  0.068, 0.136)),
        Vector((0.046,  0.098, 0.120)),
        Vector((0.046,  0.106, 0.106)),
    ]
    hs_rad = [0.026, 0.028, 0.017, 0.015, 0.017, 0.028, 0.026]
    hs_faces = sweep_tube(bm, hs_pts, hs_rad, sides=14, mat_idx=0, ref_normal=Vector((1, 0, 0)))
    for f in hs_faces:
        c = f.calc_center_median()
        if c.z < 0.109 and abs(c.y) > 0.088:
            f.material_index = 3

    finish_and_export('toy_phone', bm, mats)


# ---------- 7. Crimson Pop-Top Aluminum Soda / Beverage Can ----------
def build_soda_can() -> None:
    """Classic 355 ml crimson-red & white-striped aluminum beverage can (z = 0..0.122 m, diameter = 0.066 m)
    with concave brushed-aluminum base, necked-in top rim, scored drink opening, and sculpted 3D pull-tab."""
    clear_scene()
    mats = [
        make_mat('can_red', '#C93428'),      # 0: classic crimson-red can body
        make_mat('can_white', '#F5F2E8'),    # 1: crisp white top & bottom label stripes
        make_mat('can_silver', '#CED6DC'),   # 2: brushed aluminum rims, lid & pull-tab
        make_mat('can_score', '#4E545C'),    # 3: scored drink aperture outline & rivet shadow
    ]
    bm = bmesh.new()

    can_prof = [
        (0.000, 0.005),
        (0.024, 0.000),
        (0.026, 0.000),
        (0.032, 0.008),
        (0.033, 0.014),
        (0.033, 0.022),
        (0.033, 0.098),
        (0.033, 0.106),
        (0.029, 0.117),
        (0.028, 0.122),
        (0.026, 0.122),
        (0.025, 0.118),
        (0.000, 0.118),
    ]
    faces = lathe_z(bm, can_prof, Vector((0, 0, 0)), sides=24, mat_idx=0)
    for f in faces:
        c = f.calc_center_median()
        if c.z < 0.011 or c.z > 0.111:
            f.material_index = 2
        elif c.z < 0.020 or c.z > 0.100:
            f.material_index = 1
        else:
            f.material_index = 0

    # Scored teardrop drink opening pad + 3D aluminum pull-ring tab on top lid (z = 0.118..0.1215)
    lathe_z(bm, [(0.0, 0.1180), (0.009, 0.1180), (0.009, 0.1188), (0.0, 0.1188)],
            Vector((0.010, 0.0, 0.0)), sides=14, mat_idx=3)
    tab_pts = []
    tab_rad = []
    for k in range(13):
        ang = 2.0 * math.pi * k / 12.0
        tx = -0.006 + math.cos(ang) * 0.0075
        ty = math.sin(ang) * 0.0055
        tab_pts.append(Vector((tx, ty, 0.1202)))
        tab_rad.append(0.0014)
    sweep_tube(bm, tab_pts, tab_rad, sides=8, mat_idx=2, ref_normal=Vector((0, 0, 1)))
    lathe_z(bm, [(0.0, 0.118), (0.003, 0.118), (0.003, 0.1215), (0.0, 0.1215)], Vector((0.001, 0.0, 0.0)), sides=10, mat_idx=3)

    finish_and_export('soda_can', bm, mats)


# ---------- 8. Round Cream-Tan Wall / Ceiling Smoke Detector ----------
def build_smoke_detector() -> None:
    """Round cream-tan smoke alarm (diameter 0.136 m, thickness 0.036 m, facing +X for wall mount or flat):
    built facing +X (x = 0.000..0.036, y/z radius 0.068) so `flush` places its back flat against any wall!"""
    clear_scene()
    mats = [
        make_mat('alarm_cream', '#C8C2AC'),  # 0: warm cream-tan plastic housing
        make_mat('alarm_slot', '#3A3632'),   # 1: dark radial sensor chamber vent slots
        make_mat('alarm_btn', '#E4DFCC'),    # 2: raised test button
        make_mat('alarm_led', '#D93428'),    # 3: red indicator LED dot
    ]
    bm = bmesh.new()

    lathe_axis(bm, [
        (0.000, 0.000),
        (0.000, 0.068),
        (0.012, 0.068),
        (0.026, 0.062),
        (0.033, 0.048),
        (0.036, 0.020),
        (0.036, 0.000),
    ], Vector((0.0, 0.0, 0.068)), Vector((1, 0, 0)), sides=24, mat_idx=0)

    # 8 radial dark vent louver slots around the front face + test button + red LED jewel
    for k in range(8):
        ang = 2.0 * math.pi * k / 8.0
        if abs(ang - 1.57) < 0.45:
            continue
        p0 = Vector((0.0335, math.cos(ang) * 0.024, 0.068 + math.sin(ang) * 0.024))
        p1 = Vector((0.0310, math.cos(ang) * 0.046, 0.068 + math.sin(ang) * 0.046))
        sweep_tube(bm, [p0, p1], [0.0032, 0.0032], sides=6, mat_idx=1, ref_normal=Vector((1, 0, 0)))

    lathe_axis(bm, [(0.0, 0.0), (0.0, 0.0075), (0.004, 0.0070), (0.004, 0.0)],
               Vector((0.0345, 0.0, 0.092)), Vector((1, 0, 0)), sides=12, mat_idx=2)
    lathe_axis(bm, [(0.0, 0.0), (0.0, 0.0032), (0.003, 0.0028), (0.003, 0.0)],
               Vector((0.0348, -0.016, 0.056)), Vector((1, 0, 0)), sides=10, mat_idx=3)

    finish_and_export('smoke_detector', bm, mats)


# ---------- 9. Wide Rectangular Louvered HVAC Wall Return Register ----------
def build_wall_register() -> None:
    """Wide pale-grey slatted rectangular HVAC return-air wall register (depth 0.022 along X, width 0.58
    along Y, height 0.20 along Z, facing +X so `flush` mounts its back flat against any wall)."""
    clear_scene()
    mats = [
        make_mat('grille_grey', '#C6C4CE'),   # 0: painted pale-grey steel register frame & louvers
        make_mat('duct_dark', '#26242A'),     # 1: recessed dark return duct backing
        make_mat('screw_metal', '#8E929A'),   # 2: mounting screw heads & damper wheel
    ]
    bm = bmesh.new()

    # Beveled outer frame + recessed dark duct box (x = 0.000..0.020, y = -0.29..+0.29, z = 0.00..0.20)
    add_box(bm, (0.000, -0.290, 0.000), (0.012, 0.290, 0.200), 0)
    add_box(bm, (0.012, -0.290, 0.000), (0.020, 0.290, 0.022), 0)
    add_box(bm, (0.012, -0.290, 0.178), (0.020, 0.290, 0.200), 0)
    add_box(bm, (0.012, -0.290, 0.022), (0.020, -0.262, 0.178), 0)
    add_box(bm, (0.012,  0.262, 0.022), (0.020,  0.290, 0.178), 0)
    add_box(bm, (0.011, -0.262, 0.022), (0.014,  0.262, 0.178), 1)

    # 14 angled vertical louver slats across the grille window
    n_slats = 14
    for i in range(n_slats):
        yc = -0.238 + 0.476 * (i / (n_slats - 1))
        slat = add_box(bm, (0.014, yc - 0.008, 0.024), (0.021, yc + 0.008, 0.176), 0)
        for v in slat:
            if v.co.x > 0.017:
                v.co.y += 0.004

    for sy in (-0.276, 0.276):
        lathe_axis(bm, [(0.0, 0.0), (0.0, 0.0045), (0.0025, 0.0040), (0.0025, 0.0)],
                   Vector((0.020, sy, 0.100)), Vector((1, 0, 0)), sides=10, mat_idx=2)

    finish_and_export('wall_register', bm, mats)


if __name__ == '__main__':
    build_beanbag_chair()
    build_clown_bop_bag()
    build_portable_tv()
    build_rumpus_table()
    build_reflex_bag()
    build_toy_phone()
    build_soda_can()
    build_smoke_detector()
    build_wall_register()
