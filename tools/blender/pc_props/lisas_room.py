"""Lisa's bedside table, desk, kneeling stool and bookcase, and the stool and the mirror of the vanity in her parents' bedroom."""
from itertools import takewhile
from math import cos, exp, pi, radians, sin, tan

from mathutils import Vector
from mathutils.bvhtree import BVHTree

from . import draw
from .kit import Prop, arc, curve, oblong, soft, turned

FRONT = turned(x=90)                       # a plate drawn flat stands up and looks at -y
EAST = turned(z=90)                        # for p.stand: what looks at -y looks at +x
SIDE = turned(x=90, z=90)                  # a plate drawn flat stands across: its x runs to +y, its y up


# ---------- edges ----------
# The kit shades a bend of up to 40 degrees as round. A square edge that is cut in two even steps keeps a bend of 45 in its
# middle, and that shows as a hard line. The two faces of EDGE bend by 14, 38 and 38 degrees, so the flat side stays calm too.

EDGE = ((1.54, 0), (.6, .235), (0, 1))     # (in from the side, down from the top), times the radius


def ease(line, r):
    """The same line of (a, b) points with each corner cut to r, or to a list of radii, in two steps that bend alike."""
    p, out = [Vector(q) for q in line], []
    for i, q in enumerate(p):
        cut = r[i] if isinstance(r, (list, tuple)) else r
        if not cut or i in (0, len(p) - 1):
            out.append(tuple(q))
            continue
        a, b = (q + v.normalized() * min(cut, v.length * .48) for v in (p[i - 1] - q, p[i + 1] - q))
        half, bend = (a + b) / 2, pi - (a - q).angle(b - q)
        out += [tuple(a), tuple(half + (q - half).normalized() * (b - a).length / 2 * tan(bend / 6)), tuple(b)]
    return out


def inset(line, d):
    """A closed outline, drawn d further in."""
    if not d:
        return line
    q, out = [Vector(v) for v in line], []
    turn = 1 if sum(a.cross(b) for a, b in zip(q, q[1:] + q[:1])) > 0 else -1
    for i, v in enumerate(q):
        a, b = (v - q[i - 1]).normalized(), (q[(i + 1) % len(q)] - v).normalized()
        n = Vector((-a.y - b.y, a.x + b.x)) * turn
        out.append(tuple(v + n * (2 * d / max(n.length_squared, .8))))
    return out


def shell(p, at, outline, line, paint, turn=turned(), caps=True):
    """A body whose outline shrinks and grows with the height. line: (how far in, height) from below."""
    p.loft([[Vector(at) + turn @ Vector((x, y, z)) for x, y in inset(outline, d)] for d, z in line], paint, caps)


def plate(p, at, outline, high, r, paint, turn=turned(), back=True):
    """The kit's slab() with the edges of EDGE. back: False when it lies on something, so nobody sees the edge behind."""
    edge = [(r * a, high / 2 - r * b) for a, b in EDGE]
    shell(p, at, outline, ([(d, -z) for d, z in edge] if back else [(0, -high / 2)]) + edge[::-1], paint, turn)


def surround(p, at, outer, inner, high, r, paint, turn=turned()):
    """A frame around a window. The two outlines have the same number of points."""
    rings = [(outer, 0, -high / 2)] + [(outer, r * a, high / 2 - r * b) for a, b in EDGE[::-1]]
    rings += [(inner, -r * a, high / 2 - r * b) for a, b in EDGE] + [(inner, 0, -high / 2)]
    p.loft([[Vector(at) + turn @ Vector((x, y, z)) for x, y in inset(line, d)] for line, d, z in rings], paint, closed=True)


def rail(p, at, turn, long, high, paint, r=3, deep=13):
    """A board of a frame, `at` in the middle of its front. Its ends run into its neighbours, so only its long edges are round.
    turn: SIDE for a rail that looks at -y, EAST for a post."""
    half = [(deep, high / 2)] + [(r * b, high / 2 - r * a) for a, b in EDGE[::-1]]
    p.slab(at, half + [(d, -z) for d, z in half[::-1]], long, 0, paint, turn)


# ---------- cabinet work ----------

def wrap(p, lo, hi, line, paint, r=5, back=True, steps=4):
    """A board or a moulding that goes around a cabinet from lo to hi. line: (how far out, height) from below.
    back: False when that side is against a wall, so the moulding stays flush there."""
    (x0, y0), (x1, y1) = lo, hi
    behind = lambda out: out if back else min(out, 0)
    p.stack((0, 0, 0), [(z, x1 - x0 + 2 * out, y1 - y0 + out + behind(out), max(r + out, .5), (x0 + x1) / 2, (y0 + y1 - out + behind(out)) / 2)
                        for out, z in line], paint, steps=steps)


def nose(low, high):
    """The edge of a table top, for wrap: a round nose, a small step and a quarter round."""
    k = (high - low) / 31
    return [(-a * k, low + b * k) for a, b in [*arc((11, 11), 11, 270, 118, 7), (7, 21.5), *arc((15, 23), 8, 180, 90, 4), (32, 31)]]      # the last step is flat, so the large top shows no shade


def hollow(top, out=12):
    """The hollow moulding under a table top, for wrap."""
    low = top - out - 2
    return [(0, low - 5), (2.2, low - 4.3), (3.5, low - 2.8), (3.6, low - 1.2), *((a, low + b) for a, b in arc((out + 2, 0), out - 1, 180, 90, 5)[:-1]),
            (out + .9, top - 3.1), (out + 1.7, top - 2.5), (out + 2, top - 1.9), (out + 2, top + 1)]


def carcase(p, lo, hi, post, rails, paint):
    """A cabinet of frames: four posts, rails between them, and panels that lie deeper. rails: (bottom, top) of each front rail."""
    (x0, y0, z0), (x1, y1, z1) = lo, hi
    mid, wide, deep = Vector(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)), x1 - x0, y1 - y0
    p.box(mid, (wide - 18, deep - 18, z1 - z0 - 2), 0, paint)
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.slab(mid + Vector((sx * (wide - post) / 2, sy * (deep - post) / 2, 0)), oblong(post, post, 4.5, 3), z1 - z0, 0, paint)
    for a, b in ((z0, z0 + 48), (z1 - 48, z1)):
        for s in (-1, 1):
            rail(p, (mid.x + s * (wide / 2 - 1.5), mid.y, (a + b) / 2), turned(z=90 * s) @ SIDE, deep - 2 * post + 6, b - a, paint)
        rail(p, (mid.x, y1 - 1.5, (a + b) / 2), turned(z=180) @ SIDE, wide - 2 * post + 6, b - a, paint)
    for a, b in rails:
        rail(p, (mid.x, y0 + 1.5, (a + b) / 2), SIDE, wide - 2 * post + 6, b - a, paint)


def drawer(p, at, wide, tall, paint):
    """The front of a drawer: a border, a groove, and a field that comes forward again."""
    line = [(-12, 0), (-2.4, 0), (-.56, 1.44), (0, 3.7), (0, 13.6), (-.8, 15.2), (-3.2, 17), (-4, 18.6), (-4, 20.4), (2, 33), (2, 37)]
    p.stack(at, [(z, wide - 2 * d, tall - 2 * d, 5 if d < 22 else 8) for z, d in line], paint, 0, FRONT, 3)


# ---------- the bedside table and the desk ----------

