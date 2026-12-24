"""The porch of our own house, where the player begins: two posts with a foot and a head, the beam on them, a low roof with a
boarded ceiling, and the poured steps. The roof, the steps and the slab stay where hands, feet and rain know them."""
from math import cos, pi, radians, sin

import bmesh
from mathutils import Vector

from . import draw
from .kit import Prop, arc, soft, turned

ROOF, TRIM = ('old', 0), ('old', 1)          # the two paints of the roof
BOARDS = ('#B27448', 'timber')               # the ceiling: a lighter brown than the trim, so that its joints show in the shade
DARK = ('#24140D', 'painted_wood')           # what lies behind a joint
# The colour of the trim, on a paint that shows both sides: see dry(). That paint comes out darker, so the number is brighter
# than the trim's #704025: side by side they look the same. The grain runs up.
POST = ('#7F492D', 'painted_wood/y')
IRON = ('#3B343A', 'iron')
ZINC = ('#9BA4AB', 'galvanised')             # like the straps of the rain pipe
SEAL = ('#4E4F5E', 'rubber')
LAY = 2.5                                    # one more line this far beside a round edge keeps the flat side flat in the light


# ---------- tools ----------

def ring(lo, hi, r, z, back=None, steps=4):
    """A rectangle with round corners at height z, anticlockwise from above. back: the radius of the two corners at +y."""
    out = []
    for x, y, a in ((hi[0], lo[1], -90), (hi[0], hi[1], 0), (lo[0], hi[1], 90), (lo[0], lo[1], 180)):
        c = max(.2, back if back is not None and a in (0, 90) else r)
        bend = [Vector(q) for q in arc((x - c if x == hi[0] else x + c, y - c if y == hi[1] else y + c), c, a, a + 90, steps)]
        on, off = Vector((-sin(radians(a)), cos(radians(a)))), Vector((-cos(radians(a)), -sin(radians(a))))
        out += [bend[0] - on * LAY, *bend, bend[-1] + off * LAY]
    return [(*q, z) for q in out]


def skin(p, rings, paint, at=(0, 0, 0), turn=None, low=True, high=True):
    """Faces between rings that go up, each anticlockwise from above. low, high: whether the ends are closed."""
    bm = bmesh.new()
    rows = [[bm.verts.new(q) for q in one] for one in rings]
    for a, b in zip(rows, rows[1:]):
        for i in range(len(a)):
            bm.faces.new((a[i - 1], a[i], b[i], b[i - 1]))
    if low:
        bm.faces.new(rows[0][::-1])
    if high:
        bm.faces.new(rows[-1])
    p.add(bm, at, paint, turn)


def bend(r, steps=3, lay=LAY):
    """A round edge as (how far from the end, how far in), from the flat end to the side."""
    return [(0, r + lay), *[(r - r * cos(a), r - r * sin(a)) for a in (pi / 2 * i / steps for i in range(steps + 1))], (r + lay, 0)]


def block(p, lo, hi, r, paint, corner=None, high=True):
    """A block with eased edges, for wood that is cut square. Without `high` its upper side stays open: something hides it."""
    corner = corner or r
    levels = [(lo[2] + d, k) for d, k in bend(r)] + ([(hi[2] - d, k) for d, k in reversed(bend(r))] if high else [(hi[2], 0)])
    skin(p, [ring((lo[0] + k, lo[1] + k), (hi[0] - k, hi[1] - k), corner - k, z) for z, k in levels], paint, high=high)


def inset(line, k):
    """A closed line, anticlockwise, moved k inwards."""
    q, n, out = [Vector(c) for c in line], len(line), []
    for i in range(n):
        a, b = (q[i] - q[i - 1]).normalized(), (q[(i + 1) % n] - q[i]).normalized()
        a, b = Vector((-a.y, a.x)), Vector((-b.y, b.x))
        out.append(q[i] + (a + b) * (k / (1 + a.dot(b))))
    return out


