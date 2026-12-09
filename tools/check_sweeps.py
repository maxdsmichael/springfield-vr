"""Finds the faults a walk through the house would find, before anyone has to walk it.

    python tools/check_sweeps.py                      every built room
    python tools/check_sweeps.py kitchen garage       some rooms
    python tools/check_sweeps.py --sweep travel       one sweep
    python tools/check_sweeps.py --json sweeps.json   the findings as JSON too

It reads what the app loads (godot/generated/<room>/room.glb and the outline files beside it) and the
build's own report (out/rooms/<room>/report.json), and changes nothing. Five sweeps:

    surface   a part seen through from behind, open at the back, paper-thin, or with faces lying in the
              same plane as another's (they flicker)
    travel    every hinged door and lid and every drawer taken through its whole travel: what it passes through,
              and what passes through it
    attached  every piece is joined, through what it touches, to a wall, the floor or the ceiling, and every cord,
              rail and rod touches something at both ends
    outline   every part the app moves, and all that rides on it, has an outline of its own in ink.glb
    small     everything a hand can take that is smaller than a hand, and buttons with a hit area bigger than themselves

Things resting through each other are the build's own test (find_overlaps in tools/blender/build_room.py,
decision D11): this only repeats what that wrote in report.json.

Everything here is measured in the room.glb's own frame: metres, y up, as Godot loads it.
"""
import argparse
import copy
import json
import re
import struct
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
GENERATED = ROOT / 'godot' / 'generated'
BEHAVIOURS = ROOT / 'godot' / 'behaviours'
OUT = ROOT / 'out' / 'rooms'

WELD = 1e-4          # metres: corners this near are one corner
COPLANAR = 0.001     # two faces this near the same plane fight for the same pixels
MIN_FIGHT = 2e-4     # m2: less shared area than this (2 cm2) is not reported
SKIN = 0.004         # as the build's: solid things may sink this far into each other
TOUCH = 0.002        # an end this near what it joins is touching it
SEARCH = 0.05        # how far round a piece to look for what it should touch
MIN_BARE = 0.002     # m2 (20 cm2) of faces whose back can be seen before a part is called open or paper-thin
HIDES = 0.30         # a thing this near behind a face of a solid piece hides its back: there is no room to get a head in and look
LIES_ON = 0.005      # a flat sheet this near what is behind it lies on it, like a label. Further off, its edge shows it has no thickness
MIN_PIECE = 0.015    # pieces smaller than this across are not looked at on their own (rivets, leaves)
SLENDER = 12         # a piece this many times longer than thick, and no thicker than THIN, is a cord or a wire:
THIN = 0.02          # both its ends must touch something. (A broom is as slender, but stands free at one end.)
HAND = 0.10          # metres across a hand: a holdable smaller than this everywhere can be taken by accident
WITHIN = 0.08        # Holdable.within: how near a hand must be to take a thing
STEP_DEG = 3.0       # a hinge is tried every so many degrees
STEP_SLIDE = 0.02    # a drawer every so many metres
SHELL = ('wall', 'floor', 'ceiling', 'beyond', 'trim', 'sky')
CLEAR = 0.012        # the gap a door has round it in its frame, a drawer in its carcass
MOTION = ('hinge', 'slide', 'spin', 'knob', 'button', 'swings', 'cloth')   # extras the app moves a part by (godot/house.gd `_add_interactions`)
MOTION_SET = set(MOTION)
# Names that say a thing joins two others, so both its ends must touch something.
JOINS = re.compile(r'\b(cord|cable|wire|hose|pipe|rail|rod|bar|track|hanger|bracket|strap|flex|lead)\b')

# What Max found by eye on 2026-12-08, so a finding can say which card it is: (room, part of the part's name or =all of it, sweep, card).
CARDS = [
    ('front-hall', 'coat rack', 'surface', 4), ('tv-room', 'record lid', 'surface', 22), ('tv-room', '=tv', 'attached', 16),
    ('kitchen', 'microwave', 'surface', 47), ('kitchen', ' door ', 'travel', 37),
    ('garage', 'saw', 'surface', 51), ('garage', '=garage door opener', 'surface', 54),
    ('garage', '=pegboard', 'attached', 50), ('garage', 'hook', 'attached', 50), ('garage', 'tape measure', 'attached', 50),
    ('garage', '=marges car', 'attached', 56), ('living-room', 'piano', 'outline', 8),
    ('living-room', 'lamp chain', 'small', 14), ('tv-room', 'remote', 'small', 18),
]


# ---------- reading a room ----------

class Part:
    """One mesh of the room, in the room's frame: welded corners `v`, triangles `t`, and which loose
    piece of the mesh each triangle belongs to."""

    def __init__(self, name: str, v, t, extras: dict | None = None, parent: 'Part | None' = None, world=None, colour=None):
        self.name = name
        self.extras = extras or {}
        self.parent = parent
        self.world = np.eye(4) if world is None else world
        self.kind = self.extras.get('kind', 'prop')
        self.tag = self.extras.get('tag', '')
        self.v, self.t, kept = weld(np.asarray(v, float).reshape(-1, 3), np.asarray(t, int).reshape(-1, 3))
        # What colour each triangle is, as a number: two faces of one flat colour can't be seen to flicker.
        self.colour = np.asarray(colour)[kept] if colour is not None else np.full(len(self.t), hash(name) % 10 ** 9)
        self.piece = pieces(len(self.v), self.t)
        self.lo = self.v.min(0) if len(self.v) else np.zeros(3)
        self.hi = self.v.max(0) if len(self.v) else np.zeros(3)

    @property
    def prop(self) -> str:   # the thing a person would name: the prop a part belongs to
        p = self
        while p.parent is not None:
            p = p.parent
        return p.name

    def ancestors(self) -> list:
        out, p = [], self.parent
        while p is not None:
            out.append(p)
            p = p.parent
        return out

    @property
    def shell(self) -> bool:
        return self.kind in SHELL

    @property
    def moved(self) -> bool:   # the app moves it: godot/house.gd `_add_interactions` gives it a hinge, a slide, ..., or a hand can carry it (`_is_loose`)
        return self.tag == 'moves' or bool(MOTION_SET & set(self.extras)) or (self.tag == 'grabbable' and self.kind in ('prop', 'part'))


def weld(v, t):
    if not len(v):
        return v, t, np.ones(len(t), bool)
    _, first, inverse = np.unique(np.round(v / WELD).astype(np.int64), axis=0, return_index=True, return_inverse=True)
    t = inverse.reshape(-1)[t]
    kept = (t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])
    return v[first], t[kept], kept


def pieces(n: int, t) -> np.ndarray:
    """Which loose piece each triangle is in: triangles that share a corner are one piece."""
    label = np.arange(n)
    while len(t):
        low = label[t].min(1)
        new = label.copy()
        np.minimum.at(new, t.ravel(), np.repeat(low, 3))
        new = new[new]   # jump straight to the piece's lowest corner
        if (new == label).all():
            break
        label = new
    return np.unique(label[t[:, 0]], return_inverse=True)[1] if len(t) else np.zeros(0, int)


def read_glb(path: Path) -> tuple[dict, bytes]:
    data = path.read_bytes()
    size = struct.unpack_from('<I', data, 12)[0]
    return json.loads(data[20:20 + size]), data[28 + size:]


def accessor(gltf: dict, blob: bytes, index: int) -> np.ndarray:
    a = gltf['accessors'][index]
    view = gltf['bufferViews'][a['bufferView']]
    kind = {5120: 'i1', 5121: 'u1', 5122: '<i2', 5123: '<u2', 5125: '<u4', 5126: '<f4'}[a['componentType']]
    width = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
    start = view.get('byteOffset', 0) + a.get('byteOffset', 0)
    step = view.get('byteStride') or np.dtype(kind).itemsize * width
    rows = np.ndarray((a['count'],), dtype=np.dtype((np.void, step)), buffer=blob, offset=start, strides=(step,))
    return np.frombuffer(rows.tobytes(), dtype=kind).reshape(a['count'], -1)[:, :width] if step == np.dtype(kind).itemsize * width \
        else np.array([np.frombuffer(bytes(r)[:np.dtype(kind).itemsize * width], dtype=kind) for r in rows])


def node_matrix(node: dict) -> np.ndarray:
    if 'matrix' in node:
        return np.array(node['matrix'], float).reshape(4, 4).T
    m = np.eye(4)
    x, y, z, w = node.get('rotation', [0, 0, 0, 1])
    m[:3, :3] = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                          [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                          [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]) * np.array(node.get('scale', [1, 1, 1]))
    m[:3, 3] = node.get('translation', [0, 0, 0])
    return m


