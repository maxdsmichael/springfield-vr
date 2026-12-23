"""Doors, closets and what hangs in them."""
from math import cos, exp, hypot, pi, radians, sin

from mathutils import Vector

from . import draw
from .kit import Y, Prop, arc, curve, oblong, soft, turned

BRASS, GOLD = ('#E8BC6A', 'brass'), ('#F2C230', 'brass')
STEEL = ('#C9D1D6', 'chrome')
DARK = ('#33303A', 'iron')
FRONT, BACK = turned(x=90), turned(x=90, z=180)         # a plate drawn flat stands up and looks at -y, or at +y
EAST, WEST = turned(y=90), turned(y=-90)                # what is drawn upwards points at +x, or at -x


# ---------- what doors are made of ----------

def tight(outline):
    """The same outline with two more points on each long side, close to its ends: so the bend at a corner stays at the
    corner, and the light on the side stays even."""
    out = []
    for a, b in zip(outline, outline[1:] + outline[:1]):
        far = hypot(b[0] - a[0], b[1] - a[1])
        out += [a] + ([(a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k) for k in (3 / far, 1 - 3 / far)] if far > 40 else [])
    return out


def rect(x, z, w, h, r=4, steps=5):
    """An opening of a leaf. Like every line here it is a function of how many millimetres wider it should be, and answers
    just as many points each time, so that a moulding can run along it."""
    return lambda out: tight([(x + a, z + b) for a, b in oblong(w + 2 * out, h + 2 * out, max(r + out, .6), steps)])


def arch(x, half, foot, top, spring, r=4, n=24):
    """An opening with a round head. spring: where the head begins."""
    def line(out):
        w, low, high, c = half + out, foot - out, top + out, max(r + out, .6)
        corner = arc((w - c, low + c), c, -90, 0, 3)
        round_ = [(w * cos(pi * k / n), spring + (high - spring) * sin(pi * k / n)) for k in range(n + 1)]
        return tight([(x + a, b) for a, b in corner + round_ + [(-a, b) for a, b in reversed(corner)]])
    return line


def moulding(p, line, section, paint, y=0, faces=(-1, 1)):
    """Runs a section, (out, height) points, along a line on the faces of a leaf around y: -1 is the front, 1 the back."""
    for face in faces:
        p.loft([[(x, y + face * high, z) for x, z in line(out)] for out, high in section], paint, closed=True)


def panel(p, line, thick, paint, y=0, holes=(), sunk=False, field=50):
    """A raised panel in an opening, alike on both faces, with a moulding that hides its joint. sunk: nothing may stand out
    of the leaf, because another one slides past it."""
    face = thick / 2
    top, deep = (2.4, 8) if sunk else (1, 6 if thick < 20 else 8)          # how far the panel and its edge lie under the face
    p.slab((0, y, 0), line(-field - 4), thick - 2 * top, 0, paint, FRONT, holes)
    edge = [(-field - 4, face - top), *soft([(-field - 2, face - top), (-field, face - top), (-field + .6, face - top - 2.4), (-field + 3, face - top - 2.6)], .9, 1),
            (-18, face - deep), (4, face - deep)]
    moulding(p, line, edge + [(out, -high) for out, high in reversed(edge)], paint, y, (-1,))
    if sunk:
        section, r = [(6, -9), (6, -.3), (-3, -.3), (-12, -4), (-16, -5), (-16, -9)], [0, 0, 4, 5, 1.5, 0]
    else:
        section, r = [(-17, -7), (-17, -3), (-10, 8), (4, 8), (8, 3.4), (15, 2.9), (15, -7)], [0, 2, 6, 5, 2, 2, 0]
    moulding(p, line, soft([(out, face + high) for out, high in section], r, 3), paint, y)


def board(p, line, thick, r, paint, y=0, holes=()):
    """A flat leaf with rounded edges. Its flat part is a piece of its own: so the light on it stays even up to the edge."""
    face = thick / 2
    p.slab((0, y, 0), line(-r - 3), thick, 0, paint, FRONT, holes)
    moulding(p, line, [(-r - 3, -face), *arc((-r, r - face), r, -90, 0, 4), *arc((-r, face - r), r, 0, 90, 4), (-r - 3, face)], paint, y, (-1,))


def screws(p, spots, r, paint, turn=FRONT):
    for at in spots:
        p.screw(at, r, paint, turn)


def hinge(p, at, r, high, paint, knuckles=3, leaf='door'):
    """The barrel of a hinge. Its knuckles belong to the leaf and to the frame in turn. leaf: the part that moves. With None the
    whole barrel goes to the part that is being drawn: for a door that turns about another line than its barrel."""
    x, y, z = at
    each, was = high / knuckles, p.moving
    for k in range(knuckles):
        p.moving = was if leaf is None else (leaf, '')[k % 2]
        low = z - high / 2 + k * each
        p.turn((x, y, low), soft([(0, .3), (r, .3), (r, each - .3), (0, each - .3)], 1.3, 3), paint, n=18)
    for end in (-1, 1):
        p.moving = was if leaf is None else leaf
        p.turn((x, y, z + end * high / 2), [(0, -1), (r * .7, -1), (r * .7, .8), (r * .94, r * .3), (r * .86, r * .62), (r * .5, r * .9), (0, r)], paint, turned(x=0 if end > 0 else 180), 14)
    p.moving = was


def knob(p, r, half, paint, turn, key=False):
    """A turned doorknob around the middle: a collar, a round head and a ring cut into its face."""
    head = curve([(.5, -.78), (.8, -.56), (1, -.04), (.88, .48), (.64, .78)], 5)
    line = [(0, -1), (.46, -1), (.52, -.95), (.52, -.86), *[tuple(q) for q in head], (.6, .775), (.57, .84), (.4, .93), (.2, .985), (0, 1)]
    p.turn((0, 0, 0), [(a * r, b * half) for a, b in line], paint, turn)
    if key:
        p.turn(turn @ Vector((0, 0, half - 1)), soft([(0, -2), (r * .3, -2), (r * .3, 1.4), (0, 1.4)], .6, 2), paint, turn, 24)
        p.box(turn @ Vector((0, 0, half + .5)), (r * .07, r * .36, .8), 0, DARK, turn)


def bolt(p, at, r, paint, turn):
    """A hexagon head on its washer."""
    p.turn(at, soft([(0, 0), (r * 1.5, 0), (r * 1.5, r * .2), (0, r * .2)], [0, 0, r * .1, 0], 2), paint, turn, 16)
    p.turn(at, [(0, 0), (r, 0), (r, r * .75), (r * .84, r * .9), (0, r * .9)], paint, turn, 6)


