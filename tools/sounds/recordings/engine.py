"""Cut the driving engine's sounds, turn by turn, from one Freesound recording.

    python tools/sounds/recordings/engine.py <source folder>

A recording that is only played faster sounds like a knob being turned: the pipes and the body ring higher
with the speed, and in a real car they do not. So the engine gets a row of loops, about a tenth apart. None is
played more than about 7 % away from its own speed. The rev-ups and the falls back to idle stay whole.

Every loop is cut from whole engine cycles (two turns of the crank, eight shots) and begins at the same place
of the crank. So two loops that take over from each other do not work against each other.

Two microphones stay apart, because they belong to two ends of the car: `drive_exhaust_*` is the one at the
tailpipe, `drive_motor_*` the one near the engine. engine_voice.gd plays them there and needs the tables that
this script prints. Players and builders need no source. See godot/sounds/CREDITS.md for the licence.
It needs numpy and FFmpeg.
"""
import argparse
from pathlib import Path
import subprocess

import numpy as np

SOURCE = 779211
RATE = 48000                 # of the recording
LOW = 4000                   # enough to follow the engine by its deep tones
SOUNDS = Path(__file__).resolve().parents[3] / 'godot' / 'sounds'

# Seconds, and between which speeds (turns a minute) the engine is then: read from the spectrogram's lines.
# It only keeps the search from taking half or double the speed.
GUIDE = np.array([
    (0, 600, 2800), (3.9, 600, 2800), (4.2, 620, 740), (25.8, 660, 760), (41.6, 690, 790), (41.9, 690, 1600),
    (42.8, 1000, 1600), (43.6, 1200, 1360), (64.5, 1230, 1360), (65.5, 1300, 1420), (77.6, 1300, 1420),
    (78.2, 1350, 1800), (80, 1850, 2100), (116.6, 1950, 2250), (117.0, 1500, 2200), (117.8, 780, 1300),
    (118.2, 780, 900), (119.0, 780, 950), (119.4, 800, 1150), (119.7, 900, 1700), (120.2, 1800, 2500),
    (120.5, 2300, 2650), (120.75, 2200, 2700), (121.5, 1700, 2300), (122, 1700, 2000), (123.5, 1950, 2200),
    (125.5, 1850, 2100), (126.4, 1350, 1850), (127.3, 800, 1150), (127.8, 780, 900), (128.2, 800, 1050),
    (128.5, 900, 1500), (129.2, 2000, 2600), (129.6, 2200, 2650), (130.2, 1700, 2400), (131, 850, 1300),
    (131.6, 800, 900), (132.9, 800, 900), (133.4, 1000, 1450), (134, 1340, 1450), (135.8, 1380, 1500),
    (136.8, 1250, 1600), (137.05, 900, 1600), (137.4, 1500, 2300), (137.8, 2100, 2700), (138.2, 1600, 2700),
    (138.6, 1200, 2300), (139.0, 2000, 2700), (139.6, 1700, 2300), (140.2, 1850, 2100), (142.2, 1880, 2150),
    (143.5, 2100, 2350), (146.2, 2150, 2350), (147, 1500, 2000), (148.2, 850, 1400), (148.8, 790, 900),
    (150.8, 780, 880), (151.6, 400, 900), (155, 400, 900)])

