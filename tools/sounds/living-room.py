"""The living room's own sounds (tools/sounds/README.md): the piano's low and high notes, its lid falling shut,
and the mantel clock's tick.

    python tools/sounds/living-room.py      (or python tools/make_sounds.py, which runs every room's)
"""
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from make_sounds import RATE, after, click, note, replaced, write  # noqa: E402

# The same soft piano as note_piano (C4), two octaves down and two up, so no key is played more than
# about an octave and a half from a recorded note: pitched far, a note sounds thin and short.
# Low strings ring longer, high ones die away faster.
write('piano_c2.wav', note(3.0, 65.41, [(1, 0.8, 0.9), (2, 0.7, 1.3), (3, 0.4, 2.0), (4, 0.25, 3), (5, 0.12, 4)], attack=0.008))
write('piano_c6.wav', note(1.2, 1046.5, [(1, 1.0, 3.2), (2, 0.3, 5.5), (3, 0.1, 8)], attack=0.004))


def thud(seconds: float, rng: random.Random) -> list[float]:
    """The lid over the keys falling shut: a dull knock of wood on wood, then the strings inside humming
    a low, untidy chord for a moment, as a real piano does when its lid is slammed."""
    knock = click(0.16, 150, 32, 0.5, rng)
    hum = [0.18 * math.exp(-i / RATE * 2.2) * min(1.0, i / 300)
           * sum(math.sin(2 * math.pi * p * i / RATE) for p in (98.0, 146.8, 185.0, 233.1))
           for i in range(int(RATE * seconds))]
    return after(knock, hum, 0.005)


rng = random.Random(1990)
replaced('piano_lid_shut.wav', thud(1.4, rng))
# The mantel clock: a small, dry tick, quiet. The clock plays it once a second.
replaced('mantel_clock_tick.wav', click(0.03, 3400, 260, 0.35, rng))
