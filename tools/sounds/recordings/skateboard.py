"""Cut the skateboard recordings from Freesound's original files.

    python tools/sounds/recordings/skateboard.py <source folder>

Each input keeps the name it was downloaded with: it starts with its Freesound
number. The links and licences are in godot/sounds/CREDITS.md. Players do not
need these sources or FFmpeg.
"""
import argparse
import math
from pathlib import Path

if __package__:
    from .prepare import RATE, SOUNDS, decoded, save
else:
    from prepare import RATE, SOUNDS, decoded, save


# One microphone of each pair. The two hear a scuff a few samples apart, so
# adding them would hollow out just the tones that tell a shoe from a wheel.
LEFT = 'pan=mono|c0=c0'

# The wheels roll under every stroke. They are loudest below 1 kHz and the shoe
# is clearest above it. A long stroke swells in, because it starts in the rolling.
STROKE = f'{LEFT},highpass=f=900,afade=t=in:d=0.03'

# Name, source ID, in/out in seconds, sample peak, squeeze, tail in seconds, high-pass, more filters.
# Every cut starts 4.5 ms before its attack, so save()'s short fade-in is over by then.
CUES = [
    # The only two strokes that stand clear of the wheels. The next tap, at 11.8 s, is a step.
    ('skateboard_push_1', 540777, 3.440, 3.800, -12, 0, .10, 900, STROKE),
    ('skateboard_push_2', 540777, 4.700, 5.080, -11, 0, .12, 900, STROKE),
    # Single hits of one axle, so the code can time the second axle by the speed.
    ('skateboard_joint_1', 737439, 3.4285, 3.490, -6, 0, .035, 140, LEFT),
    ('skateboard_joint_2', 737439, 5.3376, 5.405, -10, 0, .035, 140, LEFT),
    ('skateboard_joint_3', 737439, 22.162, 22.225, -9, 0, .035, 140, LEFT),
    ('skateboard_joint_4', 737439, 33.804, 33.870, -11, 0, .035, 140, LEFT),
    # Soft to hard. Each has the knock of the first axle and then of the second.
    ('skateboard_land_1', 478164, 8.3213, 8.500, -5, 0, .08, 50, LEFT),
    ('skateboard_land_2', 478164, 3.0235, 3.185, -3.5, 0, .06, 50, LEFT),
    ('skateboard_land_3', 478164, 2.516, 2.715, -1.8, 3, .06, 50, LEFT),
    # The tail comes down on the slab. The kick in 540777 is clipped.
    ('skateboard_tail', 655372, 3.3014, 3.520, -7, 0, .10, 60, LEFT),
    ('skateboard_lift', 540777, 13.5148, 13.990, -10, 0, .06, 130, LEFT),
    # Whole drags with their own start and end. None lasts long enough for a loop.
    ('skateboard_scrape_1', 655372, 3.680, 4.960, -10, 0, .10, 80, LEFT),
    ('skateboard_scrape_2', 655372, 11.3375, 12.170, -9, 0, .10, 80, LEFT),
    ('skateboard_scrape_3', 655372, 15.198, 15.810, -11, 0, .08, 80, LEFT),
]

# Asphalt between two pushes, with the board rolling free. The long overlap hides
# that the street changes a little from one end of the cut to the other.
# Name, source ID, in/out, sample peak, overlap, high-pass.
ROLL = ('skateboard_roll_street', 478165, 67.65, 72.70, -15, .8, 80)


def seamless(pcm, overlap):
    # Rolling is noise. An equal-power join keeps it from dipping there, as
    # save()'s straight fade would.
    n = round(overlap * RATE)
    ring = pcm[n:]
    for i in range(n):
        angle = math.pi * .5 * i / n
        ring[i - n] = math.cos(angle) * ring[i - n] + math.sin(angle) * pcm[i]
    return ring


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('sources', type=Path)
    parser.add_argument('--output', type=Path, default=SOUNDS)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)

    def source(number):
        return next(args.sources.glob(f'{number}__*'))

    for name, number, start, end, peak, squeeze, tail, highpass, filters in CUES:
        pcm = decoded(source(number), start, end - start, highpass_hz=highpass, more_filters=filters)
        save(args.output / f'{name}.ogg', pcm, peak, fade_out=tail, squeeze=squeeze)

    name, number, start, end, peak, overlap, highpass = ROLL
    ring = seamless(decoded(source(number), start, end - start, highpass_hz=highpass, more_filters=LEFT), overlap)
    # The ring already closes. save() then fades between two equal bits and changes nothing.
    again = ring[:64]
    save(args.output / f'{name}.wav', ring + again, peak, crossfade=len(again) / RATE)


if __name__ == '__main__':
    main()
