"""Makes the kitchen's two hollow appliances, drawn from sizes (CC0, listed in models/models.json):

    models/dishwasher.glb   an under-counter dishwasher: a hollow steel tub in a cabinet, a control strip
                            with a button, a door that folds down, a spray arm, two wire racks
    models/oven.glb         the inside of an oven: a hollow enamel cavity open at the front, runners on
                            its side walls, a heating element on its floor, two wire racks

    blender -b --python tools/blender/make_kitchen_models.py

Both stand with their front toward -y, metres, the floor at z = 0. Each thing a room spec makes a part
of (the door, a rack, the button, the element) is its own loose piece, or a few, so the spec can take it
with "pieces". A wire rack is one joined lattice (and a basket one lattice for its floor and one for
each side), so a drawer's collision is a few boxes, open at the top: things lie in it.
"""
import os

import bmesh
import bpy
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
WIRE = 0.008   # how thick a rack's wires are


def material(name: str, hex_colour: str) -> bpy.types.Material:
    c = [int(hex_colour[i:i + 2], 16) / 255.0 for i in (1, 3, 5)]
    lin = [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    bsdf.inputs['Base Color'].default_value = (*lin, 1.0)
    bsdf.inputs['Roughness'].default_value = 1.0
    return m


class Model:
    def __init__(self, colours: dict):
        self.b = bmesh.new()
        self.names = list(colours)
        self.materials = [material(k, v) for k, v in colours.items()]

    def box(self, lo, hi, colour: str) -> None:
        lo, hi = Vector(lo), Vector(hi)
        made = bmesh.ops.create_cube(self.b, size=1.0)['verts']
        bmesh.ops.scale(self.b, vec=hi - lo, verts=made)
        bmesh.ops.translate(self.b, vec=(lo + hi) / 2, verts=made)
        for f in {f for v in made for f in v.link_faces}:
            f.material_index = self.names.index(colour)

    def lattice(self, origin, u: Vector, v: Vector, us: list, vs: list, solid, thick: float, colour: str) -> None:
        """One joined piece: a sheet `thick` deep lying in the plane of u and v, cut into cells at `us`
        and `vs`, with only the cells where solid(i, j) is true filled. Wires that cross share their
        corners, so the whole rack is one piece and not a pile of loose rods."""
        w = u.cross(v)
        origin = Vector(origin)
        corners = {}

        def corner(i, j, k):
            if (i, j, k) not in corners:
                corners[(i, j, k)] = self.b.verts.new(origin + u * us[i] + v * vs[j] + w * (thick * k))
            return corners[(i, j, k)]

        def filled(i, j):
            return 0 <= i < len(us) - 1 and 0 <= j < len(vs) - 1 and solid(i, j)

        index = self.names.index(colour)
        for i in range(len(us) - 1):
            for j in range(len(vs) - 1):
                if not filled(i, j):
                    continue
                quads = [[corner(i, j, 1), corner(i + 1, j, 1), corner(i + 1, j + 1, 1), corner(i, j + 1, 1)],
                         [corner(i, j, 0), corner(i, j + 1, 0), corner(i + 1, j + 1, 0), corner(i + 1, j, 0)]]
                for (di, dj), (a, c) in (((0, -1), ((i, j), (i + 1, j))), ((1, 0), ((i + 1, j), (i + 1, j + 1))),
                                         ((0, 1), ((i + 1, j + 1), (i, j + 1))), ((-1, 0), ((i, j + 1), (i, j)))):
                    if not filled(i + di, j + dj):   # an open side: its wall
                        quads.append([corner(*a, 0), corner(*c, 0), corner(*c, 1), corner(*a, 1)])
                for q in quads:
                    self.b.faces.new(q).material_index = index

    def export(self, name: str) -> None:
        bmesh.ops.recalc_face_normals(self.b, faces=self.b.faces)
        me = bpy.data.meshes.new(name)
        self.b.to_mesh(me)
        self.b.free()
        for m in self.materials:
            me.materials.append(m)
        for p in me.polygons:   # smooth, so the file keeps each piece's corners joined; the build marks the sharp edges again
            p.use_smooth = True
        for o in list(bpy.data.objects):
            bpy.data.objects.remove(o, do_unlink=True)
        bpy.context.scene.collection.objects.link(bpy.data.objects.new(name, me))
        bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, 'models', name + '.glb'), export_format='GLB', export_yup=True,
                                  export_cameras=False, export_lights=False)
        print('MADE models/%s.glb: %d faces' % (name, len(me.polygons)))


def wires(lo: float, hi: float, count: int) -> list:
    """Where `count` wires stand between lo and hi, the first and last at the ends: the cuts between
    wire and gap, so every even cell is a wire."""
    step = (hi - lo - WIRE) / (count - 1)
    cuts = []
    for i in range(count):
        cuts += [lo + i * step, lo + i * step + WIRE]
    return cuts


def rack(m: Model, lo, hi, colour: str, bars: int = 12) -> None:
    """A wire rack filling the box lo..hi: a flat grid of wires front to back in a frame, with one cross
    wire. If the box is taller than a wire, a fence of posts and a top rail stands on each side: a basket."""
    (x0, y0, z0), (x1, y1, z1) = lo, hi
    us, vs = wires(x0, x1, bars), wires(y0, y1, 3)
    m.lattice((0, 0, z0), X, Y, us, vs, lambda i, j: i % 2 == 0 or j % 2 == 0, WIRE, colour)
    if z1 - z0 <= WIRE * 2:
        return
    zs = [z0 + WIRE, z1 - WIRE, z1]

    def fence(i, j):
        return j == 1 or i % 2 == 0   # the top rail, and the posts
    posts_x, posts_y = wires(x0, x1, 7), wires(y0 + WIRE, y1 - WIRE, 6)
    m.lattice((0, y0 + WIRE, 0), X, Z, posts_x, zs, fence, WIRE, colour)   # front (u x v points to -y: the sheet lies between y0 and y0 + WIRE)
    m.lattice((0, y1, 0), X, Z, posts_x, zs, fence, WIRE, colour)          # back
    m.lattice((x0, 0, 0), Y, Z, posts_y, zs, fence, WIRE, colour)          # west (u x v points to +x)
    m.lattice((x1 - WIRE, 0, 0), Y, Z, posts_y, zs, fence, WIRE, colour)   # east


