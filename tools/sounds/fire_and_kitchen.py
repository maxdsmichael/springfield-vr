"""Fire, stove, barbecue fireball, workshop tool, slingshot, car horn and bathroom sound effects.
All signals are clamped <= 0.72 linear amplitude (<= -2.8 dBFS) to maintain clean spatial headroom.
"""
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from make_sounds import RATE, replaced, write  # noqa: E402

rng = random.Random(74202)


def clamp_peak(samples: list[float], limit: float = 0.70) -> list[float]:
    peak = max((abs(s) for s in samples), default=0.0)
    if peak > limit and peak > 0.0:
        scale = limit / peak
        return [s * scale for s in samples]
    return samples


# 1. Piezo spark tick ("stove_tick", "lighter_click")
def piezo_click(double_spark: bool) -> list[float]:
    n = int(RATE * (0.14 if double_spark else 0.06))
    out = [0.0] * n
    times = (0.0, 0.055) if double_spark else (0.0,)
    for t0 in times:
        i0 = int(t0 * RATE)
        for i in range(min(int(RATE * 0.035), n - i0)):
            t = i / RATE
            env = math.exp(-t * 210.0)
            snap = math.sin(2 * math.pi * 2950 * t) + 0.6 * math.sin(2 * math.pi * 4300 * t) + 0.7 * rng.uniform(-1, 1)
            out[i0 + i] += 0.34 * env * snap
    return clamp_peak(out, 0.66)


# 2. Gas burner ignition ("stove_ignite"): 2 rapid piezo ticks -> warm low-mid gas WHOOSH
def stove_ignite() -> list[float]:
    n = int(RATE * 0.52)
    out = [0.0] * n
    for t0 in (0.0, 0.065):
        i0 = int(t0 * RATE)
        for i in range(int(RATE * 0.025)):
            t = i / RATE
            out[i0 + i] += 0.36 * math.exp(-t * 240.0) * (math.sin(2 * math.pi * 3100 * t) + rng.uniform(-0.8, 0.8))
    lp = 0.0
    w0 = int(0.11 * RATE)
    for i in range(w0, n):
        t = (i - w0) / RATE
        env = min(1.0, t / 0.035) * math.exp(-t * 7.5)
        lp = 0.80 * lp + 0.20 * rng.uniform(-1.0, 1.0)
        thump = 0.45 * math.sin(2 * math.pi * (115.0 - 35.0 * min(t, 0.3)) * t) * math.exp(-t * 12.0)
        out[i] += 0.62 * env * (lp + thump)
    return clamp_peak(out, 0.68)


# 3. Seamless gas burner flame loop ("stove_burn") & range hood blower ("hood_fan")
def filtered_loop(alpha: float, amp: float, hum_hz: float = 0.0) -> list[float]:
    n = RATE  # 1.0 s loop
    raw = [rng.uniform(-1.0, 1.0) for _ in range(n + 400)]
    lp = 0.0
    filt = []
    for x in raw:
        lp = alpha * lp + (1.0 - alpha) * x
        filt.append(lp)
    body = filt[400:]
    # Cross-fade tail to head over 400 samples so loop is seamless
    for i in range(400):
        w = i / 400.0
        body[i] = body[i] * w + filt[n + i] * (1.0 - w)
    if hum_hz > 0.0:
        for i in range(n):
            t = i / RATE
            body[i] += 0.14 * math.sin(2 * math.pi * hum_hz * t) + 0.06 * math.sin(4 * math.pi * hum_hz * t)
    return clamp_peak([s * amp for s in body], 0.55)


# 4. Hand sizzle ("hand_sizzle"): crisp pan/flame sizzle burst
def hand_sizzle() -> list[float]:
    n = int(RATE * 0.34)
    out = []
    hp_prev = 0.0
    for i in range(n):
        t = i / RATE
        env = min(1.0, t / 0.015) * math.exp(-t * 7.2)
        x = rng.uniform(-1.0, 1.0)
        hp = x - 0.55 * hp_prev
        hp_prev = x
        crackle = 1.6 if rng.random() < 0.08 else 0.7
        out.append(0.32 * env * hp * crackle)
    return clamp_peak(out, 0.62)


