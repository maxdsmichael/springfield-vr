"""Bakes the ink outlines for one built room, so the headset does no edge-finding of its own.

Run by tools/build.py on a built room:
    blender -b out/rooms/<room>/room.blend --python tools/blender/bake_ink.py -- godot/generated/<room>

Writes, in Godot's Y-up coordinates:
    room.glb       the room itself (copied from the build)
    ink.glb        welded copies with smooth normals, for the inverted-hull silhouette (godot/shaders/ink.gdshader).
                   "Ink" is the immutable room shell and unscripted fixed scenery; every movable part,
                   grabbable prop, or mesh inside any scripted ("behaviour") prop gets its own local-space
                   "Ink <name>" hung directly on its MeshInstance3D in Godot (own_outline below).
    lines_*.bin    crease and border edges as quads for godot/shaders/line.gdshader: positions (xyz float32),
                   other end and side (xyzw float32), indices (int32). lines_pos.bin and friends are the fixed room;
                   lines_<part name>_pos.bin and friends belong to each movable/scripted mesh.

godot/house.gd hangs each mesh's outline pair directly on that MeshInstance3D, so moving, rotating, scaling or
hiding ANY interactive or scripted part moves or hides its outline automatically by scene-tree inheritance.
"""
import math
import os
import shutil
import struct
import sys

import bmesh
import bpy

CREASE = math.radians(30)   # edges sharper than this get a line
SHARED = ('hinge', 'slide', 'spin', 'knob', 'knocker', 'button', 'cloth', 'swings')   # shared interaction drivers in godot/lib/interact


def moves(o) -> bool:
    """Engine rule: every mesh with an interaction, tagged 'moves' or 'grabbable', named 'moving ...',
    or belonging to any scripted ('behaviour') prop owns its own local-space outline child on its own
    MeshInstance3D — no GDScript string-grepping or per-part fixups needed."""
    if o.get('tag') == 'moves' or o.name.startswith('moving ') or any(key in o for key in SHARED):
        return True
    if o.get('tag') == 'grabbable' and o.get('kind') in ('prop', 'part'):
        return True
    return 'behaviour' in o


def own_outline(o) -> bool:
    """True if this mesh moves/is scripted itself, or sits anywhere under a moving or scripted ancestor."""
    while o is not None:
        if moves(o):
            return True
        o = o.parent
    return False


def y_up(v) -> tuple:
    return (v.x, v.z, -v.y)


def footprint(a, b) -> tuple:
    return tuple(sorted((round(p.x, 4), round(p.y, 4)) for p in (a, b)))


def paving_edges(o, me, ground_z: float, edges: dict) -> bool:
    """A thin paving slab sits on the grass. Its hull, sides and base would give each eye a
    different stack of lines. Keep only the top rim, once where two slabs meet."""
    if o.get('kind') not in ('wall', 'prop') or o.get('surface') != 'concrete' or o.get('tag') != 'fixed':
        return False
    heights = [v.co.z for v in me.vertices]
    top = max(heights)
    if abs(min(heights) - ground_z) > 0.001 or not 0.001 < top - ground_z <= 0.04:
        return False
    for edge in me.edges:
        a, b = (me.vertices[i].co for i in edge.vertices)
        if min(a.z, b.z) < top - 0.0001:
            continue
        key = footprint(a, b)
        if key not in edges or edges[key][0][1] < top:
            edges[key] = y_up(a), y_up(b)
    return True


