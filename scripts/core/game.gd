extends Node
## 게임 상태(데이터)와 규칙 계산만 담당한다. 화면(캐릭터·UI)과 분리해 둔다.
## → 나중에 서버 저장·멀티플레이를 붙일 때 이 부분을 서버로 옮기기 쉽게 하기 위함.

signal changed
signal message(text: String, color: Color)
signal level_up(level: int)

const SAVE_VERSION := 1
const BAG_BASE := 10        # 맨몸으로 들 수 있는 칸
const CARRY_BASE := 30.0    # 맨몸으로 들 수 있는 무게(kg)
const STASH_BASE := 30
const BAG_UP_MAX := 5
const STASH_UP_MAX := 7
const BAG_PRICE := 120      # 허리 주머니 값

func _bag_item() -> Dictionary:
	var eq: Dictionary = p.get("equip", {})
	return eq["bag"] if eq.has("bag") and typeof(eq["bag"]) == TYPE_DICTIONARY else {}

## 지금 가방 칸 수 = 기본 + 멘 가방 + 은신처에서 늘린 칸
func bag_size() -> int:
	return BAG_BASE + int(_bag_item().get("slots", 0)) + int(p.get("bag_up", 0)) * 2

func stash_size() -> int:
	return STASH_BASE + int(p.get("stash_up", 0)) * 10

func max_carry() -> float:
	return CARRY_BASE + float(_bag_item().get("carry", 0.0)) + float(p.get("bag_up", 0)) * 2.0

## 지금 든 무게: 착용 장비 + 가방 속 + 물약
func carry_weight() -> float:
	var w := float(p.get("potions", 0)) * ItemDB.POTION_WEIGHT
	var eq: Dictionary = p.get("equip", {})
	for slot in eq:
		if typeof(eq[slot]) == TYPE_DICTIONARY:
			w += ItemDB.weight(eq[slot])
	for it: Dictionary in p.get("bag", []):
		w += ItemDB.weight(it)
	return w

func overweight() -> bool:
	return carry_weight() > max_carry() + 0.01

## 이동 빠르기 배율: 큰 가방은 조금, 무게를 넘기면 많이 느려진다
func move_mult() -> float:
	var m := 1.0 - float(_bag_item().get("slow", 0.0))
	if overweight():
		m *= 0.68
	return m

func bag_up_price() -> int:
	return 150 * (int(p.get("bag_up", 0)) + 1)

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
	if int(p["gold"]) < BAG_PRICE or (p["bag"] as Array).size() >= bag_size():
		return false
	p["gold"] = int(p["gold"]) - BAG_PRICE
	(p["bag"] as Array).append(ItemDB.make("bag_pouch", 0, 1, next_uid()))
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
	var eq: Dictionary = p["equip"]
	for k in eq.keys():
		if typeof(eq[k]) == TYPE_DICTIONARY and int(eq[k]["uid"]) == uid:
			# 가방을 벗으면 칸이 줄어드니, 벗은 뒤에도 자리가 남는지 본다
			var room := bag_size() - (int(eq[k].get("slots", 0)) if k == "bag" else 0)
			if (p["bag"] as Array).size() >= room:
				message.emit("가방에 자리가 없습니다.", Color(1, 0.6, 0.5))
				return
			var it: Dictionary = eq[k]
			eq.erase(k)
			(p["bag"] as Array).append(it)
			p["hp"] = minf(float(p["hp"]), max_hp())
			changed.emit()
			save()
			return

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
	var st: Array = p["stash"]
	if i < 0:
		return false
	if st.size() >= stash_size():
		message.emit("창고가 가득 찼습니다.", Color(1, 0.6, 0.5))
		return false
	st.append((p["bag"] as Array)[i])
	(p["bag"] as Array).remove_at(i)
	save()
	changed.emit()
	return true

func from_stash(uid: int) -> bool:
	var i := find_stash(uid)
	var bag: Array = p["bag"]
	if i < 0:
		return false
	if bag.size() >= bag_size():
		message.emit("가방이 가득 찼습니다.", Color(1, 0.6, 0.5))
		return false
	bag.append((p["stash"] as Array)[i])
	(p["stash"] as Array).remove_at(i)
	save()
	changed.emit()
	return true

## 안전 주머니: 한 칸. 죽어도 잃지 않는다.
func to_safe(uid: int) -> void:
	var i := find_bag(uid)
	if i < 0:
		return
	var bag: Array = p["bag"]
	var it: Dictionary = bag[i]
	bag.remove_at(i)
	var old: Dictionary = p.get("safe", {})
	if not old.is_empty():
		bag.append(old)
	p["safe"] = it
	changed.emit()

func from_safe() -> void:
	var old: Dictionary = p.get("safe", {})
	if old.is_empty():
		return
	if (p["bag"] as Array).size() >= bag_size():
		message.emit("가방이 가득 찼습니다.", Color(1, 0.6, 0.5))
		return
	(p["bag"] as Array).append(old)
	p["safe"] = {}
	changed.emit()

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
	return roundf(40.0 * pow(float(level()), 1.5))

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
	var bag: Array = p["bag"]
	if bag.size() >= bag_size():
		message.emit("가방이 가득 찼습니다.", Color(1, 0.6, 0.5))
		return false
	bag.append(it)
	changed.emit()
	return true

func find_bag(uid: int) -> int:
	var bag: Array = p["bag"]
	for i in bag.size():
		if int(bag[i]["uid"]) == uid:
			return i
	return -1

func equip(uid: int) -> void:
	var i := find_bag(uid)
	if i < 0:
		return
	var bag: Array = p["bag"]
	var it: Dictionary = bag[i]
	var eq: Dictionary = p["equip"]
	var slot: String = it["slot"]
	bag.remove_at(i)
	if eq.has(slot) and typeof(eq[slot]) == TYPE_DICTIONARY:
		bag.append(eq[slot])
	eq[slot] = it
	p["hp"] = minf(float(p["hp"]), max_hp())
	changed.emit()
	save()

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
