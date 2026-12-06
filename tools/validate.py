"""Checks every room spec and the model list without Blender or game files. CI runs this on every PR.

    python tools/validate.py              all rooms
    python tools/validate.py tv-room      one room

The format is described in docs/room-spec.md. This file is the strict version of that description:
if the two disagree, fix whichever is wrong.
"""
import json
import re
import sys
from pathlib import Path, PureWindowsPath

sys.path.insert(0, str(Path(__file__).resolve().parent))
from config import MODELS, ROOMS, ROOT  # noqa: E402

WALLS = ('north', 'south', 'east', 'west')
TAGS = ('fixed', 'opens', 'grabbable', 'moves')
MATERIALS = re.findall(r'^\t"(\w+)":', (ROOT / 'godot' / 'lib' / 'matter.gd').read_text(encoding='utf-8'), re.M)
BEHAVIOURS = [p.stem for p in (ROOT / 'godot' / 'behaviours').glob('*.gd')]
NAME = re.compile(r'^[a-z0-9][a-z0-9 \-]*$')   # also valid as a Godot node name
HEX = re.compile(r'^#[0-9A-Fa-f]{6}$')
LICENCES = ('CC-BY-4.0', 'CC0-1.0')            # licences that allow sharing and changing a model


class Problems(list):
    def need(self, ok: bool, where: str, message: str) -> bool:
        if not ok:
            self.append(f'{where}: {message}')
        return ok


def is_number(v) -> bool:
    return isinstance(v, (int, float)) and not isinstance(v, bool)


def is_point(v, n=3) -> bool:
    return isinstance(v, list) and len(v) == n and all(is_number(x) for x in v)


def is_box(v) -> bool:
    return isinstance(v, list) and len(v) == 2 and all(is_point(p) for p in v) and all(v[0][i] <= v[1][i] for i in range(3))


def safe_name(value) -> bool:
    return (isinstance(value, str) and NAME.fullmatch(value) is not None and not value.endswith(' ')
            and not PureWindowsPath(value).is_reserved())


def local_asset(folder: Path, value, extensions: set) -> bool:
    if not isinstance(value, str) or not value or '\\' in value:
        return False
    parts = value.split('/')
    if any(part in ('', '.', '..') or ':' in part or PureWindowsPath(part).is_reserved() for part in parts):
        return False
    path = (folder / value).resolve()
    return path.is_relative_to(folder.resolve()) and path.suffix.lower() in extensions and path.is_file()


def check_keys(p: Problems, where: str, d: dict, required: set, optional: set) -> None:
    for k in required - d.keys():
        p.append(f'{where}: missing "{k}"')
    for k in d.keys() - required - optional:
        p.append(f'{where}: unknown key "{k}" (typo? see docs/room-spec.md)')


def load_models() -> dict:
    return json.loads((MODELS / 'models.json').read_text(encoding='utf-8'))


def check_models(p: Problems) -> None:
    listed = set()
    for name, m in load_models().items():
        where = f'models/models.json "{name}"'
        check_keys(p, where, m, {'file', 'title', 'creator', 'url', 'licence'}, {'notes'})
        if p.need(local_asset(MODELS, m.get('file'), {'.glb'}), where, 'file must be a GLB inside models/'):
            listed.add((MODELS / m['file']).resolve())
        p.need(isinstance(m.get('creator'), str) and m['creator'].strip(), where, 'name the model creator')
        p.need(isinstance(m.get('url'), str) and m['url'].startswith(('https://', 'http://')), where, 'link to the model source')
        p.need(m.get('licence') in LICENCES, where, f'licence must be one of {LICENCES}')
    for path in MODELS.rglob('*'):
        if path.suffix.lower() == '.glb' and path.resolve() not in listed:
            p.append(f'{path.relative_to(ROOT)}: missing model credit in models/models.json')


def check_matter(p: Problems, where: str, thing: dict) -> None:
    p.need(thing.get('material', MATERIALS[0]) in MATERIALS, where, f'material must be one of {MATERIALS} (godot/lib/matter.gd)')
    p.need('mass' not in thing or (is_number(thing['mass']) and thing['mass'] > 0), where, '"mass" is kilograms')


