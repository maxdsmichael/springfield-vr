# Run: python tools/draw_portraits.py     (writes rooms/tv-room/textures/portrait_homer.png and portrait_marge.png)
# The game's two wall portraits are 128x128 textures and look blurry in the headset. This redraws them
# from plain shapes at 1024x1024: flat colours and one even ink line, like the show. Each fills the
# whole picture, as the originals do, so the existing mapping fits.
import os
from PIL import Image, ImageDraw

S = 2                       # draw at double size, then shrink for smooth edges
N = 1024 * S
INK, LINE = '#1A1010', 9 * S
SKIN, WHITE = '#FED41D', '#FFFFFF'


class Picture:
    def __init__(self, background: str):
        self.im = Image.new('RGB', (N, N), background)
        self.d = ImageDraw.Draw(self.im)

    def oval(self, cx, cy, rx, ry, fill, line=True):      # middle and half sizes, as fractions of the picture
        if line:
            self.d.ellipse([(cx - rx) * N - LINE, (cy - ry) * N - LINE, (cx + rx) * N + LINE, (cy + ry) * N + LINE], fill=INK)
        self.d.ellipse([(cx - rx) * N, (cy - ry) * N, (cx + rx) * N, (cy + ry) * N], fill=fill)

    def shape(self, pts, fill):
        pts = [(x * N, y * N) for x, y in pts]
        self.d.polygon(pts, fill=fill)
        self.d.line(pts + pts[:2], fill=INK, width=LINE, joint='curve')

    def stroke(self, pts):
        self.d.line([(x * N, y * N) for x, y in pts], fill=INK, width=LINE, joint='curve')

    def arc(self, cx, cy, rx, ry, start, end):
        self.d.arc([(cx - rx) * N, (cy - ry) * N, (cx + rx) * N, (cy + ry) * N], start, end, fill=INK, width=LINE)

    def eyes(self, left, right, y, r):
        for x in (left, right):
            self.oval(x, y, r, r, WHITE)
            self.oval(x + r * 0.15, y, r * 0.14, r * 0.14, INK, line=False)

    def save(self, name: str) -> None:
        folder = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'rooms', 'tv-room', 'textures')
        self.im.resize((N // S, N // S), Image.LANCZOS).save(os.path.join(folder, name))
        print('wrote', name)


def homer() -> None:
    p = Picture('#5FA8E0')
    p.shape([(0.08, 1.02), (0.14, 0.86), (0.36, 0.78), (0.66, 0.80), (0.86, 0.90), (0.92, 1.02)], WHITE)   # shirt
    p.shape([(0.36, 0.60), (0.36, 0.84), (0.50, 0.90), (0.62, 0.82), (0.62, 0.60)], SKIN)                # neck
    p.shape([(0.34, 0.80), (0.50, 0.92), (0.44, 0.99), (0.28, 0.86)], WHITE)                             # collar
    p.shape([(0.64, 0.80), (0.50, 0.92), (0.58, 0.99), (0.72, 0.86)], WHITE)
    p.oval(0.30, 0.50, 0.045, 0.055, SKIN)                                                               # ear
    p.oval(0.50, 0.56, 0.19, 0.14, SKIN)                                                                 # jaw
    p.oval(0.49, 0.36, 0.21, 0.28, SKIN)                                                                 # head
    p.oval(0.495, 0.50, 0.175, 0.13, SKIN, line=False)                                                   # no line where the two meet
    p.arc(0.47, 0.07, 0.10, 0.07, 180, 360)                                                              # two hairs
    p.arc(0.54, 0.08, 0.10, 0.07, 180, 360)
    p.stroke([(0.30, 0.40), (0.325, 0.345), (0.34, 0.40), (0.365, 0.345), (0.38, 0.40)])                 # the zigzag over the ear
    p.oval(0.60, 0.66, 0.17, 0.115, '#D1B271')                                                           # muzzle
    p.stroke([(0.47, 0.67), (0.60, 0.70), (0.74, 0.665)])                                                # mouth
    p.eyes(0.52, 0.675, 0.42, 0.082)
    p.oval(0.63, 0.525, 0.062, 0.042, SKIN)                                                              # nose
    p.save('portrait_homer.png')


def marge() -> None:
    p = Picture('#35BDB5')
    hair = '#2F58D6'
    p.shape([(0.18, 1.02), (0.24, 0.90), (0.42, 0.84), (0.62, 0.84), (0.80, 0.92), (0.84, 1.02)], '#9BCB3C')   # dress
    p.shape([(0.44, 0.66), (0.44, 0.87), (0.52, 0.90), (0.60, 0.86), (0.60, 0.66)], SKIN)               # neck
    for i in range(9):                                                                                   # the beehive: a column of curls
        y = 0.07 + i * 0.055
        for x in (0.33, 0.67):
            p.oval(x, y, 0.045, 0.04, hair)
    p.oval(0.50, 0.07, 0.17, 0.065, hair)
    p.d.rectangle([0.33 * N, 0.07 * N, 0.67 * N, 0.56 * N], fill=hair)
    p.oval(0.40, 0.56, 0.10, 0.09, hair)                                                                 # hair behind the ear
    p.oval(0.56, 0.56, 0.155, 0.15, SKIN)                                                                # face
    p.shape([(0.40, 0.47), (0.45, 0.40), (0.52, 0.43), (0.60, 0.39), (0.68, 0.43), (0.72, 0.47), (0.56, 0.44)], hair)   # hairline
    p.eyes(0.555, 0.675, 0.53, 0.068)
    for x in (0.555, 0.675):                                                                             # lashes
        for dx in (-0.03, 0.0, 0.03):
            p.stroke([(x + dx, 0.465), (x + dx * 1.5, 0.435)])
    p.oval(0.635, 0.60, 0.04, 0.028, SKIN)                                                               # nose
    p.stroke([(0.54, 0.655), (0.62, 0.67), (0.69, 0.65)])                                                # mouth
    for i in range(6):                                                                                   # red necklace
        p.oval(0.415 + i * 0.043, 0.80 + 0.03 * (1 - abs(i - 2.5) / 2.5), 0.024, 0.024, '#E0342B')
    p.save('portrait_marge.png')


if __name__ == '__main__':
    homer()
    marge()
