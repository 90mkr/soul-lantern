class_name ModelActor
extends Humanoid
## 입체 모형 캐릭터를 「도트처럼」 그린다.
## 모형은 자기만의 작은 화면(SubViewport) 안에서 저해상도로 찍히고,
## 그 화면을 큰 세상에 카메라를 바라보는 판으로 세운다 → 8방향·부드러운 동작인데 겉보기는 도트.
## Humanoid와 같은 창구(moving, blocking, play_attack, die …)를 쓰므로 그대로 갈아 끼운다.

const DIR := "res://assets/models/chars/"

## 캐릭터 묶음: 모형 파일, 남길 부품, 덧붙일 무기, 키(m), 동작 이름
const SETS := {
	# 고를 수 있는 영웅 (지금은 모두 같은 검사 기술을 씀)
	"knight": {"file": "Knight", "keep": ["1H_Sword", "Round_Shield"], "h": 1.8},
	"barbarian": {"file": "Barbarian", "keep": ["1H_Axe", "Barbarian_Round_Shield"], "h": 1.85},
	"rogue": {"file": "Rogue_Hooded", "keep": ["Knife", "Knife_Offhand"], "h": 1.72, "attacks": ["Dualwield_Melee_Attack_Slice", "Dualwield_Melee_Attack_Chop", "Dualwield_Melee_Attack_Stab"], "combo": ["Dualwield_Melee_Attack_Stab", "Dualwield_Melee_Attack_Slice", "Dualwield_Melee_Attack_Chop"]},
	"mage": {"file": "Mage", "keep": ["2H_Staff"], "h": 1.8, "attacks": ["2H_Melee_Attack_Slice", "2H_Melee_Attack_Chop", "2H_Melee_Attack_Stab"], "combo": ["2H_Melee_Attack_Slice", "2H_Melee_Attack_Stab", "2H_Melee_Attack_Chop"]},
	# (이슈 #33) 아르켄 3D — 마법사 영웅의 모습 (12-04 본판 적용)
	# 동작: Stand(가만히) · Idle(두리번, 4초 서 있으면 한 번) · Running_A · Cast · Roll(구르기)
	"arken": {"file": "Arken", "keep": [], "h": 1.8, "skin_aabb": true, "hd": true, "attacks": ["Cast"], "combo": ["Cast", "Cast", "Cast"], "idle": "Stand", "idle_alt": "Idle", "roll": "Roll"},
	# 마을 사람
	"npc_priest": {"file": "Mage", "keep": ["2H_Staff"], "h": 1.8, "tint": Color(0.92, 0.92, 1.0)},
	"npc_smith": {"file": "Barbarian", "keep": ["2H_Axe"], "h": 1.85, "tint": Color(1.0, 0.9, 0.8)},
	"npc_merchant": {"file": "Rogue", "keep": [], "h": 1.7, "tint": Color(1.0, 0.92, 0.85)},
	"npc_morkan": {"file": "Mage", "keep": [], "h": 1.74, "tint": Color(0.46, 0.4, 0.56)},   # 짙은 잿빛 보라 옷의 노인 (밝은 보라 마법사 영웅과 헷갈리지 않게)
	"npc_scholar": {"file": "Mage", "keep": ["Spellbook_open"], "h": 1.75, "tint": Color(0.85, 0.85, 1.0)},
	"npc_keeper": {"file": "Barbarian", "keep": ["Mug"], "h": 1.8, "tint": Color(0.92, 0.95, 0.9)},
	"npc_instructor": {"file": "Knight", "keep": ["1H_Sword", "Badge_Shield"], "h": 1.85},
	"npc_gatekeeper": {"file": "Knight", "keep": ["2H_Sword"], "h": 1.9, "tint": Color(0.82, 0.85, 0.95)},
	# 몬스터
	"skeleton": {"file": "Skeleton_Warrior", "h": 1.75, "add_r": "Skeleton_Blade", "add_l": "Skeleton_Shield_Small_A", "idle": "Idle_Combat", "run": "Running_C"},
	"thief": {"file": "Skeleton_Minion", "h": 1.6, "add_r": "Skeleton_Axe", "idle": "Idle_Combat", "run": "Running_C", "tint": Color(0.86, 0.8, 1.0)},
	"archer": {"file": "Skeleton_Minion", "h": 1.62, "idle": "Idle_Combat", "run": "Running_C", "tint": Color(0.72, 1.05, 0.7)},
	"wraith": {"file": "Skeleton_Minion", "h": 1.55, "idle": "Idle_Combat", "run": "Running_C", "tint": Color(0.7, 0.62, 1.15)},
	# (12-04) 황야 고블린 — 전용 모형이 생기기 전까지 영웅 모형을 작게 · 초록빛으로
	# (12-04, 이슈 #34) 고블린 전사 전용 3D — Hunyuan 모형 + Meshy 뼈대 · 동작 Idle · Running_A · Attack · Hit_A · Death_A. 도트 굵기는 아르켄과 같음(dot)
	"goblin": {"file": "Goblin_Warrior", "keep": [], "h": 1.5, "skin_aabb": true, "dot": true, "attacks": ["Attack"], "combo": ["Attack", "Attack", "Attack"], "fallback": "goblin_tmp"},
	"goblin_tmp": {"file": "Barbarian", "keep": ["1H_Axe", "Barbarian_Round_Shield"], "h": 1.3, "tint": Color(0.62, 0.95, 0.48)},   # 모형 파일이 없을 때 임시
	"goblin_archer": {"file": "Rogue_Hooded", "keep": ["Knife"], "h": 1.22, "tint": Color(0.6, 0.9, 0.5)},
	"goblin_shaman": {"file": "Mage", "keep": ["2H_Staff"], "h": 1.25, "tint": Color(0.68, 0.92, 0.55)},
	"boss": {"file": "Skeleton_Warrior", "h": 4.4, "add_r": "Skeleton_Axe", "add_l": "Skeleton_Shield_Small_A", "idle": "Idle_Combat", "run": "Walking_D_Skeletons", "tint": Color(0.82, 0.92, 1.1), "px": 132},
}