def neck(p, r, half, paint, turn):
    """What a doorknob sits on: a foot, a waist and a ring."""
    p.turn((0, 0, 0), soft([(0, -half), (r, -half), (r, -half + 4), (r * .72, -half + 9), (r * .68, half - 9), (r * .95, half - 5), (r * .95, half - 1), (0, half)],
                           [0, 1, 2, 4, 3, 1.5, 1, 0], 3), paint, turn)


# ---------- the back door ----------

@draw('tv-room/patio door')
def patio_door(p: Prop):
    """An oak door with a round head in a moulded casing: raised panels, a porthole with a chunky bead, brass fittings."""
    stone, oak = '#BEB5AA', '#A6723A'
    y, thick, hole = -7.35, 16, (188, 246.5, 1631.5)            # the leaf's middle; the porthole: half its size, its height

    # The leaf shuts against the stop at the back of its frame and swings into the room, clear of the casing.
    p.moving = ''
    section = soft([(-29, 50), (-29, 2.5), (0, 2.5), (0, -41), (62, -41), (66, -37), (71, -50), (105, -50), (105, 50)], [0, 4, 1, 9, 2, 2, 7, 12, 0], 3)
    p.loft([[(c * (520 + out), deep, foot + s * (683 + out * 1.114)) for out, deep in section]
            for c, s, foot in [(1, 0, 0)] + [(cos(pi * k / 48), sin(pi * k / 48), 1500) for k in range(49)] + [(-1, 0, 0)]], stone)
    for side in (-1, 1):
        board(p, rect(side * 574.5, 151, 111, 302, 3, 3), 104, 5, stone)                # a plinth block

    # Stiles, rails and the round head are separate boards, so there is a fine groove where they meet.
    p.moving = 'door'
    plank = lambda outline: p.slab((0, y, 0), outline, thick, 1.5, oak, FRONT, steps=1)
    for x0, x1, z0, z1 in ((-516, -408, 36, 1500), (408, 516, 36, 1500), (-408, 408, 36, 335), (-408, 408, 880, 1115), (-54, 54, 335, 880)):
        plank([(x0, z0), (x1, z0), (x1, z1), (x0, z1)])
    head = lambda half, top: [(half * cos(pi * k / 48), 1500 + (top - 1500) * sin(pi * k / 48)) for k in range(49)]
    plank(head(516, 2179) + head(408, 2071)[::-1])
    for side in (-1, 1):
        panel(p, rect(side * 231, 607.5, 354, 545), thick, oak, y)

    # The porthole. Its two beads stand a little closer to the glass than the wood between them, so it sits in a groove.
    port = lambda out: [((hole[0] + out) * cos(pi * k / 32), hole[2] + (hole[1] + out) * sin(pi * k / 32)) for k in range(64)]
    panel(p, arch(0, 408, 1115, 2071, 1500, n=48), thick, oak, y, [port(0)], field=46)
    moulding(p, port, soft([(-1.5, 3), (-1.5, 11), (4, 16.5), (22, 16.5), (31, 9), (31, 3)], [0, 3, 7, 7, 2, 0], 3), oak, y)
    for turn, side in ((FRONT, -1), (BACK, 1)):
        screws(p, [((hole[0] + 14) * cos(a), y + side * 16.3, hole[2] + (hole[1] + 14) * sin(a)) for a in (pi * (k + .5) / 4 for k in range(8))], 5, BRASS, turn)
        p.turn((-354, y + side * 8, 1007), soft([(0, 0), (32, 0), (32, 3), (24, 6), (15, 7.5), (0, 7.5)], 2, 2), BRASS, turn, 40)       # behind the knob
        p.slab((-354, y + side * 9, 942), oblong(24, 42, 12), 3, 1.2, BRASS, turn)                                                      # the keyhole
        p.slab((-354, y + side * 10.6, 946), oblong(8, 8, 4), .6, 0, DARK, turn)
        p.slab((-354, y + side * 10.6, 938), [(-1.6, 7), (1.6, 7), (3, -7), (-3, -7)], .6, 0, DARK, turn)
        p.slab((0, y + side * 9, 236), oblong(960, 118, 8), 2.4, 1, BRASS, turn, steps=1)                                               # the kick plate
        screws(p, [(x, y + side * 10.2, 236 + z) for x in (-466, -156, 156, 466) for z in (-46, 46)], 4.5, BRASS, turn)
    p.box((-516, y, 1007), (3, 13, 120), 1, BRASS)                                      # the latch in its edge
    p.box((-517.5, y, 1007), (4, 9, 24), 1.5, BRASS)
    for z in (360, 1000, 1470):
        p.slab((492, y - 9, z), oblong(38, 96, 7), 2.4, 1, BRASS, FRONT)
        screws(p, [(486 + 7 * (k % 2), y - 10.2, z + 34 * (k - 1)) for k in range(3)], 4.5, BRASS)
        hinge(p, (517, y - 11, z), 6.5, 98, BRASS, leaf=None)                           # the leaf turns about a line inside itself


@draw('tv-room/doorknob')
def patio_knob(p: Prop):
    """A turned brass knob."""
    knob(p, 33, 30, 0, FRONT)


@draw('tv-room/doorknob outside')
def patio_knob_outside(p: Prop):
    """The same knob on the side of the garden."""
    knob(p, 33, 30, 0, BACK)


@draw('tv-room/doorknob neck')
def patio_neck(p: Prop):
    """The spindle between the door and its knob."""
    neck(p, 14, 21, 0, FRONT)


@draw('tv-room/doorknob outside neck')
def patio_neck_outside(p: Prop):
    """The spindle on the side of the garden."""
    neck(p, 14, 21, 0, BACK)


# ---------- the school ----------

