"""Fire, stove, barbecue fireball, workshop tool, slingshot, car horn and bathroom sound effects.
All signals are clamped <= 0.72 linear amplitude (<= -2.8 dBFS) to maintain clean spatial headroom.
"""
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from make_sounds import RATE, replaced  # noqa: E402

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


# 6. Lighter fluid squeeze ("fluid_squirt_1..3"), empty bottle squeeze ("fluid_empty_1..3") & release ("fluid_glug")
def _biquad_bp(samples: list[float], f_curve: list[float], q: float) -> list[float]:
    """Time-varying 2nd-order bandpass filter for resonant nozzle jet & Helmholtz bottle cavity synthesis."""
    out = [0.0] * len(samples)
    x1 = x2 = y1 = y2 = 0.0
    for i, x0 in enumerate(samples):
        fc = max(60.0, min(RATE * 0.42, f_curve[i]))
        w0 = 2.0 * math.pi * fc / RATE
        alpha = math.sin(w0) / (2.0 * q)
        b0 = alpha
        b2 = -alpha
        a0 = 1.0 + alpha
        a1 = -2.0 * math.cos(w0)
        a2 = 1.0 - alpha
        y0 = (b0 * x0 + b2 * x2 - a1 * y1 - a2 * y2) / a0
        out[i] = y0
        x2, x1 = x1, x0
        y2, y1 = y1, y0
    return out


def fluid_squirt(take: int) -> list[float]:
    """Pressurized squeeze of a liquid-filled plastic bottle: soft HDPE wall flex + swept narrow-orifice
    liquid stream formant ('pssshhwiiirt!') + subtle wet droplet breakup modulation."""
    frng = random.Random(74210 + take)
    dur = (0.42, 0.46, 0.39)[take % 3]
    n = int(RATE * dur)
    out = [0.0] * n

    # 1. Soft liquid-backed polyethylene wall flex & dull hydraulic thump at squeeze onset:
    base_thump = 128.0 + 11.0 * take
    for i in range(min(int(0.085 * RATE), n)):
        t = i / RATE
        env = math.sin(math.pi * min(1.0, t / 0.012)) if t < 0.006 else math.exp(-(t - 0.006) * 42.0)
        out[i] += 0.24 * env * math.sin(2.0 * math.pi * (base_thump - 38.0 * t) * t)

    # 1-2 tiny plastic grip micro-creases as fingers indent the bottle wall:
    for ct, cf, camp in ((0.008 + 0.004 * take, 980.0 + 130.0 * take, 0.14), (0.026 + 0.005 * take, 1420.0, 0.10)):
        i0 = int(ct * RATE)
        for k in range(min(int(0.011 * RATE), n - i0)):
            tk = k / RATE
            c_env = math.exp(-tk * 360.0)
            out[i0 + k] += camp * c_env * (math.sin(2.0 * math.pi * cf * tk) + 0.5 * frng.uniform(-1.0, 1.0))

    # 2. Swept narrow-nozzle liquid jet ('psshhwiirt') with wet splatter envelope:
    noise = [frng.uniform(-1.0, 1.0) for _ in range(n)]
    f_jet = []
    f_sheen = []
    f_peak = 2550.0 + 210.0 * take
    for i in range(n):
        u = i / max(1, n - 1)
        arc = math.sin(math.pi * min(1.0, u ** 0.72))
        f_jet.append(1250.0 + (f_peak - 1250.0) * arc)
        f_sheen.append(3900.0 + 1450.0 * arc)
    jet_band = _biquad_bp(noise, f_jet, 2.6)
    sheen_band = _biquad_bp(noise, f_sheen, 3.4)

    mod_hz = 31.0 + 5.5 * take
    for i in range(n):
        t = i / RATE
        attack = min(1.0, max(0.0, (t - 0.010) / 0.026))
        release = min(1.0, (n - i) / (0.075 * RATE))
        env = attack * release
        splatter = 0.80 + 0.20 * math.sin(2.0 * math.pi * mod_hz * t + take)
        out[i] += env * splatter * (0.62 * jet_band[i] + 0.34 * sheen_band[i])

    # 3. Embedded wet liquid stream micro-gluglets so it reads unmistakably as liquid, not dry air:
    for _ in range(5):
        i0 = frng.randint(int(0.05 * RATE), n - int(0.05 * RATE))
        f0 = frng.uniform(520.0, 980.0)
        span = int(0.020 * RATE)
        for k in range(min(span, n - i0)):
            tk = k / RATE
            genv = math.sin(math.pi * k / span)
            out[i0 + k] += 0.11 * genv * math.sin(2.0 * math.pi * (f0 + 620.0 * tk) * tk)

    return clamp_peak(out, 0.60)


