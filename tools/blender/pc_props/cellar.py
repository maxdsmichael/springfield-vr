"""The cellar: the washer and the dryer, the furnace with its ducts, the laundry sink and the hot water tank."""
from math import atan2, cos, degrees, pi, radians, sin, tau

import bmesh
from mathutils import Matrix, Vector

from . import draw
from .kit import Piece, Prop, X, Y, arc, curve, oblong, soft, turned

GAP = ('#3F474D', 'rubber')                # the dark in a joint between two sheets
HOLE = ('#2C3136', 'iron')                 # what one sees in a hole
RUBBER = ('#3A3F45', 'rubber')
CHROME = ('#C9D1D6', 'chrome')
STEEL = ('#A9B2B7', 'steel')
FRONT = turned(x=90)                       # a thing drawn flat stands up and looks to the front (-y)


# ---------- the parts of a machine ----------

class Rider:
    """A part that rides on another part, as the grip of a lid does, at its place in the whole machine. All but the place is
    asked of the part itself, its properties too (button), so whoever measures a piece need not know that it is a rider."""

    def __init__(self, ob, place):
        self.ob, self.matrix_local = ob, place

    def __getattr__(self, name):        # only for what is not set above
        return getattr(self.ob, name)

    def __getitem__(self, key):
        return self.ob[key]


def take_in(p, wanted=lambda name: True):
    """The room builds these machines from boxes: each is a part of its own, and some ride on another. This takes them in, so
    that one drawing has them all. The preview shows a part twice unless the prop's entry says that it is loose."""
    first, known = p.pieces[0], {piece.ob.name for piece in p.pieces}
    loose = p.prop.setdefault('split', [])

    def walk(ob, place):
        for o in ob.children:
            if o.type == 'MESH' and wanted(o.name):
                at = place @ o.matrix_local
                if o.name not in known:
                    p.pieces.append(Piece(o if ob is first.ob else Rider(o, at), at.inverted() @ first.frame))
                    loose.append({'name': o.name})
                walk(o, at)
    walk(first.ob, Matrix())


def to(p, name):
    """What is drawn next belongs to the part with exactly this name."""
    p.moving = next(i for i, piece in enumerate(p.pieces) if piece.ob.name == name)


# ---------- sheet metal ----------

def hoop(w, d, r, at=(0, 0), steps=4, beside=2.5):
    """The outline of a sheet folded round four soft corners, anticlockwise. A point beside each bend keeps what lies between
    two bends flat in the light. It stands out by a hair, so that no three points lie in one line."""
    out = []
    for x, y, a in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        bend, c, s = arc((at[0] + x * (w / 2 - r), at[1] + y * (d / 2 - r)), r, a, a + 90, steps), cos(radians(a)), sin(radians(a))
        out += [(bend[0][0] + s * beside + c * .03, bend[0][1] - c * beside + s * .03), *bend, (bend[-1][0] - c * beside - s * .03, bend[-1][1] - s * beside + c * .03)]
    return out


def rims(w, d, r, line, at=(0, 0), steps=4, place=lambda a, b, h: (a, b, h)):
    """Rings along a line of (inset, height) points that runs round a hoop."""
    return [[place(a, b, h) for a, b in hoop(w - 2 * i, d - 2 * i, max(r - i, .4), at, steps)] for i, h in line]


class Steel:
    """One sheet of metal: walls that run round an outline, and flat faces with holes in them. put() deals it out to the parts
    of the old shape. The cuts lie in flat metal, away from the bends, so nobody sees them."""

    def __init__(self):
        self.bm, self.paints = bmesh.new(), []

    def tone(self, paint):
        if paint not in self.paints:
            self.paints.append(paint)
        return self.paints.index(paint)

    def wall(self, rings, paint=0, skip=()):
        """skip: the strips, counted along a ring, that stay open for a flat()."""
        rows, tone = [[self.bm.verts.new(q) for q in ring] for ring in rings], self.tone(paint)
        for a, b in zip(rows, rows[1:]):
            for j in range(len(a)):
                if j not in skip:
                    self.bm.faces.new((a[j - 1], a[j], b[j], b[j - 1])).material_index = tone

    def flat(self, outline, *holes, paint=0):
        tone, edges = self.tone(paint), []
        for ring in (outline, *holes):
            row = [self.bm.verts.new(q) for q in ring]
            edges += [self.bm.edges.new((row[j - 1], row[j])) for j in range(len(row))]
        for f in bmesh.ops.triangle_fill(self.bm, edges=edges, use_beauty=True)['geom']:
            if isinstance(f, bmesh.types.BMFace):
                f.material_index = tone

    def put(self, p, look=None, whose=None, cuts=(), at=(0, 0, 0), turn=None):
        """look(centre): where a face there looks to. Without it the faces stay as they were drawn, or look out of a closed
        shape. whose(centre): the name of its part. cuts: (point, normal, which faces)."""
        bm = self.bm
        bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=2e-3)
        for point, normal, where in cuts:
            faces = [f for f in bm.faces if where(f.calc_center_median())]
            bmesh.ops.bisect_plane(bm, geom=faces + list({e for f in faces for e in f.edges}) + list({v for f in faces for v in f.verts}),
                                   plane_co=point, plane_no=normal, dist=1e-4)
        bm.normal_update()
        for f in bm.faces if look else ():
            if f.normal.dot(Vector(look(f.calc_center_median()))) < 0:
                f.normal_flip()
        for name in sorted({whose(f.calc_center_median()) for f in bm.faces}) if whose else [None]:
            part = bm.copy()
            if name:
                bmesh.ops.delete(part, geom=[f for f in part.faces if whose(f.calc_center_median()) != name], context='FACES')
                to(p, name)
            p.add(part, at, 0, turn, lambda f: self.paints[f.material_index])
        bm.free()


def shrunk(outline, d):
    """An outline that lies d inside the given one."""
    q, out = [Vector(point) for point in outline], []
    for i, here in enumerate(q):
        a, b = (here - q[i - 1]).normalized(), (q[(i + 1) % len(q)] - here).normalized()
        n = Vector((-a.y - b.y, a.x + b.x)).normalized()
        out.append(tuple(here + n * d / max(.4, n.dot(Vector((-a.y, a.x))))))
    return out


def plate(p, at, outline, height, r, paint=0, turn=turned(), steps=3):
    """As slab(), but a second line runs beside each edge, so that the large faces stay flat in the light."""
    if sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(outline, outline[1:] + outline[:1])) < 0:
        outline = outline[::-1]
    edge = [(r * (1 - sin(pi / 2 * k / steps)), r * (1 - cos(pi / 2 * k / steps)) - height / 2) for k in range(steps + 1)]
    low = [(r + 2, -height / 2), *edge]
    p.loft([[Vector(at) + turn @ Vector((*q, h)) for q in (shrunk(outline, i) if i else outline)] for i, h in low + [(i, -h) for i, h in reversed(low)]], paint)


def bent(points, r, steps=5, beside=2.5):
    """A closed outline with round bends, and a point beside each."""
    line, out = soft(points, r, steps, True), []
    round_ = 1 if sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(line, line[1:] + line[:1])) > 0 else -1
    for a, b in zip(line, line[1:] + line[:1]):
        a, b = Vector(a), Vector(b)
        out.append(tuple(a))
        if (b - a).length > 4 * beside:
            way = (b - a).normalized()
            hair = Vector((way.y, -way.x)) * .03 * round_                     # as in hoop()
            out += [tuple(a + way * beside + hair), tuple(b - way * beside + hair)]
    return out


# ---------- the washer and the dryer ----------

# The two are a pair: the same cabinet and the same console. Seen from the front they are 690 wide, stand on four feet, and
# their steel is folded inwards wherever a sheet ends. x is to the right, y to the back.
CREAM, RED, BLUE = ('#E8E4D8', 'plastic'), ('#D9443F', 'plastic'), ('#4F86C6', 'plastic')


def joint(z, deep=7):
    """Two sheets meet: the edge of each is rolled inwards, and between them it is dark."""
    low = [(0, z - 8), (0, z - 5.4), (.8, z - 3), (2.8, z - 1.7), (deep, z - 1.6)]
    return low, [(deep, z - 1.6), (deep, z + 1.6)], [(i, 2 * z - h) for i, h in reversed(low)]


