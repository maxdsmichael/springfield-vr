"""What stands on the kitchen counter, and the sink with its tap.

One layer of the game's glass paint hides 63 percent of what is behind it. So a jug has a single skin where you look into
it, and real thickness only at its rim and its foot."""
from math import cos, copysign, pi, radians, sin, tau

from . import draw
from .kit import X, Prop, arc, curve, oblong, soft, turned

MINT, GLASS, DARK = '#94C4C2', '#219BF1', '#43464C'
CHROME = ('#C9CDD2', 'chrome')
# Three ways to hold a flat drawing: (x, z) as seen from the front, (y, z) from the east, (-y, z) from the west.
FRONT, EAST, WEST = turned(x=90), turned(x=90, z=90), turned(x=90, z=-90)


def fluted(p, levels, flutes, paint, n=8, turn=0.0, caps=False):
    """A round skin with hollow flutes and a soft ridge between them. levels: (radius, height, depth of the flutes), from
    the bottom up. turn: where a ridge is."""
    round_ = [(turn + tau * i / (n * flutes), 1 - (2 * (i % n) / n - 1) ** 2) for i in range(n * flutes)]
    p.loft([[(cos(a) * (r - deep * dip), sin(a) * (r - deep * dip), z) for a, dip in round_] for r, z, deep in levels], paint, caps)


@draw('kitchen/blender')
def blender(p: Prop):
    """A beehive base with a bezel around its switch, a fluted jug with cup marks in a ribbed collar, steel blades, and a soft
    lid with a filler cap."""
    p.stand((-4.6, 0, 0))
    p.turn((0, 0, 0), [(0, 2.6), (54, 2.6), *arc((54.5, 13.2), 12.6, -74, 68, 7), *arc((52.4, 35.6), 11, -68, 68, 6),
                       *soft([(57, 47), (57.8, 50), (57.4, 69), (52, 74), (46, 74)], [0, 2, 5, 3, 0], 2)], MINT, n=54)
    for k in range(4):
        a = pi / 4 + k * pi / 2
        p.turn((cos(a) * 45, sin(a) * 45, 0), [(0, 0), (8, 0), (9, 1), (9.6, 4)], DARK, n=14)
    # The game puts the red button here: 36 by 22 mm, from 47 to 61 mm in front of the middle.
    p.slab((4.6, -54.5, 60), oblong(48, 32, 8, 4), 17, 1.8, DARK, FRONT, holes=[oblong(38, 24, 3, 2)])

    fluted(p, [(46, 73, 0), (52, 73, 0), (53.6, 74.4, .8), (53.6, 85, 2.2), (52.6, 87.2, 1.2), (49, 88.4, 0), (45, 88.4, 0)], 18, DARK, 5)
    p.turn((0, 0, 0), [(45.4, 88.4), (43.6, 85.4), (1, 85.4), (0, 85.4)], DARK, n=32)      # the seat under the glass floor
    wall, mark = lambda z: 48.6 + 31.6 * (z - 88) / 182, radians(-128)
    # A foot, ten flutes that fade out below the lid, and a rolled rim.
    fluted(p, [(wall(z) + swell, z, deep) for z, swell, deep in (
        (86, 0, 0), (89, 2.2, 0), (92, 3, 0), (95, 2.2, 0), (98, .4, 0), (103, 0, .8), (110, 0, 2.4), (122, 0, 3.4), (170, 0, 3.8), (222, 0, 3.6),
        (234, 0, 2.4), (243, 0, .8), (249, 0, 0), (254, .4, 0), (257, 2.4, 0), (261, 3.4, 0), (265, 2.8, 0), (270, 0, 0))], 10, GLASS, 8, mark - pi / 10)
    p.turn((0, 0, 0), [(0, 90), (34, 90.4), (43, 92.5), (48, 98)], GLASS, n=40)
    for k in range(5):                      # moulded cup marks, in the flute that looks into the room
        z, half = 128 + 25 * k, .45 if k % 2 else .7
        p.tube([(cos(mark + s * pi / 10) * r, sin(mark + s * pi / 10) * r, z) for s in (-half, -half / 2, 0, half / 2, half)
                for r in [wall(z) - 3.7 * (1 - s * s) + .3]], 1.5, GLASS, 6)
    p.turn((0, 0, 0), soft([(13, 90), (13, 93), (7.5, 95.5), (7.5, 102), (5, 106), (0, 106.5)], 1, 1), CHROME, n=16)
    for k in range(4):
        p.slab((0, 0, 98.6), soft([(3, -6), (18, -7), (33, -2), (33.6, 1), (20, 5.5), (3, 6)], 3, 2, closed=True), 1.4, 0, CHROME,
               turned(x=14, y=-24 if k % 2 else 12, z=20 + 90 * k))

    # Its plug hangs in the mouth of the jug. You see it through the glass from below.
    p.turn((0, 0, 0), soft([(0, 264), (72, 264), (76, 266), (76.4, 270.6), (83.4, 270.6), (85.6, 274), (85, 288), (80, 296.5), (66, 299.6), (39, 300.6), (37, 298.4), (30, 298.4)],
                           [0, 0, 0, 0, 1.6, 3, 7, 9, 12, 2, 1.4, 0], 2), MINT, n=58)
    fluted(p, [(30.6, 297, 0), (30.6, 302, 0), (30.6, 304, 1.6), (30.4, 311, 1.8), (30, 315, .9), (28.4, 318, .2), (25, 319.6, 0), (18, 320, 0)], 12, MINT, 6, caps=True)

    p.stand((-4.6, 0, 0), turned(z=-29.3))
    grip = curve([(76, 0, 247), (87, 0, 245.4), (96, 0, 235), (97.2, 0, 217), (91.6, 0, 184), (85, 0, 150), (79, 0, 122), (73, 0, 107.4), (64, 0, 101), (50.5, 0, 100.4)], 4)
    p.tube(grip, [14, 12, 10.4, 9.4] + [9] * (len(grip) - 8) + [9.4, 10.4, 12, 14], DARK, 14, .7, ref=(0, 1, 0))


