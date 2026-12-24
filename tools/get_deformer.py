"""Opt-in setup for the desktop separator. No game process or ordinary sync calls this downloader."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory
import urllib.request
import venv

from piano_deformer import digest
from piano_duet import configure

REVISION = '5adac7a7b51dab825457565a207fcfaae3d838cd'
ARCHIVE = 'https://codeload.github.com/facebookresearch/DeFormer/zip/' + REVISION
ARCHIVE_SHA = '8ca8b6263a51024a752e9b79ab038112449ae109cd4439525894c34deecb68e3'
WEIGHTS = 'https://huggingface.co/facebook/DeFormer/resolve/main/deformer_s.pt'
WEIGHTS_SHA = 'b29e871046261030f0d8a589d7d5f6db57b5779897cd9c0c4ede0c9f18dd2718'
PYTORCH = 'https://download.pytorch.org/whl/cu128'


def fetch(url, path, checksum):
    if path.is_file() and digest(path) == checksum:
        return
    print('Fetching', path.name, flush=True)
    with TemporaryDirectory(dir=path.parent) as temp:
        staged = Path(temp) / path.name
        with urllib.request.urlopen(url, timeout=90) as response, staged.open('wb') as out:
            shutil.copyfileobj(response, out)
        if digest(staged) != checksum:
            raise ValueError(f'{path.name} checksum mismatch. Skipping the download.')
        staged.replace(path)


def install(settings):
    """Keep the large optional downloads and all site-packages outside the game and the repo."""
    if not shutil.which('nvidia-smi'):
        raise ValueError('No NVIDIA driver found. No download needed for Quick spatial.')
    info = subprocess.check_output(['nvidia-smi', '--query-gpu=compute_cap,memory.total',
                                    '--format=csv,noheader,nounits'], text=True, timeout=15)
    gpu, mib = info.splitlines()[0].split(',')
    if float(gpu) < 8 or int(mib) < 8192:
        raise ValueError('Use Quick spatial on this graphics card.')
    cache = Path(os.environ.get('LOCALAPPDATA') or os.environ.get('XDG_CACHE_HOME') or Path.home()/'.cache')
    folder = cache / 'SpringfieldVR' / 'deformer' / REVISION[:8]
    folder.mkdir(parents=True, exist_ok=True)
    env = folder / f'py{sys.version_info.major}{sys.version_info.minor}-cu128'
    python = env / ('Scripts/python.exe' if sys.platform == 'win32' else 'bin/python')
    model = folder / 'deformer_s.pt'
    archive = folder / 'deformer.zip'
    if not (env / 'installed').is_file() or not python.is_file():
        if shutil.disk_usage(folder).free < 12*1024**3:
            raise ValueError('Allow 12 GiB for the optional installation or use Quick spatial.')
        fetch(ARCHIVE, archive, ARCHIVE_SHA)
        venv.create(env, with_pip=True)
        pip = [python, '-I', '-m', 'pip', '--isolated', '--disable-pip-version-check', 'install',
               '--no-input', '--no-cache-dir']
        subprocess.run([*pip, '--only-binary=:all:', '--index-url', PYTORCH,
                        'torch==2.11.0', 'torchaudio==2.11.0'], check=True, timeout=2700)
        subprocess.run([*pip, archive], check=True, timeout=600)
    fetch(WEIGHTS, model, WEIGHTS_SHA)
    configure(settings, python, model)
    (env / 'installed').touch()
