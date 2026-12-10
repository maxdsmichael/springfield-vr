"""Clean-room procedural prop builder for zero-asset standalone builds (`python tools/build.py --clean`).

When a user builds Springfield VR without *The Simpsons Game* (2007) archives — or downloads the prepacked
0-asset Quest 3 APK — every room in the house still builds at real-world scale with working doors, drawers,
appliances, piano, TV, faucets, showers, car doors, garden hose, tools and blank wooden picture frames.
Zero proprietary meshes or textures are read or embedded. Users can drop their own pictures, episodes and
music into the runtime `media/` folder later without rebuilding the APK.
"""
import math
import bmesh
import bpy
from mathutils import Matrix, Vector

# Physical outer bounding-box sizes [x, y, z] in room metres for props that otherwise read their size from
# the game archive, keeping tabletop heights, split part boxes and room size checks exact.
CLEAN_SIZES = {
  "tv-room/rug": [
    1.8,
    2.6,
    0.004
  ],
  "tv-room/tv": [
    0.608,
    0.9,
    1.214
  ],
  "tv-room/sailboat picture": [
    0.062,
    0.9,
    0.75
  ],
  "tv-room/side table with lamp and phone": [
    0.5,
    0.434,
    0.983
  ],
  "tv-room/magazine rack": [
    0.292,
    0.386,
    0.4
  ],
  "tv-room/floor lamp": [
    0.409,
    0.86,
    1.6
  ],
  "tv-room/stereo shelf": [
    1.4,
    0.365,
    0.981
  ],
  "tv-room/speaker left": [
    0.309,
    0.326,
    0.55
  ],
  "tv-room/speaker right": [
    0.308,
    0.326,
    0.55
  ],
  "tv-room/window frame and curtains": [
    2.5,
    0.14,
    1.68
  ],
  "tv-room/patio door": [
    1.25,
    0.1,
    2.3
  ],
  "tv-room/doormat": [
    0.9,
    0.628,
    0.013
  ],
  "tv-room/plant": [
    0.654,
    0.586,
    1.1
  ],
  "tv-room/walker": [
    0.534,
    0.536,
    0.5
  ],
  "tv-room/portrait homer": [
    0.02,
    0.319,
    0.4
  ],
  "tv-room/portrait marge": [
    0.02,
    0.319,
    0.4
  ],
  "tv-room/ceiling light": [
    0.45,
    0.45,
    0.162
  ],
  "tv-room/air vent": [
    0.032,
    0.3,
    0.101
  ],
  "tv-room/light switch": [
    0.083,
    0.054,
    0.115
  ],
  "tv-room/outlet west": [
    0.031,
    0.076,
    0.115
  ],
  "tv-room/outlet south": [
    0.076,
    0.031,
    0.115
  ],
  "kitchen/table": [
    1.2,
    1.2,
    0.75
  ],
  "kitchen/chair south": [
    0.46,
    0.5,
    0.86
  ],
  "kitchen/chair west": [
    0.46,
    0.46,
    0.86
  ],
  "kitchen/chair east": [
    0.46,
    0.46,
    0.86
  ],
  "kitchen/chair north": [
    0.46,
    0.5,
    0.86
  ],
  "kitchen/high chair": [
    0.441,
    0.478,
    0.95
  ],
  "kitchen/fridge": [
    0.8,
    0.82,
    2.05
  ],
  "kitchen/stove": [
    0.76,
    0.64,
    1.3
  ],
  "kitchen/range hood": [
    0.76,
    0.5,
    0.12
  ],
  "kitchen/sink and tap": [
    0.8,
    0.4,
    0.282
  ],
  "kitchen/window frame and curtains": [
    1.16,
    0.14,
    1.17
  ],
  "kitchen/display cabinet": [
    0.9,
    0.4,
    1.9
  ],
  "kitchen/hanging lamp": [
    0.5,
    0.5,
    0.733
  ],
  "kitchen/hanging fruit basket": [
    0.3,
    0.296,
    0.669
  ],
  "kitchen/sunburst clock": [
    0.02,
    0.397,
    0.35
  ],
  "kitchen/toaster": [
    0.28,
    0.343,
    0.154
  ],
  "kitchen/dish rack": [
    0.42,
    0.324,
    0.171
  ],
  "kitchen/blender": [
    0.181,
    0.172,
    0.32
  ],
  "kitchen/microwave": [
    0.252,
    0.4,
    0.243
  ],
  "kitchen/coffee maker": [
    0.191,
    0.215,
    0.26
  ],
  "kitchen/paper towel": [
    0.3,
    0.117,
    0.216
  ],
  "kitchen/light switch": [
    0.083,
    0.054,
    0.115
  ],
  "living-room/piano": [
    0.62,
    1.5,
    1.2
  ],
  "living-room/piano bench": [
    0.38,
    0.76,
    0.5
  ],
  "living-room/fireplace": [
    0.642,
    1.45,
    1.2
  ],
  "living-room/fireplace tools": [
    0.293,
    0.322,
    0.75
  ],
  "living-room/photo marge": [
    0.197,
    0.22,
    0.24
  ],
  "living-room/photo aunts": [
    0.092,
    0.418,
    0.24
  ],
  "living-room/photo lisa": [
    0.197,
    0.22,
    0.24
  ],
  "living-room/photo piano south": [
    0.179,
    0.215,
    0.26
  ],
  "living-room/photo piano north": [
    0.191,
    0.204,
    0.26
  ],
  "living-room/armchair": [
    1.128,
    1.128,
    0.95
  ],
  "living-room/standing lamp": [
    0.786,
    0.642,
    1.6
  ],
  "living-room/bay curtains": [
    3.0,
    0.176,
    2.25
  ],
  "living-room/ceiling lamp": [
    0.45,
    0.45,
    0.162
  ],
  "living-room/light switch": [
    0.054,
    0.083,
    0.115
  ],
  "dining-room/rug": [
    2.1,
    3.2,
    0.009
  ],
  "dining-room/table": [
    0.95,
    1.8,
    0.75
  ],
  "dining-room/dining chair west south": [
    0.44,
    0.46,
    0.95
  ],
  "dining-room/dining chair west north": [
    0.44,
    0.46,
    0.95
  ],
  "dining-room/dining chair east south": [
    0.44,
    0.46,
    0.95
  ],
  "dining-room/dining chair east north": [
    0.44,
    0.46,
    0.95
  ],
  "dining-room/dining chair north": [
    0.44,
    0.46,
    0.95
  ],
  "dining-room/dining chair south": [
    0.44,
    0.46,
    0.95
  ],
  "dining-room/dining candlestick south": [
    0.067,
    0.067,
    0.33
  ],
  "dining-room/dining candlestick north": [
    0.065,
    0.065,
    0.33
  ],
  "dining-room/hutch carafe": [
    0.1,
    0.1,
    0.235
  ],
  "dining-room/hutch": [
    1.15,
    0.38,
    1.3
  ],
  "dining-room/ceiling chandelier": [
    0.14,
    0.14,
    0.051
  ],
  "dining-room/dimmer": [
    0.054,
    0.083,
    0.115
  ],
  "garage/garage door opener": [
    0.008,
    0.08,
    0.12
  ],
  "garage/ceiling bulb": [
    0.1,
    0.1,
    0.015
  ],
  "garage/marges car": [
    1.95,
    4.9,
    1.45
  ],
  "garage/workbench": [
    0.72,
    1.9,
    2.0
  ],
  "garage/pegboard": [
    1.2,
    0.082,
    0.752
  ],
  "garage/garden tool rack": [
    0.159,
    1.178,
    1.55
  ],
  "garage/barbecue": [
    0.962,
    1.178,
    0.95
  ],
  "garage/garden hose": [
    0.313,
    0.632,
    0.8
  ],
  "basement/ceiling light": [
    0.11,
    0.11,
    0.04
  ],
  "basement/washer": [
    0.64,
    0.64,
    0.02
  ],
  "basement/dryer": [
    0.69,
    0.12,
    0.89
  ],
  "basement/furnace": [
    0.75,
    0.68,
    1.45
  ],
  "basement/bench hammer": [
    0.1,
    0.028,
    0.295
  ],
  "basement/box big": [
    0.56,
    0.42,
    0.386
  ],
  "basement/box small": [
    0.44,
    0.34,
    0.306
  ],
  "basement/box tall": [
    0.42,
    0.4,
    0.456
  ],
  "basement/box under bench": [
    0.45,
    0.38,
    0.306
  ],
  "upstairs-hall/side table": [
    0.4,
    0.55,
    0.72
  ],
  "upstairs-hall/rug": [
    1.3,
    0.9,
    0.008
  ],
  "upstairs-hall/photo marge": [
    0.148,
    0.165,
    0.18
  ],
  "upstairs-hall/photo piano": [
    0.138,
    0.165,
    0.2
  ],
  "upstairs-hall/photo lisa": [
    0.148,
    0.165,
    0.18
  ],
  "upstairs-hall/wall pictures": [
    0.006,
    0.007,
    0.01
  ],
  "upstairs-hall/linen closet": [
    0.38,
    0.3,
    0.4
  ],
  "upstairs-hall/ceiling lamp west": [
    0.32,
    0.32,
    0.115
  ],
  "upstairs-hall/ceiling lamp east": [
    0.32,
    0.32,
    0.115
  ],
  "upstairs-hall/light switch": [
    0.054,
    0.083,
    0.115
  ],
  "parents-bedroom/bed": [
    2.15,
    1.65,
    1.12
  ],
  "parents-bedroom/bedside table north": [
    0.45,
    0.55,
    1.22
  ],
  "parents-bedroom/bedside table south": [
    0.45,
    0.55,
    0.593
  ],
  "parents-bedroom/bedside lamp south": [
    0.385,
    0.38,
    0.62
  ],
  "parents-bedroom/alarm clock": [
    0.022,
    0.021,
    0.022
  ],
  "parents-bedroom/hairbrush": [
    0.172,
    0.22,
    0.064
  ],
  "parents-bedroom/vanity mirror": [
    0.7,
    0.025,
    0.7
  ],
  "parents-bedroom/vanity stool": [
    0.497,
    0.481,
    0.46
  ],
  "parents-bedroom/perfume": [
    0.093,
    0.079,
    0.12
  ],
  "parents-bedroom/tissue box": [
    0.12,
    0.12,
    0.12
  ],
  "parents-bedroom/lipstick": [
    0.022,
    0.022,
    0.075
  ],
  "parents-bedroom/closet frame": [
    0.04,
    2.31,
    2.25
  ],
  "parents-bedroom/front curtains": [
    2.3,
    0.12,
    0.2
  ],
  "parents-bedroom/side curtains": [
    0.12,
    2.0,
    0.2
  ],
  "parents-bathroom/tub": [
    0.05,
    0.05,
    0.045
  ],
  "parents-bathroom/shower rail": [
    0.05,
    0.05,
    0.045
  ],
  "parents-bathroom/toilet": [
    0.47,
    0.37,
    0.22
  ],
  "parents-bathroom/mirror cabinet": [
    0.031,
    0.076,
    0.115
  ],
  "parents-bathroom/hairspray": [
    0.05,
    0.05,
    0.207
  ],
  "parents-bathroom/pill bottle": [
    0.044,
    0.044,
    0.088
  ],
  "parents-bathroom/toothpaste": [
    0.035,
    0.172,
    0.03
  ],
  "lisas-room/rug": [
    1.25,
    1.9,
    0.012
  ],
  "lisas-room/bedside table": [
    0.42,
    0.45,
    0.56
  ],
  "lisas-room/bedside lamp": [
    0.27,
    0.27,
    0.42
  ],
  "lisas-room/bed": [
    1.05,
    2.05,
    1.091
  ],
  "lisas-room/desk stool": [
    0.398,
    0.402,
    0.4
  ],
  "lisas-room/desk": [
    0.58,
    1.1,
    0.78
  ],
  "lisas-room/bookcase": [
    0.384,
    1.079,
    1.55
  ],
  "lisas-room/sax case": [
    0.309,
    0.32,
    0.64
  ],
  "lisas-room/music stand": [
    0.425,
    0.53,
    1.15
  ],
  "lisas-room/window frame and curtains": [
    1.66,
    0.14,
    1.48
  ],
  "lisas-room/pony picture": [
    0.031,
    0.55,
    0.392
  ],
  "lisas-room/jazz picture": [
    0.028,
    0.42,
    0.498
  ],
  "lisas-room/jazz fest poster": [
    0.6,
    0.004,
    0.671
  ],
  "lisas-room/light switch": [
    0.083,
    0.054,
    0.115
  ],
  "barts-room/bed": [
    2.05,
    1.05,
    0.951
  ],
  "barts-room/bedside table": [
    0.53,
    0.596,
    0.847
  ],
  "barts-room/bookshelf": [
    1.12,
    0.36,
    1.924
  ],
  "barts-room/bat": [
    0.262,
    0.213,
    0.62
  ],
  "barts-room/chair": [
    0.5,
    0.48,
    0.86
  ],
  "barts-room/desk lamp": [
    0.307,
    0.386,
    0.5
  ],
  "barts-room/corkboard": [
    0.041,
    1.1,
    0.54
  ],
  "barts-room/krusty poster": [
    0.111,
    0.612,
    0.95
  ],
  "barts-room/rocket poster": [
    0.028,
    0.564,
    0.7
  ],
  "barts-room/rad poster": [
    0.05,
    0.9,
    0.642
  ],
  "barts-room/toy box": [
    0.01,
    0.04,
    0.03
  ],
  "barts-room/tank": [
    0.3,
    0.195,
    0.103
  ],
  "barts-room/slingshot": [
    0.094,
    0.059,
    0.24
  ],
  "barts-room/skateboard": [
    0.8,
    0.2,
    0.082
  ],
  "bathroom/bath taps": [
    0.05,
    0.05,
    0.012
  ],
  "bathroom/shower curtain": [
    0.012,
    0.05,
    0.05
  ],
  "bathroom/toilet": [
    0.47,
    0.37,
    0.22
  ],
  "bathroom/sink": [
    0.17,
    0.17,
    0.71
  ],
  "bathroom/mirror cabinet": [
    0.04,
    0.04,
    0.075
  ],
  "maggies-room/crib": [
    0.74,
    1.37,
    1.05
  ],
  "maggies-room/mobile": [
    0.09,
    0.42,
    1.0
  ],
  "maggies-room/changing table": [
    0.5,
    1.3,
    0.9
  ],
  "maggies-room/window frame and curtains": [
    2.35,
    0.14,
    1.44
  ],
  "maggies-room/xylophone": [
    0.4,
    0.202,
    0.1
  ],
  "maggies-room/pacifier": [
    0.046,
    0.071,
    0.036
  ],
  "maggies-room/xylophone mallet": [
    0.208,
    0.03,
    0.03
  ],
  "rumpus-room/ceiling lamp": [
    0.4,
    0.4,
    0.18
  ],
  "rumpus-room/window frame and curtains": [
    2.5,
    0.14,
    1.68
  ],
  "rumpus-room/tv": [
    0.6,
    0.405,
    0.809
  ],
  "rumpus-room/armchair": [
    0.9,
    0.9,
    0.9
  ],
  "rumpus-room/poster": [
    0.6,
    0.024,
    0.414
  ],
  "rumpus-room/portrait": [
    0.319,
    0.024,
    0.4
  ]
}