const HEROES := ["knight", "barbarian", "rogue", "mage"]
const HERO_NAMES := {"knight": "기사", "barbarian": "바바리안", "rogue": "도적", "mage": "마법사"}

## 도트 굵기: 키 1m당 화면 점 수. 작을수록 거친 도트.
const TEXELS_PER_M := 24.0
## (시험, 이슈 #33) 고해상도 3D(아르켄)용: 키 1m당 점 수
const HD_TEXELS_PER_M := 160.0

var set_name := ""
var conf: Dictionary = {}
var height := 1.8
var vp: SubViewport
var cam: Camera3D
var model: Node3D
var anim: AnimationPlayer
var quad: MeshInstance3D
var qmat: ShaderMaterial
var shadow: MeshInstance3D
var shadow_q: MeshInstance3D
static var ground_shadow := false   # 이 맵에 몸 모양 그림자를 깔지 (main 이 맵 설정을 보고 정함)
static var _gs_shader: Shader
const SHADOW_DIR := Vector3(-0.316, 0, 0.949)   # 그림자가 뻗는 쪽 (화면 왼쪽 아래)
const SHADOW_LEN := 0.95                       # 그림자 길이 (키 대비)
var key_light: DirectionalLight3D
var fill_light: DirectionalLight3D
var world_env: WorldEnvironment
var view_size := 3.2
var height_mul := 1.0
var cur := ""
var lock_t := 0.0          # 공격·맞기 같은 한 번짜리 동작이 끝날 때까지 남은 시간
var combo_i := 0

static var _models: Dictionary = {}
static var _shader: Shader
static var _hd_shader: Shader

static func available(n: String) -> bool:
	return SETS.has(n) and ResourceLoader.exists(DIR + String(SETS[n]["file"]) + ".glb")

static func _scene(file: String, ext := ".glb") -> PackedScene:
	var p := DIR + file + ext
	if not _models.has(p):
		_models[p] = load(p) if ResourceLoader.exists(p) else null
	return _models[p]

func setup(_c: Dictionary) -> void:
	pass

