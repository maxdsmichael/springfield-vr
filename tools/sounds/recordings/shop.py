"""Cut the shop recordings from Freesound's high-quality Ogg previews.

    python tools/sounds/recordings/shop.py <source folder>

Name each input <Freesound ID>.ogg. The links and licences are in
godot/sounds/CREDITS.md. Players do not need these sources or FFmpeg.
"""
import argparse
from pathlib import Path

if __package__:
    from .weather import SOUNDS, render
else:
    from weather import SOUNDS, render


# Name, source ID, in/out in seconds, channels, gain in dB, loop overlap, EQ.
# A motor holds one note. These ends join it a quarter wave apart, where an
# equal-power fade neither swells nor cancels.
LOOPS = [
    ('cooler_hum', 609830, 20, 51.814, 1, -5, 2, 'highpass=f=48,lowpass=f=6500'),
    ('vending_hum', 636034, 8, 26.996, 1, -6, 1, 'highpass=f=48'),
    ('slush_motor', 859821, 120, 148.538, 1, 9, 1, 'highpass=f=70'),
    ('slush_pour', 832250, 6.9, 11.3, 1, 31, .5, 'highpass=f=420:p=2,highpass=f=300'),
]

# Name, source ID, in/out, channels, gain, tail in seconds, EQ. A door cut that
# starts in the middle of its run fades in, so it does not begin with a click.
CUES = [
    ('shop_door_open_1', 195905, .47, 1.40, 1, -9, .34, 'highpass=f=75'),
    ('shop_door_open_2', 195905, 10.20, 11.13, 1, -9, .34, 'highpass=f=75'),
    ('shop_door_close_1', 195905, 7.88, 9.10, 1, -7, .3, 'highpass=f=75,afade=t=in:d=0.12'),
    ('shop_door_close_2', 195905, 17.45, 18.75, 1, -9, .3, 'highpass=f=75,afade=t=in:d=0.12'),
    ('shop_bell_1', 494565, .28, 1.85, 1, -8, .5, 'highpass=f=300'),
    ('shop_bell_2', 494565, 2.41, 3.95, 1, -2, .5, 'highpass=f=300'),
    ('shop_bell_3', 494565, 4.53, 5.95, 1, -3, .5, 'highpass=f=300'),
    ('till_open_1', 452572, 117.05, 118.95, 1, 1, .7, 'highpass=f=70'),
    ('till_open_2', 452572, 151.05, 152.85, 1, -3, .7, 'highpass=f=70'),
    ('till_open_3', 452572, 43.19, 44.9, 1, -4, .7, 'highpass=f=70'),
    ('till_shut_1', 452572, 57.505, 58.35, 1, -4, .3, 'highpass=f=70'),
    ('till_shut_2', 452572, 145.62, 146.32, 1, 4, .3, 'highpass=f=70'),
    ('till_key_1', 878692, 2.395, 2.56, 1, 3, .06, 'highpass=f=350'),
    ('till_key_2', 878692, 8.365, 8.53, 1, 5, .06, 'highpass=f=350'),
    ('till_key_3', 878692, 11.02, 11.185, 1, 4, .06, 'highpass=f=350'),
    ('till_key_4', 878692, 15.13, 15.295, 1, 2, .06, 'highpass=f=350'),
    ('till_key_5', 878692, 25.15, 25.315, 1, 3, .06, 'highpass=f=350'),
]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('sources', type=Path)
    parser.add_argument('--output', type=Path, default=SOUNDS)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    for cut in LOOPS:
        render(args.sources, args.output, cut, True)
    for cut in CUES:
        render(args.sources, args.output, cut, False)


if __name__ == '__main__':
    main()
