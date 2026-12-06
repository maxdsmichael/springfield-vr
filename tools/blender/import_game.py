"""Imports the house from your own copy of the game into out/game.blend, which every room build starts from.

Run by tools/build.py:
    blender -b --python tools/blender/import_game.py -- <game file> out/game.blend

What it reads today: an FBX export of the house interior, as one mesh with the game's 64x64 colour
palette and picture textures. Reading the game's own house archive (zone13.str, found and copied by
tools/setup.py) is the next step, see docs/game-files.md. When that lands, this script grows a second
reader and the room specs stay the same.
"""
import os
import sys

import bpy


def main() -> None:
    source, out = map(os.path.abspath, sys.argv[sys.argv.index('--') + 1:][:2])
    if source.lower().endswith('.str'):
        print("ERROR reading the game's zone13.str is not finished yet (docs/game-files.md)."
              ' Until it is, set an FBX export of the house with tools/setup.py.')
        sys.exit(1)
    if not source.lower().endswith('.fbx'):
        print('ERROR not a file this importer knows:', source)
        sys.exit(1)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=source)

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
