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
    behaviour  the godot/behaviours/<name>.gd script that runs this prop, if any
"""
import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
GAP = 0.02           # floor-standing props stop this far short of a wall they are flush to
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
        for f in {f for p in parts for v in p['verts'] for f in v.link_faces}:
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
    """A separate model from models/, merged into one mesh. Optionally thinned ("keep": ratio of faces)."""
    path = os.path.join(ROOT, 'models', models[source['model']]['file'])
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    g = {'co': [], 'faces': [], 'uvs': [], 'mats': []}
    for o in set(bpy.data.objects) - before:
        if o.type == 'MESH':
            if 'keep' in source:
                o.modifiers.new('thin', 'DECIMATE').ratio = source['keep']
            data = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
            base = len(g['co'])
            g['co'] += [o.matrix_world @ v.co for v in data.vertices]
            for p in data.polygons:
                g['faces'].append([base + i for i in p.vertices])
                g['uvs'] += [Vector((0, 0))] * len(p.vertices)
                g['mats'].append(0)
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
    if 'behaviour' in prop:
        properties['behaviour'] = prop['behaviour']
    for key in ('swings', 'material', 'mass'):
        if key in prop:
            properties[key] = prop[key]
    if 'vessel' in prop:             # the way its mouth faces (godot/lib/vessel.gd)
        properties['vessel'] = prop['vessel'].get('mouth', [0, 0, 1])
    if 'tap' in prop:                # the spout, then each basin's two corners, in the prop's frame (godot/behaviours/tap.gd)
        points = [prop['tap']['spout']] + [corner for box in prop['tap'].get('basins', []) for corner in box]
        properties['tap'] = [c for point in points for c in Vector(point) - origin]
    ob = link(scene, prop['name'], me, origin, **properties)
    report['props'][prop['name']] = {'tag': prop['tag'], 'size': [round(v, 3) for v in size],
                                     'at': [round(v, 3) for v in origin], 'parts': count, 'faces': len(g['faces'])}
    if 'grow' in prop:
        grow(me, origin, prop)
    for piece in prop.get('split', []):
        split_off(scene, ob, piece, prop)
    for piece in prop.get('add', []):
        link_part(scene, ob, piece, prop, shape_mesh(piece, origin))
    print('PROP', prop['name'], 'parts', count, 'size', [round(v, 2) for v in size], 'at', [round(v, 2) for v in origin])


def grow(me, origin: Vector, prop: dict) -> None:
    """Make one piece of a prop bigger in place: every corner inside "box" (room metres, as placed)
    moves away from the point "about" by the factor "by"."""
    g = prop['grow']
    about, moved = Vector(g['about']), 0
    for v in me.vertices:
        p = origin + v.co
        if inside(p, g['box']):
            v.co = about + (p - about) * g['by'] - origin
            moved += 1
    if not moved:
        fail('prop "%s": grow box holds no corners' % prop['name'])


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
    link_part(scene, ob, piece, prop, part)


def shape_mesh(piece: dict, origin: Vector) -> bpy.types.Mesh:
    """New geometry for a part a spec adds to a prop, filling "box" (room metres, as placed): a "box",
    a "ball", or a "round": a short cylinder whose flat face looks along "axis". A round can carry a
    "mark", a stripe from its middle to its rim, so you can see a dial turn."""
    lo, hi = Vector(piece['box'][0]) - origin, Vector(piece['box'][1]) - origin
    b = bmesh.new()
    if piece['shape'] == 'box':
        bmesh.ops.create_cube(b, size=1.0)
    elif piece['shape'] == 'ball':
        bmesh.ops.create_uvsphere(b, u_segments=16, v_segments=8, radius=0.5)
    else:
        bmesh.ops.create_cone(b, cap_ends=True, segments=20, radius1=0.5, radius2=0.5, depth=1.0)
        if 'mark' in piece:
            stripe = bmesh.ops.create_cube(b, size=1.0, matrix=Matrix.Translation((0, 0.24, 0.5)) @ Matrix.Diagonal((0.14, 0.46, 0.06, 1)))['verts']
            for f in {f for v in stripe for f in v.link_faces}:
                f.material_index = 1
        turn = Vector((0, 0, 1)).rotation_difference(Vector(piece['axis']).normalized()).to_matrix()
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


def link_part(scene, ob, piece: dict, prop: dict, part) -> None:
    """Hang a part's mesh (in the prop's frame) under its prop, with what the spec says it is."""
    origin = ob.location
    lo, hi = bounds([v.co for v in part.vertices])
    centre = (lo + hi) / 2           # the part's own origin is its middle: the axis a knob turns on
    part.transform(Matrix.Translation(-centre))
    if piece.get('project'):         # lay a picture flat across it, seen from the east: north is right, up is up
        size = hi - lo
        for loop, d in zip(part.loops, part.uv_layers.active.data):
            c = part.vertices[loop.vertex_index].co
            d.uv = (c.y / size.y + 0.5, c.z / size.z + 0.5)
    if 'colour' in piece and 'shape' not in piece:
        part.materials.clear()
        part.materials.append(flat_material('part ' + piece['name'], piece['colour']))
        for p in part.polygons:
            p.material_index = 0
    moves = piece['name'].startswith('moving ')
    tag = 'grabbable' if piece.get('loose') else 'moves' if moves else prop['tag']   # loose: a thing of its own you can carry off
    child = link(scene, piece['name'], part, centre, kind='part', tag=tag, solid=True)
    child.parent = ob
    for key in ('swings', 'cloth', 'material', 'mass', 'on', 'span'):  # godot/lib/interact/swinging.gd, cloth.gd and matter.gd
        if key in piece:
            child[key] = piece[key]
    if 'rail' in piece:              # the bar a rag is folded over, in the part's own frame (godot/lib/interact/cloth.gd)
        child['rail'] = [c for p in piece['rail'] for c in Vector(p) - origin - centre]
    if 'pivot' in piece:             # the point it swings about, in the part's own frame
        child['pivot'] = list(Vector(piece['pivot']) - origin - centre)
    if 'knob' in piece:              # the axis it turns about, and the degrees between positions (godot/lib/interact/knob.gd)
        child['knob'] = [*piece['knob']['axis'], piece['knob'].get('detent', 30), *piece['knob'].get('turns', [])]
    if 'vessel' in piece:            # it holds water: the way its mouth faces (godot/lib/vessel.gd)
        child['vessel'] = piece['vessel'].get('mouth', [0, 0, 1])
    if 'button' in piece:            # the way it is pushed in, and how far (godot/lib/interact/push_button.gd)
        child['button'] = [*piece['button']['push'], piece['button'].get('travel', 0.012)]
    if 'hinge' in piece:             # the line it swings about, in the part's own frame (see godot/lib/interact/hinge.gd)
        h = piece['hinge']
        child['hinge'] = [c for p in h['line'] for c in Vector(p) - origin - centre]
        child['swing'] = [h.get('min', 0), h['max']]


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

def build_shell(scene, spec: dict, report: dict) -> None:
    width, depth = spec['size']
    height, thick = spec['ceiling'], spec['wall_thickness']
    M = {k: flat_material('shell ' + k, v) for k, v in spec['colours'].items()}
    # Each wall's frame: "o" its start corner, "a" along it, "out" away from the room.
    walls = {
        'south': {'o': Vector((0, 0, 0)), 'a': Vector((1, 0, 0)), 'out': Vector((0, -1, 0)), 'len': width},
        'north': {'o': Vector((0, depth, 0)), 'a': Vector((1, 0, 0)), 'out': Vector((0, 1, 0)), 'len': width},
        'west': {'o': Vector((0, 0, 0)), 'a': Vector((0, 1, 0)), 'out': Vector((-1, 0, 0)), 'len': depth},
        'east': {'o': Vector((width, 0, 0)), 'a': Vector((0, 1, 0)), 'out': Vector((1, 0, 0)), 'len': depth},
    }

    def on_wall(name, wall, a0, a1, z0, z1, d0, d1, material, kind=None):
        """A box on a wall: a0..a1 along it, z0..z1 up, d0..d1 outwards (negative = into the room).
        With a kind it is added to the room; without, it is a cutter, returned unlinked."""
        w = walls[wall]
        corners = [w['o'] + w['a'] * a + w['out'] * d + Vector((0, 0, z)) for a in (a0, a1) for d in (d0, d1) for z in (z0, z1)]
        me = box_mesh(name, *bounds(corners), material)
        return link(scene, name, me, kind=kind) if kind else bpy.data.objects.new(name, me)

    floor_mesh(scene, spec, M)
    wells = [s['box'] for s in spec.get('stairs', [])]   # a flight goes up through a hole in the ceiling
    ceiling, _ = flat('ceiling', cuts(width, wells, 0), cuts(depth, wells, 1), height, wells, up=False)
    ceiling.materials.append(M['ceiling'])
    link(scene, 'ceiling', ceiling, kind='ceiling')
    for s in spec.get('stairs', []):
        build_stairs(scene, s, height, M)

    for wall, w in walls.items():
        cover_corners = thick if wall in ('south', 'north') else 0.0   # south and north walls cover the outside corners
        ob = on_wall('wall ' + wall, wall, -cover_corners, w['len'] + cover_corners, 0, height, 0, thick, M['wall'], 'wall')
        no_skirting = []
        for op in (o for o in spec['openings'] if o['wall'] == wall):
            a0, a1 = op['from'], op['from'] + op['width']
            if op['type'] == 'window':
                cutters = [on_wall('cut', wall, a0, a1, op['sill'], op['sill'] + op['height'], -0.05, thick + 0.05, M['wall'])]
                on_wall('sky ' + op['name'], wall, a0 - 0.8, a1 + 0.8, op['sill'] - 0.8, op['sill'] + op['height'] + 0.8,
                        thick + 0.3, thick + 0.31, M['sky'], 'sky')
            else:   # an arch (straight sides, half-round top) or a square opening (flat top, any width)
                r = op['width'] / 2 if op['type'] == 'arch' else 0.0
                spring = op['height'] - r
                cutters = [on_wall('cut', wall, a0, a1, -0.05, spring, -0.05, thick + 0.05, M['wall'])]
                if r:
                    cutters.append(arch_top(w, wall, a0 + r, spring, r, thick))
                no_skirting.append((a0, a1))
                if op.get('open'):       # the floor runs on through the wall's thickness, to meet the next room's
                    on_wall('threshold ' + op['name'], wall, a0, a1, -0.02, 0.0, 0.0, thick, M['floor'], 'floor')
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
    else:
        me, _ = flat('floor', cuts(width, holes, 0), cuts(depth, holes, 1), 0, holes)
        me.materials.append(M['floor'])
    link(scene, 'floor', me, kind='floor')


def build_stairs(scene, s: dict, ceiling: float, M: dict) -> None:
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
    link(scene, s['name'], me, kind='trim', tag='fixed', solid=True, ramp=ramp)

    if rise > ceiling:   # the hole in the ceiling is lined, up to the floor above
        b = bmesh.new()
        ring = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
        low = [b.verts.new((x, y, ceiling)) for x, y in ring]
        high = [b.verts.new((x, y, rise)) for x, y in ring]
        for i in range(4):
            b.faces.new([low[i], high[i], high[i - 3], low[i - 3]])   # facing into the hole
        me = bpy.data.meshes.new(s['name'] + ' well')
        b.to_mesh(me)
        b.free()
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


# ---------- built-in furniture drawn from sizes ----------

def railing_mesh(r: dict, ceiling: float, material) -> bpy.types.Mesh:
    """A banister: a handrail on square balusters, between two newel posts with a ball on top. "from"
    and "to" are the two ends of its foot, so one that climbs a flight slopes. What would pass the
    ceiling is cut off there: a flight's rail runs into the ceiling it climbs through."""
    post, rail, bar, gap = 0.09, 0.06, 0.03, 0.12
    a, c = Vector(r['from']), Vector(r['to'])
    height = r.get('height', 0.9)
    b = bmesh.new()

    def upright(foot: Vector, top: float, width: float) -> None:
        made = bmesh.ops.create_cube(b, size=1.0)['verts']
        bmesh.ops.scale(b, vec=(width, width, top - foot.z), verts=made)
        bmesh.ops.translate(b, vec=(foot.x, foot.y, (foot.z + top) / 2), verts=made)

    # How far along it gets before its rail meets the ceiling: 1 is all the way.
    reach = 1.0 if c.z + height <= ceiling else max(0.0, (ceiling - a.z - height) / (c.z - a.z))
    for end, at in ((a, 0.0), (c, 1.0)):
        if at <= reach:
            upright(end, end.z + height + 0.04, post)
            bmesh.ops.create_uvsphere(b, u_segments=10, v_segments=6, radius=post * 0.6,
                                      matrix=Matrix.Translation(end + Vector((0, 0, height + 0.04 + post * 0.4))))
    steps = max(1, round((c - a).length / gap))
    for i in range(1, steps):
        foot = a.lerp(c, i / steps)
        top = min(foot.z + height - rail / 2, ceiling)
        if top - foot.z > 0.25:   # on a flight the foot is inside the steps, a riser down. Less than this never shows
            upright(foot, top, bar)
    run = a.lerp(c, reach) - a
    if run.length > 0.01:
        middle = a + run / 2 + Vector((0, 0, height - rail / 2))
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
    is a carcass, a recessed kick board if it stands on the floor, and doors across its "face" side.
    Each door has its origin on its hinge edge so the app can swing it. Doors pair up: hinges outside,
    knobs where they meet. A "closet" is a cupboard with a room's door on it: no kick board, and its
    knob at hand height."""
    M = {k: flat_material('fitted ' + k, v) for k, v in spec['colours'].items()}

    def note(name, lo, hi, tag):
        lo, hi = Vector(lo), Vector(hi)
        report['props'][name] = {'tag': tag, 'size': [round(v, 3) for v in hi - lo],
                                 'at': [round(v, 3) for v in ((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z)], 'parts': 1, 'faces': 6}

    for b in spec.get('boxes', []):
        lo, hi = Vector(b['box'][0]), Vector(b['box'][1])
        foot = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))   # its own origin, so a "grabbable" box turns about itself
        link(scene, b['name'], box_mesh(b['name'], lo - foot, hi - foot, M[b['colour']]), foot,
             kind='wall' if b.get('wall') else 'prop', tag=b.get('tag', 'fixed'), solid=True, closed=True)
        note(b['name'], b['box'][0], b['box'][1], b.get('tag', 'fixed'))

    faces = {'south': (Vector((1, 0, 0)), Vector((0, -1, 0))), 'north': (Vector((1, 0, 0)), Vector((0, 1, 0))),
             'west': (Vector((0, 1, 0)), Vector((-1, 0, 0))), 'east': (Vector((0, 1, 0)), Vector((1, 0, 0)))}
    for c in spec.get('cupboards', []):
        lo, hi = Vector(c['box'][0]), Vector(c['box'][1])
        along, out = faces[c['face']]
        closet = c.get('closet', False)
        kick = 0.10 if lo.z < 0.05 and not closet else 0.0
        link(scene, c['name'], box_mesh(c['name'], lo + Vector((0, 0, kick)), hi, M['cabinet']), kind='prop', tag='fixed', solid=True, closed=True)
        note(c['name'], lo, hi, 'fixed')
        positive = out.x + out.y > 0
        front = (hi if positive else lo).dot(out) * out
        a0, a1 = lo.dot(along), hi.dot(along)
        if kick:
            k0 = front - out * 0.05 + along * a0
            k1 = (lo if positive else hi).dot(out) * out + along * a1 + Vector((0, 0, kick))
            link(scene, c['name'] + ' kick', box_mesh('kick', *bounds([k0, k1]), M['kick']), kind='trim', tag='fixed', solid=True)
        n = c.get('doors', 0)
        for i in range(n):
            w = (a1 - a0) / n
            d0, d1 = a0 + i * w + 0.012, a0 + (i + 1) * w - 0.012
            z0, z1 = lo.z + kick + 0.025, hi.z - 0.025
            hinge_low = i % 2 == 0 or (i == n - 1 and n % 2 == 1)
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
            hinge_point = front + along * hinge + Vector((0, 0, z0))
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
                 hinge=[0.0, 0.0, 0.0, 0.0, 0.0, up], swing=[0, 110])

    for r in spec.get('railings', []):   # solid to the body like a wall, or leaning on one drops you down the stairwell
        me = railing_mesh(r, spec['ceiling'], M['railing'])
        link(scene, r['name'], me, kind='wall', tag='fixed', solid=True)
        note(r['name'], *bounds([v.co for v in me.vertices]), 'fixed')


# ---------- output ----------

def export(scene, out: str, report: dict) -> None:
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, 'room.blend'))
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, 'room.glb'), export_format='GLB', export_apply=True,
                              export_yup=True, export_cameras=False, export_lights=False, export_extras=True,
                              use_active_scene=True)   # only the room, not the game house it was cut from
    with open(os.path.join(out, 'report.json'), 'w', encoding='utf-8') as f:
        json.dump(report, f, indent=1)


def render_shots(scene, spec: dict, out: str) -> None:
    """The spec's fixed cameras, for comparing builds. Flat light and ink lines, close to what the app
    draws. Anything textured is drawn in plain clay, so the shots contain no game art."""
    for m in bpy.data.materials:
        if m.node_tree and any(n.type == 'TEX_IMAGE' for n in m.node_tree.nodes):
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
    os.makedirs(os.path.join(out, 'shots'), exist_ok=True)
    offset = Vector((list(spec.get('offset', [0, 0])) + [0])[:3])   # [x, y], or [x, y, z] for a room on another floor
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
    spec_path, out = map(os.path.abspath, sys.argv[sys.argv.index('--') + 1:][:2])
    with open(spec_path, encoding='utf-8') as f:
        spec = json.load(f)
    with open(os.path.join(ROOT, 'models', 'models.json'), encoding='utf-8') as f:
        models = json.load(f)
    os.makedirs(out, exist_ok=True)

    game = GameParts()   # read from the game scene before switching to a new, empty one
    scene = bpy.data.scenes.new('room')
    bpy.context.window.scene = scene
    report = {'room': spec['room'], 'size': spec['size'], 'ceiling': spec['ceiling'], 'props': {}}
    for prop in spec['props']:
        build_prop(scene, prop, game, models, spec, report)
    game.bm.free()
    swap_textures(spec, os.path.dirname(spec_path))
    build_shell(scene, spec, report)
    build_fitted(scene, spec, report)

    offset = Vector((list(spec.get('offset', [0, 0])) + [0])[:3])   # [x, y], or [x, y, z] for a room on another floor
    for ob in scene.objects:
        if ob.parent is None:
            ob.location += offset
    export(scene, out, report)
    render_shots(scene, spec, out)
    print('ROOM', spec['room'], 'built with', len(report['props']), 'props')


main()
