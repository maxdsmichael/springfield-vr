"""The furniture and the lamps of the dining room: six chairs, the hutch with its china, the chandelier and the picture lamp."""
from math import atan2, cos, degrees, pi, radians, sin

from mathutils import Vector

from . import draw
from .kit import Prop, X, Y, arc, curve, oblong, soft, turned

BRASS = ('#D9A441', 'brass')
CREAM = ('#F4F1E6', 'china')
FRONT = turned(x=90)                       # a plate drawn flat stands up and looks at -y
OUT = turned(y=-90)                        # ... at -x, away from the east wall


def carry(p, path, section, up, paint, closed=False):
    """A moulding: the outline `section` goes along a path. Its first number is how far to the right of the path, seen
    along `up`, its second how far up. Corners are mitred, as in a picture frame. section may be a list, one for each point."""
    path, up, rings = [Vector(q) for q in path], Vector(up), []
    for i, q in enumerate(path):
        into = (q - path[i - 1] if closed or i else path[1] - q).normalized()
        out = (path[(i + 1) % len(path)] - q if closed or i < len(path) - 1 else into).normalized()
        side = (into + out).cross(up).normalized()
        wide = 1 / max(.3, side.dot(into.cross(up).normalized()))
        rings.append([q + side * a * wide + up * b for a, b in (section[i] if isinstance(section[0], list) else section)])
    p.loft(rings, paint, closed=closed)


def fine(ring, step):
    """The same closed line with more points on its long sides."""
    out = []
    for a, b in zip(ring, ring[1:] + ring[:1]):
        a, b = Vector(a), Vector(b)
        n = max(1, round((b - a).length / step))
        out += [a.lerp(b, i / n) for i in range(n)]
    return out


def inward(ring, d):
    """A closed anticlockwise line, moved inwards by d."""
    out = []
    for i, q in enumerate(ring):
        along = (ring[(i + 1) % len(ring)] - ring[i - 1]).normalized()
        out.append(q + Vector((-along.y, along.x)) * d)
    return out


def evenly(line, step):
    """Points along a line, all equally far apart, each with the direction of the line there."""
    parts = [(b - a).length for a, b in zip(line, line[1:])]
    n = round(sum(parts) / step)
    for k in range(n):
        left = (k + .5) * sum(parts) / n
        for a, b, part in zip(line, line[1:], parts):
            if left <= part:
                yield a.lerp(b, left / part), b - a
                break
            left -= part


def banded(line, paint, band, *heights):
    """The paints of a jar on the lathe: `band` between two heights on its outside, `paint` everywhere else."""
    lip = max(range(len(line)), key=lambda i: line[i][1])
    middle = lambda i: (line[i][1] + line[i + 1][1]) / 2
    return [band if i < lip and any(a <= middle(i) <= b for a, b in heights) else paint for i in range(len(line) - 1)]


# ---------- the chairs ----------

@draw('dining-room/dining chair west south', 'dining-room/dining chair west north', 'dining-room/dining chair east south',
      'dining-room/dining chair east north', 'dining-room/dining chair north', 'dining-room/dining chair south')
def dining_chair(p: Prop):
    """A hoop of bent wood with a carved shell on top, turned front legs and stretchers, and a stuffed seat with piping."""
    back = sum((q for q in p.pieces[0].points if q.z > 600), Vector())
    _, hi = p.stand(turn=turned(z=round(degrees(atan2(back.y, back.x)) - 90)))              # from here on it looks at -y
    chair_back(p, hi.x, hi.y, '#AF4E40')
    chair_frame(p, hi.x, hi.y, '#AF4E40')
    chair_seat(p, hi.x, hi.y)