def colour_keys(gltf: dict, blob: bytes, prim: dict, t: np.ndarray, numbers: dict) -> np.ndarray:
    """A number for each triangle's colour. A plain material is one colour. The game's palette is a small
    picture of swatches: the swatch under the triangle's middle. A real picture: every triangle its own."""
    def number(key) -> int:
        return numbers.setdefault(key, len(numbers))
    if 'material' not in prim:
        return np.full(len(t), number('none'))
    pbr = gltf['materials'][prim['material']].get('pbrMetallicRoughness', {})
    if 'baseColorTexture' not in pbr or 'TEXCOORD_0' not in prim['attributes']:
        return np.full(len(t), number(tuple(round(c, 3) for c in pbr.get('baseColorFactor', [1, 1, 1, 1]))))
    image = gltf['textures'][pbr['baseColorTexture']['index']].get('source', 0)
    view = gltf['bufferViews'][gltf['images'][image]['bufferView']]
    head = blob[view.get('byteOffset', 0):view.get('byteOffset', 0) + 24]
    width, height = struct.unpack('>II', head[16:24]) if head[1:4] == b'PNG' else (0, 0)
    if not 0 < width <= 64:
        return np.array([number(('picture', image, len(numbers))) for _ in range(len(t))])
    uv = accessor(gltf, blob, prim['attributes']['TEXCOORD_0']).astype(float)[t].mean(1)
    texel = np.floor(uv % 1.0 * [width, height]).astype(int)
    return np.array([number(('swatch', image, int(x), int(y))) for x, y in texel])


def load_room(path: Path) -> list[Part]:
    gltf, blob = read_glb(path)
    parts: dict[int, Part] = {}
    numbers: dict = {}

    def walk(index: int, parent: Part | None, above: np.ndarray) -> None:
        node = gltf['nodes'][index]
        world = above @ node_matrix(node)
        part = parent
        if 'mesh' in node:
            vs, ts, cs, base = [], [], [], 0
            for prim in gltf['meshes'][node['mesh']]['primitives']:
                v = accessor(gltf, blob, prim['attributes']['POSITION']).astype(float)
                t = accessor(gltf, blob, prim['indices']).astype(int).reshape(-1, 3) if 'indices' in prim else np.arange(len(v)).reshape(-1, 3)
                vs.append(v @ world[:3, :3].T + world[:3, 3])
                ts.append(t + base)
                cs.append(colour_keys(gltf, blob, prim, t, numbers))
                base += len(v)
            part = Part(node.get('name', 'node %d' % index), np.concatenate(vs), np.concatenate(ts), node.get('extras'), parent, world, np.concatenate(cs))
            parts[index] = part
        for child in node.get('children', []):
            walk(child, part, world)

    for root in gltf['scenes'][gltf.get('scene', 0)]['nodes']:
        walk(root, None, np.eye(4))
    return list(parts.values())


# ---------- geometry ----------

def nearest(p, a, b, c, limit: float, by=None) -> np.ndarray:
    """How far each point (n,3) is from the nearest of some triangles (m,3 each), where that is within
    `limit`; infinity where nothing is. Boxes first, so only a point and a triangle that are near each
    other are measured exactly. With `by` (a group number for each triangle) the answer is turned round:
    how near any of the points comes to each group of triangles."""
    out = np.full(len(p) if by is None else (int(by.max()) + 1 if len(by) else 0), np.inf)
    if not len(p) or not len(a):
        return out
    tri_lo = np.minimum(np.minimum(a, b), c) - limit
    tri_hi = np.maximum(np.maximum(a, b), c) + limit
    tris = np.nonzero(((tri_hi >= p.min(0)) & (tri_lo <= p.max(0))).all(1))[0]
    if not len(tris):
        return out
    block = max(1, 2_000_000 // len(tris))
    for i in range(0, len(p), block):
        q = p[i:i + block]
        near = np.ones((len(q), len(tris)), bool)
        for k in range(3):
            near &= (q[:, None, k] >= tri_lo[None, tris, k]) & (q[:, None, k] <= tri_hi[None, tris, k])
        pi, ti = np.nonzero(near)
        if not len(pi):
            continue
        ti = tris[ti]
        x, a0, ab, ac, bc = q[pi], a[ti], b[ti] - a[ti], c[ti] - a[ti], c[ti] - b[ti]
        normal = np.cross(ab, ac)
        normal /= np.maximum(np.linalg.norm(normal, axis=1, keepdims=True), 1e-12)
        height = ((x - a0) * normal).sum(1)
        foot = x - height[:, None] * normal
        inside = np.ones(len(x), bool)   # the point's foot on the plane is inside all three edges
        for start, along in ((a0, ab), (b[ti], bc), (c[ti], -ac)):
            inside &= (np.cross(along, foot - start) * normal).sum(1) >= 0

        def to_edge(start, along):
            t = np.clip(((x - start) * along).sum(1) / np.maximum((along * along).sum(1), 1e-18), 0, 1)
            return np.linalg.norm(x - (start + t[:, None] * along), axis=1)

        edge = np.minimum(np.minimum(to_edge(a0, ab), to_edge(b[ti], bc)), to_edge(a0, ac))
        np.minimum.at(out, pi + i if by is None else by[ti], np.where(inside, np.abs(height), edge))
    return out


def segments_cross(p, q, a, b, c):
    """Which segments p->q (n,3) pass through which triangles (m,3): (segment, triangle, how far along) for each crossing.
    Boxes first, so the exact test is only run on a segment and a triangle that come near each other."""
    found = []
    if not len(p) or not len(a):
        return np.zeros((0, 3))
    seg_lo, seg_hi = np.minimum(p, q), np.maximum(p, q)
    tri_lo, tri_hi = np.minimum(np.minimum(a, b), c), np.maximum(np.maximum(a, b), c)
    live = ((tri_hi >= seg_lo.min(0)) & (tri_lo <= seg_hi.max(0))).all(1)   # triangles anywhere near the whole bundle
    tris = np.nonzero(live)[0]
    if not len(tris):
        return np.zeros((0, 3))
    block = max(1, 2_000_000 // len(tris))
    for i in range(0, len(p), block):
        near = np.ones((len(p[i:i + block]), len(tris)), bool)
        for k in range(3):
            near &= seg_lo[i:i + block, None, k] <= tri_hi[None, tris, k]
            near &= seg_hi[i:i + block, None, k] >= tri_lo[None, tris, k]
        si, ti = np.nonzero(near)
        if not len(si):
            continue
        si, ti = si + i, tris[ti]
        o, d = p[si], q[si] - p[si]
        e1, e2 = b[ti] - a[ti], c[ti] - a[ti]
        h = np.cross(d, e2)
        det = (e1 * h).sum(-1)
        ok = np.abs(det) > 1e-12
        inv = 1.0 / np.where(ok, det, 1.0)
        s = o - a[ti]
        u = (s * h).sum(-1) * inv
        g = np.cross(s, e1)
        v = (d * g).sum(-1) * inv
        t = (e2 * g).sum(-1) * inv
        hit = ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (t >= 0) & (t <= 1)
        found.append(np.stack([si[hit], ti[hit], t[hit]], 1))
    return np.concatenate(found) if found else np.zeros((0, 3))


def clip_area(tri_a, tri_b) -> float:
    """The area two triangles share, both given flat (3,2): one clipped by the other's three edges."""
    def turn(t):
        (ux, uy), (wx, wy) = t[1] - t[0], t[2] - t[0]
        return t if ux * wy - uy * wx > 0 else t[::-1]
    poly = [tuple(x) for x in turn(tri_a)]
    clip = turn(tri_b)
    for k in range(3):
        if not poly:
            return 0.0
        e0, e1 = clip[k], clip[(k + 1) % 3]
        side = lambda x: (e1[0] - e0[0]) * (x[1] - e0[1]) - (e1[1] - e0[1]) * (x[0] - e0[0])   # noqa: E731
        out = []
        for j, cur in enumerate(poly):
            prev = poly[j - 1]
            sc, sp = side(cur), side(prev)
            if (sc >= 0) != (sp >= 0):
                f = sp / (sp - sc)
                out.append((prev[0] + f * (cur[0] - prev[0]), prev[1] + f * (cur[1] - prev[1])))
            if sc >= 0:
                out.append(cur)
        poly = out
    return 0.5 * abs(sum(poly[j - 1][0] * poly[j][1] - poly[j][0] * poly[j - 1][1] for j in range(len(poly))))


class Room:
    """Every triangle of a room in one table, so a sweep can ask "what is near this box" quickly."""

    def __init__(self, parts: list[Part]):
        self.parts = parts
        self.a = np.concatenate([p.v[p.t[:, 0]] for p in parts]) if parts else np.zeros((0, 3))
        self.b = np.concatenate([p.v[p.t[:, 1]] for p in parts]) if parts else np.zeros((0, 3))
        self.c = np.concatenate([p.v[p.t[:, 2]] for p in parts]) if parts else np.zeros((0, 3))
        self.owner = np.concatenate([np.full(len(p.t), i) for i, p in enumerate(parts)]) if parts else np.zeros(0, int)
        self.piece = np.concatenate([p.piece for p in parts]) if parts else np.zeros(0, int)
        self.key = self.owner * 100000 + self.piece   # one number for each loose piece of each part
        self.colour = np.concatenate([p.colour for p in parts]) if parts else np.zeros(0, int)
        self.lo = np.minimum(np.minimum(self.a, self.b), self.c)
        self.hi = np.maximum(np.maximum(self.a, self.b), self.c)

    def families(self) -> tuple[np.ndarray, np.ndarray]:
        """For each part: which thing it is a part of (the thing a hand carries if it is in one, else
        its whole prop), and whether that thing can be carried."""
        if not hasattr(self, '_families'):
            index = {id(p): i for i, p in enumerate(self.parts)}
            family, carried = np.zeros(len(self.parts), int), np.zeros(len(self.parts), bool)
            for i, p in enumerate(self.parts):
                chain = [p] + p.ancestors()
                loose = [x for x in chain if x.tag == 'grabbable' and x.kind in ('prop', 'part')]
                family[i], carried[i] = index[id(loose[-1] if loose else chain[-1])], bool(loose)
            self._families = family, carried
        return self._families

    def near(self, lo, hi, margin: float) -> np.ndarray:
        """The triangles whose boxes come within `margin` of a box."""
        return np.nonzero(((self.lo <= hi + margin) & (self.hi >= lo - margin)).all(1))[0]


def finding(room: str, part: Part | None, sweep: str, what: str, score: float, prop: str = '', name: str = '', **numbers) -> dict:
    prop = prop or (part.prop if part else '')
    name = name or (part.name if part else '')
    card = next((c for r, word, s, c in CARDS if r == room and s == sweep and (word[1:] == name.lower() if word[0] == '=' else word in name.lower())), None)
    return {'room': room, 'prop': prop, 'part': name, 'sweep': sweep, 'what': what,
            'numbers': {k: (round(v, 4) if isinstance(v, float) else v) for k, v in numbers.items()}, 'card': card, 'score': round(float(score), 4)}


def mm(x: float) -> str:
    return '%.0f mm' % (x * 1000) if x >= 0.001 else '%.1f mm' % (x * 1000)


# ---------- sweep 1: see-through, open, paper-thin, same plane ----------

def open_edges(part: Part, tris: np.ndarray) -> np.ndarray:
    """The edges of these triangles that only one triangle uses: the rim of a hole. (k,2) corner numbers."""
    t = part.t[tris]
    e = np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), axis=1)
    e, count = np.unique(e, axis=0, return_counts=True)
    return e[count == 1]


