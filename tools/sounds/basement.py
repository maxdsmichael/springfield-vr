"""The basement's own sounds: the washer and the dryer running, their buzzer, their lid and door
shutting, and their drums ticking round by hand. Made from scratch, the same every time
(tools/sounds/README.md).

    python tools/sounds/basement.py
"""
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from make_sounds import RATE, after, click, replaced, write  # noqa: E402

RUN = 6.0   # seconds: as long as a run in godot/behaviours/laundry.gd


def motor(seconds: float, hum: float, rng: random.Random) -> list[float]:
    """An electric motor: a low hum with its first overtone and a little rough noise, coming up to
    speed over half a second and running down over the last half second."""
    out, rough = [], 0.0
    n = int(RATE * seconds)
    for i in range(n):
        t = i / RATE
        rough = 0.9 * rough + 0.1 * rng.uniform(-1, 1)
        level = min(1.0, t / 0.5, (seconds - t) / 0.5)
        pitch = hum * (0.6 + 0.4 * min(1.0, t / 0.5))
        out.append(level * (0.16 * math.sin(2 * math.pi * pitch * t) + 0.06 * math.sin(4 * math.pi * pitch * t) + 0.25 * rough))
    return out


def swish(seconds: float, rng: random.Random) -> list[float]:
    """The washer's agitator: water sloshing one way and back, a swell of soft noise each second."""
    out, smooth = [], 0.0
    n = int(RATE * seconds)
    for i in range(n):
        t = i / RATE
        smooth = 0.85 * smooth + 0.15 * rng.uniform(-1, 1)
        slosh = 0.5 - 0.5 * math.cos(2 * math.pi * 1.1 * t)
        out.append(min(1.0, t / 0.6, (seconds - t) / 0.6) * 0.9 * smooth * slosh)
    return out


def tumble(seconds: float, rng: random.Random) -> list[float]:
    """The dryer's drum: clothes thudding softly as they drop, a couple of times a second."""
    out = [0.0] * int(RATE * seconds)
    t = 0.4
    while t < seconds - 0.5:
        thud = click(0.12, rng.uniform(70, 110), 30, 0.5, rng)
        start = int(t * RATE)
        for j, s in enumerate(thud):
            out[start + j] += 0.5 * s
        t += rng.uniform(0.35, 0.6)
    return out


def buzzer(seconds: float) -> list[float]:
    """An appliance's end-of-cycle buzzer: a harsh, square-ish 120 Hz rasp."""
    n = int(RATE * seconds)
    return [0.28 * min(1.0, i / 100, (n - i) / 300) * math.tanh(4 * math.sin(2 * math.pi * 120 * i / RATE)) for i in range(n)]


rng = random.Random(4417)
replaced('washer_run.wav', [a + b for a, b in zip(motor(RUN, 55, rng), swish(RUN, rng))])
replaced('dryer_run.wav', [a + b for a, b in zip(motor(RUN, 48, rng), tumble(RUN, rng))])
write('laundry_done.wav', buzzer(1.0))
replaced('laundry_shut.wav', [s * 0.8 for s in after(click(0.1, 240, 45, 0.35, rng), click(0.06, 600, 80, 0.2, rng), 0.01)])
replaced('laundry_drum.wav', [s * 0.35 for s in click(0.04, 900, 120, 0.3, rng)])
