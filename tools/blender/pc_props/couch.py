"""The family's couch. The same sofa stands in three other houses, in the colours of their rooms."""
from math import cos, pi, sin

import bmesh
import numpy as np
from mathutils import Matrix

from . import draw
from .kit import Prop, curve, soft, turned

FRONT = turned(x=90)                       # a thing from the lathe looks at -y
WOOD = ('#4B2A19', 'oak')
WIDE, TOP, ROUND, LOW = 1040, 819, 346, 46  # the back at its piping: half its width, its height, its round shoulders, its lower edge
SEAT, SEAM, BUTTON = 262, 256, 462.5       # the height of the seat, where the seams of the back start, how high its buttons are
PLACE = 512                                # from one seat to the next


def dyed(p, to, share):
    """The room's cloth mixed with another colour, for the piping and the thread."""
    a, b = ([int(c[i:i + 2], 16) for i in (1, 3, 5)] for c in (p.prop.get('colour', '#7A3A1C'), to))
    return '#%02X%02X%02X' % tuple(round(x + (y - x) * share) for x, y in zip(a, b)), 'velvet'


# ---------- cloth ----------

def rise(d, r, k=2.2):
    """How far a stuffed panel has swollen at a distance d from its seam, 0 to 1: steep beside the seam, full from r on."""
    return (1 - (1 - np.clip(np.asarray(d, float) / r, 0, 1)) ** k) ** (1 / k)


def fold(x, y, heading, start, long, deep, wide=9):
    """How deep a fold of the cloth is at x, y. It comes from (0, 0), shows from start on, runs that way (in degrees) and fades out."""
    a = np.radians(heading)
    along, beside = x * np.cos(a) + y * np.sin(a), np.abs(y * np.cos(a) - x * np.sin(a))
    wide = wide * (1 + .9 * np.clip(along / long, 0, 1))
    fade = np.clip((along - start) / 22, 0, 1) * np.clip(1 - along / long, 0, 1) ** 1.2
    return deep * fade * (np.exp(-(beside / wide) ** 2) - .5 * np.exp(-((beside - 2 * wide) / wide) ** 2))


def rounded(a, b):
    """A square corner bent to a round one. a, b: how far a point is in the corner along each side, 0 to 1."""
    k = np.maximum(a, b) / np.maximum(np.hypot(a, b), 1e-9)
    return a * k, b * k


def between(a, b, n):
    """n points from a towards b, without b."""
    return [(a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n) for k in range(n)]


def lines(marks, coarse, grow):
    """The lines of a grid: one at each mark, close together beside it and further apart between them. marks: (place, how close)."""
    out = [marks[0][0]]
    for (a, fine_a), (b, fine_b) in zip(marks, marks[1:]):
        x = np.linspace(a, b, 400)
        gap = np.minimum(coarse, np.minimum(fine_a + grow * (x - a), fine_b + grow * (b - x)))
        count = np.concatenate(([0], np.cumsum(np.diff(x) / gap[1:])))
        out += list(np.interp(np.linspace(0, count[-1], max(1, round(count[-1])) + 1)[1:], count, x))
    return np.array(out)


def cord(p, line, away, paint, r=5, reach=114):
    """Piping along a line, with flat ends. It lies in a seam, so it is only drawn as far as it shows: reach degrees to both sides
    of away."""
    line, away = np.array(line, float), np.broadcast_to(np.array(away, float), np.shape(line))
    along = np.gradient(line, axis=0)
    along /= np.linalg.norm(along, axis=1, keepdims=True)
    up = away - along * (away * along).sum(1, keepdims=True)
    up /= np.linalg.norm(up, axis=1, keepdims=True)
    side = np.cross(up, along)
    skin = [line + r * (up * cos(a) + side * sin(a)) for a in np.radians(np.linspace(-reach, reach, 2 * round(reach / 38) + 1))]
    p.sheet([[line[0], *row, line[-1]] for row in skin], paint)


