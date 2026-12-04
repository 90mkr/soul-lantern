class_name HomeZone
extends DungeonZone
## 은신처(홈). 마을 대신 쓰는 작은 방 하나: 창고·상인·짐꾼·교관·미궁 문이 모두 몇 걸음 안에 있다.
## 안 고른 영웅들은 방 안에서 쉬고 있다.

## (12-04 팀장님) 네모 방 폐기 → 둥근 홀. 알비온·롤처럼 칸 모양이 겉으로 드러나지 않게:
## 안쪽 길 찾기는 1m 칸 그대로, 보이는 벽·바닥만 둥글게 그린다. 1단계 뼈대(임시 색), 이슈 #35.
const R_HALL := 13.0          # 홀 반지름 (지름 26m) — 12-05 팀장님: 바깥 암벽 크기에 맞춰 10 → 13
const R_WALK := 12.2          # 칸 가운데가 이 안이면 걸을 수 있음
const WALL_T := 0.6           # 벽 두께
const WALL_H_BACK := 2.2      # 뒤쪽(북쪽) 벽 높이
const WALL_H_FRONT := 0.9     # 앞쪽(남쪽) 벽 높이 — 카메라 쪽이라 캐릭터를 가리지 않게
const GATE_X := 2.5           # 두 문: 가운데에서 좌우 2.5m
const GATE_W := 2.6           # 문 자리 벽 틈 폭
const HEARTH_R := 1.2         # 화로: 이 안은 못 지나감
const RUG_R := 2.5            # 깔개 반지름 (지름 5m)
const C := Vector3(17, 0, 17) # 홀 가운데 (격자 34×34)
const YAW := 45.0             # 카메라가 45° 돌아 있어서, 배치도 그만큼 돌려 「문이 화면 위 가운데」에 오게 한다

## 배치 좌표(가운데 기준, -z = 화면 위쪽) → 세계 좌표
func L(v: Vector3) -> Vector3:
	return C + R(v)

func R(v: Vector3) -> Vector3:
	return v.rotated(Vector3.UP, deg_to_rad(YAW))

func build() -> void:
	zone_id = "village"   # 「안전한 곳」을 뜻하는 내부 이름 (예전 마을과 같은 취급)
	is_dark = false
	title = "은신처"
	env_cfg = {
		"bg": Color(0.07, 0.07, 0.09), "ambient": Color(1.0, 0.93, 0.84), "ambient_energy": 0.55,
		"sun": Color(1.0, 0.92, 0.8), "sun_energy": 0.5, "fog_density": 0.0,
		"shadow": true, "sun_rot": Vector3(-48, -30, 0),
	}
	if v3():   # (12-05) 아르켄 그림체 · 푸른빛: 차가운 달빛 + 어두운 바탕
		env_cfg = {
			"bg": Color(0.02, 0.03, 0.06), "ambient": Color(0.7, 0.78, 1.0), "ambient_energy": 0.32,
			"sun": Color(0.92, 0.95, 1.0), "sun_energy": 1.15, "fog_density": 0.0,
			"shadow": true, "sun_rot": Vector3(-55, 143, 0),   # (12-05) 그림자가 화면 왼쪽 아래로 (알비온처럼)
			"shadow_dist": 40.0, "shadow_opacity": 0.7, "shadow_blur": 0.3,
		}
	init_grid(34, 34, true)
	for z in gh:
		for x in gw:
			if Vector2(x + 0.5 - C.x, z + 0.5 - C.z).length() < R_WALK:
				set_block(x, z, false)
	# 문 앞 칸은 벽 안쪽까지 열어 둔다
	for gx: float in [-GATE_X, GATE_X]:
		var gp := L(Vector3(gx, 0, -R_HALL + 0.6))
		for z in gh:
			for x in gw:
				if Vector2(x + 0.5 - gp.x, z + 0.5 - gp.z).length() < 1.2:
					set_block(x, z, false)
	spawn = L(Vector3(0, 0, 4))
	_build_round()
	if v5():
		# (12-05 팀장님) 12시 큰 미궁 문 하나. 황야 문은 은신처에서만 빼 둠 (황야 코드·_go_wilds 는 삭제 보류)
		var g5 := gate_pos()
		for z in gh:
			for x in gw:
				var q := Vector2(x + 0.5, z + 0.5)
				if q.distance_to(Vector2(g5.x, g5.z)) < 3.0 and q.distance_to(Vector2(C.x, C.z)) < R_HALL + 0.2:
					set_block(x, z, false)
		add_interact(g5 + R(Vector3(0, 0, 2.4)), 2.4, "출격 준비 · 어둠의 미궁 (영웅 고르기)", _go_raid)
	else:
		_old_gates()
	_build_props()
	if v5():
		labels.clear()   # (12-05 팀장님) 머리 위 이름표 안 보이게 — 가까이 가면 뜨는 말 걸기 안내는 그대로

