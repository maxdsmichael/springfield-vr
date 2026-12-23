"""The baby's things: the crib, the mobile over it, the changing table, the pacifier and the walker."""
from math import copysign, cos, floor, pi, radians, sin, sqrt, tau

from mathutils import Matrix, Vector

from . import draw
from .kit import X, Y, Prop, arc, curve, oblong, soft, turned

STEEL = ('#C9CDD2', 'chrome')
FRONT, BACK = turned(x=90), turned(x=-90)      # a plate or a button drawn flat looks at -y, or at +y


def ring(r, wire, n=12):
    """The profile of a round ring for the lathe: r to the middle of the wire."""
    return [(r + a, b) for a, b in arc((0, 0), wire, -90, 270, n)]


def bead(r, wide, z, tall, reach=65, n=6):
    """The profile of a turned ball on a rod: r at its waist, `wide` more than a sharp edge, from the bottom up."""
    return [(r - wide + wide * a, z + tall * b) for a, b in arc((0, 0), 1, -reach, reach, n)]


def limb(p, points, paint, steps=4, **more):
    """A tube that changes its width: each point is (x, y, z, radius), and for a fin also how thick it is."""
    line = curve([(*q[:4], q[4] / q[3] if len(q) > 4 else 1) for q in points], steps)
    p.tube([q[:3] for q in line], [q[3] for q in line], paint, flat=[q[4] for q in line], **more)


def cord(p, z, w, d, r, paint):
    """Piping around a cushion of w by d. Ten sides: with eight, every side would show as a hard band."""
    p.tube([(x, y, z) for x, y in oblong(w, d, r, 12)], 3.3, paint, 10, ref=(0, 0, 1), closed=True)


def facing(way):
    """The turn that makes something drawn flat look this way."""
    return Vector((0, 0, 1)).rotation_difference(Vector(way)).to_matrix()


def gather(t):
    """Draws the points of a quilt towards its seams, where the cloth bends most. t counts the cushions."""
    k = floor(t + 1e-6)
    return k + .5 + .5 * copysign(abs(2 * (t - k) - 1) ** .55, t - k - .5)


# ---------- the crib ----------

def spindle(p, at, tall, paint):
    """A turned bar: a ball near each end and a soft belly between them. Its ends are let into the rails."""
    half = [(11, 0), *bead(18, 12, 41, 11), (14.6, tall * .26), (17, tall * .5)]
    p.turn(at, half + [(r, tall - z) for r, z in half[-2::-1]], paint, n=16)


@draw('maggies-room/crib')
def crib(p: Prop):
    """Two arched ends on posts with bun feet, turned bars with ball ends, a buttoned mattress and a frilled pillow."""
    wood, orange, thread = '#E6A370', '#FF8600', ('#FFC277', 'linen')
    p.stand(turn=turned(z=.62))                    # the old one stands a little askew
    for side, out in ((-1, FRONT), (1, BACK)):
        y = side * 647.8
        arch(p, y, wood)
        p.box((0, side * 650.7, 95), (610, 42, 66), 13, wood)
        p.box((0, side * 608, 283), (642, 32, 30), 7, wood)                 # a rail behind the bars carries the board
        for x in (-333.3, 333.3):
            p.turn((x, y, 0), [(0, 0), *bead(29, 27, 22, 22.6, 74, 7), (15, 48), (15, 62)], wood, n=24, oval=(1, .86))
            p.stack((x, y, 0), [(52, 58.4, 47.5, 14), (870, 58.4, 47.5, 14)], wood, 6, steps=4)
            p.turn((x, y, 0), bead(23, 14, 882, 18, 70), wood, n=24, oval=(1, .84))        # a bead joins the arch to the post
            for z in (97.3, 819.6):                                       # wooden buttons over the bolts
                p.turn((x, side * 670.8, z), [(21, -4), (21, 4), (18.6, 7.4), (15.4, 8), (14, 7), (12.4, 8.6), (6.5, 10.6), (0, 11)], wood, out, 20)
        for k in range(-2, 3):
            spindle(p, (108.8 * k, side * 650.7, 122), 840 - 6 * abs(k), wood)
    for x in (-326, 326):
        for z in (95, 818):
            p.box((x, 0, z), (44.5, 1252, 66), 15, wood)
        for k in range(8):
            spindle(p, (x, 10.5 + 144.9 * (k - 3.5), 122), 669, wood)
    p.slab((0, 0, 318.6), oblong(578, 1249, 12), 42, 6, wood)

    def quilt(q, n):
        """Three cushions across and seven along, gathered at the buttons."""
        u, v = (q.x / 231 + 1) * 1.5, (q.y / 580 + 1) * 3.5
        puff = 0
        if max(abs(q.x) - 231, abs(q.y) - 580) <= .5 and n.z > 0:
            puff = (abs(sin(pi * u)) * abs(sin(pi * v))) ** .45
            q.x, q.y = (gather(u) / 1.5 - 1) * 231, (gather(v) / 3.5 - 1) * 580
        q.z -= max(0, n.z) * 17 * (1 - puff)

    p.cushion((0, 0, 421), (552, 1249, 164), (45, 45, 38), orange, quilt, steps=(22, 45, 6))
    for z in (350, 473):
        cord(p, z, 553, 1250, 45, thread)
    for i in (-.5, .5):
        for k in range(-3, 3):
            p.ball((154 * i, 165.7 * (k + .5), 488), (10, 10, 5), thread, 10)

    def plump(q, n=None):
        a, b = q.x / 164, q.y / 112
        q.z *= 1 - .2 * a * a - .15 * b * b
        q.x, q.y = q.x * (1 - .06 * b * b), q.y * (1 - .08 * a * a)
        return q
    lean, at = turned(x=47), Vector((0, 529, 594))
    p.cushion(at, (328, 224, 138), (66, 66, 69), orange, plump, lean, (20, 16, 8))
    frill(p, at, lean, 326, 222, 64, 20, thread, plump)


