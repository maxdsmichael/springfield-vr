"""Builds the house: the one command to run after changing a room spec.

    python tools/build.py              every room in house.json, and its test room (the gym)
    python tools/build.py tv-room      one room

Steps: check the specs, import the game house from your own game files (once, or when the file
changes), build each room, bake its ink outlines into godot/generated, check sizes and shots, and
write godot/generated/house.json for the app. Run tools/setup.py first to say where things are.
"""
import filecmp
import hashlib
import json
import shutil
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

sys.path.insert(0, str(Path(__file__).resolve().parent))
import check  # noqa: E402
import driveway
import town
import game_files
import validate  # noqa: E402
from config import GAME_BLEND, GENERATED, MODELS, OUT, ROOMS, ROOT, godot, load_local, run_blender  # noqa: E402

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
            # Cache the optional print with this import. A different edition or
            # a legacy FBX must never inherit the previous game's label.
            label = stage / 'beer_label.png'
            if label.is_file():
                label.replace(OUT / label.name)
            else:
                (OUT / label.name).unlink(missing_ok=True)
            if found.kind == 'ps3':
                stamp.write_text(key)
    except (game_files.NotFound, FormatError) as exc:
        sys.exit(str(exc))


def build_room(room: str, needs_game: bool) -> bool:
    print('building', room)
    built = OUT / 'rooms' / room
    run_blender('build_room.py', ROOMS / room / 'spec.json', built, blend=GAME_BLEND if needs_game else None)
    run_blender('bake_ink.py', GENERATED / room, blend=built / 'room.blend')
    if room == 'kitchen':
        # The Quest preset includes each room's .bin files as raw bytes.
        label = OUT / 'beer_label.png'
        target = GENERATED / room / 'beer_label.bin'
        if needs_game and label.is_file():
            shutil.copyfile(label, target)
        else:
            target.unlink(missing_ok=True)
    if room == 'moes' or room.startswith('moes-'):
        source = load_local().get('tavern')
        scenery = GENERATED / room / 'tavern.glb'
        if source and Path(source).is_file():
            run_blender('tavern.py', source, ROOMS / room / 'spec.json', scenery, built / 'report.json')
        else:
            scenery.unlink(missing_ok=True)
            print('No local tavern study. Building a plain pool room.')
    passed = check.main(room, approve=False) == 0
    if room in ('front-porch', 'back-yard'):
        # Compare the unmodified house against its original clay reference
        # first. Build the PC street cut as its own room, with its own report.
        label = 'town-' + room
        yard = OUT / 'rooms' / label
        run_blender('build_room.py', ROOMS / room / 'spec.json', yard, '--town-yard',
                    blend=GAME_BLEND if needs_game else None)
        run_blender('bake_ink.py', GENERATED / label, blend=yard / 'room.blend')
        spec = json.loads((yard / 'spec.json').read_text(encoding='utf-8'))
        report = json.loads((yard / 'report.json').read_text(encoding='utf-8'))
        errors = check.check_sizes(spec, report)
        for issue in errors:
            print('PROBLEM', label, issue)
        passed = passed and not errors
    return passed


def godot_box(low, high) -> list:
    """A box in house coordinates (x east, y north, z up) as Godot's low and high corners (x, z, -y)."""
    return [[low[0], low[2], -high[1]], [high[0], high[2], -low[1]]]


