extends Node
## 게임 상태(데이터)와 규칙 계산만 담당한다. 화면(캐릭터·UI)과 분리해 둔다.
## → 나중에 서버 저장·멀티플레이를 붙일 때 이 부분을 서버로 옮기기 쉽게 하기 위함.

signal changed
signal message(text: String, color: Color)
signal level_up(level: int)
signal run_level_up(level: int)

const SAVE_VERSION := 1
# ───────── 가방 격자 (다크 앤 다커·디아블로식): 물건마다 차지하는 칸 크기가 있고, 칸에 맞춰 넣는다 ─────────
const GRID_W := 5           # 가방 가로 칸 (시작 5 x 4 = 20칸)
const BAG_ROWS := 4         # (12-02) 2 → 4: 방어구가 커져서 (갑옷 2×3)
const STASH_W := 8
const STASH_ROWS := 8       # (12-02) 5 → 8
const BAG_UP_MAX := 3       # 은신처에서 늘리는 가방 줄
const STASH_UP_MAX := 6
const BAG_PRICE := 50       # 초심자의 허리 주머니 값 (12-02 19:27: 120 → 50, 5칸 → 2칸이 되어서)

func _bag_item() -> Dictionary:
	var eq: Dictionary = p.get("equip", {})
	return eq["bag"] if eq.has("bag") and typeof(eq["bag"]) == TYPE_DICTIONARY else {}

## 가방 칸 수 = 기본 4줄 + 은신처에서 늘린 줄 + 짐꾼(이번 판만 +1줄) + 멘 가방의 칸 (칸 단위)
func bag_cells_total() -> int:
	return (BAG_ROWS + int(p.get("bag_up", 0)) + perk("pack")) * GRID_W + ItemDB.bag_cells(_bag_item())

## 칸 수를 담는 데 필요한 줄 수. 마지막 줄은 일부만 열릴 수 있다 (오른쪽 끝이 막힌 칸)
func bag_rows() -> int:
	return int(ceil(float(bag_cells_total()) / float(GRID_W)))

func bag_blocked() -> int:
	return bag_rows() * GRID_W - bag_cells_total()

## 그 칸판의 막힌 칸 수. 가방만 해당 (막힌 칸이 있으면 가방은 5줄 이상이라 5×4인 상자 칸판과 헷갈리지 않는다)
func _blocked(dims: Vector2i) -> int:
	if dims.x == STASH_W and dims.y == stash_rows():
		return stash_rows() * STASH_W - stash_cells()   # 창고: 마지막 줄의 잠긴 칸
	if dims.x != GRID_W or dims == LOOT_DIMS:
		return 0
	var bl := bag_blocked()
	return bl if bl > 0 and dims.y == bag_rows() else 0

## (x, y)부터 sz 크기가 막힌 칸(마지막 줄 오른쪽 끝)에 걸치나
func _hits_blocked(x: int, y: int, sz: Vector2i, dims: Vector2i) -> bool:
	var bl := _blocked(dims)
	return bl > 0 and y + sz.y == dims.y and x + sz.x > dims.x - bl

# ───────── 메인 능력: 메인 레벨이 오르면 포인트 1개, 은신처(교관)에서 찍는다 ─────────
## 12-02 개편: 1단계는 맛보기만, 뒤 단계로 갈수록 포인트가 더 들고(1·2·3·3·3) 그만큼 크게 오른다
## vals: 단계별 「누적」 효과 / cost: 그 단계를 찍는 데 드는 포인트
## (예전 넉넉한 가방·비상 물약·빠른 손·행운·배움은 없앰 — 옛 저장은 포인트를 전부 돌려준다)
const SKILLS_VERSION := 2
const SKILL_ORDER := ["oil", "herb", "bargain", "light", "swift", "reroll", "soul"]
const SKILLS := {
	"oil": {"name": "기름통", "desc": "랜턴 기름", "fmt": "+%s초", "vals": [15, 45, 90, 150, 240], "cost": [1, 2, 3, 3, 3]},
	"herb": {"name": "약초 지식", "desc": "물약 회복량 (곱하기)", "fmt": "+%s%%", "vals": [3, 8, 15, 24, 35], "cost": [1, 2, 3, 3, 3]},
	"bargain": {"name": "흥정꾼", "desc": "상인에게 파는 값", "fmt": "+%s%%", "vals": [2, 5, 9, 14, 20], "cost": [1, 2, 3, 3, 3]},
	"light": {"name": "밝은 랜턴", "desc": "내 둘레 빛 거리 (기본 7m)", "fmt": "+%sm", "vals": [0.2, 0.5, 1.0, 1.6, 2.4], "cost": [1, 2, 3, 3, 3]},
	"swift": {"name": "날랜 걸음", "desc": "이동 속도", "fmt": "+%s%%", "vals": [2, 4, 7, 11, 15], "cost": [1, 2, 3, 3, 3]},
	"soul": {"name": "떠나지 않는 혼", "desc": "죽을 때 낀 장비·룬이 혼으로 남을 확률 (하나마다 따로)", "fmt": "%s%%", "vals": [5, 10, 16, 23, 30], "cost": [1, 2, 3, 3, 3]},   # (12-02) 이슈 #18
	"reroll": {"name": "다시 뽑기", "desc": "미궁 능력 다시 뽑기 (기본 판마다 1회)", "fmt": "+%s회", "vals": [1, 2, 4], "cost": [1, 2, 3]},
}
## (12-02) 안전 주머니는 없앴다. 옛 저장의 칸 이름 (옮기기용)
const OLD_SAFE_KEYS := ["safe", "safe2", "safe3"]

func skill(id: String) -> int:
	return int((p.get("skills", {}) as Dictionary).get(id, 0))

func skill_max(id: String) -> int:
	return (SKILLS[id]["vals"] as Array).size()

## n단계까지 찍었을 때의 누적 효과 (0단계면 기본값 또는 0)
func skill_value_at(id: String, n: int) -> float:
	var sk: Dictionary = SKILLS[id]
	if n <= 0:
		return float(sk.get("base", 0))
	var vals: Array = sk["vals"]
	return float(vals[mini(n, vals.size()) - 1])

func skill_val(id: String) -> float:
	return skill_value_at(id, skill(id))

## 보여 줄 글자 (0.5m처럼 소수가 있으면 소수로)
func skill_text(id: String, n: int) -> String:
	var v := skill_value_at(id, n)
	var s := ("%.1f" % v) if absf(v - roundf(v)) > 0.001 else str(int(roundf(v)))
	return String(SKILLS[id]["fmt"]) % s

## 다음 단계(n+1)를 찍는 데 드는 포인트
func skill_cost(id: String, n: int) -> int:
	var c: Array = SKILLS[id]["cost"]
	return int(c[n]) if n < c.size() else 0

## n단계까지 찍는 데 든 포인트 합
func skill_spent(id: String, n: int) -> int:
	var s := 0
	for i in mini(n, skill_max(id)):
		s += skill_cost(id, i)
	return s

func skill_points() -> int:
	var used := 0
	for k: String in (p.get("skills", {}) as Dictionary):
		if SKILLS.has(k):
			used += skill_spent(k, skill(k))
	# 랜턴으로 옮겨 간 옛 전투 능력 포인트는 돌려주지 않는다 (두 번 받는 것 방지)
	return maxi(0, level() - 1 - used - int(p.get("moved_pts", 0)))

func skill_up(id: String) -> bool:
	var n := skill(id)
	if in_raid() or n >= skill_max(id) or skill_points() < skill_cost(id, n):
		return false
	if not p.has("skills"):
		p["skills"] = {}
	p["skills"][id] = n + 1
	p["hp"] = minf(float(p["hp"]), max_hp())
	save()
	changed.emit()
	return true

## 찍은 능력 전부 되돌리기 (은신처에서 언제든 무료)
func skill_reset() -> bool:
	if in_raid():
		return false
	p["skills"] = {}
	if not _all_inside("bag"):
		_repack("bag")
	p["hp"] = minf(float(p["hp"]), max_hp())
	save()
	changed.emit()
	return true

## 흥정꾼: 상인에게 파는 값 배율
func sell_mult() -> float:
	return 1.0 + 0.01 * skill_val("bargain")

# ───────── 소울 랜턴 (12-02 개편: 「장비로 싸우고, 랜턴으로 버틴다」) ─────────
## ① 랜턴 본체 (10단계): 기름·빛 + 3·6·10단계 해금. 실패 없음
## ② 부위 영혼 (10단계): 1~3단계는 깡수치, 4단계부터 낀 장비 능력 %. 6단계부터 확률
## ③ 각인: 부위 영혼 5·10단계에서 둘 중 하나를 고른다 (모르칸에게 200골드 내면 바꿈)
## 재료는 「다 키우는 데 약 200판」(1~5단계 약 30판 · 8단계까지 약 100판)에 맞췄다
const LANTERN_ORDER := ["gloves", "armor", "helm", "boots", "ring"]
const LANTERN := {
	"gloves": {"name": "장갑의 영혼", "stat": "장갑", "on": "공격력 + 낀 장갑의 공격·공격 속도", "flat": 1.0, "flat_label": "공격력", "flat_fmt": "+%.0f", "pct": [7, 14, 21, 28, 36, 43, 50], "fmt": "+%.0f%%", "color": Color(0.9, 0.42, 0.38), "icon": "gloves"},
	"armor": {"name": "갑옷의 영혼", "stat": "갑옷", "on": "방어 + 낀 갑옷의 방어·생명", "flat": 0.5, "flat_label": "방어", "flat_fmt": "+%.1f", "pct": [5, 10, 15, 20, 26, 31, 36], "fmt": "+%.0f%%", "color": Color(0.42, 0.62, 0.92), "icon": "armor"},
	"helm": {"name": "투구의 영혼", "stat": "투구", "on": "최대 생명 + 낀 투구의 방어·생명", "flat": 8.0, "flat_label": "최대 생명", "flat_fmt": "+%.0f", "pct": [5, 10, 15, 20, 26, 31, 36], "fmt": "+%.0f%%", "color": Color(0.42, 0.78, 0.55), "icon": "helm"},
	"boots": {"name": "신발의 영혼", "stat": "신발", "on": "방어 + 낀 신발의 방어·이동 속도", "flat": 0.3, "flat_label": "방어", "flat_fmt": "+%.1f", "pct": [5, 10, 15, 20, 26, 31, 36], "fmt": "+%.0f%%", "color": Color(0.82, 0.62, 0.4), "icon": "boots"},
	"ring": {"name": "반지의 영혼", "stat": "반지", "on": "치명타 확률 + 낀 반지의 능력", "flat": 0.3, "flat_label": "치명타 확률", "flat_fmt": "+%.1f%%", "pct": [3, 7, 10, 14, 18, 21, 25], "fmt": "+%.0f%%", "color": Color(0.86, 0.72, 0.4), "icon": "ring"},
}
## 옛 각인 → 부위 영혼 (같은 단계로 옮김)
const LANTERN_OLD := {"atk": "gloves", "def": "armor", "hp": "helm", "weapon": "gloves"}   # (12-02) 무기의 영혼 → 장갑의 영혼
const LANTERN_MAX := 10
const LANTERN_FLAT_TO := 3      # 깡수치는 3단계까지
const LANTERN_PCT_FROM := 4     # 이 단계부터 %가 붙는다
## n단계에 도전할 때 성공 확률(%). 실패해도 단계는 안 내려간다
const LANTERN_CHANCE := [100, 100, 100, 100, 100, 80, 70, 60, 50, 40]
const LANTERN_PITY := 5         # 같은 부위에서 실패할 때마다 다음 확률 +5%p (성공하면 초기화)
const ORB_FROM := 7             # 이 단계부터는 영혼 구슬도 넣어야 한다 (단계 알갱이 표시용)
const LANTERN_V := 2            # 12-02 개편 (옛 20단계 → 절반 올림)
## 부위 영혼 n단계로 올릴 때 드는 것 {souls, mid, big, orb}
const LANTERN_NEED := {
	1: {"souls": 40}, 2: {"souls": 80}, 3: {"souls": 120},
	4: {"mid": 1}, 5: {"mid": 2},
	6: {"big": 1}, 7: {"big": 1, "orb": 1}, 8: {"big": 2, "orb": 1}, 9: {"big": 2, "orb": 1},
	10: {"big": 3, "orb": 2},
}
## 랜턴 본체
const CORE_MAX := 10
const CORE_OIL := 20.0          # 단계마다 기름 +20초
const CORE_LIGHT := 0.1         # 단계마다 빛 +0.1m
const CORE_SOUL_LV := 6         # 영혼 거두기: 탈출 영혼 +10%
const CORE_EMBER_LV := 10       # 꺼지지 않는 불씨
const CORE_UNLOCK := {
	3: ["남겨진 랜턴", "죽으면 다음 출격 한 번, 죽은 층에서 잃은 장비 하나를 되찾을 기회 (다음 업데이트)"],
	6: ["영혼 거두기", "탈출할 때 가져온 영혼 +10%"],
	10: ["꺼지지 않는 불씨", "판마다 한 번, 죽을 피해를 받으면 생명 1로 버팀"],
}
const CORE_NEED := {
	1: {"souls": 60}, 2: {"souls": 120}, 3: {"mid": 1}, 4: {"mid": 1}, 5: {"mid": 2},
	6: {"big": 1}, 7: {"big": 1, "orb": 1}, 8: {"big": 2, "orb": 1}, 9: {"big": 2, "orb": 1}, 10: {"big": 3, "orb": 2},
}
## 각인: 부위마다 5·10단계에 둘 중 하나 [id, 이름, 설명]
const INSCRIBE_SWAP_GOLD := 200
const INSCRIBE := {
	"gloves": {5: [["rapid", "연타", "치명타가 나면 3초 동안 공격 속도 +15%"], ["prey", "사냥", "정예·보스에게 주는 피해 +12%"]],
		10: [["execute", "처형", "생명 30% 아래 적에게 주는 피해 +20%"], ["blood", "피 냄새", "처치할 때마다 3초 동안 공격력 +6% (3번까지 겹침)"]]},
	"armor": {5: [["brace", "버팀", "내 생명 30% 아래에서 받는 피해 −15%"], ["herb", "약초", "물약 회복 +25%"]],
		10: [["thorns", "가시", "받은 피해의 30%를 때린 몬스터에게 되돌림"], ["regen", "재생", "5초 동안 안 맞으면 초당 최대 생명 1% 회복"]]},
	"helm": {5: [["sense", "직감", "함정이 2m 더 멀리서 보이고, 함정 피해 −30%"], ["calm", "침착", "독 웅덩이·독가스·독안개 피해 −30%"]],
		10: [["darkeye", "어둠눈", "덤불 속 몬스터가 3.5m에서 보임"], ["steady", "불굴", "느려지는 시간 −40%"]]},
	"boots": {5: [["wade", "물살", "물과 독 웅덩이에서 느려지지 않음"], ["sneak", "잠행", "덤불 안에서 이동 속도 +20%"]],
		10: [["sprint", "질주", "전투가 아닐 때 이동 속도 +12%"], ["hush", "발소리 죽이기", "몬스터가 알아차리는 거리 −20%"]]},
	"ring": {5: [["keen", "눈썰미", "상자에서 고급 이상이 나올 확률 +10%"], ["harvest", "수확", "정예를 잡으면 영혼 +2"]],
		10: [["sharp", "날카로운 눈", "치명타 피해 +15%"], ["ember", "불씨 나누기", "기술 대기 시간 −8%"]]},
}
# 영혼 얻기 (탈출해야 확정, 죽으면 이번 판 영혼 0)
const SOUL_NORMAL := 1
const SOUL_ELITE := 5
const SOUL_BOSS := 30
const SOUL_SPIDER := 25       # 강철 거미
const SOUL_MEGA := 60
const SOUL_FLOOR := 10          # 2층부터 새 층 처음 도착: 10 × 층수 (1층은 없음)

