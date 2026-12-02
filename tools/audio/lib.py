"""소리 만들기 공용 도구 (배경 음악·효과음 둘 다 씀).

- 악기 소리: GeneralUser GS 음원(무료, 음악 제작에 자유롭게 쓸 수 있음)을 tinysoundfont로 연주해 녹음한다.
  음원 파일은 저장소에 넣지 않는다. 환경 변수 SF2 로 위치를 알려 준다.
  받는 곳: https://github.com/mrbumpy409/GeneralUser-GS
- 효과음: numpy 수식으로 직접 합성한다.
- 결과: assets/audio/ 아래 .ogg 파일 (ffmpeg libvorbis).
"""
import os
import subprocess
import numpy as np
from scipy import signal
from scipy.io import wavfile

SR = 44100
SF2 = os.environ.get("SF2", "/home/claude/mrbumpy409/generaluser-gs/GeneralUser-GS.sf2")
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "audio")

_NOTE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def n(name):
    """'D3', 'Bb2', 'C#4' → 미디 번호 (C4 = 60)."""
    if isinstance(name, int):
        return name
    p = _NOTE[name[0]]
    i = 1
    while name[i] in "#b":
        p += 1 if name[i] == "#" else -1
        i += 1
    return 12 * (int(name[i:]) + 1) + p


def hz(name):
    return 440.0 * 2 ** ((n(name) - 69) / 12.0)


def db(x):
    return 10 ** (x / 20.0)


# ───────── 악기 연주 ─────────
_synth_cache = {}


def play(program, notes, length, bank=0, drums=False, tail=4.0):
    """notes: [(시작초, 길이초, 음, 세기 1~127)] → 스테레오 (n, 2) float.
    length 초 + tail 초만큼 녹음한다 (음이 꺼지는 꼬리를 담으려고)."""
    import tinysoundfont
    key = (program, bank, drums)
    syn = tinysoundfont.Synth(gain=0, samplerate=SR)
    sf = syn.sfload(SF2)
    syn.program_select(0, sf, bank, program, drums)
    ev = []
    for (t, d, k, v) in notes:
        k = n(k)
        ev.append((t, 1, k, int(max(1, min(127, v)))))
        ev.append((t + d, 0, k, 0))
    ev.sort(key=lambda e: (e[0], e[1]))
    total = int((length + tail) * SR)
    out = np.zeros((total, 2), dtype=np.float32)
    pos = 0
    for (t, on, k, v) in ev:
        at = min(total, int(t * SR))
        if at > pos:
            buf = syn.generate(at - pos)
            out[pos:at] = np.frombuffer(bytes(buf), dtype=np.float32).reshape(-1, 2)
            pos = at
        if on:
            syn.noteon(0, k, v)
        else:
            syn.noteoff(0, k)
    if pos < total:
        buf = syn.generate(total - pos)
        out[pos:] = np.frombuffer(bytes(buf), dtype=np.float32).reshape(-1, 2)
    return out.astype(np.float64)


def melody(text, beat, start=0.0, vel=80, legato=0.96, transpose=0):
    """'A3:2 D4:2 | F4:3 E4:1 | r:4' (음:박) → notes. '|'는 보기 좋으라고 넣는 마디 줄."""
    notes = []
    t = start
    for tok in text.replace("|", " ").split():
        name, _, d = tok.partition(":")
        d = float(d) * beat
        if name != "r":
            v = vel
            if "!" in name:          # 'D4!' = 세게
                name = name.replace("!", "")
                v = vel + 14
            notes.append((t, d * legato, n(name) + transpose, v))
        t += d
    return notes


# ───────── 걸러 내기·울림 ─────────
def _sos(kind, f, order=2):
    return signal.butter(order, np.asarray(f) / (SR / 2), btype=kind, output="sos")


def lp(x, f, order=2):
    return signal.sosfilt(_sos("low", f, order), x, axis=0)


def hp(x, f, order=2):
    return signal.sosfilt(_sos("high", f, order), x, axis=0)


def bp(x, f0, f1, order=2):
    return signal.sosfilt(_sos("band", [f0, f1], order), x, axis=0)


def stereo(x):
    return x if x.ndim == 2 else np.stack([x, x], axis=1)


def pan(x, p):
    """p: -1(왼쪽) ~ 1(오른쪽)"""
    x = stereo(x)
    a = (p + 1) * np.pi / 4
    y = x.copy()
    y[:, 0] *= np.cos(a) * np.sqrt(2)
    y[:, 1] *= np.sin(a) * np.sqrt(2)
    return y


_ir_cache = {}


def ir(rt60=4.0, predelay=0.03, bright=0.5, seed=7):
    """돌로 된 큰 방의 울림. 높은 소리는 빨리 사라진다."""
    key = (rt60, predelay, bright, seed)
    if key in _ir_cache:
        return _ir_cache[key]
    rng = np.random.default_rng(seed)
    ln = int(rt60 * 1.3 * SR)
    t = np.arange(ln) / SR
    out = np.zeros((ln, 2))
    for ch in range(2):
        w = rng.standard_normal(ln)
        low = lp(w, 400) * np.exp(-6.9 * t / (rt60 * 1.15))
        mid = bp(w, 400, 3500) * np.exp(-6.9 * t / rt60)
        high = hp(w, 3500) * np.exp(-6.9 * t / (rt60 * (0.25 + 0.35 * bright))) * (0.35 + 0.5 * bright)
        y = low * 1.1 + mid + high
        y *= np.minimum(1.0, t / 0.012)          # 첫 울림이 부드럽게 올라오게
        out[:, ch] = y
    pd = int(predelay * SR)
    out = np.concatenate([np.zeros((pd, 2)), out])
    out /= np.sqrt((out ** 2).sum(axis=0).mean())
    _ir_cache[key] = out
    return out


