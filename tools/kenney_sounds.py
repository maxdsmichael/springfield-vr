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
  is the loudest 50 ms, weighted as the ear hears it (ITU-R BS.1770).
- No peak goes above -1 dBFS, measured in the saved file and between its samples too (true peak), so
  nothing clips however it is decoded. A very sharp sound is turned down until it fits, so it ends up a
  little quieter than its level.
- The landing sounds themselves (land_wood.ogg and the rest, and their other takes) are Kenney's
  recordings as they are, only mixed down to mono and turned down as far as their peaks need: all of a
  material's takes by the same amount, so they stay as loud as each other as recorded.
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
PEAK = 10 ** (-1.1 / 20)   # just under -1 dBFS: no file's true peak may go above this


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
    """A piano's low strings humming an untidy chord for a moment after its lid slams. Kenney has no piano,
    so this is the tails of three low notes of the house's real piano (A2, D sharp 3 and F sharp 3, cut by
    tools/salamander_notes.py, which must run first): from 0.4 s in, past the hammers, so the strings only
    hum, as when they are shaken rather than struck."""
    t = np.arange(int(RATE * seconds)) / RATE
    tails = [decode(SOUNDS / f'{name}.ogg', start=0.4)[:len(t)] for name in ('piano_a2', 'piano_ds3', 'piano_fs3')]
    hum = sum(np.pad(x, (0, len(t) - len(x))) for x in tails)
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
    # The door meeting its frame and the latch snapping home. Three full-length takes keep the wood's
    # resonance and the latch bolt's catch (door.gd scales loudness for a soft vs firm shut).
    'door_latch': (-3, [
        [Layer('rpg/doorClose_4', 0.08, 0.56, fade_out=0.06)],
        [Layer('rpg/doorClose_2', 0.00, 0.48, fade_out=0.06)],
        [Layer('rpg/doorClose_1', 0.11, 0.48, fade_out=0.06)],
    ]),
    # Turning a shut door's knob: the spindle and latch bolt drawing out of the strike plate.
    'door_unlatch': (-8, [
        [Layer('rpg/doorOpen_1', 0.06, 0.34, fade_out=0.05)],
        [Layer('rpg/doorOpen_2', 0.12, 0.38, fade_out=0.05)],
    ]),
    # A door swung hard into its frame: heavy wood thud, frame shudder, and latch snap.
    'door_slam': (1, [
        [Layer('rpg/doorClose_3', 0.00, 0.62, fade_out=0.08), Layer('impact/impactWood_heavy_001', at=0.008, db=-2),
         Layer('rpg/metalLatch', 0.03, 0.14, at=0.045, db=-8)],
        [Layer('rpg/doorClose_1', 0.11, 0.50, pitch=0.88, fade_out=0.08), Layer('impact/impactWood_heavy_003', at=0.006, db=-2),
         Layer('rpg/metalLatch', 0.03, 0.14, at=0.040, db=-8)],
    ]),
    # A locked door's knob tried: two metal clacks, a little lower than recorded for a heavier knob.
    'door_rattle': (-4, [[Layer('rpg/metalClick', 0.07, 0.38, pitch=0.85)]]),
    # Rapping knuckles on a wooden door panel: three hollow-panel wood takes so repeated knocks vary naturally.
    'door_knock': (-2, [
        [Layer('impact/impactWood_medium_001', 0.0, 0.18, fade_out=0.04),
         Layer('impact/impactPlank_medium_000', 0.0, 0.22, at=0.005, db=-6, pitch=1.08, fade_out=0.05)],
        [Layer('impact/impactWood_medium_002', 0.0, 0.18, fade_out=0.04),
         Layer('impact/impactPlank_medium_002', 0.0, 0.22, at=0.005, db=-6, pitch=1.04, fade_out=0.05)],
        [Layer('impact/impactWood_medium_004', 0.0, 0.18, fade_out=0.04),
         Layer('impact/impactPlank_medium_003', 0.0, 0.22, at=0.004, db=-6, pitch=1.12, fade_out=0.05)],
    ]),
    # The thumb-turn reaching its stop, the TV's channel knob, the phone's cradle: a chunky click.
    'knob_chunk': (-4, [[Layer('ui/switch_003', 0.0, 0.10, fade_out=0.01)]]),
    # A small switch or knob: wall switches, the record player, the TV's power knob, the fridge door.
    'knob_click': (-6, [[Layer('ui/switch_002', 0.0, 0.09, fade_out=0.01)]]),
    'lamp_click': (-6, [[Layer('ui/switch_002', 0.0, 0.22, fade_out=0.01)]]),   # click-clack
    # Ticks are cut from RPG Audio's metalClick (a real latch: a dull clack at 0.09 s, a bright one at 0.27 s)
    # and metalLatch (one bright snap at 0.04 s). Interface Sounds' click_002 to click_004 are made blips.
    'spin_click': (-8, [[Layer('rpg/metalClick', 0.266, 0.31, fade_in=0.001, fade_out=0.015)]]),   # the gym wheel's ratchet
    # Drawers and sliding doors (lib/interact/slide.gd): a soft knock at the end of the run, and a wooden
    # bump with a small catch going home.
    'slide_knock': (-4, [
        [Layer('impact/impactWood_light_002', 0.0, 0.15)],
        [Layer('impact/impactWood_light_004', 0.0, 0.15)],
    ]),
    'slide_shut': (-2, [
        [Layer('impact/impactWood_medium_002'), Layer('rpg/metalLatch', 0.038, 0.08, at=0.02, db=-8, fade_in=0.001, fade_out=0.015)],
        [Layer('impact/impactWood_medium_004'), Layer('rpg/metalLatch', 0.038, 0.08, at=0.025, db=-8, pitch=0.9, fade_in=0.001, fade_out=0.015)],
    ]),
    # The toaster: a sheet-metal lever clacking into its catch; then a spring snap/carriage pop, and a clear timer bell ding.
    'toaster_down': (-4, [[Layer('impact/impactTin_medium_002'), Layer('rpg/metalClick', 0.07, 0.20, db=-4)]]),
    'toaster_pop': (-3, [[Layer('rpg/metalLatch', 0.03, 0.24, db=-2),
                          Layer('impact/impactTin_medium_002', 0.0, 0.16, at=0.006, db=-4)]]),
    'toaster_ding': (-2, [[Layer('impact/impactBell_heavy_001', 0.0, 1.74, pitch=1.45, fade_out=0.25),
                           Layer('ui/glass_001', 0.0, 0.45, at=0.003, db=-9, pitch=1.15)]]),
    # The kitchen microwave finishing its run (a clean timer bell ping), and a bottle cap pried off glass.
    'microwave_ding': (-2, [[Layer('rpg/metalClick', 0.266, 0.31, db=-12),
                             Layer('impact/impactBell_heavy_001', 0.0, 1.65, at=0.008, db=0, pitch=3.35, fade_out=0.18)]]),
    'bottle_pop': (-3, [[Layer('impact/impactGlass_light_001', 0.0, 0.14, pitch=1.25, db=-4),
                         Layer('rpg/metalLatch', 0.035, 0.11, at=0.006, pitch=1.45, db=-2),
                         Layer('ui/open_002', 0.0, 0.12, at=0.012, db=-6)]]),
    # The basement: the washer lid or dryer door shutting (sheet metal and a catch), a drum's soft tick.
    'laundry_shut': (0, [[Layer('impact/impactTin_medium_000'), Layer('rpg/metalLatch', at=0.015, db=-10)]]),
    'laundry_drum': (-14, [[Layer('rpg/metalClick', 0.084, 0.15, pitch=0.9, fade_in=0.001, fade_out=0.03)]]),
    # The bathrooms' mirror cabinet: the magnet catch letting go, and the door caught shut with the
    # bottles inside chinking.
    'mirror_cabinet_open': (-10, [[Layer('ui/switch_006', 0.0, 0.08)]]),
    'mirror_cabinet_shut': (-4, [[Layer('impact/impactWood_light_000'), Layer('rpg/metalLatch', db=-8),
                                  Layer('ui/glass_002', at=0.025, db=-16), Layer('ui/glass_006', at=0.06, db=-16)]]),
    # Metal rings sliding along the shower rod, played about three times a second while they move.
    'shower_curtain_rings': (-6, [[Layer('rpg/drawKnife3', 0.08, 0.38, fade_out=0.05), Layer('rpg/beltHandle1', db=-8)]]),
    # The dining room: the dimmer's detent, the chandelier's glass drops, the hutch doors shutting.
    'dimmer_click': (-10, [[Layer('rpg/metalClick', 0.266, 0.30, pitch=1.3, fade_in=0.001, fade_out=0.012)]]),
    'chandelier_jingle': (-4, [
        [Layer('ui/glass_001'), Layer('ui/glass_002', at=0.06, db=-2.5, pitch=1.2),
         Layer('ui/glass_003', at=0.14, db=-5, pitch=1.35), Layer('ui/glass_005', at=0.23, db=-7.5, pitch=1.1),
         Layer('ui/glass_006', at=0.36, db=-10, pitch=1.5)],
        [Layer('ui/glass_003'), Layer('ui/glass_006', at=0.05, db=-2.5, pitch=1.3),
         Layer('ui/glass_001', at=0.12, db=-5, pitch=1.45), Layer('ui/glass_002', at=0.21, db=-7.5, pitch=1.15),
         Layer('ui/glass_005', at=0.33, db=-10, pitch=1.25)],
    ]),
    'hutch_glass_shut': (-3, [[Layer('impact/impactWood_light_002'), Layer('ui/glass_002', at=0.012, db=-8)]]),
    'hutch_door_shut': (-3, [[Layer('impact/impactWood_medium_003'),
                              Layer('rpg/metalClick', 0.266, 0.31, at=0.03, db=-8, fade_in=0.001, fade_out=0.015)]]),
    # The garage door landing on the floor (a deep thud, the panels clanking), stopping at the top,
    # and the locking tape measure's spring ticks, steel-blade zip and final tang CHUNK.
    'garage_door_thud': (2, [[Layer('impact/impactPlank_medium_001', 0.0, 0.30, fade_out=0.06),
                              Layer('impact/impactMetal_heavy_001', at=0.01, db=-4)]]),
    'garage_door_clunk': (0, [[Layer('impact/impactMetal_heavy_002'), Layer('rpg/metalLatch', at=0.25, db=-12)]]),
    'tape_tick': (-11, [[Layer('rpg/metalClick', 0.266, 0.295, pitch=1.45, fade_in=0.001, fade_out=0.010)]]),
    'tape_zip': (-7, [[Layer('rpg/drawKnife3', 0.06, 0.34, pitch=1.25, fade_in=0.004, fade_out=0.03)]]),
    'tape_chunk': (0, [[Layer('impact/impactGeneric_light_000', 0.0, 0.14, pitch=0.88, db=0),
                        Layer('rpg/metalLatch', 0.035, 0.14, at=0.003, pitch=0.95, db=-1),
                        Layer('impact/impactMetal_light_001', 0.0, 0.16, at=0.006, pitch=1.1, db=-3, fade_out=0.05)]]),
    'hose_rewind': (-4, [[Layer('rpg/beltHandle1', 0.0, 0.45, pitch=0.92, fade_out=0.06),
                          Layer('rpg/clothBelt2', 0.0, 0.50, at=0.08, db=-3, pitch=0.88, fade_out=0.08),
                          Layer('impact/impactSoft_medium_001', 0.0, 0.22, at=0.26, db=-5)]]),
    'vice_grip': (-2, [[Layer('impact/impactMetal_medium_003', 0.0, 0.20, pitch=0.86, fade_out=0.05),
                        Layer('rpg/metalClick', 0.084, 0.15, at=0.012, db=-3, pitch=0.82),
                        Layer('impact/impactWood_light_003', 0.0, 0.12, at=0.004, db=-6)]]),
    # The TV room's slot-loading VCR pulling a VHS cassette in, dropping onto the reel spindles, and ejecting it.
    'vcr_insert': (-4, [[Layer('impact/impactGeneric_light_001', 0.0, 0.10, pitch=0.95),
                         Layer('rpg/beltHandle2', 0.02, 0.42, at=0.03, db=-3, pitch=1.18, fade_out=0.06),
                         Layer('rpg/drawKnife2', 0.06, 0.34, at=0.05, db=-8, pitch=0.85, fade_out=0.05)]]),
    'vcr_eject': (-3, [[Layer('rpg/metalLatch', 0.035, 0.12, db=-3, pitch=1.08),
                        Layer('rpg/beltHandle1', 0.02, 0.38, at=0.025, db=-2, pitch=1.22, fade_out=0.05),
                        Layer('impact/impactGeneric_light_003', 0.0, 0.12, at=0.26, db=-4)]]),
    'vcr_latch': (-2, [[Layer('impact/impactGeneric_light_000', 0.0, 0.12, pitch=0.84),
                        Layer('rpg/metalLatch', 0.03, 0.16, at=0.018, db=-1, pitch=0.92),
                        Layer('rpg/metalClick', 0.266, 0.31, at=0.065, db=-5, pitch=1.05)]]),
    # The half bath: a toilet seat clacking down onto porcelain, and the paper roll rustling.
    'toilet_clack': (-2, [[Layer('impact/impactGeneric_light_001'), Layer('impact/impactGlass_heavy_000', db=-8)]]),
    'paper_rustle': (-10, [[Layer('rpg/bookFlip3')]]),
    # Lisa's room: a book slid out of the shelf (a soft rub, the nearest Kenney has), pushed home, the globe.
    'lisa_book_slide': (-8, [[Layer('rpg/cloth4', 0.0, 0.25, pitch=0.9, fade_out=0.05)]]),
    'lisa_book_shelve': (-4, [[Layer('rpg/bookPlace2')]]),
    'lisa_globe_tick': (-12, [[Layer('impact/impactGeneric_light_001', 0.0, 0.04, pitch=1.3, fade_in=0.001, fade_out=0.015)]]),
    # The living room: the piano's lid slamming (a real wooden knock, then the real piano's strings), the clock.
    'piano_lid_shut': (0, [[Layer('impact/impactWood_heavy_003'), Layer('strings', at=0.005, db=-7, fade_out=0.3)]]),
    'mantel_clock_tick': (-4, [[Layer('rpg/metalLatch', 0.038, 0.07, pitch=1.15, fade_in=0.001, fade_out=0.012)]]),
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