func lantern(id: String) -> int:
	return mini(LANTERN_MAX, int((p.get("lantern", {}) as Dictionary).get(id, 0)))

## n단계의 % (4단계부터)
func lantern_value_at(id: String, n: int) -> float:
	if n < LANTERN_PCT_FROM:
		return 0.0
	return float((LANTERN[id]["pct"] as Array)[mini(n, LANTERN_MAX) - LANTERN_PCT_FROM])

func lantern_val(id: String) -> float:
	return lantern_value_at(id, lantern(id))

## n단계의 깡수치 (3단계까지만 오른다)
func lantern_flat_at(id: String, n: int) -> float:
	return float(LANTERN[id]["flat"]) * float(mini(n, LANTERN_FLAT_TO))

func lantern_flat(id: String) -> float:
	return lantern_flat_at(id, lantern(id)) if LANTERN.has(id) else 0.0

## n단계 효과 글: 「공격력 +3 · 장갑 +14%」
func lantern_text(id: String, n: int) -> String:
	if n <= 0:
		return "없음"
	var lt: Dictionary = LANTERN[id]
	var s := "%s %s" % [String(lt["flat_label"]), String(lt["flat_fmt"]) % lantern_flat_at(id, n)]
	if n >= LANTERN_PCT_FROM:
		s += " · %s %s" % [String(lt["stat"]), String(lt["fmt"]) % lantern_value_at(id, n)]
	return s

## 다음 단계 성공 확률(%) — 실패 보정 포함
func lantern_fails(id: String) -> int:
	return int((p.get("lantern_fail", {}) as Dictionary).get(id, 0))

func lantern_chance(id: String) -> int:
	var n := lantern(id) + 1
	if n > LANTERN_MAX:
		return 0
	return mini(100, int(LANTERN_CHANCE[n - 1]) + LANTERN_PITY * lantern_fails(id))

## 그 부위 배율 (1.0 = 강화 없음)
func soul_mult(id: String) -> float:
	return 1.0 + 0.01 * lantern_val(id) if LANTERN.has(id) else 1.0

# ───────── 랜턴 본체 ─────────
func core_lv() -> int:
	return mini(CORE_MAX, int(p.get("lantern_core", 0)))

func core_oil_at(n: int) -> float:
	return CORE_OIL * float(n)

func core_light_at(n: int) -> float:
	return CORE_LIGHT * float(n)

func core_text(n: int) -> String:
	if n <= 0:
		return "없음"
	return "기름 +%d초 · 빛 +%.1fm" % [int(core_oil_at(n)), core_light_at(n)]

func core_need() -> Dictionary:
	return CORE_NEED.get(core_lv() + 1, {})

## 본체 키우기 (실패 없음)
func core_up() -> bool:
	if in_raid() or core_lv() >= CORE_MAX or not has_need(core_need()):
		return false
	_pay(core_need(), true)
	p["lantern_core"] = core_lv() + 1
	save()
	changed.emit()
	return true

# ───────── 각인 ─────────
## 고른 각인: p["inscribe"][부위][단계] = 0 또는 1 (-1 = 아직 안 고름)
func inscribed(part: String, tier: int) -> int:
	var d: Dictionary = (p.get("inscribe", {}) as Dictionary).get(part, {})
	return int(d.get(str(tier), -1))

## 각인 효과가 켜져 있나 (id로). 매 프레임 불리므로 켜진 것만 모아 둔다 (저장할 때마다 새로 셈)
var _ins_cache := {}
var _ins_dirty := true
func ins_on(ins_id: String) -> bool:
	if _ins_dirty:
		_ins_dirty = false
		_ins_cache = {}
		for part: String in INSCRIBE:
			for tier: int in INSCRIBE[part]:
				var k := inscribed(part, tier)
				if k >= 0 and lantern(part) >= tier:
					_ins_cache[String(INSCRIBE[part][tier][k][0])] = true
	return _ins_cache.has(ins_id)

## 각인 효과에 쓰는 시각
var rapid_ms := 0      # 연타: 이 시각까지 공격 속도 +15%
var blood_ms := 0      # 피 냄새: 이 시각까지
var blood_n := 0       # 피 냄새 겹친 수 (최대 3)
func blood_bonus() -> float:
	return 0.06 * float(blood_n) if Time.get_ticks_msec() < blood_ms else 0.0

## 각인 고르기: 처음은 무료, 바꿀 땐 200골드
func ins_cost(part: String, tier: int) -> int:
	return 0 if inscribed(part, tier) < 0 else INSCRIBE_SWAP_GOLD

func inscribe(part: String, tier: int, idx: int) -> bool:
	if in_raid() or lantern(part) < tier or inscribed(part, tier) == idx:
		return false
	var cost := ins_cost(part, tier)
	if gold() < cost:
		return false
	pay(cost)
	if not p.has("inscribe"):
		p["inscribe"] = {}
	if not (p["inscribe"] as Dictionary).has(part):
		p["inscribe"][part] = {}
	p["inscribe"][part][str(tier)] = idx
	save()
	changed.emit()
	return true

## 아직 고르지 않은 각인이 있나 (단추에 점 표시)
func ins_pending(part: String) -> bool:
	for tier: int in [5, 10]:
		if lantern(part) >= tier and inscribed(part, tier) < 0:
			return true
	return false

## 재료가 얼마나 모자란가 {종류: 모자란 수}
func need_short(nd: Dictionary) -> Dictionary:
	var out := {}
	var have := {"souls": souls(), "mid": soul_mid(), "big": soul_big(), "orb": orbs()}
	for k: String in have:
		var want := int(nd.get(k, 0))
		if want > int(have[k]):
			out[k] = want - int(have[k])
	return out

## 모르칸의 제련 (돈 밝히는 제련사: 수수료는 여기서 받는다)
## 중형 영혼 = 영혼 100 + 혼령의 재 50 + 50골드 / 대형 영혼 = 중형 영혼 3 + 정예의 핵 15 + 200골드 (12-02 23:17: 재 3 → 50, 핵 2 → 15)
const CRAFT := {
	"mid": {"name": "중형 영혼", "souls": 100, "mat": "spirit_ash", "mat_n": 50, "gold": 50},
	"big": {"name": "대형 영혼", "mid": 3, "mat": "elite_core", "mat_n": 15, "gold": 200},
}

func need_for(n: int) -> Dictionary:
	return LANTERN_NEED.get(n, {})

func lantern_need(id: String) -> Dictionary:
	return need_for(lantern(id) + 1)

## (옛 이름 호환) 다음 단계 영혼 / 영혼 구슬
func lantern_cost(id: String) -> int:
	return int(lantern_need(id).get("souls", 0))

func lantern_orbs(id: String) -> int:
	return int(lantern_need(id).get("orb", 0))

func orbs_for(n: int) -> int:
	return int(need_for(n).get("orb", 0))

func soul_mid() -> int:
	return int(p.get("soul_mid", 0))

func soul_big() -> int:
	return int(p.get("soul_big", 0))

## 가진 재료 수: 창고·가방 (은신처에서 셈)
func count_base(base: String) -> int:
	var n := 0
	for src: String in ["stash", "bag"]:
		for it: Dictionary in _list(src):
			if String(it.get("base", "")) == base:
				n += ItemDB.count(it)
	return n

## 재료 쓰기: 창고 → 가방 순서 (겹친 묶음은 개수만 줄인다)
func use_base(base: String, n: int) -> void:
	for src: String in ["stash", "bag"]:
		var lst := _list(src)
		for it: Dictionary in lst.duplicate():
			if n <= 0:
				return
			if String(it.get("base", "")) == base:
				var c := ItemDB.count(it)
				if c > n:
					it["n"] = c - n
					return
				lst.erase(it)
				n -= c

## 겹치기: it를 list 안의 같은 재료 묶음에 채워 넣는다. 다 들어가면 true (남으면 it["n"]이 남은 수)
func merge_into(list: Array, it: Dictionary) -> bool:
	var mx := ItemDB.stack_max(it)
	if mx <= 1:
		return false
	for o: Dictionary in list:
		if o == it or int(o["uid"]) == int(it["uid"]) or String(o.get("base", "")) != String(it.get("base", "")):
			continue
		var room := mx - ItemDB.count(o)
		if room <= 0:
			continue
		var mv := mini(room, ItemDB.count(it))
		o["n"] = ItemDB.count(o) + mv
		it["n"] = ItemDB.count(it) - mv
		if int(it["n"]) <= 0:
			return true
	return false

## 끌어다 같은 재료 묶음 위에 놓기: 들어가는 만큼 합친다 (남는 것은 제자리). 합친 게 있으면 true
func merge_onto(uid: int, src: String, target_uid: int, dst: String) -> bool:
	var it := {}
	for o: Dictionary in _list(src):
		if int(o["uid"]) == uid:
			it = o
	var tg := {}
	for o2: Dictionary in _list(dst):
		if int(o2["uid"]) == target_uid:
			tg = o2
	if it.is_empty() or tg.is_empty() or uid == target_uid or String(it.get("base", "")) != String(tg.get("base", "")) or ItemDB.stack_max(tg) <= 1:
		return false
	var room := ItemDB.stack_max(tg) - ItemDB.count(tg)
	if room <= 0:
		return false
	var mv := mini(room, ItemDB.count(it))
	tg["n"] = ItemDB.count(tg) + mv
	it["n"] = ItemDB.count(it) - mv
	if int(it["n"]) <= 0:
		_list(src).erase(it)
	changed.emit()
	return true

## 칸판 정리: 같은 재료는 묶고, 큰 것부터 다시 채운다 (창고 정리 단추)
func tidy(src: String) -> void:
	var lst := _list(src)
	for it: Dictionary in lst.duplicate():
		if lst.has(it) and ItemDB.stack_max(it) > 1:
			var rest: Array = lst.filter(func(o: Dictionary) -> bool: return o != it)
			if merge_into(rest, it):
				lst.erase(it)
	sort_grid(src)
	save()

func orbs() -> int:
	return count_base("soul_orb")

## 이 재료가 충분한가
func has_need(nd: Dictionary) -> bool:
	return souls() >= int(nd.get("souls", 0)) and soul_mid() >= int(nd.get("mid", 0)) and soul_big() >= int(nd.get("big", 0)) and orbs() >= int(nd.get("orb", 0))

func can_craft(kind: String) -> bool:
	var c: Dictionary = CRAFT[kind]
	return not in_raid() and souls() >= int(c.get("souls", 0)) and soul_mid() >= int(c.get("mid", 0)) and count_base(String(c["mat"])) >= int(c["mat_n"]) and gold() >= int(c["gold"])

## 제련: 중형·대형 영혼 만들기 (만든 것은 숫자로 보관 → 잃지 않음)
func craft(kind: String) -> bool:
	if not can_craft(kind):
		return false
	var c: Dictionary = CRAFT[kind]
	p["souls"] = souls() - int(c.get("souls", 0))
	p["soul_mid"] = soul_mid() - int(c.get("mid", 0))
	use_base(String(c["mat"]), int(c["mat_n"]))
	pay(int(c["gold"]))
	var key := "soul_mid" if kind == "mid" else "soul_big"
	p[key] = int(p.get(key, 0)) + 1
	save()
	changed.emit()
	return true

## (예전 마력 각인 자리) 잠긴 각인 없음
func lantern_locked(_id: String) -> bool:
	return false

func souls() -> int:
	return int(p.get("souls", 0))

func raid_souls() -> int:
	return int(raid.get("souls", 0)) if in_raid() else 0

func add_raid_souls(n: int) -> void:
	if in_raid() and n > 0:
		# 영혼 수확: %만큼 더 (1처럼 작은 수는 확률로 1 더)
		var f := float(n) * (1.0 + 0.01 * perk_val("soulreap"))
		raid["souls"] = raid_souls() + int(floorf(f)) + (1 if randf() < f - floorf(f) else 0)
		changed.emit()

## 지금 새길 수 있는 각인이 하나라도 있나
func can_any_lantern() -> bool:
	for id: String in LANTERN_ORDER:
		if lantern(id) < LANTERN_MAX and has_need(lantern_need(id)):
			return true
	return false

## 재료 내기 (orb=false면 영혼 구슬은 남긴다: 실패했을 때)
func _pay(nd: Dictionary, orb: bool) -> void:
	p["souls"] = souls() - int(nd.get("souls", 0))
	p["soul_mid"] = soul_mid() - int(nd.get("mid", 0))
	p["soul_big"] = soul_big() - int(nd.get("big", 0))
	if orb:
		use_base("soul_orb", int(nd.get("orb", 0)))

## 영혼 넣기: 성공하면 true. 결과는 lantern_result 에 ("ok" 성공 / "fail" 실패 / "no" 못 함)
## 실패: 단계 그대로, 영혼류 재료만 사라지고 영혼 구슬은 돌려준다. 다음 확률 +5%p
var lantern_result := "no"
var lantern_sure := false   # 점검용: 켜면 항상 성공
func lantern_up(id: String) -> bool:
	lantern_result = "no"
	if in_raid() or lantern(id) >= LANTERN_MAX or not has_need(lantern_need(id)):
		return false
	var hp_before := max_hp()
	var nd := lantern_need(id)
	var win := lantern_sure or randf() * 100.0 < float(lantern_chance(id))
	_pay(nd, win)
	if not p.has("lantern_fail"):
		p["lantern_fail"] = {}
	if not win:
		p["lantern_fail"][id] = lantern_fails(id) + 1
		lantern_result = "fail"
		save()
		changed.emit()
		return false
	p["lantern_fail"][id] = 0
	if not p.has("lantern"):
		p["lantern"] = {}
	p["lantern"][id] = lantern(id) + 1
	p["hp"] = float(p["hp"]) + maxf(0.0, max_hp() - hp_before)
	p["hp"] = minf(float(p["hp"]), max_hp())
	lantern_result = "ok"
	save()
	changed.emit()
	return true

# ───────── 미궁 레벨: 들어갈 때마다 1부터. 몬스터를 잡아 오르고, 오를 때마다 능력 3개 중 하나를 고른다 ─────────
## 2026-12-01 개편: 단계별 「합계」를 표로 둔다 — 처음엔 조금씩, 단계가 오를수록 오르는 폭이 살짝 커진다 (복리 곡선)
## cat: 카드 위 분류 제목 / tier: 일반 · 희귀 · 전설 · 대가(좋은 점과 나쁜 점이 함께) / vals: 단계별 합계 / fmt: 보여 줄 꼴
## 한 번만 쓰는 카드(once)는 단계가 없고, max 번까지만 나온다
const PERK_ORDER := ["blade", "crit", "critdmg", "hunter", "execute", "crisis", "haste", "pact",
	"vital", "skin", "leech", "thorn", "potion", "trapwise", "aid", "lastbreath",
	"swift", "eye", "stealth", "oilsave", "gold", "soulreap", "pack", "oil", "greed"]