def chair_back(p, w, d, wood):
    """w and d are half the width and half the depth of the chair, here and below."""
    # The hoop: rear leg, post, arch, post, rear leg. A flute runs along both of its faces and stops above the seat.
    lean = lambda z: d - 31 + 6 * ((z - 400) / 400) ** 2 * (1 if z < 400 else .3)
    side = [(w - 31 + min(0, z / 75 - 4), lean(z), z) for z in (0, 4, 90, 200, 316, 405, 425, 450, 540, 640)]
    arch = [((w - 29) * cos(t), lean(700), 715 + 172 * sin(t)) for t in (pi * i / 28 for i in range(29))]

    def section(z):
        foot, thick = 5 if z == 0 else 0, min(1, z / 320)
        wide, deep, k = 50 + 9 * thick - foot, 43 + 6 * thick - foot, 3.4 * min(1, max(0, (z - 405) / 45))
        ring, flute = oblong(wide, deep, 13, 3), [(8, 0), (5, .7), (0, 1), (-5, .7), (-8, 0)]
        return [*ring[:4], *[(a, deep / 2 - b * k) for a, b in flute], *ring[4:12], *[(-a, b * k - deep / 2) for a, b in flute], *ring[12:]]
    path = [*side, *arch, *[(-x, y, z) for x, y, z in reversed(side)]]
    carry(p, path, [section(z) for _, _, z in path], (0, 1, 0), wood)

    # The crest: a scallop shell, carved on both faces, as thick at its hinge as a thumb.
    y, fan = lean(700) - 1.5, []
    for i in range(57):
        rib = abs(sin(pi * i / 8)) ** .8
        a, r = radians(-86 + 172 * i / 56), 84 * (.92 + .08 * rib) - 6 * abs(i / 28 - 1) ** 2
        face = [(r * k, t - 5 * (1 - rib) * min(1, 2.5 * (k - .1))) for k, t in ((.12, 26), (.3, 30), (.5, 29.5), (.7, 27), (.85, 23), (.95, 17), (1, 9))]
        fan.append([(r * sin(a), y + s * t, 866 + r * cos(a)) for s, half in ((-1, face), (1, face[::-1])) for r, t in half])
    p.loft(fan, wood)
    p.ball((0, y, 868), (22, 33, 13), wood, 16)

    # The slat bends around your back. On both of its faces a carved oval lies between two leaves.
    y, rows = lean(700), []
    for i in range(15):
        k = i / 7 - 1
        low, high = 690 - 38 * abs(k) ** 2.2, 742 - 9 * k * k
        rows.append([(k * (w - 50), y + 6 - 8 * k * k + a, (low + high) / 2 + b) for a, b in oblong(25, high - low, 9, 3)])
    p.loft(rows, wood)
    for s in (-1, 1):
        p.ball((0, y + 6 + s * 11.5, 716), (22, 6, 15), wood, 16)
        for x in (-55, 55):
            p.ball((x, y + 5 + s * 11, 714), (28, 5, 9), wood, 10, turned(y=x * .16))


def chair_frame(p, w, d, wood):
    # The front legs: a square head for the joints, then a vase, a ball for the stretchers, an ankle and a bun foot.
    leg = [*curve([(18, 0), (24.5, 4), (28, 13), (27, 24), (21, 34), (17.5, 41), (18.5, 60), (21.5, 82), (24, 101)], 2),
           *curve([(27, 102), (31, 114), (32, 128), (31, 142), (26, 155)], 2),
           *curve([(21, 157), (20.5, 166), (24, 178), (30, 193), (32, 206), (29.5, 218), (24, 226)], 2), *arc((25, 233), 6, -90, 90, 6)]
    for x in (32 - w, w - 32):
        p.box((x, 32 - d, 305), (60, 60, 132), 6, wood)
        p.turn((x, 32 - d, 0), [(0, 0), *leg, (0, 240)], wood, n=22)

    # The rails stand back a little between the legs, so that each joint shows. Their lower edge is sawn to a wave.
    def rail(at, half, turn, wave):
        edge = curve([(k * half, 316 + z, 0) for k, z in wave], 3)
        p.slab(at, [(q.x, q.y) for q in edge] + [(half, 371), (-half, 371)], 26, 3, wood, turn)
    wave = [(-1, 0), (-.84, 0), (-.6, 15), (-.3, 14), (0, 3), (.3, 14), (.6, 15), (.84, 0), (1, 0)]
    rail((0, 21 - d, 0), w - 58, FRONT, wave)
    rail((0, d - 34, 0), w - 50, FRONT, [(-1, 0), (0, 12), (1, 0)])
    for x in (21 - w, w - 21):
        rail((x, 0, 0), d - 50, turned(x=90, z=90), wave)
    p.box((0, 0, 356), (2 * w - 60, 2 * d - 60, 14), 0, wood)

    for at, long, turn in (((32 - w, 1, 130), d - 31, Y), ((w - 32, 1, 130), d - 31, Y), ((0, d - 30, 130), w - 31, X)):
        half = [(18.5, 0), (17.5, 12), (14.5, 25), *arc((14, 31), 4.5, -80, 80, 3), (13.5, 38), (11.5, 60), (10.5, long), (0, long)]
        p.turn(at, [(r, -z) for r, z in reversed(half)] + half[1:], wood, turn, 16)


