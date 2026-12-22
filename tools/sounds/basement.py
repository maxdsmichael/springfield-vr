"""The electric buzzer shared by the washer and dryer."""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from make_sounds import RATE, write  # noqa: E402


def buzzer(seconds: float) -> list[float]:
    """An appliance's end-of-cycle buzzer: a harsh, square-ish 120 Hz rasp."""
    n = int(RATE * seconds)
    return [0.28 * min(1.0, i / 100, (n - i) / 300) * math.tanh(4 * math.sin(2 * math.pi * 120 * i / RATE)) for i in range(n)]


write('laundry_done.wav', buzzer(1.0))
