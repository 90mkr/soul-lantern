class_name ItemDB
## 아이템 정의. 1차 버전은 일반·고급 두 등급만 (희귀 이상은 나중에 확장).

const RARITY_NAMES := ["일반", "고급", "희귀"]
const RARITY_COLORS := [Color(0.84, 0.84, 0.8), Color(0.42, 0.86, 0.5), Color(0.45, 0.68, 1.0)]
const SLOT_NAMES := {"rune": "룬", "armor": "갑옷", "helm": "투구", "gloves": "장갑", "boots": "신발", "bag": "가방", "valuable": "귀중품", "material": "재료", "ring": "반지", "weapon": "무기", "shield": "방패"}
const SLOTS := ["rune", "helm", "armor", "gloves", "boots", "ring", "bag"]
## 룬 판: 가로 4 x 세로 2 = 8칸. 룬마다 모양(칸 크기)이 있어 칸이 허락하는 만큼 낀다 (작은 룬이면 8개까지)
const RUNE_DIMS := Vector2i(4, 2)
const OLD_RUNE_SLOTS := ["rune0", "rune1", "rune2", "rune3"]   # 예전 네 칸 (저장 파일 옮기기용)
## 물건이 가방에서 차지하는 칸 (가로, 세로). 저장 파일에 넣지 않고 그때그때 계산한다.
const SLOT_SIZE := {"ring": Vector2i(1, 1), "rune": Vector2i(1, 1), "helm": Vector2i(2, 2), "armor": Vector2i(2, 3), "gloves": Vector2i(2, 1), "boots": Vector2i(2, 2), "bag": Vector2i(1, 1)}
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

## 잡동사니: 자주 나오는 쓰레기 물건. 상인에게 푼돈에 판다 (귀중품과 같은 칸 규칙, 1×1)
const JUNK := {
	"junk_nail": {"name": "녹슨 못", "value": 2, "w": 30},
	"junk_bone": {"name": "뼛조각", "value": 3, "w": 28},
	"junk_cloth": {"name": "낡은 천 조각", "value": 4, "w": 24},
	"junk_shard": {"name": "깨진 도자기", "value": 6, "w": 18},
}

static func random_junk(uid: int) -> Dictionary:
	var tot := 0.0
	for k: String in JUNK:
		tot += float(JUNK[k]["w"])
	var x := randf() * tot
	var pick := "junk_nail"
	for k: String in JUNK:
		x -= float(JUNK[k]["w"])
		if x <= 0.0:
			pick = k
			break
	return {"uid": uid, "base": pick, "name": JUNK[pick]["name"], "slot": "valuable", "junk": true, "rarity": 0, "ilvl": 1,
		"atk": 0.0, "def": 0.0, "hp": 0.0, "value": int(JUNK[pick]["value"])}

static func is_junk(it: Dictionary) -> bool:
	return JUNK.has(String(it.get("base", "")))


