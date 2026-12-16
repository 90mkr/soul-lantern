class_name TideGame
extends TideLab
## 「황혼의 인양꾼」(가제) 본판 — 이슈 #40 (12-16 팀장님 「그냥 게임 하나를 만들어버려」)
## 이끼숲 섬(거점) → 돌문 → 시간의 탑 1구역(1·2층 → 3층 문지기) → 귀환 등불로 건져 나옴 → 등불에서 강화 → 다시
## 웹 주소 ?tide=1 · 실행 인자 --tidegame  (점검: --tidegame --labtest)
## 조작(시험판에 더해): X 살피기·열기·줍기·쉬기 · B 가방 · H 조작 보기
## 숫자는 아래 표(ITEMS·LOOT·UPS·KINDS)와 R 에 모음 — 여기만 고치면 균형이 바뀜

const GW := 48
const SAVE := "user://tide_save.json"
const ICON := "res://assets/icons/"
const DUN := "res://assets/models/dungeon/"

## 규칙 숫자 (처음 값)
const R := {
	"lamp": 150.0, "pool": 40.0, "dusk_dps": 1.0,      # 랜턴 시간(초) · 빛 웅덩이 · 랜턴이 꺼진 뒤 초당 피해
	"wraith_speed": 3.3, "wraith_dmg": 30.0, "wraith_gap": 1.4,   # 황혼의 파수꾼: 빠르기(플레이어 5.0) · 닿으면 피해 · 다시 닿기까지
	"barrel_drop": 0.6, "barrel_lamp": 0.12, "relic_chest": 0.15,  # 통을 부수면 물건 / 랜턴 불씨 확률 · 황금 상자에서 유물
	"depth_hp": 0.25, "depth_dmg": 0.15, "depth_val": 0.3, "depth_max": 5,  # 황혼 깊이 1마다: 적 체력·피해·물건 값
	"orb_speed": 9.0, "orb_back": 60.0,                # 주술사의 구슬 빠르기 · 되받아쳤을 때 피해
	"bag_w": 4, "bag_h": 3,                             # 가방 칸
	"notice": 10.0, "notice_isle": 8.0,                 # 적이 알아채는 거리
	"drop_minion": 0.4, "drop_warrior": 0.7,            # 쓰러뜨리면 물건을 떨어뜨릴 확률
}

## 건지는 물건: n 이름 · w×h 칸 · v 값(시간 조각) · i 그림
const ITEMS := {
	"bone": {"n": "삭은 뼛조각", "w": 1, "h": 1, "v": 3, "i": "junk_bone"},
	"coin": {"n": "옛 금화", "w": 1, "h": 1, "v": 8, "i": "gold_coin"},
	"scroll": {"n": "젖은 두루마리", "w": 1, "h": 1, "v": 10, "i": "scroll"},
	"ring": {"n": "금반지", "w": 1, "h": 1, "v": 14, "i": "gold_ring"},
	"ruby": {"n": "붉은 보석", "w": 1, "h": 1, "v": 22, "i": "gem_ruby"},
	"sapphire": {"n": "푸른 보석", "w": 1, "h": 1, "v": 26, "i": "gem_sapphire"},
	"book": {"n": "옛 왕국의 책", "w": 1, "h": 2, "v": 24, "i": "book"},
	"cup": {"n": "금잔", "w": 1, "h": 2, "v": 30, "i": "gold_cup"},
	"bar": {"n": "금괴", "w": 2, "h": 1, "v": 45, "i": "gold_bar"},
	"lamp": {"n": "은 랜턴", "w": 1, "h": 2, "v": 60, "i": "lantern_silver"},
	"crown": {"n": "가라앉은 왕관", "w": 2, "h": 2, "v": 90, "i": "gold_crown"},
	"core": {"n": "시간 조각 핵", "w": 2, "h": 2, "v": 160, "i": "elite_core"},
	# 유물 (값은 없고, 들고 나오면 영영 내 것 — 등불에서 2개까지 장착)
	"r_whet": {"n": "유물 · 붉은 숫돌", "w": 1, "h": 1, "v": 0, "i": "rune_destroy", "relic": "whet"},
	"r_ring": {"n": "유물 · 시간의 반지", "w": 1, "h": 1, "v": 0, "i": "ring_time", "relic": "ring"},
	"r_wick": {"n": "유물 · 긴 심지", "w": 1, "h": 1, "v": 0, "i": "ring_lamp", "relic": "wick"},
	"r_seal": {"n": "유물 · 처형자의 인장", "w": 1, "h": 1, "v": 0, "i": "rune_life", "relic": "seal"},
	"r_wind": {"n": "유물 · 바람 반지", "w": 1, "h": 1, "v": 0, "i": "ring_wind", "relic": "wind"},
	"r_greed": {"n": "유물 · 탐욕의 룬", "w": 1, "h": 1, "v": 0, "i": "rune_fortune", "relic": "greed"},
}
## 유물: n 이름 · d 효과
const RELICS := {
	"whet": {"n": "붉은 숫돌", "d": "등 뒤 치명타 1.5배 → 2배", "i": "rune_destroy"},
	"ring": {"n": "시간의 반지", "d": "패링하면 집중력 +25, 체력 +4", "i": "ring_time"},
	"wick": {"n": "긴 심지", "d": "랜턴 시간 +45초", "i": "ring_lamp"},
	"seal": {"n": "처형자의 인장", "d": "처형하면 회복 병 +1", "i": "rune_life"},
	"wind": {"n": "바람 반지", "d": "걷기 +8%, 구르기 기력 −5", "i": "ring_wind"},
	"greed": {"n": "탐욕의 룬", "d": "물건 값 +25%, 받는 피해 +15%", "i": "rune_fortune"},
}
const RELIC_SLOTS := 2
## 층마다 나오는 물건 [이름, 무게]
const LOOT := [
	[["bone", 20], ["coin", 30], ["scroll", 15], ["ring", 15], ["book", 10], ["cup", 6], ["ruby", 4]],
	[["coin", 15], ["ring", 20], ["ruby", 18], ["sapphire", 12], ["cup", 14], ["book", 8], ["bar", 9], ["lamp", 4]],
	[["ruby", 15], ["sapphire", 18], ["bar", 22], ["lamp", 18], ["crown", 15], ["cup", 12]],
]
## 등불 강화: 값(시간 조각)은 단계마다
const UPS := {
	"flask": {"n": "회복 병 +1", "cost": [60, 120]},
	"lamp": {"n": "랜턴 시간 +30초", "cost": [40, 80, 120]},
	"hp": {"n": "체력 +15", "cost": [50, 100, 150]},
	"edge": {"n": "검 벼리기 (피해 +10%)", "cost": [60, 120, 180]},
	"bag": {"n": "가방 +1줄 (4칸)", "cost": [80, 160]},
}
const UP_ORDER := ["flask", "lamp", "hp", "edge", "bag"]

const SK := "res://assets/models/chars/"
## 탑의 적 (황혼에 삭은 것들). 패턴 걸음: kind 흰(normal)·붉은(red)·노란(yellow) · wind 예고 시간 · hold 일부러 늦추는 시간(속임 박자)
const KINDS := {
	"minion": {"id": "minion", "name": "삭은 졸개", "file": SK + "Skeleton_Minion.glb", "height": 1.7,
		"keep": ["Skeleton_Minion_Eyes", "Skeleton_Minion_Jaw"], "weapon": "Skeleton_Blade",
		"hp": 80.0, "post": 60.0, "speed": 3.6, "reach": 2.0,
		"anim": "1H_Melee_Attack_Slice_Diagonal", "a_hit": 0.42, "a_end": 1.0,
		"pats": {
			"quick": {"w": 60, "steps": [{"kind": "normal", "wind": 0.5, "dmg": 9.0}, {"kind": "normal", "wind": 0.32, "dmg": 9.0, "anim": "1H_Melee_Attack_Slice_Horizontal", "a_hit": 0.4, "a_end": 1.07}], "rec": 0.8},
			"chop": {"w": 40, "steps": [{"kind": "normal", "wind": 0.65, "dmg": 14.0, "anim": "1H_Melee_Attack_Chop", "a_hit": 0.5, "a_end": 1.07}], "rec": 0.9},
		}},
	"warrior": {"id": "warrior", "name": "삭은 전사", "file": SK + "Skeleton_Warrior.glb", "height": 2.05,
		"keep": ["Skeleton_Warrior_Eyes", "Skeleton_Warrior_Jaw"], "weapon": "Skeleton_Axe",
		"hp": 200.0, "post": 100.0, "speed": 2.9, "reach": 2.2,
		"anim": "1H_Melee_Attack_Slice_Diagonal", "a_hit": 0.42, "a_end": 1.0,
		"pats": {
			"quick": {"w": 40, "steps": [{"kind": "normal", "wind": 0.55, "dmg": 12.0}, {"kind": "normal", "wind": 0.35, "dmg": 12.0, "anim": "1H_Melee_Attack_Slice_Horizontal", "a_hit": 0.4, "a_end": 1.07}], "rec": 0.9},
			"red": {"w": 25, "steps": [{"kind": "red", "wind": 0.9, "dmg": 26.0, "anim": "1H_Melee_Attack_Chop", "a_hit": 0.5, "a_end": 1.07}], "rec": 1.1},
			"spin": {"w": 15, "steps": [{"kind": "yellow", "wind": 0.9, "dmg": 22.0, "anim": "2H_Melee_Attack_Spin", "a_hit": 1.0, "a_end": 2.4}], "rec": 1.1},
			"feint": {"w": 20, "steps": [{"kind": "red", "wind": 0.9, "hold": 0.55, "dmg": 26.0, "anim": "1H_Melee_Attack_Chop", "a_hit": 0.5, "a_end": 1.07}], "rec": 1.1},
		}},
	"caster": {"id": "caster", "name": "삭은 주술사", "file": SK + "Skeleton_Minion.glb", "height": 1.8,
		"keep": ["Skeleton_Minion_Eyes", "Skeleton_Minion_Jaw"], "tint": Color(0.72, 0.5, 1.0),
		"hp": 70.0, "post": 50.0, "speed": 2.7, "reach": 8.5, "flee": 4.0,
		"anim": "Spellcast_Shoot", "a_hit": 0.45, "a_end": 0.93,
		"pats": {
			"bolt": {"w": 100, "steps": [{"kind": "normal", "wind": 0.9, "dmg": 14.0, "shot": true, "rush": 0.0}], "rec": 1.7},
		}},
	"keeper": {"id": "keeper", "name": "1구역 문지기 — 삭은 기사", "file": SK + "Skeleton_Warrior.glb", "height": 3.3,
		"keep": ["Skeleton_Warrior_Eyes", "Skeleton_Warrior_Jaw", "Skeleton_Warrior_Cloak"], "weapon": "Skeleton_Axe",
		"boss": true, "armor": true, "rad": 1.45, "reach_mul": 1.45,
		"hp": 900.0, "post": 180.0, "speed": 2.5, "speed2": 1.3, "reach": 3.1,
		"anim": "2H_Melee_Attack_Slice", "a_hit": 0.5, "a_end": 1.1,
		"pats": {
			"cleave": {"w": 35, "steps": [{"kind": "normal", "wind": 0.75, "dmg": 18.0}, {"kind": "normal", "wind": 0.5, "dmg": 18.0, "anim": "1H_Melee_Attack_Slice_Horizontal", "a_hit": 0.4, "a_end": 1.07}], "rec": 1.2},
			"slam": {"w": 25, "steps": [{"kind": "red", "wind": 1.0, "dmg": 32.0, "anim": "2H_Melee_Attack_Chop", "a_hit": 0.8, "a_end": 1.63}], "rec": 1.4},
			"delay": {"w": 25, "steps": [{"kind": "red", "wind": 1.0, "hold": 0.7, "dmg": 34.0, "anim": "2H_Melee_Attack_Chop", "a_hit": 0.8, "a_end": 1.63}], "rec": 1.4},
			"spin": {"w": 15, "steps": [{"kind": "yellow", "wind": 1.0, "dmg": 26.0, "anim": "2H_Melee_Attack_Spin", "a_hit": 1.0, "a_end": 2.4}], "rec": 1.3},
		},
		"pats2": {
			"combo": {"w": 30, "steps": [{"kind": "normal", "wind": 0.6, "dmg": 18.0}, {"kind": "normal", "wind": 0.4, "dmg": 18.0, "anim": "1H_Melee_Attack_Slice_Horizontal", "a_hit": 0.4, "a_end": 1.07},
				{"kind": "red", "wind": 0.8, "hold": 0.5, "dmg": 34.0, "anim": "2H_Melee_Attack_Chop", "a_hit": 0.8, "a_end": 1.63}], "rec": 1.3},
			"leap": {"w": 25, "steps": [{"kind": "red", "wind": 0.95, "dmg": 36.0, "rush": 7.0, "anim": "1H_Melee_Attack_Jump_Chop", "a_hit": 0.75, "a_end": 1.33}], "rec": 1.3},
			"delay": {"w": 25, "steps": [{"kind": "red", "wind": 0.9, "hold": 0.9, "dmg": 36.0, "anim": "2H_Melee_Attack_Chop", "a_hit": 0.8, "a_end": 1.63}], "rec": 1.2},
			"spin": {"w": 20, "steps": [{"kind": "yellow", "wind": 0.85, "dmg": 28.0, "anim": "2H_Melee_Attack_Spin", "a_hit": 1.0, "a_end": 2.4}, {"kind": "yellow", "wind": 0.7, "dmg": 28.0, "anim": "2H_Melee_Attack_Spin", "a_hit": 1.0, "a_end": 2.4}], "rec": 1.5},
		}},
}

