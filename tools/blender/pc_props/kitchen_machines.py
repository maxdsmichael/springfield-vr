"""The big machines of the kitchen."""
from math import cos, pi, sin, tau

from mathutils import Vector

from . import draw
from .kit import Piece, Prop, X, arc, curve, oblong, soft, turned

RUBBER = ('#2F333B', 'rubber')
STEEL = ('#C3CAD1', 'steel')
DARK = ('#33363D', 'iron')
WHITE = ('#F4F1E6', 'plastic')
CHROME = ('#C9CDD2', 'chrome')
FRONT = turned(x=90)                       # a plate drawn flat stands up and looks at -y
BEND = [(1 - sin(k * pi / 6), cos(k * pi / 6) - 1) for k in range(4)]      # a round edge in three pieces: (inset, height) from the face to the side


def moved(outline, x=0, y=0):
    """The same outline at another place."""
    return [(a + x, b + y) for a, b in outline]


def take_in(p, *names):
    """The knobs and buttons that the room puts on a machine are parts of their own, and the kit leaves them as they were.
    This takes them in as moving parts, so that the machine's drawing has them too."""
    first = p.pieces[0]
    p.pieces += [Piece(o, o.matrix_local.inverted() @ first.frame) for o in first.ob.children if o.name in names]


def case(q, at, size, r, edge, paint, turn=turned(), steps=5):
    """A box for cut(), with corners of radius r and soft edges. A second line runs beside each bend, so that the large faces
    stay flat in the light, whatever is cut out of them."""
    rows = [(edge + 2, 0), *[(edge * i, -edge * z) for i, z in BEND], (0, edge + 2)]
    rings = []
    for inset, z in [(i, z - size[2] / 2) for i, z in rows] + [(i, size[2] / 2 - z) for i, z in reversed(rows)]:
        w, d, c, ring = size[0] / 2 - inset, size[1] / 2 - inset, max(r - inset, .5), []
        for x, y, a in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
            bend, on = arc((x * (w - c), y * (d - c)), c, a, a + 90, steps), (-2 * sin(a * pi / 180), 2 * cos(a * pi / 180))
            ring += [(bend[0][0] - on[0], bend[0][1] - on[1]), *bend, (bend[-1][0] - on[1], bend[-1][1] + on[0])]
        rings.append([Vector(at) + turn @ Vector((*point, z)) for point in ring])
    q.loft(rings, paint)


def plate(w, h, r, steps, x=0, y=0):
    """The outline of a plate with round corners, for any inset: a function."""
    return lambda i: moved(oblong(w - 2 * i, h - 2 * i, r - i, steps), x, y)


def over(line, edge):
    """Rows for enamel(): a round edge from the side of a sheet up to its face."""
    return [(line(edge * i), edge * z) for i, z in reversed(BEND)]


def into(line, edge):
    """The same around an opening: from the face down into it."""
    return [(line(-edge * i), edge * z) for i, z in BEND]


def enamel(p, at, rows, paint, turn=turned(), caps=False):
    """A pressed sheet: a skin over (outline, height) rows, from its back to its face. After a round edge one more row runs
    beside it, so that the large face stays flat in the light."""
    p.loft([[Vector(at) + turn @ Vector((x, y, z)) for x, y in line] for line, z in rows], paint, caps)


def field(p, at, w, h, r, deep, edge, paint, turn=turned()):
    """A flat field with a round edge that stands `deep` out of a larger sheet. `at` is the middle of its face."""
    line = plate(w, h, r, 4)
    enamel(p, at, [(line(0), -deep), *over(line, edge), (line(edge + 2), 0)], paint, turn, caps=True)


def slot(q, at, w, h, deep, paint, turn):
    """A tool for cut(): an air slot in a sheet, dark inside, with a bevel in the sheet's own paint. `at` lies on the sheet, and
    the z of `turn` points out of it."""
    q.slab(Vector(at) - turn @ Vector((0, 0, deep / 2 - 1)), oblong(w, h, h / 2, 3), deep + 2, 0, DARK, turn)
    q.stack(at, [(-1.2, w - .4, h - .4, h / 2), (.6, w + 3.2, h + 3.2, h / 2 + 1.6)], paint, 0, turn, 3)


def wire_rack(p, lo, hi, z, tall, tines, wire):
    """A basket of bent wire: hoops across, runners along, a double rim, and rows of tines to stand plates in."""
    y = lambda k, n: lo[1] + 6 + (hi[1] - lo[1] - 12) * k / n
    for k in range(13):
        p.tube(soft([(lo[0] + 3, y(k, 12), z + tall), (lo[0] + 14, y(k, 12), z + 3), (hi[0] - 14, y(k, 12), z + 3), (hi[0] - 3, y(k, 12), z + tall)], 14, 3), 1.7, wire, 6, caps=False)
    for k in range(9):
        x = lo[0] + 14 + (hi[0] - lo[0] - 28) * k / 8
        p.tube(soft([(x, lo[1] + 3, z + tall), (x, lo[1] + 12, z + 6), (x, hi[1] - 12, z + 6), (x, hi[1] - 3, z + tall)], 14, 3), 1.7, wire, 6, caps=False)
    for high in (tall - 1, tall * .55):
        p.tube([(q[0] + (lo[0] + hi[0]) / 2, q[1] + (lo[1] + hi[1]) / 2, z + high) for q in oblong(hi[0] - lo[0] - 5, hi[1] - lo[1] - 5, 22, 5)], 2.4 if high > tall * .8 else 1.8, wire, 7, closed=True)
    for x in tines:
        for k in range(1, 12):
            p.tube([(x, y(k, 12), z + 5), (x - 3, y(k, 12), z + tall * .5), (x - 14, y(k, 12), z + tall * .92)], 1.7, wire, 6)