## (이슈 #33) 마법사 영웅 = 아르켄 3D (본판 기본). 웹 주소 ?arken=0 이나 --noarken 이면 옛 마법사 모형
static var _arken := -1
static func arken_test() -> bool:
	if _arken < 0:
		_arken = 1   # (12-04 18:02 팀장님 「본판에」) 마법사는 항상 아르켄. 옛 마법사 모형은 --noarken 또는 ?arken=0
		if OS.get_cmdline_user_args().has("--noarken"):
			_arken = 0
		elif OS.has_feature("web"):
			var q = JavaScriptBridge.eval("window.location.search", true)
			if typeof(q) == TYPE_STRING and String(q).contains("arken=0"):
				_arken = 0
		if _arken == 1 and not ResourceLoader.exists(DIR + "Arken.glb"):
			_arken = 0
	return _arken == 1

## (시험, 이슈 #33) 아르켄 도트판 점 수(키 1m당): 기본 64 · 웹 주소 &arkendot=48 또는 --arkendot=48. 0이면 매끈한 고해상도판
static var _arken_dot := -1
static func arken_dot() -> int:
	if _arken_dot < 0:
		_arken_dot = 64   # (12-04 팀장님) 기본 64. 매끈판은 &arkendot=0
		for arg: String in OS.get_cmdline_user_args():
			if arg.begins_with("--arkendot="):
				_arken_dot = int(arg.substr(11))
		if OS.has_feature("web"):
			var q = JavaScriptBridge.eval("window.location.search", true)
			if typeof(q) == TYPE_STRING:
				var m := RegEx.create_from_string("arkendot=(\\d+)").search(String(q))
				if m:
					_arken_dot = int(m.get_string(1))
		_arken_dot = clampi(_arken_dot, 0, 200)
	return _arken_dot

## (시험, 이슈 #33) 아르켄 색: 기본 원본(색 다듬기 전) · 무광판은 웹 주소 &arkenskin=matte 또는 --arkenskin=matte
static var _arken_orig := -1
static func arken_orig() -> bool:
	if _arken_orig < 0:
		_arken_orig = 1   # (12-04 팀장님) 기본은 원본 색. 무광판은 &arkenskin=matte
		for arg: String in OS.get_cmdline_user_args():
			if arg == "--arkenskin=matte":
				_arken_orig = 0
		if OS.has_feature("web"):
			var q = JavaScriptBridge.eval("window.location.search", true)
			if typeof(q) == TYPE_STRING and String(q).contains("arkenskin=matte"):
				_arken_orig = 0
	return _arken_orig == 1

