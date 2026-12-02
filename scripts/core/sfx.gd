class_name Sfx
extends Node
## 효과음. assets/audio/sfx/ 의 음원(.ogg)을 튼다.
## 이름 뒤에 _1, _2 … 가 붙은 파일이 여럿이면 그중 하나를 무작위로 골라 같은 소리가 되풀이되지 않게 한다.
## 소리를 바꾸려면 같은 이름의 파일만 바꾸면 된다 (만드는 법: tools/audio/make_sfx.py).
## 음원이 없는 이름은 수식으로 만든 예전 임시 소리로 대신한다.

const DIR := "res://assets/audio/sfx/"
const BASE_DB := -6.0     # 설정 80%일 때 기본 크기
const RATE := 22050
## 음이 있는 소리(종·합창·하프 등)는 높낮이를 흔들지 않는다
const TONAL := ["levelup", "perk", "revive", "rune_set", "lantern_up", "soul_bind", "dusk", "omen", "awaken", "shout",
	"alarm", "craft", "spring", "death", "fail", "boss_roar", "ambush", "inscribe", "extract", "wraith", "enter",
	"mage_mark", "mage_circle", "mage_boom", "mage_rune", "mage_unleash"]
## 같은 소리가 너무 촘촘히 겹치지 않게 하는 최소 간격(ms). 없는 이름은 45.
const GAP_MS := {"growl": 650, "wraith": 900, "step": 140, "step_water": 140, "step_swamp": 180, "soul": 70, "ui_click": 60, "bush": 300}

var streams: Dictionary = {}       # 이름 → [AudioStream, …]
var players: Array[AudioStreamPlayer] = []
var last_ms: Dictionary = {}
var last_pick: Dictionary = {}
var idx := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 16:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)
	_load_files()
	_build_fallback()
	# 화면의 단추는 누를 때마다 가볍게 「톡」 (물건 칸은 놓는 소리가 따로 있어 뺀다)
	get_tree().node_added.connect(_on_node_added)

func _on_node_added(n: Node) -> void:
	if n is BaseButton and not (n is ItemTipButton):
		(n as BaseButton).pressed.connect(_ui_click)

func _ui_click() -> void:
	play("ui_click", -3.0, 1.0, 0.03)

## 폴더의 음원을 모두 읽는다. 내보낸 게임에서는 파일 이름이 「.ogg.import」로 보이므로 그것도 센다.
func _load_files() -> void:
	var seen := {}
	for f: String in DirAccess.get_files_at(DIR):
		var fn := f.trim_suffix(".import").trim_suffix(".remap")
		if not fn.ends_with(".ogg") or seen.has(fn):
			continue
		seen[fn] = true
	var names: Array = seen.keys()
	names.sort()
	for fn: String in names:
		var st: AudioStream = load(DIR + fn)
		if st == null:
			continue
		var key := fn.trim_suffix(".ogg")
		var us := key.rfind("_")
		if us > 0 and key.substr(us + 1).is_valid_int():      # hit_2 → hit
			key = key.substr(0, us)
		if not streams.has(key):
			streams[key] = []
		(streams[key] as Array).append(st)

func has(sname: String) -> bool:
	return streams.has(sname)

func play(sname: String, vol_db := 0.0, pitch := 1.0, jitter := 0.07) -> void:
	var list: Array = streams.get(sname, [])
	if list.is_empty():
		return
	var now := Time.get_ticks_msec()
	if now - int(last_ms.get(sname, -100000)) < int(GAP_MS.get(sname, 45)):
		return
	var vol := float(Game.settings.get("sfx", 0.8))
	if vol <= 0.01:
		return
	last_ms[sname] = now
	var k := 0
	if list.size() > 1:
		k = randi() % list.size()
		if k == int(last_pick.get(sname, -1)):
			k = (k + 1) % list.size()
		last_pick[sname] = k
	var p := _free_player()
	p.stream = list[k]
	p.volume_db = BASE_DB + vol_db + linear_to_db(vol / 0.8)
	p.pitch_scale = maxf(0.3, pitch + (0.0 if TONAL.has(sname) else randf_range(-jitter, jitter)))
	p.play()

func _free_player() -> AudioStreamPlayer:
	for i in players.size():
		var p := players[(idx + i) % players.size()]
		if not p.playing:
			idx = (idx + i + 1) % players.size()
			return p
	var q := players[idx]
	idx = (idx + 1) % players.size()
	return q

# ───────── 음원이 없을 때 쓰는 임시 소리 (수식으로 만든다) ─────────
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

func _fb(sname: String, dur: float, layers: Array) -> void:
	if not streams.has(sname):
		streams[sname] = [_synth(dur, layers)]

