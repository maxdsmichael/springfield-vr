"""Listen for faults a meter can find. Run python tools/sound_check.py [--all | --json].

Nothing is changed. NumPy and FFmpeg are the same tools used to prepare the
recordings. A warning is a place to listen, never permission to edit a sound.
"""
import argparse
import ast
from collections import defaultdict
import json
import math
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import wave

import numpy as np


ROOT = Path(__file__).resolve().parents[1]


def db(amplitude):
    return 20 * math.log10(max(1e-7, float(amplitude)))


def rms(samples):
    return math.sqrt(float(np.mean(np.square(samples), dtype=np.float64)))


def windows(samples, width):
    """Power in non-overlapping windows, including the last short one."""
    start = np.arange(0, len(samples), width)
    power = np.mean(samples * samples, axis=1)
    return np.add.reduceat(power, start, dtype=np.float64) / np.minimum(width, len(samples) - start)


def waveform(x, rate):
    # 2 ms is short enough for a tap. Ignore tiny Vorbis pre-echo and the
    # recording's noise floor. Use the loudest 2 ms as the reference.
    width = max(1, round(rate * .002))
    short = windows(x, width)
    gate = max(short.max() * 10 ** -3.5, 10 ** -5.5)
    heard = np.flatnonzero(short >= gate)
    delay = min(len(x), int(heard[0]) * width) if heard.size else len(x)
    rail = (x >= 32767 / 32768) | (x <= -1)
    flat = rail[:-2] & rail[1:-1] & rail[2:]
    tail = x[-max(1, round(rate * .005)):]
    # Compare the loud part of each take. Silence after a hit, including a
    # long quiet reverb tail, shouldn't make it look like a softer strike.
    blocks = windows(x, max(1, round(rate * .05)))
    active = blocks[blocks >= blocks.max() * .01]
    # A short low thump can have a nonzero mean. A sustained DC bias
    # should have the same sign in at least four fifths of the clip.
    means = x.mean(axis=0, dtype=np.float64)
    fifths = np.array([s.mean(axis=0) for s in np.array_split(x, min(5, len(x)))])
    persistent = np.any((fifths * np.sign(means) > .0025).mean(axis=0) >= .8)
    return dict(persistent=bool(persistent), seconds=len(x) / rate, delay_ms=delay * 1000 / rate, silent=not heard.size,
                active_db=db(math.sqrt(float(active.mean()))), peak_db=db(abs(x).max()),
                clips=int(rail.sum()), flat=bool(flat.any()),
                offset_db=db(abs(means).max()),
                end_db=db(abs(x[-1]).max()), tail_db=db(rms(tail)))


