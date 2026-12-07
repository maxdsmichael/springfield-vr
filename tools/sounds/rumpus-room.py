"""The rumpus room's own sounds, made from scratch (tools/sounds/README.md).

    python tools/sounds/rumpus-room.py    (or python tools/make_sounds.py, which runs every room's script)
"""
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from make_sounds import RATE, after, click, creak, replaced  # noqa: E402


def thump(seconds: float, rng: random.Random) -> list[float]:
    """A fist on a heavy bag: a deep, dull boom that falls in pitch, with a slap of leather on top and the
    filling settling after it. Muffled noise, no ring."""
    out, soft = [], 0.0
    for i in range(int(RATE * seconds)):
        t = i / RATE
        boom = math.exp(-t * 18) * math.sin(2 * math.pi * 75 * t * (1 - t * 1.5))
        soft = 0.9 * soft + 0.1 * rng.uniform(-1, 1)   # low, woolly noise
        slap = math.exp(-t * 90) * rng.uniform(-1, 1)
        out.append(0.7 * boom + 0.75 * soft * math.exp(-t * 10) + 0.2 * slap)
    return out


if __name__ == '__main__':
    rng = random.Random(1989)
    # The punching bag hit: a dull, heavy thump.
    replaced('punching_bag_thump.wav', thump(0.4, rng))
    # The toy box lid lifting: a short, dry creak of its hinge.
    replaced('toy_box_creak.wav', creak(0.35, rng))
    # The toy box lid coming down: a hollow wooden thud and a small rattle of the toys inside.
    replaced('toy_box_shut.wav', after(click(0.16, 140, 30, 0.35, rng), click(0.05, 900, 90, 0.4, rng), 0.03))