def chair_seat(p, w, d):
    # The cushion goes around the posts, to the back of the frame.
    s, front, stop, inner, deep = w - 5, 5 - d, d - 58, w - 66, d - 40
    corners = [(-s, front), (s, front), (s, stop), (inner, stop), (inner, deep), (-inner, deep), (-inner, stop), (-s, stop)]
    plan = fine(soft(corners, [40, 40, 18, 5, 16, 16, 5, 18], 5, True), 40)
    rows = [[(*q, z) for q in inward(plan, off)] for off, z in ((9, 368), (3, 371), (0, 378), (-1.5, 387), (0, 394), (4, 399))]
    middle, rim = Vector((0, -4)), inward(plan, 4)
    for k in (.985, .95, .88, .76, .58, .36, .14):
        rows.append([(*middle.lerp(q, k), 399 + 30 * (1 - k ** 3) ** .62) for q in rim])
    p.loft(rows, '#8A2E38')
    p.tube([(*q, 399.5) for q in inward(plan, 2.5)], 4.4, ('#A53C48', 'velvet'), 8, closed=True)

    # Brass nails, from one post around the front to the other.
    last = max(range(len(plan)), key=lambda i: plan[i].y)
    for q, along in evenly([q for q in plan[last:] + plan[:last] if q.y < stop - 8], 27):
        p.turn((*q, 379.5), [(5.2, -1), (4.8, .9), (3.3, 2.6), (0, 3.4)], BRASS, turned(x=90, z=degrees(atan2(along.y, along.x))), 8)


# ---------- the hutch: a china cabinet with glass doors. Its script puts the panes in ----------

@draw('dining-room/hutch')
def hutch(p: Prop):
    """Panelled sides, a crown moulding, doors with an arched top rail and brass hinges, and the good china on scalloped shelves."""
    p.moving = ''
    hutch_inside(p, '#610061', '#E1D5C6', '#ECEDEE')
    # The room gives the outside and the doors one colour each. '' is that paint: the model has no colour of its own there.
    p.moving = 'hutch body'
    hutch_outside(p, '')
    for s, name in ((-1, 'door west'), (1, 'door east')):
        p.moving = name
        hutch_door(p, s, '')
    hutch_china(p, '#94C4C2', '#219AEF', '#B6BBC2', '#AF8589')


def hutch_inside(p, plum, board, edge):
    for x in (-480, 480):
        p.box((x, 19, 594), (6, 272, 1186), 0, plum)
    for i in range(11):
        p.box((87.4 * i - 437, 160, 594), (88, 10, 1186), 3, plum, steps=1)                 # they overlap: no light between them
    p.box((0, 19, 1180), (962, 272, 12), 0, plum)
    p.box((0, -104, 12), (962, 10, 24), 0, plum)
    for top in (49, 416, 773):
        p.box((0, 26, top - 13), (962, 258, 26), 0, board)
        p.box((0, -109, top - 13), (962, 14, 27), 5, edge, steps=2)
    for top in (416, 773):                                                                   # a scalloped trim, and a batten at either end
        trim = [(40 * (i + j / 6) - 480, -3 - 9 * (1 - (j / 3 - 1) ** 2) ** .5) for i in range(24) for j in range(6)]
        p.slab((0, -110, top - 26), [*trim, (480, -3), (480, 3), (-480, 3)], 5, 0, edge, FRONT)
        for x in (-471, 471):
            p.box((x, 24, top - 34), (14, 230, 17), 4, plum, steps=1)
    p.box((0, 85, 775), (950, 6, 9), 2, board, steps=1)                                      # it keeps the plates from sliding
    p.box((0, 142, 962), (962, 28, 15), 5, plum, steps=2)                                    # and they lean on this one


