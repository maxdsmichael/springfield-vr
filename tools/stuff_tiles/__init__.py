"""Draws the patterns of docs/materials.md: our own, made from numbers. No photographs.

Each file here holds one family and a table TILES: name -> function. A function gets a Sheet and returns

    height   metres, up from the surface. Its slopes are worked out from it, so draw it to size
    tone     -1 to 1: darker or lighter than the plain colour, 0 on average
    gloss    -1 to 1: duller or shinier than the stuff's own, 0 on average

A sheet repeats, so what runs off one side must come in at the other. Sheet has noise that does.
"""
import zlib

import numpy as np

SIZE = 1024


class Sheet:
    def __init__(self, name: str, size: tuple[float, float], n: int = SIZE):
        self.n, self.size = n, size                # texels, and metres along and across
        self.dice = np.random.default_rng(zlib.crc32(name.encode()))
        self.u, self.v = np.meshgrid((np.arange(n) + .5) / n, (np.arange(n) + .5) / n)      # 0 to 1, along and across
        self.x, self.y = self.u * size[0], self.v * size[1]                                 # the same in metres
        f = np.fft.fftfreq(n, 1 / n)
        self.fx, self.fy = np.meshgrid(f / size[0], f / size[1])                            # waves a metre

    def noise(self, along: float, across: float | None = None, rough: float = 1.6) -> np.ndarray:
        """Repeating noise with bumps about this long and this wide, in metres. -1 to 1, 0 on average.
        rough: how much finer detail rides on them. 1 is craggy, 3 is smooth."""
        across = across or along
        reach = np.hypot(self.fx * along, self.fy * across)
        spectrum = np.fft.fft2(self.dice.standard_normal((self.n, self.n)))
        out = np.fft.ifft2(spectrum * reach / (1 + reach ** (1 + rough * 1.5))).real
        return np.clip(out / (out.std() * 3), -1, 1)

    def soft(self, picture: np.ndarray, metres: float, across: float | None = None) -> np.ndarray:
        """Blurred, round the edges of the sheet too."""
        across = metres if across is None else across
        bell = np.exp(-2 * np.pi ** 2 * ((self.fx * metres) ** 2 + (self.fy * across) ** 2))
        return np.fft.ifft2(np.fft.fft2(picture) * bell).real

    def scatter(self, count: int, draw) -> np.ndarray:
        """Adds up `count` marks. draw(dx, dy, dice) gets metres from the mark's middle, near it only through its own falloff."""
        out = np.zeros((self.n, self.n))
        for _ in range(count):
            cx, cy = self.dice.random(2) * self.size
            dx = (self.x - cx + self.size[0] / 2) % self.size[0] - self.size[0] / 2
            dy = (self.y - cy + self.size[1] / 2) % self.size[1] - self.size[1] / 2
            out += draw(dx, dy, self.dice)
        return out

    def slopes(self, height: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
        step = np.array(self.size) / self.n
        return ((np.roll(height, -1, 1) - np.roll(height, 1, 1)) / (2 * step[0]),
                (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / (2 * step[1]))


def even(picture: np.ndarray) -> np.ndarray:
    """0 on average, and within -1 to 1."""
    picture = picture - picture.mean()
    return picture / max(np.abs(picture).max(), 1e-9)


def step(low: float, high: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def every() -> dict:
    from . import cloth, mineral, metal, wood
    return {**wood.TILES, **cloth.TILES, **mineral.TILES, **metal.TILES}