@draw('lisas-room/bedside table')
def bedside_table(p: Prop):
    """A small painted chest: a moulded top, panelled sides, two drawers with raised fields, and legs from the lathe."""
    body, pink, blue = '#70386E', '#BA5DB4', '#51A3E1'
    lo, hi = (-194.5, -209.5), (194.5, 209.5)
    wrap(p, (-210, -225), (210, 225), nose(529, 560), pink, 12)
    wrap(p, lo, hi, hollow(529, 9), body)
    carcase(p, (*lo, 136), (*hi, 527), 32, ((136, 188), (333.5, 355.5), (500, 527)), body)
    wrap(p, lo, hi, ease([(-4, 131.5), (4.7, 131.5), (4.7, 148), (0, 153.5)], 2.4), body)
    oval = lambda a, b: [(a * cos(radians(10 * k)), b * sin(radians(10 * k))) for k in range(36)]
    for low, high, z in ((191, 331, 261), (358, 497, 428.5)):
        drawer(p, (0, -214.5, (low + high) / 2), 320, high - low, blue)
        plate(p, (0, -216, z), oval(15, 27.3), 5, 1.6, pink, FRONT, back=False)
        p.turn((0, -218, z), [(8.6, 0), (7.7, 1.5), (7.7, 4), (9.5, 7)], pink, FRONT, 20, (1, 1.82))
        shell(p, (0, -215, z), oval(16.5, 30), [(8, 7.6), (2.6, 8.2), (.7, 9.5), (0, 11.3), (.6, 13), (2.4, 14.6), (5, 15.8), (8, 16.6)], pink, FRONT)
    foot = [(0, 0), (16.5, 0), (17.6, 7), (15, 13), (15.6, 20), (22, 60), (23, 72), (20, 78)]
    bulb = [(20, 71), *arc((23.5, 75.5), 4.5, -90, 90, 6), *arc((8, 97), 24.5, -36, 52, 7), (19.5, 121), (19.5, 124), *arc((23.5, 128.5), 4.5, -90, 90, 6)]
    for x in (-147.5, 147.5):
        for y in (-164, 164):
            p.turn((x, y, 0), soft(foot, 3, 3), blue, n=24)
            p.turn((x, y, 0), bulb, pink, n=28)


@draw('lisas-room/desk')
def desk(p: Prop):
    """A dressing desk with two pedestals, and on it a scent bottle, a hairbrush, a jewel box and a comb."""
    body, top, blue = '#6D3FA2', '#9B659F', '#7583E7'
    p.stand(turn=EAST)                     # x runs along the front now, and the wall is at +y
    wrap(p, (-550, -278), (550, 290), nose(604, 640), top, 14, back=False)
    wrap(p, (-514, -251), (515, 290), hollow(604, 14), body, back=False)
    for lo, hi, at, wide, knob in ((-514.5, -227, -371, 214, -371.5), (262, 515.5, 389, 181, 392.5)):
        carcase(p, (lo, -251, 56), (hi, 288, 604), 33.5, ((56, 107), (276, 288), (457, 604)), body)
        wrap(p, (lo, -251), (hi, 290), ease([(-4, 49), (5.5, 49), (5.5, 73), (0, 80)], 2.6), body, back=False)
        for low, high, z in ((110, 273, 210.5), (291, 454, 390)):
            drawer(p, (at, -257.5, (low + high) / 2), wide, high - low, blue)
            p.turn((knob, -258, z), [(15, -1), (15, 1.2), (14.2, 2.6), (12, 3.5), (9.6, 4.9), (8.3, 7.2), (8.35, 9), (9.3, 10.7), (11.2, 12), (14, 13.2), (17.3, 15.6),
                                         (19.2, 18.8), (19.8, 22), (18.9, 25.4), (16.3, 28.6), (12, 31), (6, 32.2), (0, 32.4)], top, FRONT, 24, (1, 1.16))
        for y in (-156, 161):
            p.turn((lo + 130.5 if lo < 0 else hi - 111.5, y, 0), [(0, 0), (30, 0), (34, 3), *arc((38, 28), 25.5, -72, 66, 6), (45, 53), (45, 60)], top, n=24)
    # The place for the knees: an apron with round corners, a ceiling, and a panel at the back
    plate(p, (17.5, -240, 0), soft([(-260, 604), (-260, 480), (-246, 480), (-246, 513), (246, 513), (246, 480), (260, 480), (260, 604)], [0, 0, 0, 32, 32, 0, 0, 0], 6, closed=True), 19, 3, body, FRONT)
    p.box((17.5, -100, 560), (500, 270, 86), 0, body)
    p.box((17.5, 36, 300), (500, 14, 490), 1, body)
    drawer(p, (17.5, 22, 287), 484, 446, body)

    scent_bottle(p, (28.5, -376, 640), -65)
    hairbrush(p, (0, -281, 640))
    jewel_box(p, (-212, 9.5, 640))
    comb(p, (148, 392, 640), 40.6)


def scent_bottle(p, at, turn):
    """An egg of glass on a brass foot, with a spray head and a rubber bulb behind it."""
    p.stand(at, turned(z=turn))            # it sprays to +x
    brass = '#FEC824'
    egg = curve([(12, 0, 5), (25, 0, 10.5), (34, 0, 24), (36, 0, 41), (33, 0, 60), (25.5, 0, 79), (16.5, 0, 93), (9, 0, 101)], 3)
    p.turn((0, 0, 0), [(0, 5)] + [(q.x, q.z) for q in egg] + [(0, 101)], '#219BF1', n=32)
    p.turn((0, 0, 0), [(0, 9), (15, 9.6), (24, 13.5), (30, 22), (32.6, 33), (32.8, 43), (31, 53), (0, 53)], ('#DCA300', 'glass'), n=28)
    p.tube([(0, 0, 14), (0, 0, 104)], 1.5, '#B6BBC2', 10)
    p.turn((0, 0, 0), ease([(0, 0), (20, 0), (20, 4), (14, 5.5), (15, 9), (0, 9)], [0, 1, 1.6, 2, 1, 0]), brass, n=28)
    p.turn((0, 0, 0), ease([(7, 95), (13.5, 95), (13.5, 103), (8, 106), (5, 111), (0, 112)], [0, 1.2, 2.4, 3, 2, 0]), brass, n=24)
    p.ball((0, 0, 118.5), 9, brass, 18)
    p.tube([(4, 0, 118.5), (37, 0, 121), (42, 0, 121.3)], [3.4, 2.8, 4.2], brass)
    p.turn((-6, 0, 118.5), ease([(3.4, 0), (3.4, 7), (8, 8.2), (8, 14.5), (0, 14.5)], [0, 0, 1.4, 1.6, 0]), brass, turned(y=-90), 18)
    p.ball((-37.2, 0, 118.5), (21.5, 21.5, 21.5), '#033D77', 26)
    p.turn((-55, 0, 118.5), [(7, 0), (5, 2), (4.2, 4.4), (3.4, 6), (1.9, 6.8), (0, 7)], '#033D77', turned(y=-90), 12)


def hairbrush(p, at):
    """It lies on its back: a handle with a hole, a soft cushion, and tufts with round tips."""
    p.stand(at)
    side = [(-65, 0), (-60, 12), (-47, 20), (-27, 22), (-5, 18.5), (10, 11), (24, 7), (45, 8), (75, 11.5), (97, 13.5), (111, 9), (116, 0)]
    p.slab((0, 0, 4.7), curve(side + [(x, -y) for x, y in side[-2:0:-1]], 2, closed=True), 9.4, 3.8, '#EE9BE2', holes=[arc((104, 0), 3.6, 0, 330, 11)], steps=3)
    p.ball((-27, 0, 8.5), (33, 17.5, 5), ('#F6D9F0', 'rubber'), 24)
    for row in range(-2, 3):
        for k in range(9):
            x, y = -61 + 7.6 * k + 3.8 * (row % 2), 6.6 * row
            if ((x + 27) / 31) ** 2 + (y / 15.5) ** 2 < 1:
                p.turn((x, y, 11), [(1.5, -3), (1.2, 12.4), (2.1, 15), (0, 17)], ('#FFFFFF', 'plastic'), n=10)


