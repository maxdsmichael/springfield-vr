"""Cut the car's sounds from the original Freesound files: starter, road, doors, controls and horn.
The engine on the way has its own script, engine.py.

    python tools/sounds/recordings/car.py <source folder>

Each source keeps the name Freesound gives it, which begins with its number. The game ships the edits.
Players and builders need no source downloads. It needs numpy. See godot/sounds/CREDITS.md for each recording and licence.
"""
import argparse
import array
import math
from pathlib import Path

import numpy as np

if __package__:
    from .prepare import RATE, SOUNDS, decoded, save
else:
    from prepare import RATE, SOUNDS, decoded, save


# 779211 has four microphones. The third is close to the engine (belts, fan, starter), the fourth at the
# exhaust. The exhaust carries the note that follows the engine's speed, so it leads, and a fifth of the
# engine gives it a body. The gentle treble cut brings it near what a microphone inside a 1979 saloon hears
# (635989). Every engine sound is this same mix, so one can fade into another.
IMPALA = 'pan=mono|c0=c3+0.2*c2,treble=g=-10:f=1200'

# One microphone of the pair, the nearer to the glass. The thump at each turn stands 20 dB over the rubbing. A gentle
# compressor brings them nearer to each other, for one should hear the rubber. The blades start from a stand, so it
# fades in. In 349188 the rubber squeaks and rasps: a quarter of its power lies between 1.5 and 6 kHz. That is dry
# glass. In 636504 there is no squeak, and that part is more than 10 dB lower: it stands for wet glass, though nobody
# says whether it rained. The notch takes out a whine of that car, and the lift after it is where the rubber stands out.
WIPER = 'pan=mono|c0=c0,highpass=f=110,acompressor=threshold=0.012:ratio=1.8:attack=10:release=150,afade=t=in:d=0.1'
WIPER_WET = ('pan=mono|c0=c0,highpass=f=160,bandreject=f=830:width_type=h:w=170,equalizer=f=900:t=o:w=2:g=10,'
             'acompressor=threshold=0.003:ratio=2.5:attack=5:release=120,afade=t=in:d=0.1')
WIPE = .66

# Name, Freesound number, first and last second, peak in dBFS, lowest frequency kept, then what else it needs:
#   out     fade-out in seconds
#   squeeze decibels that save()'s limiter takes off the loudest moments
#   eq      more ffmpeg filters
#   quality Vorbis' own scale, if not 5
CUTS = [
    # The starter, the catch and the settling. Two bangs in the exhaust stand far above the rest.
    ('drive_start.ogg', 779211, .936, 5.2, -2.5, 28, dict(eq=IMPALA, out=.8, squeeze=15)),
    ('drive_stop.ogg', 779211, 150.8, 152.42, -12, 28, dict(eq=IMPALA, out=.3)),
    # A small and a hard bump, heard inside a worn-out small car. It rolls slowly there, so the engine is soft. Its
    # hum lies under 90 Hz. What is left of it is 14 dB under the thumps, and fades out with them.
    ('drive_bump_1.ogg', 193781, 44.1515, 44.36, -8, 90, dict(eq='highpass=f=90', out=.12)),
    ('drive_bump_2.ogg', 193781, 47.3195, 47.68, -5, 90, dict(eq='highpass=f=90', out=.2)),
    # Locked wheels until the car stands. The high-pass takes away the engine behind them.
    ('drive_skid.ogg', 244782, 13.862, 16.78, -11, 420, dict(eq='highpass=f=420', out=.3)),
    # Up the glass and down again: the rubber rubs for WIPE seconds, and then the blades turn round with a thump.
    ('car_wiper_dry_out.ogg', 349188, 5.415 - WIPE, 5.75, -17, 110, dict(eq=WIPER, out=.2, squeeze=4)),
    ('car_wiper_dry_back.ogg', 349188, 4.535 - WIPE, 4.87, -19.5, 110, dict(eq=WIPER, out=.15, squeeze=4)),
    ('car_wiper_wet_out.ogg', 636504, 3.85 - WIPE, 4.185, -20, 160, dict(eq=WIPER_WET, out=.2, squeeze=4, quality=9)),
    ('car_wiper_wet_back.ogg', 636504, 5.71 - WIPE, 6.045, -20, 160, dict(eq=WIPER_WET, out=.2, squeeze=4, quality=9)),
    ('car_indicator_on.ogg', 635999, 3.096, 3.18, -14, 420, dict(eq='highpass=f=420', out=.03)),
    ('car_indicator_off.ogg', 635999, 3.386, 3.55, -13, 420, dict(eq='highpass=f=420', out=.05)),
    ('car_key_in.ogg', 635992, .102, .31, -14, 140, dict(out=.05)),
    ('car_key_turn.ogg', 635993, .07, .27, -13, 140, dict(out=.05)),
    ('car_parking_brake_on.ogg', 636001, .297, 1.25, -10, 90, dict(out=.12)),
    ('car_parking_brake_off.ogg', 636001, 1.936, 2.55, -8, 70, dict(out=.15)),
    # A lever at the column, up to Park (two places of it) and down to Drive.
    ('car_gear_1.ogg', 118243, .0745, .34, -13, 60, dict(out=.08, quality=9)),
    ('car_gear_2.ogg', 118243, .4655, .69, -13, 60, dict(out=.08, quality=9)),
    ('car_gear_3.ogg', 118242, .1985, .335, -10.5, 60, dict(out=.05, quality=9)),
    ('car_hood_open.ogg', 630546, .0195, .235, -8, 60, dict(out=.05)),
    ('car_hood_shut.ogg', 630546, 1.787, 2.62, -3, 45, dict(out=.2)),
    ('car_trunk_open.ogg', 264892, .861, 1.2, -9, 80, dict(eq='highpass=f=80', out=.12)),
    # The weight of the lid lies between 40 and 100 Hz, far above the hum there.
    ('car_trunk_shut.ogg', 264892, 7.306, 7.76, -2, 60, dict(out=.12, squeeze=6)),
    ('car_door_open.ogg', 450765, 10.805, 11.045, -9, 70, dict(out=.08)),
    ('car_door_shut_1.ogg', 450765, 33.262, 33.6, -8, 45, dict(out=.12)),
    ('car_door_shut_2.ogg', 450765, 15.944, 16.6, -5, 40, dict(out=.15)),
    ('car_door_shut_3.ogg', 450765, 3.009, 4.05, -2.5, 40, dict(out=.2)),
] + [
    # The window going down, a stroke of the crank each. They swell in and out, so a slow hand can set one
    # after another. The car's own hum lies under 1 kHz, the rubbing above it. They follow each other without a
    # pause, so their peak is far below that of a click: as loud as the wipers and the lever, not louder.
    (f'car_window_crank_{number}.ogg', 635978, start, start + .42, -24, 1000,
     dict(eq='highpass=f=1000,afade=t=in:d=0.07', out=.12))
    for number, start in enumerate((.5, .96, 1.66, 5.12), 1)
]

