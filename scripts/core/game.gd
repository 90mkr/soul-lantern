extends Node
## 게임 상태(데이터)와 규칙 계산만 담당한다. 화면(캐릭터·UI)과 분리해 둔다.
## → 나중에 서버 저장·멀티플레이를 붙일 때 이 부분을 서버로 옮기기 쉽게 하기 위함.

signal changed
signal message(text: String, color: Color)
signal level_up(level: int)

const SAVE_VERSION := 1
# ───────── 가방 격자 (다크 앤 다커·디아블로식): 물건마다 차지하는 칸 크기가 있고, 칸에 맞춰 넣는다 ─────────
const GRID_W := 5           # 가방 가로 칸 (시작 5 x 2 = 10칸)
const BAG_ROWS := 2
const STASH_W := 8
const STASH_ROWS := 5
const BAG_UP_MAX := 3       # 은신처에서 늘리는 가방 줄
const STASH_UP_MAX := 6
const BAG_PRICE := 120      # 허리 주머니 값

func _bag_item() -> Dictionary:
	var eq: Dictionary = p.get("equip", {})
	return eq["bag"] if eq.has("bag") and typeof(eq["bag"]) == TYPE_DICTIONARY else {}

func bag_rows() -> int:
	return BAG_ROWS + ItemDB.bag_rows(_bag_item()) + int(p.get("bag_up", 0))

func stash_rows() -> int:
	return STASH_ROWS + int(p.get("stash_up", 0)) * 2

## 지금 열어 둔 상자 속 (출격 중 상자를 열면 여기에 연결된다)
var loot: Array = []
const LOOT_DIMS := Vector2i(5, 4)

## 일괄 판매 칸: 상인에게 팔 물건을 올려 두는 곳 (상인 창에서만 쓴다)
var sell_items: Array = []
const SELL_DIMS := Vector2i(16, 2)

func sell_total() -> int:
	var n := 0
	for it: Dictionary in sell_items:
		n += ItemDB.sell_price(it)
	return n

## 판매 칸에 올린 것을 한꺼번에 판다
func sell_all() -> int:
	var n := sell_total()
	if sell_items.is_empty():
		return 0
	sell_items.clear()
	add_gold(n)
	save()
	return n

## 가방·창고 → 판매 칸 / 판매 칸 → 가방 (빈자리 자동)
func to_sell(uid: int, src: String) -> bool:
	for o: Dictionary in _list(src):
		if int(o["uid"]) == uid:
			var sp := find_spot_rot(sell_items, o, SELL_DIMS)
			if sp.x < 0:
				message.emit("판매 칸이 가득 찼습니다. 먼저 판매하세요.", Color(1, 0.6, 0.5))
				return false
			return move_item(uid, src, "sell", sp.x, sp.y)
	return false

func from_sell(uid: int) -> bool:
	for o: Dictionary in sell_items:
		if int(o["uid"]) == uid:
			for dst: String in ["bag", "stash"]:
				var sp := find_spot_rot(_list(dst), o, _dims(dst))
				if sp.x >= 0:
					return move_item(uid, "sell", dst, sp.x, sp.y)
			message.emit("가방과 창고에 자리가 없습니다.", Color(1, 0.6, 0.5))
			return false
	return false

## 상인 창을 닫을 때: 팔지 않고 남긴 것은 가방(안 되면 창고)으로 돌아간다
func return_sell() -> void:
	for it: Dictionary in sell_items.duplicate():
		from_sell(int(it["uid"]))
	save()

func _dims(src: String) -> Vector2i:
	if src == "sell":
		return SELL_DIMS
	if src == "loot":
		return LOOT_DIMS
	return Vector2i(STASH_W, stash_rows()) if src == "stash" else Vector2i(GRID_W, bag_rows())

func _list(src: String) -> Array:
	if src == "sell":
		return sell_items
	if src == "loot":
		return loot
	return p["stash"] if src == "stash" else p["bag"]

## 상자에 물건을 채워 넣는다 (자리 없으면 버림)
func fill_loot(list: Array, it: Dictionary) -> void:
	var sp := find_spot(list, it, LOOT_DIMS)
	if sp.x >= 0:
		it["gx"] = sp.x
		it["gy"] = sp.y
		list.append(it)

