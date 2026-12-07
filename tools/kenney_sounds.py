"""Cuts the house's recorded sound effects from three free sound packs by Kenney, and writes them into
godot/sounds under the names the game already plays. Where each one came from is in godot/sounds/CREDITS.md.

    python tools/kenney_sounds.py <folder>

<folder> holds the three packs from kenney.nl, unzipped: rpg-audio/, impact-sounds/ and interface-sounds/
(each with an Audio/ folder of .ogg files). They are CC0, so anyone may use them; the packs themselves are
not in the repo, only the sounds cut from them. Needs ffmpeg on the PATH and numpy.

What it does to each sound, so you can change one and run it again:
- Every layer is cut from one recording (start and end in seconds of the recording), mixed down to mono,
  played slower or faster if it has a `pitch` (0.9 is a little lower and longer, as a tape played slow),
  faded in and out so it starts and stops without a click, and brought to its own peak before its `db`.
- The layers of a take are mixed, each starting `at` seconds in. Silence before and after is trimmed.
- The whole take is set to a loudness `level` decibels above or below the landing sounds (land_wood and
  the rest, as Kenney recorded them), so a door shutting is no louder than a plate landing. Loudness here
  is the loudest 50 ms, weighted as the ear hears it (ITU-R BS.1770). No peak goes above -1 dBFS.
- A sound with more than one take gets <name>.wav, then <name>_take2.wav and so on. Sounds.play picks one
  at random each time (godot/lib/sounds.gd), so a door doesn't make exactly the same noise every time.

Sounds that are still made from scratch are in tools/make_sounds.py and tools/sounds/; each one replaced
here is marked `replaced(...)` there, so running those scripts can't write over it.
"""
import math
import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path

try:
    import numpy as np
except ImportError:   # the tests read the recipes below without it
    np = None

RATE = 48000          # worked on at this rate
OUT_RATE = 44100      # and saved at this one
SOUNDS = Path(__file__).resolve().parent.parent / 'godot' / 'sounds'
PACKS = {'rpg': 'rpg-audio', 'impact': 'impact-sounds', 'ui': 'interface-sounds'}
PEAK = 10 ** (-1 / 20)   # -1 dBFS, room for the resampling to 44.1 kHz


@dataclass
class Layer:
    file: str              # 'rpg/creak1': pack, then the recording's name without .ogg
    start: float = 0.0     # seconds into the recording
    end: float = 0.0       # 0: to its end
    at: float = 0.0        # seconds into the take
    db: float = 0.0        # loudness against the take's other layers, each at its own peak
    pitch: float = 1.0
    fade_in: float = 0.003
    fade_out: float = 0.02


def strings(seconds: float) -> np.ndarray:
    """A piano's low strings humming an untidy chord for a moment after its lid slams, as in
    tools/sounds/living-room.py's thud(). Kenney has no piano, so this part stays made from scratch."""
    t = np.arange(int(RATE * seconds)) / RATE
    hum = sum(np.sin(2 * np.pi * p * t) for p in (98.0, 146.8, 185.0, 233.1))
    return hum * np.exp(-t * 2.2) * np.minimum(1.0, t / 0.014)


