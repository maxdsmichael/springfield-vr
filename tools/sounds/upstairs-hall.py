"""The upstairs hall's own sounds (tools/sounds/README.md): a picture knocked on its nail.

A framed picture struck by a hand or a thrown thing swings on its nail and its corner taps the wall:
a dull wooden knock, then a second, softer one as it bounces back. Low and short, a frame against
plaster, not a door. Used by godot/behaviours/wall_picture.gd, so any room's wall pictures share it.
"""
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from make_sounds import after, click, replaced  # noqa: E402

rng = random.Random(1990)
first = click(0.06, 420, 70, 0.35, rng)
second = [s * 0.45 for s in click(0.05, 470, 90, 0.3, rng)]
replaced('picture_knock.wav', after(first, second, 0.07))
