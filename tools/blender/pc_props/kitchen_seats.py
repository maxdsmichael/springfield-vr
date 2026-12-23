"""The chairs of the kitchen, the two high chairs, and what hangs from the kitchen ceiling."""
from math import cos, exp, pi, radians, sin, sqrt, tau

from mathutils import Vector

from . import draw
from .kit import Prop, arc, curve, soft, turned

BRASS = ('#E2A83A', 'brass')
RUBBER = ('#3A2417', 'rubber')
BACK = turned(x=-90)                       # what is drawn flat stands up and looks at +y


def block(w, d, r, k=6, m=6):
    """The outline of a soft oblong, with points along the straight sides too, so that a skin over it can bend."""
    corners = [arc((x * (w / 2 - r), y * (d / 2 - r)), r, a, a + 90, k) for x, y, a in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270))]
    out = []
    for i, corner in enumerate(corners):
        a, b = Vector(corner[-1]), Vector(corners[(i + 1) % 4][0])
        out += corner + [tuple(a.lerp(b, j / m)) for j in range(1, m)]
    return out


def grow(line, by):
    """A closed outline (anticlockwise) that lies `by` further out."""
    points, out = [Vector(q) for q in line], []
    for i, q in enumerate(points):
        way = (q - points[i - 1]).normalized() + (points[(i + 1) % len(points)] - q).normalized()
        way *= 2 / max(way.length_squared, 1.2)               # a sharp corner moves further than a side
        out.append((q.x + way.y * by, q.y - way.x * by))
    return out


def skin(p, line, levels, paint, put=lambda a, b, h: (a, b, h)):
    """A body with one outline and soft edges: a cushion, a board, a seat. levels: (how far out, height) from the bottom up,
    and a third number for the rings that close the middle: their share of the size. put: where a point goes."""
    p.loft([[put(a * share, b * share, h) for a, b in grow(line, out)] for out, h, share in ((*level, 1)[:3] for level in levels)], paint)


def cord(p, line, out, h, thick, paint, put, up):
    """Piping: a closed cord along the same outline."""
    p.tube([put(a, b, h) for a, b in grow(line, out)], thick, paint, 10, closed=True, ref=up)


def rod(p, path, r, paint, n=None):
    """A round stick with domed ends."""
    path, ends = [Vector(q) for q in path], []
    for a, b in ((path[0], path[1]), (path[-1], path[-2])):
        way = (b - a).normalized()
        ends.append([(a + way * r * (1 - cos(t)), r * sin(t)) for t in (.25, .6, .95, 1.3)])
    p.tube([q for q, _ in ends[0]] + path[1:-1] + [q for q, _ in reversed(ends[1])],
           [x for _, x in ends[0]] + [r] * (len(path) - 2) + [x for _, x in reversed(ends[1])], paint, n)


def spindle(p, a, b, marks, paint, n=18):
    """A turned leg from a to b. marks: (height, radius)."""
    a, b = Vector(a), Vector(b)
    p.tube([a.lerp(b, (z - a.z) / (b.z - a.z)) for z, _ in marks], [r for _, r in marks], paint, n)


CHAIRS = {'chair south': 198.4, 'chair west': 99.7, 'chair east': -91.5, 'chair north': -12.6}
# Where the printed back has its nails: the share of its width and of its height.
NAILS = [(.072, .93), (.944, .948), (.072, .06), (.941, .073), (.241, .955), (.425, .96), (.607, .969), (.772, .964), (.237, .038), (.407, .028),
         (.587, .041), (.776, .045), (.039, .731), (.037, .554), (.063, .403), (.076, .229), (.934, .767), (.946, .6), (.973, .45), (.971, .27)]