# name: (level in dB against the landing sounds, [take, ...]), each take a list of layers.
# The game turns some of these down again as it plays them (`loud` in Sounds.play); the levels allow for it.
RECIPES = {
    # Doors (lib/interact/door.gd). The creak plays once each time a door swings fast, at -4 dB: a short,
    # dry hinge creak, rising and falling. Three takes from two recordings, played a little slow so the
    # wood sounds heavier than Kenney's squeaky originals.
    'door_creak': (-7, [
        [Layer('rpg/creak1', 0.14, 0.62, pitch=0.9, fade_in=0.02, fade_out=0.06)],
        [Layer('rpg/creak2', 0.30, 0.80, pitch=0.85, fade_in=0.02, fade_out=0.06)],
        [Layer('rpg/creak1', 0.32, 0.64, pitch=0.8, fade_in=0.02, fade_out=0.06)],
    ]),
    # The door meeting its frame and the latch snapping home. The game plays it at full volume however
    # gently the door shuts, so it sits a little under a landing.
    'door_latch': (-3, [
        [Layer('rpg/doorClose_4', 0.09, 0.50, fade_out=0.05)],
        [Layer('rpg/doorClose_2', 0.01, 0.26, fade_out=0.04)],
    ]),
    # A locked door's knob tried: two metal clacks, a little lower than recorded for a heavier knob.
    'door_rattle': (-4, [[Layer('rpg/metalClick', 0.07, 0.38, pitch=0.85)]]),
    # The thumb-turn reaching its stop, the TV's channel knob, the phone's cradle: a chunky click.
    'knob_chunk': (-4, [[Layer('ui/switch_003', 0.0, 0.10, fade_out=0.01)]]),
    # A small switch or knob: wall switches, the record player, the TV's power knob, the fridge door.
    'knob_click': (-6, [[Layer('ui/switch_002', 0.0, 0.09, fade_out=0.01)]]),
    'lamp_click': (-6, [[Layer('ui/switch_002', 0.0, 0.22, fade_out=0.01)]]),   # click-clack
    'spin_click': (-8, [[Layer('ui/click_003')]]),   # the gym wheel's ratchet tick
    # Drawers and sliding doors (lib/interact/slide.gd): a soft knock at the end of the run, and a wooden
    # bump with a small catch going home.
    'slide_knock': (-4, [
        [Layer('impact/impactWood_light_002', 0.0, 0.15)],
        [Layer('impact/impactWood_light_004', 0.0, 0.15)],
    ]),
    'slide_shut': (-2, [
        [Layer('impact/impactWood_medium_002'), Layer('ui/click_003', at=0.02, db=-8)],
        [Layer('impact/impactWood_medium_004'), Layer('ui/click_003', at=0.025, db=-8, pitch=0.9)],
    ]),
    # The toaster: a sheet-metal lever clacking into its catch; then a spring snap and a ding.
    'toaster_down': (-4, [[Layer('impact/impactTin_medium_002'), Layer('rpg/metalClick', 0.07, 0.20, db=-4)]]),
    'toaster_pop': (-2, [[Layer('rpg/metalLatch', 0.03, 0.26), Layer('impact/impactMetal_light_003', at=0.03, db=-4)]]),
    # The basement: the washer lid or dryer door shutting (sheet metal and a catch), a drum's soft tick.
    'laundry_shut': (0, [[Layer('impact/impactTin_medium_000'), Layer('rpg/metalLatch', at=0.015, db=-10)]]),
    'laundry_drum': (-14, [[Layer('ui/click_002')]]),
    # The bathrooms' mirror cabinet: the magnet catch letting go, and the door caught shut with the
    # bottles inside chinking.
    'mirror_cabinet_open': (-10, [[Layer('ui/switch_006', 0.0, 0.08)]]),
    'mirror_cabinet_shut': (-4, [[Layer('impact/impactWood_light_000'), Layer('rpg/metalLatch', db=-8),
                                  Layer('ui/glass_002', at=0.025, db=-16), Layer('ui/glass_006', at=0.06, db=-16)]]),
    # Metal rings sliding along the shower rod, played about three times a second while they move.
    'shower_curtain_rings': (-6, [[Layer('rpg/drawKnife3', 0.08, 0.38, fade_out=0.05), Layer('rpg/beltHandle1', db=-8)]]),
    # The dining room: the dimmer's detent, the chandelier's glass drops, the hutch doors shutting.
    'dimmer_click': (-10, [[Layer('ui/click_004')]]),
    'chandelier_jingle': (-4, [
        [Layer('ui/glass_001'), Layer('ui/glass_002', at=0.06, db=-2.5, pitch=1.2),
         Layer('ui/glass_003', at=0.14, db=-5, pitch=1.35), Layer('ui/glass_005', at=0.23, db=-7.5, pitch=1.1),
         Layer('ui/glass_006', at=0.36, db=-10, pitch=1.5)],
        [Layer('ui/glass_003'), Layer('ui/glass_006', at=0.05, db=-2.5, pitch=1.3),
         Layer('ui/glass_001', at=0.12, db=-5, pitch=1.45), Layer('ui/glass_002', at=0.21, db=-7.5, pitch=1.15),
         Layer('ui/glass_005', at=0.33, db=-10, pitch=1.25)],
    ]),
    'hutch_glass_shut': (-3, [[Layer('impact/impactWood_light_002'), Layer('ui/glass_002', at=0.012, db=-8)]]),
    'hutch_door_shut': (-3, [[Layer('impact/impactWood_medium_003'), Layer('ui/click_003', at=0.03, db=-8)]]),
    # The garage door landing on the floor (a deep thud, the panels clanking), and stopping at the top.
    'garage_door_thud': (2, [[Layer('impact/impactPlank_medium_001', 0.0, 0.30, fade_out=0.06),
                              Layer('impact/impactMetal_heavy_001', at=0.01, db=-4)]]),
    'garage_door_clunk': (0, [[Layer('impact/impactMetal_heavy_002'), Layer('rpg/metalLatch', at=0.25, db=-12)]]),
    # The half bath: a toilet seat clacking down onto porcelain, and the paper roll rustling.
    'toilet_clack': (-2, [[Layer('impact/impactGeneric_light_001'), Layer('impact/impactGlass_heavy_000', db=-8)]]),
    'paper_rustle': (-10, [[Layer('rpg/bookFlip3')]]),
    # Lisa's room: a book slid out of the shelf (a soft rub, the nearest Kenney has), pushed home, the globe.
    'lisa_book_slide': (-8, [[Layer('rpg/cloth4', 0.0, 0.25, pitch=0.9, fade_out=0.05)]]),
    'lisa_book_shelve': (-4, [[Layer('rpg/bookPlace2')]]),
    'lisa_globe_tick': (-12, [[Layer('ui/click_002')]]),
    # The living room: the piano's lid slamming (a real wooden knock, the strings still made), the clock.
    'piano_lid_shut': (0, [[Layer('impact/impactWood_heavy_003'), Layer('strings', at=0.005, db=-10, fade_out=0.3)]]),
    'mantel_clock_tick': (-4, [[Layer('ui/click_003')]]),
    # The bedroom's clock radio: its plastic snooze bar clicking down.
    'alarm_clock_click': (-4, [[Layer('ui/switch_007', 0.0, 0.09, fade_out=0.01)]]),
    # The rumpus room: the punching bag (three takes: it is hit again and again), the toy box.
    'punching_bag_thump': (-1, [
        [Layer('impact/impactPunch_heavy_002', fade_out=0.08)],
        [Layer('impact/impactPunch_heavy_000', fade_out=0.08)],
        [Layer('impact/impactPunch_heavy_003', fade_out=0.08)],
    ]),
    'toy_box_creak': (-6, [[Layer('rpg/creak3', 0.04, 0.32, fade_out=0.04)]]),
    'toy_box_shut': (-1, [[Layer('impact/impactWood_medium_000'), Layer('impact/impactGeneric_light_003', at=0.04, db=-10)]]),
    # Bart's toy chest: a lower creak than the rumpus room's box, and a heavier lid with toys rattling.
    'toy_chest_creak': (-6, [[Layer('rpg/creak2', 0.0, 0.30, fade_out=0.04)]]),
    'toy_chest_thud': (0, [[Layer('impact/impactWood_heavy_002'), Layer('impact/impactWood_light_001', at=0.04, db=-8),
                            Layer('impact/impactGeneric_light_002', at=0.09, db=-8)]]),
    # The upstairs hall: a picture frame tapping the wall, then a softer bounce.
    'picture_knock': (-2, [[Layer('impact/impactWood_light_000'), Layer('impact/impactWood_light_003', at=0.07, db=-7)]]),
    # The big bathroom: the bath's chrome drain lever.
    'drain_lever': (-3, [[Layer('impact/impactMetal_medium_001'), Layer('rpg/metalClick', 0.07, 0.20, db=-6)]]),
}

