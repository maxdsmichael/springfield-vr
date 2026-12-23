"""What is screwed to the walls: light switches, a dimmer, outlets, air vents, a smoke alarm and an exit sign."""
from math import asin, atan2, cos, degrees, pi, radians, sin, sqrt, tau

import bmesh
from mathutils import Matrix, Vector
from mathutils.geometry import delaunay_2d_cdt

from . import draw
from .kit import Piece, Prop, arc, oblong, soft, turned

SOUTH, EAST, NORTH, WEST = (turned(x=90, z=z) for z in (0, 90, 180, -90))      # a drawing that lies flat stands up and looks that way
DARK = ('#26242A', 'dull_plastic')         # what lies behind a hole


# ---------- what they are made of ----------

def on_wall(p, turn):
    """From here on everything is drawn flat: x to the viewer's right, y up and z towards him, from the middle of the old back."""
    lo, hi = p.stand(turn=turn)
    p.stand(turn @ Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z)), turn)


def rect(w, h, r, x=0, y=0, steps=5):
    """An outline with round corners. Like every outline here it is a function of how many millimetres wider it should be, and
    has the same number of points each time, so that a moulding can run along it."""
    return lambda out=0: [(x + a, y + b) for a, b in oblong(w + 2 * out, h + 2 * out, max(r + out, r * .36), steps)]


def ring(r, x=0, y=0, n=20):
    return lambda out=0: [(x + (r + out) * cos(tau * k / n), y + (r + out) * sin(tau * k / n)) for k in range(n)]


def grown(points):
    """The same for any other closed line, anticlockwise: each point moves away along the middle of its corner."""
    q, ways = [Vector(point) for point in points], []
    for i, here in enumerate(q):
        a, b = (here - q[i - 1]).normalized(), (q[(i + 1) % len(q)] - here).normalized()
        ways.append(Vector((a.y + b.y, -a.x - b.x)) / (1 + a.dot(b)))
    return lambda out=0: [tuple(here + way * out) for here, way in zip(q, ways)]


def field(p, line, z, paint, holes=(), way=1):
    """A flat sheet inside an outline, seen from the front, or with way=-1 from behind. The kit's slab() leaves a gap in some plates
    with several holes, such as both outlets, so this one asks another of Blender's triangle makers."""
    points, loops = [], []
    for loop in (line, *holes):
        loops.append(range(len(points), len(points) + len(loop)))
        points += [Vector(q) for q in loop]
    points, _, faces, _, _, whose = delaunay_2d_cdt(points, [], loops, 1, 1e-4)
    bm = bmesh.new()
    verts = [bm.verts.new((*q, z)) for q in points]
    for f, inside in zip(faces, whose):
        if len(inside) == 1:                            # in the sheet, and in none of its holes
            bm.faces.new([verts[i] for i in f][::way])
    p.add(bm, paint=paint)


def run(p, line, section, paint):
    """A moulding along an outline. section: (out, z) points, seen from the left of the way it goes when the wall is below."""
    p.loft([[(x, y, z) for x, y in line(out)] for out, z in section], paint, caps=False)


def plate(p, line, edge, paint, inlets=(), screws=(), back=True, dark=DARK):
    """A moulded plate. edge: its section as (out, z) points, from the wall up to the flat field. inlets: an outline and a section
    for each thing that is moulded into the field, from the field on: the lip of a hole, a collar. A hole has a third thing: how
    deep it goes on in the dark. Every section starts or ends with a flat step, so the light on the field stays even.
    screws: (x, y, radius, paint, the turn of the slot), each in a dish of its own."""
    top = edge[-1][1]
    inlets = [*inlets, *((ring(r + .7, x, y, 16), [(1.4, top), (.8, top), (.3, top - .3), (0, top - .9)], top - 1.3) for x, y, r, _, _ in screws)]
    field(p, line(edge[-1][0]), top, paint, [way(section[0][0]) for way, section, *_ in inlets])
    if back:
        field(p, line(edge[0][0]), edge[0][1], paint, way=-1)
    for way, section, *floor in ((line, edge), *inlets):
        run(p, way, section, paint)
        if floor:
            run(p, way, [section[-1], (section[-1][0], floor[0])], dark)
            field(p, way(section[-1][0]), floor[0], dark)
    for x, y, r, metal, angle in screws:
        screw(p, x, y, top - 1.3, r, metal, angle)


