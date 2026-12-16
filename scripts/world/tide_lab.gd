class_name TideLab
extends SwordLab
## (12-16 팀장님 「새 게임 — 쿼터뷰 엘든링 + 몽환의 모래시계 + 덕코프, 와일드 리프트 풍」) 새 게임 시험판 — 이슈 #40
## 「군도와 시간의 탑」의 첫 섬 「이끼숲 섬」 한 칸. 본 게임·검 전투 시험장과 따로 돌아간다.
## 웹 주소 ?tidelab=1 · 실행 인자 --tidelab  (점검: --tidelab --labtest) — 게임 본판은 tide_game.gd (?tide=1)
## 그림: 2단 명암 + 굵은 실루엣 + 손으로 칠한 듯한 땅·풀·나무·바다
## 전투: SwordLab 의 엘든링식 규칙(elden) — 기술은 집중력 · 회복 병(R) · 바닥 범위 표시 없음 · 피해 숫자 끔(N) · 등 뒤 치명타 · 휘두르면 끝까지
## 추가 조작: X 등불에서 쉬기(회복 병·집중력 가득, 적 다시 나타남) · 백스페이스 처음부터

const SH := "res://scripts/world/tide/"
const SHRINE := Vector3(4.6, 0, 6.4)
const FOE_HOME := Vector3(-1.6, 0, -4.6)
const GATE := Vector3(-2.3, 0, -13.0)
## 해가 있는 쪽 (화면 왼쪽 위 뒤) — 그림자는 화면 오른쪽으로 떨어진다
const SUN_FROM := Vector3(-0.66, 0.7, -0.27)
## 잎 색 묶음: [위, 가운데, 아래]
const PALS := [
	[Color(0.62, 0.82, 0.33), Color(0.32, 0.62, 0.3), Color(0.12, 0.38, 0.31)],
	[Color(0.46, 0.78, 0.48), Color(0.19, 0.56, 0.42), Color(0.07, 0.33, 0.36)],
	[Color(1.0, 0.86, 0.36), Color(0.93, 0.6, 0.22), Color(0.62, 0.3, 0.2)],
	[Color(1.0, 0.84, 0.88), Color(0.96, 0.56, 0.7), Color(0.6, 0.28, 0.5)],
	[Color(0.45, 0.7, 0.32), Color(0.23, 0.5, 0.29), Color(0.1, 0.32, 0.28)],
]

var sh := {}
var mats := {}
var grass_mats: Array = []
var obstacles: Array = []      # {"p": Vector3, "r": float} — 플레이어·적이 못 지나가는 둥근 자리
var shrine_tag: Label3D
var shrine_orb: MeshInstance3D
var gate_veil: MeshInstance3D
var shrine_prompt := true
var moss_k := 1.0             # 이끼 양 배수 (탑 안은 거의 없음)
var rng := RandomNumberGenerator.new()
var unit_sphere: SphereMesh
var rock_meshes: Array = []
var white_tex: ImageTexture
var foliage_mats: Array = []
var env: Environment
var sun: DirectionalLight3D
var zone: Node3D            # 지금 있는 곳의 물건이 다 여기 달림 (곳을 옮기면 통째로 바꿈)

static func tide_wanted() -> bool:
	if OS.get_cmdline_user_args().has("--tidelab"):
		return true
	if OS.has_feature("web"):
		var q = JavaScriptBridge.eval("window.location.search", true)
		return typeof(q) == TYPE_STRING and String(q).contains("tidelab")
	return false

func _init() -> void:
	elden = true
	show_numbers = false
	amb_path = "res://assets/audio/amb/amb_home.ogg"
	cam_pitch = 48.0
	cam_size = 8.0
	foe_height = 2.0

func _title() -> String:
	return "이끼숲 섬 — 새 게임 시험판"

func _respawn_pos() -> Vector3:
	return SHRINE + Vector3(-1.7, 0, -0.5)

func _guide_text() -> String:
	if mouse_mode:
		return "마우스 모드 (F1 바꾸기)\n오른쪽 클릭  이동  ·  S  멈추기  ·  왼쪽 클릭  공격 (3연타 · 길게 = 모아 베기)\nE 누르고 있기  막기  ·  맞기 직전  패링  ·  스페이스  구르기\nQ 돌진 베기 · W 방패 반격 (집중력)  ·  F 처형  ·  R 회복 병  ·  X 등불에서 쉬기\n1 검·방패  ·  2 활  ·  휠 클릭 락온  ·  N 피해 숫자  ·  ESC 일시정지"
	return "키보드 모드 (F1 바꾸기)\nWASD 이동  ·  왼쪽 클릭  공격 (3연타 · 길게 = 모아 베기) — 휘두르면 끝까지\n오른쪽 누르고 있기  막기  ·  맞기 직전에 누르기  패링  ·  쉬프트  구르기\nQ 돌진 베기 · E 방패 반격 (집중력을 씀 — 베거나 패링하면 참)  ·  F 처형  ·  등 뒤에서 치면 치명타\nR 회복 병  ·  X 등불에서 쉬기 (병·집중력 가득, 적 다시 나타남)\n1 검·방패  ·  2 활  ·  휠 클릭 락온  ·  N 피해 숫자  ·  ESC 일시정지  ·  백스페이스 처음부터"

# ───────── 재료 ─────────
func _shader(n: String) -> Shader:
	if not sh.has(n):
		sh[n] = load(SH + n + ".gdshader")
	return sh[n]