def backs_seen(R: Room, tris: np.ndarray, near: float = HIDES) -> np.ndarray:
    """Whether the back of each of these triangles can be seen: nothing stands behind it. A line is drawn
    back from the middle of the face, as far as `near`, and then on as far as the far side of its own
    prop. A closed box's faces all have the box's other side behind them. An open channel's back face
    has the room behind it; so has a sheet. Right at the face (within 3 mm) only a face looking the same
    way counts as behind it: a wall the face lies on, back to back, is in front of its back, not behind it.
    A thing a hand can carry is turned over and looked at from all sides, so only the thing itself can
    hide its backs: not the shelf it stands on or the board it hangs on."""
    if not len(tris):
        return np.zeros(0, bool)
    a, b, c = R.a[tris], R.b[tris], R.c[tris]
    n = np.cross(b - a, c - a)
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    mid = (a + b + c) / 3
    seen = np.ones(len(tris), bool)
    family, carried = R.families()
    hits = segments_cross(mid + n * 0.002, mid - n * near, R.a, R.b, R.c)
    if len(hits):
        si, ti = hits[:, 0].astype(int), hits[:, 1].astype(int)
        behind = hits[:, 2] * (near + 0.002) - 0.002   # metres behind the face
        their = np.cross(R.b[ti] - R.a[ti], R.c[ti] - R.a[ti])
        mine, theirs = R.owner[tris[si]], R.owner[ti]
        counts = (ti != tris[si]) & ((behind > 0.003) | ((their * n[si]).sum(1) > 0)) & (~carried[mine] | (family[mine] == family[theirs]))
        seen[si[counts]] = False
    for owner in np.unique(R.owner[tris[seen]]):   # and further off, its own prop's far side
        own = np.nonzero(family == family[owner])[0]
        mine = np.nonzero(np.isin(R.owner, own))[0]
        ask = np.nonzero(seen & (R.owner[tris] == owner))[0]
        far = float(np.linalg.norm(np.max([R.parts[o].hi for o in own], 0) - np.min([R.parts[o].lo for o in own], 0)))
        if far <= near:
            continue
        hits = segments_cross(mid[ask] - n[ask] * near, mid[ask] - n[ask] * far, R.a[mine], R.b[mine], R.c[mine])
        seen[ask[np.unique(hits[:, 0].astype(int))]] = False
    return seen


def bare_backs(R: Room, i: int) -> tuple[float, float, float]:
    """For one part: the area (m2) of its faces whose backs can be seen, in pieces with some thickness and
    in flat sheets, and the length of open edge round those pieces."""
    part = R.parts[i]
    offset = int(sum(len(p.t) for p in R.parts[:i]))
    bare = flat = open_len = 0.0
    for k in range(part.piece.max() + 1):
        tris = np.nonzero(part.piece == k)[0]
        pts = part.v[np.unique(part.t[tris])]
        if np.linalg.norm(np.ptp(pts, axis=0)) < MIN_PIECE:
            continue
        edges = open_edges(part, tris)
        if not len(edges):
            continue   # shut all round: nobody can get behind its faces
        area = 0.5 * np.linalg.norm(np.cross(part.v[part.t[tris, 1]] - part.v[part.t[tris, 0]], part.v[part.t[tris, 2]] - part.v[part.t[tris, 0]]), axis=1)
        pick = np.argsort(-area)[:400]   # the biggest faces stand for the rest
        thick = np.linalg.svd(pts - pts.mean(0), compute_uv=False)[-1] / np.sqrt(len(pts)) if len(pts) > 2 else 0.0
        seen = backs_seen(R, offset + tris[pick], LIES_ON if thick < WELD * 2 else HIDES)
        shown = area.sum() * area[pick][seen].sum() / max(area[pick].sum(), 1e-12)
        if thick < WELD * 2:
            flat += shown
        else:
            bare += shown
        if shown > 0:
            open_len += np.linalg.norm(part.v[edges[:, 0]] - part.v[edges[:, 1]], axis=1).sum()
    return bare, flat, open_len


def fronts_covered(R: Room, tris: np.ndarray) -> np.ndarray:
    """Whether something stands right in front of each of these triangles (within 5 cm), so it is not
    seen: the back of a skirting board, with the wall it is on in the same plane looking the other way.
    A face in that plane looking the same way does not cover it: that is the one it would flicker with."""
    if not len(tris):
        return np.zeros(0, bool)
    a, b, c = R.a[tris], R.b[tris], R.c[tris]
    n = np.cross(b - a, c - a)
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    mid = (a + b + c) / 3
    covered = np.zeros(len(tris), bool)
    hits = segments_cross(mid - n * 0.003, mid + n * 0.05, R.a, R.b, R.c)
    if len(hits):
        si, ti = hits[:, 0].astype(int), hits[:, 1].astype(int)
        ahead = hits[:, 2] * 0.053 - 0.003
        their = np.cross(R.b[ti] - R.a[ti], R.c[ti] - R.a[ti])
        covered[si[(ti != tris[si]) & ((ahead > 0.003) | ((their * n[si]).sum(1) < 0))]] = True
    return covered