const PERK_CATS := ["공격", "생존", "탐험"]
const PERKS := {
	# ── 공격 ──
	"blade": {"name": "날카로운 칼날", "cat": "공격", "tier": "일반", "desc": "공격력", "fmt": "+%s%%", "vals": [5, 7, 11, 16, 22]},
	"crit": {"name": "급소 찌르기", "cat": "공격", "tier": "일반", "desc": "치명타 확률", "fmt": "+%s%%", "vals": [4, 6, 9, 13, 17]},
	"critdmg": {"name": "치명 일격", "cat": "공격", "tier": "희귀", "desc": "치명타 피해", "fmt": "+%s%%", "vals": [10, 14, 22, 32]},
	"hunter": {"name": "사냥 본능", "cat": "공격", "tier": "일반", "desc": "정예·보스에게 주는 피해", "fmt": "+%s%%", "vals": [5, 7, 11, 16]},
	"execute": {"name": "처형자", "cat": "공격", "tier": "일반", "desc": "생명 30% 이하인 적에게\n주는 피해", "fmt": "+%s%%", "vals": [8, 11, 18]},
	"crisis": {"name": "위기의 힘", "cat": "공격", "tier": "희귀", "desc": "내 생명 40% 이하일 때\n공격력", "fmt": "+%s%%", "vals": [8, 11, 18]},
	"haste": {"name": "숙련된 손놀림", "cat": "공격", "tier": "일반", "desc": "기술 재사용 시간", "fmt": "-%s%%", "vals": [4, 6, 9, 13, 17]},
	"pact": {"name": "피의 계약", "cat": "공격", "tier": "대가", "desc": "공격력 +10%\n대신 최대 생명 -7%", "once": true, "max": 1},
	# ── 생존 ──
	"vital": {"name": "끓는 생명력", "cat": "생존", "tier": "일반", "desc": "최대 생명", "fmt": "+%s%%", "vals": [6, 9, 14, 20, 27]},
	"skin": {"name": "강철 피부", "cat": "생존", "tier": "일반", "desc": "받는 피해", "fmt": "-%s%%", "vals": [4, 6, 9, 13]},
	"leech": {"name": "피의 갈증", "cat": "생존", "tier": "일반", "desc": "처치할 때 최대 생명 회복\n(정예·보스는 3배)", "fmt": "%s%%", "vals": [1, 1.4, 2.2]},
	"thorn": {"name": "가시 갑옷", "cat": "생존", "tier": "일반", "desc": "받은 피해를\n때린 몬스터에게 반사", "fmt": "%s%%", "vals": [10, 14, 22]},
	"potion": {"name": "물약 내성", "cat": "생존", "tier": "희귀", "desc": "물약 대기 시간", "fmt": "-%s초", "vals": [15, 25]},
	"trapwise": {"name": "함정 감각", "cat": "생존", "tier": "일반", "desc": "함정 피해\n빛 밖 함정도 희미하게 보임", "fmt": "-%s%%", "vals": [30, 45]},
	"aid": {"name": "응급 처치", "cat": "생존", "tier": "일반", "desc": "생명 30% 바로 회복", "once": true, "max": 3},
	"lastbreath": {"name": "마지막 숨결", "cat": "생존", "tier": "전설", "desc": "죽는 순간 한 번\n생명 20%로 버팁니다", "once": true, "max": 1},
	# ── 탐험 ──
	"swift": {"name": "가벼운 발", "cat": "탐험", "tier": "일반", "desc": "이동 속도", "fmt": "+%s%%", "vals": [3, 4, 7, 10]},
	"eye": {"name": "밝은 눈", "cat": "탐험", "tier": "일반", "desc": "내 둘레 빛 (보이는 거리)", "fmt": "+%sm", "vals": [0.5, 0.7, 1.1]},
	"stealth": {"name": "고요한 발걸음", "cat": "탐험", "tier": "일반", "desc": "몬스터가 나를 알아채는 거리", "fmt": "-%s%%", "vals": [5, 7, 11]},
	"oilsave": {"name": "기름 절약", "cat": "탐험", "tier": "일반", "desc": "랜턴 기름이 닳는 속도", "fmt": "-%s%%", "vals": [5, 7, 11]},
	"gold": {"name": "보물 사냥꾼", "cat": "탐험", "tier": "일반", "desc": "줍는 골드·귀중품이 나올 확률", "fmt": "+%s%%", "vals": [6, 8, 13, 19]},
	"soulreap": {"name": "영혼 수확", "cat": "탐험", "tier": "일반", "desc": "얻는 영혼", "fmt": "+%s%%", "vals": [5, 7, 11, 16]},
	"pack": {"name": "짐꾼", "cat": "탐험", "tier": "희귀", "desc": "이번 판 가방 +1줄 (5칸)\n넘친 물건은 돌아오면 창고로", "once": true, "max": 1},
	"oil": {"name": "기름 한 병", "cat": "탐험", "tier": "일반", "desc": "랜턴 기름 +45초 (바로 채움)", "once": true, "max": 3},
	"greed": {"name": "탐욕", "cat": "탐험", "tier": "대가", "desc": "상자가 15% 확률로 한 등급 위\n대신 몬스터 공격력 +10%", "once": true, "max": 1},
}
## 카드 등급별 뽑힐 무게 — 깊은 층일수록 희귀·전설이 잘 나온다
const PERK_TIER_W := {"일반": 10.0, "희귀": 5.0, "전설": 1.5, "대가": 2.5}
const PACT_ATK := 0.10
const PACT_HP := 0.07
const GREED_CHEST := 0.15
const GREED_MON := 0.10

func perk_max(id: String) -> int:
	var pk: Dictionary = PERKS[id]
	return int(pk["max"]) if pk.has("max") else (pk["vals"] as Array).size()

## 지금 단계의 합계 값 (안 찍었으면 0)
func perk_val(id: String) -> float:
	var n := perk(id)
	if n <= 0 or not (PERKS[id] as Dictionary).has("vals"):
		return 0.0
	var v: Array = PERKS[id]["vals"]
	return float(v[mini(n, v.size()) - 1])

## 카드에 보여 줄 값: 단계 있는 능력은 「합계」 (지금 → 다음)
func perk_line(id: String, lv: int) -> String:
	var pk: Dictionary = PERKS[id]
	if not pk.has("vals"):
		return ""
	var v: Array = pk["vals"]
	var x := float(v[clampi(lv, 1, v.size()) - 1])
	var t := str(int(x)) if is_equal_approx(x, roundf(x)) else str(snappedf(x, 0.1))
	return String(pk["fmt"]) % t

# ───────── 미궁 특성: 들어갈 때마다 무작위로 0~2개 ─────────
## (12-01 팀장님 B안: 보상 보정은 정말 험한 안개 두 개(황혼의 안개·몰려오는 독안개)만 +5%, 나머지는 0)
const MOD_ORDER := ["fog", "gas", "creep", "dusk", "blackout", "traps", "elites", "boss", "bounty", "quiet"]
const MODS := {
	"fog": {"name": "짙은 안개", "desc": "몬스터가 보이는 거리가 짧아집니다", "bad": true, "reward": 0.0},
	"gas": {"name": "독가스", "desc": "곳곳에서 독가스가 주기적으로 뿜어져 나옵니다", "bad": true, "reward": 0.0},
	"creep": {"name": "몰려오는 독안개", "desc": "1분 뒤부터 입구 쪽에서 독안개가 점점 퍼집니다", "bad": true, "reward": 0.05},
	"dusk": {"name": "황혼의 안개", "desc": "아무 데서나 갑자기 보랏빛 안개가 10초 동안 피어오릅니다. 안에서는 바로 앞만 보이고, 센 황혼의 혼령이 끝없이 나타납니다", "bad": true, "reward": 0.05},
	"blackout": {"name": "정전", "desc": "횃불이 모두 꺼져 있고 랜턴 기름이 빨리 닳습니다", "bad": true, "reward": 0.0},
	"traps": {"name": "함정 지대", "desc": "함정과 매복이 훨씬 많습니다", "bad": true, "reward": 0.0},
	"elites": {"name": "정예 소굴", "desc": "정예 몬스터가 아주 많습니다", "bad": true, "reward": 0.0},
	"boss": {"name": "무덤지기의 기척", "desc": "무덤지기가 반드시 나옵니다", "bad": true, "reward": 0.0},
	"bounty": {"name": "보물 풍년", "desc": "보물 방이 많고 상자 등급이 높습니다", "bad": false, "reward": 0.0},
	"quiet": {"name": "고요한 미궁", "desc": "몬스터가 적습니다", "bad": false, "reward": 0.0},
}

# ───────── 랜턴 시간 기믹: 2분 남으면 혼령이 달라붙는다 ─────────
## (12-02 팀장님: 「2분에만」 → 8분 짙어지는 어둠 · 4분 번지는 독안개 삭제. 미궁 특성 「몰려오는 독안개」는 그대로)
const TIME_STAGES := [
	{"at": 120.0, "name": "달라붙는 혼령", "desc": "혼령들이 랜턴 냄새를 맡고 하나둘 달라붙습니다"},
]
const HUNTER_MAX := 5   # 달라붙는 혼령: 한 번에 살아 있는 최대 수 (잡으면 다시 나온다)
## 달라붙는 혼령이 나오는 간격 (12-02 팀장님: 2분 남음 15초 → 1분 남음 10초 → 30초 남음 7초)
func hunter_every(oil: float) -> float:
	if oil > 60.0:
		return 15.0
	if oil > 30.0:
		return 10.0
	return 7.0

## 지금 단계 (0 = 아직 없음, 1 = 달라붙는 혼령)
func time_stage() -> int:
	return mini(int(raid.get("tstage", 0)), TIME_STAGES.size()) if in_raid() else 0

## 독안개가 퍼지는 중인가 (미궁 특성 「몰려오는 독안개」만)
func creep_on() -> bool:
	return has_mod("creep")

## 포기하고 탈출: 죽은 것과 같이 들고 간 것을 모두 잃고 보상도 없다. 대신 메인 경험치는 깎이지 않는다
func give_up_raid() -> Dictionary:
	var r := die_in_raid(false)
	r["gave_up"] = true
	return r

## 갈림길·특별한 방(상인·보물 창고·등불 샘·무덤지기 방)에서는 미궁 특성이 적용되지 않는다 (main.goto_zone이 켜고 끈다)
var mods_off := false
func has_mod(id: String) -> bool:
	return in_raid() and not mods_off and (raid.get("mods", []) as Array).has(id)

## 보상 배율: 험한 안개 특성의 작은 보상을 더한다 (골드·미궁 경험치·탈출 경험치·상자 등급)
func reward_mult() -> float:
	var k := 1.0
	for id: String in (raid.get("mods", []) if not mods_off else []):
		k += float(MODS[id]["reward"])
	return clampf(k, 1.0, 1.1)   # 안개 두 개가 겹쳐도 +10%까지 (12-01 B안)

## (12-02 팀장님) 층마다 새로 굴린다. skip = 바로 앞 층에 나온 특성 (연달아 같은 특성이 나오지 않게 뺀다)
func _roll_mods(skip: Array = [], floor_d := 2) -> Array:
	if floor_d <= 1:
		return []   # (12-02 23:17 팀장님) 1층에는 미궁 특성이 나오지 않는다
	var x := randf()
	var n := 0 if x < 0.45 else (1 if x < 0.85 else 2)
	var pool: Array = []
	for id0: String in MOD_ORDER:
		if not skip.has(id0):
			pool.append(id0)
	pool.shuffle()
	var out: Array = []
	var good := 0
	for id: String in pool:
		if out.size() >= n:
			break
		if not bool(MODS[id]["bad"]):
			if good >= 1:
				continue   # 좋은 특성끼리는 겹치지 않는다
			good += 1
		out.append(id)
	# 좋은 것 두 개만 나오는 일이 없도록: 두 개라면 하나는 나쁜 특성
	return out

func mods_text() -> String:
	var parts: Array[String] = []
	if mods_off:
		return ""
	for id: String in raid.get("mods", []):
		parts.append(String(MODS[id]["name"]))
	return " · ".join(parts)

# ───────── 층: 내려가는 길로 더 깊이 들어간다. 층수만큼 어려움과 좋은 물건이 나올 확률이 커진다 (2층 2배, 3층 3배…) ─────────
const DEPTH_OIL := 120.0        # 한 층 내려갈 때마다 채워 주는 랜턴 기름(초)
const DEPTH_EXP := 20.0         # 2층부터: 도착한 층수 x 이만큼의 메인 경험치를 더 준다 (탈출해야 받는다)
const DEPTH_GOLD := 0.25        # 한 층 내려갈 때마다 줍는 골드 +25%
const SPECIAL_ORDER := ["shop", "boss", "vault", "spring", "maze"]
const SPECIALS := {
	"shop": {"name": "떠돌이 상인의 방", "weight": 28},
	"boss": {"name": "성난 무덤지기의 방", "weight": 20},
	"vault": {"name": "잊힌 보물 창고", "weight": 18},
	"spring": {"name": "등불 샘", "weight": 12},
	"maze": {"name": "그냥 미궁", "weight": 22},   # 「?」인데 열어 보니 평범한 미궁 (꽝)
	"gate": {"name": "무덤지기의 관문", "weight": 0},   # (12-03) 5층 끝: 갈림길 대신 나오는 관문 (뽑기에는 안 나옴)
}

# ───────── 출격 보상 배율: 미궁에 들어갈 때 고른다. 높을수록 몬스터가 세지고, 좋은 물건·귀중품이 더 잘 나온다 ─────────
const RISKS := [
	{"name": "보통", "k": 1.0, "desc": "기본 미궁"},
	{"name": "험난", "k": 1.5, "desc": "몬스터 1.2배 · 좋은 물건 1.5배"},
	{"name": "위험", "k": 2.0, "desc": "몬스터 1.4배 · 좋은 물건 2배"},
	{"name": "지옥", "k": 3.0, "desc": "몬스터 1.7배 · 좋은 물건 3배"},
]

func risk_i() -> int:
	return clampi(int(p.get("risk_i", 0)), 0, RISKS.size() - 1)

func risk() -> float:
	return float(raid.get("risk", 1.0)) if in_raid() else 1.0

## 골드·경험치는 배율의 절반만큼 오른다 (×2 → 1.5배, ×3 → 2배)
func risk_reward() -> float:
	return 1.0 + 0.5 * (risk() - 1.0)

func depth() -> int:
	return maxi(1, int(raid.get("depth", 1))) if in_raid() else 1

## 좋은 물건이 나올 확률 배율: 층수 그대로 (2층 2배, 3층 3배…) × 출격 보상 배율
func depth_mult() -> float:
	return float(depth()) * risk()

