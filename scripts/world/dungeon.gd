class_name DungeonZone
extends Zone
## 미궁. 들어갈 때마다 방 배치가 바뀐다.
## 층 구조: 탈출구로 나가거나, 「내려가는 길」로 갈림길(ForkZone)을 거쳐 다음 층으로 간다.
## 예전의 「5층마다 무덤지기 방」은 갈림길의 「?」 방(SpecialZone)으로 옮겼다.

var rooms: Array[Rect2i] = []
var stairs_pos := Vector3.ZERO
var boss_portal_made := false

func _dungeon_env() -> Dictionary:
	var c := {
		"bg": Color(0.1, 0.12, 0.17), "ambient": Color(0.8, 0.85, 1.0), "ambient_energy": 0.55,
		"sun": Color(0.8, 0.85, 1.0), "sun_energy": 0.3, "fog_density": 0.0,
	}
	if Game.has_mod("fog"):
		c["fog"] = Color(0.5, 0.55, 0.6)
		c["fog_density"] = 0.045
	if Game.has_mod("blackout"):
		c["ambient_energy"] = 0.38
	return c

func build() -> void:
	zone_id = "dungeon"
	is_dark = true
	title = "어둠의 미궁 · %d층" % Game.depth()
	env_cfg = _dungeon_env()
	_build_rooms()
	_build_meshes()
	# 안 가 본 곳은 지형조차 안 보이게 (출격 중에만)
	if Game.in_raid():
		var skip: Array = []
		for it: Dictionary in interactables:
			for nd in it.get("nodes", []):
				skip.append(nd)
		for ab: Dictionary in ambushes:
			for nd2 in ab["nodes"]:
				skip.append(nd2)
		build_fog(_wall_height(), skip)

## 벽 모형의 실제 높이 (어둠 기둥을 딱 그만큼만 세운다)
func _wall_height() -> float:
	var md := Zone.model_mesh("dungeon/wall.glb")
	if md.is_empty():
		return 0.6
	var a: AABB = (Transform3D(Basis().scaled(Vector3(0.25, 0.32, 1.0))) * (md[1] as Transform3D)) * (md[0] as Mesh).get_aabb()
	return a.position.y + a.size.y

func _center(r: Rect2i) -> Vector3:
	return Vector3(r.position.x + r.size.x * 0.5, 0, r.position.y + r.size.y * 0.5)

## 미궁 모양: 매번 정사각형이 아니라 세로로 길거나, 가로로 길거나, ㄱ자·ㄷ자처럼 비거나, 모래시계처럼 가운데가 좁다
## (넓이는 대략 비슷하게 맞춘다. 방은 「놓을 수 있는 곳」 안에만 놓는다)
const SHAPES := ["square", "tall", "wide", "ell", "cup", "hourglass", "tall", "wide"]
var shape := "square"
var _blocked_zones: Array[Rect2i] = []

static var force_shape := ""   # 점검용
func _pick_shape() -> void:
	shape = force_shape if force_shape != "" else String(SHAPES[randi() % SHAPES.size()])
	_blocked_zones.clear()
	match shape:
		"tall":
			init_grid(randi_range(84, 100), randi_range(190, 215), true)
		"wide":
			init_grid(randi_range(190, 215), randi_range(84, 100), true)
		"ell":
			init_grid(160, 160, true)
			# 네 귀퉁이 중 하나를 크게 비운다 (ㄱ·ㄴ자)
			var q := randi() % 4
			var hx := 0 if q % 2 == 0 else 80
			var hz := 0 if q < 2 else 80
			_blocked_zones.append(Rect2i(hx, hz, 80, 80))
		"cup":
			init_grid(170, 150, true)
			# 위쪽 가운데를 비운다 (ㄷ·U자)
			_blocked_zones.append(Rect2i(55, 0, 60, 95))
		"hourglass":
			init_grid(170, 170, true)
			# 가운데 양옆을 비워 허리를 좁힌다
			_blocked_zones.append(Rect2i(0, 62, 62, 46))
			_blocked_zones.append(Rect2i(108, 62, 62, 46))
		_:
			init_grid(randi_range(128, 148), randi_range(128, 148), true)

func _room_ok(r: Rect2i) -> bool:
	for bz in _blocked_zones:
		if r.grow(2).intersects(bz):
			return false
	return true

## 1층을 새 구조로 만드는 중인가 (Game.F1_REWORK)
func f1_new() -> bool:
	return Game.F1_REWORK and Game.depth() <= 1

