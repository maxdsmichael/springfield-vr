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
# fades in. The rubber squeaks and rasps: a fifth of its power lies between 1.5 and 6 kHz. That is dry glass.
WIPER = 'pan=mono|c0=c0,highpass=f=110,acompressor=threshold=0.012:ratio=1.8:attack=10:release=150,afade=t=in:d=0.1'
WIPE = .66
# Wet glass: a small car in the rain, from inside. There the blade hisses. From 1.5 kHz up a stroke stands 9 to 17 dB over
# the moment in which the blade stands still. Below that one hears only the car and the motor. So the high-pass takes the
# rumble, and the two notches the motor, which sings up and down between 650 and 770 Hz. The left microphone hears the
# rubber 1 to 2 dB better than the right one. The compressor and save()'s limiter only hold the thump down.
# The game starts a stroke each .6 s and plays it 1.1 times as fast: the next one begins just as this one thumps. So one
# fades out while the other fades in, over the same TURN seconds and at equal power, and the noise behind the rubber
# neither swells nor drops there.
TURN = .2
WIPER_WET = ('pan=mono|c0=c0,highpass=f=180,bandreject=f=685:width_type=h:w=140,bandreject=f=750:width_type=h:w=140,'
             'acompressor=threshold=0.003:ratio=1.8:attack=5:release=80,'
             f'afade=t=in:d={TURN:.2f}:curve=qsin,afade=t=out:st={WIPE:.2f}:d={TURN:.2f}:curve=qsin')
# The hiss swells by 8 dB for 30 ms in the middle of each strong stroke. Once in a stroke, for minutes, that is a second
# sound. Only the hiss is turned down there, by calmer().
SWELL = [(.288, .022, 6, 2000)]

# Name, Freesound number, first and last second, peak in dBFS, lowest frequency kept, then what else it needs:
#   out     fade-out in seconds
#   squeeze decibels that save()'s limiter takes off the loudest moments
#   eq      more ffmpeg filters
#   calm    moments to turn down, as calmer() takes them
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
    # On wet glass the blade hisses on one way and hardly on the other (8 dB less over 2 kHz). So both are strokes of the
    # strong way. These two are the cleanest of nine: no drop of rain in them stands out, and they are alike within 1.5
    # dB in each band.
    ('car_wiper_wet_out.ogg', 200975, 11.385 - WIPE, 11.385 + TURN, -18, 180, dict(eq=WIPER_WET, calm=SWELL, out=.005, squeeze=5, quality=9)),
    ('car_wiper_wet_back.ogg', 200975, 14.789 - WIPE, 14.789 + TURN, -18.5, 180, dict(eq=WIPER_WET, calm=SWELL, out=.005, squeeze=5, quality=9)),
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
# of the horn end at 2.7 kHz, just below HORN_TONES, and above HORN_TOP there is only the hiss of the film.
HORN = 438608
HORN_PEAK = -3.4
HORN_ATTACK = (33.895, 34.07395)
HORN_LEAD, HORN_OVER = .12, .08
HORN_LOOP = (17.75, 22.68159, .1)     # first and last second, and overlap. The loop begins after the overlap
HORN_END = (36.24, 36.66)
HORN_TONES, HORN_TOP = 2900, 4000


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


def below(x, top, steep=8):
    """What lies below `top`, in step with x."""
    return np.fft.irfft(np.fft.rfft(x) / np.sqrt(1 + (np.fft.rfftfreq(len(x), 1 / RATE) / top) ** steep), len(x))


def calmer(pcm, moments):
    """Turn a recording down for a moment: second in the file, half width, decibels, and above which frequency (0 is all)."""
    x = np.array(pcm, dtype=float)
    for second, wide, less, above in moments:
        part = x - below(x, above) if above else x
        x = x - part * (1 - 10 ** (-less / 20)) * np.exp(-((np.arange(len(x)) / RATE - second) / wide) ** 2)
    return array.array('f', x)


def mend(x, tones, limit=4.5, order=48):
    """Take the clicks out of a steady tone. Each sample can be told from the `order` before it, but for a little noise.
    Where one misses that by more than `limit` times the usual, something was on the film. There all that lies above the
    `tones` is faded out for a thousandth of a second or two. The tones stay as they are: samples drawn anew from their
    neighbours come out a little wrong, and each such place knocks."""
    spots, size = np.zeros(len(x)), RATE // 5
    for at in range(order, len(x) - size, size):
        before = np.lib.stride_tricks.sliding_window_view(x[at - order:at + size - 1], order)
        now, good = x[at:at + size], np.ones(size, bool)
        for _ in range(3):        # again without what it missed, or the clicks would spoil the fit
            miss = np.abs(now - before @ np.linalg.lstsq(before[good], now[good], rcond=None)[0])
            usual = np.median(miss) / .6745
            good = miss < 5 * usual
        spots[at:at + size] = miss > limit * usual
    round_them = np.convolve(spots, np.ones(61), 'same') > .5
    gone = np.convolve(round_them, np.ones(21) / 21, 'same')
    return x - (x - below(x, tones, 12)) * gone


def horn(source, output):
    pcm = np.array(decoded(source, highpass_hz=60), dtype=float)
    for a, b in (HORN_LOOP[:2], (HORN_ATTACK[0], HORN_END[1])):
        a, b = round((a - .3) * RATE), round((b + .3) * RATE)
        pcm[a:b] = mend(pcm[a:b], HORN_TONES)
    pcm = array.array('f', below(pcm, HORN_TOP))
    first, last, overlap = HORN_LOOP
    begin = round(first * RATE) + round(overlap * RATE)
    attack = pcm[round(HORN_ATTACK[0] * RATE):round(HORN_ATTACK[1] * RATE)]
    lead = pcm[begin - round(HORN_LEAD * RATE):begin]
    n = round(HORN_OVER * RATE)
    for i in range(n):
        attack[i - n] += (lead[i] - attack[i - n]) * i / n
    # The loop is closed here. Then its first sample comes once more at the end, for Sounds.looping() ends a loop one sample
    # before the file does. Without it each round leaves out a sample, and that ticks. save()'s own join falls on two
    # identical pieces and changes nothing, as in joined().
    hold, seam = pcm[round(first * RATE):round(last * RATE)], round(overlap * RATE)
    hold = hold[seam:-seam] + array.array('f', (hold[i - seam] * (1 - i / seam) + hold[i] * i / seam for i in range(seam)))
    hold += hold[:1]
    pieces = (
        ('car_horn_start.wav', attack + lead[n:], dict(fade_out=0)),
        ('car_horn_hold.wav', hold[-seam:] + hold, dict(crossfade=overlap)),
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
        pcm = calmer(pcm, more.get('calm', []))
        save(args.output / name, faded(pcm, more['out']), peak, fade_out=0, squeeze=more.get('squeeze', 0), quality=more.get('quality', 5))
    for name, number, start, end, peak, low, overlap, eq, in_step in LOOPS:
        pcm = decoded(original(args.sources, number), start, end - start, highpass_hz=low, more_filters=eq)
        save(args.output / name, joined(pcm, overlap, in_step), peak, crossfade=overlap)
    horn(original(args.sources, HORN), args.output)


if __name__ == '__main__':
    main()
