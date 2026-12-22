"""Builds clean-room CC0-1.0 procedural 3D house fixtures & furniture models in models/*.glb.

Run:
    blender -b --python tools/blender/make_cleanroom_models.py
"""
import math
import os
import bmesh
import bpy

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
MODELS_DIR = os.path.join(ROOT, "models")


def srgb_to_linear(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_mat(name: str, hx: str):
    hx = hx.lstrip("#")
    rgb = [srgb_to_linear(int(hx[i:i + 2], 16) / 255.0) for i in (0, 2, 4)]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (rgb[0], rgb[1], rgb[2], 1.0)
    bsdf.inputs["Roughness"].default_value = 0.9
    return m


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def export_glb(filename: str):
    for o in list(bpy.data.objects):
        if o.type == "MESH":
            bpy.ops.object.select_all(action="DESELECT")
            o.select_set(True)
            bpy.context.view_layer.objects.active = o
            tmod = o.modifiers.new("tri", "TRIANGULATE")
            bpy.ops.object.modifier_apply(modifier=tmod.name)
    path = os.path.join(MODELS_DIR, filename)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True)
    tris = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH")
    print(f"Exported {filename}: {tris} tris ({os.path.getsize(path)} bytes)")


def add_box(name: str, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, mat=None, bevel: float = 0.0, segs: int = 1):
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
    if mat:
        me.materials.append(mat)
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    if bevel > 0.0:
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        mod = obj.modifiers.new("bev", "BEVEL")
        mod.width = bevel
        mod.segments = segs
        bpy.ops.object.modifier_apply(modifier=mod.name)
    return obj


