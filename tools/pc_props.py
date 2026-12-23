"""The props drawn for the PC (tools/blender/pc_props). docs/pc-props.md explains the drawings.

    python tools/pc_props.py preview trash_can kitchen/fridge    before and after, as out/pc_props/<name>.png
        --old                   only the old shape, for a prop that nobody drew yet
        --near 0,0,120,40       a close look: 40 mm around that point of the drawing (one prop)
    python tools/pc_props.py check [trash_can ...]               every place that uses these drawings (or all of them)
    python tools/pc_props.py parts dishwasher                    the boxes and paints of the old shape's pieces, in millimetres
    python tools/pc_props.py uses trash_can                      which rooms show that model, and how
    python tools/pc_props.py list [room ...]                     each prop, its model, and the module that draws it
    python tools/pc_props.py bake [room ...]                     draws the props again into the built rooms, for the game

A name is a model of models/models.json, or room/part.
"""
import json
import os
import re
import socket
import subprocess
import sys
import time
from collections import defaultdict
from concurrent.futures import ProcessPoolExecutor, ThreadPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from config import OUT, ROOT, blender  # noqa: E402

SOURCE = ROOT / 'tools' / 'blender' / 'pc_props'
LOOKS = OUT / 'pc_props'
LANES = 5        # how many Blenders may run at the same time on one computer: each needs 1 GB on the graphics card
FIRST = ('kitchen', 'dining-room', 'living-room', 'tv-room', 'garage', 'basement')


def modules() -> dict:
    """name of a drawing -> the module that draws it"""
    found = {}
    for file in sorted(SOURCE.glob('*.py')):
        if file.stem not in ('__init__', 'kit', 'preview'):
            for call in re.findall(r'^@draw\((.*?)\)\s*$', file.read_text(encoding='utf-8'), re.M | re.S):
                for name in re.findall(r"""['"]([^'"]+)['"]""", call):
                    found[name] = file.stem
    return found


def specs() -> dict:
    rooms = {}
    for blend in sorted((OUT / 'rooms').glob('*/room.blend')):
        room = blend.parent.name
        if not room.startswith('town-'):
            rooms[room] = json.loads((blend.parent / 'spec.json').read_text(encoding='utf-8'))
    order = {r: i for i, r in enumerate(FIRST)}
    return dict(sorted(rooms.items(), key=lambda x: (order.get(x[0], 9), x[0])))


def uses(name: str, rooms: dict) -> list[tuple[str, dict]]:
    """The places that show this drawing. First the one that has the model's own colours and proportions."""
    if '/' in name:
        room, part = name.split('/', 1)
        found = [p for p in rooms[room]['props'] if p['name'] == part] if room in rooms else []
        return [(room, found[0] if found else {'name': part, 'source': {}})] if room in rooms else []
    found = [(room, p) for room, spec in rooms.items() for p in spec['props'] if p['source'].get('model') == name]
    return sorted(found, key=lambda u: ('colour' in u[1], len(u[1].get('fit', {})) != 1, 'add' in u[1]))


class Lane:
    """One of a few places in the queue, shared by every process on this computer. A place is a local port that nobody
    listens on: it comes free by itself when its owner stops, however that happens."""
    def __enter__(self):
        while True:
            for i in range(LANES):
                self.place = socket.socket()
                try:
                    self.place.bind(('127.0.0.1', 47610 + i))
                    return self
                except OSError:
                    self.place.close()
            time.sleep(.3)

    def __exit__(self, *_):
        self.place.close()


_said = []


def run(blend: Path, script: str, *args) -> str:
    with Lane():
        done = subprocess.run([blender(), '-b', str(blend), '--python-exit-code', '1', '--python', str(ROOT / 'tools' / 'blender' / script),
                               '--', *map(str, args)], stdin=subprocess.DEVNULL, capture_output=True, text=True, encoding='utf-8', errors='replace')
    if done.returncode:
        at = done.stderr.rfind('Traceback')
        said = (done.stderr[at:] if at >= 0 else done.stdout[-1500:] + done.stderr[-1500:]).strip()
        if said not in _said:          # once, not for every room
            _said.append(said)
            print(said)
    return done.stdout if not done.returncode else ''


def look(mode: str, items: list[tuple[str, str, str]], near: str = '-') -> list[dict]:
    """Runs the drawings of (label, room, part) in Blender, one Blender for each room. Answers what it said of each."""
    rooms, drawn, groups = specs(), modules(), defaultdict(list)
    for label, room, part in items:
        groups[room].append((label, part))

    def one(group):
        room, parts = group
        props = {p['name']: p['source'].get('model') for p in rooms[room]['props']}
        files = sorted({drawn[n] for label, part in parts for n in (label, f'{room}/{part}', props.get(part)) if n in drawn})
        text = run(OUT / 'rooms' / room / 'room.blend', 'pc_props/preview.py', mode, room, '|'.join(f'{n}={p}' for n, p in parts),
                   LOOKS / 'shots' / f'{os.getpid()}-{room}', '|'.join(files) or '-', near)
        # Blender's own messages sometimes land behind one of ours on the same line.
        said = [json.JSONDecoder().raw_decode(x[5:])[0] for x in text.splitlines() if x.startswith('LOOK {')]
        for line in text.splitlines():
            if line.startswith('LOOK ') and not line.startswith('LOOK {'):
                said.append({'label': line.split()[1], 'part': room, 'problems': [line[5:]]})
        return said or [{'label': n, 'part': f'{room}/{p}', 'problems': ['Blender failed, see above']} for n, p in parts]

    with ThreadPoolExecutor(LANES) as pool:
        return [x for said in pool.map(one, groups.items()) for x in said]


