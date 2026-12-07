"""Writes the app's small sound effects into godot/sounds. They are made from scratch here, so the repo
holds no recorded audio of unknown origin. Run again after changing one; the output is the same every time.

    python tools/make_sounds.py

It then runs every script in tools/sounds/, where each room keeps its own sounds (tools/sounds/README.md).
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


def note(seconds: float, pitch: float, partials: list[tuple[float, float, float]], attack: float = 0.004) -> list[float]:
    """A plucked or struck note: partials of (times the pitch, how loud, how fast it dies away), each a sine
    fading on its own, after a short attack. Higher partials dying faster is what makes it sound soft."""
    n = int(RATE * seconds)
    out = []
    for i in range(n):
        t = i / RATE
        s = sum(loud * math.exp(-t * decay) * math.sin(2 * math.pi * pitch * ratio * t) for ratio, loud, decay in partials)
        out.append(0.45 * s * min(1.0, t / attack) * min(1.0, (n - i) / 400))
    return out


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
    # Landing, breaking and running water are recordings: godot/sounds/README.md
    for key, pitches in KEY_PITCHES.items():
        write(f'key_{key}.wav', tones(0.15, *pitches))
    write('lamp_click.wav', after(click(0.03, 2600, 180, 0.5, rng), click(0.04, 1900, 150, 0.4, rng), 0.03))   # a lamp's switch: click-clack
    # One note each, played higher or lower for the others: Sounds.note("note_piano", at, semitones).
    # A soft piano, middle C (C4): a felt hammer, the low partials ringing on, the high ones gone fast.
    write('note_piano.wav', note(2.0, 261.63, [(1, 1.0, 1.6), (2, 0.5, 2.4), (3, 0.25, 3.5), (4, 0.12, 5), (5, 0.06, 7)], attack=0.006))
    # A music box's tine, C5: bright and bell-like, its partials not quite in tune with each other.
    write('note_music_box.wav', note(1.5, 523.25, [(1, 1.0, 3.0), (2.98, 0.3, 7), (5.6, 0.15, 12)], attack=0.001))
    for script in sorted((Path(__file__).resolve().parent / 'sounds').glob('*.py')):   # each room's own sounds
        print('running', script.name)
        runpy.run_path(str(script), run_name='__main__')
    print('wrote', ', '.join(p.name for p in sorted(OUT.glob('*.wav'))))
