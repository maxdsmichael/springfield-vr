"""Downloads the two Godot add-ons the app is built on, at the versions it was tested with, into
godot/addons. They are not kept in this repo: they are large and have their own homes.

    python tools/get_addons.py

    Godot XR Tools           https://github.com/GodotVR/godot-xr-tools        MIT
    Godot OpenXR Vendors     https://github.com/GodotVR/godot_openxr_vendors   MIT
"""
import io
import shutil
import sys
import urllib.request
import zipfile
from pathlib import Path

ADDONS = Path(__file__).resolve().parent.parent / 'godot' / 'addons'
DOWNLOADS = {
    'godot-xr-tools': 'https://github.com/GodotVR/godot-xr-tools/releases/download/4.5.2/godot-xr-tools.zip',
    'godotopenxrvendors': 'https://github.com/GodotVR/godot_openxr_vendors/releases/download/5.2.0-stable/godotopenxrvendorsaddon.zip',
}


def install(name: str, url: str) -> None:
    print('downloading', url)
    with urllib.request.urlopen(url) as response:
        archive = zipfile.ZipFile(io.BytesIO(response.read()))
    marker = f'addons/{name}/'
    members = [m for m in archive.namelist() if marker in m and not m.endswith('/')]
    if not members:
        sys.exit(f'{url} has no {marker} folder; has the release layout changed?')
    target = ADDONS / name
    if target.exists():
        shutil.rmtree(target)
    for member in members:
        dest = ADDONS / name / member.split(marker, 1)[1]
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.write_bytes(archive.read(member))
    print('installed', name, f'({len(members)} files)')


if __name__ == '__main__':
    for addon_name, addon_url in DOWNLOADS.items():
        install(addon_name, addon_url)