def check_prop(p: Problems, where: str, prop: dict, models: dict, spec: dict) -> None:
    check_keys(p, where, prop, {'name', 'tag', 'source', 'fit', 'at'},
               {'rot', 'colour', 'solid', 'closed', 'grow', 'split', 'behaviour', 'note', 'swings', 'material', 'mass'})
    check_matter(p, where, prop)
    p.need(prop.get('swings', 'down') in ('down', 'up'), where, '"swings" must be "down" (it hangs) or "up" (it stands)')
    p.need(safe_name(prop.get('name')), where, 'name must be lower case letters, digits, spaces or dashes')
    p.need(prop.get('tag') in TAGS, where, f'tag must be one of {TAGS}')
    src = prop.get('source', {})
    if 'game' in src:
        check_keys(p, where + ' source', src, {'game'}, {'min_span'})
        p.need(isinstance(src['game'], list) and src['game'] and all(is_box(b) for b in src['game']),
               where, 'source.game must be a list of [[x,y,z],[x,y,z]] boxes, low corner first')
    elif 'model' in src:
        check_keys(p, where + ' source', src, {'model'}, {'keep'})
        p.need(src['model'] in models, where, f'model "{src["model"]}" is not listed in models/models.json')
        p.need('colour' in prop, where, 'a model prop needs a "colour" (models are painted one flat colour)')
    else:
        p.append(f'{where}: source needs "game" or "model"')
    fit = prop.get('fit', {})
    p.need(isinstance(fit, dict) and fit and set(fit) <= set('xyz') and all(is_number(v) and v > 0 for v in fit.values()),
           where, 'fit maps x, y and/or z to sizes in metres')
    at = prop.get('at', {})
    if isinstance(at, dict):
        check_keys(p, where + ' at', at, set(), {'x', 'y', 'z', 'flush'})
        p.need(at.get('flush') in (None,) + WALLS, where, f'at.flush must be one of {WALLS}')
        z = at.get('z', 'floor')
        p.need(z in ('floor', 'ceiling') or (isinstance(z, dict) and len(z) == 1 and next(iter(z)) in ('bottom', 'centre')),
               where, 'at.z is "floor", "ceiling", {"bottom": metres} or {"centre": metres}')
    if 'colour' in prop:
        p.need(HEX.match(str(prop['colour'])), where, 'colour must look like #A1B2C3')
    if 'behaviour' in prop:
        p.need(prop['behaviour'] in BEHAVIOURS, where, f'behaviour must be one of {BEHAVIOURS} (godot/behaviours/*.gd)')
    if 'grow' in prop:
        g = prop['grow']
        p.need(isinstance(g, dict) and is_box(g.get('box')) and is_point(g.get('about')) and is_number(g.get('by')),
               where, 'grow needs "box", "about" and "by"')
    for part in prop.get('split', []):
        pw = f'{where} split "{part.get("name")}"'
        check_keys(p, pw, part, {'name'}, {'box', 'swatch', 'any', 'pieces', 'project', 'colour', 'hinge', 'knob', 'loose', 'swings', 'cloth',
                                           'material', 'mass', 'pivot', 'on', 'span'})
        check_matter(p, pw, part)
        p.need(all(key not in part for key in ('pivot', 'on', 'span')) or 'swings' in part, pw, '"pivot", "on" and "span" go with "swings"')
        p.need('pivot' not in part or is_point(part['pivot']), pw, '"pivot" is a point [x,y,z]')
        p.need('span' not in part or is_number(part['span']), pw, '"span" is degrees')
        p.need('on' not in part or part['on'] in [q.get('name') for q in prop['split'] if 'swings' in q and q is not part], pw,
               '"on" names another part of this prop that swings')
        p.need(part.get('swings', 'down') in ('down', 'up'), pw, '"swings" must be "down" (it hangs) or "up" (it stands)')
        p.need(part.get('cloth', 'curtain') in ('curtain', 'rag'), pw, '"cloth" must be "curtain" (it stays hung) or "rag" (it comes off)')
        p.need(sum(key in part for key in ('hinge', 'knob', 'loose', 'swings', 'cloth')) <= 1, pw,
               'a part is one of: hinge, knob, loose, swings, cloth')
        p.need(not ('swings' in part or 'cloth' in part) or str(part.get('name', '')).startswith('moving '), pw,
               'a part that swings or is cloth must be a "moving " part')
        if 'knob' in part:
            k = part['knob']
            p.need(isinstance(k, dict) and set(k) <= {'axis', 'detent'} and is_point(k.get('axis')) and is_number(k.get('detent', 30)),
                   pw, 'knob needs "axis" [x,y,z] ("detent" degrees is optional)')
            p.need(str(part.get('name', '')).startswith('moving '), pw, 'a part with a knob must be a "moving " part')
        if 'hinge' in part:
            h = part['hinge']
            p.need(isinstance(h, dict) and set(h) <= {'line', 'min', 'max'} and is_number(h.get('max')) and is_number(h.get('min', 0))
                   and isinstance(h.get('line'), list) and len(h['line']) == 2 and all(is_point(q) for q in h['line']),
                   pw, 'hinge needs "line" [[x,y,z],[x,y,z]] and "max" degrees ("min" is optional)')
            p.need(str(part.get('name', '')).startswith('moving '), pw, 'a part with a hinge must be a "moving " part')
        p.need(safe_name(part.get('name')), pw, 'name must be lower case letters, digits, spaces or dashes')
        p.need(part.get('pieces', True) in (True, 'whole'), pw, '"pieces" is true (centre inside) or "whole" (wholly inside)')
        p.need(not part.get('pieces') or all(set(c) == {'box'} for c in part.get('any', [{'box': part.get('box')}])), pw,
               '"pieces" works with boxes only')
        picks = part.get('any', [part])
        p.need(all(('box' in c and is_box(c['box'])) or ('swatch' in c and is_point(c['swatch'], 2)) for c in picks),
               pw, 'each choice needs a "box" or a "swatch"')