func _smat(n: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader(n)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m

func _v3(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)

func _foliage(pal: int, sway := 1.0) -> ShaderMaterial:
	var key := "fol%d_%d" % [pal, int(sway * 10.0)]
	if not mats.has(key):
		var p: Array = PALS[pal]
		mats[key] = _smat("foliage", {"c_top": p[0], "c_mid": p[1], "c_bot": p[2], "sun_dir": SUN_FROM.normalized(), "sway": sway})
	return mats[key]

func _stone(moss := 0.55) -> ShaderMaterial:
	moss *= moss_k
	var key := "stone%d" % int(moss * 100.0)
	if not mats.has(key):
		mats[key] = _smat("rock", {"col_a": Color(0.62, 0.62, 0.64), "col_b": Color(0.45, 0.44, 0.48), "moss": Color(0.44, 0.7, 0.27), "moss_amt": moss})
	return mats[key]

func _wood() -> ShaderMaterial:
	if not mats.has("wood"):
		mats["wood"] = _smat("rock", {"col_a": Color(0.54, 0.37, 0.25), "col_b": Color(0.35, 0.23, 0.19), "moss": Color(0.4, 0.62, 0.26), "moss_amt": 0.18})
	return mats["wood"]

func _glow_mat(c: Color, energy := 2.2) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(c.r * energy, c.g * energy, c.b * energy)
	return m

func _mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, scl := Vector3.ONE, rot := Vector3.ZERO, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = scl
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

## 섬 가장자리 반지름 (tide/noise.gdshaderinc 의 t_shore_r 와 같은 식)
func _shore_r(a: float) -> float:
	return 15.5 + 1.1 * sin(3.0 * a + 1.0) + 0.6 * sin(7.0 * a + 2.0)

func _path_x(z: float) -> float:
	return 2.2 * sin(z * 0.22 + 0.6) + 0.8 * sin(z * 0.55)

## 풀이 자라도 되는 곳인지 (흙길·공터·장애물 위는 아님)
func _is_grass(x: float, z: float, margin := 0.0) -> bool:
	if absf(x - _path_x(z)) < 1.35 + margin:
		return false
	if Vector2(x, z + 0.5).length() < 4.4 + margin:
		return false
	if Vector2(x, z).length() > _shore_r(atan2(z, x)) - 1.5:
		return false
	for o in obstacles:
		var op: Vector3 = o["p"]
		if Vector2(x - op.x, z - op.z).length() < float(o["r"]) + 0.1:
			return false
	return true

# ───────── 섬 만들기 ─────────
func _build_world() -> void:
	unit_sphere = SphereMesh.new()
	unit_sphere.radius = 1.0
	unit_sphere.height = 2.0
	unit_sphere.radial_segments = 16
	unit_sphere.rings = 8
	var wi := Image.create(2, 2, false, Image.FORMAT_RGB8)
	wi.fill(Color.WHITE)
	white_tex = ImageTexture.create_from_image(wi)
	for i in 3:
		rock_meshes.append(_rock_mesh(11 + i * 7))
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = cam_size
	cam.near = 0.1
	cam.far = 200.0
	add_child(cam)
	var we := WorldEnvironment.new()
	env = Environment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.basis = Basis.looking_at(-SUN_FROM.normalized(), Vector3.UP)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 70.0
	add_child(sun)
	zone = Node3D.new()
	add_child(zone)
	_build_isle()

## 섬의 빛: 밝은 늦은 오후
func _env_isle() -> void:
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.07, 0.33, 0.6)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.66, 0.92)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.3
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.1
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.04
	sun.light_color = Color(1.0, 0.94, 0.8)
	sun.light_energy = 1.2
	sun.shadow_opacity = 0.92

func _build_isle() -> void:
	rng.seed = 20261216
	_env_isle()
	_build_ground()
	_build_props()
	_build_trees()
	_build_grass()
	_build_air()

func _build_ground() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 96
	var fr := [0.2, 0.4, 0.6, 0.8, 0.93, 1.0]
	var out := [[0.9, -0.12], [1.8, -0.42], [3.0, -0.85], [5.0, -1.5], [9.0, -2.4]]
	var rings: Array = []     # 한 고리 = 꼭짓점 배열
	for k in fr.size() + out.size():
		var ring: Array = []
		for j in seg:
			var a := TAU * float(j) / float(seg)
			var r0 := _shore_r(a)
			var r := r0 * float(fr[k]) if k < fr.size() else r0 + float(out[k - fr.size()][0])
			var y := 0.0 if k < fr.size() else float(out[k - fr.size()][1])
			ring.append(Vector3(cos(a) * r, y, sin(a) * r))
		rings.append(ring)
	st.set_normal(Vector3.UP)
	for j in seg:
		var j2 := (j + 1) % seg
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(rings[0][j])
		st.add_vertex(rings[0][j2])
		for k in rings.size() - 1:
			var a0: Vector3 = rings[k][j]
			var a1: Vector3 = rings[k][j2]
			var b0: Vector3 = rings[k + 1][j]
			var b1: Vector3 = rings[k + 1][j2]
			st.add_vertex(a0); st.add_vertex(b0); st.add_vertex(b1)
			st.add_vertex(a0); st.add_vertex(b1); st.add_vertex(a1)
	var g := MeshInstance3D.new()
	g.mesh = st.commit()
	g.material_override = _smat("ground")
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	zone.add_child(g)
	var pm := PlaneMesh.new()
	pm.size = Vector2(260, 260)
	var w := MeshInstance3D.new()
	w.mesh = pm
	w.material_override = _smat("water")
	w.position.y = -0.3
	w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	zone.add_child(w)

