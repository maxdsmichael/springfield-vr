"""Generates smooth, curved cartoon hero GLB models into models/ (CC0, listed in models/models.json):
    - models/saxophone.glb   An alto saxophone (conical body and bow, flared bell with a rolled rim, curved neck,
                             ebonite mouthpiece with reed and ligature, key cups on their tone holes with arms,
                             rods and pearls, and a wire guard)
    - models/rubber_duck.glb Smooth sculpted cartoon rubber duck (plump body, upturned tail, wing reliefs,
                             contoured smiling orange bill and eyes)
    - models/mug.glb         Hollow ceramic mug with swept C-handle (Vessel-compatible)
    - models/bowl.glb        Hollow ceramic bowl with foot ring (Vessel-compatible)
    - models/tv_remote.glb   The TV room's chunky remote: a rounded, tapered body (its buttons are added in the app)

Run with:
    blender -b --python tools/blender/make_hero_models.py
    blender -b --python tools/blender/make_hero_models.py -- tv_remote     (just the ones named)
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.geometry import interpolate_bezier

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
               mat_idx: int = 0, ref_normal: Vector = Vector((1, 0, 0)), flat: list[float] | None = None) -> None:
    """Sweeps a smooth circular cross-section along `points` with per-point `radii`, with zero twisting.
    `flat` squashes each ring to that share of its radius, across `ref_normal` (a lever, a mouthpiece's beak)."""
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
        if flat:
            bino = bino * flat[i]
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
          sides: int = 20, mat_idx: int | list[int] = 0, scale_xy: tuple[float, float] = (1.0, 1.0),
          turn: Matrix | None = None) -> None:
    """Revolves an (r, z) profile around the Z axis through `center`, or around the Z axis of `turn`.
    A list of materials paints each band of the profile its own."""
    rings = []
    def put(v: Vector) -> bmesh.types.BMVert:
        return bm.verts.new(center + (turn @ v if turn else v))
    for r, z in profile:
        if r <= 1e-5:
            rings.append([put(Vector((0.0, 0.0, z)))])
        else:
            ring = []
            for s in range(sides):
                a = 2.0 * math.pi * s / sides
                ring.append(put(Vector((math.cos(a) * r * scale_xy[0], math.sin(a) * r * scale_xy[1], z))))
            rings.append(ring)
    paint = [mat_idx] * len(profile) if isinstance(mat_idx, int) else mat_idx
    for i in range(len(profile) - 1):
        r0, r1 = rings[i], rings[i + 1]
        if len(r0) == 1 and len(r1) > 1:
            for s in range(sides):
                sn = (s + 1) % sides
                f = bm.faces.new((r0[0], r1[s], r1[sn]))
                f.material_index = paint[i]
        elif len(r1) == 1 and len(r0) > 1:
            for s in range(sides):
                sn = (s + 1) % sides
                f = bm.faces.new((r0[s], r1[0], r0[sn]))
                f.material_index = paint[i]
        elif len(r0) > 1 and len(r1) > 1:
            for s in range(sides):
                sn = (s + 1) % sides
                f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
                f.material_index = paint[i]


