"""Prepare a player piano from the owner's matched episode. Nothing is inferred at play time."""
from array import array
import importlib.util
import json
import math
import operator
from pathlib import Path
from statistics import median
import struct
import subprocess
import sys
from tempfile import TemporaryDirectory

from piano_deformer import MODELS, digest

RATE = 44100
SECONDS = 43
# Keep the tail match independent of any unrelated sound before or after the song.
END_AT = 34.5
VERSION = 1
PARTS = ('case.ogg', 'homer.ogg', 'marge.ogg')
ROLL = 'roll.mid'
INDEX = 'take.json'


def ffmpeg(args, data=None):
    return subprocess.run(['ffmpeg', '-nostdin', '-v', 'error', '-y', *map(str, args)],
                          input=memoryview(data).cast('B') if data is not None else None,
                          stdout=subprocess.PIPE, check=True).stdout


def align(source, start, speed, item, fingerprint, match):
    """Resolve the 124 ms Chromaprint grid. Require the other end to run at the same speed."""
    near = start * 1365 / (4096 / 3)
    first = max(0, near - .09)
    # -t is on the resampled output clock. Shortening it again on PAL would leave less than eight seconds.
    raw = ffmpeg(['-ss', f'{first:.5f}', '-i', source, '-t', 8.30, '-map', '0:a:0',
                  '-af', f'aresample={RATE},asetrate={round(RATE * speed)}', '-ac', 1, '-ar', RATE,
                  '-f', 's16le', '-'])
    cue = fingerprint(item['fingerprint'])

    def error(shift):
        offset = round(shift * RATE / speed) * 2
        stamp = ffmpeg(['-f', 's16le', '-ar', RATE, '-ac', 1, '-i', '-', '-f', 'chromaprint',
                        '-fp_format', 'raw', '-'], raw[offset:offset + RATE * 16])
        return match(cue, list(struct.unpack(f'<{len(stamp) // 4}I', stamp)))[1]

    shifts = [i * .01 for i in range(19)]
    return first + min(shifts, key=error)


def cut(source, clip, start, speed):
    # Keep both channels for DeFormer and put PAL copies back on the roll's clock.
    filters = (f'aresample={RATE},asetrate={round(RATE * speed)},aresample={RATE},'
               'afade=t=in:st=0.27:d=0.06,afade=t=out:st=42.88:d=0.12')
    ffmpeg(['-ss', f'{start:.5f}', '-i', source, '-t', SECONDS, '-map', '0:a:0', '-vn',
            '-af', filters, '-ac', 2, '-c:a', 'libvorbis', '-q:a', 6, '-map_metadata', -1, clip])


def decode(clip):
    stereo = ffmpeg(['-i', clip, '-t', SECONDS, '-ac', 2, '-ar', RATE, '-f', 'f32le', '-'])
    if abs(len(stereo) - RATE * SECONDS * 8) > RATE * .04 * 8:
        raise ValueError('short or incomplete piano clip')
    return stereo[:RATE * SECONDS * 8].ljust(RATE * SECONDS * 8, b'\0')


# Placement cues only. No words, notes, note lengths or recorded levels travel with the game.
# Each entry marks a hand movement or a change of singer in the matched scene.
HANDS = (.445, .794, 1.011, 1.276, 1.54, 5.312, 8.438, 9.362, 10.557, 11.663, 13.305,
         14.397, 18.416, 21.497, 23.044, 24.645, 26.298, 27.265, 29.368, 30.612,
         32.782, 34.524, 36.263, 37.714, 40.022)
# Share of the vocal going to the seat on the left. Shared lines start evenly split.
SEATS = ((0, 1), (3.43, 0), (6.9, 1), (10.08, .5), (13.0, 0), (16.89, 1),
         (20.26, .5), (26.04, 1), (29.02, 0), (32.4, .5), (SECONDS, .5))

ANALYSIS = 4000
HOP = 100
FIRST = 39


def convert(data, source, target, channels=1):
    return array('f', ffmpeg(['-f', 'f32le', '-ar', source, '-ac', channels, '-i', '-', '-ac', 1,
                              '-ar', target, '-f', 'f32le', '-'], data))


