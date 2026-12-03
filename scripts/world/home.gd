class_name HomeZone
extends DungeonZone
## 은신처(홈). 마을 대신 쓰는 작은 방 하나: 창고·상인·짐꾼·교관·미궁 문이 모두 몇 걸음 안에 있다.
## 안 고른 영웅들은 방 안에서 쉬고 있다.

func build() -> void:
	zone_id = "village"   # 「안전한 곳」을 뜻하는 내부 이름 (예전 마을과 같은 취급)
	is_dark = false
	title = "은신처"
	env_cfg = {
		"bg": Color(0.07, 0.07, 0.09), "ambient": Color(1.0, 0.93, 0.84), "ambient_energy": 0.62,
		"sun": Color(1.0, 0.92, 0.8), "sun_energy": 0.55, "fog_density": 0.0,
		"shadow": true, "sun_rot": Vector3(-48, -30, 0),
	}
	init_grid(24, 18, true)
	block_rect(4, 4, 19, 13, false)     # 방 16 x 10
	block_rect(7, 2, 10, 4, false)      # 북쪽 왼쪽 문간 (미궁 문)
	block_rect(13, 2, 16, 4, false)     # 북쪽 오른쪽 문간 (황야 문, 12-04)
	spawn = Vector3(11.5, 0, 9.5)
	_build_meshes()
	# ── 미궁 문 (북쪽 왼쪽) · 황야 문 (북쪽 오른쪽, 12-04 팀장님) ──
	var gate := Vector3(8.5, 0, 2.6)
	model("grave/arch_gate", gate + Vector3(0, 0, 0.3), 0.62, 0.0)
	portal_visual(gate + Vector3(0, 0, 0.6), Color(0.55, 0.8, 1.0))
	add_label(gate + Vector3(0, 3.2, 0.6), "미궁 문", Color(0.7, 0.88, 1.0))
	add_interact(gate + Vector3(0, 0, 1.0), 2.0, "출격 준비 · 어둠의 미궁 (영웅 고르기)", _go_raid)
	var gate2 := Vector3(14.5, 0, 2.6)
	model("grave/arch_gate", gate2 + Vector3(0, 0, 0.3), 0.62, 0.0)
	portal_visual(gate2 + Vector3(0, 0, 0.6), Color(0.85, 0.95, 0.55))
	add_label(gate2 + Vector3(0, 3.2, 0.6), "황야 문", Color(0.9, 0.95, 0.65))
	add_interact(gate2 + Vector3(0, 0, 1.0), 2.0, "출격 준비 · 황야 (영웅 고르기)", _go_wilds)
	for tx: float in [6.7, 10.3, 12.7, 16.3]:
		model("dungeon/torch_lit", Vector3(tx, 0.5, 4.3), 0.8)
	_light(Vector3(8.5, 1.8, 4.8), Color(1.0, 0.72, 0.42), 1.3, 6.0)
	_light(Vector3(14.5, 1.8, 4.8), Color(1.0, 0.78, 0.45), 1.3, 6.0)
	# ── 창고 (왼쪽 위) ──
	model("dungeon/chest_gold", Vector3(5.5, 0, 5.5), 0.75, 45.0)
	set_block(5, 5, true)
	model("dungeon/crates_stacked", Vector3(4.9, 0, 7.6), 0.55, 20.0)
	set_block(4, 7, true)
	model("dungeon/barrel_small", Vector3(6.2, 0, 4.6), 0.8)
	add_label(Vector3(5.5, 1.7, 5.5), "창고", Color(1.0, 0.86, 0.5))
	add_interact(Vector3(5.5, 0, 5.5), 2.0, "창고 열기", _open_stash)
	# (12-02 23:41 팀장님) 창고지기 삭제 — 창고를 누르면 바로 창고 창, 칸은 창고 안의 「+」로 연다
	# ── 상인 (오른쪽 위) ──
	model("village/tent", Vector3(17.6, 0, 5.6), 3.0, -90.0)
	model("village/crate_open", Vector3(16.2, 0, 4.8), 3.6, 10.0)
	model("village/sack", Vector3(18.4, 0, 7.2), 4.4, 40.0)
	npc(Vector3(16.5, 0, 6.5), "상인", {}, -0.5)
	add_interact(Vector3(16.5, 0, 6.5), 1.9, "상인과 거래", _talk_merchant)
	# ── 훈련 자리 (왼쪽 아래) ──
	for i in 2:
		model("village/target", Vector3(5.0, 0, 10.6 + i * 1.6), 4.6, 90.0)
		set_block(5, 10 + i * 2, true)
	model("village/weaponrack", Vector3(4.7, 0, 9.2), 4.6, 90.0)
	npc(Vector3(7.0, 0, 11.5), "교관", {}, 0.4)
	add_interact(Vector3(7.0, 0, 11.5), 1.7, "교관: 능력 올리기 · 조언", _talk_trainer)
	# ── 쉼터 (오른쪽 아래): 안 고른 영웅들이 쉬고 있다 ──
	model("dungeon/banner_red", Vector3(15.5, 0.2, 13.6), 0.6, 180.0)
	model("grave/bench", Vector3(15.5, 0, 12.6), 0.8, 0.0)
	model("grave/lantern_standing", Vector3(12.0, 0, 12.7), 0.9)
	_light(Vector3(12.0, 1.2, 12.3), Color(0.55, 0.8, 1.0), 0.9, 5.0)
	var cur := String(Game.p.get("hero", "knight"))
	var seats := [Vector3(13.2, 0, 11.6), Vector3(14.6, 0, 12.3), Vector3(16.1, 0, 12.1)]   # 오른쪽 가운데는 영혼 제련소
	var k := 0
	for hn: String in ModelActor.HEROES:
		if hn == cur or k >= seats.size() or not ModelActor.available(hn):
			continue
		var ma := ModelActor.new()
		ma.rotation.y = PI * 0.25 + (float(k) - 1.0) * 0.5
		put(ma, seats[k])
		ma.setup_model(hn)
		add_label(seats[k] + Vector3(0, 2.05, 0), String(ModelActor.HERO_NAMES[hn]), Color(0.8, 0.84, 0.92))
		set_block(int(seats[k].x), int(seats[k].z), true)
		k += 1
	# ── 영혼 제련소 (오른쪽 가운데): 영혼 제련사 모르칸이 소울 랜턴에 영혼을 새겨 준다 ──
	model("grave/shrine_candles", Vector3(18.5, 0, 8.4), 0.75, -90.0)
	set_block(18, 8, true)
	model("grave/lantern_standing", Vector3(18.4, 0, 9.9), 0.9)
	set_block(18, 9, true)
	_light(Vector3(18.0, 1.6, 9.0), Color(0.68, 0.48, 1.0), 1.4, 5.5)
	npc(Vector3(17.2, 0, 9.0), "영혼 제련사 모르칸", {}, -1.0)
	add_interact(Vector3(17.2, 0, 9.0), 1.9, "모르칸: 소울 랜턴 강화", _talk_morkan)
	# 가운데 깔개 느낌의 장식 바닥
	model("dungeon/floor_tile_small_decorated", Vector3(11.5, 0.01, 8.5), 0.5)
	_light(Vector3(11.5, 3.0, 8.5), Color(1.0, 0.85, 0.65), 0.8, 9.0)