@draw('kitchen/coffee maker')
def coffee_maker(p: Prop):
    """One soft C of plastic: tank, hood and foot, with a lid for the water, a filter drawer with a pull, a warming plate and a
    rocker switch in a panel. Its glass pot has a steel band with a pouring lip."""
    p.moving = ''
    p.stand((4.5, 0, 0))

    def plan(wide, front, start, n=30):
        """The outline from above: a round front, straight sides from y=start on, and soft back corners."""
        bow = [(copysign(abs(cos(a)) ** .9, cos(a)) * wide, start + (front - start) * abs(sin(a)) ** .9) for a in (pi + pi * i / n for i in range(n + 1))]
        return bow + arc((wide - 8, 99.3), 8, 0, 90, 4) + arc((8 - wide, 99.3), 8, 90, 180, 4)

    def side(q):
        q.slab((0, 0, 0), soft([(-130, 3), (-130, 17.4), (69.7, 17.4), (69.7, 238), (-24.5, 238), (-24.5, 248.6), (-130, 248.6), (-130, 258), (130, 258), (130, 3)],
                               [0, 0, 10, 16, 3.5, 4.5, 0, 0, 0, 0], 5), 240, 0, MINT, EAST)

    def top(q):
        q.loft([[(x, y, z) for x, y in plan(w, front, start)] for z, w, front, start in (
            (-9, 91.2, -97, -12), (96, 91.2, -97, -12), (110, 90.6, -96, -13), (124, 89.2, -95, -14), (270, 71.8, -77, -26))], MINT)
    p.cut(side, top, 4, 'INTERSECT')
    for x, y in ((-66, 88), (66, 88), (-58, -58), (58, -58)):
        p.turn((x, y, 0), [(0, 0), (8, 0), (9, 1), (9, 4)], DARK, n=14)
    p.slab((0, 41, 258.4), oblong(118, 106, 14), 5, 1.8, MINT)                    # the water lid, its hinge and its grip
    for x in (-34, 34):
        p.tube([(x - 9, 95.5, 258.6), (x + 9, 95.5, 258.6)], 3, MINT, 10)
    for y in (-2, 4, 10):
        p.box((0, y, 261), (44, 2.6, 1.6), .7, MINT)

    drawer = plan(70.6, -75.4, -26)[:31]
    p.slab((0, 0, 243.4), [(70.6, -18), (-70.6, -18), *drawer], 12, 2, DARK)
    # The coffee drips out of the middle of the underside.
    p.turn((0, -11.5, 0), [(0, 197), (3, 196), (3.2, 187), (4.6, 185.6), (18, 185.6), (22, 186.6), (24, 189)], DARK, n=22)
    p.box((0, -11.5, 192), (16, 16, 3), 0, DARK)                                    # the hole ends here, right over the first drop of coffee_maker.gd
    p.stand((4.5, -11.5, 0))
    p.turn((0, 0, 0), soft([(24, 189), (28.4, 206), (33, 208.4), (47, 221), (54.6, 233), (56, 239)], [0, 2, 2, 12, 8, 0], 2), DARK, n=46)
    p.turn((0, 0, 0), [(76.6, 16.6), (76.6, 19), (75.4, 20.2), (71.8, 20.2), (70.4, 19), (69.6, 17.7), (1, 17.7), (0, 17.7)], DARK, n=54)
    p.stand((4.5, 0, 0))
    p.stack((0, 0, 0), [(194.5, 13, 5, 2.4, 0, -86.4), (206, 17, 6, 3, 0, -86.8), (232, 21, 7, 3, 0, -84.8), (243, 25, 9, 3, 0, -82), (248.4, 28, 16, 3, 0, -77)], DARK, 1.1)

    p.slab((-91.2, 87.5, 43), oblong(21, 52, 4, 4), 3, .8, '#B1D9D2', WEST)
    p.slab((-92.4, 88, 47), oblong(14.6, 35, 3, 3), 3.4, .7, DARK, WEST, holes=[oblong(11.4, 31.6, 1.6, 2)])
    p.turn((-91, 87.4, 88.6), [(8.4, 0), (8.4, 1.4), (7.6, 2.2), (6.6, 2.2), (6, 1.2)], DARK, WEST, n=24)
    p.ball((-91.6, 87.4, 88.6), (3, 6.2, 6.2), '#000000', 14)
    p.moving = 'moving coffee switch'
    p.slab((0, 88, 0), soft([(-90, 32.4), (-99.4, 32.4), (-99.8, 35), (-95.4, 47), (-92.8, 61.6), (-90, 61.6)], [0, 1.6, 2, 9, 1.4, 0], 3), 10, .7, '#C50723', FRONT)

    p.moving = 'coffee pot'
    p.stand((4.5, -11.5, 0))
    # Glass: a foot, a round belly, and a neck with a rolled rim under the band. Skins inside make the ends look thick.
    p.turn((0, 0, 0), [(0, 19), (46, 18.6), (51, 17.4), (59, 17.4), (62, 18.6), (62.8, 21), (62.6, 23), (64.4, 25.4), (67.4, 30), (69.8, 38), (71.1, 52), (70.8, 71), (69.2, 90), (65.8, 107.4),
                       (62.2, 119), (61, 125), (61.6, 128), (63.6, 129.6), (64.2, 131.4), (63.6, 133.4), (61.6, 135)], GLASS, n=52)
    p.turn((0, 0, 0), [(0, 21.2), (52, 21.2), (59.4, 23.4), (64.4, 28.6), (67.6, 37)], GLASS, n=52)
    p.turn((0, 0, 0), [(59.6, 116), (58, 124), (59.4, 134)], GLASS, n=52)

    def band(r, z, lip=0.0):
        """A ring of the steel band. It pours towards the tank, away from the handle."""
        return [(cos(a) * k, sin(a) * k, z) for a in (tau * i / 64 for i in range(64)) for k in [r + lip * max(0, sin(a)) ** 24]]
    p.loft([band(*b) for b in ((61.4, 134.4, 0), (64.2, 134.4, 0), (65.2, 135.6, 0), (65.2, 138.4, 0), (64.2, 139.8, 1), (64.2, 145, 2.6), (63.4, 148.6, 5), (62, 152, 8), (61.6, 154.2, 9.4),
                               (60.6, 155, 9.4), (59.6, 154.2, 9), (58.8, 149, 5), (58.4, 141, 0))], '#8A9197', closed=True)
    p.turn((0, 0, 0), soft([(0, 146), (58.6, 146), (58.6, 153.6), (54, 156), (30, 157.6), (10, 158)], [0, 0, 1.4, 4, 6, 0], 2), MINT, n=46)
    p.turn((0, 0, 0), soft([(9, 156), (10, 160), (16, 161.4), (17.8, 164.4), (14, 167.6), (1, 168.8), (0, 168.8)], [0, 2, 2, 2, 5, 0, 0], 2), '#8A9197', n=24)
    grip = curve([(0, -58, 145), (0, -70, 146.6), (0, -81, 145.4), (0, -87.4, 136), (0, -89, 118), (0, -88, 97), (0, -84.6, 79), (0, -79.6, 65)], 3)
    p.tube(grip, [10, 10.6, 11.2] + [11.6] * (len(grip) - 7) + [11, 10.2, 9.2, 8], '#8A9197', 14, .56, ref=(1, 0, 0))
    grip = curve([(0, -74, 151.6), (0, -84, 149.4), (0, -91.6, 138), (0, -93.4, 118), (0, -92.2, 96), (0, -88.6, 77), (0, -84, 65.6)], 3)
    p.tube(grip, [6.4, 7.6] + [8.4] * (len(grip) - 5) + [7.8, 7, 6], MINT, 12, .5, ref=(1, 0, 0))