def lip(top, ease=.5, hold=.6):
    """The section of a hole with an eased edge."""
    return [(ease + hold, top), (ease, top), (.29 * ease, top - .29 * ease), (0, top - ease), (0, top - 1.2 - ease)]


def screw(p, x, y, z, r, paint, angle):
    """A round screw head with a slot that is really cut: two halves of a dome on the dark floor of a dish."""
    for half in (0, pi):
        rings = []
        for k, up, gap in ((1, 0, .17), (1, .26, .17), (.93, .41, .17), (.74, .53, .18), (.42, .6, .21)):
            a = asin(gap / k)
            ways = [radians(angle) + half + a + (pi - 2 * a) * i / 8 for i in range(9)]
            rings.append([(x + k * r * cos(way), y + k * r * sin(way), z + up * r) for way in ways])
        p.loft(rings, paint)


def blade(p, line, thick, long, paint, upright=False):
    """A slat of sheet metal with round edges, across the drawing or upright. line: the middle of its section."""
    q = [Vector(point) for point in line]
    ways = [(b - a).normalized() for a, b in zip([q[0], *q[:-1]], [*q[1:], q[-1]])]
    first, last = (degrees(atan2(way.y, way.x)) for way in (ways[0], ways[-1]))
    side = [Vector((-way.y, way.x)) * thick / 2 for way in ways]
    outline = [*arc(q[0], thick / 2, first + 90, first + 270, 5), *(a - b for a, b in zip(q[1:-1], side[1:-1])),
               *arc(q[-1], thick / 2, last - 90, last + 90, 5), *(a + b for a, b in reversed(list(zip(q[1:-1], side[1:-1]))))]
    p.loft([[(a, t, b) if upright else (t, a, b) for a, b in outline] for t in (-long / 2, long / 2)], paint)


# ---------- switches ----------

def toggle(p, line, edge, k, long, screws, plate_paint, paint, metal):
    """A switch plate: a collar around a slot, in it the drum that turns, and the toggle, which leans up. light_switch.gd turns the
    whole plate upside down for off, so all but the toggle is alike both ways. k: how many times bigger the toggle is than a
    usual one. long: how far it reaches from the middle of the drum. screws: how far they are from the middle, and their size."""
    top = edge[-1][1]
    collar = soft([(2.6, 0), (1.5, 0), (.1, .1), (-.4, 1.7), (-2.3, 1.7), (-2.7, 1), (-2.7, -3)], [0, .5, .9, .9, .7, .5, 0], 2)
    plate(p, line, edge, plate_paint, [(rect(15.6 * k, 29 * k, 4.6 * k), [(a * k, top + b * k) for a, b in collar], top - 4 * k)],
          [(0, y, screws[1], metal, 90) for y in (-screws[0], screws[0])])
    axle = top + (1.3 - 12) * k
    p.slab((0, 0, 0), arc((0, axle), 12 * k, 33, 147, 12), 9.2 * k, .9 * k, paint, turned(x=90, z=90), steps=2)
    p.stack((0, 0, axle), [(9 * k, 8.2 * k, 9.6 * k, 2.2 * k), (15 * k, 7.8 * k, 8.4 * k, 2.4 * k), (long - 4 * k, 9.3 * k, 9.4 * k, 2.8 * k), (long, 8.8 * k, 8.6 * k, 2.8 * k)],
            paint, 1.5 * k, turned(x=-28), 4)


@draw('light_switch')
def light_switch(p: Prop):
    """A moulded ivory plate with a step around its edge, two slotted screws, and the toggle in its collar."""
    on_wall(p, NORTH)
    edge = soft([(-1, 0), (0, .8), (0, 2.6), (-4.6, 5.2), (-7, 5.2), (-8, 6), (-11, 6)], [0, .4, 2, 3, .5, .5, 0], 3)
    toggle(p, rect(74, 115, 8), edge, 1.1, 24, (35.5, 3.3), '#F4EFE0', '#E5DEC9', '#8A8275')


