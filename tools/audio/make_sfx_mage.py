"""마법사(황혼의 룬 술사) 전용 효과음 — 이슈 #30 3단계.

느낌: 어두운 먹(낮고 둔한 울림) + 밝은 룬(유리·종처럼 맑은 울림). 검사 소리(휘두름·쇠)와 겹치지 않게.
실행: cd tools/audio && python3 make_sfx_mage.py [이름...]
"""
import sys
import numpy as np
import make_sfx as M
from make_sfx import *   # 재료(T·nz·ad·swell·tone·swept·modal·thump·grains·mixm·room·hall·fin·sf …)와 악기 번호

S = {}


def sound(name, count=1):
    def deco(fn):
        S[name] = (fn, count)
        return fn
    return deco


def glass(dur, f0, decay=9.0, bright=1.0):
    """룬 유리 울림 (어긋난 배음이라 맑지만 차갑다)."""
    return modal(dur, [(f0, 1.0, decay), (f0 * 2.76, 0.55 * bright, decay * 1.6), (f0 * 5.4, 0.3 * bright, decay * 2.4), (f0 * 8.93, 0.15 * bright, decay * 3.2)])


def add(*xs):
    """길이가 다른 소리를 0초에 겹친다."""
    return mixm(max(len(x) for x in xs) / SR, [(0, x) for x in xs])


def ink(dur, f0=90, f1=40, decay=7.0):
    """먹이 번지는 둔한 울림 (낮게 부풀었다 꺼짐)."""
    y = 0.8 * thump(dur, f0, f1, decay, click=0.2)
    y += 0.5 * lp(nz(dur), 320) * ad(dur, 0.01, decay * 0.8)
    return y


# ───────── 평타: 손끝에서 룬 조각 ─────────
@sound("mage_bolt", 3)
def _bolt(i):
    f = [1760, 1980, 1570][i]
    y = add(0.8 * swept(0.22, 900, 5200, 1400, f_mid=3200, mid_at=0.25) * swell(0.22, 0.2, 1.4, 2.0),
            0.45 * glass(0.5, f, 12) * ad(0.5, 0.002, 6),
            0.25 * tone(0.22, 260, 520) * swell(0.22, 0.15, 1.2, 2.0))
    return fin(room(y, 0.22, 0.9), 0.55)


# ───────── Q 룬 파편: 유리 결정 세 개가 차례로 날아감 ─────────
@sound("mage_shard")
def _shard(i):
    parts = [(0.0, 0.5 * tone(0.3, 400, 1400) * swell(0.3, 0.7, 1.5, 1.0))]        # 모이는 소리
    for k, (t0, f) in enumerate([(0.13, 2093), (0.19, 2349), (0.25, 2637)]):        # 하나씩 쏘아짐
        parts.append((t0, 0.9 * swept(0.26, 1200, 6500, 1600, f_mid=4200, mid_at=0.2) * swell(0.26, 0.12, 1.3, 2.2)))
        parts.append((t0, 0.35 * glass(0.7, f, 10) * ad(0.7, 0.002, 5)))
    parts.append((0.12, 0.35 * ink(0.4, 120, 60, 10)))
    return fin(room(mixm(1.1, parts), 0.28, 1.1), 0.72)


# ───────── W 번지는 낙인: 구체 던짐 / 터지며 번짐 ─────────
@sound("mage_orb")
def _orb(i):
    y = 0.7 * swept(0.45, 300, 1800, 700, f_mid=900, mid_at=0.5) * swell(0.45, 0.4, 1.4, 1.6)
    y += 0.4 * (tone(0.45, 330, 300) + tone(0.45, 335, 303)) * swell(0.45, 0.3, 1.2, 1.5)   # 웅웅 맥놀이
    y += 0.25 * glass(0.45, 1318, 14) * ad(0.45, 0.004, 8)
    return fin(room(y, 0.25, 1.0), 0.6)


@sound("mage_mark", 2)
def _mark(i):
    f = [587, 523][i]
    bell = sf(BELL, [(0.02, 1.5, "D5" if i == 0 else "C5", 84)], 1.0, -24, tail=1.2)
    y = mixm(1.4, [(0, ink(0.9, 110, 38, 6)),
                   (0, 0.6 * bp(nz(0.12), 600, 5000) * ad(0.12, 0.001, 40)),                     # 터짐
                   (0.02, 0.45 * glass(1.2, f * 2, 4.5)),
                   (0.06, 0.4 * grains(0.5, 60, 0.02, 2500, 8000, 90) * ad(0.5, 0.01, 6))])        # 흩날리는 룬 조각
    return fin(hall(mix([stereo(y), bell]), 0.3, 1.8, tail=0.8), 0.8, fade=0.2)


