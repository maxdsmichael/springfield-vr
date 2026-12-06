"""Puts your own episodes and music on the Quest, where the TV and the record player find them.

    python tools/media.py episodes S03E02 S04E12 ...     these episodes
    python tools/media.py episodes --per-season 2        two random episodes from each of seasons 1-9
    python tools/media.py episodes --all                 every episode of seasons 1-9
    python tools/media.py music "<album folder name>"    one album from your music folder

Folders come from local.json (tools/setup.py). Episodes are converted to the only video format Godot
plays, Ogg Theora. The TV is a small 90s set, so 320x240 with mono sound is all it needs: about 45 MB
and a minute and a half per episode, so all of seasons 1-9 come to about 9 GB. Converted files are
kept in out/episodes so a second run only does what's new. Needs ffmpeg on PATH for episodes.
Music is copied as it is (mp3, ogg or wav; see godot/behaviours/record_player.gd for disc folders).

Show clips (for easter eggs like the phone) are cut from your own episodes, so the repo never holds them:

    python tools/media.py clips                          find, cut and copy every clip in rooms/*/clips.json
    python tools/media.py cue S02E08 4:31.5 20           print a new cue: episode, where the clip starts, seconds

A cue is the episode, how many seconds to play, and an audio fingerprint of the clip's first few seconds
(Chromaprint, built into ffmpeg). A fingerprint can't be played back; it only finds the spot. Searching for
it finds the start in any copy of the episode, whatever its cuts or timing.
"""
import base64
import json
import random
import re
import struct
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from config import OUT, ROOMS, adb, load_local  # noqa: E402
from validate import safe_name  # noqa: E402

QUEST = '/sdcard/Android/data/org.springfieldvr.app/files'   # must match godot/lib/media.gd
EPISODE_CODE = re.compile(r'S(\d\d)E(\d\d)', re.I)
VIDEO_TYPES = ('.mkv', '.mp4', '.avi', '.m4v')
AUDIO_TYPES = ('.mp3', '.ogg', '.wav')
CUE_SECONDS = 8                   # how much of a clip's start its fingerprint covers
STEP = 4096 / 3 / 11025           # seconds between Chromaprint's fingerprint values (its default algorithm)
MATCH = 0.2                       # most bits that may differ for a match; copies of the same audio differ in
                                  # under 15%, unrelated audio in 30% or more
SPEEDS = (1.0, 23.976 / 25)       # as it is, then slowed back to film speed for PAL copies, which run 4% fast


def folder(key: str) -> Path:
    path = load_local().get(key)
    if not path or not Path(path).is_dir():
        sys.exit(f'No {key} folder set. Run "python tools/setup.py".')
    return Path(path)


def run_adb(*args: str) -> str:
    result = subprocess.run([adb(), *args], stdin=subprocess.DEVNULL, capture_output=True, text=True)
    if result.returncode != 0:
        sys.exit(f'adb {" ".join(args)} failed: {result.stderr.strip()} (is the Quest plugged in and awake?)')
    return result.stdout