func _old_gates() -> void:
	# ── 미궁 문 (북쪽 왼쪽) · 황야 문 (북쪽 오른쪽) ──
	var gate := L(Vector3(-GATE_X, 0, -R_HALL + 0.3))
	if v3():
		model_h("hideout/gate", gate, GATE_H, YAW)
	else:
		model("grave/arch_gate", gate, 0.62, 0.0 + YAW)
	portal_visual(gate + R(Vector3(0, 0, 0.3)), Color(0.55, 0.8, 1.0))
	add_label(gate + R(Vector3(0, 3.2, 0.6)), "미궁 문", Color(0.7, 0.88, 1.0))
	add_interact(gate + R(Vector3(0, 0, 1.2)), 2.0, "출격 준비 · 어둠의 미궁 (영웅 고르기)", _go_raid)
	var gate2 := L(Vector3(GATE_X, 0, -R_HALL + 0.3))
	if v3():
		model_h("hideout/gate", gate2, GATE_H, YAW)
	else:
		model("grave/arch_gate", gate2, 0.62, 0.0 + YAW)
	portal_visual(gate2 + R(Vector3(0, 0, 0.3)), Color(0.85, 0.95, 0.55))
	add_label(gate2 + R(Vector3(0, 3.2, 0.6)), "황야 문", Color(0.9, 0.95, 0.65))
	add_interact(gate2 + R(Vector3(0, 0, 1.2)), 2.0, "출격 준비 · 황야 (영웅 고르기)", _go_wilds)
	_light(gate + R(Vector3(0, 1.6, 1.0)), Color(0.55, 0.75, 1.0), 1.0, 4.5)
	_light(gate2 + R(Vector3(0, 1.6, 1.0)), Color(0.7, 1.0, 0.5), 1.0, 4.5)