def plate(p, line, start, stop, r, paint, place, steps=3, lay=LAY):
    """A board sawn along a closed line of (u, v), from w = start to w = stop, with both edges eased.
    place(u, v, w) says where that is. A thin sheet needs a small `lay`, or its end turns inside out."""
    levels = [(start + d, k) for d, k in bend(r, steps, lay)] + [(stop - d, k) for d, k in reversed(bend(r, steps, lay))]
    skin(p, [[place(u, v, w) for u, v in inset(line, k)] for w, k in levels], paint)


def along_x(y, z, x):
    return x, y, z


def dry(p, first):
    """Turns all faces from `first` on inside out. In the town a film of rain and snow lies on the outer side of every face
    (godot/town/home/coat.gdshader). It ends at the squares of the map of the roofs, so on the small ledges of a post it is torn
    into dashes. The paint of the new colours shows both sides: a face that is turned looks the same, but no film lies on it."""
    for face in p.polys[first:]:
        face.reverse()


# ---------- the posts and the beam ----------

@draw('front-porch/porch pillar west', 'front-porch/porch pillar east')
def post(p: Prop):
    """A squared post, 80 mm thick as before, with its edges planed round. It stands on an iron shoe, off the wet slab, and has a
    stepped foot, a collar, a cap, and a bracket in the corner under the beam. The rain pipe runs 20 mm in front of the west
    post, so nothing stands out further than 15 mm. Only the bracket reaches past the old box, high over every head.
    It stands under the roof, so it stays dry."""
    way = 1 if p.pieces[0].ob.name.endswith('west') else -1

    # A plain core in the old paint, just under the skin. It gives the outline, for those who play with ink.
    core = [(50, 14, 4), (50, 94, 4), (44, 98, 4), (38, 120, 4), (38, 180, 12), (38, 2400, 12), (51, 2421, 4), (51, 2445, 4)]
    skin(p, [ring((-h, -h), (h, h), r, z, steps=1) for h, z, r in core], 0)
    first = len(p.polys)

    # The shoe. Its lower side goes 5 mm into the slab, for the slab's front edge is round there.
    block(p, (-55, -55, -5), (55, 55, 7), 2, IRON, 7)
    skin(p, [ring((-38, -38), (38, 38), 3, z) for z in (5, 15)], IRON, low=False, high=False)

    foot = soft([(49, 13), (52, 16), (52, 96), (47, 96), (47, 105), (45.4, 113), (41.6, 122), (40, 134)], [0, 1, 3, 1, 2, 4, 4, 0], 3)
    collar = [(40, 2186), (43, 2186), (43, 2191), *arc((41, 2200), 8, -76, 76, 8), (43, 2209), (43, 2214), (40, 2214)]
    cap = [(40, 2398), (42, 2398), *arc((54, 2401), 12, 180, 90, 6), (54, 2417), (55, 2418), (55, 2445)]
    ease = [k / 6 for k in range(7)]
    line = [(h, z, 3) for h, z in foot] + [(40, 178 + 28 * t, 3 + 9 * t * t * (3 - 2 * t)) for t in ease]
    line += [(40, 2166 - 28 * t, 3 + 9 * t * t * (3 - 2 * t)) for t in reversed(ease)] + [(h, z, 3) for h, z in collar + cap]
    skin(p, [ring((-h, -h), (h, h), r, z) for h, z, r in line], POST)

    # A bolt through the foot on the three sides that one sees.
    for face in (turned(y=90), turned(y=-90), turned(x=-90)):
        p.turn(face @ Vector((0, 0, 52)) + Vector((0, 0, 55)), [(11, -1), (11, 1), (10.2, 1.8), (7.2, 1.8), (7, 3), (5.4, 5), (2.8, 6), (0, 6.3)], IRON, face, 24)

    # The bracket stands on the collar: a quarter hollow with a small step at both tips.
    hollow = [(196 - 174 * cos(a), 2236 + 188 * sin(a)) for a in (pi / 2 * k / 14 for k in range(15))]
    side = [(-6, 2449), (-6, 2214), (15, 2214), (15, 2236), *hollow, (196, 2430), (208, 2430), (208, 2449)]
    plate(p, side, -22, 22, 4, POST, lambda u, v, w: (way * (40 + u), w, v))
    dry(p, first)


