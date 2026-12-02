class_name Music
extends Node
## 배경 음악 · 환경음 · 짧은 곡(쓰러짐·탈출).
## 지금 상황(타이틀 · 은신처 · 미궁 얕은 층/깊은 층 · 황혼 · 무덤지기)에 맞는 곡으로 서서히 바꾼다.
## 곡: assets/audio/music/ · 환경음: assets/audio/amb/ (만드는 법: tools/audio/make_music.py, make_sfx.py)
## 창을 열고 닫는 소리도 여기서 낸다 (화면 코드를 건드리지 않으려고 창 상태만 지켜본다).

const DIR := "res://assets/audio/"
const FADE := 2.0          # 곡이 바뀌는 데 걸리는 시간(초)
const FADE_FAST := 0.8     # 보스·황혼처럼 급하게 바뀔 때
const MUSIC_DB := -3.0     # 배경 음악 기본 크기 (설정 60%일 때)
const AMB_DB := -2.0       # 환경음 기본 크기 (효과음 설정을 따른다)
const STING_DB := -1.0     # 짧은 곡 기본 크기
const DEEP_FLOOR := 4      # 이 층부터 「깊은 층」 곡
const DUSK_OIL := 120.0    # 랜턴 기름이 이만큼(초) 남으면 「혼령이 온다」
const BOSS_ON := 20.0      # 무덤지기가 이 거리(m) 안에서 나를 쫓으면 보스 곡
const BOSS_OFF := 32.0     # 이 거리보다 멀어지면 보스 곡을 내린다

var main: Node
var decks: Array = []      # 음악 재생기 둘 (하나는 줄이고 하나는 키워 가며 바꾼다)
var amb_decks: Array = []  # 환경음 재생기 둘
var sting_p: AudioStreamPlayer
var cur := "-"
var cur_amb := "-"
var hold_until := 0        # 짧은 곡이 나오는 동안 배경 음악을 쉰다
var _boss_on := false
var _cache: Dictionary = {}
var _last_ms := 0
var _poll := 0.0
var _last_modal := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		decks.append(_deck())
		amb_decks.append(_deck())
	sting_p = AudioStreamPlayer.new()
	add_child(sting_p)
	_last_ms = Time.get_ticks_msec()

func _deck() -> Dictionary:
	var p := AudioStreamPlayer.new()
	add_child(p)
	return {"p": p, "name": "", "k": 0.0, "want": 0.0, "speed": 1.0}

func _stream(path: String, loop: bool) -> AudioStream:
	if _cache.has(path):
		return _cache[path]
	var st: AudioStream = null
	var full := DIR + path + ".ogg"
	if ResourceLoader.exists(full):
		st = load(full)
		if st is AudioStreamOggVorbis:
			(st as AudioStreamOggVorbis).loop = loop
	_cache[path] = st
	return st

## 짧은 곡(쓰러짐 "death" · 탈출 "extract")을 틀고, hold_s 초 동안 배경 음악을 쉰다
func sting(sname: String, hold_s: float) -> void:
	var st := _stream("music/" + sname, false)
	if st == null:
		return
	sting_p.stream = st
	sting_p.volume_db = _music_db() + STING_DB - MUSIC_DB
	if _bgm() > 0.01:
		sting_p.play()
	hold_until = Time.get_ticks_msec() + int(hold_s * 1000.0)
	_switch(decks, "music", "", 0.5)
	cur = ""

## sec 초 동안 배경 음악을 쉰다 (미궁 입장 소리처럼 혼자 울려야 하는 소리가 있을 때)
func hold(sec: float) -> void:
	hold_until = Time.get_ticks_msec() + int(sec * 1000.0)
	_switch(decks, "music", "", 0.5)
	cur = ""

func _bgm() -> float:
	return float(Game.settings.get("bgm", 0.6))

func _music_db() -> float:
	return MUSIC_DB + linear_to_db(maxf(0.001, _bgm() / 0.6))

func _amb_db() -> float:
	return AMB_DB + linear_to_db(maxf(0.001, float(Game.settings.get("sfx", 0.8)) / 0.8))

