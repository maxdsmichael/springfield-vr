"""Build the edited recordings from local sources. See godot/sounds/CREDITS.md."""
import argparse
import array
from pathlib import Path
import re
import subprocess
import sys


RATE = 44100
SOUNDS = Path(__file__).resolve().parents[3] / 'godot' / 'sounds'

# Source, start and end in seconds, sample peak, and crossfade length for loops.
CUTS = {
    'lighter_click_1': ('lighter', 1.09, 1.45, -8, 0),
    'lighter_click_2': ('lighter', 1.78, 2.16, -8, 0),
    'lighter_click_3': ('lighter', 7.68, 8.13, -8, 0),
    'dishwasher_run': ('dishwasher', 2.0, 14.0, -9, 0.2),
    'water_boil': ('boil', 3.2, 10.3, -13, 0.22),
    'garage_door_hum': ('garage', 2.6, 10.4, -8, 0.20),
    'fridge_door_open': ('fridge', 0.14, 1.11, -8, 0),
    'fridge_door_close': ('fridge', 8.26, 9.34, -8, 0),
    'bottle_pop_1': ('bottlecap', 0.421, 0.60, -10, 0),
    'break_glass_1': ('glassbreak', 2.77, 3.68, -5, 0),
    'break_glass_2': ('glassbreak', 6.10, 7.17, -5, 0),
    'break_glass_3': ('glassbreak', 11.80, 13.00, -5, 0),
    # A grill or its lid landing: thaighaudio's lid drops and SamsterBirdies' sheet metal (CC0).
    'land_sheet_metal_1': ('metal_lid_drops', 4.005, 4.285, -6, 0),
    'land_sheet_metal_2': ('metal_lid_drops', 8.005, 8.182, -6, 0),
    'land_sheet_metal_3': ('metal_lid_drops', 15.999, 16.265, -6, 0),
    'land_sheet_metal_4': ('sheet_metal_drop', 5.05, 6.65, -6, 0),
}

KENNEY_CUTS = {
    'picture_knock_1': ('impactWood_light_001.ogg', 0.14, -11),
    'picture_knock_2': ('impactWood_light_002.ogg', 0.14, -11),
    'picture_knock_3': ('impactWood_light_004.ogg', 0.14, -11),
    'land_glass_1': ('impactGlass_light_000.ogg', 0.28, -9),
    'land_glass_2': ('impactGlass_light_002.ogg', 0.28, -9),
    'land_glass_3': ('impactGlass_light_003.ogg', 0.28, -9),
    'record_lid_down': ('impactGeneric_light_002.ogg', 0.22, -11),
    'needle_drop': ('impactGeneric_light_004.ogg', 0.07, -18),
}


def decoded(source, start=0, duration=None, transpose=0, highpass_hz=28, more_filters=''):
    command = ['ffmpeg', '-v', 'error', '-ss', str(start), '-i', str(source)]
    if duration is not None:
        command.extend(['-t', str(duration)])
    filters = f'aresample={RATE},asetrate={round(RATE * 2 ** (transpose / 12))},highpass=f={highpass_hz}'
    if more_filters:   # ffmpeg filters after those, as in -af
        filters += ',' + more_filters
    data = subprocess.check_output(command + ['-ac', '1', '-ar', str(RATE), '-af', filters, '-f', 'f32le', '-'])
    pcm = array.array('f', data)
    if not pcm or max(map(abs, pcm)) == 0:
        raise ValueError(f'Empty or silent source: {source}')
    return pcm


def save(target, pcm, peak, crossfade=0, fade_out=0.035, squeeze=0, quality=5):
    # squeeze: decibels a look-ahead limiter holds the loudest moments down by, so a peaky take (a
    # squelch, a squeak) can be as loud as the dense made sound it replaced without clipping.
    # quality: Vorbis' own scale. A dry knock that is heard alone, in silence, wants 9.
    if crossfade:
        join = round(crossfade * RATE)
        mixed = array.array('f', (pcm[-join + i] * (1.0 - i / join) + pcm[i] * i / join for i in range(join)))
        pcm = pcm[join:-join] + mixed
    else:
        for i in range(min(len(pcm), round(0.004 * RATE))):
            pcm[i] *= i / (0.004 * RATE)
        tail = min(len(pcm), round(fade_out * RATE))
        for i in range(tail):
            pcm[-i - 1] *= i / tail
    gain = 10 ** ((peak + squeeze) / 20) / max(map(abs, pcm))
    data = array.array('f', (s * gain for s in pcm)).tobytes()
    codec = ['-c:a', 'libvorbis', '-q:a', str(quality)] if target.suffix == '.ogg' else ['-c:a', 'pcm_s16le']
    limit = ['-af', f'alimiter=limit={10 ** (peak / 20):.4f}:attack=2:release=40:level=0:latency=1'] if squeeze else []
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(RATE), '-ac', '1', '-i', '-',
                    *limit, *codec, str(target)], input=data, check=True)


def upright(sfz, output):
    text = sfz.read_text(encoding='utf-8')
    samples = {'soft': {}, 'hard': {}}
    for region in text.split('<region>')[1:]:
        key = int(re.search(r'\b(?:pitch_keycenter|key)=(\d+)', region)[1])
        path, strength = re.search(r'\bsample=([^\r\n]*v([LH])\.flac)', region).groups()
        samples['soft' if strength == 'L' else 'hard'][key] = sfz.parent / path
    for key in range(21, 109, 3):
        for layer, available in samples.items():
            source = min(available, key=lambda note: abs(note - key))
            if abs(source - key) > 2:
                raise ValueError(f'{layer} source for MIDI {key} is more than two semitones away')
            pcm = decoded(available[source], duration=3.5 if key < 55 else 2.8, transpose=key - source)
            # Strip only the quiet lead-in. A slower attack is part of the soft layer's sound.
            onset = max(map(abs, pcm)) * 0.009
            front = next(i for i, value in enumerate(pcm) if abs(value) > onset)
            pcm = pcm[max(0, front - round(0.008 * RATE)):]
            save(output / f'upright_{key}_{layer}.ogg', pcm, -8.0 if layer == 'hard' else -12.0, fade_out=0.24)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('sources', type=Path, help='folder with Freesound previews named as in CUTS')
    parser.add_argument('bank', type=Path, help='the full FreePats Upright Piano KW 2022-02-21 SFZ file')
    parser.add_argument('impacts', type=Path, help='Kenney Impact Sounds Audio folder')
    parser.add_argument('--output', type=Path, default=SOUNDS)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    for name, (source, start, end, peak, crossfade) in CUTS.items():
        pcm = decoded(args.sources / f'{source}.ogg', start, end - start)
        extension = '.wav' if crossfade else '.ogg'
        save(args.output / (name + extension), pcm, peak, crossfade)
    for name, (source, duration, peak) in KENNEY_CUTS.items():
        save(args.output / f'{name}.ogg', decoded(args.impacts / source, duration=duration), peak)
    upright(args.bank, args.output)
    return 0


if __name__ == '__main__':
    sys.exit(main())
