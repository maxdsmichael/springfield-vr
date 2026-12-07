# Run: python tools/draw_tablecloth.py        (writes rooms/dining-room/textures/tablecloth.png)
# The game's dining tablecloth is a 256x128 texture drawn for a table 3.8 m long. Our table is 1.8 m,
# so its wavy hem came out squeezed to a blurry zigzag, worst on the short ends, which use the same strip
# of the picture. This redraws it sharp at 1024x1024, laid out like the original so the cloth's existing
# mapping fits (square, not wide: the short ends squeeze the picture sideways, and a wide picture there is
# blurred from across the room, so the hem lines blur with it): plain cream everywhere, and the two wavy ink lines of the hem along the bottom strip
# (from 4.5% to 23% up the picture), with fewer, wider waves so they look right once squeezed.
import math
import os
import random
from PIL import Image, ImageDraw

S = 2                                   # draw at double size, then shrink for smooth edges
W, H = 1024 * S, 1024 * S
CREAM, INK = '#FEF2BE', '#201C18'       # the game's cloth colour and its ink
LINE = 10 * S                           # about 1.7 cm wide on the cloth: thick enough to stay a line from across the room
WAVES = 5                               # across the strip: about 0.33 m each on the long sides, 0.17 m on the ends
rng = random.Random(7)

im = Image.new('RGB', (W, H), CREAM)
d = ImageDraw.Draw(im)


def hem(v: float, phase: float) -> None:
    """One wavy ink line along the whole picture, its middle `v` up from the bottom (0 to 1)."""
    bumps = [(rng.uniform(0.7, 1.0), rng.uniform(-0.25, 0.25)) for _ in range(WAVES * 2 + 2)]
    pts = []
    for i in range(801):
        u = i / 800
        t = (u - 0.067) / 0.905 * WAVES + phase          # waves counted from where the long sides start
        amp, wobble = bumps[max(0, min(len(bumps) - 1, int(t * 2) + 1))]
        y = v + 0.011 * amp * math.sin(2 * math.pi * t + wobble)
        pts.append((u * W, (1 - y) * H))
    d.line(pts, fill=INK, width=LINE, joint='curve')


hem(0.152, 0.0)
hem(0.082, 0.35)

out = os.path.join(os.path.dirname(__file__), '..', 'rooms', 'dining-room', 'textures', 'tablecloth.png')
os.makedirs(os.path.dirname(out), exist_ok=True)
im.resize((W // S, H // S), Image.LANCZOS).save(out, optimize=True)
print('wrote', os.path.normpath(out))
