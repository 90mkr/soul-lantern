"""배경 음악 만들기 — 레이더스 오브 더스크홀드.

분위기: 낮고 쓸쓸한 현악, 먼 합창, 드문 종소리, 큰 돌방의 울림 (어두운 판타지).
모두 이 파일의 음표로 새로 지은 곡이다. 실행: python3 tools/audio/make_music.py [곡 이름...]
"""
import sys
import numpy as np
from lib import *

# 악기 번호 (GeneralUser GS)
CELLO, BASS, TREM, PIZZ, HARP, TIMP = 42, 43, 44, 45, 46, 47
FAST, SLOW, CHOIR, OOHS = 48, 49, 52, 53
TROMBONE, TUBA, HORNS, BRASS = 57, 58, 60, 61
BELL, ORGAN, TAIKO, REVCYM, PAD, SPACE = 14, 19, 116, 119, 89, 91


def chords_to_notes(prog, beat, vel=70, overlap=0.15):
    """prog: [(박 수, [음...])] → 길게 이어지는 화음 notes."""
    notes = []
    t = 0.0
    for beats, ks in prog:
        d = beats * beat
        for k in ks:
            notes.append((t, d + overlap, k, vel))
        t += d
    return notes


def arp(prog, beat, step, pattern, vel=60, dur=None, start=0.0, accent=None):
    """prog: [(박 수, [음...])], step: 한 음 길이(박), pattern: 화음 안 순서(번호)."""
    notes = []
    t = start
    for beats, ks in prog:
        cnt = int(round(beats / step))
        for i in range(cnt):
            k = ks[pattern[i % len(pattern)] % len(ks)]
            v = vel + (accent[i % len(accent)] if accent else 0)
            notes.append((t + i * step * beat, (dur or step * 1.9) * beat, k, v))
        t += beats * beat
    return notes


def part(program, notes, L, lvl, tail=6.0, lowpass=None, highpass=None, p=0.0, env=None):
    x = play(program, notes, L, tail=tail)
    x = level(x, lvl)
    if lowpass:
        x = lp(x, lowpass)
    if highpass:
        x = hp(x, highpass)
    if env is not None:
        x = gain(x, env)
    if p:
        x = pan(x, p)
    return x


def master(x, L, target, rt60, wet, bright=0.4, lowcut=28, hicut=9000, loop=True):
    x = reverb(x, wet=wet, rt60=rt60, bright=bright)
    x = hp(x, lowcut)
    x = lp(x, hicut, order=1)
    if loop:
        x = fold(x, L)
    x = to_lufs(x, target)
    x = limit(x, -1.5)
    return x