def leaf_layout(spec: dict, ox: float, oy: float, oz: float) -> dict:
    """Tree crowns, low obstacles and changes of grade in the playable yard."""
    trees, edges, paths, plants = [], [], [], []

    def bounds(a, b, bottom=0, top=0):
        return godot_box((ox + a[0], oy + a[1], oz + bottom), (ox + b[0], oy + b[1], oz + top))

    for plant in spec.get('plantings', []):
        if plant.get('skyline'):
            continue  # Beyond the yard. Leaves will never run into these.
        x, y = plant['at']
        w, d, h = plant['size']
        if 'bark' in plant:
            base = plant['bottom']
            trees.append({'name': plant['name'], 'crown': bounds((x - w / 2, y - d / 2),
                          (x + w / 2, y + d / 2), base, base + h)})
            # Match the default tapered trunk in yard_meshes or the first custom branch.
            radius = plant['branches'][0][0][1] if plant.get('branches') else .075 * w
            plants.append(bounds((x - radius, y - radius), (x + radius, y + radius), 0, base))
        else:
            u, v = plant.get('to', (x, y))
            # The low lobe in yard_meshes narrows at the ground. The outer sprays overhang it.
            plants.append(bounds((min(x, u) - w * .41, min(y, v) - d * .41),
                                 (max(x, u) + w * .41, max(y, v) + d * .41), 0,
                                 plant.get('bottom', 0) + h))
    for box in spec.get('boxes', []):
        a, b = box['box']
        if a[2] > .05 or b[2] <= 0:
            continue
        if 'slope' in box or box['name'] == 'driveway apron':
            paths.append({'box': bounds(a, b, a[2], b[2]), 'up': box.get('slope', '')})
        elif b[2] <= .04:
            paths.append({'box': bounds(a, b, b[2], b[2]), 'up': ''})
        else:
            edges.append(bounds(a, b, a[2], b[2]))
    for stair in spec.get('stairs', []):
        edges.append(bounds(*stair['box'], 0, stair['rise']))
    # Low fixed parts matter. Using a prop's whole fitted box would stop
    # leaves under the mailbox door or the overhanging bowl of the birdbath.
    for prop in spec.get('props', []):
        if prop.get('tag') not in ('fixed', 'opens'):
            continue
        if prop['name'] in ('mailbox', 'cellar bulkhead'):
            at, fit = prop['at'], prop['fit']
            x, y = at['x'], at['y']
            w, d = fit['x'] / 2, fit['y'] / 2
            edges.append(bounds((x - w, y - d), (x + w, y + d), 0, fit['z']))
        for part in prop.get('add', []):
            if 'box' in part:
                a, b = part['box']
                if a[2] <= .01 < b[2]:
                    target = plants if part.get('shape') == 'round' else edges
                    target.append(bounds(a, b, a[2], b[2]))
    drive = [bounds(a, b, a[2] if 'slope' in box else b[2], b[2])
             for box in spec.get('boxes', []) if box['name'].startswith('driveway')
             for a, b in [box['box']]]
    yard = {'trees': trees, 'edges': edges, 'paths': paths, 'plants': plants, 'drive': drive}
    across, along = driveway.profile(spec)
    if across:
        yard['verges'] = {'x': [[ox + x, scale] for x, scale in across],
                          'z': [[-oy - y, height] for y, height in reversed(along)]}
    return yard


