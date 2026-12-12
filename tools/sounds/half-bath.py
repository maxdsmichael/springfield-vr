"""The half bath's own sounds: the toilet's flush, its refill and its lid, and the paper roll.
Made from scratch, the same every time (tools/sounds/README.md).

    python tools/sounds/half-bath.py
"""
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from make_sounds import RATE, after, click, replaced  # noqa: E402


def rush(seconds: float, rng: random.Random, rise: float, gurgle: float, low: float) -> list[float]:
    """Water rushing: noise smoothed toward a low roar (`low` near 1 is deeper), coming in over `rise`
    seconds and dying away to the end, wobbling `gurgle` times a second as it glugs down the drain."""
    out, smooth, n = [], 0.0, int(RATE * seconds)
    wobble = rng.uniform(0, 6.28)
    for i in range(n):
        t = i / RATE
        smooth = low * smooth + (1 - low) * rng.uniform(-1, 1)
        swell = min(1.0, t / rise) * (1 - t / seconds) ** 1.5
        glug = 0.65 + 0.35 * math.sin(2 * math.pi * gurgle * t * (1 + 0.4 * t) + wobble)
        out.append(1.8 * smooth * swell * glug * min(1.0, (n - i) / 300))
    return out


def fill(seconds: float, rng: random.Random) -> list[float]:
    """A cistern filling: a soft hiss under a faint whistle that climbs as the water rises, then the
    float valve shuts with a little knock."""
    out, smooth, n = [], 0.0, int(RATE * seconds)
    phase = 0.0
    for i in range(n):
        t = i / RATE
        smooth = 0.6 * smooth + 0.4 * rng.uniform(-1, 1)
        level = min(1.0, t / 0.3) * min(1.0, (seconds - 0.25 - t) / 0.15) if t < seconds - 0.25 else 0.0
        phase += 2 * math.pi * (380 + 420 * t / seconds) / RATE
        out.append(level * (0.12 * smooth + 0.05 * math.sin(phase)))
    return after(out, click(0.08, 520, 60, 0.3, rng), seconds - 0.24)


def crinkle(seconds: float, rng: random.Random, crackles: float) -> list[float]:
    """Paper: a scatter of tiny sharp crackles, `crackles` a second, each a short spit of noise."""
    out = [0.0] * int(RATE * seconds)
    count = int(seconds * crackles)
    for _ in range(count):
        at = int(rng.uniform(0, 0.92) * len(out))
        loud = rng.uniform(0.2, 0.8)
        for j in range(rng.randint(40, 160)):
            if at + j < len(out):
                out[at + j] += loud * math.exp(-j / 30) * rng.uniform(-1, 1)
    return out


rng = random.Random(1907)
replaced('toilet_flush.wav', after(click(0.12, 260, 30, 0.25, rng), rush(2.6, rng, 0.25, 3.5, 0.82), 0.04))
replaced('toilet_refill.wav', fill(3.4, rng))
replaced('toilet_clack.wav', [s * 0.9 for s in after(click(0.09, 1100, 55, 0.55, rng), click(0.07, 700, 70, 0.3, rng), 0.035)])
replaced('paper_rustle.wav', [s * 0.6 for s in crinkle(0.2, rng, 70)])
replaced('paper_tear.wav', [s * 0.72 for s in after(crinkle(0.28, rng, 260), crinkle(0.1, rng, 120), 0.2)])