# Name, Freesound number, first and last second, peak, lowest frequency kept, overlap at the join, more
# filters, and below which frequency the two ends run in step. The ends of an engine loop do: they were
# chosen a whole number of its turns apart. Its fan and belts above that, and wheels on a road, are noise.
LOOPS = [
    ('drive_idle.wav', 779211, 33.42, 41.3556, -12, 28, .1, IMPALA, 300),
    ('drive_road.wav', 327712, 14.5, 20.5, -7, 55, .3, '', 0),
    ('drive_gravel.wav', 637162, 10.45, 15, -4, 45, .25, '', 0),
]

# The horn's attack, the loop that follows it without a missing sample, and the release. One gain for all.
# The long blast begins under a voice, so the attack is that of a short one near the end. It goes over into the
# long one HORN_LEAD seconds before the loop begins, where both tones of the horn swing alike in both.
# The click of the horn's contact, just before the tone, is left out: the tone must come with the press.
# It is a film sound of 1951, and it clicks four times a second, most likely from dust. mend() takes that out. The tones
# of the horn end at 2.7 kHz, and above HORN_TOP there is only the hiss of the film.
HORN = 438608
HORN_PEAK = -3.4
HORN_ATTACK = (33.895, 34.07395)
HORN_LEAD, HORN_OVER = .12, .08
HORN_LOOP = (17.75, 22.68159, .1)     # first and last second, and overlap. The loop begins after the overlap
HORN_END = (36.24, 36.66)
HORN_TOP = 4000


def original(folder, number):
    return next(folder.glob(f'{number}__*'))


def faded(pcm, seconds):
    """Fade the end out here rather than in save(): a short Ogg loses its last 3 ms, which would cut the
    end of save()'s fade off. The silence after this fade is what gets lost."""
    n = round(seconds * RATE)
    for i in range(n):
        pcm[-i - 1] *= i / n
    pcm.extend([0.0] * round(.008 * RATE))
    return pcm


def joined(pcm, overlap, in_step):
    """Close a loop so that its level does not dip where the two ends cross.

    Noise is joined at equal power. The tones below in_step are alike at both ends, so they get a
    straight fade. save() then gets the first bit of the loop once more at the end: its own join falls
    on two identical pieces and changes nothing.
    """
    n = round(overlap * RATE)
    follow = 1 - math.exp(-2 * math.pi * in_step / RATE)
    level, tones = 0.0, []
    for value in pcm:
        level += follow * (value - level)
        tones.append(level)
    loop = pcm[n:-n]
    for i in range(n):
        t, a = i / n, i / n * math.pi / 2
        loop.append(tones[i - n] * (1 - t) + tones[i] * t
                    + (pcm[i - n] - tones[i - n]) * math.cos(a) + (pcm[i] - tones[i]) * math.sin(a))
    return loop + loop[:n]


