"""Repack pjcohen's isolated celesta notes, CC BY 4.0. See sounds/CREDITS.md.

Optional. Pass the directory containing the Freesound ID numbered HQ Ogg
recordings. The game needs only the finished mono PCM bank. No network.
"""
import sys
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy import signal

# Sound IDs in sounding chromatic order, C3 through G6. The replacement
# C sharp 4 belongs to the same pack. Use its measured pitch.
NOTES = [
    410645, 410665, 410634, 410642, 410630, 410670, 410638, 410652, 410675, 410656, 410677, 410660,
    410641, 413761, 410635, 410648, 410631, 410669, 410673, 410653, 410674, 410657, 410676, 410661,
    410640, 410644, 410636, 410647, 410632, 410668, 410672, 410649, 410654, 410662, 410658, 410664,
    410643, 410646, 410629, 410633, 410637, 410667, 410671, 410651,
]
RATE = 32000
FRAMES = 115200


def take(path, key):
    data, sr = sf.read(path, always_2d=True)
    # Suppress subsonic room noise before finding the felt impact. Leave a
    # little of the lead-in so soft attacks survive the trim.
    filt = signal.butter(3, 74, btype='highpass', fs=sr, output='sos')
    y = signal.sosfiltfilt(filt, data.mean(axis=1))
    edge = np.flatnonzero(abs(y) > .075 * max(abs(y)))[0]
    y = y[max(0, edge - round(.003 * sr)):]
    # Normalise the first quarter second, not the transient. Keep the real
    # envelope and cap the peaks. A quiet high note needs less boost.
    rms = np.mean(y[:sr // 4] ** 2) ** .5
    target = .205 * (1. - .24 * max(0, key - 72) / 19)
    y *= min(.88 / max(abs(y)), target / rms)
    out = signal.resample_poly(y, RATE, sr)[:FRAMES]
    out[:12] *= np.linspace(0, 1, 12)
    out[-9600:] *= np.cos(np.linspace(0, np.pi / 2, 9600)) ** 2
    return np.pad(out, (0, FRAMES - len(out)))


def pack(folder):
    samples = [take(folder / f'{n}.ogg', key) for key, n in enumerate(NOTES, 48)]
    bank = Path(__file__).resolve().parents[3] / 'godot/sounds/band_celesta.wav'
    sf.write(bank, np.concatenate(samples), RATE, subtype='PCM_16')


if __name__ == '__main__':
    pack(Path(sys.argv[1]))