@draw('kitchen/paper towel')
def paper_towel(p: Prop):
    """Two round arms on a folded bar, and a wound roll on a cardboard core with its last sheet hanging behind."""
    PURPLE, PAPER, CARD = '#6D3FA2', '#FFFFFF', ('#B08A5E', 'cardboard')
    p.moving = ''
    arm = soft([(49.8, 215.8), *arc((0, 134.8), 49.8, 0, -180, 28), (-49.8, 215.8)], [4] + [0] * 29 + [4], closed=True)
    for s in (-1, 1):
        p.slab((s * 145, 0, 0), arm, 10, 4.2, PURPLE, EAST, steps=3)
        p.turn((s * 149, 0, 125.6), soft([(24, 0), (24, 2.2), (21, 3.2), (17, 2.4), (13, 2.4), (10, 3.6), (1, 4.2), (0, 4.2)], [0, 1, 2, 2, 2, 4, 0, 0], 1), PURPLE, turned(y=90 * s), n=32)
        p.slab((0, s * 48.6, 206.6), oblong(244, 7.4, 3.7), 3.4, 1.4, PURPLE, FRONT)         # a rib stiffens the bar
    p.slab((0, 0, 0), soft([(-48.9, 215), (-48.9, 197.4), (48.9, 197.4), (48.9, 215)], [0, 8, 8, 0], 5), 282, 0, PURPLE, EAST)

    line = curve([(39.6, 41), (44, 61), (52, 84), (57.4, 112)], 2)
    p.sheet([[(x, y + (1.4 * sin(x / 31) + .8 * sin(x / 13 + 1)) * (1 - i / 6), z + (1.3 * (-1) ** k if i == 0 else 0))
              for k, x in enumerate(-137.8 + 275.6 * j / 60 for j in range(61))] for i, (y, z) in enumerate(line)], PAPER, 1.2)

    p.moving = 'moving paper roll'

    # Two pressed lines run around each end. Two torn lines run along it, and they show how the roll turns.
    round_ = sorted([(tau * i / 64, 0) for i in range(64)] + [(k * pi + .4 + s * .02, deep) for k in (0, 1) for s, deep in ((-1, 0), (0, 1.3), (1, 0))])
    lines = [(-136, 0)] + [(x + s * 1.3, (1 - abs(s)) * .9) for x in (-122, -115, 115, 122) for s in (-1, 0, 1)] + [(136, 0)]
    p.loft([[(x, cos(a) * r, 125.6 + sin(a) * r) for a, torn in round_ for r in [58.2 - max(torn, pressed)]] for x, pressed in lines], PAPER, False)
    for s in (-1, 1):                       # its layers, and the cardboard core
        p.turn((0, 0, 125.6), [(58.2, 136), (57, 137.4), (47, 136.6), (46, 137.2), (35, 136.4), (34, 137), (22.4, 136), (22, 137.6), (19, 137.6), (19, 60), (1, 60), (0, 60)],
               [PAPER] * 6 + [CARD] * 5, turned(y=90 * s), n=64)


