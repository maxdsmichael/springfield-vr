"""Curtains, the valances over them and the rails they run on.

The game hangs a curtain itself, as real cloth that slides (godot/lib/interact/cloth.gd): 5 cm in front of the back of the
old curtain. So a valance keeps that place free, and a rail has no rings: they would stay behind when a hand draws the cloth.
"""
import numpy as np

from . import draw
from .kit import Prop, X, soft, turned

BRASS = ('#D9B44A', 'brass')
FOLD = np.array([0, .07, .2, .35, .5, .65, .79, .91])            # the eight rows of a fold


def full(t):
    """How full a fold is, from its upper crease (0) to its lower one (1): it leaves the crease slowly, hangs out low down and
    turns back under."""
    return (1 - np.abs(2 * np.clip(t, 0, 1) ** 1.3 - 1) ** 2.4) ** 1.25


def folds(creases, size):
    """The rows of the folds between creases: how high, and how far out. creases: from the top down, for every column."""
    drop = creases[:, 1:, None] - creases[:, :-1, None]
    return [v.reshape(len(creases), -1) for v in (creases[:, :-1, None] + drop * FOLD, size[..., None] * full(FOLD))]


def uneven(a, k=0):
    """-1 to 1: how one fold differs from place to place, so that no two are the same."""
    return .6 * np.sin(a / 61 + 1.7 * k) + .4 * np.sin(a / 37 + 2.9 * k + 1)


def gathered(columns, wide):
    """Cloth that is gathered on a band falls in soft rolls with a narrow crease between them, more or less `wide` apart.
    Answers the columns, moved so that each crease has one, and a function: how full the rolls are at a place, 0 to 1."""
    turns = lambda a: a / wide + .13 * np.sin(np.pi * a / wide / 2.7) + .07 * np.sin(np.pi * a / wide / 1.3 + 1)
    fine = np.linspace(columns[0], columns[-1], 4000)
    for crease in np.interp(np.arange(np.ceil(turns(fine[0])), turns(fine[-1])), turns(fine), fine):
        columns[np.argmin(np.abs(columns - crease))] = crease
    return columns, lambda a: np.abs(np.sin(np.pi * turns(a))) * (.8 + .2 * np.sin(np.floor(turns(a) + 1e-6) * 2.4))


