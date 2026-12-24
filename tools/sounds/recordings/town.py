"""Cut the town's and the teddy bear's recordings from Freesound's high-quality Ogg previews.

    python tools/sounds/recordings/town.py <source folder>

Each input starts with its Freesound number, a double underscore and its author. The links and
licences are in godot/sounds/CREDITS.md. Players do not need these sources or FFmpeg.
"""
import argparse
from pathlib import Path

if __package__:
    from .prepare import RATE, SOUNDS, decoded, save
else:
    from prepare import RATE, SOUNDS, decoded, save


# One microphone of the relay's pair. The two hear it a little apart, so adding them would hollow it out.
LEFT = 'pan=mono|c0=c0'

# The microphone lay in the filling. The bear in your hand still has its fur round that.
FUR = 'treble=g=-5:f=6000'

# Name, source ID, in/out in seconds, sample peak, tail in seconds, high-pass, more filters.
# Every cut starts a few milliseconds before its attack, so save()'s short fade-in is over by then.
CUES = [
    # A hand on a concrete wall. The recording also has fists and knuckles, and a door and a cupboard. These three
    # were picked by their spectrum, not by ear: soft, dull, and with no ring. The slaps at 6.98 and 17.55 s are
    # 25 dB louder.
    ('monument_palm_1', 862895, 10.8925, 11.255, -10, .16, 45, ''),
    ('monument_palm_2', 862895, 12.8720, 13.230, -8, .16, 45, ''),
    ('monument_palm_3', 862895, 15.1500, 15.505, -7, .16, 45, ''),
    # A stuffed bear is moved. Whole rustles, each to its own end. The letting go is the softer kind.
    ('bear_squeeze_1', 427719, 6.3590, 6.880, -8, .10, 150, FUR),
    ('bear_squeeze_2', 427719, 2.8190, 3.410, -6, .10, 150, FUR),
    ('bear_squeeze_3', 427719, .8950, 1.170, -8, .12, 150, FUR),
    ('bear_release_1', 427719, 5.4090, 5.800, -11, .10, 150, FUR),
    ('bear_release_2', 427719, 1.2270, 1.690, -12, .12, 150, FUR),
    # The fourth and shortest ring, with its hum to the end. Somebody touches the bell 1.6 s after this cut.
    ('school_bell', 523317, 30.6905, 37.400, -8, .9, 60, ''),
    # Down strokes only. Each ends where the key is let up again, long after it has sunk into the room's noise.
    ('vending_key_1', 716931, 2.9555, 3.180, -5.4, .12, 80, ''),
    ('vending_key_2', 716931, .8170, .922, -6.8, .055, 80, ''),
    ('vending_key_3', 716931, 1.9680, 2.082, -9, .055, 80, ''),
    # From the relay, after the last key's beep. The recording stops dead at 5.925 s, and a motor runs down.
    ('vending_works', 120005, 3.2960, 5.920, -8, .09, 120, ''),
    # A pinball machine's relay and its bell, one stroke each. The love tester asks for the relay at full level
    # and turns the bell down a little, so these files are quiet: that lands them where the stand-ins were.
    ('tester_relay', 384698, .0685, .190, -17, .05, 60, LEFT),
    ('tester_bell', 171071, .0255, 1.690, -15.3, .15, 100, ''),
]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('sources', type=Path)
    parser.add_argument('--output', type=Path, default=SOUNDS)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    for name, number, start, end, peak, tail, highpass, filters in CUES:
        source = next(args.sources.glob(f'{number}__*'))
        # Cut here and not in FFmpeg: in an Ogg its -ss lands up to 20 ms early, and then every attack is late.
        pcm = decoded(source, highpass_hz=highpass, more_filters=filters)[round(start * RATE):round(end * RATE)]
        save(args.output / f'{name}.ogg', pcm, peak, fade_out=tail, quality=9)


if __name__ == '__main__':
    main()