@draw('school_door_yellow', 'school_door_green')
def school_door(p: Prop):
    """A heavy flush door: wired glass in a screwed steel frame, kick plates, a latch and hinges with five knuckles."""
    metal, glass = '#C9D1D6', '#CFE6EC'
    wood = next(c for c in p.paints if c not in (metal, glass))
    p.moving = 'door'
    window = rect(290, 1290, 180, 1020, 26, 9)
    board(p, rect(0, 1086.5, 1050, 2157, 3), 40, 4, wood, holes=[window(4)])
    p.slab((0, 0, 0), window(6), 12, 0, glass, FRONT)
    # Wire in the glass, as squares that stand on a corner. It lies on both faces, because this glass is a solid colour.
    for climb in (-1, 1):
        for k in range(-1, 20):
            z = 790 + 55 * k                                                    # where it crosses the middle of the window
            ends = sorted(min(88, max(-88, climb * (edge - z))) for edge in (784, 1796))
            for side in (-1, 1):
                p.tube([(290 + x, side * 5.9, z + climb * x) for x in ends], .9, ('#9DB4BC', 'glass'), 4, caps=False)
    moulding(p, window, soft([(-6, 5), (-6, 21), (-1, 25), (15, 25), (20, 20.4), (20, 16)], [0, 2, 3, 3, 1, 0], 3), metal)
    for turn, side in ((FRONT, -1), (BACK, 1)):
        screws(p, [(290 + sx * 97, side * 24.6, 1290 + z) for sx in (-1, 1) for z in (-440, -147, 147, 440)] + [(290, side * 24.6, 1290 + sz * 517) for sz in (-1, 1)], 4.5, metal, turn)
        p.slab((0, side * 21, 165), oblong(970, 250, 12), 3, 1.2, metal, turn, steps=1)
        screws(p, [(x, side * 22.4, 165 + z) for x in (-468, -156, 156, 468) for z in (-108, 108)], 5, metal, turn)
        p.turn((440, side * 20, 960), soft([(0, 0), (34, 0), (34, 3), (27, 6.5), (13, 8), (0, 8)], 2, 2), metal, turn, 40)
    p.box((525, 0, 960), (3, 28, 150), 1, metal)                                # the latch in its edge
    screws(p, [(526.2, 0, 960 + z) for z in (-60, 60)], 4.5, metal, EAST)
    p.slab((526, 0, 960), [(0, -7), (6, -7), (0, 7)], 26, 1, metal)
    for z in (250, 1100, 1950):
        hinge(p, (-531, 20, z), 8, 100, metal, 5)
        for x, turn, part in ((-525.4, WEST, 'door'), (-529.6, EAST, '')):      # a plate on the edge of the leaf, and one on the frame
            p.moving = part
            p.slab((x, 2, z), oblong(94, 36, 5), 1.6, .5, metal, turn)
            screws(p, [(x + (-.3 if part else .3), 6 - 12 * (k % 2), z + 32 * (k - 1)) for k in range(3)], 3.6, metal, turn)
        p.moving = 'door'


@draw('school-commons/moving reading door knob one')
def reading_knob_one(p: Prop):
    """A round steel knob with a keyhole."""
    knob(p, 26, 26, 0, FRONT, True)


@draw('school-commons/moving reading door knob two')
def reading_knob_two(p: Prop):
    """The same knob on the other face."""
    knob(p, 26, 26, 0, BACK, True)


@draw('school-commons/moving kitchen door knob one')
def kitchen_knob_one(p: Prop):
    """The same knob on a door that stands the other way."""
    knob(p, 26, 26, 0, WEST, True)


@draw('school-commons/moving kitchen door knob two')
def kitchen_knob_two(p: Prop):
    """The same knob on its other face."""
    knob(p, 26, 26, 0, EAST, True)


@draw('school-commons/moving reading door neck one')
def reading_neck_one(p: Prop):
    """The spindle between the door and its knob."""
    neck(p, 9, 18.5, 0, FRONT)


@draw('school-commons/moving reading door neck two')
def reading_neck_two(p: Prop):
    """The spindle on the other face."""
    neck(p, 9, 18.5, 0, BACK)


@draw('school-commons/moving kitchen door neck one')
def kitchen_neck_one(p: Prop):
    """The same spindle on a door that stands the other way."""
    neck(p, 9, 18.5, 0, WEST)


@draw('school-commons/moving kitchen door neck two')
def kitchen_neck_two(p: Prop):
    """The spindle on its other face."""
    neck(p, 9, 18.5, 0, EAST)


# ---------- the linen closet ----------

def oval(a, b, n):
    """n points at equal distances around an oval, each with the way out of it."""
    fine = [Vector((a * cos(pi * k / 720), b * sin(pi * k / 720))) for k in range(1441)]
    far, out, k = [0], [], 0
    for q, r in zip(fine, fine[1:]):
        far.append(far[-1] + (r - q).length)
    for i in range(n):
        while far[k + 1] <= far[-1] * i / n:
            k += 1
        out.append((fine[k], Vector((fine[k].x / a ** 2, fine[k].y / b ** 2)).normalized()))
    return out


@draw('upstairs-hall/linen closet')
def hamper(p: Prop):
    """The laundry hamper on the closet's floor: fat canes in front of and behind their stakes, and a rim of two twisted canes."""
    cane, stakes, each, rows, foot, head = ('#C8A060', 'maple'), 16, 4, 10, 30, 354
    around, tall = oval(169, 133, stakes * each), (head - foot) / rows
    wide = lambda z: 5.5 * (z - foot) / (head - foot)
    rings = []
    for j in range(rows):                       # a cane is round, and a flat ledge joins it to the next one
        for out, up in ((-2, 0), (3.9, .27), (3.9, .73), (-2, 1)):
            z = foot + (j + up) * tall
            rings.append([(*(q + d * (wide(z) + out + 3.6 * cos(pi * (i / each + j)))), z) for i, (q, d) in enumerate(around)])
    p.loft(rings, cane, caps=False)
    for q, d in around[::each]:
        p.tube([(*(q + d * (wide(z) - 3.4)), z) for z in (14, 372)], 8, cane, 10, caps=False)
    # The same canes on the inside, with a hoop above them. Then the foot, the outer hoop, and the rim, which hides where the hoops end.
    inside = [(162.8 - deep + wide(z), z) for j in range(rows) for deep, z in ((d, foot + (j + up) * tall) for d, up in ((0, 0), (3.4, .27), (3.4, .73)))]
    p.turn((0, 0, 0), [(173, 383), (162.3, 379), (162.3, 354.5), (163.6, 352), (167, 351), *reversed(inside), (156, 16), (0, 16)], cane, n=28, oval=(1, .778))
    # The foot has a point close to the axis: with a wide fan in its middle the lathe would turn it inside out.
    p.turn((0, 0, 0), [(0, 0)] + soft([(1, 0), (177, 0), (177, 32), (165, 34)], [0, 15, 5, 0], 3), cane, n=48, oval=(1, .787))
    p.turn((0, 0, 0), soft([(168, 351), (182, 351), (182, 379), (173, 383)], [0, 4, 4, 0], 3), cane, n=48, oval=(1, .8))
    ring = oval(173.5, 133.5, 120)              # ten steps for each of the 12 turns
    for start in (0, 5):
        path = []
        for k in range(122):                    # each cane begins and ends at the underside, where nobody sees the joint
            (q, d), a = ring[(start + k) % 120], pi * (k / 5 - .5)
            path.append((*(q + d * 8 * cos(a)), 383.5 + 8 * sin(a)))
        p.tube(path, 8.5, cane, 10, ref=(0, 0, 1), caps=False)