def loop_metrics(x, rate, start=0, end=None):
    """Use sample frames, with an exclusive end. Don't cancel opposite channels."""
    end = len(x) if end is None else end
    if not 0 <= start < end <= len(x) or end - start < 3:
        raise ValueError(f'bad loop [{start},{end}) for {len(x)} frames')
    part = x[start:end]
    n = len(part)
    side = min(n // 2, max(1, round(rate * .05)))
    gap = part[0] - part[-1]
    # A steep wave can naturally travel far in one sample. Measure both
    # the join and the change of slope against ordinary steps in this clip.
    steps = np.diff(part, axis=0)
    slope = gap - .5 * (steps[0] + steps[-1])
    reference = np.percentile(abs(steps), 99.9, axis=0)
    shape = np.maximum(abs(gap), abs(slope)) / np.maximum(reference, 1e-5)
    width = min(n, max(1, round(rate * .5)))
    power = windows(part, width)
    # Include an entire window ending at the seam instead of comparing a
    # stray fraction of a second with complete half-second windows.
    if n % width:
        power[-1] = rms(part[-width:]) ** 2
    levels = 10 * np.log10(np.maximum(power, 1e-14))
    return dict(start=start, end=end, rate=rate, seconds=n/rate,
                jump_db=db(abs(gap).max()), slope_db=db(abs(slope).max()),
                shape=float(shape.max()), edge_db=db(rms(part[:side])) - db(rms(part[-side:])),
                median_db=float(np.median(levels)), levels_db=levels.tolist())


def held_region(x, rate):
    """Can a one-shot sustain a horn without a conspicuous repeated attack?

    Match 40 ms of waveform centred on potential joins at least 100 ms apart.
    Check the second position at sample resolution, since even a one-sample
    shift can make an otherwise smooth join click. Don't match two silences.
    """
    width = round(rate * .04)
    gap = round(rate * .1)
    best = dict(correlation=0., first_ms=None, second_ms=None)
    if len(x) < width + gap:
        return best
    y = x.astype(np.float64)
    energy = np.r_[0., np.cumsum(np.sum(y*y, axis=1))]
    power = energy[width:] - energy[:-width]
    floor = max(power.max() * .1, 1e-9)
    size = 1 << (len(y) + width - 2).bit_length()
    spectrum = np.fft.rfft(y, n=size, axis=0)
    ratio = 10 ** .1  # power ratio at 1 dB
    for a in range(0, len(power)-gap, max(1, round(rate * .005))):
        if power[a] < floor:
            continue
        b = np.flatnonzero((power[a+gap:] >= max(floor, power[a]/ratio))
                           & (power[a+gap:] <= power[a]*ratio)) + a + gap
        if not b.size:
            continue
        kernel = np.fft.rfft(y[a:a+width], n=size, axis=0)
        dots = np.fft.irfft((spectrum * kernel.conj()).sum(axis=1), n=size)
        match = dots[b] / np.sqrt(power[a] * power[b])
        j = int(match.argmax())
        if match[j] > best['correlation']:
            best = dict(correlation=float(match[j]), first_ms=(a+width/2)*1000/rate,
                        second_ms=(int(b[j])+width/2)*1000/rate)
    return best


def read_wav(path):
    with wave.open(str(path), 'rb') as f:
        width, rate, channels = f.getsampwidth(), f.getframerate(), f.getnchannels()
        if width != 2:
            raise ValueError(f'{width * 8}-bit WAV needs a different decoder')
        raw = f.readframes(f.getnframes())
        if len(raw) != f.getnframes() * channels * width:
            raise ValueError('truncated WAV')
    return np.frombuffer(raw, '<i2').reshape(-1, channels).astype(np.float32) / 32768., rate


def recordings(paths, skipped):
    """Decode a few Oggs per FFmpeg process, preserving channels and overs."""
    oggs = []
    for path in paths:
        if path.suffix == '.ogg':
            oggs.append(path)
            continue
        try:
            x, rate = read_wav(path)
        except (wave.Error, OSError, ValueError, EOFError) as err:
            skipped[path.name] = str(err)
            continue
        yield path, x, rate
    ffmpeg = shutil.which('ffmpeg')
    if not ffmpeg:
        skipped.update({p.name: 'FFmpeg missing from PATH' for p in oggs})
        return
    with tempfile.TemporaryDirectory() as folder:
        for i in range(0, len(oggs), 12):
            yield from decode_batch(oggs[i:i+12], Path(folder), ffmpeg, skipped)


def vorbis_frames(path, samples):
    """Keep the actual playing interval of a single Vorbis stream.

    On short files FFmpeg can trim the first overlap from both ends. For
    pool_roll that loses the last 128 frames and manufactures a loud pop.
    Ask the native decoder for both overlaps, remove the initial half-block
    once and stop at the final Ogg granule or the last available sample.
    """
    data = path.read_bytes()
    header = data.index(b'\x01vorbis')
    channels, rate = struct.unpack_from('<BI', data, header + 11)
    block_sizes, = struct.unpack_from('B', data, header + 28)
    first = (1 << (block_sizes & 15)) // 2
    page = data.rindex(b'OggS')
    flags, count = struct.unpack_from('<Bq', data, page + 5)
    if not flags & 4 or count <= 0 or not channels or not rate:
        raise ValueError('invalid Vorbis header or missing last page')
    pcm = samples.reshape(-1, channels)[first:first+count]
    if not len(pcm) or not np.isfinite(pcm).all():
        raise ValueError('invalid PCM')
    return pcm, rate


def decode_batch(batch, folder, ffmpeg, skipped):
    cmd = [ffmpeg, '-nostdin', '-loglevel', 'error', '-xerror', '-y']
    raw = [folder / (p.stem + '.pcm') for p in batch]
    for p in batch:
        cmd += ['-c:a', 'vorbis', '-flags2', '+skip_manual', '-i', str(p)]
    for i, out in enumerate(raw):
        cmd += ['-map', f'{i}:a:0', '-c:a', 'pcm_f32le', '-f', 'f32le', str(out)]
    if subprocess.run(cmd, stderr=subprocess.PIPE).returncode:
        if len(batch) == 1:
            skipped[batch[0].name] = 'FFmpeg could not decode the recording'
        else:
            for p in batch:
                yield from decode_batch([p], folder, ffmpeg, skipped)
        return
    for p, out in zip(batch, raw):
        try:
            x, rate = vorbis_frames(p, np.fromfile(out, '<f4'))
        except (ValueError, struct.error) as err:
            skipped[p.name] = str(err)
            continue
        yield p, x, rate


# The game has just a few ways to choose a sound by name. Keep them explicit.
# Don't count filenames in the credits, tests or comments as playback.
CALL = re.compile(r'\bSounds\.(play(?:\.bind)?|note|takes|stream|looping)\(\s*([^,)\n]+)')
RESOURCE = re.compile(r'res://sounds/([\w-]+)\.(?:wav|ogg)\b')
QUOTED = re.compile(r'["\'](\w+)["\']')


def constant(code, name):
    """Read the simple lists and dictionaries shared with the game. No eval."""
    match = re.search(r'\bconst\s+' + name + r'\s*:?=\s*(\[[^\]]*]|\{[^}]*\}|[\d.]+)', code)
    if not match:
        raise ValueError(f'cannot read {name}')
    return ast.literal_eval(match[1])


def choices(code, pattern):
    return set(re.findall(pattern, code))


def spec_cues(root):
    cues = defaultdict(set)

    def visit(value):
        if isinstance(value, list):
            for item in value:
                visit(item)
        elif isinstance(value, dict):
            if value.get('behaviour') == 'laundry':
                cues['laundry'].add(value['name'] + '_run')
            if value.get('behaviour') == 'squeaky':
                cues['squeaky'].add(value['name'].replace(' ', '_') + '_squeak')
            spin = value.get('spin')
            if isinstance(spin, dict) and spin.get('click'):
                cues['spin'].add(spin['click'])
            for item in value.values():
                visit(item)
    for path in sorted((root / 'rooms').glob('*/spec.json')):
        visit(json.loads(path.read_text(encoding='utf-8')))
    return cues


def runtime_cues(scripts, specs):
    """Follow the dynamic calls, including the names constructed from room specs."""
    names = defaultdict(set, specs)
    material = scripts.get('lib/matter.gd', '')
    land = {'land_' + s for s in choices(material, r'"sound":\s*"(\w+)"')}
    # The target can choose a contact cue directly. Only things that ring
    # force their own material into that choice. The 'land_' fallback is
    # broader, and an explicit impact or break cue is a different call.
    contacts = material.partition('static func contact_cue')[2].partition('static func knock_on')[0]
    names['door'] = choices(contacts, r'return\s*"(\w+)"') - {'land_'}
    names['impact'] = choices(material, r'"impact":\s*"(\w+)"')
    names['break'] = choices(material, r'"break_cue":\s*"(\w+)"')
    for row in material.splitlines():
        sounds = choices(row, r'"sound":\s*"(\w+)"')
        if '"rings": true' in row:
            names['door'].update('land_' + s for s in sounds)
        if '"breaks"' in row and '"break_cue"' not in row:
            names['break'].update('break_' + s for s in sounds)
    names['carried'] = names['door'] | land
    names['matter'] = (names['carried'] | names['impact']
                       | choices(material, r'\bcue\s*=\s*"(\w+)"')
                       | choices(scripts.get('lib/interact/carried.gd', ''), r'\bcue\s*=\s*"(\w+)"'))
    for file, code in scripts.items():
        stem = Path(file).stem
        names['seat'] |= choices(code, r'\.place_sound\s*=\s*"(\w+)"')
        names['slide'] |= choices(code, r'\bshut_sound\s*:?=\s*"(\w+)"')
        if stem == 'piano':
            note = constant(code, 'NOTE_NAMES')
            for n in range(constant(code, 'LOWEST_NOTE'), constant(code, 'HIGHEST_NOTE')+1,
                           constant(code, 'NOTE_STEP')):
                names[stem].add(f'piano_{note[n % 12]}{n//12 - 1}')
        elif stem == 'water':
            names[stem].update(constant(code, 'LEVELS'))
        elif stem == 'weather_sounds':
            names[stem].update(constant(code, 'BEDS'))
            names['surfaces'] = set(constant(code, 'SURFACES')) - {'rain_side'}
        elif stem == 'hum':
            names[stem] |= choices(code, r'\["(\w+)",\s*Vector3')
        elif stem == 'runoff':
            names[stem].update(constant(code, 'VOICES'))
        elif file == 'lib/pool/audio.gd':
            m = re.search(r'for key: String in (\[.*\]):', code)
            names[stem].update('pool_' + key for key in ast.literal_eval(m[1]))
        elif stem in ('puddle_wakes', 'barbecue'):
            for match in re.finditer(r'for cue in (\[.*\]):\s*Sounds\.takes\(cue\)', code):
                names[stem].update(ast.literal_eval(match[1]))
        elif stem == 'door_chime':
            names[stem].update(constant(code, 'NOTES'))
        elif stem in ('knob', 'garage_door', 'hutch'):
            names[stem] |= choices(code, r'(?:const TICK := |_stop\(|_sounds\(hinge, )"(\w+)"')
        elif stem in ('console', 'bop_bag', 'marges_car', 'vcr'):
            for line in code.splitlines():
                if re.search(r'\b(?:sound|cue|take|sfx|latch_sfx|clunk)\s*:?=\s*"', line):
                    names[stem].update(QUOTED.findall(line))
    return names


def take_names(cue, library):
    """Mirror Sounds.takes, including its preference for _1 and stop at the first gap."""
    if cue == 'pan_clang':
        return take_names('land_sheet_metal', library)[:3]
    numbered = cue + '_1' in library
    result = []
    for i in range(1, len(library)+1):
        name = f'{cue}_{i}' if numbered else (cue if i == 1 else f'{cue}_take{i}')
        if name not in library:
            break
        result.append(name)
    return result


def scripts_at(root):
    scripts = {}
    game = root / 'godot'
    for folder, dirs, names in os.walk(game):
        dirs[:] = sorted(set(dirs) - {'tests', 'addons', '.godot', 'generated', 'android', 'media'})
        for name in sorted(names):
            p = Path(folder) / name
            if p.suffix in {'.gd', '.tscn', '.tres'}:
                scripts[p.relative_to(game).as_posix()] = re.sub(r'(?m)#.*$', '', p.read_text(encoding='utf8'))
    return scripts


def references(scripts, specs, library):
    dynamic = runtime_cues(scripts, specs)
    used, loops, missing = defaultdict(set), defaultdict(set), defaultdict(set)
    groups, unresolved, calls = {}, [], []

    def require(name, site, method='file'):
        if method == 'file':
            found = [name] if name in library else []
        elif method in ('stream', 'looping'):
            found = [name] if name in library else take_names(name, library)[:1]
        else:
            found = take_names(name, library)
            if len(found) > 1 and name != 'pan_clang':
                groups[name] = found
        if not found:
            missing[name].add(site)
        for key in found:
            used[key].add(site)
            if method == 'looping':
                loops[key].add(site)

    for path, code in scripts.items():
        stem = Path(path).stem
        for i, line in enumerate(code.splitlines(), 1):
            site = f'godot/{path}:{i}'
            # A stream already looped by another component can be shared.
            if 'Water._loops.' in line:
                for name in choices(line, r'Water\._loops\.(\w+)'):
                    require(name, site, 'looping')
            if '.weather.sound.players[cue].stream' in line:
                for name in choices(code, r'cue = "(\w+)"'):
                    require(name, site, 'looping')
            for name in RESOURCE.findall(line):
                require(name, site)
                # A resource can be made a loop later (the telephone dial tone).
                target = re.search(r'(\w+)(?::\s*\w+)?\s*:?=\s*(?:pre)?load\(', line)
                if target:
                    toggle = re.search(r'\b' + target[1] +
                                       r'\.(?:loop_mode\s*=\s*AudioStreamWAV\.LOOP_FORWARD|loop\s*=\s*true)', code)
                    if toggle:
                        row = code.count('\n', 0, toggle.start()) + 1
                        require(name, f'godot/{path}:{row}', 'looping')
            if 'res://sounds/key_%s.wav' in line:
                for key in constant(code, 'KEYS'):
                    require('key_' + key, site)
            if 'res://sounds/organ_" + bank' in line:
                for bank in constant(code, 'BANKS'):
                    require('organ_' + bank, site, 'looping')
                for cue in choices(code, r'_load_pcm\("(\w+)"\)'):
                    require('organ_' + cue, site, 'looping' if cue == 'blower' else 'file')
            if 'finished.connect' in line and '_beeps.play()' in line:
                for name in choices(code, r'_beeps.stream = Sounds.stream\("(\w+)"\)'):
                    require(name, site, 'looping')
            for match in CALL.finditer(line):
                method, expr = match.groups()
                names = set()
                if QUOTED.match(expr) and not re.search(r'["\']\s*[+%]', expr):
                    names.update(choices(expr, r'(?:^|else\s+)["\'](\w+)["\']'))
                if stem == 'weather_sounds' and 'else cue' in expr:
                    names.update(dynamic['surfaces'])
                elif stem == 'carried' and expr.startswith('kind.get'):
                    names = dynamic['break']
                elif stem == 'carried' and expr == 'kind.impact':
                    names = dynamic['impact']
                elif stem == 'carried' and expr.startswith('cue if'):
                    names = dynamic['carried'] | dynamic['seat']
                elif not names:
                    names.update(dynamic[stem])
                if stem == 'vcr' and expr in ('sfx', 'latch_sfx', 'clunk'):
                    motion_cues = {'vcr_insert', 'vcr_eject', 'tape_zip'}
                    names = names & motion_cues if expr == 'sfx' else names - motion_cues
                if not names:
                    unresolved.append(f'{site} {expr}')
                for name in sorted(names):
                    require(name, site, method)
                if method in ('play', 'play.bind', 'note'):
                    calls.append((path, i, expr, sorted(names)))
    # A missing middle take silences all the later ones.
    for name in sorted(library):
        match = re.fullmatch(r'(.+?)_(take)?([2-9]|\d{2,})', name)
        if match and name not in used and not name.startswith('key_'):
            cue, tag, index = match.groups()
            expected = f'{cue}_{tag or ""}{int(index)-1}'
            if expected not in library and not (tag and index == '2' and cue in library):
                missing[cue if tag and index == '2' else expected].add(f'before {name}')
    return used, loops, missing, groups, unresolved, calls


def loop_ranges(scripts):
    """Read the actual playback regions, including every pipe in a packed bank."""
    regions = {}
    code = scripts.get('town/organ/wind.gd')
    if code:
        points = scripts['town/organ/loops.gd']
        ends = ast.literal_eval(points.split('const END :=', 1)[1].strip())
        size = constant(code, 'BODY') + int(re.search(r'FRAMES := BODY \+ (\d+)', code)[1])
        start = int(re.search(r'body.loop_begin = (\d+)', code)[1])
        for bank, offsets in zip(constant(code, 'BANKS'), ends):
            regions['organ_' + bank] = [(size*i+start, size*i+end) for i, end in enumerate(offsets)]
        regions['organ_blower'] = [(int(re.search(r'motor.loop_begin = (\d+)', code)[1]), None)]
    return regions


def offsets_in_seconds(scripts):
    offsets = {}
    if 'lib/basement_sump.gd' in scripts:
        offsets['sump_motor'] = constant(scripts['lib/basement_sump.gd'], 'MOTOR_START')
    if 'behaviours/scorchbug.gd' in scripts:
        offsets['scorchbug_roar'] = float(re.search(
            r'loop\.loop_offset = ([\d.]+)', scripts['behaviours/scorchbug.gd'])[1])
    return offsets


# A position copied at trigger time can be right for a contact and wrong for a
# motor or voice. Classify by what emits the sound, not whether the script uses
# global_position. Keep the complete call list for checking either judgement.
SOURCES = {
    'coffee_maker': 'portable coffee brewer', 'grill_lighter': 'lighter tip', 'house_keys': 'loose key ring',
    'lantern': 'portable lamp', 'lighter_fluid': 'pouring bottle',
    'lipstick': 'handheld tube', 'mobile': 'spinning mobile',
    'punching_bag': 'swinging bag', 'bop_bag': 'swaying target',
    'revolver': 'handheld revolver', 'rubber_duck': 'floating or squeezed duck',
    'saxophone': 'instrument bell', 'shower_curtain': 'sliding rings',
    'slingshot': 'fork or pouch', 'soap_bar': 'slipping bar',
    'soda_can': 'open can', 'spray_bottle': 'sprayer',
    'squeaky': 'loose toy', 'tape_measure': 'tape housing',
    'umbrella': 'umbrella', 'remote_control': 'remote',
    'water_cooler': 'jug if lifted', 'snow_hand': 'snow in the hand',
    'player': 'hand leaving the heat', 'chandelier': 'swaying chandelier',
    'beanbag': 'settling bag', 'wall_picture': 'swinging frame',
}
# Parts can be in motion, but the sound may belong at the original hinge,
# switch or impact. A location review is not a recommendation to move it.
CHECK_PART = {
    'barbecue': 'grill if carried, flame may stay at ignition',
    'air_vent': 'vent or screw coming loose', 'bookcase': 'book sliding out',
    'bottle': 'cap or glass', 'carried': 'object landing or breaking',
    'matter': 'impact on a moving object', 'door': 'knob and door arc',
    'grandfather_clock': 'moving weight', 'car_dashboard': 'glove box',
    'fridge': 'opening door', 'furnace': 'opening hatch',
    'hutch': 'hinged panel', 'microwave': 'door or latch',
    'mirror_cabinet': 'cabinet door', 'mittens': 'mitten leaving the hook',
    'marges_car': 'moving panel or a car if driven',
    'paper_roll': 'moving paper', 'record_player': 'arm or cover',
    'slide': 'drawer or sliding part', 'spin': 'ratchet on a movable part',
    'tactile_props': 'hinged prop or wheel', 'tissue_box': 'pulled tissue',
    'toaster': 'lever', 'toy_box': 'lid', 'toy_chest': 'lid',
    'window_sash': 'sash', 'bay_window': 'window', 'register': 'drawer',
    'swing': 'shop door', 'entrances': 'door or bell', 'garden_hose': 'nozzle',
    'workbench': 'drill or vice', 'yard_tools': 'scoop', 'snow_play': 'scoop',
    'knob': 'knob on movable equipment', 'door_knocker': 'knocker',
    'car_radio': 'car if driven', 'car_washer': 'cap or car if driven',
    'lamp': 'switch if the lamp is carried', 'toilet_cistern': 'changing water level',
    'valve': 'nozzle', 'vessel': 'draining container', 'toilet': 'lid or seat',
}


def motion(calls):
    for path, line, expr, _ in calls:
        stem = Path(path).stem
        part = SOURCES.get(stem)
        if stem == 'lighter_fluid' and 'ignite' in expr:
            part = None  # the flame at the point of ignition
        what = CHECK_PART.get(stem)
        if stem == 'garden_hose' and 'rewind' in expr:
            what = None
        if stem == 'microwave' and not any(k in expr for k in ('_open', '_shut')):
            what = None
        if stem == 'register' and 'till_key' in expr:
            what = None
        if stem == 'grandfather_clock' and 'dong' in expr:
            what = None
        if stem == 'toilet' and 'clack' not in expr:
            what = None
        if stem == 'snow_play' and 'scoop' not in expr:
            what = None
        yield dict(site=f'godot/{path}:{line}', cue=expr,
                   kind='moving' if part else 'review' if what else 'fixed',
                   source=part or what or 'fixture or event position')


# Varying weather, fire and water are expected to move around more than a
# steady motor. Keep the level data even for deliberate on/off cadences.
AMBIENCE = ('wind_', 'suburb_', 'rain_', 'water_', 'fire_', 'leaf_burn',
            'sump_inflow', 'pour_', 'slush_pour', 'crickets')
HOLD = {'car_horn'}  # design requirement: can we hold this existing one-shot?


def inspect_loop(name, m):
    """Yield priority, reason and measurement. Keep values unrounded for tests."""
    if m['shape'] > 1.5 and max(m['jump_db'], m['slope_db']) > -55:
        yield 95, 'seam', (f"step {m['jump_db']:.1f} dBFS, slope residual {m['slope_db']:.1f} "
                           f"dBFS, {m['shape']:.2f}x ordinary steep steps")
    if name == 'alarm_clock_buzz':
        return  # a deliberate rest between beeps, restarted by the finished signal
    variable = name.startswith(AMBIENCE)
    if abs(m['edge_db']) > (9 if variable else 4):
        yield 57, 'edge', f"first vs last 50 ms {m['edge_db']:+.1f} dB"
    dev = np.array(m['levels_db']) - m['median_db']
    for sign, label in [(-1, 'dip'), (1, 'swell')]:
        ids = np.flatnonzero(dev * sign > (12 if variable else 5))
        if not ids.size:
            continue
        runs = np.split(ids, np.flatnonzero(np.diff(ids) > 1)+1)
        for run in runs:
            start = max(0., min(run[0] * .5, m['seconds'] - .5))
            end = min((run[-1]+1) * .5, m['seconds'])
            peak = max(abs(dev[run]))
            priority = 36 if variable else 90 if end-start >= 1 or peak >= 8 else 60
            yield priority, label, (f"{start:.2f}-{end:.2f}s from loop start, "
                                    f"{min(abs(dev[run])):.1f}-{peak:.1f} dB from median")


def inspect_sound(name, m, single=True):
    if m['silent']:
        yield 98, 'silent', 'no 2 ms block above -55 dBFS'
    if m['clips']:
        yield 92 if m['flat'] else 62, 'rail', f"{m['clips']} full-scale samples, run of 3: {m['flat']}"
    if m['offset_db'] > -46:
        yield 70 if m['persistent'] else 24, 'offset', (
            f"mean {m['offset_db']:.1f} dBFS, " + ('persistent bias' if m['persistent'] else 'check transient'))
    if not single or m['silent']:
        return
    delay = m['delay_ms']
    if delay > 35:
        distant = name.startswith(('birds_', 'thunder_'))
        yield 22 if distant else 82 if delay >= 60 else 56, 'late', f'{delay:.1f} ms before onset'
    if m['end_db'] > -45 or (m['tail_db'] > -30 and m['end_db'] > -50):
        yield 76, 'tail', f"last sample {m['end_db']:.1f} dBFS, last 5 ms {m['tail_db']:.1f} dBFS"


def inspect_takes(levels):
    """Prefer a peer median. With two takes, can't tell which one is wrong."""
    if len(levels) < 2:
        return
    low, high = min(levels, key=levels.get), max(levels, key=levels.get)
    span = levels[high] - levels[low]
    if span <= 6:
        return
    middle = float(np.median(list(levels.values())))
    far = [f'{k} {v-middle:+.1f}' for k, v in levels.items() if abs(v-middle) > 6]
    text = f'{span:.1f} dB spread, {low} {levels[low]:.1f} to {high} {levels[high]:.1f} dBFS'
    if far:
        text += ', vs median ' + ', '.join(far) + ' dB'
    yield 77 if span > 9 else 52, 'takes', text


def scan(root=ROOT):
    directory = root / 'godot' / 'sounds'
    files = sorted(p for p in directory.iterdir() if p.suffix in ('.wav', '.ogg'))
    scripts = scripts_at(root)
    library = {p.stem: p for p in files}
    used, loops, missing, groups, unknown, calls = references(scripts, spec_cues(root), library)
    regions = loop_ranges(scripts)
    offsets = offsets_in_seconds(scripts)
    skipped, metrics, repeats, findings, holds = {}, {}, {}, [], {}

    def add(name, issues):
        for score, label, note in issues:
            findings.append(dict(score=score, file=name, issue=label, note=note))

    for name, sites in missing.items():
        add(name, [(65, 'missing', ', '.join(sorted(sites)))])
    for site in unknown:
        add(site, [(64, 'unresolved', 'review dynamic cue')])
    for file in files:
        sidecar = file.with_name(file.name + '.import')
        if sidecar.exists():
            config = sidecar.read_text(encoding='utf8')
            if re.search(r'(?m)^(?:loop=true|edit/loop_mode=2)$', config):
                loops[file.stem].add(sidecar.name)
    for path, x, rate in recordings(files, skipped):
        name = path.stem
        if name not in used:
            shadowed = name.split('_take')[0] + '_1' in library
            add(path.name, [(12, 'shadowed' if shadowed else 'no reference',
                              'numbered takes win' if shadowed else 'verify dynamic use by hand')])
        metrics[name] = waveform(x, rate)
        add(path.name, inspect_sound(name, metrics[name], name not in loops))
        if name == 'organ_stops' and 'town/organ/wind.gd' in scripts:
            # The register action cycles through four pieces of a single WAV.
            bank = scripts['town/organ/wind.gd']
            size = int(re.search(r'_cut\(action, data, i \* (\d+)', bank)[1])
            keys = []
            for first in range(0, len(x), size):
                key = f'{name}#{len(keys)+1}'
                keys.append(key)
                metrics[name].setdefault('sections', {})[key] = waveform(x[first:first+size], rate)
                add(key, inspect_sound(key, metrics[name]['sections'][key]))
            groups[name] = keys
        if name in HOLD:
            h = held_region(x, rate)
            power = windows(x, max(1, round(.02*rate)))
            h['strong_seconds'] = min(len(x)/rate, .02*int((power >= power.max()*.1).sum()))
            holds[name] = h
            if h['correlation'] < .97:
                add(path.name, [(89, 'hold', f"{h['strong_seconds']:.2f}s strong, best 40 ms "
                                             f"match {h['correlation']:.3f}, no steady repeat found")])
        if name in loops:
            start = round(rate * offsets.get(name, 0.))
            spans = regions.get(name, [(start, None)])
            for j, (a, b) in enumerate(spans):
                key = path.name if len(spans) == 1 else f'{path.name} pipe {j+1}'
                try:
                    repeats[key] = loop_metrics(x, rate, a, b)
                    add(key, inspect_loop(name, repeats[key]))
                except ValueError as err:
                    add(key, [(99, 'invalid loop', str(err))])

    for cue, family in groups.items():
        source = metrics.get(cue, {}).get('sections', metrics)
        levels = {k: source[k]['active_db'] for k in family if k in source}
        add(cue, inspect_takes(levels))
    findings.sort(key=lambda item: (-item['score'], item['issue'], item['file'], item['note']))
    return dict(files=len(files), measured=metrics, skipped=skipped, loops=repeats, holds=holds,
                uses={k: sorted(v) for k, v in used.items()}, groups=groups,
                findings=findings, positions=list(motion(calls)))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    view = parser.add_mutually_exclusive_group()
    view.add_argument('--json', action='store_true', help='full measurements and all call sites')
    view.add_argument('--all', action='store_true', help='also print levels and every positional call')
    args = parser.parse_args()
    result = scan()
    if args.json:
        print(json.dumps(result, indent=2, sort_keys=True, allow_nan=False))
    else:
        print(f"{len(result['measured'])}/{result['files']} recordings, {len(result['loops'])} loop "
              f"regions, {len(result['groups'])} take groups. Listen first to the top of this list.")
        for item in result['findings']:
            print(f"{item['issue']:13} {item['file']}: {item['note']}")
        if result['skipped']:
            for problem in sorted(set(result['skipped'].values())):
                n = list(result['skipped'].values()).count(problem)
                print(f'SKIP {n} recordings: {problem}. Use --json for names.')
        if args.all:
            for key, m in result['loops'].items():
                levels = ' '.join(f'{v:.1f}' for v in m['levels_db'])
                print(f"{key} [{m['start']},{m['end']}) step {m['jump_db']:.1f} dBFS "
                      f"shape {m['shape']:.2f}x edge {m['edge_db']:+.1f} dB. 0.5 s RMS dBFS {levels}")
        for row in result['positions']:
            if args.all or row['kind'] != 'fixed':
                print(f"{row['kind']:8} {row['site']} {row['cue']} ({row['source']})")
    return 2 if result['skipped'] else 0


if __name__ == '__main__':
    sys.exit(main())