func setup_model(n: String) -> void:
	if n == "mage" and arken_test():
		n = "arken"
	if SETS[n].has("fallback") and not ResourceLoader.exists(DIR + String(SETS[n]["file"]) + ".glb"):
		n = String(SETS[n]["fallback"])
	set_name = n
	conf = SETS[n]
	height = float(conf["h"]) * height_mul
	base_s = height / 1.7
	view_size = height * 1.75
	var px := int(conf.get("px", int(view_size * TEXELS_PER_M)))
	if set_name == "arken":
		# (시험, 이슈 #33) 아르켄 도트 굵기 비교: 실행 인자 --arkentpm=숫자 (키 1m당 점 수, 기본 24)
		for arg: String in OS.get_cmdline_user_args():
			if arg.begins_with("--arkentpm="):
				px = int(view_size * float(arg.substr(11)))
	# 작은 화면 (자기만의 세상)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.size = Vector2i(px, px)
	vp.msaa_3d = Viewport.MSAA_DISABLED
	var dot := arken_dot() if (set_name == "arken" or conf.get("dot", false)) else 0
	if dot > 0:
		# (시험, 이슈 #33) 아르켄 도트판: 주소 ?arkendot=48 또는 64 (키 1m당 점 수). 테두리·색 단계는 다른 캐릭터와 같은 도트 처리
		px = int(view_size * float(dot))
		vp.size = Vector2i(px, px)
	elif conf.get("hd", false):
		# (시험, 이슈 #33) 고해상도 3D 그대로: 키 1m당 160점으로 그리고 부드럽게 (도트·테두리·색 단계 없음)
		px = int(view_size * HD_TEXELS_PER_M)
		vp.size = Vector2i(px, px)
		vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.positional_shadow_atlas_size = 0
	add_child(vp)
	# 모형
	var file := String(conf["file"])
	if set_name == "arken" and arken_orig():
		file = "Arken_orig"  # (시험, 이슈 #33) 색 다듬기 전 원본 비교용: 주소 &arkenskin=orig
	var ps := _scene(file)
	model = ps.instantiate() as Node3D
	vp.add_child(model)
	var keep: Array = conf.get("keep", [])
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if m.get_parent() is BoneAttachment3D and not String(m.name).contains("Helmet") and not String(m.name).contains("Hat") and not String(m.name).contains("Cape") and not keep.has(String(m.name)):
			m.visible = false
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sk: Skeleton3D = model.find_child("Skeleton3D", true, false)
	if sk:
		if conf.has("add_r"):
			_attach(sk, "handslot.r", String(conf["add_r"]))
		if conf.has("add_l"):
			_attach(sk, "handslot.l", String(conf["add_l"]))
	# 키 맞추기
	var ms := height / maxf(0.1, _base_h())
	model.scale = Vector3(ms, ms, ms)
	anim = model.find_child("AnimationPlayer", true, false)
	for an: String in [_idle(), _run(), "Blocking"]:
		if anim and anim.has_animation(an):
			anim.get_animation(an).loop_mode = Animation.LOOP_LINEAR
	for an2: String in [String(conf.get("idle_alt", "")), String(conf.get("roll", "Dodge_Forward"))]:
		if anim and an2 != "" and an2 != _idle() and anim.has_animation(an2):
			anim.get_animation(an2).loop_mode = Animation.LOOP_NONE
	# 조명 (손그림풍 배경과 어울리게: 따뜻한 주광 + 푸른 보조광)
	key_light = DirectionalLight3D.new()
	key_light.light_color = Color(1.0, 0.94, 0.84)
	key_light.light_energy = 1.05
	vp.add_child(key_light)
	fill_light = DirectionalLight3D.new()
	fill_light.light_color = Color(0.62, 0.72, 0.95)
	fill_light.light_energy = 0.35
	vp.add_child(fill_light)
	world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.78, 0.76, 0.82)
	env.ambient_light_energy = 0.55
	world_env.environment = env
	vp.add_child(world_env)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = view_size
	cam.near = 0.05
	cam.far = 60.0
	vp.add_child(cam)
	# 큰 세상에 세우는 판
	if _shader == null:
		_shader = load("res://scripts/actors/pixel_actor.gdshader")
	qmat = ShaderMaterial.new()
	qmat.shader = _shader
	if conf.get("hd", false) and dot <= 0:
		if _hd_shader == null:
			_hd_shader = load("res://scripts/actors/hd_actor.gdshader")
		qmat.shader = _hd_shader
	qmat.set_shader_parameter("tex", vp.get_texture())
	qmat.set_shader_parameter("texel", Vector2(1.0 / px, 1.0 / px))
	qmat.set_shader_parameter("tint", conf.get("tint", Color(1, 1, 1)))
	var qm := QuadMesh.new()
	qm.size = Vector2(view_size, view_size)
	quad = MeshInstance3D.new()
	quad.mesh = qm
	quad.material_override = qmat
	# (12-05 팀장님 「알비온처럼 그림자」) 판은 그림자를 그릴 때 해를 바라보므로 몸 모양 그대로 비스듬한 그림자가 진다
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.position = Vector3(0, _center_y(), 0)
	add_child(quad)
	# (12-05 팀장님 「알비온처럼 그림자」) 몸 모양 그림자: 캐릭터 그림을 바닥에 눕혀 화면 왼쪽 아래로 비스듬히 늘인다
	if true:
		if _gs_shader == null:
			_gs_shader = load("res://scripts/actors/ground_shadow.gdshader")
		shadow_q = MeshInstance3D.new()
		var gq := QuadMesh.new()
		gq.size = Vector2(view_size, view_size)
		gq.orientation = PlaneMesh.FACE_Y
		shadow_q.mesh = gq
		var gsm := ShaderMaterial.new()
		gsm.shader = _gs_shader
		gsm.set_shader_parameter("tex", vp.get_texture())
		gsm.render_priority = 20
		shadow_q.material_override = gsm
		shadow_q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(shadow_q)
	shadow = Art.fan(height * 0.2, 360.0, Color(0, 0, 0, 0.3 if dot > 0 else 0.22))   # 발밑 접지 그림자는 옅게
	shadow.scale = Vector3(1.0, 1.0, 0.6)
	shadow.position.y = 0.03
	add_child(shadow)
	_play(_idle())

