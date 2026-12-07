"""The dining room's own sounds, made from scratch (tools/sounds/README.md).

    python tools/sounds/dining-room.py    (or python tools/make_sounds.py, which runs every room's script)
"""
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from make_sounds import RATE, after, bell, click, replaced  # noqa: E402


def jingle(seconds: float, rng: random.Random) -> list[float]:
    """Glass drops on a chandelier knocking together: a dozen tiny high bells, each struck a little after
    the last, at pitches that don't quite belong together, dying away fast."""
    out = [0.0] * int(RATE * seconds)
    t = 0.0
    for _ in range(12):
        ring = bell(0.5, rng.uniform(2600, 4200), rng.uniform(9, 14))
        start = int(t * RATE)
        loud = rng.uniform(0.25, 0.5) * math.exp(-t * 3)
        for i, s in enumerate(ring[:len(out) - start]):
            out[start + i] += loud * s
        t += rng.uniform(0.015, 0.06)
    return out


if __name__ == '__main__':
    rng = random.Random(1990)
    # The dimmer knob passing a step: a small, soft tick.
    replaced('dimmer_click.wav', click(0.03, 2200, 200, 0.3, rng))
    # The chandelier knocked: its glass drops jingle.
    replaced('chandelier_jingle.wav', jingle(0.9, rng))
    # A glass door of the china hutch swinging shut: a light wooden knock, then its pane chinks.
    replaced('hutch_glass_shut.wav', after(click(0.07, 330, 60, 0.3, rng), bell(0.35, 3100, 16), 0.012))
    # A wooden cupboard door of the hutch shutting: a dull knock and the catch.
    replaced('hutch_door_shut.wav', after(click(0.09, 210, 50, 0.3, rng), click(0.03, 1400, 170, 0.3, rng), 0.03))
