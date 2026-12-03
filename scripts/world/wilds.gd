class_name WildsZone
extends DungeonZone
## 황야 (12-04 팀장님, 시험판): 덕코프 + 알비온 미스트 참고.
##   손으로 짠 구역 조각 4종(무너진 성채 · 버려진 묘지 · 검은 숲 · 불탄 마을 터)을 2×2 판에 매번 다른 자리 · 방향으로 이어 붙인다.
##   조각 한 변 40m, 바깥 테두리 6m(숲) → 판 전체 92×92칸, 걸어 다니는 곳 80×80m.
##   함정 없음 · 몬스터는 고블린만 · 층(내려가는 길) 없음. 랜턴 기름 · 혼령 · 탈출 규칙은 미궁과 같다.
##   조각마다 길목(가장자리 가운데에서 안쪽 12m, 폭 5m)은 비워 두어 어떤 조합이든 길이 이어진다.

const C := 40
const B := 6
const H := 20.0   # 조각 가운데 (C/2)
const KINDS := ["fort", "grave", "forest", "hamlet"]
const KIND_NAMES := {"fort": "무너진 성채", "grave": "버려진 묘지", "forest": "검은 숲", "hamlet": "불탄 마을 터"}
const LANE_HALF := 2.5      # 길목 폭의 절반 (m)
const LANE_DEPTH := 12.0    # 가장자리에서 안쪽으로 비워 두는 길이
const EXIT_N := 3
const CHESTS_PER_CHUNK := 2
const SMALL_CAMP_P := 0.5
const FIRE_COLOR := Color(1.0, 0.62, 0.32)

static var force_kinds: Array = []   # 점검용: 조각 순서 고정

var layout: Array = []        # {kind, cx, cz, rot, mir}
var batches := {}             # 모형 경로 → [Transform3D]
var reserved := PackedByteArray()
var camps: Array = []         # {pos, kind, main, n, chunk}
var chest_cands: Array = []   # {pos, chunk}
var road_ends: Array = []     # {pos, chunk, out}
var exit_list: Array = []
var goblins_made := 0
var carved := 0               # 길이 막혀 억지로 뚫은 칸 수 (점검용, 0이어야 정상)
var chunk_titles: Array = []

func build() -> void:
	zone_id = "dungeon"   # 랜턴 · 혼령 · 탈출 규칙은 미궁과 같다
	is_dark = true
	title = "황야"
	env_cfg = {
		"bg": Color(0.06, 0.075, 0.1), "ambient": Color(0.78, 0.84, 1.0), "ambient_energy": 0.62,
		"sun": Color(0.74, 0.8, 1.0), "sun_energy": 0.5, "fog_density": 0.0,
	}
	var n := 2 * C + 2 * B
	init_grid(n, n, true)
	block_rect(B, B, B + 2 * C, B + 2 * C, false)
	reserved.resize(n * n)
	reserved.fill(0)
	# 조각 배치: 종류 · 자리 · 돌림(0·90·180·270) · 뒤집기 모두 무작위
	var kinds: Array = force_kinds.duplicate() if force_kinds.size() == 4 else KINDS.duplicate()
	if force_kinds.size() != 4:
		kinds.shuffle()
	for i in 4:
		layout.append({"kind": kinds[i], "cx": i % 2, "cz": i / 2, "rot": randi() % 4, "mir": randf() < 0.5, "i": i})
	_reserve_lanes()
	# 시작 자리: 바깥 길목 끝 8곳 중 하나
	var se: Dictionary = road_ends[randi() % road_ends.size()]
	spawn = se["pos"] + (se["out"] as Vector3) * -2.0
	_reserve_disc(spawn, 5.0)
	for L: Dictionary in layout:
		match String(L["kind"]):
			"fort": _k_fort(L)
			"grave": _k_grave(L)
			"forest": _k_forest(L)
			"hamlet": _k_hamlet(L)
	for L: Dictionary in layout:
		_scatter(L)
	_check_paths()
	_ground()
	_border_trees()
	_flush()
	# 탈출구: 시작 조각이 아닌 바깥 길목 끝 가운데 3곳
	var ex: Array = road_ends.filter(func(r: Dictionary) -> bool: return int(r["chunk"]) != int(se["chunk"]))
	ex.shuffle()
	for r: Dictionary in ex.slice(0, EXIT_N):
		var ep: Vector3 = r["pos"] + (r["out"] as Vector3) * -1.0
		add_exit(ep)
		exit_list.append(ep)
	_place_chests()
	_place_camps()
	if Game.in_raid():
		var skip: Array = []
		for it: Dictionary in interactables:
			for nd in it.get("nodes", []):
				skip.append(nd)
		build_fog(3.4, skip)