func _center_y() -> float:
	return height * 0.5

func _attach(sk: Skeleton3D, bone: String, file: String) -> void:
	var ps := _scene(file, ".gltf")
	if ps == null or sk.find_bone(bone) < 0:
		return
	var ba := BoneAttachment3D.new()
	ba.bone_name = bone
	sk.add_child(ba)
	ba.add_child(ps.instantiate())

func _idle() -> String:
	var n := String(conf.get("idle", "Idle"))
	if anim and not anim.has_animation(n):
		return "Idle"   # 새 동작이 아직 없는 옛 모형
	return n

func _run() -> String:
	return String(conf.get("run", "Running_A"))

func _play(n: String, speed := 1.0, blend := 0.12) -> void:
	if anim == null or not anim.has_animation(n):
		return
	if cur == n and anim.is_playing() and lock_t <= 0.0:
		anim.speed_scale = speed
		return
	cur = n
	anim.play(n, blend)
	anim.speed_scale = speed

func _one_shot(n: String, dur: float, speed: float) -> void:
	if anim == null or not anim.has_animation(n):
		return
	recovering = false
	fidget = false
	cur = n
	anim.play(n, 0.05)
	anim.seek(0.0, true)
	anim.speed_scale = speed
	lock_t = dur

func set_lit(dark: bool) -> void:
	if key_light == null:
		return
	key_light.light_energy = 0.75 if dark else 1.05
	key_light.light_color = Color(0.72, 0.86, 1.0) if dark else Color(1.0, 0.94, 0.84)
	(world_env.environment as Environment).ambient_light_energy = 0.42 if dark else 0.55

func play_attack(dur: float) -> void:
	var list: Array = conf.get("attacks", ["1H_Melee_Attack_Slice_Diagonal", "1H_Melee_Attack_Chop", "1H_Melee_Attack_Slice_Horizontal"])
	var n: String = list[combo_i % list.size()]
	combo_i += 1
	# 칼이 닿는 순간(동작의 약 40%)이 실제 판정 시간(dur)과 맞도록 빠르기를 맞춘다
	var len := anim.get_animation(n).length if anim and anim.has_animation(n) else 1.0
	var spd := clampf((len * 0.4) / maxf(0.06, dur), 1.0, 4.0)
	_one_shot(n, len / spd, spd)

# ───────── 플레이어 3연타: 앞 동작의 끝(휘두른 자세)에서 다음 동작이 바로 이어지게 ─────────
## 동작마다 [칼이 닿는 순간(초), 휘두르기가 끝나는 순간(초)] — 동작 파일에서 손 움직임을 재어 정했다
const SWING := {
	"1H_Melee_Attack_Slice_Diagonal": [0.40, 0.50],
	"1H_Melee_Attack_Slice_Horizontal": [0.27, 0.38],
	"1H_Melee_Attack_Chop": [0.59, 0.66],
	"Dualwield_Melee_Attack_Stab": [0.40, 0.46],
	"Dualwield_Melee_Attack_Slice": [0.58, 0.70],
	"Dualwield_Melee_Attack_Chop": [0.57, 0.68],
	"2H_Melee_Attack_Slice": [0.39, 0.48],
	"2H_Melee_Attack_Stab": [0.40, 0.46],
	"2H_Melee_Attack_Chop": [0.73, 0.86],
}
var recovering := false   # 휘두른 뒤 자연스럽게 제자리로 돌아오는 중
## (12-04 팀장님) 롤처럼: 4초 가만히 서 있으면 다른 대기 동작(idle_alt)을 한 번 보여 준다
const FIDGET_AFTER := 4.0
var idle_still := 0.0
var fidget := false