# ───────── 1. 타이틀 「황혼의 문」 — 라단조, ♩=60, 24마디 96초 ─────────
def title():
    beat = 1.0
    L = 96.0
    P = [
        (8, ["D3", "A3", "D4", "F4"]),            # Dm
        (8, ["Bb2", "F3", "A3", "D4", "F4"]),     # Bbmaj7
        (8, ["G2", "D3", "Bb3", "D4"]),           # Gm
        (4, ["A2", "E3", "A3", "D4"]),            # Asus4
        (4, ["A2", "E3", "A3", "C#4"]),           # A
        (8, ["D3", "A3", "D4", "F4"]),            # Dm
        (8, ["F2", "C3", "A3", "C4", "F4"]),      # F
        (8, ["G2", "E3", "Bb3", "D4"]),           # Gm6
        (8, ["A2", "E3", "G3", "C#4"]),           # A7
        (8, ["Bb2", "F3", "Bb3", "D4"]),          # Bb
        (8, ["C3", "G3", "C4", "E4"]),            # C
        (4, ["A2", "F3", "A3", "D4"]),            # Dm/A
        (4, ["A2", "E3", "A3", "C#4"]),           # A
        (8, ["D3", "A3", "D4", "F4"]),            # Dm
    ]
    bass = [(0, 8, "D2"), (8, 8, "Bb1"), (16, 8, "G1"), (24, 8, "A1"), (32, 8, "D2"), (40, 8, "F1"), (48, 8, "G1"),
            (56, 8, "A1"), (64, 8, "Bb1"), (72, 8, "C2"), (80, 8, "A1"), (88, 8, "D2")]
    strings = part(SLOW, chords_to_notes(P, beat, 62), L, -22,
                   env=curve([(0, 0.75), (30, 0.85), (40, 1.0), (62, 1.0), (64, 1.15), (86, 1.1), (96, 0.75), (104, 0.6)], L + 8))
    bassp = part(BASS, [(t, d + 0.2, k, 66) for t, d, k in bass], L, -22, lowpass=900)
    cello = part(CELLO, melody(
        "A3:2 D4:2 | F4:3 E4:1 | D4:4 | r:1 Bb3:1 D4:1 F4:1 | G4:3 F4:1 | D4:4 | E4:2 D4:2 | C#4:4", beat, 0.0, 76),
        L, -21, p=-0.15)
    oohs = part(OOHS, melody(
        "A4:2 D5:2 | F5:3 E5:1 | C5:4 | r:1 A4:1 C5:1 F5:1 | Bb4:3 A4:1 | G4:4 | A4:2 E4:2 | E4:4"
        " | D5:3 C5:1 | Bb4:4 | E5:3 D5:1 | C5:4 | F5:2 E5:2 | E5:2 C#5:2 | D5:4 | D5:3.5 r:0.5", beat, 32.0, 64),
        L, -24, lowpass=3800, p=0.1)
    choir = part(CHOIR, chords_to_notes([
        (32, []), (8, ["D4", "A4"]), (8, ["C4", "A4"]), (8, ["D4", "Bb4"]), (8, ["C#4", "A4"]),
        (8, ["D4", "F4", "Bb4"]), (8, ["E4", "G4", "C5"]), (4, ["D4", "F4", "A4"]), (4, ["C#4", "E4", "A4"]),
        (8, ["D4", "A4"])], beat, 58), L, -26, lowpass=3200,
        env=curve([(0, 0), (32, 0.6), (64, 1.0), (88, 0.9), (96, 0.5)], L + 8))
    harp_prog = [(b, ks) for b, ks in P]
    harp = part(HARP, arp(harp_prog, beat, 0.5, [0, 1, 2, 3, 2, 1, 2, 3, 4, 3, 2, 1, 0, 1, 2, 1], 52), L, -29,
                env=curve([(0, 0.0), (30, 0.0), (34, 0.9), (88, 1.0), (96, 0.3)], L + 8), p=0.25)
    harp2 = part(HARP, [(0, 3, "D2", 70), (0.5, 3, "A2", 60), (1.0, 3, "D3", 60), (1.5, 3, "A3", 58),
                        (8, 3, "Bb1", 68), (8.5, 3, "F2", 58), (9.0, 3, "Bb2", 58), (9.5, 3, "F3", 56),
                        (16, 3, "G1", 68), (16.5, 3, "D2", 58), (17, 3, "G2", 58), (17.5, 3, "D3", 56),
                        (24, 3, "A1", 68), (24.5, 3, "E2", 58), (25, 3, "A2", 58), (25.5, 3, "E3", 56)], L, -26, p=0.2)
    bell = part(BELL, [(0.0, 6, "D4", 62), (32.0, 6, "D4", 58), (64.0, 6, "D5", 56), (80.0, 6, "A3", 52)], L, -27)
    timp = part(TIMP, [(63.5, 2, "D2", 50), (64.0, 3, "D2", 78), (84.0, 3, "A1", 60), (88.0, 3, "D2", 66)], L, -26)
    x = mix([strings, bassp, cello, oohs, choir, harp, harp2, bell, timp])
    return master(x, L, -18.5, 4.8, 0.5), L