@draw('dishwasher')
def dishwasher(p: Prop):
    """A sheet metal cabinet around a deep-drawn steel tub, a door with a pressed field and a bar handle, two wire racks."""
    blue, tub, wire, plinth, button, cream = '#7B83EB', '#8D979E', '#DCE4EA', '#4A4F96', '#3F8FD9', '#E8E4D8'
    p.moving = ''
    p.cut(lambda q: q.box((0, 12.5, 485), (600, 595, 770), 7, blue), lambda q: q.box((0, -100, 442), (536, 760, 624), 38, tub), 2)
    p.tube([(x, -288, z + 442) for x, z in oblong(552, 640, 40, 6)], 6, RUBBER, 8, closed=True)            # the door seal
    p.cut(lambda q: q.box((0, -297.5, 812.5), (600, 25, 115), 6, blue), lambda q: q.box((-120, -312, 815), (300, 12, 46), 5, plinth), 1)
    for k in range(5):                                                                                   # the names of the programmes, as small lit marks
        p.slab((-240 + 60 * k, -306.5, 821), oblong(26, 4, 2), 1.4, .4, cream, FRONT)
        p.slab((-240 + 60 * k, -306.5, 808), oblong(6, 6, 3), 1.4, .4, cream, FRONT)
    p.box((0, 30, 50), (600, 560, 100), 4, plinth)
    for k in range(9):
        p.slab((-120 + 30 * k, -250.2, 52), oblong(18, 40, 6), 1, .3, RUBBER, FRONT)                      # vents in the kick plate
    for side in (-1, 1):
        p.box((side * 256, 0, 457), (12, 540, 10), 3, tub)
        p.box((side * 253.5, 0, 153), (17, 540, 14), 4, tub)
    p.turn((0, 0, 0), soft([(24, 129), (22, 138), (14, 146), (12, 156), (0, 157)], 2), wire, n=24)          # the spray arm on its hub
    blade = [(200 * a, w * b) for a, w, b in ((-1, 6, -1), (-.86, 15, -1), (-.3, 9, -1), (0, 13, -1), (.3, 9, -1), (.86, 15, -1), (1, 6, -1),
                                               (1, 6, 1), (.86, 15, 1), (.3, 9, 1), (0, 13, 1), (-.3, 9, 1), (-.86, 15, 1), (-1, 6, 1))]
    p.slab((0, 0, 150), soft(blade, 12, closed=True), 8, 3, wire)
    for x in (-172, -120, -60, 60, 120, 172):
        p.turn((x, 0, 154), [(3.4, -.2), (3.4, 1.2), (1.8, 1.6), (1.6, .4), (0, .4)], RUBBER, n=12)

    p.moving = 'button'
    p.stand((200, -310, 815), FRONT)
    p.stack((0, 0, 0), [(-2, 38, 38, 9), (6, 38, 38, 9), (12, 32, 32, 8)], button, 1.6)
    p.stand()

    p.moving = 'door'
    # The racks roll just over the open door. So the liner lies sunk in its back, and nothing stands out further than the old door: y -285.
    p.cut(lambda q: q.slab((0, -297.5, 427.5), oblong(590, 635, 9), 25, 5, blue, FRONT), lambda q: q.slab((0, -284, 427.5), oblong(530, 575, 34), 20, 0, STEEL, FRONT), 2)
    p.slab((0, -310.6, 372), oblong(520, 470, 26), 5, 2.4, blue, FRONT)                                    # the pressed field
    p.slab((0, -293.5, 427.5), oblong(500, 545, 26), 4, 1.8, STEEL, FRONT)                                 # the liner
    p.slab((96, -293, 470), oblong(150, 96, 14), 8, 2.6, STEEL, FRONT)                                     # the soap box and its latch
    p.slab((60, -288.8, 470), oblong(64, 74, 10), 3, 1.2, RUBBER, FRONT)
    p.box((146, -288, 470), (16, 5, 30), 2, cream)
    p.tube(curve([(-184, -309, 667), (-184, -326, 667), (-180, -337, 667), (-168, -342, 667), (0, -342, 667), (168, -342, 667), (180, -337, 667), (184, -326, 667), (184, -309, 667)], 5), 8, cream, 16)
    for side in (-1, 1):
        p.turn((side * 184, -310, 667), [(13, 0), (13, 2.5), (9, 5), (8, 6)], cream, FRONT, 24)

    if len(p.pieces) > 1:                    # the racks only show where the door opens
        for name, z, tall, tines in (('rack lower', 160, 108, (-150, -50, 50, 150)), ('rack upper', 462, 96, (-60, 60))):
            p.moving = name
            wire_rack(p, (-255, -270), (255, 260), z, tall, tines, wire)
            p.slab((0, -268, z + tall - 16), oblong(120, 26, 8), 6, 2, cream, FRONT)                        # the pull


