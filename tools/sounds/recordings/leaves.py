"""Cut the dry leaf sounds from local Freesound high-quality Ogg previews.

    python tools/sounds/recordings/leaves.py <source folder>

Name the two inputs 771130.ogg and 528853.ogg. The links and credits are
in godot/sounds/CREDITS.md. Players need only the finished cues.
"""
import argparse
from pathlib import Path

if __package__:
    from .weather import SOUNDS, render
else:
    from weather import SOUNDS, render


# Freesound ID, in and out in seconds, gain in dB, attack and tail in seconds.
# Alternate broad swishes with the little crackles of individual leaves.
CUTS = [
    (771130, 8.475, 9.060, 0.5, .045, .14),
    (528853, 17.16, 17.92, 6.8, .030, .10),
    (771130, 10.19, 10.92, 1.8, .040, .18),
    (528853, 24.04, 24.62, 13.0, .045, .14),
    (771130, 9.18, 9.82, 0.5, .045, .16),
    (528853, 31.08, 31.87, 3.2, .045, .09),
]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('sources', type=Path)
    parser.add_argument('--output', type=Path, default=SOUNDS)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    for number, (source, start, end, gain, attack, tail) in enumerate(CUTS, 1):
        filters = f'highpass=f=220,treble=g=-2:f=6300,afade=t=in:d={attack}'
        cut = (f'leaf_rustle_{number}', source, start, end, 1, gain, tail, filters)
        render(args.sources, args.output, cut, False)


if __name__ == '__main__':
    main()
