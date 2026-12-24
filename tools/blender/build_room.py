"""Builds one room from its spec: a clean shell at real sizes, plus props lifted out of the game's house
(or taken from a model in models/), each resized and placed on its own.

Run by tools/build.py, which opens the imported game house first:
    blender -b out/game.blend --python tools/blender/build_room.py -- rooms/<room>/spec.json out/rooms/<room>

Writes room.blend, room.glb, report.json (built sizes, used by tools/check.py) and shots/*.png (the
spec's fixed cameras, drawn in plain clay so they hold no game art and can be committed).

Coordinates are the room's own: metres, origin at the inside south-west corner at floor level,
x east, y north, z up. "offset" in the spec then moves the finished room to its place in the house.

Every object carries custom properties that end up as glTF extras, which the app reads:
    kind       wall, floor, ceiling, beyond, trim, sky, prop or part
    tag        fixed, opens, grabbable, or moves (a part the app turns or slides)
    solid      false for flat things you walk over (rugs); the app gives them no body collision
    closed     true for shut boxes (a fridge, a cupboard): hands meet one solid box, not the exact shell
    hinge, swing, door, handle   a door in a doorway: its hinge line, how far it opens, where it starts, its knobs
    entrance   true on the front door: the way into the house, which the player opens himself
    dome       true on an outdoor room's sky dome: drawn unlit, and left out of the ink outlines
    slide, shapes   a drawer or a sliding door: the way it runs, how far, how much is hidden when shut; the boxes it is made of
    spin, click, pivot   a part that turns freely: its axis and drag, its ratchet's sound, a point on its axle
    behaviour  the godot/behaviours/<name>.gd script that runs this prop, if any
    switches   on a light switch: the room whose lights it turns, if not its own (the porch light's, in the hall)
"""
import json
import math
import os
import shutil
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import tessellate_polygon

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
import driveway  # noqa: E402
import picture_map  # noqa: E402  (plain arithmetic for "game_texture", shared with tools/test_tools.py)
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import yard_meshes  # noqa: E402  (organic swept trees, multi-lobe foliage crowns, and striped catenary hammocks)

GAP = 0.02           # floor-standing props stop this far short of a wall they are flush to
# A door in a doorway (docs/room-spec.md, "Doors"), in metres
CASING = 0.07        # the frame's moulding round the opening, on each face of the wall: how wide...
CASING_DEPTH = 0.02  # ...and how far it stands off the wall
LINING = 0.015       # the boards lining the opening's sides and top
LEAF = 0.04          # the door's own thickness
LEAF_GAP = 0.003     # between the door and its lining
FLOOR_GAP = 0.01     # under the door
CLOSET_LAP = 0.005   # how far the door of a closet laps over the wall round its hole
SILL = 0.008         # how high a front door's sill board stands, on the outside of the door (under the body's notice)
KNOB_HEIGHT = 0.95   # the middle of a knob, off the floor
BACKSET = 0.065      # from the door's free edge to the middle of its knob
LOCK_ABOVE = 0.15    # the thumb-turn sits this far above the knob
ARC = 16             # pieces in a round top's half circle
# A cupboard's drawers (docs/room-spec.md, "Built-in furniture"), in metres
DRAWER_ROW = 0.16    # how tall each drawer is, above a cupboard's doors
DRAWER_WALL = 0.012  # its sides, back and bottom
DRAWER_DEEP = 0.5    # its box is as deep as the carcass allows, up to this
DRAWER_OUT = 0.75    # it runs out this share of its depth
SLIDE_SHAPES = 12    # a sliding part of up to this many loose pieces is felt piece by piece (a drawer is open at the top)
SKIN = 0.004         # solid things may touch, or sink this far into each other, before the build calls it passing through
CREASE = 30          # degrees: on model props, edges sharper than this stay sharp, the rest are smoothed


def fail(message: str) -> None:
    print('ERROR', message)
    sys.exit(1)


# ---------- materials ----------

