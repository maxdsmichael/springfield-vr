"""Lamps on a ceiling: glass bowls, wooden pendants, two bare bulbs, and the treehouse lantern with its hook.

Drawings only. behaviours/lamp.gd and behaviours/lantern.gd light them, and they light the old paint of a glass. So the brass
around a glass is a new colour, and stays metal when the lamp is on.
"""
from math import cos, radians, sin, tau

from mathutils import Vector

from . import draw
from .kit import Piece, Prop, X, arc, curve, oblong, soft, turned

BRASS = ('#C9A43A', 'brass')
STEEL = ('#C3CAD1', 'steel')
DARK = ('#2B2A30', 'iron')
MIDDLE = Vector()
DOWN = turned(x=180)


def take_in(p, *names):
    """The room makes the socket of a bare bulb from plain rods, as parts of their own. This takes them in as moving parts."""
    first = p.pieces[0]
    p.pieces += [Piece(o, o.matrix_local.inverted() @ first.frame) for o in first.ob.children if o.name in names]


def fluted(p, at, profile, lobes, paint, turn=None, caps=True):
    """Round ribs with a fine groove between them: a knob for the fingers, or pressed glass. profile: (radius, height, how
    deep the grooves are there), from the bottom up."""
    turn, n = turn or turned(), lobes * 4
    rings = [[Vector((cos(a), sin(a), 0)) * (r - deep * (1 - abs(sin(a * lobes / 2)))) + Vector((0, 0, z)) for a in (tau * k / n for k in range(n))]
             for r, z, deep in profile]
    p.loft([[at + turn @ q for q in ring] for ring in rings], paint, caps)


def thumb(p, at, a):
    """A brass thumb screw that points outwards at the angle a, and holds a glass."""
    out = turned(y=90, z=a)
    p.turn(at, [(3, -3), (3, 5)], BRASS, out, 10)
    fluted(p, at, [(4.4, 4.4, 0), (6.8, 5.4, .8), (7.4, 7.2, 1.3), (7.4, 11, 1.3), (6.4, 13, .8), (3.4, 14, 0)], 8, BRASS, out)


def ring(out, into, low, tall):
    """The section of a spun brass ring around a glass. From below: a thin bead, a groove and a fat bead. Above them a cove
    and one more thin bead."""
    fat, thin, top = tall * .25, tall * .12, low + tall
    return [(into, low + thin * 3), *arc((into + thin * 1.2, low + thin * 1.5), thin, 180, 340, 5), ((into + out - fat * .75) / 2, low + thin * 2),
            *arc((out - fat, low + fat), fat, -140, 60, 8), (out - fat * 1.3, low + fat * 2.25), (out - fat * 1.6, top - thin * 2.5),
            *arc((out - fat * 1.75, top - thin), thin, -50, 110, 4)]


# ---------- glass bowls ----------

@draw('ceiling_dome')
def ceiling_dome(p: Prop):
    """A bowl of pressed opal glass in a spun ring. A knob holds it by its middle, and a second glass reaches up to a collar
    on the ceiling."""
    glass = '#F4EFE2'
    p.moving = 'shade'                      # one school lamp has its glass as a part of its own
    p.turn(MIDDLE, [(0, 28.6), (37, 28.6), (41.6, 29.6), (44.6, 32.2), (46.4, 36), (0, 37)], glass)
    bowl = [(184 * sin(radians(a)) ** .89, 126 - 93 * max(0, cos(radians(a))) ** .89, deep)
            for a, deep in ((10, 0), (18, .6), (25, 1.6), (33, 2.6), (42, 3.4), (51, 3.8), (60, 3.8), (69, 3), (77, 1.8), (84, .6), (90, 0))]
    fluted(p, MIDDLE, bowl, 24, glass, caps=False)
    p.turn(MIDDLE, [(184, 134), *curve([(184, 142), (182.6, 154), (176, 168), (164, 180), (154, 187)], 2)], glass)
    p.turn(MIDDLE, [(0, 187), (152, 187), (157, 185), (161.4, 186.2), (163.4, 189.4), (162, 192.8), (160, 194.6), (160, 198), (0, 198)], BRASS)
    p.turn(MIDDLE, [(6, 19), (7, 22), (9.6, 23.8), (15.6, 24.6), (18, 26.4), (17, 28.6), (12, 30)], BRASS)
    fluted(p, MIDDLE, [(5, 7, 0), (10, 7.8, .2), (13.4, 10, .9), (14.8, 13.4, 1.6), (14.6, 16.6, 1.6), (12, 19.8, .8), (7, 21.4, 0)], 12, BRASS)
    p.moving = ''
    p.turn(MIDDLE, [*ring(200, 183, 122, 22), (183, 143)], BRASS)