def arch(p, y, paint):
    """The bent top of an end: one thick piece of wood with full round edges, a foot at each side."""
    rows = []

    def row(out, inn, less=0):                                      # less: how far the foot is rounded off there
        out, inn = Vector(out), Vector(inn)
        mid, way = (out + inn) / 2, (out - inn).normalized()
        rows.append([(mid.x + way.x * a, y + b, mid.y + way.y * a) for a, b in oblong((out - inn).length - 2 * less, 47.5 - 2 * less, 16 - less, 4)])
    foot = ((892, 6), (893.8, 1.8), (898, 0))
    for z, less in foot:
        row((362, z), (304, min(z, 896.5)), less)
    for k in range(25):
        c = cos(pi * k / 24)
        x = copysign(abs(c) ** .77, c)
        inn = 950 - 14 * x * x - 38 + sqrt(38 ** 2 - max(0, abs(304 * x) - 266) ** 2)
        row((362 * x, 925 + 125 * sin(pi * k / 24) ** 1.11), (304 * x, inn))
    for z, less in foot[::-1]:
        row((-362, z), (-304, min(z, 896.5)), less)
    p.loft(rows, paint)


def frill(p, at, turn, w, h, r, wide, paint, bend):
    """A ruffle around the seam of a pillow of w by h: it stands in waves, and they grow to the hem."""
    seam, hem = ([Vector((*q, 0)) for q in oblong(w + 2 * k, h + 2 * k, r + k, 8)] for k in (0, wide))
    ends = list(zip(seam + seam[:1], hem + hem[:1]))
    walk = [0]
    for (a, _), (b, _) in zip(ends, ends[1:]):
        walk.append(walk[-1] + (b - a).length)
    rows = [[], [], []]
    for k in range(145):
        s, i = walk[-1] * k / 144, 1
        while walk[i] < s - 1e-6:
            i += 1
        t = (s - walk[i - 1]) / (walk[i] - walk[i - 1])
        a, b = (ends[i - 1][j].lerp(ends[i][j], t) for j in (0, 1))
        wave = sin(tau * 24 * k / 144)
        for row, m in zip(rows, (0, .5, 1)):
            q = bend(a.lerp(b, m))
            row.append(at + turn @ Vector((q.x, q.y, 7.5 * wave * m ** .7)))
    p.sheet(rows, paint, 2.6)


# ---------- the mobile ----------

def dowel(p, at, half, paint, turn, knots, thread):
    """A painted rod with a ball on each end. knots: how far from its middle a thread is wound around it."""
    end = [(10.4 * a, -half + 10.4 + 10.4 * b) for a, b in arc((0, 0), 1, -90, 56, 8)] + [(6.4, 23 - half), (7.4, 40 - half), (7.6, 0)]
    p.turn(at, end + [(r, -z) for r, z in end[-2::-1]], paint, turn, 18)
    for s in knots:
        for k in (-1, 0, 1):
            p.turn(Vector(at) + turn @ Vector((0, 0, s + 2.6 * k)), ring(8.6, 1.4, 6), thread, turn, 14)


