"""효과음·환경음 만들기 — 레이더스 오브 더스크홀드.

묵직하고 어두운 판타지 느낌: 낮은 타격, 쇠 울림, 돌방의 짧은 울림.
대부분 수식으로 합성하고, 종·합창·하프·큰북이 들어가는 소리만 악기 음원을 쓴다.
실행: python3 tools/audio/make_sfx.py [이름...]
같은 이름에 _1, _2 … 가 붙은 파일은 게임이 무작위로 골라 튼다.
"""
import sys
import numpy as np
from lib import *

RNG = np.random.default_rng(20261202)
CELLO, BASS, TREM, HARP, TIMP, FAST, SLOW, CHOIR, OOHS, HORNS, BELL, TAIKO, REVCYM, SPACE, TUBA = \
    42, 43, 44, 46, 47, 48, 49, 52, 53, 60, 14, 116, 119, 91, 58


# ───────── 기본 재료 ─────────
def T(dur):
    return np.arange(int(dur * SR)) / SR


def nz(dur):
    return RNG.standard_normal(int(dur * SR))


def ad(dur, attack=0.003, decay=12.0, hold=0.0):
    """빠르게 올라와 서서히 줄어드는 음량 곡선. decay 가 클수록 짧다."""
    t = T(dur)
    e = np.minimum(1.0, t / max(attack, 1e-5))
    e *= np.exp(-decay * np.maximum(0.0, t - attack - hold))
    return e


def swell(dur, peak=0.6, power=2.0, fall=2.0):
    """천천히 부풀었다 꺼지는 곡선. peak: 가장 큰 지점(0~1)."""
    u = T(dur) / dur
    up = np.clip(u / peak, 0, 1) ** power
    down = np.clip((1 - u) / (1 - peak), 0, 1) ** fall
    return np.minimum(up, down)


def glide(dur, f0, f1, curve_pow=1.0):
    u = (T(dur) / dur) ** curve_pow
    return f0 * (f1 / f0) ** u


def osc(freq, kind="sine"):
    """freq: 샘플마다 주파수."""
    ph = np.cumsum(freq) / SR
    if kind == "sine":
        return np.sin(2 * np.pi * ph)
    if kind == "saw":
        return 2 * (ph % 1.0) - 1
    if kind == "square":
        return np.where((ph % 1.0) < 0.5, 1.0, -1.0)
    if kind == "tri":
        return 2 * np.abs(2 * (ph % 1.0) - 1) - 1
    raise ValueError(kind)


def tone(dur, f0, f1=None, kind="sine", curve_pow=1.0):
    return osc(glide(dur, f0, f1 or f0, curve_pow), kind)


def swept(dur, f0, f1, bw, f_mid=None, mid_at=0.4):
    """가운데 주파수가 움직이는 바람 소리(휘두르는 소리의 재료)."""
    nn = int(dur * SR)
    u = np.arange(nn) / nn
    if f_mid is None:
        f = f0 * (f1 / f0) ** u
    else:
        f = np.where(u < mid_at, f0 * (f_mid / f0) ** (u / mid_at), f_mid * (f1 / f_mid) ** ((u - mid_at) / (1 - mid_at)))
    z = RNG.standard_normal(nn) + 1j * RNG.standard_normal(nn)
    sos = signal.butter(2, bw / (SR / 2), output="sos")
    z = signal.sosfilt(sos, z)
    y = np.real(z * np.exp(2j * np.pi * np.cumsum(f) / SR))
    return y / (np.abs(y).max() + 1e-9)


def modal(dur, partials):
    """쇠·유리 울림. partials: [(주파수, 세기, 줄어드는 빠르기)]"""
    t = T(dur)
    y = np.zeros(len(t))
    for f, a, d in partials:
        y += a * np.sin(2 * np.pi * f * t + RNG.uniform(0, 6.28)) * np.exp(-d * t)
    return y


def thump(dur, f0, f1, decay, click=0.0):
    y = tone(dur, f0, f1, curve_pow=0.5) * ad(dur, 0.002, decay)
    if click:
        y += click * hp(nz(dur), 2000) * ad(dur, 0.0005, 400)
    return y


def grains(dur, rate, glen, f_lo, f_hi, decay=60.0, amp_var=0.7):
    """자잘한 알갱이(타닥·보글·잔돌). rate: 초당 개수."""
    nn = int(dur * SR)
    y = np.zeros(nn)
    k = RNG.poisson(rate * dur)
    for _ in range(k):
        at = RNG.integers(0, max(1, nn - int(glen * SR)))
        g = bp(nz(glen), f_lo, f_hi) * ad(glen, 0.0005, decay)
        y[at:at + len(g)] += g * (1 - amp_var * RNG.random())
    return y


def mixm(dur, parts):
    """parts: [(시작초, 소리)] → 모노."""
    nn = int(dur * SR)
    y = np.zeros(nn)
    for at, p in parts:
        if p.ndim == 2:
            p = p.mean(axis=1)
        i = int(at * SR)
        k = min(len(p), nn - i)
        if k > 0:
            y[i:i + k] += p[:k]
    return y


def room(x, wet=0.25, rt60=1.1, tail=None, bright=0.5):
    """돌방의 짧은 울림을 입힌다 (모노로 돌려준다)."""
    y = reverb(x, wet=wet, rt60=rt60, predelay=0.012, bright=bright, seed=11, send_hp=200).mean(axis=1)
    keep = len(x) + int((tail if tail is not None else rt60 * 0.8) * SR)
    return y[:keep]


def hall(x, wet=0.5, rt60=3.5, tail=None):
    """큰 방 울림 (스테레오)."""
    y = reverb(x, wet=wet, rt60=rt60, bright=0.4)
    keep = len(stereo(x)) + int((tail if tail is not None else rt60 * 0.7) * SR)
    return y[:keep]


def fin(x, peak=0.8, fade=0.03, trim_db=-58):
    """끝 다듬기: 조용한 꼬리 자르고, 끝을 부드럽게, 최대 크기 맞춤."""
    x = np.asarray(x, dtype=np.float64)
    m = np.abs(x) if x.ndim == 1 else np.abs(x).max(axis=1)
    thr = m.max() * db(trim_db)
    idx = np.nonzero(m > thr)[0]
    if len(idx):
        x = x[: min(len(x), idx[-1] + int(0.02 * SR))]
    f = min(len(x), int(fade * SR))
    w = np.linspace(1, 0, f) ** 2
    if x.ndim == 1:
        x[-f:] *= w
    else:
        x[-f:] *= w[:, None]
    return x / (np.abs(x).max() + 1e-9) * peak


def sat(x, drive=2.0):
    return np.tanh(x * drive) / np.tanh(drive)


def sf(program, notes, dur, lvl=-18, tail=3.0):
    return level(play(program, notes, dur, tail=tail), lvl)


S = {}     # 이름 → 만드는 함수(번호) → 소리


def sound(name, count=1):
    def deco(fn):
        S[name] = (fn, count)
        return fn
    return deco