func _build_props() -> void:
	# ── 창고 (왼쪽 위) ──
	var st := L(Vector3(-8.5, 0, -7.8))
	if v4():
		model_h("hideout/chest", st, CHEST_H, face_c(Vector3(-8.5, 0, -7.8)))
		_light(st + R(to_c(Vector3(-8.5, 0, -7.8)) * 1.2) + Vector3(0, 1.3, 0), Color(0.55, 0.75, 1.0), 1.2, 4.0)
	else:
		model("dungeon/chest_gold", st, 0.75, 45.0 + YAW)
	set_block(int(st.x), int(st.z), true)
	model("dungeon/crates_stacked", st + R(Vector3(-0.6, 0, -1.3)), 0.55, 30.0 + YAW)
	model("dungeon/barrel_small", st + R(Vector3(-1.7, 0, 0.2)), 0.8)
	model("dungeon/barrel_small", st + R(Vector3(-1.4, 0, 1.0)), 0.8)
	add_label(st + R(Vector3(0, 1.7, 0)), "창고", Color(1.0, 0.86, 0.5))
	add_interact(st, 2.0, "창고 열기", _open_stash)
	# ── 상인 (오른쪽 위) ──
	var mc := L(Vector3(7.6, 0, -7.0))
	if v4():
		model_h("hideout/stall", mc, STALL_H, face_c(Vector3(7.6, 0, -7.0)))
		_block_disc(mc, 1.4)
	else:
		model("village/tent", mc + R(Vector3(0.6, 0, -0.6)), 3.0, -135.0 + YAW)
		model("village/crate_open", mc + R(Vector3(-0.9, 0, -0.9)), 3.6, 10.0 + YAW)
		model("village/sack", mc + R(Vector3(1.4, 0, 0.6)), 4.4, 40.0 + YAW)
	var mp := mc + R(to_c(Vector3(7.6, 0, -7.0)) * (2.3 if v4() else 0.0) + (Vector3.ZERO if v4() else Vector3(-0.5, 0, 0.6)))
	npc(mp, "상인", {}, -0.5)
	add_interact(mp, 1.9, "상인과 거래", _talk_merchant)
	# ── 영혼 제련소 (오른쪽): 영혼 제련사 모르칸 ──
	var mk := L(Vector3(10.6, 0, 1.3))
	if v4():
		model_h("hideout/forge", mk, FORGE_H, face_c(Vector3(10.6, 0, 1.3)))
		_block_disc(mk, 1.2)
		_light(mk + R(Vector3(-0.8, 1.4, 0)), Color(0.45, 0.7, 1.0), 1.6, 5.5)
	else:
		model("grave/shrine_candles", mk, 0.75, -90.0 + YAW)
		model("grave/lantern_standing", mk + R(Vector3(-0.2, 0, -1.5)), 0.9)
		model("grave/lantern_standing", mk + R(Vector3(-0.2, 0, 1.5)), 0.9)
		_light(mk + R(Vector3(-0.8, 1.6, 0)), Color(0.68, 0.48, 1.0), 1.4, 5.5)
	set_block(int(mk.x), int(mk.z), true)
	npc(mk + R(Vector3(-2.4, 0, 0)), "영혼 제련사 모르칸", {}, -1.0)
	add_interact(mk + R(Vector3(-2.4, 0, 0)), 1.9, "모르칸: 소울 랜턴 강화", _talk_morkan)
	# ── 연금술 작업대 (왼쪽, 모르칸 맞은편) — 12-04 이슈 #36: 재료로 치유 물약을 만든다 ──
	var al := L(Vector3(-10.8, 0, -0.8))
	if v4():
		model_h("hideout/alchemy", al, ALCH_H, face_c(Vector3(-10.8, 0, -0.8)))
	else:
		model("village/crate_A_big", al, 3.2, 20.0 + YAW)
		model("village/bucket_water", al + R(Vector3(0.1, 0.62, 0)), 3.0)
		model("grave/candle_triple", al + R(Vector3(-0.3, 0.62, 0.45)), 0.9)
	set_block(int(al.x), int(al.z), true)
	model("dungeon/barrel_small", al + R(Vector3(-0.5, 0, -1.4)), 0.8)
	model("village/sack", al + R(Vector3(-0.4, 0, 1.4)), 4.0, -30.0 + YAW)
	_light(al + R(Vector3(0.9, 1.5, 0)), Color(0.55, 1.0, 0.6), 1.1, 5.0)
	add_label(al + R(Vector3(0, 1.9, 0)), "연금술 작업대", Color(0.7, 1.0, 0.7))
	add_interact(al + R(Vector3(1.4, 0, 0)), 2.0, "연금술 작업대: 치유 물약 만들기", _talk_alchemist)
	# ── 훈련 자리 (왼쪽 아래) ──
	var tr := L(Vector3(-9, 0, 5.2))
	model("village/weaponrack", tr + R(Vector3(-0.6, 0, -1.6)), 4.6, 60.0 + YAW)
	for i in 2:
		var tp := tr + R(Vector3(0.4 + i * 1.3, 0, 0.3 + i * 1.0))
		model("village/target", tp, 4.6, 60.0 + YAW)
		set_block(int(tp.x), int(tp.z), true)
	npc(L(Vector3(-6.5, 0, 6.5)), "교관", {}, 0.4)
	add_interact(L(Vector3(-6.5, 0, 6.5)), 1.7, "교관: 능력 올리기 · 조언", _talk_trainer)
	# ── 쉼터 (오른쪽 아래): 안 고른 영웅들이 쉬고 있다 ──
	var rs := L(Vector3(7.2, 0, 8.5))
	model("grave/bench", rs + R(Vector3(-0.8, 0, 0.6)), 0.8, 30.0 + YAW)
	model("grave/bench", rs + R(Vector3(1.0, 0, -0.6)), 0.8, 30.0 + YAW)
	model("dungeon/banner_red", L(Vector3(9.4, 0.2, 9.0)), 0.6, -135.0 + YAW)
	model("grave/lantern_standing", rs + R(Vector3(-2.2, 0, 1.6)), 0.9)
	_light(rs + R(Vector3(-2.2, 1.2, 1.4)), Color(1.0, 0.8, 0.5), 0.8, 4.5)
	# (12-05 팀장님) 쉬는 영웅(도적·바바리안·마법사)은 없앰

# ───────── 3단계 (12-05 01:04 팀장님 「아르켄 3D 모델링이랑 분위기 맞게 · 같은 패턴 짜침 · 푸른빛」) ─────────
## 아르켄과 같은 방식(원화 → Hunyuan 3D)으로 만든 기둥·문·영혼 화로 + 손그림 바닥 한 장 + 바깥 암벽 그림
const GATE_H := 3.6          # 석조 아치 문 높이 (m)
const PILLAR_H := 3.8        # 석조 기둥 높이 (m)
const PILLAR_N := 12         # 둘레 기둥 수 (문 자리 빼고)
const BRAZIER_H := 1.6       # 영혼 화로 높이 (m)
const CURB_H := 0.45         # 둘레 낮은 돌턱 높이 (m)
const BACK_R := 14.8         # 바깥 암벽 그림 반지름
const BACK_H := 9.0          # 바깥 암벽 그림 높이

const CHEST_H := 1.3         # 2단계 소품 높이 (m)
const STALL_H := 2.7
const ALCH_H := 1.7
const FORGE_H := 2.3