# ---------- 1. Alto saxophone ----------
# Laid out from real altos: the bore widens all the way from the mouthpiece to the bell, the tone holes grow with
# it, and every cup has an arm to the rod it turns on. In Blender axes the mouthpiece points south, at the player,
# the bell rises on the north side, and both hands' stacks face east, the player's right.
#
# Keep the box (0.184 x 0.363 x 0.759 m) and keep the keys close to the tube. The rooms scale and centre the horn by
# its box, a hand closes on its convex hull, and behaviours/saxophone.gd holds its mouthpiece and bell as measured
# points. Three rules keep the ink clean (tools/blender/bake_ink.py). Nothing round turns 30 degrees or more between
# two faces, or it is shaded and inked as an edge: even a thin rod has 13 sides. Where one part runs into another,
# its open end is buried 4 mm or tapers to a point, because the lines are drawn 3 mm nearer the eye than they are.
# And corners of two parts keep more than 1 mm apart, or the ink welds them together.
def build_saxophone() -> None:
    clear_scene()
    BRASS, KEY, THROAT, EBONITE, PEARL = range(5)
    mats = [
        make_mat('brass', '#E8B83A'),       # body, neck and tone holes
        make_mat('dark_brass', '#C9952A'),  # keys, rods, rings and the rolled bell rim
        make_mat('throat', '#5A3A10'),      # deep in the bell
        make_mat('ebonite', '#1E1A1A'),     # mouthpiece and thumb rest
        make_mat('pearl', '#F4F1E6'),       # finger pearls, a roller, reed and cork
    ]
    bm = bmesh.new()
    up, east, north = Vector((0, 0, 1)), Vector((1, 0, 0)), Vector((0, 1, 0))

    def wall(z: float) -> float:   # the body's radius: a straight cone from the neck down to the bow
        return 0.0145 + (0.690 - z) * 0.0355

    def around(turn: float) -> Vector:   # `turn` degrees from the player's right, round towards the bell
        return Vector((math.cos(math.radians(turn)), math.sin(math.radians(turn)), 0.0))

    def spot(turn: float, z: float, proud: float = 0.0) -> Vector:   # on the body, or that far off it
        return around(turn) * (wall(z) + proud) + up * z

    def facing(out: Vector, along: Vector = up) -> Matrix:   # a frame with its height on `out`, its length on `along`
        out = out.normalized()
        along = (along - out * along.dot(out)).normalized()
        return Matrix((along, out.cross(along), out)).transposed()

    def wire(points: list, r: float = 0.0026, mat: int = KEY, capped: bool = False) -> None:
        sweep_tube(bm, points, [r] * len(points), 13, capped, capped, mat)

    def post(at: Vector, foot: float, axis: Vector = Vector()) -> None:   # holds a rod off the tube on `axis`
        out = Vector((at.x - axis.x, at.y - axis.y, 0.0))
        tall = out.length + 0.0034
        lathe(bm, [(0.0034, foot - 0.0045), (0.0034, tall), (0.0, tall + 0.0005)], axis + up * at.z, 13, KEY,
              turn=facing(out))

    def slab(at: Vector, out: Vector, along: Vector, half: float, wide: float, corner: float) -> None:
        """A finger's touch, a thin plate with round corners: `half` its length and `wide` half its width."""
        turn, rim = facing(out, along), []
        for k in range(20):
            q = k // 5   # a quarter turn in five points, then the straight to the next
            a = (q + (k % 5) / 4) * math.pi / 2
            p = ((half - corner) * (1, -1, -1, 1)[q] + math.cos(a) * corner,
                 (wide - corner) * (1, 1, -1, -1)[q] + math.sin(a) * corner)
            if not rim or math.dist(p, rim[-1]) > 1e-6 and math.dist(p, rim[0]) > 1e-6:
                rim.append(p)
        low, top = ([bm.verts.new(at + turn @ Vector((x * k, y * k, h))) for x, y in rim]
                    for k, h in ((1.0, 0.0), (0.94, 0.0024)))
        crown = bm.verts.new(at + turn @ Vector((0, 0, 0.0030)))
        bm.faces.new(low[::-1]).material_index = KEY
        for i in range(len(rim)):
            j = (i + 1) % len(rim)
            bm.faces.new((low[i], low[j], top[j], top[i])).material_index = KEY
            bm.faces.new((top[i], top[j], crown)).material_index = KEY

    def cup(foot: Vector, out: Vector, r: float, arm: list, sprung: bool = False, end: float = 0.0028) -> Vector:
        """A key cup on the tone hole at `foot`, or sprung open over it. Its `arm` tapers to nothing over the
        middle, and is `end` thick where it stops. Returns the crown of the cup."""
        turn, sides, h = facing(out), round(10 + r * 600), 0.0028   # bigger cups get more sides
        lathe(bm, [(r - 0.0018, -r), (r - 0.0018, h)], foot, 15, BRASS, turn=turn)
        if sprung:
            h += 0.0020
        top = h + 0.0031 + (r - 0.0026) * 0.10   # a round shoulder and a low dome
        lathe(bm, [(0.0, h), (r, h), (r - 0.0013, h + 0.0023), (r - 0.0026, h + 0.0031), (0.0, top)], foot, sides, KEY,
              turn=turn)
        crown = foot + out.normalized() * top
        sweep_tube(bm, [crown, *arm], [0.0004] + [0.0028] * (len(arm) - 1) + [end], 13, mat_idx=KEY)
        return crown

    def pearl(at: Vector, out: Vector, r: float) -> None:   # a disc of shell in its brass dish
        lathe(bm, [(r, -0.0026), (r, 0.0014), (0.0, 0.0022)], at, 18, [KEY, PEARL], turn=facing(out))

    # The body and the bow are one long cone. The bell is a second piece, with more sides, met under a ferrule. It
    # flares ever faster towards the rim, and leans away from the body.
    tube = [(0.0, 0.690, wall(0.690))]
    for k in range(21):
        a = math.pi * k / 20
        tube.append((0.052 - math.cos(a) * 0.052, 0.1155 - math.sin(a) * 0.060, 0.0350 + 0.0025 * k / 20))
    tube.append((0.104, 0.156, 0.0383))
    sweep_tube(bm, [Vector((0, y, z)) for y, z, _ in tube], [r for _, _, r in tube], 24, mat_idx=BRASS)

    def bell(depth: float) -> Vector:   # the middle of the bell, that far below the rim
        z = 0.452 - depth
        return Vector((0, 0.104 + 0.4024 * max(z - 0.280, 0.0) ** 2, z))
    depths = (0.296, 0.1396, 0.1023, 0.0798, 0.0638, 0.0515, 0.0414, 0.0326, 0.0247, 0.0174, 0.0102, 0.0032)   # even turns
    flare = [0.0881 - 0.02 * (d - 0.0032) - 0.0439 * (1 - math.exp((0.0032 - d) / 0.0418)) for d in depths]
    sweep_tube(bm, [bell(d) for d in depths], flare, 36, mat_idx=BRASS)
    # The rim is rolled outwards into a bead. Inside, the flare darkens into the throat.
    r, h = 0.0881, -0.0032
    rim = [(r, h)]
    for k in range(5):
        a = math.radians(14 + 28 * k)
        r, h = r + 0.00186 * math.cos(a), h + 0.00186 * math.sin(a)
        rim.append((r, h))
    rim += [(0.0720, -0.0140), (0.0555, -0.0460), (0.0300, -0.0850), (0.0, -0.1005)]
    lean = math.radians(8.0)
    lathe(bm, rim, bell(0.0), 36, [KEY] * 7 + [THROAT] * 2, turn=facing(Vector((0, math.sin(lean), math.cos(lean))), east))

    for y, z, r, half, sides in ((0.0, 0.151, wall(0.151), 0.0060, 24), (0.104, 0.157, 0.0383, 0.0060, 24),
                                 (0.0, 0.683, 0.0147, 0.0110, 20)):   # the ferrules on the bow, and the neck's socket
        lathe(bm, [(r - 0.0060, -half - 0.0010), (r + 0.0036, -half), (r + 0.0036, half), (r - 0.0060, half + 0.0010)],
              Vector((0, y, z)), sides, KEY)
    sole = [math.radians(a) for a in range(222, 319, 16)]   # a wear plate under the bow
    sweep_tube(bm, [Vector((0, 0.052 + math.cos(a) * 0.0878, 0.1155 + math.sin(a) * 0.0958)) for a in sole],
               [0.0060, 0.0122, 0.0140, 0.0140, 0.0140, 0.0122, 0.0060], 13, True, True, KEY, flat=[0.14] * 7)
    brace = Vector((0, 0.0446, 0.318))   # keeps the bell off the body
    lathe(bm, [(0.0092, -0.0030), (0.0130, -0.0030), (0.0130, 0.0030), (0.0092, 0.0030), (0.0092, -0.0030)], brace, 16, KEY,
          turn=facing(east))
    for end in (-0.0210, 0.0225):
        wire([brace + north * end, brace + north * math.copysign(0.0110, end)], 0.0044)

    # The neck, its cork, and the octave key riding over it.
    neck = interpolate_bezier(Vector((0, 0, 0.688)), Vector((0, 0.003, 0.7615)), Vector((0, -0.0471, 0.7623)),
                              Vector((0, -0.084, 0.7591)), 12)
    width = [0.0134 - 0.0036 * k / 11 for k in range(9)] + [0.0112, 0.0111, 0.0088]
    sweep_tube(bm, neck, width, 18, mat_idx=BRASS)
    bm.faces.ensure_lookup_table()
    for f in bm.faces[-3 * 18:]:   # the last three bands are the cork
        f.material_index = PEARL
    blow = (neck[-1] - neck[-2]).normalized()
    lathe(bm, [(0.0088, 0.7040), (0.0178, 0.7050), (0.0178, 0.7096), (0.0088, 0.7106)], Vector(), 18, KEY)

    def crest(k: int, proud: float) -> Vector:   # over the outer side of the neck
        t = (neck[k + 1] - neck[k - 1]).normalized()
        return neck[k] + Vector((0, t.z, -t.y)) * (width[k] + proud)
    arm = [Vector((0, 0.0148, 0.7060))] + [crest(k, 0.0040) for k in range(2, 8)] + [crest(8, 0.0036)]
    sweep_tube(bm, arm, [0.0026] * len(arm), 15, mat_idx=KEY)
    pip = facing(crest(8, 1.0) - neck[8])
    lathe(bm, [(0.0046, -0.0040), (0.0046, 0.0012)], crest(8, 0.0), 13, BRASS, turn=pip)
    lathe(bm, [(0.0064, 0.0010), (0.0064, 0.0030), (0.0057, 0.0043), (0.0044, 0.0052), (0.0, 0.0056)], crest(8, 0.0), 13, KEY,
          turn=pip)

    # The mouthpiece: a round shank, then a beak whose top slopes down to a thin tip. The reed lies along its underside.
    shank, over = neck[-1] - blow * 0.0140, Vector((0, blow.z, -blow.y))
    beak = [(0.0, 0.0104, 0.0104, -0.0104), (0.0006, 0.0126, 0.0126, -0.0126), (0.0045, 0.0134, 0.0134, -0.0134),
            (0.046, 0.0134, 0.0134, -0.0130), (0.053, 0.0132, 0.0122, -0.0129), (0.069, 0.0116, 0.0040, -0.0124),
            (0.082, 0.0097, -0.0042, -0.0119), (0.0867, 0.0080, -0.0082, -0.0114)]   # along, half width, top, underside
    sweep_tube(bm, [shank + blow * d + over * (t + b) / 2 for d, _, t, b in beak], [w for _, w, _, _ in beak], 18, False, True,
               EBONITE, flat=[(t - b) / 2 / w for _, w, t, b in beak])
    sweep_tube(bm, [shank + blow * d - over * 0.0131 for d in (0.0260, 0.0560, 0.0850)], [0.0074, 0.0078, 0.0074], 13, True, True,
               PEARL, flat=[0.24, 0.20, 0.10])
    lathe(bm, [(0.0090, 0.0292), (0.0151, 0.0296), (0.0151, 0.0470), (0.0090, 0.0474)], shank - over * 0.0006, 18, KEY,
          turn=facing(blow))
    for d in (0.0340, 0.0428):   # the ligature's two screws
        screw = shank + blow * d - over * 0.0170
        wire([screw - east * 0.0080, screw + east * 0.0110], capped=True)
        lathe(bm, [(0.0, 0.0), (0.0041, 0.0), (0.0041, 0.0030), (0.0, 0.0036)], screw + east * 0.0100, 13, KEY,
              turn=facing(east))

    # The two stacks. The cups stand open, and the pearls under the fingers sit on their edges.
    def rail(z: float) -> Vector:
        return Vector((wall(z) + 0.0072, 0.0140 + (0.655 - z) * 0.0275, z))
    for z, r, shell, aside in ((0.606, 0.0092, 0, 0), (0.571, 0.0108, 0.0074, 0.0030), (0.536, 0.0108, 0.0048, 0.0010),
                               (0.497, 0.0132, 0.0078, 0.0050), (0.452, 0.0150, 0.0078, 0.0060), (0.388, 0.0172, 0, 0),
                               (0.341, 0.0188, 0.0082, 0.0120), (0.291, 0.0200, 0.0082, 0.0130), (0.238, 0.0212, 0.0082, 0.0140)):
        crown = cup(Vector((wall(z), 0, z)), east, r, [rail(z)], True)
        if shell:
            pearl(crown - north * aside + east * 0.0012, east, shell)
    for top, low in ((0.645, 0.424), (0.412, 0.206)):
        wire([rail(top), rail(low)], capped=True)
        for z in (top - 0.006, low + 0.006):
            post(rail(z), wall(z))

    # The right hand's side keys: three long rods up the back, from a row of touches to small cups by the neck.
    for turn, low, top, at, z, r in ((-48, 0.456, 0.656, -30, 0.650, 0.0085), (-60, 0.418, 0.608, -96, 0.602, 0.0095),
                                     (-72, 0.379, 0.551, -100, 0.545, 0.0100)):
        wire([spot(turn, low, 0.0072), spot(turn, top, 0.0072)], capped=True)
        cup(spot(at, z), around(at), r, [spot(turn, z, 0.0072)])
        slab(spot(-58, low + 0.017, 0.0096), around(-58), up, 0.0170, 0.0052, 0.0052)
        post(spot(turn, top - 0.018, 0.0072), wall(top - 0.018))

    # The left hand: palm keys up by the neck, the thumb's rest and octave lever, and the little finger's table.
    for turn, z, r, to, low in ((95, 0.604, 0.0085, 150, 0.550), (112, 0.636, 0.0080, 173, 0.568),
                                (165, 0.660, 0.0075, 197, 0.592)):   # a cup, and the touch its arm curves down to
        arm = interpolate_bezier(spot(turn, z, 0.0055), spot(turn * 0.8 + to * 0.2, z - 0.012, 0.0125),
                                 spot(turn * 0.3 + to * 0.7, low + 0.024, 0.0125), spot(to, low, 0.0095), 6)
        cup(spot(turn, z), around(turn), r, arm[1:], end=0.0004)
        slab(arm[-1] + around(to) * 0.0012, around(to) + up * 0.12, up - around(to + 90) * 0.24, 0.0150, 0.0062, 0.0062)
    lathe(bm, [(0.0084, -0.0084), (0.0084, 0.0036), (0.0, 0.0046)], spot(-118, 0.508), 14, EBONITE, turn=facing(around(-118)))
    slab(spot(-128, 0.527, 0.0062), around(-128) + up * 0.2, around(-38), 0.0100, 0.0058, 0.0058)
    wire([spot(-138, 0.525, 0.0060), spot(-138, 0.700, 0.0052)], capped=True)
    for z in (0.545, 0.660):
        post(spot(-138, z, 0.0060), wall(z))
    for z, half in ((0.4170, 0.0135), (0.4035, 0.0115), (0.3900, 0.0115), (0.3765, 0.0115)):
        slab(spot(128, z, 0.0150), around(128), around(38), half, 0.0060, 0.0030)
    for turn, high, low in ((108, 0.366, 0.222), (126, 0.352, 0.205)):
        wire([spot(turn, 0.424, 0.0095), spot(turn, low, 0.0095)], capped=True)
        for z in (high, low + 0.008):
            post(spot(turn, z, 0.0095), wall(z))
    cup(spot(100, 0.502), around(100), 0.0135, [rail(0.513)])   # G sharp, over the bell's rim

    # The low notes. The little finger's two touches sit either side of a roller.
    for z in (0.1955, 0.1785):
        slab(spot(-10, z, 0.0098), around(-10), around(80), 0.0122, 0.0068, 0.0034)
    wire([spot(-32, 0.187, 0.0104), spot(12, 0.187, 0.0104)], 0.0024, PEARL, True)
    # E flat is on the body, C on the bow, C sharp on the bell's left, B and B flat on its right.
    cup(spot(-66, 0.186), around(-66), 0.0178, [spot(-14, 0.194, 0.0072)])
    cup(Vector((0.0354, 0.0180, 0.0770)), east, 0.0205, [Vector((0.0445, 0.0075, 0.126)), spot(-8, 0.177, 0.0072)])
    cup(Vector((-0.0385, 0.104, 0.176)), -east, 0.0195, [Vector((-0.0400, 0.0640, 0.198)), spot(126, 0.210, 0.0095)])
    hinge = Vector((0.0362, 0.0740, 0.0))
    for z, wide, r in ((0.214, 0.0393, 0.0222), (0.274, 0.0406, 0.0232)):
        cup(Vector((wide, 0.104, z)), east, r, [hinge + up * z], True)
        wire([Vector((0.0545, 0.091, z)), Vector((0.0545, 0.117, z))], 0.0024)
        lathe(bm, [(0.0056, -0.0016), (0.0056, 0.0030), (0.0, 0.0036)], Vector((0.0536, 0.104, z)), 13, KEY, turn=facing(east))
    wire([hinge + up * 0.182, hinge + up * 0.306], capped=True)
    for z in (0.188, 0.300):
        post(hinge + up * z, 0.0395, Vector((0, 0.104, 0)))
    # Their guard is a long loop of wire, with a stop over the middle of each cup.
    loop = [Vector((0.0545, 0.104 + math.sin(a) * 0.0130, 0.244 + math.copysign(0.0510, math.cos(a)) + math.cos(a) * 0.0130))
            for a in (math.pi * (k + 0.5) / 8 for k in range(16))]
    wire(loop + loop[:1], 0.0024)
    for z in (0.180, 0.308):
        post(Vector((0.0545, 0.104, z)), 0.0395, Vector((0, 0.104, 0)))

    # At the back, the right thumb's hook and the ring for the neck strap.
    hook = interpolate_bezier(spot(-90, 0.322, -0.0050), spot(-90, 0.324, 0.020), spot(-90, 0.340, 0.022),
                              spot(-90, 0.352, 0.013), 7)
    sweep_tube(bm, hook, [0.0055] * 7, 20, False, True, KEY, flat=[0.62] * 7)
    lathe(bm, [(0.0062, -0.0022), (0.0100, -0.0022), (0.0100, 0.0022), (0.0062, 0.0022), (0.0062, -0.0022)],
          spot(-90, 0.437, 0.0090), 16, KEY, turn=facing(east))

    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)   # joins the guard's two ends
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new('saxophone')
    for m in mats:
        me.materials.append(m)
    bm.to_mesh(me)
    bm.free()
    me.shade_smooth()   # exported flat, every face would keep corners of its own and no room could smooth them again
    me.set_sharp_from_angle(angle=math.radians(30))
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


def add_box(bm: bmesh.types.BMesh, lo: tuple[float, float, float], hi: tuple[float, float, float],
            mat_idx: int = 0, xform: Matrix = Matrix.Identity(4)) -> None:
    size = Vector((hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2]))
    mid = Vector(((lo[0] + hi[0]) * 0.5, (lo[1] + hi[1]) * 0.5, (lo[2] + hi[2]) * 0.5))
    verts = bmesh.ops.create_cube(bm, size=1.0,
                                  matrix=xform @ Matrix.Translation(mid) @ Matrix.Diagonal((size.x, size.y, size.z, 1.0)))['verts']
    for f in {f for v in verts for f in v.link_faces}:
        f.material_index = mat_idx


