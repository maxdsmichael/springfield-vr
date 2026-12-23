"""Bake the player's Classic tavern scenery into one local vertex-coloured mesh.

A second copy goes beside the report, for tools/stuff.py: the plain colours, smooth sides, and in its texture
coordinates which thing of the study every corner belongs to. The PC lights that one itself.
"""
import json
from math import radians
from pathlib import Path
import sys

import bpy
import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).parent))
from room_acoustics import Survey, finish

source, room, output, report_path = map(Path, sys.argv[sys.argv.index('--') + 1:])
spec = json.loads(room.read_text(encoding='utf-8'))
bar = spec['room'] == 'moes'
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
# Read geometry only. The room spec owns the floor, walls, ceiling and playable table.
with bpy.data.libraries.load(str(source), link=False) as (library, into):
    if '06   Pool and pendant' not in library.collections:
        raise ValueError('Expected the Classic tavern study with a Pool and pendant collection.')
    into.collections = [c for c in library.collections if c[:2].isdigit() and
                        ((bar and int(c[:2]) <= 17 and c[:2] != '06') or 30 <= int(c[:2]) <= 40)]
for collection in into.collections:
    scene.collection.children.link(collection)
for obj in scene.objects:
    if obj.type in ('CURVE', 'FONT'):
        obj.data.resolution_u = 3
        obj.data.bevel_resolution = 0
    for mod in obj.modifiers:
        if mod.type == 'BEVEL':
            mod.segments = 1

bar_spec = json.loads((room.parents[1] / 'moes' / 'spec.json').read_text(encoding='utf-8'))
offset = Vector((*[s / 2 for s in bar_spec['size']], 0))
ox, oy = spec.get('offset', [0, 0])
w, d = spec['size']
survey = Survey()


def material(name):
    # The study's paint swatches describe colour only. Identify the major
    # finishes before merging them into one vertex-coloured mesh per room.
    name = name.lower()
    for key, words in (
        ('cloth', ('cushion', 'booth', 'upholstery', 'towel', 'glove', 'seat pad')),
        ('ceramic', ('tile', 'glazed field', 'bullnose', 'basin', 'urinal', 'bowl', 'porcelain', 'tank', 'toilet')),
        ('glass', ('mirror', 'glass', 'bottle', 'pane ')),
        ('metal', ('pipe', 'brass', 'steel', 'tap', 'chrome', 'drain', 'grille')),
        ('paper', ('paper', 'poster', 'ticket', 'bill')),
        ('plaster', ('plaster', 'plinth')),
    ):
        if any(word in name for word in words):
            return key
    return 'wood'


def include(obj):
    name = obj.name.split('.')[0]
    if name in ('Grout', 'Tile', 'Ceiling', 'Long wall', 'End wall', 'Shade end', 'Table sight',
                'Potted ball', 'Return mouth', 'Lobby lid', 'Hall floor', 'Hall tile', 'Floor bed',
                'Quarry tile', 'Drop ceiling', 'End', 'Centre partition', 'Far wall', 'Lobby wall',
                'Top infill', 'Rear lintel', 'Jamb', 'Architrave', 'Head', 'Threshold', 'West return'):
        return False
    # Doors and the two wall-hung urinals come from the room specs. Skip
    # their study copies, including the open-sided ones in earlier files.
    parent = obj.parent
    while parent:
        if spec['room'] == 'moes-men' and parent.name.split('.')[0] == 'Wall fixture':
            return False
        if parent.name.startswith(('A •', 'B •', 'C •')):
            return False
        parent = parent.parent
    center = obj.matrix_world @ (sum((Vector(p) for p in obj.bound_box), Vector()) / 8) + offset
    if not bar:
        return ox <= center.x < ox + w and oy <= center.y < oy + d
    if center.x < -.005:
        return False
    if center.x < .25 and abs(center.y - offset.y) < .62 and name in (
            'Door', 'Door casing', 'Door knob', 'Porthole rim', 'Round glass', 'Fastener', 'Glass glint', 'Bead', 'Panel trim'):
        return False
    return True