def linen_door(p, side):
    """A narrow leaf: a panel with a round head over a square one, three small hinges. side: where these are, -1 is the left."""
    upper, lower = arch(0, 138, 55, 925, 787, n=20), rect(0, -488, 276, 764)
    board(p, rect(0, 0, 416.4, 2035, 2), 25, 3, 0, holes=[upper(6), lower(6)])
    for line in (upper, lower):
        panel(p, line, 25, 0)
    p.turn((-side * 151.75, -12.4, -27.5), soft([(0, 0), (23, 0), (23, 1.6), (18, 3), (0, 3)], 1.2), GOLD, FRONT, 32)
    for z in (-800, 0, 800):
        p.slab((side * 190, -13.4, z), oblong(30, 74, 6), 2.2, 1, GOLD, FRONT, steps=1)
        screws(p, [(side * (187 - 5 * (k % 2)), -14.4, z + 25 * (k - 1)) for k in range(3)], 3.6, GOLD)
        hinge(p, (side * 208.25, -14, z), 5.5, 78, GOLD, leaf=None)


@draw('upstairs-hall/moving linen closet door west')
def linen_door_west(p: Prop):
    """The left leaf of the linen closet."""
    linen_door(p, -1)


@draw('upstairs-hall/moving linen closet door east')
def linen_door_east(p: Prop):
    """The right leaf."""
    linen_door(p, 1)


@draw('upstairs-hall/moving linen closet knob west', 'upstairs-hall/moving linen closet knob east')
def linen_knob(p: Prop):
    """A small turned cupboard knob on its stem."""
    head = curve([(.5, -.22), (.88, .02), (1, .36), (.9, .7), (.6, .92), (.3, .99), (0, 1)], 4)
    line = [(0, -1), (.62, -1), (.62, -.9), (.4, -.76), (.36, -.4), *[tuple(q) for q in head]]
    p.turn((0, 0, 0), [(a * 17, b * 17) for a, b in line], 0, FRONT, 32)


# ---------- the bedroom closet ----------

@draw('parents-bedroom/closet frame')
def closet_frame(p: Prop):
    """A wide moulded casing with mitred corners on plinth blocks, and a sill for the sliding doors."""
    p.stand(turn=turned(z=90))                 # drawn as if it looks at -y
    inner, outer = [(970, 0), (970, 2089), (-982, 2089), (-982, 0)], [(1155, 0), (1155, 2250), (-1155, 2250), (-1155, 0)]
    # The section of a casing 170 wide. The one at the south end is a little wider, so there it is stretched.
    section = soft([(0, -20), (0, 11), (22, 11), (27, 7.5), (126, 12), (133, 20), (170, 20), (170, -20)], [0, 7, 3, 2, 3, 5, 7, 0], 4)
    rings = []
    for k, (a, b) in enumerate(zip(inner, outer)):
        corner = [Vector((a[0] + (b[0] - a[0]) * out / 170, -high, a[1] + (b[1] - a[1]) * out / 170)) for out, high in section]
        near = {1: ((0, 0, -4), (-4, 0, 0)), 2: ((4, 0, 0), (0, 0, -4))}.get(k)             # as in tight()
        rings += [[q + Vector(near[0]) for q in corner], corner, [q + Vector(near[1]) for q in corner]] if near else [corner]
    p.loft(rings, 0)
    for x, w in ((1062.5, 191), (-1068.5, 179)):
        board(p, rect(x, 155, w, 310, 3), 47, 5, 0)
    board(p, rect(-6, 83.5, 1960, 167, 1), 34, 7, 0)


def sliding_door(p, half, pull):
    """A leaf with two round-headed panels over two square ones, all sunk, and a finger cup. pull: where that is."""
    p.stand(turn=turned(z=90))
    wide = half - 100 - 45                     # an opening: the outer stile is 100 wide, and half of the middle one 45
    openings = [f for side in (-1, 1) for x in [side * (45 + wide / 2)]
                for f in (arch(x, wide / 2, 72, 852, 852 - wide / 2), rect(x, -490, wide, 760))]
    cup = [(pull + a, b - 25) for a, b in arc((0, 0), 24, 0, 360, 32)[:-1]]
    board(p, rect(0, 0, 2 * half, 2030, 1), 20, 2.5, 0, holes=[f(3) for f in openings] + [cup])
    for f in openings:
        panel(p, f, 20, 0, sunk=True)
    p.slab((0, 7, 0), cup, 6, 0, 0, FRONT)
    p.turn((pull, 0, -25), soft([(25, 9.8), (22.6, 9.8), (21.6, -1), (0, -1)], [0, 1.5, 4, 0], 4), GOLD, FRONT, 32)


@draw('parents-bedroom/moving closet door south')
def closet_door_south(p: Prop):
    """The sliding leaf on the inner track."""
    sliding_door(p, 550, -410)


@draw('parents-bedroom/moving closet door north')
def closet_door_north(p: Prop):
    """The sliding leaf on the outer track."""
    sliding_door(p, 540, 420)


@draw('parents-bedroom/closet pull south', 'parents-bedroom/closet pull north')
def closet_pull(p: Prop):
    """The brass rim of a finger cup. The cup itself is sunk in the door."""
    x = p.hi.x
    p.turn((0, 0, 0), soft([(22, -x - 1), (22, x - 1), (24, x), (28, x * .4), (30, -x + .8), (30, -x), (22, -x - 1)], [0, 1, 1.5, 3, .5, 0, 0], 3), 0, EAST, 40)


# The hook of a clothes hanger around its rail, whose middle is at zero. A garment brings its lower part, and the rail the rest,
# because no part may grow far out of its old size.
HOOK = curve([(0, 0, -44), (0, 0, -36), (0, 0, -29), (6, 0, -22), (14.5, 0, -11.5), (17.6, 0, 1), (12, 0, 13), (0, 0, 17.4), (-12, 0, 13), (-17.4, 0, 1.5),
              (-17.4, 0, -7)], 4)