# ---------- 5. Open Piano Sheet Music Folio (Coplanar Inlaid Public-Domain Vector Notation) ----------
def build_sheet_music() -> None:
    clear_scene()
    mats = [
        make_mat('folio_cover', '#7A2432'),   # 0: burgundy hardbound music cover
        make_mat('paper', '#FAF5E6'),         # 1: crisp cream manuscript paper
        make_mat('ink', '#241C1C'),           # 2: coplanar inlaid vector staves & public-domain notes (zero outline bloat!)
        make_mat('gold_trim', '#D8AC3A'),     # 3: spine gold fillet
    ]
    bm = bmesh.new()
    # Slight backward lean (-8 deg about Y) so it stands naturally on a piano music desk facing +X
    lean = Matrix.Rotation(math.radians(-8.0), 4, 'Y')

    # Spine at y=0
    add_box(bm, (-0.008, -0.007, 0.000), (0.0025, 0.007, 0.222), 0, lean)
    add_box(bm, ( 0.0020, -0.0035, 0.012), (0.0032, 0.0035, 0.210), 3, lean)

    # Public-domain 3/4 minuet melody pattern (staff steps 0..7 across each page)
    melody_left = [(0.17, 2), (0.30, 4), (0.43, 6), (0.58, 5), (0.72, 4), (0.85, 2)]
    melody_right = [(0.17, 4), (0.30, 5), (0.43, 7), (0.58, 6), (0.72, 4), (0.85, 1)]

    for side in (-1.0, 1.0):   # -1 = south/left page, +1 = north/right page
        open_rot = lean @ Matrix.Rotation(math.radians(side * -5.0), 4, 'Z')
        y0, y1 = (0.005, 0.165) if side > 0 else (-0.165, -0.005)
        # Hardcover backing board
        add_box(bm, (-0.006, y0 - (0.004 if side < 0 else 0.0), 0.000),
                (-0.002, y1 + (0.004 if side > 0 else 0.0), 0.222), 0, open_rot)

        py0, py1 = (0.007, 0.161) if side > 0 else (-0.161, -0.007)
        pz0, pz1 = 0.005, 0.217
        span = py1 - py0
        ink_rects: list[tuple[float, float, float, float]] = []

        if side < 0:
            ink_rects.append((-0.118, -0.050, 0.195, 0.200))
            ink_rects.append((-0.104, -0.064, 0.187, 0.1895))

        sys_bases = [0.114, 0.024]
        notes = melody_left if side < 0 else melody_right
        sy0, sy1 = py0 + 0.011, py1 - 0.011
        for s_idx, bz in enumerate(sys_bases):
            # 5 treble lines + 5 bass lines (>= 1.15 mm world spacing so bake_ink remove_doubles never collapses a cell!)
            for sub_off in (0.034, 0.0):
                for line in range(5):
                    lz = bz + sub_off + line * 0.0048
                    ink_rects.append((sy0, sy1, lz - 0.00072, lz + 0.00072))
            # Left, middle, and right barlines
            for frac in (0.0, 0.50, 1.0):
                by = sy0 + (sy1 - sy0) * frac
                ink_rects.append((by - 0.00075, by + 0.00075, bz, bz + 0.0532))
            # Clef mark on left of each staff
            cy = sy0 + 0.0075
            ink_rects.append((cy - 0.0018, cy + 0.0018, bz + 0.032, bz + 0.055))
            ink_rects.append((cy - 0.0017, cy + 0.0017, bz + 0.004, bz + 0.017))
            # Noteheads, stems, and eighth-note beams
            prev_top = None
            for n_i, (frac, step) in enumerate(notes):
                ny = sy0 + (sy1 - sy0) * frac
                nz = bz + 0.034 + ((step + s_idx) % 7) * 0.0024
                ink_rects.append((ny - 0.0028, ny + 0.0028, nz - 0.0018, nz + 0.0018))
                stem_top = nz + 0.0155
                ink_rects.append((ny + 0.0014, ny + 0.0028, nz, stem_top))
                if n_i in (1, 4) and prev_top is not None:
                    py_prev, pz_prev = prev_top
                    b_top = max(pz_prev, stem_top)
                    ink_rects.append((py_prev + 0.0014, ny + 0.0028, b_top - 0.0020, b_top))
                prev_top = (ny, stem_top)
            # Accompanying bass half/quarter notes
            for frac in (0.22, 0.64):
                ny = sy0 + (sy1 - sy0) * frac
                nz = bz + 0.0048 + (s_idx % 3) * 0.0024
                ink_rects.append((ny - 0.0027, ny + 0.0027, nz - 0.0017, nz + 0.0017))
                ink_rects.append((ny + 0.0013, ny + 0.0027, nz, nz + 0.014))

        def spaced(raw: list[float], lo_b: float, hi_b: float, min_d: float = 0.00135) -> list[float]:
            out = [lo_b]
            for v in sorted(set(raw)):
                if v - out[-1] >= min_d and hi_b - v >= min_d:
                    out.append(round(v, 5))
            out.append(hi_b)
            return out

        ys = spaced([y for r in ink_rects for y in (r[0], r[1])], py0, py1)
        zs = spaced([z for r in ink_rects for z in (r[2], r[3])], pz0, pz1)
        ny_cnt, nz_cnt = len(ys), len(zs)
        f_grid = [[bm.verts.new(open_rot @ Vector(( 0.002, y, z))) for y in ys] for z in zs]
        b_bot = [bm.verts.new(open_rot @ Vector((-0.002, y, pz0))) for y in ys]
        b_top = [bm.verts.new(open_rot @ Vector((-0.002, y, pz1))) for y in ys]
        b_lft = [b_bot[0]] + [bm.verts.new(open_rot @ Vector((-0.002, py0, z))) for z in zs[1:-1]] + [b_top[0]]
        b_rgt = [b_bot[-1]] + [bm.verts.new(open_rot @ Vector((-0.002, py1, z))) for z in zs[1:-1]] + [b_top[-1]]

        for iz in range(nz_cnt - 1):
            zm = 0.5 * (zs[iz] + zs[iz + 1])
            row_rects = [r for r in ink_rects if r[2] - 1e-6 <= zm <= r[3] + 1e-6]
            for iy in range(ny_cnt - 1):
                ym = 0.5 * (ys[iy] + ys[iy + 1])
                is_ink = any(r[0] - 1e-6 <= ym <= r[1] + 1e-6 for r in row_rects)
                f = bm.faces.new((f_grid[iz][iy], f_grid[iz][iy + 1], f_grid[iz + 1][iy + 1], f_grid[iz + 1][iy]))
                f.material_index = 2 if is_ink else 1

        # Watertight perimeter walls & back face of the cream page block
        for iy in range(ny_cnt - 1):
            bm.faces.new((b_bot[iy], b_bot[iy + 1], f_grid[0][iy + 1], f_grid[0][iy])).material_index = 1
            bm.faces.new((f_grid[-1][iy], f_grid[-1][iy + 1], b_top[iy + 1], b_top[iy])).material_index = 1
            bm.faces.new((b_top[iy], b_top[iy + 1], b_bot[iy + 1], b_bot[iy])).material_index = 1
        for iz in range(nz_cnt - 1):
            bm.faces.new((b_lft[iz], f_grid[iz][0], f_grid[iz + 1][0], b_lft[iz + 1])).material_index = 1
            bm.faces.new((f_grid[iz][-1], b_rgt[iz], b_rgt[iz + 1], f_grid[iz + 1][-1])).material_index = 1

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new('sheet_music')
    for m in mats:
        me.materials.append(m)
    bm.to_mesh(me)
    bm.free()
    bpy.context.scene.collection.objects.link(bpy.data.objects.new('sheet_music', me))
    export_glb('sheet_music.glb')


# ---------- 6. Forged Chrome Combination Spanner (Wrench) ----------
def build_wrench() -> None:
    clear_scene()
    mats = [
        make_mat('chrome', '#C4CDD4'),      # 0: forged satin chrome
        make_mat('recess_steel', '#879199'), # 1: recessed matte I-beam grip panel
    ]
    bm = bmesh.new()

    # Tapered forged handle shank (z = 0.044..0.192), flattened oval cross-section
    shank_pts = [Vector((0.0, 0.0, z)) for z in (0.042, 0.075, 0.118, 0.160, 0.194)]
    shank_rad = [0.0135, 0.0110, 0.0102, 0.0105, 0.0125]
    s_before = set(bm.verts)
    sweep_tube(bm, shank_pts, shank_rad, sides=14, cap_start=True, cap_end=True, mat_idx=0, ref_normal=Vector((0, 1, 0)))
    for v in set(bm.verts) - s_before:
        v.co.y *= 0.34   # forged flat bar (~7.5 mm thick)
    # Recessed matte I-beam grip panel on front (-Y) and back (+Y)
    add_box(bm, (-0.0055, -0.0040, 0.068), (0.0055, 0.0040, 0.174), 1)

    # Top 12-point box-end ring centered at (0, 0, 0.212), hole axis along Y
    ring_c = Vector((0.0, 0.0, 0.212))
    r_outer, r_inner, half_t = 0.021, 0.0115, 0.0052
    ring_segs = 24
    rings = []
    for i in range(ring_segs):
        a = 2.0 * math.pi * i / ring_segs
        # Subtle 12-point broached tooth profile on inner bore!
        ri = r_inner * (1.0 + 0.055 * math.cos(12.0 * a))
        ro = r_outer
        rings.append([
            bm.verts.new(ring_c + Vector((ro * math.cos(a), -half_t, ro * math.sin(a)))),
            bm.verts.new(ring_c + Vector((ro * math.cos(a),  half_t, ro * math.sin(a)))),
            bm.verts.new(ring_c + Vector((ri * math.cos(a), -half_t, ri * math.sin(a)))),
            bm.verts.new(ring_c + Vector((ri * math.cos(a),  half_t, ri * math.sin(a)))),
        ])
    for i in range(ring_segs):
        (ob0, ot0, ib0, it0), (ob1, ot1, ib1, it1) = rings[i], rings[(i + 1) % ring_segs]
        for quad in ((ob0, ob1, ot1, ot0), (ib0, it0, it1, ib1), (ot0, ot1, it1, it0), (ob0, ib0, ib1, ob1)):
            f = bm.faces.new(quad)
            f.material_index = 0

    # Bottom 15-degree angled teardrop open-end U-jaw centered at (0, 0, 0.028)
    jaw_c = Vector((0.0, 0.0, 0.028))
    jaw_rot = Matrix.Rotation(math.radians(15.0), 3, 'Y')
    jaw_half_t = 0.0050
    # Closed 2D polygon outline in (x, z) around the open-end U-slot (opening downward -Z)
    jaw_w = 0.0088   # 17.6 mm spanner opening
    jaw_depth = 0.019
    outer_pts_2d = []
    # Inner U-slot from right tip up to throat and down to left tip
    inner_2d = [
        ( jaw_w, -0.025),
        ( jaw_w, -0.004),
        ( jaw_w * 0.72, 0.002),
        ( 0.0,    0.004),
        (-jaw_w * 0.72, 0.002),
        (-jaw_w, -0.004),
        (-jaw_w, -0.025),
    ]
    # Smooth curved teardrop cheeks from left tip (-68 deg) over top (+90 deg) to right tip (+248 deg)
    for k in range(17):
        ang = math.radians(238.0 - (296.0 * k / 16.0))   # from bottom-left cheek round top to bottom-right cheek
        rx = 0.0245 * math.cos(ang)
        rz = 0.024 * math.sin(ang) - 0.002
        outer_pts_2d.append((rx, rz))
    # Stitch symmetric cheek arcs cleanly into closed perimeter:
    # Rebuild perimeter explicitly counter-clockwise in (x, z):
    perim_2d = list(inner_2d)   # right tip -> throat -> left tip
    for k in range(15):
        # Angle from left tip (-122 deg) up through +90 deg (top of head) to right tip (-58 deg = +302 deg -> go the long way!)
        t = k / 14.0
        ang = math.radians(-125.0 - 290.0 * t)   # sweeps -125 -> -270 (+90 top) -> -415 (-55 right tip)
        rx = 0.024 * math.cos(ang)
        rz = 0.024 * math.sin(ang) - 0.002
        perim_2d.append((rx, rz))
    n_p = len(perim_2d)
    front_v = [bm.verts.new(jaw_c + jaw_rot @ Vector((px, -jaw_half_t, pz))) for px, pz in perim_2d]
    back_v = [bm.verts.new(jaw_c + jaw_rot @ Vector((px,  jaw_half_t, pz))) for px, pz in perim_2d]
    for i in range(n_p):
        j = (i + 1) % n_p
        f = bm.faces.new((front_v[i], front_v[j], back_v[j], back_v[i]))
        f.material_index = 0
    # Pair inner points with corresponding outer arc points as clean quads so the U-jaw never gets bridged across!
    # Left prong quads (inner indices 4,5,6 against outer indices 7,8,9), throat (2,3,4 vs 12,13,14), right prong (0,1,2 vs 19,20,21)
    # Use bmesh triangle-fill on each closed cap loop via bmesh.ops.triangle_fill!
    for loop_verts, flip in ((front_v, False), (back_v, True)):
        edges = []
        for i in range(n_p):
            j = (i + 1) % n_p
            e = bm.edges.get((loop_verts[i], loop_verts[j])) or bm.edges.new((loop_verts[i], loop_verts[j]))
            edges.append(e)
        filled = bmesh.ops.triangle_fill(bm, use_beauty=True, use_dissolve=False, edges=edges)
        for g in filled.get('geom', []):
            if isinstance(g, bmesh.types.BMFace):
                g.material_index = 0

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new('wrench')
    for m in mats:
        me.materials.append(m)
    bm.to_mesh(me)
    bm.free()
    bpy.context.scene.collection.objects.link(bpy.data.objects.new('wrench', me))
    export_glb('wrench.glb')


