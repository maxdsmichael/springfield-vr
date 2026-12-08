"""Cuts the living-room piano's notes from the Salamander Grand Piano, and writes them into godot/sounds as
piano_a0.ogg, piano_c1.ogg, piano_ds1.ogg ... piano_c8.ogg. Where they came from is in godot/sounds/CREDITS.md.

    python tools/salamander_notes.py <SalamanderGrand.sf2>            make the notes
    python tools/salamander_notes.py <SalamanderGrand.sf2> --list     only show what the SoundFont holds

The SoundFont is the Salamander Grand Piano V3 by Alexander Holm (a Yamaha C5, CC BY 3.0), as ScoreMux
converted it from its SFZ and FLAC files: 30 notes, every third key from A0 to C8, each recorded at four
strengths, in stereo at 48 kHz. Its notes are about 1 to 3 s long, and each ends in a loop that a player
repeats while a fitted envelope fades it. The .sf2 is 48 MB, so it is not in the repo; only the notes cut
from it are. Needs numpy and ffmpeg on the PATH. It reads the SoundFont itself (no SoundFont library).

What it does to each of the 30 notes, so you can change it and run it again:
- Takes the medium-loud recording (velocity 73 to 100 of 127): a firm press, not a hammering.
- Plays it as a SoundFont player would: the recording, then its loop over and over, under the note's own
  hold-and-decay envelope from the SoundFont. So a note can be longer than its recording.
- Mixes left and right to mono. The game plays it at the piano, in 3D, so stereo would be lost anyway.
- Tunes it to its key. Some recordings are out: C8 is 99 cents sharp (nearly C#8), A7 39 cents sharp, and
  A0 and C1 about 24 cents flat. The pitch is measured from the note's strongest partial (see cents_off),
  and the note is played that much higher or lower, as a tape would be, so it lands on the exact pitch.
  C8 ends up about 6 % slower, the others under 3 %, too little to hear as anything but the pitch.
- Cuts the silence before the hammer strikes, and fades the end out over the last second or so. Low notes
  ring longer: 3.5 s up to A2, 3 s up to A4, 2.5 s up to D#6 and 2 s above.
- Evens the notes out. Some recordings were struck harder than their neighbours, up to about 6 dB, so a
  scale would jump. Each note's loudness is moved onto a smooth curve across the keyboard, so the low and
  high notes keep the balance the piano had, but no note sticks out.
- Then turns them all up or down by the same amount, so middle C ends up LEVEL dB above the landing sounds
  (land_glass, land_metal, land_plastic and land_wood as they are in godot/sounds), as the old made-up piano
  note was. If that would push any note's peak over -1 dBFS, all of them are turned down a little more.
  Loudness is measured as tools/kenney_sounds.py does: the loudest 50 ms, weighted as the ear hears it.
- Saves Ogg Vorbis, mono, 48 kHz.

The game plays each key with the nearest note, at most one semitone up or down (behaviours/piano.gd).
tools/kenney_sounds.py takes the tails of three low notes for the strings' hum when the lid slams
(piano_lid_shut), so run this one first.
"""
import math
import struct
import subprocess
import sys
from pathlib import Path

try:
    import numpy as np
except ImportError:   # the tests read the note names below without it
    np = None

SOUNDS = Path(__file__).resolve().parent.parent / 'godot' / 'sounds'
VELOCITY = (73, 100)  # the recording to use: a medium-loud press
LEVEL = 3.0           # dB: middle C against the landing sounds
PEAK = 10 ** (-1.1 / 20)   # just under -1 dBFS, as tools/kenney_sounds.py
QUALITY = 6           # Ogg Vorbis quality: a piano's attacks stay clean, and 30 notes are still about 1 MB
RATE = 48000
LOWEST, HIGHEST, STEP = 21, 108, 3   # the recorded notes: A0 to C8 (MIDI note numbers), every third key
NAMES = ['c', 'cs', 'd', 'ds', 'e', 'f', 'fs', 'g', 'gs', 'a', 'as', 'b']


def name_of(midi: int) -> str:
    """piano_c4 for middle C (60), piano_ds4 for D sharp, piano_fs1 for F sharp in the octave of C1."""
    return f'piano_{NAMES[midi % 12]}{midi // 12 - 1}'


def recorded() -> list[int]:
    return list(range(LOWEST, HIGHEST + 1, STEP))


def nearest(midi: int) -> int:
    """The recorded note a key plays, pitched to it: as the SoundFont maps them, and as piano.gd does."""
    return min(HIGHEST, max(LOWEST, LOWEST + STEP * round((midi - LOWEST) / STEP)))