@draw('maggies-room/mobile')
def mobile(p: Prop):
    """A ceiling hook, and what turns on it: a painted rod with ball ends that carries a soft wooden duck and fish."""
    grey, blue, deep, thread, red, green, white = '#8A9197', '#7583E7', '#555BCB', '#181A1D', '#E4395B', '#45CE18', '#FFFFFF'
    bill, ink, moss = ('#FFB53A', 'plastic'), ('#23202B', 'enamel'), ('#2B8F12', 'plastic')
    p.moving = ''
    p.turn((-8, 21.4, 1000), [(0, -17), (6, -17), (7.4, -15.6), (7.4, -12), (9, -10.6), (17, -9), (24.5, -5.8), (27.8, -2.6), (28.6, 0), (0, 0)], grey)
    limb(p, [(-8.4, 21.4, 990, 4.6), (-8.4, 21, 980, 4.6), (-8.4, 14, 971, 4.6), (-8.4, 6.4, 961, 4.6), (-8.4, 5.4, 950, 4.6), (-8.4, 11, 942.4, 4.6),
             (-8.4, 20.5, 939.8, 4.6), (-8.4, 30, 943, 4.6), (-8.4, 35.6, 951, 4.6), (-8.4, 36.6, 959, 4.4)], grey, 4, n=14)
    p.ball((-8.4, 36.8, 961), 5.8, grey, 14)

    p.moving = 'moving mobile'
    p.turn((-8, 20.5, 934), ring(14.8, 3.9), deep, Y, 28)
    for x in (-12.4, -8, -3.6):                              # the cord is wound around the ring and knotted under it
        p.turn((x, 20.5, 919.2), ring(5.8, 2.2, 8), thread, X, 14)
    p.ball((-8, 20.5, 909.5), (5.4, 5.4, 6), thread, 12)
    p.tube([(-8, 20.4, 912), (-8, 20.4, 268)], 2.4, thread, 8)
    middle, lie = Vector((-8, 21, 266)), turned(x=-101.2, z=3.1)      # the rod hangs a little askew: the duck is lighter
    dowel(p, middle, 184.5, blue, lie, (-150.2, 137.4), thread)
    p.ball((-8, 20.5, 265), (17, 17, 15), deep, 28)
    p.turn((-8, 20.5, 278), soft([(8, 0), (8, 4), (5, 7), (2, 7.4)], [0, 2, 1.5, 0]), deep, n=16)

    def duck(q):
        q.ball((0, -131, 82), (43, 55, 38), red)
        q.ball((0, -100, 90), (32, 33, 26), red)
        limb(q, [(0, -98, 94, 24), (0, -82, 99, 18), (0, -69, 108, 11), (0, -63, 117, 5)], red)
        limb(q, [(0, -148, 92, 30), (0, -156, 118, 22), (0, -160, 134, 22)], red)
        q.ball((0, -160, 139.8), 26, red)
        for side in (-1, 1):                                  # the wings stand out a little
            limb(q, [(side * 34, -148, 86, 12, 8), (side * 41, -128, 88, 18, 8), (side * 40, -106, 96, 13, 7), (side * 33, -90, 106, 6, 5)], red, ref=(0, 0, 1))
    p.melt(duck, red, 2.2, 5, 5200)
    limb(p, [(0, -176, 143, 12, 8), (0, -188, 142, 15.4, 6.4), (0, -199, 142.6, 16, 5), (0, -206, 145, 13, 4.4), (0, -209.6, 147.4, 8, 3)], bill, 3, n=18)
    limb(p, [(0, -176, 135, 10, 5), (0, -190, 134.4, 13, 4), (0, -199, 135.6, 11.6, 3.4), (0, -203, 137, 7, 2.4)], bill, 3, n=18)
    for side in (-1, 1):
        look = Vector((side * .66, -.62, .42)).normalized()
        p.ball(Vector((0, -160, 139.8)) + look * 25.2, (4.6, 4.6, 2.2), ink, 14, facing(look))
    hang(p, (0, -125.8, 295), 125, thread)

    p.stand((-16.8, 157, 35), turned(x=-19.4))                # the fish swims down, nose first
    belly = [(0, -58), (7.5, -56), (9.5, -47), (17, -34), (25.5, -18), (30.4, 0), (30.4, 16), (27.4, 30), (21, 42), (12, 50.5), (0, 54)]

    def fish(q):
        q.turn((0, 0, 0), [(0, -58), *[tuple(v) for v in curve(belly[1:-1], 3)], (0, 54)], green, Y, 32, (.87, 1))
        limb(q, [(0, -12, 18, 20, 9), (0, -20, 34, 18, 6.5), (0, -30, 46, 12, 5.5), (0, -38, 54, 6, 4.5)], green, ref=(0, 1, 0))
        limb(q, [(0, -44, 2, 11, 8), (0, -62, 13, 14, 6.5), (0, -78, 27, 12, 5.5), (0, -91, 39, 6, 4.5)], green, ref=(0, 1, 0))
        limb(q, [(0, -44, -2, 11, 8), (0, -61, -14, 13, 6.5), (0, -75, -29, 11, 5.5), (0, -85, -41, 6, 4.5)], green, ref=(0, 1, 0))
        for side in (-1, 1):
            limb(q, [(side * 20, 9, -13, 9, 6), (side * 25, -3, -17, 11, 5), (side * 27, -17, -21, 7, 4)], green, ref=(0, 0, 1))

    def lines(q):
        """A wide smile and two gills, cut into the wood and painted."""
        q.tube(curve([(-25.2, 25, 1), (-23, 32, -4.6), (-18, 40, -7.6), (-9.4, 49.6, -8.6), (0, 53, -8.8), (9.4, 49.6, -8.6), (18, 40, -7.6), (23, 32, -4.6), (25.2, 25, 1)], 5), 2, moss, 8)
        for side in (-1, 1):
            q.tube([(side * .87 * 30.6 * cos(a), 13 - 8 * cos(a) ** 2, 30.6 * sin(a)) for a in (radians(d) for d in range(-24, 41, 8))], 1.7, moss, 8)
    p.cut(lambda q: q.melt(fish, green, 1.7, 7, 6400), lines)
    for side in (-1, 1):
        p.ball((side * 11.6, 23.4, 19.4), 13, white, 24)
        look = Vector((side * .5, .84, .2)).normalized()
        p.ball(Vector((side * 11.6, 23.4, 19.4)) + look * 12.2, (5, 5, 2), ink, 14, facing(look))
    p.stand()
    hang(p, (-15.5, 155.9, 240), 92, thread)


