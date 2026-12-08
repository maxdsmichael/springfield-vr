"""The rubber duck's squeezes, cut from a real recording: "ruber duck big 1" by ermfilm on Freesound
(https://freesound.org/people/ermfilm/sounds/130014/, CC BY 4.0; credited in godot/sounds/CREDITS.md).

The recording is 18 seconds of one rubber duck squeezed fifteen times, with quiet between. Each squeeze
becomes its own take, duck_squeak.ogg then duck_squeak_take2.ogg ... duck_squeak_take15.ogg, and
Sounds.play picks one at random each time the duck is squeezed. Each is cut 15 ms before its squeeze
starts and faded out over its last 40 ms, and set to the same peak as the house's other squeaks.

    python tools/duck_takes.py <the recording: Freesound's preview 130014_1795380-hq.ogg, or the original>

Needs ffmpeg on the PATH. The cut points were found with ffmpeg's silencedetect at -35 dB, 80 ms.
"""
import subprocess
import sys
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / 'godot' / 'sounds'
PEAK_DB = -9.0          # the old made-up squeaks peaked at -8.8 dBFS
LEAD, FADE = 0.015, 0.04
# Where each squeeze starts and ends in the recording, in seconds.
SQUEEZES = [(0.238, 0.631), (0.999, 1.969), (2.421, 3.305), (3.886, 4.094), (4.263, 4.841),
            (5.350, 6.196), (6.596, 7.555), (8.403, 9.395), (9.890, 10.542), (11.262, 12.160),
            (12.847, 14.105), (14.538, 14.802), (15.251, 15.884), (16.254, 16.920), (17.144, 18.107)]


def peak_db(source: str, start: float, length: float) -> float:
    out = subprocess.run(['ffmpeg', '-hide_banner', '-ss', str(start), '-t', str(length), '-i', source,
                          '-af', 'volumedetect', '-f', 'null', '-'], capture_output=True, text=True).stderr
    return float(out.split('max_volume:')[1].split('dB')[0])


def main(source: str) -> None:
    assert Path(source).is_file(), source
    for i, (a, b) in enumerate(SQUEEZES):
        start, length = a - LEAD, b - a + LEAD
        gain = PEAK_DB - peak_db(source, start, length)
        name = 'duck_squeak.ogg' if i == 0 else f'duck_squeak_take{i + 1}.ogg'
        subprocess.run(['ffmpeg', '-hide_banner', '-loglevel', 'error', '-y', '-ss', str(start), '-t', str(length),
                        '-i', source, '-af', f'afade=t=in:d=0.005,afade=t=out:st={length - FADE:.3f}:d={FADE},volume={gain:.2f}dB',
                        '-ac', '1', '-ar', '48000', '-c:a', 'libvorbis', '-q:a', '6', str(OUT / name)], check=True)
        print(name, f'{length:.2f} s', f'{gain:+.1f} dB')


if __name__ == '__main__':
    main(sys.argv[1])