@draw('lamp_rim')
def lamp_rim(p: Prop):
    """The same ring flat on the ceiling, for a whole globe. A pan closes it at the back."""
    p.turn(MIDDLE, [(0, -4), (174, -4), (182, -6), (187, -10), *ring(210, 189, -22, 22), (0, 0)], '#C9A43A')


@draw('pendant_row')
def pendant_row(p: Prop):
    """Four opal globes. Each hangs from a turned wooden rose by a wooden rod, and three thumb screws hold it in a wooden cup."""
    wood, glass = '#A66E3E', '#FFF6DC'
    rose = [(6, -47), (13, -47), (16.4, -45.6), (17.4, -42.6), (16, -39.6), *curve([(17.4, -37.6), (26, -31.6), (42, -26.6), (58, -22.6), (65, -19)], 2),
            (66.4, -16.8), (70.6, -16), (74, -13.6), (75, -9.6), (75, -3.4), (73.4, -.8), (70, 0), (0, 0)]
    cup = [(52, -744), (56, -750.6), *arc((60, -747.6), 4, -110, 65, 4), (61, -742.6), (62, -740.6), *curve([(62.4, -736), (60.4, -727), (54, -719), (42, -712.6), (30, -708.4)], 2),
           (24, -705.4), (22.6, -702), (19.6, -699.4), (15, -698.4), (6, -698)]
    collar = [(6, -6.2), (10.6, -6.2), (12.4, -4.6), (12.4, 4.6), (10.6, 6.2), (6, 6.2)]
    for k in range(4):
        at = Vector((0, 2900 * (k - 1.5), 0))
        p.moving = ''
        p.turn(at, rose, wood)
        p.turn(at, [(9, -712), (9, -46)], wood)
        p.turn(at, cup, wood)
        for z in (-53, -692):
            p.turn(at + Vector((0, 0, z)), collar, BRASS)
        for a in (90, 210, 330):
            thumb(p, at + turned(z=a) @ Vector((60, 0, -734)), a)
        p.moving = f'shade {k + 1}'
        p.turn(at + Vector((0, 0, -925)), [(0, -185), *[(185 * cos(radians(a)), 185 * sin(radians(a))) for a in range(-83, 73, 7)], (52, 177)], glass)


# ---------- bare bulbs ----------

@draw('garage/ceiling bulb')
def garage_bulb(p: Prop):
    """A porcelain holder on the cover of a square box. The chain leaves it through a lug, and the bulb sits in a brass thread."""
    take_in(p, 'lamp socket porcelain', 'lamp socket brass')
    p.moving = ''
    p.stack(MIDDLE, [(0, 96, 96, 13), (4, 100, 100, 15), (15, 100, 100, 15)], '', 2)
    for x in (-38, 38):
        for y in (-38, 38):
            p.screw((x, y, 0), 4.4, STEEL, DOWN)

    p.moving = 'porcelain'
    p.turn(MIDDLE, [(14, -34), (15.2, -38.6), (17.4, -40), (20.6, -40), (23.4, -38.6), (24.4, -35.6), *curve([(24.8, -30), (27, -23.4), (33, -18.6), (40, -16)], 3),
                    (43.6, -13.6), (45, -10), (45, -3), (43.6, -.6), (41, 0), (0, 0)], '')
    lug = ((8, 34, 26), (20, 27, 26), (31, 21, 25.6), (39, 18.4, 24), (43.4, 15.6, 20.4), (46, 11, 14.6), (47, 5, 7))      # it hides the arm of the chain
    p.loft([[(x, y, z - 26.4) for y, z in oblong(wide, high, wide * .46, 4)] for x, wide, high in lug], '')

    p.moving = 'brass'
    rows = []
    for i in range(28):
        z, deep = -72.6 + 1.3 * i, .8 * min(1, i / 4)
        rows.append([((16 + deep * cos(tau * z / 6.5 - a)) * cos(a), (16 + deep * cos(tau * z / 6.5 - a)) * sin(a), z) for a in (tau * k / 28 for k in range(28))])
    p.loft(rows, '', caps=False)
    p.turn(MIDDLE, [(0, -60), (14.8, -60), (14.8, -73.6), (15.4, -75), (16.8, -75), (17.4, -73.8), (16, -72.2)], '', n=28)


