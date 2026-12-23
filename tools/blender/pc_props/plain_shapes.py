"""The plain block, pole and disc that the rooms stretch into racks, crates, bars and wall plates, and the workbench top.

Such a shape serves a hundred things, so it gets no detail that belongs to one of them. It gets a true edge instead: the
same radius on every side, measured in the room, however far the room stretches the model.
"""
from math import atan2, ceil, cos, pi, radians, sin, tau

import bmesh
from mathutils import Matrix, Vector

from . import draw
from .kit import Prop, around


def life_size(p):
    """What comes next is drawn in the room's own millimetres, not in the model's. Answers the box of the model in them. The
    parts that a room glued on it (the legs of a chair, a handle) do not count: p.lo and p.hi would hold them too."""
    p.stand(turn=Matrix.Diagonal([1 / k for k in p.scale]))
    piece = p.pieces[0]
    model = piece.used[:piece.own]
    own = {i for f in piece.ob.data.polygons if f.material_index in model for i in f.vertices}
    return tuple(Vector([f(piece.points[i][a] for i in own) * p.scale[a] for a in range(3)]) for f in (min, max))


def edge(size, share=.01, least=1.5, most=3):
    """The radius of an edge, in the room: a share of the longest side, 1.5 mm on what fits in a hand and 3 mm on what is longer
    than a forearm. A thin plate has less, so that a third of its side stays flat."""
    return min(min(size) / 3, max(least, min(most, max(size) * share)))


def bend(r, faces=2):
    """An edge rounded to r, from the wall over to the top: pairs of (how far in, how far down). The faces touch a true arc, so
    the shape turns by less than 40 degrees at each line and the light runs over it. The first and the last pair lie on the
    wall and on the top, where the arc begins: they keep the light on these two even."""
    part = pi / 2 / (faces + 1)
    far = r / cos(part / 2)
    return [(0, r), *((r - far * cos(a), r - far * sin(a)) for a in (part * (k + .5) for k in range(faces + 1))), (r, 0)]


@draw('wall_box')
def block(p: Prop):
    """A block with soft edges and corners. Its six sides stay where they were, so two blocks still meet without a gap."""
    lo, hi = life_size(p)
    cloth = 'cloth' in (p.prop.get('surface'), p.prop.get('material'))         # a cot or a bag is stuffed, not sawn
    r = edge(hi - lo, .025, 5, 25) if cloth else edge(hi - lo)
    (_, back), (middle, _) = bend(r)[1:3]
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts:
        v.co *= hi - lo
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=back, segments=2, profile=(1 - middle / back) ** 2, affect='EDGES')
    bm.normal_update()
    sides = [f for f in bm.faces if max(abs(x) for x in f.normal) > .999]
    bmesh.ops.inset_individual(bm, faces=sides, thickness=r - back, use_even_offset=True)
    if cloth:                                  # an edge as wide as a finger is cut just before each corner, or its light seems to lean
        for way in (Vector([side * (i == a) for i in range(3)]) for a in range(3) for side in (-1, 1)):
            at = way * (abs(way.dot(hi - lo)) / 2 - r)
            bmesh.ops.bisect_plane(bm, geom=[*bm.verts, *bm.edges, *bm.faces], dist=1e-3, plane_co=at, plane_no=way)
    p.add(bm, (lo + hi) / 2)


def round_block(p, axis):
    """A bar or a disc that fills the old box, with soft rims. axis: 0 lies along x, 2 stands along z."""
    lo, hi = life_size(p)
    size, middle = hi - lo, (lo + hi) / 2
    u, v = (axis + 1) % 3, (axis + 2) % 3
    a, b = size[u] / 2, size[v] / 2
    r, tall = edge(size), size[axis]
    disc = tall < 12 * r                       # its wall is so low that the two rims flow into each other
    rim = bend(r)[1:] if disc else bend(r)
    # A number that four divides, so the shape touches all four sides of its box. Twelve is the fewest that looks round.
    n = min(48 if disc else 40, max(12, 4 * ceil(around(max(a, b)) / 4)))
    # On an oval the points move halfway towards its tips, so that these are as round as its long sides.
    ways = [t + ((atan2(b * sin(t), a * cos(t)) - t + pi) % tau - pi) / 2 for t in (tau * i / n for i in range(n))]

    def ring(less, up):
        points = []
        for t in ways:
            q = Vector()
            q[u], q[v], q[axis] = middle[u] + cos(t) * (a - less), middle[v] + sin(t) * (b - less), lo[axis] + up
            points.append(q)
        return points
    p.loft([ring(less, down) for less, down in rim[::-1]] + [ring(less, tall - down) for less, down in rim], 0)


