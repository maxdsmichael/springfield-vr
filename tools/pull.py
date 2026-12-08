"""Placing things by hand: reads what you moved in Blender back into the room's spec.

    python tools/build.py <room>         builds out/rooms/<room>/room.blend
    (open that file in Blender, move things, save)
    python tools/pull.py <room>          writes the new places into rooms/<room>/spec.json
    python tools/build.py <room>         rebuilds from the spec, as always

The spec stays the source of truth: the .blend is only a way to edit it, and the next build replaces it.
Only the numbers that changed are rewritten, so the rest of the spec keeps its layout. What can be pulled:

    a prop       moved, turned about the upright axis (R Z), or scaled evenly (S)
    a prop with parts measured in the room ("split", "add", "grow", "tap")    moved only: its parts' points move with it
    a box        moved, or scaled along any axis

Anything else that was moved is named and left alone. docs/placing-by-hand.md walks through it.
"""
import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import validate  # noqa: E402
from config import OUT, ROOMS, run_blender  # noqa: E402

MM = 0.0005                                                   # nearer than this, it wasn't moved
POINTS = {'box', 'line', 'rail', 'pivot', 'about', 'spout', 'basins'}   # keys whose numbers are points in the room
PARTS = ('split', 'add', 'grow', 'tap')                       # where a prop keeps such points


def tidy(n: float, places: int = 3):
    n = round(n, places)
    return int(n) if n == int(n) and places < 3 else n


def point_edits(value, d: list, path: tuple) -> list:
    """An edit for every point under `value` that moving by `d` changes."""
    edits = []
    if isinstance(value, dict):
        for k, v in value.items():
            edits += points_in(v, d, path + (k,)) if k in POINTS else point_edits(v, d, path + (k,))
    elif isinstance(value, list):
        for i, v in enumerate(value):
            edits += point_edits(v, d, path + (i,))
    return edits


def points_in(value, d: list, path: tuple) -> list:
    if len(value) == 3 and all(isinstance(n, (int, float)) for n in value):
        return [(path + (i,), round(value[i] + d[i], 4)) for i in range(3) if d[i]]
    return [e for i, v in enumerate(value) for e in points_in(v, d, path + (i,))]


def pull_prop(prop: dict, placed: list, now: dict, offset: list) -> tuple[list, str]:
    """The edits to one prop's entry, and a word about them. Paths are inside the entry."""
    d = [round(now['at'][i] - placed[i], 3) for i in range(3)]
    turn = round(now['rot'][2], 1)
    k = sum(now['scale']) / 3
    scaled = abs(k - 1) > 0.001
    if not (any(d) or turn or scaled or max(abs(a) for a in now['rot'][:2]) > 0.05):
        return [], ''
    if max(abs(a) for a in now['rot'][:2]) > 0.05:
        return [], 'is tilted: a spec can only turn a prop about the upright axis (R Z). Not pulled'
    if max(now['scale']) - min(now['scale']) > 0.002 * k:
        return [], 'is stretched: scale a prop evenly (S), or change its "fit" in the spec. Not pulled'
    has_parts = [key for key in PARTS if key in prop]
    if has_parts and (turn or scaled):
        return [], 'has parts measured in the room (%s): it can be moved from Blender, not turned or resized. Not pulled' % ', '.join(has_parts)

    edits, said = [], []
    if turn:
        edits.append((('rot',), tidy((prop.get('rot', 0) + turn) % 360, 1)))
        said.append('rot %s' % edits[-1][1])
    if scaled:
        edits.append((('fit',), {a: tidy(v * k) for a, v in prop['fit'].items()}))
        said.append('fit %s' % edits[-1][1])

    # Its foot: the bottom centre of the box round it, which is what "at" places.
    if turn or scaled:
        foot = [(now['lo'][0] + now['hi'][0]) / 2 - offset[0], (now['lo'][1] + now['hi'][1]) / 2 - offset[1], now['lo'][2] - offset[2]]
    else:
        foot = [now['at'][i] - offset[i] for i in range(3)]
    old = prop['at']
    flush = old.get('flush')
    across = {'west': 0, 'east': 0, 'south': 1, 'north': 1}.get(flush)   # the axis the wall fixes
    at = {}
    if flush and not (turn or scaled or d[across]):
        for i, axis in enumerate('xy'):
            if axis in old or (i != across and d[i]):
                at[axis] = tidy(foot[i]) if d[i] else old[axis]
        at['flush'] = flush
    else:
        for i, axis in enumerate('xy'):
            at[axis] = tidy(foot[i]) if d[i] or flush or turn or axis not in old else old[axis]
    z = old.get('z', 'floor')
    hangs = z == 'ceiling' or (isinstance(z, dict) and 'centre' in z)   # its bottom follows its height
    if d[2] or (scaled and hangs):
        z = {'bottom': tidy(foot[2])} if abs(foot[2]) > MM else 'floor'
    if z != 'floor':
        at['z'] = z
    if at != old:
        edits.append((('at',), at))
        said.append('at %s' % json.dumps(at))
        if flush and 'flush' not in at:
            said.append('(no longer flush to the %s wall)' % flush)
    if any(d):
        shifted = [e for key in has_parts for e in point_edits(prop[key], d, (key,))]
        edits += shifted
        if shifted:
            said.append('and %d numbers of its parts' % len(shifted))
    return edits, ', '.join(said)