@draw('basement/ceiling light')
def basement_bulb(p: Prop):
    """An enamelled ceiling cup, a brass nut, and a black socket with a ribbed grip. The arm of the chain leaves through a bush."""
    take_in(p, 'lamp socket')
    p.moving = ''
    p.turn(MIDDLE, [(0, 6.4), (13, 6.4), (16.6, 7.4), *curve([(20, 10.4), (26, 16.6), (37, 22.6), (47, 27)], 3), (50.6, 29.6), (51.4, 31.4), (54, 32),
                    (55, 34), (55, 38), (53.8, 40), (0, 40)], '')
    nut = lambda r, ease: soft([(r * cos(a), r * sin(a)) for a in (tau * k / 6 for k in range(6))], ease, 3, True)
    p.loft([[(x, y, z) for x, y in nut(r, ease)] for z, r, ease in ((-1, 8, 3.4), (-.6, 8.7, 2.6), (.6, 9.6, 1.2), (5.4, 9.6, 1.2), (6.6, 8.7, 2.6), (7, 8, 3.4))],
           ('#D9B44A', 'brass'))                            # as the ring that the game puts around the bulb
    for a in (90, 270):
        p.screw(turned(z=a) @ Vector((39, 0, 23.4)), 3.6, STEEL, turned(y=156, z=a))

    p.moving = 'socket'
    p.turn(MIDDLE, [(21, -28), (22.8, -25), (22.8, -22.6), (24.2, -21), *curve([(24.2, -18), (22.6, -9.6), (18, -3.4), (12, -.6)], 3), (0, 0)], '')
    fluted(p, MIDDLE, [(23.6, -66.6, 0), (24.8, -65, .4), (25, -62, 1.7), (25, -31, 1.7), (24.8, -27.6, .4), (23.6, -26, 0)], 16, '')
    p.turn(MIDDLE, [(0, -58), (14.6, -58), (14.6, -76.6), (16, -79.4), (18.4, -80), (22.4, -80), (24.4, -78.6), (25, -76), (25, -71), (24, -68.6), (22, -66)], '')
    p.turn((22, 0, -61), [(6.8, 0), (6.8, 4.6), (5.8, 6.4), (3, 7), (0, 7)], '', X, 16)


# ---------- the treehouse ----------