# ───────── 2. 은신처 「꺼지지 않는 불」 — 가단조, 3/4, ♩=72, 40마디 100초 ─────────
def home():
    beat = 60.0 / 72.0
    bar = 3 * beat
    L = 40 * bar
    CH = {
        "Am": ["A2", "E3", "A3", "C4"], "F": ["F2", "C3", "F3", "A3"], "C": ["C3", "G3", "C4", "E4"],
        "Em": ["E2", "B2", "E3", "G3"], "Dm": ["D3", "A3", "D4", "F4"], "E": ["E2", "B2", "E3", "G#3"],
        "G": ["G2", "D3", "G3", "B3"],
    }
    seq = ["Am"] * 4 + ["F"] * 4 + ["C"] * 4 + ["Em"] * 4 + ["Am"] * 4 + ["F"] * 4 + ["Dm"] * 4 + ["E"] * 4 + \
          ["F", "F", "G", "G"] + ["Am"] * 4
    prog = [(3, CH[c]) for c in seq]
    harp = part(HARP, arp(prog, beat, 0.5, [0, 1, 2, 3, 2, 1], 62, dur=1.6, accent=[8, 0, 0, 4, 0, 0]), L, -21, p=-0.1)
    pad_prog = []
    for i in range(0, 40, 4):
        chunk = seq[i:i + 4]
        if len(set(chunk)) == 1:
            pad_prog.append((12, CH[chunk[0]][1:]))
        else:
            pad_prog.append((6, CH[chunk[0]][1:]))
            pad_prog.append((6, CH[chunk[2]][1:]))
    pad = part(SLOW, chords_to_notes(pad_prog, beat, 56), L, -27, lowpass=2600,
               env=curve([(0, 0.6), (20, 0.8), (40, 1.0), (80, 1.1), (L - 6, 0.9), (L, 0.6)], L + 8))
    roots = []
    for i in range(0, 40, 2):
        r = n(CH[seq[i]][0])
        roots.append((6, [r - 12 if r > n("A2") else r]))
    bass = part(BASS, chords_to_notes(roots, beat, 60), L, -25, lowpass=700)
    mel = ("r:12 | r:12 "
           "| E4:3 | G4:2 E4:1 | D4:3 | C4:3 "
           "| B3:3 | E4:2 D4:1 | B3:6 "
           "| A3:2 C4:1 | E4:3 | A4:2 G4:1 | E4:3 "
           "| F4:3 | A4:2 G4:1 | F4:3 | C4:3 "
           "| D4:2 F4:1 | A4:3 | G4:2 F4:1 | D4:3 "
           "| E4:3 | G#4:2 A4:1 | B4:6 "
           "| C5:3 | A4:3 | B4:3 | D5:2 B4:1 "
           "| A4:8 r:4")
    cello = part(CELLO, melody(mel, beat, 0.0, 74), L, -21, p=0.12)
    oohs = part(OOHS, chords_to_notes([(48, []), (12, ["E4", "A4"]), (12, ["F4", "A4"]), (12, ["F4", "A4"]), (12, ["E4", "G#4"]),
                                       (6, ["F4", "C5"]), (6, ["G4", "B4"]), (12, ["E4", "A4"])], beat, 52),
                L, -29, lowpass=3000)
    bell = part(BELL, [(0.0, 5, "A4", 44), (16 * bar, 5, "E5", 40), (36 * bar, 5, "A4", 44)], L, -31)
    x = mix([harp, pad, bass, cello, oohs, bell])
    return master(x, L, -20.0, 3.6, 0.35), L


