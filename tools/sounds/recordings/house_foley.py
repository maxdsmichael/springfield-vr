"""Edit already-downloaded Freesound high-quality previews named <sound ID>.mp3.

    python tools/sounds/recordings/house_foley.py <source folder>

The game ships the edits. Players and builders need no source downloads.
See godot/sounds/CREDITS.md for each recording and license.
"""
import argparse
import array
from pathlib import Path

if __package__:
    from .prepare import RATE, SOUNDS, decoded, save
else:
    from prepare import RATE, SOUNDS, decoded, save


# Output, Freesound ID, first and last seconds, peak dBFS, overlap at the loop seam.
CUTS = [
    ('knock_concrete_1.ogg', 369123, .084, .47, -11, 0),
    ('knock_concrete_2.ogg', 369080, .023, .42, -11, 0),
    ('toaster_ding.wav', 265022, 50.255, 52.86, -8, 0),
    ('microwave_ding.wav', 185883, 5.196, 5.95, -9, 0),
    ('microwave_key.wav', 457029, 25.54, 25.89, -13, 0),
    ('microwave_hum.wav', 457029, 8.0, 24.9, -12, .24),
    ('hood_fan.wav', 214354, 2.5, 22.7, -12, .35),
    ('blender_run.wav', 809281, 5.0, 29.0, -9, .3),
    ('stove_burn.wav', 264990, 6.5, 19.1, -15, .24),
    ('skateboard_roll.wav', 836284, 97.0, 123.0, -11, .3),
    ('drill_whir.wav', 799512, 15.05, 21.45, -9, .2),
    ('fire_crackle.wav', 707262, 1.5, 37.1, -11, .45),
    ('water_run.ogg', 171377, 2.3, 19.4, -12, .35),
    ('knock_metal_1.ogg', 863059, .132, .46, -10, 0),
    ('knock_metal_2.ogg', 863059, 1.1, 1.43, -10, 0),
    ('knock_metal_3.ogg', 863059, 7.409, 7.74, -10, 0),
    ('knock_cloth_1.ogg', 648514, .212, .52, -17, 0),
    ('knock_cloth_2.ogg', 648514, 2.501, 2.82, -17, 0),
    ('knock_cloth_3.ogg', 648514, 7.277, 7.59, -17, 0),
    ('knock_ceramic_1.ogg', 849319, .19, .45, -13, 0),
    ('knock_ceramic_2.ogg', 849319, .655, .875, -13, 0),
    ('knock_ceramic_3.ogg', 849319, 3.156, 3.4, -13, 0),
    ('knock_plastic_1.ogg', 707823, .004, .208, -13, 0),
    ('knock_plastic_2.ogg', 707823, .249, .42, -13, 0),
    ('knock_plastic_3.ogg', 844254, .031, .31, -13, 0),
    ('fluid_ignite.ogg', 2016, 0.0, .145, -8, 0),
    ('fluid_squirt_1.ogg', 537919, .068, .42, -9, 0),
    ('fluid_squirt_2.ogg', 537919, .49, .855, -9, 0),
    ('fluid_squirt_3.ogg', 537919, 1.445, 1.8, -9, 0),
    ('fluid_squirt_loop.wav', 537919, .6, 3.18, -10, .24),
    ('fluid_glug_1.ogg', 537919, 3.385, 4.255, -9, 0),
    ('fluid_glug_2.ogg', 537919, 3.39, 3.97, -9, 0),
    ('fluid_empty_1.ogg', 193819, 6.165, 6.53, -9, 0),
    ('fluid_empty_2.ogg', 193819, 24.355, 24.785, -9, 0),
    ('fluid_empty_3.ogg', 193819, 36.935, 37.43, -9, 0),
    ('fluid_empty_4.ogg', 193819, 38.22, 38.68, -9, 0),
]