## 상자 → 가방 (빈자리 자동)
func take_loot(uid: int) -> bool:
	for i in loot.size():
		if int(loot[i]["uid"]) == uid:
			var it: Dictionary = loot[i]
			var sp := find_spot_rot(p["bag"], it, _dims("bag"))
			if sp.x < 0:
				message.emit("가방에 자리가 없습니다. 칸을 정리하거나 버리세요.", Color(1, 0.6, 0.5))
				return false
			loot.remove_at(i)
			it["gx"] = sp.x
			it["gy"] = sp.y
			(p["bag"] as Array).append(it)
			if in_raid():
				raid["items"] = int(raid.get("items", 0)) + 1
			changed.emit()
			return true
	return false

## 가방 → 상자에 두고 가기
func leave_loot(uid: int) -> bool:
	var i := find_bag(uid)
	if i < 0:
		return false
	var it: Dictionary = (p["bag"] as Array)[i]
	var sp := find_spot_rot(loot, it, LOOT_DIMS)
	if sp.x < 0:
		return false
	(p["bag"] as Array).remove_at(i)
	it["gx"] = sp.x
	it["gy"] = sp.y
	loot.append(it)
	changed.emit()
	return true

func cells_used(src: String) -> int:
	var n := 0
	for it: Dictionary in _list(src):
		var sz := ItemDB.size(it)
		n += sz.x * sz.y
	return n

func cells_total(src: String) -> int:
	var d := _dims(src)
	return d.x * d.y

## (x, y)에 it를 놓을 수 있나. ignore_uid = 자기 자신(옮길 때)
func fits(list: Array, it: Dictionary, x: int, y: int, dims: Vector2i, ignore_uid := -1) -> bool:
	var sz := ItemDB.size(it)
	if x < 0 or y < 0 or x + sz.x > dims.x or y + sz.y > dims.y:
		return false
	for o: Dictionary in list:
		if int(o["uid"]) == ignore_uid:
			continue
		var os := ItemDB.size(o)
		var ox := int(o.get("gx", 0))
		var oy := int(o.get("gy", 0))
		if x < ox + os.x and ox < x + sz.x and y < oy + os.y and oy < y + sz.y:
			return false
	return true

func find_spot(list: Array, it: Dictionary, dims: Vector2i) -> Vector2i:
	for y in dims.y:
		for x in dims.x:
			if fits(list, it, x, y, dims):
				return Vector2i(x, y)
	return Vector2i(-1, -1)

## 빈자리 찾기: 그대로 안 들어가면 돌려서도 넣어 본다 (들어가면 돌린 채로 둔다)
func find_spot_rot(list: Array, it: Dictionary, dims: Vector2i) -> Vector2i:
	var sp := find_spot(list, it, dims)
	var bs := ItemDB.base_size(it)
	if sp.x < 0 and bs.x != bs.y:
		var old_rot := int(it.get("rot", 0))
		it["rot"] = (old_rot + 1) % 4
		sp = find_spot(list, it, dims)
		if sp.x < 0:
			it["rot"] = old_rot
	return sp

func _place(src: String, it: Dictionary) -> bool:
	var list := _list(src)
	var sp := find_spot_rot(list, it, _dims(src))
	if sp.x < 0:
		return false
	it["gx"] = sp.x
	it["gy"] = sp.y
	list.append(it)
	return true

func has_room(it: Dictionary) -> bool:
	return find_spot(p["bag"], it, _dims("bag")).x >= 0

## 칸을 눌러 옮기기 (가방 안에서, 또는 가방↔창고)
func move_item(uid: int, from: String, to: String, x: int, y: int) -> bool:
	var fl := _list(from)
	var idx := -1
	for i in fl.size():
		if int(fl[i]["uid"]) == uid:
			idx = i
	if idx < 0:
		return false
	var it: Dictionary = fl[idx]
	if not fits(_list(to), it, x, y, _dims(to), uid if from == to else -1):
		return false
	if from != to:
		fl.remove_at(idx)
		_list(to).append(it)
	it["gx"] = x
	it["gy"] = y
	changed.emit()
	return true

