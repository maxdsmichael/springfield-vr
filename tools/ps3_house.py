"""Read the house terrain's positions, texture coordinates and material assignments."""
import struct
from dataclasses import dataclass, field

from ps3_stream import FormatError, block, child, children, resources


def house_geometries(path):
    for kind, name, data in resources(path):
        if kind == b'EARS_MESH' and name.endswith(b'/zone13/export/terrain/lodmodel1.rws.ps3.preinstanced'):
            return list(children(child(child(data, 0x10), 0x1a), 0x0f))
    raise FormatError('House terrain was missing from the selected zone archive.')


def texture_names(geometry):
    materials = child(geometry, 8)
    refs = child(materials, 1)
    fresh = iter(children(materials, 7))
    names = []
    for (index,) in struct.iter_unpack('<i', block(refs, 4, int.from_bytes(refs[:4], 'little') * 4)):
        if index == -1:
            material = next(fresh, None)
            if material is None:
                raise FormatError('Incomplete material list.')
            texture = next(children(material, 6), None)
            names.append(bytes(child(texture, 2)).split(b'\0')[0].decode('ascii') if texture is not None else '')
        elif 0 <= index < len(names):
            names.append(names[index])
        else:
            raise FormatError('Invalid material reference.')
    return names


def triangles(indices):
    """A restart also resets the winding. Degenerate strip steps still advance it."""
    a = b = None
    odd = False
    for (c,) in struct.iter_unpack('>H', indices):
        if c == 0xffff:
            a = b = None
            odd = False
            continue
        if a is not None:
            if a != b and b != c and a != c:
                yield (b, a, c) if odd else (a, b, c)
            odd = not odd
        a, b = b, c


@dataclass
class Mesh:
    vertices: list = field(default_factory=list)
    uv: list = field(default_factory=list)
    faces: list = field(default_factory=list)
    materials: list = field(default_factory=list)
    slots: list = field(default_factory=list)


# World-space origin of the existing room-spec selection boxes in the PS3 hub.
# The original survey uses X east, Y north, Z up. The game uses Y up, Z south.
ORIGIN = (123.45570, -45.44214, -148.64012)


def read_geometry(mesh, geometry):
    names = texture_names(geometry)
    slots = []
    for name in names:
        if name not in mesh.slots:
            mesh.slots.append(name)
        slots.append(mesh.slots.index(name))
    native = child(child(geometry, 3), 0xea33)
    payload = native[12:]
    gpu = payload[int.from_bytes(block(native, 4, 4), 'little'):]
    groups, count = struct.unpack('>2I', block(payload, 20, 8))
    table = block(payload, 28 + groups * 8, count * 12)
    for _, _, shader in struct.iter_unpack('>3I', table):
        layout, draws, draw_table = struct.unpack('>3I', block(payload, shader + 12, 12))
        size, stride, attributes, attr_table, v_offset = struct.unpack('>5I', block(payload, layout, 20))
        i_size, fmt, i_offset = struct.unpack('>3I', block(payload, layout + 40, 12))
        if fmt != 1 or not stride or size % stride:
            raise FormatError('Unsupported house vertex or index layout.')
        fields = {usage: (offset, kind) for _, offset, kind, _, usage, _, _ in
                  struct.iter_unpack('>HHI4B', block(payload, attr_table, attributes * 12))}
        if fields.get(1, (0, 0))[1] != 3 or fields.get(3, (0, 0))[1] != 2:
            raise FormatError('Missing house positions or UV coordinates.')
        positions, texcoords = fields[1][0], fields[3][0]
        if positions + 12 > stride or texcoords + 8 > stride:
            raise FormatError('Invalid vertex layout.')
        verts = block(gpu, v_offset, size)
        indices = block(gpu, i_offset, i_size)
        first_vertex = len(mesh.vertices)
        for offset in range(0, size, stride):
            x, y, z = struct.unpack_from('>3f', verts, offset + positions)
            u, v = struct.unpack_from('>2f', verts, offset + texcoords)
            mesh.vertices.append((x - ORIGIN[0], ORIGIN[2] - z, y - ORIGIN[1]))
            mesh.uv.append((u, 1 - v))
        for mat, _, _, primitive, base, start, count, _, _ in struct.iter_unpack(
                '>4Ii4I', block(payload, draw_table, draws * 36)):
            if primitive != 6 or mat >= len(slots):
                raise FormatError('Unsupported house draw call.')
            # Projected wall and floor shadows are decals in the original scene.
            # Including them in a prop changes its bounds and therefore its scale.
            if names[mat].startswith('shadow_'):
                continue
            for face in triangles(block(indices, start * 2, count * 2)):
                if base + min(face) < 0 or base + max(face) >= size // stride:
                    raise FormatError('House triangle points outside its vertex buffer.')
                mesh.faces.append(tuple(first_vertex + base + i for i in face))
                mesh.materials.append(slots[mat])