def boxed(p, w, h, deep, paint):
    """The box on the wall under a thick plate. Answers the section of the plate's edge."""
    p.stack((0, 0, 0), [(0, w - 6, h - 6, 7), (deep / 2, w - 6, h - 6, 7)], paint, .8, steps=4)
    a, b = deep / 2 - 1, deep
    return soft([(-4, a), (0, a + .6), (0, b - 6), (-5, b - 1.8), (-7, b - 1.8), (-8.2, b), (-10.6, b)], [0, 1, 4, 4.5, .7, .7, 0], 3)


def thick_switch(p, turn):
    """The old game's switch: a plate on a box, with a toggle for a big hand."""
    cream, gold = '#FEE2B4', '#E8CB88'
    on_wall(p, turn)
    toggle(p, rect(84, 115, 10), boxed(p, 84, 115, 24, cream), 1.85, 53, (40, 4.2), cream, gold, gold)


@draw('living-room/light switch', 'upstairs-hall/light switch')
def switch_west(p: Prop):
    thick_switch(p, WEST)


@draw('kitchen/light switch', 'tv-room/light switch', 'lisas-room/light switch')
def switch_north(p: Prop):
    thick_switch(p, NORTH)


@draw('dining-room/dimmer')
def dimmer(p: Prop):
    """The same plate with a round knob: a skirt, a fluted grip and a pointer. Five dots around it, from full at the top to off at
    the bottom, say where dimmer.gd clicks."""
    cream, white, brown = '#FEE2B4', '', ('old', 1)
    on_wall(p, EAST)
    edge, first = boxed(p, 84, 115, 24, cream), p.pieces[0]
    p.pieces += [Piece(o, o.matrix_local.inverted() @ first.frame) for o in first.ob.children if o.name == 'moving dimmer knob']
    p.moving = ''
    recess = [(25.8, 24), (25, 24), (24.4, 23.8), (24, 23.2), (24, 21.6)]
    plate(p, rect(84, 115, 10), edge, cream, [(ring(0, n=44), recess)], [(0, y, 4.2, ('#E8CB88', 'dull_plastic'), 90) for y in (-40, 40)])
    field(p, ring(24, n=44)(), 21.6, cream)
    for k in range(5):
        a, r = pi / 2 + k * pi / 4, 2.7 - .3 * k
        p.turn((28.7 * cos(a), 28.7 * sin(a), 24), soft([(0, -.5), (r, -.5), (r, .8), (0, .8)], [0, 0, .5, 0], 2), ('#8A3D17', 'dull_plastic'), n=14)
    p.moving = 'knob'
    p.turn((0, 0, 24), soft([(0, -2), (22, -2), (22, 3.4), (19.6, 5.4), (0, 5.4)], [0, .6, 1.8, 1.4, 0], 2), white, n=44)
    grip = [(19.4, 4, 1), (18.9, 12, 1), (18.5, 19.8, 1), (18.2, 21.2, .6), (17.5, 22.8, .1), (16.4, 23.6, 0), (15.2, 23.5, 0), (13.6, 22.8, 0), (8, 22.2, 0)]
    p.loft([[(r * cos(a), r * sin(a), 24 + z) for a in (tau * i / 84 for i in range(84)) for r in [wide - deep * .5 * (1 + cos(a * 14))]] for wide, z, deep in grip], white)
    p.box((0, 9.6, 46.8), (4.4, 14, 2.2), .7, brown)


# ---------- outlets ----------

def duplex(w, h, y, c=3.0):
    """The outline of one half of an outlet: a circle that is cut straight above and below."""
    n = int(w / 3.6)

    def line(out=0):
        r, half, q = w / 2 + out, h / 2 + out, max(c + out, .4)
        x = sqrt((r - q) ** 2 - (half - q) ** 2)
        t = degrees(atan2(half - q, x))
        top = [*arc((x, half - q), q, t, 90, 3), *arc((-x, half - q), q, 90, 180 - t, 3)]
        return [(a, y + b) for a, b in (*arc((0, 0), r, -t, t, n)[:-1], *top, *arc((0, 0), r, 180 - t, 180 + t, n)[1:-1], *((-a, -b) for a, b in top))]
    return line


