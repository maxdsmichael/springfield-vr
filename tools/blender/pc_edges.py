"""Bake small PC-only highlights on named props and the house joinery.

Run after the room, collision and clay inputs are saved. The export carries
geometry and UVs only. Slot numbers refer back to the local room's materials.
"""
import json
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).parent))
import pc_props  # noqa: E402

MODELS = Path(__file__).resolve().parents[2] / 'models'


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


def drawn(ob, spec):
    """The prop as pc_props draws it for the PC, with its moving parts: (object, mesh, old surfaces, new stuffs, over_code)
    each. None if nobody drew it."""
    from pc_props import kit
    found = pc_props.find(ob, spec)
    if not found:
        return None
    name, function, prop = found
    entry = prop or next((p for p in spec['props'] if p['name'] == ob.name), {})
    loose = {s['name'] for s in entry.get('split', [])}
    moving = [o for o in ob.children if o.type == 'MESH' and o.name in loose]
    frame = own = None
    if prop:       # drawn in the model's own frame
        models = json.loads((MODELS / 'models.json').read_text(encoding='utf-8'))
        frame = kit.model_frame(prop, MODELS / models[name]['file'])
        own = 1 if 'colour' in prop else sum(bool(s.material) and s.material.name.startswith('model ' + name) for s in ob.material_slots)
    part = kit.Prop(ob, entry, frame, own, moving)
    if function(part) is False:
        return None
    part.glued()
    return part.meshes()


def bake(scene, spec, out):
    pc_props.load()
    choices = spec.get('pc_edges_mm', {})
    drawings = bpy.data.scenes.new('Joinery')
    slots, names = [], {}
    cabinets = {c['name'] for c in spec.get('cupboards', [])}

    def keep(ob, mesh, used=None, stuffs=(), over_code=False):
        count = len(mesh.materials) if used else max(1, len(ob.material_slots))
        while len(slots) < count:
            slots.append(bpy.data.materials.new('Slot ' + str(len(slots))))
        if used:
            for i in range(count):
                mesh.materials[i] = slots[i]
        else:
            for slot in slots[:count]:
                mesh.materials.append(slot)
        obj = bpy.data.objects.new('%s_%04d' % ('drawn' if used else 'edge', len(names)), mesh)
        if stuffs:
            obj['stuffs'] = stuffs         # tools/stuff.py: what each new colour is made of
            obj['made'] = len(used)        # the surface they are on
        if over_code:
            obj['over_code'] = True        # godot/lib/pc_detail.gd: show it also where a script built its own shape
        drawings.collection.objects.link(obj)
        names[obj.name] = ob.name

    done = set()
    for ob in sorted(scene.objects, key=lambda o: bool(o.parent)):       # a prop before its doors and lids
        if ob.type != 'MESH' or ob.get('cloth') or ob.get('dome') or ob.get('kind') == 'sky':
            continue
        # A fitting takes the whole part's place. Only the washer tank is added to its car: the car itself is drawn here.
        if spec.get('pc_meshes', {}).get(ob.name) not in (None, 'washer-tank'):
            if pc_props.find(ob, spec):
                print('WARNING: the PC drawing of', ob.name, 'in', spec['room'], 'is not used, pc_meshes replaces it')
            continue
        if ob in done:
            continue
        redrawn = drawn(ob, spec)
        if redrawn:
            for piece in redrawn:
                keep(*piece)
                done.add(piece[0])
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
        keep(ob, mesh)
    path = Path(out)
    (path / 'edges.json').write_text(json.dumps(names), encoding='utf-8')
    if names:
        bpy.context.window.scene = drawings
        bpy.ops.export_scene.gltf(filepath=str(path / 'edges.glb'), export_format='GLB',
                                  use_active_scene=True, export_cameras=False, export_lights=False,
                                  export_extras=True, export_vertex_color='ACTIVE')
        bpy.context.window.scene = scene
    print('PC rounded', len(names), 'meshes in', spec['room'])


if __name__ == '__main__':      # tools/pc_props.py bake: only this step, in a room that was built before
    spec_file, folder = sys.argv[sys.argv.index('--') + 1:]
    whole = json.loads(Path(spec_file).read_text(encoding='utf-8'))
    bake(bpy.data.scenes['room'], whole, folder)