# ───────── 조각 좌표: 조각 안 (0~40, 0~40) → 판 위 위치. 돌리고 뒤집는다 ─────────
func _w(L: Dictionary, lx: float, lz: float) -> Vector3:
	var x := lx - H
	var z := lz - H
	if bool(L["mir"]):
		x = -x
	for i in int(L["rot"]):
		var t := x
		x = -z
		z = t
	return Vector3(B + int(L["cx"]) * C + H + x, 0, B + int(L["cz"]) * C + H + z)

## 조각 안에서의 방향(dx, dz)이 판 위에서 어느 방향인가
func _wd(L: Dictionary, dx: float, dz: float) -> Vector3:
	var a := _w(L, H + dx, H + dz) - _w(L, H, H)
	return a.normalized() if a.length() > 0.0001 else Vector3(1, 0, 0)

func _ci(x: int, z: int) -> int:
	return z * gw + x

func _is_res(x: int, z: int) -> bool:
	return x < 0 or z < 0 or x >= gw or z >= gh or reserved[_ci(x, z)] != 0

func _reserve_disc(p: Vector3, r: float) -> void:
	for z in range(int(p.z - r) - 1, int(p.z + r) + 2):
		for x in range(int(p.x - r) - 1, int(p.x + r) + 2):
			if x >= 0 and z >= 0 and x < gw and z < gh and Vector2(x + 0.5 - p.x, z + 0.5 - p.z).length() <= r:
				reserved[_ci(x, z)] = 1

func _reserve_rect_w(a: Vector3, b: Vector3) -> void:
	for z in range(int(minf(a.z, b.z)), int(maxf(a.z, b.z)) + 1):
		for x in range(int(minf(a.x, b.x)), int(maxf(a.x, b.x)) + 1):
			if x >= 0 and z >= 0 and x < gw and z < gh:
				reserved[_ci(x, z)] = 1

## 길목: 모든 조각의 네 변 가운데에서 안쪽 12m를 폭 5m로 비운다. 바깥 변의 끝은 시작 · 탈출 후보
func _reserve_lanes() -> void:
	for L: Dictionary in layout:
		var ox := B + int(L["cx"]) * C
		var oz := B + int(L["cz"]) * C
		var mx := ox + H
		var mz := oz + H
		# 북 · 남 · 서 · 동
		_reserve_rect_w(Vector3(mx - LANE_HALF, 0, oz), Vector3(mx + LANE_HALF - 1, 0, oz + LANE_DEPTH))
		_reserve_rect_w(Vector3(mx - LANE_HALF, 0, oz + C - LANE_DEPTH), Vector3(mx + LANE_HALF - 1, 0, oz + C - 1))
		_reserve_rect_w(Vector3(ox, 0, mz - LANE_HALF), Vector3(ox + LANE_DEPTH, 0, mz + LANE_HALF - 1))
		_reserve_rect_w(Vector3(ox + C - LANE_DEPTH, 0, mz - LANE_HALF), Vector3(ox + C - 1, 0, mz + LANE_HALF - 1))
		# 가운데 둘레(반경 7)도 비워 두어 네 길목이 이어진다 (가운데 지형물은 조각마다 그 둘레 밖이나 가운데 2칸에만)
		if int(L["cz"]) == 0:
			road_ends.append({"pos": Vector3(mx, 0, B + 1.5), "chunk": L["i"], "out": Vector3(0, 0, -1)})
		else:
			road_ends.append({"pos": Vector3(mx, 0, B + 2 * C - 1.5), "chunk": L["i"], "out": Vector3(0, 0, 1)})
		if int(L["cx"]) == 0:
			road_ends.append({"pos": Vector3(B + 1.5, 0, mz), "chunk": L["i"], "out": Vector3(-1, 0, 0)})
		else:
			road_ends.append({"pos": Vector3(B + 2 * C - 1.5, 0, mz), "chunk": L["i"], "out": Vector3(1, 0, 0)})