def ease(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def round_a_box(half, deep, r, columns):
    """The plan of a cloth that goes round the front of a box on the wall. For each column its place, the way out of it, and
    how far along the cloth it is from the middle."""
    turn = np.radians(np.linspace(75, 0, 6))
    back = np.linspace(deep - r, 0, 5)[1:]
    x = np.concatenate((columns, half - r + r * np.cos(turn), np.full(4, half)))
    y = np.concatenate((np.full(len(columns), deep), deep - r + r * np.sin(turn), back))
    way = np.concatenate((np.full(len(columns), np.pi / 2), turn, np.zeros(4)))
    a = np.concatenate((columns, half - r + r * (np.pi / 2 - turn), half - r + r * np.pi / 2 + deep - r - back))
    mirror = lambda v, sign: np.concatenate((sign * v[:len(columns) - 1:-1], v))
    return np.stack((mirror(x, -1), mirror(y, 1)), 1), np.stack((mirror(np.cos(way), -1), mirror(np.sin(way), 1)), 1), mirror(a, -1)


def follow(p, plan, out, z, y, paint):
    """A strip along the plan. z, y: its outline, how high and how far out, for each column or for all of them."""
    z, y = (np.broadcast_to(v, (len(plan), v.shape[1])) for v in (z, y))
    p.loft(np.concatenate((plan[:, None] + out[:, None] * y[..., None], z[..., None]), 2), paint)


def hang(p, plan, out, z, y, paint, thick=6):
    """A lined cloth. z, y: a row for each column, from the top edge down to the hem."""
    low, foot, top = z[:, -1:], y[:, -1:], z[:, :1]
    behind = np.minimum(y.min(1, keepdims=True), 0) - thick                             # the lining hangs clear of every crease
    up, near = np.array([0, .03, .1, .5, 1]), np.array([1, .6, 0, 0, 0])
    follow(p, plan, out, np.concatenate((z, low + 3 + (top - low - 3) * up), 1),
           np.concatenate((y, np.maximum(foot - 8, behind) * near + behind * (1 - near)), 1), paint)


def spread(length, marks, fine, wide, near):
    """Columns from -length to length, close together at the marks."""
    x = np.linspace(-length, length, 4000)
    each = 1 / (wide - (wide - fine) * np.exp(-(np.min(np.abs(x[:, None] - np.array(marks)), 1) / near) ** 2))
    way = np.concatenate(([0], np.cumsum((each[1:] + each[:-1]) / 2 * np.diff(x))))
    return np.interp(np.linspace(0, way[-1], round(way[-1]) + 1), way, x)


def header(p, plan, out, low, high, stand, paint, cord, r):
    """The padded band that a valance hangs from, with a cord along its lower edge."""
    few = np.concatenate((np.arange(10), [len(plan) // 2], np.arange(len(plan) - 10, len(plan))))        # it is straight in between
    plan, out, tall = plan[few], out[few], high - low
    pad = soft([(-4, low), (stand, low), (stand + .06 * tall, (low + high) / 2), (stand, high), (-10, high)], [0, 4, 30, 9, 0], 3)
    pad = np.array(pad + [(-10, low)])
    follow(p, plan, out, pad[None, :, 1], pad[None, :, 0], paint)
    p.tube([(*(at + way * (stand + 1 - r * .4)), low - r * .5) for at, way in zip(plan, out)], r, cord, 8)


def rail(p, half, y, z, up, r=19):
    """A curtain rail inside a valance: a brass rod in two sockets, held on its way by two hangers from the board."""
    p.tube([(-half, y, z), (half, y, z)], 8, BRASS, 14, caps=False)
    for side in (-1, 1):
        p.turn((side * half, y, z), soft([(r, 0), (r, 4), (13, 6), (12, 15), (8, 16)], 2.5, 3), BRASS, turned(y=-90 * side), 24)
        x = side * .3 * half
        p.turn((x - 9, y, z), soft([(8, 0), (12, 0), (12, 18), (8, 18)], 3, 3), BRASS, X, 20)
        p.tube([(x, y, z + 10), (x, y, up)], 4, BRASS, 10, caps=False)
        p.turn((x, y, up), soft([(0, -5), (13, -4), (14, 0)], 2, 3), BRASS)


def tied_valance(p, w, deep, low, high, many, paint, trim):
    """A valance that two buttons gather up: folds swing from one to the other and fall away to the sides. It hangs from a
    padded band around a board, w wide and deep deep. Its wall side is y = 0."""
    h, half, tie, r = high - low, w / 2, .207 * w, min(34, deep * .2)
    columns, rolls = gathered(spread(half - r, (-tie, tie), max(4.5, .014 * h), 14, max(45, .14 * h)), 60 + .055 * h)
    plan, out, a = round_a_box(half, deep, r, columns)
    d = np.sqrt((np.abs(a) - tie) ** 2 + (.015 * h) ** 2) - .015 * h
    middle = np.abs(a) < tie
    u = np.where(middle, d / tie, np.minimum(d / (.23 * w), 1.4))[:, None]
    k = np.arange(many + 1)
    last = k == many
    at_tie = np.where(last, .238, .555 - .085 * k / (many - 1))
    away = np.where(middle[:, None], .47 - (.47 - .076) * k / many, .37 * (1 - k / many))
    fast = np.where(last, 2, 2 + 1.5 * k / (many - 1))                              # the lower a fold, the steeper it leaves the button
    bend = np.where(u < 1, 1 - np.abs(1 - u) ** fast, 1 - .5 * np.abs(u - 1) ** 2)
    v = at_tie + (away - at_tie) * bend
    v[:, 1:-1] += .016 * np.stack([uneven(a, i) for i in k[1:-1]], 1) * ease(d / 150)[:, None]
    creases = low + h * v
    gap = creases[:, :-1] - creases[:, 1:]
    side = 1 - .8 * ease((np.abs(a) - half + 130) / 200)                              # flatter where it goes back to the wall
    size = np.minimum(.38 * gap + .008 * h, 8 + .036 * h) * (1 + .22 * np.stack([uneven(a * .8 + 90, i) for i in k[:-1]], 1)) * side[:, None]
    z, y = folds(creases[:, :-1], size[:, :-1])
    hem, line = .07 * h, .007 * h
    foot = np.concatenate((creases[:, -2:-1] - (gap[:, -1:] - hem - line) * np.array([0, .08, .22, .4, .6, .8]),
                           creases[:, -1:] + [hem + line, hem, hem - line, .6 * hem, .3 * hem, .1 * hem, 0]), 1)
    t = (creases[:, -2:-1] - foot) / gap[:, -1:]
    curl = size[:, -1:] * full(t * .88) + np.array([0] * 6 + [0, -3, 1, 1.6, 1, 0, -2]) * min(1, h / 500)
    band = high - .1 * h
    flat = np.array([0, .03, .1, .2, .32, .45, .6, .78, .92])
    z = np.concatenate((band - (band - creases[:, :1]) * flat, z, foot), 1)
    y = np.concatenate((np.zeros((len(a), len(flat))), y, curl), 1)
    y += .009 * h * uneven(a, 5)[:, None] * ((high - z) / h) ** 2
    y += (6 + .026 * h) * rolls(a)[:, None] * np.exp(-(band - z) / (.42 * h)) * ease((band - z) / (.03 * h + 16))
    for sign in (-1, 1):                                 # near a button the cloth is pulled in, and puckers in a star around it
        dx, dz = a[:, None] - sign * tie, z - (low + .52 * h)
        far, way = np.hypot(dx, dz) + 1e-6, np.arctan2(dx, dz)
        y -= .04 * h * np.exp(-(far / (.14 * h)) ** 2)
        y += .014 * h * np.cos(way * 7 + .4) * np.exp(-far / (.2 * h)) * ease((far / h - .03) / .07)
    hang(p, plan, out, z, y, paint, min(6, .015 * h))
    header(p, plan, out, band, high, min(8, .03 * h), paint, trim, min(5.5, .02 * h))
    p.box((0, deep / 2 - 2, high - 11), (w - 18, deep - 8, 16), 2, paint)
    for sign in (-1, 1):
        i = np.argmin(np.abs(a - sign * tie))
        at, up, r = (plan[i][0], plan[i][1] - .018 * h, low + .52 * h), turned(x=-90), max(.046 * h, 15)
        p.turn(at, soft([(0, 0), (.74 * r, 0), (.98 * r, .35 * r), (.8 * r, .78 * r), (0, .95 * r)], .3 * r), paint, up)
        p.turn(at, [(r + .2 * r * np.cos(q), .39 * r + .2 * r * np.sin(q)) for q in np.linspace(0, 2 * np.pi, 9)], trim, up)


def panel(p, x, wide, y, deep, high, many, paint, phase=0):
    """A curtain that hangs in soft uneven folds, with a hem at its foot."""
    s = np.linspace(0, 1, 8 * many + 1)
    rows = []
    for z in (0, 30, 84, 90, 96, 240, 560, 950, 1400, high - 90, high - 40, high):
        v = 1 - z / high
        at = 2 * np.pi * (many * s + .16 * np.sin(5.1 * s + phase + .5 * v) + .13 * v * np.sin(9.3 * s + 2 * phase + 1))
        size = (deep / 2 - 2) * (.8 + .2 * v) * (1 - .22 * (1 + np.sin(7.7 * s + phase + 2 * v)) * v)
        out = np.cos(at) * size - (1.5 if z == 90 else 0)
        rows.append([(x - wide / 2 + 4 + (wide - 8) * q - .045 * wide / many * np.sin(2 * b), y + o, z) for q, b, o in zip(s, at, out)])
    p.sheet([row[::-1] for row in rows], paint, 3)


CREAM, PIPING = '#FEF3AB', ('#E8CE7C', 'linen')


@draw('living-room/bay curtains')
def bay_curtains(p: Prop):
    """A deep valance, gathered by two buttons, over two lined curtains."""
    p.moving = ''
    p.stand((0, -88, 0))
    tied_valance(p, 2970, 142, 1603, 2250, 3, CREAM, PIPING)
    rail(p, 1470, 73, 1929, 2232)
    p.stand()
    for side, name in ((-1, 'curtain west'), (1, 'curtain east')):
        p.moving = name
        panel(p, side * 1211 - 10, 416, -44.5, 39, 1924, 5, CREAM, side)


@draw('parents-bedroom/front curtains', 'parents-bedroom/side curtains')
def bedroom_valance(p: Prop):
    """The same valance, but shallow, over the curtains of the bedroom windows."""
    p.stand((-60, 0, 0), turned(z=-90)) if p.size.y > p.size.x else p.stand((0, -60, 0))
    w = max(p.size.x, p.size.y)
    tied_valance(p, w - 6, 118, 0, 200, 2, CREAM, PIPING)
    rail(p, w / 2 - 9, 95, 125, 182, 13)


@draw('dining_valance')
def dining_valance(p: Prop):
    """Two swags with a braid along their hem, caught up in the middle by a strap. In the dining room it hides a rail."""
    cloth, braid = '#FFDA65', '#EA9C3A'
    rod = 'add' in p.prop
    deep, r = 151 if rod else 134, 26
    plan, out, a = round_a_box(994, deep, r, spread(994 - r, (0,), 6, 21, 70))
    t = np.clip(np.abs(np.abs(a) / 500 - 1), 0, 1)[:, None] ** 2                       # 0: the lowest place of a swag, 1: where it is caught
    creases = np.array([176, 146, 112, 74]) * (1 - t) + np.array([176, 171, 166, 161]) * t
    creases[:, 1:3] += 3.5 * np.stack([uneven(a, i) for i in (1, 2)], 1) * (1 - t)
    gap = creases[:, :-1] - creases[:, 1:]
    size = np.minimum(.4 * gap + 1, 11.5) * (1 + .25 * np.stack([uneven(a * .7 + 50, i) for i in range(3)], 1))
    z, y = folds(creases, np.minimum(size, 13))
    hem = 50 + 85 * t
    hang(p, plan, out, np.concatenate((z, creases[:, -1:]), 1), np.concatenate((y, 0 * t), 1), cloth, 3)
    ribbon = np.array(soft([(-4, 26), (3, 26), (6, 23), (4, 19), (4.5, 12.5), (4, 6), (6, 2), (2, 0), (-4, 0)], [0, 2, 2, 3, 0, 3, 2, 2, 0], 2))
    follow(p, plan, out, hem + ribbon[None, :, 1], ribbon[None, :, 0], braid)
    header(p, plan, out, 176, 200, 6, cloth, braid, 4)
    p.box((0, deep / 2 - 2, 189), (1970, deep - 8, 14), 2, cloth)
    wide = 40 / p.scale.x
    strap = [(-wide * .5, -36), (wide * .5, -36), (wide * .36, 0), (wide * .5, 36), (-wide * .5, 36), (-wide * .36, 0)]
    p.slab((0, deep + 5, 163), soft(strap, [9, 9, 40, 9, 9, 40], closed=True), 14, 6, braid, turned(x=90), steps=3)
    if rod:
        rail(p, 978, 134, 155, 184, 13)
    else:                                                                               # a batten on the wall, over the ends of the window's frame
        p.box((0, 21, 150), (1770, 40, 62), 3, cloth)


def fringe(p, plan, out, a, low, pitch, paint):
    """Thick round cords side by side along a hem. low: how high the tips hang, a function of the place along the cloth."""
    many = int(a[-1] * 2 / pitch)
    b = (np.arange(many)[:, None] + [0, .14, .38, .62, .86]).ravel() / many * 2 * a[-1] + a[0]
    at, way = (np.stack([np.interp(b, a, v[:, i]) for i in (0, 1)], 1) for v in (plan, out))
    tip = np.repeat(low((np.arange(many) + .5) / many * 2 * a[-1] + a[0]), 5) + np.tile([10.5, 3.2, .3, .3, 3.2], many)
    tip[5::5] += (tip[1::5][:-1] - tip[1::5][1:]) / 2
    thick = np.tile([.6, 6.6, 9, 9, 6.6], many)[:, None]
    z = np.concatenate((low(b)[:, None] + 54, tip[:, None] + [10, 3, 0, 4], low(b)[:, None] + 54), 1)
    follow(p, at, way, z, thick * [1, 1, .72, 0, 0, 0] - np.array([0, 0, 0, 0, 5, 5]), paint)


def tassel(p, at, k, paint):
    """A tassel that hangs from a knot: a round head with a cord around its neck and a skirt of thick cords. k: its size."""
    x, y, z = at
    p.ball((x, y, z + 25 * k), 11 * k, paint, 14)
    head = soft([(0, 18), (9, 17), (14, 6), (13, -6), (8, -11), (0, -12)], [0, 5, 8, 8, 4, 0], 3)
    p.turn((x, y, z), [(r * k, up * k) for r, up in head], paint, None, 18)
    p.turn((x, y, z - 13 * k), [(k * (8.5 + 3.4 * np.cos(q)), k * 3.4 * np.sin(q)) for q in np.linspace(0, 2 * np.pi, 9)], paint, None, 16)
    turn = (np.arange(11)[:, None] + [0, .2, .5, .8]).ravel() * 2 * np.pi / 11
    cords = np.tile([.8, .95, 1, .95], 11)
    p.loft([[(x + r * k * c * np.cos(q), y + r * k * c * np.sin(q), z + up * k) for q, c in zip(turn, cords)]
            for r, up in ((4, -96), (13, -94), (17, -88), (17.5, -76), (15.5, -48), (12, -26), (8.5, -15))], paint)


@draw('stage_pelmet')
def stage_pelmet(p: Prop):
    """Velvet in eight festoons, each drawn up on both sides, with a gold fringe, a tassel where two meet and a gold braid on top."""
    gold, velvet = '#E8B23A', '#8C5A86'
    wide = 780
    marks = np.arange(-4, 5) * wide
    p.stand((0, 8, 0), turned(z=180))
    plan, out, a = round_a_box(3120, 36, 28, spread(3092, marks, 8, 31, 70))
    up = lambda a: np.abs(np.sin(np.pi * np.clip(a, -3120, 3120) / wide))              # 0 where the cloth is drawn up, 1 in between
    s = up(a)[:, None]
    creases = np.array([393, 370, 332, 284, 222, 146]) * (1 - s) + np.array([393, 311, 240, 175, 110, 46]) * s
    creases[:, 1:-1] += 6 * np.stack([uneven(a, i) for i in range(4)], 1) * s
    gap = creases[:, :-1] - creases[:, 1:]
    size = np.minimum(.42 * gap, 27) * (.2 + .8 * s ** .6) * (1 + .22 * np.stack([uneven(a + 40, i) for i in range(5)], 1))
    z, y = folds(creases, size)
    z, y = np.concatenate((z, creases[:, -1:]), 1), np.concatenate((y, 0 * s), 1)
    down = np.clip((393 - z) / (393 - z[:, -1:]), 0, 1)
    y += (10 + 13 * s ** .8) * (1 - np.exp(-(s / .12) ** 2)) * np.sin(np.pi * down ** .8)      # it bellies out between the tucks
    hang(p, plan, out, z, y, velvet)
    low = lambda a: 100 - 100 * up(a)
    fringe(p, plan, out, a, low, 21, gold)
    ribbon = np.array(soft([(44, -3), (44, 9), (48, 13), (54, 10), (60, 13), (64, 9), (64, -3)], [0, 3, 3, 5, 3, 3, 0], 2))
    follow(p, plan, out, low(a)[:, None] + ribbon[None, :, 0], ribbon[None, :, 1], gold)
    few = np.concatenate((np.arange(10), [len(a) // 2], np.arange(len(a) - 10, len(a))))
    braid = np.array(soft([(388, -6), (388, 9), (393, 15), (404, 12), (415, 15), (420, 9), (420, -6)], [0, 3, 4, 14, 4, 3, 0], 3))
    follow(p, plan[few], out[few], braid[None, :, 0], braid[None, :, 1], gold)
    for m in marks[1:-1]:
        tassel(p, (m, 57, 134), 1.25, gold)


def rod_end(p, x, z, way, reach, socket):
    """Where a chrome rod meets the wall at x: a domed plate with its screws, and a socket. way: 1 if the rod goes to +x.
    reach: how far the plate goes up, down and to the sides. socket: (radius, distance from the wall) pairs."""
    up, down, side = reach
    q = np.linspace(0, 2 * np.pi, 40, endpoint=False)
    across, high = side * np.cos(q), np.where(np.sin(q) > 0, up, down) * np.sin(q)
    p.loft([[(x + way * out, k * a, z + k * b) for a, b in zip(across, high)]
            for k, out in ((1, 0), (1, 2), (.98, 3.4), (.92, 4.6), (.82, 5.4), (.6, 6))], 0)
    p.turn((x, 0, z), soft([*socket, (0, socket[-1][1])], 1.5, 3), 0, turned(y=90 * way), 36)
    for a, b in ((side - 4.6, 0), (4.6 - side, 0)) if up == down else ((0, 4.4 - down),):
        p.screw((x + way * 4.6, a, z + b), 2.7, 0, turned(y=90 * way))


def glide_rail(p, half, r, low, many):
    """The thin rail under a shower rod that the cloth runs on, held by clips. The top edge of the cloth hangs at low."""
    z = low + 4.7
    p.tube([(-half, 0, z), (half, 0, z)], 3.8, 0, 12)
    for x in (-half, half):
        p.ball((x, 0, z + 1.4), 5.2, 0, 14)
    for x in np.linspace(-half + 90, half - 90, many):
        p.turn((x - 7, 0, 0), soft([(r - 3, 0), (r + 2.4, 0), (r + 2.4, 14), (r - 3, 14)], 1.8, 3), 0, X, 28)
        p.box((x, 0, (z - r) / 2), (8, 5, 5 - z - r), 1.6, 0)


FLANGE = (25, 25, 25), [(17, 5), (13.6, 7.6), (12.4, 9.4), (12.4, 13), (11.4, 14.2)]
SOCKET = [(19.4, 2), (19.4, 5), (17.8, 9.5), (17, 16), (17, 22.4)]
LIP = [(17, 42), (19.6, 43), (19.6, 50), (17.4, 52)]


@draw('bathroom/shower curtain')
def flange_west(p: Prop):
    """The west end of the shower rod. The curtain itself is the game's own cloth."""
    rod_end(p, -6, 25, 1, *FLANGE)


@draw('bathroom/curtain rod flange east')
def flange_east(p: Prop):
    rod_end(p, 6, 0, -1, *FLANGE)


@draw('bathroom/curtain rod')
def curtain_rod(p: Prop):
    """Two tubes that slide into each other, and the rail under them."""
    p.tube([(-799, 0, 0), (290, 0, 0)], 10, 0, 24)
    p.tube([(280, 0, 0), (799, 0, 0)], 8.6, 0, 24)
    p.turn((268, 0, 0), soft([(8, 0), (12, 0), (12, 24), (8, 30)], 2.5, 3), 0, X, 28)
    glide_rail(p, 772, 10, -30, 6)


@draw('parents-bathroom/shower rail')
def rose_west(p: Prop):
    """The west end of the shower rail: an egg-shaped plate with a long socket."""
    rod_end(p, -27.4, 27.5, 1, (19.9, 27.4, 24), SOCKET[:4] + LIP)


@draw('parents-bathroom/shower rail rose east')
def rose_east(p: Prop):
    rod_end(p, 10, 0, -1, (22.6, 27.4, 24), SOCKET)


@draw('parents-bathroom/shower rail bar')
def shower_bar(p: Prop):
    """One thick bar with the lip of its east socket, and the rail under it."""
    p.tube([(-759, 0, 0), (759, 0, 0)], 15, 0, 30)
    p.turn((760, 0, 0), soft([(14, 19), (17.2, 19.5), *LIP, (14, 52)], [0, 0, 1.5, 1.5, 1.5, 1.5, 0], 3), 0, turned(y=-90), 36)
    glide_rail(p, 732, 15, -25, 6)
