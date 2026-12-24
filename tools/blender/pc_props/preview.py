"""Shows props before and after, so you can look at a drawing without a build of the house.

    python tools/pc_props.py preview trash_can kitchen/fridge        a picture of each: out/pc_props/<name>.png
    python tools/pc_props.py preview --old wrench                    only the old shape, for a prop nobody drew yet

Top row: the old shape. Next row: the new one, from the same four sides. A prop with doors or lids gets a second picture
of each without them. Bright red is the back of a face: the game does not show it. Run through tools/pc_props.py.
"""
import json
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'tools' / 'blender'))
import pc_edges  # noqa: E402
import pc_props.kit  # noqa: E402

SIDES = ((-52, 22), (128, 30), (0, 4), (30, 68))     # degrees round and up
WIDE = 460


def material(name, colour, rough=.42, metal=0.0, vertex=False):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    b.inputs['Base Color'].default_value = colour
    b.inputs['Roughness'].default_value = rough
    b.inputs['Metallic'].default_value = metal
    if vertex:
        c = m.node_tree.nodes.new('ShaderNodeVertexColor')
        c.layer_name = 'Paint'
        m.node_tree.links.new(c.outputs['Color'], b.inputs['Base Color'])
    return m


def stage():
    """An empty studio: a window on the left, a lamp behind, and a sky with bright bands, so that metal has something to show."""
    s = bpy.data.scenes.new('look')
    bpy.context.window.scene = s
    s.render.engine = 'CYCLES'
    s.cycles.samples, s.cycles.max_bounces = 32, 4
    s.cycles.use_denoising = True
    s.view_settings.view_transform = 'Standard'
    s.world = bpy.data.worlds.new('sky')
    s.world.use_nodes = True
    nodes, links = s.world.node_tree.nodes, s.world.node_tree.links
    ground = next(n for n in nodes if n.type == 'BACKGROUND')
    at, xyz, ramp = nodes.new('ShaderNodeTexCoord'), nodes.new('ShaderNodeSeparateXYZ'), nodes.new('ShaderNodeValToRGB')
    half = nodes.new('ShaderNodeMath')
    half.operation, half.inputs[1].default_value, half.inputs[2].default_value = 'MULTIPLY_ADD', .5, .5
    links.new(at.outputs['Generated'], xyz.inputs[0])
    links.new(xyz.outputs['Z'], half.inputs[0])
    links.new(half.outputs[0], ramp.inputs[0])
    links.new(ramp.outputs[0], ground.inputs[0])
    bands = ramp.color_ramp.elements
    bands[0].position, bands[0].color = .0, (.10, .10, .13, 1)
    bands[1].position, bands[1].color = 1.0, (.30, .33, .40, 1)
    for place, colour in ((.44, (.14, .14, .18, 1)), (.5, (.20, .22, .28, 1)), (.66, (.22, .24, .30, 1)), (.70, (.85, .85, .85, 1)), (.78, (.85, .85, .85, 1)), (.82, (.30, .33, .40, 1))):
        bands.new(place).color = colour
    try:
        prefs = bpy.context.preferences.addons['cycles'].preferences
        for kind in ('OPTIX', 'CUDA'):      # not Metal: several Blenders that start at once crash there, and the processor is quick
            try:
                prefs.compute_device_type = kind
            except TypeError:
                continue
            prefs.get_devices()
            if any(d.type == kind for d in prefs.devices):
                for d in prefs.devices:
                    d.use = d.type == kind
                s.cycles.device = 'GPU'
                break
    except (KeyError, AttributeError):
        pass
    if s.cycles.device != 'GPU':            # the processor is slower, and the denoiser is good enough with half
        s.cycles.samples = 16
    cam = bpy.data.objects.new('eye', bpy.data.cameras.new('eye'))
    cam.data.type = 'ORTHO'
    cam.rotation_euler = (math.pi / 2, 0, 0)
    s.collection.objects.link(cam)
    s.camera = cam
    for turn, power, wide in (((52, 0, -38), 2.6, 14), ((62, 0, 60), .5, 30), ((-60, 0, 12), 1.1, 10)):
        lamp = bpy.data.lights.new('lamp', 'SUN')
        lamp.energy, lamp.angle = power, math.radians(wide)
        o = bpy.data.objects.new('lamp', lamp)
        o.rotation_euler = [math.radians(x) for x in turn]
        s.collection.objects.link(o)
    return s, cam