def hang(p, top, low, thread):
    """A thread from a rod down to the little eye screw of a toy."""
    x, y, z = top
    p.tube([(x, y, z), (x, y, low + 4)], 1.5, thread, 7)
    p.ball((x, y, low + 5), (2.8, 2.8, 3.2), thread, 10)
    p.turn((x, y, low), ring(3.6, 1), STEEL, X, 14)
    p.tube([(x, y, low - 3), (x, y, low - 14)], 1.2, STEEL, 8)


@draw('maggies-room/moving mobile cross bar')
def cross_bar(p: Prop):
    dowel(p, (0, 0, 0), 182, 0, X, (-161, 161), ('#1A1010', 'linen'))


@draw('maggies-room/moving mobile thread west', 'maggies-room/moving mobile thread east')
def short_thread(p: Prop):
    p.tube([(0, 0, 62), (0, 0, -61)], 1.5, 0, 7)
    p.ball((0, 0, -58.6), (2.8, 2.8, 3), 0, 10)


@draw('maggies-room/moving mobile sun')
def sun(p: Prop):
    """A wooden ball, painted as a sun on both sides: a smiling face in a crown of rays."""
    ray, ink = ('#FF9A2E', 'plastic'), ('#23202B', 'enamel')
    p.ball((0, 0, 0), 33.4, 0, 40)
    p.turn((0, 0, 0), [(5, 31), (5, 34), (3.6, 35.2), (0, 35.4)], 0, n=16)       # the plug that holds the thread
    for side in (-1, 1):
        on = lambda y, z: Vector((side * sqrt(33.6 ** 2 - y * y - z * z), y, z))
        for k in range(9):
            rows = []
            for m in range(7):
                out, wide = radians(42 + 5.8 * m), radians(17.5 * (1 - m / 6.3))
                rows.append([34.6 * Vector((side * cos(out), sin(out) * cos(a), sin(out) * sin(a)))
                             for a in (tau * (k + .25) / 9 - side * wide * (j / 2 - 1) for j in range(5))])
            p.sheet(rows, ray, 1.8)
        for y in (-7, 7):
            p.ball(on(y, 4.6), (2.6, 3.7, 1.6), ink, 14, facing(on(y, 4.6)) @ turned(z=90 - side * 90))
        p.tube(curve([on(-10.4, -4.6), on(-6, -9), on(0, -10.8), on(6, -9), on(10.4, -4.6)], 4), 1.3, ink, 8)


@draw('maggies-room/moving mobile ring')
def swim_ring(p: Prop):
    """The pink ring: a little swim ring with white bands, for the duck and the fish."""
    p.turn((0, 0, 0), ring(25.4, 9.5, 16), 0, X, 44)
    for k in range(4):
        path = [(0, 25.4 * cos(a), 25.4 * sin(a)) for a in (tau * (k + .5) / 4 + radians(d) for d in (-14.3, -14, -7, 0, 7, 14, 14.3))]
        p.tube(path, [9, *[10.1] * 5, 9], ('#F6F1E6', 'plastic'), 16, caps=False)     # its ends go down into the ring
    for x in (-1.3, 1.3):
        p.turn((x, 0, 25.4), ring(9.8, 1.4, 6), ('#1A1010', 'linen'), Y, 20)      # the thread goes around it twice


# ---------- the changing table ----------

PIPING = ('#7FB4DE', 'vinyl')
CHANNEL = 725 / 7                  # the mat is welded across in seven channels, and the rolls beside it are gathered there


def swell(y):
    """How full the mat is at y: 0 in the weld between two channels, 1 in the middle of one, and full to the very ends."""
    t = min(max(y, -310), 310) / CHANNEL + .5
    return abs(sin(pi * t)) ** .5