func _rock_mesh(seed_i: int) -> ArrayMesh:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 9
	sm.rings = 5
	var arr := sm.get_mesh_arrays()
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var noise := FastNoiseLite.new()
	noise.seed = seed_i
	noise.frequency = 0.9
	for i in vs.size():
		var n := vs[i].normalized()
		var v := n * (1.0 + noise.get_noise_3dv(n * 1.7) * 0.45)
		v.y = maxf(v.y, -0.3)
		vs[i] = v
	arr[Mesh.ARRAY_VERTEX] = vs
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var st := SurfaceTool.new()
	st.create_from(am, 0)
	st.deindex()
	st.generate_normals()
	return st.commit()

func _rock(at: Vector3, s: float, moss := 0.55, block := false) -> void:
	var sc := Vector3(s * rng.randf_range(0.85, 1.3), s * rng.randf_range(0.6, 0.95), s * rng.randf_range(0.85, 1.2))
	_mesh(zone, rock_meshes[rng.randi() % rock_meshes.size()], _stone(moss), at + Vector3(0, 0.26 * sc.y, 0), sc, Vector3(0, rng.randf() * TAU, 0))
	if block:
		obstacles.append({"p": at, "r": s * 0.95})

## 부서진 돌기둥: 둥근 토막을 조금씩 어긋나게 쌓는다
func _stone_stack(at: Vector3, n: int, w: float, block := true) -> float:
	var y := 0.0
	for i in n:
		var h := w * rng.randf_range(0.8, 1.1)
		var cm := CylinderMesh.new()
		var r := w * 0.5 * rng.randf_range(0.94, 1.06)
		cm.top_radius = r * (0.82 if i == n - 1 else 1.0)
		cm.bottom_radius = r * (1.12 if i == 0 else 1.0)
		cm.height = h
		cm.radial_segments = 10
		cm.rings = 1
		_mesh(zone, cm, _stone(0.8 if i == n - 1 else 0.3), at + Vector3(rng.randf_range(-0.05, 0.05), y + h * 0.5, rng.randf_range(-0.05, 0.05)), Vector3.ONE, Vector3(rng.randf_range(-0.03, 0.03), rng.randf() * TAU, rng.randf_range(-0.03, 0.03)))
		y += h
	if block:
		obstacles.append({"p": at, "r": w * 0.6})
	return y

func _radial_tex(power := 2.0) -> ImageTexture:
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var r := Vector2(float(x) - 63.5, float(y) - 63.5).length() / 63.5
			img.set_pixel(x, y, Color(1, 1, 1, pow(clampf(1.0 - r, 0.0, 1.0), power)))
	return ImageTexture.create_from_image(img)

func _light_pool(at: Vector3, size: float, c: Color) -> MeshInstance3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = _radial_tex(1.6)
	m.albedo_color = c
	var pm := PlaneMesh.new()
	pm.size = Vector2(size, size)
	return _mesh(zone, pm, m, at + Vector3(0, 0.03, 0), Vector3.ONE, Vector3.ZERO, false)

