# Run: python tools/draw_clouds.py        (writes godot/textures/clouds.png)
#
# The clouds over the town and round its opening title. Our own drawings: every cloud below is a
# list of billows placed by hand. godot/shaders/clouds.gdshaderinc inks and colours them.
#
# The picture holds distances, not colours, so an edge stays sharp from any distance and one
# drawing serves noon, sunset, night and storms. Mid grey is the line itself:
#   red    distance inside the outline
#   green  distance inside the lit part (the rest of the cloud is in shade)
#   blue   distance inside a pen stroke, where one billow tucks behind another
#   alpha  how squarely a billow faces the light: soft, for a little airbrushed roundness
#
# Each cloud lives in a box from -1 to 1 across and -0.5 to 0.5 up.
import math
import os
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image, ImageDraw

CELL_W, CELL_H = 512, 256
COLUMNS, ROWS = 2, 4
RANGE = 0.1            # the furthest distance the picture holds; clouds.gdshaderinc has the same number
FINE = 4               # drawn this many times larger, then averaged down
LIGHT = (-0.38, 0.925)  # the light comes from above, a little to the left

# Billows: x, y, half width, half height, tilt in degrees. `top` is the crown, drawn back to
# front. `belly` is the broad underside, which joins up softly and never catches the light.
CLOUDS = [
    {   # A tall crown leaning into a long tail on the right.
        'top': [(-.79, -.17, .10, .075, 12), (.57, -.12, .19, .12, -10), (-.27, .15, .13, .12, 10), (.24, .13, .13, .11, -14),
                (.33, .0, .20, .17, -16), (-.52, -.05, .22, .18, 15), (-.03, .15, .27, .27, -10), (.80, -.185, .11, .055, -6)],
        'belly': [(-.58, -.20, .25, .075, 4), (-.10, -.215, .33, .115, 1), (.34, -.215, .26, .09, -3), (.68, -.21, .20, .05, -4)]},
    {   # A low bank. One big shoulder, then a run of small billows.
        'top': [(-.78, -.13, .13, .085, 14), (.72, -.115, .14, .075, -12), (-.09, .07, .11, .10, -8), (.52, -.05, .17, .115, -10),
                (.20, -.02, .22, .165, 4), (-.38, .04, .31, .235, 8)],
        'belly': [(-.60, -.165, .28, .07, 3), (-.18, -.17, .28, .10, -2), (.24, -.165, .24, .075, 2), (.60, -.155, .24, .055, -3)]},
    {   # Two heads of different sizes, the far one higher.
        'top': [(.75, -.14, .13, .085, -10), (.36, .13, .22, .245, -12), (.57, .03, .16, .15, -20), (.06, .02, .17, .16, 0),
                (-.72, -.14, .15, .095, 14), (-.56, .04, .13, .12, 20), (-.33, .02, .27, .23, 12)],
        'belly': [(-.54, -.19, .29, .08, 4), (-.06, -.21, .30, .105, -1), (.44, -.20, .34, .095, -2)]},
    {   # A small round-shouldered puff that trails off to one side.
        'top': [(-.50, -.10, .15, .10, 16), (-.25, .06, .15, .15, 14), (.40, -.06, .20, .14, -14), (.06, .06, .28, .25, -6),
                (.67, -.135, .13, .065, -6)],
        'belly': [(-.34, -.155, .27, .075, 3), (.12, -.17, .30, .10, -1), (.56, -.155, .24, .05, -3)]},
    {   # A long shelf with a hump near its left end.
        'top': [(-.80, -.09, .11, .065, 12), (.76, -.085, .13, .055, -6), (-.13, .06, .11, .085, -14), (.47, -.05, .20, .09, -5),
                (.10, -.02, .24, .13, -6), (-.60, .0, .16, .12, 16), (-.38, .05, .22, .19, 4)],
        'belly': [(-.60, -.115, .29, .06, 2), (-.10, -.13, .30, .075, 0), (.36, -.12, .27, .055, 1), (.68, -.11, .20, .038, -2)]},
    {   # A heavy tower with stacked shoulders.
        'top': [(-.13, .25, .19, .165, 8), (.12, .21, .17, .16, -10), (.31, .10, .19, .17, -16), (.66, -.13, .16, .105, -12),
                (-.65, -.10, .17, .115, 14), (-.36, .05, .24, .22, 14), (.45, -.05, .20, .16, -10), (.08, -.01, .29, .24, -3)],
        'belly': [(-.48, -.195, .29, .09, 3), (-.02, -.21, .30, .125, 0), (.46, -.20, .31, .09, -3)]},
    {   # A wind-drawn bank, stepping down to the left.
        'top': [(-.82, -.135, .10, .05, 8), (-.58, -.09, .19, .10, 13), (.75, -.08, .14, .10, -14), (.55, .06, .16, .15, -16),
                (.06, .09, .12, .10, 14), (-.18, -.01, .25, .165, 14), (.29, .06, .28, .235, 5)],
        'belly': [(-.56, -.145, .29, .052, 3), (-.08, -.165, .29, .085, 1), (.38, -.17, .29, .105, -2), (.70, -.14, .18, .06, -4)]},
    {   # A scrap: two soft swells and a trailing edge.
        'top': [(-.56, -.075, .15, .065, 10), (.18, .015, .11, .075, -12), (.38, -.05, .22, .10, -10), (-.12, .0, .26, .16, 7)],
        'belly': [(-.38, -.10, .30, .05, 2), (.05, -.115, .28, .068, 0), (.44, -.10, .27, .042, -3)]},
]