def bake(objects: list, name: str, in_world: bool, out: str, ground=None) -> bpy.types.Object:
    """Lines and an ink hull for a group of objects. What moves (in_world False) is baked in the space of
    the first of them, the one its outline will hang on."""
    bm = bmesh.new()
    silhouette = bm.faces.layers.int.new('silhouette')
    floor_seam = bm.edges.layers.int.new('floor_seam')
    space = objects[0].matrix_world.inverted() if not in_world and objects else None
    paving = {}
    for o in objects:
        # Flush thresholds and garden cutouts mark room boundaries, not physical steps.
        if o == ground or o.data.get('flush_threshold'):
            continue
        me = o.data.copy()
        me.transform(o.matrix_world if in_world else space @ o.matrix_world)
        if ground is not None and paving_edges(o, me, ground.matrix_world.translation.z, paving):
            bpy.data.meshes.remove(me)
            continue
        if o.get('silhouette'):
            # This flag follows faces through the weld so organic lobes only get the hull.
            layer = me.attributes.new('silhouette', 'INT', 'FACE')
            layer.data.foreach_set('value', [1] * len(me.polygons))
        bm.from_mesh(me)
        bpy.data.meshes.remove(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.001)

    pos, other, idx = [], [], []
    crease = math.radians(objects[0]['ink_crease']) if len(objects) == 1 and 'ink_crease' in objects[0] else CREASE

    def line(a, b):
        n = len(pos) // 3
        # Four corners. "side" is relative to the direction toward the other end, so the far end's
        # signs flip to land on the same side of the line.
        for p, q, side in ((a, b, 1), (a, b, -1), (b, a, -1), (b, a, 1)):
            pos.extend(p)
            other.extend((*q, side))
        idx.extend((n, n + 1, n + 2, n + 1, n + 3, n + 2))

    for a, b in paving.values():
        line(a, b)
    for e in bm.edges:
        if e[floor_seam]:
            continue
        if e.link_faces and all(f[silhouette] for f in e.link_faces):
            continue
        if len(e.link_faces) == 2 and e.calc_face_angle(0) < crease:
            continue
        a, b = e.verts[0].co, e.verts[1].co
        # The ramp's bottom and its toe can both meet the same slab.
        # The slab already owns the top line, including a flush join.
        if paving:
            rim = paving.get(footprint(a, b))
            if rim and max(a.z, b.z) <= rim[0][1] + 0.001:
                continue
        line(y_up(a), y_up(b))
    prefix = 'lines_' + (name + '_' if name else '')
    for suffix, fmt, data in (('pos.bin', 'f', pos), ('other.bin', 'f', other), ('idx.bin', 'i', idx)):
        with open(os.path.join(out, prefix + suffix), 'wb') as f:
            f.write(struct.pack('<%d%s' % (len(data), fmt), *data))

    me = bpy.data.meshes.new('ink')
    bm.to_mesh(me)
    bm.free()
    for uv in list(me.uv_layers):
        me.uv_layers.remove(uv)
    me.materials.clear()
    for p in me.polygons:
        p.use_smooth = True
    ink = bpy.data.objects.new('Ink ' + name if name else 'Ink', me)
    if not in_world:
        ink.matrix_world = objects[0].matrix_world.copy()
    bpy.context.scene.collection.objects.link(ink)
    print('BAKED', name or 'room', len(idx) // 6, 'lines', len(me.polygons), 'ink faces')
    return ink


def main() -> None:
    out = os.path.abspath(sys.argv[sys.argv.index('--') + 1])
    os.makedirs(out, exist_ok=True)
    for f in os.listdir(out):   # files of parts that no longer exist
        if f.startswith('lines_'):
            os.remove(os.path.join(out, f))
    shutil.copy(os.path.join(os.path.dirname(bpy.data.filepath), 'room.glb'), os.path.join(out, 'room.glb'))

    # The sky has no outline: an outdoor room's dome, and the flat sky out of a window, whose edges are
    # behind the wall. A window's sky panel the app hides (a yard is out there: house.gd) leaves no ink behind.
    meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH' and not o.get('dome') and o.get('kind') != 'sky']
    ground = next((o for o in meshes if o.get('kind') == 'floor' and o.name == 'ground'), None)
    inks = [bake([o for o in meshes if not own_outline(o)], '', True, out, ground)]
    inks += [bake([o], o.name, False, out) for o in meshes if own_outline(o)]
    ink_set = set(inks)
    for o in list(bpy.data.objects):
        if o not in ink_set:
            bpy.data.objects.remove(o, do_unlink=True)
    for o in inks:
        o.hide_set(False)
        o.hide_viewport = False
        o.select_set(True)
    bpy.context.view_layer.objects.active = inks[0]
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, 'ink.glb'), export_format='GLB', use_selection=True,
                              export_texcoords=False, export_materials='NONE', export_yup=True)


main()