# ───────── 전투 ─────────
@sound("swing", 3)
def _swing(i):
    f = [(700, 2600, 1000), (600, 2200, 900), (800, 3000, 1200)][i]
    y = swept(0.26, f[0], f[2], 900, f_mid=f[1], mid_at=0.45) * swell(0.26, 0.42, 2.2, 1.6)
    y += 0.08 * bp(nz(0.26), 4000, 8000) * swell(0.26, 0.45, 3.0, 2.5)
    return fin(room(y, 0.12, 0.6), 0.6)


@sound("swing_heavy", 2)
def _swing_heavy(i):
    f = [(280, 1500, 420), (240, 1250, 360)][i]
    y = swept(0.42, f[0], f[2], 600, f_mid=f[1], mid_at=0.5) * swell(0.42, 0.48, 2.4, 1.8)
    y += 0.28 * tone(0.42, 150, 85) * swell(0.42, 0.5, 2.0, 2.0)
    y += 0.07 * bp(nz(0.42), 3500, 7000) * swell(0.42, 0.5, 3.0, 2.5)
    return fin(room(y, 0.15, 0.7), 0.72)


def _hit_core(i, big):
    dur = 0.32 if big else 0.2
    f0 = (150 if big else 185) * (1 + 0.08 * (i - 1))
    y = (0.8 if big else 0.7) * thump(dur, f0, f0 * 0.42, 24 if big else 34, click=0.6)
    y += 0.7 * bp(nz(dur), 500, 2400) * ad(dur, 0.001, 55 if big else 80)                 # 살 치는 소리
    y += 0.5 * lp(nz(dur), 1100) * ad(dur, 0.004, 30) * (0.6 + 0.4 * np.sin(2 * np.pi * 43 * T(dur)))   # 질척한 느낌
    y += 0.22 * modal(dur, [(2350 + 180 * i, 1.0, 60), (3720 + 90 * i, 0.7, 75), (5100, 0.4, 90)])     # 날 끝 쇳소리
    if big:
        y += 0.9 * bp(nz(dur), 180, 900) * ad(dur, 0.002, 20)
    return sat(y, 1.6)


@sound("hit", 3)
def _hit(i):
    return fin(room(_hit_core(i, False), 0.16, 0.6), 0.85)


@sound("hit_heavy", 2)
def _hit_heavy(i):
    return fin(room(_hit_core(i, True), 0.2, 0.8), 0.88)


@sound("crit")
def _crit(i):
    y = mixm(0.9, [(0, _hit_core(1, True)),
                   (0.0, 0.5 * modal(0.8, [(3140, 1, 9), (4420, .8, 11), (5930, .6, 13), (7310, .4, 16), (9100, .25, 20)]) * ad(0.8, 0.001, 2)),
                   (0.0, 0.3 * thump(0.5, 95, 42, 12))])
    return fin(room(y, 0.25, 1.0), 0.9)


@sound("kill")
def _kill(i):
    y = mixm(1.1, [(0, 0.65 * thump(0.4, 130, 52, 18, click=0.4)),
                   (0.0, 0.8 * bp(nz(0.3), 200, 1200) * ad(0.3, 0.002, 20)),
                   (0.06, 0.5 * swept(0.8, 500, 3200, 500) * swell(0.8, 0.35, 1.5, 2.2)),      # 영혼이 빠져나가는 바람
                   (0.1, 0.18 * modal(0.9, [(1320, 1, 5), (1980, .6, 6), (2640, .35, 8)]) * swell(0.9, 0.15, 1.0, 1.5))])
    return fin(room(y, 0.3, 1.4), 0.8)


@sound("block")
def _block(i):
    y = modal(0.5, [(520, 1, 14), (1310, .9, 16), (2140, .7, 20), (3350, .5, 26), (4720, .35, 34)]) * ad(0.5, 0.0005, 1)
    y += 0.6 * hp(nz(0.5), 1500) * ad(0.5, 0.0005, 120) + 0.5 * thump(0.5, 160, 70, 30)
    return fin(room(y, 0.2, 0.9), 0.8)


@sound("perfect")
def _perfect(i):
    y = modal(1.1, [(1240, 1, 5), (1860, .85, 6), (2790, .65, 7.5), (3720, .4, 9), (5210, .25, 12), (640, .5, 12)]) * ad(1.1, 0.0005, 0.5)
    y += 0.7 * hp(nz(1.1), 2500) * ad(1.1, 0.0005, 110)
    return fin(room(y, 0.3, 1.3), 0.82)


@sound("hurt", 2)
def _hurt(i):
    dur = 0.34
    f = 170 - 16 * i
    y = 0.75 * thump(dur, f, f * 0.45, 22, click=0.3)
    y += 0.9 * bp(nz(dur), 160, 1200) * ad(dur, 0.003, 24)                                       # 가죽·천
    g = lp(bp(tone(dur, 170 - 20 * i, 105, "saw"), 350, 1100), 1400) * ad(dur, 0.02, 14) * (0.7 + 0.3 * np.sin(2 * np.pi * 31 * T(dur)))
    y += 0.4 * g                                                                           # 낮게 끊기는 숨
    return fin(room(sat(y, 1.5), 0.18, 0.7), 0.85)


@sound("death")
def _death(i):
    y = mixm(2.6, [(0, 0.7 * thump(1.4, 84, 34, 3.6, click=0.3)),
                   (0, 0.8 * bp(nz(0.6), 120, 900) * ad(0.6, 0.004, 8)),
                   (0.05, 0.35 * lp(tone(1.8, 210, 62, "saw"), 700) * swell(1.8, 0.1, 1, 1.6)),
                   (0.1, 0.4 * swept(2.2, 1800, 250, 300) * swell(2.2, 0.2, 1.2, 2.0))])
    return fin(hall(sat(y, 1.4), 0.5, 2.8, tail=2.0), 0.9, fade=0.4)


@sound("dash")
def _dash(i):
    y = swept(0.32, 450, 3800, 1100, f_mid=2200, mid_at=0.3) * swell(0.32, 0.3, 1.6, 1.8)
    y *= 0.75 + 0.25 * np.sin(2 * np.pi * 34 * T(0.32))                                    # 옷자락 펄럭임
    y += 0.3 * tone(0.32, 140, 70) * swell(0.32, 0.25, 1.5, 2.0)
    return fin(room(y, 0.12, 0.6), 0.66)


@sound("shout")
def _shout(i):
    horn = sf(HORNS, [(0.0, 0.7, "D3", 110), (0.0, 0.7, "A3", 104), (0.0, 0.7, "D2", 100)], 0.9, -16, tail=1.0)
    drum = sf(TAIKO, [(0.0, 1.0, "D2", 110)], 0.9, -17, tail=1.0)
    y = mixm(1.4, [(0, horn), (0, lp(drum, 700)),
                   (0, 0.05 * lp(tone(0.8, 92, 74, "saw"), 600) * swell(0.8, 0.2, 1, 1.5))])
    return fin(room(y, 0.3, 1.3), 0.82)


@sound("wave")
def _wave(i):
    y = swept(0.5, 1400, 420, 500) * swell(0.5, 0.2, 1.3, 1.6)
    y += 0.4 * (tone(0.5, 940, 300) + tone(0.5, 951, 306)) * 0.5 * ad(0.5, 0.01, 7)
    y += 0.25 * tone(0.5, 150, 80) * ad(0.5, 0.01, 8)
    return fin(room(y, 0.25, 1.0), 0.7)


