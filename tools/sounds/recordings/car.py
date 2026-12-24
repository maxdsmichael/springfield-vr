"""Cut the car's sounds from the original Freesound files: starter, road, doors, controls and horns.
The engine on the way has its own script, engine.py.

    python tools/sounds/recordings/car.py <source folder>

Each source keeps the name Freesound gives it, which begins with its number. The game ships the edits.
Players and builders need no source downloads. See godot/sounds/CREDITS.md for each recording and licence.
"""
import argparse
import array
import math
from pathlib import Path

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
# fades in. The rubber squeaks and rasps: a fifth of its power lies between 1.5 and 6 kHz. That is dry glass. For wet
# glass there are two later strokes of the same blades without their treble, and with a softer turn. Of three pairs these
# were chosen by ear, over two that were recorded on wet glass.
WIPER = 'pan=mono|c0=c0,highpass=f=110,acompressor=threshold=0.012:ratio=1.8:attack=10:release=150,afade=t=in:d=0.1'
WIPER_WET = ('pan=mono|c0=c0,highpass=f=160,lowpass=f=1200,lowpass=f=1200,'
             'acompressor=threshold=0.006:ratio=2.5:attack=5:release=120,afade=t=in:d=0.1')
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
    ('car_wiper_wet_out.ogg', 349188, 19.455 - WIPE, 19.79, -21, 160, dict(eq=WIPER_WET, out=.2, squeeze=4, quality=9)),
    ('car_wiper_wet_back.ogg', 349188, 20.355 - WIPE, 20.69, -22, 160, dict(eq=WIPER_WET, out=.2, squeeze=4, quality=9)),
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

# A horn for each car: its attack, the loop that follows without a missing sample, and the release. One gain for all three.
# Freesound number, semitones (it is played that much slower, for an American car of the 1970s has a lower horn), lowest
# frequency kept, then seconds of the SLOWED recording: where the horn begins, the loop's first and last second and its
# overlap, first and last second of the end, the fade of the end, and the peak of the loudest of the three files.
# Attack and loop are one piece of one press, so nothing has to be joined between them. The loop's period is a whole
# number of turns of both tones. The end begins where both tones stand as at the start of the loop.
HORNS = {
    # Second press, 1.875 to 3.63 s of the recording, and its end from 3.817 s. Speed .778: tones of 407 and 498 Hz become
    # 316 and 387. 421 and 515 turns. It rings on for .4 s where it was recorded, so its end is faded sooner than it dies.
    'sedan': (125520, -4.35, 60, 2.4110, (3.23558, 4.66630, .1), (4.90676, 5.24), .24, -5.8),
    # First press of a pickup, 6.50 to 8.48 s, and the end at 10.479 s. Speed .760: 423 and 503 Hz become 321 and 382. 354
    # and 421 turns. The high-pass takes most of the engine, which lies under 250 Hz. The recording has short pauses at 8.8
    # and 9.1 s, so the loop must lie before them.
    'wagon': (450820, -4.75, 200, 8.5525, (9.96007, 11.16125, .1), (13.78685, 14.03), .12, -3.7),
}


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


def horn(source, output, car, semitones, low, onset, loop, end, fade, peak):
    pcm = decoded(source, transpose=semitones, highpass_hz=low)
    at = lambda second: round(second * RATE)
    first, last, overlap = loop
    n, hold = at(overlap), pcm[at(first):at(last)]
    # The loop is closed here. Then its first sample comes once more at the end, for Sounds.looping() ends a loop one sample
    # before the file does. Without it each round leaves out a sample, and that ticks. save()'s own join falls on two
    # identical pieces and changes nothing, as in joined().
    closed = hold[n:-n] + array.array('f', (hold[i - n] * (1 - i / n) + hold[i] * i / n for i in range(n)))
    closed += closed[:1]
    pieces = (
        (f'car_horn_{car}_start.wav', pcm[at(onset):at(first) + n], dict(fade_out=0)),
        (f'car_horn_{car}_hold.wav', closed[-n:] + closed, dict(crossfade=overlap)),
        (f'car_horn_{car}_end.ogg', faded(pcm[at(end[0]):at(end[1])], fade), dict(fade_out=0, quality=9)))
    # save() sets the peak of what it writes. The loop there begins with a piece of its end, which does not count.
    tops = [max(map(abs, piece)) for piece in (pieces[0][1], closed, pieces[2][1])]
    for (name, piece, extra), top in zip(pieces, tops):
        save(output / name, piece, peak + 20 * math.log10(top / max(tops)), **extra)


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
    for car, (number, *cut) in HORNS.items():
        horn(original(args.sources, number), args.output, car, *cut)


if __name__ == '__main__':
    main()