func v4() -> bool:
	return v3() and ResourceLoader.exists("res://assets/models/hideout/chest.glb")

## 배치 좌표 v에 놓인 소품이 홀 가운데를 보게 하는 회전(도)
func to_c(v: Vector3) -> Vector3:
	return Vector3(-v.x, 0, -v.z).normalized()

## pos 둘레 r(m) 안의 칸을 막는다 (큰 소품)
func _block_disc(pos: Vector3, r: float) -> void:
	for z in gh:
		for x in gw:
			if Vector2(x + 0.5 - pos.x, z + 0.5 - pos.z).length() < r:
				set_block(x, z, true)

func face_c(v: Vector3) -> float:
	return rad_to_deg(atan2(-v.x, -v.z)) + YAW

## (12-05 02:34 팀장님) 알비온처럼 또렷한 홀: 선명한 돌 타일 바닥 · 두께 있는 돌벽 · 12시 큰 미궁 문 하나 · 이름표 없음
const WALL5_H := 3.5         # 뒤쪽 돌벽 높이
const PARAPET_K := 0.26      # 앞쪽(카메라 쪽) 낮은 돌턱 = 같은 벽을 이만큼 납작하게
const GATE5_H := 6.0         # 미궁 문 높이 (예전 3.6m)
const PORTAL_D := 0.42       # 문 안쪽 빛 지름 (문 높이 대비)
const PORTAL_Y := 0.5        # 문 안쪽 빛 가운데 높이 (문 높이 대비)
const PORTAL_Z := 0.0        # 문 안쪽 빛 앞뒤
const GATE5_GAP := 4.2       # 문 자리 벽 틈 (문 가운데에서 좌우 m)

func v5() -> bool:
	return v4() and ResourceLoader.exists("res://assets/models/hideout/wall.glb") and ResourceLoader.exists("res://assets/models/hideout/portal_gate.glb") and Art.tex("tex/hideout_tile") != null

const GATE5_FWD := 2.0        # (12-05 03:35 팀장님) 문을 벽 줄보다 앞으로 꺼냄 — 양옆 벽이 문을 가리지 않게 (벽이 문 뒤로 숨는 건 괜찮음)

func gate_pos() -> Vector3:
	return L(Vector3(0, 0, -R_HALL - 0.3 + GATE5_FWD))

func _build_round_v5() -> void:
	# 바닥: 4m 돌 타일 (넓은 얼룩으로 반복 감춤) · 벽 밖은 어두워진다
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(R_HALL * 2.0 + 12.0, R_HALL * 2.0 + 12.0)
	fl.mesh = pm
	var fm := ShaderMaterial.new()
	fm.shader = load("res://scripts/world/hideout_floor.gdshader")
	fm.set_shader_parameter("tile", Art.tex("tex/hideout_tile"))
	fm.set_shader_parameter("center", C)
	fm.set_shader_parameter("r_in", R_HALL + 0.8)
	fm.set_shader_parameter("r_out", R_HALL + 5.0)
	fl.material_override = fm
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	put(fl, C)
	# 가운데 룬 원: 푸른 빛 선만 (검은 바탕은 더해져서 안 보임)
	var rn := MeshInstance3D.new()
	var rq := QuadMesh.new()
	rq.size = Vector2(9.0, 9.0)
	rq.orientation = PlaneMesh.FACE_Y
	rn.mesh = rq
	var rm := StandardMaterial3D.new()
	rm.albedo_texture = Art.tex("tex/hideout_rune")
	rm.albedo_color = Color(0.75, 0.9, 1.0)
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	rm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	rn.material_override = rm
	rn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rn.rotation.y = deg_to_rad(YAW)
	put(rn, C + Vector3(0, 0.02, 0))
	# 가운데 영혼 화로
	model_h("hideout/brazier", C, BRAZIER_H, YAW)
	_light(C + Vector3(0, 1.6, 0), Color(0.5, 0.72, 1.0), 0.9, 5.5)
	for z in gh:
		for x in gw:
			if Vector2(x + 0.5 - C.x, z + 0.5 - C.z).length() < HEARTH_R:
				set_block(x, z, true)
	# 둘레 돌벽: 뒤쪽 반원은 높게, 카메라 쪽은 같은 벽을 납작하게 (낮은 돌턱)
	var probe := model_h("hideout/wall", C + Vector3(0, -50, 0), WALL5_H, 0.0)
	var seg_w := 4.0
	if probe:
		var ab := _node_aabb(probe.get_child(0), Transform3D())
		seg_w = maxf(ab.size.x, ab.size.z) * probe.scale.x
		probe.queue_free()
	var rr := R_HALL + 0.7
	var n := int(ceil(TAU * rr / (seg_w * 0.96)))
	for i in n:
		var a := TAU * (float(i) + 0.5) / float(n)
		var dir := Vector3(cos(a), 0, sin(a))
		var lp := dir * rr
		if dir.z < 0.0 and absf(lp.x) < GATE5_GAP:
			continue
		var back := dir.z < 0.15
		var w := model_h("hideout/wall", C + R(lp), WALL5_H, face_c(lp))
		if w and not back:
			w.scale.y *= PARAPET_K
	# 12시: 큰 미궁 문 (석상·깃발·반원 계단이 붙은 새 모형) + 문 안쪽 푸른 빛 + 양쪽 푸른 화로
	var gp := gate_pos()
	model_h("hideout/portal_gate", gp, GATE5_H, YAW)
	var glow := MeshInstance3D.new()
	var gq := QuadMesh.new()
	gq.size = Vector2(GATE5_H * PORTAL_D, GATE5_H * PORTAL_D)
	glow.mesh = gq
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	gm.albedo_texture = _portal_tex()
	gm.albedo_color = Color(0.45, 0.75, 1.0, 1.0)
	glow.material_override = gm
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.rotation.y = deg_to_rad(YAW)
	put(glow, gp + R(Vector3(0, GATE5_H * PORTAL_Y, PORTAL_Z)))
	_light(gp + R(Vector3(0, 2.4, 2.0)), Color(0.45, 0.72, 1.0), 2.2, 9.0)
	for sx: float in [-4.2, 4.2]:
		var bp := gp + R(Vector3(sx, 0, 2.2))
		model_h("hideout/brazier", bp, 1.2, YAW)
		_light(bp + Vector3(0, 1.4, 0), Color(0.5, 0.75, 1.0), 1.0, 4.5)
		_block_disc(bp, 0.6)

