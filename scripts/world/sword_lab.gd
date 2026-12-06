class_name SwordLab
extends Node3D
## (시험, 12-06 팀장님 「검으로 전투 시스템 확인」) 검 전투 시험장
## 본 게임과 따로 돌아간다. 웹 주소 ?swordlab=1 · 실행 인자 --swordlab
## 조작: WASD 이동 · 왼쪽 클릭 공격(3연타, 길게 = 모아 베기) · 오른쪽 막기(맞기 직전 = 패링)
##       쉬프트 구르기 · Q 돌진 베기 · E 반격 자세 · F 처형 · P 적 공격 멈춤 · V 카메라 각도 · R 다시

const CHARS := "res://assets/models/chars/"

## ───────── 숫자 (여기만 고치면 손맛이 바뀜) ─────────
const T := {
	"move": 5.0, "block_move": 0.45, "charge_move": 0.35,
	"hp": 100.0, "stam": 100.0, "stam_regen": 38.0, "stam_regen_block": 12.0, "stam_delay": 0.55,
	"dodge_dist": 4.0, "dodge_dur": 0.4, "dodge_iframe": 0.3, "dodge_stam": 25.0, "perfect_win": 0.22,
	"parry_win": 0.3, "parry_lock": 0.3, "block_cut": 0.7, "block_stam_mul": 1.5,
	"tap": 0.22, "charge_full": 0.8, "combo_win": 0.5,
	"e_hp": 320.0, "e_post": 100.0, "e_post_decay": 10.0, "e_post_delay": 2.5, "e_broken": 3.2,
	"e_speed": 3.0, "e_reach": 2.2,
	"exec_dmg": 90.0, "empower": 1.5,
	"dash_cd": 4.0, "dash_stam": 20.0, "stance_cd": 6.0, "stance_stam": 15.0,
}

