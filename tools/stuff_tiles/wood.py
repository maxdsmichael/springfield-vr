"""Wood: along the sheet is along the grain.

A board shows how the tree grew. Every pattern here starts from the same made-up trunk: a number that says in
which year each spot grew. Where a saw runs close to the middle of the tree the years open into tall pointed
arches. Everywhere else they are straight lines. What tells one wood from another is what a year looks like:
pine has a thin dark line, oak a row of open pores, mahogany hardly anything.
"""
import numpy as np

from . import step


class _Trunk:
    """The years in a sheet. Widths are in metres on the face of the board.

    year: how wide one is. arches: how many tips there are along the sheet. heart: how far the arches reach to
    each side. wander: how far the lines sway. knots: where, 0 to 1 along and across, and how large."""

    HEARTS = .58      # the arches lie at 0 and here, not halfway: a board is never the same on both sides

    def __init__(self, s, year: float, arches: int, heart: float, wander: float, knots=()):
        n, (length, width) = s.n, s.size
        # Across the sheet the years count up, then down again, so that it repeats.
        v = np.arange(n * 4) / (n * 4)
        edge = np.minimum(np.minimum(v, 1 - v), abs(v - self.HEARTS)) * width
        steep = np.sin(np.clip(edge / heart, 0, 1) * np.pi / 2)
        steep = np.where(v < self.HEARTS, steep / steep[v < self.HEARTS].sum(), -steep / steep[v >= self.HEARTS].sum())
        count = np.cumsum(steep) * width * .5 / year
        sway = s.noise(length * .7, width * .4, 3) * wander + s.noise(.06, .02, 2.6) * wander * .06
        self.t = np.interp((s.v + sway / width) % 1, v, count) + s.u * arches
        # Trees have good and bad years: no two lines are the same distance apart, or the same strength.
        gaps = s.dice.uniform(.5, 1.7, arches)
        gaps *= arches / gaps.sum()
        ends = np.concatenate(([0], np.cumsum(gaps)))
        self.knot, self.rim = np.zeros((n, n)), np.zeros((n, n))
        for u, v0, size in knots:
            du, dv = (s.u - u + .5) % 1 - .5, (s.v - v0 + .5) % 1 - .5
            here = self.t + (u + du - s.u) * arches                    # the same years, counted on past the edge of the sheet
            away = np.hypot(du * length * .75, dv * width) / size
            middle = here[int(v0 * n), int(u * n)]
            # The years part in front of the branch and close behind it, as water does round a post.
            round_it = (here - middle) * (1 - 1 / np.maximum(away, 1) ** 2)
            self.t += middle + np.where(away > 1, round_it, (away - 1) * size / .0014) - here
            self.knot = np.maximum(self.knot, 1 - step(.9, 1.1, away))
            self.rim = np.maximum(self.rim, np.exp(-((away - 1) * size / .0009) ** 2))
        along = np.roll(self.t, -1, 1) - np.roll(self.t, 1, 1)
        along[:, [0, -1]] += arches
        over = np.roll(self.t, -1, 0) - np.roll(self.t, 1, 0)
        steep = np.hypot(along * n / length / 2, over * n / width / 2)
        count = np.interp(self.t % arches, ends, np.arange(arches + 1))
        which = np.minimum(count.astype(int), arches - 1)
        self.part = count - which                                             # 0 in spring, 1 in autumn
        self.year = np.minimum(gaps[which] / np.maximum(steep, 1e-3), .05)    # how wide this year is here
        self.strong = s.dice.uniform(.5, 1, arches)[which]

    def autumn(self, most: float, share: float = .3) -> np.ndarray:
        """The dark line that ends a year: it fades in and stops dead."""
        return np.exp(-(1 - self.part) * self.year / np.minimum(self.year * share, most)) * self.strong

    def spring(self, most: float, share: float = .35) -> np.ndarray:
        """The first growth of a year."""
        reach = np.minimum(self.year * share, most)
        return 1 - step(.6, 1.15, self.part * self.year / reach)


def _level(s, picture: np.ndarray) -> np.ndarray:
    """0 on average, and also in every patch of a few centimetres: arches have fewer lines than the straight
    grain beside them, and from across the room that would make pale stripes. What is past -1 or 1 is cut off."""
    picture = picture - s.soft(picture, .05, .014)
    for _ in range(3):
        picture = np.clip(picture - picture.mean(), -1, 1)
    return picture


def _dashes(s, density, length: float, width: float) -> np.ndarray:
    """Short strokes along the grain. density: how many in a square centimetre."""
    cell = s.size[0] * s.size[1] / s.n ** 2 * 1e4
    dots = (s.dice.random((s.n, s.n)) < density * cell) * s.dice.uniform(.5, 1, (s.n, s.n))
    x, y = np.minimum(s.u, 1 - s.u) * s.size[0], np.minimum(s.v, 1 - s.v) * s.size[1]
    stamp = np.sqrt(np.clip(1 - (x / length * 2) ** 2, 0, 1)) * np.exp(-(y / width * 2) ** 2)
    return np.clip(np.fft.irfft2(np.fft.rfft2(dots) * np.fft.rfft2(stamp), (s.n, s.n)), 0, 1)


def fine(s):
    """Pine: thin dark lines in pale wood, a small knot here and there."""
    wood = _Trunk(s, .0050, 16, .03, .012, [(.18, .31, .0060), (.68, .76, .0080)])
    line = s.soft(wood.autumn(.0012), .0002, .0003)
    fibre = s.noise(.06, .0008, 1.1)
    tone = -.8 * line + .28 * fibre - .18 * wood.knot - .5 * wood.rim
    return 1.0e-5 * line + 8e-6 * fibre, _level(s, tone), _level(s, .3 * fibre + .3 * line)


