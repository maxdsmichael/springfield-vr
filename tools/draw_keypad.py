"""Draws the TV room phone's keypad: 12 keys in the show's flat style, with an ink outline round each.
The game's phone has a plain blue panel where the keys would be, so this is drawn from scratch.

    python tools/draw_keypad.py        (writes godot/textures/phone_keypad.png)

The picture fills the panel exactly: 3 columns by 4 rows, the same grid godot/behaviours/phone.gd
uses for the touch spots. Keep the two in step.
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

OUT = Path(__file__).resolve().parent.parent / 'godot' / 'textures' / 'phone_keypad.png'
S = 4                                    # draw at four times the size, then shrink for smooth edges
W, H = 172 * S, 208 * S                  # the panel is 8.6 cm wide and 10.4 cm tall
PANEL, KEY, KEY_SHADE, INK = '#8FB8D8', '#F4EFD8', '#D9D0B0', '#1A1010'
LABELS = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '*', '0', '#']

image = Image.new('RGB', (W, H), PANEL)
draw = ImageDraw.Draw(image)
font = ImageFont.load_default(size=26 * S)
cell_w, cell_h = W / 3, H / 4
radius = 0.36 * min(cell_w, cell_h)
for i, label in enumerate(LABELS):
    x, y = (i % 3 + 0.5) * cell_w, (i // 3 + 0.5) * cell_h
    draw.ellipse([x - radius, y - radius + 2 * S, x + radius, y + radius + 2 * S], fill=KEY_SHADE)  # its side
    draw.ellipse([x - radius, y - radius, x + radius, y + radius], fill=KEY, outline=INK, width=3 * S)
    draw.text((x, y), label, fill=INK, font=font, anchor='mm')
draw.rectangle([0, 0, W - 1, H - 1], outline=INK, width=4 * S)

OUT.parent.mkdir(parents=True, exist_ok=True)
image.resize((W // S, H // S), Image.LANCZOS).save(OUT)
print('wrote', OUT)
