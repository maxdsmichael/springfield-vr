"""The kids' bathroom's own sounds: the mirror cabinet's catch and the shower curtain's rings.
Made from scratch, the same every time (tools/sounds/README.md). The toilet's sounds are the half
bath's, and the taps' running water is the shared one.

    python tools/sounds/bathroom.py
"""
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from make_sounds import RATE, after, bell, click, replaced  # noqa: E402


def scrape(seconds: float, rng: random.Random) -> list[float]:
    """Metal sliding on metal: a thin, bright hiss that comes and goes, as rings drag along a rod."""
    out, smooth, last = [], 0.0, 0.0
    n = int(RATE * seconds)
    for i in range(n):
        t = i / RATE
        noise = rng.uniform(-1, 1)
        smooth = 0.3 * smooth + 0.7 * (noise - last)   # the change from sample to sample: high and thin
        last = noise
        swell = math.sin(math.pi * t / seconds) * (0.6 + 0.4 * math.sin(2 * math.pi * 23 * t))
        out.append(0.18 * smooth * swell)
    return out


def rings(seconds: float, count: int, rng: random.Random) -> list[float]:
    """A run of little metal rings knocking together along a rod: each a short high chink, at a
    slightly different pitch, close together and a little uneven."""
    out = scrape(seconds, rng)
    for k in range(count):
        at = (k + rng.uniform(-0.3, 0.3)) / count * seconds * 0.85
        chink = [s * rng.uniform(0.25, 0.5) for s in bell(0.09, rng.uniform(2200, 3400), 70)]
        out = after(out, chink, max(0.0, at))
    return out[:int(RATE * seconds)]


rng = random.Random(2412)
# The cabinet's magnet catch: shut, a sharp snap, a hollow knock of the cabinet box, and the bottles inside rattling.
snap = click(0.05, 1900, 120, 0.5, rng)
knock = click(0.12, 380, 45, 0.25, rng)
rattle = after([s * 0.25 for s in bell(0.12, 2900, 45)], [s * 0.18 for s in bell(0.1, 3500, 55)], 0.03)
replaced('mirror_cabinet_shut.wav', [s * 0.55 for s in after(after(snap, knock, 0.004), rattle, 0.025)])
# Opened, the catch lets go: a soft, small click.
replaced('mirror_cabinet_open.wav', [s * 0.5 for s in click(0.05, 1300, 140, 0.35, rng)])
# The shower curtain's rings sliding along the rod.
replaced('shower_curtain_rings.wav', [s * 1.8 for s in rings(0.32, 7, rng)])