def reverb(x, wet=0.3, rt60=4.0, predelay=0.03, bright=0.5, seed=7, dry=1.0, send_hp=140.0):
    x = stereo(x)
    h = ir(rt60, predelay, bright, seed)
    s = hp(x, send_hp) if send_hp else x      # 낮은 소리는 울림에 덜 보낸다 (웅웅거려 탁해지지 않게)
    w = np.stack([signal.fftconvolve(s[:, c], h[:, c]) for c in range(2)], axis=1)
    out = np.zeros_like(w)
    out[: len(x)] = x * dry
    return out + w * wet          # wet: 울림 소리 크기 / 원래 소리 크기


def curve(points, length_s):
    """[(초, 값)] 꺾은선 → 샘플마다 값 (음량 곡선용). 부드럽게 다듬는다."""
    ts = np.array([p[0] for p in points]) * SR
    vs = np.array([p[1] for p in points])
    nn = int(length_s * SR)
    y = np.interp(np.arange(nn), ts, vs)
    return y


def gain(x, g):
    """g: 숫자 또는 샘플마다 값."""
    x = stereo(x)
    if np.isscalar(g):
        return x * g
    g = np.asarray(g)
    if len(g) < len(x):
        g = np.concatenate([g, np.full(len(x) - len(g), g[-1])])
    return x * g[: len(x), None]


def level(x, target_db=-20.0):
    """소리가 나는 구간의 평균 크기(RMS)를 target_db 로 맞춘다. 악기 음원마다 크기가 달라서 섞기 전에 맞춘다."""
    x = stereo(x)
    win = int(0.4 * SR)
    m = (x ** 2).mean(axis=1)
    if len(m) < win * 2:
        r = np.sqrt(m.mean() + 1e-12)
    else:
        c = np.cumsum(np.concatenate([[0.0], m]))
        r = np.sqrt((c[win:] - c[:-win])[:: win // 4] / win)
        act = r[r > r.max() * 0.1]            # 소리가 나는 구간만 본다 (드문드문 치는 악기가 지나치게 커지지 않게)
        r = np.percentile(act, 80) if len(act) else 0.0
    if r < 1e-7:
        return x
    return x * (db(target_db) / r)


def mix(parts, length_s=None):
    ln = max(len(p) for p in parts)
    if length_s is not None:
        ln = max(ln, int(length_s * SR))
    out = np.zeros((ln, 2))
    for p in parts:
        p = stereo(p)
        out[: len(p)] += p
    return out


def fold(x, loop_s):
    """반복 길이 뒤로 넘어간 꼬리(울림)를 맨 앞에 겹쳐서 이음매 없이 반복되게 한다."""
    L = int(round(loop_s * SR))
    x = stereo(x)
    out = x[:L].copy()
    rest = x[L:]
    while len(rest) > 0:
        k = min(L, len(rest))
        out[:k] += rest[:k]
        rest = rest[k:]
    return out


def limit(x, ceiling_db=-1.0, drive=1.0):
    """부드러운 누름: 큰 소리만 살짝 눌러 찢어지지 않게 한다."""
    x = stereo(x) * drive
    c = db(ceiling_db)
    pk = np.abs(x).max(axis=1)
    win = int(0.005 * SR)
    # 앞을 내다보는 최대값
    from scipy.ndimage import maximum_filter1d, uniform_filter1d
    env = maximum_filter1d(pk, size=win * 2 + 1)
    g = np.minimum(1.0, c / np.maximum(env, 1e-9))
    g = uniform_filter1d(g, size=win * 2 + 1)
    g = np.minimum(g, c / np.maximum(pk, 1e-9))
    return x * g[:, None]


def lufs(x):
    """ffmpeg ebur128 로 잰 전체 크기(LUFS)."""
    tmp = "/tmp/_lufs.wav"
    wavfile.write(tmp, SR, (np.clip(stereo(x), -1, 1) * 32767).astype(np.int16))
    r = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", tmp, "-af", "ebur128", "-f", "null", "-"],
                       capture_output=True, text=True)
    val = None
    for line in r.stderr.splitlines():
        line = line.strip()
        if line.startswith("I:"):
            val = float(line.split()[1])
    return val


def to_lufs(x, target):
    cur = lufs(x)
    if cur is None or cur < -69:
        return x
    return x * db(target - cur)


def save(x, rel, quality=4, mono=False):
    """assets/audio/<rel>.ogg 로 저장."""
    x = stereo(x)
    if mono:
        x = x.mean(axis=1, keepdims=True)
    peak = np.abs(x).max()
    if peak > 0.999:
        x = x / peak * 0.999
    path = os.path.normpath(os.path.join(OUT, rel + ".ogg"))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = "/tmp/_save.wav"
    for _ in range(3):
        wavfile.write(tmp, SR, (x * 32767).astype(np.int16))
        subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", tmp, "-c:a", "libvorbis",
                        "-q:a", str(quality), "-map_metadata", "-1", "-bitexact", path], check=True)
        r = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", path, "-f", "f32le", "-"], capture_output=True)
        pk = np.abs(np.frombuffer(r.stdout, dtype=np.float32)).max()
        if pk <= 0.98:                 # 압축하면서 최대 크기가 넘치면 줄여서 다시 저장
            break
        x = x * (0.95 / pk)
    return path