# Filename, gain in dB relative to the first contact, and delay in seconds.
# The glass rattles briefly after the wood lands. A heavier knock should not ring like a bell.
MIXES = {
    'hutch_glass_shut.wav': (-11, [('slide_knock.wav', 0, 0), ('land_glass_2.ogg', -15, .018)]),
    'mirror_cabinet_shut.wav': (-12, [('hutch_door_shut.wav', 0, 0), ('land_glass_3.ogg', -17, .033)]),
    'chandelier_jingle.wav': (-14, [('land_glass_2.ogg', 0, 0), ('land_glass_1.ogg', -4, .042),
                                     ('land_glass_3.ogg', -10, .119)]),
    'chandelier_jingle_take2.wav': (-14, [('land_glass_3.ogg', 0, 0), ('land_glass_2.ogg', -6, .073),
                                           ('land_glass_1.ogg', -12, .161)]),
    'toilet_clack.wav': (-11, [('knock_plastic_2.ogg', 0, 0), ('knock_ceramic_3.ogg', -11, .011)]),
}


# The front hall's door chime: both notes from wjauch's recording of a real two-bar wall chime (610096),
# each bar alone, at its own recorded pitch. Bar 1 (G5, 796 Hz) is struck at 0.087 s; bar 2 (E5, 646 Hz)
# at 1.594 s, while bar 1 still rings, as it goes on doing to the end. Bar 1's ring is a nearly pure tone
# by then, so:
#   ding: bar 1's strike as recorded, then, crossfaded in before bar 2 is struck, the rest of bar 1's
#         own ring picked out of the recording by two narrow band-passes at its pitch
#   dong: bar 2's strike and ring, with bar 1's ring notched out the same way
# Each stays under the 5 s that Sounds decodes ahead (lib/sounds.gd, QUICK_UP_TO).
CHIME_ID = 610096
CHIME_BAR_1 = 'bandpass=f=796:width_type=h:width=20,bandpass=f=796:width_type=h:width=20'
CHIME_NOT_BAR_1 = 'bandreject=f=796:width_type=h:width=24,bandreject=f=796:width_type=h:width=24'
CHIME = ['doorbell_ding.ogg', 'doorbell_dong.ogg']


def door_chime(sources, output):
    source = sources / f'{CHIME_ID}.mp3'
    start, length, fade = .080, 4.9, (1.25, 1.45)   # seconds into the ding: the crossfade, before bar 2's strike at 1.514
    strike = decoded(source, start, length, highpass_hz=250)   # below that is the room's rumble
    ring = decoded(source, start, length, highpass_hz=250, more_filters=CHIME_BAR_1)
    a, b = round(fade[0] * RATE), round(fade[1] * RATE)
    ding = strike[:a] + array.array('f', (strike[i] + (ring[i] - strike[i]) * (i - a) / (b - a) for i in range(a, b))) + ring[b:]
    save(output / CHIME[0], ding, -8, fade_out=.6)
    dong = decoded(source, 1.587, 3.9, highpass_hz=250, more_filters=CHIME_NOT_BAR_1)
    save(output / CHIME[1], dong, -8, fade_out=.6)


def mix_contacts(output):
    for name, (peak, layers) in MIXES.items():
        mixed = array.array('f')
        for filename, db, delay in layers:
            source = output / filename
            pcm = decoded(source if source.is_file() else SOUNDS / filename)
            start = round(RATE * delay)
            gain = 10 ** (db / 20) / max(map(abs, pcm))
            extra = start + len(pcm) - len(mixed)
            if extra > 0:
                mixed.extend(array.array('f', [0]) * extra)
            for i, sample in enumerate(pcm, start):
                mixed[i] += sample * gain
        save(output / name, mixed, peak)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('sources', type=Path)
    parser.add_argument('--output', type=Path, default=SOUNDS)
    parser.add_argument('--only', type=int, nargs='*', help='render only cuts from these Freesound IDs')
    args = parser.parse_args()
    args.output.mkdir(exist_ok=True, parents=True)
    only = set(args.only) if args.only else None
    for name, sound_id, start, end, peak, overlap in CUTS:
        if only is not None and sound_id not in only:
            continue
        # Eirikr's bell rings over the motor winding down. Keep the metal ring clear.
        highpass = 550 if name == 'microwave_ding.wav' else 28
        pcm = decoded(args.sources / f'{sound_id}.mp3', start, end - start, highpass_hz=highpass)
        save(args.output / name, pcm, peak, overlap)
    if only is None or CHIME_ID in only:
        door_chime(args.sources, args.output)
    if only is None:
        mix_contacts(args.output)


if __name__ == '__main__':
    main()
