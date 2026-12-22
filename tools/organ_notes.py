"""Cut the two recorded VCSL organs into playable, mono PCM banks.

Run with a local VCSL checkout and InspectorJ's stop recording (see sounds/CREDITS.md).
Requires numpy and ffmpeg. The files are recordings only. Each pipe has its own
onset, phase-matched sustain seam and recorded key-up in the room.
"""
import argparse
from pathlib import Path
import re
import subprocess
import wave

import numpy as np

ROOT = Path(__file__).resolve().parents[1] / 'godot'
RATE = 32000
BODY = 3 * RATE
TAIL = RATE * 5 // 4
FIRST = RATE
BLEND = RATE // 5
BANKS = (
    ('diapason', 'Pipe Organ/Quiet', 21),
    ('chorus', 'Pipe Organ/Loud', 21),
    ('wood', "Renaissance Organ/8'", 27),
    ('flute', "Renaissance Organ/4'", 27),
    ('plenum', 'Renaissance Organ/Full', 27),
    ('bass', 'Pipe Organ/Quiet Pedal', 11),
    ('bombarde', 'Pipe Organ/Loud Pedal', 11),
)


def note(path):
    m = re.search(r'_([A-G])(#?)(\d)', path.name)
    return 36 + 'C D EF G A B'.index(m[1]) + bool(m[2]) + (int(m[3]) - 1) * 12


def read(path, low=24):
    # Band-limit and mix the microphones down before positioning the pipes
    # in 3D. Keep the air before each note, including the chiff of the flutes.
    cmd = ['ffmpeg', '-v', 'error', '-i', str(path), '-ac', '1', '-ar', str(RATE),
           '-af', f'highpass=f={low}', '-f', 'f32le', '-']
    return np.frombuffer(subprocess.check_output(cmd), '<f4').astype(np.float64)


def rms(x):
    return np.mean(x*x) ** .5


def match(x, start, end):
    # Pick a whole number of cycles with matching overtones, then dissolve
    # the last 200 ms into the sound immediately before the return point.
    a = x[start-BLEND:start]
    b = x[end-RATE//2-BLEND:end]
    n = 1 << (len(b) + len(a) - 1).bit_length()
    corr = np.fft.irfft(np.fft.rfft(b, n) * np.fft.rfft(a, n).conj())[:len(b)-len(a)+1]
    energy = np.cumsum(np.r_[0., b*b])
    score = 2*corr / (a @ a + energy[len(a):] - energy[:-len(a)])
    offset = int(score.argmax())
    cut = end - RATE//2 + offset
    fade = .5 - .5 * np.cos(np.linspace(0, np.pi, BLEND))
    mix = x[cut-BLEND:cut]
    mix[:] = ((1-fade)*mix + fade*a) / np.sqrt(1-2*(1-score[offset])*fade*(1-fade))
    return cut


def pipe(path):
    x = read(path)
    window = RATE//100
    env = np.mean(x[:len(x)//window*window].reshape(-1, window)**2, axis=1)**.5
    level = np.median(env[90:360])
    onset = max(0, int(np.flatnonzero(env[:100] > level*.12)[0]) - 1) * window
    # Follow the last strong part of the tone, before the long decay.
    end = int(np.flatnonzero(env > level*.56)[-1]) * window
    attack = x[onset:onset+BODY].copy()
    attack[:128] *= np.linspace(0., 1., 128)
    cut = match(attack, FIRST, BODY)
    tail = x[end-2*window:end-2*window+TAIL].copy()
    tail[:960] *= np.linspace(0., 1., 960)
    tail[-1600:] *= np.linspace(1., 0., 1600)
    # Retain some of the original balance along each rank. A single very
    # loud pipe should not swamp the player sitting right under the pipes.
    level = rms(attack[FIRST:cut])
    trim = np.clip((level / .02)**.18, .72, 1.22)
    trim *= 2**(-max(0, note(path)-69)/48)
    take = np.r_[attack, np.pad(tail, (0, TAIL-len(tail)))]
    take *= min(.12*trim/level, .80/np.max(np.abs(take)))
    return take, cut


def save(name, takes):
    path = ROOT / 'sounds' / ('organ_' + name + '.wav')
    with wave.open(str(path), 'wb') as out:
        out.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
        for take in takes:
            out.writeframes(np.rint(take*32767).astype('<i2').tobytes())


def build(source, stops):
    source = source / 'Aerophones' / 'Edge-blown Aerophones'
    table = ['# Loop end in PCM frames for each pipe. Rebuild with tools/organ_notes.py.',
             'extends RefCounted', '', 'const END := [']
    for name, folder, count in BANKS:
        files = sorted((source / folder).glob('*.wav'), key=note)
        assert [note(p) for p in files] == [36 + i*(2 if count == 27 else 3) for i in range(count)]
        takes, cuts = zip(*(pipe(p) for p in files))
        save(name, takes)
        table.append('\t[' + ', '.join(map(str, cuts)) + '],  # ' + name)
        print(name, len(takes))
    table.append(']')
    (ROOT / 'town' / 'organ' / 'loops.gd').write_text('\n'.join(table)+'\n', encoding='utf-8')
    air = read(source / 'Pipe Organ' / 'Rode_Blower.wav', 47)[17*RATE:22*RATE].copy()
    cut = match(air, FIRST, len(air))
    air[:RATE//2] *= np.linspace(0, 1, RATE//2)
    save('blower', [air[:cut]*(.82/max(abs(air[:cut])))])
    switches = read(stops, 92)
    clicks = []
    for start in (.645, 2.383, 4.075, 9.248):
        data = switches[round(start*RATE):round(start*RATE)+RATE//2].copy()
        data[:200] *= np.linspace(0, 1, 200)
        data[-4800:] *= np.linspace(1, 0, 4800)
        clicks.append(data * (.84/max(abs(data))))
    save('stops', clicks)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('vcsl', type=Path)
    parser.add_argument('stop_recording', type=Path)
    args = parser.parse_args()
    build(args.vcsl, args.stop_recording)