def stitches(p, line, out, paint, step=16, long=10.5, wide=1.7, tall=1.3):
    """Threads along a closed line. out: the way out of the cloth."""
    line, out = np.vstack((line, line[:1])), np.array(out, float)
    run = np.concatenate(([0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))))
    at = lambda s: np.array([np.interp(s, run, line[:, k]) for k in range(3)])
    bm = bmesh.new()
    for s in np.linspace(0, run[-1], round(run[-1] / step), endpoint=False):
        a, b = at(s), at(s + long)
        side = np.cross(b - a, out) / long * wide
        tip, end = bm.verts.new(a), bm.verts.new(b)
        one, two = ([bm.verts.new(a + (b - a) * k + side * i + out * tall * (i == 0)) for i in (-1, 0, 1)] for k in (.25, .75))
        for face in ((tip, one[1], one[0]), (tip, one[2], one[1]), (one[0], one[1], two[1], two[0]), (one[1], one[2], two[2], two[1]),
                     (end, two[0], two[1]), (end, two[1], two[2])):
            bm.faces.new(face)
    p.add(bm, paint=paint)


# ---------- the back ----------

FOLDS = {-1: ((36, 150, 8), (92, 95, 5), (146, 160, 8), (212, 120, 7), (326, 135, 7)),          # around each button: heading, how long, how deep
         0: ((44, 140, 8), (138, 150, 8), (218, 125, 7), (268, 85, 5), (318, 130, 7)),
         1: ((35, 165, 8), (87, 90, 5), (142, 145, 8), (216, 130, 7), (329, 120, 7))}


def flare(z):
    """The seams of the back lean outwards on their way up."""
    return SEAM + .054 * (z - SEAT)


def lean(z):
    """Where the front of the back is sewn to its border: it leans back."""
    return 206 + .045 * np.clip(z - SEAT, 0, None)


def settle(x, z, far=0):
    """Nothing on a couch follows a ruler: the top dips where the seams pull at it, less on the far side, and the back is a
    little narrower below, where its edge is round."""
    wave = 3 * np.cos(x / WIDE * pi / 2) - 9 * np.exp(-((np.abs(x) - flare(TOP)) / 52) ** 2)
    slim = .013 * np.clip((430 - z) / 380, 0, 1) ** 1.5 + .016 * (1 - np.sqrt(1 - np.clip(1 - (z - LOW) / 16, 0, 1) ** 2))
    return (x * (1 - slim),
            z + (wave * (1 - .6 * far) + 1.8 * far) * np.clip((z - 540) / (TOP - 540), 0, 1) ** 2)


def padding(x, z):
    """The front of the back: three stuffed fields, each held by a button. Answers y."""
    a, b = np.abs(x) - (WIDE - ROUND), z - (TOP - ROUND)
    edge = ROUND - np.hypot(np.maximum(a, 0), np.maximum(b, 0)) - np.minimum(np.maximum(a, b), 0)
    seam = np.abs(np.abs(x) - flare(z))
    y = lean(z) - 52 * rise(edge, 180) * (1 - .6 * (1 - rise(seam, 140)))
    for side, folds in FOLDS.items():
        u, v = x - side * PLACE, z - BUTTON
        r = np.hypot(u, v)
        y = y + 13 * np.exp(-(r / 88) ** 2) + 17 * np.exp(-(r / 27) ** 1.6)
        for heading, long, deep in folds:
            y = y + fold(u, v, heading, 14, long, deep)
    return y


def field(p, side, edge, rings=18):
    """One field, from its seam in to the button. edge: the line it is sewn along, anticlockwise."""
    middle = np.array((side * PLACE, BUTTON))
    way = np.array(edge, float) - middle
    long = np.hypot(*way.T)[:, None]
    skin = []
    for k in np.linspace(1, 0, rings):
        x, z = (middle + way / long * (13 + (long - 13) * k * k * (3 - 2 * k))).T
        skin.append(np.stack((settle(x, z)[0], padding(x, z), settle(x, z)[1]), axis=1))
    p.loft(skin, 0, caps=False)
    p.turn((middle[0], padding(*middle), BUTTON), [(16, -6), (19, -1), (20, 3), (19, 6.6), (15.4, 9.8), (9, 11.8), (0, 12.6)], 0, FRONT, 24)


