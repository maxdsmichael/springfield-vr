"""China and taps: the bathrooms of the house, the wash rooms of the school and of the bar.

Water stands in most of these. The scripts measured it in the old shapes, so every inside keeps its form, and the drains,
the overflows and the spouts keep their places. A bowl and the tank behind it are separate parts of a room, also where the
real thing is one casting. So each part has its own drawing here, and the drawings meet.
"""
from math import atan2, cos, degrees, pi, sin, tau

from mathutils import Matrix, Vector

from . import draw
from .kit import X, Y, Prop, arc, curve, oblong, soft, turned

CHROME = ('#C9D1D6', 'chrome')
HOLE = ('#454A52', 'iron')                 # what you see in a drain and in a slot
PAD = ('#D6D3C8', 'rubber')


def evenly(line, n):
    """The same line in n even steps. The rings of a loft need that, or its faces twist."""
    line = [Vector(q) for q in line]
    far = [0.0]
    for a, b in zip(line, line[1:]):
        far.append(far[-1] + (b - a).length)
    out, k = [], 0
    for i in range(n + 1):
        want = min(far[-1] * i / n, far[-1] - 1e-9)
        while far[k + 1] < want:
            k += 1
        out.append(line[k].lerp(line[k + 1], (want - far[k]) / (far[k + 1] - far[k])))
    return out


def mirrored(half, z):
    """A whole ring at height z from its right half, which runs from the front (-y) to the back."""
    return [(x, y, z) for x, y in half] + [(-x, y, z) for x, y in reversed(half[1:-1])]


def level(rows, z):
    """The row of a table at height z (its first number), between its two neighbours."""
    k = next((i for i in range(1, len(rows)) if rows[i][0] >= z), len(rows) - 1)
    a, b = Vector(rows[k - 1]), Vector(rows[k])
    return a.lerp(b, min(1, max(0, (z - a[0]) / (b[0] - a[0]))))


def facing(p, wall=1):
    """Turns the drawing so that its back is at +y, whichever wall of the room the thing stands at. The part's place beside
    its fixture tells the way. wall: -1 for a part in front of the middle."""
    at = p.pieces[0].ob.matrix_local.translation * wall
    return p.stand(turn=turned(z=round(degrees(atan2(at.y, at.x)) / 90) * 90 - 90))


# ---------- the toilet ----------

# The base runs on from the bowl into the neck under the tank. The two meet at JOINT with the same lines, and each goes on for
# some millimetres under the skin of the other, so that the light does not break there. All are measured from the middle of
# the bowl: y to the back, z up. NECK: a height, half its width, its back, and the radius of its corners.
JOINT = 186
NECK = curve([(0, 84, 330, 40), (1, 88, 334, 42), (5, 90, 336, 44), (12, 90, 336, 44), (19, 87, 333, 44), (30, 80, 325, 44), (46, 76, 318, 44),
              (70, 74.8, 313.3, 44), (95, 74.5, 311.2, 44), (120, 74.5, 311, 44), (145, 74.5, 314, 44), (172, 74.7, 320.5, 43.6), (200, 75, 332, 42),
              (235, 76, 354, 38), (265, 77.5, 382, 33), (290, 79.5, 411, 27), (312, 82, 436, 21), (330, 85, 452, 16), (346, 88.3, 461, 12),
              (360, 90, 465, 9), (378, 90, 465, 9), (386, 88.3, 463.5, 8), (388.6, 86, 461.5, 7), (389.2, 81, 457, 5)], 2)
TRAP = curve([(-16, 172, 0), (30, 122, 5), (92, 92, 9), (150, 106, 9), (196, 148, 9), (238, 178, 9), (270, 150, 9), (277, 96, 9), (274, 46, 6), (272, 14, 0)], 5)


def neck_width(z):
    return level(NECK, z)[1]


def bump(k):
    """1 in the middle, and softly down to 0 where k is 1."""
    return (1 + cos(pi * min(1, abs(k)))) / 2


def swell(half, z):
    """The pipe that bends up and down through the base shows on its sides as a soft ridge. And the foot has an ear for each bolt."""
    ear = 17 * max(0, min(1, (25 - z) / 11))
    return [Vector((x + max(h * bump(((y - b) ** 2 + (z - c) ** 2) ** .5 / 42) for b, c, h in TRAP) + ear * bump((y - 80) / 44), y)) if x > 40 else Vector((x, y))
            for x, y in half]


def bowl_ring(z, w, front, back, block=0.0):
    """One ring of the toilet: half its width, how far it goes to the front (-y) and to the back. block: 0 is an oval,
    1 has flat sides that run on into the neck."""
    oval = lambda far, a, b: [(w * sin(t), far * -cos(t)) for t in (a + (b - a) * i / 40 for i in range(41))]
    nose, cut = oval(front, 0, pi / 2), pi * .806
    half = evenly(nose + oval(back, pi / 2, cut), 30) + evenly(oval(back, cut, pi), 6)[1:]
    if block:
        narrow = neck_width(z)
        side = [(w + (narrow - w) * t * t * (3 - 2 * t), JOINT * t) for t in (i / 20 for i in range(21))]
        flat = evenly(nose + side, 30) + evenly([(narrow, JOINT + 5), (0, JOINT + 5)], 5)
        half = [a.lerp(b, block) for a, b in zip(half, flat)]
    return half, z


@draw('toilet_bowl')
def toilet_bowl(p: Prop):
    """One china casting: a foot that is bolted down, a waist, the bowl, and a hollow rim that the water runs out of."""
    outside = [(0, 106, 144, 228), (1.2, 110, 148, 228), (5, 112, 150, 228), (13, 112, 149.5, 228), (21, 107.5, 145, 228), (34, 100.5, 137, 228),
               (62, 96.5, 129.5, 228), (95, 96, 128, 228), (128, 98, 130.5, 228), (165, 107, 141, 228), (198, 123, 161, 228), (236, 146, 189, 228),
               (275, 162, 210, 228), (315, 173, 222.5, 228), (343, 178, 228, 229), (351, 178.6, 228.6, 228.6), (358, 182, 232, 232), (367, 185, 235, 235),
               (380, 185, 235, 235), (386.4, 183, 233, 233), (389.4, 178.6, 228.6, 228.6), (390, 172, 222, 222)]
    inside = [(390, 157, 210, 190), (389, 151.6, 204, 184), (385, 148.3, 200.5, 180.5), (374, 147.3, 199.3, 179.3), (366.6, 148.2, 200.2, 180.2),
              (363.4, 151.5, 203.5, 183.5), (359, 153, 205, 185), (353, 148.5, 200, 179), (341, 137, 188, 164), (322, 126, 175.5, 148.5),
              (300, 116, 164, 136), (265, 102, 147, 117), (240, 87.5, 127.5, 97.5), (215, 71, 106, 76), (198, 54.5, 84, 54), (186, 41.5, 65, 35),
              (174, 34, 53, 23), (150, 32, 50, 20)]
    outside = curve(outside, 2)
    rows = [level(outside, row[0]) for row in NECK if row[0] < 205] + [row for row in outside if row[0] > 205]       # below, the rows of the neck
    skin = [swell(*bowl_ring(*row, bump(max(0, row[0] - 190) / 110))) for row in rows]                             # above, the bowl turns round
    p.loft([mirrored(ring, row[0]) for ring, row in zip(skin, rows)] + [mirrored(*bowl_ring(*row)) for row in curve(inside, 2)], 0)
    p.turn((0, -15, 150.6), [(0, 0), (32, 0)], HOLE, n=28, oval=(1, 1.06))
    for k in range(14):                                                          # the water runs out under the rim
        a = tau * (k + .5) / 14
        p.ball((151 * cos(a), -10 + 193.6 * sin(a), 357), (5.5, 1.2, 3), ('#94928A', 'china'), 8, turned(x=-24, z=degrees(a) - 90))
    for side in (-1, 1):                                                         # caps over the bolts in the floor
        p.turn((side * 104, 80, 12), [(12, 0), (12, 6), (11, 11), (8, 15), (4, 16.7), (0, 17)], 0, n=22)