# More takes of the landing sounds, kept as Kenney recorded them (only mixed down to mono), as the first
# takes always were. Each name's first take, <name>.ogg, is left as it is.
LANDING_TAKES = {
    'land_glass': (0, ['impactGlass_light_001', 'impactGlass_light_002']),
    'land_metal': (0, ['impactMetal_light_001', 'impactMetal_light_004']),
    'land_plastic': (0, ['impactGeneric_light_003', 'impactGeneric_light_004']),
    'land_soft': (-6, ['impactSoft_medium_002', 'impactSoft_medium_003']),
    'land_wood': (0, ['impactWood_medium_001', 'impactWood_medium_003']),
}


def decode(path: Path, start=0.0, end=0.0, pitch=1.0) -> np.ndarray:
    """A recording, or a stretch of it, as mono floats at RATE, played at `pitch`. Floats, so Kenney's
    files that peak above full scale aren't clipped."""
    trim = f'atrim=start={start}' + (f':end={end}' if end else '')
    chain = f'aresample={RATE},aformat=channel_layouts=mono,{trim},asetpts=PTS-STARTPTS'
    if pitch != 1.0:
        chain += f',asetrate={RATE * pitch:.0f},aresample={RATE}'
    chain += ',highpass=f=50'   # no rumble: it can't be heard on the headset and only eats loudness
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', str(path), '-af', chain, '-f', 'f32le', '-'],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32).astype(np.float64)


def biquad(x: np.ndarray, b, a) -> np.ndarray:
    y = np.zeros_like(x)
    x1 = x2 = y1 = y2 = 0.0
    for i, s in enumerate(x):
        out = b[0] * s + b[1] * x1 + b[2] * x2 - a[1] * y1 - a[2] * y2
        x2, x1, y2, y1 = x1, s, y1, out
        y[i] = out
    return y