def hutch_outside(p, paint):
    for s in (-1, 1):
        for y in (-92, 164):
            p.box((s * 496.5, y, 594.5), (29, 52, 1189), 3, paint)
        for low, high in ((0, 100), (556, 628), (1112, 1189)):
            p.box((s * 496, 36, (low + high) / 2), (28, 206, high - low), 2.4, paint)
        for low, high in ((98, 558), (626, 1114)):                                           # a raised field with a sloping border
            tall = high - low
            field = [(0, tall, 208, 1), (9, tall, 208, 1), (11, tall - 26, 182, 1), (18, tall - 62, 146, 1), (19.5, tall - 65, 143, 1)]
            p.stack((s * 486, 36, (low + high) / 2), field, paint, turn=turned(y=90 * s))

    # The crown, as (how far out of 1, height): a bead, a cove, a round and a flat edge. It stands out more at the sides.
    quarter = [radians(15 * i) for i in range(7)]
    crown = [(0, 1187), (0, 1199), (.05, 1199.6), (.1, 1202.5), (.12, 1206), (.1, 1209.5), (.05, 1212.4),
             *[(.02 + .5 * (1 - cos(a)), 1213 + 42 * sin(a)) for a in quarter], (.6, 1255.5),
             *[(.6 + .3 * sin(a), 1262 + 20 * (1 - cos(a))) for a in quarter], (.985, 1282.5), (1, 1284), (1, 1297.5), (.975, 1300)]
    p.stack((0, 0, 0), [(z, 1048 + 102 * k, 357 + 24 * k, 1.5, 0, 11.5 - 12 * k) for k, z in crown], paint)


def hutch_door(p, s, paint):
    """The west door (s = -1) or the east one: two stiles, a rail between them at either end, and three hinges."""
    y, thick = -140, 42.4
    p.box((s * 479.2, y, 594.5), (64.5, thick, 1183), 5, paint)
    p.box((s * 31.9, y, 594.5), (58.8, thick, 1183), 5, paint)
    p.box((s * 254, y, 32.4), (388, thick - 1.6, 58.8), 2, paint)
    arch = [(61.2 + 385.8 * i / 14, 1127 - 46 * (i / 7 - 1) ** 2) for i in range(15)]
    p.slab((0, y, 0), [(s * x, z) for x, z in [(61, 1186), *arch, (447.5, 1186)][::s]], thick - 1.6, 2, paint, FRONT)
    # The pane is a few millimetres larger than the opening. This moulding hides its edges.
    path = [(s * x, y - thick / 2, z) for x, z in [(61.3, 61.7), (446.9, 61.7), *arch[::-1]][::s]]
    carry(p, path, [(2, -30), (2, 1), (-1, 2.6), (-4, 2.4), (-6.4, 0), (-7.6, -4), (-11, -8), (-13, -9), (-13, -30)], (0, -1, 0), paint, closed=True)
    pin = [(0, -35), (3.6, -33), (3.6, -30.6), (2.4, -28.6), (5.6, -28), (5.6, -9.6), (4.6, -9), (5.6, -8.4)]
    for z in (150, 595, 1040):
        p.turn((s * 512, -161.6, z), pin + [(r, -h) for r, h in reversed(pin)], BRASS, n=10)
        p.slab((s * 492, -162.4, z), oblong(34, 52, 7, 2), 2.6, .9, BRASS, FRONT)
        for a in (-15, 15):
            p.turn((s * 488, -163.4, z + a), [(4.6, -.4), (4.2, 1.2), (2.4, 2.2), (0, 2.5)], BRASS, FRONT, 8)