@draw('wood_pole')
def pole(p: Prop):
    """A round bar, sawn off straight, with both rims eased."""
    round_block(p, 2)


@draw('round_plate')
def plate(p: Prop):
    """A round plate for the wall, the same behind as in front."""
    round_block(p, 0)


# ---------- the workbench ----------

BOARD, WORN, JOINT = '#54260A', '#985024', '#38190C'
NOSE, EASED = 9, 2.5                           # how round the outer edge of the top is, and the edges in a joint


def plank(p, lo, hi, front, back):
    """A board along x. front and back say how round its top edge is on that side, and how round its corners are cut there. The
    two ends have the big round edge. The light paint follows that one around the corners and a little way into the joint."""
    def ring(less, down, foot=False):
        """The outline of the board at one height. less and down count in radii, and each edge has a radius of its own."""
        points = []
        for sx, sy, start in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
            side, cut = back if sy > 0 else front
            end, side = (EASED, EASED) if foot else (NOSE, side)
            a, b = max(cut - less * end, .4), max(cut - less * side, .4)       # the corner gets tighter on its way in
            x = (hi.x if sx > 0 else lo.x) - sx * (less * end + a)
            y = (hi.y if sy > 0 else lo.y) - sy * (less * side + b)
            steps = around(cut) // 4
            for t in (radians(start + 90 * i / steps) for i in range(steps + 1)):
                own = end * cos(t) ** 2 + side * sin(t) ** 2                   # one edge flows into the other
                points.append((Vector((x + a * cos(t), y + b * sin(t), lo.z + down * own if foot else hi.z - down * own)), own))
        return points

    foot, top = [ring(*at, foot=True) for at in bend(1)[::-1]], [ring(*at) for at in bend(1, 3)]
    rows = foot + top
    bm = bmesh.new()
    verts = [[bm.verts.new(q) for q, _ in row] for row in rows]
    for i in range(1, len(rows)):
        bent = len(foot) + 1 < i < len(rows) - 1                               # not the flat borders of the wall and the top
        for j in range(len(rows[0])):
            f = bm.faces.new((verts[i - 1][j - 1], verts[i - 1][j], verts[i][j], verts[i][j - 1]))
            f.material_index = bent and max(rows[i][j - 1][1], rows[i][j][1]) > EASED + .1
    bm.faces.new(verts[0][::-1])
    bm.faces.new(verts[-1])
    p.add(bm, faces=lambda f: WORN if f.material_index else BOARD)


@draw('worktop')
def worktop(p: Prop):
    """Three thick boards side by side: a real joint between them, a round edge worn light, and pegs over the screws."""
    lo, hi = life_size(p)
    wide, gap = (hi.y - lo.y) / 3, 2
    outer, inner = (NOSE, 14), (EASED, 3)
    for i in range(3):
        y = lo.y + wide * i
        plank(p, Vector((lo.x, y + (gap / 2 if i else 0), lo.z)), Vector((hi.x, y + wide - (gap / 2 if i < 2 else 0), hi.z)),
              inner if i else outer, inner if i < 2 else outer)
        if i:                                  # dark at the bottom of the joint, and no light comes through
            p.box(((lo.x + hi.x) / 2, y, (lo.z + hi.z) / 2 - 1), (hi.x - lo.x - 8, gap + .4, hi.z - lo.z - 6), 0, JOINT)
        for x in (lo.x + 50, hi.x - 50):
            for share in (.23, .77):
                p.turn((x, y + wide * share, hi.z), [(0, -1), (9.2, -1), (9.2, .2), (8, .2), (7.4, .8), (0, .8)], [JOINT] * 3 + [WORN] * 2, n=18)