def loudness(x: np.ndarray) -> float:
    """The loudest 50 ms, in dB, K-weighted as ITU-R BS.1770 does (its filters at 48 kHz): low thuds
    count for less than bright clicks, as the ear hears them."""
    k = biquad(x, (1.53512485958697, -2.69169618940638, 1.19839281085285), (1, -1.69065929318241, 0.73248077421585))
    k = biquad(k, (1.0, -2.0, 1.0), (1, -1.99004745483398, 0.99007225036621))
    win, hop = int(RATE * 0.05), int(RATE * 0.01)
    k = np.concatenate([k, np.zeros(win)])
    best = max(np.mean(k[i:i + win] ** 2) for i in range(0, len(k) - win, hop))
    return 10 * math.log10(max(best, 1e-12))


def fades(x: np.ndarray, fade_in: float, fade_out: float) -> np.ndarray:
    x = x.copy()
    n_in, n_out = min(len(x), int(RATE * fade_in)), min(len(x), int(RATE * fade_out))
    if n_in:
        x[:n_in] *= np.linspace(0, 1, n_in)
    if n_out:
        x[-n_out:] *= np.linspace(1, 0, n_out) ** 2   # a curve dies away more naturally than a line
    return x


def layer(packs: Path, part: Layer) -> np.ndarray:
    if part.file == 'strings':
        x = strings(1.4)
    else:
        pack, name = part.file.split('/')
        x = decode(packs / PACKS[pack] / 'Audio' / f'{name}.ogg', part.start, part.end, part.pitch)
    x = fades(x, part.fade_in, part.fade_out)
    return x / max(np.max(np.abs(x)), 1e-9) * 10 ** (part.db / 20)


def trim(x: np.ndarray) -> np.ndarray:
    """No silence before the sound starts or after it has died away (below -60 dB of its peak)."""
    loud = np.nonzero(np.abs(x) > np.max(np.abs(x)) * 10 ** (-60 / 20))[0]
    first = max(0, loud[0] - int(RATE * 0.002))
    return fades(x[first:loud[-1] + 1], 0.001, 0.005)


def take(packs: Path, layers: list[Layer]) -> np.ndarray:
    parts = [(int(RATE * p.at), layer(packs, p)) for p in layers]
    out = np.zeros(max(start + len(x) for start, x in parts))
    for start, x in parts:
        out[start:start + len(x)] += x
    return trim(out)


def save(x: np.ndarray, path: Path) -> None:
    """Mono, 44.1 kHz: 16-bit .wav, or Ogg Vorbis for an .ogg. No tags, so the file is the same every run."""
    codec = ['-c:a', 'libvorbis', '-q:a', '5'] if path.suffix == '.ogg' else ['-c:a', 'pcm_s16le']
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(RATE), '-ac', '1', '-i', '-',
                    '-ar', str(OUT_RATE), *codec, '-map_metadata', '-1', '-fflags', '+bitexact',
                    '-flags:a', '+bitexact', str(path)], input=x.astype(np.float32).tobytes(), check=True)


def main(packs: Path) -> None:
    if np is None:
        sys.exit('needs numpy: pip install numpy')
    missing = [p for p in PACKS.values() if not (packs / p / 'Audio').is_dir()]
    if missing:
        sys.exit(f'{packs} should hold the unzipped packs {", ".join(missing)}, each with an Audio folder')
    # The level everything is set against: the landing sounds, as Kenney recorded them.
    ref = np.mean([loudness(decode(SOUNDS / f'land_{m}.ogg')) for m in ('glass', 'metal', 'plastic', 'wood')])
    print(f'landing sounds: {ref:.1f} dB')
    for name, (level, takes) in RECIPES.items():
        for n, layers in enumerate(takes, 1):
            x = take(packs, layers)
            x *= 10 ** ((ref + level - loudness(x)) / 20)
            capped = np.max(np.abs(x)) > PEAK
            if capped:
                x *= PEAK / np.max(np.abs(x))
            path = SOUNDS / (f'{name}.wav' if n == 1 else f'{name}_take{n}.wav')
            save(x, path)
            print(f'{path.name:28s} {len(x) / RATE:5.2f} s  {loudness(x) - ref:+5.1f} dB' + ('  (held to -1 dBFS peak)' if capped else ''))
    for name, (db, files) in LANDING_TAKES.items():
        for n, file in enumerate(files, 2):
            x = decode(packs / PACKS['impact'] / 'Audio' / f'{file}.ogg') * 10 ** (db / 20)
            save(x, SOUNDS / f'{name}_take{n}.ogg')
            print(f'{name}_take{n}.ogg')


if __name__ == '__main__':
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(Path(sys.argv[1]))