# The loops: turns a minute, then from which seconds the cycles come. One stretch that is long enough is taken
# as it is. From several, short pieces are laid end to end, each time in another order.
# A foot that hardly touches the gas:
COAST = [
    (690, [(9.8, 13.9)]),
    (738, [(35.9, 40.1)]),
    (830, [(118.25, 119.35), (131.65, 133.12), (148.95, 150.85)]),
    (910, [(118.6, 119.42), (131.45, 133.15), (148.95, 150.85)]),
    (1000, [(118.95, 119.45), (131.38, 131.9), (132.75, 133.15), (149.1, 150.7)]),
    (1110, [(44.8, 48.8)]),
    (1245, [(44.8, 48.8)]),
    (1355, [(72.5, 76.5)]),
    (1480, [(65.6, 68.7)]),
    (1610, [(77.9, 78.32), (117.1, 117.36), (126.3, 126.75), (130.5, 130.76), (147.06, 147.56)]),
    (1780, [(78.26, 79.3), (125.9, 126.36), (146.84, 147.2)]),
    (1995, [(83.3, 87.0)]),
    (2140, [(91.0, 94.0), (101.2, 103.2)]),
    (2350, [(120.84, 121.16), (129.42, 130.08)]),
]
# An open throttle. The recording has it only while the engine is torn up, a few cycles at each speed: the first list.
# They are too few for a loop. Steady cycles of nearly the same speed, the second list, fill it up. An open throttle has
# the same tone at every speed (OPEN: measured, within 3 dB from 1200 to 2300 turns), so every cycle here gets that tone.
GAS = [
    (910, [(119.35, 119.6), (128.3, 128.45), (133.14, 133.28)], [(118.6, 119.42), (131.45, 133.15), (148.95, 150.85)]),
    (1000, [(42.13, 42.4), (119.46, 119.72), (128.3, 128.56), (133.14, 133.4)], [(118.95, 119.45), (131.38, 131.9), (132.75, 133.15), (149.1, 150.7)]),
    (1110, [(42.25, 42.6), (119.58, 119.82), (128.42, 128.65), (133.26, 133.5)], [(44.8, 48.8)]),
    (1245, [(42.46, 42.87), (119.68, 119.91), (128.52, 128.74), (133.36, 133.78)], [(44.8, 48.8)]),
    (1355, [(42.66, 42.88), (77.6, 77.88), (119.78, 119.91), (128.62, 128.74), (133.56, 133.86), (136.86, 137.06)], [(72.5, 76.5)]),
    (1480, [(77.76, 78.12), (119.78, 119.91), (128.62, 128.82), (136.94, 137.14)], [(65.6, 68.7)]),
    (1610, [(77.92, 78.42), (128.7, 128.82), (137.02, 137.22)], [(126.38, 126.7), (147.12, 147.55)]),
    (1780, [(78.2, 78.98), (119.88, 120.12), (128.72, 128.97), (137.12, 137.34)], [(78.26, 78.98), (125.95, 126.36)]),
    (1960, [(119.98, 120.3), (128.84, 129.08), (137.26, 137.46), (138.52, 138.72)], [(83.3, 87.0)]),
    (2140, [(120.1, 120.56), (128.96, 129.26), (137.34, 137.6), (138.6, 138.84)], [(91.0, 94.0)]),
    (2340, [(120.44, 120.78), (129.14, 129.4), (137.5, 137.8), (138.74, 138.93)], [(143.6, 146.0)]),
]
OPEN = [(119.92, 120.6), (128.74, 129.3), (137.2, 137.56), (138.54, 138.76)]
REAL = .45                                  # so often the next piece of such a loop comes from the first list
GAS_LOUD = (-14.2, 4.5)                     # dB at 1800 turns, and how much louder an octave higher. With an open throttle
                                            # the real one is 17 dB louder than with hardly any gas. This is 8 to 10.
# Whole pieces, from second to second: the throttle is torn open, and the engine falls back. A rise ends before the foot
# lifts again. The first fall begins where the speed does fall, and the second ends at 1350 turns: there the recorded foot
# stayed on the gas for a moment, and the engine hung.
PIECES = {'rise_1': (119.2, 120.7), 'rise_2': (128.2, 129.34), 'rise_3': (136.9, 137.76),
          'fall_1': (129.9, 132.1), 'fall_2': (146.1, 147.76), 'fall_3': (125.3, 128.3)}

EXHAUST, MOTOR = 3, 2                       # the fourth microphone and the third
FINE = {EXHAUST: 24000, MOTOR: 44000}       # samples a second. The tailpipe has nothing above its first few thousand
SPARE = 64                                  # samples after a loop's end, the same as its first ones: Godot reads one too far
LOUD = .57                                  # how much of the real differences in loudness stays
MIDDLE = -31.0                              # dB: what stays as loud as it is
UP = 9.0                                    # dB: then all of it louder
NOSE = -9.0                                 # dB: the engine against the tailpipe. The microphone there stood closer

# The search loses its place where the throttle opens or shuts, and counts on from another cylinder. From each second on
# the cycles begin so much later, in cycles. Found by laying the stretches on each other at the same speed.
# None: too far from every other speed to tell, so all places are tried.
SLIPS = [(0, None), (43.1, 0), (90.65, .934), (113.0, .783), (117.0, None), (119.9, .695), (121.5, .535), (126.1, .824),
         (127.5, None), (128.7, .107), (131.0, None), (133.5, .09), (136.2, .398), (137.15, .514), (137.9, .092),
         (138.45, .162), (139.9, .479), (146.95, .801), (148.3, None)]


def decoded(source, microphone, rate):
    data = subprocess.check_output(['ffmpeg', '-v', 'error', '-i', str(source), '-af',
                                    f'pan=mono|c0=c{microphone},highpass=f=28', '-ar', str(rate), '-f', 'f32le', '-'])
    return np.frombuffer(data, 'f4')


# ---------- where each cycle begins ----------

def band(x, rate, low, high):
    f = np.fft.rfftfreq(len(x), 1 / rate)
    keep = 1 / (1 + (low / np.maximum(f, 1e-3)) ** 8) / (1 + (f / high) ** 8)
    return np.fft.irfft(np.fft.rfft(x) * keep, len(x))


