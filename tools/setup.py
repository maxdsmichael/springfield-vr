"""Says where things are on your computer, once. Writes local.json (never committed).

    python tools/setup.py

Asks for:
    game        your own copy of the game: its zip, its folder, or the folder you downloaded it to.
                The house's archive (zone13.str) is found and copied to out/game/ (docs/game-files.md)
    house_fbx   an FBX export of the house, required for rooms with game props
    blender     Blender 4.2 or newer
    godot       Godot 4.7 (optional: only needed to run or export the app)
    adb         Android's adb (optional: only needed to put the app and media on a Quest)
    episodes    a folder of your own episode files (optional, for the TV)
    music       a folder of your own album folders (optional, for the record player)
Press Enter to keep the value shown in brackets.
"""
import shutil
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import game_files  # noqa: E402
from config import GAME_DIR, load_local, save_local  # noqa: E402

QUESTIONS = [
    ('house_fbx', 'House FBX for furnished rooms (skip for the practice room or an empty shell)', ['']),
    ('blender', 'Blender (blender.exe on Windows)', ['blender']),
    ('godot', 'Godot 4.7, optional', ['godot', 'godot4']),
    ('adb', 'adb from the Android platform tools, optional', ['adb']),
    ('episodes', 'Folder of your episode files (named like S03E02), optional', ['']),
    ('music', 'Folder of your album folders, optional', ['']),
]


def guess(key: str, names: list[str]) -> str:
    found = next((shutil.which(n) for n in names if n and shutil.which(n)), None)
    if found:
        return found
    if key == 'blender':   # the Windows installer doesn't add Blender to PATH
        installs = sorted(Path('C:/Program Files/Blender Foundation').glob('Blender */blender.exe'))
        return str(installs[-1]) if installs else ''
    return ''


def ask_for_game(settings: dict) -> None:
    """Keep asking until the house is found in what the user points at, or they skip with Enter."""
    current = settings.get('game_source', '')
    while True:
        answer = input('Your copy of The Simpsons Game (PS3): its zip, its folder, or your download folder\n'
                       f'  [{current}] ').strip().strip('"') or current
        if not answer:
            print('  skipped; the practice room and empty shells can be built without game files')
            return
        try:
            found = game_files.find(answer)
        except game_files.NotFound as e:
            print('  !', e)
            current = ''
            continue
        print('  found the house:', found.where)
        settings['game_source'] = answer
        if found.kind == 'fbx':
            settings['house_fbx'] = str(found.path)
        else:
            settings['game'] = str(found.copy_to(GAME_DIR / 'zone13.str'))
        return


def main() -> None:
    settings = load_local()
    ask_for_game(settings)
    for key, question, names in QUESTIONS:
        current = settings.get(key) or guess(key, names)
        answer = input(f'{question}\n  [{current}] ').strip().strip('"')
        value = answer or current
        if value and not Path(value).exists():
            print(f'  ! {value} does not exist; saved anyway, fix it by running setup again')
        if value:
            settings[key] = value
    save_local(settings)
    print('Saved local.json. Next: python tools/build.py')


if __name__ == '__main__':
    main()