def jewel_box(p, at):
    """A casket on ball feet, with a domed lid, a knob and a clasp."""
    p.stand(at, EAST)
    dark, pink, purple = '#54164C', '#EE9BE2', '#6D3FA2'
    for x in (-52, 52):
        for y in (-33, 33):
            p.ball((x, y, 5.8), 5.8, purple)
    foot, rim = ease([(-2, 9), (2.6, 9), (2.6, 14), (0, 16.5), (0, 36.5), (1.6, 41)], [0, 1.4, 1.6, 1.4, 0, 0]), ease([(-2, 41.2), (5, 41.2), (5, 47.2), (.5, 47.4)], 1.8)
    p.stack((0, 0, 0), [(z, 111 + 2 * out, 74 + 2 * out, 5 + out) for out, z in foot], dark, steps=4)
    dome = [(47.5 + 15.5 * sin(a), 32 + 80 * cos(a), 8 + 67 * cos(a), 3.5 + 4 * cos(a)) for a in (radians(15 * k) for k in range(1, 7))]
    p.stack((0, 0, 0), [(z, 111 + 2 * out, 74 + 2 * out, 6 + out / 3) for out, z in rim] + dome, pink, steps=4)
    p.turn((0, 0, 61.5), [(8.5, -.5), (8.5, .8), (7.6, 2.1), (5.8, 2.9), (4.6, 4.2), *arc((0, 11), 7.8, -48, 90, 7)], pink, n=20)
    plate(p, (0, -41.5, 39), oblong(15, 13, 4), 5, 1.5, pink, FRONT, back=False)
    p.turn((0, -44, 37), [(0, 0), (2.8, 0), (2.4, 1.6), (0, 2)], dark, FRONT, 12)


def comb(p, at, turn):
    """A back with round shoulders that run out in a curved guard at each end, and eleven tapered teeth between them."""
    p.stand(at, turned(z=turn))
    end = soft([(-38.5, 10), (-45, 10), (-47.5, -17), (-49.5, -18.7), (-51.2, -16), (-51.5, 19), (-30, 19)], [0, 6, 1.5, 1, 2, 15, 0], 4)
    teeth = [(k * 7.2 + x, y) for k in range(5, -6, -1) for x, y in ((2.5, 10), (.7, -17.5), (-.7, -17.5), (-2.5, 10))]
    p.slab((0, 0, 4), end + [(-x, y) for x, y in end[::-1]] + soft(teeth, [1.6, .6, .6, 1.6] * 11, 1)[1:-1], 7, 1.8, '#EE9BE2', steps=1)


# ---------- the stools ----------

def pad(p, at, turn, long, thick):
    """A stuffed pad on its board, sewn from two halves with a cord between them."""
    def crown(q, n):
        q.z += 4 * max(0, n.z) * cos(pi * q.x / long) * cos(pi * q.y / 402)
    p.stand(at, turn)
    plate(p, (0, 0, 2.5), oblong(long - 14, 388, 16), 8, 2.5, '#73668C')
    p.cushion((0, 0, 4 + thick / 2), (long, 402, thick), (20, 20, thick / 2), '#45CCC1', crown, steps=(16, 20, 8))
    p.tube([(x, y, 4 + thick * .46) for x, y in oblong(long + 1.5, 402, 20)], 3.3, ('#2E9C95', 'vinyl'), 12, ref=(0, 0, 1), closed=True)


@draw('lisas-room/desk stool')
def desk_stool(p: Prop):
    """A kneeling stool: two bent frames with round rails between them, a sloping seat and a pad for the knees."""
    wood, steel = '#73668C', ('#D5D8DE', 'chrome')
    edge = [(-186, 4), (-199, 14), (-197, 38), (-141, 203), (-82, 176), (-128, 50), (110, 50), (-26, 262), (23, 299), (199, 42), (175, 4)]
    edge = soft(edge, [16, 14, 60, 2, 2, 34, 30, 2, 2, 24, 18], 6, closed=True)
    for y in (-156, 160):
        p.slab((0, y, 0), edge, 19, 5, wood, FRONT)
        out = -1 if y < 0 else 1
        for x, z in ((168, 26), (-104, 167), (9, 254)):
            p.turn((x, y + out * 9, z), [(0, 0), (9, 0), (9, 2), (7.5, 4.5), (4, 6), (0, 6.4)], steel, FRONT if out < 0 else turned(x=-90), 20)
        for x in (-165, 150):
            p.box((x, y, 2.5), (40, 17, 5), 1.5, ('#38333F', 'rubber'))
    for x, z in ((168, 26), (-104, 167), (9, 254)):
        p.tube([(x, -150, z), (x, 154, z)], 13, wood, 20, caps=False)
    pad(p, (41, 0, 313), turned(y=-36.5), 208, 40)
    pad(p, (-124, 0, 195), turned(y=24.6), 138, 25)


@draw('parents-bedroom/vanity stool')
def vanity_stool(p: Prop):
    """A round seat of velvet, drawn in by a button, with a cord between its two rolls, on three legs from the lathe."""
    green, cord, oak = '#93E2A1', ('#66BC7C', 'velvet'), '#994F00'
    p.stand((31.5, 8.5, 0))
    lobes = 10
    turns = [2 * pi * (k + f) / lobes for k in range(lobes) for f in (0, .03, .08, .17, .3, .43, .57, .7, .83, .92, .97)]       # more points where the cloth folds
    puff = [abs(sin(a * lobes / 2)) ** .55 for a in turns]
    line = [(196, 410.5, 0), (206, 411.5, 1), (213.5, 416.5, 2.2), (217.6, 425, 3.6), (217.8, 434, 5.2), (214.5, 443.5, 7), (206, 452, 8.5), (191, 458.5, 10),
            (165, 461, 11), (130, 459, 11.5), (95, 454, 11), (62, 448, 9), (36, 442, 5), (14, 437, 1)]
    p.loft([[(cos(a) * (r - .35 * fold * (1 - f)), sin(a) * (r - .35 * fold * (1 - f)), z - fold * (1 - f)) for a, f in zip(turns, puff)] for r, z, fold in line], green, caps=False)
    p.ball((0, 0, 440), (20, 20, 9), cord, 20)
    p.turn((0, 0, 0), arc((200, 389.5), 17.5, -90, 90, 8), green, n=60)
    p.turn((0, 0, 0), arc((207, 409.5), 5, -90, 90, 6), cord, n=60)
    p.turn((0, 0, 0), arc((201.5, 372), 5.5, -180, 60, 8), cord, n=60)
    p.turn((0, 0, 0), ease([(0, 358), (193, 358), (197, 372), (0, 372)], [0, 5, 0, 0]), oak, n=56)
    belly = [(q.x, q.z) for q in curve([(13, 0, 50), (17, 0, 100), (24, 0, 180), (30, 0, 250), (28, 0, 285), (20, 0, 305)], 3)]
    leg = [(0, 0), *arc((0, 15), 15, -70, 50, 6), (9, 29), (9, 33), *arc((11, 38), 5, -80, 80, 5), (12, 44), *belly, *arc((24, 312), 6, -90, 90, 6), (21, 319), *arc((24, 326), 6, -90, 90, 6),
           (22.5, 333.5), (23.5, 336), (27, 339), (32, 342), (35.8, 346), (37.6, 352), (38, 360), (38, 417)]      # so long, that its slanting end is all inside the seat
    for a in (-60, 60, 180):
        p.turn((268 * cos(radians(a)), 268 * sin(radians(a)), 1.5), leg, oak, turned(y=-25.6, z=a), 22)