def earth(r, x, y):
    """The third hole: round below and straight above."""
    return grown([(x + a * r, y + b * r) for a, b in (*arc((0, 0), 1, 180, 360, 8), *arc((.7, .55), .3, 0, 90, 2), *arc((-.7, .55), .3, 90, 180, 2))])


def sockets(p, line, edge, w, h, apart, z, plate_paint, paint, metal, dark=DARK):
    """The plate of a double outlet, its two halves with their slots, and the screw between them. The slots are where the blades
    of a plug (power_cord.gd) go in."""
    top, k = edge[-1][1], h / 34
    halves = [duplex(w, h, y) for y in (-apart, apart)]
    plate(p, line, edge, plate_paint, [(half, [(1.9, top), (1.3, top), (.8, top - .5), (.7, top - 1.4)], top - 2.8) for half in halves], [(0, 0, 3, metal, 62)], dark=dark)
    for y, half in zip((-apart, apart), halves):
        holes = rect(3 * k, 10.6 * k, .9, -6.9, y + 2.8 * k, 2), rect(3 * k, 8.8 * k, .9, 6.9, y + 2.8 * k, 2), earth(3 * k, 0, y - 8.6 * k)
        plate(p, half, soft([(0, top - 3), (0, z), (-3.4, z)], [0, 1.9, 0], 2), paint, [(hole, lip(z, .45, .5), z - 4.6) for hole in holes], back=False, dark=dark)


def thick_outlet(p, turn):
    on_wall(p, turn)
    cream, gold = '#FEE2B4', '#E8CB88'
    sockets(p, rect(76, 115, 9), boxed(p, 76, 115, 25, cream), 42, 34, 24.2, 32, cream, gold, ('#C9B68A', 'brass'))


@draw('tv-room/outlet west')
def outlet_west(p: Prop):
    thick_outlet(p, EAST)


@draw('tv-room/outlet south')
def outlet_south(p: Prop):
    thick_outlet(p, NORTH)


@draw('wall_outlet')
def wall_outlet(p: Prop):
    """A thick plate with an outlet on either face: a room may turn any of them to the wall."""
    ivory, tan, dark = '#F4EFE0', '#CFC8B4', '#2E2A2C'
    edge = soft([(-1, 0), (0, .8), (0, 4.6), (-3.4, 8), (-6, 8)], [0, .5, 3.4, 2, 0], 2)
    for turn in (EAST, WEST):
        p.stand((0, 0, 57.5), turn)
        sockets(p, rect(74, 115, 7, steps=4), edge, 33, 29.4, 23.5, 11, ivory, tan, ('#A39B8B', 'steel'), dark)


# ---------- air vents ----------

@draw('air_vent')
def air_vent(p: Prop):
    """A steel grille over a doorway, alike on both sides: a pressed frame, five gaps between hooded slats, and two screws."""
    steel, dark, metal = '#C8CFD4', '#586068', '#3A4046'
    window = rect(262, 71, 5)
    edge = soft([(-1, 0), (0, .8), (0, 9), (-4, 13), (-6, 13)], [0, .6, 3.6, 2.4, 0], 3)
    louvre = soft([(-4.1, 8), (-4.1, 11.4), (4.1, 11.4), (0, 3)], [0, 1.6, 2.2, 0], 4)
    for turn in (EAST, WEST):
        p.stand((0, 0, 50), turn)
        plate(p, rect(300, 100, 7), edge, steel, [(window, [(1.6, 13), (1, 13), (.3, 12.7), (0, 12), (0, 5)], 1.6)],
              [(x, 0, 3.6, metal, 45) for x in (-138.4, 138.4)], back=False, dark=metal)
        for x in (-44, 44):
            p.box((x, 0, 3.4), (4, 73, 3), 0, dark)
        for y in (-24, -8, 8, 24):
            blade(p, [(y + a, b) for a, b in louvre], 1.7, 264, steel)


