"""Original CC0 dining room props. Run blender -b --python tools/blender/make_dining.py."""
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).parent))
from make_hero_models import add_box, clear_scene, export_glb, lathe, make_mat, sweep_tube


def save(name, bm, colours):
    clear_scene()
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    mesh = bpy.data.meshes.new(name)
    for i, colour in enumerate(colours):
        mesh.materials.append(make_mat(f'{name} {i}', colour))
    bm.to_mesh(mesh)
    bm.free()
    bpy.context.scene.collection.objects.link(bpy.data.objects.new(name, mesh))
    export_glb(name + '.glb')


def plate():
    bm = bmesh.new()
    # The stripe shares the rim's faces. A second disc here flickers at a distance.
    lathe(bm, [(0, .003), (.058, .003), (.060, 0), (.065, 0), (.067, .003),
               (.080, .004), (.110, .016), (.115, .019), (.115, .023),
               (.112, .025), (.107, .024), (.099, .021), (.083, .011),
               (.075, .009), (0, .009)], Vector(), sides=28)
    for f in bm.faces:
        p = f.calc_center_median()
        if p.z > .022:
            f.material_index = 1
    save('dessert_plate', bm, ['#FFF7DF', '#268F97'])


def display_plate():
    bm = bmesh.new()
    lathe(bm, [(0, .004), (.064, .004), (.067, 0), (.074, 0), (.077, .006),
               (.099, .010), (.132, .035), (.135, .039), (.131, .042),
               (.121, .040), (.115, .036), (.109, .031), (.087, .013),
               (.057, .013), (.018, .013), (0, .013)], Vector(), sides=48)
    # Paint the flower into the flat centre, with the same teal as the place settings.
    for face in bm.faces:
        p = face.calc_center_median()
        if p.z > .039:
            face.material_index = 1
        elif .031 < p.z < .036:
            face.material_index = 2
        elif abs(p.z - .013) < .0001:
            r = p.xy.length
            face.material_index = 2 if r < .018 else 1 if r < .057 else 0
    upright = Matrix.Rotation(math.pi / 2, 3, 'Y')
    for v in bm.verts:
        if abs(v.co.xy.length - .057) < .0001:
            v.co.xy *= 1 + .34 * math.cos(8 * math.atan2(v.co.y, v.co.x))
        v.co = upright @ v.co
    save('display_plate', bm, ['#FFF7DF', '#268F97', '#E99D34'])


def spoon():
    bm = bmesh.new()
    lathe(bm, [(0, 0), (.009, .001), (.016, .005), (.020, .011),
               (.019, .013), (.015, .008), (.008, .004), (0, .003)],
          Vector((0, .054, 0)), sides=16, scale_xy=(1, 1.45))
    # The neck rises to meet the bowl. The broad, low end rests on the cloth.
    bowl_verts = len(bm.verts)
    path = [(.030, .010, .004), (.012, .013, .004), (-.030, .009, .005),
            (-.065, .004, .008), (-.076, .003, .009), (-.082, .003, .006)]
    sweep_tube(bm, [Vector((0, y, z)) for y, z, r in path],
               [r for y, z, r in path], sides=10, cap_start=True, cap_end=True)
    # Flatten just the handle to an oval cross section.
    bm.verts.ensure_lookup_table()
    for i, (_, z, _) in enumerate(path):
        for v in bm.verts[bowl_verts + i * 10:bowl_verts + (i + 1) * 10]:
            v.co.z = z + (v.co.z - z) / 3
    save('dessert_spoon', bm, ['#B7CFDF'])


def pie():
    bm = bmesh.new()
    lathe(bm, [(0, 0), (.106, 0), (.114, .004), (.135, .04), (.145, .045),
               (.145, .053), (.134, .053), (.135, .065), (.132, .071),
               (.126, .077), (.118, .080), (.110, .080), (.104, .077)],
          Vector(), sides=48)
    # Take the last ring before scalloping. The scallops overlap its radius in plan.
    top = list(bm.verts)[-48:]
    # Scallop the pastry. Keep its top almost level so the ink follows the outer rim only.
    for v in bm.verts:
        x, y, z = v.co
        if z > .060:
            wave = math.cos(12 * math.atan2(y, x))
            v.co.xy *= 1 + .022 * wave
    for f in bm.faces:
        if f.calc_center_median().z > .054:
            f.material_index = 2
    # Cut the lattice into one surface. Separate strips produce dozens of overlapping ink lines.
    bm.faces.new(top).material_index = 3
    axes = [Matrix.Rotation(math.radians(a), 3, 'Z') @ Vector((1, 0, 0)) for a in (35, 125)]
    for axis in axes:
        for cut in (-.093, -.066, -.038, -.012, .012, .038, .066, .093):
            faces = [f for f in bm.faces if f.material_index == 3]
            edges = {e for f in faces for e in f.edges}
            bmesh.ops.bisect_plane(bm, geom=faces + list(edges), plane_co=axis * cut, plane_no=axis)
    for f in bm.faces:
        if f.material_index == 3:
            p = f.calc_center_median()
            if all(.012 < abs(p.dot(a)) < .038 or .066 < abs(p.dot(a)) < .093 for a in axes):
                f.material_index = 1
    save('berry_pie', bm, ['#6888D4', '#C12849', '#E28B38', '#FFCA69'])


