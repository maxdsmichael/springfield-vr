"""Maggie's room's own sounds: the xylophone's note and the pacifier's squeak. The mobile's tune plays
the shared note_music_box. Made from scratch, the same every time (tools/sounds/README.md).

    python tools/sounds/maggies-room.py
"""
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from make_sounds import RATE, after, click, note, replaced  # noqa: E402


def squeak(seconds: float, rng: random.Random) -> list[float]:
    """A squeezed rubber toy: a reedy tone that jumps up and slides higher as the air is pushed out,
    wobbling a little, with a breath of air through it, then sighs back down as the toy lets go."""
    out, phase, n = [], 0.0, int(RATE * seconds)
    for i in range(n):
        t = i / RATE
        x = t / seconds
        pitch = 900 + 900 * math.sin(math.pi * min(x / 0.7, 1.0) * 0.5) - 500 * max(0.0, x - 0.7) / 0.3
        pitch *= 1 + 0.04 * math.sin(2 * math.pi * 28 * t)
        phase += 2 * math.pi * pitch / RATE
        reed = math.sin(phase) + 0.45 * math.sin(2 * phase) + 0.25 * math.sin(3 * phase)   # a buzzy, not a pure, tone
        swell = min(1.0, t / 0.015) * min(1.0, (n - i) / (RATE * 0.04))
        out.append(0.42 * swell * (reed + 0.12 * rng.uniform(-1, 1)))
    return out


rng = random.Random(1989)
# A toy xylophone's bar, C5: a hard little knock, then a short wooden-metal ring. Its partials are a
# real bar's (1, 3.9 and 9.2 times its note), the high ones gone almost at once.
replaced('xylophone_c5.wav', [s * 0.80 for s in after(click(0.02, 3000, 300, 0.35, rng),
                                note(1.0, 523.25, [(1, 1.0, 5.0), (3.9, 0.35, 14.0), (9.2, 0.12, 30.0)], attack=0.001), 0.0)])
replaced('pacifier_squeak.wav', squeak(0.22, rng))
