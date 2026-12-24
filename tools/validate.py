"""Checks every room spec, clip cue file, and the model list without Blender or game files.

    python tools/validate.py              all rooms
    python tools/validate.py tv-room      one room

The format is described in docs/room-spec.md. This file is the strict version of that description:
if the two disagree, fix whichever is wrong.
"""
import base64
import json
import os
import re
import struct
import subprocess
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
EPISODE_RE = re.compile(r'^S\d\dE\d\d$')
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


def _is_reserved_win(name: str) -> bool:
    return os.path.isreserved(name) if hasattr(os.path, 'isreserved') else PureWindowsPath(name).is_reserved()


def safe_name(value) -> bool:
    return (isinstance(value, str) and NAME.fullmatch(value) is not None and not value.endswith(' ')
            and not _is_reserved_win(value))


def local_asset(folder: Path, value, extensions: set) -> bool:
    if not isinstance(value, str) or not value or '\\' in value:
        return False
    parts = value.split('/')
    if any(part in ('', '.', '..') or ':' in part or _is_reserved_win(part) for part in parts):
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
        check_keys(p, where, m, {'file', 'title', 'creator', 'url', 'licence'}, {'notes', 'coloured'})
        p.need(isinstance(m.get('coloured', False), bool), where, '"coloured" is true or false')
        if p.need(local_asset(MODELS, m.get('file'), {'.glb'}), where, 'file must be a GLB inside models/'):
            listed.add((MODELS / m['file']).resolve())
        p.need(isinstance(m.get('creator'), str) and m['creator'].strip(), where, 'name the model creator')
        p.need(isinstance(m.get('url'), str) and m['url'].startswith(('https://', 'http://')), where, 'link to the model source')
        p.need(m.get('licence') in LICENCES, where, f'licence must be one of {LICENCES}')
    for path in MODELS.rglob('*'):
        if path.suffix.lower() == '.glb' and path.resolve() not in listed:
            p.append(f'{path.relative_to(ROOT)}: missing model credit in models/models.json')


def check_surface(p: Problems, where: str, surface) -> None:
    p.need(surface in [*MATERIALS, 'concrete', 'carpet', 'grass'], where, f'unknown impact surface "{surface}"')


def check_matter(p: Problems, where: str, thing: dict) -> None:
    check_surface(p, where, thing.get('surface', 'wood'))
    p.need(thing.get('material', MATERIALS[0]) in MATERIALS, where, f'material must be one of {MATERIALS} (godot/lib/matter.gd)')
    p.need('mass' not in thing or (is_number(thing['mass']) and thing['mass'] > 0), where, '"mass" is kilograms')


def check_vessel(p: Problems, where: str, thing: dict) -> None:
    if 'vessel' in thing:
        w = thing['vessel']
        p.need(isinstance(w, dict) and set(w) <= {'mouth'} and is_point(w.get('mouth', [0, 0, 1])), where,
               '"vessel" is {} for a mouth that faces up, or {"mouth": [x,y,z]}, the way it faces')


def check_grow(p: Problems, where: str, part: dict) -> None:
    if 'grow' in part:
        g = part['grow']
        p.need(isinstance(g, dict) and is_box(g.get('box')) and is_point(g.get('about')) and (is_number(g.get('by')) or is_point(g.get('by'))),
               where, 'grow needs "box", "about" and "by" (a number, or [x, y, z])')