def grid():
    x = (np.arange(CELL_W * FINE) + .5) / (CELL_W * FINE) * 2 - 1
    y = .5 - (np.arange(CELL_H * FINE) + .5) / (CELL_H * FINE)
    return np.meshgrid(x, y)


def wobble(x, y, n):
    """A slow, uneven drift, so that no billow keeps a compass-drawn edge."""
    a = n * 1.7
    return (x + .013 * np.sin(5.3 * y + 3.1 * x + a) + .0065 * np.sin(11.7 * y - 6.1 * x + 2.3 * a),
            y + .012 * np.sin(4.9 * x - 2.7 * y + 1.9 * a) + .0055 * np.sin(12.9 * x + 5.3 * y + .7 * a))


def billow(x, y, lobe, grow=1., shift=(0., 0.)):
    """Roughly the distance outside one billow (negative inside), and its outward slope."""
    cx, cy, rx, ry, tilt = lobe
    c, s = math.cos(math.radians(tilt)), math.sin(math.radians(tilt))
    dx, dy = x - cx - shift[0], y - cy - shift[1]
    u, v = (c * dx + s * dy) / (rx * grow), (c * dy - s * dx) / (ry * grow)
    # Fuller than an ellipse at the shoulders.
    r = (np.abs(u) ** 2.25 + np.abs(v) ** 2.25) ** (1 / 2.25)
    return (r - 1) * min(rx, ry) * grow, u, v


def join(a, b, k):
    """The nearer of two distances, with the valley between them filled over a width k."""
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k * .25


def all_joined(parts, k):
    out = parts[0]
    for part in parts[1:]:
        out = join(out, part, k)
    return out


def _nearest(f):
    """Squared distance to the nearest zero along each row (Felzenszwalb's lower envelope is
    overkill here: the picture only holds distances up to RANGE, so a short search is exact)."""
    reach = math.ceil(RANGE * CELL_H * FINE) + 2
    best = f.copy()
    for step in range(1, reach):
        cost = step * step
        best[:, step:] = np.minimum(best[:, step:], f[:, :-step] + cost)
        best[:, :-step] = np.minimum(best[:, :-step], f[:, step:] + cost)
    return best


def without_holes(mask):
    """Only what the open sky can reach is outside: a gap between billows is still cloud."""
    picture = Image.fromarray(mask.astype(np.uint8) * 255).copy()   # fromarray's own is read-only
    ImageDraw.floodfill(picture, (0, 0), 128)
    return np.asarray(picture) != 128


def inside_distance(mask):
    """Signed distance to the edge of a mask in cloud units, positive inside."""
    far = 1e6
    def one(m):
        return np.sqrt(_nearest(_nearest(np.where(m, 0., far).astype(np.float32)).T).T)
    return (one(~mask) - one(mask)) / (CELL_H * FINE)