## 플레이어 공격: anim 동작 · a_from 시작 · a_hit 동작 속 맞는 순간 · a_end 끝 · hit/dur 실제 시간(초)
const ATK := {
	"s1": {"anim": "1H_Melee_Attack_Slice_Diagonal", "a_from": 0.1, "a_hit": 0.45, "a_end": 0.85, "hit": 0.2, "dur": 0.46,
		"dmg": 10.0, "post": 6.0, "range": 2.3, "arc": 120.0, "kb": 0.35, "stam": 12.0, "stop": 0.055, "shake": 0.0, "cancel": true, "lunge": 0.5, "name": "베기 1"},
	"s2": {"anim": "1H_Melee_Attack_Slice_Horizontal", "a_from": 0.1, "a_hit": 0.36, "a_end": 0.8, "hit": 0.19, "dur": 0.46,
		"dmg": 11.0, "post": 7.0, "range": 2.3, "arc": 130.0, "kb": 0.35, "stam": 12.0, "stop": 0.055, "shake": 0.0, "cancel": true, "lunge": 0.5, "name": "베기 2"},
	"s3": {"anim": "1H_Melee_Attack_Chop", "a_from": 0.15, "a_hit": 0.6, "a_end": 1.0, "hit": 0.36, "dur": 0.74,
		"dmg": 20.0, "post": 14.0, "range": 2.5, "arc": 150.0, "kb": 1.3, "stam": 18.0, "stop": 0.09, "shake": 0.12, "cancel": false, "lunge": 0.8, "name": "내려찍기"},
	"heavy": {"anim": "1H_Melee_Attack_Chop", "a_from": 0.38, "a_hit": 0.6, "a_end": 1.0, "hit": 0.12, "dur": 0.5,
		"dmg": 34.0, "post": 32.0, "range": 2.7, "arc": 160.0, "kb": 2.2, "stam": 0.0, "stop": 0.12, "shake": 0.25, "cancel": false, "lunge": 1.2, "name": "모아 베기"},
	"dash": {"anim": "1H_Melee_Attack_Stab", "a_from": 0.0, "a_hit": 0.25, "a_end": 0.7, "hit": 0.12, "dur": 0.42,
		"dmg": 18.0, "post": 10.0, "range": 1.4, "arc": 360.0, "kb": 0.5, "stam": 0.0, "stop": 0.06, "shake": 0.06, "cancel": false, "lunge": 0.0, "name": "돌진 베기"},
	"counter": {"anim": "Block_Attack", "a_from": 0.0, "a_hit": 0.45, "a_end": 0.9, "hit": 0.18, "dur": 0.5,
		"dmg": 25.0, "post": 25.0, "range": 2.6, "arc": 200.0, "kb": 1.0, "stam": 0.0, "stop": 0.12, "shake": 0.15, "cancel": false, "lunge": 0.3, "name": "반격"},
	"exec": {"anim": "1H_Melee_Attack_Chop", "a_from": 0.2, "a_hit": 0.6, "a_end": 1.0, "hit": 0.55, "dur": 1.1,
		"dmg": 90.0, "post": 0.0, "range": 3.0, "arc": 360.0, "kb": 2.5, "stam": 0.0, "stop": 0.2, "shake": 0.35, "cancel": false, "lunge": 0.0, "name": "처형"},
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
		# 키 맞추기 (리깅 모형은 메시 크기로)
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

var pb: Body                 # 플레이어 몸
var p_pos := Vector3(0, 0, 4)
var p_hp := 100.0
var p_stam := 100.0
var p_stam_t := 0.0          # 마지막으로 기력을 쓴 뒤 지난 시간
var p_state := "free"
var p_t := 0.0
var p_atk: Dictionary = {}
var p_atk_key := ""
var p_hit_done := false
var p_combo := 0
var p_buffer := false
var p_combo_until := 0.0
var p_press_ms := -1         # 왼쪽 누른 시각 (탭/모으기 구분)
var p_lmb := false
var p_rmb := false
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
var now_s := 0.0             # 게임 시간 (느려짐 반영)

var eb: Body                 # 고블린 몸
var e_pos := Vector3(0, 0, -2)
var e_vel := Vector3.ZERO
var e_hp := 320.0
var e_post := 0.0
var e_post_t := 0.0
var e_state := "chase"
var e_t := 0.0
var e_pat: Dictionary = {}
var e_step := 0
var e_cd := 1.0
var e_passive := false
var e_hit_done := false
var tele_outline: MeshInstance3D
var tele_fill: MeshInstance3D
var tele_mat_o: StandardMaterial3D
var tele_mat_f: StandardMaterial3D
var exec_tag: Label3D
var fan_mesh: ArrayMesh
var circle_mesh: ArrayMesh
var charge_ring: MeshInstance3D

var hitstop_until := 0
var slow_until := 0
var trail: MeshInstance3D
var trail_im: ImmediateMesh
var trail_pts: Array = []    # {b, t, age}
var sword: MeshInstance3D
var sword_ax := Vector3.UP
var sword_len := 1.0
var floaters: Array = []
var events: Array = []       # 시험 기록
var test_mode := false

# ───────── 만들기 ─────────
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	test_mode = OS.get_cmdline_user_args().has("--labtest")
	sfx = Sfx.new()
	add_child(sfx)
	_build_world()
	pb = Body.new(self, CHARS + "Knight.glb", 1.8, ["1H_Sword"], ["Idle", "Running_A", "Blocking", "Walking_A", "Walking_Backwards"])
	eb = Body.new(self, CHARS + "Goblin_Warrior.glb", 1.6, [], ["Idle", "Running_A"])
	pb.play("Idle")
	eb.play("Idle")
	pb.face(Vector3(0, 0, -1), true)
	eb.face(Vector3(0, 0, 1), true)
	_find_sword()
	_build_fx()
	_build_hud()
	var amb := AudioStreamPlayer.new()
	var st = load("res://assets/audio/amb/amb_dungeon.ogg")
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
		amb.stream = st
		amb.volume_db = -16.0
		add_child(amb)
		amb.play()
	_reset()
	if test_mode:
		_run_test.call_deferred()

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
	# 바닥: 돌 타일 그림을 코드로 만든다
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
	# 기둥과 횃불 (공간감)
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
	# 가운데 룬 원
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
	m.no_depth_test = false
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m

## 부채꼴 (반지름 1, 각도 deg, +Z 방향 기준)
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

func _find_sword() -> void:
	for mi: MeshInstance3D in pb.meshes:
		if String(mi.name) == "1H_Sword":
			sword = mi
	if sword:
		var ab := sword.get_aabb()
		var s := ab.size
		sword_ax = Vector3.UP
		if s.x > s.y and s.x > s.z:
			sword_ax = Vector3.RIGHT
		elif s.z > s.y:
			sword_ax = Vector3.BACK
		sword_len = s.dot(sword_ax)

func _sword_pts() -> Array:
	if sword == null:
		return [p_pos + Vector3.UP, p_pos + Vector3.UP * 1.5]
	var ab := sword.get_aabb()
	var c := ab.get_center()
	var half := sword_ax * sword_len * 0.5
	# 손잡이 쪽은 원점에 가까운 끝
	var e0 := c - half
	var e1 := c + half
	if e0.length() > e1.length():
		var tmp := e0
		e0 = e1
		e1 = tmp
	var mid := e0.lerp(e1, 0.3)
	return [sword.global_transform * mid, sword.global_transform * e1]

func _build_fx() -> void:
	fan_mesh = _fan(110.0)
	circle_mesh = _fan(360.0, 48)
	tele_mat_o = _flat_mat(Color(1, 0.2, 0.1, 0.18))
	tele_mat_f = _flat_mat(Color(1, 0.2, 0.1, 0.4))
	tele_outline = MeshInstance3D.new()
	tele_outline.material_override = tele_mat_o
	tele_outline.visible = false
	add_child(tele_outline)
	tele_fill = MeshInstance3D.new()
	tele_fill.material_override = tele_mat_f
	tele_fill.visible = false
	add_child(tele_fill)
	charge_ring = MeshInstance3D.new()
	charge_ring.mesh = _ring_mesh(0.9, 1.05, 48)
	charge_ring.material_override = _flat_mat(Color(1.0, 0.85, 0.4, 0.6), true)
	charge_ring.visible = false
	add_child(charge_ring)
	cursor = MeshInstance3D.new()
	cursor.mesh = _ring_mesh(0.22, 0.28, 24)
	cursor.material_override = _flat_mat(Color(1, 1, 1, 0.35))
	add_child(cursor)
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
	exec_tag = Label3D.new()
	exec_tag.text = "F  처형"
	exec_tag.font_size = 56
	exec_tag.pixel_size = 0.006
	exec_tag.outline_size = 14
	exec_tag.modulate = Color(1.0, 0.85, 0.35)
	exec_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	exec_tag.no_depth_test = true
	exec_tag.visible = false
	add_child(exec_tag)

# ───────── 화면 글자·막대 ─────────
func _bar(parent: Control, pos: Vector2, size: Vector2, col: Color) -> Array:
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.55)
	bg.position = pos
	bg.size = size
	parent.add_child(bg)
	var fg := ColorRect.new()
	fg.color = col
	fg.position = pos + Vector2(2, 2)
	fg.size = size - Vector2(4, 4)
	parent.add_child(fg)
	return [bg, fg, size.x - 4]

func _label(parent: Control, pos: Vector2, text: String, size := 15, col := Color(0.92, 0.9, 0.85)) -> Label:
	var l := Label.new()
	l.position = pos
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 5)
	parent.add_child(l)
	return l