def check_prop(p: Problems, where: str, prop: dict, models: dict, spec: dict) -> None:
    check_keys(p, where, prop, {'name', 'tag', 'source', 'fit', 'at'},
               {'rot', 'colour', 'solid', 'closed', 'silhouette', 'grow', 'cap', 'split', 'add', 'behaviour', 'note', 'swings', 'material', 'surface', 'mass', 'has_place', 'vessel', 'tap', 'switches', 'park'})
    if 'park' in prop:
        park = prop['park']
        p.need(isinstance(park, dict) and set(park) == {'slope', 'grade'} and is_number(park['grade'])
               and prop.get('tag') == 'fixed' and any(box.get('name') == park['slope'] and box.get('slope') == 'north'
                                                      for box in spec.get('boxes', [])), where,
               '"park" needs a fixed prop, a northbound slope by name and the model’s original grade')
    p.need(isinstance(prop.get('has_place', False), bool), where, '"has_place" is true or false')
    p.need(isinstance(prop.get('silhouette', False), bool), where, '"silhouette" is true or false')
    p.need('switches' not in prop or (prop.get('behaviour') == 'light_switch' and (ROOMS / str(prop['switches']) / 'spec.json').exists()), where,
           '"switches" goes on a light switch and names the room whose lights it turns (a porch light\'s switch in the hall: "front-porch")')
    p.need('cap' not in prop or (HEX.match(str(prop['cap'])) and 'game' in prop.get('source', {})), where,
           '"cap" is the colour, like #A1B2C3, that closes the holes in the shell of a game prop (its missing underside or back)')
    check_matter(p, where, prop)
    check_vessel(p, where, prop)
    if 'tap' in prop or prop.get('behaviour') == 'tap':
        t = prop.get('tap')
        p.need(isinstance(t, dict) and set(t) <= {'spout', 'shower', 'basins', 'round', 'fills', 'drain'} and is_point(t.get('spout'))
               and ('shower' not in t or is_point(t.get('shower'))) and isinstance(t.get('basins', []), list)
               and all(is_box(box) for box in t.get('basins', [])) and isinstance(t.get('round', False), bool)
               and all(is_number(t.get(k, 1)) and t.get(k, 1) > 0 for k in ('fills', 'drain')), where,
               'a tap needs "tap": {"spout": [x,y,z], "basins": [[[x,y,z],[x,y,z]], ...]} ("shower": [x,y,z] and "basins" are optional, "round": true makes them oval, '
               '"fills": seconds puts a plug in them, and "drain" is the share of their water that runs away each second with a drain lever turned over)')
        lever = any(str(q.get('name', '')).startswith('moving drain') for q in prop.get('split', []) + prop.get('add', []))
        p.need(not lever or (isinstance(t, dict) and 'fills' in t), where, 'a drain lever ("moving drain ...") pulls a plug: the tap needs "fills"')
        p.need(not (isinstance(t, dict) and 'drain' in t) or lever, where, '"drain" is how fast a drain lever empties the basins: add a part named "moving drain ..." with a "knob"')
        p.need(prop.get('behaviour') == 'tap', where, '"tap" goes with "behaviour": "tap"')
        p.need(any(str(q.get('name', '')).startswith('moving tap') and 'turns' in q.get('knob', {}) for q in prop.get('split', []) + prop.get('add', [])),
               where, 'a tap needs a part named "moving tap ..." with a "knob" that has "turns"')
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
        p.need('colour' in prop or models.get(src['model'], {}).get('coloured', False), where,
               'a model prop needs a "colour" unless its entry in models/models.json has "coloured": true')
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
    check_grow(p, where, prop)
    names = [q.get('name') for q in prop.get('split', []) + prop.get('add', [])]
    p.need(len(names) == len(set(names)), where, 'two parts have the same name')
    max_adds = 10 if prop.get('tag') == 'grabbable' else 22
    p.need(len(prop.get('add', [])) <= max_adds, where,
           f'too many "add" shapes ({len(prop.get("add", []))}, max {max_adds}): '
           'put curved or detailed meshes in models/<name>.glb (listed in models/models.json) instead of stacking primitives in spec.json')
    for part in prop.get('add', []):
        pw = f'{where} add "{part.get("name")}"'
        check_keys(p, pw, part, {'name', 'shape', 'box', 'colour'}, {'axis', 'mark', 'hinge', 'slide', 'spin', 'knob', 'button', 'loose', 'swings', 'cloth',
                                                                     'material', 'surface', 'mass', 'pivot', 'on', 'span', 'vessel', 'rail', 'look', 'hole',
                                                                     'game_texture', 'crop', 'wheel'})
        check_surface(p, pw, part.get('surface', 'wood'))
        names = part.get('game_texture')
        names = names if isinstance(names, list) and names else [names]
        p.need('game_texture' not in part or (part.get('shape') == 'box' and all(isinstance(n, str) and re.fullmatch(r'[a-z0-9_]+', n)
                                                                             for n in names)), pw,
               '"game_texture" is the name (or the start of it) of one of the game\'s own pictures, like "picture_landscap", on a "box"'
               ' (or a list of the names it goes by in different game files)')
        crop = part.get('crop')
        p.need('crop' not in part or ('game_texture' in part and isinstance(crop, list) and len(crop) == 2
                                      and all(isinstance(c, list) and len(c) == 2 and all(is_number(x) and 0 <= x <= 1 for x in c) for c in crop)
                                      and crop[0][0] < crop[1][0] and crop[0][1] < crop[1][1]), pw,
               '"crop" goes with "game_texture": [[left, top], [right, bottom]], shares of the picture from its top-left corner')
        p.need(part.get('shape') in ('box', 'round', 'ball', 'ring', 'star'), pw, 'shape must be "box", "round", "ball", "ring" or "star"')
        p.need(HEX.match(str(part.get('colour'))), pw, 'colour must look like #A1B2C3')
        p.need(('axis' in part) == (part.get('shape') in ('round', 'ring', 'star')) and ('axis' not in part or is_point(part['axis'])), pw,
               'a "round", a "ring" or a "star" needs "axis" [x,y,z], the way its flat face looks; other shapes take none')
        p.need('hole' not in part or (part.get('shape') == 'ring' and is_number(part['hole']) and 0 < part['hole'] < 1), pw,
               '"hole" is how much of the width of a "ring" its hole takes, between 0 and 1')
        p.need('mark' not in part or (part.get('shape') == 'round' and HEX.match(str(part['mark']))), pw, '"mark" is a colour, on a "round"')
    for part in prop.get('split', []) + prop.get('add', []):
        added = 'shape' in part
        pw = f'{where} {"add" if added else "split"} "{part.get("name")}"'
        if not added:
            check_keys(p, pw, part, {'name'}, {'box', 'swatch', 'any', 'pieces', 'project', 'colour', 'hinge', 'slide', 'spin', 'knob', 'button', 'loose', 'swings', 'cloth',
                                               'material', 'surface', 'mass', 'pivot', 'on', 'span', 'remove', 'vessel', 'rail', 'look', 'cap', 'hole', 'grow', 'wheel'})
            check_grow(p, pw, part)
            p.need('hole' not in part or (set(part['hole']) == {'box', 'axis'} and 'remove' not in part), pw,
                   '"hole" is {"box": [[x, y, z], [x, y, z]], "axis": [x, y, z]}: an oval hole cut through a part that is kept')
            p.need('cap' not in part or HEX.match(str(part['cap'])), pw, '"cap" is the colour, like #A1B2C3, that closes the holes in this part (a door that is a hollow tray)')
            p.need(part.get('remove', True) is True and not ('remove' in part and set(part) & {'hinge', 'slide', 'spin', 'knob', 'button', 'loose', 'swings', 'cloth', 'colour', 'project', 'cap', 'grow', 'wheel'}),
                   pw, '"remove": true takes the faces away, and goes with nothing but how to choose them')
        p.need('wheel' not in part or (part['wheel'] is True and prop.get('tag') == 'grabbable' and not part['name'].startswith('moving ')
                                       and not set(part) & {'hinge', 'slide', 'spin', 'knob', 'button', 'loose', 'swings', 'cloth', 'on'}), pw,
               '"wheel": true is a wheel of a "grabbable" prop that turns as it rolls: it takes no other way to move')
        p.need('wheel' not in part or not added or (part['shape'] in ('round', 'ring') and not part.get('axis', [0, 0, 1])[2]), pw,
               'an added "wheel" is "round" or a "ring", and its "axis" lies flat, along x or y')
        check_matter(p, pw, part)
        check_vessel(p, pw, part)
        p.need('span' not in part or 'swings' in part, pw, '"span" goes with "swings"')
        p.need('pivot' not in part or any(k in part for k in ('swings', 'spin', 'button')), pw,
               '"pivot" goes with "swings", "spin" or "button"')
        p.need('pivot' not in part or is_point(part['pivot']), pw, '"pivot" is a point [x,y,z]')
        p.need('rail' not in part or (part.get('cloth') == 'rag' and is_box(part['rail'])), pw,
               '"rail" is the box of the bar a "cloth": "rag" is folded over: [[x,y,z],[x,y,z]]')
        p.need('span' not in part or is_number(part['span']), pw, '"span" is degrees')
        others = prop.get('split', []) + prop.get('add', [])
        before = others[:others.index(part)] if part in others else []
        p.need('on' not in part or part['on'] in [q.get('name') for q in others if q is not part and ('swings' in q or 'cloth' in part)]
               or (not ('swings' in part or 'cloth' in part) and part['on'] in [q.get('name') for q in before if {'hinge', 'slide', 'spin', 'knob'} & set(q)]), pw,
               '"on" names another part of this prop: for cloth, any; for a part that swings, one that swings too; '
               'for anything else, a part with a hinge, a slide, a spin or a knob listed before it, which it rides on')
        p.need(part.get('swings', 'down') in ('down', 'up'), pw, '"swings" must be "down" (it hangs) or "up" (it stands)')
        p.need(part.get('cloth', 'curtain') in ('curtain', 'rag'), pw, '"cloth" must be "curtain" (it stays hung) or "rag" (it comes off)')
        p.need('look' not in part or (part.get('cloth') == 'rag' and part['look'] in ('coat', 'shirt'))
               or (part.get('cloth') == 'curtain' and part['look'] == 'corn'), pw,
               'use "look": "coat" or "shirt" on a rag, or "look": "corn" on a curtain')
        p.need(sum(key in part for key in ('hinge', 'slide', 'spin', 'knob', 'button', 'loose', 'swings', 'cloth')) <= 1, pw,
               'a part is one of: hinge, slide, spin, knob, button, loose, swings, cloth')
        if 'button' in part:
            k = part['button']
            p.need(isinstance(k, dict) and set(k) <= {'push', 'travel'} and is_point(k.get('push')) and is_number(k.get('travel', 0.012)),
                   pw, 'button needs "push" [x,y,z], the way it goes in ("travel" in metres is optional)')
            p.need(str(part.get('name', '')).startswith('moving '), pw, 'a part with a button must be a "moving " part')
        p.need(not ('swings' in part or 'cloth' in part) or str(part.get('name', '')).startswith('moving '), pw,
               'a part that swings or is cloth must be a "moving " part')
        if 'knob' in part:
            k = part['knob']
            p.need(isinstance(k, dict) and set(k) <= {'axis', 'detent', 'turns', 'ticks'} and is_point(k.get('axis')) and is_number(k.get('detent', 30)),
                   pw, 'knob needs "axis" [x,y,z] ("detent" degrees, "turns" and "ticks" are optional)')
            turns = k.get('turns', [0, 0]) if isinstance(k, dict) else None
            p.need(isinstance(turns, list) and len(turns) == 2 and all(is_number(t) for t in turns) and turns[0] <= 0 <= turns[1], pw,
                   '"turns" is the two stops it turns between, in degrees, either side of where it starts: [0, 90]')
            ticks = k.get('ticks', 1) if isinstance(k, dict) else None
            p.need(isinstance(ticks, int) and not isinstance(ticks, bool) and ticks > 0 and ('ticks' not in k or 'turns' in k), pw,
                   '"ticks" is how many even steps a knob with "turns" ticks at between its stops: a whole number above 0')
            p.need(str(part.get('name', '')).startswith('moving '), pw, 'a part with a knob must be a "moving " part')
        if 'hinge' in part:
            h = part['hinge']
            p.need(isinstance(h, dict) and set(h) <= {'line', 'min', 'max', 'door', 'tilt'} and is_number(h.get('max')) and is_number(h.get('min', 0))
                   and is_number(h.get('tilt', 0)) and -90 <= h.get('tilt', 0) <= 90
                   and is_number(h.get('door', 0)) and 0 <= h.get('door', 0) <= h['max']
                   and isinstance(h.get('line'), list) and len(h['line']) == 2 and all(is_point(q) for q in h['line']),
                   pw, 'hinge needs "line" [[x,y,z],[x,y,z]] and "max" degrees ("min" is optional; "door": degrees open at the start makes it a door that stops the body)')
            p.need(str(part.get('name', '')).startswith('moving '), pw, 'a part with a hinge must be a "moving " part')
        if 'slide' in part:
            k = part['slide']
            p.need(isinstance(k, dict) and set(k) <= {'axis', 'max', 'inside'} and is_point(k.get('axis')) and any(k['axis'])
                   and is_number(k.get('max')) and k['max'] > 0 and is_number(k.get('inside', 0)) and k.get('inside', 0) >= 0,
                   pw, 'slide needs "axis" [x,y,z], the way it opens, and "max", how far in metres ("inside" in metres is optional)')
            p.need(str(part.get('name', '')).startswith('moving '), pw, 'a part with a slide must be a "moving " part')
        if 'spin' in part:
            k = part['spin']
            p.need(isinstance(k, dict) and set(k) <= {'axis', 'drag', 'click'} and is_point(k.get('axis')) and any(k['axis'])
                   and is_number(k.get('drag', 0.5)) and k.get('drag', 0.5) >= 0 and isinstance(k.get('click', ''), str),
                   pw, 'spin needs "axis" [x,y,z], the line it turns about ("drag", how quickly it slows, and "click", a sound name, are optional)')
            p.need(str(part.get('name', '')).startswith('moving '), pw, 'a part that spins must be a "moving " part')
        p.need(safe_name(part.get('name')), pw, 'name must be lower case letters, digits, spaces or dashes')
        p.need(part.get('pieces', True) in (True, 'whole'), pw, '"pieces" is true (centre inside) or "whole" (wholly inside)')
        p.need(not part.get('pieces') or all(set(c) == {'box'} for c in part.get('any', [{'box': part.get('box')}])), pw,
               '"pieces" works with boxes only')
        picks = part.get('any', [part])
        p.need(all(('box' in c and is_box(c['box'])) or ('swatch' in c and is_point(c['swatch'], 2)) for c in picks),
               pw, 'each choice needs a "box" or a "swatch"')
        p.need(not added or is_box(part.get('box')), pw, 'an added part needs a "box" [[x,y,z],[x,y,z]] to fill')