def cabinet(p, front, back, joints, fields, whose, cuts=(), hole=None):
    """The skin: steel folded round four soft corners. joints: the heights where a sheet ends. fields: (first, last, the sides)
    of the shallow fields that are pressed into the metal so that it does not drum. hole: the round one behind a door."""
    s, deep, mid, n = Steel(), back - front, (front + back) / 2, 7
    rows = lambda line: rims(690, deep, 20, line, (0, mid))
    sides = {'east': (0, lambda a, b, h: (345 - h, a, b), mid, deep), 'back': (n, lambda a, b, h: (a, back - h, b), 0, 690),
             'west': (2 * n, lambda a, b, h: (h - 345, a, b), mid, deep), 'front': (3 * n, lambda a, b, h: (a, front + h, b), 0, 690)}
    start = [(16, 26), (15, 20.8), (12, 20), (3.2, 20), (.9, 21), (0, 23.4), (0, 26)]
    for z in (*joints, None):
        low, dark, high = joint(z) if z else ([(0, 879), (0, 881.8), (.8, 884.6), (2.8, 886.4), (8, 886.6)], [(8, 886.6), (8, 895)], None)
        s.wall(rows(start))
        s.wall(rows(dark), GAP)
        s.wall(rows(low))
        below, above = start[-1][1], low[0][1]
        within = [(z0, z1, names) for z0, z1, names in fields if below < z0 < above]
        open_ = {name: [] for _, _, names in within for name in names}
        if hole and below < hole[1] < above:
            open_['front'] = []
        s.wall(rows([start[-1], low[0]]), skip=[sides[name][0] for name in open_])
        for name, holes in open_.items():
            first, place, middle, wide = sides[name]
            for z0, z1, names in within:
                if name in names:
                    press = rims(wide - 110, z1 - z0, 34, [(-2.5, 0), (0, 0), (2, .3), (5, 1.6), (8.5, 3.3), (11, 4), (14, 4.2), (17, 4.2)], (middle, (z0 + z1) / 2), 5, place)
                    s.wall(press)
                    s.flat(press[-1])
                    holes.append(press[0])
            if hole and name == 'front':
                rim = [[place(hole[0] + r * cos(tau * k / 72), hole[1] + r * sin(tau * k / 72), h) for k in range(72)] for r, h in ((hole[2], 0), (hole[2] - 2.5, .4), (hole[2] - 4, 2), (hole[2] - 4, 14))]
                s.wall(rim)
                holes.append(rim[0])
            ring = rows([start[-1]])[0], rows([low[0]])[0]
            s.flat([ring[0][first - 1], ring[0][first], ring[1][first], ring[1][first - 1]], *holes)
        start = high
    s.put(p, lambda c: (c.x, (c.y - mid) * 690 / deep, 0), whose, cuts)
    s = Steel()                                                                # the other side of the same metal
    for name, (_, place, middle, wide) in sides.items():
        ring = [[place(hole[0] + hole[2] * cos(tau * k / 24), hole[1] + hole[2] * sin(tau * k / 24), 14) for k in range(24)]] if hole and name == 'front' else []
        s.flat([place(middle + a * (wide / 2 - 14), z, 14) for a, z in ((-1, 26), (1, 26), (1, 890), (-1, 890))], *ring)
    s.put(p, lambda c: (-c.x, (mid - c.y) * 690 / deep, 0), whose, cuts + tuple(((0, 0, z), (0, 0, 1), lambda c: True) for z in joints))


def feet(p, front, back):
    """The cabinet stands on four feet that screw in and out, and a pan closes it from below."""
    for x in (-296, 296):
        for y in (front + 46, back - 46):
            p.turn((x, y, 0), [(0, 0), (19.6, 0), (21, 1.4), (21, 6), (19, 8.6), (7, 10), (7, 24)], [RUBBER] * 5 + [STEEL], n=16)
    plate(p, (0, (front + back) / 2, 24.4), hoop(660, back - front - 30, 12), 3, 1, 0, steps=1)


def top_edge(d):
    """The rolled edge of the top, from below: (inset, height)."""
    return [(d + 9, 893.8), (5.4, 891.4), (4.2, 890.7), (2.6, 890.5), (1.2, 890.9), (.3, 892), (0, 893.6), (0, 900.5), *[(9.5 - 9.5 * cos(a), 900.5 + 9.5 * sin(a)) for a in (pi / 8, pi / 4, 3 * pi / 8, pi / 2)], (12, 910)]


def console(p, name, front, band):
    """The board at the back: a folded sheet between two cheeks, and on it a dark plate in a bright frame. front: its face.
    band: coloured arcs round the timer: (paint, first angle, last)."""
    face = lambda grow, r: bent([(front - grow, 911.6), (front - grow, 1170 + min(grow, 0)), (front + 100, 1170 + min(grow, 0)), (front + 100, 911.6)], r)
    to(p, f'{name} console')
    p.loft([[(x, y, z) for y, z in face(-1.6, [4, 25, 12, 4])] for x in (-328, 328)], 0)
    for side in (-1, 1):
        plate(p, (side * 336.2, 0, 0), [(-z, y) for y, z in face(0, [11, 27, 14, 11])], 17.6, 4.4, 0, X)
    p.box((0, front + 50, 911.4), (676, 92, 2.4), 0, GAP)
    to(p, f'{name} console panel')
    plate(p, (0, front - .6, 1055), oblong(610, 170, 9, 5), 5, 1, 0, FRONT, 2)
    p.tube([(x, front - 2.6, z + 1055) for x, z in oblong(611, 171, 9.5, 5)], 2.6, CHROME, 8, closed=True)
    for k in range(24):                                                       # the hours of the timer
        a, long = tau * k / 24, 3.6 if k % 6 == 0 else 1.8
        p.box((180 + (43 + long) * sin(a), front - 3.4, 1055 + (43 + long) * cos(a)), (2.6 if k % 6 == 0 else 1.6, .8, 2 * long), 0, CREAM, turned(y=degrees(a)))
    for paint, a, b in band:                                                  # and what it does in them
        p.slab((180, front - 3.3, 1055), arc((0, 0), 57.6, a, b, 12) + arc((0, 0), 54, b, a, 12), .8, 0, paint, FRONT)
    p.turn((-205, front - 3, 1055), [(29, -1), (28, 1.6), (25.6, 3.6), (23.4, 4.2), (21.6, 3.6), (20.8, 2.2), (20.8, -1)], CHROME, FRONT, 36)
    to(p, f'moving {name} dial')
    p.stand((180, front - 5, 1055), FRONT)
    p.turn((0, 0, 0), [(33.6, .2), (35, 1.6), (35, 5), (34, 6.6), (30, 8), (24, 9.2)], 0, n=48)
    knob = [(25, 8.4, 0), (24.8, 12, 1), (23.6, 30, 1), (22.8, 33.4, .6), (20.6, 35.6, .1), (17, 36, 0)]
    p.loft([[((r - flute * w * .8) * cos(a), (r - flute * w * .8) * sin(a), z) for a, w in ((tau * k / 72, 1 - cos(12 * tau * k / 72)) for k in range(72))] for r, z, flute in knob], 0)
    p.box((0, 29.4, 7.4), (4.6, 9.4, 1.8), .6, ('old', 1), turned(x=-13))        # the pointer: on the skirt, and over the grip
    p.box((0, 13.6, 35.7), (4.6, 17.4, 1.4), .6, ('old', 1))
    p.stand()
    to(p, f'moving {name} button')
    p.turn((-205, front - 5, 1055), [(20, 0), (20, 11.6), (19.4, 13.4), (17.8, 14.6), (15, 15), (9, 14.4), (0, 14.1)], 0, FRONT, 36)