def preview(names: list[str], old: bool, near: str) -> int:
    from PIL import Image, ImageDraw
    rooms, items, bad = specs(), [], 0
    for name in names:
        at = uses(name, rooms)
        if at:
            items.append((name, at[0][0], at[0][1]['name']))
        else:
            print(f'{name}: no built room has it')
            bad = 1
    for said in look('old' if old else 'both', items, near):
        shots, rows = [Image.open(s).convert('RGB') for s in said.pop('shots', [])], said.pop('rows', [])
        if shots:
            sheet, w = shots[0], shots[0].width // 4
            if near != '-':
                w = shots[0].width
                sheet = Image.new('RGB', (4 * w, len(rows) * w))
                for i, shot in enumerate(shots):
                    sheet.paste(shot, (i % 4 * w, i // 4 * w))
            pen = ImageDraw.Draw(sheet)
            for i, row in enumerate(rows):
                words = f"{said['label']}  {row}" + (f", {said['triangles']} triangles" if row == 'new' else '')
                pen.text((8, i * w + 6), words, fill='white', stroke_width=2, stroke_fill='black')
            target = LOOKS / (said['label'].replace('/', '-').replace(' ', '_') + ('.old' if old else '') + '.png')
            sheet.save(target)
            print(target.as_posix())
        print(json.dumps(said))
        bad |= bool(said['problems'])
    return bad


def check(names: list[str]) -> int:
    rooms = specs()
    names = names or sorted(modules())
    items = [(f"{room}/{p['name']}", room, p['name']) for name in names for room, p in uses(name, rooms)]
    lost = [name for name in names if not uses(name, rooms)]
    bad = 0
    for said in look('check', list(dict.fromkeys(items))):
        if said['problems']:
            print(f"{said['part']}: {'; '.join(said['problems'])}")
            bad += 1
    for name in lost:
        print(f'{name}: no built room has it')
    print(f'{len(items)} places, {bad} with problems')
    return 1 if bad or lost else 0


def parts(names: list[str]) -> int:
    rooms = specs()
    for name in names:
        for room, p in uses(name, rooms)[:1]:
            text = run(OUT / 'rooms' / room / 'room.blend', 'pc_props/preview.py', 'parts', room, f"{name}={p['name']}", '-')
            print('\n'.join(line[5:] for line in text.splitlines() if line.startswith('PART ')))
    return 0


def show_uses(names: list[str]) -> int:
    rooms = specs()
    for name in names:
        for room, p in uses(name, rooms):
            extra = {k: p[k] for k in ('fit', 'rot', 'colour', 'tag', 'behaviour') if k in p}
            for key in ('split', 'add'):
                if key in p:
                    extra[key] = [x['name'] for x in p[key]]
            print(f"{room}/{p['name']}", json.dumps(extra))
    return 0


def table(only: list[str]) -> int:
    drawn = modules()
    for room, spec in specs().items():
        if not only or room in only:
            for p in spec['props']:
                name, model = f"{room}/{p['name']}", p['source'].get('model')
                print(f"{name:44} {model or 'game':20} {drawn.get(name) or drawn.get(model) or '-'}")
    return 0


def bake(only: list[str]) -> int:
    """Seconds for a room, where a whole build takes minutes."""
    import build
    import stuff
    rooms = only or [p.parent.name for p in sorted((OUT / 'rooms').glob('*/room.blend'))]

    def one(room: str) -> bool:
        folder = OUT / 'rooms' / room
        text = run(folder / 'room.blend', 'pc_edges.py', folder / 'spec.json', folder)
        line = next((x for x in text.splitlines() if x.startswith('PC rounded')), None)
        print(line or f'{room}: failed', flush=True)
        return bool(line)

    start = time.time()
    with ThreadPoolExecutor(LANES) as pool:
        fine = all(list(pool.map(one, rooms)))
    build.write_house_manifest(json.loads((ROOT / 'house.json').read_text(encoding='utf-8')))
    print(f'drawn after {time.time() - start:.0f} s', flush=True)
    known = stuff.FOLDER / 'stuff.json'
    names = list(stuff.shared()['stuffs'])
    if not known.is_file() or json.loads(known.read_text(encoding='utf-8'))['names'] != names:
        rooms = [p.parent.name for p in (OUT / 'rooms').glob('*/room.blend')] + ['fittings']      # the numbers of the stuffs moved
    stuff.draw_tiles()
    with ProcessPoolExecutor(LANES) as pool:
        list(pool.map(stuff.dress_room, rooms))
    print(f'dressed after {time.time() - start:.0f} s', flush=True)
    build.import_into_godot()
    print(f'imported after {time.time() - start:.0f} s', flush=True)
    return 0 if fine else 1


def main(args: list[str]) -> int:
    near, asked = '-', args[1:]
    if '--near' in args:
        i = args.index('--near')
        near = args[i + 1]
        del args[i:i + 2]
    names = [a for a in args[1:] if not a.startswith('--')]
    jobs = {'preview': lambda: preview(names, '--old' in args, near), 'check': lambda: check(names), 'uses': lambda: show_uses(names), 'parts': lambda: parts(names),
            'list': lambda: table(names), 'bake': lambda: bake(names)}
    if not args or args[0] not in jobs or args[0] in ('preview', 'uses', 'parts') and not names:
        sys.exit(__doc__)
    return jobs[args[0]]()


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