## 몬스터 생명·공격에 각각 곱하는 층 배율 (12-02 23:17 팀장님: 「처음엔 1.2배, 다음 층은 1.5배, 점진적으로」)
## 1층 1.0 · 2층 1.2 · 3층 1.5 · 4층 1.8 · 5층 2.2 · 6층 2.6 · 그 뒤로 층마다 +0.4. 출격 보상 배율은 지금처럼 √배를 따로 곱한다
## (12-02 23:41 팀장님) 1~5층이 한 묶음. 5층 무덤지기를 쓰러뜨려야 6층이 열리고, 6층부터 더 크게 오른다: 6층 3.0 · 그 뒤로 층마다 +0.5
const DEPTH_K := [1.0, 1.2, 1.5, 1.8, 2.2, 3.0]
## (12-04 20:57 팀장님) 미궁 1층부터 다시 만들기: 켜져 있는 동안 1층만 새 구조(큰 방·넓은 통로·고블린 소수 정예)로,
## 아래층으로 내려갈 수 없고 시작 층은 늘 1층이다. 1층이 정해지면 층마다 하나씩 다시 연다.
const F1_REWORK := true
const GATE_FLOOR := 5
static func depth_k(d: int) -> float:
	if d <= DEPTH_K.size():
		return float(DEPTH_K[maxi(1, d) - 1])
	return 3.0 + 0.5 * float(d - DEPTH_K.size())

## 5층 관문을 넘은 적이 있나 (있으면 출격할 때 6층부터 시작할 수 있다)
func gate_cleared() -> bool:
	return bool(p.get("gate5", false))
func depth_power() -> float:
	return depth_k(depth()) * sqrt(risk())

## (12-02 23:17) 몬스터 레벨: 1층은 모두 1렙. 2층부터 2렙이 나올 확률 2층 20% · 3층 35% · 4층 50% · 5층부터 60%
const LV2_CHANCE := [0.0, 0.2, 0.35, 0.5, 0.6, 0.8]   # 6층부터 80%
func roll_mon_level() -> int:
	var d := depth()
	return 2 if randf() < float(LV2_CHANCE[clampi(d, 1, LV2_CHANCE.size()) - 1]) else 1

## (12-03 00:51 팀장님 「3층까지는 안 나오게」) 혼령의 재는 4층부터: 일반 몬스터 4층 4.5% · 5층 6% · 6층부터 8% (1~3층 0 — 상자·정예도 없음)
const ASH_FROM := 4
const ASH_CHANCE := [0.0, 0.0, 0.0, 0.045, 0.06, 0.08]
func ash_chance() -> float:
	return float(ASH_CHANCE[clampi(depth(), 1, ASH_CHANCE.size()) - 1])

## (12-02 23:17) 잡은 경험치가 메인 경험치로 넘어가는 비율: 층이 깊을수록 많이 (1층 0.35 · 2층 0.8 · 3층 1.2 · 그 뒤로 층마다 +0.4)
func depth_xp_k() -> float:
	var d := depth()
	if d <= 1:
		return 0.35
	return 0.8 + 0.4 * float(d - 2)

## 깊은 층에서 줍는 골드 배율
func depth_gold() -> float:
	return 1.0 + DEPTH_GOLD * float(depth() - 1)

## 지금까지 내려온 덕에 쌓인 추가 메인 경험치 (탈출해야 받는다)
func deep_exp() -> float:
	return float(raid.get("deep_exp", 0.0))

func add_oil(sec: float) -> void:
	raid["oil"] = maxf(0.0, float(raid.get("oil", 0.0))) + sec
	raid["oil_max"] = maxf(float(raid.get("oil_max", 1.0)), float(raid["oil"]))
	raid["dark"] = false
	changed.emit()

## 한 층 내려간다: 층수 +1, 기름을 조금 채우고, 추가 메인 경험치를 쌓는다.
## 가방·미궁 레벨·고른 능력·미궁 특성·남은 기름은 그대로 이어진다.
func go_deeper() -> Dictionary:
	if not in_raid():
		return {}
	var d := depth() + 1
	raid["depth"] = d
	raid["souls"] = raid_souls() + SOUL_FLOOR * d   # 새 층 처음 도착
	var bonus := DEPTH_EXP * float(d)
	raid["deep_exp"] = deep_exp() + bonus
	add_oil(DEPTH_OIL)
	raid["mods"] = _roll_mods(raid.get("mods", []))   # 미궁 특성은 층마다 바뀐다 (12-02 팀장님)
	raid["fork"] = _roll_fork(d)
	# (옛 저장·점검 호환) 미궁 쪽이 왼쪽인가 · 「?」 뒤의 방
	raid["maze_left"] = String(raid["fork"][0]["kind"]) == "maze"
	raid["special"] = String(raid["fork"][1]["kind"]) if String(raid["fork"][0]["kind"]) == "maze" else String(raid["fork"][0]["kind"])
	changed.emit()
	return {"depth": d, "oil": DEPTH_OIL, "exp": bonus}

## (12-02 팀장님) 갈림길 두 길: 종류도 무작위, 이름이 보일지 「?」일지도 무작위
## 종류 비율: 미궁 30 · 상인 24 · 성난 무덤지기 18 · 보물 창고 16 · 등불 샘 12 (두 길은 서로 다른 종류)
## 길마다 따로 50%는 이름 공개 · 50%는 「?」 → 둘 다 ? 25% · 한쪽만 50% · 둘 다 보임 25%
## 5·10층…은 한쪽이 반드시 무덤지기의 방. 바로 앞에 들른 특별한 방은 연달아 나오지 않는다
const FORK_WEIGHTS := {"maze": 30, "shop": 24, "boss": 18, "vault": 16, "spring": 12}
const FORK_ORDER := ["maze", "shop", "boss", "vault", "spring"]
const FORK_SHOW := 0.5
func _fork_pick(skip: Array) -> String:
	var total := 0
	for id: String in FORK_ORDER:
		if not skip.has(id):
			total += int(FORK_WEIGHTS[id])
	var x := randi() % maxi(1, total)
	for id: String in FORK_ORDER:
		if skip.has(id):
			continue
		x -= int(FORK_WEIGHTS[id])
		if x < 0:
			return id
	return "maze"

func _roll_fork(d: int) -> Array:
	var last := String(raid.get("last_special", ""))
	var force := d % 5 == 0 and d != GATE_FLOOR   # (12-03) 5층은 관문이 끝에 따로 있어 들어가는 갈림길에 무덤지기 방을 강제하지 않는다
	var a := "boss" if force else _fork_pick([last])
	var b := _fork_pick([a, last, "boss"] if force else [a, last])
	var out := [{"kind": a, "shown": randf() < FORK_SHOW}, {"kind": b, "shown": randf() < FORK_SHOW}]
	if randf() < 0.5:
		out.reverse()
	return out

## 갈림길 문에 적힐 이름
func fork_name(kind: String) -> String:
	return "미궁" if kind == "maze" else String(SPECIALS[kind]["name"])

## (옛) 「?」 길 끝에 무엇이 있는지 미리 정해 둔다. 5층·10층…으로 내려갈 때는 반드시 무덤지기의 방
func _roll_special(d: int) -> String:
	if d % 5 == 0 and d != GATE_FLOOR:
		return "boss"
	var last := String(raid.get("special", ""))
	var total := 0
	for id: String in SPECIAL_ORDER:
		if id != last:
			total += int(SPECIALS[id]["weight"])
	var x := randi() % maxi(1, total)
	for id: String in SPECIAL_ORDER:
		if id == last:
			continue   # 같은 방이 연달아 나오지 않게
		x -= int(SPECIALS[id]["weight"])
		if x < 0:
			return id
	return "shop"


func perk(id: String) -> int:
	if not in_raid():
		return 0
	return int((raid.get("perks", {}) as Dictionary).get(id, 0))

func run_level() -> int:
	return int(raid.get("rlv", 1))

## 미궁 레벨 경험치 통: 레벨마다 25%씩 커진다 (복리) + 레벨마다 10씩 더
## 1→2: 60 · 5→6: 186 · 10→11: 535 (예전 40+25씩 늘던 것보다 10레벨까지 약 45% 느림, 그 뒤로 점점 더 느려짐)
const RUN_EXP_BASE := 70.0   # (12-02 23:17 조금 너프: 60 → 70, 레벨마다 필요한 양 약 +17%)
const RUN_EXP_GROW := 1.25
func run_exp_need() -> float:
	return roundf(RUN_EXP_BASE * pow(RUN_EXP_GROW, float(run_level() - 1)) + 10.0 * float(run_level() - 1))

func add_run_exp(n: float) -> void:
	if not in_raid():
		return
	n *= reward_mult() * risk_reward()
	raid["exp"] = float(raid.get("exp", 0.0)) + n
	raid["exp_main"] = float(raid.get("exp_main", 0.0)) + n * depth_xp_k()   # 메인 경험치용: 잡은 층이 깊을수록 많이
	raid["rexp"] = float(raid.get("rexp", 0.0)) + n
	while float(raid["rexp"]) >= run_exp_need():
		raid["rexp"] = float(raid["rexp"]) - run_exp_need()
		raid["rlv"] = run_level() + 1
		raid["pending"] = int(raid.get("pending", 0)) + 1
		run_level_up.emit(run_level())
	changed.emit()

## 고를 능력 3개 뽑기 (다 찍은 것은 빼고) — 등급 무게로 뽑는다, 같은 카드 두 번은 없음
func roll_offer() -> Array:
	var pool: Array = []
	for id: String in PERK_ORDER:
		if perk(id) < perk_max(id):
			pool.append(id)
	var deep := float(depth() - 1)
	var picks: Array = []
	while picks.size() < 3 and not pool.is_empty():
		var tot := 0.0
		var ws: Array = []
		for id: String in pool:
			var tr := String(PERKS[id]["tier"])
			var w: float = PERK_TIER_W[tr]
			if tr == "희귀":
				w *= 1.0 + 0.25 * deep
			elif tr == "전설":
				w *= 1.0 + 0.4 * deep
			ws.append(w)
			tot += w
		var x := randf() * tot
		var k := 0
		while k < ws.size() - 1 and x > float(ws[k]):
			x -= float(ws[k])
			k += 1
		picks.append(pool[k])
		pool.remove_at(k)
	raid["offer"] = picks
	return picks

func take_perk(id: String) -> void:
	if int(raid.get("pending", 0)) <= 0:
		return
	raid["pending"] = int(raid["pending"]) - 1
	raid["offer"] = []
	var hp0 := max_hp()
	var pk: Dictionary = raid["perks"]
	pk[id] = int(pk.get(id, 0)) + 1
	match id:
		"vital": p["hp"] = minf(max_hp(), float(p["hp"]) + (max_hp() - hp0))   # 늘어난 만큼 바로 채움
		"pact": p["hp"] = minf(float(p["hp"]), max_hp())
		"oil": add_oil(45.0)
		"aid": p["hp"] = minf(max_hp(), float(p["hp"]) + max_hp() * 0.3)
	changed.emit()

func perk_summary() -> String:
	var parts: Array[String] = []
	for id: String in PERK_ORDER:
		if perk(id) > 0 and id != "oil" and id != "aid":
			parts.append("%s %d" % [String(PERKS[id]["name"]), perk(id)] if not (PERKS[id] as Dictionary).has("once") else String(PERKS[id]["name"]))
	return " · ".join(parts)

## (12-02 23:41 팀장님) 창고: 기본 2줄(16칸)만 열려 있고 나머지는 잠김. 「+」를 누르면 한 칸씩 연다
## 값은 처음 100골드, 한 칸 열 때마다 +20 (100 · 120 · 140 …). 최대 20줄(160칸)
const STASH_BASE_CELLS := 16
const STASH_MAX_CELLS := 160
const STASH_CELL_PRICE := 100
const STASH_CELL_STEP := 20
func stash_cells() -> int:
	return mini(STASH_MAX_CELLS, STASH_BASE_CELLS + int(p.get("stash_cells_up", 0)))

## 보이는 줄: 연 칸 + 잠긴 칸이 적어도 하나 보이게 (「+」 자리). 다 열면 딱 맞게
func stash_rows() -> int:
	var c := stash_cells()
	return int(ceil(float(c) / float(STASH_W))) if c >= STASH_MAX_CELLS else int(floor(float(c) / float(STASH_W))) + 1

func stash_cell_price() -> int:
	return STASH_CELL_PRICE + STASH_CELL_STEP * int(p.get("stash_cells_up", 0))

func buy_stash_cell() -> bool:
	if stash_cells() >= STASH_MAX_CELLS or gold() < stash_cell_price():
		return false
	pay(stash_cell_price())
	p["stash_cells_up"] = int(p.get("stash_cells_up", 0)) + 1
	save()
	changed.emit()
	return true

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
			if ItemDB.is_gold(o):
				message.emit("금화는 팔 수 없습니다.", Color(1, 0.6, 0.5))
				return false
			var sp := find_spot_rot(sell_items, o, SELL_DIMS)
			if sp.x < 0:
				message.emit("판매 칸이 가득 찼습니다. 먼저 판매하세요.", Color(1, 0.6, 0.5))
				return false
			return move_item(uid, src, "sell", sp.x, sp.y)
	return false

## 상인에게 팔 수 있는 곳: 은신처는 가방·창고, 미궁(떠돌이 상인)은 가방만
func _sell_srcs() -> Array:
	return ["bag"] if in_raid() else ["bag", "stash"]

func from_sell(uid: int) -> bool:
	for o: Dictionary in sell_items:
		if int(o["uid"]) == uid:
			for dst: String in _sell_srcs():
				var sp := find_spot_rot(_list(dst), o, _dims(dst))
				if sp.x >= 0:
					return move_item(uid, "sell", dst, sp.x, sp.y)
			message.emit("가방에 자리가 없습니다." if in_raid() else "가방과 창고에 자리가 없습니다.", Color(1, 0.6, 0.5))
			return false
	return false

## 상인 창을 닫을 때: 팔지 않고 남긴 것은 가방(안 되면 창고)으로 돌아간다
func return_sell() -> void:
	for it: Dictionary in sell_items.duplicate():
		from_sell(int(it["uid"]))
	# 미궁에서 가방 자리가 없어 못 돌아간 물건은 그냥 판다 (창고로 몰래 보내지 않게)
	if in_raid() and not sell_items.is_empty():
		var g := sell_all()
		message.emit("가방에 자리가 없어 남은 물건을 %d 골드에 팔았습니다." % g, Color(1.0, 0.85, 0.4))
	save()

func _dims(src: String) -> Vector2i:
	if src == "rune":
		return ItemDB.RUNE_DIMS
	if src == "sell":
		return SELL_DIMS
	if src == "loot":
		return LOOT_DIMS
	return Vector2i(STASH_W, stash_rows()) if src == "stash" else Vector2i(GRID_W, bag_rows())

func _list(src: String) -> Array:
	if src == "rune":
		if not p.has("runes"):
			p["runes"] = []
		return p["runes"]
	if src == "sell":
		return sell_items
	if src == "loot":
		return loot
	return p["stash"] if src == "stash" else p["bag"]

## 상자에 물건을 채워 넣는다 (자리 없으면 버림)
func fill_loot(list: Array, it: Dictionary) -> void:
	if merge_into(list, it):
		return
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
			if merge_into(p["bag"], it):
				loot.remove_at(i)
				changed.emit()
				return true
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
	return d.x * d.y - _blocked(d)