## 문 안쪽 푸른 빛: 가운데가 밝고 가장자리로 갈수록 사라지는 둥근 빛
static var _ptex: Texture2D
func _portal_tex() -> Texture2D:
	if _ptex:
		return _ptex
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var d := Vector2((x - 63.5) / 63.5, (y - 63.5) / 63.5).length()
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = pow(a, 0.6)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_ptex = ImageTexture.create_from_image(img)
	return _ptex

func v3() -> bool:
	return ResourceLoader.exists("res://assets/models/hideout/pillar.glb") and Art.tex("tex/hideout_hall_floor") != null

## 모형을 높이 h(m)에 맞춰 바닥 가운데에 세운다
func model_h(path: String, pos: Vector3, h: float, rot_deg := 0.0) -> Node3D:
	var n := model(path, pos, 1.0, rot_deg, true)
	if n == null:
		return null
	var a := _node_aabb(n.get_child(0), Transform3D())
	var k := h / maxf(0.01, a.size.y)
	n.scale = Vector3(k, k, k)
	return n

func _build_round_v3() -> void:
	# 바닥: 그림 한 장 (반복 없음). 아래에 어두운 원판을 깔아 가장자리를 받친다
	var base := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = R_HALL + 1.2
	cm.bottom_radius = R_HALL + 1.2
	cm.height = 0.1
	cm.radial_segments = 64
	base.mesh = cm
	base.material_override = Art.mat(Color(0.09, 0.11, 0.15))
	put(base, C + Vector3(0, -0.06, 0))
	var fl := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(R_HALL * 2.0 + 0.6, R_HALL * 2.0 + 0.6)
	qm.orientation = PlaneMesh.FACE_Y
	fl.mesh = qm
	var fm := StandardMaterial3D.new()
	fm.albedo_texture = Art.tex("tex/hideout_hall_floor")
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	fm.alpha_scissor_threshold = 0.5
	fm.roughness = 0.95
	fm.metallic_specular = 0.15
	fm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	fl.material_override = fm
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fl.rotation.y = deg_to_rad(YAW)
	put(fl, C + Vector3(0, 0.005, 0))
	# 바깥: 어두운 동굴 암벽 그림을 홀 뒤쪽 반원에만 두른다 (카메라 쪽은 비워야 홀을 가리지 않음). 빛을 안 받음
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a0 := PI - 0.55
	var a1 := TAU + 0.55
	var segs := 40
	for k in segs:
		var t0 := float(k) / segs
		var t1 := float(k + 1) / segs
		var aa := lerpf(a0, a1, t0)
		var ab := lerpf(a0, a1, t1)
		var pa := R(Vector3(cos(aa), 0, sin(aa)) * BACK_R)
		var pb := R(Vector3(cos(ab), 0, sin(ab)) * BACK_R)
		var u0 := t0 * 3.0
		var u1 := t1 * 3.0
		var y0 := -1.2
		var y1 := BACK_H - 1.2
		st.set_uv(Vector2(u0, 1)); st.add_vertex(pa + Vector3(0, y0, 0))
		st.set_uv(Vector2(u1, 1)); st.add_vertex(pb + Vector3(0, y0, 0))
		st.set_uv(Vector2(u1, 0)); st.add_vertex(pb + Vector3(0, y1, 0))
		st.set_uv(Vector2(u0, 1)); st.add_vertex(pa + Vector3(0, y0, 0))
		st.set_uv(Vector2(u1, 0)); st.add_vertex(pb + Vector3(0, y1, 0))
		st.set_uv(Vector2(u0, 0)); st.add_vertex(pa + Vector3(0, y1, 0))
	var bd := MeshInstance3D.new()
	bd.mesh = st.commit()
	var bm := StandardMaterial3D.new()
	bm.albedo_texture = Art.tex("tex/hideout_backdrop")
	bm.albedo_color = Color(0.85, 0.9, 1.0)
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	bm.texture_repeat = true
	bd.material_override = bm
	bd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	put(bd, C)
	# 가운데: 푸른 영혼 화로
	model_h("hideout/brazier", C, BRAZIER_H, YAW)
	_light(C + Vector3(0, 1.6, 0), Color(0.5, 0.72, 1.0), 1.6, 9.0)
	for z in gh:
		for x in gw:
			if Vector2(x + 0.5 - C.x, z + 0.5 - C.z).length() < HEARTH_R:
				set_block(x, z, true)
	# 둘레: 낮은 돌턱 (어두운 푸른 돌) + 석조 기둥 (문 자리 빼고). 기둥 몇 곳에 따뜻한 횃불
	var curb_mat := Art.tex_mat("hideout_wall", Color(0.42, 0.5, 0.66), 2.5)
	var n := 72
	var seg := TAU * (R_HALL + WALL_T * 0.5) / float(n) + 0.04
	for i in n:
		var a := TAU * (float(i) + 0.5) / float(n)
		var dir := Vector3(cos(a), 0, sin(a))
		var lp := dir * (R_HALL + WALL_T * 0.5)
		if dir.z < 0.0 and absf(absf(lp.x) - GATE_X) < GATE_W * 0.5:
			continue
		var w := MeshInstance3D.new()
		var cb := BoxMesh.new()
		cb.size = Vector3(seg, CURB_H, WALL_T)
		w.mesh = cb
		w.material_override = curb_mat
		w.rotation.y = -a - PI * 0.5 + deg_to_rad(YAW)
		put(w, C + R(lp) + Vector3(0, CURB_H * 0.5, 0))
	var placed := 0
	for i in PILLAR_N:
		var a := TAU * (float(i) + 0.5) / float(PILLAR_N) - PI * 0.5
		var dir := Vector3(cos(a), 0, sin(a))
		var lp := dir * (R_HALL + 0.15)
		if dir.z < 0.0 and absf(absf(lp.x) - GATE_X) < GATE_W:
			continue   # 문 바로 옆은 비운다
		var h := PILLAR_H if dir.z < 0.35 else PILLAR_H * 0.62   # 카메라 쪽(앞) 기둥은 낮게 — 사람을 가리지 않게
		model_h("hideout/pillar", C + R(lp), h, rad_to_deg(-a) + YAW + 90.0)
		if dir.z < 0.2 and placed % 2 == 0:
			_light(C + R(dir * (R_HALL - 0.6)) + Vector3(0, 2.2, 0), Color(1.0, 0.72, 0.42), 0.9, 5.5)
		placed += 1
	# 문틀 양옆 돌기둥은 석조 문 모형이 대신한다

