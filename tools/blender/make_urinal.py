"""Original CC0 wall-hung urinal. Run blender -b -P tools/blender/make_urinal.py.

The origin is on the finished wall at floor level. Dimensions are in mm.
The same casting is used in the room studies and in the playable room.
"""
import sys
from math import cos, sin, tau, sqrt
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector


def finish(name, rgb, metallic=0.0):
    mat = bpy.data.materials.get(name)
    if mat is None:
        mat = bpy.data.materials.new(name)
        colour = tuple((int(rgb[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4)) + (1,)
        mat.diffuse_color = colour
        mat.use_nodes = True
        shader = next(n for n in mat.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
        shader.inputs['Base Color'].default_value = colour
        shader.inputs['Roughness'].default_value = .24
        shader.inputs['Metallic'].default_value = metallic
    return mat


def part(collection, name, vertices, faces, mat):
    data = bpy.data.meshes.new(name)
    data.from_pydata([Vector(p) * .001 for p in vertices], [], faces)
    assert not data.validate(), name
    data.materials.append(mat)
    obj = bpy.data.objects.new(name, data)
    collection.objects.link(obj)
    return obj


def casting(collection, game):
    # Each row follows the right half of a closed loop, from the back to
    # the nose. Rise up the outside, roll over the lip and return inside.
    # The high back, both shields and the bowl share every seam.
    rows = []

    def row(*points):
        assert len(points) == 13
        rows.append([(x, -d, z) for x, d, z in points] +
                    [(-x, -d, z) for x, d, z in points[-2:0:-1]])

    def bowl(z, radius, rear, front):
        mid = (rear + front) / 2
        row(*[(radius * sin(tau * i / 24), mid - (mid - rear) * cos(tau * i / 24), z)
              for i in range(13)])

    bowl(350, 77, 14, 212)
    bowl(360, 108, 0, 254)
    row((0,0,430),(77,0,430),(131,0,430),(147,18,430),(150,52,430),
        (151,101,432),(154,150,438),(156,194,443),(151,237,450),
        (130,280,462),(100,314,476),(53,336,482),(0,341,483))
    row((0,0,552),(109,0,552),(165,0,552),(180,16,552),(181,72,552),
        (185,130,552),(190,192,552),(194,247,552),(191,300,551),
        (175,344,549),(132,382,550),(70,400,551),(0,404,552))
    row((0,0,1096),(110,0,1096),(165,0,1095),(183,14,1091),(185,90,1085),
        (189,142,1044),(193,165,874),(200,187,693),(209,251,603),
        (202,326,578),(156,381,577),(83,409,577),(0,416,577))
    row((0,0,1150),(115,0,1150),(168,0,1150),(188,14,1150),(191,103,1148),
        (194,179,1110),(198,201,902),(206,225,718),(212,276,637),
        (206,339,606),(158,393,605),(84,416,605),(0,422,605))
    row((0,106,1150),(116,106,1150),(166,109,1150),(188,124,1148),(191,167,1136),
        (192,197,1096),(196,218,900),(203,242,723),(209,292,643),
        (200,347,616),(151,394,614),(82,416,614),(0,421,614))
    row((0,133,1138),(110,133,1138),(148,137,1138),(157,147,1135),(161,169,1125),
        (162,199,1090),(164,218,899),(169,243,718),(175,287,637),
        (169,330,612),(131,367,611),(72,386,611),(0,391,611))
    row((0,132,1107),(110,132,1107),(136,136,1107),(148,149,1106),(151,163,1097),
        (153,183,1051),(156,199,884),(159,222,714),(164,269,625),
        (162,315,600),(126,350,599),(70,374,599),(0,378,599))
    # The underside of the wash rim turns back into the recessed wash face.
    row((0,86,1098),(89,89,1098),(123,97,1098),(142,118,1087),(148,141,1063),
        (150,153,998),(151,170,838),(153,192,682),(158,239,601),
        (151,296,574),(116,340,566),(64,360,565),(0,364,565))
    row((0,79,1050),(76,82,1050),(116,93,1048),(136,114,1022),(143,128,965),
        (146,136,865),(147,143,735),(147,160,624),(149,209,563),
        (132,274,542),(97,311,538),(55,332,538),(0,336,538))
    row((0,94,593),(44,95,593),(82,100,590),(109,111,589),(127,126,582),
        (135,139,570),(139,155,553),(139,182,544),(132,221,535),
        (104,258,521),(74,281,514),(39,295,511),(0,298,510))
    row((0,101,529),(35,103,529),(67,110,528),(91,120,526),(107,135,524),
        (117,152,521),(120,177,518),(119,202,514),(108,230,510),
        (88,255,507),(62,275,505),(32,287,504),(0,291,504))
    bowl(493, 99, 111, 281)
    bowl(476, 65, 135, 265)
    bowl(470, 48, 152, 248)
    bowl(458, 45, 155, 245)
    bowl(454, 40, 160, 240)
    n = len(rows[0])
    vertices = [v for r in rows for v in r]
    faces = [tuple(range(n)), tuple(reversed(range(len(vertices) - n, len(vertices))))]
    for start in range(0, len(vertices) - n, n):
        for i in range(n):
            a, b = start + i, start + (i + 1) % n
            faces.append((a, a + n, b + n, b))
    obj = part(collection, 'Urinal porcelain', vertices, faces, finish('Glazed porcelain', 'D4D5F5'))
    sub = obj.modifiers.new('Round the casting', 'SUBSURF')
    sub.levels = sub.render_levels = 2
    if game:
        # Reduce the broad faces first. Coarse subdivision alone leaves
        # false crease lines in the bowl when the game bakes the ink.
        reduce = obj.modifiers.new('Lightweight shell', 'DECIMATE')
        reduce.ratio = .16
        reduce.use_collapse_triangulate = True
        reduce.use_symmetry = True
        reduce.symmetry_axis = 'X'
    graph = bpy.context.evaluated_depsgraph_get()
    result = bpy.data.meshes.new_from_object(obj.evaluated_get(graph))
    obj.modifiers.clear()
    old, obj.data = obj.data, result
    bpy.data.meshes.remove(old)
    result.shade_smooth()
    bm = bmesh.new()
    bm.from_mesh(result)
    assert all(e.is_contiguous for e in bm.edges) and bm.calc_volume(signed=True) > 0
    bm.free()
    return obj


def build(collection, game=False):
    shell = casting(collection, game)
    chrome = finish('Polished fittings', 'AAA7C2', .66)
    shadow = finish('Drain recess', '423A54')

    def turn(name, at, profile, axis=(0, 0, 1), sides=12, mat=chrome):
        rot = Vector(axis).to_track_quat('Z', 'Y')
        vertices = [Vector(at) + rot @ Vector((r * cos(tau * i / sides), r * sin(tau * i / sides), z))
                    for z, r in profile for i in range(sides)]
        end = len(vertices)
        faces = [tuple(reversed(range(sides))), tuple(range(end - sides, end))]
        for start in range(0, end - sides, sides):
            for i in range(sides):
                a, b = start + i, start + (i + 1) % sides
                faces.append((a, b, b + sides, a + sides))
        data = part(collection, name, vertices, faces, mat).data
        data.shade_smooth()
        data.set_sharp_from_angle(angle=.78)

    # Strainer sits inside the sump. The gaps between its ribs are open.
    drain = (0, -200, 0)
    turn('Drain ferrule', drain, [(452,39),(465,44),(468,43),(468,36),(459,35)], sides=24)
    turn('Drain recess', drain, [(458,35),(461,35)], sides=24, mat=shadow)
    for x in range(-24, 25, 12):
        half = sqrt(38**2 - x**2)
        turn('Drain grate', (x,-200,464), [(-half,3.5),(half,3.5)], (0,1,0), 6)

    # The wall supply enters behind the valve. A tailpiece connects the
    # valve to the inlet above the covered rinse channel.
    # The game's structural wall is 32 mm behind the finished tile. Run
    # the supply and mounting studs through the facing to meet that wall.
    supply = [(0,44),(8,44),(14,32),(14,19),(66,19)]
    if game:
        supply = [(-32,19),(0,19)] + supply
        for x in (-94, 94):
            turn('Chrome mounting stud', (x,0,975), [(-32,11),(5,11)], (0,-1,0), 8)
    turn('Chrome supply', (0,0,1360), supply, (0,-1,0), 16)
    turn('Chrome flush pipe', (0,-69,0), [(1140,36),(1157,36),(1163,28),(1175,28),
         (1175,17),(1245,17),(1245,23),(1256,23),(1256,18),(1302,18)], sides=16)
    turn('Chrome flush valve', (0,-69,0), [(1290,24),(1305,31),(1346,31),(1364,42),
         (1374,42),(1374,47),(1386,47),(1398,36),(1402,20)], sides=16)
    turn('Chrome lever collar', (20,-69,1325), [(0,19),(23,19),(23,14),(31,14)], (1,0,0))
    turn('Chrome flush handle', (48,-69,1325), [(0,8),(55,8),(78,13),(87,13),(93,8)], (1,-.19,.22))
    return shell


if __name__ == '__main__':
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    from make_hero_models import clear_scene, export_glb
    clear_scene()
    build(bpy.context.scene.collection, game=True)
    export_glb('urinal.glb')
