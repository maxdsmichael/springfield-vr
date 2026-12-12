"""Lisa's room's own sounds as they were made from scratch: her saxophone's note, her books going in and
out of the shelf, and the globe ticking round. Each is a recording now (godot/sounds/CREDITS.md), so this
writes none of them (tools/sounds/README.md).
"""
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from make_sounds import RATE, after, click, replaced  # noqa: E402


def reed(seconds: float, pitch: float, rng: random.Random) -> list[float]:
    """A saxophone's note: a reedy tone, rich in odd and even partials like a squarish wave, with a
    breathy puff at the start, a slow vibrato coming in after a moment, and a gentle swell and fade.
    The behaviour plays it higher or lower for the other notes, and fades it out when you stop."""
    n = int(RATE * seconds)
    out, phase, breath = [], 0.0, 0.0
    partials = [(1, 1.0), (2, 0.75), (3, 0.55), (4, 0.35), (5, 0.28), (6, 0.16), (7, 0.12), (8, 0.06)]
    for i in range(n):
        t = i / RATE
        vibrato = 1 + 0.006 * min(1.0, max(0.0, t - 0.25) / 0.3) * math.sin(2 * math.pi * 5.2 * t)
        phase += 2 * math.pi * pitch * vibrato / RATE
        tone = sum(loud * math.sin(k * phase) for k, loud in partials)
        breath = 0.7 * breath + 0.3 * rng.uniform(-1, 1)
        puff = math.exp(-t * 18)                       # air before the reed speaks
        swell = min(1.0, t / 0.05) * (0.85 + 0.15 * min(1.0, t / 0.4))
        fade = min(1.0, (n - i) / (RATE * 0.25))
        out.append(fade * (0.26 * swell * tone + (0.25 * puff + 0.03) * breath))
    return out


def scrape(seconds: float, rng: random.Random) -> list[float]:
    """A book drawn along a shelf: soft, papery noise that rises and falls, low and dry."""
    n = int(RATE * seconds)
    out, smooth = [], 0.0
    for i in range(n):
        t = i / RATE
        smooth = 0.82 * smooth + 0.18 * rng.uniform(-1, 1)
        out.append(1.3 * smooth * math.sin(math.pi * t / seconds) ** 0.7)
    return out


if __name__ == '__main__':
    rng = random.Random(2003)
    replaced('sax_note.wav', reed(1.4, 261.63, rng))                                    # C4: now totalaj's alto sax
    replaced('lisa_book_slide.wav', scrape(0.28, rng))                                     # a book coming out of the shelf
    replaced('lisa_book_shelve.wav', [0.7 * s for s in after(scrape(0.12, rng), click(0.08, 210, 60, 0.3, rng), 0.08)])   # pushed home with a soft knock
    replaced('lisa_globe_tick.wav', click(0.02, 1500, 260, 0.25, rng))                    # the globe's axle ticking round, softer than a ratchet