def check_door(p: Problems, where: str, op: dict, colours: dict) -> None:
    d = op['door']
    if not p.need(isinstance(d, dict), where, '"door" is {"hinge": ...} (docs/room-spec.md, "Doors")'):
        return
    check_keys(p, where + ' door', d, {'hinge'}, {'opens', 'max', 'start', 'lock', 'colour', 'knob', 'frame', 'frame_beyond', 'entrance', 'peephole', 'plate', 'steel'})
    if 'steel' in d:
        p.need(d['steel'] is True and op.get('type') == 'square' and not d.get('entrance'), where,
               'a steel door is a square opening without front door fittings')
    if 'peephole' in d:
        p.need(d.get('entrance') and d.get('opens', 'in') == 'in' and is_number(d['peephole'])
               and 1.65 <= d['peephole'] <= op.get('height', 0) - .1, where, 'a peephole goes above the knocker on an inward opening entrance')
    if 'plate' in d:
        p.need(d['plate'] in colours, where, 'the plate needs a colour')
    p.need(op.get('type') in ('square', 'arch'), where, 'a door goes in a "square" opening (flat top) or an "arch" (round top)')
    along = ('west', 'east') if op.get('wall') in ('north', 'south') else ('south', 'north')
    p.need(d.get('hinge') in along, where, f'on this wall the hinge is at one end: one of {along}')
    p.need(d.get('opens', 'in') in ('in', 'out'), where, '"opens" is "in" (into this room) or "out" (into the room beyond)')
    most = d.get('max', 100)
    p.need(is_number(most) and 0 < most <= 160, where, '"max" is how far it opens, in degrees, up to 160: further and it would go through the wall')
    p.need(is_number(d.get('start', 0)) and 0 <= d.get('start', 0) <= (most if is_number(most) else 160), where, '"start" is how far open it stands at the start, between 0 and "max"')
    p.need(isinstance(d.get('lock', False), bool), where, '"lock" is true or false')
    p.need(isinstance(d.get('entrance', False), bool), where, '"entrance" is true for the way into the house (the front door), or left out')
    p.need('sill' not in op, where, 'a door hangs in a doorway at floor level: no "sill"')
    for key, default in (('colour', 'door'), ('knob', 'knob'), ('frame', 'skirting'), ('frame_beyond', d.get('frame', 'skirting'))):
        p.need(d.get(key, default) in colours, where, f'the door\'s "{key}" is "{d.get(key, default)}", which is not one of the room\'s "colours" (add it, or name another)')
    p.need(is_number(op.get('width')) and 0.6 <= op['width'] <= 1.2 and is_number(op.get('height')) and op['height'] >= 1.9, where,
           'a doorway with a door is 0.6 to 1.2 m wide and at least 1.9 m high')


def wall_line(spec: dict, op: dict):
    """Where an opening is in the house: the axis its wall runs across, the wall's inside face, its two ends
    along the wall, the height of its bottom (the floor, or a doorway's sill up a step), and which way is out of the room."""
    ox, oy, oz = (list(spec.get('offset', [0, 0])) + [0])[:3]
    if op.get('type') != 'window':   # a window's sill is its own business: it is not a way through
        oz += op.get('sill', 0)
    width, depth = spec['size']
    a0 = op['from']
    if op['wall'] in ('south', 'north'):
        return 'y', oy + (0 if op['wall'] == 'south' else depth), ox + a0, ox + a0 + op['width'], oz, -1 if op['wall'] == 'south' else 1
    return 'x', ox + (0 if op['wall'] == 'west' else width), oy + a0, oy + a0 + op['width'], oz, -1 if op['wall'] == 'west' else 1


def meeting(name: str, spec: dict, op: dict, specs: dict) -> list:
    """The openings in other rooms that this one meets, through the two walls back to back: [(room, opening), ...]."""
    axis, face, b0, b1, z, way = wall_line(spec, op)
    found = []
    for other, o in specs.items():
        for q in o.get('openings', []) if other != name else []:
            if q.get('type') == 'window':
                continue
            axis2, face2, c0, c1, z2, way2 = wall_line(o, q)
            apart = (face2 - face) * way - spec['wall_thickness'] - o['wall_thickness']
            if axis2 == axis and way2 == -way and abs(z2 - z) < 0.01 and abs(apart) < 0.02 and min(b1, c1) > max(b0, c0):
                found.append((other, q))
    return found


def roof_in_room(yard: dict, roof: dict, room: dict):
    """How far a yard's gable roof (docs/room-spec.md, "Outdoors") reaches into a room's inside, walls and floor
    to ceiling: (metres east-west, metres north-south, metres up), or None when it stays out. The roof is solid:
    its slopes, its gable ends and its underside at the eaves, so all of it counts."""
    (ox, oy, oz), (rx, ry, rz) = [(list(s.get('offset', [0, 0])) + [0])[:3] for s in (yard, room)]
    (x0, y0), (x1, y1) = [[c[0] + ox, c[1] + oy] for c in roof['box']]
    eave, ridge = roof['eave'] + oz, roof['ridge'] + oz
    crosswise = roof.get('axis') == 'north'
    lo, hi = (x0, x1) if crosswise else (y0, y1)
    mid = (lo + hi) / 2
    y0 -= roof.get('verge', 0)
    cuts = [[[c[0] + ox, c[1] + oy] for c in cut] for cut in roof.get('cut', [])]
    xs = sorted({x0, x1} | {c[0] for cut in cuts for c in cut if x0 < c[0] < x1})   # the roof in pieces, round its cuts
    ys = sorted({y0, y1} | {c[1] for cut in cuts for c in cut if y0 < c[1] < y1})
    width, depth = room['size']
    hits = []
    for xa, xb in zip(xs, xs[1:]):
        for ya, yb in zip(ys, ys[1:]):
            if any(lo[0] < (xa + xb) / 2 < hi[0] and lo[1] < (ya + yb) / 2 < hi[1] for lo, hi in cuts):
                continue
            west, east, south, north = max(xa, rx), min(xb, rx + width), max(ya, ry), min(yb, ry + depth)
            if east - west <= 0.001 or north - south <= 0.001:
                continue
            start, end = (west, east) if crosswise else (south, north)
            nearest = min(max(mid, start), end)
            top = eave + (ridge - eave) * (1 - abs(nearest - mid) / ((hi - lo) / 2))
            up = min(top, rz + room['ceiling']) - max(eave, rz)
            if up > 0.001:
                hits.append((west, east, south, north, up))
    if not hits:
        return None
    return (max(h[1] for h in hits) - min(h[0] for h in hits), max(h[3] for h in hits) - min(h[2] for h in hits), max(h[4] for h in hits))