func _build_rooms() -> void:
	if f1_new():
		_build_f1()
		return
	_pick_shape()   # 미궁 모양·크기
	rooms.clear()
	var want := 24
	for t in 4000:
		if rooms.size() >= want:
			break
		var w := randi_range(9, 17)
		var h := randi_range(8, 15)
		var r := Rect2i(randi_range(2, gw - w - 2), randi_range(2, gh - h - 2), w, h)
		var ok := _room_ok(r)
		for o in rooms:
			if r.grow(2).intersects(o):
				ok = false
				break
		if ok:
			rooms.append(r)
	for r in rooms:
		block_rect(r.position.x, r.position.y, r.end.x, r.end.y, false)
	# 가까운 방끼리 잇는다 (빈 구역을 가로지르는 긴 통로가 덜 생기게, 다음 방은 아직 안 이은 방 중 가장 가까운 곳)
	var linked: Array[Rect2i] = [rooms[0]]
	var rest: Array[Rect2i] = rooms.slice(1)
	while not rest.is_empty():
		var bi := 0
		var bj := 0
		var bd := INF
		for i in rest.size():
			for j in linked.size():
				var dd := _center(rest[i]).distance_squared_to(_center(linked[j]))
				if dd < bd:
					bd = dd
					bi = i
					bj = j
		_corridor(_center(linked[bj]), _center(rest[bi]))
		linked.append(rest[bi])
		rest.remove_at(bi)
	# 고리 몇 개: 막다른 길만 있지 않게
	for k in 3:
		var a := rooms[randi() % rooms.size()]
		var b := rooms[randi() % rooms.size()]
		if a != b and _center(a).distance_to(_center(b)) < 45.0:
			_corridor(_center(a), _center(b))
	_snap_walls()
	spawn = _center(rooms[0])
	# 내려가는 길: 시작 방에서 가장 먼 방 (탈출구·보물 방·무덤지기와 겹치지 않게 이 방은 따로 비워 둔다)
	var far := 1
	for i in range(1, rooms.size()):
		if _center(rooms[i]).distance_to(spawn) > _center(rooms[far]).distance_to(spawn):
			far = i
	stairs_pos = _center(rooms[far])
	add_descent(stairs_pos, "무덤지기의 관문" if Game.depth() == Game.GATE_FLOOR else "내려가는 길", "무덤지기의 관문으로 가기" if Game.depth() == Game.GATE_FLOOR else ("더 깊이 내려가기 (%d층으로)" % (Game.depth() + 1)), Callable(main, "ask_descend"))
	# 탈출구 2곳: 시작 방에서 가장 먼 쪽 하나 + 중간쯤 거리 하나 (찾기 너무 힘들지 않게)
	var order: Array = []
	for i in range(1, rooms.size()):
		if i != far:
			order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool: return _center(rooms[a]).distance_to(spawn) > _center(rooms[b]).distance_to(spawn))
	# 무덤지기(커다란 몹)는 넓은 방에서만, 일정 확률로 나온다
	var boss_room := -1
	var big_rooms: Array = []
	for bi: int in order:
		if rooms[bi].size.x >= 14 and rooms[bi].size.y >= 12:
			big_rooms.append(bi)
	if big_rooms.size() > 0 and Game.depth() > 1 and randf() < 0.4:   # (12-03) 1층에는 무덤지기 없음 (템이 거의 안 나오게)
		boss_room = big_rooms[0]   # 넓은 방 중 시작 방에서 가장 먼 곳
		order.erase(boss_room)
	elif Game.has_mod("boss") and order.size() > 2:
		# 「무덤지기의 기척」: 넓은 방이 없으면 가장 큰 방에라도 나온다
		var best: int = order[0]
		for bi2: int in order:
			if rooms[bi2].get_area() > rooms[best].get_area():
				best = bi2
		boss_room = best
		order.erase(boss_room)
	var exit_rooms := _pick_exit_rooms(order)
	for ei: int in exit_rooms:
		add_exit(_center(rooms[ei]) + Vector3(0.0, 0, 0.0))
	# 보물 방 2~3곳: 상자가 모여 있고 정예가 지킨다 (장비는 주로 여기서 얻는다)
	var cand2: Array = []
	for i in range(1, rooms.size()):
		if not exit_rooms.has(i) and i != boss_room and i != far:
			cand2.append(i)
	cand2.shuffle()
	# (12-02 23:17 팀장님 「1층에는 템이 거의 안 나오게」) 1층은 보물 방 1곳 · 상자 1개
	var first := Game.depth() <= 1
	for ti: int in cand2.slice(0, 1 if first else (6 if Game.has_mod("bounty") else 4)):   # 보물 방은 4곳(미궁이 넓어진 만큼), 방마다 상자 1~2개
		var r2: Rect2i = rooms[ti]
		# (12-02 버그) 방 모서리 한 칸 안쪽은 기둥 자리라 상자가 기둥과 겹쳤다 → 상자는 기둥 옆 칸에 놓는다
		# (12-02 18시) 기둥 바로 옆 칸이면 붙어 보여서 한 칸 더 띄운다 (기둥에서 2칸)
		var spots := [Vector3(r2.position.x + 3.5, 0, r2.position.y + 1.5), Vector3(r2.end.x - 3.5, 0, r2.position.y + 1.5), Vector3(r2.position.x + r2.size.x * 0.5, 0, r2.position.y + 1.5)]
		var n_ch := 1 if first else randi_range(1, 2)
		for ci in n_ch:
			var cp: Vector3 = spots[ci]
			cp = Vector3(floorf(cp.x) + 0.5, 0, floorf(cp.z) + 0.5)
			if can_stand(cp, 0.4):
				add_chest(cp, roll_chest_tier())
		add_label(_center(r2) + Vector3(0, 2.6, 0), "보물 방", Color(1.0, 0.86, 0.5))
		labels[labels.size() - 1]["dodge"] = true   # 내 캐릭터와 겹치면 숨는다 (hud)
		main.spawn_monster("skeleton" if randf() < 0.6 else "thief", floor_no + 1, _center(r2) + Vector3(0, 0, 1.0), false, true)
	if boss_room >= 0:
		var br: Rect2i = rooms[boss_room]
		add_chest(Vector3(br.position.x + 3.5, 0, br.position.y + 1.5), 2)
	if boss_room >= 0:
		main.spawn_monster("boss", floor_no, _center(rooms[boss_room]), false)
		Game.message.emit("미궁 깊은 곳에서 무덤지기의 기척이 느껴진다…", Color(1.0, 0.7, 0.6))
	# 방마다 벽 횃불 하나
	for r3 in rooms:
		if Game.has_mod("blackout"):
			if Zone.has_models():
				model("dungeon/torch_mounted", Vector3(r3.position.x + r3.size.x * 0.5, 0.4, r3.position.y + 0.4), 0.7)
			continue
		if Zone.has_models():
			model("dungeon/torch_lit", Vector3(r3.position.x + r3.size.x * 0.5, 0.4, r3.position.y + 0.4), 0.7)
			var tl := OmniLight3D.new()
			tl.light_color = Color(1.0, 0.7, 0.4)
			tl.light_energy = 1.1
			tl.omni_range = 6.0
			put(tl, Vector3(r3.position.x + r3.size.x * 0.5, 1.6, r3.position.y + 1.0))
			torches.append(Vector3(r3.position.x + r3.size.x * 0.5, 0, r3.position.y + 1.0))
	# 기둥·뼈 장식
	for r in rooms:
		if r.size.x >= 8 and r.size.y >= 7 and randf() < 0.7:
			for cx: int in [r.position.x + 1, r.end.x - 2]:
				for cz: int in [r.position.y + 1, r.end.y - 2]:
					# 상자·탈출구·내려가는 길 자리에는 기둥을 세우지 않는다 (겹침 방지)
					var pc := Vector3(cx + 0.5, 0, cz + 0.5)
					var taken := pc.distance_to(stairs_pos) < 1.5
					for it0: Dictionary in interactables:
						if (it0["pos"] as Vector3).distance_to(pc) < 0.9:
							taken = true
					if taken:
						continue
					set_block(cx, cz, true)
					if Zone.has_models():
						model("dungeon/pillar.glb".trim_suffix(".glb"), Vector3(cx + 0.5, 0, cz + 0.5), 0.55)
					else:
						put(Art.box(Vector3(0.8, 2.6, 0.8), Color(0.27, 0.28, 0.33)), Vector3(cx + 0.5, 1.3, cz + 0.5))
		for i in randi_range(1, 4):
			var bp := Vector3(randf_range(r.position.x + 1.0, r.end.x - 1.0), 0.05, randf_range(r.position.y + 1.0, r.end.y - 1.0))
			if Zone.has_models():
				model(["grave/bone_A", "grave/bone_B", "grave/skull", "grave/ribcage"][randi() % 4], bp, 0.45, randf() * 360.0)
			else:
				var bone := Art.box(Vector3(0.4, 0.07, 0.09), Color(0.75, 0.73, 0.66))
				bone.rotation.y = randf() * TAU
				put(bone, bp)
	# 균열 (보물 공간)
	if rooms.size() > 2 and randf() < 0.4:
		var cand: Array = []
		for i in range(1, rooms.size()):
			if i != far:
				cand.append(i)
		var rr: Rect2i = rooms[cand[randi() % cand.size()]]
		var rp := _center(rr) + Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5))
		if can_stand(rp, 0.45):
			_make_rift(rp)
	_place_hazards(exit_rooms + [far])
	_place_terrain(exit_rooms + [far])
	_place_lurkers()
	# 몬스터
	for i in range(1, rooms.size()):
		var r: Rect2i = rooms[i]
		var n := randi_range(2, 3) + (1 if base_level() >= 3 else 0)
		if Game.has_mod("quiet"):
			n = randi_range(0, 2)
		for k in n:
			var mp := Vector3(randf_range(r.position.x + 1.0, r.end.x - 1.0), 0, randf_range(r.position.y + 1.0, r.end.y - 1.0))
			if not can_stand(mp, 0.45) or mp.distance_to(stairs_pos) < 3.0:
				continue
			main.spawn_monster(_pick_type(), floor_no, mp, false)
	_place_spider(exit_rooms + [far, boss_room])

