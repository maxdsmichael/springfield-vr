"""Edit YannSauvin's CC0 hot air balloon burner (Freesound HQ 778358.mp3)."""
import argparse
import math
from pathlib import Path

if __package__:
    from .prepare import RATE, SOUNDS, decoded, save
else:
    from prepare import RATE, SOUNDS, decoded, save


def render(source, output):
    # Keep the catch at the front. A lower take gives it weight, while the
    # faster layer keeps the rushing air audible on the headset speakers.
    roar = decoded(source, 12.744, 5.6, -5, 58, 'equalizer=f=250:t=q:w=1:g=3,treble=g=-3:f=5800')
    deep = decoded(source, 12.747, 5.6, -11, 52, 'lowpass=f=780')
    air = decoded(source, 26.602, 5.6, 0, 260, 'lowpass=f=6900')
    for i in range(len(roar)):
        roar[i] += 0.92 * deep[i] + 1.32 * air[i]

    # The player wraps to 0.8 s, past the initial rush. Blend back into the
    # samples just before that point so the join has no dip or repeated attack.
    loop, join = round(0.8 * RATE), round(0.36 * RATE)
    for i in range(join):
        angle = math.pi * 0.5 * i / (join - 1)
        roar[i - join] = math.cos(angle) * roar[i - join] + math.sin(angle) * roar[loop + i - join]
    save(output / 'scorchbug_roar.ogg', roar, -4.5, fade_out=0, squeeze=3)

    tail = decoded(source, 10.06, 0.43, -5, 60, 'treble=g=-3:f=5500')
    save(output / 'scorchbug_tail.ogg', tail, -6, fade_out=0.14, squeeze=2)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('--output', type=Path, default=SOUNDS)
    args = parser.parse_args()
    render(args.source, args.output)