func _build_props() -> void:
	# ── 등불 쉼터 (엘든링의 화톳불 자리 · 탑 안에서는 「빛 웅덩이」가 됨)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.62
	cyl.bottom_radius = 0.74
	cyl.height = 0.24
	cyl.radial_segments = 10
	_mesh(zone, cyl, _stone(0.35), SHRINE + Vector3(0, 0.12, 0))
	var post := BoxMesh.new()
	post.size = Vector3(0.16, 1.7, 0.16)
	_mesh(zone, post, _wood(), SHRINE + Vector3(0, 1.05, 0), Vector3.ONE, Vector3(0, 0.5, 0))
	var arm := BoxMesh.new()
	arm.size = Vector3(0.62, 0.1, 0.1)
	_mesh(zone, arm, _wood(), SHRINE + Vector3(0.2, 1.84, -0.1), Vector3.ONE, Vector3(0, 0.5, 0))
	var cage := BoxMesh.new()
	cage.size = Vector3(0.36, 0.07, 0.36)
	var lp := SHRINE + Vector3(0.42, 1.42, -0.22)
	_mesh(zone, cage, _wood(), lp + Vector3(0, 0.22, 0))
	_mesh(zone, cage, _wood(), lp + Vector3(0, -0.22, 0))
	shrine_orb = _mesh(zone, unit_sphere, _glow_mat(Color(1.0, 0.72, 0.32), 2.6), lp, Vector3.ONE * 0.17, Vector3.ZERO, false)
	var ol := OmniLight3D.new()
	ol.light_color = Color(1.0, 0.72, 0.38)
	ol.light_energy = 1.5
	ol.omni_range = 5.5
	ol.position = lp + Vector3(0, 0.1, 0)
	zone.add_child(ol)
	_light_pool(SHRINE, 6.5, Color(1.0, 0.78, 0.4, 0.3))
	obstacles.append({"p": SHRINE, "r": 0.78})
	shrine_tag = Label3D.new()
	shrine_tag.text = "X  등불에서 쉬기"
	shrine_tag.font_size = 48
	shrine_tag.pixel_size = 0.006
	shrine_tag.outline_size = 12
	shrine_tag.modulate = Color(1.0, 0.86, 0.5)
	shrine_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	shrine_tag.no_depth_test = true
	shrine_tag.position = SHRINE + Vector3(0, 2.5, 0)
	shrine_tag.visible = false
	zone.add_child(shrine_tag)
	# ── 북쪽 무너진 돌문 (시간의 탑으로 내려가는 길목) — 푸른 룬이 빛남
	var lh := _stone_stack(GATE + Vector3(-1.9, 0, 0), 3, 1.05, false)
	var rh := _stone_stack(GATE + Vector3(1.9, 0, 0), 3, 1.05, false)
	var top := maxf(lh, rh)
	var lin := BoxMesh.new()
	lin.size = Vector3(5.2, 0.55, 1.15)
	_mesh(zone, lin, _stone(0.75), GATE + Vector3(0, top + 0.26, 0), Vector3.ONE, Vector3(0, 0.02, -0.025))
	var cap := BoxMesh.new()
	cap.size = Vector3(1.5, 0.4, 0.9)
	_mesh(zone, cap, _stone(0.8), GATE + Vector3(-0.9, top + 0.72, 0), Vector3.ONE, Vector3(0, 0.1, 0.05))
	# 문 안쪽의 푸른 빛 장막 — 다음 단계(탑 시험판)에서 여기로 들어간다
	var veil_m := StandardMaterial3D.new()
	veil_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	veil_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	veil_m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	veil_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	veil_m.albedo_texture = _radial_tex(0.7)
	veil_m.albedo_color = Color(0.35, 0.85, 1.0, 0.75)
	var veil := QuadMesh.new()
	veil.size = Vector2(3.4, top + 0.6)
	gate_veil = _mesh(zone, veil, veil_m, GATE + Vector3(0, top * 0.5, 0), Vector3.ONE, Vector3.ZERO, false)
	var fallen := BoxMesh.new()
	fallen.size = Vector3(1.3, 0.6, 0.9)
	_mesh(zone, fallen, _stone(0.6), GATE + Vector3(2.4, 0.26, 1.5), Vector3.ONE, Vector3(0.1, 0.7, 0.16))
	_mesh(zone, fallen, _stone(0.5), GATE + Vector3(0.6, 0.2, 1.9), Vector3(0.6, 0.7, 0.7), Vector3(0, 0.3, -0.2))
	var rune := BoxMesh.new()
	rune.size = Vector3(0.14, 1.5, 0.05)
	_mesh(zone, rune, _glow_mat(Color(0.35, 0.9, 1.0), 2.4), GATE + Vector3(-1.9, 1.5, 0.56), Vector3.ONE, Vector3.ZERO, false)
	_mesh(zone, rune, _glow_mat(Color(0.35, 0.9, 1.0), 2.4), GATE + Vector3(1.9, 1.5, 0.56), Vector3.ONE, Vector3.ZERO, false)
	var gl := OmniLight3D.new()
	gl.light_color = Color(0.4, 0.85, 1.0)
	gl.light_energy = 1.3
	gl.omni_range = 6.0
	gl.position = GATE + Vector3(0, 1.4, 1.2)
	zone.add_child(gl)
	_light_pool(GATE + Vector3(0, 0, 0.8), 6.0, Color(0.4, 0.85, 1.0, 0.22))
	var step := BoxMesh.new()
	step.size = Vector3(3.0, 0.16, 0.9)
	_mesh(zone, step, _stone(0.3), GATE + Vector3(0, 0.08, 0.9))
	# ── 공터 안: 부서진 기둥과 바위 (몸을 숨기거나 돌아 싸우는 자리)
	_stone_stack(Vector3(-5.4, 0, -2.4), 2, 0.9)
	_stone_stack(Vector3(3.2, 0, -6.6), 1, 0.95)
	_rock(Vector3(-4.6, 0, 4.4), 0.95, 0.7, true)
	_rock(Vector3(7.2, 0, -1.4), 0.75, 0.5, true)
	# ── 둘레 바위
	for i in 16:
		var a := rng.randf() * TAU
		var r := _shore_r(a) - rng.randf_range(0.6, 2.6)
		_rock(Vector3(cos(a) * r, 0, sin(a) * r), rng.randf_range(0.45, 1.1), rng.randf_range(0.3, 0.8))
	for i in 9:
		var a2 := rng.randf() * TAU
		var r2 := _shore_r(a2) + rng.randf_range(0.6, 2.6)
		_rock(Vector3(cos(a2) * r2, -0.35, sin(a2) * r2), rng.randf_range(0.5, 1.2), 0.15)
	# ── 남쪽 나루 (배를 대는 곳)
	var dock := Vector3(_path_x(15.0), 0, 0)
	var plank := BoxMesh.new()
	plank.size = Vector3(1.5, 0.1, 0.42)
	for i in 9:
		_mesh(zone, plank, _wood(), Vector3(dock.x + rng.randf_range(-0.05, 0.05), 0.02, 15.4 + float(i) * 0.47), Vector3.ONE, Vector3(0, rng.randf_range(-0.05, 0.05), 0))
	var pole := CylinderMesh.new()
	pole.top_radius = 0.09
	pole.bottom_radius = 0.11
	pole.height = 1.6
	pole.radial_segments = 7
	for i in 4:
		_mesh(zone, pole, _wood(), Vector3(dock.x + (0.8 if i % 2 == 0 else -0.8), 0.1, 16.6 + float(i / 2) * 2.2))
	var crate := BoxMesh.new()
	crate.size = Vector3(0.7, 0.7, 0.7)
	_mesh(zone, crate, _wood(), Vector3(dock.x + 1.9, 0.35, 13.4), Vector3.ONE, Vector3(0, 0.4, 0))
	_mesh(zone, crate, _wood(), Vector3(dock.x + 2.5, 0.28, 14.2), Vector3.ONE * 0.8, Vector3(0, -0.3, 0))