# The landing sounds (lib/matter.gd), kept as Kenney recorded them: only mixed down to mono, and turned down
# as far as the loudest peak among a material's takes needs, all its takes alike. The first recording is
# <name>.ogg, the others <name>_take2.ogg and so on. Everything above is levelled against the first takes
# of glass, metal, plastic and wood as recorded, before that turning down.
LANDINGS = {
    'land_glass': (0, ['impactGlass_light_000', 'impactGlass_light_001', 'impactGlass_light_002']),
    'land_metal': (0, ['impactMetal_light_002', 'impactMetal_light_001', 'impactMetal_light_004']),
    'land_plastic': (0, ['impactGeneric_light_000', 'impactGeneric_light_003', 'impactGeneric_light_004']),
    'land_soft': (-6, ['impactSoft_medium_000', 'impactSoft_medium_002', 'impactSoft_medium_003']),
    'land_wood': (0, ['impactWood_medium_000', 'impactWood_medium_001', 'impactWood_medium_003']),
}
REFERENCE = ('land_glass', 'land_metal', 'land_plastic', 'land_wood')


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


def true_peak(path: Path) -> float:
    """A saved file's peak, read at 192 kHz so the peaks between its samples count too (as ITU-R BS.1770's
    true peak does), and after the codec, which can add a little."""
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', str(path), '-ac', '1', '-af', 'aresample=192000',
                          '-f', 'f32le', '-'], capture_output=True, check=True).stdout
    return float(np.max(np.abs(np.frombuffer(raw, dtype=np.float32))))


