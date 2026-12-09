"""Bart's room's own sounds, made from scratch (tools/sounds/README.md): the toy box and the skateboard.

    python tools/sounds/barts-room.py    (or python tools/make_sounds.py, which runs every room's script)
"""
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from make_sounds import RATE, after, click, creak, replaced, write  # noqa: E402


def rattle(seconds: float, rng: random.Random) -> list[float]:
    """Toys jumping in the box as the lid lands: a handful of small hollow knocks, wood and plastic,
    scattered over a moment and dying away."""
    out = [0.0] * int(RATE * seconds)
    for _ in range(9):
        start = int(RATE * rng.uniform(0.01, seconds * 0.6))
        knock = click(0.05, rng.uniform(500, 1400), rng.uniform(60, 120), 0.5, rng)
        fade = math.exp(-start / RATE * 6)
        for i, s in enumerate(knock):
            if start + i < len(out):
                out[start + i] += 0.35 * fade * s
    return out


def rumble(seconds: float, rng: random.Random) -> list[float]:
    """Hard little wheels rolling on carpet over a wooden floor: a low, rough roar of noise with a soft
    thump each time a wheel crosses a seam in the boards. It loops: it starts and ends at the same quiet
    level, with the thumps evenly spaced."""
    n = int(RATE * seconds)
    out, low, lower = [], 0.0, 0.0
    seams = 4                                   # thumps in one loop
    for i in range(n):
        t = i / RATE
        low = 0.85 * low + 0.15 * rng.uniform(-1, 1)      # rough noise
        lower = 0.97 * lower + 0.03 * low                   # and its deep part
        beat = (i * seams / n) % 1.0
        thump = math.exp(-beat * 40) * math.sin(2 * math.pi * 90 * beat * seconds / seams)
        out.append(0.35 * low + 1.6 * lower + 0.25 * thump)
    edge = int(RATE * 0.01)                     # no click where the loop meets itself
    for i in range(edge):
        out[i] *= i / edge
        out[-1 - i] *= i / edge
    return out


if __name__ == '__main__':
    rng = random.Random(1990)
    # The toy box lid lifting: a short, dry creak of its old hinge.
    replaced('toy_chest_creak.wav', creak(0.4, rng))
    # The toy box lid falling shut: a deep, hollow wooden thud and the toys inside rattling.
    replaced('toy_chest_thud.wav', after(click(0.22, 110, 22, 0.45, rng), rattle(0.5, rng), 0.02))
    # The skateboard rolling: a short loop of wheel rumble, played over and over while it rolls.
    replaced('skateboard_roll.wav', rumble(0.8, rng))