func _build_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(root)
	ui["root"] = root
	_label(root, Vector2(24, 18), "체력", 13)
	ui["hp"] = _bar(root, Vector2(64, 20), Vector2(260, 16), Color(0.78, 0.22, 0.2))
	_label(root, Vector2(24, 42), "기력", 13)
	ui["st"] = _bar(root, Vector2(64, 44), Vector2(260, 10), Color(0.9, 0.78, 0.35))
	ui["emp"] = _label(root, Vector2(64, 60), "", 13, Color(1.0, 0.85, 0.4))
	# 적
	var top := Control.new()
	top.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	ui["ename"] = _label(top, Vector2(-210, 14), "고블린 전사  (시험용)", 14)
	ui["ehp"] = _bar(top, Vector2(-210, 36), Vector2(420, 14), Color(0.75, 0.2, 0.18))
	var pbg := ColorRect.new()
	pbg.color = Color(0, 0, 0, 0.5)
	pbg.position = Vector2(-160, 54)
	pbg.size = Vector2(320, 8)
	top.add_child(pbg)
	var pfg := ColorRect.new()
	pfg.color = Color(1.0, 0.72, 0.25)
	pfg.position = Vector2(0, 56)
	pfg.size = Vector2(0, 4)
	top.add_child(pfg)
	ui["epost"] = pfg
	_label(top, Vector2(-160, 64), "균형 — 가득 차면 무너짐", 11, Color(0.8, 0.75, 0.6))
	# 가운데 알림
	var mid := Label.new()
	mid.size = Vector2(600, 50)
	mid.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_theme_font_size_override("font_size", 30)
	mid.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	mid.add_theme_constant_override("outline_size", 8)
	root.add_child(mid)
	ui["mid"] = mid
	ui["mid_t"] = 0.0
	# 아래 왼쪽 조작 안내
	var guide := _label(root, Vector2(24, 0), "", 13, Color(0.85, 0.85, 0.82))
	ui["guide"] = guide
	guide.text = "WASD 이동\n왼쪽 클릭  공격 (3연타 · 길게 누르면 모아 베기)\n오른쪽 누르고 있기  막기  ·  맞기 직전에 누르기  패링\n쉬프트  구르기 (맞기 직전에 피하면 완벽 회피)\nQ 돌진 베기  ·  E 반격 자세  ·  F 처형 (적이 무너졌을 때)\nP 적 공격 멈춤  ·  V 카메라 각도  ·  R 다시 시작  ·  휠 확대"
	# 아래 오른쪽 기술·설정
	var br := _label(root, Vector2(0, 0), "", 14)
	br.size = Vector2(310, 70)
	br.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ui["br"] = br
	# 오른쪽 위 예고 색 안내
	var leg := _label(root, Vector2(0, 0), "", 13)
	leg.size = Vector2(310, 70)
	ui["leg"] = leg
	leg.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	leg.text = "흰 부채꼴  평타 — 막기·패링·구르기\n붉은색  막기 불가 — 패링·구르기\n노란색  구르기만"
	var hurt := ColorRect.new()
	hurt.set_anchors_preset(Control.PRESET_FULL_RECT)
	hurt.color = Color(0.7, 0.05, 0.05, 0.0)
	hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hurt)
	ui["hurt"] = hurt

func _say(text: String, col := Color(1, 1, 1), dur := 0.9) -> void:
	var l: Label = ui["mid"]
	l.text = text
	l.add_theme_color_override("font_color", col)
	ui["mid_t"] = dur
	events.append(text)

func _float(pos: Vector3, text: String, col: Color, big := false) -> void:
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
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_lmb_down()
			else:
				_lmb_up()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				_rmb_down()
			else:
				p_rmb = false
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam_size = clampf(cam_size - 0.8, 6.0, 16.0)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam_size = clampf(cam_size + 0.8, 6.0, 16.0)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		match (ev as InputEventKey).physical_keycode:
			KEY_SHIFT: _dodge()
			KEY_Q: _dash()
			KEY_E: _stance()
			KEY_F: _execute()
			KEY_P:
				e_passive = not e_passive
				_say("적 공격 멈춤" if e_passive else "적 공격 다시 시작", Color(0.8, 0.9, 1.0))
			KEY_V:
				cam_pitch = 50.0 if cam_pitch < 46.0 else 42.0
				_say("카메라 %d°" % int(cam_pitch), Color(0.8, 0.9, 1.0))
			KEY_R: _reset()

func _move_input() -> Vector3:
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

func _aim_dir() -> Vector3:
	var d := mouse_g - p_pos
	d.y = 0
	return d.normalized() if d.length() > 0.05 else pb.fwd()

func _lmb_down() -> void:
	p_lmb = true
	if p_state == "attack":
		p_buffer = true
		return
	if p_state == "free":
		p_press_ms = Time.get_ticks_msec()

func _lmb_up() -> void:
	p_lmb = false
	if p_state == "charge":
		var held := p_t
		if held + T["tap"] >= T["charge_full"]:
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
	var now := Time.get_ticks_msec()
	# 연타로 패링 창을 계속 열지 못하게: 직전 누름이 0.4초 안이고 패링에 못 썼으면 이번 누름은 막기만
	if now - p_last_press_ms >= int(T["parry_lock"] * 1000.0) or p_parry_used:
		p_parry_ms = now
		p_parry_used = false
	p_last_press_ms = now
	if p_state == "attack" and (p_atk.get("cancel", false) or p_hit_done):
		_set_p("free")
	elif p_state == "charge":
		_set_p("free")

# ───────── 플레이어 행동 ─────────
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
	p_hit_done = false
	p_buffer = false
	_set_p("attack")
	if key == "s1" or key == "s2" or key == "s3":
		p_combo = (["s1", "s2", "s3"].find(key) + 1) % 3
	var d := _aim_dir()
	if key == "exec" or key == "counter":
		d = (e_pos - p_pos).normalized()
	pb.face(d, true)
	var spd := (float(a["a_hit"]) - float(a["a_from"])) / float(a["hit"])
	pb.play(String(a["anim"]), 0.05, spd, float(a["a_from"]))
	trail_pts.clear()
	sfx.play("swing_heavy" if key in ["s3", "heavy", "exec"] else "swing", -2.0)

func _dodge() -> void:
	if p_state in ["dodge", "hurt", "dead", "exec"]:
		return
	if p_state == "attack" and not (p_atk.get("cancel", false) or p_hit_done):
		return
	if p_state == "attack" and p_atk_key == "exec":
		return
	if not _spend(T["dodge_stam"]):
		return
	var d := _move_input()
	var back := false
	if d == Vector3.ZERO:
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
	if p_state != "free" and not (p_state == "attack" and (p_atk.get("cancel", false) or p_hit_done)):
		return
	if p_dash_cd > 0.0:
		_say("돌진 베기 재사용 %.1f초" % p_dash_cd, Color(0.8, 0.8, 0.8), 0.5)
		return
	if not _spend(T["dash_stam"]):
		return
	p_dash_cd = T["dash_cd"]
	p_dash_from = p_pos
	p_dash_dir = _aim_dir()
	_start_attack("dash")
	sfx.play("dash", -2.0)