def hutch_china(p, teal, glass, white, pink):
    """Each piece can be taken out, so each is whole: foot, wall, lip and inside."""
    lean = turned(x=83.05)
    plate = [(0, -5), (60, -5), (62, -8), (67, -8), (69, -5), (84, 1), (117, 5.4), (119, 8), (117.4, 9.8), (112, 9.2), (90, 6.2), (85, 4.4), (77, 0), (68, -1.4), (0, -1.4)]
    for x, name in ((-317.5, 'west'), (6.9, 'middle'), (347.7, 'east')):
        p.moving, at = 'hutch plate ' + name, Vector((x, 112.3, 890.4))
        p.turn(at, plate, [*[teal] * 7, CREAM, CREAM, teal, CREAM, *[teal] * 3], lean, 44)
        at += lean @ Vector((0, 0, -1.2))                                                    # a painted flower, as thin as a thick glaze
        for i in range(5):
            petal = lean @ turned(z=72 * i)
            p.ball(at + petal @ Vector((0, 17, 0)), (10, 14, 1.1), CREAM, 10, petal)
        p.ball(at, (7, 7, 2), ('#E9B949', 'china'), 10, lean)

    stem = [(0, 0), (31, 0), (33.4, 1.4), (32.4, 3.2), (23, 5.4), (12, 9), (6.2, 15), (4.6, 28), (8.4, 32), (9, 35), (8.4, 38), (4.6, 42), (5.4, 52), (8.4, 56)]
    cup = [*curve([(17, 60), (31, 69), (41, 82), (46.6, 98), (48.8, 121)], 2), (47.6, 123.4), (46.2, 121), *curve([(43.8, 99), (37.4, 83), (26, 70), (0, 61.5)], 2)]
    for number, x in ((1, -397.6), (2, -253), (3, -112), (4, 237.5)):
        p.moving = f'hutch glass {number}'
        p.turn((x, -61, 416), stem + cup, glass, n=26)

    p.moving = 'hutch vase'
    skin = curve([(49, 776), (48, 783), (56, 803), (59.6, 812), (70, 842), (77.5, 876), (76, 905), (71, 926), (66.6, 938), (57, 955), (51, 970), (54, 981), (62, 991)], 2)
    vase = [(0, 777), (37, 777), (39, 773), (46, 773), *skin, (65.8, 993.4), (67, 996), (65.4, 998.4), (62, 998.4), (54, 990), (46, 975), (47, 960), (62, 928), (70, 890), (66, 845), (48, 806), (0, 792)]
    p.turn((156.5, -43.5, 0), vase, banded(vase, white, (pink, 'china'), (803, 812), (926, 938)), n=36)

    p.moving = 'hutch bowl'
    skin = curve([(100, 59), (110, 70), (121, 86), (130, 104), (134.6, 116), (142.4, 150), (145.4, 170)], 2)
    bowl = [(0, 54), (84, 54), (87, 49), (97, 49), (100, 51.5), (99, 57), *skin, (147.6, 173), (149, 177), (148.6, 181.4), (146, 184), (142, 184),
            (139.4, 181), (138, 171), (134.4, 150), (126, 118), (112, 90), (92, 70), (70, 63), (0, 61)]
    p.turn((320.5, 47, 0), bowl, banded(bowl, white, pink, (116, 150)), n=44, oval=(1, .687))


@draw('dining-room/hutch pull west', 'dining-room/hutch pull east')
def hutch_pull(p: Prop):
    """A cast oval knob on its rose."""
    rose = [(0, 0), (17, 0), (17.4, 1.6), (15, 3.2), (9, 4.2), (7, 6.6), (8.4, 9.6)]
    knob = [(15, 11.6), (22, 13), (25, 15.6), (25, 17.4), (22.6, 19.4), (19.6, 19.8), (18, 19), (15, 20.6), (8, 21.8), (0, 22)]
    p.turn((0, p.hi.y, 0), rose + knob, 0, FRONT, 36, (1, .88))


@draw('dining-room/hutch stacked plate 1', 'dining-room/hutch stacked plate 2', 'dining-room/hutch stacked plate 3')
def hutch_stacked_plate(p: Prop):
    """A deep plate with one teal line. Its rim stands a little higher than the foot of the plate on top, so the stack closes."""
    below = [(0, -7), (58, -7), (60, -10), (65, -10), (67, -7), (80, -2.6), (100, 4), (107.4, 7), (109.4, 9), (108.6, 11), (106, 11.2)]
    above = [(101, 9.8), (97, 8.6), (88, 6), (79, 2), (68, -1), (0, -1.6)]
    p.turn((0, 0, 0), below + above, [*[0] * 11, ('#94C4C2', 'china'), *[0] * 4], n=52)


# ---------- the chandelier: the spec builds it from parts around a small cup on the ceiling ----------