@draw('parents-bedroom/vanity mirror')
def vanity_mirror(p: Prop):
    """A round mirror in a frame from the lathe. mirror.gd shows the reflection in front of the glass, so nothing may stand out there."""
    frame = [(301, -12.4), (342, -12.4), (350, -6), (350, 3), (345, 10.5), (338, 12.4), (331, 10.5), (328, 6.5), (322, 5), (316, 6.5), (312, 10), (307, 11), (302.5, 8), (301, 3)]
    ring = soft(frame, [1, 6, 5, 5, 4, 5, 4, 3, 5, 3, 3, 4, 3, 1], 2, closed=True)
    p.turn((0, 0, 350), ring + ring[:1], '#5377A1', FRONT)
    p.turn((0, 0, 350), [(0, -9), (302, -9), (302, 2.2), (0, 2.2)], '#C9E2FE', FRONT)
    p.turn((0, 0, 350), [(0, 7.1), (285, 7.1), (303, 4.2)], '#219BF1', FRONT)       # an open sheet that looks into the room
    for x, z, long in ((-8, 265.5, 252), (-27, 308, 111), (124, 396, 99), (97.5, 356.5, 78), (24.5, 314.5, 67), (137.5, 349.5, 55), (51, 353.5, 46), (183.5, 376, 38)):
        p.slab((x, -7.4, z), oblong(long, 7.4, 3.7), 1.2, .4, '#FFFFFF', FRONT @ turned(z=30))


# ---------- the bookcase ----------

PAGES, GOLD, INK = ('#F4EFE0', 'paper'), ('#E9B440', 'card'), ('#1F1A2B', 'card')


@draw('lisas-room/bookcase')
def bookcase(p: Prop):
    """A tall case of frames and panels with a carved top, and on its five shelves everything that a clever girl keeps."""
    p.moving = ''
    p.stand(turn=EAST)                     # x runs along the shelves now, and the wall is at +y
    cabinet(p)
    carved_top(p)

    # The top shelf. Its books slide out, and the globe spins
    lines, cords = ((.87, 3, GOLD), (.13, 3, GOLD)), ((.8, 5, None), (.5, 5, None), (.2, 5, None))
    for name, y, front, wide, high, paint, bands in (
            (1, -443.5, 90, 73, 212, '#940821', ((.81, 5, INK), (.7, 5, INK), (.47, 30, INK), (.24, 5, INK), (.13, 5, INK))),
            (2, -391.5, 62, 28, 125, '#EF53C0', ((.8, 13, PAGES),)), (3, -365.5, 44.5, 22, 113, '#9C2C21', lines),
            (4, -340.5, 13, 26, 98, '#CE9A4A', cords), (4, -314, 13, 21, 98, '#866D68', ((.62, 22, PAGES),)),
            (5, -289.5, 34, 26, 114, '#106D29', lines), (6, -263.5, 50, 24, 161, '#10443C', lines + ((.6, 28, '#940821'),)),
            (7, -238.5, 12, 24, 116, '#155E78', ((.75, 16, PAGES),)), (7, -206.5, 12, 35, 116, '#5B2A7A', cords)):
        p.moving = f'moving book {name}'
        book(p, (front, y, 1053), (wide, front + 153, high), paint, bands)
    p.moving = 'moving book 8'
    bookend(p, (0, -188, 1053), 153, 95, 105, 28, 35, '#CE718C')
    globe(p)
    p.moving = ''
    leaning(p, 8, 214.5, 1053, 20, 161, [(35, 214, '#C62431'), (18, 206, '#EF7D00'), (18, 206, '#EF7D00'), (18, 208, '#6DED00'), (18, 206, '#6DED00'),
                                         (18, 204, '#752EAA'), (18, 204, '#752EAA'), (18, 200, '#2151BD'), (18, 199, '#2151BD')], ((.86, 4, PAGES),))

    # The second shelf: a tub of toys and two pictures
    tub(p)
    ball(p)
    puppet(p)
    long_nose(p)
    pictures(p)

    # The third: a pair of speakers, a bag, a fat book and crayons
    for y in (-365, 365.5):
        speaker(p, (113, y, 536))
    bag(p)
    p.stand()
    book(p, (164.3, 15.6, 562), (52, 200, 166), '#93E2A1', turn=turned(z=188) @ turned(y=90), board=5.5, foot=True)
    crayons(p)

    # The fourth: a pile of large books, the record player, and more books
    z = 273
    for k, (thick, paint) in enumerate(((16, '#6D3FA2'), (15, '#45CE18'), (14, '#45CE18'), (16, '#A8321F'), (15, '#C24A26'), (15, '#A8321F'), (14, '#ADD7B5'), (16, '#ADD7B5'), (14, '#214EBA'), (18, '#2951BD'))):
        book(p, (127 - (k * 7) % 5, -455 + (k * 5) % 7, z + thick / 2), (thick - .6, 270, 268), paint, ((.3 + k % 3 * .1, 70 + k * 7 % 30, PAGES),) if k % 3 else (),
             turn=EAST @ turned(z=(k * 11) % 7 * .4 - 1.2) @ turned(y=90), r=.8 * (k in (0, 9)))
        z += thick
    record_player(p)
    leaning(p, 19, 226.4, 273, 20, 158, [(17, 203, '#FF8AC1'), (28, 201, '#45CE18'), (36, 203, '#FFEE68'), (32, 200, '#A30036'), (54, 200, '#6D3FA2')])

    # The bottom shelf. Seven of its books come out
    leaning(p, 45, -430.5, 35, -21.5, 198, [(22, 138, '#942C21'), (37, 141, '#942C21'), (18, 126, '#E08A3C'), (28, 118, '#DEDB31')])
    for name, y, front, wide, high, paint, bands in (
            (1, -302, 39, 27, 138, '#31D7AD', lines), (2, -276, 27, 23, 87, '#42C729', ()), (2, -251, 27, 23, 87, '#42C729', ()), (3, -221.5, 41, 34, 138, '#268A16', cords),
            (4, -188, 13, 31, 114, '#D6A65A', cords), (5, -153.5, 28, 36, 129, '#DBAE52', ((.72, 24, PAGES),)), (6, -118.5, 25, 32, 120, '#5A3029', lines), (7, -83.5, 32, 36, 139.5, '#542D23', cords),
            (0, -49, 16, 31, 97, '#E76142', ()), (0, -23, 11, 19, 91, '#BD3E33', lines), (0, -3, 15, 19, 129, '#912820', ((.75, 18, PAGES),))):
        p.moving = f'loose book {name}' if name else ''
        book(p, (front, y, 35), (wide, front + 153, high), paint, bands)
    p.moving = ''
    bookend(p, (-9, 7, 35), 144, 90, 114, 17, 25, '#73CF39')
    flying_disc(p)
    drawing_toy(p)


