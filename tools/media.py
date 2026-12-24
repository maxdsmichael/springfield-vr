"""Puts your own episodes, music, VHS season covers and cut show clips on the Quest (or in your local PC VR user folder).

    python tools/media.py episodes S03E02 S04E12 ...        convert & push to Quest
    python tools/media.py episodes --pc S03E02 ...          convert & install for local PC VR
    python tools/media.py episodes --per-season 2 [--pc]    two random episodes from each of seasons 1-10
    python tools/media.py episodes --all [--pc]             every episode of seasons 1-10
    python tools/media.py pictures [game_or_dir] [--pc]     extract/copy wall pictures & posters to Quest or PC
    python tools/media.py music "<album folder>" [--pc]     one album from your music folder
    python tools/media.py vhs "<covers folder>" [--pc]      Season 1-10 VHS cover art (S01.jpg .. S10.png)

Folders come from local.json (tools/setup.py). Episodes are converted to the only video format Godot
plays, Ogg Theora (480x360 mono, ~160 MB per episode), cached in out/episodes. Needs ffmpeg on PATH.
Each one's opening is found too (where it starts, the couch gag, where the show starts), so the TV can
start it as the settings ask; out/episodes/starts.json goes with them. So does a glow track for each
(S03E02.glow): the picture's average colour, GLOW_RATE times a second, which the TV's light on the room
follows at night:

    python tools/media.py glow [S03E02 ...] [--pc]           glow tracks for the episodes already on the headset (or PC)

    python tools/media.py intro [--folder DIR]              install the PC town opening from your own S03E03
    python tools/media.py starts [S03E02 ...]                find and log every episode's opening
    python tools/media.py opening <name> S03E09 71.99 78.58 [66.23]
                                                            print a new opening template for tools/openings.json

Show clips (for easter eggs like the phone) are cut from your own episodes, so the repo never holds them:

    python tools/media.py clips [--pc | --no-push]          find, cut and copy every clip in rooms/*/clips.json
    python tools/media.py clips --piano-only [--pc]         just the piano, without converting any video
        --piano-mode auto|filter|mix|cpu                     auto uses configured DeFormer or the offline filter
    python tools/media.py cue S02E08 4:31.5 20 ["Note"] [--voice]
                                                            print & self-verify a new cue fingerprint
    python tools/media.py verify [room]                     verify rooms/*/clips.json against local episodes
"""
from array import array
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
import tempfile
import wave

sys.path.insert(0, str(Path(__file__).resolve().parent))
from config import OUT, ROOMS, ROOT, adb, load_local  # noqa: E402
from episode_titles import parse_episode_code  # noqa: E402
import game_files  # noqa: E402
from validate import safe_name  # noqa: E402

QUEST = '/sdcard/Android/data/org.springfieldvr.app/files'   # must match godot/lib/media.gd
APP_NAME = 'SpringfieldTownPC'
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
# A cue with "voice" or "fade" is finished as it is cut: faded at both ends and brought to one loudness.
FADE_IN = 0.01                    # seconds
FADE_OUT = 0.05                   # ...unless the cue's own "fade" says longer, for an end that is still loud
LOUDNESS = -20.0                  # LUFS, just under the older clips
# dBFS at most. Nothing is squeezed, so a clip with sharper peaks than this stays quieter. A little over full
# scale does no harm: Vorbis keeps it, Godot mixes in floating point, and the older clips reach +6.
PEAK = 1.5
MOST_GAIN = 24.0                  # dB, so a clip that is nearly silent does not become hiss
CENTRE = {'3.0', '3.1', '4.0', '4.1', '5.0', '5.0(side)', '5.1', '5.1(side)', '6.1', '7.1'}   # layouts with one