def strokes(cloud, x, y, body):
    """Pen strokes that carry on from the notch between two billows, thinning to nothing."""
    out = np.full(x.shape, -RANGE)
    tops = cloud['top']
    for i, lobe in enumerate(tops):
        others = [l for k, l in enumerate(tops) if k != i] + cloud['belly']
        cx, cy, rx, ry, tilt = lobe
        c, s = math.cos(math.radians(tilt)), math.sin(math.radians(tilt))
        a = np.linspace(0, math.tau, 720, endpoint=False)
        u = np.sign(np.cos(a)) * np.abs(np.cos(a)) ** (2 / 2.25) * rx
        v = np.sign(np.sin(a)) * np.abs(np.sin(a)) ** (2 / 2.25) * ry
        px, py = cx + c * u - s * v, cy + s * u + c * v
        depth = np.min([billow(px, py, l)[0] for l in others], axis=0)
        # Only a billow in front of its neighbour has an edge to draw: earlier ones are behind.
        front = np.min([billow(px, py, l)[0] for l in tops[i + 1:]] or [np.ones_like(px)], axis=0)
        hidden = depth < 0
        for way in (1, -1):
            order = np.arange(720) if way == 1 else np.arange(720)[::-1]
            starts = [n for n in range(720) if hidden[order[n]] and not hidden[order[n - 1]]]
            for n in starts:
                # A stroke grows out of the outline. The underside stays open.
                at = order[n]
                column = int((px[at] * .5 + .5) * body.shape[1])
                row = int((.5 - py[at]) * body.shape[0])
                if py[at] < cy - ry * .3 or abs(body[row, column]) > .022:
                    continue
                length = (.105 + .055 * math.sin(7.7 * i + 2.1 * way + 9 * cx)) * (.7 + 1.5 * min(rx, ry))
                gone, last = 0., order[n]
                for m in range(n, n + 360):
                    at = order[m % 720]
                    gone += math.hypot(px[at] - px[last], py[at] - py[last])
                    last = at
                    if gone > length or front[at] < 0:
                        break
                    width = .0068 * (1 - gone / length) ** .7
                    out = np.maximum(out, width - np.hypot(x - px[at], y - py[at]))
    return out


def draw(cloud, n):
    x0, y0 = grid()
    x, y = wobble(x0, y0, n)
    tops = [billow(x, y, l) for l in cloud['top']]
    crown = all_joined([t[0] for t in tops], .014)
    belly = all_joined([billow(x, y, l)[0] for l in cloud['belly']], .055)
    body = without_holes(join(crown, belly, .035) < 0)
    # The lit part: each billow again, a little smaller and nudged towards the light.
    lit = all_joined([billow(x, y, l, .93, (LIGHT[0] * .045 * (.5 + l[3] * 2.4), LIGHT[1] * .062 * (.5 + l[3] * 2.4)))[0]
                      for l in cloud['top']], .075) < 0
    # Roundness, from the billow in front at each point.
    face = np.full(x.shape, .25)
    for d, u, v in tops:
        towards = np.clip(.5 + .5 * (u * LIGHT[0] + v * LIGHT[1]), 0, 1)
        weight = np.clip(.5 - d / .05, 0, 1)
        face = face * (1 - weight) + towards * weight
    outline = inside_distance(body)
    fields = [outline, inside_distance(lit), strokes(cloud, x, y, outline)]
    cell = np.stack([np.clip(f / RANGE * .5 + .5, 0, 1) for f in fields] + [face], axis=-1)
    small = cell.reshape(CELL_H, FINE, CELL_W, FINE, 4).mean(axis=(1, 3))
    edge = np.concatenate([small[0, :, 0], small[-1, :, 0], small[:, 0, 0], small[:, -1, 0]])
    assert edge.max() < .32, f'cloud {n} is too close to the edge of its box'
    return small


def main():
    atlas = np.zeros((CELL_H * ROWS, CELL_W * COLUMNS, 4))
    with ProcessPoolExecutor() as pool:
        for n, cell in enumerate(pool.map(draw, CLOUDS, range(len(CLOUDS)))):
            top, left = n // COLUMNS * CELL_H, n % COLUMNS * CELL_W
            atlas[top:top + CELL_H, left:left + CELL_W] = cell
    out = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'godot', 'textures', 'clouds.png')
    Image.fromarray(np.round(atlas * 255).astype(np.uint8), 'RGBA').save(out, optimize=True)
    print('wrote', out, os.path.getsize(out) // 1024, 'KB')


if __name__ == '__main__':
    main()