# ───────── 3. 미궁 얕은 층 「어둠의 미궁」 — 거의 고요, 120초 ─────────
def dungeon_a():
    L = 120.0
    drone = part(BASS, [(0.5, 26, "D2", 60), (24, 28, "D2", 56), (50, 26, "D2", 60), (74, 24, "D2", 56), (96, 23.6, "D2", 58),
                        (12, 30, "A2", 44), (62, 30, "A2", 44)], L, -23, lowpass=500,
                 env=curve([(0, 0.7), (14, 1.0), (26, 0.8), (40, 1.0), (52, 0.8), (66, 1.0), (78, 0.8), (90, 1.0), (104, 0.9), (118, 0.6), (128, 0.6)], L + 8))
    pad = part(PAD, [(1, 56, "D3", 50), (1, 56, "A3", 46), (60, 59.5, "D3", 50), (60, 59.5, "A3", 46)], L, -30, lowpass=900)

    def swell(t, d, ks, v=58):
        return [(t, d, k, v) for k in ks]

    sw = swell(8, 14, ["D3", "A3", "F4"]) + swell(30, 14, ["Bb2", "F3", "D4"]) + swell(52, 14, ["D3", "G3", "Bb3"]) + \
        swell(76, 14, ["D3", "A3", "E4"]) + swell(98, 15, ["D3", "A3", "F4"])
    e = []
    for t in (8, 30, 52, 76, 98):
        e += [(t, 0.0), (t + 6, 1.0), (t + 10, 0.9), (t + 16, 0.0)]
    e = [(0, 0.0)] + e + [(L + 8, 0.0)]
    strings = part(SLOW, sw, L, -25, lowpass=2400, env=curve(e, L + 8))
    ch = [(20, 9, "A4", 60), (44, 9, "F4", 58), (66, 9, "D5", 56), (88, 5.2, "E4", 56), (93, 7, "D4", 56), (110, 7, "A4", 50)]
    ce = [(0, 0.0)]
    for t, d in ((20, 9), (44, 9), (66, 9), (88, 12), (110, 7)):
        ce += [(t, 0.0), (t + d * 0.5, 1.0), (t + d + 1.5, 0.0)]
    ce += [(L + 8, 0.0)]
    choir = part(CHOIR, ch, L, -27, lowpass=2600, env=curve(ce, L + 8), p=-0.2)
    bell = part(BELL, [(36, 8, "D4", 50), (84, 8, "A3", 46)], L, -30, p=0.3)
    boom = part(TAIKO, [(58, 3, "D2", 70), (109, 3, "D2", 60)], L, -27, lowpass=400)
    harp = part(HARP, [(15, 5, "D3", 48), (16.2, 5, "A3", 44), (71, 5, "A3", 46), (72.4, 5, "F4", 42), (73.6, 5, "E4", 40)], L, -31, p=-0.3)
    x = mix([drone, pad, strings, choir, bell, boom, harp])
    return master(x, L, -24.0, 6.0, 0.8, bright=0.3, hicut=7000), L