def check_neighbours(rooms: list[str]) -> Problems:
    """An opening into a built room ("open") must meet one of the same shape and size in that room, through
    the two walls back to back. A door's opening must have one at all: the door is built in the doorway.
    And no yard's roof reaches into a room: it is drawn and solid wherever the yard is."""
    p = Problems()
    specs = {}
    destinations = json.loads((ROOT / 'house.json').read_text(encoding='utf-8'))
    import town
    house = destinations['rooms']
    # Rooms in the PC town share their own set of doorways.
    city = list(town.PLACES)
    if any(room in city for room in rooms):
        if any(room not in city for room in rooms):
            p.extend(check_neighbours([room for room in rooms if room not in city]))
            rooms = [room for room in rooms if room in city]
        house = city
    tavern = destinations.get('moes', {}).get('rooms', [])
    # The two destinations have independent origins. They cannot share openings.
    if any(room in tavern for room in rooms):
        if any(room not in tavern for room in rooms):
            p.extend(check_neighbours([room for room in rooms if room not in tavern]))
            rooms = [room for room in rooms if room in tavern]
        house = tavern
    for d in (ROOMS / room for room in house):
        try:
            specs[d.name] = json.loads((d / 'spec.json').read_text(encoding='utf-8'))
        except (OSError, json.JSONDecodeError):
            continue
    for name in rooms:
        spec = specs.get(name)
        if not spec:
            continue
        try:
            for op in spec['openings']:
                if op['type'] == 'window' or not op.get('open'):
                    continue
                found = meeting(name, spec, op, specs)
                where = f'rooms/{name}/spec.json opening "{op["name"]}"'
                for other, q in found:
                    p.need('door' not in op or 'door' not in q, where, f'{other} has a door in this doorway too ("{q["name"]}"): only one room declares it')
                    p.need(abs(q['width'] - op['width']) < 0.005 and abs(q['height'] - op['height']) < 0.005 and q['type'] == op['type'], where,
                           f'its match in {other}, "{q["name"]}", is a {q["width"]} x {q["height"]} {q["type"]}; this is a {op["width"]} x {op["height"]} {op["type"]}')
                    p.need((op.get('threshold') == 'through') == (q.get('threshold') == 'beyond'), where,
                           f'its floor is laid twice or not at all: "threshold" is "through" here and "beyond" in {other}, or the other way round')
                p.need(found or 'door' not in op, where, 'a door into a built room needs a matching opening in that room\'s wall')
        except (KeyError, TypeError, ValueError):
            continue   # check_room has said what is wrong with it
    for yard_name, yard in specs.items():
        for other, room in specs.items():
            if 'outdoors' in room or (yard_name not in rooms and other not in rooms):
                continue
            for roof in yard.get('outdoors', {}).get('roofs', []):
                try:
                    into = roof_in_room(yard, roof, room)
                except (KeyError, TypeError, ValueError, ZeroDivisionError):
                    continue   # check_room has said what is wrong with it
                if into:
                    p.append(f'rooms/{yard_name}/spec.json roof "{roof.get("name")}": reaches {into[0]:.2f} x {into[1]:.2f} m into {other}, '
                             f'{into[2]:.2f} m up: a roof stays outside the rooms')
    return p


