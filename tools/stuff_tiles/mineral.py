"""Plaster, stone, clay, glaze, plastic, rubber, ivory and bread.

Three ways of drawing do most of it. band() is noise of one size only, so it has no soft clouds. cells() packs a
sheet with grains or chips, evenly, so nothing clumps. pits() scatters small holes just as evenly.

A polished thing has slopes too shallow for the 8 bits of a sheet: a glaze would turn to noise. Those sheets
(glaze, chips, bone) are drawn DEEP times too deep, and the stuff brings them back with a small `relief`.
They have next to no gloss pattern: a mirror that is duller here and there looks stained.
"""
import numpy as np

from . import even, step

DEEP = 20


def band(s, along, across=None, spread=.35):
    """Noise with bumps this long and this wide and nothing much larger or smaller. About -2 to 2."""
    reach = np.hypot(s.fx * along, s.fy * (across or along))
    ring = np.exp(-np.log(np.maximum(reach, 1e-9)) ** 2 / (2 * spread ** 2))
    out = np.fft.ifft2(np.fft.fft2(s.dice.standard_normal((s.n, s.n))) * ring).real
    return out / out.std()


def cells(s, metres, stretch=1.0, bend=0.0):
    """The sheet cut up into grains about this wide. For every point: how far the middle of its grain is, how far the
    middle of the next one is, both in grains, and two numbers from 0 to 1 that belong to its grain.
    bend: how crooked the borders are."""
    across, down = (max(int(round(size / metres)), 3) for size in (s.size[0] / stretch, s.size[1]))
    x, y = (s.u * across).astype(np.float32), (s.v * down).astype(np.float32)
    if bend:
        x += bend * band(s, metres * .7, spread=.5).astype(np.float32)
        y += bend * band(s, metres * .7, spread=.5).astype(np.float32)
    i, j = np.floor(x).astype(np.int32), np.floor(y).astype(np.int32)
    x, y = x - i, y - j
    at = (s.dice.random((2, down, across)) * .92 + .04).astype(np.float32)
    own = s.dice.random((2, down, across))
    near, far = np.full(x.shape, 9, np.float32), np.full(x.shape, 9, np.float32)
    grain = np.zeros(x.shape, np.int32)
    for dj in (-1, 0, 1):
        for di in (-1, 0, 1):
            cell = (j + dj) % down * across + (i + di) % across
            off = (at[0].ravel()[cell] + di - x) ** 2 + (at[1].ravel()[cell] + dj - y) ** 2
            closer = off < near
            far = np.where(closer, near, np.minimum(far, off))
            near = np.where(closer, off, near)
            grain = np.where(closer, cell, grain)
    return np.sqrt(near), np.sqrt(far), own[0].ravel()[grain], own[1].ravel()[grain]


def pits(s, apart, widest, some=.5, stretch=1.0):
    """Small ragged holes, one in `some` of the squares this far apart, so they never bunch up. 1 inside, 0 outside."""
    near, _, size, there = cells(s, apart, stretch)
    radius = widest / apart * .5 * (.35 + .65 * size ** 2)
    return (1 - step(radius * .7, radius * 1.1, near * (1 + .16 * band(s, widest * .9)))) * (there < some)


def plaster(s):
    """Emulsion put on with a roller. The nap leaves small peaks all over, two or three millimetres apart and as
    high as a hair is thick. Every bump is the same size: a wall must not have clouds."""
    nap = band(s, .0026, spread=.36) + .3 * band(s, .0011, spread=.35)
    return 1.3e-5 * np.exp(.35 * nap) / .35, even(np.tanh(.6 * nap)), even(np.tanh(nap))


def concrete(s):
    """Cement with sand in it, smoothed with a trowel. Grains show as specks, and air left pinholes."""
    near, _, dark, large = cells(s, .0017)
    sand = (1 - step(.14 + .2 * large, .22 + .24 * large, near)) * (large > .3)
    paste = band(s, .0011, spread=.5)
    hole = pits(s, .0125, .0032, .6)
    tone = .26 * paste + 1.7 * sand * (dark - .5) - 1.6 * hole
    return (1e-5 * paste + 1e-5 * sand - 4e-4 * s.soft(hole, .0002),
            even(np.clip(tone, -1.8, 1.3)), even(paste - 2 * hole))