# ───────── 모형 놓기 (같은 모형은 모아서 한 번에 그린다) ─────────
func _m(path: String) -> String:
	if ResourceLoader.exists("res://assets/models/" + path + ".gltf"):
		return path + ".gltf"
	return path + ".glb"

func _put(path: String, p: Vector3, s: float, rot: float, s3 := Vector3.ZERO) -> void:
	var key := _m(path)
	if not batches.has(key):
		batches[key] = []
	var sc := s3 if s3 != Vector3.ZERO else Vector3(s, s, s)
	(batches[key] as Array).append(Transform3D(Basis(Vector3.UP, rot) * Basis.from_scale(sc), p))

## 파란 기가 도는 돌 모형(바위 · 돌담)은 황야 빛깔에 맞게 잿빛으로 누른다
const STONE_TINT := Color(0.62, 0.6, 0.55)
func _flush() -> void:
	for k: String in batches:
		var n0 := get_child_count()
		multi_model(k, batches[k])
		if k.contains("rock_single") or k.contains("wall_straight") or k.contains("/path_"):
			for i in range(n0, get_child_count()):
				var mi := get_child(i) as MultiMeshInstance3D
				if mi and mi.multimesh and mi.multimesh.mesh:
					var src := mi.multimesh.mesh.surface_get_material(0)
					if src is BaseMaterial3D:
						var m2 := (src as BaseMaterial3D).duplicate() as BaseMaterial3D
						m2.albedo_color = m2.albedo_color * STONE_TINT
						mi.material_override = m2
	batches.clear()

## 반경 r 안 칸을 막는다 (길목은 막지 않음). force면 길목이라도 막는다
func _block_disc(p: Vector3, r: float, force := false) -> void:
	for z in range(int(p.z - r) - 1, int(p.z + r) + 2):
		for x in range(int(p.x - r) - 1, int(p.x + r) + 2):
			if x < B or z < B or x >= B + 2 * C or z >= B + 2 * C:
				continue
			if Vector2(x + 0.5 - p.x, z + 0.5 - p.z).length() <= maxf(r, 0.5) and (force or not _is_res(x, z)):
				set_block(x, z, true)

## 이 자리에 지형물을 놓을 수 있는가 (길목 · 이미 막힌 칸 · 중요한 자리 근처는 안 됨)
func _free_disc(p: Vector3, r: float) -> bool:
	for z in range(int(p.z - r) - 1, int(p.z + r) + 2):
		for x in range(int(p.x - r) - 1, int(p.x + r) + 2):
			if Vector2(x + 0.5 - p.x, z + 0.5 - p.z).length() > r:
				continue
			if x < B or z < B or x >= B + 2 * C or z >= B + 2 * C:
				return false
			if _is_res(x, z) or is_blocked(x, z):
				return false
	return true

func _tree(p: Vector3, big := true) -> void:
	var kinds := ["grave/tree_pine_yellow_large", "grave/tree_pine_orange_large", "grave/tree_pine_yellow_medium", "grave/tree_pine_orange_medium"]
	var k: String = kinds[randi() % 2] if big else kinds[2 + randi() % 2]
	_put(k, p, randf_range(0.4, 0.5) if big else randf_range(0.5, 0.6), randf() * TAU)
	_block_disc(p, 0.85)

func _dead_tree(p: Vector3) -> void:
	_put("grave/tree_dead_large" if randf() < 0.5 else "grave/tree_dead_medium", p, randf_range(0.5, 0.62), randf() * TAU)
	_block_disc(p, 0.6)

func _rock(p: Vector3, s := 1.0) -> void:
	var r: String = ["village/rock_single_A", "village/rock_single_B", "village/rock_single_C", "village/rock_single_D", "village/rock_single_E"][randi() % 5]
	_put(r, p, 4.5 * s, randf() * TAU)
	_block_disc(p, 0.55 * s + 0.15)