def pc_userdata_dir() -> Path:
    """Match the town project's custom user directory on each PC platform."""
    if sys.platform == 'win32':
        base = Path(os.environ.get('APPDATA', Path.home() / 'AppData' / 'Roaming'))
        return base / APP_NAME
    if sys.platform == 'darwin':
        return Path.home() / 'Library' / 'Application Support' / APP_NAME
    xdg = Path(os.environ.get('XDG_DATA_HOME', Path.home() / '.local' / 'share'))
    return xdg / APP_NAME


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


TV_SIZE = (480, 360)


def episode_cache_fresh(converted: Path, source: Path) -> bool:
    """Keep current conversions. Older installations also cached 320x240 under these names."""
    if not converted.is_file() or converted.stat().st_mtime_ns < source.stat().st_mtime_ns:
        return False
    # The first Theora packet contains the picture dimensions as two big-endian
    # 24-bit integers. The padded frame size is different (360 lines become 368).
    with converted.open('rb') as file:
        header = file.read(4096)
    start = header.find(b'\x80theora')
    if not header.startswith(b'OggS') or start < 0 or len(header) < start + 42:
        return False
    return tuple(int.from_bytes(header[start+i:start+i+3], 'big') for i in (14, 17)) == TV_SIZE


def convert(item: tuple[str, Path]) -> Path:
    code, source = item
    converted = OUT / 'episodes' / (code.upper() + '.ogv')
    if not episode_cache_fresh(converted, source):
        partial = converted.with_suffix('.part.ogv')
        try:
            size = '%d:%d' % TV_SIZE
            subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', str(source), '-map', '0:v:0', '-map', '0:a:0',
                            '-vf', rf'crop=min(iw\,ih*4/3):ih,scale={size},setsar=1', '-pix_fmt', 'yuv420p',
                            '-c:v', 'libtheora', '-q:v', '6', '-c:a', 'libvorbis', '-q:a', '2', '-ac', '1', str(partial)],
                           check=True, stdin=subprocess.DEVNULL)
            partial.replace(converted)
        finally:
            partial.unlink(missing_ok=True)
    print('converted', converted.name, converted.stat().st_size // 2**20, 'MB', flush=True)
    return converted


GLOW_RATE = 12   # glow track samples a second: must match GLOW_RATE in godot/behaviours/tv.gd


def glow_track(video: Path, track: Path) -> Path:
    """Writes the video's glow track: one RGB byte triple per 1/GLOW_RATE s, each a frame's average colour.
    The video is the converted episode or its source: the same crop as convert() makes them match."""
    if not track.exists() or track.stat().st_mtime < video.stat().st_mtime:
        partial = track.with_suffix('.part.glow')
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', str(video), '-map', '0:v:0',
                        '-vf', rf'crop=min(iw\,ih*4/3):ih,fps={GLOW_RATE},scale=1:1:flags=area',
                        '-f', 'rawvideo', '-pix_fmt', 'rgb24', str(partial)], check=True, stdin=subprocess.DEVNULL)
        partial.replace(track)
    return track


def install(files: list[Path], to_pc: bool) -> None:
    """Copies episode files (videos, glow tracks, starts.json) to the headset, or to the PC's user folder."""
    if to_pc:
        dest = pc_userdata_dir() / 'episodes'
        dest.mkdir(parents=True, exist_ok=True)
        for f in files:
            shutil.copy2(f, dest / f.name)
        print(f'on PC ({dest}):', ' '.join(f.name for f in files))
        return
    run_adb('shell', 'mkdir', '-p', QUEST + '/episodes')
    for f in files:
        run_adb('push', '--sync', str(f), f'{QUEST}/episodes/{f.name}')
    print('on the headset:', ' '.join(f.name for f in files))