@draw('dining-room/ceiling chandelier')
def canopy(p: Prop):
    """A china cup that hides the hook in the ceiling: a blue rolled rim, a dark joint, and a brass nut where the chain goes in."""
    cream, blue, dark = '#FFFBD0', '#7583E7', '#000000'
    cup = [(0, 14), (13, 14), (13, 2.4), (24, 1.8), (34, 3), *curve([(43, 6), (53, 13), (60, 23), (63, 33), (63.5, 38.5)], 4)]
    joint, rim = [(61.5, 39), (61.5, 41.5), (65, 41)], arc((65, 46), 5, -90, 90, 10)[1:] + [(0, 51)]
    p.turn((0, 0, 0), cup + joint + rim, [dark] * 2 + [cream] * (len(cup) - 3) + [dark] * 3 + [blue] * len(rim), n=48)
    p.turn((0, 0, 0), [(12, 12), (12, -1), (13, -2.4), (16.4, -2.4), (18.4, -1), (19, 2), (18, 6), (12, 12)], ('#C9A43A', 'brass'), n=28)


@draw('dining-room/chandelier chain')
def chandelier_chain(p: Prop):
    """Open links, each turned across the last one, with the flex woven through them."""
    n, r = 23, 2.4
    step = (p.size.z + 6 - 2 * r) / n
    long = step + 4 * r
    middle = lambda k: p.lo.z - 6 + long / 2 + k * step
    for k in range(n):
        p.tube([(a, 0, middle(k) + b) if k % 2 else (0, a, middle(k) + b) for a, b in oblong(21 - 2 * r, long - 2 * r, 8, 3)], r, 0, 7, closed=True)
    # Between the links there is room for the flex at the four corners. It changes sides through the middle of a link.
    flex, s = [(5, 5, p.lo.z - 6), (5, 5, p.lo.z + 4)], 1
    for k in (3, 8, 13, 18):
        flex += [(s * 6, s * 6, middle(k - 2)), (s * 5.4, s * 5.4, middle(k) - 9), (-s * 5.4, -s * 5.4, middle(k) + 9)]
        s = -s
    p.tube(curve([*flex, (s * 6, s * 6, middle(21)), (s * 4, s * 4, p.hi.z - 2)], 4), 1.7, ('#8C6A2C', 'plastic'), 7)


@draw('dining-room/chandelier body')
def chandelier_body(p: Prop):
    """A spun ball in a ring that carries the arms, and an eye for the chain."""
    ball = lambda z: 68.5 * (1 - ((z + 8) / 60) ** 2) ** .5
    p.turn((0, 0, 0), [(0, -68), (16, -66)] + [(ball(z), z) for z in (-64, -61, -58)] + [(52, -57), (57, -55), (60, -51), (60.5, -45), (60, -39), (57.5, -35.5)]
           + [(ball(z), z) for z in (-34, -28, -21, -14)] + [(70, -12), (70.6, -8), (70, -4)] + [(ball(z), z) for z in (-2, 6, 14, 22, 30, 37, 43, 47)]
           + [(27, 48), (28, 50.5), (26.5, 53), (17, 54), (12, 56), (10.5, 60), (0, 60)], 0, n=52)
    p.tube([(8.2 * cos(a), 0, 62 + 8.2 * sin(a)) for a in (2 * pi * i / 20 for i in range(20))], 2.2, 0, 8, closed=True)
    p.turn((5, 5, 59), [(0, 0), (4, 0), (4, 3.4), (3, 6), (1.8, 6), (1.8, 4), (0, 4)], 0, n=12)                  # the flex goes in here


@draw('dining-room/chandelier finial')
def chandelier_finial(p: Prop):
    """A turned drop under the ball."""
    p.turn((0, 0, 0), [(0, -35), (3, -34.4), (5.5, -31.5), (6, -28), (4.6, -24.5), *curve([(5.5, -23), (9, -19), (17, -11), (23.5, -2), (25, 6), (21, 13), (14, 16)], 3),
                       (17, 17), (18.5, 20), (17, 23), (12, 24), (11, 28), (15, 35), (0, 35)], 0, n=30)