@draw('kitchen/dish rack')
def dish_rack(p: Prop):
    """A drainer with open arches that stands in its own drip tray. The tray has a lip towards the sink. Inside are hoops that
    keep the plates apart, and a cup with cutlery."""
    RED, CHINA = '#E4395B', '#DBDCDD'
    p.moving = ''
    p.stand((4.7, 0, 0))

    def wall(q):
        q.loft([[(x, y, z) for x, y in oblong(362 + 2 * d, 266 + 2.4 * d, 28 + .5 * d, 6)] for d, z in soft(
            [(0, 1), (16, 68), (24.4, 74), (24.4, 87.5), (20.4, 87.5), (20.4, 77), (12.6, 70.6), (-3.4, 1)], [0, 5, 4, 1.9, 1.9, 4, 5, 0], 2)], RED, closed=True)

    def arches(q):
        gate = [(-25, -6), (25, -6), *arc((0, 33), 25, 0, 180, 10)]
        for s in (-1, 1):
            for k in range(-2, 3):
                q.slab((k * 70, s * 142, 0), gate, 50, 0, RED, FRONT)
            for k in range(-1, 2):
                q.slab((s * 190, k * 76, 0), gate, 50, 0, RED, EAST)
    p.cut(wall, arches, 1)

    def tray(grow, z):
        """A ring of the tray. In the middle of its east side the edge dips and reaches out: the drip lip."""
        ring = oblong(395.6 + 2 * grow, 304 + 2 * grow, 24 + grow, 8) + [(197.8 + grow, y) for y in range(-121, 122, 11)]
        lip = lambda x, y: (.5 + .5 * cos(pi * min(1, abs(y) / 44))) if x > 197.7 + grow else 0
        return [(x + lip(x, y) * max(0, grow + 5) * 1.5 - 2, y, z - lip(x, y) * max(0, z - 2.6) * .8) for x, y in ring]
    p.loft([tray(*t) for t in ((-5, 0), (.6, .3), (2.8, 2.2), (3.4, 10.6), (2.4, 12.2), (1, 12.4), (0, 11.4), (-1.4, 4.8), (-3.6, 2.6), (-8, 2))], RED)

    p.stand()
    for k in range(7):                      # the hoops lean as the plates do
        x = -156.7 + 23.3 * k
        p.tube([(x - .383 * up, y, 1 + .924 * up) for y, up in soft([(-44, 0), (-44, 46), (74, 46), (74, 0)], [0, 26, 26, 0], 5)], 2.6, RED, 7)

    p.stand((150, -96, 2))

    def cup(q):
        q.loft([[(x, y, z) for x, y in oblong(56 + 2 * d, 42 + 2 * d, 13 + d, 5)] for d, z in (
            (-2, 0), (0, 1.6), (3, 56), (4.4, 59), (4.4, 62), (3.2, 63.4), (1.8, 62), (.6, 57), (-2.4, 4))], RED)

    def slots(q):
        for x in (-17, 0, 17):
            q.slab((x, 0, 30), oblong(6.4, 40, 3.2, 2), 80, 0, RED, FRONT)
    p.cut(cup, slots, .6)
    # A spoon, a fork and a knife, no taller than the plates' middle.
    p.stand((160, -92, 7), turned(x=3, y=-13, z=14))
    p.tube([(0, 0, 0), (0, 0, 40), (0, 0, 64), (0, 0, 70)], [3.8, 3, 2.3, 2.8], CHROME, 8, .5)
    p.turn((0, 0, 84), [(0, -3.6), (1, -3.6), (6, -2.8), (10, -.6), (11.8, .8), (11, 1.3), (5, -1.4), (0, -2)], CHROME, FRONT, n=20, oval=(1, 1.4))
    p.stand((146, -98, 7), turned(x=-5, y=5, z=-20))
    p.tube([(0, 0, 0), (0, 0, 40), (0, 0, 62), (0, 0, 68)], [3.8, 3, 2.3, 3], CHROME, 8, .5)
    p.slab((0, 0, 75), soft([(-2, -9), (2, -9), (9, 0), (9, 8), (-9, 8), (-9, 0)], 3, 3, closed=True), 2, .6, CHROME, FRONT)
    for k in range(4):
        p.tube([(-7.5 + 5 * k, 0, 81), (-7.5 + 5 * k, -.6, 91), (-7.5 + 5 * k, .4, 99.4)], [1.4, 1.3, .8], CHROME, 6)
    p.stand((157, -104, 7), turned(x=7, y=17, z=8))
    p.tube([(0, 0, 0), (0, 0, 40), (0, 0, 76), (0, 0, 97)], [4, 4.4, 5, 3.6], ('#3B3D45', 'plastic'), 10, .55)

    # Plates and cup are drawn around their own middles, so they still fit the hand and their seats.
    for name, at, lean in (('plate front', (-178.2, 1.3, 90.9), 68.3), ('plate back', (-158.5, 31.3, 89.3), 66.8)):
        p.moving = name
        p.stand(at, turned(y=lean))
        p.turn((0, 0, 0), [(0, -10), (36, -10), (37.8, -12.6), (40.4, -12.6), (42, -9.6), (54, -7.6), (84.8, .2), (86.2, 1), (86.2, 2), (85, 2.5), (68, -.8), (62, -1.8), (58, -3.6),
                           (54, -5.6), (49, -6.6), (0, -6.8)], CHINA, n=48)
    p.moving = 'cup'
    p.stand((91, 61.2, 0))
    fluted(p, [(38 - 16.6 * (z - 2) / 91 + swell, z, deep) for z, swell, deep in (
        (2, -.8, 0), (4, .6, 0), (8, 0, 0), (13, 0, .8), (24, 0, 2), (60, 0, 1.8), (76, 0, 1), (86, 0, 0), (92, -.6, 0), (93, -2.4, 0), (92.8, -4.4, 0), (90.6, -6.2, 0))],
           9, GLASS, 5)
    p.turn((0, 0, 0), [(21.8, 86.6), (17, 88.6), (1, 88.8), (0, 88.8)], GLASS, n=16)       # its base has two skins
    p.turn((0, 0, 0), [(15.6, 90.8), (1, 90.4), (0, 90.4)], GLASS, n=16)


