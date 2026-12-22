"""Decode first-mip PS3 textures into a private temporary folder for Blender."""
import json
import struct

from PIL import Image

from ps3_house import house_geometries, texture_names
from ps3_stream import FormatError, block, child, children, resources

# The fridge stock is made by Godot, so its print isn't in the furniture mesh.
BEER_PRINT = 'spr_giantduffkeg'


def linear_positions(width, height):
    """Morton ordering interleaves axes until the shorter axis has no bits left."""
    if width & (width - 1) or height & (height - 1):
        raise FormatError('Unsupported swizzled texture dimensions.')
    def spread(size, other, axis):
        bits = []
        pos = 0
        for bit in range(max(size, other).bit_length() - 1):
            if axis and (1 << bit) < other:
                pos += 1
            if (1 << bit) < size:
                bits.append(pos)
                pos += 1
            if not axis and (1 << bit) < other:
                pos += 1
        return [sum(((value >> b) & 1) << dest for b, dest in enumerate(bits)) for value in range(size)]

    xs = spread(width, height, 0)
    for y in spread(height, width, 1):
        for x in xs:
            yield (x | y) * 4


def decode(texture):
    width, height = struct.unpack('>HH', block(texture, 80, 4))
    if not width or not height or width > 4096 or height > 4096:
        raise FormatError('Unsupported house texture dimensions.')
    data = block(texture, 92, int.from_bytes(block(texture, 88, 4), 'little'))
    fmt = int.from_bytes(block(texture, 76, 4), 'big')
    codecs = {0x1a200152: (1, 8), 0x1a200153: (2, 16), 0x1a200154: (3, 16)}
    if fmt in codecs:
        codec, size = codecs[fmt]
        mip = block(data, 0, ((width + 3) // 4) * ((height + 3) // 4) * size)
        return Image.frombytes('RGBA', (width, height), bytes(mip), 'bcn', codec)
    if fmt == 0x18280186:
        mip = block(data, 0, width * height * 4)
        pixels = bytearray(len(mip))
        for i, address in enumerate(linear_positions(width, height)):
            pixels[4 * i:4 * i + 4] = mip[address:address + 4]
        return Image.frombytes('RGBA', (width, height), bytes(pixels), 'raw', 'BGRA')
    raise FormatError(f'Unsupported house texture format {fmt:#x}.')


def export(zone, hub, folder):
    wanted = {name for g in house_geometries(zone) for name in texture_names(g) if name}
    files = {}
    for path in (zone, hub):
        for kind, _, data in resources(path):
            if kind != b'rwID_TEXDICTIONARY':
                continue
            for native in children(child(data, 0x16), 0x15):
                texture = child(native, 1)
                name = bytes(block(texture, 8, 32)).split(b'\0')[0].decode('ascii')
                if name == BEER_PRINT and not (folder / 'beer_label.png').exists():
                    decode(texture).save(folder / 'beer_label.png')
                if name in wanted and name not in files:
                    filename = f'{len(files)}.png'
                    image = decode(texture)
                    image.save(folder / filename)
                    files[name] = {'file': filename, 'alpha': image.getchannel('A').getextrema()[0] < 255}
    if missing := wanted - files.keys():
        raise FormatError('Game archives are missing textures: ' + ', '.join(sorted(missing)))
    (folder / 'images.json').write_text(json.dumps(files), encoding='utf-8')
