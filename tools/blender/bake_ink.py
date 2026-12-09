"""Bakes the ink outlines for one built room, so the headset does no edge-finding of its own.

Run by tools/build.py on a built room:
    blender -b out/rooms/<room>/room.blend --python tools/blender/bake_ink.py -- godot/generated/<room>

Writes, in Godot's Y-up coordinates:
    room.glb       the room itself (copied from the build)
    ink.glb        welded copies with smooth normals, for the inverted-hull silhouette (godot/shaders/ink.gdshader).
                   "Ink" is the whole fixed room; everything the app can move or hide gets its own
                   "Ink <name>" in its own space (moves, own_outline and main, below, are the one rule for which).
    lines_*.bin    crease and border edges as quads for godot/shaders/line.gdshader: positions (xyz float32),
                   other end and side (xyzw float32), indices (int32). lines_pos.bin and friends are the fixed room;
                   lines_<part name>_pos.bin and friends are one such part.

godot/house.gd hangs each part's pair on the part, so they turn, travel and hide with it. What is left in
the fixed pair stays where it was built whatever the app does: godot/tests/rooms/outlines.gd checks that
nothing that moves or hides is left there.
"""
import functools
import math
import os
import shutil
import struct
import sys

import bmesh
import bpy

CREASE = math.radians(30)   # edges sharper than this get a line
SHARED = ('hinge', 'slide', 'spin', 'knob', 'button', 'cloth', 'swings')   # a part with one of these is moved by godot/lib/interact
BEHAVIOURS = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'godot', 'behaviours')


@functools.lru_cache(maxsize=None)
def behaviour_source(name: str) -> str:
    path = os.path.join(BEHAVIOURS, name + '.gd')
    return open(path, encoding='utf-8').read() if os.path.isfile(path) else ''


def moves(o) -> bool:
    """What the app can move or hide: a part with a shared interaction, a part named "moving ...", a thing
    you can carry, and a part its prop's behaviour asks for by name. The last is because a behaviour that
    finds a part may move it, hide it or draw its own in its place (the piano's keys, the fridge's front),
    and a spec need not say so."""
    if o.get('tag') == 'moves' or o.name.startswith('moving ') or any(key in o for key in SHARED):
        return True
    if o.get('tag') == 'grabbable' and o.get('kind') in ('prop', 'part'):
        return True
    prop = o.parent
    while prop is not None and 'behaviour' not in prop:
        prop = prop.parent
    return prop is not None and '"%s"' % o.name in behaviour_source(prop['behaviour'])


def own_outline(o) -> bool:
    """It moves, or it rides on something that does, however far up (a knob on a door of a cabinet)."""
    while o is not None:
        if moves(o):
            return True
        o = o.parent
    return False


def carrier(o):
    """The prop with a behaviour that this is, or is a plain part of: its behaviour may move or hide the whole
    prop (the dishwasher swings open whole), so the prop and its plain parts share one outline, apart from
    the room's. None for what has its own outline, and for the fixed room."""
    if own_outline(o):
        return None
    while o is not None and 'behaviour' not in o:
        o = o.parent
    return o if o is not None and o.type == 'MESH' else None


def y_up(v) -> tuple:
    return (v.x, v.z, -v.y)


def bake(objects: list, name: str, in_world: bool, out: str) -> bpy.types.Object:
    """Lines and an ink hull for a group of objects. What moves (in_world False) is baked in the space of
    the first of them, the one its outline will hang on."""
    bm = bmesh.new()
    space = objects[0].matrix_world.inverted() if not in_world and objects else None
    for o in objects:
        me = o.data.copy()
        me.transform(o.matrix_world if in_world else space @ o.matrix_world)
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
    inks = [bake([o for o in meshes if not own_outline(o) and carrier(o) is None], '', True, out)]
    inks += [bake([o], o.name, False, out) for o in meshes if own_outline(o)]
    for prop in [o for o in meshes if carrier(o) == o]:   # the prop first: the outline hangs on it
        inks.append(bake([prop] + [o for o in meshes if o != prop and carrier(o) == prop], prop.name, False, out))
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