# ───────── 황혼의 룬: 멸·등·영 (2026-12-02 개편) ─────────
## 크기: 일반 1×1 · 고급 1×2(세로) · 희귀 2×2. 붙는 능력: 일반 1 · 고급 2 · 희귀 3 (겹치지 않음)
## 수치는 범위 안에서 무작위 (낮은 쪽이 잘 나오고 상위 10% 구간은 약 6%)
## 같은 종류를 여러 개 끼면 두 번째부터 절반 — 단, 등은 예외 (방어 룬이 밀리지 않게)
const RUNES := {
	"rune_myeol": {"name": "멸의 룬", "kind": "공격", "stats": ["atk", "pen", "elite"], "icon": "rune_myeol", "w": 38},
	"rune_deung": {"name": "등의 룬", "kind": "수호", "stats": ["def", "hp", "dr"], "icon": "rune_deung", "w": 37},
	"rune_yeong": {"name": "영의 룬", "kind": "속도·치명", "stats": ["aspd", "crit", "critdmg"], "icon": "rune_yeong", "w": 25},
}
const RUNE_ORDER := ["rune_myeol", "rune_deung", "rune_yeong"]
const RUNE_SHAPES := [Vector2i(1, 1), Vector2i(1, 2), Vector2i(2, 2)]
const RUNE_NO_HALF := ["rune_deung"]
## 능력별 [일반, 고급, 희귀] 범위
const RUNE_RANGES := {
	"atk": [[3.0, 5.0], [6.0, 10.0], [12.0, 18.0]],
	"pen": [[15.0, 25.0], [30.0, 45.0], [50.0, 70.0]],
	"elite": [[6.0, 12.0], [12.0, 20.0], [20.0, 32.0]],
	"def": [[1.5, 3.0], [3.5, 5.5], [6.0, 9.0]],
	"hp": [[20.0, 35.0], [45.0, 70.0], [90.0, 140.0]],
	"dr": [[4.0, 7.0], [8.0, 12.0], [13.0, 18.0]],
	"aspd": [[5.0, 9.0], [9.0, 15.0], [15.0, 24.0]],
	"crit": [[3.0, 6.0], [6.0, 10.0], [10.0, 16.0]],
	"critdmg": [[12.0, 22.0], [22.0, 38.0], [38.0, 60.0]],
}
## 능력 이름과 표시 모양
const RUNE_STAT_INFO := {
	"atk": {"label": "공격력", "fmt": "+%.1f"},
	"pen": {"label": "적 방어 무시", "fmt": "%.0f%%"},
	"elite": {"label": "정예·보스 피해", "fmt": "+%.0f%%"},
	"def": {"label": "방어력", "fmt": "+%.1f"},
	"hp": {"label": "최대 생명", "fmt": "+%.0f"},
	"dr": {"label": "받는 피해 감소", "fmt": "%.0f%%"},
	"aspd": {"label": "공격 속도", "fmt": "+%.0f%%"},
	"crit": {"label": "치명타 확률", "fmt": "+%.0f%%"},
	"critdmg": {"label": "치명타 피해", "fmt": "+%.0f%%"},
}
const RUNE_STATS := ["atk", "pen", "elite", "def", "hp", "dr", "aspd", "crit", "critdmg"]
const OLD_RUNE_MAP := {"rune_destroy": "rune_myeol", "rune_arcane": "rune_myeol", "rune_guard": "rune_deung", "rune_life": "rune_deung", "rune_fortune": "rune_yeong"}
# ───────── 룬 조합식 (12-02, 이슈 #19): 정해진 구성으로 룬 판 8칸을 딱 채우면 보너스 능력 ─────────
## need: "룬 종류:등급(0 일반·1 고급·2 희귀)" → 개수. 전부 8칸을 채우는 구성이라 한 번에 하나만 켜진다
## 세기 기준(희귀 2개 판 = 100): 희귀가 든 조합식 약 110 · 네 기둥 99 · 잔별 97 · 여덟 별 85
const RECIPES := [
	{"id": "spear", "name": "수호의 창", "need": {"rune_deung:2": 1, "rune_myeol:1": 1, "rune_yeong:1": 1}, "bonus": {"atk": 8.0, "crit": 5.0, "aspd": 8.0}},
	{"id": "blade", "name": "파멸의 칼날", "need": {"rune_myeol:2": 1, "rune_yeong:1": 2}, "bonus": {"aspd": 12.0, "critdmg": 30.0, "atk": 6.0}},
	{"id": "hunter", "name": "사냥꾼", "need": {"rune_deung:2": 1, "rune_yeong:1": 1, "rune_myeol:0": 2}, "bonus": {"elite": 18.0, "aspd": 14.0, "crit": 6.0}},
	{"id": "wall", "name": "철벽", "need": {"rune_deung:2": 1, "rune_deung:1": 1, "rune_myeol:0": 2}, "bonus": {"hp": 100.0, "dr": 8.0, "atk": 7.0}},
	{"id": "berserk", "name": "광전사", "need": {"rune_myeol:2": 1, "rune_yeong:1": 1, "rune_deung:0": 2}, "bonus": {"atk": 12.0, "hp": 70.0, "pen": 25.0}},
	{"id": "king", "name": "왕과 병사", "need": {"rune_yeong:2": 1, "rune_myeol:0": 2, "rune_deung:0": 2}, "bonus": {"atk": 14.0, "hp": 100.0, "dr": 9.0}},
	{"id": "pillars", "name": "네 기둥", "need": {"rune_myeol:1": 1, "rune_deung:1": 2, "rune_yeong:1": 1}, "bonus": {"atk": 7.0, "hp": 50.0, "critdmg": 20.0}},
	{"id": "stars", "name": "잔별", "need": {"rune_deung:1": 2, "rune_myeol:0": 2, "rune_yeong:0": 2}, "bonus": {"atk": 12.0, "aspd": 12.0, "crit": 6.0, "elite": 12.0}},
	{"id": "eight", "name": "여덟 별", "need": {"rune_myeol:0": 3, "rune_deung:0": 3, "rune_yeong:0": 2}, "bonus": {"atk": 10.0, "hp": 80.0, "dr": 6.0, "aspd": 10.0, "crit": 5.0}},
]
const RUNE_DR_CAP := 35.0   # 룬·조합식으로 얻는 받는 피해 감소 상한 (등은 절반 예외라 쉽게 쌓여서)
const RUNE_CHAR := {"rune_myeol": "멸", "rune_deung": "등", "rune_yeong": "영"}

## 판에 낀 룬들 → "종류:등급" 개수
static func rune_counts(runes: Array) -> Dictionary:
	var c := {}
	for it: Variant in runes:
		if typeof(it) == TYPE_DICTIONARY and is_rune(it):
			var k := "%s:%d" % [String(it.get("base", "")), clampi(int(it.get("rarity", 0)), 0, 2)]
			c[k] = int(c.get(k, 0)) + 1
	return c

## 지금 판에 켜진 조합식 (없으면 빈 것)
static func recipe_of(runes: Array) -> Dictionary:
	var c := rune_counts(runes)
	for r: Dictionary in RECIPES:
		var need: Dictionary = r["need"]
		if need.size() != c.size():
			continue
		var ok := true
		for k: String in need:
			if int(c.get(k, 0)) != int(need[k]):
				ok = false
				break
		if ok:
			return r
	return {}

## 그 조합식까지 모자란 룬 ("종류:등급" → 개수)과 빼야 할 룬 수 [missing, extra]
static func recipe_gap(r: Dictionary, runes: Array) -> Array:
	var c := rune_counts(runes)
	var need: Dictionary = r["need"]
	var miss := {}
	var extra := 0
	for k: String in need:
		var d := int(need[k]) - int(c.get(k, 0))
		if d > 0:
			miss[k] = d
	for k: String in c:
		extra += maxi(0, int(c[k]) - int(need.get(k, 0)))
	return [miss, extra]

## "rune_myeol:0" → "일반 멸"
static func rune_key_text(k: String) -> String:
	return "%s %s" % [RARITY_NAMES[clampi(int(k.get_slice(":", 1)), 0, 2)], String(RUNE_CHAR.get(k.get_slice(":", 0), "?"))]

## 보너스를 글로 (예: 공격력 +8 · 치명타 확률 +5%)
static func recipe_bonus_text(r: Dictionary, sep := " · ") -> String:
	var out: Array[String] = []
	var b: Dictionary = r["bonus"]
	for k: String in b:
		var f := String(RUNE_STAT_INFO[k]["fmt"])
		out.append("%s %s" % [String(RUNE_STAT_INFO[k]["label"]), ("+" if not f.begins_with("+") else "") + (f % float(b[k])).replace(".0", "")])
	return sep.join(out)

## 마력은 없앴다 (2026-12-01): 모든 레이더스가 공격력 하나로 강해진다. 옛 비전의 룬 → 파괴의 룬
## (12-02) 고유 무기 칸은 없앴다. 영웅마다의 차이는 기본 능력치로 남긴다 (옛 기본 공격 8 + 무기 공격)
const HERO_BASE := {
	"knight": {"atk": 13.0, "def": 2.0},
	"barbarian": {"atk": 14.5, "def": 0.0},
	"rogue": {"atk": 13.5, "def": 0.5},
	"mage": {"atk": 13.0, "def": 0.5},
}

