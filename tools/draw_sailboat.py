# Run: python tools/draw_sailboat.py        (writes rooms/tv-room/textures/sailboat.png)
# The game's sailboat painting is a 128x64 texture and looks blurry in the headset. This redraws it
# from plain shapes at 2048x1024, laid out like the original so the picture's existing mapping fits:
# the painting fills the left 65.6% of the image. The rest is left as plain frame-wood colour.
import os
from PIL import Image, ImageDraw

S = 2                                   # draw at double size, then shrink for smooth edges
W, H = 2048 * S, 1024 * S
PW = int(W * 0.664)                     # painting width inside the image
SKY, SEA, HULL, HULL_DARK = '#5E9C9E', '#4E7FC0', '#B5372A', '#7E241C'
SAIL, SAIL_SHADE, MAST, CLOUD, WOOD = '#FFFFFF', '#C9D6DE', '#B8862B', '#F4F7F7', '#C98A45'

im = Image.new('RGB', (W, H), WOOD)
d = ImageDraw.Draw(im)


def P(pts):                              # points given as fractions of the painting
    return [(x * PW, y * H) for x, y in pts]


INK, LINE = '#1A1010', 7 * S              # the show's ink line around every shape, as the game's picture had


def shape(pts, fill):                    # a filled shape with an ink outline
    pts = P(pts)
    d.polygon(pts, fill=fill)
    d.line(pts + pts[:2], fill=INK, width=LINE, joint='curve')


def cloud(cx, cy, s):
    blobs = [(-0.9, 0.15, 0.55), (-0.35, -0.2, 0.75), (0.35, -0.1, 0.7), (0.95, 0.2, 0.5), (0, 0.3, 0.6)]
    for grow, colour in ((LINE, INK), (0, CLOUD)):  # the ink first, a little bigger, then the cloud over it
        for dx, dy, r in blobs:
            x, y, rr = (cx + dx * s) * PW, cy * H + dy * s * PW, r * s * PW
            d.ellipse([x - rr - grow, y - rr * 0.6 - grow, x + rr + grow, y + rr * 0.6 + grow], fill=colour)


d.rectangle([0, 0, PW, H], fill=SKY)
d.rectangle([0, 0.755 * H, PW, H], fill=SEA)
d.line([0, 0.755 * H, PW, 0.755 * H], fill=INK, width=LINE)                        # horizon
cloud(0.17, 0.19, 0.075)
cloud(0.83, 0.20, 0.07)
d.rectangle([0.482 * PW, 0.10 * H, 0.502 * PW, 0.63 * H], fill=MAST, outline=INK, width=LINE // 2)  # mast
d.polygon(P([(0.455, 0.20), (0.395, 0.575), (0.47, 0.585)]), fill=SAIL_SHADE)
shape([(0.455, 0.20), (0.27, 0.56), (0.47, 0.585)], None)                          # left sail
d.polygon(P([(0.455, 0.20), (0.27, 0.56), (0.395, 0.575)]), fill=SAIL)
d.line(P([(0.455, 0.20), (0.27, 0.56), (0.47, 0.585), (0.455, 0.20), (0.27, 0.56)]), fill=INK, width=LINE, joint='curve')
d.polygon(P([(0.515, 0.19), (0.745, 0.52), (0.525, 0.585)]), fill=SAIL)            # right sail
d.polygon(P([(0.515, 0.19), (0.585, 0.565), (0.525, 0.585)]), fill=SAIL_SHADE)
d.line(P([(0.515, 0.19), (0.745, 0.52), (0.525, 0.585), (0.515, 0.19), (0.745, 0.52)]), fill=INK, width=LINE, joint='curve')
d.polygon(P([(0.25, 0.615), (0.76, 0.615), (0.70, 0.755), (0.31, 0.755)]), fill=HULL)  # hull
d.polygon(P([(0.25, 0.615), (0.76, 0.615), (0.752, 0.645), (0.258, 0.645)]), fill=HULL_DARK)
d.line(P([(0.25, 0.615), (0.76, 0.615), (0.70, 0.755), (0.31, 0.755), (0.25, 0.615), (0.76, 0.615)]), fill=INK, width=LINE, joint='curve')
d.rectangle([0, 0, PW, H], outline=INK, width=LINE * 2)                            # where the canvas meets the frame

out = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'rooms', 'tv-room', 'textures', 'sailboat.png')
os.makedirs(os.path.dirname(out), exist_ok=True)
im.resize((W // S, H // S), Image.LANCZOS).save(out)
print('wrote', out)