def key_bands(low, clean=False):
    """Project onto narrow piano bands. A sustained string has stable phase even as it dies away.
    A syllable sliding across the very same frequency usually only stays there for a few frames.
    """
    size = 5 * HOP
    pad = [0.] * (size // 2)
    padded = pad + list(low) + pad
    frames = [padded[i:i + size] for i in range(0, len(low), HOP)]
    window = [math.sin(math.pi*i/size)**2 * 4/size for i in range(size)]
    dot = getattr(math, 'sumprod', lambda a, b: sum(map(operator.mul, a, b)))
    filtered = [0.] * (len(low) + HOP)
    levels = {}
    for key in range(FIRST, 89):
        w = math.tau * 441 * 2**((key-69)/12) / ANALYSIS
        c = [math.cos(w*(i-size//2))*v for i, v in enumerate(window)]
        s = [math.sin(w*(i-size//2))*v for i, v in enumerate(window)]
        step = complex(math.cos(w*HOP), math.sin(w*HOP))
        bands = [complex(dot(f, c), dot(f, s)) * step**i for i, f in enumerate(frames)]
        if clean:
            levels[key] = list(map(abs, bands))
            continue
        amplitude = list(map(abs, bands))
        phase = [z / (a + 1e-7) for z, a in zip(bands, amplitude)]
        passed = []
        for i, z in enumerate(bands):
            span = slice(max(0, i-9), i+10)
            coherent = abs(sum(phase[span])) / 19
            # Limit sudden incursions of the singing voice into a ringing note.
            strength = max(0., min(1., (coherent-.38)*2))**1.5
            limit = 1.15 * median(amplitude[span])
            passed.append(z * strength * min(1., limit/(amplitude[i]+1e-8)))
        levels[key] = list(map(abs, passed))
        # Interpolate the filtered signal between measurements. Nothing comes out of a silent input.
        carrier = [complex(math.cos(w*j), -math.sin(w*j)) for j in range(HOP)]
        for i, (a, b) in enumerate(zip(passed, passed[1:])):
            if abs(a) + abs(b) < 1e-7:
                continue
            rotation = step**(-i)
            slope = (b-a) * rotation / HOP
            value = a * rotation
            for j, z in enumerate(carrier):
                filtered[i*HOP+j] += (value*z).real
                value += slope
    return levels, array('f', filtered[:len(low)])


def gestures(levels):
    """Pick visual keys from the local sound. Fold strong upper partials down to their fundamentals."""
    for i, time in enumerate(HANDS):
        until = HANDS[i+1] if i+1 < len(HANDS) else SECONDS
        frame = int(time * ANALYSIS / HOP)
        stop = min(frame+21, int(until * ANALYSIS / HOP))
        energy = {k: sum(a[frame:stop])/(stop-frame) for k, a in levels.items()}
        scores = {k: energy[k] + .86*energy[k+12] + .32*energy.get(k+19, 0.)
                  for k in range(FIRST, 72)}
        # Penalise octave shadows without discarding real doubled bass notes.
        for k in scores:
            if k >= 55 and energy[k] > 1.6*energy[k+12]:
                scores[k] *= .8
        chord = []
        best = max(scores.values())
        for k in sorted(scores, key=scores.get, reverse=True):
            if scores[k] < max(1e-5, best*.28) or any(abs(k-n) in (1, 12) for n in chord):
                continue
            chord.append(k)
            if len(chord) == (1 if i < 4 else 4):
                break
        for j, key in enumerate(sorted(chord)):
            yield (round(1000*time) + 10*j, round(1000*until)-50, key)


def variable(n):
    result = [n & 127]
    while n > 127:
        n >>= 7
        result.insert(0, 128 | (n & 127))
    return bytes(result)


def roll(notes):
    # MIDI type 0, 500 ticks per quarter at the default 120 bpm gives a millisecond per tick.
    events = []
    for begin, end, key in notes:
        events.extend([(begin, 144, key, 73), (end, 128, key, 0)])
    if not events:
        raise ValueError('no audible piano keys')
    track = bytearray()
    last = 0
    for time, *event in sorted(events):
        track.extend(variable(time-last))
        track.extend(event)
        last = time
    track.extend(b'\0\xff\x2f\0')
    return struct.pack('>4sIHHH4sI', b'MThd', 6, 0, 1, 500, b'MTrk', len(track)) + track


def harmony(voices):
    """Learn two sets of local vocal spectra from this take's solo lines.
    Fit overlapping lines as soft combinations of both. Keep ambiguous harmonics shared.
    No voice model is trained or saved. Without NumPy the two seats share the chorus.
    """
    import numpy as np

    n, hop = 4096, 1024
    signal = np.asarray(voices)
    win = np.hanning(n).astype('f')
    padded = np.pad(signal, (n//2, n))
    frames = np.lib.stride_tricks.sliding_window_view(padded, n)[::hop]
    spec = np.fft.rfft(frames * win, axis=-1)
    spectrum = np.abs(spec).astype('f')
    times = np.arange(len(spec))*hop/RATE
    seats = np.full(len(times), .5)
    for (start, who), (end, _) in zip(SEATS, SEATS[1:]):
        seats[(times > start+.14) & (times < end-.14)] = who
    # Match pitch and timbre below 5 kHz. Quiet gaps make poor examples.
    shape = np.sqrt(spectrum[:, :464])
    energy = np.linalg.norm(shape, axis=1)
    shape /= np.maximum(energy[:, None], 1e-7)
    examples = []
    for who in (1, 0):
        take = np.where((seats == who) & (energy > energy.max()*.22))[0]
        if not len(take):
            raise ValueError('no solo lines')
        examples.append(take)
    # Find a handful of nearby solo frames per singer. Nonnegative least squares
    # gives each one a weight. Use their ratio, never their audio, in the shared lines.
    shared = np.where(seats == .5)[0]
    result = np.zeros_like(padded)
    for begin in range(0, len(shared), 64):
        ii = shared[begin:begin+64]
        x = shape[ii]
        picked = []
        for take in examples:
            scores = x @ shape[take].T
            picked.append(take[np.argpartition(-scores, 8, axis=1)[:, :8]])
        indices = np.concatenate(picked, axis=1)
        refs = shape[indices]
        fit = np.einsum('ijk,ik->ij', refs, x)
        gram = refs @ refs.transpose(0, 2, 1)
        weights = np.full_like(fit, 1/16)
        for _ in range(14):
            weights *= fit / (np.einsum('ijk,ik->ij', gram, weights) + .01)
        weights /= np.maximum(energy[indices], 1e-7)
        estimates = np.einsum('ijk,ijkl->ijl', weights.reshape(len(ii), 2, 8),
                              np.sqrt(spectrum[indices]).reshape(len(ii), 2, 8, -1))
        left, right = estimates[:, 0]**2, estimates[:, 1]**2
        ratio = .5 + .42*(left-right)/(left+right+1e-6)
        waves = np.fft.irfft(spec[ii]*ratio, axis=1) * (win * (hop / (.375*(n-1))))
        for i, part in zip(ii, waves):
            result[i*hop:i*hop+n] += part
    return array('f', result[n//2:n//2+len(signal)].tobytes())


def seats(voices, shared=None):
    try:
        if shared is None:
            shared = harmony(voices)
    except (ImportError, ValueError, MemoryError):
        print('Sharing the harmony between the two seats.')
        shared = None
    left = array('f', voices)
    # A short crossfade in each breath prevents a hard pan or a click.
    radius = int(.070 * RATE)
    for j, (start, who) in enumerate(SEATS[:-1]):
        lo = max(0, round(start*RATE)-radius)
        mid = round(start*RATE)+radius
        hi = min(len(left), round(SEATS[j+1][0]*RATE)-radius)
        if j == len(SEATS)-2:
            hi = len(left)
        before = SEATS[max(0, j-1)][1]
        for i in range(lo, hi):
            y = voices[i]
            target = shared[i] if who == .5 and shared is not None else who*y
            if j and i < mid:
                old = shared[i] if before == .5 and shared is not None else before*y
                target = old + (target-old) * (i-lo)/(2*radius)
            left[i] = target
    return left, array('f', (v-l for v, l in zip(voices, left)))


def split(stereo, folder, model=None):
    """All parts have the same clock and gain. The quick filter and its residual sum to the input."""
    shared = None
    if model:
        python, weights, device = model
        (folder / 'stereo.f32').write_bytes(stereo)
        subprocess.run([python, '-I', '-u', Path(__file__).with_name('piano_deformer.py'),
                        weights, folder, device], check=True, timeout=5400 if device == 'cpu' else 900)
        case, singing = [array('f', (folder / name).read_bytes()) for name in ('case.f32', 'voices.f32')]
        if (folder / 'shared.f32').is_file():
            shared = array('f', (folder / 'shared.f32').read_bytes())
        levels, _ = key_bands(convert(case, RATE, ANALYSIS), clean=True)
    else:
        mono = convert(stereo, RATE, RATE, 2)
        levels, low = key_bands(convert(mono, RATE, ANALYSIS))
        case = convert(low, ANALYSIS, RATE)
        singing = array('f', (a-b for a, b in zip(mono, case)))
    for samples in (case, singing):
        if len(samples) != SECONDS*RATE or not 1e-6 < sum(x*x for x in samples)/len(samples) < 4:
            raise ValueError('missing or unusable part')
    return (case, *seats(singing, shared)), roll(gestures(levels))



def configure(settings, python, weights):
    """Keep both the optional runtime and model outside the checkout."""
    python, weights = Path(python).resolve(), Path(weights).resolve()
    if not python.is_file() or not weights.is_file() or digest(weights) not in MODELS:
        raise ValueError('Choose an installed DeFormer Python and an official S or M checkpoint.')
    subprocess.run([python, '-I', '-c', 'import deformer, numpy, torch'], check=True, timeout=90)
    settings.update(deformer_python=str(python), deformer_model=str(weights))


def encode(path, samples):
    ffmpeg(['-f', 'f32le', '-ar', RATE, '-ac', 1, '-i', '-', '-c:a', 'libvorbis', '-q:a', 5, path], samples)


def read_index(path):
    try:
        data = json.loads(path.read_text(encoding='utf-8'))
        return data if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return {}


def build_take(clip, settings, mode):
    """Write the marker last. Incomplete updates must never pair an old singer with a new piano."""
    target = clip.parent / 'bench'
    target.mkdir(exist_ok=True)
    mix = digest(clip)
    model = None
    if mode in ('auto', 'cpu') and settings.get('deformer_python') and settings.get('deformer_model'):
        model = (settings['deformer_python'], Path(settings['deformer_model']), mode)
    identity = {'version': VERSION, 'mix': mix}
    identity['harmony'] = importlib.util.find_spec('numpy') is not None
    options = []
    if model and model[1].is_file():
        actual = digest(model[1])
        if actual in MODELS:
            options.append(('DeFormer-' + MODELS[actual], model))
        else:
            print('Piano: unrecognized checkpoint. Using the quick filter.')
    elif mode == 'cpu':
        print('Piano: DeFormer is not configured. Using the quick filter.')
    if mode != 'mix':
        options.append(('filter', None))
    options.append(('mix', None))
    cached = read_index(target / INDEX)
    stereo = None
    for method, worker in options:
        names = [ROLL] if method == 'mix' else [ROLL, *PARTS]
        stamp = dict(identity, method=method)
        if worker:
            stamp['harmony'] = True
        files = [target / name for name in names]
        if (all(cached.get(k) == v for k, v in stamp.items())
                and all(f.is_file() and cached.get(f.name) == digest(f) for f in files)):
            print(f'Piano: reusing {method}.')
            return [*files, target / INDEX]
        try:
            if stereo is None:
                stereo = decode(clip)
            with TemporaryDirectory(dir=target) as temp:
                work = Path(temp)
                if method == 'mix':
                    levels, _ = key_bands(convert(stereo, RATE, ANALYSIS, 2))
                    midi = roll(gestures(levels))
                else:
                    parts, midi = split(stereo, work, worker)
                    for name, samples in zip(PARTS, parts):
                        encode(work / name, samples)
                (work / ROLL).write_bytes(midi)
                for f in files:
                    stamp[f.name] = digest(work / f.name)
                    (work / f.name).replace(f)
                (work / INDEX).write_text(json.dumps(stamp, sort_keys=True), encoding='utf-8')
                (work / INDEX).replace(target / INDEX)
            print(f'Piano: {method} ready.')
            return [*files, target / INDEX]
        except (OSError, ValueError, subprocess.SubprocessError, MemoryError) as exc:
            print(f'Piano: {method} unavailable ({type(exc).__name__}). Trying the next playback option.')
    return []



def prepare(clip, source, item, cache, mode, media):
    """Find the same passage in a film or PAL transfer. Verify a second match before placing voices."""
    source_id = None
    if source:
        stat = source.stat()
        source_id = [stat.st_size, stat.st_mtime_ns]
    stamp = dict(media.cue_stamp(item), end=item['piano_end'], source=source_id, cut=1)
    marker = clip.with_suffix('.stamp.json')
    old = read_index(marker)
    if not source:
        stamp['source'] = old.get('source')
    if not (clip.is_file() and all(old.get(k) == v for k, v in stamp.items()) and old.get('mix') == digest(clip)):
        if not source:
            return None
        cue = media.unpack(item['fingerprint'])
        tail = media.unpack(item['piano_end'])
        candidates = []
        for speed in media.SPEEDS:
            key = source, speed
            if key not in cache:
                cache[key] = media.fingerprint(source, speed=speed)
            heard = cache[key]
            begin, err, _, second = media.find_start_ranked(cue, heard)
            end, err2 = media.find_start(tail, heard)
            if max(err, err2) <= media.MATCH and abs(end-begin-END_AT) <= .19 and second > err+.025:
                candidates.append((err+err2, speed, begin))
                if err+err2 < .2:
                    break
        if not candidates:
            print('Piano: could not confirm both ends of this song in your episode.')
            return None
        _, speed, begin = min(candidates)
        start = align(source, begin*speed, speed, item, media.unpack, media.find_start)
        with TemporaryDirectory(dir=clip.parent) as temp:
            part = Path(temp) / clip.name
            cut(source, part, start, speed)
            decode(part)
            stamp['mix'] = digest(part)
            part.replace(clip)
            tmp = Path(temp) / marker.name
            tmp.write_text(json.dumps(stamp), encoding='utf-8')
            tmp.replace(marker)
        print(f'Piano: matched both ends at {start:.3f} s, source speed {1/speed:.3f}x.')
    try:
        return build_take(clip, media.load_local(), mode)
    except (OSError, ValueError, subprocess.SubprocessError, MemoryError) as exc:
        print(f'Piano: keeping just the original mix ({type(exc).__name__}).')
        return []