# ───────── 4. 미궁 깊은 층 「깊은 곳」 — 더 낮고 불안, 120초 ─────────
def dungeon_b():
    L = 120.0
    drone = part(BASS, [(0.5, 28, "C#2", 62), (26, 30, "C#2", 58), (54, 28, "C#2", 62), (80, 38, "C#2", 58),
                        (40, 20, "G#1", 50), (96, 20, "G#1", 50)], L, -25, lowpass=700)
    mid = part(CELLO, [(2, 30, "C#3", 50), (36, 30, "C#3", 46), (68, 28, "C#3", 50), (98, 21, "G#2", 46)], L, -29, lowpass=1200,
               env=curve([(0, 0.5), (16, 1.0), (34, 0.6), (50, 1.0), (66, 0.6), (82, 1.0), (98, 0.7), (110, 1.0), (128, 0.5)], L + 8))
    tuba = part(TUBA, [(18, 10, "C#2", 44), (70, 10, "C#2", 44), (100, 9, "D2", 40)], L, -30, lowpass=350,
                env=curve([(0, 0), (18, 0), (23, 1), (28, 0), (70, 0), (75, 1), (80, 0), (100, 0), (105, 1), (109, 0), (L + 8, 0)], L + 8))
    organ = part(ORGAN, [(1, 58, "C#2", 40), (60, 58, "C#2", 40)], L, -33, lowpass=260)

    tr = [(10, 12, "C#3", 60), (10, 12, "D3", 56), (34, 12, "G#3", 58), (34, 12, "A3", 54), (58, 13, "C#4", 56), (58, 13, "G3", 54),
          (84, 12, "D3", 58), (84, 12, "G#3", 54), (104, 11, "C#3", 56), (104, 11, "E3", 52)]
    te = [(0, 0.0)]
    for t in (10, 34, 58, 84, 104):
        te += [(t, 0.0), (t + 7, 1.0), (t + 9, 0.8), (t + 13, 0.0)]
    te += [(L + 8, 0.0)]
    trem = part(TREM, tr, L, -26, lowpass=2800, env=curve(te, L + 8))
    ch = [(22, 10, "G#3", 58), (46, 10, "G3", 56), (72, 10, "C#4", 54), (72, 10, "G#3", 54), (96, 10, "D4", 52), (114, 5, "C#4", 48)]
    ce = [(0, 0.0)]
    for t in (22, 46, 72, 96, 114):
        ce += [(t, 0.0), (t + 5, 1.0), (t + 11, 0.0)]
    ce += [(L + 8, 0.0)]
    choir = part(SPACE, ch, L, -29, lowpass=2200, env=curve(sorted(ce), L + 8), p=0.2)
    choir2 = part(CHOIR, [(46, 10, "C#3", 54), (96, 10, "C#3", 52)], L, -30, lowpass=1500, env=curve(sorted(ce), L + 8), p=-0.25)
    rev = part(REVCYM, [(30.6, 3.4, "C4", 70), (80.2, 3.4, "C4", 66)], L, -31, lowpass=5000, tail=2.0)
    boom = part(TAIKO, [(34, 3, "C#2", 84), (84, 3, "C#2", 80), (62, 3, "C#2", 56)], L, -24, lowpass=380)
    bell = part(BELL, [(50, 8, "C#4", 48), (51.6, 8, "G3", 40), (112, 8, "C#3", 46)], L, -31, p=-0.3)
    x = mix([drone, mid, tuba, organ, trem, choir, choir2, rev, boom, bell])
    return master(x, L, -23.5, 6.5, 0.85, bright=0.25, hicut=6500), L


# ───────── 5. 황혼 「혼령이 온다」 — ♩=90, 24마디 64초 ─────────
def dusk():
    beat = 60.0 / 90.0
    bar = 4 * beat
    L = 24 * bar
    hb = []
    for b in range(24):
        v = 74 if b >= 4 else 60
        hb += [(b * bar, 1.0, "D2", v), (b * bar + beat * 0.75, 1.0, "D2", v - 18)]
        if b >= 12:
            hb += [(b * bar + beat * 2.5, 1.0, "D2", v - 24)]
    taiko = part(TAIKO, hb, L, -22, lowpass=600)
    trem_low = part(TREM, chords_to_notes([(32, ["D3", "A3"]), (32, ["D3", "A3"]), (16, ["D3", "Bb3"]), (16, ["D3", "A3"])], beat, 60),
                    L, -25, lowpass=2600,
                    env=curve([(0, 0.6), (bar * 8, 0.9), (bar * 16, 1.0), (bar * 22, 1.1), (L, 0.6), (L + 8, 0.6)], L + 8))
    line = melody("r:16 | D4:8 Eb4:8 | F4:8 Eb4:8 | D4:8 F4:8 | G4:4 Ab4:4 A4:8 | D4:8 r:8", beat, 0.0, 64, legato=1.0)
    trem_hi = part(TREM, line, L, -26, lowpass=3200, p=0.2,
                   env=curve([(0, 0.7), (bar * 12, 1.0), (bar * 20, 1.15), (L, 0.7), (L + 8, 0.7)], L + 8))
    ost = "D3:.5 D3:.5 F3:.5 D3:.5 Eb3:.5 D3:.5 C3:.5 D3:.5 "
    ost_notes = melody("r:16 " + ost * 20, beat, 0.0, 62, legato=0.8)
    low = part(FAST, ost_notes, L, -25, lowpass=1800, p=-0.2,
               env=curve([(0, 0.0), (bar * 4, 0.6), (bar * 12, 1.0), (bar * 22, 1.0), (L, 0.5), (L + 8, 0.5)], L + 8))
    horns = part(HORNS, [(8 * bar, 2 * bar, "A3", 62), (10 * bar, 2 * bar, "Bb3", 62), (16 * bar, 2 * bar, "D4", 68),
                         (18 * bar, 2 * bar, "Eb4", 68), (16 * bar, 4 * bar, "A3", 60), (20 * bar, 3.5 * bar, "A3", 62),
                         (20 * bar, 3.5 * bar, "D3", 62)], L, -26, lowpass=2400)
    choir = part(CHOIR, [(12 * bar, 2 * bar, "A4", 60), (14 * bar, 2 * bar, "Bb4", 60), (16 * bar, 4 * bar, "A4", 64),
                         (16 * bar, 4 * bar, "D5", 60), (20 * bar, 3.6 * bar, "D5", 62), (20 * bar, 3.6 * bar, "A4", 60)],
                 L, -26, lowpass=3200)
    bass = part(BASS, chords_to_notes([(32, ["D2"]), (32, ["D2"]), (16, ["Bb1"]), (16, ["D2"])], beat, 64), L, -23, lowpass=500)
    bell = part(BELL, [(0, 6, "D3", 70), (8 * bar, 6, "D3", 62), (16 * bar, 6, "D3", 66)], L, -27)
    rev = part(REVCYM, [(8 * bar - 3.0, 3.0, "C4", 66), (16 * bar - 3.0, 3.0, "C4", 72)], L, -31, tail=2.0)
    x = mix([taiko, trem_low, trem_hi, low, horns, choir, bass, bell, rev])
    return master(x, L, -18.0, 3.6, 0.35, bright=0.35, hicut=8000), L


