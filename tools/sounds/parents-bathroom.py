"""Homer and Marge's bathroom's own sounds: the rubber duck and the bath's drain. Made from scratch, the
same every time (tools/sounds/README.md). The mirror cabinet's catch and the shower curtain's rings are
the kids' bathroom's (tools/sounds/bathroom.py).

    python tools/sounds/parents-bathroom.py
"""
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from make_sounds import RATE, after, click, replaced, write  # noqa: E402


def squeak(seconds: float, low: float, high: float, rng: random.Random) -> list[float]:
    """A rubber toy squeezed: air forced through its reed. A buzzy tone (a few harmonics) that slides up
    from `low` to `high` and wavers, loud at once and dying away, with a breath of air under it."""
    out, phase, n = [], 0.0, int(RATE * seconds)
    for i in range(n):
        t = i / RATE
        pitch = low + (high - low) * min(1.0, t / (seconds * 0.4)) + 25 * math.sin(2 * math.pi * 23 * t)
        phase += 2 * math.pi * pitch / RATE
        tone = math.sin(phase) + 0.5 * math.sin(2 * phase) + 0.3 * math.sin(3 * phase) + 0.15 * math.sin(5 * phase)
        swell = min(1.0, t / 0.012) * (1 - t / seconds) ** 0.7
        out.append(0.42 * swell * (tone + 0.25 * rng.uniform(-1, 1)))
    return out


def gurgle(seconds: float, rng: random.Random) -> list[float]:
    """A bath's water going down the drain: low bubbles, one after another, each a short rising
    'bloop', over a soft rush."""
    out, smooth = [], 0.0
    n = int(RATE * seconds)
    for i in range(n):
        smooth = 0.9 * smooth + 0.1 * rng.uniform(-1, 1)
        out.append(0.5 * smooth * min(1.0, i / 2000) * min(1.0, (n - i) / 4000))
    t = 0.05
    while t < seconds - 0.2:
        pitch, length = rng.uniform(140, 320), rng.uniform(0.05, 0.11)
        start, phase = int(t * RATE), 0.0
        for j in range(int(length * RATE)):
            if start + j >= n:
                break
            phase += 2 * math.pi * pitch * (1 + 1.5 * j / (length * RATE)) / RATE
            out[start + j] += 0.35 * math.sin(phase) * math.sin(math.pi * j / (length * RATE))
        t += rng.uniform(0.06, 0.2)
    return out


rng = random.Random(1989)
# The duck squeezed: a squeak up and a lower one as its air comes back in.
write('duck_squeak.wav', after(squeak(0.22, 900, 1500, rng), [s * 0.5 for s in squeak(0.12, 700, 950, rng)], 0.2))
# The duck dropped into the bath: a small plop.
write('duck_plop.wav', after(click(0.06, 520, 45, 0.2, rng), [s * 0.4 for s in gurgle(0.25, rng)], 0.02))
# A bath's drain lever turned over: a metal clunk.
replaced('drain_lever.wav', after(click(0.05, 1300, 90, 0.4, rng), click(0.08, 420, 50, 0.25, rng), 0.03))
# The bath's water going down the drain.
write('drain_gurgle.wav', gurgle(2.5, rng))
