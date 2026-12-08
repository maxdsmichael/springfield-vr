"""Bakes the ink outlines for one built room, so the headset does no edge-finding of its own.

Run by tools/build.py on a built room:
    blender -b out/rooms/<room>/room.blend --python tools/blender/bake_ink.py -- godot/generated/<room>

Writes, in Godot's Y-up coordinates:
    room.glb       the room itself (copied from the build)
    ink.glb        welded copies with smooth normals, for the inverted-hull silhouette (godot/shaders/ink.gdshader).
                   "Ink" is the whole fixed room; every moving part gets its own "Ink <part name>" in its own space.
    lines_*.bin    crease and border edges as quads for godot/shaders/line.gdshader: positions (xyz float32),
                   other end and side (xyzw float32), indices (int32). lines_pos.bin and friends are the fixed room;
                   lines_<part name>_pos.bin and friends are one moving part.
"""
import math
import os
import shutil
import struct
import sys

import bmesh
import bpy

CREASE = math.radians(30)   # edges sharper than this get a line


def y_up(v) -> tuple:
    return (v.x, v.z, -v.y)


def bake(objects: list, name: str, in_world: bool, out: str) -> bpy.types.Object:
    """Lines and an ink hull for a group of objects. A moving part (in_world False) is baked in its own space."""
    bm = bmesh.new()
    for o in objects:
        me = o.data.copy()
        if in_world:
            me.transform(o.matrix_world)
        bm.from_mesh(me)
        bpy.data.meshes.remove(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.001)

    pos, other, idx = [], [], []
    for e in bm.edges:
        if len(e.link_faces) == 2 and e.calc_face_angle(0) < CREASE:
            continue
        a, b = y_up(e.verts[0].co), y_up(e.verts[1].co)
        n = len(pos) // 3
        # Four corners. "side" is relative to the direction toward the other end, so the far end's
        # signs flip to land on the same side of the line.
        for p, q, side in ((a, b, 1), (a, b, -1), (b, a, -1), (b, a, 1)):
            pos += p
            other += (*q, side)
        idx += (n, n + 1, n + 2, n + 1, n + 3, n + 2)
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
        ink.matrix_world = objects[0].matrix_world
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
    def moves(o) -> bool:   # things the app moves: parts that turn or swing, and whole props you can carry
        return o.get('tag') == 'moves' or 'swings' in o or (o.get('tag') == 'grabbable' and o.get('kind') in ('prop', 'part'))

    def own_outline(o) -> bool:   # and the parts that ride on one (a swinging lamp's shade)
        return moves(o) or (o.parent is not None and moves(o.parent))

    inks = [bake([o for o in meshes if not own_outline(o)], '', True, out)]
    inks += [bake([o], o.name, False, out) for o in meshes if own_outline(o)]
    for o in bpy.context.scene.objects:
        o.select_set(o in inks)
    bpy.context.view_layer.objects.active = inks[0]
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, 'ink.glb'), export_format='GLB', use_selection=True,
                              export_texcoords=False, export_materials='NONE', export_yup=True)


main()