@draw('front-porch/porch beam')
def beam(p: Prop):
    """The beam on the two posts, with a bead along its lower edges."""
    half = [(-62.5, 0), (62.5, 0), (67.8, 2.2), (70, 7.5), (70, 13.5), (66.6, 15.8), (66.6, 17.2), (70, 19.5), (70, 75)]
    line = [(y, z) for y, z in half] + [(-y, z) for y, z in reversed(half[2:])]
    plate(p, line, -1220, 1220, 5, 0, along_x)


# ---------- the roof ----------

@draw('front-porch/porch roof')
def roof(p: Prop):
    """A low gable. Above: thick shingles that reach over the gutter, a ridge, barge boards at both ends. Below: a ceiling of narrow
    boards in a frame of rails, with a moulding all around. The boards lie as high as the old ceiling did."""
    x0, x1, y0, y1, low, top = 4360, 6920, 6160, 8000, 2860, 3035
    middle, slope = 7090, (top - low) / 930

    def under(y):                       # the height of the old roof
        return top - abs(y - middle) * slope

    # Two layers of shingles, the lower one 9 mm longer. Their front edge shows over the gutter. The points beside the ridge and the
    # edge keep the slopes flat in the light: the shader draws the shingles by the slope that it sees.
    for front, wide, a, b in ((6126, 24, 0, 10), (6135, 20, 10, 22)):
        line = [(front, under(front) + a), (middle, top + a), (y1 + 8, under(y1 + 8) + a), (y1 + 8, under(y1 + 8) + b), (middle + 40, under(middle + 40) + b), (middle, top + b), (middle - 40, under(middle - 40) + b), (front + 8, under(front + 8) + b), (front, under(front) + b)]
        plate(p, soft(line, [2, 0, 0, 0, 0, 0, 0, 0, 3], 3, True), x0 - wide, x1 + wide, 3, ROOF, along_x, lay=1)
    # The sides of the ridge lean, or the snow leaves them bare and they show as a dark line.
    cap = [(middle + y, top + z) for y, z in ((-70, 8), (70, 8), (58, 14.5), (22, 25.5), (-22, 25.5), (-58, 14.5))]
    plate(p, soft(cap, [0, 0, 3, 14, 14, 3], 3, True), x0 - 26, x1 + 26, 2, ROOF, along_x, lay=.3)

    # A drip edge of zinc under the shingles. It ends inside the gutter. And a strip of zinc where the roof meets the wall.
    lip = [(6142, 2845), (6144.4, 2845), (6147, 2850), (6147, under(6147) - 1.6), (6178, under(6178) - 1.6), (6178, under(6178)), (6144.6, under(6144.6)), (6144.6, 2850.6)]
    plate(p, lip, x0 + 18, x1 - 18, .4, ZINC, along_x, 1, .1)
    at = under(7950) + 24.6
    plate(p, [(7950, at - 3), (8004, at - 54 * slope - 3), (8004, at + 46), (7999, at + 46), (7996, at + 44), (7996, at - 46 * slope), (7950, at)], x0 + 18, x1 - 18, .6, ZINC, along_x, 1, .1)

    # The ends: a gable, and barge boards that follow the slope past the end of the gutter.
    for a, b, c in ((x0 - 16, x0, x0 + 3), (x1, x1 + 16, x1 - 3)):
        leg = [(6146, under(6146) - 31), (middle, top - 31), (y1 + 6, under(y1 + 6) - 31), (y1 + 6, under(y1 + 6)), (middle, top), (6146, under(6146))]
        plate(p, soft(leg, [9, 0, 0, 0, 0, 0], 4, True), a, b, 3, TRIM, along_x)
        plate(p, [(6170, 2863), (y1 + 6, 2863), (middle, top - 1)], min(c, c + (4 if c < middle - 1000 else -4)), max(c, c + (4 if c < middle - 1000 else -4)), .3, TRIM, along_x, 1, .1)

    # The ceiling. A dark sheet lies behind the joints. Then the boards, a rail over each post, and a wider board outside of it.
    bm = bmesh.new()
    bm.faces.new([bm.verts.new((x, y, 2873)) for x, y in ((x0 + 3, y0 + 4), (x0 + 3, y1 + 5), (x1 - 3, y1 + 5), (x1 - 3, y0 + 4))])
    p.add(bm, paint=DARK)
    inner, outer, start = (4550, 6730), (4470, 6810), 6340
    count, pitch = 14, (y1 - start) / 14
    deep, half = 1.2, [(1.5, 1.2), (6.5, 0), (10, 0)]                  # from the middle of a joint: how far, and how high
    for k in range(count):               # a joint is flat, for the bedroom lamp above makes a steeper side glitter
        a, b = start + pitch * k, start + pitch * (k + 1)
        for line, paint in (([(a + d, h) for d, h in half] + [(b - d, h) for d, h in reversed(half)], BOARDS), ([(b - 1.5, deep), (b + 1.5, deep)], DARK)):
            p.sheet([[(x, y, low + h) for x in (inner[1] + 8, inner[0] - 8)] for y, h in line], paint)
    for a, b in ((outer[0], inner[0]), (inner[1], outer[1])):
        block(p, (a, start - 2, low - 35), (b, y1 + 4, low + 6), 7, TRIM, 1, high=False)
    for a, b in ((x0, outer[0] - 3), (outer[1] + 3, x1)):
        block(p, (a, y0 + 18, low), (b, y1 + 4, low + 13.5), 5, TRIM, 2, high=False)
    line = [(0, 2830), (5, 2830), (7, 2832), (7, 2835), *arc((25, 2836), 17, 180, 90, 7), (28, 2853), (29, 2854), (29, 2861)]
    skin(p, [[(inner[0] + d, start + d, z), (inner[0] + d, y1 - d, z), (inner[1] - d, y1 - d, z), (inner[1] - d, start + d, z)] for d, z in line], TRIM, low=False, high=False)
    for a, b in ((x0 + 2, outer[0] + 1), (outer[1] - 1, x1 - 2)):          # it goes on outside of the rails, or the sun shows between board and wall
        p.sheet([[(a, y1 - d, z), (b, y1 - d, z)] for d, z in line], TRIM)