def glow_command(args: list[str]) -> None:
    """Glow tracks for these episodes, or every one already on the headset (or PC), made from your own files."""
    to_pc, args = pop_flag(args, '--pc')
    if args:
        wanted = [a.upper() for a in args]
    elif to_pc:
        wanted = [f.stem.upper() for f in (pc_userdata_dir() / 'episodes').glob('*.ogv')]
    else:
        wanted = [Path(n.strip()).stem.upper() for n in run_adb('shell', 'ls', QUEST + '/episodes').split() if n.strip().endswith('.ogv')]
    found = episode_files()
    wanted = [c for c in wanted if EPISODE_CODE.fullmatch(c)]
    missing = [c for c in wanted if c not in found]
    if missing:
        sys.exit(f'not in your episodes folder: {", ".join(missing)}')
    if not wanted:
        sys.exit('No episodes to make glow tracks for: put some on with "python tools/media.py episodes ..." first.')
    (OUT / 'episodes').mkdir(parents=True, exist_ok=True)
    with ThreadPoolExecutor(6) as pool:
        install(list(pool.map(lambda c: glow_track(found[c], OUT / 'episodes' / f'{c}.glow'), sorted(wanted))), to_pc)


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
        files = list(pool.map(convert, [(c, found[c]) for c in sorted(set(wanted))]))
        files += list(pool.map(lambda f: glow_track(f, f.with_suffix('.glow')), files))
    files.append(write_starts({c: found[c] for c in wanted}))
    install(files, to_pc)


# ---------- where each episode's opening is ----------
# tools/openings.json has one template per version of the opening (the full one, the shorter cuts, season 1's,
# season 2's): the fingerprint of its rep episode from the start to the cut where Homer runs into the house,
# which is where a couch gag starts, and of the TV showing the creators' credits that end every opening. Long
# couch gags (the circus) have credits of their own there. An episode's opening is where a template lines up
# with the most of it; its show starts when the credits shot ends. A one-off opening no template knows still
# ends with the credits shot: when that is found clearly near the start, the show starts after it.

OPENINGS = Path(__file__).resolve().parent / 'openings.json'
OPENING_SECONDS = 300             # an opening is looked for this far in (a cold open can come first)
CREDITS_SECONDS = 6               # how much of the credits shot a template has
FRAME_MATCH = 9                   # bits of 32 that may differ for one fingerprint value to be the same sound
OPENING_SHARE = 0.3               # an opening lines up with at least this much of its template
CREDITS_MATCH = 0.25              # the credits shot's fingerprint differs by at most this
CREDITS_ALONE = 0.15              # stricter, for a credits shot with no known opening before it
ALONE_SECONDS = 60                # ... and only this near the start, so no cold open is skipped


def unpack(text: str) -> list[int]:
    packed = base64.b64decode(text)
    return list(struct.unpack(f'<{len(packed) // 4}I', packed))


def pack(values: list[int]) -> str:
    return base64.b64encode(struct.pack(f'<{len(values)}I', *values)).decode()


def align(template: list[int], values: list[int]) -> tuple[int, float]:
    """Where the template lines up with the most of values: (offset, seconds that match). Coarse, then fine."""
    n = len(template)
    if len(values) < n:
        return 0, 0.0

    def matched(lag: int, step: int = 1) -> int:
        return sum((a ^ b).bit_count() <= FRAME_MATCH for a, b in zip(template[::step], values[lag::step]))
    last = len(values) - n
    coarse = max(range(last + 1), key=lambda lag: matched(lag, 4))   # every 4th value, at every offset
    lag = max(range(max(0, coarse - 2), min(last, coarse + 2) + 1), key=matched)
    return lag, matched(lag) * STEP