def add_cyl(name: str, r0: float, r1: float, depth: float, loc=(0.0, 0.0, 0.0), rot=(0.0, 0.0, 0.0), segs: int = 16, mat=None, scale=(1.0, 1.0, 1.0)):
    bpy.ops.mesh.primitive_cone_add(vertices=segs, radius1=r0, radius2=r1, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    if scale != (1.0, 1.0, 1.0):
        obj.scale = scale
        bpy.ops.object.transform_apply(scale=True)
    if mat:
        obj.data.materials.append(mat)
    bpy.ops.object.shade_smooth()
    return obj


def build_wall_box():
    """Clean beveled rectangular mounting block / rail / chime housing."""
    reset_scene()
    add_box("wall_box", -0.5, 0.5, -0.5, 0.5, 0.0, 1.0, bevel=0.02, segs=1)
    export_glb("wall_box.glb")


def build_wood_pole():
    """Clean cylindrical dowel / handle / mounting rose."""
    reset_scene()
    add_cyl("wood_pole", 0.5, 0.5, 1.0, loc=(0.0, 0.0, 0.5), segs=14)
    export_glb("wood_pole.glb")


def build_round_plate():
    """Beveled circular wall mounting disc along X (for gym wheel plate)."""
    reset_scene()
    add_cyl("round_plate", 0.08, 0.085, 0.012, loc=(0.006, 0.0, 0.08), rot=(0.0, math.pi * 0.5, 0.0), segs=18, mat=hex_mat("brass", "#D9B44A"))
    export_glb("round_plate.glb")


def build_light_switch():
    """Ivory wall toggle switch plate (faces +Y at rot=0; X=0.074, Y=0.017, Z=0.115)."""
    reset_scene()
    ivory = hex_mat("plate", "#F4EFE0")
    toggle = hex_mat("toggle", "#E5DEC9")
    screw = hex_mat("screw", "#8A8275")
    add_box("switch_plate", -0.037, 0.037, 0.0, 0.006, 0.0, 0.115, mat=ivory, bevel=0.0018, segs=1)
    # Toggle lever anchored inside plate at (0, 0.005, 0.0575), angled +20 deg upward
    lever = add_box("switch_lever", -0.0045, 0.0045, -0.002, 0.011, -0.0045, 0.0045, mat=toggle, bevel=0.0012, segs=1)
    lever.rotation_euler = (math.radians(20.0), 0.0, 0.0)
    lever.location = (0.0, 0.005, 0.0575)
    bpy.ops.object.select_all(action="DESELECT")
    lever.select_set(True)
    bpy.context.view_layer.objects.active = lever
    bpy.ops.object.transform_apply(location=True, rotation=True)
    for sz in (0.022, 0.093):
        add_cyl(f"screw_{sz:.2f}", 0.003, 0.003, 0.002, loc=(0.0, 0.0065, sz), rot=(math.pi * 0.5, 0.0, 0.0), segs=8, mat=screw)
    export_glb("light_switch.glb")


def build_wall_outlet():
    """Ivory duplex electrical wall outlet (faces -X/+X symmetrically for east/west flush; X=0.020, Y=0.074, Z=0.115)."""
    reset_scene()
    ivory = hex_mat("plate", "#F4EFE0")
    socket = hex_mat("socket", "#CFC8B4")
    slot = hex_mat("slot", "#2E2A2C")
    add_box("outlet_plate", -0.008, 0.008, -0.037, 0.037, 0.0, 0.115, mat=ivory, bevel=0.002, segs=1)
    for zc in (0.034, 0.081):
        for sx in (-1.0, 1.0):
            add_cyl(f"face_{zc}_{sx}", 0.015, 0.015, 0.004, loc=(sx * 0.008, 0.0, zc), rot=(0.0, math.pi * 0.5, 0.0), segs=12, mat=socket)
            for dy in (-0.0055, 0.0055):
                add_box(f"prong_{zc}_{sx}_{dy}", sx * 0.0085 if sx > 0 else -0.011, sx * 0.011 if sx > 0 else -0.0085,
                        dy - 0.0012, dy + 0.0012, zc + 0.001, zc + 0.009, mat=slot)
            add_cyl(f"gnd_{zc}_{sx}", 0.0024, 0.0024, 0.003, loc=(sx * 0.0098, 0.0, zc - 0.006), rot=(0.0, math.pi * 0.5, 0.0), segs=8, mat=slot)
    export_glb("wall_outlet.glb")


def build_ceiling_dome():
    """Flush-mount frosted glass ceiling light fixture (surface 0 = warm glass so lamp.gd glows cleanly)."""
    reset_scene()
    glass = hex_mat("glass", "#F4EFE2")
    brass = hex_mat("brass", "#C9A43A")
    # Build dome as primary object so surface 0 is warm frosted glass
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=10, radius=0.185, location=(0.0, 0.0, 0.135))
    dome = bpy.context.active_object
    dome.name = "dome_glass"
    # Keep lower hemisphere (z <= 0.135)
    bpy.ops.object.mode_set(mode="EDIT")
    bm = bmesh.from_edit_mesh(dome.data)
    to_del = [v for v in bm.verts if v.co.z > 0.136]
    bmesh.ops.delete(bm, geom=to_del, context="VERTS")
    bmesh.update_edit_mesh(dome.data)
    bpy.ops.object.mode_set(mode="OBJECT")
    dome.scale = (1.0, 1.0, 0.58)
    bpy.ops.object.transform_apply(scale=True)
    # Close top cap of glass
    bpy.ops.object.mode_set(mode="EDIT")
    bm = bmesh.from_edit_mesh(dome.data)
    boundary = [e for e in bm.edges if e.is_boundary]
    if boundary:
        bmesh.ops.contextual_create(bm, geom=boundary)
    bmesh.update_edit_mesh(dome.data)
    bpy.ops.object.mode_set(mode="OBJECT")
    dome.data.materials.append(glass)
    bpy.ops.object.shade_smooth()

    add_cyl("ceiling_collar", 0.20, 0.192, 0.022, loc=(0.0, 0.0, 0.133), segs=20, mat=brass)
    add_cyl("ceiling_finial", 0.018, 0.012, 0.022, loc=(0.0, 0.0, 0.018), segs=12, mat=brass)
    export_glb("ceiling_dome.glb")