## 물건이 있는 칸 위에 놓기: 밀려나는 물건이 같은 크기거나 더 작으면 서로 자리를 바꾼다.
## 밀려난 물건은 옮긴 물건이 있던 자리(안 맞으면 그쪽의 다른 빈자리)로 간다. 갈 곳이 없으면 바꾸지 않는다
func swap_move(uid: int, from: String, to: String, x: int, y: int) -> bool:
	var fl := _list(from)
	var it := {}
	for o: Dictionary in fl:
		if int(o["uid"]) == uid:
			it = o
	if it.is_empty():
		return false
	var tl := _list(to)
	var d := _dims(to)
	var sz := ItemDB.size(it)
	if x < 0 or y < 0 or x + sz.x > d.x or y + sz.y > d.y:
		return false
	var hit: Array = []
	for o: Dictionary in tl:
		if int(o["uid"]) == uid:
			continue
		var os := ItemDB.size(o)
		var ox := int(o.get("gx", 0))
		var oy := int(o.get("gy", 0))
		if x < ox + os.x and ox < x + sz.x and y < oy + os.y and oy < y + sz.y:
			if os.x * os.y > sz.x * sz.y:
				return false   # 더 큰 물건은 밀어내지 못한다
			hit.append(o)
	if hit.is_empty():
		return false
	# 미리 맞춰 보기: 옮긴 물건을 새 자리에 둔 것으로 치고, 밀려난 것들의 자리를 찾는다
	var ghost := it.duplicate()
	ghost["gx"] = x
	ghost["gy"] = y
	var sim_to: Array = tl.filter(func(o: Dictionary) -> bool: return int(o["uid"]) != uid and not hit.has(o))
	sim_to.append(ghost)
	var sim_from: Array = sim_to if from == to else fl.filter(func(o: Dictionary) -> bool: return int(o["uid"]) != uid)
	var fd := _dims(from)
	var ox0 := int(it.get("gx", 0))
	var oy0 := int(it.get("gy", 0))
	var spots: Array = []
	for o: Dictionary in hit:
		var sp := Vector2i(ox0, oy0) if fits(sim_from, o, ox0, oy0, fd) else find_spot(sim_from, o, fd)
		if sp.x < 0:
			return false
		var g2 := o.duplicate()
		g2["gx"] = sp.x
		g2["gy"] = sp.y
		sim_from.append(g2)
		spots.append(sp)
	for i in hit.size():
		var o2: Dictionary = hit[i]
		if from != to:
			tl.erase(o2)
			fl.append(o2)
		o2["gx"] = (spots[i] as Vector2i).x
		o2["gy"] = (spots[i] as Vector2i).y
	if from != to:
		fl.erase(it)
		tl.append(it)
	it["gx"] = x
	it["gy"] = y
	changed.emit()
	return true

## 물건 돌리기 (dir: +1 오른쪽, -1 왼쪽). 제자리에 안 맞으면 빈자리를 찾아 옮기고, 그것도 안 되면 그대로 둔다
func rotate_item(src: String, uid: int, dir: int) -> bool:
	var list := _list(src)
	for it: Dictionary in list:
		if int(it["uid"]) != uid:
			continue
		var old_rot := int(it.get("rot", 0))
		it["rot"] = posmod(old_rot + dir, 4)
		var d := _dims(src)
		if not fits(list, it, int(it.get("gx", 0)), int(it.get("gy", 0)), d, uid):
			var rest: Array = list.filter(func(o: Dictionary) -> bool: return int(o["uid"]) != uid)
			var sp := find_spot(rest, it, d)
			if sp.x < 0:
				it["rot"] = old_rot
				return false
			it["gx"] = sp.x
			it["gy"] = sp.y
		changed.emit()
		return true
	return false

## 큰 것부터 다시 채워 넣기. 안 들어가는 것은 돌려준다
func _repack(src: String) -> Array:
	var old: Array = _list(src).duplicate()
	old.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa := ItemDB.size(a)
		var sb := ItemDB.size(b)
		return sa.x * sa.y * 10 + sa.y > sb.x * sb.y * 10 + sb.y)
	_list(src).clear()
	var left: Array = []
	for it: Dictionary in old:
		if not _place(src, it):
			left.append(it)
	return left

func sort_grid(src: String) -> void:
	var left := _repack(src)
	for it: Dictionary in left:   # (일어나지 않아야 하지만) 남으면 그대로 둔다
		_list(src).append(it)
	changed.emit()