graph = bpy.context.evaluated_depsgraph_get()
entrance = next((o for o in bar_spec['openings'] if o['name'] == 'street'), None)


def refit(part, name, collection):
    """Keep all three booths. Open the dado under the east fan instead."""
    if not bar or not entrance or not part.vertices:
        return
    if collection == '12':
        part.transform(Matrix.Translation((0, -.25, 0)))
    elif name in ('Dartboard', 'Wire') and collection == '07':
        part.transform(Matrix.Translation((0, -4.095, 0)))
    elif ((collection == '07' and name in ('Jukebox', 'Speaker', 'Speaker slat', 'Record window', 'Selector'))
          or (collection == '14' and name in ('Single', 'Index', 'Speaker lattice'))):
        part.transform(Matrix.Translation((0, -3.78, 0)))
    elif name in ('Fan plate', 'Fan', 'Vent blade', 'Hub'):
        for v in part.vertices:
            v.co.z = 2.35 + (v.co.z - 2.168) * .56
            v.co.y *= .56
    if name not in ('Panel trim', 'Bead') or min(v.co.x for v in part.vertices) < offset.x - .12:
        return
    if min(v.co.z for v in part.vertices) >= entrance['height']:
        return
    left = entrance['from'] - offset.y
    right = left + entrance['width']
    bm = bmesh.new()
    bm.from_mesh(part)
    for y in (left, right):
        bmesh.ops.bisect_plane(bm, geom=list(bm.verts) + list(bm.edges) + list(bm.faces),
                               plane_co=(0, y, 0), plane_no=(0, 1, 0), dist=.00001)
    cut = [f for f in bm.faces if left < f.calc_center_median().y < right]
    bmesh.ops.delete(bm, geom=cut, context='FACES')
    bm.to_mesh(part)
    bm.free()


# Things that shine by themselves. They keep their colour in the dark.
GLOWS = {'01 Lens', '01 Exit plate', '01 Exit', '07 Record window', '10 Marquee face', '10 Letter', '10 Lamp', '10 Dial face', '10 Strip',
         '10 Reading', '10 Red beacon', '10 Beacon glint', '12 Header face', '12 Vending', '13 Beer sign face', '13 Sign', '17 Tube',
         '17 Neon', '37 Lamp', '40 Strip', '40 Reflector'}


# The standalone pool scene still sees the study's original windows.
# Keep them separate so the PC town can supply its actual street instead.
fixtures = ([], [], [], [], [])
windows = ([], [], [], [], [])
names = {}
lintels = set()
for obj in scene.objects:
    if obj.type not in ('MESH', 'CURVE', 'FONT') or obj.hide_render:
        continue
    if not include(obj):
        continue
    evaluated = obj.evaluated_get(graph)
    part = evaluated.to_mesh()
    if not part or not part.materials:
        evaluated.to_mesh_clear()
        continue
    part.transform(evaluated.matrix_world)
    name = obj.name.split('.')[0]
    refit(part, name, obj.users_collection[0].name[:2])
    if not part.polygons:
        evaluated.to_mesh_clear()
        continue
    if name == 'Lintel':
        # Some studies contain two copies of each rail, exactly coincident.
        key = tuple(sorted(tuple(round(x, 5) for x in v.co) for v in part.vertices))
        if key in lintels:
            evaluated.to_mesh_clear()
            continue
        lintels.add(key)
    glazing = bar and name in ('Window divider', 'Window frame', 'Diamond', 'Lintel',
                             'Door', 'Door casing', 'Door knob', 'Porthole rim', 'Round glass',
                             'Fastener', 'Glass glint')
    positions, faces, colours, plain, things = windows if glazing else fixtures
    thing = f'{obj.users_collection[0].name.split()[0]} {name}'
    names.setdefault(thing, len(names))
    base = len(positions)
    positions.extend(v.co + offset for v in part.vertices)
    survey.add(positions[base:], (p.vertices for p in part.polygons), material(obj.name))
    for poly in part.polygons:
        rgb = part.materials[poly.material_index].diffuse_color
        # The study uses flat swatches. Bake the direction of the overhead light once.
        shade = 0.81 + 0.18 * poly.normal.z + 0.09 * poly.normal.x
        if sum(rgb[:3]) > 1.85:
            shade = 1.0
        faces.append(tuple(base + i for i in poly.vertices))
        colours.extend([tuple(min(1, c * shade) for c in rgb[:3]) + (1.0,)] * len(poly.vertices))
        plain.extend([tuple(rgb[:3]) + (1.0,)] * len(poly.vertices))
        things.append(thing)
    evaluated.to_mesh_clear()

