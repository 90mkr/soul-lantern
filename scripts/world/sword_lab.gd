class_name SwordLab
extends Node3D
## (시험, 12-06 팀장님 「검으로 전투 시스템 확인」) 검 전투 시험장 — 이슈 #39
## 본 게임과 따로 돌아간다. 웹 주소 ?swordlab=1 · 실행 인자 --swordlab
## 조작: WASD 이동 · 왼쪽 클릭 공격(3연타, 길게 = 모아 베기) · 오른쪽 막기(맞기 직전 = 패링)
##       쉬프트 구르기 · Q 돌진 베기 · E 방패 반격 · 3 방패 벗기/끼기 · F 처형 · 휠 클릭 락온 · 탭 마우스 근처 적으로
##       ESC 일시정지 · G 보조 조준 끄기/켜기 · P 적 공격 멈춤 · V 카메라 각도 · R 다시

const CHARS := "res://assets/models/chars/"
const MAX_FOES := 6

## ───────── 숫자 (여기만 고치면 손맛이 바뀜) ─────────
const T := {
	"move": 5.0, "block_move": 0.45, "charge_move": 0.35, "back_move": 0.75,
	"hp": 100.0, "stam": 100.0, "stam_regen": 38.0, "stam_regen_block": 12.0, "stam_delay": 0.55,
	"dodge_dist": 4.0, "dodge_dur": 0.4, "dodge_iframe": 0.3, "dodge_stam": 25.0, "perfect_win": 0.22,
	"parry_win": 0.3, "parry_lock": 0.3, "block_cut": 0.7, "block_stam_mul": 1.5,
	"tap": 0.22, "charge_full": 0.8, "combo_win": 0.5,
	"e_hp": 320.0, "e_post": 100.0, "e_post_decay": 10.0, "e_post_delay": 2.5, "e_broken": 3.2,
	"e_speed": 3.0, "e_reach": 2.2,
	"exec_dmg": 90.0, "empower": 1.5,
	"dash_cd": 4.0, "dash_stam": 20.0, "stance_cd": 6.0, "stance_stam": 15.0,
	"lock_range": 12.0, "lock_break": 16.0,
	"assist_ang": 40.0, "assist_dist": 4.5, "assist_dash": 6.0,
	# 활 (12-07 00:19 팀장님 「활 좀 넣어 줘」)
	"arrows": 30, "draw_full": 0.7, "arrow_speed": 28.0, "arrow_life": 0.6,
	"bow_dmg_min": 7.0, "bow_dmg_max": 22.0, "bow_post_min": 3.0, "bow_post_max": 12.0,
	"bow_move": 0.5,
	# 활 조준점 (12-07 팀장님 「덕코프처럼 벌어진 조준점, 우클릭 꾹 누르면 영점」) — 단위: 도
	"bow_hip": 10.0, "bow_ads_min": 1.0, "bow_ads_time": 0.6, "bow_move_add": 5.0,
	"bow_draw_add": 4.0, "bow_kick": 4.0, "bow_kick_rec": 12.0,
	# 방패 (12-07 팀장님 「방패 보조 무기, E = 방패 기술」)
	"shield_cut": 0.85, "shield_stam_mul": 1.0, "guard_ang": 75.0, "shield_ang": 90.0, "whiff": 0.3, "bow_assist_ang": 20.0, "bow_assist_dist": 16.0,
	"multi_cd": 5.0, "multi_stam": 15.0, "multi_spread": 12.0,
	# 엘든링식 규칙 (12-16 팀장님 「쿼터뷰 엘든링 느낌」) — elden 이 켜진 판에서만 씀
	"fp": 100.0, "dash_fp": 20.0, "stance_fp": 15.0, "multi_fp": 20.0, "fp_hit": 4.0, "fp_parry": 12.0,
	"flasks": 4, "flask_heal": 45.0, "flask_time": 1.0, "flask_at": 0.6, "flask_move": 0.4,
	"back_mul": 1.5, "back_ang": 60.0, "glint_lead": 0.22,
}

## 플레이어 공격: anim 동작 · a_from 시작 · a_hit 동작 속 맞는 순간 · a_end 끝 · hit/dur 실제 시간(초)
const ATK := {
	"s1": {"anim": "1H_Melee_Attack_Slice_Diagonal", "a_from": 0.1, "a_hit": 0.45, "a_end": 0.85, "hit": 0.2, "dur": 0.46,
		"dmg": 10.0, "post": 6.0, "range": 2.3, "arc": 120.0, "kb": 0.35, "stam": 12.0, "stop": 0.055, "shake": 0.0, "cancel": true, "lunge": 0.5},
	"s2": {"anim": "1H_Melee_Attack_Slice_Horizontal", "a_from": 0.1, "a_hit": 0.36, "a_end": 0.8, "hit": 0.19, "dur": 0.46,
		"dmg": 11.0, "post": 7.0, "range": 2.3, "arc": 130.0, "kb": 0.35, "stam": 12.0, "stop": 0.055, "shake": 0.0, "cancel": true, "lunge": 0.5},
	"s3": {"anim": "1H_Melee_Attack_Chop", "a_from": 0.15, "a_hit": 0.6, "a_end": 1.0, "hit": 0.36, "dur": 0.74,
		"dmg": 20.0, "post": 14.0, "range": 2.5, "arc": 150.0, "kb": 1.3, "stam": 18.0, "stop": 0.09, "shake": 0.12, "cancel": false, "lunge": 0.8},
	"heavy": {"anim": "1H_Melee_Attack_Chop", "a_from": 0.38, "a_hit": 0.6, "a_end": 1.0, "hit": 0.12, "dur": 0.5,
		"dmg": 34.0, "post": 32.0, "range": 2.7, "arc": 160.0, "kb": 2.2, "stam": 0.0, "stop": 0.12, "shake": 0.25, "cancel": false, "lunge": 1.2},
	"dash": {"anim": "1H_Melee_Attack_Stab", "a_from": 0.0, "a_hit": 0.25, "a_end": 0.7, "hit": 0.12, "dur": 0.42,
		"dmg": 18.0, "post": 10.0, "range": 1.4, "arc": 360.0, "kb": 0.5, "stam": 0.0, "stop": 0.06, "shake": 0.06, "cancel": false, "lunge": 0.0},
	"counter": {"anim": "Block_Attack", "a_from": 0.0, "a_hit": 0.45, "a_end": 0.9, "hit": 0.18, "dur": 0.5,
		"dmg": 12.0, "post": 45.0, "range": 2.6, "arc": 200.0, "kb": 2.5, "stam": 0.0, "stop": 0.12, "shake": 0.15, "cancel": false, "lunge": 0.3},
	"exec": {"anim": "1H_Melee_Attack_Chop", "a_from": 0.2, "a_hit": 0.6, "a_end": 1.0, "hit": 0.55, "dur": 1.1,
		"dmg": 90.0, "post": 0.0, "range": 3.0, "arc": 360.0, "kb": 2.5, "stam": 0.0, "stop": 0.2, "shake": 0.35, "cancel": false, "lunge": 0.0},
}

## 고블린 패턴: kind normal(막기·패링·구르기) · red(막기 불가: 패링·구르기) · yellow(구르기만)
const PAT := {
	"quick": {"w": 45, "steps": [{"kind": "normal", "wind": 0.5, "dmg": 12.0}, {"kind": "normal", "wind": 0.32, "dmg": 12.0}], "rec": 0.9},
	"red": {"w": 25, "steps": [{"kind": "red", "wind": 0.9, "dmg": 26.0}], "rec": 1.1},
	"yellow": {"w": 15, "steps": [{"kind": "yellow", "wind": 0.85, "dmg": 22.0}], "rec": 1.0},
	"feint": {"w": 15, "steps": [{"kind": "red", "wind": 0.9, "hold": 0.55, "dmg": 26.0}], "rec": 1.1},
}
const E_AHIT := 0.55   # 고블린 Attack 동작 속 맞는 순간
const E_AEND := 1.1

static func wanted() -> bool:
	if OS.get_cmdline_user_args().has("--swordlab"):
		return true
	if OS.has_feature("web"):
		var q = JavaScriptBridge.eval("window.location.search", true)
		return typeof(q) == TYPE_STRING and String(q).contains("swordlab")
	return false

# ───────── 몸 (모형 + 동작) ─────────
class Body:
	var root: Node3D
	var model: Node3D
	var ap: AnimationPlayer
	var meshes: Array = []
	var over: StandardMaterial3D
	var flash := 0.0
	var tint := Color(1, 1, 1, 0)
	var cur := ""
	var yaw := 0.0
	var want_yaw := 0.0

	func _init(parent: Node3D, file: String, height: float, keep: Array, loops: Array) -> void:
		root = Node3D.new()
		parent.add_child(root)
		model = (load(file) as PackedScene).instantiate() as Node3D
		root.add_child(model)
		over = StandardMaterial3D.new()
		over.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		over.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		over.albedo_color = Color(1, 1, 1, 0)
		var all := model.find_children("*", "MeshInstance3D", true, false)
		for mi: MeshInstance3D in all:
			if mi.get_parent() is BoneAttachment3D and not keep.has(String(mi.name)) and not String(mi.name).contains("Helmet") and not String(mi.name).contains("Cape"):
				mi.visible = false
				continue
			mi.material_overlay = over
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			meshes.append(mi)
		var h := 1.0
		var body_mesh: MeshInstance3D = null
		for mi: MeshInstance3D in meshes:
			if not (mi.get_parent() is BoneAttachment3D):
				if body_mesh == null or mi.get_aabb().size.y > body_mesh.get_aabb().size.y:
					body_mesh = mi
		if file.contains("Goblin"):
			h = body_mesh.get_aabb().size.y if body_mesh else 1.0
		else:
			var lo := 999.0
			var hi := -999.0
			for mi: MeshInstance3D in meshes:
				var ab: AABB = mi.get_aabb()
				var tr: Transform3D = model.global_transform.affine_inverse() * mi.global_transform if mi.is_inside_tree() else mi.transform
				for k in 8:
					var y := (tr * ab.get_endpoint(k)).y
					lo = minf(lo, y)
					hi = maxf(hi, y)
			h = maxf(0.1, hi - lo)
		model.scale = Vector3.ONE * (height / h)
		ap = model.find_child("AnimationPlayer", true, false)
		for n: String in loops:
			if ap.has_animation(n):
				ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR

	func play(n: String, blend := 0.1, spd := 1.0, from := 0.0) -> void:
		if not ap.has_animation(n):
			return
		ap.play(n, blend)
		if from > 0.0:
			ap.seek(from, true)
		ap.speed_scale = spd
		cur = n

	func loop(n: String, spd := 1.0) -> void:
		if cur != n:
			play(n, 0.15, spd)
		ap.speed_scale = spd

	func face(dir: Vector3, snap := false) -> void:
		if dir.length() < 0.01:
			return
		want_yaw = atan2(dir.x, dir.z)
		if snap:
			yaw = want_yaw

	func fwd() -> Vector3:
		return Vector3(sin(yaw), 0, cos(yaw))

	func tick(dt: float, turn: float) -> void:
		yaw = lerp_angle(yaw, want_yaw, clampf(turn * dt, 0.0, 1.0))
		root.rotation.y = yaw
		flash = maxf(0.0, flash - dt * 6.0)
		var c := tint
		if flash > 0.0:
			c = Color(1, 1, 1, maxf(tint.a, flash * 0.75))
		over.albedo_color = c

	func free_all() -> void:
		root.queue_free()

# ───────── 고블린 한 마리 ─────────
class Foe:
	var id := 0
	var b: Body
	var pos := Vector3.ZERO
	var vel := Vector3.ZERO
	var hp := 320.0
	var post := 0.0
	var post_t := 0.0
	var state := "chase"
	var t := 0.0
	var pat: Dictionary = {}
	var step := 0
	var cd := 1.0
	var hit_done := false
	var glinted := false
	var kind: Dictionary = {}     # 적 종류 (이름·체력·패턴·동작) — _foe_kind 참고
	var max_hp := 320.0
	var max_post := 100.0
	var awake := true             # 플레이어를 알아챘는지 (새 게임: 가까이 와서 보여야 깨어남)
	var phase := 1
	var a_hit := 0.55             # 지금 치는 동작 속 맞는 순간·끝
	var a_end := 1.1
	var home := Vector3.ZERO
	var gone := false
	var tele_o: MeshInstance3D
	var tele_f: MeshInstance3D
	var mat_o: StandardMaterial3D
	var mat_f: StandardMaterial3D
	var tag: Label3D
	var orbit := 1.0
	var bar: Control              # 머리 위 미니 막대 (체력 + 균형)
	var bar_hp: ColorRect
	var bar_post: ColorRect

	func alive() -> bool:
		return state != "dead"

	func busy() -> bool:
		return state == "windup" or state == "strike"

# ───────── 기력 동그라미 (캐릭터 옆) ─────────
class StamRing:
	extends Control
	var ratio := 1.0
	var alpha := 0.0
	var low := false
	func _draw() -> void:
		if alpha <= 0.01:
			return
		var c := Vector2(18, 18)
		draw_arc(c, 13.0, 0.0, TAU, 40, Color(0, 0, 0, 0.55 * alpha), 7.0, true)
		var col := Color(0.62, 0.9, 0.38, alpha) if not low else Color(1.0, 0.42, 0.3, alpha)
		if ratio > 0.005:
			draw_arc(c, 13.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, maxi(4, int(40 * ratio)), col, 5.0, true)

# ───────── 상태 ─────────
var cam: Camera3D
var cam_pitch := 42.0
var cam_size := 8.5
var cam_target := Vector3.ZERO
var shake := 0.0
var sfx: Sfx
var hud: CanvasLayer
var ui := {}
var mouse_g := Vector3.ZERO
var cursor: MeshInstance3D
var paused := false

var pb: Body
var p_pos := Vector3(0, 0, 4)
var p_hp := 100.0
var p_stam := 100.0
var p_stam_t := 0.0
var p_full_t := 0.0          # 기력이 가득 찬 뒤 지난 시간 (동그라미 숨기기)
var p_state := "free"
var p_t := 0.0
var p_atk: Dictionary = {}
var p_atk_key := ""
var p_hit_done := false
var p_combo := 0
var p_buffer := false
var p_combo_until := 0.0
var p_press_ms := -1
var p_press_s := 0.0          # 왼쪽 누른 게임 시각 (모으기는 누른 순간부터 잼)
var p_lmb := false
var p_rmb := false          # 막기 누르는 중 (키보드 모드 = 오른쪽 클릭, 마우스 모드 = E)
var mouse_mode := false      # (12-06 23:48 팀장님) 마우스 모드: 오른쪽 클릭 이동 · 왼쪽 공격 · E 막기
var move_target := Vector3.ZERO
var move_active := false
var move_held := false
var move_marker: MeshInstance3D
var p_parry_ms := -100000
var p_parry_used := true
var p_last_press_ms := -100000
var p_dodge_dir := Vector3.ZERO
var p_dodge_ms := -100000
var p_dodge_from := Vector3.ZERO
var p_empower_until := -1.0
var p_dash_cd := 0.0
var p_stance_cd := 0.0
var p_dash_from := Vector3.ZERO
var p_dash_dir := Vector3.ZERO
var p_vel := Vector3.ZERO
var p_focus: Foe = null      # 반격·처형 대상
var weapon := "sword"         # sword | bow  (1 · 2 키)
var arrows := 30
var p_draw_from := 0.0        # 시위를 당기기 시작한 게임 시각
var p_multi_cd := 0.0
var bow: Node3D
var bow_string: Array = []    # 시위 두 토막 (위·아래)
var bow_tip_top := Vector3.ZERO
var bow_tip_bot := Vector3.ZERO
var hand_r: Node3D
var aim_line: MeshInstance3D
var shield: MeshInstance3D
var has_shield := true
var p_ads := 0.0        # 조준 정도 0~1 (우클릭 꾹)
var p_kick := 0.0       # 쏜 직후 벌어짐(도)
var reticle: Node3D     # 덕코프식 조준점 (가운데 점 + 네 개의 눈금)
var reticle_ticks: Array = []
var shots: Array = []         # 날아가는 화살 {n, dir, dmg, post, kb, life, pierce, hit, big}
var now_s := 0.0