## 둥근 홀 (2단계 질감: 돌바닥·돌벽·나무·깔개): 바닥 원판 · 깔개 · 화로 · 둥근 벽(뒤 높고 앞 낮게) · 나무 기둥 · 벽 횃불
func _build_round() -> void:
	if v5():
		_build_round_v5()
		return
	if v3():
		_build_round_v3()
		return
	var fl := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = R_HALL
	cm.bottom_radius = R_HALL
	cm.height = 0.1
	cm.radial_segments = 64
	fl.mesh = cm
	fl.material_override = Art.tex_mat("hideout_floor", Color(0.86, 0.83, 0.8), 4.0)   # 2단계: 손그림 돌바닥 (4m마다 반복)
	put(fl, C + Vector3(0, -0.05, 0))
	# 깔개: 룬 무늬 둥근 천 (그림 하나를 바닥에 눕힘, 둥근 바깥은 투명)
	var rug := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(RUG_R * 2.0, RUG_R * 2.0)
	qm.orientation = PlaneMesh.FACE_Y
	rug.mesh = qm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_texture = Art.tex("tex/hideout_rug")
	rmat.albedo_color = Color(1, 0.96, 0.92) if rmat.albedo_texture else Color(0.55, 0.22, 0.14)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	rmat.alpha_scissor_threshold = 0.5
	rmat.roughness = 1.0
	rmat.metallic_specular = 0.0
	rmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	rug.material_override = rmat
	rug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rug.rotation.y = deg_to_rad(YAW)
	put(rug, C + Vector3(0, 0.012, 0))
	# 화로: 돌 테두리 + 불
	var hstone := Art.tex_mat("hideout_wall", Color(0.92, 0.88, 0.84), 1.2)
	for i in 10:
		var a := TAU * float(i) / 10.0
		var stn := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(0.55, 0.32, 0.4)
		stn.mesh = sb
		stn.material_override = hstone
		stn.rotation.y = -a
		put(stn, C + Vector3(cos(a) * 0.95, 0.16, sin(a) * 0.95))
	var fire := MeshInstance3D.new()
	var fm := CylinderMesh.new()
	fm.top_radius = 0.0
	fm.bottom_radius = 0.45
	fm.height = 0.9
	fire.mesh = fm
	fire.material_override = Art.mat(Color(1.0, 0.62, 0.2), 0.0, true)
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	put(fire, C + Vector3(0, 0.45, 0))
	_light(C + Vector3(0, 1.4, 0), Color(1.0, 0.7, 0.4), 1.1, 8.0)
	for z in gh:
		for x in gw:
			if Vector2(x + 0.5 - C.x, z + 0.5 - C.z).length() < HEARTH_R:
				set_block(x, z, true)
	# 둥근 벽: 72조각. 높이는 뒤(북) 2.2m → 앞(남) 0.9m로 부드럽게
	var n := 72
	var seg := TAU * (R_HALL + WALL_T * 0.5) / float(n) + 0.04
	var wall_mat := Art.tex_mat("hideout_wall", Color(1, 0.97, 0.92), 2.5)   # 2단계: 손그림 돌벽
	var wood := Art.tex_mat("hideout_wood", Color(1, 0.95, 0.9), 1.5)        # 2단계: 손그림 나무
	for i in n:
		var a := TAU * (float(i) + 0.5) / float(n)
		var dir := Vector3(cos(a), 0, sin(a))
		var p := R(dir * (R_HALL + WALL_T * 0.5))
		var lp := dir * (R_HALL + WALL_T * 0.5)
		if dir.z < 0.0 and absf(absf(lp.x) - GATE_X) < GATE_W * 0.5:
			continue   # 문 자리
		var h := (WALL_H_BACK + WALL_H_FRONT) * 0.5 - (WALL_H_BACK - WALL_H_FRONT) * 0.5 * dir.z
		var w := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(seg, h, WALL_T)
		w.mesh = bm
		w.material_override = wall_mat
		w.rotation.y = -a - PI * 0.5 + deg_to_rad(YAW)
		put(w, C + p + Vector3(0, h * 0.5, 0))
		# 벽 위 나무 띠
		var cap := MeshInstance3D.new()
		var cb := BoxMesh.new()
		cb.size = Vector3(seg, 0.14, WALL_T + 0.12)
		cap.mesh = cb
		cap.material_override = wood
		cap.rotation.y = w.rotation.y
		put(cap, C + p + Vector3(0, h + 0.07, 0))
		# 9조각마다 나무 기둥
		if i % 9 == 4:
			var pl := MeshInstance3D.new()
			var pb := BoxMesh.new()
			pb.size = Vector3(0.45, h + 0.45, WALL_T + 0.25)
			pl.mesh = pb
			pl.material_override = wood
			pl.rotation.y = w.rotation.y
			put(pl, C + p + Vector3(0, (h + 0.45) * 0.5, 0))
			if dir.z < 0.2:
				model("dungeon/torch_mounted", C + R(dir) * (R_HALL - 0.05) + Vector3(0, 1.1, 0), 0.8, rad_to_deg(-a) - 90.0 + YAW)
	# 문틀 기둥 (문 양옆)
	for gx: float in [-GATE_X, GATE_X]:
		for sx: float in [-1.0, 1.0]:
			var x := gx + sx * GATE_W * 0.5
			var zz := -sqrt(maxf(0.0, pow(R_HALL + WALL_T * 0.5, 2) - x * x))
			var gp := MeshInstance3D.new()
			var gb := BoxMesh.new()
			gb.size = Vector3(0.5, WALL_H_BACK + 0.6, WALL_T + 0.3)
			gp.mesh = gb
			gp.material_override = wall_mat
			gp.rotation.y = deg_to_rad(YAW)
			put(gp, L(Vector3(x, (WALL_H_BACK + 0.6) * 0.5, zz)))