func _stance() -> void:
	if p_state != "free":
		return
	if p_stance_cd > 0.0:
		_say("반격 자세 재사용 %.1f초" % p_stance_cd, Color(0.8, 0.8, 0.8), 0.5)
		return
	if not _spend(T["stance_stam"]):
		return
	p_stance_cd = T["stance_cd"]
	_set_p("stance")
	pb.face((e_pos - p_pos).normalized(), true)
	pb.play("Blocking", 0.08, 1.0)
	pb.tint = Color(1.0, 0.8, 0.3, 0.25)
	sfx.play("empower", -6.0)

func _execute() -> void:
	if e_state != "broken" or p_state in ["dead", "exec"]:
		return
	if p_pos.distance_to(e_pos) > 3.0:
		return
	var d := (p_pos - e_pos)
	d.y = 0
	p_pos = e_pos + d.normalized() * 1.4
	_start_attack("exec")
	p_state = "exec"
	_slow(0.45)
	sfx.play("shout", -4.0)

func _hurt_player(dmg: float, from: Vector3, msg := "") -> void:
	p_hp = maxf(0.0, p_hp - dmg)
	_float(p_pos, "%d" % int(dmg), Color(1.0, 0.4, 0.35))
	(ui["hurt"] as ColorRect).color.a = 0.28
	sfx.play("hurt", -2.0)
	shake = maxf(shake, 0.12)
	pb.flash = 0.6
	var away := (p_pos - from)
	away.y = 0
	p_vel = away.normalized() * 4.0
	if msg != "":
		_say(msg, Color(1.0, 0.45, 0.4), 0.7)
	if p_hp <= 0.0:
		_set_p("dead")
		pb.play("Death_A", 0.1)
		_say("쓰러짐 — 2초 뒤 다시", Color(1, 0.4, 0.4), 2.0)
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
		var rate: float = T["stam_regen_block"] if (p_state == "free" and p_rmb) else T["stam_regen"]
		p_stam = minf(T["stam"], p_stam + rate * dt)
	# 밀려남
	p_pos += p_vel * dt
	p_vel *= exp(-10.0 * dt)
	var mv := _move_input()
	var aim := _aim_dir()
	match p_state:
		"free":
			if p_press_ms >= 0 and p_lmb and Time.get_ticks_msec() - p_press_ms >= int(T["tap"] * 1000.0):
				p_press_ms = -1
				if p_stam > 0.5:
					_set_p("charge")
					_spend(25.0)
					pb.face(aim, true)
					pb.play("1H_Melee_Attack_Chop", 0.0, 0.0, 0.38)
					charge_ring.visible = true
					sfx.play("charge", -4.0)
					return
			if p_rmb:
				pb.face(aim)
				p_pos += mv * T["move"] * T["block_move"] * dt
				if pb.cur != "Blocking" and pb.cur != "Block_Hit":
					pb.play("Blocking", 0.1)
				elif pb.cur == "Block_Hit" and not pb.ap.is_playing():
					pb.play("Blocking", 0.1)
			elif mv != Vector3.ZERO:
				pb.face(mv)
				p_pos += mv * T["move"] * dt
				pb.loop("Running_A", 1.1)
			else:
				pb.loop("Idle")
		"charge":
			pb.face(aim)
			p_pos += mv * T["move"] * T["charge_move"] * dt
			var k := clampf((p_t + T["tap"]) / T["charge_full"], 0.0, 1.0)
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
			# 앞으로 살짝 내딛기
			if p_t < hit_t and float(a["lunge"]) > 0.0:
				p_pos += pb.fwd() * float(a["lunge"]) / hit_t * dt
			if p_atk_key == "dash":
				var k2 := clampf(p_t / 0.22, 0.0, 1.0)
				var target := p_dash_from + p_dash_dir * 5.0 * (1.0 - pow(1.0 - k2, 2.0))
				p_pos = target
				pb.face(p_dash_dir, true)
			# 칼 궤적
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
		"dodge":
			var k3 := clampf(p_t / T["dodge_dur"], 0.0, 1.0)
			var spd: float = T["dodge_dist"] / T["dodge_dur"] * 2.0 * (1.0 - k3)
			p_pos += p_dodge_dir * spd * dt
			if p_t >= T["dodge_dur"]:
				_set_p("free")
		"stance":
			pb.face((e_pos - p_pos).normalized())
			if p_t >= 1.0:
				pb.tint = Color(1, 1, 1, 0)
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
				p_hp = T["hp"]
				p_stam = T["stam"]
				p_pos = Vector3(0, 0, 5)
				_set_p("free")
				pb.play("Idle")
	# 경기장 밖으로 못 나감 · 적과 겹치지 않음
	var flat := Vector2(p_pos.x, p_pos.z)
	if flat.length() > 12.0:
		flat = flat.normalized() * 12.0
		p_pos = Vector3(flat.x, 0, flat.y)
	if e_state != "dead" and not (p_state == "dodge" and _iframe()):
		var dd := p_pos - e_pos
		dd.y = 0
		if dd.length() < 0.95:
			p_pos = e_pos + (dd.normalized() if dd.length() > 0.01 else Vector3.BACK) * 0.95

func _iframe() -> bool:
	return p_state == "dodge" and Time.get_ticks_msec() - p_dodge_ms <= int(T["dodge_iframe"] * 1000.0)