# ───────── 방어구 (12-02 개편): 투구·갑옷·장갑·신발. 재질 = 등급 (일반 천 · 고급 가죽 · 희귀 철) ─────────
## 수치는 범위 안에서 무작위 (룬과 같은 방식: 낮은 쪽이 잘 나온다). 방어·생명·공격은 층마다 +14%
const GEAR_SLOTS := ["helm", "armor", "gloves", "boots"]
const GEAR := {
	"helm": {"names": ["천 두건", "가죽 투구", "철 투구"], "stats": ["def", "hp"]},
	"armor": {"names": ["천 갑옷", "가죽 갑옷", "철 갑옷"], "stats": ["def", "hp"]},
	"gloves": {"names": ["천 장갑", "가죽 장갑", "철 건틀릿"], "stats": ["atk", "aspd"]},
	"boots": {"names": ["천 신발", "가죽 장화", "철 장화"], "stats": ["def", "speed"]},
}
## 능력별 [천, 가죽, 철] 범위 (1층 기준)
const GEAR_RANGES := {
	"helm": {"def": [[2.0, 3.0], [3.5, 5.0], [5.5, 7.5]], "hp": [[18.0, 30.0], [30.0, 45.0], [45.0, 65.0]]},
	"armor": {"def": [[3.5, 6.0], [6.0, 9.0], [9.5, 13.0]], "hp": [[36.0, 54.0], [54.0, 80.0], [85.0, 120.0]]},
	"gloves": {"atk": [[2.5, 5.0], [5.0, 7.5], [7.5, 11.0]], "aspd": [[2.5, 5.0], [5.0, 7.5], [7.5, 11.0]]},
	"boots": {"def": [[1.2, 2.4], [2.0, 3.6], [3.0, 5.5]], "speed": [[3.5, 6.0], [6.0, 8.5], [8.5, 12.0]]},
}
const GEAR_FLOOR_STATS := ["def", "hp", "atk"]   # 층 보정을 받는 능력 (속도는 받지 않음)
const GEAR_STAT_INFO := {
	"def": {"label": "방어", "fmt": "+%.1f"}, "hp": {"label": "생명", "fmt": "+%d"}, "atk": {"label": "공격", "fmt": "+%.1f"},
	"aspd": {"label": "공격 속도", "fmt": "+%.1f%%"}, "speed": {"label": "이동 속도", "fmt": "+%.1f%%"},
}
## 초심자 장비: 은신처 잡화점에서 판다. 수치 고정, 되팔면 1골드
const STARTER := {
	"starter_helm": {"slot": "helm", "name": "초심자의 천 두건", "def": 1.5, "hp": 15.0, "price": 25},
	"starter_armor": {"slot": "armor", "name": "초심자의 천 갑옷", "def": 3.0, "hp": 30.0, "price": 40},
	"starter_gloves": {"slot": "gloves", "name": "초심자의 천 장갑", "atk": 2.0, "aspd": 1.0, "price": 30},
	"starter_boots": {"slot": "boots", "name": "초심자의 천 신발", "def": 1.0, "speed": 1.0, "price": 30},
}
const STARTER_ORDER := ["starter_helm", "starter_armor", "starter_gloves", "starter_boots"]
## 옛 방어구 → 새 방어구 (같은 부위·같은 등급, 수치는 새로 뽑음)
const OLD_GEAR := {"armor_leather": "armor", "armor_chain": "armor", "helm_hood": "helm", "helm_iron": "helm"}

static func is_gear(it: Variant) -> bool:
	return typeof(it) == TYPE_DICTIONARY and String((it as Dictionary).get("slot", "")) in GEAR_SLOTS

static func is_starter(it: Variant) -> bool:
	if typeof(it) != TYPE_DICTIONARY:
		return false
	var sb := String((it as Dictionary).get("base", ""))
	return STARTER.has(sb) or sb == "bag_starter"   # 초심자의 허리 주머니도 초심자 장비 (되팔면 1골드)

static func gear_floor_mult(ilvl: int) -> float:
	return 1.0 + 0.14 * float(maxi(1, ilvl) - 1)

static func make_gear(slot: String, rarity: int, ilvl: int, uid: int) -> Dictionary:
	var rr := clampi(rarity, 0, 2)
	var g: Dictionary = GEAR[slot]
	var it := {"uid": uid, "base": "gear_" + slot, "name": String(g["names"][rr]), "slot": slot, "rarity": rr, "ilvl": maxi(1, ilvl), "atk": 0.0, "def": 0.0, "hp": 0.0}
	var fm := gear_floor_mult(ilvl)
	for k: String in g["stats"]:
		var rg: Array = GEAR_RANGES[slot][k][rr]
		var v := lerpf(float(rg[0]), float(rg[1]), pow(randf(), 1.6))
		if k in GEAR_FLOOR_STATS:
			v *= fm
		it[k] = roundf(v) if k == "hp" else snappedf(v, 0.1)
	return it

static func make_starter(base_id: String, uid: int) -> Dictionary:
	var s0: Dictionary = STARTER[base_id]
	var it := {"uid": uid, "base": base_id, "name": s0["name"], "slot": s0["slot"], "rarity": 0, "ilvl": 1, "atk": 0.0, "def": 0.0, "hp": 0.0}
	for k: String in ["atk", "def", "hp", "aspd", "speed"]:
		if s0.has(k):
			it[k] = float(s0[k])
	return it

static func random_gear(rarity: int, ilvl: int, uid: int) -> Dictionary:
	return make_gear(GEAR_SLOTS[randi() % GEAR_SLOTS.size()], rarity, ilvl, uid)