var foes: Array = []         # Foe
var next_id := 1
var e_passive := false
var lock: Foe = null
var lock_ring: MeshInstance3D
var assist_on := true        # 보조 조준: 락온 없이도 마우스 쪽 가까운 적에게 공격이 쏠림
var assist_ring: MeshInstance3D
var lock_tag: Label3D
var fan_mesh: ArrayMesh
var circle_mesh: ArrayMesh
var charge_ring: MeshInstance3D
var stam_ring: StamRing

var hitstop_until := 0
var slow_until := 0
var trail: MeshInstance3D
var trail_im: ImmediateMesh
var trail_pts: Array = []
var sword: MeshInstance3D
var sword_ax := Vector3.UP
var sword_len := 1.0
var floaters: Array = []
var events: Array = []
var test_mode := false
## 엘든링식 규칙 (새 게임 시험판이 켬): 기술은 집중력 · 회복 병 · 바닥 범위 표시 없음 · 피해 숫자 끔 · 등 뒤 치명타 · 휘두르면 끝까지
var elden := false
var show_numbers := true
var p_fp := 100.0
var flasks := 4
var p_drank := false
var arena_r := 12.0
var foe_height := 1.6
var foe_respawn := true      # 쓰러뜨린 적이 다시 나타나는지 (시험장은 예, 새 게임은 아니오)
var max_hp := 100.0          # 플레이어 최대 체력 (새 게임: 강화로 늘어남)
var max_flasks := 4
var dmg_mul := 1.0
## 새 게임이 바꾸는 값들 (유물·가방 무게·황혼 깊이)
var dodge_extra := 0.0       # 구르기에 더 드는 기력
var back_mul := 1.5          # 등 뒤 치명타 배수
var fp_parry := 12.0         # 패링하면 차는 집중력
var hurt_mul := 1.0          # 받는 피해 배수
var move_mul := 1.0          # 걷는 빠르기 배수
var foe_dmg_mul := 1.0       # 적 피해 배수
var dead_msg := "쓰러짐 — 2초 뒤 다시"
var show_foe_id := true
var amb_path := "res://assets/audio/amb/amb_dungeon.ogg"
var glints: Array = []
var glint_tex: ImageTexture
var glint_hold := -1.0     # 점검용: 0 이상이면 번쩍임을 그 시점에 붙잡아 둠 (사진 찍기)

# ───────── 만들기 ─────────
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	test_mode = OS.get_cmdline_user_args().has("--labtest")
	sfx = Sfx.new()
	add_child(sfx)
	_build_world()
	pb = Body.new(self, CHARS + "Knight.glb", 1.8, ["1H_Sword", "Round_Shield"], ["Idle", "Running_A", "Blocking", "Walking_A", "Walking_Backwards", "Running_Strafe_Left", "Running_Strafe_Right"])
	pb.play("Idle")
	pb.face(Vector3(0, 0, -1), true)
	_style_body(pb, false)
	_find_sword()
	_build_bow()
	_build_fx()
	_build_hud()
	var amb := AudioStreamPlayer.new()
	var st = load(amb_path)
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
		amb.stream = st
		amb.volume_db = -16.0
		add_child(amb)
		amb.play()
	_reset()
	if test_mode:
		_run_test.call_deferred()

## 새 판(새 게임 시험판)이 바꿔 끼우는 자리들
func _style_body(_b: Body, _foe: bool) -> void:
	pass

func _title() -> String:
	return "검 전투 시험장"

func _respawn_pos() -> Vector3:
	return Vector3(0, 0, 5)

func _build_world() -> void:
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = cam_size
	cam.near = 0.1
	cam.far = 200.0
	add_child(cam)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.035, 0.05)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.45, 0.55)
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.05
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, 30, 0)
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)
	var img := Image.create(256, 256, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for y in 256:
		for x in 256:
			var tile := (int(x / 128.0) + int(y / 128.0)) % 2
			var b := 0.26 + 0.03 * tile + rng.randf_range(-0.025, 0.025)
			var edge := mini(x % 128, y % 128) < 3 or mini(127 - x % 128, 127 - y % 128) < 2
			if edge:
				b = 0.12
			img.set_pixel(x, y, Color(b * 0.95, b, b * 1.08))
	var tex := ImageTexture.create_from_image(img)
	var floor_m := StandardMaterial3D.new()
	floor_m.albedo_texture = tex
	floor_m.uv1_scale = Vector3(20, 20, 1)
	floor_m.roughness = 0.95
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	var fl := MeshInstance3D.new()
	fl.mesh = pm
	fl.material_override = floor_m
	add_child(fl)
	var pil_m := StandardMaterial3D.new()
	pil_m.albedo_color = Color(0.32, 0.31, 0.34)
	pil_m.roughness = 0.9
	for i in 10:
		var a := TAU * float(i) / 10.0
		var c := CylinderMesh.new()
		c.top_radius = 0.55
		c.bottom_radius = 0.65
		c.height = 4.0
		var p := MeshInstance3D.new()
		p.mesh = c
		p.material_override = pil_m
		p.position = Vector3(cos(a) * 13.5, 2.0, sin(a) * 13.5)
		add_child(p)
		if i % 2 == 0:
			var o := OmniLight3D.new()
			o.light_color = Color(1.0, 0.6, 0.3)
			o.light_energy = 1.6
			o.omni_range = 7.0
			o.position = Vector3(cos(a) * 12.4, 2.6, sin(a) * 12.4)
			add_child(o)
	var ring := MeshInstance3D.new()
	ring.mesh = _ring_mesh(6.0, 6.15, 64)
	ring.material_override = _flat_mat(Color(0.55, 0.65, 0.9, 0.25))
	ring.position.y = 0.01
	add_child(ring)

func _flat_mat(c: Color, add := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m

func _fan(deg: float, seg := 40) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := deg_to_rad(deg) * 0.5
	for i in seg:
		var a0 := -half + 2.0 * half * float(i) / seg
		var a1 := -half + 2.0 * half * float(i + 1) / seg
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(sin(a0), 0, cos(a0)))
		st.add_vertex(Vector3(sin(a1), 0, cos(a1)))
	return st.commit()

func _ring_mesh(r0: float, r1: float, seg: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in seg:
		var a0 := TAU * float(i) / seg
		var a1 := TAU * float(i + 1) / seg
		var p00 := Vector3(cos(a0) * r0, 0, sin(a0) * r0)
		var p01 := Vector3(cos(a0) * r1, 0, sin(a0) * r1)
		var p10 := Vector3(cos(a1) * r0, 0, sin(a1) * r0)
		var p11 := Vector3(cos(a1) * r1, 0, sin(a1) * r1)
		st.add_vertex(p00); st.add_vertex(p01); st.add_vertex(p11)
		st.add_vertex(p00); st.add_vertex(p11); st.add_vertex(p10)
	return st.commit()

## 코드로 만든 활: 나무 활대(호) + 시위. 오른손(앞으로 뻗는 손)에 쥠
func _build_bow() -> void:
	hand_r = pb.model.find_child("handslot_r", true, false)
	bow = Node3D.new()
	add_child(bow)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.42, 0.27, 0.15)
	wood.roughness = 0.8
	var r := 0.6
	var pts: Array = []
	for i in 9:
		var a := deg_to_rad(-62.0 + 124.0 * float(i) / 8.0)
		pts.append(Vector3(0, r * sin(a), r * cos(a) - r * cos(deg_to_rad(62.0))))
	for i in 8:
		var a0: Vector3 = pts[i]
		var a1: Vector3 = pts[i + 1]
		var seg := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		var thick := 0.03 if absi(i - 4) <= 1 else 0.022
		cm.top_radius = thick
		cm.bottom_radius = thick
		cm.height = a0.distance_to(a1) + 0.01
		cm.radial_segments = 6
		seg.mesh = cm
		seg.material_override = wood
		seg.position = (a0 + a1) * 0.5
		var d := (a1 - a0).normalized()
		seg.basis = Basis(Quaternion(Vector3.UP, d))
		bow.add_child(seg)
	bow_tip_top = pts[8]
	bow_tip_bot = pts[0]
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.9, 0.88, 0.8)
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 2:
		var st := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.006
		c.bottom_radius = 0.006
		c.height = 1.0
		c.radial_segments = 4
		st.mesh = c
		st.material_override = sm
		bow.add_child(st)
		bow_string.append(st)
	bow.visible = false
	# 활 조준선
	aim_line = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.04, 1.0)
	aim_line.mesh = qm
	aim_line.material_override = _flat_mat(Color(1.0, 0.95, 0.75, 0.45), true)
	aim_line.visible = false
	add_child(aim_line)

## 시위 당긴 정도(0~1)에 맞춰 활을 손에 붙이고 시위를 그린다
func _update_bow(pull: float) -> void:
	if not bow.visible:
		return
	var fw := pb.fwd()
	var right := Vector3.UP.cross(fw).normalized()
	var hand := hand_r.global_position if hand_r else p_pos + Vector3(0, 1.1, 0)
	bow.global_transform = Transform3D(Basis(right, Vector3.UP, fw), hand - fw * 0.318)
	var mid := Vector3(0, 0, -0.04 - 0.28 * pull)
	var ends := [bow_tip_top, bow_tip_bot]
	for i in 2:
		var st: MeshInstance3D = bow_string[i]
		var a: Vector3 = ends[i]
		st.position = (a + mid) * 0.5
		st.basis = Basis(Quaternion(Vector3.UP, (mid - a).normalized())).scaled(Vector3(1, a.distance_to(mid), 1))

func _set_weapon(w: String) -> void:
	if w == weapon or p_state in ["dead", "exec", "attack", "dodge"]:
		return
	weapon = w
	_set_p("free")
	p_press_ms = -1
	if sword:
		sword.visible = w == "sword"
	if shield:
		shield.visible = w == "sword" and has_shield
	bow.visible = w == "bow"
	sfx.play("equip", -2.0)
	_say("검" if w == "sword" else "활 (화살 %d)" % arrows, Color(0.95, 0.9, 0.75), 0.7)

func _bow_draw_start() -> void:
	if arrows <= 0:
		_say("화살 없음 (R 다시 시작으로 채움)", Color(1.0, 0.6, 0.4), 0.8)
		return
	p_draw_from = now_s
	_set_p("draw")
	pb.face(_aim_dir(), true)
	pb.play("1H_Ranged_Aiming", 0.08, 1.0)
	sfx.play("charge", -8.0, 1.3)

func _bow_release() -> void:
	var k := clampf((now_s - p_draw_from) / T["draw_full"], 0.0, 1.0)
	var full := k >= 0.999
	var dir := _aim_dir()
	var spread := _bow_spread(k)
	dir = dir.rotated(Vector3.UP, deg_to_rad(randf_range(-spread, spread)))
	p_kick = minf(p_kick + T["bow_kick"], 10.0)
	_fire_arrow(dir, lerpf(T["bow_dmg_min"], T["bow_dmg_max"], k), lerpf(T["bow_post_min"], T["bow_post_max"], k), full)
	_set_p("shoot")
	pb.face(dir, true)
	pb.play("1H_Ranged_Shoot", 0.03, 2.0, 0.25)

## 지금 화살이 벌어지는 각(도): 그냥 쏘면 크게, 우클릭을 꾹 누르면 0.6초에 걸쳐 1도까지 좁혀짐
func _bow_spread(k := 1.0) -> float:
	var base: float = lerpf(T["bow_hip"], T["bow_ads_min"], p_ads)
	var moving := 1.0 if _move_input() != Vector3.ZERO else 0.0
	return base + T["bow_move_add"] * moving * (1.0 - 0.6 * p_ads) + T["bow_draw_add"] * (1.0 - k) + p_kick

func _fire_arrow(dir: Vector3, dmg: float, post: float, full: bool) -> void:
	if arrows <= 0:
		return
	arrows -= 1
	var n := Node3D.new()
	var shaft := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.018
	cm.bottom_radius = 0.018
	cm.height = 0.8
	cm.radial_segments = 5
	shaft.mesh = cm
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(0.75, 0.6, 0.4)
	if full:
		mm.emission_enabled = true
		mm.emission = Color(1.0, 0.85, 0.5)
		mm.emission_energy_multiplier = 1.5
	shaft.material_override = mm
	shaft.rotation.x = PI * 0.5
	n.add_child(shaft)
	var tip := MeshInstance3D.new()
	var tb := BoxMesh.new()
	tb.size = Vector3(0.06, 0.06, 0.14)
	tip.mesh = tb
	var tm := StandardMaterial3D.new()
	tm.albedo_color = Color(0.85, 0.87, 0.9)
	tm.metallic = 0.6
	tip.material_override = tm
	tip.position.z = 0.45
	n.add_child(tip)
	var fl := MeshInstance3D.new()
	var fb := BoxMesh.new()
	fb.size = Vector3(0.1, 0.01, 0.16)
	fl.mesh = fb
	fl.material_override = _flat_mat(Color(0.9, 0.9, 0.85, 0.9))
	fl.position.z = -0.36
	n.add_child(fl)
	n.position = p_pos + Vector3(0, 1.15, 0) + dir * 0.6
	n.rotation.y = atan2(dir.x, dir.z)
	add_child(n)
	shots.append({"n": n, "dir": dir, "dmg": dmg, "post": post, "kb": 1.2 if full else 0.3, "life": T["arrow_life"], "pierce": 1 if full else 0, "hit": [], "big": full})
	sfx.play("arrow", -2.0, 1.15 if full else 1.0)
	if full:
		shake = maxf(shake, 0.05)

func _update_shots(dt: float) -> void:
	for sh in shots.duplicate():
		var n: Node3D = sh["n"]
		var from := n.position
		var to: Vector3 = from + (sh["dir"] as Vector3) * T["arrow_speed"] * dt
		n.position = to
		sh["life"] = float(sh["life"]) - dt
		var done := float(sh["life"]) <= 0.0 or Vector2(to.x, to.z).length() > arena_r + 1.0 or _shot_blocked(from, to)
		for f: Foe in foes:
			if not f.alive() or (sh["hit"] as Array).has(f):
				continue
			var a := Vector3(from.x, 0, from.z)
			var b2 := Vector3(to.x, 0, to.z)
			var cp := Geometry3D.get_closest_point_to_segment(f.pos, a, b2)
			if cp.distance_to(f.pos) <= 0.55:
				(sh["hit"] as Array).append(f)
				var big: bool = sh["big"]
				_damage_enemy(f, float(sh["dmg"]), float(sh["post"]), float(sh["kb"]), sh["dir"], 0.06 if big else 0.03, 0.06 if big else 0.0, big)
				if int(sh["pierce"]) <= 0:
					done = true
					break
				sh["pierce"] = int(sh["pierce"]) - 1
		if done:
			n.queue_free()
			shots.erase(sh)

