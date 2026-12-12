"""The front hall's own sounds (tools/sounds/README.md): the doorbell's chime and brass door knocker."""
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from make_sounds import RATE, after, bell, click, replaced, write  # noqa: E402

rng = random.Random(1987)
write('doorbell_ding.wav', after(click(0.02, 1400, 260, 0.25, rng), bell(2.2, 659.25, 2.2), 0.004))
write('doorbell_dong.wav', after(click(0.02, 1100, 260, 0.25, rng), bell(2.6, 523.25, 1.9), 0.004))


def _brass_knocker(pitch_scale: float) -> list[float]:
    n = int(RATE * 0.22)
    out = []
    # Inharmonic brass anvil strike partials (~980, ~1620, ~2380 Hz) + heavy wood door panel thump (~148 Hz).
    for i in range(n):
        t = i / RATE
        atk = min(1.0, t / 0.0012)
        brass = (
            0.46 * math.exp(-t * 36.0) * math.sin(2 * math.pi * 980.0 * pitch_scale * t)
            + 0.34 * math.exp(-t * 48.0) * math.sin(2 * math.pi * 1620.0 * pitch_scale * t)
            + 0.22 * math.exp(-t * 64.0) * math.sin(2 * math.pi * 2380.0 * pitch_scale * t)
        )
        wood = 0.42 * math.exp(-t * 28.0) * math.sin(2 * math.pi * 148.0 * (1.0 - t * 1.4) * t)
        clack = 0.16 * math.exp(-t * 220.0) * rng.uniform(-1.0, 1.0)
        fade = min(1.0, (n - i) / 300.0)
        out.append((brass + wood + clack) * atk * fade * 0.56)
    return out


for idx, pscale in enumerate((0.97, 1.0, 1.04), start=1):
    replaced(f'door_knocker_{idx}.wav', _brass_knocker(pscale))