@draw('half-bath/toilet neck', 'bathroom/toilet neck', 'parents-bathroom/toilet neck', 'school-commons/toilet neck',
      'school-commons/girls far toilet neck', 'school-commons/boys toilet neck')
def toilet_neck(p: Prop):
    """The back of the same casting: the base comes down round the outlet, and opens to the wall into a shelf for the tank."""
    lo, hi = facing(p)
    rings = []
    for z, w, back, r in NECK:
        w += .05                                    # no crack at the joint
        half = [(0, JOINT + 9), (w - .1, JOINT - 5), *evenly([(w, JOINT), (w, back - r)], 14),
                *arc((w - r, back - r), r, 0, 90, 8)[1:], *evenly([(w - r, back), (0, back)], 6)[1:]]
        rings.append([(x, y + hi.y - 465, z + lo.z) for x, y, z in mirrored(swell(half, z), z)])
    p.loft(rings, 0)
    p.box((0, hi.y - 92, lo.z + 389), (150, 150, 5), 1.5, 0)                     # the shelf lies a little below the rim: the tank sits on a pad


def oval_ring(w, d, z, y=0, n=72):
    return [(w * cos(tau * i / n), y + d * sin(tau * i / n), z) for i in range(n)]


@draw('half-bath/moving toilet seat', 'bathroom/moving toilet seat', 'parents-bathroom/moving toilet seat', 'school-commons/moving toilet seat',
      'school-commons/girls far toilet seat', 'school-commons/boys toilet seat')
def toilet_seat(p: Prop):
    """A moulded ring that slopes to the hole, on four pads. Two barrels at its back turn on the hinge."""
    lo, hi = facing(p, -1)
    d = hi.y
    slope = curve([(.03, -7), (0, -2.5), (.04, 3), (.2, 7.2), (.45, 10), (.66, 11), (.86, 9.4), (.965, 5), (1, -.5), (.985, -5.5), (.95, -8.4), (.5, -8.4), (.1, -8.4)], 2, True)
    p.loft([oval_ring(118 + 67 * t, d * .64 + d * .36 * t, z) for t, z in slope], 0, closed=True)
    for a in (-128, -52, 34, 146):
        c, q = cos(a / 180 * pi), sin(a / 180 * pi)
        p.stack((152 * c, 190 * q, 0), [(-11, 13, 30, 6), (-8, 15, 32, 7)], PAD, 1, turned(z=a))
    for side in (-1, 1):                                                         # hinge: a line at the height of its middle, 10 mm in from the back
        p.tube([(side * 46, d - 10, 0), (side * 88, d - 10, 0)], 11, 0, 24)
        p.box((side * 67, d - 24, -1), (38, 26, 15), 5, 0)
        p.turn((side * 86, d - 10, 0), [(6.5, 0), (6.5, 4), (5, 5.6), (0, 6)], CHROME, X if side > 0 else X.inverted(), 18)


@draw('half-bath/moving toilet lid', 'bathroom/moving toilet lid', 'parents-bathroom/moving toilet lid', 'school-commons/moving toilet lid',
      'school-commons/girls far toilet lid', 'school-commons/boys toilet lid')
def toilet_lid(p: Prop):
    """A thin moulded shell: a soft dome above, a lip all round, hollow below with two pads."""
    lo, hi = facing(p, -1)
    w, d = hi.x, hi.y
    above = curve([(.02, 9), (.3, 8.9), (.6, 8.3), (.8, 7.2), (.93, 5.2), (.985, 2), (1, -2.5), (.992, -7), (.978, -8.8), (.955, -8.4), (.93, -4), (.88, -.6), (.7, .8), (.3, 1.6), (.02, 1.8)], 2)
    p.loft([oval_ring(w * t, d * t, z) for t, z in above], 0)
    for side in (-1, 1):
        p.stack((side * 100, -148, 0), [(-8.6, 16, 26, 6), (2, 18, 28, 7)], PAD, 1, turned(z=side * -34))
        p.tube([(side * 22, d, 0), (side * 42, d, 0)], 6.4, 0, 16)                # turns between the barrels of the seat
        p.box((side * 32, d - 9, .5), (16, 20, 9), 3, 0)


@draw('half-bath/toilet handle hub', 'bathroom/toilet handle hub', 'parents-bathroom/toilet handle hub', 'school-commons/toilet handle hub',
      'school-commons/girls far toilet handle hub', 'school-commons/boys toilet handle hub')
def toilet_hub(p: Prop):
    lo, hi = facing(p)
    p.turn((0, hi.y, 0), soft([(15, 0), (15, 4), (11, 6.5), (9.5, 11), (7, 15), (0, 15)], 2.5), 0, Y.inverted(), 30)


@draw('half-bath/moving toilet handle', 'bathroom/moving toilet handle', 'parents-bathroom/moving toilet handle', 'school-commons/moving toilet handle',
      'school-commons/girls far toilet handle', 'school-commons/boys toilet handle')
def toilet_handle(p: Prop):
    """The flush lever: a round boss on the hub, and a paddle for two fingers."""
    lo, hi = facing(p)
    p.turn((14.5, hi.y, 0), soft([(6, 0), (8, 2), (8, 13), (6, 17), (0, 18)], 2.2), 0, Y.inverted(), 24)
    path = curve([(14, -2, 0), (4, -4.4, .3), (-8, -5, .2), (-17, -5, -.4)], 5)
    p.tube(path, [4.4 + 3.4 * (i / (len(path) - 1)) ** 1.4 for i in range(len(path))], 0, 20, flat=.56, ref=(0, 0, 1))
    p.ball((-15.5, -5, -.4), (7, 4.4, 7.8), 0, 20)


@draw('school-commons/toilet tank', 'school-commons/girls far toilet tank', 'school-commons/boys toilet tank')
def toilet_tank(p: Prop):
    """The tank of the school, with the lines of the one at home: a glazed box that widens to the top."""
    p.stack((0, 0, p.lo.z), [(0, 456, 140, 24), (16, 476, 158, 28), (200, 492, 172, 29), (356, 500, 180, 30), (369, 498, 178, 29)], 0, 7)


@draw('school-commons/toilet tank lid', 'school-commons/girls far toilet tank lid', 'school-commons/boys toilet tank lid')
def toilet_tank_lid(p: Prop):
    """A china lid: it hangs a little over the tank, and its top is softly raised."""
    p.stack((0, 0, p.lo.z), [(0, 508, 184, 28), (5, 509, 185, 28), (6, 519, 194, 32), (20, 520, 195, 32), (27, 500, 175, 26), (30, 460, 135, 14)], 0, 2.6)


@draw('bathroom/coriolis switch box')
def switch_box(p: Prop):
    """The box beside the children's tank, for the switch that turns the water the other way: a steel box with a pressed cover
    on four screws. The game puts a flag above and one below the switch, so the middle of the cover is flat."""
    front = looking((0, 1, 0))
    p.slab((0, -3, 0), oblong(126, 256, 8), 18, 2, 0, front)
    p.stack((0, 0, 0), [(5, 130, 260, 11), (9.4, 130, 260, 11)], 0, 1.6, front)
    p.stack((0, 0, 0), [(8, 118, 223, 12), (9.6, 118, 223, 12), (12, 111, 216, 9)], 0, .8, front)
    for x in (-53, 53):
        for z in (-120, 120):
            p.screw((x, 9.4, z), 4.4, 0, front @ turned(z=x + z / 2))
    for x in (-1, 1):                                                            # round plates to knock out for a cable
        for z in (-82, 82):
            p.turn((x * 63, -3.5, z), [(0, -1), (6.4, -1), (6.4, .5), (5.6, 1), (0, 1)], 0, looking((x, 0, 0)), 28)


