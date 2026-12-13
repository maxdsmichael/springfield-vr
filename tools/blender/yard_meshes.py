"""Small, opaque garden meshes built from room specs."""
import math
import random

import bmesh
import bpy
from mathutils import Vector


def mesh(name, b, materials):
    bmesh.ops.recalc_face_normals(b, faces=list(b.faces))
    result = bpy.data.meshes.new(name)
    b.to_mesh(result)
    b.free()
    for material in materials:
        result.materials.append(material)
    return result


def tube(b, path, sides=8):
    """A taper or a rope swept around a polyline. Each point gives its radius."""
    rings = []
    points = [Vector(p) for p, _ in path]
    for i, (point, (_, radius)) in enumerate(zip(points, path)):
        direction = (points[min(i + 1, len(points) - 1)] - points[max(0, i - 1)]).normalized()
        # Keep the same reference axis throughout the sweep, so the rings don't twist.
        ref = Vector((0, 0, 1)) if abs((points[-1] - points[0]).normalized().z) < .8 else Vector((0, 1, 0))
        u = direction.cross(ref).normalized()
        if not u.length:
            u = direction.orthogonal().normalized()
        v = direction.cross(u)
        rings.append([b.verts.new(point + radius * (u * math.cos(k * math.tau / sides) +
                                                      v * math.sin(k * math.tau / sides))) for k in range(sides)])
    b.faces.new(rings[0][::-1])
    for a, c in zip(rings, rings[1:]):
        for i in range(sides):
            j = (i + 1) % sides
            b.faces.new([a[i], a[j], c[j], c[i]])
    b.faces.new(rings[-1])


def crown_cluster(b, centre, radii, rng, colour, rings=6, sides=11):
    """A rounded opaque lobe with a softly uneven silhouette."""
    sphere = bmesh.ops.create_uvsphere(b, u_segments=sides, v_segments=rings, radius=1)
    for v in sphere['verts']:
        v.co = Vector(centre) + Vector([c * r * rng.uniform(.93, 1.07) for c, r in zip(v.co, radii)])
        for f in v.link_faces:
            f.material_index = colour
            f.smooth = True


def tree_branches(w, d, base):
    return [
        [([0, 0, -.06], .075 * w), ([-.018 * w, 0, base * .65], .047 * w),
         ([.025 * w, .02 * d, base * 1.28], .025 * w)],
        [([0, 0, base * .64], .04 * w), ([-.12 * w, .035 * d, base * .83], .027 * w),
         ([-.31 * w, .12 * d, base * 1.2], .012 * w)],
        [([0, 0, base * .76], .035 * w), ([.14 * w, -.07 * d, base * .93], .024 * w),
         ([.28 * w, -.17 * d, base * 1.2], .009 * w)],
    ]


def build_planting(scene, plant, materials, link):
    name = plant['name']
    rng = random.Random(name)
    x, y = plant['at']
    w, d, h = plant['size']
    bottom = plant.get('bottom', 0)
    leafy = bmesh.new()
    if 'bark' in plant:
        wood = bmesh.new()
        for path in plant.get('branches', tree_branches(w, d, bottom)):
            tube(wood, path)
        link(scene, name + ' trunk', mesh(name, wood, [materials[plant['bark']]]),
             (x, y, 0), kind='wall', tag='fixed', silhouette=True)
        # One high crown with layered lobes, leaving the trunk and the climbing face exposed.
        crown_cluster(leafy, (0, 0, bottom + .58 * h), (.36 * w, .37 * d, .41 * h), rng, 0, 7, 14)
        for i in range(9):
            a = math.tau * (i + rng.uniform(-.17, .17)) / 9
            crown_cluster(leafy, (.31 * w * math.cos(a), .30 * d * math.sin(a),
                                  bottom + h * rng.uniform(.29, .56)),
                          (.23 * w, .23 * d, h * rng.uniform(.28, .4)), rng, i % 3, 8, 14)
    else:
        end = Vector((*plant.get('to', (x, y)), 0)) - Vector((x, y, 0))
        count = max(1, math.ceil(end.length / (min(w, d) * .68)))
        for i in range(count + 1 if end.length else 1):
            p = end * i / count
            if plant.get('skyline'):
                # Seen through most windows. Put detail on the skyline
                # instead of spending it on lobes hidden in the middle.
                height = h * rng.uniform(.83, 1.08)
                crown_cluster(leafy, (p.x, p.y, bottom + .37 * height),
                              (.57 * w, .56 * d, .49 * height), rng, 0, 4, 9)
                for side, colour in ((-1, 2), (1, 1)):
                    q = p + end.normalized() * (side * .22 * min(w, d))
                    crown_cluster(leafy, (q.x, q.y, bottom + height * rng.uniform(.55, .71)),
                                  (.32 * w, .34 * d, .31 * height), rng, colour, 4, 7)
                continue
            crown_cluster(leafy, (p.x, p.y, bottom + .38 * h), (.52 * w, .5 * d, .47 * h), rng, 0)
            for j, (dx, dy, dz) in enumerate(((-.26, .12, .62), (.24, .07, .59), (.03, -.22, .45))):
                crown_cluster(leafy, (p.x + dx * w, p.y + dy * d, bottom + dz * h),
                              (.33 * w, .33 * d, .31 * h), rng, j)
    link(scene, name, mesh(name, leafy, [materials[c] for c in plant['foliage']]), (x, y, 0),
         kind='trim', tag='fixed', decoration=True, silhouette=True)


def build_hammock(scene, shape, materials, link):
    start, end = map(Vector, shape['ends'])
    span = end - start
    across = Vector((-span.y, span.x, 0)).normalized()
    sag, width = shape['sag'], shape['width']

    def point(t, side):
        bow = 4 * t * (1 - t)
        return start.lerp(end, t) + across * (side * width / 2 * bow) + Vector((0, 0, bow * (.18 * side * side - sag)))

    cloth = bmesh.new()
    ropes = bmesh.new()
    segments, strips = 12, 7
    rows = []
    for i in range(segments + 1):
        t = .16 + .68 * i / segments
        rows.append([cloth.verts.new(point(t, 2 * j / strips - 1)) for j in range(strips + 1)])
    for a, b in zip(rows, rows[1:]):
        for j in range(strips):
            cloth.faces.new([a[j], b[j], b[j + 1], a[j + 1]]).material_index = j % len(shape['fabric'])
    # The fabric has two faces for the view from below or beside it, with cord along its edges.
    bmesh.ops.solidify(cloth, geom=list(cloth.faces), thickness=.014)
    for side in (-1, 1):
        tube(ropes, [(point(i / 16, side), .014) for i in range(17)], sides=6)
    for t0, t1 in ((0, .16), (1, .84)):
        for side in (-.6, 0, .6):
            tube(ropes, [(point(t0, 0), .011), (point(t1, side), .011)], sides=6)
    name = shape['name']
    seat = point(.5, 0)
    stand = seat + across * (width / 2 + .45)
    stand.z = 0
    link(scene, name + ' cords', mesh(name + ' cords', ropes, [materials[shape['rope']]]),
         kind='trim', tag='fixed', decoration=True, silhouette=True)
    link(scene, name, mesh(name, cloth, [materials[c] for c in shape['fabric']]),
         kind='trim', tag='fixed', behaviour='hammock', silhouette=True,
         hammock_seat=list(seat) + list(stand))