@sound("slam")
def _slam(i):
    drum = sf(TAIKO, [(0.0, 1.2, "G2", 120)], 1.0, -19, tail=1.0)
    y = mixm(1.5, [(0, 0.5 * thump(0.8, 115, 46, 9, click=0.6)),
                   (0, lp(drum, 1500)),
                   (0, 1.5 * bp(nz(0.5), 140, 1500) * ad(0.5, 0.002, 11)),
                   (0.03, 0.9 * grains(0.7, 70, 0.03, 300, 2500, 120) * ad(0.7, 0.01, 5))])  # 부서진 돌
    return fin(room(sat(y, 1.6), 0.3, 1.4), 0.95)


@sound("empower")
def _empower(i):
    t = T(0.6)
    y = 0.5 * (tone(0.6, 520, 1040) + 0.6 * tone(0.6, 780, 1560) + 0.3 * tone(0.6, 1040, 2080)) * swell(0.6, 0.55, 1.4, 1.5)
    y += 0.35 * grains(0.6, 40, 0.05, 3000, 9000, 70) * swell(0.6, 0.6, 1.5, 1.2)
    y += 0.2 * tone(0.6, 120, 240) * swell(0.6, 0.5, 1.5, 2.0)
    return fin(room(y, 0.3, 1.2), 0.62)


@sound("awaken")
def _awaken(i):
    rev = sf(REVCYM, [(0.0, 1.0, "C4", 100)], 1.0, -22, tail=0.5)
    ch = sf(CHOIR, [(0.75, 1.2, "D4", 100), (0.75, 1.2, "A4", 96), (0.75, 1.2, "D5", 90)], 2.0, -18, tail=1.5)
    dr = sf(TAIKO, [(0.95, 1.0, "D2", 118)], 2.0, -16, tail=1.0)
    rise = 0.5 * tone(1.0, 70, 300) * swell(1.0, 0.95, 2.0, 0.5)
    y = mix([stereo(mixm(2.6, [(0, rise), (0.95, 0.9 * thump(0.7, 80, 30, 6))])), rev, ch, lp(dr, 700)])
    return fin(hall(y, 0.4, 2.2, tail=1.4), 0.9, fade=0.3)


# ───────── 물건·돈 ─────────
def _coin_clink(base, dur=0.22):
    return modal(dur, [(base, 1, 30), (base * 1.59, .8, 34), (base * 2.41, .6, 40), (base * 3.33, .35, 50)]) + \
        0.3 * hp(nz(dur), 5000) * ad(dur, 0.0003, 300)


@sound("coin", 2)
def _coin(i):
    b = [2650, 2950][i]
    y = mixm(0.4, [(0, _coin_clink(b)), (0.055, 0.8 * _coin_clink(b * 1.19)), (0.12, 0.5 * _coin_clink(b * 0.93))])
    return fin(room(y, 0.12, 0.5), 0.55)


@sound("sell")
def _sell(i):
    parts = []
    t = 0.0
    for k in range(7):
        parts.append((t, (1.0 - 0.08 * k) * _coin_clink(RNG.uniform(2300, 3400))))
        t += RNG.uniform(0.04, 0.085)
    parts.append((0.0, 0.5 * lp(nz(0.2), 900) * ad(0.2, 0.004, 22)))
    return fin(room(mixm(0.9, parts), 0.14, 0.6), 0.6)


@sound("buy")
def _buy(i):
    y = mixm(0.6, [(0, 0.8 * lp(nz(0.18), 1200) * ad(0.18, 0.006, 24)),          # 주머니
                   (0.02, 0.5 * thump(0.15, 170, 90, 30)),
                   (0.10, 0.8 * _coin_clink(2500)), (0.17, 0.6 * _coin_clink(3050))])
    return fin(room(y, 0.14, 0.6), 0.58)


@sound("pickup")
def _pickup(i):
    y = mixm(0.35, [(0, 0.9 * bp(nz(0.12), 300, 2200) * ad(0.12, 0.008, 34)),
                    (0.01, 0.6 * thump(0.12, 190, 100, 34)),
                    (0.07, 0.3 * modal(0.2, [(2900, 1, 40), (4300, .6, 50)]))])
    return fin(room(y, 0.12, 0.5), 0.55)


@sound("pickup_potion")
def _pickup_potion(i):
    y = modal(0.4, [(1930, 1, 18), (3310, .7, 22), (5240, .45, 28), (6950, .25, 36)]) * ad(0.4, 0.0005, 1)
    y += 0.3 * hp(nz(0.4), 4000) * ad(0.4, 0.0003, 250)
    y = mixm(0.5, [(0, y), (0.07, 0.5 * modal(0.3, [(2280, 1, 24), (3890, .6, 30)]))])
    return fin(room(y, 0.15, 0.6), 0.5)


@sound("place", 2)
def _place(i):
    y = 0.9 * thump(0.14, 165 - 20 * i, 80, 34) + 0.6 * lp(nz(0.14), 1500) * ad(0.14, 0.003, 38)
    return fin(room(y, 0.08, 0.4), 0.5)


@sound("equip")
def _equip(i):
    y = mixm(0.55, [(0, 0.8 * swept(0.2, 900, 2600, 1200) * swell(0.2, 0.5, 1.5, 1.5)),      # 가죽 끈 당기는 소리
                    (0.16, 0.9 * thump(0.16, 150, 70, 28)),
                    (0.18, 0.5 * modal(0.3, [(1850, 1, 22), (2970, .8, 26), (4400, .5, 34)])),
                    (0.18, 0.4 * hp(nz(0.05), 3000) * ad(0.05, 0.0003, 160))])
    return fin(room(y, 0.14, 0.6), 0.62)


@sound("drop")
def _drop(i):
    y = mixm(0.45, [(0, 1.0 * thump(0.2, 130, 55, 22, click=0.4)),
                    (0, 0.5 * bp(nz(0.1), 400, 2500) * ad(0.1, 0.001, 60)),
                    (0.09, 0.35 * thump(0.12, 150, 70, 34, click=0.3)),
                    (0.15, 0.2 * thump(0.1, 170, 80, 40, click=0.3))])
    return fin(room(y, 0.18, 0.7), 0.6)


@sound("chest")
def _chest(i):
    t = T(0.55)
    f = 210 + 45 * np.sin(2 * np.pi * 3.1 * t) + 30 * t / 0.55
    creak = bp(osc(f, "saw") * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 47 * t))), 500, 2600) * swell(0.55, 0.5, 1.0, 1.2)
    y = mixm(1.0, [(0, 0.9 * thump(0.15, 180, 80, 30, click=0.6)),                          # 걸쇠
                   (0.0, 0.4 * modal(0.2, [(1700, 1, 35), (2900, .6, 45)])),
                   (0.1, 0.45 * creak),
                   (0.62, 0.8 * thump(0.25, 120, 50, 18)),                                    # 뚜껑이 젖혀짐
                   (0.62, 0.4 * lp(nz(0.15), 900) * ad(0.15, 0.002, 30))])
    return fin(room(y, 0.22, 0.9), 0.72)