## step: 0 1 2 (3타째가 마무리) / t_hit: 칼이 닿을 때까지 걸릴 시간 / chain: 앞 타에서 바로 이어지는가
func play_combo(step: int, t_hit: float, chain: bool) -> void:
	var list: Array = conf.get("combo", ["1H_Melee_Attack_Slice_Diagonal", "1H_Melee_Attack_Slice_Horizontal", "1H_Melee_Attack_Chop"])
	var n: String = list[clampi(step, 0, list.size() - 1)]
	if anim == null or not anim.has_animation(n):
		play_attack(t_hit)
		return
	var sw: Array = SWING.get(n, [anim.get_animation(n).length * 0.4, anim.get_animation(n).length * 0.5])
	var hit := float(sw[0])
	var settle := float(sw[1])
	# 이어 치면 준비 동작을 많이 건너뛴다: 앞 타의 휘두른 자세가 그대로 다음 타의 준비 자세가 된다
	fidget = false
	var t0 := hit * (0.5 if chain else 0.18)
	var spd := clampf((hit - t0) / maxf(0.05, t_hit), 0.8, 4.0)
	cur = n
	anim.play(n, 0.09 if chain else 0.06)
	anim.seek(t0, true)
	anim.speed_scale = spd
	lock_t = (settle - t0) / spd   # 휘두르기가 끝날 때까지는 다른 동작으로 안 바꾼다
	recovering = true

## (12-04) 구르기: dur 초 동안 동작 하나를 끝까지
func play_roll(dur: float) -> void:
	var n := String(conf.get("roll", "Dodge_Forward"))
	if anim == null or not anim.has_animation(n):
		return
	fidget = false
	idle_still = 0.0
	var len := anim.get_animation(n).length
	_one_shot(n, dur, len / maxf(0.05, dur))

func play_spin() -> void:
	_one_shot("2H_Melee_Attack_Spin", 0.5, 2.4 / 0.5)

func flash() -> void:
	flash_t = 0.1

func hit_react(power: float) -> void:
	punch = maxf(punch, power)
	if lock_t <= 0.0 and not dead:
		_one_shot("Hit_A" if randf() < 0.5 else "Hit_B", 0.3, 2.2)

func die() -> void:
	dead = true
	dead_t = 0.0
	_one_shot("Death_A", 99.0, 1.4)

func revive() -> void:
	dead = false
	dead_t = 0.0
	lock_t = 0.0
	qmat.set_shader_parameter("dim", 0.0)
	_play(_idle(), 1.0, 0.0)

func set_flame_scale(_s: float) -> void:
	pass

## 화면에 안 보일 때는 작은 화면 그리기와 동작 계산을 멈춘다
var active := true
func set_active(on: bool) -> void:
	if on == active or vp == null:
		return
	active = on
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if anim:
		anim.active = on

var _fade := 1.0
func set_fade(a: float) -> void:
	if qmat == null or is_equal_approx(a, _fade):
		return
	_fade = a
	qmat.set_shader_parameter("fade", a)
	if shadow:
		shadow.visible = a > 0.5

func set_tint(c: Color) -> void:
	if qmat:
		qmat.set_shader_parameter("tint", c)

func get_tint() -> Color:
	if qmat:
		var v: Variant = qmat.get_shader_parameter("tint")
		if typeof(v) == TYPE_COLOR:
			return v
	return Color(1, 1, 1)

func _process(delta: float) -> void:
	if not Perf.on:
		_proc_body(delta)
		return
	var _t0 := Time.get_ticks_usec()
	_proc_body(delta)
	Perf.add("model", Time.get_ticks_usec() - _t0)

