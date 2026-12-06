"""Imports the house from your own copy of the game into out/game.blend, which every room build starts from.

Run by tools/build.py:
    blender -b --python tools/blender/import_game.py -- <game file> out/game.blend

"""
import json
import os
import sys
from pathlib import Path

import bpy


def import_ps3(source, folder):
    sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
    from ps3_house import Mesh, house_geometries, read_geometry

    source_mesh = Mesh()
    for geometry in house_geometries(source):
        read_geometry(source_mesh, geometry)
    # Discard vertices used only by game lighting decals. Loose points would
    # otherwise look like selectable furniture parts to the room builder.
    used = sorted({v for face in source_mesh.faces for v in face})
    index = {old: new for new, old in enumerate(used)}
    mesh = bpy.data.meshes.new('Game props')
    mesh.from_pydata([source_mesh.vertices[v] for v in used], [],
                     [tuple(index[v] for v in face) for face in source_mesh.faces])
    image_files = json.loads((folder / 'images.json').read_text(encoding='utf-8'))
    for name in source_mesh.slots:
        mat = bpy.data.materials.new(name or 'Plain')
        mat.use_nodes = True
        if name:
            texture = image_files[name]
            image = bpy.data.images.load(str(folder / texture['file']))
            image.name = name
            image.pack()
            node = mat.node_tree.nodes.new('ShaderNodeTexImage')
            node.image = image
            shader = mat.node_tree.nodes.get('Principled BSDF')
            mat.node_tree.links.new(node.outputs['Color'], shader.inputs['Base Color'])
            if texture['alpha']:
                mat.node_tree.links.new(node.outputs['Alpha'], shader.inputs['Alpha'])
        mesh.materials.append(mat)
    mesh.polygons.foreach_set('material_index', source_mesh.materials)
    uv = mesh.uv_layers.new(name='UVMap')
    uv.data.foreach_set('uv', [n for face in source_mesh.faces for vert in face for n in source_mesh.uv[vert]])
    mesh.update()
    bpy.context.collection.objects.link(bpy.data.objects.new('Game props', mesh))


def main() -> None:
    args = sys.argv[sys.argv.index('--') + 1:]
    source, out = map(os.path.abspath, args[:2])
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if source.lower().endswith('.str') and len(args) == 3:
        import_ps3(source, Path(args[2]))
    elif source.lower().endswith('.fbx'):
        bpy.ops.import_scene.fbx(filepath=source)
    else:
        print('ERROR not a file this importer knows:', source)
        sys.exit(1)

    # The structure is coloured by UVs pointing into a 64x64 palette. Smooth filtering would bleed
    # neighbouring swatches into each other, so every texture is read pixel-sharp.
    for m in bpy.data.materials:
        for n in (m.node_tree.nodes if m.node_tree else []):
            if n.type == 'TEX_IMAGE':
                n.interpolation = 'Closest'
            if n.type == 'BSDF_PRINCIPLED':
                n.inputs['Roughness'].default_value = 1.0
                n.inputs['Metallic'].default_value = 0.0

    meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH']
    if len(meshes) != 1:
        print('ERROR expected the house as one mesh, found', len(meshes))
        sys.exit(1)
    triangles = sum(len(p.vertices) - 2 for p in meshes[0].data.polygons)
    bpy.ops.file.pack_all()
    os.makedirs(os.path.dirname(out), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=out)
    print('IMPORTED', os.path.basename(source), triangles, 'triangles')


main()