def clay(s):
    """Fired earth without a glaze: a dry fine tooth, and crumbs of older pot in it."""
    tooth = band(s, .0009, spread=.5)
    near, _, dark, large = cells(s, .0021)
    crumb = 1 - step(.08 + .24 * large ** 2, .16 + .26 * large ** 2, near + .04 * tooth)
    pin = pits(s, .0085, .0014, .6)
    tone = .24 * tooth + 1.6 * crumb * (dark - .42) - 1.5 * pin
    return 1.3e-5 * tooth - 1.5e-4 * s.soft(pin, .00012), even(np.clip(tone, -1.5, 1.3)), even(tooth)


def brick(s):
    """Sanded and fired hard: coarse grit, burnt specks, crumbs of other brick, small holes drawn out along the face."""
    grit = band(s, .0013, spread=.5) + .35 * band(s, .012, .0022)
    near, _, dark, large = cells(s, .0036)
    chip = 1 - step(.10 + .22 * large ** 2, .16 + .25 * large ** 2, near + .05 * grit)
    hole = pits(s, .016, .0030, .55, 1.5)
    tone = .30 * grit + 1.7 * chip * (dark - .5) - 1.2 * hole
    return (2.6e-5 * grit + 4e-5 * chip * (dark > .5) - 3.5e-4 * s.soft(hole, .00025),
            even(np.clip(tone, -1.8, 1.4)), even(grit))


def stone(s):
    """Rough hewn: tightly packed crystals, each with its own shade and its own height."""
    near, far, shade, high = cells(s, .0021)
    _, _, shade2, high2 = cells(s, .0008)
    grit = band(s, .0008, spread=.5)
    seam = 1 - step(.0, .16, far - near)
    crystal = np.where(shade < .16, -1.3, np.where(shade > .82, 1.1, .8 * (shade2 - .5)))
    height = 9e-5 * high + 3e-5 * high2 + 1e-5 * grit - 4e-5 * seam
    return s.soft(height, .00022), even(crystal - .35 * seam + .2 * grit), even(shade2 - .5)


def chips(s):
    """A counter top: splinters of stone set in resin, or printed on laminate, and polished flat. Only the shades
    show. The height is the last trace of a waver in the polish."""
    tone = .25 * band(s, .0009, spread=.4)
    for wide, some in ((.0014, .45), (.0029, .34)):
        near, far, shade, there = cells(s, wide)
        chip = step(.10, .17, far - near) * (there < some)
        colour = np.where(shade < .32, -1.0, np.where(shade > .7, .9, 1.2 * (shade - .5)))
        tone = tone * (1 - chip) + colour * chip
    ripple = band(s, .014)
    return DEEP * 2.4e-6 * ripple, even(tone), 0 * tone


def marble_veins(s):
    """White marble: thin crisp veins, most of them leaning the same way, that fade in and out. Nothing cloudy between
    them. Only the shades show, as in chips."""
    lean = np.radians(38)
    along, across = s.fx * np.cos(lean) + s.fy * np.sin(lean), s.fy * np.cos(lean) - s.fx * np.sin(lean)

    def field(length, width, rough):
        reach = np.hypot(along * length, across * width)
        ring = np.where(reach > 0, reach ** 2 / (1 + reach ** (2 + rough)), 0)
        out = np.fft.ifft2(np.fft.fft2(s.dice.standard_normal((s.n, s.n))) * ring).real
        return out / out.std()

    tone = .10 * band(s, .0016, spread=.4)
    for length, width, thick, strong in ((.52, .21, .0019, 1.0), (.26, .11, .0010, .5)):
        lie = field(length, width, 2.0)
        sx, sy = s.slopes(lie)
        far = np.abs(lie) / np.maximum(np.hypot(sx, sy), 1e-6)       # metres to the middle of the vein
        there = step(-.1, 1.4, field(length * .6, width, 2.5))
        wide = thick * (.45 + 1.1 * there)
        tone -= strong * there * (1 - step(.25 * wide, wide, far)) + .10 * strong * there * np.exp(-far / .004)
    return 0 * tone, even(tone), 0 * tone


def soil(s):
    """Crumbs and small stones, lying on each other."""
    fine = band(s, .0009, spread=.5)
    height, tone = .00012 * fine, .25 * fine - .35
    for wide, some in ((.0015, .9), (.0030, .55), (.0062, .3)):
        near, _, shade, large = cells(s, wide, bend=.07)
        lump = np.sqrt(np.clip(1 - (near / (.30 + .18 * shade)) ** 2, 0, 1)) * (large < some)
        top = lump * wide * .20
        tone = np.where(top > height, .9 * (shade - .5) + .45 * lump + .12 * fine, tone)
        height = np.maximum(height, top)
    return s.soft(height, .00022), even(tone), even(fine)


