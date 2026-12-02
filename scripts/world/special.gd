class_name SpecialZone
extends DungeonZone
## 갈림길의 「?」 끝에 나오는 특별한 방. 들어오기 전에는 무엇인지 모른다.
##   shop   떠돌이 상인의 방 : 금고 골드로 기름·물약·좋은 장비를 사고, 가방 물건을 판다 (판 돈은 죽어도 남음)
##   boss   성난 무덤지기의 방 : 엄청 센 보스. 잡으면 희귀 상자·탈출구·내려가는 길이 열린다
##   vault  잊힌 보물 창고 : 지키는 몬스터 없이 좋은 상자 3개
##   spring 등불 샘 : 생명을 다 채우고 랜턴 기름을 채운다 (한 번)
## 방을 지나면 「내려가는 길」로 이번 층 미궁에 들어간다. (예전의 「5층마다 무덤지기 방」이 여기로 옮겨 왔다)

var kind := "shop"
var stock: Array = []       # 상인이 파는 것 {id, name, price, left, item?}
var spring_used := false
const SPRING_OIL := 180.0

func build() -> void:
	zone_id = "special"
	is_dark = true
	kind = String(Game.raid.get("special", "shop"))
	if not Game.SPECIALS.has(kind):
		kind = "shop"
	title = String(Game.SPECIALS[kind]["name"])
	env_cfg = _dungeon_env()
	env_cfg["fog_density"] = 0.0
	if kind == "gate":
		calm = true   # 문 앞 방에서는 기름이 줄지 않는다. 보스방에 들어서면 다시 준다
		_build_gate()
	elif kind == "boss":
		calm = false
		_build_boss()
		# 감당 못 하겠으면 들어온 자리의 샛길로 빠질 수 있다 (보상 없음)
		add_descent(spawn + Vector3(0, 0, 1.6), "샛길", "샛길로 빠져나가기 (보상 없이 미궁 %d층으로)" % Game.depth(), Callable(main, "enter_floor"), false)
		for m in monsters:
			if (m as Monster).is_boss:
				(m as Monster).make_mega()
	else:
		calm = true   # 쉬어 가는 방: 기름이 줄지 않는다
		_build_room()
	_build_meshes()

# ───────── 무덤지기의 관문 (12-03 팀장님): 5층 끝. 문 앞 방(탈출구) → 문 → 성난 무덤지기 → 빛의 길 ─────────
## 위쪽 둥근 보스방(가운데 14,14 · 반지름 10.5) + 아래쪽 문 앞 방. 문은 열리지 않고, 들어서면 보스방 안으로 옮겨진다 (나올 수 없음)
var gate_door := Vector3(14.0, 0, 25.5)
var light_pos := Vector3.INF   # 빛의 길 자리 (빛 속으로 들어가면 가운데로 끌려간다)
func _build_gate() -> void:
	init_grid(28, 38, true)
	var c := Vector2(14, 14)
	for z in 25:
		for x in gw:
			if Vector2(x + 0.5, z + 0.5).distance_to(c) < 10.5:
				set_block(x, z, false)
	block_rect(9, 27, 19, 35, false)   # 문 앞 방
	block_rect(12, 25, 16, 27, false)  # 문까지 짧은 복도
	_snap_walls()
	spawn = Vector3(14.0, 0, 33.0)
	cam_bias = Vector3(0, 0, -1.6)
	for a in 8:
		var ang := TAU * float(a) / 8.0 + 0.4
		var tp := Vector3(14 + cos(ang) * 8.6, 0, 14 + sin(ang) * 8.6)
		if tp.distance_to(Vector3(14, 0, 23)) > 3.5:
			tombstone(Vector3(floorf(tp.x) + 0.5, 0, floorf(tp.z) + 0.5))
	# 큰 돌문 (복도 끝을 막는다)
	for x in range(12, 16):
		set_block(x, 25, true)
	put(Art.box(Vector3(4.2, 3.6, 0.6), Color(0.2, 0.19, 0.22)), gate_door + Vector3(0, 1.8, -0.2))
	put(Art.box(Vector3(0.12, 3.2, 0.66), Color(0.55, 0.42, 0.25), 0.4), gate_door + Vector3(0, 1.7, -0.2))
	put(Art.box(Vector3(3.2, 0.3, 0.7), Color(0.5, 0.36, 0.7), 1.6), gate_door + Vector3(0, 3.3, -0.15))
	_glow(gate_door + Vector3(0, 2.6, 0.8), Color(0.75, 0.5, 1.0), 1.6, 6.0)
	add_label(gate_door + Vector3(0, 4.3, 0), "무덤지기의 관문", Color(1.0, 0.75, 0.6), 19, true, "6층으로 가는 길")
	var it := add_interact(gate_door + Vector3(0, 0, 1.0), 2.2, "관문 열기", Callable(main, "ask_gate_enter"))
	it["gate"] = true
	# 문 앞 방: 포기하고 나가는 탈출구 + 횃불
	add_exit(Vector3(10.5, 0, 33.5))
	for tp2: Vector3 in [Vector3(9.5, 0.4, 28.5), Vector3(18.5, 0.4, 28.5)]:
		if Zone.has_models():
			model("dungeon/torch_lit", tp2, 0.7)
		_glow(tp2 + Vector3(0, 1.2, 0), Color(1.0, 0.7, 0.4), 1.0, 6.0)