# ───────── 6. 보스 「무덤지기」 — 라단조, ♩=108, 36마디 80초 ─────────
def boss():
    beat = 60.0 / 108.0
    bar = 4 * beat
    L = 36 * bar
    ROOT = {"Dm": "D2", "Bb": "Bb1", "A": "A1", "Gm": "G1", "C": "C2", "Eb": "Eb2"}
    TRI = {"Dm": ["D4", "F4", "A4"], "Bb": ["D4", "F4", "Bb4"], "A": ["C#4", "E4", "A4"], "Gm": ["D4", "G4", "Bb4"],
           "C": ["E4", "G4", "C5"], "Eb": ["Eb4", "G4", "Bb4"]}
    seq = ["Dm", "Dm", "Dm", "Dm",
           "Dm", "Dm", "Bb", "A",
           "Dm", "Gm", "Bb", "A",
           "Bb", "C", "Dm", "Dm",
           "Gm", "Dm", "Eb", "A",
           "Dm", "Dm", "Gm", "A",
           "Dm", "Bb", "Gm", "A",
           "Bb", "C", "Dm", "Gm",
           "Eb", "A", "Dm", "A"]
    quiet = set(range(20, 24))                    # 6번째 묶음: 숨 고르기
    ost, timp, taiko, lowb = [], [], [], []
    for b, c in enumerate(seq):
        r = n(ROOT[c])
        t0 = b * bar
        pat = [r, r, r + 12, r, r, r + 7, r, r + 12]
        acc = [16, 0, 0, 12, 0, 0, 12, 0]
        for i in range(8):
            ost.append((t0 + i * beat * 0.5, beat * 0.42, pat[i] + 12, 70 + acc[i] - (14 if b in quiet else 0)))
        if b not in quiet:
            for i, v in ((0, 104), (3, 84), (6, 92)):
                timp.append((t0 + i * beat * 0.5, 1.2, r + 12 if r < n("C2") else r, v))
            taiko.append((t0, 1.5, "D2", 96))
            taiko.append((t0 + beat * 3, 1.0, "D2", 70))
        else:
            timp.append((t0, 1.5, r + 12 if r < n("C2") else r, 70))
        if b >= 4:
            lowb.append((t0, bar * 0.98, r + 12, 78 if b not in quiet else 56))
            lowb.append((t0, bar * 0.98, r, 74 if b not in quiet else 52))
    for b in (3, 7, 19, 23, 27, 35):              # 묶음 끝의 큰북 굴림
        t0 = b * bar + beat * 2
        for i in range(8):
            rr = n(ROOT[seq[(b + 1) % 36]])
            timp.append((t0 + i * beat * 0.25, 0.5, rr + 12 if rr < n("C2") else rr, 56 + i * 7))
    strings_lo = part(FAST, ost, L, -21, lowpass=2600, p=-0.15)
    timpp = part(TIMP, timp, L, -20)
    taikop = part(TAIKO, taiko, L, -22, lowpass=900)
    tuba = part(TUBA, [x for x in lowb if x[2] < n("C3")], L, -24, lowpass=700)
    tromb = part(TROMBONE, [x for x in lowb if x[2] >= n("A2")], L, -25, lowpass=1800)
    theme = ("r:16 "
             "| D4:2 F4:1 E4:1 | D4:3 A3:1 | Bb3:2 D4:1 F4:1 | E4:3 C#4:1 "
             "| D4:2 A4:2 | G4:3 F4:1 | F4:2 D4:1 Bb3:1 | A3:2 C#4:1 E4:1 "
             "| D4:2 F4:2 | E4:2 G4:2 | A4:4 | A4:2 r:2 "
             "| Bb4:2 A4:1 G4:1 | A4:2 F4:2 | G4:2 Eb4:1 G4:1 | A4:2 E4:2 "
             "| r:16 "
             "| D4:2 F4:1 E4:1 | D4:3 Bb3:1 | G3:2 Bb3:1 D4:1 | E4:3 C#4:1 "
             "| D4:2 F4:2 | E4:2 G4:2 | F4:3 E4:1 | D4:2 Bb3:2 "
             "| G3:2 Bb3:1 Eb4:1 | E4:2 C#4:2 | D4:4 | A3:2 C#4:1 E4:1")
    horns = part(HORNS, melody(theme, beat, 0.0, 86), L, -21, lowpass=3500)
    hi = ("r:96 "
          "| D5:2 F5:1 E5:1 | D5:3 Bb4:1 | G4:2 Bb4:1 D5:1 | E5:3 C#5:1 "
          "| D5:2 F5:2 | E5:2 G5:2 | F5:3 E5:1 | D5:2 Bb4:2 "
          "| G4:2 Bb4:1 Eb5:1 | E5:2 C#5:2 | D5:4 | A4:2 C#5:1 E5:1")
    brass = part(BRASS, melody(hi, beat, 0.0, 84), L, -24, lowpass=4200, p=0.15)
    ch_notes = []
    for b, c in enumerate(seq):
        if 8 <= b < 20 or b >= 24:
            for k in TRI[c]:
                ch_notes.append((b * bar, bar * 0.97, k, 76))
        elif b in quiet:
            ch_notes.append((b * bar, bar * 0.97, n(TRI[c][0]) - 12, 60))
            ch_notes.append((b * bar, bar * 0.97, n(TRI[c][2]) - 12, 58))
    choir = part(CHOIR, ch_notes, L, -22, lowpass=4000)
    hi_str = []
    for b, c in enumerate(seq):
        if b >= 24 or 12 <= b < 20:
            hi_str.append((b * bar, bar, n(TRI[c][2]) + 12, 66))
            hi_str.append((b * bar, bar, n(TRI[c][1]) + 12, 62))
        elif b in quiet:
            hi_str.append((b * bar, bar, TRI[c][0], 50))
    trem = part(TREM, hi_str, L, -26, lowpass=4500, p=0.2)
    bell = part(BELL, [(4 * bar, 5, "D4", 76), (24 * bar, 5, "D4", 84), (28 * bar, 5, "D5", 70), (32 * bar, 5, "D4", 76)], L, -26)
    rev = part(REVCYM, [(4 * bar - 2.6, 2.6, "C4", 72), (24 * bar - 2.6, 2.6, "C4", 80)], L, -30, tail=2.0)
    x = mix([strings_lo, timpp, taikop, tuba, tromb, horns, brass, choir, trem, bell, rev])
    return master(x, L, -15.5, 2.6, 0.25, bright=0.45, hicut=10000), L