## 조각 안 두 점 사이에 같은 모형을 늘어놓는다 (벽 · 울타리). 모형은 x축으로 길다. gap = 비울 조각 안 구간들
func _line(L: Dictionary, a: Vector2, b: Vector2, path: String, seg: float, s3: Vector3, gaps: Array = [], thick := 0.5) -> void:
	var len := a.distance_to(b)
	var n := int(roundf(len / seg))
	var wd := _wd(L, b.x - a.x, b.y - a.y)
	var rot := atan2(-wd.z, wd.x)
	for i in n:
		var t := (float(i) + 0.5) / float(n)
		var lp := a.lerp(b, t)
		var skip := false
		for g: Rect2 in gaps:
			if g.has_point(lp):
				skip = true
		if skip:
			continue
		var p := _w(L, lp.x, lp.y)
		_put(path, p, 1.0, rot, s3)
		# 막기: 이 조각의 길이 방향으로 점을 찍어 칸을 막는다
		for k in 5:
			var q := a.lerp(b, (float(i) + float(k) / 4.0) / float(n))
			_block_disc(_w(L, q.x, q.y), thick)

# ───────── 조각 4종 ─────────
## 무너진 성채: 18×18m 돌담, 네 변 가운데에 문(길목), 군데군데 무너진 틈. 안뜰에 본진 야영지
func _k_fort(L: Dictionary) -> void:
	# 야영지 · 상자 자리부터 비워 둔다 (지형물이 덮지 않게)
	_camp(L, Vector2(H, 21.5), true)
	_camp(L, Vector2(33.0, 7.0), false)
	_chest_cands(L, [Vector2(13.5, 13.5), Vector2(26.5, 26.5), Vector2(33.5, 33.5)])
	var lo := 11.0
	var hi := 29.0
	var gate := [Rect2(17.0, lo - 1.0, 6.0, 2.0), Rect2(17.0, hi - 1.0, 6.0, 2.0), Rect2(lo - 1.0, 17.0, 2.0, 6.0), Rect2(hi - 1.0, 17.0, 2.0, 6.0)]
	# 무너진 틈 2곳 (모서리 쪽 변 위)
	var breaks: Array = gate.duplicate()
	for i in 2:
		var side := randi() % 4
		var at := randf_range(12.5, 14.5) if randf() < 0.5 else randf_range(24.5, 26.5)
		match side:
			0: breaks.append(Rect2(at - 1.0, lo - 1.0, 2.0, 2.0))
			1: breaks.append(Rect2(at - 1.0, hi - 1.0, 2.0, 2.0))
			2: breaks.append(Rect2(lo - 1.0, at - 1.0, 2.0, 2.0))
			_: breaks.append(Rect2(hi - 1.0, at - 1.0, 2.0, 2.0))
	var s3 := Vector3(1.0, 1.9, 1.25)
	_line(L, Vector2(lo, lo), Vector2(hi, lo), "village/wall_straight", 2.0, s3, breaks)
	_line(L, Vector2(lo, hi), Vector2(hi, hi), "village/wall_straight", 2.0, s3, breaks)
	_line(L, Vector2(lo, lo), Vector2(lo, hi), "village/wall_straight", 2.0, s3, breaks)
	_line(L, Vector2(hi, lo), Vector2(hi, hi), "village/wall_straight", 2.0, s3, breaks)
	# 네 모서리 기둥 · 문 옆 횃불
	for c: Vector2 in [Vector2(lo, lo), Vector2(hi, lo), Vector2(lo, hi), Vector2(hi, hi)]:
		var p := _w(L, c.x, c.y)
		_put("dungeon/pillar", p, 0.75, 0.0)
		_block_disc(p, 0.7, true)
	for gp: Vector2 in [Vector2(16.0, lo - 1.2), Vector2(24.0, hi + 1.2)]:
		_torch(_w(L, gp.x, gp.y))
	# 안뜰 돌무더기
	for i in 4:
		var rp := _w(L, randf_range(13.0, 27.0), randf_range(13.0, 27.0))
		if _free_disc(rp, 1.4) and rp.distance_to(_w(L, H, H)) > 4.0:
			_put("dungeon/rubble_half", rp, 0.7, randf() * TAU)
			_block_disc(rp, 0.6)
	_landmark(L, Vector2(H, 14.0))