func _tree(at: Vector3, h: float, pal: int) -> void:
	var root := Node3D.new()
	root.position = at
	root.rotation.y = rng.randf() * TAU
	zone.add_child(root)
	var tm := CylinderMesh.new()
	tm.top_radius = 0.15 * h / 5.0
	tm.bottom_radius = 0.36 * h / 5.0
	tm.height = h * 0.66
	tm.radial_segments = 8
	tm.rings = 1
	_mesh(root, tm, _wood(), Vector3(0, h * 0.33, 0), Vector3.ONE, Vector3(rng.randf_range(-0.07, 0.07), 0, rng.randf_range(-0.07, 0.07)))
	var fm := _foliage(pal)
	var r0 := h * 0.33
	_mesh(root, unit_sphere, fm, Vector3(0, h * 0.8, 0), Vector3(r0, r0 * 0.84, r0))
	var n := 4 + rng.randi() % 3
	for i in n:
		var a := TAU * float(i) / float(n) + rng.randf_range(-0.3, 0.3)
		var r := h * rng.randf_range(0.2, 0.27)
		var d := h * rng.randf_range(0.2, 0.28)
		_mesh(root, unit_sphere, fm, Vector3(cos(a) * d, h * rng.randf_range(0.58, 0.74), sin(a) * d), Vector3(r, r * 0.82, r))
	var rt := h * 0.2
	_mesh(root, unit_sphere, fm, Vector3(rng.randf_range(-0.2, 0.2), h * 1.02, rng.randf_range(-0.2, 0.2)), Vector3(rt, rt * 0.85, rt))

func _pine(at: Vector3, h: float) -> void:
	var root := Node3D.new()
	root.position = at
	zone.add_child(root)
	var tm := CylinderMesh.new()
	tm.top_radius = 0.1
	tm.bottom_radius = 0.2
	tm.height = h * 0.4
	tm.radial_segments = 7
	_mesh(root, tm, _wood(), Vector3(0, h * 0.2, 0))
	var fm := _foliage(1, 0.4)
	for i in 3:
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = h * (0.3 - 0.06 * float(i))
		cm.height = h * 0.42
		cm.radial_segments = 9
		cm.rings = 2
		_mesh(root, cm, fm, Vector3(0, h * (0.42 + 0.22 * float(i)), 0), Vector3.ONE, Vector3(0, rng.randf() * TAU, 0))

func _bush(at: Vector3, s: float, pal: int) -> void:
	var fm := _foliage(pal, 0.6)
	var n := 3 + rng.randi() % 2
	for i in n:
		var a := rng.randf() * TAU
		var r := s * rng.randf_range(0.4, 0.62)
		var d := s * rng.randf_range(0.0, 0.5)
		_mesh(zone, unit_sphere, fm, at + Vector3(cos(a) * d, r * 0.55, sin(a) * d), Vector3(r, r * 0.8, r))

func _build_trees() -> void:
	# 카메라가 남동쪽(+x +z)에서 보므로, 키 큰 나무는 북·서쪽 둘레에만 세운다 (화면을 가리지 않게)
	var deg := 122.0
	var i := 0
	while deg < 312.0:
		var a := deg_to_rad(deg + rng.randf_range(-4.0, 4.0))
		var r := _shore_r(a) - rng.randf_range(1.5, 2.5)
		var at := Vector3(cos(a) * r, 0, sin(a) * r)
		if at.distance_to(GATE) > 5.6:
			var pal := 0 if i % 3 != 1 else 1
			if i == 4:
				pal = 3
			elif i == 9:
				pal = 2
			if i % 5 == 3:
				_pine(at, rng.randf_range(5.0, 6.4))
			else:
				_tree(at, rng.randf_range(4.6, 6.6), pal)
		deg += rng.randf_range(13.0, 19.0)
		i += 1
	# 남동쪽에는 어린 나무 둘만 (낮아서 가리지 않음)
	_tree(Vector3(11.6, 0, 7.6), 2.4, 0)
	_tree(Vector3(-9.8, 0, 9.9), 3.0, 1)
	# 덤불: 둘레 어디에나
	for k in 26:
		var a2 := rng.randf() * TAU
		var r2 := _shore_r(a2) - rng.randf_range(1.6, 3.0)
		var at2 := Vector3(cos(a2) * r2, 0, sin(a2) * r2)
		if absf(at2.x - _path_x(at2.z)) < 1.8 or at2.distance_to(GATE) < 4.6:
			continue
		_bush(at2, rng.randf_range(0.8, 1.4), 4 if k % 4 != 0 else 0)

func _blade_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	st.set_color(Color.WHITE)
	for i in 5:
		var a := TAU * float(i) / 5.0 + 0.4
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x)
		var hgt := 0.22 + 0.13 * float((i * 7) % 5) / 4.0
		var base := out * 0.05
		var wd := 0.085
		var bl := base - side * wd
		var br := base + side * wd
		var mid := base + out * 0.06 + Vector3(0, hgt * 0.55, 0)
		var ml := mid - side * wd * 0.8
		var mr := mid + side * wd * 0.8
		var tip := base + out * 0.22 + Vector3(0, hgt, 0)
		var tris := [[bl, 0.0], [br, 0.0], [mr, 0.55], [bl, 0.0], [mr, 0.55], [ml, 0.55], [ml, 0.55], [mr, 0.55], [tip, 1.0]]
		for t in tris:
			st.set_uv(Vector2(0.5, float(t[1])))
			st.add_vertex(t[0])
	return st.commit()

