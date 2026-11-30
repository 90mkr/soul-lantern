class_name Sfx
extends Node
## 효과음. 음원 파일 없이 수식으로 소리를 만들어 쓴다(임시). 진짜 음원이 생기면 이 파일만 바꾸면 된다.

const RATE := 22050
var streams: Dictionary = {}
var players: Array[AudioStreamPlayer] = []
var last_ms: Dictionary = {}
var idx := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)
	_build()

func play(sname: String, vol_db := 0.0, pitch := 1.0, jitter := 0.07) -> void:
	if not streams.has(sname):
		return
	var now := Time.get_ticks_msec()
	if now - int(last_ms.get(sname, -1000)) < 45:
		return
	last_ms[sname] = now
	var p := players[idx]
	idx = (idx + 1) % players.size()
	p.stream = streams[sname]
	var vol := float(Game.settings.get("sfx", 0.8))
	if vol <= 0.01:
		return
	p.volume_db = -7.0 + vol_db + linear_to_db(vol / 0.8)
	p.pitch_scale = maxf(0.3, pitch + randf_range(-jitter, jitter))
	p.play()

## layers: {w: sine|noise|saw|square, f0, f1, amp, decay, attack, delay, lp0, lp1}
func _synth(dur: float, layers: Array) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for L: Dictionary in layers:
		var w := String(L.get("w", "sine"))
		var f0 := float(L.get("f0", 440.0))
		var f1 := float(L.get("f1", f0))
		var amp := float(L.get("amp", 0.5))
		var decay := float(L.get("decay", 10.0))
		var attack := float(L.get("attack", 0.002))
		var start := int(float(L.get("delay", 0.0)) * RATE)
		var lp0 := float(L.get("lp0", 1.0))
		var lp1 := float(L.get("lp1", lp0))
		var phase := 0.0
		var y := 0.0
		var len := n - start
		for i in range(maxi(0, len)):
			var t := float(i) / RATE
			var u := float(i) / float(maxi(1, len))
			var f := f0 * pow(f1 / f0, u) if f0 > 0.0 else 0.0
			phase += f / RATE
			var s := 0.0
			match w:
				"sine": s = sin(phase * TAU)
				"saw": s = fposmod(phase, 1.0) * 2.0 - 1.0
				"square": s = 1.0 if fposmod(phase, 1.0) < 0.5 else -1.0
				"noise":
					y += lerpf(lp0, lp1, u) * (randf_range(-1.0, 1.0) - y)
					s = y
			var e := exp(-decay * t) * minf(1.0, t / attack)
			buf[start + i] += s * amp * e
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var fade := minf(1.0, float(n - i) / 200.0)
		data.encode_s16(i * 2, int(clampf(buf[i] * fade, -1.0, 1.0) * 30000.0))
	var st := AudioStreamWAV.new()
	st.format = AudioStreamWAV.FORMAT_16_BITS
	st.mix_rate = RATE
	st.stereo = false
	st.data = data
	return st