@draw('parents-bedroom/closet rail')
def closet_rail(p: Prop):
    """A chrome tube in two screwed cups, with the hooks of the six hangers."""
    p.turn((0, 0, 0), [(0, -1073), (15, -1073), (15, 1073), (0, 1073)], 0, Y, 28)
    for end in (-1, 1):
        turn = turned(x=90 * end)              # upwards is away from the wall
        p.turn((0, end * 1075, 0), soft([(0, 0), (30, 0), (30, 4), (20, 6), (19, 24), (14, 24)], [0, 0, 2, 3, 2, 0], 3), 0, turn, 36)
        screws(p, [(24.5 * sin(a), end * 1070.6, 24.5 * cos(a)) for a in (pi / 3, pi, 5 * pi / 3)], 3.4, 0, turn)
    for y in (-805, -685, -565, 95, 215, 335):
        hook = [q + Vector((0, y, 0)) for q in HOOK[16:]]
        p.tube(hook, 2.2, 0, 12, ref=(0, 1, 0))
        p.ball(hook[-1], 3.4, 0, 10)


@draw('parents-bedroom/closet shelf')
def closet_shelf(p: Prop):
    """A board with a round nose on cleats."""
    p.stand(turn=turned(z=90))
    nose = soft([(225, -12.5), (-225, -12.5), (-225, 12.5), (225, 12.5)], [0, 10, 10, 0], 4)
    p.loft([[(x, y, z) for y, z in nose] for x in (-1075, 1075)], 0)
    p.box((0, 214, -23), (2150, 20, 22), 2, 0, steps=3)
    for side in (-1, 1):
        p.box((side * 1065, 20, -23), (20, 380, 22), 2, 0, steps=3)


def cloth(p, levels, paint, n, move):
    """A garment that hangs flat, from the bottom up: (height, half its width, half its thickness) of each ring.
    move(u, front, z): how far a point of it lies forward and higher. u: -1 to 1 across, front: -1 to 1."""
    rings = []
    for z, w, t in levels:
        ring = []
        for a in (2 * pi * j / n for j in range(n)):
            u, front = cos(a), sin(a)
            y, up = move(u, front, z)
            ring.append((w * u, y + t * abs(front) ** .6 * (1 if front > 0 else -1), z + up))
        rings.append(ring)
    p.loft(rings, paint)


def hanger(p, x, z, half, drop, rail):
    """A wooden clothes hanger, with the lower part of its hook. rail: how high the rail is."""
    for side in (-1, 1):
        way = curve([(x, 0, z), (x + side * half * .35, 0, z - drop * .22), (x + side * half * .7, 0, z - drop * .62), (x + side * half, 0, z - drop)], 4)
        p.tube(way, [9.5 - .2 * k for k in range(len(way))], ('#C08A50', 'maple'), 16, flat=.62, ref=(0, 1, 0))
    p.turn((x, 0, z), soft([(0, 5), (5, 5), (5, 12), (3.4, 14), (0, 14)], 1, 2), STEEL, n=14)
    wire = [(x, 0, z + 8)] + [q + Vector((x, 0, rail)) for q in HOOK[:19] if q.z + rail > z + 14]
    p.tube(wire, [2.2] * (len(wire) - 2) + [1.8, 1.8], STEEL, 12, ref=(0, 1, 0))      # its thin end sits in the piece over the rail


@draw('parents-bedroom/marge dress 1', 'parents-bedroom/marge dress 2', 'parents-bedroom/marge dress 3')
def dress(p: Prop):
    """A strapless evening dress: a shaped bust, a narrow waist with a seam, a skirt in soft folds and ribbons to hang it by."""
    top = 520

    def move(u, front, z):
        fold = 9 * max(0, min(1, (270 - z) / 800)) * sin(4.6 * pi * u + .6)
        cup = exp(-((abs(u) - .46) / .24) ** 2)
        bust = 8 * cup * max(0, 1 - abs(z - 440) / 110) * max(0, front) ** .5
        return fold + bust, (15 * cup - 6 * exp(-(u / .16) ** 2)) * max(0, (z - 455) / (top - 455))

    body = [(-622, 189, 8.5), (-625, 190, 9.5), (-598, 189, 9.8), (-594, 187.4, 8.6), (-480, 179, 8.6), (-300, 162, 8.8), (-120, 141, 9.2), (40, 122, 9.8), (140, 111, 10.4), (210, 101, 10.4),
            (262, 90, 9.6), (284, 86, 9), (288, 85, 7.6), (292, 86, 9), (330, 90, 10), (380, 97, 12), (430, 102, 13.5), (470, 103, 13.5), (506, 101, 12.6), (510, 101.6, 13.4), (top, 101, 13)]
    cloth(p, [(-606, 187, 6.5), *body, (top - 1, 99.6, 11.4), (480, 100, 11), (440, 99, 10.6)], 0, 88, move)
    hanger(p, 5, 588, 150, 38, 630)
    for side in (-1, 1):
        x = side * 62
        p.tube(curve([(x, 8, 505), (x, 9, 560), (x, 5, 588), (x, 0, 592.5), (x, -5, 588), (x, -9, 560), (x, -8, 505)], 4), 2.4, 0, 10, flat=.4, ref=(0, 1, 0))