def cabinet(p):
    """Front boards with round edges on a darker case. The shelves lie behind them, and the back is made of planks."""
    front, dark = '#198AD7', '#1E2B82'
    board = lambda a, b: [(b, -117), (a, -117), *((a + 3 + x, -136 + y) for x, y in arc((0, 0), 3, 180, 270, 3)), *((b - 3 + x, -136 + y) for x, y in arc((0, 0), 3, 270, 360, 3))]
    p.box((0, 174, 710), (1036, 35, 1418), 2, dark)
    for s, wall, x, side in ((-1, -481, -521, '#1955A3'), (1, 474, 520, front)):       # the old case has a darker and a lighter side too
        p.box(((wall + x) / 2 - 3 * s, 20, 710), (abs(x - wall) - 10, 290, 1416), 0, side)
        p.box((wall + s, 18, 710), (3, 276, 1400), 0, '#033D77')
        p.slab((0, 0, 710), board(min(wall, x), max(wall, x)), 1420, 0, front)
        for y, wide in ((-97, 42), (167, 48)):
            rail(p, (x, y, 710), turned(z=90 * s) @ EAST, 1416, wide, side, 2.5, 12)
        for z, high in ((60, 74), (763, 60), (1372, 74)):
            rail(p, (x - .6 * s, 35, z), turned(z=90 * s) @ SIDE, 228, high, side, 2.5, 12)
    planks = [-485] + [x + d for x in range(-385, 400, 98) for d in (-3, 0, 3)] + [478]
    p.sheet([[(x, 157 if k % 3 == 2 else 153, z) for k, x in enumerate(planks)] for z in (20, 1400)], dark)
    for low, high in ((0, 35), (227, 273), (492, 536), (746, 781), (1012, 1053), (1373.5, 1420)):
        p.slab((-3.5, 0, 0), [(y, z) for z, y in board(low, high)], 957, 0, front, SIDE)
        p.box((-3.5, 20, low + 14), (957, 276, 10), 0, dark)
        if high < 1400:
            p.box((-3.5, 20.5, high - 6), (957, 275, 12), 0, '#51A3E1')
    wrap(p, (-521, -139), (520, 192), ease([(-4, 0), (6.5, 0), (6.5, 21), (1.8, 25.5), (1.5, 30), (-4, 30)], [0, 0, 3, 2, 1.2, 0]), front, back=False, steps=3)
    wrap(p, (-521, -139), (520, 192), ease([(-4, 1392), (1.5, 1393), (2, 1397), *((a, 1399 + b) for a, b in arc((13, 0), 10.5, 180, 90, 4)), (15, 1410.2), (15, 1425), (-4, 1425)], [0] * 8 + [1.2, 4, 0]), front, back=False, steps=3)


def carved_top(p):
    """Two arches that nearly meet over a round hole, a smaller wave on each side, and an ear at each end."""
    pink, edge = '#FF8AC1', '#DA6571'
    # The horn beside the hole is round, 14 mm: the pink board is drawn 11 mm further in, and a tighter bend would cross itself there.
    half = [*arc((0, 1507), 37, -90, 34.65, 9), *arc((41.95, 1536), 14, 214.65, 90, 6)[1:], *curve([(56, 1549.6), (78, 1548), (112, 1541), (152, 1525), (190, 1502), (213, 1486)], 2),
            *curve([(226, 1499), (255, 1513), (291, 1518), (328, 1512), (368, 1494), (410, 1480), (450, 1477), (480, 1484)], 2), *arc((512, 1471), 27, 112, -42, 9), (524, 1442), (521, 1432), (521, 1420)]
    line = [(q[0], q[1]) for q in half]
    whole = [(-x, z) for x, z in line[:0:-1]] + line
    plate(p, (0, -114, 0), whole, 38, 4, edge, FRONT)
    plate(p, (0, -135, 0), inset(whole, 8), 10, 2, pink, FRONT, back=False)
    # carved into it: a flower under each small wave, and a line that follows the arches
    for s in (-1, 1):
        plate(p, (s * 291, -140.5, 1469), petals(17.5, 5.5, 8, 6), 6, 1.8, edge, FRONT, back=False)
        p.turn((s * 291, -143, 1469), [(7.5, -1), (7.2, 2), (4.6, 4.4), (0, 5.4)], '#FEC824', FRONT, 12)
        p.tube([(s * x, -140, z) for x, z in curve([(58, 1531), (90, 1526), (128, 1512), (165, 1488), (198, 1458)], 3)], [4 - 2.8 * abs(k / 6 - 1) ** 2 for k in range(13)], edge, 5)


def petals(r, bulge, number, steps, tall=1):
    """The outline of a flower: a circle of round petals."""
    n = number * steps
    return [((r + bulge * abs(cos(pi * k / steps)) ** .6) * cos(2 * pi * k / n), (r * tall + bulge * abs(cos(pi * k / steps)) ** .6) * sin(2 * pi * k / n)) for k in range(n)]


# ---------- books ----------

def book(p, at, size, paint, bands=(), turn=EAST, board=None, r=.8, foot=False):
    """A bound book, its spine to -y and its foot at `at`: a cover with a groove along each joint and a round spine, and pages
    that lie deeper. bands: (height as a share, how high, paint) of what is on the spine: a cord under the leather (no paint),
    a line, and from 10 mm a label with a title. The title of a large book that lies down is a long one, without a label.
    foot: True when its lower end shows. Those that come out of the shelf show it too."""
    (w, d, h), k, cover = size, size[0] / 2, (paint, 'leather' if bands and bands[0][2] is None else 'card')
    p.stand(at, turn)
    t, s, n = board or 1.8 + w / 30, min(w * .3, 14), 5 + (w > 30) + 2 * (w > 45)
    spine = [(k * sin(a), s * (1 - cos(a))) for a in (radians(-90 + 180 * i / n) for i in range(n + 1))]
    back = lambda e: [(k - t + e, s + 9 - e), (k * .55, s * .2 + t + .6 - e), (-k * .55, s * .2 + t + .6 - e), (t - k - e, s + 9 - e)]
    ends = ([(r, 0), (0, r)] if r and (foot or p.moving) else [(0, 0)]) + ([(0, h - r), (r, h)] if r else [(0, h)])
    shell(p, (0, 0, 0), [(-k, d), (-k, s + 7), (.7 - k, s + 4), *spine, (k - .7, s + 4), (k, s + 7), (k, d), (k - t, d), *back(0), (t - k, d)], ends, cover)
    q = k - t + .2
    p.slab((0, 0, h / 2), [*back(.2)[::-1], (q, d - 3), (q * .5, d - 5), (0, d - 5.6), (-q * .5, d - 5), (-q, d - 3)], h - 6, 0, PAGES)

    def strip(z, high, cut, out, trim):
        part = spine[cut:len(spine) - cut]
        p.slab((0, 0, z), [(x, y - out) for x, y in part] + [(part[-1][0] * .95, s + 2), (part[0][0] * .95, s + 2)], high, 0, trim)
    for share, high, trim in bands:
        if trim is None:
            p.sheet([[(x, y - out, h * share + z * high) for x, y in spine] for z, out in ((-.5, -.4), (-.25, 1.2), (.25, 1.2), (.5, -.4))], cover)
        elif high > 60:
            for z, long in ((-.2, .6), (.36, .28)):
                strip(h * share + z * high, high * long, 2, .7, trim)
        else:
            strip(h * share, high, high > 10, .7, trim)
        if 10 < high < 60:
            for z in (-.2, .2):
                strip(h * share + z * high, max(1.6, high * .09), 2, 1.2, INK if trim is PAGES else GOLD)


def leaning(p, front, y, z, tilt, deep, books, bands=()):
    """Books that lean on each other, from y to the right. tilt: how far their tops go to the right. Each stands on one edge."""
    for w, h, paint in books:
        step = w / cos(radians(tilt))
        foot = y + step if tilt > 0 else y
        way = 1 if tilt > 0 else -1
        book(p, (front, foot - way * w / 2 * cos(radians(tilt)), z + w / 2 * abs(sin(radians(tilt)))), (w - .8, deep, h), paint, bands, turn=EAST @ turned(y=tilt))
        y += step


def bookend(p, at, deep, long, tall, post, foot, paint):
    """An L of thick painted board with a curve in its corner."""
    p.stand(at, EAST)
    plate(p, (0, deep / 2, 0), soft([(0, 0), (long, 0), (long, foot), (post, foot), (post, tall), (0, tall)], [5, 8, 8, 24, 8, 8], 3, closed=True), deep, 3, paint, FRONT)


# ---------- the globe ----------