def dial(p, r, deep):
    """A drum on a skirt, with a grip across it and a white pointer. It lies flat, and is a little larger than the old drum."""
    p.turn((0, 0, 0), [(r + 3.2, 0), (r + 3.2, 3.6), (r + 2.2, 5.6), (r + 1.2, 6), (r + 1, deep - 1.6), (r - .8, deep + .6), (0, deep + .8)], '', n=28)
    p.loft([[(x, y, deep + z) for x, y in oblong(r * .62 - 2 * i, r * 1.84 - 2 * i, r * .3 - i, 4)] for z, i in ((.2, 0), (3.1, 0), (4.8, .7), (5.5, 2.4))], '')
    p.box((0, r * .5, deep + 5.3), (r * .16, r * .7, 1), 0, ('old', 1))


def burner(p, x, y):
    """A chrome drip bowl let into the top, the burner on its stem, and a cast grate with four fingers. stove.gd puts a finer head
    and cap over these, with the pin that lights the gas (godot/lib/pc_shapes/cooking.gd), so these stay just inside them."""
    iron, head = '#65696F', ('#AEB3B8', 'steel')
    p.turn((x, y, 0), [(93, 914), (92.4, 917.4), (88, 918), (83, 911.5), (62, 903.4), (28, 902)], CHROME, n=44)
    p.turn((x, y, 0), [(30, 901), (30, 925.8), (25, 926.8)], head, n=32)
    p.turn((x, y, 0), [(26, 926.6), (43.4, 941.6), (43.4, 950), (39.6, 953.8), (37.2, 954), (37.2, 957.4), (0, 959.4)], [head] * 4 + [DARK] * 2, turned(z=9), 20)
    for k in range(10):                                             # a port under each flame, flat on one of the head's 20 sides
        a = k * pi / 5
        p.sheet([[(x + r * cos(a) - side * sin(a), y + r * sin(a) + side * cos(a), z) for side in (-1.5, 1.5)] for r, z in ((42.3, 950.6), (39.34, 953.6))], DARK)
    p.turn((x, y, 0), [(84, 921), (85.4, 925), (83.7, 930.7), (79.5, 933.8), (74.5, 933.8), (70.3, 930.7), (68.6, 925), (70, 921), (84, 921)], iron, n=40)
    claw = [(87.5, 912), *arc((71.5, 956), 16, 0, 90, 6), *arc((37, 968.5), 3.5, 90, 270, 4), (57, 965), (63.8, 963), (68.7, 957.5), (70.5, 950), (70.5, 912)]
    for a in (0, 90, 180, 270):
        p.slab((x, y, 0), claw, 12, 3, iron, turned(x=90, z=a), steps=2)
        p.box((x + 77.5 * cos(a * pi / 180), y + 77.5 * sin(a * pi / 180), 917.4), (13, 25, 9), 0, iron, turned(z=a))      # its feet


def shaker(p, x, body, holes):
    """A glazed barrel, and a metal cap with a rolled rim and holes."""
    y, z = 234.4, 1179
    barrel = curve([(20.2, 4), (24.6, 20), (26.1, 43), (24.4, 70), (19, 96)], 3)
    p.turn((x, y, z), [(0, 1.5), (14, 1.5), (15.6, 0), (18.6, 0), *barrel], body, n=28)
    p.turn((x, y, z), [(19, 93.4), (22.6, 93.4), (23, 101.5), (25.6, 102), (26.5, 104.2), (25.4, 107.6), (20.4, 113.8), (13, 118.4), (0, 121)], '#B6BBC2', n=28)
    for r, way in holes:
        p.turn((x + r * cos(way), y + r * sin(way), z + 121 - r * .2), [(0, -1), (2.3, .2 if r else -.3), (0, .3)], DARK, turned(y=11.3, z=way * 180 / pi) if r else None, 9)