def build_hairbrush() -> None:
    """A 22 cm brush with the handle toward the room and the pins facing up."""
    clear_scene()
    mats = [make_mat('coral', '#E04753'), make_mat('collar', '#FFC555'),
            make_mat('cushion', '#FFE3B3'), make_mat('pins', '#51324A')]
    bm = bmesh.new()
    # The paddle and the rounded end of the handle both rest on the dresser.
    head = Vector((0, -.047, 0))
    lathe(bm, [(0, 0), (.026, 0), (.037, .004), (.04, .011), (.039, .018),
               (.035, .021), (0, .021)], head, scale_xy=(1, 1.575))
    lathe(bm, [(0, .018), (.034, .018), (.033, .023), (.026, .026), (0, .027)],
          head, mat_idx=2, scale_xy=(1, 1.58))
    shaft = [(.002, .013), (.021, .011), (.042, .010), (.089, .014), (.104, .013), (.110, .007)]
    sweep_tube(bm, [Vector((0, y, .014)) for y, _ in shaft], [r for _, r in shaft],
               sides=12, cap_start=True, cap_end=True)
    sweep_tube(bm, [Vector((0, y, .014)) for y in (.018, .028)], [.0125, .012],
               sides=12, cap_start=True, cap_end=True, mat_idx=1)
    for row, count in enumerate([3, 4, 5, 5, 5, 4, 3]):
        for col in range(count):
            base = head + Vector(((col - (count - 1) * .5) * .012, (row - 3) * .013, 0))
            lathe(bm, [(0, .021), (.002, .021), (.0015, .041), (.0025, .043), (0, .045)],
                  base, sides=6, mat_idx=3)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    me = bpy.data.meshes.new('hairbrush')
    bm.to_mesh(me)
    bm.free()
    for mat in mats:
        me.materials.append(mat)
    for face in me.polygons:
        face.use_smooth = True
    bpy.context.scene.collection.objects.link(bpy.data.objects.new('hairbrush', me))
    export_glb('hairbrush.glb')


# ---------- 7. Carpenter's I-Beam Spirit Level ----------
def build_spirit_level() -> None:
    clear_scene()
    mats = [
        make_mat('level_yellow', '#F0C419'),  # 0: extruded yellow frame
        make_mat('level_web', '#CF9F10'),     # 1: recessed I-beam web
        make_mat('aluminium', '#C6CFD6'),     # 2: machined top & bottom reference rails
        make_mat('rubber_cap', '#24262A'),    # 3: shock-absorbing end caps & vial bezels
    ]
    bm = bmesh.new()
    # The model is 476 x 25 x 56 mm including the end caps. Room specs fit it to 480 mm.
    # Machined aluminium bottom rail (continuous) & top rail (split around centre top-read vial window x=-0.040..+0.040)
    add_box(bm, (-0.214, -0.012, 0.000), ( 0.214, 0.012, 0.0045), 2)
    add_box(bm, (-0.214, -0.012, 0.0515), (-0.040, 0.012, 0.056), 2)
    add_box(bm, ( 0.040, -0.012, 0.0515), ( 0.214, 0.012, 0.056), 2)

    # Yellow flanges directly inside rails
    add_box(bm, (-0.214, -0.0115, 0.0045), ( 0.214, 0.0115, 0.010), 0)
    add_box(bm, (-0.214, -0.0115, 0.046),  (-0.040, 0.0115, 0.0515), 0)
    add_box(bm, ( 0.040, -0.0115, 0.046),  ( 0.214, 0.0115, 0.0515), 0)

    # Recessed I-beam web panels between the 3 open vial windows:
    # Plumb left window: x=-0.162..-0.136; Centre horizontal window: x=-0.040..+0.040 (z=0.032..0.056); Plumb right window: x=+0.136..+0.162
    for x0, x1 in ((-0.214, -0.166), (-0.132, -0.044), (0.044, 0.132), (0.166, 0.214)):
        add_box(bm, (x0, -0.0045, 0.010), (x1, 0.0045, 0.046), 1)
    # Web under centre horizontal vial window
    add_box(bm, (-0.044, -0.0045, 0.010), (0.044, 0.0045, 0.030), 1)

    # Crisp dark bezel frames around all 3 open vial bays (behaviours/spirit_level.gd places the glowing vials & live bubbles inside!)
    # Centre top-read & front/back horizontal vial bezel (x=-0.044..+0.044, z=0.030..0.054)
    add_box(bm, (-0.044, -0.011, 0.030), (-0.039, 0.011, 0.054), 3)
    add_box(bm, ( 0.039, -0.011, 0.030), ( 0.044, 0.011, 0.054), 3)
    add_box(bm, (-0.044, -0.011, 0.028), ( 0.044, 0.011, 0.032), 3)
    # Left & right vertical plumb vial bezels
    for cx in (-0.149, 0.149):
        add_box(bm, (cx - 0.017, -0.0105, 0.010), (cx - 0.013, 0.0105, 0.046), 3)
        add_box(bm, (cx + 0.013, -0.0105, 0.010), (cx + 0.017, 0.0105, 0.046), 3)
        add_box(bm, (cx - 0.017, -0.0105, 0.010), (cx + 0.017, 0.0105, 0.0135), 3)
        add_box(bm, (cx - 0.017, -0.0105, 0.0425), (cx + 0.017, 0.0105, 0.046), 3)

    # Rubber end caps at x = +/-0.214..0.238, with open hang holes.
    for side in (-1.0, 1.0):
        x_in = side * 0.214
        x_out = side * 0.238
        xlo, xhi = min(x_in, x_out), max(x_in, x_out)
        add_box(bm, (xlo, -0.0125, 0.000), (xhi, 0.0125, 0.014), 3)
        add_box(bm, (xlo, -0.0125, 0.042), (xhi, 0.0125, 0.056), 3)
        add_box(bm, (min(side * 0.229, x_out), -0.0125, 0.014), (max(side * 0.229, x_out), 0.0125, 0.042), 3)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new('spirit_level')
    for m in mats:
        me.materials.append(m)
    bm.to_mesh(me)
    bm.free()
    bpy.context.scene.collection.objects.link(bpy.data.objects.new('spirit_level', me))
    export_glb('spirit_level.glb')


# ---------- 8. Ergonomic Contractor Locking Tape Measure ----------
def build_tape_measure() -> None:
    clear_scene()
    mats = [
        make_mat('tape_yellow', '#F2C21A'),  # 0: yellow ABS housing
        make_mat('rubber_grip', '#232529'),  # 1: black rubber overmold bumper & strap
        make_mat('badge_red', '#C9362B'),    # 2: circular red side medallion
        make_mat('badge_cream', '#F5EFE0'),  # 3: cream label centre
        make_mat('steel_clip', '#B8C2C8'),   # 4: brushed-steel belt clip
    ]
    bm = bmesh.new()

    # Rounded D-profile case: flat bottom (z=0) and flat lower-front nose (x=-0.042, z=0..0.032),
    # curved ergonomic dome over the top and rear (x=-0.042..+0.042, z=0..0.080), y=-0.020..+0.020
    perim = [
        (-0.041, 0.003),
        (-0.042, 0.028),
    ]
    for k in range(13):
        ang = math.radians(162.0 - 195.0 * (k / 12.0))   # sweeps over top (+90) down around rounded rear (-33)
        px = 0.002 + 0.041 * math.cos(ang)
        pz = 0.040 + 0.040 * math.sin(ang)
        perim.append((px, max(0.002, pz)))
    perim.append((0.028, 0.000))
    perim.append((-0.036, 0.000))

    n_p = len(perim)
    half_y = 0.019
    bevel_y = 0.0155
    # Four Y rings (-half_y, -bevel_y, +bevel_y, +half_y) for chamfered ergonomic shoulders!
    rings_y = []
    for y_pos, shrink in ((-half_y, 0.90), (-bevel_y, 1.0), (bevel_y, 1.0), (half_y, 0.90)):
        ring = []
        for px, pz in perim:
            cx = px * shrink
            cz = 0.040 + (pz - 0.040) * shrink
            ring.append(bm.verts.new(Vector((cx, y_pos, cz))))
        rings_y.append(ring)

    for r_i in range(3):
        r0, r1 = rings_y[r_i], rings_y[r_i + 1]
        # Middle band gets black rubber grip overmold around the top & rear spine, yellow on lower flanks!
        for i in range(n_p):
            j = (i + 1) % n_p
            f = bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
            f.material_index = 1 if (r_i == 1 and 2 <= i <= 12) else 0

    for end_ring in (rings_y[0], rings_y[-1]):
        c = bm.verts.new(Vector((0.0, end_ring[0].co.y, 0.038)))
        flip = end_ring[0].co.y < 0
        for i in range(n_p):
            j = (i + 1) % n_p
            tri = (c, end_ring[j], end_ring[i]) if flip else (c, end_ring[i], end_ring[j])
            f = bm.faces.new(tri)
            f.material_index = 0

    # A single raised medallion. The cream centre and red rim share an edge
    # instead of layering two thin discs over the housing.
    badge = []
    for rad, depth in ((.022, 0), (.021, .002), (.013, .002)):
        badge.append([bm.verts.new((.002 + rad * math.cos(math.tau * i / 20), -half_y - depth,
                                    .039 + rad * math.sin(math.tau * i / 20))) for i in range(20)])
    for outer, inner in zip(badge, badge[1:]):
        for i in range(20):
            bm.faces.new((outer[i-1], outer[i], inner[i], inner[i-1])).material_index = 2
    bm.faces.new(badge[-1]).material_index = 3

    # Back (+Y) brushed-steel spring belt clip
    add_box(bm, (-0.008, half_y, 0.052), (0.012, half_y + 0.004, 0.062), 4)
    add_box(bm, (-0.007, half_y + 0.0025, 0.016), (0.011, half_y + 0.0045, 0.056), 4)

    # Dark mouth slot recess at front-bottom nose (-0.042, 0, 0.012)
    add_box(bm, (-0.043, -0.011, 0.006), (-0.038, 0.011, 0.020), 1)

    # Top braided hang loop (z = 0.078..0.095) so it hangs cleanly on the pegboard hook!
    loop_pts = [
        Vector((-0.009, 0.0, 0.077)),
        Vector((-0.011, 0.0, 0.088)),
        Vector(( 0.000, 0.0, 0.095)),
        Vector(( 0.011, 0.0, 0.088)),
        Vector(( 0.009, 0.0, 0.077)),
    ]
    sweep_tube(bm, loop_pts, [0.0024] * len(loop_pts), sides=8, cap_start=True, cap_end=True, mat_idx=1, ref_normal=Vector((0, 1, 0)))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new('tape_measure')
    for m in mats:
        me.materials.append(m)
    bm.to_mesh(me)
    bm.free()
    bpy.context.scene.collection.objects.link(bpy.data.objects.new('tape_measure', me))
    export_glb('tape_measure.glb')


# ---------- 9. Corrugated Galvanized Steel Garage Trash Can ----------
def build_trash_can(lined=False) -> None:
    clear_scene()
    mats = [
        make_mat('galvanized', '#9DA6AE'),   # 0: galvanized steel drum & ribs
        make_mat('can_inside', '#646C74'),   # 1: shaded interior wall
        make_mat('can_handle', '#7D868E'),   # 2: heavy steel side handles & bottom chime
    ]
    bm = bmesh.new()

    # Tapered corrugated profile (0.34 m base -> 0.40 m rolled rim, 0.56 m tall, hollow interior)
    profile = [
        (0.000, 0.014),
        (0.162, 0.014),
        (0.168, 0.000),   # bottom chime foot ring
        (0.172, 0.000),
        (0.173, 0.035),
    ]
    # 5 smooth sinusoidal corrugation ribs between z=0.08 and z=0.46
    steps = 24
    for s in range(steps + 1):
        t = s / steps
        z = 0.07 + 0.42 * t
        base_r = 0.174 + 0.022 * t
        rib = 0.0045 * math.sin(5.0 * 2.0 * math.pi * t)
        profile.append((base_r + rib, z))
    # Rolled top wire rim + hollow inner cavity
    profile += [
        (0.205, 0.548),
        (0.207, 0.556),
        (0.202, 0.560),
        (0.195, 0.556),
        (0.192, 0.535),
        (0.166, 0.032),
        (0.000, 0.030),
    ]
    before_f = set(bm.faces)
    lathe(bm, profile, Vector((0, 0, 0)), sides=24, mat_idx=0)
    for f in set(bm.faces) - before_f:
        c = f.calc_center_median()
        if f.normal.z < -0.4 and c.z > 0.025 and math.hypot(c.x, c.y) < 0.193:
            f.material_index = 1
        elif f.normal.x * c.x + f.normal.y * c.y < 0 and c.z > 0.025 and c.z < 0.545:
            f.material_index = 1

    # Two sturdy steel U-loop side handles on +X and -X at z = 0.41..0.49
    for side in (-1.0, 1.0):
        rx = side * 0.193
        out_x = side * 0.228
        h_pts = [
            Vector((rx, 0.0, 0.485)),
            Vector((out_x, 0.0, 0.482)),
            Vector((out_x, 0.0, 0.415)),
            Vector((rx, 0.0, 0.412)),
        ]
        sweep_tube(bm, h_pts, [0.0065] * 4, sides=8, cap_start=True, cap_end=True, mat_idx=2, ref_normal=Vector((0, 1, 0)))

    name = 'trash_can_lined' if lined else 'trash_can'
    if lined:
        mats.append(make_mat('bin_bag', '#5B5578'))
        _bin_bag(bm)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    for m in mats:
        me.materials.append(m)
    bm.to_mesh(me)
    bm.free()
    if lined:   # folds in the bag, not facets. The can keeps its look
        for p in me.polygons:
            p.use_smooth = p.material_index == 3
    bpy.context.scene.collection.objects.link(bpy.data.objects.new(name, me))
    export_glb(name + '.glb')