## 플레이어 칼이 닿는 순간
func _player_strike() -> void:
	var a := p_atk
	if e_state == "dead":
		return
	var to_e := e_pos - p_pos
	to_e.y = 0
	var dist := to_e.length()
	var ok := false
	if p_atk_key == "dash":
		# 돌진 길 위에 있으면 맞음
		var seg_end := p_dash_from + p_dash_dir * 5.0
		var cp := Geometry3D.get_closest_point_to_segment(e_pos, p_dash_from, seg_end)
		ok = cp.distance_to(e_pos) <= 1.4
	else:
		var ang := rad_to_deg(pb.fwd().angle_to(to_e.normalized())) if dist > 0.01 else 0.0
		ok = dist <= float(a["range"]) + 0.4 and ang <= float(a["arc"]) * 0.5
	if not ok:
		return
	var dmg: float = a["dmg"]
	var post: float = a["post"]
	var emp := now_s <= p_empower_until
	if emp:
		dmg *= T["empower"]
		post *= 2.0
		p_empower_until = -1.0
	if e_state == "broken":
		dmg *= 1.5
	_damage_enemy(dmg, post, float(a["kb"]), to_e.normalized(), float(a["stop"]), float(a["shake"]), emp or p_atk_key in ["s3", "heavy", "exec"])
	if p_atk_key == "exec":
		_say("처형!", Color(1.0, 0.85, 0.35), 1.2)
		sfx.play("crit")
		e_post = 0.0
		e_t = maxf(e_t, T["e_broken"] - 0.6)

func _damage_enemy(dmg: float, post: float, kb: float, dir: Vector3, stop: float, shk: float, big: bool) -> void:
	e_hp = maxf(0.0, e_hp - dmg)
	eb.flash = 1.0
	e_vel += dir * kb * 6.0
	_float(e_pos, "%d" % int(dmg), Color(1.0, 0.95, 0.8) if not big else Color(1.0, 0.75, 0.3), big)
	_sparks(e_pos + Vector3(0, 1.0, 0) - dir * 0.3, Color(1.0, 0.3, 0.25), 14, 5.0)
	_hitstop(stop)
	shake = maxf(shake, shk)
	sfx.play("hit_heavy" if big else "hit", -1.0)
	events.append("적 피해 %d" % int(dmg))
	if e_state != "broken" and post > 0.0:
		e_post = minf(T["e_post"], e_post + post)
		e_post_t = 0.0
	if e_hp <= 0.0:
		_set_e("dead")
		eb.play("Death_A", 0.1)
		tele_outline.visible = false
		tele_fill.visible = false
		eb.tint = Color(1, 1, 1, 0)
		sfx.play("kill")
		_say("고블린 처치 — 다시 나타남", Color(0.9, 0.9, 0.9), 1.5)
		return
	if e_state != "broken" and e_post >= T["e_post"]:
		_break_enemy()
		return
	# 움찔: 공격 준비 중이 아니면 (붉은·노란 공격은 버팀, 평타 준비는 큰 공격에만 끊김)
	if e_state in ["chase", "idle", "recover"] or (e_state == "windup" and big and _cur_step().get("kind", "") == "normal"):
		_set_e("flinch")
		eb.play("Hit_A", 0.05, 1.8)
		_hide_tele()

func _break_enemy() -> void:
	_set_e("broken")
	e_post = T["e_post"]
	eb.play("Hit_B", 0.1, 0.6)
	eb.tint = Color(1.0, 0.8, 0.3, 0.18)
	_hide_tele()
	_say("무너짐!  F 로 처형", Color(1.0, 0.85, 0.35), 1.4)
	sfx.play("slam")
	_hitstop(0.1)
	shake = maxf(shake, 0.2)

# ───────── 고블린 ─────────
func _set_e(s: String) -> void:
	e_state = s
	e_t = 0.0
	e_hit_done = false

func _cur_step() -> Dictionary:
	if e_pat.is_empty():
		return {}
	var steps: Array = e_pat["steps"]
	return steps[mini(e_step, steps.size() - 1)]

func _hide_tele() -> void:
	tele_outline.visible = false
	tele_fill.visible = false
	if e_state != "broken":
		eb.tint = Color(1, 1, 1, 0)

func _pick_pattern() -> void:
	var tot := 0
	for k in PAT:
		tot += int(PAT[k]["w"])
	var r := randi() % tot
	for k in PAT:
		r -= int(PAT[k]["w"])
		if r < 0:
			e_pat = PAT[k]
			e_pat = e_pat.duplicate()
			e_pat["name"] = k
			break
	e_step = 0
	_begin_step()

func _begin_step() -> void:
	_set_e("windup")
	var st := _cur_step()
	var kind := String(st["kind"])
	var wind: float = st["wind"]
	eb.play("Attack", 0.08, E_AHIT / wind)
	var col := Color(1, 1, 1, 0.16)
	var colf := Color(1, 1, 1, 0.22)
	if kind == "red":
		col = Color(1.0, 0.15, 0.08, 0.18)
		colf = Color(1.0, 0.15, 0.08, 0.42)
		eb.tint = Color(1.0, 0.2, 0.1, 0.22)
		sfx.play("omen", -4.0)
	elif kind == "yellow":
		col = Color(1.0, 0.82, 0.1, 0.16)
		colf = Color(1.0, 0.82, 0.1, 0.32)
		eb.tint = Color(1.0, 0.85, 0.2, 0.2)
		sfx.play("growl", -4.0)
	tele_mat_o.albedo_color = col
	tele_mat_f.albedo_color = colf
	var m := circle_mesh if kind == "yellow" else fan_mesh
	tele_outline.mesh = m
	tele_fill.mesh = m
	tele_outline.visible = true
	tele_fill.visible = true

func _e_reach(kind: String) -> float:
	return 3.0 if kind == "yellow" else 2.5