@draw('parents-bedroom/homer shirt 1', 'parents-bedroom/homer shirt 2', 'parents-bedroom/homer shirt 3')
def shirt(p: Prop):
    """A white shirt with short sleeves: a folded collar, a buttoned placket, hems, and a tail that is longest in the middle."""
    x0, neck = -5, 318                                # the collar stands under the hook
    thick = lambda z: 9.5 + 5.5 * max(0, min(1, (z + 300) / 480))

    def move(u, front, z):
        fold = 3.4 * max(0, min(1, (220 - z) / 400)) * sin(3 * pi * u)
        return fold, 26 * abs(u) ** 3 * max(0, (-z - 250) / 125)

    chest = [(-374.5, 135, 6.8), (-375, 138, 9), (-372, 139.2, 10.4), (-352, 139.2, 10.4), (-348, 137.8, 9.2)] + [(z, w, thick(z)) for z, w in ((-240, 137), (-100, 137), (40, 138), (150, 140))]
    yoke = [tuple(q) for q in curve([(215, 141, 15), (246, 137, 14.5), (268, 126, 14), (286, 104, 13.4), (302, 74, 13), (neck, 46, 13)], 3)]
    p.stand((x0, 0, 0))
    cloth(p, [*chest, *yoke, (neck - 6, 42, 10), (neck - 30, 40, 9)], 0, 64, move)
    # The sleeves. Each ring leans a little more: the first is the seam at the shoulder, the last ones are the hem.
    for side in (-1, 1):
        rings = []
        for x, z, lean, half, t in ((117, 226, 99, 58, 8), (118, 225, 98, 59, 12.4), (121, 222, 95, 59, 13.4), (131, 206, 80, 56.5, 13.6), (142, 174, 60, 52, 13.4), (152, 140, 42, 48.6, 12.8), (158, 112, 28, 46.4, 12),
                                    (158.6, 109.5, 27, 46.2, 12), (159, 108, 27, 47, 13.2), (162, 88, 24, 46.6, 13.2), (162, 86.5, 24, 45.6, 12.2), (160.6, 95, 24, 44.4, 10.8)):
            rings.append([(side * (x + half * cos(a) * cos(radians(lean))), t * abs(sin(a)) ** .6 * (1 if sin(a) > 0 else -1) + 1.4 * (226 - z) / 140 * sin(5 * cos(a)),
                           z + half * cos(a) * sin(radians(lean))) for a in (2 * pi * k / 40 for k in range(40))])
        p.loft(rings, 0)
    # The collar goes around the neck and is folded over. Its corners hang down in front.
    rings = []
    for a in (radians(8 + 344 * k / 48) for k in range(49)):
        point = 15 * exp(-((min(a, 2 * pi - a) - .52) / .3) ** 2)
        line = soft([(0, neck - 8), (-1, neck + 26), (0, neck + 32.7), (3, neck + 32.7), (4.8, neck + 27), (9, neck + 1 - point), (7.2, neck - 1 - point), (1.6, neck + 20)],
                    [0, 3, 1.5, 1.5, 3, .8, .8, 0], 3)
        rings.append([((43 + out) * sin(a), -(14 + out) * cos(a), z) for out, z in line])
    p.loft(rings, 0)
    front = lambda z: -(thick(z) if z < 215 else 14.2 - (z - 215) * .012)
    line = [-347, -240, -100, 40, 150, 215, 248, 284, neck + 2]
    p.loft([[(x, front(z) - high, z) for x, high in ((-14, -2), (-14, .8), (-13, 1.6), (13, 1.6), (14, .8), (14, -2))] for z in line], 0)
    for z in (-270, -160, -50, 60, 170, 280):
        p.turn((0, front(z) - 1.4, z), soft([(0, 0), (6, 0), (6, 2.2), (4.4, 2.6), (3.8, 1.7), (0, 1.7)], .5, 2), ('#D9D3C2', 'ivory'), FRONT, 16)
    p.stand()
    hanger(p, x0, neck - 10, 118, 42, 380)


# ---------- the garage ----------

ZINC, NYLON, RUBBER = ('#B4B9BD', 'galvanised'), ('#ECE8DC', 'dull_plastic'), ('#3B3A3D', 'rubber')
PANELS = [690 * k for k in range(-3, 4)]                # the middles of the seven panels in a section
WHEEL = 2525                                            # the door's middle to a wheel


def section(p, number):
    """One of the four sections of the door: pressed panels, pans behind them, hinges at the joint above it, and the wheels
    that run in the tracks."""
    fields = [rect(x, 0, 602, 384, 16, 3) for x in PANELS]
    board(p, rect(0, 0, 4990, 540, 2, 3), 50, 5, 0, holes=[f(8) for f in fields])
    front = [(8, 25), *soft([(2, 25), (-2, 13), (-15, 13), (-40, 25), (-48, 25)], [4, 5, 6, 8, 0], 3)[1:], (-56, 25)]
    back = [(-56, -8), (-5, -8), *soft([(-3, -8), (3, -25), (6, -25)], [0, 4, 0], 3), (8, -25)]
    for f in fields:
        p.slab((0, -8.5, 0), f(-56), 33, 0, 0, FRONT)
        moulding(p, f, front + back, 0, faces=(-1,))
    for side in (-1, 1):                                # steel at both ends, and a wheel on its stem
        p.slab((side * 2452, 26, 0), oblong(76, 516, 6), 2.4, 1, ZINC, BACK, steps=1)
        screws(p, [(side * (2452 + dx), 27, z) for dx in (-24, 24) for z in (-190, 0, 190)], 5, ZINC, BACK)
        for z in [-225 if number == 1 else -270] + [262] * (number == 4):
            turn = EAST if side > 0 else WEST
            p.turn((side * 2490, -15, z), soft([(0, 0), (11, 0), (11, 9), (7, 12), (0, 12)], 1.5, 3), ZINC, turn, 20)
            p.turn((side * 2490, -15, z), [(0, 0), (4.4, 0), (4.4, 42), (0, 42)], ZINC, turn, 14)
            p.turn((side * (WHEEL - 5.5), -15, z), soft([(4.4, 0), (8, 0), (12.6, 1.5), (12.6, 9.5), (8, 11), (4.4, 11)], [0, 0, 2.5, 2.5, 0, 0], 3), NYLON, turn, 24)
    for high in [236] * (number < 4) + [-236] * (number > 1):       # the hinges: one half on each side of a joint
        for x in (-2440, -1725, -345, 345, 1725, 2440):
            p.slab((x, 28, high), oblong(62, 52, 8), 3, 1, ZINC, BACK, steps=1)
            for dx in (-18, 18):
                bolt(p, (x + dx, 29.4, high * .98), 5.5, ZINC, BACK)
            if high > 0:
                p.turn((x - 26, 31, 268), soft([(0, 0), (6, 0), (6, 52), (0, 52)], 1.2, 2), ZINC, EAST, 16)
    if number == 1:
        p.box((0, 0, -264), (4984, 44, 13), 5, RUBBER, steps=3)     # the seal that meets the floor
        p.box((0, 17, 107), (300, 16, 100), 3, 0, steps=3)          # a block that holds the two handles


@draw('garage/moving garage door section 1')
def section_1(p: Prop):
    """The lowest section, with the seal and the lift handles' block."""
    section(p, 1)


@draw('garage/moving garage door section 2')
def section_2(p: Prop):
    """The second section."""
    section(p, 2)


@draw('garage/moving garage door section 3')
def section_3(p: Prop):
    """The third section."""
    section(p, 3)


@draw('garage/moving garage door section 4')
def section_4(p: Prop):
    """The top section, with a second pair of wheels."""
    section(p, 4)


@draw('garage/moving garage door section 1 rib', 'garage/moving garage door section 2 rib',
      'garage/moving garage door section 3 rib', 'garage/moving garage door section 4 rib')