def mend(x, limit=4.5, order=48):
    """Take the clicks out of a steady tone. Each sample can be told from the `order` before it, but for a little noise.
    Where one misses that by more than `limit` times the usual, something was on the film. Those few samples are drawn
    anew, as the 60 ms on both sides of them go on."""
    rows = lambda y, n: np.lib.stride_tricks.sliding_window_view(y, n)
    fit = lambda a, b: np.linalg.lstsq(a, b, rcond=None)[0]
    bad, size, around = [], RATE // 5, round(.06 * RATE)
    for at in range(order, len(x) - size, size):
        before, now = rows(x[at - order:at + size - 1], order), x[at:at + size]
        good = np.ones(size, bool)
        for _ in range(3):        # again without what it missed, or the clicks would spoil the fit
            miss = np.abs(now - before @ fit(before[good], now[good]))
            usual = np.median(miss) / .6745
            good = miss < 5 * usual
        bad.extend(at + np.flatnonzero(miss > limit * usual))
    for click in np.split(bad, np.flatnonzero(np.diff(bad) > 66) + 1) if bad else []:
        a, b = int(click[0]) - 18, int(click[-1]) + 13      # it begins a little before it is noticed
        if a < around or b > len(x) - around:
            continue
        y = x[a - around:b + around].copy()
        window = rows(y, order + 1)
        first = np.arange(len(window))
        apart = (first + order < around) | (first >= around + b - a)
        c = fit(window[apart][:, :-1], window[apart][:, -1])
        near = first[~apart]
        miss = np.zeros((len(near), len(y)))      # how far each sample near the gap is from what the ones before it tell
        for i, r in enumerate(near):
            miss[i, r:r + order], miss[i, r + order] = -c, 1
        gap = slice(around, around + b - a)
        y[gap] = 0
        x[a:b] = fit(miss[:, gap], -(miss @ y))
    return x


def horn(source, output):
    pcm = np.array(decoded(source, highpass_hz=60), dtype=float)
    for a, b in (HORN_LOOP[:2], (HORN_ATTACK[0], HORN_END[1])):
        a, b = round((a - .3) * RATE), round((b + .3) * RATE)
        pcm[a:b] = mend(pcm[a:b])
    wave = np.fft.rfft(pcm)
    soft = 1 / np.sqrt(1 + (np.fft.rfftfreq(len(pcm), 1 / RATE) / HORN_TOP) ** 8)
    pcm = array.array('f', np.fft.irfft(wave * soft, len(pcm)))
    first, last, overlap = HORN_LOOP
    begin = round(first * RATE) + round(overlap * RATE)
    attack = pcm[round(HORN_ATTACK[0] * RATE):round(HORN_ATTACK[1] * RATE)]
    lead = pcm[begin - round(HORN_LEAD * RATE):begin]
    n = round(HORN_OVER * RATE)
    for i in range(n):
        attack[i - n] += (lead[i] - attack[i - n]) * i / n
    pieces = (
        ('car_horn_start.wav', attack + lead[n:], dict(fade_out=0)),
        ('car_horn_hold.wav', pcm[round(first * RATE):round(last * RATE)], dict(crossfade=overlap)),
        ('car_horn_end.ogg', faded(pcm[round(HORN_END[0] * RATE):round(HORN_END[1] * RATE)], .15), dict(fade_out=0)))
    loudest = max(max(map(abs, piece)) for _, piece, _ in pieces)
    for name, piece, extra in pieces:
        save(output / name, piece, HORN_PEAK + 20 * math.log10(max(map(abs, piece)) / loudest), **extra)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('sources', type=Path, help='folder with the original Freesound files')
    parser.add_argument('--output', type=Path, default=SOUNDS)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    for name, number, start, end, peak, low, more in CUTS:
        pcm = decoded(original(args.sources, number), start, end - start, highpass_hz=low, more_filters=more.get('eq', ''))
        save(args.output / name, faded(pcm, more['out']), peak, fade_out=0, squeeze=more.get('squeeze', 0), quality=more.get('quality', 5))
    for name, number, start, end, peak, low, overlap, eq, in_step in LOOPS:
        pcm = decoded(original(args.sources, number), start, end - start, highpass_hz=low, more_filters=eq)
        save(args.output / name, joined(pcm, overlap, in_step), peak, crossfade=overlap)
    horn(original(args.sources, HORN), args.output)


if __name__ == '__main__':
    main()
