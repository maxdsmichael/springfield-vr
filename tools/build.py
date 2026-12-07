"""Builds the house: the one command to run after changing a room spec.

    python tools/build.py              every room in house.json, and its test room (the gym)
    python tools/build.py tv-room      one room

Steps: check the specs, import the game house from your own game files (once, or when the file
changes), build each room, bake its ink outlines into godot/generated, check sizes and shots, and
write godot/generated/house.json for the app. Run tools/setup.py first to say where things are.
"""
import json
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import check  # noqa: E402
import validate  # noqa: E402
from config import GAME_BLEND, GENERATED, OUT, ROOMS, ROOT, godot, load_local, run_blender  # noqa: E402

FACING_YAW = {'north': 0, 'west': 90, 'south': 180, 'east': -90}   # Godot's yaw: counter-clockwise from north


def import_game() -> None:
    local = load_local()
    game = local.get('house_fbx') or local.get('game')   # ponytail: the FBX wins until import_game.py reads zone13.str
    if not game or not Path(game).is_file():
        sys.exit('No game files set. Run "python tools/setup.py" and point it at your own copy (docs/game-files.md).')
    if GAME_BLEND.exists() and GAME_BLEND.stat().st_mtime > Path(game).stat().st_mtime:
        return
    print('importing the game house from', game)
    run_blender('import_game.py', game, GAME_BLEND)


def build_room(room: str) -> bool:
    print('building', room)
    built = OUT / 'rooms' / room
    run_blender('build_room.py', ROOMS / room / 'spec.json', built, blend=GAME_BLEND)
    run_blender('bake_ink.py', GENERATED / room, blend=built / 'room.blend')
    return check.main(room, approve=False) == 0


def godot_box(low, high) -> list:
    """A box in house coordinates (x east, y north, z up) as Godot's low and high corners (x, z, -y)."""
    return [[low[0], low[2], -high[1]], [high[0], high[2], -low[1]]]


def house_layout(rooms: list[str]) -> dict:
    """Where each room is, and the openings you can see from one room into another, for the app's
    "draw only what can be seen" (godot/lib/room_view.gd). All in Godot coordinates.

    A room is a box from its floor up to the floor above it, so a head on the stairs is always in one.
    A portal is a box round an opening that two rooms share, through both walls: an arch, a square
    opening or a doorway (with the door that can shut it), or a floor hole over a flight of stairs,
    from the ceiling below to the floor above. A window is a box round a window, through its wall:
    looking out through it, the outside walls of other rooms can be seen.

    An outdoor room's box is its "view" box (docs/room-spec.md, "Outdoors"): wherever an eye can be,
    a head leaning out over the yard's edge or a camera in the street. From outside every box, the app
    draws everything. Its "yards" entry is the ground you walk on, where the app opens the slab."""
    specs = {room: json.loads((ROOMS / room / 'spec.json').read_text(encoding='utf-8')) for room in rooms}
    floor = {}
    for room, spec in specs.items():
        ox, oy, oz = (list(spec.get('offset', [0, 0])) + [0])[:3]
        floor[room] = (ox, oy, oz, ox + spec['size'][0], oy + spec['size'][1])

    def overlaps(a, b) -> bool:   # two [x0, y0, x1, y1] footprints share some floor
        return min(a[2], b[2]) > max(a[0], b[0]) and min(a[3], b[3]) > max(a[1], b[1])

    layout = {'rooms': {}, 'portals': [], 'windows': [], 'yards': {}}
    for room, spec in specs.items():
        ox, oy, oz, x1, y1 = floor[room]
        above = [f[2] for other, f in floor.items() if f[2] > oz + 0.5 and overlaps((ox, oy, x1, y1), (f[0], f[1], f[3], f[4]))]
        top = min(above) if above else oz + spec['ceiling']
        layout['rooms'][room] = godot_box((ox, oy, oz), (x1, y1, top))
        if 'outdoors' in spec:   # a yard: you walk on the room's own floor, but an eye can be anywhere in its "view" box
            layout['yards'][room] = godot_box((ox, oy, oz), (x1, y1, oz))
            (vx0, vy0), (vx1, vy1) = spec['outdoors'].get('view', [[0, 0], spec['size']])
            layout['rooms'][room] = godot_box((ox + vx0, oy + vy0, oz), (ox + vx1, oy + vy1, top))
    for room, spec in specs.items():
        for op in spec['openings']:
            if op['type'] == 'window' and 'outdoors' in spec:   # the house's window seen from outside: it looks in, at glass
                continue
            if op['type'] == 'window':   # a window looks out, so the outside walls of other rooms can show through it
                axis, face, b0, b1, z, way = validate.wall_line(spec, op)
                through = sorted([face, face + way * spec['wall_thickness']])
                z0 = z + op['sill']
                low, high = ([through[0], b0, z0], [through[1], b1, z0 + op['height']]) if axis == 'x' else ([b0, through[0], z0], [b1, through[1], z0 + op['height']])
                layout['windows'].append({'room': room, 'box': godot_box(low, high)})
                continue
            if not op.get('open'):
                continue
            for other, q in validate.meeting(room, spec, op, specs):
                if other < room:   # each shared opening once, from the room whose name sorts first
                    continue
                axis, face, b0, b1, z, way = validate.wall_line(spec, op)
                c0, c1 = max(b0, validate.wall_line(specs[other], q)[2]), min(b1, validate.wall_line(specs[other], q)[3])
                through = sorted([face, face + way * (spec['wall_thickness'] + specs[other]['wall_thickness'])])
                low, high = ([through[0], c0, z], [through[1], c1, z + op['height']]) if axis == 'x' else ([c0, through[0], z], [c1, through[1], z + op['height']])
                portal = {'rooms': [room, other], 'box': godot_box(low, high)}
                door = (room, op) if 'door' in op else (other, q) if 'door' in q else None
                if door:
                    portal['door'] = [door[0], door[1]['name'] + ' door']   # the build names a door for its opening
                layout['portals'].append(portal)
        for (hx0, hy0), (hx1, hy1) in spec.get('floor_holes', []):
            ox, oy, oz = floor[room][:3]
            hole = (ox + hx0, oy + hy0, ox + hx1, oy + hy1)
            below = [other for other, f in floor.items() if f[2] < oz - 0.5 and overlaps(hole, (f[0], f[1], f[3], f[4]))]
            for other in below:
                ceiling = floor[other][2] + specs[other]['ceiling']
                layout['portals'].append({'rooms': [other, room], 'box': godot_box((hole[0], hole[1], min(ceiling, oz)), (hole[2], hole[3], oz))})
    return layout