def house_layout(rooms: list[str], offsets=None) -> dict:
    """Where each room is, and the openings you can see from one room into another, for the app's
    "draw only what can be seen" (godot/lib/room_view.gd). All in Godot coordinates.

    A room is a box from its floor up to the floor above it, so a head on the stairs is always in one.
    A portal is a box round an opening that two rooms share, through both walls: an arch, a square
    opening or a doorway (with the door that can shut it), or a floor hole over a flight of stairs,
    from the ceiling below to the floor above. A window is a box round a window, through its wall:
    looking out through it, the outside walls of other rooms can be seen.

    An outdoor room's box is its "view" box (docs/room-spec.md, "Outdoors"): wherever an eye can be,
    a head leaning out over the yard's edge or a camera in the street. From outside every box, the app
    draws everything. Its "yards" entry is the ground you walk on, where the app opens the slab. Its
    "also" entry is more of both, beside the room's own floor (outdoors.also: a driveway): boxes from
    the ground up, where you walk and where an eye is in the yard.

    An open opening with a "shutter" has no other room's wall behind it: it leads straight out to the
    yard whose ground lies outside it, and its portal names the prop that shuts it (a roll-up garage
    door), as "shutter": [room, prop]."""
    specs = {room: json.loads((ROOMS / room / 'spec.json').read_text(encoding='utf-8')) for room in rooms}
    if offsets:
        for spec in specs.values():
            if 'town' in spec:
                town.yard_variant(spec)
    for room, shift in (offsets or {}).items():
        spec = specs[room]
        if len(shift) == 4:
            assert shift[3] == -90
            town.turn_tavern(spec)
        ox, oy, oz = (list(spec.get('offset', [0, 0])) + [0])[:3]
        spec['offset'] = [ox + shift[0], oy - shift[2], oz + shift[1]]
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
            if spec.get('plantings'):
                layout.setdefault('leaf_yards', {})[room] = leaf_layout(spec, ox, oy, oz)
            # Only flat paving catches the little rings. A sloping drive needs its own surface.
            for slab in spec.get('boxes', []):
                if slab.get('colour') not in ('concrete', 'street') or 'slope' in slab:
                    continue
                (ax, ay, _), (bx, by, z) = slab['box']
                if z < 0.1:
                    layout.setdefault('paving', []).append(godot_box((ox + ax, oy + ay, oz + z),
                                                                    (ox + bx, oy + by, oz + z)))
            # Share the builder's pitched roofs with the rain shadow and the gutters.
            for roof in spec['outdoors'].get('roofs', []):
                def roof_box(box):
                    (x0, y0), (x2, y2) = box
                    return godot_box((ox + x0, oy + y0, oz + roof['eave']),
                                     (ox + x2, oy + y2, oz + roof['ridge']))
                (x, y), far = roof['box']
                layout.setdefault('roofs', []).append({
                    'room': room, 'name': roof['name'], 'box': roof_box([[x, y - roof.get('verge', 0)], far]),
                    'axis': roof.get('axis', 'east'),
                    'cut': [roof_box(cut) for cut in roof.get('cut', [])]})
            (vx0, vy0), (vx1, vy1) = spec['outdoors'].get('view', [[0, 0], spec['size']])
            layout['rooms'][room] = godot_box((ox + vx0, oy + vy0, oz), (ox + vx1, oy + vy1, top))
            if spec['outdoors'].get('also'):
                def under(box) -> float:   # as high as the room, or the floor of a room built over it (an overhang)
                    return min([f[2] for f in floor.values() if f[2] > oz + 0.5 and overlaps(box, (f[0], f[1], f[3], f[4]))] + [top])
                more = [(ox + ax0, oy + ay0, ox + ax1, oy + ay1) for (ax0, ay0), (ax1, ay1) in spec['outdoors']['also']]
                layout.setdefault('also', {})[room] = [godot_box((m[0], m[1], oz), (m[2], m[3], under(m))) for m in more]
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
            if 'shutter' in op:
                axis, face, b0, b1, z, way = validate.wall_line(spec, op)
                deep = spec['wall_thickness'] * 2   # its own wall, and the yard's face on it
                mid, out = (b0 + b1) / 2, face + way * (deep + 0.3)
                x, y = (out, mid) if axis == 'x' else (mid, out)
                for yard, s in specs.items():
                    f = floor[yard]
                    grounds = [(f[0], f[1], f[3], f[4])] + [(f[0] + ax0, f[1] + ay0, f[0] + ax1, f[1] + ay1)
                                                            for (ax0, ay0), (ax1, ay1) in s.get('outdoors', {}).get('also', [])]
                    if 'outdoors' in s and yard != room and any(g[0] <= x <= g[2] and g[1] <= y <= g[3] for g in grounds):
                        through = sorted([face, face + way * deep])
                        low, high = ([through[0], b0, z], [through[1], b1, z + op['height']]) if axis == 'x' else ([b0, through[0], z], [b1, through[1], z + op['height']])
                        layout['portals'].append({'rooms': [room, yard], 'box': godot_box(low, high), 'shutter': [room, op['shutter']]})
        for (hx0, hy0), (hx1, hy1) in spec.get('floor_holes', []):
            ox, oy, oz = floor[room][:3]
            hole = (ox + hx0, oy + hy0, ox + hx1, oy + hy1)
            # The ceiling builder cuts only the footprint of stairs that rise through it.
            # Join the common aperture to the landing the flight actually reaches.
            for other, lower in specs.items():
                x, y, z = floor[other][:3]
                for stair in lower.get('stairs', []):
                    if stair['rise'] <= lower['ceiling'] or abs(z + stair['rise'] - oz) > 0.01:
                        continue
                    (sx0, sy0), (sx1, sy1) = stair['box']
                    opening = (max(hole[0], x + sx0), max(hole[1], y + sy0),
                               min(hole[2], x + sx1), min(hole[3], y + sy1))
                    if opening[0] < opening[2] and opening[1] < opening[3]:
                        box = godot_box((opening[0], opening[1], z + lower['ceiling']), (opening[2], opening[3], oz))
                        layout['portals'].append({'rooms': [other, room], 'box': box})
    return layout