def around(v, n):
    """The sum of n values about each one."""
    c = np.concatenate([[0], np.cumsum(v)])
    i = np.arange(len(v)) - int(n) // 2
    return c[np.clip(i + int(n), 0, len(v))] - c[np.clip(i, 0, len(v))]


def followed(x):
    """The engine's speed over time: how alike each cycle is to the next, for every length it may have, and the
    smoothest way through that."""
    y = band(x, LOW, 28, 320)
    y = y / y.std()
    speeds = np.exp(np.arange(np.log(560), np.log(2900), .004))
    at = np.arange(0, len(y), LOW // 200)
    alike = np.zeros((len(at), len(speeds)), 'f4')
    for j, speed in enumerate(speeds):
        length = LOW * 120 / speed
        whole, part = int(length), length % 1
        later = np.roll(y, -whole) * (1 - part) + np.roll(y, -whole - 1) * part
        n = 1.15 * length
        fit = around(y * later, n) / (np.sqrt(around(y * y, n) * around(later * later, n)) + 1e-9)
        alike[:, j] = fit[np.clip((at - length / 2).round().astype(int), 0, len(y) - 1)]
    t = at / LOW
    low, high = (np.exp(np.interp(t, GUIDE[:, 0], np.log(GUIDE[:, k])))[:, None] for k in (1, 2))
    score = alike + .03 * np.log2(speeds / 1000) - 3 * ((speeds < low) | (speeds > high))
    reach = 8
    off = np.arange(-reach, reach + 1)
    cost = .12 * (abs(off) / 2) ** 1.3
    best, back = score[0].copy(), np.zeros(score.shape, 'i2')
    here = np.arange(len(speeds))
    for k in range(1, len(t)):
        wide = np.full(len(speeds) + 2 * reach, -1e9)
        wide[reach:-reach] = best
        ways = np.stack([wide[reach + o:reach + o + len(speeds)] - c for o, c in zip(off, cost)])
        chosen = ways.argmax(0)
        best = score[k] + ways[chosen, here]
        back[k] = here + off[chosen]
    path = np.zeros(len(t), int)
    j = int(best.argmax())
    for k in range(len(t) - 1, -1, -1):
        path[k] = j
        j = back[k][j]
    return t, speeds[path]


def marks_of(x):
    """The second at which each cycle begins, moved until neighbours lie on each other."""
    t, speed = followed(x)
    soft = np.hanning(13)
    speed = np.exp(np.convolve(np.pad(np.log(speed), 6, 'edge'), soft / soft.sum(), 'valid'))
    turns = np.concatenate([[0], np.cumsum((speed[1:] + speed[:-1]) / 240 * np.diff(t))])
    first = np.interp(4.6, t, turns)
    count = int(np.interp(151.2, t, turns) - first)
    m = np.interp(first + np.arange(count + 1), turns, t)
    y, ts = band(x, LOW, 30, 300), np.arange(len(x)) / LOW
    n, spare = 256, 20
    for _ in range(40):
        u = np.arange(-spare, n + spare) / n
        wide = np.interp((m[:-1, None] + np.diff(m)[:, None] * u).ravel(), ts, y).reshape(count, -1)
        one = wide[:, spare:-spare]
        one = one / (np.linalg.norm(one, axis=1, keepdims=True) + 1e-9)
        about = np.zeros_like(one)
        for o, w in ((1, 1), (2, .7), (3, .4)):
            about[o:] += w * one[:-o]
            about[:-o] += w * one[o:]
        about /= np.linalg.norm(about, axis=1, keepdims=True) + 1e-9
        fits = np.stack([(wide[:, s:s + n] * about).sum(1) / (np.linalg.norm(wide[:, s:s + n], axis=1) + 1e-9)
                         for s in range(2 * spare + 1)], 1)
        k = np.clip(fits.argmax(1), 1, 2 * spare - 1)
        row = np.arange(count)
        a, b, c = fits[row, k - 1], fits[row, k], fits[row, k + 1]
        ask = (k - spare + .5 * (a - c) / (a - 2 * b + c - 1e-9)) / n * np.diff(m)
        trust = np.clip(fits.max(1) - .3, 0, 1) ** 2 + 1e-4
        near = np.exp(-.5 * (np.arange(-6, 7) / 1.6) ** 2)
        move = np.convolve(np.pad(ask * trust, 6, 'edge'), near, 'valid') / np.convolve(np.pad(trust, 6, 'edge'), near, 'valid')
        move = np.clip(move, -.03 * np.diff(m), .03 * np.diff(m))
        m = m + .7 * np.concatenate([[move[0]], (move[1:] + move[:-1]) / 2, [move[-1]]])
    return m


class Engine:
    def __init__(self, source):
        self.low = decoded(source, EXHAUST, LOW)
        self.m = marks_of(self.low)
        self.y = band(self.low, LOW, 30, 350)
        self.speed = 120 / np.diff(self.m)
        self.middle = (self.m[1:] + self.m[:-1]) / 2
        self.x = {mic: decoded(source, mic, RATE) for mic in (EXHAUST, MOTOR)}
        self.level = {}
        for mic, x in self.x.items():
            power = np.concatenate([[0], np.cumsum(x.astype('f8') ** 2)])
            i = np.clip((self.m * RATE).astype(int), 0, len(x))
            db = 10 * np.log10(np.diff(power[i]) / np.diff(i) + 1e-12)
            self.level[mic] = np.convolve(np.pad(db, 2, 'edge'), [.1, .2, .4, .2, .1], 'valid')
        self.tone = {mic: self.standing(mic) for mic in self.x}

    def standing(self, mic):
        """What the pipes and the body make louder or softer, whatever the speed: the mean of all speeds, each
        counted once."""
        f = np.geomspace(25, 20000, 400)
        rows = []
        for speed in np.geomspace(700, 2380, 16):
            pick = np.where(abs(np.log(self.speed / speed)) < .04)[0]
            pick = pick[(self.middle[pick] > 43) | (speed < 800)]
            if len(pick) == 0:
                continue
            total = 0
            for i in pick[np.linspace(0, len(pick) - 1, min(len(pick), 24)).astype(int)]:
                a = int(self.m[i] * RATE)
                z = self.x[mic][a:a + 9600] * np.hanning(9600)
                p = abs(np.fft.rfft(z, 1 << 15)) ** 2
                total = total + p / p.sum()
            sums = np.concatenate([[0], np.cumsum(total)])
            edge = lambda g: np.clip(g / RATE * (1 << 15), 1, (1 << 14) - 1)
            lo, hi = edge(f / 1.16), edge(f * 1.16) + 1
            rows.append(10 * np.log10((np.interp(hi, np.arange(len(sums)), sums) - np.interp(lo, np.arange(len(sums)), sums)) / (hi - lo)))
        return f, np.mean(rows, 0)

    def cycles(self, a, b):
        """The numbers of the cycles between two seconds."""
        i = np.where((self.m[:-1] >= a - .004) & (self.m[1:] <= b + .004))[0]
        return int(i[0]), int(i[-1]) + 1

    def turned(self, i, shift):
        """The second of a place in the run of cycles: i counts cycles, with a fraction."""
        return np.interp(np.asarray(i) + shift, np.arange(len(self.m)), self.m)

    def read(self, mic, t, rate):
        """The microphone at these seconds, without what the new rate cannot hold."""
        a, b = int((t.min() - .05) * RATE), int((t.max() + .05) * RATE)
        x = self.x[mic][a:b]
        n = len(x)
        f = np.fft.rfftfreq(n, 1 / RATE)
        X = np.fft.rfft(x * np.minimum(1, np.minimum(np.arange(n), n - np.arange(n)) / 960)) / (1 + (f / (.44 * rate)) ** 24) ** .5
        fine = np.fft.irfft(X, n * 4) * 4
        return np.interp(t, a / RATE + np.arange(n * 4) / (4 * RATE), fine)

    def kept_in_place(self, z, mic, rate, faster):
        """Cycles laid closer or wider carry the ring of the pipes with them. Put it back where it was."""
        if abs(np.log(faster)) < .004:
            return z
        f, db = self.tone[mic]
        g = np.fft.rfftfreq(len(z), 1 / rate)
        fix = np.interp(g, f, db) - np.interp(g / faster, f, db)
        return np.fft.irfft(np.fft.rfft(z) * 10 ** (np.clip(fix, -9, 9) / 20), len(z))


# ---------- the loops ----------

def samples(mic, speed):
    """In one cycle, so that both this and the sample rate are whole numbers. And the rate."""
    step = 120 // np.gcd(120, speed)
    n = int(round(FINE[mic] * 120 / speed / step) * step)
    return n, n * speed // 120


def crossing(a, b, t):
    """From a to b without a dip or a bump, however alike the two are."""
    like = np.clip((a * b).sum() / (np.sqrt((a * a).sum() * (b * b).sum()) + 1e-12), 0, 1)
    ca, cb = np.cos(t * np.pi / 2), np.sin(t * np.pi / 2)
    return (a * ca + b * cb) / np.sqrt(1 + 2 * like * ca * cb)


def loop(e, mic, speed, stretches, shifts, dice, seconds=3.9, real=0, tone=None):
    """One loop: whole cycles, all as long as this speed wants them, closed to a ring. `real`: so many of the stretches
    are rare ones, and their cycles come up more often than their number would have it. `tone`: every piece gets it.
    Without one, pieces from several places get the mean of their tones, so that no place stands out."""
    n, rate = samples(mic, speed)
    runs = [e.cycles(a, b) for a, b in stretches]
    want = max(8, round(seconds * speed / 120))
    if len(runs) == 1 and runs[0][1] - runs[0][0] >= .7 * want:
        plan = [(runs[0][0], min(want, runs[0][1] - runs[0][0] - 1))]
    else:
        plan, lately = [], []
        while sum(k for _, k in plan) < want:
            k = int(dice.integers(1, 4))
            among = runs[:real] if dice.random() < REAL and real else runs[real:]
            starts = [i for a, b in among for i in range(a, b - k + 1)]
            starts = [i for i in starts if not any(abs(i - j) < 2 for j in lately)]
            if not starts:
                k = 1
                starts = [i for a, b in runs for i in range(a, b)]
                starts = [i for i in starts if i not in lately[-4:]]
            i = int(dice.choice(starts))
            plan.append((i, k))
            lately = (lately + list(range(i, i + k)))[-min(8, max(3, sum(b - a for a, b in runs) // 3)):]
    half = round((.34 if len(plan) == 1 else .13) * n)       # of a crossing, in samples
    whole = sum(k for _, k in plan) * n
    ring = np.zeros(whole)
    raw = []
    for i, k in plan:
        own = 120 / (e.m[i + k] - e.m[i]) * k
        place = np.arange(-half, k * n + half) / n
        which = next(r for r in range(len(runs)) if runs[r][0] <= i < runs[r][1])
        run, moved = runs[which], shifts[which]

        def heard(at):
            return e.read(mic, e.turned(at, moved), rate)
        z = heard(i + place)
        if mic == MOTOR:
            # The fan's hiss drowns the engine here. What comes back in every cycle is the engine: more of that.
            # Its neighbours are looked for in the same stretch.
            others = [o for o in range(-4, 5) if o and run[0] <= i + o and i + k + o <= run[1]][:6]
            if others:
                same = (z + sum(heard(i + o + place) for o in others)) / (len(others) + 1)
                z = 1.45 * same + .62 * (z - same)
        raw.append((e.kept_in_place(z, mic, rate, speed / own), k))
    if len(plan) > 1:
        tones = [tone_of(z * np.hanning(len(z)), rate) for z, _ in raw]
        tone = np.mean(tones, 0) if tone is None else tone
        raw = [(toned(z, rate, np.clip(tone - own, -20, 22)), k) for (z, k), own in zip(raw, tones)]
    pieces = []
    for z, k in raw:
        # Equally loud all the way, but not quite: a little of its own life stays.
        place = np.arange(-half, k * n + half) / n
        about = np.array([np.sqrt(np.mean(z[half + j * n:half + (j + 1) * n] ** 2)) for j in range(k)])
        if k > 6:
            about = np.exp(np.convolve(np.pad(np.log(about), 4, 'edge'), np.ones(9) / 9, 'valid'))
        z = z / np.interp(place, np.arange(k) + .5, about) ** .85
        pieces.append(z / np.sqrt(np.mean(z * z)))
    at = 0
    t = (np.arange(2 * half) + .5) / (2 * half)
    for j, z in enumerate(pieces):
        k = (len(z) - 2 * half)
        ring[(at + half + np.arange(k - 2 * half)) % whole] = z[2 * half:k]
        before = pieces[j - 1]
        ring[(at - half + np.arange(2 * half)) % whole] = crossing(before[-2 * half:], z[:2 * half], t)
        at += k
    return ring, rate


def behind(a, b, reach):
    """How far b lies behind a, in cycles, at most `reach`, and how alike they are then."""
    n = len(a)
    c = np.fft.irfft(np.conj(np.fft.rfft(a)) * np.fft.rfft(b), n) / (np.linalg.norm(a) * np.linalg.norm(b))
    k = np.arange(n)
    c = np.where(np.minimum(k, n - k) <= reach * n, c, -1)
    k = int(c.argmax())
    return (k if k < n / 2 else k - n) / n, c[k]


def shape(e, first, last, shift, n=512):
    """The mean of these cycles, deep tones only."""
    t = e.turned(np.arange(first * n, last * n) / n, shift)
    z = np.interp(t, np.arange(len(e.y)) / LOW, e.y).reshape(-1, n)
    return (z / np.linalg.norm(z, axis=1, keepdims=True)).mean(0)


def slip(second):
    return next(s for from_, s in reversed(SLIPS) if second >= from_)


def lined_up(e, stretches, like, reach=.09):
    """Where the cycles of each stretch begin, so that they lie on `like` and on each other."""
    shifts, so_far = [], like
    for a, b in stretches:
        guess = slip(a)
        i, j = e.cycles(a, b)
        off, fit = 0, 1
        if so_far is not None:
            off, fit = behind(so_far, shape(e, i, j, guess or 0), .5 if guess is None else reach)
        shifts.append((guess or 0) + off)
        mine = shape(e, i, j, shifts[-1])
        so_far = mine if so_far is None else so_far / np.linalg.norm(so_far) + mine / np.linalg.norm(mine)
        print(f'    {a:7.2f} to {b:7.2f}  moved by {off:+.3f}, alike {fit:.2f}')
    return shifts, so_far


BANDS = 63 * 2 ** (np.arange(26) / 3)


def tone_of(x, rate):
    """dB in each band, an octave wide: so wide that a single note that moves through it does not count."""
    p, f = abs(np.fft.rfft(x)) ** 2, np.fft.rfftfreq(len(x), 1 / rate)
    out = []
    for hz in BANDS:
        pick = (f > hz / 1.42) & (f < hz * 1.42)
        out.append(10 * np.log10(p[pick].mean() + 1e-20) if hz * 1.42 < rate / 2.2 else np.nan)
    out = np.array(out) - 10 * np.log10(p.mean())
    return np.where(np.isnan(out), np.nanmin(out), out)


def toned(x, rate, db):
    f = np.fft.rfftfreq(len(x), 1 / rate)
    return np.fft.irfft(np.fft.rfft(x) * 10 ** (np.interp(np.log(np.maximum(f, 1)), np.log(BANDS), db) / 20), len(x))


def one_family(rings, low):
    """The fan and the belts hissed more in some minutes of the recording than in others. Each loop gets the tone that
    the whole row has at its speed: a straight line through all of them, band by band. Below `low` nothing changes."""
    speeds = np.log(np.array([s for s, _, _ in rings]) / 1300)
    tones = np.array([tone_of(x, rate) for _, x, rate in rings])
    line = np.stack([np.polyval(np.polyfit(speeds, tones[:, k], 1), speeds) for k in range(len(BANDS))], 1)
    much = np.clip(np.log2(BANDS / low), 0, 1)
    fixes = np.clip(line - tones, -12, 12) * much
    done = [toned(x, rate, fix) for (_, x, rate), fix in zip(rings, fixes)]
    return [x / np.sqrt(np.mean(x * x)) for x in done], fixes


def how_alike(a, n, b, m, tries=40, points=1024):
    """Two loops that run side by side, any cycle of the one with any of the other."""
    def bent(x, k, j):
        c = x.reshape(-1, k)
        c = c[j % len(c)]
        return np.fft.irfft(np.fft.rfft(c)[:, :points // 2 + 1], points)
    j = np.arange(tries)
    p, q = bent(a, n, j), bent(b, m, j * 7)
    return (p * q).sum() / np.sqrt((p * p).sum() * (q * q).sum())


def like_itself(x, n):
    """The same for one loop that takes over from itself at another place."""
    c = x.reshape(-1, n)
    return np.mean([(c * np.roll(c, k, 0)).sum() / (c * c).sum() for k in (2, 3, 5, 7) if k < len(c)])


def to_the_ear(x, rate):
    """dB, as the ear weighs it. Between the A curve, which hardly counts the boom of a pipe, and that of broadcasters,
    which counts nearly all of it."""
    f = np.maximum(np.fft.rfftfreq(len(x), 1 / rate), 1)
    p = abs(np.fft.rfft(x)) ** 2
    a = 1.26 * 12194 ** 2 * f ** 4 / ((f * f + 20.6 ** 2) * np.sqrt((f * f + 107.7 ** 2) * (f * f + 737.9 ** 2)) * (f * f + 12194 ** 2))
    k = f * f / (f * f + 38 ** 2) * 10 ** (.2 * f * f / (f * f + 1500 ** 2))
    return 5 * np.log10((p * a * a).sum()) + 5 * np.log10((p * k * k).sum()) - 20 * np.log10(len(x))


def even(speeds, rings):
    """So many dB each loop stands off the smooth line through its row. The ear must not hear where one takes over."""
    db = np.array([to_the_ear(x, rate) for x, rate in rings])
    at = np.log(np.asarray(speeds) / 1300)
    return db - np.polyval(np.polyfit(at, db, 3), at)


def treble(x, rate, db, hz):
    f = np.fft.rfftfreq(len(x), 1 / rate)
    return np.fft.irfft(np.fft.rfft(x) * 10 ** (db * f * f / (f * f + hz * hz) / 20), len(x))


def loudness(natural):
    """The real engine is 27 dB louder flat out than at idle. Nobody wants that in the ears all day."""
    return MIDDLE + LOUD * (natural - MIDDLE)


def gas_level(speed):
    return GAS_LOUD[0] + GAS_LOUD[1] * np.log2(np.asarray(speed) / 1800)


def build(e, folder):
    dice = np.random.default_rng(1980)
    # How loud the tailpipe really is at each speed, as a smooth line: a loop never stands out from its neighbours.
    speeds = np.array([s for s, _ in COAST], float)
    db = [np.mean(np.concatenate([e.level[EXHAUST][slice(*e.cycles(a, b))] for a, b in cuts])) for _, cuts in COAST]
    line = np.polyfit(np.log(speeds / 1300), db, 3)

    def natural(speed):
        return np.polyval(line, np.log(np.asarray(speed) / 1300))
    print('coast', ' '.join(f'{s:.0f}:{d:.1f}/{natural(s):.1f}' for s, d in zip(speeds, db)))

    # Every loop begins at the same place of the crank as the one beside it.
    start = [s for s, _ in COAST].index(1355)
    shapes, starts = {}, {}
    order = [(k, None if k == start else k - 1) for k in range(start, len(COAST))]
    order += [(k, k + 1) for k in range(start - 1, -1, -1)]
    for k, beside in order:
        speed, cuts = COAST[k]
        print('coast', speed)
        starts['coast', speed], shapes['coast', speed] = lined_up(e, cuts, None if beside is None else shapes['coast', COAST[beside][0]])
    # With an open throttle: the steady cycles beside the loop above of the same speed, then the rare ones beside those.
    for speed, rare, steady in GAS:
        print('gas', speed)
        near = min((s for s, _ in COAST), key=lambda s: abs(s - speed))
        found, shapes['gas', speed] = lined_up(e, steady + rare, shapes['coast', near])
        starts['gas', speed] = found[len(steady):] + found[:len(steady)]

    # The engine itself: one line for how loud, from all of its loops.
    db = [np.mean(np.concatenate([e.level[MOTOR][slice(*e.cycles(a, b))] for a, b in cuts])) for _, cuts in COAST]
    slope = np.polyfit(np.log(speeds / 1300), db, 1)

    def motor(speed):
        natural_db = np.polyval(slope, np.log(np.asarray(speed) / 1300))
        return MIDDLE + LOUD * (natural_db - np.polyval(slope, 0)) + UP + NOSE

    def pushed(speed):
        return loudness(natural(speed)) + UP

    # What an open throttle sounds like: the mean of all of its stretches.
    torn = [e.read(EXHAUST, np.arange(int(a * 24000), int(b * 24000)) / 24000, 24000) for a, b in OPEN]
    tones = np.array([tone_of(x * np.hanning(len(x)), 24000) for x in torn])
    open_tone = tones.mean(0)
    print('OPEN spread of the bands, dB', np.round(tones.std(0), 1))

    # The three rows have different lengths, so a steady engine never hears them come round together.
    motor_tone = None
    for kind, row, mic, low, seconds, level in (('exhaust', 'coast', EXHAUST, 300, 3.9, pushed), ('exhaust_gas', 'gas', EXHAUST, 300, 3.3, gas_level),
                                                ('motor', 'coast', MOTOR, 120, 2.7, motor)):
        rings = []
        for cut in (GAS if row == 'gas' else COAST):
            cuts, more = cut[1], {}
            if row == 'gas':
                cuts, more = cut[1] + cut[2], dict(real=len(cut[1]), tone=open_tone)
            rings.append((cut[0], *loop(e, mic, cut[0], cuts, starts[row, cut[0]], dice, seconds, **more)))
        if mic == MOTOR:
            rings = [(s, treble(x, rate, -8, 1200), rate) for s, x, rate in rings]
        done, fixes = one_family(rings, low)
        row_speeds = [s for s, _, _ in rings]
        done = [x * 10 ** (level(s) / 20) for s, x in zip(row_speeds, done)]
        off = even(row_speeds, [(x, r) for x, (_, _, r) in zip(done, rings)])
        done = [x * 10 ** (-d / 20) for x, d in zip(done, off)]
        for k, (speed, _, rate) in enumerate(rings):
            x = done[k]
            write(folder / f'drive_{kind}_{speed}.wav', np.concatenate([x, x[:SPARE]]), rate)
            print(f'drive_{kind}_{speed}.wav {len(x) / rate:.2f} s, {rate} Hz, mean {20 * np.log10(x.std()):.1f} dB, peak {20 * np.log10(abs(x).max()):.1f}, '
                  f'tone moved by {fixes[k].min():+.0f} to {fixes[k].max():+.0f} dB, level by {-off[k]:+.1f}')
        beat = [samples(mic, s)[0] for s in row_speeds]
        alike = [how_alike(x, n, y, m) for x, y, n, m in zip(done, done[1:], beat, beat[1:])]
        print(f'ALIKE {kind}', [round(float(max(0, a)), 2) for a in alike] + [0.0])
        print(f'SELF {kind}', [round(float(max(0, like_itself(x, n))), 2) for x, n in zip(done, beat)])
        print(f'LEVEL {kind}', [round(float(level(s)), 1) for s in row_speeds])
        if row == 'gas':
            ends = [next(k for k, s in enumerate(speeds) if s == near) for near in (910, 1355, 2350)]
            both = [how_alike(pipe[k], samples(mic, int(speeds[k]))[0], done[j], beat[j]) for k, j in zip(ends, (0, 4, 10))]
            print('ROWS alike at the same speed', np.round(both, 2))
        elif mic == EXHAUST:
            pipe = done
        else:
            tones = np.array([tone_of(x, rate) for x, (_, _, rate) in zip(done, rings)])
            motor_tone = [np.polyfit(np.log(speeds / 1300), tones[:, k], 1) for k in range(len(BANDS))]

    for name, (a, b) in PIECES.items():
        i, j = e.cycles(a, b)
        rises = name.startswith('rise')
        # Lined up with the loops at both ends. In between the search was less sure, so the rest is shared out.
        ends = []
        for where, k in (('first', i), ('last', j - 5)):
            speed = float(np.mean(e.speed[k:k + 5]))
            row = 'gas' if rises and speed > 1500 else 'coast'
            near = min((s for r, s in shapes if r == row), key=lambda s: abs(np.log(s / speed)))
            guess = slip(e.m[k])
            off, fit = behind(shapes[row, near], shape(e, k, k + 5, guess or 0), .5 if guess is None else .12)
            ends.append((guess or 0) + off)
            print(f'{name} {where} {speed:.0f} beside {row} {near}: moved by {off:+.3f}, alike {fit:.2f}')
        one = ends[0]
        two = one + (ends[1] - one + .5) % 1 - .5
        n = j - i
        shift = one + (two - one) * np.clip((np.arange(n + 1) - 2.5) / (n - 5), 0, 1)
        marks = e.turned(np.arange(i, j + 1), shift)
        first, last = marks[0], marks[-1]
        # The gain follows the loops: as loud as they are at the same speed and gas. So neither end of it stands out.
        real, speed = e.level[EXHAUST][i:j], e.speed[i:j]
        want = loudness(np.convolve(np.pad(real, 3, 'edge'), np.ones(7) / 7, 'valid')) + UP
        if rises:
            shut = natural(speed)
            wide = np.clip((real - shut) / np.percentile(real - shut, 75), 0, 1.1)
            want = pushed(speed) + wide * (gas_level(speed) - pushed(speed))
        level = np.convolve(np.pad(real, 3, 'edge'), np.ones(7) / 7, 'valid') if not rises else real
        hum = np.convolve(np.pad(e.level[MOTOR][i:j], 4, 'edge'), np.ones(9) / 9, 'valid')
        gain = {EXHAUST: want - level, MOTOR: motor(speed) - hum}
        for mic in (EXHAUST, MOTOR):
            rate = FINE[mic]
            t = first + np.arange(int((last - first) * rate)) / rate
            z = e.read(mic, t, rate)
            z = z * 10 ** ((np.interp(t, e.middle[i:j], gain[mic])) / 20)
            if mic == MOTOR:
                before = np.sqrt(np.mean(z * z))
                here = np.log(np.exp(np.log(speed).mean()) / 1300)
                z = toned(z, rate, np.clip([np.polyval(line_, here) for line_ in motor_tone] - tone_of(z, rate), -14, 14))
                z *= before / np.sqrt(np.mean(z * z))
            edge = round(.004 * rate)
            z[:edge] *= np.arange(edge) / edge
            z[-edge * 5:] *= np.arange(edge * 5)[::-1] / (edge * 5)
            file = f"drive_{'motor' if mic == MOTOR else 'exhaust'}_{name}.wav"
            write(folder / file, z, rate)
            print(f'{file} {len(z) / rate:.2f} s, peak {20 * np.log10(abs(z).max()):.1f}')
        print(f'MARKS {name}', ', '.join(f'{v:.4f}' for v in marks - first))
        print(f'SPEEDS {name}', ' '.join(f'{v:.0f}' for v in 120 / np.diff(marks)))


def write(path, x, rate):
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(rate), '-ac', '1', '-i', '-',
                    '-c:a', 'pcm_s16le', '-ar', str(rate), str(path)], input=x.astype('f4').tobytes(), check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('sources', type=Path, help='folder with the original Freesound files')
    parser.add_argument('--output', type=Path, default=SOUNDS)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    build(Engine(next(args.sources.glob(f'{SOURCE}__*'))), args.output)


if __name__ == '__main__':
    main()
