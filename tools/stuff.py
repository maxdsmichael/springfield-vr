"""Writes into the PC models what each part is made of, and which way its grain runs.

    python tools/stuff.py                  every built room
    python tools/stuff.py kitchen          one room
    python tools/stuff.py --list kitchen   what each part of a room is painted with, and the stuff it gets
    python tools/stuff.py --tiles          only the drawn patterns (tools/stuff_tiles)

The Quest's models stay as they are. The PC loads its own copies from godot/generated/pc_detail/rooms.
Every corner carries four more numbers there: where it is in its own piece of wood, cloth or steel, in
metres with the grain along x, and which stuff that is. godot/shaders/pc_stuff.gdshaderinc reads them.

rooms/stuff.json lists the stuffs and says what a paint is made of when nobody says more. A room's own
rooms/<room>/stuff.json goes first. docs/materials.md explains both.
"""
import hashlib
import io
import json
import struct
import sys
import zlib
from concurrent.futures import ProcessPoolExecutor
from fnmatch import fnmatchcase
from functools import lru_cache
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import stuff_tiles  # noqa: E402
from config import GENERATED, OUT, ROOMS  # noqa: E402

FOLDER = GENERATED / 'pc_detail'
AXES = {'x': 0, 'y': 1, 'z': 2}
STEEP = .5       # the steepest slope a tile holds: pc_stuff.gdshaderinc has the same number
ACROSS = 4       # tiles in a row of the sheet
SAWN = .12       # no board here is thicker: a wider end is a panel, with a grain of its own (metres)
CRUMB = 4e-4     # a patch smaller than this has no grain of its own (square metres)
NUMBERS = ('relief', 'tone', 'gloss', 'toss', 'rough', 'specular', 'metal', 'polish', 'sheen', 'boards', 'hue', 'coat')


@lru_cache(None)
def shared() -> dict:
    return json.loads((ROOMS / 'stuff.json').read_text(encoding='utf-8'))


@lru_cache(None)
def table(room: str) -> dict:
    """A room's own say. The town's copies of the yards share theirs with the house."""
    # The furniture drawn for the PC: drawing -> colour, or 'rough 0.28' as drawn. And Moe's: mesh -> colour, or
    # the thing's name in the study (tools/blender/tavern.py).
    if room in ('fittings', 'tavern'):
        return json.loads((ROOMS / f'stuff-{room}.json').read_text(encoding='utf-8'))
    for name in (room, room.removeprefix('town-')):
        file = ROOMS / name / 'stuff.json'
        if file.is_file():
            return json.loads(file.read_text(encoding='utf-8'))
    return {}


def pick(rules: dict, *names: str) -> str | None:
    """The rule for a name: the name itself first, then the first pattern that fits."""
    for name in names:
        if name in rules:
            return rules[name]
    for pattern, rule in rules.items():
        if any(fnmatchcase(name, pattern) for name in names):
            return rule
    return None


def stuff_of(room: str, part: str, extras: dict, material: str, colour: str) -> str:
    """The stuff of one paint of one part, as 'oak' or 'oak/y' (the grain runs along the part's own y)."""
    material = material.lower()
    found = pick(table(room), part)
    if isinstance(found, dict):
        found = pick(found, colour, material)
    base = shared()
    return (found or pick(base['paints'], material, f'{material} {colour}')
            or base['matter'].get(extras.get('material')) or base['kinds_of_part'].get(extras.get('kind'))
            or base['otherwise'])