@draw('maggies-room/changing table')
def supplies(p: Prop):
    """What stands loose on the deck: a talc bottle with a sprinkler cap, and two nappy pins with a heart for a head."""
    p.pieces = [piece for piece in p.pieces if piece.points]       # the chest is a cupboard of the room: nothing is left of it here
    white, mint, black = '#FFFFFF', '#99E6E0', '#000000'
    blue, rose = ('#9CC9EC', 'plastic'), ('#F2839B', 'plastic')

    p.moving = 'powder bottle'
    p.stand((22.2, 295.6, 714.5))
    p.turn((0, 0, 0), soft([(0, 3), (30, 3), (33, 0), (40, 0), (39.4, 22), (38.9, 24), (37.1, 72), (36.9, 74), (35.6, 88), (22, 101), (22, 104)],
                           [0, 0, 1, 5, 0, 0, 0, 0, 14, 5, 0], 5), white, n=48)
    band = [(38, 22.6), (39.9, 23.4), (40, 25), (37.9, 71), (37.4, 72.8), (35, 73.4)]
    p.turn((0, 0, 0), band, blue, n=48)                             # the label, all around
    p.cut(lambda q: q.turn((0, 0, 0), [(0, 24), (40.8, 24), (38.7, 72), (0, 72)], rose, n=72),
          lambda q: q.slab((34, -9, 48.5), heart(12), 24, 0, rose, turned(x=90, z=75)), how='INTERSECT')
    rings = []                                                      # a twist cap with grips all around
    for r, z, grip in ((29, 102.6, 0), (30.6, 103.4, 0), (31.2, 105, 1), (30.8, 120.5, 1), (29.4, 123.4, .5), (27.4, 125.4, 0)):
        rings.append([((r + grip * .75 * cos(22 * a)) * cos(a), (r + grip * .75 * cos(22 * a)) * sin(a), z) for a in (tau * k / 88 for k in range(88))])
    p.loft(rings, white, caps=False)
    p.turn((0, 0, 0), [(20, 102.6), (29, 102.6)], white, n=44)

    def holes(q):
        for k in range(8):
            r, a = (12.6, tau * k / 7) if k < 7 else (0, 0)
            q.turn((r * cos(a), r * sin(a), 0), [(0, 128), (2.1, 128), (2.1, 140), (0, 140)], black, n=12)
    dome = [(0, 124), (27.8, 124), (27.8, 125.2), (25, 127.6), (22.6, 128.6), (21.4, 130.8), (18, 133), (10, 134.7), (0, 135.2)]
    p.cut(lambda q: q.turn((0, 0, 0), dome, white, n=44), holes, .5)

    for name, x, y, way in (('closed pin north', 102.5, 601.2, -39.4), ('closed pin south', 91.7, 513.3, -6.1)):
        p.moving = name
        p.stand((x, y, 714), turned(z=way))
        coil = [(9.2 * cos(a) - 4, 9.2 * sin(a), 1.25 + 3.4 * k / 34) for k, a in ((k, radians(-94.9 - 530.2 * k / 34)) for k in range(35))]
        p.tube([(58, -12.6, 2.9), (48, -11.7, 2.9), *coil, (48, 11.7, 2.9), (58, 12.6, 2.9)], 1.2, STEEL, 10)      # one wire: arm, coil, arm
        for side in (-1, 1):                                        # two sleeves lead it into the head
            p.tube([(45, side * 11.5, 2.9), (54, side * 12.2, 2.9)], 2.2, mint, 12)
        p.loft([[(67.4 - y * k * 1.06, x * k, z) for x, y in heart(20.4)] for z, k in ((0, .86), (.5, .94), (1.6, 1), (3.2, 1), (4.6, .95), (5.5, .86), (5.8, .74))], mint)
        p.slab((67.8, 0, 5.6), heart(11.6), 1.4, .65, mint, turned(z=90))


def heart(w):
    """The outline of a round heart, 2 w wide and a little lower: a notch at the top and a soft point."""
    side = [(.12, .66), (.3, .84), (.56, .9), (.84, .76), (1, .4), (.94, -.02), (.7, -.42), (.36, -.74)]
    line = [(0, .5), *side, (0, -.88), *[(-x, y) for x, y in side[::-1]], (0, .5)]
    return [tuple(q * w) for q in curve(line, 3)[:-1]]


@draw('maggies-room/changing table deck')
def deck(p: Prop):
    """The top of the chest: a flat board in a frame with a round lip, so that nothing rolls off, over a moulding."""
    def plate(front, side, wall, r):                                # round at the front, square at the wall
        return soft([(260 - front, 656 - side), (wall - 260, 656 - side), (wall - 260, side - 656), (260 - front, side - 656)], [r, 6, 6, r], 7, True)
    p.slab((0, 0, 6), plate(0, 0, 0, 26), 30, 5.8, 0, holes=[plate(13, 13, 10, 13)])
    p.slab((0, 0, 7), plate(12, 12, 9, 14), 18, 0, 0)
    p.slab((0, 0, -11.5), plate(8, 5, 0, 20), 9, 3.6, 0)


@draw('maggies-room/changing pad')
def mat(p: Prop):
    """A padded mat in vinyl: seven plump channels, a raised rim at the head and the foot, and piping where it is sewn."""
    def welded(q, n):
        if n.z <= 0:
            return
        x, y = q.x / 175, abs(q.y)
        rim = sin(pi * min(1, (y - 258.9) / 128)) if y > 258.9 else 0
        flat = max(0, 1 - max(0, abs(x) - 1) * 6)                   # it is level under the rolls
        q.z += n.z * (10 * rim - (14 * (1 - swell(q.y)) + 3 * (1 - x * x)) * flat)
        if y < 362.6:
            t = q.y / CHANNEL + .5
            q.y = (gather(t) - .5) * CHANNEL
    p.cushion((0, 0, 0), (470, 805, 126), (42, 40, 40), 0, welded, steps=(14, 52, 6))
    for z in (-24, 22):
        cord(p, z, 471, 806, 42, PIPING)


@draw('maggies-room/changing pad roll west', 'maggies-room/changing pad roll east')
def bolster(p: Prop):
    """A soft roll along the side of the mat: gathered at every weld, its ends drawn in to a button."""
    side = [(30.2 - 5 * (1 - swell(y)), y) for y in (310 * k / 28 for k in range(29))]      # from the middle to the last weld
    side += [(30.2, 352), (30, 380), *arc((18, 388), 12, 0, 80, 5), (13, 397.6), (6, 395.4), (0, 395)]
    p.turn((0, 0, 0), [(r, -y) for r, y in side[:0:-1]] + side, 0, Y, 26)
    for end in (-1, 1):
        p.turn((0, end * 389, 0), ring(30, 2.6, 10), PIPING, Y, 26)
        p.ball((0, end * 396.6, 0), (7, 5, 7), PIPING, 16)