def build_air_vent():
    """Louvered metal wall return air vent (width along Y=0.30, depth along X=0.026, height along Z=0.10 at rot=0)."""
    reset_scene()
    frame_m = hex_mat("vent_frame", "#C8CFD4")
    slat_m = hex_mat("vent_slat", "#586068")
    screw_m = hex_mat("vent_screw", "#3A4046")
    add_box("vent_plate", -0.013, 0.013, -0.15, 0.15, 0.0, 0.10, mat=frame_m, bevel=0.003, segs=1)
    for i in range(5):
        zc = 0.018 + i * 0.016
        add_box(f"slat_a_{i}", 0.011, 0.015, -0.128, 0.128, zc - 0.003, zc + 0.003, mat=slat_m)
        add_box(f"slat_b_{i}", -0.015, -0.011, -0.128, 0.128, zc - 0.003, zc + 0.003, mat=slat_m)
    for dy in (-0.138, 0.138):
        for sx in (-1.0, 1.0):
            add_cyl(f"vscrew_{dy}_{sx}", 0.004, 0.004, 0.004, loc=(sx * 0.0135, dy, 0.05), rot=(0.0, math.pi * 0.5, 0.0), segs=8, mat=screw_m)
    export_glb("air_vent.glb")


def build_hall_side_table():
    """Clean four-legged wooden hall side table with apron and lower stretcher shelf (0.36 x 0.32 x 0.74)."""
    reset_scene()
    wood = hex_mat("wood", "#B07A45")
    add_box("table_top", -0.18, 0.18, -0.16, 0.16, 0.705, 0.74, mat=wood, bevel=0.006, segs=1)
    add_box("table_apron", -0.155, 0.155, -0.135, 0.135, 0.62, 0.705, mat=wood, bevel=0.003, segs=1)
    add_box("table_shelf", -0.15, 0.15, -0.13, 0.13, 0.18, 0.205, mat=wood, bevel=0.003, segs=1)
    for sx in (-0.145, 0.145):
        for sy in (-0.125, 0.125):
            add_box(f"leg_{sx}_{sy}", sx - 0.018, sx + 0.018, sy - 0.018, sy + 0.018, 0.0, 0.71, mat=wood, bevel=0.003, segs=1)
    export_glb("hall_side_table.glb")


def build_toilet_bowl():
    """A toilet's porcelain body in one piece (0.37 x 0.47 x 0.39): the oval bowl, its hollow basin, and the
    base under it down to the floor. The front is -Y. The tank and the neck under it are the spec's boxes."""
    reset_scene()
    porcelain = hex_mat("porcelain", "#F4F1E6")
    bm = bmesh.new()
    segs = 28
    # Closed cross-section loop revolved around Z, the basin slightly forward (-Y) of the rim's middle:
    # the base's foot on the floor, in at the waist, out to the rim, then down the basin to its well.
    # A bowl on a separate pedestal read as two pots, one standing on the other.
    profile = [
        # (rx, ry, y_off, z) — from outer bottom center up outer wall, across rim, down inner bowl to inner bottom center
        (0.000, 0.000,  0.000, 0.000),
        (0.112, 0.150,  0.000, 0.000),
        (0.112, 0.150,  0.000, 0.012),
        (0.100, 0.134,  0.000, 0.035),
        (0.098, 0.130,  0.000, 0.120),
        (0.108, 0.142,  0.000, 0.170),
        (0.135, 0.175,  0.000, 0.215),
        (0.162, 0.210,  0.000, 0.280),
        (0.179, 0.229,  0.000, 0.345),
        (0.185, 0.235,  0.000, 0.382),
        (0.181, 0.231,  0.000, 0.390),
        (0.148, 0.190, -0.010, 0.390),
        (0.140, 0.180, -0.012, 0.355),
        (0.116, 0.150, -0.014, 0.300),
        (0.102, 0.132, -0.015, 0.265),
        (0.072, 0.092, -0.015, 0.215),
        (0.038, 0.046, -0.015, 0.182),
        (0.000, 0.000, -0.015, 0.178),
    ]
    BACK = 0.195   # below the bowl's widest part, the back (+Y) of the outer wall reaches this far: to the neck under the tank
    bot_outer = bm.verts.new((0.0, profile[0][2], profile[0][3]))
    bot_inner = bm.verts.new((0.0, profile[-1][2], profile[-1][3]))
    rings = []
    for n, (rx, ry, y_off, z) in enumerate(profile[1:-1]):
        outer = n < 10
        back = ry + (max(ry, BACK) - ry) * min(max((0.27 - z) / 0.08, 0.0), 1.0) if outer else ry
        ring = []
        for i in range(segs):
            a = 2.0 * math.pi * i / segs
            ring.append(bm.verts.new((math.cos(a) * rx, math.sin(a) * (back if math.sin(a) > 0 else ry) + y_off, z)))
        rings.append(ring)
    for i in range(segs):
        j = (i + 1) % segs
        bm.faces.new((bot_outer, rings[0][j], rings[0][i]))
        for r in range(len(rings) - 1):
            bm.faces.new((rings[r][i], rings[r][j], rings[r + 1][j], rings[r + 1][i]))
        bm.faces.new((rings[-1][i], rings[-1][j], bot_inner))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("toilet_bowl")
    bm.to_mesh(me)
    bm.free()
    bowl = bpy.data.objects.new("toilet_bowl", me)
    bpy.context.collection.objects.link(bowl)
    bpy.context.view_layer.objects.active = bowl
    bowl.select_set(True)
    bowl.data.materials.append(porcelain)
    bpy.ops.object.shade_smooth()
    me.set_sharp_from_angle(angle=math.radians(42.0))
    export_glb("toilet_bowl.glb")


