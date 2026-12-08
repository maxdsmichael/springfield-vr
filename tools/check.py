"""Checks a built room against its spec and its approved shots. tools/build.py runs it after every build.

    python tools/check.py tv-room              check
    python tools/check.py tv-room --approve    make the new shots the approved set (see CONTRIBUTING.md)

1. Sizes: the ceiling and the props named in the spec's "checks" must be inside real-world ranges.
2. Shots: each fixed-camera picture is compared with the approved one in rooms/<room>/shots.
"""
import json
import struct
import sys
from pathlib import Path

from PIL import Image, ImageChops

sys.path.insert(0, str(Path(__file__).resolve().parent))
from config import OUT, ROOMS  # noqa: E402

CHANGED_PIXEL = 24        # a pixel counts as changed when any channel moved by more than this (0-255)
CHANGED_SHARE = 0.005     # a shot fails when more than this share of its pixels changed


def check_sizes(spec: dict, report: dict) -> list[str]:
    problems = []
    lo, hi = spec['checks']['ceiling']
    if not lo <= report['ceiling'] <= hi:
        problems.append('the ceiling is %.2f m, should be %.2f-%.2f' % (report['ceiling'], lo, hi))
    for name, axes in spec['checks'].get('sizes', {}).items():
        size = report['props'][name]['size']
        for axis, (lo, hi) in axes.items():
            v = size['xyz'.index(axis)]
            if not lo <= v <= hi:
                problems.append('%s is %.2f m along %s, should be %.2f-%.2f' % (name, v, axis, lo, hi))
    for name, axes in spec['checks'].get('whole', {}).items():   # a prop with all its added parts: a tub drawn round a tap rose
        size = report['props'][name].get('whole', report['props'][name]['size'])
        for axis, (lo, hi) in axes.items():
            v = size['xyz'.index(axis)]
            if not lo <= v <= hi:
                problems.append('%s with its parts is %.2f m along %s, should be %.2f-%.2f' % (name, v, axis, lo, hi))
    for name, (lo, hi) in spec['checks'].get('tops', {}).items():   # how high a thing's top is off the floor
        r = report['props'][name]
        top = r['at'][2] + r['size'][2]
        if not lo <= top <= hi:
            problems.append('the top of %s is %.2f m up, should be %.2f-%.2f' % (name, top, lo, hi))
    problems += report.get('overlaps', [])   # solid things passing through each other (find_overlaps in build_room.py)
    return problems


def changed_share(a: Path, b: Path) -> float:
    diff = ImageChops.difference(Image.open(a).convert('RGB'), Image.open(b).convert('RGB')).convert('L')
    changed = diff.point(lambda v: 255 if v > CHANGED_PIXEL else 0)
    return sum(1 for p in changed.tobytes() if p) / (diff.width * diff.height)


def public_png(data: bytes) -> bytes:
    """Keep the original pixels and colour information. Blender also writes the local blend path."""
    signature = b'\x89PNG\r\n\x1a\n'
    if not data.startswith(signature):
        raise ValueError('expected a PNG shot')
    keep = {b'IHDR', b'PLTE', b'IDAT', b'IEND', b'tRNS', b'sRGB', b'gAMA', b'cHRM', b'pHYs'}
    clean = bytearray(signature)
    offset = len(signature)
    while offset + 12 <= len(data):
        size, kind = struct.unpack_from('>I4s', data, offset)
        end = offset + size + 12
        if end > len(data):
            break
        if kind in keep:
            clean.extend(data[offset:end])
        if kind == b'IEND':
            return bytes(clean)
        offset = end
    raise ValueError('incomplete PNG shot')


def check_shots(built: Path, approved: Path) -> list[str]:
    if not approved.is_dir() or not any(approved.iterdir()):
        print('SHOTS none approved yet (a new room): look at them in', built, 'then run with --approve')
        return []
    problems = []
    for shot in sorted(approved.glob('*.png')):
        new = built / shot.name
        if not new.exists():
            problems.append('shot %s is missing from the new build' % shot.name)
            continue
        share = changed_share(shot, new)
        print('SHOT %s: %.1f%% of the picture changed' % (shot.name, share * 100))
        if share > CHANGED_SHARE:
            problems.append('shot %s differs from the approved one (%.1f%% of pixels)' % (shot.name, share * 100))
    return problems


def approve_shot(shot: Path, approved: Path) -> None:
    """Copy a shot into the approved set as its pixels only, without the notes a renderer writes into a
    PNG (Blender puts the local path of the .blend there)."""
    (approved / shot.name).write_bytes(public_png(shot.read_bytes()))


def main(room: str, approve: bool) -> int:
    spec = json.loads((ROOMS / room / 'spec.json').read_text(encoding='utf-8'))
    report = json.loads((OUT / 'rooms' / room / 'report.json').read_text(encoding='utf-8'))
    built, approved = OUT / 'rooms' / room / 'shots', ROOMS / room / 'shots'
    problems = check_sizes(spec, report)
    print('SIZES AND SOLIDS', 'ok' if not problems else 'FAILED')
    if approve:
        approved.mkdir(exist_ok=True)
        for shot in built.glob('*.png'):
            approve_shot(shot, approved)
        print('APPROVED the new shots of', room)
    else:
        problems += check_shots(built, approved)
    for p in problems:
        print('PROBLEM', p)
    return 1 if problems else 0


if __name__ == '__main__':
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    sys.exit(main(sys.argv[1], '--approve' in sys.argv))
