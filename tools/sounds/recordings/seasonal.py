"""Edit the Freesound HQ previews listed in the sound credits, named by ID.

Use --snow-play with the MP3 previews for snowball and branch sounds.
"""
import argparse
from pathlib import Path

if __package__:
    from .weather import SOUNDS, render
else:
    from weather import SOUNDS, render


# Name, source ID, start, end, channels, gain, tail or loop overlap, EQ.
# Keep the pull and first few misfires separate so they never repeat under load.
START = ('snow_start', 381453, 5.36, 6.87, 1, 3, .35, 'highpass=f=74')
SNOW = [
    ('snow_glass', 238895, 0, .74, 1, -4, .14, 'highpass=f=54'),
    ('snow_wall', 65926, 2.058, 2.626, 1, 0, .12, 'highpass=f=52'),
    ('snow_pack', 378049, .352, 1.122, 1, 14, .12, 'highpass=f=85'),
    ('snow_scoop', 378049, 2.735, 3.285, 1, 13, .08, 'highpass=f=85'),
    ('snow_shed', 116136, 25.41, 27.13, 1, 12, .31, 'highpass=f=80'),
]
LOOPS = [
    ('snow_engine', 381453, 11.7, 22.55, 1, -8, .45, 'highpass=f=54,treble=g=-2:f=3400'),
    ('leaf_burn', 720878, 2.15, 16.8, 1, 20, .72, 'highpass=f=230,treble=g=-3:f=6200'),
]


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('sources', type=Path)
    parser.add_argument('--snow-play', action='store_true')
    parser.add_argument('--output', type=Path, default=SOUNDS)
    args = parser.parse_args()
    if args.snow_play:
        for cut in SNOW:
            render(args.sources, args.output, cut, False, extension='mp3')
    else:
        render(args.sources, args.output, START, False)
        for cut in LOOPS:
            render(args.sources, args.output, cut, True)
