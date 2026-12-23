"""Make the sandbox pail and spade (CC0). Run blender -b --python tools/blender/make_sand_toys.py."""
from math import cos, pi, sin, tau
from pathlib import Path
import sys

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from make_cleanroom_models import export_glb, hex_mat, reset_scene

AROUND = 28


def part(name, rows, paint, closed=True):
    """A skin over rows of points. Each row has as many points as the next."""
    n = len(rows[0])
    faces = []
    for j in range(len(rows) - 1):
        for i in range(n if closed else n - 1):
            k = (i + 1) % n
            faces.append((j * n + i, j * n + k, (j + 1) * n + k, (j + 1) * n + i))
    if closed:
        faces += [tuple(reversed(range(n))), tuple(range((len(rows) - 1) * n, len(rows) * n))]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([p for row in rows for p in row], [], faces)
    mesh.materials.append(paint)
    mesh.shade_smooth()
    mesh.set_sharp_from_angle(angle=0.7)
    bpy.context.scene.collection.objects.link(bpy.data.objects.new(name, mesh))


def rod(name, path, across, radius, paint, sides=8):
    """A bent wire. `across` is square to every bit of the path."""
    rows = []
    for j, p in enumerate(path):
        a, b = path[max(j - 1, 0)], path[min(j + 1, len(path) - 1)]
        way = [b[i] - a[i] for i in range(3)]
        long = sum(w * w for w in way) ** 0.5
        way = [w / long for w in way]
        up = [way[1] * across[2] - way[2] * across[1], way[2] * across[0] - way[0] * across[2],
              way[0] * across[1] - way[1] * across[0]]
        rows.append([tuple(p[i] + radius * (cos(tau * k / sides) * across[i] + sin(tau * k / sides) * up[i])
                           for i in range(3)) for k in range(sides)])
    part(name, rows, paint)


def pail():
    reset_scene()
    yellow, white = hex_mat("pail", "#FED90F"), hex_mat("pail handle", "#F4EFE2")
    # Up the outside, over the rolled rim and down the inside. The sand
    # castles in behaviours/sandbox.gd came out of this mould.
    turned = [(.054, 0), (.060, .003), (.0625, .012), (.0705, .062), (.0735, .064), (.0742, .070), (.0725, .073),
              (.081, .128), (.088, .130), (.0905, .136), (.088, .142), (.082, .142), (.0785, .134), (.060, .010), (.054, .006)]
    part("sand pail", [[(r * cos(tau * i / AROUND), r * sin(tau * i / AROUND), z) for i in range(AROUND)] for r, z in turned], yellow)
    # The handle has dropped against the side, so the pail stays open.
    tip = .72
    arc = [pi + pi * i / 16 for i in range(17)]
    rod("pail handle", [(.0925 * cos(a), .108 * sin(a) * cos(tip), .131 + .108 * sin(a) * sin(tip)) for a in arc],
        (0, -sin(tip), cos(tip)), .0035, white)
    export_glb("sand_pail.glb")


def spade():
    reset_scene()
    blue = hex_mat("spade", "#4F8FC9")
    # The blade is a scoop with a rounded point, given its thickness by a second skin.
    skin = []
    for y, half in [(0, .012), (.006, .038), (.016, .046), (.045, .048), (.075, .045), (.095, .036), (.108, .022), (.114, .006)]:
        top = [(half * (i / 4 - 1), .02 + y, .006 + .011 * (i / 4 - 1) ** 2 * (half / .048) + .008 * max(0, 1 - y / .05)) for i in range(9)]
        skin.append(top + [(x, v, z - .0045) for x, v, z in reversed(top)])
    part("spade blade", skin, blue)
    rod("spade shaft", [(0, .05, .0095), (0, .028, .015), (0, 0, .017), (0, -.05, .015), (0, -.078, .013)], (1, 0, 0), .0085, blue, 10)
    grip = [(0, -.078), (.024, -.088), (.034, -.104), (.034, -.118), (.024, -.128), (0, -.131),
            (-.024, -.128), (-.034, -.118), (-.034, -.104), (-.024, -.088), (0, -.078)]
    rod("spade grip", [(x, y, .012) for x, y in grip], (0, 0, 1), .0075, blue)
    export_glb("sand_spade.glb")


if __name__ == "__main__":
    pail()
    spade()