# 5. Simmering water boil ("water_boil"): gentle rolling bubbles
def water_boil() -> list[float]:
    n = int(RATE * 1.2)
    out = [0.0] * n
    for _ in range(44):
        i0 = rng.randint(0, n - int(0.05 * RATE))
        f0 = rng.uniform(280.0, 760.0)
        for i in range(int(0.038 * RATE)):
            t = i / RATE
            env = math.sin(math.pi * t / 0.038)
            out[i0 + i] += 0.18 * env * math.sin(2 * math.pi * (f0 + 420.0 * t) * t)
    return clamp_peak(out, 0.52)


# 6. Lighter fluid squirt ("fluid_squirt"): pressurized liquid stream hiss
def fluid_squirt() -> list[float]:
    n = int(RATE * 0.45)
    out = []
    bp = 0.0
    for i in range(n):
        t = i / RATE
        env = min(1.0, t / 0.02) * min(1.0, (n - i) / (0.06 * RATE))
        bp = 0.45 * bp + 0.55 * rng.uniform(-1.0, 1.0)
        out.append(0.34 * env * bp * (0.85 + 0.15 * math.sin(2 * math.pi * 24.0 * t)))
    return clamp_peak(out, 0.58)


# 7. Cozy crackling hearth / charcoal fire loop ("fire_crackle")
def fire_crackle() -> list[float]:
    base = filtered_loop(0.88, 0.35)
    for _ in range(18):
        i0 = rng.randint(200, len(base) - 700)
        amp = rng.uniform(0.18, 0.42)
        for i in range(500):
            t = i / RATE
            base[i0 + i] += amp * math.exp(-t * 160.0) * rng.uniform(-1.0, 1.0)
    return clamp_peak(base, 0.62)


# 8. Treehouse of Horror I Giant BBQ Mushroom Fireball ("fireball_boom" + "fireball_whoosh")!
def fireball_boom() -> list[float]:
    n = int(RATE * 2.15)
    out = []
    lp1, lp2 = 0.0, 0.0
    for i in range(n):
        t = i / RATE
        # Deep cinematic ignition WHOOMPH (68 Hz -> 34 Hz chest thump) + rolling turbulent fireball roar!
        punch = math.exp(-t * 4.8) * math.sin(2 * math.pi * (72.0 - 20.0 * min(t, 1.2)) * t)
        sub = 0.65 * math.exp(-t * 2.6) * math.sin(2 * math.pi * 41.0 * t)
        w = rng.uniform(-1.0, 1.0)
        lp1 = 0.86 * lp1 + 0.14 * w
        lp2 = 0.90 * lp2 + 0.10 * lp1
        roar_env = min(1.0, t / 0.04) * math.exp(-max(0.0, t - 0.18) * 1.65)
        flutter = 0.78 + 0.22 * math.sin(2 * math.pi * 11.5 * t)
        out.append(0.75 * punch + 0.55 * sub + 1.35 * roar_env * flutter * lp1 + 0.85 * roar_env * lp2)
    return clamp_peak(out, 0.70)


# 9. Cordless drill variable-speed motor loop ("drill_whir")
def drill_whir() -> list[float]:
    n = RATE
    out = []
    for i in range(n):
        t = i / RATE
        whine = (0.45 * math.sin(2 * math.pi * 240.0 * t)
                 + 0.28 * math.sin(2 * math.pi * 480.0 * t)
                 + 0.16 * math.sin(2 * math.pi * 960.0 * t)
                 + 0.12 * rng.uniform(-1.0, 1.0))
        out.append(0.42 * whine)
    return clamp_peak(out, 0.58)


