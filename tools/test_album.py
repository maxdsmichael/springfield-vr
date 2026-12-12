"""Sync personal albums safely. These tests use empty local fixtures."""
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import media  # noqa: E402


class AlbumSync(unittest.TestCase):
    def test_pc_refresh_keeps_custom_files_and_can_select_the_installed_album(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            source = root / 'source' / 'My Album'
            source.mkdir(parents=True)
            (source / '1-first.wav').touch()
            dest = root / 'music' / source.name
            dest.mkdir(parents=True)
            (dest / 'front.png').touch()
            for album in (source, dest):
                with mock.patch.object(media, 'pc_userdata_dir', return_value=root), \
                        mock.patch.object(media, 'folder', return_value=album.parent), mock.patch('builtins.print'):
                    media.music([album.name, '--pc'])
                self.assertTrue((dest / 'front.png').exists())
                self.assertTrue((dest / '1-first.wav').exists())

    def test_music_requires_one_album_name(self):
        for name in ['..', '.', '../music', 'a/b']:
            with self.assertRaises(SystemExit):
                media.music([name, '--pc'])