def check_yard_meshes(p: Problems, where: str, spec: dict, colours: dict) -> None:
    def paint(keys, count=1):
        return (isinstance(keys, list) and len(keys) >= count
                and all(isinstance(k, str) and k in colours for k in keys))

    for plant in spec.get('plantings', []):
        pw = f'{where} planting "{plant.get("name")}"'
        check_keys(p, pw, plant, {'name', 'at', 'size', 'foliage'}, {'to', 'bottom', 'bark', 'branches', 'skyline'})
        if 'skyline' in plant:
            p.need(isinstance(plant['skyline'], bool) and 'to' in plant, pw, 'skyline is a boolean for distant rows of foliage')
        p.need(safe_name(plant.get('name')) and is_point(plant.get('at'), 2), pw, 'give a name and an [x, y] position')
        p.need(is_point(plant.get('size')) and all(v > 0 for v in plant['size']), pw, 'size is [width, depth, foliage height], all greater than zero')
        p.need(paint(plant.get('foliage'), 3) and len(plant['foliage']) == 3, pw, 'foliage lists three room colours')
        p.need(is_number(plant.get('bottom', 0)) and plant.get('bottom', 0) >= 0, pw, 'bottom is the height of the foliage above ground')
        if 'to' in plant:
            p.need(is_point(plant['to'], 2) and 'bark' not in plant, pw, 'to is the [x, y] far end of a hedge')
        if 'bark' in plant:
            p.need(paint([plant['bark']]) and is_number(plant.get('bottom')) and plant['bottom'] > 0, pw,
                   'a tree needs a bark colour and a positive bottom height')
        if 'branches' in plant:
            def branch(path):
                return (isinstance(path, list) and len(path) >= 2 and all(
                    isinstance(k, list) and len(k) == 2 and is_point(k[0]) and is_number(k[1]) and k[1] > 0 for k in path)
                    and all(a[0] != b[0] for a, b in zip(path, path[1:])))
            paths = plant['branches']
            p.need('bark' in plant and isinstance(paths, list) and paths and all(branch(path) for path in paths), pw,
                   'branches list paths of [[x, y, z], radius] knots with distinct points and positive radii')
    for bed in spec.get('hammocks', []):
        hw = f'{where} hammock "{bed.get("name")}"'
        check_keys(p, hw, bed, {'name', 'ends', 'sag', 'width', 'fabric', 'rope'}, set())
        ends = bed.get('ends')
        p.need(safe_name(bed.get('name')) and isinstance(ends, list) and len(ends) == 2 and all(is_point(e) for e in ends)
               and ends[0][:2] != ends[1][:2], hw, 'give a name and two tie points apart on the ground plane')
        p.need(is_number(bed.get('sag')) and bed['sag'] > 0 and is_number(bed.get('width')) and bed['width'] > 0, hw,
               'sag and width are positive metres')
        p.need(paint(bed.get('fabric')) and paint([bed.get('rope')]), hw, 'fabric and rope use room colours')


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
               {'about', 'offset', 'floor_surface', 'wall_surface', 'floor_tiles', 'floor_joints', 'floor_picture', 'textures', 'boxes', 'cupboards', 'railings', 'stairs', 'floor_holes', 'outdoors', 'plantings', 'hammocks', 'pc_meshes', 'pc_edges_mm', 'town'})
    if 'town' in spec:
        import copy
        import town
        try:
            opts = spec['town']
            p.need(set(opts) <= {'ground','omit','clip'} and 'outdoors' in spec, where, 'town adjusts a yard only')
            (x, y), (a, b) = opts['ground']
            p.need(a > x and b > y, where, 'town ground needs a positive area')
            town.yard_variant(copy.deepcopy(spec))
        except (KeyError, TypeError, ValueError, AttributeError) as exc:
            p.append(f'{where}: bad town yard: {exc}')
    if 'wall_surface' in spec:
        check_surface(p, where, spec['wall_surface'])
    check_surface(p, where, spec.get('floor_surface', 'wood'))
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
    if 'floor_joints' in spec:
        fj = spec['floor_joints']
        fjw = f'{where} floor_joints'
        p.need('floor_tiles' not in spec, fjw, 'cannot combine floor_joints with floor_tiles')
        if p.need(isinstance(fj, dict), fjw, 'floor_joints is {"x": [...], "y": [...], "width": metres, "apron": metres}'):
            check_keys(p, fjw, fj, set(), {'x', 'y', 'width', 'apron'})
            p.need('joint' in colours, fjw, 'colours needs "joint" for floor_joints')
            p.need('apron' not in fj or 'apron' in colours, fjw, 'colours needs "apron" when floor_joints sets "apron"')
            p.need(is_number(fj.get('width', 0.014)) and 0.002 <= fj.get('width', 0.014) <= 0.1, fjw, 'width is joint groove width in metres')
            p.need(is_number(fj.get('apron', 0.0)) and 0.0 <= fj.get('apron', 0.0) <= 1.0, fjw, 'apron is south threshold apron depth in metres')
            for ax_i, ax_k in enumerate(('x', 'y')):
                cuts_v = fj.get(ax_k, [])
                far = spec['size'][ax_i] if is_point(spec.get('size'), 2) else float('inf')   # a missing size is reported already
                p.need(isinstance(cuts_v, list) and all(is_number(c) and 0 < c < far for c in cuts_v),
                       fjw, f'"{ax_k}" is a list of cut positions inside the room along {ax_k}')
    for op in spec.get('openings', []):
        ow = f'{where} opening "{op.get("name")}"'
        check_keys(p, ow, op, {'name', 'wall', 'type', 'from', 'width', 'height'}, {'sill', 'open', 'door', 'backdrop', 'shutter', 'divided', 'bay', 'threshold', 'frame'})
        if 'bay' in op or 'divided' in op:
            p.need('outdoors' in spec and op.get('wall') in ('north', 'south') and op.get('type') == 'window'
                   and isinstance(op.get('divided', False), bool) and ('bay' not in op or
                   (op.get('wall') == 'north' and is_number(op['bay']) and .1 <= op['bay'] <= .6 and 'hood' in colours and not op.get('divided'))),
                   ow, 'use a divided sash on the front or back, or a front bay with a hood colour and 10-60 cm projection')
        p.need(op.get('wall') in WALLS, ow, f'wall must be one of {WALLS}')
        p.need(op.get('type') in ('window', 'arch', 'square'), ow, 'type is "window", "arch" or "square"')
        p.need(op.get('type') != 'window' or 'sill' in op, ow, 'a window needs a "sill" height')
        if 'door' in op:
            check_door(p, ow, op, colours)
        if 'shutter' in op:
            p.need(op.get('open') and 'door' not in op and any(q.get('name') == op['shutter'] and 'behaviour' in q for q in spec.get('props', [])), ow,
                   '"shutter" names the prop in this room whose behaviour shuts this open opening (a roll-up door): not with "door"')
        if 'threshold' in op:
            p.need(op['threshold'] in ('through', 'beyond') and op.get('open'), ow,
                   '"threshold" says who lays the floor of an open doorway: "through" (this room, through both walls) or "beyond" (the next room)')
        if 'frame' in op:
            f = op['frame'] if isinstance(op['frame'], dict) else {}
            p.need(op.get('open') and op.get('type') == 'arch' and 'door' not in op and f.get('colour') in colours and is_point(f.get('clear'))
                   and f['clear'][0] <= op.get('width', 0) and 0 < f['clear'][1] < f['clear'][2] <= op.get('height', 0)
                   and is_number(f.get('leaf')) and 0 <= f['leaf'] <= 0.1, ow,
                   '"frame" is {"colour": ..., "clear": [width, where its round head begins, height], "leaf": metres from the wall to the shut door} '
                   'on an open arch without a "door" of its own')
        if 'backdrop' in op:
            p.need(op['backdrop'] in colours and op.get('type') in ('arch', 'square') and not op.get('open'), ow,
                   '"backdrop" is one of the room\'s "colours", for an arch or square opening into nothing yet: not with "open"')
        p.need(is_number(op.get('sill', 0)) and op.get('sill', 0) >= 0, ow, '"sill" is a height in metres: for a window, its bottom; for a doorway up a step, how high its floor is')
        if 'outdoors' in spec and op.get('type') == 'window':
            p.need('trim' in colours, ow, 'outdoor window frames use the "trim" colour')
    def on_floor(v) -> bool:   # [[x, y], [x, y]], low corner first, inside the room
        return (isinstance(v, list) and len(v) == 2 and all(is_point(c, 2) for c in v) and is_point(spec.get('size'), 2)
                and all(0 <= v[0][i] < v[1][i] <= spec['size'][i] for i in range(2)))
    for hole in spec.get('floor_holes', []) if isinstance(spec.get('floor_holes', []), list) else [None]:
        p.need(on_floor(hole), where, 'each of floor_holes is [[x, y], [x, y]], low corner first, inside the room')
    for s in spec.get('stairs', []):
        sw = f'{where} stairs "{s.get("name")}"'
        check_surface(p, sw, s.get('surface', 'wood'))
        check_keys(p, sw, s, {'name', 'box', 'up', 'rise', 'steps'}, {'colour', 'surface'})
        p.need(s.get('colour', 'floor') in colours, sw, '"colour" paints the whole flight in one of the room\'s colours')
        ok = p.need(on_floor(s.get('box')), sw, 'box is the flight\'s footprint on the floor: [[x, y], [x, y]], low corner first, inside the room')
        ok &= p.need(s.get('up') in WALLS, sw, f'"up" is the wall it climbs toward: one of {WALLS}')
        ok &= p.need(is_number(s.get('rise')) and s['rise'] > 0, sw, 'rise is how high it climbs, in metres: 2.74 to the floor above')
        ok &= p.need(isinstance(s.get('steps'), int) and s['steps'] >= 2, sw, 'steps is how many risers it has: about one for every 0.2 m of rise')
        if ok:
            run = s['box'][1][1 if s['up'] in ('north', 'south') else 0] - s['box'][0][1 if s['up'] in ('north', 'south') else 0]
            p.need(s['rise'] / s['steps'] <= 0.9 * run / (s['steps'] - 1), sw,
                   'too steep: the body walks up slopes of up to 42 degrees. Give the flight more length, or more steps')
    if 'outdoors' in spec:
        o = spec['outdoors']
        ow = f'{where} outdoors'
        if p.need(isinstance(o, dict), ow, 'is {"walls": [...], "sky": "<picture>", "radius": metres} (docs/room-spec.md, "Outdoors")'):
            town_sky = o.get('sky') == 'town'
            if town_sky:
                import town
                check_keys(p, ow, o, {'walls', 'sky'}, set())
                p.need(name in town.PLACES, ow, 'the town sky is only available in the PC town')
            else:
                check_keys(p, ow, o, {'walls', 'sky', 'radius'}, {'house', 'roofs', 'view', 'also'})
            if 'view' in o:
                v, (w, d) = o['view'], spec.get('size', [0, 0])
                ok = isinstance(v, list) and len(v) == 2 and all(is_point(c, 2) for c in v)
                ok = ok and v[0][0] <= 0 and v[0][1] <= 0 and v[1][0] >= w and v[1][1] >= d
                past = {'west': ok and v[0][0] < 0, 'south': ok and v[0][1] < 0, 'east': ok and v[1][0] > w, 'north': ok and v[1][1] > d}
                p.need(ok and not any(past[wall] for wall in o.get('walls', []) if wall in past), ow,
                       '"view" is where an eye can be, [[x, y], [x, y]], low corner first: the room and more, but not past the house walls in "walls"')
            p.need(isinstance(o.get('also', []), list) and all(isinstance(h, list) and len(h) == 2 and all(is_point(c, 2) for c in h) and h[0][0] < h[1][0] and h[0][1] < h[1][1]
                                                              for h in o.get('also', [])), ow, '"also" is more of the yard beside the floor of the room itself: [[[x, y], [x, y]], ...], low corner first')
            p.need(isinstance(o.get('walls'), list) and all(w in WALLS for w in o.get('walls', [])), ow, f'"walls" lists the house walls seen from here: some of {WALLS}')
            if not town_sky:
                p.need(local_asset(ROOMS / name, o.get('sky'), {'.png', '.jpg', '.jpeg', '.webp'}), ow, f'"sky" is a picture in rooms/{name}/')
                p.need(is_number(o.get('radius')) and o.get('radius', 0) > max(spec.get('size', [0, 0])), ow, '"radius" is how far off the sky is, in metres: more than the room is wide')
            p.need(isinstance(o.get('house', []), list) and all(isinstance(h, list) and len(h) == 2 and all(is_point(c, 2) for c in h) and h[0][0] < h[1][0] and h[0][1] < h[1][1]
                                                               for h in o.get('house', [])), ow, '"house" is where the house stands, with no ground: [[[x, y], [x, y]], ...], low corner first')
            for r in o.get('roofs', []) if isinstance(o.get('roofs', []), list) else [None]:
                ok = isinstance(r, dict)
                if ok:
                    check_keys(p, ow + ' roof', r, {'name', 'box', 'eave', 'ridge', 'colour'}, {'ends', 'cut', 'axis', 'verge', 'loft'})
                    p.need(r.get('axis', 'east') in ('north', 'east') and (not ('verge' in r or 'loft' in r) or
                           (r.get('axis') == 'north' and is_number(r.get('verge')) and 0 < r['verge'] <= .5
                            and ('loft' not in r or (is_number(r['loft']) and 0 < r['loft'] < 1 and 'attic' in colours)))),
                           ow, 'a north-running ridge can have a front verge and a square loft light with an attic colour')
                    ok = (safe_name(r.get('name')) and is_point(r.get('box', [None])[0], 2) and is_point(r.get('box', [None, None])[-1], 2) and len(r.get('box', [])) == 2
                          and is_number(r.get('eave')) and is_number(r.get('ridge')) and r.get('ridge', 0) > r.get('eave', 0)
                          and r.get('colour') in colours and r.get('ends', 'wall') in colours
                          and isinstance(r.get('cut', []), list) and all(isinstance(c, list) and len(c) == 2 and all(is_point(q, 2) for q in c)
                                                                         and c[0][0] < c[1][0] and c[0][1] < c[1][1] for c in r.get('cut', [])))
                p.need(ok, ow, 'each roof is {"name", "box": [[x, y], [x, y]], "eave": height, "ridge": a higher height, "colour"} '
                               '("ends" is the gables\' colour; "cut" is [[[x, y], [x, y]], ...], low corner first, where it is left out)')
    for r in spec.get('railings', []):
        rw = f'{where} railing "{r.get("name")}"'
        check_keys(p, rw, r, {'name', 'from', 'to'}, {'height', 'meets_above'})
        p.need(is_point(r.get('from'), 3) and is_point(r.get('to'), 3), rw, '"from" and "to" are the two ends of its foot: [x, y, z] in metres')
        p.need('railing' in colours, rw, 'colours needs "railing"')
        for s in spec.get('stairs', []):   # the foot of each bar goes down into the steps
            if not (is_point(r.get('from'), 3) and is_point(r.get('to'), 3) and all(is_point(c, 2) for c in s.get('box', [0]))):
                continue
            for across, end, way in ((0, 0, -1), (0, 1, 1), (1, 0, -1), (1, 1, 1)):
                face = r['from'][across] + way * 0.015   # a bar is 3 cm square
                p.need(r['from'][across] != r['to'][across] or abs(face - s['box'][end][across]) >= 0.002, rw,
                       f'its bars end in the plane of the side of "{s.get("name")}" and flicker there: move it 3 mm in')
    for b in spec.get('boxes', []):
        check_surface(p, f'{where} box "{b.get("name")}"', b.get('surface', 'wood'))
        if 'slope' in b:
            p.need(b['slope'] in WALLS and 'dots' not in b and b.get('tag', 'fixed') == 'fixed' and not b.get('wall'), f'{where} box "{b.get("name")}"',
                   f'"slope" is the wall a ramp climbs toward, one of {WALLS}: a fixed box, with no "dots" or "wall"')
        if 'verges' in b:
            verges = b['verges']
            p.need(b.get('name') == 'driveway slope' and b.get('slope') == 'north' and 'outdoors' in spec and b.get('surface') == 'concrete'
                   and {'driveway', 'driveway apron'} <= {item.get('name') for item in spec['boxes']}
                   and isinstance(verges, dict) and set(verges) == {'west', 'east'} and is_box(b.get('box'))
                   and all(is_point(v, 2) and 0 < v[1] < v[0] and v[0] - v[1] >= 2 * b['box'][1][2] for v in verges.values()),
                   f'{where} box "{b.get("name")}"',
                   'driveway verges need west and east [total width, level width], with twice the rise left for the bank')
        if 'panels' in b:
            panels = b['panels']
            p.need('verges' in b and 'joint' in colours and is_point(panels, 2)
                   and all(isinstance(n, int) and 1 <= n <= 16 for n in panels),
                   f'{where} box "{b.get("name")}"', 'a graded drive takes [columns, rows] of panels and a joint colour')
        if 'dots' in b:
            d = b['dots']
            p.need(isinstance(d, dict) and set(d) == {'step', 'size', 'colour'} and is_number(d['step']) and is_number(d['size'])
                   and 0 < d['size'] < d['step'] and HEX.match(str(d['colour'])), f'{where} box "{b.get("name")}"',
                   '"dots" is {"step": m, "size": m, "colour": "#A1B2C3"}, each dot smaller than the step between them')
        if 'plan' in b:
            pl = b['plan']
            ok = isinstance(pl, list) and len(pl) >= 3 and all(is_point(c, 2) for c in pl) and is_box(b.get('box'))
            p.need(ok and b.get('wall') is True and 'dots' not in b and 'slope' not in b and b.get('tag', 'fixed') == 'fixed'
                   and all([min(c[i] for c in pl), max(c[i] for c in pl)] == [b['box'][0][i], b['box'][1][i]] for i in (0, 1)),
                   f'{where} box "{b.get("name")}"',
                   '"plan" is the outline of a "wall": true box seen from above, [[x, y], ...] corner by corner, and its "box" is the box round it')
    check_yard_meshes(p, where, spec, colours)
    for tex, file in spec.get('textures', {}).items():
        p.need(local_asset(ROOMS / name, file, {'.png', '.jpg', '.jpeg', '.webp'}), where,
               f'texture "{tex}" must be an image file inside its room')
    if 'floor_picture' in spec:
        p.need(local_asset(ROOMS / name, spec['floor_picture'], {'.png', '.jpg', '.jpeg', '.webp'}), where,
               f'floor picture rooms/{name}/{spec["floor_picture"]} is missing')
        p.need('floor_tiles' not in spec and 'floor_joints' not in spec, where,
               'a floor has "floor_tiles", "floor_joints" or a "floor_picture", not more than one')
    batches = {}
    for key in ('boxes', 'cupboards'):
        for fitted in spec.get(key, []):
            fw = f'{where} {key} "{fitted.get("name")}"'
            p.need(safe_name(fitted.get('name')), fw, 'use a portable object name')
            p.need(is_box(fitted.get('box')), fw, 'provide two ordered corners')
            if key == 'boxes':
                if 'behaviour' in fitted:
                    p.need(fitted['behaviour'] in BEHAVIOURS and not any(k in fitted for k in ('slope', 'verges', 'batch')),
                           fw, 'use a known behaviour on an individual box')
                p.need(fitted.get('colour') in colours, fw, 'name a colour in this room')
                p.need(fitted.get('tag', 'fixed') in TAGS, fw, 'unknown object tag')
                if 'batch' in fitted:
                    bname = fitted['batch']
                    role = (fitted.get('wall', False), fitted.get('decoration', False))
                    if p.need(safe_name(bname), fw, '"batch" names a group of boxes'):
                        p.need(batches.setdefault(bname, role) == role and any(role)
                               and fitted.get('tag', 'fixed') == 'fixed' and not fitted.get('climb') and 'dots' not in fitted and 'slope' not in fitted and 'plan' not in fitted,
                               fw, 'batched boxes must all be fixed walls or all visual decorations')
                if 'climb' in fitted:
                    p.need(type(fitted['climb']) is bool and fitted.get('tag', 'fixed') == 'fixed'
                           and not fitted.get('wall') and not fitted.get('decoration'), fw,
                           '"climb" marks a fixed, hand-solid box that the body can slide past')
                if 'decoration' in fitted:
                    p.need(type(fitted['decoration']) is bool and fitted.get('tag', 'fixed') == 'fixed'
                           and not fitted.get('wall'), fw, '"decoration" marks a fixed, visual-only box')
            else:
                p.need(fitted.get('face') in WALLS, fw, 'face must name a wall direction')
                doors = fitted.get('doors', 0)
                p.need(type(doors) is int and doors >= 0, fw, 'doors must be a non-negative count')
    for c in spec.get('cupboards', []):
        cw = f'{where} cupboard "{c.get("name")}"'
        check_keys(p, cw, c, {'name', 'box', 'face'}, {'doors', 'drawers', 'drawer_widths', 'drawer_knobs', 'drawer_bars',
                                                       'shelves', 'closet', 'colours', 'filler', 'hinges', 'swing', 'drawer_front', 'surround'})
        p.need('surround' not in c or ('drawer_front' in c and c['surround'] != c['drawer_front']),
               cw, '"surround" supplies the flat face around a separate "drawer_front"')
        if 'drawer_front' in c:
            p.need(c.get('drawers') == 1 and not c.get('doors') and not {'drawer_knobs', 'drawer_bars', 'drawer_widths', 'filler'} & c.keys(),
                   cw, '"drawer_front" supplies the front and pulls for one drawer on its own')
            for key in ('drawer_front', 'surround'):
                if key in c:
                    panels = [q for prop in spec.get('props', []) for q in prop.get('split', []) if q.get('name') == c[key]]
                    p.need(len(panels) == 1 and not {'remove', 'loose', 'slide', 'hinge', 'on'} & panels[0].keys(),
                           cw, f'"{key}" names a fixed split part in this room')
        if 'drawer_knobs' in c or 'drawer_bars' in c or 'drawer_widths' in c:
            check_drawer_rows(p, c, cw)
        for k, v in c.get('colours', {}).items():
            p.need(k in ('cabinet', 'kick', 'door', 'knob') and v in colours, cw,
                   f'"colours" repaints its "cabinet", "kick", "door" or "knob" in another of the room\'s colours; "{k}": "{v}" is not one')
        p.need(is_box(c.get('box')) and c.get('face') in WALLS, cw, 'a cupboard needs a "box" [[x,y,z],[x,y,z]] and a "face": the side its doors are on')
        for key in ('doors', 'drawers', 'shelves'):
            val = c.get(key, 0)
            p.need(isinstance(val, int) and not isinstance(val, bool) and val >= 0, cw, f'"{key}" is how many: 0, 1, 2...')
        p.need('shelves' not in c or c.get('doors', 0) > 0, cw, '"shelves" goes on a cupboard with "doors"')
        p.need('filler' not in c or (isinstance(c['filler'], list) and len(c['filler']) == 2 and all(isinstance(v, (int, float)) and 0 <= v <= 0.3 for v in c['filler'])),
               cw, '"filler" is [low end, high end]: metres of plain face left at each end, 0 to 0.3')
        p.need('hinges' not in c or (isinstance(c['hinges'], list) and len(c['hinges']) == c.get('doors', 0) and all(h in ('low', 'high') for h in c['hinges'])),
               cw, '"hinges" lists "low" or "high" for each door: the end it hangs from (low is west or south)')
        p.need('swing' not in c or (isinstance(c['swing'], (int, float)) and 30 <= c['swing'] <= 180), cw, '"swing" is how far its doors open, 30 to 180 degrees')
        if is_box(c.get('box')) and isinstance(c.get('doors', 0), int) and isinstance(c.get('drawers', 0), int) and c.get('drawers', 0) > 0:
            (_, _, z0), (_, _, z1) = c['box']
            face = z1 - z0 - 0.05 - (0.10 if z0 < 0.05 else 0.0)   # the front, inside its margins and above a kick board
            if c.get('doors', 0):
                p.need(face - 0.16 * c['drawers'] >= 0.15, cw, f'{c["drawers"]} drawers of 16 cm leave no room for the doors below them: make it taller, or have fewer drawers')
            else:
                p.need(face / c['drawers'] >= 0.08, cw, f'{c["drawers"]} drawers are each under 8 cm tall: make it taller, or have fewer drawers')
    names = [x.get('name') for key in ('props', 'boxes', 'cupboards') for x in spec.get(key, [])]
    fittings = spec.get('pc_meshes', {})
    edges = spec.get('pc_edges_mm', {})
    if p.need(isinstance(edges, dict), where, 'pc_edges_mm must be a map of prop to radius'):
        for prop, radius in edges.items():
            p.need(prop in names, where, f'pc_edges_mm names an unknown prop "{prop}"')
            p.need(is_number(radius) and 0 < radius <= 30, where, f'bad edge radius for "{prop}"')
    if p.need(isinstance(fittings, dict), where, 'pc_meshes must be a map of part to drawing'):
        parts = {item.get('name') for prop in spec.get('props', [])
                 for item in [prop] + prop.get('split', []) + prop.get('add', [])}
        for part, drawing in fittings.items():
            p.need(part in parts, where, f'pc_meshes names an unknown part "{part}"')
            p.need(safe_name(drawing), where, f'bad PC drawing name for "{part}"')
    for n in {n for n in names if names.count(n) > 1}:
        p.append(f'{where}: two props are called "{n}"')
    for prop in spec.get('props', []):
        check_prop(p, f'{where} prop "{prop.get("name")}"', prop, models, spec)
        at = prop.get('at') if isinstance(prop.get('at'), dict) else {}
        if is_number(at.get('x')) and is_number(at.get('y')):
            z = at['z'] if isinstance(at.get('z'), dict) else {}
            middle = (at['x'], at['y'], z.get('bottom', z.get('centre', 0)))
            for b in spec.get('boxes', []):
                if b.get('wall') and is_box(b.get('box')) and not {'plan', 'slope'} & b.keys():
                    lo, hi = b['box']
                    p.need(not (all(lo[i] < middle[i] < hi[i] for i in (0, 1)) and lo[2] <= middle[2] < hi[2]), where,
                           f'"{prop.get("name")}" stands with its middle inside "{b.get("name")}": the wall hides it')
            wall = outer_wall_at(spec, at['x'], at['y'])
            p.need(wall is None, where, f'"{prop.get("name")}" stands with its middle inside the {wall} wall of the room: the wall hides it')
    for cam in spec.get('cameras', []):
        p.need(safe_name(cam.get('name')), where, 'a camera name must be a portable filename')
        p.need(set(cam) == {'name', 'eye', 'look'} and is_point(cam['eye']) and is_point(cam['look']),
               f'{where} camera "{cam.get("name")}"', 'needs "name", "eye" [x,y,z] and "look" [x,y,z]')
    checks = spec.get('checks', {})
    for key in ('sizes', 'whole'):
        for prop_name in checks.get(key, {}):
            p.need(prop_name in names, where, f'checks.{key} names "{prop_name}", which is not a prop')
    check_clips_file(p, ROOMS / name / 'clips.json', f'rooms/{name}/clips.json')
    return p