## 버려진 묘지: 24×20m 울타리 안에 묘비 줄 · 오른쪽 위에 지하 묘실. 가운데 십자 통로
func _k_grave(L: Dictionary) -> void:
	# 야영지 · 상자 자리부터 비워 둔다 (지형물이 덮지 않게)
	_camp(L, Vector2(H + 3.5, H + 3.5), true)
	_camp(L, Vector2(5.0, 34.0), false)
	_chest_cands(L, [Vector2(23.5, 13.5), Vector2(12.5, 26.5), Vector2(35.0, 5.5)])
	var gaps := [Rect2(16.5, 7.0, 7.0, 3.0), Rect2(16.5, 29.0, 7.0, 3.0), Rect2(7.0, 16.5, 3.0, 7.0), Rect2(30.0, 16.5, 3.0, 7.0)]
	var s3 := Vector3(0.5, 0.75, 0.5)
	_line(L, Vector2(8.0, 8.5), Vector2(32.0, 8.5), "grave/fence", 2.0, s3, gaps, 0.45)
	_line(L, Vector2(8.0, 30.5), Vector2(32.0, 30.5), "grave/fence", 2.0, s3, gaps, 0.45)
	_line(L, Vector2(8.5, 8.0), Vector2(8.5, 32.0), "grave/fence", 2.0, s3, gaps, 0.45)
	_line(L, Vector2(31.5, 8.0), Vector2(31.5, 32.0), "grave/fence", 2.0, s3, gaps, 0.45)
	# 지하 묘실 (오른쪽 위, 북쪽 길목 옆)
	var cp := _w(L, 27.0, 14.5)
	var cw := _wd(L, 0, 1)
	_put("grave/crypt", cp, 0.5, atan2(cw.x, cw.z))
	_block_disc(cp, 2.1, true)
	# 묘비 줄: 십자 통로(가운데 6m)와 묘실 둘레는 비운다
	for lz in range(11, 30, 3):
		for lx in range(11, 30, 3):
			if absf(float(lx) - H) < 3.5 or absf(float(lz) - H) < 3.5:
				continue
			var gp := _w(L, float(lx) + randf_range(-0.3, 0.3), float(lz) + randf_range(-0.3, 0.3))
			if gp.distance_to(cp) < 4.0 or not _free_disc(gp, 0.6) or randf() < 0.2:
				continue
			var gk: String = ["grave/gravestone", "grave/grave_A", "grave/grave_B", "grave/gravemarker_A"][randi() % 4]
			_put(gk, gp, 0.68, atan2(cw.x, cw.z) + randf_range(-0.2, 0.2))
			_block_disc(gp, 0.45)
	for i in 10:
		var tp := _w(L, randf_range(3.0, 37.0), randf_range(3.0, 37.0))
		if _free_disc(tp, 1.2):
			_dead_tree(tp)
	# 묘지 등불 · 해골 장식
	for i in 6:
		var dp := _w(L, randf_range(10.0, 30.0), randf_range(10.0, 30.0))
		if _free_disc(dp, 0.8):
			_put(["grave/candle_triple", "grave/skull_candle", "grave/pumpkin_orange", "grave/bone_A"][randi() % 4], dp, 0.6, randf() * TAU)
	_torch(_w(L, 24.0, 18.0))
	_landmark(L, Vector2(27.0, 11.0))

