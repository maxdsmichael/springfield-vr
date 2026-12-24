"""Cut the skateboard recordings from Freesound's original files.

    python tools/sounds/recordings/skateboard.py <source folder>

Each input keeps the name it was downloaded with: it starts with its Freesound
number. The links and licences are in godot/sounds/CREDITS.md. Players do not
need these sources or FFmpeg.
"""
import argparse
import array
import math
from itertools import zip_longest
from pathlib import Path

if __package__:
    from .prepare import RATE, SOUNDS, decoded, save
else:
    from prepare import RATE, SOUNDS, decoded, save


# One microphone of each pair. The two hear a scuff a few samples apart, so
# adding them would hollow out just the tones that tell a shoe from a wheel.
LEFT = 'pan=mono|c0=c0'

# A push: the shoe comes down, scrapes back while the board runs on, and the weight comes back onto the board. A shoe
# on its own is a short "tsh" without a body, so these are whole pushes with the wheels under them. In 540777 the
# microphone is at the board, 478165 is a rider in a street. The filters hold the hum of the wheels down, between 300
# Hz and 1 kHz, and lift the shoe above it and the weight below it. Their gain makes the loudest twentieth of a second
# of all four equally loud, about 6 dB over the wheels at 2 m/s.
PUSH_NEAR = LEFT + ',equalizer=f=500:t=o:w=2:g=-6,treble=g=14:f=1500,bass=g=5:f=150,afade=t=in:d=0.05'
PUSH_FAR = LEFT + ',equalizer=f=700:t=o:w=2.2:g=-14,treble=g=5:f=2000,bass=g=6:f=150,afade=t=in:d=0.05'

# Name, source ID, in/out in seconds, sample peak, squeeze, tail in seconds, high-pass, more filters.
# All the others start 4.5 ms before their attack, so save()'s short fade-in is over by then.
CUES = [
    ('skateboard_push_1', 540777, 3.41, 3.98, -11.2, 2, .20, 45, PUSH_NEAR),
    ('skateboard_push_2', 540777, 4.69, 5.16, -9.2, 2, .15, 45, PUSH_NEAR),
    ('skateboard_push_3', 478165, 22.34, 22.95, -7.5, 2, .20, 45, PUSH_FAR),
    ('skateboard_push_4', 478165, 9.41, 10.00, -10.7, 2, .20, 45, PUSH_FAR),
    # Single hits of one axle, so the code can time the second axle by the speed. The long fade lets them sink
    # into the rolling that they were recorded with.
    ('skateboard_joint_1', 737439, 3.4285, 3.560, -6, 0, .115, 140, LEFT),
    ('skateboard_joint_2', 737439, 5.3376, 5.465, -10, 0, .11, 140, LEFT),
    ('skateboard_joint_3', 737439, 22.162, 22.285, -9, 0, .105, 140, LEFT),
    ('skateboard_joint_4', 737439, 33.804, 33.930, -11, 0, .105, 140, LEFT),
    # Soft to hard. Each has the knock of the first axle and then of the second. They end where a shoe scuffs.
    ('skateboard_land_1', 478164, 8.3213, 8.540, -5, 0, .15, 50, LEFT),
    ('skateboard_land_2', 478164, 3.0235, 3.192, -3.5, 0, .11, 50, LEFT),
    ('skateboard_land_3', 478164, 2.516, 2.750, -1.8, 0, .12, 50, LEFT),
    # The tail comes down on the slab. The kick in 540777 is clipped.
    ('skateboard_tail', 655372, 3.3014, 3.560, -7, 0, .15, 60, LEFT),
    # You hold the board and hit the ground with it: a tap to a hard slap. The wood is from the slab in 655372.
    ('skateboard_slap_1', 655372, 14.7230, 14.895, -9, 0, .11, 45, LEFT),
    ('skateboard_slap_2', 478164, 8.3500, 8.540, -6, 0, .15, 50, LEFT),
    ('skateboard_slap_3', 655372, 3.3490, 3.580, -4, 0, .16, 50, LEFT),
    ('skateboard_slap_4', 655372, 3.3490, 3.580, -1.5, 2, .15, 50, LEFT),
    # Four other knocks of the same strengths. Who slaps again and again hears the two rows in turn.
    ('skateboard_slap_b_1', 655372, 19.5270, 19.690, -11, 0, .11, 45, LEFT),
    ('skateboard_slap_b_2', 655372, 11.1452, 11.315, -6, 0, .11, 50, LEFT),
    ('skateboard_slap_b_3', 655372, 10.1395, 10.370, -4, 0, .16, 50, LEFT),
    ('skateboard_slap_b_4', 655372, 11.9940, 12.225, -1.5, 2, .15, 50, LEFT),
    ('skateboard_lift', 540777, 13.5148, 13.990, -10, 0, .06, 130, LEFT),
    # Whole drags with their own start and end. None lasts long enough for a loop.
    ('skateboard_scrape_1', 655372, 3.680, 4.960, -10, 0, .10, 80, LEFT),
    ('skateboard_scrape_2', 655372, 11.3375, 12.170, -9, 0, .10, 80, LEFT),
    ('skateboard_scrape_3', 655372, 15.198, 15.810, -11, 0, .08, 80, LEFT),
]