func _multishot() -> void:
	if p_state != "free" and p_state != "draw":
		return
	if arrows < 3:
		_say("화살이 모자람", Color(1.0, 0.6, 0.4), 0.6)
		return
	if elden:
		if not _spend_fp(T["multi_fp"], T["multi_stam"]):
			return
	else:
		if p_multi_cd > 0.0:
			_say("세 발 쏘기 재사용 %.1f초" % p_multi_cd, Color(0.8, 0.8, 0.8), 0.5)
			return
		if not _spend(T["multi_stam"]):
			return
		p_multi_cd = T["multi_cd"]
	var d := _aim_dir()
	for i in 3:
		_fire_arrow(d.rotated(Vector3.UP, deg_to_rad(T["multi_spread"] * float(i - 1))), 14.0, 6.0, false)
	_set_p("shoot")
	pb.face(d, true)
	pb.play("1H_Ranged_Shoot", 0.03, 2.0, 0.25)
	_say("세 발 쏘기", Color(0.95, 0.9, 0.75), 0.5)

func _find_sword() -> void:
	for mi: MeshInstance3D in pb.meshes:
		if String(mi.name) == "1H_Sword":
			sword = mi
		elif String(mi.name) == "Round_Shield":
			shield = mi
	if sword:
		var s := sword.get_aabb().size
		sword_ax = Vector3.UP
		if s.x > s.y and s.x > s.z:
			sword_ax = Vector3.RIGHT
		elif s.z > s.y:
			sword_ax = Vector3.BACK
		sword_len = s.dot(sword_ax)

func _sword_pts() -> Array:
	if sword == null:
		return [p_pos + Vector3.UP, p_pos + Vector3.UP * 1.5]
	var c := sword.get_aabb().get_center()
	var half := sword_ax * sword_len * 0.5
	var e0 := c - half
	var e1 := c + half
	if e0.length() > e1.length():
		var tmp := e0
		e0 = e1
		e1 = tmp
	return [sword.global_transform * e0.lerp(e1, 0.3), sword.global_transform * e1]

func _build_fx() -> void:
	fan_mesh = _fan(110.0)
	circle_mesh = _fan(360.0, 48)
	charge_ring = MeshInstance3D.new()
	charge_ring.mesh = _ring_mesh(0.9, 1.05, 48)
	charge_ring.material_override = _flat_mat(Color(1.0, 0.85, 0.4, 0.6), true)
	charge_ring.visible = false
	add_child(charge_ring)
	cursor = MeshInstance3D.new()
	cursor.mesh = _ring_mesh(0.22, 0.28, 24)
	cursor.material_override = _flat_mat(Color(1, 1, 1, 0.35))
	add_child(cursor)
	reticle = Node3D.new()
	add_child(reticle)
	var dot := MeshInstance3D.new()
	dot.mesh = _ring_mesh(0.0, 0.06, 12)
	dot.material_override = _flat_mat(Color(1, 1, 1, 0.8))
	reticle.add_child(dot)
	for i in 4:
		var t := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.28, 0.01, 0.05)
		t.mesh = bm
		t.material_override = _flat_mat(Color(1, 1, 1, 0.75))
		reticle.add_child(t)
		reticle_ticks.append(t)
	reticle.visible = false
	move_marker = MeshInstance3D.new()
	move_marker.mesh = _ring_mesh(0.3, 0.4, 32)
	move_marker.material_override = _flat_mat(Color(0.55, 0.95, 0.55, 0.6))
	move_marker.visible = false
	add_child(move_marker)
	lock_ring = MeshInstance3D.new()
	lock_ring.mesh = _ring_mesh(0.75, 0.86, 40)
	lock_ring.material_override = _flat_mat(Color(1.0, 0.92, 0.7, 0.75))
	lock_ring.visible = false
	add_child(lock_ring)
	assist_ring = MeshInstance3D.new()
	assist_ring.mesh = _ring_mesh(0.7, 0.78, 40)
	assist_ring.material_override = _flat_mat(Color(1, 1, 1, 0.28))
	assist_ring.visible = false
	add_child(assist_ring)
	lock_tag = Label3D.new()
	lock_tag.text = "▼"
	lock_tag.font_size = 48
	lock_tag.pixel_size = 0.006
	lock_tag.outline_size = 10
	lock_tag.modulate = Color(1.0, 0.92, 0.7)
	lock_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lock_tag.no_depth_test = true
	lock_tag.visible = false
	add_child(lock_tag)
	trail_im = ImmediateMesh.new()
	trail = MeshInstance3D.new()
	trail.mesh = trail_im
	var tm := StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	tm.vertex_color_use_as_albedo = true
	tm.cull_mode = BaseMaterial3D.CULL_DISABLED
	trail.material_override = tm
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trail)

# ───────── 고블린 만들기·지우기 ─────────
## 적 종류 표. 기본은 시험장 고블린 하나 — 새 판이 덮어써서 종류를 늘린다.
## name 이름 · file 모형 · height 키 · keep 보일 부속 · hp 체력 · post 균형 · speed 걷는 빠르기 · reach 멈춰 서는 거리
## anim/a_hit/a_end 기본 공격 동작 · pats 패턴(무게 w) · pats2 체력 절반 아래 패턴 · armor 맞아도 안 움찔 · boss 보스
## reach_mul 공격 범위 배수 · rad 몸 반지름
func _foe_kind(_id: String) -> Dictionary:
	return {"id": "goblin", "name": "고블린 전사", "file": CHARS + "Goblin_Warrior.glb", "height": foe_height, "keep": [],
		"hp": T["e_hp"], "post": T["e_post"], "speed": T["e_speed"], "reach": T["e_reach"],
		"anim": "Attack", "a_hit": E_AHIT, "a_end": E_AEND, "pats": PAT}

func _foe_notice(_f: Foe, _dist: float) -> bool:
	return true

func _on_foe_dead(_f: Foe) -> void:
	pass

func _on_phase(_f: Foe) -> void:
	pass

func _after_respawn() -> void:
	pass

## 쫓아갈 방향 (새 게임: 벽에 가려 안 보이면 길을 따라 돌아옴)
func _chase_dir(_f: Foe, dirp: Vector3) -> Vector3:
	return dirp

## 플레이어가 안 보여서 더 다가가야 하는지 (멀리서 쏘는 적)
func _blocked_view(_f: Foe) -> bool:
	return false

## 쏘는 공격 (step 에 shot 이 있으면 휘두르는 대신 이게 불림)
func _foe_shoot(_f: Foe, _st: Dictionary) -> void:
	pass

func _on_parry(_f: Foe) -> void:
	pass

func _on_execute() -> void:
	pass

## 플레이어가 한 번 휘두른 뒤 (새 게임: 통·항아리 부수기)
func _after_strike(_a: Dictionary) -> void:
	pass

func _shot_blocked(_from: Vector3, _to: Vector3) -> bool:
	return false

func _add_foe(at: Vector3, kind_id := "") -> Foe:
	var f := Foe.new()
	f.kind = _foe_kind(kind_id)
	f.max_hp = float(f.kind["hp"])
	f.max_post = float(f.kind["post"])
	f.home = at
	f.id = next_id
	next_id += 1
	f.orbit = 1.0 if f.id % 2 == 0 else -1.0
	f.b = Body.new(self, String(f.kind["file"]), float(f.kind["height"]), f.kind.get("keep", []), ["Idle", "Running_A"])
	f.b.play("Idle")
	_style_body(f.b, true)
	f.pos = at
	f.hp = f.max_hp
	f.cd = 1.0 + randf() * 0.6
	var d := p_pos - at
	f.b.face(d if d.length() > 0.1 else Vector3.BACK, true)
	f.mat_o = _flat_mat(Color(1, 0.2, 0.1, 0.18))
	f.mat_f = _flat_mat(Color(1, 0.2, 0.1, 0.4))
	f.tele_o = MeshInstance3D.new()
	f.tele_o.material_override = f.mat_o
	f.tele_o.visible = false
	add_child(f.tele_o)
	f.tele_f = MeshInstance3D.new()
	f.tele_f.material_override = f.mat_f
	f.tele_f.visible = false
	add_child(f.tele_f)
	f.tag = Label3D.new()
	f.tag.text = "F  처형"
	f.tag.font_size = 56
	f.tag.pixel_size = 0.006
	f.tag.outline_size = 14
	f.tag.modulate = Color(1.0, 0.85, 0.35)
	f.tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	f.tag.no_depth_test = true
	f.tag.visible = false
	add_child(f.tag)
	# 머리 위 미니 막대: 위 = 체력(빨강), 아래 = 균형(주황, 가운데서 양쪽으로 참)
	f.bar = Control.new()
	f.bar.size = Vector2(60, 12)
	f.bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(ui["foebars"] as Control).add_child(f.bar)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.62)
	bg.size = Vector2(60, 7)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.bar.add_child(bg)
	f.bar_hp = ColorRect.new()
	f.bar_hp.color = Color(0.86, 0.24, 0.2)
	f.bar_hp.position = Vector2(1, 1)
	f.bar_hp.size = Vector2(58, 5)
	f.bar_hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.bar.add_child(f.bar_hp)
	var pbg := ColorRect.new()
	pbg.color = Color(0, 0, 0, 0.55)
	pbg.position = Vector2(6, 8)
	pbg.size = Vector2(48, 4)
	pbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.bar.add_child(pbg)
	f.bar_post = ColorRect.new()
	f.bar_post.color = Color(1.0, 0.72, 0.25)
	f.bar_post.position = Vector2(30, 9)
	f.bar_post.size = Vector2(0, 2)
	f.bar_post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.bar.add_child(f.bar_post)
	foes.append(f)
	return f

func _remove_foe(f: Foe) -> void:
	f.b.free_all()
	f.tele_o.queue_free()
	f.tele_f.queue_free()
	f.tag.queue_free()
	f.bar.queue_free()
	foes.erase(f)
	if lock == f:
		lock = null
	if lock_ring:
		_update_lock()

func _spawn_more() -> void:
	if foes.size() >= MAX_FOES:
		_say("몬스터는 %d마리까지" % MAX_FOES, Color(0.9, 0.9, 0.9), 0.8)
		return
	var best := Vector3.ZERO
	var best_d := -1.0
	for i in 12:
		var a := TAU * float(i) / 12.0 + randf() * 0.3
		var c := p_pos + Vector3(cos(a), 0, sin(a)) * 6.0
		if Vector2(c.x, c.z).length() > 11.0:
			c = c.normalized() * 11.0
		var md := 99.0
		for f: Foe in foes:
			md = minf(md, f.pos.distance_to(c))
		if md > best_d:
			best_d = md
			best = c
	_add_foe(best)
	sfx.play("growl", -4.0)
	_say("몬스터 추가 — 지금 %d마리" % foes.size(), Color(0.9, 0.95, 1.0), 0.8)

func _remove_one() -> void:
	if foes.size() <= 1:
		return
	_remove_foe(foes[foes.size() - 1])
	_say("몬스터 하나 뺌 — 지금 %d마리" % foes.size(), Color(0.9, 0.95, 1.0), 0.8)

# ───────── 화면 글자·막대 ─────────
func _bar(parent: Control, pos: Vector2, size: Vector2, col: Color) -> Array:
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.55)
	bg.position = pos
	bg.size = size
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bg)
	var fg := ColorRect.new()
	fg.color = col
	fg.position = pos + Vector2(2, 2)
	fg.size = size - Vector2(4, 4)
	fg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(fg)
	return [bg, fg, size.x - 4]

func _label(parent: Control, pos: Vector2, text: String, size := 15, col := Color(0.92, 0.9, 0.85)) -> Label:
	var l := Label.new()
	l.position = pos
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 5)
	parent.add_child(l)
	return l

func _button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 14)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.11, 0.1, 0.85)
	sb.border_color = Color(0.75, 0.62, 0.38, 0.9)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	var sh := sb.duplicate() as StyleBoxFlat
	sh.bg_color = Color(0.22, 0.19, 0.14, 0.95)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sh)
	b.add_theme_stylebox_override("pressed", sh)
	b.add_theme_color_override("font_color", Color(0.95, 0.88, 0.72))
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _build_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(root)
	ui["root"] = root
	# 머리 위 막대들은 다른 글자보다 아래에 깔림
	var fb := Control.new()
	fb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fb)
	ui["foebars"] = fb
	_label(root, Vector2(24, 18), "체력", 13)
	ui["hp"] = _bar(root, Vector2(64, 20), Vector2(260, 16), Color(0.78, 0.22, 0.2))
	ui["emp"] = _label(root, Vector2(64, 62 if elden else 40), "", 13, Color(1.0, 0.85, 0.4))
	if elden:
		_label(root, Vector2(24, 40), "집중", 13)
		ui["fp"] = _bar(root, Vector2(64, 43), Vector2(200, 11), Color(0.28, 0.5, 0.92))
		ui["flask"] = _label(root, Vector2(280, 38), "", 14, Color(1.0, 0.8, 0.45))
	stam_ring = StamRing.new()
	stam_ring.size = Vector2(36, 36)
	stam_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(stam_ring)
	ui["ename"] = _label(root, Vector2(0, 14), "", 14)
	ui["ehp"] = _bar(root, Vector2(0, 36), Vector2(420, 14), Color(0.75, 0.2, 0.18))
	var pbg := ColorRect.new()
	pbg.color = Color(0, 0, 0, 0.5)
	pbg.size = Vector2(320, 8)
	pbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(pbg)
	ui["pbg"] = pbg
	var pfg := ColorRect.new()
	pfg.color = Color(1.0, 0.72, 0.25)
	pfg.size = Vector2(0, 4)
	pfg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(pfg)
	ui["epost"] = pfg
	ui["epost_l"] = _label(root, Vector2(0, 64), "균형 — 가득 차면 무너짐", 11, Color(0.8, 0.75, 0.6))
	var mid := Label.new()
	mid.size = Vector2(600, 50)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_theme_font_size_override("font_size", 30)
	mid.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	mid.add_theme_constant_override("outline_size", 8)
	root.add_child(mid)
	ui["mid"] = mid
	ui["mid_t"] = 0.0
	var guide := _label(root, Vector2(24, 0), "", 13, Color(0.85, 0.85, 0.82))
	guide.text = _guide_text()
	ui["guide"] = guide
	var br := _label(root, Vector2(0, 0), "", 14)
	br.size = Vector2(420, 70)
	br.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ui["br"] = br
	var leg := _label(root, Vector2(0, 0), "", 13)
	leg.size = Vector2(310, 70)
	leg.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	leg.text = "흰 부채꼴  평타 — 막기·패링·구르기\n붉은색  막기 불가 — 패링·구르기\n노란색  구르기만"
	ui["leg"] = leg
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	root.add_child(box)
	ui["btns"] = box
	ui["modebtn"] = _button(box, "조작: 키보드 모드", _toggle_mode)
	_button(box, "－ 몬스터", _remove_one)
	_button(box, "＋ 몬스터 추가", _spawn_more)
	var hurt := ColorRect.new()
	hurt.set_anchors_preset(Control.PRESET_FULL_RECT)
	hurt.color = Color(0.7, 0.05, 0.05, 0.0)
	hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hurt)
	ui["hurt"] = hurt
	var pz := ColorRect.new()
	pz.set_anchors_preset(Control.PRESET_FULL_RECT)
	pz.color = Color(0.02, 0.02, 0.03, 0.62)
	pz.mouse_filter = Control.MOUSE_FILTER_STOP
	pz.visible = false
	hud.add_child(pz)
	ui["pause"] = pz
	var pl := Label.new()
	pl.set_anchors_preset(Control.PRESET_FULL_RECT)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pl.add_theme_font_size_override("font_size", 40)
	pl.add_theme_color_override("font_color", Color(0.95, 0.9, 0.8))
	pl.text = "일시정지"
	pz.add_child(pl)
	var pl2 := Label.new()
	pl2.set_anchors_preset(Control.PRESET_FULL_RECT)
	pl2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pl2.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pl2.position.y = 46
	pl2.add_theme_font_size_override("font_size", 16)
	pl2.add_theme_color_override("font_color", Color(0.8, 0.78, 0.72))
	pl2.text = "ESC  계속하기"
	pz.add_child(pl2)

