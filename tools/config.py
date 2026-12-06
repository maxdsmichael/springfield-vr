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


def find_program(key: str, env: str, names: list[str], hint: str) -> str:
    """A program's path: from local.json, then an environment variable, then PATH."""
    path = load_local().get(key) or os.environ.get(env)
    if not path:
        path = next((shutil.which(n) for n in names if shutil.which(n)), None)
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
    android_studio = Path(os.environ.get('LOCALAPPDATA', '~')).expanduser() / 'Android/Sdk/platform-tools/adb'
    return find_program('adb', 'ADB', ['adb', str(android_studio)],   # Android Studio's default place on Windows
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