@sound("potion")
def _potion(i):
    parts = [(0, 0.8 * bp(nz(0.05), 900, 2600) * ad(0.05, 0.0005, 90)), (0, 0.6 * thump(0.08, 420, 160, 50))]   # 마개
    t = 0.12
    for k in range(4):
        f = RNG.uniform(260, 420)
        parts.append((t, 0.7 * tone(0.09, f, f * 1.9) * ad(0.09, 0.008, 30)))                # 꿀꺽
        t += RNG.uniform(0.085, 0.12)
    parts.append((0.3, 0.3 * modal(0.6, [(1560, 1, 6), (2340, .6, 7), (3120, .35, 9)]) * swell(0.6, 0.2, 1, 1.5)))
    return fin(room(mixm(1.0, parts), 0.18, 0.8), 0.6)


# ───────── 성장·강화 (악기) ─────────
@sound("levelup")
def _levelup(i):
    harp = sf(HARP, [(0.00, 2, "D4", 96), (0.09, 2, "F4", 92), (0.18, 2, "A4", 96), (0.27, 2.5, "D5", 104)], 2.0, -17)
    bell = sf(BELL, [(0.27, 3, "D5", 90), (0.27, 3, "A4", 70)], 2.0, -21)
    ch = sf(CHOIR, [(0.2, 1.6, "D4", 86), (0.2, 1.6, "A4", 84)], 2.0, -22)
    ch = gain(ch, curve([(0, 0), (0.9, 1), (2.0, 0.2), (6, 0)], 6))
    y = mix([harp, bell, ch])
    return fin(hall(y, 0.45, 3.0, tail=1.6), 0.8, fade=0.4)


@sound("perk")
def _perk(i):
    harp = sf(HARP, [(0.0, 1.5, "A4", 96), (0.08, 1.5, "D5", 100)], 1.2, -18)
    bell = sf(BELL, [(0.08, 2, "A5", 76)], 1.2, -23)
    y = mix([harp, bell, stereo(mixm(1.0, [(0.05, 0.03 * grains(0.6, 30, 0.05, 3500, 9000, 70) * swell(0.6, 0.3, 1, 1.5))]))])
    return fin(hall(y, 0.35, 2.2, tail=1.0), 0.66, fade=0.3)


@sound("revive")
def _revive(i):
    ch = sf(CHOIR, [(0.1, 1.5, "D4", 100), (0.1, 1.5, "A4", 96), (0.1, 1.5, "F4", 92), (0.1, 1.5, "D5", 90)], 1.8, -17)
    ch = gain(ch, curve([(0, 0.2), (0.7, 1.0), (1.6, 0.3), (6, 0)], 6))
    dr = lp(sf(TAIKO, [(0.0, 1.2, "D2", 112)], 1.8, -17), 600)
    bell = sf(BELL, [(0.0, 3, "D4", 84)], 1.8, -22)
    rise = stereo(mixm(1.8, [(0, 0.06 * swept(1.0, 600, 4200, 700) * swell(1.0, 0.7, 1.6, 1.2))]))
    return fin(hall(mix([ch, dr, bell, rise]), 0.45, 2.6, tail=1.4), 0.86, fade=0.4)


@sound("rune_set")
def _rune_set(i):
    bell = sf(BELL, [(0.05, 2, "D4", 72)], 1.0, -24)
    y = mixm(1.0, [(0, 0.9 * thump(0.12, 210, 110, 34, click=0.8)),                         # 돌이 맞물림
                   (0, 0.5 * bp(nz(0.04), 900, 3200) * ad(0.04, 0.0004, 140)),
                   (0.03, 0.35 * (tone(0.9, 110) + 0.7 * tone(0.9, 165) + 0.4 * tone(0.9, 220)) * ad(0.9, 0.03, 4.5))])
    return fin(hall(mix([stereo(y), bell]), 0.35, 2.0, tail=1.0), 0.7, fade=0.3)


def _flame(dur, peak=0.3):
    y = bp(np.cumsum(nz(dur)) * 0.02, 150, 1800)
    y = y / (np.abs(y).max() + 1e-9)
    return y * swell(dur, peak, 1.4, 1.6) * (0.7 + 0.3 * np.abs(lp(nz(dur), 40)) / 0.05).clip(0, 1.5)


@sound("lantern_up")
def _lantern_up(i):
    bell = sf(BELL, [(0.25, 3, "D5", 92), (0.25, 3, "G4", 76)], 1.8, -20)
    ch = sf(OOHS, [(0.2, 1.4, "D5", 84), (0.2, 1.4, "G4", 80)], 1.8, -24)
    ch = gain(ch, curve([(0, 0), (0.8, 1.0), (1.7, 0.2), (6, 0)], 6))
    fl = stereo(mixm(1.8, [(0, 0.09 * _flame(0.9, 0.3)), (0.0, 0.03 * grains(0.9, 25, 0.02, 2000, 8000, 160))]))
    return fin(hall(mix([bell, ch, fl]), 0.45, 2.8, tail=1.5), 0.78, fade=0.4)


@sound("inscribe")
def _inscribe(i):
    parts = []
    for k, t in enumerate((0.0, 0.14, 0.27)):
        parts.append((t, 0.9 * modal(0.25, [(2100 + 160 * k, 1, 26), (3350 + 110 * k, .7, 32), (4900, .4, 44)])))
        parts.append((t, 0.5 * thump(0.08, 240, 120, 50, click=0.7)))
    parts.append((0.3, 0.3 * swept(0.5, 2600, 5200, 900) * swell(0.5, 0.2, 1, 1.4)))          # 긁히는 소리
    parts.append((0.3, 0.2 * (tone(0.8, 392) + 0.6 * tone(0.8, 588)) * swell(0.8, 0.25, 1.2, 1.6)))
    return fin(room(mixm(1.2, parts), 0.3, 1.3), 0.66)


@sound("soul_bind")
def _soul_bind(i):
    v = sf(SPACE, [(0.0, 1.3, "A4", 90), (0.3, 1.1, "D5", 86)], 1.6, -20)
    v = gain(v, curve([(0, 0), (0.6, 1.0), (1.5, 0.2), (6, 0)], 6))
    bell = sf(BELL, [(0.55, 3, "A5", 70)], 1.6, -25)
    air = stereo(mixm(1.6, [(0, 0.05 * swept(1.0, 400, 2800, 500) * swell(1.0, 0.75, 1.6, 1.0))]))
    return fin(hall(mix([v, bell, air]), 0.5, 3.0, tail=1.5), 0.72, fade=0.4)


@sound("craft")
def _craft(i):
    def strike(b):
        return modal(0.5, [(700 * b, 1, 16), (1650 * b, .8, 18), (2900 * b, .55, 22), (4300 * b, .3, 30)]) + \
            0.8 * thump(0.5, 200, 90, 36, click=0.9)
    y = mixm(1.0, [(0, strike(1.0)), (0.26, 0.85 * strike(1.06))])
    return fin(room(y, 0.25, 1.1), 0.72)