def ridge(p, at, line, long, away, up, middle=0, ends=((0, .58), (.8, .76), (2.6, .89), (5.4, .97), (9, 1)), paint=0):
    """A bar with one profile and soft ends, as a mould or a press makes it. line: its profile, (away, up) points. ends: how
    far from its end it has which share of its height. middle: where the profile shrinks to."""
    at, away, up = Vector(at), Vector(away), Vector(up)
    along = [(d - long / 2, k) for d, k in ends] + [(long / 2 - d, k) for d, k in reversed(ends)]
    p.loft([[at + away * (middle + (a - middle) * (1 + k) / 2) + up * b * k + away.cross(up) * h for a, b in line] for h, k in along], paint)


def grip(p, at, long, high, away, up):
    """A moulded pull: it rises softly from behind, and fingers hook under its nose. `at`: where it starts. away, up: where its
    nose and its top point to."""
    ridge(p, at, curve([(-1, -1), (1, high * .42), (4.6, high * .8), (11, high * .97), (18, high), (23.4, high - 1.7), (25, high - 4.4), (22.6, high - 6.4),
                        (17.6, high - 7.4), (14.4, high - 10.6), (13.6, -1)], 2, True), long, away, up, 12)


def eye(p, at, r, paint, turn, dark=HOLE, n=8):
    """A small hole punched through a sheet, with its lip. The z of `turn` points out of the sheet."""
    p.turn(at, [(0, .6), (r, .6), (r * 1.3, -.3)], [dark, paint], turn, n)


@draw('basement/washer')
def washer(p: Prop):
    """A top loader: a folded cabinet, a top with a rolled edge round the well, a pressed lid, and a drum of punched steel with a
    blue agitator."""
    p.over_code = True                     # if a script ever builds one of these parts itself, the drawn one still belongs to this cabinet
    take_in(p)
    to(p, 'washer')
    feet(p, -350, 350)
    where = lambda c: 'washer base' if c.z < 420 else 'washer side west' if c.x < -322.5 else 'washer side east' if c.x > 322.5 else 'washer front' if c.y < 0 else 'washer back'
    cabinet(p, -350, 350, (420,), ((78, 372, ('west', 'east', 'back')), (468, 842, ('west', 'east', 'back'))), where)
    to(p, 'washer kick')
    plate(p, (0, -352.6, 50), oblong(650, 60, 7, 4), 4.8, 1.6, 0, FRONT, 2)
    for x in (-300, 300):
        p.screw((x, -355, 50), 4.6, STEEL, FRONT)

    # the top, and the well that the lid covers
    s, mouth = Steel(), rims(480, 420, 14, [(-13.5, 910), (-11, 910), (-9, 910.6), (-7, 912), (-5, 912.9), (-3, 912.9), (-1.2, 912), (-.2, 910.2), (0, 908), (0, 893), (-.4, 891.2), (-1.4, 890), (-3, 889.6), (-4.6, 890.2), (-5.4, 892), (-5.4, 899.5)], (0, -30), 5)
    edge = rims(690, 700, 20, top_edge(3))
    s.wall(edge)
    s.wall(mouth)
    s.flat(edge[-1], mouth[0])
    s.put(p, lambda c: (0, 0, 1) if c.z > 909.9 else (c.x, c.y, 0) if max(abs(c.x) / 345, abs(c.y) / 350) > .9 else (-c.x, -30 - c.y, 0),
          lambda c: 'washer top front' if c.y < -223.5 else 'washer top back' if c.y > 163.5 else 'washer top west' if c.x < 0 else 'washer top east',
          [((0, y, 0), (0, 1, 0), lambda c: True) for y in (-223.5, 163.5)])
    for name, x, y, w, d in (('front', 0, -294, 670, 104), ('back', 0, 262, 670, 160), ('west', -291, -30, 88, 384), ('east', 291, -30, 88, 384)):
        to(p, f'washer top {name}')
        p.box((x, y, 900), (w, d, 2), 0, 0)
    to(p, 'washer top back')
    for x in (-205, 205):                                                     # the ears that the lid hangs on
        p.slab((x, 173, 906), soft([(-13, -14), (13, -14), (13, 18.6), (-13, 18.6)], [2, 2, 9, 9], 3, True), 14, 1.6, STEEL, FRONT, steps=1)
        p.tube([(x - 18, 170, 917), (x + 18, 170, 917)], 3.2, STEEL, 10)

    to(p, 'moving washer lid')
    lid(p)
    to(p, 'washer lid handle')
    grip(p, (0, -335, 930), 100, 15, (0, -1, 0), (0, 0, 1))

    # inside: a white tray that sheds the drops, the drum, and what turns in it
    to(p, 'washer tub rim')
    n = 54
    ways, corner = [tau * i / n for i in range(n)], atan2(224, 248)
    for a in (corner, pi - corner, pi + corner, tau - corner):                # a point in each corner, or the tray would end too early there
        ways[round(a / tau * n)] = a
    square = cast(oblong(506, 458, 16, 6), ways)
    line = [(896, 0), (888.4, 0), (886.4, .03), (884, .14), (879.4, .42), (875, .72), (873, .9), (874, .97), (875.8, 1)]
    rings = [[(*(Vector((a, b - 24)).lerp(Vector((191 * cos(t), 191 * sin(t))), k)), z) for (a, b), t in zip(square, (tau * i / n for i in range(n)))] for z, k in line]
    rings += [[(r * cos(tau * i / n), r * sin(tau * i / n), z) for i in range(n)] for r, z in ((188.4, 877), (185.2, 876), (183.2, 872.4), (183, 868), (183, 842), (184.6, 839), (188, 838.6))]
    p.loft(rings, 0, caps=False)
    washer_drum(p)
    console(p, 'washer', 250, ((BLUE, 8, 82), (CREAM, -82, -8), (RED, 188, 262), (BLUE, 98, 172)))


def cast(outline, ways):
    """The points of an outline that lie in these directions from its middle."""
    out, q = [], [Vector(point) for point in outline]
    for angle in ways:
        way = Vector((cos(angle), sin(angle)))
        for a, b in zip(q, q[1:] + q[:1]):
            side = b - a
            off = way.x * side.y - way.y * side.x
            if abs(off) > 1e-9:
                far, along = (a.x * side.y - a.y * side.x) / off, (a.x * way.y - a.y * way.x) / off
                if far > 0 and -1e-6 <= along <= 1 + 1e-6:
                    out.append(tuple(way * far))
                    break
    return out


def lid(p):
    """A pressed lid, a little domed, with its edge folded under. Its inside is a pan with room for the two ears."""
    s, middle = Steel(), (0, -87.5)
    s.wall(rims(590, 555, 20, [(12, 915.6), (9.4, 915.6), (8, 914.8), (6.8, 912.8), (5, 911.6), (3, 911.4), (1.4, 912), (.4, 913.6), (0, 915.8), (0, 921),
                               *[(8 - 8 * cos(a), 921 + 8 * sin(a)) for a in (pi / 8, pi / 4, 3 * pi / 8, pi / 2)], (11, 929.1)], middle))
    dome = [[(*q, z) for q in hoop(590 - 2 * i, 555 - 2 * i, r, middle)] for i, z, r in ((11, 929.1, 9), (34, 929.6, 26), (80, 930, 60), (130, 930.2, 80))]
    s.wall(dome)
    s.flat(dome[-1])
    under = rims(566, 531, 8, [(0, 915.6)], middle)[0]
    pan = rims(500, 424, 30, [(-2.5, 915.6), (0, 915.6), (2, 916), (5, 917.6), (8, 919.4), (10.5, 920), (13, 920)], (0, -118), 5)
    pockets = [rims(46, 26, 6, [(-1.5, 915.6), (0, 915.8), (1, 917), (1, 927)], (x, 163), 3) for x in (-205, 205)]
    s.flat(under, pan[0], *[hollow[0] for hollow in pockets])
    for hollow in (pan, *pockets):
        s.wall(hollow)
        s.flat(hollow[-1])
    s.put(p, lambda c: (0, 0, 1) if c.z > 928 else (0, 0, -1) if c.z > 915 and max(abs(c.x) / 295, abs(c.y + 87.5) / 277) < .965 else (c.x, c.y + 87.5, 0))
    for x in (-262, 262):                                                     # what it falls on
        p.turn((x, -340, 915.8), [(0, -4.6), (4.6, -4.6), (6.4, -3.2), (7, 0)], RUBBER, n=14)


