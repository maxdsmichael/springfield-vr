"""Reads where things are in a room.blend that someone has moved things about in, for tools/pull.py.

    blender -b out/rooms/<room>/room.blend --python tools/blender/read_room.py -- out/rooms/<room>/pulled.json

For every object that is not a part of another: where it is, how it is turned and scaled, and the box round it.
"""
import json
import math
import sys

import bpy
from mathutils import Vector

out = sys.argv[sys.argv.index('--') + 1]
scene = bpy.data.scenes['room']
found = {}
for ob in scene.objects:
    if ob.parent is not None or ob.type != 'MESH':
        continue
    corners = [ob.matrix_world @ v.co for v in ob.data.vertices] or [ob.matrix_world.translation]
    found[ob.name] = {
        'at': list(ob.matrix_world.translation),
        'rot': [math.degrees(a) for a in ob.matrix_world.to_euler('XYZ')],
        'scale': list(ob.matrix_world.to_scale()),
        'lo': [min(c[i] for c in corners) for i in range(3)],
        'hi': [max(c[i] for c in corners) for i in range(3)],
    }
with open(out, 'w', encoding='utf-8') as f:
    json.dump(found, f, indent=1)
print('ROOM read', len(found), 'things')