# ───────── 짧은 곡: 쓰러짐 · 탈출 성공 ─────────
def death():
    L = 6.0
    strings = part(SLOW, [(0.1, 4.6, "D2", 70), (0.1, 4.6, "A2", 66), (0.1, 4.6, "F3", 64), (0.1, 2.2, "D4", 60), (2.2, 2.6, "C#4", 56)],
                   L, -21, env=curve([(0, 0.4), (0.9, 1.0), (2.5, 0.85), (5.0, 0.0), (12, 0.0)], 12))
    cello = part(CELLO, melody("F4:1.4 E4:1.2 D4:2.2", 1.0, 0.3, 74), L, -22,
                 env=curve([(0, 1), (3.5, 0.9), (5.0, 0.0), (12, 0.0)], 12))
    bell = part(BELL, [(0.0, 6, "D3", 84), (0.0, 6, "A2", 66)], L, -22)
    drum = part(TAIKO, [(0.0, 3, "D2", 100)], L, -21, lowpass=500)
    timp = part(TIMP, [(0.02, 3, "D2", 84)], L, -24)
    choir = part(CHOIR, [(0.4, 4.0, "D3", 60), (0.4, 4.0, "A3", 58)], L, -26, lowpass=2200,
                 env=curve([(0, 0), (1.5, 1.0), (4.8, 0.0), (12, 0.0)], 12))
    x = mix([strings, cello, bell, drum, timp, choir])
    x = master(x, L, -17.0, 4.5, 0.5, loop=False)
    k = int(9.5 * SR)
    x = x[:k]
    f = int(2.0 * SR)
    x[-f:] *= np.linspace(1, 0, f)[:, None] ** 2
    return x, None