## 강철 거미 (12-02 팀장님): 3층부터 넓은 방 하나를 지킨다 — 3층 30% / 4층 50% / 5층부터 70%, 층당 최대 1마리
var spider_room := -1
func _place_spider(skip_rooms: Array) -> void:
	var dp := Game.depth()
	if dp < 3 or randf() >= [0.3, 0.5, 0.7][clampi(dp - 3, 0, 2)]:
		return
	var best := -1
	for i in range(1, rooms.size()):
		if skip_rooms.has(i) or rooms[i].size.x < 11 or rooms[i].size.y < 9:
			continue
		if best < 0 or rooms[i].get_area() > rooms[best].get_area():
			best = i
	if best < 0:
		return
	var c := _center(rooms[best])
	for tries in 20:
		var sp := c + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)) if tries > 0 else c
		if can_stand(sp, 1.0):
			main.spawn_monster("spider", floor_no, sp, false)
			spider_room = best
			Game.message.emit("어디선가 쇠다리가 바닥을 긁는 소리가 들린다…", Color(1.0, 0.7, 0.55))
			return

func _pick_type() -> String:
	var x := randf()
	if f1_new():
		return "goblin" if x < 0.55 else ("goblin_archer" if x < 0.85 else "goblin_shaman")
	# 몬스터 구성·수는 맵 기본 레벨로만 정한다. 층이 깊어지는 만큼의 어려움은 「층 배율」 하나로만 올린다
	var bl := base_level()
	if bl <= 1:
		return "rat" if x < 0.45 else ("skeleton" if x < 0.85 else "archer")
	if bl == 2:
		return "skeleton" if x < 0.4 else ("rat" if x < 0.6 else ("thief" if x < 0.8 else "archer"))
	return "skeleton" if x < 0.4 else ("thief" if x < 0.7 else ("archer" if x < 0.9 else "rat"))

## 맵 기본 레벨 (층이 깊어져 오른 만큼을 뺀 값)
func base_level() -> int:
	return floor_no - (Game.depth() - 1)

func _in_room(x: int, z: int) -> bool:
	for r in rooms:
		if r.grow(1).has_point(Vector2i(x, z)):
			return true
	return false

func _free_spot(p: Vector3) -> bool:
	if not can_stand(p, 0.45) or p.distance_to(spawn) < 7.0:
		return false
	for it: Dictionary in interactables:
		if (it["pos"] as Vector3).distance_to(p) < 3.0:
			return false
	for tr: Trap in traps:
		if tr.position.distance_to(p) < 2.2:
			return false
	return true

## 잠복꾼 자리 찾기: 다가오는 쪽(back)에서는 벽에 가려 안 보이고, 모퉁이(corner)에 서면 바로 보이는 자리
func _lurk_ok(spot: Vector3, corner: Vector3, back: Vector3) -> bool:
	if not can_stand(spot, 0.45) or not can_stand(back, 0.3) or not can_stand(corner, 0.3):
		return false
	if spot.distance_to(spawn) < 14.0 or spot.distance_to(stairs_pos) < 4.0:
		return false
	for it: Dictionary in interactables:
		if (it["pos"] as Vector3).distance_to(spot) < 4.0:
			return false
	for m in monsters:
		if (m as Monster).position.distance_to(spot) < 2.5:
			return false
	return not line_clear(back, spot, 0.05) and line_clear(corner, spot, 0.2)

func _cell(x: float, z: float) -> Vector3:
	return Vector3(floorf(x) + 0.5, 0, floorf(z) + 0.5)

## 모퉁이 잠복꾼 놓기: 복도가 꺾이는 곳 너머, 방 문 옆 사각
func _place_lurkers() -> void:
	var want := 8
	if Game.has_mod("traps"):
		want += 4
	if Game.has_mod("quiet"):
		want /= 2
	var cands: Array = []   # [자리, 바라볼 쪽]
	for tr: Array in turns:
		var ax: int = tr[0]
		var az: int = tr[1]
		var bx: int = tr[2]
		var bz: int = tr[3]
		var sx := signi(bx - ax)
		var sz := signi(bz - az)
		var corner := _cell(bx + 0.5 + 0.5, az + 0.5 + 0.5)
		# 가로로 오다가 꺾여 세로로 가는 길: 세로 쪽 2~3칸 안에 숨는다
		cands.append([_cell(bx + 0.5 + 0.5 * float(randi() % 2), az + 1 + sz * randi_range(3, 4)), Vector3(0, 0, -sz), corner, _cell(bx + 1 - sx * 6, az + 1)])
		# 반대로, 세로에서 와서 가로로 가는 쪽 (꺾이기 전 가로 복도 안쪽)
		cands.append([_cell(bx + 1 - sx * randi_range(3, 4), az + 0.5 + 0.5 * float(randi() % 2)), Vector3(sx, 0, 0), corner, _cell(bx + 1, az + 1 + sz * 6)])
	# 방 문 옆: 문(방 바로 바깥의 열린 칸)으로 들어오는 사람 옆 벽에 붙어 있다
	for r in rooms:
		for side in 4:
			var door := Vector2i(-1, -1)
			var cnt := 0
			var side_len := r.size.x if side < 2 else r.size.y
			for i in side_len:
				var c := Vector2i(r.position.x + i, r.position.y - 1) if side == 0 else (Vector2i(r.position.x + i, r.end.y) if side == 1 else (Vector2i(r.position.x - 1, r.position.y + i) if side == 2 else Vector2i(r.end.x, r.position.y + i)))
				if not is_blocked(c.x, c.y):
					cnt += 1
					door = c
			if cnt == 0 or cnt > 3:
				continue
			var inward := [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)][side] as Vector2i
			var along := Vector2i(1, 0) if side < 2 else Vector2i(0, 1)
			var sgn := 1 if randf() < 0.5 else -1
			var sp := door + inward * 1 + along * sgn * (2 + cnt)
			var dc := Vector3(door.x + 0.5, 0, door.y + 0.5)
			cands.append([Vector3(sp.x + 0.5, 0, sp.y + 0.5), Vector3(-along.x * sgn, 0, -along.y * sgn), dc + Vector3(inward.x, 0, inward.y), dc - Vector3(inward.x, 0, inward.y) * 4.0])
	cands.shuffle()
	var made := 0
	for c: Array in cands:
		if made >= want:
			break
		if not _lurk_ok(c[0], c[2], c[3]):
			continue
		var types := ["skeleton", "thief"] if base_level() >= 2 else ["skeleton", "rat"]
		var m: Monster = main.spawn_monster(types[randi() % types.size()], floor_no, c[0], false)
		m.make_lurker(c[1])
		made += 1
	lurker_count = made

var lurker_count := 0