# ───────── 상태 ─────────
var zone_id := "isle"
var floor_n := 0
var run_seed := 1
var cells := PackedByteArray()      # 탑 층의 걸을 수 있는 칸 (1 = 바닥)
var rooms: Array = []               # Rect2i, 지나가는 순서대로
var boss_room := Rect2i()
var frng := RandomNumberGenerator.new()
var inter: Array = []               # 살필 수 있는 것 {k, p, r, label, ...}
var bag: Array = []                 # {id, x, y, w, h}
var shards := 0                     # 시간 조각 (화폐)
var ups := {"flask": 0, "lamp": 0, "hp": 0, "edge": 0, "bag": 0}
var lost_bag := {}                  # {floor, items} — 쓰러져서 두고 온 가방 (한 번만 되찾을 수 있음)
var boss_done := false
var best_floor := 0
var lamp_t := 0.0
var lamp_max := 150.0
var dusk := false
var lamp: OmniLight3D
var mus: AudioStreamPlayer
var mus_now := ""
var title_on := true
var help_on := false
var bag_on := false
var menu_on := false
var gui := {}
var vig: ShaderMaterial
var save_path := SAVE
var flow := PackedInt32Array()      # 플레이어까지의 칸 거리 (적이 길을 돌아오는 데 씀)
var flow_cell := Vector2i(-99, -99)
var seen := PackedByteArray()       # 지도에 밝혀진 칸
var seen_cell := Vector2i(-99, -99)
var mini: MiniMap
var orbs: Array = []                # 주술사의 구슬 {n, dir, dmg, life, by, back}
var breaks: Array = []              # 부술 수 있는 통 {p, node, ob}
var wraith: Body = null             # 황혼의 파수꾼 (랜턴이 꺼지면 나타남, 잡을 수 없음)
var wraith_pos := Vector3.ZERO
var wraith_cd := 0.0
var relics: Array = []              # 가진 유물
var equipped: Array = []            # 장착한 유물 (RELIC_SLOTS 개까지)
var depth := 0                      # 황혼 깊이 (문지기를 잡고 나올 때마다 +1)
var boss_run := false               # 이번 판에 문지기를 잡았는지
var runs := 0
var boss_met := false

## 작은 지도 (화면과 같은 방향으로 45° 돌려 그림)
class MiniMap extends Control:
	var g = null
	func _draw() -> void:
		if g == null or g.zone_id != "tower" or g.seen.size() < 48 * 48:
			return
		var s := 3.0
		draw_set_transform(size * 0.5, PI * 0.25, Vector2.ONE)
		var o := Vector2(-24.0 * s, -24.0 * s)
		draw_rect(Rect2(o, Vector2(48.0 * s, 48.0 * s)), Color(0.02, 0.04, 0.08, 0.45))
		draw_rect(Rect2(o, Vector2(48.0 * s, 48.0 * s)), Color(0.85, 0.7, 0.4, 0.35), false, 1.0)
		for cz in 48:
			for cx in 48:
				if g.seen[cz * 48 + cx] == 1:
					draw_rect(Rect2(o + Vector2(cx * s, cz * s), Vector2(s, s)), Color(0.6, 0.7, 0.9, 0.75))
		for it in g.inter:
			var c: Vector2i = g._cell_of(it["p"])
			if c.x < 0 or c.y < 0 or c.x >= 48 or c.y >= 48 or g.seen[c.y * 48 + c.x] != 1:
				continue
			var col := Color(0, 0, 0, 0)
			var r := 3.0
			match String(it["k"]):
				"anchor":
					col = Color(1.0, 0.8, 0.3)
					r = 4.5
				"stairs":
					col = Color(0.3, 0.9, 1.0)
					r = 4.5
				"pool":
					col = Color(0.8, 1.0, 1.0)
				"chest", "lostbag":
					col = Color(1.0, 0.6, 0.2)
					r = 2.5
			if col.a > 0.0:
				draw_circle(o + Vector2(c) * s + Vector2(s, s) * 0.5, r, col)
		for f in g.foes:
			if f.alive() and f.awake:
				var fc: Vector2i = g._cell_of(f.pos)
				draw_circle(o + Vector2(fc) * s + Vector2(s, s) * 0.5, 2.2, Color(1.0, 0.3, 0.3))
		if g.wraith != null:
			var wc: Vector2i = g._cell_of(g.wraith_pos)
			draw_circle(o + Vector2(wc) * s + Vector2(s, s) * 0.5, 4.0, Color(0.8, 0.3, 1.0))
		var pc: Vector2i = g._cell_of(g.p_pos)
		draw_circle(o + Vector2(pc) * s + Vector2(s, s) * 0.5, 3.2, Color(1, 1, 1))

static func game_wanted() -> bool:
	if OS.get_cmdline_user_args().has("--tidegame"):
		return true
	if OS.has_feature("web"):
		var q = JavaScriptBridge.eval("window.location.search", true)
		return typeof(q) == TYPE_STRING and String(q).contains("tide") and not String(q).contains("tidelab")
	return false

func _init() -> void:
	super._init()
	foe_respawn = false
	shrine_prompt = false
	show_foe_id = false

func _title() -> String:
	return "이끼숲 섬"

func _guide_text() -> String:
	if not help_on:
		return "H 조작 보기  ·  B 가방  ·  X 살피기"
	return "WASD 이동  ·  왼쪽 클릭 공격 (3연타 · 길게 = 모아 베기)  ·  오른쪽 막기 · 맞기 직전에 누르면 패링  ·  쉬프트 구르기\nQ 돌진 베기 · E 방패 반격 (집중력)  ·  F 처형  ·  등 뒤에서 치면 치명타  ·  R 회복 병\nX 살피기 (상자·계단·등불)  ·  B 가방 (물건을 누르면 버림)  ·  1 검·방패 · 2 활  ·  휠 클릭 락온  ·  ESC 일시정지\n탑 안에서는 랜턴이 꺼지기 전에 「귀환 등불」로 나와야 건진 물건이 내 것  ·  H 닫기"

# ───────── 적 종류 ─────────
func _foe_kind(id: String) -> Dictionary:
	if KINDS.has(id):
		return KINDS[id]
	var d := super._foe_kind(id)
	d["hp"] = 180.0      # 섬의 고블린은 손 풀기 상대
	return d

func _add_foe(at: Vector3, kind_id := "") -> Foe:
	var f := super._add_foe(at, kind_id)
	f.awake = false
	if zone_id == "tower" and depth > 0:
		f.max_hp *= 1.0 + float(R["depth_hp"]) * float(depth)
		f.hp = f.max_hp
	if f.kind.has("tint"):
		for mi: MeshInstance3D in f.b.meshes:
			if mi.mesh == null:
				continue
			for s in mi.mesh.get_surface_count():
				var sm := mi.get_surface_override_material(s) as ShaderMaterial
				if sm != null:
					sm.set_shader_parameter("tint", f.kind["tint"])
	var sc := maxf(0.001, f.b.model.scale.x)
	if f.kind.has("weapon"):
		var sk := f.b.model.find_child("Skeleton3D", true, false) as Skeleton3D
		var ps := load(SK + String(f.kind["weapon"]) + ".gltf") as PackedScene
		if sk != null and ps != null and sk.find_bone("handslot.r") >= 0:
			var ba := BoneAttachment3D.new()
			ba.bone_name = "handslot.r"
			sk.add_child(ba)
			var w := ps.instantiate() as Node3D
			ba.add_child(w)
			for mi: MeshInstance3D in w.find_children("*", "MeshInstance3D", true, false):
				_toon(mi, sc, true)
				mi.material_overlay = f.b.over
	for mi: MeshInstance3D in f.b.meshes:
		if String(mi.name).contains("Eyes"):
			for s in mi.mesh.get_surface_count():
				mi.set_surface_override_material(s, _glow_mat(Color(0.4, 0.95, 1.0) if not f.kind.get("boss", false) else Color(1.0, 0.45, 0.3), 2.6))
	return f

func _toon(mi: MeshInstance3D, sc: float, foe: bool) -> void:
	if mi.mesh == null:
		return
	for s in mi.mesh.get_surface_count():
		var src := mi.get_active_material(s)
		var tex: Texture2D = white_tex
		var tint := Color.WHITE
		if src is BaseMaterial3D:
			if (src as BaseMaterial3D).albedo_texture != null:
				tex = (src as BaseMaterial3D).albedo_texture
			tint = (src as BaseMaterial3D).albedo_color
		var m := _smat("actor", {"tex": tex, "tint": tint, "sat": 1.25, "rim_col": Color(1.0, 0.8, 0.6), "rim": 0.5})
		m.next_pass = _smat("outline", {"width": 0.024 / sc, "color": Color(0.16, 0.08, 0.1) if foe else Color(0.1, 0.09, 0.2)})
		mi.set_surface_override_material(s, m)

func _foe_notice(f: Foe, dist: float) -> bool:
	if zone_id != "tower":
		return dist <= R["notice_isle"]
	if f.kind.get("boss", false):
		var c := _cell_of(p_pos)
		return boss_room.has_point(c)
	return dist <= R["notice"] and _los(f.pos, p_pos)

func _chase_dir(f: Foe, dirp: Vector3) -> Vector3:
	if zone_id != "tower":
		return dirp
	# 몸이 지나갈 만큼 넓게 트여 있을 때만 곧장 간다
	var side := Vector3(-dirp.z, 0, dirp.x) * 0.45
	if _los(f.pos, p_pos) and _los(f.pos + side, p_pos + side) and _los(f.pos - side, p_pos - side):
		return dirp
	_flow_update()
	var c := _cell_of(f.pos)
	if not _walk(c.x, c.y) or flow.size() < GW * GW:
		return dirp
	var best := flow[c.y * GW + c.x]
	var out := Vector3.ZERO
	for e in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
		var nb: Vector2i = c + e
		if not _walk(nb.x, nb.y):
			continue
		if e.x != 0 and e.y != 0 and not (_walk(c.x + e.x, c.y) and _walk(c.x, c.y + e.y)):
			continue   # 모서리를 가로지르지 않음
		var v := flow[nb.y * GW + nb.x]
		if v < best:
			best = v
			out = _cell_pos(nb) - f.pos
	out.y = 0
	return out.normalized() if out.length() > 0.01 else dirp

func _flow_update() -> void:
	var pc := _cell_of(p_pos)
	if pc == flow_cell or not _walk(pc.x, pc.y):
		return
	flow_cell = pc
	flow.resize(GW * GW)
	flow.fill(9999)
	var q := PackedInt32Array([pc.y * GW + pc.x])
	flow[q[0]] = 0
	var head := 0
	while head < q.size():
		var i := q[head]
		head += 1
		var d := flow[i] + 1
		if d > 400:
			continue
		var cx := i % GW
		var cz := i / GW
		for e in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = cx + e.x
			var nz: int = cz + e.y
			if _walk(nx, nz) and flow[nz * GW + nx] > d:
				flow[nz * GW + nx] = d
				q.append(nz * GW + nx)

func _blocked_view(f: Foe) -> bool:
	return zone_id == "tower" and f.kind.has("flee") and not _los(f.pos, p_pos)

func _shot_blocked(_from: Vector3, to: Vector3) -> bool:
	if zone_id != "tower":
		return false
	var c := _cell_of(to)
	return not _walk(c.x, c.y)

## 주술사의 구슬: 구르기로 피하거나, 막거나, 패링하면 되받아친다
func _foe_shoot(f: Foe, st: Dictionary) -> void:
	var dir := p_pos - f.pos
	dir.y = 0
	dir = dir.normalized() if dir.length() > 0.01 else f.b.fwd()
	var n := _mesh(zone, unit_sphere, _glow_mat(Color(0.75, 0.4, 1.0), 3.0), f.pos + Vector3(0, 1.25, 0) + dir * 0.6, Vector3.ONE * 0.24, Vector3.ZERO, false)
	orbs.append({"n": n, "dir": dir, "dmg": float(st["dmg"]) * foe_dmg_mul, "life": 3.0, "by": f, "back": false})
	sfx.play("laser", -8.0, 1.2)
	events.append("구슬")

