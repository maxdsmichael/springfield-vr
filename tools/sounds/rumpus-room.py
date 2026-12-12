"""The rumpus room's own sounds, made from scratch (tools/sounds/README.md).

    python tools/sounds/rumpus-room.py    (or python tools/make_sounds.py, which runs every room's script)
"""
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from make_sounds import RATE, after, click, creak, replaced  # noqa: E402


def _clamp(samples: list[float], limit: float = 0.60) -> list[float]:
    peak = max((abs(s) for s in samples), default=0.0)
    if peak > limit and peak > 0.0:
        scale = limit / peak
        return [s * scale for s in samples]
    return samples


def thump(seconds: float, rng: random.Random) -> list[float]:
    """A fist on a heavy bag: a deep, dull boom that falls in pitch, with a slap of leather on top and the
    filling settling after it. Muffled noise, no ring."""
    out, soft = [], 0.0
    for i in range(int(RATE * seconds)):
        t = i / RATE
        boom = math.exp(-t * 18) * math.sin(2 * math.pi * 75 * t * (1 - t * 1.5))
        soft = 0.9 * soft + 0.1 * rng.uniform(-1, 1)   # low, woolly noise
        slap = math.exp(-t * 90) * rng.uniform(-1, 1)
        out.append(0.7 * boom + 0.75 * soft * math.exp(-t * 10) + 0.2 * slap)
    return out


if __name__ == '__main__':
    rng = random.Random(1989)
    # The punching bag hit: a dull, heavy thump.
    replaced('punching_bag_thump.wav', thump(0.4, rng))
    # The toy box lid lifting: a short, dry creak of its hinge.
    replaced('toy_box_creak.wav', creak(0.35, rng))
    # The toy box lid coming down: a hollow wooden thud and a small rattle of the toys inside.
    replaced('toy_box_shut.wav', after(click(0.16, 140, 30, 0.35, rng), click(0.05, 900, 90, 0.4, rng), 0.03))

    # Beanbag chair plop ("beanbag_plop_1..2"): soft vinyl air thump + polystyrene bead shift rustle.
    for take in range(2):
        brng = random.Random(74310 + take)
        dur = 0.36 + 0.04 * take
        n = int(RATE * dur)
        buf = []
        lp = 0.0
        hp_prev = 0.0
        for i in range(n):
            t = i / RATE
            cush = math.exp(-t * 14.0) * math.sin(2.0 * math.pi * (92.0 - 36.0 * min(t, 0.3)) * t)
            raw = brng.uniform(-1.0, 1.0)
            lp = 0.62 * lp + 0.38 * raw
            beads = lp - 0.48 * hp_prev
            hp_prev = lp
            grain = 1.35 if brng.random() < 0.14 else 0.72
            bead_env = min(1.0, t / 0.028) * math.exp(-max(0.0, t - 0.04) * (9.5 + take))
            buf.append(0.48 * cush + 0.34 * bead_env * beads * grain)
        replaced(f'beanbag_plop_{take + 1}.wav', _clamp(buf, 0.58))

    # Inflatable weighted clown bop-bag ("bop_hit_1..3"): hollow PVC vinyl bounce + playful reed squeak.
    for take in range(3):
        crng = random.Random(74320 + take)
        dur = 0.34 + 0.03 * take
        n = int(RATE * dur)
        buf = []
        phase_v = 0.0
        phase_sq = 0.0
        for i in range(n):
            t = i / RATE
            f_vinyl = (195.0 + 14.0 * take) - 58.0 * min(1.0, t / 0.14)
            phase_v += 2.0 * math.pi * f_vinyl / RATE
            vinyl = math.exp(-t * 16.0) * (math.sin(phase_v) + 0.32 * math.sin(2.1 * phase_v))
            slap = math.exp(-t * 135.0) * crng.uniform(-1.0, 1.0)
            sq_env = math.sin(math.pi * min(1.0, max(0.0, (t - 0.018) / 0.14))) if 0.018 < t < 0.158 else 0.0
            f_sq = (690.0 + 45.0 * take) + 210.0 * math.sin(math.pi * min(1.0, max(0.0, (t - 0.018) / 0.14)))
            phase_sq += 2.0 * math.pi * f_sq / RATE
            squeak = sq_env * (math.sin(phase_sq) + 0.35 * math.sin(2.0 * phase_sq))
            buf.append(0.56 * vinyl + 0.34 * slap + 0.15 * squeak)
        replaced(f'bop_hit_{take + 1}.wav', _clamp(buf, 0.60))

    # Floor-standing spring-pole reflex speed-ball ("reflex_hit_1..2"): taut speed-ball smack + coil spring boing.
    for take in range(2):
        srng = random.Random(74330 + take)
        dur = 0.42 + 0.03 * take
        n = int(RATE * dur)
        buf = []
        sp_phase = 0.0
        for i in range(n):
            t = i / RATE
            smack = math.exp(-t * 28.0) * math.sin(2.0 * math.pi * (235.0 - 80.0 * min(t, 0.12)) * t)
            leather = math.exp(-t * 150.0) * srng.uniform(-1.0, 1.0)
            wob = 1.0 + 0.14 * math.sin(2.0 * math.pi * (13.5 + take) * t)
            sp_phase += 2.0 * math.pi * (124.0 + 9.0 * take) * wob / RATE
            spring = math.exp(-t * 7.2) * (0.55 * math.sin(sp_phase) + 0.35 * math.sin(2.42 * sp_phase))
            buf.append(0.55 * smack + 0.36 * leather + 0.34 * spring)
        replaced(f'reflex_hit_{take + 1}.wav', _clamp(buf, 0.60))