@draw('dining-room/chandelier arm east west', 'dining-room/chandelier arm north south')
def chandelier_arm(p: Prop):
    """Two arms in one: each comes out of a collar, swings down and up again, and ends in a boss under its candle."""
    if p.size.y > p.size.x:
        p.stand(turn=turned(z=90))
    for s in (-1, 1):
        path = curve([(s * x, 0, z) for x, z in ((36, -1), (62, -2), (92, -7), (126, -8.5), (160, -5), (195, 0), (222, 1.5), (240, 1))], 4)
        p.tube(path, [6.4 + 2.2 * max(0, 1 - i / 12) for i in range(len(path))], 0, 12)
        p.turn((s * 58, 0, -1.5), [(0, -4), (12.5, -4), (14, -2), (14, 2), (12, 4.5), (9.5, 6), (9, 12), (0, 12)], 0, X if s > 0 else OUT, 24)
        p.turn((s * 176, 0, -3), [(0, -9), (7.5, -8), (8.5, -5.5), (9, -4.5), *arc((6.5, 0), 4.6, -70, 70, 5), (9, 4.5), (8.5, 5.5), (7.5, 8), (0, 9)], 0, X, 20)
        p.turn((s * 240, 0, 0), [(0, -13), (4, -12), (5.5, -9.5), (4.5, -7.5), (8, -5), (10.2, -1), (10, 3), (8, 6), (7.5, 8), (11, 9), (11, 10.5), (0, 10.5)], 0, n=20)


@draw('dining-room/chandelier cup 1', 'dining-room/chandelier cup 2', 'dining-room/chandelier cup 3', 'dining-room/chandelier cup 4')
def chandelier_cup(p: Prop):
    """A drip pan with a socket for the candle, and eight glass drops: they jingle when the lamp is knocked."""
    p.turn((0, 0, 0), [(0, -10), (10, -10), (10.5, -8), (8.5, -5), (9.5, -2), (15, 1), (23, 3), (28.5, 6), (30, 8.4), (29.4, 9.8), (28, 9.6), (22, 6.2), (15.5, 5),
                       (15.2, 11), (14.6, 12), (13, 12), (12.4, 11), (12.4, 4), (0, 4)], 0, n=36)
    for k in range(8):
        a = 2 * pi * (k + .5) / 8
        p.turn((26 * cos(a), 26 * sin(a), 0), [(0, -11.5), (1.6, -11), (3, -8.6), (3.1, -6.4), (2.2, -3.2), (.9, 0), (.8, 4.5), (0, 5)], ('#BFE4F2', 'glass'), n=8)


@draw('dining-room/chandelier candle 1', 'dining-room/chandelier candle 2', 'dining-room/chandelier candle 3', 'dining-room/chandelier candle 4')
def chandelier_candle(p: Prop):
    """A wax sleeve with a few drips that ran down, and the brass socket of its bulb."""
    runs = ((.4, 12, .27), (1.45, -17, .24), (2.7, 24, .3), (3.75, 0, .25), (5.2, -8, .28))        # where a drip ran, and how far down

    def skin(a, z):
        r = 10.6
        for at, end, wide in runs:
            across, bead = abs((a - at + pi) % (2 * pi) - pi) / wide, max(0, 1 - ((z - end) / 5) ** 2) ** .5
            if across < 1:
                r += (1 - across ** 2) ** .7 * max(1.5 * bead, .75 * min(1, max(0, (z - end) / 5)) * (1 - max(0, z - 34) / 14))
        return r
    tall = [-43, -23, *range(-21, 31, 3), 33, 36.5, 39.5]
    rings = [[(skin(a, z) * k * cos(a), skin(a, z) * k * sin(a), z) for a in (2 * pi * i / 48 for i in range(48))] for z, k in [(z, 1) for z in tall] + [(41.6, .96), (42.4, .88), (41.6, .8), (40, .74)]]
    p.loft(rings, 0)
    p.turn((0, 0, 0), [(6.4, 38), (7, 39), (7, 43.6), (6.2, 44.6), (0, 44.6)], ('#C9A43A', 'brass'), n=18)


@draw('dining-room/chandelier bulb 1', 'dining-room/chandelier bulb 2', 'dining-room/chandelier bulb 3', 'dining-room/chandelier bulb 4')
def chandelier_bulb(p: Prop):
    """A bulb blown in the shape of a flame. One paint only: the lamp makes the whole of it glow."""
    p.turn((0, 0, 0), curve([(0, -22.5), (5.2, -22), (6.4, -19), (10.4, -14), (13.4, -7), (13.8, -1), (11.8, 6), (8.2, 12), (4.8, 16.5), (2.2, 20), (0, 22.5)], 2), 0, n=24)


# ---------- the lamp over the still life ----------