func _say(text: String, col := Color(1, 1, 1), dur := 0.9) -> void:
	var l: Label = ui["mid"]
	l.text = text
	l.add_theme_color_override("font_color", col)
	ui["mid_t"] = dur
	events.append(text)

func _float(pos: Vector3, text: String, col: Color, big := false) -> void:
	if not show_numbers:
		return
	var l := Label3D.new()
	l.text = text
	l.font_size = 72 if big else 48
	l.pixel_size = 0.006
	l.outline_size = 12
	l.modulate = col
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = pos + Vector3(randf_range(-0.3, 0.3), 2.0, randf_range(-0.3, 0.3))
	add_child(l)
	floaters.append({"n": l, "t": 0.0})

## 엘든링식: 바닥 범위 대신, 치기 직전 무기 쪽에서 번쩍 (흰 = 막기·패링·구르기 / 붉은 = 패링·구르기 / 노란 = 구르기만)
func _glint(f: Foe, kind: String) -> void:
	if glint_tex == null:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var u := (float(x) - 31.5) / 31.5
				var v := (float(y) - 31.5) / 31.5
				var r := sqrt(u * u + v * v)
				var a := pow(clampf(1.0 - r, 0.0, 1.0), 1.5) / (1.0 + 60.0 * absf(u * v))
				a = clampf(a * 1.6 + pow(clampf(1.0 - r * 2.2, 0.0, 1.0), 2.0), 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, a))
		glint_tex = ImageTexture.create_from_image(img)
	var col := Color(1.0, 1.0, 0.95)
	if kind == "red":
		col = Color(1.0, 0.28, 0.18)
	elif kind == "yellow":
		col = Color(1.0, 0.85, 0.2)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.no_depth_test = true
	m.albedo_texture = glint_tex
	m.albedo_color = col
	var q := QuadMesh.new()
	q.size = Vector2(2.0, 2.0)
	var n := MeshInstance3D.new()
	n.mesh = q
	n.material_override = m
	n.position = f.pos + Vector3(0, float(f.kind["height"]) * 0.82, 0) + f.b.fwd() * 0.35
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	glints.append({"n": n, "m": m, "t": 0.0, "col": col})
	if kind == "normal":
		sfx.play("block", -14.0, 1.9)
	events.append("번쩍임 " + kind)

func _update_glints(rdt: float) -> void:
	for g in glints.duplicate():
		g["t"] = (float(g["t"]) + rdt) if glint_hold < 0.0 else glint_hold
		var k := float(g["t"]) / 0.28
		var n: MeshInstance3D = g["n"]
		n.scale = Vector3.ONE * (0.5 + 1.1 * sin(minf(k, 1.0) * PI))
		var c: Color = g["col"]
		c.a = clampf(1.0 - k * k, 0.0, 1.0)
		(g["m"] as StandardMaterial3D).albedo_color = c
		if k >= 1.0:
			n.queue_free()
			glints.erase(g)

func _sparks(pos: Vector3, col: Color, n := 18, spd := 6.0) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = n
	p.lifetime = 0.35
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = spd * 0.5
	p.initial_velocity_max = spd
	p.gravity = Vector3(0, -14, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var bm := BoxMesh.new()
	bm.size = Vector3(0.06, 0.06, 0.06)
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.albedo_color = col
	bm.material = mm
	p.mesh = bm
	p.position = pos
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.0, true, false, true).timeout.connect(p.queue_free)

func _hitstop(sec: float) -> void:
	hitstop_until = maxi(hitstop_until, Time.get_ticks_msec() + int(sec * 1000.0))

func _slow(sec: float) -> void:
	slow_until = maxi(slow_until, Time.get_ticks_msec() + int(sec * 1000.0))

# ───────── 입력 ─────────
func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and (ev as InputEventKey).physical_keycode == KEY_ESCAPE:
		_toggle_pause()
		return
	if paused:
		return
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_lmb_down()
			else:
				_lmb_up()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			if mouse_mode:
				move_held = mb.pressed
				if mb.pressed:
					_set_move_target(mouse_g)
			elif mb.pressed:
				_rmb_down()
			else:
				p_rmb = false
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_MIDDLE:
			_toggle_lock()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam_size = clampf(cam_size - 0.8, 6.0, 16.0)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam_size = clampf(cam_size + 0.8, 6.0, 16.0)
	elif ev is InputEventKey and not ev.pressed:
		if mouse_mode and (ev as InputEventKey).physical_keycode == KEY_E:
			p_rmb = false
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		var kc := (ev as InputEventKey).physical_keycode
		if kc == KEY_F1:
			_toggle_mode()
			return
		if mouse_mode:
			match kc:
				KEY_E:
					_rmb_down()
					return
				KEY_W:
					_stance()
					return
				KEY_SPACE:
					_dodge()
					return
				KEY_S:
					move_active = false
					return
		match kc:
			KEY_1: _set_weapon("sword")
			KEY_2: _set_weapon("bow")
			KEY_3: _toggle_shield()
			KEY_SHIFT: _dodge()
			KEY_Q: _dash()
			KEY_E: _stance()
			KEY_F: _execute()
			KEY_TAB: _next_lock()
			KEY_G:
				assist_on = not assist_on
				_say("보조 조준 켬" if assist_on else "보조 조준 끔", Color(0.8, 0.9, 1.0))
			KEY_P:
				e_passive = not e_passive
				_say("적 공격 멈춤" if e_passive else "적 공격 다시 시작", Color(0.8, 0.9, 1.0))
			KEY_V:
				cam_pitch = 50.0 if cam_pitch < 46.0 else 42.0
				_say("카메라 %d°" % int(cam_pitch), Color(0.8, 0.9, 1.0))
			KEY_R:
				if elden:
					_flask()
				else:
					_reset()
			KEY_N:
				if elden:
					show_numbers = not show_numbers
					_say("피해 숫자 켬" if show_numbers else "피해 숫자 끔", Color(0.8, 0.9, 1.0))
			_: _extra_key(kc)

func _extra_key(_kc: int) -> void:
	pass

func _toggle_shield() -> void:
	has_shield = not has_shield
	if shield:
		shield.visible = weapon == "sword" and has_shield
	sfx.play("equip", -2.0)
	_say("방패 낌 (막기 85%·기력 1배·앞 90°)" if has_shield else "방패 벗음 (막기 70%·기력 1.5배·앞 75°)", Color(0.95, 0.9, 0.75), 1.0)

func _toggle_pause() -> void:
	paused = not paused
	(ui["pause"] as ColorRect).visible = paused
	if paused:
		p_lmb = false
		p_rmb = false
		p_press_ms = -1
		Engine.time_scale = 0.0
	else:
		Engine.time_scale = 1.0

## 마우스 모드: 찍은 곳까지 걸어감
func _set_move_target(at: Vector3) -> void:
	var fl := Vector2(at.x, at.z)
	if fl.length() > arena_r:
		fl = fl.normalized() * arena_r
	move_target = Vector3(fl.x, 0, fl.y)
	move_active = true

func _toggle_mode() -> void:
	mouse_mode = not mouse_mode
	move_active = false
	move_held = false
	p_rmb = false
	(ui["modebtn"] as Button).text = "조작: 마우스 모드" if mouse_mode else "조작: 키보드 모드"
	(ui["guide"] as Label).text = _guide_text()
	_say("마우스 모드 — 오른쪽 클릭 이동 · E 막기" if mouse_mode else "키보드 모드 — WASD 이동 · 오른쪽 막기", Color(0.8, 0.95, 1.0), 1.4)

func _guide_text() -> String:
	if mouse_mode:
		return "마우스 모드 (F1 바꾸기)\n오른쪽 클릭  이동 (누르고 있으면 계속 따라감)  ·  S  멈추기\n왼쪽 클릭  공격 (3연타 · 길게 누르면 모아 베기) — 마우스 쪽 적에게 쏠림\nE 누르고 있기  막기  ·  맞기 직전에 누르기  패링\n스페이스  구르기 (마우스 쪽으로)  ·  Q 돌진 베기  ·  W 방패 반격  ·  F 처형\n1 검·방패  ·  2 활 (왼쪽 당겼다 놓기 · E 꾹 = 조준점 좁히기 · Q 세 발 쏘기)  ·  3 방패 벗기/끼기\n휠 클릭  락온  ·  탭  마우스 근처 적으로  ·  ESC  일시정지"
	return "키보드 모드 (F1 바꾸기)\nWASD 이동  ·  공격은 마우스 쪽 가까운 적에게 자동으로 쏠림 (G 끄기)\n왼쪽 클릭  공격 (3연타 · 길게 누르면 모아 베기)\n오른쪽 누르고 있기  막기  ·  맞기 직전에 누르기  패링\n쉬프트  구르기  ·  Q 돌진 베기  ·  E 방패 반격  ·  F 처형\n1 검·방패  ·  2 활 (왼쪽 당겼다 놓기 · 오른쪽 꾹 = 조준점 좁히기 · Q 세 발 쏘기)  ·  3 방패 벗기/끼기\n휠 클릭  락온  ·  탭  마우스 근처 적으로  ·  ESC  일시정지"

func _move_input() -> Vector3:
	if mouse_mode:
		if not move_active:
			return Vector3.ZERO
		var to := move_target - p_pos
		to.y = 0
		if to.length() < 0.15:
			move_active = false
			return Vector3.ZERO
		return to.normalized()
	var x := 0.0
	var y := 0.0
	if Input.is_physical_key_pressed(KEY_D): x += 1.0
	if Input.is_physical_key_pressed(KEY_A): x -= 1.0
	if Input.is_physical_key_pressed(KEY_W): y += 1.0
	if Input.is_physical_key_pressed(KEY_S): y -= 1.0
	if x == 0.0 and y == 0.0:
		return Vector3.ZERO
	var b := cam.global_transform.basis
	var r := Vector3(b.x.x, 0, b.x.z).normalized()
	var f := Vector3(-b.z.x, 0, -b.z.z).normalized()
	return (r * x + f * y).normalized()

## 공격 방향: 락온이면 대상 쪽 → 보조 조준 대상이 있으면 그쪽 → 아니면 마우스 쪽
func _aim_dir(reach := -1.0) -> Vector3:
	var tgt := mouse_g
	if lock != null:
		tgt = lock.pos
	else:
		var a := _assist_target(reach)
		if a != null:
			tgt = a.pos
	var d := tgt - p_pos
	d.y = 0
	return d.normalized() if d.length() > 0.05 else pb.fwd()

## 보조 조준: 마우스 방향에서 40도 안, 거리 안의 살아 있는 적 중 가장 맞추기 좋은 적
func _assist_target(reach := -1.0) -> Foe:
	if not assist_on or lock != null:
		return null
	var md := mouse_g - p_pos
	md.y = 0
	if md.length() < 0.05:
		md = pb.fwd()
	md = md.normalized()
	var maxd: float = T["assist_dist"] if reach < 0.0 else reach
	var max_ang: float = T["assist_ang"]
	if weapon == "bow":
		return null   # 활은 보조 조준 없이 조준점(영점)으로만 맞힌다
	var best: Foe = null
	var bs := 999.0
	for f: Foe in foes:
		if not f.alive():
			continue
		var to := f.pos - p_pos
		to.y = 0
		var dist := to.length()
		if dist > maxd or dist < 0.05:
			continue
		var ang := rad_to_deg(md.angle_to(to.normalized()))
		if ang > max_ang:
			continue
		var score := ang / max_ang + dist / maxd * 0.6
		if score < bs:
			bs = score
			best = f
	return best

# ───────── 락온 ─────────
func _lock_candidates() -> Array:
	var out: Array = []
	for f: Foe in foes:
		if f.alive() and f.pos.distance_to(p_pos) <= T["lock_range"]:
			out.append(f)
	return out

func _toggle_lock() -> void:
	if lock != null:
		lock = null
		_say("락온 풀림", Color(0.85, 0.85, 0.85), 0.5)
		return
	var cands := _lock_candidates()
	if cands.is_empty():
		_say("가까운 적이 없음", Color(0.85, 0.85, 0.85), 0.5)
		return
	var best: Foe = null
	var bd := 999.0
	for f: Foe in cands:
		var d := f.pos.distance_to(mouse_g) * 0.6 + f.pos.distance_to(p_pos) * 0.4
		if d < bd:
			bd = d
			best = f
	lock = best
	sfx.play("ui_click", -2.0, 1.4)
	_say("락온", Color(1.0, 0.92, 0.7), 0.5)

func _next_lock() -> void:
	var cands := _lock_candidates()
	if cands.is_empty():
		return
	if lock == null:
		_toggle_lock()
		return
	# (12-06 23:25 팀장님) 지금 대상을 빼고 마우스에 가장 가까운 적으로
	var best: Foe = null
	var bd := 999.0
	for f: Foe in cands:
		if f == lock:
			continue
		var d := f.pos.distance_to(mouse_g)
		if d < bd:
			bd = d
			best = f
	if best:
		lock = best
		sfx.play("ui_click", -2.0, 1.6)

func _update_lock() -> void:
	if lock != null and (not lock.alive() or lock.pos.distance_to(p_pos) > T["lock_break"]):
		var old := lock
		lock = null
		if not old.alive():
			var bd := 999.0
			for f: Foe in _lock_candidates():
				var d := f.pos.distance_to(p_pos)
				if d < bd:
					bd = d
					lock = f
	lock_ring.visible = lock != null
	lock_tag.visible = lock != null
	var at := _assist_target()
	assist_ring.visible = at != null and p_state != "dead"
	if at:
		assist_ring.position = at.pos + Vector3(0, 0.025, 0)
	cursor.visible = lock == null
	if lock:
		lock_ring.position = lock.pos + Vector3(0, 0.03, 0)
		lock_tag.position = lock.pos + Vector3(0, 2.75 + 0.08 * sin(now_s * 6.0), 0)

# ───────── 입력 → 플레이어 행동 ─────────
func _lmb_down() -> void:
	p_lmb = true
	if weapon == "bow":
		if p_state in ["free", "shoot"]:
			_bow_draw_start()
		return
	if p_state == "attack":
		p_buffer = true
		return
	if p_state == "free":
		p_press_ms = Time.get_ticks_msec()
		p_press_s = now_s

