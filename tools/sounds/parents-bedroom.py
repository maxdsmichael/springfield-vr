"""Homer and Marge's bedroom's own sounds (tools/sounds/README.md): the alarm clock.

The alarm is a digital clock radio's beeper: four short, hard beeps close together, then a pause, one
second in all, so it loops cleanly while it rings. A beeper is a small square-ish wave, here a tone of
2.9 kHz with a little of its third partial, switched on and off sharply. The snooze bar's click is a
short, light plastic snap.
"""
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from make_sounds import RATE, after, click, replaced, write  # noqa: E402


def beeps(seconds: float, pitch: float, count: int, beep: float, gap: float) -> list[float]:
    """`count` beeps of `beep` seconds, each `gap` seconds after the last starts, then quiet to the end."""
    out = []
    for i in range(int(RATE * seconds)):
        t = i / RATE
        n, into = divmod(t, gap)
        on = n < count and into < beep
        edge = min(1.0, into / 0.002, (beep - into) / 0.002) if on else 0.0   # sharp, but no click
        out.append(0.4 * edge * (math.sin(2 * math.pi * pitch * t) + 0.3 * math.sin(2 * math.pi * pitch * 3 * t)))
    return out


rng = random.Random(1989)
write('alarm_clock_buzz.wav', beeps(1.0, 2900, 4, 0.07, 0.125))
replaced('alarm_clock_click.wav', after(click(0.025, 2200, 220, 0.5, rng), click(0.03, 1500, 180, 0.35, rng), 0.025))