LANDS = (                                  # (east, north) in degrees, clockwise. From its middle each piece sees all of its coast
    [(-166, 66), (-140, 70), (-112, 73), (-86, 72), (-66, 60), (-58, 51), (-68, 44), (-77, 34), (-82, 27), (-93, 29), (-103, 26), (-116, 31), (-125, 44), (-135, 57), (-155, 58)],
    [(-110, 29), (-97, 28), (-86, 20), (-76, 9), (-84, 6), (-98, 13), (-109, 22)],
    [(-78, 9), (-66, 11), (-54, 5), (-44, -2), (-35, -8), (-41, -22), (-54, -34), (-65, -44), (-70, -54), (-75, -44), (-72, -28), (-75, -15), (-81, -4)],
    [(-16, 20), (-7, 34), (10, 37), (24, 32), (35, 27), (42, 14), (49, 11), (47, 2), (40, -9), (36, -22), (27, -34), (17, -33), (12, -16), (9, -2), (3, 2), (-9, 4)],
    [(-9, 37), (-8, 44), (2, 50), (8, 58), (20, 69), (42, 68), (56, 60), (52, 46), (38, 40), (24, 37), (12, 40), (2, 39)],
    [(44, 62), (72, 73), (104, 77), (140, 72), (172, 66), (156, 57), (140, 48), (124, 34), (112, 22), (94, 24), (74, 26), (56, 28), (46, 40)],
    [(80, 31), (91, 25), (84, 17), (78, 8), (74, 17), (68, 26)],
    [(102, 28), (111, 23), (108, 12), (103, 2), (98, 12), (94, 25)],
    [(44, 36), (52, 32), (60, 23), (52, 14), (42, 15), (36, 32)],
    [(114, -24), (122, -17), (132, -12), (143, -13), (152, -25), (150, -36), (138, -36), (126, -32), (115, -34)],
    [(-56, 78), (-32, 83), (-20, 75), (-30, 67), (-44, 60), (-54, 68)],
    [(a, -73 + 5 * (a % 80 == 0)) for a in range(0, 360, 40)])


def globe(p):
    """A ball with raised land in a brass half ring. Ring and ball turn together on the foot."""
    brass, look = '#FEC824', 62
    p.moving = ''
    p.stand((-10.5, 24.5, 1053))           # the middle of the old globe, so it spins without a wobble
    p.turn((0, 0, 0), [(0, 0), (39, 0), (40.5, 1.5), (40.5, 4), (37, 8.5), (28, 12), (18, 14.8), (12.5, 19.5), (9.8, 26), (9.3, 31), (12.4, 33), (13, 35), (12.4, 37.5), (0, 37.5)], brass, n=24)
    p.moving = 'moving globe'
    p.turn((0, 0, 0), [(0, 38.5), (9.5, 38.5), (10.3, 40), (10.3, 42), (7.5, 45.5), (5.6, 50), (5.6, 57), (8.6, 61), (9, 64), (9, 69), (0, 69)], brass, n=14)
    p.stand((-10.5, 24.5, 1233), turned(z=look) @ turned(y=23.5))     # its axis leans, as the real one does
    plate(p, (0, 0, 0), arc((0, 0), 118, -92, 92, 20) + arc((0, 0), 106, 92, -92, 20), 9, 2.2, brass, FRONT)
    for way in (turned(), turned(x=180)):
        p.turn((0, 0, 0), [(3.8, 95), (3.8, 118), (8.8, 118.6), (8.8, 121.6), (4.2, 123), *arc((0, 128.5), 7, -45, 90, 4)], brass, way, 10)
    p.ball((0, 0, 0), 98, '#229BF1', 36)
    for land in LANDS:
        line = [(radians(lon + 25 - look), radians(lat)) for lon, lat in land]        # the Atlantic looks out of the shelf
        ring = [v.normalized() for v in curve([(cos(b) * cos(a), cos(b) * sin(a), sin(b)) for a, b in line], 2, closed=True)]
        coast = lambda d, r: [(v + (ring[i + 1 - len(ring)] - ring[i - 1]).cross(v).normalized() * d).normalized() * r for i, v in enumerate(ring)]
        k = 1 if len(land) > 7 else .5         # how far the coast slopes: a narrow piece has less room
        top, middle = coast(.03 * k, 101.3), sum(ring, Vector()).normalized()
        p.loft([coast(-.004, 97), coast(.014 * k, 100.3), top] + [[middle.lerp(v / 101.3, share).normalized() * 101.3 for v in top] for share in ((.8, .5, .05) if len(land) > 7 else (.1,))], '#197547')


# ---------- the toys ----------

def drape(p, line, first, lift=0.0):
    """Lays a line of (x, z) points on what was drawn since polygon `first`, seen from -y: a seam on a soft toy."""
    tree, back, way = BVHTree.FromPolygons(p.points, p.polys[first:]), p.placed.inverted(), p.placed.to_3x3() @ Vector((0, 1, 0))
    hits = [tree.ray_cast(p.placed @ Vector((x, -300, z)), way)[0] for x, z in line]
    return [back @ q - Vector((0, lift, 0)) for q in hits if q]


def tub(p):
    """A washing-up tub with a round belly and a rolled rim."""
    p.stand((-24.5, -34, 781), EAST)
    p.loft([[(x, y, z) for x, y in oblong(w, d, r, 6)] for z, w, d, r in (
        (0, 256, 130, 30), (2, 270, 143, 36), (8, 286, 158, 43), (20, 305, 175, 49), (42, 325, 191, 54), (75, 341, 204, 58), (77.5, 348, 211, 60), (81.5, 354, 217, 63),
        *((99.6 + 5.4 * sin(a), 345.2 + 10.8 * cos(a), 208.2 + 10.8 * cos(a), 58 + 5 * cos(a)) for a in (radians(30 * k) for k in range(7))), (20, 298, 168, 44))], ('#70BCF4', 'plastic'))


def ball(p):
    """The upper half of a basketball. The rest is out of sight in the tub."""
    p.stand((-12, -136, 878), EAST)
    p.turn((0, 0, 0), [(0, -23.6), *arc((0, 0), 58, -24, 90, 10)], ('#EC7B00', 'leather'), n=32)
    for way, r, off in ((turned(), 58.4, 0), (turned(x=90), 58.4, 0), (turned(y=90), 47, 35), (turned(y=90), 47, -35)):
        ring = [turned(x=-20, y=25) @ way @ Vector((r * cos(a), r * sin(a), off)) for a in (radians(12 * k) for k in range(60))]
        first = next(k for k in range(30) if ring[k].z < -20 <= ring[k + 1].z)
        p.tube([*takewhile(lambda q: q.z >= -20, ring[first + 1:])], 1.3, INK, 4, caps=False)


def puppet(p):
    """A lime creature with a beak that hangs down, two ball eyes and a stitched smile."""
    p.stand((30, 1.5, 857), EAST)
    first = len(p.polys)

    def body(b):
        b.tube([(3, 0, -45), (3, 0, 20), (-1, 0, 58)], [37, 35, 33], 0, 20)
        b.ball((-2, 0, 62), (36, 41, 38), 0, 24)
        b.tube([(-6, 0, 72), (-26, 0, 83), (-43, 0, 83), (-53, 0, 75), (-60, 0, 62)], [27, 18, 14, 9, 3.5], 0, 16)
    p.melt(body, ('#70EC00', 'velvet'), 2.8, 9, 1100)
    for line in ([(-58, 67), (-53, 74), (-47, 71), (-41, 75), (-35, 69), (-29, 70), (-23, 63), (-15, 60), (-13, 52)], [(-20, 43), (-14, 36), (-5, 33), (4, 36), (10, 43)]):
        p.tube(drape(p, curve(line, 3), first, .3), 1.4, INK, 4)
    for x, y, z in ((25.5, -45, 66), (18, 4, 86)):
        p.ball((x, y, z), 11.5, ('#FFFFFF', 'plastic'), 16)
        look = Vector((-.35, -.6, .72))
        p.ball(Vector((x, y, z)) + look * 9.2, 4, INK, 10)