## 함정과 매복 지점 놓기
# ───────── 지형 놓기 (12-02 팀장님): 덤불 · 얕은 물 · 흐르는 물 ─────────
## 덤불: 방의 40%에 덩어리 1~2개(3~8칸) / 얕은 물: 방의 30%에 웅덩이(6~14칸)
## (12-02 팀장님) 덤불 덩어리마다 10% 확률로 상자가 숨어 있고, 20% 확률로 몬스터 1~2마리가 숨어 있다 (들어서면 덮친다)
const BUSH_CHEST_P := 0.10
const BUSH_MON_P := 0.20
var bush_chests := 0
var bush_mons := 0
## 흐르는 물: 층마다 1줄(2층 50%, 3층부터 100%), 방 1~2개를 폭 2칸으로 가로지른다
var terrain_count := {"bush": 0, "shallow": 0, "stream": 0, "swamp": 0}
## 늪 (12-02 팀장님): 방(가로 10 × 세로 9칸 이상)의 20%에 1덩어리, 층당 최대 4개. 한 덩어리 12~20칸, 폭 3칸 이상 (작은 늪은 안 만든다)
const SWAMP_P := 0.2
const SWAMP_MAX := 4
const SWAMP_CELLS := Vector2i(12, 20)
var swamp_sizes: Array = []

## 뭉친 덩어리: 이미 채운 칸과 많이 맞닿은 칸부터 번져서 길쭉한 줄이 아니라 웅덩이 모양이 된다.
## n칸을 못 채우거나 폭이 3칸이 안 되면 빈 배열 (작은 늪은 만들지 않는다)
func _swamp_blob(r: Rect2i, n: int, min_n: int) -> Array:
	for tries in 10:
		var s := Vector2i(randi_range(r.position.x + 2, r.end.x - 3), randi_range(r.position.y + 2, r.end.y - 3))
		if not _terrain_free(s.x, s.y):
			continue
		var out: Array = [s]
		var guard := 0
		while out.size() < n and guard < 60:
			guard += 1
			# 테두리 후보와, 후보마다 맞닿은 채운 칸 수
			var best: Array = []
			var best_n := 0
			for b: Vector2i in out:
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nb: Vector2i = b + d
					if out.has(nb) or nb.x <= r.position.x or nb.y <= r.position.y or nb.x >= r.end.x - 1 or nb.y >= r.end.y - 1 or not _terrain_free(nb.x, nb.y):
						continue
					var touch := 0
					for d2: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
						if out.has(nb + d2):
							touch += 1
					if touch > best_n:
						best_n = touch
						best = [nb]
					elif touch == best_n and not best.has(nb):
						best.append(nb)
			if best.is_empty():
				break
			out.append(best[randi() % best.size()])
		if out.size() < min_n:
			continue
		var lo := Vector2i(9999, 9999)
		var hi := Vector2i(-1, -1)
		for c: Vector2i in out:
			lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
			hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
		if hi.x - lo.x + 1 >= 3 and hi.y - lo.y + 1 >= 3:
			return out
	return []

func _terrain_free(x: int, zc: int) -> bool:
	if is_blocked(x, zc) or (not terrain.is_empty() and terrain[zc * gw + x] != 0):
		return false
	var c := Vector3(x + 0.5, 0, zc + 0.5)
	if c.distance_to(spawn) < 4.0 or c.distance_to(stairs_pos) < 2.5:
		return false
	for tr: Trap in traps:
		if tr.position.distance_to(c) < 1.6:
			return false
	for it: Dictionary in interactables:
		if (it["pos"] as Vector3).distance_to(c) < 2.2:
			return false
	for ab: Dictionary in ambushes:
		if (ab["pos"] as Vector3).distance_to(c) < 1.6:
			return false
	return true

## 방 안에서 한 칸씩 번져 나가는 덩어리
func _terrain_blob(r: Rect2i, n: int) -> Array:
	var out: Array = []
	for tries in 12:
		var s := Vector2i(randi_range(r.position.x + 1, r.end.x - 2), randi_range(r.position.y + 1, r.end.y - 2))
		if not _terrain_free(s.x, s.y):
			continue
		out = [s]
		var guard := 0
		while out.size() < n and guard < 200:
			guard += 1
			var b: Vector2i = out[randi() % out.size()]
			var nb: Vector2i = b + [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)][randi() % 4]
			if out.has(nb) or not r.has_point(nb) or not _terrain_free(nb.x, nb.y):
				continue
			out.append(nb)
		if out.size() >= 3:
			return out
	return []

func _place_terrain(skip_rooms: Array) -> void:
	_terrain_ready()
	var ids: Array = []
	for i in range(1, rooms.size()):
		if not skip_rooms.has(i):
			ids.append(i)
	ids.shuffle()
	# 흐르는 물
	var d := Game.depth()
	if d >= 2 and (d >= 3 or randf() < 0.5):
		var made := 0
		var want := 1 + (1 if randf() < 0.5 else 0)
		for ri: int in ids:
			if made >= want:
				break
			var r: Rect2i = rooms[ri]
			if r.size.x < 8 or r.size.y < 7:
				continue
			var along_x := r.size.x >= r.size.y
			var sgn := 1.0 if randf() < 0.5 else -1.0
			var flow := Vector3(sgn, 0, 0) if along_x else Vector3(0, 0, sgn)
			var off := randi_range(2, (r.size.y if along_x else r.size.x) - 4)
			var cnt := 0
			for a in (r.size.x if along_x else r.size.y):
				for w in 2:
					var x := (r.position.x + a) if along_x else (r.position.x + off + w)
					var zc := (r.position.y + off + w) if along_x else (r.position.y + a)
					if _terrain_free(x, zc):
						set_terrain(x, zc, T_STREAM, flow)
						cnt += 1
			if cnt >= 6:
				made += 1
				terrain_count["stream"] += 1
	# 얕은 물 · 덤불
	for ri: int in ids:
		var r: Rect2i = rooms[ri]
		# 늪: 넓은 방에만. 늪이 생긴 방에는 물웅덩이를 만들지 않는다
		var swamped := false
		if terrain_count["swamp"] < SWAMP_MAX and r.size.x >= 10 and r.size.y >= 9 and randf() < SWAMP_P:
			var sc := _swamp_blob(r, randi_range(SWAMP_CELLS.x, SWAMP_CELLS.y), SWAMP_CELLS.x)
			if not sc.is_empty():
				for c: Vector2i in sc:
					set_terrain(c.x, c.y, T_SWAMP)
				terrain_count["swamp"] += 1
				swamp_sizes.append(sc.size())
				swamped = true
		if not swamped and randf() < 0.3:
			for c: Vector2i in _terrain_blob(r, randi_range(6, 14)):
				set_terrain(c.x, c.y, T_SHALLOW)
				terrain_count["shallow"] += 1
		if randf() < 0.4:
			for k in randi_range(1, 2):
				var cells := _terrain_blob(r, randi_range(3, 8))
				if cells.is_empty():
					continue
				bush_n += 1
				for c: Vector2i in cells:
					set_terrain(c.x, c.y, T_BUSH, Vector3.ZERO, bush_n)
				terrain_count["bush"] += 1
				_bush_secrets(cells, bush_n)
	finish_terrain()