def linear(hex_colour: str) -> list[float]:
    """#RRGGBB (sRGB, as written in specs) to the linear RGBA Blender's shader inputs expect."""
    c = [int(hex_colour[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c] + [1.0]


def flat_material(name: str, hex_colour: str) -> bpy.types.Material:
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    shader = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    shader.inputs['Base Color'].default_value = linear(hex_colour)
    shader.inputs['Roughness'].default_value = 1.0
    m.diffuse_color = linear(hex_colour)
    return m


# ---------- geometry helpers ----------

def bounds(points) -> tuple[Vector, Vector]:
    return (Vector([min(p[i] for p in points) for i in range(3)]),
            Vector([max(p[i] for p in points) for i in range(3)]))


def inside(point, box) -> bool:
    return all(box[0][i] <= point[i] <= box[1][i] for i in range(3))


def loose_pieces(mesh) -> list[set[int]]:
    """The mesh's face indices, grouped into pieces that share no edge with each other."""
    b = bmesh.new()
    b.from_mesh(mesh)
    seen, pieces = set(), []
    for face in b.faces:
        if face.index in seen:
            continue
        piece, stack = set(), [face]
        seen.add(face.index)
        while stack:
            f = stack.pop()
            piece.add(f.index)
            for other in (o for e in f.edges for o in e.link_faces):
                if other.index not in seen:
                    seen.add(other.index)
                    stack.append(other)
        pieces.append(piece)
    b.free()
    return pieces


def link(scene, name: str, mesh, location=(0, 0, 0), **properties) -> bpy.types.Object:
    ob = bpy.data.objects.new(name, mesh)
    ob.location = location
    for key, value in properties.items():
        ob[key] = value
    scene.collection.objects.link(ob)
    return ob


def box_mesh(name: str, lo, hi, material) -> bpy.types.Mesh:
    b = bmesh.new()
    bmesh.ops.create_cube(b, size=1.0)
    lo, hi = Vector(lo), Vector(hi)
    bmesh.ops.scale(b, vec=hi - lo, verts=b.verts)
    bmesh.ops.translate(b, vec=(lo + hi) / 2, verts=b.verts)
    me = bpy.data.meshes.new(name)
    b.to_mesh(me)
    b.free()
    me.materials.append(material)
    return me


def plan_mesh(name: str, plan: list, z0: float, z1: float, material) -> bpy.types.Mesh:
    """A block with any outline seen from above ("plan": its corners in order), from z0 up to z1: an
    L-shaped wall in one piece, so no line is drawn where two boxes would have met."""
    b = bmesh.new()
    low = [b.verts.new((x, y, z0)) for x, y in plan]
    high = [b.verts.new((x, y, z1)) for x, y in plan]
    for i in range(len(plan)):
        b.faces.new([low[i - 1], low[i], high[i], high[i - 1]])
    bmesh.ops.triangulate(b, faces=[b.faces.new(low), b.faces.new(high)])
    bmesh.ops.recalc_face_normals(b, faces=b.faces)
    me = bpy.data.meshes.new(name)
    b.to_mesh(me)
    b.free()
    me.materials.append(material)
    return me


def wedge_mesh(name: str, lo, hi, up: str, material, base=0.0):
    """A box whose top slopes: level with its bottom along the edge away from the wall `up`, and full
    height along the edge toward it. Returns the mesh, and the slope the body walks up, as build_stairs
    gives a flight's: four corners for each side (under the ground at its foot, its top, the end of a
    level stretch past the top, and under the top), for godot/house.gd to make solid."""
    lo, hi = Vector(lo), Vector(hi)
    axis = 1 if up in ('north', 'south') else 0
    foot, top = (lo[axis], hi[axis]) if up in ('north', 'east') else (hi[axis], lo[axis])
    way = 1 if top > foot else -1
    rise, run = hi.z - lo.z, abs(top - foot)

    def point(across: int, along: float, z: float) -> Vector:   # across: its two sides. along: metres from its foot, toward the top
        p = Vector((0.0, 0.0, lo.z + z))
        p[axis], p[1 - axis] = foot + way * along, (lo, hi)[across][1 - axis]
        return p

    b = bmesh.new()
    # Where the low end meets a paved path its top is already above the
    # lawn. Carry the underside all the way down on both exposed shoulders.
    profile = [(0, 0), (run, rise), (run, -base)]
    if base > 0:
        profile.append((0, -base))
    a, b_side = [[b.verts.new(point(across, along, z)) for along, z in profile] for across in (0, 1)]
    b.faces.new(a)
    b.faces.new(b_side)
    for i in range(len(profile)):
        b.faces.new((a[i-1], a[i], b_side[i], b_side[i-1]))
    bmesh.ops.recalc_face_normals(b, faces=b.faces)
    me = bpy.data.meshes.new(name)
    b.to_mesh(me)
    b.free()
    me.materials.append(material)
    under, over = 0.05, 0.3
    ramp = [c for across in (0, 1) for along, z in ((-under * run / rise, -under), (run, rise), (run + over, rise), (run, -under))
            for c in point(across, along, z)]
    return me, ramp


def add_dots(me, name: str, lo, hi, dots: dict) -> None:
    """Colour the holes into both faces of a pegboard. A second layer of dark
    squares just above the board fights the wood for the same pixels in VR."""
    lo, hi = Vector(lo), Vector(hi)
    size = hi - lo
    thin = min(range(3), key=lambda i: size[i])
    a, c = [i for i in range(3) if i != thin]
    step, half = dots['step'], dots['size'] / 2

    def cuts(axis):
        n = max(1, int(size[axis] / step))
        start = lo[axis] + (size[axis] - (n - 1) * step) / 2
        return [lo[axis]] + [start + i * step + edge for i in range(n) for edge in (-half, half)] + [hi[axis]]

    b = bmesh.new()
    xs, zs = cuts(a), cuts(c)
    rims = []
    for depth in (lo[thin], hi[thin]):
        grid = []
        for x in xs:
            row = []
            for z in zs:
                v = Vector()
                v[thin], v[a], v[c] = depth, x, z
                row.append(b.verts.new(v))
            grid.append(row)
        for i in range(1, len(xs)):
            for j in range(1, len(zs)):
                face = b.faces.new((grid[i-1][j-1], grid[i][j-1], grid[i][j], grid[i-1][j]))
                if i % 2 == 0 and j % 2 == 0:
                    face.material_index = len(me.materials)
        rims.append([row[0] for row in grid[:-1]] + grid[-1][:-1] +
                    [row[-1] for row in grid[:0:-1]] + grid[0][:0:-1])
    front, back = rims
    for i in range(len(front)):
        b.faces.new((front[i-1], front[i], back[i], back[i-1]))
    bmesh.ops.recalc_face_normals(b, faces=list(b.faces))
    b.to_mesh(me)
    b.free()
    me.materials.append(flat_material('dots ' + name, dots['colour']))


# ---------- the game house, taken apart ----------

class GameParts:
    """The game house's single mesh, split into loose parts (connected pieces of geometry).
    A prop claims the parts whose centre lies inside one of its "game" boxes (game units)."""

    def __init__(self):
        meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH']
        if len(meshes) != 1:
            fail('expected the game house as one mesh, found %d meshes' % len(meshes))
        game = meshes[0]
        self.materials = list(game.data.materials)
        self.bm = bmesh.new()
        self.bm.from_mesh(game.data)
        self.bm.transform(game.matrix_world)
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=0.001)  # ripped meshes are split at every UV seam
        self.uv = self.bm.loops.layers.uv.active
        self.parts = self._connected_pieces()

    def _connected_pieces(self) -> list[dict]:
        seen, parts = set(), []
        for start in self.bm.verts:
            if start.index in seen:
                continue
            seen.add(start.index)
            stack, piece = [start], []
            while stack:
                v = stack.pop()
                piece.append(v)
                for e in v.link_edges:
                    w = e.other_vert(v)
                    if w.index not in seen:
                        seen.add(w.index)
                        stack.append(w)
            lo, hi = bounds([v.co for v in piece])
            parts.append({'verts': piece, 'lo': lo, 'hi': hi, 'centre': (lo + hi) / 2, 'used': False})
        return parts

    def picture(self, key: str):
        """The game's own material whose picture's name contains `key`, and the faces that show it
        (in game coordinates), or None if the game files have no such picture."""
        for i, m in enumerate(self.materials):
            nodes = m.node_tree.nodes if m and m.node_tree else []
            if any(n.type == 'TEX_IMAGE' and n.image and key in n.image.name for n in nodes):
                faces = [f for f in self.bm.faces if f.material_index == i]
                if faces:
                    self.bm.normal_update()   # the house was moved into place without updating its normals
                    return m, faces
        return None

    def take(self, source: dict) -> list[dict]:
        taken = []
        for p in self.parts:
            if p['used'] or max(p['hi'] - p['lo']) < source.get('min_span', 0):
                continue
            if any(inside(p['centre'], b) for b in source['game']):
                p['used'] = True
                taken.append(p)
        return taken

    def geometry(self, parts: list[dict]) -> dict:
        """Vertices, faces, per-corner UVs and material indices of the given parts."""
        g = {'co': [], 'faces': [], 'uvs': [], 'mats': []}
        index = {}
        # In the game's own face order, so every build gives the same mesh: a set's order changes from run
        # to run, and "cap" then closed a prop's holes in one build and left some open in the next.
        for f in sorted({f for p in parts for v in p['verts'] for f in v.link_faces}, key=lambda f: f.index):
            corners = []
            for loop in f.loops:
                if loop.vert.index not in index:
                    index[loop.vert.index] = len(g['co'])
                    g['co'].append(loop.vert.co.copy())
                corners.append(index[loop.vert.index])
                g['uvs'].append(loop[self.uv].uv.copy() if self.uv else Vector((0, 0)))
            g['faces'].append(corners)
            g['mats'].append(f.material_index)
        return g


def model_geometry(source: dict, models: dict) -> dict:
    """A separate model from models/, merged into one mesh. Optionally thinned ("keep": ratio of faces).
    Preserves flat material colours stored in the GLB for multi-colour models ("coloured": true)."""
    path = os.path.join(ROOT, 'models', models[source['model']]['file'])
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    g = {'co': [], 'faces': [], 'uvs': [], 'mats': [], 'model_mats': []}
    mat_index = {}

    def colour_hex_of(mat) -> str:
        if mat and mat.use_nodes:
            bsdf = next((n for n in mat.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'), None)
            if bsdf:
                rgba = bsdf.inputs['Base Color'].default_value
                srgb = [12.92 * x if x <= 0.0031308 else 1.055 * (max(x, 0.0) ** (1 / 2.4)) - 0.055 for x in rgba[:3]]
                return '#' + ''.join(f'{int(round(min(max(c, 0.0), 1.0) * 255)):02X}' for c in srgb)
        return '#CCCCCC'

    for o in sorted(set(bpy.data.objects) - before, key=lambda obj: obj.name):
        if o.type == 'MESH':
            if 'keep' in source:
                o.modifiers.new('thin', 'DECIMATE').ratio = source['keep']
            data = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
            slot_map = {}
            for idx, m in enumerate(data.materials):
                hx = colour_hex_of(m)
                if hx not in mat_index:
                    mat_index[hx] = len(g['model_mats'])
                    g['model_mats'].append(flat_material(f"model {source['model']} {hx}", hx))
                slot_map[idx] = mat_index[hx]
            if not slot_map:
                if '#CCCCCC' not in mat_index:
                    mat_index['#CCCCCC'] = len(g['model_mats'])
                    g['model_mats'].append(flat_material(f"model {source['model']}", '#CCCCCC'))
                slot_map[0] = mat_index['#CCCCCC']
            base = len(g['co'])
            g['co'] += [o.matrix_world @ v.co for v in data.vertices]
            for p in data.polygons:
                g['faces'].append([base + i for i in p.vertices])
                g['uvs'] += [Vector((0, 0))] * len(p.vertices)
                g['mats'].append(slot_map.get(p.material_index, 0))
        bpy.data.objects.remove(o)
    if not g['co']:
        fail('model %s has no mesh' % path)
    return g


# ---------- props ----------

def scale_for(fit: dict, size: Vector) -> Vector:
    """One axis given: keep proportions. Several: stretch to each, the others take their mean."""
    s = {a: fit[a] / size['xyz'.index(a)] for a in fit}
    mean = sum(s.values()) / len(s)
    return Vector([s.get(a, mean) for a in 'xyz'])


def placement(at: dict, size: Vector, spec: dict) -> Vector:
    """Where the prop's bottom-centre goes in the room."""
    width, depth = spec['size']
    z = at.get('z', 'floor')
    gap = GAP if z == 'floor' else 0.0
    x, y = at.get('x', 0.0), at.get('y', 0.0)
    flush = at.get('flush')
    if flush == 'west':
        x = gap + size.x / 2
    elif flush == 'east':
        x = width - gap - size.x / 2
    elif flush == 'south':
        y = gap + size.y / 2
    elif flush == 'north':
        y = depth - gap - size.y / 2
    if z == 'floor':
        bottom = 0.0
    elif z == 'ceiling':
        bottom = spec['ceiling'] - size.z
    elif 'centre' in z:
        bottom = z['centre'] - size.z / 2
    else:
        bottom = z['bottom']
    return Vector((x, y, bottom))


def build_prop(scene, prop: dict, game: GameParts, models: dict, spec: dict, report: dict) -> None:
    source = prop['source']
    if 'model' in source:
        g = model_geometry(source, models)
        count = 1
    else:
        parts = game.take(source)
        if not parts:
            fail('prop "%s": no game parts inside its boxes' % prop['name'])
        g = game.geometry(parts)
        count = len(parts)

    lo, hi = bounds(g['co'])
    scale = scale_for(prop['fit'], hi - lo)
    centre = (lo + hi) / 2
    turn = Matrix.Rotation(math.radians(prop.get('rot', 0)), 3, 'Z')
    co = [turn @ Vector([(c[i] - centre[i]) * scale[i] for i in range(3)]) for c in g['co']]
    lo, hi = bounds(co)
    size = hi - lo
    origin = placement(prop['at'], size, spec)
    bottom_centre = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))

    me = bpy.data.meshes.new(prop['name'])
    me.from_pydata([c - bottom_centre for c in co], [], g['faces'])
    if 'colour' in prop:
        me.materials.append(flat_material('prop ' + prop['name'], prop['colour']))
    elif 'model_mats' in g:
        for m in g['model_mats']:
            me.materials.append(m)
        for poly, m in zip(me.polygons, g['mats']):
            poly.material_index = m
    else:
        used = sorted(set(g['mats']))
        for m in used:
            me.materials.append(game.materials[m])
        for poly, m in zip(me.polygons, g['mats']):
            poly.material_index = used.index(m)
    uv_layer = me.uv_layers.new(name='UVMap')
    for i, uv in enumerate(g['uvs']):
        uv_layer.data[i].uv = uv
    me.update()
    if 'model' in source:
        me.shade_smooth()
        me.set_sharp_from_angle(angle=math.radians(CREASE))

    properties = {'kind': 'prop', 'tag': prop['tag'], 'solid': prop.get('solid', True), 'closed': prop.get('closed', False)}
    if any(op.get('shutter') == prop['name'] for op in spec['openings']):
        properties['portal_key'] = prop['name']
    if 'behaviour' in prop:
        properties['behaviour'] = prop['behaviour']
    for key in ('swings', 'material', 'surface', 'mass', 'has_place', 'switches', 'silhouette'):
        if key in prop:
            properties[key] = prop[key]
    if prop.get('behaviour') == 'spirit_level':
        # The live vials sit in sockets in the model. Its fit and turn are baked into the
        # vertices above, so the object's transform alone cannot put them in their seats.
        properties['level_frame'] = [scale.x, scale.z, scale.y, math.radians(prop.get('rot', 0))]
    if 'vessel' in prop:             # the way its mouth faces (godot/lib/vessel.gd)
        properties['vessel'] = prop['vessel'].get('mouth', [0, 0, 1])
    if 'tap' in prop:                # the spout, then each basin's two corners, in the prop's frame (godot/behaviours/tap.gd)
        points = [prop['tap']['spout']] + [corner for box in prop['tap'].get('basins', []) for corner in box]
        properties['tap'] = [c for point in points for c in Vector(point) - origin]
        if 'shower' in prop['tap']:
            properties['tap_shower'] = list(Vector(prop['tap']['shower']) - origin)
        if prop['tap'].get('round'):  # its basins are oval, not square
            properties['tap_round'] = True
        for key in ('fills', 'drain'):   # a plug in its basins, filled in about that many seconds (a bath); how fast a drain lever empties them
            if key in prop['tap']:
                properties['tap_' + key] = prop['tap'][key]
    ob = link(scene, prop['name'], me, origin, **properties)
    report['props'][prop['name']] = {'tag': prop['tag'], 'size': [round(v, 3) for v in size],
                                     'at': [round(v, 3) for v in origin], 'parts': count, 'faces': len(g['faces'])}
    if 'grow' in prop:
        grow(me, origin, prop)
        lo, hi = bounds([v.co for v in me.vertices])   # the checks measure it as grown
        report['props'][prop['name']]['size'] = [round(v, 3) for v in hi - lo]
        size = hi - lo
    if 'cap' in prop:
        cap(me, prop['name'], prop['cap'])
    for piece in prop.get('split', []):
        split_off(scene, ob, piece, prop)
    if 'cap' in prop and prop.get('split'):
        cap(me, prop['name'], prop['cap'], annuli_only=True)
    if prop['tag'] == 'grabbable':
        set_foot_in(me)
    whole = [v.co.copy() for v in me.vertices]   # the prop with every part added to it, for checks.whole
    contact_boxes, contact_surfaces = [], []
    for piece in prop.get('add', []):
        part = shape_mesh(piece, origin, spec)
        if 'game_texture' in piece:
            show_game_picture(part, piece, origin, game, spec)
        whole += [v.co.copy() for v in part.vertices]
        if prop['tag'] == 'grabbable' and plain(piece):   # joined in, so it is carried, and felt, as one thing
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
    # Outline the frames and the edge of each panel. On a pressed
    # fender the intermediate facets are one continuous sweep.
    if prop.get('behaviour') in ('marges_car', 'homers_car'):
        ob['ink_crease'] = 87
        for panel in ob.children:
            panel['ink_crease'] = 77
    if 'park' in prop:
        # The model and its measured panel splits share the original pitch. Rotate their
        # common parent once, then seat the lowest tread on the plane of the paving.
        parking = prop['park']
        low, high = next(b['box'] for b in spec['boxes'] if b['name'] == parking['slope'])
        grade = (high[2] - low[2]) / (high[1] - low[1])
        ob.rotation_euler.x = math.atan(grade) - math.atan(parking['grade'])
        rotation = ob.rotation_euler.to_matrix()
        clearance = min(p.z - grade * p.y for p in (rotation @ v.co for v in me.vertices))
        ob.location.z = low[2] + grade * (origin.y - low[1]) - clearance
        report['props'][prop['name']]['at'] = [round(v, 4) for v in ob.location]
    print('PROP', prop['name'], 'parts', count, 'size', [round(v, 2) for v in size], 'at', [round(v, 2) for v in origin])


def plain(piece: dict) -> bool:
    """An added part that does nothing of its own: not moving, not loose, nothing a hand or water uses."""
    return not piece['name'].startswith('moving ') and 'on' not in piece and not set(piece) & {'loose', 'hinge', 'slide', 'spin', 'knob', 'button', 'swings', 'cloth', 'vessel', 'wheel'}


def join(me, part) -> None:
    """Add a part's faces and colours to a prop's own mesh: a broom's head to the handle the game gave."""
    first = len(me.materials)
    for m in part.materials:
        me.materials.append(m)
    b = bmesh.new()
    b.from_mesh(me)
    old = len(b.faces)
    b.from_mesh(part)
    b.faces.ensure_lookup_table()
    for f in b.faces[old:]:
        f.material_index += first
    b.to_mesh(me)
    b.free()
    bpy.data.meshes.remove(part)


def grow(me, origin: Vector, prop: dict) -> None:
    """Make one piece of a prop bigger in place: every corner inside "box" (room metres, as placed)
    moves away from the point "about" by the factor "by". "by" can be [x, y, z], one factor along each
    axis: [1, 1, 0.5] squashes the piece to half its height toward "about" and keeps its width."""
    g = prop['grow']
    about, moved = Vector(g['about']), 0
    by = Vector(g['by'] if isinstance(g['by'], list) else [g['by']] * 3)
    for v in me.vertices:
        p = origin + v.co
        if inside(p, g['box']):
            v.co = about + (p - about) * by - origin
            moved += 1
    if not moved:
        fail('prop "%s": grow box holds no corners' % prop['name'])


def _extract_boundary_cycles(edges: list) -> list[list]:
    """Walks a set of boundary BMesh edges into simple closed vertex cycles."""
    edge_set = set(edges)
    adj: dict = {}
    for e in edge_set:
        v0, v1 = e.verts
        adj.setdefault(v0, []).append((e, v1))
        adj.setdefault(v1, []).append((e, v0))
    used_edges = set()
    cycles = []
    for start_e in edges:
        if start_e in used_edges:
            continue
        used_edges.add(start_e)
        v_start, v_cur = start_e.verts[0], start_e.verts[1]
        cyc = [v_start]
        ok = True
        while v_cur is not v_start:
            cyc.append(v_cur)
            nxt = next(((ne, nv) for ne, nv in adj.get(v_cur, ()) if ne not in used_edges), None)
            if nxt is None:
                ok = False
                break
            used_edges.add(nxt[0])
            v_cur = nxt[1]
        if ok and len(cyc) >= 3:
            stack_v = []
            idx_of = {}
            for v in cyc:
                if v in idx_of:
                    cut_at = idx_of[v]
                    sub = stack_v[cut_at:]
                    for sv in sub[1:]:
                        del idx_of[sv]
                    stack_v = stack_v[:cut_at + 1]
                    if len(sub) >= 3:
                        cycles.append(sub)
                else:
                    idx_of[v] = len(stack_v)
                    stack_v.append(v)
            if len(stack_v) >= 3:
                cycles.append(stack_v)
    return cycles


def _poly_plane(verts: list):
    """Best-fit centroid and unit Newell normal of a vertex cycle, plus max distance from the plane."""
    n_verts = len(verts)
    centre = sum((v.co for v in verts), Vector((0.0, 0.0, 0.0))) / n_verts
    normal = Vector((0.0, 0.0, 0.0))
    for i in range(n_verts):
        p0 = verts[i].co - centre
        p1 = verts[(i + 1) % n_verts].co - centre
        normal += p0.cross(p1)
    if normal.length < 1e-8:
        return None, None, 1e9
    normal.normalize()
    max_dev = max(abs((v.co - centre).dot(normal)) for v in verts)
    return centre, normal, max_dev


def _point_in_poly_2d(pt: Vector, poly: list[Vector]) -> bool:
    inside_flag = False
    n = len(poly)
    j = n - 1
    for i in range(n):
        pi, pj = poly[i], poly[j]
        if ((pi.y > pt.y) != (pj.y > pt.y)) and (pt.x < (pj.x - pi.x) * (pt.y - pi.y) / (pj.y - pi.y + 1e-15) + pi.x):
            inside_flag = not inside_flag
        j = i
    return inside_flag


def _orient_face_to_neighbour(f, made_set: set) -> bool:
    """Flips `f` if needed to wind consistently with an adjacent pre-existing face. Returns True if matched."""
    for loop in f.loops:
        other = next((o for o in loop.edge.link_faces if o is not f and o not in made_set), None)
        if other:
            if next(k for k in other.loops if k.edge is loop.edge).vert is loop.vert:
                f.normal_flip()
            return True
    return False


def _is_convex_2d(p2: list[Vector]) -> bool:
    m = len(p2)
    if m <= 3:
        return True
    pos = neg = 0
    for i in range(m):
        e1 = p2[(i + 1) % m] - p2[i]
        e2 = p2[(i + 2) % m] - p2[(i + 1) % m]
        cz = e1.x * e2.y - e1.y * e2.x
        if cz > 1e-7:
            pos += 1
        elif cz < -1e-7:
            neg += 1
    return pos == 0 or neg == 0


def _peel_planar_cycle(cyc: list, depth_left: int = 3) -> list[list]:
    """Recursively splits a 6- to 8-vertex multi-plane cut loop on a split part (such as a cabinet door
    missing both its back and meeting stile, or a book missing two or three orthogonal faces) along convex
    rectangular creases into planar 4-vertex sub-cycles."""
    k = len(cyc)
    c_pt, _, dev = _poly_plane(cyc)
    if c_pt is not None and dev <= 0.0045:
        return [cyc]
    if depth_left <= 0 or not (6 <= k <= 8):
        return [cyc]
    for i in range(k):
        run = [cyc[(i + j) % k] for j in range(4)]
        va, vb = run[-1], run[0]
        chord = va.co - vb.co
        opp = run[2].co - run[1].co
        if chord.length < 0.012 or opp.length < 0.012:
            continue
        if abs(chord.normalized().dot(opp.normalized())) < 0.97:
            continue
        c_run, n_run, dev_run = _poly_plane(run)
        if c_run is None or dev_run > 0.0045:
            continue
        rest = [cyc[(i + 4 + j) % k] for j in range(k - 4)]
        dists = [(w.co - c_run).dot(n_run) for w in rest]
        if all(d > 0.008 for d in dists) or all(d < -0.008 for d in dists):
            return [run] + _peel_planar_cycle([va] + rest + [vb], depth_left - 1)
    return [cyc]


def _orient_face_group(group_faces: list, made_so_far: set) -> None:
    """Flips `group_faces` uniformly if needed so shared boundary edges wind consistently with pre-existing faces."""
    for gf in group_faces:
        for loop in gf.loops:
            other = next((o for o in loop.edge.link_faces if o not in made_so_far), None)
            if other:
                if next(k for k in other.loops if k.edge is loop.edge).vert is loop.vert:
                    for f in group_faces:
                        f.normal_flip()
                return


def cap(me, name: str, colour: str, part: bool = False, annuli_only: bool = False) -> None:
    """Close a prop's shell: the game drew most things with no underside or back, so from below or
    behind you see into them. Planar or gently-curved holes get a flat face in the colour "cap", facing
    outwards, while wild 3D saddle loops across furniture cutouts are left open rather than stretched
    into diagonal webs. When one planar ring encloses an inner planar ring (a door frame round a window,
    or an appliance's front rim round its cavity), the ring between them is bridged so the window or
    cavity stays open. A flat sheet's own rim is not a hole: a sheet stays a sheet."""
    b = bmesh.new()
    b.from_mesh(me)
    sheets = set()   # the faces of loose pieces that are flat sheets
    seen = set()
    for start in b.faces:
        if start in seen:
            continue
        piece, stack = [], [start]
        seen.add(start)
        while stack:
            f = stack.pop()
            piece.append(f)
            for other in (o for e in f.edges for o in e.link_faces):
                if other not in seen:
                    seen.add(other)
                    stack.append(other)
        point, normal = piece[0].verts[0].co, piece[0].normal
        if all(abs((v.co - point).dot(normal)) < 0.001 for f in piece for v in f.verts):
            sheets.update(piece)
    rim = [e for e in b.edges if e.is_boundary and e.link_faces[0] not in sheets]
    if not rim:
        b.free()
        return

    made = []
    raw_cycles = _extract_boundary_cycles(rim)

    # 1. On split parts, peel 6- to 8-vertex multi-plane cut loops (L-bent door frames, 2- or 3-sided open books)
    # into planar 4-vertex sub-cycles BEFORE grouping annuli, so a peeled door back still pairs with its window hole.
    if not part or annuli_only:
        cycles = raw_cycles
    else:
        cycles = []
        for cyc in raw_cycles:
            cycles.extend(_peel_planar_cycle(cyc))

    # 2. Group coplanar boundary cycles and tessellate any outer ring that encloses inner window/cavity holes.
    planar_infos = []
    for idx_c, cyc in enumerate(cycles):
        c_pt, n_vec, dev = _poly_plane(cyc)
        if c_pt is not None and dev <= 0.0045:
            planar_infos.append({'idx': idx_c, 'verts': cyc, 'c': c_pt, 'n': n_vec})

    handled_cycle_indices = set()
    used_group = set()
    for i, info in enumerate(planar_infos):
        if i in used_group:
            continue
        group = [info]
        used_group.add(i)
        for j in range(i + 1, len(planar_infos)):
            if j in used_group:
                continue
            other_info = planar_infos[j]
            if abs(info['n'].dot(other_info['n'])) > 0.985 and abs((other_info['c'] - info['c']).dot(info['n'])) <= 0.0045:
                group.append(other_info)
                used_group.add(j)
        if len(group) < 2:
            continue
        n_ref = info['n']
        o_ref = info['c']
        helper = Vector((1.0, 0.0, 0.0)) if abs(n_ref.x) < 0.9 else Vector((0.0, 1.0, 0.0))
        u_ax = n_ref.cross(helper).normalized()
        v_ax = n_ref.cross(u_ax).normalized()
        for g in group:
            p2 = [Vector(((v.co - o_ref).dot(u_ax), (v.co - o_ref).dot(v_ax), 0.0)) for v in g['verts']]
            area2 = 0.5 * sum(p2[m].x * p2[(m + 1) % len(p2)].y - p2[(m + 1) % len(p2)].x * p2[m].y for m in range(len(p2)))
            g['p2'] = p2
            g['area2'] = area2
            g['abs_area'] = abs(area2)
        group.sort(key=lambda g: -g['abs_area'])
        parent_of = {}
        for inner_i in range(len(group)):
            inner_g = group[inner_i]
            for outer_i in range(inner_i - 1, -1, -1):
                outer_g = group[outer_i]
                if all(_point_in_poly_2d(pt, outer_g['p2']) for pt in inner_g['p2']):
                    parent_of[inner_i] = outer_i
                    break
        depth = {}
        for k_i in range(len(group)):
            d, cur = 0, k_i
            while cur in parent_of:
                d += 1
                cur = parent_of[cur]
            depth[k_i] = d
        for outer_i, outer_g in enumerate(group):
            if depth[outer_i] % 2 != 0:
                continue
            holes = [group[h_i] for h_i, p_i in parent_of.items() if p_i == outer_i]
            if not holes:
                continue
            out_p2 = list(reversed(outer_g['p2'])) if outer_g['area2'] < 0 else list(outer_g['p2'])
            out_vs = list(reversed(outer_g['verts'])) if outer_g['area2'] < 0 else list(outer_g['verts'])
            polylines_2d = [out_p2]
            flat_verts = list(out_vs)
            for h in holes:
                h_p2 = list(reversed(h['p2'])) if h['area2'] > 0 else list(h['p2'])
                h_vs = list(reversed(h['verts'])) if h['area2'] > 0 else list(h['verts'])
                polylines_2d.append(h_p2)
                flat_verts.extend(h_vs)
            tris = tessellate_polygon(polylines_2d)
            annulus_faces = []
            for a, b_idx, c_idx in tris:
                va, vb, vc = flat_verts[a], flat_verts[b_idx], flat_verts[c_idx]
                if va is vb or vb is vc or vc is va:
                    continue
                try:
                    annulus_faces.append(b.faces.new((va, vb, vc)))
                except ValueError:
                    pass
            if annulus_faces:
                _orient_face_group(annulus_faces, set(made) | set(annulus_faces))
                made.extend(annulus_faces)
                handled_cycle_indices.add(outer_g['idx'])
                for h in holes:
                    handled_cycle_indices.add(h['idx'])

    # 3. Fill remaining planar / gently-curved simple cycles (skipping non-planar 3D saddle cutouts).
    if not annuli_only:
        for idx_c, cyc in enumerate(cycles):
            if idx_c in handled_cycle_indices:
                continue
            c_pt, n_vec, dev = _poly_plane(cyc)
            if c_pt is None or dev > 0.028:
                continue
            helper = Vector((1.0, 0.0, 0.0)) if abs(n_vec.x) < 0.9 else Vector((0.0, 1.0, 0.0))
            u_ax = n_vec.cross(helper).normalized()
            v_ax = n_vec.cross(u_ax).normalized()
            p2 = [Vector(((v.co - c_pt).dot(u_ax), (v.co - c_pt).dot(v_ax), 0.0)) for v in cyc]
            if len(cyc) <= 4 or _is_convex_2d(p2):
                try:
                    f = b.faces.new(cyc)
                    _orient_face_to_neighbour(f, set(made) | {f})
                    made.append(f)
                except ValueError:
                    pass
            else:
                tris = tessellate_polygon([p2])
                poly_faces = []
                for a, b_idx, c_idx in tris:
                    va, vb, vc = cyc[a], cyc[b_idx], cyc[c_idx]
                    if va is vb or vb is vc or vc is va:
                        continue
                    try:
                        poly_faces.append(b.faces.new((va, vb, vc)))
                    except ValueError:
                        pass
                if poly_faces:
                    _orient_face_group(poly_faces, set(made) | set(poly_faces))
                    made.extend(poly_faces)

    if not made:
        b.free()
        return

    made_all = set(made)

    mat_slot = next((i for i, m in enumerate(me.materials) if m and m.name == 'cap ' + name), None)
    if mat_slot is None:
        mat_slot = len(me.materials)
        me.materials.append(flat_material('cap ' + name, colour))
    for f in made:
        f.material_index = mat_slot

    if part:
        b.normal_update()
        for f in made:
            f_area = f.calc_area()
            at, out = f.verts[0].co.copy(), f.normal.copy()
            behind = [o for o in b.faces if o not in made_all and o.calc_area() <= f_area * 1.05
                      and o.normal.dot(out) < -0.99 and all(abs((v.co - at).dot(out)) < 0.001 for v in o.verts)
                      and bmesh.geometry.intersect_face_point(f, o.calc_center_median())]
            for v in {v for o in behind for v in o.verts} - set(f.verts):
                v.co -= out * 0.002
    b.to_mesh(me)
    b.free()
    print('CAP', name, len(made), 'faces closed')


def set_foot_in(me) -> None:
    """A carried thing's cap across its bottom lies in the plane it stands on. The game's colours are drawn
    on both sides, so set down on a counter it flickers with the counter wherever it can be seen from
    above: through the blender's glass jug, into its hollow base. It is set 2 mm up into the thing, with a
    2 mm rim round it. The edge it stands on stays, so it still stands at the same height."""
    caps = {i for i, m in enumerate(me.materials) if m and m.name.startswith('cap ')}
    if not caps or not me.vertices:
        return
    b = bmesh.new()
    b.from_mesh(me)
    lowest = min(v.co.z for v in b.verts)
    # A cap may bend round a corner (the end of Lisa's loose book 6). Left whole, the export cuts it into
    # triangles its own way, and one may lie in the bottom. So those that reach the bottom are cut here, and
    # kept, and the triangles lying in it are found.
    bmesh.ops.triangulate(b, faces=[f for f in b.faces if f.material_index in caps and len(f.verts) > 3
                                    and any(v.co.z - lowest < 0.001 for v in f.verts)])
    foot = [f for f in b.faces if f.material_index in caps and all(v.co.z - lowest < 0.001 for v in f.verts)]
    if foot:
        raised = bmesh.ops.extrude_face_region(b, geom=foot)['geom']
        bmesh.ops.translate(b, verts=[v for v in raised if isinstance(v, bmesh.types.BMVert)], vec=(0.0, 0.0, 0.002))
        bmesh.ops.delete(b, geom=foot, context='FACES')
    b.to_mesh(me)
    b.free()


def split_off(scene, ob, piece: dict, prop: dict) -> None:
    """Make part of a prop its own object, parented to the prop: something the app moves (name starts
    with "moving ") or repaints (the TV screen). Faces are chosen by a box (room metres; faces wholly
    inside), a swatch (the UV spot of the palette colour they use), both, or "any" of several choices.
    With "pieces": true, a box takes whole loose pieces whose centre is inside it instead, for a part
    that sits among others, like a handset between the prongs of its cradle. "pieces": "whole" takes
    only pieces that lie wholly inside."""
    me = ob.data
    origin = ob.location
    uvs = me.uv_layers.active.data

    def chosen(poly) -> bool:
        for pick in piece.get('any', [piece]):
            if 'box' in pick and not all(inside(origin + me.vertices[v].co, pick['box']) for v in poly.vertices):
                continue
            if 'swatch' in pick and (uvs[poly.loop_start].uv - Vector(pick['swatch'])).length >= 0.02:
                continue
            return True
        return False

    if piece.get('pieces'):
        whole = piece['pieces'] == 'whole'   # the piece must lie wholly in a box, not only its centre
        selected = set()
        for faces in loose_pieces(me):
            lo, hi = bounds([me.vertices[v].co for f in faces for v in me.polygons[f].vertices])
            for pick in piece.get('any', [piece]):
                if (inside(origin + lo, pick['box']) and inside(origin + hi, pick['box'])) if whole else inside(origin + (lo + hi) / 2, pick['box']):
                    selected |= faces
    else:
        selected = {p.index for p in me.polygons if chosen(p)}
    if not selected:
        fail('prop "%s": split "%s" chose no faces' % (prop['name'], piece['name']))
    part = me.copy()
    part.name = piece['name']
    for mesh, drop in ((part, lambda i: i not in selected), (me, lambda i: i in selected)):
        b = bmesh.new()
        b.from_mesh(mesh)
        bmesh.ops.delete(b, geom=[f for f in b.faces if drop(f.index)], context='FACES')
        b.to_mesh(mesh)
        b.free()
    print('PART', piece['name'], len(selected), 'faces')
    if piece.get('remove'):          # the game's version of something the spec builds better with "add"
        bpy.data.meshes.remove(part)
        return
    if 'grow' in piece:             # meeting doors can share corners until they are split apart
        grow(part, origin, piece)
    if 'cap' in piece:
        cap(part, piece['name'], piece['cap'], part=True)
    if 'hole' in piece:
        hole(part, piece['hole'], origin)
    if piece.get('loose'):
        set_foot_in(part)
    link_part(scene, ob, piece, prop, part)


def hole(me, h: dict, origin: Vector) -> None:
    """Cut an oval hole right through a part: a window in a door. The hole fills "box" (room metres)
    and looks along "axis". Its rim takes the colour of the part's biggest face, since the cut makes
    new faces that have no colour of their own."""
    uvs = me.uv_layers.active.data
    paint = uvs[max(me.polygons, key=lambda p: p.area).loop_start].uv.copy()
    before = len(me.polygons)
    cutter = bpy.data.objects.new('cut', shape_mesh({'name': 'cut', 'shape': 'round', 'colour': '#000000', **h}, origin))
    ob = bpy.data.objects.new('holed', me)
    bpy.context.scene.collection.objects.link(ob)
    cut(ob, cutter)
    bpy.data.objects.remove(ob)
    ax = Vector(h['axis']).normalized()
    uvs = me.uv_layers.active.data
    rim = [p for p in me.polygons if abs(p.normal.dot(ax)) < 0.5 and inside(origin + p.center, h['box'])]
    if len(me.polygons) == before or not rim:
        fail('a hole cut nothing: its box %s must pass right through the part' % h['box'])
    for p in rim:
        p.material_index = 0
        for i in p.loop_indices:
            uvs[i].uv = paint


def shape_mesh(piece: dict, origin: Vector, spec: dict | None = None) -> bpy.types.Mesh:
    """New geometry for a part a spec adds to a prop, filling "box" (room metres, as placed): a "box",
    a "ball", a "round": a short cylinder whose flat face looks along "axis", or a "ring": a round with
    a hole through it, "hole" its share of the width (a towel ring, a toilet seat), or a "star": a flat
    five-pointed star whose face looks along "axis", one point up (north if it lies flat). A round can
    carry a "mark", a stripe from its middle to its rim, so you can see a dial turn."""
    lo, hi = Vector(piece['box'][0]) - origin, Vector(piece['box'][1]) - origin
    b = bmesh.new()
    if piece['shape'] == 'box':
        bmesh.ops.create_cube(b, size=1.0)
    elif piece['shape'] == 'ball':
        bmesh.ops.create_uvsphere(b, u_segments=16, v_segments=8, radius=0.5)
    elif piece['shape'] == 'ring':
        ring_mesh(b, piece.get('hole', 0.6))
        turn = Vector((0, 0, 1)).rotation_difference(Vector(piece['axis']).normalized()).to_matrix()
        bmesh.ops.rotate(b, cent=(0, 0, 0), matrix=turn, verts=b.verts)
    elif piece['shape'] == 'star':
        star_mesh(b, Vector(piece['axis']).normalized())
    else:
        bmesh.ops.create_cone(b, cap_ends=True, segments=20, radius1=0.5, radius2=0.5, depth=1.0)
        ax = Vector(piece['axis']).normalized()
        if 'mark' in piece:
            stripe = bmesh.ops.create_cube(b, size=1.0, matrix=Matrix.Translation((0, 0.24, 0.5)) @ Matrix.Diagonal((0.14, 0.46, 0.06, 1)))['verts']
            for f in {f for v in stripe for f in v.link_faces}:
                f.material_index = 1
            if abs(ax.z) < 0.9:
                mark_dir = (Vector((0, 0, 1)) - ax * ax.z).normalized()   # 12 o'clock on any wall dial/tap is straight up
            elif spec and 'size' in spec and 'knob' in piece:
                normal, _ = picture_map.front(piece['box'], spec['size'])
                wall_back = -Vector(normal)
                mark_dir = (wall_back - ax * wall_back.dot(ax)).normalized() if (wall_back - ax * wall_back.dot(ax)).length > 0.1 else Vector((0, 1, 0))
            else:
                mark_dir = Vector((0, 1, 0))
            right_dir = mark_dir.cross(ax).normalized()
            mark_dir = ax.cross(right_dir).normalized()
            turn = Matrix((right_dir, mark_dir, ax)).transposed()
        else:
            turn = Vector((0, 0, 1)).rotation_difference(ax).to_matrix()
        bmesh.ops.rotate(b, cent=(0, 0, 0), matrix=turn, verts=b.verts)
    bmesh.ops.scale(b, vec=hi - lo, verts=b.verts)
    bmesh.ops.translate(b, vec=(lo + hi) / 2, verts=b.verts)
    me = bpy.data.meshes.new(piece['name'])
    b.to_mesh(me)
    b.free()
    me.materials.append(flat_material('part ' + piece['name'], piece['colour']))
    if 'mark' in piece:
        me.materials.append(flat_material('mark ' + piece['name'], piece['mark']))
    if piece['shape'] != 'box':
        me.shade_smooth()
        me.set_sharp_from_angle(angle=math.radians(CREASE))
    print('PART', piece['name'], 'added')
    return me


def show_game_picture(me, piece: dict, origin: Vector, game, spec: dict) -> None:
    """Paint one of the game's own pictures, found by name in the user's game files, on the front of an
    added box: the side facing into the room, upright (tools/picture_map.py). The rest of the box keeps
    its colour. The picture is the part the game itself shows, the right way up, or the spec's "crop" of
    it. Without that picture in the game files the part stays plain, so the room still builds.
    "game_texture" may list several names: the same picture is called differently in the PS3 files
    and in an FBX export of them. The first one found is used."""
    names = piece['game_texture'] if isinstance(piece['game_texture'], list) else [piece['game_texture']]
    found = next(filter(None, (game.picture(n) for n in names)), None)
    if not found:
        print('WARNING part "%s": no game picture called "%s" in the game files; it keeps its colour'
              % (piece['name'], piece['game_texture']))
        return
    material, faces = found
    if 'crop' in piece:
        corners = picture_map.crop_corners(piece['crop'])
    else:
        loops = [loop for f in faces for loop in f.loops]
        facing = sum((f.normal * f.calc_area() for f in faces), Vector())
        corners = picture_map.game_corners([tuple(l.vert.co) for l in loops], [tuple(l[game.uv].uv) for l in loops],
                                           tuple(facing.normalized()))
    normal, up = picture_map.front(piece['box'], spec['size'])
    right = Vector(picture_map.right_of(normal, up))
    face = max(me.polygons, key=lambda p: p.normal.dot(Vector(normal)))
    corner = [me.vertices[v].co for v in face.vertices]
    s = [c.dot(right) for c in corner]
    t = [c.dot(Vector(up)) for c in corner]
    uv = me.uv_layers.new(name='UVMap')
    for loop_index, v_index in zip(face.loop_indices, face.vertices):
        c = me.vertices[v_index].co
        uv.data[loop_index].uv = picture_map.uv_at(corners, (c.dot(right) - min(s)) / (max(s) - min(s)),
                                                   (c.dot(Vector(up)) - min(t)) / (max(t) - min(t)))
    me.materials.append(material)
    face.material_index = len(me.materials) - 1
    print('PART', piece['name'], 'shows the game picture', material.name)


def ring_mesh(b, hole: float, segments: int = 24) -> None:
    """A flat ring a unit across and a unit thick, its hole looking along z: four faces between each
    pair of spokes (outside, inside, top, bottom)."""
    rings = []
    for i in range(segments):
        a = 2 * math.pi * i / segments
        rings.append([b.verts.new((r * math.cos(a), r * math.sin(a), z)) for r in (0.5, 0.5 * hole) for z in (-0.5, 0.5)])
    for i in range(segments):
        (ob, ot, ib, it), (ob2, ot2, ib2, it2) = rings[i], rings[(i + 1) % segments]
        for face in ((ob, ob2, ot2, ot), (ib, it, it2, ib2), (ot, ot2, it2, it), (ob, ib, ib2, ob2)):
            b.faces.new(face)
    bmesh.ops.recalc_face_normals(b, faces=b.faces)   # outward, for the ink hull


def star_mesh(b, face: Vector, points: int = 5, inner: float = 0.4) -> None:
    """A flat star a unit across and a unit thick, its face looking along `face`, one point up (or north
    when it lies flat). Its top and bottom are fans of triangles from the middle, so the points stay sharp."""
    up = Vector((0, 0, 1)) if abs(face.z) < 0.9 else Vector((0, 1, 0))
    right = up.cross(face).normalized()
    up = face.cross(right).normalized()
    rims, middles = [], []
    for w in (-0.5, 0.5):
        rim = []
        for i in range(2 * points):
            a = math.pi * i / points
            r = 0.5 if i % 2 == 0 else 0.5 * inner
            rim.append(b.verts.new(right * (r * math.sin(a)) + up * (r * math.cos(a)) + face * w))
        rims.append(rim)
        middles.append(b.verts.new(face * w))
    n = 2 * points
    for i in range(n):
        j = (i + 1) % n
        b.faces.new((middles[1], rims[1][i], rims[1][j]))
        b.faces.new((middles[0], rims[0][j], rims[0][i]))
        b.faces.new((rims[0][i], rims[0][j], rims[1][j], rims[1][i]))
    bmesh.ops.recalc_face_normals(b, faces=b.faces)   # outward, for the ink hull


def link_part(scene, ob, piece: dict, prop: dict, part) -> None:
    """Hang a part's mesh (in the prop's frame) under its prop, with what the spec says it is."""
    origin = ob.location
    lo, hi = bounds([v.co for v in part.vertices])
    centre = (lo + hi) / 2           # the part's own origin is its middle: the axis a knob turns on
    part.transform(Matrix.Translation(-centre))
    if piece.get('project'):         # lay a picture flat across it, seen from in front: up is up
        size = hi - lo
        whole = bounds([v.co for v in ob.data.vertices])
        nx_sum = sum(abs(p.normal.x) * p.area for p in part.polygons)
        ny_sum = sum(abs(p.normal.y) * p.area for p in part.polygons)
        thin = 0 if nx_sum >= ny_sum else 1                                   # dominant horizontal face normal
        front = 1.0 if centre[thin] > (whole[0][thin] + whole[1][thin]) / 2 else -1.0
        across = 1 - thin
        right = front if thin == 0 else -front                               # facing east, north is right; facing south, east is
        for loop, d in zip(part.loops, part.uv_layers.active.data):
            c = part.vertices[loop.vertex_index].co
            d.uv = (right * c[across] / size[across] + 0.5, c.z / size.z + 0.5)
    if 'colour' in piece and 'shape' not in piece:
        part.materials.clear()
        part.materials.append(flat_material('part ' + piece['name'], piece['colour']))
        for p in part.polygons:
            p.material_index = 0
    moves = piece['name'].startswith('moving ')
    if piece.get('loose'):           # a thing of its own you can carry off
        tag = 'grabbable'
    elif moves:
        tag = 'moves'
    elif prop['tag'] == 'grabbable':  # a plain part of a carried thing is fixed to it and goes with it: a decanter's stopper
        tag = 'fixed'
    else:
        tag = prop['tag']
    child = link(scene, piece['name'], part, centre, kind='part', tag=tag, solid=True)
    child.parent = ob
    for key in ('swings', 'cloth', 'look', 'material', 'surface', 'mass', 'on', 'span', 'wheel'):  # godot/lib/interact/swinging.gd, cloth.gd, wheels.gd and matter.gd
        if key in piece:
            child[key] = piece[key]
    if 'rail' in piece:              # the bar a rag is folded over, in the part's own frame (godot/lib/interact/cloth.gd)
        child['rail'] = [c for p in piece['rail'] for c in Vector(p) - origin - centre]
    if 'pivot' in piece:             # the point it swings or spins about, in the part's own frame
        child['pivot'] = list(Vector(piece['pivot']) - origin - centre)
    if 'knob' in piece:              # the axis it turns about, and the degrees between positions (godot/lib/interact/knob.gd)
        child['knob'] = [*piece['knob']['axis'], piece['knob'].get('detent', 30), *piece['knob'].get('turns', [])]
        if 'ticks' in piece['knob']:  # how many even steps it ticks at between its stops
            child['ticks'] = piece['knob']['ticks']
    if 'vessel' in piece:            # it holds water: the way its mouth faces (godot/lib/vessel.gd)
        child['vessel'] = piece['vessel'].get('mouth', [0, 0, 1])
    if 'button' in piece:            # the way it is pushed in, and how far (godot/lib/interact/push_button.gd)
        child['button'] = [*piece['button']['push'], piece['button'].get('travel', 0.012)]
    if 'hinge' in piece:             # the line it swings about, in the part's own frame (see godot/lib/interact/hinge.gd)
        h = piece['hinge']
        # Align the hand's push plane with a raked panel. Counter-rotate
        # the mesh and pivot so nothing moves in the model's closed pose.
        child.rotation_euler.x = math.radians(h.get('tilt', 0))
        local = child.rotation_euler.to_matrix().transposed()
        if 'tilt' in h:
            part.transform(local.to_4x4())
        child['hinge'] = [c for p in h['line'] for c in local @ (Vector(p) - origin - centre)]
        child['swing'] = [h.get('min', 0), h['max']]
        if 'door' in h:              # a door of the room's own (godot/lib/interact/door.gd): how far open it starts
            child['door'] = h['door']
    if 'on' in piece and not ('swings' in piece or 'cloth' in piece):   # it rides on a part that moves: a knob on a door
        carrier = next(c for c in ob.children if c.name == piece['on'])
        child.parent = carrier
        child.location = centre - carrier.location
        if carrier.rotation_euler.x:
            child.rotation_euler.x = -carrier.rotation_euler.x
            child.location = child.rotation_euler.to_matrix() @ child.location
        if 'door' in carrier:        # a hand takes the door by it
            child['handle'] = True
    if 'slide' in piece:
        slide_extras(child, piece['slide'])
    if 'spin' in piece:              # the axis it turns freely about, how quickly it slows, its ratchet's click (godot/lib/interact/spin.gd)
        child['spin'] = [*piece['spin']['axis'], piece['spin'].get('drag', 0.5)]
        if 'click' in piece['spin']:
            child['click'] = piece['spin']['click']


def slide_extras(ob, s: dict) -> None:
    """A part that runs in a straight line (godot/lib/interact/slide.gd): the way it opens, how far, and
    how much of it is hidden in the furniture when shut. Hands and loose things feel the box round each
    of its loose pieces, so a drawer made of a front, sides and a bottom is open at the top and things
    can lie in it. With too many pieces, one box round it all."""
    ob['slide'] = [*s['axis'], s['max'], s.get('inside', 0.0)]
    pieces = loose_pieces(ob.data)
    if 1 < len(pieces) <= SLIDE_SHAPES:
        boxes = [bounds([ob.data.vertices[v].co for f in faces for v in ob.data.polygons[f].vertices]) for faces in pieces]
        ob['shapes'] = [round(c, 4) for lo, hi in boxes for c in (*lo, *hi)]


def swap_textures(spec: dict, room_dir: str) -> None:
    """Replace a game texture (matched by part of its name) with a sharper redraw from the room folder."""
    for key, file in spec.get('textures', {}).items():
        new = bpy.data.images.load(os.path.join(room_dir, file))
        new.pack()
        old = [i for i in bpy.data.images if key in i.name and i != new]
        if not old:
            fail('texture "%s" not found in the game house' % key)
        for i in old:
            i.user_remap(new)


# ---------- the shell: walls, openings, floor, ceiling, skirting ----------

def floor_seams(me, is_seam) -> None:
    """Keep the faces for collision, but tell the ink bake which edges join a level floor."""
    layer = me.attributes.new('floor_seam', 'INT', 'EDGE')
    for edge in me.edges:
        a, b = (me.vertices[i].co for i in edge.vertices)
        if is_seam(a, b):
            layer.data[edge.index].value = 1


def wall_frames(spec: dict) -> dict:
    """Each wall's frame: "o" its start corner, "a" along it, "out" away from the room."""
    width, depth = spec['size']
    return {
        'south': {'o': Vector((0, 0, 0)), 'a': Vector((1, 0, 0)), 'out': Vector((0, -1, 0)), 'len': width},
        'north': {'o': Vector((0, depth, 0)), 'a': Vector((1, 0, 0)), 'out': Vector((0, 1, 0)), 'len': width},
        'west': {'o': Vector((0, 0, 0)), 'a': Vector((0, 1, 0)), 'out': Vector((-1, 0, 0)), 'len': depth},
        'east': {'o': Vector((width, 0, 0)), 'a': Vector((0, 1, 0)), 'out': Vector((1, 0, 0)), 'len': depth},
    }


def window_behind(spec: dict, op: dict) -> bool:
    """Whether a room's own window stands right behind this window in a yard's wall: the two walls back
    to back and the two holes overlapping. Then they make one hole, clear both ways."""
    import validate   # plain arithmetic: where an opening is in the house
    axis, face, b0, b1, z, way = validate.wall_line(spec, op)
    with open(os.path.join(ROOT, 'house.json'), encoding='utf-8') as f:
        rooms = json.load(f)['rooms']
    for room in rooms:
        try:
            with open(os.path.join(ROOT, 'rooms', room, 'spec.json'), encoding='utf-8') as f:
                other = json.load(f)
        except OSError:
            continue
        for q in other['openings'] if 'outdoors' not in other else []:
            if q['type'] != 'window':
                continue
            axis2, face2, c0, c1, z2, way2 = validate.wall_line(other, q)
            apart = (face2 - face) * way - spec['wall_thickness'] - other['wall_thickness']
            if (axis2 == axis and way2 == -way and abs(apart) < 0.02 and min(b1, c1) > max(b0, c0)
                    and min(z + op['sill'] + op['height'], z2 + q['sill'] + q['height']) > max(z + op['sill'], z2 + q['sill'])):
                return True
    return False


def build_shell(scene, spec: dict, report: dict) -> None:
    width, depth = spec['size']
    height, thick = spec['ceiling'], spec['wall_thickness']
    M = {k: flat_material('shell ' + k, v) for k, v in spec['colours'].items()}
    walls = wall_frames(spec)
    outdoors = spec.get('outdoors')   # a porch or a yard: open sky, and only the house's own walls (build_outdoors)

    def on_wall(name, wall, a0, a1, z0, z1, d0, d1, material, kind=None):
        """A box on a wall: a0..a1 along it, z0..z1 up, d0..d1 outwards (negative = into the room).
        With a kind it is added to the room; without, it is a cutter, returned unlinked."""
        w = walls[wall]
        corners = [w['o'] + w['a'] * a + w['out'] * d + Vector((0, 0, z)) for a in (a0, a1) for d in (d0, d1) for z in (z0, z1)]
        me = box_mesh(name, *bounds(corners), material)
        if kind == 'floor':
            if not outdoors and z1 == 0:
                # Both halves meet the floor flush. Even the inflated silhouette
                # of this box can flicker across the adjoining floor.
                me['flush_threshold'] = True
                # Tuck the underside under the floor so subpixel gaps at a
                # doorway show the same colour. The walking surface stays flat.
                for v in me.vertices:
                    if v.co.z < 0 and abs((v.co - w['o']).dot(w['out'])) < 1e-5:
                        v.co -= w['out'] * (z1 - z0)
            # Out of doors the floor is the lawn, but a doorsill is stone.
            return link(scene, name, me, kind=kind, surface='concrete' if outdoors else spec.get('floor_surface', 'wood'))
        return link(scene, name, me, kind=kind) if kind else bpy.data.objects.new(name, me)

    if outdoors:
        build_outdoors(scene, spec, M)
    else:
        floor_mesh(scene, spec, M)
        wells = [s['box'] for s in spec.get('stairs', []) if s['rise'] > height]   # a flight to the floor above goes up through a hole in the ceiling
        ceiling, _ = flat('ceiling', cuts(width, wells, 0), cuts(depth, wells, 1), height, wells, up=False)
        ceiling.materials.append(M['ceiling'])
        link(scene, 'ceiling', ceiling, kind='ceiling')
    for ob in scene.objects:
        if ob.get('kind') == 'floor' and 'surface' not in ob:
            ob['surface'] = spec.get('floor_surface', 'wood')
    for s in spec.get('stairs', []):
        build_stairs(scene, s, spec, {**M, **{k: M[s['colour']] for k in ('floor', 'skirting', 'wall')}} if 'colour' in s else M)

    for wall, w in walls.items():
        if outdoors and wall not in outdoors['walls']:
            continue
        cover_corners = thick if wall in ('south', 'north') else 0.0   # south and north walls cover the outside corners
        ob = on_wall('wall ' + wall, wall, -cover_corners, w['len'] + cover_corners, 0, height, 0, thick, M['wall'], 'wall')
        no_skirting = []
        for op in (o for o in spec['openings'] if o['wall'] == wall):
            a0, a1 = op['from'], op['from'] + op['width']
            if op['type'] == 'window' and (not outdoors or not window_behind(spec, op)):
                # A clear pane stops hands and loose things. The view beyond it is separate.
                z = op['sill'] + op['height'] / 2
                centre = w['o'] + w['a'] * ((a0 + a1) / 2) + w['out'] * (thick / 2) + Vector((0, 0, z))
                size = [abs(w['a'][i]) * op['width'] + abs(w['out'][i]) * 0.015 for i in (0, 1)]
                link(scene, op['name'] + ' pane', None, centre, pane=[size[0], op['height'], size[1]])
            if op['type'] == 'window' and outdoors:
                z0, z1 = op['sill'], op['sill'] + op['height']
                # Where a room's own window stands right behind it, the two holes make one and nothing stands
                # in it: the glass is clear both ways. From outside you see into the room (godot/lib/room_view.gd
                # draws it), and from inside you see the yard. Where none does (a wall set back from the house
                # front), there is no room to see just behind: glass the colour of the sky, at the back of the hole.
                cutters = [on_wall('cut', wall, a0, a1, z0, z1, -0.05, thick + 0.05, M['wall'])]
                if not window_behind(spec, op):
                    on_wall('glass ' + op['name'], wall, a0, a1, z0, z1, thick - 0.02, thick - 0.01, M['sky'], 'sky')
                if op.get('bay') or op.get('divided'):
                    street_window(scene, op, w['o'].y, M)
                for part, (b0, b1, c0, c1) in (('left', (a0 - 0.08, a0, z0, z1)), ('right', (a1, a1 + 0.08, z0, z1)),
                                               ('top', (a0 - 0.08, a1 + 0.08, z1, z1 + 0.08)), ('sill', (a0 - 0.12, a1 + 0.12, z0 - 0.06, z0))):
                    if op.get('bay'):
                        continue
                    on_wall('%s frame %s' % (op['name'], part), wall, b0, b1, c0, c1, -0.05 if part == 'sill' else -0.025, 0.0, M['trim'], 'trim')
            elif op['type'] == 'window':
                cutters = [on_wall('cut', wall, a0, a1, op['sill'], op['sill'] + op['height'], -0.05, thick + 0.05, M['wall'])]
                on_wall('sky ' + op['name'], wall, a0 - 0.8, a1 + 0.8, op['sill'] - 0.8, op['sill'] + op['height'] + 0.8,
                        thick + 0.3, thick + 0.31, M['sky'], 'sky')
            else:   # an arch (straight sides, half-round top) or a square opening (flat top, any width)
                sill = op.get('sill', 0.0)   # a doorway up a step: its bottom is this far above this room's floor
                r = op['width'] / 2 if op['type'] == 'arch' else 0.0
                spring = sill + op['height'] - r
                cut_z0 = (sill - 0.02) if (sill and op.get('open')) else (sill if sill else -0.05)
                cutters = [on_wall('cut', wall, a0, a1, cut_z0, spring, -0.05, thick + 0.05, M['wall'])]
                if r:
                    cutters.append(arch_top(w, wall, a0 + r, spring, r, thick))
                no_skirting.append((a0 - CASING, a1 + CASING) if 'door' in op else (a0, a1))   # a door's frame stands on the floor
                if op.get('open'):       # the floor runs on through the wall's thickness, to meet the next room's
                    laid = op.get('threshold')   # "through": as far as the next room's floor. "beyond": that room does it
                    if laid != 'beyond':
                        step = on_wall('threshold ' + op['name'], wall, a0, a1, sill - 0.02, sill, 0.0, thick * (2 if laid else 1), M.get('threshold', M['floor']), 'floor')
                        for v in step.data.vertices if laid else []:   # its far underside goes under that floor, as above
                            if v.co.z < sill - 0.01 and (v.co - w['o']).dot(w['out']) > thick:
                                v.co += w['out'] * 0.02
                    if 'frame' in op:
                        doorway_frame(scene, op, w, thick, M)
                elif 'backdrop' in op:   # behind the wall is another room's wall, or a yard not built yet: a flat panel in the doorway
                    on_wall('threshold ' + op['name'], wall, a0, a1, -0.02, 0.0, 0.0, thick, M['floor'], 'floor')
                    on_wall('beyond %s back' % op['name'], wall, a0, a1, 0.0, op['height'], thick - 0.03, thick - 0.01, M[op['backdrop']], 'beyond')
                else:                    # until the room beyond exists, the arch shows a plain alcove
                    for part, (b0, b1, z0, z1, d0, d1) in (('floor', (a0 - 0.6, a1 + 0.6, -0.02, 0.0, 0.0, thick + 1.5)),
                                                         ('back', (a0 - 0.6, a1 + 0.6, 0.0, height, thick + 1.5, thick + 1.52)),
                                                         ('left', (a0 - 0.62, a0 - 0.6, 0.0, height, thick, thick + 1.5)),
                                                         ('right', (a1 + 0.6, a1 + 0.62, 0.0, height, thick, thick + 1.5)),
                                                         ('top', (a0 - 0.6, a1 + 0.6, height, height + 0.02, thick, thick + 1.5))):
                        on_wall('beyond %s %s' % (op['name'], part), wall, b0, b1, z0, z1, d0, d1,
                                M['floor'] if part == 'floor' else M['beyond'], 'beyond')
            for cutter in cutters:
                cut(ob, cutter)
        for name, r in report['props'].items():   # doors standing against the wall also interrupt the skirting
            prop = next(p for p in spec['props'] if p['name'] == name)
            if name.endswith('door') and prop['at'].get('flush') == wall:
                along = r['at'][0] if wall in ('south', 'north') else r['at'][1]
                half = (r['size'][0] if wall in ('south', 'north') else r['size'][1]) / 2
                no_skirting.append((along - half, along + half))
        if outdoors:   # an outside wall has no skirting board
            continue
        skirting = spec['skirting']
        start, piece = 0.0, 1
        for g0, g1 in sorted(no_skirting) + [(w['len'], w['len'])]:
            if g0 - start > 0.01:
                on_wall('skirting %s %d' % (wall, piece), wall, start, g0, 0, skirting['height'], -skirting['depth'], 0, M['skirting'], 'trim')
                piece += 1
            start = max(start, g1)


def cuts(length: float, holes, axis: int) -> list[float]:
    """The grid lines a sheet needs along one axis, so that every hole's edges fall on one."""
    return sorted({0.0, length} | {min(max(corner[axis], 0.0), length) for box in holes for corner in box})


def flat(name: str, xs, ys, z: float, holes, up=True):
    """A level sheet on the grid lines xs and ys, less the squares whose middle is in a hole (each hole
    [[x, y], [x, y]]). Returns the mesh, and each face's (column, row)."""
    cells = [(i, j) for j in range(len(ys) - 1) for i in range(len(xs) - 1)
             if not any(lo[0] < (xs[i] + xs[i + 1]) / 2 < hi[0] and lo[1] < (ys[j] + ys[j + 1]) / 2 < hi[1] for lo, hi in holes)]
    n = len(xs)
    me = bpy.data.meshes.new(name)
    me.from_pydata([(x, y, z) for y in ys for x in xs], [],
                   [[j * n + i, j * n + i + 1, (j + 1) * n + i + 1, (j + 1) * n + i][::1 if up else -1] for i, j in cells])
    return me, cells


def driveway_surface(box, lo, hi, materials):
    """Lawn meets both edges. Hands and feet can use the same continuous top.
    Paint the control joints into that surface so they never float or catch."""
    def divisions(a, b, count):
        half = .007
        return [a] + [a + (b - a) * i / count + d for i in range(1, count) for d in (-half, half)] + [b]

    nx, ny = box.get('panels', (1, 1))
    me, cells = flat(box['name'], divisions(lo.x, hi.x, nx), divisions(lo.y, hi.y, ny), 0, [])
    me.materials.append(materials[box['colour']])
    if nx > 1 or ny > 1:
        me.materials.append(materials['joint'])
        for face, (col, row) in zip(me.polygons, cells):
            face.material_index = int(col % 2 or row % 2)
    for v in me.vertices:
        v.co.z = lo.z + (v.co.y - lo.y) * (hi.z - lo.z) / (hi.y - lo.y)
    # The toe and apron already draw a line at the shared edge.
    floor_seams(me, lambda a, b: a.y == b.y)
    return me


def floor_mesh(scene, spec: dict, M: dict) -> None:
    width, depth = spec['size']
    holes = spec.get('floor_holes', [])   # a stairwell: the flight comes up from the room below
    if 'floor_tiles' in spec:   # chequered: tiles of about this size, stretched a little so whole tiles fit
        nx, ny = round(width / spec['floor_tiles']), round(depth / spec['floor_tiles'])
        me, cells = flat('floor', [width * i / nx for i in range(nx + 1)], [depth * j / ny for j in range(ny + 1)], 0, holes)
        me.materials.append(M['floor'])
        me.materials.append(M['floor2'])
        for poly, (i, j) in zip(me.polygons, cells):
            poly.material_index = (i + j) % 2
    elif 'floor_joints' in spec:   # monolithic poured concrete slab with narrow saw-cut control joints and optional south apron
        fj = spec['floor_joints']
        half = fj.get('width', 0.014) / 2
        apron = fj.get('apron', 0.0)
        jx_list = fj.get('x', [])
        jy_list = fj.get('y', [])
        x_set = set(cuts(width, holes, 0))
        for jx in jx_list:
            x_set.update((max(0.0, jx - half), min(width, jx + half)))
        y_set = set(cuts(depth, holes, 1))
        if apron > 0.0:
            y_set.add(min(depth, apron))
        for jy in jy_list:
            y_set.update((max(0.0, jy - half), min(depth, jy + half)))
        xs, ys = sorted(x_set), sorted(y_set)
        me, cells = flat('floor', xs, ys, 0, holes)
        me.materials.append(M['floor'])
        me.materials.append(M['joint'])
        if apron > 0.0:
            me.materials.append(M['apron'])
        for poly, (i, j) in zip(me.polygons, cells):
            mx, my = (xs[i] + xs[i + 1]) / 2, (ys[j] + ys[j + 1]) / 2
            if apron > 0.0 and my < apron:
                poly.material_index = 2
            elif any(abs(mx - jx) <= half + 1e-4 for jx in jx_list) or any(abs(my - jy) <= half + 1e-4 for jy in jy_list):
                poly.material_index = 1
            else:
                poly.material_index = 0
    else:
        me, _ = flat('floor', cuts(width, holes, 0), cuts(depth, holes, 1), 0, holes)
        paint = M['floor']
        if 'floor_picture' in spec:   # a patterned carpet: one picture across the whole floor, its top edge north
            paint = paint.copy()      # the stairs' treads keep the plain colour
            uv = me.uv_layers.new(name='UVMap')
            for loop in me.loops:
                c = me.vertices[loop.vertex_index].co
                uv.data[loop.index].uv = (c.x / width, c.y / depth)
            picture = paint.node_tree.nodes.new('ShaderNodeTexImage')
            picture.image = bpy.data.images.load(os.path.join(ROOT, 'rooms', spec['room'], spec['floor_picture']))
            picture.image.pack()
            shader = next(n for n in paint.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
            paint.node_tree.links.new(picture.outputs['Color'], shader.inputs['Base Color'])
        me.materials.append(paint)
    # Walls and skirting draw their own bottom edges. The sheet can span several
    # doorways in a single edge. Keep its inner borders around actual stair holes.
    floor_seams(me, lambda a, b: (a.x == b.x and (a.x == 0 or abs(a.x - width) < 1e-5))
                               or (a.y == b.y and (a.y == 0 or abs(a.y - depth) < 1e-5)))
    link(scene, 'floor', me, kind='floor')


def trim_mesh(scene, name, parts, kind='trim'):
    """Keep the fixed pieces of one sash or fascia together in a single draw per paint."""
    bm = bmesh.new()
    for part in parts:
        bm.from_mesh(part)
    mesh = door_mesh(name, bm, Vector(), [parts[0].materials[0]])
    for part in parts:
        bpy.data.meshes.remove(part)
    return link(scene, name, mesh, kind=kind, solid=True, surface='wood')


def street_window(scene, op: dict, wall: float, M: dict) -> None:
    x, width = op['from'], op['width']
    z, top = op['sill'], op['sill'] + op['height']
    mid, half = x + width / 2, z + op['height'] / 2
    name = op['name']
    trim = M['trim']

    def upright(cx, y, w):
        return box_mesh(name, (cx - w, y - .032, z), (cx + w, y + .032, top), trim)

    if not op.get('bay'):
        side = -1 if op['wall'] == 'north' else 1
        bars = [upright(mid, wall + side * .014, .026)]
        for a, b in ((x, mid - .026), (mid + .026, x + width)):
            y = wall + side * .014
            bars.append(box_mesh(name, (a, y - .019, half - .018), (b, y + .019, half + .018), trim))
        trim_mesh(scene, name + ' sash', bars)
        return

    # Only the posts, head and sill stay put across the angled returns.
    # Each return carries its own frame in Godot. A fixed crossbar here
    # would remain across the hole when a casement swings out.
    depth = op['bay']
    front = wall - depth
    corner = width * .27
    path = [(x, wall), (mid - corner, front), (mid + corner, front), (x + width, wall)]
    rim = [(x - .095, wall), (mid - corner - .05, front - .075),
           (mid + corner + .05, front - .075), (x + width + .095, wall)]
    stool = plan_mesh(name, rim, z - .085, z, trim)
    link(scene, name + ' frame sill', stool, kind='wall', solid=True, surface='wood')
    bars = [upright(px, py, .034) for px, py in path]
    for bottom in (z, top - .036):
        bars.append(box_mesh(name, (mid - corner + .034, front - .023, bottom),
                             (mid + corner - .034, front + .023, bottom + .036), trim))
    for i, ((a, u), (b, v)) in enumerate(zip(path, path[1:])):
        delta = Vector((b - a, v - u))
        if i != 1:
            # A narrow rebate covers the moving frame's running clearance.
            # Its inner lip sits 2 mm behind the leaf, clear of the pull.
            along = delta.normalized()
            out = Vector((along.y, -along.x))

            def stop(left, right, back, face, low, high):
                p = Vector((a, u)) + along * left
                q = Vector((a, u)) + along * right
                bars.append(plan_mesh(name, [p + back * out, q + back * out,
                                             q + face * out, p + face * out], low, high, trim))

            d = delta.length
            for left, right in ((.012, .047), (d - .047, d - .012)):
                stop(left, right, -.021, .018, z, top)
            for left, right in ((.012, .055), (d - .055, d - .012)):
                stop(left, right, -.038, -.021, z, top)
            stop(.055, d - .055, -.038, -.021, z, z + .015)
            stop(.055, d - .055, -.038, -.021, top - .015, top)
        pane = link(scene, '%s light %d' % (name, i), None, ((a + b) / 2, (u + v) / 2, half),
                    bay_light=[delta.length, top - z, i])
        pane.rotation_euler.z = math.atan2(v - u, b - a)
    bars.append(plan_mesh(name, rim, top, top + .075, trim))
    trim_mesh(scene, name + ' sash', bars)

    # A half dome, flattened slightly, with a rolled bottom edge. The back
    # stops at the house face. No second plate running through the inside wall.
    bm = bmesh.new()
    rows = []
    for j in range(7):
        angle = j * math.pi / 14
        radius = math.cos(angle)
        row = []
        for i in range(17):
            t = math.pi * i / 16
            row.append(bm.verts.new((mid - (width / 2 + .11) * math.cos(t) * radius,
                                     wall - (depth + .19) * math.sin(t) * radius,
                                     top + .075 + .505 * math.sin(angle))))
        rows.append(row)
        if j:
            for i in range(16):
                bm.faces.new([rows[j-1][i], rows[j-1][i+1], row[i+1], row[i]])
    apex = bm.verts.new((mid, wall, top + .58))
    for i in range(16):
        bm.faces.new([rows[-1][i], rows[-1][i+1], apex])
    bm.faces.new(rows[0])
    bm.faces.new([row[0] for row in rows] + [apex] + [row[-1] for row in reversed(rows)])
    hood = door_mesh(name + ' hood', bm, Vector(), [M['hood']])
    link(scene, name + ' hood', hood, kind='trim', solid=True, surface='wood')


def front_gable(scene, roof: dict, M: dict) -> None:
    """The overhanging rake and the fixed four-light window of an unoccupied attic."""
    (left, face), (right, _) = roof['box']
    eave, ridge = roof['eave'], roof['ridge']
    mid = (left + right) / 2
    start = max([left] + [hi[0] for lo, hi in roof.get('cut', []) if lo[0] <= left and lo[1] <= face < hi[1]])
    rise = (ridge - eave) / (right - mid)
    along = [(start, eave + (start - left) * rise), (mid, ridge), (right, eave)]
    strip = along + [(x, z - .135) for x, z in reversed(along)]
    # The bottom of the rake shadows the wall and projects past the attic casing.
    bm = bmesh.new()
    door_slab(bm, lambda x, z, y: Vector((x, y, z)), strip, face - roof['verge'], face, 0)
    fascia = door_mesh(roof['name'] + ' verge', bm, Vector(), [M[roof['colour']]])
    link(scene, roof['name'] + ' verge', fascia, kind='trim', solid=True)
    if 'loft' not in roof:
        return
    side = roof['loft']
    l, r = mid - side / 2, mid + side / 2
    low = eave + .28
    high = low + side
    cross = (low + high) / 2
    parts = []
    for a, b, c, d in [(l - .06, l, low, high), (r, r + .06, low, high),
                       (l - .06, r + .06, high, high + .06), (l - .08, r + .08, low - .065, low),
                       (mid - .022, mid + .022, low, high),
                       (l, mid - .022, cross - .022, cross + .022), (mid + .022, r, cross - .022, cross + .022)]:
        parts.append(box_mesh('attic casing', (a, face - .085, c), (b, face - .02, d), M['trim']))
    trim_mesh(scene, roof['name'] + ' loft frame', parts)
    glass = box_mesh('attic glass', (l - .06, face - .02, low - .055), (r + .06, face, high + .06), M['attic'])
    link(scene, roof['name'] + ' loft glass', glass, kind='trim', solid=True, surface='glass')

def build_outdoors(scene, spec: dict, M: dict) -> None:
    """An outdoor room (docs/room-spec.md, "Outdoors"): ground out to the sky, except where the house
    stands; a sky dome over it all; and the roofs seen from here. No ceiling. The walls it lists are the
    house's own, seen from outside: build_shell makes them.

    The ground is one sheet, including the banks beside a driveway. The dome is half a ball
    round the room's middle, painted with the room's sky
    picture: it is "sky" (no collision, never darkened), and "dome" keeps it out of the ink outlines and
    tells the app to draw it unlit, so the picture's colours are the sky's."""
    o = spec['outdoors']
    width, depth = spec['size']
    if o['sky'] == 'town':
        # The surrounding streets supply the ground and sky beyond this opening.
        floor_mesh(scene, spec, M)
        return
    cx, cy, radius = width / 2, depth / 2, o['radius']
    holes = list(o.get('house', []))
    edge = radius * 1.05   # the ground reaches a little past the dome all round, so no gap shows at its foot
    across, along = driveway.profile(spec)
    xs = {cx - edge, cx + edge} | {c[0] for box in holes for c in box}
    ys = {cy - edge, cy + edge} | {c[1] for box in holes for c in box}
    if across:
        # Concrete owns the middle. Only subdivide enough to keep the
        # twist across a triangle under a few millimetres.
        lo, hi = next(b['box'] for b in spec['boxes'] if 'verges' in b)
        holes.append([[lo[0], along[0][0]], [hi[0], along[-2][0]]])
        xs.update(x for x, _ in across)
        ys.update(y for y, _ in along)
        for (a, low), (b, high) in zip(along, along[1:]):
            count = math.ceil(abs(high - low) / .025)
            ys.update(a + (b - a) * i / count for i in range(1, count))
    if 'bounds' in o:
        (x0, y0), (x1, y1) = o['bounds']
        xs = {x0, x1} | {x for x in xs if x0 < x < x1}
        ys = {y0, y1} | {y for y in ys if y0 < y < y1}
    ground, _ = flat('ground', sorted(xs), sorted(ys), 0.0, holes)
    if across:
        for v in ground.vertices:
            v.co.z = driveway.sample(across, v.co.x) * driveway.sample(along, v.co.y)
    ground.materials.append(M['floor'])
    link(scene, 'ground', ground, kind='floor')

    b = bmesh.new()
    segments, rings = 48, 12
    uv = b.loops.layers.uv.new('UVMap')
    rows = []
    for j in range(rings + 1):   # from the horizon up; the last row is the top, all one point
        up = (math.pi / 2) * j / rings
        rows.append([b.verts.new((cx + radius * math.cos(up) * math.cos(2 * math.pi * i / segments),
                                  cy + radius * math.cos(up) * math.sin(2 * math.pi * i / segments), radius * math.sin(up)))
                     for i in range(segments + 1)])   # one extra on the seam, so the picture wraps round once
    for j in range(rings):
        for i in range(segments):
            corners = [(rows[j][i], i, j), (rows[j][i + 1], i + 1, j), (rows[j + 1][i + 1], i + 1, j + 1), (rows[j + 1][i], i, j + 1)]
            if j == rings - 1:   # at the top two corners are the same point
                corners = corners[:3]
            f = b.faces.new([c[0] for c in corners])
            for loop, (_, u, v) in zip(f.loops, corners):
                loop[uv].uv = (u / segments, v / rings)
    bmesh.ops.remove_doubles(b, verts=rows[-1], dist=0.0001)
    me = bpy.data.meshes.new('sky dome')
    b.to_mesh(me)
    b.free()
    sky = bpy.data.materials.new('sky dome')
    sky.use_nodes = True
    shader = next(n for n in sky.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    picture = sky.node_tree.nodes.new('ShaderNodeTexImage')
    picture.image = bpy.data.images.load(os.path.join(ROOT, 'rooms', spec['room'], o['sky']))
    picture.image.pack()
    sky.node_tree.links.new(picture.outputs['Color'], shader.inputs['Base Color'])
    shader.inputs['Roughness'].default_value = 1.0
    me.materials.append(sky)
    link(scene, 'sky dome', me, kind='sky', dome=True)

    for r in o.get('roofs', []):
        (x0, y0), (x1, y1) = r['box']
        crosswise = r.get('axis') == 'north'
        cuts = r.get('cut', [])
        if crosswise:
            if r.get('verge'):
                front_gable(scene, r, M)
            x0, y0, x1, y1 = y0, x0, y1, x1
            cuts = [[(y, x) for x, y in cut] for cut in cuts]
        mid, eave = (y0 + y1) / 2, r['eave']

        def height(y: float) -> float:
            return eave + (r['ridge'] - eave) * (1 - abs(y - mid) / ((y1 - y0) / 2))

        # The roof is built cell by cell on a grid through its ridge and the corners of its cuts, so where a cut
        # takes a piece out, the roof is closed there with a wall of its own and stays one welded shape: the
        # slopes on either side of a cut's corner meet flat, with no line inked between them.
        xs = sorted({x0, x1} | {c[i][0] for c in cuts for i in (0, 1) if x0 < c[i][0] < x1})
        ys = sorted({y0, mid, y1} | {c[i][1] for c in cuts for i in (0, 1) if y0 < c[i][1] < y1})

        def kept(i: int, j: int) -> bool:
            if not (0 <= i < len(xs) - 1 and 0 <= j < len(ys) - 1):
                return False
            cx, cy = (xs[i] + xs[i + 1]) / 2, (ys[j] + ys[j + 1]) / 2
            return not any(lo[0] < cx < hi[0] and lo[1] < cy < hi[1] for lo, hi in cuts)

        b = bmesh.new()
        corners = {}

        def face(points, colour: int) -> None:
            vs = []
            for p in points:
                if crosswise:
                    p = (p[1], p[0], p[2])
                key = tuple(round(c, 5) for c in p)
                if key not in corners:
                    corners[key] = b.verts.new(key)
                v = corners[key]
                if v not in vs:   # an end at the eaves is a triangle: its top and bottom corners meet
                    vs.append(v)
            if len(vs) >= 3:
                b.faces.new(vs).material_index = colour

        for i in range(len(xs) - 1):
            for j in range(len(ys) - 1):
                if not kept(i, j):
                    continue
                xa, xb, ya, yb = xs[i], xs[i + 1], ys[j], ys[j + 1]
                face([(xa, ya, height(ya)), (xb, ya, height(ya)), (xb, yb, height(yb)), (xa, yb, height(yb))], 0)   # the slope
                face([(xa, ya, eave), (xa, yb, eave), (xb, yb, eave), (xb, ya, eave)], 1)                         # the underside
                for di, dj, (pa, qa), (pb, qb) in ((-1, 0, (xa, ya), (xa, yb)), (1, 0, (xb, ya), (xb, yb)),
                                                    (0, -1, (xa, ya), (xb, ya)), (0, 1, (xa, yb), (xb, yb))):
                    if not kept(i + di, j + dj):   # an edge of the roof: an end, or where a cut stops it
                        face([(pa, qa, eave), (pb, qb, eave), (pb, qb, height(qb)), (pa, qa, height(qa))], 1)
        bmesh.ops.recalc_face_normals(b, faces=b.faces)
        bmesh.ops.dissolve_limit(b, angle_limit=math.radians(0.1), verts=b.verts, edges=b.edges, delimit={'MATERIAL'})   # back to whole slopes
        me = bpy.data.meshes.new(r['name'])
        b.to_mesh(me)
        b.free()
        me.materials.append(M[r['colour']])
        me.materials.append(M[r.get('ends', 'wall')])   # the gable ends and the underside: the walls' colour
        link(scene, r['name'], me, kind='trim', tag='fixed', solid=True)


def stair_lid(spec: dict, flight: dict):
    """A box above the ceiling that spans the lower end of a flight."""
    along = 1 if flight['up'] in ('north', 'south') else 0
    across = 1 - along
    foot = 0 if flight['up'] in ('north', 'east') else 1
    well = flight['box']
    for piece in spec.get('boxes', []):
        box = piece['box']
        if (spec['ceiling'] < box[0][2] < box[1][2] <= flight['rise']
                and all(box[i][across] == well[i][across] for i in (0, 1))
                and box[foot][along] == well[foot][along]
                and well[0][along] < box[1 - foot][along] < well[1][along]):
            return piece
    return None


def build_stairs(scene, s: dict, spec: dict, M: dict) -> None:
    """One straight flight (docs/room-spec.md, "Stairs"): a solid block of steps, which you see and
    your hands feel; the slope over their noses that the body walks up, carried as "ramp" for
    godot/house.gd to make solid; and the lining of the hole it goes up through."""
    (x0, y0), (x1, y1) = s['box']
    steps, rise = s['steps'], s['rise']
    run = (y1 - y0) if s['up'] in ('north', 'south') else (x1 - x0)
    tread, riser = run / (steps - 1), rise / steps   # the last riser lands on the floor above

    def point(across: int, along: float, z: float) -> Vector:   # across: 0 or 1, its two sides. along: metres from its foot
        if s['up'] == 'north':
            return Vector(((x0, x1)[across], y0 + along, z))
        if s['up'] == 'south':
            return Vector(((x0, x1)[across], y1 - along, z))
        if s['up'] == 'east':
            return Vector((x0 + along, (y0, y1)[across], z))
        return Vector((x1 - along, (y0, y1)[across], z))

    profile = [(0.0, 0.0)] + [p for k in range(1, steps) for p in (((k - 1) * tread, k * riser), (k * tread, k * riser))] + [(run, 0.0)]
    b = bmesh.new()
    sides = [[b.verts.new(point(across, along, z)) for along, z in profile] for across in (0, 1)]
    for side in sides:
        b.faces.new(side).material_index = 2
    for i, (along, z) in enumerate(profile):
        j = (i + 1) % len(profile)
        face = b.faces.new([sides[0][i], sides[0][j], sides[1][j], sides[1][i]])
        tread_top = z == profile[j][1] and z > 0
        riser_front = along == profile[j][0] and z < profile[j][1]
        face.material_index = 0 if tread_top else 1 if riser_front else 2
    bmesh.ops.recalc_face_normals(b, faces=b.faces)
    me = bpy.data.meshes.new(s['name'])
    b.to_mesh(me)
    b.free()
    for colour in ('floor', 'skirting', 'wall'):   # treads, risers, the sides
        me.materials.append(M[colour])
    # The slope, from the side: it starts under this floor and ends in a level stretch under the floor
    # above, so the body meets flat faces at both ends, never an edge. Four corners for each side.
    under, over = 0.25, 0.3
    ramp = [c for across in (0, 1) for along, z in ((-tread - under * tread / riser, -under), (run, rise), (run + over, rise), (run, -under))
            for c in point(across, along, z)]
    link(scene, s['name'], me, kind='trim', tag='fixed', solid=True, ramp=ramp, surface=s.get('surface', 'wood'))

    ceiling = spec['ceiling']
    if rise > ceiling:   # the hole in the ceiling is lined, up to the floor above
        # Stop at the underside of a lid where it covers the flight. Otherwise
        # the wall itself reaches the carpet and can sparkle through it.
        rim = [(0, rise)]
        lid = stair_lid(spec, s)
        if lid:
            lo, hi = lid['box']
            axis = 1 if s['up'] in ('north', 'south') else 0
            end = hi[axis] - lo[axis]
            rim = [(0, lo[2]), (end, lo[2]), (end, rise)]
        profile = [(0, ceiling), *rim, (run, rise), (run, ceiling)]
        b = bmesh.new()
        sides = [[b.verts.new(point(across, along, z)) for along, z in profile] for across in (0, 1)]
        for side in sides:
            b.faces.new(side)
        for i, j in ((0, 1), (-2, -1)):
            b.faces.new([sides[0][i], sides[0][j], sides[1][j], sides[1][i]])
        centre = Vector(((x0 + x1) / 2, (y0 + y1) / 2, ceiling))
        b.normal_update()
        for face in b.faces:
            if face.normal.dot(centre - face.calc_center_median()) < 0:
                face.normal_flip()   # facing into the hole
        me = bpy.data.meshes.new(s['name'] + ' well')
        b.to_mesh(me)
        b.free()
        # The floor above draws the exposed rim. Keep the ceiling edge here,
        # but no strokes reaching up through solid carpet, even at the corners.
        floor_seams(me, lambda a, b: max(a.z, b.z) > ceiling + 1e-5)
        me.materials.append(M['wall'])
        link(scene, s['name'] + ' well', me, kind='wall')


def arch_top(w: dict, wall: str, middle: float, spring: float, r: float, thick: float):
    """A cylinder through the wall that cuts an arch's half-round top."""
    b = bmesh.new()
    bmesh.ops.create_cone(b, cap_ends=True, segments=32, radius1=r, radius2=r, depth=thick + 0.1)
    me = bpy.data.meshes.new('cut')
    b.to_mesh(me)
    b.free()
    cylinder = bpy.data.objects.new('cut', me)
    cylinder.rotation_euler = (math.radians(90), 0, 0) if wall in ('south', 'north') else (0, math.radians(90), 0)
    cylinder.location = w['o'] + w['a'] * middle + w['out'] * (thick / 2) + Vector((0, 0, spring))
    return cylinder


def cut(ob, cutter) -> None:
    bpy.context.scene.collection.objects.link(cutter)
    mod = ob.modifiers.new('cut', 'BOOLEAN')
    mod.operation, mod.solver, mod.object = 'DIFFERENCE', 'EXACT', cutter
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.data.objects.remove(cutter)


# ---------- doors in doorways ----------

def doorway_frame(scene, op: dict, w: dict, thick: float, M: dict) -> None:
    """A frame on this room's side of an open doorway whose door is a prop of the room beyond: the casing on this
    face of the wall, the lining through both walls, and at the end of it a stop and a sill board, which reach
    "leaf" metres into that room, to the shut door. Without them the paint of two walls, the back of the door's
    own casing and a strip of the room's floor show outside. "clear" is what that door leaves free: its width,
    how high its round head begins, its height."""
    f = op['frame']
    sill, a0, a1, height = op.get('sill', 0.0), op['from'], op['from'] + op['width'], op.get('sill', 0.0) + op['height']
    wide, spring, top = f['clear']
    middle = (a0 + a1) / 2
    head = [(middle - wide / 2 * math.cos(math.pi * i / ARC), sill + spring + (top - spring) * math.sin(math.pi * i / ARC)) for i in range(ARC + 1)]
    clear = [(middle - wide / 2, sill)] + head + [(middle + wide / 2, sill)]
    lining, hole = (door_outline(a0, a1, height, True, grow, sill) for grow in (-LINING, -0.001))   # a hair inside the wall's cut, as in build_doors

    def place(a, z, depth):
        return w['o'] + w['a'] * a + w['out'] * depth + Vector((0, 0, z))

    b = bmesh.new()
    door_ring(b, place, lining, door_outline(a0, a1, height, True, CASING, sill), -CASING_DEPTH, 0.0, 0)
    door_ring(b, place, lining, hole, 0.0, 2 * thick, 0)
    end = 2 * thick + f['leaf']
    door_ring(b, place, clear, hole, 2 * thick - 0.04, end, 0)
    lo, hi = bounds([place(clear[0][0], sill, 2 * thick - 0.04), place(clear[-1][0], sill + SILL, end)])
    board = bmesh.ops.create_cube(b, size=1.0)['verts']
    bmesh.ops.scale(b, vec=hi - lo, verts=board)
    bmesh.ops.translate(b, vec=(lo + hi) / 2, verts=board)
    link(scene, op['name'] + ' frame', door_mesh(op['name'] + ' frame', b, Vector(), [M[f['colour']]]), kind='trim', tag='fixed', solid=True)


def door_outline(a0: float, a1: float, height: float, round_top: bool, grow: float, bottom: float = 0.0) -> list:
    """The edge of a doorway, as (along the wall, up) points from the foot of one side, over the top, to the
    foot of the other. `grow` moves it outward all round (negative: inward), keeping a round top round
    about the same middle, so outlines of one doorway nest inside each other with matching points."""
    middle, half = (a0 + a1) / 2, (a1 - a0) / 2 + grow
    if round_top:
        spring = height - (a1 - a0) / 2   # where the half circle starts
        top = [(middle - half * math.cos(math.pi * i / ARC), spring + half * math.sin(math.pi * i / ARC)) for i in range(ARC + 1)]
    else:
        top = [(middle - half, height + grow), (middle + half, height + grow)]
    return [(middle - half, bottom)] + top + [(middle + half, bottom)]


def door_ring(b, place, inner: list, outer: list, d0: float, d1: float, material: int) -> None:
    """A band between two nested outlines, d0 to d1 through the wall: a casing, or the lining."""
    rows = [[b.verts.new(place(a, z, d)) for a, z in line] for line in (inner, outer) for d in (d0, d1)]
    i0, i1, o0, o1 = rows
    faces = []
    for k in range(len(inner) - 1):
        faces += [(i0[k], i0[k + 1], o0[k + 1], o0[k]), (i1[k], o1[k], o1[k + 1], i1[k + 1]),
                  (i0[k], i1[k], i1[k + 1], i0[k + 1]), (o0[k], o0[k + 1], o1[k + 1], o1[k])]
    faces += [(i0[0], o0[0], o1[0], i1[0]), (i0[-1], i1[-1], o1[-1], o0[-1])]   # its two feet
    for f in faces:
        b.faces.new(f).material_index = material


def darken_hex(hex_colour: str, factor: float = 0.87) -> str:
    """Slightly deeper sRGB swatch for bevelled Colonial door moulding recesses."""
    c = [max(0, min(255, round(int(hex_colour[i:i + 2], 16) * factor))) for i in (1, 3, 5)]
    return '#%02X%02X%02X' % (c[0], c[1], c[2])


def door_panels(a0: float, a1: float, height: float, round_top: bool) -> list[tuple[list, list]]:
    """Recessed Colonial door panels in (along-wall, up) coordinates, keeping clear of the stile,
    kick rail, and middle lock/knob rail (0.84..1.17 m). Returns [(outer_cw, inner_cw), ...]."""
    l0, l1 = a0 + LINING + LEAF_GAP, a1 - LINING - LEAF_GAP
    w_leaf = l1 - l0
    stile, bevel = 0.115, 0.010
    if w_leaf < 2 * (stile + bevel) + 0.14 or height < 1.55:
        return []
    mid = (a0 + a1) / 2
    mullion_half = 0.032

    def rect_pair(x0: float, x1: float, z0: float, z1: float) -> tuple[list, list]:
        outer = [(x0, z0), (x0, z1), (x1, z1), (x1, z0)]
        inner = [(x0 + bevel, z0 + bevel), (x0 + bevel, z1 - bevel), (x1 - bevel, z1 - bevel), (x1 - bevel, z0 + bevel)]
        return (outer, inner)

    panels: list[tuple[list, list]] = []
    # Lower Colonial panel(s), safely below the 0.95 m doorknob.
    z_lo0, z_lo1 = 0.20, 0.84
    if w_leaf >= 0.70:
        panels.append(rect_pair(l0 + stile, mid - mullion_half, z_lo0, z_lo1))
        panels.append(rect_pair(mid + mullion_half, l1 - stile, z_lo0, z_lo1))
    else:
        panels.append(rect_pair(l0 + stile, l1 - stile, z_lo0, z_lo1))

    # Upper Colonial panel(s), right at eye & knuckle knocking height (above the 1.10 m lock).
    z_up0 = 1.17
    if round_top:
        spring = height - (a1 - a0) / 2
        if spring > z_up0 + bevel + 0.08:
            outer_up = door_outline(a0, a1, height, True, -LINING - LEAF_GAP - stile, z_up0)
            inner_up = door_outline(a0, a1, height, True, -LINING - LEAF_GAP - stile - bevel, z_up0 + bevel)
            panels.append((outer_up, inner_up))
    else:
        z_up1 = height - LINING - LEAF_GAP - 0.125
        if z_up1 > z_up0 + 2 * bevel + 0.12:
            if w_leaf >= 0.70:
                panels.append(rect_pair(l0 + stile, mid - mullion_half, z_up0, z_up1))
                panels.append(rect_pair(mid + mullion_half, l1 - stile, z_up0, z_up1))
            else:
                panels.append(rect_pair(l0 + stile, l1 - stile, z_up0, z_up1))
    return panels


def door_slab(b, place, outline: list, d0: float, d1: float, material: int,
              panels: list | None = None, bevel_material: int | None = None, viewer=None) -> None:
    """A solid shape with that outline (which must bulge outward everywhere), d0 to d1 thick: the leaf.
    When `panels` is supplied, carves manifold bevelled Colonial recesses into both faces so bake_ink.py
    bakes crisp cartoon moulding lines for VR stereo depth perception."""
    front = [b.verts.new(place(a, z, d0)) for a, z in outline]
    back = [b.verts.new(place(a, z, d1)) for a, z in outline]
    for k in range(len(outline)):
        b.faces.new((front[k], back[k], back[k - 1], front[k - 1])).material_index = material
    if viewer:
        # A bevelled sleeve through the actual slab. The hall end flares out so
        # the rim stays readable with one eye close to the door.
        rows = []
        for depth, radius, outer, colour in [(d0, .029, front, 0), (d0 - .005, .027, None, 2),
                                              (d0 - .005, .022, None, 2), (d1 + .003, .014, None, 1),
                                              (d1 + .003, .019, None, 2), (d1, .021, back, 2)]:
            circle = [(viewer[0] + radius * math.cos(math.tau * i / 20),
                       viewer[1] - radius * math.sin(math.tau * i / 20)) for i in range(20)]
            ring = [b.verts.new(place(a, z, depth)) for a, z in circle]
            if outer:
                vs = list(reversed(outer)) + ring
                loops = [[Vector((a, z, 0)) for a, z in p] for p in (reversed(outline), circle)]
                for tri in tessellate_polygon(loops):
                    b.faces.new([vs[i] for i in tri]).material_index = material
            if rows:
                for k in range(len(ring)):
                    b.faces.new((rows[-1][k-1], rows[-1][k], ring[k], ring[k-1])).material_index = colour
            rows.append(ring)
        return
    if not panels:
        b.faces.new(front).material_index = material
        b.faces.new(back[::-1]).material_index = material
        return

    bev_mat = material if bevel_material is None else bevel_material
    recess = 0.008 if d1 > d0 else -0.008   # 8 mm inward on each face of the 40 mm leaf (~39 deg bevel > 30 deg CREASE)
    for outer_vs, d_surf, d_in in ((front, d0, d0 + recess), (back, d1, d1 - recess)):
        polylines = [[Vector((a, z, 0.0)) for a, z in reversed(outline)]]
        flat_vs = list(reversed(outer_vs))
        for p_out_cw, p_in_cw in panels:
            out_ring = [b.verts.new(place(a, z, d_surf)) for a, z in p_out_cw]
            in_ring = [b.verts.new(place(a, z, d_in)) for a, z in p_in_cw]
            polylines.append([Vector((a, z, 0.0)) for a, z in p_out_cw])
            flat_vs.extend(out_ring)
            n_ring = len(out_ring)
            for m in range(n_ring):
                m2 = (m + 1) % n_ring
                b.faces.new((out_ring[m], out_ring[m2], in_ring[m2], in_ring[m])).material_index = bev_mat
            b.faces.new(in_ring).material_index = material
        for i0, i1, i2 in tessellate_polygon(polylines):
            va, vb, vc = flat_vs[i0], flat_vs[i1], flat_vs[i2]
            if va is vb or vb is vc or vc is va:
                continue
            try:
                b.faces.new((va, vb, vc)).material_index = material
            except ValueError:
                pass


def door_mesh(name: str, b, origin: Vector, materials: list) -> bpy.types.Mesh:
    bmesh.ops.translate(b, vec=-origin, verts=b.verts)
    bmesh.ops.recalc_face_normals(b, faces=b.faces)
    me = bpy.data.meshes.new(name)
    b.to_mesh(me)
    b.free()
    for m in materials:
        me.materials.append(m)
    return me


def build_doors(scene, spec: dict, report: dict) -> None:
    """Every opening with a "door": a frame round it on both faces of the wall and lining it, and a door
    on a hinge, with a round knob on each face and perhaps a thumb-turn lock on this room's side.

    The doorway runs through this room's wall and, when the room beyond is built ("open"), through that
    room's wall too, which stands back to back with this one and is taken to be as thick. The door sits
    flush with the face it opens toward, hinged at its corner there, so it swings clear of its frame."""
    M = {k: flat_material('door ' + k, v) for k, v in spec['colours'].items()}
    walls = wall_frames(spec)
    thick = spec['wall_thickness']
    for op in (o for o in spec['openings'] if 'door' in o):
        d = op['door']
        w = walls[op['wall']]
        a0, a1, height, round_top = op['from'], op['from'] + op['width'], op['height'], op['type'] == 'arch'
        far = 2 * thick if op.get('open') else thick   # the other face of the doorway

        def place(a, z, depth):   # along the wall, up, and outward from this room's face of the wall
            return w['o'] + w['a'] * a + w['out'] * depth + Vector((0, 0, z))

        inward = d.get('opens', 'in') == 'in'
        # The frame: a casing on each face and the lining between, one fixed object.
        b = bmesh.new()
        opening = door_outline(a0, a1, height, round_top, 0.0)
        door_ring(b, place, opening, door_outline(a0, a1, height, round_top, CASING), -CASING_DEPTH, 0.0, 0)
        door_ring(b, place, opening, door_outline(a0, a1, height, round_top, CASING), far, far + CASING_DEPTH, 1)
        door_ring(b, place, door_outline(a0, a1, height, round_top, -LINING), door_outline(a0, a1, height, round_top, -0.001), 0.0, far,
                  1 if d.get('entrance') else 0)   # a hair inside the wall's cut, so the two never flicker. A front door's is the outside's colour
        if d.get('entrance'):   # a sill board across the doorway's floor, in front of the shut door on the outside
            sill = bmesh.ops.create_cube(b, size=1.0)['verts']
            lo, hi = bounds([place(a0, 0.0, (LEAF if inward else 0.0) + LEAF_GAP), place(a1, SILL, far if inward else far - LEAF - LEAF_GAP)])
            bmesh.ops.scale(b, vec=hi - lo, verts=sill)
            bmesh.ops.translate(b, vec=(lo + hi) / 2, verts=sill)
            for f in {f for v in sill for f in v.link_faces}:
                f.material_index = 1
        frame = d.get('frame', 'skirting')
        link(scene, op['name'] + ' frame', door_mesh(op['name'] + ' frame', b, Vector(), [M[frame], M[d.get('frame_beyond', frame)]]),
             kind='trim', tag='fixed', solid=True)

        # The door. It opens toward this room ("in") or the room beyond ("out"), flush with that face.
        hinge_low = d['hinge'] in ('west', 'south')        # at the start of the wall's run, where "from" counts from
        l0, l1 = a0 + LINING + LEAF_GAP, a1 - LINING - LEAF_GAP
        face = 0.0 if inward else far                     # the face it opens toward
        back = LEAF if inward else -LEAF                  # how far into the doorway it reaches from there
        hinge_point = place(l0 if hinge_low else l1, FLOOR_GAP, face)
        b = bmesh.new()
        colour_key = d.get('colour', 'door')
        bevel_mat = flat_material('door bevel ' + colour_key, darken_hex(spec['colours'][colour_key], 0.87))
        viewer = ((a0 + a1) / 2, d['peephole']) if 'peephole' in d else None
        paints = [M[colour_key], bevel_mat]
        if viewer:
            paints = [M[colour_key], flat_material('viewer glass', '#241832'), M[d.get('plate', 'knob')]]
        door_slab(b, place, door_outline(a0, a1, height, round_top, -LINING - LEAF_GAP, FLOOR_GAP), face, face + back, 0,
                  panels=None if viewer or d.get('steel') else door_panels(a0, a1, height, round_top), bevel_material=1, viewer=viewer)
        if d.get('steel'):
            # Riveted straps on both faces move with the same solid leaf.
            paints.append(M[frame])
            for surface, outward in ((min(face, face + back), -1), (max(face, face + back), 1)):
                for z in (.24, height - .24):
                    ends = [(l0 + .03, z - .05), (l0 + .03, z + .05), (l1 - .03, z + .05), (l1 - .03, z - .05)]
                    door_slab(b, place, ends, surface, surface + outward * .012, 1)
                    for a in (l0 + .08, (l0 + l1) / 2, l1 - .08):
                        at = place(a, z, surface + outward * .012)
                        made = bmesh.ops.create_uvsphere(b, u_segments=8, v_segments=4, radius=.017,
                                                         matrix=Matrix.Translation(at))['verts']
                        for f in {f for v in made for f in v.link_faces}:
                            f.material_index = 2
        leaf = link(scene, op['name'] + ' door', door_mesh(op['name'] + ' door', b, hinge_point, paints), hinge_point)
        if d.get('steel'):
            leaf['surface'] = 'metal'
        if viewer:
            # One-way glass. Its outward face is dark from the step. Seen from
            # the hall the reverse is culled, leaving a direct stereo sightline.
            centre = place(*viewer, face + back + .002)
            disk = bpy.data.meshes.new('viewer glass')
            points = [place(viewer[0] + .015 * math.cos(math.tau * i / 20),
                            viewer[1] + .015 * math.sin(math.tau * i / 20), face + back + .002) - centre for i in range(20)]
            disk.from_pydata(points, [], [list(range(20))])
            if w['a'].cross(Vector((0, 0, 1))).dot(w['out']) < 0:
                disk.flip_normals()
            disk.materials.append(paints[1])
            lens = link(scene, op['name'] + ' viewer glass', disk, centre - hinge_point,
                        kind='part', tag='moves', closed=True, decoration=True, one_way=True)
            lens.parent = leaf
        # It swings counter-clockwise about the hinge line seen from above when, from the hinge, the door
        # lies along `away` with the way it opens to the left of that; otherwise the line points down.
        away = w['a'] if hinge_low else -w['a']
        opens_to = -w['out'] if inward else w['out']
        up = 1.0 if away.cross(opens_to).z > 0 else -1.0
        for key, value in {'kind': 'part', 'tag': 'moves', 'solid': True, 'hinge': [0.0, 0.0, 0.0, 0.0, 0.0, up],
                           'swing': [0, d.get('max', 100)], 'door': d.get('start', 0)}.items():
            leaf[key] = value
        leaf['portal_key'] = op['name'] + ' door'   # stable manifest reference, independent of the imported node name
        if d.get('entrance'):   # the way into the house: one the player opens himself (godot/lib/interact/door.gd, Door.entrance)
            leaf['entrance'] = True
        report['props'][op['name'] + ' door'] = {'tag': 'moves', 'size': [round(v, 3) for v in (l1 - l0, LEAF, height - LINING - LEAF_GAP - FLOOR_GAP)],
                                                 'at': [round(v, 3) for v in hinge_point], 'parts': 1, 'faces': len(leaf.data.polygons)}

        # A round knob on each face, near the free edge. They ride on the door; a hand takes the door by them.
        backset = .106 if 'plate' in d else BACKSET
        knob_along = l1 - backset if hinge_low else l0 + backset
        sides = [('knob', face + (0.0 if inward else -LEAF), -1.0), ('knob beyond', face + (LEAF if inward else 0.0), 1.0)]
        for suffix, surface, outward in sides:
            centre = place(knob_along, KNOB_HEIGHT, surface + outward * 0.045)
            b = bmesh.new()
            facing = w['out'] * outward
            turn = Vector((0, 0, 1)).rotation_difference(facing).to_matrix().to_4x4()
            at_face = place(knob_along, KNOB_HEIGHT, surface)
            for radius, depth, middle in ((0.026, 0.008, 0.004), (0.009, 0.03, 0.02)):   # the round plate on the door, the neck
                bmesh.ops.create_cone(b, cap_ends=True, segments=16, radius1=radius, radius2=radius, depth=depth,
                                      matrix=Matrix.Translation(at_face + facing * middle) @ turn)
            bmesh.ops.create_uvsphere(b, u_segments=16, v_segments=8, radius=.035 if 'plate' in d else .028, matrix=Matrix.Translation(centre))
            paints = [M[d.get('knob', 'knob')]]
            if 'plate' in d:
                paints.append(M[d['plate']])
                plate = bmesh.ops.create_cube(b, size=1.0)['verts']
                bmesh.ops.scale(b, vec=(.096, .19, .006), verts=plate)
                bmesh.ops.transform(b, matrix=Matrix.Translation(at_face + facing * .003 - Vector((0, 0, .017))) @ turn, verts=plate)
                for f in {f for v in plate for f in v.link_faces}:
                    f.material_index = 1
            me = door_mesh(op['name'] + ' ' + suffix, b, centre, paints)
            me.shade_smooth()
            me.set_sharp_from_angle(angle=math.radians(CREASE))
            knob = link(scene, op['name'] + ' ' + suffix, me, centre - hinge_point, kind='part', tag='moves', solid=True, handle=True)
            knob.parent = leaf

        if d.get('lock'):   # a thumb-turn above the knob on this room's side: upright is open, turned a quarter is locked
            surface = sides[0][1]
            middle = place(knob_along, KNOB_HEIGHT + LOCK_ABOVE, surface)
            b = bmesh.new()
            facing = -w['out']
            turn = Vector((0, 0, 1)).rotation_difference(facing).to_matrix().to_4x4()
            bmesh.ops.create_cone(b, cap_ends=True, segments=16, radius1=0.024, radius2=0.024, depth=0.006,
                                  matrix=Matrix.Translation(middle + facing * 0.003) @ turn)
            lo, hi = bounds([middle - w['a'] * 0.006 - Vector((0, 0, 0.021)) + facing * 0.006,
                             middle + w['a'] * 0.006 + Vector((0, 0, 0.021)) + facing * 0.022])
            bar = bmesh.ops.create_cube(b, size=1.0)['verts']   # the bar a thumb and finger turn
            bmesh.ops.scale(b, vec=hi - lo, verts=bar)
            bmesh.ops.translate(b, vec=(lo + hi) / 2, verts=bar)
            me = door_mesh(op['name'] + ' lock', b, middle, [M[d.get('knob', 'knob')]])
            lock = link(scene, op['name'] + ' lock', me, middle - hinge_point, kind='part', tag='moves', solid=True,
                        knob=[*facing, 30, 0, 90])
            lock.parent = leaf
        if d.get('entrance'):   # the famous Simpsons spread-wing brass eagle door knocker on the front door's outdoor face
            mid_a = (l0 + l1) / 2
            surf_out = sides[1][1]
            out_dir = w['out']
            turn_out = Vector((0, 0, 1)).rotation_difference(out_dir).to_matrix().to_4x4()
            turn_ax = Vector((0, 0, 1)).rotation_difference(w['a']).to_matrix().to_4x4()
            brass_key = d.get('plate', d.get('knob', 'knob'))
            brass_mat = M[brass_key]
            bronze_mat = flat_material('knocker bronze ' + brass_key, darken_hex(spec['colours'][brass_key], 0.78))

            # 1. Fixed brass heritage oval backplate + spread-wing cartoon eagle crest + lower strike anvil:
            plate_origin = place(mid_a, 1.525, surf_out)
            b = bmesh.new()
            # Oval bevelled escutcheon backplate (8.6 cm wide x 16.0 cm tall x 8 mm deep):
            escutcheon = bmesh.ops.create_cone(b, cap_ends=True, segments=24, radius1=0.043, radius2=0.039, depth=0.008)['verts']
            bmesh.ops.scale(b, vec=(1.0, 1.86, 1.0), verts=escutcheon)
            bmesh.ops.transform(b, matrix=Matrix.Translation(place(mid_a, 1.518, surf_out) + out_dir * 0.004) @ turn_out, verts=escutcheon)
            # Smooth rounded brass strike anvil dome where the heavy ring raps at rest (z = 1.458):
            anvil = bmesh.ops.create_uvsphere(b, u_segments=18, v_segments=10, radius=0.015)['verts']
            bmesh.ops.scale(b, vec=(1.0, 0.55, 1.0), verts=anvil)
            bmesh.ops.transform(b, matrix=Matrix.Translation(place(mid_a, 1.458, surf_out) + out_dir * 0.009) @ turn_out, verts=anvil)
            # Eagle chest shield & perched body (z = 1.552):
            chest = bmesh.ops.create_uvsphere(b, u_segments=18, v_segments=10, radius=0.021)['verts']
            bmesh.ops.scale(b, vec=(0.95, 0.85, 1.15), verts=chest)
            bmesh.ops.translate(b, vec=place(mid_a, 1.552, surf_out) + out_dir * 0.013, verts=chest)
            # Clean sculpted spread eagle wings (smooth ovoids without overlapping 90-deg cube seams):
            for side_s in (-1.0, 1.0):
                for fi, (span_a, lift_z, tilt_deg, w_len, w_h) in enumerate(((0.044, 1.568, 26.0, 0.030, 0.010),
                                                                             (0.058, 1.588, 42.0, 0.034, 0.009))):
                    feather = bmesh.ops.create_uvsphere(b, u_segments=18, v_segments=10, radius=1.0)['verts']
                    bmesh.ops.scale(b, vec=(w_len, 0.006, w_h), verts=feather)
                    wing_mat = (Matrix.Translation(place(mid_a + side_s * span_a, lift_z, surf_out) + out_dir * (0.012 - fi * 0.001))
                                @ Matrix.Rotation(math.radians(side_s * tilt_deg), 4, out_dir)
                                @ Vector((1, 0, 0)).rotation_difference(w['a']).to_matrix().to_4x4())
                    bmesh.ops.transform(b, matrix=wing_mat, verts=feather)
                    for f in {f for v in feather for f in v.link_faces}:
                        f.material_index = 1 if fi == 1 else 0
            # Domed eagle head + curved hooked beak gripping the pivot barrel (z = 1.584):
            bmesh.ops.create_uvsphere(b, u_segments=18, v_segments=10, radius=0.016,
                                      matrix=Matrix.Translation(place(mid_a, 1.585, surf_out) + out_dir * 0.019))
            beak = bmesh.ops.create_cone(b, cap_ends=True, segments=16, radius1=0.0085, radius2=0.003, depth=0.018)['verts']
            beak_dir = (out_dir * 0.72 + Vector((0, 0, -0.69))).normalized()
            bmesh.ops.transform(b, matrix=Matrix.Translation(place(mid_a, 1.575, surf_out) + out_dir * 0.030)
                                @ Vector((0, 0, 1)).rotation_difference(beak_dir).to_matrix().to_4x4(), verts=beak)
            for f in {f for v in beak for f in v.link_faces}:
                f.material_index = 1
            # Horizontal hinge barrel under the beak (z = 1.556):
            bmesh.ops.create_cone(b, cap_ends=True, segments=16, radius1=0.007, radius2=0.007, depth=0.036,
                                  matrix=Matrix.Translation(place(mid_a, 1.556, surf_out) + out_dir * 0.022) @ turn_ax)
            me_crest = door_mesh(op['name'] + ' knocker crest', b, plate_origin, [brass_mat, bronze_mat])
            me_crest.shade_smooth()
            me_crest.set_sharp_from_angle(angle=math.radians(CREASE))
            crest_ob = link(scene, op['name'] + ' knocker crest', me_crest, plate_origin - hinge_point,
                            kind='part', tag='moves', solid=True, surface='metal')
            crest_ob.parent = leaf

            # 2. Swinging heavy brass knocker stirrup ring hanging from the eagle's beak pivot (z = 1.556 -> 1.456):
            pivot_pt = place(mid_a, 1.556, surf_out) + out_dir * 0.022
            b = bmesh.new()
            ring_segs, tube_segs = 20, 16
            rx, rz = 0.044, 0.049   # 8.8 cm wide x 9.8 cm drop oval ring
            ring_center = place(mid_a, 1.556 - rz, surf_out) + out_dir * 0.022
            loops = []
            for rs_i in range(ring_segs):
                th = 2.0 * math.pi * rs_i / ring_segs
                ca, sa = math.cos(th), math.sin(th)
                # Thicker striker boss at the bottom of the ring (sa ~ -1) where it raps the anvil:
                tube_r = 0.0068 + 0.0038 * max(0.0, -sa) ** 3
                c_pt = ring_center + w['a'] * (rx * ca) + Vector((0, 0, rz * sa))
                rad_out = (w['a'] * ca + Vector((0, 0, sa))).normalized()
                ring_v = []
                for ts_i in range(tube_segs):
                    ph = 2.0 * math.pi * ts_i / tube_segs
                    pt = c_pt + rad_out * (math.cos(ph) * tube_r) + out_dir * (math.sin(ph) * tube_r)
                    ring_v.append(b.verts.new(pt))
                loops.append(ring_v)
            for rs_i in range(ring_segs):
                nxt = loops[(rs_i + 1) % ring_segs]
                cur = loops[rs_i]
                is_boss = math.sin(2.0 * math.pi * (rs_i + 0.5) / ring_segs) < -0.82
                for ts_i in range(tube_segs):
                    ts_n = (ts_i + 1) % tube_segs
                    f = b.faces.new((cur[ts_i], nxt[ts_i], nxt[ts_n], cur[ts_n]))
                    f.material_index = 1 if is_boss else 0
            me_ring = door_mesh(op['name'] + ' knocker ring', b, pivot_pt, [brass_mat, bronze_mat])
            me_ring.shade_smooth()
            me_ring.set_sharp_from_angle(angle=math.radians(CREASE))
            lift_axis = Vector((0, 0, -1)).cross(out_dir).normalized()
            ring_ob = link(scene, op['name'] + ' knocker ring', me_ring, pivot_pt - hinge_point,
                           kind='part', tag='moves', solid=True, surface='metal', knocker=[*lift_axis, 80])
            ring_ob.parent = leaf
        print('DOOR', op['name'], 'opens', d.get('opens', 'in'), 'hinged', d['hinge'], 'lock' if d.get('lock') else '')


# ---------- built-in furniture drawn from sizes ----------

def railing_mesh(r: dict, ceiling: float, material, placed_posts: list | None = None) -> bpy.types.Mesh:
    """A banister: a handrail on square balusters, between two newel posts with a ball on top. "from"
    and "to" are the two ends of its foot, so one that climbs a flight slopes. What would pass the
    ceiling is cut off there: a flight's rail runs into the ceiling it climbs through. If an endpoint
    shares a corner with an earlier railing's newel post, it joins into that post cleanly without doubling."""
    post, rail, bar, gap = 0.09, 0.06, 0.03, 0.12
    a, c = Vector(r['from']), Vector(r['to'])
    height = r.get('height', 0.9)
    b = bmesh.new()
    posts = placed_posts if placed_posts is not None else []

    def upright(foot: Vector, top: float, width: float) -> None:
        made = bmesh.ops.create_cube(b, size=1.0)['verts']
        bmesh.ops.scale(b, vec=(width, width, top - foot.z), verts=made)
        bmesh.ops.translate(b, vec=(foot.x, foot.y, (foot.z + top) / 2), verts=made)

    # How far along it gets before its rail meets the ceiling: 1 is all the way.
    meets_above = bool(r.get('meets_above'))
    reach = 1.0 if (meets_above or c.z + height <= ceiling) else max(0.0, (ceiling - a.z - height) / (c.z - a.z))
    shared_a = any((a - p).length < 0.01 for p in posts)
    shared_c = any((c - p).length < 0.01 for p in posts)
    for end, at, shared in ((a, 0.0, shared_a), (c, 1.0, shared_c)):
        if at <= reach and not shared and not (meets_above and at == 1.0):
            upright(end, end.z + height + 0.04, post)
            bmesh.ops.create_uvsphere(b, u_segments=10, v_segments=6, radius=post * 0.6,
                                      matrix=Matrix.Translation(end + Vector((0, 0, height + 0.04 + post * 0.4))))
            posts.append(end.copy())
    steps = max(1, round((c - a).length / gap))
    for i in range(1, steps):
        at_i = i / steps
        # Balusters past the point where the rail is cut off at the ceiling still run up to the ceiling
        # (docs/room-spec.md): the basement banister guards its whole open side that way.
        foot = a.lerp(c, at_i)
        top = (foot.z + height - rail / 2) if meets_above else min(foot.z + height - rail / 2, ceiling)
        if top - foot.z > 0.25:   # on a flight the foot is inside the steps, a riser down. Less than this never shows
            upright(foot, top, bar)
    along_dir = (c - a).normalized() if (c - a).length > 1e-6 else Vector((1, 0, 0))
    ra = a + along_dir * (post / 2 + 0.001) if shared_a else a
    rc = a.lerp(c, reach) - (along_dir * (post / 2 + 0.001) if (shared_c and reach >= 1.0) else Vector((0, 0, 0)))
    run = rc - ra
    if run.length > 0.01:
        middle = ra + run / 2 + Vector((0, 0, height - rail / 2))
        bmesh.ops.create_cube(b, size=1.0, matrix=Matrix.Translation(middle) @ run.to_track_quat('Y', 'Z').to_matrix().to_4x4()
                              @ Matrix.Diagonal((rail, run.length, rail, 1.0)))
    bmesh.ops.recalc_face_normals(b, faces=b.faces)
    me = bpy.data.meshes.new(r['name'])
    b.to_mesh(me)
    b.free()
    me.materials.append(material)
    return me


def build_fitted(scene, spec: dict, report: dict) -> None:
    """Plain boxes ("boxes"), cupboards with doors ("cupboards") and banisters ("railings"). A cupboard
    is a carcass, a recessed kick board if it stands on the floor, and doors across its "face" side, with
    drawers above them or drawers alone. Each door has its origin on its hinge edge so the app can swing it.
    Doors pair up: hinges outside, knobs where they meet. A "closet" is a cupboard with a room's door on it:
    no kick board, and its knob at hand height. A door turns about the outer corner of its hinge edge, so
    it never leaves its own width of the face while it opens to a right angle: it can't turn into the
    carcass or into the door beside it. "filler" leaves plain face at the ends, "hinges" says which end
    each door hangs from, "swing" how far they open. A hollow cupboard has a stile behind each gap
    between two doors, so nothing shows between them. A closet with one door is a hole in a wall: its door
    laps over the hole's edge and the carcass has the wall's paint there, so no dark crack runs beside it."""
    M = {k: flat_material('fitted ' + k, v) for k, v in spec['colours'].items()}

    def note(name, lo, hi, tag):
        lo, hi = Vector(lo), Vector(hi)
        report['props'][name] = {'tag': tag, 'size': [round(v, 3) for v in hi - lo],
                                 'at': [round(v, 3) for v in ((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z)], 'parts': 1, 'faces': 6}

    batches = {}
    for b in spec.get('boxes', []):
        lo, hi = Vector(b['box'][0]), Vector(b['box'][1])
        if 'batch' in b:
            batches.setdefault(b['batch'], []).append(b)
            note(b['name'], lo, hi, 'fixed')
            continue
        foot = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))   # its own origin, so a "grabbable" box turns about itself
        if 'verges' in b:
            me = driveway_surface(b, lo - foot, hi - foot, M)
            link(scene, b['name'], me, foot, kind='wall', tag='fixed', solid=True, surface=b['surface'])
            note(b['name'], lo, hi, 'fixed')
            continue
        if 'slope' in b:
            me, ramp = wedge_mesh(b['name'], lo - foot, hi - foot, b['slope'], M[b['colour']], max(0, foot.z))
            link(scene, b['name'], me, foot, kind='trim', tag='fixed', solid=True, ramp=ramp, surface=b.get('surface', 'wood'))
            note(b['name'], b['box'][0], b['box'][1], 'fixed')
            continue
        if 'plan' in b:   # a wall with corners in it: its exact shape is what hands and the body meet, not one box round it
            me = plan_mesh(b['name'], [(x - foot.x, y - foot.y) for x, y in b['plan']], 0, hi.z - lo.z, M[b['colour']])
        else:
            me = box_mesh(b['name'], lo - foot, hi - foot, M[b['colour']])
        # A lid in the gap between the ceiling and the next floor is seen
        # from below. Even a recessed top can bleed through the floor in ink.
        if lo.z > spec['ceiling'] and any(b is stair_lid(spec, s) for s in spec.get('stairs', [])):
            floor_seams(me, lambda a, b: max(a.z, b.z) > 0)
        if 'dots' in b:
            add_dots(me, b['name'], lo - foot, hi - foot, b['dots'])
        ob = link(scene, b['name'], me, foot,
                  kind='wall' if b.get('wall') else 'prop', tag=b.get('tag', 'fixed'), solid=True, closed='plan' not in b)
        for key in ('material', 'surface', 'mass', 'climb', 'decoration', 'swattable', 'behaviour'):
            if key in b:
                ob[key] = b[key]
        note(b['name'], b['box'][0], b['box'][1], b.get('tag', 'fixed'))

    for bname, boxes in batches.items():
        materials = list(dict.fromkeys(M[box['colour']] for box in boxes))
        batch_bm = bmesh.new()
        for box in boxes:
            material = M[box['colour']]
            piece = box_mesh(box['name'], *box['box'], material)
            start = len(batch_bm.faces)
            batch_bm.from_mesh(piece)
            batch_bm.faces.ensure_lookup_table()
            for face in batch_bm.faces[start:]:
                face.material_index = materials.index(material)
            bpy.data.meshes.remove(piece)
        first = boxes[0]
        link(scene, bname, yard_meshes.mesh(bname, batch_bm, materials),
             kind='wall' if first.get('wall') else 'trim',
             decoration=first.get('decoration', False),
             surface=first.get('surface', 'wood'),
             batched=True,
             tag='fixed')

    for plant in spec.get('plantings', []):
        yard_meshes.build_planting(scene, plant, M, link)
    for hammock in spec.get('hammocks', []):
        yard_meshes.build_hammock(scene, hammock, M, link)

    faces = {'south': (Vector((1, 0, 0)), Vector((0, -1, 0))), 'north': (Vector((1, 0, 0)), Vector((0, 1, 0))),
             'west': (Vector((0, 1, 0)), Vector((-1, 0, 0))), 'east': (Vector((0, 1, 0)), Vector((1, 0, 0)))}
    fitted = M
    for c in spec.get('cupboards', []):
        # A cupboard can be painted in other colours of the room's than the rest: a desk beside a closet.
        M = {**fitted, **{k: fitted[v] for k, v in c.get('colours', {}).items()}}
        lo, hi = Vector(c['box'][0]), Vector(c['box'][1])
        along, out = faces[c['face']]
        closet = c.get('closet', False)
        kick = 0.10 if lo.z < 0.05 and not closet else 0.0
        carcass = link(scene, c['name'], box_mesh(c['name'], lo + Vector((0, 0, kick)), hi, M['cabinet']), kind='prop', tag='fixed', solid=True, closed=True)
        note(c['name'], lo, hi, 'fixed')
        positive = out.x + out.y > 0
        front = (hi if positive else lo).dot(out) * out
        a0, a1 = lo.dot(along), hi.dot(along)
        c0, c1 = a0, a1                      # the carcass's own ends; a0, a1 become the ends of its doors
        fill = c.get('filler', [0, 0])       # plain face left at each end: a fitter's filler strip by a corner or a fridge
        a0, a1 = a0 + fill[0], a1 - fill[1]
        if kick:
            k0 = front - out * 0.05 + along * c0
            k1 = (lo if positive else hi).dot(out) * out + along * c1 + Vector((0, 0, kick))
            link(scene, c['name'] + ' kick', box_mesh('kick', *bounds([k0, k1]), M['kick']), kind='trim', tag='fixed', solid=True)
        rows = c.get('drawers', 0)
        n = c.get('doors', 0)
        z_top = hi.z - 0.025
        row = DRAWER_ROW if n else (z_top - lo.z - kick - 0.025) / max(rows, 1)   # alone, drawers fill the face
        depth = min(abs((hi - lo).dot(out)) - 0.04, DRAWER_DEEP)
        spans = drawer_spans(c.get('drawer_widths', [[1]] * rows), a0, a1)
        for number, (r, d0, d1) in enumerate(spans, 1):   # top down, then low to high along each row
            z0, z1 = z_top - (r + 1) * row + 0.006, z_top - r * row - 0.006
            # A single drawer can keep the model's front, including both pulls.
            # Measure the tray and its opening from that front before cutting the bay.
            panel = None
            if 'drawer_front' in c:
                panel = scene.objects[c['drawer_front']]
                offset = panel.parent.location + panel.location
                corners = [offset + v.co for v in panel.data.vertices]
                d0, d1 = min(v.dot(along) for v in corners), max(v.dot(along) for v in corners)
                z0, z1 = min(v.z for v in corners), max(v.z for v in corners)
                if not (c0 < d0 < d1 < c1 and lo.z < z0 < z1 < hi.z and
                        abs(min(v.dot(out) for v in corners) - front.dot(out)) < 0.002):
                    fail('drawer front "%s" must fit against the face of "%s"' % (panel.name, c['name']))
                carcass['closed'] = False
            build_drawer(scene, '%s drawer %d' % (c['name'], number), M, front, along, out,
                         d0, d1, z0, z1, depth, c.get('drawer_knobs', False), c.get('drawer_bars', False), panel)
            # Its bay is a real hollow in the carcass, so what lies at the back of an open drawer is seen
            # under the one above, not poking through a flat face. The drawer's front, a little bigger, covers it.
            bay = bounds([front + along * (d0 + 0.01) - out * (depth + 0.01) + Vector((0, 0, z0 + 0.008)),
                          front + along * (d1 - 0.01) + out * 0.001 + Vector((0, 0, z1 - 0.008))])
            cut(carcass, bpy.data.objects.new('bay', box_mesh('bay', *bay, M['cabinet'])))
            if 'surround' in c:
                # Carry the old face's palette swatch onto the rim of the real opening.
                trim = scene.objects[c['surround']]
                sample = trim.data.uv_layers.active.data[0].uv.copy()
                if any((corner.uv - sample).length > 0.002 for corner in trim.data.uv_layers.active.data):
                    fail('drawer surround "%s" must use one palette colour' % trim.name)
                me = carcass.data
                me.materials.append(trim.data.materials[trim.data.polygons[0].material_index])
                uv = me.uv_layers.new().data
                for face in me.polygons:
                    if face.normal.dot(out) > 0.99 and abs((face.center - front).dot(out)) < 0.0001:
                        face.material_index = len(me.materials) - 1
                        for corner in face.loop_indices:
                            uv[corner].uv = sample
                bpy.data.objects.remove(trim, do_unlink=True)
        if 'shelves' in c and n > 0:
            # Hollow out the cupboard behind its doors and fit interior shelves, so hands reach inside onto them.
            z0_open, z1_open = lo.z + kick + 0.025, z_top - rows * row
            bay_depth = max(abs((hi - lo).dot(out)) - 0.022, 0.05)
            bay = bounds([front + along * (a0 + 0.02) - out * bay_depth + Vector((0, 0, z0_open + 0.002)),
                          front + along * (a1 - 0.02) + out * 0.002 + Vector((0, 0, z1_open - 0.002))])
            cut(carcass, bpy.data.objects.new('cupboard_bay', box_mesh('cupboard_bay', *bay, M['cabinet'])))
            carcass['closed'] = False
            shelves = c['shelves']
            for s in range(shelves):
                sz = z0_open + (z1_open - z0_open) * (s + 1) / (shelves + 1)
                s_bounds = bounds([front + along * (a0 + 0.021) - out * (bay_depth - 0.001) + Vector((0, 0, sz - 0.008)),
                                   front + along * (a1 - 0.021) - out * 0.012 + Vector((0, 0, sz + 0.008))])
                join(carcass.data, box_mesh('shelf', *s_bounds, M['cabinet']))
            for i in range(1, n):   # a stile behind each gap between two doors: the inside doesn't show between them
                mid = a0 + i * (a1 - a0) / n
                stile = bounds([front + along * (mid - 0.02) - out * 0.02 + Vector((0, 0, z0_open)),
                                front + along * (mid + 0.02) + Vector((0, 0, z1_open))])
                join(carcass.data, box_mesh('stile', *stile, M['cabinet']))
        alone = closet and n == 1 and not rows
        if alone:
            carcass.data.materials.append(M['wall'])
            for face in carcass.data.polygons:
                if face.normal.dot(out) > 0.99 and abs((face.center - front).dot(out)) < 0.0001:
                    face.material_index = len(carcass.data.materials) - 1
        for i in range(n):
            w = (a1 - a0) / n
            d0, d1 = a0 + i * w + 0.012, a0 + (i + 1) * w - 0.012
            z0, z1 = lo.z + kick + 0.025, z_top - rows * row
            if alone:
                # Where the hole runs into the corner of the room there is no wall to lap over, and the door swings past a skirting.
                reach, clear = Vector(spec['size']).to_3d().dot(along), spec['skirting']['depth'] + LEAF_GAP
                d0 = a0 - CLOSET_LAP if a0 > 0.01 else a0 + clear
                d1 = a1 + CLOSET_LAP if a1 < reach - 0.01 else a1 - clear
                z0, z1 = lo.z + FLOOR_GAP, hi.z + CLOSET_LAP
            hinge_low = i % 2 == 0 or (i == n - 1 and n % 2 == 1)
            if 'hinges' in c:   # the spec says which end each door hangs from
                hinge_low = c['hinges'][i] == 'low'
            hinge = d0 if hinge_low else d1
            knob = d1 - 0.05 if hinge_low else d0 + 0.05
            kz = lo.z + 1.0 if closet else z1 - 0.10 if kick else z0 + 0.10
            door = (bounds([front + along * d0 + Vector((0, 0, z0)), front + along * d1 + out * 0.018 + Vector((0, 0, z1))]), 0)
            handle = (bounds([front + along * (knob - 0.015) + out * 0.018 + Vector((0, 0, kz - 0.015)),
                              front + along * (knob + 0.015) + out * 0.04 + Vector((0, 0, kz + 0.015))]), 1)
            b = bmesh.new()
            for (p0, p1), material_index in (door, handle):
                made = bmesh.ops.create_cube(b, size=1.0)['verts']
                bmesh.ops.scale(b, vec=p1 - p0, verts=made)
                bmesh.ops.translate(b, vec=(p0 + p1) / 2, verts=made)
                for f in {f for v in made for f in v.link_faces}:
                    f.material_index = material_index
            hinge_point = front + along * hinge + out * 0.018 + Vector((0, 0, z0))   # the outer corner of its hinge edge
            bmesh.ops.translate(b, vec=-hinge_point, verts=b.verts)
            me = bpy.data.meshes.new('door')
            b.to_mesh(me)
            b.free()
            me.materials.append(M['door'])
            me.materials.append(M['knob'])
            # It swings about its hinge edge, outward. Seen from above, a door that lies along `away` from
            # its hinge opens counter-clockwise when `out` is to its left; otherwise the line points down.
            away = along if hinge_low else -along
            up = 1.0 if away.cross(out).z > 0 else -1.0
            link(scene, '%s door %d' % (c['name'], i + 1), me, hinge_point, kind='part', tag='moves', solid=True,
                 hinge=[0.0, 0.0, 0.0, 0.0, 0.0, up], swing=[0, c.get('swing', 110)])

    M = fitted
    placed_posts = []
    for r in spec.get('railings', []):   # solid to the body like a wall, or leaning on one drops you down the stairwell
        me = railing_mesh(r, spec['ceiling'], M['railing'], placed_posts)
        link(scene, r['name'], me, kind='wall', tag='fixed', solid=True)
        note(r['name'], *bounds([v.co for v in me.vertices]), 'fixed')


def drawer_spans(rows: list, start: float, end: float):
    """One span per real drawer, including its hollow. Keep a stile between neighbours."""
    for r, weights in enumerate(rows):
        total = sum(weights)
        used = 0
        left = start
        for weight in weights:
            used += weight
            right = end if used == total else start + (end - start) * used / total
            yield r, left + 0.012, right - 0.012
            left = right


def build_drawer(scene, name: str, M: dict, front: Vector, along: Vector, out: Vector,
                 d0: float, d1: float, z0: float, z1: float, depth: float, knobs: bool, bars: bool, panel=None) -> None:
    """One drawer of a cupboard: a front with a pull on it, and an open box behind the front that slides
    out of the carcass along `out`. `front` is on the carcass's face; d0, d1 are along it, z0, z1 up."""
    def at(a, o, z):   # along the face, out from it, up
        return front + along * a + out * o + Vector((0, 0, z))
    mid, middle = (d0 + d1) / 2, (z0 + z1) / 2
    pull = min(0.05, (d1 - d0) / 4)
    t = DRAWER_WALL
    s0, s1 = d0 + 0.02, d1 - 0.02           # its box's sides, just inside the carcass's
    b0, b1 = z0 + 0.015, z1 - 0.025         # its bottom, and the tops of its sides
    pieces = [((d0, 0, z0), (d1, 0.018, z1), 0),                                       # the front
              ((s0, -depth, b0), (s0 + t, 0, b1), 2), ((s1 - t, -depth, b0), (s1, 0, b1), 2),   # its sides
              ((s0 + t, -depth + t, b0), (s1 - t, 0, b0 + t), 2),                     # its bottom
              ((s0 + t, -depth, b0), (s1 - t, -depth + t, b1), 2)]                    # its back
    origin = at(mid, 0, middle)
    b = bmesh.new()
    if panel:
        pieces.pop(0)   # only the tray is new
    elif knobs:
        # A wide drawer has two handholds on the same moving front. The balls
        # overlap the face by 3 mm and count as individual solids in slide_extras.
        spacing = (d1 - d0) / 4
        for where in ([mid - spacing, mid + spacing] if d1 - d0 > 0.59 else [mid]):
            centre = at(where, 0.037, middle) - origin
            made = bmesh.ops.create_uvsphere(b, u_segments=12, v_segments=6, radius=0.022,
                                            matrix=Matrix.Translation(centre))['verts']
            for f in {f for v in made for f in v.link_faces}:
                f.material_index = 1
    elif bars:
        # Three separate solids leave room for fingers behind a metal pull.
        reach = min(.076, (d1 - d0) * .4)
        for side in (mid - reach, mid + reach - .016):
            pieces.append(((side, .018, middle - .009), (side + .016, .05, middle + .009), 1))
        pieces.append(((mid - reach, .05, middle - .009), (mid + reach, .066, middle + .009), 1))
    else:
        pieces.insert(1, ((mid - pull, 0.018, middle - 0.01), (mid + pull, 0.04, middle + 0.01), 1))
    for p0, p1, material_index in pieces:
        lo, hi = bounds([at(*p0) - origin, at(*p1) - origin])
        made = bmesh.ops.create_cube(b, size=1.0)['verts']
        bmesh.ops.scale(b, vec=hi - lo, verts=made)
        bmesh.ops.translate(b, vec=(lo + hi) / 2, verts=made)
        for f in {f for v in made for f in v.link_faces}:
            f.material_index = material_index
    me = bpy.data.meshes.new(name)
    b.to_mesh(me)
    b.free()
    for key in ('door', 'knob', 'cabinet'):
        me.materials.append(M[key])
    if panel:
        original = panel.data
        original.transform(Matrix.Translation(panel.parent.location + panel.location - origin))
        bpy.data.objects.remove(panel, do_unlink=True)
        join(original, me)
        me = original
    ob = link(scene, name, me, origin, kind='part', tag='moves', solid=True)
    slide_extras(ob, {'axis': list(out), 'max': round(DRAWER_OUT * depth, 3), 'inside': depth})


def merge_coplanar_walls(scene) -> None:
    """Fuse abutting/overlapping static architectural wall segments (shell walls and `colour: "wall"`, `wall: true`
    boxes such as upper-floor window overhangs, garage fronts, side facades, and closet headers) into seamless
    manifold shells and dissolve coplanar faces, so neither Freestyle clay shots nor VR ink outlines draw fake
    vertical/horizontal butt-joint lines cutting through windows or flat walls."""
    bpy.context.view_layer.update()
    candidates = []
    boxes = []
    for ob in list(scene.objects):
        if ob.type != 'MESH' or ob.parent is not None or ob.children or not ob.data.polygons:
            continue
        if ob.get('kind') != 'wall' or ob.get('tag', 'fixed') != 'fixed':
            continue
        if ob.get('batched') or ob.get('climb') or ob.get('decoration') or ob.get('silhouette'):
            continue
        if 'behaviour' in ob or 'ramp' in ob or ob.name.endswith(' well'):
            continue
        mats = [m for m in ob.data.materials if m is not None]
        if len(mats) != 1 or mats[0].name not in ('shell wall', 'fitted wall'):
            continue
        lo, hi = bounds([ob.matrix_world @ v.co for v in ob.data.vertices])
        candidates.append(ob)
        boxes.append((lo, hi))

    if len(candidates) < 2:
        return

    def shares_wall_seam(ia: int, ib: int) -> bool:
        lo_a, hi_a = boxes[ia]
        lo_b, hi_b = boxes[ib]
        overlaps = [min(hi_a[i], hi_b[i]) - max(lo_a[i], lo_b[i]) for i in range(3)]
        if any(ov < -0.0015 for ov in overlaps):
            return False
        # Require real 2D face contact or 3D overlap (at least 2 axes overlapping by > 5 mm), never just a 1D corner kiss:
        return sum(1 for ov in overlaps if ov > 0.005) >= 2

    # Compute all connected components by integer index before modifying any Blender object:
    shell_indices = [i for i, ob in enumerate(candidates) if ob.name.startswith('wall ')]
    visited = set(shell_indices)
    components = []
    # First, attach fitted wall boxes to each outer shell wall without bridging two shell walls together:
    for s_idx in shell_indices:
        comp_idx = [s_idx]
        stack = [s_idx]
        while stack:
            cur = stack.pop()
            for other in range(len(candidates)):
                if other not in visited and shares_wall_seam(cur, other):
                    # Only merge fitted wall boxes that are coplanar/parallel with this shell wall (same thin axis):
                    s_span = boxes[s_idx][1] - boxes[s_idx][0]
                    o_span = boxes[other][1] - boxes[other][0]
                    s_thin = 0 if s_span.x < s_span.y else 1
                    if o_span[s_thin] <= max(s_span[s_thin] * 2.5, 0.36):
                        visited.add(other)
                        comp_idx.append(other)
                        stack.append(other)
        if len(comp_idx) >= 2:
            components.append([candidates[i] for i in comp_idx])
    # Any remaining connected components among interior fitted wall boxes alone:
    for start in range(len(candidates)):
        if start in visited:
            continue
        comp_idx = []
        stack = [start]
        visited.add(start)
        while stack:
            cur = stack.pop()
            comp_idx.append(cur)
            for other in range(len(candidates)):
                if other not in visited and shares_wall_seam(cur, other):
                    visited.add(other)
                    stack.append(other)
        if len(comp_idx) >= 2:
            components.append([candidates[i] for i in comp_idx])

    for comp in components:
        # Keep shell wall names (`wall north`, `wall south`, ...) as the host object so room tests find them.
        comp.sort(key=lambda o: (0 if o.name.startswith('wall ') else 1, o.name))
        host = comp[0]
        others = comp[1:]
        wall_mat = next(m for m in host.data.materials if m is not None)
        host_loc = host.location.copy()
        for o in comp:
            o.data.transform(o.matrix_world)
            o.matrix_world.identity()
            for v in o.data.vertices:
                v.co = Vector((round(v.co.x, 4), round(v.co.y, 4), round(v.co.z, 4)))
            o.data.materials.clear()
            o.data.materials.append(wall_mat)
            for poly in o.data.polygons:
                poly.material_index = 0

        col = bpy.data.collections.new('_wall_union')
        scene.collection.children.link(col)
        for o in others:
            col.objects.link(o)

        mod = host.modifiers.new('wall_union', 'BOOLEAN')
        mod.operation = 'UNION'
        mod.solver = 'EXACT'
        mod.operand_type = 'COLLECTION'
        mod.collection = col
        mod.use_self = True
        bpy.context.view_layer.objects.active = host
        bpy.ops.object.modifier_apply(modifier=mod.name)

        for o in others:
            me_o = o.data
            bpy.data.objects.remove(o, do_unlink=True)
            if me_o.users == 0:
                bpy.data.meshes.remove(me_o)
        scene.collection.children.unlink(col)
        bpy.data.collections.remove(col)

        bm = bmesh.new()
        bm.from_mesh(host.data)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if host_loc.length_squared > 1e-12:
            bmesh.ops.translate(bm, vec=-host_loc, verts=bm.verts)
            host.location = host_loc
        for f in bm.faces:
            f.material_index = 0
            f.smooth = False
        host.data.materials.clear()
        host.data.materials.append(wall_mat)
        bm.to_mesh(host.data)
        bm.free()
        host['closed'] = False
        print('WALL UNION', host.name, 'merged', len(others), 'coplanar/touching wall blocks')


# ---------- solid things ----------

def find_overlaps(scene, report: dict) -> None:
    """Two solid things can't be in the same place. Every loose thing (a grabbable prop or box) is tried
    against everything else in the room: where it lies, and, if it lies in a drawer, where the drawer
    carries it when pulled right out. Touching is fine, and so is sinking in by SKIN: a thing that a
    nudge of SKIN in some direction frees isn't through the other. tools/check.py fails
    the build on anything found here, so a thing can't be placed through another, by hand or by typing.
    ponytail: surfaces only. A thing wholly inside a solid block isn't caught; test for that if it ever happens."""
    def tree(ob, shift=Vector((0, 0, 0))) -> BVHTree:
        return BVHTree.FromPolygons([ob.matrix_world @ v.co + shift for v in ob.data.vertices], [list(p.vertices) for p in ob.data.polygons])

    nudges = [Vector(d) * SKIN for d in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1))]

    bpy.context.view_layer.update()   # new objects don't know where they are until this
    solid = [o for o in scene.objects if o.type == 'MESH' and o.data.polygons
             and o.get('kind') in ('wall', 'floor', 'ceiling', 'trim', 'prop', 'part') and not o.get('cloth')
             and o.get('solid', True)]   # a rug isn't solid: chairs stand in it
    trees = {o.name: tree(o) for o in solid}
    report['overlaps'] = []
    for thing in solid:
        if thing.parent is not None or thing.get('tag') != 'grabbable':
            continue
        own = {thing.name} | {c.name for c in thing.children_recursive}
        foot = thing.matrix_world.translation
        ways = [('', Vector((0, 0, 0)), None)]
        for drawer in solid:   # a drawer it lies in carries it along
            if 'slide' in drawer.keys():
                lo, hi = bounds([drawer.matrix_world @ v.co for v in drawer.data.vertices])
                if all(lo[i] <= foot[i] <= hi[i] for i in range(3)):
                    ways.append((' with the %s pulled out' % drawer.name, Vector(drawer['slide'][:3]) * drawer['slide'][3], drawer.name))
        for when, shift, carrier in ways:
            mine = tree(thing, shift)
            for other in solid:
                if other.name in own or other.name == carrier or (carrier and other.parent and other.parent.name == carrier):
                    continue
                if carrier and other.get('tag') == 'grabbable':   # ponytail: two things in one drawer are tried shut only
                    continue
                # Through it only if no nudge of SKIN, any way, frees it: a thing resting on a shelf is freed by lifting it.
                if mine.overlap(trees[other.name]) and all(tree(thing, shift + n).overlap(trees[other.name]) for n in nudges):
                    report['overlaps'].append('%s passes through %s%s' % (thing.name, other.name, when))
                    print('WARNING', report['overlaps'][-1])