@draw('kitchen/chair south', 'kitchen/chair west', 'kitchen/chair east', 'kitchen/chair north')
def kitchen_chair(p: Prop):
    """Two vinyl cushions with piping on a frame of thick bent wood. The printed back keeps its picture, and gets real nails."""
    vinyl, wood, print_ = '#994F00', '#FDAE74', ''
    shell = ('#BA5409', 'vinyl')
    turn = turned(z=CHAIRS[p.prop['name']])
    lo, hi = p.stand(turn=turn)
    straight = turn.inverted()
    rest = [q for q in (straight @ q for q in p.pieces[0].points) if q.z > 700]       # the backrest is not quite above the seat
    left, right, plane = min(q.x for q in rest), max(q.x for q in rest), max(q.y for q in rest)
    mid, middle, w = (lo.x + hi.x) / 2, (left + right) / 2, hi.x - lo.x

    # The frame: an arch on each side, and two rods that carry the back.
    for side in (-1, 1):
        x, a, b = mid + side * w * .345, lo.y + 32, hi.y - 67
        p.tube(soft([(x, a, 5), (x, a, 17), (x, a + 32, 318), (x, b - 32, 318), (x, b, 17), (x, b, 5)], [0, 12, 100, 100, 12, 0], 10), 30.5, wood, 32)
        for y in (a, b):
            p.turn((x, y, 0), [(0, 0), (21, 0), (24.5, 2), (25.5, 7), (0, 7)], RUBBER, n=28)
        for y in (a + 128, b - 128):
            p.screw((x, y, 288), 8, BRASS, turned(x=180))
        x = middle + side * w * .212
        rod(p, soft([(x, hi.y - 178, 320), (x, hi.y - 27, 320), (x, hi.y - 27, 693.4)], 92, 9), 26.8, wood, 30)
        for z in (612, 664):
            p.turn((x, hi.y - 1.8, z), [(12, 0), (12, 1.4), (10.4, 2.4)], BRASS, BACK, 20)
            p.screw((x, hi.y - .2, z), 8.5, BRASS, BACK)

    # The seat: a board, and a cushion that is a little hollow where one sits.
    y0, d = (lo.y + hi.y) / 2 - 16, hi.y - lo.y - 110

    def seat(a, b, h):
        hollow = 9 * max(0, 1 - (2 * a / w) ** 2) * sqrt(max(0, 1 - (2 * b / d) ** 2)) if h > 425 else 0
        return mid + a, y0 + b, h - hollow
    skin(p, block(w - 22, d - 22, 30, m=2), [(-7, 347), (-4, 347), (-1, 348.4), (0, 351), (0, 357), (-4, 360)], wood, seat)
    line = block(w - 7, d - 7, 37, m=8)
    skin(p, line, [(-12, 358), (-3, 359.5), (-.5, 364), (1, 378), (1.5, 393), (.5, 408), (-1.5, 416), (-3.5, 422), (-8.5, 429), (-17, 433.5), (-28, 436),
                   (-22, 436.6, .8), (-22, 436.8, .58), (-22, 437, .34), (-22, 437, .12)], vinyl, seat)
    line = block(w - 7, d - 7, 37, m=2)
    cord(p, line, .5, 362.5, 3.4, vinyl, seat, (0, 0, 1))
    cord(p, line, -1, 418.5, 3.4, vinyl, seat, (0, 0, 1))

    # The back: a cushion in front, the printed board behind, and dark piping between them.
    put = lambda a, b, h: (middle + a, plane - 14 - h, 722.2 + b)
    line = block(right - left - 5, 271, 31, m=5)
    skin(p, line, [(-9, 0), (-2, 1.5), (0, 6), (1, 22), (.5, 36), (-1.5, 43), (-4, 49), (-9.5, 54), (-19, 57),
                   (-26, 58.4, .92), (-26, 59.6, .7), (-26, 60.2, .4), (-26, 60.4, .12)], vinyl, put)
    line = block(right - left - 5, 271, 31, m=2)
    cord(p, line, -.5, 44.5, 3.4, vinyl, put, (0, 1, 0))
    cord(p, line, .5, .6, 3.8, RUBBER, put, (0, 1, 0))
    skin(p, line, [(-7, 1), (-1, .4), (0, -4), (-.5, -7), (-2.5, -10.6), (-5.5, -13), (-9, -13.7), (-13, -13.7)], shell, put)
    p.keep(print_, where=lambda c: (straight @ c).y > plane - 1.5)
    for u, v in NAILS:
        r = 9.4 if (u < .1 or u > .9) and (v < .1 or v > .9) else 8
        p.turn((middle - 1.4 + (u - .5) * (right - left - 36), plane - .4, 598 + v * 249), [(r, 0), (r * .97, 1.2), (r * .8, 2.8), (r * .45, 4.1), (0, 4.6)], BRASS, BACK, 16)


# A carved heart, 72 wide.
HEART = [*arc((0, -24), 8, -136.6, -43.4, 5), *arc((17, 10), 19, -43.4, 153, 13), *arc((-17, 10), 19, 27, 223.4, 13)]