## 덤불 속 비밀: 숨은 상자(10%) · 숨은 몬스터(20%, 1~2마리). 둘 다 나올 수도 있다
func _bush_secrets(cells: Array, bid: int) -> void:
	var free: Array = cells.duplicate()
	free.shuffle()
	if Game.depth() > 1 and randf() < BUSH_CHEST_P and not free.is_empty():   # 1층은 숨은 상자 없음 (12-02 23:17)
		var cc: Vector2i = free.pop_back()
		add_chest(Vector3(cc.x + 0.5, 0, cc.y + 0.5), roll_chest_tier())
		interactables[interactables.size() - 1]["bush"] = bid   # 그 덤불에 들어가거나 바로 옆에 와야 보인다
		bush_chests += 1
	if randf() < BUSH_MON_P:
		for k in randi_range(1, 2):
			if free.is_empty():
				break
			var mc: Vector2i = free.pop_back()
			var m: Monster = main.spawn_monster(_pick_type(), floor_no, Vector3(mc.x + 0.5, 0, mc.y + 0.5), false)
			m.bush_hide = true
			bush_mons += 1

func _place_hazards(skip_rooms: Array) -> void:
	var many := Game.has_mod("traps")
	# (12-02 팀장님) 층이 깊을수록 함정이 늘어난다 — 1층 17 → 2층 21 → 3층 24 → 4층부터 26 (예전엔 1층부터 26)
	var ti := clampi(Game.depth(), 1, 4) - 1
	var trap_n: int = [17, 21, 24, 26][ti] * (2 if many else 1)
	# 통로 함정은 「칸 수」로 센다: 가시 줄(2칸)만 나오는 낮은 층에서 함정이 덜 줄어 보이던 것을 막는다 (지금 평균 1.45칸/개)
	var trap_tiles := roundi(float(trap_n) * 1.45)
	var room_p: float = [0.40, 0.50, 0.55, 0.60][ti]
	if many:
		room_p = minf(0.95, room_p + 0.35)
	var amb_n: int = ([4, 5, 6, 7][ti] * (2 if many else 1)) / (2 if Game.has_mod("quiet") else 1)
	if f1_new():
		amb_n = 0   # (12-04) 새 1층: 매복 없음 (고블린 소수 정예만)   # 매복(금 간 바닥)은 가끔만
	# 함정 종류도 층마다 열린다: 1층 가시·독 웅덩이 / 2층 + 독침·경보 문양 / 3층부터 + 불구멍·폭발 통
	var kinds: Array = ["spike", "poison"]
	if ti >= 1:
		kinds += ["dart", "alarm"]
	if ti >= 2:
		kinds += ["flame", "barrel"]
	# 독가스: 방 여러 곳에 가스 분출구
	if Game.has_mod("gas"):
		var gas_rooms: Array = range(1, rooms.size())
		gas_rooms.shuffle()
		for gi: int in gas_rooms.slice(0, mini(9, gas_rooms.size())):
			if skip_rooms.has(gi):
				continue
			var gr: Rect2i = rooms[gi]
			var gp := Vector3(float(gr.position.x + gr.size.x / 2) + 0.5, 0, float(gr.position.y + gr.size.y / 2) + 0.5)
			for tries in 6:
				if _free_spot(gp):
					add_trap("gas", gp)
					break
				gp += Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))
				gp = Vector3(floorf(gp.x) + 0.5, 0, floorf(gp.z) + 0.5)
	# 황혼의 안개: 방에 미리 깔지 않는다 — 미궁을 돌아다니는 동안 아무 데나 갑자기 피어오른다 (main.gd 「황혼의 안개」)
	# 방 안: 독 웅덩이·경보 문양·폭발 통·가시·불구멍
	for i in range(1, rooms.size()):
		if skip_rooms.has(i) or randf() > room_p:
			continue
		var r: Rect2i = rooms[i]
		for k in randi_range(1, 3):
			var p := Vector3(float(randi_range(r.position.x + 1, r.end.x - 2)) + 0.5, 0, float(randi_range(r.position.y + 1, r.end.y - 2)) + 0.5)
			if not _free_spot(p):
				continue
			var rk := _pick_kind({"poison": 0.25, "alarm": 0.17, "barrel": 0.25, "spike": 0.18, "flame": 0.15}, kinds)
			if rk == "poison":
				add_trap("poison", p)
			elif rk == "alarm":
				add_trap("alarm", p)
			elif rk == "barrel":
				add_trap("barrel", p)
				if randf() < 0.5 and _free_spot(p + Vector3(1, 0, 0)):
					add_trap("barrel", p + Vector3(1, 0, 0))
			elif rk == "spike":
				add_trap("spike", p)
				if _free_spot(p + Vector3(1, 0, 0)):
					add_trap("spike", p + Vector3(1, 0, 0))
			else:
				var a := float(randi() % 4) * PI * 0.5
				add_trap("flame", p, Vector3(sin(a), 0, cos(a)))
	# 통로: 가시 줄·독침 발판·불구멍, 그리고 매복 지점
	var made := 0
	var amb := 0
	for t in 2600:
		if made >= trap_tiles and amb >= amb_n:
			break
		var x2 := randi_range(2, gw - 3)
		var z2 := randi_range(2, gh - 3)
		if is_blocked(x2, z2) or _in_room(x2, z2):
			continue
		var p2 := Vector3(x2 + 0.5, 0, z2 + 0.5)
		if not _free_spot(p2):
			continue
		# 통로 방향: 양옆이 뚫린 쪽
		var along := Vector3(1, 0, 0) if (not is_blocked(x2 - 1, z2) and not is_blocked(x2 + 1, z2)) else Vector3(0, 0, 1)
		if amb < amb_n and randf() < 0.4:
			add_ambush(p2, randi_range(2, 3))
			amb += 1
			continue
		if made >= trap_tiles:
			continue
		var before_n := traps.size()
		var ck := _pick_kind({"spike": 0.45, "dart": 0.30, "flame": 0.25}, kinds)
		if ck == "spike":
			# 통로 폭(2칸)을 다 막는 가시 줄: 솟는 박자를 보고 지나가야 한다
			var side := Vector3(along.z, 0, along.x)
			add_trap("spike", p2)
			if can_stand(p2 + side, 0.3) and not is_blocked(int(p2.x + side.x), int(p2.z + side.z)):
				add_trap("spike", p2 + side)
			elif can_stand(p2 - side, 0.3):
				add_trap("spike", p2 - side)
		elif ck == "dart":
			add_trap("dart", p2, along if randf() < 0.5 else -along)
		else:
			add_trap("flame", p2, along if randf() < 0.5 else -along)
		made += traps.size() - before_n   # 칸 수로 센다 (가시 줄은 2칸)

## 가중치 표에서 지금 층에 열린 종류만 골라 하나를 뽑는다
func _pick_kind(w: Dictionary, allowed: Array) -> String:
	var tot := 0.0
	for k: String in w:
		if allowed.has(k):
			tot += float(w[k])
	var r := randf() * tot
	for k: String in w:
		if not allowed.has(k):
			continue
		r -= float(w[k])
		if r <= 0.0:
			return k
	return String(allowed[0])

var turns: Array = []   # 복도 꺾이는 곳 {ax, az, bx, bz}