# 10. Marge's 1980s station wagon dual-tone horn ("car_horn": F4 349.2 Hz + A4 440 Hz brass honk)
def car_horn() -> list[float]:
    n = int(RATE * 0.58)
    out = []
    for i in range(n):
        t = i / RATE
        env = min(1.0, t / 0.018) * min(1.0, (n - i) / (0.045 * RATE))
        s = 0.0
        for f in (349.23, 440.0):
            s += 0.5 * math.sin(2 * math.pi * f * t) + 0.28 * math.sin(4 * math.pi * f * t) + 0.14 * math.sin(6 * math.pi * f * t)
        out.append(0.38 * env * math.tanh(s * 1.3))
    return clamp_peak(out, 0.66)


# 11. Slingshot rubber stretch ("slingshot_stretch") & elastic release ("slingshot_twang")
def slingshot_twang() -> list[float]:
    n = int(RATE * 0.28)
    out = []
    for i in range(n):
        t = i / RATE
        env = min(1.0, t / 0.004) * math.exp(-t * 16.0)
        f = 185.0 + 140.0 * math.exp(-t * 28.0)
        out.append(0.55 * env * (math.sin(2 * math.pi * f * t) + 0.35 * math.sin(4 * math.pi * f * t)))
    return clamp_peak(out, 0.66)


# 12. Cartoon revolver pop/crack ("revolver_shot")
def revolver_shot() -> list[float]:
    n = int(RATE * 0.36)
    out = []
    lp = 0.0
    for i in range(n):
        t = i / RATE
        crack = math.exp(-t * 95.0) * rng.uniform(-1.0, 1.0)
        thump = math.exp(-t * 26.0) * math.sin(2 * math.pi * (160.0 - 70.0 * min(t, 0.2)) * t)
        lp = 0.72 * lp + 0.28 * rng.uniform(-1.0, 1.0)
        tail = math.exp(-t * 11.0) * lp
        out.append(0.68 * crack + 0.55 * thump + 0.35 * tail)
    return clamp_peak(out, 0.69)


# 13. Slippery wet soap bar fwoop ("soap_slip"), perfume/hairspray mist ("spray_mist"), blender & dishwasher
def soap_slip() -> list[float]:
    n = int(RATE * 0.24)
    out = []
    for i in range(n):
        t = i / RATE
        env = math.sin(math.pi * min(1.0, t / 0.24))
        f = 320.0 + 980.0 * (t / 0.24) ** 1.4
        out.append(0.46 * env * math.sin(2 * math.pi * f * t))
    return clamp_peak(out, 0.62)


def spray_mist() -> list[float]:
    n = int(RATE * 0.26)
    out = []
    prev = 0.0
    for i in range(n):
        t = i / RATE
        env = min(1.0, t / 0.012) * math.exp(-t * 9.5)
        x = rng.uniform(-1.0, 1.0)
        hp = x - 0.65 * prev
        prev = x
        out.append(0.32 * env * hp)
    return clamp_peak(out, 0.58)


write('stove_tick.wav', piezo_click(False))
replaced('lighter_click.wav', piezo_click(True))
write('stove_ignite.wav', stove_ignite())
replaced('stove_burn.wav', filtered_loop(0.76, 0.36))
replaced('hood_fan.wav', filtered_loop(0.84, 0.32, 120.0))
write('hand_sizzle.wav', hand_sizzle())
replaced('water_boil.wav', water_boil())
write('fluid_squirt.wav', fluid_squirt())
replaced('fire_crackle.wav', fire_crackle())
write('fireball_boom.wav', fireball_boom())
replaced('drill_whir.wav', drill_whir())
write('car_horn.wav', car_horn())
write('slingshot_twang.wav', slingshot_twang())
write('revolver_shot.wav', revolver_shot())
write('soap_slip.wav', soap_slip())
write('spray_mist.wav', spray_mist())
replaced('blender_run.wav', filtered_loop(0.65, 0.40, 180.0))
replaced('dishwasher_run.wav', filtered_loop(0.86, 0.34, 60.0))