def rib(p: Prop):
    """A strut of folded steel that keeps a section straight, bolted to the wood between the panels."""
    line = soft([(6.5, -20), (4.5, -20), (4.5, -12), (-6.5, -9), (-6.5, 9), (4.5, 12), (4.5, 20), (6.5, 20)], [0, .8, 1.5, 3, 3, 1.5, .8, 0], 3)
    p.loft([[(x, -y, z) for y, z in line] for x in (-2380, 2380)], 0)
    for x in (-2330, -1725, -1035, -345, 345, 1035, 1725, 2330):
        for z in (-15.8, 15.8):
            p.screw((x, -4, z), 3.4, 0, BACK, slot=False)


@draw('garage/moving garage door section 1 handle')
def lift_handle(p: Prop):
    """The handle on the inside: a bent bar on two screwed feet."""
    for side in (-1, 1):
        p.slab((side * 82, -13.4, 0), oblong(36, 40, 9), 3.2, 1, 0, BACK, steps=1)
        screws(p, [(side * 82, -12, z) for z in (-13, 13)], 3.8, 0, BACK)
    bar = soft([(-82, -13), (-82, 8.5), (82, 8.5), (82, -13)], [0, 14, 14, 0], 6)
    p.tube([(x, y, 0) for x, y in bar], 6.5, 0, 14, ref=(0, 0, 1))


@draw('garage/moving garage door section 1 outside plate')
def lift_plate(p: Prop):
    """The plate on the outside: a dished grip for the fingers, a lock and four screws."""
    dish = rect(0, -4, 250, 50, 24, 8)
    board(p, rect(0, 0, 380, 98, 14, 6), 12, 2.5, 0, 3, holes=[dish(4)])
    moulding(p, dish, soft([(8, -4), (8, 5), (2, 8), (-3, 8), (-6, 4), (-10, -3), (-20, -4)], [0, 1, 3, 2, 3, 6, 0], 3), 0, 3, (-1,))
    p.slab((0, 6.5, 0), dish(-10), 3, 0, 0, FRONT)
    lip = soft([(-4.6, 23), (-8.4, 23), (-8.4, 9), (-5, 7), (-3, 10), (-3, 20)], [2, 2, 3, 1, 1, 0], 3)
    p.loft([[(x, y, z) for y, z in lip] for x in (-124, 124)], 0)                # what the fingers pull at
    screws(p, [(x, -3, z) for x in (-172, 172) for z in (-32, 32)], 5, ZINC)
    p.turn((158, -3, 0), soft([(0, 0), (12, 0), (12, 2.4), (9, 3.4), (0, 3.4)], .8, 2), ZINC, FRONT, 28)
    p.box((158, -6.5, 0), (2.4, .8, 11), 0, DARK)


# ---------- its tracks and its opener ----------

# The bend of a track, a stop for each degree: (y, z, how far it has bent), seen from the wall and the floor of the garage. It is
# tighter than the way of the wheels, because no part may grow far out of its old box. When the door stands still, no wheel is there.
BEND = [(137 - 122 * cos(radians(a)), 2231 + 122 * sin(radians(a)), radians(a)) for a in range(91)]


def channel(p, stops, side):
    """The rolled steel that holds the wheels, along stops as in BEND. side: 1 when the door is on the side of +x."""
    line = soft([(24, 10), (24, 14.5), (-4, 14.5), (-4, -14.5), (24, -14.5), (24, -10), (22, -10), (22, -12.5), (-2, -12.5), (-2, 12.5), (22, 12.5), (22, 10)],
                [.5, 3, 4, 4, 3, .5, .5, 1.5, 2.5, 2.5, 1.5, .5], 3)
    p.loft([[(side * x, y - out * cos(a), z + out * sin(a)) for x, out in line] for y, z, a in stops], 0)


def track(p, side):
    """The upright track: the channel with the start of its bend, a perforated angle, and the plate that ties it to the wall."""
    p.stand((0, -40, -1205))                    # drawn with the wall and the floor of the garage at zero
    channel(p, [(15, 0, 0), (15, 2220, 0)] + BEND[:74:8] + [BEND[73]], side)
    p.slab((side * -5, 0, 0), [(28, 0), (80, 0), (80, 2170), (28, 2170)], 2.4, 0, 0, turned(x=90, z=90))
    slots = [[(a, 70 + 80 * k + b) for a, b in oblong(8, 34, 4, 3)] for k in range(26)]
    p.slab((side * -15, 79, 0), [(-10.5, 0), (10.5, 0), (10.5, 2170), (-10.5, 2170)], 2.4, .6, 0, BACK, slots)
    plate = soft([(2, 2060), (78, 2060), (78, 2200), (106, 2350), (106, 2404), (2, 2404)], [4, 10, 60, 30, 8, 3], 4)
    p.slab((side * -6, 0, 0), plate, 3.2, .8, 0, turned(x=90, z=90), steps=1)
    p.box((side * -15, 2.6, 2262), (20, 3.2, 284), 1, 0, steps=1)               # its flange on the wall
    p.box((side * -15, 54, 1.8), (22, 50, 3.6), 1, 0, steps=1)                  # the foot on the floor
    for y, z in ((16, 2090), (58, 2090), (58, 2150), (24, 2200), (60, 2372), (88, 2380), (54, 300), (54, 1100), (54, 1900)):
        bolt(p, (side * (-7.4 if z > 2000 else -6), y, z), 6, 0, WEST if side > 0 else EAST)
    for z in (2150, 2374):
        bolt(p, (side * -16, 4, z), 6, 0, BACK)
    bolt(p, (side * -15, 56, 3.4), 5, 0, turned())


@draw('garage/garage door track west')
def track_west(p: Prop):
    """The upright track on the left, seen from the garage."""
    track(p, 1)


@draw('garage/garage door track east')
def track_east(p: Prop):
    """The upright track on the right."""
    track(p, -1)


def track_top(p, side):
    """The level track under the ceiling: the end of the bend, the long channel, and a perforated angle that carries it."""
    p.stand((0, -1315, -2385))
    channel(p, [BEND[73], BEND[80], BEND[86], BEND[90], (150, 2353, pi / 2), (2550, 2353, pi / 2)], side)
    slots = [[(190 + 78 * k + a, 2388 + b) for a, b in oblong(34, 8, 4, 3)] for k in range(30)]
    p.slab((side * -5, 0, 0), [(64, 2374), (104, 2350), (2550, 2350), (2550, 2409), (64, 2409)], 2.4, 0, 0, turned(x=90, z=90), slots)
    p.slab((side * -15, 1307, 2408), [(-10.5, -1243), (10.5, -1243), (10.5, 1243), (-10.5, 1243)], 2.4, .6, 0)
    p.box((side * 10, 2538, 2353), (20, 14, 22), 4, RUBBER)                 # what stops the last wheel
    for y in (400, 1300, 2200):
        bolt(p, (side * -6.4, y, 2358), 6, 0, WEST if side > 0 else EAST)