func _lmb_up() -> void:
	p_lmb = false
	if weapon == "bow":
		if p_state == "draw":
			_bow_release()
		return
	if p_state == "charge":
		if now_s - p_press_s >= T["charge_full"] - 0.001:
			_start_attack("heavy")
		else:
			_start_attack("s1")
		p_press_ms = -1
		return
	if p_press_ms >= 0 and p_state == "free":
		p_press_ms = -1
		_combo_attack()

func _rmb_down() -> void:
	p_rmb = true
	if weapon == "bow":
		return   # 활을 든 동안 오른쪽(마우스 모드 E) = 조준. 막기·패링 없음
	var now := Time.get_ticks_msec()
	if now - p_last_press_ms >= int(T["parry_lock"] * 1000.0) or p_parry_used:
		p_parry_ms = now
		p_parry_used = false
	p_last_press_ms = now
	if p_state == "attack" and (p_atk.get("cancel", false) or p_hit_done):
		_set_p("free")
	elif p_state == "charge":
		_set_p("free")

func _set_p(s: String) -> void:
	p_state = s
	p_t = 0.0
	if s != "charge":
		charge_ring.visible = false

func _spend(n: float) -> bool:
	if n <= 0.0:
		return true
	if p_stam <= 0.5:
		_say("기력 부족", Color(1.0, 0.6, 0.4), 0.5)
		return false
	p_stam = maxf(0.0, p_stam - n)
	p_stam_t = 0.0
	return true

## 엘든링식: 기술은 재사용 대기 없이 집중력(푸른 막대)을 씀. 집중력은 적을 베거나 패링하면 조금 차고, 등불에서 쉬면 가득 참.
func _spend_fp(fp: float, stam: float) -> bool:
	if p_fp < fp:
		_say("집중력 부족", Color(0.55, 0.75, 1.0), 0.5)
		return false
	if not _spend(stam):
		return false
	p_fp -= fp
	return true

func _gain_fp(n: float) -> void:
	if elden:
		p_fp = minf(T["fp"], p_fp + n)

## 엘든링식: 회복 병 — 횟수 제한, 마시는 동안 느리게 걷고 무방비
func _flask() -> void:
	if p_state != "free":
		return
	if flasks <= 0:
		_say("회복 병이 비었음 — 등불에서 쉬면 채워짐", Color(1.0, 0.6, 0.4), 0.8)
		return
	if p_hp >= max_hp - 0.01:
		_say("체력이 가득함", Color(0.8, 0.8, 0.8), 0.5)
		return
	flasks -= 1
	p_drank = false
	_set_p("drink")
	pb.play("Use_Item", 0.08, 1.2)
	sfx.play("potion", -4.0)

func _combo_attack(chain := false) -> void:
	var key := "s1"
	if chain or now_s <= p_combo_until:
		key = ["s1", "s2", "s3"][p_combo % 3]
	else:
		p_combo = 0
	_start_attack(key)

func _start_attack(key: String) -> void:
	var a: Dictionary = ATK[key]
	if not _spend(float(a["stam"])):
		_set_p("free")
		return
	p_atk = a
	p_atk_key = key
	if mouse_mode:
		move_active = false   # 마우스 모드: 공격은 제자리에서
	p_hit_done = false
	p_buffer = false
	_set_p("attack")
	if key == "s1" or key == "s2" or key == "s3":
		p_combo = (["s1", "s2", "s3"].find(key) + 1) % 3
	var d := _aim_dir()
	if (key == "exec" or key == "counter") and p_focus != null:
		d = (p_focus.pos - p_pos)
		d.y = 0
		d = d.normalized()
	pb.face(d, true)
	var spd := (float(a["a_hit"]) - float(a["a_from"])) / float(a["hit"])
	pb.play(String(a["anim"]), 0.05, spd, float(a["a_from"]))
	trail_pts.clear()
	sfx.play("swing_heavy" if key in ["s3", "heavy", "exec"] else "swing", -2.0)

func _dodge() -> void:
	if p_state in ["dodge", "hurt", "dead", "exec"]:
		return
	if p_state == "attack" and (not (p_atk.get("cancel", false) or p_hit_done) or p_atk_key == "exec"):
		return
	if elden and p_state == "attack" and not p_hit_done:
		return   # 엘든링식: 휘두르기 시작하면 맞는 순간까지는 못 끊음
	if p_state == "drink":
		return
	if not _spend(maxf(5.0, T["dodge_stam"] + dodge_extra)):
		return
	var d := _move_input()
	var back := false
	if mouse_mode:
		d = mouse_g - p_pos
		d.y = 0
		d = d.normalized() if d.length() > 0.05 else pb.fwd()
		move_active = false
	elif d == Vector3.ZERO:
		d = -pb.fwd()
		back = true
	p_dodge_dir = d
	p_dodge_ms = Time.get_ticks_msec()
	p_dodge_from = p_pos
	_set_p("dodge")
	if back:
		pb.play("Dodge_Backward", 0.05, 1.0)
	else:
		pb.face(d, true)
		pb.play("Dodge_Forward", 0.05, 1.0)
	sfx.play("dash", -6.0)

func _dash() -> void:
	if weapon == "bow":
		_multishot()
		return
	if p_state != "free" and not (p_state == "attack" and (p_atk.get("cancel", false) or p_hit_done)):
		return
	if elden:
		if not _spend_fp(T["dash_fp"], T["dash_stam"]):
			return
	else:
		if p_dash_cd > 0.0:
			_say("돌진 베기 재사용 %.1f초" % p_dash_cd, Color(0.8, 0.8, 0.8), 0.5)
			return
		if not _spend(T["dash_stam"]):
			return
		p_dash_cd = T["dash_cd"]
	p_dash_from = p_pos
	p_dash_dir = _aim_dir(T["assist_dash"])
	_start_attack("dash")
	sfx.play("dash", -2.0)

func _stance() -> void:
	if weapon == "bow":
		_say("방패는 근접에서만 (1로 검·방패)", Color(0.8, 0.8, 0.8), 0.6)
		return
	if not has_shield:
		_say("방패가 없음 (3으로 끼기)", Color(0.8, 0.8, 0.8), 0.6)
		return
	if p_state != "free":
		return
	if elden:
		if not _spend_fp(T["stance_fp"], T["stance_stam"]):
			return
	else:
		if p_stance_cd > 0.0:
			_say("방패 반격 재사용 %.1f초" % p_stance_cd, Color(0.8, 0.8, 0.8), 0.5)
			return
		if not _spend(T["stance_stam"]):
			return
		p_stance_cd = T["stance_cd"]
	_set_p("stance")
	pb.face(_aim_dir(), true)
	pb.play("Blocking", 0.08, 1.0)
	pb.tint = Color(1.0, 0.8, 0.3, 0.25)
	sfx.play("empower", -6.0)

func _execute() -> void:
	if p_state in ["dead", "exec"]:
		return
	var best: Foe = null
	var bd := 3.0
	for f: Foe in foes:
		if f.state == "broken":
			var d := f.pos.distance_to(p_pos)
			if d <= bd:
				bd = d
				best = f
	if best == null:
		return
	var d2 := p_pos - best.pos
	d2.y = 0
	p_pos = best.pos + d2.normalized() * 1.4
	p_focus = best
	_start_attack("exec")
	p_state = "exec"
	_slow(0.45)
	sfx.play("shout", -4.0)

func _hurt_player(dmg: float, from: Vector3, msg := "") -> void:
	dmg *= hurt_mul
	p_hp = maxf(0.0, p_hp - dmg)
	_float(p_pos, "%d" % int(dmg), Color(1.0, 0.4, 0.35))
	(ui["hurt"] as ColorRect).color.a = 0.28
	sfx.play("hurt", -2.0)
	shake = maxf(shake, 0.12)
	pb.flash = 0.6
	var away := p_pos - from
	away.y = 0
	p_vel = away.normalized() * 4.0
	if msg != "":
		_say(msg, Color(1.0, 0.45, 0.4), 0.7)
	if p_hp <= 0.0:
		_set_p("dead")
		pb.play("Death_A", 0.1)
		_say(dead_msg, Color(1, 0.4, 0.4), 2.0)
		sfx.play("death")
	else:
		_set_p("hurt")
		pb.play("Hit_A", 0.05, 1.3)

func _p_update(dt: float) -> void:
	p_t += dt
	p_dash_cd = maxf(0.0, p_dash_cd - dt)
	p_stance_cd = maxf(0.0, p_stance_cd - dt)
	p_stam_t += dt
	if p_stam_t >= T["stam_delay"] and p_state != "dodge":
		var rate: float = T["stam_regen_block"] if (p_state == "free" and _guarding()) else T["stam_regen"]
		p_stam = minf(T["stam"], p_stam + rate * dt)
	p_full_t = p_full_t + dt if p_stam >= T["stam"] - 0.01 else 0.0
	p_pos += p_vel * dt
	p_vel *= exp(-10.0 * dt)
	var mv := _move_input()
	var aim := _aim_dir()
	match p_state:
		"free":
			if weapon == "sword" and p_press_ms >= 0 and p_lmb and now_s - p_press_s >= T["tap"]:
				p_press_ms = -1
				if p_stam > 0.5:
					_set_p("charge")
					_spend(25.0)
					pb.face(aim, true)
					pb.play("1H_Melee_Attack_Chop", 0.0, 0.0, 0.38)
					charge_ring.visible = true
					sfx.play("charge", -4.0)
					return
			if p_rmb and weapon == "bow":
				# 활 조준: 천천히 걸으며 조준선
				pb.face(aim)
				_apply_move(mv, T["move"] * T["bow_move"], dt)
				pb.loop("1H_Ranged_Aiming", 1.0)
			elif _guarding():
				pb.face(aim)
				_apply_move(mv, T["move"] * T["block_move"], dt)
				if pb.cur != "Blocking" and pb.cur != "Block_Hit":
					pb.play("Blocking", 0.1)
				elif pb.cur == "Block_Hit" and not pb.ap.is_playing():
					pb.play("Blocking", 0.1)
			elif mv != Vector3.ZERO:
				if lock != null:
					# 락온: 적을 바라본 채로 옆걸음·뒷걸음
					pb.face(aim)
					var fw := pb.fwd()
					var side := fw.cross(Vector3.UP)
					var fdot := mv.dot(fw)
					var sdot := mv.dot(side)
					var spd: float = T["move"]
					if fdot < -0.5:
						spd *= T["back_move"]
						pb.loop("Walking_Backwards", 1.3)
					elif absf(sdot) > absf(fdot):
						pb.loop("Running_Strafe_Left" if sdot < 0.0 else "Running_Strafe_Right", 1.0)
					else:
						pb.loop("Running_A", 1.1)
					_apply_move(mv, spd, dt)
				else:
					pb.face(mv)
					_apply_move(mv, T["move"], dt)
					pb.loop("Running_A", 1.1)
			else:
				if lock != null:
					pb.face(aim)
				pb.loop("Idle")
		"charge":
			pb.face(aim)
			_apply_move(mv, T["move"] * T["charge_move"], dt)
			var k := clampf((now_s - p_press_s) / T["charge_full"], 0.0, 1.0)
			charge_ring.scale = Vector3.ONE * (1.6 - 0.6 * k)
			(charge_ring.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.85, 0.4, 0.25 + 0.6 * k) if k < 1.0 else Color(1.0, 1.0, 0.7, 0.95)
			charge_ring.position = p_pos + Vector3(0, 0.03, 0)
			if k >= 1.0 and not charge_ring.has_meta("full"):
				charge_ring.set_meta("full", true)
				pb.flash = 0.5
				sfx.play("perk", -6.0)
			if k < 1.0:
				charge_ring.remove_meta("full")
		"attack", "exec":
			var a := p_atk
			var hit_t: float = a["hit"]
			var dur: float = a["dur"]
			if p_t < hit_t and float(a["lunge"]) > 0.0:
				p_pos += pb.fwd() * float(a["lunge"]) / hit_t * dt
			if p_atk_key == "dash":
				var k2 := clampf(p_t / 0.22, 0.0, 1.0)
				p_pos = p_dash_from + p_dash_dir * 5.0 * (1.0 - pow(1.0 - k2, 2.0))
				pb.face(p_dash_dir, true)
			if p_t >= hit_t - 0.13 and p_t <= hit_t + 0.08:
				var sp := _sword_pts()
				trail_pts.append({"b": sp[0], "t": sp[1], "age": 0.0})
			if not p_hit_done and p_t >= hit_t:
				p_hit_done = true
				pb.ap.speed_scale = (float(a["a_end"]) - float(a["a_hit"])) / maxf(0.05, dur - hit_t)
				_player_strike()
			if p_buffer and p_hit_done and p_t >= hit_t + 0.06 and p_atk_key in ["s1", "s2"]:
				p_buffer = false
				_combo_attack(true)
				return
			if p_t >= dur:
				if p_atk_key in ["s1", "s2", "s3"]:
					p_combo_until = now_s + T["combo_win"]
					if p_atk_key == "s3":
						p_combo_until = -1.0
				if p_buffer and p_atk_key in ["s1", "s2"]:
					p_buffer = false
					_combo_attack(true)
					return
				p_buffer = false
				_set_p("free")
		"draw":
			pb.face(aim)
			_apply_move(mv, T["move"] * T["bow_move"], dt)
			var kd := clampf((now_s - p_draw_from) / T["draw_full"], 0.0, 1.0)
			if kd >= 1.0 and not bow.has_meta("full"):
				bow.set_meta("full", true)
				pb.flash = 0.4
				sfx.play("perk", -6.0)
			if kd < 1.0:
				bow.remove_meta("full")
			if not p_lmb:
				_bow_release()
		"shoot":
			if p_t >= 0.22:
				_set_p("free")
				if p_lmb and weapon == "bow":
					_bow_draw_start()
		"dodge":
			var k3 := clampf(p_t / T["dodge_dur"], 0.0, 1.0)
			var spd2: float = T["dodge_dist"] / T["dodge_dur"] * 2.0 * (1.0 - k3)
			p_pos += p_dodge_dir * spd2 * dt
			if p_t >= T["dodge_dur"]:
				_set_p("free")
		"stance":
			pb.face(_aim_dir())
			if p_t >= 1.0:
				# 헛침: 0.3초 빈틈
				pb.tint = Color(1, 1, 1, 0)
				_set_p("recover")
				pb.play("Idle", 0.15)
				_say("헛침", Color(0.75, 0.75, 0.75), 0.4)
		"recover":
			if p_t >= T["whiff"]:
				_set_p("free")
		"drink":
			_apply_move(mv, T["move"] * T["flask_move"], dt)
			if mv != Vector3.ZERO:
				pb.face(mv)
			if not p_drank and p_t >= T["flask_at"]:
				p_drank = true
				p_hp = minf(max_hp, p_hp + T["flask_heal"])
				pb.flash = 0.35
				_sparks(p_pos + Vector3(0, 1.2, 0), Color(1.0, 0.75, 0.3), 14, 2.5)
				events.append("회복 병")
			if p_t >= T["flask_time"]:
				_set_p("free")
		"hurt":
			if p_t >= 0.35:
				_set_p("free")
		"guardbreak":
			if p_t >= 0.9:
				_set_p("free")
		"blockhit":
			if p_t >= 0.22:
				_set_p("free")
		"dead":
			if p_t >= 2.0:
				p_hp = max_hp
				p_stam = T["stam"]
				p_fp = T["fp"]
				flasks = max_flasks
				p_pos = _respawn_pos()
				_set_p("free")
				pb.play("Idle")
				_after_respawn()
	var flat := Vector2(p_pos.x, p_pos.z)
	if flat.length() > arena_r:
		flat = flat.normalized() * arena_r
		p_pos = Vector3(flat.x, 0, flat.y)
	if not (p_state == "dodge" and _iframe()):
		for f: Foe in foes:
			if not f.alive():
				continue
			var dd := p_pos - f.pos
			dd.y = 0
			var fr: float = f.kind.get("rad", 0.95)
			if dd.length() < fr:
				p_pos = f.pos + (dd.normalized() if dd.length() > 0.01 else Vector3.BACK) * fr