@sound("fail")
def _fail(i):
    t = sf(TIMP, [(0.0, 1.0, "D2", 70)], 0.8, -20, tail=1.0)
    y = mixm(0.8, [(0, 0.5 * lp(tone(0.5, 196, 120, "tri"), 900) * ad(0.5, 0.01, 7)),
                   (0, 0.3 * lp(nz(0.4), 600) * ad(0.4, 0.01, 12))])
    return fin(room(mix([stereo(y), t]).mean(axis=1), 0.2, 0.9), 0.6)


@sound("spring")
def _spring(i):
    parts = [(0, 0.5 * bp(nz(1.4), 900, 4500) * swell(1.4, 0.3, 1.0, 1.4) * (0.5 + 0.5 * np.abs(lp(nz(1.4), 18)) / 0.03).clip(0, 1.6))]
    for k in range(16):
        f = RNG.uniform(700, 2600)
        parts.append((RNG.uniform(0, 1.1), 0.5 * tone(0.06, f, f * RNG.uniform(1.3, 1.9)) * ad(0.06, 0.004, 50)))
    bell = sf(BELL, [(0.35, 3, "A5", 70), (0.35, 3, "D5", 64)], 1.6, -24)
    return fin(hall(mix([stereo(mixm(1.6, parts)) * 0.12, bell]), 0.4, 2.6, tail=1.4), 0.66, fade=0.4)


# ───────── 미궁 ─────────
@sound("extract")
def _extract(i):
    y = mixm(1.3, [(0, 0.7 * swept(1.0, 300, 3600, 600) * swell(1.0, 0.8, 1.8, 0.8)),
                   (0, 0.3 * tone(1.0, 110, 440) * swell(1.0, 0.8, 1.6, 0.8)),
                   (0.82, 0.8 * thump(0.4, 90, 40, 9))])
    return fin(room(y, 0.3, 1.4), 0.7)


def _gong(dur=4.0):
    """낮은 징 같은 쇠 울림 (악기 음원에 징이 없어 합성)."""
    parts = [(98, .6, 1.1), (147, 1.0, 1.3), (221, .9, 1.6), (296, .7, 2.0), (395, .5, 2.6), (527, .35, 3.2), (688, .2, 4.0), (890, .12, 5.0)]
    y = modal(dur, parts) * np.minimum(T(dur) / 0.03, 1.0)
    y += 0.25 * bp(nz(dur), 300, 2600) * swell(dur, 0.12, 1.0, 3.0)
    return y


@sound("enter")
def _enter(i):
    # 12-02 팀장님: 미궁에 처음 들어설 때 화면이 밝아지며 울리는 웅장한 소리. 북 종류는 전부 빼고 낮은 종·현·튜바·합창·징만.
    L = 5.0
    low = sf(BASS, [(0, 3.6, "D2", 96), (0, 3.6, "A2", 84)], L, -21, tail=3.0)
    tuba = sf(TUBA, [(0, 3.0, "D2", 92)], L, -22, tail=3.0)
    st = sf(SLOW, [(0, 3.8, "D2", 84), (0, 3.8, "A2", 80), (0, 3.8, "D3", 84), (0, 3.8, "A3", 80), (0, 3.8, "D4", 70)], L, -18, tail=3.0)
    ch = sf(CHOIR, [(0.1, 3.4, "D3", 84), (0.1, 3.4, "A3", 82), (0.1, 3.4, "D4", 76)], L, -19, tail=3.0)
    bell = sf(BELL, [(0, 6, "D3", 104), (0, 6, "A2", 84)], L, -21, tail=3.0)
    e_sus = curve([(0, 1.0), (0.4, 1.0), (1.4, 0.75), (3.8, 0.0), (L + 3, 0.0)], L + 3)
    e_ch = curve([(0, 0.2), (1.3, 1.0), (4.0, 0.0), (L + 3, 0.0)], L + 3)
    y = mix([gain(lp(low, 700), e_sus), gain(lp(tuba, 600), e_sus), gain(lp(st, 2600), e_sus), gain(lp(ch, 2400), e_ch), bell,
             stereo(mixm(L + 3, [(0, 0.1 * _gong(4.0))]))])
    y = hall(sat(y, 1.3), 0.55, 5.0, tail=1.5)[: int((L + 2.2) * SR)]
    return fin(y, 0.95, fade=1.6, trim_db=-70)


@sound("stairs")
def _stairs(i):
    grind = bp(nz(1.1), 110, 800)
    grind = grind / (np.abs(grind).max() + 1e-9) * swell(1.1, 0.4, 1.0, 1.3) * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 21 * T(1.1))))
    y = mixm(2.0, [(0, 0.8 * grind), (0, 0.35 * bp(nz(1.1), 600, 2200) * swell(1.1, 0.4, 1.0, 1.3)),
                   (1.05, 0.55 * thump(0.9, 88, 36, 6, click=0.5)), (1.05, 0.8 * bp(nz(0.4), 120, 1100) * ad(0.4, 0.003, 11))])
    return fin(hall(sat(y, 1.4), 0.55, 2.6, tail=1.6), 0.8, fade=0.4)


@sound("omen")
def _omen(i):
    st = sf(TREM, [(0.0, 1.5, "D3", 80), (0.0, 1.5, "Eb3", 76), (0.0, 1.5, "A2", 72)], 1.8, -20)
    st = gain(st, curve([(0, 0), (1.0, 1.0), (1.7, 0.15), (6, 0)], 6))
    sub = stereo(mixm(1.8, [(0, 0.12 * tone(1.6, 55, 49) * swell(1.6, 0.65, 1.6, 1.4)),
                            (0, 0.04 * swept(1.2, 3000, 500, 500) * swell(1.2, 0.8, 2.0, 0.8))]))
    return fin(hall(mix([st, sub]), 0.5, 3.0, tail=1.6), 0.74, fade=0.4)


@sound("dusk")
def _dusk(i):
    bell = sf(BELL, [(0.0, 5, "D3", 112), (0.0, 5, "A2", 86), (0.02, 5, "Eb4", 46)], 3.5, -17, tail=3.0)
    ch = sf(CHOIR, [(0.3, 2.6, "D3", 74), (0.3, 2.6, "A3", 70)], 3.5, -25, tail=3.0)
    ch = gain(ch, curve([(0, 0), (1.4, 1.0), (3.2, 0.1), (8, 0)], 8))
    sub = stereo(mixm(2.0, [(0, 0.2 * thump(1.5, 58, 30, 3))]))
    return fin(hall(mix([bell, lp(ch, 2000), sub]), 0.6, 4.5, tail=3.0), 0.85, fade=0.8)


def _wail(dur, f0, f1, vib=5.5):
    t = T(dur)
    f = glide(dur, f0, f1) * (1 + 0.025 * np.sin(2 * np.pi * vib * t) * np.clip(t / 0.3, 0, 1))
    v = osc(f, "saw") * 0.6 + osc(f * 1.007, "saw") * 0.4
    y = bp(v, 550, 950) * 1.0 + bp(v, 1900, 2700) * 0.45                      # 「아」에 가까운 울림
    y += 0.25 * bp(nz(dur), 1500, 4500)                                       # 숨소리
    return y * swell(dur, 0.3, 1.3, 1.6)