def plate_rack():
    bm = bmesh.new()
    # x points out of the wall. The shaped back and the two shelves form one fixed prop.
    arch = [(.46 * math.cos(math.pi * i / 24), .53 + .34 * math.sin(math.pi * i / 24))
            for i in range(25)]
    profile = [(-.46, .10), (.46, .10)] + arch
    back = [bm.verts.new((0, y, z)) for y, z in profile]
    front = [bm.verts.new((.024, y, z)) for y, z in profile]
    bm.faces.new(back)
    bm.faces.new(front)
    for i in range(len(profile)):
        bm.faces.new((back[i - 1], back[i], front[i], front[i - 1]))
    trim = [(-.46, .124)] + list(reversed(arch)) + [(.46, .124)]
    sweep_tube(bm, [Vector((.027, y, z)) for y, z in trim], [.021] * len(trim),
               sides=10, cap_start=True, cap_end=True, mat_idx=1)
    for z in [.14, .425]:
        add_box(bm, (.024, -.50, z - .036), (.195, .50, z), 1)
        add_box(bm, (.195, -.49, z - .023), (.200, .49, z - .012), 2)
    for y in [-.397, .397]:
        # Curved cut-away brackets beneath the bottom shelf.
        shape = [(.004, 0), (.044, 0), (.060, .039), (.090, .071),
                 (.154, .085), (.154, .104), (.004, .104)]
        side = [[bm.verts.new((x, end, z)) for x, z in shape] for end in [y - .021, y + .021]]
        for verts in side:
            bm.faces.new(verts).material_index = 1
        for i in range(len(shape)):
            bm.faces.new((side[0][i - 1], side[0][i], side[1][i], side[1][i - 1])).material_index = 1
    save('plate_rack', bm, ['#FFD59A', '#A85636', '#FDBA4F'])


def flowers():
    bm = bmesh.new()
    # A low ceramic vase with a band of cream glaze. The stems disappear into the soil.
    lathe(bm, [(0, 0), (.060, 0), (.068, .008), (.077, .073), (.078, .091),
               (.082, .130), (.088, .135), (.088, .15), (.073, .15), (.071, .136), (0, .136)],
          Vector(), sides=20)
    for f in bm.faces:
        if .073 < f.calc_center_median().z < .091:
            f.material_index = 1
        elif f.calc_center_median().xy.length < .060:
            f.material_index = 2
    for i in range(7):
        angle = i * math.tau / 6
        direction = Vector((math.cos(angle), math.sin(angle), 0))
        head = Vector((0, 0, .353)) if i == 6 else direction * .087 + Vector((0, 0, .25 + .038 * (i % 2)))
        normal = Vector((0, 0, 1)) if i == 6 else (direction + Vector((0, 0, .65))).normalized()
        sweep_tube(bm, [direction * .022 + Vector((0, 0, .129)), head],
                   [.005, .005], sides=8, cap_start=True, cap_end=True, mat_idx=3)
        # Each bloom is one closed, scalloped cup with a yellow heart.
        index = len(bm.verts)
        lathe(bm, [(0, -.013), (.024, -.006), (.047, .008), (.047, .019),
                   (.021, .014), (.017, .017), (.012, .024), (0, .026)],
              Vector(), sides=24, mat_idx=4 + i % 2)
        bm.verts.ensure_lookup_table()
        bloom = bm.verts[index:]
        for v in bloom:
            if v.co.xy.length > .04:
                v.co.xy *= 1 + .15 * math.cos(6 * math.atan2(v.co.y, v.co.x))
        for f in {f for v in bloom for f in v.link_faces}:
            if f.calc_center_median().z > .017:
                f.material_index = 6
        rotate = Vector((0, 0, 1)).rotation_difference(normal).to_matrix()
        for v in bloom:
            v.co = head + rotate @ v.co
    save('buffet_flowers', bm, ['#40989B', '#FFF1C5', '#7C4A36', '#408456', '#E53150', '#FF8050', '#FFDF58'])