## 이동 한 걸음 — 마우스 모드는 찍은 곳을 지나치지 않게 남은 거리까지만
func _apply_move(mv: Vector3, spd: float, dt: float) -> void:
	var step := mv * spd * move_mul * dt
	if mouse_mode and move_active:
		var rem := move_target - p_pos
		rem.y = 0
		if step.length() >= rem.length():
			p_pos += rem
			move_active = false
			return
	p_pos += step

func _guarding() -> bool:
	return p_rmb and weapon == "sword"

func _iframe() -> bool:
	return p_state == "dodge" and Time.get_ticks_msec() - p_dodge_ms <= int(T["dodge_iframe"] * 1000.0)

## 플레이어 칼이 닿는 순간 — 범위 안의 고블린 모두
func _player_strike() -> void:
	var a := p_atk
	_after_strike(a)
	var hits: Array = []
	for f: Foe in foes:
		if not f.alive():
			continue
		if p_atk_key == "exec" and f != p_focus:
			continue
		var to_e := f.pos - p_pos
		to_e.y = 0
		var dist := to_e.length()
		var ok := false
		if p_atk_key == "dash":
			var cp := Geometry3D.get_closest_point_to_segment(f.pos, p_dash_from, p_dash_from + p_dash_dir * 5.0)
			ok = cp.distance_to(f.pos) <= 1.4
		else:
			var ang := rad_to_deg(pb.fwd().angle_to(to_e.normalized())) if dist > 0.01 else 0.0
			ok = dist <= float(a["range"]) + 0.4 and ang <= float(a["arc"]) * 0.5
		if ok:
			hits.append(f)
	if hits.is_empty():
		return
	var emp := now_s <= p_empower_until
	if emp:
		p_empower_until = -1.0
	for f: Foe in hits:
		var dmg: float = float(a["dmg"]) * dmg_mul
		var post: float = a["post"]
		if emp:
			dmg *= T["empower"]
			post *= 2.0
		if f.state == "broken":
			dmg *= 1.5
		var dir := f.pos - p_pos
		dir.y = 0
		if elden and f.state != "broken" and p_atk_key != "exec" and dir.length() > 0.01 and rad_to_deg(f.b.fwd().angle_to(dir.normalized())) <= T["back_ang"]:
			dmg *= back_mul
			post *= back_mul
			_say("등 뒤!", Color(1.0, 0.85, 0.35), 0.6)
			sfx.play("crit", -4.0)
			events.append("등 뒤 치명타")
		_damage_enemy(f, dmg, post, float(a["kb"]), dir.normalized(), float(a["stop"]), float(a["shake"]), emp or p_atk_key in ["s3", "heavy", "exec"])
		if p_atk_key == "exec" and f.alive():
			f.post = 0.0
			f.t = maxf(f.t, T["e_broken"] - 0.6)
	if p_atk_key in ["s1", "s2", "s3", "heavy"]:
		_gain_fp(T["fp_hit"])
	if p_atk_key == "exec":
		_say("처형!", Color(1.0, 0.85, 0.35), 1.2)
		sfx.play("crit")
		_on_execute()

func _damage_enemy(f: Foe, dmg: float, post: float, kb: float, dir: Vector3, stop: float, shk: float, big: bool) -> void:
	f.hp = maxf(0.0, f.hp - dmg)
	f.b.flash = 1.0
	f.vel += dir * kb * 6.0
	_float(f.pos, "%d" % int(dmg), Color(1.0, 0.95, 0.8) if not big else Color(1.0, 0.75, 0.3), big)
	_sparks(f.pos + Vector3(0, 1.0, 0) - dir * 0.3, Color(1.0, 0.3, 0.25), 14, 5.0)
	_hitstop(stop)
	shake = maxf(shake, shk)
	sfx.play("hit_heavy" if big else "hit", -1.0)
	events.append("적 피해 %d" % int(dmg))
	if f.state != "broken" and post > 0.0:
		f.post = minf(f.max_post, f.post + post)
		f.post_t = 0.0
	if f.phase == 1 and f.kind.has("pats2") and f.hp > 0.0 and f.hp <= f.max_hp * 0.5:
		f.phase = 2
		_on_phase(f)
	if f.hp <= 0.0:
		_set_e(f, "dead")
		f.b.play("Death_A", 0.1)
		_hide_tele(f)
		f.b.tint = Color(1, 1, 1, 0)
		sfx.play("kill")
		if foe_respawn:
			_say("고블린 처치 — 다시 나타남", Color(0.9, 0.9, 0.9), 1.5)
		f.awake = true
		_on_foe_dead(f)
		return
	f.awake = true
	if f.state != "broken" and f.post >= f.max_post:
		_break_enemy(f)
		return
	if f.kind.get("armor", false):
		return
	if f.state in ["chase", "idle", "recover"] or (f.state == "windup" and big and _cur_step(f).get("kind", "") == "normal"):
		_set_e(f, "flinch")
		f.b.play("Hit_A", 0.05, 1.8)
		_hide_tele(f)

func _break_enemy(f: Foe) -> void:
	_set_e(f, "broken")
	f.post = f.max_post
	f.b.play("Hit_B", 0.1, 0.6)
	f.b.tint = Color(1.0, 0.8, 0.3, 0.18)
	_hide_tele(f)
	_say("무너짐!  F 로 처형", Color(1.0, 0.85, 0.35), 1.4)
	sfx.play("slam")
	_hitstop(0.1)
	shake = maxf(shake, 0.2)

# ───────── 고블린 ─────────
func _set_e(f: Foe, s: String) -> void:
	f.state = s
	f.t = 0.0
	f.hit_done = false

func _cur_step(f: Foe) -> Dictionary:
	if f.pat.is_empty():
		return {}
	var steps: Array = f.pat["steps"]
	return steps[mini(f.step, steps.size() - 1)]

func _hide_tele(f: Foe) -> void:
	f.tele_o.visible = false
	f.tele_f.visible = false
	if f.state != "broken":
		f.b.tint = Color(1, 1, 1, 0)

func _pick_pattern(f: Foe) -> void:
	var pats: Dictionary = f.kind["pats2"] if (f.phase >= 2 and f.kind.has("pats2")) else f.kind["pats"]
	var tot := 0
	for k in pats:
		tot += int(pats[k]["w"])
	var r := randi() % tot
	for k in pats:
		r -= int(pats[k]["w"])
		if r < 0:
			f.pat = (pats[k] as Dictionary).duplicate()
			f.pat["name"] = k
			break
	f.step = 0
	_begin_step(f)

func _begin_step(f: Foe) -> void:
	_set_e(f, "windup")
	var st := _cur_step(f)
	var kind := String(st["kind"])
	var wind: float = st["wind"]
	f.a_hit = float(st.get("a_hit", f.kind["a_hit"]))
	f.a_end = float(st.get("a_end", f.kind["a_end"]))
	f.b.play(String(st.get("anim", f.kind["anim"])), 0.08, f.a_hit / wind)
	var col := Color(1, 1, 1, 0.16)
	var colf := Color(1, 1, 1, 0.22)
	if kind == "red":
		col = Color(1.0, 0.15, 0.08, 0.18)
		colf = Color(1.0, 0.15, 0.08, 0.42)
		f.b.tint = Color(1.0, 0.2, 0.1, 0.22)
		sfx.play("omen", -4.0)
	elif kind == "yellow":
		col = Color(1.0, 0.82, 0.1, 0.16)
		colf = Color(1.0, 0.82, 0.1, 0.32)
		f.b.tint = Color(1.0, 0.85, 0.2, 0.2)
		sfx.play("growl", -4.0)
	f.mat_o.albedo_color = col
	f.mat_f.albedo_color = colf
	var m := circle_mesh if kind == "yellow" else fan_mesh
	f.tele_o.mesh = m
	f.tele_f.mesh = m
	f.tele_o.visible = not elden
	f.tele_f.visible = not elden
	f.glinted = false

func _e_reach(kind: String, f: Foe = null) -> float:
	var r := 3.0 if kind == "yellow" else 2.5
	if f != null:
		r = float(_cur_step(f).get("reach", r)) * float(f.kind.get("reach_mul", 1.0))
	return r

## 한 번에 한 마리만 공격 (여럿이 동시에 치면 시험이 안 됨)
func _someone_busy(me: Foe) -> bool:
	for o: Foe in foes:
		if o != me and o.busy():
			return true
	return false

func _e_update(f: Foe, dt: float) -> void:
	f.t += dt
	f.cd = maxf(0.0, f.cd - dt)
	f.pos += f.vel * dt
	f.vel *= exp(-9.0 * dt)
	f.post_t += dt
	if f.state != "broken" and f.post_t >= T["e_post_delay"]:
		f.post = maxf(0.0, f.post - T["e_post_decay"] * dt)
	var to_p := p_pos - f.pos
	to_p.y = 0
	var dist := to_p.length()
	var dirp := to_p.normalized() if dist > 0.01 else Vector3.BACK
	match f.state:
		"chase", "idle":
			var waiting := _someone_busy(f)
			if not f.awake:
				f.b.loop("Idle")
				if p_state != "dead" and _foe_notice(f, dist):
					f.awake = true
					f.cd = maxf(f.cd, 0.5)
			elif p_state == "dead":
				f.b.face(dirp)
				f.b.loop("Idle")
			elif f.kind.has("flee") and dist < float(f.kind["flee"]) and f.cd > 0.0:
				# 멀리서 쏘는 적: 다음 공격을 기다리는 동안은 물러난다
				f.b.face(dirp)
				f.pos -= dirp * float(f.kind["speed"]) * 0.75 * dt
				f.b.loop("Running_A", 1.0)
			elif dist > float(f.kind["reach"]) + (0.8 if waiting else 0.0) or _blocked_view(f):
				var cdir := _chase_dir(f, dirp)
				f.b.face(cdir)
				f.pos += cdir * float(f.kind["speed"]) * (float(f.kind.get("speed2", 1.0)) if f.phase >= 2 else 1.0) * dt
				f.b.loop("Running_A", 1.2)
			elif waiting:
				f.b.face(dirp)
				var side := dirp.cross(Vector3.UP) * f.orbit
				f.pos += (side * 1.4 - dirp * maxf(0.0, 2.6 - dist)) * dt
				f.b.loop("Running_A", 0.7)
			else:
				f.b.face(dirp)
				f.b.loop("Idle")
				if f.cd <= 0.0 and not e_passive:
					_pick_pattern(f)
		"windup":
			var st := _cur_step(f)
			var wind: float = st["wind"]
			var hold: float = st.get("hold", 0.0)
			var kind := String(st["kind"])
			if f.t < wind + hold - 0.25:
				f.b.face(dirp)
				if dist > 1.6 * float(f.kind.get("reach_mul", 1.0)):
					f.pos += dirp * float(st.get("rush", 1.2)) * dt
			if hold > 0.0 and f.t >= wind * 0.85 and f.t < wind * 0.85 + hold:
				f.b.ap.speed_scale = 0.0
			elif hold > 0.0 and f.t >= wind * 0.85 + hold:
				f.b.ap.speed_scale = f.a_hit / wind
			var k := clampf(f.t / wind, 0.0, 1.0)
			var r := _e_reach(kind, f)
			f.tele_o.position = f.pos + Vector3(0, 0.02, 0)
			f.tele_f.position = f.pos + Vector3(0, 0.025, 0)
			f.tele_o.rotation.y = f.b.yaw
			f.tele_f.rotation.y = f.b.yaw
			f.tele_o.scale = Vector3(r, 1, r)
			f.tele_f.scale = Vector3(r * k, 1, r * k)
			if kind == "red" and k >= 1.0:
				f.b.tint.a = 0.22 + 0.15 * sin(f.t * 30.0)
			if elden and not f.glinted and f.t >= wind + hold - T["glint_lead"]:
				f.glinted = true
				_glint(f, kind)
			if f.t >= wind + hold:
				_enemy_strike(f)
				if f.state == "windup":
					_set_e(f, "strike")
					f.b.ap.speed_scale = (f.a_end - f.a_hit) / 0.35
				_hide_tele(f)
		"strike":
			if f.t >= 0.35:
				f.step += 1
				var steps: Array = f.pat["steps"]
				if f.step < steps.size():
					_begin_step(f)
				else:
					_set_e(f, "recover")
					f.b.play("Idle", 0.2)
		"recover":
			if f.t >= float(f.pat.get("rec", 1.0)):
				f.cd = randf_range(0.2, 0.6) + 0.5 * float(foes.size() - 1)
				_set_e(f, "chase")
		"flinch":
			if f.t >= 0.3:
				f.cd = maxf(f.cd, 0.35)
				_set_e(f, "chase")
		"stagger":
			if f.t >= float(f.pat.get("stag", 1.0)):
				f.b.tint = Color(1, 1, 1, 0)
				f.cd = 0.4
				_set_e(f, "chase")
		"broken":
			if f.t >= 0.4:
				f.b.ap.speed_scale = 0.0
			f.b.root.rotation.x = lerpf(f.b.root.rotation.x, 0.25, dt * 6.0)
			if f.t >= T["e_broken"]:
				f.post = 0.0
				f.b.tint = Color(1, 1, 1, 0)
				f.b.root.rotation.x = 0.0
				f.cd = 0.6
				_set_e(f, "chase")
				f.b.play("Idle", 0.2)
		"dead":
			if f.t >= 2.5 and not foe_respawn:
				if not f.gone:
					f.gone = true
					_remove_foe.call_deferred(f)
			elif f.t >= 2.5:
				f.hp = f.max_hp
				f.post = 0.0
				var away := -p_pos.normalized() if p_pos.length() > 0.5 else Vector3(0, 0, -1)
				f.pos = (away * 4.0).rotated(Vector3.UP, randf_range(-0.8, 0.8))
				f.b.root.rotation.x = 0.0
				f.cd = 1.0
				_set_e(f, "chase")
				f.b.play("Idle", 0.1)
	if f.state != "broken":
		f.b.root.rotation.x = lerpf(f.b.root.rotation.x, 0.0, dt * 8.0)
	for o: Foe in foes:
		if o == f or not o.alive() or not f.alive():
			continue
		var dd := f.pos - o.pos
		dd.y = 0
		if dd.length() < 1.0:
			f.pos += (dd.normalized() if dd.length() > 0.01 else Vector3.RIGHT) * (1.0 - dd.length()) * 0.5
	var flat := Vector2(f.pos.x, f.pos.z)
	if flat.length() > arena_r:
		flat = flat.normalized() * arena_r
		f.pos = Vector3(flat.x, 0, flat.y)
	f.tag.visible = f.state == "broken" and p_pos.distance_to(f.pos) <= 3.0
	f.tag.position = f.pos + Vector3(0, float(f.kind["height"]) + 0.85, 0)