@sound("wraith", 2)
def _wraith(i):
    a = _wail(1.5, [520, 610][i], [370, 430][i])
    b = _wail(1.2, [392, 455][i], [300, 350][i], 4.3)
    y = mixm(1.9, [(0, a), (0.25, 0.6 * b)])
    return fin(hall(y, 0.75, 3.2, tail=1.8), 0.7, fade=0.5)


@sound("lantern_out")
def _lantern_out(i):
    y = mixm(1.8, [(0, 0.9 * _flame(0.5, 0.08)), (0, 0.8 * thump(0.6, 170, 55, 8)),
                   (0.15, 0.4 * hp(nz(1.0), 2500) * ad(1.0, 0.02, 4.5)),            # 치익 꺼지는 소리
                   (0.2, 0.6 * thump(1.2, 52, 30, 3.5))])
    return fin(hall(y, 0.4, 2.4, tail=1.2), 0.8, fade=0.4)


@sound("ambush")
def _ambush(i):
    st = sf(TREM, [(0.0, 0.5, "D2", 120), (0.0, 0.5, "Eb3", 116), (0.0, 0.5, "A3", 112)], 0.7, -15, tail=1.0)
    dr = lp(sf(TAIKO, [(0.0, 0.8, "D2", 116)], 0.7, -17, tail=1.0), 700)
    nzb = stereo(mixm(0.7, [(0, 0.1 * bp(nz(0.25), 400, 3000) * ad(0.25, 0.001, 16))]))
    return fin(room(mix([st, dr, nzb]).mean(axis=1), 0.3, 1.2), 0.86)


@sound("alarm")
def _alarm(i):
    def pulse():
        return modal(0.55, [(880, 1, 5), (1328, .8, 6), (2217, .5, 8), (2960, .3, 10)]) * (0.6 + 0.4 * np.sin(2 * np.pi * 17 * T(0.55))) * ad(0.55, 0.002, 2)
    horn = sf(HORNS, [(0.0, 1.0, "A2", 100), (0.0, 1.0, "E3", 96)], 1.2, -22, tail=1.0)
    y = mixm(1.3, [(0, pulse()), (0.32, 0.9 * pulse()), (0.64, 0.8 * pulse()), (0, horn)])
    return fin(room(y, 0.35, 1.5), 0.8)


def _growl(dur, f0, f1, rough=32, formant=(380, 900)):
    t = T(dur)
    v = osc(glide(dur, f0, f1), "saw") * (0.55 + 0.45 * np.sign(np.sin(2 * np.pi * rough * t + 2 * np.sin(2 * np.pi * 7 * t))))
    y = 1.3 * bp(v, formant[0], formant[1]) + 0.22 * lp(v, 260) + 0.4 * bp(nz(dur), 300, 1600) * (0.5 + 0.5 * np.sin(2 * np.pi * rough * t))
    return sat(y * swell(dur, 0.25, 1.2, 1.5), 2.0)


@sound("growl", 2)
def _growl_s(i):
    y = _growl(0.55, [92, 78][i], [70, 60][i], [34, 27][i])
    return fin(room(y, 0.22, 0.9), 0.7)


@sound("boss_roar")
def _boss_roar(i):
    dr = lp(sf(TIMP, [(0.0, 2.0, "D2", 110)], 2.0, -18, tail=1.5), 800)
    a = _growl(1.9, 82, 52, 24, (300, 760))
    b = _growl(1.6, 123, 80, 31, (500, 1200))
    y = mix([stereo(mixm(2.2, [(0, a), (0.05, 0.6 * b), (0, 0.5 * thump(1.0, 60, 30, 4))])), dr])
    return fin(hall(y, 0.55, 3.0, tail=2.0), 0.95, fade=0.5)


@sound("charge")
def _charge(i):
    y = (0.6 * tone(0.65, 300, 1500, curve_pow=1.6) + 0.3 * lp(tone(0.65, 150, 750, "saw", 1.6), 2500)) * swell(0.65, 0.9, 1.6, 0.5)
    y *= 0.7 + 0.3 * np.sin(2 * np.pi * glide(0.65, 14, 40) * T(0.65))
    y += 0.3 * swept(0.65, 800, 5000, 700) * swell(0.65, 0.9, 2.0, 0.5)
    return fin(room(y, 0.2, 0.9), 0.55)


@sound("laser")
def _laser(i):
    y = mixm(0.8, [(0, 0.9 * bp(nz(0.5), 500, 4500) * ad(0.5, 0.001, 9)),
                   (0, 0.6 * lp(tone(0.5, 900, 160, "saw", 0.5), 3000) * ad(0.5, 0.001, 10)),
                   (0, 0.5 * thump(0.5, 120, 48, 11, click=0.6)),
                   (0.05, 0.4 * grains(0.5, 70, 0.02, 2500, 7000, 180) * ad(0.5, 0.01, 6))])
    return fin(room(sat(y, 1.5), 0.3, 1.2), 0.88)


@sound("arrow", 2)
def _arrow(i):
    y = mixm(0.4, [(0, 0.8 * thump(0.07, [260, 310][i], 120, 60, click=0.5)),                 # 시위
                   (0, 0.4 * modal(0.15, [(410, 1, 40), (825, .5, 50)])),
                   (0.01, 0.7 * swept(0.28, 3600, 1700, 500) * swell(0.28, 0.2, 1.2, 1.8))])  # 바람 가르는 소리
    return fin(room(y, 0.12, 0.6), 0.6)


def swack(dur, f_hi, f_lo, bw=1500, peak=0.55, body=0.5):
    """「솩」: 높은 쉿(ㅅ) → 낮게 훑으며 열림(ㅘ) → 뚝 끊김(ㄱ)."""
    nn = int(dur * SR)
    u = np.arange(nn) / nn
    y = swept(dur, f_hi, f_lo, bw) * np.minimum((u / peak) ** 1.3, 1.0)
    y += 0.55 * bp(nz(dur), 4500, 9000) * np.clip(1 - u / 0.45, 0, 1) * np.minimum(u / 0.04, 1)
    y += body * bp(nz(dur), 450, 1500) * np.clip((u - 0.4) / 0.35, 0, 1)
    cut = int(0.005 * SR)
    y[-cut:] *= np.linspace(1, 0, cut)
    k = mixm(0.03, [(0, 0.9 * bp(nz(0.012), 1400, 4200) * ad(0.012, 0.0003, 420)), (0, 0.5 * thump(0.03, 260, 150, 120))])
    return mixm(dur + 0.04, [(0, y), (dur - 0.005, k)])