class Model:
    """A .glb, read just far enough to add numbers to its corners."""
    TYPES = {5120: 'i1', 5121: 'u1', 5122: 'i2', 5123: 'u2', 5125: 'u4', 5126: 'f4'}
    WIDTH = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}

    def __init__(self, path: Path):
        data = path.read_bytes()
        size = struct.unpack_from('<I', data, 12)[0]
        self.json = json.loads(data[20:20 + size])
        self.bin = bytearray(data[28 + size:])
        self.pictures = {}

    def rows(self, accessor: int) -> np.ndarray:
        a = self.json['accessors'][accessor]
        view = self.json['bufferViews'][a['bufferView']]
        kind, width = np.dtype(self.TYPES[a['componentType']]), self.WIDTH[a['type']]
        start = view.get('byteOffset', 0) + a.get('byteOffset', 0)
        step = view.get('byteStride') or kind.itemsize * width
        raw = np.frombuffer(self.bin, np.uint8, count=step * (a['count'] - 1) + kind.itemsize * width, offset=start)
        return np.ascontiguousarray(np.lib.stride_tricks.as_strided(raw, (a['count'], kind.itemsize * width), (step, 1)))

    def read(self, accessor: int) -> np.ndarray:
        a = self.json['accessors'][accessor]
        kind, width = np.dtype(self.TYPES[a['componentType']]), self.WIDTH[a['type']]
        values = self.rows(accessor).view(kind).reshape(a['count'], width)
        if a.get('normalized'):
            values = values / np.iinfo(kind).max
        return values

    def put(self, raw: bytes, target: int, **about) -> int:
        self.bin += b'\0' * (-len(self.bin) % 4)
        self.json['bufferViews'].append({'buffer': 0, 'byteOffset': len(self.bin), 'byteLength': len(raw), 'target': target})
        self.bin += raw
        self.json['accessors'].append({**about, 'bufferView': len(self.json['bufferViews']) - 1})
        return len(self.json['accessors']) - 1

    def add(self, values: np.ndarray) -> int:
        """Pairs of numbers, a pair for each corner."""
        return self.put(values.astype('<f4').tobytes(), 34962, componentType=5126, count=len(values), type='VEC2')

    def widen(self, primitive: dict, again: np.ndarray, corners: np.ndarray) -> None:
        """Adds these corners once more at the end, so that both sides of a joint can have a grain of their own."""
        for name, accessor in primitive['attributes'].items():
            rows, about = self.rows(accessor), self.json['accessors'][accessor]
            rows = np.concatenate((rows, rows[again]))
            pad = np.zeros((len(rows), -rows.shape[1] % 4), np.uint8)
            primitive['attributes'][name] = self.put(np.hstack((rows, pad)).tobytes(), 34962, **{
                key: about[key] for key in ('componentType', 'type', 'normalized', 'min', 'max') if key in about}, count=len(rows))
            if pad.shape[1]:
                self.json['bufferViews'][-1]['byteStride'] = rows.shape[1] + pad.shape[1]
        primitive['indices'] = self.put(corners.astype('<u4').tobytes(), 34963, componentType=5125, count=len(corners), type='SCALAR')

    def save(self, path: Path) -> bool:
        self.bin += b'\0' * (-len(self.bin) % 4)
        self.json['buffers'][0]['byteLength'] = len(self.bin)
        text = json.dumps(self.json, separators=(',', ':')).encode()
        text += b' ' * (-len(text) % 4)
        data = b''.join((struct.pack('<4sII', b'glTF', 2, 28 + len(text) + len(self.bin)),
                         struct.pack('<I4s', len(text), b'JSON'), text, struct.pack('<I4s', len(self.bin), b'BIN\0'), self.bin))
        if path.is_file() and path.read_bytes() == data:
            return False      # Godot imports a file again when it is written again
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
        return True

    def picture(self, texture: int) -> np.ndarray:
        if texture not in self.pictures:
            image = self.json['images'][self.json['textures'][texture]['source']]
            view = self.json['bufferViews'][image['bufferView']]
            start = view.get('byteOffset', 0)
            self.pictures[texture] = np.asarray(Image.open(io.BytesIO(bytes(self.bin[start:start + view['byteLength']]))).convert('RGB'))
        return self.pictures[texture]

    def colours(self, primitive: dict, painter: 'Model', material: int | None) -> np.ndarray:
        """The paint of every corner, as one number: 0xRRGGBB on the screen. A picture is one paint, -1.
        painter: the model that holds the paint. A rounded part has none of its own and wears the room's."""
        count = self.json['accessors'][primitive['attributes']['POSITION']]['count']
        paint = {} if material is None else painter.json['materials'][material].get('pbrMetallicRoughness', {})
        texture = paint.get('baseColorTexture')
        if texture:
            image = painter.picture(texture['index'])
            if max(image.shape[:2]) > 64:
                return np.full(count, -1)
            uv = self.read(primitive['attributes']['TEXCOORD_0'])
            h, w = image.shape[:2]
            at = np.floor((uv % 1.0) * [w, h]).astype(int)
            rgb = image[at[:, 1].clip(0, h - 1), at[:, 0].clip(0, w - 1)].astype(int)
        else:
            linear = np.tile(paint.get('baseColorFactor', [1, 1, 1, 1])[:3], (count, 1))
            if 'COLOR_0' in primitive['attributes']:
                linear = linear * self.read(primitive['attributes']['COLOR_0'])[:, :3]
            rgb = np.where(linear <= .0031308, linear * 12.92, 1.055 * np.maximum(linear, 0) ** (1 / 2.4) - .055)
            rgb = np.rint(rgb.clip(0, 1) * 255).astype(int)
        return rgb[:, 0] << 16 | rgb[:, 1] << 8 | rgb[:, 2]


