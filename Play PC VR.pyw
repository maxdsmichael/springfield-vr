"""Launch the locally built house in PC VR, standing in the TV room."""
import json
from pathlib import Path
import subprocess
import sys
from tkinter import messagebox

sys.path.insert(0, str(Path(__file__).resolve().parent / 'tools'))
from config import GENERATED, GODOT, godot


def command():
    detail = GENERATED / 'pc_detail' / 'detail.json'
    if not detail.exists() or 'tv-room' not in json.loads(detail.read_text(encoding='utf-8'))['props']:
        raise FileNotFoundError('Run Build house.pyw to build the TV room and its PC models first.')
    return [godot(), '--path', str(GODOT), '--xr-mode', 'on',
            '--rendering-method', 'forward_plus', '--rendering-driver', 'vulkan',
            '--', '--pc-detail', '--start-tv']


if __name__ == '__main__':
    try:
        subprocess.Popen(command(), cwd=GODOT, creationflags=getattr(subprocess, 'CREATE_NO_WINDOW', 0))
    except (OSError, SystemExit, ValueError) as error:
        messagebox.showerror('Springfield VR', str(error))