func _build_fallback() -> void:
	_fb("swing", 0.15, [{"w": "noise", "amp": 0.55, "decay": 14.0, "attack": 0.035, "lp0": 0.12, "lp1": 0.55}])
	_fb("swing_heavy", 0.26, [{"w": "noise", "amp": 0.7, "decay": 9.0, "attack": 0.07, "lp0": 0.06, "lp1": 0.4}, {"w": "sine", "f0": 220, "f1": 90, "amp": 0.2, "decay": 12.0, "attack": 0.04}])
	_fb("hit", 0.16, [{"w": "sine", "f0": 190, "f1": 65, "amp": 0.95, "decay": 26.0}, {"w": "noise", "amp": 0.6, "decay": 55.0, "lp0": 0.7}, {"w": "square", "f0": 95, "f1": 50, "amp": 0.18, "decay": 30.0}])
	_fb("hit_heavy", 0.3, [{"w": "sine", "f0": 130, "f1": 42, "amp": 1.0, "decay": 13.0}, {"w": "noise", "amp": 0.75, "decay": 30.0, "lp0": 0.5, "lp1": 0.15}, {"w": "square", "f0": 80, "f1": 36, "amp": 0.28, "decay": 16.0}])
	_fb("crit", 0.34, [{"w": "sine", "f0": 150, "f1": 45, "amp": 1.0, "decay": 14.0}, {"w": "noise", "amp": 0.7, "decay": 34.0, "lp0": 0.8, "lp1": 0.2}, {"w": "sine", "f0": 2100, "f1": 1500, "amp": 0.3, "decay": 16.0}, {"w": "sine", "f0": 3150, "amp": 0.14, "decay": 22.0}])
	_fb("kill", 0.36, [{"w": "sine", "f0": 320, "f1": 50, "amp": 0.85, "decay": 11.0}, {"w": "noise", "amp": 0.55, "decay": 16.0, "lp0": 0.45, "lp1": 0.08}, {"w": "sine", "f0": 900, "f1": 1800, "amp": 0.16, "decay": 9.0, "delay": 0.05}])
	_fb("block", 0.22, [{"w": "sine", "f0": 820, "amp": 0.3, "decay": 24.0}, {"w": "sine", "f0": 1310, "amp": 0.26, "decay": 26.0}, {"w": "sine", "f0": 2130, "amp": 0.2, "decay": 30.0}, {"w": "noise", "amp": 0.5, "decay": 80.0}])
	_fb("perfect", 0.6, [{"w": "sine", "f0": 1240, "amp": 0.3, "decay": 7.0}, {"w": "sine", "f0": 1860, "amp": 0.26, "decay": 8.0}, {"w": "sine", "f0": 2790, "amp": 0.2, "decay": 10.0}, {"w": "sine", "f0": 3720, "amp": 0.12, "decay": 12.0}, {"w": "noise", "amp": 0.6, "decay": 70.0}])
	_fb("hurt", 0.24, [{"w": "sine", "f0": 115, "f1": 55, "amp": 0.95, "decay": 16.0}, {"w": "noise", "amp": 0.55, "decay": 26.0, "lp0": 0.3}])
	_fb("coin", 0.24, [{"w": "sine", "f0": 1320, "amp": 0.32, "decay": 34.0}, {"w": "sine", "f0": 1760, "amp": 0.34, "decay": 15.0, "delay": 0.06}])
	_fb("item", 0.4, [{"w": "sine", "f0": 660, "amp": 0.3, "decay": 16.0}, {"w": "sine", "f0": 880, "amp": 0.3, "decay": 14.0, "delay": 0.07}, {"w": "sine", "f0": 1320, "amp": 0.32, "decay": 9.0, "delay": 0.14}])
	_fb("potion", 0.28, [{"w": "sine", "f0": 380, "f1": 820, "amp": 0.4, "decay": 8.0, "attack": 0.02}])
	_fb("levelup", 0.9, [{"w": "sine", "f0": 523, "amp": 0.3, "decay": 6.0}, {"w": "sine", "f0": 659, "amp": 0.3, "decay": 6.0, "delay": 0.09}, {"w": "sine", "f0": 784, "amp": 0.3, "decay": 6.0, "delay": 0.18}, {"w": "sine", "f0": 1047, "amp": 0.34, "decay": 4.5, "delay": 0.27}])
	_fb("awaken", 0.75, [{"w": "sine", "f0": 80, "f1": 340, "amp": 0.6, "decay": 3.0, "attack": 0.05}, {"w": "noise", "amp": 0.45, "decay": 4.0, "attack": 0.1, "lp0": 0.08, "lp1": 0.6}, {"w": "sine", "f0": 1200, "f1": 2400, "amp": 0.18, "decay": 4.0, "attack": 0.1}])
	_fb("dash", 0.28, [{"w": "noise", "amp": 0.7, "decay": 8.0, "attack": 0.03, "lp0": 0.15, "lp1": 0.75}])
	_fb("shout", 0.5, [{"w": "saw", "f0": 118, "f1": 88, "amp": 0.42, "decay": 5.0, "attack": 0.03}, {"w": "saw", "f0": 177, "f1": 132, "amp": 0.22, "decay": 6.0, "attack": 0.03}, {"w": "noise", "amp": 0.35, "decay": 6.0, "attack": 0.04, "lp0": 0.14}])
	_fb("wave", 0.22, [{"w": "sine", "f0": 950, "f1": 280, "amp": 0.26, "decay": 12.0}, {"w": "noise", "amp": 0.4, "decay": 14.0, "attack": 0.02, "lp0": 0.6, "lp1": 0.2}])
	_fb("slam", 0.5, [{"w": "sine", "f0": 72, "f1": 32, "amp": 1.0, "decay": 7.0}, {"w": "noise", "amp": 0.8, "decay": 11.0, "lp0": 0.3, "lp1": 0.06}])
	_fb("empower", 0.3, [{"w": "sine", "f0": 700, "f1": 1400, "amp": 0.3, "decay": 9.0, "attack": 0.02}])