def check_room(name: str, models: dict) -> Problems:
    p = Problems()
    if not p.need(safe_name(name), 'room', 'use a room folder name with letters, digits, spaces or dashes'):
        return p
    path = ROOMS / name / 'spec.json'
    try:
        spec = json.loads(path.read_text(encoding='utf-8'))
    except (OSError, json.JSONDecodeError) as e:
        p.append(f'{path}: {e}')
        return p
    where = f'rooms/{name}/spec.json'
    check_keys(p, where, spec, {'room', 'size', 'ceiling', 'wall_thickness', 'skirting', 'colours', 'openings', 'props', 'cameras', 'checks'},
               {'about', 'offset', 'floor_tiles', 'textures', 'boxes', 'cupboards'})
    p.need(spec.get('room') == name, where, f'"room" must be "{name}", the folder name')
    p.need(is_point(spec.get('size'), 2), where, 'size is [width east-west, depth north-south] in metres')
    p.need(is_number(spec.get('ceiling')), where, 'ceiling is a height in metres')
    if 'offset' in spec:
        p.need(is_point(spec['offset'], 2) or is_point(spec['offset'], 3), where, 'offset is [x, y] in metres, or [x, y, z] for a room on another floor')
    colours = spec.get('colours', {})
    for key in ('wall', 'skirting', 'floor', 'ceiling', 'sky', 'beyond'):
        p.need(key in colours, where, f'colours needs "{key}"')
    for k, v in colours.items():
        p.need(HEX.match(str(v)), where, f'colour "{k}" must look like #A1B2C3')
    for op in spec.get('openings', []):
        ow = f'{where} opening "{op.get("name")}"'
        check_keys(p, ow, op, {'name', 'wall', 'type', 'from', 'width', 'height'}, {'sill', 'open'})
        p.need(op.get('wall') in WALLS, ow, f'wall must be one of {WALLS}')
        p.need(op.get('type') in ('window', 'arch'), ow, 'type is "window" or "arch"')
        p.need(op.get('type') != 'window' or 'sill' in op, ow, 'a window needs a "sill" height')
    for tex, file in spec.get('textures', {}).items():
        p.need(local_asset(ROOMS / name, file, {'.png', '.jpg', '.jpeg', '.webp'}), where,
               f'texture "{tex}" must be an image file inside its room')
    for key in ('boxes', 'cupboards'):
        for fitted in spec.get(key, []):
            fw = f'{where} {key} "{fitted.get("name")}"'
            p.need(safe_name(fitted.get('name')), fw, 'use a portable object name')
            p.need(is_box(fitted.get('box')), fw, 'provide two ordered corners')
            if key == 'boxes':
                p.need(fitted.get('colour') in colours, fw, 'name a colour in this room')
                p.need(fitted.get('tag', 'fixed') in TAGS, fw, 'unknown object tag')
            else:
                p.need(fitted.get('face') in WALLS, fw, 'face must name a wall direction')
                doors = fitted.get('doors', 0)
                p.need(type(doors) is int and doors >= 0, fw, 'doors must be a non-negative count')
    names = [x.get('name') for key in ('props', 'boxes', 'cupboards') for x in spec.get(key, [])]
    for n in {n for n in names if names.count(n) > 1}:
        p.append(f'{where}: two props are called "{n}"')
    for prop in spec.get('props', []):
        check_prop(p, f'{where} prop "{prop.get("name")}"', prop, models, spec)
    for cam in spec.get('cameras', []):
        p.need(safe_name(cam.get('name')), where, 'a camera name must be a portable filename')
        p.need(set(cam) == {'name', 'eye', 'look'} and is_point(cam['eye']) and is_point(cam['look']),
               f'{where} camera "{cam.get("name")}"', 'needs "name", "eye" [x,y,z] and "look" [x,y,z]')
    checks = spec.get('checks', {})
    for prop_name in checks.get('sizes', {}):
        p.need(prop_name in names, where, f'checks.sizes names "{prop_name}", which is not a prop')
    return p


def main(rooms: list[str]) -> int:
    problems = Problems()
    check_models(problems)
    models = load_models()
    for room in rooms or sorted(d.name for d in ROOMS.iterdir() if (d / 'spec.json').exists()):
        problems += check_room(room, models)
    for line in problems:
        print('PROBLEM', line)
    print('specs ok' if not problems else f'{len(problems)} problem(s)')
    return 1 if problems else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
