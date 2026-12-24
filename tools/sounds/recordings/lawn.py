"""Cut a skateboard that rolls into a lawn and stops, from Freesound's previews.

    python tools/sounds/recordings/lawn.py <source folder>

Each input keeps the name it was downloaded with: it starts with its Freesound
number. The links and licences are in godot/sounds/CREDITS.md. Players do not
need these sources or FFmpeg.

There is no recording of small wheels in grass yet. These are two others, one
over the other: hands that run through grass, and a lawn mower that is rolled
along. No motor can be heard in it.
"""
import argparse
import array
from pathlib import Path

if __package__:
    from .prepare import RATE, SOUNDS, decoded, save
else:
    from prepare import RATE, SOUNDS, decoded, save


# 594510, the blades. Under 300 Hz it holds only a steady rumble. The right microphone heard them better.
NEAR = 'pan=mono|c0=c1,highpass=f=300'
# 863147, the ground. The mower's housing knocks at 440 to 510 Hz with each turn of a wheel. This leaves the soft
# bumps under it. The loudest knocks, from 5.4 s on, are not used at all.
GROUND = 'pan=mono|c0=c0,lowpass=f=300,lowpass=f=300'

BLADES, MOWER = 594510, 863147

# Name: length in seconds, sample peak, and the pieces: source, in/out, where it begins in the take, decibels,
# semitones, filters, fade-in, fade-out.
# The two axles are .44 m apart. So the second bump comes .22 s after the first at 2 m/s, .13 at 3.5 and .1 at 4.5.
TAKES = {
    'skateboard_grass_1': (.70, -13.5, [
        (BLADES, 4.105, 4.605, 0, 19, -3, NEAR, .03, .05),
        (MOWER, 1.915, 2.090, 0, -1, 0, GROUND, .004, .08),
        (MOWER, 4.175, 4.440, .22, -2, 0, GROUND, .01, .10),
        (MOWER, 5.015, 5.260, .43, -4, 0, GROUND, .01, .10),
    ]),
    # The mower's own two bumps lie .13 s apart here. Nothing is moved.
    'skateboard_grass_2': (1.00, -15.5, [
        (BLADES, 4.612, 5.640, 0, 17, 0, NEAR, .02, .05),
        (MOWER, 2.445, 3.080, 0, 0, 0, GROUND, .004, .15),
        (MOWER, 5.545, 5.750, .66, -4, 0, GROUND, .01, .10),
    ]),
    'skateboard_grass_3': (1.26, -13.5, [
        (BLADES, 2.985, 4.085, 0, 19, -2, NEAR, .03, .05),
        (MOWER, 2.236, 2.400, 0, 0, 0, GROUND, .004, .08),
        (MOWER, 3.390, 3.640, .10, -6, 0, GROUND, .004, .10),
        (MOWER, 4.560, 5.210, .33, -1, 0, GROUND, .03, .15),
    ]),
}


def slowing(pcm, dull, start, length):
    # A hand kept its speed. A board loses it evenly: so the blades get softer, and duller too, as they do where the hand
    # does slow down.
    for i in range(len(pcm)):
        speed = max(0.0, 1 - (start + i / RATE) / length)
        pcm[i] = (pcm[i] * speed + dull[i] * (1 - speed)) * speed ** .7
    return pcm


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('sources', type=Path)
    parser.add_argument('--output', type=Path, default=SOUNDS)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)

    for name, (length, peak, pieces) in TAKES.items():
        take = array.array('f', bytes(4 * round(length * RATE)))
        for number, start, end, at, level, semitones, filters, fade_in, fade_out in pieces:
            source = next(args.sources.glob(f'{number}__*'))
            low = 300 if number == BLADES else 55
            lasts = (end - start) / 2 ** (semitones / 12)   # a piece that is played lower takes longer
            pcm = decoded(source, start, lasts, semitones, low, filters)
            if number == BLADES:
                dull = decoded(source, start, lasts, semitones, low, filters + ',lowpass=f=1500:p=1')
                pcm = slowing(pcm, dull, at, length)
            gain = 10 ** (level / 20)
            first = round(at * RATE)
            count = min(len(pcm), len(take) - first)
            for i in range(count):
                take[first + i] += pcm[i] * gain * min(1, i / (fade_in * RATE), (count - i) / (fade_out * RATE))
        save(args.output / f'{name}.ogg', take, peak, fade_out=.12, quality=9)


if __name__ == '__main__':
    main()