func _in_attack(f: Foe, kind: String, pos: Vector3) -> bool:
	var to := pos - f.pos
	to.y = 0
	var dist := to.length()
	if kind == "yellow":
		return dist <= _e_reach(kind, f) + 0.3
	var ang := rad_to_deg(f.b.fwd().angle_to(to.normalized())) if dist > 0.01 else 0.0
	return dist <= _e_reach(kind, f) + 0.35 and ang <= float(_cur_step(f).get("arc", 62.0))

## 고블린 공격이 닿는 순간 — 구르기 → 반격 자세 → 패링 → 막기 → 맞음 순서로 판정
func _enemy_strike(f: Foe) -> void:
	var st := _cur_step(f)
	var kind := String(st["kind"])
	if st.get("shot", false):
		_foe_shoot(f, st)
		return
	var dmg: float = float(st["dmg"]) * foe_dmg_mul
	var to_p := p_pos - f.pos
	to_p.y = 0
	var inside := _in_attack(f, kind, p_pos)
	var now := Time.get_ticks_msec()
	var perfect := p_state == "dodge" and now - p_dodge_ms <= int(T["perfect_win"] * 1000.0) + 80 and _in_attack(f, kind, p_dodge_from)
	sfx.play("swing_heavy" if kind != "normal" else "swing", -3.0, 0.85)
	if (not inside and not perfect) or p_state == "dead":
		events.append("빗나감")
		return
	if _iframe() or perfect:
		if perfect:
			_say("완벽 회피!", Color(0.6, 0.9, 1.0))
			sfx.play("perfect")
			_slow(0.35)
			p_empower_until = now_s + 1.5
			p_stam = minf(T["stam"], p_stam + 15.0)
		else:
			events.append("회피")
		return
	if p_state == "stance" and kind != "yellow":
		pb.tint = Color(1, 1, 1, 0)
		_say("방패 반격!", Color(1.0, 0.85, 0.35))
		_sparks(p_pos + Vector3(0, 1.2, 0) - to_p.normalized() * 0.4, Color(1.0, 0.8, 0.3), 24, 7.0)
		_stagger_enemy(f, 1.0)
		p_focus = f
		_start_attack("counter")
		return
	var parry_ok := weapon == "sword" and not p_parry_used and now - p_parry_ms <= int(T["parry_win"] * 1000.0) and p_state in ["free", "attack", "charge", "blockhit"]
	if parry_ok and kind != "yellow":
		p_parry_used = true
		_set_p("free")
		pb.face(-to_p.normalized(), true)
		pb.play("Block_Hit", 0.02, 1.6)
		var post := 40.0 if kind == "red" else 30.0
		_say("패링!" if kind == "normal" else "붉은 공격 패링!", Color(1.0, 0.95, 0.6))
		_sparks(p_pos + Vector3(0, 1.2, 0) - to_p.normalized() * 0.5, Color(1.0, 0.85, 0.4), 30, 9.0)
		sfx.play("block", 2.0, 1.25)
		sfx.play("perfect", -4.0)
		_hitstop(0.14)
		shake = maxf(shake, 0.1)
		p_stam = minf(T["stam"], p_stam + 10.0)
		_gain_fp(fp_parry)
		_on_parry(f)
		f.post = minf(f.max_post, f.post + post)
		f.post_t = 0.0
		if f.post >= f.max_post:
			_break_enemy(f)
		else:
			_stagger_enemy(f, 1.3 if kind == "red" else 1.0)
		return
	var g_ang: float = T["shield_ang"] if has_shield else T["guard_ang"]
	var facing_ok := rad_to_deg(pb.fwd().angle_to(-to_p.normalized())) <= g_ang
	if p_state == "free" and _guarding() and facing_ok:
		if kind == "normal":
			var cost: float = dmg * (T["shield_stam_mul"] if has_shield else T["block_stam_mul"])
			p_stam -= cost
			p_stam_t = 0.0
			var got: float = dmg * (1.0 - (T["shield_cut"] if has_shield else T["block_cut"]))
			if p_stam <= 0.0:
				p_stam = 0.0
				_set_p("guardbreak")
				pb.play("Hit_B", 0.05, 1.0)
				_say("막기 무너짐!", Color(1.0, 0.5, 0.4))
				p_hp = maxf(0.0, p_hp - got)
				sfx.play("hit_heavy")
				shake = maxf(shake, 0.15)
				return
			p_hp = maxf(0.0, p_hp - got)
			pb.play("Block_Hit", 0.03, 1.4)
			_set_p("blockhit")
			p_vel = to_p.normalized() * 3.0
			_float(p_pos, "막음 %d" % int(got), Color(0.8, 0.85, 1.0))
			sfx.play("block")
			_sparks(p_pos + Vector3(0, 1.2, 0) - to_p.normalized() * 0.5, Color(0.9, 0.9, 1.0), 10, 4.0)
			_hitstop(0.05)
			events.append("막기")
			return
		else:
			_hurt_player(dmg, f.pos, "막기 불가 공격!" if kind == "red" else "노란색은 피해야 해요!")
			return
	_hurt_player(dmg, f.pos, "노란색은 피해야 해요!" if (kind == "yellow" and _guarding()) else "")

func _stagger_enemy(f: Foe, sec: float) -> void:
	_hide_tele(f)
	f.pat = f.pat.duplicate()
	f.pat["stag"] = sec
	_set_e(f, "stagger")
	f.b.play("Hit_A", 0.03, 1.0)
	f.b.tint = Color(1.0, 0.9, 0.5, 0.15)

# ───────── 매 프레임 ─────────
func _process(delta: float) -> void:
	if paused:
		Engine.time_scale = 0.0
		return
	var real_ms := Time.get_ticks_msec()
	var ts := 1.0
	if real_ms < hitstop_until:
		ts = 0.03
	elif real_ms < slow_until:
		ts = 0.3
	Engine.time_scale = ts
	var dt := delta
	now_s += dt
	var mp := get_viewport().get_mouse_position()
	var o := cam.project_ray_origin(mp)
	var n := cam.project_ray_normal(mp)
	if absf(n.y) > 0.001:
		mouse_g = o + n * (-o.y / n.y)
	cursor.position = mouse_g + Vector3(0, 0.02, 0)
	if mouse_mode and move_held and not paused:
		_set_move_target(mouse_g)
	move_marker.visible = mouse_mode and move_active
	if move_active:
		move_marker.position = move_target + Vector3(0, 0.03, 0)
		move_marker.scale = Vector3.ONE * (1.0 + 0.12 * sin(now_s * 10.0))
	_p_update(dt)
	for f: Foe in foes:
		_e_update(f, dt)
	_update_lock()
	pb.root.position = p_pos
	pb.tick(dt, 30.0 if p_state in ["free", "charge"] else 14.0)
	for f: Foe in foes:
		f.b.root.position = f.pos
		f.b.tick(dt, 7.0)
	_update_trail(dt)
	_update_shots(dt)
	p_multi_cd = maxf(0.0, p_multi_cd - dt)
	var pull := 0.0
	if p_state == "draw":
		pull = clampf((now_s - p_draw_from) / T["draw_full"], 0.0, 1.0)
	_update_bow(pull)
	aim_line.visible = false
	var ads_rate: float = 1.0 / T["bow_ads_time"]
	if weapon == "bow" and p_rmb and p_state in ["free", "draw", "shoot"]:
		p_ads = minf(1.0, p_ads + ads_rate * dt)
	else:
		p_ads = maxf(0.0, p_ads - 4.0 * dt)
	p_kick = maxf(0.0, p_kick - T["bow_kick_rec"] * dt)
	_update_reticle(pull)
	var rdt := delta / maxf(0.01, ts)
	_update_cam(rdt)
	_update_hud(rdt)
	_update_glints(rdt)

