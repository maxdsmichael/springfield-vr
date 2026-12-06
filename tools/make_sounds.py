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


if __name__ == '__main__':
    rng = random.Random(742)
    write('knob_click.wav', click(0.04, 1800, 160, 0.5, rng))
    write('knob_chunk.wav', click(0.12, 420, 45, 0.7, rng))
    write('tv_static.wav', snow(1.0, rng))
    print('wrote', ', '.join(p.name for p in sorted(OUT.glob('*.wav'))))
