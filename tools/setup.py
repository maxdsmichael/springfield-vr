"""Says where things are on your computer, once. Writes local.json (never committed).

    python tools/setup.py

Asks for:
    game        your PS3 game folder, its ZIP, or a previously prepared house FBX
    blender     Blender 4.2 or newer
    godot       Godot 4.7 (optional: only needed to run or export the app)
    adb         Android's adb (optional: only needed to put the app and media on a Quest)
    episodes    a folder of your own episode files (optional, for the TV)
    music       a folder of your own album folders (optional, for the record player)
Press Enter to keep the value shown in brackets.
"""
import argparse
import os
import shutil
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import game_files  # noqa: E402
from config import default_paths, load_local, save_local  # noqa: E402

QUESTIONS = [
    ('blender', 'Blender', ['blender']),
    ('godot', 'Godot 4.7, optional', ['godot', 'godot4']),
    ('adb', 'adb from the Android platform tools, optional', ['adb']),
    ('episodes', 'Folder of your episode files (named like S03E02), optional', ['']),
    ('music', 'Folder of your album folders, optional', ['']),
]
MAC_APP_BINS = {'blender': 'Blender', 'godot': 'Godot'}


def resolve_executable(key: str, path: str) -> str:
    """If a macOS .app bundle is given, point at the binary inside Contents/MacOS/."""
    if not path:
        return ''
    p = Path(path).expanduser()
    if p.suffix.lower() == '.app' and p.is_dir() and key in MAC_APP_BINS:
        binary = p / 'Contents' / 'MacOS' / MAC_APP_BINS[key]
        if binary.is_file():
            return str(binary)
    return str(p)


def check_environment() -> int:
    """Read-only preflight doctor for local contributors (`python tools/setup.py --check`)."""
    from config import GODOT, ROOT

    settings = load_local()
    problems = 0

    def report(label: str, ok: bool, detail: str, required: bool = True) -> None:
        nonlocal problems
        tag = 'OK' if ok else ('MISSING' if required else 'OPTIONAL')
        print(f'  [{tag:8s}] {label}: {detail}')
        if not ok and required:
            problems += 1

    print('Springfield VR local build check:')
    try:
        import PIL  # noqa: F401
        report('Pillow (Python)', True, 'installed')
    except ModuleNotFoundError:
        report('Pillow (Python)', False, 'run `python -m pip install pillow`')

    try:
        import numpy  # noqa: F401
        report('numpy (Python)', True, 'installed (enables audio peak & piano tests)', required=False)
    except ModuleNotFoundError:
        report('numpy (Python)', False, 'not installed (audio peak tests will skip)', required=False)

    blender_bin = settings.get('blender') or guess('blender', ['blender'])
    report('Blender', bool(blender_bin and Path(blender_bin).is_file()), blender_bin or 'set in local.json via setup.py')

    godot_bin = settings.get('godot') or guess('godot', ['godot', 'godot4'])
    report('Godot 4.7', bool(godot_bin and Path(godot_bin).is_file()), godot_bin or 'optional; needed to run app/tests', required=False)

    xr_ok = (GODOT / 'addons' / 'godot-xr-tools' / 'plugin.cfg').is_file() and (GODOT / 'addons' / 'godotopenxrvendors').is_dir()
    report('Godot XR add-ons', xr_ok, 'installed' if xr_ok else 'run `python tools/get_addons.py`', required=False)

    ffmpeg_bin = shutil.which('ffmpeg')
    chroma_ok = False
    if ffmpeg_bin:
        mux = subprocess.run([ffmpeg_bin, '-hide_banner', '-muxers'], capture_output=True, text=True, errors='replace')
        chroma_ok = 'chromaprint' in mux.stdout
    report('ffmpeg + chromaprint', bool(ffmpeg_bin and chroma_ok),
           f'{ffmpeg_bin} (chromaprint={"yes" if chroma_ok else "no"})' if ffmpeg_bin else 'optional; needed for media.py',
           required=False)

    adb_bin = settings.get('adb') or guess('adb', ['adb']) or str(Path(os.environ.get('LOCALAPPDATA', '')) / 'Android/Sdk/platform-tools/adb.exe')
    report('adb (Quest deploy)', bool(adb_bin and Path(adb_bin).is_file()), adb_bin if (adb_bin and Path(adb_bin).is_file()) else 'optional; use `media.py --pc` on PC', required=False)

    game_src = settings.get('game_source') or settings.get('house_fbx') or settings.get('game')
    report('Game files (local.json)', bool(game_src and Path(game_src).exists()),
           'configured in local.json' if (game_src and Path(game_src).exists()) else 'optional for validate/unit tests; needed for full room builds',
           required=False)

    built = (GODOT / 'generated' / 'house.json').is_file()
    report('Generated rooms', built, 'godot/generated/house.json present' if built else 'run `python tools/build.py`', required=False)
    return 1 if problems else 0