@draw('wall_register')
def wall_register(p: Prop):
    """A register of pressed steel: a sloping border, fourteen upright blades that send the air to both sides, a bar behind them,
    and the lever of the damper."""
    steel, dark, metal = '#C6C4CE', '#26242A', '#8E929A'
    on_wall(p, EAST)
    window = rect(524, 156, 6)
    edge = soft([(-1.5, 0), (0, 1), (0, 6.5), (-6, 18.6), (-8, 20), (-10, 20)], [0, .8, 3, 5, 2, 0], 3)
    slot = rect(46, 4, 2, 0, -85.5, 3)
    plate(p, rect(580, 200, 9), edge, steel, [(window, [(3, 20), (2.2, 20), (.8, 19.4), (0, 17.8), (0, 10)], 4), (slot, lip(20), 13)],
          [(x, 0, 4.2, metal, 45) for x in (-272.5, 272.5)], dark=dark)
    p.box((0, 0, 7), (526, 9, 4), 1, metal)
    fin = soft([(9.4, 18.2), (2, 15), (-7, 6)], [0, 12, 0], 5)
    for k in range(7):
        for side in (-1, 1):
            blade(p, [(side * (a + 18.3 + 36.6 * k), b) for a, b in fin], 3.6, 160, steel, True)
    p.stack((-11, -85.5, 0), [(14, 7, 3.4, 1.6), (20, 7, 3.4, 1.6), (22.5, 13, 7.5, 3.4), (26, 12, 7, 3.4)], metal, .9, steps=4)


@draw('tv-room/air vent')
def grille(p: Prop):
    """A painted steel cover for a duct: a deep frame, eight slanted blades on a rod in a dark throat, and a dimple for each of the
    two screws that air_vent.gd puts in. It comes off the wall, so it is a hollow pressing with a back of its own."""
    blue, dark, deep = '#7290AD', '#352A46', '#313F59'
    on_wall(p, WEST)
    body, window, holes = rect(300, 101, 10), rect(228, 69, 5), [ring(4.6, x, 0, 24) for x in (-126, 126)]
    edge = soft([(0, 0), (0, 26), (-5.5, 32), (-8, 32)], [0, 7, 5, 0], 4)
    dimple = [(3.7, 32), (3.1, 32), (2.4, 31.7), (1.1, 30.3), (.4, 29.8), (.1, 29.2), (0, 26)]
    plate(p, body, edge, blue, [(window, [(2.7, 32), (2.1, 32), (.7, 31.4), (0, 30), (0, 27)]), *((hole, dimple) for hole in holes)], back=False)
    run(p, body, [(-1.8, 24), (-1.8, 0), (0, 0)], blue)
    field(p, body(-1.8), 24, blue, [window(1.6), *(hole(1.6) for hole in holes)], way=-1)
    for hole in holes:
        run(p, hole, [(0, 26), (0, 20), (1.6, 20), (1.6, 24)], deep)
    run(p, window, [(0, 27), (0, 5), (1.6, 5), (1.6, 24)], dark)
    fin = soft([(-7, 27), (-3.4, 22), (4, 15)], [0, 12, 0], 5)
    for k in range(8):
        blade(p, [(a - 99.75 + 28.5 * k, b) for a, b in fin], 3, 71, blue, True)
    p.tube([(-115, 0, 12), (115, 0, 12)], 2, deep, 8, caps=False)


# ---------- the alarm and the sign ----------