func _e_update(dt: float) -> void:
	e_t += dt
	e_cd = maxf(0.0, e_cd - dt)
	e_pos += e_vel * dt
	e_vel *= exp(-9.0 * dt)
	e_post_t += dt
	if e_state != "broken" and e_post_t >= T["e_post_delay"]:
		e_post = maxf(0.0, e_post - T["e_post_decay"] * dt)
	var to_p := p_pos - e_pos
	to_p.y = 0
	var dist := to_p.length()
	var dirp := to_p.normalized() if dist > 0.01 else Vector3.BACK
	match e_state:
		"chase", "idle":
			eb.face(dirp)
			if p_state == "dead":
				eb.loop("Idle")
			elif dist > T["e_reach"]:
				e_pos += dirp * T["e_speed"] * dt
				eb.loop("Running_A", 1.2)
			else:
				eb.loop("Idle")
				if e_cd <= 0.0 and not e_passive:
					_pick_pattern()
		"windup":
			var st := _cur_step()
			var wind: float = st["wind"]
			var hold: float = st.get("hold", 0.0)
			var kind := String(st["kind"])
			# 맞기 0.25초 전까지만 플레이어를 따라 돈다
			if e_t < wind + hold - 0.25:
				eb.face(dirp)
				if dist > 1.6:
					e_pos += dirp * 1.2 * dt
			# 속임수: 예고가 다 찬 뒤 한 박자 멈춤
			if hold > 0.0 and e_t >= wind * 0.85 and e_t < wind * 0.85 + hold:
				eb.ap.speed_scale = 0.0
			elif hold > 0.0 and e_t >= wind * 0.85 + hold:
				eb.ap.speed_scale = E_AHIT / wind
			# 예고 그리기
			var k := clampf(e_t / wind, 0.0, 1.0)
			var r := _e_reach(kind)
			tele_outline.position = e_pos + Vector3(0, 0.02, 0)
			tele_fill.position = e_pos + Vector3(0, 0.025, 0)
			tele_outline.rotation.y = eb.yaw
			tele_fill.rotation.y = eb.yaw
			tele_outline.scale = Vector3(r, 1, r)
			tele_fill.scale = Vector3(r * k, 1, r * k)
			if kind == "red" and k >= 1.0:
				eb.tint.a = 0.22 + 0.15 * sin(e_t * 30.0)
			if e_t >= wind + hold:
				_enemy_strike()
				_set_e("strike")
				eb.ap.speed_scale = (E_AEND - E_AHIT) / 0.35
				_hide_tele()
		"strike":
			if e_t >= 0.35:
				e_step += 1
				var steps: Array = e_pat["steps"]
				if e_step < steps.size() and e_state == "strike":
					_begin_step()
				else:
					_set_e("recover")
					eb.play("Idle", 0.2)
		"recover":
			if e_t >= float(e_pat.get("rec", 1.0)):
				e_cd = randf_range(0.2, 0.6)
				_set_e("chase")
		"flinch":
			if e_t >= 0.3:
				e_cd = maxf(e_cd, 0.35)
				_set_e("chase")
		"stagger":
			if e_t >= float(e_pat.get("stag", 1.0)):
				eb.tint = Color(1, 1, 1, 0)
				e_cd = 0.4
				_set_e("chase")
		"broken":
			if e_t >= 0.4:
				eb.ap.speed_scale = 0.0
			eb.root.rotation.x = lerpf(eb.root.rotation.x, 0.25, dt * 6.0)
			if e_t >= T["e_broken"]:
				e_post = 0.0
				eb.tint = Color(1, 1, 1, 0)
				eb.root.rotation.x = 0.0
				e_cd = 0.6
				_set_e("chase")
				eb.play("Idle", 0.2)
		"dead":
			if e_t >= 2.5:
				e_hp = T["e_hp"]
				e_post = 0.0
				var away := -p_pos.normalized() if p_pos.length() > 0.5 else Vector3(0, 0, -1)
				e_pos = away * 4.0
				eb.root.rotation.x = 0.0
				e_cd = 1.0
				_set_e("chase")
				eb.play("Idle", 0.1)
	if e_state != "broken":
		eb.root.rotation.x = lerpf(eb.root.rotation.x, 0.0, dt * 8.0)
	var flat := Vector2(e_pos.x, e_pos.z)
	if flat.length() > 12.0:
		flat = flat.normalized() * 12.0
		e_pos = Vector3(flat.x, 0, flat.y)
	exec_tag.visible = e_state == "broken" and p_pos.distance_to(e_pos) <= 3.0
	exec_tag.position = e_pos + Vector3(0, 2.3, 0)

## 고블린 공격이 닿는 순간 — 구르기 → 반격 자세 → 패링 → 막기 → 맞음 순서로 판정
func _enemy_strike() -> void:
	var st := _cur_step()
	var kind := String(st["kind"])
	var dmg: float = st["dmg"]
	var to_p := p_pos - e_pos
	to_p.y = 0
	var inside := _in_attack(kind, p_pos)
	var now := Time.get_ticks_msec()
	# 구르기를 시작한 자리가 범위 안이었고 맞기 직전에 굴렀으면 = 완벽 회피 (굴러서 범위 밖으로 나가도 인정)
	var perfect := p_state == "dodge" and now - p_dodge_ms <= int(T["perfect_win"] * 1000.0) + 80 and _in_attack(kind, p_dodge_from)
	sfx.play("swing_heavy" if kind != "normal" else "swing", -3.0, 0.85)
	if (not inside and not perfect) or p_state == "dead":
		events.append("빗나감")
		return
	# 1) 구르기 무적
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
	# 2) 반격 자세 (노란 공격은 못 받음)
	if p_state == "stance" and kind != "yellow":
		pb.tint = Color(1, 1, 1, 0)
		_say("반격!", Color(1.0, 0.85, 0.35))
		_sparks(p_pos + Vector3(0, 1.2, 0) - to_p.normalized() * 0.4, Color(1.0, 0.8, 0.3), 24, 7.0)
		_stagger_enemy(1.0)
		_start_attack("counter")
		return
	# 3) 패링 (노란 공격은 패링 불가)
	var parry_ok := not p_parry_used and now - p_parry_ms <= int(T["parry_win"] * 1000.0) and p_state in ["free", "attack", "charge", "blockhit"]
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
		e_post = minf(T["e_post"], e_post + post)
		e_post_t = 0.0
		if e_post >= T["e_post"]:
			_break_enemy()
		else:
			_stagger_enemy(1.3 if kind == "red" else 1.0)
		return
	# 4) 막기 (평타만)
	var facing_ok := rad_to_deg(pb.fwd().angle_to(-to_p.normalized())) <= 75.0
	if p_state == "free" and p_rmb and facing_ok:
		if kind == "normal":
			var cost: float = dmg * T["block_stam_mul"]
			p_stam -= cost
			p_stam_t = 0.0
			var got: float = dmg * (1.0 - T["block_cut"])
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
			_hurt_player(dmg, e_pos, "막기 불가 공격!" if kind == "red" else "노란색은 피해야 해요!")
			return
	# 5) 맞음
	_hurt_player(dmg, e_pos, "노란색은 피해야 해요!" if (kind == "yellow" and p_rmb) else "")

