class_name ItemDB
## 아이템 정의. 1차 버전은 일반·고급 두 등급만 (희귀 이상은 나중에 확장).

const RARITY_NAMES := ["일반", "고급", "희귀"]
const RARITY_COLORS := [Color(0.84, 0.84, 0.8), Color(0.42, 0.86, 0.5), Color(0.45, 0.68, 1.0)]
const SLOT_NAMES := {"weapon": "무기", "shield": "방패", "armor": "갑옷", "helm": "투구", "bag": "가방", "valuable": "귀중품"}
const SLOTS := ["weapon", "shield", "armor", "helm", "bag"]
## 물건이 가방에서 차지하는 칸 (가로, 세로). 저장 파일에 넣지 않고 그때그때 계산한다.
const SLOT_SIZE := {"weapon": Vector2i(1, 2), "shield": Vector2i(2, 2), "armor": Vector2i(2, 2), "helm": Vector2i(1, 1), "bag": Vector2i(1, 1)}
const BASE_SIZE := {"bag_satchel": Vector2i(2, 1), "bag_raider": Vector2i(2, 2), "gold_cup": Vector2i(1, 2), "gold_bar": Vector2i(2, 1), "gold_crown": Vector2i(2, 2)}

## 귀중품: 낄 수 없고, 상인에게 팔아 골드를 버는 물건. 가방 칸을 차지하니 무엇을 들고 나올지 고르는 재미
## value: 판매가 / w: 나오는 비중 / rarity: 글자 색 (0 일반 1 고급 2 희귀)
const VALUABLES := {
	"gold_ring": {"name": "금반지", "value": 25, "w": 34, "rarity": 0},
	"gem_ruby": {"name": "루비", "value": 40, "w": 26, "rarity": 0},
	"gold_cup": {"name": "황금 잔", "value": 70, "w": 16, "rarity": 1},
	"gem_sapphire": {"name": "사파이어", "value": 90, "w": 12, "rarity": 1},
	"gold_bar": {"name": "골드바", "value": 160, "w": 8, "rarity": 2},
	"gold_crown": {"name": "낡은 왕관", "value": 320, "w": 4, "rarity": 2},
}
const VALUABLE_ORDER := ["gold_ring", "gem_ruby", "gold_cup", "gem_sapphire", "gold_bar", "gold_crown"]

static func is_valuable(it: Dictionary) -> bool:
	return String(it.get("slot", "")) == "valuable"

## 귀중품 하나 뽑기. good: 좋은 물건 배율(층·출격 배율) — 높을수록 비싼 것이 잘 나온다
static func random_valuable(uid: int, good := 1.0) -> Dictionary:
	var tot := 0.0
	var ws: Array = []
	for id: String in VALUABLE_ORDER:
		var v: Dictionary = VALUABLES[id]
		# 비싼 것일수록 좋은 물건 배율을 더 많이 받는다
		var w := float(v["w"]) * pow(maxf(1.0, good), 0.35 * float(int(v["rarity"])))
		ws.append(w)
		tot += w
	var x := randf() * tot
	var pick: String = VALUABLE_ORDER[0]
	for i in VALUABLE_ORDER.size():
		x -= float(ws[i])
		if x <= 0.0:
			pick = VALUABLE_ORDER[i]
			break
	var v2: Dictionary = VALUABLES[pick]
	return {"uid": uid, "base": pick, "name": v2["name"], "slot": "valuable", "rarity": int(v2["rarity"]), "ilvl": 1,
		"atk": 0.0, "def": 0.0, "hp": 0.0, "value": int(roundf(float(v2["value"]) * randf_range(0.9, 1.15)))}

## 돌리지 않았을 때의 크기
static func base_size(it: Dictionary) -> Vector2i:
	var b := String(it.get("base", ""))
	if BASE_SIZE.has(b):
		return BASE_SIZE[b]
	return SLOT_SIZE.get(String(it.get("slot", "")), Vector2i(1, 1))

## 가방에서 차지하는 칸. rot(0~3, 90도씩)이 홀수면 가로·세로가 바뀐다.
static func size(it: Dictionary) -> Vector2i:
	var sz := base_size(it)
	return Vector2i(sz.y, sz.x) if int(it.get("rot", 0)) % 2 == 1 else sz

## 가방을 메면 늘어나는 줄 수 (한 줄 = 5칸)
static func bag_rows(it: Dictionary) -> int:
	var b := String(it.get("base", ""))
	return int(BASES[b].get("rows", 0)) if BASES.has(b) else 0

