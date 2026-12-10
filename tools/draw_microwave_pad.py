"""Draws the kitchen microwave's membrane control touchpad (`godot/textures/microwave_pad.png`),
just as `tools/draw_keypad.py` draws the phone's keypad.

Top: dark recessed VFD glass window (where the 7-segment green readout sits 0.4 mm proud of the glass).
Middle: 3x4 tactile membrane keypad (`1..9`, `CLEAR`, `0`, `START`).
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

OUT = Path(__file__).resolve().parent.parent / 'godot' / 'textures' / 'microwave_pad.png'
W, H = 256, 560


def load_font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    for name in ('arialbd.ttf', 'DejaVuSans-Bold.ttf', 'consolab.ttf', 'arial.ttf'):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            continue
    return ImageFont.load_default()


def main() -> None:
    OUT.parent.mkdir(parents=True, exist_ok=True)
    img = Image.new('RGB', (W, H), (44, 42, 48))
    d = ImageDraw.Draw(img)

    # Outer molded bezel
    d.rounded_rectangle([4, 4, W - 5, H - 5], radius=10, fill=(56, 54, 62), outline=(26, 20, 22), width=4)

    # Recessed dark VFD glass window at top (y = 20..108)
    d.rounded_rectangle([16, 18, W - 17, 110], radius=6, fill=(14, 22, 18), outline=(28, 30, 34), width=4)
    d.line([20, 22, W - 21, 22], fill=(8, 12, 10), width=2)

    # Quick-label strip under VFD
    f_tiny = load_font(13)
    lbl = 'TOUCH TIME  •  +5s START'
    bb = d.textbbox((0, 0), lbl, font=f_tiny)
    d.text(((W - (bb[2] - bb[0])) // 2, 118), lbl, fill=(195, 192, 182), font=f_tiny)

    # 3 cols x 4 rows membrane touchpad keys (y = 144..536)
    keys = [
        [('1', (236, 232, 220), (32, 28, 32)), ('2', (236, 232, 220), (32, 28, 32)), ('3', (236, 232, 220), (32, 28, 32))],
        [('4', (236, 232, 220), (32, 28, 32)), ('5', (236, 232, 220), (32, 28, 32)), ('6', (236, 232, 220), (32, 28, 32))],
        [('7', (236, 232, 220), (32, 28, 32)), ('8', (236, 232, 220), (32, 28, 32)), ('9', (236, 232, 220), (32, 28, 32))],
        [('STOP', (218, 72, 62), (250, 246, 240)), ('0', (236, 232, 220), (32, 28, 32)), ('START', (62, 178, 96), (248, 252, 248))],
    ]
    f_num = load_font(30)
    f_word = load_font(16)

    gx0, gx1 = 16, W - 16
    gy0, gy1 = 144, 536
    cw = (gx1 - gx0) / 3.0
    rh = (gy1 - gy0) / 4.0

    for r_i, row in enumerate(keys):
        for c_i, (text, bg, fg) in enumerate(row):
            x0 = int(gx0 + c_i * cw + 4)
            x1 = int(gx0 + (c_i + 1) * cw - 4)
            y0 = int(gy0 + r_i * rh + 5)
            y1 = int(gy0 + (r_i + 1) * rh - 5)
            d.rounded_rectangle([x0, y0, x1, y1], radius=7, fill=bg, outline=(24, 20, 22), width=3)
            font = f_num if len(text) == 1 else f_word
            tb = d.textbbox((0, 0), text, font=font)
            tw, th = tb[2] - tb[0], tb[3] - tb[1]
            d.text((x0 + (x1 - x0 - tw) // 2, y0 + (y1 - y0 - th) // 2 - 2), text, fill=fg, font=font)

    img.save(OUT)
    print('wrote', OUT)


if __name__ == '__main__':
    main()
