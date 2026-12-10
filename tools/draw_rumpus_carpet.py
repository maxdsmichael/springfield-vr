# Run: python tools/draw_rumpus_carpet.py        (writes rooms/rumpus-room/textures/carpet.png)
# The rumpus room's carpet: a noughts-and-crosses pattern, as the show draws the room in most seasons.
# Our own drawing in plain shapes: the house's teal, a navy grid of 1.1 m squares, and a pink cross or
# a purple nought in each square, turn about. The room is 4.4 m square, so the picture is four squares
# each way. The spec lays it across the whole floor ("floor_picture", docs/room-spec.md).
import os
from PIL import Image, ImageDraw

S = 2                                   # draw at double size, then shrink for smooth edges
N = 4                                   # squares each way
CELL = 256 * S
TEAL, NAVY, PINK, PURPLE = '#2F8C74', '#1F3A6B', '#E889B8', '#8E63B8'   # docs/style.md: carpet, and the house's pink and purple
LINE = 14 * S                           # the grid: about 6 cm on the floor
MARK = 20 * S                           # a cross's or a nought's stroke: about 9 cm
R = CELL * 0.27                         # half a mark's width: marks are about 0.6 m across

im = Image.new('RGB', (N * CELL, N * CELL), TEAL)
d = ImageDraw.Draw(im)
for i in range(1, N):
    d.line([(i * CELL, 0), (i * CELL, N * CELL)], fill=NAVY, width=LINE)
    d.line([(0, i * CELL), (N * CELL, i * CELL)], fill=NAVY, width=LINE)
for i in range(N):
    for j in range(N):
        x, y = (i + 0.5) * CELL, (j + 0.5) * CELL
        if (i + j) % 2:
            d.ellipse([x - R, y - R, x + R, y + R], outline=PURPLE, width=MARK)
        else:
            d.line([(x - R, y - R), (x + R, y + R)], fill=PINK, width=MARK)
            d.line([(x - R, y + R), (x + R, y - R)], fill=PINK, width=MARK)

out = os.path.join(os.path.dirname(__file__), '..', 'rooms', 'rumpus-room', 'textures', 'carpet.png')
os.makedirs(os.path.dirname(out), exist_ok=True)
im.resize((N * CELL // S, N * CELL // S), Image.LANCZOS).save(out, optimize=True)
print('wrote', os.path.normpath(out))