# Tasteful mid-century cel-shaded palette matching the house specs.
PALETTE = {
    'wood': '#9C6334',
    'wood_dark': '#6E4221',
    'wood_light': '#C68B53',
    'cream': '#EFEAD8',
    'canvas': '#F6F1E3',
    'appliance': '#ECE8D9',
    'fridge': '#E2ECD9',
    'metal': '#BFC7CE',
    'dark_metal': '#3C4148',
    'brass': '#D4A83E',
    'tv': '#855896',
    'screen': '#22282A',
    'car': '#E58AA6',
    'tire': '#282A2E',
    'hose': '#3D9B54',
    'rug_tv': '#68A357',
    'rug_dining': '#C46851',
    'rug_lisa': '#D982A6',
    'fabric_bed': '#74A4C8',
    'fabric_parents': '#B589C6',
    'fabric_bart': '#5C96C8',
    'fabric_armchair': '#D87A46',
    'curtain': '#E5B45B',
    'plant_pot': '#B5633C',
    'plant_leaf': '#4C9A4A',
    'brick': '#A8523E',
    'plastic_red': '#D9483B',
    'plastic_yellow': '#EBC137',
    'plastic_blue': '#4989C9',
    'glass': '#BFDDE8',
    'cardboard': '#C29658',
}


