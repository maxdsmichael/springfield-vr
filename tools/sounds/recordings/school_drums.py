"""Pack real drum strikes. Pass the VCSL and Big Rusty Drums sample folders.

The wires-on strikes already live at the start of band_percussion.wav.
Leave those in one place. See godot/sounds/CREDITS.md for library versions.
"""
import sys
import wave
from pathlib import Path

from school_band import RATE, ROOT, cut


def groups():
    yield 'open', 1050, 'Snare2_HitNS_v{}_rr@_Mid.wav', (2, 4, 5, 6)
    yield 'bass', 2100, 'BDrumNew_hit_v{}_rr@_Sum.wav', (2, 5)
    for name, drum, layers in [('snare', 'sn', ()), ('high', 't14', (3, 5)),
                               ('low', 't18', (4, 7)), ('kick', 'k', (7, 13))]:
        if layers:
            yield name, 1450, drum + '_vl{}_rr@.flac', layers
        yield name + '_rim', 680, drum + '_rc_vl{}_rr@.flac', (2, 4)
        yield name + '_shell', 680, drum + '_sc_vl{}_rr@.flac', (2, 4)
    for hand in ('H', 'L'):
        yield 'bongo' + hand, 900, 'Bongo' + hand + '_Hit1_v{}_rr@_Mid.wav', (1, 2, 3)
    for i, bowl in enumerate(('1A', '3A', '4A')):
        yield 'kettle' + str(i), 2800, 'Timpani' + bowl + '_hit_v{}_rr1_main.wav', (3, 5)


def pack(vcsl, rusty, bank, manifest):
    files = {p.name: p for p in Path(vcsl).rglob('*.wav')}
    # The same FLAC basename occurs under several mic folders. The snare
    # uses the top mic, kick head the overheads, and the rest close mics.
    for p in Path(rusty).rglob('*.flac'):
        mic = 'top' if p.name.startswith('sn_') else ('oh' if p.name.startswith('k_vl') else 'cl')
        if p.parent.name == mic:
            files[p.name] = p
    index = ['# Made by school_drums.py. Frames per take, velocity layers, alternates.',
             'extends RefCounted', '', 'const HITS := [']
    with wave.open(str(bank), 'wb') as out:
        out.setparams((1, 2, RATE, 0, 'NONE', ''))
        for name, ms, pattern, layers in groups():
            frames = ms * RATE // 1000
            count = 2 if '@' in pattern else 1
            index.append(f'\t[&"{name}", {frames}, {len(layers)}, {count}],')
            for layer in layers:
                for take in range(count):
                    file = pattern.format(layer).replace('@', str(take + 1))
                    out.writeframesraw(cut(files[file], frames, True))
    manifest.write_text('\n'.join(index + [']', '']), encoding='utf-8', newline='\n')


if __name__ == '__main__':
    pack(*sys.argv[1:], ROOT / 'godot/sounds/band_drums.wav',
         ROOT / 'godot/town/band/drum_takes.gd')