def back(p, piping):
    hem = [LOW + h for h in (0, 1.5, 5, 10)]                            # the lower edge is round
    flank = [(WIDE, z) for z in (*hem, LOW + 17, 130, 240, 350)]
    shoulder = [(WIDE - ROUND + ROUND * cos(k * pi / 40), TOP - ROUND + ROUND * sin(k * pi / 40)) for k in range(21)]
    top = [(x, TOP) for x in lines([(0, 40), (flare(TOP), 12), (WIDE - ROUND, 40)], 45, .25)[::-1]]      # from the shoulder to the middle
    seam = top.index((flare(TOP), TOP))
    foot = (flare(LOW), LOW)                                            # the fields go on behind the cushions and the arms
    right = between(foot, flank[0], 18) + flank + shoulder[:-1] + top[:seam] + between(top[seam], foot, 22)
    field(p, 0, between((-flare(LOW), LOW), foot, 16) + between(foot, top[seam], 22)
          + top[seam:] + [(-x, z) for x, z in top[-2:seam:-1]] + between((-flare(TOP), TOP), (-flare(LOW), LOW), 22))
    field(p, 1, right)
    field(p, -1, [(-x, z) for x, z in reversed(right)])

    # The border between the front and the outside: a strip with a soft crown, and a cord in both of its seams.
    half = flank + shoulder[:-1] + top
    line = np.array([(-x, z) for x, z in half] + half[-2::-1])
    out = (line - np.stack((np.clip(line[:, 0], ROUND - WIDE, WIDE - ROUND), np.minimum(line[:, 1], TOP - ROUND)), axis=1)) / ROUND

    def edge(t, lift):                                                  # t: how far to the outside, 0 to 1, lift: how far off the seams
        x, z = settle(*line.T, t)
        return np.stack((x + out[:, 0] * lift, lean(line[:, 1]) * (1 - t) + 396 * t, z + out[:, 1] * lift), axis=1)
    p.sheet([edge(t, 6.8 * rise(min(t, 1 - t), .42)) for t in (0, .03, .12, .28, .5, .72, .88, .97, 1)], 0)
    way = np.stack((out[:, 0], np.full(len(out), -.8), out[:, 1]), axis=1)
    cord(p, edge(0, -.5)[2:-2], way[2:-2], piping, 5.5)
    cord(p, edge(1, -.5)[2:-2], (way * (1, -1, 1))[2:-2], piping)

    # The outside: one calm panel with two seams.
    xs, rows = lines([(-WIDE, 5), (-SEAM, 5), (SEAM, 5), (WIDE, 5)], 120, .4), []
    for z in (*hem, *lines([(LOW + 17, 8), (TOP, 5)], 100, .4)):
        x = np.interp(xs, (-WIDE, -SEAM, SEAM, WIDE), (-WIDE, -flare(z), flare(z), WIDE))
        a, b = rounded(np.clip((np.abs(x) - WIDE + ROUND) / ROUND, 0, 1), max(0, (z - TOP + ROUND) / ROUND))
        x, up = settle(np.sign(x) * (np.minimum(np.abs(x), WIDE - ROUND) + a * ROUND), min(z, TOP - ROUND) + b * ROUND, 1)
        far = np.minimum(np.minimum(WIDE - np.abs(xs), TOP - z), (z - LOW) * 3)
        y = 396 + 9.6 * rise(far, 80) * (1 - .55 * (1 - rise(np.abs(np.abs(xs) - SEAM), 60)))
        rows.append(np.stack((x, y, up), axis=1)[::-1])
    p.sheet(rows, 0)


# ---------- the arms ----------

