"""Metal: along the sheet is the way it was brushed.

A polished thing is flatter than a sheet can hold: a slope is kept in 255 steps, and a buffed knob would
use two of them. So these are drawn deeper than they are, and `relief` in rooms/stuff.json takes them back.
"""
import numpy as np

from . import step


def as_steep(s, height, slope):
    """The height, made so deep that its slopes are this much on average."""
    x, y = s.slopes(height)
    return height * slope / np.sqrt((x ** 2 + y ** 2).mean())


def level(picture, spread):
    """0 on average, and most of it within the spread. The few brightest specks are cut off."""
    picture = picture - picture.mean()
    return np.clip(picture * spread / picture.std(), -1, 1)


def strokes(s, length, width, widest, turns=(0,), lean=0.):
    """Lines about this long, equally strong at every width from the finest to the widest: what a belt of grit
    leaves. That is why you still see it an arm's length away, where the finest lines have run together.
    turns: the ways they run. lean: 1 gives a height with slopes like that, not a picture."""
    keep = 0
    for turn in turns:
        along = s.fx * np.cos(turn) + s.fy * np.sin(turn)
        across = np.abs(s.fy * np.cos(turn) - s.fx * np.sin(turn))
        band = (across * widest) ** 2 / (1 + (across * widest) ** 2) / (1 + (across * width) ** 4) / (1 + (along * length) ** 2)
        keep = keep + (band / np.maximum(across, .5 / max(s.size)) ** lean) ** 2
    return np.fft.ifft2(np.fft.fft2(s.dice.standard_normal((s.n, s.n))) * np.sqrt(keep)).real


def flakes(s, size):
    """The sheet cut up into flakes about this large: for every spot the flake's number, where it is in the
    flake (two distances from its middle), and how far it is from the edge between two flakes."""
    many = np.rint(np.array(s.size) / size).astype(int)
    pitch = np.array(s.size) / many
    middle = s.dice.random((many[1], many[0], 2))
    bent = [size * .2 * s.noise(size * 3, rough=4) for _ in range(2)]      # or you would see the rows they are sown in
    x, y = ((at + by) / p + 9 for at, by, p in zip((s.x, s.y), bent, pitch))
    gx, gy = x.astype(int), y.astype(int)
    best, second = np.full((2, s.n, s.n), 1e9)
    number, dx, dy = np.zeros((s.n, s.n), int), np.zeros_like(x), np.zeros_like(x)
    for j in -1, 0, 1:
        for i in -1, 0, 1:
            here = (gy + j) % many[1] * many[0] + (gx + i) % many[0]
            px, py = x - gx - i - middle[..., 0].flat[here], y - gy - j - middle[..., 1].flat[here]
            far = np.sqrt(px * px + py * py)
            near = far < best
            second = np.where(near, best, np.minimum(second, far))
            for old, new in (number, here), (best, far), (dx, px), (dy, py):
                np.copyto(old, new, where=near)
    return number, dx * pitch[0], dy * pitch[1], (second - best) / 2 * pitch.mean()


def brushed(s):
    """A sheet of steel off the belt: lines from a tenth of a millimetre to a few millimetres wide, not quite parallel."""
    groove = strokes(s, .045, .00025, .004, (-.02, 0, .02), 1.)
    return as_steep(s, groove, .12), level(strokes(s, .03, .00025, .003), .33), level(strokes(s, .06, .0003, .004), .33)


def cast(s):
    """Sand-cast iron: the print of the sand it was poured in."""
    sand = np.minimum(s.noise(.0012, rough=2.6), .25)
    fine = s.noise(.0005, rough=2.)
    pit = step(.45, .8, s.noise(.0022, rough=2.2))
    return 6.5e-5 * sand + 1.2e-5 * fine - 7.5e-5 * pit, level(sand + .2 * fine - .8 * pit, .33), level(sand - pit, .33)


def hairs(s, count, length):
    """Scratches one speck wide, each its own way, a little bent and thinner at the ends. 0 to about 1."""
    out = np.zeros(s.n * s.n)
    along = np.linspace(-1, 1, int(length / s.size[0] * s.n * 4))
    for _ in range(count):
        reach, way, bend, strong = length / 2 * s.dice.uniform(.2, 1), s.dice.uniform(0, 2 * np.pi), s.dice.uniform(-.25, .25), s.dice.uniform(.3, 1)
        turn = way + bend * along
        x, y = (s.dice.random(2)[:, None] + np.cumsum([np.cos(turn), np.sin(turn)], axis=1) * (along[1] - along[0]) * reach / np.array(s.size)[:, None]) * s.n
        ix, iy = np.floor(x).astype(int), np.floor(y).astype(int)
        weight = strong * (1 - along ** 2) * reach * (along[1] - along[0]) / s.size[0] * s.n
        for i in 0, 1:
            for j in 0, 1:
                np.add.at(out, (iy + j) % s.n * s.n + (ix + i) % s.n, weight * np.abs(1 - i - x + ix) * np.abs(1 - j - y + iy))
    return np.minimum(out.reshape(s.n, s.n), 1.2)


def worn(s):
    """Polished, and wiped a thousand times: clean but for hair lines, which only show where a light is mirrored."""
    hair = hairs(s, 220, .035) + .35 * hairs(s, 700, .02)
    return -5e-6 * hair, level(-hair, .15), level(-hair, .1)


def spangle(s):
    """Hot-dip zinc: it freezes in flakes a fingertip wide, each a fern of crystals that lies its own way."""
    number, dx, dy, edge = flakes(s, .016)
    many = number.max() + 1
    way = s.dice.uniform(0, 2 * np.pi, many)[number]
    along, across = dx * np.cos(way) + dy * np.sin(way), dy * np.cos(way) - dx * np.sin(way)
    fern = np.abs(across) * .5 + along * .866 + s.dice.uniform(0, 1, many)[number]
    rib = np.interp((fern / .00045) % 256, np.arange(257), np.resize(s.dice.uniform(-1, 1, 256), 257))
    shade = s.dice.permutation(np.linspace(-1, 1, many))[number]
    seam = 1 - step(0, .0004, edge)
    return 1e-5 * rib - 1.5e-5 * seam, level(shade + .3 * rib - .5 * seam, .45), level(.8 * shade + .4 * rib, .4)


def orange_peel(s):
    """Sprayed paint that has flowed out: the skin of an orange. All waves and no grain, or a gloss looks frosted."""
    peel = s.noise(.006, rough=4.5)
    return as_steep(s, peel, .1), level(peel, .33), level(peel, .015)


TILES = {'brushed_metal': brushed, 'cast_metal': cast, 'worn_metal': worn, 'spangle': spangle, 'orange_peel': orange_peel}