func _update_orbs(dt: float) -> void:
	for o in orbs.duplicate():
		var n: MeshInstance3D = o["n"]
		if not is_instance_valid(n):
			orbs.erase(o)
			continue
		var back: bool = o["back"]
		n.position += (o["dir"] as Vector3) * float(R["orb_speed"]) * (1.8 if back else 1.0) * dt
		o["life"] = float(o["life"]) - dt
		var flat := Vector3(n.position.x, 0, n.position.z)
		var c := _cell_of(flat)
		var gone := float(o["life"]) <= 0.0 or (zone_id == "tower" and not _walk(c.x, c.y))
		if not gone and back:
			for f: Foe in foes:
				if f.alive() and flat.distance_to(f.pos) < 0.95:
					_damage_enemy(f, float(R["orb_back"]), 50.0, 1.5, o["dir"], 0.07, 0.12, true)
					gone = true
					break
		elif not gone and p_state != "dead" and flat.distance_to(p_pos) < 0.75 and not _iframe():
			gone = true
			var now := Time.get_ticks_msec()
			var from_dir := -(o["dir"] as Vector3)
			if weapon == "sword" and not p_parry_used and now - p_parry_ms <= int(T["parry_win"] * 1000.0) and p_state in ["free", "attack", "charge", "blockhit"]:
				p_parry_used = true
				gone = false
				o["back"] = true
				o["life"] = 3.0
				var by: Foe = o["by"]
				var bd: Vector3 = (by.pos - p_pos) if (by != null and foes.has(by)) else from_dir
				bd.y = 0
				o["dir"] = bd.normalized() if bd.length() > 0.01 else from_dir
				n.material_override = _glow_mat(Color(1.0, 0.85, 0.4), 3.0)
				pb.face(from_dir, true)
				pb.play("Block_Hit", 0.02, 1.6)
				_say("되받아쳤다!", Color(1.0, 0.95, 0.6))
				_sparks(p_pos + Vector3(0, 1.2, 0), Color(1.0, 0.85, 0.4), 26, 8.0)
				sfx.play("block", 2.0, 1.25)
				sfx.play("perfect", -4.0)
				_hitstop(0.1)
				_gain_fp(fp_parry)
				_on_parry(null)
				events.append("되받아침")
			elif p_state == "free" and _guarding() and rad_to_deg(pb.fwd().angle_to(from_dir)) <= float(T["shield_ang"] if has_shield else T["guard_ang"]):
				p_stam = maxf(0.0, p_stam - float(o["dmg"]) * 1.2)
				p_stam_t = 0.0
				pb.play("Block_Hit", 0.03, 1.4)
				sfx.play("block", 0.0)
				events.append("구슬 막음")
			else:
				_hurt_player(float(o["dmg"]), flat - (o["dir"] as Vector3))
		if gone:
			_sparks(n.position, Color(0.75, 0.45, 1.0) if not back else Color(1.0, 0.85, 0.4), 14, 4.0)
			n.queue_free()
			orbs.erase(o)

func _on_parry(_f: Foe) -> void:
	if equipped.has("ring"):
		p_hp = minf(max_hp, p_hp + 4.0)

func _on_execute() -> void:
	if equipped.has("seal") and flasks < max_flasks:
		flasks += 1
		_say("처형자의 인장 — 회복 병 +1", Color(1.0, 0.86, 0.5), 1.0)

## 휘두른 범위 안의 통을 부순다
func _after_strike(a: Dictionary) -> void:
	for b in breaks.duplicate():
		var to: Vector3 = b["p"] - p_pos
		to.y = 0
		if to.length() <= float(a.get("range", 2.3)) + 0.3 and rad_to_deg(pb.fwd().angle_to(to.normalized())) <= float(a.get("arc", 120.0)) * 0.5 + 10.0:
			_break(b)

func _break(b: Dictionary) -> void:
	breaks.erase(b)
	obstacles.erase(b["ob"])
	if is_instance_valid(b["node"]):
		(b["node"] as Node).queue_free()
	var bp: Vector3 = b["p"]
	_sparks(bp + Vector3(0, 0.5, 0), Color(0.75, 0.5, 0.3), 22, 5.0)
	sfx.play("drop", 0.0, 0.8)
	sfx.play("hit_heavy", -8.0)
	shake = maxf(shake, 0.06)
	events.append("통 부숨")
	var r := randf()
	if r < float(R["barrel_lamp"]):
		lamp_t = minf(lamp_max, lamp_t + 10.0)
		_say("랜턴 불씨 +10초", Color(1.0, 0.8, 0.45), 0.9)
		_sparks(bp + Vector3(0, 0.6, 0), Color(1.0, 0.8, 0.4), 16, 3.0)
		sfx.play("lantern_up", -6.0)
	elif r < float(R["barrel_lamp"]) + float(R["barrel_drop"]):
		_drop_item(["bone", "coin", "coin", "coin", "scroll", "ring"][randi() % 6], bp)

func _add_barrels(at: Vector3) -> void:
	var n := frng.randi_range(2, 3)
	for i in n:
		var bp := at + Vector3(frng.randf_range(-0.9, 0.9), 0, frng.randf_range(-0.9, 0.9))
		if i == 0:
			bp = at
		var c := _cell_of(bp)
		if not _walk(c.x, c.y):
			continue
		var node := _prop("barrel_small", bp, 0.6, frng.randf() * TAU)
		var ob := {"p": bp, "r": 0.42}
		obstacles.append(ob)
		breaks.append({"p": bp, "node": node, "ob": ob})

# ───────── 황혼의 파수꾼 ─────────
func _wraith_on() -> void:
	if wraith != null:
		return
	wraith = Body.new(self, SK + "Rogue_Hooded.glb", 3.0, [], ["Idle", "Walking_A"])
	var sc := maxf(0.001, wraith.model.scale.x)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.albedo_color = Color(0.05, 0.02, 0.1)
	dm.next_pass = _smat("outline", {"width": 0.05 / sc, "color": Color(0.7, 0.25, 1.0)})
	for mi: MeshInstance3D in wraith.meshes:
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			mi.set_surface_override_material(s, dm)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var a := randf() * TAU
	wraith_pos = p_pos + Vector3(cos(a), 0, sin(a)) * 13.0
	wraith.root.position = wraith_pos
	wraith_cd = 1.0
	sfx.play("wraith", 2.0)
	_say("황혼의 파수꾼이 깨어났다 — 달아나라", Color(0.85, 0.5, 1.0), 3.0)
	events.append("파수꾼")

func _wraith_off() -> void:
	if wraith != null:
		wraith.free_all()
		wraith = null

func _update_wraith(dt: float, rdt: float) -> void:
	if wraith == null:
		return
	var to := p_pos - wraith_pos
	to.y = 0
	var dist := to.length()
	if dist > 0.05:
		wraith_pos += to.normalized() * float(R["wraith_speed"]) * dt
		wraith.face(to.normalized())
	wraith.root.position = wraith_pos + Vector3(0, 0.25 + 0.12 * sin(now_s * 2.2), 0)
	wraith.loop("Walking_A", 0.8)
	wraith.tick(dt, rdt)
	wraith_cd = maxf(0.0, wraith_cd - dt)
	if dist < 1.35 and wraith_cd <= 0.0 and p_state != "dead" and not _iframe():
		wraith_cd = float(R["wraith_gap"])
		_hurt_player(float(R["wraith_dmg"]), wraith_pos, "파수꾼에게 닿았다")
		sfx.play("wraith", 0.0, 1.3)
		shake = maxf(shake, 0.3)

func _on_phase(f: Foe) -> void:
	_say("문지기의 눈이 타오른다!", Color(1.0, 0.45, 0.3), 1.8)
	f.pat = {"stag": 1.2}
	_set_e(f, "stagger")
	_hide_tele(f)
	f.b.play("Taunt", 0.1, 1.0)
	f.b.tint = Color(1.0, 0.3, 0.15, 0.3)
	sfx.play("shout", 0.0, 0.7)
	shake = maxf(shake, 0.35)

func _on_foe_dead(f: Foe) -> void:
	var id := String(f.kind.get("id", "goblin"))
	_sparks(f.pos + Vector3(0, 1.0, 0), Color(0.5, 0.9, 1.0) if zone_id == "tower" else Color(1.0, 0.85, 0.5), 22, 4.0)
	sfx.play("kill", -4.0)
	_gain_fp(10.0)      # 쓰러뜨리면 집중력 +10
	if id == "keeper":
		boss_done = true
		boss_run = true
		var nr := _new_relic()
		if nr != "":
			_drop_item("r_" + nr, f.pos + Vector3(0.0, 0, 1.4))
		_drop_item("core", f.pos + Vector3(1.0, 0, 0.6))
		_drop_item(_roll_loot(2), f.pos + Vector3(-1.0, 0, 0.4))
		var c := _cell_pos(boss_room.get_center())
		_add_anchor(c)
		_say("문지기를 쓰러뜨렸다 — 귀환 등불이 켜졌다", Color(1.0, 0.86, 0.5), 3.5)
		_music("dusk")
		_save()
		return
	if zone_id == "isle":
		if randf() < 0.6:
			_drop_item("coin", f.pos)
		return
	var ch: float = R["drop_warrior"] if id == "warrior" else R["drop_minion"]
	if randf() < ch:
		_drop_item(_roll_loot(floor_n - 1), f.pos)

# ───────── 시작 ─────────
func _ready() -> void:
	if OS.get_cmdline_user_args().has("--labtest"):
		save_path = "user://tide_save_test.json"
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	super._ready()

func _build_world() -> void:
	super._build_world()
	zone_id = "isle"
	lamp = OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.76, 0.45)
	lamp.light_energy = 2.4
	lamp.omni_range = 10.0
	lamp.omni_attenuation = 1.3
	lamp.visible = false
	add_child(lamp)
	mus = AudioStreamPlayer.new()
	mus.volume_db = -15.0
	add_child(mus)

func _music(n: String) -> void:
	if mus_now == n:
		return
	mus_now = n
	var st = load("res://assets/audio/music/%s.ogg" % n)
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
		mus.stream = st
		mus.play()

func _reset() -> void:
	super._reset()
	_load()
	_apply_ups()
	p_hp = max_hp
	flasks = max_flasks
	_setup_isle(true)
	p_pos = Vector3(_path_x(12.6), 0, 12.6)
	cam_target = p_pos
	pb.face(Vector3(0, 0, -1), true)
	if title_on:
		_music("title")

func _respawn_pos() -> Vector3:
	return SHRINE + Vector3(-1.7, 0, -0.5)

func _apply_ups() -> void:
	max_flasks = 4 + int(ups["flask"])
	lamp_max = float(R["lamp"]) + 30.0 * float(ups["lamp"])
	max_hp = 100.0 + 15.0 * float(ups["hp"])
	dmg_mul = 1.0 + 0.1 * float(ups["edge"])
	back_mul = 2.0 if equipped.has("whet") else 1.5
	fp_parry = 25.0 if equipped.has("ring") else 12.0
	if equipped.has("wick"):
		lamp_max += 45.0
	hurt_mul = 1.15 if equipped.has("greed") else 1.0
	dead_msg = "쓰러졌다…"
	_weigh()

## 가방이 찰수록 구르기가 무거워진다 (절반 이상 +5, 8할 이상 +10 · 걷기 −6%)
func _weigh() -> void:
	var ratio := float(_bag_cells()) / float(int(R["bag_w"]) * _bag_h())
	dodge_extra = 10.0 if ratio >= 0.8 else (5.0 if ratio >= 0.5 else 0.0)
	move_mul = 0.94 if ratio >= 0.8 else 1.0
	if equipped.has("wind"):
		dodge_extra -= 5.0
		move_mul *= 1.08

## 아직 없는 유물 하나 (가방 속에 든 것도 뺌)
func _new_relic() -> String:
	var cand: Array = []
	for k in RELICS.keys():
		var held := false
		for it in bag:
			if String(it["id"]) == "r_" + String(k):
				held = true
		if not relics.has(k) and not held:
			cand.append(k)
	return String(cand[randi() % cand.size()]) if not cand.is_empty() else ""

func _toggle_relic(k: String) -> void:
	if equipped.has(k):
		equipped.erase(k)
		sfx.play("ui_close", -4.0)
	elif equipped.size() >= RELIC_SLOTS:
		_say("유물은 %d개까지 — 먼저 하나를 빼기" % RELIC_SLOTS, Color(1.0, 0.6, 0.4), 1.2)
		sfx.play("ui_deny", -4.0)
		return
	else:
		equipped.append(k)
		sfx.play("equip", -4.0)
	_apply_ups()
	_save()
	_menu_refresh()

func _bag_h() -> int:
	return int(R["bag_h"]) + int(ups["bag"])

# ───────── 곳 옮기기 ─────────
func _clear_zone() -> void:
	lock = null
	for f: Foe in foes.duplicate():
		_remove_foe(f)
	for s in shots:
		if is_instance_valid(s["n"]):
			(s["n"] as Node).queue_free()
	shots.clear()
	zone.queue_free()
	zone = Node3D.new()
	add_child(zone)
	obstacles.clear()
	grass_mats.clear()
	inter.clear()
	orbs.clear()
	breaks.clear()
	_wraith_off()

## 섬에 살필 것·적을 놓는다. fresh 가 아니면 섬을 새로 짓는다 (탑에서 돌아올 때).
func _setup_isle(fresh := false) -> void:
	if not fresh:
		_clear_zone()
		_build_isle()
	else:
		lock = null
		inter.clear()
	zone_id = "isle"
	floor_n = 0
	moss_k = 1.0
	cam_size = 8.0
	arena_r = 12.0
	dusk = false
	foe_dmg_mul = 1.0
	_wraith_off()
	lamp.visible = false
	inter.append({"k": "shrine", "p": SHRINE, "r": 2.6, "label": "등불에서 쉬기 · 강화"})
	inter.append({"k": "gate", "p": GATE + Vector3(0, 0, 1.4), "r": 2.6, "label": "시간의 탑으로 내려가기"})
	if fresh and foes.size() == 1:
		# 처음 켤 때 이미 서 있는 한 마리는 그대로 쓴다
		(foes[0] as Foe).pos = FOE_HOME
		(foes[0] as Foe).home = FOE_HOME
		(foes[0] as Foe).awake = false
	else:
		_add_foe(FOE_HOME)
	_add_foe(Vector3(3.6, 0, -8.6))
	_music("home")

func _env_tower() -> void:
	env.background_color = Color(0.012, 0.028, 0.055)
	env.ambient_light_color = Color(0.36, 0.42, 0.68)
	env.ambient_light_energy = 0.46
	env.tonemap_white = 1.0
	env.glow_intensity = 0.85
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 0.95
	env.adjustment_saturation = 0.94
	env.adjustment_contrast = 1.06
	sun.light_color = Color(0.55, 0.66, 1.0)
	sun.light_energy = 0.42
	sun.shadow_opacity = 0.85

