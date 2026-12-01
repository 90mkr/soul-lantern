class_name ItemDB
## 아이템 정의. 1차 버전은 일반·고급 두 등급만 (희귀 이상은 나중에 확장).

const RARITY_NAMES := ["일반", "고급", "희귀"]
const RARITY_COLORS := [Color(0.84, 0.84, 0.8), Color(0.42, 0.86, 0.5), Color(0.45, 0.68, 1.0)]
const SLOT_NAMES := {"rune": "룬", "armor": "갑옷", "helm": "투구", "bag": "가방", "valuable": "귀중품", "material": "재료", "ring": "반지", "weapon": "무기", "shield": "방패"}
const SLOTS := ["rune", "armor", "helm", "ring", "bag"]
## 룬 판: 가로 4 x 세로 2 = 8칸. 룬마다 모양(칸 크기)이 있어 칸이 허락하는 만큼 낀다 (작은 룬이면 8개까지)
const RUNE_DIMS := Vector2i(4, 2)
const OLD_RUNE_SLOTS := ["rune0", "rune1", "rune2", "rune3"]   # 예전 네 칸 (저장 파일 옮기기용)
## 물건이 가방에서 차지하는 칸 (가로, 세로). 저장 파일에 넣지 않고 그때그때 계산한다.
const SLOT_SIZE := {"ring": Vector2i(1, 1), "rune": Vector2i(1, 1), "armor": Vector2i(2, 2), "helm": Vector2i(2, 1), "bag": Vector2i(1, 1)}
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
## 마력은 없앴다 (2026-12-01): 모든 레이더스가 공격력 하나로 강해진다. 옛 비전의 룬 → 파괴의 룬
## 레이더스 고유 무기: 바꾸거나 잃지 않는다 (강화는 소울 랜턴 공격 각인)
const HERO_WEAPON := {
	"knight": {"name": "기사의 검과 방패", "atk": 5.0, "def": 2.0},
	"barbarian": {"name": "전투 도끼", "atk": 6.5, "def": 0.0},
	"rogue": {"name": "쌍단검", "atk": 5.5, "def": 0.5},
	"mage": {"name": "견습 지팡이", "atk": 5.0, "def": 0.5},
}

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
	"ring_thirst": {"name": "갈증의 반지", "stat": "leech", "label": "준 피해만큼 회복", "fmt": "%.1f%%", "vals": [0.5, 1.0, 1.5], "w": 18},
	"ring_time": {"name": "시간의 반지", "stat": "cdr", "label": "기술 대기 시간", "fmt": "-%.1f%%", "vals": [3.0, 5.0, 7.0], "w": 20},
	"ring_lamp": {"name": "등불의 반지", "stat": "light", "label": "내 둘레 빛", "fmt": "+%.1fm", "vals": [0.4, 0.6, 0.9], "w": 16},
}
const RING_ORDER := ["ring_beast", "ring_wind", "ring_thirst", "ring_time", "ring_lamp"]
## 희귀 반지 특수 효과 (하나가 무작위로 붙는다)
const RING_SPECIALS := {
	"hunt": "사냥꾼: 몬스터를 잡으면 3초 동안 이동 속도 +15%",
	"grit": "불굴: 생명이 30% 아래일 때 받는 피해 -20%",
	"treasure": "보물 사냥: 상자를 처음 열 때 최대 생명의 7% 회복",
}
const RING_STATS := ["killheal", "speed", "leech", "cdr", "light"]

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
	"spirit_ash": {"name": "혼령의 재", "rarity": 0, "price": 4, "desc": "중형 영혼 제련 재료 (영혼 100 + 재 3)"},
	"elite_core": {"name": "정예의 핵", "rarity": 1, "price": 12, "desc": "대형 영혼 제련 재료 (중형 영혼 3 + 핵 2)"},
}
## 한 칸에 겹쳐 쌓을 수 있는 수 (제련 재료 5개 · 잡동사니 10개까지)
const STACK_MAX := {"spirit_ash": 5, "elite_core": 5, "junk_nail": 10, "junk_bone": 10, "junk_cloth": 10, "junk_shard": 10}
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
	if RUNES.has(b):
		return RUNE_SHAPES[clampi(int(it.get("rarity", 0)), 0, 2)]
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
	"gold_ring": "gold_ring", "rune_destroy": "rune_destroy", "soul_orb": "soul_orb", "spirit_ash": "spirit_ash", "elite_core": "elite_core", "ring_beast": "ring_beast", "ring_wind": "ring_wind", "ring_thirst": "ring_thirst", "ring_time": "ring_time", "ring_lamp": "ring_lamp", "rune_guard": "rune_guard", "rune_life": "rune_life", "rune_fortune": "rune_fortune", "gem_ruby": "gem_ruby", "gold_cup": "gold_cup", "gem_sapphire": "gem_sapphire", "gold_bar": "gold_bar", "gold_crown": "gold_crown", "junk_nail": "junk_nail", "junk_bone": "junk_bone", "junk_cloth": "junk_cloth", "junk_shard": "junk_shard"}

