"""Writes the app's small sound effects that are made from scratch into godot/sounds. Run again after
changing one; the output is the same every time. Many that started here are now cut from real recordings
by tools/kenney_sounds.py instead: each is marked `replaced(...)` below, and not written.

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
WRITTEN: list[str] = []   # what this run wrote, for its last line; the recordings are never in it


def write(name: str, samples: list[float]) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    WRITTEN.append(name)
    with wave.open(str(OUT / name), 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b''.join(struct.pack('<h', int(max(-1.0, min(1.0, s)) * 32000)) for s in samples))


def replaced(name: str, samples: list[float]) -> None:
    """A sound that used to be made here and is now cut from a real recording by tools/kenney_sounds.py
    (where it came from: godot/sounds/CREDITS.md). It is not written, so running this can't overwrite the
    recording. It is still made, and thrown away, so the random numbers the sounds after it use, and so
    those sounds, come out exactly as before."""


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


def creak(seconds: float, rng: random.Random) -> list[float]:
    """A door's hinge creaking: stick and slip. A train of tiny knocks that speeds up and slows again,
    each ringing a little in the wood, so it sounds like a groan rather than a buzz. Soft."""
    n = int(RATE * seconds)
    out = [0.0] * n
    t, ring = 0.0, int(RATE * 0.012)
    while t < seconds:
        start = int(t * RATE)
        x = t / seconds
        loud = math.sin(math.pi * x) ** 1.5           # swells and fades over the swing
        pitch = 520 + 260 * x + rng.uniform(-25, 25)  # the wood's ring rises as the door speeds up
        for i in range(min(ring, n - start)):
            u = i / RATE
            out[start + i] += 0.35 * loud * math.exp(-u * 380) * (math.sin(2 * math.pi * pitch * u) + 0.5 * math.sin(2 * math.pi * pitch * 2.1 * u))
        t += 1 / (55 + 45 * math.sin(math.pi * x)) * rng.uniform(0.85, 1.15)   # 55 to 100 knocks a second
    return out


# Touch-tone keys: each is a low and a high pitch together (the standard telephone pairs).
KEY_PITCHES = {'1': (697, 1209), '2': (697, 1336), '3': (697, 1477), '4': (770, 1209), '5': (770, 1336),
               '6': (770, 1477), '7': (852, 1209), '8': (852, 1336), '9': (852, 1477), 'star': (941, 1209),
               '0': (941, 1336), 'hash': (941, 1477)}

if __name__ == '__main__':
    rng = random.Random(742)
    replaced('knob_click.wav', click(0.04, 1800, 160, 0.5, rng))
    replaced('knob_chunk.wav', click(0.12, 420, 45, 0.7, rng))
    write('tv_static.wav', snow(1.0, rng))
    write('dial_tone.wav', [s for s in tones(1.0, 350, 440)])   # North American dial tone; 1 s loops cleanly
    replaced('toaster_down.wav', click(0.1, 300, 50, 0.6, rng))                                  # the lever catches
    replaced('toaster_pop.wav', after(click(0.12, 520, 40, 0.8, rng), bell(0.9, 2093, 5), 0.03))   # the spring, then the ding
    # Landing, breaking and running water are recordings, and so are the clicks, knocks and creaks marked
    # replaced(): godot/sounds/README.md
    for key, pitches in KEY_PITCHES.items():
        write(f'key_{key}.wav', tones(0.15, *pitches))
    replaced('lamp_click.wav', after(click(0.03, 2600, 180, 0.5, rng), click(0.04, 1900, 150, 0.4, rng), 0.03))   # a lamp's switch: click-clack
    # One note, played higher or lower for the others: Sounds.note("note_music_box", at, semitones).
    # (The piano's notes are a real piano now: tools/salamander_notes.py.)
    # A music box's tine, C5: bright and bell-like, its partials not quite in tune with each other.
    replaced('note_music_box.wav', note(1.5, 523.25, [(1, 1.0, 3.0), (2.98, 0.3, 7), (5.6, 0.15, 12)], attack=0.001))
    # A door: its latch clicks home (the bolt slides, then snaps), its hinge creaks, a locked one rattles.
    replaced('door_latch.wav', after(click(0.04, 1500, 120, 0.4, rng), click(0.06, 2400, 150, 0.6, rng), 0.05))
    replaced('door_creak.wav', creak(0.7, rng))
    replaced('door_rattle.wav', after(click(0.05, 700, 90, 0.7, rng), click(0.05, 650, 90, 0.7, rng), 0.07))
    # A drawer or a sliding door: a soft, dull knock at the end of its run, and a bump with a little catch
    # when it goes home. Its own random numbers, so the sounds above stay as they were.
    wood = random.Random(1989)
    replaced('slide_knock.wav', click(0.1, 190, 55, 0.25, wood))
    replaced('slide_shut.wav', after(click(0.09, 230, 50, 0.3, wood), click(0.03, 1250, 170, 0.25, wood), 0.02))
    # A thing that spins freely ticks past a ratchet's teeth: a short, dry, bright tick. Its own random numbers too.
    ratchet = random.Random(1907)
    replaced('spin_click.wav', click(0.025, 2900, 240, 0.55, ratchet))
    # Kitchen extras with their own seeded stream: a 1 s looping microwave magnetron hum (60/120/180 Hz mains
    # hum under soft cavity fan air), and a short carbonated fizz when a bottle cap comes off.
    kitchen_rng = random.Random(2026)
    hum_n = RATE
    hum_air, low_air = [], 0.0
    for i in range(hum_n):
        t = i / RATE
        low_air = 0.72 * low_air + 0.28 * kitchen_rng.uniform(-1, 1)
        mains = 0.20 * math.sin(2 * math.pi * 60 * t) + 0.32 * math.sin(2 * math.pi * 120 * t) + 0.10 * math.sin(2 * math.pi * 180 * t)
        edge = min(1.0, i / 220, (hum_n - i) / 220)
        hum_air.append(0.45 * (mains + 0.14 * low_air) * edge)
    replaced('microwave_hum.wav', hum_air)
    fizz_n = int(RATE * 0.52)
    fizz, prev = [], 0.0
    for i in range(fizz_n):
        t = i / RATE
        raw = kitchen_rng.uniform(-1, 1)
        high = raw - 0.78 * prev   # bright carbonic hiss
        prev = raw
        env = min(1.0, t / 0.008) * math.exp(-t * 6.5)
        fizz.append(0.32 * high * env)
    replaced('bottle_fizz.wav', fizz)
    # The room scripts `from make_sounds import write`: let that be this very module, not a second copy
    # with its own WRITTEN, so the list below has their sounds too.
    sys.modules.setdefault('make_sounds', sys.modules[__name__])
    for script in sorted((Path(__file__).resolve().parent / 'sounds').glob('*.py')):   # each room's own sounds
        print('running', script.name)
        runpy.run_path(str(script), run_name='__main__')
    print('wrote', ', '.join(sorted(WRITTEN)))
    print('left alone, as recordings:', len([p for p in OUT.glob('*.wav') if p.name not in WRITTEN]), 'other .wav files')