def episode_starts(source: Path, openings: list[dict]) -> dict | None:
    """{opening, intro, couch, show} in seconds into the episode, or None when it has no opening we know."""
    heard = {}
    for speed in SPEEDS:
        values = heard[speed] = fingerprint(source, 0, OPENING_SECONDS, speed)
        scored = [(align(o['_opening'], values), o) for o in openings if '_opening' in o]
        (lag, secs), o = max(scored, key=lambda r: r[0][1])
        if secs < OPENING_SHARE * len(o['_opening']) * STEP:
            continue
        intro = lag * STEP
        couch = intro + o['couch']
        show = couch + o['show'] - o['couch']   # as in its template, unless the credits shot is found
        first = round((couch + 2) / STEP)
        best = 1.0
        for e in openings:
            at, differ = find_start(e['_credits'], values[first:first + round(120 / STEP)])
            if differ <= CREDITS_MATCH and differ < best:
                best, show = differ, first * STEP + at + e['show'] - e['credits']
        return {'opening': o['name'], 'intro': round(intro * speed, 2), 'couch': round(couch * speed, 2),
                'show': round(show * speed, 2)}
    # A one-off opening: with no couch gag known, the couch setting plays all of it.
    for speed, values in heard.items():
        found = [(find_start(e['_credits'], values[:round(ALONE_SECONDS / STEP)]), e) for e in openings]
        (at, differ), e = min(found, key=lambda r: r[0][1])
        if differ <= CREDITS_ALONE:
            return {'opening': 'one-off', 'intro': 0.0, 'couch': 0.0,
                    'show': round((at + e['show'] - e['credits']) * speed, 2)}
    return None


def load_openings() -> list[dict]:
    openings = json.loads(OPENINGS.read_text(encoding='utf-8'))['openings']
    for o in openings:
        o['_credits'] = unpack(o['credits_fingerprint'])
        if 'opening_fingerprint' in o:
            o['_opening'] = unpack(o['opening_fingerprint'])
    return openings


def mmss(t: float) -> str:
    return f'{int(t // 60)}:{t % 60:04.1f}'


def write_starts(sources: dict[str, Path]) -> Path:
    """Finds the openings of these episodes, adds them to out/episodes/starts.json and logs them."""
    log = OUT / 'episodes' / 'starts.json'
    log.parent.mkdir(parents=True, exist_ok=True)
    starts = json.loads(log.read_text(encoding='utf-8')) if log.is_file() else {}
    openings = load_openings()
    codes = sorted(sources)
    with ThreadPoolExecutor(6) as pool:
        for code, found in zip(codes, pool.map(lambda c: episode_starts(sources[c], openings), codes)):
            starts[code] = found
            if found:
                print(f'{code}  {found["opening"]:7s} opening {mmss(found["intro"])}  couch gag {mmss(found["couch"])}  '
                      f'show {mmss(found["show"])}', flush=True)
            else:
                print(f'{code}  no opening found: it starts at the beginning', flush=True)
    log.write_text(json.dumps(starts, indent=1, sort_keys=True) + '\n', encoding='utf-8')
    print(f'{sum(1 for v in starts.values() if v)} of {len(starts)} openings found, logged in {log}')
    return log