func _flower_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var c := Vector3(0, 0.24, 0)
	for i in 5:
		var a0 := TAU * float(i) / 5.0
		var a1 := a0 + TAU / 5.0 * 0.78
		var am := (a0 + a1) * 0.5
		var p0 := c + Vector3(cos(a0), 0, sin(a0)) * 0.035
		var p1 := c + Vector3(cos(a1), 0, sin(a1)) * 0.035
		var pt := c + Vector3(cos(am), -0.25, sin(am)) * 0.1
		for v in [[c, Color(1.0, 0.9, 0.35)], [p0, Color.WHITE], [pt, Color.WHITE], [c, Color(1.0, 0.9, 0.35)], [pt, Color.WHITE], [p1, Color.WHITE]]:
			st.set_color(v[1])
			st.set_uv(Vector2(0.5, 0.7))
			st.add_vertex(v[0])
	return st.commit()

func _multimesh(mesh: Mesh, xforms: Array, cols: Array, mat: ShaderMaterial) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, cols[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	zone.add_child(mi)
	grass_mats.append(mat)

func _build_grass() -> void:
	var xf: Array = []
	var cols: Array = []
	var tries := 0
	while xf.size() < 3000 and tries < 30000:
		tries += 1
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 15.6
		var x := cos(a) * r
		var z := sin(a) * r
		if not _is_grass(x, z):
			continue
		# 싸우는 공터 쪽은 성기게 (동작이 잘 보이게), 둘레는 빽빽하게
		if r < 10.0 and rng.randf() > 0.3:
			continue
		var s := rng.randf_range(0.85, 1.5) * (1.25 if r > 11.0 else 1.0)
		xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.25), s)), Vector3(x, 0, z)))
		var k := rng.randf()
		cols.append(Color(0.84 + 0.16 * k, 0.9 + 0.1 * k, 0.72 + 0.2 * (1.0 - k)))
	_multimesh(_blade_mesh(), xf, cols, _smat("grass"))
	# 꽃: 무리 지어 핀다
	var fx: Array = []
	var fc: Array = []
	var fcols := [Color(1, 1, 1), Color(1.0, 0.9, 0.4), Color(1.0, 0.62, 0.78), Color(0.6, 0.84, 1.0), Color(0.82, 0.7, 1.0)]
	var made := 0
	tries = 0
	while made < 34 and tries < 2000:
		tries += 1
		var a2 := rng.randf() * TAU
		var r2 := sqrt(rng.randf()) * 14.5
		var cx := cos(a2) * r2
		var cz := sin(a2) * r2
		if not _is_grass(cx, cz, 0.3):
			continue
		made += 1
		var col: Color = fcols[rng.randi() % fcols.size()]
		for j in 5 + rng.randi() % 6:
			var px := cx + rng.randf_range(-0.8, 0.8)
			var pz := cz + rng.randf_range(-0.8, 0.8)
			var s2 := rng.randf_range(1.5, 2.3)
			fx.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s2, s2, s2)), Vector3(px, 0, pz)))
			fc.append(col)
	_multimesh(_flower_mesh(), fx, fc, _smat("grass", {"flat_col": 1.0}))

func _build_air() -> void:
	# 햇살 속에 떠다니는 꽃가루
	var p := CPUParticles3D.new()
	p.amount = 70
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(13, 1.2, 13)
	p.position = Vector3(0, 1.6, 0)
	p.gravity = Vector3.ZERO
	p.direction = Vector3(1, 0.15, 0.4)
	p.spread = 25.0
	p.initial_velocity_min = 0.12
	p.initial_velocity_max = 0.4
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var q := QuadMesh.new()
	q.size = Vector2(0.09, 0.09)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = _radial_tex(2.0)
	m.albedo_color = Color(1.0, 0.95, 0.7, 0.75)
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	zone.add_child(p)

# ───────── 캐릭터 그림 (2단 명암 + 굵은 실루엣) ─────────
func _style_body(b: Body, foe: bool) -> void:
	var sc := maxf(0.001, b.model.scale.x)
	for mi: MeshInstance3D in b.meshes:
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var src := mi.get_active_material(s)
			var tex: Texture2D = white_tex
			var tint := Color.WHITE
			if src is BaseMaterial3D:
				if (src as BaseMaterial3D).albedo_texture != null:
					tex = (src as BaseMaterial3D).albedo_texture
				tint = (src as BaseMaterial3D).albedo_color
			var m := _smat("actor", {"tex": tex, "tint": tint, "sat": 1.3 if foe else 1.2, "lift": 1.45 if foe else 1.0,
				"rim_col": Color(1.0, 0.8, 0.6) if foe else Color(1.0, 0.94, 0.78), "rim": 0.5})
			m.next_pass = _smat("outline", {"width": 0.024 / sc, "color": Color(0.16, 0.08, 0.1) if foe else Color(0.1, 0.09, 0.2)})
			mi.set_surface_override_material(s, m)
	if not foe:
		# 허리춤의 랜턴 — 「랜턴 빛 = 탑 안에서 버틸 시간」이 될 물건
		var sk := b.model.find_child("Skeleton3D", true, false) as Skeleton3D
		if sk != null and sk.find_bone("hips") >= 0:
			var ba := BoneAttachment3D.new()
			ba.bone_name = "hips"
			sk.add_child(ba)
			var cageb := BoxMesh.new()
			cageb.size = Vector3(0.13, 0.04, 0.13) / sc
			var off := Vector3(-0.3, -0.02, -0.08) / sc
			_mesh(ba, cageb, _wood(), off + Vector3(0, 0.1, 0) / sc)
			_mesh(ba, cageb, _wood(), off + Vector3(0, -0.1, 0) / sc)
			_mesh(ba, unit_sphere, _glow_mat(Color(1.0, 0.75, 0.35), 2.4), off, Vector3.ONE * 0.075 / sc, Vector3.ZERO, false)