@draw('lantern_hanger')
def lantern_hanger(p: Prop):
    """A brass rose with three screws, a forged bar with a twist in it, and a spring clip for the handle of the lantern."""
    iron, brass = '#343043', '#FFB43C'
    p.turn(MIDDLE, [(5, 280), (12.4, 280), (14.6, 282), (14.6, 285), (12.8, 287.4), *curve([(12.8, 290), (17, 297), (26, 302), (35, 304.6)], 3),
                    (37, 306.4), (37.8, 308.6), (40, 309), (49.6, 309), (53.2, 310.2), (55, 313.2), (55, 318.4), (53.8, 321), (51, 322), (0, 322)], brass)
    for a in (90, 210, 330):
        p.screw((45 * cos(radians(a)), 45 * sin(radians(a)), 309), 3.8, STEEL, DOWN)

    square, bar = [Vector(q) for q in oblong(15, 15, 2.6, 3)], []
    for z, k, a in [(36, 0, 0), (88, 0, 0), (96, 1, 0), *[(100 + 6 * i, 1, 450 * i / 20) for i in range(21)], (224, 1, 450), (232, 0, 450), (284, 0, 450)]:
        bar.append([(*(turned(z=a) @ (q.normalized() * 8.4).lerp(q, k).to_3d()).xy, z) for q in square])
    p.loft(bar, iron)
    p.turn(MIDDLE, [(0, 14.4), (13, 14.4), *arc((13.8, 18.6), 4.2, -70, 62, 5), (15, 23.6), (15, 24.8), *curve([(16.4, 26), (17.4, 29), (16.4, 34), (13.4, 38.4), (11.4, 41)], 2),
                    (11, 43), (9, 44), (5, 44)], brass)

    # The clip goes round the handle, which is 14 mm thick with its middle at z 5, and springs open below it.
    line = [Vector(q) for q in [*arc((0, 5), 9.1, 90, -25, 9), (7.7, -.2), (8.1, -1.5), (9.4, -2.1), (11, -1.6)]]
    side = [(b - a).normalized().orthogonal() * -1.2 for a, b in zip([line[0] - Vector((1, 0)), *line], [*line[1:], line[-1] + line[-1] - line[-2]])]
    outer, inner = [q - s for q, s in zip(line, side)], [q + s for q, s in zip(line, side)]
    mirror = lambda some: [Vector((-q.x, q.y)) for q in some]
    p.slab(MIDDLE, [tuple(q) for q in [*outer, *inner[::-1], *mirror(inner[1:]), *mirror(outer[:0:-1])]], 13, .7, iron, turned(x=90, z=90))