# ---------- output ----------

def round_arches(scene, spec: dict) -> None:
    """Light the round top of every arch as one curve: the wall's cut and the boards of a door's frame bend in flat strips,
    and each strip took a shade of its own. Their corners get the true normal of the curve. The shape stays as it
    is, so do the ink lines and what a hand meets, and every other face keeps its sharp edges."""
    offset = Vector((list(spec.get('offset', [0, 0])) + [0])[:3])
    walls, arches = wall_frames(spec), []
    for op in spec['openings']:
        if op['type'] == 'arch':
            w, r = walls[op['wall']], op['width'] / 2
            arches.append((offset + w['o'] + w['a'] * (op['from'] + r) + Vector((0, 0, op.get('sill', 0.0) + op['height'] - r)), w['out'], r))
    for ob in scene.objects if arches else []:
        if ob.type != 'MESH' or not (ob.get('kind') in ('wall', 'trim') or 'portal_key' in ob):
            continue
        me, place = ob.data, ob.matrix_world
        turned = place.to_3x3()
        own = {}   # corner -> its normal
        for f in me.polygons:
            normal = (turned @ f.normal).normalized()
            for middle, out, r in arches:
                spokes = [place @ me.vertices[i].co - middle for i in f.vertices]
                if abs(normal.dot(out)) > 1e-3 or min(s.z for s in spokes) < -1e-4 or not all(-0.1 < s.dot(out) < 0.4 for s in spokes):
                    continue
                spokes = [s - out * s.dot(out) for s in spokes]   # from the arch's middle line to each corner
                reach = [s.length for s in spokes]
                if max(reach) - min(reach) > 1e-3 or abs(reach[0] - r) > CASING + 0.01:
                    continue
                way = 1 if normal.dot(spokes[0]) > 0 else -1
                f.use_smooth = True
                for corner, spoke in zip(f.loop_indices, spokes):
                    own[corner] = (turned.inverted() @ (spoke * way)).normalized()
        if own:
            me.normals_split_custom_set([own.get(i, (0, 0, 0)) for i in range(len(me.loops))])   # nothing: the face's own