@draw('kitchen/plate rest')
def plate_rest(p: Prop):
    """A rubber pad with three soft ribs for the plates to stand between. Its tab reaches through an arch of the rack into the tray."""
    p.slab((13, 0, .3), oblong(59, 135.4, 8), 8.4, 2, 0)
    p.slab((-26, -10, .2), oblong(28, 38, 8), 5, 1.6, 0)
    for x in (-9, 14, 37):
        p.tube([(x, -60, 4), (x, 60, 4)], 3.4, 0, 10)


@draw('kitchen/sink and tap')
def sink(p: Prop):
    """Two bowls pressed from one sheet of steel: a rolled rim, soft corners, and floors that fall to a drain in a ring."""
    STEEL, UNDER = '#B6BBC2', '#313F59'
    rim = lambda g: [(x, y - 57.6) for x, y in oblong(800 + 2 * g, 400.4 + 2 * g, 18 + g, 8)]
    p.loft([[(x, y, z) for x, y in rim(g)] for g, z in ((-2, 81.6), (-.4, 82.4), (0, 84), (0, 87), (-.9, 89.4), (-3, 90.8), (-5.6, 90.8), (-8, 89.6), (-10, 88.7), (-13, 88.6))], STEEL, False)
    holes = []
    for x, wide in ((-185.15, 378.7), (203.25, 342.5)):
        def ring(g, z, drop=0.0):
            """An outline of the bowl, g wider all around. drop: how far it has become the circle of the drain."""
            circle = [q for k in range(4) for q in arc((0, 0), 46, 90 * k, 90 * k + 90, 12)]
            return [(x + a + (c - a) * drop, -67.75 + b + (d - b) * drop, z) for (a, b), (c, d) in zip(oblong(wide + 2 * g, 308.5 + 2 * g, 46 + g, 12), circle)]
        side = [(9, 88.6), (6.5, 88.6)] + arc((6, 82.6), 6, 90, 180, 5)[1:] + [(-1, 20), (-2, -40)] + arc((-28, -72), 26, 0, -84, 8)
        floor = [ring(side[-1][0], side[-1][1] - 6.6 * k ** .8, k) for k in (.12, .3, .5, .7, .86, 1)]
        p.loft([ring(g, z) for g, z in side] + floor, STEEL, False)
        holes.append([q[:2] for q in ring(9, 0)])
        p.slab((0, 0, -106.6), [q[:2] for q in ring(-30, 0)], 2, 0, UNDER)
        p.loft([ring(-30, -107.6), ring(-14, -104), ring(-3, -92), ring(.6, -72), ring(3, 40), ring(4, 87)], UNDER, False)
        # The game lays its strainer here: a disc of 38 mm, at -104.8.
        p.turn((x + .3, -68, 0), soft([(52, -105.6), (50, -103.4), (45, -102.4), (40, -103), (38.2, -105.4), (37.6, -112), (0, -112)], [0, 1.4, 3, 1.4, 1, 1, 0], 3), CHROME, n=48)
    p.slab((0, 0, 87.6), rim(-13), 2, 0, STEEL, holes=holes)