def intro(args: list[str]) -> None:
    """Install the recording that matches the PC town's 1,885 frames, without the episode."""
    folder_name, args = pop_option(args, '--folder')
    if args:
        sys.exit('Use python tools/media.py intro [--folder DIR]')
    source = episode_files(folder_name).get('S03E03')
    if not source:
        sys.exit('The town opening needs S03E03. Use --folder to select your episode folder.')
    dest = pc_userdata_dir() / 'opening'
    if dest.resolve().is_relative_to(ROOT.resolve()):
        sys.exit('Keep opening recordings outside the project.')
    if any((dest / ('intro' + ext)).exists() for ext in AUDIO_TYPES):
        sys.exit('An intro recording already exists. Move it aside first to keep your copy.')
    # Check the long opening before cutting. A cold open, a shorter edit or a
    # PAL transfer would put the music out of step with the town camera.
    # S03E03 still uses the earlier arrangement of the long opening.
    full = next(o for o in load_openings() if o['name'] == 'season-2')
    heard = fingerprint(source, seconds=85)
    lag, matched = align(full['_opening'], heard)
    credits, difference = find_start(full['_credits'], heard)
    if (lag != 0 or matched < full['couch'] * .65 or difference > CREDITS_MATCH
            or abs(credits - full['credits']) > STEP):
        sys.exit('This edition does not match the full opening at film speed. Supply your own aligned recording.')
    samples = 1885 * 2002  # 48 kHz at 24000 / 1001 frames per second
    dest.mkdir(parents=True, exist_ok=True)
    target = dest / 'intro.wav'
    with tempfile.TemporaryDirectory(dir=dest) as tmp:
        track = Path(tmp) / target.name
        subprocess.run(['ffmpeg', '-nostdin', '-v', 'error', '-i', str(source), '-map', '0:a:0',
                        '-vn', '-ac', '2', '-ar', '48000', '-af',
                        f'aresample=48000,atrim=end_sample={samples},asetpts=PTS-STARTPTS',
                        '-c:a', 'pcm_s16le', '-map_metadata', '-1', '-bitexact', str(track)], check=True)
        with wave.open(str(track), 'rb') as audio:
            if (audio.getnframes(), audio.getframerate(), audio.getnchannels()) != (samples, 48000, 2):
                sys.exit('The opening recording is incomplete. Nothing was installed.')
            pcm = array('h', audio.readframes(samples))
        if sys.byteorder != 'little':
            pcm.byteswap()
        # The surround downmix is quiet. Match the auditioned mix, leaving
        # headroom for the weather even with a louder stereo source.
        peak = max(max(pcm), -min(pcm))
        if not peak:
            sys.exit('The opening is silent. Nothing was installed.')
        gain = min(10 ** (9.8 / 20), 21000 / peak)
        output = array('h', (round(x * gain) for x in pcm))
        if sys.byteorder != 'little':
            output.byteswap()
        with wave.open(str(track), 'wb') as audio:
            audio.setparams((2, 2, 48000, samples, 'NONE', 'not compressed'))
            audio.writeframes(output.tobytes())
        track.replace(target)
    print(f'Opening installed for the PC town in {target}')


def starts_command(args: list[str]) -> None:
    found = episode_files()
    wanted = [a.upper() for a in args] or [c for c in found if 1 <= int(EPISODE_CODE.search(c).group(1)) <= 99]
    missing = [c for c in wanted if c not in found]
    if missing:
        sys.exit(f'not in your episodes folder: {", ".join(missing)}')
    write_starts({c: found[c] for c in wanted})


def opening_command(args: list[str]) -> None:
    if len(args) not in (4, 5):
        sys.exit(__doc__)
    name, code = args[0], args[1].upper()
    credits, show = seconds_from(args[2]), seconds_from(args[3])
    source = episode_files().get(code) or sys.exit(f'{code} is not in your episodes folder')
    entry = {'name': name, 'from': code, 'credits': credits, 'show': show,
             'credits_fingerprint': pack(fingerprint(source, credits, CREDITS_SECONDS))}
    if len(args) == 5:   # a whole opening; without it, just another credits shot (a long couch gag's)
        couch = seconds_from(args[4])
        entry = {**entry, 'couch': couch, 'opening_fingerprint': pack(fingerprint(source, 0, couch))}
    print(json.dumps(entry))


def music(args: list[str]) -> None:
    to_pc, args = pop_flag(args, '--pc')
    if not args:
        sys.exit(__doc__)
    if args[0] in ('.', '..') or Path(args[0]).name != args[0]:
        sys.exit('Choose one album folder by name inside your music folder.')
    album = folder('music') / args[0]
    if not album.is_dir():
        sys.exit(f'no album folder called "{args[0]}" in {album.parent}')
    tracks = [f for f in album.rglob('*') if f.suffix.lower() in AUDIO_TYPES]
    if to_pc:
        dest = pc_userdata_dir() / 'music' / album.name
        # A player may have selected an album already inside the app's music folder.
        # Never delete that folder, or erase artwork they added between syncs.
        source, target = album.resolve(), dest.resolve()
        if source in target.parents or target in source.parents:
            sys.exit('Choose an album outside the destination folder tree.')
        if source != target:
            shutil.copytree(album, dest, dirs_exist_ok=True)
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