def build_sink_pedestal():
    """Flared porcelain bathroom sink pedestal column (0.17 x 0.17 x 0.71)."""
    reset_scene()
    porcelain = hex_mat("porcelain", "#F4F1E6")
    add_cyl("pedestal_foot", 0.085, 0.072, 0.08, loc=(0.0, 0.0, 0.04), segs=18, mat=porcelain)
    add_cyl("pedestal_shaft", 0.072, 0.066, 0.51, loc=(0.0, 0.0, 0.335), segs=18, mat=porcelain)
    add_cyl("pedestal_capital", 0.066, 0.085, 0.12, loc=(0.0, 0.0, 0.65), segs=18, mat=porcelain)
    export_glb("sink_pedestal.glb")


def build_tp_holder():
    """Wall-mounted toilet-paper bracket + loose inner roll island for half-bath/spec.json split."""
    reset_scene()
    chrome = hex_mat("chrome", "#C9D1D6")
    paper = hex_mat("paper", "#F4F1E6")
    # At rot=90 flush west in half-bath: local X [-0.0625..0.0625] -> world Y [1.0175..1.1425],
    # local Y [-0.06..0.06] -> world X [0.0..0.12] (-Y is outward into room, +Y is against wall!),
    # local Z [0..0.212] -> world Z [0.557..0.769].
    # Keep wall plate near +Y (y in [0.048..0.060] -> world x in [0.000..0.012]) and side arms at |X| >= 0.0595
    # so the split box [[-0.01, 1.0215, 0.618], [0.13, 1.1385, 0.742]] captures ONLY the paper roll!
    add_box("tp_backplate", -0.0615, 0.0615, 0.052, 0.060, 0.0, 0.212, mat=chrome, bevel=0.002, segs=1)
    for sx in (-1.0, 1.0):
        x0 = -0.0625 if sx < 0 else 0.0592
        x1 = -0.0592 if sx < 0 else 0.0625
        add_box(f"tp_arm_{sx}", x0, x1, -0.045, 0.056, 0.108, 0.138, mat=chrome)
    # The axle ends inside both arms. Its end rings lie outside the split
    # box so only the paper spins when a hand unwinds it.
    add_cyl("tp_spindle", 0.008, 0.008, 0.122, loc=(0.0, -0.002, 0.123),
            rot=(0.0, math.pi * 0.5, 0.0), segs=12, mat=chrome)
    # Paper roll strictly inside |X| <= 0.054 (world Y 1.026..1.134) and Z in [0.070..0.176] (world Z 0.627..0.733)
    add_cyl("tp_roll", 0.052, 0.052, 0.106, loc=(0.0, -0.002, 0.123), rot=(0.0, math.pi * 0.5, 0.0), segs=20, mat=paper)
    export_glb("tp_holder.glb")