def seconds_for(midi: int) -> float:
    return 3.5 if midi <= 45 else 3.0 if midi <= 69 else 2.5 if midi <= 87 else 2.0


# --- Reading the SoundFont (SoundFont 2.04: a RIFF file of chunks) ---

def _chunks(data: bytes, off: int, end: int):
    while off + 8 <= end:
        cid, size = struct.unpack_from('<4sI', data, off)
        yield cid.decode('latin1'), off + 8, size
        off += 8 + size + (size & 1)


def _text(b: bytes) -> str:
    return b.split(b'\0')[0].decode('latin1')


class SoundFont:
    """The parts of a SoundFont this needs: its info, its samples, and its instruments' zones."""

    def __init__(self, path: Path):
        data = path.read_bytes()
        if data[:4] != b'RIFF' or data[8:12] != b'sfbk':
            sys.exit(f'{path} is not a SoundFont')
        self.info, parts = {}, {}
        for cid, off, size in _chunks(data, 12, len(data)):
            if cid == 'LIST':
                for sub, soff, ssize in _chunks(data, off + 4, off + size):
                    parts[sub] = (soff, ssize)
                    if data[off:off + 4] == b'INFO':
                        self.info[sub] = _text(data[soff:soff + ssize])

        def table(name, fmt):
            off, size = parts[name]
            n = struct.calcsize(fmt)
            return [struct.unpack_from(fmt, data, off + i * n) for i in range(size // n)]

        off, size = parts['smpl']
        self.smpl = np.frombuffer(data, dtype='<i2', count=size // 2, offset=off) if np is not None else None
        # Each sample: name, start, end, loop start, loop end (frames into smpl), rate, root note, pitch
        # correction (cents), its other channel, and its type (1 mono, 2 right, 4 left).
        self.samples = [dict(zip(('name', 'start', 'end', 'loop_start', 'loop_end', 'rate', 'root', 'cents', 'link', 'type'),
                                 (_text(s[0]), *s[1:]))) for s in table('shdr', '<20sIIIIIBbHH')[:-1]]
        self.presets = [(_text(p[0]), p[1], p[2]) for p in table('phdr', '<20sHHHIII')[:-1]]
        insts = table('inst', '<20sH')
        bags, gens = table('ibag', '<HH'), table('igen', '<HH')
        self.instruments = {}
        for i in range(len(insts) - 1):
            zones = [self._zone(gens[bags[b][0]:bags[b + 1][0]]) for b in range(insts[i][1], insts[i + 1][1])]
            # A first zone with no sample is the instrument's defaults, which every other zone starts from.
            base = zones.pop(0) if zones and 'sample' not in zones[0] else {}
            self.instruments[_text(insts[i][0])] = [{**base, **z} for z in zones]

    @staticmethod
    def _zone(gens) -> dict:
        # The generators this needs, by their numbers in the SoundFont spec. Ranges are two bytes, low then
        # high; times are in timecents (2 ** (tc / 1200) seconds), levels in centibels.
        known = {43: 'keys', 44: 'velocity', 53: 'sample', 58: 'root', 17: 'pan', 48: 'attenuation',
                 33: 'delay', 34: 'attack', 35: 'hold', 36: 'decay', 37: 'sustain', 38: 'release', 54: 'loop'}
        z = {}
        for op, amount in gens:
            if op in (43, 44):
                z[known[op]] = (amount & 0xff, amount >> 8)
            elif op in (53, 54):
                z[known[op]] = amount
            elif op in known:
                z[known[op]] = struct.unpack('<h', struct.pack('<H', amount))[0]
        return z

    def channel(self, s: dict) -> np.ndarray:
        return self.smpl[s['start']:s['end']].astype(np.float64) / 32768.0


def describe(sf: SoundFont) -> None:
    for key, value in sf.info.items():
        print(f'{key}: {value}')
    print('presets:', sf.presets)
    print(f'{len(sf.samples)} samples:')
    for s in sf.samples:
        n, rate = s['end'] - s['start'], s['rate']
        print(f"  {s['name']:9s} root {s['root']:3d}  {rate} Hz  {n / rate:5.2f} s  loop {(s['loop_start'] - s['start']) / rate:5.2f}"
              f" to {(s['loop_end'] - s['start']) / rate:5.2f} s  {'left' if s['type'] == 4 else 'right' if s['type'] == 2 else 'mono'}")
    for name, zones in sf.instruments.items():
        print(f'instrument {name}: {len(zones)} zones')
        for z in zones:
            print(f"  keys {z.get('keys')} velocity {z.get('velocity')} {sf.samples[z['sample']]['name']:9s} root {z.get('root')}"
                  f" hold {z.get('hold')} decay {z.get('decay')} sustain {z.get('sustain')} release {z.get('release')}")


# --- Making the notes ---

def zones_for(sf: SoundFont) -> dict[int, list[dict]]:
    """The chosen strength's zones by root note: its left and right zone each."""
    out = {}
    for zones in sf.instruments.values():
        for z in zones:
            if z.get('velocity', (0, 127)) == VELOCITY:
                root = z.get('root', sf.samples[z['sample']]['root'])
                out.setdefault(root, []).append(z)
    if sorted(out) != recorded():
        sys.exit(f'expected notes {recorded()} at velocity {VELOCITY}, found {sorted(out)}')
    return out


def play(sf: SoundFont, z: dict, seconds: float) -> np.ndarray:
    """One channel of a zone as a SoundFont player plays it: the recording, then its loop again and again,
    under the zone's volume envelope (no delay or attack here; hold, then a steady fall in dB)."""
    s = sf.samples[z['sample']]
    x = sf.channel(s)
    a, b = s['loop_start'] - s['start'], s['loop_end'] - s['start']
    n = int(seconds * s['rate'])
    if z.get('loop', 0) & 1:
        reps = max(0, math.ceil((n - b) / (b - a)))
        x = np.concatenate([x[:b]] + [x[a:b]] * reps)
    x = np.pad(x[:n], (0, max(0, n - len(x))))
    t = np.arange(n) / s['rate']
    hold = 2 ** (z.get('hold', -12000) / 1200)
    decay = 2 ** (z.get('decay', -12000) / 1200)
    fall = z.get('sustain', 0) / 10   # dB the decay falls through, in its decay time
    db = -fall * np.clip((t - hold) / decay, 0, 1)
    return x * 10 ** (db / 20)


def cents_off(x: np.ndarray, midi: int) -> float:
    """How far a note is from its key's exact pitch, in cents (+ sharp). x starts at the strike.
    It takes the strongest of the note's first six partials and divides by its number: the fundamental from
    about A2 up, a higher partial in the bass, whose fundamental is weak. It listens from middle C up to the
    first 0.3 s, which is what the ear goes by (the top notes rise a little in pitch as they fade), and below
    it to the first second, which it needs to tell the bass's close partials apart. The window for the
    fundamental reaches a little past a semitone either way, so a note recorded a semitone out would still
    be found, and fail its test."""
    seg = x[int(0.01 * RATE):int((0.3 if midi >= 60 else 1.0) * RATE)]
    n = 16 * len(seg)
    spectrum = np.abs(np.fft.rfft(seg * np.hanning(len(seg)), n))
    hz = np.fft.rfftfreq(n, 1 / RATE)
    want = 440 * 2 ** ((midi - 69) / 12)
    best = (0.0, 0.0)   # (strength, cents)
    for k in range(1, 7):
        if k * want > RATE * 0.45:
            break
        width = 2 ** ((110 if k == 1 else 60) / 1200)   # partials above the first: well short of the next one
        near = np.nonzero((hz > k * want / width) & (hz < k * want * width))[0]
        i = near[np.argmax(spectrum[near])]
        a, b, c = np.log(spectrum[i - 1:i + 2] + 1e-30)
        f = hz[i] + 0.5 * (a - c) / (a - 2 * b + c) * (hz[1] - hz[0])   # between bins, from the peak's shape
        if spectrum[i] > best[0]:
            best = (spectrum[i], 1200 * math.log2(f / k / want))
    return best[1]


def retune(x: np.ndarray, cents: float, n: int) -> np.ndarray:
    """n samples of x played cents higher (or lower, if negative), as a slower or faster tape would: the
    note gets a touch longer or shorter too. Band-limited (windowed sinc), so the high notes stay clean."""
    rate = 2 ** (cents / 1200)   # input samples read per output sample
    cut = min(1.0, 1.0 / rate)   # reading faster: filter out what would fold back over the top
    taps = np.arange(-31, 33)
    xp = np.pad(x, (32, 32 + int(n * rate) + 64))
    out = np.empty(n)
    for s in range(0, n, 16384):   # in blocks, to keep memory small
        pos = np.arange(s, min(n, s + 16384)) * rate
        whole = np.floor(pos).astype(int)
        t = taps[None, :] - (pos - whole)[:, None]   # each tap's distance from the point read
        w = cut * np.sinc(cut * t) * (0.5 + 0.5 * np.cos(np.pi * np.clip(t / 32, -1, 1)))
        out[s:s + len(pos)] = np.sum(xp[whole[:, None] + taps[None, :] + 32] * w, axis=1)
    return out


def note(sf: SoundFont, zones: list[dict], seconds: float, midi: int) -> np.ndarray:
    """A mono note, ready to level: both channels mixed, the silence before the strike cut, tuned to its
    key, the end faded."""
    x = np.mean([play(sf, z, seconds * 1.1 + 0.2) for z in zones], axis=0)
    loud = np.nonzero(np.abs(x) > np.max(np.abs(x)) * 10 ** (-40 / 20))[0]
    first = max(0, loud[0] - int(RATE * 0.002))
    # Some recordings are out of tune with their keys: C8 is nearly a semitone sharp, A7 a third of one,
    # and the lowest notes are about a fifth of one flat. Each note is moved onto its key's exact pitch.
    x = retune(x[first:], -cents_off(x[first:], midi), int(RATE * seconds))
    x[:int(RATE * 0.001)] *= np.linspace(0, 1, int(RATE * 0.001))
    fade = int(RATE * min(1.2, seconds * 0.4))
    x[-fade:] *= np.cos(np.linspace(0, math.pi / 2, fade)) ** 2   # a gentle curve, not a straight line
    return x


def encode(x: np.ndarray, path: Path) -> None:
    """Mono Ogg Vorbis at 48 kHz. No tags, so the file is the same every run."""
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(RATE), '-ac', '1', '-i', '-',
                    '-c:a', 'libvorbis', '-q:a', str(QUALITY), '-map_metadata', '-1', '-fflags', '+bitexact',
                    '-flags:a', '+bitexact', str(path)], input=x.astype(np.float32).tobytes(), check=True)


def main(path: Path) -> None:
    if np is None:
        sys.exit('needs numpy')
    import kenney_sounds   # its loudness and true peak, so the piano is measured as the other sounds are
    sf = SoundFont(path)
    if any(s['rate'] != RATE for s in sf.samples):
        sys.exit(f'expected every sample at {RATE} Hz')
    notes = {root: note(sf, zones, seconds_for(root), root) for root, zones in zones_for(sf).items()}
    # Even them out: some recordings were struck harder than their neighbours (middle C is about 6 dB
    # louder than the A below it), so a scale would jump. Each note goes onto a smooth curve fitted
    # across the keyboard, which keeps the piano's own balance of low and high.
    roots = sorted(notes)
    measured = [kenney_sounds.loudness(notes[r]) for r in roots]
    curve = np.polyval(np.polyfit(roots, measured, 2), roots)
    for r, got, want in zip(roots, measured, curve):
        notes[r] = notes[r] * 10 ** ((want - got) / 20)
    ref = np.mean([kenney_sounds.loudness(kenney_sounds.decode(SOUNDS / f'{n}.ogg')) for n in kenney_sounds.REFERENCE])
    gain = 10 ** ((ref + LEVEL - kenney_sounds.loudness(notes[60])) / 20)
    for _ in range(5):   # one gain for all: turned down until every saved note's true peak is under -1 dBFS
        peaks = {}
        for root, x in notes.items():
            encode(x * gain, SOUNDS / f'{name_of(root)}.ogg')
            peaks[root] = kenney_sounds.true_peak(SOUNDS / f'{name_of(root)}.ogg')
        worst = max(peaks.values())
        if worst <= PEAK:
            break
        gain *= PEAK / worst * 0.995
    else:
        sys.exit('the notes\' peaks would not stay under -1 dBFS')
    total = 0
    for root, x in notes.items():
        f = SOUNDS / f'{name_of(root)}.ogg'
        total += f.stat().st_size
        print(f'{f.name:14s} {len(x) / RATE:4.1f} s  {kenney_sounds.loudness(x * gain) - ref:+5.1f} dB'
              f'  peak {20 * math.log10(peaks[root]):5.1f} dBFS  {f.stat().st_size / 1024:4.0f} KB')
    print(f'{len(notes)} notes, {total / 1024 / 1024:.2f} MB, all turned {20 * math.log10(gain):+.1f} dB')


if __name__ == '__main__':
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    if len(args) != 1:
        sys.exit(__doc__)
    if '--list' in sys.argv:
        describe(SoundFont(Path(args[0])))
    else:
        main(Path(args[0]))