@draw('bathroom/coriolis conduit')
def switch_pipe(p: Prop):
    """The brass pipe of that switch: a nut at the box, and a cap at its other end."""
    p.turn((0, 0, 0), [(0, -52), (9.6, -52), (9.6, 58), (0, 58)], 0, n=32)
    nut(p, (0, 0, 55), 14, 10, 0)
    p.turn((0, 0, 0), soft([(0, 40), (12, 40), (12, 50), (0, 50)], [0, 2, 0, 0]), 0, n=32)
    nut(p, (0, 0, -44), 14, 11, 0)
    p.turn((0, 0, 0), curve([(0, -60), (5, -59.4), (9, -57), (11, -53), (11.4, -48), (0, -48)], 2), 0, n=32)


# ---------- taps ----------

def looking(out, up=(0, 0, 1)):
    """The turn of a drawing whose top (z) points `out` of a wall and whose back (y) points `up`."""
    out, up = Vector(out), Vector(up)
    return Matrix((up.cross(out), up, out)).transposed()


def mouth(p, at, r, tall, paint, turn=None, dark=HOLE):
    """The end of a spout: a collar that looks down, with a round lip and the dark inside it."""
    line = [(0, 2.2), (r * .74, 2.2), (r * .8, .4), (r * .87, 0), (r * .95, .25), (r, 1.3), (r, tall - 1.6), (r - 1.4, tall), (0, tall)]
    p.turn(at, line, [dark] + [paint] * (len(line) - 2), turn)


def tap_knob(p, turn=None):
    """A cast knob with six soft lobes for wet fingers, on a round neck. The coloured drop on top shows how far it is turned."""
    lo, hi = p.stand(turn=turn)
    r, base, top = hi.x, lo.z, hi.z - 1
    tall, n = top - base, 54
    p.turn((0, 0, base), soft([(0, 0), (r * .74, 0), (r * .74, tall * .1), (r * .5, tall * .2), (r * .44, tall * .5)], r * .1), 0, n=36)
    grip = [(.30, .40, 0), (.36, .62, .2), (.40, .86, .8), (.46, .97, 1), (.56, 1, 1), (.78, 1, 1), (.88, .965, 1), (.95, .87, .85), (.985, .70, .4), (1, .46, 0), (1.004, .02, 0)]
    p.loft([[(q * r * c, q * r * s, base + z * tall) for a in (tau * i / n for i in range(n)) for c, s in [(cos(a), sin(a))]
             for q in [k * (1 - .11 * lobes * (.5 - .5 * cos(6 * a)) ** 1.5)]] for z, k, lobes in curve(grip, 2)], 0)
    drop = [(r * .27 * c, r * .27 * s) for c, s in ((cos(a * pi / 180), sin(a * pi / 180)) for a in range(140, 401, 20))]
    drop += [(r * .075, r * .72), *((r * .075 * cos(a * pi / 180), r * (.76 + .075 * sin(a * pi / 180))) for a in (30, 90, 150)), (-r * .075, r * .72)]
    p.slab((0, 0, top - .1), drop, 2, .6, ('old', 1))
    p.stand()


@draw('half-bath/moving tap hot', 'half-bath/moving tap cold', 'bathroom/moving tap hot', 'bathroom/moving tap cold',
      'parents-bathroom/moving tap vanity hot', 'parents-bathroom/moving tap vanity cold',
      'school-commons/moving tap girls basin 1 hot', 'school-commons/moving tap girls basin 1 cold',
      'school-commons/moving tap girls basin 2 hot', 'school-commons/moving tap girls basin 2 cold',
      'school-commons/moving tap boys basin 1 hot', 'school-commons/moving tap boys basin 1 cold',
      'school-commons/moving tap boys basin 2 hot', 'school-commons/moving tap boys basin 2 cold')
def knob_on_a_sink(p: Prop):
    tap_knob(p)


# ---------- the pedestal sink ----------

@draw('sink_pedestal')
def sink_pedestal(p: Prop):
    """A china column: a foot with a step, a waist with shallow flutes, and a head that opens into the bowl."""
    n = 112
    line = [(0, 79, 0), (.8, 83, 0), (3.5, 85, 0), (13, 85, 0), (18, 83.4, 0), (22, 79.6, 0), (26, 77.6, 0), (33, 76.6, 0), (48, 75, 0), (62, 73.6, .15),
            (78, 72.7, .6), (96, 72, 1), (180, 70, 1), (330, 67.6, 1), (480, 66.4, 1), (570, 66.4, 1), (592, 66.8, .6), (610, 67.4, .15), (626, 68.4, 0),
            (650, 71, 0), (674, 75.5, 0), (694, 81, 0), (706, 84.6, 0), (710, 85, 0)]
    p.loft([[(q * cos(a), q * sin(a), z) for a in (tau * i / n for i in range(n)) for q in [r - 2.6 * k * (.5 - .5 * cos(14 * a)) ** .8]] for z, r, k in line], 0)


# The outside of the sink: a height, and how far it lies inside the edge. Then its soft upper edge.
SINK = curve([(715.5, 94), (718, 80), (723, 63), (731, 44), (741, 27.5), (754, 14.5), (770, 6), (786, 1.6), (802, 0)], 2) + [Vector((834, 0))]
EDGE = [Vector(q) for q in ((838, .3), (841.4, 1), (844.6, 2.7), (847.3, 5.4), (849.2, 9), (850, 13.5))]


def sink_edge(back, d, w=240, deep=200, n=44):
    """Half of the outline of the sink: a round front, and straight sides to the wall. d: how far inside the edge."""
    nose = [((w - d) * sin(t), (d - deep) * cos(t)) for t in (pi / 2 * i / 40 for i in range(41))]
    return evenly(nose + [(w - d, back)], n)


@draw('half-bath/basin', 'bathroom/basin')
def basin(p: Prop):
    """The bowl of the sink, in one casting with the column and the ledge: round to the front, straight to the wall."""
    facing(p, -1)
    z0 = p.mid.z - 785
    rings = [mirrored(sink_edge(200, d) + evenly([(240 - d, 200), (0, 200)], 10)[1:], z + z0) for z, d in SINK + EDGE]

    def inner(z, w, front, back, r):
        """Half of the outline inside: an oval, cut flat at the back."""
        oval = [(w * sin(t), -front * cos(t)) for t in (pi * i / 80 for i in range(81))]
        line = [q for q in oval if q[1] < back - 1]
        line.append((w * (1 - (back / front) ** 2) ** .5 if back < front else 0, back))
        return mirrored(evenly(soft([*line, (0, back)], [0] * (len(line) - 1) + [r, 0], 8), 54), z + z0)
    inside = [(850, 197, 166, 150, 34), (849.2, 192.5, 161.4, 145.4, 32), (846.4, 188.8, 157.6, 141.6, 30), (842, 187.2, 156, 140, 30),
              (800, 186.6, 155.4, 139.6, 30), (778, 184, 153, 137.4, 30), (763, 177, 146.5, 132, 30), (752, 164, 134.5, 121, 29),
              (745, 144, 116, 105, 27), (741.6, 116, 92, 84, 24), (740.4, 80, 64, 60, 18), (740, 40, 34, 33, 12), (738, 24, 22, 21.5, 8)]
    p.loft(rings + [inner(*row) for row in inside], 0)