@draw('dining-room/art light')
def art_light(p: Prop):
    """The wall plate of a picture lamp: a pressed field, a boss for the arm and two brass nuts."""
    wall = (p.hi.x, 0, p.mid.z)
    p.stack(wall, [(0, 76, 190, 24), (9, 76, 190, 24), (12, 62, 176, 20), (17, 54, 168, 18)], 0, 2.4, OUT)
    p.turn(wall, [(0, 10), (31, 10), (30, 18), *curve([(28, 20), (22, 24), (19, 31), (18.5, 36)], 3), (17, 39), (13, 40), (0, 40)], 0, OUT, 36)
    for y in (-66, 66):
        p.turn((wall[0] - 16, y, wall[2]), [(0, 0), (9, 0), (9, 2), (6.6, 2.4), (6.2, 5), (4, 7), (0, 7.8)], BRASS, OUT, 18)


@draw('dining-room/art light bracket')
def art_light_bracket(p: Prop):
    """A brass arm with a knuckle that lets the lamp tilt, and a thumbscrew that holds it."""
    p.tube([(p.lo.x, 0, 0), (p.hi.x, 0, 0)], 6.6, 0, 16)
    for x, turn in ((58, OUT), (-58, X)):
        p.turn((x, 0, 0), [(0, 0), (14, 0), (15, 2), (15, 5), (13, 7), (10, 8.5), (9, 13), (7.4, 15), (0, 15)], 0, turn, 28)
    p.turn((4, 0, 0), [(0, -11), (12.6, -11), (14, -9.6), (14, -4), (13, -3), (13, 3), (14, 4), (14, 9.6), (12.6, 11), (0, 11)], 0, Y, 32)
    for s in (-1, 1):
        p.turn((4 + s * 14, 0, 0), [(0, -3), (9, -3), (9.6, 0), (8, 4), (6.6, 6), (0, 6)], 0, X if s > 0 else OUT, 20)
    p.turn((4, 0, 0), [(0, 10), (4, 10), (4, 12), (8, 12.6), (8.6, 13.6), (8.6, 16.6), (7.6, 17.8), (0, 17.8)], 0, Y, 12)
    p.screw((4, -11, 0), 5.5, 0, FRONT)


@draw('dining-room/art light hood')
def art_light_hood(p: Prop):
    """A drum of bent metal with a long slot below for the tube, cream inside, with pressed ends, brass bands and two sockets."""
    half, cream = p.hi.y, ('#FFF0C9', 'painted_metal')
    drum = lambda r: [(r * cos(a), r * sin(a)) for a in (radians(7.5 * i - 45) for i in range(37))]
    ends = (3 - half, half - 3)
    p.sheet([[(x, y, z) for y in ends] for x, z in drum(50)], 0)
    p.sheet([[(x, y, z) for y in ends[::-1]] for x, z in drum(46.6)], cream)
    for x in (-34.2, 34.2):
        p.tube([(x, ends[0], -34.2), (x, ends[1], -34.2)], 3.2, 0, 10)                       # the rolled edges of the slot
    for s, out, into in ((-1, FRONT, turned(x=-90)), (1, turned(x=-90), FRONT)):
        p.turn((0, s * (half - 4), 0), [(0, -4), (50, -4), (52, -2.4), (52.4, 0), (52, 2.4), (50, 4), (47, 4.4), (42, 3.4), (38, 1.8), (34, 1.4), (0, 1.4)], 0, out, 56)
        p.turn((0, s * (half - 8), 0), [(0, 0), (46.8, 0), (46.8, 1.4), (0, 1.4)], cream, into, 40)
        p.tube([(x, s * (half - 44), z) for x, z in drum(50.4)], 2.8, BRASS, 8)
        p.turn((0, s * (half - 3), 0), [(0, -1), (11, -1), (11, 2), (8, 3.4), (7, 5), (4.6, 7), (0, 7.8)], BRASS, out, 20)
        p.turn((0, s * (half - 8), -45), [(0, 0), (9.5, 0), (9.5, 3), (7.4, 5), (7.4, 18), (8.6, 20), (8.6, 54), (7.4, 56), (7.4, 50), (0, 50)], BRASS, into, 20)
    p.turn((0, 224, -55), [(2, 6), (2, .4), (3.2, -.6), (4.8, -.4), (5.2, .8), (4, 3), (3.6, 6)], BRASS, n=14)      # where the pull chain comes out