def washer_drum(p):
    """The drum under its balance ring, with rows of holes. The holes sit on the flats of the wall."""
    white, n = ('#D3D9DB', 'plastic'), 54
    to(p, 'moving washer drum')
    ring = [(214, 800), (214, 843), (211, 848.6), (204, 850), (196, 849), (191.4, 845), (190, 838), (190, 814), (192, 806), (198, 803)]
    wall = [(198, 787), (195.4, 781.6), (195.4, 778.4), (198, 773), (198, 519), (195.4, 513.6), (195.4, 510.4), (198, 505), (196.6, 491.6), (190.4, 483), (178, 480)]
    p.turn((0, 0, 0), ring + wall, [white] * (len(ring) - 1) + [0] * len(wall), n=n)
    for row, z in enumerate((560, 620, 680, 740)):
        for k in range(18):
            a = tau * (3 * k + .5 + row % 2) / n
            eye(p, (197.7 * cos(a), 197.7 * sin(a), z), 5.6, 0, Matrix(((sin(a), 0, -cos(a)), (-cos(a), 0, -sin(a)), (0, 1, 0))), n=7)
    p.turn((0, 0, 0), curve([(112, 479.6), (113.4, 482), (111.6, 485.4), (104, 489), (88, 494.6), (73, 505), (61, 523), (50, 550), (41, 590)], 1), BLUE, n=44)
    vane = soft([(30, 480.6), (105, 480.6), (105, 512), (92, 560), (68, 594), (46, 603), (30, 604)], [0, 3, 16, 30, 26, 10, 0], 3, True)
    for k in range(4):                                                        # two of the four vanes are a part of their own
        to(p, 'moving washer drum' if k % 2 else 'washer agitator fins')
        p.slab((0, 0, 0), vane, 15, 6, BLUE if k % 2 else 0, turned(z=90 * k) @ FRONT, steps=2)
    to(p, 'washer drum floor')
    p.turn((0, 0, 0), [(0, 462), (196, 462), (196, 474), (188, 479), (176, 480), (170, 480.4), (163, 482.6), (156, 480.4), (150, 480), (0, 480)], 0, n=n)
    for k in range(12):
        a = tau * (k + .5) / 12
        eye(p, (134 * cos(a), 134 * sin(a), 480), 5.4, 0, turned())
    to(p, 'washer agitator')
    p.turn((0, 0, 0), [(44, 481), (43, 590), (41.6, 604), (38.6, 612), (37, 640), (36, 736), (39.4, 739), (40.4, 743), (40.4, 748), (39, 752), (36.4, 754),
                       (39.6, 757), (40, 762), (38.6, 771), (34, 777.6), (26, 780), (20.4, 778), (18.4, 770), (13, 766), (0, 765)], 0, n=32)
    p.tube([((36.5 - 2 * k / 44) * cos(tau * k / 22), (36.5 - 2 * k / 44) * sin(tau * k / 22), 616 + 108 * k / 44) for k in range(0, 45)],
           [2 + 5 * min(1, k / 5, (44 - k) / 5) for k in range(45)], 0, 6)
    to(p, 'washer drum shaft')
    p.turn((0, 0, 0), [(0, 420), (29, 420), (30, 421), (30, 434), (22, 438), (22, 452), (28, 455), (28, 461), (0, 462)], 0, n=20)


@draw('basement/dryer')
def dryer(p: Prop):
    """The washer's other half: the same cabinet and console, and in its front a round door with a domed glass that closes on a
    rubber seal. Behind it is a steel drum with two ridges that lift the clothes."""
    p.over_code = True                     # as the washer
    take_in(p)
    to(p, 'dryer floor')
    feet(p, -640, 60)

    def where(c):
        if c.x < -322.5:
            return 'dryer side west'
        if c.y > -60 or c.x > 322.5:
            return 'dryer side east' if c.x > 322.5 and c.y < -60 else 'dryer'
        return 'dryer front low' if c.z < 310 else 'dryer front high' if c.z > 650 else 'dryer front west' if c.x < 0 else 'dryer front east'
    front = lambda c: c.y < -600 and abs(c.x) < 322.5
    cabinet(p, -640, 60, (96,), ((150, 834, ('west', 'east', 'back')),), where,
            (((0, 0, 310), (0, 0, 1), front), ((0, 0, 650), (0, 0, 1), front), ((0, -60, 0), (0, 1, 0), lambda c: c.x > 322.5)), (0, 480, 242))           # the bezel covers the edge of this hole
    s, edge = Steel(), rims(690, 700, 20, top_edge(3), (0, -290))
    s.wall(edge)
    s.flat(edge[-1])
    s.put(p, lambda c: (0, 0, 1) if c.z > 909.9 else (c.x, c.y + 290, 0), lambda c: 'dryer top')
    p.box((0, -290, 900), (670, 680, 2), 0, 0)
    to(p, 'dryer')
    p.turn((180, 55.8, 260), [(0, 1), (52.6, 1), (52.6, 4), (53.4, 5.6), (55, 5.4), (56, 3.6), (58, 2.4), (61, 1.6), (62, 0)], [HOLE] + [STEEL] * 7, turned(x=-90), 32)       # where the hot air leaves

    # From here on h counts out of the front, and the middle of the door is the middle of everything.
    p.stand((0, -640, 480), FRONT)
    to(p, 'dryer bezel')
    rim = [(280, -1), (280, 8), (279, 11.6), (276, 14), (271.6, 15), (265, 15), (261.4, 14), (259.4, 11.4), (258.6, 8), (257, 6), (252, 5.4), (209, 5.4)]
    seal = [(206, 8), (203.4, 13), (198.4, 15.4), (193.4, 13), (191, 8.6), (189, 5.4)]
    collar = [(182, 5), (178.4, 3), (176.6, -1), (176, -8), (176, -28), (178, -31)]
    p.turn((0, 0, 0), rim + seal + collar, [0] * (len(rim) - 1) + [RUBBER] * len(seal) + [0] * len(collar), n=64)
    to(p, 'moving dryer drum')
    p.turn((0, 0, 0), [(208, -550), (208, -24), (205, -19), (199, -17.6), (187, -17.6), (182, -19.6), (180.6, -23), (182, -28), (187, -36), (193, -46), (196, -58), (196, -92), (193.4, -97), (193.4, -100), (196, -105),
                       (196, -455), (193.4, -460), (193.4, -463), (196, -468), (196, -550), (208, -550)], 0, n=48)
    to(p, 'dryer drum back')
    p.turn((0, 0, 0), [(197.4, -510.6), (195, -513.6), (192.4, -518), (187, -524), (178, -528.6), (168, -530), (160, -529.6), (153, -527), (146, -529.6), (138, -530), (60, -530), (52, -527), (44, -521), (40, -520), (30, -520), (28, -516.6), (24, -514.6), (0, -514)],
           [0] * 14 + [('old', 1)] * 3, n=48)
    p.turn((0, 0, 0), [(0, -550), (196, -550), (196, -540), (0, -540)], 0, n=32)
    for k in range(42):
        ring, i = divmod(k, 14)
        a, r = tau * (i + ring % 2 / 2) / 14, 78 + 22 * ring
        eye(p, (r * cos(a), r * sin(a), -530), 6, 0, turned(), n=8)
    for name, way in (('top', 1), ('low', -1)):
        to(p, f'dryer drum vane {name}')
        ridge = [(33, 199), (31, 192), (25, 185), (17, 172), (12, 158), (9, 151), (4, 147.6), (-4, 147.6), (-9, 151), (-12, 158), (-17, 172), (-25, 185), (-31, 192), (-33, 199)]
        ends = [(-70, .06), (-72, .3), (-78, .62), (-90, .86), (-108, .97), (-130, 1), (-470, 1), (-492, .97), (-508, .86), (-520, .62), (-526, .3), (-528, .06)]
        p.loft([[(x * (.7 + .3 * k), way * (199 - (199 - r) * k), h) for x, r in ridge] for h, k in ends], 0)
    to(p, 'dryer drum shaft')
    p.turn((0, 0, 0), [(0, -582), (28, -582), (30, -580), (30, -566), (22, -563), (22, -549), (0, -549)], 0, n=20)

    to(p, 'moving dryer door')
    p.turn((0, 0, 0), [(204, 33.4), (214, 35.6), (228, 37.4), (241, 38), (247.4, 37.2), (251.8, 34.8), (254.4, 31), (255, 27), (255, 13), (253.4, 10.6), (250.4, 10), (214, 10), (210, 11), (206, 13.6), (190, 13.6), (184, 12.6), (180, 9.4),
                       (176.6, 3), (174.4, .6), (171, 0), (167.6, .8), (166, 3.4), (166, 33.4), (204, 33.4)], 0, n=64)
    p.turn((0, 0, 0), [(203, 32.6), (203, 35.4), (201, 38.6), (196, 40.8), (189, 41), (180, 39.8), (174, 37), (172, 34)], CHROME, n=64)
    for k in range(8):
        a = tau * (k + .5) / 8
        p.turn((232 * cos(a), 232 * sin(a), 10), [(0, -2.8), (3, -2.4), (5, -1), (5.4, .4)], STEEL, n=10)
    to(p, 'dryer door window')
    p.turn((0, 0, 0), [(0, 45), (90, 42), (150, 35.6), (176, 32), (176, 34.4), (166, 36.2), (145, 39.4), (115, 42.8), (80, 45.6), (40, 47.4), (0, 48)], 0, n=64)
    p.stand()
    to(p, 'dryer door handle')
    grip(p, (210, -677.8, 480), 80, 22, (1, 0, 0), (0, -1, 0))
    to(p, 'dryer hinge')
    leaf = [(-280.6, -640), (-280.6, -657.4), (-266, -658.4), (-262, -664), (-260.4, -668), (-255, -668), (-252, -660), (-258, -640)]
    p.slab((0, 0, 480), leaf, 112, 1, 0)
    for z in (440, 480, 520):
        p.turn((-255, -668, z), [(0, -19.4), (4.4, -19.4), (5.5, -18.2), (5.5, 18.2), (4.4, 19.4), (0, 19.4)], 0, n=16)
    for z in (442, 518):
        p.screw((-269.6, -657.8, z), 3.4, STEEL, FRONT)
    console(p, 'dryer', -40, ((CREAM, -82, 82), (RED, 98, 262)))