def convert(source: Path) -> Path:
    converted = OUT / 'episodes' / (EPISODE_CODE.search(source.name).group(0).upper() + '.ogv')
    if not converted.exists():
        partial = converted.with_suffix('.part.ogv')
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', str(source), '-map', '0:v:0', '-map', '0:a:0',
                        '-vf', r'crop=min(iw\,ih*4/3):ih,scale=320:240', '-pix_fmt', 'yuv420p',
                        '-c:v', 'libtheora', '-q:v', '3', '-c:a', 'libvorbis', '-q:a', '0', '-ac', '1', str(partial)],
                       check=True, stdin=subprocess.DEVNULL)
        partial.rename(converted)
    print('converted', converted.name, converted.stat().st_size // 2**20, 'MB', flush=True)
    return converted


def episode_files() -> dict[str, Path]:
    return {EPISODE_CODE.search(f.name).group(0).upper(): f
            for f in sorted(folder('episodes').rglob('*')) if f.suffix.lower() in VIDEO_TYPES and EPISODE_CODE.search(f.name)}


def episodes(args: list[str]) -> None:
    found = episode_files()
    if args[:1] == ['--all']:
        wanted = [c for c in found if 1 <= int(EPISODE_CODE.search(c).group(1)) <= 9]
    elif args[:1] == ['--per-season']:
        wanted = []
        for season in range(1, 10):
            codes = [c for c in found if c.startswith('S%02d' % season)]
            wanted += random.sample(codes, min(int(args[1]), len(codes)))
    else:
        wanted = [a.upper() for a in args]
    missing = [c for c in wanted if c not in found]
    if missing:
        sys.exit(f'not in your episodes folder: {", ".join(missing)}')
    (OUT / 'episodes').mkdir(parents=True, exist_ok=True)
    with ThreadPoolExecutor(6) as pool:   # the Theora encoder uses one core per file
        files = list(pool.map(convert, [found[c] for c in sorted(wanted)]))
    run_adb('shell', 'mkdir', '-p', QUEST + '/episodes')
    for f in files:   # --sync skips files the headset already has, and replaces older encodes
        run_adb('push', '--sync', str(f), f'{QUEST}/episodes/{f.name}')
    print('on the headset:', ' '.join(f.stem for f in files))


def music(args: list[str]) -> None:
    if not args:
        sys.exit(__doc__)
    album = folder('music') / args[0]
    if not album.is_dir():
        sys.exit(f'no album folder called "{args[0]}" in {album.parent}')
    run_adb('shell', 'mkdir', '-p', f'{QUEST}/music')
    run_adb('push', str(album), f'{QUEST}/music/')
    tracks = [f for f in album.rglob('*') if f.suffix.lower() in AUDIO_TYPES]
    print(f'on the headset: {album.name}, {len(tracks)} tracks')


def fingerprint(source: Path, start: float = 0, seconds: float = 0, speed: float = 1.0) -> list[int]:
    """Chromaprint's raw fingerprint of the source's sound: one 32-bit value every STEP seconds.
    A speed below 1 plays it slower (and lower), the way PAL copies are undone."""
    command = ['ffmpeg', '-v', 'error', '-ss', str(start), '-i', str(source)]
    command += ['-t', str(seconds)] if seconds else []
    command += ['-af', f'aresample=44100,asetrate={44100 * speed},aresample=44100'] if speed != 1.0 else []
    command += ['-map', '0:a:0', '-ac', '1', '-f', 'chromaprint', '-fp_format', 'raw', '-']
    raw = subprocess.run(command, capture_output=True, check=True, stdin=subprocess.DEVNULL).stdout
    return list(struct.unpack(f'<{len(raw) // 4}I', raw))


def find_start(cue: list[int], episode: list[int]) -> tuple[float, float]:
    """Where in the episode the cue's fingerprint fits best: (seconds, share of bits that differ)."""
    bits = 32 * len(cue)
    scores = [sum((a ^ b).bit_count() for a, b in zip(cue, episode[i:i + len(cue)])) / bits
              for i in range(len(episode) - len(cue) + 1)]
    best = min(range(len(scores)), key=scores.__getitem__)
    return best * STEP, scores[best]


def seconds_from(time: str) -> float:
    """'4:31.5' or '271.5' to seconds."""
    minutes, _, seconds = time.rpartition(':')
    return int(minutes or 0) * 60 + float(seconds)


def cue(args: list[str]) -> None:
    if len(args) != 3:
        sys.exit(__doc__)
    code, start, seconds = args[0].upper(), seconds_from(args[1]), float(args[2])
    source = episode_files().get(code) or sys.exit(f'{code} is not in your episodes folder')
    values = fingerprint(source, start, CUE_SECONDS)
    packed = base64.b64encode(struct.pack(f'<{len(values)}I', *values)).decode()
    print(json.dumps({'episode': code, 'seconds': seconds, 'fingerprint': packed, 'note': ''}))


def clips(args: list[str]) -> None:
    found = episode_files()
    pushed = 0
    for cue_file in sorted(ROOMS.glob('*/clips.json')):
        room = cue_file.parent.name
        for group, cues in json.loads(cue_file.read_text(encoding='utf-8')).items():
            if not isinstance(cues, list):
                continue   # "about" and other notes
            if not safe_name(room) or not safe_name(group):
                sys.exit('Clip room and group names must be plain folder names.')
            target = OUT / 'clips' / room / group
            target.mkdir(parents=True, exist_ok=True)
            for number, item in enumerate(cues, 1):
                clip = target / f'{number}.ogg'
                source = found.get(item['episode'])
                if not source:
                    print(f'{room} {group} {number}: skipped, {item["episode"]} is not in your episodes folder')
                    continue
                if not clip.exists():
                    packed = base64.b64decode(item['fingerprint'])
                    values = list(struct.unpack(f'<{len(packed) // 4}I', packed))
                    for speed in SPEEDS:
                        start, differ = find_start(values, fingerprint(source, speed=speed))
                        if differ <= MATCH:
                            start *= speed   # back to the time in the player's own copy
                            break
                    else:
                        print(f'{room} {group} {number}: skipped, not found in your {item["episode"]} '
                              f'({differ:.0%} of the fingerprint differs)')
                        continue
                    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-ss', f'{start:.3f}', '-t', str(item['seconds'] * speed),
                                    '-i', str(source), '-map', '0:a:0', '-ac', '1', '-c:a', 'libvorbis', '-q:a', '2',
                                    str(clip)], check=True, stdin=subprocess.DEVNULL)
                    print(f'{room} {group} {number}: {item["episode"]} at {int(start // 60)}:{start % 60:04.1f} '
                          f'({differ:.0%} differs)')
                pushed += 1
            if '--no-push' not in args:
                run_adb('shell', 'mkdir', '-p', f"'{QUEST}/clips/{room}'")
                run_adb('push', '--sync', str(target), f'{QUEST}/clips/{room}/')
    print(f'{pushed} clips ready' + ('' if '--no-push' in args else ', on the headset'))


if __name__ == '__main__':
    commands = {'episodes': episodes, 'music': music, 'cue': cue, 'clips': clips}
    if len(sys.argv) < 2 or sys.argv[1] not in commands:
        sys.exit(__doc__)
    commands[sys.argv[1]](sys.argv[2:])
