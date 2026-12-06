"""Builds the house: the one command to run after changing a room spec.

    python tools/build.py              every room in house.json, and its test room (the gym)
    python tools/build.py tv-room      one room

Steps: check the specs, import the game house from your own game files (once, or when the file
changes), build each room, bake its ink outlines into godot/generated, check sizes and shots, and
write godot/generated/house.json for the app. Run tools/setup.py first to say where things are.
"""
import hashlib
import json
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

sys.path.insert(0, str(Path(__file__).resolve().parent))
import check  # noqa: E402
import game_files
import validate  # noqa: E402
from config import GAME_BLEND, GENERATED, OUT, ROOMS, ROOT, godot, load_local, run_blender  # noqa: E402

FACING_YAW = {'north': 0, 'west': 90, 'south': 180, 'east': -90}   # Godot's yaw: counter-clockwise from north


def import_game() -> None:
    local = load_local()
    source = local.get('game_source') or local.get('house_fbx') or local.get('game')
    if not source:
        sys.exit('Choose your PS3 folder or ZIP in Build house, or run "python tools/setup.py". '
                 'You can also build the practice room with "python tools/build.py gym".')
    from ps3_stream import FormatError
    from ps3_textures import export

    OUT.mkdir(parents=True, exist_ok=True)
    try:
        found = game_files.find(source)
        with TemporaryDirectory(dir=OUT) as temp:
            stage = Path(temp)
            staged_blend = stage / 'game.blend'
            stamp = OUT / 'game-source.sha256'
            if found.kind == 'fbx':
                # FBX textures can live beside the export and change independently.
                run_blender('import_game.py', found.path, staged_blend)
                stamp.unlink(missing_ok=True)
            else:
                zone, hub = stage / 'zone13.str', stage / 'hub.str'
                zone.write_bytes(found.read())
                hub.write_bytes(found.palette_archive().read())
                digest = hashlib.sha256()
                scripts = Path(__file__).resolve().parent
                for path in (zone, hub, scripts / 'ps3_stream.py', scripts / 'ps3_house.py',
                             scripts / 'ps3_textures.py', scripts / 'blender/import_game.py'):
                    digest.update(hashlib.sha256(path.read_bytes()).digest())
                key = digest.hexdigest()
                if GAME_BLEND.is_file() and stamp.is_file() and stamp.read_text() == key:
                    return
                print('Importing furniture and textures from the PS3 archives.', flush=True)
                export(zone, hub, stage)
                run_blender('import_game.py', zone, staged_blend, stage)
                stamp.unlink(missing_ok=True)
            staged_blend.replace(GAME_BLEND)
            if found.kind == 'ps3':
                stamp.write_text(key)
    except (game_files.NotFound, FormatError) as exc:
        sys.exit(str(exc))


def build_room(room: str, needs_game: bool) -> bool:
    print('building', room)
    built = OUT / 'rooms' / room
    run_blender('build_room.py', ROOMS / room / 'spec.json', built, blend=GAME_BLEND if needs_game else None)
    run_blender('bake_ink.py', GENERATED / room, blend=built / 'room.blend')
    return check.main(room, approve=False) == 0


def write_house_manifest(house: dict) -> None:
    """What the app needs to know: which rooms to load and where you start, in Godot coordinates."""
    def start(spawn: dict) -> dict:
        spec = json.loads((ROOMS / spawn['room'] / 'spec.json').read_text(encoding='utf-8'))
        ox, oy, oz = (list(spec.get('offset', [0, 0])) + [0])[:3]
        x, y = spawn['at']
        return {'spawn': [ox + x, oz, -(oy + y)], 'spawn_yaw': FACING_YAW[spawn['facing']]}

    def built(room: str) -> bool:
        return all((GENERATED / room / file).is_file() for file in ('room.glb', 'ink.glb'))

    rooms = [room for room in house['rooms'] if built(room)]
    gym = house['gym']
    spawn = house['spawn']
    if spawn['room'] not in rooms:
        if rooms:
            spec = json.loads((ROOMS / rooms[0] / 'spec.json').read_text(encoding='utf-8'))
            at = spec['cameras'][0]['eye'][:2] if spec['cameras'] else [n / 2 for n in spec['size']]
            spawn = {'room': rooms[0], 'at': at, 'facing': 'north'}
        elif built(gym['room']):
            rooms, spawn = [gym['room']], gym
        else:
            sys.exit('Add the room to house.json so the app can load it.')
    manifest = {'rooms': rooms, **start(spawn)}
    if built(gym['room']):
        manifest['gym'] = {'room': gym['room'], **start(gym)}
    (GENERATED / 'house.json').write_text(json.dumps(manifest, indent=1), encoding='utf-8')


def import_into_godot() -> None:
    """Let Godot import the new files, so the editor and exports see them without opening the project first."""
    if not load_local().get('godot'):
        print('(skipping the Godot import: no Godot set in local.json)')
        return
    result = subprocess.run([godot(), '--headless', '--xr-mode', 'off', '--path', str(ROOT / 'godot'), '--import'],
                            stdin=subprocess.DEVNULL, capture_output=True, text=True, encoding='utf-8',
                            errors='replace', timeout=600)
    log = result.stdout + result.stderr
    if result.returncode or 'SCRIPT ERROR:' in log:
        sys.exit('Godot import failed:\n' + log[-6000:])


def main(rooms: list[str]) -> int:
    house = json.loads((ROOT / 'house.json').read_text(encoding='utf-8'))
    rooms = rooms or house['rooms'] + [house['gym']['room']]
    if validate.main(rooms) != 0:
        return 1
    needs_game = {}
    for room in rooms:
        spec = json.loads((ROOMS / room / 'spec.json').read_text(encoding='utf-8'))
        needs_game[room] = bool(spec.get('textures')) or any('game' in p['source'] for p in spec['props'])
    if any(needs_game.values()):
        import_game()
    GENERATED.mkdir(parents=True, exist_ok=True)
    failed = [room for room in rooms if not build_room(room, needs_game[room])]
    write_house_manifest(house)
    import_into_godot()
    print('built:', ', '.join(rooms), '| checks failed:', ', '.join(failed) if failed else 'none')
    return 1 if failed else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
