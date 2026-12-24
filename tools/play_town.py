"""Launch the PC town. OpenXR is opt-in so unattended jobs stay quiet."""
import argparse
import json
import subprocess
from pathlib import Path

from config import GODOT, GENERATED, godot


def command(vr=False):
    engine = Path(godot())
    if engine.name.endswith('_console.exe'):
        windowed = engine.with_name(engine.name.replace('_console.exe', '.exe'))
        if windowed.is_file():
            engine = windowed
    options = ['--xr-mode', 'on' if vr else 'off', '--path', str(GODOT),
               '--rendering-method', 'forward_plus', '--rendering-driver', 'vulkan']
    if not vr:
        options += ['--windowed', '--resolution', '1440x900']
    args = ['--pc-detail']
    if vr:
        args.append('--require-xr')
    return [str(engine), *options, 'res://town/main.tscn', '--', *args]


def run():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument('--vr', action='store_true', help='Use the active PC OpenXR runtime')
    mode.add_argument('--desktop', action='store_true', help='Start with mouse and keyboard (default)')
    start = parser.add_mutually_exclusive_group()
    start.add_argument('--seasons', action='store_true', help='Open the desktop season picker on arrival')
    start.add_argument('--organ', action='store_true', help='Start at the organ bench in First Church')
    start.add_argument('--organ-play', action='store_true', help='Start at First Church and play the local MIDI recital')
    start.add_argument('--band-play', action='store_true', help='Start at the school podium and play the local band score')
    parser.add_argument('--midi-band', action='store_true', help='Use concert.mid even with an orchestra book installed')
    parser.add_argument('--marimba', action='store_true', help='Play the xylophone part on marimba')
    parser.add_argument('--check', action='store_true', help='Check local files without starting the runtime')
    args = parser.parse_args()
    cmd = command(args.vr)
    if args.seasons and not args.vr:
        cmd.append('--seasons')
    if args.organ:
        cmd.append('--organ')
    if args.organ_play:
        cmd.append('--organ-play')
    if args.band_play:
        cmd.append('--band-play')
    if args.midi_band:
        cmd.append('--midi-band')
    if args.marimba:
        cmd.append('--marimba')
    if not Path(cmd[0]).is_file():
        parser.error('Configure the desktop engine with tools/setup.py.')
    for name in ('main.tscn', 'start.gd', 'city.tscn', 'main.gd'):
        if not (GODOT/'town'/name).is_file():
            parser.error('Missing town scene or script ' + name)
    manifest = GENERATED / 'house.json'
    plan = json.loads(manifest.read_text(encoding='utf8')) if manifest.is_file() else {}
    town = plan.get('town', {})
    if not town.get('lots') or not town.get('rooms'):
        parser.error('Build the town first with python tools/build.py')
    missing = [room for room in town['rooms'] if not (GENERATED/room/'room.glb').is_file()]
    if missing:
        parser.error('Build missing rooms with python tools/build.py ' + ' '.join(missing))
    if args.check:
        print('PC town files ready for', 'OpenXR (runtime untested)' if args.vr else 'desktop')
        return
    subprocess.Popen(cmd, cwd=GODOT, stdin=subprocess.DEVNULL)


if __name__ == '__main__':
    run()