## 관문 안으로: 보스방 문 안쪽에 선다. 기름이 다시 줄기 시작한다
func enter_gate() -> void:
	calm = false
	# 무덤지기는 문을 열고 들어설 때 나타난다 (문 앞 방에서 보스 이름·막대가 미리 뜨지 않게)
	var bm: Monster = main.spawn_monster("boss", floor_no, Vector3(14.0, 0, 9.0), false)
	if bm:
		bm.make_mega()
	main.player.position = Vector3(14.0, 0, 22.0)
	main.cam_target = main.player.position + cam_bias
	for it: Dictionary in interactables:
		if it.has("gate"):
			it["label"] = "관문 (닫힘)"
			it["action"] = func() -> void: Game.message.emit("문은 굳게 닫혔다. 무덤지기를 쓰러뜨려야 한다.", Color(1.0, 0.7, 0.6))

func _gate_cleared() -> void:
	# 희귀 상자 · 탈출구 · 빛의 길
	var who: Vector3 = main.player.position
	var cands: Array = [Vector3(9.5, 0, 12.5), Vector3(18.5, 0, 12.5), Vector3(9.5, 0, 17.5), Vector3(18.5, 0, 17.5)]
	cands.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(who) > b.distance_to(who))
	add_chest(cands[0], 2)
	add_exit(Vector3(14.5, 0, 19.5))
	var lp := Vector3(14.0, 0, 11.0)
	light_pos = lp
	main.light_pillar(lp, self)
	add_label(lp + Vector3(0, 4.0, 0), "빛의 길", Color(1.0, 0.95, 0.75), 19, true, "6층으로")
	add_interact(lp, 2.0, "빛 속으로 들어가기 (6층으로)", Callable(main, "light_ascend"))
	Game.message.emit("하늘에서 빛이 내려왔습니다. 빛 속으로 들어가면 6층으로 갑니다.", Color(1.0, 0.92, 0.65))

func _next_floor_prompt() -> String:
	return "미궁 %d층으로 내려가기" % Game.depth()