def _add_box(b: bmesh.types.BMesh, lo, hi, mat_idx: int = 0, uv=(0.0, 0.0), uv_layer=None) -> None:
    x0, y0, z0 = lo
    x1, y1, z1 = hi
    if x1 - x0 < 0.0005 or y1 - y0 < 0.0005 or z1 - z0 < 0.0005:
        return
    res = bmesh.ops.create_cube(b, size=1.0)
    verts = res['verts']
    bmesh.ops.scale(b, vec=(x1 - x0, y1 - y0, z1 - z0), verts=verts)
    bmesh.ops.translate(b, vec=((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5), verts=verts)
    faces = {f for v in verts for f in v.link_faces}
    for f in faces:
        f.material_index = mat_idx
        if uv_layer is not None:
            for loop in f.loops:
                loop[uv_layer].uv = uv


def _add_cyl(b: bmesh.types.BMesh, lo, hi, axis: str = 'z', segs: int = 16, mat_idx: int = 0) -> None:
    x0, y0, z0 = lo
    x1, y1, z1 = hi
    sx, sy, sz = max(x1 - x0, 0.001), max(y1 - y0, 0.001), max(z1 - z0, 0.001)
    res = bmesh.ops.create_cone(b, cap_ends=True, segments=segs, radius1=0.5, radius2=0.5, depth=1.0)
    verts = res['verts']
    if axis == 'x':
        bmesh.ops.rotate(b, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(90), 3, 'Y'), verts=verts)
    elif axis == 'y':
        bmesh.ops.rotate(b, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(90), 3, 'X'), verts=verts)
    bmesh.ops.scale(b, vec=(sx, sy, sz), verts=verts)
    bmesh.ops.translate(b, vec=((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5), verts=verts)
    for f in {f for v in verts for f in v.link_faces}:
        f.material_index = mat_idx


def _add_hollow_box(b: bmesh.types.BMesh, lo, hi, open_face: str, wall: float = 0.025, mat_idx: int = 0) -> None:
    """Five-sided open cabinet/box whose `open_face` ('-x', '+x', '-y', '+y', '+z', '-z') is open."""
    x0, y0, z0 = lo
    x1, y1, z1 = hi
    t = min(wall, (x1 - x0) * 0.3, (y1 - y0) * 0.3, (z1 - z0) * 0.3)
    if open_face != '-z':
        _add_box(b, (x0, y0, z0), (x1, y1, z0 + t), mat_idx)
    if open_face != '+z':
        _add_box(b, (x0, y0, z1 - t), (x1, y1, z1), mat_idx)
    if open_face != '-x':
        _add_box(b, (x0, y0, z0), (x0 + t, y1, z1), mat_idx)
    if open_face != '+x':
        _add_box(b, (x1 - t, y0, z0), (x1, y1, z1), mat_idx)
    if open_face != '-y':
        _add_box(b, (x0, y0, z0), (x1, y0 + t, z1), mat_idx)
    if open_face != '+y':
        _add_box(b, (x0, y1 - t, z0), (x1, y1, z1), mat_idx)


def _front_direction(origin: Vector, size: Vector, room_size: list[float]) -> str:
    """Which way a wall-mounted frame or cabinet faces into the room ('+x', '-x', '+y', '-y')."""
    rw, rd = room_size
    dists = [
        (origin.x, '+x'),
        (rw - origin.x, '-x'),
        (origin.y, '+y'),
        (rd - origin.y, '-y'),
    ]
    # Prefer thin axis if clearly thin
    if size.x < size.y * 0.45:
        return '+x' if origin.x < rw * 0.5 else '-x'
    if size.y < size.x * 0.45:
        return '+y' if origin.y < rd * 0.5 else '-y'
    return min(dists, key=lambda item: item[0])[1]


def _pick_prop_colour(room_name: str, name: str, prop: dict) -> str:
    if 'colour' in prop:
        return prop['colour']
    low = name.lower()
    if 'rug' in low or 'doormat' in low:
        return PALETTE['rug_dining'] if 'dining' in room_name else PALETTE['rug_lisa'] if 'lisa' in room_name else PALETTE['rug_tv']
    if 'tv' == low:
        return PALETTE['tv']
    if 'fridge' in low:
        return PALETTE['fridge']
    if any(k in low for k in ('stove', 'microwave', 'washer', 'dryer', 'dishwasher', 'coffee', 'blender')):
        return PALETTE['appliance']
    if any(k in low for k in ('toaster', 'sink', 'hood', 'vent', 'outlet', 'candlestick', 'hammer', 'wrench', 'music stand')):
        return PALETTE['metal']
    if 'car' == low or 'marges car' == low:
        return PALETTE['car']
    if 'barbecue' in low:
        return PALETTE['plastic_red']
    if 'hose' in low:
        return PALETTE['brass']
    if 'piano' in low:
        return PALETTE['wood_dark']
    if 'armchair' in low:
        return PALETTE['fabric_armchair']
    if 'bed' == low:
        return PALETTE['fabric_parents'] if 'parents' in room_name else PALETTE['fabric_bart'] if 'bart' in room_name else PALETTE['fabric_bed']
    if 'curtain' in low:
        return PALETTE['curtain']
    if 'fireplace' == low:
        return PALETTE['brick']
    if 'box' in low:
        return PALETTE['cardboard']
    if any(k in low for k in ('switch', 'toilet', 'tissue', 'toothpaste', 'lamp', 'ceiling')):
        return PALETTE['cream']
    if any(k in low for k in ('lipstick', 'pacifier')):
        return PALETTE['plastic_red']
    if any(k in low for k in ('perfume', 'hairspray', 'carafe', 'mirror')):
        return PALETTE['glass']
    if 'cap' in prop:
        return prop['cap']
    return PALETTE['wood']


def clean_prop_size(room_name: str, prop: dict) -> Vector:
    fit = prop['fit']
    if set(fit) == {'x', 'y', 'z'} and 'grow' not in prop:
        sx, sy, sz = max(fit['x'], 0.004), max(fit['y'], 0.004), max(fit['z'], 0.004)
        if prop.get('rot', 0) % 180 == 90:
            sx, sy = sy, sx
        return Vector((sx, sy, sz))
    key = f"{room_name}/{prop['name']}"
    if key in CLEAN_SIZES:
        return Vector(CLEAN_SIZES[key])
    mean = sum(fit.values()) / len(fit)
    return Vector([max(fit.get(a, mean), 0.005) for a in 'xyz'])


def _mesh_from_bmesh(name: str, b: bmesh.types.BMesh, materials: list) -> bpy.types.Mesh:
    bmesh.ops.recalc_face_normals(b, faces=b.faces)
    me = bpy.data.meshes.new(name)
    b.to_mesh(me)
    b.free()
    for m in materials:
        me.materials.append(m)
    if not me.uv_layers:
        me.uv_layers.new(name='UVMap')
    me.update()
    return me


def _build_picture_frame(name: str, size: Vector, origin: Vector, room_size: list[float], flat_material) -> bpy.types.Mesh:
    """Wooden picture frame with an inset cream `canvas` front face ready for runtime `media/pictures/`.
    Deep tabletop frames get a thin 2.4 cm front frame plus a rear easel kick-stand leg instead of a thick block."""
    b = bmesh.new()
    uv_layer = b.loops.layers.uv.new('UVMap')
    hx, hy, sz = size.x * 0.5, size.y * 0.5, size.z
    front = _front_direction(origin, size, room_size)
    border = min(0.024, max(size.x, size.y) * 0.09, sz * 0.09)
    thick = 0.024
    eps = 0.0008
    if front == '+x':
        fx0, fx1 = max(-hx, hx - thick), hx
        _add_box(b, (fx0, -hy, 0.0), (fx1, hy, sz), mat_idx=0, uv_layer=uv_layer)
        if fx0 > -hx + 0.02:   # rear easel kick-stand
            _add_box(b, (-hx, -0.022, 0.0), (fx0, 0.022, sz * 0.55), mat_idx=0, uv_layer=uv_layer)
        c_lo, c_hi = (fx1 - 0.002, -hy + border, border), (fx1 + eps, hy - border, sz - border)
    elif front == '-x':
        fx0, fx1 = -hx, min(hx, -hx + thick)
        _add_box(b, (fx0, -hy, 0.0), (fx1, hy, sz), mat_idx=0, uv_layer=uv_layer)
        if fx1 < hx - 0.02:
            _add_box(b, (fx1, -0.022, 0.0), (hx, 0.022, sz * 0.55), mat_idx=0, uv_layer=uv_layer)
        c_lo, c_hi = (fx0 - eps, -hy + border, border), (fx0 + 0.002, hy - border, sz - border)
    elif front == '+y':
        fy0, fy1 = max(-hy, hy - thick), hy
        _add_box(b, (-hx, fy0, 0.0), (hx, fy1, sz), mat_idx=0, uv_layer=uv_layer)
        if fy0 > -hy + 0.02:
            _add_box(b, (-0.022, -hy, 0.0), (0.022, fy0, sz * 0.55), mat_idx=0, uv_layer=uv_layer)
        c_lo, c_hi = (-hx + border, fy1 - 0.002, border), (hx - border, fy1 + eps, sz - border)
    else:
        fy0, fy1 = -hy, min(hy, -hy + thick)
        _add_box(b, (-hx, fy0, 0.0), (hx, fy1, sz), mat_idx=0, uv_layer=uv_layer)
        if fy1 < hy - 0.02:
            _add_box(b, (-0.022, fy1, 0.0), (0.022, hy, sz * 0.55), mat_idx=0, uv_layer=uv_layer)
        c_lo, c_hi = (-hx + border, fy0 - eps, border), (hx - border, fy0 + 0.002, sz - border)
    _add_box(b, c_lo, c_hi, mat_idx=1, uv=(0.5, 0.5), uv_layer=uv_layer)
    mats = [
        flat_material('frame ' + name, PALETTE['wood_dark']),
        flat_material('canvas ' + name, PALETTE['canvas']),
    ]
    return _mesh_from_bmesh(name, b, mats)


def _build_parent_body(room_name: str, prop: dict, size: Vector, origin: Vector, spec: dict, flat_material) -> bpy.types.Mesh:
    """Procedural cel-shaded body mesh in prop frame (bottom-centre at (0, 0, 0), spanning [-sx/2..sx/2, -sy/2..sy/2, 0..sz])."""
    name = prop['name']
    low = name.lower()
    hx, hy, sz = size.x * 0.5, size.y * 0.5, size.z

    # 1. Framed portraits, paintings, posters and corkboard
    if (any(k in low for k in ('picture', 'portrait', 'photo', 'poster', 'corkboard'))
            and low != 'wall pictures'):
        return _build_picture_frame(name, size, origin, spec['size'], flat_material)

    b = bmesh.new()
    b.loops.layers.uv.new('UVMap')
    base_hex = _pick_prop_colour(room_name, name, prop)
    mats = [
        flat_material('prop ' + name, base_hex),
        flat_material('accent ' + name, PALETTE['wood_dark']),
        flat_material('metal ' + name, PALETTE['metal']),
        flat_material('dark ' + name, PALETTE['dark_metal']),
        flat_material('cream ' + name, PALETTE['cream']),
    ]

    # 2. Flat rugs and doormats
    if 'rug' in low or 'doormat' in low:
        h = max(sz, 0.004)
        _add_box(b, (-hx, -hy, 0.0), (hx, hy, h * 0.8), 0)
        bdr = min(0.07, hx * 0.15, hy * 0.15)
        _add_box(b, (-hx + bdr, -hy + bdr, h * 0.8), (hx - bdr, hy - bdr, h), 4)
        return _mesh_from_bmesh(name, b, mats)

    # 3. Tables & desks (open underneath so chairs, stools and under-table boxes never overlap!)
    if low in ('table', 'desk', 'side table') or ('bedside table' in low and 'north' not in low):
        top_t = min(0.045, sz * 0.12)
        leg = min(0.055, hx * 0.22, hy * 0.22)
        _add_box(b, (-hx, -hy, sz - top_t), (hx, hy, sz), 0)
        for sx_s in (-1, 1):
            for sy_s in (-1, 1):
                lx0 = -hx + 0.02 if sx_s < 0 else hx - 0.02 - leg
                ly0 = -hy + 0.02 if sy_s < 0 else hy - 0.02 - leg
                _add_box(b, (lx0, ly0, 0.0), (lx0 + leg, ly0 + leg, sz - top_t), 1)
        return _mesh_from_bmesh(name, b, mats)

    if low == 'bedside table north':
        # Table up to 0.59 m + lamp stem on top (shade is split off at z = 0.83..1.25)
        table_h = 0.59
        leg = 0.045
        _add_box(b, (-hx, -hy, table_h - 0.04), (hx, hy, table_h), 0)
        for sx_s in (-1, 1):
            for sy_s in (-1, 1):
                lx0 = -hx + 0.02 if sx_s < 0 else hx - 0.02 - leg
                ly0 = -hy + 0.02 if sy_s < 0 else hy - 0.02 - leg
                _add_box(b, (lx0, ly0, 0.0), (lx0 + leg, ly0 + leg, table_h - 0.04), 1)
        _add_cyl(b, (-0.07, -0.07, table_h), (0.07, 0.07, table_h + 0.26), 'z', 14, 2)
        return _mesh_from_bmesh(name, b, mats)

    if low == 'side table with lamp and phone':
        table_h = 0.515
        leg = 0.045
        _add_box(b, (-hx, -hy, table_h - 0.038), (hx, hy, table_h), 0)
        for sx_s in (-1, 1):
            for sy_s in (-1, 1):
                lx0 = -hx + 0.02 if sx_s < 0 else hx - 0.02 - leg
                ly0 = -hy + 0.02 if sy_s < 0 else hy - 0.02 - leg
                _add_box(b, (lx0, ly0, 0.0), (lx0 + leg, ly0 + leg, table_h - 0.038), 1)
        # Lamp base + shade on back half, telephone body on front-west corner
        _add_cyl(b, (-0.06, 0.02, table_h), (0.06, 0.14, sz - 0.20), 'z', 14, 2)
        _add_cyl(b, (-0.15, -0.07, sz - 0.22), (0.15, 0.23, sz), 'z', 16, 4)
        _add_box(b, (-0.19, -0.13, table_h), (-0.01, -0.01, table_h + 0.045), 3)
        return _mesh_from_bmesh(name, b, mats)

    if low == 'changing table':
        top_z = sz - 0.08
        leg = 0.045
        _add_box(b, (-hx, -hy, top_z - 0.035), (hx, hy, top_z), 0)
        _add_box(b, (-hx + 0.02, -hy + 0.02, 0.38), (hx - 0.02, hy - 0.02, 0.41), 0)
        # Side guard rails round the top
        _add_box(b, (-hx, -hy, top_z), (-hx + 0.025, hy, sz), 0)
        _add_box(b, (-hx, -hy, top_z), (hx, -hy + 0.025, sz), 0)
        _add_box(b, (-hx, hy - 0.025, top_z), (hx, hy, sz), 0)
        for sx_s in (-1, 1):
            for sy_s in (-1, 1):
                lx0 = -hx if sx_s < 0 else hx - leg
                ly0 = -hy if sy_s < 0 else hy - leg
                _add_box(b, (lx0, ly0, 0.0), (lx0 + leg, ly0 + leg, top_z - 0.035), 1)
        return _mesh_from_bmesh(name, b, mats)

    # 4. Chairs, stools, piano bench & walker
    if any(k in low for k in ('chair', 'stool', 'piano bench', 'walker')) and low != 'armchair':
        is_bench = ('stool' in low or 'bench' in low or 'walker' in low)
        seat_z = sz if is_bench else sz * 0.50
        seat_t = 0.04
        leg = 0.038
        if 'walker' in low:
            _add_hollow_box(b, (-hx, -hy, seat_z - 0.06), (hx, hy, seat_z), '+z', 0.04, 2)
        else:
            _add_box(b, (-hx, -hy, seat_z - seat_t), (hx, hy, seat_z), 0)
        for sx_s in (-1, 1):
            for sy_s in (-1, 1):
                lx0 = -hx + 0.015 if sx_s < 0 else hx - 0.015 - leg
                ly0 = -hy + 0.015 if sy_s < 0 else hy - 0.015 - leg
                _add_box(b, (lx0, ly0, 0.0), (lx0 + leg, ly0 + leg, seat_z - seat_t), 1)
        if not is_bench:
            # Backrest on the outer side away from the nearby table ('west'/'east' checked first for 'dining chair east north')
            back_side = '-y'
            if 'west' in low:
                back_side = '-x'
            elif 'east' in low:
                back_side = '+x'
            elif 'north' in low:
                back_side = '+y'
            if back_side == '-y':
                _add_box(b, (-hx + 0.015, -hy + 0.015, seat_z), (hx - 0.015, -hy + 0.05, sz), 0)
            elif back_side == '+y':
                _add_box(b, (-hx + 0.015, hy - 0.05, seat_z), (hx - 0.015, hy - 0.015, sz), 0)
            elif back_side == '-x':
                _add_box(b, (-hx + 0.015, -hy + 0.015, seat_z), (-hx + 0.05, hy - 0.015, sz), 0)
            else:
                _add_box(b, (hx - 0.05, -hy + 0.015, seat_z), (hx - 0.015, hy - 0.015, sz), 0)
        return _mesh_from_bmesh(name, b, mats)

    if low == 'armchair':
        rot_deg = prop.get('rot', 0) % 360
        ax = hy if rot_deg in (90, 270) else hx
        ay = hx if rot_deg in (90, 270) else hy
        _add_box(b, (-ax, -ay, 0.08), (ax, ay, 0.42), 0)  # seat base
        _add_box(b, (-ax, -ay, 0.42), (-ax + 0.24, ay, sz), 0)  # back (west in unrotated frame)
        _add_box(b, (-ax, -ay, 0.42), (ax, -ay + 0.18, 0.64), 0)  # arm south
        _add_box(b, (-ax, ay - 0.18, 0.42), (ax, ay, 0.64), 0)  # arm north
        for sx_s in (-1, 1):
            for sy_s in (-1, 1):
                _add_box(b, (sx_s * (ax - 0.06) - 0.03, sy_s * (ay - 0.06) - 0.03, 0.0),
                         (sx_s * (ax - 0.06) + 0.03, sy_s * (ay - 0.06) + 0.03, 0.08), 1)
        if rot_deg:
            bmesh.ops.rotate(b, cent=(0.0, 0.0, 0.0), matrix=Matrix.Rotation(math.radians(rot_deg), 3, 'Z'), verts=b.verts)
        return _mesh_from_bmesh(name, b, mats)

    # 5. Beds & crib
    if low == 'bed':
        leg = 0.055
        for sx_s in (-1, 1):
            for sy_s in (-1, 1):
                lx0 = -hx if sx_s < 0 else hx - leg
                ly0 = -hy if sy_s < 0 else hy - leg
                _add_box(b, (lx0, ly0, 0.0), (lx0 + leg, ly0 + leg, 0.24), 1)
        _add_box(b, (-hx, -hy, 0.22), (hx, hy, 0.34), 1)   # wooden bed frame
        _add_box(b, (-hx + 0.02, -hy + 0.02, 0.34), (hx - 0.02, hy - 0.02, 0.56), 0)   # mattress & quilt
        # Headboard on the wall side
        front = _front_direction(origin, size, spec['size'])
        if front == '+x':
            _add_box(b, (-hx, -hy, 0.22), (-hx + 0.07, hy, sz), 1)
            _add_box(b, (-hx + 0.09, -hy + 0.08, 0.56), (-hx + 0.38, hy - 0.08, 0.66), 4)
        elif front == '-x':
            _add_box(b, (hx - 0.07, -hy, 0.22), (hx, hy, sz), 1)
            _add_box(b, (hx - 0.38, -hy + 0.08, 0.56), (hx - 0.09, hy - 0.08, 0.66), 4)
        elif front == '+y':
            _add_box(b, (-hx, -hy, 0.22), (hx, -hy + 0.07, sz), 1)
            _add_box(b, (-hx + 0.08, -hy + 0.09, 0.56), (hx - 0.08, -hy + 0.38, 0.66), 4)
        else:
            _add_box(b, (-hx, hy - 0.07, 0.22), (hx, hy, sz), 1)
            _add_box(b, (-hx + 0.08, hy - 0.38, 0.56), (hx - 0.08, hy - 0.09, 0.66), 4)
        return _mesh_from_bmesh(name, b, mats)

    if low == 'crib':
        leg = 0.04
        for sx_s in (-1, 1):
            for sy_s in (-1, 1):
                lx0 = -hx if sx_s < 0 else hx - leg
                ly0 = -hy if sy_s < 0 else hy - leg
                _add_box(b, (lx0, ly0, 0.0), (lx0 + leg, ly0 + leg, sz), 4)
        _add_box(b, (-hx + 0.02, -hy + 0.02, 0.32), (hx - 0.02, hy - 0.02, 0.44), 0)
        # Top and bottom crib rails
        for rz in (0.32, sz - 0.05):
            _add_box(b, (-hx, -hy, rz), (hx, -hy + 0.03, rz + 0.04), 4)
            _add_box(b, (-hx, hy - 0.03, rz), (hx, hy, rz + 0.04), 4)
            _add_box(b, (-hx, -hy, rz), (-hx + 0.03, hy, rz + 0.04), 4)
            _add_box(b, (hx - 0.03, -hy, rz), (hx, hy, rz + 0.04), 4)
        return _mesh_from_bmesh(name, b, mats)

    # 6. CRT Television (canonical +X facing, rotated by prop['rot'] and scaled by width / 0.9)
    if low == 'tv':
        rot_deg = prop.get('rot', 0) % 360
        hd = hy if rot_deg in (90, 270) else hx
        hw = hx if rot_deg in (90, 270) else hy
        s = (hw * 2.0) / 0.9
        cab_top = 0.93 * s
        leg_h = 0.12 * s
        for sx_s in (-1, 1):
            for sy_s in (-1, 1):
                _add_box(b, (sx_s * (hd - 0.07 * s) - 0.03 * s, sy_s * (hw - 0.07 * s) - 0.03 * s, 0.0),
                         (sx_s * (hd - 0.07 * s) + 0.03 * s, sy_s * (hw - 0.07 * s) + 0.03 * s, leg_h), 1)
        _add_box(b, (-hd, -hw, leg_h), (hd - 0.035 * s, hw, cab_top), 0)
        # Front bezel surrounding the CRT screen (screen sits at y_local in [-0.38*s..0.22*s], z in [0.28*s..0.68*s])
        _add_box(b, (hd - 0.035 * s, -hw, leg_h), (hd, hw, 0.27 * s), 0)
        _add_box(b, (hd - 0.035 * s, -hw, 0.69 * s), (hd, hw, cab_top), 0)
        _add_box(b, (hd - 0.035 * s, -hw, 0.27 * s), (hd, -0.38 * s, 0.69 * s), 0)
        _add_box(b, (hd - 0.035 * s, 0.22 * s, 0.27 * s), (hd, hw, 0.69 * s), 0)
        # Rabbit-ear antenna base dome on top of cabinet
        _add_cyl(b, (-0.08 * s, -0.08 * s, cab_top), (0.08 * s, 0.08 * s, cab_top + 0.045 * s), 'z', 14, 3)
        if rot_deg:
            bmesh.ops.rotate(b, cent=(0.0, 0.0, 0.0), matrix=Matrix.Rotation(math.radians(rot_deg), 3, 'Z'), verts=b.verts)
        return _mesh_from_bmesh(name, b, mats)

    # 7. Living-room Upright Piano (faces +X, recessed keybed at x > 0.01, z = 0.68..0.88)
    if low == 'piano':
        # Back soundboard & upper case
        _add_box(b, (-hx, -hy, 0.0), (0.02, hy, sz), 0)
        # Side cheeks
        _add_box(b, (0.02, -hy, 0.0), (hx, -hy + 0.08, 0.92), 0)
        _add_box(b, (0.02, hy - 0.08, 0.0), (hx, hy, 0.92), 0)
        # Keybed shelf under the keys (z = 0.62..0.695)
        _add_box(b, (0.02, -hy + 0.08, 0.62), (hx, hy - 0.08, 0.695), 0)
        # Upper front panel above the fallboard (z = 0.89..sz)
        _add_box(b, (-hx, -hy, 0.89), (0.12, hy, sz), 0)
        return _mesh_from_bmesh(name, b, mats)

    # 8. Living-room Fireplace (faces +X, open hearth firebox)
    if low == 'fireplace':
        _add_box(b, (-hx, -hy, sz - 0.08), (hx + 0.02, hy, sz), 1)   # mantel shelf
        _add_box(b, (-hx, -hy, 0.0), (-hx + 0.16, hy, sz - 0.08), 0) # back brick wall
        _add_box(b, (-hx, -hy, 0.0), (hx, -hy + 0.36, sz - 0.08), 0) # south pillar
        _add_box(b, (-hx, hy - 0.36, 0.0), (hx, hy, sz - 0.08), 0)   # north pillar
        _add_box(b, (-hx, -hy + 0.36, 0.78), (hx, hy - 0.36, sz - 0.08), 0) # lintel
        _add_box(b, (-hx, -hy, 0.0), (hx, hy, 0.07), 3)              # hearth slab
        return _mesh_from_bmesh(name, b, mats)

    # 9. Kitchen Fridge, Stove, Sink, Microwave & Shelving
    if low == 'fridge':
        _add_hollow_box(b, (-hx + 0.10, -hy, 0.0), (hx, hy, 1.72), '-x', 0.04, 0)
        _add_box(b, (-hx + 0.01, -hy, 1.71), (hx, hy, sz), 0)   # sealed upper header cap above freezer door
        for sz_h in (0.45, 0.78, 1.12, 1.42):
            _add_box(b, (-hx + 0.14, -hy + 0.04, sz_h), (hx - 0.04, hy - 0.04, sz_h + 0.018), 4)
        return _mesh_from_bmesh(name, b, mats)

    if low == 'stove':
        # Backguard panel + side/top trim leaving the lower oven cavity open for models/oven.glb!
        _add_box(b, (-hx, hy - 0.09, 0.915), (hx, hy, sz), 0)
        _add_box(b, (-hx, -hy, 0.88), (hx, hy, 0.915), 0)
        _add_box(b, (-hx, -hy, 0.0), (-hx + 0.04, hy, 0.88), 0)
        _add_box(b, (hx - 0.04, -hy, 0.0), (hx, hy, 0.88), 0)
        _add_box(b, (-hx, hy - 0.04, 0.0), (hx, hy, 0.88), 0)
        return _mesh_from_bmesh(name, b, mats)

    if low == 'sink and tap':
        # Double-basin stainless steel sink rim + 3 cm center divider (x_room = 1.924..1.954, z_room = 0.915) + recessed bottoms
        rim_z0, rim_z1 = 0.089, 0.092
        _add_box(b, (-hx, -hy, 0.0), (hx, hy, 0.018), 2)   # recessed basin bottom
        _add_box(b, (-hx, -hy, 0.0), (-hx + 0.025, hy, rim_z1), 2)
        _add_box(b, (hx - 0.025, -hy, 0.0), (hx, hy, rim_z1), 2)
        _add_box(b, (-hx, -hy, 0.0), (hx, -hy + 0.035, rim_z1), 2)
        _add_box(b, (-hx, hy - 0.07, 0.0), (hx, hy, rim_z1), 2)
        _add_box(b, (0.004, -hy + 0.035, 0.0), (0.034, hy - 0.07, rim_z0), 2)  # center divider aligned with x_room = 1.924..1.954
        return _mesh_from_bmesh(name, b, mats)

    if low == 'microwave':
        # Sealed outer appliance shell (front at x_room = 4.030 -> x_local = -0.090) with 4 feet, dark right-hand
        # control column (y_room = 2.65..2.756), and a flush front bezel framing the cavity (y_room = 2.8042..3.018, z_room = 0.9635..1.1318).
        xf = -0.090
        cy0, cy1 = 2.8042 - origin.y, 3.018 - origin.y
        cz0, cz1 = 0.9635 - origin.z, 1.1318 - origin.z
        for fx_s in (-0.065, hx - 0.03):
            for fy_s in (-hy + 0.03, hy - 0.05):
                _add_box(b, (fx_s - 0.015, fy_s - 0.015, 0.0), (fx_s + 0.015, fy_s + 0.015, 0.025), 3)
        # Outer aqua casing walls kept clear of the 5 enamel `add` cavity boxes (`x = 4.033..4.234`):
        _add_box(b, (xf, -hy, 1.1415 - origin.z), (hx, hy, sz), 0)
        _add_box(b, (xf, -hy, 0.025), (hx, hy, 0.9475 - origin.z), 0)
        _add_box(b, (4.2345 - origin.x, -hy, 0.9475 - origin.z), (hx, hy, 1.1415 - origin.z), 0)
        _add_box(b, (xf, 3.0325 - origin.y, 0.9475 - origin.z), (4.2345 - origin.x, hy, 1.1415 - origin.z), 0)
        _add_box(b, (xf, -hy, 0.9475 - origin.z), (4.2345 - origin.x, 2.6675 - origin.y, 1.1415 - origin.z), 0)
        # Front bezel plate (`x_room = 4.030..4.0325`) bridging outer aqua shell to the 5 enamel cavity walls:
        _add_box(b, (xf, -hy, cz1), (xf + 0.0025, hy, 1.1415 - origin.z), 0)
        _add_box(b, (xf, -hy, 0.9475 - origin.z), (xf + 0.0025, hy, cz0), 0)
        _add_box(b, (xf, cy1, cz0), (xf + 0.0025, 3.0325 - origin.y, cz1), 0)
        _add_box(b, (xf, 2.6675 - origin.y, cz0), (xf + 0.0025, cy0, cz1), 0)
        # Recessed dark control panel faceplate on the south-right front column:
        _add_box(b, (xf - 0.0005, -hy + 0.012, 0.032), (xf + 0.002, 2.754 - origin.y, sz - 0.014), 3)
        return _mesh_from_bmesh(name, b, mats)

    if low == 'coffee maker':
        # L-shaped drip brewer frame leaving open carafe bay for `coffee pot`
        _add_box(b, (-hx, -hy, 0.0), (hx, hy, 0.016), 3)
        _add_box(b, (-hx, 0.03, 0.016), (hx, hy, sz), 0)
        _add_box(b, (-hx, -hy, sz - 0.055), (hx, 0.03, sz), 0)
        return _mesh_from_bmesh(name, b, mats)

    if low in ('stereo shelf', 'bookcase', 'bookshelf', 'display cabinet', 'linen closet', 'magazine rack'):
        front = _front_direction(origin, size, spec['size'])
        _add_hollow_box(b, (-hx, -hy, 0.0), (hx, hy, sz), front, 0.022, 0)
        if low == 'stereo shelf':
            for sh in (0.05, 0.36, 0.68):
                _add_box(b, (-hx + 0.02, -hy + 0.02, sh), (hx - 0.02, hy - 0.02, sh + 0.02), 0)
            _add_box(b, (-0.01, -hy + 0.02, 0.05), (0.01, hy - 0.02, 0.88), 0)
        elif low in ('bookcase', 'bookshelf', 'display cabinet'):
            n_sh = 3 if sz < 1.7 else 4
            for k in range(1, n_sh + 1):
                sh = sz * k / (n_sh + 1)
                _add_box(b, (-hx + 0.02, -hy + 0.02, sh), (hx - 0.02, hy - 0.02, sh + 0.02), 0)
        return _mesh_from_bmesh(name, b, mats)

    if low == 'hutch':
        # Hutch body is split off separately via `hutch body`; leave a clean bottom base strip
        _add_box(b, (-hx, hy - 0.025, 0.0), (hx, hy, sz), 0)
        return _mesh_from_bmesh(name, b, mats)

    # 10. Garage: Marge's car, workbench, pegboard, garden tool rack, barbecue, garden hose
    if low == 'marges car':
        # Hollow pink 1980s station wagon with wheels, hood, tailgate, roof pillars & roof rack,
        # leaving the four door openings clear for `moving car door *` and `Trim.cabin()`.
        # Four wheels
        for wx in (-hx + 0.14, hx - 0.14):
            for wy in (-1.32, 1.46):
                _add_cyl(b, (wx - 0.11, wy - 0.33, 0.0), (wx + 0.11, wy + 0.33, 0.62), 'x', 18, 3)
        # Floor pan / chassis sill (below 0.30 m so doors at z >= 0.30 clear it)
        _add_box(b, (-hx + 0.08, -hy + 0.18, 0.22), (hx - 0.08, hy - 0.12, 0.30), 3)
        # Front hood & fenders (y_local: +0.90 .. +hy)
        _add_box(b, (-hx + 0.05, 0.90, 0.30), (hx - 0.05, hy - 0.04, 0.86), 0)
        _add_box(b, (-hx + 0.12, hy - 0.06, 0.46), (hx - 0.12, hy, 0.68), 2)   # chrome grille
        _add_box(b, (-hx + 0.02, hy - 0.10, 0.30), (hx - 0.02, hy + 0.01, 0.42), 2)  # front bumper
        # Rear cargo quarters & station-wagon enclosed tailgate/roof (y_local: -hy .. -1.16)
        _add_box(b, (-hx + 0.05, -hy + 0.04, 0.30), (-hx + 0.22, -1.16, 0.86), 0)
        _add_box(b, (hx - 0.22, -hy + 0.04, 0.30), (hx - 0.05, -1.16, 0.86), 0)
        _add_box(b, (-hx + 0.05, -hy + 0.04, 0.30), (hx - 0.05, -hy + 0.24, 0.86), 0)
        # Rear corner D-pillars & tailgate upper window frame
        _add_box(b, (-hx + 0.14, -hy + 0.08, 0.86), (-hx + 0.22, -hy + 0.20, 1.34), 0)
        _add_box(b, (hx - 0.22, -hy + 0.08, 0.86), (hx - 0.14, -hy + 0.20, 1.34), 0)
        _add_box(b, (-hx + 0.14, -hy + 0.08, 1.28), (hx - 0.14, -hy + 0.18, 1.35), 0)
        _add_box(b, (-hx + 0.02, -hy, 0.24), (hx - 0.02, -hy + 0.08, 0.36), 2)  # rear bumper
        # Roof panel (z: 1.33..1.40) reaching all the way to the station wagon's rear tailgate + A/B/C pillars + luggage rack
        _add_box(b, (-hx + 0.14, -hy + 0.08, 1.33), (hx - 0.14, 0.65, 1.40), 0)
        for px in (-hx + 0.16, hx - 0.16):
            for py in (-1.16, -0.21, 0.86):
                _add_box(b, (px - 0.03, py - 0.035, 0.84), (px + 0.03, py + 0.035, 1.34), 0)
        for rx in (-hx + 0.26, hx - 0.26):
            _add_box(b, (rx - 0.018, -hy + 0.22, 1.40), (rx + 0.018, 0.45, 1.45), 2)
        for ry in (-hy + 0.26, -0.75, 0.40):
            _add_box(b, (-hx + 0.26, ry - 0.018, 1.42), (hx - 0.26, ry + 0.018, 1.45), 2)
        return _mesh_from_bmesh(name, b, mats)

    if low == 'workbench':
        # Bench worktop at z = 0.88, 4 legs, east backboard up to z = 1.85, top shelf at z = 1.72..2.0
        _add_box(b, (-hx + 0.10, -hy, 0.84), (hx, hy, 0.90), 0)
        leg = 0.06
        for lx in (-hx + 0.12, hx - 0.08):
            for ly in (-hy + 0.04, hy - 0.10):
                _add_box(b, (lx, ly, 0.0), (lx + leg, ly + leg, 0.84), 1)
        _add_box(b, (hx - 0.06, -hy, 0.90), (hx, hy, 1.82), 1)       # backboard on east wall
        _add_box(b, (0.04, -hy, 1.72), (hx, hy, 1.76), 0)            # top shelf
        _add_box(b, (0.08, -hy + 0.10, 1.76), (hx - 0.04, -0.10, sz), 4)  # shelf storage boxes
        return _mesh_from_bmesh(name, b, mats)

    if low in ('pegboard', 'garden tool rack'):
        front = _front_direction(origin, size, spec['size'])
        if front == '-y':
            _add_box(b, (-hx, hy - 0.025, 0.0), (hx, hy, sz), 1)
        elif front == '+x':
            _add_box(b, (-hx, -hy, 0.0), (-hx + 0.03, hy, sz), 1)
        else:
            _add_box(b, (-hx, -hy, 0.0), (hx, hy, sz), 1)
        return _mesh_from_bmesh(name, b, mats)

    if low == 'barbecue':
        # Hollow kettle bowl on 3 tripod legs (rim at z = 0.815 so tossed props drop onto the 0.56 m coals!)
        for ang in (0.0, 2.094, 4.188):
            lx = math.cos(ang) * 0.24
            ly = math.sin(ang) * 0.24
            _add_cyl(b, (lx - 0.018, ly - 0.018, 0.0), (lx + 0.018, ly + 0.018, 0.52), 'z', 8, 2)
        # Open octagonal kettle bowl walls + bottom at z = 0.48..0.52
        r_out, r_in = 0.34, 0.305
        _add_cyl(b, (-r_out, -r_out, 0.48), (r_out, r_out, 0.53), 'z', 16, 3)
        segs = 16
        for i in range(segs):
            a0 = 2.0 * math.pi * i / segs
            a1 = 2.0 * math.pi * (i + 1) / segs
            v_coords = [
                (r_out * math.cos(a0), r_out * math.sin(a0), 0.52),
                (r_out * math.cos(a1), r_out * math.sin(a1), 0.52),
                (r_out * math.cos(a1), r_out * math.sin(a1), 0.81),
                (r_out * math.cos(a0), r_out * math.sin(a0), 0.81),
                (r_in * math.cos(a0), r_in * math.sin(a0), 0.53),
                (r_in * math.cos(a1), r_in * math.sin(a1), 0.53),
                (r_in * math.cos(a1), r_in * math.sin(a1), 0.81),
                (r_in * math.cos(a0), r_in * math.sin(a0), 0.81),
            ]
            bv = [b.verts.new(c) for c in v_coords]
            for q in ((0, 1, 2, 3), (7, 6, 5, 4), (3, 2, 6, 7)):
                f = b.faces.new([bv[idx] for idx in q])
                f.material_index = 0
        return _mesh_from_bmesh(name, b, mats)

    if low == 'garden hose':
        # East-wall spigot bracket & hanger hook
        _add_box(b, (hx - 0.04, -0.10, 0.42), (hx, 0.08, 0.78), 2)
        _add_box(b, (hx - 0.16, -0.06, 0.70), (hx, 0.04, 0.76), 2)
        return _mesh_from_bmesh(name, b, mats)

    # 11. Curtains, lamps, plant, musical/toy props
    if 'curtain' in low and low != 'shower curtain':
        # Top curtain rod / pelmet across the window span, plus 4-sided window trim & mullion when named 'window frame...'
        _add_box(b, (-hx, -hy, sz - 0.06), (hx, hy, sz), 1)
        if 'window frame' in low:
            wall_side = prop.get('at', {}).get('flush')
            win = next((o for o in spec.get('openings', []) if o.get('type') == 'window' and o.get('wall') == wall_side), None)
            if win and wall_side in ('north', 'south'):
                wx0 = win['from'] - origin.x
                wx1 = win['from'] + win['width'] - origin.x
                wz0 = win['sill'] - origin.z
                wz1 = win['sill'] + win['height'] - origin.z
                wy0 = hy - 0.035 if wall_side == 'north' else -hy
                wy1 = hy if wall_side == 'north' else -hy + 0.035
                bar = 0.04
                _add_box(b, (wx0 - bar, wy0, wz0 - bar), (wx1 + bar, wy1, wz0 + 0.01), 4)
                _add_box(b, (wx0 - bar, wy0, wz1 - 0.01), (wx1 + bar, wy1, min(wz1 + bar, sz - 0.06)), 4)
                _add_box(b, (wx0 - bar, wy0, wz0), (wx0 + 0.01, wy1, wz1), 4)
                _add_box(b, (wx1 - 0.01, wy0, wz0), (wx1 + bar, wy1, wz1), 4)
                wmid = (wx0 + wx1) * 0.5
                _add_box(b, (wmid - 0.016, wy0 + 0.005, wz0), (wmid + 0.016, wy1 - 0.005, wz1), 4)
        if not prop.get('split'):
            w = min(0.28, hx * 0.34)
            _add_box(b, (-hx, -hy, 0.0), (-hx + w, hy, sz - 0.06), 0)
            _add_box(b, (hx - w, -hy, 0.0), (hx, hy, sz - 0.06), 0)
        return _mesh_from_bmesh(name, b, mats)

    if 'lamp' in low and 'ceiling' not in low:
        # Lamp base + slender stem + shade (if shade isn't split off separately)
        has_split_shade = any('shade' in s['name'].lower() for s in prop.get('split', []))
        if 'hanging' in low:
            _add_cyl(b, (-0.015, -0.015, sz * 0.45), (0.015, 0.015, sz), 'z', 8, 2)
            if not has_split_shade:
                _add_cyl(b, (-min(hx, 0.22), -min(hy, 0.22), 0.0), (min(hx, 0.22), min(hy, 0.22), sz * 0.46), 'z', 16, 4)
        else:
            r_base = min(hx, hy, 0.16)
            _add_cyl(b, (-r_base, -r_base, 0.0), (r_base, r_base, 0.035), 'z', 14, 2)
            _add_cyl(b, (-0.018, -0.018, 0.035), (0.018, 0.018, sz * 0.78), 'z', 10, 2)
            if not has_split_shade:
                r_sh = min(hx, hy, 0.22)
                _add_cyl(b, (-r_sh, -r_sh, sz * 0.74), (r_sh, r_sh, sz), 'z', 18, 4)
        return _mesh_from_bmesh(name, b, mats)

    if low == 'plant':
        _add_cyl(b, (-0.16, -0.16, 0.0), (0.16, 0.16, 0.24), 'z', 14, 0)
        return _mesh_from_bmesh(name, b, mats)

    if low == 'toilet':
        # Hollow concave oval porcelain toilet bowl so `moving toilet water` and whirlpool show cleanly
        segs = 18
        wall_t = 0.032
        ix, iy = max(hx - wall_t, 0.05), max(hy - wall_t, 0.05)
        _add_cyl(b, (-ix, -iy, 0.0), (ix, iy, 0.025), 'z', segs, 0)
        for i in range(segs):
            a0 = 2.0 * math.pi * i / segs
            a1 = 2.0 * math.pi * (i + 1) / segs
            v_coords = [
                (hx * math.cos(a0), hy * math.sin(a0), 0.0),
                (hx * math.cos(a1), hy * math.sin(a1), 0.0),
                (hx * math.cos(a1), hy * math.sin(a1), sz),
                (hx * math.cos(a0), hy * math.sin(a0), sz),
                (ix * math.cos(a0), iy * math.sin(a0), 0.02),
                (ix * math.cos(a1), iy * math.sin(a1), 0.02),
                (ix * math.cos(a1), iy * math.sin(a1), sz),
                (ix * math.cos(a0), iy * math.sin(a0), sz),
            ]
            bv = [b.verts.new(c) for c in v_coords]
            for q in ((0, 1, 2, 3), (7, 6, 5, 4), (3, 2, 6, 7), (1, 0, 4, 5)):
                b.faces.new([bv[idx] for idx in q]).material_index = 0
        return _mesh_from_bmesh(name, b, mats)

    if low == 'bat':
        _add_cyl(b, (-0.028, -0.028, 0.0), (0.028, 0.028, sz), 'z', 12, 0)
        return _mesh_from_bmesh(name, b, mats)

    if low == 'slingshot':
        _add_box(b, (-0.014, -0.014, 0.0), (0.014, 0.014, sz * 0.55), 0)
        _add_box(b, (-hx, -0.014, sz * 0.50), (-hx + 0.024, 0.014, sz), 0)
        _add_box(b, (hx - 0.024, -0.014, sz * 0.50), (hx, 0.014, sz), 0)
        _add_box(b, (-hx, -0.014, sz * 0.48), (hx, 0.014, sz * 0.56), 0)
        return _mesh_from_bmesh(name, b, mats)

    if low == 'xylophone':
        _add_box(b, (-hx, -hy + 0.02, 0.0), (hx, -hy + 0.045, 0.065), 0)
        _add_box(b, (-hx, hy - 0.045, 0.0), (hx, hy - 0.02, 0.065), 0)
        return _mesh_from_bmesh(name, b, mats)

    if low == 'mobile':
        _add_cyl(b, (-0.03, -0.03, sz - 0.04), (0.03, 0.03, sz), 'z', 12, 4)
        return _mesh_from_bmesh(name, b, mats)

    if low == 'music stand':
        _add_cyl(b, (-0.16, -0.16, 0.0), (0.16, 0.16, 0.03), 'z', 12, 3)
        _add_cyl(b, (-0.015, -0.015, 0.03), (0.015, 0.015, sz - 0.24), 'z', 10, 3)
        _add_box(b, (-hx, -0.04, sz - 0.25), (hx, 0.04, sz), 3)
        return _mesh_from_bmesh(name, b, mats)

    if low == 'dish rack':
        _add_hollow_box(b, (-hx, -hy, 0.0), (hx, hy, 0.08), '+z', 0.015, 2)
        return _mesh_from_bmesh(name, b, mats)

    if low == 'fireplace tools':
        _add_cyl(b, (-0.10, -0.10, 0.0), (0.10, 0.10, 0.025), 'z', 12, 3)
        _add_cyl(b, (-0.015, -0.015, 0.025), (0.015, 0.015, sz), 'z', 10, 3)
        return _mesh_from_bmesh(name, b, mats)

    if low == 'paper towel':
        _add_box(b, (-hx, hy - 0.02, 0.0), (hx, hy, sz), 2)
        _add_box(b, (-hx, -hy, 0.04), (-hx + 0.018, hy, sz - 0.04), 2)
        _add_box(b, (hx - 0.018, -hy, 0.04), (hx, hy, sz - 0.04), 2)
        return _mesh_from_bmesh(name, b, mats)

    # Default clean cel-shaded solid (or cylinder for round bottles/lamps/clocks)
    if any(k in low for k in ('ceiling', 'clock', 'bottle', 'hairspray', 'perfume', 'blender', 'carafe', 'candlestick')):
        axis = 'x' if size.x < min(size.y, size.z) * 0.5 else 'y' if size.y < min(size.x, size.z) * 0.5 else 'z'
        _add_cyl(b, (-hx, -hy, 0.0), (hx, hy, sz), axis, 16, 0)
    else:
        _add_box(b, (-hx, -hy, 0.0), (hx, hy, sz), 0)
    return _mesh_from_bmesh(name, b, mats)


def _build_drill_mesh(origin: Vector, flat_material) -> bpy.types.Mesh:
    """Six-zone cordless pistol-grip drill matching `workbench.gd`'s exact local zones (`_feel_drill_pieces`):
    hangs on `drill peg` (`y = 2.677, z = 1.49` in garage) with handle sticking north (`+Y` in room) and bit down (`-Z`)."""
    # Centered at garage room (5.465, 2.60, 1.305) so in Godot local frame (x, z_up, -y_north):
    #   HANDLE_LOCAL = (0, 0.214, -0.065) -> room (5.465, 2.665, 1.519)
    #   CHUCK_LOCAL  = (0.002, -0.0175, 0.0635) -> room (5.467, 2.5365, 1.2875)
    #   BIT_TIP_LOCAL= (0.002, -0.253, 0.063) -> room (5.467, 2.537, 1.052)
    cx, cy, cz = 5.465 - origin.x, 2.60 - origin.y, 1.305 - origin.z
    b = bmesh.new()
    b.loops.layers.uv.new('UVMap')
    mats = [
        flat_material('drill body', PALETTE['plastic_yellow']),
        flat_material('drill dark', PALETTE['dark_metal']),
        flat_material('drill bit', PALETTE['metal']),
    ]
    # 1. Barrel (top horizontal housing, Godot y in [0.168..0.275], z in [-0.03..0.09])
    _add_box(b, (cx - 0.034, cy - 0.085, cz + 0.172), (cx + 0.034, cy + 0.025, cz + 0.265), 0)
    # 2. Pistol handle (Godot y > 0.168, z < -0.02 -> room y > cy + 0.02, z > cz + 0.17, sitting right over drill peg at z=1.495!)
    _add_box(b, (cx - 0.028, cy + 0.030, cz + 0.192), (cx + 0.028, cy + 0.105, cz + 0.255), 0)
    # 3. Trigger (thin in x: |dx| < 0.012, Godot y in [0.130..0.164], z in [-0.015..0.015])
    _add_box(b, (cx - 0.009, cy - 0.012, cz + 0.132), (cx + 0.009, cy + 0.012, cz + 0.164), 1)
    # 4. Trigger guard upright (thin in x: |dx| < 0.012, Godot y in [0.06..0.164], z < -0.04 -> room y > cy + 0.045)
    _add_box(b, (cx - 0.009, cy + 0.048, cz + 0.065), (cx + 0.009, cy + 0.072, cz + 0.164), 1)
    # 5. Trigger guard bottom bar (thin in x: |dx| < 0.012, Godot y in [0.06..0.115], z in [-0.038..-0.022] -> room y in [cy+0.022..cy+0.038])
    _add_box(b, (cx - 0.009, cy + 0.023, cz + 0.065), (cx + 0.009, cy + 0.037, cz + 0.110), 1)
    # 6. Lower motor nose + chuck + steel bit (Godot y < 0.04 -> room z < cz + 0.04 down to cz - 0.253)
    _add_box(b, (cx - 0.026, cy - 0.082, cz + 0.045), (cx + 0.026, cy - 0.042, cz + 0.172), 0)
    _add_cyl(b, (cx - 0.020, cy - 0.083, cz - 0.045), (cx + 0.024, cy - 0.044, cz + 0.038), 'z', 12, 1)
    _add_cyl(b, (cx - 0.004, cy - 0.069, cz - 0.253), (cx + 0.008, cy - 0.057, cz - 0.045), 'z', 8, 2)
    return _mesh_from_bmesh('drill', b, mats)


def _split_part_colour(prop_name: str, part_name: str) -> str:
    low = part_name.lower()
    if 'screen' in low:
        return PALETTE['screen']
    if 'car door' in low:
        return PALETTE['car']
    if 'tail light' in low:
        return '#C40000'
    if 'head light' in low:
        return '#FFF8DF'
    if 'hose loop' in low or 'hose tail' in low:
        return PALETTE['hose']
    if 'hose' in low:
        return PALETTE['brass']
    if 'barbecue lid' in low:
        return PALETTE['plastic_red']
    if 'shade' in low:
        return '#FFF3CC'
    if 'curtain' in low:
        return PALETTE['curtain']
    if 'plant leaf' in low:
        return PALETTE['plant_leaf']
    if 'plant stem' in low:
        return PALETTE['wood_dark']
    if 'coffee pot' in low or 'glass' in low or 'vase' in low:
        return PALETTE['glass']
    if 'plate' in low or 'cup' in low or 'bowl' in low or 'paper roll' in low:
        return PALETTE['cream']
    if 'book' in low or 'magazine' in low or 'sleeve' in low:
        rainbow = ('#C84B3B', '#3E7CB8', '#4E9A57', '#D9A438', '#8B5BA8', '#C96D3B')
        return rainbow[sum(ord(c) for c in part_name) % len(rainbow)]
    if 'xylophone bar' in low:
        bars = ('#E0453A', '#E88835', '#ECC838', '#52AD56', '#3F8FD9', '#8E63B8')
        idx = max(0, min(len(bars) - 1, int(low.rsplit(' ', 1)[-1]) - 1)) if low[-1].isdigit() else 0
        return bars[idx]
    if any(k in low for k in ('knob', 'button', 'antenna', 'vice', 'poker', 'hammer', 'screwdriver', 'rake', 'shovel', 'lever')):
        return PALETTE['metal']
    if 'fridge' in prop_name.lower():
        return PALETTE['fridge']
    if any(k in prop_name.lower() for k in ('stove', 'microwave')):
        return PALETTE['appliance']
    return PALETTE['wood_light']


def _build_split_mesh(prop: dict, piece: dict, origin: Vector, prop_size: Vector, flat_material) -> bpy.types.Mesh:
    """Builds a clean procedural mesh in `ob`'s frame (room - origin) for a non-removed `split` entry."""
    pname = piece['name']
    low = pname.lower()
    if low == 'drill' and prop['name'] == 'workbench':
        return _build_drill_mesh(origin, flat_material)

    b = bmesh.new()
    b.loops.layers.uv.new('UVMap')
    col = piece.get('colour') or _split_part_colour(prop['name'], pname)
    mats = [
        flat_material('part ' + pname, col),
        flat_material('part2 ' + pname, PALETTE['wood_light']),
    ]
    cap_slot = None
    if 'cap' in piece:
        cap_slot = len(mats)
        mats.append(flat_material('cap ' + pname, piece['cap']))

    # Special swatch-only splits without a `box`
    if low == 'tv screen':
        # Slightly convex CRT picture tube on the canonical +X face of the TV cabinet, scaled & rotated with `prop`
        rot_deg = prop.get('rot', 0) % 360
        hd = (prop_size.y if rot_deg in (90, 270) else prop_size.x) * 0.5
        hw = (prop_size.x if rot_deg in (90, 270) else prop_size.y) * 0.5
        s = (hw * 2.0) / 0.9
        x_rim = hd - 0.026 * s
        x_mid = x_rim + 0.022 * s
        y0, y1 = -0.38 * s, 0.22 * s
        z0, z1 = 0.28 * s, 0.68 * s
        ym, zm = (y0 + y1) * 0.5, (z0 + z1) * 0.5
        corners = [
            b.verts.new((x_rim, y0, z0)),
            b.verts.new((x_rim, y1, z0)),
            b.verts.new((x_rim, y1, z1)),
            b.verts.new((x_rim, y0, z1)),
            b.verts.new((x_mid, ym, zm)),
        ]
        for a, c in ((0, 1), (1, 2), (2, 3), (3, 0)):
            b.faces.new((corners[a], corners[c], corners[4])).material_index = 0
        if rot_deg:
            bmesh.ops.rotate(b, cent=(0.0, 0.0, 0.0), matrix=Matrix.Rotation(math.radians(rot_deg), 3, 'Z'), verts=b.verts)
        return _mesh_from_bmesh(pname, b, mats)

    if low == 'hutch body':
        hx, hy, sz = prop_size.x * 0.5, prop_size.y * 0.5, prop_size.z
        _add_hollow_box(b, (-hx, -hy + 0.04, 0.0), (hx, hy, sz), '-y', 0.025, 0)
        for sh in (0.398, 0.825):
            _add_box(b, (-hx + 0.025, -hy + 0.06, sh), (hx - 0.025, hy - 0.025, sh + 0.019), 0)
        return _mesh_from_bmesh(pname, b, mats)

    # Collect target room boxes from `box` or `any`
    picks = piece.get('any', [piece])
    boxes = [pick['box'] for pick in picks if 'box' in pick]
    # Deduplicate identical boxes (such as car doors listing 3 swatches on the same box)
    unique_boxes = []
    for bx in boxes:
        if bx not in unique_boxes:
            unique_boxes.append(bx)

    if 'car door' in low and unique_boxes:
        lo_r, hi_r = Vector(unique_boxes[0][0]) - origin, Vector(unique_boxes[0][1]) - origin
        # Lower painted steel door skin (z up to 0.56 in door box) + window pillar frame above
        mid_z = lo_r.z + (hi_r.z - lo_r.z) * 0.58
        x0 = lo_r.x if 'left' in low else hi_r.x - 0.06
        x1 = lo_r.x + 0.06 if 'left' in low else hi_r.x
        _add_box(b, (x0, lo_r.y + 0.008, lo_r.z + 0.008), (x1, hi_r.y - 0.008, mid_z), 0)
        # Upper window frame bars
        _add_box(b, (x0 + 0.01, lo_r.y + 0.01, mid_z), (x1 - 0.01, lo_r.y + 0.05, hi_r.z - 0.02), 0)
        _add_box(b, (x0 + 0.01, hi_r.y - 0.05, mid_z), (x1 - 0.01, hi_r.y - 0.01, hi_r.z - 0.02), 0)
        _add_box(b, (x0 + 0.01, lo_r.y + 0.01, hi_r.z - 0.05), (x1 - 0.01, hi_r.y - 0.01, hi_r.z - 0.01), 0)
        return _mesh_from_bmesh(pname, b, mats)

    if 'hose loop' in low and unique_boxes:
        # Full oval garden-hose loop hanging from the spigot down to z = 1.20
        bx = unique_boxes[0]
        x_mid = ((bx[0][0] + bx[1][0]) * 0.5) - origin.x
        loop_idx = int(low[-1]) if low[-1].isdigit() else 1
        ry = 0.16 + (4 - loop_idx) * 0.022
        rz = 0.24 + (4 - loop_idx) * 0.025
        cy_c = 1.15 - origin.y
        cz_c = 1.54 - origin.z
        segs = 18
        r_tube = 0.016
        rings = []
        for i in range(segs):
            a = 2.0 * math.pi * i / segs
            yc = cy_c + ry * math.cos(a)
            zc = cz_c + rz * math.sin(a)
            ny, nz = math.cos(a), math.sin(a)
            ring = []
            for k in range(6):
                b_ang = 2.0 * math.pi * k / 6
                px = x_mid + r_tube * math.cos(b_ang)
                py = yc + r_tube * math.sin(b_ang) * ny
                pz = zc + r_tube * math.sin(b_ang) * nz
                ring.append(b.verts.new((px, py, pz)))
            rings.append(ring)
        for i in range(segs):
            r0, r1 = rings[i], rings[(i + 1) % segs]
            for k in range(6):
                k1 = (k + 1) % 6
                b.faces.new((r0[k], r1[k], r1[k1], r0[k1])).material_index = 0
        return _mesh_from_bmesh(pname, b, mats)

    if low == 'coffee pot' and unique_boxes:
        lo_r, hi_r = Vector(unique_boxes[0][0]) - origin, Vector(unique_boxes[0][1]) - origin
        # Hollow open-top glass carafe so water inside shows
        _add_hollow_box(b, (lo_r.x + 0.015, lo_r.y + 0.015, lo_r.z), (hi_r.x - 0.015, hi_r.y - 0.03, hi_r.z - 0.01), '+z', 0.01, 0)
        _add_box(b, ((lo_r.x + hi_r.x) * 0.5 - 0.01, hi_r.y - 0.03, lo_r.z + 0.02),
                 ((lo_r.x + hi_r.x) * 0.5 + 0.01, hi_r.y, hi_r.z - 0.02), 1)
        return _mesh_from_bmesh(pname, b, mats)

    if low == 'moving microwave door' and unique_boxes:
        lo_r, hi_r = Vector(unique_boxes[0][0]) - origin, Vector(unique_boxes[0][1]) - origin
        # 4-sided microwave door frame around the glass window opening + vertical pull handle on south side
        wy0, wy1 = 2.807 - origin.y, 3.015 - origin.y
        wz0, wz1 = 0.9662 - origin.z, 1.1287 - origin.z
        fx0, fx1 = lo_r.x + 0.016, hi_r.x
        back_m = cap_slot if cap_slot is not None else 0
        for box_a, box_b in (
            ((fx0, lo_r.y, lo_r.z), (fx1 - 0.002, hi_r.y, wz0)),
            ((fx0, lo_r.y, wz1), (fx1 - 0.002, hi_r.y, hi_r.z)),
            ((fx0, lo_r.y, wz0), (fx1 - 0.002, wy0, wz1)),
            ((fx0, wy1, wz0), (fx1 - 0.002, hi_r.y, wz1)),
        ):
            _add_box(b, box_a, box_b, 0)
        for box_a, box_b in (
            ((fx1 - 0.002, lo_r.y, lo_r.z), (fx1, hi_r.y, wz0)),
            ((fx1 - 0.002, lo_r.y, wz1), (fx1, hi_r.y, hi_r.z)),
            ((fx1 - 0.002, lo_r.y, wz0), (fx1, wy0, wz1)),
            ((fx1 - 0.002, wy1, wz0), (fx1, hi_r.y, wz1)),
        ):
            _add_box(b, box_a, box_b, back_m)
        # Pull handle bar on the front-south bezel
        _add_box(b, (lo_r.x, lo_r.y + 0.018, lo_r.z + 0.028), (fx0, lo_r.y + 0.038, hi_r.z - 0.028), 1)
        return _mesh_from_bmesh(pname, b, mats)

    if low in ('moving hutch door west', 'moving hutch door east') and unique_boxes:
        lo_r, hi_r = Vector(unique_boxes[0][0]) - origin, Vector(unique_boxes[0][1]) - origin
        wx0 = lo_r.x + 0.064
        wx1 = hi_r.x - 0.064
        wz0 = lo_r.z + 0.062
        wz1 = hi_r.z - 0.062
        fy0, fy1 = lo_r.y + 0.022, hi_r.y
        back_m = cap_slot if cap_slot is not None else 0
        for box_a, box_b in (
            ((lo_r.x, fy0, lo_r.z), (hi_r.x, fy1 - 0.003, wz0)),
            ((lo_r.x, fy0, wz1), (hi_r.x, fy1 - 0.003, hi_r.z)),
            ((lo_r.x, fy0, wz0), (wx0, fy1 - 0.003, wz1)),
            ((wx1, fy0, wz0), (hi_r.x, fy1 - 0.003, wz1)),
        ):
            _add_box(b, box_a, box_b, 0)
        for box_a, box_b in (
            ((lo_r.x, fy1 - 0.003, lo_r.z), (hi_r.x, fy1, wz0)),
            ((lo_r.x, fy1 - 0.003, wz1), (hi_r.x, fy1, hi_r.z)),
            ((lo_r.x, fy1 - 0.003, wz0), (wx0, fy1, wz1)),
            ((wx1, fy1 - 0.003, wz0), (hi_r.x, fy1, wz1)),
        ):
            _add_box(b, box_a, box_b, back_m)
        kx = hi_r.x - 0.032 if 'west' in low else lo_r.x + 0.032
        _add_box(b, (kx - 0.015, lo_r.y, (lo_r.z + hi_r.z) * 0.5 - 0.018), (kx + 0.015, fy0, (lo_r.z + hi_r.z) * 0.5 + 0.018), 1)
        return _mesh_from_bmesh(pname, b, mats)

    if low == 'barbecue lid' and unique_boxes:
        # Domed red kettle lid matching the 0.68 m bowl diameter
        lo_r, hi_r = Vector(unique_boxes[0][0]) - origin, Vector(unique_boxes[0][1]) - origin
        mid = (lo_r + hi_r) * 0.5
        _add_cyl(b, (mid.x - 0.34, mid.y - 0.34, hi_r.z - 0.22), (mid.x + 0.34, mid.y + 0.34, hi_r.z - 0.04), 'z', 16, 0)
        _add_box(b, (mid.x - 0.06, mid.y - 0.015, hi_r.z - 0.04), (mid.x + 0.06, mid.y + 0.015, hi_r.z), 1)
        return _mesh_from_bmesh(pname, b, mats)

    # Tiny point-marker boxes in `stereo shelf`, `magazine rack` and `bookcase` (< 2 cm) represent books, sleeves or magazines!
    for idx_b, bx in enumerate(unique_boxes):
        lo_r = Vector(bx[0]) - origin
        hi_r = Vector(bx[1]) - origin
        span = hi_r - lo_r
        mid = (lo_r + hi_r) * 0.5
        if 'book' in low and min(span.x, span.y, span.z) < 0.025:
            if span.x > 0.05:   # Lisa's bookcase (aligned along X)
                _add_box(b, (mid.x - 0.09, mid.y - 0.014, mid.z - 0.10), (mid.x + 0.09, mid.y + 0.014, mid.z + 0.10), 0)
            else:               # TV room stereo shelf (aligned along Y)
                _add_box(b, (mid.x - 0.015, mid.y - 0.10, mid.z - 0.11), (mid.x + 0.015, mid.y + 0.10, mid.z + 0.11), 0)
        elif 'record sleeve' in low:
            _add_box(b, (mid.x - 0.008, mid.y - 0.15, mid.z - 0.15), (mid.x + 0.008, mid.y + 0.15, mid.z + 0.15), 0)
        elif 'magazine' in low:
            _add_box(b, (mid.x - 0.006, mid.y - 0.11, mid.z - 0.14), (mid.x + 0.006, mid.y + 0.11, mid.z + 0.14), 0)
        elif any(k in low for k in ('knob', 'shade', 'globe', 'paper roll', 'shaker', 'glass', 'cup', 'vase', 'plate', 'bowl')):
            ax = 'x' if 'tv knob' in low or 'paper roll' in low and span.x > span.y else 'y' if 'record knob' in low else 'z'
            # Expand tiny point-selected tableware slightly to natural size if box was a centre-picker
            if any(k in low for k in ('glass', 'vase', 'plate', 'bowl')) and max(span.x, span.y) < 0.08:
                rx = 0.09 if 'plate' in low else 0.06 if 'bowl' in low else 0.032
                rz = 0.014 if 'plate' in low else 0.045 if 'bowl' in low else 0.065
                _add_cyl(b, (mid.x - rx, mid.y - rx, lo_r.z), (mid.x + rx, mid.y + rx, lo_r.z + rz * 2.0), 'z', 14, 0)
            else:
                _add_cyl(b, lo_r, hi_r, ax, 16, 0)
        elif 'screwdriver' in low:
            if idx_b == 0:   # upper grip handle
                _add_cyl(b, (mid.x - 0.016, mid.y - 0.016, lo_r.z), (mid.x + 0.016, mid.y + 0.016, hi_r.z), 'z', 12, 1)
            else:            # steel shaft
                _add_cyl(b, (mid.x - 0.005, mid.y - 0.005, lo_r.z), (mid.x + 0.005, mid.y + 0.005, hi_r.z + 0.06), 'z', 8, 0)
        elif low == 'hammer':
            if idx_b == 0:   # vertical wooden shaft
                _add_cyl(b, (mid.x - 0.014, mid.y - 0.014, lo_r.z), (mid.x + 0.014, mid.y + 0.014, hi_r.z + 0.02), 'z', 10, 1)
            else:            # steel claw head
                _add_box(b, (lo_r.x - 0.06, mid.y - 0.016, lo_r.z), (hi_r.x, mid.y + 0.016, lo_r.z + 0.035), 0)
        elif any(k in low for k in ('rake', 'yard broom', 'shovel')):
            if idx_b == 0:   # long wooden pole
                _add_cyl(b, (mid.x - 0.015, mid.y - 0.015, lo_r.z), (mid.x + 0.015, mid.y + 0.015, hi_r.z + 0.08), 'z', 10, 1)
            else:            # tool head at top
                _add_box(b, (mid.x - 0.02, lo_r.y + 0.02, lo_r.z), (mid.x + 0.02, hi_r.y - 0.02, min(hi_r.z, lo_r.z + 0.20)), 0)
        elif 'antenna' in low:
            # Slender rabbit-ear rod running diagonally across its split box
            p0 = Vector((mid.x, lo_r.y if 'north' in low else hi_r.y, lo_r.z))
            p1 = Vector((mid.x, hi_r.y if 'north' in low else lo_r.y, hi_r.z))
            seg = p1 - p0
            res = bmesh.ops.create_cone(b, cap_ends=True, segments=8, radius1=0.005, radius2=0.003, depth=max(seg.length, 0.05))
            q = Vector((0, 0, 1)).rotation_difference(seg.normalized()).to_matrix()
            bmesh.ops.rotate(b, cent=(0, 0, 0), matrix=q, verts=res['verts'])
            bmesh.ops.translate(b, vec=(p0 + p1) * 0.5, verts=res['verts'])
            for f in {f for v in res['verts'] for f in v.link_faces}:
                f.material_index = 0
        elif low == 'moving patio door':
            ym = (lo_r.y + hi_r.y) * 0.5
            _add_box(b, (lo_r.x, ym - 0.02, lo_r.z), (hi_r.x, ym + 0.02, hi_r.z), 0)
        else:
            _add_box(b, lo_r, hi_r, idx_b % 2)

    if cap_slot is not None and unique_boxes and 'door' in low:
        lo_r, hi_r = Vector(unique_boxes[0][0]) - origin, Vector(unique_boxes[0][1]) - origin
        span = hi_r - lo_r
        if span.x <= min(span.y, span.z):
            _add_box(b, (hi_r.x - 0.002, lo_r.y + 0.002, lo_r.z + 0.002), (hi_r.x + 0.001, hi_r.y - 0.002, hi_r.z - 0.002), cap_slot)
        elif span.y <= min(span.x, span.z):
            _add_box(b, (lo_r.x + 0.002, hi_r.y - 0.002, lo_r.z + 0.002), (hi_r.x - 0.002, hi_r.y + 0.001, hi_r.z - 0.002), cap_slot)

    return _mesh_from_bmesh(pname, b, mats)


def build_clean_prop(scene, prop: dict, spec: dict, report: dict, helpers: dict) -> None:
    """Clean-room replacement for `build_prop` when `--clean` builds a `"source": {"game": ...}` prop."""
    flat_material = helpers['flat_material']
    placement = helpers['placement']
    link = helpers['link']
    link_part = helpers['link_part']
    shape_mesh = helpers['shape_mesh']
    plain = helpers['plain']
    join = helpers['join']
    bounds = helpers['bounds']

    room_name = spec['room']
    size = clean_prop_size(room_name, prop)
    origin = placement(prop['at'], size, spec)
    me = _build_parent_body(room_name, prop, size, origin, spec, flat_material)

    properties = {'kind': 'prop', 'tag': prop['tag'], 'solid': prop.get('solid', True), 'closed': prop.get('closed', False)}
    if any(op.get('shutter') == prop['name'] for op in spec['openings']):
        properties['portal_key'] = prop['name']
    if 'behaviour' in prop:
        properties['behaviour'] = prop['behaviour']
    for key in ('swings', 'material', 'surface', 'mass', 'has_place'):
        if key in prop:
            properties[key] = prop[key]
    if 'vessel' in prop:
        properties['vessel'] = prop['vessel'].get('mouth', [0, 0, 1])
    if 'tap' in prop:
        points = [prop['tap']['spout']] + [corner for box in prop['tap'].get('basins', []) for corner in box]
        properties['tap'] = [c for point in points for c in Vector(point) - origin]
        if 'shower' in prop['tap']:
            properties['tap_shower'] = list(Vector(prop['tap']['shower']) - origin)
        if prop['tap'].get('round'):
            properties['tap_round'] = True
        for key in ('fills', 'drain'):
            if key in prop['tap']:
                properties['tap_' + key] = prop['tap'][key]

    ob = link(scene, prop['name'], me, origin, **properties)
    report['props'][prop['name']] = {
        'tag': prop['tag'],
        'size': [round(v, 3) for v in size],
        'at': [round(v, 3) for v in origin],
        'parts': 1,
        'faces': len(me.polygons),
    }

    for piece in prop.get('split', []):
        if piece.get('remove'):
            continue
        part = _build_split_mesh(prop, piece, origin, size, flat_material)
        if 'hole' in piece and 'hole' in helpers:
            helpers['hole'](part, piece['hole'], origin)
        link_part(scene, ob, piece, prop, part)

    whole = [v.co.copy() for v in me.vertices]
    contact_boxes, contact_surfaces = [], []
    for piece in prop.get('add', []):
        part = shape_mesh(piece, origin, spec)
        if 'game_texture' in piece:
            # Paint front face as a clean cream canvas ready for runtime `media/pictures/` override
            helpers['show_clean_canvas'](part, piece, origin, spec)
        whole += [v.co.copy() for v in part.vertices]
        if prop['tag'] == 'grabbable' and plain(piece):
            if 'surface' in piece:
                lo, hi = bounds([v.co for v in part.vertices])
                contact_boxes.extend([lo.x, lo.z, -hi.y, hi.x, hi.z, -lo.y])
                contact_surfaces.append(piece['surface'])
            join(me, part)
            lo, hi = bounds([v.co for v in me.vertices])
            report['props'][prop['name']]['size'] = [round(v, 3) for v in hi - lo]
            report['props'][prop['name']]['at'] = [round(v, 3) for v in origin + Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))]
        else:
            link_part(scene, ob, piece, prop, part)
    if contact_surfaces:
        ob['contact_boxes'] = contact_boxes
        ob['contact_surfaces'] = '|'.join(contact_surfaces)
    if prop.get('add') and whole:
        lo, hi = bounds(whole)
        report['props'][prop['name']]['whole'] = [round(v, 3) for v in hi - lo]
    print('CLEAN PROP', prop['name'], 'size', [round(v, 2) for v in size], 'at', [round(v, 2) for v in origin])