func _corridor(a: Vector3, b: Vector3) -> void:
	var ax := int(a.x)
	var az := int(a.z)
	var bx := int(b.x)
	var bz := int(b.z)
	if ax != bx and az != bz:
		turns.append([ax, az, bx, bz])
	for x in range(mini(ax, bx), maxi(ax, bx) + 2):
		set_block(x, az, false)
		set_block(x, az + 1, false)
	for z in range(mini(az, bz), maxi(az, bz) + 2):
		set_block(bx, z, false)
		set_block(bx + 1, z, false)

## 상자 등급 굴리기. 보물 풍년(험한 안개 특성은 아주 조금)일수록, 그리고 깊은 층일수록 좋은 상자가 잘 나온다.
## 기본은 고급 이상 40% · 희귀 10% → 층수만큼 곱한다 (2층 2배, 3층 3배…). bonus: 방 자체의 덤(보물 창고 등)
func roll_chest_tier(bonus := 0.0) -> int:
	var shift := (Game.reward_mult() - 1.0) * 0.45 + (0.3 if Game.has_mod("bounty") else 0.0) + bonus
	var d: float = Game.depth_mult()
	# (12-01 하향) 희귀 3% · 고급 이상 22% → ×층수·출격 배율, 상한 희귀 30% · 고급 이상 65%
	shift *= 0.4
	var p_rare := clampf((0.03 + shift * 0.3) * d, 0.0, 0.3)
	var p_good := clampf((0.22 + shift) * d, p_rare, 0.65)
	if Game.ins_on("keen"):
		p_good = minf(0.75, p_good + 0.1)   # 눈썰미 각인
	var x := randf()
	return 2 if x < p_rare else (1 if x < p_good else 0)

func _make_rift(rp: Vector3) -> void:
	var node := Node3D.new()
	put(node, rp)
	var core := Art.cyl(0.7, 2.0, Color(0.7, 0.35, 1.0, 0.5), 2.5, 0.2)
	core.position.y = 1.0
	node.add_child(core)
	var ring := Art.cyl(1.1, 0.05, Color(0.7, 0.35, 1.0, 0.5), 2.0)
	ring.position.y = 0.04
	node.add_child(ring)
	var l := OmniLight3D.new()
	l.light_color = Color(0.7, 0.4, 1.0)
	l.light_energy = 2.0
	l.omni_range = 6.0
	l.position.y = 1.2
	node.add_child(l)
	var it := add_interact(rp, 1.8, "균열 열기", Callable())
	it["action"] = _open_rift.bind(it, node)
	add_label(rp + Vector3(0, 2.4, 0), "균열", Color(0.8, 0.6, 1.0))

func _open_rift(it: Dictionary, node: Node3D) -> void:
	interactables.erase(it)
	for lb in labels:
		if String(lb["text"]) == "균열":
			labels.erase(lb)
			break
	main.open_rift(node.position)
	node.queue_free()

func _build_boss() -> void:
	init_grid(28, 28, true)
	var c := Vector2(14, 14)
	for z in gh:
		for x in gw:
			if Vector2(x + 0.5, z + 0.5).distance_to(c) < 10.5:
				set_block(x, z, false)
	_snap_walls()
	spawn = Vector3(14.0, 0, 21.5)
	# 무덤 장식
	for a in 8:
		var ang := TAU * float(a) / 8.0 + 0.4
		var tp := Vector3(14 + cos(ang) * 8.6, 0, 14 + sin(ang) * 8.6)
		if tp.distance_to(spawn) > 3.0:
			tombstone(Vector3(floorf(tp.x) + 0.5, 0, floorf(tp.z) + 0.5))
	main.spawn_monster("boss", floor_no, Vector3(14.0, 0, 9.0), false)

func on_boss_dead() -> void:
	if boss_portal_made:
		return
	boss_portal_made = true
	# 보스를 잡으면 그 자리에 탈출구가 하나 더 열린다
	var pp := Vector3(14.0, 0, 14.0)
	for m in monsters:
		if is_instance_valid(m) and (m as Monster).is_boss:
			pp = (m as Monster).position
	if exit_count < 2 or Game.depth() >= 5:
		add_exit(pp)
		Game.message.emit("그 자리에 탈출구가 열렸습니다.", Color(1.0, 0.85, 0.4))

## (12-01 팀장님) 층별 탈출구 개수·위치. order = 시작 방에서 먼 순서.
## 1층 3개(가까운·중간·먼) · 2층 3개 60% · 3층 3개 30% · 4층 2개 · 5~6층 2개 40% · 7층부터 1개(가장 먼 쪽). 0개는 없음.
static func exit_count_for(fl: int) -> int:
	if fl <= 1:
		return 3
	if fl == 2:
		return 3 if randf() < 0.6 else 2
	if fl == 3:
		return 3 if randf() < 0.3 else 2
	if fl == 4:
		return 2
	if fl <= 6:
		return 2 if randf() < 0.4 else 1
	return 1

func _pick_exit_rooms(order: Array) -> Array:
	var res: Array = []
	var n := order.size()
	if n == 0:
		return res
	var cnt := mini(exit_count_for(Game.depth()), n)
	var third := maxi(1, n / 3)
	var far_part := order.slice(0, third)            # 먼 쪽 1/3
	var mid_part := order.slice(third, n - third)    # 중간
	var near_part := order.slice(n - third, n)       # 가까운 쪽 1/3
	if mid_part.is_empty():
		mid_part = order.duplicate()
	# 먼 쪽: 깊은 층(5층~)은 가장 먼 방, 그 위로는 먼 쪽 1/3 중 아무 곳
	res.append(order[0] if Game.depth() >= 5 else far_part[randi() % far_part.size()])
	if cnt >= 2:
		var pool: Array = mid_part.filter(func(i: int) -> bool: return not res.has(i))
		if pool.is_empty():
			pool = order.filter(func(i: int) -> bool: return not res.has(i))
		if not pool.is_empty():
			res.append(pool[randi() % pool.size()])
	if cnt >= 3:
		# 1층은 가까운 쪽 하나, 2~3층은 먼 쪽 하나 더
		var pool2: Array = (near_part if Game.depth() <= 1 else far_part).filter(func(i: int) -> bool: return not res.has(i))
		if pool2.is_empty():
			pool2 = order.filter(func(i: int) -> bool: return not res.has(i))
		if not pool2.is_empty():
			res.append(pool2[randi() % pool2.size()])
	return res