@draw('kitchen/stove')
def stove(p: Prop):
    """A gas range of enamelled sheet: a body, a sloping panel, a top with a raised rim, and a back with the clock."""
    olive, plinth, white, tin, red = '#888216', '#565218', '#D2D2D6', '#7290AD', '#A30036'
    take_in(p, *(f'moving stove dial {k}' for k in range(1, 7)))
    p.over_code = True                                              # stove.gd cuts the window out of the old door. This door has one
    p.moving = ''

    def hollow(q):                                                  # the oven is a prop of its own, and stands in here
        q.box((0, 5, 484), (654, 506, 528), 0, plinth)
        q.slab((1, -250, 500), oblong(596, 450, 30, 7), 40, 0, plinth, FRONT)
        q.stack((1, -256.2, 500), [(-2.2, 595.6, 449.6, 30), (.6, 601.2, 455.2, 32.8)], olive, 0, FRONT, 7)
    p.cut(lambda q: case(q, (0, 3.7, 460), (760, 519.8, 688), 16, 5, olive, steps=4), hollow)
    p.slab((0, 3.7, 804), oblong(754, 513.8, 13, 3), 16, 0, plinth)                                        # the dark gap between body and panel
    p.loft([[(x, y + b, z) for x, b in oblong(w, d, 16, 4)] for z, w, d, y in ((807, 754, 513.8, 3.7), (808.6, 758.6, 518.4, 3.7), (811, 760, 519.8, 3.7),
            (816, 760, 519.8, 3.7), (824, 760, 518.2, 4.5), (909, 760, 498, 14.6), (912.5, 746, 484, 14.6))], olive, caps=False)     # the panel with the knobs leans back
    p.loft([[(1 + x, y - 20, z) for x, y in oblong(w, d, 14, 4)] for z, w, d in ((0, 673, 439), (2.5, 678, 444), (120, 678, 444))], plinth, caps=False)
    field(p, (0, -261.3, 190), 690, 108, 14, 6, 3, olive, FRONT)                                           # the pan drawer
    p.tube([(1 + x, -256.3, 500 + z) for x, z in oblong(606, 460, 35, 7)], 3.4, DARK, 8, closed=True)      # the door shuts on this cord

    # The top: a rolled rim, a sunk field with four wells, and the burners in them.
    rim, well = plate(760, 451, 20, 5), plate(714, 411, 22, 5, y=2.5)
    enamel(p, (0, -14.5, 920.5), [(rim(14), -9), (rim(1.5), -9), (rim(0), -7.5), *over(rim, 4), *into(well, 4), (well(0), -8)], olive)
    fires = [(x, y) for x in (-237, 236.2) for y in (-112.5, 98)]
    p.slab((0, -12, 912.5), oblong(730, 428, 2, 1), 5, 0, olive, holes=[[(x + 90 * cos(k * pi / 10), y + 12 + 90 * sin(k * pi / 10)) for k in range(20)] for x, y in fires])
    for x, y in fires:
        burner(p, x, y)

    # The back, with its bump for the clock, and slots where the oven breathes out.
    def back(edge, low, r):
        a, b, top = 78 - edge * .8, 91 - edge * .5, 1179 - edge
        bump = [(2.4 + a * cos(t * pi / 22), 1179 + b * sin(t * pi / 22)) for t in range(1, 22)]
        half = [(380 - edge, low), *arc((380 - edge - r, top - r), r, 0, 90, 8)]
        return soft([*half, (2.4 + a, top), *bump, (2.4 - a, top), *[(-x, z) for x, z in reversed(half)]], [*[0] * 10, 10, *[0] * 21, 10, *[0] * 10], 3, closed=True)
    enamel(p, (0, 210.4, 0), [(back(0, 909.5, 42), -53.2), *over(lambda i: back(i, 909.5, 42 - i), 7), (back(19, 940, 23), 0)], olive, FRONT, caps=True)
    p.slab((0, 208.6, 0), back(17, 938, 28), 5, 1.6, olive, FRONT, holes=[moved(oblong(12, 38, 5.9, 3), 2.4 + 28 * k, 973) for k in range(-2, 3)], steps=1)
    p.box((2.4, 211, 973), (140, 2, 46), 0, DARK)

    # The clock: a white face behind a chrome ring, twelve marks, and one hand. It is a timer and shows no time of day.
    mid = 2.4, 1128.5

    def ellipse(a, b):                                              # the points sit closer together where it bends more
        turns = [k * tau / 36 + .13 * sin(k * tau / 18) for k in range(36)]
        return [(a * cos(t), b * sin(t)) for t in turns]
    p.slab((mid[0], 204, mid[1]), ellipse(52, 92), 14, 0, white, FRONT)
    p.tube([(mid[0] + x, 200, mid[1] + z) for x, z in ellipse(51.5, 91.5)], 5.2, CHROME, 8, closed=True, ref=(0, 1, 0))
    for k in range(12):
        long, wide = (15, 2) if k % 3 == 0 else (8, 1.3)
        end = Vector((43 * cos(k * pi / 6), 83 * sin(k * pi / 6)))
        way = end.normalized()
        side, start = Vector((-way.y, way.x)) * wide, end - way * long
        p.slab((mid[0], 196.6, mid[1]), [tuple(q) for q in (start - side, end - side, end + side, start + side)], 1.2, 0, DARK, FRONT)
    p.stand((mid[0], 193.6, mid[1]), FRONT @ turned(z=-29.6))
    p.slab((0, 0, 0), soft([(-4.6, -14), (4.6, -14), (4.2, 10), (1, 64), (-1, 64), (-4.2, 10)], [4, 4, 0, .8, .8, 0], 2, closed=True), 2.4, .8, red, steps=1)
    p.turn((0, 0, 0), [(7, 0), (7, 2), (5.4, 3.8), (0, 4.6)], red, n=18)
    p.stand()

    # A tin for recipes on the ledge.
    p.box((-273.4, 242.3, 1200), (88, 38, 42), 4, tin, steps=2)
    p.box((-273.4, 242.3, 1229), (92.6, 42.4, 18), 4.5, tin, steps=2)
    p.slab((-273.4, 222.8, 1200), oblong(46, 24, 4, 2), 1.6, .5, white, FRONT)
    p.slab((-273.4, 221.2, 1222), oblong(12, 13, 4, 2), 2.4, .8, CHROME, FRONT)

    # Under each knob the panel swells out to meet it, because the knob stands upright and the panel leans. Then what the knobs
    # do: a spot for each burner, with a large one for its own, and a ring of marks for the oven.
    for x, now in ((-270, (-1, -1)), (-180, (-1, 1)), (195, (1, -1)), (280, (1, 1))):
        p.turn((x, 0, 885), [(32, 227), (28, 241)], olive, FRONT, 28)
        p.turn((x, 0, 885), [(28.2, 240.4), (28.2, 242.6), (24, 244)], CHROME, FRONT, 28)
        for a in (-1, 1):
            for b in (-1, 1):
                r = 4.4 if (a, b) == now else 2.2
                p.turn((x + a * 6, -251.8 + b * 1.4, 838 + b * 6), [(r, -1.4), (r - .3, .8), (0, .8)], white, turned(x=76.6), 16 if r > 4 else 9)      # they lean back with the panel
    for x in (155, 285):
        for k in range(9):
            p.box((x + 39 * sin((k - 4) * pi / 5.4), 205.8, 1060 + 39 * cos((k - 4) * pi / 5.4)), (2.6, 1, 8 if k % 4 == 0 else 5), 0, white, turned(y=(k - 4) * 180 / 5.4))

    for k, (x, y, z, r, deep) in enumerate([(x, -242, 885, 23, 28) for x in (-270, -180, 195, 280)] + [(x, 210, 1060, 28, 30) for x in (155, 285)]):
        p.moving = f'dial {k + 1}'
        p.stand((x, y, z), FRONT)
        dial(p, r, deep)
        p.stand()

    p.moving = 'salt'
    shaker(p, 183.6, '#ECEDEE', [(0, 0), *[(10, k * pi / 3) for k in range(6)]])
    p.moving = 'pepper'
    shaker(p, 276.1, '#F17EC1', [(7.5, k * pi / 1.5 + pi / 2) for k in range(3)])

    # The door: a raised frame around the window, a seal that holds the glass of stove.gd, a steel liner, and the bar.
    p.moving = 'door'
    pane = 1, 474.2
    # The liner lies sunk in the back, because the racks come out right over the open door. The plate behind it has the room's paint for the
    # back of this door (surface 4, "cap moving oven door").
    sheet, sunk, hole = plate(624, 490, 42, 6), plate(584, 438, 28, 6, y=-6.2), plate(530, 342, 46, 6, y=-32)
    enamel(p, (1, -275.8, 506.2), [(hole(0), -12), (sunk(0), -12)], ('old', 4), FRONT)
    enamel(p, (1, -275.8, 506.2), [(sunk(0), -12), (sunk(0), -19.6), (sheet(3), -19.6), (sheet(0), -16.6), *over(sheet, 6), (sheet(8), 0), (hole(0), 0)], olive, FRONT)
    frame, hole = plate(580, 392, 58, 6), plate(524, 336, 45, 6)
    enamel(p, (pane[0], -291, pane[1]), [(frame(0), -17), *over(frame, 6.5), *into(hole, 6.5), (hole(0), -9)], olive, FRONT)
    p.slab((pane[0], -275, pane[1]), oblong(540, 352, 52, 5), 29, 1, '#181A1D', FRONT, holes=[oblong(516, 328, 42, 6)], steps=1)
    p.slab((1, -262, 500), oblong(583, 437, 27.5, 5), 8, 2.4, STEEL, FRONT, holes=[moved(oblong(520, 332, 44, 6), 0, -25.8)], steps=1)
    for x, z in ((-272, 300), (274, 300), (-272, 698), (274, 698)):
        p.turn((x, -258, z), [(0, -1), (5, -1), (4.4, 1.4), (0, 2)], STEEL, turned(x=-90), 12)
    p.slab((-5, -305.7, 705), oblong(24, 13.2, 6.5, 4), 552, 0, '#4B5C7C', X)
    for x in (-282.2, 273.2):
        p.slab((x, 0, 0), soft([(-272, 667), (-272, 741), (-319.3, 741), (-319.3, 667)], [0, 0, 28, 28], 7, closed=True), 18.4, 4, '#1955A3', turned(x=90, z=90), steps=2)
        p.slab((x + (13 if x < 0 else -13), -305.7, 705), oblong(28.4, 17.2, 8.4, 4), 8, 1.6, CHROME, X, steps=1)

    # The towel: over the bar, in soft pleats, with a hem.
    p.moving = 'rag'
    line = [(-14, 319), (-14.6, 331), (-13, 333), *[(-13, z) for z in (420, 540, 650, 700)], (-9.5, 713), (-1, 719.4), (7, 713), (9, 690), (9.6, 440)]
    rows = []
    for y, z in line:
        loose = max(0, min(1, (712 - z) / 330))
        deep = 6 if y < -10 else 2
        rows.append([(-49 + (k / 12 - .5) * (192 + 20 * loose), -305.7 + y + deep * loose ** .6 * sin(k * 1.07 + .5) * (1 - .35 * sin(k * .47)), z + 7 * loose * sin(k * .26 + 3)) for k in range(13)])
    p.sheet(rows, '#6D3FA2', 2.6)