@draw('half-bath/basin ledge', 'bathroom/basin ledge')
def basin_ledge(p: Prop):
    """The back of the same casting: the rim sweeps up into a shelf along the wall, for the taps and the soap."""
    lo, hi = facing(p)
    y0, z0 = hi.y - 235, p.mid.z - 795

    def section(y, top, under, w=240):
        """The ledge cut across at y. under: the line of its side, from below up to where its soft edge begins."""
        side = [(w - d, z) for z, d in under] + [(w - d, top - 850 + z) for z, d in [SINK[-1], *EDGE]]
        half = evenly([(0, side[0][1]), side[0]], 4)[:-1] + side + evenly([side[-1], (0, top)], 8)[1:]
        return [(x, y + y0, z + z0) for x, z, _ in mirrored(half, 0)]
    # Beside the bowl it is only a step on the rim. Its side starts a hair inside the side of the bowl, so no edge shows where
    # it comes out. Behind the bowl it goes down to the bottom of the sink.
    step = [(151, 848), (154, 851), (157.5, 856), (161, 861.8), (164.3, 866.6), (167.6, 869.3), (171, 870), (200, 870)]
    side = [(800, .15), (806, 0), (812, 0)]
    p.loft([section(143, 843, side, 239.9)] + [section(y, top, side, 240.05) for y, top in step], 0)
    p.loft([section(y, top, SINK[4:]) for y, top in ((200, 870), (231, 870), (234, 868.6), (235, 865))], 0)


@draw('half-bath/basin bottom', 'bathroom/basin bottom')
def basin_bottom(p: Prop):
    """The foot of the bowl, that sits on the column. The bowl has its own floor above it."""
    facing(p, -1)
    line = [(740 - 725, 200, 170), (733 - 725, 192, 160), (724 - 725, 170, 130), (718 - 725, 150, 112), (713.5 - 725, 122, 100), (711 - 725, 104, 94), (710 - 725, 96, 92)]
    p.loft([oval_ring(w, d, z, (1 - (z + 15) / 30) * 9) for z, w, d in reversed(line)], ('#F4F1E6', 'china'))


@draw('half-bath/basin drain', 'bathroom/basin drain')
def basin_drain(p: Prop):
    p.turn((0, 0, p.lo.z), [(20, 0), (20, 1.6), (18.6, 2.8), (16, 3), (14.4, 2), (13.6, .6), (0, .4)], [0, 0, 0, 0, 0, HOLE], n=40)


@draw('half-bath/spout riser', 'bathroom/spout riser')
def spout_riser(p: Prop):
    """The stem of the spout: a foot on the china, a slim waist, and a round head that the arm comes out of."""
    line = [(0, 0), (15, 0), (15, 1.4), (14, 3.4), (11, 6), (9, 11), (8.2, 20), (8.2, 36), (9, 47), (11.4, 54), (12.6, 61), (12.2, 68), (9.4, 73.2), (5, 75), (0, 75.4)]
    p.turn((0, 0, p.lo.z), curve(line, 2), 0, n=36)


@draw('half-bath/spout arm', 'bathroom/spout arm')
def spout_arm(p: Prop):
    """The spout: flat and wide, a little arched, with a round mouth below its nose."""
    facing(p)
    path = curve([(0, 48.5, 1), (0, 20, 2.4), (0, -12, 2.6), (0, -34, .8), (0, -48, -1.8)], 5)
    p.tube(path, [9.6 + .9 * i / (len(path) - 1) for i in range(len(path))], 0, 26, flat=.78)
    mouth(p, (0, -35, -12), 7.8, 10, 0)


# ---------- the vanity ----------

@draw('vanity_sink')
def vanity_sink(p: Prop):
    """A counter cast in one piece: a thick slab with a round edge, a raised lip, and the bowl hanging in it. One swan-neck spout."""
    top, under, metal, nozzle = '#FFF7E4', '#E5DAC9', '#C9D1D6', '#8796AE'
    mid, n = -40, 96
    tray = [(0, 508, 1108, 28), (5, 516, 1116, 32), (90, 516, 1116, 32), (97, 522, 1122, 34), (108, 527, 1127, 34), (108, 470, 1070, 20), (8, 460, 1060, 20)]
    p.stack((0, 0, 0), tray, under, 3)                                           # open above, for the bowl
    # The round edge is a skin of its own. Its last ring lies flat, so the big top shines evenly up to the edge.
    quarter = [pi * k / 12 for k in range(7)]
    edge = [(104, 20), *((117 - 13 * cos(t), 13 - 13 * sin(t)) for t in quarter), *((137 + 13 * sin(t), 13 - 13 * cos(t)) for t in quarter), (150, 14), (150, 20)]
    p.loft([[(x, y, z) for x, y in oblong(540 - 2 * d, 1140 - 2 * d, 36 - d, 9)] for z, d in edge], top, caps=False)
    p.slab((0, 0, 127), oblong(500, 1100, 16, 9), 46, 0, top, holes=[[(mid + 183 * cos(tau * i / n), 237 * sin(tau * i / n)) for i in range(n)]])
    bowl = lambda rows, paint: p.loft([[(mid + w * cos(tau * i / n), d * sin(tau * i / n), z) for i in range(n)] for z, w, d in rows], paint, caps=False)
    bowl(curve([(149.8, 192, 246), (150.6, 188.5, 242.5), (153.6, 183, 237), (155, 177, 231), (154, 171.4, 225), (150.4, 167.4, 220.6), (145, 165.2, 218.4)], 2), top)
    bowl(curve([(145, 165.2, 218.4), (134, 163.6, 216.8), (105, 160.2, 213.4), (75, 156.6, 210.2), (60, 154, 207.4), (48, 148.6, 201.8), (38, 140, 193), (30.5, 128, 180), (26.6, 112, 162),
                (25, 82, 118), (24.4, 50, 62), (24, 28, 28), (22, 24, 24)], 2), under)
    p.turn((mid, 0, 22), [(31.6, 1.6), (31, 3.6), (28, 5.2), (24, 5.2), (21, 3.4), (20, 0)], metal, n=40)                     # the drain
    p.turn((mid, 0, 22.6), [(0, 0), (21, 0)], HOLE, n=32)

    p.turn((185, 0, 149), soft([(0, 0), (41, 0), (41, 6), (30, 12), (26, 22), (24.6, 42), (0, 42)], [0, 1.5, 4, 7, 8, 1, 0]), metal, n=48)
    p.turn((185, 0, 186), [(22, 0), (25.5, .6), (27.4, 3), (27.4, 6), (25.5, 8.4), (22, 9)], metal, n=40)
    neck = curve([(185, 0, 176), (185, 0, 214), (183.6, 0, 243), (176, 0, 268), (159, 0, 286), (134, 0, 293.4), (106, 0, 294), (79, 0, 293), (57, 0, 285), (41.5, 0, 269), (35, 0, 250)], 4)
    p.tube(neck, [22.4 - 4.4 * min(1, i / (len(neck) * .55)) for i in range(len(neck))], metal, 32, ref=(0, 1, 0))
    mouth(p, (34, 0, 234), 21, 20, nozzle)
    for k in range(18):                                                          # grooves, to unscrew the mouth and clean it
        a = tau * k / 18
        p.box((34 + 20.9 * cos(a), 20.9 * sin(a), 243), (1.6, 2.6, 11), .6, nozzle, turned(z=degrees(a)))


# ---------- the basins of the school ----------