@draw('kitchen/high chair')
def high_chair(p: Prop):
    """A wooden high chair: turned legs in rubber boots, a saddle seat, a bowed back with a carved heart, and a tray that
    swings up on two big hubs."""
    wood, boots = '#93321A', '#BA5DB4'
    turn = turned(z=26.2)
    p.stand(turn @ Vector((4, 0, 0)), turn)                     # it looks at -y, and x = 0 is its middle
    boot = [(0, 0), (14, 0), (16.6, 1.6), (17, 6), (15.6, 8), (15.6, 10), (16.4, 12), (15.2, 28), (16, 31), (16, 35), (14.4, 37.6), (10, 37.6)]
    leg = [(24, 10.4), (60, 11), (110, 12.4), (142, 12.8), (145, 14.8), (149, 15.6), (153, 14.8), (156, 13), (174, 13), (177, 14.8), (181, 15.6), (185, 14.8), (188, 12.8),
           (240, 13.6), (300, 13.4), (370, 12), (436, 10.8)]
    post = [(10.8, 428), (15.5, 483), (17, 486), (16, 490), (12.2, 493), (11.6, 500), (12.6, 560), (12.8, 600), (11.8, 660), (11.4, 680), (14, 683), (15.6, 687), (14.2, 691), (12, 694), (12, 712)]
    hub = [(0, 0), (30, 0), (33, 1.4), (34.2, 5), (34.2, 10), (32.6, 13.4), (28.5, 15), (23.5, 15), (22, 12.8), (20, 12.8), (18.5, 15), (13, 16), (0, 16)]

    for side in (-1, 1):
        for a, b in (((148, -130), (127, -112)), ((146, 170), (131.5, 152))):
            p.turn((side * a[0], a[1], 0), boot, boots, n=24)
            spindle(p, (side * a[0], a[1], 24), (side * b[0], b[1], 436), leg, wood, 20)
        # The posts of the back go on above the seat, up to a bead under the headboard.
        p.turn((side * 131.5, 152, 0), post, wood, n=20)
        # The hub of the tray, its bolt, and the arm.
        out = turned(y=side * 90)
        p.turn((side * 141, 156, 601), hub, wood, out, 40)
        p.turn((side * 156.4, 156, 601), [(10.5, 0), (10.5, 1.6), (8.6, 4), (5, 5.4), (0, 5.8)], BRASS, out, 20)
        p.turn((side * 120.6, 152, 601), [(8, 0), (8, 1.8), (6, 3.6), (0, 4.6)], BRASS, turned(y=-side * 90), 16)
        arm = ((140, 148.6, 15, 33), (112, 148.4, 14, 28), (60, 147.4, 14, 25), (10, 145, 17, 26), (-16, 141.5, 22, 28), (-34, 139, 25, 29), (-60, 139, 25, 29))
        p.loft([[(side * (x + a), y, 603 + b) for a, b in block(wide, high, 6.5, 4, 1)] for y, x, wide, high in arm], wood)
        # The dowels between the legs, thick in the middle, and the pin of the footrest.
        p.tube([(side * 140.4, -123 + 286 * t, 165) for t in (0, .12, .3, .5, .7, .88, 1)], [6, 6.6, 7.8, 8.4, 7.8, 6.6, 6], wood, 12)
        rod(p, [(side * 110, -119, 278.5), (side * 130, -119, 278.5), (side * 158, -119, 278.5)], 7.6, wood, 16)
    for y in (-123, 163):
        p.tube([(140 * t, y, 165) for t in (-1, -.76, -.4, 0, .4, .76, 1)], [6, 6.6, 7.8, 8.4, 7.8, 6.6, 6], wood, 12)

    # The seat, hollowed for two thighs.
    def saddle(a, b, h):
        deep = 11 * exp(-((abs(a) - 62) / 44) ** 2) / (1 + exp((b - 62) / 17)) if h > 474 else 0
        return a, 2.5 + b, h - deep * min(1, (h - 474) / 8)
    skin(p, block(310, 299, 48, 8, 11), [(-10, 428), (-6, 428), (-2, 430), (0, 434), (0, 452), (0, 472), (-1, 477.6), (-3.6, 481.8), (-7.6, 484), (-13, 484.6),
                                         *((-26, 484.6, share) for share in (1, .86, .7, .54, .38, .2, .02))], wood, saddle)

    # The headboard: an arch above and an arch below, and a routed line that follows the edge.
    rows, ends = [], [142 - 9 * (1 - cos(t)) for t in (.15, .6, 1.05, pi / 2)]
    arch = lambda x, inside: 784 + sqrt((166 - inside) ** 2 - x * x)
    under = lambda x, inside: 576.4 + sqrt((177.6 + inside) ** 2 - x * x)
    for x in [-x for x in ends] + [-127.5, -124, -120.5, -114, -108] + [-100 + 200 * i / 14 for i in range(15)] + [108, 114, 120.5, 124, 127.5] + ends[::-1]:
        edge = sqrt(1 - (1 - min(1, (142 - abs(x)) / 9)) ** 2)
        flare = min(1, max(0, (abs(x) - 104) / 15))
        low = under(x, 0) + (689 - under(x, 0)) * flare * flare * (3 - 2 * flare)
        top, t = arch(x, 0) - 9 * (1 - edge), 4.5 + 8.5 * edge
        r, back = t * .72, 161 - 9 * (x / 142) ** 2
        inner = [under(x, d) for d in (15, 18, 21.5)], [arch(x, d) for d in (21.5, 18, 15)]
        z = [*inner[0], *(inner[0][-1] + (inner[1][0] - inner[0][-1]) * k / 4 for k in (1, 2, 3)), *inner[1]]
        dent = [0, 3.4, .8, .8, .8, .8, .8, 3.4, 0]
        side = 142 - abs(x)
        front = [(back - t + (0 if side < 15 else 3.4 if side < 20 and d else d), h) for h, d in zip(z, dent)]
        ring = [(back + a, b) for a, b in arc((t - r, low + r), r, 0, -90, 3) + arc((r - t, low + r), r, -90, -180, 3)] + front
        ring += [(back + a, b) for a, b in arc((r - t, top - r), r, 180, 90, 3) + arc((t - r, top - r), r, 90, 0, 3)]
        rows.append([(x, y, h) for y, h in ring])
    p.loft(rows, wood)
    skin(p, HEART, [(0, -2), (0, 3), (-1.2, 5.2), (-3.6, 6.8), (-7, 7.8), (-7, 8.6, .7), (-7, 9, .35)], wood, lambda a, b, h: (a, 149 - h, 852 + b))

    # The tray: a raised lip around a flat top, and room for a tummy.
    ear = lambda x: arc((x, -42), 18, 0, 180, 10)
    line = soft([*arc((0, -17.4), 227, -114, -66, 10), (157, -188), *ear(139), (121, -68), *arc((0, 143.4), 232, -65, -115, 10), (-121, -68),
                 *ear(-139), (-157, -188)],
                [0] * 11 + [66] + [0] * 11 + [20] + [0] * 11 + [20] + [0] * 11 + [66], 7, closed=True)
    skin(p, line, [(-8, 588), (-5, 588), (-1.4, 590), (0, 594), (0, 613), (-1, 619), (-3.2, 623), (-6, 624.2), (-8.4, 622.6), (-10.4, 619.8), (-12.6, 619), (-15, 619)], wood)

    # The footrest, with ribs against slipping.
    line = soft([(-123, -82), (-123, -204), (123, -204), (123, -82)], [18, 34, 34, 18], 6, closed=True)
    skin(p, line, [(-7, 269), (-3.6, 269), (-.6, 272), (0, 277), (-.6, 283), (-3.4, 287.6), (-7.6, 289.2), (-10.6, 289.2)], wood)
    for y in (-184, -168, -152):
        rod(p, [(-84, y, 288.4), (0, y, 288.4), (84, y, 288.4)], 3.4, wood, 10)