# ───────── 규칙: 등불에서 쉬기 · 장애물 ─────────
func _extra_key(kc: int) -> void:
	if kc == KEY_X:
		_rest()
	elif kc == KEY_BACKSPACE:
		_reset()

func _near_shrine() -> bool:
	return p_pos.distance_to(SHRINE) <= 2.6

## 엘든링의 「축복에서 쉬기」: 체력·회복 병·집중력이 가득 차고, 쓰러뜨린 적이 다시 나타난다
func _rest() -> void:
	if p_state != "free" or not _near_shrine():
		return
	p_hp = max_hp
	p_stam = T["stam"]
	p_fp = T["fp"]
	flasks = max_flasks
	arrows = int(T["arrows"])
	lock = null
	for f: Foe in foes.duplicate():
		_remove_foe(f)
	_add_foe(FOE_HOME)
	pb.play("Interact", 0.1, 1.0)
	pb.flash = 0.4
	sfx.play("awaken", -6.0)
	_sparks(SHRINE + Vector3(0.4, 1.4, -0.2), Color(1.0, 0.75, 0.35), 26, 2.2)
	_say("등불에서 쉼 — 회복 병·집중력 가득", Color(1.0, 0.86, 0.5), 1.6)
	events.append("쉼")

func _reset() -> void:
	super._reset()
	p_pos = _respawn_pos()
	cam_target = p_pos
	if not foes.is_empty():
		(foes[0] as Foe).pos = FOE_HOME

func _push_out(pos: Vector3, rad: float) -> Vector3:
	for o in obstacles:
		var op: Vector3 = o["p"]
		var d := pos - op
		d.y = 0
		var need := float(o["r"]) + rad
		if d.length() < need:
			pos = op + (d.normalized() if d.length() > 0.01 else Vector3.BACK) * need
			pos.y = 0
	return pos

func _process(delta: float) -> void:
	super._process(delta)
	if paused:
		return
	p_pos = _push_out(p_pos, 0.45)
	for f: Foe in foes:
		if f.alive():
			f.pos = _push_out(f.pos, 0.45)
			var fl := Vector2(f.pos.x, f.pos.z)
			if fl.length() > arena_r:
				fl = fl.normalized() * arena_r
				f.pos = Vector3(fl.x, 0, fl.y)
	for m: ShaderMaterial in grass_mats:
		m.set_shader_parameter("actor", p_pos)
	if is_instance_valid(shrine_tag):
		shrine_tag.visible = shrine_prompt and _near_shrine() and p_state == "free"
		gate_veil.scale.x = 1.0 + 0.04 * sin(now_s * 1.7)
		shrine_orb.scale = Vector3.ONE * (0.17 + 0.012 * sin(now_s * 3.0))