@draw('maggies-room/coral teether', 'maggies-room/mint teether')
def teether(p: Prop):
    """A ring to bite on, moulded in one piece: six smooth beads, and between them links with ribs for sore gums."""
    line = []                                                       # how far around the ring, and how thick it is there
    for k in range(6):
        line += [(60 * k + 15 - 20 * cos(a), 8 + 5.4 * sin(a) ** .8) for a in (pi * m / 10 for m in range(11))]
        line += [(60 * k + 35 + 20 * m / 12, 8.4 + .8 * (m % 4 == 2) + .4 * (m % 2)) for m in range(1, 12)]
    p.tube([(42.2 * cos(radians(a)), 42.2 * sin(radians(a)), 0) for a, _ in line], [r for _, r in line], 0, 20, ref=(0, 0, 1), closed=True)


# ---------- the pacifier ----------

@draw('maggies-room/pacifier')
def pacifier(p: Prop):
    """A dished shield with two holes to breathe through, a soft cherry teat, and a ring that hangs in a hinge under it."""
    red, shell, teat = ('old', 0), ('old', 1), ('old', 2)
    rim = curve([(23, 1), (20.6, 13), (12, 20.8), (0, 20.6), (-12, 20.8), (-20.6, 13), (-23, 1), (-20.4, -12), (-11.4, -20.6), (0, -22.6), (11.4, -20.6), (20.4, -12)], 4, True)

    def plate(q):                                                   # it bends towards the face, and its edge is rolled
        rings = [(.03, 1), (.3, 1), (.55, 1), (.8, .9), (.87, 1.1), (.92, 1.7), (.97, 1.4), (1, .2), (.97, -1.2), (.92, -1.5), (.8, -1), (.55, -1), (.3, -1), (.03, -1)]
        q.loft([[(k * x, 30 + k * y, 8 + 3.4 * (k * x / 23) ** 2 + 1.2 * (k * y / 22) ** 2 + 1.6 * t) for x, y in rim] for k, t in rings], shell)

    def vents(q):
        for side in (-1, 1):
            q.turn((side * 14, 30, 0), [(0, 0), (3.1, 0), (3.1, 20), (0, 20)], shell, n=24, oval=(1, 1.5))
    p.cut(plate, vents, .7)
    p.turn((0, 30, 0), [(9.4, 8), (9.4, 10.4), (8.6, 11.6), (6.6, 12.2), (5.2, 13.4), (4.8, 15.4), (5.4, 18), *[(8 * cos(a) ** .9, 26 + 10 * sin(a)) for a in (radians(d) for d in range(-30, 90, 12))], (0, 36)], teat, n=28)
    p.turn((0, 30, 0), [(0, .4), (4, .5), (7.2, 1.1), (9.3, 2.6), (10, 4.6), (10, 7.4)], red, n=28)       # the button at the back
    p.slab((0, 30, .6), heart(5.4), 1.4, .4, teat, turned(x=180), steps=1)
    p.turn((0, 0, 3.8), ring(13.9, 3.6, 12), red, n=40)
    p.box((0, 18.4, 4.6), (9.4, 12, 6.4), 2.2, red)
    p.turn((-6.6, 13.9, 4.4), soft([(0, 0), (4.7, 0), (4.7, 13.2), (0, 13.2)], [0, 1.6, 1.6, 0], 3), red, X, 20)


# ---------- the walker ----------

CUP = [(9.6, -10), (12, -9), (13, -6), (12.6, -1), (10.6, 6), (7, 9.6)]       # a collar where a tube goes in
RED, BLUE = ('#F0574A', 'plastic'), ('#4E9BE0', 'plastic')


