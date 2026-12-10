"""Draws Channel 1's clean typographic setup card (`godot/episodes/S01E01 How To Add Episodes.ogv`).

No cartoon artwork: just standard SMPTE 75% reference bars across the top edge and plain text telling
the player how to copy their own episodes onto the headset or PC, matching `tools/draw_album_template.py`.
"""
from pathlib import Path
import subprocess
import tempfile

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / 'godot' / 'episodes' / 'S01E01 How To Add Episodes.ogv'
W, H = 320, 240

SMPTE = [
    (191, 191, 191),
    (191, 191, 0),
    (0, 191, 191),
    (0, 191, 0),
    (191, 0, 191),
    (191, 0, 0),
    (0, 0, 191),
]


def load_font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    for name in ('consola.ttf', 'DejaVuSansMono.ttf', 'LiberationMono-Regular.ttf', 'arial.ttf'):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            continue
    return ImageFont.load_default()


def draw_card() -> Image.Image:
    img = Image.new('RGB', (W, H), (22, 24, 30))
    d = ImageDraw.Draw(img)

    # Top SMPTE reference strip (makes antenna detune / horizontal sync tear immediately visible).
    bar_h = 24
    for i, col in enumerate(SMPTE):
        x0 = i * W // len(SMPTE)
        x1 = (i + 1) * W // len(SMPTE)
        d.rectangle([x0, 0, x1, bar_h], fill=col)
    d.line([0, bar_h + 1, W, bar_h + 1], fill=(70, 76, 90), width=1)

    f_title = load_font(15)
    f_body = load_font(12)
    f_code = load_font(11)

    lines = [
        (40, 'SPRINGFIELD VR  [CH 01]', (242, 232, 180), f_title),
        (72, 'Your episodes folder is empty.', (225, 228, 235), f_body),
        (98, 'Convert & copy your own episodes:', (170, 180, 196), f_body),
        (118, 'python tools/media.py episodes', (125, 214, 170), f_code),
        (136, '(add --pc for local desktop VR)', (145, 155, 172), f_code),
        (168, 'See: media-template/episodes/', (170, 180, 196), f_body),
        (202, 'TURN KNOB FOR PUBLIC DOMAIN TV ->', (240, 196, 75), f_code),
    ]
    for y, text, colour, font in lines:
        bbox = d.textbbox((0, 0), text, font=font)
        tw = bbox[2] - bbox[0]
        d.text(((W - tw) // 2, y), text, fill=colour, font=font)

    d.rectangle([6, bar_h + 7, W - 7, H - 7], outline=(62, 68, 82), width=1)
    return img


def main() -> None:
    OUT.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        png = Path(tmp) / 'card.png'
        draw_card().save(png)
        # 10 s looping setup card with a brief gentle 440 Hz reference pip (-24 dB) then quiet broadcast floor.
        subprocess.run([
            'ffmpeg', '-y', '-hide_banner', '-loglevel', 'error',
            '-loop', '1', '-t', '10', '-framerate', '10', '-i', str(png),
            '-f', 'lavfi', '-t', '10',
            '-i', 'sine=frequency=440:sample_rate=22050:duration=10',
            '-vf', 'format=yuv420p',
            '-af', "volume='if(lt(t,0.35),0.06,0.002)':eval=frame",
            '-c:v', 'libtheora', '-q:v', '4',
            '-c:a', 'libvorbis', '-q:a', '0', '-ac', '1',
            str(OUT),
        ], check=True)
    print(f'wrote {OUT} ({OUT.stat().st_size // 1024} KB)')


if __name__ == '__main__':
    main()