def outer_wall_at(spec: dict, x: float, y: float) -> str | None:
    """The wall of an indoor room that this place is inside. A doorway or a window in it is free."""
    if 'outdoors' in spec or not is_point(spec.get('size'), 2):   # a yard has only some walls; a missing size is reported already
        return None
    width, depth = spec['size']
    for wall, past, along, length in (('west', -x, y, depth), ('east', x - width, y, depth), ('south', -y, x, width), ('north', y - depth, x, width)):
        if 0 < past < spec['wall_thickness'] and 0 <= along <= length and not any(
                o.get('wall') == wall and o['from'] <= along <= o['from'] + o['width'] for o in spec.get('openings', [])):
            return wall
    return None


def check_drawer_rows(p: Problems, cupboard: dict, where: str) -> None:
    rows = cupboard.get('drawers')
    p.need(type(rows) is int and rows > 0, where, 'drawer options need at least one row of drawers')
    for key in ('drawer_knobs', 'drawer_bars'):
        p.need(isinstance(cupboard.get(key, False), bool), where, f'"{key}" must be true or false')
    p.need(not (cupboard.get('drawer_knobs') and cupboard.get('drawer_bars')), where,
           'choose either "drawer_knobs" or "drawer_bars" for a drawer')
    if 'drawer_widths' not in cupboard:
        return
    widths = cupboard['drawer_widths']
    if not p.need(isinstance(widths, list) and len(widths) == rows, where,
                  '"drawer_widths" needs one list of widths per row'):
        return
    filler = cupboard.get('filler', [0, 0])
    for weights in widths:
        if not p.need(isinstance(weights, list) and len(weights) > 0 and all(is_number(w) and w > 0 for w in weights),
                      where, 'each row of "drawer_widths" needs positive widths'):
            continue
        if is_box(cupboard.get('box')) and isinstance(filler, list) and all(is_number(n) for n in filler):
            axis = 1 if cupboard.get('face') in ('east', 'west') else 0
            span = cupboard['box'][1][axis] - cupboard['box'][0][axis] - sum(filler)
            p.need(span * min(weights) / sum(weights) >= 0.10, where, 'a drawer needs at least 10 cm across for its sides and pull')