def _bin_bag(bm: bmesh.types.BMesh) -> None:
    """A bag folded over the rim. It hangs lower on one side, and rides up over the two handles."""
    around, rows = 60, []
    for i in range(around):
        a = math.tau * i / around
        hang = 0.082 + 0.024 * math.sin(a + 0.7) + 0.011 * math.sin(3 * a + 2.0) + 0.005 * math.sin(8 * a)
        hang = min(hang, 0.062 + 0.06 * abs(math.sin(a)))
        fold = math.sin(11 * a + 0.8 * math.sin(2 * a))
        rows.append([(r * math.cos(a), r * math.sin(a), z) for r, z in (
            (0.148, 0.038), (0.166 + 0.004 * fold, 0.20), (0.181 + 0.003 * fold, 0.42),
            (0.190, 0.535), (0.194, 0.5605), (0.203, 0.5655), (0.2105, 0.561),
            (0.2125 + 0.0012 * fold, 0.560 - hang * 0.45), (0.2115 + 0.0065 * fold, 0.560 - hang),
            (0.2075 + 0.0065 * fold, 0.5605 - hang))])
    verts = [[bm.verts.new(p) for p in row] for row in rows]
    for i in range(around):
        for k in range(len(verts[i]) - 1):
            bm.faces.new((verts[i-1][k], verts[i][k], verts[i][k+1], verts[i-1][k+1])).material_index = 3
    bm.faces.new([row[0] for row in verts]).material_index = 3


def build_trash_can_lined() -> None:
    build_trash_can(lined=True)


def build_trash_lid() -> None:
    """The lid for the lined can. z = 0 is where its brim rests on the rim."""
    clear_scene()
    mats = [make_mat('galvanized', '#A8B1B9'), make_mat('can_inside', '#646C74'), make_mat('can_handle', '#7D868E'),
            make_mat('lid_brim', '#C6CED4')]
    bm = bmesh.new()
    top = [(0.0, 0.066), (0.045, 0.0645), (0.095, 0.057), (0.132, 0.046), (0.140, 0.036), (0.150, 0.034), (0.158, 0.040),
           (0.168, 0.0335), (0.190, 0.0165), (0.206, 0.0085), (0.2205, 0.0065), (0.2245, 0.002), (0.2245, -0.017)]
    under = [(0.2275, -0.020), (0.2275, -0.0245), (0.2235, -0.026), (0.2195, -0.022), (0.2195, 0.0), (0.206, 0.003),
             (0.166, 0.0235), (0.135, 0.030), (0.095, 0.0515), (0.0, 0.060)]
    lathe(bm, top + under, Vector((0, 0, 0)), sides=40, 
          mat_idx=[0] * 3 + [2] * 3 + [0] * 3 + [3] * 7 + [1] * (len(under) - 4))
    # A strap handle, bowed up from two feet and bent a little by years of use.
    sweep_tube(bm, [Vector(p) for p in ((-0.072, 0, 0.058), (-0.062, 0, 0.066), (-0.054, 0.001, 0.090), (-0.034, 0.003, 0.104),
                                        (0.0, 0.004, 0.107), (0.036, 0.003, 0.102), (0.055, 0.001, 0.088), (0.062, 0, 0.066),
                                        (0.072, 0, 0.058))], [0.0085, 0.0075] + [0.007] * 5 + [0.0075, 0.0085],
               sides=8, cap_start=True, cap_end=True, mat_idx=2, ref_normal=Vector((0, 1, 0)))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new('trash_lid')
    for m in mats:
        me.materials.append(m)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    me.set_sharp_from_angle(angle=math.radians(40))
    bpy.context.scene.collection.objects.link(bpy.data.objects.new('trash_lid', me))
    export_glb('trash_lid.glb')


# ---------- 10. Squeezable Simpsons-Style Charcoal Lighter Fluid Bottle ----------
def build_lighter_fluid() -> None:
    """Smooth pillowed superellipse squeeze bottle with ergonomic waist indentation, wrap-around crimson
    label band, sculpted two-tone 3D cartoon flame emblem on front and back, vertical translucent-ivory
    fluid sight strip on the +X flank, ribbed white screw cap, and red-tipped squirt spout (z = 0..0.215 m)."""
    clear_scene()
    mats = [
        make_mat('can_yellow', '#F7CA18'),    # 0: vibrant Simpsons golden-yellow plastic body
        make_mat('flame_red', '#D93829'),     # 1: crimson-red wrap-around label band
        make_mat('flame_orange', '#F77F1E'),  # 2: sculpted 3D cartoon outer flame relief
        make_mat('flame_gold', '#FFE438'),    # 3: sculpted 3D cartoon inner flame core
        make_mat('nozzle_white', '#F5F2E8'),  # 4: ribbed white screw cap & tapered spout
        make_mat('spout_red', '#E23B2B'),     # 5: red nozzle pull-tip
        make_mat('cap_tip', '#1E1A1C'),       # 6: dark orifice & sight-strip bezel
        make_mat('sight_strip', '#FFF4C8'),   # 7: pale translucent-look side sight channel
    ]
    bm = bmesh.new()

    sides = 28

    def bottle_pt(rx: float, ry: float, z: float, exp_p: float, ang: float) -> Vector:
        ca, sa = math.cos(ang), math.sin(ang)
        x = math.copysign(abs(ca) ** exp_p, ca) * rx
        y = math.copysign(abs(sa) ** exp_p, sa) * ry
        return Vector((x, y, z))

    # Stations: (rx, ry, z, superellipse_exp, band_kind)
    # band_kind before each step determines the quad band material between station i and i+1.
    stations = [
        (0.0300, 0.0165, 0.0000, 0.66, 'body'),
        (0.0372, 0.0206, 0.0035, 0.64, 'body'),
        (0.0398, 0.0222, 0.0110, 0.63, 'body'),
        (0.0402, 0.0225, 0.0235, 0.62, 'step'),
        (0.0408, 0.0231, 0.0245, 0.62, 'label'),
        (0.0404, 0.0229, 0.0460, 0.62, 'label'),
        (0.0384, 0.0218, 0.0680, 0.64, 'label'),   # gentle ergonomic squeeze waist
        (0.0376, 0.0213, 0.0860, 0.65, 'label'),
        (0.0386, 0.0219, 0.1050, 0.64, 'label'),
        (0.0402, 0.0228, 0.1250, 0.63, 'step'),
        (0.0396, 0.0222, 0.1260, 0.63, 'body'),
        (0.0384, 0.0216, 0.1365, 0.70, 'body'),    # smooth rounded shoulder dome
        (0.0346, 0.0202, 0.1470, 0.80, 'body'),
        (0.0278, 0.0178, 0.1565, 0.90, 'body'),
        (0.0196, 0.0154, 0.1640, 0.97, 'body'),
        (0.0142, 0.0142, 0.1685, 1.00, 'body'),
        (0.0142, 0.0142, 0.1745, 1.00, 'end'),
    ]

    rings = []
    for rx, ry, z, exp_p, _ in stations:
        ring = []
        for s in range(sides):
            ang = 2.0 * math.pi * s / sides
            ring.append(bm.verts.new(bottle_pt(rx, ry, z, exp_p, ang)))
        rings.append(ring)

    # Close bottom & neck top cleanly
    bot_c = bm.verts.new(Vector((0.0, 0.0, 0.0012)))   # slight concave bottle punt so base rim sits flat
    for s in range(sides):
        sn = (s + 1) % sides
        f = bm.faces.new((bot_c, rings[0][sn], rings[0][s]))
        f.material_index = 0
    top_c = bm.verts.new(Vector((0.0, 0.0, 0.1745)))
    for s in range(sides):
        sn = (s + 1) % sides
        f = bm.faces.new((top_c, rings[-1][s], rings[-1][sn]))
        f.material_index = 0

    for i in range(len(stations) - 1):
        kind = stations[i][4]
        r0, r1 = rings[i], rings[i + 1]
        for s in range(sides):
            sn = (s + 1) % sides
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            # Vertical clear-plastic sight gauge channel on the +X flank (s in {27, 0}):
            if kind in ('label', 'step') and s in (0, sides - 1):
                f.material_index = 7
            elif kind == 'label':
                f.material_index = 1
            elif kind == 'step':
                f.material_index = 1
            else:
                f.material_index = 0

    # Sculpted 3D two-layer Simpsons cartoon flame emblem on front (-Y) and back (+Y) label panels:
    def add_flame_relief(poly_xz: list[tuple[float, float]], y_sign: float, proud: float, mat_i: int) -> None:
        pts_2d = poly_xz if y_sign < 0 else [(-x, z) for x, z in poly_xz]
        cx = sum(p[0] for p in pts_2d) / len(pts_2d)
        cz = sum(p[1] for p in pts_2d) / len(pts_2d)

        def wall_y(x: float, z: float) -> float:
            # Match waist curve so relief sits snug in the bottle wall with zero floating gap
            waist = 1.0 - 0.065 * math.exp(-((z - 0.084) / 0.026) ** 2)
            ry_loc = 0.0229 * waist
            ux = min(0.96, abs(x) / (0.0404 * waist))
            uy = max(0.2, (1.0 - ux ** (1.0 / 0.63))) ** 0.63
            return y_sign * ry_loc * uy

        back_ring = [bm.verts.new(Vector((x, wall_y(x, z) - y_sign * 0.0012, z))) for x, z in pts_2d]
        front_ring = [bm.verts.new(Vector((x, wall_y(x, z) + y_sign * proud, z))) for x, z in pts_2d]
        front_mid = bm.verts.new(Vector((cx, wall_y(cx, cz) + y_sign * (proud + 0.0004), cz)))
        back_mid = bm.verts.new(Vector((cx, wall_y(cx, cz) - y_sign * 0.0012, cz)))
        m = len(pts_2d)
        for k in range(m):
            kn = (k + 1) % m
            if y_sign < 0:
                bm.faces.new((back_ring[k], back_ring[kn], front_ring[kn], front_ring[k])).material_index = mat_i
                bm.faces.new((front_mid, front_ring[k], front_ring[kn])).material_index = mat_i
                bm.faces.new((back_mid, back_ring[kn], back_ring[k])).material_index = mat_i
            else:
                bm.faces.new((back_ring[kn], back_ring[k], front_ring[k], front_ring[kn])).material_index = mat_i
                bm.faces.new((front_mid, front_ring[kn], front_ring[k])).material_index = mat_i
                bm.faces.new((back_mid, back_ring[k], back_ring[kn])).material_index = mat_i

    outer_flame = [
        (0.000, 0.038), (0.008, 0.040), (0.014, 0.047), (0.0165, 0.058),
        (0.015, 0.070), (0.018, 0.080), (0.012, 0.077), (0.009, 0.092),
        (0.003, 0.108), (-0.002, 0.095), (-0.005, 0.084), (-0.011, 0.091),
        (-0.015, 0.076), (-0.0165, 0.061), (-0.014, 0.048), (-0.008, 0.040),
    ]
    inner_flame = [
        (0.000, 0.043), (0.005, 0.045), (0.0085, 0.053), (0.008, 0.065),
        (0.004, 0.078), (0.001, 0.088), (-0.004, 0.075), (-0.008, 0.063),
        (-0.008, 0.052), (-0.005, 0.045),
    ]
    for ys in (-1.0, 1.0):
        add_flame_relief(outer_flame, ys, 0.0013, 2)
        add_flame_relief(inner_flame, ys, 0.0021, 3)

    # Ribbed white turret screw cap + smooth conical squirt spout (z = 0.173..0.208)
    cap_sides = 24
    cap_profile = [
        (0.0000, 0.1730),
        (0.0156, 0.1730),
        (0.0162, 0.1745),
        (0.0162, 0.1875),
        (0.0150, 0.1895),
        (0.0082, 0.1912),
        (0.0066, 0.1940),
        (0.0042, 0.2085),
        (0.0000, 0.2085),
    ]
    cap_rings = []
    for r, z in cap_profile:
        if r <= 1e-5:
            cap_rings.append([bm.verts.new(Vector((0.0, 0.0, z)))])
        else:
            ring = []
            ribbed = 0.174 <= z <= 0.188
            for s in range(cap_sides):
                ang = 2.0 * math.pi * s / cap_sides
                rr = r + (0.00045 if (ribbed and s % 2 == 0) else 0.0)
                ring.append(bm.verts.new(Vector((math.cos(ang) * rr, math.sin(ang) * rr, z))))
            cap_rings.append(ring)
    for i in range(len(cap_profile) - 1):
        r0, r1 = cap_rings[i], cap_rings[i + 1]
        if len(r0) == 1 and len(r1) > 1:
            for s in range(cap_sides):
                sn = (s + 1) % cap_sides
                bm.faces.new((r0[0], r1[s], r1[sn])).material_index = 4
        elif len(r1) == 1 and len(r0) > 1:
            for s in range(cap_sides):
                sn = (s + 1) % cap_sides
                bm.faces.new((r0[s], r1[0], r0[sn])).material_index = 4
        else:
            for s in range(cap_sides):
                sn = (s + 1) % cap_sides
                bm.faces.new((r0[s], r0[sn], r1[sn], r1[s])).material_index = 4

    # Bright crimson pull-spout nozzle tip + dark recessed squirt orifice at z = 0.215 m
    tip_before = set(bm.faces)
    lathe(bm, [
        (0.0000, 0.2080),
        (0.0048, 0.2080),
        (0.0050, 0.2105),
        (0.0036, 0.2148),
        (0.0018, 0.2150),
        (0.0015, 0.2135),
        (0.0000, 0.2135),
    ], Vector((0, 0, 0)), sides=18, mat_idx=5)
    for f in set(bm.faces) - tip_before:
        c = f.calc_center_median()
        if c.z > 0.2134 and math.hypot(c.x, c.y) < 0.0020:
            f.material_index = 6

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new('lighter_fluid')
    for m in mats:
        me.materials.append(m)
    bm.to_mesh(me)
    bm.free()
    bpy.context.scene.collection.objects.link(bpy.data.objects.new('lighter_fluid', me))
    export_glb('lighter_fluid.glb')