@draw('high_chair')
def pink_high_chair(p: Prop):
    """A nursery chair: an arched back with a rim and a puffy star, scooped arm panels, a piped cushion, and an oval tray
    that is clamped to the arms."""
    deep, light, cream, gold = '#E06471', '#FF97A4', '#FFF0CA', '#FFCB36'
    soft_cream, piping = (cream, 'vinyl'), (light, 'vinyl')
    for x in (-1, 1):
        for y in (-1, 1):
            foot, top = Vector((x * 199.5, 52 + y * 194.7, 0)), Vector((x * 152, 55 + y * 126, 547))
            p.turn(foot, [(0, 0), (17, 0), (21, 1.6), (22.6, 6), (22.4, 20), (21, 23.6), (17, 24.6)], cream, n=28)
            beads = [(268, 23), (272, 27), (277, 28.6), (283, 27), (288, 23), (314, 23), (318, 26.6), (322, 27.4), (326, 26)] if y < 0 else []       # they hold the footrest
            spindle(p, foot, top, [(12, 16), (28, 17.4), (60, 18.4), (170, 21.4), (262, 23), *beads, (330, 22.8),
                                   (400, 21.4), (468, 20), (473, 23), (478, 27), (484, 28.4), (490, 27), (494, 24.4), (520, 24.4)], deep, 26)

    # The footrest: the front legs go through it.
    skin(p, soft([(-190, -86), (-190, -218), (190, -218), (190, -86)], [34, 46, 46, 34], 7, closed=True),
         [(-13, 290), (-9, 290), (-4, 290.8), (-1, 293.6), (0, 298), (0, 306), (-1, 311), (-4, 314), (-9, 315), (-13, 315)], light)
    for y in (-196, -178, -160):
        rod(p, [(-96, y, 314.4), (0, y, 314.4), (96, y, 314.4)], 3.8, cream, 10)

    # The seat board, and the cushion on it.
    seat = lambda a, b, h: (a, 38.5 + b, h)
    skin(p, block(386, 341, 26), [(-16, 503), (-12, 503), (-5, 504), (-1.2, 507.6), (0, 513), (0, 537), (-1.2, 542.4), (-5, 546), (-12, 547)], deep, seat)
    put = lambda a, b, h: (a, 15.5 + b, h - (0 if h < 570 else 5 * exp(-(a * a + b * b) / 5500)))
    line = block(300, 281, 32, 6, 8)
    skin(p, line, [(-12, 545), (-3, 547), (0, 553), (1, 562), (0, 571), (-3, 577.4), (-9, 583), (-18, 587.4), (-30, 590),
                   (-30, 591.4, .84), (-30, 592, .66), (-30, 592, .48), (-30, 592, .3), (-30, 592, .12)], soft_cream, put)
    line = block(300, 281, 32, 6, 2)
    cord(p, line, -.6, 551, 3.6, piping, put, (0, 0, 1))
    cord(p, line, -.8, 572.6, 3.6, piping, put, (0, 0, 1))

    # The arms: panels with a scoop for the elbow and a routed line.
    top = [(y, 687 + 6 * (1 - cos(pi * min(1, max(0, (y - 60) / 90)))) - 17 * exp(-((y - 48) / 56) ** 2)) for y in [178, *range(150, -80, -12)]]
    line = soft([(-175, 534), (178, 534), *top, (-175, 687)], [52] + [0] * (len(top) + 1) + [48], 8, closed=True)
    half = [(0, 6), (-1.4, 10.6), (-4.8, 14.2), (-9.4, 16), (-14, 16), (-16, 14.6), (-18, 13.4), (-20, 14.6), (-22, 16), (-25, 16)]
    for side in (-1, 1):
        skin(p, line, [(out, -h) for out, h in half[::-1]] + half, light, lambda a, b, h: (side * 172 + h, a, b))

    # The back: a thick round rim, a panel in front, a panel behind, and the star.
    line = arc((-167, 536), 30, 180, 270, 6) + arc((167, 536), 30, -90, 0, 6) + [(197 * cos(radians(t)), 890 + 135 * sin(radians(t))) for t in range(0, 181, 6)]
    put = lambda a, b, h: (a, h, b)
    rim = ((-24, 170), (-22, 163.6), (-17, 160.4), (-11, 160), (-5, 161.6), (-1.3, 165.6), (0, 171), (0, 203), (-1.3, 208.4), (-5, 212.4), (-11, 214), (-17, 213.6), (-22, 210.4), (-24, 204))
    p.loft([[put(*q, y) for q in grow(line, out)] for out, y in rim], deep, closed=True)
    skin(p, line, [(-23, 200), (-23.4, 172), (-25, 168.6), (-27.4, 167.4), (-29.4, 167.4)], light, put)
    skin(p, line, [(-23, 174), (-23.4, 202), (-25, 205.4), (-27.4, 206.6), (-29.4, 206.6)], light, put)
    star = soft([((46, 96)[i % 2] * sin(pi * i / 5), -(46, 96)[i % 2] * cos(pi * i / 5)) for i in range(10)], [13, 8] * 5, 4, closed=True)
    skin(p, star, [(0, 0), (0, 4), (-1, 6.6), (-1, 9, .94), (-1, 11, .84), (-1, 13, .64), (-1, 14.2, .38), (-1, 14.6, .12)], gold, lambda a, b, h: (a, 167 - h, 882 + b))

    # The tray: an oval dish with a rolled lip. Two clamps hold it on the arms.
    p.turn((0, -177, 0), [(0, 685), (214, 685), (226, 687), (235, 692), (240, 700), (241, 710), (239, 716), (239.6, 722), (239, 728), (235, 733), (229, 734.6), (223, 733),
                          (218.6, 728.6), (214, 722.6), (207, 720), (0, 720)], cream, n=64, oval=(1, .615))
    for side in (-1, 1):
        p.stack((side * 172, -118, 0), [(660, 46, 66, 14), (692, 46, 66, 14)], deep, 7)
        out = turned(y=side * 90)
        p.turn((side * 193, -118, 675), [(5.4, 0), (5.4, 5), (11, 6), (13.4, 8.6), (13.4, 14), (11.4, 16.6), (7, 17.6), (0, 17.6)], gold, out, 24)


