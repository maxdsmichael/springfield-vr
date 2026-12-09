"""The garage's own sounds (tools/sounds/README.md): the big door's opener.

- The hum: the opener's motor while the door moves. A low motor note with a little electric buzz in it,
  and the chain rattling along its rail, about a dozen clatters a second. One second long, with a whole
  number of cycles of everything and no fade, so it loops without a seam for as long as the door moves.
- The thud: the door meeting the floor. A deep, dull knock with a short rattle of the panel after it.
- The clunk: the door reaching the top of its tracks. A harder, higher knock, then the motor's relay clicking off.
"""
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from make_sounds import RATE, after, click, replaced, write  # noqa: E402

rng = random.Random(1989)


def hum(seconds: float) -> list[float]:
    out = []
    for i in range(int(RATE * seconds)):
        t = i / RATE
        motor = 0.5 * math.sin(2 * math.pi * 110 * t) + 0.25 * math.sin(2 * math.pi * 220 * t) + 0.12 * math.sin(2 * math.pi * 330 * t)
        buzz = 0.08 * math.copysign(1.0, math.sin(2 * math.pi * 120 * t))   # the mains in the motor's coils
        clatter = max(0.0, math.sin(2 * math.pi * 12 * t)) ** 6             # the chain's links passing the sprocket
        out.append(0.4 * (motor + buzz) + 0.22 * clatter * rng.uniform(-1, 1))
    return out


replaced('garage_door_hum.wav', hum(1.0))
replaced('garage_door_thud.wav', after(click(0.35, 85, 12, 0.45, rng), click(0.18, 420, 40, 0.5, rng), 0.06))
replaced('garage_door_clunk.wav', after(click(0.2, 260, 30, 0.6, rng), click(0.04, 2200, 160, 0.4, rng), 0.25))