## (x, y)에 it를 놓을 수 있나. ignore_uid = 자기 자신(옮길 때)
func fits(list: Array, it: Dictionary, x: int, y: int, dims: Vector2i, ignore_uid := -1) -> bool:
	var sz := ItemDB.size(it)
	if x < 0 or y < 0 or x + sz.x > dims.x or y + sz.y > dims.y:
		return false
	if _hits_blocked(x, y, sz, dims):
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

## 그 칸판에 놓을 수 있는 물건인가: 룬 판에는 룬만
func accepts(src: String, it: Dictionary) -> bool:
	if src == "sell" and ItemDB.is_gold(it):
		return false   # 금화는 팔 수 없다 (12-04)
	return ItemDB.is_rune(it) if src == "rune" else true

func _place(src: String, it: Dictionary) -> bool:
	if not accepts(src, it):
		return false
	var list := _list(src)
	if merge_into(list, it):
		return true   # 같은 재료 묶음에 다 겹쳐 넣음
	var sp := find_spot_rot(list, it, _dims(src))
	if sp.x < 0:
		return false
	it["gx"] = sp.x
	it["gy"] = sp.y
	list.append(it)
	return true

func has_room(it: Dictionary) -> bool:
	if ItemDB.stack_max(it) > 1:
		for o: Dictionary in p["bag"]:
			if String(o.get("base", "")) == String(it.get("base", "")) and ItemDB.count(o) + ItemDB.count(it) <= ItemDB.stack_max(o):
				return true
	return find_spot(p["bag"], it, _dims("bag")).x >= 0

## 귀중품(junk=false) / 잡동사니(junk=true) 일괄 판매 (상인): 가방·창고에서 한꺼번에 판다 → 번 골드
func sell_valuables(junk := false) -> int:
	var g := 0
	for src: String in _sell_srcs():
		var lst := _list(src)
		for it: Dictionary in lst.duplicate():
			if ItemDB.is_valuable(it) and ItemDB.is_junk(it) == junk:
				g += ItemDB.sell_price(it)
				lst.erase(it)
	if g > 0:
		add_gold(g)
		save()
	return g

func valuables_total(junk := false) -> int:
	var g := 0
	for src: String in _sell_srcs():
		for it: Dictionary in _list(src):
			if ItemDB.is_valuable(it) and ItemDB.is_junk(it) == junk:
				g += ItemDB.sell_price(it)
	return g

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
	if not accepts(to, it):
		return false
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
	if it.is_empty() or not accepts(to, it):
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
			if not accepts(from, o):
				return false   # 룬 판으로 룬 아닌 것이 밀려 들어가면 안 된다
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

## 칸판이 멀쩡한가: 모두 안에 있고 서로 겹치지 않음 (물건 크기가 바뀐 옛 저장 점검용)
func _grid_ok(src: String) -> bool:
	if not _all_inside(src):
		return false
	var lst := _list(src)
	for i in lst.size():
		var a: Dictionary = lst[i]
		if not a.has("gx"):
			return false
		if not fits(lst, a, int(a["gx"]), int(a["gy"]), _dims(src), int(a["uid"])):
			return false
	return true

func _all_inside(src: String) -> bool:
	var d := _dims(src)
	for it: Dictionary in _list(src):
		var sz := ItemDB.size(it)
		if int(it.get("gx", 0)) + sz.x > d.x or int(it.get("gy", 0)) + sz.y > d.y:
			return false
		if _hits_blocked(int(it.get("gx", 0)), int(it.get("gy", 0)), sz, d):
			return false
	return true

func bag_up_price() -> int:
	return 200 * (int(p.get("bag_up", 0)) + 1)

func stash_up_price() -> int:
	return 100 * (int(p.get("stash_up", 0)) + 1)

func buy_bag_up() -> bool:
	if int(p.get("bag_up", 0)) >= BAG_UP_MAX or gold() < bag_up_price():
		return false
	pay(bag_up_price())
	p["bag_up"] = int(p.get("bag_up", 0)) + 1
	save()
	changed.emit()
	return true

func buy_stash_up() -> bool:
	if int(p.get("stash_up", 0)) >= STASH_UP_MAX or gold() < stash_up_price():
		return false
	pay(stash_up_price())
	p["stash_up"] = int(p.get("stash_up", 0)) + 1
	save()
	changed.emit()
	return true

## (12-02) 잡화점: 초심자 장비 (고정 수치)
func buy_starter(base: String) -> bool:
	var it := ItemDB.make_starter(base, int(p.get("uid", 100)) + 1)
	var price := int(ItemDB.STARTER[base]["price"])
	if gold() < price or not has_room(it):
		return false
	next_uid()
	pay(price)
	_place("bag", it)
	save()
	changed.emit()
	return true

func buy_bag() -> bool:
	var it := ItemDB.make("bag_starter", 0, 1, int(p.get("uid", 100)) + 1)
	if gold() < BAG_PRICE or not has_room(it):
		return false
	next_uid()
	pay(BAG_PRICE)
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
# ───────── 디버그 모드 (메뉴 → 비밀번호 6자리). 저장하지 않고 이번 실행에서만 켜진다 ─────────
## 비밀번호 자체는 코드에 두지 않고 해시만 둔다 (웹판 코드를 열어 봐도 바로 안 보이게)
const DEBUG_HASH := "5e056eed0d7fe11b3dd470e6aadc027319ca0821972f9ac256c528b9c46d9a7d"
var debug_on := false
var debug_god := false      # 무적: 피해를 안 받음
var debug_onehit := false   # 한 방: 몬스터가 한 대에 쓰러짐

func debug_try(code: String) -> bool:
	debug_on = code.sha256_text() == DEBUG_HASH
	return debug_on

## ── 시험 모드 (12-02 팀장님): 들어갈 때 캐릭터를 통째로 기억해 두고, 끝내면 그대로 되돌린다. 그동안은 저장하지 않는다
var debug_test := false
var debug_oil_hold := false   # 시험방: 랜턴 기름이 줄지 않는다
var _test_snap: Dictionary = {}

func debug_test_begin() -> void:
	if debug_test:
		return
	save()
	_test_snap = p.duplicate(true)
	debug_test = true

func debug_test_end() -> void:
	if not debug_test:
		return
	p = _test_snap.duplicate(true)
	_test_snap = {}
	raid = {"active": false}
	debug_test = false
	debug_oil_hold = false
	soul_sure = false
	save()
	changed.emit()

func debug_off() -> void:
	debug_test_end()
	debug_on = false
	debug_god = false
	debug_onehit = false
	changed.emit()

## 물건 받기: 가방 → (은신처면) 창고 순서로 넣는다
func debug_give(it: Dictionary) -> bool:
	if _place("bag", it) or (not in_raid() and _place("stash", it)):
		save()
		changed.emit()
		message.emit("[디버그] %s 받음" % String(it.get("name", "물건")), Color(0.6, 0.95, 0.7))
		return true
	message.emit("[디버그] 가방·창고에 자리가 없습니다.", Color(1, 0.6, 0.5))
	return false

func debug_give_kind(kind: String) -> void:
	var u := next_uid()
	var lv := maxi(1, depth())
	match kind:
		"gear0": debug_give(ItemDB.random_drop(lv, 0.0, u, 0.0))
		"gear1": debug_give(ItemDB.random_drop(lv, 1.0, u, 0.0))
		"gear2": debug_give(ItemDB.random_drop(lv, 0.0, u, 1.0))
		"ring": debug_give(ItemDB.random_ring(2, u))
		"rune": debug_give(ItemDB.random_rune(2, u))
		"valuable": debug_give(ItemDB.random_valuable(u, 3.0))
		"junk": debug_give(ItemDB.random_junk(u))
		"orb": debug_give(ItemDB.make_orb(u))
		"ash", "core":
			var m := ItemDB.make_mat("spirit_ash" if kind == "ash" else "elite_core", u)
			m["n"] = ItemDB.stack_max(m)
			debug_give(m)
		"bag_pouch", "bag_satchel", "bag_raider": debug_give(ItemDB.make(kind, 0, 1, u))

## 디버그: 정해진 물건 하나 받기 (kind: gear·ring·rune·valuable·junk·mat·orb·bag)
var debug_rarity := 2   # 장비·반지·룬 받을 등급 (0 일반 · 1 고급 · 2 희귀)
func debug_give_item(kind: String, base: String) -> void:
	var u := next_uid()
	match kind:
		"gear": debug_give(ItemDB.make_gear(base, debug_rarity, maxi(1, depth()), u))
		"starter": debug_give(ItemDB.make_starter(base, u))
		"ring": debug_give(ItemDB.make_ring(base, debug_rarity, u))
		"rune": debug_give(ItemDB.make_rune(base, debug_rarity, u))   # 일반 1×1·능력 1 / 고급 1×2·2 / 희귀 2×2·3
		"valuable":
			var v := ItemDB.random_valuable(u, 1.0)
			v["base"] = base
			v["name"] = ItemDB.VALUABLES[base]["name"]
			v["rarity"] = int(ItemDB.VALUABLES[base]["rarity"])
			v["value"] = int(ItemDB.VALUABLES[base]["value"])
			debug_give(v)
		"junk":
			var j := ItemDB.random_junk(u)
			j["base"] = base
			j["name"] = ItemDB.JUNK[base]["name"]
			j["value"] = int(ItemDB.JUNK[base]["value"])
			j["n"] = ItemDB.stack_max(j)
			debug_give(j)
		"mat":
			var m := ItemDB.make_mat(base, u)
			m["n"] = ItemDB.stack_max(m)
			debug_give(m)
		"orb": debug_give(ItemDB.make_orb(u))
		"bag": debug_give(ItemDB.make(base, 0, 1, u))

func debug_souls(n: int) -> void:
	p["souls"] = souls() + n
	save()
	changed.emit()

func debug_bag_up(d: int) -> void:
	p["bag_up"] = clampi(int(p.get("bag_up", 0)) + d, 0, BAG_UP_MAX)
	_debug_fit_bag()
	save()
	changed.emit()

## 가방이 줄었을 때: 칸 밖으로 나간 것만 다시 넣고, 그래도 안 들어가면 창고로
func _debug_fit_bag() -> void:
	if _all_inside("bag"):
		return
	for it: Dictionary in _repack("bag"):
		if not _place("stash", it):
			message.emit("[디버그] %s: 자리가 없어 버려졌습니다." % String(it.get("name", "")), Color(1, 0.6, 0.5))

## 짐꾼(이번 판 가방 +1줄) 켜고 끄기 — 미궁 안에서만
func debug_porter() -> void:
	if not in_raid():
		return
	var pk: Dictionary = raid.get("perks", {})
	if int(pk.get("pack", 0)) > 0:
		pk.erase("pack")
		raid["perks"] = pk
		_debug_fit_bag()
	else:
		pk["pack"] = 1
	raid["perks"] = pk
	changed.emit()