@draw('kitchen/paper towel mount')
def towel_mount(p: Prop):
    """The rail between the holder and the cupboard. It ends inside the holder's arms."""
    p.box((0, 0, 0), (293, 20, 21), 2.4, 0)


@draw('kitchen/paper towel spindle')
def towel_spindle(p: Prop):
    """The rod through the roll, with a collar at each arm."""
    p.turn((0, 0, 0), soft([(0, -144), (8, -144), (8, -138.6), (6.6, -138), (6.6, 138), (8, 138.6), (8, 144), (0, 144)], .5, 2), 0, X, n=20)


# ---------- the tap: every part swings or turns by itself, so each is drawn around its own middle ----------

def bend(a):
    """The first bend of the spout, from its middle. a: 0 where the pipe comes up, 90 where the arm goes on."""
    return 19 * cos(radians(a)), 19 * sin(radians(a))


JOINT = 63                                  # the pipe and the arm are two parts of the room. Here they meet, unseen


@draw('kitchen/moving spout')
def spout(p: Prop):
    """The pipe: a domed foot on the counter, a collar that turns, and the start of a round bend."""
    p.turn((0, 0, 0), soft([(15.6, -130), (15.6, -126), (13.4, -121), (12.8, -112), (14.6, -110.4), (14.6, -103), (12.8, -101.4), (11.4, -100.6), (11.4, -96)],
                           [0, 2, 3, 2, 1.4, 1.4, 1, 1, 0], 3), 0, n=32)
    p.tube([(0, 0, -100), (0, 0, 0)] + [(0, y - 19, z + 100) for y, z in map(bend, (0, 9, 18, 27, 36, 45, 54, JOINT - .1, JOINT))], 11.4, 0, 24, caps=False)