func _all_inside(src: String) -> bool:
	var d := _dims(src)
	for it: Dictionary in _list(src):
		var sz := ItemDB.size(it)
		if int(it.get("gx", 0)) + sz.x > d.x or int(it.get("gy", 0)) + sz.y > d.y:
			return false
	return true

func bag_up_price() -> int:
	return 200 * (int(p.get("bag_up", 0)) + 1)

func stash_up_price() -> int:
	return 100 * (int(p.get("stash_up", 0)) + 1)

func buy_bag_up() -> bool:
	if int(p.get("bag_up", 0)) >= BAG_UP_MAX or int(p["gold"]) < bag_up_price():
		return false
	p["gold"] = int(p["gold"]) - bag_up_price()
	p["bag_up"] = int(p.get("bag_up", 0)) + 1
	save()
	changed.emit()
	return true

func buy_stash_up() -> bool:
	if int(p.get("stash_up", 0)) >= STASH_UP_MAX or int(p["gold"]) < stash_up_price():
		return false
	p["gold"] = int(p["gold"]) - stash_up_price()
	p["stash_up"] = int(p.get("stash_up", 0)) + 1
	save()
	changed.emit()
	return true

func buy_bag() -> bool:
	var it := ItemDB.make("bag_pouch", 0, 1, int(p.get("uid", 100)) + 1)
	if int(p["gold"]) < BAG_PRICE or not has_room(it):
		return false
	next_uid()
	p["gold"] = int(p["gold"]) - BAG_PRICE
	_place("bag", it)
	save()
	changed.emit()
	return true

const POTION_PRICE := 20
const SCROLL_PRICE := 40
const HAIR_COLORS := [Color(0.3, 0.2, 0.14), Color(0.1, 0.1, 0.12), Color(0.72, 0.6, 0.32), Color(0.55, 0.2, 0.15), Color(0.75, 0.76, 0.8), Color(0.85, 0.5, 0.25), Color(0.45, 0.32, 0.5), Color(0.3, 0.4, 0.55), Color(0.36, 0.45, 0.3), Color(0.8, 0.55, 0.6)]

var saver: SaveService
var p: Dictionary = {}
var has_character := false

## 기기별 설정(소리·화면). 캐릭터 저장과 따로 보관한다.
const SETTINGS_PATH := "user://settings.json"
var settings := {"sfx": 0.8, "shake": true, "guide": true, "fullscreen": false}

func load_settings() -> void:
	if FileAccess.file_exists(SETTINGS_PATH):
		var f := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
		if f:
			var d: Variant = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				for k: String in settings.keys():
					if (d as Dictionary).has(k):
						settings[k] = d[k]
	apply_settings()

func save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(settings))
	apply_settings()

func apply_settings() -> void:
	if OS.has_feature("web") or OS.has_feature("mobile") or DisplayServer.get_name() == "headless":
		return
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if bool(settings["fullscreen"]) else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != want:
		DisplayServer.window_set_mode(want)

func _ready() -> void:
	load_settings()
	saver = LocalSaveService.new()
	var d := saver.load_data()
	if int(d.get("version", 0)) == SAVE_VERSION and d.has("player"):
		p = d["player"]
		has_character = true
		_migrate()

## 예전 저장 파일에 없는 칸 채우기
func _migrate() -> void:
	if not p.has("hero"):
		p["hero"] = "rogue" if int(p.get("gender", 0)) == 1 else "knight"
	if not p.has("stash"):
		p["stash"] = []
	if not p.has("safe"):
		p["safe"] = {}
	p["bag_up"] = mini(int(p.get("bag_up", 0)), BAG_UP_MAX)
	p["stash_up"] = mini(int(p.get("stash_up", 0)), STASH_UP_MAX)
	# 격자 자리가 없는 예전 물건: 다시 채워 넣고, 넘치면 창고로, 그래도 넘치면 골드로
	var need := false
	for src: String in ["bag", "stash"]:
		for it: Dictionary in _list(src):
			if not it.has("gx"):
				need = true
		if not _all_inside(src):
			need = true
	if need:
		var over := _repack("bag")
		for it: Dictionary in over:
			(p["stash"] as Array).append(it)
		for it: Dictionary in _repack("stash"):
			p["gold"] = int(p["gold"]) + ItemDB.sell_price(it)

