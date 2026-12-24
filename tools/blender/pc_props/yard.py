"""Bins of the garage and the yard, and the washing line."""
from math import cos, sin, tau

from . import draw
from .kit import Prop, arc, curve, oblong

ZINC, DARK = '#9DA6AE', '#7D868E'


@draw('trash_can')
def trash_can(p: Prop):
    """A galvanised can: ribs pressed into one sheet, a rolled rim, a raised foot and two wire handles on plates."""
    n, ribs, tall = 160, 20, 560
    wall = lambda z: 157 + 46 * (z / tall)                         # the plain sheet widens to the rim

    def ring(z, deep, inside=0):
        return [(cos(a) * r, sin(a) * r, z) for a in (tau * i / n for i in range(n))
                for r in [wall(z) - inside + deep * (.5 + .5 * cos(a * ribs)) ** 2]]
    # Each rib starts and ends in a soft run-out, as a press leaves it.
    heights = [(0, 0), (4, 0), (40, 0), (52, .1), (62, .5), (74, .9), (90, 1), (250, 1), (410, 1), (430, .9), (444, .5), (456, .1), (470, 0), (556, 0)]
    p.loft([ring(z, 6 * k) for z, k in heights], ZINC, caps=False)
    p.loft([ring(z, 6 * k, 1.6) for z, k in reversed(heights[1:])], DARK, caps=False)
    p.turn((0, 0, 0), [(0, 12), (149, 12), (157, 3), (156, 12), (150, 15), (0, 15)], DARK, n=80)      # the floor, set in above the foot
    p.turn((0, 0, 0), [(wall(0) + r, z) for r, z in arc((-.5, 5), 5, -90, 180, 14)], ZINC, n=96)
    p.turn((0, 0, 0), [(wall(tall) + r, z) for r, z in arc((-2.6, tall - 6), 6, -180, 180, 20)], ZINC, n=128)
    p.turn((0, 0, 0), [(wall(500) - .4, 494), (wall(500) + 2.2, 496), (wall(500) + 2.6, 500), (wall(500) + 2.2, 504), (wall(500) - .4, 506)], ZINC, n=96)
    for side in (-1, 1):
        x = side * (wall(436) + 1)
        p.box((x + side * 2.5, 0, 452), (4, 56, 42), 1.5, ZINC)
        for y in (-23, 23):
            p.ball((x + side * 4.6, y, 463), (2.4, 4, 4), DARK, 16)
            p.ball((x + side * 4.6, y, 441), (2.4, 4, 4), DARK, 16)
        out = side * (p.hi.x - 4)
        p.tube(curve([(x + side * 3, -31, 452), (x + side * 8, -31, 452), (out - side * 3, -29, 446), (out, -22, 440), (out, 0, 438),
                      (out, 22, 440), (out - side * 3, 29, 446), (x + side * 8, 31, 452), (x + side * 3, 31, 452)], 6), 4, DARK)
        for y in (-30, 30):
            p.tube([(x + side * 3, y - 6, 452), (x + side * 3, y + 6, 452)], 7, ZINC)


@draw('back-yard/clothesline wire 1', 'back-yard/clothesline wire 2', 'back-yard/clothesline wire 3')
def washing_line(p: Prop):
    """A cord that hangs in a curve, tied round the square bar at both ends: two turns, a knot and a short tail."""
    r, top, sag, end = 9, 32, 58, p.size.y / 2                     # the bars begin where the old wire ends, 60 mm square
    bar = 40 if p.pieces[0].ob.name.endswith('2') else 30  # the middle one goes round the post too
    p.tube([(0, y, top - sag * (1 - (y / end) ** 2)) for y in (end * k / 12 for k in range(-12, 13))], r, 0, n=9)
    for side in (-1, 1):
        middle, half = side * (end + 30), bar + r - 1
        turn = [(middle + y, 10 + z) for y, z in oblong(2 * half, 2 * half, 14, 2)]
        for x in (-9.5, 9.5):
            p.tube([(x, y, z) for y, z in turn], r, 0, n=9, closed=True)
        near = middle - side * (half + 6)
        p.ball((0, near, top - 2), (17, 14, 16), 0, n=12)
        p.tube(curve([(4, near, top - 6), (13, near - side * 9, 8), (11, near - side * 5, -38)], 4), r - 1, 0, n=8)