func _light(pos: Vector3, c: Color, e: float, r: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = e
	l.omni_range = r
	put(l, pos)

func _go_raid() -> void:
	main.ask_raid("dungeon")

func _go_wilds() -> void:
	main.ask_raid("wilds")

func _open_stash() -> void:
	main.hud.show_inventory(true)

func _talk_merchant() -> void:
	main.hud.show_shop()

func _talk_keeper() -> void:
	main.hud.show_keeper()

func _talk_morkan() -> void:
	if not bool(Game.p.get("met_morkan", false)):
		Game.p["met_morkan"] = true
		Game.save()
		main.hud.show_dialog("영혼 제련사 모르칸", "그대가 가져온 것은 죽은 자의 영혼이 아니다. 아직 꺼지지 않은 힘이지.\n랜턴을 내게 건네라. 그 영혼을 그대 장비 자리에 깃들게 해 주마.\n…물론 공짜는 아니다. 내 솜씨는 비싸거든. 골드 냄새가 나야 손이 움직이지.\n\n· 미궁에서 몬스터를 쓰러뜨리거나 새 층에 처음 내려서면 영혼이 모인다.\n· 살아서 나와야 영혼이 랜턴에 굳는다. 쓰러지면 그 판의 영혼은 흩어진다.\n· 영혼은 무기·갑옷·투구·반지 자리에 깃들어 그 자리에 낀 장비를 키운다. 죽어도 사라지지 않는다.\n· 넣을 때마다 영혼과 함께 내 보수(골드)를 받는다. 4단계부터는 영혼 구슬도 가져와야 한다.", [["랜턴 강화", Callable(main.hud, "show_lantern")], ["나중에", Callable()]])
		return
	main.hud.show_lantern()

func _talk_trainer() -> void:
	main.hud.show_dialog("교관", "기본만 알려 주지.\n\n· 땅을 찍으면 이동, 몬스터를 찍으면 따라가 벤다.\n· Q W E R 은 기술. 몬스터 발밑의 붉은 예고를 보고 비켜서라.\n· 미궁에서는 랜턴 기름이 곧 시간이다. 다 타기 전에 탈출구를 찾아라.\n· 살아서 나와야 주운 것이 네 것이 된다. 쓰러지면 들고 간 것을 전부 잃는다.\n· 가방은 칸이 정해져 있고 물건마다 크기가 다르다. 칸에 맞게 잘 채워라. 장비는 주로 보물 방 상자에서 나온다.\n· 쓰러지면 걸친 장비까지 다 잃는다. 맨몸이면 잡화점에서 초심자 장비를 사 입어라.\n· 미궁 안에서는 몬스터를 잡아 「미궁 레벨」을 올리고 능력을 고른다. 그 능력은 나오면 사라진다.\n· 살아서 탈출해야 메인 경험치를 얻는다. 메인 레벨이 오르면 여기서 탐사에 쓸 능력(가방·기름·물약 등)을 올려 주지.\n· 싸움 힘은 영혼 제련사 모르칸에게 가서 소울 랜턴에 영혼을 새겨 키워라.\n· 금 간 바닥은 매복 자리다. 바닥의 가시·발판·불구멍도 잘 보고 다녀라.\n· 욕심이 나면 「내려가는 길」로 더 깊이 가라. 층수만큼 버겁고, 그만큼 좋은 물건이 나온다. 갈림길의 「?」는 들어가 봐야 안다.", [["능력 올리기 (포인트 %d)" % Game.skill_points(), Callable(main.hud, "show_skills")], ["알겠습니다", Callable()]])