## 지금 나오는 것은 줄이고, 새 것은 조용한 쪽 재생기에서 키운다
func _switch(ds: Array, sub: String, sname: String, fade: float) -> void:
	for d: Dictionary in ds:
		d["want"] = 0.0
		d["speed"] = 1.0 / fade
	if sname == "":
		return
	for d: Dictionary in ds:      # 같은 곡이 줄어드는 중이면 그대로 다시 키운다
		if String(d["name"]) == sname and (d["p"] as AudioStreamPlayer).playing:
			d["want"] = 1.0
			return
	var st := _stream(sub + "/" + sname, true)
	if st == null:
		return
	var dd: Dictionary = ds[0] if float(ds[0]["k"]) <= float(ds[1]["k"]) else ds[1]
	var p: AudioStreamPlayer = dd["p"]
	p.stop()
	p.stream = st
	p.volume_db = -80.0
	dd["name"] = sname
	dd["k"] = 0.0
	dd["want"] = 1.0
	p.play()

func _fade(ds: Array, base_db: float, on: bool, dt: float) -> void:
	for d: Dictionary in ds:
		var p: AudioStreamPlayer = d["p"]
		d["k"] = move_toward(float(d["k"]), float(d["want"]), dt * float(d["speed"]))
		var k := float(d["k"])
		if k <= 0.0 and float(d["want"]) <= 0.0:
			if p.playing:
				p.stop()
			continue
		# 두 곡이 겹치는 동안 전체 크기가 꺼지지 않게 사인 곡선으로 섞는다
		p.volume_db = (base_db + linear_to_db(maxf(0.0001, sin(k * PI * 0.5)))) if on else -80.0

func _boss_near() -> bool:
	var best := 9999.0
	for m in main.zone.monsters:
		if is_instance_valid(m) and m.is_boss and not m.dead:
			if String(m.state) != "idle" or _boss_on:
				best = minf(best, (m.position as Vector3).distance_to(main.player.position))
	_boss_on = best < (BOSS_OFF if _boss_on else BOSS_ON)
	return _boss_on

func _want() -> Array:
	var mk := String(main.hud.modal_kind)
	if main.player == null or main.zone == null or mk == "title" or mk == "create":
		return ["title", ""]
	var zid := String(main.zone.zone_id)
	var amb := "amb_home" if zid == "village" else "amb_dungeon"
	if main.player.dead:
		return ["", amb]              # 쓰러지면 음악을 멈춘다 (쓰러짐 곡이 대신 나온다)
	if zid == "village":
		return ["home", amb]
	if _boss_near():
		return ["boss", amb]
	if Game.in_raid() and (bool(main.in_dusk) or float(Game.raid.get("oil", 9999.0)) <= DUSK_OIL):
		return ["dusk", amb]
	return ["dungeon_b" if Game.depth() >= DEEP_FLOOR else "dungeon_a", amb]

func _process(_delta: float) -> void:
	if main == null or main.hud == null:
		return
	var now := Time.get_ticks_msec()
	var dt := minf(0.1, float(now - _last_ms) / 1000.0)   # 순간 멈춤·느린 화면과 상관없이 실제 시간으로
	_last_ms = now
	# 창 여닫는 소리 (타이틀·캐릭터 만들기 화면은 뺀다)
	var mk := String(main.hud.modal_kind)
	if mk != _last_modal:
		var quiet := mk == "title" or mk == "create" or _last_modal == "title" or _last_modal == "create"
		if not quiet:
			if mk == "":
				main.sfx.play("ui_close", -3.0)
			elif _last_modal == "":
				main.sfx.play("ui_open", -3.0)
		_last_modal = mk
	_poll -= dt
	if _poll <= 0.0:
		_poll = 0.2
		var w := _want()
		var m := String(w[0])
		if now < hold_until:
			m = ""
		if m != cur:
			_switch(decks, "music", m, FADE_FAST if (m == "boss" or m == "dusk" or cur == "") else FADE)
			cur = m
		if String(w[1]) != cur_amb:
			cur_amb = String(w[1])
			_switch(amb_decks, "amb", cur_amb, FADE)
	_fade(decks, _music_db(), _bgm() > 0.01, dt)
	_fade(amb_decks, _amb_db(), float(Game.settings.get("sfx", 0.8)) > 0.01, dt)