## 그 능력이 범위에서 얼마나 높은 쪽인지 (0~1, 층 보정을 빼고 본다)
static func gear_roll_pct(it: Dictionary, key: String) -> float:
	var slot := String(it.get("slot", ""))
	if is_starter(it) or not GEAR_RANGES.has(slot) or not (GEAR_RANGES[slot] as Dictionary).has(key):
		return 0.0
	var rg: Array = GEAR_RANGES[slot][key][clampi(int(it.get("rarity", 0)), 0, 2)]
	var v := float(it.get(key, 0.0))
	if key in GEAR_FLOOR_STATS:
		v /= gear_floor_mult(int(it.get("ilvl", 1)))
	return clampf((v - float(rg[0])) / maxf(0.001, float(rg[1]) - float(rg[0])), 0.0, 1.0)

## 그 능력의 범위 (지금 층 보정을 넣은 값) [lo, hi]
static func gear_range(it: Dictionary, key: String) -> Array:
	var slot := String(it.get("slot", ""))
	if not GEAR_RANGES.has(slot) or not (GEAR_RANGES[slot] as Dictionary).has(key):
		return []
	var rg: Array = GEAR_RANGES[slot][key][clampi(int(it.get("rarity", 0)), 0, 2)]
	var fm := gear_floor_mult(int(it.get("ilvl", 1))) if key in GEAR_FLOOR_STATS else 1.0
	return [float(rg[0]) * fm, float(rg[1]) * fm]

## 장비에 붙은 능력 키 (보여 줄 순서)
static func gear_stats(it: Dictionary) -> Array:
	var out: Array = []
	for k: String in ["atk", "def", "hp", "aspd", "speed"]:
		if float(it.get(k, 0.0)) > 0.0:
			out.append(k)
	return out

## 옛 방어구(가죽 갑옷·사슬 갑옷·두건·철 투구) → 새 방어구
static func convert_old_gear(it: Variant) -> Variant:
	if typeof(it) != TYPE_DICTIONARY:
		return it
	var d: Dictionary = it
	var b := String(d.get("base", ""))
	if not OLD_GEAR.has(b):
		return it
	var n := make_gear(String(OLD_GEAR[b]), int(d.get("rarity", 0)), int(d.get("ilvl", 1)), int(d.get("uid", 0)))
	if d.has("gx"):
		n["gx"] = d["gx"]
		n["gy"] = d["gy"]
	return n

static func is_old_gear(it: Variant) -> bool:
	return typeof(it) == TYPE_DICTIONARY and OLD_GEAR.has(String((it as Dictionary).get("base", "")))

static func is_rune(it: Dictionary) -> bool:
	return String(it.get("slot", "")) == "rune"

static func make_rune(base_id: String, rarity: int, uid: int, first := "") -> Dictionary:
	var r: Dictionary = RUNES[base_id]
	var rr := clampi(rarity, 0, 2)
	var it := {"uid": uid, "base": base_id, "name": r["name"], "slot": "rune", "rarity": rr, "ilvl": 1,
		"atk": 0.0, "def": 0.0, "hp": 0.0}
	var pool: Array = (r["stats"] as Array).duplicate()
	pool.shuffle()
	if first != "" and pool.has(first):
		pool.erase(first)
		pool.push_front(first)
	var opts: Array = pool.slice(0, rr + 1)
	for k: String in opts:
		it[k] = roll_rune_stat(k, rr)
	it["opts"] = opts
	return it

## 범위 안에서 무작위 (낮은 쪽이 잘 나온다: 0~1을 1.6제곱)
static func roll_rune_stat(key: String, rarity: int) -> float:
	var rg: Array = RUNE_RANGES[key][clampi(rarity, 0, 2)]
	var t := pow(randf(), 1.6)
	var v := lerpf(float(rg[0]), float(rg[1]), t)
	return roundf(v * 10.0) / 10.0 if key in ["atk", "def"] else roundf(v)

## 그 능력이 범위에서 얼마나 높은 쪽인지 (0~1)
static func rune_roll_pct(it: Dictionary, key: String) -> float:
	var rg: Array = RUNE_RANGES[key][clampi(int(it.get("rarity", 0)), 0, 2)]
	var span := float(rg[1]) - float(rg[0])
	return clampf((float(it.get(key, 0.0)) - float(rg[0])) / span, 0.0, 1.0) if span > 0.0 else 1.0

static func rune_opts(it: Dictionary) -> Array:
	if it.has("opts"):
		return it["opts"]
	var out: Array = []
	for k: String in RUNE_STATS:
		if float(it.get(k, 0.0)) > 0.0:
			out.append(k)
	return out

static func random_rune(rarity: int, uid: int) -> Dictionary:
	var tot := 0.0
	for k: String in RUNE_ORDER:
		tot += float(RUNES[k]["w"])
	var x := randf() * tot
	for k: String in RUNE_ORDER:
		x -= float(RUNES[k]["w"])
		if x <= 0.0:
			return make_rune(k, rarity, uid)
	return make_rune("rune_myeol", rarity, uid)

## 옛 무기·방패·룬을 같은 등급의 새 룬(멸·등·영)으로 바꾼다 (저장 파일 옮기기). 능력은 새로 뽑는다.
static func convert_old(it: Dictionary) -> Dictionary:
	var sl := String(it.get("slot", ""))
	var b := String(it.get("base", ""))
	var nb := ""
	if sl == "weapon":
		nb = "rune_myeol"
	elif sl == "shield":
		nb = "rune_deung"
	elif OLD_RUNE_MAP.has(b):
		nb = String(OLD_RUNE_MAP[b])
	if nb == "":
		return it
	var first := "atk" if b in ["rune_destroy", "rune_arcane"] or sl == "weapon" else ("hp" if b == "rune_life" else ("def" if nb == "rune_deung" else ""))
	var n := make_rune(nb, int(it.get("rarity", 0)), int(it["uid"]), first)
	for k: String in ["gx", "gy"]:
		if it.has(k):
			n[k] = it[k]
	return n

