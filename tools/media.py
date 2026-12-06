"""Puts your own episodes and music on the Quest, where the TV and the record player find them.

    python tools/media.py episodes S03E02 S04E12 ...     these episodes
    python tools/media.py episodes --per-season 2        two random episodes from each of seasons 1-9
    python tools/media.py music "<album folder name>"    one album from your music folder

Folders come from local.json (tools/setup.py). Episodes are converted to the only video format Godot
plays, Ogg Theora at 480x360 (about 135 MB and a few minutes each); converted files are kept in
out/episodes so a second run only does what's new. Needs ffmpeg on PATH for episodes.
Music is copied as it is (mp3, ogg or wav; see godot/behaviours/record_player.gd for disc folders).
"""
import random
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from config import OUT, adb, load_local  # noqa: E402

QUEST = '/sdcard/Android/data/org.springfieldvr.app/files'   # must match godot/lib/media.gd
EPISODE_CODE = re.compile(r'S(\d\d)E(\d\d)', re.I)
VIDEO_TYPES = ('.mkv', '.mp4', '.avi', '.m4v')
AUDIO_TYPES = ('.mp3', '.ogg', '.wav')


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
                        '-vf', r'crop=min(iw\,ih*4/3):ih,scale=480:360', '-pix_fmt', 'yuv420p',
                        '-c:v', 'libtheora', '-q:v', '6', '-c:a', 'libvorbis', '-q:a', '4', '-ac', '2', str(partial)],
                       check=True, stdin=subprocess.DEVNULL)
        partial.rename(converted)
    print('converted', converted.name, converted.stat().st_size // 2**20, 'MB', flush=True)
    return converted


def episodes(args: list[str]) -> None:
    found = {EPISODE_CODE.search(f.name).group(0).upper(): f
             for f in sorted(folder('episodes').rglob('*')) if f.suffix.lower() in VIDEO_TYPES and EPISODE_CODE.search(f.name)}
    if args[:1] == ['--per-season']:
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
    with ThreadPoolExecutor(4) as pool:   # the Theora encoder uses one core per file
        files = list(pool.map(convert, [found[c] for c in sorted(wanted)]))
    run_adb('shell', 'mkdir', '-p', QUEST + '/episodes')
    already = run_adb('shell', 'ls', QUEST + '/episodes').split()
    for f in files:
        if f.name not in already:
            run_adb('push', str(f), f'{QUEST}/episodes/{f.name}')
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


if __name__ == '__main__':
    commands = {'episodes': episodes, 'music': music}
    if len(sys.argv) < 2 or sys.argv[1] not in commands:
        sys.exit(__doc__)
    commands[sys.argv[1]](sys.argv[2:])