@draw('tv-room/walker')
def walker(p: Prop):
    """A baby walker: a bent tube on ball castors, posts that telescope, a moulded tray with beads to play, a stitched seat."""
    navy, cream, lime, black = '#033D77', '#FEF3AB', '#B7D855', '#000000'
    p.stand((-2.2, 1.2, 0), turned(z=-29.7))

    # the frame
    p.tube([(x, y + 10, 63) for x, y in oblong(370, 366, 56, 8)], 11.6, lime, 16, ref=(0, 0, 1), closed=True)
    for side in (-1, 1):
        for y, trail in ((166, 65), (-157, 205 if side < 0 else 120)):
            castor(p, side * 178, y, trail, black, cream, lime)
        foot, top = Vector((side * 180.5, 166, 63)), Vector((side * 180.5, 106, 230))
        way = (top - foot).normalized()
        p.tube([foot, top], 7.6, lime, 14)
        p.turn(foot + way * 14, CUP, cream, facing(way), 18)
        p.turn(top - way * 7, CUP, cream, facing(-way), 18)

        x = side * 182                                              # the upper tube slides in the lower one, and a knob locks it
        p.tube([(x, -103.5, 150), (x, -103.5, 230)], 7.6, lime, 14)
        p.turn((x, -103.5, 0), [(10.4, 64), (10.4, 146), (12.6, 148), (12.6, 156), (10.8, 158), (7, 158.4)], lime, n=20)
        p.turn((x, -103.5, 73), CUP, cream, n=18)
        p.turn((x, -103.5, 225), CUP, cream, turned(x=180), 18)
        limb(p, [(x, -101, 188, 5), (x, -92, 199, 5), (x, -82, 212, 5), (x, -72, 226, 5)], lime, 3, n=10)
        out = X if side > 0 else X @ turned(x=180)
        lobes = [[(r + 1.7 * g * cos(5 * a)) * Vector((cos(a), sin(a), 0)) + Vector((0, 0, z)) for a in (tau * k / 30 for k in range(30))]
                 for r, g, z in ((5, 0, -3), (5.4, 0, 1), (10, 1, 1.6), (12.4, 1, 4), (12, 1, 7), (9, .8, 8.8), (5, .2, 9.2))]
        p.loft([[Vector((x + side * 12, -103.5, 150)) + out @ q for q in row] for row in lobes], cream)
        p.turn((side * 196, -163, 239), [(8, -1), (8, 1.4), (6.4, 3), (3, 3.9), (0, 4)], STEEL, out, 18)       # the bolt that holds the back

    # the tray
    def tray(k, end):
        """Its outline, k inside the edge."""
        out = [((197 - k) * cos(a), 50 + (217.6 - k) * sin(a)) for a in (pi * i / 40 for i in range(41))]
        inn = [((155 + k) * cos(a), 3 + (84 + k) * sin(a)) for a in (pi * i / 28 for i in range(28, -1, -1))]
        line = [*out, (k - 197, k - 185), (-155 - k, k - 185), *inn, (155 + k, k - 185), (197 - k, k - 185)]
        return soft(line, [0] * 41 + [end, end] + [0] * 29 + [end, end], 6, True)

    def on(degree, r=203):
        """A spot on the bow through the hollow: it follows the curve of the tray."""
        a = radians(degree)
        return r * sin(a), r * cos(a) - 40
    bean = [on(17.4 - 34.8 * k / 14, 224) for k in range(15)] + arc(on(-17.4), 21, 107.4, 287.4, 12)[1:-1]
    bean += [on(34.8 * k / 12 - 17.4, 182) for k in range(13)] + arc(on(17.4), 21, 252.6, 432.6, 12)[1:-1]
    skin = [(10 - 10 * cos(a), z + 10 * sin(a)) for z, turns in ((234, range(-90, 1, 18)), (244.4, range(0, 91, 18))) for a in map(radians, turns)]
    p.cut(lambda q: q.loft([[(*spot, z) for spot in tray(k, 20.5 - k)] for k, z in skin], cream),
          lambda q: (q.slab((0, 0, 260), tray(11, 9.5), 20, 0, cream), q.slab((0, 0, 256), bean, 44, 0, cream)), 2.2)
    p.tube([(*on(25 - 50 * k / 14), 247.4) for k in range(15)], 2, STEEL, 10)
    for a, wide, high, paint in ((13.4, 9, 12.4, RED), (7.2, 11, 11, lime), (1.6, 6, 12.8, BLUE), (-7.6, 11, 11, RED), (-13.6, 8, 12.4, lime)):
        belly = [(high * (.68 + .32 * cos(b)), wide * sin(b)) for b in (radians(d) for d in (-72, -42, -14, 14, 42, 72))]
        p.turn((*on(a), 247.4), [(2, -wide * .9), (high * .6, -wide), *belly, (high * .6, wide), (2, wide * .9)], paint,
               facing((cos(radians(a)), -sin(radians(a)), 0)), 20)
    seat(p, navy, cream)


def castor(p, x, y, trail, tyre, hub, hood):
    """A ball castor: two half balls on one axle under a round hood that turns on its pin. trail: the way it points."""
    a = radians(trail)
    at, lie = Vector((x + 5 * cos(a), y + 5 * sin(a), 25)), turned(z=trail)
    half = [(11, 2.4), (23, 2.4), *[(25 * cos(b), 25 * sin(b)) for b in (radians(d) for d in (12, 22, 32, 42, 50))], (15, 19.8), (14, 19)]
    for way in (lie @ Y, lie @ Y @ turned(x=180)):
        p.turn(at, half, tyre, way, 24)
        p.turn(at, [(14.4, 17), (14.4, 19.8), (12.4, 21.2), (6, 22.6), (0, 23)], hub, way, 20)
    p.turn(at, [(0, -3), (16, -3), (16, 3), (0, 3)], hood, lie @ Y, 16)
    cap = [(28 * cos(b), 28 * sin(b)) for b in (radians(d) for d in (34, 48, 62, 76))]
    p.turn(at, [(r * .9, z * .9) for r, z in cap[::-1]] + cap + [(5, 29)], hood, n=24)
    p.ball((x, y, 63), (16, 16, 15), hub, 18)