@draw('kitchen/hanging lamp')
def hanging_lamp(p: Prop):
    """A milk glass bowl under an enamelled dome. The dome is a piece of its own, and all of it glows when the lamp is lit.
    So it keeps its one paint, and the brass parts belong to the bowl."""
    glass, enamel = '#FFFBD0', ''
    p.moving = ''
    p.turn((0, 0, 0), [(0, 4), (20, 4.4), (50, 9), (80, 15), (108, 22), (132, 30.6), (150, 40), (155, 44.6), (157, 48), (161, 50), (166, 53), (176, 63.4), (183, 74), (187, 82),
                       (188.6, 86), (191.6, 88), (192.4, 92), (193.6, 100), (194.6, 112), (194, 116), (191.6, 117), (189.6, 115), (186, 96), (176, 74), (150, 50), (106, 29),
                       (48, 15), (0, 10)], glass, n=72)
    p.turn((0, 0, 0), [(0, -5), (4.4, -4.4), (8.6, -2), (10.6, 1), (10.4, 3), (8.6, 4), (18, 3.6), (22.4, 4.6), (23, 6.6), (20, 9), (0, 9)], BRASS, n=32)
    p.turn((0, 0, 0), [(189, 98), (190, 91), (192.6, 88.6), (197, 88), (205, 89.4), (209.6, 91.6), (211, 94.6), (210, 99.4), (189, 98)], BRASS, n=72)
    p.moving = 'shade'
    rim = [(186, 100), (212, 98.4), (232, 97), (242, 98.6), (248, 102.4), (250, 108), (249, 114), (245, 118.6), (238.6, 120.8), (231, 120), (225.6, 119), (223.6, 121.6)]
    dome = [(222.4, 130), (219.6, 146), (215.4, 160), (213, 166), (214.4, 169.6), (213.6, 173.6), (210, 176.4), (205.4, 177.6), (202.4, 180.6), (197, 192), (188, 205), (175, 219),
            (159, 232), (139, 244.4), (117, 254.6), (95, 262.4), (75, 267.6), (58, 270.4)]
    collar = [(55, 272), (54, 276), (51, 279), (46, 280.4), (40, 281), (37, 284), (35.6, 296), (33, 309), (30, 318), (30, 321), (33.6, 322.4), (34.6, 326), (34.6, 332), (32.6, 335.4),
              (27, 337), (20, 338), (17, 341)]
    canopy = [(17, 688), (22, 689.6), (27, 691), (29, 694), (29, 700), (32, 704.4), (42, 709), (58, 713), (78, 717.4), (95, 721.6), (106, 725), (110.4, 728), (111, 731), (109, 733), (0, 733)]
    p.turn((0, 0, 0), rim + dome + collar + canopy, enamel, n=72)