def long_nose(p):
    """A pink animal of cloth with a high back, a long nose and a seam of big stitches."""
    p.stand((-50, 60, 857), EAST)
    first = len(p.polys)

    def body(b):
        b.ball((0, 0, 30), (56, 41, 70), 0, 28)
        b.tube([(20, 0, 42), (55, 0, 52), (84, 0, 56), (104, 0, 57)], [38, 23, 12, 5], 0, 16)
        b.tube([(-30, 0, 5), (-90, 0, 8), (-140, 0, 16), (-184, 0, 26)], [38, 25, 15, 6], 0, 16)
    p.melt(body, ('#FF92E7', 'velvet'), 3.4, 9, 900)
    seam = [(q.x, q.y) for q in curve([(-44, 48), (-38, 72), (-18, 88), (4, 91), (26, 82), (42, 62)], 3)]
    p.tube(drape(p, seam, first, .3), 1.2, INK, 4)
    for (a, b), (c, d) in zip(seam[1:-1:2], seam[2::2]):
        across = Vector((b - d, c - a)).normalized() * 6
        p.tube(drape(p, [(a + across.x, b + across.y), (a, b), (a - across.x, b - across.y)], first, .5), 1.2, INK, 4)
    p.tube(drape(p, curve([(40, 50), (58, 45), (78, 50), (96, 55)], 3), first, .3), 1.2, INK, 4)
    for y in (-9, 12):
        p.ball((66, y, 69), 6.5, ('#FFFFFF', 'plastic'), 12)
        p.ball((69, y - 4, 71.5), 2.8, INK, 10)


# ---------- the pictures ----------

def pictures(p):
    """The printed cat and dog stay. Each has a new frame around it: a flower on two feet, and a moulded one with a strut."""
    prints = [Vector(q) for q in ((79, 250, 826), (69, 245, 860), (80, 283, 878), (71, 276, 908), (92, 276, 811), (59, 252, 920), (37, 369, 852), (52, 400, 895))]
    p.keep(where=lambda c: any((c - q).length < 2 for q in prints))
    pink, blue = '#F4AAE7', '#73BEF7'
    p.stand((75.1, 263.9, 868.1), turned(x=-11.58, z=68.33))
    oval = lambda k, y, n: [Vector((-.9 + 46.5 * k * cos(2 * pi * i / n), y, -6 + 63.5 * k * sin(2 * pi * i / n))) for i in range(n)]
    rims = [[Vector((x, y, z)) for x, z in petals(63 - d, 15, 8, 10, 1.18)] for y, d in ((6, 1.5), (4, 0), (-4.5, 0), (-7.5, 1.4))]
    p.loft(rims + [[a.lerp(b, k) for a, b in zip(rims[-1], oval(.99, y, 80))] for k, y in ((.3, -18), (.86, -9), (1, 2.5))], pink)
    p.loft([oval(k, y, 36) for k, y in ((1.12, -2), (1.12, -7.6), (1.1, -10), (1.07, -11.3), (1.03, -11.3), (1, -10), (.985, -7.6), (.985, 2))], ('#FFD3F4', 'plastic'), caps=False)
    p.stand((72, 256.5, 781), turned(z=68.33))
    for x in (-28, 28):
        p.stack((x, 0, 0), [(0, 28, 38, 9), (4, 31, 41, 11), (13, 26, 34, 11), (28, 15, 18, 7)], '#3A84BF', steps=3)
    p.stand((46.5, 383.3, 873.9), turned(x=-9.67, z=51.48))
    surround(p, (0, 1, 0), oblong(154.5, 187, 11, 3), [(x + .5, z) for x, z in oblong(112, 140, 4, 3)], 14, 5, blue, FRONT)
    surround(p, (.5, 1, 0), oblong(114, 142, 5, 3), oblong(98, 126, 2, 3), 7, 2, '#3A84BF', FRONT)
    p.slab((0, 36, -40), oblong(60, 110, 8), 5, 1.5, blue, FRONT @ turned(x=-24), steps=1)


# ---------- music and drawing ----------

def speaker(p, at):
    """A box with a round rim, and in it a cone for the low notes and a small one for the high, each in its ring."""
    body, cone, ring = ('#AA66E4', 'plastic'), ('#63288C', 'dull_plastic'), ('#3F1960', 'rubber')
    p.stand(at, EAST)
    side = [(x, z + 92.5) for x, z in oblong(134, 185, 7, 4)]
    shell(p, (0, 0, 0), side, [(0, -146), (0, -3), (1.8, -.7), (4.6, 0), (5.9, -.5), (6.7, -1.5), (6.9, -2.8)], body, FRONT, caps=False)
    p.slab((0, 7, 0), inset(side, 6), 10, 0, body, FRONT, holes=[arc((0, 58.5), 47, 0, 340, 17), arc((0, 148.5), 24.5, 0, 330, 11)])
    for z, r, n in ((58.5, 47, 28), (148.5, 24.5, 20)):
        p.turn((0, 2, z), [(r + 3.2, -1), (r + 3, 1.8), (r + 1.8, 3.2), (r, 3.4), (r - 2.5, 1.4), (r - 4.5, 2.2), (r - 6.5, 2), (r - 8.5, .6), (r * .42, -9), (r * .36, -5.6), (0, -3.4)],
               [ring] * 7 + [cone] + [ring] * 2, FRONT, n)


def bag(p):
    """A soft bag with a deep fold in each side, a flap with a button, and a strap."""
    pink, power = ('#EC5FC0', 'vinyl'), .7
    levels = [(0, 64, 33), (3, 75, 41), (12, 81, 46), (38, 77, 42), (70, 65, 34), (98, 53, 26), (120, 44, 19), (133, 37, 12), (139, 29, 6)]

    def edge(z):
        """Half the width and half the depth of the bag at a height."""
        (a, wa, da), (b, wb, db) = next(pair for pair in zip(levels, levels[1:]) if z <= pair[1][0])
        k = (z - a) / (b - a)
        return wa + (wb - wa) * k, da + (db - da) * k
    p.stand((-15.6, -214.2, 536), turned(z=135.5))
    rings = []
    for z, w, d in levels:
        ring = []
        for a in (radians(10 * k) for k in range(36)):
            fold = 1 - .34 * exp(-(sin(a) / .3) ** 2) * sin(pi * min(1, (z + 14) / 150))
            wave = 1 + .05 * cos(6 * a) * (1 - z / 139)
            ring.append((w * fold * abs(cos(a)) ** power * (1 if cos(a) > 0 else -1), d * wave * abs(sin(a)) ** power * (1 if sin(a) > 0 else -1), z))
        rings.append(ring)
    p.loft(rings, pink)
    rows = [[(-36 + 9 * k, 9, 137) for k in range(9)], [(-36 + 9 * k, 1, 143) for k in range(9)]]
    for z, wide in ((138, 38), (126, 40), (113, 40), (103, 37.5), (95, 32), (89, 24), (86, 14)):
        w, d = edge(z)
        rows.append([(x, -d * max(0, 1 - abs(x / w) ** (2 / power)) ** (power / 2) - 3, z) for x in (wide * (k / 4 - 1) for k in range(9))])
    p.sheet([row[::-1] for row in rows], ('#F47FD0', 'vinyl'), 3)
    p.turn((0, -edge(101)[1] - 3, 101), [(0, -2), (8, -2), (8, 2.4), (6.6, 4), (4, 3), (0, 3)], '#FA5C84', FRONT, 12)
    p.stand()
    path = curve([(22, -252, 624), (14, -268, 650), (-10, -268, 690), (-58, -236, 722), (-104, -186, 730), (-132, -148, 716), (-134, -132, 692), (-108, -146, 668), (-70, -168, 654), (-44, -186, 648)], 3)
    across = [(b - a).cross(Vector((1, 0, 0))).normalized() * 6.5 for a, b in zip([path[0], *path], [*path[1:], path[-1]])]
    p.sheet([[q - v, q + v] for q, v in zip(path, across)], ('#6D3FA2', 'vinyl'), 3)
    p.turn((25, -250, 632), [(4.4, -3), (4.2, 1.6), (2.6, 3), (0, 3.4)], '#FA5C84', turned(y=90), 10)