def open_grain(s):
    """Oak, ash: every spring leaves a row of open pores. They look like short dark strokes."""
    wood = _Trunk(s, .0056, 15, .034, .014)
    spring = wood.spring(.0032)
    pore = np.maximum(_dashes(s, 30 * spring + 1, .0045, .0003), _dashes(s, 10 * spring + .8, .010, .00035))
    ray = _dashes(s, 1.5 * (1 - spring), .014, .0004)
    fibre = s.noise(.05, .0008, 1.1)
    tone = -.9 * pore - .10 * spring - .22 * ray + .16 * fibre
    return -4e-5 * pore + 6e-6 * fibre, _level(s, tone), _level(s, -.8 * pore + .2 * fibre)


def ribbon(s):
    """Mahogany: close and even, with short fine pores and a quiet silky stripe."""
    wood = _Trunk(s, .010, 9, .03, .012)
    pore = _dashes(s, 14, .0055, .0003)
    silk = s.noise(.5, .005, 1.8)
    fibre = s.noise(.05, .0008, 1.1)
    line = s.soft(wood.autumn(.0008), .0002, .0003)
    tone = -.7 * pore - .35 * line + .2 * silk + .2 * fibre
    return -6e-6 * pore + 3e-6 * fibre, _level(s, tone), _level(s, -.3 * pore + .3 * silk)


def rough(s):
    """Sawn timber that has been out in the rain: the hard lines stand up, a few long cracks, the marks of the saw."""
    wood = _Trunk(s, .0062, 14, .032, .014, [(.31, .70, .0085), (.77, .24, .0060)])
    line = s.soft(wood.autumn(.0017, .4), .0003, .0004)
    fibre = s.noise(.05, .0011, 1.0)
    crack = step(.74, .92, s.noise(.22, .0020, 1.9)) * (1 - wood.knot)
    saw = s.noise(.0030, .06, 2.4)
    tone = -.75 * line + .3 * fibre - crack - .2 * wood.knot - .5 * wood.rim
    return 1.8e-4 * line + 6e-5 * fibre - 6e-4 * crack + 3e-5 * saw, _level(s, tone), _level(s, -.5 * crack + .2 * fibre)


def end(s):
    """Where a board is sawn off: arcs of years, and the pores end on."""
    gaps = s.dice.uniform(.5, 1.7, 56)
    ends = np.concatenate(([0], np.cumsum(gaps))) / gaps.sum()
    # The years lie flat in the board and curl up at its sides, so that its face can show arches.
    arc = np.interp((s.u + np.cos(s.v * 2 * np.pi) * .09 + s.noise(.05, rough=2.6) * .004) % 1, ends, np.arange(57))
    line = s.soft(np.exp(-(1 - arc % 1.0) * 5), .0003) * s.dice.uniform(.5, 1, 57)[arc.astype(int)]
    pore = step(.35, .6, s.noise(.0011, rough=2))
    return -3e-5 * pore, _level(s, -line - .4 * pore), _level(s, -.6 * pore)


def brushed(s):
    """Oil paint on wood: the lines the bristles leave, and under them the grain, almost filled."""
    wood = _Trunk(s, .0066, 13, .034, .013)
    line = s.soft(wood.autumn(.0016), .0005, .0005)
    stroke = s.noise(.20, .0013, 1.2)
    # Where a bristle dragged, a line is deeper than its neighbours and runs on for a hand's width.
    drag = step(.45, .8, s.noise(.18, .0012, 1.6))
    return (2.2e-5 * stroke - 3e-5 * drag - 3e-5 * line,
            _level(s, .35 * stroke - .55 * drag - .6 * line), _level(s, .4 * stroke - .5 * drag - .3 * line))


def _plates(s, long: float, wide: float) -> np.ndarray:
    """Long plates that fit together. Gives the distance to the nearest edge of one, in metres."""
    rows, columns = round(s.size[1] / wide), round(s.size[0] / long)
    at = s.dice.uniform(.08, .92, (2, rows, columns))
    x = s.u * columns + s.noise(.12, .03, 2) * .3
    y = s.v * rows + s.noise(.13, .02, 1.8) * .5
    near = np.full((2, s.n, s.n), 9.0)
    for i in (-1, 0, 1):
        for j in (-1, 0, 1):
            row, column = np.floor(y).astype(int) + i, np.floor(x).astype(int) + j
            dx = column + at[0, row % rows, column % columns] - x
            dy = row + at[1, row % rows, column % columns] - y
            away = np.hypot(dx, dy)
            near[1] = np.minimum(near[1], np.maximum(near[0], away))
            near[0] = np.minimum(near[0], away)
    apart = near[1] - near[0]
    return apart / np.maximum(s.soft(np.hypot(*s.slopes(apart)), .0015), .25 / wide)


def bark(s):
    """An old oak: long ridges with deep cracks between them, some broken across."""
    away = _plates(s, .20, .023)
    wide = .0022 * (1 + .9 * s.noise(.07, .03, 2))
    crust = s.noise(.030, .0036, .9)
    crack = np.exp(-(away / wide) ** 2)
    ridge = 1 - np.exp(-away / .005)
    return (3.4e-3 * ridge - 1.0e-3 * crack + 6e-4 * crust,
            _level(s, -.9 * crack + .2 * ridge + .5 * crust), _level(s, -crack))


TILES = {'wood_fine': fine, 'wood_open': open_grain, 'wood_ribbon': ribbon, 'wood_rough': rough, 'wood_end': end,
         'brushed_paint': brushed, 'bark': bark}