@draw('school_basin')
def school_basin(p: Prop):
    """A china basin that hangs on the wall: a rolled edge against splashes, a round belly, and a chrome trap with its nuts."""
    china, metal, dark = '#FBFAF4', '#C9D1D6', '#4A5055'
    wall = p.hi.y

    def outer(z, w, front, r, back=0.0):
        """Half of the outline: a round front, and straight sides to the wall. The raised edge runs out before it gets there."""
        ring = mirrored(evenly(soft([(0, front), (w, front), (w, wall - back - 4), (w - 4, wall - back), (0, wall - back)], [0, r, 3, 3, 0], 12), 56), z)
        return [(x, y, z if z < 200 else 200 + (z - 200) * bump((y - 90) / 90 if y > 90 else 0)) for x, y, z in ring]

    def inner(z, w, d):
        return mirrored(evenly([(w * sin(pi * i / 80), -45 - d * cos(pi * i / 80)) for i in range(81)], 56), z)
    belly = [(4, 104, 2, 60), (6.5, 114, -9, 70), (14, 128, -28, 84), (30, 155, -68, 100), (52, 186, -114, 116), (78, 212, -153, 128),
             (108, 232, -184, 136), (140, 245, -203, 140), (166, 250, -210, 140), (188, 250, -210, 140), (196.4, 248.4, -208.4, 139, .8),
             (202, 244.6, -204.6, 137, 2.4), (203.6, 239.5, -199.5, 134, 5), (202.4, 233.5, -193.5, 130, 8), (200.6, 228, -188, 126, 12), (200, 221, -181, 122, 16)]
    bowl = [(200, 201, 141), (199.4, 194, 134), (197, 188.4, 128.4), (192, 183.6, 123.9), (184, 179.6, 121.2), (170, 176, 119), (150, 171.6, 116), (130, 162.6, 109.8),
            (110, 148, 100), (96, 129, 87), (85, 105, 71.5), (79, 78, 54), (76.4, 50, 38), (75.4, 32, 29), (74, 26, 26)]
    p.loft([outer(*row) for row in belly] + [inner(*row) for row in bowl], china)
    p.turn((0, -45, 74), [(28.8, -1), (28.2, 2.2), (25, 3.8), (21.5, 3.8), (19, 2.4), (18, -1)], metal, n=36)                     # the drain
    p.turn((0, -45, 74.4), [(0, 0), (19, 0)], dark, n=30)

    p.turn((0, 150, 200), soft([(0, 0), (24, 0), (24, 4), (17, 8), (15, 13), (0, 13)], [0, 1, 2, 2, 1, 0]), metal, n=36)       # a nut holds the spout on its foot
    p.stack((0, 150, 208), [(0, 29, 29, 8), (12, 29, 29, 8)], metal, 1.4, steps=3)
    p.tube(curve([(0, 150, 214), (0, 150, 262), (0, 149, 290), (0, 138, 308), (0, 118, 315), (0, 88, 315), (0, 60, 315), (0, 41, 309), (0, 31.5, 297), (0, 30, 288)], 5), 11, metal, 24)
    mouth(p, (0, 30, 283), 13, 13, metal, dark=dark)

    p.turn((0, -30, 0), soft([(15, -5), (27, -5), (30, -2), (33, 24), (40, 44)], 3), china, n=32)                                         # the waste leaves through a china neck
    trap = [(0, -30, 2), (0, -30, -50), (0, -30, -72), (0, -20, -92), (0, 0, -100), (0, 30, -100), (0, 60, -100), (0, 80, -92), (0, 90, -74),
            (0, 91, -56), (0, 101, -37), (0, 121, -30), (0, 150, -30), (0, wall - 2, -30)]
    p.tube(curve(trap, 4), 17, metal, 28)
    for at, turn in (((0, -30, -14), None), ((0, -30, -58), None), ((0, 90, -66), None), ((0, 134, -30), Y)):                   # slip nuts, with ribs for the fingers
        p.turn(at, soft([(16, -8), (21, -8), (22, 0), (21, 8), (16, 8)], [0, 2, 3, 2, 0]), metal, turn, 32)
        for k in range(6):
            a = tau * k / 6
            spot = Vector((22 * cos(a), 22 * sin(a), 0))
            p.box(Vector(at) + (turn @ spot if turn else spot), (3, 5, 13), 1.2, metal, (turn or Matrix.Identity(3)) @ turned(z=degrees(a)), 1)
    p.turn((0, wall, -30), soft([(0, 0), (34, 0), (31, 5), (20, 11), (17, 14), (0, 14)], [0, 1, 3, 3, 1, 0]), metal, Y.inverted(), 36)


# ---------- the urinal ----------

# The inside of the shell, seen from the middle of its drain: a height, how far it is to the back, to the front and to the
# side, how square its corners are behind and in front, and how much wider it gets to the front.
SHELL = curve([(456, 43, 43, 43, 2, 2, 0), (465, 44, 44, 44, 2, 2, 0), (469, 49, 49, 49, 2, 2, 0), (474, 58, 57.6, 58.6, 2, 2, 0), (480, 68.6, 67.4, 71.6, 2.03, 1.97, 0),
               (489, 79.4, 77.5, 88, 2.08, 1.95, 0), (504, 89.2, 92, 108, 2.2, 1.95, 2), (522, 95.2, 116, 122, 2.45, 2.1, 6), (546, 99.8, 141, 134, 2.64, 2.6, 12),
               (570, 102, 163, 142.4, 2.62, 2.9, 20), (600, 104, 178.5, 147, 2.66, 3.1, 24), (640, 105.7, 191, 148.6, 2.68, 3.2, 21), (700, 108.4, 200, 150.8, 2.75, 3.2, 14),
               (800, 111.5, 200, 152.2, 2.9, 3.2, 4), (900, 114.1, 200, 152.3, 3.1, 3.2, 0), (1000, 115.9, 200, 151.2, 3.44, 3.2, 0), (1060, 115.1, 200, 150.5, 3.75, 3.2, 0)], 4)
# The lip that runs around the opening, from the middle of its top to its nose. The inner edge (x, how far from the wall, z),
# how much it looks up instead of forward, how thick it is, and x and z of the point behind it, where the china meets the wall.
LIP = [(0, 108.5, 1104.5, 0, 45, 0, 1149.5), (98, 108.5, 1104.5, 0, 45, 104, 1149.5), (143, 126, 1085, 0, 45, 167, 1125), (149, 156, 1030, 0, 45, 183, 1052),
       (152, 181, 940, 0, 45, 183, 945), (152, 199, 835, 0, 46, 180.5, 830), (152.5, 221, 730, 0, 48, 178, 710), (156, 263, 648, .2, 51, 170, 590),
       (148.5, 312.5, 608, .5, 49, 149, 470), (104, 365, 601, .62, 46, 88, 384), (0, 378.5, 600, .65, 44, 0, 351)]
# The lines of the skin start below the lip at uneven heights and in uneven steps. This is how they even out on their way to
# the drain: a height, how much of its own start a line still has there, and how far it has swung to its even place.
EVEN_OUT = [(570, 1, 0), (561, .83, .1), (551, .6, .25), (540, .36, .42), (528, .17, .58), (516, .06, .72), (504, .015, .83), (494, 0, .9), (486, 0, .95),
            (479, 0, .98), (474, 0, 1), (469, 0, 1), (465, 0, 1), (456, 0, 1)]


def urinal_shell(paint, p):
    """One skin: from the wall over the outside, around the lip and down the inside to the drain."""
    def inside(a, z):
        """A point of the inside: a is the way it lies from the drain, 0 to the wall."""
        _, back, front, w, m, n, wider = level(SHELL, z)
        c, s = cos(a), sin(a)
        far, w, n = (back, w, m) if c > 0 else (front, w - wider * c, n)
        r = (abs(s / w) ** n + abs(c / far) ** n) ** (-1 / n)
        return Vector((r * s, 200 - r * c, z))
    ring = curve([Vector(q) for q in LIP] + [Vector((-x, d, z, up, t, -wx, wz)) for x, d, z, up, t, wx, wz in LIP[-2:0:-1]], 7, True)
    count, lines = len(ring), []
    for i, q in enumerate(ring):
        edge, up, thick, wall = q.xyz, q[3], q[4], Vector((q[5], 12, q[6]))
        along = (ring[(i + 1) % count].xyz - ring[i - 1].xyz).normalized()
        ahead = Vector((0, 1 - up, up)).normalized()
        out = (ahead - along * ahead.dot(along)).normalized()                     # from the shell to the tip of the lip
        over = along.cross(out)                                                   # from the inside to the outside
        far = edge + over * thick
        line = [Vector((wall.x * k, d, 750 + (wall.z - 750) * k)) for d, k in ((0, .975), (3, .992))]
        size = (far - wall).length
        a, b = wall + Vector((0, .56 * size, 0)), far - ahead * .3 * size
        line += [wall * (1 - t) ** 3 + a * 3 * t * (1 - t) ** 2 + b * 3 * t * t * (1 - t) + far * t ** 3 for t in (k / 15 for k in range(16))]
        line += [(edge + far) / 2 + (over * cos(t) + out * sin(t)) * thick / 2 for t in (pi * k / 9 for k in range(1, 10))]
        turn = tau * i / count                                                    # the way of this line at the drain
        low = edge - out * 25 - Vector((0, 0, 42 * max(0, over.z)))
        way, corner = atan2(low.x, 200 - low.y), edge - out * 19
        way += tau * round((turn - way) / tau)
        first = inside(way, low.z)
        line += [edge * (1 - t) ** 2 + corner * 2 * t * (1 - t) + first * t * t for t in (.25, .5, .75)]
        line += [inside(way + (turn - way) * g, z + (low.z - 570) * k) for z, k, g in EVEN_OUT]
        lines.append(line)
    p.loft([[(x, -d, z) for x, d, z in row] for row in zip(*lines)], paint)