## 검은 숲: 빽빽한 소나무 숲 한가운데 빈터(반경 8m)에 천막 야영지
func _k_forest(L: Dictionary) -> void:
	# 야영지 · 상자 자리부터 비워 둔다 (지형물이 덮지 않게)
	_camp(L, Vector2(H, H), true)
	_camp(L, Vector2(31.0, 31.0), false)
	_chest_cands(L, [Vector2(8.0, 8.0), Vector2(31.0, 9.0), Vector2(9.0, 31.5)])
	var c := _w(L, H, H)
	_reserve_disc(c, 8.0)
	for i in 260:
		var tp := _w(L, randf_range(1.5, 38.5), randf_range(1.5, 38.5))
		if _free_disc(tp, 1.25):
			_tree(tp, randf() < 0.7)
	# 천막 두 채
	for a: float in [0.6, 2.4]:
		var tp2 := c + Vector3(sin(a), 0, cos(a)) * 5.5
		_put("village/tent", tp2, 3.4, a + PI)
		_block_disc(tp2, 0.9, true)
	_landmark(L, Vector2(H, 13.5))

## 불탄 마을 터: 무너진 집 4채가 네 귀퉁이에, 가운데 우물. 상자 · 통이 흩어져 있다
func _k_hamlet(L: Dictionary) -> void:
	# 야영지 · 상자 자리부터 비워 둔다 (지형물이 덮지 않게)
	_camp(L, Vector2(H + 4.0, H + 4.0), true)
	_camp(L, Vector2(7.0, H), false)
	_chest_cands(L, [Vector2(13.5, 13.0), Vector2(26.5, 27.0), Vector2(27.0, 13.0)])
	for hp: Vector2 in [Vector2(10.5, 10.5), Vector2(29.5, 10.5), Vector2(10.5, 29.5), Vector2(29.5, 29.5)]:
		var p := _w(L, hp.x, hp.y)
		_put("village/building_destroyed", p, 3.0, randf_range(0, TAU))
		_block_disc(p, 2.0, true)
	var wp := _w(L, H, H)
	_put("village/building_well_blue", wp, 3.0, 0.0)
	_block_disc(wp, 0.9, true)
	# 부서진 울타리 · 짐
	for i in 10:
		var bp := _w(L, randf_range(4.0, 36.0), randf_range(4.0, 36.0))
		if not _free_disc(bp, 1.0):
			continue
		var k: String = ["village/crate_A_big", "village/crate_B_big", "village/barrel", "village/sack", "village/wheelbarrow", "village/resource_lumber"][randi() % 6]
		_put(k, bp, 3.6, randf() * TAU)
		_block_disc(bp, 0.5)
	for i in 4:
		var fp := _w(L, randf_range(5.0, 35.0), randf_range(5.0, 35.0))
		if _free_disc(fp, 1.8):
			_put("village/fence_wood_straight", fp, 3.0, randf() * TAU)
			_block_disc(fp, 0.5)
	_torch(_w(L, H + 2.5, H - 2.5))
	_landmark(L, Vector2(H, H - 3.0))

func _landmark(L: Dictionary, lp: Vector2) -> void:
	var nm: String = KIND_NAMES[String(L["kind"])]
	chunk_titles.append(nm)
	add_label(_w(L, lp.x, lp.y) + Vector3(0, 3.4, 0), nm, Color(0.92, 0.86, 0.7))

func _torch(p: Vector3) -> void:
	_put("dungeon/torch_lit", p + Vector3(0, 0.4, 0), 0.75, 0.0)
	var l := OmniLight3D.new()
	l.light_color = FIRE_COLOR
	l.light_energy = 1.1
	l.omni_range = 6.0
	put(l, p + Vector3(0, 1.6, 0))
	torches.append(p)

func _camp(L: Dictionary, lp: Vector2, main_camp: bool) -> void:
	var p := _w(L, lp.x, lp.y)
	_reserve_disc(p, 3.6)
	for x in range(int(p.x) - 4, int(p.x) + 5):
		for z in range(int(p.z) - 4, int(p.z) + 5):
			if x >= B and z >= B and x < B + 2 * C and z < B + 2 * C and Vector2(x + 0.5 - p.x, z + 0.5 - p.z).length() <= 3.6:
				set_block(x, z, false)
	camps.append({"pos": p, "kind": L["kind"], "main": main_camp, "chunk": L["i"]})

func _chest_cands(L: Dictionary, lps: Array) -> void:
	for lp: Vector2 in lps:
		var p := _w(L, lp.x, lp.y)
		p = Vector3(floorf(p.x) + 0.5, 0, floorf(p.z) + 0.5)
		_reserve_disc(p, 1.6)
		for x in range(int(p.x) - 1, int(p.x) + 2):
			for z in range(int(p.z) - 1, int(p.z) + 2):
				set_block(x, z, false)
		chest_cands.append({"pos": p, "chunk": L["i"]})