func _proc_body(delta: float) -> void:
	if shadow_q and quad:
		shadow_q.visible = quad.visible and ground_shadow
		# 그림의 위쪽(머리)이 SHADOW_DIR 로 눕고, 발 자리가 캐릭터 발밑에 오게
		var z := -SHADOW_DIR * SHADOW_LEN
		var x := Vector3(SHADOW_DIR.z, 0, -SHADOW_DIR.x)
		shadow_q.global_basis = Basis(x, Vector3.UP, z)
		shadow_q.global_position = global_position + Vector3(0, 0.025, 0) - z * _center_y()   # 그림 가운데에서 발까지 = _center_y()
	if vp == null or not active:
		return
	# 작은 화면 카메라를 큰 화면 카메라와 같은 각도로
	var main_cam := get_viewport().get_camera_3d()
	var cb := main_cam.global_transform.basis if main_cam else Basis.from_euler(Vector3(deg_to_rad(-42), deg_to_rad(45), 0))
	var tgt := Vector3(0, _center_y() / maxf(0.01, model.scale.y) * model.scale.y, 0)
	cam.global_transform = Transform3D(cb, tgt + cb.z * 20.0)
	key_light.global_transform.basis = cb * Basis.from_euler(Vector3(deg_to_rad(-30), deg_to_rad(-40), 0))
	fill_light.global_transform.basis = cb * Basis.from_euler(Vector3(deg_to_rad(-10), deg_to_rad(150), 0))
	# 모형이 캐릭터가 보는 방향을 따라 돈다
	model.rotation.y = global_rotation.y
	# 맞을 때 찌그러짐
	var sq := Vector3.ONE
	if punch > 0.0:
		punch = maxf(0.0, punch - delta * 6.5)
		var pw := punch * punch
		sq = Vector3(1.0 + 0.22 * pw, 1.0 - 0.16 * pw, 1.0 + 0.22 * pw)
	var ms := height / maxf(0.1, _base_h())
	model.scale = sq * ms
	# 번쩍임
	if flash_t > 0.0:
		flash_t -= delta
	qmat.set_shader_parameter("flash", 1.0 if flash_t > 0.0 else 0.0)
	if dead:
		dead_t += delta
		qmat.set_shader_parameter("dim", minf(1.0, maxf(0.0, dead_t - 0.5) / 0.6))
		shadow.scale = Vector3(1.0, 1.0, 0.6) * maxf(0.4, 1.0 - dead_t)
		return
	if fidget:
		if moving or blocking or lock_t <= 0.0:
			fidget = false
			lock_t = 0.0
			idle_still = 0.0
			cur = ""
	if lock_t > 0.0:
		lock_t -= delta
		if lock_t > 0.0:
			return
		if recovering:
			anim.speed_scale = 1.4   # 휘두른 뒤 거두는 동작은 보통 빠르기로 부드럽게
	if recovering:
		# 움직이거나 막으면 바로 넘어가고, 가만히 있으면 거두는 동작을 끝까지 보여 준 뒤 서 있는 자세로
		if moving or blocking or not anim.is_playing() or anim.current_animation_position >= anim.current_animation_length - 0.05:
			recovering = false
			cur = ""
			if blocking:
				_play("Blocking", 1.0, 0.15)
			elif moving:
				_play(_run(), 1.15, 0.18)
			else:
				_play(_idle(), 1.0, 0.25)
		return
	if blocking:
		idle_still = 0.0
		_play("Blocking", 1.0, 0.08)
	elif moving:
		idle_still = 0.0
		_play(_run(), 1.15)
	else:
		_play(_idle())
		var alt := String(conf.get("idle_alt", ""))
		if alt != "" and alt != _idle() and anim.has_animation(alt):
			idle_still += delta
			if idle_still >= FIDGET_AFTER:
				idle_still = 0.0
				cur = alt
				anim.play(alt, 0.3)
				anim.seek(0.0, true)
				anim.speed_scale = 1.0
				lock_t = anim.get_animation(alt).length - 0.3
				fidget = true

var _bh := -1.0
func _base_h() -> float:
	if _bh < 0.0:
		var keep := model.scale
		model.scale = Vector3.ONE
		_bh = Zone._node_aabb(model, Transform3D()).size.y
		if conf.get("skin_aabb", false):
			# 리깅된 모형(Meshy 등)은 뼈 묶음에 0.01배가 걸려 있어도 실제로는 뼈 자리(m 단위)대로 그려진다 → 메시 자체 크기로 잰다
			var mis := model.find_children("*", "MeshInstance3D", true, false)
			if not mis.is_empty():
				_bh = (mis[0] as MeshInstance3D).get_aabb().size.y
		model.scale = keep
	return _bh