def write_house_manifest(house: dict) -> None:
    """What the app needs to know: which rooms to load and where you start, in Godot coordinates, and
    where the rooms are and what can be seen from one into another (house_layout)."""
    def start(spawn: dict) -> dict:   # "at" is [x, y] on the room's floor, or [x, y, z] standing on something z high (a front step)
        spec = json.loads((ROOMS / spawn['room'] / 'spec.json').read_text(encoding='utf-8'))
        ox, oy, oz = (list(spec.get('offset', [0, 0])) + [0])[:3]
        x, y, z = (list(spawn['at']) + [0])[:3]
        return {'spawn': [ox + x, oz + z, -(oy + y)], 'spawn_yaw': FACING_YAW[spawn['facing']]}

    manifest = {'rooms': house['rooms'], **start(house['spawn']), 'layout': house_layout(house['rooms'])}
    if (GENERATED / house['gym']['room'] / 'room.glb').exists():   # the app can load it alone: see godot/house.gd
        manifest['gym'] = {'room': house['gym']['room'], **start(house['gym'])}
    (GENERATED / 'house.json').write_text(json.dumps(manifest, indent=1), encoding='utf-8')


def import_into_godot() -> None:
    """Let Godot import the new files, so the editor and exports see them without opening the project first."""
    if not load_local().get('godot'):
        print('(skipping the Godot import: no Godot set in local.json)')
        return
    subprocess.run([godot(), '--headless', '--xr-mode', 'off', '--path', str(ROOT / 'godot'), '--import'],
                   stdin=subprocess.DEVNULL, capture_output=True, timeout=600)


def main(rooms: list[str]) -> int:
    house = json.loads((ROOT / 'house.json').read_text(encoding='utf-8'))
    rooms = rooms or house['rooms'] + [house['gym']['room']]
    if validate.main(rooms) != 0:
        return 1
    import_game()
    GENERATED.mkdir(parents=True, exist_ok=True)
    failed = [room for room in rooms if not build_room(room)]
    write_house_manifest(house)
    import_into_godot()
    print('built:', ', '.join(rooms), '| checks failed:', ', '.join(failed) if failed else 'none')
    return 1 if failed else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