## 덕코프식 조준점: 마우스(락온이면 그 적) 위치에 가운데 점, 둘레 네 눈금이 벌어진 정도만큼 떨어져 있다
func _update_reticle(pull: float) -> void:
	var on := weapon == "bow"
	reticle.visible = on
	cursor.visible = not on and lock == null
	if not on:
		return
	var c := lock.pos if lock != null else mouse_g
	var dist := Vector2(c.x - p_pos.x, c.z - p_pos.z).length()
	var k := pull if p_state == "draw" else 1.0
	var sp := _bow_spread(k)
	var rad := maxf(0.12, dist * tan(deg_to_rad(sp)))
	reticle.position = Vector3(c.x, 0.03, c.z)
	var tight := sp <= T["bow_ads_min"] + 0.6
	var col := Color(1.0, 0.85, 0.35, 0.95) if tight else Color(1, 1, 1, 0.75)
	for i in 4:
		var t: MeshInstance3D = reticle_ticks[i]
		var a := PI * 0.5 * float(i)
		t.position = Vector3(cos(a), 0, sin(a)) * (rad + 0.14)
		t.rotation.y = -a
		(t.material_override as StandardMaterial3D).albedo_color = col
	((reticle.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = col

func _update_trail(dt: float) -> void:
	for p in trail_pts:
		p["age"] = float(p["age"]) + dt
	while not trail_pts.is_empty() and float(trail_pts[0]["age"]) > 0.16:
		trail_pts.pop_front()
	trail_im.clear_surfaces()
	if trail_pts.size() < 2:
		return
	trail_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for p in trail_pts:
		var a := clampf(1.0 - float(p["age"]) / 0.16, 0.0, 1.0)
		trail_im.surface_set_color(Color(0.75, 0.85, 1.0, 0.0))
		trail_im.surface_add_vertex(p["b"])
		trail_im.surface_set_color(Color(0.85, 0.92, 1.0, a * 0.85))
		trail_im.surface_add_vertex(p["t"])
	trail_im.surface_end()

## 화면 위쪽 큰 막대에 보일 적: 락온 대상, 없으면 가장 가까운 살아 있는 적
func _focus_foe() -> Foe:
	if lock != null:
		return lock
	var best: Foe = null
	var bd := 999.0
	for f: Foe in foes:
		var d := f.pos.distance_to(p_pos) + (0.0 if f.alive() else 50.0)
		if d < bd:
			bd = d
			best = f
	return best

func _update_cam(rdt: float) -> void:
	var ff := _focus_foe()
	var look := p_pos
	if ff != null:
		look = p_pos.lerp(ff.pos, 0.35 if lock != null else 0.15)
	cam_target = cam_target.lerp(look, clampf(rdt * 6.0, 0.0, 1.0))
	cam.size = lerpf(cam.size, cam_size, clampf(rdt * 8.0, 0.0, 1.0))
	var b := Basis.from_euler(Vector3(deg_to_rad(-cam_pitch), deg_to_rad(45.0), 0.0))
	shake = maxf(0.0, shake - rdt * 1.2)
	var off := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.6
	cam.global_transform = Transform3D(b, cam_target + b.z * 30.0 + b * off)

func _set_bar(bar: Array, ratio: float) -> void:
	var fg: ColorRect = bar[1]
	fg.size.x = float(bar[2]) * clampf(ratio, 0.0, 1.0)

func _update_hud(rdt: float) -> void:
	var vs := get_viewport().get_visible_rect().size
	var cx := vs.x * 0.5
	(ui["guide"] as Label).position = Vector2(24, vs.y - 156)
	(ui["br"] as Label).position = Vector2(vs.x - 444, vs.y - 84)
	(ui["leg"] as Label).position = Vector2(vs.x - 334, 16)
	var bx := ui["btns"] as HBoxContainer
	bx.position = Vector2(vs.x - 24 - bx.size.x, 86)
	(ui["mid"] as Label).position = Vector2(cx - 300, 92)
	_set_bar(ui["hp"], p_hp / max_hp)
	if elden:
		_set_bar(ui["fp"], p_fp / T["fp"])
		(ui["flask"] as Label).text = "회복 병 %d / %d  (R)" % [flasks, max_flasks]
		(ui["leg"] as Label).text = "치기 직전 번쩍임 —  흰색: 막기·패링·구르기\n붉은색: 막기 불가 (패링·구르기)  ·  노란색: 구르기만"
	# 기력 동그라미: 캐릭터 오른쪽 위, 가득 차고 1초 지나면 사라짐
	var sp := cam.unproject_position(p_pos + Vector3(0, 1.3, 0))
	stam_ring.position = sp + Vector2(26, -30)
	stam_ring.ratio = p_stam / T["stam"]
	stam_ring.low = p_stam < 25.0
	var want_a := 0.0 if p_full_t > 1.0 else 1.0
	stam_ring.alpha = move_toward(stam_ring.alpha, want_a, rdt * 4.0)
	stam_ring.queue_redraw()
	# 고블린 머리 위 미니 막대
	for f: Foe in foes:
		f.bar.visible = f.alive()
		if not f.alive():
			continue
		var hp_pos := cam.unproject_position(f.pos + Vector3(0, float(f.kind["height"]) + 0.45, 0))
		f.bar.position = (hp_pos - Vector2(30, 6)).round()
		f.bar_hp.size.x = 58.0 * clampf(f.hp / f.max_hp, 0.0, 1.0)
		var pw := 46.0 * clampf(f.post / f.max_post, 0.0, 1.0)
		f.bar_post.size.x = pw
		f.bar_post.position.x = 30.0 - pw * 0.5
		f.bar_post.color = Color(1.0, 0.45, 0.2) if f.state == "broken" else Color(1.0, 0.72, 0.25)
	# 큰 적 막대
	var ff := _focus_foe()
	(ui["ename"] as Label).position = Vector2(cx - 210, 14)
	(ui["ename"] as Label).text = ("%s%s  %s" % [String(ff.kind["name"]), "" if (ff.kind.get("boss", false) or not show_foe_id) else " %d" % ff.id, "· 락온" if lock == ff else ""]) if ff else ""
	var ehp: Array = ui["ehp"]
	(ehp[0] as ColorRect).position = Vector2(cx - 210, 36)
	(ehp[1] as ColorRect).position = Vector2(cx - 208, 38)
	_set_bar(ehp, (ff.hp / ff.max_hp) if ff else 0.0)
	(ui["pbg"] as ColorRect).position = Vector2(cx - 160, 54)
	(ui["epost_l"] as Label).position = Vector2(cx - 160, 64)
	var pf: ColorRect = ui["epost"]
	var post := ff.post if ff else 0.0
	var w := 316.0 * clampf(post / (ff.max_post if ff else 100.0), 0.0, 1.0)
	pf.size.x = w
	pf.position = Vector2(cx - w * 0.5, 56)
	pf.color = Color(1.0, 0.45, 0.2) if (ff and ff.state == "broken") else Color(1.0, 0.72, 0.25)
	(ui["emp"] as Label).text = ("무기: 검 (1)  ·  활 (2)" if weapon == "sword" else "무기: 활 (2)  ·  화살 %d / %d" % [arrows, int(T["arrows"])]) + ("     다음 공격 강화!" if now_s <= p_empower_until else "")
	if elden:
		(ui["br"] as Label).text = "%s  집중 %d\n%s 방패 반격  집중 %d\n몬스터 %d마리 · 적 공격 %s · 피해 숫자 %s (N)" % [
			"Q 돌진 베기" if weapon == "sword" else "Q 세 발 쏘기", int(T["dash_fp"]) if weapon == "sword" else int(T["multi_fp"]),
			"W" if mouse_mode else "E", int(T["stance_fp"]),
			foes.size(), "멈춤" if e_passive else "켜짐", "켬" if show_numbers else "끔"]
	else:
		(ui["br"] as Label).text = "Q 돌진 베기  %s\n%s 반격 자세  %s\n몬스터 %d마리 · 보조 조준 %s (G) · 적 공격 %s · 카메라 %d°" % [
			"준비" if p_dash_cd <= 0.0 else "%.1f초" % p_dash_cd,
			"W" if mouse_mode else "E",
			"준비" if p_stance_cd <= 0.0 else "%.1f초" % p_stance_cd,
			foes.size(), "켬" if assist_on else "끔", "멈춤" if e_passive else "켜짐", int(cam_pitch)]
	var mt: float = ui["mid_t"]
	mt = maxf(0.0, mt - rdt)
	ui["mid_t"] = mt
	(ui["mid"] as Label).modulate.a = clampf(mt * 3.0, 0.0, 1.0)
	var hurt: ColorRect = ui["hurt"]
	hurt.color.a = maxf(0.0, hurt.color.a - rdt * 0.9)
	for fl in floaters.duplicate():
		fl["t"] = float(fl["t"]) + rdt
		var l: Label3D = fl["n"]
		l.position.y += rdt * 1.4
		l.modulate.a = clampf(1.0 - (float(fl["t"]) - 0.4) / 0.4, 0.0, 1.0)
		if float(fl["t"]) > 0.8:
			l.queue_free()
			floaters.erase(fl)

func _reset() -> void:
	p_pos = Vector3(0, 0, 4)
	p_hp = max_hp
	p_stam = T["stam"]
	p_vel = Vector3.ZERO
	p_dash_cd = 0.0
	p_stance_cd = 0.0
	p_multi_cd = 0.0
	p_fp = T["fp"]
	flasks = max_flasks
	arrows = int(T["arrows"])
	_set_p("free")
	pb.tint = Color(1, 1, 1, 0)
	pb.play("Idle")
	lock = null
	for f: Foe in foes.duplicate():
		_remove_foe(f)
	_add_foe(Vector3(0, 0, -1))
	cam_target = p_pos
	_say(_title(), Color(0.95, 0.9, 0.8), 1.6)

# ───────── 자동 점검 (--swordlab --labtest) ─────────
func _wait(sec: float) -> void:
	var end := now_s + sec
	while now_s < end:
		await get_tree().process_frame

func _shot(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	if img:
		img.save_png("/tmp/swordlab_%s.png" % name)

func _force_pattern(f: Foe, k: String) -> void:
	f.pat = (PAT[k] as Dictionary).duplicate()
	f.pat["name"] = k
	f.step = 0
	_begin_step(f)

func _check(label: String, cond: bool) -> void:
	print("TEST %s %s" % ["OK " if cond else "BAD", label])

func _run_test() -> void:
	await _wait(0.5)
	var e: Foe = foes[0]
	e_passive = true
	p_pos = Vector3(0, 0, 1.0)
	e.pos = Vector3(0, 0, -0.8)
	await _wait(0.3)
	await _shot("0_start")
	# 1) 공격 중에 눌러 3연타
	mouse_g = e.pos
	var hp0 := e.hp
	var seen: Array = []
	_lmb_down(); _lmb_up()
	for i in 2:
		await _wait(0.1)
		_lmb_down(); _lmb_up()
		while p_atk_key == ["s1", "s2"][i]:
			await get_tree().process_frame
		seen.append(pb.cur)
	while p_state == "attack":
		await get_tree().process_frame
	_check("공격 중 눌러 3연타 이어짐 %s (피해 %.0f, 기대 41)" % [seen, hp0 - e.hp], absf(hp0 - e.hp - 41.0) < 0.5 and seen == ["1H_Melee_Attack_Slice_Horizontal", "1H_Melee_Attack_Chop"])
	_check("머리 위 미니 체력 막대 줄어듦 (%.1f / 58)" % e.bar_hp.size.x, e.bar_hp.size.x < 58.0 and e.bar_hp.size.x > 45.0 and e.bar.visible)
	await _wait(0.6)
	# 2) 모아 베기
	hp0 = e.hp
	_lmb_down()
	await _wait(0.9)
	_lmb_up()
	await _wait(0.6)
	_check("모아 베기 피해 %.0f (기대 34)" % (hp0 - e.hp), absf(hp0 - e.hp - 34.0) < 0.5)
	# 3) 기력 동그라미
	_check("기력 동그라미 보임 (%.2f, 기력 %.0f)" % [stam_ring.alpha, p_stam], stam_ring.alpha > 0.5)
	_check("머리 위 미니 균형 막대 참 (%.1f)" % e.bar_post.size.x, e.bar_post.size.x > 10.0)
	await _shot("3_stamring")
	# 3-2) 보조 조준: 마우스가 적에서 30도 비켜나 있어도 벰 / 90도면 못 벰
	e.hp = T["e_hp"]
	var to_e := (e.pos - p_pos).normalized()
	mouse_g = p_pos + to_e.rotated(Vector3.UP, deg_to_rad(30.0)) * 3.0
	await _wait(0.6)
	hp0 = e.hp
	_lmb_down(); _lmb_up()
	await _wait(0.6)
	_check("보조 조준 30도 비켜도 맞음 (피해 %.0f, 고리 %s)" % [hp0 - e.hp, assist_ring.visible], hp0 - e.hp > 9.0)
	await _shot("3b_assist")
	await _wait(0.6)
	mouse_g = p_pos + to_e.rotated(Vector3.UP, deg_to_rad(90.0)) * 3.0
	hp0 = e.hp
	_lmb_down(); _lmb_up()
	await _wait(0.6)
	_check("90도 비키면 안 쏠림 (피해 %.0f)" % (hp0 - e.hp), hp0 - e.hp < 0.5)
	await _wait(0.6)
	# 4) 락온: 마우스가 반대쪽이어도 적을 벰
	e.hp = T["e_hp"]; e.post = 0.0
	mouse_g = p_pos + Vector3(0, 0, 6)
	_toggle_lock()
	_check("락온 대상 잡힘", lock == e)
	hp0 = e.hp
	_lmb_down(); _lmb_up()
	await _wait(0.6)
	_check("락온 중엔 마우스 반대쪽이어도 적을 벰 (피해 %.0f)" % (hp0 - e.hp), hp0 - e.hp > 9.0)
	await _shot("4_lock")
	# 5) 몬스터 추가 + 탭으로 대상 바꾸기
	_spawn_more()
	await _wait(0.3)
	var f2: Foe = foes[1]
	f2.pos = p_pos + Vector3(3, 0, 0)
	_spawn_more()
	var f3: Foe = foes[2]
	f3.pos = p_pos + Vector3(-3, 0, 0)
	await _wait(0.1)
	mouse_g = f3.pos + Vector3(0.5, 0, 0.3)
	_next_lock()
	_check("탭 = 마우스 근처 적으로 (대상 %d, 기대 %d)" % [lock.id if lock else -1, f3.id], lock == f3)
	_remove_one()
	mouse_g = f2.pos
	_next_lock()
	_check("몬스터 2마리 · 탭으로 다음 적 (%d마리, 대상 %d)" % [foes.size(), lock.id if lock else -1], foes.size() == 2 and lock == f2)
	await _wait(0.2)
	await _shot("5_two")
	_remove_one()
	_check("몬스터 빼기 (%d마리)" % foes.size(), foes.size() == 1)
	# 6) 일시정지
	_toggle_pause()
	var t0 := now_s
	for i in 10:
		await get_tree().process_frame
	_check("일시정지 중 시간 멈춤 (%.3f → %.3f)" % [t0, now_s], is_equal_approx(t0, now_s))
	await _shot("6_pause")
	_toggle_pause()
	lock = null
	# 7) 붉은 공격 패링 (0.26초 전에 눌러도)
	e.hp = T["e_hp"]; e.post = 0.0; p_hp = 100.0
	p_pos = e.pos + Vector3(0, 0, 1.6)
	_set_e(e, "chase")
	await _wait(0.5)
	_force_pattern(e, "red")
	while e.t < 0.9 - 0.26:
		await get_tree().process_frame
	_rmb_down()
	p_rmb = false
	await _wait(0.2)
	_check("붉은 공격 패링 (체력 %.0f, 균형 %.0f)" % [p_hp, e.post], p_hp == 100.0 and e.post >= 39.0)
	# 8) 평타 막기
	await _wait(1.6)
	p_stam = 100.0
	p_rmb = true
	p_parry_used = true
	pb.face(e.pos - p_pos, true)
	_force_pattern(e, "quick")
	await _wait(1.3)
	p_rmb = false
	_check("방패 막기 체력 %.0f (기대 96.4)" % p_hp, absf(p_hp - 96.4) < 0.6)
	# 8b) 방패 반격 (E)
	await _wait(1.6)
	p_stam = 100.0
	p_hp = 100.0
	p_empower_until = -1.0
	_set_p("free")
	p_stance_cd = 0.0
	pb.face(e.pos - p_pos, true)
	var ehp0 := e.hp
	e.post = 0.0
	_stance()
	_force_pattern(e, "quick")
	await _wait(1.3)
	_check("방패 반격 (체력 %.0f, 피해 %.0f 기대 12, 균형 %.0f)" % [p_hp, ehp0 - e.hp, e.post], p_hp == 100.0 and absf(ehp0 - e.hp - 12.0) < 0.6 and e.post >= 40.0)
	# 8c) 헛치면 0.3초 빈틈
	await _wait(1.5)
	e_passive = true
	_set_p("free")
	p_stance_cd = 0.0
	_stance()
	await _wait(1.1)
	var st_w := p_state
	await _wait(0.35)
	_check("방패 반격 헛침 → 빈틈 (%s → %s)" % [st_w, p_state], st_w == "recover" and p_state == "free")
	e_passive = false
	# 9) 노란 공격 완벽 회피
	await _wait(1.2)
	p_hp = 100.0
	_set_p("free")
	_force_pattern(e, "yellow")
	while e.t < 0.85 - 0.1:
		await get_tree().process_frame
	_dodge()
	await _wait(0.4)
	_check("노란 공격 완벽 회피 (체력 %.0f)" % p_hp, p_hp == 100.0 and now_s <= p_empower_until)
	# 10) 무너뜨리고 처형
	await _wait(1.6)
	p_pos = e.pos + Vector3(0, 0, 1.6)
	e.post = 95.0
	e.post_t = 0.0
	_set_e(e, "chase")
	mouse_g = e.pos
	pb.face(e.pos - p_pos, true)
	_lmb_down(); _lmb_up()
	await _wait(0.5)
	_check("무너짐 (%s)" % e.state, e.state == "broken")
	hp0 = e.hp
	_execute()
	await _wait(1.3)
	_check("처형 피해 %.0f (기대 135)" % (hp0 - e.hp), absf(hp0 - e.hp - 135.0) < 0.5)
	# 11) 마우스 모드
	await _wait(1.0)
	_toggle_mode()
	_set_p("free")
	e.hp = T["e_hp"]; e.post = 0.0; p_hp = 100.0; p_stam = 100.0
	_set_e(e, "chase")
	p_pos = Vector3(0, 0, 5)
	e.pos = Vector3(0, 0, -3)
	var start := p_pos
	_set_move_target(p_pos + Vector3(3, 0, 0))
	await _wait(1.0)
	_check("마우스 모드 이동 (%.2f m 이동, 도착 %s)" % [p_pos.distance_to(start), not move_active], p_pos.distance_to(start + Vector3(3, 0, 0)) < 0.3)
	await _shot("10_mouse_move")
	# E 막기
	p_pos = e.pos + Vector3(0, 0, 1.6)
	p_hp = 100.0
	pb.face(e.pos - p_pos, true)
	mouse_g = e.pos
	await _wait(0.2)
	var kev := InputEventKey.new()
	kev.physical_keycode = KEY_E
	kev.pressed = true
	_unhandled_input(kev)
	p_parry_used = true
	_toggle_shield()
	_force_pattern(e, "quick")
	await _wait(1.3)
	kev = InputEventKey.new()
	kev.physical_keycode = KEY_E
	kev.pressed = false
	_unhandled_input(kev)
	_check("방패 없이 막기 (체력 %.0f, 기대 92.8, 막기 뗌 %s)" % [p_hp, not p_rmb], absf(p_hp - 92.8) < 0.6 and not p_rmb and not has_shield)
	_toggle_shield()
	# 스페이스 구르기 = 마우스 쪽
	await _wait(1.0)
	_set_p("free")
	var from := p_pos
	mouse_g = p_pos + Vector3(-5, 0, 0)
	kev = InputEventKey.new()
	kev.physical_keycode = KEY_SPACE
	kev.pressed = true
	_unhandled_input(kev)
	await _wait(0.5)
	_check("마우스 모드 스페이스 구르기 = 마우스 쪽 (x %.2f → %.2f)" % [from.x, p_pos.x], p_pos.x < from.x - 2.5)
	_toggle_mode()
	_check("키보드 모드로 돌아감 (%s)" % (not mouse_mode), not mouse_mode)
	# 12) 활
	await _wait(0.8)
	_set_p("free")
	e.hp = T["e_hp"]; e.post = 0.0
	_set_e(e, "chase")
	e.pos = Vector3(0, 0, -4)
	p_pos = Vector3(0, 0, 4)
	mouse_g = e.pos
	_set_weapon("bow")
	_check("활 들기 (%s, 검·방패 숨김 %s)" % [weapon, sword and not sword.visible and not shield.visible], weapon == "bow" and bow.visible and not shield.visible)
	await _wait(0.3)
	var sp_hip := _bow_spread(1.0)
	await _shot("13_bow_hip")
	p_rmb = true
	await _wait(0.7)
	var sp_ads := _bow_spread(1.0)
	await _shot("14_bow_ads")
	p_rmb = false
	await _wait(0.4)
	_check("조준점: 그냥 %.1f° → 우클릭 꾹 %.1f° (기대 10 → 1)" % [sp_hip, sp_ads], absf(sp_hip - 10.0) < 0.3 and sp_ads < 1.3 and reticle.visible)
	e.pos = Vector3(0, 0, 2.3)
	var hp_b := e.hp
	_lmb_down()
	await _wait(0.05)
	_lmb_up()
	await _wait(0.6)
	_check("가까이 짧게 쏘기 피해 %.1f (7~11)" % (hp_b - e.hp), hp_b - e.hp >= 6.9 and hp_b - e.hp <= 11.0)
	e.pos = Vector3(0, 0, -4)
	await _wait(0.3)
	hp_b = e.hp
	p_rmb = true
	_lmb_down()
	await _wait(0.45)
	await _shot("11_bow_draw")
	await _wait(0.35)
	_lmb_up()
	await _wait(0.08)
	await _shot("12_bow_shot")
	await _wait(0.6)
	p_rmb = false
	_check("끝까지 당겨 쏘기 피해 %.1f (기대 22)" % (hp_b - e.hp), absf(hp_b - e.hp - 22.0) < 0.6)
	var ar0 := arrows
	hp_b = e.hp
	_dash()
	await _wait(0.7)
	_check("세 발 쏘기 (화살 %d → %d, 피해 %.0f)" % [ar0, arrows, hp_b - e.hp], ar0 - arrows == 3 and hp_b - e.hp >= 14.0)
	await _wait(0.4)
	_set_weapon("sword")
	_check("검으로 돌아감 (%s, 방패 %s)" % [weapon, shield.visible], weapon == "sword" and sword.visible and not bow.visible and shield.visible)
	print("EVENTS ", events)
	Engine.time_scale = 1.0
	get_tree().quit()