def crayons(p):
    """A box of card with its lid folded back, and three rows of crayons."""
    card = '#F5E200'
    p.stand((93.2, 196.9, 536), turned(z=58))
    p.box((0, .9, 41.5), (100, 1.8, 83), .7, card, steps=1)
    p.box((0, 65.1, 51), (100, 1.8, 102), .7, card, steps=1)
    for x in (-49.1, 49.1):
        p.slab((x, 0, 0), [(.5, 0), (65.5, 0), (65.5, 102), (.5, 83)], 1.8, .7, card, SIDE, steps=1)
        p.slab((x, 0, 0), [(66, 102), (104, 139.5), (105.5, 143), (86.5, 161.5)], 1.8, 0, card, SIDE)
    p.sheet([[(x, y, z) for x in (-50, 50)] for y, z in ((66, 102), (104, 139.5), (106, 142), (105, 144.5), (86, 162))], card, 1.8)
    p.box((0, 33, 22), (101.4, 67.4, 14), 0, '#EF7D00')
    p.box((0, 33, 40), (97, 63, 1), 0, card)
    rows = (('#FF0908', '#39D35A', '#CE49DE', '#FF0C08', '#E1528C'), ('#F4622E', '#AD9E63', '#39CF5A', '#FFFFFF', '#2B2933'), ('#D049D8', '#F7D331', '#8FCB2E', '#1FA58E', '#6BBEA5'))
    for j, (row, tops) in enumerate(zip(rows, ((101, 108, 107, 105, 101), (106, 113, 112, 110, 106), (113, 120, 119, 116, 113)))):
        for k, (paint, top) in enumerate(zip(row, tops)):
            p.turn((19.8 * (k - 2), 9.2 + 18.8 * j, top), [(9, 39 - top), (9, -16), (7.8, -14.4), (3.2, -1.2), (0, 0)], (paint, 'wax'), n=10)


def record_player(p):
    """A wide player with eight knobs, a dial and a slider. A record lies ready under the lid."""
    body, light, dark, steel = '#337A95', '#C9E6FE', '#43464C', ('#D5D8DE', 'chrome')
    p.stand((1, 35, 273), EAST)
    plate(p, (0, 0, 36.5), oblong(352, 246, 7, 3), 63, 3, body)
    p.box((0, 0, 3), (300, 200, 6), 0, ('#2B2933', 'rubber'))
    for x, z in ((-142, 45), (-103, 45), (-64, 45), (-23, 45), (30, 16.5), (69, 16.5), (108, 16.5), (149, 16.5)):
        p.turn((x, -123, z), [(10.5, 0), (9.9, 1.6), (8.7, 2.5), (8.3, 7.4), (7.5, 8.8), (6.1, 9.5), (0, 9.6)], light, FRONT, 12)
        p.box((x, -132.4, z + 4), (1.8, 1, 6.4), 0, dark)
    for x, z, w, h, behind in ((88, 44.5, 130, 17, '#DAF8E8'), (-80, 15, 102, 12, dark)):
        surround(p, (x, -124, z), oblong(w + 9, h + 9, 5, 3), oblong(w, h, 2.5, 3), 5, 1.4, steel, FRONT)
        p.box((x, -123, z), (w + 2, 2, h + 2), 0, behind)
    for k in range(9):
        p.box((32 + 14 * k, -124.2, 40 if k % 2 else 41.5), (1.4, .8, 5 if k % 2 else 8), 0, dark)
    p.box((74, -124.6, 44.5), (2, 1, 16), 0, ('#E0342B', 'plastic'))
    p.box((-104, -127, 15), (12, 6, 15), 1.8, light, steps=1)
    p.turn((-22.4, 1, 68), [(104, .5), (104, 7.5), (100, 8.8), (100, 11), (69, 11), (67, 10), (65, 11), (34, 11), (34, 11.6), (0, 11.6)], [dark] * 3 + ['#000000'] * 5 + [PAGES], n=28)
    p.turn((-22.4, 1, 68), [(3, 11), (3, 16), (0, 17.5)], steel, n=8)
    p.turn((114, 73, 68), [(16.5, 0), (16.5, 5), (13.4, 7.5), (13, 28), (10, 31), (0, 31)], dark, n=12)
    p.tube([(114, 96, 90), (114, 73, 90), (114, -30, 88), (108, -58, 86)], [3.4, 3.4, 3, 3], steel, 10)
    p.tube([(114, 88, 90), (114, 106, 90)], 9, dark, 12)
    p.box((106, -66, 84), (13, 28, 7), 2.4, dark, turned(z=-12), steps=1)
    p.stack((0, 0, 0), [(69, 342, 235, 5, 1, 0), (113, 342, 210, 6, 1, 0), (121, 339, 204.5, 8, 1, 0), (125, 333, 198, 8, 1, 0), (126.5, 324, 189, 8, 1, 0)], '#219BF1', steps=4)
    for x, long in ((8, 106), (32, 72)):
        p.slab((x, 23, 126.4), oblong(long, 4.4, 2.2), 1, 0, '#ECEDEE', turned(z=51.5))


def flying_disc(p):
    """A throwing disc on its edge, its upper side out: a curled rim and rings that give the thumb a hold."""
    p.stand((14.7, 164.7, 125), turned(z=59))
    p.turn((0, 0, 0), [(0, 8), (31, 8), (33, 8.9), (35, 8.9), (37, 7.9), (57.5, 7.2), (59.5, 8.1), (61.5, 8), (63.5, 6.8), (78, 5), (84, 1.6), (88, -3), (90, -8.6), (89, -13), (86.6, -14), (85, -11), (83.4, -3.4), (77.5, 1), (0, 4)],
           '#FF964B', FRONT, 36)


def drawing_toy(p):
    """A red toy to draw on: two knobs move a line over the grey screen."""
    red, dark, white = ('#FF2818', 'plastic'), ('#940000', 'plastic'), ('#FFFFFF', 'plastic')
    p.stand((-17.5, 406, 124.6), turned(x=-18.5, z=14.8))
    surround(p, (0, -3.7, 0), oblong(252, 182, 20, 4), [(x, z + 8) for x, z in oblong(222, 128, 8, 4)], 16, 4.5, red, FRONT)
    plate(p, (0, 7.5, 0), oblong(246, 176, 18, 4), 8, 2.5, dark, FRONT)
    plate(p, (0, 1, 18), oblong(212, 104, 6, 3), 6, 1.5, ('#8E9098', 'glass'), FRONT, back=False)
    star = lambda r: [(-52 + r * (1 - .56 * (k % 2)) * sin(a), 22 + r * (1 - .56 * (k % 2)) * cos(a)) for k, a in ((k, radians(36 * k)) for k in range(10))]
    p.slab((0, -2.2, 0), star(34), 1, 0, INK, FRONT, holes=[star(29)[::-1]])       # somebody drew it
    for k in range(17):
        p.box((-104 + 13 * k, 3, -42 if k % 4 else -44), (1.6, 2, 7 if k % 4 else 11), 0, INK)
    for x in (-60, 60):
        p.turn((x, -11.7, -70), [(13.5, -1), (13.5, 2.4), (12.8, 4), (11.6, 4.9), (11, 11), (9.9, 12.5), (8.4, 13.2), (0, 13.2)], white, FRONT, 18)