func _light(pos: Vector3, c: Color, e: float, r: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = e
	l.omni_range = r
	put(l, pos)

func _go_raid() -> void:
	main.ask_raid("dungeon")

func _go_wilds() -> void:
	main.ask_raid("wilds")

func _open_stash() -> void:
	main.hud.show_inventory(true)

func _talk_merchant() -> void:
	main.hud.show_shop()

func _talk_keeper() -> void:
	main.hud.show_keeper()

func _talk_alchemist() -> void:
	if not bool(Game.p.get("met_alchemist", false)):
		Game.p["met_alchemist"] = true
		Game.save()
		main.hud.show_dialog("연금술사", "상인한테서 물약을 사던 시절은 끝났네. 이제 물약은 내가 달이지.\n미궁에서 혈빛 약초와 생명의 이끼를 모아 오게. 정예 놈들이 지닌 마물의 정수가 있으면 더 진한 것도 만들 수 있네.\n\n· 하급 치유 물약: 혈빛 약초 2 · 생명의 이끼 1 → 10초 동안 최대 생명 15%\n· 중급 치유 물약: 혈빛 약초 3 · 생명의 이끼 2 · 마물의 정수 1 → 10초 동안 25%\n· 재료는 창고와 가방에서 알아서 꺼내 쓴다. 미궁 안에서는 못 만든다.\n· 마시면 10초 동안 나눠 회복되고, 맞아도 끊기지 않는다. 다음 물약까지 60초.", [["물약 만들기", Callable(main.hud, "show_alchemy")], ["나중에", Callable()]])
		return
	main.hud.show_alchemy()

func _talk_morkan() -> void:
	if not bool(Game.p.get("met_morkan", false)):
		Game.p["met_morkan"] = true
		Game.save()
		main.hud.show_dialog("영혼 제련사 모르칸", "그대가 가져온 것은 죽은 자의 영혼이 아니다. 아직 꺼지지 않은 힘이지.\n랜턴을 내게 건네라. 그 영혼을 그대 장비 자리에 깃들게 해 주마.\n…물론 공짜는 아니다. 내 솜씨는 비싸거든. 골드 냄새가 나야 손이 움직이지.\n\n· 미궁에서 몬스터를 쓰러뜨리거나 새 층에 처음 내려서면 영혼이 모인다.\n· 살아서 나와야 영혼이 랜턴에 굳는다. 쓰러지면 그 판의 영혼은 흩어진다.\n· 영혼은 무기·갑옷·투구·반지 자리에 깃들어 그 자리에 낀 장비를 키운다. 죽어도 사라지지 않는다.\n· 넣을 때마다 영혼과 함께 내 보수(골드)를 받는다. 4단계부터는 영혼 구슬도 가져와야 한다.", [["랜턴 강화", Callable(main.hud, "show_lantern")], ["나중에", Callable()]])
		return
	main.hud.show_lantern()

func _talk_trainer() -> void:
	main.hud.show_dialog("교관", "기본만 알려 주지.\n\n· 땅을 찍으면 이동, 몬스터를 찍으면 따라가 벤다.\n· Q W E R 은 기술. 몬스터 발밑의 붉은 예고를 보고 비켜서라.\n· 미궁에서는 랜턴 기름이 곧 시간이다. 다 타기 전에 탈출구를 찾아라.\n· 살아서 나와야 주운 것이 네 것이 된다. 쓰러지면 들고 간 것을 전부 잃는다.\n· 가방은 칸이 정해져 있고 물건마다 크기가 다르다. 칸에 맞게 잘 채워라. 장비는 주로 보물 방 상자에서 나온다.\n· 쓰러지면 걸친 장비까지 다 잃는다. 맨몸이면 잡화점에서 초심자 장비를 사 입어라.\n· 미궁 안에서는 몬스터를 잡아 「미궁 레벨」을 올리고 능력을 고른다. 그 능력은 나오면 사라진다.\n· 살아서 탈출해야 메인 경험치를 얻는다. 메인 레벨이 오르면 여기서 탐사에 쓸 능력(가방·기름·물약 등)을 올려 주지.\n· 싸움 힘은 영혼 제련사 모르칸에게 가서 소울 랜턴에 영혼을 새겨 키워라.\n· 금 간 바닥은 매복 자리다. 바닥의 가시·발판·불구멍도 잘 보고 다녀라.\n· 욕심이 나면 「내려가는 길」로 더 깊이 가라. 층수만큼 버겁고, 그만큼 좋은 물건이 나온다. 갈림길의 「?」는 들어가 봐야 안다.", [["능력 올리기 (포인트 %d)" % Game.skill_points(), Callable(main.hud, "show_skills")], ["알겠습니다", Callable()]])
