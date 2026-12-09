"""Puts your own episodes, music, VHS season covers and cut show clips on the Quest (or in your local PC VR user folder).

    python tools/media.py episodes S03E02 S04E12 ...        convert & push to Quest
    python tools/media.py episodes --pc S03E02 ...          convert & install for local PC VR
    python tools/media.py episodes --per-season 2 [--pc]    two random episodes from each of seasons 1-10
    python tools/media.py episodes --all [--pc]             every episode of seasons 1-10
    python tools/media.py pictures [game_or_dir] [--pc]     extract/copy wall pictures & posters to Quest or PC
    python tools/media.py music "<album folder>" [--pc]     one album from your music folder
    python tools/media.py vhs "<covers folder>" [--pc]      Season 1-10 VHS cover art (S01.jpg .. S10.png)

Folders come from local.json (tools/setup.py). Episodes are converted to the only video format Godot
plays, Ogg Theora (320x240 mono, ~45 MB per episode), cached in out/episodes. Needs ffmpeg on PATH.

Show clips (for easter eggs like the phone) are cut from your own episodes, so the repo never holds them:

    python tools/media.py clips [--pc | --no-push]          find, cut and copy every clip in rooms/*/clips.json
    python tools/media.py cue S02E08 4:31.5 20 ["Note"]     print & self-verify a new cue fingerprint
    python tools/media.py verify [room]                     verify rooms/*/clips.json against local episodes
"""
import base64
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import random
import re
import shutil
import struct
import subprocess
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from config import OUT, ROOMS, ROOT, adb, load_local  # noqa: E402
from episode_titles import parse_episode_code  # noqa: E402
import game_files  # noqa: E402
from validate import safe_name  # noqa: E402

QUEST = '/sdcard/Android/data/org.springfieldvr.app/files'   # must match godot/lib/media.gd
APP_NAME = 'Springfield VR'
EPISODE_CODE = re.compile(r'S(\d\d)E(\d\d)', re.I)
VIDEO_TYPES = ('.mkv', '.mp4', '.avi', '.m4v')
AUDIO_TYPES = ('.mp3', '.ogg', '.wav')
IMAGE_TYPES = ('.png', '.jpg', '.jpeg', '.webp')
VHS_SEASON = re.compile(r'(?:^|[^0-9A-Z])(?:S|SEASON[\s_-]*)0?(10|[1-9])(?=$|[^0-9])', re.I)
CUE_SECONDS = 8                   # how much of a clip's start its fingerprint covers
STEP = 4096 / 3 / 11025           # seconds between Chromaprint's fingerprint values (its default algorithm)
MATCH = 0.2                       # most bits that may differ for a match; copies of the same audio differ in
                                  # under 15%, unrelated audio in 30% or more
MARGIN_SECONDS = 5.0              # minimum separation for checking a second-best match for ambiguity
SPEEDS = (1.0, 23.976 / 25)       # as it is, then slowed back to film speed for PAL copies, which run 4% fast


def pc_userdata_dir() -> Path:
    """Matches Godot's OS.get_user_data_dir() for Springfield VR across Windows, macOS and Linux."""
    if sys.platform == 'win32':
        base = Path(os.environ.get('APPDATA', Path.home() / 'AppData' / 'Roaming'))
        return base / 'Godot' / 'app_userdata' / APP_NAME
    if sys.platform == 'darwin':
        return Path.home() / 'Library' / 'Application Support' / 'Godot' / 'app_userdata' / APP_NAME
    xdg = Path(os.environ.get('XDG_DATA_HOME', Path.home() / '.local' / 'share'))
    return xdg / 'godot' / 'app_userdata' / APP_NAME


def pop_flag(args: list[str], flag: str) -> tuple[bool, list[str]]:
    return (flag in args), [a for a in args if a != flag]


def folder(key: str) -> Path:
    path = load_local().get(key)
    if not path or not Path(path).is_dir():
        sys.exit(f'No {key} folder set. Run "python tools/setup.py".')
    return Path(path)


def run_adb(*args: str) -> str:
    result = subprocess.run([adb(), *args], stdin=subprocess.DEVNULL, capture_output=True, text=True)
    if result.returncode != 0:
        sys.exit(f'adb {" ".join(args)} failed: {result.stderr.strip()} (is the Quest plugged in and awake? '
                 f'Use --pc to install for local PC VR instead.)')
    return result.stdout