def shoot(scene, cam, rows, box, file, close=False):
    """One picture: a row for each list of (mesh, where it stands), seen from four sides. A close look shows a piece of
    something bigger, so there each side is a picture of its own. Answers the files."""
    lo, hi = box
    mid, far = (lo + hi) / 2, (hi - lo).length
    small = Matrix.Scale(.94 / far, 4) @ Matrix.Translation(-mid)
    files, shown = [], []

    def render(across, down, name):
        cam.data.ortho_scale = max(across, down)
        cam.location = (0, -60, -(down - 1) / 2)
        scene.render.resolution_x, scene.render.resolution_y = across * WIDE, down * WIDE
        scene.render.filepath = str(name)
        bpy.ops.render.render(write_still=True, scene=scene.name)
        files.append(str(name))
        for o in shown:
            bpy.data.objects.remove(o)
        shown.clear()

    for row, things in enumerate(rows):
        for column, (round_, up) in enumerate(SIDES):
            view = Matrix.Rotation(math.radians(up), 4, 'X') @ Matrix.Rotation(math.radians(-round_), 4, 'Z')
            cell = Matrix() if close else Matrix.Translation((column - 1.5, 0, -row))
            for mesh, stands in things:
                o = bpy.data.objects.new('show', mesh)
                o.matrix_world = cell @ view @ small @ stands
                scene.collection.objects.link(o)
                shown.append(o)
            if close:
                render(1, 1, file.with_name(f'{file.stem}.{row}{column}.png'))
    if not close:
        render(4, len(rows), file)
    return files


def inked(old):
    """A paint for the picture, with its back in bright red: the game shows a face from one side only."""
    m = old.copy() if old else material('none', (.8, .8, .8, 1))
    m.use_nodes = True
    nodes, links = m.node_tree.nodes, m.node_tree.links
    end = next(n for n in nodes if n.type == 'OUTPUT_MATERIAL' and n.is_active_output)
    back, red, mix = nodes.new('ShaderNodeNewGeometry'), nodes.new('ShaderNodeEmission'), nodes.new('ShaderNodeMixShader')
    red.inputs['Color'].default_value = (1, 0, 0, 1)
    links.new(back.outputs['Backfacing'], mix.inputs['Fac'])
    links.new(end.inputs['Surface'].links[0].from_socket, mix.inputs[1])
    links.new(red.outputs[0], mix.inputs[2])
    links.new(mix.outputs[0], end.inputs['Surface'])
    return m


def dress(ob, mesh, used, stuffs, looks):
    """Each stuff of the new colours shines here about as it does in the game."""
    for i, slot in enumerate(used):
        mesh.materials[i] = inked(ob.material_slots[slot].material if slot < len(ob.material_slots) else None)
    first = len(used)
    faces = [(p, int(mesh.uv_layers['UVMap'].data[p.loop_start].uv.x + .5)) for p in mesh.polygons if p.material_index == first]
    for k, stuff in enumerate(stuffs):
        look = looks[stuff.split('/')[0]]
        m = inked(material(stuff, (1, 1, 1, 1), look.get('rough', .5), 1.0 if look.get('metal') else 0.0, True))
        if k:
            mesh.materials.append(m)
        else:
            mesh.materials[first] = m
    for p, k in faces:
        p.material_index = first + k


def bounds(points):
    return [Vector([f(p[i] for p in points) for i in range(3)]) for f in (min, max)]


def budget(size):
    """How many triangles a prop of this size (metres) may have."""
    longest = max(size)
    return 6000 if longest < .15 else 14000 if longest < .5 else 26000 if longest < 1.3 else 40000 if longest < 3 else 90000


# Parts that may stand further out of their old box, in millimetres, and why. A drawing must not outgrow what hands, walls and
# floors meet, so each one here needs something in the game that knows its new shape.
BEYOND = {
    # The light board is a flat plank. A real one has both ends bent up, so they stand 28 mm over the old box. On the PC the
    # solid board is made from the drawing (_shape_ends in godot/behaviours/skateboard.gd), and so is where a hand holds it.
    'skateboard': 30,
    # The cords go round the bars of the washing line. The bars are solid themselves, and each cord hangs within 4 cm of its old box.
    **{f'clothesline wire {i}': 90 for i in (1, 2, 3)},
}


