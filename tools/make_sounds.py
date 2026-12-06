"""Writes the app's small sound effects into godot/sounds. They are made from scratch here, so the repo
holds no recorded audio of unknown origin. Run again after changing one; the output is the same every time.

    python tools/make_sounds.py
"""
import math
import random
import struct
import wave
from pathlib import Path

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / 'godot' / 'sounds'


def write(name: str, samples: list[float]) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / name), 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b''.join(struct.pack('<h', int(max(-1.0, min(1.0, s)) * 32000)) for s in samples))


def click(seconds: float, pitch: float, decay: float, noise: float, rng: random.Random) -> list[float]:
    """A short knock: a falling tone plus a burst of noise, both dying away fast."""
    out = []
    for i in range(int(RATE * seconds)):
        t = i / RATE
        envelope = math.exp(-t * decay)
        tone = math.sin(2 * math.pi * pitch * t * (1 - t * 2))
        out.append(envelope * (0.6 * tone + noise * rng.uniform(-1, 1)))
    return out


def snow(seconds: float, rng: random.Random) -> list[float]:
    """TV static: white noise, softened a little and faded in and out at the ends."""
    out, last = [], 0.0
    n = int(RATE * seconds)
    for i in range(n):
        last = 0.6 * last + 0.4 * rng.uniform(-1, 1)
        fade = min(1.0, i / 400, (n - i) / 400)
        out.append(0.5 * last * fade)
    return out


def tones(seconds: float, *pitches: float) -> list[float]:
    """Steady sine tones mixed together, with short fades so they start and stop without a click.
    A whole number of cycles of each, so a looped dial tone has no seam."""
    n = int(RATE * seconds)
    return [0.35 * min(1.0, i / 200, (n - i) / 200) * sum(math.sin(2 * math.pi * p * i / RATE) for p in pitches)
            for i in range(n)]


def bell(seconds: float, pitch: float, decay: float) -> list[float]:
    """A struck bell: a clear tone with two higher partials, ringing away."""
    return [0.5 * math.exp(-i / RATE * decay) * min(1.0, i / 20)
            * (math.sin(2 * math.pi * pitch * i / RATE) + 0.4 * math.sin(2 * math.pi * pitch * 2.76 * i / RATE)
               + 0.2 * math.sin(2 * math.pi * pitch * 5.4 * i / RATE)) for i in range(int(RATE * seconds))]


def after(first: list[float], second: list[float], gap: float) -> list[float]:
    """One sound, then another starting `gap` seconds in, mixed."""
    start = int(RATE * gap)
    out = first + [0.0] * max(0, start + len(second) - len(first))
    for i, s in enumerate(second):
        out[start + i] += s
    return out


def crash(rng: random.Random) -> list[float]:
    """Glass breaking: a burst of noise, then a scatter of small high bells as the pieces land."""
    out = [0.8 * math.exp(-i / RATE * 60) * rng.uniform(-1, 1) for i in range(int(RATE * 0.7))]
    for _ in range(12):
        out = after(out, [0.5 * s for s in bell(0.3, rng.uniform(2400, 6500), rng.uniform(18, 40))], rng.uniform(0.0, 0.3))
    return out


def running(seconds: float, rng: random.Random) -> list[float]:
    """Running water: hiss with a wandering gurgle under it. The end is blended into the start, so it loops with no seam."""
    n, blend = int(RATE * seconds), int(RATE * 0.2)
    out, slow, fast = [], 0.0, 0.0
    for i in range(n + blend):
        white = rng.uniform(-1, 1)
        fast = 0.5 * fast + 0.5 * white        # the hiss: noise with the top taken off...
        slow = 0.97 * slow + 0.03 * white      # ...and with the bottom taken off too
        gurgle = 0.6 + 0.4 * math.sin(2 * math.pi * 7 * i / RATE + 3 * math.sin(2 * math.pi * 1.3 * i / RATE))
        out.append(0.6 * (fast - slow) * gurgle)
    return [out[i] if i >= blend else (out[i] * i + out[n + i] * (blend - i)) / blend for i in range(n)]


# Touch-tone keys: each is a low and a high pitch together (the standard telephone pairs).
KEY_PITCHES = {'1': (697, 1209), '2': (697, 1336), '3': (697, 1477), '4': (770, 1209), '5': (770, 1336),
               '6': (770, 1477), '7': (852, 1209), '8': (852, 1336), '9': (852, 1477), 'star': (941, 1209),
               '0': (941, 1336), 'hash': (941, 1477)}

if __name__ == '__main__':
    rng = random.Random(742)
    write('knob_click.wav', click(0.04, 1800, 160, 0.5, rng))
    write('knob_chunk.wav', click(0.12, 420, 45, 0.7, rng))
    write('tv_static.wav', snow(1.0, rng))
    write('dial_tone.wav', [s for s in tones(1.0, 350, 440)])   # North American dial tone; 1 s loops cleanly
    write('toaster_down.wav', click(0.1, 300, 50, 0.6, rng))                                  # the lever catches
    write('toaster_pop.wav', after(click(0.12, 520, 40, 0.8, rng), bell(0.9, 2093, 5), 0.03))   # the spring, then the ding
    # How each material sounds when it lands (godot/lib/matter.gd), and breaks.
    write('land_wood.wav', click(0.12, 240, 45, 0.5, rng))
    write('land_metal.wav', after(click(0.05, 1500, 90, 0.5, rng), bell(0.5, 880, 12), 0.0))
    write('land_glass.wav', after(click(0.03, 3000, 200, 0.3, rng), bell(0.3, 2700, 20), 0.0))
    write('land_plastic.wav', click(0.07, 700, 80, 0.5, rng))
    write('land_soft.wav', click(0.15, 90, 35, 0.2, rng))
    write('break_glass.wav', crash(rng))
    write('water_run.wav', running(2.0, rng))
    for key, pitches in KEY_PITCHES.items():
        write(f'key_{key}.wav', tones(0.15, *pitches))
    print('wrote', ', '.join(p.name for p in sorted(OUT.glob('*.wav'))))
