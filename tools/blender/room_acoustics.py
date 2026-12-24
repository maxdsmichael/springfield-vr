"""Estimate the exposed finishes and clear spans once, while the meshes are in Blender."""
from collections import defaultdict
import math
import random

from mathutils import Vector
from mathutils.bvhtree import BVHTree


def finish(obj, spec):
    # Use the same surface tags as knocks. A split piece can inherit its parent's material.
    part = obj
    while part:
        if part.get('cloth'):
            return 'cloth'
        for key in ('surface', 'material'):
            if isinstance(part.get(key), str):
                return part[key]
        if part.get('kind') == 'wall':
            return spec.get('wall_surface', 'plaster')
        if part.get('kind') == 'ceiling':
            return 'ceiling'
        part = part.parent
    return 'wood'


class Survey:
    def __init__(self):
        self.vertices = []
        self.faces = []
        self.materials = []

    def add(self, vertices, faces, material):
        base = len(self.vertices)
        self.vertices.extend(vertices)
        for face in faces:
            self.faces.append(tuple(base + i for i in face))
            self.materials.append(material)

    def measure(self, spec):
        size = [*spec['size'], spec['ceiling']]
        corner = Vector((spec.get('offset', [0, 0]) + [0])[:3])
        tree = BVHTree.FromPolygons(self.vertices, self.faces) if self.faces else None
        finishes = defaultdict(float)
        spans = []
        rng = random.Random(17)
        # Stratified paired probes through the furnished room. A curtain hides
        # the window behind it. Hidden faces and denser tessellation add no area.
        grid = 36
        for axis in range(3):
            a, b = (axis + 1) % 3, (axis + 2) % 3
            patch = size[a] * size[b] / grid**2
            total = 0.0
            for u in range(grid):
                for v in range(grid):
                    point = Vector(size) * 0.5
                    point[a] = size[a] * (u + rng.random()) / grid
                    point[b] = size[b] * (v + rng.random()) / grid
                    point[axis] *= rng.uniform(.55, 1.45)
                    for sign in (-1, 1):
                        direction = Vector()
                        direction[axis] = sign
                        distance = point[axis] if sign < 0 else size[axis] - point[axis]
                        # A doorway is closed for the survey. The portal replaces
                        # its share of the finish when the door moves in play.
                        material = spec.get('wall_surface', 'plaster')
                        if axis == 2:
                            material = spec.get('floor_surface', 'wood') if sign < 0 else 'ceiling'
                        if tree:
                            _, _, index, length = tree.ray_cast(corner + point, direction, distance + .002)
                            if index is not None:
                                material = self.materials[index]
                                distance = length
                        finishes[material] += patch
                        total += distance
            spans.append(round(total / grid**2, 4))
        return {'volume': round(math.prod(size), 4), 'spans': spans,
                'areas': {k: round(v, 4) for k, v in sorted(finishes.items())}}


def survey(scene, spec):
    import bpy
    bpy.context.view_layer.update()
    room = Survey()
    for obj in scene.objects:
        if obj.type != 'MESH' or obj.get('kind') in ('sky', 'beyond') or obj.hide_render:
            continue
        room.add((obj.matrix_world @ v.co for v in obj.data.vertices),
                 (p.vertices for p in obj.data.polygons), finish(obj, spec))
    return room.measure(spec)