## (12-02) 옛 맹수의 반지(치명타 확률) → 처치 시 생명 회복 (등급 유지)
static func convert_ring(it: Variant) -> Variant:
	if typeof(it) != TYPE_DICTIONARY:
		return it
	var d: Dictionary = it
	if is_soul(d):   # 혼 속 반지도 함께 바꾼다 (혼 이름도)
		var was := String((d.get("of", {}) as Dictionary).get("base", ""))
		convert_ring(d.get("of", {}))
		if was == "ring_thirst":
			d["name"] = "%s의 혼" % String((d["of"] as Dictionary)["name"])
		return d
	# (12-02) 갈증의 반지 → 서리의 반지 (같은 등급)
	if String(d.get("base", "")) == "ring_thirst":
		var rr := clampi(int(d.get("rarity", 0)), 0, 2)
		d.erase("leech")
		d["base"] = "ring_frost"
		d["name"] = RINGS["ring_frost"]["name"]
		d["frost"] = float(RINGS["ring_frost"]["vals"][rr])
	if String(d.get("base", "")) == "ring_beast" and not d.has("killheal"):
		d.erase("crit")
		d["killheal"] = float(RINGS["ring_beast"]["vals"][clampi(int(d.get("rarity", 0)), 0, 2)])
	return d

static func is_old_rune(it: Variant) -> bool:
	return typeof(it) == TYPE_DICTIONARY and (OLD_RUNE_MAP.has(String((it as Dictionary).get("base", ""))) or String((it as Dictionary).get("slot", "")) in ["weapon", "shield"])

static func is_valuable(it: Dictionary) -> bool:
	return String(it.get("slot", "")) == "valuable"

# ───────── 반지: 룬에 없는 능력만 준다 (반지 칸 1개, 1×1). 희귀 반지는 특수 효과 하나 더 ─────────
## vals: 등급별(일반·고급·희귀) 수치. 소울 랜턴 「반지의 영혼」이 이 수치를 % 올린다
const RINGS := {
	"ring_beast": {"name": "맹수의 반지", "stat": "killheal", "label": "처치 시 생명 회복", "fmt": "%.1f%%", "vals": [1.5, 2.5, 3.5], "w": 24},   # (12-02) 치명타는 영의 룬으로 옮김
	"ring_wind": {"name": "바람의 반지", "stat": "speed", "label": "이동 속도", "fmt": "+%.1f%%", "vals": [3.0, 4.5, 6.0], "w": 22},
	"ring_frost": {"name": "서리의 반지", "stat": "frost", "label": "때릴 때 적 이동 -40% (1.5초)", "fmt": "%.0f%% 확률", "vals": [10.0, 14.0, 18.0], "w": 18},   # (12-02) 갈증의 반지 대신 — 회복이 맹수와 겹쳐서
	"ring_time": {"name": "시간의 반지", "stat": "cdr", "label": "기술 대기 시간", "fmt": "-%.1f%%", "vals": [3.0, 5.0, 7.0], "w": 20},
	"ring_lamp": {"name": "등불의 반지", "stat": "light", "label": "내 둘레 빛", "fmt": "+%.1fm", "vals": [0.4, 0.6, 0.9], "w": 16},
}
const RING_ORDER := ["ring_beast", "ring_wind", "ring_frost", "ring_time", "ring_lamp"]
## 희귀 반지 특수 효과 (하나가 무작위로 붙는다)
const RING_SPECIALS := {
	"hunt": "사냥꾼: 몬스터를 잡으면 3초 동안 이동 속도 +15%",
	"grit": "불굴: 생명이 30% 아래일 때 받는 피해 -20%",
	"treasure": "보물 사냥: 상자를 처음 열 때 최대 생명의 7% 회복",
}
const RING_STATS := ["killheal", "speed", "frost", "cdr", "light"]

static func is_ring(it: Dictionary) -> bool:
	return String(it.get("slot", "")) == "ring"

static func make_ring(base_id: String, rarity: int, uid: int) -> Dictionary:
	var r: Dictionary = RINGS[base_id]
	var rr := clampi(rarity, 0, 2)
	var it := {"uid": uid, "base": base_id, "name": r["name"], "slot": "ring", "rarity": rr, "ilvl": 1, "atk": 0.0, "def": 0.0, "hp": 0.0}
	it[String(r["stat"])] = float(r["vals"][rr])
	if rr == 2:
		it["sp"] = RING_SPECIALS.keys()[randi() % RING_SPECIALS.size()]
	return it

static func random_ring(rarity: int, uid: int) -> Dictionary:
	var tot := 0.0
	for k: String in RING_ORDER:
		tot += float(RINGS[k]["w"])
	var x := randf() * tot
	for k: String in RING_ORDER:
		x -= float(RINGS[k]["w"])
		if x <= 0.0:
			return make_ring(k, rarity, uid)
	return make_ring("ring_beast", rarity, uid)

# ───────── 혼 (12-02): 죽을 때 낀 장비·룬이 확률로 남긴 것. 낄 수 없고, 모르칸이 같은 장비에 깃들인다 ─────────
## 원래 물건은 "of"에 통째로 들어 있다. 가방·창고에서는 1×1칸
const SOUL_COLOR := Color(0.47, 0.71, 0.88)
const SOUL_COST := [30, 80, 200]   # 혼 되살리기 비용 (일반·고급·희귀, 골드)

static func is_soul(it: Variant) -> bool:
	return typeof(it) == TYPE_DICTIONARY and String((it as Dictionary).get("base", "")) == "soul"

## 혼으로 남을 수 있는 물건: 투구·갑옷·장갑·신발·반지·룬 (가방·초심자 장비 제외)
static func can_soul(it: Variant) -> bool:
	if typeof(it) != TYPE_DICTIONARY or (it as Dictionary).is_empty() or is_soul(it) or is_starter(it):
		return false
	var d: Dictionary = it
	return is_gear(d) or is_ring(d) or is_rune(d)