def tray():
    bm = bmesh.new()
    # Leave a broad flat well under the whole service and a lip to grab around it.
    lathe(bm, [(0, 0), (.118, 0), (.133, .017), (.134, .023), (.130, .025),
               (.126, .024), (.115, .006), (0, .006)], Vector(),
          sides=40, scale_xy=(1, 2.25))
    for f in bm.faces:
        f.material_index = int(f.calc_center_median().z > .016)
    for end in [-1, 1]:
        path = [Vector((x, end * y, z)) for x, y, z in
                [(-.061, .259, .016), (-.06, .313, .036), (-.047, .327, .041),
                 (.047, .327, .041), (.06, .313, .036), (.061, .259, .016)]]
        sweep_tube(bm, path, [.008] * len(path), sides=8, cap_start=True, cap_end=True)
    save('tea_tray', bm, ['#BC763C', '#FFCA54'])


def valance():
    bm = bmesh.new()
    # Two shallow swags. The gold facing continues round the ends and across the underside.
    sections = []
    for i in range(33):
        x = i / 16 - 1
        z = .05 + .085 * (2 * abs(x) - 1) ** 2
        sections.append([bm.verts.new((x, y, h)) for y, h in
                         [(0, z), (.14, z), (.14, z + .025), (.14, .20), (0, .20)]])
    for a, b in zip(sections, sections[1:]):
        for j in range(len(a)):
            bm.faces.new((a[j - 1], b[j - 1], b[j], a[j])).material_index = int(j == 2)
    bm.faces.new(sections[0])
    bm.faces.new(sections[-1])
    save('dining_valance', bm, ['#FFDA65', '#EA9C3A'])


def high_chair():
    bm = bmesh.new()
    # Splayed legs and a foot rail. The tray is just below the dining table.
    for side in [-1, 1]:
        for end in [-1, 1]:
            path = [Vector((side * .199, .052 + end * .194, .006)),
                    Vector((side * .152, .055 + end * .126, .547))]
            sweep_tube(bm, path, [.021, .024], sides=10, cap_start=True, cap_end=True)
        add_box(bm, (side * .172 - .016, -.175, .534),
                (side * .172 + .016, .184, .687), 1)
    add_box(bm, (-.19, -.218, .29), (.19, -.078, .315), 1)
    add_box(bm, (-.193, -.132, .503), (.193, .209, .547), 0)
    add_box(bm, (-.152, -.127, .547), (.152, .158, .587), 2)
    arch = [(.197 * math.cos(math.pi * i / 22), .89 + .135 * math.sin(math.pi * i / 22))
            for i in range(23)]
    profile = [(-.197, .506), (.197, .506)] + arch
    vs = [[bm.verts.new((x, y, z)) for x, z in profile] for y in [.16, .214]]
    for row in vs:
        bm.faces.new(row).material_index = 1
    for i in range(len(profile)):
        bm.faces.new((vs[0][i-1], vs[0][i], vs[1][i], vs[1][i-1]))
    # The star is inlaid on the inside of the back.
    star = [((.088 if i % 2 == 0 else .043) * math.sin(math.pi * i / 5),
             .882 + (.088 if i % 2 == 0 else .043) * math.cos(math.pi * i / 5))
            for i in range(10)]
    a, b = [[bm.verts.new((x, y, z)) for x, z in star] for y in [.153, .168]]
    for row in [a, b]:
        bm.faces.new(row).material_index = 3
    for i in range(10):
        bm.faces.new((a[i - 1], a[i], b[i], b[i - 1])).material_index = 3
    lathe(bm, [(0, .685), (.228, .685), (.241, .695), (.241, .728),
               (.234, .734), (.221, .734), (.212, .72), (0, .72)],
          Vector((0, -.177, 0)), sides=28, scale_xy=(1, .615), mat_idx=2)
    save('high_chair', bm, ['#E06471', '#FF97A4', '#FFF0CA', '#FFCB36'])


def sugar_pot():
    bm = bmesh.new()
    lathe(bm, [(0, 0), (.045, 0), (.044, .013), (.074, .036), (.077, .062),
               (.061, .09), (.064, .095), (.069, .102), (.048, .117),
               (.012, .126), (.017, .135), (.014, .145), (0, .149)], Vector(), sides=20)
    for f in bm.faces:
        z = f.calc_center_median().z
        if z > .125 or .09 < z < .102 or .036 < z < .062:
            f.material_index = 1
    for side in [-1, 1]:
        path = [Vector((side * x, 0, z)) for x, z in
                [(.061, .081), (.084, .091), (.099, .082), (.095, .062), (.073, .049)]]
        sweep_tube(bm, path, [.007] * len(path), sides=8, cap_start=True, cap_end=True)
    save('sugar_pot', bm, ['#FFF3D9', '#348F91'])


if __name__ == '__main__':
    high_chair()
    sugar_pot()
    plate()
    display_plate()
    spoon()
    pie()
    plate_rack()
    flowers()
    tray()
    valance()