@draw('camp_lantern')
def camp_lantern(p: Prop):
    """Red enamel over a pressed tank, a burner whose claws hold the globe, four stays with a wire hoop, a hood and a hat with a
    vent between them, and a bail with a wooden grip. lantern.gd lights the globe, and with it what shows in the vent."""
    iron, red, brass, globe = '#343043', '#DE3829', '#FFB43C', '#FFDE79'
    p.turn(MIDDLE, [(0, 4.6), (74, 4.6), (81.6, .3), (86.8, .4), (90, 2.8), (91, 6.6), (89.8, 10.4), (88, 12), (84, 13)], iron)
    p.turn(MIDDLE, [(82, 11.4), *arc((86, 16.4), 2.7, -70, 70, 4), *curve([(86.6, 22), (85, 33.6), (80, 43.4), (71, 51), (60, 55.4)], 2), (52, 56)], red, n=48)
    p.turn(MIDDLE, [(54, 55.2), *arc((62.6, 58.6), 3.2, -80, 70, 4), (62.4, 62.6), (62.4, 66.6), *arc((62.6, 70), 3.2, -60, 100, 5), (50, 73.4)], brass, n=40)
    for a in range(0, 360, 18):              # the air holes of the burner
        p.turn(turned(z=a) @ Vector((62.6, 0, 64.6)), [(0, -.5), (2, 0), (0, .3)], DARK, turned(y=90, z=a), 10)
    p.turn(MIDDLE, curve([(50, 71), (60, 76.6), (67, 91), (67.6, 114), (62, 148), (55.6, 188), (57, 212)], 2), globe, n=36)
    for k in range(8):                       # the claws that hold the globe
        p.sheet([[turned(z=22.5 + 45 * k) @ Vector((r, y * w, z)) for y in (-1, 0, 1)] for r, z, w in ((63.4, 71, 6.6), (66, 80, 6), (68.6, 88, 4.9), (70, 91.4, 3.6), (70.8, 93.2, 1.6))], brass, 2)

    for a in (45, 135, 225, 315):
        out = turned(z=a)
        at = lambda r, z: out @ Vector((r, 0, z))
        p.tube(curve([at(73, 44), at(79.6, 66), at(80.5, 114), at(80, 166), at(74.6, 212)], 2), 4.3, iron, 10, caps=False)
        p.turn(at(74, 48), [(9.4, -3), (9.4, 1.6), (8, 3), (4, 3.6)], brass, turned(y=40, z=a), 16)
        p.turn(at(80.5, 107), [(4, 0), (6, .2), (6.8, 1.8), (6.8, 12.2), (6, 13.8), (4, 14)], brass, n=12)
        p.turn(at(74, 214.6), [(6.4, -3), (6.4, 1), (4.8, 3.6), (0, 4.6)], brass, turned(y=16, z=a), 12)
    p.tube([(80.5 * cos(tau * k / 36), 80.5 * sin(tau * k / 36), 114) for k in range(36)], 2.8, brass, 10, closed=True, ref=(0, 0, 1))

    p.turn(MIDDLE, [(46, 214), (74, 207.6), *arc((84.6, 210.8), 3.4, -95, 100, 5), *curve([(76, 216), (63, 222), (54, 231), (50, 240)], 2), (36, 241)], red)
    p.turn(MIDDLE, [(38, 240), (38, 257)], globe, n=32)
    for k in range(12):
        p.turn(turned(z=30 * k) @ Vector((42, 0, 239)), [(3, 0), (3, 18)], iron, n=10)
    p.turn(MIDDLE, [(34, 257), (47, 255.6), *arc((50.6, 258.6), 3.4, -100, 75, 5), *curve([(46, 263.4), (32, 269.4), (8, 273)], 2)], red)
    p.turn(MIDDLE, [(9.3, 270), *arc((0, 268), 11.4, 35, 90, 4)], brass, n=18)

    for s in (-1, 1):
        pin = turned(y=90 * s)
        p.turn((78 * s, 0, 215), [(0, 0), (11, 0), (12, 1.6), (12, 7), (11, 9.2), (5, 10)], brass, pin, 16)
        p.turn((78 * s, 0, 215), [(5, 10.6), (10, 10.6), (11.9, 11.6), (12.4, 13.4), (12.4, 20.6), (11.9, 22.4), (10, 23.4), (5, 23.4)], iron, pin, 16)
        p.turn((78 * s, 0, 215), [(8.6, 22), *arc((0, 19.6), 9.2, 22, 90, 4)], brass, pin, 14)
    arch = lambda a: Vector((95.4 * cos(radians(a)), 0, 283 + 90 * sin(radians(a))))
    p.tube([(95.4, 0, 222), (95.4, 0, 255), *[arch(a) for a in range(0, 181, 9)], (-95.4, 0, 255), (-95.4, 0, 222)], 5, iron, 10, ref=(0, 1, 0), caps=False)
    p.tube([arch(a) for a in range(50, 131, 8)], [6, 6.6, 6.9, 7, 7, 7, 7, 7, 6.9, 6.6, 6], ('#9A6236', 'oak'), 14, ref=(0, 1, 0))
    for a in (47, 129):
        p.tube([arch(a), arch(a + 4)], 6.8, brass, 12, ref=(0, 1, 0))

    wheel = turned(y=90, z=-45)
    knob = Vector((0, 0, 34))
    p.turn(knob, [(8.6, 74), (8.6, 87.4), (7, 89), (5, 89), (5, 92)], brass, wheel, 14)
    fluted(p, knob, [(9, 90, 0), (14, 90.8, 1.2), (15.2, 92.8, 2.2), (15.2, 97.4, 2.2), (14, 99.6, 1.2), (7, 101.6, 0)], 12, brass, wheel)
    lean = turned(x=-37)
    fluted(p, Vector((0, 74, 47)), [(12.4, 0, .8), (13, 2, 1.4), (13, 7.4, 1.4), (11.4, 9.6, .7), (8, 9.8, 0)], 12, brass, lean)
    p.turn((0, 74, 47), [(7, 9), (6.4, 11.4), (3.6, 12.8), (0, 13.2)], brass, lean, 14)