func _start_run() -> void:
	run_seed = randi() % 100000 + 1
	lamp_t = lamp_max
	dusk = false
	boss_run = false
	sfx.play("enter", -2.0)
	_goto_floor(1)

func _goto_floor(n: int, seed_override := -1) -> void:
	_clear_zone()
	zone_id = "tower"
	floor_n = n
	best_floor = maxi(best_floor, n)
	arena_r = 999.0
	moss_k = 0.12
	foe_dmg_mul = 1.0 + float(R["depth_dmg"]) * float(depth)
	boss_met = false
	cam_size = 8.5
	seen = PackedByteArray()
	seen.resize(GW * GW)
	seen.fill(0)
	seen_cell = Vector2i(-99, -99)
	flow_cell = Vector2i(-99, -99)
	_env_tower()
	_gen_floor(n, (run_seed * 7 + n * 131) if seed_override < 0 else seed_override)
	_build_floor()
	_populate_floor()
	p_pos = _cell_pos(rooms[0].get_center())
	p_vel = Vector3.ZERO
	cam_target = p_pos
	lamp.visible = true
	_set_p("free")
	_say(("시간의 탑 1구역 · %d층" % n) + ("  (황혼 깊이 %d)" % depth if depth > 0 else ""), Color(0.75, 0.9, 1.0), 2.0)
	_music("dungeon_b" if n == 2 else "dungeon_a")
	if dusk:
		_wraith_on()

# ───────── 탑 층 만들기 ─────────
func _walk(cx: int, cz: int) -> bool:
	return cx >= 0 and cz >= 0 and cx < GW and cz < GW and cells[cz * GW + cx] == 1

func _cell_of(p: Vector3) -> Vector2i:
	return Vector2i(int(floor(p.x + GW * 0.5)), int(floor(p.z + GW * 0.5)))

func _cell_pos(c: Vector2i) -> Vector3:
	return Vector3(float(c.x) - GW * 0.5 + 0.5, 0, float(c.y) - GW * 0.5 + 0.5)

func _carve(r: Rect2i) -> void:
	for z in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if x >= 1 and z >= 1 and x < GW - 1 and z < GW - 1:
				cells[z * GW + x] = 1

func _gen_floor(n: int, sd: int) -> void:
	frng.seed = sd
	cells = PackedByteArray()
	cells.resize(GW * GW)
	cells.fill(0)
	rooms = []
	boss_room = Rect2i()
	if n >= 3:
		rooms = [Rect2i(19, 36, 10, 8), Rect2i(13, 9, 22, 20)]
		boss_room = rooms[1]
	else:
		var want := 5 if n == 1 else 6
		var placed: Array = []
		var tries := 0
		while placed.size() < want and tries < 600:
			tries += 1
			var w := frng.randi_range(8, 12)
			var h := frng.randi_range(8, 11)
			var r := Rect2i(frng.randi_range(3, GW - 3 - w), frng.randi_range(3, GW - 3 - h), w, h)
			var ok := true
			for o: Rect2i in placed:
				if r.grow(3).intersects(o):
					ok = false
					break
			if ok:
				placed.append(r)
		# 남쪽 방에서 시작해 가장 가까운 방으로 차례차례 이어 간다
		var cur := 0
		for i in placed.size():
			if (placed[i] as Rect2i).get_center().y > (placed[cur] as Rect2i).get_center().y:
				cur = i
		var left := placed.duplicate()
		rooms.append(left[cur])
		left.remove_at(cur)
		while not left.is_empty():
			var last: Rect2i = rooms[rooms.size() - 1]
			var bi := 0
			var bd := 99999.0
			for i in left.size():
				var d := Vector2((left[i] as Rect2i).get_center() - last.get_center()).length()
				if d < bd:
					bd = d
					bi = i
			rooms.append(left[bi])
			left.remove_at(bi)
	for r: Rect2i in rooms:
		_carve(r)
	for i in rooms.size() - 1:
		var a: Vector2i = (rooms[i] as Rect2i).get_center()
		var b: Vector2i = (rooms[i + 1] as Rect2i).get_center()
		if frng.randf() < 0.5:
			_carve(Rect2i(mini(a.x, b.x) - 1, a.y - 1, absi(a.x - b.x) + 3, 3))
			_carve(Rect2i(b.x - 1, mini(a.y, b.y) - 1, 3, absi(a.y - b.y) + 3))
		else:
			_carve(Rect2i(a.x - 1, mini(a.y, b.y) - 1, 3, absi(a.y - b.y) + 3))
			_carve(Rect2i(mini(a.x, b.x) - 1, b.y - 1, absi(a.x - b.x) + 3, 3))

func _build_floor() -> void:
	# 층마다 색이 다르다: 1층 푸른 돌 · 2층 물에 잠긴 청록 · 3층 보랏빛
	var fmat := _smat("tower_floor")
	var wmat := _smat("tower_wall")
	if floor_n == 2:
		fmat = _smat("tower_floor", {"col_a": Color(0.3, 0.5, 0.5), "col_b": Color(0.22, 0.4, 0.42), "moss": Color(0.22, 0.58, 0.4), "rune": Color(0.4, 1.0, 0.7)})
		wmat = _smat("tower_wall", {"brick_a": Color(0.28, 0.45, 0.47), "brick_b": Color(0.2, 0.34, 0.39), "top": Color(0.12, 0.22, 0.26)})
	elif floor_n >= 3:
		fmat = _smat("tower_floor", {"col_a": Color(0.47, 0.39, 0.57), "col_b": Color(0.36, 0.29, 0.47), "moss": Color(0.4, 0.3, 0.5), "rune": Color(1.0, 0.5, 0.4)})
		wmat = _smat("tower_wall", {"brick_a": Color(0.43, 0.35, 0.53), "brick_b": Color(0.32, 0.25, 0.43), "top": Color(0.2, 0.15, 0.28)})
	var tall := BoxMesh.new()
	tall.size = Vector3(1, 2.4, 1)
	var low := BoxMesh.new()
	low.size = Vector3(1, 0.45, 1)
	var cs := 8
	for gz in range(0, GW, cs):
		for gx in range(0, GW, cs):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			st.set_normal(Vector3.UP)
			var any := false
			var tl: Array = []
			var ll: Array = []
			for cz in range(gz, gz + cs):
				for cx in range(gx, gx + cs):
					var p := _cell_pos(Vector2i(cx, cz))
					if _walk(cx, cz):
						any = true
						var a := p + Vector3(-0.5, 0, -0.5)
						var b := p + Vector3(0.5, 0, -0.5)
						var c := p + Vector3(0.5, 0, 0.5)
						var d := p + Vector3(-0.5, 0, 0.5)
						st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
						st.add_vertex(a); st.add_vertex(c); st.add_vertex(d)
						continue
					var near := false
					for dz in [-1, 0, 1]:
						for dx in [-1, 0, 1]:
							if _walk(cx + dx, cz + dz):
								near = true
					if not near:
						continue
					# 카메라가 남동쪽에서 보므로: 바닥의 북·서쪽 벽만 높게, 남·동쪽은 낮은 턱 (안을 가리지 않게)
					var behind := _walk(cx + 1, cz) or _walk(cx, cz + 1) or _walk(cx + 1, cz + 1)
					var front := _walk(cx - 1, cz) or _walk(cx, cz - 1) or _walk(cx - 1, cz - 1)
					if behind and not front:
						tl.append(Transform3D(Basis(), p + Vector3(0, 1.2, 0)))
					else:
						ll.append(Transform3D(Basis(), p + Vector3(0, 0.225, 0)))
			if any:
				var g := MeshInstance3D.new()
				g.mesh = st.commit()
				g.material_override = fmat
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				zone.add_child(g)
			for pair in [[tall, tl], [low, ll]]:
				var list: Array = pair[1]
				if list.is_empty():
					continue
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = pair[0]
				mm.instance_count = list.size()
				for i in list.size():
					mm.set_instance_transform(i, list[i])
				var mi := MultiMeshInstance3D.new()
				mi.multimesh = mm
				mi.material_override = wmat
				zone.add_child(mi)

func _prop(file: String, at: Vector3, scl := 1.0, yaw := 0.0) -> Node3D:
	var ps := load(DUN + file + ".glb") as PackedScene
	if ps == null:
		return null
	var n := ps.instantiate() as Node3D
	n.position = at
	n.scale = Vector3.ONE * scl
	n.rotation.y = yaw
	zone.add_child(n)
	return n

func _room_spot(r: Rect2i, inset := 2) -> Vector3:
	var c := Vector2i(frng.randi_range(r.position.x + inset, r.end.x - 1 - inset), frng.randi_range(r.position.y + inset, r.end.y - 1 - inset))
	return _cell_pos(c)

func _brazier(at: Vector3) -> void:
	_stone_stack(at, 1, 0.8)
	_mesh(zone, unit_sphere, _glow_mat(Color(1.0, 0.62, 0.25), 2.6), at + Vector3(0, 1.0, 0), Vector3.ONE * 0.2, Vector3.ZERO, false)
	var ol := OmniLight3D.new()
	ol.light_color = Color(1.0, 0.66, 0.35)
	ol.light_energy = 1.5
	ol.omni_range = 7.0
	ol.position = at + Vector3(0, 1.5, 0)
	zone.add_child(ol)

func _add_anchor(at: Vector3) -> void:
	var post := BoxMesh.new()
	post.size = Vector3(0.18, 2.0, 0.18)
	_stone_stack(at, 1, 0.9, false)
	_mesh(zone, post, _wood(), at + Vector3(0, 1.6, 0))
	_mesh(zone, unit_sphere, _glow_mat(Color(1.0, 0.8, 0.4), 3.0), at + Vector3(0, 2.75, 0), Vector3.ONE * 0.24, Vector3.ZERO, false)
	_light_pool(at, 7.0, Color(1.0, 0.8, 0.4, 0.5))
	var ol := OmniLight3D.new()
	ol.light_color = Color(1.0, 0.8, 0.45)
	ol.light_energy = 1.8
	ol.omni_range = 7.0
	ol.position = at + Vector3(0, 2.4, 0)
	zone.add_child(ol)
	obstacles.append({"p": at, "r": 0.6})
	inter.append({"k": "anchor", "p": at, "r": 2.6, "label": "귀환 등불 — 건진 것을 들고 섬으로"})

func _add_chest(at: Vector3, gold: bool) -> void:
	var node := _prop("chest_gold" if gold else "chest", at, 0.62, frng.randf_range(-0.5, 0.5) + PI * 0.25)
	var glow := _light_pool(at, 3.2, Color(1.0, 0.85, 0.4, 0.55) if gold else Color(0.9, 0.85, 0.6, 0.3))
	var items: Array = []
	for i in (3 if gold else 2):
		items.append(_roll_loot(mini(2, floor_n if gold else floor_n - 1)))
	if gold and frng.randf() < float(R["relic_chest"]):
		var nr := _new_relic()
		if nr != "":
			items[0] = "r_" + nr
	obstacles.append({"p": at, "r": 0.6})
	inter.append({"k": "chest", "p": at, "r": 2.1, "label": "황금 상자 열기" if gold else "상자 열기", "items": items, "node": node, "glow": glow})

