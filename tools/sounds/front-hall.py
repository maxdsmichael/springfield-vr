"""The front hall's own sounds (tools/sounds/README.md): the doorbell's chime.

A two-note door chime: a little hammer strikes a high bar as the button goes in ("ding") and a lower
one as it comes back out ("dong"). Each is a struck bell with a soft knock of the hammer at its start,
ringing away over about two seconds. The notes are E5 and C5, a major third apart, as most chimes are.
"""
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from make_sounds import after, bell, click, write  # noqa: E402

rng = random.Random(1987)
write('doorbell_ding.wav', after(click(0.02, 1400, 260, 0.25, rng), bell(2.2, 659.25, 2.2), 0.004))
write('doorbell_dong.wav', after(click(0.02, 1100, 260, 0.25, rng), bell(2.6, 523.25, 1.9), 0.004))