def finished(item: dict) -> bool:
    """Whether the cue asks for fades and one loudness. The older cues don't, and are cut as they always were."""
    return bool(item.get('voice')) or 'fade' in item


def cue_stamp(item: dict) -> dict:
    stamp = {'episode': item['episode'], 'seconds': float(item['seconds']), 'fingerprint': item['fingerprint']}
    if finished(item):
        stamp.update(voice=bool(item.get('voice')), fade=float(item.get('fade', FADE_OUT)), loudness=LOUDNESS)
    return stamp


def has_centre(source: Path) -> bool:
    """Whether the sound has a centre channel, which is where a 5.1 mix keeps its voices."""
    return subprocess.run(['ffprobe', '-v', 'error', '-select_streams', 'a:0', '-show_entries', 'stream=channel_layout',
                           '-of', 'csv=p=0', str(source)], capture_output=True, text=True, check=True,
                          stdin=subprocess.DEVNULL).stdout.strip() in CENTRE


def finish_filters(source: Path, stretch: list[str], seconds: float, item: dict) -> str:
    """The filters that finish a clip: the centre channel for a voice, the fades, then one gain for all of it."""
    out = min(float(item.get('fade', FADE_OUT)), seconds / 2)
    centre = item.get('voice') and has_centre(source)
    filters = ['pan=mono|c0=FC' if centre else 'aformat=channel_layouts=mono',
               f'afade=t=in:d={FADE_IN}', f'afade=t=out:st={seconds - out:.3f}:d={out:.3f}']
    report = subprocess.run(['ffmpeg', '-hide_banner', '-nostats', *stretch, '-af',
                             ','.join([*filters, 'loudnorm=print_format=json']), '-f', 'null', '-'],
                            capture_output=True, text=True, encoding='utf-8', errors='replace', check=True,
                            stdin=subprocess.DEVNULL).stderr
    heard = json.loads(report[report.rindex('{'):report.rindex('}') + 1])   # loudnorm only measures here
    gain = min(LOUDNESS - float(heard['input_i']), PEAK - float(heard['input_tp']), MOST_GAIN)
    return ','.join([*filters, f'volume={gain:.2f}dB'])


def exact_start(source: Path, values: list[int], near: float, speed: float = 1.0) -> float:
    """The fingerprint has a value only every STEP seconds, so the start it finds is up to 0.06 s off: enough to
    clip a word. Shifted by a few hundredths at a time, the cue's own 8 seconds fit best at the right place.
    Chromaprint moves on by whole samples (1365, not 1365.33), so a place counted in STEP also runs 0.3 s late by the
    end of an episode. STEP stays as it is, because the older cues without a fade were chosen by ear with it."""
    near *= 1365 / 11025 / STEP
    first = max(0.0, near - 0.08)
    sound = subprocess.run(['ffmpeg', '-v', 'error', '-ss', f'{first:.3f}', '-t', str((CUE_SECONDS + 0.2) * speed), '-i', str(source),
                            '-map', '0:a:0', *(['-af', f'aresample=44100,asetrate={44100 * speed}'] if speed != 1.0 else []),
                            '-ac', '1', '-ar', '44100', '-f', 's16le', '-'],
                           capture_output=True, check=True, stdin=subprocess.DEVNULL).stdout

    def differs(shift: float) -> float:
        at, length = round(shift / speed * 44100) * 2, CUE_SECONDS * 44100 * 2
        raw = subprocess.run(['ffmpeg', '-v', 'error', '-f', 's16le', '-ar', '44100', '-ac', '1', '-i', '-',
                              '-f', 'chromaprint', '-fp_format', 'raw', '-'],
                             input=sound[at:at + length], capture_output=True, check=True).stdout
        return find_start(values, list(struct.unpack(f'<{len(raw) // 4}I', raw)))[1]
    shifts = [i * 0.02 for i in range(9)]
    with ThreadPoolExecutor(9) as pool:
        return first + min(zip(pool.map(differs, shifts), shifts))[1]