@draw('kitchen/moving spout arm')
def spout_arm(p: Prop):
    """The rest of the bend, the arm, and a tighter bend down to the end."""
    back = lambda a: (0, bend(a)[0] + 95, bend(a)[1] - 16.5)
    front = [(0, -86 - 16 * sin(a), -13.5 + 16 * cos(a)) for a in map(radians, (0, 11, 22, 33, 45, 56, 67, 78, 89.9, 90))]
    p.tube([back(a) for a in (JOINT, JOINT + .1, 69, 76, 83, 90)] + [(0, 60, 2.5), (0, 0, 2.5), (0, -60, 2.5)] + front, [11.4] * 6 + [11.3, 11, 10.7] + [10.6] * 10, 0, 24, caps=False)
    p.tube([back(46), back(54), back(JOINT + 6)], 9, 0, 16)      # a sleeve inside the pipe


@draw('kitchen/moving spout nozzle')
def spout_nozzle(p: Prop):
    """The end of the spout, with a ribbed ring around the sieve. The water leaves at its lower end."""
    p.turn((0, 0, 0), soft([(0, -23), (8, -23), (8.6, -26), (11, -26), (11.8, -24.6)], [0, 0, .8, .8, 0], 3), 0, n=32)
    fluted(p, [(11.8, -24.6, 0), (12, -23.4, .6), (12, -14, .6), (11.8, -12.6, 0)], 16, 0, 4)
    p.turn((0, 0, 0), soft([(11.8, -12.6), (10.6, -11.6), (10.6, 16), (8, 18), (8, 25), (0, 25)], [0, .6, 1, 0, 0, 0], 2), 0, n=32)