def write_house_manifest(house: dict) -> None:
    """What the app needs to know: which rooms to load and where you start, in Godot coordinates, and
    where the rooms are and what can be seen from one into another (house_layout)."""
    def start(spawn: dict) -> dict:   # "at" is [x, y] on the room's floor, or [x, y, z] standing on something z high (a front step)
        spec = json.loads((ROOMS / spawn['room'] / 'spec.json').read_text(encoding='utf-8'))
        ox, oy, oz = (list(spec.get('offset', [0, 0])) + [0])[:3]
        x, y, z = (list(spawn['at']) + [0])[:3]
        return {'spawn': [ox + x, oz + z, -(oy + y)], 'spawn_yaw': FACING_YAW[spawn['facing']]}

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
        elif built(gym['room']) or built('moes'):
            spawn = gym if built(gym['room']) else house['moes']
            rooms = [spawn['room']]
        else:
            sys.exit('Add the room to house.json so the app can load it.')
    # Only the rooms built in this checkout are loaded, and only they are in the layout: a portal leads
    # to a room the app has. (A fresh checkout may have just the gym, or one room built without game files.)
    manifest = {'rooms': rooms, **start(spawn), 'layout': house_layout(rooms), 'acoustics': {}}
    surveyed = set(rooms)
    for destination in ('gym', 'moes'):
        entry = house.get(destination)
        if entry and built(entry['room']):
            manifest[destination] = {'room': entry['room'], **start(entry)}
            group = [name for name in entry.get('rooms', [entry['room']]) if built(name)]
            surveyed.update(group)
            if len(group) > 1:
                manifest[destination].update(rooms=group, layout=house_layout(group))
    # Keep the practice room and its tests at their own origin. Only the
    # separate PC scene turns the rooms, their windows and their portals.
    if all(built(r) for r in (*house['rooms'], *town.PLACES, *house['moes']['rooms'], 'town-front-porch', 'town-back-yard')):
        shifts = {room: town.TAVERN for room in house['moes']['rooms']}
        group = rooms + list(town.PLACES) + list(shifts)
        layout = house_layout(group, shifts)
        layout['shifts'] = shifts
        layout['town_rooms'] = list(town.PLACES) + list(shifts)
        manifest['town'] = {'rooms': group, **start(spawn), 'layout': layout, **town.street_plan(ROOMS)}
        surveyed.update(group)
    for name in sorted(surveyed):
        report = OUT / 'rooms' / name / 'report.json'
        if report.is_file():
            profile = json.loads(report.read_text(encoding='utf-8')).get('acoustics')
            if profile:
                manifest['acoustics'][name] = profile
    (GENERATED / 'house.json').write_text(json.dumps(manifest, indent=1), encoding='utf-8')
    build_pc_detail(rooms, sorted(surveyed - set(rooms)))