func _in_attack(kind: String, pos: Vector3) -> bool:
	var to := pos - e_pos
	to.y = 0
	var dist := to.length()
	if kind == "yellow":
		return dist <= _e_reach(kind) + 0.3
	var ang := rad_to_deg(eb.fwd().angle_to(to.normalized())) if dist > 0.01 else 0.0
	return dist <= _e_reach(kind) + 0.35 and ang <= 62.0

func _stagger_enemy(sec: float) -> void:
	_hide_tele()
	e_pat = e_pat.duplicate()
	e_pat["stag"] = sec
	_set_e("stagger")
	eb.play("Hit_A", 0.03, 1.0)
	eb.tint = Color(1.0, 0.9, 0.5, 0.15)

# ───────── 매 프레임 ─────────
func _process(delta: float) -> void:
	var real_ms := Time.get_ticks_msec()
	var ts := 1.0
	if real_ms < hitstop_until:
		ts = 0.03
	elif real_ms < slow_until:
		ts = 0.3
	Engine.time_scale = ts
	var dt := delta
	now_s += dt
	# 마우스 → 바닥
	var mp := get_viewport().get_mouse_position()
	var o := cam.project_ray_origin(mp)
	var n := cam.project_ray_normal(mp)
	if absf(n.y) > 0.001:
		mouse_g = o + n * (-o.y / n.y)
	cursor.position = mouse_g + Vector3(0, 0.02, 0)
	_p_update(dt)
	_e_update(dt)
	pb.root.position = p_pos
	eb.root.position = e_pos
	pb.tick(dt, 30.0 if p_state in ["free", "charge"] else 14.0)
	eb.tick(dt, 7.0)
	_update_trail(dt)
	_update_cam(delta / maxf(0.01, ts))
	_update_hud(delta / maxf(0.01, ts))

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
		var c := Color(0.75, 0.85, 1.0, 0.0)
		trail_im.surface_set_color(c)
		trail_im.surface_add_vertex(p["b"])
		trail_im.surface_set_color(Color(0.85, 0.92, 1.0, a * 0.85))
		trail_im.surface_add_vertex(p["t"])
	trail_im.surface_end()

func _update_cam(rdt: float) -> void:
	cam_target = cam_target.lerp(p_pos.lerp(e_pos, 0.18), clampf(rdt * 6.0, 0.0, 1.0))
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
	(ui["guide"] as Label).position = Vector2(24, vs.y - 136)
	(ui["br"] as Label).position = Vector2(vs.x - 334, vs.y - 84)
	(ui["leg"] as Label).position = Vector2(vs.x - 334, 16)
	(ui["mid"] as Label).position = Vector2(vs.x * 0.5 - 300, 92)
	_set_bar(ui["hp"], p_hp / T["hp"])
	_set_bar(ui["st"], p_stam / T["stam"])
	(ui["st"][1] as ColorRect).color = Color(0.9, 0.78, 0.35) if p_stam > 20.0 else Color(0.9, 0.4, 0.3)
	_set_bar(ui["ehp"], e_hp / T["e_hp"])
	var pf: ColorRect = ui["epost"]
	var w := 316.0 * clampf(e_post / T["e_post"], 0.0, 1.0)
	pf.size.x = w
	pf.position.x = -w * 0.5
	pf.color = Color(1.0, 0.45, 0.2) if e_state == "broken" else Color(1.0, 0.72, 0.25)
	(ui["emp"] as Label).text = "다음 공격 강화!" if now_s <= p_empower_until else ""
	var br: Label = ui["br"]
	br.text = "Q 돌진 베기  %s\nE 반격 자세  %s\n적 공격  %s   ·   카메라 %d°" % [
		"준비" if p_dash_cd <= 0.0 else "%.1f초" % p_dash_cd,
		"준비" if p_stance_cd <= 0.0 else "%.1f초" % p_stance_cd,
		"멈춤" if e_passive else "켜짐", int(cam_pitch)]
	var mt: float = ui["mid_t"]
	mt = maxf(0.0, mt - rdt)
	ui["mid_t"] = mt
	(ui["mid"] as Label).modulate.a = clampf(mt * 3.0, 0.0, 1.0)
	var hurt: ColorRect = ui["hurt"]
	hurt.color.a = maxf(0.0, hurt.color.a - rdt * 0.9)
	for f in floaters.duplicate():
		f["t"] = float(f["t"]) + rdt
		var l: Label3D = f["n"]
		l.position.y += rdt * 1.4
		l.modulate.a = clampf(1.0 - (float(f["t"]) - 0.4) / 0.4, 0.0, 1.0)
		if float(f["t"]) > 0.8:
			l.queue_free()
			floaters.erase(f)

func _reset() -> void:
	p_pos = Vector3(0, 0, 4)
	p_hp = T["hp"]
	p_stam = T["stam"]
	p_vel = Vector3.ZERO
	p_dash_cd = 0.0
	p_stance_cd = 0.0
	_set_p("free")
	pb.tint = Color(1, 1, 1, 0)
	pb.play("Idle")
	e_pos = Vector3(0, 0, -1)
	e_vel = Vector3.ZERO
	e_hp = T["e_hp"]
	e_post = 0.0
	e_cd = 1.2
	eb.root.rotation.x = 0.0
	eb.tint = Color(1, 1, 1, 0)
	_set_e("chase")
	_hide_tele()
	eb.play("Idle")
	cam_target = p_pos
	_say("검 전투 시험장", Color(0.95, 0.9, 0.8), 1.6)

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

func _force_pattern(k: String) -> void:
	e_pat = PAT[k].duplicate()
	e_pat["name"] = k
	e_step = 0
	_begin_step()

