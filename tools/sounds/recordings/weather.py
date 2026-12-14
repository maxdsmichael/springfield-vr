"""Cut the shipped weather recordings from Freesound's high-quality Ogg previews.

    python tools/sounds/recordings/weather.py <source folder>

Name each input <Freesound ID>.ogg. The links and licences are in
godot/sounds/CREDITS.md. Players do not need these sources or FFmpeg.
"""
import argparse
from pathlib import Path
import subprocess

if __package__:
    from .prepare import RATE, SOUNDS
else:
    from prepare import RATE, SOUNDS


# Name, source ID, in/out in seconds, channels, gain in dB, loop overlap, EQ.
# Keep the outdoor stereo image. A source you can walk around is mono.
BEDS = [
    ('rain_open', 451153, 38, 137, 2, 5, 4, 'highpass=f=54,treble=g=-2:f=4200'),
    ('rain_storm', 321172, 2, 85, 2, 2, 4, 'highpass=f=42'),
    ('rain_leaves', 874301, 71, 149, 1, 12.8, 3, 'highpass=f=150,treble=g=-2:f=6000'),
    ('rain_wood', 767876, 144, 231, 1, 3.7, 4, 'highpass=f=110'),
    ('rain_glass', 869845, 4, 85, 1, 15.2, 3, 'highpass=f=145,treble=g=3:f=2300'),
    ('rain_nylon', 871123, 27.5, 119.5, 1, 24.5, 4, 'highpass=f=85,treble=g=-2:f=4200'),
    ('rain_gutter', 672718, 1, 40, 1, 4.3, 2, 'highpass=f=80,treble=g=-3:f=5400'),
    ('wind_leaves', 207244, 1, 60, 2, -5, 4, 'highpass=f=65'),
    ('wind_winter', 454213, 12, 104, 2, 26.1, 5, 'highpass=f=55'),
    ('suburb_day', 149934, 6, 102, 2, 35.4, 4, 'highpass=f=100'),
    ('crickets', 522298, 57, 145, 2, 3.1, 3, 'highpass=f=115'),
]

# A single sound has a short fade at each end. Thunder keeps its long decay.
# Name, source ID, in/out, channels, gain, tail in seconds, EQ.
CUES = [
    ('rain_drip_1', 683783, 4.69, 5.00, 1, 35, .07, 'highpass=f=135'),
    ('rain_drip_2', 683783, 6.05, 6.39, 1, 35, .07, 'highpass=f=135'),
    ('rain_drip_3', 683783, 12.32, 12.59, 1, 35, .08, 'highpass=f=135'),
    ('umbrella_open', 870210, 0, .6, 1, -2, .05, 'highpass=f=65'),
    ('umbrella_close', 708341, .28, .95, 1, 5, .07, 'highpass=f=65'),
    ('thunder_near_1', 321654, .39, 7.7, 1, -7, .8, 'highpass=f=32'),
    ('thunder_near_2', 243778, .87, 9.1, 2, -7, 1.3, 'highpass=f=32'),
    ('thunder_far_1', 347562, .46, 16.1, 2, -4, 1.5, 'highpass=f=32'),
    ('thunder_far_2', 581125, 3.75, 12, 2, -6, 1.8, 'highpass=f=32,lowpass=f=1700'),
    ('birds_1', 572420, .25, 4.15, 1, -10, .2, 'highpass=f=650'),
    ('birds_2', 737543, .2, 4.12, 1, -11, .25, 'highpass=f=650'),
    ('birds_3', 862816, 8.6, 12.8, 1, -3, .25, 'highpass=f=650'),
]


# These 103 ms hits come from either side of the long umbrella loop. Ship
# the short transients as mono PCM so a busy canopy never starts a decoder.
TAPS = [
    (136.6100, 9.0), (10.6950, 11.1), (15.1600, 10.3), (141.1250, 10.4),
    (8.7525, 10.7), (126.6275, 7.7), (138.5600, 11.6), (131.8075, 12.8),
]


def render_taps(inputs, output):
    for number, (start, gain) in enumerate(TAPS, 1):
        cut = (f'nylon_tap_{number}', 871123, start, start + 0.1025, 1, gain, 0.043,
               'highpass=f=165,treble=g=-1:f=5900')
        render(inputs, output, cut, False, pcm=True)


def loop_seam(overlap):
    # Move the head to the end and overlap it with the tail. Equal-power
    # fades keep a diffuse sound like rain from dipping at each join.
    n = round(overlap * RATE)
    return (f'asplit[head][body];'
            f'[head]atrim=end_sample={n}[first];'
            f'[body]atrim=start_sample={n},asetpts=PTS-STARTPTS[rest];'
            f'[rest][first]acrossfade=ns={n}:c1=qsin:c2=qsin')


def render(inputs, output, cut, loops, pcm=False, extension='ogg'):
    name, source, start, end, channels, gain, fade, eq = cut
    duration = end - start
    layout = 'mono' if channels == 1 else 'stereo'
    join = loop_seam(fade) if loops else f'afade=t=in:d=0.004,afade=t=out:st={duration - fade}:d={fade}'
    # Keep headroom when a sharp impact lands over several other sounds.
    trim = f'atrim=start_sample={round(start * RATE)}:end_sample={round(end * RATE)}'
    graph = (f'aresample={RATE},{trim},asetpts=PTS-STARTPTS,'
             f'aformat=channel_layouts={layout},{eq},{join},'
             f'volume={gain}dB,alimiter=limit=0.48:attack=2:release=35:level=0:latency=1')
    codec = ['-c:a', 'pcm_s16le'] if pcm else ['-c:a', 'libvorbis', '-q:a', '5']
    suffix = '.wav' if pcm else '.ogg'
    subprocess.run(['ffmpeg', '-v', 'error', '-y',
                    '-i', str(inputs / f'{source}.{extension}'), '-filter_complex', graph,
                    '-map_metadata', '-1', *codec, str(output / (name + suffix))], check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('sources', type=Path)
    parser.add_argument('--output', type=Path, default=SOUNDS)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    for cut in BEDS:
        render(args.sources, args.output, cut, True)
    for cut in CUES:
        render(args.sources, args.output, cut, False)
    render_taps(args.sources, args.output)


if __name__ == '__main__':
    main()