static func icon(it: Dictionary) -> String:
	var rb := String(it.get("base", ""))
	if RUNES.has(rb):
		return "%s_%d" % [String(RUNES[rb]["icon"]), clampi(int(it.get("rarity", 0)), 0, 2)]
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
	# 가방은 드물게 (5%), 좋은 상자·정예일수록 큰 가방
	if randf() < 0.05:
		var bx := randf() + uncommon_chance * 0.5
		return make("bag_raider" if bx > 1.05 else ("bag_satchel" if bx > 0.6 else "bag_pouch"), 0, 1, uid)
	var rarity := 1 if randf() < uncommon_chance else 0
	if randf() < rare_chance:
		rarity = 2   # 희귀: 희귀 상자에서만 나온다
	# 룬 45% · 반지 15% · 갑옷·투구 40%
	var roll := randf()
	if roll < 0.45:
		return random_rune(rarity, uid)
	if roll < 0.6:
		return random_ring(rarity, uid)
	var ids: Array = []
	for k: String in BASES.keys():
		if not k.begins_with("bag_"):
			ids.append(k)
	var base_id: String = ids[randi() % ids.size()]
	return make(base_id, rarity, maxi(1, ilvl), uid)

static func stat_text(it: Dictionary) -> String:
	var parts: Array[String] = []
	if is_orb(it):
		return "희귀 재료 · 소울 랜턴 7단계부터 필요  (가방·창고·안전 주머니에 있으면 모르칸이 씀)"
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
	if float(it.get("atk", 0)) > 0: parts.append("공격 +%d" % int(it["atk"]))
	if float(it.get("def", 0)) > 0: parts.append("방어 +%d" % int(it["def"]))
	if float(it.get("hp", 0)) > 0: parts.append("생명 +%d" % int(it["hp"]))
	if String(it.get("slot", "")) == "bag":
		parts.append("가방 +%d줄 (%d칸)" % [bag_rows(it), bag_rows(it) * 5])
	var sz := size(it)
	parts.append("크기 %d×%d" % [sz.x, sz.y])
	return "  ".join(parts)

static func title(it: Dictionary) -> String:
	if is_material(it):
		return "[재료] %s" % it["name"]
	if is_junk(it):
		return "[잡동사니] %s" % it["name"]
	if is_valuable(it):
		return "[귀중품] %s" % it["name"]
	return "[%s] %s" % [RARITY_NAMES[clampi(int(it["rarity"]), 0, 2)], it["name"]]

static func color(it: Dictionary) -> Color:
	if is_orb(it):
		return ORB_COLOR
	return RARITY_COLORS[clampi(int(it["rarity"]), 0, 2)]

static func power(it: Dictionary) -> float:
	if is_ring(it):
		return float(it.get("killheal", 0)) * 4.0 + float(it.get("speed", 0)) * 2.5 + float(it.get("leech", 0)) * 7.0 + float(it.get("cdr", 0)) * 2.5 + float(it.get("light", 0)) * 18.0 + (10.0 if it.has("sp") else 0.0)
	if is_rune(it):
		return float(it.get("atk", 0)) * 4.0 + float(it.get("pen", 0)) * 0.4 + float(it.get("elite", 0)) * 0.8 \
			+ float(it.get("def", 0)) * 4.0 + float(it.get("hp", 0)) * 0.4 + float(it.get("dr", 0)) * 2.0 \
			+ float(it.get("aspd", 0)) * 1.2 + float(it.get("crit", 0)) * 2.0 + float(it.get("critdmg", 0)) * 0.5
	return float(it.get("atk", 0)) * 2.0 + float(it.get("def", 0)) * 2.0 + float(it.get("hp", 0)) * 0.25 + float(bag_rows(it)) * 14.0

## 상인에게 팔 때 받는 값 (메인 능력 「흥정꾼」만큼 더 받는다)
static func sell_price(it: Dictionary) -> int:
	var ml := Engine.get_main_loop() as SceneTree
	var g: Node = ml.root.get_node_or_null("Game") if ml else null
	var k: float = g.call("sell_mult") if g else 1.0
	return int(roundf(float(base_price(it)) * k))

## 물건 자체의 값 (흥정꾼 전). 상점에서 사는 값은 이것을 기준으로 한다
static func base_price(it: Dictionary) -> int:
	if MATERIALS.has(String(it.get("base", ""))):
		return int(MATERIALS[String(it["base"])]["price"]) * count(it)
	if is_material(it):
		return 30
	if is_junk(it):
		return int(it.get("value", 2)) * count(it)   # 잡동사니는 겹친 개수만큼
	if is_valuable(it):
		return int(it.get("value", 50))
	return int(4 + power(it) * ([1.0, 1.5, 2.5][clampi(int(it["rarity"]), 0, 2)] as float))