var settings := {"sfx": 0.8, "bgm": 0.6, "shake": true, "hitstop": true, "guide": true, "fullscreen": false, "hq": false, "fps": false, "mini_hp": true, "mini_hp_alpha": 0.85, "normal_cast": false}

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
	# 옛 무기·방패 → 같은 등급의 황혼의 룬 (검 → 파괴의 룬, 방패 → 수호의 룬)
	for key: String in ["bag", "stash"]:
		var lst: Array = p.get(key, [])
		var moved: Array = []
		for i in range(lst.size() - 1, -1, -1):
			if ItemDB.is_old_rune(lst[i]):
				moved.append(ItemDB.convert_old(lst[i]))
				lst.remove_at(i)
		# (12-02) 새 룬은 모양이 달라질 수 있어 빈자리를 다시 찾는다. 못 찾으면 원래 자리에 그대로 둔다
		for r2: Dictionary in moved:
			var gx0: Variant = r2.get("gx")
			var gy0: Variant = r2.get("gy")
			r2["rot"] = 0
			if not _place(key, r2) and not _place("stash" if key == "bag" else "bag", r2):
				r2["gx"] = gx0
				r2["gy"] = gy0
				lst.append(r2)
	var eq0: Dictionary = p.get("equip", {})
	if eq0.has("weapon"):
		eq0["rune0" if not eq0.has("rune0") else "rune2"] = ItemDB.convert_old(eq0["weapon"])
		eq0.erase("weapon")
	if eq0.has("shield"):
		eq0["rune1" if not eq0.has("rune1") else "rune3"] = ItemDB.convert_old(eq0["shield"])
		eq0.erase("shield")
	# 룬 네 칸 → 룬 판(4×2 격자). 판에 안 들어가는 것은 가방, 그다음 창고로
	if not p.has("runes"):
		p["runes"] = []
	# (12-02) 룬 개편: 옛 룬(파괴·수호·생명·행운)이 판에 있으면 새 룬으로 바꾸고 모양이 달라졌으니 판에 다시 놓는다
	var old_board := false
	for r0: Variant in p["runes"]:
		if ItemDB.is_old_rune(r0):
			old_board = true
	if old_board:
		var keep: Array = []
		for r0: Variant in p["runes"]:
			keep.append(ItemDB.convert_old(r0))
		p["runes"] = []
		for r1: Dictionary in keep:
			r1.erase("gx")
			r1.erase("gy")
			r1["rot"] = 0
			if not _place("rune", r1) and not _place("bag", r1):
				_place("stash", r1)
	for rs: String in ItemDB.OLD_RUNE_SLOTS:
		if eq0.has(rs):
			var ro: Dictionary = ItemDB.convert_old(eq0[rs])
			eq0.erase(rs)
			if not _place("rune", ro) and not _place("bag", ro):
				_place("stash", ro)
	# (12-02) 옛 맹수의 반지 → 처치 시 생명 회복 · 갈증의 반지 → 서리의 반지 (혼 속 반지 포함)
	for key2: String in ["bag", "stash"]:
		for it2: Variant in p.get(key2, []):
			ItemDB.convert_ring(it2)
	ItemDB.convert_ring(eq0.get("ring", {}))
	# (12-02) 안전 주머니 폐지: 들어 있던 물건은 창고로 (자리가 없으면 가방, 그래도 없으면 판 값으로)
	for sk0: String in OLD_SAFE_KEYS:
		var sf0: Variant = p.get(sk0, {})
		p.erase(sk0)
		if typeof(sf0) != TYPE_DICTIONARY or (sf0 as Dictionary).is_empty():
			continue
		var sfd: Dictionary = ItemDB.convert_ring(ItemDB.convert_old_gear(ItemDB.convert_old(sf0) if ItemDB.is_old_rune(sf0) else sf0))
		sfd.erase("gx")
		sfd.erase("gy")
		if not _place("stash", sfd) and not _place("bag", sfd):
			add_gold(ItemDB.sell_price(sfd))
	# (12-02) 방어구 개편: 옛 갑옷·투구 → 새 방어구 (크기가 커졌으니 가방·창고에서는 자리를 다시 찾는다)
	for slot0: String in ["helm", "armor"]:
		if ItemDB.is_old_gear(eq0.get(slot0, {})):
			eq0[slot0] = ItemDB.convert_old_gear(eq0[slot0])
	for key3: String in ["bag", "stash"]:
		var lst3: Array = p.get(key3, [])
		var moved3: Array = []
		for i3 in range(lst3.size() - 1, -1, -1):
			if ItemDB.is_old_gear(lst3[i3]):
				moved3.append(ItemDB.convert_old_gear(lst3[i3]))
				lst3.remove_at(i3)
		for g3: Dictionary in moved3:
			g3.erase("gx")
			g3.erase("gy")
			g3["rot"] = 0
			if not _place(key3, g3) and not _place("stash" if key3 == "bag" else "bag", g3):
				add_gold(ItemDB.sell_price(g3))
	# (12-02) 무기의 영혼 → 장갑의 영혼 (단계 그대로)
	if p.has("lantern") and (p["lantern"] as Dictionary).has("weapon"):
		var lw: Dictionary = p["lantern"]
		lw["gloves"] = maxi(int(lw.get("gloves", 0)), int(lw["weapon"]))
		lw.erase("weapon")
	# 마력 각인은 없앴다 (마력 쓰는 영웅이 없어 잠겨 있었으므로 새긴 것은 없음)
	if p.has("lantern"):
		(p["lantern"] as Dictionary).erase("mag")
	if not p.has("hero"):
		p["hero"] = "rogue" if int(p.get("gender", 0)) == 1 else "knight"
	if not p.has("stash"):
		p["stash"] = []
	if not p.has("skills"):
		p["skills"] = {}
	if not p.has("lantern"):
		p["lantern"] = {}
	if not p.has("souls"):
		p["souls"] = 0
	# 옛 메인 전투 능력(무기 숙련·체력 단련·단단한 몸) → 같은 단계의 옛 각인으로 (포인트는 돌려주지 않음)
	var sk: Dictionary = p["skills"]
	for pair: Array in [["atk", "atk"], ["hp", "hp"], ["def", "def"]]:
		var old: String = pair[0]
		if sk.has(old):
			var n := int(sk[old])
			p["lantern"][pair[1]] = maxi(int((p["lantern"] as Dictionary).get(pair[1], 0)), n)
			p["moved_pts"] = int(p.get("moved_pts", 0)) + n
			sk.erase(old)
	# 옛 각인(공격·방어·생명) → 부위 영혼(무기·갑옷·투구), 같은 단계
	var ln: Dictionary = p["lantern"]
	for ok: String in LANTERN_OLD:
		if ln.has(ok):
			var nid: String = LANTERN_OLD[ok]
			ln[nid] = maxi(int(ln.get(nid, 0)), mini(int(ln[ok]), LANTERN_MAX))
			ln.erase(ok)
	_ins_dirty = true
	# (12-02 랜턴 개편) 옛 20단계 → 새 10단계: 절반 올림. 실패 보정은 처음부터
	if int(p.get("lantern_v", 1)) < LANTERN_V:
		for k2: String in ln.keys():
			ln[k2] = mini(LANTERN_MAX, int(ceilf(float(int(ln[k2])) / 2.0)))
		p["lantern_fail"] = {}
		p["lantern_v"] = LANTERN_V
	# 12-02 메인 능력 개편: 옛 능력(가방·물약·빠른 손·행운·배움 등)은 없어졌으므로 찍은 포인트를 전부 돌려준다
	if int(p.get("skills_v", 1)) < SKILLS_VERSION:
		p["skills"] = {}
		p["skills_v"] = SKILLS_VERSION
	for k: String in (p["skills"] as Dictionary).keys():
		if not SKILLS.has(k):
			(p["skills"] as Dictionary).erase(k)
		else:
			p["skills"][k] = clampi(int(p["skills"][k]), 0, skill_max(k))
	p["bag_up"] = mini(int(p.get("bag_up", 0)), BAG_UP_MAX)
	p["stash_up"] = mini(int(p.get("stash_up", 0)), STASH_UP_MAX)
	# (12-02 23:41) 창고가 칸 단위로 바뀜: 옛 저장은 쓰던 칸 수를 그대로 열어 둔다
	if not p.has("stash_cells_up"):
		p["stash_cells_up"] = maxi(0, (STASH_ROWS + int(p["stash_up"]) * 2) * STASH_W - STASH_BASE_CELLS)
	# (12-02 19:27) 칸 수가 안 적힌 옛 가방: 새 범위의 가장 큰 값을 적어 둔다 (허리 3 · 여행 7 · 약탈자 10). 줄어든 칸의 물건은 아래에서 창고로
	var old_bags: Array = (p["bag"] as Array) + (p["stash"] as Array)
	if (p.get("equip", {}) as Dictionary).has("bag"):
		old_bags.append(p["equip"]["bag"])
	for ob: Variant in old_bags:
		if typeof(ob) == TYPE_DICTIONARY and String((ob as Dictionary).get("slot", "")) == "bag" and not (ob as Dictionary).has("cells"):
			ob["cells"] = ItemDB.bag_cells(ob)
	# 격자 자리가 없는 예전 물건: 다시 채워 넣고, 넘치면 창고로, 그래도 넘치면 골드로
	var need := false
	for src: String in ["bag", "stash"]:
		for it: Dictionary in _list(src):
			if not it.has("gx"):
				need = true
		if not _grid_ok(src):
			need = true
	if need:
		var over := _repack("bag")
		for it: Dictionary in over:
			(p["stash"] as Array).append(it)
		for it: Dictionary in _repack("stash"):
			add_gold(ItemDB.sell_price(it))
	# (12-04 팀장님) 금고 폐지: 옛 금고 골드는 창고 금화 묶음으로 (자리가 없으면 가방)
	if p.has("gold"):
		var old_g := int(p["gold"])
		p.erase("gold")
		add_gold(old_g)
	# (12-04 이슈 #36) 물약 개편: 옛 생명 물약은 하급 치유 물약으로 1:1
	if p.has("potions"):
		p["pot_lo"] = int(p.get("pot_lo", 0)) + int(p["potions"])
		p.erase("potions")

# ───────── 출격(탈출형) ─────────
## 이번 출격에서 얻은 것. 살아서 탈출해야 내 것이 된다.
var raid := {"active": false}

func start_raid(map_id: String, oil_sec: float) -> void:
	oil_sec += skill_val("oil") + core_oil_at(core_lv())   # 랜턴 본체: 기름
	rapid_ms = 0
	stop_hot()
	blood_ms = 0
	blood_n = 0
	raid = {"active": true, "map": map_id, "gold": 0, "exp": 0.0, "kills": 0, "elites": 0, "items": 0,
		"oil": oil_sec, "oil_max": oil_sec, "dark": false,
		"rlv": 1, "rexp": 0.0, "perks": {}, "pending": 0, "offer": [], "reroll": 1 + int(skill_val("reroll")), "mods": _roll_mods([], 1),
		"depth": 1, "deep_exp": 0.0, "special": "", "maze_left": true, "gate_open": false,
		"risk": float(RISKS[risk_i()]["k"]), "risk_name": String(RISKS[risk_i()]["name"]), "valuables": 0, "souls": 0}   # 1층은 영혼 0으로 시작 (12-02: 들어갔다 바로 나오는 공짜 영혼 방지)
	# (12-02 23:41) 5층 관문을 넘은 적이 있고 「6층부터」를 골랐으면 바로 6층 미궁으로
	if map_id == "dungeon" and not F1_REWORK and gate_cleared() and bool(p.get("start6", false)):   # (12-04) 황야는 층이 없다
		raid["depth"] = GATE_FLOOR + 1
		raid["gate_open"] = true
		raid["mods"] = _roll_mods()
	changed.emit()

func in_raid() -> bool:
	return bool(raid.get("active", false))

## 탈출 성공: 가방 속 물건(금화 포함)은 그대로 가져온다.
func finish_raid() -> Dictionary:
	var r := raid.duplicate()
	var got_souls := int(raid.get("souls", 0))
	if core_lv() >= CORE_SOUL_LV:
		got_souls = int(roundf(float(got_souls) * 1.1))   # 랜턴 본체 6단계: 영혼 거두기
	r["souls"] = got_souls
	p["souls"] = souls() + got_souls   # 이번 판 영혼 확정
	# 메인 경험치는 탈출해야만 얻는다: 잡은 만큼 + 미궁 레벨 + 탈출 보너스 + (2층부터) 깊이 내려간 보너스
	var deep := roundf(deep_exp() * reward_mult() * risk_reward())
	r["deep_gain"] = deep
	# (12-02 23:17 팀장님 「1층만 돌아도 경험치를 많이 받는다」) 잡은 경험치 × 층 비율 × 0.3 + 미궁 레벨 8씩(12 → 8) + 탈출 15(30 → 15)
	var gain := roundf((float(raid.get("exp_main", 0.0)) * 0.3 + 8.0 * float(run_level() - 1) + 15.0) * reward_mult() * risk_reward()) + deep
	var lv0 := level()
	raid = {"active": false}
	# 짐꾼(+1줄)이 끝나 가방이 줄면: 다시 담고, 넘친 물건은 창고로 (창고도 꽉 차면 그대로 둔다)
	r["to_stash"] = 0
	if not _all_inside("bag"):
		for it: Dictionary in _repack("bag"):
			if _place("stash", it):
				r["to_stash"] = int(r["to_stash"]) + 1
			else:
				_list("bag").append(it)
	p["hp"] = minf(float(p["hp"]), max_hp())
	add_exp(gain)
	r["gain_exp"] = gain
	r["levels"] = level() - lv0
	save()
	changed.emit()
	return r

## 출격 중 사망: 들고 간 것(가방·장비·물약·주운 골드)과 이번 경험치를 잃는다. 창고·부위 영혼은 남는다.
func die_in_raid(exp_penalty := true) -> Dictionary:
	var r := raid.duplicate()
	var lost_items := (p["bag"] as Array).size()
	for w: Variant in (p["equip"] as Dictionary).values() + (p.get("runes", []) as Array):
		if typeof(w) == TYPE_DICTIONARY and not ItemDB.is_soul(w):
			lost_items += 1   # 이미 혼이던 것은 잃지 않는다
	r["lost_potions"] = potions_total()
	r["lost_souls"] = int(raid.get("souls", 0))   # 이번 판 영혼은 전부 잃는다 (확정된 영혼·각인은 그대로)
	# 경험치: 이번 출격에서 얻은 만큼 + 다음 레벨까지의 10% (레벨은 내려가지 않음)
	var before := float(p["exp"])
	var loss := exp_need() * 0.1 if exp_penalty else 0.0   # 이번 출격 경험치는 못 얻고, 다음 레벨까지의 10%를 더 잃는다 (포기는 빼 줌)
	p["exp"] = maxf(0.0, before - loss)
	r["lost_exp"] = roundf(before - float(p["exp"]))
	# (12-02 15:30 팀장님) 떠나지 않는 혼: 혼이 된 장비·룬은 낀 자리에 그대로 남는다 (능력 꺼짐, 모르칸이 되살림)
	var kept := _soulify_worn()
	p["bag"] = []
	p["pot_lo"] = 0
	p["pot_hi"] = 0
	stop_hot()
	r["souls_kept"] = kept
	r["lost_items"] = lost_items - kept.size()
	_give_basic_gear()
	p["hp"] = max_hp()
	raid = {"active": false}
	save()
	changed.emit()
	return r

## 죽는 순간 낀 장비(가방·초심자 장비 제외)와 룬 판의 룬마다 따로 굴려, 남은 것을 혼으로 만든다
var soul_sure := false   # 점검용: 켜면 전부 남는다
func _roll_souls() -> Array:
	var out: Array = []
	var ch := skill_val("soul") * 0.01
	if ch <= 0.0 and not soul_sure:
		return out
	var worn: Array = (p["equip"] as Dictionary).values() + (p.get("runes", []) as Array)
	for it: Variant in worn:
		if ItemDB.can_soul(it) and (soul_sure or randf() < ch):
			out.append(ItemDB.make_soul(it, next_uid()))
	return out

## 죽을 때: 낀 장비·룬 판을 하나씩 굴려 혼이 된 것은 그 자리에 혼으로 남기고 나머지는 잃는다.
## 이미 혼인 것은 그대로 남는다 (잃을 게 없음). 남은 혼 이름 목록을 돌려준다
func _soulify_worn() -> Array:
	var ch := skill_val("soul") * 0.01
	var names: Array = []
	var new_eq := {}
	var eq: Dictionary = p["equip"]
	for k: String in eq:
		var e: Variant = eq[k]
		if typeof(e) != TYPE_DICTIONARY:
			continue
		if ItemDB.is_soul(e):
			new_eq[k] = e
		elif ItemDB.can_soul(e) and (soul_sure or (ch > 0.0 and randf() < ch)):
			new_eq[k] = ItemDB.make_soul(e, next_uid())
			names.append(String(new_eq[k]["name"]))
	var new_runes: Array = []
	for r0: Variant in p.get("runes", []):
		if typeof(r0) != TYPE_DICTIONARY:
			continue
		var rd: Dictionary = r0
		if ItemDB.is_soul(rd):
			new_runes.append(rd)
		elif ItemDB.can_soul(rd) and (soul_sure or (ch > 0.0 and randf() < ch)):
			var sl := ItemDB.make_soul(rd, next_uid())
			for kk: String in ["gx", "gy", "rot"]:
				if rd.has(kk):
					sl[kk] = rd[kk]
			new_runes.append(sl)
			names.append(String(sl["name"]))
	p["equip"] = new_eq
	p["runes"] = new_runes
	return names

## 가진 혼 전부 [{item, src}] — 착용 칸 · 룬 판 · 가방 · 창고
func soul_items() -> Array:
	var out: Array = []
	for k: String in (p["equip"] as Dictionary):
		var e: Variant = p["equip"][k]
		if ItemDB.is_soul(e):
			out.append({"item": e, "src": "equip"})
	for src: String in ["rune", "bag", "stash"]:
		for it: Dictionary in _list(src):
			if ItemDB.is_soul(it):
				out.append({"item": it, "src": src})
	return out

## 혼 되살리기 (모르칸, 은신처): 100% 성공. 혼이 있던 자리에서 원래 물건(수치 그대로)으로 돌아온다
func soul_restore(uid: int) -> bool:
	if in_raid():
		return false
	var found := {}
	for s0: Dictionary in soul_items():
		if int((s0["item"] as Dictionary)["uid"]) == uid:
			found = s0
	if found.is_empty():
		return false
	var soul: Dictionary = found["item"]
	var cost := ItemDB.soul_cost(soul)
	if gold() < cost:
		message.emit("골드가 모자랍니다. (혼 되살리기 %d골드)" % cost, Color(1, 0.6, 0.5))
		return false
	var back := ItemDB.soul_restored(soul)
	if String(found["src"]) == "equip":
		var eq: Dictionary = p["equip"]
		for k: String in eq.keys():
			if typeof(eq[k]) == TYPE_DICTIONARY and int(eq[k]["uid"]) == uid:
				eq[k] = back
	else:
		var l := _list(String(found["src"]))
		for i in l.size():
			if int(l[i]["uid"]) == uid:
				l[i] = back
				break
	pay(cost)
	p["hp"] = minf(float(p["hp"]), max_hp())
	save()
	changed.emit()
	return true