def cut_clip(source: Path, clip: Path, start: float, seconds: float, item: dict) -> None:
    stretch = ['-ss', f'{start:.3f}', '-t', str(seconds), '-i', str(source), '-map', '0:a:0']
    filters = ['-af', finish_filters(source, stretch, seconds, item)] if finished(item) else []
    subprocess.run(['ffmpeg', '-v', 'error', '-y', *stretch, *filters, '-ac', '1', '-c:a', 'libvorbis', '-q:a', '2',
                    str(clip)], check=True, stdin=subprocess.DEVNULL)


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
    voice, args = pop_flag(args, '--voice')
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
    print(json.dumps({'episode': code, 'seconds': seconds, 'fingerprint': packed, 'note': note,
                      **({'voice': True} if voice else {}), 'fade': FADE_OUT}))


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
    piano_only, args = pop_flag(args, '--piano-only')
    mode, args = pop_option(args, '--piano-mode')
    if args or mode not in ('', 'auto', 'filter', 'mix', 'cpu'):
        sys.exit(__doc__)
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
            if piano_only and (room, group) != ('living-room', 'piano'):
                continue
            target = OUT / 'clips' / room / group
            target.mkdir(parents=True, exist_ok=True)
            extras = []
            selected = []
            for number, item in enumerate(cues, 1):
                clip = target / f'{number}.ogg'
                source = found.get(item['episode'])
                if 'piano_end' in item:
                    import piano_duet
                    try:
                        prepared = piano_duet.prepare(clip, source, item, ep_cache, mode or 'auto', sys.modules[__name__])
                    except (OSError, ValueError, subprocess.SubprocessError) as exc:
                        print(f'Piano: skipped the song ({type(exc).__name__}).')
                        continue
                    if prepared is None:
                        print(f"Piano: skipped, need a matching {item['episode']}.")
                        continue
                    selected.append(clip)
                    extras.extend(prepared)
                    ready += 1
                    continue
                if piano_only:
                    continue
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
                    if finished(item):
                        start = exact_start(source, values, start, speed)
                    cut_clip(source, clip, start, item['seconds'] * speed, item)
                    write_clip_stamp(clip, item)
                    print(f'{room} {group} {number}: {item["episode"]} at {int(start // 60)}:{start % 60:04.1f} '
                          f'({differ:.0%} differs)')
                selected.append(clip)
                ready += 1
            if no_push or not selected:
                continue
            # Transfer the original first. The last file authenticates a complete set of matching parts.
            if to_pc:
                dest = pc_userdata_dir() / 'clips' / room / group
                for file in selected + extras:
                    output = dest / file.relative_to(target)
                    output.parent.mkdir(parents=True, exist_ok=True)
                    shutil.copy2(file, output)
            else:
                remote = f'{QUEST}/clips/{room}/{group}'
                run_adb('shell', 'mkdir', '-p', f"'{remote}'")
                if extras:
                    run_adb('shell', 'mkdir', '-p', f"'{remote}/bench'")
                for file in selected + extras:
                    run_adb('push', '--sync', str(file), remote + '/' + file.relative_to(target).as_posix())
    where = '' if no_push else (f', on PC ({pc_userdata_dir() / "clips"})' if to_pc else ', on the headset')
    print(f'{ready} clips ready{where}')


if __name__ == '__main__':
    commands = {'episodes': episodes, 'pictures': pictures, 'music': music, 'vhs': vhs, 'cue': cue, 'clips': clips, 'verify': verify,
                'intro': intro, 'starts': starts_command, 'opening': opening_command, 'glow': glow_command}
    if len(sys.argv) < 2 or sys.argv[1] not in commands:
        sys.exit(__doc__)
    commands[sys.argv[1]](sys.argv[2:])