def hexed(paint: int) -> str:
    return '' if paint < 0 else f'#{paint:06X}'


def scales(model: Model) -> dict:
    """How large every node is drawn, along its own axes."""
    sizes, nodes = {}, model.json['nodes']

    def visit(n: int, size: np.ndarray) -> None:
        sizes[n] = size * nodes[n].get('scale', [1, 1, 1])
        for child in nodes[n].get('children', []):
            visit(child, sizes[n])
    for scene in model.json['scenes']:
        for n in scene['nodes']:
            visit(n, np.ones(3))
    return sizes


def pieces(ids: np.ndarray, triangles: np.ndarray) -> np.ndarray:
    """Which separate piece every welded corner belongs to."""
    label = np.arange(ids.max() + 1)
    corners = ids[triangles]
    while True:
        low = label[corners].min(axis=1)
        new = label.copy()
        for i in range(3):
            np.minimum.at(new, corners[:, i], low)
        new = new[new]
        if np.array_equal(new, label):
            return label[ids]
        label = new


def frame(points: np.ndarray, along: int | None) -> np.ndarray:
    """Three axes for a piece: its length, its width, its thickness. The part's own axes unless it lies at an angle."""
    best = np.eye(3)
    if along is None and len(points) > 3:
        _, turned = np.linalg.eigh(np.cov((points - points.mean(axis=0)).T))
        if np.prod(np.ptp(points @ turned, axis=0) + .001) < .72 * np.prod(np.ptp(points, axis=0) + .001):
            best = turned.T
    extent = np.ptp(points @ best.T, axis=0)
    order = list(np.argsort(-extent, kind='stable'))
    if along is not None:
        order = [along] + [i for i in order if i != along]
    best = best[order]
    if np.linalg.det(best) < 0:
        best[2] = -best[2]
    return best


def unit(ways: np.ndarray) -> np.ndarray:
    return ways / np.maximum(np.linalg.norm(ways, axis=-1, keepdims=True), 1e-12)