# ---------- 11. Simpsons-Style Ergonomic Wand BBQ / Fireplace Lighter ----------
# Lying flat along +X (length ~0.244 m along X, width ~0.026 m along Y, height ~0.036 m along Z) so it rests
# naturally on counters, mantels, patio tables and workbenches, with slender chrome wand along +X.
def build_grill_lighter() -> None:
    """Smooth contoured Simpsons utility wand lighter: curved cherry-red ergonomic grip with palm swell,
    open rear hang loop, swept D-shaped charcoal trigger guard, curved finger trigger, top latch switch,
    recessed amber butane sight windows, ribbed collar, and brushed chrome steel wand with vented shroud."""
    clear_scene()
    mats = [
        make_mat('handle_red', '#E23D2E'),     # 0: vibrant Simpsons cherry-red contoured body
        make_mat('dark_trim', '#26242A'),      # 1: charcoal trigger guard, trigger, switch, collar & bezels
        make_mat('steel_wand', '#D2DADF'),     # 2: brushed chrome steel wand
        make_mat('nozzle_shroud', '#4A5058'),  # 3: gunmetal vented ignition tip shroud
        make_mat('fuel_amber', '#F2A428'),     # 4: amber butane fuel sight window
    ]
    bm = bmesh.new()

    # 1. Contoured ergonomic handle lofted along +X (x = 0.006 .. 0.120), 20 smooth perimeter segments:
    # (x, z_mid, ry, rz, exp_p)
    grip_stations = [
        (0.0065, 0.0145, 0.0038, 0.0046, 0.95),
        (0.0105, 0.0145, 0.0086, 0.0102, 0.88),
        (0.0170, 0.0145, 0.0114, 0.0136, 0.80),
        (0.0270, 0.0148, 0.0126, 0.0148, 0.76),  # rear belly touches z = 0.000 cleanly
        (0.0420, 0.0160, 0.0128, 0.0150, 0.76),  # palm swell
        (0.0560, 0.0182, 0.0124, 0.0142, 0.78),
        (0.0680, 0.0218, 0.0114, 0.0122, 0.80),  # finger saddle arch over trigger bay
        (0.0820, 0.0236, 0.0108, 0.0112, 0.80),
        (0.0960, 0.0234, 0.0108, 0.0112, 0.80),
        (0.1090, 0.0218, 0.0106, 0.0114, 0.84),  # front bolster
        (0.1165, 0.0210, 0.0102, 0.0106, 0.92),
        (0.1200, 0.0210, 0.0096, 0.0098, 1.00),
    ]
    gsides = 20
    grings = []
    for x, zm, ry, rz, ep in grip_stations:
        ring = []
        for s in range(gsides):
            ang = 2.0 * math.pi * s / gsides
            ca, sa = math.cos(ang), math.sin(ang)
            y = math.copysign(abs(ca) ** ep, ca) * ry
            z = zm + math.copysign(abs(sa) ** ep, sa) * rz
            ring.append(bm.verts.new(Vector((x, y, z))))
        grings.append(ring)

    butt_c = bm.verts.new(Vector((0.0050, 0.0, 0.0145)))
    for s in range(gsides):
        sn = (s + 1) % gsides
        bm.faces.new((butt_c, grings[0][sn], grings[0][s])).material_index = 0
    nose_c = bm.verts.new(Vector((0.1200, 0.0, 0.0210)))
    for s in range(gsides):
        sn = (s + 1) % gsides
        bm.faces.new((nose_c, grings[-1][s], grings[-1][sn])).material_index = 0
    for i in range(len(grip_stations) - 1):
        r0, r1 = grings[i], grings[i + 1]
        for s in range(gsides):
            sn = (s + 1) % gsides
            bm.faces.new((r0[s], r0[sn], r1[sn], r1[s])).material_index = 0

    # 2. Molded circular hang-ring loop at the rear butt (x = -0.005..0.008, lying flat at z = 0.0145):
    loop_pts = []
    loop_rad = []
    for k in range(13):
        ang = -0.58 * math.pi + 1.16 * math.pi * (k / 12.0)
        lx = 0.0045 - math.cos(ang) * 0.0092
        ly = math.sin(ang) * 0.0074
        loop_pts.append(Vector((lx, ly, 0.0145)))
        loop_rad.append(0.0022)
    sweep_tube(bm, loop_pts, loop_rad, sides=10, cap_start=True, cap_end=True, mat_idx=0, ref_normal=Vector((0, 0, 1)))

    # 3. Swept D-shaped charcoal trigger guard under the saddle (bottom touches z = 0.000 cleanly!):
    guard_pts = [
        Vector((0.061, 0.0, 0.0140)),
        Vector((0.065, 0.0, 0.0068)),
        Vector((0.072, 0.0, 0.0032)),
        Vector((0.085, 0.0, 0.0028)),
        Vector((0.099, 0.0, 0.0034)),
        Vector((0.107, 0.0, 0.0078)),
        Vector((0.112, 0.0, 0.0150)),
    ]
    guard_rad = [0.0030, 0.0029, 0.0028, 0.0028, 0.0028, 0.0029, 0.0031]
    sweep_tube(bm, guard_pts, guard_rad, sides=12, cap_start=True, cap_end=True, mat_idx=1, ref_normal=Vector((0, 1, 0)))

    # 4. Contoured curved squeeze trigger nestled inside the D-guard + top thumb latch switch:
    trig_pts = [
        Vector((0.088, 0.0, 0.0165)),
        Vector((0.084, 0.0, 0.0115)),
        Vector((0.086, 0.0, 0.0072)),
    ]
    sweep_tube(bm, trig_pts, [0.0038, 0.0036, 0.0028], sides=10, cap_start=True, cap_end=True, mat_idx=1, ref_normal=Vector((0, 1, 0)))

    latch_pts = [Vector((0.076, 0.0, 0.0346)), Vector((0.084, 0.0, 0.0354)), Vector((0.092, 0.0, 0.0346))]
    sweep_tube(bm, latch_pts, [0.0032, 0.0038, 0.0032], sides=10, cap_start=True, cap_end=True, mat_idx=1, ref_normal=Vector((0, 0, 1)))

    # 5. Oval butane sight-gauge bezel & amber fuel window on both flanks (+Y and -Y):
    for ys in (-1.0, 1.0):
        bezel_pts = [Vector((0.036, ys * 0.0114, 0.0160)), Vector((0.054, ys * 0.0112, 0.0172))]
        sweep_tube(bm, bezel_pts, [0.0038, 0.0036], sides=10, cap_start=True, cap_end=True, mat_idx=1, ref_normal=Vector((0, 0, 1)))
        win_pts = [Vector((0.038, ys * 0.0122, 0.0161)), Vector((0.052, ys * 0.0120, 0.0171))]
        sweep_tube(bm, win_pts, [0.0024, 0.0023], sides=10, cap_start=True, cap_end=True, mat_idx=4, ref_normal=Vector((0, 0, 1)))

    # 6. Stepped charcoal barrel collar + brushed chrome steel wand + vented gunmetal tip shroud along +X:
    def lathe_x(profile_xr: list[tuple[float, float]], z_c: float, sides: int, mat_i: int) -> set:
        before = set(bm.faces)
        rings = []
        for x, r in profile_xr:
            if r <= 1e-5:
                rings.append([bm.verts.new(Vector((x, 0.0, z_c)))])
            else:
                ring = []
                for s in range(sides):
                    ang = 2.0 * math.pi * s / sides
                    ring.append(bm.verts.new(Vector((x, math.cos(ang) * r, z_c + math.sin(ang) * r))))
                rings.append(ring)
        for i in range(len(profile_xr) - 1):
            r0, r1 = rings[i], rings[i + 1]
            if len(r0) == 1 and len(r1) > 1:
                for s in range(sides):
                    sn = (s + 1) % sides
                    bm.faces.new((r0[0], r1[sn], r1[s])).material_index = mat_i
            elif len(r1) == 1 and len(r0) > 1:
                for s in range(sides):
                    sn = (s + 1) % sides
                    bm.faces.new((r0[s], r0[sn], r1[0])).material_index = mat_i
            else:
                for s in range(sides):
                    sn = (s + 1) % sides
                    bm.faces.new((r0[s], r0[sn], r1[sn], r1[s])).material_index = mat_i
        return set(bm.faces) - before

    # Fluted charcoal nose collar (x = 0.119..0.132)
    lathe_x([
        (0.1190, 0.0000),
        (0.1190, 0.0098),
        (0.1235, 0.0096),
        (0.1245, 0.0086),
        (0.1285, 0.0086),
        (0.1295, 0.0076),
        (0.1320, 0.0074),
        (0.1320, 0.0000),
    ], 0.0210, 18, 1)

    # Brushed chrome steel wand (x = 0.1315..0.2220)
    lathe_x([
        (0.1315, 0.0000),
        (0.1315, 0.0052),
        (0.2220, 0.0051),
        (0.2220, 0.0000),
    ], 0.0210, 18, 2)

    # Vented gunmetal ignition nozzle shroud (x = 0.2215..0.2400) with dark flame port & vent grooves
    shroud_faces = lathe_x([
        (0.2215, 0.0000),
        (0.2215, 0.0057),
        (0.2265, 0.0057),
        (0.2272, 0.0049),
        (0.2292, 0.0049),
        (0.2299, 0.0057),
        (0.2335, 0.0056),
        (0.2342, 0.0048),
        (0.2360, 0.0048),
        (0.2367, 0.0055),
        (0.2395, 0.0050),
        (0.2400, 0.0032),
        (0.2375, 0.0028),
        (0.2375, 0.0000),
    ], 0.0210, 18, 3)
    for f in shroud_faces:
        c = f.calc_center_median()
        r_yz = math.hypot(c.y, c.z - 0.0210)
        if (0.2270 < c.x < 0.2295 and r_yz < 0.0052) or (0.2340 < c.x < 0.2362 and r_yz < 0.0051) or (c.x > 0.2370 and r_yz < 0.0033):
            f.material_index = 1

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new('grill_lighter')
    for m in mats:
        me.materials.append(m)
    bm.to_mesh(me)
    bm.free()
    bpy.context.scene.collection.objects.link(bpy.data.objects.new('grill_lighter', me))
    export_glb('grill_lighter.glb')