# ───────── 출격(탈출형) ─────────
## 이번 출격에서 얻은 것. 살아서 탈출해야 내 것이 된다.
var raid := {"active": false}

func start_raid(map_id: String, oil_sec: float) -> void:
	raid = {"active": true, "map": map_id, "gold": 0, "exp": 0.0, "kills": 0, "elites": 0, "items": 0,
		"oil": oil_sec, "oil_max": oil_sec, "dark": false}
	changed.emit()

func in_raid() -> bool:
	return bool(raid.get("active", false))

## 탈출 성공: 주운 골드를 금고에 넣는다. 가방 속 장비는 그대로 가져온다.
func finish_raid() -> Dictionary:
	var r := raid.duplicate()
	p["gold"] = int(p["gold"]) + int(raid.get("gold", 0))
	raid = {"active": false}
	save()
	changed.emit()
	return r

## 출격 중 사망: 들고 간 것(가방·장비·물약·주운 골드)과 이번 경험치를 잃는다. 안전 주머니만 남는다.
func die_in_raid() -> Dictionary:
	var r := raid.duplicate()
	var lost_items := (p["bag"] as Array).size()
	var eq: Dictionary = p["equip"]
	lost_items += eq.size()
	r["lost_items"] = lost_items
	r["lost_potions"] = int(p["potions"])
	# 경험치: 이번 출격에서 얻은 만큼 + 다음 레벨까지의 10% (레벨은 내려가지 않음)
	var before := float(p["exp"])
	var loss := float(raid.get("exp", 0.0)) + exp_need() * 0.1
	p["exp"] = maxf(0.0, before - loss)
	r["lost_exp"] = roundf(before - float(p["exp"]))
	p["bag"] = []
	p["equip"] = {}
	p["potions"] = 0
	_give_basic_gear()
	p["hp"] = max_hp()
	raid = {"active": false}
	save()
	changed.emit()
	return r

## 맨몸이 되면 기본 장비는 무료로 다시 준다 (아무것도 없어 못 노는 일 방지)
func _give_basic_gear() -> void:
	var eq: Dictionary = p["equip"]
	if not eq.has("weapon"):
		eq["weapon"] = ItemDB.make("sword_worn", 0, 1, next_uid())

func raid_gold(n: int) -> void:
	raid["gold"] = int(raid.get("gold", 0)) + n
	changed.emit()

## 착용 장비를 벗어 가방에 넣기
func unequip(uid: int) -> void:
	unequip_to(uid, "bag", -1, -1)

## 착용 장비를 벗어 원하는 곳(가방·창고·상자)의 칸에 놓기. 칸이 안 맞으면 빈자리에 넣는다
func unequip_to(uid: int, dst: String, x: int, y: int) -> bool:
	var eq: Dictionary = p["equip"]
	for k in eq.keys():
		if typeof(eq[k]) == TYPE_DICTIONARY and int(eq[k]["uid"]) == uid:
			var it: Dictionary = eq[k]
			eq.erase(k)
			# 가방을 벗으면 줄이 줄어든다: 남은 물건이 다 들어가고, 벗은 것도 넣을 자리가 있어야 한다
			var ok := _all_inside("bag")
			if ok:
				if x >= 0 and fits(_list(dst), it, x, y, _dims(dst)):
					it["gx"] = x
					it["gy"] = y
					_list(dst).append(it)
				else:
					ok = _place(dst, it)
			if not ok:
				eq[k] = it
				message.emit("자리가 없습니다. 먼저 칸을 비우세요.", Color(1, 0.6, 0.5))
				return false
			p["hp"] = minf(float(p["hp"]), max_hp())
			changed.emit()
			save()
			return true
	return false

## 가방에서 버리기 (출격 중 자리 비우기)
func discard(uid: int) -> void:
	var i := find_bag(uid)
	if i >= 0:
		(p["bag"] as Array).remove_at(i)
		changed.emit()

# ───────── 창고 ─────────
func find_stash(uid: int) -> int:
	var st: Array = p["stash"]
	for i in st.size():
		if int(st[i]["uid"]) == uid:
			return i
	return -1