func _build_meshes() -> void:
	var open_cells: Array[Vector2i] = []
	var wall_cells: Array[Vector2i] = []
	for z in gh:
		for x in gw:
			if not is_blocked(x, z):
				open_cells.append(Vector2i(x, z))
			else:
				var near := false
				for dz in range(-1, 2):
					for dx in range(-1, 2):
						if not is_blocked(x + dx, z + dz):
							near = true
				# 기둥·묘비처럼 방 안에 놓인 것은 벽으로 그리지 않음
				if near and _is_wall_cell(x, z):
					wall_cells.append(Vector2i(x, z))
				elif near:
					open_cells.append(Vector2i(x, z))
	if ResourceLoader.exists("res://assets/models/dungeon/wall.glb"):
		# 입체 모형 바닥·벽 (무료 공개 모형 KayKit Dungeon, 임시)
		var fa: Array = []
		var fb: Array = []
		for c in open_cells:
			var t := Transform3D(Basis().scaled(Vector3(0.5, 0.5, 0.5)).rotated(Vector3.UP, PI * 0.5 * float((c.x * 7 + c.y * 13) % 4)), Vector3(c.x + 0.5, 0.0, c.y + 0.5))
			if (c.x * 31 + c.y * 17) % 9 == 0:
				fb.append(t)
			else:
				fa.append(t)
		multi_model("dungeon/floor_tile_small.glb", fa)
		multi_model("dungeon/floor_tile_small_broken_A.glb", fb)
		var wx: Array = []
		for c in wall_cells:
			wx.append(Transform3D(Basis().scaled(Vector3(0.25, 0.32, 1.0)), Vector3(c.x + 0.5, 0.0, c.y + 0.5)))
		multi_model("dungeon/wall.glb", wx)
		return
	var textured := Art.tex("tex/dfloor") != null
	_multi(open_cells, Vector3(1, 0.1, 1), -0.05, Color(1.0, 1.0, 1.0) if textured else Color(0.34, 0.35, 0.42), 0.05 if textured else 0.14, "dfloor")
	_multi(wall_cells, Vector3(1, 0.55, 1), 0.275, Color(1.0, 1.0, 1.0) if textured else Color(0.5, 0.52, 0.62), 0.04 if textured else 0.12, "dwall")

## 방·통로를 다 판 직후의 벽 모양을 기억해 둔다. 그 뒤에 막히는 칸(기둥·상자·묘비 등)은 벽이 아니라 「놓인 물건」이다.
## (12-02 버그) 예전에는 「사방이 열려 있으면 물건, 아니면 벽」으로 짐작해서, 기둥 옆 상자·벽 옆 물건이 벽 덩어리로 그려졌다
var wall_snap := PackedByteArray()
func _snap_walls() -> void:
	wall_snap = blocked.duplicate()

func _is_wall_cell(x: int, z: int) -> bool:
	if wall_snap.size() == gw * gh:
		return wall_snap[z * gw + x] != 0
	# 사방이 모두 열려 있으면 방 안의 장식물(기둥 등)
	var open_n := 0
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if not is_blocked(x + d.x, z + d.y):
			open_n += 1
	return open_n < 4

func _multi(cells: Array[Vector2i], size: Vector3, y: float, base: Color, vary: float, tex_name := "") -> void:
	if cells.is_empty():
		return
	var bm := BoxMesh.new()
	bm.size = size
	var m := Art.tex_mat(tex_name, Color(1, 1, 1), 4.0, true)
	# 화면에 보이는 덩어리만 그리도록 CHUNK 칸 단위로 나눈다
	var groups := {}
	for c in cells:
		var key := Vector2i(c.x / CHUNK, c.y / CHUNK)
		if not groups.has(key):
			groups[key] = []
		(groups[key] as Array).append(c)
	for list: Array in groups.values():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = bm
		mm.instance_count = list.size()
		for i in list.size():
			var c: Vector2i = list[i]
			mm.set_instance_transform(i, Transform3D(Basis(), Vector3(c.x + 0.5, y, c.y + 0.5)))
			var h := float((c.x * 73 + c.y * 151) % 17) / 17.0
			mm.set_instance_color(i, base.darkened(h * vary).lightened(float((c.x + c.y) % 2) * 0.02))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = m
		add_child(mi)




# ───────── 새 1층 (12-04 20:57 팀장님): 큰 방 · 넓은 통로 · 방마다 고블린 2~3마리 (소수 정예) · 전체는 작게 ─────────
const F1_GRID := 96                     # 맵 한 변 (칸=1m). 옛 미궁 128~148 (모양에 따라 최대 215)
const F1_ROOMS := 9                     # 방 수 (옛 24)
const F1_ROOM_W := Vector2i(16, 24)     # 방 가로 (옛 9~17)
const F1_ROOM_H := Vector2i(14, 20)     # 방 세로 (옛 8~15)
const F1_GAP := 4                       # 방 사이 최소 간격 (옛 2)
const F1_HALL := 2                      # 좁은 통로 폭 (12-04 21:36 「작은 통로도, 큰 통로도」)
const F1_MID := 3                       # 보통 통로 폭
const F1_WIDE := 6                      # 큰 통로 폭: 큰 방끼리는 늘, 나머지는 25%
const F1_START_W := Vector2i(9, 11)     # 시작 방(작은 방) 가로
const F1_START_H := Vector2i(8, 10)     # 시작 방 세로
const F1_BIG_AREA := 340                # 이보다 넓은 방은 「큰 방」: 고블린 3마리 · 넓은 통로
var f1_info := {}                        # 점검용

func _corridor_w(a: Vector3, b: Vector3, w: int) -> void:
	var ax := int(a.x)
	var az := int(a.z)
	var bx := int(b.x)
	var bz := int(b.z)
	var lo := -(w / 2)
	var hi := lo + w
	for x in range(mini(ax, bx) + lo, maxi(ax, bx) + hi):
		for o in range(lo, hi):
			set_block(x, az + o, false)
	for z in range(mini(az, bz) + lo, maxi(az, bz) + hi):
		for o in range(lo, hi):
			set_block(bx + o, z, false)