# ---------- the furnace ----------

DARK_METAL = ('#6E7B77', 'painted_metal')  # the paint of its doors


def rivet(p, at, r, paint, turn=None):
    p.turn(at, [(r, -.4), (r * .87, r * .28), (r * .5, r * .54), (0, r * .64)], paint, turn, 12)


def crossed(p, corners, high):
    """The flat side of a duct. It is creased from corner to corner, so that it does not boom: four facets that meet a little
    further out. corners: anticlockwise, seen from outside."""
    bm, q = bmesh.new(), [Vector(c) for c in corners]
    top = sum(q, Vector()) / 4 + (q[1] - q[0]).cross(q[3] - q[0]).normalized() * high
    for a, b in zip(q, q[1:] + q[:1]):
        bm.faces.new([bm.verts.new(v) for v in (a, b, top)])
    p.add(bm)


def duct(p, place, w, d, at, stops, high=7, ends=True):
    """A run of square duct: lengths of folded sheet, and a flat seam around each joint where one hooks into the other.
    place(a, b, h): h runs along the duct. stops: where it starts, its joints, and where it ends."""
    skin = lambda line, r=9: rims(w, d, r, line, at, 3, place)
    s = Steel()
    for low, high_end in zip(stops, stops[1:]):
        a, b = skin([(0, low), (0, high_end)])
        s.wall([a, b], skip=(0, 6, 12, 18))
        for j in (0, 6, 12, 18):
            crossed(p, (a[j - 1], a[j], b[j], b[j - 1]), high)
    s.put(p)
    for h in stops[1:-1]:
        p.loft(skin([(i, h + k) for i, k in ((2, -22), (-4.6, -21), (-6.4, -18), (-6.4, -8.4), (-5.4, -6), (-3.6, -4.6), (-3.6, 4.6), (-5.4, 6), (-6.4, 8.4), (-6.4, 18), (-4.6, 21), (2, 22))]), 0, caps=False)
    if ends:                                                                  # a lid with its rim folded in
        x, y = w / 2 - 20, d / 2 - 20
        lid_ = [place(at[0] + a * x, at[1] + b * y, 0) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        for h, out, corners in ((stops[0], -1, lid_[::-1]), (stops[-1], 1, lid_)):
            rim = skin([(i, h - out * k) for i, k in ((2, 24), (-2.8, 23), (-4, 20), (-4, 3), (-3, .8), (-1, 0), (14, 0), (17, 1), (18.6, 4), (20, 8))])
            p.loft(rim if out > 0 else rim[::-1], 0, caps=False)
            crossed(p, [Vector(q) + Vector(place(0, 0, h - out * 8)) for q in corners], high * .6)


def hatch(p, z0, z1, holes=()):
    """A door of the furnace: a flat box of sheet metal with a pressed field. holes: (width, height, radius, line, height of its
    middle), and each line of (inset, depth) points goes through to the back."""
    into = lambda a, b, h: (a, h - 355, b)
    middle, s = (0, (z0 + z1) / 2), Steel()
    edge = rims(590, z1 - z0, 26, [(0, 14), (0, 8.4), (.7, 5), (2.6, 2.2), (5.2, .6), (8.6, 0), (12, 0)], middle, 6, into)
    field = rims(530, z1 - z0 - 60, 30, [(0, 0), (3, .4), (6.4, 2), (10, 4), (13.4, 4.9), (17, 5)], middle, 6, into)
    s.wall(edge + field)
    through = [[[into(a, b + z, h) for a, b in oblong(w - 2 * i, tall - 2 * i, r - i, 5)] for i, h in line] for w, tall, r, line, z in holes]
    s.flat(field[-1], *[t[0] for t in through])
    s.flat(edge[0], *[t[-1] for t in through])
    for t in through:
        s.wall(t)
    s.put(p)


@draw('basement/furnace')
def furnace(p: Prop):
    """A big soft-shouldered cabinet with two pressed doors. The lower one has three dark bars and a little window on the fire.
    Its ducts are of folded sheet, with a flat seam around each joint."""
    p.over_code = True                     # furnace.gd cuts the window into the door again, and this door has one
    take_in(p)
    whose = lambda c: 'furnace side west' if c.x < -312 else 'furnace'
    into = lambda a, b, h: (a, h - 340, b)
    s, rows = Steel(), lambda line: rims(750, 680, 58, line, steps=8)
    low = [(27, 48), (24, 42), (18, 40), (5, 40), (1.6, 41), (.2, 43.6), (0, 47), (0, 50)]
    top = [(0, 1403), (0, 1406), *[(44 - 44 * cos(pi / 12 * k), 1406 + 44 * sin(pi / 12 * k)) for k in range(1, 7)], (47, 1450)]
    s.wall(rows(low))
    a, b = rows([low[-1], top[0]])
    s.wall([a, b], skip=(22, 33))
    s.wall(rows(top))
    s.flat(rows(top)[-1])
    # The hole that the lower door covers. Its edge is folded in twice, and the fire box begins behind it.
    mouth = rims(532, 472, 14, [(-2.5, 0), (0, 0), (1.2, .4), (3, 1.8), (4, 4), (4, 12.6), (4.6, 14.4), (6, 15.6), (10, 15.8), (10, 19)], (0, 370), 4, into)
    s.wall(mouth)
    s.flat([a[32], a[33], b[33], b[32]], mouth[0])
    fields = [rims(500, z1 - z0, 46, [(-2.5, 0), (0, 0), (2.4, .4), (6, 2), (10, 4), (14, 5.4), (18, 5.8), (22, 5.8)], (0, (z0 + z1) / 2), 6, lambda a, b, h: (h - 375, a, b)) for z0, z1 in ((108, 612), (748, 1352))]
    s.flat([a[21], a[22], b[22], b[21]], *[f[0] for f in fields])
    for f in fields:
        s.wall(f)
        s.flat(f[-1])
    s.put(p, lambda c: (-c.x, -1, 370 - c.z) if abs(c.x) < 267 and c.y < -300 and 133 < c.z < 607 else (c.x, c.y, (c.z - 725) * .9), whose, [((-312, 0, 0), (1, 0, 0), lambda c: True)])
    to(p, 'furnace side west')
    hood = curve([(-15, -1), (-9, 3), (0, 6.6), (6, 8), (9.6, 7), (10.4, 4), (9.6, -1)], 2, True)
    for z in (240, 300, 360, 420):                                            # it breathes through these
        ridge(p, (-369.2, 0, z), hood, 220, (0, 0, -1), (-1, 0, 0), ends=((0, .2), (1.6, .5), (4.6, .74), (9, .91), (16, 1)))
        p.slab((-369.4, 0, z - 12.6), oblong(9, 184, 4.4, 4), 1.2, 0, HOLE, turned(y=-90))
    to(p, 'furnace')
    box = lambda k, y: [(x * k, y, 370 + z * k) for x, z in ((262, -232), (262, 232), (-262, 232), (-262, -232))]
    p.loft([box(1, -321), box(1, 42), box(.001, 42)], HOLE, caps=False)
    p.loft(rims(750, 680, 58, [(2, 651), (-3.8, 652), (-5.4, 655), (-5.4, 705), (-3.8, 708), (2, 709)], steps=8), DARK_METAL, caps=False)
    for x in (-300, -180, -60, 60, 180, 300):
        rivet(p, (x, -345.4, 680), 8.5, DARK_METAL, FRONT)
    for y in (-240, -120, 0, 120, 240):
        rivet(p, (-380.4, y, 680), 8.5, DARK_METAL, turned(y=-90))
        rivet(p, (380.4, y, 680), 8.5, DARK_METAL, turned(y=90))
    for z in (196, 564):                                                      # the hinges of the lower door
        plate(p, (-307, -341.4, z), oblong(22, 66, 4, 2), 4, 1, 0, FRONT, 1)
        for k in (-1, 0, 1):
            p.turn((-295, -348, z + 23 * k), [(0, -11.2), (6.6, -11.2), (8, -9.8), (8, 9.8), (6.6, 11.2), (0, 11.2)], 0, n=18)
            if k:
                p.screw((-309, -343.4, z + 21 * k), 3.6, STEEL, FRONT)
    to(p, 'furnace floor')
    plate(p, (0, 0, 23), hoop(702, 632, 40, steps=6), 46, 2, GAP, steps=1)

    slot = [(-3.6, 5), (-3, 3.4), (-1.4, 2.4), (.2, 3), (1, 5), (1, 14)]
    to(p, 'moving furnace burner door')
    hatch(p, 120, 640, [(448, 36, 17.9, slot, 430 + 60 * k) for k in range(3)] + [(142, 72, 9, [(0, 5), (0, 14)], 260)])
    p.slab((0, -354.4, 260), oblong(182, 112, 19), 9.6, 3, STEEL, FRONT, [oblong(138, 68, 8)])
    for x in (-80, 80):
        for z in (-45, 45):
            p.screw((x, -359.2, 260 + z), 4.4, STEEL, FRONT)
    p.turn((262, -351, 380), [(25, -1), (25, 6), (23.4, 8.6), (20, 9.6), (11, 9.8), (9.6, 11.4), (9.6, 18), (0, 18)], STEEL, FRONT, 28)      # its latch
    p.loft([[(262 + a * cos(tau * i / 16), -373 + b * sin(tau * i / 16), 380 + h) for i in range(16)] for h, a, b in
            [(d, a, b) for d, a, b in ((-52, 3, 3), (-51, 6, 5.6), (-47.6, 8.8, 7.8), (-42, 10, 8.6), (-32, 9.6, 8.4), (-18, 7.8, 7.4), (-7, 9.8, 8.6))]
            + [(d, a, b) for d, a, b in ((7, 9.8, 8.6), (18, 7.8, 7.4), (32, 9.6, 8.4), (42, 10, 8.6), (47.6, 8.8, 7.8), (51, 6, 5.6), (52, 3, 3))]], STEEL)
    for k in range(3):
        to(p, f'furnace louvre {k + 1}')
        p.slab((0, -353.6, 550 - 60 * k), oblong(452, 19, 9.4, 6), 9, 3.4, 0, turned(x=68), steps=2)
    to(p, 'furnace flame window')
    p.slab((0, -355.6, 260), oblong(146, 76, 10, 4), 3, .8, 0, FRONT)

    to(p, 'furnace upper door')
    hatch(p, 720, 1380)
    for x in (-274, 274):
        for z in (741, 1359):                                                 # a quarter turn, and it comes off
            p.screw((x, -355, z), 9, STEEL, FRONT)
    to(p, 'furnace label')
    plate(p, (0, -352.2, 1225), oblong(172, 92, 11, 5), 5, 1.6, 0, FRONT, 2)
    ink = ('#3F4846', 'paper')
    p.slab((0, -354.8, 1225), oblong(148, 68, 6, 4), .8, 0, ink, FRONT, [oblong(142, 62, 4, 4)])
    for x, z, w, h in ((20, 13, 82, 8), (20, -4, 82, 4), (6, -15, 54, 4)):
        p.box((x, -354.8, 1225 + z), (w, .8, h), 0, ink)
    p.slab((-48, -354.8, 1225), curve([(3, 27), (4.4, 16), (10.4, 4), (12.8, -8), (8.6, -18), (0, -22), (-8.6, -18), (-12.8, -8), (-10.4, 4), (-3.6, 14)], 4, True), .8, 0, ('#F29A3A', 'paper'), FRONT)
    for x in (-78, 78):
        for z in (-38, 38):
            rivet(p, (x, -354.7, 1225 + z), 3.6, STEEL, FRONT)

    upright, lying = lambda a, b, h: (a, b, h), lambda a, b, h: (h, a, b)
    to(p, 'furnace plenum')
    duct(p, upright, 650, 560, (0, 0), [1450, 1750], 8, ends=False)
    foot = [(-10, 1449), (-10, 1452.6), (-8.6, 1454), (-3, 1454.4), (-1, 1456), (1, 1459)]
    p.loft(rims(650, 560, 9, foot, steps=3), 0, caps=False)
    rim = rims(650, 560, 9, [(2, 1722), (-3.4, 1723), (-4.6, 1726), (-4.6, 1745), (-3.4, 1748.6), (-.6, 1750), (6, 1750), (10, 1750)], steps=3)
    p.loft(rim, 0, caps=False)
    s = Steel()
    s.flat(rim[-1])
    s.put(p, lambda c: (0, 0, 1))
    for x in (-240, -80, 80, 240):
        p.screw((x, -284.6, 1735), 5.4, STEEL, FRONT)
    to(p, 'furnace duct')
    duct(p, upright, 350, 350, (0, 5), [1750, 1945, 2140], 6, ends=False)
    collar = [(-14, 1749), (-14, 1752.6), (-12.6, 1754), (-4, 1754.4), (-1.4, 1756), (1, 1760)]
    p.loft(rims(350, 350, 9, collar, (0, 5), 3), 0, caps=False)
    p.loft(rims(350, 350, 9, [(i, 3890 - h) for i, h in reversed(collar)], (0, 5), 3), 0, caps=False)
    p.turn((70, -170, 1842), [(20, -4), (20, 6), (18.6, 8), (15, 8.6), (0, 8.6)], STEEL, FRONT, 24)           # the damper
    p.slab((70, -180, 1842), soft([(-13, -13), (13, -13), (9, 92), (-9, 92)], [12, 12, 8, 8], 4, True), 3.4, 1, STEEL, turned(y=-48) @ FRONT)
    p.slab((70, -187, 1842), oblong(34, 11, 5.4, 4), 10, 3, STEEL, turned(y=20) @ FRONT)
    to(p, 'furnace trunk')
    stops = [-4375, -3330, -2290, -1250, -230, 650, 1620, 2590, 3560, 4525]
    duct(p, lying, 500, 300, (30, 2290), stops, 8)
    for a, b in zip(stops, stops[1:]):                                        # the lock along its lower edge, where the sheet closes
        p.box(((a + b) / 2, -221.4, 2154), (b - a - 46, 5, 15), 1.4, 0, steps=1)
    to(p, 'furnace return')
    duct(p, upright, 220, 340, (485, 70), [200, 700, 1420, 2140], 6)
    plate(p, (485, -106, 450), oblong(168, 380, 14, 5), 10, 2.4, 0, FRONT, 2)                                  # behind this lies the filter
    p.turn((485, -111, 590), [(9, -1), (8, 5), (8, 10), (12, 13), (15, 17), (15.4, 21), (13.6, 24.6), (9, 26.4), (0, 27)], ('#3F4846', 'plastic'), FRONT, 24)
    for x in (-72, 72):
        for z in (276, 624):
            p.screw((485 + x, -111, z), 5, STEEL, FRONT)


# ---------- the laundry sink and the hot water tank ----------

def nut(p, at, r, high, paint, turn=None, sides=8):
    """What a pipe is screwed on with: a soft nut with flats for a wrench."""
    p.slab(at, soft([(r * cos(tau * (k + .5) / sides), r * sin(tau * (k + .5) / sides)) for k in range(sides)], r * .16, 2, True), high, min(3, high * .2), paint, turn, steps=2)


@draw('utility_tub')
def utility_tub(p: Prop):
    """A deep moulded tub with a lip that rolls over and hangs down, on four folded legs that plug into its corners. A gooseneck
    and two cross handles stand on the deck behind it, a trap with its nuts hangs below."""
    take_in(p, lambda name: name.startswith('moving tap'))      # the room puts the two handles on, and nothing else draws them
    tub, steel, dark, wet = '#BBC9C9', '#8FA3B0', '#3D455A', '#95B3B8'
    p.moving = 0
    s = Steel()
    ring = lambda x, y0, y1, r, z: [(a, b, z) for a, b in hoop(2 * x, y1 - y0, r, (0, (y0 + y1) / 2), 6)]
    body = lambda z, i=0: ring(350 + (z - 540) / 15.8 - i, -270 - (z - 540) / 15.8 + i, 275 + (z - 540) / 15.8 - i, 48 - i, z)
    rim = lambda i, z: ring(390 - i, -310 + i, 310 - i, 40 - i, z)
    basin = lambda i, z: ring(320 - i, -250 + i, 170 - i, 30 - i, z)
    turns = [pi / 8 * k for k in range(1, 5)]
    outside = [body(540, 28.6), body(540, 26), *[body(540 + 26 * (1 - cos(a)), 26 * (1 - sin(a))) for a in turns], body(569), body(876),
               rim(9.6, 876), rim(9.6, 862), rim(8.4, 858.4), rim(5.4, 856.4), rim(2, 857.6), rim(0, 861), rim(0, 886), *[rim(14 * (1 - cos(a)), 886 + 14 * sin(a)) for a in turns], rim(16.6, 900)]
    inside = [basin(-14.6, 900), basin(-12, 900), *[basin(-12 * (1 - sin(a)), 900 - 12 * (1 - cos(a))) for a in turns], basin(0, 885), basin(0, 614), *[basin(22 * (1 - cos(a)), 612 - 22 * sin(a)) for a in turns], basin(24.6, 590)]
    s.wall(outside + inside, tub)
    s.flat(outside[0], paint=tub)
    s.flat(inside[-1], paint=wet)
    s.put(p)
    p.turn((0, 0, 590), [(47, -1), (47, 1), (45, 3.4), (42, 4.3), (38, 3.6), (35.4, 1), (35, -1)], steel, n=40)          # the drain
    p.turn((0, 0, 590), [(0, .8), (35.6, .8), (35.6, -.5)], dark, n=40)
    for a in (0, 90):
        p.box((0, 0, 591.6), (70, 5, 2.4), .8, steel, turned(z=a), 1)

    # Each leg is a steel sheet, folded into a square with a groove down every side.
    side = [(-10, 0), (-7.4, -3.6), (7.4, -3.6), (10, 0)]
    for x in (-315, 315):
        for y in (-245, 245):
            p.stack((x, y, 0), [(512, 64, 62, 13), (574, 64, 62, 13)], tub, 5, steps=3)                              # the socket for it
            q = lambda w, d: soft([v for a, half, wide in ((0, w / 2, d / 2), (90, d / 2, w / 2), (180, w / 2, d / 2), (270, d / 2, w / 2)) for v in
                                   [tuple(Matrix.Rotation(radians(a), 2) @ Vector((half + down, along))) for along, down in side] + [tuple(Matrix.Rotation(radians(a), 2) @ Vector((half, wide)))]],
                                  [1.6, 1.6, 1.6, 1.6, 9] * 4, 3, True)
            p.loft([[(x + a, y + b, z) for a, b in q(*size)] for z, size in ((22, (43, 41)), (520, (52, 50)))], steel)
            p.stack((x, y, 0), [(0, 50, 52, 12), (3, 55, 57, 14), (23, 57, 59, 14), (30, 55, 57, 13), (34.6, 49, 51, 11)], dark, 1.4, steps=4)
            p.screw((x, y + (31 if y > 0 else -31), 541), 7, steel, FRONT if y < 0 else turned(x=-90))

    # the trap: a tail pipe, a bend that keeps its water, and the pipe into the wall
    path = lambda points, r: [(0, a, b) for a, b in soft(points, r, 7)]
    p.tube(path([(0, 545), (0, 254), (146, 254), (146, 389), (308, 389)], [0, 62, 62, 50, 0]), 29, steel, 26, caps=False)
    nut(p, (0, 0, 529), 50, 24, steel)
    for at, turn in (((0, 0, 430), None), ((0, 146, 322), None), ((0, 226, 389), Y)):
        nut(p, at, 41, 24, steel, turn)
        p.turn(Vector(at) + (Vector((0, 0, 12)) if turn is None else Vector((0, 12, 0))), [(35, -1), (35, 5), (33.6, 7), (29, 7.6)], steel, turned(x=-90) if turn else None, 32)
    p.turn((0, 310, 389), [(0, 0), (62, 0), (61, 2.6), (56, 5), (46, 7), (39, 11), (36, 18), (34.6, 21), (29, 21.6), (0, 21.6)], steel, turned(x=90), 40)

    # the tap
    bend = [(240, 902), (240, 1010), (240, 1138), *[(110 + 130 * cos(pi * k / 18), 1138 + 90 * sin(pi * k / 18)) for k in range(1, 18)], (-20, 1138), (-20, 1132)]
    p.tube([(0, a, b) for a, b in bend], 18, steel, 24, caps=False)
    p.turn((0, 240, 900), [(36, -1), (36, 2.4), (34.6, 4.6), (30, 6.6), (26, 11), (24.4, 17), (24.4, 34), (23, 36.6), (18, 37.4)], steel, n=36)
    p.turn((0, -20, 1125), [(0, 9), (12, 9), (14, 2), (16, 0), (19.4, .8), (21.4, 3.4), (21.4, 10), (20, 11.6), (20, 13.4), (21.4, 15), (21.4, 25), (20, 27.4), (14.5, 28.4)], [dark, dark] + [steel] * 10, n=32)
    for x in (-151, 151):
        p.turn((x, 240, 900), [(32, -1), (32, 2.4), (30.4, 4.6), (25, 7), (21, 12), (20, 19), (21.4, 25), (25, 29), (26.4, 32), (26.4, 39), (24.6, 43), (19, 46), (0, 47)], steel, n=32)
    for i, piece in enumerate(p.pieces[1:], 1):                               # the handles: the mark points where it always did
        p.moving = i
        mid = (min(v.x for v in piece.points) + max(v.x for v in piece.points)) / 2, 240
        p.turn((*mid, 943), [(0, 0), (15, 0), (15, 12), (0, 12)], 0, n=20)
        p.loft([[(mid[0] + k * (30.6 + 8.8 * cos(4 * a)) * cos(a), mid[1] + k * (30.6 + 8.8 * cos(4 * a)) * sin(a), z) for a in (tau * j / 56 for j in range(56))]
                for k, z in ((.72, 950.4), (.86, 951.6), (.95, 955), (1, 960.6), (1, 974), (.97, 980), (.89, 984.6), (.76, 987))], 0)
        p.slab((mid[0], mid[1] + 11, 987.4), oblong(12, 34, 5.9, 5), 2.8, 1, ('old', 1), steps=2)


@draw('hot_water_tank')
def hot_water_tank(p: Prop):
    """A steel jacket between two rolled pans, with a stove pipe that turns to the wall in a segmented elbow. In front it has a
    round thermometer and a little door with three slots, on top a red and a blue union for the copper pipes."""
    skin, steel, red, blue, copper, dark, cream = '#A6C9D3', '#596879', '#DB4B38', '#426CC6', '#B87042', '#302F46', '#FFF0BA'
    screw = steel if p.plain else STEEL                   # the boilers of the plant wear one colour all over
    foot = [(0, 0), (252, 0), (262, 2), (268, 7), (271, 16), (281, 100), (286, 109), (294, 113), (299, 117.6), (301, 124), (300, 130.4), (296.4, 134.6), (294, 135.4)]
    beads = [(z + dz, 295 + out) for z in (452, 1262) for dz, out in ((-12, 0), (-8, .8), (-4, 3), (0, 4), (4, 3), (8, .8), (12, 0))]
    jacket = [(295, 138), *[(r, z) for z, r in beads], (295, 1381)]
    cap = [(299, 1384), (304, 1388), (306, 1394), (306, 1430), (304.6, 1438), (300, 1445), (292, 1449.6), (282, 1451), (274, 1449.6), (266, 1446), (258, 1444.6), (0, 1444.6)]
    line = foot + jacket + cap
    p.turn((0, 0, 0), line, [steel] * (len(foot) - 1) + [skin] * (len(jacket) + 1) + [steel] * (len(cap) - 1), n=112)
    p.box((0, 297, 760), (26, 7, 1236), 1.8, skin, steps=2)                 # the jacket closes at the back

    # the stove pipe
    p.turn((0, 0, 1444), [(86, 0), (86, 4), (84, 6), (76, 7), (72, 10), (70, 16), (69, 44), (66, 56), (59, 66), (54, 74), (52, 84), (52, 420)], steel, n=56)
    for k in range(4):
        rivet(p, (79 * cos(tau * (k + .5) / 4), 79 * sin(tau * (k + .5) / 4), 1450.4), 5, screw)
    p.turn((0, 0, 1858), [(50, 0), (62, 0), (67, 2), (69.6, 6), (69.6, 12), (67, 16), (66, 21), (67, 26), (69.6, 30), (69.6, 36), (67, 40), (62, 42), (50, 42)], steel, n=56)
    gores, rings = [Vector((0, 0, 1896))], []
    for k in range(4):                                                        # four straight pieces, each turned a little on the last
        a, reach = radians(22.5 * k + 11.25), 118 / cos(radians(11.25))
        gores.append(Vector((0, 118 - reach * cos(a), 1919 + reach * sin(a))))
    gores.append(Vector((0, 344, 2037)))

    def ring(at, way, cut, r):
        """The pipe where a slanted plane cuts it: way is where the pipe goes, cut is square to the plane."""
        spokes = [Vector((r * cos(tau * i / 48), 0, 0)) + way.cross(Vector((1, 0, 0))) * r * sin(tau * i / 48) for i in range(48)]
        rings.append([at + s - way * (s.dot(cut) / way.dot(cut)) for s in spokes])
    for i, q in enumerate(gores):
        a, b = ((gores[j + 1] - gores[j]).normalized() for j in (max(i - 1, 0), min(i, len(gores) - 2)))
        for d, r in ((-8, 57), (-5.4, 57.6), (-2.6, 60.6), (0, 61.6), (2.6, 60.6), (5.4, 57.6), (8, 57)) if 0 < i < len(gores) - 1 else ((0, 57),):
            way = a if d < 0 else b
            ring(q + way * d, way, (a + b).normalized(), r)                   # all rings of a joint lie side by side, also in the inner bend
    p.loft(rings, steel, caps=False)
    p.turn((0, 360, 2037), [(0, 0), (74, 0), (74, 15), (72, 19), (67, 21.4), (60, 22), (0, 22)], steel, turned(x=90), 56)

    # the copper pipes, in and out
    for x, paint in ((-161, red), (161, blue)):
        knee = arc((74, 1635), 74, 180, 90, 10)
        p.tube([(x, 0, 1470), (x, 0, 1560), *[(x, a, b) for a, b in knee], (x, 200, 1709), (x, 358, 1709)], 24, copper, 28, caps=False)
        for at, turn in (((x, 0, 1618), None), ((x, 92, 1709), Y)):
            p.turn(Vector(at) - (turn or Matrix.Identity(3)) @ Vector((0, 0, 17)), [(24, 0), (27.6, .6), (28.6, 2.4), (28.6, 31), (27.6, 33.4), (24, 34)], copper, turn, 32)
        p.turn((x, 360, 1709), [(0, 0), (44, 0), (43, 3), (38, 6), (31, 8), (28, 12), (24, 13), (0, 13)], steel, turned(x=90), 36)
        p.turn((x, 0, 1444), [(37, 0), (37, 9), (35, 12), (30, 12)], steel, n=36)
        nut(p, (x, 0, 1478), 44, 46, paint)
        p.turn((x, 0, 1500), [(38, 0), (38, 20), (36.4, 25), (32.4, 28.6), (29, 30), (24, 30.6)], paint, n=36)

    # the thermometer: h counts out of the front
    p.stand((0, -282, 1074), FRONT)
    p.turn((0, 0, 0), [(90, -14), (97, -12), (97, 40), (96, 50), (93.6, 56.4), (90, 59.4), (86, 60), (82.6, 58.4), (81, 55), (81, 47)], steel, n=72)
    p.turn((0, 0, 0), [(0, 51), (82, 51), (82, 50)], cream, n=72)
    for k in range(13):
        a = radians(-130 + 260 * k / 12)
        long = 8 if k % 3 == 0 else 5
        p.box(((73 - long) * sin(a), (73 - long) * cos(a), 51.2), (4 if k % 3 == 0 else 2.6, 2 * long, 1.2), 0, dark, turned(z=-degrees(a)))
    for paint, a, b in ((blue, 220, 168), (red, 12, -40)):                    # cold water, and water that burns
        p.slab((0, 0, 51.2), arc((0, 0), 52, a, b, 14) + arc((0, 0), 46, b, a, 14), 1.2, 0, paint)
    p.slab((0, 0, 55), soft([(-4.6, -17), (4.6, -17), (5.6, 0), (1.5, 66), (-1.5, 66), (-5.6, 0)], [3, 3, 8, 1.2, 1.2, 8], 3, True), 2.6, .8, red, turned(z=-40))
    p.turn((0, 0, 51), [(14, 0), (14, 9), (13, 12.4), (10, 14.8), (5, 16), (0, 16.4)], dark, n=28)

    # the little door in front of the burner
    p.stand((0, -305, 212), FRONT)
    s = Steel()
    slots = [[[(x, y + z, h) for x, y in oblong(154 - 2 * i, 23 - 2 * i, 11.4 - i, 5)] for i, h in ((-4.4, 0), (-3.4, 1.4), (-1.6, 2.2), (.2, 1.4), (1, -.8), (1, -16))] for z in (-53, 0, 53)]
    edge = rims(224, 248, 20, [(0, -54), (0, -9), (.7, -5.2), (2.7, -2.4), (5.4, -.7), (9, 0), (11.6, 0)], steps=5)
    s.wall(edge, steel)
    s.flat(edge[-1], *[t[0] for t in slots], paint=steel)
    for t in slots:
        s.wall(t, steel)
        s.flat(t[-1], paint=dark)
    s.put(p, lambda c: (-c.x, 53 * round(c.y / 53) - c.y, 30) if abs(c.x) < 80 and abs(c.y) < 70 and c.z < 1 else (c.x, c.y, 400))
    for x in (-94, 94):
        for y in (-106, 106):
            p.screw((x, y, 0), 6, screw)
    p.stand()