@sound("spike", 2)
def _spike(i):
    # 12-02 팀장님: 「솩」 + 쇠 느낌 많이 (가시 여러 개가 겹쳐 솟고, 쇠가 긁히며 울린다)
    k = [1.0, 0.93][i]
    a = swack(0.22, 7600 * k, 1500 * k, bw=1300)
    b = swack(0.20, 6800 * k, 1800 * k, bw=1500)
    c = swack(0.19, 8200 * k, 1400 * k, bw=1200)
    t = T(0.22)
    scrape = bp(nz(0.22), 2900 * k, 3500 * k, 4) + 0.8 * bp(nz(0.22), 4700 * k, 5500 * k, 4) + 0.5 * bp(nz(0.22), 7000 * k, 8000 * k, 4)
    scrape = scrape / (np.abs(scrape).max() + 1e-9) * np.minimum(t / 0.02, 1.0) * (0.6 + 0.4 * np.sin(2 * np.pi * 90 * t))
    ring = modal(0.6, [(1180 * k, .7, 9), (2360 * k, .9, 10), (3200 * k, 1, 11), (5100 * k, .7, 14), (7400 * k, .4, 20)])
    y = mixm(0.9, [(0, a), (0.012, 0.8 * b), (0.024, 0.7 * c), (0.0, 0.5 * scrape), (0.19, 0.45 * ring),
                   (0.19, 0.5 * thump(0.05, 420, 210, 70, click=1.0))])
    return fin(room(y, 0.16, 0.7), 0.82)


@sound("plate")
def _plate(i):
    y = mixm(0.4, [(0, 0.9 * thump(0.1, 190, 95, 40, click=0.9)),
                   (0, 0.6 * bp(nz(0.03), 900, 2800) * ad(0.03, 0.0004, 160)),
                   (0.09, 0.4 * modal(0.12, [(1500, 1, 50), (2450, .6, 60)])),
                   (0.09, 0.4 * thump(0.06, 260, 140, 60, click=0.6))])
    return fin(room(y, 0.25, 1.0), 0.66)


@sound("fuse")
def _fuse(i):
    y = bp(nz(0.8), 2500, 7000) * (0.4 + 0.6 * np.abs(lp(nz(0.8), 60)) / 0.08).clip(0, 1.5) * swell(0.8, 0.1, 1.0, 0.6)
    y += 0.5 * grains(0.8, 50, 0.01, 2000, 6500, 300)
    return fin(room(y, 0.1, 0.5), 0.5)


@sound("fire")
def _fire(i):
    y = mixm(0.9, [(0, 1.0 * _flame(0.8, 0.15)), (0, 0.4 * thump(0.4, 120, 50, 9)),
                   (0, 0.06 * bp(nz(0.8), 2000, 6000) * swell(0.8, 0.15, 1.0, 1.8)),
                   (0.05, 0.1 * grains(0.7, 30, 0.015, 1500, 6000, 200))])
    return fin(room(y, 0.2, 0.9), 0.74)


@sound("gas")
def _gas(i):
    y = bp(nz(0.8), 2500, 7500) * swell(0.8, 0.25, 1.2, 1.4) * (0.8 + 0.2 * np.sin(2 * np.pi * 9 * T(0.8)))
    y += 0.3 * grains(0.8, 14, 0.05, 300, 900, 50)
    return fin(room(y, 0.15, 0.7), 0.5)


@sound("explosion")
def _explosion(i):
    dr = lp(sf(TAIKO, [(0.0, 1.5, "G2", 127)], 1.5, -20, tail=1.0), 1500)
    burst = nz(1.0)
    burst = 1.3 * bp(burst, 150, 3200) * ad(1.0, 0.001, 8) + 0.6 * bp(burst, 80, 600) * ad(1.0, 0.004, 4)
    y = mix([stereo(mixm(2.0, [(0, 0.45 * thump(1.2, 100, 40, 5.5, click=0.8)), (0, 1.1 * burst),
                               (0.08, 0.9 * grains(1.2, 60, 0.03, 300, 3500, 110) * ad(1.2, 0.02, 3.5))])), dr])
    return fin(hall(sat(y, 1.8), 0.45, 2.4, tail=1.6), 0.97, fade=0.4)


# ───────── 발소리·지형 ─────────
@sound("step", 4)
def _step(i):
    f = [205, 180, 225, 192][i]
    y = mixm(0.2, [(0, 0.6 * thump(0.07, f, f * 0.55, 55)),
                   (0, 0.8 * bp(nz(0.012), 1300 + 200 * i, 3400) * ad(0.012, 0.0003, 300)),
                   (0.004, 0.6 * bp(nz(0.06), 300, 2200) * ad(0.06, 0.004, 60))])
    return fin(room(y, 0.2, 0.7), 0.5)


@sound("step_water", 3)
def _step_water(i):
    parts = [(0, 0.8 * bp(nz(0.22), 900, 4200) * ad(0.22, 0.004, 18) * (0.6 + 0.4 * np.abs(lp(nz(0.22), 50)) / 0.07).clip(0, 1.5)),
             (0, 0.5 * thump(0.08, 150, 70, 40))]
    for k in range(5):
        f = RNG.uniform(600, 1800)
        parts.append((RNG.uniform(0.02, 0.18), 0.4 * tone(0.04, f, f * 1.6) * ad(0.04, 0.003, 70)))
    return fin(room(mixm(0.35, parts), 0.2, 0.8), 0.55)


@sound("step_swamp", 3)
def _step_swamp(i):
    y = mixm(0.4, [(0, 0.9 * lp(nz(0.26), 900 + 100 * i) * swell(0.26, 0.35, 1.2, 1.5)),
                   (0, 0.6 * thump(0.12, 110, 55, 26)),
                   (0.12, 0.5 * tone(0.1, 180, 420 + 40 * i) * swell(0.1, 0.5, 1.0, 1.5)),     # 발 빼는 「쩍」
                   (0.05, 0.3 * grains(0.25, 30, 0.02, 500, 1800, 120))])
    return fin(room(y, 0.15, 0.7), 0.55)


@sound("bush", 2)
def _bush(i):
    y = grains(0.42, 170, 0.018, 1800 + 300 * i, 7000, 200) * swell(0.42, 0.3, 1.0, 1.4)
    y += 0.3 * bp(nz(0.42), 1500, 6000) * swell(0.42, 0.3, 1.2, 1.6)
    return fin(room(y, 0.1, 0.5), 0.5)


# ───────── 화면 ─────────
@sound("ui_click")
def _ui_click(i):
    y = 0.9 * thump(0.05, 230, 150, 70) + 0.6 * bp(nz(0.05), 1800, 4200) * ad(0.05, 0.0003, 400)
    return fin(room(y, 0.06, 0.3), 0.4)


@sound("ui_open")
def _ui_open(i):
    y = mixm(0.25, [(0, 0.8 * swept(0.14, 500, 2800, 1200) * swell(0.14, 0.6, 1.3, 1.3)),
                    (0.1, 0.7 * thump(0.08, 170, 90, 44))])
    return fin(room(y, 0.1, 0.5), 0.42)


@sound("ui_close")
def _ui_close(i):
    y = mixm(0.25, [(0, 0.8 * swept(0.12, 2600, 500, 1200) * swell(0.12, 0.35, 1.2, 1.4)),
                    (0.08, 0.8 * thump(0.08, 140, 75, 44))])
    return fin(room(y, 0.1, 0.5), 0.42)