@draw('oven')
def oven(p: Prop):
    """The inside of the stove: a deep-drawn enamel box, wire guides for two racks, and a bent element that stove.gd lights."""
    black, guide, coil, rod = '#2E2A33', '#55505C', '#6A6470', '#C9CED3'
    p.moving = ''
    p.cut(lambda q: q.box((0, 0, 260), (620, 500, 520), 4, black),
          lambda q: q.stack((0, 0, 260), [(-230, 580, 480, 26), (300, 580, 480, 26)], black, 16, FRONT, 5), 3)
    field(p, (0, 228, 285), 470, 330, 30, 4, 1.8, black, FRONT)                                            # pressed fields: the back wall
    field(p, (0, 0, 23.5), 548, 420, 22, 5, 2, black)                                                      # ... and the loose floor
    p.slab((0, 0, 519), oblong(500, 380, 30, 4), 6, 2, black, steps=1)
    for side in (-1, 1):
        p.slab((side * 309, 0, 260), oblong(380, 380, 30, 4), 6, 2, black, X, steps=1)
        for y in (-186, 176):                                                                              # a ladder of wire on each wall
            p.tube([(side * 286.4, y, 54), (side * 286.4, y, 462)], 3, guide, 10)
        for z in (71.5, 146.5, 221.5, 296.5, 371.5, 446.5):
            p.tube(soft([(side * 288, -200, z), (side * 280, -206, z), (side * 280, 196, z), (side * 288, 190, z)], 5, 4), 3.5, guide, 10)

    # At the back: the block that holds the element, a lamp behind its lens, and the tube that feels the heat.
    p.slab((0, 226.5, 41), oblong(150, 34, 8, 3), 9, 2.5, STEEL, FRONT, steps=2)
    for x in (-40, 40):
        p.turn((x, 224, 39), [(12, -1), (12, 5), (9, 9), (0, 9.6)], ('#EDE6D6', 'china'), FRONT, 18)
        p.box((x * 3.9, -164, 27.6), (6, 16, 14), 1.4, STEEL, steps=1)                                     # clips under the element
        p.box((x * 1.5, 226, 41), (6, 4, 6), 1, DARK, steps=1)
    p.turn((-190, 229, 440), [(34, -2), (34, 4), (30, 7), (26, 6)], STEEL, FRONT, 28)
    p.turn((-190, 229, 440), [(27, 4), (24, 10), (15, 14), (0, 16)], ('#EDE6D6', 'glass'), FRONT, 24)
    p.tube([(150, 214, 468), (262, 214, 468)], 5, STEEL, 10)
    for x in (172, 240):
        p.tube([(x, 230, 468), (x, 214, 468)], 3, STEEL, 8)

    p.moving = 'element'
    half = [(214, 170), (214, -164), (82, -164), (82, 96)]
    line = [(40, 230), (40, 170), *half, *[(-x, y) for x, y in reversed(half)], (-40, 170), (-40, 230)]
    p.tube([(x, y, 39) for x, y in soft(line, [0, 26, *[38] * 8, 26, 0], 7)], 5, coil, 12)

    for name, z in (('rack 1', 150), ('rack 2', 300)):
        p.moving = name
        p.tube([(x, y - 10, z + 4) for x, y in oblong(562, 442, 20, 7)], 4, rod, 12, closed=True)
        for k in range(15):
            p.tube([(-245 + 35 * k, -231, z + 5.6), (-245 + 35 * k, 211, z + 5.6)], 2.4, rod, 8, caps=False)
        for y in (-110, 100):
            p.tube([(-281, y, z + 3), (281, y, z + 3)], 3, rod, 8, caps=False)
        p.tube(soft([(-252, 211, z + 4), (-252, 213, z + 17), (252, 213, z + 17), (252, 211, z + 4)], 8, 5), 2.8, rod, 10)       # stops a dish
        p.tube(soft([(-200, -231, z + 4), (-200, -233, z - 10), (200, -233, z - 10), (200, -231, z + 4)], 9, 5), 3.2, rod, 10)   # the pull