def judge(ob, made):
    """What a tool can see of a drawing: (facts, problems)."""
    problems, facts = [], {'triangles': 0, 'pieces': {}}
    everything, was = [], []
    for piece, mesh, used, stuffs, _ in made:
        into = piece.matrix_local if piece is not ob else None
        old, new = [v.co for v in piece.data.vertices], [v.co for v in mesh.vertices]
        a, b = bounds(old), bounds(new)
        off = max(abs(x[i] - y[i]) for x, y in zip(a, b) for i in range(3)) * 1000
        count = sum(len(p.vertices) - 2 for p in mesh.polygons)
        facts['triangles'] += count
        facts['pieces'][piece.name] = {'triangles': count, 'off_mm': round(off, 1), 'new_stuffs': stuffs}
        if len(made) > 1 and count <= len(used):
            problems.append(f'{piece.name} got no shape')
        elif len(made) > 1 and off > max(6, (a[1] - a[0]).length * 40):
            problems.append(f'{piece.name} is {off:.0f} mm off its old box')
        if piece.get('button'):         # fingers, thrown things and scripts meet a button where the old one had its face
            out = -Vector(piece['button'][:3]).normalized()
            face = (max(p.dot(out) for p in new) - max(p.dot(out) for p in old)) * 1000
            if abs(face) > 2.5:
                problems.append(f'the face of {piece.name} is {face:+.1f} mm from the old one, where it is pressed')
        everything += [into @ p if into else p for p in new]
        was += [into @ p if into else p for p in old]
    a, b = bounds(was), bounds(everything)
    size = a[1] - a[0]
    facts['old_box_mm'], facts['new_box_mm'] = ([[round(x * 1000, 1) for x in c] for c in box] for box in (a, b))
    out = max(max(a[0][i] - b[0][i], b[1][i] - a[1][i]) for i in range(3)) * 1000
    short = max(max(b[0][i] - a[0][i], a[1][i] - b[1][i]) for i in range(3)) * 1000
    facts['outside_mm'], facts['short_mm'] = round(max(out, 0), 1), round(max(short, 0), 1)
    slack = max(2.5, size.length * 12)
    if out > max(slack, BEYOND.get(ob.name, 0)):
        problems.append(f'{out:.1f} mm outside the old box')
    if short > slack:
        problems.append(f'{short:.1f} mm smaller than the old box')
    if facts['triangles'] > budget(size):
        problems.append(f"{facts['triangles']} triangles, {budget(size)} is the most for its size")
    return facts, problems


def measure(whole):
    """The loose pieces of an old shape: how many faces, the box in millimetres, and the paint."""
    for piece in whole.pieces:
        bm = bmesh.new()
        bm.from_mesh(piece.ob.data)
        for v in bm.verts:
            v.co = piece.back @ v.co
        bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=.02)
        seen, lines = set(), []
        for first in bm.faces:
            if first in seen:
                continue
            island = [first]
            seen.add(first)
            for f in island:
                for other in (g for e in f.edges for g in e.link_faces if g not in seen):
                    seen.add(other)
                    island.append(other)
            box = bounds([v.co for f in island for v in f.verts])
            lines.append(((box[1] - box[0]).length, f"  {' '.join(f'{x:.0f}' for x in box[0])}  to  {' '.join(f'{x:.0f}' for x in box[1])}   "
                          f"{len(island)} faces  {piece.paints[piece.used.index(first.material_index)][:40]}"))
        bm.free()
        lines.sort(key=lambda x: -x[0])
        print(f'PART {piece.ob.name}: {len(lines)} loose pieces' + (', the 60 biggest' if len(lines) > 60 else ''))
        for _, line in lines[:60]:
            print('PART' + line)