func to_stash(uid: int) -> bool:
	var i := find_bag(uid)
	if i < 0:
		return false
	var it: Dictionary = (p["bag"] as Array)[i]
	var sp := find_spot_rot(p["stash"], it, _dims("stash"))
	if sp.x < 0:
		message.emit("창고에 자리가 없습니다.", Color(1, 0.6, 0.5))
		return false
	(p["bag"] as Array).remove_at(i)
	it["gx"] = sp.x
	it["gy"] = sp.y
	(p["stash"] as Array).append(it)
	save()
	changed.emit()
	return true

func from_stash(uid: int) -> bool:
	var i := find_stash(uid)
	if i < 0:
		return false
	var it: Dictionary = (p["stash"] as Array)[i]
	var sp := find_spot_rot(p["bag"], it, _dims("bag"))
	if sp.x < 0:
		message.emit("가방에 자리가 없습니다.", Color(1, 0.6, 0.5))
		return false
	(p["stash"] as Array).remove_at(i)
	it["gx"] = sp.x
	it["gy"] = sp.y
	(p["bag"] as Array).append(it)
	save()
	changed.emit()
	return true

## 안전 주머니: 물건 하나(크기 상관없음). 죽어도 잃지 않는다.
func to_safe(uid: int, src := "bag") -> bool:
	var list := _list(src)
	var i := -1
	for j in list.size():
		if int(list[j]["uid"]) == uid:
			i = j
	if i < 0:
		return false
	var it: Dictionary = list[i]
	list.remove_at(i)
	var old: Dictionary = p.get("safe", {})
	if not old.is_empty() and not _place(src, old) and not (src != "bag" and _place("bag", old)):
		list.append(it)
		message.emit("자리가 없어 바꿀 수 없습니다.", Color(1, 0.6, 0.5))
		return false
	p["safe"] = it
	changed.emit()
	return true

func from_safe() -> void:
	from_safe_to("bag", -1, -1)

func from_safe_to(dst: String, x: int, y: int) -> bool:
	var old: Dictionary = p.get("safe", {})
	if old.is_empty():
		return false
	if x >= 0 and fits(_list(dst), old, x, y, _dims(dst)):
		old["gx"] = x
		old["gy"] = y
		_list(dst).append(old)
	elif not _place(dst, old):
		message.emit("자리가 없습니다.", Color(1, 0.6, 0.5))
		return false
	p["safe"] = {}
	changed.emit()
	return true

func sell_stash(uid: int) -> void:
	var i := find_stash(uid)
	if i < 0:
		return
	var st: Array = p["stash"]
	var price := ItemDB.sell_price(st[i])
	st.remove_at(i)
	add_gold(price)
	save()

func new_character(char_name: String, hero: String, hair := 0) -> void:
	p = {
		"name": char_name, "hero": hero, "gender": 0, "hair": hair, "job": "검사", "stash": [], "safe": {}, "bag_up": 0, "stash_up": 0,
		"level": 1, "exp": 0.0, "hp": 100.0, "gold": 30,
		"potions": 3, "scrolls": 1, "uid": 100,
		"bag": [], "equip": {}, "best_floor": 0,
	}
	var eq: Dictionary = p["equip"]
	eq["weapon"] = ItemDB.make("sword_worn", 0, 1, next_uid())
	eq["shield"] = ItemDB.make("shield_wood", 0, 1, next_uid())
	eq["armor"] = ItemDB.make("armor_leather", 0, 1, next_uid())
	p["hp"] = max_hp()
	has_character = true
	save()
	changed.emit()

func save() -> void:
	if has_character:
		saver.save_data({"version": SAVE_VERSION, "player": p})

func next_uid() -> int:
	p["uid"] = int(p.get("uid", 100)) + 1
	return int(p["uid"])

func level() -> int:
	return int(p.get("level", 1))

func _equip_sum(key: String) -> float:
	var s := 0.0
	var eq: Dictionary = p.get("equip", {})
	for slot in eq:
		var it: Variant = eq[slot]
		if typeof(it) == TYPE_DICTIONARY:
			s += float(it.get(key, 0.0))
	return s

func max_hp() -> float:
	return 100.0 + 18.0 * float(level() - 1) + _equip_sum("hp")

func atk() -> float:
	return 8.0 + 2.2 * float(level() - 1) + _equip_sum("atk")

func defense() -> float:
	return 0.6 * float(level() - 1) + _equip_sum("def")

func exp_need() -> float:
	return roundf(70.0 * pow(float(level()), 1.6))