def check_clips_data(p: Problems, data: object, where: str) -> None:
    if not p.need(isinstance(data, dict), where, 'clips.json must be a JSON object'):
        return
    if 'about' in data:
        p.need(isinstance(data['about'], str) and bool(data['about'].strip()), where, '"about" must be a non-empty string')
    groups = [k for k in data if k != 'about']
    p.need(bool(groups), where, 'clips.json must define at least one clip group')
    for group in groups:
        gw = f'{where} "{group}"'
        p.need(safe_name(group), gw, 'clip group name must be a portable folder name')
        cues = data[group]
        if not p.need(isinstance(cues, list) and len(cues) > 0, gw, 'clip group must be a non-empty list of cues'):
            continue
        seen_fps: set[tuple[str, str]] = set()
        for idx, cue in enumerate(cues, 1):
            cw = f'{gw}[{idx}]'
            if not p.need(isinstance(cue, dict), cw, 'each cue must be an object'):
                continue
            check_keys(p, cw, cue, {'episode', 'seconds', 'fingerprint', 'note'}, {'voice', 'fade'})
            ep = cue.get('episode')
            p.need(isinstance(ep, str) and EPISODE_RE.fullmatch(ep) is not None, cw, '"episode" must look like "S01E03"')
            sec = cue.get('seconds')
            p.need(is_number(sec) and 0.5 <= sec <= 120.0, cw, '"seconds" must be between 0.5 and 120')
            p.need(isinstance(cue.get('voice', False), bool), cw, '"voice" must be true or false')
            fade = cue.get('fade', 0.05)
            p.need(is_number(fade) and 0.01 <= fade <= 5.0 and (not is_number(sec) or fade <= sec / 2), cw,
                   '"fade" must be between 0.01 and 5 seconds, and at most half the clip')
            note = cue.get('note')
            p.need(isinstance(note, str) and bool(note.strip()), cw, '"note" must briefly describe the show moment')
            fp = cue.get('fingerprint')
            if p.need(isinstance(fp, str) and len(fp) > 0, cw, '"fingerprint" must be base64 Chromaprint data'):
                try:
                    raw = base64.b64decode(fp, validate=True)
                except Exception:
                    raw = b''
                if p.need(len(raw) > 0 and len(raw) % 4 == 0, cw, '"fingerprint" is not valid 32-bit base64 data'):
                    vals = struct.unpack(f'<{len(raw) // 4}I', raw)
                    p.need(35 <= len(vals) <= 55, cw,
                           f'"fingerprint" must hold 35..55 Chromaprint values (~8 s cue); got {len(vals)}')
                    p.need(len(set(vals)) >= 8, cw, '"fingerprint" is degenerate (too few distinct values)')
                    key = (str(ep), fp)
                    p.need(key not in seen_fps, cw, 'duplicate cue fingerprint in the same group')
                    seen_fps.add(key)