def main(argv):
    mode, room, wanted, folder = argv[0], argv[1], argv[2].split('|'), Path(argv[3])
    modules = [m for m in argv[4].split('|') if m] if len(argv) > 4 else None
    near = [float(x) for x in argv[5].split(',')] if len(argv) > 5 and argv[5] != '-' else None
    spec = json.loads((ROOT / 'out' / 'rooms' / room / 'spec.json').read_text(encoding='utf-8'))
    pc_props.load(modules)
    parts = {o.name: o for s in bpy.data.scenes for o in s.objects if o.type == 'MESH'}
    looks = json.loads((ROOT / 'rooms' / 'stuff.json').read_text(encoding='utf-8'))['stuffs']
    scene, cam = stage()
    for item in wanted:
        label, name = item.split('=')
        ob = parts.get(name)
        if ob is None:
            print('LOOK', label, 'is not in', room)
            continue
        entry = next((p for p in spec['props'] if p['name'] == name), {})
        try:
            made = pc_edges.drawn(ob, spec) if mode in ('both', 'check') else None
            facts, problems = judge(ob, made) if made else ({}, ['it has no drawing'] if mode in ('both', 'check') else [])
            strange = {s for piece in made or () for s in piece[3] if s.split('/')[0] not in looks}
            if strange:
                problems.append(f'no such stuff: {sorted(strange)}')
        except Exception as error:      # one mistake must not hide the other props of the room
            import traceback
            at = [f'{Path(f.filename).name}:{f.lineno}' for f in traceback.extract_tb(error.__traceback__)][-3:]
            made, facts, problems, strange = None, {}, [f'{type(error).__name__}: {error} at {" ".join(at)}'], set()
        facts = {'label': label, 'part': f'{room}/{name}', **facts, 'problems': problems}
        if mode == 'check':
            print('LOOK', json.dumps(facts))
            continue
        loose = {s['name'] for s in entry.get('split', [])}
        moving = [o for o in ob.children if o.type == 'MESH' and o.name in loose]
        others = [o for o in ob.children if o.type == 'MESH' and o.name not in loose]
        model = entry.get('source', {}).get('model')
        frame = pc_props.kit.model_frame(entry, pc_edges.MODELS / json.loads((pc_edges.MODELS / 'models.json').read_text(encoding='utf-8'))[model]['file']) if model else None
        whole = pc_props.kit.Prop(ob, entry, frame, moving=moving)
        if mode == 'parts':
            print(f"PART {label}: box {' '.join(f'{x:.0f}' for x in whole.lo)}  to  {' '.join(f'{x:.0f}' for x in whole.hi)}, paints {whole.paints}")
            measure(whole)
            continue
        facts.update(old_faces=sum(len(p.ob.data.polygons) for p in whole.pieces), paints=whole.paints)
        if entry.get('split'):
            facts['moving_parts'] = [o.name for o in moving]
        if others:
            facts['room_adds'] = [o.name for o in others]
        box = bounds([p.matrix_local @ v.co if p is not ob else v.co for p in (ob, *ob.children) if p.type == 'MESH' for v in p.data.vertices])
        facts.setdefault('old_box_mm', [[round(x * 1000, 1) for x in c] for c in box])
        if near:                          # millimetres of the drawing's own frame
            drawing = whole.pieces[0].frame
            middle, r = drawing @ Vector(near[:3]), near[3] / 1000
            box = [middle - Vector((r, r, r)) * .577, middle + Vector((r, r, r)) * .577]
        folder.mkdir(parents=True, exist_ok=True)
        here = Matrix()
        rest = [(o.data, o.matrix_local) for o in others]
        rows, names = [[(o.data, here if o is ob else o.matrix_local) for o in (ob, *moving)] + rest], ['old']
        if moving and mode == 'old':
            rows.append([(ob.data, here)])
            names.append('old, without its moving parts')
        if made and not strange:
            for piece in made:
                dress(*piece[:4], looks)
            rows.append([(p[1], here if p[0] is ob else p[0].matrix_local) for p in made] + rest)
            names.append('new')
            if len(made) > 1:
                rows.append([(made[0][1], here)])
                names.append('new, without its moving parts')
                rows.append([(p[1], p[0].matrix_local) for p in made[1:]])
                names.append('new, only its moving parts')
        file = folder / (label.replace('/', '-').replace(' ', '_') + '.png')
        print('LOOK', json.dumps({**facts, 'shots': shoot(scene, cam, rows, box, file, bool(near)), 'rows': names}))


if __name__ == '__main__':
    main(sys.argv[sys.argv.index('--') + 1:])