def nut(p, at, r, tall, paint, turn=None):
    """A hexagon nut around a pipe, with soft corners."""
    p.slab(at, soft([(r * cos(tau * k / 6), r * sin(tau * k / 6)) for k in range(6)], r * .14, 3, True), tall, 2.4, paint, turn)


@draw('urinal')
def urinal(p: Prop):
    """A tall china shell with a rolled lip. On it stands a flush valve, as in every bar: a cast body under a ribbed cap, a lever,
    a union nut, a slip nut, and a supply with its own stop screw."""
    metal, inside = (CHROME, HOLE) if p.plain else ('#ABA8C3', '#403753')
    p.moving = ''
    urinal_shell('#D5D6F5', p)
    for k in range(-5, 6):                                                       # the water comes from holes under the top
        p.ball((k * 19, -95.4, 1097), (4.6, 4, 1.6), inside, 10, turned(x=126))
    for side in (-1, 1):                                                         # it hangs on two studs in the wall
        p.tube([(side * 94, -5, 975), (side * 94, 32, 975)], 11, metal, 16)

    p.turn((0, -200, 0), [(0, 459.5), (40, 459.5)], inside, n=36)                # the strainer: a cast grate over the drain
    slot = soft([(-2.6, 13.5), (2.6, 13.5), (4.6, 32.5), (-4.6, 32.5)], [2, 2, 3.4, 3.4], 2, True)
    p.slab((0, -200, 465), [(43.5 * cos(tau * k / 48), 43.5 * sin(tau * k / 48)) for k in range(48)], 5, 1.2, metal, steps=1,
           holes=[[(x * cos(a) - y * sin(a), x * sin(a) + y * cos(a)) for x, y in slot] for a in (tau * k / 8 for k in range(8))])
    p.turn((0, -200, 0), [(46, 463), (46, 467.4), (44.6, 468.8), (42.8, 468.8), (41.4, 467.4)], metal, n=48)
    p.screw((0, -200, 467), 5.4, metal)

    p.moving, chrome = 'pipe', '#ABA8C3'                                         # the pipe from the valve down into the china
    p.turn((0, -69, 0), soft([(0, 1140), (36, 1140), (36, 1151), (32, 1155.5), (22, 1158), (0, 1158)], [0, 0, 2.5, 5, 0, 0], 3), chrome, n=40)
    nut(p, (0, -69, 1166), 28, 17, chrome)
    p.turn((0, -69, 0), [(17, 1158), (17, 1250)], chrome, n=36)
    nut(p, (0, -69, 1250.5), 24.6, 15, chrome)
    body = [(0, 1256), (17.4, 1256), (18.6, 1264), (20.4, 1278), (24, 1289), (29, 1297), (31.4, 1307), (31.6, 1324), (31.6, 1341), (34, 1350),
            (39.4, 1357), (41.6, 1362), (41.6, 1367), (0, 1367)]
    p.turn((0, -69, 0), curve(body, 2), chrome, n=40)
    ribs = 70
    cap = [(1364.5, 43, 0), (1365.6, 45, .3), (1368, 46.8, 1), (1384, 46.8, 1), (1387, 45.6, .4), (1389.5, 43, 0), (1393, 37.5, 0), (1397, 28, 0), (1400, 17, 0), (1401.4, 8, 0), (1401.8, .4, 0)]
    p.loft([[(q * cos(a), q * sin(a) - 69, z) for a in (tau * i / ribs for i in range(ribs)) for q in [r - 1.6 * k * (.5 - .5 * cos(14 * a)) ** 2]] for z, r, k in cap], chrome)

    wall = Y.inverted()                                                          # the supply, from the wall into the valve
    p.turn((0, 0, 1360), soft([(0, -32), (19, -32), (19, 0), (44, 0), (44, 3), (37, 8), (24, 12), (19, 17), (19, 48), (0, 48)], [0, 0, 0, 0, 2, 6, 6, 3, 0, 0], 3), chrome, wall, 36)
    nut(p, (0, -33, 1360), 26, 15, chrome, wall)
    p.turn((-16, -20.5, 1360), soft([(0, 0), (9.6, 0), (9.6, 13), (0, 14.4)], [0, 0, 2.4, 0]), chrome, X.inverted(), 24)
    p.box((-30, -20.5, 1360), (1.6, 13, 2.4), .4, HOLE)

    p.turn((20, -69, 1325), soft([(0, 0), (19, 0), (19.4, 13), (17.6, 22), (13.4, 29), (10, 31), (0, 31)], [0, 0, 3, 6, 4, 2, 0], 3), chrome, X, 28)       # the lever in its socket
    p.moving = 'lever'
    away = Vector((1, -.19, .22)).to_track_quat('Z', 'Y').to_matrix()
    p.turn((48, -69, 1325), curve([(0, -3), (8.6, -3), (8.8, 2), (7.6, 10), (6.4, 24), (6.6, 42), (8.2, 56), (11, 68), (12.8, 78), (12.4, 86), (8.4, 91.6), (0, 93.4)], 2), chrome, away, 24)


# ---------- the tub ----------

# The tub is one casting, but seven parts of the room. They share this skin, and each takes the piece inside its own box.
# Measured from the middle of the tub, on the floor of the room. The water stands against the walls of the inside: they
# keep their place, only their corners are round.
COVE, FLOOR = 32, 105
WALL = [(17, 500), (16, 500)] + [(16 - 16 * sin(pi * k / 12), 484 + 16 * cos(pi * k / 12)) for k in range(1, 7)] + [(0, 483), (0, FLOOR + COVE + 1)]      # how far out from the wall, and how high
WALL += [(COVE * (cos(t * pi / 180) - 1), FLOOR + COVE * (1 - sin(t * pi / 180))) for t in (0, 9.5, 19, 29, 40.8, 53.1, 65.4, 77.7, 90)] + [(-COVE - 1, FLOOR)]
LOW = 13                                    # there the walls end and the floor begins


def tub_ring(e, z):
    """The outline of the inside at height z, e outside the wall: 15 points in each corner, from the front right one around."""
    r, out = max(.5, COVE + e), []
    way = lambda a: Vector((cos(a), sin(a), 0))
    for sx, sy, a in ((1, -1, -pi / 2), (1, 1, 0), (-1, 1, pi / 2), (-1, -1, pi)):
        mid = Vector((sx * (650 + e - r), sy * (300 + e - r), z))
        out += [mid + r * way(a) - way(a + pi / 2)] + [mid + r * way(a + pi * k / 24) for k in range(13)] + [mid + r * way(a + pi / 2) + way(a + pi)]
    return out


def tuck(a, b):
    """A row of WALL a little beyond row a, towards row b, and a hair behind the skin. The light would break where two parts
    meet if each did not run on like this under the other."""
    a, b = Vector(WALL[a]), Vector(WALL[b])
    way = (b - a).normalized() * (1 if a.y > b.y else -1)
    return a.lerp(b, .12) + Vector((-way.y, way.x)) * .02


def in_the_tub(p):
    p.stand(at=Vector((-745, 0, -612.5)) - p.pieces[0].ob.matrix_local.translation * 1000)