func _populate_floor() -> void:
	var n := floor_n
	var start := _cell_pos(rooms[0].get_center())
	if lost_bag.get("floor", 0) == n and not (lost_bag.get("items", []) as Array).is_empty():
		var bp := start + Vector3(2.2, 0, -1.2)
		var sack := _mesh(zone, unit_sphere, _wood(), bp + Vector3(0, 0.3, 0), Vector3(0.42, 0.34, 0.42))
		var g2 := _light_pool(bp, 3.0, Color(0.6, 0.9, 1.0, 0.5))
		inter.append({"k": "lostbag", "p": bp, "r": 2.0, "label": "두고 온 가방 되찾기", "node": sack, "glow": g2})
	if n >= 3:
		_add_pool(start + Vector3(-2.5, 0, 1.0))
		_brazier(start + Vector3(3.5, 0, 2.5))
		var br := boss_room
		for cxy in [Vector2i(br.position.x + 4, br.position.y + 4), Vector2i(br.end.x - 5, br.position.y + 4), Vector2i(br.position.x + 4, br.end.y - 5), Vector2i(br.end.x - 5, br.end.y - 5)]:
			_stone_stack(_cell_pos(cxy), 2, 1.0)
		_brazier(_cell_pos(Vector2i(br.position.x + 1, br.position.y + 1)))
		_brazier(_cell_pos(Vector2i(br.end.x - 2, br.position.y + 1)))
		_brazier(_cell_pos(Vector2i(br.position.x + 1, br.end.y - 2)))
		_add_barrels(start + Vector3(3.0, 0, -2.0))
		_add_foe(_cell_pos(br.get_center()) + Vector3(0, 0, -2.0), "keeper")
		return
	var mid := rooms.size() / 2
	for i in rooms.size():
		var r: Rect2i = rooms[i]
		var c := _cell_pos(r.get_center())
		_brazier(_cell_pos(Vector2i(r.position.x + 1, r.position.y + 1)))
		if frng.randf() < 0.6:
			var pp := _cell_pos(Vector2i(r.end.x - 2, r.position.y + 1))
			_prop("crates_stacked", pp, 0.6, frng.randf() * TAU)
			obstacles.append({"p": pp, "r": 0.5})
		_add_barrels(_cell_pos(Vector2i(r.end.x - 3, r.end.y - 3)))
		if r.size.x >= 10 and frng.randf() < 0.6:
			_add_barrels(_cell_pos(Vector2i(r.position.x + 4, r.position.y + 2)))
		if i == 0:
			continue
		if i == mid:
			_add_anchor(c)
		elif i == rooms.size() - 1:
			# 마지막 방: 내려가는 계단 + 황금 상자
			_light_pool(c, 6.0, Color(0.35, 0.85, 1.0, 0.55))
			var hole := PlaneMesh.new()
			hole.size = Vector2(2.2, 2.2)
			_mesh(zone, hole, _glow_mat(Color(0.01, 0.03, 0.06), 1.0), c + Vector3(0, 0.02, 0), Vector3.ONE, Vector3.ZERO, false)
			for k in 4:
				var a := TAU * float(k) / 4.0 + PI * 0.25
				_stone_stack(c + Vector3(cos(a), 0, sin(a)) * 1.9, 1, 0.6)
			inter.append({"k": "stairs", "p": c, "r": 2.4, "label": "아래층으로 내려가기 (돌아올 수 없음)"})
			_add_chest(c + Vector3(-3.0, 0, 2.4) if r.size.x >= 9 else c + Vector3(-2.4, 0, 2.0), true)
		if i == 1:
			_add_pool(c + Vector3(2.5, 0, -1.5))
		if i != rooms.size() - 1:
			_add_chest(_cell_pos(Vector2i(r.position.x + 2, r.end.y - 3)), false)
		# 적: 안쪽 방일수록, 아래층일수록 많다
		var budget := mini(3, 1 + i / 2 + (n - 1))
		var cnt := 0
		while budget > 0 and cnt < 1 + n:
			var kind := "warrior" if (budget >= 2 and frng.randf() < 0.55) else "minion"
			# 주술사(멀리서 구슬): 1층은 안쪽 방에만 가끔, 2층부터 자주
			if budget >= 2 and frng.randf() < (0.35 if n >= 2 else (0.3 if i >= 3 else 0.0)):
				kind = "caster"
			budget -= 1 if kind == "minion" else 2
			cnt += 1
			var sp := _room_spot(r)
			var guard := 0
			while (sp.distance_to(c) < 2.0 or _push_out(sp, 0.5).distance_to(sp) > 0.01) and guard < 12:
				sp = _room_spot(r)
				guard += 1
			var f := _add_foe(sp, kind)
			f.b.face(Vector3(frng.randf_range(-1, 1), 0, frng.randf_range(-1, 1)), true)

func _add_pool(at: Vector3) -> void:
	var g := _light_pool(at, 5.5, Color(0.5, 0.95, 1.0, 0.75))
	var orb := _mesh(zone, unit_sphere, _glow_mat(Color(0.55, 0.95, 1.0), 3.0), at + Vector3(0, 1.1, 0), Vector3.ONE * 0.22, Vector3.ZERO, false)
	var ol := OmniLight3D.new()
	ol.light_color = Color(0.5, 0.9, 1.0)
	ol.light_energy = 1.4
	ol.omni_range = 5.5
	ol.position = at + Vector3(0, 1.3, 0)
	zone.add_child(ol)
	inter.append({"k": "pool", "p": at, "r": 2.2, "label": "빛 웅덩이 — 랜턴 +%d초" % int(R["pool"]), "node": orb, "glow": g, "light": ol})

# ───────── 충돌·시야 (1m 칸) ─────────
func _push_out(pos: Vector3, rad: float) -> Vector3:
	pos = super._push_out(pos, rad)
	if zone_id != "tower":
		return pos
	for pass_i in 2:
		var c := _cell_of(pos)
		for dz in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				var cx: int = c.x + dx
				var cz: int = c.y + dz
				if _walk(cx, cz):
					continue
				var mn := Vector2(float(cx) - GW * 0.5, float(cz) - GW * 0.5)
				var q := Vector2(clampf(pos.x, mn.x, mn.x + 1.0), clampf(pos.z, mn.y, mn.y + 1.0))
				var d := Vector2(pos.x, pos.z) - q
				var l := d.length()
				if l < rad:
					if l < 0.0001:
						# 벽 칸 속에 들어와 버림: 가장 가까운 바닥 칸 한가운데로 옮김
						var bd := 9999.0
						var bc := Vector2i(-1, -1)
						for ez in range(-6, 7):
							for ex in range(-6, 7):
								if _walk(cx + ex, cz + ez):
									var dd := float(ex * ex + ez * ez)
									if dd < bd:
										bd = dd
										bc = Vector2i(cx + ex, cz + ez)
						if bc.x >= 0:
							pos = _cell_pos(bc)
							return pos
					else:
						d = d / l * (rad - l)
						pos.x += d.x
						pos.z += d.y
	return pos

func _los(a: Vector3, b: Vector3) -> bool:
	var d := b - a
	d.y = 0
	var n := int(ceil(d.length() / 0.5))
	for i in range(1, n):
		var p := a + d * (float(i) / float(n))
		var c := _cell_of(p)
		if not _walk(c.x, c.y):
			return false
	return true

# ───────── 가방 (칸 크기) ─────────
func _bag_free(x: int, y: int, w: int, h: int) -> bool:
	if x < 0 or y < 0 or x + w > int(R["bag_w"]) or y + h > _bag_h():
		return false
	for it in bag:
		if x < int(it["x"]) + int(it["w"]) and x + w > int(it["x"]) and y < int(it["y"]) + int(it["h"]) and y + h > int(it["y"]):
			return false
	return true

## 빈자리를 찾아 넣는다 (안 맞으면 돌려서도 넣어 봄). 자리가 없으면 false.
func _bag_add(id: String) -> bool:
	var d: Dictionary = ITEMS[id]
	for dims in [Vector2i(int(d["w"]), int(d["h"])), Vector2i(int(d["h"]), int(d["w"]))]:
		for y in _bag_h():
			for x in int(R["bag_w"]):
				if _bag_free(x, y, dims.x, dims.y):
					bag.append({"id": id, "x": x, "y": y, "w": dims.x, "h": dims.y})
					_bag_refresh()
					return true
	return false

func _bag_value() -> int:
	var v := 0
	for it in bag:
		v += int(ITEMS[String(it["id"])]["v"])
	return v

func _roll_loot(tier: int) -> String:
	var tb: Array = LOOT[clampi(tier, 0, LOOT.size() - 1)]
	var tot := 0
	for e in tb:
		tot += int(e[1])
	var r := frng.randi() % tot
	for e in tb:
		r -= int(e[1])
		if r < 0:
			return String(e[0])
	return "coin"

func _drop_item(id: String, at: Vector3) -> void:
	at = _push_out(at + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4)), 0.3)
	var tex := load(ICON + String(ITEMS[id]["i"]) + ".png") as Texture2D
	var sp := Sprite3D.new()
	sp.texture = tex
	sp.pixel_size = 0.75 / float(maxi(1, tex.get_width())) if tex else 0.01
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.shaded = false
	sp.position = at + Vector3(0, 0.6, 0)
	zone.add_child(sp)
	var g := _light_pool(at, 2.2, Color(1.0, 0.9, 0.5, 0.45))
	inter.append({"k": "item", "p": at, "r": 1.7, "label": "%s 줍기" % String(ITEMS[id]["n"]), "id": id, "node": sp, "glow": g})

func _free_inter(it: Dictionary) -> void:
	for k in ["node", "glow", "light"]:
		if it.has(k) and is_instance_valid(it[k]):
			(it[k] as Node).queue_free()
	inter.erase(it)

# ───────── 살피기 (X) ─────────
func _near_inter() -> Dictionary:
	var best := {}
	var bd := 99.0
	for it in inter:
		var d := p_pos.distance_to(it["p"])
		if d <= float(it["r"]) and d < bd:
			bd = d
			best = it
	return best

func _interact() -> void:
	if p_state != "free":
		return
	var it := _near_inter()
	if it.is_empty():
		return
	match String(it["k"]):
		"shrine":
			_rest_game()
			_menu(true)
		"gate":
			_start_run()
		"stairs":
			sfx.play("stairs", -2.0)
			_goto_floor(floor_n + 1)
		"anchor":
			_extract()
		"pool":
			lamp_t = minf(lamp_max, lamp_t + float(R["pool"]))
			dusk = false
			_say("랜턴 +%d초" % int(R["pool"]), Color(0.6, 0.95, 1.0), 1.2)
			sfx.play("lantern_up", 0.0)
			_wraith_off()
			_sparks(it["p"] + Vector3(0, 1.0, 0), Color(0.6, 0.95, 1.0), 26, 3.0)
			_free_inter(it)
		"item":
			if zone_id == "isle":
				shards += int(ITEMS[String(it["id"])]["v"])
				_say("시간 조각 +%d" % int(ITEMS[String(it["id"])]["v"]), Color(1.0, 0.86, 0.5), 0.9)
				sfx.play("coin", -2.0)
				_free_inter(it)
				_save()
			elif _bag_add(String(it["id"])):
				sfx.play("pickup", -2.0)
				_say(String(ITEMS[String(it["id"])]["n"]), Color(1.0, 0.92, 0.7), 0.7)
				_free_inter(it)
			else:
				_say("가방에 자리가 없다 — B 로 열어 버릴 것을 고르기", Color(1.0, 0.6, 0.4), 1.4)
		"chest", "lostbag":
			var items: Array = it["items"] if it.has("items") else (lost_bag.get("items", []) as Array)
			var left: Array = []
			var got := 0
			for id in items:
				if _bag_add(String(id)):
					got += 1
				else:
					left.append(id)
			if got > 0:
				sfx.play("chest" if String(it["k"]) == "chest" else "pickup", 0.0)
				_sparks(it["p"] + Vector3(0, 0.8, 0), Color(1.0, 0.85, 0.4), 20, 3.0)
				if it.has("node") and is_instance_valid(it["node"]) and String(it["k"]) == "chest":
					var cn: Node3D = it["node"]
					var bs := cn.scale
					var tw := create_tween()
					tw.tween_property(cn, "scale", bs * Vector3(1.2, 0.75, 1.2), 0.07)
					tw.tween_property(cn, "scale", bs, 0.16)
			if String(it["k"]) == "lostbag":
				lost_bag = {} if left.is_empty() else {"floor": floor_n, "items": left}
				_save()
			if left.is_empty():
				_say("물건 %d개를 가방에 넣었다" % got, Color(1.0, 0.92, 0.7), 1.0)
				if String(it["k"]) == "chest":
					if it.has("glow") and is_instance_valid(it["glow"]):
						(it["glow"] as Node).queue_free()
					inter.erase(it)
				else:
					_free_inter(it)
			else:
				it["items"] = left
				it["label"] = "남은 물건 %d개 꺼내기" % left.size()
				_say("가방이 꽉 찼다 — %d개가 남았다 (B 로 버릴 것 고르기)" % left.size(), Color(1.0, 0.6, 0.4), 1.6)

func _rest_game() -> void:
	p_hp = max_hp
	p_stam = T["stam"]
	p_fp = T["fp"]
	flasks = max_flasks
	arrows = int(T["arrows"])
	lock = null
	for f: Foe in foes.duplicate():
		_remove_foe(f)
	_add_foe(FOE_HOME)
	_add_foe(Vector3(3.6, 0, -8.6))
	pb.play("Interact", 0.1, 1.0)
	pb.flash = 0.4
	sfx.play("awaken", -6.0)
	_sparks(SHRINE + Vector3(0.4, 1.4, -0.2), Color(1.0, 0.75, 0.35), 26, 2.2)
	events.append("쉼")

## 귀환 등불: 가방 속 물건이 시간 조각이 되고(유물은 내 것이 되고) 섬으로 돌아온다
func _extract() -> void:
	var mul := (1.0 + float(R["depth_val"]) * float(depth)) * (1.25 if equipped.has("greed") else 1.0)
	var v := int(round(float(_bag_value()) * mul))
	var n := bag.size()
	var got: Array = []
	for it in bag:
		var d: Dictionary = ITEMS[String(it["id"])]
		if d.has("relic") and not relics.has(d["relic"]):
			relics.append(d["relic"])
			got.append(String(RELICS[d["relic"]]["n"]))
	shards += v
	runs += 1
	var deeper := boss_run and depth < int(R["depth_max"])
	if deeper:
		depth += 1
	boss_run = false
	bag.clear()
	_bag_refresh()
	_setup_isle()
	p_pos = GATE + Vector3(0, 0, 2.6)
	cam_target = p_pos
	p_hp = max_hp
	flasks = max_flasks
	p_fp = T["fp"]
	_apply_ups()
	_save()
	sfx.play("extract", 0.0)
	var msg := "건져 왔다 — 물건 %d개 · 시간 조각 +%d" % [n, v]
	if not got.is_empty():
		msg += "\n유물 「%s」 — 등불에서 장착" % " · ".join(got)
	if deeper:
		msg += "\n탑이 더 깊어졌다 (황혼 깊이 %d: 적이 세지고 값이 오른다)" % depth
	_say(msg, Color(1.0, 0.86, 0.5), 4.5)
	events.append("귀환 %d" % v)

