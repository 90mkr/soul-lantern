extends Node
## 게임 상태(데이터)와 규칙 계산만 담당한다. 화면(캐릭터·UI)과 분리해 둔다.
## → 나중에 서버 저장·멀티플레이를 붙일 때 이 부분을 서버로 옮기기 쉽게 하기 위함.

signal changed
signal message(text: String, color: Color)
signal level_up(level: int)

const SAVE_VERSION := 1
const BAG_SIZE := 30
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

func new_character(char_name: String, gender: int, hair: int) -> void:
	p = {
		"name": char_name, "gender": gender, "hair": hair, "job": "검사",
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
	if bag.size() >= BAG_SIZE:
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
