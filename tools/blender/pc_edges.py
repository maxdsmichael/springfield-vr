"""Bake small PC-only highlights on named props and the house joinery.

Run after the room, collision and clay inputs are saved. The export carries
geometry and UVs only. Slot numbers refer back to the local room's materials.
"""
import json
import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector


def round_edges(ob, radius):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    # Imported meshes often duplicate every corner for the face normal.
    # Join coincident corners on this copy. Each face keeps its own UVs.
    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=.000001)
    bm.normal_update()
    # Leave isolated planes, thin lips, seams and already rounded parts alone.
    edges = [e for e in bm.edges if e.is_manifold and e.calc_length() > radius * 2
             and e.is_convex and e.calc_face_angle(0) > math.radians(44)
             and all(v.is_manifold and all(adj.calc_length() > radius * 2.1
                                            for adj in v.link_edges) for v in e.verts)]
    if not edges or len(edges) > 2200:
        bm.free()
        return None
    before = {f.material_index for f in bm.faces}
    bounds = [Vector(v) for v in ob.bound_box]
    bmesh.ops.bevel(bm, geom=edges, offset=radius, segments=3, profile=.5,
                    affect='EDGES', clamp_overlap=True, loop_slide=False)
    # A concave corner must never put a highlight outside the old envelope.
    if before != {f.material_index for f in bm.faces} or any(
            v.co[i] < bounds[0][i] - .0001 or v.co[i] > bounds[6][i] + .0001
            for v in bm.verts for i in range(3)):
        bm.free()
        return None
    mesh = bpy.data.meshes.new('Rounded')
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    # Area weighting keeps long straight runs flat up to the eased corner.
    normals = [Vector() for _ in mesh.vertices]
    for face in mesh.polygons:
        face.use_smooth = True
        w = face.normal * math.sqrt(face.area)
        for i in face.vertices:
            normals[i] += w
    mesh.normals_split_custom_set_from_vertices([v.normalized() for v in normals])
    return mesh


def bake(scene, spec, out):
    choices = spec.get('pc_edges_mm', {})
    if not choices:
        return
    drawings = bpy.data.scenes.new('Joinery')
    slots, names = [], {}
    cabinets = {c['name'] for c in spec.get('cupboards', [])}
    for ob in scene.objects:
        if ob.type != 'MESH' or ob.get('cloth') or ob.get('dome') or ob.get('kind') == 'sky':
            continue
        if ob.name in spec.get('pc_meshes', {}):
            continue
        radius = choices.get(ob.name)
        if radius is None:
            if ob.get('kind') == 'trim' or ob.get('door') or ob.name in cabinets:
                radius = 2
            elif ob.parent and ob.parent.name in cabinets:
                radius = 3
            else:
                continue
        mesh = round_edges(ob, radius / 1000)
        if mesh is None:
            continue
        count = max(1, len(ob.material_slots))
        while len(slots) < count:
            slots.append(bpy.data.materials.new('Slot ' + str(len(slots))))
        for slot in slots[:count]:
            mesh.materials.append(slot)
        obj = bpy.data.objects.new('edge_%04d' % len(names), mesh)
        drawings.collection.objects.link(obj)
        names[obj.name] = ob.name
    path = Path(out)
    (path / 'edges.json').write_text(json.dumps(names), encoding='utf-8')
    if names:
        bpy.context.window.scene = drawings
        bpy.ops.export_scene.gltf(filepath=str(path / 'edges.glb'), export_format='GLB',
                                  use_active_scene=True, export_cameras=False, export_lights=False)
        bpy.context.window.scene = scene
    print('PC rounded', len(names), 'meshes in', spec['room'])