def extract():
    L = 5.0
    harp = part(HARP, [(0.00, 4, "D3", 74), (0.12, 4, "A3", 70), (0.24, 4, "D4", 70), (0.36, 4, "F#4", 70),
                       (0.48, 4, "A4", 72), (0.62, 4, "D5", 76), (0.80, 4, "F#5", 70)], L, -21, p=0.15)
    strings = part(SLOW, [(0.3, 3.8, "D3", 66), (0.3, 3.8, "A3", 64), (0.3, 3.8, "F#4", 64), (0.3, 3.8, "A4", 62), (0.3, 3.8, "D5", 60)],
                   L, -22, env=curve([(0, 0.3), (1.4, 1.0), (2.6, 0.9), (4.4, 0.0), (12, 0.0)], 12))
    choir = part(CHOIR, [(0.5, 3.4, "A4", 62), (0.5, 3.4, "D5", 60), (0.5, 3.4, "F#4", 58)], L, -25, lowpass=3600,
                 env=curve([(0, 0), (1.6, 1.0), (4.2, 0.0), (12, 0.0)], 12))
    bell = part(BELL, [(0.62, 5, "D5", 60), (0.0, 5, "D4", 52)], L, -26)
    bass = part(BASS, [(0.3, 3.6, "D2", 64)], L, -25, lowpass=600)
    x = mix([harp, strings, choir, bell, bass])
    x = master(x, L, -17.0, 4.0, 0.42, loop=False)
    k = int(8.5 * SR)
    x = x[:k]
    f = int(2.0 * SR)
    x[-f:] *= np.linspace(1, 0, f)[:, None] ** 2
    return x, None


TRACKS = {"title": (title, 4), "home": (home, 4), "dungeon_a": (dungeon_a, 3), "dungeon_b": (dungeon_b, 3),
          "dusk": (dusk, 4), "boss": (boss, 4), "death": (death, 4), "extract": (extract, 4)}

if __name__ == "__main__":
    want = sys.argv[1:] or list(TRACKS)
    for name in want:
        fn, q = TRACKS[name]
        x, L = fn()
        path = save(x, "music/" + name, quality=q)
        print("%-10s %6.1f초  크기 %5.1f LUFS  최대 %.2f  %s" % (name, len(x) / SR, lufs(x), np.abs(x).max(), path))