# ---------- 12. Brushed Steel Kitchen Saucepan ----------
def build_saucepan() -> None:
    clear_scene()
    mats = [
        make_mat('steel_outer', '#C9D2D8'),  # 0: brushed stainless pot exterior
        make_mat('steel_inner', '#98A2AA'),  # 1: recessed pot interior
        make_mat('handle_black', '#262428'), # 2: long phenolic handle
    ]
    bm = bmesh.new()
    profile = [
        (0.000, 0.000),
        (0.084, 0.000),
        (0.088, 0.006),
        (0.090, 0.092),
        (0.094, 0.096),
        (0.091, 0.099),
        (0.083, 0.096),
        (0.081, 0.010),
        (0.000, 0.009),
    ]
    before_f = set(bm.faces)
    lathe(bm, profile, Vector((0, 0, 0)), sides=22, mat_idx=0)
    for f in set(bm.faces) - before_f:
        c = f.calc_center_median()
        if (f.normal.z > 0.4 and c.z < 0.02 and math.hypot(c.x, c.y) < 0.082) or (f.normal.x * c.x + f.normal.y * c.y < 0 and c.z < 0.094):
            f.material_index = 1
    # Long angled handle extending along +X
    h_pts = [Vector((0.088, 0.0, 0.076)), Vector((0.155, 0.0, 0.086)), Vector((0.245, 0.0, 0.098))]
    sweep_tube(bm, h_pts, [0.009, 0.011, 0.012], sides=10, cap_start=True, cap_end=True, mat_idx=2)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new('saucepan')
    for m in mats:
        me.materials.append(m)
    bm.to_mesh(me)
    bm.free()
    bpy.context.scene.collection.objects.link(bpy.data.objects.new('saucepan', me))
    export_glb('saucepan.glb')


# ---------- 13. Rounded Pastel Bar of Bath Soap ----------
def build_soap_bar() -> None:
    clear_scene()
    mats = [make_mat('soap_pink', '#F49AC1')]
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=0.5)
    for v in bm.verts:
        # Superellipsoid pillow shape: 9.6 cm x 5.8 cm x 2.8 cm
        sx = math.copysign(abs(v.co.x * 2.0) ** 0.72, v.co.x) * 0.048
        sy = math.copysign(abs(v.co.y * 2.0) ** 0.72, v.co.y) * 0.029
        sz = math.copysign(abs(v.co.z * 2.0) ** 0.78, v.co.z) * 0.014 + 0.014
        v.co = Vector((sx, sy, sz))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new('soap_bar')
    me.materials.append(mats[0])
    bm.to_mesh(me)
    bm.free()
    bpy.context.scene.collection.objects.link(bpy.data.objects.new('soap_bar', me))
    export_glb('soap_bar.glb')


# ---------- 14. Carpenter's Hand Saw (real teeth, both faces, closed wooden handle with a grip hole) ----------
def build_hand_saw() -> None:
    """A hand saw as it hangs on a pegboard: blade down, handle up, flat in the x-z plane, y its
    thickness. Every part is a closed solid: a steel blade 2.4 mm thick whose teeth are cut into its
    outline, a wooden handle with a grip hole right through it (the hook goes through the hole, whose
    top is at z = 0.595), and three brass rivets through the handle's cheek and the blade's heel."""
    clear_scene()
    mats = [
        make_mat('saw_steel', '#B8C2C8'),   # 0: the blade
        make_mat('saw_wood', '#B5763A'),    # 1: the handle
        make_mat('saw_brass', '#C9A43A'),   # 2: the rivets
    ]
    bm = bmesh.new()

    # The blade's outline, seen from the front (-y): up the toothed edge, across the heel (hidden in
    # the handle), down the straight back, and along the narrow toe.
    teeth, pitch, first = 40, 0.0115, 0.012
    outline = [(-0.053, 0.0)]
    for i in range(teeth):
        outline += [(-0.053, first + i * pitch), (-0.060, first + (i + 0.7) * pitch)]   # each tooth leans toward the toe: it cuts on the push
    outline += [(-0.053, first + teeth * pitch), (-0.053, 0.535), (0.060, 0.535), (-0.005, 0.0)]
    half = 0.0012
    front = [bm.verts.new(Vector((x, -half, z))) for x, z in outline]
    back = [bm.verts.new(Vector((x, half, z))) for x, z in outline]
    n = len(outline)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((front[i], front[j], back[j], back[i])).material_index = 0
    # The two faces, cut into triangles by hand. Each tooth is one triangle on the edge of the body, and
    # the body is a fan from the heel's back corner over the points along the toothed edge. Left to a
    # triangulator, the tooth roots (all on one straight line) gave triangles with no area, which have
    # no facing, so the ink drew every one of their edges: a black fan across the blade.
    corner, roots = n - 2, [0] + list(range(1, 2 * teeth + 2, 2)) + [n - 3]   # roots run toe to heel along x = -0.053
    tris = [(corner, n - 1, 0)] + [(corner, a, b) for a, b in zip(roots, roots[1:])]
    tris += [(2 * i + 1, 2 * i + 2, 2 * i + 3) for i in range(teeth)]
    for side in (front, back):
        for a, b, c in tris:
            bm.faces.new((side[a], side[b], side[c])).material_index = 0

    # The handle: a ring of wood round the grip hole. Its outside and the hole are each an oval drawn
    # from the same angles, so the two faces are bands of quads between them. The edges are eased.
    def oval(cx: float, cz: float, a: float, b: float, y: float, grow: float) -> list:
        ring = []
        for k in range(28):
            t = 2 * math.pi * k / 28
            c, s_ = math.cos(t), math.sin(t)
            ring.append(bm.verts.new(Vector((cx + (a + grow) * math.copysign(abs(c) ** 0.6, c), y,
                                             cz + (b + grow) * math.copysign(abs(s_) ** 0.6, s_)))))
        return ring

    thick, ease = 0.011, 0.003
    outer = [oval(0.0, 0.565, 0.070, 0.062, y, g) for y, g in ((-thick, -ease), (-thick + ease, 0.0), (thick - ease, 0.0), (thick, -ease))]
    inner = [oval(0.0, 0.571, 0.040, 0.024, y, g) for y, g in ((-thick, ease), (-thick + ease, 0.0), (thick - ease, 0.0), (thick, ease))]
    for rings in (outer, inner):
        for r in range(3):
            for k in range(28):
                j = (k + 1) % 28
                bm.faces.new((rings[r][k], rings[r][j], rings[r + 1][j], rings[r + 1][k])).material_index = 1
    for r in (0, 3):   # the two faces
        for k in range(28):
            j = (k + 1) % 28
            bm.faces.new((outer[r][k], outer[r][j], inner[r][j], inner[r][k])).material_index = 1

    # Three brass rivets through the cheek, a little proud of both faces.
    for x in (-0.036, 0.0, 0.036):
        made = bmesh.ops.create_cone(bm, cap_ends=True, segments=12, radius1=0.006, radius2=0.006, depth=2 * thick + 0.002,
                                     matrix=Matrix.Translation((x, 0.0, 0.521)) @ Matrix.Rotation(math.pi / 2, 4, 'X'))['verts']
        for f in {f for v in made for f in v.link_faces}:
            f.material_index = 2

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new('hand_saw')
    for m in mats:
        me.materials.append(m)
    bm.to_mesh(me)
    bm.free()
    bpy.context.scene.collection.objects.link(bpy.data.objects.new('hand_saw', me))
    export_glb('hand_saw.glb')