static func make_soul(src: Dictionary, uid: int) -> Dictionary:
	var of := src.duplicate(true)
	for k: String in ["gx", "gy", "rot"]:
		of.erase(k)
	return {"uid": uid, "base": "soul", "name": "%s의 혼" % String(src["name"]), "slot": "material", "rarity": int(src.get("rarity", 0)), "ilvl": 1,
		"atk": 0.0, "def": 0.0, "hp": 0.0, "of": of}

static func soul_of(it: Dictionary) -> Dictionary:
	return it.get("of", {})

static func soul_cost(it: Dictionary) -> int:
	return int(SOUL_COST[clampi(int(it.get("rarity", 0)), 0, 2)])

## 되살린 물건: 혼이 간직한 원래 물건(수치 그대로) + 혼의 자리(uid·칸·돌림)
static func soul_restored(soul: Dictionary) -> Dictionary:
	var n: Dictionary = soul_of(soul).duplicate(true)
	n["uid"] = soul["uid"]
	for k: String in ["gx", "gy", "rot"]:
		n.erase(k)
		if soul.has(k):
			n[k] = soul[k]
	return n

# ───────── 재료: 낄 수 없고, 은신처에서 쓰는 물건 ─────────
## 영혼 구슬: 소울 랜턴 4단계부터 각인에 들어가는 재료. 미궁에서만 나오고, 가지고 탈출해야 쓸 수 있다
const ORB_COLOR := Color(0.78, 0.6, 1.0)
static func is_material(it: Dictionary) -> bool:
	return String(it.get("slot", "")) == "material"

## 낄 수 없는 물건 (귀중품·재료)
static func is_loot_only(it: Dictionary) -> bool:
	return is_valuable(it) or is_material(it)

static func make_orb(uid: int) -> Dictionary:
	return {"uid": uid, "base": "soul_orb", "name": "영혼 구슬", "slot": "material", "rarity": 2, "ilvl": 1, "atk": 0.0, "def": 0.0, "hp": 0.0}

## 미궁 파밍 재료 (모르칸 제련용, 1칸): 혼령의 재(일반 몬스터) · 정예의 핵(정예·무덤지기)
const MATERIALS := {
	"spirit_ash": {"name": "혼령의 재", "rarity": 0, "price": 4, "desc": "중형 영혼 제련 재료 (영혼 100 + 재 50)"},
	"elite_core": {"name": "정예의 핵", "rarity": 1, "price": 12, "desc": "대형 영혼 제련 재료 (중형 영혼 3 + 핵 15)"},
	# (12-04 이슈 #36) 물약 제작 재료 — 은신처 연금술사가 쓴다
	"blood_herb": {"name": "혈빛 약초", "rarity": 0, "price": 2, "desc": "치유 물약 재료 (일반 몬스터·일반 상자)"},
	"life_moss": {"name": "생명의 이끼", "rarity": 0, "price": 3, "desc": "치유 물약 재료 (일반 몬스터·일반 상자)"},
	"beast_essence": {"name": "마물의 정수", "rarity": 1, "price": 10, "desc": "중급 치유 물약 재료 (정예·고급 이상 상자)"},
}

# ───────── 금화 (12-04 팀장님: 덕코프처럼 돈을 들고 다닌다 · 금고 없음) ─────────
## 골드는 전부 금화 물건이다. 가방·창고 칸을 차지하고, 한 칸에 GOLD_STACK개까지 겹친다. 팔 수 없다.
const GOLD_BASE := "gold_coin"
const GOLD_STACK := 10000
static func is_gold(it: Dictionary) -> bool:
	return String(it.get("base", "")) == GOLD_BASE

static func make_gold(uid: int, n: int) -> Dictionary:
	return {"uid": uid, "base": GOLD_BASE, "name": "금화", "slot": "material", "rarity": 0, "ilvl": 1, "atk": 0.0, "def": 0.0, "hp": 0.0, "n": maxi(1, n)}
## 한 칸에 겹쳐 쌓을 수 있는 수 (제련 재료 20개 · 잡동사니 10개까지) — 12-02 23:17: 재료 5 → 20
const STACK_MAX := {"spirit_ash": 20, "elite_core": 20, "blood_herb": 20, "life_moss": 20, "beast_essence": 20, "gold_coin": GOLD_STACK, "junk_nail": 10, "junk_bone": 10, "junk_cloth": 10, "junk_shard": 10}
static func stack_max(it: Dictionary) -> int:
	return int(STACK_MAX.get(String(it.get("base", "")), 1))

## 이 물건 하나에 든 개수 (겹친 재료)
static func count(it: Dictionary) -> int:
	return maxi(1, int(it.get("n", 1)))

static func make_mat(base_id: String, uid: int) -> Dictionary:
	var m: Dictionary = MATERIALS[base_id]
	return {"uid": uid, "base": base_id, "name": m["name"], "slot": "material", "rarity": int(m["rarity"]), "ilvl": 1, "atk": 0.0, "def": 0.0, "hp": 0.0}

static func is_orb(it: Dictionary) -> bool:
	return String(it.get("base", "")) == "soul_orb"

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
	if b == "soul":   # (12-02 팀장님) 혼도 원래 물건 크기 그대로 (2×1 장갑의 혼은 2×1)
		var of := soul_of(it)
		return base_size(of) if not of.is_empty() else Vector2i(1, 1)
	if RUNES.has(b):
		return RUNE_SHAPES[clampi(int(it.get("rarity", 0)), 0, 2)]
	if BASE_SIZE.has(b):
		return BASE_SIZE[b]
	return SLOT_SIZE.get(String(it.get("slot", "")), Vector2i(1, 1))

## 가방에서 차지하는 칸. rot(0~3, 90도씩)이 홀수면 가로·세로가 바뀐다.
static func size(it: Dictionary) -> Vector2i:
	var sz := base_size(it)
	return Vector2i(sz.y, sz.x) if int(it.get("rot", 0)) % 2 == 1 else sz