@draw('smoke_detector')
def smoke_detector(p: Prop):
    """A round alarm on its mounting ring: a soft shoulder, a grille of seven slots like rays, the test button in its moat, and a
    red light."""
    tan, dark, pale, red = '#C8C2AC', '#3A3632', '#E4DFCC', '#D93428'
    on_wall(p, EAST)
    p.turn((0, 0, 0), soft([(0, 0), (64.5, 0), (64.5, 7), (61, 8), (61, 10), (0, 10)], [0, 1, 1.5, 1, 0, 0], 2), tan, n=56)
    rays = []
    for way in (45, 0, -45, -90, -135, 180, 135):       # narrow inside, wide outside, round at both ends
        spin = Matrix.Rotation(radians(way), 2)
        rays.append(grown([spin @ Vector(q) for q in (*arc((44.4, 0), 2.6, -90, 90, 7), *arc((26, 0), 1.7, 90, 270, 5))]))
    button, lamp = ring(9.8, 0, 23.5, 28), ring(3.7, -15, -11, 14)
    edge = [(-8, 9.4), (-1, 9.4), (-.3, 9.8), (0, 10.6), *arc((-15, 19.6), 15, 0, 90, 8), (-16.4, 34.6), (-16.8, 33.8), (-17.6, 33.6), (-19, 33.6)]
    plate(p, ring(68, n=64), edge, tan, [*((ray, lip(33.6, .7, .7), 28.4) for ray in rays), (button, lip(33.6, .8, .8), 29), (lamp, lip(33.6, .6, .6), 31)], back=False, dark=dark)
    p.turn((0, 23.5, 0), soft([(0, 28), (8.6, 28), (8.6, 38), (6.6, 38), (5.6, 37), (0, 36.6)], [0, 0, 1.6, .8, 1.2, 0], 3), pale, n=28)
    p.turn((-15, -11, 0), [(0, 29), (3.2, 29), (3.2, 34.4), (2.8, 35.8), (1.7, 36.8), (0, 37.2)], red, n=14)


@draw('exit_sign')
def exit_sign(p: Prop):
    """A light box over a door: a tray on the wall, a moulded case with two catches, a green pane in its rim with raised letters, and
    below it the button that tests the lamp."""
    green, white, grey = '#2F8A5B', '#FBFAF4', '#E4E6DC'
    on_wall(p, SOUTH)
    p.stack((0, 0, 0), [(0, 346, 156, 18), (14, 346, 156, 18)], grey, 1.4, steps=6)
    pane = rect(328, 138, 13, steps=6)
    edge = soft([(-9, 12), (-.6, 12), (0, 13), (0, 36), (-7, 43), (-10, 43)], [0, .5, .5, 7, 3, 0], 4)
    plate(p, rect(360, 170, 24, steps=6), edge, grey, [(pane, [(2.4, 43), (1.4, 43), (.4, 42.6), (0, 41.6), (0, 39)])])
    field(p, pane(1), 40.6, green)
    h, s = 94, 17
    letters = {
        -125.5: [(0, 0), (60, 0), (60, s), (s, s), (s, 39), (52, 39), (52, 55), (s, 55), (s, h - s), (60, h - s), (60, h), (0, h)],
        -50.5: [(0, 0), (20, 0), (33, 23), (46, 0), (66, 0), (43, 47), (66, h), (46, h), (33, 71), (20, h), (0, h), (23, 47)],
        30.5: [(0, 0), (s, 0), (s, h), (0, h)],
        62.5: [(21.5, 0), (38.5, 0), (38.5, h - s), (60, h - s), (60, h), (0, h), (0, h - s), (21.5, h - s)]}
    for x, line in letters.items():
        line = grown([(x + a, b - h / 2) for a, b in soft(line, 2.8, 3, closed=True)])
        plate(p, line, soft([(0, 40), (0, 44.6), (-1.6, 44.6), (-2.2, 44.6)], [0, 1.4, 0, 0], 3), white, back=False)
    for side in (-1, 1):
        p.slab((side * 180.2, 0, 14), oblong(17, 40, 5), 3.2, 1.2, grey, turned(y=90), steps=2)
        for y in (-7, 0, 7):
            p.box((side * 181.9, y, 14), (1.8, 2.6, 10), .8, grey)
    p.turn((118, -84.4, 24), [(0, 0), (7.4, 0), (7.4, 1.4), (6.2, 2.4), (5.4, 1.6), (0, 1.6)], grey, turned(x=90), 20)
    p.turn((118, -84.4, 24), soft([(0, 0), (4.6, 0), (4.6, 3.6), (0, 4)], [0, 0, 1.4, 0], 3), ('#D9443F', 'plastic'), turned(x=90), 16)
