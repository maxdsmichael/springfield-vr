"""Finds the house in your own copy of The Simpsons Game, wherever you point at it.

The house interior is one archive in the PS3 game's files:
    PS3_GAME/USRDIR/spr_hub/spr_hub/zone13.str      (the Springfield hub's zone 13)
    PS3_GAME/USRDIR/gamehub/gamehub/zone13.str      (an identical copy, used as a fallback)
It is the only archive holding the house's own picture textures, which is how find() confirms it.

You can point at any of these, and find() works out the rest:
    - the folder your download landed in (it may hold a zip and some extra files)
    - the game's zip itself (read in place)
    - the unzipped game folder, at any level: BLES00142/, PS3_GAME/, USRDIR/, spr_hub/ ...
    - zone13.str in its original folder, with its shared hub archive in place
    - an FBX export of the house (the older way, still supported)

Disc images (.iso) and 7z/rar archives are not read: see docs/game-files.md.

    python tools/game_files.py <path>      shows what it finds there, changes nothing
"""
import shutil
import sys
import zipfile
from dataclasses import dataclass
from pathlib import Path, PurePosixPath

HOUSE_ARCHIVES = ('spr_hub/spr_hub/zone13.str', 'gamehub/gamehub/zone13.str')   # in order of preference
HOUSE_MARKER = b'picture_bartboat'    # a texture only the house's archive contains
UNREADABLE = {'.iso': 'a disc image', '.7z': 'a 7-Zip archive', '.rar': 'a RAR archive'}


@dataclass
class Found:
    kind: str            # "ps3" (the game's zone13.str) or "fbx" (an exported house)
    where: str           # human-readable: where it was found
    path: Path = None    # the file on disk, if it isn't inside a zip
    zip_path: Path = None
    member: str = ''     # the file's name inside the zip

    def read(self) -> bytes:
        if self.zip_path:
            with zipfile.ZipFile(self.zip_path) as z:
                if z.getinfo(self.member).file_size > 64 * 1024 * 1024:
                    raise NotFound('Selected game archive exceeds the supported size.')
                return z.read(self.member)
        if self.path.stat().st_size > 64 * 1024 * 1024:
            raise NotFound('Selected game archive exceeds the supported size.')
        return self.path.read_bytes()

    def copy_to(self, dest: Path) -> Path:
        """Copy the house file out (from the zip if need be) so builds don't depend on where it came from."""
        dest.parent.mkdir(parents=True, exist_ok=True)
        if self.zip_path:
            with zipfile.ZipFile(self.zip_path) as z, z.open(self.member) as src, open(dest, 'wb') as out:
                shutil.copyfileobj(src, out)
        else:
            shutil.copyfile(self.path, dest)
        return dest

    def palette_archive(self):
        """The hub dictionary lives one directory above the zone directory."""
        if self.zip_path:
            zone = PurePosixPath(self.member.replace('\\', '/'))
            hub = zone.parent.parent
            wanted = str(hub / (hub.name + '.str')).casefold()
            with zipfile.ZipFile(self.zip_path) as archive:
                for name in archive.namelist():
                    if name.replace('\\', '/').casefold() == wanted:
                        return Found('ps3', name, zip_path=self.zip_path, member=name)
        else:
            hub = self.path.parent.parent
            wanted = (hub.name + '.str').casefold()
            for path in hub.iterdir():
                if path.name.casefold() == wanted and path.is_file():
                    return Found('ps3', str(path), path=path)
        raise NotFound('The house needs its shared colour palette. Select the full PS3 game folder or ZIP.')


class NotFound(Exception):
    """Raised with a message that tells the user what to do next."""


def _rank(name: str) -> int | None:
    """Which house archive a path is (0 = preferred), or None. Case and slashes don't matter."""
    name = name.replace('\\', '/').lower()
    for i, suffix in enumerate(HOUSE_ARCHIVES):
        if name.endswith(suffix):
            return i
    return None


def _confirmed(found: Found) -> Found:
    if HOUSE_MARKER not in found.read():
        raise NotFound(f'{found.where} has the right name but not the house in it. Is it from The Simpsons Game?')
    return found


def _in_zip(zip_path: Path) -> Found | None:
    try:
        with zipfile.ZipFile(zip_path) as z:
            names = z.namelist()
    except zipfile.BadZipFile:
        raise NotFound(f'{zip_path} is not a complete zip file. If it is still downloading, wait for it to finish.')
    hits = sorted((r, n) for n in names if (r := _rank(n)) is not None)
    if not hits:
        return None
    return _confirmed(Found('ps3', f'{hits[0][1]} inside {zip_path.name}', zip_path=zip_path, member=hits[0][1]))


def _in_folder(folder: Path) -> Found | None:
    files = [f for f in folder.rglob('*.str') if _rank(f.as_posix()) is not None]
    if files:
        best = min(files, key=lambda f: _rank(f.as_posix()))
        return _confirmed(Found('ps3', str(best), path=best))
    for zip_path in sorted(folder.rglob('*.zip')):   # the download folder: the game zip next to some extra files
        found = _in_zip(zip_path)
        if found:
            return found
    for f in folder.rglob('*'):
        if f.suffix.lower() in UNREADABLE:
            raise NotFound(_unreadable_message(f))
    return None


def _unreadable_message(f: Path) -> str:
    what = UNREADABLE[f.suffix.lower()]
    if f.suffix.lower() == '.iso':
        return (f'{f.name} is {what}. PS3 disc images are encrypted, and this project does not decrypt them. '
                'Point setup at a game folder (one with PS3_GAME/USRDIR inside) or a zip of one instead.')
    return f'{f.name} is {what}. Unpack it with 7-Zip first, then point setup at the folder it made.'


def find(path: str | Path) -> Found:
    """The house in whatever `path` points at, or NotFound with advice."""
    p = Path(str(path).strip().strip('"')).expanduser()
    if not p.exists():
        raise NotFound(f'{p} does not exist.')
    if p.is_dir():
        found = _in_folder(p)
        if found:
            return found
        raise NotFound(f'No Simpsons Game files in {p}. Point at the game zip, or the folder with PS3_GAME inside.')
    suffix = p.suffix.lower()
    if suffix == '.fbx':
        return Found('fbx', str(p), path=p)
    if suffix == '.zip':
        found = _in_zip(p)
        if found:
            return found
        raise NotFound(f'{p.name} does not contain the game (no spr_hub/spr_hub/zone13.str inside).')
    if suffix == '.str':
        if _rank(p.as_posix()) is None and p.name.lower() != 'zone13.str':
            raise NotFound(f'{p.name} is not the house archive. It is called zone13.str, in USRDIR/spr_hub/spr_hub.')
        return _confirmed(Found('ps3', str(p), path=p))
    if suffix in UNREADABLE:
        raise NotFound(_unreadable_message(p))
    raise NotFound(f'{p.name} is not something setup knows. Point at the game zip, the game folder, or zone13.str.')


if __name__ == '__main__':
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    try:
        result = find(sys.argv[1])
        print(f'found the house ({result.kind}): {result.where}')
    except NotFound as e:
        sys.exit(str(e))