def pop_option(args: list[str], opt: str) -> tuple[str, list[str]]:
    if opt not in args:
        return '', args
    idx = args.index(opt)
    if idx + 1 >= len(args):
        sys.exit(f'{opt} expects a path')
    return args[idx + 1], args[:idx] + args[idx + 2:]


def convert(item: tuple[str, Path]) -> Path:
    code, source = item
    converted = OUT / 'episodes' / (code.upper() + '.ogv')
    if not converted.exists():
        partial = converted.with_suffix('.part.ogv')
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', str(source), '-map', '0:v:0', '-map', '0:a:0',
                        '-vf', r'crop=min(iw\,ih*4/3):ih,scale=320:240', '-pix_fmt', 'yuv420p',
                        '-c:v', 'libtheora', '-q:v', '3', '-c:a', 'libvorbis', '-q:a', '0', '-ac', '1', str(partial)],
                       check=True, stdin=subprocess.DEVNULL)
        partial.rename(converted)
    print('converted', converted.name, converted.stat().st_size // 2**20, 'MB', flush=True)
    return converted


def episode_files(explicit_dir: str = '') -> dict[str, Path]:
    ep_dir = Path(explicit_dir) if explicit_dir else folder('episodes')
    if not ep_dir.is_dir():
        sys.exit(f'No episodes folder at "{ep_dir}".')
    found: dict[str, Path] = {}
    for f in sorted(ep_dir.rglob('*')):
        if f.is_file() and f.suffix.lower() in VIDEO_TYPES:
            code = parse_episode_code(f)
            if code and code not in found:
                found[code] = f
    return found


def episodes(args: list[str]) -> None:
    to_pc, args = pop_flag(args, '--pc')
    ep_dir, args = pop_option(args, '--folder')
    found = episode_files(ep_dir)
    if args[:1] == ['--all']:
        wanted = [c for c in found if 1 <= int(EPISODE_CODE.search(c).group(1)) <= 10]
    elif args[:1] == ['--per-season']:
        wanted = []
        for season in range(1, 11):
            codes = [c for c in found if c.startswith('S%02d' % season)]
            wanted += random.sample(codes, min(int(args[1]), len(codes)))
    else:
        wanted = [a.upper() for a in args]
    if not wanted:
        sys.exit(__doc__)
    missing = [c for c in wanted if c not in found]
    if missing:
        sys.exit(f'not in your episodes folder: {", ".join(missing)}')
    (OUT / 'episodes').mkdir(parents=True, exist_ok=True)
    with ThreadPoolExecutor(6) as pool:
        files = list(pool.map(convert, [(c, found[c]) for c in sorted(wanted)]))
    if to_pc:
        dest = pc_userdata_dir() / 'episodes'
        dest.mkdir(parents=True, exist_ok=True)
        for f in files:
            shutil.copy2(f, dest / f.name)
        print(f'on PC ({dest}):', ' '.join(f.stem for f in files))
        return
    run_adb('shell', 'mkdir', '-p', QUEST + '/episodes')
    for f in files:
        run_adb('push', '--sync', str(f), f'{QUEST}/episodes/{f.name}')
    print('on the headset:', ' '.join(f.stem for f in files))


def music(args: list[str]) -> None:
    to_pc, args = pop_flag(args, '--pc')
    if not args:
        sys.exit(__doc__)
    album = folder('music') / args[0]
    if not album.is_dir():
        sys.exit(f'no album folder called "{args[0]}" in {album.parent}')
    tracks = [f for f in album.rglob('*') if f.suffix.lower() in AUDIO_TYPES]
    if to_pc:
        dest = pc_userdata_dir() / 'music' / album.name
        if dest.exists():
            shutil.rmtree(dest)
        shutil.copytree(album, dest)
        print(f'on PC ({dest}): {album.name}, {len(tracks)} tracks')
        return
    run_adb('shell', 'mkdir', '-p', f'{QUEST}/music')
    run_adb('push', str(album), f'{QUEST}/music/')
    print(f'on the headset: {album.name}, {len(tracks)} tracks')


def format_vhs_cover(source: Path, dest: Path) -> Path:
    """Formats a user-supplied season poster/slipcase image into a crisp 512x288 VHS label texture."""
    dest.parent.mkdir(parents=True, exist_ok=True)
    try:
        from PIL import Image, ImageOps
        with Image.open(source) as im:
            rgb = im.convert('RGB')
            # Fit cleanly onto a 512x288 (16:9 VHS top-face slipcase ratio) canvas without cropping key text:
            fitted = ImageOps.pad(rgb, (512, 288), color=(24, 22, 28))
            fitted.save(dest, format='PNG')
    except ImportError:
        shutil.copy2(source, dest)
    return dest


def vhs(args: list[str]) -> None:
    to_pc, args = pop_flag(args, '--pc')
    sources: list[Path] = []
    if args:
        for raw in args:
            p = Path(raw)
            if p.is_dir():
                sources.extend(sorted(f for f in p.iterdir() if f.is_file() and f.suffix.lower() in IMAGE_TYPES))
            elif p.is_file() and p.suffix.lower() in IMAGE_TYPES:
                sources.append(p)
            else:
                sys.exit(f'no VHS cover folder or image at "{raw}"')
    else:
        src_dir = folder('vhs')
        sources = sorted(f for f in src_dir.iterdir() if f.is_file() and f.suffix.lower() in IMAGE_TYPES)

    matched: dict[int, Path] = {}
    for f in sources:
        m = VHS_SEASON.search(f.stem)
        if m:
            s_num = int(m.group(1))
            if 1 <= s_num <= 10 and s_num not in matched:
                matched[s_num] = f
    if not matched:
        sys.exit('no Season 1-10 images found (name files S01.jpg .. S10.png or "Season 1.jpg")')

    cache_dir = OUT / 'vhs'
    cache_dir.mkdir(parents=True, exist_ok=True)
    built: list[Path] = []
    for s_num in sorted(matched):
        out_png = cache_dir / f'S{s_num:02d}.png'
        built.append(format_vhs_cover(matched[s_num], out_png))

    if to_pc:
        dest = pc_userdata_dir() / 'vhs'
        dest.mkdir(parents=True, exist_ok=True)
        for f in built:
            shutil.copy2(f, dest / f.name)
        print(f'on PC ({dest}):', ' '.join(f.stem for f in built))
        return
    run_adb('shell', 'mkdir', '-p', f'{QUEST}/vhs')
    for f in built:
        run_adb('push', '--sync', str(f), f'{QUEST}/vhs/{f.name}')
    print('on the headset:', ' '.join(f.stem for f in built))


def _warp_game_picture(image, corners: dict):
    """Crops & rotates a raw PS3/FBX texture upright using Blender-UV corners {bl, br, tl, tr}."""
    from PIL import Image
    w, h = image.size
    bl, br, tl, tr = corners['bl'], corners['br'], corners['tl'], corners['tr']
    w_uv = ((br[0] - bl[0]) ** 2 + (br[1] - bl[1]) ** 2) ** 0.5
    h_uv = ((tl[0] - bl[0]) ** 2 + (tl[1] - bl[1]) ** 2) ** 0.5
    out_w = max(64, int(round(max(w_uv * w, 32) * 2)))
    out_h = max(64, int(round(max(h_uv * h, 32) * 2)))
    quad = (
        tl[0] * w, (1.0 - tl[1]) * h,
        bl[0] * w, (1.0 - bl[1]) * h,
        br[0] * w, (1.0 - br[1]) * h,
        tr[0] * w, (1.0 - tr[1]) * h,
    )
    return image.convert('RGBA').transform((out_w, out_h), Image.Transform.QUAD, quad, resample=Image.Resampling.BICUBIC)


def extract_pictures(source_path: Path, cache_dir: Path) -> list[Path]:
    """Populates cache_dir/<slot>.png from a PS3 folder/ZIP, FBX folder, or custom PNG/JPG folder."""
    from tempfile import TemporaryDirectory
    from PIL import Image
    from ps3_stream import block, child, children, resources
    from ps3_textures import decode

    catalog = json.loads((ROOT / 'godot' / 'pictures_catalog.json').read_text(encoding='utf-8'))
    cache_dir.mkdir(parents=True, exist_ok=True)

    # 1. Check if source_path is already a folder of named <slot>.(png|jpg|jpeg|webp) files:
    if source_path.is_dir():
        direct: list[Path] = []
        for entry in catalog:
            slot = entry['slot']
            for ext in IMAGE_TYPES:
                cand = source_path / f'{slot}{ext}'
                if cand.is_file():
                    dest = cache_dir / f'{slot}.png'
                    with Image.open(cand) as im:
                        im.convert('RGBA').save(dest, format='PNG')
                    direct.append(dest)
                    break
        if direct:
            return direct

    # 2. Otherwise inspect source_path via game_files.find (PS3 folder/ZIP or FBX export):
    found = game_files.find(source_path)
    wanted_names = {name.lower() for entry in catalog for name in entry.get('game_textures', [])}
    raw_images: dict[str, Image.Image] = {}

    if found.kind == 'ps3':
        with TemporaryDirectory() as tmp:
            tdir = Path(tmp)
            zone = tdir / 'zone13.str'
            hub = tdir / 'hub.str'
            zone.write_bytes(found.read())
            hub.write_bytes(found.palette_archive().read())
            for archive in (zone, hub):
                for kind, _, data in resources(archive):
                    if kind != b'rwID_TEXDICTIONARY':
                        continue
                    for native in children(child(data, 0x16), 0x15):
                        tex = child(native, 1)
                        tname = bytes(block(tex, 8, 32)).split(b'\0')[0].decode('ascii', errors='ignore')
                        key = tname.lower()
                        if key in wanted_names and key not in raw_images:
                            raw_images[key] = decode(tex)
    else:
        tex_dir = found.path.parent
        for img_file in sorted(tex_dir.iterdir()):
            if not img_file.is_file() or not img_file.name.lower().endswith('.png'):
                continue
            stem = img_file.name.lower()
            for suf in ('.png.png', '.png'):
                if stem.endswith(suf):
                    stem = stem[:-len(suf)]
                    break
            if stem in wanted_names and stem not in raw_images:
                raw_images[stem] = Image.open(img_file).convert('RGBA')

    built: list[Path] = []
    for entry in catalog:
        corners = entry.get('corners')
        if not corners:
            continue
        src_im = None
        for tname in entry.get('game_textures', []):
            src_im = raw_images.get(tname.lower())
            if src_im is not None:
                break
        if src_im is None:
            continue
        dest = cache_dir / f"{entry['slot']}.png"
        _warp_game_picture(src_im, corners).save(dest, format='PNG')
        built.append(dest)
    return built


def pictures(args: list[str]) -> None:
    to_pc, args = pop_flag(args, '--pc')
    no_push, args = pop_flag(args, '--no-push')
    if args:
        raw_src = args[0]
    else:
        cfg = load_local()
        raw_src = cfg.get('game_source') or cfg.get('house_fbx') or cfg.get('game') or ''
    if not raw_src or not Path(raw_src).exists():
        sys.exit('Pass your PS3 game folder/ZIP or a folder of custom slot images: python tools/media.py pictures "<path>" [--pc]')
    built = extract_pictures(Path(raw_src), OUT / 'pictures')
    if not built:
        sys.exit(f'No matching house pictures found in "{raw_src}".')
    print(f'prepared {len(built)} house pictures:', ' '.join(f.stem for f in built), flush=True)
    if no_push:
        return
    if to_pc:
        dest = pc_userdata_dir() / 'pictures'
        dest.mkdir(parents=True, exist_ok=True)
        for f in built:
            shutil.copy2(f, dest / f.name)
        print(f'on PC ({dest}): {len(built)} pictures')
        return
    run_adb('shell', 'mkdir', '-p', f'{QUEST}/pictures')
    for f in built:
        run_adb('push', '--sync', str(f), f'{QUEST}/pictures/{f.name}')
    print(f'on the headset: {len(built)} pictures')


def fingerprint(source: Path, start: float = 0, seconds: float = 0, speed: float = 1.0) -> list[int]:
    """Chromaprint's raw fingerprint of the source's sound: one 32-bit value every STEP seconds."""
    command = ['ffmpeg', '-v', 'error', '-ss', str(start), '-i', str(source)]
    command += ['-t', str(seconds)] if seconds else []
    command += ['-af', f'aresample=44100,asetrate={44100 * speed},aresample=44100'] if speed != 1.0 else []
    command += ['-map', '0:a:0', '-ac', '1', '-f', 'chromaprint', '-fp_format', 'raw', '-']
    raw = subprocess.run(command, capture_output=True, check=True, stdin=subprocess.DEVNULL).stdout
    return list(struct.unpack(f'<{len(raw) // 4}I', raw))


def find_start_ranked(cue_vals: list[int], episode_vals: list[int]) -> tuple[float, float, float, float]:
    """Returns (best_sec, best_differ, second_sec, second_differ) with second >= MARGIN_SECONDS from best."""
    if not cue_vals or len(episode_vals) < len(cue_vals):
        return 0.0, 1.0, 0.0, 1.0
    bits = 32 * len(cue_vals)
    scores = [sum((a ^ b).bit_count() for a, b in zip(cue_vals, episode_vals[i:i + len(cue_vals)])) / bits
              for i in range(len(episode_vals) - len(cue_vals) + 1)]
    best = min(range(len(scores)), key=scores.__getitem__)
    min_gap = max(1, int(round(MARGIN_SECONDS / STEP)))
    far = [i for i in range(len(scores)) if abs(i - best) >= min_gap]
    if far:
        second = min(far, key=scores.__getitem__)
        return best * STEP, scores[best], second * STEP, scores[second]
    return best * STEP, scores[best], 0.0, 1.0


def find_start(cue_vals: list[int], episode_vals: list[int]) -> tuple[float, float]:
    """Where in the episode the cue's fingerprint fits best: (seconds, share of bits that differ)."""
    best_sec, best_differ, _, _ = find_start_ranked(cue_vals, episode_vals)
    return best_sec, best_differ


def seconds_from(time_text: str) -> float:
    """'4:31.5' or '271.5' to seconds."""
    minutes, _, seconds = time_text.rpartition(':')
    return int(minutes or 0) * 60 + float(seconds)


def cue_stamp(item: dict) -> dict:
    return {'episode': item['episode'], 'seconds': float(item['seconds']), 'fingerprint': item['fingerprint']}


def clip_cache_fresh(clip: Path, item: dict) -> bool:
    stamp = clip.with_suffix('.stamp.json')
    if not clip.is_file() or not stamp.is_file():
        return False
    try:
        return json.loads(stamp.read_text(encoding='utf-8')) == cue_stamp(item)
    except Exception:
        return False


def write_clip_stamp(clip: Path, item: dict) -> None:
    clip.with_suffix('.stamp.json').write_text(json.dumps(cue_stamp(item), sort_keys=True), encoding='utf-8')


def cue(args: list[str]) -> None:
    if len(args) not in (3, 4):
        sys.exit(__doc__)
    code, start, seconds = args[0].upper(), seconds_from(args[1]), float(args[2])
    note = args[3] if len(args) == 4 else ''
    source = episode_files().get(code) or sys.exit(f'{code} is not in your episodes folder')
    values = fingerprint(source, start, CUE_SECONDS)
    full = fingerprint(source)
    found_sec, differ, second_sec, second_differ = find_start_ranked(values, full)
    if differ > MATCH or abs(found_sec - start) > 0.4:
        sys.exit(f'cue self-check failed: searched {code} and landed at {found_sec:.2f}s '
                 f'(expected {start:.2f}s, {differ:.1%} differs)')
    if second_differ <= MATCH + 0.03:
        print(f'warning: second-best match at {int(second_sec // 60)}:{second_sec % 60:04.1f} '
              f'only differs by {second_differ:.1%} — pick a more distinct moment if possible', file=sys.stderr)
    if not note.strip():
        print('reminder: fill in "note" before committing (validate.py requires a non-empty note)', file=sys.stderr)
    packed = base64.b64encode(struct.pack(f'<{len(values)}I', *values)).decode()
    print(json.dumps({'episode': code, 'seconds': seconds, 'fingerprint': packed, 'note': note}))


def verify(args: list[str]) -> None:
    room_filter = args[0] if args else ''
    found = episode_files()
    ep_cache: dict[tuple[Path, float], list[int]] = {}
    checked = 0
    failed = 0
    files = [ROOMS / room_filter / 'clips.json'] if room_filter else sorted(ROOMS.glob('*/clips.json'))
    for cue_file in files:
        if not cue_file.is_file():
            sys.exit(f'no clips.json at {cue_file}')
        room = cue_file.parent.name
        for group, cues in json.loads(cue_file.read_text(encoding='utf-8')).items():
            if not isinstance(cues, list):
                continue
            for number, item in enumerate(cues, 1):
                source = found.get(item['episode'])
                if not source:
                    print(f'{room} {group} {number}: SKIP ({item["episode"]} not in episodes folder)')
                    continue
                packed = base64.b64decode(item['fingerprint'])
                values = list(struct.unpack(f'<{len(packed) // 4}I', packed))
                matched = False
                for speed in SPEEDS:
                    key = (source, speed)
                    if key not in ep_cache:
                        ep_cache[key] = fingerprint(source, speed=speed)
                    start, differ, sec2, diff2 = find_start_ranked(values, ep_cache[key])
                    if differ <= MATCH:
                        real_t = start * speed
                        warn = f' [ambiguous 2nd={diff2:.0%}@{sec2 * speed:.1f}s]' if diff2 <= MATCH + 0.03 else ''
                        print(f'{room} {group} {number}: OK {item["episode"]} at '
                              f'{int(real_t // 60)}:{real_t % 60:04.1f} ({differ:.1%} differs, margin +{diff2 - differ:.1%}){warn}')
                        matched = True
                        break
                checked += 1
                if not matched:
                    failed += 1
                    print(f'{room} {group} {number}: FAIL {item["episode"]} ({differ:.1%} differs > {MATCH:.0%})')
    print(f'verified {checked} cue(s), {failed} failed')
    if failed:
        sys.exit(1)


def clips(args: list[str]) -> None:
    to_pc, args = pop_flag(args, '--pc')
    no_push, args = pop_flag(args, '--no-push')
    found = episode_files()
    ep_cache: dict[tuple[Path, float], list[int]] = {}
    ready = 0
    for cue_file in sorted(ROOMS.glob('*/clips.json')):
        room = cue_file.parent.name
        for group, cues in json.loads(cue_file.read_text(encoding='utf-8')).items():
            if not isinstance(cues, list):
                continue
            if not safe_name(room) or not safe_name(group):
                sys.exit('Clip room and group names must be plain folder names.')
            target = OUT / 'clips' / room / group
            target.mkdir(parents=True, exist_ok=True)
            for number, item in enumerate(cues, 1):
                clip = target / f'{number}.ogg'
                source = found.get(item['episode'])
                if not source and not clip_cache_fresh(clip, item):
                    print(f'{room} {group} {number}: skipped, {item["episode"]} is not in your episodes folder')
                    continue
                if not clip_cache_fresh(clip, item):
                    packed = base64.b64decode(item['fingerprint'])
                    values = list(struct.unpack(f'<{len(packed) // 4}I', packed))
                    for speed in SPEEDS:
                        key = (source, speed)
                        if key not in ep_cache:
                            ep_cache[key] = fingerprint(source, speed=speed)
                        start, differ = find_start(values, ep_cache[key])
                        if differ <= MATCH:
                            start *= speed
                            break
                    else:
                        print(f'{room} {group} {number}: skipped, not found in your {item["episode"]} '
                              f'({differ:.0%} of the fingerprint differs)')
                        continue
                    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-ss', f'{start:.3f}', '-t', str(item['seconds'] * speed),
                                    '-i', str(source), '-map', '0:a:0', '-ac', '1', '-c:a', 'libvorbis', '-q:a', '2',
                                    str(clip)], check=True, stdin=subprocess.DEVNULL)
                    write_clip_stamp(clip, item)
                    print(f'{room} {group} {number}: {item["episode"]} at {int(start // 60)}:{start % 60:04.1f} '
                          f'({differ:.0%} differs)')
                ready += 1
            if no_push:
                continue
            if to_pc:
                dest = pc_userdata_dir() / 'clips' / room / group
                dest.mkdir(parents=True, exist_ok=True)
                for ogg in target.glob('*.ogg'):
                    shutil.copy2(ogg, dest / ogg.name)
            else:
                run_adb('shell', 'mkdir', '-p', f"'{QUEST}/clips/{room}/{group}'")
                for ogg in sorted(target.glob('*.ogg')):
                    run_adb('push', '--sync', str(ogg), f'{QUEST}/clips/{room}/{group}/{ogg.name}')
    where = '' if no_push else (f', on PC ({pc_userdata_dir() / "clips"})' if to_pc else ', on the headset')
    print(f'{ready} clips ready{where}')


if __name__ == '__main__':
    commands = {'episodes': episodes, 'pictures': pictures, 'music': music, 'vhs': vhs, 'cue': cue, 'clips': clips, 'verify': verify}
    if len(sys.argv) < 2 or sys.argv[1] not in commands:
        sys.exit(__doc__)
    commands[sys.argv[1]](sys.argv[2:])