@draw('kitchen/range hood')
def range_hood(p: Prop):
    """A pressed canopy over the stove: a rolled lip, air slots, two keys and two switches in front, and the lamp and the grease
    filter in the hollow under it. range_hood.gd puts the glass of the lamp in the chrome frame."""
    olive, inside, blue = '#888216', '#565218', '#51A3E1'
    take_in(p, 'moving hood light button', 'moving hood fan button')
    p.moving = ''
    front = lambda z: -241.6 + .3483 * z                            # the sheet leans back, and the sides lean in a little
    lean = turned(x=70.8)

    def skin(q, levels, r, paint):                                  # the points beside each corner keep the large faces flat
        q.loft([[(x, y, z) for x, y in soft([(w, back), (-w, back), (-w, f + 40), (-w, f), (40 - w, f), (w - 40, f), (w, f), (w, f + 40)],
                                             [r[0], r[0], 0, r[1], 0, 0, r[1], 0], 5, closed=True)]
                for z, out, back in levels for w, f in [(380 - .2236 * z + out, front(z) - out)]], paint)

    def holes(q):
        skin(q, [(-10, -23, 236), (38, -25, 236), (43.6, -29, 236), (46, -36, 236), (46, -39, 233)], (12, 12), inside)
        skin(q, [(-.6, -19.2, 239.8), (3.4, -23.4, 235.6)], (12, 12), olive)
        for k in range(-5, 6):
            slot(q, (42 * k, front(96), 96), 28, 8.4, 9, olive, lean)
    p.cut(lambda q: skin(q, [(z, out, 250) for z, out in ((0, -3), (1.2, 2), (4, 5), (12, 5), (14.6, 3.6), (16, .6), (18, 0), (22, 0), (112, 0), (115, 0), (118.6, -1.4), (120, -4.6), (120, -14))],
                         (0, 24), olive), holes)

    # The keys sit in a steel strip, the switches in a small plate.
    for x, z, w, h in ((0, 33, 334, 31), (281.5, 61, 86, 54)):
        field(p, Vector((x, front(z), z)) + lean @ Vector((0, 0, 2)), w, h, 9, 3, 1.2, STEEL, lean)
    for x in (-115, 115):
        p.slab((x, -232, 33), oblong(62, 33, 7, 4), 10, 1.4, CHROME, FRONT, holes=[oblong(54, 26, 3.6, 4)])
    for x in (-156, 156, 246, 317):
        p.screw((x, front(33 if abs(x) < 200 else 61) - 1.9, 33.7 if abs(x) < 200 else 61.7), 3.4, STEEL, lean)
    for x in (260.5, 302.5):
        p.turn((x, front(66) - 1, 66), [(10, 0), (10, 4), (8.6, 5.4), (0, 5.4)], CHROME, lean, 6)
        p.turn((x, front(66), 66), [(3.6, 0), (3.6, 12), (5, 24), (6.2, 32), (5.6, 36.6), (3, 39.4), (0, 40)], blue, turned(x=134), 18)

    # Seen from the stove: the lamp housing with its frame, and the filter behind it, a grid of bent slats.
    p.stack((0, -50, 0), [(4, 496, 256, 16), (47, 496, 256, 16)], olive, 3, steps=5)
    p.slab((0, -50, 3), oblong(488, 248, 14, 5), 4.8, 2, CHROME, holes=[oblong(454, 214, 7, 4)])
    p.stand((0, 158, 24), turned(x=9))
    p.slab((0, 0, 0), oblong(560, 132, 9, 4), 9, 2, STEEL, holes=[oblong(534, 106, 5, 3)])
    p.box((0, 0, 7), (540, 112, 2), 0, DARK)
    for k in range(10):
        p.box((0, -47.7 + 10.6 * k, 1), (536, 12, 1.6), 0, STEEL, turned(x=38))
    p.tube(soft([(-20, -61, -3), (-20, -61, -12), (20, -61, -12), (20, -61, -3)], 7, 3), 2.2, STEEL, 8)       # the pull that takes it out
    p.stand()
    for x in (-306, 306):
        p.turn((x, 0, 47), [(0, -4), (4, -3.4), (5.6, -.8)], STEEL, n=14)

    for x, name in ((-115, 'light'), (115, 'fan')):                 # the keys, with a sign on each: a lamp and a fan
        p.moving = name
        p.stand((x, -259, 33), FRONT)
        p.box((0, 0, -16.4), (52.4, 24.4, 33), 2.8, '')
        if name == 'light':
            p.turn((0, 0, 0), [(3.4, -.6), (3.4, .4), (2.6, .8), (0, .8)], DARK, n=16)
            for k in range(8):
                p.box((6.6 * cos(k * pi / 4), 6.6 * sin(k * pi / 4), 0), (3, 1.3, 1.4), 0, DARK, turned(z=45 * k))
        else:
            p.turn((0, 0, 0), [(2, -.6), (2, .8), (0, 1)], WHITE, n=14)
            blade = soft([(1, -1), (6, -4.4), (8.4, -1.6), (7.4, 2.4), (3, 1.4)], [0, 2, 2.4, 2.4, 0], 3, closed=True)
            for k in range(3):
                p.slab((0, 0, 0), blade, 1.4, 0, WHITE, turned(z=120 * k + 90))


