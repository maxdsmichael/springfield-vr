"""Read bounded SToc resources and RenderWare chunks from a player's local PS3 files."""
import struct
from pathlib import Path


class FormatError(ValueError):
    pass


def block(data, offset, size):
    if offset < 0 or size < 0 or offset + size > len(data):
        raise FormatError('Incomplete or invalid game resource.')
    return memoryview(data)[offset:offset + size]


def word(data, offset):
    return int.from_bytes(block(data, offset, 4), 'big')


def refpack(data):
    """Decode one EA RefPack stream. Match copies may overlap their own output."""
    end = int.from_bytes(block(data, 2, 3), 'big')
    pos = 5
    output = bytearray()
    while pos < len(data):
        control = data[pos]
        pos += 1
        distance = length = 0
        if control >= 0xfc:
            literals = control & 3
        elif control >= 0xe0:
            literals = ((control & 31) + 1) * 4
        elif control < 0x80:
            a, = block(data, pos, 1)
            pos += 1
            literals = control & 3
            length = ((control >> 2) & 7) + 3
            distance = ((control & 0x60) << 3) + a + 1
        elif control < 0xc0:
            a, b = block(data, pos, 2)
            pos += 2
            literals = a >> 6
            length = (control & 63) + 4
            distance = ((a & 63) << 8) + b + 1
        else:
            a, b, c = block(data, pos, 3)
            pos += 3
            literals = control & 3
            length = ((control & 12) << 6) + c + 5
            distance = ((control & 16) << 12) + (a << 8) + b + 1
        if len(output) + literals + length > end:
            raise FormatError('Compressed game section exceeds its declared size.')
        output.extend(block(data, pos, literals))
        pos += literals
        if distance:
            start = len(output) - distance
            if start < 0:
                raise FormatError('Invalid back-reference in compressed game section.')
            pattern = output[start:start + length]
            output.extend((pattern * ((length + len(pattern) - 1) // len(pattern)))[:length])
        if control >= 0xfc:
            if len(output) == end:
                return output
            break
    raise FormatError('Incomplete compressed game section.')


def resources(path):
    """Yield (resource type, internal path, payload). Names never become disk paths."""
    path = Path(path)
    if path.stat().st_size > 64 * 1024 * 1024:
        raise FormatError('Selected archive exceeds the supported house archive size.')
    data = path.read_bytes()
    if data[:8] != b'SToc\0\0\0\x07':
        raise FormatError('Expected a PS3 SToc version 7 archive.')
    count = block(data, 8, 1)[0]
    toc = word(data, 16)
    position = (toc + count * 24 + 32 + 2047) & ~2047
    for index in range(count):
        row = toc + index * 24
        size, _, stored = struct.unpack('>3I', block(data, row + 8, 12))
        section = block(data, position, stored)
        position += stored
        if section[:2] == b'\x10\xfb':
            section = refpack(section)
        section = block(section, 0, size)
        cursor = 0
        while cursor + 16 <= len(section):
            header_size = word(section, cursor + 12)
            if not header_size:
                break
            header = block(section, cursor + 16, header_size)

            def field(offset):
                size = word(header, offset)
                value = bytes(block(header, offset + 4, size)).split(b'\0', 1)[0]
                return value, offset + 4 + size

            _, offset = field(0)
            kind, offset = field(offset + 16)
            name, offset = field(offset)
            _, offset = field(offset)
            length = word(header, offset + 4)
            start = cursor + 16 + header_size
            yield kind, name.lower().replace(b'\\', b'/'), block(section, start, length)
            cursor = start + ((length + 3) & ~3)


def children(data, wanted):
    """RenderWare chunk headers are little endian, including on PS3."""
    pos = 0
    while pos < len(data):
        tag, length, _ = struct.unpack('<3I', block(data, pos, 12))
        child = block(data, pos + 12, length)
        if tag == wanted:
            yield child
        pos += 12 + length


def child(data, tag):
    try:
        return next(children(data, tag))
    except StopIteration:
        raise FormatError(f'Missing game model chunk {tag:#x}.') from None