def fluid_empty(take: int) -> list[float]:
    """Squeezing an EMPTY plastic lighter-fluid bottle: hollow HDPE plastic crinkle/buckle pops +
    rising Helmholtz bottle-cavity dry air puff ('khh-pffft!') through the tiny squirt nozzle."""
    frng = random.Random(74220 + take)
    dur = (0.40, 0.44, 0.37)[take % 3]
    n = int(RATE * dur)
    out = [0.0] * n

    # 1. Hollow polyethylene wall crinkle & snap-buckle transients (asymmetric dent pops + slight rebound):
    buckle_events = [
        (0.004, 460.0 + 35.0 * take, 2150.0, 0.42),
        (0.024 + 0.005 * take, 540.0, 2680.0, 0.34),
        (0.058 + 0.007 * take, 620.0, 1920.0, 0.26),
        (0.105 + 0.008 * take, 580.0, 2420.0, 0.19),
        (dur - 0.095, 490.0, 1780.0, 0.22),   # hollow plastic wall spring-back crinkle
    ]
    for t0, f_body, f_crink, amp in buckle_events:
        i0 = int(t0 * RATE)
        span = int(0.022 * RATE)
        for k in range(min(span, max(0, n - i0))):
            tk = k / RATE
            body_env = math.exp(-tk * 175.0)
            crink_env = math.exp(-tk * 430.0)
            body = math.sin(2.0 * math.pi * (f_body - 90.0 * tk) * tk)
            crink = math.sin(2.0 * math.pi * (f_crink + 320.0 * tk) * tk) + 0.75 * frng.uniform(-1.0, 1.0)
            out[i0 + k] += amp * (0.58 * body_env * body + 0.48 * crink_env * crink)

    # 2. Helmholtz hollow-bottle air cavity resonance (215 -> 355 Hz as bottle volume crushes)
    #    + dry turbulent air puff ('pffft') out the narrow plastic orifice:
    noise = [frng.uniform(-1.0, 1.0) for _ in range(n)]
    f_cavity = []
    f_nozzle = []
    for i in range(n):
        t = i / RATE
        crush = min(1.0, t / 0.19)
        f_cavity.append(215.0 + (135.0 + 18.0 * take) * crush)
        f_nozzle.append(1050.0 + (780.0 + 90.0 * take) * math.sin(math.pi * min(1.0, t / 0.23)))
    cavity_air = _biquad_bp(noise, f_cavity, 4.2)
    nozzle_puff = _biquad_bp(noise, f_nozzle, 1.9)

    for i in range(n):
        t = i / RATE
        # Air puff peaks quickly while walls collapse, then dies out once the bottle is squashed flat!
        puff_env = min(1.0, max(0.0, (t - 0.008) / 0.022)) * math.exp(-max(0.0, t - 0.045) * 9.8)
        out[i] += puff_env * (0.78 * cavity_air[i] + 0.56 * nozzle_puff[i])

    return clamp_peak(out, 0.60)


def fluid_glug() -> list[float]:
    """Soft plastic wall rebound + inward air suck-back bubble when releasing a half-full squeeze bottle."""
    frng = random.Random(74230)
    n = int(RATE * 0.24)
    out = [0.0] * n
    noise = [frng.uniform(-1.0, 1.0) for _ in range(n)]
    suck = _biquad_bp(noise, [980.0 - 420.0 * (i / n) for i in range(n)], 2.8)
    for i in range(n):
        t = i / RATE
        env = min(1.0, t / 0.018) * math.exp(-t * 14.0)
        out[i] += 0.24 * env * suck[i]
    for t0, f0, amp in ((0.032, 260.0, 0.24), (0.098, 320.0, 0.19)):
        i0 = int(t0 * RATE)
        span = int(0.042 * RATE)
        for k in range(min(span, n - i0)):
            tk = k / RATE
            env = math.sin(math.pi * k / span)
            out[i0 + k] += amp * env * math.sin(2.0 * math.pi * (f0 + 480.0 * tk) * tk)
    return clamp_peak(out, 0.48)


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


replaced('stove_tick.wav', piezo_click(False))
replaced('lighter_click.wav', piezo_click(True))
replaced('stove_ignite.wav', stove_ignite())
replaced('stove_burn.wav', filtered_loop(0.76, 0.36))
replaced('hood_fan.wav', filtered_loop(0.84, 0.32, 120.0))
replaced('hand_sizzle.wav', hand_sizzle())
replaced('water_boil.wav', water_boil())
for _take_i in range(1, 4):
    replaced(f'fluid_squirt_{_take_i}.wav', fluid_squirt(_take_i - 1))
    replaced(f'fluid_empty_{_take_i}.wav', fluid_empty(_take_i - 1))
replaced('fluid_glug.wav', fluid_glug())
replaced('fire_crackle.wav', fire_crackle())
replaced('fireball_boom.wav', fireball_boom())
replaced('drill_whir.wav', drill_whir())
replaced('car_horn.wav', car_horn())
replaced('slingshot_twang.wav', slingshot_twang())
replaced('revolver_shot.wav', revolver_shot())
replaced('soap_slip.wav', soap_slip())
replaced('spray_mist.wav', spray_mist())
replaced('blender_run.wav', filtered_loop(0.65, 0.40, 180.0))
replaced('dishwasher_run.wav', filtered_loop(0.86, 0.34, 60.0))