@draw('kitchen/microwave')
def microwave(p: Prop):
    """A case in two halves, a front moulding and a sheet cover, on rubber feet. A framed door with a bow handle, a rim around the
    keys, and an inside with round corners. microwave.gd adds the pane, the catch, the plate, the keys, the bar and the light."""
    blue, inside, feet, grey = '#A3E7F4', '#E1D5C6', '#1955A3', '#969DA3'
    take_in(p, 'microwave base')
    p.over_code = True                                              # microwave.gd builds the old case again, with an opening
    p.stand(turn=turned(z=-90))                                     # it looks at -x in its room, and is drawn looking at -y
    p.moving = ''

    def shell(q):
        case(q, (0, 32, 134), (393, 210.4, 188), 23, 3.4, blue, FRONT, 6)
        case(q, (0, -73.2, 134), (400, 217.4, 32.6), 26, 4.4, blue, FRONT, 6)

    def holes(q):
        q.stack((-61.1, 0, 132.65), [(-95, 210.8, 165.4, 20), (110, 210.8, 165.4, 20)], inside, 9, FRONT, 6)
        q.stack((-61.1, -89.5, 132.65), [(-1.6, 210.4, 165, 20), (.6, 214.8, 169.4, 22.2)], blue, 0, FRONT, 6)
        slot(q, (69.7, -89.5, 132.6), 29, 11, 17, blue, FRONT @ turned(z=90))                              # where the catch goes in
        for side in (-1, 1):
            for k in range(8):
                slot(q, (side * 196.5, -12 + 13 * k, 172), 42, 6, 6, blue, turned(y=side * 90))
    p.cut(shell, holes)

    # The keys: the printed ones, for a game without microwave.gd, in a rim with a place for the bar that opens the door.
    first = len(p.points)
    p.keep('', where=lambda c: c.z > 20)
    for point in p.points[first:]:                                  # a little deeper, so that the bar can lie on them. Old
        point.x += .2                                               # faces do not turn with stand(): here the front is -x
    p.slab((146, -90.5, 131), oblong(95, 205, 9, 4), 4, 1.4, blue, FRONT, holes=[moved(oblong(87.6, 168.8, 5, 4), 0, 14.4), moved(oblong(81, 23.6, 4, 3), 0, -87)])
    p.slab((146, -88.9, 44), oblong(80, 22.6, 3.6, 3), 2, .1, WHITE, FRONT)
    for z in (44, 204):
        p.turn((-188, -94.5, z), [(0, 0), (4.2, 0), (5, 1), (5, 18), (4.2, 19), (0, 19)], blue, n=16)      # the hinge
    p.slab((0, 126, 134), oblong(350, 166, 16, 4), 3, 1.2, blue, FRONT)
    for x in (-162, 162):
        for z in (66, 202):
            p.screw((x, 127.4, z), 4, DARK, turned(x=-90))

    # Inside: a low step for the wheels of the plate, and the hub that turns it. The plate itself lies inside the finer one that
    # microwave.gd turns. Then the cover of the wave guide, and the holes in front of the lamp.
    p.turn((-60.7, 3, 0), [(76, 49.4), (75.4, 50.4), (74, 51.2), (15, 51.2)], inside, n=48)
    p.turn((-60.7, 3, 0), [(16, 51), (16, 53.4), (14.6, 55), (10.6, 56), (9, 63)], WHITE, n=20)
    p.turn((-60.7, 3, 0), [(0, 62.4), (70, 62.4), (76, 63.6), (80.5, 66.2), (81.6, 67.2), (81.2, 67.9), (79, 66.6), (75.6, 65), (70, 64), (0, 64)], ('#D7EEF4', 'glass'), n=40)
    p.slab((43.8, 26, 146), oblong(50, 72, 7, 3), 2.4, .9, WHITE, X)
    for k in range(7):
        a = k * pi / 3
        p.turn((44.4, -44 + (9 * cos(a) if k else 0), 176 + (9 * sin(a) if k else 0)), [(0, -.6), (2.8, -.6), (2.6, .3), (0, .3)], DARK, turned(y=-90), 10)

    for moving, profile, paint in (('', [(0, .4), (12, .4), (13.6, 1.4), (15, 4), (18.6, 21), (20.4, 26), (20.4, 33), (0, 33)], feet),
                                   ('base', [(0, -5), (12.4, -5), (13, -4.4), (13, .8), (0, .8)], '')):    # four soft pads instead of the room's one plate
        p.moving = moving
        for x in (-158.5, 158.5):
            for y in (-62.5, 99.5):
                p.turn((x, y, 0), profile, paint, n=24)

    p.moving = 'door'
    sheet, hole = plate(275.9, 188.5, 15, 5), plate(204, 159, 16, 5, -16.5, -.4)
    enamel(p, (-44.25, -99, 133.15), [(hole(0), -9), (sheet(2), -9)], ('old', 2), FRONT)                   # the room's paint for the back of this door, "cap moving microwave door"
    enamel(p, (-44.25, -99, 133.15), [(sheet(2), -9), (sheet(0), -7), *over(sheet, 3), (sheet(5), 0), (hole(0), 0)], grey, FRONT)
    frame, hole = plate(227, 182, 25, 6), plate(204, 159, 16, 6)
    enamel(p, (-60.75, -101.5, 132.75), [(frame(0), -4), *over(frame, 2.6), *into(hole, 2.6), (hole(0), -5)], grey, FRONT)
    p.slab((-60.75, -91.6, 132.75), oblong(206.6, 161.6, 17, 8), 11.6, 1, DARK, FRONT, holes=[oblong(198, 153, 13, 8)], steps=1)
    p.tube(soft([(66.5, -98, 78), (66.5, -117.6, 78), (66.5, -117.6, 158), (66.5, -98, 158)], 17, 6), 8.4, blue, 18)
    for z in (78, 158):
        p.turn((66.5, -98.6, z), [(13.4, 0), (13.4, 1.6), (11.6, 3.4), (7, 4.6)], blue, FRONT, 26)