func _build() -> void:
	streams["swing"] = _synth(0.15, [{"w": "noise", "amp": 0.55, "decay": 14.0, "attack": 0.035, "lp0": 0.12, "lp1": 0.55}])
	streams["swing_heavy"] = _synth(0.26, [{"w": "noise", "amp": 0.7, "decay": 9.0, "attack": 0.07, "lp0": 0.06, "lp1": 0.4}, {"w": "sine", "f0": 220, "f1": 90, "amp": 0.2, "decay": 12.0, "attack": 0.04}])
	streams["hit"] = _synth(0.16, [{"w": "sine", "f0": 190, "f1": 65, "amp": 0.95, "decay": 26.0}, {"w": "noise", "amp": 0.6, "decay": 55.0, "lp0": 0.7}, {"w": "square", "f0": 95, "f1": 50, "amp": 0.18, "decay": 30.0}])
	streams["hit_heavy"] = _synth(0.3, [{"w": "sine", "f0": 130, "f1": 42, "amp": 1.0, "decay": 13.0}, {"w": "noise", "amp": 0.75, "decay": 30.0, "lp0": 0.5, "lp1": 0.15}, {"w": "square", "f0": 80, "f1": 36, "amp": 0.28, "decay": 16.0}])
	streams["crit"] = _synth(0.34, [{"w": "sine", "f0": 150, "f1": 45, "amp": 1.0, "decay": 14.0}, {"w": "noise", "amp": 0.7, "decay": 34.0, "lp0": 0.8, "lp1": 0.2}, {"w": "sine", "f0": 2100, "f1": 1500, "amp": 0.3, "decay": 16.0}, {"w": "sine", "f0": 3150, "amp": 0.14, "decay": 22.0}])
	streams["kill"] = _synth(0.36, [{"w": "sine", "f0": 320, "f1": 50, "amp": 0.85, "decay": 11.0}, {"w": "noise", "amp": 0.55, "decay": 16.0, "lp0": 0.45, "lp1": 0.08}, {"w": "sine", "f0": 900, "f1": 1800, "amp": 0.16, "decay": 9.0, "delay": 0.05}])
	streams["block"] = _synth(0.22, [{"w": "sine", "f0": 820, "amp": 0.3, "decay": 24.0}, {"w": "sine", "f0": 1310, "amp": 0.26, "decay": 26.0}, {"w": "sine", "f0": 2130, "amp": 0.2, "decay": 30.0}, {"w": "noise", "amp": 0.5, "decay": 80.0}])
	streams["perfect"] = _synth(0.6, [{"w": "sine", "f0": 1240, "amp": 0.3, "decay": 7.0}, {"w": "sine", "f0": 1860, "amp": 0.26, "decay": 8.0}, {"w": "sine", "f0": 2790, "amp": 0.2, "decay": 10.0}, {"w": "sine", "f0": 3720, "amp": 0.12, "decay": 12.0}, {"w": "noise", "amp": 0.6, "decay": 70.0}])
	streams["hurt"] = _synth(0.24, [{"w": "sine", "f0": 115, "f1": 55, "amp": 0.95, "decay": 16.0}, {"w": "noise", "amp": 0.55, "decay": 26.0, "lp0": 0.3}])
	streams["coin"] = _synth(0.24, [{"w": "sine", "f0": 1320, "amp": 0.32, "decay": 34.0}, {"w": "sine", "f0": 1760, "amp": 0.34, "decay": 15.0, "delay": 0.06}])
	streams["item"] = _synth(0.4, [{"w": "sine", "f0": 660, "amp": 0.3, "decay": 16.0}, {"w": "sine", "f0": 880, "amp": 0.3, "decay": 14.0, "delay": 0.07}, {"w": "sine", "f0": 1320, "amp": 0.32, "decay": 9.0, "delay": 0.14}])
	streams["potion"] = _synth(0.28, [{"w": "sine", "f0": 380, "f1": 820, "amp": 0.4, "decay": 8.0, "attack": 0.02}])
	streams["levelup"] = _synth(0.9, [{"w": "sine", "f0": 523, "amp": 0.3, "decay": 6.0}, {"w": "sine", "f0": 659, "amp": 0.3, "decay": 6.0, "delay": 0.09}, {"w": "sine", "f0": 784, "amp": 0.3, "decay": 6.0, "delay": 0.18}, {"w": "sine", "f0": 1047, "amp": 0.34, "decay": 4.5, "delay": 0.27}])
	streams["awaken"] = _synth(0.75, [{"w": "sine", "f0": 80, "f1": 340, "amp": 0.6, "decay": 3.0, "attack": 0.05}, {"w": "noise", "amp": 0.45, "decay": 4.0, "attack": 0.1, "lp0": 0.08, "lp1": 0.6}, {"w": "sine", "f0": 1200, "f1": 2400, "amp": 0.18, "decay": 4.0, "attack": 0.1}])
	streams["dash"] = _synth(0.28, [{"w": "noise", "amp": 0.7, "decay": 8.0, "attack": 0.03, "lp0": 0.15, "lp1": 0.75}])
	streams["shout"] = _synth(0.5, [{"w": "saw", "f0": 118, "f1": 88, "amp": 0.42, "decay": 5.0, "attack": 0.03}, {"w": "saw", "f0": 177, "f1": 132, "amp": 0.22, "decay": 6.0, "attack": 0.03}, {"w": "noise", "amp": 0.35, "decay": 6.0, "attack": 0.04, "lp0": 0.14}])
	streams["wave"] = _synth(0.22, [{"w": "sine", "f0": 950, "f1": 280, "amp": 0.26, "decay": 12.0}, {"w": "noise", "amp": 0.4, "decay": 14.0, "attack": 0.02, "lp0": 0.6, "lp1": 0.2}])
	streams["slam"] = _synth(0.5, [{"w": "sine", "f0": 72, "f1": 32, "amp": 1.0, "decay": 7.0}, {"w": "noise", "amp": 0.8, "decay": 11.0, "lp0": 0.3, "lp1": 0.06}])
	streams["empower"] = _synth(0.3, [{"w": "sine", "f0": 700, "f1": 1400, "amp": 0.3, "decay": 9.0, "attack": 0.02}])