func _build_f1() -> void:
	shape = "f1"
	_blocked_zones.clear()
	init_grid(F1_GRID, F1_GRID, true)
	rooms.clear()
	for t in 6000:
		if rooms.size() >= F1_ROOMS:
			break
		var w := randi_range(F1_ROOM_W.x, F1_ROOM_W.y)
		var h := randi_range(F1_ROOM_H.x, F1_ROOM_H.y)
		if rooms.is_empty():   # 첫 방 = 시작 방: 작은 방
			w = randi_range(F1_START_W.x, F1_START_W.y)
			h = randi_range(F1_START_H.x, F1_START_H.y)
		var r := Rect2i(randi_range(3, gw - w - 3), randi_range(3, gh - h - 3), w, h)
		var ok := true
		for o in rooms:
			if r.grow(F1_GAP).intersects(o):
				ok = false
				break
		if ok:
			rooms.append(r)
	for r in rooms:
		block_rect(r.position.x, r.position.y, r.end.x, r.end.y, false)
	# 가까운 방끼리 잇기 (옛 방식과 같음). 시작 방에서 나가는 길과 큰 방끼리는 넓은 통로
	var wide_n := 0
	var linked: Array[Rect2i] = [rooms[0]]
	var rest: Array[Rect2i] = rooms.slice(1)
	while not rest.is_empty():
		var bi := 0
		var bj := 0
		var bd := INF
		for i in rest.size():
			for j in linked.size():
				var dd := _center(rest[i]).distance_squared_to(_center(linked[j]))
				if dd < bd:
					bd = dd
					bi = i
					bj = j
		# 통로 폭: 큰 방끼리 = 큰 통로 6칸 · 나머지는 좁은 2칸 50% / 보통 3칸 25% / 큰 6칸 25%. 시작 방에서 나가는 길은 3칸
		var cw := F1_HALL
		if linked[bj].get_area() >= F1_BIG_AREA and rest[bi].get_area() >= F1_BIG_AREA:
			cw = F1_WIDE
		elif linked[bj] == rooms[0] or rest[bi] == rooms[0]:
			cw = F1_MID
		else:
			var x := randf()
			cw = F1_HALL if x < 0.5 else (F1_MID if x < 0.75 else F1_WIDE)
		wide_n += 1 if cw == F1_WIDE else 0
		_corridor_w(_center(linked[bj]), _center(rest[bi]), cw)
		linked.append(rest[bi])
		rest.remove_at(bi)
	# 고리 1~2개: 막다른 길만 있지 않게
	for k in 2:
		var a := rooms[randi() % rooms.size()]
		var b := rooms[randi() % rooms.size()]
		if a != b and _center(a).distance_to(_center(b)) < 40.0:
			_corridor_w(_center(a), _center(b), F1_HALL)
	_snap_walls()
	spawn = _center(rooms[0])
	# 가장 먼 방: 아래층 계단 자리 (지금은 막혀 있음)
	var far := 1
	for i in range(1, rooms.size()):
		if _center(rooms[i]).distance_to(spawn) > _center(rooms[far]).distance_to(spawn):
			far = i
	stairs_pos = _center(rooms[far])
	for i0 in 4:
		put(Art.box(Vector3(1.9, 0.14, 0.45), Color(0.2, 0.21, 0.26).darkened(i0 * 0.2)), stairs_pos + Vector3(0, 0.03 - i0 * 0.008, -0.7 + i0 * 0.45))
	put(Art.box(Vector3(2.3, 1.1, 0.25), Color(0.35, 0.24, 0.14)), stairs_pos + Vector3(0, 0.55, -1.1))   # 막아 둔 판자
	set_block(int(stairs_pos.x), int(stairs_pos.z), true)
	add_label(stairs_pos + Vector3(0, 2.2, 0), "아래층 (막혀 있음)", Color(0.75, 0.75, 0.8))
	var order: Array = []
	for i in range(1, rooms.size()):
		if i != far:
			order.append(i)
	order.sort_custom(func(a2: int, b2: int) -> bool: return _center(rooms[a2]).distance_to(spawn) > _center(rooms[b2]).distance_to(spawn))
	var exit_rooms := _pick_exit_rooms(order)
	for ei: int in exit_rooms:
		add_exit(_center(rooms[ei]))
	# 귀환 포탈 (12-04 21:36 팀장님): 시작 방에 늘 있다 — 언제든 은신처로 돌아갈 수 있다 (탈출과 같음)
	var r0: Rect2i = rooms[0]
	var portal := Vector3(floorf(r0.position.x + r0.size.x * 0.5) + 0.5, 0, r0.position.y + 2.5)
	add_exit(portal)
	labels[labels.size() - 1]["text"] = "귀환 포탈"
	spawn = Vector3(portal.x, 0, minf(portal.z + 4.0, r0.end.y - 1.5))
	# 보물 방 1곳 · 상자 1개
	var cand: Array = []
	for i in range(1, rooms.size()):
		if not exit_rooms.has(i) and i != far:
			cand.append(i)
	cand.shuffle()
	var treasure := -1
	if not cand.is_empty():
		treasure = cand[0]
		var tr: Rect2i = rooms[treasure]
		var cp := Vector3(floorf(tr.position.x + tr.size.x * 0.5) + 0.5, 0, tr.position.y + 2.5)
		if can_stand(cp, 0.4):
			add_chest(cp, roll_chest_tier())
		add_label(_center(tr) + Vector3(0, 2.6, 0), "보물 방", Color(1.0, 0.86, 0.5))
		labels[labels.size() - 1]["dodge"] = true
	# 횃불: 넓은 방은 둘
	for r3 in rooms:
		var xs: Array = [r3.position.x + r3.size.x * 0.5] if r3.size.x < 20 else [r3.position.x + r3.size.x * 0.33, r3.position.x + r3.size.x * 0.67]
		for tx: float in xs:
			if Zone.has_models():
				model("dungeon/torch_lit", Vector3(tx, 0.4, r3.position.y + 0.4), 0.7)
			var tl := OmniLight3D.new()
			tl.light_color = Color(1.0, 0.7, 0.4)
			tl.light_energy = 1.1
			tl.omni_range = 6.5
			put(tl, Vector3(tx, 1.6, r3.position.y + 1.0))
			torches.append(Vector3(tx, 0, r3.position.y + 1.0))
	# 기둥 4개 (방 안쪽으로 3칸 들여 세워 몸을 숨길 수 있게) · 뼈 장식
	for ri in rooms.size():
		var r: Rect2i = rooms[ri]
		if ri != 0 and randf() < 0.75:
			for cx: int in [r.position.x + 3, r.end.x - 4]:
				for cz: int in [r.position.y + 3, r.end.y - 4]:
					var pc := Vector3(cx + 0.5, 0, cz + 0.5)
					var taken := pc.distance_to(stairs_pos) < 2.5
					for it0: Dictionary in interactables:
						if (it0["pos"] as Vector3).distance_to(pc) < 1.5:
							taken = true
					if taken:
						continue
					set_block(cx, cz, true)
					if Zone.has_models():
						model("dungeon/pillar", pc, 0.55)
					else:
						put(Art.box(Vector3(0.8, 2.6, 0.8), Color(0.27, 0.28, 0.33)), pc + Vector3(0, 1.3, 0))
		for i in randi_range(2, 5):
			var bp := Vector3(randf_range(r.position.x + 1.0, r.end.x - 1.0), 0.05, randf_range(r.position.y + 1.0, r.end.y - 1.0))
			if Zone.has_models():
				model(["grave/bone_A", "grave/bone_B", "grave/skull", "grave/ribcage"][randi() % 4], bp, 0.45, randf() * 360.0)
	_place_hazards(exit_rooms + [far, 0])
	# 고블린: 시작 방 빼고 방마다 한 무리 (보통 방 2마리 · 큰 방·보물 방 3마리). 한 무리는 같이 달려든다
	var pack := 0
	var gob := 0
	for i in range(1, rooms.size()):
		var r4: Rect2i = rooms[i]
		var n := 3 if (r4.get_area() >= F1_BIG_AREA or i == treasure) else 2
		var roles: Array = ["goblin", "goblin_archer"]
		if n == 3:
			roles.append("goblin_shaman" if randf() < 0.35 else "goblin")
		var c := _center(r4)
		for j in roles.size():
			var a3 := TAU * float(j) / float(roles.size()) + randf_range(-0.4, 0.4)
			var sp := c + Vector3(sin(a3), 0, cos(a3)) * randf_range(2.2, 3.2)
			if not can_stand(sp, 0.45) or sp.distance_to(stairs_pos) < 2.0:
				sp = c + Vector3(sin(a3), 0, cos(a3)) * 1.4
			if not can_stand(sp, 0.45):
				continue
			var m: Monster = main.spawn_monster(String(roles[j]), floor_no, sp, false, false, true)
			if m is Goblin:
				(m as Goblin).pack_id = pack
				m.facing = Vector3(sin(a3), 0, cos(a3))
				m.rotation.y = a3
			gob += 1
		pack += 1
	f1_info = {"rooms": rooms.size(), "wide": wide_n, "goblins": gob, "packs": pack, "exits": exit_rooms.size(), "grid": F1_GRID}