def arm(p, side, piping, thread):
    """A stuffed roll on a straight side, gathered into a padded front that is stitched all around."""
    corner = [(98 + 24 * sin(a), LOW + 24 - 24 * cos(a)) for a in np.radians((0, 18, 36, 54, 72))]
    below = [(0, LOW), (50, LOW), *corner]
    outside = [(122.4, 74), (124, 130), (126, 200), (125.5, 270), (122.5, 312), (119.5, 328), (125, 343), (134.5, 362)]
    roll = [(141 * np.sign(cos(a)) * abs(cos(a)) ** (2 / 2.3), 390 + 134.4 * sin(a) ** (2 / 2.3)) for a in np.linspace(0, pi, 41)]
    inside = [(-140.6, 350), (-140, 300), (-139.6, 255), (-139, 190), (-137, 120), (-134.4, 74)]
    line = np.array([*below, *outside, *roll, *inside, *[(-12 - x, z) for x, z in reversed(corner)], (-55, LOW)])
    waist, top = len(below) + 5, len(below) + len(outside)              # where the seam below the roll is, where the roll starts
    out = (np.roll(line, -1, 0) - np.roll(line, 1, 0))[:, ::-1] * (1, -1)
    out /= np.hypot(*out.T)[:, None]
    core = np.stack((np.full(len(line), -6.), np.clip(line[:, 1], LOW + 134, 388)), axis=1)
    inner = lambda d: line + (core - line) * d / 134                    # the same outline, about d smaller all around
    place = lambda flat, y: np.stack((side * (909 + flat[:, 0]), np.broadcast_to(y, len(flat)), flat[:, 1]), axis=1)
    gather = np.zeros((len(line), 1))
    gather[top + 1:top + 41, 0] = np.outer((3, 5.5, 4.5, 6, 4, 5.5, 5, 6, 4.5, 3), (.3, 1, .3, 0)).ravel()     # ten of them, how deep

    rings = [place(inner(d) - out * gather * np.exp((-390 - y) / (15 + 8 * gather)), y) for y, d in (
        (214, 34), (200, 27), (186, 19), (170, 11), (152, 4.6), (130, 1.2), (100, 0), (-30, 0), (-160, 0), (-220, 0), (-268, 0),
        (-305, 0), (-334, 0), (-356, .3), (-372, 1.4), (-383, 3.4), (-390, 6.5))]
    puff = lambda d: -390.6 - 15 * rise(d, 100) + 3 * np.exp(-((d - 29) / 3.4) ** 2)      # the thread pulls a groove into it
    p.loft(rings + [place(inner(d + 6.5), puff(d)) for d in (3, 8, 15, 22, 26, 29, 32, 36, 46, 62, 84, 106)], 0)
    stitches(p, place(inner(35.5), puff(29) - .2)[::side], (0, -1, 0), thread)
    loop, way = place(inner(6.4), -390), np.stack((side * out[:, 0], np.full(len(out), -.9), out[:, 1]), axis=1)
    cord(p, np.vstack((loop, loop[:1]))[::side], np.vstack((way, way[:1]))[::side], piping, 5.5, 150)
    seam = [ring[waist] for ring in rings[1:]] + [rings[-1][waist] + (-side * 6, -1, 0)]
    cord(p, seam[::-side], (side, 0, -.3), piping, 4.5)


# ---------- the seat ----------