@draw('kitchen/hot handle stem', 'kitchen/cold handle stem')
def tap_stem(p: Prop):
    """A domed plate on the counter and the neck of the valve."""
    p.turn((0, 0, 0), soft([(16.6, -20), (16.6, -17), (13.4, -11.6), (10.8, -8), (10.2, 4), (12.6, 8), (12.6, 20), (1, 20), (0, 20)], [0, 1.6, 4, 5, 3, 2, 1, 0, 0], 3), 0, n=32)


@draw('kitchen/moving tap hot', 'kitchen/moving tap cold')
def tap_hub(p: Prop):
    """The chrome head of a tap. A drop of enamel in the colour of its water points where the old mark did."""
    p.turn((0, 0, 0), soft([(0, -14.4), (13, -14.4), (17, -11), (18.2, -6), (18.2, 5), (16.4, 11.6), (1, 12.4), (0, 12.4)], [0, 2, 4, 4, 5, 4, 0, 0], 3), 0, n=36)
    p.slab((0, 0, 12.8), soft([(0, 15.6), *arc((0, -2), 8.8, 150, 390, 18)], [2] + [0] * 19, closed=True), 2.6, .9, ('old', 1), steps=2)


def lever(p, out):
    """A smooth enamelled club that is thin at the neck and fills the hand at its end. out: which way it points."""
    p.turn((0, 0, 0), curve([(0, -40), (6.4, -39.6), (6.4, -32), (6.2, -22), (7, -6), (8.6, 12), (9.4, 26), (8, 35.6), (4.6, 39.6), (.6, 40.4), (0, 40.4)], 3), 0, turned(y=90 * out), n=24)


@draw('kitchen/moving hot lever')
def hot_lever(p: Prop):
    """The red club points west."""
    lever(p, -1)


@draw('kitchen/moving cold lever')
def cold_lever(p: Prop):
    """The blue club points east."""
    lever(p, 1)
