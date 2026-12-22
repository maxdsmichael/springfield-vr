"""Cut local Freesound previews named by sound ID. See godot/sounds/CREDITS.md."""
import sys
from pathlib import Path

from prepare import SOUNDS, decoded, save

# Start just before each attack. Leave room in the mix for several simultaneous clacks.
CUTS = {
    'pool_cue_1': (763603, 0.266, 0.56, -6),
    'pool_cue_2': (763603, 1.828, 2.15, -6),
    'pool_ball_1': (539854, 0, 0.21, -8),
    'pool_ball_2': (655629, 0.145, 0.277, -8),
    'pool_ball_3': (655629, 0.280, 0.359, -9),
    'pool_rail': (42364, 0.372, 0.625, -9),
    'pool_pocket': (441857, 0, 0.68, -6),
    'pool_break': (443052, 4.379, 4.85, -5),
    'pool_return': (138403, 0.11, 2.77, -11),
}


if __name__ == '__main__':
    for name, (sound, start, end, peak) in CUTS.items():
        samples = decoded(Path(sys.argv[1]) / f'{sound}.ogg', start, end - start, highpass_hz=55)
        save(SOUNDS / (name + '.ogg'), samples, peak, fade_out=min(0.045, (end - start) / 4))
    # Between tip and impact. Crossfade the ends for an uninterrupted roll.
    cloth = decoded(Path(sys.argv[1]) / '45804.mp3', 0.218, 0.387, highpass_hz=55, more_filters='lowpass=f=1150')
    save(SOUNDS / 'pool_roll.ogg', cloth, -12, crossfade=0.115)