# ───────── E 공간 균열: 거꾸로 빨려 드는 소리 → 찢어짐 → 나타남 ─────────
@sound("mage_blink")
def _blink(i):
    t = T(0.2)
    suck = 0.7 * swept(0.2, 5000, 700, 1500) * (t / 0.2) ** 2.5                          # 빨려 듦
    tear = 0.8 * grains(0.35, 220, 0.008, 900, 7000, 160) * ad(0.35, 0.001, 9)            # 찢어지는 지지직
    tear += 0.6 * hp(nz(0.35), 1800) * ad(0.35, 0.001, 16)
    drop = 0.7 * thump(0.6, 180, 45, 6, click=0.5)
    shim = 0.3 * glass(0.9, 1174, 4) * ad(0.9, 0.005, 3.5)
    y = mixm(1.2, [(0, suck), (0.18, tear), (0.18, drop), (0.2, shim), (0.2, 0.4 * ink(0.7, 90, 35, 6))])
    return fin(room(sat(y, 1.3), 0.3, 1.2), 0.82)


# ───────── R 황혼의 마법진: 1초 동안 열림 / 빛기둥 ─────────
@sound("mage_circle")
def _circle(i):
    ch = sf(OOHS, [(0.0, 1.1, "D4", 70), (0.25, 0.85, "A4", 70), (0.5, 0.6, "D5", 74)], 1.2, -24, tail=0.6)
    rise = 0.5 * (tone(1.05, 80, 220) + 0.5 * tone(1.05, 160, 440, "tri")) * swell(1.05, 0.98, 2.2, 0.4)
    ticks = mixm(1.1, [(k * 0.083, 0.22 * glass(0.25, 1760 * (1.0 + 0.06 * (k % 4)), 18)) for k in range(12)])   # 도는 룬 째깍
    y = mix([stereo(mixm(1.2, [(0, rise), (0, ticks)])), ch])
    return fin(hall(y, 0.35, 1.8, tail=0.4), 0.7, fade=0.08)


@sound("mage_boom")
def _boom(i):
    bell = sf(BELL, [(0.0, 2, "D4", 100), (0.0, 2, "A4", 90)], 1.6, -19, tail=2.0)
    ch = sf(CHOIR, [(0.0, 1.0, "D3", 96), (0.0, 1.0, "A3", 90), (0.0, 1.0, "D4", 86)], 1.4, -21, tail=1.6)
    y = mixm(2.2, [(0, 1.0 * thump(1.0, 120, 32, 4.5, click=1.0)),
                   (0, 0.9 * bp(nz(0.5), 120, 2500) * ad(0.5, 0.002, 9)),
                   (0.0, 0.5 * glass(2.0, 880, 2.2)),
                   (0.05, 0.5 * grains(1.2, 90, 0.02, 3000, 10000, 70) * ad(1.2, 0.02, 2.5)),
                   (0.0, 0.5 * ink(1.6, 70, 28, 3))])
    return fin(hall(mix([stereo(sat(y, 1.5)), bell, ch]), 0.4, 2.6, tail=1.6), 0.95, fade=0.4)


# ───────── D 황혼의 룬: 룬 하나 참 / 강화 / 해방 ─────────
@sound("mage_rune")
def _rune(i):
    y = mixm(1.0, [(0, 0.5 * glass(0.9, 1174, 5)), (0.06, 0.4 * glass(0.9, 1568, 5.5)), (0.12, 0.35 * glass(0.9, 1760, 6)),
                   (0, 0.4 * thump(0.15, 260, 150, 30, click=0.6))])
    return fin(hall(stereo(y), 0.3, 1.6, tail=0.6), 0.6, fade=0.2)


@sound("mage_empower")
def _empower(i):
    t = T(0.7)
    y = add(0.5 * swept(0.7, 6000, 600, 1200) * (t / 0.7) ** 1.5 * swell(0.7, 0.8, 1.4, 0.6),   # 몸으로 빨려 듦
            0.45 * glass(0.7, 1318, 6) * swell(0.7, 0.75, 2.0, 1.0),
            0.4 * ink(0.7, 140, 60, 8) * (t > 0.5))
    return fin(room(y, 0.3, 1.3), 0.62)


@sound("mage_unleash")
def _unleash(i):
    rev = sf(REVCYM, [(0.0, 0.9, "C4", 100)], 0.9, -22, tail=0.3)
    ch = sf(CHOIR, [(0.7, 1.4, "D4", 104), (0.7, 1.4, "F4", 98), (0.7, 1.4, "A4", 96), (0.7, 1.4, "D5", 92)], 2.2, -18, tail=1.6)
    bell = sf(BELL, [(0.72, 2, "D5", 96), (0.72, 2, "A5", 84)], 2.2, -21, tail=2.0)
    rise = 0.4 * tone(0.75, 90, 360) * swell(0.75, 0.95, 2.0, 0.5)
    y = mixm(2.8, [(0, rise), (0.72, 0.9 * thump(0.9, 95, 30, 5, click=0.8)), (0.72, 0.5 * ink(1.4, 80, 30, 3.5)),
                   (0.74, 0.45 * grains(1.4, 80, 0.02, 3000, 10000, 60) * ad(1.4, 0.02, 2.2))])
    return fin(hall(mix([stereo(y), rev, ch, bell]), 0.45, 2.6, tail=1.6), 0.92, fade=0.4)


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