def build_floor_lamp():
    """Gooseneck arch floor lamp with separate pleated bell shade island (fits gym/spec.json split at rot=180)."""
    reset_scene()
    iron = hex_mat("iron", "#2B2830")
    shade_m = hex_mat("shade", "#F5E6B8")
    # Symmetric outer bounds X:[-0.39, 0.39], Y:[-0.32, 0.32], Z:[0.0, 1.60] so center is (0, 0):
    # At rot=180 around (0.45, 0.55):
    #   stem at (+0.194, -0.122) -> world (0.256, 0.672) (right through lamp switch [0.236..0.276, 0.652..0.692]!)
    #   shade at (-0.195, +0.125) -> world (0.645, 0.425) (right inside split box [[0.44, 0.22, 1.05], [0.85, 0.63, 1.36]]!)
    sx, sy = 0.194, -0.122
    hx, hy = -0.195, 0.125
    add_cyl("lamp_base", 0.195, 0.18, 0.036, loc=(sx, sy, 0.018), segs=20, mat=iron)
    add_cyl("lamp_stem", 0.018, 0.016, 1.36, loc=(sx, sy, 0.71), segs=12, mat=iron)
    # Curved gooseneck arch from (sx, sy, 1.38) peaking at z=1.60 down to (hx, hy, 1.365)
    n_arch = 10
    pts = []
    for i in range(n_arch + 1):
        t = i / n_arch
        px = sx + (hx - sx) * t
        py = sy + (hy - sy) * t
        pz = 1.38 + math.sin(t * math.pi) * 0.22 - t * 0.012
        pts.append((px, py, pz))
    for i in range(n_arch):
        p0, p1 = pts[i], pts[i + 1]
        dx, dy, dz = p1[0] - p0[0], p1[1] - p0[1], p1[2] - p0[2]
        seg_len = math.sqrt(dx * dx + dy * dy + dz * dz)
        mx, my, mz = (p0[0] + p1[0]) * 0.5, (p0[1] + p1[1]) * 0.5, (p0[2] + p1[2]) * 0.5
        phi = math.atan2(dy, dx)
        theta = math.acos(max(-1.0, min(1.0, dz / max(seg_len, 1e-6))))
        seg = add_cyl(f"arch_{i}", 0.015, 0.015, seg_len + 0.008, loc=(mx, my, mz), segs=10, mat=iron)
        seg.rotation_euler = (0.0, theta, phi)
        bpy.ops.object.select_all(action="DESELECT")
        seg.select_set(True)
        bpy.context.view_layer.objects.active = seg
        bpy.ops.object.transform_apply(rotation=True)

    add_cyl("arch_socket", 0.024, 0.020, 0.034, loc=(hx, hy, 1.358), segs=12, mat=iron)
    # Disconnected pleated bell shade island strictly inside Z:[1.08..1.341] around (hx, hy), touching socket within 1 mm
    # Looking up from a chair, the underside is open. The lampholder
    # reaches down from the arch to the room's separately lit bulb.
    shade = add_cyl("lamp_shade_island", 0.195, 0.11, 0.25, loc=(hx, hy, 1.216), segs=16, mat=shade_m)
    bm = bmesh.new()
    bm.from_mesh(shade.data)
    bottom = min(bm.faces, key=lambda f: f.calc_center_median().z)
    bm.faces.remove(bottom)
    bm.to_mesh(shade.data)
    bm.free()
    shell = shade.modifiers.new("Shade lining", "SOLIDIFY")
    shell.thickness = 0.003
    bpy.ops.object.modifier_apply(modifier=shell.name)
    add_cyl("lamp_holder", .017, .014, .19, loc=(hx, hy, 1.251), segs=14, mat=iron)
    export_glb("floor_lamp.glb")