def sweep_surface(room: str, R: Room) -> list[dict]:
    out = []

    def look(R: Room, i: int, when: str, already: tuple = (0.0, 0.0)) -> tuple:
        part = R.parts[i]
        if part.shell or 'cloth' in part.extras or not len(part.t):
            return 0.0, 0.0   # walls are one-sided on purpose (you never stand behind one); cloth is a sheet on purpose
        culled = bool(part.extras.get('closed', False))   # house.gd draws a "closed" prop's fronts only
        bare, flat, open_len = bare_backs(R, i)
        if flat >= MIN_BARE and flat > already[1] * 1.5:
            out.append(finding(room, part, 'surface', 'paper-thin%s: %.0f cm2 of flat sheet with no thickness, seen from both sides' % (when, flat * 1e4), flat * 10 + 0.5, area_m2=flat))
        if bare >= MIN_BARE and bare > already[0] * 1.5:
            what = 'see-through from behind%s: drawn one-sided, and %.0f cm2 of it can be seen from behind (%s of open edge)' if culled                 else 'open at the back%s: the inside of %.0f cm2 of its faces can be seen (%s of open edge)'
            out.append(finding(room, part, 'surface', what % (when, bare * 1e4, mm(open_len)), bare * 10 * (2 if culled else 1) + 0.5, area_m2=bare, open_edge_m=open_len, one_sided=culled))
        return bare, flat

    at_rest = {i: look(R, i, '') for i in range(len(R.parts))}
    # And again with each door, lid and drawer wide open: a door that is a hollow shell shows it then.
    for m in movers(R.parts):
        group = carried_with(m['part'], R.parts)
        moved = []
        for p in R.parts:
            if any(p is g for g in group) and len(p.v):
                p = copy.copy(p)
                p.v = m['place'](p.v, m['steps'][-1])
                p.lo, p.hi = p.v.min(0), p.v.max(0)
            moved.append(p)
        opened = Room(moved)
        for i, p in enumerate(R.parts):
            if any(p is g for g in group):
                look(opened, i, ' when open', at_rest[i])
    return out + same_plane(room, R)


def same_plane(room: str, R: Room) -> list[dict]:
    """Faces of two pieces lying in the same plane, over each other: the headset can't tell which is in
    front, so they flicker. Two faces of the same flat colour are left alone: nobody can see those
    flicker. Faces that look opposite ways are left alone too (two boxes side by side: both are hidden),
    unless the back of one can be seen: a sheet, or the back of an open channel lying on the wall."""
    cross = np.cross(R.b - R.a, R.c - R.a)
    area = 0.5 * np.linalg.norm(cross, axis=1)
    keep = np.nonzero(area > 1e-6)[0]
    n = cross[keep] / (2 * area[keep, None])
    flip = np.where(n[np.arange(len(n)), np.abs(n).argmax(1)] < 0, -1.0, 1.0)   # one way round for both ways a face can point
    n *= flip[:, None]
    d = (n * R.a[keep]).sum(1)
    owner_piece = R.owner * 100000 + R.piece
    two_sided = np.array([not p.shell and not p.extras.get('closed', False) for p in R.parts], bool)[R.owner]
    found: dict[tuple, bool] = {}
    for shift in (0.0, 0.5):   # two grids, so two normals either side of a grid line still meet in one
        key = np.round(n / 0.02 + shift).astype(np.int64)
        key = (key[:, 0] * 1000 + key[:, 1]) * 1000 + key[:, 2]
        order = np.lexsort((d, key))
        key, ds, idx, way = key[order], d[order], keep[order], flip[order]
        for step in range(1, len(idx)):   # each face against the one `step` places on, while any such pair is in one plane
            together = (key[step:] == key[:-step]) & (ds[step:] - ds[:-step] <= COPLANAR)
            if not together.any():
                break
            at = np.nonzero(together)[0]
            i, j = idx[at], idx[at + step]
            same_way = way[at] == way[at + step]
            # their boxes must overlap by more than a hair, or they only share an edge
            over = np.minimum(R.hi[i], R.hi[j]) - np.maximum(R.lo[i], R.lo[j])
            good = ((owner_piece[i] != owner_piece[j]) & (R.colour[i] != R.colour[j]) & (same_way | two_sided[i] | two_sided[j])
                    & (np.sort(over, axis=1)[:, 1:] > 0.0005).all(1) & (over > -COPLANAR).all(1))
            for x, y, same in zip(i[good], j[good], same_way[good]):
                found[(int(x), int(y))] = bool(same)
    # Faces looking opposite ways only fight if the back of one of them can be seen.
    opposite = np.unique([t for pair, same in found.items() if not same for t in pair if two_sided[t]]).astype(int)
    back_seen = dict(zip(opposite.tolist(), backs_seen(R, opposite).tolist()))
    # Faces looking the same way only fight where both can be seen: not two backs against one wall.
    same_way = np.unique([t for pair, same in found.items() if same for t in pair]).astype(int)
    hidden = dict(zip(same_way.tolist(), fronts_covered(R, same_way).tolist()))
    pairs: dict[tuple, float] = {}
    for (x, y), same in found.items():
        if not same and not (back_seen.get(x) or back_seen.get(y)):
            continue
        if same and (hidden[x] or hidden[y]):
            continue
        normal = cross[x] / (2 * area[x])
        if abs(normal @ cross[y]) / (2 * area[y]) < 0.9999:
            continue
        u = np.cross(normal, [1.0, 0, 0] if abs(normal[0]) < 0.9 else [0, 1.0, 0])
        u /= np.linalg.norm(u)
        w = np.cross(normal, u)
        flat = lambda tri: np.stack([tri @ u, tri @ w], 1)   # noqa: E731
        shared = clip_area(flat(np.stack([R.a[x], R.b[x], R.c[x]])), flat(np.stack([R.a[y], R.b[y], R.c[y]])))
        if shared > 1e-6:
            pair = tuple(sorted((int(R.owner[x]), int(R.owner[y])))) + (same,)
            pairs[pair] = pairs.get(pair, 0.0) + shared
    out = []
    for (x, y, way), shared in pairs.items():
        if shared < MIN_FIGHT:
            continue
        one, two = R.parts[x], R.parts[y]
        if one.shell and two.shell and one.kind == two.kind == 'beyond':
            continue   # the painted view outside is never seen from near enough to flicker
        if one.shell and not two.shell:
            one, two = two, one
        other = 'another piece of itself' if x == y else two.name
        out.append(finding(room, one, 'surface', 'same plane as %s over %.0f cm2 (%s): flickers' % (other, shared * 1e4, 'facing the same way' if way else 'back to back, and the back shows'),
                           shared * 10 + 1, other=other, shared_m2=shared, same_way=way))
    return out


# ---------- sweep 2: doors, lids and drawers through their travel ----------

def to_godot(x, y, z) -> np.ndarray:   # the build writes extras in Blender's axes, z up (godot/house.gd `_add_interactions`)
    return np.array([x, z, -y], float)


def rotation(axis, radians: float) -> np.ndarray:
    x, y, z = axis
    c, s = np.cos(radians), np.sin(radians)
    k = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
    return np.eye(3) + s * k + (1 - c) * (k @ k)


def surface_points(v, t, spacing: float = 0.02) -> np.ndarray:
    """Points over a mesh's faces: its corners first, then more inside each face, `spacing` apart."""
    corners = v[np.unique(t)]
    pts = []
    a, b, c = v[t[:, 0]], v[t[:, 1]], v[t[:, 2]]
    steps = np.ceil(np.sqrt(np.maximum(((b - a) ** 2).sum(1), ((c - a) ** 2).sum(1))) / spacing).astype(int)
    for n in np.unique(steps):
        if n < 2:
            continue
        which = steps == n
        i, j = np.meshgrid(np.arange(n + 1), np.arange(n + 1), indexing='ij')
        inside = (i + j <= n) & ~((i == 0) & (j == 0)) & ~((i == n) & (j == 0)) & ~((i == 0) & (j == n))   # not the corners again
        i, j = i[inside][None, :, None] / n, j[inside][None, :, None] / n
        pts.append((a[which, None] + (b[which] - a[which])[:, None] * i + (c[which] - a[which])[:, None] * j).reshape(-1, 3))
    if not pts:
        return corners
    inner = np.unique(np.round(np.concatenate(pts) / 0.001).astype(np.int64), axis=0) * 0.001
    return np.concatenate([corners, inner])


def thinned(pts, corners: int, most: int) -> np.ndarray:
    """Which of some points to keep when there are too many: the first `corners` of them always."""
    if len(pts) <= most:
        return np.arange(len(pts))
    rest = np.random.default_rng(0).choice(np.arange(corners, len(pts)), max(most - corners, 0), replace=False)
    return np.concatenate([np.arange(corners), np.sort(rest)])