def tub_side(p, first, last, edge):
    """One wall of the tub with its piece of the rim: these points of the ring, and how the rim goes on from there to its
    edge. Answers where that piece of the rim begins and ends."""
    rows, line = [], [Vector(q) for q in (*WALL[:LOW + 1], tuck(LOW, LOW + 1))]
    for i, q in enumerate(line):
        way = (line[min(i + 1, LOW + 1)] - line[max(i - 1, 0)]).normalized()
        ring, under = tub_ring(*q) * 2, tub_ring(*(q + Vector((-way.y, way.x)) * .02)) * 2
        rows.append([under[first].lerp(under[first - 1], .12), *ring[first:last + 1], under[last].lerp(under[last + 1], .12)])
    p.sheet([[(*edge(q), 500) for q in rows[0]]] + rows, 0)
    return rows[0][1], rows[0][-2]


def bead(p, a, b):
    """The seal between the rim and the tiles."""
    p.tube([(*a, 500), (*b, 500)], 5, 0, 12, caps=False)


def tub_corners(p, ends, y):
    """The corners of the rim beside the front and the back."""
    for q, x, tiles in zip(sorted(ends, key=lambda q: q.x), (-750, 770), (-740, 765)):
        a, b, c, d = sorted((x, q.x)) + sorted((y, q.y))
        p.sheet([[(a, c, 500), (b, c, 500)], [(a, d, 500), (b, d, 500)]], 0)
        bead(p, (tiles, min(y, 370)), (tiles, q.y))


@draw('parents-bathroom/tub front')
def tub_front(p: Prop):
    """The side that you climb over: a rolled rim, wide enough to sit on, and under it an apron with a pressed panel."""
    in_the_tub(p)
    tub_corners(p, tub_side(p, 50, 69, lambda q: (q.x, -362)), -362)
    for x in (-740, 765):
        p.ball((x, -362, 500), 5, 0, 12)
    front = looking((0, -1, 0))
    rim = [(-361, 500)] + [(-362 - 18 * sin(pi * k / 14), 482 + 18 * cos(pi * k / 14)) for k in range(8)] + soft([(-380, 480), (-380, 465), (-370, 463), (-370, 440)], [0, 8, 5, 0], 5)
    foot = [(-370, 125), (-370, 107), *arc((-363, 107), 7, 180, 270, 5)[1:], (-345, 100)]
    for line in (rim, foot):
        p.sheet([[(x, y, z) for x in (770, -750)] for y, z in line], 0)
    p.slab((10, -365, 282.5), [(-760, -157.5), (760, -157.5), (760, 157.5), (-760, 157.5)], 10, 0, 0, front, [oblong(1320, 260, 46, 10)])
    p.loft([[(x + 10, -370 + 4 * (1 - cos(pi * t / 7)), z + 282.5) for x, z in oblong(1320 - 5 * t, 260 - 5 * t, 46 - 2.5 * t, 10)] for t in range(8)], 0, caps=False)
    p.slab((10, -361.5, 282.5), oblong(1285, 225, 28.5, 10), 1, 0, 0, front)
    for x in (-749.5, 769.5):                                                    # the ends, against the walls
        p.slab((x, 0, 0), [(-300, 500), *rim, *foot, (-300, 100)], 1, 0, 0, looking((1, 0, 0)))


@draw('parents-bathroom/tub back')
def tub_back(p: Prop):
    in_the_tub(p)
    tub_corners(p, tub_side(p, 20, 39, lambda q: (q.x, 375)), 375)
    bead(p, (-740, 370), (765, 370))
    p.sheet([[(x, y, z) for x, y in ((770, 300), (770, 375), (-750, 375), (-750, 300))] for z in (100, 500)], 0)


@draw('parents-bathroom/tub west end', 'parents-bathroom/tub east end')
def tub_end(p: Prop):
    in_the_tub(p)
    x, tiles, first, last = (-745, -740, 39, 50) if p.pieces[0].ob.matrix_local.translation.x < -.7 else (765, 765, 9, 20)
    y = sorted(q.y for q in tub_side(p, first, last, lambda q: (x, q.y)))
    bead(p, (tiles, y[0]), (tiles, y[1]))
    p.sheet([[(x, side, z) for side in ((-305, 305) if x > 0 else (305, -305))] for z in (100, 500)], 0)


@draw('parents-bathroom/tub base')
def tub_base(p: Prop):
    """The foot stands back under the apron, so there is room for your toes."""
    in_the_tub(p)
    p.stack((10, 6.5, 0), [(0, 1520, 737, 4), (100, 1520, 737, 4)], 0, 2)


@draw('parents-bathroom/tub bottom')
def tub_bottom(p: Prop):
    """The floor of the tub, with rows of flat pads against slipping."""
    in_the_tub(p)
    white = ('#F4F1E6', 'enamel')
    p.loft([tub_ring(*q) for q in (tuck(LOW, LOW - 1), *WALL[LOW:])], white, caps=False)
    p.sheet([[(x, y, FLOOR) for x in (COVE - 649, 649 - COVE)] for y in (COVE - 299, 299 - COVE)], white)
    for i in range(13):
        for k in range(-3, 4 - i % 2):
            p.slab((-480 + 70 * i, 50 * k + i % 2 * 25, FLOOR + .5), oblong(44, 16, 8, 3), 1.6, .7, 0, steps=1)


@draw('parents-bathroom/tub drain')
def tub_drain(p: Prop):
    """The drain with its plug in: a domed stopper, that the lever above pulls up."""
    p.turn((0, 0, p.lo.z), [(0, 0), (21.4, 0), (21, 2), (20, 2.8), (18.6, 2.6), (17.6, 1.6), (17, .5), (0, .5)], [0, 0, 0, 0, 0, 0, HOLE], n=36)
    p.turn((0, 0, p.lo.z), [(0, .3), (14.6, .3), (14.8, 1.6), (13.6, 2.8), (9, 3.9), (4, 4.3), (0, 4.4)], 0, n=32)


# ---------- the fittings of both baths ----------

def parents(p):
    """Is this a part of the parents' tub? The other bath belongs to the children."""
    ob = p.pieces[0].ob
    return (ob.parent or ob).name == 'tub'


def from_the_wall(p):
    """Turns the drawing so that the wall is behind it, at -x. In the parents' bathroom that is the other wall."""
    return p.stand(turn=turned(z=180) if parents(p) else None)


def squarish(x, z, w, h, lean=0.0, n=40):
    """A ring around the axis of a spout: something between a circle and a square, half as wide as w, half as high as h."""
    to = lambda v: abs(v) ** .72 * (1 if v > 0 else -1)
    return [(x + h * to(sin(a)) * sin(lean), w * to(cos(a)), z + h * to(sin(a)) * cos(lean)) for a in (tau * i / n for i in range(n))]


@draw('parents-bathroom/spout arm', 'bathroom/bath spout arm')
def bath_spout(p: Prop):
    """The body of the spout, cast in one with its nose: it gets a little wider to the front."""
    lo, hi = from_the_wall(p)
    nose = hi.x - (30 if parents(p) else 35) + .3                                          # there the nose begins
    p.loft([squarish(lo.x + (nose - lo.x) * t, 0, hi.y * k, hi.z * k) for t in (i / 12 for i in range(13)) for k in [.86 + .14 * t * t * (3 - 2 * t)]], 0)
    p.box(((nose + hi.x) / 2, 0, -7), (hi.x - nose - 2, 16, 12), 4, 0)                      # goes on inside the nose
    if not parents(p):                                                                      # a collar at the tiles
        p.loft([squarish(lo.x + d, 0, hi.y + 2.4 - out, hi.z + 2.4 - out) for d, out in ((0, 0), (5, 0), (6.6, .5), (7.6, 1.6), (8, 3), (8.2, 6))], 0)


