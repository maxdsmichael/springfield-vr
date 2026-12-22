"""Format regression tests with generated numbers and pixels only."""
import struct
import tempfile
import unittest
import zipfile
from pathlib import Path
from unittest.mock import patch

from PIL import Image

import game_files
import ps3_house
import ps3_stream
import ps3_textures


class FormatTests(unittest.TestCase):
    def test_optional_fridge_print_outside_the_furniture(self):
        def chunk(tag, data):
            return struct.pack('<III', tag, len(data), 0) + data

        def dictionary(name):
            header = bytearray(92)
            header[8:8 + len(name)] = name
            struct.pack_into('>IHH', header, 76, 0x18280186, 1, 1)
            struct.pack_into('<I', header, 88, 4)
            return chunk(0x16, chunk(0x15, chunk(1, header + bytes([3, 2, 1, 255]))))

        for name in (b'spr_giantduffkeg', b'unrelated'):
            with self.subTest(name=name), tempfile.TemporaryDirectory() as directory:
                folder = Path(directory)
                entry = (b'rwID_TEXDICTIONARY', b'', dictionary(name))
                with patch.object(ps3_textures, 'house_geometries', return_value=[]), \
                        patch.object(ps3_textures, 'resources', side_effect=[[entry], []]):
                    ps3_textures.export('zone', 'hub', folder)
                label = folder / 'beer_label.png'
                self.assertEqual((folder / 'images.json').read_text(), '{}')
                if name == b'unrelated':
                    self.assertFalse(label.exists())
                else:
                    with Image.open(label) as image:
                        self.assertEqual(image.getpixel((0, 0)), (1, 2, 3, 255))

    def test_refpack_overlap_and_terminal(self):
        stream = bytes.fromhex('10 fb 00 00 08  e0 61 62 63 64  04 01  fc')
        self.assertEqual(ps3_stream.refpack(stream), b'abcdcdcd')
        for invalid in (stream[:-1], stream[:5] + bytes.fromhex('04 01 fc'), stream[:4] + b'\x04' + stream[5:]):
            with self.assertRaises(ps3_stream.FormatError):
                ps3_stream.refpack(invalid)

    def test_chunk_bounds(self):
        data = struct.pack('<III', 3, 8, 0) + b'x'
        with self.assertRaises(ps3_stream.FormatError):
            list(ps3_stream.children(data, 3))

    def test_strip_restart_and_degenerate_winding(self):
        indices = [0, 1, 2, 3, 4, 65535, 8, 8, 9, 10, 11]
        raw = struct.pack('>' + 'H' * len(indices), *indices)
        self.assertEqual(list(ps3_house.triangles(raw)),
                         [(0, 1, 2), (2, 1, 3), (2, 3, 4), (9, 8, 10), (9, 10, 11)])

    def test_rectangular_texture(self):
        for width, height in ((2, 4), (4, 2)):
            pixels = [(i, 40, 80, 255) for i in range(width * height)]
            raw = bytearray(4 * len(pixels))
            for i, addr in enumerate(ps3_textures.linear_positions(width, height)):
                r, g, b, a = pixels[i]
                raw[addr:addr + 4] = bytes((b, g, r, a))
            header = bytearray(92)
            struct.pack_into('>IHH', header, 76, 0x18280186, width, height)
            struct.pack_into('<I', header, 88, len(raw))
            image = ps3_textures.decode(header + raw)
            self.assertEqual([image.getpixel((x, y)) for y in range(height) for x in range(width)], pixels)
        self.assertEqual(list(ps3_textures.linear_positions(4, 2)), [0, 4, 16, 20, 8, 12, 24, 28])
        self.assertEqual(list(ps3_textures.linear_positions(2, 4)), [0, 4, 8, 12, 16, 20, 24, 28])

    def test_matching_pair_in_zip_and_folder(self):
        zone = 'PS3_GAME/USRDIR/spr_hub/spr_hub/zone13.str'
        hub = 'PS3_GAME/USRDIR/spr_hub/spr_hub.str'
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / zone).parent.mkdir(parents=True)
            (root / zone).write_bytes(game_files.HOUSE_MARKER)
            found = game_files.find(root)
            with self.assertRaisesRegex(game_files.NotFound, 'palette'):
                found.palette_archive()
            (root / hub).write_bytes(b'local palette')
            self.assertEqual(found.palette_archive().read(), b'local palette')
            with zipfile.ZipFile(root / 'copy.zip', 'w') as archive:
                archive.write(root / zone, 'edition/' + zone.upper())
                archive.write(root / hub, 'edition/' + hub.upper())
                archive.writestr('unrelated/spr_hub.str', b'wrong folder')
            self.assertEqual(game_files.find(root / 'copy.zip').palette_archive().read(), b'local palette')