def movers(parts: list[Part]) -> list[dict]:
    """Every part with a hinge or a slide: how to place it at each step of its travel."""
    out = []
    for part in parts:
        e = part.extras
        rot, shift = part.world[:3, :3], part.world[:3, 3]
        if 'hinge' in e:
            h = e['hinge']
            pivot = rot @ to_godot(*h[:3]) + shift
            axis = rot @ to_godot(*h[3:6]) + shift - pivot
            axis /= np.linalg.norm(axis)
            low, high = e.get('swing', [0, 90])
            steps = np.linspace(low, high, max(2, int(np.ceil(abs(high - low) / STEP_DEG)) + 1))
            out.append({'part': part, 'unit': 'deg', 'steps': steps, 'pivot': pivot, 'axis': axis,
                        'place': lambda pts, at, pivot=pivot, axis=axis: (pts - pivot) @ rotation(axis, np.radians(at)).T + pivot})
        elif 'slide' in e:
            s = e['slide']
            axis = rot @ to_godot(*s[:3])
            axis /= np.linalg.norm(axis)
            steps = np.linspace(0, s[3], max(2, int(np.ceil(s[3] / STEP_SLIDE)) + 1))
            out.append({'part': part, 'unit': 'm', 'steps': steps, 'axis': axis, 'pivot': None,
                        'place': lambda pts, at, axis=axis: pts + axis * at})
    return out


def carried_with(part: Part, parts: list[Part]) -> list[Part]:
    """What goes along with a moving part: itself, what hangs under it, and loose things lying in it (a drawer's)."""
    out = [p for p in parts if p is part or part in p.ancestors()]
    if 'slide' in part.extras:
        out += [p for p in parts if p.tag == 'grabbable' and p not in out and (part.lo <= (p.lo + p.hi) / 2).all() and ((p.lo + p.hi) / 2 <= part.hi).all()]
    return out


def passes(moving, a, b, c, lo=None, hi=None) -> np.ndarray:
    """Points taken from place to place (`moving`: steps, points, 3) against triangles that stay still.
    A point that crosses a face between two steps and goes on more than SKIN behind it has passed
    through: a row (point, triangle, the step it arrived at, how far behind) for each. `lo` and `hi`
    are the box of the thing the triangles belong to: behind the face only counts while the point is
    still over that thing, and more than SKIN in from its edges: not once it has slid off past an edge,
    and not while it slides along a side (the shelf under a book that is pulled out)."""
    rows = []
    if not len(a) or not moving.shape[1]:
        return np.zeros((0, 4))
    normal = np.cross(b - a, c - a)
    normal /= np.maximum(np.linalg.norm(normal, axis=1, keepdims=True), 1e-12)
    for s in range(len(moving) - 1):
        crossings = segments_cross(moving[s], moving[s + 1], a, b, c)
        if not len(crossings):
            continue
        si, ti = crossings[:, 0].astype(int), crossings[:, 1].astype(int)
        # how far behind that face the point gets, in this step and the two after
        later = moving[s + 1:s + 4, si]
        # Which side it started on. A point lying on the face or within SKIN of it (a door shut against
        # its cupboard, a book against the back of its shelf) is resting on it, and says nothing: which
        # way is "through" can't be told from a face that may be the inside of a shell. The points on the
        # door's other face, a door's thickness away, tell if it swings into the cupboard.
        before = ((moving[s, si] - a[ti]) * normal[ti]).sum(1)
        side = np.where(np.abs(before) <= SKIN, 0.0, np.sign(before))
        height = ((later - a[ti]) * normal[ti]).sum(2)
        depth = -height * side
        if lo is not None:
            low, high = np.broadcast_to(lo, a.shape)[ti], np.broadcast_to(hi, a.shape)[ti]
            foot = later - height[:, :, None] * normal[ti]
            inset = SKIN - (SKIN + 0.001) * np.abs(normal[ti])   # in from the edges across the face; a hair's slack along the way it looks
            depth = np.where(((foot >= low + inset) & (foot <= high - inset)).all(2), depth, -np.inf)
            # Starting behind a face, inside the thing (a fridge door's lining sunk in its cabinet), and
            # coming out is not passing through it: that the two overlap shut is the build's test, not this one.
            sunk = (side < 0) & ((moving[s, si] > low + SKIN) & (moving[s, si] < high - SKIN)).all(1)
            side = np.where(sunk, 0.0, side)
        depth = np.where(side != 0, depth.max(0), -np.inf)
        deep = depth > SKIN
        rows.append(np.stack([si[deep], ti[deep], np.full(deep.sum(), s + 1), depth[deep]], 1))
    return np.concatenate(rows) if rows else np.zeros((0, 4))