# ---------- 15. Homer's Simpsons-Style Crimson Kettle Barbecue Grill + Hooked Lid ----------
def build_barbecue() -> None:
    """Homer's iconic crimson-red porcelain-enamel hemispherical kettle BBQ grill (z = 0..0.92 m):
    thick hollow crimson outer / soot-black inner kettle bowl with rolled chrome rim (z = 0.80 m, r = 0.378 m),
    wooden side handles on chrome U-brackets, 3 tubular steel legs with front white rubber foot cap and two
    chunky whitewall rear wheels, triangular wire lower rack, suspended aluminum ash-catcher saucer, plus a
    separate loose domed crimson lid (chrome rim, daisy-wheel damper vent, and wooden arch handle) hanging
    cleanly on the south (-Y) rim hook so the open kettle bowl is 100% unobstructed from above."""
    clear_scene()
    mats = [
        make_mat('kettle_red', '#C93328'),     # 0: Simpsons crimson-red porcelain enamel
        make_mat('kettle_dark', '#232126'),    # 1: matte soot-black inner bowl/lid & rubber tires
        make_mat('chrome_steel', '#D6DEE4'),   # 2: rolled chrome rims, legs, rack, brackets & vent
        make_mat('ash_silver', '#BAC4CC'),     # 3: aluminum ash-catcher pan & lower damper hub
        make_mat('handle_wood', '#B8783C'),    # 4: turned redwood side & lid grip handles
        make_mat('wheel_white', '#F4F0E4'),    # 5: whitewall wheel hubs & front leg rubber cap
    ]
    bm = bmesh.new()

    # 1. Thick-walled hemispherical kettle bowl centered at (0, 0), rim at z = 0.804 m:
    bowl_profile = []
    # Outer crimson hemisphere from (0, 0.496) up to (0.366, 0.788)
    n_hemi = 9
    for k in range(n_hemi + 1):
        ang = 0.5 * math.pi * (k / n_hemi)
        r = math.sin(ang) * 0.366
        z = 0.788 - math.cos(ang) * 0.292
        bowl_profile.append((r, z))
    # Rolled chrome steel rim lip
    bowl_profile += [
        (0.378, 0.793),
        (0.378, 0.805),
        (0.364, 0.808),
        (0.349, 0.802),
    ]
    # Inner soot-dark bowl wall curving smoothly down to inner bottom (0, 0.514)
    for k in range(n_hemi, -1, -1):
        ang = 0.5 * math.pi * (k / n_hemi)
        r = math.sin(ang) * 0.348
        z = 0.788 - math.cos(ang) * 0.274
        bowl_profile.append((r, z))

    bowl_before = set(bm.faces)
    lathe(bm, bowl_profile, Vector((0, 0, 0)), sides=28, mat_idx=0)
    for f in set(bm.faces) - bowl_before:
        c = f.calc_center_median()
        r_xy = math.hypot(c.x, c.y)
        if c.z > 0.789 and r_xy > 0.347:
            f.material_index = 2
        elif (f.normal.x * c.x + f.normal.y * c.y < 0.0 and c.z < 0.800) or (f.normal.z > 0.45 and c.z < 0.58):
            f.material_index = 1

    # Lower bowl aluminum vent/damper hub (z = 0.478..0.502)
    lathe(bm, [
        (0.000, 0.478),
        (0.082, 0.478),
        (0.090, 0.484),
        (0.090, 0.502),
        (0.000, 0.502),
    ], Vector((0, 0, 0)), sides=20, mat_idx=3)

    # 2. East (+X) and West (-X) wooden side handles on chrome steel U-brackets + south lid hook tab:
    for xs in (-1.0, 1.0):
        for ys in (-1.0, 1.0):
            brk = [
                Vector((xs * 0.352, ys * 0.060, 0.752)),
                Vector((xs * 0.392, ys * 0.060, 0.756)),
                Vector((xs * 0.422, ys * 0.060, 0.756)),
            ]
            sweep_tube(bm, brk, [0.0055, 0.0055, 0.0050], sides=10, cap_start=True, cap_end=True, mat_idx=2, ref_normal=Vector((0, 0, 1)))
        grip = [
            Vector((xs * 0.424, -0.078, 0.756)),
            Vector((xs * 0.424, -0.068, 0.756)),
            Vector((xs * 0.424,  0.000, 0.756)),
            Vector((xs * 0.424,  0.068, 0.756)),
            Vector((xs * 0.424,  0.078, 0.756)),
        ]
        sweep_tube(bm, grip, [0.0115, 0.0148, 0.0158, 0.0148, 0.0115], sides=14, cap_start=True, cap_end=True, mat_idx=4, ref_normal=Vector((1, 0, 0)))

    # Small chrome rim hook tab on the south (-Y) rim (staying strictly at y >= -0.378!)
    hook_pts = [
        Vector((0.0, -0.355, 0.796)),
        Vector((0.0, -0.376, 0.796)),
        Vector((0.0, -0.376, 0.774)),
    ]
    sweep_tube(bm, hook_pts, [0.0055, 0.0055, 0.0050], sides=10, cap_start=True, cap_end=True, mat_idx=2, ref_normal=Vector((1, 0, 0)))

    # 3. Three tubular steel legs + front white rubber foot cap + rear axle & 2 whitewall wheels:
    front_top = Vector((0.0, 0.195, 0.545))
    front_bot = Vector((0.0, 0.305, 0.026))
    sweep_tube(bm, [front_top, front_bot], [0.0145, 0.0140], sides=14, cap_start=True, cap_end=True, mat_idx=2)
    lathe(bm, [
        (0.000, 0.000),
        (0.0175, 0.000),
        (0.0190, 0.004),
        (0.0185, 0.030),
        (0.000, 0.030),
    ], Vector((0.0, 0.305, 0.0)), sides=16, mat_idx=5)

    for xs in (-1.0, 1.0):
        r_top = Vector((xs * 0.175, -0.145, 0.545))
        r_bot = Vector((xs * 0.245, -0.250, 0.085))
        sweep_tube(bm, [r_top, r_bot], [0.0145, 0.0140], sides=14, cap_start=True, cap_end=True, mat_idx=2)

    # Rear steel axle rod
    sweep_tube(bm, [Vector((-0.298, -0.250, 0.085)), Vector((0.298, -0.250, 0.085))], [0.0085, 0.0085],
               sides=12, cap_start=True, cap_end=True, mat_idx=2, ref_normal=Vector((0, 0, 1)))

    # Two chunky cartoon BBQ wheels revolved around X at (+-0.275, -0.250, 0.085), r = 0.085 (touches z = 0.000!)
    def add_wheel(cx: float) -> None:
        wsides = 24
        # (dx, r) profile around X axis
        wprof = [
            (-0.020, 0.000),
            (-0.020, 0.017),
            (-0.018, 0.018),
            (-0.018, 0.053),
            (-0.019, 0.055),
            (-0.019, 0.079),
            (-0.015, 0.085),
            ( 0.015, 0.085),
            ( 0.019, 0.079),
            ( 0.019, 0.055),
            ( 0.018, 0.053),
            ( 0.018, 0.018),
            ( 0.020, 0.017),
            ( 0.020, 0.000),
        ]
        before = set(bm.faces)
        rings = []
        for dx, r in wprof:
            if r <= 1e-5:
                rings.append([bm.verts.new(Vector((cx + dx, -0.250, 0.085)))])
            else:
                ring = []
                for s in range(wsides):
                    ang = 2.0 * math.pi * s / wsides
                    ring.append(bm.verts.new(Vector((cx + dx, -0.250 + math.cos(ang) * r, 0.085 + math.sin(ang) * r))))
                rings.append(ring)
        for i in range(len(wprof) - 1):
            r0, r1 = rings[i], rings[i + 1]
            if len(r0) == 1 and len(r1) > 1:
                for s in range(wsides):
                    sn = (s + 1) % wsides
                    bm.faces.new((r0[0], r1[sn], r1[s])).material_index = 2
            elif len(r1) == 1 and len(r0) > 1:
                for s in range(wsides):
                    sn = (s + 1) % wsides
                    bm.faces.new((r0[s], r0[sn], r1[0])).material_index = 2
            else:
                for s in range(wsides):
                    sn = (s + 1) % wsides
                    bm.faces.new((r0[s], r0[sn], r1[sn], r1[s])).material_index = 1
        for f in set(bm.faces) - before:
            c = f.calc_center_median()
            rr = math.hypot(c.y + 0.250, c.z - 0.085)
            if rr < 0.0185:
                f.material_index = 2
            elif rr < 0.054:
                f.material_index = 5

    add_wheel(-0.275)
    add_wheel(0.275)

    # 4. Triangular steel wire lower storage rack at z = 0.165 m + 4 cross wires:
    z_rack = 0.165
    t_rack = (z_rack - 0.026) / (0.545 - 0.026)
    p_fn = front_bot.lerp(front_top, t_rack)
    t_rear = (z_rack - 0.085) / (0.545 - 0.085)
    p_rl = Vector((-0.245, -0.250, 0.085)).lerp(Vector((-0.175, -0.145, 0.545)), t_rear)
    p_rr = Vector(( 0.245, -0.250, 0.085)).lerp(Vector(( 0.175, -0.145, 0.545)), t_rear)
    for a, b_pt in ((p_fn, p_rl), (p_rl, p_rr), (p_rr, p_fn)):
        sweep_tube(bm, [a, b_pt], [0.0060, 0.0060], sides=10, cap_start=True, cap_end=True, mat_idx=2, ref_normal=Vector((0, 0, 1)))
    for frac in (0.22, 0.42, 0.62, 0.80):
        wl = p_rl.lerp(p_fn, frac)
        wr = p_rr.lerp(p_fn, frac)
        sweep_tube(bm, [wl, wr], [0.0042, 0.0042], sides=8, cap_start=True, cap_end=True, mat_idx=2, ref_normal=Vector((0, 0, 1)))

    # 5. Suspended aluminum ash-catcher saucer pan at z = 0.420 m + 3 hanger clips:
    lathe(bm, [
        (0.000, 0.415),
        (0.165, 0.417),
        (0.194, 0.436),
        (0.198, 0.440),
        (0.190, 0.441),
        (0.162, 0.423),
        (0.000, 0.421),
    ], Vector((0, 0, 0)), sides=24, mat_idx=3)
    for sx, sy in ((0.0, 0.188), (-0.162, -0.100), (0.162, -0.100)):
        sweep_tube(bm, [Vector((sx, sy, 0.432)), Vector((sx * 1.04, sy * 1.04, 0.565))], [0.0042, 0.0042],
                   sides=8, cap_start=True, cap_end=True, mat_idx=2)

    # 6. Separate loose domed crimson-red `barbecue lid` island hooked neatly on the south (-Y) rim!
    # Built in lid-local space first, then rotated +78 deg around X and translated to (0.0, -0.468, 0.545)
    # so every lid vertex has y <= -0.389 (clean 11 mm gap from the grill's y >= -0.378!).
    lid_vert_start = len(bm.verts)
    lid_profile = [
        (0.350, 0.004),
        (0.365, -0.002),
        (0.378, 0.000),
        (0.378, 0.012),
        (0.366, 0.016),
    ]
    n_dome = 9
    for k in range(1, n_dome + 1):
        ang = 0.5 * math.pi * (k / n_dome)
        r = math.cos(ang) * 0.366
        z = 0.016 + math.sin(ang) * 0.168
        lid_profile.append((r, z))
    for k in range(n_dome, -1, -1):
        ang = 0.5 * math.pi * (k / n_dome)
        r = math.cos(ang) * 0.350
        z = 0.004 + math.sin(ang) * 0.164
        lid_profile.append((r, z))

    lid_before = set(bm.faces)
    lathe(bm, lid_profile, Vector((0, 0, 0)), sides=28, mat_idx=0)
    for f in set(bm.faces) - lid_before:
        c = f.calc_center_median()
        r_xy = math.hypot(c.x, c.y)
        if c.z < 0.017 and r_xy > 0.352:
            f.material_index = 2
        elif (f.normal.x * c.x + f.normal.y * c.y < 0.0 and r_xy < 0.356) or (f.normal.z < -0.35 and c.z > 0.02):
            f.material_index = 1

    # Lid chrome 4-hole daisy-wheel damper disc on the upper slope (y_l = -0.145, z_l = 0.168)
    vent_before = set(bm.faces)
    lathe(bm, [
        (0.000, 0.155),
        (0.046, 0.155),
        (0.048, 0.175),
        (0.036, 0.176),
        (0.000, 0.176),
    ], Vector((0.0, -0.140, 0.0)), sides=16, mat_idx=2)
    for f in set(bm.faces) - vent_before:
        c = f.calc_center_median()
        if c.z > 0.174 and 0.014 < math.hypot(c.x, c.y + 0.140) < 0.036:
            ang_v = math.atan2(c.y + 0.140, c.x) % (0.5 * math.pi)
            if 0.35 < ang_v < 1.15:
                f.material_index = 1

    # Lid top arch handle (chrome brackets + warm wooden grip bar)
    for xs in (-1.0, 1.0):
        lbrk = [
            Vector((xs * 0.068, 0.0, 0.176)),
            Vector((xs * 0.068, 0.0, 0.214)),
            Vector((xs * 0.068, 0.0, 0.228)),
        ]
        sweep_tube(bm, lbrk, [0.0060, 0.0058, 0.0052], sides=10, cap_start=True, cap_end=True, mat_idx=2, ref_normal=Vector((0, 1, 0)))
    lgrip = [
        Vector((-0.082, 0.0, 0.228)),
        Vector((-0.070, 0.0, 0.228)),
        Vector(( 0.000, 0.0, 0.228)),
        Vector(( 0.070, 0.0, 0.228)),
        Vector(( 0.082, 0.0, 0.228)),
    ]
    sweep_tube(bm, lgrip, [0.0115, 0.0150, 0.0160, 0.0150, 0.0115], sides=14, cap_start=True, cap_end=True, mat_idx=4, ref_normal=Vector((0, 1, 0)))

    bm.verts.ensure_lookup_table()
    lid_verts = bm.verts[lid_vert_start:]
    lid_xf = Matrix.Translation((0.0, -0.468, 0.545)) @ Matrix.Rotation(math.radians(78.0), 4, 'X')
    bmesh.ops.transform(bm, matrix=lid_xf, verts=lid_verts)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new('barbecue')
    for m in mats:
        me.materials.append(m)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:   # smooth so GLTF export keeps connected pieces joined for spec split "pieces"
        p.use_smooth = True
    bpy.context.scene.collection.objects.link(bpy.data.objects.new('barbecue', me))
    export_glb('barbecue.glb')


# ---------- 16. Chunky Cartoon TV Remote (the TV room's; godot/lib/remote_control.gd adds its buttons) ----------
# Lying flat along X with its front end (the infrared window) at -X: 0.20 m long, 0.056 m wide at the head,
# narrowing to 0.046 m at the tail you hold, 0.024 m thick. Its top is flat, so the buttons sit level on it;
# every edge is rounded off, in steps small enough that the only ink line round the body is its outline.
def build_tv_remote() -> None:
    clear_scene()
    mats = [make_mat('remote_plum', '#3B3640'), make_mat('remote_window', '#7A1E2A')]
    length, thick, edge = 0.200, 0.024, 0.006   # edge: the radius every edge is rounded to
    head, tail = 0.028, 0.023                    # half-widths
    sides, steps = 64, 5                         # points round the outline, steps round each edge

    def half_width(x: float) -> float:   # full width over the buttons, then easing in to the tail
        t = min(max((x + 0.04) / 0.14, 0.0), 1.0)
        return head + (tail - head) * t * t * (3.0 - 2.0 * t)

    # The top's outline (a squircle: straight sides, rounded ends), then the edge rounds out from it by `edge`.
    inner = []
    for i in range(sides):
        a = 2.0 * math.pi * i / sides
        c, s = math.cos(a), math.sin(a)
        x = math.copysign(abs(c) ** 0.4, c) * (length / 2 - edge)
        inner.append(Vector((x, math.copysign(abs(s) ** 0.4, s) * (half_width(x) - edge))))
    out = []
    for i in range(sides):   # outward, square to the outline
        d = inner[(i + 1) % sides] - inner[i - 1]
        out.append(Vector((d.y, -d.x)).normalized())
    profile = [(math.cos(t), thick - edge + edge * math.sin(t)) for t in
               (math.pi / 2 * (1 - k / steps) for k in range(steps + 1))]       # top edge: from the top round to the side
    profile += [(math.cos(t), edge + edge * math.sin(t)) for t in
                (-math.pi / 2 * k / steps for k in range(steps + 1))]           # bottom edge: from the side round under
    bm = bmesh.new()
    rings = [[bm.verts.new((p.x + n.x * edge * o, p.y + n.y * edge * o, z)) for o, z in profile]
             for p, n in zip(inner, out)]
    for i in range(sides):
        a, b = rings[i], rings[(i + 1) % sides]
        for j in range(len(profile) - 1):
            bm.faces.new((a[j], b[j], b[j + 1], a[j + 1]))
    for cap in (bm.faces.new([r[0] for r in rings]), bm.faces.new([r[-1] for r in reversed(rings)])):
        bmesh.ops.poke(bm, faces=[cap])   # a fan from the middle, not long slivers across the top
    # The infrared window: a dark red lens set into the front end.
    add_box(bm, (-length / 2 - 0.0004, -0.010, 0.008), (-length / 2 + 0.004, 0.010, 0.016), mat_idx=1)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new('tv_remote')
    for m in mats:
        me.materials.append(m)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = p.material_index == 0
    bpy.context.scene.collection.objects.link(bpy.data.objects.new('tv_remote', me))
    export_glb('tv_remote.glb')


# blender -b --python tools/blender/make_hero_models.py -- tv_remote   makes just that one
if __name__ == '__main__':
    ONLY = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    for build in (build_saxophone, build_rubber_duck, build_mug, build_bowl, build_sheet_music, build_wrench,
                  build_spirit_level, build_tape_measure, build_trash_can, build_trash_can_lined, build_trash_lid, build_lighter_fluid, build_grill_lighter,
                  build_saucepan, build_soap_bar, build_hand_saw, build_barbecue, build_tv_remote, build_hairbrush):
        if not ONLY or build.__name__[len('build_'):] in ONLY:
            build()