## 쓰러진 뒤: 탑이었다면 가방을 그 층에 두고 섬 등불 옆에서 깨어난다 (다음에 한 번 되찾을 수 있음)
func _after_respawn() -> void:
	if zone_id == "tower":
		runs += 1
		boss_run = false
		if not bag.is_empty():
			var ids: Array = []
			for it in bag:
				ids.append(String(it["id"]))
			lost_bag = {"floor": floor_n, "items": ids}
			_say("가방을 %d층에 두고 왔다 — 한 번은 되찾을 수 있다" % floor_n, Color(0.7, 0.9, 1.0), 3.5)
		elif not lost_bag.is_empty():
			lost_bag = {}
		bag.clear()
		_bag_refresh()
		_setup_isle()
	else:
		_rest_game()
	p_pos = _respawn_pos()
	cam_target = p_pos
	_save()

# ───────── 강화·저장 ─────────
func _up_cost(id: String) -> int:
	var c: Array = UPS[id]["cost"]
	var lv := int(ups[id])
	return int(c[lv]) if lv < c.size() else -1

func _buy(id: String) -> bool:
	var c := _up_cost(id)
	if c < 0:
		_say("더 강화할 수 없다", Color(0.8, 0.8, 0.8), 0.8)
		return false
	if shards < c:
		_say("시간 조각이 모자라다 (%d / %d)" % [shards, c], Color(1.0, 0.6, 0.4), 1.0)
		sfx.play("ui_deny", -4.0)
		return false
	shards -= c
	ups[id] = int(ups[id]) + 1
	_apply_ups()
	p_hp = max_hp
	flasks = max_flasks
	sfx.play("levelup", -4.0)
	_say(String(UPS[id]["n"]), Color(1.0, 0.86, 0.5), 1.2)
	_save()
	_menu_refresh()
	_bag_refresh()
	return true

func _save() -> void:
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"shards": shards, "ups": ups, "lost": lost_bag, "boss": boss_done, "best": best_floor,
			"relics": relics, "equipped": equipped, "depth": depth, "runs": runs}))

func _load() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if typeof(d) != TYPE_DICTIONARY:
		return
	shards = int(d.get("shards", 0))
	var u = d.get("ups", {})
	if typeof(u) == TYPE_DICTIONARY:
		for k in ups.keys():
			ups[k] = int(u.get(k, 0))
	var lb = d.get("lost", {})
	lost_bag = {}
	if typeof(lb) == TYPE_DICTIONARY and lb.has("items"):
		lost_bag = {"floor": int(lb.get("floor", 0)), "items": lb["items"]}
	boss_done = bool(d.get("boss", false))
	best_floor = int(d.get("best", 0))
	relics = []
	equipped = []
	for k in (d.get("relics", []) as Array):
		if RELICS.has(k) and not relics.has(k):
			relics.append(String(k))
	for k in (d.get("equipped", []) as Array):
		if relics.has(k) and equipped.size() < RELIC_SLOTS:
			equipped.append(String(k))
	depth = clampi(int(d.get("depth", 0)), 0, int(R["depth_max"]))
	runs = int(d.get("runs", 0))

# ───────── 화면 ─────────
func _panel(size: Vector2) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.09, 0.14, 0.9)
	sb.border_color = Color(0.85, 0.7, 0.4, 0.7)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	p.add_theme_stylebox_override("panel", sb)
	p.size = size
	p.visible = false
	(ui["root"] as Control).add_child(p)
	return p

func _build_hud() -> void:
	super._build_hud()
	var root: Control = ui["root"]
	(ui["btns"] as Control).visible = false
	(ui["leg"] as Control).visible = false
	# 가장자리 어둠 (탑 안, 랜턴이 줄수록 짙어짐)
	var vr := ColorRect.new()
	vr.set_anchors_preset(Control.PRESET_FULL_RECT)
	vr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh2 := Shader.new()
	sh2.code = "shader_type canvas_item;\nuniform float amt = 0.0;\nuniform vec3 col = vec3(0.06, 0.02, 0.14);\nvoid fragment() {\n\tfloat d = distance(UV, vec2(0.5)) * 1.42;\n\tfloat v = smoothstep(0.85 - amt * 0.55, 1.05 - amt * 0.2, d);\n\tCOLOR = vec4(col, v * (0.35 + amt * 0.6) * step(0.001, amt));\n}"
	vig = ShaderMaterial.new()
	vig.shader = sh2
	vr.material = vig
	root.add_child(vr)
	root.move_child(vr, 0)
	gui["shards"] = _label(root, Vector2(340, 17), "", 15, Color(1.0, 0.86, 0.5))
	gui["zone"] = _label(root, Vector2(24, 86), "", 13, Color(0.8, 0.88, 1.0))
	gui["lamp_l"] = _label(root, Vector2(24, 104), "랜턴", 13, Color(1.0, 0.8, 0.5))
	gui["lamp"] = _bar(root, Vector2(64, 107), Vector2(200, 11), Color(1.0, 0.72, 0.3))
	gui["lamp_t"] = _label(root, Vector2(274, 102), "", 15, Color(1.0, 0.85, 0.55))
	var pr := Label.new()
	pr.size = Vector2(700, 40)
	pr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pr.add_theme_font_size_override("font_size", 22)
	pr.add_theme_color_override("font_color", Color(1.0, 0.9, 0.62))
	pr.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	pr.add_theme_constant_override("outline_size", 7)
	root.add_child(pr)
	gui["prompt"] = pr
	var tip := Label.new()
	tip.size = Vector2(900, 30)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip.add_theme_font_size_override("font_size", 16)
	tip.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	tip.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	tip.add_theme_constant_override("outline_size", 6)
	root.add_child(tip)
	gui["tip"] = tip
	mini = MiniMap.new()
	mini.g = self
	mini.size = Vector2(210, 210)
	mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(mini)
	# 가방
	var bp := _panel(Vector2(100, 100))
	gui["bag"] = bp
	# 등불 강화 창
	var mp := _panel(Vector2(440, 330))
	gui["menu"] = mp
	var mt := _label(mp, Vector2(22, 16), "등불 — 강화", 20, Color(1.0, 0.88, 0.55))
	mt.size = Vector2(400, 30)
	gui["menu_sh"] = _label(mp, Vector2(22, 46), "", 14, Color(0.9, 0.88, 0.8))
	gui["menu_btn"] = {}
	var y := 78.0
	for id in UP_ORDER:
		var b := Button.new()
		b.position = Vector2(22, y)
		b.size = Vector2(396, 36)
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 15)
		b.pressed.connect(_buy.bind(id))
		mp.add_child(b)
		gui["menu_btn"][id] = b
		y += 42.0
	var rel := Control.new()
	rel.position = Vector2(22, y + 6)
	mp.add_child(rel)
	gui["menu_rel"] = rel
	var cl := Button.new()
	cl.text = "닫기 (X)"
	cl.size = Vector2(100, 30)
	cl.focus_mode = Control.FOCUS_NONE
	cl.pressed.connect(_menu.bind(false))
	mp.add_child(cl)
	gui["menu_close"] = cl
	# 첫 화면
	var tr := ColorRect.new()
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.color = Color(0.02, 0.05, 0.1, 0.72)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(tr)
	gui["title"] = tr
	var lines := [["황혼의 인양꾼", 64, Color(1.0, 0.88, 0.55), -110.0], ["노을 군도 · 시간의 탑", 22, Color(0.75, 0.9, 1.0), -36.0],
		["바닷속 탑에서 옛 물건을 건져 올린다.  랜턴이 꺼지기 전에 나와야, 건진 것이 내 것이 된다.", 16, Color(0.9, 0.9, 0.88), 20.0],
		["아무 키나 눌러 시작", 20, Color(1.0, 0.95, 0.8), 90.0]]
	for ln in lines:
		var l := Label.new()
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.position.y = float(ln[3])
		l.text = String(ln[0])
		l.add_theme_font_size_override("font_size", int(ln[1]))
		l.add_theme_color_override("font_color", ln[2])
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		l.add_theme_constant_override("outline_size", 8)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.add_child(l)

func _bag_refresh() -> void:
	_weigh()
	if not gui.has("bag"):
		return
	var bp: Panel = gui["bag"]
	for c in bp.get_children():
		c.queue_free()
	var cs := 52.0
	var bw := int(R["bag_w"])
	var bh := _bag_h()
	bp.size = Vector2(bw * cs + 28, bh * cs + 84)
	var t := _label(bp, Vector2(14, 10), "가방  %d / %d칸  ·  값 %d" % [_bag_cells(), bw * bh, _bag_value()], 15, Color(1.0, 0.88, 0.55))
	t.size = Vector2(bw * cs, 22)
	for y in bh:
		for x in bw:
			var cell := ColorRect.new()
			cell.color = Color(1, 1, 1, 0.06)
			cell.position = Vector2(14 + x * cs + 1, 40 + y * cs + 1)
			cell.size = Vector2(cs - 2, cs - 2)
			cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bp.add_child(cell)
	for it in bag:
		var d: Dictionary = ITEMS[String(it["id"])]
		var b := Button.new()
		b.position = Vector2(14 + int(it["x"]) * cs + 2, 40 + int(it["y"]) * cs + 2)
		b.size = Vector2(int(it["w"]) * cs - 4, int(it["h"]) * cs - 4)
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = ("%s · 들고 나오면 내 것 · 누르면 버림" % String(d["n"])) if d.has("relic") else ("%s · 값 %d · 누르면 버림" % [String(d["n"]), int(d["v"])])
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.32, 0.26, 0.16, 0.95)
		sb.border_color = Color(0.9, 0.75, 0.42, 0.8)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(5)
		b.add_theme_stylebox_override("normal", sb)
		var sbh := sb.duplicate() as StyleBoxFlat
		sbh.bg_color = Color(0.5, 0.3, 0.2, 0.95)
		b.add_theme_stylebox_override("hover", sbh)
		b.add_theme_stylebox_override("pressed", sbh)
		var tx := TextureRect.new()
		tx.texture = load(ICON + String(d["i"]) + ".png")
		tx.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tx.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tx.position = Vector2(3, 3)
		tx.size = b.size - Vector2(6, 6)
		tx.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(tx)
		var vl := _label(b, Vector2(4, b.size.y - 19), "유물" if d.has("relic") else "%d" % int(d["v"]), 12, Color(0.7, 0.95, 1.0) if d.has("relic") else Color(1.0, 0.92, 0.7))
		vl.size = Vector2(b.size.x - 8, 16)
		b.pressed.connect(_bag_drop.bind(it))
		bp.add_child(b)
	var hint := _label(bp, Vector2(14, 44 + bh * cs), "물건을 누르면 발밑에 버림  ·  B 닫기", 12, Color(0.8, 0.8, 0.78))
	hint.size = Vector2(bw * cs, 30)

func _bag_cells() -> int:
	var n := 0
	for it in bag:
		n += int(it["w"]) * int(it["h"])
	return n

func _bag_drop(it: Dictionary) -> void:
	if not bag.has(it):
		return
	bag.erase(it)
	if zone_id == "tower":
		_drop_item(String(it["id"]), p_pos)
	_bag_refresh()

func _menu(on: bool) -> void:
	if on != menu_on:
		sfx.play("ui_open" if on else "ui_close", -4.0)
	menu_on = on
	(gui["menu"] as Panel).visible = on
	if on:
		_menu_refresh()

func _menu_refresh() -> void:
	(gui["menu_sh"] as Label).text = "시간 조각 %d  ·  쉬어서 체력·회복 병·집중력이 가득 찼다" % shards
	for id in UP_ORDER:
		var b: Button = gui["menu_btn"][id]
		var c := _up_cost(id)
		var lv := int(ups[id])
		var mx: int = (UPS[id]["cost"] as Array).size()
		b.text = "  %s    %d / %d단계    %s" % [String(UPS[id]["n"]), lv, mx, ("조각 %d" % c) if c >= 0 else "끝"]
		b.disabled = c < 0 or shards < c
	# 유물: 가진 것을 눌러 장착·해제 (2개까지)
	var rel: Control = gui["menu_rel"]
	for c2 in rel.get_children():
		c2.queue_free()
	var mp: Panel = gui["menu"]
	var ry := 0.0
	if not relics.is_empty():
		var hl := _label(rel, Vector2(0, 0), "유물  %d / %d 장착  (눌러서 끼우고 빼기)" % [equipped.size(), RELIC_SLOTS], 14, Color(0.7, 0.95, 1.0))
		hl.size = Vector2(396, 20)
		ry = 26.0
		for k in relics:
			var rb := Button.new()
			rb.position = Vector2(0, ry)
			rb.size = Vector2(396, 32)
			rb.focus_mode = Control.FOCUS_NONE
			rb.alignment = HORIZONTAL_ALIGNMENT_LEFT
			rb.add_theme_font_size_override("font_size", 14)
			rb.text = "  %s %s — %s" % ["◆" if equipped.has(k) else "◇", String(RELICS[k]["n"]), String(RELICS[k]["d"])]
			if equipped.has(k):
				rb.add_theme_color_override("font_color", Color(0.6, 0.95, 1.0))
			rb.pressed.connect(_toggle_relic.bind(String(k)))
			rel.add_child(rb)
			ry += 36.0
	mp.size.y = 78.0 + 42.0 * UP_ORDER.size() + 12.0 + ry + 46.0
	(gui["menu_close"] as Button).position = Vector2(318, mp.size.y - 40.0)