# ───────── 자동 점검 (--tidelab --labtest) ─────────
func _run_test() -> void:
	await _wait(0.6)
	var e: Foe = foes[0]
	e_passive = true
	# 0) 그림: 넓게 한 장, 가까이 한 장
	(ui["root"] as Control).visible = false
	cam_size = 16.0
	cam.size = 16.0
	cam_target = Vector3(0, 0, 0)
	p_pos = Vector3(1.0, 0, 1.5)
	e.pos = Vector3(-1.2, 0, -1.0)
	await _wait(0.4)
	cam_target = Vector3(0, 0, 0)
	await _shot("tide_0_wide")
	cam_size = 8.0
	cam.size = 8.0
	await _wait(0.5)
	await _shot("tide_1_close")
	cam_size = 11.0
	cam.size = 11.0
	p_pos = Vector3(0.4, 0, 11.4)
	cam_target = Vector3(0.5, 0, 12.5)
	await _wait(0.4)
	cam_target = Vector3(0.5, 0, 12.5)
	await _shot("tide_1b_dock")
	p_pos = Vector3(-1.6, 0, -9.0)
	cam_target = Vector3(-2.0, 0, -10.5)
	await _wait(0.4)
	cam_target = Vector3(-2.0, 0, -10.5)
	await _shot("tide_1c_gate")
	cam_size = 8.0
	cam.size = 8.0
	(ui["root"] as Control).visible = true
	# 1) 바닥 범위 표시 없음 + 치기 직전 번쩍임
	p_pos = Vector3(0, 0, 1.0)
	e.pos = Vector3(0, 0, -0.9)
	await _wait(0.2)
	events.clear()
	_force_pattern(e, "red")
	while not e.glinted and e.state == "windup":
		await get_tree().process_frame
	_check("바닥 범위 표시 안 보임 (%s)" % e.tele_o.visible, not e.tele_o.visible and not e.tele_f.visible)
	_check("치기 직전 번쩍임 %s" % [events.filter(func(x): return String(x).begins_with("번쩍임"))], events.has("번쩍임 red"))
	# 번쩍임은 0.28초뿐이라, 사진을 찍는 동안만 붙잡아 둔다 (그림 확인용으로 한 번 더 띄움)
	hitstop_until = Time.get_ticks_msec() + 1500
	glint_hold = 0.1
	_glint(e, "red")
	await _shot("tide_2_glint")
	glint_hold = -1.0
	hitstop_until = 0
	await _wait(1.8)
	p_pos = Vector3(0, 0, 1.0)
	e.pos = Vector3(0, 0, -0.9)
	p_fp = 50.0
	_force_pattern(e, "red")
	while not e.glinted and e.state == "windup":
		await get_tree().process_frame
	p_parry_ms = Time.get_ticks_msec()
	p_parry_used = false
	await _wait(0.5)
	_check("패링하면 집중력 +12 (50 → %.0f)" % p_fp, absf(p_fp - 62.0) < 0.5)
	p_fp = 100.0
	await _wait(1.6)
	# 2) 기술은 집중력 — 재사용 대기 없음
	e.hp = T["e_hp"]
	e.post = 0.0
	p_pos = Vector3(0, 0, 6.0)
	e.pos = Vector3(0, 0, -6.0)
	mouse_g = Vector3(0, 0, 0)
	p_fp = 100.0
	_dash()
	await _wait(0.7)
	_dash()
	await _wait(0.7)
	_check("돌진 두 번 연달아 (집중력 %.0f, 대기 %.1f)" % [p_fp, p_dash_cd], absf(p_fp - 60.0) < 0.5 and p_dash_cd <= 0.0)
	p_fp = 10.0
	var pos0 := p_pos
	_dash()
	await _wait(0.4)
	_check("집중력 모자라면 안 나감 (%.0f)" % p_fp, absf(p_fp - 10.0) < 0.5 and p_pos.distance_to(pos0) < 0.3)
	# 3) 베면 집중력 +4 · 피해 숫자 없음
	p_pos = Vector3(0, 0, 1.0)
	e.pos = Vector3(0, 0, -0.9)
	e.b.face(Vector3(0, 0, 1), true)
	mouse_g = e.pos
	await _wait(0.5)
	var hp0 := e.hp
	_lmb_down(); _lmb_up()
	await _wait(0.7)
	_check("앞에서 베기 피해 %.0f (기대 10) · 집중력 %.0f (기대 14) · 숫자 %d개" % [hp0 - e.hp, p_fp, floaters.size()], absf(hp0 - e.hp - 10.0) < 0.5 and absf(p_fp - 14.0) < 0.5 and floaters.is_empty())
	# 4) 등 뒤 치명타: 적이 등을 돌리고 있으면 1.5배
	await _wait(0.6)
	e.hp = T["e_hp"]
	e.post = 0.0
	e.state = "recover"
	e.t = -5.0
	e.b.face(Vector3(0, 0, -1), true)
	e.b.tick(0.0, 0.0)
	hp0 = e.hp
	_lmb_down(); _lmb_up()
	await _wait(0.7)
	_check("등 뒤에서 베기 피해 %.0f (기대 15)" % (hp0 - e.hp), absf(hp0 - e.hp - 15.0) < 0.5 and events.has("등 뒤 치명타"))
	await _shot("tide_3_back")
	# 5) 휘두르기 시작하면 맞는 순간까지 구르기로 못 끊음
	await _wait(0.7)
	_lmb_down(); _lmb_up()
	await _wait(0.05)
	var stam0 := p_stam
	_dodge()
	_check("휘두르는 중 구르기 안 됨 (%s)" % p_state, p_state == "attack" and absf(p_stam - stam0) < 0.5)
	await _wait(0.3)
	_dodge()
	_check("맞힌 뒤에는 구르기 됨 (%s)" % p_state, p_state == "dodge")
	await _wait(0.7)
	# 6) 회복 병
	p_hp = 30.0
	flasks = max_flasks
	_flask()
	_check("병 마시는 중 (%s)" % p_state, p_state == "drink")
	await _wait(0.75)
	await _shot("tide_4_flask")
	await _wait(0.4)
	_check("회복 병 +45 (체력 %.0f, 병 %d)" % [p_hp, flasks], absf(p_hp - 75.0) < 0.5 and flasks == 3 and p_state == "free")
	flasks = 0
	_flask()
	_check("병이 비면 못 마심 (%s)" % p_state, p_state == "free")
	# 7) 등불에서 쉬기
	p_hp = 20.0
	p_fp = 0.0
	p_pos = Vector3(0, 0, 0)
	_rest()
	_check("등불에서 멀면 못 쉼 (체력 %.0f)" % p_hp, absf(p_hp - 20.0) < 0.5)
	p_pos = _respawn_pos()
	await _wait(0.2)
	_rest()
	_check("등불에서 쉬면 가득 (체력 %.0f · 집중 %.0f · 병 %d · 적 %d)" % [p_hp, p_fp, flasks, foes.size()], p_hp >= 99.5 and p_fp >= 99.5 and flasks == 4 and foes.size() == 1 and (foes[0] as Foe).hp >= T["e_hp"] - 0.5)
	e_passive = true
	await _wait(0.4)
	await _shot("tide_5_shrine")
	# 8) 장애물은 못 지나감
	p_pos = Vector3(-5.4, 0, -2.4)
	await _wait(0.2)
	_check("부서진 기둥 속으로 못 들어감 (%.2f)" % p_pos.distance_to(Vector3(-5.4, 0, -2.4)), p_pos.distance_to(Vector3(-5.4, 0, -2.4)) >= 0.95)
	# 9) 쓰러지면 등불 옆에서 다시
	p_pos = Vector3(0, 0, 0)
	_hurt_player(999.0, Vector3(0, 0, -1))
	await _wait(2.3)
	_check("쓰러진 뒤 등불 옆에서 다시 (%.1f)" % p_pos.distance_to(SHRINE), p_pos.distance_to(SHRINE) < 2.6 and p_hp >= 99.5)
	# 10) 싸우는 화면
	e = foes[0]
	p_pos = Vector3(0.6, 0, -1.6)
	e.pos = Vector3(-1.6, 0, -3.6)
	await _wait(0.5)
	_force_pattern(e, "quick")
	await _wait(0.3)
	_lmb_down(); _lmb_up()
	await _wait(0.2)
	await _shot("tide_6_fight")
	print("EVENTS ", events)
	Engine.time_scale = 1.0
	get_tree().quit()