# 478164 stood close and hears all of the click, but little of the weight. 655372 has the weight of the wood on the
# concrete, and hardly anything above 6 kHz. So some knocks get the missing half from the other one, attack on attack.
# Source, first and last second, dB against the main cut's peak, filters.
WEIGHT = 'lowpass=f=260,lowpass=f=260'
CLICK = 'highpass=f=1100,highpass=f=1100'
ALSO = {
    'skateboard_land_1': [(655372, 14.7230, 14.895, -5, WEIGHT)],
    'skateboard_land_2': [(655372, 14.7230, 14.895, -5, WEIGHT)],
    'skateboard_land_3': [(655372, 14.7230, 14.895, -4, WEIGHT)],
    'skateboard_tail': [(478164, 8.3020, 8.540, -11, CLICK + ',afade=t=in:st=0.044:d=0.004')],   # without the first axle's
    'skateboard_slap_1': [(478164, 8.3500, 8.540, -16, CLICK)],
    'skateboard_slap_2': [(655372, 14.7230, 14.895, -4, WEIGHT)],
    'skateboard_slap_3': [(478164, 8.3500, 8.540, -7, CLICK)],
    'skateboard_slap_4': [(478164, 2.5435, 2.750, -3, CLICK), (655372, 14.7230, 14.895, -3, WEIGHT)],
    'skateboard_slap_b_1': [(478164, 2.5435, 2.750, -16, CLICK)],
    'skateboard_slap_b_2': [(478164, 2.5435, 2.750, -11, CLICK), (655372, 14.7230, 14.895, -6, WEIGHT)],
    'skateboard_slap_b_3': [(478164, 2.5435, 2.750, -7, CLICK), (655372, 14.7230, 14.895, -6, WEIGHT)],
    'skateboard_slap_b_4': [(478164, 7.8735, 7.990, -3, CLICK), (655372, 14.7230, 14.895, -3, WEIGHT)],
}

# Asphalt between two pushes, with the board rolling free. The long overlap hides
# that the street changes a little from one end of the cut to the other.
# On the planks of a wooden bridge, with nobody on it. It gets .9 dB softer each
# second as it slows down, and that is taken out again.
# There is no recording of a board on carpet yet. So that is a suitcase on small wheels, pulled over a carpet. The right
# microphone has the least of the case's own hum, and the high-pass takes its shaking. The case also ticks, and hard. A
# pile would swallow that, and so does the low-pass: without it the ticks stand further out of the roll than those of
# the street and the wood do.
# Name, source ID, in/out, sample peak, overlap, high-pass, more filters.
ROLLS = [
    ('skateboard_roll_street', 478165, 67.65, 72.70, -15, .8, 80, LEFT),
    ('skateboard_roll_wood', 243762, 47.00, 53.00, -12, .8, 80, "pan=mono|c0=c1,volume='pow(10,.045*t)':eval=frame"),
    ('skateboard_roll_carpet', 275173, 45.30, 51.10, -23.2, .8, 170, 'pan=mono|c0=c1,highpass=f=170,lowpass=f=1800'),
]
# The suitcase thumps 4 to 5 times a second, by guess from one wheel with a flat spot. So a second passage of the same
# roll, as long and as loud, lies over the first. Its thumps fall between the others, as those of a board's eight
# wheels would, and the level is steadier. Both are stretches without a knock. Where the second one starts:
ROLLS_ALSO = {'skateboard_roll_carpet': [53.05]}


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
        top = max(map(abs, pcm))
        for number, start, end, level, band in ALSO.get(name, []):
            layer = decoded(source(number), start, end - start, highpass_hz=45, more_filters=f'{LEFT},{band}')
            gain = top * 10 ** (level / 20) / max(map(abs, layer))
            n = round(.08 * RATE)
            for i in range(min(len(pcm), len(layer))):
                pcm[i] += layer[i] * gain * min(1, (len(layer) - i) / n, i / 100)
        save(args.output / f'{name}.ogg', pcm, peak, fade_out=tail, squeeze=squeeze, quality=9)

    for name, number, start, end, peak, overlap, highpass, filters in ROLLS:
        passages = [decoded(source(number), at, end - start, highpass_hz=highpass, more_filters=filters)
                    for at in [start] + ROLLS_ALSO.get(name, [])]
        # A cut out of an Ogg can come out some samples short.
        ring = seamless(array.array('f', map(sum, zip_longest(*passages, fillvalue=0))), overlap)
        # The ring already closes. save() then fades between two equal bits and changes nothing.
        again = ring[:64]
        save(args.output / f'{name}.wav', ring + again, peak, crossfade=len(again) / RATE)


if __name__ == '__main__':
    main()