def sweep_travel(room: str, R: Room, others_open: bool = True) -> list[dict]:
    """Each door, lid and drawer is taken through its travel in small steps, and tried both ways round:
    points all over it against the faces of what stands near (a wall, a counter), and points all over
    what stands near against its own faces (a knob, a jar: things smaller than the gaps between its
    points). The second is done from the door's side: the door stays, the room turns back round it."""
    parts = R.parts
    all_movers = movers(parts)
    spread: dict[int, np.ndarray] = {}   # each part's points, made once

    def points_of(p: Part) -> np.ndarray:
        if id(p) not in spread:
            spread[id(p)] = surface_points(p.v, p.t)
        return spread[id(p)]

    out = []
    both_open = set()
    for m in all_movers:
        part = m['part']
        group = [p for p in carried_with(part, parts) if len(p.t)]
        ids = {id(p) for p in group}
        pts, owner = [], []
        for k, p in enumerate(group):
            mine = points_of(p)
            mine = mine[thinned(mine, len(np.unique(p.t)), max(2500 // len(group), len(np.unique(p.t))))]   # enough to find a wall without taking all day
            pts.append(mine)
            owner.append(np.full(len(mine), k))
        pts, owner = np.concatenate(pts), np.concatenate(owner)
        placed = np.stack([m['place'](pts, at) for at in m['steps']])   # (steps, points, 3)
        swept_lo, swept_hi = placed.min((0, 1)), placed.max((0, 1))
        its = [np.concatenate([p.v[p.t[:, k]] for p in group]) for k in range(3)]   # its own faces, shut
        its_owner = np.concatenate([np.full(len(p.t), k) for k, p in enumerate(group)])
        shut = [m['place'](p.v, m['steps'][0]) for p in group]
        its_lo = np.concatenate([np.tile(v.min(0), (len(p.t), 1)) for p, v in zip(group, shut)])
        its_hi = np.concatenate([np.tile(v.max(0), (len(p.t), 1)) for p, v in zip(group, shut)])
        near = R.near(swept_lo, swept_hi, 0.0)
        # Not against painted views (nothing there to hit), rugs, or cloth and hanging things, which give way.
        stay = np.array([id(parts[o]) not in ids and parts[o].extras.get('solid', True) and parts[o].kind not in ('sky', 'beyond')
                         and not ({'cloth', 'swings'} & set(parts[o].extras)) for o in R.owner[near]], bool) if len(near) else np.zeros(0, bool)
        near = near[stay]
        # Its own carcass and its own doorway: a door's hinge edge always turns a little way into what it
        # hangs on (real ones have a rounded edge or a gap there). Points nearer the hinge line than the
        # door is thick, plus a finger's width, are not counted against those.
        own = {id(p) for p in part.ancestors()} | {id(p) for p in parts if p is not part and part.name.startswith(p.name + ' ')}   # "wall left door 1" hangs on "wall left"
        thick = np.sort(np.ptp(part.v @ part.world[:3, :3], axis=0))[0] if len(part.v) else 0.0

        def from_hinge(x) -> np.ndarray:
            if m['pivot'] is None:
                return np.full(len(x), np.inf)
            rel = x - m['pivot']
            return np.linalg.norm(rel - np.outer(rel @ m['axis'], m['axis']), axis=1)

        hits: dict[tuple, dict] = {}

        def note(o: int, label: str, point, step: int, depth: float, with_part: str, at_hinge: bool) -> None:
            if at_hinge and (id(parts[o]) in own or parts[o].shell):
                return
            hit = hits.setdefault((o, label), {'depth': 0.0, 'at': float(m['steps'][step]), 'points': set(), 'with': with_part})
            if depth > hit['depth']:
                hit['depth'], hit['with'] = float(depth), with_part
            hit['points'].add(point)

        def test(o: int, v, label: str) -> None:
            """Against one thing that stays: part `o`, with its corners at `v`."""
            p = parts[o]
            hinge_near = from_hinge(pts) < thick + 0.015
            box = (None, None) if p.shell else (v.min(0), v.max(0))   # a wall is a face with nothing behind it to be over
            for si, ti, step, depth in passes(placed, v[p.t[:, 0]], v[p.t[:, 1]], v[p.t[:, 2]], *box):   # its points through that thing's faces
                note(o, label, int(si), int(step), depth, group[owner[int(si)]].name, hinge_near[int(si)])
            if p.shell:
                return   # a wall's or a floor's corners are nowhere near: the door's points find a wall
            theirs = surface_points(v, p.t) if label else points_of(p)
            inside = ((theirs >= swept_lo - 0.001) & (theirs <= swept_hi + 0.001)).all(1)
            keep = np.nonzero(inside)[0]
            keep = keep[thinned(keep, int((keep < len(np.unique(p.t))).sum()), 4000)]
            theirs = theirs[keep]
            if not len(theirs):
                return
            hinge_near = from_hinge(theirs) < thick + 0.015
            back = np.stack([m['place'](theirs, m['steps'][0] - at) for at in m['steps']])   # as seen from the door, standing where it starts
            start = [m['place'](x, m['steps'][0]) for x in its]
            for si, ti, step, depth in passes(back, *start, its_lo, its_hi):   # that thing's points through its faces
                note(o, label, -1 - int(si), int(step), depth, group[its_owner[int(ti)]].name, hinge_near[int(si)])

        for o in np.unique(R.owner[near]):
            test(int(o), parts[o].v, '')
        if others_open:   # and against every other door and drawer near it standing wide open (cupboard doors side by side)
            for other in all_movers:
                if other is m or id(other['part']) in ids or part in other['part'].ancestors():
                    continue
                theirs = [p for p in carried_with(other['part'], parts) if len(p.t) and not ({'cloth', 'swings'} & set(p.extras))]
                open_at = [other['place'](p.v, other['steps'][-1]) for p in theirs]
                if not theirs or (swept_hi < np.min([v.min(0) for v in open_at], 0)).any() or (swept_lo > np.max([v.max(0) for v in open_at], 0)).any():
                    continue   # wide open, it is nowhere near where this one goes
                for p, v in zip(theirs, open_at):
                    test(parts.index(p), v, ' wide open')
        for (o, label), hit in sorted(hits.items(), key=lambda kv: -kv[1]['depth']):
            if len(hit['points']) < 2:
                continue   # one stray point is a corner grazing an edge
            if label and (parts[o].name, part.name) in both_open:
                continue   # two doors that meet when both are open: said once
            if label:
                both_open.add((part.name, parts[o].name))
            through = parts[o]
            at = ('%.0f deg' % hit['at']) if m['unit'] == 'deg' else mm(hit['at'])
            out.append(finding(room, part, 'travel', 'passes through %s%s from %s of its travel, by %s%s' % (
                through.name, label, at, mm(hit['depth']), '' if hit['with'] == part.name else ' (its %s does)' % hit['with']),
                hit['depth'] * 10 + 2, through=through.name + label, through_prop=through.prop, at=hit['at'], unit=m['unit'],
                depth_m=hit['depth'], points=len(hit['points']), with_part=hit['with']))
    return out


# ---------- sweep 3: both ends attached ----------

def piece_gaps(part: Part, tris, R: Room, near) -> tuple[np.ndarray, np.ndarray]:
    """How far one loose piece (the triangles `tris` of `part`) is from each other piece that has
    triangles among `near`: (their keys, the gaps). Corners of each against the faces of the other, and 0
    where an edge of one passes through a face of the other (a peg pushed into its board)."""
    keys, group = np.unique(R.key[near], return_inverse=True)
    if not len(keys):
        return keys, np.zeros(0)
    a, b, c = R.a[near], R.b[near], R.c[near]
    t = part.t[tris]
    mine = (part.v[t[:, 0]], part.v[t[:, 1]], part.v[t[:, 2]])
    gap = nearest(part.v[np.unique(t)], a, b, c, SEARCH, by=group)
    np.minimum.at(gap, np.tile(group, 3), nearest(np.concatenate([a, b, c]), *mine, SEARCH))
    for i, j in ((0, 1), (1, 2), (2, 0)):
        gap[group[segments_cross(mine[i], mine[j], a, b, c)[:, 1].astype(int)]] = 0.0
    for p, q in ((a, b), (b, c), (c, a)):
        gap[group[segments_cross(p, q, *mine)[:, 0].astype(int)]] = 0.0
    return keys, gap


def sweep_attached(room: str, R: Room) -> list[dict]:
    """Nothing floats, and what joins two things touches both. Two loose pieces touch if a corner of
    either is within TOUCH of the other's face, or an edge of one passes through a face of the other.
    Starting from the walls, floor and ceiling, everything that touches them is fixed, and everything
    that touches that, and so on. What is never reached floats, alone or as a group that only holds on
    to itself (a bulb and its socket under their ceiling rose, a hook and the tape hanging on it)."""
    parts = R.parts
    out = []
    first = {}   # each piece's triangles
    for key in np.unique(R.key):
        first[int(key)] = np.nonzero(R.key == key)[0]
    offset = np.concatenate([[0], np.cumsum([len(p.t) for p in parts])])
    sized = {}   # pieces big enough to be looked at on their own
    for i, part in enumerate(parts):
        for k in range(part.piece.max() + 1 if len(part.t) else 0):
            pts = part.v[np.unique(part.t[part.piece == k])]
            if np.linalg.norm(np.ptp(pts, axis=0)) >= MIN_PIECE:
                sized[i * 100000 + k] = (pts.min(0), pts.max(0))
    touch: dict[int, set] = {key: set() for key in first}
    for key, (lo, hi) in sized.items():
        i, k = divmod(key, 100000)
        if parts[i].shell:
            continue   # what touches a wall finds the wall itself
        near = R.near(lo, hi, TOUCH)
        near = near[R.key[near] != key]
        keys, gap = piece_gaps(parts[i], first[key] - offset[i], R, near)
        for other in keys[gap <= TOUCH]:
            touch[key].add(int(other))
            touch[int(other)].add(key)

    fixed = {key for key in first if parts[key // 100000].shell}
    def spread(todo: list) -> None:
        while todo:
            for other in touch[todo.pop()]:
                if other not in fixed:
                    fixed.add(other)
                    todo.append(other)
    spread(list(fixed))

    def islands() -> list[list[int]]:
        seen, found = set(), []
        for key in sized:
            if key in fixed or key in seen:
                continue
            group, todo = [], [key]
            seen.add(key)
            while todo:
                at = todo.pop()
                group.append(at)
                for other in touch[at]:
                    if other not in seen and other not in fixed:
                        seen.add(other)
                        todo.append(other)
            found.append(sorted(g for g in group if g in sized))
        return found

    def gap_to_fixed(group: list[int]) -> tuple[float, int, str]:
        """How far a floating group is from the nearest fixed thing: the gap, which of its pieces is nearest, and to what."""
        best = (SEARCH, group[0], '')
        for key in group:
            i = key // 100000
            near = R.near(*sized[key], SEARCH)
            near = near[np.isin(R.key[near], list(fixed))] if len(near) else near
            keys, gap = piece_gaps(parts[i], first[key] - offset[i], R, near)
            if len(gap) and gap.min() < best[0]:
                best = (float(gap.min()), key, parts[int(keys[gap.argmin()]) // 100000].name)
        return best

    # A door hangs in its frame with a gap round it, and a drawer runs in its carcass: a group with the
    # main piece of a hinged or sliding part in it is fixed if it comes within CLEAR. Not a button
    # hovering off its panel, and not a trim piece hovering off the door it belongs to.
    slabs = set()
    for i, part in enumerate(parts):
        mine = [key for key in sized if key // 100000 == i]
        if mine and ('hinge' in part.extras or 'slide' in part.extras):
            slabs.add(max(mine, key=lambda key: np.linalg.norm(sized[key][1] - sized[key][0])))
    floating = []
    while True:
        floating = [(group, gap_to_fixed(group)) for group in islands()]
        freed = [group for group, (gap, _, _) in floating if gap <= CLEAR and slabs & set(group)]
        if not freed:
            break
        for group in freed:
            fixed.update(group)
            spread(list(group))

    alone: dict[int, list] = {}   # part -> the gaps of its pieces that float by themselves
    for group, (gap, nearest_key, to) in floating:
        members = sorted({key // 100000 for key in group})
        if all({'cloth', 'swings'} & set(parts[i].extras) for i in members):
            continue   # hanging cloth and swinging things are placed by the app, not the build
        if len(members) == 1:
            alone.setdefault(members[0], []).append((gap, to, len(group)))
            continue
        part = parts[nearest_key // 100000]
        others = [parts[i].name for i in members if parts[i] is not part]
        where = ('%s, the nearest fixed thing, is %s away' % (to, mm(gap))) if gap < SEARCH else 'nothing fixed within %s' % mm(SEARCH)
        found = finding(room, part, 'attached', 'floats, together with %s: they hold on to each other and to nothing fixed (%s)' % (', '.join(others[:6]) + (' and %d more' % (len(others) - 6) if len(others) > 6 else ''), where),
                        min(gap, SEARCH) * 10 + 1, gap_m=min(gap, SEARCH), nearest_fixed=to, together_with=others)
        if found['card'] is None:   # the card may name another of the group (the tape on the hook)
            found['card'] = next((c for c in (finding(room, parts[i], 'attached', '', 0)['card'] for i in members) if c), None)
        out.append(found)
    for i, gaps in alone.items():
        part, count = parts[i], int(parts[i].piece.max()) + 1
        worst, to, _ = max(gaps)
        pieces_floating = sum(n for _, _, n in gaps)
        what = 'floats: touches nothing fixed' if count == 1 else '%d of its %d pieces float: they touch nothing fixed' % (pieces_floating, count)
        where = ('%s, the nearest fixed thing, is %s away' % (to, mm(worst))) if worst < SEARCH else 'nothing fixed within %s' % mm(SEARCH)
        out.append(finding(room, part, 'attached', '%s (%s)' % (what, where), min(worst, SEARCH) * 10 + 1, gap_m=min(worst, SEARCH), nearest_fixed=to, pieces=pieces_floating, of=count))

    # Both ends, for what joins two things: by its name, or by being long and thin like a cord.
    for key, (lo, hi) in sized.items():
        i, k = divmod(key, 100000)
        part = parts[i]
        if key not in fixed or part.shell or ({'cloth', 'swings'} & set(part.extras)):
            continue
        tris = first[key] - offset[i]
        pts = part.v[np.unique(part.t[tris])]
        centred = pts - pts.mean(0)
        axes = np.linalg.svd(centred, full_matrices=False)[2]
        along = centred @ axes[0]
        length = np.ptp(along)
        thick = max(np.ptp(centred @ axes[1]), 1e-4)
        named = bool(JOINS.search(part.name.lower())) and part.piece.max() == 0
        if not (named or (length / thick >= SLENDER and thick <= THIN)) or length < 0.05:
            continue
        near = R.near(lo, hi, SEARCH)
        near = near[R.key[near] != key]
        mine = (part.v[part.t[tris, 0]], part.v[part.t[tris, 1]], part.v[part.t[tris, 2]])
        middle, axis = pts.mean(0), axes[0]
        for low, high in ((along.min() - TOUCH, along.min() + 0.25 * length), (along.max() - 0.25 * length, along.max() + TOUCH)):
            at_end = lambda x, low=low, high=high: ((x - middle) @ axis >= low) & ((x - middle) @ axis <= high)   # noqa: E731
            pick = at_end(pts)
            end_gap = gap_to(pts[pick], mine, part, tris, R, near, at_end)
            if end_gap > TOUCH:
                where = pts[pick].mean(0)
                gap = mm(end_gap) if end_gap < SEARCH else 'more than %s' % mm(SEARCH)
                out.append(finding(room, part, 'attached', 'one end joins nothing: %s short, at (%.2f, %.2f, %.2f)' % (gap, *where), min(end_gap, SEARCH) * 10 + 1.5,
                                   gap_m=min(end_gap, SEARCH), length_m=float(length), end_at=[round(float(c), 3) for c in where]))
    return out


def gap_to(pts, mine, part: Part, tris, R: Room, near, where=None) -> float:
    """How far a piece is from the nearest other thing among the triangles `near`: its corners `pts` from
    their faces, their corners from its faces `mine`, and 0 if an edge of either passes through a face of
    the other. `where` (points -> which count) keeps it to one end of the piece: only what touches there."""
    if not len(near) or not len(pts):
        return SEARCH
    a, b, c = R.a[near], R.b[near], R.c[near]
    gap = min(nearest(pts, a, b, c, SEARCH).min(), SEARCH)
    if gap <= TOUCH:
        return gap
    lo, hi = pts.min(0) - SEARCH, pts.max(0) + SEARCH
    theirs = np.unique(np.concatenate([a, b, c]), axis=0)
    theirs = theirs[((theirs >= lo) & (theirs <= hi)).all(1)]
    if where is not None and len(theirs):
        theirs = theirs[where(theirs)]
    if len(theirs):
        gap = min(gap, nearest(theirs, *mine, SEARCH).min())
    if gap <= TOUCH:
        return gap
    t = part.t[tris]
    for i, j in ((0, 1), (1, 2), (2, 0)):   # my edges through their faces, then theirs through mine
        if crossing(part.v[t[:, i]], part.v[t[:, j]], a, b, c, where):
            return 0.0
    for p, q in ((a, b), (b, c), (c, a)):
        if crossing(p, q, *mine, where):
            return 0.0
    return gap


def crossing(p, q, a, b, c, where) -> bool:
    hits = segments_cross(p, q, a, b, c)
    if not len(hits) or where is None:
        return bool(len(hits))
    si = hits[:, 0].astype(int)
    return bool(where(p[si] + (q[si] - p[si]) * hits[:, 2:3]).any())


# ---------- sweep 4: moving parts carry their outline ----------



def sweep_outline(room: str, parts: list[Part], folder: Path) -> list[dict]:
    """Which parts carry an outline of their own is the bake's decision (tools/blender/bake_ink.py), and
    what it decided is in ink.glb: godot/house.gd hangs every "Ink <name>" there on the part of that
    name, with its lines_<name>_*.bin. So ink.glb is read as the truth, and the bake's rule is not kept
    here a second time. This asks it the other way round. Of everything the app moves (a part with one
    of the MOTION extras, tagged "moves", or that a hand can carry) and everything riding on such a
    part, however far up: has each an outline of its own? One that has not left its lines in the room's
    fixed ink, where they stay behind when it goes. godot/tests/rooms/outlines.gd is the same question
    asked of the running app, with everything set going; this one needs only the built files."""
    out = []
    baked = (folder / 'ink.glb').is_file()
    ink_names = {n.get('name', '') for n in read_glb(folder / 'ink.glb')[0]['nodes']} if baked else set()
    names = [p.name for p in parts]

    def lines(name: str) -> bool:
        return (folder / ('lines_%s_pos.bin' % name)).is_file()

    def own(name: str) -> bool:   # with no ink.glb to read (a room half built), the lines files say
        return ('Ink ' + name) in ink_names if baked else lines(name)

    for part in parts:
        mover = next((p for p in [part] + part.ancestors() if p.moved), None)
        if mover is None:
            continue
        why = 'rides on %s' % mover.name if mover is not part else \
            ('/'.join(sorted(MOTION_SET & set(part.extras))) or ('can be carried' if part.tag == 'grabbable' else 'tagged "moves"'))
        if not own(part.name):
            out.append(finding(room, part, 'outline', 'moves (%s) but has no outline of its own ("Ink %s" is not in ink.glb): its lines stay behind in the room\'s fixed ink' % (why, part.name), 3.0, reason=why))
        elif not lines(part.name):
            out.append(finding(room, part, 'outline', 'moves (%s) and has an ink hull, but no lines were baked for it (lines_%s_pos.bin is missing)' % (why, part.name), 3.0, reason=why))
        if names.count(part.name) > 1:
            out.append(finding(room, part, 'outline', 'shares its name with %d other part(s): outlines are found by name, so one gets the other\'s' % (names.count(part.name) - 1), 2.0))
    for name in sorted(ink_names):   # house.gd reports these when the room loads, and drops the outline
        if name.startswith('Ink ') and name[4:] not in names:
            out.append(finding(room, None, 'outline', 'ink.glb has an outline for a part that is not in the room: build the room again', 3.0, prop=name[4:], name=name[4:]))
    # Parts a behaviour moves itself. The script looks the part up by name and later sets its place or turn.
    by_name = {p.name: p for p in parts}
    for part in parts:
        script = BEHAVIOURS / (str(part.extras.get('behaviour', '')) + '.gd')
        if not part.extras.get('behaviour') or not script.is_file():
            continue
        text = script.read_text(encoding='utf-8')
        for var, name in re.findall(r'(\w+)\s*:?=\s*[\w.]*find_child\("([^"*]+)"', text):
            target = by_name.get(name)
            if target is None or own(target.name):
                continue
            if re.search(r'\b%s\.(position|rotation|rotation_degrees|transform|basis|quaternion|global_position|global_transform|global_rotation)\b[^=\n]*[^=!<>]=[^=]|\b%s\.(rotate|translate|rotate_object_local|look_at)\w*\(' % (var, var), text):
                out.append(finding(room, target, 'outline', 'moved by %s (as `%s`) but has no outline of its own, so its lines stay behind' % (script.name, var), 3.0, script=script.name))
        # What a behaviour makes itself (a cord, a blade, a tray) gets an outline only if the script asks
        # house.gd for one. Flames, glows and water rightly have none: this one is a list to look through.
        made = len(re.findall(r'MeshInstance3D\.new\(\)', text))
        if made and not re.search(r'ink_material|\.outline\(|box_lines\(|line_material|ink_nodes', text):
            out.append(finding(room, part, 'outline', 'to look at: %s makes %d mesh(es) of its own and gives none an outline' % (script.name, made), 0.5, script=script.name, meshes=made))
    return out


# ---------- sweep 5: small things a passing hand takes ----------

def sweep_small(room: str, parts: list[Part]) -> list[dict]:
    """The Grabber takes the nearest holdable within Holdable.within (8 cm) of a squeezing hand, and a
    button is pressed by a fingertip within its radius. So a thing smaller than a hand has a zone round
    it far bigger than itself: a hand closing on something else beside it, or passing, takes it."""
    out = []
    takeable = [p for p in parts if len(p.v) and (
        (p.tag == 'grabbable' and p.kind in ('prop', 'part')) or {'knob', 'spin', 'hinge', 'slide'} & set(p.extras)
        or ('button' in p.extras and p.extras['button'][3] >= 0.03)) and not p.extras.get('handle')]   # a door's knob is how a hand is meant to take the door
    for i, part in enumerate(takeable):
        size = float((part.hi - part.lo).max())
        if size >= HAND:
            continue
        # the nearest other takeable thing: where both zones cover the same spot, the smaller, nearer one wins
        gaps = [float(np.linalg.norm(np.maximum(np.maximum(part.lo - o.hi, o.lo - part.hi), 0))) for o in takeable
                if o is not part and o not in part.ancestors() and part not in o.ancestors()]
        neighbour = min(gaps) if gaps else float('inf')
        zone = size + 2 * WITHIN
        kind = 'a pull you pinch' if 'button' in part.extras else 'takeable'
        note = '' if neighbour > 2 * WITHIN else ', and another takeable thing is %s away' % mm(neighbour)
        out.append(finding(room, part, 'small', '%s, %s across at most: a squeeze anywhere in a %s zone takes it%s' % (kind, mm(size), mm(zone), note),
                           (HAND - size) * 10 + (1 if neighbour <= 2 * WITHIN else 0) + 1, size_m=size, zone_m=zone, nearest_takeable_m=min(neighbour, 9.99)))
    buttons = [p for p in parts if 'button' in p.extras and len(p.v)]
    for part in buttons:
        push = part.world[:3, :3] @ to_godot(*part.extras['button'][:3])
        push /= np.linalg.norm(push)
        flat = part.v - np.outer(part.v @ push, push)
        across = float(np.sort(np.ptp(flat, axis=0))[-2:].min()) if len(flat) else 0.0   # ponytail: its box, not its true outline
        radius = float(np.clip(across * 0.85, 0.02, 0.05))   # as godot/lib/interact/push_button.gd `build`
        centre = (part.lo + part.hi) / 2
        near = [(float(np.linalg.norm(centre - (o.lo + o.hi) / 2)), o) for o in buttons if o is not part]
        clash = [(d, o) for d, o in near if d < radius + float(np.clip(0.02, 0.02, 0.05))]
        if radius > across / 2 + 0.005:
            out.append(finding(room, part, 'small', 'button %s across is pressed by a fingertip within %s of its middle: the hit area is bigger than the button' % (mm(across), mm(radius)),
                               radius - across / 2 + 1, across_m=across, press_radius_m=radius))
        for d, o in clash:
            if part.name < o.name:
                out.append(finding(room, part, 'small', 'its hit area overlaps that of %s (%s apart)' % (o.name, mm(d)), 1.5, other=o.name, apart_m=d))
    # Touch buttons a behaviour makes itself (lib/touch_points.gd): they fire on touch alone, with no press.
    for part in parts:
        script = BEHAVIOURS / (str(part.extras.get('behaviour', '')) + '.gd')
        if not part.extras.get('behaviour') or not script.is_file():
            continue
        loose = [p for p in parts if (p is part or part in p.ancestors()) and p.tag == 'grabbable']
        for args in re.findall(r'TouchPoints\.new\(([^\n]*)\)', script.read_text(encoding='utf-8')):
            given = re.search(r',\s*([0-9.]+)\s*$', args)
            radius = float(given.group(1)) if given else 0.06
            if loose:
                out.append(finding(room, loose[0], 'small', 'carried, and %s gives it touch buttons that fire within %s of a fingertip with no press: passing it hand to hand fires them' % (script.name, mm(radius)),
                                   2.0 + radius, script=script.name, touch_radius_m=radius))
    return out


# ---------- the build's own test, and the report ----------

def built_overlaps(room: str) -> list[dict]:
    report = OUT / room / 'report.json'
    if not report.is_file():
        return []
    return [finding(room, None, 'travel', 'the build says: ' + line, 5.0, prop=line.split(' passes through ')[0], name=line.split(' passes through ')[0])
            for line in json.loads(report.read_text(encoding='utf-8')).get('overlaps', [])]


SWEEPS = ('surface', 'travel', 'attached', 'outline', 'small')


def sweep_room(room: str, only: tuple = SWEEPS, folder: Path | None = None) -> list[dict]:
    folder = folder or GENERATED / room
    parts = load_room(folder / 'room.glb')
    R = Room(parts)
    out = []
    if 'surface' in only:
        out += sweep_surface(room, R)
    if 'travel' in only:
        out += sweep_travel(room, R) + built_overlaps(room)
    if 'attached' in only:
        out += sweep_attached(room, R)
    if 'outline' in only:
        out += sweep_outline(room, parts, folder)
    if 'small' in only:
        out += sweep_small(room, parts)
    return sorted(out, key=lambda f: (SWEEPS.index(f['sweep']), -f['score']))


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('rooms', nargs='*', help='rooms to sweep (default: every built room)')
    parser.add_argument('--sweep', default=','.join(SWEEPS), help='comma-separated: ' + ', '.join(SWEEPS))
    parser.add_argument('--json', help='also write the findings here')
    parser.add_argument('--top', type=int, default=0, help='print only the worst N of each sweep in each room')
    args = parser.parse_args(argv)
    built = sorted(p.parent.name for p in GENERATED.glob('*/room.glb'))
    rooms = args.rooms or built
    missing = [r for r in rooms if r not in built]
    if missing:
        print('not built: ' + ', '.join(missing), file=sys.stderr)
        return 2
    only = tuple(s.strip() for s in args.sweep.split(',') if s.strip())
    unknown = [s for s in only if s not in SWEEPS]
    if unknown or not only:   # a mistyped name would print "0 findings", which reads as a clean room
        parser.error('no such sweep: %s (there are: %s)' % (', '.join(unknown) or '(none given)', ', '.join(SWEEPS)))
    everything = []
    for room in rooms:
        found = sweep_room(room, only)
        everything += found
        counts = {s: sum(f['sweep'] == s for f in found) for s in only}
        print('\n== %s: %d findings (%s)' % (room, len(found), ', '.join('%s %d' % kv for kv in counts.items())))
        for sweep in only:
            mine = [f for f in found if f['sweep'] == sweep]
            for f in mine[:args.top or None]:
                name = f['part'] if f['part'] == f['prop'] else '%s / %s' % (f['prop'], f['part'])
                print('  [%s] %s: %s%s' % (sweep, name, f['what'], '  (card %d)' % f['card'] if f['card'] else ''))
            if args.top and len(mine) > args.top:
                print('  [%s] ... and %d more' % (sweep, len(mine) - args.top))
    print('\n%d findings in %d rooms' % (len(everything), len(rooms)))
    if args.json:
        Path(args.json).parent.mkdir(parents=True, exist_ok=True)
        Path(args.json).write_text(json.dumps({'rooms': rooms, 'sweeps': only, 'findings': everything}, indent=1, default=lambda o: o.item()), encoding='utf-8')
    return 0   # a report, not a gate: the findings are for people to work through


if __name__ == '__main__':
    sys.exit(main())