## 가방을 메면 늘어나는 칸 수 (12-02 19:27 팀장님: 줄 단위 → 칸 단위, 가방마다 범위 안 무작위)
## 칸 수가 안 적힌 옛 가방은 범위의 가장 큰 값으로 본다
static func bag_cells(it: Dictionary) -> int:
	var b := String(it.get("base", ""))
	if not BASES.has(b) or not (BASES[b] as Dictionary).has("cells"):
		return 0
	var rg: Array = BASES[b]["cells"]
	return clampi(int(it.get("cells", rg[1])), int(rg[0]), int(rg[1]))

const BASES := {
	# 가방: 메면 칸과 들 수 있는 무게가 늘어난다. 큰 가방은 조금 느려진다.
	# cells = [가장 적게, 가장 많이]. 주울 때 범위 안에서 고르게 뽑는다
	"bag_starter": {"name": "초심자의 허리 주머니", "slot": "bag", "cells": [2, 2]},   # 잡화점 전용 · 되팔면 1골드
	"bag_pouch": {"name": "허리 주머니", "slot": "bag", "cells": [2, 3]},
	"bag_satchel": {"name": "여행 가방", "slot": "bag", "cells": [4, 7]},
	"bag_raider": {"name": "약탈자 배낭", "slot": "bag", "cells": [8, 10]},
}
const BAG_IDS := ["bag_pouch", "bag_satchel", "bag_raider"]

const ICONS := {"sword_worn": "sword_worn", "sword_steel": "sword_steel", "shield_wood": "shield_wood", "shield_iron": "shield_iron", "armor_leather": "armor_leather", "armor_chain": "armor_leather", "helm_hood": "helm_iron", "helm_iron": "helm_iron", "bag_starter": "bag_pouch", "bag_pouch": "bag_pouch", "bag_satchel": "bag_satchel", "bag_raider": "bag_raider",
	"gold_ring": "gold_ring", "rune_destroy": "rune_destroy", "soul_orb": "soul_orb", "spirit_ash": "spirit_ash", "elite_core": "elite_core", "gold_coin": "gold_coin", "blood_herb": "blood_herb", "life_moss": "life_moss", "beast_essence": "beast_essence", "ring_beast": "ring_beast", "ring_wind": "ring_wind", "ring_frost": "ring_frost", "ring_time": "ring_time", "ring_lamp": "ring_lamp", "rune_guard": "rune_guard", "rune_life": "rune_life", "rune_fortune": "rune_fortune", "gem_ruby": "gem_ruby", "gold_cup": "gold_cup", "gem_sapphire": "gem_sapphire", "gold_bar": "gold_bar", "gold_crown": "gold_crown", "junk_nail": "junk_nail", "junk_bone": "junk_bone", "junk_cloth": "junk_cloth", "junk_shard": "junk_shard"}

## 따로 그린 혼 그림이 있는지 (assets/icons/○○_soul.png)
static func has_soul_icon(base_icon: String) -> bool:
	return ResourceLoader.exists("res://assets/icons/" + base_icon + "_soul.png")

static func icon(it: Dictionary) -> String:
	if is_soul(it):
		# 혼 그림(○○_soul)이 따로 그려져 있으면 그것을, 없으면 원래 그림(+푸른빛 효과)을 쓴다
		var b := icon(soul_of(it))
		return b + "_soul" if has_soul_icon(b) else b
	var rb := String(it.get("base", ""))
	if RUNES.has(rb):
		return "%s_%d" % [String(RUNES[rb]["icon"]), clampi(int(it.get("rarity", 0)), 0, 2)]
	if is_gear(it):   # 방어구: 부위_재질 (초심자 장비는 천 그림)
		return "%s_%d" % [String(it["slot"]), 0 if is_starter(it) else clampi(int(it.get("rarity", 0)), 0, 2)]
	return String(ICONS.get(String(it.get("base", "")), "book"))

static func make(base_id: String, rarity: int, ilvl: int, uid: int) -> Dictionary:
	if base_id.begins_with("gear_"):
		return make_gear(base_id.substr(5), rarity, ilvl, uid)
	if STARTER.has(base_id):
		return make_starter(base_id, uid)
	if OLD_GEAR.has(base_id):
		return make_gear(String(OLD_GEAR[base_id]), rarity, ilvl, uid)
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
		var crg: Array = b["cells"]
		it["cells"] = randi_range(int(crg[0]), int(crg[1]))
	return it

static func random_drop(ilvl: int, uncommon_chance: float, uid: int, rare_chance := 0.0) -> Dictionary:
	# 가방은 드물게 (5%), 좋은 상자·정예일수록 큰 가방
	if randf() < 0.05:
		var bx := randf() + uncommon_chance * 0.5
		return make("bag_raider" if bx > 1.05 else ("bag_satchel" if bx > 0.6 else "bag_pouch"), 0, 1, uid)
	var rarity := 1 if randf() < uncommon_chance else 0
	if randf() < rare_chance:
		rarity = 2   # 희귀: 희귀 상자에서만 나온다
	# (12-02) 룬 40% · 반지 15% · 방어구 45% (투구·갑옷·장갑·신발 똑같이)
	var roll := randf()
	if roll < 0.40:
		return random_rune(rarity, uid)
	if roll < 0.55:
		return random_ring(rarity, uid)
	return random_gear(rarity, maxi(1, ilvl), uid)