def build_window_curtains():
    """Framed double-sash window + curtain rod + two separate yellow curtain islands (2.50 x 0.14 x 1.68)."""
    reset_scene()
    wood = hex_mat("frame_wood", "#B88456")
    rod_m = hex_mat("rod_brass", "#8A6236")
    drape = hex_mat("curtain_yellow", "#F2C94C")
    # Outer bounds X:[-1.25, 1.25], Y:[-0.07, 0.07], Z:[0.0, 1.68]
    # Window opening centered in X:[-0.85, 0.85], Z:[0.12, 1.52]
    add_box("win_sill", -0.96, 0.96, -0.05, 0.07, 0.04, 0.12, mat=wood, bevel=0.005, segs=1)
    add_box("win_head", -0.94, 0.94, -0.03, 0.07, 1.52, 1.59, mat=wood, bevel=0.004, segs=1)
    add_box("win_left", -0.93, -0.84, -0.03, 0.07, 0.12, 1.52, mat=wood)
    add_box("win_right", 0.84, 0.93, -0.03, 0.07, 0.12, 1.52, mat=wood)
    add_box("win_mullion_v", -0.025, 0.025, -0.015, 0.055, 0.12, 1.52, mat=wood)
    add_box("win_mullion_h", -0.84, 0.84, -0.015, 0.055, 0.80, 0.84, mat=wood)

    # Curtain rod near top Z=1.645 (above split box top 2.37 - 0.68 = 1.69? Wait: split box top is 2.37 -> local Z=1.69,
    # and split uses "pieces": true! Because "pieces": true only takes connected islands WHOSE BOUNDING BOX / CENTROID
    # is inside the split box, spanning rod from X=-1.25..+1.25 keeps the rod connected across the whole 2.5m width so
    # it NEVER splits into either curtain!)
    add_cyl("curtain_rod", 0.014, 0.014, 2.42, loc=(0.0, -0.035, 1.635), rot=(0.0, math.pi * 0.5, 0.0), segs=12, mat=rod_m)
    for sx in (-1.225, 1.225):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=0.025, location=(sx, -0.035, 1.635))
        fin = bpy.context.active_object
        fin.data.materials.append(rod_m)
        bpy.ops.object.shade_smooth()
    for sx in (-0.92, 0.92):
        add_box(f"rod_bracket_{sx}", sx - 0.015, sx + 0.015, -0.04, 0.07, 1.62, 1.65, mat=rod_m)

    # Two separate pleated yellow curtain islands strictly inside split boxes:
    # West split box in rumpus-room: X:[1.03..1.48] -> local X:[-1.17..-0.72], Y:[4.22..4.32] -> local Y:[-0.065..-0.015], Z:[0.67..2.37] -> local Z:[0.02..1.62]
    # East split box in rumpus-room: X:[2.92..3.39] -> local X:[+0.72..+1.19]
    for side_name, x_lo, x_hi in [("curtain_west_island", -1.13, -0.75), ("curtain_east_island", 0.75, 1.13)]:
        bm = bmesh.new()
        n_pleats = 8
        n_rows = 8
        grid = []
        for r in range(n_rows + 1):
            z = 0.02 + (1.60 * r / n_rows)
            row_vs = []
            for c in range(n_pleats + 1):
                x = x_lo + (x_hi - x_lo) * (c / n_pleats)
                pleat = math.sin(c * math.pi) * 0.012 if c % 2 == 1 else (-0.012 if c % 2 == 0 else 0.0)
                y_front = -0.052 + (0.010 if c % 2 == 0 else -0.010)
                row_vs.append((bm.verts.new((x, y_front, z)), bm.verts.new((x, y_front + 0.014, z))))
            grid.append(row_vs)
        for r in range(n_rows):
            for c in range(n_pleats):
                f00, b00 = grid[r][c]
                f01, b01 = grid[r][c + 1]
                f10, b10 = grid[r + 1][c]
                f11, b11 = grid[r + 1][c + 1]
                bm.faces.new([f00, f01, f11, f10])
                bm.faces.new([b10, b11, b01, b00])
        # Seal left, right, top, bottom rims so curtain is watertight
        for r in range(n_rows):
            f0, b0 = grid[r][0]
            f1, b1 = grid[r + 1][0]
            bm.faces.new([b0, f0, f1, b1])
            f0, b0 = grid[r][n_pleats]
            f1, b1 = grid[r + 1][n_pleats]
            bm.faces.new([f0, b0, b1, f1])
        for c in range(n_pleats):
            f0, b0 = grid[0][c]
            f1, b1 = grid[0][c + 1]
            bm.faces.new([b0, b1, f1, f0])
            f0, b0 = grid[n_rows][c]
            f1, b1 = grid[n_rows][c + 1]
            bm.faces.new([f0, f1, b1, b0])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new(side_name)
        bm.to_mesh(me)
        bm.free()
        me.materials.append(drape)
        c_obj = bpy.data.objects.new(side_name, me)
        bpy.context.scene.collection.objects.link(c_obj)
    export_glb("window_curtains.glb")


def main():
    os.makedirs(MODELS_DIR, exist_ok=True)
    build_wall_box()
    build_wood_pole()
    build_round_plate()
    build_light_switch()
    build_wall_outlet()
    build_ceiling_dome()
    build_air_vent()
    build_hall_side_table()
    build_toilet_bowl()
    build_sink_pedestal()
    build_tp_holder()
    build_floor_lamp()
    build_window_curtains()


if __name__ == "__main__":
    main()