## (12-02) 죽으면 맨몸 — 잡화점에서 초심자 장비를 사 입는다 (예전 이름 유지)
func _give_basic_gear() -> void:
	pass

## 미궁에서 주운 골드의 실제 금화 수 (보물 사냥꾼·출격 배율·층 배율)
func raid_gold(n: int) -> int:
	return int(roundf(float(n) * (1.0 + 0.01 * _equip_sum("gold") + 0.01 * perk_val("gold")) * reward_mult() * depth_gold() * risk_reward()))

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
## 끌어서 버리기 (12-02 팀장님): 가방·창고·룬 판·착용 칸에서 물건을 꺼내 없앤다.
## 꺼낸 물건을 돌려준다 (못 꺼내면 빈 것). 상자 속·팔 물건 칸은 버리지 않는다.
func take_out(uid: int, src: String) -> Dictionary:
	var it := {}
	if src == "bag" or src == "stash" or src == "rune":
		var lst := _list(src)
		for i in lst.size():
			if int(lst[i]["uid"]) == uid:
				it = lst[i]
				lst.remove_at(i)
				break
	elif src == "equip":
		var eq: Dictionary = p["equip"]
		for k in eq.keys():
			if typeof(eq[k]) == TYPE_DICTIONARY and int(eq[k]["uid"]) == uid:
				var e: Dictionary = eq[k]
				eq.erase(k)
				# 가방을 버리면 줄이 줄어든다: 남은 물건이 다 들어가야 버릴 수 있다
				if not _all_inside("bag"):
					eq[k] = e
					message.emit("가방 안 물건이 넘칩니다. 먼저 가방을 비우세요.", Color(1, 0.6, 0.5))
					return {}
				it = e
				break
	if it.is_empty():
		return {}
	it.erase("gx")
	it.erase("gy")
	save()
	changed.emit()
	return it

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
	if merge_into(p["stash"], it):
		(p["bag"] as Array).remove_at(i)
		save()
		changed.emit()
		return true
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
	if merge_into(p["bag"], it):
		(p["stash"] as Array).remove_at(i)
		save()
		changed.emit()
		return true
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

func sell_stash(uid: int) -> void:
	var i := find_stash(uid)
	if i < 0:
		return
	if ItemDB.is_gold(p["stash"][i]):
		return   # 금화는 팔 수 없다
	var st: Array = p["stash"]
	var price := ItemDB.sell_price(st[i])
	st.remove_at(i)
	add_gold(price)
	save()

func new_character(char_name: String, hero: String, hair := 0) -> void:
	# 미궁 안에서 「새로 시작」해도 이전 판 출격 상태(랜턴 시간·고를 능력·열린 상자)가 남지 않게 비운다
	raid = {"active": false}
	loot = []
	sell_items = []
	p = {
		"name": char_name, "hero": hero, "gender": 0, "hair": hair, "job": "검사", "stash": [], "skills": {}, "skills_v": SKILLS_VERSION, "bag_up": 0, "stash_up": 0, "stash_cells_up": 0,
		"level": 1, "exp": 0.0, "hp": 100.0,
		"pot_lo": 3, "pot_hi": 0, "scrolls": 1, "uid": 100,
		"bag": [], "equip": {}, "runes": [], "best_floor": 0, "lantern": {}, "lantern_v": LANTERN_V, "souls": 0,
	}
	var eq: Dictionary = p["equip"]
	# (12-02 23:17 팀장님) 초심자의 천 두건·갑옷·장갑·신발을 끼고 시작 (가방 없음) · 처음 주던 룬은 없앰
	eq["helm"] = ItemDB.make_starter("starter_helm", next_uid())
	eq["armor"] = ItemDB.make_starter("starter_armor", next_uid())
	eq["gloves"] = ItemDB.make_starter("starter_gloves", next_uid())
	eq["boots"] = ItemDB.make_starter("starter_boots", next_uid())
	p["hp"] = max_hp()
	give_gold(30, ["stash"])   # (12-04) 처음 돈 30골드 = 창고 금화 30
	has_character = true
	save()
	changed.emit()

func save() -> void:
	_ins_dirty = true
	if debug_test:
		return   # 시험 모드: 본 저장을 건드리지 않는다
	if has_character:
		saver.save_data({"version": SAVE_VERSION, "player": p})

func next_uid() -> int:
	p["uid"] = int(p.get("uid", 100)) + 1
	return int(p["uid"])

func level() -> int:
	return int(p.get("level", 1))

func _equip_sum(key: String) -> float:
	var s := _sum_items(p.get("runes", []), key) + recipe_bonus(key)
	var eq: Dictionary = p.get("equip", {})
	for slot: String in eq:
		var it: Variant = eq[slot]
		if typeof(it) == TYPE_DICTIONARY:
			s += float((it as Dictionary).get(key, 0.0)) * soul_mult(slot)   # 부위 영혼만큼 % 상승
	return s

## 지금 켜진 룬 조합식 (이슈 #19) — 없으면 빈 것
func rune_recipe() -> Dictionary:
	return ItemDB.recipe_of(p.get("runes", []))

# ───────── 조합식 자동 맞추기 (12-02 팀장님): 가방 + 룬 판의 룬으로 되는 조합식을 단추 하나로 판에 끼운다 ─────────
## 그 조합식에 쓸 룬 고르기 (없으면 빈 배열). 같은 룬이 여러 개면 판에 낀 것 먼저, 그다음 수치가 높은 것
func recipe_pick(r: Dictionary) -> Array:
	var on_board: Array = []
	var pool: Array = []
	for it: Dictionary in _list("rune"):
		if ItemDB.is_rune(it) and not ItemDB.is_soul(it):
			on_board.append(it)
			pool.append(it)
	for it: Dictionary in _list("bag"):
		if ItemDB.is_rune(it) and not ItemDB.is_soul(it):
			pool.append(it)
	var out: Array = []
	var need: Dictionary = r["need"]
	for k: String in need:
		var cands: Array = []
		for it: Dictionary in pool:
			if "%s:%d" % [String(it.get("base", "")), clampi(int(it.get("rarity", 0)), 0, 2)] == k:
				cands.append(it)
		if cands.size() < int(need[k]):
			return []
		cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var ab := on_board.has(a)
			var bb := on_board.has(b)
			if ab != bb:
				return ab
			return ItemDB.power(a) > ItemDB.power(b))
		out.append_array(cands.slice(0, int(need[k])))
	return out

## 지금 가방 + 판의 룬으로 맞출 수 있는가 (이미 켜진 조합식은 아님)
func recipe_can(r: Dictionary) -> bool:
	var on := rune_recipe()
	if not on.is_empty() and String(on["id"]) == String(r["id"]):
		return false
	return not recipe_pick(r).is_empty()

## 조합식대로 룬 판을 다시 짠다: 판의 다른 룬(혼 포함)은 가방으로. 가방 자리가 모자라면 아무것도 바꾸지 않는다
func recipe_apply(r: Dictionary) -> bool:
	var chosen := recipe_pick(r)
	if chosen.is_empty():
		return false
	var runes := _list("rune")
	var bag := _list("bag")
	var runes0: Array = runes.duplicate()
	var bag0: Array = bag.duplicate()
	var pos0 := {}
	for it: Dictionary in runes0 + bag0:
		pos0[int(it["uid"])] = [int(it.get("gx", 0)), int(it.get("gy", 0)), int(it.get("rot", 0))]
	var out_runes: Array = []
	for it: Dictionary in runes0:
		if not chosen.has(it):
			out_runes.append(it)
	for it: Dictionary in chosen:
		bag.erase(it)
	runes.clear()
	var ok := true
	# 큰 룬부터 판에 놓는다 (희귀 2×2 → 고급 1×2 → 일반 1×1)
	var big_first: Array = chosen.duplicate()
	big_first.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa := ItemDB.base_size(a)
		var sb := ItemDB.base_size(b)
		return sa.x * sa.y > sb.x * sb.y)
	for it: Dictionary in big_first:
		var sp := find_spot_rot(runes, it, ItemDB.RUNE_DIMS)
		if sp.x < 0:
			ok = false
			break
		it["gx"] = sp.x
		it["gy"] = sp.y
		runes.append(it)
	if ok:
		for it: Dictionary in out_runes:
			var sp2 := find_spot_rot(bag, it, _dims("bag"))
			if sp2.x < 0:
				ok = false
				break
			it["gx"] = sp2.x
			it["gy"] = sp2.y
			bag.append(it)
	if not ok:
		# 되돌리기
		runes.clear()
		runes.append_array(runes0)
		bag.clear()
		bag.append_array(bag0)
		for it: Dictionary in runes0 + bag0:
			var g: Array = pos0[int(it["uid"])]
			it["gx"] = g[0]
			it["gy"] = g[1]
			it["rot"] = g[2]
		message.emit("가방 자리가 모자라 조합식을 맞추지 못했습니다. 가방을 비우고 다시 눌러 주세요.", Color(1, 0.6, 0.5))
		return false
	message.emit("조합식 「%s」에 맞춰 룬 판을 짰습니다." % String(r["name"]), Color(1.0, 0.85, 0.4))
	_after_equip("bag")
	return true

func recipe_bonus(key: String) -> float:
	var r := rune_recipe()
	return float((r["bonus"] as Dictionary).get(key, 0.0)) if not r.is_empty() else 0.0

## 룬 판에 낀 룬만의 합 (같은 종류 두 번째부터 절반 적용)
func rune_sum(key: String) -> float:
	return _sum_items(p.get("runes", []), key)

func _sum_items(all: Array, key: String) -> float:
	var s := 0.0
	var rune_vals := {}   # 룬 종류별 값들 (같은 종류 두 번째부터 절반)
	for it: Variant in all:
		if typeof(it) != TYPE_DICTIONARY:
			continue
		if ItemDB.is_rune(it):
			var b := String(it.get("base", ""))
			if not rune_vals.has(b):
				rune_vals[b] = []
			(rune_vals[b] as Array).append(float(it.get(key, 0.0)))
		else:
			s += float(it.get(key, 0.0))
	for b in rune_vals:
		var vs: Array = rune_vals[b]
		vs.sort()
		vs.reverse()
		var no_half := String(b) in ItemDB.RUNE_NO_HALF   # 등은 여러 개 껴도 전부 온전히
		for i in vs.size():
			s += float(vs[i]) * (1.0 if (i == 0 or no_half) else 0.5)
	return s

## 지금 고른 레이더스의 기본 능력치 (12-02: 고유 무기 대신)
func hero_base() -> Dictionary:
	return ItemDB.HERO_BASE.get(String(p.get("hero", "knight")), ItemDB.HERO_BASE["knight"])

func max_hp() -> float:
	return roundf((100.0 + _equip_sum("hp") + lantern_flat("helm")) * (1.0 + 0.01 * perk_val("vital") - (PACT_HP if perk("pact") > 0 else 0.0)))

## 영웅 기본 공격 (장비·룬 빼고)
func base_atk() -> float:
	return float(hero_base()["atk"])

func atk() -> float:
	return (base_atk() + lantern_flat("gloves") + _equip_sum("atk")) * (1.0 + 0.01 * perk_val("blade") + (PACT_ATK if perk("pact") > 0 else 0.0))

func defense() -> float:
	return float(hero_base()["def"]) + lantern_flat("armor") + lantern_flat("boots") + _equip_sum("def")

# ───────── 반지 능력 (반지의 영혼 % 포함). 미궁 레벨 능력과 합치되 상한을 둔다 ─────────
func ring_stat(key: String) -> float:
	return _equip_sum(key)

func ring_special() -> String:
	var r: Variant = (p.get("equip", {}) as Dictionary).get("ring", {})
	return String((r as Dictionary).get("sp", "")) if typeof(r) == TYPE_DICTIONARY else ""

## 치명타 확률 (최대 60%) — 기본 10% + 급소 찌르기 + 영의 룬
func crit_chance() -> float:
	return minf(0.6, 0.1 + 0.01 * perk_val("crit") + 0.01 * ring_stat("crit") + 0.01 * lantern_flat("ring"))

## 치명타 피해 배율 (기본 1.6배, 치명 일격 %만큼 더)
func crit_mult() -> float:
	return 1.6 * (1.0 + 0.01 * perk_val("critdmg") + 0.01 * _equip_sum("critdmg") + (0.15 if ins_on("sharp") else 0.0))   # 날카로운 눈 각인

## 공격 속도 보너스 % (영의 룬 등 모두 합쳐 최대 +50%) — 평타 간격·멈춤·휘두르는 동작이 함께 빨라진다
const ASPD_CAP := 50.0
func aspd_bonus() -> float:
	return clampf(_equip_sum("aspd") + (15.0 if Time.get_ticks_msec() < rapid_ms else 0.0), 0.0, ASPD_CAP)   # 연타 각인

## 평타 시간에 곱하는 값 (+20%면 1/1.2)
func aspd_time_mult() -> float:
	return 1.0 / (1.0 + 0.01 * aspd_bonus())

## 룬: 적 방어 무시 비율 (0~0.9)
func pen_rate() -> float:
	return clampf(0.01 * _equip_sum("pen"), 0.0, 0.9)

## 룬: 정예·보스에게 주는 피해 %
func elite_bonus() -> float:
	return _equip_sum("elite")

## 받는 피해 배율 (강철 피부)
func taken_mult() -> float:
	return maxf(0.4, 1.0 - 0.01 * perk_val("skin") - 0.01 * rune_dr())   # 강철 피부 + 등의 룬·조합식

## 룬·조합식으로 얻는 받는 피해 감소 % (12-02: 합쳐서 최대 35%)
func rune_dr() -> float:
	return minf(ItemDB.RUNE_DR_CAP, _equip_sum("dr"))

## 몬스터 공격 배율 (탐욕)
func mon_atk_mult() -> float:
	return 1.0 + (GREED_MON if perk("greed") > 0 else 0.0)

## 물약 대기 (물약 내성만큼 짧게)
func potion_cd() -> float:
	return maxf(10.0, POTION_CD - perk_val("potion"))

## 기술 대기 배율 (최소 0.5 = 최대 50% 감소)
func cd_mult() -> float:
	return maxf(0.5, 1.0 - 0.01 * perk_val("haste") - 0.01 * ring_stat("cdr") - (0.08 if ins_on("ember") else 0.0))   # 불씨 나누기 각인

## 이동 속도 배율 (12-02: 신발·반지·능력 합쳐 최대 +30%)
const SPEED_CAP := 30.0
func move_mult() -> float:
	return 1.0 + 0.01 * minf(SPEED_CAP, perk_val("swift") + skill_val("swift") + ring_stat("speed"))

## 준 피해 중 회복 비율 (최대 8%)
## 서리의 반지: 때릴 때 적을 느리게 할 확률 (반지의 영혼 % 포함, 최대 30%)
func frost_chance() -> float:
	return minf(0.3, 0.01 * ring_stat("frost"))

func exp_need() -> float:
	return roundf(90.0 * pow(float(level()), 1.3))   # 12-02: 능력 포인트가 비싸진 만큼 레벨 곡선을 완만하게 (예전 70 × 레벨^1.6)