def check_clips_file(p: Problems, path: Path, where: str) -> None:
    if not path.is_file():
        return
    try:
        data = json.loads(path.read_text(encoding='utf-8'))
    except json.JSONDecodeError as exc:
        p.append(f'{where}: invalid JSON ({exc})')
        return
    check_clips_data(p, data, where)


# The four credited TV samples and tiny automated test signals already in the
# project are the only video and album files that belong in a checkout.
MEDIA_FIXTURES = {
    'godot/episodes/S01E01 How To Add Episodes.ogv',
    'godot/episodes/S01E02 Fiddlesticks 1930.ogv',
    'godot/episodes/S01E03 Night of the Living Dead.ogv',
    'godot/episodes/S01E04 Apollo 11 Liftoff.ogv',
    'godot/tests/media/episodes/S01E01 Test Signal.ogv',
    'godot/tests/media/clips/tv-room/phone/1.ogg',
    'godot/tests/media/music/Test Album/1-first.wav',
    'godot/tests/media/music/Test Album/1-second.wav',
    'godot/tests/media/music/Test Album/2-third.wav',
}


def private_path(name: str) -> bool:
    """Catch a forced add too. Paths are relative to the Git index root."""
    if name in MEDIA_FIXTURES:
        return False
    path = Path(name.lower().replace('\\', '/'))
    if path.parts[:2] in (('.github', 'workflows'), ('godot', 'generated'), ('godot', '.godot'),
                          ('godot', 'android'), ('godot', 'addons'), ('godot', 'media'), ('godot', 'music')):
        return True
    if path.parts[:3] == ('godot', 'tests', 'media') and path.name != '.gdignore' and path.suffix != '.import':
        return True
    if path.parts[:1] in (('out',), ('media',), ('captures',)) or 'ps3_game' in path.parts:
        return True
    if path.name in ('local.json', 'ps3_disc.sfb', '.env') or (
            path.name.startswith('.env.') and path.name != '.env.example'):
        return True
    if path.suffix in ('.wav', '.ogg'):
        return path.parent != Path('godot/sounds')
    if path.suffix == '.glb':
        return 'models' not in path.parts[:1]
    return path.suffix in {
        '.apk', '.idsig', '.aab', '.apks', '.pck', '.keystore', '.jks', '.pem', '.pfx', '.key',
        '.str', '.fbx', '.blend', '.zip', '.iso', '.mp4', '.mkv', '.mov', '.m4v', '.avi', '.ogv',
        '.mp3', '.m4a', '.aac', '.flac', '.webm',
    }


def check_index(problems: Problems) -> None:
    if not (ROOT / '.git').exists():  # A source archive still gets all the asset and spec checks.
        return
    try:
        files = subprocess.check_output(['git', 'ls-files', '-z'], cwd=ROOT).decode('utf-8').split('\0')
    except (OSError, subprocess.CalledProcessError, UnicodeError) as exc:
        problems.append(f'could not check the Git index: {exc}')
        return
    for name in files:
        if name and private_path(name):
            problems.append(f'{name}: keep builds, private files, media and hosted workflows out of Git')


def places_with_only_clips() -> list[str]:
    """The church and the square have no room sheet, just show clips (rooms/<place>/clips.json)."""
    return sorted(f.parent.name for f in ROOMS.glob('*/clips.json') if not (f.parent / 'spec.json').exists())


def main(rooms: list[str]) -> int:
    problems = Problems()
    check_index(problems)
    check_models(problems)
    models = load_models()
    clips_only = places_with_only_clips()
    for place in clips_only:
        if not rooms or place in rooms:
            problems.need(safe_name(place), f'rooms/{place}', 'the folder needs a portable name')
            check_clips_file(problems, ROOMS / place / 'clips.json', f'rooms/{place}/clips.json')
    rooms = ([room for room in rooms if room not in clips_only] if rooms
             else sorted(d.name for d in ROOMS.iterdir() if (d / 'spec.json').exists()))
    for room in rooms:
        problems += check_room(room, models)
    problems += check_neighbours(rooms)
    for line in problems:
        print('PROBLEM', line)
    print('specs ok' if not problems else f'{len(problems)} problem(s)')
    return 1 if problems else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