func _update_hud(rdt: float) -> void:
	super._update_hud(rdt)
	var vs := get_viewport().get_visible_rect().size
	(ui["root"] as Control).modulate.a = 0.0 if title_on else 1.0
	(ui["emp"] as Label).visible = false
	(gui["shards"] as Label).text = "시간 조각 %d" % shards
	var tower := zone_id == "tower"
	var zt := ("시간의 탑 1구역 · %d층" % floor_n) if tower else "이끼숲 섬"
	if depth > 0:
		zt += "  ·  황혼 깊이 %d" % depth
	if dodge_extra >= 5.0:
		zt += "  ·  가방 무거움 (구르기 기력 +%d)" % int(dodge_extra)
	(gui["zone"] as Label).text = zt
	mini.visible = tower and not title_on
	mini.position = Vector2(vs.x - 226, vs.y - 290)
	var tip: Label = gui["tip"]
	tip.text = _tip_text()
	tip.visible = tip.text != "" and not title_on and not menu_on
	tip.position = Vector2(vs.x * 0.5 - 450, vs.y - 212)
	(gui["lamp_l"] as Label).visible = tower
	var lb: Array = gui["lamp"]
	(lb[0] as ColorRect).visible = tower
	(lb[1] as ColorRect).visible = tower
	(gui["lamp_t"] as Label).visible = tower
	if tower:
		_set_bar(lb, lamp_t / lamp_max)
		(lb[1] as ColorRect).color = Color(1.0, 0.72, 0.3) if lamp_t > 30.0 else Color(1.0, 0.35, 0.25)
		(gui["lamp_t"] as Label).text = ("%d:%02d" % [int(lamp_t) / 60, int(lamp_t) % 60]) if not dusk else "꺼짐 — 황혼"
	var g: Label = ui["guide"]
	g.text = _guide_text()
	g.position = Vector2(24, vs.y - (108.0 if help_on else 40.0))
	(ui["br"] as Label).text = "%s  집중 %d\nE 방패 반격  집중 %d" % ["Q 돌진 베기" if weapon == "sword" else "Q 세 발 쏘기 · 화살 %d" % arrows, int(T["dash_fp"]) if weapon == "sword" else int(T["multi_fp"]), int(T["stance_fp"])]
	(ui["br"] as Label).position = Vector2(vs.x - 444, vs.y - 62)
	var pr: Label = gui["prompt"]
	var it := _near_inter() if (p_state == "free" and not title_on) else {}
	pr.visible = not it.is_empty() and not menu_on
	if pr.visible:
		pr.text = "X   %s" % String(it["label"])
		pr.position = Vector2(vs.x * 0.5 - 350, vs.y - 170)
	var bp: Panel = gui["bag"]
	bp.visible = bag_on
	bp.position = Vector2(vs.x - bp.size.x - 24, 110)
	var mp: Panel = gui["menu"]
	mp.position = Vector2(vs.x * 0.5 - 220, vs.y * 0.5 - mp.size.y * 0.5)
	if menu_on and p_pos.distance_to(SHRINE) > 3.2:
		_menu(false)
	var amt := 0.0
	if tower:
		amt = 0.35 + 0.45 * (1.0 - clampf(lamp_t / 60.0, 0.0, 1.0))
	var vcol := Vector3(0.06, 0.02, 0.14) if not dusk else Vector3(0.2, 0.03, 0.22)
	if p_hp < max_hp * 0.3 and p_state != "dead":
		# 체력이 낮으면 가장자리가 붉게 맥박친다
		amt = maxf(amt, 0.55 + 0.2 * sin(now_s * 6.0))
		vcol = Vector3(0.35, 0.02, 0.04)
	vig.set_shader_parameter("amt", amt)
	vig.set_shader_parameter("col", vcol)

## 처음 하는 사람에게 그때그때 한 줄씩 (한 판을 마치면 안 나옴)
func _tip_text() -> String:
	if runs > 0 or boss_done:
		return ""
	if zone_id == "isle":
		for f: Foe in foes:
			if f.alive() and f.awake and f.pos.distance_to(p_pos) < 7.0:
				return "왼쪽 클릭 공격  ·  오른쪽 클릭 막기 — 맞기 직전에 누르면 패링  ·  쉬프트 구르기"
		if p_hp < max_hp * 0.6 and flasks > 0:
			return "R  회복 병을 마신다"
		if p_pos.distance_to(SHRINE) < 5.0:
			return "등불에서는 쉬고(X), 건져 온 시간 조각으로 강화한다"
		if p_pos.distance_to(GATE) < 6.5:
			return "탑 안에서는 랜턴이 꺼지기 전에 「귀환 등불」을 찾아 나와야 건진 것이 내 것이 된다"
		if p_pos.z > 6.0:
			return "WASD 로 움직인다  ·  길을 따라 북쪽 돌문으로"
		return ""
	if floor_n == 1 and bag.is_empty():
		return "상자(X)와 통(베기)에서 물건을 모으고, 금빛 「귀환 등불」에서 나가면 내 것이 된다  ·  B 가방"
	if dusk:
		return "랜턴이 꺼졌다 — 파수꾼은 잡을 수 없다. 빛 웅덩이나 귀환 등불로!"
	return ""

func _unhandled_input(ev: InputEvent) -> void:
	if title_on:
		if (ev is InputEventKey and ev.pressed and not ev.echo) or (ev is InputEventMouseButton and ev.pressed):
			title_on = false
			(gui["title"] as Control).visible = false
			get_viewport().set_input_as_handled()
			sfx.play("awaken", -6.0)
			_music("home")
			_say("이끼숲 섬", Color(0.95, 0.9, 0.8), 2.0)
		return
	super._unhandled_input(ev)

func _extra_key(kc: int) -> void:
	match kc:
		KEY_X:
			if menu_on:
				_menu(false)
			else:
				_interact()
		KEY_B:
			bag_on = not bag_on
			sfx.play("ui_open" if bag_on else "ui_close", -4.0)
			_bag_refresh()
		KEY_H:
			help_on = not help_on

func _process(delta: float) -> void:
	super._process(delta)
	if paused:
		return
	if zone_id == "tower":
		lamp.position = p_pos + Vector3(0.3, 1.9, 0.3)
		var k := clampf(lamp_t / 60.0, 0.0, 1.0)
		lamp.omni_range = lerpf(4.0, 10.5, k)
		lamp.light_energy = lerpf(1.0, 2.4, k)
		if p_state != "dead" and not title_on:
			lamp_t = maxf(0.0, lamp_t - delta)
			if lamp_t <= 0.0:
				if not dusk:
					dusk = true
					sfx.play("lantern_out", 0.0)
					_say("랜턴이 꺼졌다 — 황혼이 스며든다", Color(0.85, 0.5, 1.0), 2.5)
				_wraith_on()
				p_hp -= float(R["dusk_dps"]) * delta
				if p_hp <= 0.0:
					p_hp = 0.0
					_hurt_player(1.0, p_pos + Vector3(0, 0, 1))
			elif dusk:
				dusk = false
				_wraith_off()
		# 지도: 지나간 곳과 들어선 방을 밝힌다
		var pc := _cell_of(p_pos)
		if pc != seen_cell and seen.size() == GW * GW:
			seen_cell = pc
			for dz in range(-6, 7):
				for dx in range(-6, 7):
					if dx * dx + dz * dz <= 40 and _walk(pc.x + dx, pc.y + dz):
						seen[(pc.y + dz) * GW + pc.x + dx] = 1
			for r: Rect2i in rooms:
				if r.has_point(pc):
					for z in range(r.position.y, r.end.y):
						for x in range(r.position.x, r.end.x):
							seen[z * GW + x] = 1
			mini.queue_redraw()
		elif wraith != null or Engine.get_process_frames() % 20 == 0:
			mini.queue_redraw()
		# 문지기와 처음 마주침
		if not boss_met:
			for f: Foe in foes:
				if f.kind.get("boss", false) and f.awake and f.alive():
					boss_met = true
					_say(String(f.kind["name"]), Color(1.0, 0.5, 0.35), 3.0)
					sfx.play("boss_roar", 2.0)
					shake = maxf(shake, 0.3)
					f.b.play("Taunt", 0.1, 1.0)
					f.cd = maxf(f.cd, 1.8)
					cam_size = 10.0
					_music("boss")
	_update_orbs(delta)
	_update_wraith(delta, 6.0)
	for it in inter:
		if it.has("node") and is_instance_valid(it["node"]) and String(it["k"]) in ["item", "pool"]:
			(it["node"] as Node3D).position.y = (0.6 if String(it["k"]) == "item" else 1.1) + 0.08 * sin(now_s * 2.4 + float(it["p"].x))

# ───────── 자동 점검 (--tidegame --labtest) ─────────
func _flood(from: Vector2i) -> Dictionary:
	var seen := {}
	var q: Array = [from]
	seen[from] = true
	while not q.is_empty():
		var c: Vector2i = q.pop_back()
		for e in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nb: Vector2i = c + e
			if _walk(nb.x, nb.y) and not seen.has(nb):
				seen[nb] = true
				q.append(nb)
	return seen

func _find(k: String) -> Dictionary:
	for it in inter:
		if String(it["k"]) == k:
			return it
	return {}