## 조각마다 남은 자리에 나무 무리 · 바위를 흩뿌린다 (매판 달라진다)
func _scatter(L: Dictionary) -> void:
	var kind := String(L["kind"])
	var clusters := 4 if kind == "forest" else (9 if kind == "fort" else 6)
	for i in clusters:
		var c := _w(L, randf_range(2.0, 38.0), randf_range(2.0, 38.0))
		if not _free_disc(c, 2.4) or c.distance_to(spawn) < 7.0:
			continue
		for k in randi_range(2, 4):
			var tp := c + Vector3(randf_range(-2.2, 2.2), 0, randf_range(-2.2, 2.2))
			if _free_disc(tp, 1.0):
				if kind == "grave":
					_dead_tree(tp)
				else:
					_tree(tp, randf() < 0.6)
	for i in (5 if kind == "forest" else 8):
		var rp := _w(L, randf_range(2.0, 38.0), randf_range(2.0, 38.0))
		if _free_disc(rp, 1.2) and rp.distance_to(spawn) > 4.0:
			_rock(rp, randf_range(0.8, 1.5))

## 시작 자리에서 탈출 후보 · 상자 · 야영지까지 모두 걸어서 갈 수 있는지 확인. 막힌 곳이 있으면 길을 뚫는다
func _check_paths() -> void:
	var keys: Array = []
	for r: Dictionary in road_ends:
		keys.append(r["pos"])
	for c: Dictionary in camps:
		keys.append(c["pos"])
	for c2: Dictionary in chest_cands:
		keys.append(c2["pos"] + Vector3(0.0, 0, 1.0))
	for guard in 6:
		var reach := _flood(spawn)
		var bad := false
		for k: Vector3 in keys:
			var ci := _ci(int(k.x), int(k.z))
			if reach[ci] == 0:
				bad = true
				_carve(k, reach)
				break
		if not bad:
			return

func _flood(from: Vector3) -> PackedByteArray:
	var seen2 := PackedByteArray()
	seen2.resize(gw * gh)
	seen2.fill(0)
	var q := PackedInt32Array([_ci(int(from.x), int(from.z))])
	seen2[q[0]] = 1
	var h := 0
	while h < q.size():
		var c := q[h]
		h += 1
		var x := c % gw
		var z := c / gw
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx := x + d.x
			var nz := z + d.y
			if nx < 0 or nz < 0 or nx >= gw or nz >= gh:
				continue
			var ni := _ci(nx, nz)
			if seen2[ni] == 0 and not is_blocked(nx, nz):
				seen2[ni] = 1
				q.append(ni)
	return seen2

## 갈 수 없는 자리에서 가장 가까운 「갈 수 있는 칸」까지 폭 2칸으로 뚫는다
func _carve(k: Vector3, reach: PackedByteArray) -> void:
	var best := Vector3.INF
	var bd := INF
	for z in range(B, B + 2 * C):
		for x in range(B, B + 2 * C):
			if reach[_ci(x, z)] != 0:
				var d := Vector2(x + 0.5 - k.x, z + 0.5 - k.z).length()
				if d < bd:
					bd = d
					best = Vector3(x + 0.5, 0, z + 0.5)
	if best == Vector3.INF:
		return
	var steps := int(ceil(bd * 2.0)) + 1
	for i in steps + 1:
		var p := k.lerp(best, float(i) / float(steps))
		for dz in range(-1, 1):
			for dx in range(-1, 1):
				var x := int(p.x) + dx
				var z := int(p.z) + dz
				if x >= B and z >= B and x < B + 2 * C and z < B + 2 * C and is_blocked(x, z):
					set_block(x, z, false)
					carved += 1