const BASES := {
	"sword_worn": {"name": "낡은 검", "slot": "weapon", "atk": 4.0},
	"sword_steel": {"name": "강철 검", "slot": "weapon", "atk": 6.5},
	"shield_wood": {"name": "나무 방패", "slot": "shield", "def": 2.0},
	"shield_iron": {"name": "철 방패", "slot": "shield", "def": 3.5},
	"armor_leather": {"name": "가죽 갑옷", "slot": "armor", "def": 2.5, "hp": 15.0},
	"armor_chain": {"name": "사슬 갑옷", "slot": "armor", "def": 4.0, "hp": 24.0},
	"helm_hood": {"name": "가죽 두건", "slot": "helm", "def": 1.0, "hp": 8.0},
	"helm_iron": {"name": "철 투구", "slot": "helm", "def": 2.0, "hp": 14.0},
	# 가방: 메면 칸과 들 수 있는 무게가 늘어난다. 큰 가방은 조금 느려진다.
	"bag_pouch": {"name": "허리 주머니", "slot": "bag", "rows": 1},
	"bag_satchel": {"name": "여행 가방", "slot": "bag", "rows": 2},
	"bag_raider": {"name": "약탈자 배낭", "slot": "bag", "rows": 3},
}
const BAG_IDS := ["bag_pouch", "bag_satchel", "bag_raider"]

const ICONS := {"sword_worn": "sword_worn", "sword_steel": "sword_steel", "shield_wood": "shield_wood", "shield_iron": "shield_iron", "armor_leather": "armor_leather", "armor_chain": "armor_leather", "helm_hood": "helm_iron", "helm_iron": "helm_iron", "bag_pouch": "bag", "bag_satchel": "bag", "bag_raider": "bag",
	"gold_ring": "gold_ring", "gem_ruby": "gem_ruby", "gold_cup": "gold_cup", "gem_sapphire": "gem_sapphire", "gold_bar": "gold_bar", "gold_crown": "gold_crown"}

static func icon(it: Dictionary) -> String:
	return String(ICONS.get(String(it.get("base", "")), "book"))

static func make(base_id: String, rarity: int, ilvl: int, uid: int) -> Dictionary:
	var b: Dictionary = BASES[base_id]
	var scale := (1.0 + 0.14 * float(ilvl - 1)) * ([1.0, 1.35, 1.8][clampi(rarity, 0, 2)] as float)
	var it := {
		"uid": uid, "base": base_id, "name": b["name"], "slot": b["slot"],
		"rarity": rarity, "ilvl": ilvl,
		"atk": roundf(float(b.get("atk", 0.0)) * scale),
		"def": roundf(float(b.get("def", 0.0)) * scale),
		"hp": roundf(float(b.get("hp", 0.0)) * scale),
	}
	if String(b["slot"]) == "bag":
		it["rarity"] = 1 if base_id == "bag_raider" else 0
	return it

static func random_drop(ilvl: int, uncommon_chance: float, uid: int, rare_chance := 0.0) -> Dictionary:
	# 가방은 드물게 (8%), 좋은 상자·정예일수록 큰 가방
	if randf() < 0.08:
		var bx := randf() + uncommon_chance * 0.5
		return make("bag_raider" if bx > 1.05 else ("bag_satchel" if bx > 0.6 else "bag_pouch"), 0, 1, uid)
	var ids: Array = []
	for k: String in BASES.keys():
		if not k.begins_with("bag_"):
			ids.append(k)
	var base_id: String = ids[randi() % ids.size()]
	var rarity := 1 if randf() < uncommon_chance else 0
	if randf() < rare_chance:
		rarity = 2   # 희귀: 희귀 상자에서만 나온다
	return make(base_id, rarity, maxi(1, ilvl), uid)

static func stat_text(it: Dictionary) -> String:
	var parts: Array[String] = []
	if is_valuable(it):
		var vs := size(it)
		return "귀중품 · 상인에게 팔면 %d 골드  크기 %d×%d" % [sell_price(it), vs.x, vs.y]
	if float(it.get("atk", 0)) > 0: parts.append("공격 +%d" % int(it["atk"]))
	if float(it.get("def", 0)) > 0: parts.append("방어 +%d" % int(it["def"]))
	if float(it.get("hp", 0)) > 0: parts.append("생명 +%d" % int(it["hp"]))
	if String(it.get("slot", "")) == "bag":
		parts.append("가방 +%d줄 (%d칸)" % [bag_rows(it), bag_rows(it) * 5])
	var sz := size(it)
	parts.append("크기 %d×%d" % [sz.x, sz.y])
	return "  ".join(parts)

static func title(it: Dictionary) -> String:
	if is_valuable(it):
		return "[귀중품] %s" % it["name"]
	return "[%s] %s" % [RARITY_NAMES[clampi(int(it["rarity"]), 0, 2)], it["name"]]

static func color(it: Dictionary) -> Color:
	return RARITY_COLORS[clampi(int(it["rarity"]), 0, 2)]

static func power(it: Dictionary) -> float:
	return float(it.get("atk", 0)) * 2.0 + float(it.get("def", 0)) * 2.0 + float(it.get("hp", 0)) * 0.25 + float(bag_rows(it)) * 14.0

static func sell_price(it: Dictionary) -> int:
	if is_valuable(it):
		return int(it.get("value", 50))
	return int(4 + power(it) * ([1.0, 1.5, 2.5][clampi(int(it["rarity"]), 0, 2)] as float))