if not fixtures[1]:
    output.unlink(missing_ok=True)
    report_path.with_name('tavern.glb').unlink(missing_ok=True)
    print('BAKED empty scenery for', spec['room'])
    sys.exit(0)

# Include the actual shell and table, too. Only the scenery goes into this GLB.
with bpy.data.libraries.load(str(report_path.with_name('room.blend')), link=False) as (library, into):
    into.objects = library.objects
for obj in into.objects:
    if obj and obj.type == 'MESH':
        survey.add((obj.matrix_world @ v.co for v in obj.data.vertices),
                   (p.vertices for p in obj.data.polygons), 'cloth' if obj.get('behaviour') == 'pool' else finish(obj, spec))
report = json.loads(report_path.read_text(encoding='utf-8'))
report['acoustics'] = survey.measure(spec)
report_path.write_text(json.dumps(report, indent=1), encoding='utf-8')

def add(label, positions, faces, colours):
    mesh = bpy.data.meshes.new(label)
    mesh.from_pydata(positions, [], faces)
    paint = mesh.color_attributes.new(name='Color', type='BYTE_COLOR', domain='CORNER')
    paint.data.foreach_set('color', [c for rgba in colours for c in rgba])
    scenery = bpy.data.objects.new(label, mesh)
    scene.collection.objects.link(scenery)
    scenery.select_set(True)
    bpy.context.view_layer.objects.active = scenery
    return scenery


def write(path, **more):
    bpy.ops.export_scene.gltf(filepath=str(path), export_format='GLB', use_selection=True, export_materials='NONE',
                              export_vertex_color='ACTIVE', export_cameras=False, **more)


bpy.ops.object.select_all(action='DESELECT')
baked = [add(label, *kind[:3]) for label, kind in [('Tavern', fixtures), ('StudyWindows', windows)] if kind[1]]
write(output, export_normals=False, export_texcoords=False)

for scenery in baked:
    bpy.data.objects.remove(scenery)
for label, kind, glow in [('Tavern', fixtures, False), ('TavernLights', fixtures, True), ('StudyWindows', windows, None)]:
    positions, faces, _, plain, things = kind
    corners, start, some = [], 0, []
    for face, thing in zip(faces, things):
        if glow is None or glow == (thing in GLOWS):
            some.append((face, thing))
            corners.extend(plain[start:start + len(face)])
        start += len(face)
    if not some:
        continue
    used = sorted({v for face, _ in some for v in face})
    number = {v: i for i, v in enumerate(used)}
    scenery = add(label, [positions[v] for v in used], [tuple(number[v] for v in face) for face, _ in some], corners)
    scenery.data.polygons.foreach_set('use_smooth', [True] * len(some))
    scenery.data.set_sharp_from_angle(angle=radians(40))
    which = scenery.data.uv_layers.new(name='thing')
    which.data.foreach_set('uv', [n for face, thing in some for _ in face for n in (names[thing], 0)])
    scenery['names'] = list(names)
write(report_path.with_name('tavern.glb'), export_normals=True, export_texcoords=True, export_extras=True)
print('BAKED tavern:', len(fixtures[1]) + len(windows[1]), 'faces')