def export(scene, spec: dict, out: str, report: dict) -> None:
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, 'room.blend'))
    round_arches(scene, spec)   # after the save: the ink's hull is made from room.blend, and stays as it is
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, 'room.glb'), export_format='GLB', export_apply=True,
                              export_yup=True, export_cameras=False, export_lights=False, export_extras=True,
                              use_active_scene=True)   # only the room, not the game house it was cut from
    with open(os.path.join(out, 'report.json'), 'w', encoding='utf-8') as f:
        json.dump(report, f, indent=1)


def render_shots(scene, spec: dict, out: str) -> None:
    """The spec's fixed cameras, for comparing builds. Flat light and ink lines, close to what the app
    draws. Anything textured is drawn in plain clay, so the shots contain no game art. The floor's own
    picture is ours (docs/room-spec.md, "Redrawn textures"), so it stays."""
    for m in bpy.data.materials:
        if m.node_tree and not m.name.startswith('shell ') and any(n.type == 'TEX_IMAGE' for n in m.node_tree.nodes):
            shader = next((n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'), None)
            if shader:
                for name in ('Base Color', 'Alpha'):
                    for l in list(shader.inputs[name].links):
                        m.node_tree.links.remove(l)
                shader.inputs['Base Color'].default_value = (0.55, 0.55, 0.55, 1.0)
    engines = [i.identifier for i in bpy.types.RenderSettings.bl_rna.properties['engine'].enum_items]
    scene.render.engine = 'BLENDER_EEVEE' if 'BLENDER_EEVEE' in engines else 'BLENDER_EEVEE_NEXT'
    world = bpy.data.worlds.new('flat')
    world.use_nodes = True
    next(n for n in world.node_tree.nodes if n.type == 'BACKGROUND').inputs[0].default_value = (1, 1, 1, 1)
    scene.world = world
    scene.render.use_freestyle = True
    scene.render.line_thickness = 1.2
    lines = scene.view_layers[0].freestyle_settings.linesets.new('ink')
    lines.select_silhouette = lines.select_border = lines.select_crease = True
    scene.view_layers[0].freestyle_settings.crease_angle = math.radians(180 - CREASE)
    scene.render.resolution_x, scene.render.resolution_y = 960, 720
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = 'PNG'
    scene.view_settings.view_transform = 'Standard'
    # Blender writes where the .blend is (a local path), the date and the render time into each picture: leave them out.
    scene.render.use_stamp_filename = scene.render.use_stamp_date = scene.render.use_stamp_time = False
    scene.render.use_stamp_render_time = scene.render.use_stamp_memory = scene.render.use_stamp_hostname = False
    os.makedirs(os.path.join(out, 'shots'), exist_ok=True)
    offset = Vector((list(spec.get('offset', [0, 0])) + [0])[:3])   # [x, y], or [x, y, z] for a room on another floor
    for key in dir(scene.render):    # no file path, date or anything else written into the pictures
        if key.startswith('use_stamp'):
            setattr(scene.render, key, False)
    for c in spec['cameras']:
        cam = bpy.data.objects.new(c['name'], bpy.data.cameras.new(c['name']))
        scene.collection.objects.link(cam)
        cam.data.lens = 16
        cam.data.clip_start = 0.05
        eye, look = Vector(c['eye']) + offset, Vector(c['look']) + offset
        cam.location = eye
        cam.rotation_euler = (look - eye).to_track_quat('-Z', 'Y').to_euler()
        scene.camera = cam
        scene.render.filepath = os.path.join(out, 'shots', c['name'] + '.png')
        bpy.ops.render.render(write_still=True)
        bpy.data.objects.remove(cam)


def main() -> None:
    args = sys.argv[sys.argv.index('--') + 1:]
    spec_path, out = map(os.path.abspath, args[:2])
    with open(spec_path, encoding='utf-8') as f:
        spec = json.load(f)
    town_yard = args[2:] == ['--town-yard']
    if town_yard:
        import town
        town.yard_variant(spec)
    with open(os.path.join(ROOT, 'models', 'models.json'), encoding='utf-8') as f:
        models = json.load(f)
    os.makedirs(out, exist_ok=True)

    game = None
    if spec.get('textures') or any('game' in p['source'] for p in spec['props']):
        game = GameParts()   # read before switching to the room scene
    else:
        bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.data.scenes.new('room')
    bpy.context.window.scene = scene
    report = {'room': spec['room'], 'size': spec['size'], 'ceiling': spec['ceiling'], 'props': {}}
    for prop in spec['props']:
        build_prop(scene, prop, game, models, spec, report)
    if game:
        game.bm.free()
        swap_textures(spec, os.path.dirname(spec_path))
    build_shell(scene, spec, report)
    build_doors(scene, spec, report)
    build_fitted(scene, spec, report)
    merge_coplanar_walls(scene)
    find_overlaps(scene, report)

    offset = Vector((list(spec.get('offset', [0, 0])) + [0])[:3])   # [x, y], or [x, y, z] for a room on another floor
    for ob in scene.objects:
        if ob.parent is None:
            ob.location += offset
    # For placing things by hand (tools/pull.py): only what a spec can move is selectable in room.blend, the
    # ceiling is see-through there, and the build notes where it put each thing and which spec it was built from.
    movable = {x['name'] for x in spec['props'] + spec.get('boxes', [])}
    for ob in scene.objects:
        ob.hide_select = ob.name not in movable
        if ob.get('kind') == 'ceiling':
            ob.display_type = 'WIRE'
    report['placed'] = {ob.name: [round(v, 4) for v in ob.location] for ob in scene.objects if ob.parent is None}
    if 'outdoors' not in spec:
        import room_acoustics
        report['acoustics'] = room_acoustics.survey(scene, spec)
    if town_yard:
        with open(os.path.join(out, 'spec.json'), 'w', encoding='utf-8') as saved:
            json.dump(spec, saved)
    else:
        shutil.copy(spec_path, os.path.join(out, 'spec.json'))
    export(scene, spec, out, report)
    render_shots(scene, spec, out)
    import pc_edges
    pc_edges.bake(scene, spec, out)
    print('ROOM', spec['room'], 'built with', len(report['props']), 'props')


main()