# ---------- the steps ----------

def poured(p, lo, hi, joint, line):
    """Poured concrete: a round nose at the front and at the sides, and the line that a mason's edging iron leaves around the top.
    joint: how far the upper edge at the back steps back from what is behind it. line: how far in from the edge the line runs."""
    top, nose = hi[2], 15
    levels = [(lo[2], 0, 0), (top - nose - LAY, 0, 0)]
    levels += [(top - nose + nose * sin(a), nose - nose * cos(a), joint * sin(a)) for a in (pi / 2 * k / 5 for k in range(6))]
    levels += [(top, nose + LAY, joint + LAY)] + [(top - d, line + k, line + k) for d, k in ((0, 0), (.5, 2), (1.7, 4), (2.2, 6), (1.7, 8), (.5, 10), (0, 12), (0, 14.5))]
    skin(p, [ring((lo[0] + k, lo[1] + k), (hi[0] - k, hi[1] - b), 14 - k, z, .4) for z, k, b in levels], 0)


@draw('front-porch/front steps')
def steps(p: Prop):
    """The lower step. A joint with a grey seal parts it from the slab."""
    poured(p, p.lo, p.hi, 10, 40)
    p.box((p.mid.x, p.hi.y - 5, p.hi.z - 11), (p.size.x - 8, 10, 10), 0, SEAL)


@draw('front-porch/front step')
def slab(p: Prop):
    """The slab before the door. Its top is as high as before. The line runs inside of the posts: at the edge, the snow that the
    wind drives in would lie on both sides of it as two white stripes."""
    poured(p, p.lo, p.hi, 0, 170)
