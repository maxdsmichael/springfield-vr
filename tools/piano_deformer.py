"""Optional, isolated setup worker. No torch import in the game or the normal installer.

Uses Meta's separately installed DeFormer 1.0 (Or Tal and Yossi Adi, CC BY-NC 4.0).
https://github.com/facebookresearch/DeFormer and https://huggingface.co/facebook/DeFormer
https://creativecommons.org/licenses/by-nc/4.0/
Only the inference batch sizes and the choice of decoder outputs change.
"""
import dataclasses
import hashlib
from pathlib import Path
import sys

# Published in facebook/DeFormer/checksums.sha256. Never load an arbitrary pickle.
MODELS = {
    'b29e871046261030f0d8a589d7d5f6db57b5779897cd9c0c4ede0c9f18dd2718': 'S',
    '71e7349625f591af13ecfb2a6dee3411f80609be7066bb278826ef0952d6f7ae': 'M',
}


def digest(path):
    h = hashlib.sha256()
    with path.open('rb') as f:
        for block in iter(lambda: f.read(1024 * 1024), b''):
            h.update(block)
    return h.hexdigest()


def limit_batch(layer, rows, flatten=False):
    """Split independent rows only. An attention row always keeps all its time or frequency tokens."""
    import torch
    forward = layer.forward

    def smaller(x, *skips):
        data = x.reshape(-1, x.size(-1)) if flatten else x
        result = torch.empty_like(data, memory_format=torch.contiguous_format)
        for first in range(0, len(data), rows):
            part = slice(first, first + rows)
            result[part] = forward(data[part], *(s[part] for s in skips))
        return result.view_as(x)

    layer.forward = smaller


def prepare(model):
    import torch
    from deformer.model.blocks import JointFusionLayer
    from deformer.model.layers import ResidualAttention, ResidualMLP

    # All twelve instruments interact in the bottleneck. Only after that can we
    # discard nine. Keep each of the three remaining instruments' own readout.
    names = ['vocals', 'piano', 'keys']
    indices = [model.cfg.sources.index(label) for label in names]
    model.bottleneck.register_forward_hook(lambda _m, _inputs, slots: slots[:, indices])
    head = model.upsamplers[-1]
    head.slots = torch.nn.ModuleList(head.slots[i] for i in indices)
    model.n_slots = len(names)
    model.cfg = dataclasses.replace(model.cfg, sources=names)
    for layer in model.modules():
        if isinstance(layer, ResidualAttention):
            limit_batch(layer, 8)
        elif isinstance(layer, ResidualMLP):
            limit_batch(layer, 16384, flatten=True)
        elif isinstance(layer, JointFusionLayer):
            limit_batch(layer, 1)


def run(checkpoint, folder, device):
    import torch
    import numpy as np
    import deformer

    if device == 'auto':
        if not (torch.cuda.is_available() and torch.cuda.is_bf16_supported()
                and torch.cuda.mem_get_info()[0] >= 8 * 1024**3):
            sys.exit('No suitable free GPU. Using the quick piano filter.')
        device = 'cuda'
    name = MODELS.get(digest(checkpoint))
    if not name:
        sys.exit('Unrecognized DeFormer checkpoint. Use the official S or M weights.')
    if device == 'cpu':
        torch.set_num_threads(min(6, torch.get_num_threads()))
    print(f'DeFormer-{name} on {device}. Separating the piano locally.', flush=True)
    model = deformer.load_model(checkpoint, device=device)
    prepare(model)
    audio = np.fromfile(folder / 'stereo.f32', '<f4').reshape(-1, 2).T
    with torch.inference_mode():
        stems = deformer.Separator(model).separate_tensor(torch.from_numpy(audio.copy()))
        vocals, piano, keys = stems.mean(dim=1).numpy()
    (piano + keys).astype('<f4').tofile(folder / 'case.f32')
    vocals.astype('<f4').tofile(folder / 'voices.f32')
    # A stock Python on the host might not have NumPy. The model environment does.
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    from array import array
    from piano_duet import harmony
    try:
        left = harmony(array('f', vocals.astype('<f4').tobytes()))
        (folder / 'shared.f32').write_bytes(left.tobytes())
    except (ValueError, MemoryError):
        print('Sharing the harmony between both seats.', flush=True)


if __name__ == '__main__':
    run(Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3])