def cushion(p, number, piping):
    """A loose cushion, plump in the middle, with a cord along both of its seams. The cloth pulls at the front corners."""
    half, front, rear, r, low, high = 251, -372, 178, 36, 167, 235
    bow = lambda x: 1 - (x / half) ** 2                                 # the front swells between the corners
    swell = lambda x, y: 8 * bow(x) * np.clip(1 - (y - front) / 60, 0, 1)
    put = lambda x, y, z: np.stack((number * PLACE + x, np.broadcast_to(y, len(x)), np.broadcast_to(z, len(x))), axis=1)

    xs, rows = lines([(-half, 4), (-half + 70, 13), (half - 70, 13), (half, 4)], 34, .2), []
    for y in lines([(front, 4), (front + 70, 13), (rear - 40, 20), (rear, 8)], 34, .2):
        a, b = rounded(np.clip((np.abs(xs) - half + r) / r, 0, 1), max(0, (front + r - y) / r))
        u, v = np.sign(xs) * (np.minimum(np.abs(xs), half - r) + a * r), max(y, front + r) - b * r
        far = np.minimum(np.minimum(half - np.abs(xs), y - front), (rear - y) * 1.3 + 4)
        z = high + 4 * bow(u) * np.clip(1 - far / 60, 0, 1) + 24 * rise(far, 120) + 10 * bow(u) * np.clip(1 - ((v + 96) / 275) ** 2, 0, 1)
        z -= 5 * np.exp(-((u + 14 * number) / 125) ** 2 - ((v + 50) / 120) ** 2)             # where everybody sits
        for end, heading, long, deep in ((-1, 28, 170, 5), (-1, 57, 140, 4), (1, 124, 160, 5), (1, 153, 145, 4)):
            z -= fold(u - end * half, v - front, heading, 40, long, deep)
        rows.append(put(u, v - swell(u, v), z))
    p.sheet([*rows, rows[-1] + (0, 36, 0)], 0)                          # it goes on under the back

    bend = [(half - r + r * sin(k * pi / 12), front + r - r * cos(k * pi / 12)) for k in range(7)]
    right = [*between((0, front), (half - r, front), 6), *bend, *between((half, front + r + 24), (half, rear), 5), (half, rear), (half, rear + 36)]
    line = np.array([(-a, b) for a, b in reversed(right[1:])] + right)
    out = np.stack((line[:, 0] - np.clip(line[:, 0], r - half, half - r), np.minimum(line[:, 1] - front - r, 0)), axis=1) / r
    edge = lambda t, z: put(line[:, 0] + out[:, 0] * t, line[:, 1] - swell(*line.T) + out[:, 1] * t, z)
    seam = high + 4 * bow(line[:, 0])
    full = 1.6 - 10 * np.minimum(out[:, 1], 0)                          # it bulges in front, and its sides are pressed flat
    border = [edge(3 + full * rise(min(t, 1 - t), .5), low + (seam - low) * t) for t in (0, .04, .14, .3, .5, .7, .86, .96, 1)]
    p.sheet([edge(-34, low - 6), *border], 0)
    way = np.stack((out[:, 0], out[:, 1], np.full(len(out), .8)), axis=1)
    cord(p, edge(0, seam), way, piping)
    cord(p, edge(0, low)[4:-4], (way * (1, 1, -.5))[4:-4], piping)


@draw('sofa')
def sofa(p: Prop):
    """The couch: three loose cushions between two rolled arms, a back of three fields with a button in each, a sprung edge over
    a plain rail, and turned feet. Every panel has a cord in its seam."""
    p.stand((p.mid.x, p.mid.y, p.lo.z), Matrix.Scale(p.size.x / 2100, 3))      # from here on in millimetres of a couch 2.1 m wide
    piping, thread = dyed(p, '#000000', .25), dyed(p, '#FFE2B8', .3)
    back(p, piping)
    foot = [(26, 0), (31, 2), (35.6, 6), (39.2, 11), (41, 17), (40.6, 24), (38, 30), (33.6, 35), (29, 38)]
    for side in (-1, 1):
        arm(p, side, piping, thread)
        for y in (-344, 338):
            p.turn((side * 972, y, 0), [(0, 0), *foot, (33, 40), (33, 50)], WOOD, n=24)
    for number in (-1, 0, 1):
        cushion(p, number, piping)
    roll = curve([(-370, 86, 0), (-381, 94, 0), (-387, 117, 0), (-384, 143, 0), (-371, 160, 0), (-340, 164.5, 0)], 3)
    rail = [*soft([(-300, LOW), (-372, LOW), (-376, 68), (-370, 86)], [0, 10, 40, 0], 3), *[q[:2] for q in roll], (230, 164.5)]
    xs = np.linspace(-795, 795, 15)
    p.sheet([[(x, y, z) for x in xs] for y, z in rail], 0)
    cord(p, [(x, -372, 86) for x in xs], (0, -1, 0), piping)
    p.box((0, 34, LOW + .5), (2020, 728, 3), 0, piping)                 # the cloth under it all keeps the dust out
