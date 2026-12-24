"""Cut the car's sounds from the original Freesound files: starter, road, doors, controls and horn.
The engine on the way has its own script, engine.py.

    python tools/sounds/recordings/car.py <source folder>

Each source keeps the name Freesound gives it, which begins with its number. The game ships the edits.
Players and builders need no source downloads. See godot/sounds/CREDITS.md for each recording and licence.
"""
import argparse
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

# Name, Freesound number, first and last second, peak in dBFS, lowest frequency kept, then what else it needs:
#   out     fade-out in seconds
#   squeeze decibels that save()'s limiter takes off the loudest moments
#   eq      more ffmpeg filters
CUTS = [
    # The starter, the catch and the settling. Two bangs in the exhaust stand far above the rest.
    ('drive_start.ogg', 779211, .936, 5.2, -2.5, 28, dict(eq=IMPALA, out=.8, squeeze=15)),
    ('drive_stop.ogg', 779211, 150.8, 152.42, -12, 28, dict(eq=IMPALA, out=.3)),
    # The wheels over a hole in the road, soft and hard, from the car that drive_road comes from. The road
    # under them is only 5 to 10 dB quieter. These two are the only hits that stand out over drive_road.
    ('drive_bump_1.ogg', 327712, 9.488, 9.66, -6, 45, dict(out=.07)),
    ('drive_bump_2.ogg', 327717, 56.785, 57.06, -3, 45, dict(out=.08)),
    # Locked wheels until the car stands. The high-pass takes away the engine behind them.
    ('drive_skid.ogg', 244782, 13.862, 16.78, -11, 420, dict(eq='highpass=f=420', out=.3)),
    ('car_wiper_out.ogg', 636504, 1.165, 1.93, -14, 110, dict(eq='highpass=f=110', out=.15)),
    ('car_wiper_back.ogg', 636504, 1.955, 2.86, -14, 110, dict(eq='highpass=f=110', out=.15)),
    ('car_indicator_on.ogg', 635999, 3.096, 3.18, -14, 420, dict(eq='highpass=f=420', out=.03)),
    ('car_indicator_off.ogg', 635999, 3.386, 3.55, -13, 420, dict(eq='highpass=f=420', out=.05)),
    ('car_key_in.ogg', 635992, .102, .31, -14, 140, dict(out=.05)),
    ('car_key_turn.ogg', 635993, .07, .27, -13, 140, dict(out=.05)),
    ('car_parking_brake_on.ogg', 636001, .297, 1.25, -10, 90, dict(out=.12)),
    ('car_parking_brake_off.ogg', 636001, 1.936, 2.55, -8, 70, dict(out=.15)),
    # Between two turns of the engine's hum, which the high-pass takes away.
    ('car_gear_1.ogg', 529222, 21.042, 21.2, -13, 130, dict(eq='highpass=f=130', out=.04)),
    ('car_gear_2.ogg', 529222, 10.236, 10.42, -12, 130, dict(eq='highpass=f=130', out=.05)),
    ('car_gear_3.ogg', 529222, 1.0235, 1.175, -12, 130, dict(eq='highpass=f=130', out=.03)),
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
HORN = 436587
HORN_PEAK = -5
HORN_LOOP = (.37662, 3.487, .06)   # first and last second, and overlap. The loop begins after the overlap
HORN_END = 6.24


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


def horn(source, output):
    pcm = decoded(source, highpass_hz=60)
    first, last, overlap = HORN_LOOP
    begin = round(first * RATE) + round(overlap * RATE)
    loudest = max(map(abs, pcm))
    for name, piece, extra in (
            ('car_horn_start.wav', pcm[:begin], dict(fade_out=0)),
            ('car_horn_hold.wav', pcm[round(first * RATE):round(last * RATE)], dict(crossfade=overlap)),
            ('car_horn_end.ogg', faded(pcm[round(HORN_END * RATE):round(6.75 * RATE)], .1), dict(fade_out=0))):
        save(output / name, piece, HORN_PEAK + 20 * math.log10(max(map(abs, piece)) / loudest), **extra)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('sources', type=Path, help='folder with the original Freesound files')
    parser.add_argument('--output', type=Path, default=SOUNDS)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    for name, number, start, end, peak, low, more in CUTS:
        pcm = decoded(original(args.sources, number), start, end - start, highpass_hz=low, more_filters=more.get('eq', ''))
        save(args.output / name, faded(pcm, more['out']), peak, fade_out=0, squeeze=more.get('squeeze', 0))
    for name, number, start, end, peak, low, overlap, eq, in_step in LOOPS:
        pcm = decoded(original(args.sources, number), start, end - start, highpass_hz=low, more_filters=eq)
        save(args.output / name, joined(pcm, overlap, in_step), peak, crossfade=overlap)
    horn(original(args.sources, HORN), args.output)


if __name__ == '__main__':
    main()