## 피해 계산 (공격력, 배율, 상대 방어력) → {dmg, crit}
func roll(attack: float, mult: float, target_def: float, crit_chance := 0.1) -> Dictionary:
	var crit := randf() < crit_chance
	var d := attack * mult * randf_range(0.9, 1.1)
	if crit:
		d *= 1.6
	d = maxf(1.0, d - target_def * 0.6)
	return {"dmg": roundf(d), "crit": crit}

func add_exp(n: float) -> void:
	p["exp"] = float(p["exp"]) + n
	if in_raid():
		raid["exp"] = float(raid.get("exp", 0.0)) + n
	while float(p["exp"]) >= exp_need():
		p["exp"] = float(p["exp"]) - exp_need()
		p["level"] = level() + 1
		p["hp"] = max_hp()
		level_up.emit(level())
		message.emit("레벨 %d 달성! 랜턴 불꽃이 더 밝아졌습니다." % level(), Color(0.55, 0.85, 1.0))
	changed.emit()

func add_gold(n: int) -> void:
	p["gold"] = int(p["gold"]) + n
	changed.emit()

func heal(n: float) -> void:
	p["hp"] = minf(max_hp(), float(p["hp"]) + n)
	changed.emit()

func add_item(it: Dictionary) -> bool:
	if not _place("bag", it):
		message.emit("가방에 자리가 없습니다.", Color(1, 0.6, 0.5))
		return false
	changed.emit()
	return true

func find_bag(uid: int) -> int:
	var bag: Array = p["bag"]
	for i in bag.size():
		if int(bag[i]["uid"]) == uid:
			return i
	return -1

## 장착. src: 물건이 있는 곳(가방·창고·상자). 끼고 있던 것은 그 자리로 돌아간다
func equip(uid: int, src := "bag") -> bool:
	var list := _list(src)
	var i := -1
	for j in list.size():
		if int(list[j]["uid"]) == uid:
			i = j
	if i < 0:
		return false
	var it: Dictionary = list[i]
	var eq: Dictionary = p["equip"]
	var slot: String = it["slot"]
	var old: Dictionary = eq[slot] if eq.has(slot) and typeof(eq[slot]) == TYPE_DICTIONARY else {}
	list.remove_at(i)
	eq[slot] = it
	# 바꿔 낀 것을 넣을 자리가 있어야 한다 (가방을 바꾸면 줄 수도 달라진다)
	var ok := _all_inside("bag")
	if ok and not old.is_empty():
		# 되도록 새 물건이 있던 바로 그 칸에 넣는다
		if fits(list, old, int(it.get("gx", 0)), int(it.get("gy", 0)), _dims(src)):
			old["gx"] = int(it.get("gx", 0))
			old["gy"] = int(it.get("gy", 0))
			list.append(old)
		else:
			ok = _place(src, old) or (src != "bag" and _place("bag", old))
	if not ok:
		if old.is_empty():
			eq.erase(slot)
		else:
			eq[slot] = old
		list.append(it)
		message.emit("자리가 없어 바꿔 낄 수 없습니다.", Color(1, 0.6, 0.5))
		return false
	if src == "loot" and in_raid():
		raid["items"] = int(raid.get("items", 0)) + 1
	p["hp"] = minf(float(p["hp"]), max_hp())
	changed.emit()
	save()
	return true

func sell(uid: int) -> void:
	var i := find_bag(uid)
	if i < 0:
		return
	var bag: Array = p["bag"]
	var price := ItemDB.sell_price(bag[i])
	bag.remove_at(i)
	add_gold(price)
	save()

func buy_potion() -> bool:
	if int(p["gold"]) < POTION_PRICE:
		return false
	p["gold"] = int(p["gold"]) - POTION_PRICE
	p["potions"] = int(p["potions"]) + 1
	changed.emit()
	return true

func buy_scroll() -> bool:
	if int(p["gold"]) < SCROLL_PRICE:
		return false
	p["gold"] = int(p["gold"]) - SCROLL_PRICE
	p["scrolls"] = int(p["scrolls"]) + 1
	changed.emit()
	return true

func use_potion() -> bool:
	if int(p["potions"]) <= 0 or float(p["hp"]) >= max_hp():
		return false
	p["potions"] = int(p["potions"]) - 1
	heal(max_hp() * 0.45)
	return true
