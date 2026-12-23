"""Cloth, wool, hide, paper, cork and leaves.

Threads, stitches and strands come in twos, fours, eights: 128 threads on 1024 texels. Then every thread
falls whole into one texel of the small copies that are shown far off, and a weave fades to its plain
colour without a moire.
"""
import numpy as np

from . import even, step


def _spread(picture: np.ndarray, reach: float = 2.4) -> np.ndarray:
    """Like even(), but one odd dark spot does not press the rest flat. reach: how many deviations make 1."""
    picture = picture - picture.mean()
    picture = np.clip(picture / max(picture.std() * reach, 1e-9), -1, 1)
    return even(picture - picture.mean())


def _along_threads(s, threads: int, metres: float, length: float) -> np.ndarray:
    """A thread swells and thins as it runs. One row for each thread, -1 to 1, repeating along the row."""
    f = np.abs(np.fft.rfftfreq(s.n, length / s.n)) * metres
    rows = np.fft.irfft(np.fft.rfft(s.dice.standard_normal((threads, s.n)), axis=1) * f / (1 + f ** 3), n=s.n, axis=1)
    return np.clip(rows / (rows.std() * 2.5), -1, 1)


def _cells(s, along: int, across: int, wander: float = .9, ragged: float = 0.):
    """Cells grown from points strewn over a grid. For every texel: how much further the second nearest point is
    than the nearest (0 on the border between two cells), in grid squares; and a random number for the cell.
    ragged: how far, in squares, the borders stray from straight lines."""
    px, py = (s.dice.random((2, across * along)) * wander + (1 - wander) / 2).astype(np.float32)
    lot = s.dice.random(across * along).astype(np.float32)
    x, y = s.u * along, s.v * across
    if ragged:
        stray = s.noise(s.size[0] / along / 2.2, rough=1.6)
        x, y = x + ragged * stray, y + ragged * np.roll(stray, s.n // 3, (0, 1))
    border, mine = np.empty(x.shape, np.float32), np.empty(x.shape, np.float32)
    for band in range(0, s.n, 32):      # a few rows at a time stay in the processor's own memory: three times as fast
        rows = slice(band, band + 32)
        i, j = np.floor(x[rows]).astype(np.int32), np.floor(y[rows]).astype(np.int32)
        dx, dy = (x[rows] - i).astype(np.float32), (y[rows] - j).astype(np.float32)
        near = np.full(dx.shape, 81, np.float32)
        second, whose = near.copy(), np.zeros(dx.shape, np.int32)
        for dj in (-1, 0, 1):
            row = (j + dj) % across * along
            for di in (-1, 0, 1):
                at = row + (i + di) % along
                d = (px[at] + di - dx) ** 2 + (py[at] + dj - dy) ** 2
                closer = d < near
                second = np.where(closer, near, np.minimum(second, d))
                whose = np.where(closer, at, whose)
                near = np.minimum(near, d)
        border[rows], mine[rows] = np.sqrt(second) - np.sqrt(near), lot[whose]
    return border, mine


def _strokes(s, x, y, way, length, width, low, high, bend=0., points=(24, 7)):
    """Hairs laid one over another. Each starts at x, y (metres), runs `way` (radians) and climbs from low to high.
    For every texel: the height of the top hair, how far along that hair it is (0 root, 1 tip), how far off its
    middle (-1 to 1), and which hair it is."""
    p, q = np.meshgrid(np.linspace(0, 1, points[0]), np.linspace(-1, 1, points[1]))
    p, q = p.ravel(), q.ravel()
    x, y, way, length, width, low, high, bend = (np.broadcast_to(np.asarray(v, float), np.shape(x))[:, None]
                                                 for v in (x, y, way, length, width, low, high, bend))
    turn = way + bend * p
    across = q * np.sqrt(np.clip(1 - (2 * p - 1) ** 6, 0, 1)) * width / 2      # round ends
    ax = x + np.cos(turn) * length * p - np.sin(turn) * across
    ay = y + np.sin(turn) * length * p + np.cos(turn) * across
    top = low + (high - low) * p + width / 2 * (np.sqrt(1 - q ** 2 * .96) - 1)
    at = (np.floor(ay / s.size[1] * s.n).astype(int) % s.n) * s.n + np.floor(ax / s.size[0] * s.n).astype(int) % s.n
    at, top = at.ravel(), top.ravel()
    height = np.full(s.n * s.n, -1.)
    np.maximum.at(height, at, top)
    won = np.flatnonzero(height[at] == top)
    far, off, which = np.zeros(s.n * s.n), np.zeros(s.n * s.n), np.full(s.n * s.n, -1)
    far[at[won]], off[at[won]], which[at[won]] = p[won % len(p)], q[won % len(p)], won // len(p)
    height[height < 0] = 0
    return tuple(v.reshape(s.n, s.n) for v in (height, far, off, which))


def _woven(s, threads, up, thick, swell, lift):
    """Threads over and under each other. up: +1 where the thread that runs along lies on top, -1 below."""
    x, y = s.u * threads, s.v * threads
    i, j = np.floor(x).astype(int), np.floor(y).astype(int)
    texel = np.arange(s.n)
    along = _along_threads(s, threads, swell, s.size[0])[j, texel[None, :]]       # the thread in row j, as it runs
    across = _along_threads(s, threads, swell, s.size[1])[i, texel[:, None]]

    def round_(d, fat):
        return np.sqrt(np.clip(1 - (2 * d / (.94 + .3 * fat)) ** 2, 0, 1)) * (1 + .35 * fat)

    a = round_(y - j - .5, along) * thick + lift * up
    b = round_(x - i - .5, across) * thick - lift * up
    return np.maximum(a, b), np.where(a > b, along, across)


def weave(s):
    """Linen: one over, one under, 0.6 mm apart, and no two threads quite the same."""
    up = np.where((np.floor(s.u * 128) + np.floor(s.v * 128)) % 2 < 1, 1., -1.)
    top, fat = _woven(s, 128, up, 1.0e-4, .022, 3.0e-5)
    fuzz = s.noise(.0005, rough=1.5)
    return top + 1.2e-5 * fuzz, _spread(top / 1e-4 + .55 * fat + .2 * fuzz), _spread(top)


def twill(s):
    """Denim and canvas: three over, one under, and one thread further each time. That makes the slanting ribs."""
    x, y = np.floor(s.u * 128), np.floor(s.v * 128)
    up = np.where((x + y) % 4 < 3, 1., -1.)
    top, fat = _woven(s, 128, up, 1.5e-4, .010, 5.0e-5)
    rib = np.cos(2 * np.pi * (s.u * 32 + s.v * 32) - np.pi * .75)
    fuzz = s.noise(.0006, rough=1.5)
    return top + 6e-5 * rib + 2e-5 * fuzz, _spread(top / 1.5e-4 + .7 * rib + .6 * fat + .25 * fuzz), _spread(top)


def stitches(s):
    """Knitting: columns of little Vs, 4 mm wide. Each leg climbs out of the stitch below and dives under the next."""
    wide, tall = s.size[1] / 32, s.size[0] / 32
    long, thick, tilt = .92 * tall, .272 * wide, .50
    y, across = s.x % tall, (s.v * 32) % 1 - .5
    a = np.abs(across) * wide        # metres from the middle of the V
    top, spin = np.zeros(s.u.shape), np.zeros(s.u.shape)
    for n in (-1, 0, 1):
        dy, dx = y - (n + .5) * tall, a - .25 * wide
        p, q = (dy * np.cos(tilt) + dx * np.sin(tilt)) / long, (dx * np.cos(tilt) - dy * np.sin(tilt)) / thick
        q = q / (.86 + .22 * p)          # a leg is fatter where it opens
        inside = 1 - p ** 2 - q ** 2
        h = np.where(inside > 0, thick * (np.sqrt(np.clip(inside, 0, 1)) + .35 * p + .35), 0)
        spin = np.where(h > top, (p * long + .75 * q * thick) / 1.0e-3, spin)
        top = np.maximum(top, h)
    ply = np.sin(2 * np.pi * spin) * step(0, 4e-4, top)
    fuzz = s.noise(.0007, rough=1.3)
    height = s.soft(top, .00012) + 4e-5 * ply + 4e-5 * fuzz
    return height / 3, _spread(2.2 * step(0, 1.25 * thick, top) + .14 * ply + .2 * fuzz, 2.8), _spread(top)


def basket(s):
    """Wicker: round canes, 4.5 mm thick, over one stake and under the next."""
    rows, stakes = 32, 16
    y, x = s.v * rows, s.u * stakes
    j, i = np.floor(y).astype(int), np.floor(x).astype(int)
    pitch, gap = s.size[1] / rows, s.size[0] / stakes
    texel = np.arange(s.n)
    swell = _along_threads(s, rows, .03, s.size[0])[j, texel[None, :]]
    lot = s.dice.random((2, rows, stakes // 2))
    over = np.where(j % 2, 1, -1) * np.cos(np.pi * (x - .5))
    cane = pitch * .5 * np.sqrt(np.clip(1 - ((y - j - .5) * 2 / (.97 + .05 * swell)) ** 2, 0, 1)) + pitch * .42 * over
    stake = pitch * .46 * np.sqrt(np.clip(1 - ((x - i - .5) * gap / (pitch * .44)) ** 2, 0, 1))
    top = np.maximum(np.maximum(cane, stake), 0)
    on_cane = cane >= stake
    grain = np.where(on_cane, s.noise(.03, .0005, 1.3), s.noise(.0005, .03, 1.3))
    # A new cane is worked in every few stakes, a little lighter or darker.
    half = ((x + j * 3.7) / 2 % (stakes // 2)).astype(int)
    shade = np.where(on_cane, lot[0, j, half], .35) - .5
    return (top + 6e-5 * grain) / 3, _spread(step(0, pitch * .85, top) * 2.2 + .5 * shade + .35 * grain, 2.6), _spread(top + 4e-4 * grain)


def _tufts(s, count, scale, stray):
    """Ends of twisted yarn, each leaning its own way over its neighbours. scale: 1 for yarn 3 mm thick.
    stray: how far they lean from one common way, in radians."""
    gx, gy = np.meshgrid(np.arange(count), np.arange(count))
    x, y = (np.stack((gx, gy)) + s.dice.random((2, count, count)) * .75).reshape(2, -1) / count
    n = len(x)
    way = s.dice.uniform(-stray, stray, n)
    length, thick = s.dice.uniform(.0040, .0058, n) * scale, s.dice.uniform(.0024, .0031, n) * scale
    # The tips stand in even rows, not the roots: so there are no bald spots.
    x, y = x * s.size[0] - .7 * length * np.cos(way), y * s.size[1] - .7 * length * np.sin(way)
    top, far, off, which = _strokes(s, x, y, way, length, thick, 0, s.dice.uniform(.0020, .0030, n) * scale, s.dice.normal(0, .5, n), (40, 24))
    lot = s.dice.random(n + 1)[which]
    twist = np.sin(2 * np.pi * (far * 1.6 + off * 1.1 + 7 * lot))        # two plies wound round each other
    hair = s.noise(.0005, rough=1.3)
    tone = .8 * far - .4 * off ** 2 + .55 * lot + .22 * twist + .25 * hair
    height = s.soft(top, .0003 * scale) + (1.0e-4 * twist + 8e-5 * hair) * scale
    return height / 5, _spread(s.soft(tone, .00012 * scale), 2.6), _spread(top)


def pile(s):
    """Carpet: cut wool, every tuft lying another way."""
    return _tufts(s, 76, 1, np.pi)


def terry(s):
    """Towels: small loops, close together, all pulled one way in the wash."""
    return _tufts(s, 64, .56, 1.1)


def nap(s):
    """Velvet and plush: a short thick fur, brushed one way."""
    n = 26000
    x, y = s.dice.random((2, n)) * np.array(s.size)[:, None]
    way = s.dice.normal(0, .55, n)
    top, far, off, which = _strokes(s, x, y, way, s.dice.uniform(.0012, .0026, n), .00024, 0, s.dice.uniform(.0003, .0006, n),
                                    s.dice.normal(0, .6, n), (40, 5))
    lot = s.dice.random(n + 1)[which]
    return s.soft(top, .00008) * .22, _spread(1.2 * far - .4 * off ** 2 + .8 * lot), _spread(top)


def hide(s):
    """Leather and vinyl: domed pebbles of every size with a sharp crease round each."""
    border, lot = _cells(s, 44, 44, .95, .05)
    fine, _ = _cells(s, 112, 112, .95)
    dome, small = step(0, .5, border) ** .6, step(0, .45, fine) ** .7
    pore = s.noise(.0004, rough=1.6)
    return 7e-5 * dome * (.7 + .5 * lot) + 1.8e-5 * small + 4e-6 * pore, _spread(dome + .3 * small + .15 * lot, 2.6), _spread(dome + .3 * small)


def paper(s):
    """Fibres a millimetre or two long, felted every way at once."""
    n = 16000
    x, y = s.dice.random((2, n)) * np.array(s.size)[:, None]
    _, _, _, which = _strokes(s, x, y, s.dice.uniform(0, 2 * np.pi, n), s.dice.uniform(.0012, .0030, n), .00016,
                              s.dice.uniform(0, .0002, n), s.dice.uniform(0, .0002, n), s.dice.normal(0, .8, n), (40, 3))
    tooth = s.noise(.0004, rough=1.5)
    lot = s.dice.random(n + 1)[which]
    return s.soft(1.0e-5 * lot, .00009) + 5e-6 * tooth, _spread(s.soft(lot, .00008) + .25 * tooth), _spread(tooth)


def kraft(s):
    """Brown cardboard: fibres that lie more or less one way, a dark fleck of bark here and there. The flutes
    inside, 7 mm apart, just show through. They run across the fibres: up and down on a box that is wider than tall."""
    n = 15000
    x, y = s.dice.random((2, n)) * np.array(s.size)[:, None]
    fleck = s.dice.random(n) < .035
    long = np.where(fleck, s.dice.uniform(.0006, .0016, n), s.dice.uniform(.0015, .0040, n))
    _, _, _, which = _strokes(s, x, y, s.dice.normal(0, .6, n), long, np.where(fleck, .00034, s.dice.uniform(.00022, .00032, n)),
                              fleck * .001, s.dice.uniform(0, .0003, n) + fleck * .001, s.dice.normal(0, .25, n), (32, 5))
    lot = s.dice.random(n + 1) * .8 - 2.0 * np.append(fleck, False)
    fibre = s.soft(lot[which], .0001)
    flute = np.cos(2 * np.pi * s.u * 24)
    tooth = s.noise(.0006, rough=1.4)
    return 8e-6 * fibre + 1.7e-5 * flute + 6e-6 * tooth, _spread(fibre + .25 * tooth + .06 * flute, 3.2), _spread(tooth)


def cork(s):
    """Pressed cork: crumbs of every shade, dark where they meet and where the bark had a pore."""
    border, lot = _cells(s, 38, 38, .8, .22)
    small, tint = _cells(s, 90, 90, .8, .22)
    seam, chip = 1 - step(0, .2, border), 1 - step(0, .2, small)
    pit = step(.52, .72, s.noise(.0022, .0014, 2.0))
    crumb = s.noise(.0006, rough=1.3)
    height = -4e-5 * seam - 2e-5 * chip - 1.1e-4 * pit + 2e-5 * crumb
    return height, _spread(.7 * lot + .8 * tint - .5 * seam - .25 * chip - 1.4 * pit + .3 * crumb, 3), _spread(crumb - pit)


def veins(s):
    """The net of fine veins in a leaf."""
    big, _ = _cells(s, 14, 14, .8, .04)
    fine, _ = _cells(s, 64, 64, .85)
    rib, net = 1 - step(0, .09, big), 1 - step(0, .2, fine)
    skin = s.noise(.0006, rough=1.8)
    return 4e-5 * s.soft(rib, .0001) + 2e-5 * net + 6e-6 * skin, _spread(.8 * rib + .5 * net + .2 * skin, 3), _spread(-net - rib)


def grass(s):
    """A mown lawn from above: blades 3 mm wide, lying every way, the ones underneath in shade."""
    n = 20000
    x, y = s.dice.random((2, n)) * np.array(s.size)[:, None]
    low = s.dice.random(n) * .012
    top, far, off, which = _strokes(s, x, y, s.dice.uniform(0, 2 * np.pi, n), s.dice.uniform(.018, .042, n), s.dice.uniform(.0024, .0038, n),
                                    low, low + .003, s.dice.normal(0, .35, n), (72, 7))
    lot = s.dice.random(n + 1)[which]
    crease = np.exp(-(off * 4) ** 2)
    return (s.soft(top, .0008) - 2e-4 * crease) / 10, _spread(150 * top + .5 * far + .5 * lot - .25 * crease, 2.6), _spread(top)


TILES = {'weave': weave, 'twill': twill, 'stitches': stitches, 'basket': basket, 'pile': pile, 'terry': terry, 'nap': nap, 
         'hide': hide, 'paper': paper, 'kraft': kraft, 'cork': cork, 'veins': veins, 'grass': grass}
