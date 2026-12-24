"""Repack the school's CC0 takes from VSCO-2-CE, VCSL and Virtuosity Drums.

Optional. The game uses the finished banks directly. Run this with the three
library paths in that order. See godot/sounds/CREDITS.md for source revisions.
"""
import subprocess
import sys
import wave
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[3]
RATE = 32000
SAX_TAKES = {'D2': 4, 'G#2': 1, 'C3': 4, 'E3': 3, 'G#3': 1, 'C4': 3, 'E4': 4, 'G#4': 2, 'C5': 1}
# Family, clip length in ms, source filename, pitches in the recording's
# naming convention. Each pair of takes stays together for alternating hits.
STRINGS = [
    ('cello', 5200, 'susvib_{}_v3_1', 'C1 G1 B1 D2'),
    ('viola', 2900, 'ViolaEns_susvib_{}_v2_1', 'E2 G2 B2'),
    ('strings', 3000, 'VlnEns_susVib_{}_v2', 'G2 B2 D3 F#3 A3 C4 E4 G4 B4'),
    ('spic', 620, 'VlnEns_Spic_{}_v2_rr1', 'G2 B2 D3 F#3 A3 C4 E4 G4 B4'),
    ('violin', 1200, 'LLVln_ArcoVib_{}_f', 'C4 E4 G4 A4 C5'),
    ('basspizz', 1450, 'BKCtbss_Pizz_{}_v3_rr@', 'A#0 C1 E1'),
    ('lowpizz', 1100, 'pizzT_{}_v2_RR@', 'G1 B1 D2 F2'),
    ('pizz', 880, 'VlnEns_Pizz_{}_v2_rr@', 'G2 B2 D3 F#3 A3 C4 E4 G4'),
]
BRASS = [
    ('horn', 6100, 'MOHorn_sus_{}_v*_1', 'F2 A2 C3 D4 F4'),
    ('hornshort', 640, 'MOHorn_stac_{}_v2_rr@', 'F2 A2 C3 D4 F4'),
    ('bone', 1650, 'tenortbn_sus_{}_v2_1', 'A#0 C#1 F1 A#1 D2 F2 C3 D#3 F3'),
    ('boneshort', 600, 'tenortbn_stac_{}_v2_rr1', 'A#0 F1 A#1 F2 A#2 D3 F3'),
]
REEDS = [
    ('sax', 1450, 'BrettTenor_NV_Main_{}_vl2_rr1', 'D2 G#2 C3 E3 G#3 C4 E4 G#4 C5'),
    ('saxshort', 540, 'BrettTenor_Staccato_Main_{}_vl2_rr?', 'D2 G#2 C3 E3 G#3 C4 E4 G#4 C5'),
    ('harp', 2850, 'KSHarp_{}_mf1', 'A4 C5 E5 G5'),
]
PERCUSSION = [
    ('snare', 1050, 'Snare2_HitSN_v{}_rr@_Mid', '3 5 7 9'),
    ('ride', 3200, 'mid_ride_ride_vl{}_rr@', '2 3'),
    ('xylo', 1200, 'Xylo_Medium_{}_ff_01_far', 'G3 C4 G4 C5'),
    ('marimba', 1650, 'Marimba_hit_Outrigger_{}_med_01', 'G2 B2 F3 C4 G4 B4'),
]


def key(group, pitch):
    if group == 'snare':
        return int(pitch)
    if group == 'ride':
        return int(pitch) - 2
    # Concert harp and solo violin use middle C = C4. Others use C3.
    octave = int(pitch[-1]) + (1 if group in ('harp', 'violin') else 2)
    return octave * 12 + 'C D EF G A B'.index(pitch[0]) + int('#' in pitch)


def cut(path, frames, drum):
    data = subprocess.check_output(['ffmpeg', '-loglevel', 'error', '-i', str(path),
                                    '-ac', '1', '-ar', str(RATE), '-f', 'f32le', '-'])
    y = np.frombuffer(data, dtype='<f4').astype(float)
    # Keep the leading edge on a hit. On bowed and blown notes take up
    # some of the slow attack or a short note ends before it speaks.
    level = np.sqrt(np.mean(y[:len(y)//128*128].reshape(-1, 128)**2, axis=1))
    target = level[:150].max()
    lead = np.argmax(level > target * (.016 if drum else .30))
    start = max(0, (lead - (1 if drum else 4)) * 128)
    x = y[start:start+frames].copy()
    attack = 12 if drum else 220
    x[:attack] *= np.linspace(0, 1, attack)
    tail = min(len(x)//4, 3200)
    x[-tail:] *= np.linspace(1, 0, tail)
    power = np.sqrt(np.mean(x[:6400]**2))
    x *= min(.65 / np.max(np.abs(x)), .12 / power)
    return np.pad(np.rint(x * 32767).astype('<i2'), (0, frames - len(x))).tobytes()


def pack(name, entries, library, drums):
    files = {p.name: p for p in library.rglob('*.wav')}
    if name == 'percussion':
        files.update({p.name: p for p in drums.rglob('mid_ride_ride_*.flac')})
    index = [f'\t"{name}": [']
    with wave.open(str(ROOT / 'godot' / 'sounds' / f'band_{name}.wav'), 'wb') as out:
        out.setparams((1, 2, RATE, 0, 'NONE', ''))
        for group, ms, pattern, pitches in entries:
            frames = ms * RATE // 1000
            keys = [key(group, p) for p in pitches.split()]
            count = 2 if '@' in pattern else 1
            index.append(f'\t\t["{group}", {frames}, {count}, {keys}],')
            for pitch in pitches.split():
                for take in range(1, count + 1):
                    file = pattern.format(pitch).replace('@', str(take))
                    file += '.flac' if group == 'ride' else '.wav'
                    file = file.replace('*', '1' if pitch.endswith('4') else '2')
                    if '?' in file:
                        file = file.replace('?', str(SAX_TAKES[pitch]))
                    path = files[file]
                    print(group, path.relative_to(drums if group == 'ride' else library))
                    out.writeframesraw(cut(path, frames, name == 'percussion' or 'pizz' in group or group == 'harp'))
    return index + ['\t],']


def main(vsco, vcsl, drums):
    lines = ['# Made by tools/sounds/recordings/school_band.py. Frames per clip, takes, roots.',
             'extends RefCounted', '', 'const BANKS := {']
    for name, entries, library in [('strings', STRINGS, vsco), ('brass', BRASS, vsco),
                                    ('reeds', REEDS, vcsl), ('percussion', PERCUSSION, vcsl)]:
        lines.extend(pack(name, entries, Path(library), Path(drums)))
    index = ROOT / 'godot' / 'town' / 'band' / 'recordings.gd'
    index.write_text('\n'.join(lines + ['}', '']), encoding='utf-8', newline='\n')


if __name__ == '__main__':
    main(*sys.argv[1:])