def glaze(s):
    """Clay under glass. The glaze ran before it set, so a highlight has a slow waver. A speck here and there."""
    waver = band(s, .022, spread=.3)
    speck = pits(s, .009, .0006, .3)
    return DEEP * 7e-6 * waver, even(-speck), even(-speck)


def grained_plastic(s):
    """The fine tooth moulded into a telephone, a keyboard or a toaster's base: flat tops, narrow valleys."""
    tooth = np.tanh(.9 * band(s, .0006, spread=.3) + .5)
    return 4.5e-6 * tooth, even(tooth), even(tooth)


def rubber(s):
    """A dull even tooth, much finer than a fingertip can count."""
    tooth = band(s, .0009, spread=.4)
    pin = pits(s, .0035, .0005, .5)
    return 1.5e-5 * tooth - 5e-5 * s.soft(pin, .00006), even(.4 * tooth - 1.2 * pin), even(tooth)


def rind(s):
    """The skin of a fruit, icing, cooked meat: small soft pores close together."""
    near, _, _, deep = cells(s, .0016)
    pore = np.exp(-(near / .28) ** 2) * (.4 + .6 * deep)
    fine = band(s, .0006, spread=.4)
    return -7e-5 * pore + 3e-6 * fine, even(-pore + .12 * fine), even(-pore)


def crumb(s):
    """Bread and cake, torn or cut: bubbles of every size with thin walls between them."""
    height, fine = np.zeros(s.u.shape), band(s, .0007, spread=.5)
    for wide in (.0062, .0028, .0014):
        near, _, there, large = cells(s, wide, 1.15, bend=.025)
        r = .10 + .30 * large ** 1.5
        height = np.minimum(height, -np.sqrt(np.clip(1 - (near / r) ** 2, 0, 1)) * (there < .75) * r * wide * .5)
    height = s.soft(height, .0002)
    return height + 1.2e-5 * fine, even(np.clip(height / .0005, -1, 0) + .12 * fine), even(fine)


def bone(s):
    """Ivory: hair lines close together, all one way."""
    line = band(s, .05, .0009, spread=.4) + .6 * band(s, .03, .0005, spread=.4)
    return DEEP * 2e-7 * line, even(np.clip(line, -2.5, 2.5)), .3 * even(line)


def laid(s, across, down, joint, edge, bond=0.0):
    """Tiles or bricks with sunk joints. For every point: how far down the joint it is, 0 to 1, and a number from 0 to 1
    that belongs to its tile. bond: how far every second row is shifted, in tiles."""
    row = np.floor(s.v * down).astype(int)
    x = (s.u * across + bond * (row % 2)) % across
    to_joint = np.minimum((.5 - abs(x % 1 - .5)) * s.size[0] / across, (.5 - abs(s.v * down % 1 - .5)) * s.size[1] / down)
    return 1 - step(joint / 2, joint / 2 + edge, to_joint), s.dice.random((down, across))[row, x.astype(int)]


def wall_tiles(s):
    """Glazed tiles ten centimetres wide with thin sunk grout, for walls that are drawn in one piece."""
    joint, own = laid(s, 3, 3, .0025, .002)
    return -.0006 * joint, even(-joint + .12 * (own - .5)), even(-joint)


def courses(s):
    """Bricks in their courses, for a chimney that is one box. The joints are dark, as the show draws them."""
    joint, own = laid(s, 4, 8, .009, .003, .5)
    grit = band(s, .0035, spread=.6) * (1 - joint)
    return -.001 * joint + .00005 * grit, even(-joint + .45 * (own - .5) + .05 * grit), even(-joint)


def spines(s):
    """A shelf of books that is one block: rounded backs of all widths, each a little darker or lighter."""
    ends = np.cumsum(s.dice.uniform(.022, .05, max(int(s.size[0] / .036), 3)))
    ends *= s.size[0] / ends[-1]
    book = np.minimum(np.searchsorted(ends, s.x, side='right'), len(ends) - 1)
    to_gap = np.minimum(s.x - np.append(0, ends)[book], ends[book] - s.x)
    gap = 1 - step(.0006, .0022, to_gap)
    return -.0015 * np.exp(-to_gap / .004), even(-1.5 * gap + s.dice.random(len(ends))[book] - .5), even(-gap)


TILES = {'wall_tiles': wall_tiles, 'courses': courses, 'spines': spines,
         'plaster': plaster, 'concrete': concrete, 'stone': stone, 'glaze': glaze, 'grained_plastic': grained_plastic,
         'rubber': rubber, 'clay': clay, 'brick': brick, 'chips': chips, 'soil': soil,
         'rind': rind, 'marble_veins': marble_veins, 'crumb': crumb, 'bone': bone}