def reach(starts: np.ndarray, ways: np.ndarray, corner: np.ndarray, side: np.ndarray, other: np.ndarray, far: float) -> np.ndarray:
    """How far each ray goes through a piece before it comes out."""
    out, some = np.full(len(starts), far), max(1, 2_000_000 // len(corner))
    for i in range(0, len(starts), some):
        start, way = starts[i:i + some, None], ways[i:i + some, None]
        with np.errstate(divide='ignore', invalid='ignore'):
            across = np.cross(way, other)
            share = 1 / (across * side).sum(axis=-1)
            to = start - corner
            u = share * (to * across).sum(axis=-1)
            turned = np.cross(to, side)
            v = share * (way * turned).sum(axis=-1)
            t = share * (turned * other).sum(axis=-1)
            hit = np.isfinite(share) & (u > -1e-5) & (v > -1e-5) & (u + v < 1 + 1e-5) & (t > 1e-6)
        out[i:i + some] = np.where(hit, t, far).min(axis=1)
    return out


def grain(points: np.ndarray, triangles: np.ndarray, main: np.ndarray) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Which way the wood runs in every triangle of a piece: along a leg, round a bend, up the side of a cupboard.

    Feels through the wood from each triangle. The grain goes where it is long and narrow. Only a small face with
    much wood behind it is a sawn end."""
    corner, second, third = (points[triangles[:, i]] for i in range(3))
    normal = np.cross(second - corner, third - corner)
    area, normal = np.linalg.norm(normal, axis=1) / 2, unit(normal)
    far = float(np.linalg.norm(np.ptp(points[triangles.reshape(-1)], axis=0)))
    # The sides of the triangles run along the leg or across it already: no need to try every angle.
    sides = unit(np.stack((second - corner, third - second, corner - third), axis=1))
    tries = np.concatenate((sides, np.cross(normal[:, None], sides)), axis=1)      # i and i + 3 are square to each other
    rays = np.concatenate((tries, -tries, -normal[:, None]), axis=1)
    middle = (corner + second + third) / 3 - normal * 3e-4
    free = reach(np.repeat(middle, 13, axis=0), rays.reshape(-1, 3), corner, second - corner, third - corner, far).reshape(-1, 13)
    long = free[:, :6] + free[:, 6:12]
    narrow = np.roll(long, 3, axis=1)
    best, row = np.argmax(long / narrow, axis=1), np.arange(len(triangles))
    # A square panel could go either way: upright on a side, with the rest of the piece on a top.
    wish = np.where(np.abs(normal[:, 1:2]) < .5, [[0, 1, 0]], main[None])
    even = long[row, best] < 1.3 * narrow[row, best]
    best = np.where(even, np.argmax(np.abs((tries * wish[:, None]).sum(axis=-1)), axis=1), best)
    way = tries[row, best]
    sawn = (free[:, 12] > 1.5 * long[row, best]) & (narrow[row, best] < SAWN)
    return np.where(sawn[:, None], normal, way), normal, area


def runs(ids: np.ndarray, way: np.ndarray, area: np.ndarray) -> tuple[np.ndarray, list]:
    """Joins the triangles where the grain goes on. It breaks at a joint, where a carpenter would have one."""
    borders = {}
    for t, (a, b, c) in enumerate(ids.tolist()):
        for edge in ((a, b), (b, c), (c, a)):
            borders.setdefault((min(edge), max(edge)), []).append(t)
    pairs = np.array([(a, b) for on in borders.values() for a, b in zip(on, on[1:])], int).reshape(-1, 2)
    on = pairs[np.abs((way[pairs[:, 0]] * way[pairs[:, 1]]).sum(axis=1)) > .82]      # 35 degrees
    label = np.arange(len(ids))
    while True:
        new = label.copy()
        np.minimum.at(new, on.reshape(-1), label[on[:, ::-1]].reshape(-1))
        new = new[new]
        if np.array_equal(new, label):
            break
        label = new
    # Crumbs go with their largest neighbour, and take its grain.
    for _ in range(6):
        size = np.bincount(label, area, len(ids))
        crumb = size[label] < max(CRUMB, .01 * area.sum())
        found = {}
        for a, b in np.concatenate((pairs, pairs[:, ::-1])).tolist():
            if crumb[a] and size[label[b]] > size[label[a]] and size[label[b]] > found.get(label[a], (0,))[0]:
                found[label[a]] = size[label[b]], label[b], way[b].copy()
        if not found:
            break
        for old, (_, new, grain_there) in found.items():
            way[label == old] = grain_there
        label = np.array([found[l][1] if l in found else l for l in label.tolist()])
    return label, pairs.tolist()


def unroll(points: np.ndarray, triangles: np.ndarray, way: np.ndarray, normal: np.ndarray, area: np.ndarray, pairs: list) -> np.ndarray:
    """Where each corner of a run is, measured along the grain, also round a bend. Points are the run's own."""
    beside = {}
    for a, b in pairs:
        beside.setdefault(a, []).append(b)
        beside.setdefault(b, []).append(a)
    axes = np.zeros((len(triangles), 3, 3))
    done = np.zeros(len(triangles), bool)
    for first in np.argsort(-area):
        if done[first]:
            continue
        flat = unit(normal[first] - way[first] * (normal[first] @ way[first]))
        if np.linalg.norm(flat) < .5:       # a sawn end
            flat = unit(np.cross(way[first], np.eye(3)[np.argmin(np.abs(way[first]))]))
        axes[first] = way[first], np.cross(flat, way[first]), flat
        done[first], queue = True, [first]
        for t in queue:
            for other in beside.get(t, []):
                if not done[other]:
                    along = way[other] if way[other] @ axes[t, 0] > 0 else -way[other]
                    wide = unit(axes[t, 1] - along * (along @ axes[t, 1]))
                    axes[other] = along, wide, np.cross(along, wide)
                    done[other] = True
                    queue.append(other)
    mean = unit((axes[:, 0] * area[:, None]).sum(axis=0))
    if ((axes[:, 0] @ mean) > .99).all():      # straight
        biggest = np.argmax(area)
        wide = unit(axes[biggest, 1] - mean * (mean @ axes[biggest, 1]))
        return points @ np.stack((mean, wide, np.cross(mean, wide))).T
    # Bent: the flat map whose steps along every triangle fit its own axes best.
    a, b, c = (points[triangles[:, i]] for i in range(3))
    lean = np.stack([np.cross(normal, side) for side in (c - b, a - c, b - a)], axis=1) / np.maximum(2 * area, 1e-12)[:, None, None]
    n = len(points)
    square, wanted = np.eye(n) * 1e-12, np.zeros((n, 3))
    for i in range(3):
        np.add.at(wanted, triangles[:, i], np.einsum('t,tk,tjk->tj', area, lean[:, i], axes))
        for j in range(3):
            np.add.at(square, (triangles[:, i], triangles[:, j]), area * (lean[:, i] * lean[:, j]).sum(axis=-1))
    square += np.eye(n) * 1e-9 * np.trace(square) / n
    return np.linalg.solve(square, wanted)


def knotty(points: np.ndarray, triangles: np.ndarray, turn: np.ndarray) -> bool:
    """A piece that no single board could be: bent, branching, a frame, or as fat as a cupboard."""
    extent = np.ptp(points[triangles.reshape(-1)] @ turn.T, axis=0)
    corner, second, third = (points[triangles[:, i]] - points[triangles[0, 0]] for i in range(3))
    filled = abs((corner * np.cross(second, third)).sum()) / 6
    return len(triangles) <= 1500 and (extent[1:].min() > SAWN or filled < .5 * np.prod(extent) > 1e-6)


def dress(room: str, source: Path, target: Path, names: dict | None = None, extras: dict | None = None,
          report: dict | None = None) -> dict:
    """Copies a model with its stuff. names: node -> the part it redraws. Returns every part's extras."""
    model = Model(source)
    kinds = list(shared()['stuffs'])
    size_of = scales(model)
    seen, infos = set(), {}
    for n, node in enumerate(model.json['nodes']):
        if 'mesh' not in node or node['mesh'] in seen:
            continue
        seen.add(node['mesh'])
        part = (names or {}).get(node['name'], node['name'])
        info = (extras or {}).get(part) or node.get('extras', {})
        infos[part] = info
        for slot, primitive in enumerate(model.json['meshes'][node['mesh']]['primitives']):
            if primitive.get('mode', 4) != 4 or 'indices' not in primitive:
                continue
            points = model.read(primitive['attributes']['POSITION']) * size_of[n]
            triangles = model.read(primitive['indices']).astype(int).reshape(-1, 3)
            # A rounded model has placeholders: the room's own paint goes in this slot.
            painter, number = info.get('slots', {}).get(slot, (model, primitive.get('material')))
            paints = model.colours(primitive, painter, number)
            material = '' if number is None else painter.json['materials'][number]['name']
            finish = np.zeros(len(points))
            things = info.get('names') if room == 'tavern' else None
            made = node.get('extras', {}).get('stuffs') if slot == node.get('extras', {}).get('made') else None
            if things or made or room == 'fittings':
                finish = np.rint(model.read(primitive['attributes']['TEXCOORD_0'])[:, 0] * (1 if things or made else 100))
            welded = np.unique(np.column_stack((np.rint(points * 1e5), paints, finish)), axis=0, return_inverse=True)[1].reshape(-1)
            label = pieces(welded, triangles)
            own = np.zeros((len(points), 4), np.float32)
            joints, board = np.zeros((len(triangles), 3, 4)), np.zeros(len(triangles), int)      # for pieces of several boards
            for piece in np.unique(label):
                here = np.flatnonzero(label == piece)
                colour = hexed(int(paints[here[0]]))
                if room == 'fittings':
                    material = f'rough {finish[here[0]] / 100:.2f}'
                elif things:
                    material = things[int(finish[here[0]])].lower()
                # A new colour on a prop drawn for the PC names its stuff itself (tools/blender/pc_props).
                said = made[int(finish[here[0]])] if made else stuff_of(room, part, info, material, colour)
                name, _, axis = said.partition('/')
                if name not in kinds:
                    sys.exit(f'{room}/{part}: no stuff is called {name!r} (rooms/stuff.json)')
                look = shared()['stuffs'][name]
                if report is not None:
                    line = report.setdefault((part, material, colour), [name + ('/' + axis if axis else ''), 0.0])
                    a, b, c = (points[triangles[label[triangles[:, 0]] == piece][:, i]] for i in range(3))
                    line[1] += float(np.linalg.norm(np.cross(b - a, c - a), axis=1).sum() / 2)
                turn = frame(points[here], AXES.get(axis))
                mine = np.flatnonzero(label[triangles[:, 0]] == piece)
                if look['size'][0] != look['size'][1] and not axis and not look.get('boards') and report is None \
                        and knotty(points, triangles[mine], turn):
                    corners = triangles[mine]
                    way, normal, area = grain(points, corners, turn[0])
                    run, pairs = runs(welded[corners], way, area)
                    for number, one in enumerate(np.unique(run)):
                        inside = np.flatnonzero(run == one)
                        _, first, flat = np.unique(welded[corners[inside]], return_index=True, return_inverse=True)
                        place = {t: i for i, t in enumerate(inside.tolist())}
                        near = [(place[a], place[b]) for a, b in pairs if a in place and b in place]
                        at = unroll(points[corners[inside].reshape(-1)[first]], flat.reshape(-1, 3), way[inside], normal[inside], area[inside], near)
                        seed = np.random.default_rng(zlib.crc32(f'{part} {slot} {piece} {number}'.encode()))
                        at += seed.uniform(0, 4, 3) - at.min(axis=0)
                        at = np.column_stack((at, np.full(len(at), kinds.index(name) + seed.uniform(.05, .95))))
                        joints[mine[inside]] = at[flat.reshape(-1, 3)]
                        board[mine[inside]] = board.max() + 1
                    continue
                # Every piece is cut from another place in the tree. The number is made from its name, so a
                # new build cuts the same one.
                seed = np.random.default_rng(zlib.crc32(f'{part} {slot} {piece}'.encode()))
                at = points[here] @ turn.T
                low = at.min(axis=0)
                shift = seed.uniform(0, 4, 3) - low
                if look.get('boards'):    # whole boards, from the edge
                    shift[1] = look['boards'] * seed.integers(0, 20) - low[1]
                own[here, :3] = at + shift
                own[here, 3] = kinds.index(name) + seed.uniform(.05, .95)
            if board.any():
                # A corner where two boards meet is there once for each.
                joints = np.where(board[:, None, None] > 0, joints, own[triangles]).reshape(-1, 4)
                pairs, first, back = np.unique(np.column_stack((triangles.reshape(-1), board.repeat(3))), axis=0, return_index=True, return_inverse=True)
                again = np.append(False, pairs[1:, 0] == pairs[:-1, 0])
                own[pairs[~again, 0]] = joints[first[~again]]
                own = np.concatenate((own, joints[first[again]])).astype(np.float32)
                model.widen(primitive, pairs[again, 0], np.where(again, len(points) + np.cumsum(again) - 1, pairs[:, 0])[back.reshape(-1)])
            primitive['attributes']['TEXCOORD_2'] = model.add(own[:, :2])
            primitive['attributes']['TEXCOORD_3'] = model.add(own[:, 2:])
    # What the room painted in each slot, for the rounded models that redraw the same parts.
    for node in model.json['nodes']:
        if 'mesh' in node and not names:
            infos[node['name']] = {**infos.get(node['name'], {}), 'slots': {
                i: (model, p['material'])
                for i, p in enumerate(model.json['meshes'][node['mesh']]['primitives']) if 'material' in p}}
    if report is None:
        model.save(target)
    return infos


def draw(tile: tuple) -> tuple[np.ndarray, float, float]:
    """A pattern as slopes, tone and gloss. Then how uneven it is, and how wide a patch, in metres, evens half of that out."""
    name, size = tile[:2]
    sheet = stuff_tiles.Sheet(name, size)
    height, tone, gloss = stuff_tiles.every()[name](sheet)
    slopes = [slope.clip(-STEEP, STEEP) for slope in sheet.slopes(height)]
    waves = sum(np.abs(np.fft.fft2(slope)) ** 2 for slope in slopes)
    waves[0, 0] = 0
    wide = np.geomspace(2e-5, .2, 60)
    left = [np.sinc(sheet.fy[:, 0] * w) ** 2 @ waves @ np.sinc(sheet.fx[0] * w) ** 2 for w in wide]
    half = float(np.exp(np.interp(waves.sum() * -.5, -np.array(left), np.log(wide))))
    uneven = float(sum((slope ** 2).mean() for slope in slopes))
    return np.stack([*slopes, tone.clip(-1, 1), gloss.clip(-1, 1)], axis=-1).astype(np.float32), uneven, half


def draw_tiles() -> None:
    """One sheet with every pattern in use, and the numbers that go with each stuff."""
    stuffs = shared()['stuffs']
    tiles = []      # pattern, size, and the pattern it is seen beside: a sawn end is kept at the scale of its long sides
    wanted = {}
    for name, look in stuffs.items():
        size = look['size']
        for key in ('tile', 'end'):
            if key in look:
                tile = (look[key], tuple(size) if key == 'tile' else (size[1], size[1]), (look['tile'], tuple(size)))
                if tile not in tiles:
                    tiles.append(tile)
                wanted[name, key] = tiles.index(tile)
    FOLDER.mkdir(parents=True, exist_ok=True)
    source = b''.join(p.read_bytes() for p in sorted((Path(__file__).parent / 'stuff_tiles').glob('*.py')))
    stamp = hashlib.sha256(source + json.dumps(['fit to 256 steps', tiles]).encode()).hexdigest()
    note = FOLDER / 'stuff.stamp'
    drawn = json.loads(note.read_text()) if note.is_file() and note.read_text()[:1] == '{' else {}
    if drawn.get('stamp') != stamp or not (FOLDER / 'stuff.png').is_file():
        drawn = {'stamp': stamp, 'numbers': draw_sheet(tiles)}
        note.write_text(json.dumps(drawn))
        print(f'drew {len(tiles)} patterns', flush=True)
    looks = []
    for name, look in stuffs.items():
        size, relief = look['size'], look.get('relief', 1)
        steep, uneven, half = drawn['numbers'][wanted[name, 'tile']]
        # After the point, how uneven the pattern is, and how wide a patch evens half of it out: the shader makes a
        # thing duller by what gets lost when the pattern is small on the screen. No sawn end: below -1.
        looks += [wanted[name, 'tile'] + min(uneven * relief ** 2, .99), wanted[name, 'end'] + half if 'end' in look else -1 - half,
                  1 / size[0], 1 / size[1], relief * steep / STEEP, *(look.get(key, 0) for key in NUMBERS[1:])]
    (FOLDER / 'stuff.json').write_text(json.dumps({'names': list(stuffs), 'looks': looks}), encoding='utf-8')


def draw_sheet(tiles: list) -> list:
    """All patterns side by side in one picture. Returns the numbers of each."""
    n, down, numbers, steeps = stuff_tiles.SIZE, -(-len(tiles) // ACROSS), [], {}
    sheet = np.full((down * n, ACROSS * n, 4), 128, np.uint8)
    with ProcessPoolExecutor(6) as pool:
        for i, (picture, uneven, half) in enumerate(pool.map(draw, tiles)):
            # Each pattern gets all 256 steps for its own slopes. Enamel would have four of them otherwise.
            steep = steeps.setdefault(tiles[i][2], float(np.abs(picture[..., :2]).max()) or STEEP)
            picture[..., :2] /= steep
            sheet[i // ACROSS * n:(i // ACROSS + 1) * n, i % ACROSS * n:(i % ACROSS + 1) * n] = np.rint((picture.clip(-1, 1) * .5 + .5) * 255)
            numbers.append((steep, uneven, half))
    Image.fromarray(sheet).save(FOLDER / 'stuff.png', compress_level=1)
    (FOLDER / 'stuff.png.import').write_text(IMPORT.format(across=ACROSS, down=down), encoding='utf-8')
    return numbers


IMPORT = """[remap]

importer="2d_array_texture"
type="CompressedTexture2DArray"

[deps]

source_file="res://generated/pc_detail/stuff.png"

[params]

compress/mode=2
compress/high_quality=true
compress/hdr_compression=0
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
slices/horizontal={across}
slices/vertical={down}
"""


def stamp_of(room: str, source: Path, edges: dict | None) -> str:
    """Changes with anything that a room's copies are made from."""
    tables = [ROOMS / 'stuff.json', *(ROOMS / f'stuff-{name}.json' for name in ('fittings', 'tavern')),
              *(ROOMS / name / 'stuff.json' for name in (room, room.removeprefix('town-')))]
    files = [source, OUT / 'rooms' / room / 'tavern.glb', FOLDER / f'{room}.glb', *tables, Path(__file__)]
    digest = hashlib.sha256(json.dumps(edges).encode())
    for file in files:
        digest.update(hashlib.sha256(file.read_bytes()).digest() if file.is_file() else b'none')
    return digest.hexdigest()


def dress_room(room: str) -> None:
    source = FOLDER / 'fittings.glb' if room == 'fittings' else GENERATED / room / 'room.glb'
    if not source.is_file():
        return
    edges = json.loads((FOLDER / 'detail.json').read_text(encoding='utf-8')).get('edges', {}).get(room)
    targets = [FOLDER / 'rooms' / f'{room}.glb']
    if (OUT / 'rooms' / room / 'tavern.glb').is_file():
        targets.append(FOLDER / 'rooms' / f'{room}-tavern.glb')
    if edges and (FOLDER / f'{room}.glb').is_file():
        targets.append(FOLDER / 'rooms' / f'{room}-edges.glb')
    stamp, note = stamp_of(room, source, edges), FOLDER / 'rooms' / f'{room}.stamp'
    if note.is_file() and note.read_text() == stamp and all(target.is_file() for target in targets):
        return   # half a minute a room: only what changed is made again
    note.unlink(missing_ok=True)
    if (OUT / 'rooms' / room / 'tavern.glb').is_file():
        dress('tavern', OUT / 'rooms' / room / 'tavern.glb', FOLDER / 'rooms' / f'{room}-tavern.glb')
    infos = dress(room, source, FOLDER / 'rooms' / f'{room}.glb')
    if edges and (FOLDER / f'{room}.glb').is_file():
        dress(room, FOLDER / f'{room}.glb', FOLDER / 'rooms' / f'{room}-edges.glb', edges, infos)
    note.write_text(stamp)


def show(room: str) -> None:
    report = {}
    if (OUT / 'rooms' / room / 'tavern.glb').is_file():
        dress('tavern', OUT / 'rooms' / room / 'tavern.glb', Path(), report=report)
    dress(room, FOLDER / 'fittings.glb' if room == 'fittings' else GENERATED / room / 'room.glb', Path(), report=report)
    for (part, material, colour), (name, area) in sorted(report.items(), key=lambda r: (r[0][0], -r[1][1])):
        print(f'{part:34} {name:16} {colour:8} {material:34} {area * 1e4:9.0f} cm2')


def main(args: list[str]) -> int:
    if args[:1] == ['--list']:
        for room in args[1:]:
            show(room)
        return 0
    draw_tiles()
    if args[:1] == ['--tiles']:
        return 0
    rooms = args or [*sorted(p.parent.name for p in GENERATED.glob('*/room.glb')), 'fittings']
    with ProcessPoolExecutor(6) as pool:   # no room needs another one
        for room, _ in zip(rooms, pool.map(dress_room, rooms)):
            print('stuff:', room, flush=True)
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