# ───────── 바닥 · 테두리 ─────────
func _ground() -> void:
	# 낙엽 섞인 들풀 바닥 한 장 (모형 수천 개 대신 판 하나라 가볍다)
	ground(Color(0.36, 0.32, 0.22), "earth")
	# 흙길 무늬: 길목 따라
	var paths := ["grave/path_A", "grave/path_B", "grave/path_C", "grave/path_D"]
	for L: Dictionary in layout:
		for side in 4:
			for k in range(1, 11, 2):
				var lp := [Vector2(H, float(k)), Vector2(H, C - float(k)), Vector2(float(k), H), Vector2(C - float(k), H)][side] as Vector2
				_put(paths[randi() % 4], _w(L, lp.x, lp.y) + Vector3(0, 0.035, 0), 1.0, PI * 0.5 * float(randi() % 4))

func _border_trees() -> void:
	var lo := float(B)
	var hi := float(B + 2 * C)
	var step := 2.3
	var t := lo
	while t <= hi:
		for row: float in [1.0, 3.2]:
			var j := randf_range(-0.5, 0.5)
			for p: Vector3 in [Vector3(t + j, 0, lo - row), Vector3(t + j, 0, hi + row), Vector3(lo - row, 0, t + j), Vector3(hi + row, 0, t + j)]:
				var k: String = ["grave/tree_pine_yellow_large", "grave/tree_pine_orange_large"][randi() % 2]
				_put(k, p, randf_range(0.45, 0.55), randf() * TAU)
		t += step

# ───────── 상자 · 야영지 ─────────
func _place_chests() -> void:
	var by_chunk := {}
	for c: Dictionary in chest_cands:
		var k: int = c["chunk"]
		if not by_chunk.has(k):
			by_chunk[k] = []
		(by_chunk[k] as Array).append(c)
	for k in by_chunk:
		var list: Array = by_chunk[k]
		list.shuffle()
		for c: Dictionary in list.slice(0, CHESTS_PER_CHUNK):
			var p: Vector3 = c["pos"]
			if p.distance_to(spawn) < 8.0:
				continue
			add_chest(p, roll_chest_tier())

func _place_camps() -> void:
	# 시작 자리에서 가장 먼 본진에 정예 대장
	var far_i := -1
	for i in camps.size():
		if bool(camps[i]["main"]) and (far_i < 0 or (camps[i]["pos"] as Vector3).distance_to(spawn) > (camps[far_i]["pos"] as Vector3).distance_to(spawn)):
			far_i = i
	var pack := 0
	for i in camps.size():
		var cp: Dictionary = camps[i]
		var p: Vector3 = cp["pos"]
		if p.distance_to(spawn) < 14.0:
			continue   # 시작하자마자 붙는 일이 없게
		var big := bool(cp["main"])
		if not big and randf() >= SMALL_CAMP_P:
			continue
		var roles: Array = ["goblin", "goblin_archer"]
		if big:
			roles = ["goblin", "goblin", "goblin_archer"]
			if String(cp["kind"]) == "fort" or String(cp["kind"]) == "hamlet":
				roles.append("goblin_shaman")
		# 모닥불
		_put("village/resource_lumber", p + Vector3(0, 0.02, 0), 3.2, randf() * TAU)
		_put("village/resource_lumber", p + Vector3(0, 0.05, 0), 3.2, randf() * TAU)
		set_block(int(p.x), int(p.z), true)
		var l := OmniLight3D.new()
		l.light_color = FIRE_COLOR
		l.light_energy = 1.5
		l.omni_range = 7.5
		put(l, p + Vector3(0, 1.1, 0))
		torches.append(p)
		for j in roles.size():
			var a := TAU * float(j) / float(roles.size()) + randf_range(-0.3, 0.3)
			var sp := p + Vector3(sin(a), 0, cos(a)) * 2.3
			if not can_stand(sp, 0.42):
				sp = p + Vector3(sin(a), 0, cos(a)) * 1.6
			if not can_stand(sp, 0.42):
				continue
			var elite := i == far_i and j == 0
			var m: Monster = main.spawn_monster(String(roles[j]), 1, sp, false, elite, true)
			if m is Goblin:
				(m as Goblin).pack_id = pack
				m.facing = Vector3(sin(a), 0, cos(a))
				m.rotation.y = a
				goblins_made += 1
		pack += 1
	_flush()   # 모닥불 장작