func _check(label: String, cond: bool) -> void:
	print("TEST %s %s" % ["OK " if cond else "BAD", label])

func _run_test() -> void:
	await _wait(0.5)
	e_passive = true
	p_pos = Vector3(0, 0, 1.0)
	e_pos = Vector3(0, 0, -0.8)
	await _wait(0.3)
	await _shot("0_start")
	# 1) 3연타
	mouse_g = e_pos
	var hp0 := e_hp
	var seen: Array = []
	_lmb_down()
	_lmb_up()
	for i in 2:
		await _wait(0.1)
		_lmb_down()
		_lmb_up()
		while p_atk_key == ["s1", "s2"][i]:
			await get_tree().process_frame
		seen.append(pb.cur)
		if i == 0:
			await _shot("1_combo")
	while p_state == "attack":
		await get_tree().process_frame
	_check("공격 중 눌러 3연타 이어짐 %s (피해 %.0f, 기대 41)" % [seen, hp0 - e_hp], absf(hp0 - e_hp - 41.0) < 0.5 and seen == ["1H_Melee_Attack_Slice_Horizontal", "1H_Melee_Attack_Chop"])
	# 1-2) 공격이 끝난 뒤 0.3초 안에 눌러도 이어짐
	await _wait(0.6)
	_lmb_down(); _lmb_up()
	while p_state == "attack":
		await get_tree().process_frame
	await _wait(0.3)
	_lmb_down(); _lmb_up()
	await _wait(0.05)
	_check("끝난 뒤 0.3초 안에 눌러도 2타 (%s)" % pb.cur, pb.cur == "1H_Melee_Attack_Slice_Horizontal")
	while p_state == "attack":
		await get_tree().process_frame
	await _wait(0.6)
	# 2) 모아 베기
	await _wait(0.5)
	hp0 = e_hp
	_lmb_down()
	await _wait(0.9)
	await _shot("2_charge")
	_lmb_up()
	await _wait(0.6)
	_check("모아 베기 피해 %.0f (기대 34)" % (hp0 - e_hp), absf(hp0 - e_hp - 34.0) < 0.5)
	# 3) 평타 막기
	e_hp = T["e_hp"]; e_post = 0.0; p_stam = 100.0; p_hp = 100.0
	_set_e("chase")
	await _wait(0.6)
	p_rmb = true
	p_parry_used = true
	pb.face(e_pos - p_pos, true)
	_force_pattern("quick")
	await _wait(0.3)
	await _shot("3_tele_normal")
	await _wait(1.0)
	p_rmb = false
	_check("평타 막기 체력 %.0f (기대 92.8)" % p_hp, absf(p_hp - 92.8) < 0.6)
	# 4) 붉은 공격 패링
	await _wait(1.2)
	p_hp = 100.0; e_post = 0.0
	_set_p("free")
	pb.face(e_pos - p_pos, true)
	_force_pattern("red")
	await _wait(0.5)
	await _shot("4_tele_red")
	while e_t < 0.9 - 0.26:
		await get_tree().process_frame
	_rmb_down()
	p_rmb = false
	await _wait(0.2)
	await _shot("5_parry")
	_check("붉은 공격 패링 (체력 %.0f, 균형 %.0f)" % [p_hp, e_post], p_hp == 100.0 and e_post >= 39.0)
	# 5) 붉은 공격 막기 → 맞음
	await _wait(1.6)
	p_last_press_ms = -100000
	p_rmb = true
	p_parry_used = true
	_force_pattern("red")
	await _wait(1.1)
	p_rmb = false
	_check("붉은 공격 막기 실패 (체력 %.0f, 기대 74)" % p_hp, absf(p_hp - 74.0) < 0.5)
	# 6) 노란 공격 완벽 회피
	await _wait(1.6)
	p_hp = 100.0
	_set_p("free")
	_force_pattern("yellow")
	await _wait(0.4)
	await _shot("6_tele_yellow")
	while e_t < 0.85 - 0.1:
		await get_tree().process_frame
	_dodge()
	await _wait(0.4)
	_check("노란 공격 완벽 회피 (체력 %.0f, 강화 %s)" % [p_hp, now_s <= p_empower_until], p_hp == 100.0 and now_s <= p_empower_until)
	# 7) 무너뜨리고 처형
	await _wait(1.2)
	p_pos = e_pos + Vector3(0, 0, 1.6)
	e_post = 95.0
	e_post_t = 0.0
	_set_e("chase")
	mouse_g = e_pos
	pb.face(e_pos - p_pos, true)
	_lmb_down(); _lmb_up()
	await _wait(0.5)
	await _shot("7_broken")
	_check("무너짐 상태 (%s)" % e_state, e_state == "broken")
	hp0 = e_hp
	_execute()
	await _wait(0.45)
	await _shot("8_exec")
	await _wait(0.8)
	_check("처형 피해 %.0f (기대 135)" % (hp0 - e_hp), absf(hp0 - e_hp - 135.0) < 0.5)
	# 8) 반격 자세
	await _wait(3.0)
	e_hp = T["e_hp"]; p_hp = 100.0; p_stam = 100.0
	_set_e("chase"); e_post = 0.0
	p_pos = e_pos + Vector3(0, 0, 1.6)
	_set_p("free")
	_force_pattern("red")
	await _wait(0.3)
	_stance()
	await _wait(0.9)
	_check("반격 자세 (체력 %.0f, 적 체력 %.0f)" % [p_hp, e_hp], p_hp == 100.0 and e_hp < T["e_hp"])
	# 9) 돌진 베기
	await _wait(1.5)
	_set_e("chase"); e_passive = true
	p_pos = e_pos + Vector3(0, 0, 4.0)
	mouse_g = e_pos
	hp0 = e_hp
	_dash()
	await _wait(0.15)
	await _shot("9_dash")
	await _wait(0.5)
	_check("돌진 베기 피해 %.0f (기대 18)" % (hp0 - e_hp), absf(hp0 - e_hp - 18.0) < 0.5)
	print("EVENTS ", events)
	Engine.time_scale = 1.0
	get_tree().quit()