def bowl(p, side, stakes, strands, rim, cane, dark, wrap):
    """A woven basket around the axis. side: (radius, height) from its foot up to the rim. Each strand goes over one stake
    and under the next. rim: radius and height of the middle of the wrapped hoop."""
    line = [Vector(q) for q in curve(side, 8)]
    far = [0]
    for a, b in zip(line, line[1:]):
        far.append(far[-1] + (b - a).length)

    def at(share, turn, out):
        want = share * far[-1]
        i = next(i for i in range(1, len(far)) if far[i] >= want - 1e-6)
        a, b = line[i - 1], line[i]
        way, q = (b - a).normalized(), a.lerp(b, (want - far[i - 1]) / (far[i] - far[i - 1]))
        r = q.x + way.y * out
        return r * cos(turn), r * sin(turn), q.y - way.x * out

    rings, step = [], pi / stakes
    for j in range(strands):
        for share, out, wave in ((0, -3.4, 0), (.24, 0, 2.6), (.76, 0, 2.6)):
            rings.append([at((j + share) / strands, i * step, out + (0 if i % 2 else wave * (-1) ** (i // 2 + j))) for i in range(2 * stakes)])
    rings.append([at(1, i * step, -3.4) for i in range(2 * stakes)])
    p.loft(rings, cane, caps=False)
    half = min(.3 * step, 5 / side[-1][0])
    for i in range(0, 2 * stakes, 2):
        p.sheet([[at(j / strands, i * step + a, out) for a, out in ((-half, -2.8), (0, 1.4), (half, -2.8))] for j in range(strands + 1)], dark)

    # The foot, and the smooth inside.
    r, z = side[0]
    p.turn((0, 0, 0), [(0, z - 3), (r * .66, z - 3.4), (r * .7, z - 8), (r * .84, z - 11), (r - 1, z - 9.6), (r + 3, z - 3), (r + 1, z + 5), (0, z + 6)], cane, n=stakes + 4)
    p.turn((0, 0, 0), [(a - 4, b + 5) for a, b in side[::-1]] + [(0, z + 7)], cane, n=stakes + 8)

    # The hoop, wrapped with cane. Each point of its section: where it is, and where it looks.
    n, (r, z) = 3 * round(rim[0] * tau / 25), rim
    section = [(-5, -11, -.6, -.8), (3, -13, .3, -1), (6, -8, .8, -.6), (6.6, 3, 1, .1), (4, 11, .6, .8), (-2, 13, -.3, 1), (-6, 5, -1, .2)]
    rings = []
    for i in range(n):
        out = (-2, 1.1, 1.1)[i % 3]
        turns = [tau * (i + m / 2.3) / n for m in range(len(section))]
        rings.append([((r + a + u * out) * cos(t), (r + a + u * out) * sin(t), z + b + v * out) for t, (a, b, u, v) in zip(turns, section)])
    p.loft(rings, wrap, closed=True)


def link(p, at, along, across, long, r, wire, paint):
    """One long link of a chain, or a ring."""
    at, along, across = Vector(at), Vector(along).normalized(), Vector(across).normalized()
    half = [(along * (long + r * cos(t)) + across * r * sin(t)) for t in (-1.15, -.4, .4, 1.15)]
    p.tube([at + q for q in half] + [at - q for q in half], wire, paint, 5, closed=True, ref=along.cross(across))


def grown(p, at, turn, profile, paint, n=12, shape=lambda t: 1):
    """A fruit: rings (radius, height) around its core, with 0 in the middle of its body. shape: how far it swells at each
    angle."""
    p.loft([[Vector(at) + turn @ Vector((r * shape(t) * cos(t), r * shape(t) * sin(t), z)) for t in (tau * i / n for i in range(n))] for r, z in profile], paint)


@draw('kitchen/hanging fruit basket')
def fruit_basket(p: Prop):
    """Three woven baskets on chains, with garlic, pears, an apple, an orange, peaches, bananas and cucumbers."""
    cane, wrap, iron, dark, bark = '#994F00', '#A9C219', '#000000', ('#6B3408', 'wicker'), ('#6B3408', 'bark')
    white, green, red, orange, peach, yellow = '#FFFBD0', '#45CE18', '#E75801', '#FF8600', '#FF964B', '#EBCF61'
    p.stand((2, 0, 0))
    hoops = [(74, 442), (112, 290), (143, 131)]
    bowl(p, [(26, 392), (44, 402), (60, 416), (70, 430), (73, 438)], 16, 5, hoops[0], cane, dark, wrap)
    bowl(p, [(34, 207), (56, 219), (78, 234), (96, 252), (107, 269), (111, 282)], 20, 7, hoops[1], cane, dark, wrap)
    bowl(p, [(50, 11), (74, 22), (98, 38), (118, 58), (132, 81), (140, 104), (142, 122)], 24, 10, hoops[2], cane, dark, wrap)

    # Four chains hang from an iron cap. A ring goes around each hoop, and the chain goes on below it.
    p.turn((0, 0, 0), [(0, 612), (11, 612.6), (15, 615), (15, 618.4), (10, 622), (6, 626), (5, 632), (0, 633)], iron, n=16)
    link(p, (0, 0, 638), (0, 0, 1), (1, 0, 0), 1, 6, 2, iron)
    p.tube([(0, 0, 663), (0, 0, 654), (0, 5.4, 650), (0, 7, 645), (0, 4.6, 640), (0, 0, 638), (0, -4.6, 640), (0, -6.6, 644.6)], 2.3, iron, 6)
    p.turn((0, 0, 0), [(0, 660), (6, 660.6), (20, 663), (25, 666), (26, 669), (0, 669)], iron, n=24)
    for quarter in range(4):
        out, side = (turned(z=quarter * 90) @ Vector(way) for way in ((1, 0, 0), (0, 1, 0)))
        start = out * 11 + Vector((0, 0, 617))
        for (r, z), links in zip(hoops, (6, 4, 4)):
            end = out * r + Vector((0, 0, z + 18))
            way = (end - start) / links
            for k in range(links):
                link(p, start + way * (k + .5), way, side if k % 2 else way.cross(side), way.length / 2 - 4, 6.2, 2.1, iron)
            link(p, out * r + Vector((0, 0, z)), (0, 0, 1), out, 9, 11, 2.3, iron)
            start = end - Vector((0, 0, 36))

    def stem(at, turn, low, high):
        p.tube([at + turn @ Vector(q) for q in ((0, 0, low), (2, 1, (low + high) / 2), (3, 2, high))], [1.9, 1.5, 2.5], bark, 5)

    # Garlic on top.
    for x, y, z, turn in ((-30, -5, 455, turned(-10, -12)), (16, -32, 454, turned(16, 10)), (24, 25, 456, turned(-14, 14))):
        bulb = [(4, -18), (17, -19), (26, -12), (29, -2), (26.4, 9), (17, 18), (9, 25), (6, 33), (5.4, 41), (3, 42)]
        grown(p, (x, y, z), turn, bulb, white, 14, lambda t: 1 + .05 * cos(7 * t))

    # Pears, peaches, an apple and an orange.
    pear = [(5, -19), (16, -20), (24.5, -12), (27.4, 0), (25.6, 12), (19.4, 24), (14.4, 35), (12, 43), (7.6, 48.6), (2.6, 49)]
    for x, y, z, turn in ((-27, -6, 292, turned(4, -8)), (25, -68, 283, turned(18, 12)), (18, -14, 290, turned(-14, 20)), (-22, -67, 283, turned(14, -16)),
                          (-68, -30, 283, turned(6, -24))):
        grown(p, (x, y, z), turn, pear, green)
        stem(Vector((x, y, z)), turn, 47, 62)
    globe = [(5, -31), (18, -30.4), (29, -21), (34, -6), (34, 8), (29, 22), (18, 31), (7, 32.4), (2, 29)]
    for x, y, z, turn, paint in ((66, -30, 286, turned(8, 14), red), (-9, 69, 286, turned(-14, 4), orange)):
        grown(p, (x, y, z), turn, globe, paint, 14)
        stem(Vector((x, y, z)), turn, 28, 44)
    cleft = lambda t: 1 - .1 * exp(-(min(t, tau - t) / .3) ** 2)
    for x, y, z, turn in ((61, 36, 285, turned(-20, 18, 50)), (-63, 30, 285, turned(-16, -18, 200)), (20, 26, 300, turned(10, 0, 120)),
                          (101, -22, 137, turned(0, 20, 30)), (92, 46, 137, turned(-16, 18, 10)), (43, 92, 137, turned(-18, 8, 70)),
                          (-22, 99, 136, turned(-20, 0, 100)), (38, 28, 148, turned(0, 0, 210)), (-16, 38, 138, turned(0, -10, 260))):
        grown(p, (x, y, z), turn, globe, peach, 14, cleft)

    # A hand of bananas lies along one side, and cucumbers lean on the front.
    crown = Vector((-78, 98, 186))
    for tip, x, z in (((-122, -74, 180), -120, 151), ((-110, -98, 187), -105, 154), ((-91, -110, 188), -88, 158), ((-70, -107, 190), -70, 161), ((-50, -92, 186), -53, 161)):
        tip, belly = Vector(tip), [Vector((x, y, z + up)) for y, up in ((-48, 2), (-8, -2), (34, 3), (66, 15), (88, 26))]
        path = [tip, tip.lerp(belly[0], .2) - Vector((0, 0, 8)), *belly[:3], belly[3].lerp(crown, .4), belly[4].lerp(crown, .82)]
        p.tube(path, [5.4, 10.6, 15.6, 17, 15.6, 9, 6], yellow, 6)
        p.ball(tip, 5.4, bark, 6)
    p.ball(crown, (12, 8, 11), bark, 8)
    for x, y, z, lean in ((-26, -8, 104, 26), (25, -8, 104, 26), (55, -6, 106, 24), (2, 12, 132, 24), (40, 4, 131, 23)):
        way = turned(x=90 - lean) @ Vector((0, 0, 1))
        path = [Vector((x, y, z)) + way * t - Vector((0, 0, .0016 * (t - 70) ** 2)) for t in (0, 5, 20, 50, 85, 115, 131, 136)]
        p.tube(path, [6, 11, 15, 16.4, 16.4, 14.6, 10, 5], green, 10)
        p.ball(path[-1], 4, wrap, 6)