## 피해 계산 (공격력, 배율, 상대 방어력) → {dmg, crit}
func roll(attack: float, mult: float, target_def: float, crit_chance := 0.1, crit_mult := 1.6) -> Dictionary:
	var crit := randf() < crit_chance
	var d := attack * mult * randf_range(0.9, 1.1)
	if crit:
		d *= crit_mult
	d = maxf(1.0, d - target_def * 0.6)
	return {"dmg": roundf(d), "crit": crit}

func add_exp(n: float) -> void:
	p["exp"] = float(p["exp"]) + n
	while float(p["exp"]) >= exp_need():
		p["exp"] = float(p["exp"]) - exp_need()
		p["level"] = level() + 1
		p["hp"] = max_hp()
		level_up.emit(level())
		message.emit("메인 레벨 %d 달성! 능력 포인트 +1 (교관에게서 올릴 수 있습니다)" % level(), Color(0.55, 0.85, 1.0))
	changed.emit()

# ───────── 금화 (12-04 팀장님: 덕코프처럼 · 금고 없음) ─────────
## 돈은 전부 가방·창고의 금화 물건이다. 미궁에서는 가방 금화만, 은신처에서는 창고+가방 금화를 쓴다.
func _gold_srcs() -> Array:
	return ["bag"] if in_raid() else ["stash", "bag"]

## 한 칸판 속 어떤 물건의 개수 (겹친 묶음 포함)
func count_in(src: String, base: String) -> int:
	var n := 0
	for it: Dictionary in _list(src):
		if String(it.get("base", "")) == base:
			n += ItemDB.count(it)
	return n

## 시험용: 금화를 n개로 맞춘다 (은신처는 창고, 미궁은 가방)
func debug_set_gold(n: int) -> void:
	for src: String in ["stash", "bag"]:
		var lst := _list(src)
		for it: Dictionary in lst.duplicate():
			if ItemDB.is_gold(it):
				lst.erase(it)
	add_gold(n)

## 지금 쓸 수 있는 금화
func gold() -> int:
	var n := 0
	for src: String in _gold_srcs():
		for it: Dictionary in _list(src):
			if ItemDB.is_gold(it):
				n += ItemDB.count(it)
	return n

## 금화 내기: 창고 먼저, 모자라면 가방 (미궁에서는 가방만). 모자라면 아무것도 안 내고 false
func pay(n: int) -> bool:
	if n <= 0:
		return true
	if gold() < n:
		return false
	for src: String in _gold_srcs():
		var lst := _list(src)
		for it: Dictionary in lst.duplicate():
			if n <= 0:
				break
			if ItemDB.is_gold(it):
				var c := ItemDB.count(it)
				if c > n:
					it["n"] = c - n
					n = 0
				else:
					lst.erase(it)
					n -= c
	changed.emit()
	return true

## 금화 넣기: srcs 순서대로 같은 묶음에 채우고 빈칸에 새 묶음. 못 넣은 수를 돌려준다
func give_gold(n: int, srcs: Array = []) -> int:
	if srcs.is_empty():
		srcs = _gold_srcs()
	var left := n
	for src: String in srcs:
		while left > 0:
			var it := ItemDB.make_gold(next_uid(), mini(left, ItemDB.GOLD_STACK))
			var put := ItemDB.count(it)
			if _place(src, it):
				left -= put
			else:
				left -= put - int(it["n"])   # 일부는 묶음에 겹쳐 들어갔다
				break
	changed.emit()
	return left

## 번 돈 받기 (판 값 등). 자리가 없으면 마지막 금화 묶음에 한도를 넘겨서라도 얹는다 (돈이 사라지지 않게)
func add_gold(n: int) -> void:
	if n <= 0:
		return
	var left := give_gold(n)
	if left <= 0:
		return
	for src: String in _gold_srcs():
		for it: Dictionary in _list(src):
			if ItemDB.is_gold(it):
				it["n"] = ItemDB.count(it) + left
				changed.emit()
				return
	var g := ItemDB.make_gold(next_uid(), left)
	g["gx"] = 0
	g["gy"] = 0
	_list("bag" if in_raid() else "stash").append(g)   # 정말 자리가 하나도 없을 때만 (겹쳐 보임)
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

## 룬 판 → 다른 칸판(가방·창고)으로 빼기 (빈자리 자동)
func unrune(uid: int, dst := "bag") -> bool:
	for it: Dictionary in _list("rune"):
		if int(it["uid"]) == uid:
			for d2: String in ([dst, "bag"] if dst != "bag" else ["bag"]):
				var sp := find_spot_rot(_list(d2), it, _dims(d2))
				if sp.x >= 0:
					return move_item(uid, "rune", d2, sp.x, sp.y)
			message.emit("가방에 자리가 없습니다.", Color(1, 0.6, 0.5))
			return false
	return false

## 장착. src: 물건이 있는 곳(가방·창고·상자). 끼고 있던 것은 그 자리로 돌아간다
func equip(uid: int, src := "bag", _target_slot := "") -> bool:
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
	if not ItemDB.SLOTS.has(slot):
		if ItemDB.is_soul(it):
			message.emit("%s은 다시 낄 수 없습니다. 은신처 모르칸의 「혼 되살리기」로 원래 물건으로 되돌리세요." % String(it["name"]), ItemDB.SOUL_COLOR)
		elif ItemDB.is_material(it):
			message.emit("%s은(는) 낄 수 없습니다. 은신처 모르칸에게 가져가면 각인 재료로 씁니다." % String(it["name"]), ItemDB.ORB_COLOR)
		else:
			message.emit("%s은(는) 낄 수 없습니다. 상인에게 팔면 골드가 됩니다." % String(it["name"]), Color(1.0, 0.85, 0.4))
		return false
	if slot == "rune":
		return _equip_rune(it, src)
	var old: Dictionary = eq[slot] if eq.has(slot) and typeof(eq[slot]) == TYPE_DICTIONARY else {}
	list.remove_at(i)
	eq[slot] = it
	# 바꿔 낀 것을 넣을 자리가 있어야 한다 (가방을 바꾸면 줄 수도 달라진다)
	var ok := _all_inside("bag")
	if ok and not old.is_empty():
		# 되도록 새 물건이 있던 바로 그 칸에 넣는다
		# (src가 상자·창고면 가방이 꽉 차 있어도 그대로 맞바꾼다)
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

## 룬 끼기: 룬 판에 빈자리(돌려서도)가 있으면 거기로.
## 판이 꽉 찼으면 새 룬을 놓을 자리 중 밀려나는 룬들이 가장 약한 자리를 골라 맞바꾼다
## (밀려난 룬은 새 룬이 있던 칸판의 그 자리 → 빈자리 → 가방 순서로. 갈 곳이 없으면 끼지 않음)
func _equip_rune(it: Dictionary, src: String) -> bool:
	var runes := _list("rune")
	var list := _list(src)
	if src == "rune":
		return false
	var sp := find_spot_rot(runes, it, ItemDB.RUNE_DIMS)
	if sp.x >= 0:
		list.erase(it)
		it["gx"] = sp.x
		it["gy"] = sp.y
		runes.append(it)
		_after_equip(src)
		return true
	var ox := int(it.get("gx", 0))
	var oy := int(it.get("gy", 0))
	var rot0 := int(it.get("rot", 0))
	var cands: Array = []
	var rots: Array = [rot0] if ItemDB.base_size(it).x == ItemDB.base_size(it).y else [rot0, (rot0 + 1) % 4]
	for r: int in rots:
		it["rot"] = r
		var sz := ItemDB.size(it)
		for y in ItemDB.RUNE_DIMS.y - sz.y + 1:
			for x in ItemDB.RUNE_DIMS.x - sz.x + 1:
				var hit: Array = []
				var pw := 0.0
				for o: Dictionary in runes:
					var os := ItemDB.size(o)
					var gx := int(o.get("gx", 0))
					var gy := int(o.get("gy", 0))
					if x < gx + os.x and gx < x + sz.x and y < gy + os.y and gy < y + sz.y:
						hit.append(o)
						pw += ItemDB.power(o)
				cands.append({"x": x, "y": y, "rot": r, "hit": hit, "pw": pw})
	it["rot"] = rot0
	cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["pw"]) < float(b["pw"]))
	var best := {}
	var plan: Array = []
	for cd: Dictionary in cands:
		plan = _rune_plan(cd["hit"], it, src, ox, oy)
		if not plan.is_empty():
			best = cd
			break
	if best.is_empty():
		message.emit("룬 판에 자리가 없고, 밀려날 룬을 넣을 곳도 없습니다.", Color(1, 0.6, 0.5))
		return false
	var names: Array[String] = []
	for pl: Array in plan:
		var o2: Dictionary = pl[0]
		var g2: Dictionary = pl[2]
		runes.erase(o2)
		o2["gx"] = int(g2["gx"])
		o2["gy"] = int(g2["gy"])
		o2["rot"] = int(g2.get("rot", 0))
		_list(String(pl[1])).append(o2)
		names.append(String(o2["name"]))
	list.erase(it)
	it["rot"] = int(best["rot"])
	it["gx"] = int(best["x"])
	it["gy"] = int(best["y"])
	runes.append(it)
	message.emit("%s을(를) 꼈습니다. 빠진 룬: %s" % [String(it["name"]), ", ".join(names)], ItemDB.color(it))
	_after_equip(src)
	return true

## 밀려날 룬들이 갈 곳 맞춰 보기 → [[룬, 갈 칸판, 자리 사본], ...] (못 넣으면 빈 배열)
func _rune_plan(hit: Array, it: Dictionary, src: String, ox: int, oy: int) -> Array:
	var list := _list(src)
	var sim_src: Array = list.filter(func(o: Dictionary) -> bool: return int(o["uid"]) != int(it["uid"]))
	var sim_bag: Array = sim_src if src == "bag" else (p["bag"] as Array).duplicate()
	var plan: Array = []
	var first := true
	for o: Dictionary in hit:
		var g := o.duplicate()
		var dst := ""
		if first and fits(sim_src, g, ox, oy, _dims(src)):
			g["gx"] = ox
			g["gy"] = oy
			dst = src
		else:
			var bp := find_spot_rot(sim_src, g, _dims(src))
			if bp.x >= 0:
				g["gx"] = bp.x
				g["gy"] = bp.y
				dst = src
			elif src != "bag":
				bp = find_spot_rot(sim_bag, g, _dims("bag"))
				if bp.x >= 0:
					g["gx"] = bp.x
					g["gy"] = bp.y
					dst = "bag"
		if dst == "":
			return []
		first = false
		(sim_src if dst == src else sim_bag).append(g)
		plan.append([o, dst, g])
	return plan

func _after_equip(src: String) -> void:
	if src == "loot" and in_raid():
		raid["items"] = int(raid.get("items", 0)) + 1
	p["hp"] = minf(float(p["hp"]), max_hp())
	changed.emit()
	save()

func sell(uid: int) -> void:
	var i := find_bag(uid)
	if i < 0:
		return
	if ItemDB.is_gold(p["bag"][i]):
		return   # 금화는 팔 수 없다
	var bag: Array = p["bag"]
	var price := ItemDB.sell_price(bag[i])
	bag.remove_at(i)
	add_gold(price)
	save()

func buy_scroll() -> bool:
	if gold() < SCROLL_PRICE:
		return false
	pay(SCROLL_PRICE)
	p["scrolls"] = int(p["scrolls"]) + 1
	changed.emit()
	return true

# ───────── 치유 물약 (12-04 이슈 #36): 하급·중급 · 10초 동안 나눠 회복 · 공용 대기 60초 · 중독 없음 ─────────
const POTION_CD := 60.0          # 물약 재사용 대기 (초, 하급·중급 공용)
const POTION_DUR := 10.0         # 회복이 나뉘어 들어가는 시간 (초)
## 물약 2종. pct = 최대 생명 기준 총 회복 %, recipe = 연금술사 제작 재료
const POTIONS := {
	"lo": {"name": "하급 치유 물약", "key": "pot_lo", "pct": 15.0, "icon": "potion_lo", "recipe": {"blood_herb": 2, "life_moss": 1}},
	"hi": {"name": "중급 치유 물약", "key": "pot_hi", "pct": 25.0, "icon": "potion_hi", "recipe": {"blood_herb": 3, "life_moss": 2, "beast_essence": 1}},
}
const POTION_ORDER := ["lo", "hi"]

## 지속 회복 (마시고 10초): 남은 초 · 초당 회복량. 맞아도 끊기지 않는다
var hot_left := 0.0
var hot_rate := 0.0

func potions(kind: String) -> int:
	return int(p.get(String(POTIONS[kind]["key"]), 0))

func add_potions(kind: String, n: int) -> void:
	var k := String(POTIONS[kind]["key"])
	p[k] = maxi(0, int(p.get(k, 0)) + n)
	changed.emit()

func potions_total() -> int:
	return potions("lo") + potions("hi")

## 물약 단추로 마실 종류 (고른 것이 떨어지면 남은 쪽)
func potion_sel() -> String:
	var k := String(p.get("pot_sel", "lo"))
	if potions(k) <= 0:
		for o: String in POTION_ORDER:
			if potions(o) > 0:
				return o
	return k

func cycle_potion_sel() -> void:
	p["pot_sel"] = "hi" if potion_sel() == "lo" else "lo"
	changed.emit()

## 약초 지식(곱하기) · 갑옷 약초 각인 ×1.25
func potion_heal_mult() -> float:
	return (1.0 + 0.01 * skill_val("herb")) * (1.25 if ins_on("herb") else 1.0)

## 이 물약 하나의 총 회복량
func potion_heal(kind: String) -> float:
	return max_hp() * 0.01 * float(POTIONS[kind]["pct"]) * potion_heal_mult()

func use_potion(kind := "") -> bool:
	if kind == "":
		kind = potion_sel()
	if potions(kind) <= 0 or float(p["hp"]) >= max_hp() or hot_left > 0.0:
		return false
	add_potions(kind, -1)
	hot_left = POTION_DUR
	hot_rate = potion_heal(kind) / POTION_DUR
	return true

## 매 프레임 (영웅): 지속 회복
func hot_tick(delta: float) -> void:
	if hot_left <= 0.0:
		return
	var dt := minf(delta, hot_left)
	hot_left -= dt
	heal(hot_rate * dt)

func stop_hot() -> void:
	hot_left = 0.0
	hot_rate = 0.0

## 연금술사: 이 물약을 n개 만들 재료가 있나 / 만들기 (창고 → 가방 순서로 재료를 씀)
func can_brew(kind: String, n := 1) -> bool:
	if in_raid() or n <= 0:
		return false
	var rc: Dictionary = POTIONS[kind]["recipe"]
	for b: String in rc:
		if count_base(b) < int(rc[b]) * n:
			return false
	return true

func brew_max(kind: String) -> int:
	var rc: Dictionary = POTIONS[kind]["recipe"]
	var m := 999
	for b: String in rc:
		m = mini(m, count_base(b) / int(rc[b]))
	return m

func brew(kind: String, n := 1) -> bool:
	if not can_brew(kind, n):
		return false
	var rc: Dictionary = POTIONS[kind]["recipe"]
	for b: String in rc:
		use_base(b, int(rc[b]) * n)
	add_potions(kind, n)
	save()
	return true
