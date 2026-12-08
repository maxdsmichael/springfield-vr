"""Homer and Marge's bathroom's own sounds: the rubber duck and the bath's drain. Made from scratch, the
same every time (tools/sounds/README.md). The mirror cabinet's catch and the shower curtain's rings are
the kids' bathroom's (tools/sounds/bathroom.py).

    python tools/sounds/parents-bathroom.py
"""
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from make_sounds import RATE, after, click, replaced, write  # noqa: E402


def _smooth(x: float) -> float:
    """0 below 0, 1 above 1, and an S-shaped climb between: for envelopes with no corners."""
    x = max(0.0, min(1.0, x))
    return x * x * (3 - 2 * x)


class _Band:
    """A band-pass filter (a standard two-pole 'biquad'): lets through the noise near `pitch` and little
    else, so plain hiss becomes the airy whistle of breath through a narrow gap. The pitch can move."""
    def __init__(self, q: float):
        self.q, self.x1, self.x2, self.y1, self.y2 = q, 0.0, 0.0, 0.0, 0.0

    def __call__(self, x: float, pitch: float) -> float:
        w = 2 * math.pi * min(pitch, RATE * 0.45) / RATE
        alpha = math.sin(w) / (2 * self.q)
        a0 = 1 + alpha
        y = (alpha * x - alpha * self.x2 + 2 * math.cos(w) * self.y1 - (1 - alpha) * self.y2) / a0
        self.x2, self.x1, self.y2, self.y1 = self.x1, x, self.y1, y
        return y


def squeeze(seconds: float, pitch: float, rng: random.Random, breath: float = 0.3, hold: float = 0.6) -> list[float]:
    """A rubber duck squeezed: air pushed out through the little reed in its base.

    It follows how hard the duck is squeezed (the pressure): that builds quickly, holds and swells a
    little, then falls away as the hand eases (`hold` is how far through the sound it starts to ease).
    - At first there is only air: a breathy 'ff'. Once the pressure is up the reed speaks, and the tone
      comes in.
    - The tone's pitch rides on the pressure, so it bends up as the squeeze builds and down as it ends.
      Around `pitch` (in Hz) while held. The reed wanders a little off pitch, as a real one does.
    - Harder squeezed, it is brighter: more of its upper harmonics.
    - It flutters a little (the reed's roughness), and air whistles through it (`breath`, how much)."""
    n = int(RATE * seconds)
    out, phase = [], 0.0
    wander = flutter = 0.0
    whistle, hiss = _Band(5.0), _Band(1.5)
    for i in range(n):
        u = i / n
        t = i / RATE
        pressure = _smooth(u / 0.16) * (1 + 0.1 * u) * (1 - _smooth((u - hold) / (1 - hold)))
        wander = 0.998 * wander + 0.002 * rng.uniform(-1, 1) * 9        # slow drift off pitch, a percent or two
        flutter = 0.97 * flutter + 0.03 * rng.uniform(-1, 1) * 3         # quick, uneven flutter in loudness
        f = pitch * (0.68 + 0.32 * pressure) * (1 + 0.012 * wander + 0.006 * math.sin(2 * math.pi * 11 * t))
        phase += 2 * math.pi * f / RATE
        bright = 0.18 + 0.37 * pressure
        # Harmonics fade out as they near the top of what the file can hold, rather than switching off.
        tone = sum(bright ** (k - 1) * _smooth((RATE * 0.46 - k * f) / 1500) * math.sin(k * phase) for k in range(1, 6))
        voice = _smooth((pressure - 0.25) / 0.3)                          # the reed speaks once the pressure is up
        noise = rng.uniform(-1, 1)
        air = breath * (4.5 * whistle(noise, f * 1.03) + 0.6 * hiss(noise, 3200))
        out.append(pressure ** 1.2 * (voice * tone * (1 + 0.3 * flutter) + air * (1.1 - 0.6 * voice)))
    return out


def level(samples: list[float], peak: float) -> list[float]:
    """Turned up or down so its loudest moment is `peak` (1 is full scale)."""
    top = max(abs(s) for s in samples)
    return [s * peak / top for s in samples]


def gurgle(seconds: float, rng: random.Random) -> list[float]:
    """A bath's water going down the drain: low bubbles, one after another, each a short rising
    'bloop', over a soft rush."""
    out, smooth = [], 0.0
    n = int(RATE * seconds)
    for i in range(n):
        smooth = 0.9 * smooth + 0.1 * rng.uniform(-1, 1)
        out.append(0.5 * smooth * min(1.0, i / 2000) * min(1.0, (n - i) / 4000))
    t = 0.05
    while t < seconds - 0.2:
        pitch, length = rng.uniform(140, 320), rng.uniform(0.05, 0.11)
        start, phase = int(t * RATE), 0.0
        for j in range(int(length * RATE)):
            if start + j >= n:
                break
            phase += 2 * math.pi * pitch * (1 + 1.5 * j / (length * RATE)) / RATE
            out[start + j] += 0.35 * math.sin(phase) * math.sin(math.pi * j / (length * RATE))
        t += rng.uniform(0.06, 0.2)
    return out


rng = random.Random(1989)
# The duck's squeaks have their own random numbers. These are the ones the first duck squeak used, so the
# plop and the gurgle after it come out exactly as before.
for _ in range(int(RATE * 0.22) + int(RATE * 0.12)):
    rng.random()
duck = random.Random(1990)
# The duck squeezed: three takes, so squeezing it again doesn't make the same noise (Sounds.play picks one).
# Each is a different length and pitch, as a hand squeezes a little differently each time. The level
# (a peak of -8.6 dBFS, about -18 LUFS) is set by measuring: a squeak's pitch is where ears are
# keenest, so it sits a few dB above the house's knocks and clicks (about -23 LUFS) and stands out as it should.
# Now real squeezes cut from a recording by tools/duck_takes.py, so these are made and thrown away
# (replaced), and the let-go breath is gone: the real squeezes need no help.
replaced('duck_squeak.wav', level(squeeze(0.30, 2150, duck), 0.37))
replaced('duck_squeak_take2.wav', level(squeeze(0.25, 2450, duck, breath=0.25, hold=0.55), 0.37))
replaced('duck_squeak_take3.wav', level(squeeze(0.38, 1900, duck, breath=0.35, hold=0.65), 0.33))
replaced('duck_release.wav', level(squeeze(0.16, 1350, duck, breath=0.8, hold=0.35), 0.28))
# The duck dropped into the bath: a small plop.
write('duck_plop.wav', after(click(0.06, 520, 45, 0.2, rng), [s * 0.4 for s in gurgle(0.25, rng)], 0.02))
# A bath's drain lever turned over: a metal clunk.
replaced('drain_lever.wav', after(click(0.05, 1300, 90, 0.4, rng), click(0.08, 420, 50, 0.25, rng), 0.03))
# The bath's water going down the drain.
write('drain_gurgle.wav', gurgle(2.5, rng))