static func stat_text(it: Dictionary) -> String:
	var parts: Array[String] = []
	if is_soul(it):
		for sp: String in stat_text(soul_of(it)).split("  ", false):
			if not sp.begins_with("크기") and not sp.begins_with("같은 룬"):
				parts.append(sp)
		return "능력 꺼짐  ·  모르칸의 「혼 되살리기」로 되돌리면 돌아옴: %s  (%d골드)" % ["  ".join(parts), soul_cost(it)]
	if is_gold(it):
		return "금화 %d개 (한 칸에 %d개까지) · 상인·모르칸에게 쓰는 돈. 쓰러지면 가방 속 금화는 잃습니다" % [count(it), stack_max(it)]
	if is_orb(it):
		return "희귀 재료 · 소울 랜턴 7단계부터 필요  (가방·창고에 있으면 모르칸이 씀)"
	if MATERIALS.has(String(it.get("base", ""))):
		return "재료 %d개 (한 칸에 %d개까지) · %s" % [count(it), stack_max(it), String(MATERIALS[String(it["base"])]["desc"])]
	if is_junk(it):
		return "잡동사니 %d개 (한 칸에 %d개까지) · 상인에게 팔면 %d 골드" % [count(it), stack_max(it), sell_price(it)]
	if is_valuable(it):
		var vs := size(it)
		return "귀중품 · 상인에게 팔면 %d 골드  크기 %d×%d" % [sell_price(it), vs.x, vs.y]
	if is_ring(it):
		var gd: Dictionary = RINGS.get(String(it.get("base", "")), {})
		if not gd.is_empty():
			parts.append("%s %s" % [String(gd["label"]), String(gd["fmt"]) % float(it.get(String(gd["stat"]), 0.0))])
		if it.has("sp"):
			parts.append(String(RING_SPECIALS.get(String(it["sp"]), "")))
		return "  ".join(parts)
	if is_rune(it):
		for k: String in rune_opts(it):
			var inf: Dictionary = RUNE_STAT_INFO[k]
			parts.append("%s %s" % [String(inf["label"]), String(inf["fmt"]) % float(it.get(k, 0.0))])
		var rs := size(it)
		parts.append("크기 %d×%d" % [rs.x, rs.y])
		if not String(it.get("base", "")) in RUNE_NO_HALF:
			parts.append("같은 룬 두 번째부터 절반")
		return "  ".join(parts)
	if is_gear(it):
		for k: String in gear_stats(it):
			var gi: Dictionary = GEAR_STAT_INFO[k]
			var v: float = float(it[k])
			parts.append("%s %s" % [String(gi["label"]), (String(gi["fmt"]) % int(roundf(v))) if k == "hp" else (String(gi["fmt"]) % v)])
		var gs := size(it)
		parts.append("크기 %d×%d" % [gs.x, gs.y])
		if is_starter(it):
			parts.append("초심자 장비 (고정 수치)")
		return "  ".join(parts)
	if float(it.get("atk", 0)) > 0: parts.append("공격 +%d" % int(it["atk"]))
	if float(it.get("def", 0)) > 0: parts.append("방어 +%d" % int(it["def"]))
	if float(it.get("hp", 0)) > 0: parts.append("생명 +%d" % int(it["hp"]))
	if String(it.get("slot", "")) == "bag":
		parts.append("가방 +%d칸" % bag_cells(it))
		if is_starter(it):
			parts.append("초심자 장비 (고정 칸 수)")
	var sz := size(it)
	parts.append("크기 %d×%d" % [sz.x, sz.y])
	return "  ".join(parts)

static func title(it: Dictionary) -> String:
	if is_soul(it):
		return "[혼] %s" % it["name"]
	if is_gold(it):
		return "금화 %d" % count(it)
	if is_material(it):
		return "[재료] %s" % it["name"]
	if is_junk(it):
		return "[잡동사니] %s" % it["name"]
	if is_valuable(it):
		return "[귀중품] %s" % it["name"]
	return "[%s] %s" % [RARITY_NAMES[clampi(int(it["rarity"]), 0, 2)], it["name"]]

static func color(it: Dictionary) -> Color:
	if is_soul(it):
		return SOUL_COLOR
	if is_orb(it):
		return ORB_COLOR
	return RARITY_COLORS[clampi(int(it["rarity"]), 0, 2)]

static func power(it: Dictionary) -> float:
	if is_ring(it):
		return float(it.get("killheal", 0)) * 4.0 + float(it.get("speed", 0)) * 2.5 + float(it.get("frost", 0)) * 1.2 + float(it.get("cdr", 0)) * 2.5 + float(it.get("light", 0)) * 18.0 + (10.0 if it.has("sp") else 0.0)
	if is_rune(it):
		return float(it.get("atk", 0)) * 4.0 + float(it.get("pen", 0)) * 0.4 + float(it.get("elite", 0)) * 0.8 \
			+ float(it.get("def", 0)) * 4.0 + float(it.get("hp", 0)) * 0.4 + float(it.get("dr", 0)) * 2.0 \
			+ float(it.get("aspd", 0)) * 1.2 + float(it.get("crit", 0)) * 2.0 + float(it.get("critdmg", 0)) * 0.5
	return float(it.get("atk", 0)) * 2.5 + float(it.get("def", 0)) * 2.0 + float(it.get("hp", 0)) * 0.25 + float(it.get("aspd", 0)) * 1.2 + float(it.get("speed", 0)) * 2.5 + float(bag_cells(it)) * 2.8

## 상인에게 팔 때 받는 값 (메인 능력 「흥정꾼」만큼 더 받는다)
static func sell_price(it: Dictionary) -> int:
	var ml := Engine.get_main_loop() as SceneTree
	var g: Node = ml.root.get_node_or_null("Game") if ml else null
	var k: float = g.call("sell_mult") if g else 1.0
	if is_gold(it):
		return 0   # 금화는 팔 수 없다
	if is_starter(it) or is_soul(it):
		return 1
	return int(roundf(float(base_price(it)) * k))

## 물건 자체의 값 (흥정꾼 전). 상점에서 사는 값은 이것을 기준으로 한다
static func base_price(it: Dictionary) -> int:
	if is_soul(it):
		return 1   # 혼: 팔면 1골드
	if MATERIALS.has(String(it.get("base", ""))):
		return int(MATERIALS[String(it["base"])]["price"]) * count(it)
	if is_material(it):
		return 30
	if is_junk(it):
		return int(it.get("value", 2)) * count(it)   # 잡동사니는 겹친 개수만큼
	if is_valuable(it):
		return int(it.get("value", 50))
	if is_starter(it):
		return 1   # 초심자 장비: 되팔면 1골드 (사서 되파는 구멍 막기)
	return int(4 + power(it) * ([1.0, 1.5, 2.5][clampi(int(it["rarity"]), 0, 2)] as float))
