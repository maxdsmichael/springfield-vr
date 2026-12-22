"""Rebuild only the electronic signals in godot/sounds.

Run python tools/make_sounds.py. Physical effects come from the recording
recipes listed in godot/sounds/CREDITS.md.
"""
import math
import random
import runpy
import struct
import sys
import wave
from pathlib import Path

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / 'godot' / 'sounds'
WRITTEN: list[str] = []   # what this run wrote, for its last line; the recordings are never in it


# Touch-tone keys: each is a low and a high pitch together (the standard telephone pairs).
KEY_PITCHES = {'1': (697, 1209), '2': (697, 1336), '3': (697, 1477), '4': (770, 1209), '5': (770, 1336),
               '6': (770, 1477), '7': (852, 1209), '8': (852, 1336), '9': (852, 1477), 'star': (941, 1209),
               '0': (941, 1336), 'hash': (941, 1477)}
ELECTRONIC = {'tv_static.wav', 'dial_tone.wav', 'alarm_clock_buzz.wav', 'laundry_done.wav',
              *(f'key_{key}.wav' for key in KEY_PITCHES)}


def write(name: str, samples: list[float]) -> None:
    if name not in ELECTRONIC:
        raise ValueError(f'{name} needs a credited recording')
    OUT.mkdir(parents=True, exist_ok=True)
    WRITTEN.append(name)
    with wave.open(str(OUT / name), 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b''.join(struct.pack('<h', int(max(-1.0, min(1.0, s)) * 32000)) for s in samples))


def snow(seconds: float, rng: random.Random) -> list[float]:
    """TV static: white noise, softened and faded in and out at the ends. Two gentle filters one after the
    other take off the hard, hissy top (above about 2 kHz), so it is a soft 'shhh' rather than a harsh
    fizz, and it is kept quiet: it plays each time the channel changes."""
    out, low, lower = [], 0.0, 0.0
    n = int(RATE * seconds)
    for i in range(n):
        low = 0.55 * low + 0.45 * rng.uniform(-1, 1)
        lower = 0.55 * lower + 0.45 * low
        fade = min(1.0, i / 600, (n - i) / 600)
        out.append(0.35 * lower * fade)
    return out


def tones(seconds: float, *pitches: float) -> list[float]:
    """Steady sine tones mixed together, with short fades so they start and stop without a click.
    A whole number of cycles of each, so a looped dial tone has no seam."""
    n = int(RATE * seconds)
    return [0.35 * min(1.0, i / 200, (n - i) / 200) * sum(math.sin(2 * math.pi * p * i / RATE) for p in pitches)
            for i in range(n)]


def main() -> None:
    rng = random.Random(742)
    # Keep the original noise sequence. The retired knob effects drew 3,528 values first.
    for _ in range(3528):
        rng.random()
    write('tv_static.wav', snow(1.0, rng))
    write('dial_tone.wav', tones(1.0, 350, 440))
    for key, pitches in KEY_PITCHES.items():
        write(f'key_{key}.wav', tones(0.15, *pitches))
    for script in sorted((Path(__file__).resolve().parent / 'sounds').glob('*.py')):
        runpy.run_path(str(script), run_name='__main__')


if __name__ == '__main__':
    sys.modules.setdefault('make_sounds', sys.modules[__name__])
    main()
    print('wrote', ', '.join(sorted(WRITTEN)))