@draw('parents-bathroom/spout tip', 'bathroom/bath spout nose')
def bath_nose(p: Prop):
    """The nose: it bends down around the end of the body, and is open below."""
    lo, hi = from_the_wall(p)
    w, turn_z = hi.x, hi.z - 35                                                             # as high as the body
    rings = [squarish(lo.x - .3, hi.z - 17.5, hi.y, 17.5)]
    for k in range(13):                                                                     # planes that swing down about the inner corner
        t = pi / 2 * k / 12
        far = Vector((lo.x + 2 * w * sin(t) ** .84, turn_z + 35 * cos(t) ** .84))
        mid, half = (far + Vector((lo.x, turn_z))) / 2, (far - Vector((lo.x, turn_z))) / 2
        rings.append(squarish(mid.x, mid.y, hi.y, half.length, atan2(half.x, half.y)))
    flat = lambda z, k: [(x, y * k, z) for x, y, _ in squarish(0, 0, hi.y, w * k, pi / 2)]
    p.loft(rings + [flat(z, k) for z, k in ((turn_z - 1, 1), (lo.z + 6, .985), (lo.z + 1.6, .97), (lo.z + .3, .93), (lo.z, .87), (lo.z + .8, .82), (lo.z + 6, .8))], 0)
    p.loft([flat(lo.z + 5.6, .802), flat(lo.z + 5.9, .802)], HOLE)


@draw('parents-bathroom/tub')
def spout_rose(p: Prop):
    """The sleeve that closes the tiles around the spout."""
    from_the_wall(p)
    p.turn((0, 0, 21.4), soft([(0, -25), (23.6, -25), (23.6, -14), (21.4, -4), (21, 20), (19, 25), (0, 25)], [0, 1, 3, 12, 3, 3, 0]), 0, X, 44)


@draw('bathroom/bath taps')
def spout_foot(p: Prop):
    """A small bracket on the tiles that carries the spout: round to the front, and hollowed below like a corbel."""
    half = soft([(-25, 0), (-25, 25), (4, 25), (25, 16), (25, 0)], [0, 2, 18, 16, 0], 8)
    edge = [Vector(q) for q in half] + [Vector((x, -y)) for x, y in half[-2:0:-1]]
    p.loft([[(-25 + (q.x + 25) * k, q.y * k, z) for q in edge] for z, k in ((0, .42), (.6, .5), (2.4, .62), (4.6, .8), (6.4, .95), (7.6, .99), (10.6, 1), (11.6, .985), (12, .95))], 0)
    p.box((-8, 0, 12.4), (30, 24, 4), 1.8, 0)


@draw('parents-bathroom/moving shower diverter', 'bathroom/moving shower diverter')
def diverter(p: Prop):
    """You pull this knob up to send the water to the shower: a ribbed button on a pin."""
    lo, hi = p.lo, p.hi
    p.turn((0, 0, 0), soft([(0, lo.z), (5, lo.z), (5, -2), (0, -2)], [0, .8, 0, 0]), 0, n=20)
    n = 72
    grip = [(-3, 9, 0), (-2, 10.6, .3), (-.4, 11.8, 1), (7.4, 11.8, 1), (9.6, 10.8, .4), (hi.z - 1.4, 8.6, 0), (hi.z - .3, 5, 0), (hi.z, .1, 0)]
    p.loft([[(q * cos(a), q * sin(a), z) for a in (tau * i / n for i in range(n)) for q in [r - .9 * k * (.5 - .5 * cos(18 * a))]] for z, r, k in grip], 0)


@draw('bathroom/bath tap hot rose', 'bathroom/bath tap cold rose')
def tap_rose(p: Prop):
    p.turn((p.lo.x, 0, 0), soft([(0, 0), (40, 0), (40, 2.4), (34, 5.4), (27, 6.4), (24.5, 12), (0, 12)], [0, 0, 1.6, 4, 2.4, 2, 0]), 0, X, 56)


@draw('parents-bathroom/moving tap hot', 'parents-bathroom/moving tap cold', 'bathroom/moving tap bath hot', 'bathroom/moving tap bath cold')
def knob_on_the_wall(p: Prop):
    tap_knob(p, looking((-1 if parents(p) else 1, 0, 0)))


@draw('parents-bathroom/shower arm', 'bathroom/shower arm')
def shower_arm(p: Prop):
    """A bent pipe with a small rose at the tiles."""
    lo, hi = from_the_wall(p)
    p.tube(curve([(lo.x, 0, .4), (lo.x + 50, 0, .6), (hi.x - 50, 0, 0), (hi.x - 18, 0, -2), (hi.x - 1, 0, -5)], 5), 9, 0, 24)
    p.turn((lo.x, 0, .4), soft([(0, 0), (14, 0), (14, 3), (10.6, 8), (0, 8)], [0, 0, 1.6, 2.4, 0]), 0, X, 32)


@draw('parents-bathroom/shower head', 'bathroom/shower head')
def shower_head(p: Prop):
    """A bell on a ball joint. A thumb screw holds it at its slant, and rubber jets sit in its face."""
    from_the_wall(p)
    ball = Vector((-26.6, 0, 15.9))
    p.ball(ball, 12.6, 0, 24)
    nut(p, (-39, 0, 22), 15, 14, 0, X)
    p.turn(ball, [(0, 8), (3.4, 8), (3.4, 32), (0, 32)], 0, n=16)
    p.slab(ball + Vector((0, 0, 35)), oblong(24, 18, 8.8, 5), 5.4, 2.4, 0, X @ turned(z=90))
    turn = looking((.906, 0, -.423), (.423, 0, .906))
    bell = curve([(0, -25), (13.6, -25), (14.6, -21), (14.6, -14), (17, -8), (24, -1), (33, 6), (40.4, 14), (44.6, 21), (45.4, 25.4), (44, 28.6), (40.6, 29.2), (38.6, 27.6), (0, 27.6)], 2)
    p.turn((0, 0, 0), bell, 0, turn, 48, (1, 1.18))
    p.turn((0, 0, 0), [(0, 26), (38.8, 27.8), (37, 28.6), (0, 29.2)], PAD, turn, 40, (1, 1.18))
    for ring, many in ((0, 1), (11, 6), (21.5, 12), (31.5, 18)):
        for k in range(many):
            a = tau * k / many
            p.turn(turn @ Vector((ring * cos(a), ring * 1.18 * sin(a), 28.6)), [(1.9, 0), (1.5, 2), (0, 2.2)], ('#8E9499', 'rubber'), turn, 7)


@draw('parents-bathroom/drain plate')
def drain_plate(p: Prop):
    """The overflow: a pressed plate on two screws."""
    from_the_wall(p)
    p.turn((-3.5, 0, 0), soft([(0, 0), (40, 0), (40, 1.8), (37, 4), (30, 5), (27, 7), (0, 7)], [0, 0, 1.2, 3, 2, 1.4, 0]), 0, X, 56)
    for side in (-1, 1):
        p.screw((1, side * 33, 0), 4, 0, X @ turned(z=side * 35))


@draw('parents-bathroom/moving drain lever')
def drain_lever(p: Prop):
    """The lever that lifts the plug: a flat paddle on a round boss."""
    lo, hi = from_the_wall(p)
    p.turn((lo.x, 0, 0), soft([(0, 0), (25, 0), (25, 3), (21, 6), (12, 7.4), (10.4, 14), (0, 14)], [0, 0, 1.6, 3, 3, 1.6, 0]), 0, X, 44)
    paddle = soft([(-6, -12), (6, -12), (7.6, 16), (7.6, 24.6), (-7.6, 24.6), (-6 - 1.6, 16)], [5.8, 5.8, 20, 7, 7, 20], 5, True)
    p.slab((hi.x - 4.4, 0, 0), paddle, 8, 2.6, 0, looking((1, 0, 0)))
    p.slab((hi.x - .5, 0, 13), oblong(4.4, 15, 2.1, 3), 1.8, .5, ('old', 1), looking((1, 0, 0)))