def guess(key: str, names: list[str]) -> str:
    if key in ('blender', 'godot') and os.environ.get(key.upper()):
        return resolve_executable(key, os.environ[key.upper()])
    candidates = [n for n in names if n] + default_paths(key)
    return next((found for n in candidates if (found := shutil.which(n))), '')


def select_source(settings: dict, source: str):
    found = game_files.find(source)
    if found.kind == 'ps3':
        found.palette_archive()
    settings['game_source'] = str(Path(source).expanduser().resolve())
    settings.pop('game', None)
    settings.pop('house_fbx', None)
    return found


def ask_for_game(settings: dict) -> None:
    """Keep asking until the house is found in what the user points at, or they skip with Enter."""
    current = settings.get('game_source', '')
    while True:
        answer = input('Your copy of The Simpsons Game (PS3): its zip, its folder, or your download folder\n'
                       f'  [{current}] ').strip().strip('"') or current
        if not answer:
            print('  skipped; the practice room and empty shells can be built without game files')
            return
        try:
            found = select_source(settings, answer)
        except game_files.NotFound as e:
            print('  !', e)
            current = ''
            continue
        print('  found the house:', found.where)
        return


def build_house(args):
    """The same entry point for the desktop button and unattended setup."""
    import get_addons

    settings = load_local()
    select_source(settings, args.build_house)
    for key, names in [('blender', ['blender']), ('godot', ['godot', 'godot4'])]:
        selected = getattr(args, key)
        if selected is None:
            selected = settings.get(key) or guess(key, names)
        path = resolve_executable(key, selected)
        if path and (not Path(path).is_file() or not os.access(path, os.X_OK)
                     or (sys.platform == 'win32' and Path(path).suffix.lower() != '.exe')):
            sys.exit(f'Choose a valid {key} executable.')
        if key == 'blender' and not path:
            sys.exit('Install Blender and select its executable in Build house.')
        if path:
            settings[key] = str(Path(path).resolve())
        else:
            # Clearing a stale optional editor in the window must also skip its import.
            settings.pop(key, None)
    try:
        import build
    except ModuleNotFoundError as exc:
        if exc.name == 'PIL':
            sys.exit('Install Pillow for this Python with "python -m pip install pillow", then click Build house.')
        raise
    save_local(settings)
    for name, marker in [('godot-xr-tools', 'plugin.cfg'), ('godotopenxrvendors', 'plugin.gdextension')]:
        if not (get_addons.ADDONS / name / marker).is_file():
            get_addons.install(name, *get_addons.DOWNLOADS[name])
    return build.main([])


def main() -> None:
    settings = load_local()
    ask_for_game(settings)
    for key, question, names in QUESTIONS:
        current = settings.get(key) or guess(key, names)
        answer = input(f'{question}\n  [{current}] ').strip().strip('"')
        value = resolve_executable(key, answer or current)
        if value and not Path(value).exists():
            print(f'  ! {value} does not exist; saved anyway, fix it by running setup again')
        if value:
            settings[key] = value
    save_local(settings)
    print('Saved local.json. Next: python tools/build.py')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true', help='check local tools and print what is ready')
    parser.add_argument('--build-house', metavar='FOLDER-OR-ZIP')
    parser.add_argument('--blender')
    parser.add_argument('--godot')
    parser.add_argument('--tavern', type=Path, help="use a local Classic tavern study for Moe's")
    parser.add_argument('--deformer', nargs=2, metavar=('PYTHON', 'MODEL'),
                        help='enable the optional local DeFormer install for piano clips')
    parser.add_argument('--get-deformer', action='store_true',
                        help='download DeFormer-S and PyTorch into an isolated NVIDIA environment (several GB)')
    args = parser.parse_args()
    if args.deformer or args.get_deformer:
        import piano_duet
        settings = load_local()
        try:
            if args.get_deformer:
                import get_deformer
                get_deformer.install(settings)
            else:
                piano_duet.configure(settings, *args.deformer)
        except (OSError, ValueError, subprocess.SubprocessError) as exc:
            parser.error(str(exc))
        save_local(settings)
        print('DeFormer ready. Populate media will use it when a suitable GPU is free.')
        sys.exit(0)
    if args.tavern:
        if not args.tavern.is_file() or args.tavern.suffix.lower() != '.blend':
            parser.error('Choose the Classic tavern .blend file.')
        settings = load_local()
        settings['tavern'] = str(args.tavern.resolve())
        save_local(settings)
        print('Tavern set. Run python tools/build.py moes')
        sys.exit(0)
    if args.check:
        sys.exit(check_environment())
    if args.build_house:
        try:
            sys.exit(build_house(args))
        except (game_files.NotFound, OSError) as exc:
            sys.exit(str(exc))
    main()
