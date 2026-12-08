# Run: python tools/draw_sky.py        (writes rooms/front-porch/textures/sky.png)
#
# The sky over an outdoor room: the house's flat sky blue with soft white clouds, as the show's opening
# has them. Our own drawing. It is laid round the inside of the room's sky dome (docs/room-spec.md,
# "Outdoors"): the picture's left and right edges meet behind you, its bottom row is the horizon and its
# top row is straight up. The blue is the app's own background colour, so the sky has no seam anywhere.
import os
import random

from PIL import Image, ImageDraw, ImageFilter

W, H = 2048, 512             # 360 degrees round by 90 degrees up: about 5.7 pixels a degree both ways
SKY = (0x8F, 0xC9, 0xF0)     # docs/style.md, sky
CLOUD = (0xFF, 0xFF, 0xFF)
SHADE = (0xDD, 0xE9, 0xF6)   # the underside of a cloud, a little blue
LOW, HIGH = 6, 32            # degrees above the horizon the clouds sit between

rng = random.Random(742)
sky = Image.new('RGB', (W, H), SKY)
cover = Image.new('L', (W, H), 0)    # where the clouds are
under = Image.new('L', (W, H), 0)    # their shaded undersides
top_pen, under_pen = ImageDraw.Draw(cover), ImageDraw.Draw(under)


def row(degrees: float) -> float:
    return H - 1 - degrees / 90 * H


x = rng.uniform(0, W)
for _ in range(11):
    x += rng.uniform(140, 260)
    up = rng.uniform(LOW, HIGH)
    scale = 1.25 - (up - LOW) / (HIGH - LOW) * 0.55   # higher up, further off: smaller
    width, height = rng.uniform(120, 200) * scale, rng.uniform(34, 50) * scale
    base = row(up)
    puffs = rng.randint(4, 7)
    for i in range(puffs):   # round puffs along a flat bottom, the middle ones tallest
        middle = 1 - abs(i / (puffs - 1) - 0.5) * 2
        r = height * (0.45 + 0.55 * middle) * rng.uniform(0.85, 1.1)
        cx = x - width / 2 + width * i / (puffs - 1)
        for wrap in (-W, 0, W):   # so the picture joins up where its two edges meet
            top_pen.ellipse([cx + wrap - r, base - 1.6 * r, cx + wrap + r, base + 0.25 * r], fill=255)
    for wrap in (-W, 0, W):
        top_pen.rectangle([x + wrap - width / 2, base - height * 0.4, x + wrap + width / 2, base + height * 0.12], fill=255)
        under_pen.rectangle([x + wrap - width / 2 - height, base - height * 0.18, x + wrap + width / 2 + height, base + height], fill=255)
    x %= W

soft = cover.filter(ImageFilter.GaussianBlur(5))
shade = Image.composite(under.filter(ImageFilter.GaussianBlur(9)), Image.new('L', (W, H), 0), soft)
sky.paste(Image.new('RGB', (W, H), CLOUD), mask=soft)
sky.paste(Image.new('RGB', (W, H), SHADE), mask=shade.point(lambda v: v * 0.8))

out = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'rooms', 'front-porch', 'textures', 'sky.png')
os.makedirs(os.path.dirname(out), exist_ok=True)
sky.save(out)
print('wrote', out)