def pull_box(box: dict, placed: list, now: dict, offset: list) -> tuple[list, str]:
    d = [round(now['at'][i] - placed[i], 3) for i in range(3)]
    scaled = any(abs(s - 1) > 0.001 for s in now['scale'])
    if max(abs(a) for a in now['rot']) > 0.05:
        return [], 'is turned: a box is always square to the room. Not pulled'
    if not (any(d) or scaled):
        return [], ''
    if scaled:
        foot = [placed[i] - offset[i] for i in range(3)]
        new = [[tidy(foot[i] + d[i] + (corner[i] - foot[i]) * now['scale'][i]) for i in range(3)] for corner in box['box']]
        return [(('box',), new)], 'box %s' % new
    return points_in(box['box'], d, ('box',)), 'moved by %s' % d


def plan(built: dict, placed: dict, now: dict) -> tuple[list, list]:
    """What to change in the spec: [(list name, entry name, path in the entry, value)], and what to tell the person."""
    offset = (list(built.get('offset', [0, 0])) + [0])[:3]
    edits, notes = [], []
    entries = {x['name']: ('props', x) for x in built['props']}
    entries.update({x['name']: ('boxes', x) for x in built.get('boxes', [])})
    for name, was in placed.items():
        if name not in now:
            notes.append('%s: gone from the .blend. To remove it, delete its entry from the spec' % name)
            continue
        if name in entries:
            kind, entry = entries[name]
            found, said = (pull_prop if kind == 'props' else pull_box)(entry, was, now[name], offset)
            edits += [(kind, name, path, value) for path, value in found]
            if said:
                notes.append('%s: %s' % (name, said))
        elif max(abs(now[name]['at'][i] - was[i]) for i in range(3)) > MM:
            notes.append('%s: is built from sizes (a cupboard, a door, a wall). Change it in the spec. Not pulled' % name)
    for name in now:
        if name not in placed:
            notes.append('%s: new in the .blend. Add it to the spec first, build, then move it. Not pulled' % name)
    return edits, notes


# ---------- rewriting the spec's text ----------

def spans(text: str) -> tuple[dict, dict]:
    """Where each value sits in a JSON text, by its path: {path: (start, end)}; and where each key starts."""
    values, keys = {}, {}
    space = re.compile(r'\s*')
    decoder = json.JSONDecoder()

    def skip(i: int) -> int:
        return space.match(text, i).end()

    def members(i: int, close: str, path: tuple, named: bool) -> int:
        i, n = skip(i), 0
        while text[i] != close:
            key = n
            if named:
                start = i
                key, i = json.decoder.scanstring(text, i + 1)
                keys[path + (key,)] = start
                i = skip(i) + 1   # past the colon
            i = skip(value(i, path + (key,)))
            if text[i] == ',':
                i = skip(i + 1)
            n += 1
        return i + 1

    def value(i: int, path: tuple) -> int:
        start = i = skip(i)
        if text[i] in '{[':
            i = members(i + 1, '}' if text[i] == '{' else ']', path, text[i] == '{')
        else:
            i = decoder.raw_decode(text, i)[1]
        values[path] = (start, i)
        return i

    value(0, ())
    return values, keys


def rewrite(text: str, edits: list) -> str:
    """The spec's text with each (path, value) put in, touching nothing else. A key the entry doesn't
    have yet ("rot") goes in just before its "at"."""
    values, keys = spans(text)
    want = json.loads(text)
    cuts = []
    for path, new in edits:
        written = json.dumps(new)
        if path in values:
            cuts.append((*values[path], written))
        elif path[:-1] + ('at',) in keys:
            start = keys[path[:-1] + ('at',)]
            cuts.append((start, start, '"%s": %s, ' % (path[-1], written)))
        else:
            sys.exit('The spec has changed too much since the build to pull into (%s). Build the room again first.' % '.'.join(map(str, path)))
        inner = want
        for k in path[:-1]:
            inner = inner[k]
        inner[path[-1]] = new
    for start, end, written in sorted(cuts, reverse=True):
        text = text[:start] + written + text[end:]
    assert json.loads(text) == want, 'pull.py wrote something other than it meant to'
    return text


def located(text: str, edits: list) -> list:
    """Edits by entry name, as paths in the spec as it is now: entries may have been added since the build."""
    spec = json.loads(text)
    where = {(kind, x['name']): i for kind in ('props', 'boxes') for i, x in enumerate(spec.get(kind, []))}
    missing = sorted({name for kind, name, _, _ in edits if (kind, name) not in where})
    if missing:
        sys.exit('No longer in the spec: %s. Build the room again first.' % ', '.join(missing))
    return [((kind, where[(kind, name)]) + path, value) for kind, name, path, value in edits]


def main(room: str) -> int:
    built = OUT / 'rooms' / room
    report = json.loads((built / 'report.json').read_text(encoding='utf-8')) if (built / 'report.json').exists() else {}
    if 'placed' not in report or not (built / 'spec.json').exists():
        sys.exit('Build the room first: python tools/build.py %s' % room)
    run_blender('read_room.py', built / 'pulled.json', blend=built / 'room.blend')
    now = json.loads((built / 'pulled.json').read_text(encoding='utf-8'))
    edits, notes = plan(json.loads((built / 'spec.json').read_text(encoding='utf-8')), report['placed'], now)
    for note in notes:
        print('   ', note)
    if not edits:
        print('nothing to pull: nothing a spec can place was moved in', built / 'room.blend')
        return 0
    spec_file = ROOMS / room / 'spec.json'
    text = spec_file.read_text(encoding='utf-8')
    spec_file.write_text(rewrite(text, located(text, edits)), encoding='utf-8', newline='')
    print('pulled into rooms/%s/spec.json. Now rebuild: python tools/build.py %s' % (room, room))
    return validate.main([room])


if __name__ == '__main__':
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    sys.exit(main(sys.argv[1]))