def dishwasher() -> None:
    """0.6 wide, 0.62 deep, 0.87 tall. Front at y = -0.31. The door is 25 mm thick, from z 0.11 to 0.745,
    and turns about its outer bottom edge to lie flat. The racks stand at z 0.16 and 0.47."""
    m = Model({'cabinet': '#7B83EB', 'steel': '#8D979E', 'wire': '#DCE4EA', 'handle': '#E8E4D8', 'kick': '#4A4F96', 'button': '#3F8FD9'})
    m.box((-0.30, -0.25, 0.0), (0.30, 0.31, 0.10), 'kick')                      # the plinth, set back under the door
    m.box((-0.30, -0.285, 0.10), (-0.27, 0.31, 0.87), 'cabinet')                # the cabinet's sides, top and back
    m.box((0.27, -0.285, 0.10), (0.30, 0.31, 0.87), 'cabinet')
    m.box((-0.27, -0.285, 0.84), (0.27, 0.31, 0.87), 'cabinet')
    m.box((-0.27, 0.28, 0.10), (0.27, 0.31, 0.84), 'cabinet')
    m.box((-0.27, -0.285, 0.10), (0.27, 0.28, 0.13), 'steel')                   # the tub's floor
    m.box((-0.27, -0.285, 0.13), (-0.262, 0.28, 0.84), 'steel')                 # and its steel lining: sides, back, roof
    m.box((0.262, -0.285, 0.13), (0.27, 0.28, 0.84), 'steel')
    m.box((-0.262, 0.272, 0.13), (0.262, 0.28, 0.84), 'steel')
    m.box((-0.262, -0.285, 0.832), (0.262, 0.272, 0.84), 'steel')
    m.box((-0.262, -0.27, 0.452), (-0.25, 0.27, 0.462), 'steel')                # the upper rack's runners
    m.box((0.25, -0.27, 0.452), (0.262, 0.27, 0.462), 'steel')
    m.box((-0.02, -0.02, 0.13), (0.02, 0.02, 0.146), 'wire')                    # the spray arm on its hub
    m.box((-0.20, -0.012, 0.146), (0.20, 0.012, 0.154), 'wire')
    m.box((-0.30, -0.31, 0.755), (0.30, -0.285, 0.87), 'cabinet')               # the control strip over the door
    m.box((0.18, -0.322, 0.795), (0.22, -0.31, 0.835), 'button')                # its button
    m.box((-0.295, -0.31, 0.11), (0.295, -0.285, 0.745), 'cabinet')             # the door,
    m.box((-0.20, -0.35, 0.655), (0.20, -0.332, 0.68), 'handle')                # its bar handle
    m.box((-0.20, -0.332, 0.655), (-0.18, -0.31, 0.68), 'handle')               # on two posts
    m.box((0.18, -0.332, 0.655), (0.20, -0.31, 0.68), 'handle')
    rack(m, (-0.255, -0.27, 0.16), (0.255, 0.26, 0.27), 'wire')                 # the lower rack, on the tub's floor rails
    m.box((-0.262, -0.27, 0.146), (-0.245, 0.27, 0.16), 'steel')
    m.box((0.245, -0.27, 0.146), (0.262, 0.27, 0.16), 'steel')
    rack(m, (-0.256, -0.27, 0.462), (0.256, 0.26, 0.56), 'wire')                  # the upper rack, on its runners
    m.export('dishwasher')


def oven() -> None:
    """The cavity: 0.62 wide, 0.50 deep, 0.52 tall, walls 20 mm, open toward -y. Two racks on runners."""
    m = Model({'enamel': '#2E2A33', 'runner': '#55505C', 'element': '#6A6470', 'wire': '#C9CED3'})
    m.box((-0.31, -0.25, 0.0), (0.31, 0.25, 0.02), 'enamel')        # floor
    m.box((-0.31, -0.25, 0.50), (0.31, 0.25, 0.52), 'enamel')       # roof
    m.box((-0.31, -0.25, 0.02), (-0.29, 0.25, 0.50), 'enamel')      # sides
    m.box((0.29, -0.25, 0.02), (0.31, 0.25, 0.50), 'enamel')
    m.box((-0.29, 0.23, 0.02), (0.29, 0.25, 0.50), 'enamel')        # back
    for z in (0.15, 0.30):                                          # a runner on each side wall under each rack
        m.box((-0.29, -0.23, z - 0.012), (-0.275, 0.23, z), 'runner')
        m.box((0.275, -0.23, z - 0.012), (0.29, 0.23, z), 'runner')
    us, vs = wires(-0.22, 0.22, 6), wires(-0.17, 0.19, 2)           # the element: a grid of bars just over the floor
    m.lattice((0, 0, 0.034), X, Y, us, vs, lambda i, j: i % 2 == 0 or j % 2 == 0, 0.01, 'element')
    m.box((-0.03, 0.19, 0.034), (0.03, 0.23, 0.044), 'element')     # and where it goes into the back wall
    for z in (0.15, 0.30):
        rack(m, (-0.285, -0.235, z), (0.285, 0.215, z + WIRE), 'wire', bars=14)
    m.export('oven')


dishwasher()
oven()