@sound("ui_deny")
def _ui_deny(i):
    y = mixm(0.3, [(0, thump(0.09, 160, 105, 40, click=0.3)), (0.11, 0.85 * thump(0.1, 135, 85, 36, click=0.3))])
    return fin(room(lp(y, 1800), 0.1, 0.5), 0.5)


@sound("soul", 2)
def _soul(i):
    b = [1175, 1397][i]
    y = (tone(0.6, b) + 0.6 * tone(0.6, b * 1.5) + 0.3 * tone(0.6, b * 2.01)) * ad(0.6, 0.04, 7)
    y += 0.35 * swept(0.6, 900, 3200, 500) * swell(0.6, 0.3, 1.2, 1.6)
    return fin(room(y, 0.45, 1.6), 0.5)


# ───────── 환경음 (반복) ─────────
def periodic_noise(L, f_lo, f_hi, slope=-1.0):
    """정확히 L초마다 되풀이되는 바람 같은 소리 (이음매가 없다)."""
    nn = int(L * SR)
    f = np.fft.rfftfreq(nn, 1 / SR)
    mag = np.zeros(len(f))
    band = (f >= f_lo) & (f <= f_hi)
    mag[band] = (f[band] / f_lo) ** slope
    ph = RNG.uniform(0, 2 * np.pi, len(f))
    y = np.fft.irfft(mag * np.exp(1j * ph), nn)
    return y / (np.abs(y).max() + 1e-9)


def lfo(L, cycles, depth, phase=0.0):
    t = np.arange(int(L * SR)) / SR
    return 1 - depth * 0.5 * (1 + np.sin(2 * np.pi * cycles * t / L + phase))


def amb_dungeon():
    L = 48.0
    wl = periodic_noise(L, 70, 380, -1.2) * lfo(L, 3, 0.7) * lfo(L, 7, 0.35, 1.3)
    wr = periodic_noise(L, 70, 380, -1.2) * lfo(L, 3, 0.7, 0.9) * lfo(L, 5, 0.35, 2.1)
    al = periodic_noise(L, 500, 1700, -1.5) * lfo(L, 2, 0.85, 0.4) * lfo(L, 9, 0.3)
    ar = periodic_noise(L, 500, 1700, -1.5) * lfo(L, 2, 0.85, 1.1) * lfo(L, 11, 0.3)
    bed = np.stack([wl * 0.5 + al * 0.13, wr * 0.5 + ar * 0.13], axis=1)
    ev = np.zeros((int((L + 8) * SR), 2))

    def put(t, x, p=0.0, g=1.0):
        x = pan(x, p) * g
        i = int(t * SR)
        ev[i:i + len(x)] += x[: len(ev) - i]

    t = 1.5
    while t < L - 1:                                         # 물방울
        f = RNG.uniform(1100, 2300)
        d = mixm(0.12, [(0, tone(0.09, f * 1.5, f) * ad(0.09, 0.001, 45)), (0, 0.5 * tone(0.12, f * 0.52, f * 0.5) * ad(0.12, 0.004, 30))])
        put(t, d, RNG.uniform(-0.8, 0.8), RNG.uniform(0.05, 0.14))
        if RNG.random() < 0.35:
            put(t + RNG.uniform(0.18, 0.4), d * 0.5, RNG.uniform(-0.8, 0.8), 0.06)
        t += RNG.uniform(2.2, 6.5)
    for t0, g in ((11.0, 0.5), (33.5, 0.4)):                 # 멀리서 울리는 무너지는 소리
        r = lp(np.cumsum(nz(2.5)) * 0.02, 160)
        r = r / (np.abs(r).max() + 1e-9) * swell(2.5, 0.3, 1.5, 2.0)
        put(t0, r, RNG.uniform(-0.5, 0.5), g * 0.5)
    tt = T(1.6)                                              # 쇠사슬·문이 삐걱
    cr = bp(osc(330 + 40 * np.sin(2 * np.pi * 1.3 * tt), "saw") * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 23 * tt))), 700, 2200) * swell(1.6, 0.4, 1.2, 1.4)
    put(24.0, cr, -0.6, 0.035)
    wet = reverb(ev, wet=0.9, rt60=5.0, bright=0.3, send_hp=120)
    x = mix([wet, bed], L)
    x = fold(x, L)
    x = lp(hp(np.concatenate([x, x]), 45), 7000, order=1)[len(x):]     # 두 번 이어 붙여 거른 뒤 뒤쪽만 쓴다 (이음매 유지)
    x = to_lufs(x, -30.0)
    return limit(x, -6.0)


def amb_home():
    L = 24.0
    lo = periodic_noise(L, 60, 320, -1.5)
    mid = periodic_noise(L, 320, 1600, -1.3)
    fl_l = lo * lfo(L, 9, 0.5) * 0.6 + mid * lfo(L, 23, 0.6, 0.7) * lfo(L, 5, 0.4) * 0.22
    fl_r = lo * lfo(L, 9, 0.5, 0.5) * 0.6 + periodic_noise(L, 320, 1600, -1.3) * lfo(L, 19, 0.6, 1.9) * lfo(L, 7, 0.4) * 0.22
    bed = np.stack([fl_l, fl_r], axis=1)
    ev = np.zeros((int((L + 3) * SR), 2))
    k = RNG.poisson(9 * L)
    for _ in range(k):                                       # 장작 타닥
        t = RNG.uniform(0, L)
        g = hp(nz(0.012), RNG.uniform(1200, 3500)) * ad(0.012, 0.0003, RNG.uniform(250, 600))
        a = RNG.uniform(0.02, 0.12) ** 1.0 * (3.0 if RNG.random() < 0.08 else 1.0)
        x = pan(g, RNG.uniform(-0.6, 0.6)) * a
        i = int(t * SR)
        ev[i:i + len(x)] += x
    for _ in range(5):                                       # 가끔 크게 튀는 소리
        t = RNG.uniform(0, L)
        g = thump(0.05, 320, 140, 70, click=1.5) * 0.22
        x = pan(g, RNG.uniform(-0.5, 0.5))
        i = int(t * SR)
        ev[i:i + len(x)] += x
    wet = reverb(ev, wet=0.5, rt60=1.2, bright=0.5)
    x = fold(mix([wet, bed], L), L)
    x = lp(hp(np.concatenate([x, x]), 50), 9000, order=1)[len(x):]
    x = to_lufs(x, -31.0)
    return limit(x, -6.0)


AMB = {"amb_dungeon": amb_dungeon, "amb_home": amb_home}

if __name__ == "__main__":
    want = sys.argv[1:]
    for name, (fn, count) in S.items():
        if want and name not in want:
            continue
        for i in range(count):
            x = fn(i)
            rel = "sfx/" + (name if count == 1 else "%s_%d" % (name, i + 1))
            save(x, rel, quality=4, mono=(np.asarray(x).ndim == 1))
            print("%-18s %5.2f초 %s" % (rel, len(x) / SR, "스테레오" if np.asarray(x).ndim == 2 else ""))
    for name, fn in AMB.items():
        if want and name not in want:
            continue
        x = fn()
        save(x, "amb/" + name, quality=3)
        print("%-18s %5.1f초 %.1f LUFS" % ("amb/" + name, len(x) / SR, lufs(x)))