def build_pc_detail(rooms: list[str], others: list[str] = ()) -> None:
    """Keep visual alternatives separate from the collision meshes and the Quest export."""
    folder = GENERATED / 'pc_detail'
    folder.mkdir(exist_ok=True)
    models = validate.load_models()
    props, roofs, fittings = {}, {}, {}
    edges, floors = {}, {}
    used = set()
    for room in rooms:
        spec = json.loads((ROOMS / room / 'spec.json').read_text(encoding='utf-8'))
        if spec.get('pc_meshes'):
            fittings[room] = spec['pc_meshes']
            used.add('fittings')
        if spec.get('pc_edges_mm'):
            floors[room] = [spec.get('floor_surface', 'wood'), spec.get('floor_tiles', 0)]
        for prop in spec['props']:
            if prop['name'] in fittings.get(room, {}):
                continue
            key = prop.get('source', {}).get('model')
            if not key or 'pc_' + key not in models:
                continue
            # A stretched bowl can be a machine part. Only use whole, uniformly scaled props.
            if len(prop.get('fit', {})) != 1 or any(k in prop for k in ('split', 'add', 'grow')):
                continue
            props.setdefault(room, {})[prop['name']] = [key, prop.get('rot', 0)]
            used.add(key)
        for roof in spec.get('outdoors', {}).get('roofs', []):
            roofs.setdefault(room, []).append(roof['name'])
    # Props drawn for the PC and soft edges. The gym, the shops and the neighbours' houses have them too.
    for room in (*rooms, *others):
        built = OUT / 'rooms' / room
        if not (built / 'edges.json').is_file() or not (built / 'edges.glb').is_file():
            continue
        names = json.loads((built / 'edges.json').read_text(encoding='utf-8'))
        if names:
            edges[room] = names
            target = folder / (room + '.glb')
            if not target.exists() or not filecmp.cmp(built / 'edges.glb', target, shallow=False):
                shutil.copyfile(built / 'edges.glb', target)
    for key in sorted(used):
        source = MODELS / models['pc_' + key]['file']
        target = folder / (key + '.glb')
        if not target.exists() or not filecmp.cmp(source, target, shallow=False):
            shutil.copyfile(source, target)
    data = {'props': props, 'roofs': roofs, 'fittings': fittings, 'edges': edges, 'floors': floors}
    (folder / 'detail.json').write_text(json.dumps(data, indent=1), encoding='utf-8')


def build_stuff() -> None:
    """The PC's copies of the rooms, with what everything is made of (docs/materials.md)."""
    subprocess.run([sys.executable, str(Path(__file__).with_name('stuff.py'))], check=True)


def import_into_godot() -> None:
    """Let Godot import the new files, so the editor and exports see them without opening the project first."""
    if not load_local().get('godot'):
        print('(skipping the Godot import: no Godot set in local.json)')
        return
    print('Importing rooms into Godot.', flush=True)
    result = subprocess.run([godot(), '--headless', '--xr-mode', 'off', '--path', str(ROOT / 'godot'), '--import'],
                            stdin=subprocess.DEVNULL, capture_output=True, text=True, encoding='utf-8',
                            errors='replace', timeout=600)
    log = result.stdout + result.stderr
    if result.returncode or 'SCRIPT ERROR:' in log:
        sys.exit('Godot import failed:\n' + log[-6000:])


def main(rooms: list[str]) -> int:
    if '--clean' in rooms:
        sys.exit('The furnished house requires your PS3 copy. Run Build house.pyw or use "python tools/build.py gym" for the practice room.')
    house = json.loads((ROOT / 'house.json').read_text(encoding='utf-8'))
    rooms = rooms or house['rooms'] + [house['gym']['room'], house['moes']['room']] + list(town.PLACES)
    if 'moes' in rooms:
        rooms = list(dict.fromkeys(rooms + house['moes']['rooms']))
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
    build_stuff()
    import_into_godot()
    print('built:', ', '.join(rooms), '| checks failed:', ', '.join(failed) if failed else 'none')
    return 1 if failed else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