@draw('garage/garage door track west top')
def track_west_top(p: Prop):
    """The level track on the left."""
    track_top(p, 1)


@draw('garage/garage door track east top')
def track_east_top(p: Prop):
    """The level track on the right."""
    track_top(p, -1)


@draw('garage/garage door track west hanger', 'garage/garage door track east hanger', 'garage/garage door opener hanger')
def strap(p: Prop):
    """A bent strap that holds a thing to the ceiling, with a bolt in each leg."""
    x, y, z = p.hi
    p.box((0, 0, z - 1.6), (2 * x, 2 * y, 3.2), 1, 0, steps=1)
    p.box((0, 0, 0), (3.4, 2 * y - 6, 2 * z), 1, 0, steps=1)
    for side in (-1, 1):
        bolt(p, (side * x * .58, 0, z - 3), 3.6, 0, turned(x=180))
    bolt(p, (1.6, 0, -z * .3), 4.4, 0, EAST)


@draw('garage/garage door opener rail')
def opener_rail(p: Prop):
    """The rail between the wall and the motor, with the chain that runs along both of its sides around a wheel at the end."""
    line = soft([(-15, 12.5), (-15, 9.5), (-2, 8), (-2, -9.5), (-8, -10), (-8, -12.5), (8, -12.5), (8, -10), (2, -9.5), (2, 8), (15, 9.5), (15, 12.5)],
                [.8, .8, 2, 2, .8, .8, .8, .8, 2, 2, .8, .8], 3)
    p.loft([[(x, y, z) for x, z in line] for y in (-1250, 1230)], 0)
    ends = [(9.5 * cos(pi * k / 8), -1212 - 9.5 * sin(pi * k / 8), -1) for k in range(9)]
    p.tube([(9.5, 1225, -1), *ends, (-9.5, 1225, -1)], 2.6, DARK, 10, ref=(0, 0, 1))
    p.turn((0, -1212, -1), soft([(0, -4), (12, -4), (12, -2.4), (8, -1.4), (8, 1.4), (12, 2.4), (12, 4), (0, 4)], [0, .6, .6, 1, 1, .6, .6, 0], 2), ZINC, n=28)


@draw('garage/garage door opener bracket')
def opener_bracket(p: Prop):
    """What holds the rail to the wall above the door: a bolted plate with two ears and a pin."""
    p.slab((0, -28, 0), oblong(120, 80, 8), 4, 1.2, 0, FRONT, steps=1)
    for x in (-46, 46):
        for z in (-26, 26):
            bolt(p, (x, -26, z), 6, 0, BACK)
    for side in (-1, 1):
        p.slab((side * 21, 0, 0), soft([(-28, -32), (12, -30), (30, -20), (30, -2), (12, 10), (-28, 30)], [2, 10, 10, 10, 14, 2], 4), 4, 1.2, 0, turned(x=90, z=90), steps=1)
        p.turn((side * 23, 16, -11), soft([(0, 0), (8, 0), (8, 4), (5, 5), (0, 5)], 1, 2), ZINC, EAST if side > 0 else WEST, 20)
    p.tube([(-22, 16, -11), (22, 16, -11)], 4.5, ZINC, 12)


@draw('garage/garage door opener motor')
def opener_motor(p: Prop):
    """The motor under the ceiling: a moulded hood, a lamp behind a frosted lens at either end, slots, and a round button."""
    hood, lens = 0, ('#F3EAD0', 'dull_plastic')
    p.stack((0, 0, 0), [(-78, 316, 296, 30), (-60, 344, 316, 34), (40, 348, 320, 34), (78, 330, 306, 30), (90, 316, 292, 24)], hood, 7)
    for end in (-1, 1):
        p.stack((0, end * 158, 0), [(-84, 268, 104, 34), (-66, 300, 132, 40), (18, 308, 140, 42), (34, 296, 128, 38)], lens, 7)
        p.stack((0, end * 156, 0), [(28, 318, 146, 40), (84, 318, 146, 36)], hood, 5)
    for k in range(7):                          # slots for the air
        p.stack((-66 + 22 * k, -4, -86), [(-1, 9, 116, 4.4), (4, 11, 118, 5)], DARK, 0)
        p.box((-77 + 22 * k, -4, -84), (5, 124, 9), 2, hood)
    p.box((77, -4, -84), (5, 124, 9), 2, hood)
    p.turn((116, 22, -76), soft([(0, 0), (17, 0), (17, 5), (13, 6), (12, 3.4), (0, 3.4)], [0, 0, 1.6, 1.6, 1, 0], 3), DARK, turned(x=180), 28)
    p.turn((116, 22, -79), soft([(0, 0), (10.4, 0), (10.4, 6), (0, 7)], 2, 3), ('#D9443F', 'plastic'), turned(x=180), 28)
    p.ball((116, -30, -78), (5, 5, 5), ('#8FD06A', 'glass'), 14)


@draw('garage/garage door opener')
def button_box(p: Prop):
    """The box of the button on the wall. The plate in front of it hides it."""
    p.slab((0, 0, 60), oblong(76, 116, 16), 8, 1, 0, turned(x=90, z=90), steps=1)


@draw('garage/garage door button plate')
def button_plate(p: Prop):
    """A moulded plate with a rounded edge, a collar around the button, an arrow up and one down, and two screws."""
    p.stand(turn=turned(z=90))
    board(p, rect(0, 0, 84, 124, 12, 6), 16, 5, 0)
    p.turn((0, -8, 0), soft([(20.6, -.5), (28, -.5), (28, 1), (25.6, 2.4), (22.4, 2.4), (20.6, 1), (20.6, -.5)], [0, 0, 1, 1.4, 1.4, 1, 0], 3), ('#C9CDD2', 'chrome'), FRONT, 48)
    for side in (-1, 1):
        p.slab((0, -8.2, side * 39), soft([(-7, -4 * side), (7, -4 * side), (0, 6 * side)], 1.4, 3, closed=True), 1.4, .4, ('#9A9FA6', 'dull_plastic'), FRONT)
    screws(p, [(0, -8, z) for z in (-53, 53)], 3.6, ZINC)


@draw('garage/moving garage door button')
def door_button(p: Prop):
    """A round push button with a dished face."""
    p.turn((0, 0, 0), soft([(0, -7), (20, -7), (20, 5.4), (17.4, 7), (14.6, 6.6), (8, 5), (0, 4.6)], [0, 0, 2, 1.6, 2, 6, 0], 4), 0, EAST, 44)