def laid(path):
    """A line of (y, z) points to lay something padded on. Answers place(x, s, h) and its length: s millimetres along the
    line, x to the side, h out of it."""
    line = curve(path, 6)
    ways = [(line[min(k + 1, len(line) - 1)] - line[max(k - 1, 0)]).normalized() for k in range(len(line))]
    walk = [0]
    for a, b in zip(line, line[1:]):
        walk.append(walk[-1] + (b - a).length)

    def place(x, s, h):
        s = min(max(s, 0), walk[-1])
        i = next(k for k in range(1, len(walk)) if walk[k] >= s - 1e-6)
        t = (s - walk[i - 1]) / (walk[i] - walk[i - 1])
        at, way = line[i - 1].lerp(line[i], t), ways[i - 1].lerp(ways[i], t).normalized()
        return Vector((x, at.x - way.y * h, at.y + way.x * h))
    return place, walk[-1]


def padding(p, place, ways, wide, high, paint):
    """A stuffed skin over a laid line. ways: the places along it that get a row of points. wide(s): its half width there.
    high(x, s): how far it stands out to the front and to the back."""
    front = (1, .99, .965, .925, .88, .84, .8, .76, .68, .4, 0)
    front += tuple(-c for c in front[-2::-1])
    behind = (-.99, -.965, -.925, -.8, -.4, 0, .4, .8, .925, .965, .99)
    p.loft([[place(c * wide(s), s, high(c * wide(s), s)[0]) for c in front] + [place(c * wide(s), s, high(c * wide(s), s)[1]) for c in behind] for s in ways], paint)


def full(d, edge):
    """How full a pad is at d from its seam, from 0 to 1: a quarter of a circle, `edge` wide."""
    return sqrt(max(.0004, 1 - (max(0, edge - d) / edge) ** 2))


def seat(p, cloth, trim):
    """A padded back that bends into the seat, with a stitched panel, and a sling with bound edges for the legs."""
    place, long = laid([(-232, 497), (-222, 440), (-205, 350), (-190, 280), (-172, 240), (-150, 212), (-130, 199)])

    def wide(s):
        """Half the back at s from its top: a round head, straight sides that open a little, soft corners at the seat."""
        head, foot = max(0, 118 - s) / 118, max(0, s - long + 26)
        return (148 + 6 * min(1, s / 222)) * (1 - head ** 2.5) ** .4 - 26 + sqrt(26 ** 2 - foot ** 2)

    def high(x, s):
        side, head = abs(x) / (148 + 6 * min(1, s / 222)), max(0, 118 - s) / 118
        slope = 2.5 * sqrt((side ** 1.5 / 151) ** 2 + (head ** 1.5 / 118) ** 2)
        d = (1 - side ** 2.5 - head ** 2.5) / max(slope, 1e-6)      # near enough how far the seam is
        corner = Vector((max(0, abs(x) - 128), max(0, s - long + 26))).length
        d = min(d, 26 - corner if corner else 99, long - s)
        seam = max(max(0, 1 - abs(abs(x) - .8 * wide(s)) / 7) * (s >= 40), max(0, 1 - abs(s - 40) / 6) * (abs(x) < .8 * wide(s)))
        puff = 16.4 * full(d, 17)
        return puff * (1 + .1 * (1 - side * side)) - 3.4 * seam, -puff
    ways = [.6, 2, 4.5, 8, 12, 17, 24, 30, 34, 40, 46, 54, 66, 84, 104, 126, 150, 176, 200, 222, 240, 256, 272, 288, 299, 307, 313, long - 4, long - 1.4, long - .4]
    padding(p, place, ways, wide, high, cloth)
    edge = [place(wide(s), s, 0) for s in ways]
    p.tube(edge + [place(60, long, 0), place(-60, long, 0)] + [Vector((-q.x, q.y, q.z)) for q in edge[::-1]], 4.4, trim, 10, closed=True)

    sew = [(.8 * wide(s) - 7, s) for s in range(250, 60, -10)]       # the thread runs just inside the seam
    sew = soft([*sew, (.8 * wide(47) - 7, 47), (0, 47), (7 - .8 * wide(47), 47), *[(-x, s) for x, s in sew[::-1]]], [0] * 19 + [26, 0, 26] + [0] * 19, 5)
    left = 0
    for a, b in ((Vector(a), Vector(b)) for a, b in zip(sew, sew[1:])):
        step = (b - a).length
        while left < step:
            q, way = a.lerp(b, left / step), (b - a) / step
            top = high(q.x, q.y)[0]
            spot = place(q.x, q.y, top + .3)
            x = (place(*(q + way), top + .3) - spot).normalized()
            z = (place(q.x, q.y, top + 2) - spot).normalized()
            p.box(spot, (8, 1.8, 1.4), 0, trim, Matrix((x, z.cross(x), z)).transposed())
            left += 13
        left -= step

    lay, far = laid([(-134, 192), (-120, 172), (-98, 145), (-62, 119), (-10, 108), (38, 117), (71, 146), (91, 186), (105, 232)])
    girth = lambda s: 83 + 15 * (2 * s / far - 1) ** 2

    def hollow(x, s):                                               # it sags between its edges
        rise, puff = 9 * sin(pi * s / far) * (x / girth(s)) ** 2, 8.5 * full(girth(s) - abs(x), 9)
        return rise + puff, rise - puff
    ways = [far * k / 22 for k in range(23)]
    padding(p, lay, ways, girth, hollow, cloth)
    for side in (-1, 1):
        p.tube([lay(side * (girth(s) - 1), s, 9 * sin(pi * s / far)) for s in ways], 7, trim, 10, .62, ref=(0, 0, 1))