func _run_test() -> void:
	await _wait(0.5)
	await _shot("game_0_title")
	_check("첫 화면이 떠 있음", title_on and (gui["title"] as Control).visible)
	title_on = false
	(gui["title"] as Control).visible = false
	e_passive = true
	_check("섬: 등불·돌문·고블린 둘 (%d, 적 %d)" % [inter.size(), foes.size()], not _find("shrine").is_empty() and not _find("gate").is_empty() and foes.size() == 2 and not (foes[0] as Foe).awake)
	await _wait(0.3)
	await _shot("game_1_isle")
	# 1) 층 만들기: 씨앗 30개 × 3층 — 모든 방이 이어져 있는지
	var bad := 0
	for sd in range(1, 31):
		for n in [1, 2, 3]:
			_gen_floor(n, sd * 13 + n)
			var seen := _flood(rooms[0].get_center())
			for r: Rect2i in rooms:
				if not seen.has(r.get_center()):
					bad += 1
			if n < 3 and rooms.size() < 4:
				bad += 1
	_check("층 90개 모두 방이 이어짐 (끊긴 곳 %d)" % bad, bad == 0)
	# 2) 탑 1층
	p_pos = GATE + Vector3(0, 0, 1.4)
	await _wait(0.1)
	run_seed = 77
	lamp_t = lamp_max
	_goto_floor(1)
	await _wait(0.6)
	var asleep := 0
	for f: Foe in foes:
		if not f.awake:
			asleep += 1
	_check("1층: 방 %d · 적 %d(잠든 %d) · 상자·귀환 등불·계단·빛 웅덩이" % [rooms.size(), foes.size(), asleep], rooms.size() >= 4 and foes.size() >= 3 and asleep == foes.size()
		and not _find("chest").is_empty() and not _find("anchor").is_empty() and not _find("stairs").is_empty() and not _find("pool").is_empty())
	await _shot("game_2_floor1")
	cam_size = 15.0
	cam.size = 15.0
	(ui["root"] as Control).visible = false
	p_pos = _cell_pos(rooms[1].get_center()) + Vector3(0, 0, 2)
	await _wait(0.5)
	cam_target = p_pos
	await _shot("game_2b_floor1_wide")
	(ui["root"] as Control).visible = true
	cam_size = 8.0
	cam.size = 8.0
	# 3) 벽은 못 지나감
	var r0: Rect2i = rooms[0]
	p_pos = _cell_pos(Vector2i(r0.position.x, r0.position.y)) + Vector3(-1.2, 0, -1.2)
	await _wait(0.2)
	var pc := _cell_of(p_pos)
	_check("벽 속으로 못 들어감 (%s)" % pc, _walk(pc.x, pc.y))
	# 4) 랜턴이 줄어듦 · 빛 웅덩이
	p_pos = _cell_pos(r0.get_center())
	var l0 := lamp_t
	await _wait(1.0)
	_check("랜턴이 줄어듦 (%.1f → %.1f)" % [l0, lamp_t], lamp_t < l0 - 0.7 and lamp_t > l0 - 1.6)
	var pool := _find("pool")
	p_pos = pool["p"] + Vector3(0.8, 0, 0)
	lamp_t = 50.0
	await _wait(0.1)
	_interact()
	_check("빛 웅덩이 +40초 (%.0f)" % lamp_t, lamp_t > 89.0 and lamp_t <= 90.0 and _find("pool").is_empty())
	# 5) 가방: 칸 크기
	bag.clear()
	var a1 := _bag_add("crown")
	var a2 := _bag_add("crown")
	var a3 := _bag_add("bar")
	var a4 := _bag_add("bar")
	var a5 := _bag_add("crown")
	_check("가방 4×3: 왕관 2 + 금괴 2 = 12칸 꽉 참, 더는 안 들어감 (%s %s %s %s %s, %d칸)" % [a1, a2, a3, a4, a5, _bag_cells()], a1 and a2 and a3 and a4 and not a5 and _bag_cells() == 12)
	_check("가방이 꽉 차면 구르기 기력 +10 · 걷기 −6%% (%.0f, %.2f)" % [dodge_extra, move_mul], dodge_extra == 10.0 and absf(move_mul - 0.94) < 0.001)
	var sc0 := 0
	for b0 in seen:
		sc0 += int(b0)
	_check("지도: 지나간 곳이 밝혀짐 (%d칸)" % sc0, sc0 > 40 and mini.visible)
	bag_on = true
	_bag_refresh()
	await _wait(0.3)
	await _shot("game_3_bag")
	bag_on = false
	# 6) 상자: 가방이 꽉 차면 남음 → 버리고 다시
	var chest := _find("chest")
	p_pos = chest["p"] + Vector3(1.2, 0, 0.6)
	await _wait(0.2)
	_interact()
	_check("가방이 꽉 차면 상자에 남음 (%d개)" % (chest["items"] as Array).size(), not _find("chest").is_empty() and (chest["items"] as Array).size() >= 1)
	_bag_drop(bag[0])
	_check("버린 물건은 발밑에 떨어짐", not _find("item").is_empty())
	_free_inter(_find("item"))
	_interact()
	_check("자리가 나면 꺼냄 (가방 %d개)" % bag.size(), bag.size() >= 4)
	# 7) 적: 가까이 가서 보이면 깨어남 · 쓰러뜨리면 사라짐
	e_passive = true
	var f0: Foe = foes[0]
	p_pos = f0.pos + Vector3(1.5, 0, 0)
	await _wait(0.4)
	_check("가까이 가면 깨어남 (%s)" % f0.awake, f0.awake)
	await _shot("game_4_foe")
	var nf := foes.size()
	_damage_enemy(f0, 9999.0, 0.0, 0.0, Vector3(1, 0, 0), 0.0, 0.0, false)
	await _wait(3.0)
	_check("쓰러뜨리면 사라짐 (%d → %d)" % [nf, foes.size()], foes.size() == nf - 1)
	# 7-2) 적이 실제로 공격해 옴 (새 동작·무기)
	var f1: Foe = foes[0]
	for f: Foe in foes:
		if String(f.kind["id"]) == "warrior":
			f1 = f
	p_pos = f1.pos + Vector3(1.6, 0, 0)
	p_hp = max_hp
	events.clear()
	e_passive = false
	var waited := 0.0
	while waited < 8.0 and p_hp >= max_hp:
		await _wait(0.25)
		waited += 0.25
		p_pos = f1.pos + Vector3(1.6, 0, 0)
	e_passive = true
	_check("%s 가 공격해 옴 (%.1f초 만에 체력 %.0f, 번쩍임 %s)" % [String(f1.kind["name"]), waited, p_hp, events.any(func(x): return String(x).begins_with("번쩍임"))], p_hp < max_hp and events.any(func(x): return String(x).begins_with("번쩍임")))
	await _shot("game_4b_attack")
	p_hp = max_hp
	await _wait(1.5)
	# 7-3) 벽에 가려도 길을 따라 돌아온다
	var ghost := Foe.new()
	ghost.pos = _cell_pos(rooms[rooms.size() - 1].get_center())
	p_pos = _cell_pos(rooms[0].get_center())
	await _wait(0.1)
	var steps := 0
	while steps < 600 and ghost.pos.distance_to(p_pos) > 2.0:
		var straight := (p_pos - ghost.pos)
		straight.y = 0
		ghost.pos = _push_out(ghost.pos + _chase_dir(ghost, straight.normalized()) * 0.4, 0.45)
		steps += 1
	_check("맨 끝 방에서 첫 방까지 길을 따라 옴 (%d걸음, 남은 거리 %.1f)" % [steps, ghost.pos.distance_to(p_pos)], ghost.pos.distance_to(p_pos) <= 2.0)
	var wr: Rect2i = rooms[0]
	_check("화살은 벽에 막힘", _shot_blocked(Vector3.ZERO, _cell_pos(Vector2i(wr.position.x - 2, wr.position.y - 2))) and not _shot_blocked(Vector3.ZERO, _cell_pos(wr.get_center())))
	# 7-4) 통 부수기
	var nb := breaks.size()
	var bar: Dictionary = breaks[0]
	p_pos = bar["p"] + Vector3(1.3, 0, 0)
	lock = null
	p_focus = null
	await _wait(0.3)
	mouse_g = bar["p"]
	_lmb_down(); _lmb_up()
	await _wait(0.7)
	_check("통을 베면 부서짐 (%d → %d)" % [nb, breaks.size()], breaks.size() < nb and events.has("통 부숨"))
	# 7-5) 주술사: 구슬을 쏘고, 패링하면 되받아친다
	var cc := _cell_pos(rooms[0].get_center())
	for f: Foe in foes.duplicate():
		if f.pos.distance_to(cc) < 12.0:
			_remove_foe(f)
	var cf := _add_foe(cc + Vector3(-3.0, 0, 0), "caster")
	p_pos = cc + Vector3(3.0, 0, 0)
	p_hp = max_hp
	cf.awake = true
	cf.cd = 0.0
	e_passive = false
	waited = 0.0
	while waited < 5.0 and orbs.is_empty():
		await get_tree().process_frame
		waited += get_process_delta_time()
		p_pos = cc + Vector3(3.0, 0, 0)
	e_passive = true
	_check("주술사가 구슬을 쏨 (%.1f초)" % waited, not orbs.is_empty())
	await _shot("game_4c_orb")
	var guard2 := 0
	while not orbs.is_empty() and guard2 < 400 and not events.has("되받아침"):
		var on: MeshInstance3D = orbs[0]["n"]
		if is_instance_valid(on) and Vector3(on.position.x, 0, on.position.z).distance_to(p_pos) < 2.2:
			p_parry_ms = Time.get_ticks_msec()
			p_parry_used = false
		await get_tree().process_frame
		guard2 += 1
	await _wait(1.0)
	_check("패링하면 구슬을 되받아쳐 주술사가 맞음 (체력 %.0f / %.0f)" % [cf.hp, cf.max_hp], events.has("되받아침") and cf.hp < cf.max_hp)
	p_hp = max_hp
	# 8) 귀환 등불 → 조각
	var val := _bag_value()
	var anc := _find("anchor")
	p_pos = anc["p"] + Vector3(1.3, 0, 0.5)
	await _wait(0.2)
	_interact()
	await _wait(0.4)
	_check("귀환: 조각 +%d (지금 %d) · 섬 · 가방 빔" % [val, shards], shards >= val and val > 0 and zone_id == "isle" and bag.is_empty() and foes.size() == 2)
	# 9) 강화 · 저장
	shards = 500
	p_pos = _respawn_pos()
	await _wait(0.2)
	_interact()
	await _wait(0.3)
	_check("등불: 강화 창 열림", menu_on and (gui["menu"] as Panel).visible)
	await _shot("game_5_menu")
	var ok1 := _buy("lamp")
	var ok2 := _buy("hp")
	var ok3 := _buy("flask")
	var ok4 := _buy("bag")
	var ok5 := _buy("edge")
	_check("강화 5종 (랜턴 %.0f · 체력 %.0f · 병 %d · 가방 %d줄 · 피해 %.1f · 남은 조각 %d)" % [lamp_max, max_hp, max_flasks, _bag_h(), dmg_mul, shards],
		ok1 and ok2 and ok3 and ok4 and ok5 and lamp_max == 180.0 and max_hp == 115.0 and max_flasks == 5 and _bag_h() == 4 and absf(dmg_mul - 1.1) < 0.001 and shards == 500 - 40 - 50 - 60 - 80 - 60)
	# 9-2) 유물: 2개까지 장착
	relics = ["whet", "ring", "wick"]
	var lm0 := lamp_max
	_toggle_relic("whet")
	_toggle_relic("wick")
	_toggle_relic("ring")
	_check("유물 2개까지 (장착 %s · 등 뒤 %.1f배 · 랜턴 %.0f → %.0f)" % [equipped, back_mul, lm0, lamp_max], equipped == ["whet", "wick"] and back_mul == 2.0 and lamp_max == lm0 + 45.0 and fp_parry == 12.0)
	_menu_refresh()
	await _wait(0.2)
	await _shot("game_5b_relics")
	_toggle_relic("whet")
	_toggle_relic("wick")
	_check("유물을 빼면 원래대로 (%.1f, %.0f)" % [back_mul, lamp_max], back_mul == 1.5 and lamp_max == lm0 and equipped.is_empty())
	relics = []
	_save()
	_menu(false)
	var keep := shards
	shards = 0
	ups["lamp"] = 0
	_load()
	_check("저장·불러오기 (조각 %d · 랜턴 단계 %d)" % [shards, int(ups["lamp"])], shards == keep and int(ups["lamp"]) == 1)
	# 10) 탑에서 쓰러지면 가방을 두고 옴 → 한 번 되찾기
	run_seed = 78
	lamp_t = lamp_max
	_goto_floor(1)
	await _wait(0.3)
	_bag_add("ring")
	_bag_add("cup")
	_hurt_player(9999.0, p_pos + Vector3(0, 0, 1))
	await _wait(2.4)
	_check("쓰러짐: 섬에서 깨어남 · 가방 빔 · 두고 온 가방 %s" % lost_bag, zone_id == "isle" and bag.is_empty() and int(lost_bag.get("floor", 0)) == 1 and (lost_bag["items"] as Array).size() == 2 and p_hp >= max_hp - 0.5)
	_goto_floor(1)
	await _wait(0.3)
	var lbg := _find("lostbag")
	_check("그 층에 두고 온 가방이 있음", not lbg.is_empty())
	p_pos = lbg["p"] + Vector3(0.8, 0, 0.3)
	await _wait(0.2)
	_interact()
	_check("되찾음 (가방 %d개, 두고 온 가방 %s)" % [bag.size(), lost_bag], bag.size() == 2 and lost_bag.is_empty())
	# 11) 랜턴이 꺼지면 황혼
	lamp_t = 0.3
	var h0 := p_hp
	await _wait(1.6)
	_check("랜턴이 꺼지면 황혼: 체력이 조금씩 줄고 파수꾼이 나타남 (%.1f → %.1f)" % [h0, p_hp], dusk and wraith != null and p_hp < h0 - 0.6)
	wraith_pos = p_pos + Vector3(2.2, 0, 0.6)
	wraith_cd = 0.0
	h0 = p_hp
	await _wait(0.25)
	await _shot("game_6_dusk")
	await _wait(0.8)
	_check("파수꾼에게 닿으면 피해 30 (%.1f → %.1f)" % [h0, p_hp], p_hp <= h0 - 29.0)
	lamp_t = lamp_max
	await _wait(0.2)
	_check("랜턴이 다시 켜지면 파수꾼이 사라짐", not dusk and wraith == null)
	p_hp = max_hp
	# 12) 계단 → 2층 → 3층 문지기
	var stp := _find("stairs")
	p_pos = stp["p"] + Vector3(2.0, 0, 0)
	await _wait(0.2)
	_interact()
	await _wait(0.4)
	_check("2층으로 내려옴 (방 %d · 적 %d)" % [rooms.size(), foes.size()], floor_n == 2 and zone_id == "tower" and foes.size() >= 4 and bag.size() == 2)
	await _shot("game_7_floor2")
	_goto_floor(3)
	await _wait(0.5)
	var boss: Foe = null
	for f: Foe in foes:
		if f.kind.get("boss", false):
			boss = f
	_check("3층: 문지기가 잠들어 있음", boss != null and not boss.awake and foes.size() == 1 and _find("anchor").is_empty())
	p_pos = _cell_pos(boss_room.get_center()) + Vector3(0, 0, 6.0)
	await _wait(0.5)
	_check("방에 들어가면 깨어남", boss.awake)
	cam_size = 11.0
	cam.size = 11.0
	await _wait(0.4)
	await _shot("game_8_boss")
	boss.pat = (KINDS["keeper"]["pats"]["delay"] as Dictionary).duplicate()
	boss.pat["name"] = "delay"
	boss.step = 0
	_begin_step(boss)
	while not boss.glinted and boss.state == "windup":
		await get_tree().process_frame
	_check("속임 박자: 예고(1.0초)가 끝나고도 0.7초 늦게 침 (%.2f초에 번쩍)" % boss.t, boss.t >= 1.4)
	p_pos = _cell_pos(boss_room.get_center()) + Vector3(0, 0, 8.0)
	await _wait(1.5)
	_damage_enemy(boss, boss.max_hp * 0.55, 0.0, 0.0, Vector3(0, 0, -1), 0.0, 0.0, false)
	await _wait(0.3)
	_check("체력 절반 아래: 2단계 (%d)" % boss.phase, boss.phase == 2)
	await _shot("game_9_boss_phase2")
	await _wait(1.5)
	_damage_enemy(boss, 9999.0, 0.0, 0.0, Vector3(0, 0, -1), 0.0, 0.0, false)
	await _wait(0.5)
	_check("문지기를 쓰러뜨리면 귀환 등불 + 시간 조각 핵", boss_done and not _find("anchor").is_empty() and not _find("item").is_empty())
	var rel_item := {}
	for it2 in inter:
		if String(it2["k"]) == "item" and String(it2["id"]).begins_with("r_"):
			rel_item = it2
	_check("문지기가 유물을 떨어뜨림", not rel_item.is_empty())
	await _wait(1.6)
	p_pos = rel_item["p"] + Vector3(0.3, 0, 0.2)
	await _wait(0.2)
	_interact()
	var an2 := _find("anchor")
	p_pos = an2["p"] + Vector3(1.3, 0, 0.4)
	await _wait(0.2)
	_interact()
	await _wait(0.4)
	_check("들고 나오면 유물이 내 것 · 황혼 깊이 +1 (유물 %s · 깊이 %d)" % [relics, depth], relics.size() == 1 and depth == 1 and zone_id == "isle")
	_goto_floor(1)
	await _wait(0.3)
	var hp_ok := true
	for f: Foe in foes:
		if absf(f.max_hp - float(f.kind["hp"]) * 1.25) > 0.5:
			hp_ok = false
	_check("황혼 깊이 1: 적 체력 1.25배 · 피해 1.15배", hp_ok and absf(foe_dmg_mul - 1.15) < 0.001)
	cam_size = 8.0
	cam.size = 8.0
	print("EVENTS ", events.slice(maxi(0, events.size() - 40)))
	Engine.time_scale = 1.0
	get_tree().quit()