def save_under_peak(x: np.ndarray, path: Path) -> float:
    """Saves x, turned down as far as needed for the file's true peak to stay under PEAK. Returns how far
    it was turned down (1.0: not at all)."""
    gain = min(1.0, PEAK / max(np.max(np.abs(x)), 1e-9))
    for _ in range(5):
        save(x * gain, path)
        peak = true_peak(path)
        if peak <= PEAK:
            return gain
        gain *= PEAK / peak * 0.995   # a hair more, so the codec's own rounding can't tip it back over
    sys.exit(f'{path.name}: its peak would not stay under -1 dBFS')


def name_of(name: str, n: int, suffix: str) -> str:
    return f'{name}{suffix}' if n == 1 else f'{name}_take{n}{suffix}'


def main(packs: Path) -> None:
    if np is None:
        sys.exit('needs numpy: pip install numpy')
    missing = [p for p in PACKS.values() if not (packs / p / 'Audio').is_dir()]
    if missing:
        sys.exit(f'{packs} should hold the unzipped packs {", ".join(missing)}, each with an Audio folder')
    landings = {name: [decode(packs / PACKS['impact'] / 'Audio' / f'{file}.ogg') * 10 ** (db / 20) for file in files]
                for name, (db, files) in LANDINGS.items()}
    # The level everything is set against: the landing sounds' first takes, as Kenney recorded them.
    ref = np.mean([loudness(landings[name][0]) for name in REFERENCE])
    print(f'landing sounds: {ref:.1f} dB')
    for name, takes in landings.items():
        # Each take on its own first, to find how far the loudest needs turning down; then all by that much.
        gain = min(save_under_peak(x, SOUNDS / name_of(name, n, '.ogg')) for n, x in enumerate(takes, 1))
        for n, x in enumerate(takes, 1):
            got = gain * save_under_peak(x * gain, SOUNDS / name_of(name, n, '.ogg'))
            print(f'{name_of(name, n, ".ogg"):28s} {len(x) / RATE:5.2f} s  {loudness(x * got) - ref:+5.1f} dB  ({20 * math.log10(got):+.1f} dB for its peak)')
    for name, (level, takes) in RECIPES.items():
        for n, layers in enumerate(takes, 1):
            x = take(packs, layers)
            x *= 10 ** ((ref + level - loudness(x)) / 20)
            got = save_under_peak(x, SOUNDS / name_of(name, n, '.wav'))
            print(f'{name_of(name, n, ".wav"):28s} {len(x) / RATE:5.2f} s  {loudness(x * got) - ref:+5.1f} dB'
                  + (f'  (turned down {-20 * math.log10(got):.1f} dB for its peak)' if got < 1 else ''))


if __name__ == '__main__':
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(Path(sys.argv[1]))
