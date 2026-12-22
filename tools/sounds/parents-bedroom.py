"""The digital clock radio sounds four beeps each second."""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from make_sounds import RATE, write  # noqa: E402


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


write('alarm_clock_buzz.wav', beeps(1.0, 2900, 4, 0.07, 0.125))
