"""Start the locally built pool room with the project's OpenXR player."""
import json
from pathlib import Path
import subprocess
import sys
from tkinter import messagebox

sys.path.insert(0, str(Path(__file__).resolve().parent / 'tools'))
from config import GENERATED, GODOT, godot


def command():
    manifest = GENERATED / 'house.json'
    if not manifest.is_file() or 'moes' not in json.loads(manifest.read_text(encoding='utf-8')):
        raise FileNotFoundError("Build the room first with python tools/build.py moes")
    return [godot(), '--path', str(GODOT), '--xr-mode', 'on', '--', '--moes']


if __name__ == '__main__':
    try:
        subprocess.Popen(command(), cwd=GODOT, creationflags=getattr(subprocess, 'CREATE_NO_WINDOW', 0))
    except (OSError, SystemExit, ValueError) as error:
        messagebox.showerror("Moe's pool", str(error))
