"""Paths and local settings shared by the tools.

Local settings (where your game files, Blender, Godot and media are) live in local.json at the repo
root. That file is written by tools/setup.py and is never committed: it describes one person's computer.
"""
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LOCAL_FILE = ROOT / 'local.json'
ROOMS = ROOT / 'rooms'
MODELS = ROOT / 'models'
OUT = ROOT / 'out'                              # build output, never committed
GAME_DIR = OUT / 'game'                         # the house's archive, copied from your own game by tools/setup.py
GAME_BLEND = OUT / 'game.blend'                 # the game's house, imported once from your own files
GODOT = ROOT / 'godot'
GENERATED = GODOT / 'generated'                 # what the app loads; rebuilt by tools/build.py


def load_local() -> dict:
    if not LOCAL_FILE.exists():
        return {}
    return json.loads(LOCAL_FILE.read_text(encoding='utf-8'))


def save_local(settings: dict) -> None:
    LOCAL_FILE.write_text(json.dumps(settings, indent=2) + '\n', encoding='utf-8')


def default_paths(key: str) -> list[str]:
    """Where a tool usually lives when it isn't on PATH: Windows, macOS and Linux defaults."""
    home = Path.home()
    if key == 'blender':
        paths = [
            *sorted(Path('C:/Program Files/Blender Foundation').glob('Blender */blender.exe'), reverse=True),
            Path('/Applications/Blender.app/Contents/MacOS/Blender'),
            home / 'Applications/Blender.app/Contents/MacOS/Blender',
        ]
    elif key == 'godot':
        paths = [
            Path('/Applications/Godot.app/Contents/MacOS/Godot'),
            home / 'Applications/Godot.app/Contents/MacOS/Godot',
            *sorted(Path('/Applications').glob('Godot*.app/Contents/MacOS/Godot'), reverse=True),
        ]
        if sys.platform == 'win32':
            # Godot's Windows download is portable. Pick the editor, not the console wrapper.
            folders = [home / 'Tools' / 'Godot']
            if os.environ.get('ProgramFiles'):
                folders.append(Path(os.environ['ProgramFiles']) / 'Godot')
            if os.environ.get('LOCALAPPDATA'):
                folders.append(Path(os.environ['LOCALAPPDATA']) / 'Programs' / 'Godot')
            for folder in folders:
                paths.extend(sorted(folder.glob('Godot_v4.7*-stable_win64.exe'), reverse=True))
    elif key == 'adb':
        sdks = [Path(os.environ[e]) for e in ('ANDROID_HOME', 'ANDROID_SDK_ROOT') if os.environ.get(e)]
        if os.environ.get('LOCALAPPDATA'):
            sdks.append(Path(os.environ['LOCALAPPDATA']) / 'Android/Sdk')
        sdks += [home / 'Library/Android/sdk', home / 'Android/Sdk']
        paths = [sdk / 'platform-tools/adb' for sdk in sdks]
    else:
        return []
    return [str(p) for p in paths]


def find_program(key: str, env: str, names: list[str], hint: str) -> str:
    """A program's path: from local.json, then an environment variable, then PATH or standard installs."""
    path = load_local().get(key) or os.environ.get(env)
    if not path:
        path = next((found for n in [*names, *default_paths(key)] if (found := shutil.which(n))), None)
    if not path or not Path(path).exists():
        sys.exit(f'Cannot find {key}. {hint}')
    return path


def blender() -> str:
    return find_program('blender', 'BLENDER', ['blender'],
                        'Run "python tools/setup.py", or set the BLENDER environment variable.')


def godot() -> str:
    return find_program('godot', 'GODOT', ['godot', 'godot4'],
                        'Run "python tools/setup.py", or set the GODOT environment variable.')


def adb() -> str:
    return find_program('adb', 'ADB', ['adb'],
                        'Install the Android platform tools, then run "python tools/setup.py".')


def run_blender(script: str, *args, blend: Path | None = None) -> None:
    """Run one of the scripts in tools/blender in the background, stopping the build if it fails."""
    command = [blender(), '-b', '--factory-startup']
    if blend:
        command.append(str(blend))
    command += ['--python-exit-code', '1', '--python', str(ROOT / 'tools' / 'blender' / script), '--']
    command += [str(a) for a in args]
    result = subprocess.run(command, stdin=subprocess.DEVNULL, capture_output=True, text=True,
                            encoding='utf-8', errors='replace')
    for line in result.stdout.splitlines():
        if line.startswith(('ROOM', 'PROP', 'PART', 'BAKED', 'IMPORTED', 'WARNING', 'ERROR')):
            print('   ', line)
    if result.returncode != 0:
        print(result.stdout[-3000:], result.stderr[-3000:], sep='\n')
        sys.exit(f'Blender step {script} failed.')