func _glow(pos: Vector3, c: Color, e: float, r: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = e
	l.omni_range = r
	put(l, pos)

## 방 하나. 화면 아래(+x,+z)로 들어와 화면 위(-x,-z)의 내려가는 길로 나간다
func _build_room() -> void:
	init_grid(23, 23, true)
	block_rect(6, 6, 17, 17, false)
	_snap_walls()
	spawn = Vector3(14.5, 0, 14.5)
	cam_bias = Vector3(-1.6, 0, -1.6)   # 방 안쪽이 한눈에 들어오게 화면을 조금 올려 잡는다
	var mid := Vector3(11.5, 0, 11.5)
	add_descent(Vector3(7.5, 0, 7.5), "내려가는 길", _next_floor_prompt(), Callable(main, "enter_floor"), false)
	_glow(mid + Vector3(0, 3.2, 0), Color(1.0, 0.85, 0.65), 0.9, 11.0)
	for tp: Vector3 in [Vector3(6.5, 0.4, 11.5), Vector3(11.5, 0.4, 6.5)]:
		if Zone.has_models():
			model("dungeon/torch_lit", tp, 0.7)
		_glow(tp + Vector3(0.6, 1.2, 0.6), Color(1.0, 0.7, 0.4), 1.0, 6.0)
	match kind:
		"shop": _make_shop(mid)
		"vault": _make_vault(mid)
		"spring": _make_spring(mid)

# ───────── 떠돌이 상인 ─────────
func _make_shop(mid: Vector3) -> void:
	var np := mid
	if Zone.has_models():
		model("village/crate_open", np + Vector3(1.7, 0, -1.0), 3.4, 15.0)
		model("village/sack", np + Vector3(-1.0, 0, 1.7), 4.2, 40.0)
		model("dungeon/barrel_small", np + Vector3(2.3, 0, 0.3), 0.8)
		model("dungeon/crates_stacked", np + Vector3(-1.9, 0, -0.4), 0.5, 30.0)
	npc(np, "떠돌이 상인", {}, 0.0)
	add_interact(np, 2.2, "떠돌이 상인과 거래", _open_shop)
	_glow(np + Vector3(0.8, 1.6, 0.8), Color(1.0, 0.8, 0.5), 1.2, 6.0)
	var d: float = Game.depth_mult()
	stock = [
		{"id": "oil", "name": "랜턴 기름 한 통  (+1분 30초)", "price": 45, "left": 3},
		{"id": "potion", "name": "생명 물약", "price": 30, "left": 3},
		{"id": "reroll", "name": "능력 다시 뽑기 +1번", "price": 40, "left": 1},
	]
	# 좋은 장비 3점: 고급 이상, 깊은 층일수록 희귀가 잘 섞인다
	var had: Array = []
	for i in 3:
		var it := {}
		for tries in 12:
			it = ItemDB.random_drop(floor_no + 1, 1.0, Game.next_uid(), clampf(0.15 * d, 0.0, 0.6))
			if String(it["slot"]) != "bag" and not had.has(String(it["base"])):
				break   # 가방은 따로 팔고, 같은 물건이 겹치지 않게
		had.append(String(it["base"]))
		stock.append({"id": "item", "name": ItemDB.title(it), "price": ItemDB.base_price(it) * 3, "left": 1, "item": it})
	var bag := ItemDB.make("bag_satchel", 0, 1, Game.next_uid())
	stock.append({"id": "item", "name": ItemDB.title(bag), "price": 140, "left": 1, "item": bag})

func _open_shop() -> void:
	main.hud.show_deep_shop(self)

## 사기. 돌려주는 글: 빈 글이면 성공
func buy(i: int) -> String:
	if i < 0 or i >= stock.size():
		return "없는 물건입니다."
	var s: Dictionary = stock[i]
	if int(s["left"]) <= 0:
		return "다 팔렸습니다."
	var price := int(s["price"])
	if int(Game.p["gold"]) < price:
		return "골드가 부족합니다."
	if String(s["id"]) == "item" and Game.find_spot_rot(Game.p["bag"], s["item"], Game._dims("bag")).x < 0:
		return "가방에 자리가 없습니다."
	Game.p["gold"] = int(Game.p["gold"]) - price   # 금고 골드로 치른다 (12-01)
	s["left"] = int(s["left"]) - 1
	match String(s["id"]):
		"oil":
			Game.add_oil(90.0)
			s["price"] = price + 15   # 살수록 조금씩 비싸진다
		"potion":
			Game.p["potions"] = int(Game.p["potions"]) + 1
		"reroll":
			Game.raid["reroll"] = int(Game.raid.get("reroll", 0)) + 1
		"item":
			Game.add_item(s["item"])
			Game.raid["items"] = int(Game.raid.get("items", 0)) + 1
	Game.changed.emit()
	return ""

# ───────── 잊힌 보물 창고 ─────────
func _make_vault(mid: Vector3) -> void:
	var spots := [mid + Vector3(-1.5, 0, -1.5), mid + Vector3(1.0, 0, -2.5), mid + Vector3(-2.5, 0, 1.0)]
	var best := 0
	for sp: Vector3 in spots:
		var tier := maxi(1, roll_chest_tier(0.15))   # 못해도 고급 상자
		best = maxi(best, tier)
		add_chest(Vector3(floorf(sp.x) + 0.5, 0, floorf(sp.z) + 0.5), tier)
	if Zone.has_models():
		model("dungeon/coin_stack_small", mid + Vector3(-0.2, 0, -1.6), 0.9)
		model("dungeon/coin_stack_small", mid + Vector3(-1.7, 0, -0.1), 0.9, 40.0)
	_glow(mid + Vector3(-1.0, 1.6, -1.0), Color(1.0, 0.85, 0.45), 1.2, 7.0)

# ───────── 등불 샘 ─────────
func _make_spring(mid: Vector3) -> void:
	var sp := mid
	put(Art.cyl(1.25, 0.26, Color(0.3, 0.32, 0.38)), sp + Vector3(0, 0.13, 0))
	put(Art.cyl(1.05, 0.06, Color(0.45, 0.75, 1.0, 0.8), 2.2), sp + Vector3(0, 0.28, 0))
	put(Art.cyl(0.22, 1.9, Color(0.6, 0.85, 1.0, 0.3), 2.5), sp + Vector3(0, 1.2, 0))
	set_block(int(sp.x), int(sp.z), true)
	_glow(sp + Vector3(0, 1.6, 0), Color(0.5, 0.78, 1.0), 2.0, 8.0)
	add_label(sp + Vector3(0, 3.0, 0), "등불 샘", Color(0.65, 0.85, 1.0))
	var it := add_interact(sp, 2.4, "등불 샘에서 쉬기 (생명·기름 채우기)", Callable())
	it["action"] = _use_spring.bind(it)

func _use_spring(it: Dictionary) -> void:
	if spring_used:
		Game.message.emit("샘의 빛은 이미 랜턴에 옮겨 담았습니다.", Color(0.7, 0.8, 0.95))
		return
	spring_used = true
	it["label"] = "등불 샘 (이미 사용함)"
	Game.p["hp"] = Game.max_hp()
	Game.add_oil(SPRING_OIL)
	main.sfx.play("spring")
	main.fx_ring(it["pos"], 3.2, Color(0.5, 0.8, 1.0, 0.7), 0.5)
	Game.message.emit("등불 샘: 생명을 모두 회복하고 랜턴 기름이 %d분 늘었습니다." % int(SPRING_OIL / 60.0), Color(0.6, 0.85, 1.0))

# ───────── 성난 무덤지기 ─────────
func on_boss_dead() -> void:
	if boss_portal_made:
		return
	boss_portal_made = true
	if kind == "gate":
		_gate_cleared()
		return
	var pp := Vector3(14.0, 0, 14.0)
	for m in monsters:
		if is_instance_valid(m) and (m as Monster).is_boss:
			pp = (m as Monster).position
	pp = Vector3(floorf(pp.x) + 0.5, 0, floorf(pp.z) + 0.5)
	# 상자 둘(희귀 하나는 보장): 플레이어·무덤지기가 서 있지 않은 자리에 놓는다
	var who: Vector3 = main.player.position
	var cands: Array = [Vector3(10.5, 0, 12.5), Vector3(17.5, 0, 12.5), Vector3(10.5, 0, 16.5), Vector3(17.5, 0, 16.5), Vector3(14.5, 0, 17.5)]
	cands.sort_custom(func(a: Vector3, b: Vector3) -> bool: return minf(a.distance_to(who), a.distance_to(pp)) > minf(b.distance_to(who), b.distance_to(pp)))
	add_chest(cands[0], 2)
	add_chest(cands[1], maxi(1, roll_chest_tier(0.2)))
	add_exit(pp)
	add_descent(Vector3(14.0, 0, 5.5), "내려가는 길", _next_floor_prompt(), Callable(main, "enter_floor"), false)
	Game.message.emit("희귀 상자와 탈출구, 그리고 더 깊이 내려가는 길이 열렸습니다.", Color(1.0, 0.85, 0.4))
