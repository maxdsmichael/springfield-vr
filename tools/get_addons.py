"""Downloads the two Godot add-ons the app is built on, at the versions it was tested with, into
godot/addons. They are not kept in this repo: they are large and have their own homes.

    python tools/get_addons.py

    Godot XR Tools           https://github.com/GodotVR/godot-xr-tools        MIT
    Godot OpenXR Vendors     https://github.com/GodotVR/godot_openxr_vendors   MIT
"""
import hashlib
import io
import sys
import urllib.request
import zipfile
from pathlib import Path
from tempfile import TemporaryDirectory

ADDONS = Path(__file__).resolve().parent.parent / 'godot' / 'addons'
DOWNLOADS = {
    'godot-xr-tools': ('https://github.com/GodotVR/godot-xr-tools/releases/download/4.5.2/godot-xr-tools.zip',
                       'dce96ebdf31f031018724c0ba48049302c7337d0609fed457bcf11e3f3275799'),
    'godotopenxrvendors': ('https://github.com/GodotVR/godot_openxr_vendors/releases/download/5.2.0-stable/godotopenxrvendorsaddon.zip',
                           '2a3958fff0de2dbdc4f1a036b5e4cfcea12ae7e45f8deebf4b45e5e9718c4e35'),
}


def install(name: str, url: str, digest: str) -> None:
    print('downloading', url)
    with urllib.request.urlopen(url, timeout=90) as response:
        data = response.read()
    if hashlib.sha256(data).hexdigest() != digest:
        sys.exit(f'{name}: download differs from the tested release (SHA-256 mismatch)')
    ADDONS.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=ADDONS) as temp, zipfile.ZipFile(io.BytesIO(data)) as archive:
        staged = Path(temp) / 'new'
        marker = f'addons/{name}/'
        members = [m for m in archive.namelist() if marker in m and not m.endswith('/')]
        if not members:
            sys.exit(f'{url} has no {marker} folder; has the release layout changed?')
        for member in members:
            dest = (staged / member.split(marker, 1)[1]).resolve()
            if not dest.is_relative_to(staged.resolve()):
                sys.exit(f'{name}: invalid archive path')
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes(archive.read(member))
        target, previous = ADDONS / name, Path(temp) / 'previous'
        if target.exists():
            target.rename(previous)
        try:
            staged.rename(target)
        except OSError:
            if previous.exists():
                previous.rename(target)
            raise
        print('installed', name, f'({len(members)} files)')


if __name__ == '__main__':
    for addon_name, (addon_url, checksum) in DOWNLOADS.items():
        install(addon_name, addon_url, checksum)
